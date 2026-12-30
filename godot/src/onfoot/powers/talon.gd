extends "res://src/onfoot/powers/power.gd"
## Thornback (key `talon`): a hunting spear of light. The melee key throws it along your aim; it
## takes the first enemy it meets along with it and nails them to the wall
## behind, or to the floor when there is none. Those it passes on the way are
## cut. Your gun stays in your hands.

const NAME := "Spear"
const DOES := "Throw a spear of light that carries an enemy off their feet and pins them to the wall."
const COL := "#ff5f9e"
const COST := 45.0
const REGROW := 6.5
const FEED := 0.12
const WIND := 0.13               # s it hangs over your shoulder
const FAST := 900.0
const FAR := 340.0
const WIDE := 6.0
const CARRY := 150.0             # how far it takes them before it goes down
const HIT := 60.0
const WALL := 75.0               # on top, for a wall
const SIDE := 32.0
const STUCK := {"wall": 3.4, "floor": 2.0}
const HEAVY := 1.35              # of HIT and WALL, for one it can't lift
const GONE_T := 0.5

var fly := {}                    # {t, p, dir, far, on, took, hits}
var pins: Array = []             # {e, p, a, t, z, floor}
var tip_t := 9.0                 # s since it hit
var tip := Vector2.ZERO

func press():
	if not fly.is_empty() or not m.spend(COST):
		return
	fly = {"t": 0.0, "p": s.player.p, "dir": s.aim, "far": 0.0, "on": null, "took": 0.0, "hits": []}
	s.player.last_shot = s.t
	snd("equip", -8.0)

func away():
	fly = {}

func off():
	fly = {}
	pins.clear()

func step(dt: float):
	tip_t += dt
	for q in pins:
		q.t = float(q.t) - dt
		if foe(q.e) and float(q.t) > 0.0 and not q.heavy:
			q.e.stagger = maxf(float(q.e.get("stagger", 0.0)), 0.12)
			if not q.floor:
				q.e.p = q.p
	pins = pins.filter(func(q): return float(q.t) > -GONE_T)
	if fly.is_empty():
		return
	var was := float(fly.t)
	fly.t = was + dt
	if float(fly.t) < WIND:
		fly.p = s.player.p
		fly.dir = s.aim
		return
	if was < WIND:
		snd("foot_whizz", 2.0)
	var left := FAST * dt
	while left > 0.0 and not fly.is_empty():
		_fly(minf(left, 5.0))
		left -= 5.0

func _fly(by: float):
	var q: Vector2 = fly.p + fly.dir * by
	fly.far = float(fly.far) + by
	var on = fly.on
	if on != null:
		fly.took = float(fly.took) + by
		if not foe(on):
			fly.on = null
			on = null
	# the wall, for the spear or for the one on it
	if not s.los(fly.p, q + fly.dir * 3.0) or on != null and not s.flies(on) and _shut(q):
		_stick(true)
		return
	fly.p = q
	if on != null:
		on.p = q
		on.stagger = maxf(float(on.get("stagger", 0.0)), 0.3)
		if float(fly.took) >= CARRY:
			_stick(false)
			return
	for i in range(s.enemies.size()):
		var e: Dictionary = s.enemies[i]
		if not foe(e) or fly.hits.has(i) or e.p.distance_to(q) > WIDE + HitShape.girth(e, q):
			continue
		fly.hits.append(i)
		if on != null:
			hurt(e, SIDE, s.player.p)
			if loose(e):
				e.stagger = maxf(float(e.get("stagger", 0.0)), 0.6)
			continue
		load_gun(2)
		snd("break", -3.0)
		if not loose(e):
			hurt(e, (HIT + WALL) * HEAVY, s.player.p)
			tip = q
			tip_t = 0.0
			_pin(e, true, 1.2, true)
			fly = {}
			return
		e.shield_down = maxf(float(e.get("shield_down", 0.0)), s.SHIELD_DOWN)
		hurt(e, HIT, s.player.p)
		s.shake = maxf(s.shake, 0.25)
		if foe(e):
			fly.on = e
			on = e
	if on == null and float(fly.far) >= FAR:
		_stick(false)

## No room there for a body (cover is no wall: they go over it).
func _shut(q: Vector2) -> bool:
	for d in [Vector2(7, 0), Vector2(-7, 0), Vector2(0, 5), Vector2(0, -5)]:
		if not s.los(fly.p, q + d):
			return true
	return false

func _stick(wall: bool):
	var on = fly.on
	tip = fly.p
	tip_t = 0.0
	snd("gun_nail", 0.0)
	s.acts.chips(tip, -fly.dir, 6, 14.0, "vx_act_spark")
	if on != null:
		on.p = tip if not s.blocked(tip, 5.0) else s.clear_spot(tip)
		if not s.los(tip, on.p):
			on.p = tip
		if wall:
			s.shake = maxf(s.shake, 0.6)
			snd("break", 0.0)
			hurt(on, WALL, s.player.p)
		else:
			floor_(on, float(STUCK.floor), s.player.p)
		_pin(on, wall, float(STUCK.wall if wall else STUCK.floor) * (0.5 if on.boss else 1.0))
	else:
		pins.append({"e": {"dead": true}, "p": tip, "a": (fly.dir as Vector2).angle(), "t": 0.3, "floor": not wall, "heavy": true})
	fly = {}

func _pin(e: Dictionary, wall: bool, t: float, heavy := false):
	pins.append({"e": e, "p": e.p, "a": (fly.dir as Vector2).angle(), "t": t, "floor": not wall, "heavy": heavy})

# ------------------------------------------------------------------- looks

func _spear(v, c: Vector3, x: Vector3, order: float, melt := 0.0, heat := 0.12):
	light(v, "talon_spear", c, axes(x, Vector3(0, 0, 1)), order, 0.72, melt, heat)

func draw(v):
	for q in pins:
		var melt := clampf(-float(q.t) / GONE_T, 0.0, 0.97)
		var here: Vector2 = q.e.p if q.heavy and q.e.has("p") else q.p
		var z: float = s.ground_lift(here)
		var d := Vector2.from_angle(float(q.a))
		var x := Vector3(d.x, d.y, -0.12)
		var c := Vector3(here.x, here.y, z + 16.0) - x * 9.0
		if q.floor:
			x = Vector3(d.x * 0.45, d.y * 0.45, -1.0).normalized()
			c = Vector3(here.x, here.y, z + 17.0) - Vector3(d.x, d.y, 0) * 6.0
		var shiver := 0.05 * sin(s.t * 55.0) * maxf(0.0, 1.0 - tip_t * 2.5)
		_spear(v, c, (x + Vector3(0, 0, shiver)).normalized(), here.y + 6.0, melt)
		v.add_light(here, z + 16.0, 60.0, m.col(), 0.9 * (1.0 - melt))
	if tip_t < 0.3:
		ring(v, tip, 34.0 * sqrt(tip_t / 0.3), tip_t / 0.3 * 0.95, 0.3)
		v.add_light(tip, s.ground_lift(tip) + 16.0, 110.0, m.col(), 2.2 * (1.0 - tip_t / 0.3))
	if fly.is_empty():
		return
	var d: Vector2 = fly.dir
	if float(fly.t) < WIND:
		var u := float(fly.t) / WIND
		var c := feet() + way() * (Vector3(-4.0 - 8.0 * u, 11, 33) * PX)
		_spear(v, c, Vector3(d.x, d.y, 0.05).normalized(), order_at(v, c), 1.0 - u, 0.3)
		return
	var p: Vector2 = fly.p
	var z: float = s.ground_lift(p) + 17.0
	for i in range(1, 5):                   # and the streak behind it
		var back := i * 13.0
		if back < float(fly.far):
			_spear(v, Vector3(p.x - d.x * (back + 12.0), p.y - d.y * (back + 12.0), z), Vector3(d.x, d.y, 0), p.y + 5.0 - i * 0.1, 0.35 + 0.15 * i)
	_spear(v, Vector3(p.x - d.x * 12.0, p.y - d.y * 12.0, z), Vector3(d.x, d.y, 0), p.y + 6.0, 0.0, 0.25)
	v.add_light(p, z, 80.0, m.col(), 1.4)

func tiles() -> Array:
	return [tile(NAME, "melee", not fly.is_empty())]
