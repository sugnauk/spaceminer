extends Node
## Background loading and warm-up (performance pass). Keeps expensive first
## uses (voxel textures, rock images, shader compiles) out of play frames:
##
##  * On PC the work runs on worker threads (ResourceLoader threaded loads,
##    WorkerThreadPool); only the cheap hand-over to the GPU runs here.
##  * In the browser (single-threaded export) the same work is cut into small
##    jobs and run a few milliseconds per frame.
##  * Scene changes (startup, jumps, docking, landing) wait behind their
##    animated sequences until busy() is false, so the first frame after a
##    swap has nothing left to load.
##
## Visual only: nothing here changes the simulation or saves.

const Packed := preload("res://src/art/packed_tex.gd")
const RenderScale := preload("res://src/core/render_scale.gd")
const VX_DIR := "res://assets/voxel/"
## Sprite groups by first use, most urgent first. Mode-only art (the exchange
## interior, surface) loads when that mode is entered instead.
const PLAN := ["vx_ship_", "vx_station", "vx_base_", "vx_crusher", "vx_refinery", "vx_drone_", "vx_unit_", "vx_struct_",
	"vx_cargo", "vx_cs_", "vx_build_", "vx_hub_", "vx_link_", "vx_rust_", "vx_vharr_", "vx_concord_", "vx_war_",
	"vx_ore_", "vx_wreck_", "vx_lm_", "vx_dec_", "vx_mega_", "vx_veh_"]
const MODE_ART := {"station_interior": ["vx_int_", "vx_sh_", "vx_chr_", "vx_folk_", "vx_cloth_", "vx_bare_", "vx_packed_", "vx_strap", "vx_holo_", "vx_bot_", "vx_emote_"], "hangar": ["vx_int_", "vx_chr_", "vx_folk_", "vx_cloth_", "vx_bare_", "vx_packed_", "vx_strap", "vx_ship_", "vx_bot_", "vx_emote_"], "ship_aboard": ["vx_int_", "vx_chr_", "vx_folk_", "vx_cloth_", "vx_bare_", "vx_packed_", "vx_strap", "vx_ship_", "vx_bot_", "vx_emote_"]}
## Rock images up to this size are cheap (about 2 ms) and are still built on
## the spot when a fragment appears; bigger ones always go through the loader.
const SYNC_ROCK_N := 56
## Rock images prepared before a planet is shown: those within this distance
## of the camera (the default play view is about 1,100 units across).
const NEAR_ROCKS := 1000.0
var later_rocks := -1         # planet whose remaining rock images load in play

var g
var threads := false
var until := 0                # when this frame's share of the work is used up (usec)
var budget_ms := 2.0          # main-thread work per frame in play
var boost := 0                # > 0 while a loading screen or sequence covers the view
var jobs: Array = []          # main-thread jobs (Callables), oldest first
var tex_wait := {}            # sprite name -> png path (threaded texture load)
var rock_wait := {}           # rock key -> {"id": task id, "img": Image, ...}
var queued := {}              # sprite names / rock keys already asked for
var all_sprites: Array = []   # every voxel sprite shipped with the game, sorted
var known := {}               # the same names, to ask whether one exists
var warm_vp: SubViewport
var warmed := false
var yield_frame := false      # a job asked to end this frame's work (one shader compile per frame)
var stats := {"sprites": 0, "rocks": 0, "shaders": 0, "jobs": 0, "misses": 0, "dropped": 0}
## Sprites that were still loaded mid-frame, by where they were needed
## ("planet:3", "mode:interior"). Kept in user://warm_cache.json (not the save),
## so the next visit preloads them: the browser build learns what each place
## needs instead of loading the whole art set up front.
const WARM_CACHE := "user://warm_cache.json"
var learned := {}
var preloading := false
var learned_dirty := false
var learned_t := 0.0
## In a browser, models nothing has drawn for STALE are let go once those in
## memory pass KEEP bytes: phones have little of it for graphics.
const KEEP := 192 << 20
const KEEP_PHONE := 72 << 20
const STALE := 20000
const LEFT := 3000               # after moving to another place (moved())
var trim_at := 0                # msec
var stale := STALE

func _init(game):
	g = game
	name = "Loader"
	process_priority = -100
	process_mode = Node.PROCESS_MODE_ALWAYS
	threads = OS.has_feature("threads") and not OS.has_feature("web") and not "--no-threads" in OS.get_cmdline_user_args()
	all_sprites = list_sprites()
	for n in all_sprites:
		known[n] = true
	if not g.smoke:
		var txt := FileAccess.get_file_as_string(WARM_CACHE)
		var d = JSON.parse_string(txt) if txt != "" else null
		if d is Dictionary:
			learned = d

func _ready():
	if g.vworld:
		g.vworld.layer.on_miss = _on_miss

func context() -> String:
	var sc = g.get("scenes")
	if sc != null and sc.in_mode():
		return "mode:" + str(sc.mode)
	return "planet:" + str(int(g.S.current))

func _on_miss(name_: String):
	if not preloading:
		# loaded mid-frame: a hitch the loader did not see coming
		stats.misses += 1
		if g.perf:
			g.perf.note("sprite:" + name_)
	var ctx := context()
	var list: Array = learned.get(ctx, [])
	if not name_ in list:
		list.append(name_)
		learned[ctx] = list
		learned_dirty = true

## You are somewhere else: what the last place showed goes first. Going in, half
## of it goes at once, as the new place is about to need the room.
func moved(inside: bool):
	if not Packed.on:
		return
	if inside and Packed.lean():
		stale = 0
		trim(KEEP_PHONE / 2)
	stale = LEFT
	trim_at = Time.get_ticks_msec() + LEFT + 1000      # once this place has been drawn a while

func trim(keep := 0):
	if keep == 0:
		keep = KEEP_PHONE if RenderScale.phone() else KEEP
	for v in get_tree().get_nodes_in_group("voxel_layers"):
		var over := Packed.total() - keep
		if over <= 0:
			return
		for n in v.forget(Time.get_ticks_msec() - stale, over):
			queued.erase(n)
			stats.dropped += 1

func save_learned():
	if not learned_dirty or g.smoke:
		return
	learned_dirty = false
	var f := FileAccess.open(WARM_CACHE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(learned))

func _notification(what):
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		save_learned()

## True while anything asked for is still loading.
func busy() -> bool:
	return not jobs.is_empty() or not tex_wait.is_empty() or not rock_wait.is_empty()

## Pending work, for progress bars.
func pending() -> int:
	return jobs.size() + tex_wait.size() + rock_wait.size()

static func list_sprites() -> Array:
	var out: Array = []
	var d := DirAccess.open(VX_DIR)
	if d == null:
		return out
	for f in d.get_files():
		# exports keep the .json manifests; every voxel sprite has one
		if f.ends_with(".json"):
			out.append(f.get_basename())
	out.sort()
	return out

func names_with(prefixes: Array) -> Array:
	var out := {}
	for p in prefixes:
		# the list is sorted, so what begins alike stands together
		var i := all_sprites.bsearch(p)
		while i < all_sprites.size() and all_sprites[i].begins_with(p):
			out[all_sprites[i]] = true
			i += 1
	return out.keys()

# ------------------------------------------------------------- requests

## Load a voxel sprite before it is first drawn.
func want_sprite(name: String):
	var v = g.vworld.layer if g.vworld else null
	if v == null or queued.has(name) or v.sprites.has(name):
		return
	queued[name] = true
	if threads and not Packed.on:
		var path := VX_DIR + name + ".png"
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
			tex_wait[name] = path
			return
	jobs.append(func():
		preloading = true
		v.sprite(name)
		preloading = false
		stats.sprites += 1)

## The space art for the play view, in first-use order. On PC all of it
## streams in on worker threads (about 70 MB of textures); the browser build
## takes what the current place visibly uses plus what earlier visits learned.
func want_space_art(wi := -1):
	if wi < 0:
		wi = int(g.S.current)
	if g.get("exchange") != null:
		for n in g.exchange.sprite_names(wi):
			if known.has(n):
				want_sprite(n)
	for n in g.mothers.sprite_names(wi) + g.dens.sprite_names(wi) + g.fermata.sprite_names(wi) + g.yards.sprite_names(wi) + g.casino.space.sprite_names(wi):
		want_sprite(n)
	if threads:
		for n in names_with(PLAN):
			want_sprite(n)
		return
	var vw = g.vworld
	# the station ring and its furniture show on every planet (about 14 MB);
	# faction ships and outposts come from what earlier visits learned
	var base: Array = [vw.hull_name(), vw.hull_name() + "_bare"] + vw.fit.parts.works(vw.layer, vw.hull_name()).map(func(p): return str(p.model)).filter(func(n): return n.begins_with("vx_wk_lot_")) + names_with(["vx_wk_%s_" % vw.hull_name().trim_prefix("vx_"), "vx_wk_head_", "vx_wk_collar_", "vx_wk_mount", "vx_wk_rail", "vx_wk_missile", vw.deck().hub_name(wi), "vx_base_deck_", "vx_base_lot_", "vx_base_bit_", "vx_base_plinth_", "vx_station_dish", "vx_roof_%s_" % vw.deck().hub_key(wi) if g.base_hull.on(wi) else "vx_station_dish", "vx_crusher", "vx_cargo", "vx_refinery", "vx_drone_",
		"vx_struct_", "vx_hub_", "vx_link_", "vx_dec_", "vx_mega_", "vx_fit_", "vx_ore_"])
	base.append_array(["vx_unit_freighter", "vx_unit_tanker_0"])      # trade traffic and the rescue tug
	var w: Dictionary = g.S.worlds[wi]
	for u in w.units:
		base.append_array(names_with([vw.unit_name(str(g.db.unit(int(u.kind)).key))]))      # with its frames and tools
	for b in w.structures:
		base.append(vw.struct_name(b))
	base.append_array(learned.get("planet:" + str(wi), []))
	for n in base:
		if known.has(n):
			want_sprite(n)

## Art a mode scene (exchange interior) uses, before it mounts.
func want_mode_art(mode: String):
	var names: Array = learned.get("mode:" + mode, []) if not threads else []
	if names.is_empty() and not Packed.on:      # thousands: a browser reads them as they are drawn
		names = names_with(MODE_ART.get(mode, []))
	for n in names:
		if known.has(n):
			want_sprite(n)

## Everything a planet needs on screen: its belt, rock images, space art.
## Rock images near `at` (where the camera will be) come first; the rest of
## the belt follows in the background once play starts (see _process).
func prepare_planet(wi: int, at := Vector2.ZERO):
	if g.vworld == null:
		return
	g.rocks.ensure(wi)
	want_space_art(wi)
	want_rocks(wi, at, NEAR_ROCKS)
	if g.drawer:
		jobs.append_array(g.drawer.near_rock_jobs(wi))
	later_rocks = wi

## Rock images for a planet's rocks within `radius` of `at` (all of them by
## default); fragments are built as they appear.
func want_rocks(wi: int, at := Vector2.ZERO, radius := INF):
	var vw = g.vworld
	if vw == null:
		return
	for r in g.S.worlds[wi].rocks:
		if radius < INF and (r.p as Vector2).distance_to(at) > radius:
			continue
		var k: int = vw.variant(r)
		if not vw.vols.has(k):
			vw.volume(k)          # a few ms from the baked cache
		var vd: Dictionary = vw.vols[k]
		for low in [false, true]:
			var ft: Array = vw.rock_fit(float(r.size), vd, low)
			want_rock(k, ft[1], ft[0])

func want_rock(k: int, s: float, n: int):
	var vw = g.vworld
	var key := str(k) + "|" + str(n)
	if queued.has(key) or vw.rock_cache.has(key):
		return
	queued[key] = true
	var vd: Dictionary = vw.volume(k)
	if threads:
		# the worker writes only into its own box; the main thread reads it
		# once the task has completed
		var box := [null]
		var id := WorkerThreadPool.add_task(func(): box[0] = vw.build_rock_image(vd, s, n), false, "rock image")
		rock_wait[key] = {"id": id, "box": box}
	else:
		jobs.append(_rock_rows.bind(key, {"vd": vd, "s": s, "n": n, "j": 0, "px": null}))

## A few rows of a rock's image, for as long as this frame has time to spare;
## the rest goes to the front of the queue for the next frame.
func _rock_rows(key: String, job: Dictionary):
	if g.vworld.rock_rows(job, until):
		g.vworld.keep_rock(key, job.img)
		stats.rocks += 1
	else:
		jobs.push_front(_rock_rows.bind(key, job))
		yield_frame = true

# ---------------------------------------------------------------- shaders

## Compile every canvas shader once, off screen, so the first orbital zoom or
## jump does not stall on the driver compiling it (up to 1.5 s measured).
## One shader per frame, so no single frame holds the GPU for long.
func warm_shaders():
	if warmed:
		return
	warmed = true
	var d := DirAccess.open("res://shaders/")
	if d == null:
		return
	warm_vp = SubViewport.new()
	warm_vp.size = Vector2i(8, 8)
	warm_vp.transparent_bg = true
	warm_vp.disable_3d = true
	warm_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(warm_vp)
	var tex: Texture2D = PlaceholderTexture2D.new()
	for f in d.get_files():
		var fn := f.trim_suffix(".remap")
		if not fn.ends_with(".gdshader"):
			continue
		var sh = load("res://shaders/" + fn)
		if not sh is Shader:
			continue
		jobs.append(func():
			if not is_instance_valid(warm_vp):
				return
			_settle_shader()
			for c in warm_vp.get_children():
				c.queue_free()
			var m := ShaderMaterial.new()
			m.shader = sh
			# draw it the ways the game does: a plain rect and a textured rect
			var rect := ColorRect.new()
			rect.size = Vector2(8, 8)
			rect.material = m
			warm_vp.add_child(rect)
			var tr := TextureRect.new()
			tr.texture = tex
			tr.size = Vector2(8, 8)
			tr.material = m
			warm_vp.add_child(tr)
			warm_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			yield_frame = true
			stats.shaders += 1)
	# drop the viewport once the last one has drawn
	jobs.append(func():
		_settle_shader()
		get_tree().create_timer(0.5, true, false, true).timeout.connect(func():
			if is_instance_valid(warm_vp):
				warm_vp.queue_free()
				warm_vp = null))

## In a browser, wait until the last shader is really through before the next
## one goes out. Otherwise they pile up in the browser's graphics process, which
## the browser restarts when it has not answered for some seconds, and the page
## loses its graphics. Reading a picture back is the one wait WebGL has.
func _settle_shader():
	if OS.has_feature("web") and stats.shaders > 0 and is_instance_valid(warm_vp):
		warm_vp.get_texture().get_image()

# ------------------------------------------------------------- per frame

func covered() -> bool:
	var sc = g.get("scenes")
	return boost > 0 or (sc != null and sc.busy())

func _process(dt: float):
	learned_t += dt
	if learned_t > 30.0:
		learned_t = 0.0
		save_learned()
	if Packed.on and Time.get_ticks_msec() > trim_at and not (busy() and covered()):
		trim_at = Time.get_ticks_msec() + 3000
		trim()
		stale = STALE
	var t0 := Time.get_ticks_usec()
	# a loading screen can spend most of the frame (it still animates at
	# 20+ fps); a sequence keeps its animation smooth; play gets a sliver
	var limit := (40.0 if g.get("loading") != null and is_instance_valid(g.loading) else (12.0 if covered() else budget_ms)) * 1000.0
	until = t0 + int(limit)
	# finished threaded texture loads: hand them to the voxel layer
	for name_ in tex_wait.keys():
		var path: String = tex_wait[name_]
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		tex_wait.erase(name_)
		var tex = ResourceLoader.load_threaded_get(path) if st == ResourceLoader.THREAD_LOAD_LOADED else null
		if g.vworld and tex is Texture2D:
			g.vworld.layer.adopt(name_, tex)
			stats.sprites += 1
		if Time.get_ticks_usec() - t0 > limit:
			return
	# finished rock images: upload them
	for key in rock_wait.keys():
		var job: Dictionary = rock_wait[key]
		if not WorkerThreadPool.is_task_completed(job.id):
			continue
		WorkerThreadPool.wait_for_task_completion(job.id)
		rock_wait.erase(key)
		var img = job.box[0]
		if g.vworld and img is Image:
			g.vworld.keep_rock(key, img)
			stats.rocks += 1
		if Time.get_ticks_usec() - t0 > limit:
			return
	# once a planet is on screen and its near rocks are done, queue the rest
	if later_rocks >= 0 and not covered() and jobs.is_empty() and rock_wait.is_empty():
		var wi := later_rocks
		later_rocks = -1
		if wi == int(g.S.current):
			want_rocks(wi)
	# main-thread jobs (the browser build does everything here)
	yield_frame = false
	while not jobs.is_empty() and Time.get_ticks_usec() - t0 < limit and not yield_frame:
		var j: Callable = jobs.pop_front()
		j.call()
		stats.jobs += 1
		if g.perf:
			g.perf.note("load job")

## Block until everything asked for is loaded (headless tests, tools).
func finish():
	while busy():
		boost = 1
		_process(0.0)
		if busy():
			OS.delay_msec(1)
	boost = 0
