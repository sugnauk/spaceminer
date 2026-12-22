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
	## down a tube of voxel blocks (lit inner faces, dark caps facing you, a
	## glowing panel here and there) that rush past at real depth, so near
	## blocks sweep by and far ones crawl. Light ribbons hang inside the tube
	## as a volumetric layer, voxel dust and star streaks give close
	## parallax, the tube sways and bends toward where you steer, the camera
	## banks with the stick and the walls slam in round you as the drive
	## engages, then open out as you drop back to normal space.
	const SPEED := 7.0              # tunnel units a second
	const ZFAR := 16.0              # far end of the tube (the light)
	const NEAR := 0.3               # near clip
	const DZ := 0.6                 # depth of one ring of wall blocks
	const SEGS := 28                # blocks round one ring
	const SHIP_Z := 2.4             # the ship's depth ahead of the camera
	const K := 0.8                  # tube units one steer unit moves the ship
	const LOOK := 0.09              # lane seconds ahead per tube unit (trips)
	const TUBE_R := 1.3             # the tube wall's radius
	const CUBE := 0.14              # a wall voxel's size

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

	static func _poly(items: Array, z: float, pts: PackedVector2Array, col: Color):
		# skip slivers and twisted quads: they will not triangulate
		if col.a <= 0.01:
			return
		var a := 0.0
		var sgn := 0
		var n := pts.size()
		for i in range(n):
			var p: Vector2 = pts[i]
			var q: Vector2 = pts[(i + 1) % n]
			var r: Vector2 = pts[(i + 2) % n]
			a += p.x * q.y - q.x * p.y
			var cr := (q - p).cross(r - q)
			var cs := 1 if cr > 0.0 else -1
			if sgn != 0 and cs != sgn:
				return
			sgn = cs
		if absf(a) > 2.0:
			items.append([z, 0, pts, col])

	## A glowing voxel at a tube point: a small cube seen from behind,
	## its lit top and darker side, with a soft halo when it glows.
	static func _voxel(items: Array, cam: Dictionary, xy: Vector2, z: float, size: float, col: Color, al: float, halo := 0.0):
		var p := _pt(cam, xy, z)
		var e := clampf(size * float(cam.f) / z * 0.5, 1.0, 5.0)
		if halo > 0.0:
			items.append([z + 0.003, 3, p, e * 2.0, Color(col, al * halo * 0.15)])
		_poly(items, z + 0.002, PackedVector2Array([p + Vector2(-e, -e), p + Vector2(e, -e), p + Vector2(e, e), p + Vector2(-e, e)]), Color(col.darkened(0.25), al))
		_poly(items, z + 0.001, PackedVector2Array([p + Vector2(-e, -e), p + Vector2(e, -e), p + Vector2(e * 0.55, -e * 0.35), p + Vector2(-e * 0.55, -e * 0.35)]), Color(col.lerp(Color.WHITE, 0.55), al))
		_poly(items, z + 0.0015, PackedVector2Array([p + Vector2(e, -e), p + Vector2(e, e), p + Vector2(e * 0.55, e * 0.55), p + Vector2(e * 0.55, -e * 0.35)]), Color(col.darkened(0.5), al))

	## Voxel particles and voxel light streaks inside the tube. Particles
	## stream from the far light toward you and over the ship (they pass
	## it on every side and the near ones draw over it); streaks are short
	## trails of glowing cubes, brightest at the head, rushing past.
	func _inner(items: Array, cam: Dictionary, tr: Dictionary, t: float, fly: bool, c1: Color, c2: Color, strength: float, rate: float, reduced: bool):
		var s := dist(tr)
		var rng := RandomNumberGenerator.new()
		rng.seed = 911
		var ship_xy: Vector2 = tr.steer * K + Vector2(0, 0.5)
		# particles round the ship's path
		var npart := 24 if reduced else 70
		for i in range(npart):
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.12, 0.75)
			var spd := rng.randf_range(0.9, 1.4)
			var z := fposmod(rng.randf() * ZFAR - s * spd, ZFAR)
			if z < NEAR + 0.05:
				continue
			# near the ship they hug its path, far off they spread with the tube
			var hug := clampf(1.0 - absf(z - SHIP_Z) / 6.0, 0.0, 1.0)
			var xy: Vector2 = _axis(tr, z, t, fly).lerp(ship_xy, hug) + Vector2.from_angle(a) * r * (0.6 + 0.4 * (1.0 - hug))
			var col := c1 if i % 3 else c2
			if i % 13 == 0:
				col = Color(1.0, 0.85, 0.6)
			var al := strength * clampf((ZFAR - z) / 5.0, 0.0, 1.0) * clampf((z - NEAR) / 0.4, 0.0, 1.0)
			_voxel(items, cam, xy, z, rng.randf_range(0.018, 0.034), col.lerp(Color.WHITE, 0.3), al, 1.0 if i % 4 == 0 else 0.0)
		# voxel light streaks: a few cubes in a row, fading behind the head
		var nst := 0 if reduced else 26
		var ts := s * (1.0 + (rate - 1.0) * 1.5)
		for i in range(nst):
			var a2 := rng.randf() * TAU
			var r2 := rng.randf_range(0.3, 1.0)
			var sp := rng.randf_range(1.2, 1.9)
			var z0 := fposmod(rng.randf() * ZFAR - ts * sp, ZFAR)
			var col2 := c1 if i % 2 else c2
			var o := Vector2.from_angle(a2) * r2
			var n := 5
			for k in range(n):
				var zk := z0 + float(k) * (0.18 + 0.1 * strength * rate)
				if zk < NEAR + 0.05 or zk > ZFAR:
					continue
				var head := 1.0 - float(k) / float(n)
				var al2 := strength * head * clampf((ZFAR - zk) / 5.0, 0.0, 1.0) * clampf((zk - NEAR) / 0.4, 0.0, 1.0)
				_voxel(items, cam, _axis(tr, zk, t, fly) + o, zk, 0.03, col2.lerp(Color.WHITE, 0.45 * head), al2, 0.8 * head)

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

	## The tunnel's rings, drawn with the game's voxel models at depth: a
	## gate jump flies down a run of its gate's ring and frame, a lightspeed
	## jump down rings of lane buoys. Each is scaled by its depth (near ones
	## sweep past huge, far ones crawl) and lit by the far light and the
	## ship's engines.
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
		v.add_light(far, 200.0, float(cam.f) * 1.2, Color(tr.opts.get("gate", Color(0.6, 0.85, 1.0))).lerp(Color.WHITE, 0.4), 0.55)
		v.add_light(_pt(cam, Vector2(tr.steer) * K + Vector2(0, 0.7), SHIP_Z), 60.0, float(cam.f) * 0.5, Color(0.5, 0.75, 1.0), 0.35)
		for j in range(int(ZFAR / gap) + 1 if gate else -1, -1, -1):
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
	## a second: arcs between the gate rings (or along the lane's walls),
	## and now and then one that strikes past the ship. The voxel layer
	## lights the hull and rings from each strike.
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
		var gate: bool = tr.opts.has("gate")
		var col: Color = (tr.opts.gate if gate else Color(0.55, 0.8, 1.0)).lerp(Color.WHITE, 0.3)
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
			for k in range(11):
				var u := float(k) / 10.0
				var jit := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.13 * sin(u * PI)
				pts.append(_pt(cam, p0.lerp(p1, u) + jit, lerpf(z0, z1, u)))
			out.append([pts, col])
		return out
	static var g_reduced := false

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
		var c1: Color = tr.opts.gate if gate else Color(0.35, 0.75, 1.0)
		var c2: Color = c1.lerp(Color(0.75, 0.4, 1.0), 0.55) if gate else Color(0.62, 0.38, 1.0)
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
		var items := []
		_inner(items, cam, tr, t, fly, c1, c2, strength, rate, reduced)
		if fly:
			# the lane's centre line from far ahead down to the ship, with
			# lights running along it
			var prev := Vector2.INF
			for i in range(30):
				var z2 := SHIP_Z + (ZFAR - SHIP_Z) * pow(float(i) / 29.0, 1.6)
				var p := _pt(cam, lane_at(tr, t + (z2 - SHIP_Z) * LOOK) * K, z2)
				if prev != Vector2.INF:
					items.append([z2, 1, prev, p, Color(0.45, 1.0, 0.85, 0.65 * strength), 2.0 + 16.0 / z2])
				prev = p
			var s := dist(tr)
			for i in range(12):
				var z3 := SHIP_Z + fposmod(float(i) * 1.2 - s * 0.6, ZFAR - SHIP_Z)
				var p3 := _pt(cam, lane_at(tr, t + (z3 - SHIP_Z) * LOOK) * K, z3)
				items.append([z3 - 0.01, 3, p3, 3.0 + 30.0 / z3, Color(0.6, 1.0, 0.9, strength * clampf((ZFAR - z3) / 4.0, 0.0, 1.0))])
		items.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
		# the far light's core over the rings' far end, then the particles
		# down to the ship
		var at := 0
		# (this layer adds light: everything here glows over the rings)
		# haze: soft light hanging in the tube at every depth
		var R2 := rk * TUBE_R
		for zh in [1.6, 2.6, 4.0, 6.0, 9.0, 13.0]:
			var hz: float = zh
			_soft(ci, _pt(cam, _axis(tr, hz, t, fly), hz), R2 * float(cam.f) / hz * 1.05, Color(c1.lerp(c2, hz / ZFAR), 0.11 * strength))
		# the far light: a white-hot core in a coloured bloom
		_soft(ci, far, size.y * 0.3 * pulse, Color(c1, 0.5 * strength))
		_soft(ci, far, size.y * 0.1 * pulse, Color(1, 1, 1, 0.9 * strength))
		# the drive's energy: three arms of glowing voxel motes spiralling
		# out of the light and past you
		var sd := dist(tr)
		if not reduced:
			var arms := 3 if gate else 6
			for arm in range(arms):
				var rr2 := R2 * (0.8 if arm % 2 else 0.95)
				for m in range(60):
					var cm := (c1 if arm % 2 else c2).lerp(Color.WHITE, 0.3)
					for tail in range(3):
						var zm := fposmod(float(m) * 0.27 - sd * 1.1, ZFAR) + float(tail) * 0.09
						if zm < NEAR + 0.2:
							continue
						var am := TAU * float(arm) / float(arms) + zm * 0.55 * (1.0 if arm % 2 else -1.0) + t * 1.6
						var pm := _pt(cam, _axis(tr, zm, t, fly) + Vector2.from_angle(am) * rr2, zm)
						var em := clampf(0.028 * float(cam.f) / zm, 1.0, 7.0) * (1.0 - 0.25 * float(tail))
						var fm := strength * clampf((ZFAR - zm) / 5.0, 0.0, 1.0) * clampf((zm - NEAR) / 1.0, 0.0, 1.0) * (1.0 - 0.3 * float(tail))
						ci.draw_rect(Rect2(pm - Vector2(em, em), Vector2(em, em) * 2.0), Color(cm, 0.8 * fm))
		# lightning
		for arc in tr.get("_arcs", []):
			var pts: PackedVector2Array = arc[0]
			var ac: Color = arc[1]
			ci.draw_polyline(pts, Color(ac, 0.18 * strength), 14.0)
			ci.draw_polyline(pts, Color(ac, 0.5 * strength), 5.0)
			ci.draw_polyline(pts, Color(1, 1, 1, 0.95 * strength), 1.8)
		at = _paint(ci, items, at, int(SHIP_Z))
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
		if strength > 0.05:
			var flick := 0.7 + 0.3 * sin(t * 40.0)
			var boost := (rate - 1.0) / (RUN_MAX - 1.0) if fly else 0.0
			# engine plumes trailing back toward the camera in perspective
			var tail_xy := ship_xy + Vector2(0, 0.28)
			for side in [-0.1, 0.1]:
				var pa := _pt(cam, tail_xy + Vector2(side, 0), SHIP_Z)
				var pb := _pt(cam, tail_xy + Vector2(side * 1.3, -0.02), SHIP_Z - 0.7 - 0.5 * boost)
				ci.draw_line(pa, pb, Color(0.5, 0.8, 1.0, 0.35 * strength * flick), 16.0 + 10.0 * boost)
				ci.draw_line(pa, pb, Color(0.85, 0.95, 1.0, 0.8 * strength), 4.0)
		# the particles and streaks between the ship and the camera, over it
		_paint(ci, items, at)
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
			ci.draw_string(f, Vector2(0, size.y * 0.12), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(0.62, 0.86, 1.0, a2))
			ci.draw_string(f, Vector2(0, size.y * 0.12 + 14), "FLY THE LINE WITH WASD TO GO FASTER" if fly else "STEER WITH WASD", HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(0.62, 0.86, 1.0, a2 * 0.5))
		elif long_trip and secs > 1:
			ci.draw_string(f, Vector2(0, size.y * 0.12), "DROPPING OUT IN %d s" % secs, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(0.62, 0.86, 1.0, 0.8))
		if fly and strength > 0.3:
			var on2 := float(tr.get("off", 1.0)) < LANE_W
			var hint := "ON THE LINE  ·  DRIVE x%.1f" % rate if on2 else "STEER TO THE LINE"
			ci.draw_string(f, Vector2(0, size.y * 0.93), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8),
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
				ci.draw_string(f, Vector2(px - 60.0, y + 20.0), str(pl.name).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 120.0, g.ui.fs(7),
					Color(0.8, 0.92, 1.0, (0.9 if end else 0.5) * al))
		# your ship on the line, pointing the way you travel
		var sx := x0 + w * prog
		var d := float(step)
		var tri := PackedVector2Array([Vector2(sx + 7.0 * d, y), Vector2(sx - 5.0 * d, y - 6.0), Vector2(sx - 5.0 * d, y + 6.0)])
		ci.draw_colored_polygon(tri, Color(1.0, 1.0, 1.0, al))
