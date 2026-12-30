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
const RenderScale := preload("res://src/core/render_scale.gd")
const TravelPlanets := preload("res://src/galaxy/travel_planets.gd")

var g
var view := "system"
var views := {}            # name -> {"enter": Callable, "exit": Callable}
var modes := {}            # name -> {"scene", "sequence", "exit_sequence", "keep_sim"}
var sequences := {}        # name -> sequence object
var trans := {}            # running transition
var mode := ""             # active mode ("" = the space game)
var mode_node: Node = null
var mode_opts := {}
var inner: Node = null     # a room you stepped into inside this scene (board)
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
	register_sequence("blend", Blend.new())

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
	trans = {"kind": kind, "seq": seq, "label": label, "sub": sub, "mid": mid, "ready": ready, "t": dur * 0.49 if seq is Blend else 0.0, "dur": dur,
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
	var also: Callable = opts.get("ready", Callable())
	var ready := func() -> bool:
		return (not also.is_valid() or also.call()) and (path == "" or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS) and (ld == null or not ld.busy())
	if not _saves(name, opts) and g.save_block() == "":
		g.saver.begin(g.saver.here(), true)     # packed while the sequence plays, written in _mount
	return transition(str(opts.get("seq", def.sequence)), str(opts.get("label", "")), func(): _mount(name, opts), ready, str(opts.get("sub", "")), opts)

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
	var also: Callable = opts.get("ready", Callable())
	var ready := func() -> bool:
		return (not also.is_valid() or also.call()) and (path == "" or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS) and (ld == null or not ld.busy())
	var swap := func():
		_free_mode_node()
		_mount(name, opts)
	return transition(str(opts.get("seq", def.sequence)), str(opts.get("label", "")), swap, ready, str(opts.get("sub", "")), opts)

func _free_mode_node():
	unboard()                     # the room goes with the scene it is in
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
	_rest(true, bool(def.get("far", false)) or opts.has("run"))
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

## A room inside the scene you are in (your ship on a planet pad). mode_node
## stays the scene itself; whatever cares where your feet are asks room().
func board(node: Node):
	inner = node

func unboard():
	inner = null

## The scene you are walking in.
func room() -> Node:
	return inner if inner != null and is_instance_valid(inner) else mode_node

## Leave the current mode: out-sequence, free the scene, back to space.
## opts reach the sequence as tr.opts (e.g. {"exit_label": "DRONE LOST",
## "crashed": true}); the enter opts are merged underneath.
func exit(opts := {}) -> bool:
	if not in_mode() or busy():
		return false
	var def: Dictionary = modes[mode]
	var seq := str(def.exit_sequence) if str(def.exit_sequence) != "" else str(def.sequence)
	seq = str(opts.get("seq", seq))
	var o: Dictionary = mode_opts.duplicate()
	o.merge(opts, true)
	o["exiting"] = true
	return transition(seq, str(o.get("exit_label", "")), _unmount, Callable(), str(o.get("exit_sub", "")), o)

func _unmount():
	unboard()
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
	_rest(false, false)
	_space_visible(true)

## A phone has little graphics memory: on foot it lets go of the pictures only
## space shows. The planet itself goes only for a mode registered with "far":
## most places leave straight for a view of it, and it takes a moment to draw.
func _rest(on: bool, planet: bool):
	if g.get("loader") != null:
		g.loader.moved(on)
	if on and g.vworld:
		g.vworld.rest_rocks()
	if g.bg:
		g.bg.giant_hd.rest(on)
		g.bg.moon_hd.rest(on)
	if g.planet_view:
		g.planet_view.hd.rest(planet)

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
	if seq is Blend:
		dt = minf(dt, 0.04)               # what mounts may take a moment: its picture still fades slowly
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
		if seq is Blend:
			seq.keep(self)
		if trans.mid.is_valid():
			trans.mid.call()
	trans.t = nt
	if float(trans.t) >= float(trans.dur):
		if seq is Blend:
			seq.let_go()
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
			# the jump tunnel's layers keep their last picture: hide them,
			# and let go of the worlds it baked
			for c in get_children():
				if c is TravelPlanets:
					c.queue_free()
				elif c.visible:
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

## No cover at all: what you saw last fades into what comes next. It starts at
## once and waits, unseen, for whatever must be ready. Ask for it with
## {"seq": "blend"} in the options of enter(), switch() or exit().
class Blend extends Seq:
	var vp: SubViewport              # the last picture before the change
	func _init():
		duration = 1.1
	func keep(hub):
		if DisplayServer.get_name() == "headless":
			return
		let_go()
		vp = SubViewport.new()
		vp.disable_3d = true
		var root: Viewport = hub.get_viewport()
		vp.size = root.get_visible_rect().size if RenderScale.phone() else (root as Window).size
		var pic := TextureRect.new()
		pic.texture = root.get_texture()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.size = Vector2(vp.size)
		vp.add_child(pic)
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		hub.add_child(vp)
	func let_go():
		if vp != null:
			vp.queue_free()
			vp = null
	func draw(ci: Control, k: float, tr: Dictionary):
		if tr.done and vp != null:
			ci.draw_texture_rect(vp.get_texture(), Rect2(Vector2.ZERO, ci.size), false, Color(1, 1, 1, 1.0 - smoothstep(0.52, 1.0, k)))

## Hyperspace: the ship flies past ribbons of light, stars and real planets.
## WASD / the stick steers the ship inside the tunnel and the tunnel bends
## towards it, so the jump plays rather than waits. The system changes at the
## midpoint, when the tunnel covers the world; if anything is still loading,
## the tunnel simply carries on.
## Keep it calm (Angus): no flashes, lightning, pulsing light or shaking, and
## nothing bright that rushes past close by.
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
	## The tunnel in true perspective: a camera rides behind the ship toward a
	## steady far light. Clouds, ribbons of light and star streaks slide by, a gate
	## jump flies down a run of its gate's rings, and the lane bends toward
	## where you steer.
	const SPEED := 7.0              # tunnel units a second
	const ZFAR := 16.0              # far end of the tube (the light)
	const NEAR := 0.3               # near clip
	const SHIP_Z := 2.4             # the ship's depth ahead of the camera
	const K := 0.8                  # tube units one steer unit moves the ship
	const LOOK := 0.09              # lane seconds ahead per tube unit (trips)
	const TUBE_R := 1.3             # the tube wall's radius
	const Energy := preload("res://src/art/energy.gd")
	const STARS := 150              # streaks
	const STAR_PACE := 0.45         # their speed, as a share of SPEED
	const RING_PACE := 0.4          # and a gate's rings'
	const RING_GAP := 5.0           # tube units between the rings

	## How far the ship has travelled down the tube (input() adds it up).
	static func dist(tr: Dictionary) -> float:
		return float(tr.get("s", (float(tr.t) + float(tr.hold)) * SPEED))

	## The tube's centre line at depth z, seen from the camera.
	func _axis(tr: Dictionary, z: float, t: float, fly: bool) -> Vector2:
		if fly:
			return lane_at(tr, t + (z - SHIP_Z) * LOOK) * K
		var u := z / ZFAR
		var steer: Vector2 = tr.steer
		var sway := Vector2(sin(t * 0.3) * 0.5, sin(t * 0.22 + 2.0) * 0.3)
		return (sway + steer * K * 1.2) * u * u

	## A tube point (centre-line offset xy, depth z) on screen, origin at
	## the vanishing point.
	static func _pt(cam: Dictionary, xy: Vector2, z: float) -> Vector2:
		return (xy - cam.eye) * float(cam.f) / maxf(z, NEAR)

	## Stars drawn out by the speed: thin, soft lines that keep well clear of
	## the ship and fade in and out at both ends of their way.
	func _stars(ci: Control, tr: Dictionary, c1: Color, c2: Color):
		var fr: Dictionary = tr._fr
		var rng := RandomNumberGenerator.new()
		rng.seed = 911
		var s := dist(tr) * STAR_PACE * (0.4 if g_reduced else 1.0)
		for i in range(STARS):
			var o := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.6, 8.0)
			var pace := rng.randf_range(0.7, 1.2)
			var ln := rng.randf_range(0.8, 2.2)
			var z := fposmod(rng.randf() * ZFAR - s * pace, ZFAR) + NEAR
			var a := _pt(fr.cam, _axis(tr, z, fr.t, fr.fly) + o, z)
			var b := _pt(fr.cam, _axis(tr, z + ln, fr.t, fr.fly) + o, z + ln)
			var al := smoothstep(0.0, 1.0, (ZFAR + NEAR - z) / 5.0) * smoothstep(0.0, 1.0, (z - NEAR) / 1.5)
			var col := Color(1.0, 0.93, 0.82) if i % 5 == 0 else (c1 if i % 3 else c2).lerp(Color.WHITE, 0.55)
			ci.draw_polyline_colors(PackedVector2Array([a, b]), PackedColorArray([Color(col, 0.8 * al * float(fr.strength)), Color(col, 0.0)]), clampf(7.0 / z, 1.2, 4.0), true)

	## Clouds of gas far out round the lane, drifting past.
	func _clouds(ci: Control, tr: Dictionary, c1: Color, c2: Color):
		var fr: Dictionary = tr._fr
		var rng := RandomNumberGenerator.new()
		rng.seed = 407
		var s := dist(tr) * STAR_PACE * 0.5 * (0.4 if g_reduced else 1.0)
		var span := ZFAR * 1.4
		for i in range(26):
			var o := Vector2.from_angle(TAU * (i * 0.382) + rng.randf()) * rng.randf_range(3.5, 8.0)
			var z := fposmod(rng.randf() * span - s, span) + 1.5
			var al := smoothstep(0.0, 1.0, (span + 1.5 - z) / 8.0) * smoothstep(0.0, 1.0, (z - 1.5) / 5.0)
			var col: Color = [c1, c2, c1.lerp(Color(0.1, 0.9, 0.75), 0.6)][i % 3]
			_soft(ci, _pt(fr.cam, _axis(tr, minf(z, ZFAR), fr.t, fr.fly) + o, z), rng.randf_range(2.5, 4.5) * float(fr.cam.f) / z, Color(col, 0.2 * al * float(fr.strength)))

	## Ribbons of light winding down the lane's walls, soft at both edges.
	const RIBBONS := 6
	const RIBBON_N := 72           # steps along one
	const RIBBON_X: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]     # points across it...
	const RIBBON_A: Array[float] = [0.0, 0.38, 1.0, 0.38, 0.0]     # ...and how bright each is
	func _ribbons(ci: Control, tr: Dictionary, c1: Color, c2: Color):
		var fr: Dictionary = tr._fr
		var s := dist(tr) * STAR_PACE * (0.4 if g_reduced else 1.0)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var idx := PackedInt32Array()
		for r in range(RIBBONS):
			var way := 1.0 if r % 2 else -1.0
			var col := c1.lerp(c2, float(r % 3) * 0.5)
			for j in range(RIBBON_N + 1):
				var u := float(j) / RIBBON_N
				var z := 0.75 + (ZFAR - 0.75) * u * u
				# points fixed to the lane, so the ribbon streams past
				var w := (z + s) * 0.3
				var a := TAU * r / RIBBONS + way * 0.5 * sin(w + r) + 0.12 * z * way + float(fr.t) * 0.06
				var R := 1.75 + 0.35 * sin(w * 1.7 + r * 2.0)
				var wide := 0.2 + 0.1 * sin(w * 1.3 + r)
				var al := (0.36 + 0.2 * sin(w * 2.1 + r * 1.3)) * float(fr.strength) * smoothstep(0.0, 1.0, (z - 0.75) / 2.0) * smoothstep(0.0, 1.0, (1.0 - u) / 0.35)
				var c := _axis(tr, z, fr.t, fr.fly)
				var n := RIBBON_X.size()
				for e in range(n):
					pts.append(_pt(fr.cam, c + Vector2.from_angle(a + wide * RIBBON_X[e]) * R, z))
					cols.append(Color(col.lerp(Color.WHITE, 0.25), al * RIBBON_A[e]))
				if j > 0:
					var k := pts.size() - n * 2
					for q in range(k, k + n - 1):
						idx.append_array(PackedInt32Array([q, q + 1, q + n, q + 1, q + n + 1, q + n]))
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)

	## A flown trip's line from far ahead down to the ship.
	func _line(ci: Control, tr: Dictionary):
		var fr: Dictionary = tr._fr
		var last := Vector2.ZERO
		for i in range(33):
			var z := SHIP_Z + 0.5 + float(i) * 0.4
			var p := _pt(fr.cam, lane_at(tr, float(fr.t) + (z - SHIP_Z) * LOOK) * K + Vector2(0, 0.5), z)
			if i > 0:
				ci.draw_line(last, p, Color(0.4, 1.0, 0.65, 0.85 * float(fr.strength) * (1.0 - float(i) / 33.0)), clampf(18.0 / z, 1.2, 6.0), true)
			last = p

	## The tunnel's voxel layer: a gate's rings and frames scaled by their
	## depth, your ship and its engines.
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
		var s := dist(tr) * RING_PACE
		var gate: bool = tr.opts.has("gate")
		var gap := RING_GAP
		var first := int(floor(s / gap))
		var R: float = float(fr.rk) * TUBE_R
		var far: Vector2 = fr.far
		v.add_light(far, 200.0, float(cam.f) * 1.2, Color(tr.opts.get("gate", Color(0.6, 0.85, 1.0))).lerp(Color.WHITE, 0.4), 0.55)
		v.add_light(_pt(cam, Vector2(tr.steer) * K + Vector2(0, 0.7), SHIP_Z), 60.0, float(cam.f) * 0.5, Color(0.5, 0.75, 1.0), 0.35)
		for j in range(int(ZFAR / gap) + 1 if gate else 0):
			var i := first + j
			var z := float(i) * gap - s
			if z < 0.9 or z > ZFAR * 0.8:
				continue
			var c := _pt(cam, _axis(tr, z, t, fly), z)
			var px := R * float(cam.f) / z
			var spin := t * (0.2 if i % 2 else -0.2) + float(i) * 0.7
			var sc := px / RING_PX
			# they form out of the distance
			var melt: Color = v.energy(tr.opts.gate, -0.1, 1.0 - clampf((ZFAR * 0.8 - z) / 4.0, 0.0, 1.0))
			if i % 3 == 0:
				v.put("vx_gate_frame", c, float(i) * 0.39, sc, Color(0, 0, 0, 1), 0.0, -z)
			v.put("vx_gate_ring", c, spin, sc, melt, 0.0, -z + 0.001)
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
				Energy.exhaust(v, ports[i], -PI / 2.0 + bank, 2.0 + 1.2 * push, t * 0.3 + i * 0.1, v.energy(Color(0.4, 0.75, 1.0), 0.1), 0.0, -SHIP_Z - 0.01)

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

	static var g_reduced := false

	## The drive's two colours: a gate's own and a violet cast of it, or the
	## lightspeed drive's blue and violet.
	static func _col(tr: Dictionary) -> Color:
		return tr.opts.get("gate", Color(0.35, 0.75, 1.0))
	static func _col2(tr: Dictionary) -> Color:
		return (tr.opts.gate as Color).lerp(Color(0.75, 0.4, 1.0), 0.55) if tr.opts.has("gate") else Color(0.62, 0.38, 1.0)

	## The veil draws the back (the dark, the far light, clouds, ribbons, stars), then the
	## real planets (galaxy/travel_planets.gd); a voxel layer over them draws
	## your ship and a gate's rings (_ring_vox); an effects layer over that
	## draws a flown trip's line and bracket (_body stage 1).
	func draw(ci: Control, k: float, tr: Dictionary):
		var worlds = ci.get_node_or_null("TunnelPlanets")
		if worlds == null:
			worlds = TravelPlanets.new(ci.hub.g)
			worlds.name = "TunnelPlanets"
			ci.add_child(worlds)
			ci.move_child(worlds, 0)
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
		var fr: Dictionary = tr._fr
		worlds.position = fr.vp
		worlds.rotation = fr.roll
		worlds.step(tr, func(side: Vector2, z: float) -> Array:
			return [_pt(fr.cam, _axis(tr, minf(z, ZFAR), fr.t, fr.fly) + side, z), float(fr.cam.f) / z], fr.strength)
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
		var c1 := _col(tr)
		var c2 := _col2(tr)
		# the tunnel darkens the world on the way in and out
		var dark := clampf(strength * 1.4, 0.0, 1.0)
		if stage == 0:
			ci.draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.05, dark))
		# the lens widens gently as the drive engages; a gate's rings open out
		# as you leave
		var e := smoothstep(0.0, 1.0, float(tr.t) / 1.2)
		var left := float(tr.dur) - float(tr.t)
		var x_out := smoothstep(0.0, 1.0, 1.0 - left / 1.2) if tr.done else 0.0
		var rk := 1.0 + 0.5 * (1.0 - e) + 0.5 * x_out
		var ship_xy := steer * K + Vector2(0, 0.5)
		var cam := {"f": size.y * (1.05 - 0.17 * e + 0.12 * x_out), "eye": steer * K * 0.35}
		var roll := 0.0
		if not reduced:
			var sv: Vector2 = tr.get("steer_v", Vector2.ZERO)
			roll = -(sv.x * 0.22 if fly else steer.x * 0.16)
		var vp := size * 0.5
		ci.draw_set_transform(vp, roll, Vector2.ONE)
		# the far light at the tube's end, behind everything
		var far := _pt(cam, _axis(tr, ZFAR, t, fly), ZFAR)
		tr._fr = {"cam": cam, "t": t, "fly": fly, "rk": rk, "vp": vp, "roll": roll, "strength": strength, "far": far}
		if stage == 0:
			_soft(ci, far, size.y * 0.7, Color(c1.lerp(c2, 0.5), 0.22 * strength))
			_soft(ci, far, size.y * 0.16, Color(c1.lerp(Color.WHITE, 0.5), 0.45 * strength))
			_clouds(ci, tr, c1, c2)
			_ribbons(ci, tr, c1, c2)
			_stars(ci, tr, c1, c2)
			# the drive's glow round the ship
			_soft(ci, _pt(cam, ship_xy, SHIP_Z), size.y * 0.34, Color(c1, 0.3 * strength))
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		if fly and strength > 0.05:
			_line(ci, tr)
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
