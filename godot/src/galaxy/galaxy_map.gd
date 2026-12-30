extends Control
## Strategic galaxy map (stage 6). Two levels in one control:
##   galaxy  every star system at its seeded position, jump lanes, fog of war,
##           owners, the route to the selected system and one of five
##           overlays (territory, danger, trade, resources, your stations);
##           wheel zooms about the cursor, right-drag pans.
##   system  the planets of one system with thumbnails, clearance, vehicles,
##           installations and resources (double-click a system, or scroll
##           in fully on it; scroll out to return).
## View state lives in g.ui.gmap so it survives window rebuilds. Orders are
## given from the side panel (ui.gd fill_galaxy_side).
## Dev: --map-overlay <name>, --map-zoom <z>, --map-system, --reveal (every
## system surveyed), --map-passages (every hidden passage known), --map-sim <seconds> (fast-forward faction strategy),
## --map-plan <key,key> (plot a route), --map-mode <profile[,avoid]>.

const P = preload("res://src/galaxy/planet_palettes.gd")

## Galaxy task 2.4: political (key "territory", kept for saves), geography,
## resources and discoveries first; the others wait for their phases' data.
const OVERLAYS := ["territory", "geography", "resources", "discoveries", "danger", "security", "trade", "colonies", "notes"]
const Tiers := preload("res://src/careers/tiers.gd")
## v0.71: five overlays (diplomacy, military, industry, fleets, contested
## and threats are gone with the strategy layer).
const OVERLAY_NAMES := {"territory": "Political", "geography": "Geography", "resources": "Resources", "discoveries": "Discoveries", "danger": "Danger", "security": "Security", "trade": "Trade", "colonies": "Your stations", "notes": "Your notes"}
const C_DEST := Color("#5dffb4")   # your plotted route (task 2.3)
const C_YOU := Color("#dff2fa")
const C_FREE := Color("#8d99a8")
const GZ_MIN := 0.7
const GZ_MAX := 4.0
const Borders := preload("res://src/galaxy/borders.gd")

## A layer drawn behind the map's own drawing (show_behind_parent): the
## backdrop, then the territory field (borders.gd), then lanes and stars.
class Layer extends Control:
	var fn: Callable
	func _draw():
		fn.call(self)

var g
var st: Dictionary            # persistent view state (g.ui.gmap)
var zoom := 0.0               # 0 = galaxy, 1 = system (blend)
var zoom_target := 0.0
var sys_sel := 0
var planet_sel := -1
var thumbs := {}
var on_select: Callable
var dust: Array = []
var hover := -1
var last_click := 0
var backdrop: Layer
var border_check := 0
var borders

func _init(game):
	g = game
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	if not g.ui.get("gmap") is Dictionary:
		g.ui.gmap = {}
	st = g.ui.gmap
	if st.is_empty():
		st.overlay = "territory"
		st.gz = 1.0
		st.pan = Vector2.ZERO
		st.sys = g.db.system_of(int(g.S.current))
		st.planet = int(g.S.current)
		st.level = 0.0
		var args := OS.get_cmdline_user_args()
		for i in range(args.size()):
			if args[i] == "--map-overlay" and i + 1 < args.size() and OVERLAYS.has(args[i + 1]):
				st.overlay = args[i + 1]
			if args[i] == "--map-zoom" and i + 1 < args.size():
				st.gz = clampf(float(args[i + 1]), GZ_MIN, GZ_MAX)
			if args[i] == "--map-system":
				st.level = 1.0
			if args[i] == "--map-sim" and i + 1 < args.size():
				# dev: fast-forward faction strategy so fleets and battles exist for renders
				# (stops early once a fleet or battle exists for those overlays)
				for k in range(int(float(args[i + 1]) / 2.0)):
					g.gsim.strategy(2.0, true)
					var gst: Dictionary = g.galaxy.state()
					if not gst.contested.is_empty():
						break
			if args[i] == "--map-passages":
				# dev: mark every hidden passage known, for renders
				var found: Dictionary = g.galaxy.state().get("passages", {})
				for r in g.db.routes:
					if bool(r.hidden):
						found[str(r.id)] = true
				g.galaxy.state()["passages"] = found
			if args[i] == "--map-seize" and i + 1 < args.size():
				# dev: hand systems to a faction for border renders, "highbank=vharr,anvil=concord"
				for pair in args[i + 1].split(","):
					var kv := pair.split("=")
					var si: int = g.db.system_by_key(kv[0]) if kv.size() == 2 else -1
					if si >= 0:
						g.galaxy.state().owner[str(si)] = kv[1]
			if args[i] == "--map-plan" and i + 1 < args.size():
				# dev: plot a route for renders, "highbank,free_port"
				g.galaxy.plan_clear()
				for k in args[i + 1].split(","):
					if g.db.system_by_key(k) >= 0:
						g.galaxy.plan_add(g.db.system_by_key(k))
			if args[i] == "--map-mode" and i + 1 < args.size():
				# dev: route planner profile and avoid faction, "safest" or "quiet,concord"
				var mv := args[i + 1].split(",")
				g.planner.set_mode(mv[0])
				if mv.size() > 1:
					g.planner.set_avoid(mv[1])
			if args[i] == "--reveal":
				for si in range(g.db.systems.size()):
					g.galaxy.reveal(si, 2)
	if not OVERLAYS.has(str(st.get("overlay", ""))):
		st.overlay = "territory"
	add_to_group("galaxy_map")
	goal_gz = float(st.get("goal_gz", st.gz))
	goal_pan = st.get("goal_pan")    # controls.gd: WASD and the right stick pan the map
	sys_sel = clampi(int(st.sys), 0, g.db.systems.size() - 1)
	planet_sel = int(st.planet)
	zoom = float(st.level)
	zoom_target = zoom
	_make_dust()
	backdrop = Layer.new()
	backdrop.fn = draw_backdrop
	borders = Borders.new(g)
	for c in [backdrop, borders]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.show_behind_parent = true
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(c)

func overlay() -> String:
	return str(st.overlay)

func set_overlay(o: String):
	st.overlay = o

## Atlas frame (galaxy units): the 16:10 frame of docs/galaxy/reference_map.png,
## x -1..1, y -0.625..0.625 (galaxy/atlas.gd to_galaxy). A seeded dev galaxy
## that spills past it widens the fit to its bounding box.
const FRAME := Rect2(-1.0, -0.625, 2.0, 1.25)
## The baked backdrop covers the frame plus a margin so panning stays inside
## the nebula.
const NEB_RECT := Rect2(-1.3, -0.85, 2.6, 1.7)
const NEB_W := 384
const NEB_H := 252
const C_HIGHWAY := Color("#3fe3ff")
const C_LANE := Color(0.86, 0.9, 1.0)
const C_PASSAGE := Color("#ffe14d")
const C_CORRIDOR := Color("#ff5a4a")
const C_LINE := Color("#5aa8ff")       # your own freight line
const C_BLOCKED := Color("#ff4a6a")    # blockaded or closed route (routes.gd status)
const C_GATE := Color("#f6e3a6")
const C_GOLD := Color("#f6e3a6")
## Region tints in the nebula (atlas region keys, tools/content_atlas.py).
const REGION_TINT := {
	"crucible": Color("#9a5a22"), "veil": Color("#7a2ab0"), "gulf": Color("#2a3a8a"),
	"narrows": Color("#b07020"), "north_bank": Color("#4a3a7a"), "south_bank": Color("#6a2a8a"),
	"graveyard": Color("#8a5a24"), "maelstrom": Color("#8a2aa0"),
}
## Baked once per galaxy and shared by every map the window builds.
static var neb_tex: Texture2D
static var neb_key := ""
static var glow_tex: Texture2D

## Starfield dust and the nebula texture behind the systems.
func _make_dust():
	var rng := RandomNumberGenerator.new()
	rng.seed = int(g.S.get("galaxy", {}).get("seed", 1))
	for i in range(700):
		var q := Vector2(rng.randf_range(NEB_RECT.position.x, NEB_RECT.end.x), rng.randf_range(NEB_RECT.position.y, NEB_RECT.end.y))
		dust.append([q, rng.randf(), rng.randf()])
	if glow_tex == null:
		var gt := GradientTexture2D.new()
		gt.width = 64
		gt.height = 64
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gr.add_point(0.35, Color(1, 1, 1, 0.35))
		gt.gradient = gr
		glow_tex = gt
	bake_nebula()

## Bake the nebula: two noise fields (FastNoiseLite, native) tinted by a low
## resolution field of the atlas regions' blobs, composed once into an RGB8
## texture. ~NEB_W x NEB_H pixels, a few tens of ms; cached per galaxy.
func bake_nebula():
	var gseed := int(g.S.get("galaxy", {}).get("seed", 1))
	var key := "%d:%d" % [gseed, g.db.systems.size()]
	if neb_tex != null and neb_key == key:
		return
	var n1 := FastNoiseLite.new()
	n1.seed = gseed
	n1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n1.fractal_type = FastNoiseLite.FRACTAL_FBM
	n1.fractal_octaves = 5
	n1.frequency = 0.011
	var n2 := FastNoiseLite.new()
	n2.seed = gseed + 7
	n2.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n2.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n2.fractal_octaves = 4
	n2.frequency = 0.018
	var a1: PackedByteArray = n1.get_image(NEB_W, NEB_H).get_data()
	var a2: PackedByteArray = n2.get_image(NEB_W, NEB_H).get_data()
	# region tint field at 1/8 resolution, upscaled bilinear
	var tw := NEB_W / 8
	var th := NEB_H / 8
	var tint := Image.create(tw, th, false, Image.FORMAT_RGB8)
	var blobs: Array = []
	var aspect := 1.6
	if g.db.data.has("ATLAS") and g.db.is_atlas():
		aspect = float(g.db.data.ATLAS.get("aspect", 1.6))
		for r in g.db.data.ATLAS.regions:
			var col: Color = REGION_TINT.get(str(r.key), Color("#3a2a6a"))
			for b in r.blobs:
				var c := Vector2((float(b[0]) - 50.0) / 50.0, (float(b[1]) - 50.0) / 50.0 / aspect)
				blobs.append([c, float(b[2]) / 50.0 * 1.6, col])
	for y in range(th):
		for x in range(tw):
			var q := NEB_RECT.position + Vector2((x + 0.5) / tw * NEB_RECT.size.x, (y + 0.5) / th * NEB_RECT.size.y)
			var c := Color(0.16, 0.09, 0.30)  # a purple wash everywhere
			for b in blobs:
				var d: float = q.distance_to(b[0]) / float(b[1])
				var k := exp(-d * d * 1.6)
				c = c.lerp(b[2], clampf(k, 0.0, 1.0) * 0.9)
			tint.set_pixel(x, y, c)
	tint.resize(NEB_W, NEB_H, Image.INTERPOLATE_CUBIC)
	var tb: PackedByteArray = tint.get_data()
	var out := PackedByteArray()
	out.resize(NEB_W * NEB_H * 3)
	for i in range(NEB_W * NEB_H):
		var v1 := a1[i] / 255.0
		var v2 := a2[i] / 255.0
		var cloud := v1 * v1 * 1.1 + pow(v2, 3.0) * 0.45
		for ch in range(3):
			var base := 0.012 if ch < 2 else 0.04
			out[i * 3 + ch] = int(clampf(base + tb[i * 3 + ch] / 255.0 * cloud * 1.15, 0.0, 1.0) * 255.0)
	neb_tex = ImageTexture.create_from_image(Image.create_from_data(NEB_W, NEB_H, false, Image.FORMAT_RGB8, out))
	neb_key = key

func _process(dt):
	zoom = lerpf(zoom, zoom_target, minf(1.0, dt * 6.0))
	_held_input(dt)
	_glide(dt)
	st.level = zoom_target
	queue_redraw()
	backdrop.queue_redraw()
	var a := 1.0 - zoom
	if a > 0.02:
		# ownership moves on strategy steps (seconds apart): look twice a second
		var now := Time.get_ticks_msec()
		if now >= border_check:
			border_check = now + 500
			if borders.ensure():
				name_key = ""
		var r0 := to_screen(Borders.RECT.position)
		var r1 := to_screen(Borders.RECT.end)
		borders.show_field(Rect2(r0, r1 - r0), a * (1.0 if overlay() == "territory" else 0.35))
	else:
		borders.show_field(Rect2(), 0.0)

func thumb(pi: int) -> Texture2D:
	if not thumbs.has(pi):
		var p: Dictionary = g.db.planets[pi]
		# painted once: the map itself is made anew each time you open it
		var kept: Dictionary = g.get_meta("planet_thumbs", {})
		g.set_meta("planet_thumbs", kept)
		var id := [p.type, int(p.seed), Color(p.color)]
		if not kept.has(id):
			kept[id] = ImageTexture.create_from_image(P.planet_thumb(p.type, int(p.seed), 40, id[2]))
		thumbs[pi] = kept[id]
	return thumbs[pi]

# ---------------------------------------------------------------- geometry

## Fit: the 16:10 atlas frame fills the map's width at zoom 1; when the map
## is wider than 16:10 the frame's empty top and bottom edges are cropped,
## but never the systems (plus room for crowns and names), which sit between
## the header and the legend rows.
var fit_c := Vector2.ZERO
var fit_k := 1.0
var fit_size := Vector2.ZERO
const HEAD_H := 46.0
const FOOT_H := 50.0

func refit():
	if fit_size == size:
		return
	fit_size = size
	var lo := Vector2(1e9, 1e9)
	var hi := Vector2(-1e9, -1e9)
	for sy in g.db.systems:
		lo = lo.min(sy.pos)
		hi = hi.max(sy.pos)
	var sys_box := Rect2(lo, hi - lo).grow_individual(0.04, 0.07, 0.04, 0.05)
	var box := FRAME.merge(sys_box)
	var avail_h := size.y - HEAD_H - FOOT_H
	fit_k = maxf(1.0, minf((size.x - 24.0) / box.size.x, minf(size.y / box.size.y, avail_h / sys_box.size.y)))
	# the systems' centre sits midway between the header and the legend
	fit_c = Vector2(box.get_center().x, sys_box.get_center().y - (HEAD_H - FOOT_H) * 0.5 / fit_k)

func gscale() -> float:
	return fit_k * float(st.gz)

func to_screen(p: Vector2) -> Vector2:
	refit()
	return size * 0.5 + (p - fit_c) * gscale() + st.pan

func from_screen(p: Vector2) -> Vector2:
	refit()
	return (p - size * 0.5 - st.pan) / gscale() + fit_c

func sys_screen(si: int) -> Vector2:
	return to_screen(g.db.systems[si].pos)

func planet_screen(pi: int) -> Vector2:
	var p: Dictionary = g.db.planets[pi]
	var s: Dictionary = g.db.systems[int(p.system)]
	var k := pi - int(s.first)
	var n := int(s.count)
	var r := 70.0 + k * (minf(size.x, size.y) * 0.42 - 70.0) / maxf(1, n - 1)
	var a = k * 2.1 + g.time * 0.03 / (1.0 + k * 0.4)
	return size * 0.5 + Vector2(cos(a) * r * 1.35, sin(a) * r * 0.75)

func system_at(pos: Vector2, reach := 16.0) -> int:
	var best := -1
	var bd := reach
	for si in range(g.db.systems.size()):
		var d := pos.distance_to(sys_screen(si))
		if d < bd:
			bd = d
			best = si
	return best

func select_system(si: int):
	sys_sel = si
	st.sys = si
	var pi: int = g.galaxy.entry_planet(si)
	planet_sel = pi if pi >= 0 else int(g.db.systems[si].first)
	if g.db.system_of(int(g.S.current)) == si:
		planet_sel = int(g.S.current)
	st.planet = planet_sel
	if on_select.is_valid():
		on_select.call()

func open_system(si: int):
	if si != sys_sel:
		select_system(si)
	zoom_target = 1.0
	st.level = 1.0
	if on_select.is_valid():
		on_select.call()

func close_system():
	zoom_target = 0.0
	st.level = 0.0
	if on_select.is_valid():
		on_select.call()

# ---------------------------------------------------------------- controls
## Galaxy task 2.3. Mouse: the wheel zooms about the cursor, left- or
## right-drag pans, a click selects, a double-click glides to a system (and a
## second one on the centred system opens it). Keys (rebindable, controls.gd
## "Galaxy map"): WASD or arrows pan, = and - zoom, H where you are, F focus,
## T destination, G add a stop, / search. Pad: the right stick pans, the
## triggers zoom, the system in the centre ring is selected when the stick
## lets go, X where you are, Y focus. Touch: drag with one finger, pinch with
## two (trackpad pinch and two-finger pan too).
const PAN_SPEED := 520.0      # px/s at full stick or key
const ZOOM_SPEED := 2.2       # zoom factor per second held
const DRAG_START := 6.0       # px before a press becomes a drag
const FOCUS_GZ := 2.2         # zoom a focus glides to
# glide target (Vector2, null when still): kept in gmap too, so a window
# rebuild mid-glide carries on
var goal_pan = null:
	set(v):
		goal_pan = v
		st.goal_pan = v
var goal_gz := 1.0:
	set(v):
		goal_gz = v
		st.goal_gz = v
var press_at = null           # where the left button went down
var dragging := false
var touches := {}             # finger -> position, for the pinch
var pinch_d := 0.0
var pad_moved := false
var on_search: Callable       # win_galaxy.gd: focus the search box

func zoom_about(at: Vector2, f: float):
	goal_pan = null
	var old := float(st.gz)
	var nz := clampf(old * f, GZ_MIN, GZ_MAX)
	# keep the galaxy point under the cursor fixed
	var c := size * 0.5
	st.pan = at - c - (at - c - st.pan) * (nz / old)
	st.gz = nz

## The pan that puts a galaxy point at the centre of the map.
func pan_for(p: Vector2, gz: float) -> Vector2:
	refit()
	return -(p - fit_c) * fit_k * gz

## Glide the view to a system (smoothly, in _glide).
func glide_to(si: int, gz := -1.0):
	goal_gz = clampf(gz if gz > 0.0 else float(st.gz), GZ_MIN, GZ_MAX)
	goal_pan = pan_for(g.db.systems[si].pos, goal_gz)

func _glide(dt: float):
	if goal_pan == null:
		return
	var k := minf(1.0, dt * 7.0)
	st.gz = lerpf(float(st.gz), goal_gz, k)
	st.pan = (st.pan as Vector2).lerp(goal_pan, k)
	if (st.pan as Vector2).distance_to(goal_pan) < 0.5 and absf(float(st.gz) - goal_gz) < 0.002:
		st.pan = goal_pan
		st.gz = goal_gz
		goal_pan = null

## Whether a system sits at the centre of the view (and the view is still).
func centred(si: int) -> bool:
	return goal_pan == null and sys_screen(si).distance_to(size * 0.5) < 24.0

## The current-location key: back to the galaxy level, your system selected
## and centred.
func focus_here():
	var here: int = g.db.system_of(int(g.S.current))
	if zoom_target > 0.5:
		close_system()
	select_system(here)
	glide_to(here, maxf(float(st.gz), 1.6))

## Focus: glide to the selected system; when it is already centred, open it.
func focus_selected():
	if zoom_target > 0.5:
		return
	if centred(sys_sel):
		open_system(sys_sel)
	else:
		glide_to(sys_sel, maxf(float(st.gz), FOCUS_GZ))

## Search: known systems whose name contains the text, best match first
## (names that start with it, then the rest, alphabetical).
func search(q: String) -> Array:
	q = q.strip_edges().to_lower()
	if q == "":
		return []
	var starts: Array = []
	var rest: Array = []
	for si in range(g.db.systems.size()):
		if g.intel.level(si) < 1:
			continue
		var nm := str(g.db.systems[si].name).to_lower()
		if nm.begins_with(q) or nm.begins_with("the " + q):
			starts.append(si)
		elif nm.contains(q):
			rest.append(si)
	var by_name := func(x, y): return str(g.db.systems[x].name) < str(g.db.systems[y].name)
	starts.sort_custom(by_name)
	rest.sort_custom(by_name)
	return starts + rest

## Jump the map to a system found by search or the "Go to" list.
func go_to(si: int):
	if zoom_target > 0.5:
		close_system()
	select_system(si)
	glide_to(si, maxf(float(st.gz), FOCUS_GZ))

## Plot: the selected system becomes the destination, or is added as the
## next stop (galaxy.gd plan). Systems you know nothing of can't be plotted.
func can_plot(si: int) -> bool:
	return g.intel.level(si) >= 1 and si != g.db.system_of(int(g.S.current))

func set_dest(si: int):
	if not can_plot(si):
		return
	g.galaxy.plan_dest(si)
	if on_select.is_valid():
		on_select.call()

func add_stop(si: int):
	if not can_plot(si):
		return
	g.galaxy.plan_add(si)
	if on_select.is_valid():
		on_select.call()

func typing() -> bool:
	if not is_inside_tree():
		return false
	var fo := get_viewport().gui_get_focus_owner()
	return fo is LineEdit or fo is TextEdit

func _pad() -> bool:
	return g.get("controls") != null and str(g.controls.device) == "pad"

## Held input, every frame: pan with WASD (or the right stick on a pad),
## zoom with the zoom keys or triggers.
func _held_input(dt: float):
	if not is_visible_in_tree() or zoom_target > 0.5 or (g.ui != null and g.ui.blocking()):
		return
	var pad := _pad()
	if pad:
		hover = system_at(size * 0.5, 40.0)
	if typing():
		return
	var v := Vector2.ZERO
	if pad:
		v = Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down", 0.25)
	elif InputMap.has_action("move_left"):
		v = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if v != Vector2.ZERO:
		goal_pan = null
		st.pan = (st.pan as Vector2) - v * PAN_SPEED * dt
		pad_moved = pad
	elif pad_moved:
		# the stick let go: pick the system in the centre ring
		pad_moved = false
		var si := system_at(size * 0.5, 40.0)
		if si >= 0 and si != sys_sel:
			select_system(si)
	if InputMap.has_action("map_zoom_in"):
		var z := Input.get_action_strength("map_zoom_in") - Input.get_action_strength("map_zoom_out")
		if absf(z) > 0.05:
			zoom_about(size * 0.5, pow(ZOOM_SPEED, z * dt))

func _unhandled_input(e):
	if not (e is InputEventKey or e is InputEventJoypadButton) or not is_visible_in_tree():
		return
	if g.get("controls") == null or (g.ui != null and g.ui.blocking()):
		return
	var c = g.controls
	if c.hit(e, "map_here"):
		focus_here()
	elif c.hit(e, "map_focus"):
		focus_selected()
	elif c.hit(e, "map_search"):
		if on_search.is_valid():
			on_search.call()
	elif c.hit(e, "map_dest"):
		set_dest(sys_sel)
	elif c.hit(e, "map_waypoint"):
		add_stop(sys_sel)
	else:
		return
	get_viewport().set_input_as_handled()

func _gui_input(e):
	if e is InputEventMagnifyGesture:
		if zoom_target < 0.5:
			zoom_about(e.position, e.factor)
		accept_event()
		return
	if e is InputEventPanGesture:
		if zoom_target < 0.5:
			goal_pan = null
			st.pan = (st.pan as Vector2) - e.delta * 6.0
		accept_event()
		return
	if e is InputEventScreenTouch:
		# the first finger also arrives as a mouse: the pinch only needs both
		if e.pressed:
			touches[e.index] = e.position
		else:
			touches.erase(e.index)
		pinch_d = 0.0
		return
	if e is InputEventScreenDrag:
		touches[e.index] = e.position
		if touches.size() >= 2 and zoom_target < 0.5:
			var ks: Array = touches.keys()
			var p1: Vector2 = touches[ks[0]]
			var p2: Vector2 = touches[ks[1]]
			var d := p1.distance_to(p2)
			if pinch_d > 0.0 and d > 1.0:
				zoom_about((p1 + p2) * 0.5, d / pinch_d)
			pinch_d = d
			dragging = true      # a pinch never ends in a select
			accept_event()
		return
	if e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			if zoom_target > 0.5:
				pass
			elif float(st.gz) >= GZ_MAX - 0.01:
				var si := system_at(e.position)
				if si >= 0:
					open_system(si)
			else:
				zoom_about(e.position, 1.15)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if zoom_target > 0.5:
				close_system()
			else:
				zoom_about(e.position, 1.0 / 1.15)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				press_at = e.position
				dragging = false
				if zoom_target < 0.5:
					if e.double_click:
						press_at = null
						var si := system_at(e.position)
						if si >= 0:
							var was := centred(si)
							if si != sys_sel:
								select_system(si)
							if was:
								open_system(si)
							else:
								glide_to(si, maxf(float(st.gz), FOCUS_GZ))
				else:
					var s: Dictionary = g.db.systems[sys_sel]
					for pi in range(int(s.first), int(s.first) + int(s.count)):
						if e.position.distance_to(planet_screen(pi)) < 24.0:
							planet_sel = pi
							st.planet = pi
							if on_select.is_valid():
								on_select.call()
			else:
				# a click (not a drag) selects on release
				if press_at != null and not dragging and zoom_target < 0.5:
					var si := system_at(e.position)
					if si >= 0:
						select_system(si)
				press_at = null
				dragging = false
		accept_event()
	elif e is InputEventMouseMotion:
		if zoom_target < 0.5:
			var right: bool = (e.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0
			var left: bool = (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0 and press_at != null
			var delta: Vector2 = e.relative
			if left and not dragging and e.position.distance_to(press_at) > DRAG_START:
				dragging = true
				delta = e.position - press_at
			if right or (left and dragging):
				goal_pan = null
				st.pan = (st.pan as Vector2) + delta
				accept_event()
		if not _pad():
			hover = system_at(e.position) if zoom_target < 0.5 else -1

# ----------------------------------------------------------------- drawing

func fnt() -> Font:
	return g.ui.ui_bold

func txt(p: Vector2, s: String, col: Color, size_k := 8, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0):
	var f := fnt()
	var fz: int = g.ui.fs(size_k)
	if align == HORIZONTAL_ALIGNMENT_CENTER and w > 0.0:
		draw_string_outline(f, p + Vector2(-w * 0.5, 0), s, align, w, fz, 4, Color(0, 0, 0, col.a * 0.85))
		draw_string(f, p + Vector2(-w * 0.5, 0), s, align, w, fz, col)
	else:
		draw_string_outline(f, p, s, align, w, fz, 4, Color(0, 0, 0, col.a * 0.85))
		draw_string(f, p, s, align, w, fz, col)

func text_w(s: String, size_k := 8) -> float:
	return fnt().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, g.ui.fs(size_k)).x

func dashed(a: Vector2, b: Vector2, col: Color, w := 1.0, dash := 5.0):
	var d := a.distance_to(b)
	if d < 1.0:
		return
	var dir := (b - a) / d
	var t := 0.0
	while t < d:
		draw_line(a + dir * t, a + dir * minf(d, t + dash), col, w)
		t += dash * 2.0

func owner_color(o: String) -> Color:
	if o == "player":
		return C_YOU
	if o == "":
		return C_FREE
	return g.factions.color(o)

func owner_name(o: String) -> String:
	if o == "player":
		return "You"
	if o == "":
		return "Unclaimed"
	return str(g.factions.def(o).get("short", o))

func anim() -> float:
	return Time.get_ticks_msec() / 1000.0

## Backdrop layer: the dark fill, the baked nebula and starfield dust.
func draw_backdrop(c: Control):
	c.draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.02, 0.05))
	var a := 1.0 - zoom
	if a <= 0.02:
		return
	refit()
	# The nebula and dust fill the whole view, past the baked rect: the texture
	# repeats mirrored (no seams) and the dust repeats tile by tile, so zooming
	# out or panning never shows the backdrop's edge.
	var w0 := from_screen(Vector2.ZERO)
	var w1 := from_screen(size)
	if neb_tex != null:
		var px := Vector2(NEB_W, NEB_H) / NEB_RECT.size
		var s0 := (w0 - NEB_RECT.position) * px
		var s1 := (w1 - NEB_RECT.position) * px
		c.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
		c.draw_texture_rect_region(neb_tex, Rect2(Vector2.ZERO, size), Rect2(s0, s1 - s0), Color(1, 1, 1, a), false, false)
	var tx0 := floori((w0.x - NEB_RECT.position.x) / NEB_RECT.size.x)
	var tx1 := floori((w1.x - NEB_RECT.position.x) / NEB_RECT.size.x)
	var ty0 := floori((w0.y - NEB_RECT.position.y) / NEB_RECT.size.y)
	var ty1 := floori((w1.y - NEB_RECT.position.y) / NEB_RECT.size.y)
	for ty in range(ty0, ty1 + 1):
		for tx in range(tx0, tx1 + 1):
			var off := Vector2(tx * NEB_RECT.size.x, ty * NEB_RECT.size.y)
			for d in dust:
				var p := to_screen(d[0] + off)
				if p.x < 0 or p.y < 0 or p.x > size.x or p.y > size.y:
					continue
				var tw: float = 0.25 + 0.45 * float(d[1])
				var big := float(d[2]) > 0.94
				c.draw_rect(Rect2(p.floor(), Vector2.ONE * (2.0 if big else 1.0)), Color(0.8, 0.84, 1.0, tw * (0.8 if big else 0.55) * a))

func _draw():
	var a := 1.0 - zoom
	if a > 0.02:
		draw_galaxy(a)
	if zoom > 0.02:
		draw_system(zoom)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.24, 0.29, 0.35, 0.8), false, 1.0)

func draw_galaxy(a: float):
	var t := anim()
	refit()
	place_labels(g.db.system_of(int(g.S.current)))
	draw_regions(a)
	var ov := overlay()
	if ov == "territory":
		draw_faction_names(a)
	var here: int = g.db.system_of(int(g.S.current))
	draw_lanes(a, ov)
	# route preview
	if sys_sel != here and g.intel.level(sys_sel) >= 1:
		var r: Array = g.galaxy.route(here, sys_sel, false)
		for i in range(r.size() - 1):
			dashed(sys_screen(int(r[i])), sys_screen(int(r[i + 1])), Color(1.0, 0.82, 0.4, 0.9 * a), 2.0, 4.0)
		if r.is_empty() and g.galaxy.drive_jump(sys_sel):
			# a direct jump drive jump (routes.gd, task 4.3)
			dashed(sys_screen(here), sys_screen(sys_sel), Color(0.78, 0.6, 1.0, 0.9 * a), 2.0, 7.0)
	draw_plan(a, here, t)
	draw_mission_route(a, t)
	draw_overlay_under(a, ov, t)
	for si in range(g.db.systems.size()):
		draw_star(si, a, ov, here, t)
	draw_overlay_over(a, ov, t)
	draw_marks(a, ov)
	draw_mission_systems(a, t)
	if _pad():
		# the pad's centre ring: the system in it is selected when the stick lets go
		var c := size * 0.5
		draw_arc(c, 40.0, 0, TAU, 40, Color(0.55, 0.85, 1.0, 0.35 * a), 1.0, true)
		for q in range(4):
			var d := Vector2.from_angle(q * PI * 0.5)
			draw_line(c + d * 34.0, c + d * 46.0, Color(0.55, 0.85, 1.0, 0.7 * a), 2.0)
	# header and legend
	draw_header(a, ov)
	draw_legend(a, ov)

## Your plotted route (task 2.3): a bright line through every stop, each stop
## numbered and the destination marked. The planner (task 4.4) picks the
## path by profile: the other profiles' routes show dashed in their own
## colours where they differ, and refuel stops get a FUEL tag.
func draw_plan(a: float, here: int, t: float):
	if g.galaxy.plan().is_empty():
		return
	var pl = g.planner
	var res: Dictionary = pl.current()
	var path: Array = res.path
	var cur: String = pl.mode()
	var mine := {}
	for i in range(path.size() - 1):
		mine[_pk(int(path[i]), int(path[i + 1]))] = true
	for m in pl.ORDER:
		if m == cur:
			continue
		var alt: Array = pl.current(m).path
		var col: Color = pl.profile_col(m)
		for i in range(alt.size() - 1):
			if mine.has(_pk(int(alt[i]), int(alt[i + 1]))):
				continue
			dashed(sys_screen(int(alt[i])), sys_screen(int(alt[i + 1])), Color(col, 0.85 * a), 2.0, 6.0)
	var col0 := C_DEST
	for i in range(path.size() - 1):
		var p1 := sys_screen(int(path[i]))
		var p2 := sys_screen(int(path[i + 1]))
		if res.drive.has(i):
			dashed(p1, p2, Color(0.78, 0.6, 1.0, 0.95 * a), 2.0, 7.0)
			continue
		draw_line(p1, p2, Color(col0, 0.22 * a), 7.0, true)
		draw_line(p1, p2, Color(col0, 0.95 * a), 2.0, true)
	var stops: Array = g.galaxy.plan()
	for k in range(stops.size()):
		var p := sys_screen(int(stops[k]))
		var last := k == stops.size() - 1
		draw_arc(p, 13.0 + 1.5 * sin(t * 3.0 + k), 0, TAU, 32, Color(C_DEST, a), 2.0, true)
		var tag := "DEST" if last else "STOP %d" % (k + 1)
		txt(p + Vector2(16, -12), tag, Color(C_DEST, a), 7)
	for si in res.refuel:
		if int(si) == here or stops.has(int(si)):
			continue
		var p := sys_screen(int(si))
		draw_arc(p, 11.0, 0, TAU, 24, Color(C_HIGHWAY, 0.9 * a), 1.5, true)
		txt(p + Vector2(16, -12), "FUEL", Color(C_HIGHWAY, a), 7)

static func _pk(x: int, y: int) -> int:
	return mini(x, y) * 1000 + maxi(x, y)

# ------------------------------------------------------------ missions (v0.55)

const MM = preload("res://src/ui/mission_marks.gd")

## The tracked job's route from here (mission_marks.gd): a solid line in the
## mission colour with chevrons running toward its system.
func draw_mission_route(a: float, t: float):
	if g.get("marks") == null:
		return
	var r: Array = g.marks.route()
	for i in range(r.size() - 1):
		var p1 := sys_screen(int(r[i]))
		var p2 := sys_screen(int(r[i + 1]))
		draw_line(p1, p2, Color(MM.MISSION, 0.35 * a), 5.0)
		draw_line(p1, p2, Color(MM.MISSION, 0.9 * a), 2.0)
		var d := p1.distance_to(p2)
		if d < 30.0:
			continue
		var dir := (p2 - p1) / d
		var n := dir.orthogonal() * 4.0
		var off := fposmod(t * 22.0, 18.0)
		var s := 12.0 + off
		while s < d - 12.0:
			var q := p1 + dir * s
			draw_polyline(PackedVector2Array([q - dir * 4.0 + n, q, q - dir * 4.0 - n]), Color(1, 1, 1, 0.85 * a), 1.5)
			s += 18.0

## Diamonds by every system with a job in it; the tracked job's system gets
## a pulsing ring and its label.
func draw_mission_systems(a: float, t: float):
	if g.get("marks") == null:
		return
	var by := {}
	for m in g.marks.targets():
		by[int(m.si)] = (by.get(int(m.si), []) as Array) + [m]
	var tr: Dictionary = g.marks.tracked()
	for si in by:
		var p := sys_screen(int(si))
		if p.x < -40 or p.y < -40 or p.x > size.x + 40 or p.y > size.y + 40:
			continue
		var list: Array = by[si]
		var is_t: bool = not tr.is_empty() and int(tr.si) == int(si)
		var col: Color = MM.MISSION if is_t else list[0].col
		var dp := p + Vector2(-14, -12)
		MM.diamond(self, dp, 5.0, Color(col, a), true, 1.0)
		if list.size() > 1:
			txt(dp + Vector2(-16, 4), str(list.size()), Color(col, a), 8)
		if is_t:
			var pr := 22.0 + 3.0 * sin(t * 4.0)
			for q in range(4):
				var ang := q * PI * 0.5 + t * 0.6
				draw_arc(p, pr, ang, ang + 0.9, 8, Color(MM.MISSION, 0.9 * a), 2.0)
			# a small tag above the ring: the full label is in the side panel
			var lab := "MISSION"
			var tw := text_w(lab) + 10.0
			var tp := p + Vector2(0, -pr - 14.0)
			draw_rect(Rect2(tp - Vector2(tw * 0.5, 9), Vector2(tw, 13)), Color(0.05, 0.02, 0.06, 0.85 * a))
			draw_rect(Rect2(tp - Vector2(tw * 0.5, 9), Vector2(tw, 13)), Color(MM.MISSION, 0.9 * a), false, 1.0)
			txt(tp + Vector2(0, 2), lab, Color(MM.MISSION, a), 7, HORIZONTAL_ALIGNMENT_CENTER, tw)

## System view: a diamond by each planet with a job, the tracked planet
## ringed with the job's label above it.
func draw_mission_planets(z: float):
	if g.get("marks") == null:
		return
	var tr: Dictionary = g.marks.tracked()
	var seen := {}
	for m in g.marks.in_system(sys_sel):
		var pi := int(m.wi)
		if pi < 0:
			continue
		var p := planet_screen(pi)
		var is_t: bool = not tr.is_empty() and str(tr.key) == str(m.key)
		var k: int = int(seen.get(pi, 0))
		seen[pi] = k + 1
		MM.diamond(self, p + Vector2(-27 - k * 9, -20), 4.0, Color(MM.MISSION if is_t else m.col, z), true, 1.0)
		if is_t:
			var pr := 33.0 + 2.5 * sin(anim() * 4.0)
			MM.diamond(self, p, pr, Color(MM.MISSION, 0.9 * z), false, 2.0)
			var lab := str(tr.label)
			txt(p + Vector2(0, -38), lab, Color(MM.MISSION, z), 8, HORIZONTAL_ALIGNMENT_CENTER, maxf(120.0, text_w(lab) + 10.0))

## Place system names so they never overlap each other or a star: the most
## important systems pick first, each tries below, above, right, then left;
## a name with no free spot is left out (hover or select it to see it).
var labels := {}
var label_rects: Array = []
func place_labels(here: int):
	labels.clear()
	var order: Array = []
	var stars: Array = []
	for si in range(g.db.systems.size()):
		if g.intel.level(si) < 1:
			continue
		var p := sys_screen(si)
		if p.x < -40 or p.y < -40 or p.x > size.x + 40 or p.y > size.y + 40:
			continue
		order.append(si)
		# overlays that mark the space above a star keep labels out of it
		var up := 30.0 if overlay() in ["resources", "trade", "colonies", "danger", "security", "discoveries"] else 12.0
		if bool(g.db.systems[si].capital):
			up = maxf(up, 30.0)  # crown or START tag
		var hw := 26.0 if bool(g.db.systems[si].get("start", false)) else 12.0
		stars.append(Rect2(p - Vector2(hw, up), Vector2(hw * 2.0, 12.0 + up)))
	var prio := func(si: int) -> float:
		var v := float(g.db.systems[si].value)
		if si == here or si == sys_sel or si == hover:
			v += 1e6
		if bool(g.db.systems[si].capital):
			v += 1e4
		return v
	order.sort_custom(func(x, y): return prio.call(x) > prio.call(y))
	# adaptive labels (task 2.3): zoomed out, only the most important names
	var budget := label_budget(order.size())
	var stops: Array = g.galaxy.plan()
	var h := float(g.ui.fs(8))
	var used: Array = [Rect2(0, 0, 380, HEAD_H - 4.0), Rect2(0, size.y - FOOT_H, size.x, FOOT_H)]
	var shown := 0
	for si in order:
		var must: bool = si == here or si == sys_sel or si == hover or stops.has(si)
		if shown >= budget and not must:
			continue
		var p := sys_screen(si)
		var w := text_w(str(g.db.systems[si].name)) + 4.0
		for off in [Vector2(0, 26), Vector2(0, -16), Vector2(14 + w * 0.5, 5), Vector2(-14 - w * 0.5, 5), Vector2(14 + w * 0.5, 19), Vector2(-14 - w * 0.5, 19), Vector2(0, 40)]:
			var base: Vector2 = p + off
			var r := Rect2(base + Vector2(-w * 0.5, -h + 2), Vector2(w, h))
			var ok := r.position.x >= 2 and r.end.x <= size.x - 2
			if ok:
				for u in used:
					if r.intersects(u):
						ok = false
						break
			if ok:
				for sr in stars:
					if r.intersects(sr):
						ok = false
						break
			if ok:
				used.append(r)
				labels[si] = base
				shown += 1
				break
	label_rects = used.slice(2) + stars

## How many names fit the zoom: every known name from the default zoom in,
## fewer as you zoom out, and never more than the map's area holds.
func label_budget(n: int) -> int:
	var gz := float(st.gz)
	var k := clampf((gz - 0.55) / 0.45, 0.3, 1.0)
	var room := int(size.x * size.y / 9000.0 * gz * gz)
	return maxi(6, mini(int(ceil(n * k)), room))

## Route records to draw: the atlas routes (hidden passages too), or the
## seeded galaxy's plain lanes.
func route_list() -> Array:
	if not g.db.routes.is_empty():
		return g.db.routes
	var out: Array = []
	for l in g.db.lanes:
		out.append({"ia": int(l[0]), "ib": int(l[1]), "cls": "lane", "hidden": false, "charted": true, "id": ""})
	return out

## A hidden passage stays invisible until the player knows it: discovered
## (the galaxy state's "passages") or plotted by your jump drive (routes.gd).
func passage_known(r: Dictionary) -> bool:
	var rec: Dictionary = g.routes.of(str(r.get("id", ""))) if g.get("routes") != null else {}
	return not rec.is_empty() and g.intel.route_known(rec)

## Uncharted space (the Eastern Gulf): drawn dim and dashed until charted.
func uncharted(si: int) -> bool:
	return str(g.db.systems[si].get("territory", "")) == "uncharted"

func draw_lanes(a: float, ov: String):
	var bmax := 1.0
	for s in g.db.systems:
		bmax = maxf(bmax, float(s.betweenness))
	var glow := 0.75 + 0.25 * sin(anim() * 1.6)
	for r in route_list():
		var i: int = int(r.ia)
		var j: int = int(r.ib)
		var cls := str(r.cls)
		if bool(r.hidden):
			if passage_known(r):
				draw_passage(sys_screen(i), sys_screen(j), C_CORRIDOR if cls == "corridor" else C_PASSAGE, a)
			continue
		var ki: int = g.intel.level(i)
		var kj: int = g.intel.level(j)
		if ki < 1 and kj < 1:
			continue
		var p1 := sys_screen(i)
		var p2 := sys_screen(j)
		if ki < 1 or kj < 1 or not bool(r.charted):
			dashed(p1, p2, Color(0.6, 0.7, 0.9, 0.3 * a), 1.0, 3.0)
			continue
		if g.routes.status(r) != "open":
			# blockaded, or an unstable route outside its window (routes.gd)
			dashed(p1, p2, Color(C_BLOCKED, 0.85 * a), 2.0, 5.0)
			continue
		if ov == "trade":
			var k := (float(g.db.systems[i].betweenness) + float(g.db.systems[j].betweenness)) / (2.0 * bmax)
			draw_line(p1, p2, Color(1.0, 0.78, 0.35, (0.25 + 0.65 * k) * a), 1.0 + 4.0 * k, true)
			continue
		if cls == "highway":
			draw_line(p1, p2, Color(C_HIGHWAY, 0.10 * glow * a), 9.0, true)
			draw_line(p1, p2, Color(C_HIGHWAY, 0.22 * glow * a), 5.0, true)
			draw_line(p1, p2, Color(C_HIGHWAY.lerp(Color.WHITE, 0.3), 0.95 * a), 2.0, true)
		else:
			draw_line(p1, p2, Color(C_LANE, 0.42 * a), 1.0, true)
	# your freight line (old_line.gd), over whatever else joins the two
	for l in g.line.lanes():
		var q1 := sys_screen(int(l[0]))
		var q2 := sys_screen(int(l[1]))
		draw_line(q1, q2, Color(C_LINE, 0.16 * glow * a), 7.0, true)
		draw_line(q1, q2, Color(C_LINE, 0.9 * a), 2.0, true)

## A known hidden passage: a dashed curve bowed off the straight line, with
## an arrowhead at its far end.
func draw_passage(p1: Vector2, p2: Vector2, col: Color, a: float):
	var mid := (p1 + p2) * 0.5
	var bow := (p2 - p1).orthogonal() * 0.18
	var pts: Array = []
	for k in range(33):
		var u := k / 32.0
		pts.append(p1.lerp(mid + bow, u).lerp((mid + bow).lerp(p2, u), u))
	for k in range(0, 32, 2):
		draw_line(pts[k], pts[k + 1], Color(col, 0.9 * a), 2.0, true)
	var dir: Vector2 = (pts[32] - pts[29]).normalized()
	var tip: Vector2 = pts[32] - dir * 10.0
	var n := dir.orthogonal() * 5.0
	draw_colored_polygon(PackedVector2Array([tip + dir * 7.0, tip + n, tip - n]), Color(col, 0.95 * a))

## The Narrows is drawn as a gate diamond, not a star.
func is_gate(si: int) -> bool:
	var sy: Dictionary = g.db.systems[si]
	return str(sy.get("region", "")) == "narrows" and str(sy.archetype) == "chokepoint"

func glow(p: Vector2, r: float, col: Color):
	draw_texture_rect(glow_tex, Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

func draw_star(si: int, a: float, ov: String, here: int, t: float):
	var sy: Dictionary = g.db.systems[si]
	var p := sys_screen(si)
	if p.x < -40 or p.y < -40 or p.x > size.x + 40 or p.y > size.y + 40:
		return
	var kn: int = g.intel.level(si)
	var star := Color(sy.star)
	if kn < 1:
		glow(p, 6.0, Color(star, 0.25 * a))
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(star, 0.6 * a))
		return
	var o: String = g.galaxy.owner(si)
	var oc := owner_color(o)
	var cap := bool(sy.capital) and not bool(sy.get("start", false))
	var big := 1.3 if (cap or bool(sy.get("start", false))) else 1.0
	# the star's light: owner colour on the territory overlay, its own colour otherwise
	var lc := oc if (ov == "territory" and o != "") else star
	if uncharted(si):
		lc = Color(0.7, 0.8, 1.0)
	var tw := 0.85 + 0.15 * sin(t * 2.0 + si * 1.7)
	if is_gate(si):
		glow(p, 26.0, Color(C_GATE, 0.35 * tw * a))
		var d := 9.0
		var dia := PackedVector2Array([p + Vector2(0, -d), p + Vector2(d, 0), p + Vector2(0, d), p + Vector2(-d, 0), p + Vector2(0, -d)])
		draw_colored_polygon(dia, Color(0.05, 0.04, 0.02, 0.85 * a))
		draw_polyline(dia, Color(C_GATE, a), 2.5, true)
	elif uncharted(si):
		glow(p, 12.0, Color(lc, 0.30 * tw * a))
		draw_circle(p, 3.0, Color(0.85, 0.9, 1.0, 0.8 * a))
		draw_arc(p, 6.5, 0, TAU, 20, Color(0.7, 0.8, 1.0, 0.45 * a), 1.0, true)
	else:
		glow(p, 22.0 * big, Color(lc, 0.30 * tw * a))
		glow(p, 11.0 * big, Color(lc, 0.55 * a))
		# owner ring (all overlays): territory is never lost from view
		draw_arc(p, 8.0 * big, 0, TAU, 28, Color(oc, (0.95 if o != "" else 0.45) * a), 2.0, true)
		if bool(sy.protected) and not g.db.is_home(si):
			draw_arc(p, 11.5 * big, 0, TAU, 32, Color(oc, 0.45 * a), 1.0, true)
		draw_circle(p, 4.5 * big, Color(lc.lerp(Color.WHITE, 0.55), a))
		draw_circle(p, 2.2 * big, Color(1, 1, 1, a))
	if cap:
		draw_crown(p + Vector2(0, -19), a)
	if uncharted(si) == false:
		var mi := 0
		for m in g.mothers.known_in(si):
			draw_mother(p + Vector2(-17, -11 + mi * 11), str(m.kind), g.factions.color(str(m.fac)), a)
			mi += 1
		if si == g.fermata.si():
			draw_home_ship(p + Vector2(-17, -11 + mi * 11), a)
			mi += 1
		for m in g.dens.known_in(si):
			draw_den(p + Vector2(-17, -11 + mi * 11), a)
			mi += 1
	if bool(sy.get("start", false)):
		draw_start_tag(p + Vector2(0, -21), a)
	draw_glyph(p + Vector2(13, -11), str(sy.archetype), a)
	if si == here:
		var pr := 15.0 + 2.0 * sin(t * 3.0)
		draw_arc(p, pr, 0, TAU, 36, Color(0.5, 1.0, 0.8, 0.9 * a), 2.0, true)
	if si == sys_sel:
		for q in range(4):
			var ang := q * PI * 0.5 + PI * 0.25
			var cpos := p + Vector2.from_angle(ang) * 19.0
			draw_line(cpos, cpos + Vector2.from_angle(ang + PI * 0.75) * 6.0, Color(1, 0.85, 0.45, a), 2.0)
			draw_line(cpos, cpos + Vector2.from_angle(ang - PI * 0.75) * 6.0, Color(1, 0.85, 0.45, a), 2.0)
	var name_col := Color(1, 1, 1, a) if (si == sys_sel or si == hover or si == here) else Color(0.9, 0.93, 0.97, 0.92 * a)
	if uncharted(si) and si != sys_sel and si != hover:
		name_col = Color(0.75, 0.8, 0.9, 0.75 * a)
	if g.festivals.text(si) != "":
		draw_festival(p + Vector2(17, 9), a, t)
	if g.broadside.cup.text(si) != "":
		draw_cup(p + Vector2(17, 9), a, t)
	if labels.has(si):
		txt(labels[si], str(sy.name), name_col, 8, HORIZONTAL_ALIGNMENT_CENTER, 220)

## A festival (stations/festivals.gd): a lantern for Song Night, a flower for The
## Bloom. Steady while it is only announced, breathing light once it is on.
func draw_festival(p: Vector2, a: float, t: float):
	var kind := str(g.festivals.cur().kind)
	var c: Color = g.festivals.COL[kind]
	if g.festivals.phase() == "on":
		glow(p, 17.0 + 3.0 * sin(t * 2.2), Color(c, 0.6 * a))
	draw_circle(p, 7.5, Color(0.05, 0.02, 0.06, 0.88 * a))
	if kind == "song":
		draw_colored_polygon(PackedVector2Array([p + Vector2(-1.6, -4.2), p + Vector2(1.6, -4.2), p + Vector2(3.6, -0.6), p + Vector2(2.0, 3.0), p + Vector2(-2.0, 3.0), p + Vector2(-3.6, -0.6)]), Color(c, a))
		draw_line(p + Vector2(0, 3.0), p + Vector2(0, 5.6), Color(c, a), 1.2, true)
		draw_line(p + Vector2(0, -5.8), p + Vector2(0, -4.0), Color(c, a), 1.2, true)
	else:
		for i in range(6):
			draw_circle(p + Vector2.from_angle(i * TAU / 6.0 + 0.3) * 3.4, 2.0, Color(c, a))
		draw_circle(p, 1.7, Color(1.0, 0.86, 0.4, a))
	draw_arc(p, 7.0, 0.0, TAU, 28, Color(c, 0.7 * a), 1.0, true)

## A Broadside cup (broadside/cup.gd).
func draw_cup(p: Vector2, a: float, t: float):
	var c: Color = g.broadside.cup.COL
	if g.broadside.cup.phase() == "on":
		glow(p, 17.0 + 3.0 * sin(t * 2.2), Color(c, 0.6 * a))
	draw_circle(p, 7.5, Color(0.03, 0.05, 0.14, 0.9 * a))
	var pts := PackedVector2Array()
	for q in [[-3.0, -3.8], [3.0, -3.8], [2.4, -0.6], [0.8, 1.0], [0.8, 2.4], [2.4, 3.8], [-2.4, 3.8], [-0.8, 2.4], [-0.8, 1.0], [-2.4, -0.6]]:
		pts.append(p + Vector2(q[0], q[1]))
	draw_colored_polygon(pts, Color(C_GOLD, a))
	for s in [-1.0, 1.0]:
		draw_arc(p + Vector2(s * 3.0, -2.2), 1.5, 0.0, TAU, 10, Color(C_GOLD, a), 0.9, true)
	draw_arc(p, 7.0, 0.0, TAU, 28, Color(c, 0.8 * a), 1.0, true)

## The Fermata (home_ship.gd): a crescent in its ring.
func draw_home_ship(p: Vector2, a: float):
	var c := Color(g.fermata.COL, a)
	draw_circle(p, 5.5, Color(0.05, 0.02, 0.06, 0.85 * a))
	draw_arc(p, 5.0, 0.0, TAU, 24, Color(c, 0.6 * a), 1.0, true)
	draw_arc(p + Vector2(-1.4, 0.0), 2.8, -PI * 0.5, PI * 0.5, 12, c, 1.8, true)

## A criminal base you have found: a red hook.
func draw_den(p: Vector2, a: float):
	var c := Color("#ff4a4a", a)
	draw_circle(p, 5.5, Color(0.05, 0.02, 0.03, 0.85 * a))
	draw_line(p + Vector2(1.0, -4.0), p + Vector2(1.0, 1.0), c, 1.6, true)
	draw_arc(p + Vector2(-1.2, 1.0), 2.2, 0.0, PI, 10, c, 1.6, true)

## A mothership (an arrowhead) or a war base (a six-sided rock) at a star.
func draw_mother(p: Vector2, kind: String, col: Color, a: float):
	var pts: PackedVector2Array
	if kind == "ship":
		pts = PackedVector2Array([p + Vector2(8, 0), p + Vector2(1, 4), p + Vector2(-7, 4), p + Vector2(-5, 0), p + Vector2(-7, -4), p + Vector2(1, -4)])
	else:
		pts = PackedVector2Array([p + Vector2(6, 0), p + Vector2(3, 5), p + Vector2(-3, 4), p + Vector2(-6, 1), p + Vector2(-4, -4), p + Vector2(2, -5)])
	draw_colored_polygon(pts, Color(col.lightened(0.25), a))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.02, 0.03, 0.06, a), 1.5, true)

## Gold crown over a faction capital.
func draw_crown(cp: Vector2, a: float):
	var pts := PackedVector2Array([cp + Vector2(-7, 4), cp + Vector2(-7, -3), cp + Vector2(-3.5, 0), cp + Vector2(0, -6), cp + Vector2(3.5, 0), cp + Vector2(7, -3), cp + Vector2(7, 4)])
	glow(cp, 12.0, Color(C_GOLD, 0.35 * a))
	draw_colored_polygon(pts, Color(C_GOLD, a))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.35, 0.2, 0.02, a), 1.0, true)
	for q in [Vector2(-7, -3), Vector2(0, -6), Vector2(7, -3)]:
		draw_circle(cp + q, 1.6, Color(1, 0.95, 0.7, a))

## The START tag over the new-game system.
func draw_start_tag(c: Vector2, a: float):
	var lab := "START"
	var w := text_w(lab, 7) + 16.0
	var hh := 7.0
	var poly := PackedVector2Array([c + Vector2(-w * 0.5, 0), c + Vector2(-w * 0.5 + 5, -hh), c + Vector2(w * 0.5 - 5, -hh), c + Vector2(w * 0.5, 0), c + Vector2(w * 0.5 - 5, hh), c + Vector2(-w * 0.5 + 5, hh)])
	draw_colored_polygon(poly, Color(0.12, 0.08, 0.0, 0.9 * a))
	draw_polyline(poly + PackedVector2Array([poly[0]]), Color(C_GOLD, a), 1.5, true)
	txt(c + Vector2(0, 4), lab, Color(C_GOLD, a), 7, HORIZONTAL_ALIGNMENT_CENTER, w)

## Atlas region names in spaced caps along their rotation (ATLAS.regions).
## A region named after a system (The Narrows) leaves the name to the star.
func draw_regions(a: float):
	if not (g.db.is_atlas() and g.db.data.has("ATLAS")):
		return
	var names := {}
	for sy in g.db.systems:
		names[str(sy.name)] = true
	var aspect := float(g.db.data.ATLAS.get("aspect", 1.6))
	var fz: int = g.ui.fs(9)
	for r in g.db.data.ATLAS.regions:
		if names.has(str(r.name)):
			continue
		var lp := to_screen(Vector2((float(r.label[0]) - 50.0) / 50.0, (float(r.label[1]) - 50.0) / 50.0 / aspect))
		var s := spaced(str(r.name).to_upper())
		var w := fnt().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fz).x
		# a region name never sits over a star or a system name
		var rot := deg_to_rad(float(r.rot))
		var half := Vector2(w * 0.5 * absf(cos(rot)) + fz * 0.5 * absf(sin(rot)), w * 0.5 * absf(sin(rot)) + fz * 0.5 * absf(cos(rot)))
		var box := Rect2(lp - half * 0.8, half * 1.6)
		var clear := true
		for u in label_rects:
			if box.intersects(u):
				clear = false
				break
		if not clear:
			continue
		draw_set_transform(lp, rot, Vector2.ONE)
		var rc := Color(0.78, 0.8, 0.95, 0.3 * a)
		if overlay() == "geography":
			rc = Color(Color(REGION_TINT.get(str(r.key), Color(0.6, 0.6, 0.9))).lightened(0.55), 0.85 * a)
		draw_string(fnt(), Vector2(-w * 0.5, fz * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fz, rc)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Big faction names inside their territory, in slanted caps with a glow in
## the faction's rim colour. The spot is the candidate (borders.gd) whose text
## box stays inside the territory and furthest from stars and system names;
## cached until the view or the territory changes.
var name_spots: Array = []
var name_key := ""
func layout_faction_names():
	var k := "%d|%s|%s|%s|%d" % [borders.bakes, size, st.gz, st.pan, labels.hash()]
	if k == name_key:
		return
	name_key = k
	name_spots.clear()
	var keep := Rect2(Vector2(4, HEAD_H), size - Vector2(8, HEAD_H + FOOT_H + 4))
	var obstacles: Array = label_rects.duplicate()
	obstacles.append(Rect2(0, 0, 380, HEAD_H))
	var fi := -1
	for n in borders.names:
		fi = borders.factions.find(str(n[0]))
		var lines: PackedStringArray = n[2]
		var big := int(clampf(0.05 * gscale(), float(g.ui.fs(12)), float(g.ui.fs(26))))
		for opt in [[big, true], [int(big * 0.8), true], [int(big * 0.8), false], [int(big * 0.65), false]]:
			var fz: int = opt[0]
			var shown := PackedStringArray()
			for ln in lines:
				shown.append(" ".join(ln.split("")) if opt[1] else ln)
			var w := 0.0
			for ln in shown:
				w = maxf(w, fnt().get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, fz).x)
			var hgt: float = fz * 1.05 * lines.size()
			var best := -1.0
			var bc := Vector2.ZERO
			for q in n[1]:
				var c := to_screen(q)
				var box := Rect2(c - Vector2(w, hgt) * 0.5, Vector2(w, hgt)).grow(2.0)
				if not keep.encloses(box):
					continue
				var inside := true
				for corner in [box.get_center(), Vector2(box.position.x, box.get_center().y), Vector2(box.end.x, box.get_center().y)]:
					if borders.holder(from_screen(corner)) != fi:
						inside = false
						break
				if not inside:
					continue
				var gap := 60.0
				for u in obstacles:
					if box.intersects(u):
						gap = -1.0
						break
					var dx := maxf(0.0, maxf(u.position.x - box.end.x, box.position.x - u.end.x))
					var dy := maxf(0.0, maxf(u.position.y - box.end.y, box.position.y - u.end.y))
					gap = minf(gap, maxf(dx, dy))
				if gap > best:
					best = gap
					bc = c
			if best >= 0.0:
				name_spots.append([n[0], bc, shown, fz])
				obstacles.append(Rect2(bc - Vector2(w, hgt) * 0.5, Vector2(w, hgt)))
				break

func draw_faction_names(a: float):
	layout_faction_names()
	for n in name_spots:
		var col: Color = borders.tint(str(n[0]))
		var lines: PackedStringArray = n[2]
		var c: Vector2 = n[1]
		var fz: int = n[3]
		var lh := fz * 1.05
		for i in range(lines.size()):
			var s := lines[i]
			var w := fnt().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fz).x
			var y := c.y + (i - (lines.size() - 1) * 0.5) * lh
			draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, -0.22, Vector2(c.x, y)))
			var o := Vector2(-w * 0.5, fz * 0.35)
			draw_string_outline(fnt(), o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fz, 6, Color(col, 0.18 * a))
			draw_string_outline(fnt(), o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fz, 2, Color(col.darkened(0.6), 0.8 * a))
			draw_string(fnt(), o, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fz, Color(col.lightened(0.15), 0.95 * a))
		draw_set_transform_matrix(Transform2D.IDENTITY)

func spaced(s: String) -> String:
	var out := ""
	for i in range(s.length()):
		out += s[i] + (" " if s[i] != " " else "  ")
	return out.strip_edges()

## Header: "SETTLED SPACE / 25 SYSTEMS" on an angled plate, the overlay and
## the controls under it.
func draw_header(a: float, ov: String):
	var title := spaced("SETTLED SPACE") + "   /   " + spaced("%d SYSTEMS" % g.db.systems.size())
	var w := text_w(title, 9) + 36.0
	var plate := PackedVector2Array([Vector2(0, 0), Vector2(w + 18, 0), Vector2(w, 26), Vector2(0, 26)])
	draw_colored_polygon(plate, Color(0.02, 0.04, 0.08, 0.82 * a))
	draw_polyline(PackedVector2Array([Vector2(0, 26), Vector2(w, 26), Vector2(w + 18, 0)]), Color(0.35, 0.6, 0.8, 0.8 * a), 1.0, true)
	txt(Vector2(12, 19), title, Color(0.9, 0.95, 1.0, a), 9)
	txt(Vector2(12, 40), str(OVERLAY_NAMES[ov]).to_upper() + "    " + hint_text(), Color(0.6, 0.68, 0.78, 0.9 * a), 7)

func hint_text() -> String:
	if _pad():
		return g.controls.fill("Right stick: pan   Triggers: zoom   {map_here}: where you are   {map_focus}: focus")
	return "Wheel: zoom   Drag: pan   Double-click: focus   " + (g.controls.fill("{map_here}: where you are   {map_search}: search") if g.get("controls") != null else "")

## Small archetype marks beside a star.
func draw_glyph(p: Vector2, arch: String, a: float):
	var col := Color(0.8, 0.88, 1.0, 0.85 * a)
	match arch:
		"industrial":
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), col, false, 1.0)
			draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), col)
		"junction":
			draw_line(p + Vector2(-4, 0), p + Vector2(4, 0), Color("#f6e3a6", a), 2.0)
			draw_line(p + Vector2(0, -4), p + Vector2(0, 4), Color("#f6e3a6", a), 2.0)
		"chokepoint":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -4), p + Vector2(4, -4), p, ]), col)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 4), p + Vector2(4, 4), p]), col)
		"relic":
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(4, 0), p + Vector2(0, 5), p + Vector2(-4, 0)]), Color("#c77dff", a))
		"stronghold":
			draw_colored_polygon(PackedVector2Array([p + Vector2(-5, 4), p + Vector2(-3, -4), p + Vector2(0, 1), p + Vector2(3, -4), p + Vector2(5, 4)]), Color("#ff5468", a))
		"frontier":
			draw_arc(p, 3.5, 0, TAU, 12, col, 1.0)
		"commercial":
			draw_circle(p, 4.0, Color("#f6e3a6", a))
			draw_circle(p, 2.0, Color(0.1, 0.08, 0.02, a))
		"abandoned":
			draw_line(p + Vector2(-4, -4), p + Vector2(4, 4), Color(0.7, 0.6, 0.45, a), 1.5)
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color(0.7, 0.6, 0.45, a), false, 1.0)

func gal() -> Dictionary:
	return g.galaxy.state()

## Fog for overlays (task 2.4): what an overlay may show for a system. Never
## anything for a system you know nothing of; resources and finds need a
## survey or a visit.
func ov_shows(ov: String, si: int) -> bool:
	var kn: int = g.intel.level(si)
	match ov:
		"resources":
			return kn >= 2
		"discoveries":
			return kn >= 2 or visited(si)
	return kn >= 1

func visited(si: int) -> bool:
	return gal().get("visited", {}).has(str(si)) or si == g.db.system_of(int(g.S.current))

## Finds you made in a system's belts (discoveries.gd).
func finds(si: int) -> int:
	if g.get("discoveries") == null:
		return 0
	var n := 0
	for pi in g.galaxy.planets_of(si):
		if pi < g.S.worlds.size():
			n += g.discoveries.found(pi).size()
	return n

## Geography: the atlas regions as soft tinted fields.
func draw_geography(a: float):
	if not (g.db.is_atlas() and g.db.data.has("ATLAS")):
		return
	var aspect := float(g.db.data.ATLAS.get("aspect", 1.6))
	for r in g.db.data.ATLAS.regions:
		var col: Color = REGION_TINT.get(str(r.key), Color(0.4, 0.4, 0.7))
		for b in r.get("blobs", []):
			var c := to_screen(Vector2((float(b[0]) - 50.0) / 50.0, (float(b[1]) - 50.0) / 50.0 / aspect))
			var rad := float(b[2]) / 50.0 * gscale()
			glow(c, rad * 1.5, Color(col.lightened(0.3), 0.45 * a))

func draw_overlay_under(a: float, ov: String, t: float):
	match ov:
		"geography":
			draw_geography(a)
		"discoveries":
			for si in range(g.db.systems.size()):
				if not ov_shows(ov, si):
					continue
				var p := sys_screen(si)
				if visited(si):
					draw_circle(p, 15.0, Color(0.35, 0.85, 1.0, 0.14 * a))
					draw_arc(p, 15.0, 0, TAU, 36, Color(0.35, 0.85, 1.0, 0.8 * a), 1.5, true)
				else:
					draw_arc(p, 15.0, 0, TAU, 36, Color(0.7, 0.75, 0.85, 0.45 * a), 1.0, true)
		"danger":
			# v0.60: the tiers missions are posted at in each system (no jump
			# permits, so this is how you tell safe space from deadly)
			for si in range(g.db.systems.size()):
				if not ov_shows(ov, si):
					continue
				var b: Vector2i = g.universe.mission_band(si)
				var col: Color = Tiers.col_of(b.y)
				var p := sys_screen(si)
				var r := 13.0 + 3.0 * b.y
				draw_circle(p, r, Color(col, 0.16 * a))
				draw_arc(p, r, 0, TAU, 40, Color(col, 0.7 * a), 1.5)
		"security":
			# task 6.2: ring size by police coverage; 6.3: coloured by the
			# danger to you (your standing and record)
			for si in range(g.db.systems.size()):
				if not ov_shows(ov, si):
					continue
				var col := sec_col(si)
				var p := sys_screen(si)
				var r: float = 11.0 + 0.1 * float(g.authority.coverage(si))
				draw_circle(p, r, Color(col, 0.16 * a))
				draw_arc(p, r, 0, TAU, 40, Color(col, 0.75 * a), 1.5)
		"notes":
			draw_trips(a)
		"colonies":
			for si in range(g.db.systems.size()):
				if not ov_shows(ov, si):
					continue
				var sh: float = g.galaxy.player_sector_share(si)
				if sh <= 0.0:
					continue
				var p := sys_screen(si)
				draw_arc(p, 15.0, -PI * 0.5, -PI * 0.5 + TAU * sh, 32, Color(C_YOU, a), 3.0)

func draw_overlay_over(a: float, ov: String, t: float):
	match ov:
		"discoveries":
			for si in range(g.db.systems.size()):
				if not ov_shows(ov, si):
					continue
				var n := finds(si)
				if n > 0:
					txt(sys_screen(si) + Vector2(0, -18), "%d FOUND" % n, Color(C_GOLD, a), 7, HORIZONTAL_ALIGNMENT_CENTER, 80)
		"danger":
			for si in range(g.db.systems.size()):
				if not ov_shows(ov, si):
					continue
				var b: Vector2i = g.universe.mission_band(si)
				var lbl := Tiers.name_of(b.x).to_upper() if b.x == b.y else "%s-%s" % [Tiers.name_of(b.x).to_upper(), Tiers.name_of(b.y).to_upper()]
				txt(sys_screen(si) + Vector2(0, -18), lbl, Color(Tiers.col_of(b.y), a), 8, HORIZONTAL_ALIGNMENT_CENTER, 160)
		"security":
			for si in range(g.db.systems.size()):
				if not ov_shows(ov, si):
					continue
				txt(sys_screen(si) + Vector2(0, -18), "%s %d" % [g.authority.danger_name(si).to_upper(), int(g.authority.coverage(si))], Color(sec_col(si), a), 8, HORIZONTAL_ALIGNMENT_CENTER, 160)
		"trade":
			for si in range(g.db.systems.size()):
				if not ov_shows(ov, si):
					continue
				var arch := str(g.db.systems[si].archetype)
				if arch in ["junction", "commercial"]:
					var p := sys_screen(si)
					draw_arc(p, 14.0, 0, TAU, 32, Color("#f6e3a6", a), 2.0)
					var b: float = g.galaxy.sell_bonus(int(g.db.systems[si].first))
					if b > 0.0:
						txt(p + Vector2(0, -16), "+%d%%" % int(b * 100), Color("#f6e3a6", a), 8, HORIZONTAL_ALIGNMENT_CENTER, 60)
		"resources":
			for si in range(g.db.systems.size()):
				if not ov_shows(ov, si):
					continue
				var res := {}
				for pi in g.galaxy.planets_of(si):
					for r in g.db.planets[pi].resources:
						res[int(r)] = true
				var keys: Array = res.keys()
				keys.sort_custom(func(x, y): return g.db.rarity(x) > g.db.rarity(y))
				var p := sys_screen(si) + Vector2(-((mini(6, keys.size()) * 6) / 2.0), -20)
				for j in range(mini(6, keys.size())):
					var rc: Color = g.db.rarity_color(g.db.rarity(int(keys[j])))
					draw_rect(Rect2(p + Vector2(j * 6, 0), Vector2(4, 4)), Color(rc, a))
		"colonies":
			var col = g.get("colonies")
			if col != null and col.has_method("stage"):
				for si in range(g.db.systems.size()):
					if not ov_shows(ov, si):
						continue
					var j := 0
					for pi in g.galaxy.planets_of(si):
						var stg := int(col.stage(pi))
						if stg <= 0:
							continue
						var q := sys_screen(si) + Vector2(-14 + j * 9, -24)
						if stg >= 2:
							draw_rect(Rect2(q - Vector2(3, 3), Vector2(7, 7)), Color(C_YOU, a))
						else:
							draw_circle(q, 3.0, Color(C_YOU, a))
						j += 1

## Your marks (task 7.4, map_notes.gd): a pin beside each marked star on
## every overlay; its note shows on the "Your notes" overlay, or when the
## star is selected or under the pointer.
func draw_marks(a: float, ov: String):
	if g.get("mapnotes") == null:
		return
	for m in g.mapnotes.marks():
		var si := int(m.si)
		if g.intel.level(si) < 1:
			continue
		var p := sys_screen(si)
		var col: Color = g.mapnotes.icon_col(str(m.icon))
		var head := p + Vector2(9, -15)
		draw_line(p + Vector2(3, -5), head, Color(col, 0.8 * a), 1.5, true)
		draw_colored_polygon(PackedVector2Array([head + Vector2(0, -6), head + Vector2(5, 0), head + Vector2(0, 6), head + Vector2(-5, 0)]), Color(col, a))
		draw_circle(head, 1.8, Color(0.02, 0.04, 0.08, a))
		var note := str(m.note)
		if note != "" and (ov == "notes" or si == sys_sel or si == hover):
			var short := note if note.length() <= 28 else note.substr(0, 27) + "…"
			var tp := head + Vector2(8, 4)
			draw_rect(Rect2(tp + Vector2(-3, -11), Vector2(text_w(short, 7) + 6, 15)), Color(0.02, 0.04, 0.08, 0.75 * a))
			txt(tp, short, Color(col, a), 7)

## Your recent journeys (task 7.4): a line per jump, newest brightest.
func draw_trips(a: float):
	if g.get("mapnotes") == null:
		return
	var tr: Array = g.mapnotes.trips()
	for i in range(tr.size()):
		var j: Dictionary = tr[i]
		var p1 := sys_screen(int(j.from))
		var p2 := sys_screen(int(j.to))
		var k := 1.0 - float(i) / float(maxi(1, tr.size()))
		draw_line(p1, p2, Color(C_YOU, (0.15 + 0.7 * k) * a), 1.0 + 2.0 * k, true)
		var mid := p1.lerp(p2, 0.55)
		var d := (p2 - p1).normalized()
		var n := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([mid + d * 5.0, mid - d * 3.0 + n * 4.0, mid - d * 3.0 - n * 4.0]), Color(C_YOU, (0.2 + 0.7 * k) * a))

## Security overlay colour: the danger to you (task 6.3, authority.gd
## danger()), so Clan space turns safe once the Clans are your friends and
## a Concord capital turns red when you are wanted there.
func sec_col(si: int) -> Color:
	return g.authority.danger_col(si)

func legend_items(ov: String) -> Array:
	match ov:
		"security":
			var outs: Array = []
			for k in g.authority.DANGERS:
				outs.append([Color(g.authority.DANGER_COLS[k]), str(g.authority.DANGER_NAMES[k])])
			outs.append([Color(0.8, 0.85, 0.9), "Colour = danger to you, from your standing"])
			outs.append([Color(0.8, 0.85, 0.9), "Ring size and number = police coverage"])
			return outs
		"geography":
			var outg: Array = []
			if g.db.data.has("ATLAS"):
				for r in g.db.data.ATLAS.regions:
					if REGION_TINT.has(str(r.key)):
						outg.append([Color(REGION_TINT[str(r.key)]).lightened(0.35), str(r.name).trim_prefix("The ")])
			return outg
		"discoveries":
			return [[Color(0.35, 0.85, 1.0), "Visited"], [Color(0.7, 0.75, 0.85), "Surveyed, not visited"], [C_GOLD, "Finds you made"], [C_PASSAGE, "Hidden passages you know"]]
		"danger":
			var outd: Array = []
			for i in range(Tiers.COUNT):
				outd.append([Tiers.col_of(i), Tiers.name_of(i)])
			outd.append([Color(0.8, 0.85, 0.9), "Mission tiers posted in each system"])
			return outd
		"territory":
			var out: Array = [[C_YOU, "You"]]
			for d in g.factions.DEFS:
				out.append([g.factions.color(d.key), str(d.short)])
			out.append([C_FREE, "Unclaimed"])
			out.append([Color(0.8, 0.85, 0.9), "Double ring = protected, crown = capital, arrowhead = mothership, rock = war base"])
			out.append([C_DEST, "Your route"])
			return out
		"trade":
			return [[Color("#f6e3a6"), "Junctions and free ports (+sale price)"], [Color(1.0, 0.78, 0.35), "Lane width = traffic through it"]]
		"resources":
			var out3: Array = []
			for r in range(6):
				out3.append([g.db.rarity_color(r), str(g.db.data.RARITY[r])])
			out3.append([Color(0.7, 0.75, 0.8), "Surveyed systems only"])
			return out3
		"notes":
			var outn: Array = []
			for k in g.mapnotes.ICON_ORDER:
				outn.append([g.mapnotes.icon_col(k), g.mapnotes.icon_name(k)])
			outn.append([C_YOU, "Your recent journeys"])
			return outn
		"colonies":
			return [[C_YOU, "Arc = your share of ring sectors"], [C_YOU, "Dot = station, square = Great station"]]
	return []

## Two legend rows: the overlay's key, and under it the route key the atlas
## shares with the reference map (highway, local lane, hidden passage, gate).
func draw_legend(a: float, ov: String):
	var h: float = g.ui.fs(8) + 8.0
	draw_rect(Rect2(Vector2(0, size.y - FOOT_H), Vector2(size.x, FOOT_H)), Color(0.02, 0.03, 0.06, 0.78 * a))
	draw_line(Vector2(0, size.y - FOOT_H), Vector2(size.x, size.y - FOOT_H), Color(0.35, 0.6, 0.8, 0.5 * a), 1.0)
	var x := 10.0
	var y := size.y - FOOT_H + h - 2.0
	for it in legend_items(ov):
		if x + 16.0 + text_w(str(it[1])) > size.x - 6.0:
			break      # a long key stops at the edge rather than running off
		draw_rect(Rect2(Vector2(x, y - 10), Vector2(9, 9)), Color(it[0], a))
		txt(Vector2(x + 14, y), str(it[1]), Color(0.82, 0.86, 0.92, a))
		x += 16.0 + text_w(str(it[1])) + 14.0
	x = 10.0
	y = size.y - 8.0
	var items := [["highway", "Highway"], ["lane", "Local lane"], ["passage", "Hidden passage"], ["gate", "Gate"]]
	for it in items:
		var c := Vector2(x + 14, y - 4)
		match it[0]:
			"highway":
				draw_line(c - Vector2(13, 0), c + Vector2(13, 0), Color(C_HIGHWAY, 0.25 * a), 5.0)
				draw_line(c - Vector2(13, 0), c + Vector2(13, 0), Color(C_HIGHWAY, a), 2.0)
			"lane":
				draw_line(c - Vector2(13, 0), c + Vector2(13, 0), Color(C_LANE, 0.6 * a), 1.0)
			"passage":
				dashed(c - Vector2(13, 0), c + Vector2(13, 0), Color(C_PASSAGE, a), 2.0, 3.0)
			"gate":
				var d := 5.0
				draw_polyline(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0), c + Vector2(0, -d)]), Color(C_GATE, a), 2.0)
		txt(Vector2(x + 34, y), str(it[1]), Color(0.82, 0.86, 0.92, a))
		x += 34.0 + text_w(str(it[1])) + 24.0

func draw_system(z: float):
	var s: Dictionary = g.db.systems[sys_sel]
	var c := size * 0.5
	var surveyed: bool = g.intel.level(sys_sel) >= 2
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.02, 0.05, z))
	draw_circle(c, 18.0, Color(Color(s.star), z))
	draw_circle(c, 34.0, Color(Color(s.star), 0.2 * z))
	for pi in range(int(s.first), int(s.first) + int(s.count)):
		var k := pi - int(s.first)
		var r := 70.0 + k * (minf(size.x, size.y) * 0.42 - 70.0) / maxf(1, int(s.count) - 1)
		var pts := PackedVector2Array()
		for j in range(49):
			var ang := j * TAU / 48.0
			pts.append(c + Vector2(cos(ang) * r * 1.35, sin(ang) * r * 0.75))
		draw_polyline(pts, Color(0.4, 0.5, 0.7, 0.25 * z), 1.0)
	for pi in range(int(s.first), int(s.first) + int(s.count)):
		var p := planet_screen(pi)
		if not surveyed:
			draw_circle(p, 14.0, Color(0.3, 0.35, 0.45, 0.6 * z))
			txt(p + Vector2(0, 5), "?", Color(0.9, 0.95, 1.0, z), 8, HORIZONTAL_ALIGNMENT_CENTER, 20)
			continue
		var open: bool = g.progress.planet_open(pi)
		var w: Dictionary = g.S.worlds[pi]
		var tex := thumb(pi)
		draw_texture_rect(tex, Rect2(p - Vector2(20, 20), Vector2(40, 40)), false, Color(1, 1, 1, z if open else 0.35 * z))
		if pi == int(g.S.current):
			draw_arc(p, 26.0, 0, TAU, 24, Color(0.5, 1, 0.8, z), 2.0)
		if pi == planet_sel:
			draw_arc(p, 30.0, 0, TAU, 24, Color(1, 0.88, 0.54, z), 1.0)
		txt(p + Vector2(0, 34), g.db.planets[pi].name, Color(1, 1, 1, z), 8, HORIZONTAL_ALIGNMENT_CENTER, 140)
		if open or w.done:
			var units: int = w.units.size()
			if units > 0:
				txt(p + Vector2(22, -12), str(units) + "v", Color(0.46, 0.9, 0.8, z))
			if not w.structures.is_empty():
				txt(p + Vector2(22, 2), str(w.structures.size()) + "s", Color(0.75, 0.62, 0.97, z))
			var j := 0
			for r in g.db.planets[pi].resources:
				draw_rect(Rect2(p + Vector2(-20 + j * 6, 46), Vector2(4, 4)), Color(Color(g.db.res(int(r)).color), z))
				j += 1
		else:
			txt(p + Vector2(0, 50), "LOCKED", Color(1, 0.6, 0.5, z), 8, HORIZONTAL_ALIGNMENT_CENTER, 100)
	if surveyed:
		draw_mission_planets(z)
	txt(Vector2(10, 18), str(s.name).to_upper() + "  •  " + g.galaxy.archetype_label(sys_sel).to_upper(), Color(0.85, 0.92, 1.0, z))
	txt(Vector2(10, 34), ("Scroll out for the galaxy" if surveyed else "Not surveyed: jump here to see its planets"), Color(0.55, 0.62, 0.72, z))
