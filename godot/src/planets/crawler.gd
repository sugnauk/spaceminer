extends "res://src/planets/mech.gd"
## A closed ice crawler you can drive over open ground: faster than the mech
## it stands in for (surface.gd asks scene.mech about everything), no arms, no
## bin. It slides a little on ice. A job that leaves one about returns it from
## vehicle() (street_jobs.gd); planets/prison_run.gd does.

const BODY := "vx_city_crawler"
const TOP := 180.0               # wu/s
const REVS := 210.0
const STOP := 300.0
const STEER := 2.7
const GRIP := 3.2                # how fast it stops sliding sideways
const HP := 170.0
const WIDE := 17.0

var v := Vector2.ZERO            # the way it is really going
var from := Vector2.ZERO         # the last hit's shove
var spray := 0.0

func _init(scene, at: Vector2, facing := 0.0):
	super(scene, at, facing)
	hp = HP
	lent = true

func board():
	if wrecked:
		return
	driving = true
	sc.work = {}
	sc.player.p = p
	sc.player.roll = 0.0
	g.audio.play("clamp", Vector2.ZERO)

func board_text() -> String:
	return "Climb into the crawler"

func drive(dt: float):
	hit_t = maxf(0.0, hit_t - dt * 3.0)
	bump_t = maxf(0.0, bump_t - dt)
	var dir: Vector2 = g.controls.move_vector() if sc.bot == null else sc.bot.move_dir
	if dir.length() > 0.15:
		var diff := wrapf(dir.angle() - ang, -PI, PI)
		ang = wrapf(ang + clampf(diff, -STEER * dt, STEER * dt), -PI, PI)
		speed = move_toward(speed, TOP * minf(1.0, dir.length()) * clampf(0.35 + cos(diff), 0.25, 1.0), REVS * dt)
	else:
		speed = move_toward(speed, 0.0, STOP * dt)
	v = v.lerp(Vector2.from_angle(ang) * speed, minf(1.0, GRIP * dt)) + from
	from = Vector2.ZERO
	if v.length() > 1.0:
		var np: Vector2 = sc._move(p, v * dt, WIDE)
		if np.distance_to(p) < v.length() * dt * 0.5:
			if v.length() > 90.0 and bump_t <= 0.0:
				bump_t = 0.4
				sc.shake = maxf(sc.shake, 0.4)
				g.audio.play("crunch", Vector2.ZERO, -4.0)
			v *= 0.4
			speed *= 0.5
		p = np
		throw_snow(dt, p, ang, v.length())
	sc.player.p = p
	sc.player.moving = false
	sc.player.face = ang
	_part()

## Snow off the tracks.
func throw_snow(dt: float, at: Vector2, a: float, sp: float):
	spray += dt * sp * 0.05
	while spray >= 1.0:
		spray -= 1.0
		if dust.size() >= 40:
			dust.pop_front()
		var side := 14.0 if dust.size() % 2 else -14.0
		dust.append({"p": at + Vector2(-26.0, side).rotated(a), "v": Vector2.from_angle(a + PI + sc.rng.randf_range(-0.6, 0.6)) * sc.rng.randf_range(10.0, 34.0), "t": 0.0, "a": sc.rng.randf() * TAU})

func absorb(dmg: float) -> bool:
	if not driving or wrecked:
		return false
	hp -= dmg
	hit_t = 1.0
	if hp <= 0.0:
		wreck()
	return true

## Hit by another one, at the speed `by`.
func ram(by: Vector2, dmg: float):
	from += by
	sc.shake = maxf(sc.shake, 0.7)
	g.audio.play("crunch", Vector2.ZERO)
	absorb(dmg)

func wreck():
	hp = 0.0
	wrecked = true
	climb_out()
	v = Vector2.ZERO
	sc.blasts.append({"p": p, "t": 0.45, "r": 40.0})
	g.audio.play("explode", Vector2.ZERO)
	g.notify("The crawler is finished: run for the ship", Color("#ff8a4a"))

func near_info() -> Array:
	var ip: String = g.controls.prompt("interact")
	if p.distance_to(sc.ramp_p) < RAMP_R + 20.0:
		return [{"kind": "mech_ship", "at": sc.ramp_p}, ip + " Board your ship"]
	return [{"kind": "mech_out", "at": p}, ip + " Climb out"]

func draw(vx):
	_animate()
	snow(vx)
	if not sc.visible_at(p, 80.0):
		return
	var hl := 0.25 if (sc.near is Dictionary and str(sc.near.get("kind", "")) == "sf_mech") else 0.0
	body(vx, p, ang, maxf(hl, hit_t * 0.5), v.length(), wrecked)

func snow(vx):
	if dust.is_empty():
		return
	var dc := dust_col()
	vx.set_tint(DUST_SLOT, dc, dc.darkened(0.22))
	for d in dust:
		var k := float(d.t) / DUST_T
		vx.put(MODEL + "_dust_%d" % clampi(int(k * 5.0), 0, 4), d.p, float(d.a) + k, 0.3 + 0.45 * k, Color(DUST_SLOT / 255.0, 0, 0, 1), sc.ground_lift(d.p) + 5.0 * k, d.p.y)

## Any crawler: yours and the ones after you.
func body(vx, at: Vector2, a: float, hl: float, sp: float, gone: bool):
	var lift: float = sc.ground_lift(at)
	var jolt := sin(float(sc.t) * 31.0 + at.x) * minf(0.9, sp / 200.0)
	vx.put(BODY, at, a, 1.0, Color(0, 0, hl, 1), lift + maxf(0.0, jolt), at.y + 6.0)
	if gone:
		for e in [[Vector2(-15.0, 0.0), 0.62, 26.0], [Vector2(6.0, 8.0), 0.42, 22.0]]:
			Blasts.flame(vx, at + (e[0] as Vector2).rotated(a), float(sc.t) + float(e[1]) * 3.0, float(e[1]), float(e[1]) * 9.0, lift + float(e[2]), at.y + 7.0)
		vx.add_light(at, lift + 30.0, 80.0, Color(1.0, 0.45, 0.15), 0.9)
		return
	vx.add_light(at + Vector2.from_angle(a) * 70.0, lift + 14.0, 120.0, Color(1.0, 0.92, 0.75), 0.9)

func draw_fx(_node: Node2D, _vt: float):
	pass

func hud_line() -> Array:
	if wrecked:
		return ["CRAWLER WRECKED", Color("#ff8a4a")]
	return ["CRAWLER  %d%%" % int(round(100.0 * maxf(0.0, hp) / HP)), Color("#ff8a4a") if hp < HP * 0.35 else Color("#7fd3ff")]
