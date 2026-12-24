extends CanvasLayer
## Scene and transition layer (stage 6). The one place that switches what the
## player is looking at, and that hides every load behind a live sequence so
## play never stops for a loading screen. The simulation service
## (galaxy_sim.gd, driven by game.sim_step) keeps the economy, fleets and
## factions running whatever is on screen.
##
## Three kinds of things plug in here:
##
##  * Sequences: animated (optionally interactive) transitions. A sequence is
##    any object with `func draw(ci: Control, k: float, tr: Dictionary)`
##    (k runs 0..1, the swap happens at 0.5 behind a full veil) and optional
##    `var duration`, `func input(tr, dir: Vector2, dt)`. Built in: "jump"
##    (a steerable hyperspace tunnel) and "fade". Other threads add theirs:
##        g.scenes.register_sequence("airlock", AirlockSeq.new())
##        g.scenes.register_sequence("uplink", UplinkSeq.new())
##    If a load is still running at the midpoint, the sequence simply keeps
##    playing (k holds at 0.5) until it is ready: loading looks like play.
##
##  * Modes: full scenes shown instead of the space view (station interiors,
##    planet surfaces). Register once, then enter and exit:
##        g.scenes.register_mode("station_interior", {
##            "scene": "res://src/stations/interior.tscn", "sequence": "airlock",
##            "exit_sequence": "airlock", "keep_sim": true})
##        g.scenes.enter("station_interior", {"wi": wi})
##        g.scenes.exit({"exit_label": "DRONE LOST", "crashed": true})
##    Sequences read the enter / exit opts as tr.opts. The scene loads on a background thread while the in-sequence plays. At
##    the midpoint the space view, HUD and windows are hidden, the instance is
##    added under this layer's `stage` node and, if it has
##    `setup(game, opts)`, that is called. exit() plays the out-sequence and
##    queue_frees the instance (everything it loaded goes with it). With
##    keep_sim (default) the simulation keeps ticking with the ship parked;
##    keep_sim false pauses it. In smoke tests sequences complete instantly.
##
##  * Views: lightweight switches inside the space game ("system", "galaxy").
##
## Jumps between systems are the first user: g.scenes.jump(pi).

const Air := preload("res://src/art/air.gd")

var g
var view := "system"
var views := {}            # name -> {"enter": Callable, "exit": Callable}
var modes := {}            # name -> {"scene", "sequence", "exit_sequence", "keep_sim"}
var sequences := {}        # name -> sequence object
var trans := {}            # running transition
var mode := ""             # active mode ("" = the space game)
var mode_node: Node = null
var mode_opts := {}
var stage: Node2D          # parent of mode scene instances
var veil: Control

func _init(game):
	g = game
	layer = 60
	# a Node2D (not a plain Node) so mounted scenes draw in tree order, under
	# the veil, and the swap never shows through the sequence
	stage = Node2D.new()
	stage.name = "ModeStage"
	add_child(stage)
	veil = Veil.new(self)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	register_view("system", Callable(), Callable())
	register_view("galaxy", func(): g.ui.open("galaxy"), func(): g.ui.close())
	register_sequence("jump", JumpTunnel.new())
	register_sequence("fade", Fade.new())

# ------------------------------------------------------------ registries

func _ready():
	# dev: --jump-demo starts a jump to Kepler's generated neighbour after 2 s
	if "--jump-demo" in OS.get_cmdline_user_args():
		await get_tree().create_timer(2.0).timeout
		for j in g.db.systems[g.db.system_of(int(g.S.current))].lanes:
			if not g.db.is_home(int(j)):
				g.progress.open_system(int(j))
				g.galaxy.reveal(int(j), 1)
				jump(int(g.db.systems[int(j)].first))
				break

func register_view(name: String, enter: Callable, exit: Callable):
	views[name] = {"enter": enter, "exit": exit}

func register_sequence(name: String, seq):
	sequences[name] = seq

func register_mode(name: String, def: Dictionary):
	var d := {"scene": "", "sequence": "fade", "exit_sequence": "", "keep_sim": true}
	d.merge(def, true)
	modes[name] = d

# ----------------------------------------------------------------- state

func busy() -> bool:
	return not trans.is_empty()

## True while the lightspeed tunnel plays (the ship can't be hit).
func jumping() -> bool:
	return not trans.is_empty() and str(trans.kind) == "jump"

## True while a mode scene (interior, surface...) replaces the space view.
func in_mode() -> bool:
	return mode != ""

## The simulation is held only by a mode registered with keep_sim false, or
## one entered with hold_sim (a flagship you board in the middle of a battle).
func sim_held() -> bool:
	if in_mode() and bool(mode_opts.get("hold_sim", false)):
		return true
	return in_mode() and not bool(modes.get(mode, {}).get("keep_sim", true))

## Can the game be saved in the middle of what is on screen? A site from your
## contract keeps its opened crates and progress on the contract, and stations,
## surfaces and prison keep theirs in their stores. A ship you boarded, the pit
## and the battles held for you (hold_sim) only hand over what happened when
## you leave: saved half way, you would load with the loot and the fight still
## to come. Those are saved on the way in and on the way out instead.
func can_save() -> bool:
	return not in_mode() or _saves(mode, mode_opts)

func _saves(name: String, opts: Dictionary) -> bool:
	if bool(opts.get("hold_sim", false)) or not bool(modes.get(name, {}).get("keep_sim", true)):
		return false
	var m: Dictionary = opts.get("mission", {})
	return m.is_empty() or is_same(m, g.ground.active())

## Switch view inside the space game (no transition).
func go(name: String) -> bool:
	if not views.has(name) or name == view:
		return false
	var old: Dictionary = views[view]
	if old.exit.is_valid():
		old.exit.call()
	view = name
	var nw: Dictionary = views[name]
	if nw.enter.is_valid():
		nw.enter.call()
	return true

# ----------------------------------------------------------- transitions

## Play a sequence; `mid` fires once at the midpoint behind the veil, and
## `ready` (optional) must return true before the sequence moves past it.
func transition(kind: String, label: String, mid: Callable, ready := Callable(), sub := "", opts := {}) -> bool:
	if busy():
		return false
	var seq = sequences.get(kind, sequences.fade)
	var dur := float(seq.get("duration")) if seq.get("duration") != null else 1.6
	if float(opts.get("dur", 0.0)) > 0.0:
		dur = float(opts.dur)
	trans = {"kind": kind, "seq": seq, "label": label, "sub": sub, "mid": mid, "ready": ready, "t": 0.0, "dur": dur,
		"done": false, "steer": Vector2.ZERO, "hold": 0.0, "opts": opts}
	if g.smoke:
		_finish_now()
	return true

func _finish_now():
	if trans.ready.is_valid():
		while not trans.ready.call():
			OS.delay_msec(5)
	if trans.mid.is_valid():
		trans.mid.call()
	trans = {}

## Jump to a planet in another system: a live tunnel, travel behind the veil.
## dur: how long the tunnel lasts (0 = the sequence's own 2.4 s); a trip to
## another planet passes universe.trip_tunnel() (task 4.6).
## extra: more tunnel options ({"gate": Color} tints a gate jump's tunnel).
func jump(pi: int, dur := 0.0, extra := {}) -> bool:
	if not g.progress.planet_open(pi) or pi == int(g.S.current) or busy():
		return false
	if g.smoke:
		return g.travel(pi)
	var si: int = g.db.system_of(pi)
	if view != "system":
		go("system")
	g.audio.play("warp", Vector2.ZERO)
	# the destination's belt, rock images and art load while the tunnel plays;
	# the tunnel holds at its midpoint until they are ready
	var ld = g.get("loader")
	if ld != null:
		ld.prepare_planet(pi)
	var ready := func() -> bool: return ld == null or not ld.busy()
	var label := str(g.db.systems[si].name).to_upper()
	var sub: String = g.galaxy.archetype_label(si)
	if si == g.db.system_of(int(g.S.current)):
		label = str(g.db.planets[pi].name).to_upper()
		sub = str(g.db.systems[si].name)
	var opts := {"dur": dur} if dur > 0.0 else {}
	opts.merge(extra)
	if si == g.db.system_of(int(g.S.current)):
		# a trip inside the system shows its route and the planets it passes
		opts["route"] = {"from": int(g.S.current), "to": pi}
	return transition("jump", label, func(): g.travel(pi), ready, sub, opts)

## Enter a registered mode scene behind its sequence.
func enter(name: String, opts := {}) -> bool:
	if not modes.has(name) or in_mode() or busy():
		return false
	var def: Dictionary = modes[name]
	var path := str(def.scene)
	if path != "":
		ResourceLoader.load_threaded_request(path)
	var ld = g.get("loader")
	if ld != null:
		ld.want_mode_art(name)
	var ready := func() -> bool:
		return (path == "" or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS) and (ld == null or not ld.busy())
	if not _saves(name, opts) and g.save_block() == "":
		g.saver.begin(g.saver.here(), true)     # packed while the sequence plays, written in _mount
	return transition(str(def.sequence), str(opts.get("label", "")), func(): _mount(name, opts), ready, str(opts.get("sub", "")), opts)

## v0.77: swap one mode scene for another behind the new mode's sequence
## (a capital city's showroom and its Sales Hall), staying out of space.
func switch(name: String, opts := {}) -> bool:
	if not modes.has(name) or not in_mode() or busy():
		return false
	var def: Dictionary = modes[name]
	var path := str(def.scene)
	if path != "":
		ResourceLoader.load_threaded_request(path)
	var ld = g.get("loader")
	if ld != null:
		ld.want_mode_art(name)
	var ready := func() -> bool:
		return (path == "" or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS) and (ld == null or not ld.busy())
	var swap := func():
		_free_mode_node()
		_mount(name, opts)
	return transition(str(def.sequence), str(opts.get("label", "")), swap, ready, str(opts.get("sub", "")), opts)

func _free_mode_node():
	if mode_node:
		if g.smoke:
			if "free_later" in mode_node:
				if mode_node.get_parent() != null:
					mode_node.get_parent().remove_child(mode_node)
				mode_node.queue_free()
			else:
				mode_node.free()
		else:
			mode_node.queue_free()
	mode_node = null

func _mount(name: String, opts: Dictionary):
	var def: Dictionary = modes[name]
	if not _saves(name, opts) and g.save_block() == "" and not g.saver.finish():
		g.saver.warn()
	if not can_save():
		g.save_t = g.AUTOSAVE_EVERY       # out of a place you couldn't save in: save soon
	mode = name
	mode_opts = opts
	_space_visible(false)
	var path := str(def.scene)
	if path != "":
		var res = ResourceLoader.load_threaded_get(path)
		if res is PackedScene:
			mode_node = res.instantiate()
		elif res is Script:
			mode_node = res.new()
	if mode_node:
		stage.add_child(mode_node)
		if mode_node.has_method("setup"):
			mode_node.setup(g, opts)
		Air.mount(g, mode_node)

## Leave the current mode: out-sequence, free the scene, back to space.
## opts reach the sequence as tr.opts (e.g. {"exit_label": "DRONE LOST",
## "crashed": true}); the enter opts are merged underneath.
func exit(opts := {}) -> bool:
	if not in_mode() or busy():
		return false
	var def: Dictionary = modes[mode]
	var seq := str(def.exit_sequence) if str(def.exit_sequence) != "" else str(def.sequence)
	var o: Dictionary = mode_opts.duplicate()
	o.merge(opts, true)
	o["exiting"] = true
	return transition(seq, str(o.get("exit_label", "")), _unmount, Callable(), str(o.get("exit_sub", "")), o)

func _unmount():
	if mode_node:
		# headless tests finish transitions at once, so free at once there too
		if g.smoke:
			# a scene that leaves from inside its own calls asks to go later
			if "free_later" in mode_node:
				if mode_node.get_parent() != null:
					mode_node.get_parent().remove_child(mode_node)
				mode_node.queue_free()
			else:
				mode_node.free()
		else:
			mode_node.queue_free()
	mode_node = null
	if not can_save():
		g.save_t = g.AUTOSAVE_EVERY       # what happened in there is saved at once
	mode = ""
	mode_opts = {}
	_space_visible(true)

func _space_visible(on: bool):
	g.visible = on
	if g.ui:
		g.ui.visible = on
		if not on:
			g.ui.close()
	if g.bg:
		g.bg.get_parent().visible = on
	if g.planet_view:
		g.planet_view.visible = on
	if not on:
		g.S.velocity = Vector2.ZERO

func _process(dt: float):
	if trans.is_empty():
		return
	var seq = trans.seq
	if seq.has_method("input") and not g.smoke:
		var dir: Vector2 = g.controls.move_vector()
		seq.input(trans, dir, dt)
	var half := float(trans.dur) * 0.5
	# a flown tunnel runs faster while you hold its line (JumpTunnel.rate)
	var nt := float(trans.t) + dt * float(trans.get("rate", 1.0))
	if not trans.done and nt >= half:
		# hold at the midpoint (still animating) until the load is ready
		if trans.ready.is_valid() and not trans.ready.call():
			trans.hold = float(trans.hold) + dt
			trans.t = half - 0.0001
			veil.queue_redraw()
			return
		trans.done = true
		if trans.mid.is_valid():
			trans.mid.call()
	trans.t = nt
	if float(trans.t) >= float(trans.dur):
		trans = {}
	veil.queue_redraw()

class Veil extends Control:
	var hub
	func _init(h):
		hub = h
	func _process(_dt):
		if not hub.trans.is_empty():
			queue_redraw()
		else:
			# the jump tunnel's layers keep their last picture: hide them
			for c in get_children():
				if c.visible:
					c.visible = false
	func _draw():
		var tr: Dictionary = hub.trans
		if tr.is_empty():
			return
		tr.seq.draw(self, Seq.shape(float(tr.t), float(tr.dur), float(tr.seq.duration)), tr)

## The jump tunnel's effects layer, over its voxel rings (JumpTunnel).
class TunnelFx extends Control:
	var hub
	func _draw():
		var tr: Dictionary = hub.trans
		if tr.is_empty() or not tr.has("_k"):
			return
		tr.seq._body(self, float(tr._k), tr, 1)

## Its words and route, over the glow: this layer covers instead of adding
## light, so they read against bright plasma.
class TunnelText extends Control:
	var hub
	func _draw():
		var tr: Dictionary = hub.trans
		if tr.is_empty() or not tr.has("_k"):
			return
		tr.seq._labels(self, float(tr._k), tr)

## Shared helpers for sequences.
class Seq extends RefCounted:
	var duration := 1.6
	## Draw progress 0..1 at time t of a sequence lasting dur. A sequence
	## stretched past its own length (a long lightspeed tunnel) keeps its
	## usual ramp in and out and holds the middle, with 0.5 at the midpoint.
	static func shape(t: float, dur: float, own: float) -> float:
		if dur <= own + 0.01:
			return clampf(t / dur, 0.0, 1.0)
		var ramp := own * 0.5
		if t < ramp:
			return 0.3 * t / ramp
		if t > dur - ramp:
			return 1.0 - 0.3 * (dur - t) / ramp
		return 0.3 + 0.4 * (t - ramp) / (dur - 2.0 * ramp)
	static func veil_alpha(k: float, width := 0.22) -> float:
		return clampf(1.0 - absf(k - 0.5) / width, 0.0, 1.0)
	static func title(ci: Control, tr: Dictionary, k: float, g):
		if not tr.done:
			return
		var a := clampf((k - 0.5) / 0.15, 0.0, 1.0) * clampf((1.0 - k) / 0.2, 0.0, 1.0)
		var f: Font = g.ui.ui_bold
		ci.draw_string(f, Vector2(0, ci.size.y * 0.42), str(tr.label), HORIZONTAL_ALIGNMENT_CENTER, ci.size.x, g.ui.fs(24), Color(1, 1, 1, a))
		ci.draw_string(f, Vector2(0, ci.size.y * 0.42 + 26), str(tr.sub).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, ci.size.x, g.ui.fs(8), Color(0.62, 0.86, 1.0, a))

class Fade extends Seq:
	func draw(ci: Control, k: float, tr: Dictionary):
		ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Color(0.02, 0.03, 0.08, veil_alpha(k, 0.4)))
		title(ci, tr, k, ci.hub.g)

## Hyperspace: the ship flies a live tunnel of streaking stars and lane rings.
## WASD / the stick steers the ship inside the tunnel and the tunnel bends
## towards it, so the jump plays rather than waits. The system changes behind
## a blue-white flash at the midpoint; if anything is still loading, the
## tunnel simply carries on.
class JumpTunnel extends Seq:
	## A long trip (another planet in the system) is flown: the lane winds
	## like the landing entry corridor, only quicker, and WASD keeps the ship
	## on its glowing centre line. On the line the drive runs up to RUN_MAX
	## times faster, so a well-flown trip arrives sooner; off it the trip
	## runs at its normal pace, so letting go never makes it longer.
	const RUN_MAX := 1.45
	const LANE_W := 0.2             # steer units counted as on the line
	func _init():
		duration = 2.4
	static func flown(tr: Dictionary) -> bool:
		return not tr.opts.get("route", {}).is_empty() and float(tr.dur) > 6.0
	## Where the lane's centre is at tunnel time T (steer units, -1..1).
	static func lane_at(tr: Dictionary, T: float) -> Vector2:
		var ramp := clampf(T / 2.5, 0.0, 1.0) * clampf((float(tr.dur) - T) / 2.5, 0.0, 1.0)
		var s := T * 1.3
		return Vector2(sin(s * 0.55) * 0.45 + sin(s * 1.35 + 1.0) * 0.2,
			sin(s * 0.41 + 2.0) * 0.28 + sin(s * 1.1) * 0.12) * ramp
	func input(tr: Dictionary, dir: Vector2, dt: float):
		tr.s = dist(tr) + dt * SPEED * float(tr.get("rate", 1.0))
		if not flown(tr):
			var s: Vector2 = tr.steer
			s = (s + dir * dt * 1.6).limit_length(1.0)
			s = s.lerp(Vector2.ZERO, minf(1.0, dt * 0.9))
			tr.steer = s
			return
		# the landing entry's feel (velocity eases toward the stick), quicker
		var v: Vector2 = tr.get("steer_v", Vector2.ZERO)
		v = v.lerp(dir * 1.6, minf(1.0, dt * 4.0))
		var s2: Vector2 = tr.steer + v * dt
		if s2.length() > 1.0:
			s2 = s2.normalized()
			v *= 0.5
		tr.steer = s2
		tr.steer_v = v
		var T := float(tr.t) + float(tr.hold)
		var off: float = s2.distance_to(lane_at(tr, T))
		var on := clampf(1.0 - (off - LANE_W * 0.5) / LANE_W, 0.0, 1.0)
		var want := 1.0 + (RUN_MAX - 1.0) * on
		tr.rate = lerpf(float(tr.get("rate", 1.0)), want, minf(1.0, dt * 2.0))
		tr.off = off
		tr.on_t = float(tr.get("on_t", 0.0)) + dt * on
	## v0.199 the tunnel in true perspective: a camera rides behind the ship
	## down a tube of voxel models (_ring_vox: hoops of plasma, gate rings,
	## comets winding in, lightning) that rush past at real depth, so near
	## ones sweep by and far ones crawl, toward a portal turning at the far
	## end. The tube sways and bends toward where you steer, the camera
	## banks with the stick and the walls slam in round you as the drive
	## engages, then open out as you drop back to normal space.
	const SPEED := 7.0              # tunnel units a second
	const ZFAR := 16.0              # far end of the tube (the light)
	const NEAR := 0.3               # near clip
	const SHIP_Z := 2.4             # the ship's depth ahead of the camera
	const K := 0.8                  # tube units one steer unit moves the ship
	const LOOK := 0.09              # lane seconds ahead per tube unit (trips)
	const TUBE_R := 1.3             # the tube wall's radius
	const Energy := preload("res://src/art/energy.gd")
	const COMET := 51.0             # vx_fx_comet's length at scale 1

	## How far the ship has travelled down the tube (input() adds it up).
	static func dist(tr: Dictionary) -> float:
		return float(tr.get("s", (float(tr.t) + float(tr.hold)) * SPEED))

	## The tube's centre line at depth z, seen from the camera.
	func _axis(tr: Dictionary, z: float, t: float, fly: bool) -> Vector2:
		if fly:
			return lane_at(tr, t + (z - SHIP_Z) * LOOK) * K
		var u := z / ZFAR
		var steer: Vector2 = tr.steer
		var sway := Vector2(sin(t * 0.55) * 0.8 + sin(t * 1.3 + 1.0) * 0.25, sin(t * 0.4 + 2.0) * 0.45)
		return (sway * 1.4 + steer * K * 1.2) * u * u

	## A tube point (centre-line offset xy, depth z) on screen, origin at
	## the vanishing point.
	static func _pt(cam: Dictionary, xy: Vector2, z: float) -> Vector2:
		return (xy - cam.eye) * float(cam.f) / maxf(z, NEAR)

	## Planets outside the tube: big lit spheres that come up out of the
	## distance beyond the tube's end and slide past to one side, seen
	## through the gaps in the wall. A trip passes each planet on its route
	## as the ship reaches its orbit; a jump passes the worlds of the system
	## you are leaving, then of the one you arrive in.
	const PL_FAR := 70.0
	func _planets(items: Array, cam: Dictionary, g, tr: Dictionary, t: float, fly: bool, strength: float):
		var route: Dictionary = tr.opts.get("route", {})
		var prog := clampf(float(tr.t) / maxf(0.01, float(tr.dur)), 0.0, 1.0)
		var bodies := []          # [planet index, u 0 (far) .. 1 (past)]
		if not route.is_empty():
			var a := int(route.from)
			var b := int(route.to)
			var n := absi(b - a)
			var step := 1 if b > a else -1
			for j in range(1, n + 1):
				var at := float(j) / float(n)
				var u := (prog - at + 0.45) / 0.5
				if j == n:
					u = minf(u, 0.55)       # the destination waits ahead
				if u > 0.0 and u < 1.0:
					bodies.append([a + step * j, u, j])
		else:
			var si: int = g.db.system_of(int(g.S.current))
			var own := []
			for pi in range(g.db.planets.size()):
				if g.db.system_of(pi) == si:
					own.append(pi)
			if own.is_empty():
				return
			var dur := float(tr.dur)
			var half := dur * 0.5
			var tt := float(tr.t)
			# one world passing on each side of the flash
			var u2 := clampf(tt / half, 0.0, 1.0) * 0.45 + 0.1 if not tr.done else 0.05 + clampf((tt - half) / half, 0.0, 1.0) * 0.5
			bodies.append([own[(1 if tr.done else 0) % own.size()], u2, 1 if tr.done else 0])
		for bd in bodies:
			var u3 := float(bd[1])
			var z := PL_FAR * pow(1.0 - u3, 1.5) + 3.0
			var pl: Dictionary = g.db.planets[int(bd[0])]
			var side := Vector2(-7.0, -2.6) if int(bd[2]) % 2 else Vector2(7.0, -1.8)
			# far off it sits near the tube's end; close it swings wide
			var p := _pt(cam, _axis(tr, minf(z, ZFAR), t, fly) + side * (0.25 + 0.75 * (1.0 - z / (PL_FAR + 3.0))), z)
			var r := 4.5 * float(cam.f) / z
			var col := Color(str(pl.get("color", "#8899aa")))
			var shade := Color(str(pl.get("shade", "#303040")))
			var al := strength * clampf(u3 / 0.15, 0.0, 1.0) * clampf((1.0 - u3) / 0.12, 0.0, 1.0)
			var zz := ZFAR + 10.0 + z
			# atmosphere, then the night side, then lit layers stepping in
			# toward the tube's light: a shaded sphere
			var tolight := (_pt(cam, _axis(tr, ZFAR, t, fly), ZFAR) - p).normalized()
			items.append([zz + 0.5, 4, p, r * 1.5, Color(col.lightened(0.4), 0.35 * al)])
			items.append([zz + 0.4, 3, p, r, Color(col.lerp(shade, 0.35), al)])
			# soft light and shadow (smooth, no bands), kept inside the disc
			items.append([zz + 0.3, 4, p - tolight * r * 0.4, r * 0.85, Color(shade.darkened(0.6), al)])
			items.append([zz + 0.25, 4, p - tolight * r * 0.5, r * 0.6, Color(shade.darkened(0.7), al)])
			items.append([zz + 0.2, 4, p + tolight * r * 0.3, r * 0.7, Color(col.lightened(0.45), 0.9 * al)])

	static func _paint(ci: Control, items: Array, from := 0, to := -1) -> int:
		# items are sorted far to near; draws from index 'from' until an
		# item nearer than 'to' depth (or the end), returns where it stopped
		var i := from
		while i < items.size():
			var it: Array = items[i]
			if to >= 0 and float(it[0]) < float(to):
				break
			match int(it[1]):
				0:
					ci.draw_colored_polygon(it[2], it[3])
				1:
					ci.draw_line(it[2], it[3], it[4], it[5])
				2:
					ci.draw_arc(it[2], it[3], it[4], it[5], 24 if it[5] - it[4] < 1.0 else 64, it[6], it[7])
				3:
					ci.draw_circle(it[2], it[3], it[4])
				4:
					_soft(ci, it[2], it[3], it[4])
			i += 1
		return i

	## How solid something is at depth z: it forms out of the far light voxel
	## by voxel and breaks up as it passes the camera (Voxel.energy's melt).
	static func _melt(z: float, strength: float) -> float:
		return 1.0 - clampf((ZFAR - z) / 5.0, 0.0, 1.0) * clampf((z - NEAR) / 0.7, 0.0, 1.0) * clampf(strength * 1.6, 0.0, 1.0)

	## The tube, all voxel models at depth (art/energy.gd): a portal turning at
	## the far end, hoops of plasma rushing past, comets winding in along the
	## walls and close by the ship, lightning between the hoops. A gate jump
	## also flies down a run of its gate's ring and frame.
	func _energy_vox(v, tr: Dictionary, c1: Color, c2: Color):
		var fr: Dictionary = tr._fr
		var cam: Dictionary = fr.cam
		var t: float = fr.t
		var fly: bool = fr.fly
		var strength: float = fr.strength
		var gate: bool = tr.opts.has("gate")
		var rate := float(tr.get("rate", 1.0))
		var s := dist(tr)
		var R: float = float(fr.rk) * TUBE_R
		var far: Vector2 = fr.far
		var fade := 1.0 - clampf(strength * 1.6, 0.0, 1.0)
		# the portal at the far end, growing as you near the way out
		var fz := ZFAR * 0.72
		Energy.loop(v, "vortex", _pt(cam, _axis(tr, ZFAR, t, fly), ZFAR), 0.0, t * 1.4, R * float(cam.f) / fz / Energy.VORTEX_R, -t * 1.8, v.energy(c1.lerp(c2, 0.35), 0.12, fade), -ZFAR - 1.0)
		# hoops of plasma: between the gate's rings, or the whole tube
		var gap := 3.2 if gate else 1.6
		var first := int(floor(s / gap))
		for j in range(int(ZFAR / gap) + 1):
			var i := first + j
			var z := (float(i) + (0.5 if gate else 0.0)) * gap - s
			if z < 0.9 or z > ZFAR * 0.95:
				continue
			var c := _pt(cam, _axis(tr, z, t, fly), z)
			var px := R * float(cam.f) / z * (1.0 if i % 2 else 1.12)
			var turn := t * (1.3 if i % 2 else -1.0) + float(i) * 1.9
			Energy.loop(v, "halo", c, 0.0, turn, px / Energy.HALO_R, t + i * 0.13, v.energy(c1 if i % 2 else c2, -0.12 + 0.06 * rate, _melt(z, strength)), -z)
		if g_reduced:
			return
		# comets winding out of the light along the walls
		var arms := 4 if gate else 6
		for arm in range(arms):
			var way := 1.0 if arm % 2 else -1.0
			for m in range(13):
				var z := fposmod(float(m) * ZFAR / 13.0 + arm * 0.43 - s * 1.1, ZFAR)
				if z > NEAR + 0.25:
					var a := TAU * float(arm) / float(arms) + z * 0.55 * way + t * 1.6
					_comet(v, tr, z, Vector2.from_angle(a) * R * 0.86, Vector2.from_angle(a - 0.32 * way) * R * 0.86, 0.6, c1 if arm % 2 else c2, 0.1)
		# and streaks close by the ship, quicker the harder you push the drive
		var rng := RandomNumberGenerator.new()
		rng.seed = 911
		var ship_xy: Vector2 = Vector2(tr.steer) * K + Vector2(0, 0.5)
		for i in range(34):
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.3, 0.95)
			var z := fposmod(rng.randf() * ZFAR - s * rng.randf_range(1.2, 1.9) * (1.0 + (rate - 1.0) * 0.5), ZFAR)
			if z < NEAR + 0.2:
				continue
			var hug := clampf(1.0 - absf(z - SHIP_Z) / 6.0, 0.0, 1.0) * 0.6
			var o := Vector2.from_angle(a) * r + (ship_xy - _axis(tr, z, t, fly)) * hug
			_comet(v, tr, z, o, o, 0.45 + 0.35 * rate, Color(1.0, 0.8, 0.5) if i % 7 == 0 else (c1 if i % 3 else c2), 0.2)
		for arc in tr.get("_arcs", []):
			var p: PackedVector2Array = arc[0]
			for k in range(p.size() - 1):
				Energy.bolt(v, p[k], p[k + 1], v.energy(arc[1], 0.15), int(arc[2]) + k * 5, clampf(260.0 / (float(arc[3]) * 100.0), 0.5, 2.4), 0.0, 0.0, -float(arc[3]) + 0.3)

	## One comet at depth z: its head at tube offset o, its tail ln further down
	## the tube at offset o2.
	func _comet(v, tr: Dictionary, z: float, o: Vector2, o2: Vector2, ln: float, col: Color, heat: float):
		var fr: Dictionary = tr._fr
		var z2 := z + ln
		var a := _pt(fr.cam, _axis(tr, z, fr.t, fr.fly) + o, z)
		var b := _pt(fr.cam, _axis(tr, z2, fr.t, fr.fly) + o2, z2)
		var d := a.distance_to(b)
		if absf(a.x) > 1300.0 or absf(a.y) > 800.0 or d < 2.0:
			return
		var sc := clampf(d / COMET, 0.12, 3.2)
		Energy.loop(v, "comet", a - (a - b) / d * sc * COMET * 0.5, 0.0, (a - b).angle(), sc, float(fr.t) + z, v.energy(col, heat, _melt(z, fr.strength)), -z)

	## A flown trip's line from far ahead down to the ship: laser rounds nose to
	## tail, running along it.
	func _line_vox(v, tr: Dictionary):
		var fr: Dictionary = tr._fr
		var col: Color = v.energy(Color(0.25, 1.0, 0.35), 0.0, 1.0 - clampf(float(fr.strength) * 1.6, 0.0, 1.0))
		var step := 0.42
		var run := fposmod(dist(tr) * 0.6, step)
		for i in range(32):
			var z := SHIP_Z + 0.1 + float(i) * step - run
			if z < SHIP_Z:
				continue
			var a := _pt(fr.cam, lane_at(tr, float(fr.t) + (z - SHIP_Z) * LOOK) * K + Vector2(0, 0.5), z)
			var b := _pt(fr.cam, lane_at(tr, float(fr.t) + (z + step * 0.7 - SHIP_Z) * LOOK) * K + Vector2(0, 0.5), z + step * 0.7)
			Energy.mid(v, "vx_fx_round", (a + b) * 0.5, 0.0, (a - b).angle(), clampf(a.distance_to(b) / 30.0, 4.0 / z + 0.25, 2.6), col, -z + 0.6)

	## The tunnel's voxel layer: the energy (_energy_vox), a gate's rings and
	## frames scaled by their depth, your ship and its engines.
	const RING_PX := 133.5          # vx_gate_ring's outer radius at scale 1
	func _ring_vox(v, tr: Dictionary):
		if not tr.has("_fr"):
			return
		var fr: Dictionary = tr._fr
		var cam: Dictionary = fr.cam
		var t: float = fr.t
		var fly: bool = fr.fly
		var strength: float = fr.strength
		v.position = fr.vp
		v.rotation = fr.roll
		v.modulate = Color(1, 1, 1, clampf(strength * 1.5, 0.0, 1.0))
		var s := dist(tr)
		var gate: bool = tr.opts.has("gate")
		var gap := 3.2
		var first := int(floor(s / gap))
		var R: float = float(fr.rk) * TUBE_R
		var far: Vector2 = fr.far
		var c1 := _col(tr)
		_energy_vox(v, tr, c1, _col2(tr))
		if fly:
			_line_vox(v, tr)
		v.add_light(far, 200.0, float(cam.f) * 1.2, Color(tr.opts.get("gate", Color(0.6, 0.85, 1.0))).lerp(Color.WHITE, 0.4), 0.55)
		v.add_light(_pt(cam, Vector2(tr.steer) * K + Vector2(0, 0.7), SHIP_Z), 60.0, float(cam.f) * 0.5, Color(0.5, 0.75, 1.0), 0.35)
		for j in range(int(ZFAR / gap) + 1 if gate else 0):
			var i := first + j
			var z := float(i) * gap - s
			if z < 1.3 or z > ZFAR * 0.8:
				continue
			var c := _pt(cam, _axis(tr, z, t, fly), z)
			var px := R * float(cam.f) / z
			var spin := t * (0.9 if i % 2 else -0.9) + float(i) * 0.7
			if gate:
				var sc := px / RING_PX
				if i % 3 == 0:
					v.put("vx_gate_frame", c, float(i) * 0.39, sc, Color(0, 0, 0, 1), 0.0, -z)
				v.put("vx_gate_ring", c, spin, sc, Color(0, 0, 0, 1), 0.0, -z + 0.001)
		# lightning strikes light the hull and rings round them
		for arc in tr.get("_arcs", []):
			var pts: PackedVector2Array = arc[0]
			v.add_light(pts[pts.size() / 2], 40.0, float(cam.f) * 0.35, arc[1], 0.8)
		# your ship: its own voxel model, nose ahead, banking with the stick
		var g = v.get_meta("g")
		var hn: String = g.vworld.hull_name() if g != null and g.get("vworld") != null else ""
		if hn != "" and v.has_sprite(hn):
			var sz: Vector2 = v.size_of(hn)
			var sc2 := 240.0 / maxf(1.0, maxf(sz.x, sz.y))
			var bank: float = (float(tr.get("steer_v", Vector2.ZERO).x) * 0.3) if fly else float(Vector2(tr.steer).x) * 0.35
			var sp := _pt(cam, Vector2(tr.steer) * K + Vector2(0, 0.5), SHIP_Z)
			v.put(hn, sp, -PI / 2.0 + bank, sc2, g.vworld.paint_tint(), 0.0, -SHIP_Z)
			# its engines wide open, burning back toward you
			var push := (float(tr.get("rate", 1.0)) - 1.0) / (RUN_MAX - 1.0) if fly else 0.3
			var ports: Array = v.anchor(hn, "engine", sp, -PI / 2.0 + bank, sc2)
			for i in range(mini(4, ports.size())):
				Energy.exhaust(v, ports[i], -PI / 2.0 + bank, 2.2 + 1.8 * push + 0.3 * sin(t * 40.0 + i), t + i * 0.1, v.energy(Color(0.4, 0.75, 1.0), 0.1), 0.0, -SHIP_Z - 0.01)

	## A soft round glow (white in the middle, clear at the edge), drawn
	## tinted for light, haze and bloom so nothing shows hard bands.
	static var glow_tex: Texture2D
	static func _glow() -> Texture2D:
		if glow_tex == null:
			var gr := Gradient.new()
			gr.set_color(0, Color(1, 1, 1, 1))
			gr.set_color(1, Color(1, 1, 1, 0))
			gr.add_point(0.35, Color(1, 1, 1, 0.45))
			var gt := GradientTexture2D.new()
			gt.gradient = gr
			gt.fill = GradientTexture2D.FILL_RADIAL
			gt.fill_from = Vector2(0.5, 0.5)
			gt.fill_to = Vector2(1.0, 0.5)
			gt.width = 128
			gt.height = 128
			glow_tex = gt
		return glow_tex
	static func _soft(ci: Control, p: Vector2, r: float, col: Color):
		ci.draw_texture_rect(_glow(), Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0), false, col)

	## Lightning crackling across the tube, struck afresh about twelve times
	## a second: arcs between the hoops, and now and then one that strikes
	## past the ship. The voxel layer draws them and lights the hull and rings
	## from each. [knots on screen, colour, seed, depth]
	func _arcs(tr: Dictionary) -> Array:
		var out := []
		if not tr.has("_fr"):
			return out
		var fr: Dictionary = tr._fr
		var cam: Dictionary = fr.cam
		var t: float = fr.t
		var fly: bool = fr.fly
		if float(fr.strength) < 0.3 or g_reduced:
			return out
		var col := _col(tr)
		var R: float = float(fr.rk) * TUBE_R * 0.88
		var rng := RandomNumberGenerator.new()
		rng.seed = int(t * 12.0) * 7 + 3
		var ship_xy: Vector2 = Vector2(tr.steer) * K + Vector2(0, 0.5)
		for i in range(3):
			if rng.randf() > 0.6:
				continue
			var z0 := rng.randf_range(SHIP_Z + 0.6, 10.0)
			var z1 := z0 + rng.randf_range(0.8, 3.0)
			var a0 := rng.randf() * TAU
			var p0: Vector2 = _axis(tr, z0, t, fly) + Vector2.from_angle(a0) * R
			var p1: Vector2 = _axis(tr, z1, t, fly) + Vector2.from_angle(a0 + rng.randf_range(-1.4, 1.4)) * R
			if i == 0 and rng.randf() < 0.35:
				# a strike that whips past the ship
				z1 = SHIP_Z + 0.2
				p1 = ship_xy + Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.3, 0.1))
			var pts := PackedVector2Array()
			for k in range(4):
				var u := float(k) / 3.0
				var jit := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.18 * sin(u * PI)
				pts.append(_pt(cam, p0.lerp(p1, u) + jit, lerpf(z0, z1, u)))
			out.append([pts, col, rng.randi() % 9999, (z0 + z1) * 0.5])
		return out
	static var g_reduced := false

	## The drive's two colours: a gate's own and a violet cast of it, or the
	## lightspeed drive's blue and violet.
	static func _col(tr: Dictionary) -> Color:
		return tr.opts.get("gate", Color(0.35, 0.75, 1.0))
	static func _col2(tr: Dictionary) -> Color:
		return (tr.opts.gate as Color).lerp(Color(0.75, 0.4, 1.0), 0.55) if tr.opts.has("gate") else Color(0.62, 0.38, 1.0)

	## The veil draws the back (the dark, the far light, planets); a voxel
	## layer over it draws the gate rings with the game's own voxel models
	## (_ring_vox); an effects layer over that draws the rest (_body stage 1).
	func draw(ci: Control, k: float, tr: Dictionary):
		var vox = ci.get_node_or_null("TunnelVox")
		if vox == null:
			vox = preload("res://src/art/voxel.gd").new(null)
			vox.name = "TunnelVox"
			vox.show_behind_parent = false
			var layer = ci.hub.g.vworld.layer if ci.hub.g.get("vworld") != null else null
			if layer != null:
				vox.material = layer.material.duplicate()
				vox.sprites = layer.sprites
				vox.share_tints(layer)
			vox.view_tan = 0.75
			vox.set_meta("g", ci.hub.g)
			ci.add_child(vox)
			var fx := TunnelFx.new()
			var add := CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			fx.material = add
			fx.name = "TunnelFx"
			fx.hub = ci.hub
			fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ci.add_child(fx)
			var words := TunnelText.new()
			words.name = "TunnelText"
			words.hub = ci.hub
			words.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ci.add_child(words)
		var words_n: Control = ci.get_node("TunnelText")
		words_n.size = ci.size
		words_n.visible = true
		words_n.queue_redraw()
		var fxn: Control = ci.get_node("TunnelFx")
		fxn.size = ci.size
		fxn.visible = true
		vox.visible = true
		tr._k = k
		_body(ci, k, tr, 0)
		tr._arcs = _arcs(tr)
		vox.draw_fn = func(v): _ring_vox(v, tr)
		vox.queue_redraw()
		fxn.queue_redraw()

	func _body(ci: Control, k: float, tr: Dictionary, stage: int):
		var g = ci.hub.g
		var size := ci.size
		var reduced: bool = g.settings.get("motion", false)
		g_reduced = reduced
		var steer: Vector2 = tr.steer
		var fly := flown(tr)
		var t := float(tr.t) + float(tr.hold)
		var strength := sin(clampf(k, 0.0, 1.0) * PI)
		var rate := float(tr.get("rate", 1.0))
		var gate: bool = tr.opts.has("gate")
		var c1 := _col(tr)
		var c2 := _col2(tr)
		# the tunnel darkens the world on the way in and out
		var dark := clampf(strength * 1.4, 0.0, 1.0)
		if stage == 0:
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.05, 0.96 * dark))
		# the drive engaging: the walls slam in round you from wide and the
		# lens kicks from narrow to wide; dropping out they open again
		var e := clampf(float(tr.t) / 0.7, 0.0, 1.0)
		var left := float(tr.dur) - float(tr.t)
		var x_out := clampf(1.0 - left / 0.7, 0.0, 1.0) if tr.done else 0.0
		var rk := 1.0 + 1.4 * (1.0 - e) * (1.0 - e) + 1.4 * x_out * x_out
		var ship_xy := steer * K + Vector2(0, 0.5)
		var cam := {"f": size.y * (1.3 - 0.42 * e * e + 0.25 * x_out) * (1.0 + 0.06 * (rate - 1.0)), "eye": steer * K * 0.35}
		var roll := 0.0
		var shake := Vector2.ZERO
		if not reduced:
			var sv: Vector2 = tr.get("steer_v", Vector2.ZERO)
			roll = -(sv.x * 0.22 if fly else steer.x * 0.16) + sin(t * 0.6) * 0.03
			var kick := (1.0 - e) * (1.0 - e) + x_out * x_out
			# the drive's rumble under it all, harder as you push it
			shake = Vector2(sin(t * 61.0), cos(t * 47.0)) * (7.0 * kick + 1.2 * strength * rate)
		var vp := size * 0.5 + shake
		ci.draw_set_transform(vp, roll, Vector2.ONE)
		# the far light at the tube's end, behind everything
		var far := _pt(cam, _axis(tr, ZFAR, t, fly), ZFAR)
		var pulse := 0.85 + 0.15 * sin(t * 9.0)
		var route: Dictionary = tr.opts.get("route", {})
		var prog := clampf(float(tr.t) / maxf(0.01, float(tr.dur)), 0.0, 1.0)
		tr._fr = {"cam": cam, "t": t, "fly": fly, "rk": rk, "vp": vp, "roll": roll, "strength": strength, "far": far}
		if stage == 0:
			_soft(ci, far, size.y * 0.9 * pulse, Color(c1.lerp(c2, 0.5), 0.35 * strength))
			_soft(ci, far, size.y * 0.35 * pulse * (1.0 + 0.3 * (rate - 1.0)), Color(c1.lerp(Color.WHITE, 0.5), 0.7 * strength))
			var back := []
			_planets(back, cam, g, tr, t, fly, strength)
			back.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
			_paint(ci, back)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		# the far light's core
		# (this layer adds light: everything here glows over the rings)
		# haze: soft light hanging in the tube at every depth
		var R2 := rk * TUBE_R
		for zh in [1.6, 2.6, 4.0, 6.0, 9.0, 13.0]:
			var hz: float = zh
			_soft(ci, _pt(cam, _axis(tr, hz, t, fly), hz), R2 * float(cam.f) / hz * 1.05, Color(c1.lerp(c2, hz / ZFAR), 0.11 * strength))
		# the far light: a white-hot core in a coloured bloom
		_soft(ci, far, size.y * 0.3 * pulse, Color(c1, 0.5 * strength))
		_soft(ci, far, size.y * 0.1 * pulse, Color(1, 1, 1, 0.9 * strength))
		# the ship, seen from behind and above, riding ahead of the camera
		var sp2 := _pt(cam, ship_xy, SHIP_Z)
		if fly and strength > 0.05:
			# the target bracket where the line meets the ship
			var lp := _pt(cam, lane_at(tr, t) * K + Vector2(0, 0.5), SHIP_Z)
			var on := float(tr.get("off", 1.0)) < LANE_W
			var bc := Color(0.45, 1.0, 0.7, 0.8 * strength) if on else Color(1.0, 0.7, 0.35, 0.7 * strength)
			var bw := size.y * 0.09
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var corner := lp + Vector2(sx, sy) * bw
					ci.draw_line(corner, corner - Vector2(sx * bw * 0.4, 0), bc, 2.0)
					ci.draw_line(corner, corner - Vector2(0, sy * bw * 0.4), bc, 2.0)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# arriving: the light rushes out to meet you
		if x_out > 0.0:
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(c1.lerp(Color.WHITE, 0.8), 0.3 * x_out * x_out))
		# the entry punch: a white wash as the drive engages
		if e < 1.0:
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(c1.lerp(Color.WHITE, 0.6), (0.35 if gate else 0.2) * (1.0 - e) * (1.0 - e) * (1.0 - e)))
		# the flash that hides the swap
		# (timed in seconds round the midpoint, so a long tunnel's flash stays
		# a blink instead of washing out its middle)
		var flash := clampf(1.0 - absf(float(tr.t) - float(tr.dur) * 0.5) / (0.07 * duration), 0.0, 1.0) * (0.35 if reduced else 0.9)
		if flash > 0.0:
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.92, 1.0, flash))

	## Text with a dark edge.
	func _say(ci: Control, f: Font, at: Vector2, txt: String, al: int, w: float, fs: int, col: Color):
		ci.draw_string_outline(f, at, txt, al, w, fs, 6, Color(0.01, 0.02, 0.07, 0.85 * col.a))
		ci.draw_string(f, at, txt, al, w, fs, col)

	func _labels(ci: Control, k: float, tr: Dictionary):
		var g = ci.hub.g
		var size := ci.size
		var fly := flown(tr)
		var strength := sin(clampf(k, 0.0, 1.0) * PI)
		var rate := float(tr.get("rate", 1.0))
		var route: Dictionary = tr.opts.get("route", {})
		var prog := clampf(float(tr.t) / maxf(0.01, float(tr.dur)), 0.0, 1.0)
		var left := float(tr.dur) - float(tr.t)
		# a soft dark band behind the lines at the top and the bottom
		for band in [size.y * 0.12, size.y * 0.93]:
			_soft(ci, Vector2(size.x * 0.5, band), size.y * 0.2, Color(0.01, 0.015, 0.05, 0.5 * strength))
		var f: Font = g.ui.ui_bold
		# a long trip (another planet, up to 35 s) shows a countdown so the
		# tunnel never looks stuck
		var secs := int(ceil(left / maxf(rate, 1.0)))
		var long_trip := float(tr.dur) > duration + 0.01
		if not tr.done:
			var a2 := clampf(k / 0.15, 0.0, 1.0)
			var txt := "JUMPING TO " + str(tr.label)
			if float(tr.hold) > 0.0:
				txt += "  •  LANE STABILISING"
			elif long_trip:
				txt += "  •  ARRIVING IN %d s" % secs
			_say(ci, f, Vector2(0, size.y * 0.12), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(0.62, 0.86, 1.0, a2))
			_say(ci, f, Vector2(0, size.y * 0.12 + 14), "FLY THE LINE WITH WASD TO GO FASTER" if fly else "STEER WITH WASD", HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(0.62, 0.86, 1.0, a2 * 0.5))
		elif long_trip and secs > 1:
			_say(ci, f, Vector2(0, size.y * 0.12), "DROPPING OUT IN %d s" % secs, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(0.62, 0.86, 1.0, 0.8))
		if fly and strength > 0.3:
			var on2 := float(tr.get("off", 1.0)) < LANE_W
			var hint := "ON THE LINE  ·  DRIVE x%.1f" % rate if on2 else "STEER TO THE LINE"
			_say(ci, f, Vector2(0, size.y * 0.93), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8),
				Color(0.45, 1.0, 0.7, 0.9) if on2 else Color(1.0, 0.75, 0.4, 0.8))
		if not route.is_empty():
			_route_strip(ci, g, route, prog, strength)
		title(ci, tr, k, g)

	## The trip's route along the system's orbits: a dot per planet from
	## where you left to where you are going, and your ship moving along it.
	func _route_strip(ci: Control, g, route: Dictionary, prog: float, strength: float):
		var a := int(route.from)
		var b := int(route.to)
		var n := absi(b - a)
		if n < 1:
			return
		var size := ci.size
		var w := minf(size.x * 0.5, 120.0 + 70.0 * float(n))
		var y := size.y * 0.12 + 40.0
		var x0 := (size.x - w) * 0.5
		var al := clampf(strength * 2.0, 0.0, 1.0)
		var f: Font = g.ui.ui_font
		ci.draw_line(Vector2(x0, y), Vector2(x0 + w, y), Color(0.62, 0.86, 1.0, 0.35 * al), 2.0)
		ci.draw_line(Vector2(x0, y), Vector2(x0 + w * prog, y), Color(0.62, 0.86, 1.0, 0.9 * al), 2.0)
		var step := 1 if b > a else -1
		for j in range(n + 1):
			var pl: Dictionary = g.db.planets[a + step * j]
			var px := x0 + w * float(j) / float(n)
			var passed := prog >= float(j) / float(n) - 0.001
			var col := Color(str(pl.get("color", "#8899aa")))
			var end := j == 0 or j == n
			ci.draw_circle(Vector2(px, y), 6.0 if end else 4.0, Color(col, (1.0 if passed or end else 0.45) * al))
			if end or n <= 6:
				_say(ci, f, Vector2(px - 60.0, y + 20.0), str(pl.name).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 120.0, g.ui.fs(7),
					Color(0.8, 0.92, 1.0, (0.9 if end else 0.5) * al))
		# your ship on the line, pointing the way you travel
		var sx := x0 + w * prog
		var d := float(step)
		var tri := PackedVector2Array([Vector2(sx + 7.0 * d, y), Vector2(sx - 5.0 * d, y - 6.0), Vector2(sx - 5.0 * d, y + 6.0)])
		ci.draw_colored_polygon(tri, Color(1.0, 1.0, 1.0, al))
