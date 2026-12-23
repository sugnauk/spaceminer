extends "res://src/onfoot/powers/power.gd"
## Vector: be somewhere else. The melee key takes you a short way in no time,
## the way you are walking (or aiming, standing still), over cover but not
## through walls. A you made of light stays where you were; whoever could see
## it goes for it (throwables.gd's decoys), and it bursts when it is shot down
## or its time is up. The meter holds two blinks.

const NAME := "Blink"
const DOES := "Blink a short way in an instant and leave a decoy of yourself that draws fire, then bursts. Holds two."
const COL := "#22e0ff"
const COST := 50.0
const REGROW := 7.0
const FEED := 0.12
const FAR := 135.0
const NEAR := 24.0               # no room for less
const TIME := 0.09
const STAY := 4.0                # s the decoy stands
const HP := 90.0
const BURST := {"dmg": 45.0, "r": 58.0, "stun": 0.9}
const THROUGH := {"r": 15.0, "dmg": 22.0, "stun": 0.6}
const STREAK_T := 0.38

var go_ := {}                    # {t, a, b}
var streaks: Array = []          # {a, b, t, face, pose}
var bursts: Array = []           # {p, t}
var flash := 0.0

func press():
	if not go_.is_empty():
		return
	var dir: Vector2 = s.aim
	var mv: Vector2 = g.controls.move_vector() if s.bot == null else s.bot.move_dir
	if mv.length() > 0.2:
		dir = mv.normalized()
	var a: Vector2 = s.player.p
	var b := _far(a, dir)
	if a.distance_to(b) < NEAR:
		snd("clamp", -14.0)
		return
	if not m.spend(COST):
		return
	go_ = {"t": 0.0, "a": a, "b": b}
	streaks.append({"a": a, "b": b, "t": 0.0, "face": s.player.face, "pose": s.player_pose()})
	s.thrown.decoys.append({"p": a, "hp": HP, "max_hp": HP, "t": 0.0, "stay": STAY, "face": s.aim.angle(), "walk": 0.0, "moving": false,
		"down": false, "decoy": true, "name": "Decoy", "state": "fight", "hit": 0.0, "of": self})
	snd("foot_whizz", 2.0)
	snd("equip", -6.0)
	var n := 0
	for e in s.enemies:                     # you go straight through people
		if foe(e) and Geometry2D.get_closest_point_to_segment(e.p, a, b).distance_to(e.p) < float(THROUGH.r):
			n += 1
			if loose(e):
				e.stagger = maxf(float(e.get("stagger", 0.0)), float(THROUGH.stun))
			hurt(e, float(THROUGH.dmg), a)
	load_gun(1 + n)

## The furthest clear spot that way with no wall between.
func _far(a: Vector2, dir: Vector2) -> Vector2:
	var best := a
	var d := 8.0
	while d <= FAR:
		var q := a + dir * d
		if not s.los(a, q + dir * 4.0):
			break
		if not s.blocked(q, 7.0):
			best = q
		d += 4.0
	return best

func busy() -> bool:
	return not go_.is_empty()

func pace() -> float:
	return 1.0 if go_.is_empty() else 0.0

func guard(dmg: float, _from: Vector2, _air: bool) -> float:
	return dmg if go_.is_empty() else 0.0

func away():
	if not go_.is_empty():
		s.player.p = go_.b
		go_ = {}

func step(dt: float):
	flash = maxf(0.0, flash - dt * 4.0)
	for l in [streaks, bursts]:
		for q in l:
			q.t = float(q.t) + dt
	streaks = streaks.filter(func(q): return float(q.t) < STREAK_T)
	bursts = bursts.filter(func(q): return float(q.t) < STREAK_T)
	if go_.is_empty():
		return
	go_.t = float(go_.t) + dt
	s.player.p = (go_.a as Vector2).lerp(go_.b, minf(1.0, float(go_.t) / TIME))
	if float(go_.t) >= TIME:
		away()
		flash = 1.0

func off():
	away()
	s.thrown.decoys = s.thrown.decoys.filter(func(d): return d.get("of") != self)

## The decoy has gone (throwables.gd).
func decoy_out(d: Dictionary):
	bursts.append({"p": d.p, "t": 0.0})
	snd("pulse", -4.0)
	for e in s.enemies:
		if foe(e) and e.p.distance_to(d.p) < float(BURST.r) and s.los(d.p, e.p):
			if loose(e):
				e.stagger = maxf(float(e.get("stagger", 0.0)), float(BURST.stun))
			hurt(e, float(BURST.dmg), d.p)

func draw_decoy(v, d: Dictionary):
	var left := STAY - float(d.t)
	var thin := 0.12 + 0.06 * sin(s.t * 9.0) + 0.3 * float(d.hit) + 0.35 * maxf(0.0, 1.0 - left * 1.5)
	ring(v, d.p, 11.0, 0.0, 0.2)
	ghost(v, d.p, float(d.face), "aim", thin, 0.1 if left > 1.0 else 0.35 * float(int(left * 12.0) % 2))
	v.add_light(d.p, s.ground_lift(d.p) + 16.0, 60.0, m.col(), 0.9)

func draw(v):
	for q in streaks:
		var u := float(q.t) / STREAK_T
		for i in range(1, 6):
			var k := i / 6.0
			ghost(v, (q.a as Vector2).lerp(q.b, k), float(q.face), str(q.pose), clampf(0.25 + u * 1.2 - k * 0.45, 0.05, 0.97))
		v.add_light((q.a as Vector2).lerp(q.b, 0.5), 18.0, 90.0, m.col(), 1.6 * (1.0 - u))
	for q in bursts:
		var u := float(q.t) / STREAK_T
		ring(v, q.p, lerpf(0.2, 1.0, sqrt(u)) * float(BURST.r), clampf(u, 0.0, 0.95), 0.4)
		v.add_light(q.p, s.ground_lift(q.p) + 14.0, 110.0, m.col(), 2.4 * (1.0 - u))
	if flash > 0.0:
		ring(v, s.player.p, 12.0 + 16.0 * (1.0 - flash), 1.0 - flash, 0.3)
		v.add_light(s.player.p, s.ground_lift(s.player.p) + 16.0, 70.0, m.col(), 1.5 * flash)

func tiles() -> Array:
	var a := tile("Blink", "roll")
	a.count = str(int(m.charge / COST))
	return [a]
