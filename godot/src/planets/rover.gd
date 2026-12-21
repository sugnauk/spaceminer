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
					sc.sparks.append({"p": p + Vector2.from_angle(ang) * R + Vector2(sc.rng.randf_range(-6, 6), sc.rng.randf_range(-6, 6)), "t": 0.3, "col": Color(1.0, 0.8, 0.4)})
			speed *= 0.35
		walk += np.distance_to(p)
		p = np
		if speed > 90.0 and sc.rng.randf() < dt * 14.0:
			var back: Vector2 = p - Vector2.from_angle(ang) * 18.0 + Vector2(sc.rng.randf_range(-8, 8), sc.rng.randf_range(-6, 6))
			sc.sparks.append({"p": back, "t": 0.5, "col": dust_col()})
	sc.player.p = p
	sc.player.moving = false
	sc.player.face = ang
	ram()
	step_arm(dt)

func dust_col() -> Color:
	var hz: Color = sc.look.get("haze", Color(0.7, 0.65, 0.55))
	return Color(hz.r * 0.9, hz.g * 0.85, hz.b * 0.75)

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

func draw(v):
	if not sc.visible_at(p, 50.0):
		return
	var lift: float = sc.ground_lift(p)
	var bounce := 0.0
	if speed > 30.0:
		bounce = absf(sin(walk * 0.09)) * 0.8
	var hl := 0.25 if (sc.near is Dictionary and str(sc.near.get("kind", "")) == "sf_rover") else 0.0
	if hit_t > 0.0:
		hl = maxf(hl, hit_t * 0.5)
	var tint := Color(0, 0, hl, 1)
	if wrecked:
		tint = Color(0, 0, 0, 1)
	v.put(MODEL, p, ang, 1.0, tint, lift + bounce, p.y + 10.0)
	if driving:
		# you, in the seat under the roll cage
		g.personal.draw(v, p - Vector2.from_angle(ang) * 2.5, ang, lift + bounce + 7.0, p.y + 10.1, "ride")
	if not wrecked:
		# headlamps: they carry through a storm
		v.add_light(p + Vector2.from_angle(ang) * 46.0, lift + 10.0, 110.0 if driving else 60.0, Color(1.0, 0.92, 0.75), 0.7 if driving else 0.3)
		if not work.is_empty():
			v.add_light(work.ref.p, lift + 12.0, 60.0, Color(1.0, 0.45, 0.3), 0.8 + 0.3 * sin(sc.t * 20.0))
	else:
		v.add_light(p, lift + 12.0, 50.0, Color(1.0, 0.4, 0.15), 0.4 + 0.2 * sin(sc.t * 9.0))

## The arm's cutting beam over the voxels.
func draw_fx(node: Node2D, vt: float):
	if work.is_empty():
		return
	var o: Dictionary = work.ref
	var a: Vector2 = arm_tip() - Vector2(0, (sc.ground_lift(p) + 15.0) * vt)
	var b: Vector2 = o.p - Vector2(0, (sc.ground_lift(o.p) + 6.0) * vt)
	var w := 2.0 + sin(sc.t * 30.0)
	node.draw_line(a, b, Color(1.0, 0.4, 0.25, 0.85), w)
	node.draw_line(a, b, Color(1.0, 0.9, 0.7, 0.9), 1.0)
	node.draw_circle(b, 5.0 + sin(sc.t * 25.0) * 1.5, Color(1.0, 0.6, 0.3, 0.7))

func hud_line() -> Array:
	var txt := "ROVER  %d%%" % int(round(100.0 * maxf(0.0, hp) / Kit.ROVER_HP))
	if wrecked:
		txt = "ROVER WRECKED: winched aboard at take-off"
	elif kit().hopper_units() > 0:
		txt += "  ·  hopper %s" % kit().hopper_text()
	else:
		txt += "  ·  hopper empty"
	return [txt, Color("#ff8a4a") if wrecked or hp < Kit.ROVER_HP * 0.35 else Color("#e0a05a")]
