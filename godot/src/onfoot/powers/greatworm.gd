extends "res://src/onfoot/powers/power.gd"
## Great worm: go under. The melee key takes you into the floor; you swim along
## under it, past cover but not through walls, and nobody sees you or can touch
## you. Press again, run out of breath or come up beneath someone, and the
## worm's head bursts out of the floor round you and throws them all down.

const NAME := "Burrow"
const DOES := "Dive under the floor, where nothing can see or hurt you, and burst up beneath your enemies."
const COL := "#ffcf9a"
const COST := 55.0
const REGROW := 6.5
const FEED := 0.12
const SINK := 0.2                # s to go down
const UNDER := 1.6               # s of breath
const SPEED := 300.0
const TURN := 7.0
const FIND := 13.0               # this near under someone, it comes up by itself
const LEAST := 0.35              # s, but not at once
const BURST := {"dmg": 110.0, "r": 66.0, "down": 2.0, "push": 24.0}
const MAW_T := 0.95
const TRAIL := 9.0               # world units between two points of its track
const LONG := 7                  # joints that show

var dive := {}                   # {t, dir, mode: down/under, safe}
var track: Array = []            # where you went, newest first
var tail_t := 9.0                # s since you came up
var maws: Array = []             # {p, t}

func press():
	if not dive.is_empty():
		if str(dive.mode) == "under" and float(dive.t) > 0.15:
			_up()
		return
	if not m.spend(COST):
		return
	dive = {"t": 0.0, "dir": _want(), "mode": "down", "safe": s.player.p}
	track = [s.player.p]
	s.player.reload = 0.0
	s.player.burst_left = 0
	snd("burrow", 0.0)
	_dirt(s.player.p, 5)

func _want() -> Vector2:
	var mv: Vector2 = g.controls.move_vector() if s.bot == null else s.bot.move_dir
	return mv.normalized() if mv.length() > 0.2 else s.aim

func busy() -> bool:
	return not dive.is_empty()

func held(aiming: bool) -> bool:
	return aiming and dive.is_empty()

func away():
	if not dive.is_empty():
		_up()

func off():
	if not dive.is_empty():
		_come_out()
	dive = {}

func under() -> bool:
	return not dive.is_empty() and (str(dive.mode) == "under" or float(dive.t) > SINK * 0.6)

func pace() -> float:
	return 1.0 if dive.is_empty() else 0.0

func guard(dmg: float, _from: Vector2, _air: bool) -> float:
	return dmg if dive.is_empty() else 0.0

func lift() -> float:
	if not dive.is_empty():
		return -20.0 * float(dive.t) / SINK if str(dive.mode) == "down" else 0.0
	var u := tail_t / 0.5
	return 20.0 * sin(PI * u) if u < 1.0 else 0.0

func step(dt: float):
	tail_t += dt
	for q in maws:
		q.t = float(q.t) + dt
	maws = maws.filter(func(q): return float(q.t) < MAW_T)
	if dive.is_empty():
		return
	dive.t = float(dive.t) + dt
	if str(dive.mode) == "down":
		if float(dive.t) >= SINK:
			dive.mode = "under"
			dive.t = 0.0
		return
	var to := _want()
	dive.dir = Vector2.from_angle(rotate_toward((dive.dir as Vector2).angle(), to.angle(), TURN * dt))
	var by := SPEED * dt
	var p: Vector2 = s.player.p
	for a in [0.0, 0.5, -0.5, 1.1, -1.1]:             # along a wall, not into it
		var d: Vector2 = (dive.dir as Vector2).rotated(a)
		if s.los(p, p + d * (by + 9.0)):
			s.player.p = p + d * by
			break
	if not s.blocked(s.player.p, 7.0):
		dive.safe = s.player.p
	if track[0].distance_to(s.player.p) >= TRAIL:
		track.push_front(s.player.p)
		track.resize(mini(track.size(), LONG * 2))
		_dirt(s.player.p, 1)
	if int(float(dive.t) / 0.22) != int((float(dive.t) - dt) / 0.22):
		snd("giant_sand", -10.0)
		s.shake = maxf(s.shake, 0.12)
	var got: bool = float(dive.t) > LEAST and s.enemies.any(func(e): return foe(e) and not s.flies(e) and e.p.distance_to(s.player.p) < FIND + float(e.get("r", 10.0)) * 0.3)
	if got or float(dive.t) >= UNDER:
		_up()

func _dirt(p: Vector2, n: int):
	for i in range(n):
		s.acts.smoke(p + Vector2.from_angle(TAU * i / n + 0.4) * (3.0 if n == 1 else 8.0 if n < 8 else 22.0), 2.0, 0.7, true)
	s.acts.chips(p, Vector2.from_angle(s.rng.randf() * TAU), n, 3.0, "vx_act_stone")

## Somewhere you can stand, on this side of the wall.
func _come_out():
	var p: Vector2 = s.player.p
	if s.blocked(p, 7.0):
		var q: Vector2 = s.clear_spot(p)
		s.player.p = q if s.los(p, q) and not s.blocked(q, 7.0) else dive.safe

func _up():
	_come_out()
	dive = {}
	tail_t = 0.0
	var p: Vector2 = s.player.p
	maws.append({"p": p, "t": 0.0})
	var n := 0
	for e in s.enemies:
		var d: Vector2 = e.p - p
		if not foe(e) or d.length() > float(BURST.r) + HitShape.girth(e, p) - HitShape.BODY or not s.los(p, e.p):
			continue
		n += 1
		push(e, (d.normalized() if d.length() > 0.5 else s.aim) * float(BURST.push))
		floor_(e, float(BURST.down) * (0.5 if e.boss else 1.0), p)
		hurt(e, float(BURST.dmg) * (1.0 - 0.45 * d.length() / float(BURST.r)), p)
	s.wild_blast(p, float(BURST.r), float(BURST.dmg))
	load_gun(n)
	s.alert_near(p, s.hear_r())
	s.shake = maxf(s.shake, 0.8)
	snd("giant_burst", -4.0)
	_dirt(p, 8)
	s.acts.chips(p, Vector2.RIGHT, 8, 4.0, "vx_act_stone")
	s.acts.chips(p, Vector2.LEFT, 8, 4.0, "vx_act_stone")

# ------------------------------------------------------------------- looks

## A piece that comes out of the floor: nothing of it shows below.
func _buried(v, part: String, c: Vector3, w: Basis, pivot: Vector3, order: float, big: float, melt: float, heat := 0.1):
	v.put_limb("vx_pw_" + part, c, w, pivot, 0.5 * big, clampf(melt, 0.0, 0.97), order, s.ground_lift(Vector2(c.x, c.y)), INF, v.energy(m.col(), heat).r)

func draw(v):
	_draw_back(v)
	for q in maws:
		var t := float(q.t)
		var p: Vector2 = q.p
		var rise := 1.0 - pow(1.0 - minf(1.0, t / 0.16), 2.0)
		var sink := clampf((t - 0.5) / (MAW_T - 0.5), 0.0, 1.0)
		var z: float = s.ground_lift(p)
		var out := rise * (1.0 - sink * sink)
		# (72 fine voxels tall; its foot is the pivot)
		_buried(v, "greatworm_maw", Vector3(p.x, p.y, z - 58.0 * 0.75 * (1.0 - out)), Basis(Vector3(0, 0, 1), t * 1.2), Vector3.ZERO, p.y - 6.0, 1.4, 0.1 + 0.75 * sink)
		if t < 0.4:
			ring(v, p, float(BURST.r) * sqrt(t / 0.4), clampf(t / 0.4, 0.1, 0.95), 0.3)
		v.add_light(p, z + 20.0, 150.0, m.col(), 2.4 * maxf(0.0, 1.0 - t * 1.6))
	if not dive.is_empty() and str(dive.mode) == "down":
		ring(v, s.player.p, 24.0, 0.2, 0.2)

## Its back, in and out of the floor behind where you are.
func _draw_back(v):
	if track.is_empty() or dive.is_empty() and tail_t > 0.35:
		return
	var fade := clampf(tail_t / 0.35, 0.0, 1.0) if dive.is_empty() else 0.0
	var at: Vector2 = s.player.p
	var pts := [at] + track
	for i in range(mini(LONG, pts.size() - 1)):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d := a - b
		if d.length() < 0.5:
			d = dive.dir if not dive.is_empty() else s.aim
		d = d.normalized()
		var small := 1.0 - 0.07 * i
		var up := sin(s.t * 13.0 - i * 0.95)
		var z: float = s.ground_lift(b) - 3.0 + 4.0 * up
		var x := Vector3(d.x, d.y, 0.3 * cos(s.t * 13.0 - i * 0.95)).normalized()
		var sp = v.sprite("vx_pw_greatworm_seg")
		if sp == null:
			return
		_buried(v, "greatworm_seg", Vector3(b.x, b.y, z), axes(x, Vector3(0, 0, 1)), Vector3(0, 0, 16.0), b.y, 0.9 * small, 0.12 + 0.05 * i + fade)
	v.add_light(at, s.ground_lift(at) + 10.0, 70.0, m.col(), 1.1 * (1.0 - fade))

func ammo_text() -> String:
	return "UNDER" if not dive.is_empty() else ""

func hints() -> Array:
	return [[g.controls.label("melee"), "Come up"]]

func tiles() -> Array:
	return [tile(NAME, "melee", not dive.is_empty())]
