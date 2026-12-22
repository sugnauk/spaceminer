extends RefCounted
## The Burro ground rover on a planet site (v0.84). Built by the surface
## scene (src/planets/surface.gd) when your L hull carried it down
## (src/planets/ground_kit.gd deploys()); it waits beside your ramp.
##
## On foot, walk up and press interact to drive. Driving: point the stick
## (or WASD) where you want to go and the rover turns and throttles to
## it, about three times your running speed. It climbs ramps but not
## terrace cliffs, like you. Hit anyone at speed and they go flying.
##   - Stop by an ore node and interact: the mining arm cuts it into the
##     hopper (HOPPER_PACKS backpacks, ARM_RATE times the hand drill).
##   - At your ship's ramp: unload the hopper into the hold, or drive
##     aboard and take off.
##   - Anywhere else: climb out.
## While you drive, shots at you hit the rover. If it is wrecked you bail
## out; the crew winch it aboard when you take off (ground_kit recover()).

const Kit := preload("res://src/planets/ground_kit.gd")
const Blasts := preload("res://src/art/blasts.gd")

const MODEL := "vx_veh_rover"
const MAX_SPEED := 330.0          # wu/s (you run at 112)
const ACCEL := 300.0
const BRAKE := 620.0
const TURN := 3.0                 # rad/s
const R := 13.0                   # body radius for terrain and props
const RAM_SPEED := 150.0          # at this speed you run people down
const BOARD_R := 38.0
const RAMP_R := 80.0
const ARMOUR := 0.8               # share of incoming damage the rover takes
## Where its parts sit, in world units off its middle (art/voxel/pipeline/ground_vehicles.py).
const WHEELS := [-15.75, -1.5, 12.75]
const WHEEL_Y := 12.9
const ARM_AT := Vector2(13.5, 4.8)
const ARM_Z := 10.5
const ARM_LEN := 25.0             # shoulder to cutter, reached out
const SPOKE := 8.1                # ground covered as a wheel turns by one spoke
const DUST_SLOT := 53             # the dust takes the ground's colour through this tint
const DUST_T := 0.75

var sc                            # the surface scene
var g
var p := Vector2.ZERO
var ang := -PI * 0.5
var speed := 0.0
var hp := Kit.ROVER_HP
var driving := false
var wrecked := false
var work := {}                    # the arm on an ore node: {ref, acc}
var hit_t := 0.0
var bump_t := 0.0
var walk := 0.0
var roll := 0.0                   # wheels turned, in world units
var steer := 0.0
var reach := 0.0                  # arm out: 0 folded, 1 at work
var spin := 0.0
var dust: Array = []              # {p, v, t, a}
var drawn_t := -1.0
var drawn_walk := 0.0
var drawn_ang := 0.0

func _init(scene, at: Vector2, facing := -PI * 0.5):
	sc = scene
	g = scene.g
	p = at
	ang = facing

func kit():
	return g.sites.kit

# ------------------------------------------------------------- driving

func board():
	if wrecked:
		return
	driving = true
	sc.work = {}
	sc.player.p = p
	sc.player.roll = 0.0
	g.audio.play("clamp", Vector2.ZERO)
	g.notify(g.controls.fill("Driving the rover: {interact} at an ore node to mine with the arm, anywhere else to climb out"), Color("#7fd3ff"))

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

## One frame of driving (in place of walking while you're at the wheel).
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
		speed = move_toward(speed, 0.0, BRAKE * 0.6 * dt)
	if speed > 0.5:
		var step := Vector2.from_angle(ang) * speed * dt
		var np: Vector2 = sc._move(p, step, R)
		if np.distance_to(p) < step.length() * 0.5:
			# hit a wall, a prop or a cliff edge
			if speed > 120.0 and bump_t <= 0.0:
				bump_t = 0.4
				g.audio.play("clamp", Vector2.ZERO, -6.0)
				for k in range(4):
					sc.sparks.append({"p": p + Vector2.from_angle(ang) * 26.0 + Vector2(sc.rng.randf_range(-6, 6), sc.rng.randf_range(-9, 9)), "t": 0.3, "col": Color(1.0, 0.8, 0.4)})
			speed *= 0.35
		walk += np.distance_to(p)
		p = np
		if speed > 90.0 and sc.rng.randf() < dt * 14.0:
			kick_dust()
	sc.player.p = p
	sc.player.moving = false
	sc.player.face = ang
	ram()
	step_arm(dt)

## A clod thrown up behind a back wheel.
func kick_dust():
	if dust.size() >= 14:
		dust.pop_front()
	var side := 1.0 if sc.rng.randf() < 0.5 else -1.0
	var back := Vector2.from_angle(ang)
	dust.append({"p": p + Vector2(-21.0, WHEEL_Y * side).rotated(ang), "v": -back * sc.rng.randf_range(10.0, 34.0), "t": 0.0, "a": sc.rng.randf() * TAU})

## The colour of the dirt under the wheels: what this ground style is made of.
func dust_col() -> Color:
	var dirt := {"sand": Color("#dcbc88"), "ash": Color("#8a827a"), "snow": Color("#e4eaf0"),
		"regolith": Color("#bab8b4"), "glass": Color("#9a94a8")}
	var c: Color = dirt.get(str(sc.map.get("style", "meadow")), Color("#b08c64"))
	c *= sc.look.get("rock_tint", Color.WHITE) as Color
	return c.lerp(Color(c.v, c.v, c.v), 0.35)       # dust hangs paler than the ground

## Run down whoever is in the way at speed.
func ram():
	if speed < RAM_SPEED:
		return
	var fwd := Vector2.from_angle(ang)
	for e in sc.enemies:
		if e.dead or e.p.distance_to(p) > R + 12.0 or sc.t - float(e.get("ram_t", -9.0)) < 0.8:
			continue
		e.ram_t = sc.t
		sc.hurt_enemy(e, 30.0 + speed * 0.15, p - fwd * 20.0)
		e.p = sc._move(e.p, (e.p - p).normalized() * 22.0 + fwd * 10.0, 7.0)
		speed *= 0.7
		g.audio.play("break", Vector2.ZERO)

# ------------------------------------------------------------- mining arm

func start_arm(o: Dictionary):
	if kit().hopper_room(int(o.res)) <= 0:
		g.notify("Hopper full: unload it at your ship", Color("#ffcf4a"))
		return
	speed = 0.0
	work = {"ref": o, "acc": 0.0}
	g.audio.play("clamp", Vector2.ZERO)

func step_arm(dt: float):
	if work.is_empty():
		return
	var o: Dictionary = work.ref
	if not driving or speed > 8.0 or int(o.n) <= 0 or arm_tip().distance_to(o.p) > Kit.ARM_REACH + 24.0:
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
			g.notify("Hopper full: drive back and unload it at your ship (%s)" % kit().hopper_text(), Color("#ffcf4a"))
			work = {}
		elif int(o.n) <= 0:
			g.notify("Ore node worked out", Color("#a7e2d6"))
			work = {}

## For tests: run the arm on a node for secs of work.
func arm(o: Dictionary, secs: float) -> int:
	var before: int = kit().hopper_units()
	driving = true
	speed = 0.0
	p = o.p + Vector2(0, 30)
	work = {"ref": o, "acc": 0.0}
	var k := 0
	while k < int(secs * 10.0) and not work.is_empty():
		step_arm(0.1)
		k += 1
	return kit().hopper_units() - before

func arm_tip() -> Vector2:
	return p + Vector2.from_angle(ang) * 24.0

# ------------------------------------------------------------- damage

## Shots at you while you drive hit the rover. True when it took the hit.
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
	kit().rv().wrecked = true
	work = {}
	climb_out()
	speed = 0.0
	sc.blasts.append({"p": p, "t": 0.45, "r": 40.0})
	for k in range(10):
		sc.sparks.append({"p": p + Vector2(sc.rng.randf_range(-16, 16), sc.rng.randf_range(-10, 10)), "t": 0.6, "col": Color(1.0, 0.55, 0.2)})
	g.audio.play("explode", Vector2.ZERO)
	g.notify("Rover wrecked! You bailed out. The crew will winch it aboard when you take off (%s CR to patch up)" % g.fmt(kit().repair_fee()), Color("#ff8a4a"))

# ------------------------------------------------------------- prompts

## What interact does while driving: {near, prompt}.
func near_info() -> Array:
	var ip: String = g.controls.prompt("interact")
	if not work.is_empty():
		var o: Dictionary = work.ref
		return [{"kind": "rv_ore", "ref": o, "at": o.p}, "Arm cutting... hopper %d / %d" % [kit().hopper_units(), kit().hopper_cap(int(o.res))]]
	if p.distance_to(sc.ramp_p) < RAMP_R:
		if kit().hopper_units() > 0 and g.sites.hold_room() > 0:
			return [{"kind": "rv_unload", "at": sc.ramp_p}, ip + " Unload the hopper (%s)" % kit().hopper_text()]
		return [{"kind": "rv_ship", "at": sc.ramp_p}, ip + " Drive aboard and take off" + (" (finishes the contract)" if not sc.contract.is_empty() and sc.objective.done else "")]
	for o in sc.ore_nodes:
		if int(o.n) > 0 and arm_tip().distance_to(o.p) < Kit.ARM_REACH:
			if kit().hopper_room(int(o.res)) <= 0:
				return [{"kind": "rv_out", "at": p}, "Hopper full: unload it at your ship  ·  %s Climb out" % ip]
			return [{"kind": "rv_ore", "ref": o, "at": o.p}, ip + " Mine %s with the arm" % str(g.db.res(int(o.res)).name)]
	return [{"kind": "rv_out", "at": p}, ip + " Climb out"]

func interact(n: Dictionary):
	match str(n.kind):
		"rv_ore":
			if work.is_empty():
				start_arm(n.ref)
			else:
				work = {}
		"rv_unload":
			var k: int = kit().unload()
			g.notify("Unloaded %d units into the hold" % k, Color("#8fe07a"))
			g.audio.play("collect", Vector2.ZERO)
		"rv_ship":
			climb_out()
			sc.player.p = sc.ramp_p
			sc.use_ship()
		"rv_out":
			climb_out()

# ------------------------------------------------------------- draw

## Move the parts on to this frame. Looks only.
func _animate():
	var now := float(sc.t)
	var dt := clampf(now - drawn_t, 0.0, 0.1) if drawn_t >= 0.0 else 0.0
	drawn_t = now
	# at speed the spokes would seem to run backwards: never turn more than a
	# third of a spoke between two frames
	roll = fposmod(roll + minf(walk - drawn_walk, SPOKE * 0.33), SPOKE * 5.0)
	drawn_walk = walk
	var turn := clampf(wrapf(ang - drawn_ang, -PI, PI) / maxf(dt, 0.004) / TURN, -1.0, 1.0) if dt > 0.0 else 0.0
	drawn_ang = ang
	steer = move_toward(steer, turn if speed > 4.0 or absf(turn) > 0.05 else 0.0, dt * 5.0)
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
		v.put("vx_veh_rover_dust_%d" % clampi(int(k * 5.0), 0, 4), d.p, float(d.a) + k, 0.6 + 0.5 * k, Color(DUST_SLOT / 255.0, 0, 0, 1), sc.ground_lift(d.p) + 6.0 * k, d.p.y)
	if not sc.visible_at(p, 50.0):
		return
	var lift: float = sc.ground_lift(p)
	if wrecked:
		_draw_wreck(v, lift)
		return
	var fwd := Vector2.from_angle(ang)
	# each wheel rides the ground on its own; the body follows, softer
	var go := clampf(speed / 160.0, 0.0, 1.0)
	var bounce := (1.1 + sin(walk * 0.085) + 0.5 * sin(walk * 0.21)) * go * 0.7
	var hl := 0.25 if (sc.near is Dictionary and str(sc.near.get("kind", "")) == "sf_rover") else 0.0
	if hit_t > 0.0:
		hl = maxf(hl, hit_t * 0.5)
	var tint := Color(0, 0, hl, 1)
	var order := p.y + 10.0
	var full: int = kit().hopper_units()
	var load_n := 0
	if full > 0:
		load_n = clampi(ceili(3.0 * full / maxf(1.0, kit().hopper_cap(0))), 1, 3)
	v.put(MODEL + "_body" + ("_%d" % load_n if load_n > 0 else ""), p, ang, 1.0, tint, lift + bounce, order)
	var f := int(roll / SPOKE * 6.0) % 6
	for i in range(WHEELS.size()):
		for side in [-1.0, 1.0]:
			var at := Vector2(WHEELS[i], WHEEL_Y * side).rotated(ang)
			var hop := maxf(0.0, sin(walk * 0.12 + i * 1.9 + side)) * 1.6 * go
			var a: float = ang + steer * [-0.28, 0.0, 0.42][i]
			# port wheels face out to -y on screen; starboard ones are turned about
			v.put(MODEL + "_wheel_%d" % (f if side < 0.0 else (6 - f) % 6), p + at, a + (PI if side > 0.0 else 0.0), 1.0, tint, lift + hop, order + at.y * 0.3)
	_draw_arm(v, fwd, lift + bounce, order, tint)
	if driving:
		# you, in the seat between the screen and the roll bar
		g.personal.draw(v, p - fwd * 2.5, ang, lift + bounce + 7.0, order + 4.6, "ride")
	# headlamps: they carry through a storm
	v.add_light(p + fwd * 46.0, lift + 10.0, 110.0 if driving else 60.0, Color(1.0, 0.92, 0.75), 0.7 if driving else 0.3)
	if hp < Kit.ROVER_HP * 0.35:
		Blasts.flame(v, p - fwd * 14.0, float(sc.t), 0.3, 0.4, lift + bounce + 15.0, order + 5.0)

func _draw_arm(v, fwd: Vector2, z: float, order: float, tint: Color):
	var at := p + ARM_AT.rotated(ang)
	var a := ang
	if not work.is_empty():
		a = ang + clampf(wrapf((work.ref.p - at).angle() - ang, -PI, PI), -1.3, 1.3) * reach
	var k := int(reach * 3.0)
	if reach >= 1.0:
		k = 3 + int(spin * 4.0) % 4
	v.put(MODEL + "_arm_%d" % k, at, a, 1.0, tint, z + ARM_Z, order + 4.5)
	if work.is_empty() or reach < 1.0:
		return
	# sparks and hot chips jump off the rock where the beam bites
	var o: Vector2 = work.ref.p
	var ol: float = sc.ground_lift(o)
	for i in range(5):
		var n := float(sc.t) * 1.9 + i * 0.2
		var c := fposmod(n, 1.0)
		var way := Vector2.from_angle(a + PI + sin(i * 2.4 + floorf(n) * 1.7) * 1.4)
		v.put("vx_fx_spark", o + way * c * 26.0, n * 9.0, 0.5 * (1.0 - c) + 0.15, Color(0, 0, 0, 1), ol + 6.0 + 12.0 * sin(c * PI), o.y + 8.0)
	v.add_light(o, ol + 12.0, 60.0, Color(1.0, 0.45, 0.3), 0.8 + 0.3 * sin(sc.t * 20.0))

func _draw_wreck(v, lift: float):
	v.put(MODEL + "_wreck", p, ang, 1.0, Color(0, 0, 0, 1), lift, p.y + 10.0)
	var t := float(sc.t)
	for e in [[Vector2(-15.0, 0.0), 0.62, 9.0], [Vector2(8.0, 4.0), 0.42, 9.0], [Vector2(-1.0, -7.0), 0.3, 6.0]]:
		Blasts.flame(v, p + (e[0] as Vector2).rotated(ang), t + float(e[1]) * 3.0, float(e[1]), float(e[1]) * 9.0, lift + float(e[2]), p.y + 11.0)
	v.add_light(p, lift + 14.0, 60.0, Color(1.0, 0.45, 0.15), 0.8 + 0.25 * sin(t * 9.0))

## The arm's cutting beam, from its head to the rock.
func draw_fx(node: Node2D, vt: float):
	if work.is_empty() or reach < 1.0:
		return
	var o: Vector2 = work.ref.p
	var at := p + ARM_AT.rotated(ang)
	var way := (o - at).normalized()
	var a: Vector2 = at + way * ARM_LEN - Vector2(0, (sc.ground_lift(p) + ARM_Z + 3.0) * vt)
	var b: Vector2 = o - Vector2(0, (sc.ground_lift(o) + 6.0) * vt)
	if at.distance_to(o) < ARM_LEN:
		return                    # the cutter itself is in the rock
	var w := 2.0 + sin(sc.t * 30.0)
	node.draw_line(a, b, Color(1.0, 0.4, 0.25, 0.85), w)
	node.draw_line(a, b, Color(1.0, 0.9, 0.7, 0.9), 1.0)

func hud_line() -> Array:
	var txt := "ROVER  %d%%" % int(round(100.0 * maxf(0.0, hp) / Kit.ROVER_HP))
	if wrecked:
		txt = "ROVER WRECKED: winched aboard at take-off"
	elif kit().hopper_units() > 0:
		txt += "  ·  hopper %s" % kit().hopper_text()
	else:
		txt += "  ·  hopper empty"
	return [txt, Color("#ff8a4a") if wrecked or hp < Kit.ROVER_HP * 0.35 else Color("#e0a05a")]
