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

## The simulation is held only by a mode registered with keep_sim false.
func sim_held() -> bool:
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
	func _draw():
		var tr: Dictionary = hub.trans
		if tr.is_empty():
			return
		tr.seq.draw(self, Seq.shape(float(tr.t), float(tr.dur), float(tr.seq.duration)), tr)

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
	## v0.195 the tunnel in true perspective: a camera rides behind the ship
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
	const SEGS := 20                # blocks round one ring
	const SHIP_Z := 2.4             # the ship's depth ahead of the camera
	const K := 0.8                  # tube units one steer unit moves the ship
	const LOOK := 0.09              # lane seconds ahead per tube unit (trips)
	const TUBE_R := 1.3             # the tube wall's radius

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

	func _wall(items: Array, cam: Dictionary, tr: Dictionary, t: float, fly: bool, glow: Color, glow2: Color, strength: float, rk: float, reduced: bool):
		var s := dist(tr)
		var first := int(floor(s / DZ))
		var rings := int(ZFAR / DZ)
		var occ := 40 if reduced else 58
		var wseg := TAU / float(SEGS)
		var panel := Color(0.09, 0.11, 0.19).lerp(glow, 0.12)
		for j in range(rings, -1, -1):
			var i := first + j
			var z0 := float(i) * DZ - s
			var z1 := z0 + DZ * 0.86
			if z1 <= NEAR:
				continue
			var cap := z0 > NEAR
			z0 = maxf(z0, NEAR)
			var a0c: Vector2 = _axis(tr, z0, t, fly)
			var a1c: Vector2 = _axis(tr, z1, t, fly)
			var fog := pow(clampf(z0 / ZFAR, 0.0, 1.0), 1.3) * 0.85
			var fade := clampf((z0 - NEAR) / 1.4, 0.0, 1.0) * clampf((ZFAR - z0) / 3.0, 0.0, 1.0) * strength
			var twist := float(i) * 0.09
			for seg in range(SEGS):
				var h := absi(hash(i * 7919 + seg * 131)) 
				if h % 100 >= occ:
					continue
				var R := rk * TUBE_R
				var rin := R - (0.06 + float((h >> 8) % 100) / 100.0 * 0.2)
				var lit := (h >> 16) % 7 == 0
				var a0 := float(seg) * wseg + twist
				var a1 := a0 + wseg * 0.84
				var d0 := Vector2.from_angle(a0)
				var d1 := Vector2.from_angle(a1)
				# lit from above: faces on the floor of the tube catch more
				var shade := 0.75 + 0.35 * (0.5 - 0.5 * sin((a0 + a1) * 0.5))
				var inner := panel.lightened(0.1) * shade
				if lit:
					inner = (glow if seg % 2 else glow2).lerp(Color.WHITE, 0.15)
				inner = inner.lerp(glow.lerp(Color.WHITE, 0.4), fog)
				_poly(items, z0 + DZ * 0.5, PackedVector2Array([
					_pt(cam, a0c + d0 * rin, z0), _pt(cam, a0c + d1 * rin, z0),
					_pt(cam, a1c + d1 * rin, z1), _pt(cam, a1c + d0 * rin, z1)]), Color(inner, fade * (0.95 if lit else 0.9)))
				if cap:
					# the cap facing you: dark against the light, rimmed by it
					var capc := panel.darkened(0.25).lerp(glow.darkened(0.3), fog)
					var p0 := _pt(cam, a0c + d0 * rin, z0)
					var p1 := _pt(cam, a0c + d1 * rin, z0)
					_poly(items, z0, PackedVector2Array([_pt(cam, a0c + d0 * R, z0), _pt(cam, a0c + d1 * R, z0), p1, p0]), Color(capc, fade))
					items.append([z0 - 0.001, 1, p0, p1, Color(glow.lerp(Color.WHITE, 0.5), fade * (0.9 if lit else 0.35)), 1.0 + 40.0 / maxf(z0, 1.0)])

	## Ribbons of light inside the tube (the volumetric layer), voxel dust
	## and star streaks: things between you and the wall at every depth.
	func _inner(items: Array, cam: Dictionary, tr: Dictionary, t: float, fly: bool, c1: Color, c2: Color, strength: float, rate: float, reduced: bool):
		var s := dist(tr)
		var rng := RandomNumberGenerator.new()
		rng.seed = 911
		var nb := 0 if reduced else 46
		for i in range(nb):
			var a := rng.randf() * TAU + t * 0.3
			var r := rng.randf_range(0.5, 0.85)
			var spd := rng.randf_range(0.5, 1.1)
			var ln := rng.randf_range(1.2, 3.2)
			var z0 := fposmod(rng.randf() * ZFAR - s * spd, ZFAR)
			var z1 := minf(ZFAR, z0 + ln)
			z0 = maxf(z0, NEAR)
			if z1 - z0 < 0.2:
				continue
			var wa := rng.randf_range(0.03, 0.08)
			var x0: Vector2 = _axis(tr, z0, t, fly)
			var x1: Vector2 = _axis(tr, z1, t, fly)
			var col := c1 if i % 3 else c2
			if i % 11 == 0:
				col = Color(1.0, 0.85, 0.6)
			var al := strength * 0.32 * clampf((z0 - NEAR) / 1.0, 0.0, 1.0)
			for wide in [2.4, 1.0]:
				var w: float = wa * wide
				_poly(items, (z0 + z1) * 0.5, PackedVector2Array([
					_pt(cam, x0 + Vector2.from_angle(a - w) * r, z0), _pt(cam, x0 + Vector2.from_angle(a + w) * r, z0),
					_pt(cam, x1 + Vector2.from_angle(a + w + 0.15) * r, z1), _pt(cam, x1 + Vector2.from_angle(a - w + 0.15) * r, z1)]),
					Color(col, al * (0.35 if wide > 1.5 else 1.0)))
		# voxel dust: small cubes drifting past close by
		var nd := 12 if reduced else 40
		for i in range(nd):
			var a2 := rng.randf() * TAU
			var r2 := rng.randf_range(0.25, 0.8)
			var z := fposmod(rng.randf() * ZFAR - s * 1.05, ZFAR)
			if z < NEAR + 0.1:
				continue
			var xy: Vector2 = _axis(tr, z, t, fly) + Vector2.from_angle(a2) * r2
			var p := _pt(cam, xy, z)
			var e := 0.035 * float(cam.f) / z
			var al2 := strength * clampf((ZFAR - z) / 4.0, 0.0, 1.0)
			var top := c1.lerp(Color.WHITE, 0.5)
			var tail := _pt(cam, xy, z + 0.5 * rate)
			items.append([z + 0.25, 1, p, tail, Color(c1, 0.3 * al2), e * 0.8])
			_poly(items, z, PackedVector2Array([p + Vector2(-e, -e), p + Vector2(e, -e), p + Vector2(e, e), p + Vector2(-e, e)]), Color(0.16, 0.18, 0.28, al2))
			_poly(items, z - 0.001, PackedVector2Array([p + Vector2(-e, -e), p + Vector2(e, -e), p + Vector2(e * 0.6, -e * 0.4), p + Vector2(-e * 0.6, -e * 0.4)]), Color(top, al2))
		# star streaks
		if not reduced:
			var ts := s * (1.0 + (rate - 1.0) * 1.5)
			for i in range(150):
				var a3 := rng.randf() * TAU
				var r3 := rng.randf_range(0.1, 0.9)
				var sp := rng.randf_range(0.6, 1.4)
				var z2 := fposmod(rng.randf() * ZFAR - ts * sp, ZFAR)
				var z3 := minf(ZFAR, z2 + 0.4 + 0.9 * sp * strength * rate)
				z2 = maxf(z2, NEAR)
				var tint := Color(0.62, 0.86, 1.0) if i % 5 else Color(1.0, 0.8, 0.6)
				var o := Vector2.from_angle(a3) * r3
				var al3 := 0.75 * strength * clampf((ZFAR - z2) / 5.0, 0.0, 1.0)
				items.append([z2, 1, _pt(cam, _axis(tr, z2, t, fly) + o, z2), _pt(cam, _axis(tr, z3, t, fly) + o, z3), Color(tint, al3), 1.0 + 6.0 / z2])

	## Rings round the tube: thin lane rings for a lightspeed jump, or the
	## gate's own segmented rings in its territory colour, spinning.
	func _rings(items: Array, cam: Dictionary, tr: Dictionary, t: float, fly: bool, strength: float, rk: float):
		var s := dist(tr)
		var gate: bool = tr.opts.has("gate")
		var gap := 2.6 if gate else 1.8
		var first := int(floor(s / gap))
		for j in range(int(ZFAR / gap) + 1):
			var i := first + j
			var z := float(i) * gap - s
			if z <= NEAR + 0.2 or z > ZFAR:
				continue
			var c := _pt(cam, _axis(tr, z, t, fly), z)
			var r := rk * TUBE_R * (0.9 if gate else 0.97) * float(cam.f) / z
			var fade := strength * clampf((z - NEAR) / 1.5, 0.0, 1.0) * clampf((ZFAR - z) / 4.0, 0.0, 1.0)
			if gate:
				var gc: Color = tr.opts.gate
				var spin := t * (1.5 if i % 2 else -1.5) + float(i) * 0.7
				var wd := 0.17 * float(cam.f) / z
				for sgi in range(8):
					var a0 := spin + TAU * float(sgi) / 8.0
					# a chunky segment: its dark body, the lit inner edge and
					# the glowing band between
					items.append([z, 2, c, r, a0, a0 + TAU / 8.0 * 0.78, Color(Color(0.16, 0.17, 0.24).lerp(gc, 0.25), fade), wd])
					items.append([z - 0.001, 2, c, r - wd * 0.12, a0, a0 + TAU / 8.0 * 0.78, Color(gc, fade * 0.9), wd * 0.3])
					items.append([z - 0.002, 2, c, r - wd * 0.45, a0, a0 + TAU / 8.0 * 0.78, Color(gc.lerp(Color.WHITE, 0.5), fade), maxf(1.0, wd * 0.1)])
					var node := c + Vector2.from_angle(a0) * r
					items.append([z - 0.003, 3, node, wd * 0.45, Color(gc.lerp(Color.WHITE, 0.6), fade)])
			else:
				items.append([z, 2, c, r, 0.0, TAU, Color(0.35, 0.6, 1.0, 0.45 * fade), 1.0 + 12.0 / z])

	## Each planet the trip crosses rushes past outside the tube, seen
	## through the gaps in its wall as the ship reaches its orbit.
	func _flybys3(items: Array, cam: Dictionary, g, route: Dictionary, prog: float, tr: Dictionary, t: float, strength: float):
		var a := int(route.from)
		var b := int(route.to)
		var n := absi(b - a)
		if n < 2:
			return
		var step := 1 if b > a else -1
		for j in range(1, n):
			var at := float(j) / float(n)
			var u := (prog - at + 0.06) / 0.12
			if u <= 0.0 or u >= 1.0:
				continue
			var z := ZFAR * (1.0 - u) + 0.6
			var pl: Dictionary = g.db.planets[a + step * j]
			var side := Vector2(-2.6, -1.0) if j % 2 else Vector2(2.6, -0.7)
			var p := _pt(cam, _axis(tr, z, t, true) + side, z)
			var r := 1.3 * float(cam.f) / z
			var col := Color(str(pl.get("color", "#8899aa")))
			var al := sin(u * PI) * strength
			items.append([ZFAR + 1.0, 3, p, r * 1.12, Color(col.lightened(0.3), 0.2 * al)])
			items.append([ZFAR + 0.9, 3, p, r, Color(col, 0.95 * al)])
			items.append([ZFAR + 0.8, 3, p + Vector2(r * 0.25, r * 0.25), r * 0.8, Color(Color(str(pl.get("shade", "#303040"))), 0.55 * al)])

	static func _paint(ci: Control, items: Array):
		items.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
		for it in items:
			match int(it[1]):
				0:
					ci.draw_colored_polygon(it[2], it[3])
				1:
					ci.draw_line(it[2], it[3], it[4], it[5])
				2:
					ci.draw_arc(it[2], it[3], it[4], it[5], 24 if it[5] - it[4] < 1.0 else 64, it[6], it[7])
				3:
					ci.draw_circle(it[2], it[3], it[4])

	func draw(ci: Control, k: float, tr: Dictionary):
		var g = ci.hub.g
		var size := ci.size
		var reduced: bool = g.settings.get("motion", false)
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
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.05, 0.96 * dark))
		# the drive engaging: the walls slam in round you from wide and the
		# lens kicks from narrow to wide; dropping out they open again
		var e := clampf(float(tr.t) / 0.7, 0.0, 1.0)
		var left := float(tr.dur) - float(tr.t)
		var x_out := clampf(1.0 - left / 0.7, 0.0, 1.0) if tr.done else 0.0
		var rk := 1.0 + 2.6 * (1.0 - e) * (1.0 - e) + 2.2 * x_out * x_out
		var ship_xy := steer * K + Vector2(0, 0.5)
		var cam := {"f": size.y * (1.3 - 0.42 * e * e + 0.25 * x_out) * (1.0 + 0.06 * (rate - 1.0)), "eye": steer * K * 0.35}
		var roll := 0.0
		var shake := Vector2.ZERO
		if not reduced:
			var sv: Vector2 = tr.get("steer_v", Vector2.ZERO)
			roll = -(sv.x * 0.22 if fly else steer.x * 0.16) + sin(t * 0.6) * 0.03
			var kick := (1.0 - e) * (1.0 - e) + x_out * x_out
			shake = Vector2(sin(t * 61.0), cos(t * 47.0)) * 7.0 * kick
		var vp := size * 0.5 + shake
		ci.draw_set_transform(vp, roll, Vector2.ONE)
		# the far light at the tube's end, behind everything
		var far := _pt(cam, _axis(tr, ZFAR, t, fly), ZFAR)
		var pulse := 0.85 + 0.15 * sin(t * 9.0)
		for i in range(6):
			var u := float(i) / 5.0
			var rr := size.y * (0.55 - 0.45 * u) * pulse * (1.0 + 0.3 * (rate - 1.0))
			ci.draw_circle(far, rr, Color(c1.lerp(c2, 0.5).lerp(Color.WHITE, u * u), (0.06 + 0.5 * u * u * u) * strength))
		var items := []
		var route: Dictionary = tr.opts.get("route", {})
		var prog := clampf(float(tr.t) / maxf(0.01, float(tr.dur)), 0.0, 1.0)
		if not route.is_empty():
			_flybys3(items, cam, g, route, prog, tr, t, strength)
		_wall(items, cam, tr, t, fly, c1, c2, strength, rk, reduced)
		_inner(items, cam, tr, t, fly, c1, c2, strength, rate, reduced)
		_rings(items, cam, tr, t, fly, strength, rk)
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
		_paint(ci, items)
		# the far light's core over the wall's far end
		ci.draw_circle(far, size.y * 0.035 * pulse, Color(c1.lerp(Color.WHITE, 0.9), 0.8 * strength))
		ci.draw_arc(far + Vector2(3, 0), size.y * 0.09 * pulse, 0, TAU, 40, Color(1.0, 0.3, 0.4, 0.16 * strength), 3.0)
		ci.draw_arc(far - Vector2(3, 0), size.y * 0.09 * pulse, 0, TAU, 40, Color(0.3, 0.6, 1.0, 0.2 * strength), 3.0)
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
			var vsz := Vector2(270, 270) * (0.75 + 0.25 * strength)
			# engine plumes trailing back toward the camera in perspective
			var tail_xy := ship_xy + Vector2(0, 0.28)
			for side in [-0.1, 0.1]:
				var pa := _pt(cam, tail_xy + Vector2(side, 0), SHIP_Z)
				var pb := _pt(cam, tail_xy + Vector2(side * 1.3, -0.02), SHIP_Z - 0.7 - 0.5 * boost)
				ci.draw_line(pa, pb, Color(0.5, 0.8, 1.0, 0.35 * strength * flick), 16.0 + 10.0 * boost)
				ci.draw_line(pa, pb, Color(0.85, 0.95, 1.0, 0.8 * strength), 4.0)
			var vt: Texture2D = g.vworld.hull_thumb(int(g.S.hull_id), Vector2i(270, 270), -PI / 2.0, 1.6) if g.vworld else null
			var bank: float = (float(tr.get("steer_v", Vector2.ZERO).x) * 0.3) if fly else steer.x * 0.35
			if vt:
				ci.draw_set_transform(vp + sp2.rotated(roll), roll + bank, Vector2(1.0, 0.82))
				ci.draw_texture_rect(vt, Rect2(-vsz * 0.5, vsz), false, Color(1, 1, 1, strength))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# arriving: the light rushes out to meet you
		if x_out > 0.0:
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(c1.lerp(Color.WHITE, 0.8), 0.45 * x_out * x_out))
		# the entry punch: a white wash as the drive engages
		if e < 1.0:
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(c1.lerp(Color.WHITE, 0.6), (0.7 if gate else 0.4) * (1.0 - e) * (1.0 - e) * (1.0 - e)))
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
