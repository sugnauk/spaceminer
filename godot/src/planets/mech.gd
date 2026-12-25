extends RefCounted
## The Burro mech on a planet site: the open work frame that some mining,
## salvage and cargo ships carry (src/planets/ground_kit.gd BAYS). Built by the
## surface scene (src/planets/surface.gd) when your ship brought it down
## (ground_kit.gd deploys()); it waits beside your ramp.
##
## On foot, walk up and press interact to strap in. You stand in it in your own
## suit. Point the stick (or WASD) where you want to go: it walks half as fast
## again as you run, up ramps but not terrace cliffs, like you. It is a work
## machine: it has no attack of its own.
##   - Stop by an ore node and interact: the drill arm cuts it into the bin
##     (HOPPER_PACKS backpacks, ARM_RATE times the hand drill).
##   - Stop by a wreck and interact: the clamp pulls parts free for your
##     salvage rack, CLAMP_RATE times as fast as you cut them by hand.
##   - On some contracts there is heavy work for it (field_jobs.gd heavy()):
##     rubble to dig out, wreckage to shove aside or lift. It only ever works.
##   - At your ship's ramp: unload the bin into the hold, or walk aboard and
##     take off.
##   - Anywhere else: climb out.
## While you are in it, shots at you hit the mech. If it is wrecked you bail
## out; the crew winch it aboard when you take off (ground_kit recover()).
##
## Its models: art/voxel/pipeline/mech.py.

const Kit := preload("res://src/planets/ground_kit.gd")
const Blasts := preload("res://src/art/blasts.gd")

const MODEL := "vx_veh_mech"
const MAX_SPEED := 170.0          # wu/s (you run at 112)
const ACCEL := 420.0
const BRAKE := 760.0
const TURN := 4.2                 # rad/s
const R := 13.0                   # body radius for terrain and props
const BOARD_R := 38.0
const RAMP_R := 80.0
const ARMOUR := 0.8               # share of incoming damage the mech takes
const CLAMP_REACH := 58.0         # from the clamp to a part on a wreck
## Where its parts turn, in world units off its middle (pipeline/mech.py SHOULDER).
const SHOULDER := Vector2(-7.2, 18.3)
const DRILL_LEN := 42.0           # shoulder to drill tip, reached out
const DRILL_Z := 18.0             # height of the drill at work
const BITE := 37.0                # it steps up this close to what it works on
const DECK_Z := 20.4              # what you stand on, inside
const STRIDE := 52.0              # ground covered in one walk cycle (both legs)
const DUST_SLOT := 53             # the dust takes the ground's colour through this tint
const DUST_T := 0.75

var sc                            # the surface scene
var g
var p := Vector2.ZERO
var ang := -PI * 0.5
var speed := 0.0
var hp := Kit.MECH_HP
var driving := false
var wrecked := false
var lent := false                 # the client's, not yours: left here for a job
var work := {}                    # an arm at work: {kind: "ore", "salvage" or "job", ref, acc}
var hit_t := 0.0
var bump_t := 0.0
var walk := 0.0
var reach := 0.0                  # working arm out: 0 at rest, 1 at work
var busy := ""                    # which arm that is: "ore" the drill, "salvage" the clamp
var spin := 0.0
var foot := 0                     # footfalls so far
var dust: Array = []              # {p, v, t, a}
var drawn_t := -1.0
var drawn_walk := 0.0

func _init(scene, at: Vector2, facing := -PI * 0.5):
	sc = scene
	g = scene.g
	p = at
	ang = facing

func kit():
	return g.sites.kit

# ------------------------------------------------------------- walking

func board():
	if wrecked:
		return
	driving = true
	sc.work = {}
	sc.player.p = p
	sc.player.roll = 0.0
	g.audio.play("clamp", Vector2.ZERO)
	g.notify(g.controls.fill("In the mech: {interact} at ore to drill, at a wreck to pull parts free, anywhere else to climb out"), Color("#7fd3ff"))

func board_text() -> String:
	return "Climb into the mech"

func climb_out():
	if not driving:
		return
	driving = false
	speed = 0.0
	work = {}
	var side := Vector2.from_angle(ang + PI * 0.5)
	var spot: Vector2 = p + side * 24.0
	if sc.blocked(spot, 7.0):
		spot = p - side * 24.0
	sc.player.p = sc._free_spot(spot)
	sc.player.moving = false

## One frame of walking in it (in place of walking on foot).
func drive(dt: float):
	hit_t = maxf(0.0, hit_t - dt * 3.0)
	bump_t = maxf(0.0, bump_t - dt)
	var dir: Vector2 = g.controls.move_vector() if sc.bot == null else sc.bot.move_dir
	if dir.length() > 0.15 and work.is_empty():
		var diff := wrapf(dir.angle() - ang, -PI, PI)
		ang = wrapf(ang + clampf(diff, -TURN * dt, TURN * dt), -PI, PI)
		var want: float = MAX_SPEED * minf(1.0, dir.length()) * maxf(0.0, cos(diff))
		speed = move_toward(speed, want, (ACCEL if want > speed else BRAKE) * dt)
	else:
		speed = move_toward(speed, 0.0, BRAKE * dt)
	if speed > 0.5:
		var step := Vector2.from_angle(ang) * speed * dt
		var np: Vector2 = sc._move(p, step, R)
		if np.distance_to(p) < step.length() * 0.5:
			# up against a wall, a prop or a cliff edge
			if speed > 90.0 and bump_t <= 0.0:
				bump_t = 0.4
				g.audio.play("clamp", Vector2.ZERO, -6.0)
			speed *= 0.35
		walk += np.distance_to(p)
		p = np
		var f := int(walk / STRIDE * 2.0)
		if f != foot:
			foot = f
			footfall(1.0 if f % 2 == 0 else -1.0)
	sc.player.p = p
	sc.player.moving = false
	sc.player.face = ang
	_part()
	step_work(dt)

## A boot comes down: a thud and a puff of dirt.
func footfall(side: float):
	g.audio.play("clamp", Vector2.ZERO, -22.0)
	for i in range(2):
		if dust.size() >= 14:
			dust.pop_front()
		dust.append({"p": p + Vector2(8.0, 12.0 * side).rotated(ang), "v": Vector2.from_angle(sc.rng.randf() * TAU) * sc.rng.randf_range(8.0, 20.0), "t": 0.0, "a": sc.rng.randf() * TAU})

## The colour of the dirt under its boots: what this ground style is made of.
func dust_col() -> Color:
	var dirt := {"sand": Color("#dcbc88"), "ash": Color("#8a827a"), "snow": Color("#e4eaf0"),
		"regolith": Color("#bab8b4"), "glass": Color("#9a94a8")}
	var c: Color = dirt.get(str(sc.map.get("style", "meadow")), Color("#b08c64"))
	c *= sc.look.get("rock_tint", Color.WHITE) as Color
	return c.lerp(Color(c.v, c.v, c.v), 0.35)       # dust hangs paler than the ground

## People in the way are nudged aside, unhurt: it is no weapon.
func _part():
	for e in sc.enemies:
		if not e.dead and e.p.distance_to(p) < R + 7.0:
			e.p = sc._move(e.p, (e.p - p).normalized() * 3.0, 7.0)

# ------------------------------------------------------------- the arms

func start_arm(o: Dictionary):
	if kit().hopper_room(int(o.res)) <= 0:
		g.notify("Ore bin full: unload it at your ship", Color("#ffcf4a"))
		return
	_start("ore", o)

func start_clamp(part: Dictionary):
	if not bool(part.done):
		_start("salvage", part)

## Heavy work a job has for it (street_jobs.gd mech_work()).
func start_job(w: Dictionary):
	if not bool(w.done):
		_start("ore" if str(w.arm) == "drill" else "salvage", w)
		work.kind = "job"

func _start(kind: String, ref: Dictionary):
	speed = 0.0
	work = {"kind": kind, "ref": ref, "acc": 0.0}
	if busy != kind:
		reach = 0.0
	busy = kind
	g.audio.play("clamp", Vector2.ZERO)

func step_work(dt: float):
	if work.is_empty():
		return
	if not driving or speed > 8.0:
		work = {}
		return
	_step_up(dt)
	if str(work.kind) == "job":
		var w: Dictionary = work.ref
		if bool(w.done) or p.distance_to(w.p) > float(w.r) + 40.0:
			work = {}
			return
		sc.street.work_on(w, dt / float(w.need) if reach >= 1.0 or sc.bot != null else 0.0)
		if bool(w.done):
			work = {}
			sc.shake = maxf(sc.shake, 0.35)
	elif str(work.kind) == "ore":
		_drill(dt)
	else:
		_pull(dt)

## Square up to the job, the working arm's side towards it, and walk in until
## the tool bites (or something is in the way).
func _step_up(dt: float):
	var to: Vector2 = work.ref.p - p
	var side := 1.0 if busy == "ore" else -1.0
	var lean := asin(clampf(SHOULDER.y * 0.7 * side / maxf(to.length(), 1.0), -0.6, 0.6))
	var diff := wrapf(to.angle() - lean - ang, -PI, PI)
	ang = wrapf(ang + clampf(diff, -TURN * 0.5 * dt, TURN * 0.5 * dt), -PI, PI)
	if to.length() > BITE:
		var np: Vector2 = sc._move(p, to.normalized() * minf(60.0 * dt, to.length() - BITE), R)
		walk += np.distance_to(p)
		p = np
		sc.player.p = p
	sc.player.face = ang

func _drill(dt: float):
	var o: Dictionary = work.ref
	if int(o.n) <= 0 or arm_tip().distance_to(o.p) > Kit.ARM_REACH + 24.0:
		work = {}
		return
	var res := int(o.res)
	work.acc = float(work.acc) + g.sites.drill_rate(res) * Kit.ARM_RATE * dt
	if float(work.acc) >= 1.0:
		var n := mini(int(work.acc), int(o.n))
		work.acc = float(work.acc) - n
		var got: int = kit().hopper_add(res, n)
		o.n = int(o.n) - got
		if got > 0 and sc.rng.randf() < 0.5:
			sc.sparks.append({"p": o.p + Vector2(sc.rng.randf_range(-8, 8), 0), "t": 0.3, "col": Color(g.db.res(res).color)})
		if kit().hopper_room(res) <= 0:
			g.notify("Ore bin full: walk back and unload it at your ship (%s)" % kit().hopper_text(), Color("#ffcf4a"))
			work = {}
		elif int(o.n) <= 0:
			g.notify("Ore node worked out", Color("#a7e2d6"))
			work = {}

## The clamp on a wreck: the same cut you make on foot (surface.gd
## finish_cut(): parts to your salvage rack, the black box to the stations).
func _pull(dt: float):
	var q: Dictionary = work.ref
	if bool(q.done) or arm_tip().distance_to(q.p) > CLAMP_REACH + 24.0:
		work = {}
		return
	q.t = float(q.t) + dt * Kit.CLAMP_RATE
	if float(q.t) >= sc.cut_time():
		sc.finish_cut(q)
		work = {}

## For tests: run the drill on a node for secs of work.
func arm(o: Dictionary, secs: float) -> int:
	var before: int = kit().hopper_units()
	driving = true
	p = o.p + Vector2(0, 30)
	_start("ore", o)
	var k := 0
	while k < int(secs * 10.0) and not work.is_empty():
		step_work(0.1)
		k += 1
	return kit().hopper_units() - before

func arm_tip() -> Vector2:
	return p + Vector2.from_angle(ang) * 24.0

# ------------------------------------------------------------- damage

## Shots at you while you drive hit the mech. True when it took the hit.
func absorb(dmg: float) -> bool:
	if not driving or wrecked:
		return false
	hp -= dmg * ARMOUR
	hit_t = 1.0
	if hp <= 0.0:
		wreck()
	return true

func wreck():
	hp = 0.0
	wrecked = true
	if not lent:
		kit().rv().wrecked = true
	work = {}
	climb_out()
	speed = 0.0
	sc.blasts.append({"p": p, "t": 0.45, "r": 40.0})
	for k in range(10):
		sc.sparks.append({"p": p + Vector2(sc.rng.randf_range(-16, 16), sc.rng.randf_range(-10, 10)), "t": 0.6, "col": Color(1.0, 0.55, 0.2)})
	g.audio.play("explode", Vector2.ZERO)
	if lent:
		g.notify("Mech wrecked! You bailed out. It was the client's: the rest is up to your hands", Color("#ff8a4a"))
		return
	g.notify("Mech wrecked! You bailed out. The crew will winch it aboard when you take off (%s CR to patch up)" % g.fmt(kit().repair_fee()), Color("#ff8a4a"))

# ------------------------------------------------------------- prompts

## What interact does while driving: {near, prompt}.
func near_info() -> Array:
	var ip: String = g.controls.prompt("interact")
	if not work.is_empty():
		var o: Dictionary = work.ref
		if str(work.kind) == "job":
			return [{"kind": "mech_job", "ref": o, "at": o.p}, "%s  %d%%" % [str(o.text), int(100.0 * float(o.k))]]
		if str(work.kind) == "salvage":
			return [{"kind": "mech_part", "ref": o, "at": o.p}, "Pulling free... %d%%" % int(100.0 * float(o.t) / sc.cut_time())]
		return [{"kind": "mech_ore", "ref": o, "at": o.p}, "Drilling... bin %d / %d" % [kit().hopper_units(), kit().hopper_cap(int(o.res))]]
	if p.distance_to(sc.ramp_p) < RAMP_R:
		if kit().hopper_units() > 0 and g.sites.hold_room() > 0:
			return [{"kind": "mech_unload", "at": sc.ramp_p}, ip + " Unload the ore bin (%s)" % kit().hopper_text()]
		return [{"kind": "mech_ship", "at": sc.ramp_p}, ip + " Walk aboard and take off" + (" (finishes the contract)" if not sc.contract.is_empty() and sc.objective.done else "")]
	for w in (sc.street.mech_work() if sc.street != null else []):
		if p.distance_to(w.p) < float(w.r) + 14.0:
			return [{"kind": "mech_job", "ref": w, "at": w.p}, "%s %s" % [ip, str(w.text)]]
	for q in sc.salvage_pts:
		if not bool(q.done) and arm_tip().distance_to(q.p) < CLAMP_REACH:
			return [{"kind": "mech_part", "ref": q, "at": q.p}, ip + " Pull free: %s" % str(q.label)]
	for o in sc.ore_nodes:
		if int(o.n) > 0 and arm_tip().distance_to(o.p) < Kit.ARM_REACH:
			if kit().hopper_room(int(o.res)) <= 0:
				return [{"kind": "mech_out", "at": p}, "Ore bin full: unload it at your ship  ·  %s Climb out" % ip]
			return [{"kind": "mech_ore", "ref": o, "at": o.p}, ip + " Drill %s" % str(g.db.res(int(o.res)).name)]
	return [{"kind": "mech_out", "at": p}, ip + " Climb out"]

func interact(n: Dictionary):
	match str(n.kind):
		"mech_ore":
			if work.is_empty():
				start_arm(n.ref)
			else:
				work = {}
		"mech_part":
			if work.is_empty():
				start_clamp(n.ref)
			else:
				work = {}
		"mech_job":
			if work.is_empty():
				start_job(n.ref)
			else:
				work = {}
		"mech_unload":
			var k: int = kit().unload()
			g.notify("Unloaded %d units into the hold" % k, Color("#8fe07a"))
			g.audio.play("collect", Vector2.ZERO)
		"mech_ship":
			climb_out()
			sc.player.p = sc.ramp_p
			sc.use_ship()
		"mech_out":
			climb_out()

# ------------------------------------------------------------- draw

## Move the parts on to this frame. Looks only.
func _animate():
	var now := float(sc.t)
	var dt := clampf(now - drawn_t, 0.0, 0.1) if drawn_t >= 0.0 else 0.0
	drawn_t = now
	reach = move_toward(reach, 1.0 if not work.is_empty() else 0.0, dt * 2.4)
	spin += dt * (3.0 if reach >= 1.0 else 0.0)
	for d in dust:
		d.t = float(d.t) + dt
		d.p = (d.p as Vector2) + (d.v as Vector2) * dt
	dust = dust.filter(func(d): return float(d.t) < DUST_T)

func draw(v):
	_animate()
	if not dust.is_empty():
		var dc := dust_col()
		v.set_tint(DUST_SLOT, dc, dc.darkened(0.22))
	for d in dust:
		var k := float(d.t) / DUST_T
		v.put(MODEL + "_dust_%d" % clampi(int(k * 5.0), 0, 4), d.p, float(d.a) + k, 0.36 + 0.34 * k, Color(DUST_SLOT / 255.0, 0, 0, 1), sc.ground_lift(d.p) + 4.0 * k, d.p.y)
	if not sc.visible_at(p, 80.0):
		return
	var lift: float = sc.ground_lift(p)
	if wrecked:
		_draw_wreck(v, lift)
		return
	var moving := speed > 4.0 or absf(walk - drawn_walk) > 0.05
	drawn_walk = walk
	var ph := walk / STRIDE                          # walk cycles so far
	var bob := (0.5 - 0.5 * cos(ph * TAU * 2.0)) * 1.2 if moving else 0.0
	var sway := sin(ph * TAU) * 0.1 if moving else 0.0
	var hl := 0.25 if (sc.near is Dictionary and str(sc.near.get("kind", "")) == "sf_mech") else 0.0
	if hit_t > 0.0:
		hl = maxf(hl, hit_t * 0.5)
	var tint := Color(0, 0, hl, 1)
	# the parts stack by how near the camera each one stands, legs first
	var order := p.y + 6.0
	var body := lift + bob
	v.put(MODEL + ("_legs_%d" % posmod(int(ph * 8.0), 8) if moving else "_legs"), p, ang, 1.0, tint, lift, order - 5.0)
	var full: int = kit().hopper_units()
	var load_n := 0
	if full > 0:
		load_n = clampi(ceili(3.0 * full / maxf(1.0, kit().hopper_cap(0))), 1, 3)
	v.put(MODEL + "_back" + ("_%d" % load_n if load_n > 0 else ""), p, ang, 1.0, tint, body, order + _near(-18.0, 0.0))
	for s in [["_cage_p", -1.0], ["_cage_s", 1.0]]:
		v.put(MODEL + str(s[0]), p, ang, 1.0, tint, body, order + _near(8.0, 9.0 * float(s[1])))
	v.put(MODEL + "_top", p, ang, 1.0, tint, body, order + maxf(0.3, _near(3.0, 0.0) + 0.05))
	_draw_arm(v, "_clamp", "salvage", -1.0, sway, body, order, tint)
	_draw_arm(v, "_drill", "ore", 1.0, -sway, body, order, tint)
	if driving:
		# you, on the deck plate with your hands on the controls
		g.personal.draw(v, p + Vector2.from_angle(ang) * -1.8, ang, body + DECK_Z, order, "ride")
	var fwd := Vector2.from_angle(ang)
	# the lamps over the cage carry through a storm
	v.add_light(p + fwd * 46.0, lift + 14.0, 110.0 if driving else 60.0, Color(1.0, 0.92, 0.75), 0.7 if driving else 0.3)
	if hp < Kit.MECH_HP * 0.35:
		Blasts.flame(v, p - fwd * 14.0, float(sc.t), 0.3, 0.4, body + 44.0, order + 5.0)

## Draw order of a part that sits x ahead and y to starboard of the middle.
func _near(x: float, y: float) -> float:
	return Vector2(x, y).rotated(ang).y * 0.2

## Where a shoulder is on the ground plan: side 1 the drill, -1 the clamp.
func shoulder(side: float) -> Vector2:
	return p + Vector2(SHOULDER.x, SHOULDER.y * side).rotated(ang)

## Which way the arm on that side points: at its work, or straight ahead.
func arm_ang(side: float) -> float:
	if work.is_empty():
		return ang
	return ang + clampf(wrapf((work.ref.p - shoulder(side)).angle() - ang, -PI, PI), -0.7, 0.7) * reach

func _draw_arm(v, part: String, job: String, side: float, sway: float, z: float, order: float, tint: Color):
	var k := 0
	var a := ang + sway
	if busy == job and reach > 0.0:
		k = int(reach * 3.0) if reach < 1.0 else 3 + int(spin * 4.0) % 4
		a = arm_ang(side)
	v.put(MODEL + "%s_%d" % [part, k], shoulder(side), a, 1.0, tint, z, order + _near(5.0, 20.0 * side))
	if work.is_empty() or busy != job or reach < 1.0:
		return
	# hot chips jump where it bites
	var o: Vector2 = work.ref.p
	var ol: float = sc.ground_lift(o)
	for i in range(5):
		var n := float(sc.t) * 1.9 + i * 0.2
		var c := fposmod(n, 1.0)
		var way := Vector2.from_angle(a + PI + sin(i * 2.4 + floorf(n) * 1.7) * 1.4)
		v.put("vx_fx_spark", o + way * c * 26.0, n * 9.0, 0.5 * (1.0 - c) + 0.15, Color(0, 0, 0, 1), ol + 6.0 + 12.0 * sin(c * PI), o.y + 8.0)
	v.add_light(o, ol + 12.0, 60.0, Color(1.0, 0.45, 0.3), 0.8 + 0.3 * sin(sc.t * 20.0))

func _draw_wreck(v, lift: float):
	v.put(MODEL + "_wreck", p, ang, 1.0, Color(0, 0, 0, 1), lift, p.y + 6.0)
	var t := float(sc.t)
	for e in [[Vector2(-15.0, 0.0), 0.62, 34.0], [Vector2(-4.0, 18.0), 0.42, 32.0], [Vector2(4.0, -9.0), 0.3, 14.0]]:
		Blasts.flame(v, p + (e[0] as Vector2).rotated(ang), t + float(e[1]) * 3.0, float(e[1]), float(e[1]) * 9.0, lift + float(e[2]), p.y + 7.0)
	v.add_light(p, lift + 30.0, 60.0, Color(1.0, 0.45, 0.15), 0.8 + 0.25 * sin(t * 9.0))

## The cutting beam from the working arm to what it is on, when that is out
## of the tool's own reach.
func draw_fx(node: Node2D, vt: float):
	if work.is_empty() or reach < 1.0:
		return
	var side := 1.0 if busy == "ore" else -1.0
	var o: Vector2 = work.ref.p
	var at := shoulder(side)
	if at.distance_to(o) < DRILL_LEN + 16.0:
		return
	var a: Vector2 = at + Vector2.from_angle(arm_ang(side)) * DRILL_LEN - Vector2(0, (sc.ground_lift(p) + DRILL_Z) * vt)
	var b: Vector2 = o - Vector2(0, (sc.ground_lift(o) + 6.0) * vt)
	var w := 2.0 + sin(sc.t * 30.0)
	node.draw_line(a, b, Color(1.0, 0.4, 0.25, 0.85), w)
	node.draw_line(a, b, Color(1.0, 0.9, 0.7, 0.9), 1.0)

func hud_line() -> Array:
	var txt := "MECH  %d%%" % int(round(100.0 * maxf(0.0, hp) / Kit.MECH_HP))
	if wrecked:
		txt = "MECH WRECKED: winched aboard at take-off"
	elif kit().hopper_units() > 0:
		txt += "  ·  ore bin %s" % kit().hopper_text()
	else:
		txt += "  ·  ore bin empty"
	return [txt, Color("#ff8a4a") if wrecked or hp < Kit.MECH_HP * 0.35 else Color("#e0a05a")]
