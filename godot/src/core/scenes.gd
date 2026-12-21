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
	const SPREAD := 0.2             # screen share one steer unit moves the ship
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
	## Screen point of steer offset L at depth z (0 far, 1 at the ship).
	static func proj(size: Vector2, L: Vector2, z: float) -> Vector2:
		return size * 0.5 + (L * size * SPREAD + Vector2(0, size.y * 0.16)) * z * z
	func input(tr: Dictionary, dir: Vector2, dt: float):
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
	## v0.189 hyperspace look under the rings and lane: depth that glows
	## towards a white light at the tunnel's end, a twisting wall of light
	## bands rushing past (cyan and violet, or the gate's colour), an entry
	## punch as the drive engages and a bloom round the far light.
	func _hyperspace(ci: Control, tr: Dictionary, c: Vector2, size: Vector2, reach: float, t: float, strength: float, rate: float, reduced: bool):
		var gate: bool = tr.opts.has("gate")
		var c1: Color = tr.opts.gate if gate else Color(0.35, 0.75, 1.0)
		var c2: Color = c1.lerp(Color(0.75, 0.4, 1.0), 0.55) if gate else Color(0.62, 0.38, 1.0)
		var deep := Color(0.02, 0.01, 0.08)
		# depth: dark at the rim, brightening into the far light
		for i in range(16):
			var u := float(i) / 15.0
			var r := reach * (1.0 - u) * (1.0 - u) + 6.0
			var col := deep.lerp(c1.lerp(c2, 0.5 + 0.5 * sin(t * 0.7 + u * 3.0)), 0.06 + 0.94 * u * u * u)
			ci.draw_circle(c, r, Color(col, (0.05 + 0.09 * u) * strength))
		# the tunnel wall: bands of light on a twisting tube, rushing outwards
		if not reduced:
			var rng := RandomNumberGenerator.new()
			rng.seed = 911
			var twist := t * 0.45
			var go := t * (0.55 + 0.35 * (rate - 1.0))
			for i in range(84):
				var a0 := rng.randf() * TAU
				var spd := rng.randf_range(0.6, 1.2)
				var z := fposmod(rng.randf() + go * spd, 1.0)
				var ln := rng.randf_range(0.08, 0.22)
				var z1 := minf(1.0, z + ln)
				var a := a0 + twist + z * 1.6
				var wa := rng.randf_range(0.015, 0.05)
				var r0 := z * z * reach
				var r1 := z1 * z1 * reach
				var col2 := c1 if i % 3 else c2
				if i % 11 == 0:
					col2 = Color(1.0, 0.85, 0.6)
				var al := strength * minf(1.0, z * 2.5) * 0.45
				var pts := PackedVector2Array([c + Vector2.from_angle(a - wa) * r0, c + Vector2.from_angle(a + wa) * r0,
					c + Vector2.from_angle(a + wa + ln * 1.6) * r1, c + Vector2.from_angle(a - wa + ln * 1.6) * r1])
				ci.draw_colored_polygon(pts, Color(col2, al))
		# the far light at the tunnel's end, pulsing with the drive
		var pulse := 0.85 + 0.15 * sin(t * 9.0)
		for i in range(5):
			var r2 := size.y * (0.02 + 0.035 * i) * pulse * (1.0 + 0.3 * (rate - 1.0))
			ci.draw_circle(c, r2, Color(c1.lerp(Color.WHITE, 0.9 - 0.15 * i), (0.55 - 0.1 * i) * strength))
		# chromatic fringe round the light
		ci.draw_arc(c + Vector2(3, 0), size.y * 0.16 * pulse, 0, TAU, 48, Color(1.0, 0.3, 0.4, 0.18 * strength), 3.0)
		ci.draw_arc(c - Vector2(3, 0), size.y * 0.16 * pulse, 0, TAU, 48, Color(0.3, 0.6, 1.0, 0.22 * strength), 3.0)
		# the entry punch: a white ring blown out as the drive engages
		var e := float(tr.t) / 0.5
		if e < 1.0:
			ci.draw_arc(c, reach * e, 0, TAU, 64, Color(c1.lerp(Color.WHITE, 0.7), 0.8 * (1.0 - e)), 6.0 + 30.0 * (1.0 - e))
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.35 * (1.0 - e) * (1.0 - e)))
		# arriving: the light rushes out to meet you
		var left := float(tr.dur) - float(tr.t)
		if tr.done and left < 0.6:
			var x := 1.0 - left / 0.6
			ci.draw_circle(c, reach * x * x, Color(c1.lerp(Color.WHITE, 0.8), 0.5 * x))

	## A gate jump's tunnel (gates.gd): gate rings in the territory's colour
	## rushing past, each in spinning segments like the ring you fired from,
	## round a bright core, with a flash in the colour as it opens.
	func _gate_rings(ci: Control, tr: Dictionary, c: Vector2, steer: Vector2, size: Vector2, reach: float, t: float, strength: float):
		var gc: Color = tr.opts.gate
		var open_k := clampf(float(tr.t) / 0.35, 0.0, 1.0)
		if open_k < 1.0:
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(gc.lerp(Color.WHITE, 0.6), 0.7 * (1.0 - open_k)))
		for i in range(12):
			var z := fposmod(float(i) / 12.0 + t * 1.1, 1.0)
			var r := z * z * reach
			var ring_c := c + steer * size * 0.12 * z
			var col := Color(gc, 0.55 * strength * z)
			var spin := t * (1.5 if i % 2 else -1.5) + float(i) * 0.7
			for sgi in range(8):
				var a0 := spin + TAU * float(sgi) / 8.0
				ci.draw_arc(ring_c, r, a0, a0 + TAU / 8.0 * 0.78, 8, col, 1.5 + 4.0 * z)
		ci.draw_circle(c, size.y * 0.04, Color(gc.lerp(Color.WHITE, 0.7), 0.6 * strength))
		ci.draw_circle(c, size.y * 0.09, Color(gc, 0.18 * strength))
	func draw(ci: Control, k: float, tr: Dictionary):
		var g = ci.hub.g
		var size := ci.size
		var reduced: bool = g.settings.get("motion", false)
		var steer: Vector2 = tr.steer
		var fly := flown(tr)
		var c := size * 0.5 - steer * size * 0.12
		var t := float(tr.t) + float(tr.hold)
		var strength := sin(clampf(k, 0.0, 1.0) * PI)
		var rate := float(tr.get("rate", 1.0))
		# the tunnel darkens the world on the way in and out
		var dark := clampf(strength * 1.4, 0.0, 1.0)
		ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.06, 0.9 * dark))
		var reach := size.length() * 0.6
		_hyperspace(ci, tr, c, size, reach, t, strength, rate, reduced)
		if fly:
			c = size * 0.5
			# lane rings rushing past, bending along the lane ahead
			for i in range(14):
				var z := fposmod(float(i) / 14.0 + t * 0.9 * rate, 1.0)
				var L := lane_at(tr, t + (1.0 - z) * 1.2)
				var col := Color(0.35, 0.6, 1.0, 0.4 * strength * z)
				ci.draw_arc(proj(size, L, z), z * z * reach * 0.9, 0.0, TAU, 48, col, 1.0 + 3.0 * z)
			# the lane's centre line: lights from far ahead to the ship
			var prev := Vector2.INF
			for i in range(24):
				var z2 := 0.12 + 0.88 * float(i) / 23.0
				var p := proj(size, lane_at(tr, t + (1.0 - z2) * 1.2), z2)
				if prev != Vector2.INF:
					ci.draw_line(prev, p, Color(0.45, 1.0, 0.85, 0.45 * strength), 1.5 + 4.0 * z2)
				prev = p
			for i in range(10):
				var z3 := fposmod(float(i) / 10.0 + t * 1.3 * rate, 1.0)
				var p3 := proj(size, lane_at(tr, t + (1.0 - z3) * 1.2), z3)
				ci.draw_circle(p3, 2.0 + 8.0 * z3 * z3, Color(0.6, 1.0, 0.9, strength * minf(1.0, z3 * 1.6)))
		elif tr.opts.has("gate"):
			_gate_rings(ci, tr, c, steer, size, reach, t, strength)
		else:
			for i in range(10):
				var z := fposmod(float(i) / 10.0 + t * 0.9, 1.0)
				var r := z * z * reach
				var col := Color(0.35, 0.6, 1.0, 0.35 * strength * z)
				var ring_c := c + steer * size * 0.12 * z
				ci.draw_arc(ring_c, r, 0.0, TAU, 48, col, 1.0 + 3.0 * z)
		# star streaks (faster on the line)
		if not reduced:
			var rng := RandomNumberGenerator.new()
			rng.seed = 77
			var ts := t * (1.0 + (rate - 1.0) * 1.5)
			for i in range(180):
				var a := rng.randf() * TAU
				var sp := rng.randf_range(0.3, 1.0)
				var r0 := fposmod(rng.randf() + ts * 1.4 * sp, 1.0)
				var r1 := minf(1.2, r0 + 0.1 * strength * sp * rate)
				var dir := Vector2.from_angle(a)
				var tint := Color(0.62, 0.86, 1.0) if i % 5 else Color(1.0, 0.8, 0.6)
				ci.draw_line(c + dir * r0 * r0 * reach, c + dir * r1 * r1 * reach, Color(tint, 0.7 * strength), 1.0 + 2.0 * sp * strength)
		var route: Dictionary = tr.opts.get("route", {})
		var prog := clampf(float(tr.t) / maxf(0.01, float(tr.dur)), 0.0, 1.0)
		if not route.is_empty():
			_flybys(ci, g, route, prog, c, reach, strength)
		# the ship, seen from behind, steering in the tunnel
		var sp2 := size * 0.5 + steer * size * (SPREAD if fly else 0.18) + Vector2(0, size.y * 0.16)
		if fly and strength > 0.05:
			# the target bracket where the line meets the ship
			var lp := proj(size, lane_at(tr, t), 1.0)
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
			# engine glow trails behind (towards the viewer), then the hull, nose up
			var vsz := Vector2(180, 180) * (0.7 + 0.3 * strength)
			var tail := sp2 + Vector2(0, vsz.y * 0.32)
			var boost := (rate - 1.0) / (RUN_MAX - 1.0) if fly else 0.0
			ci.draw_circle(tail, (10.0 + 10.0 * boost) * flick * strength, Color(0.5, 0.8, 1.0, 0.35 * strength))
			ci.draw_circle(tail, 5.0 * flick, Color(0.85, 0.95, 1.0, 0.9 * strength))
			var vt: Texture2D = g.vworld.hull_thumb(int(g.S.hull_id), Vector2i(180, 180), -PI / 2.0) if g.vworld else null
			var bank: float = (float(tr.get("steer_v", Vector2.ZERO).x) * 0.3) if fly else steer.x * 0.35
			if vt:
				ci.draw_set_transform(sp2, bank, Vector2.ONE)
				ci.draw_texture_rect(vt, Rect2(-vsz * 0.5, vsz), false, Color(1, 1, 1, strength))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# the flash that hides the swap
		# (timed in seconds round the midpoint, so a long tunnel's flash stays
		# a blink instead of washing out its middle)
		var flash := clampf(1.0 - absf(float(tr.t) - float(tr.dur) * 0.5) / (0.07 * duration), 0.0, 1.0) * (0.35 if reduced else 0.9)
		if flash > 0.0:
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.8, 0.92, 1.0, flash))
		var f: Font = g.ui.ui_bold
		# a long trip (another planet, up to 35 s) shows a countdown so the
		# tunnel never looks stuck
		var left := int(ceil((float(tr.dur) - float(tr.t)) / maxf(rate, 1.0)))
		var long_trip := float(tr.dur) > duration + 0.01
		if not tr.done:
			var a2 := clampf(k / 0.15, 0.0, 1.0)
			var txt := "JUMPING TO " + str(tr.label)
			if float(tr.hold) > 0.0:
				txt += "  •  LANE STABILISING"
			elif long_trip:
				txt += "  •  ARRIVING IN %d s" % left
			ci.draw_string(f, Vector2(0, size.y * 0.12), txt, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(0.62, 0.86, 1.0, a2))
			ci.draw_string(f, Vector2(0, size.y * 0.12 + 14), "FLY THE LINE WITH WASD TO GO FASTER" if fly else "STEER WITH WASD", HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(0.62, 0.86, 1.0, a2 * 0.5))
		elif long_trip and left > 1:
			ci.draw_string(f, Vector2(0, size.y * 0.12), "DROPPING OUT IN %d s" % left, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8), Color(0.62, 0.86, 1.0, 0.8))
		if fly and strength > 0.3:
			var on2 := float(tr.get("off", 1.0)) < LANE_W
			var hint := "ON THE LINE  ·  DRIVE x%.1f" % rate if on2 else "STEER TO THE LINE"
			ci.draw_string(f, Vector2(0, size.y * 0.93), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x, g.ui.fs(8),
				Color(0.45, 1.0, 0.7, 0.9) if on2 else Color(1.0, 0.75, 0.4, 0.8))
		if not route.is_empty():
			_route_strip(ci, g, route, prog, strength)
		title(ci, tr, k, g)

	## Each planet the trip crosses rushes past the ship, off to one side,
	## as the ship reaches its orbit.
	func _flybys(ci: Control, g, route: Dictionary, prog: float, c: Vector2, reach: float, strength: float):
		var a := int(route.from)
		var b := int(route.to)
		var n := absi(b - a)
		if n < 2:
			return
		var step := 1 if b > a else -1
		for j in range(1, n):
			var at := float(j) / float(n)
			var z := (prog - at + 0.06) / 0.12
			if z <= 0.0 or z >= 1.0:
				continue
			var pl: Dictionary = g.db.planets[a + step * j]
			var side := Vector2(-1.0, -0.35) if j % 2 else Vector2(1.0, -0.2)
			var p := c + side.normalized() * z * z * reach * 1.1
			var r := 6.0 + 180.0 * z * z * z
			var col := Color(str(pl.get("color", "#8899aa")))
			var al := sin(z * PI) * strength
			ci.draw_circle(p, r * 1.15, Color(col.lightened(0.3), 0.18 * al))
			ci.draw_circle(p, r, Color(col, 0.9 * al))
			ci.draw_circle(p + Vector2(r * 0.25, r * 0.25), r * 0.8, Color(Color(str(pl.get("shade", "#303040"))), 0.55 * al))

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
