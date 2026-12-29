extends RefCounted
## The rest of the Vharr on foot, beside the soldiers of brood.gd, which owns
## the tables (KINDS, MIX, MOVES), the blows and the drawing and asks here
## what these do. scene.brood.kin. Models: art/voxel/pipeline/vharr_brood.py.
##  * broodling: knee high, four at a time. Goes for your legs: a bite slows
##               you for a moment. A roll shakes them off.
##  * thorn:     the marksman. Keeps far back and kneels to aim along a red
##               line; get out of its sight and it has to begin again, from
##               somewhere else. A spike on its gun up close.
##  * carrier:   a walking nest. Shut pods on its sides let broodlings out until
##               each is burst. Its head is all shell: go round it.
##  * sketh:     Brood-Marshal Sketh's war blade, for the one who fights them
##               (heart_raid.gd).
## And those who don't fight (people): workers hauling ore, tenders with their
## young. Shots, a fight or you too near, and they are gone down a hole; a
## tender cries out first, and the nearest soldiers come.

const PU := 1.5                  # a model unit in world units

## Broodlings
const LITTER := 4
const SMALL := 0.8
const HOP_R := [44.0, 96.0]
const HOP_Z := 12.0
const SNAG_T := 0.9              # how long a bite slows you, and to what
const SNAG_K := 0.55
## Thorn
const AIM_T := 1.3               # derelict.gd draws the line over SNIPE_AIM, the same
const LOCK_T := 0.3              # the line stops following you this long before the shot
const NEAR := 190.0
const SPINE_V := 1.7             # times an ordinary round's speed
## The carrier's pods: x along it, y out to one side, z up (vharr_brood.py PODS)
const PODS := [Vector3(-10.5, 7.8, 18.0), Vector3(-4.0, 7.8, 18.0), Vector3(2.5, 7.8, 18.0)]
const POD_HP := 0.13             # of its own health, each
const POD_LOSS := 0.09           # and what losing one costs it
const HATCH_CD := 6.5
const HATCH_N := 2
const BROOD_MAX := 8             # one nest never lets out more
const SHELL_K := 0.55            # what gets through its shell from in front
## People
const SCARE := 74.0
const CRY_R := 520.0
const CRY_N := 3

var s                            # the scene
var b                            # its brood.gd
var rng := RandomNumberGenerator.new()
var people: Array = []           # {k, p, a, b, st, t, face, walk, moving, load}
var placed := false
var gibs: Array = []             # pods just burst: {p, t}

func _init(scene, brood):
	s = scene
	b = brood

# ---------------------------------------------------------------- who is who

## What a newly made one starts with.
func born(e: Dictionary):
	match str(e.brood):
		"broodling":
			if not e.get("bare", false):
				for i in range(LITTER - 1):
					spawn(e.p + Vector2.from_angle(i * TAU / 3.0 + float(e.face)) * 18.0, e)
		"carrier":
			e.pods = []
			for sd in [1, -1]:
				for q in PODS:
					e.pods.append({"at": Vector3(q.x, q.y * sd, q.z), "hp": float(e.max_hp) * POD_HP, "open": 0.0, "hit": 0.0})
			e.left = BROOD_MAX
			e.hatch = rng.randf_range(1.5, 3.0)

## One more broodling, of the same litter or out of a nest.
func spawn(p: Vector2, of: Dictionary) -> Dictionary:
	p = s.clear_spot(p)
	if not s.los(of.p, p):
		p = s.clear_spot(of.p)
	var n: Dictionary = s.spawn_enemy(p, int(of.room), "")
	n.called = true
	n.bare = true                # it carries nothing
	n.state = of.state
	n.hunt = of.get("hunt", false)
	b._become(n, "broodling")
	return n

# -------------------------------------------------------------------- a turn

func act(e: Dictionary, tg: Dictionary, d: Vector2, sp: float, dt: float):
	var see := not tg.is_empty()
	var l := d.length()
	var tp: Vector2 = (e.p as Vector2) + d
	match str(e.brood):
		"broodling":
			if see and l < 28.0 and float(e.next) <= 0.0:
				e.next = 0.9 + rng.randf() * 0.4
				b._go(e, "nip")
			elif see and l > float(HOP_R[0]) and l < float(HOP_R[1]) and float(e.next) <= 0.0:
				e.next = 1.2 + rng.randf()
				b._go(e, "gather")
			else:
				# never in a line: each has its own way round
				var go := tp
				if see and l > 50.0:
					go = tp - d.normalized().rotated((float(int(e.n) % 5) - 2.0) * 0.42) * minf(l * 0.6, 80.0)
					if not s.los(e.p, go) or s.blocked(go, 5.0):
						go = tp
				s.chase(e, go, sp, dt, see)
		"thorn":
			_thorn(e, tg, d, sp, dt)
		"carrier":
			_carrier(e, see, d, sp, dt)
		"sketh":
			if see and l < 62.0 and float(e.next) <= 0.0:
				e.next = 1.5
				b._go(e, "cleave")
			else:
				s.chase(e, tp, sp, dt, see)

func _thorn(e: Dictionary, tg: Dictionary, d: Vector2, sp: float, dt: float):
	var see := not tg.is_empty()
	var l := d.length()
	if see and l < 44.0 and float(e.next) <= 1.8:
		e.snipe = 0.0
		e.next = 2.2
		b._go(e, "prick")
		return
	if float(e.snipe) > 0.0:
		if not see:                    # you broke its view: it starts again elsewhere
			e.snipe = 0.0
			e.next = 0.8
			e.perch = _perch(e)
			return
		e.face = s.turn(float(e.face), ((e.aim_at as Vector2) - e.p).angle(), dt, 8.0)
		var left := float(e.snipe) - dt
		if left > LOCK_T:
			e.aim_at = (e.aim_at as Vector2).lerp(e.p + d, minf(1.0, dt * 3.2))
		e.snipe = maxf(0.0, left)
		if left <= 0.0:
			_shoot(e)
		return
	if e.has("perch"):
		if e.p.distance_to(e.perch) > 14.0 and float(e.get("perch_t", 4.0)) > 0.0:
			e.perch_t = float(e.get("perch_t", 4.0)) - dt
			s.chase(e, e.perch, sp, dt, false)
			return
		e.erase("perch")
		e.erase("perch_t")
	if not see:
		s.chase(e, s.player.p, sp * 0.8, dt, false)
	elif l < NEAR and float(e.next) > 0.0:
		s.walk_to(e, s.clear_spot(e.p - d.normalized() * 80.0), sp, dt)
		e.face = s.turn(float(e.face), d.angle(), dt)
	else:
		e.face = s.turn(float(e.face), d.angle(), dt, 6.0)
		if float(e.next) <= 0.0:
			e.snipe = AIM_T
			e.aim_at = e.p + d + Vector2.from_angle(rng.randf() * TAU) * 26.0
			b._sound("brood_hiss", e.p, -10.0)

func _shoot(e: Dictionary):
	var a: float = ((e.aim_at as Vector2) - e.p).angle()
	e.face = a
	e.next = 2.0 + rng.randf()
	var v: float = float(s.BULLET_SPEED) * SPINE_V
	s.bullets.append({"p": e.p + Vector2.from_angle(a) * 30.0, "v": Vector2.from_angle(a) * v, "dmg": float(e.dmg), "player": false,
		"life": float(b.KINDS.thorn.far) / v, "col": Color("#ff2a4a"), "snipe": true, "shot": "bone"})
	s.feel.other_shot(e, a, "vh_spine", Color("#ff2a4a"))
	b._go(e, "loose")
	e.perch = _perch(e)

## Somewhere else with a long view: the farther from you, the better.
func _perch(e: Dictionary) -> Vector2:
	var best: Vector2 = e.p
	var top := -INF
	for i in range(8):
		var p: Vector2 = e.p + Vector2.from_angle(i * TAU / 8.0 + rng.randf() * 0.5) * rng.randf_range(60.0, 130.0)
		if s.blocked(p, 8.0) or not s.los(e.p, p):
			continue
		var l: float = p.distance_to(s.player.p)
		var v := minf(l, 380.0) + (90.0 if s.los(p, s.player.p) else 0.0)
		if v > top:
			top = v
			best = p
	return best

func alive_pods(e: Dictionary) -> Array:
	return e.get("pods", []).filter(func(q): return float(q.hp) > 0.0)

func _carrier(e: Dictionary, see: bool, d: Vector2, sp: float, dt: float):
	var l := d.length()
	var shut := alive_pods(e)
	e.hatch = float(e.hatch) - dt
	if see and l < 58.0 and float(e.next) <= 0.0 and absf(angle_difference(float(e.face), d.angle())) < 0.9:
		e.next = 2.0
		b._go(e, "stomp")
	elif see and not shut.is_empty() and int(e.left) > 0 and float(e.hatch) <= 0.0 and l < 340.0 and b._standing(e.p) < b.CROWD + 3:
		e.hatch = HATCH_CD
		b._go(e, "hatch")
		b._sound("brood_fill", e.p, 0.0)
	elif see and not shut.is_empty() and int(e.left) > 0 and l < 170.0 and l > 80.0:
		e.face = s.turn_slow(float(e.face), d.angle(), dt * 0.8)        # it keeps its head to you and lets the young do it
	else:
		var f := float(e.face)
		s.chase(e, e.p + d, sp * (1.0 if not shut.is_empty() else 1.7), dt, see)
		if see:
			e.face = s.turn_slow(f, d.angle(), dt)

## A pod opens and its young drop out.
func hatch(e: Dictionary):
	var shut := alive_pods(e)
	if shut.is_empty():
		return
	var q: Dictionary = shut[rng.randi() % shut.size()]
	q.open = 1.1
	b._sound("acid_splash", e.p, -6.0)
	for i in range(mini(HATCH_N, int(e.left))):
		e.left = int(e.left) - 1
		var n := spawn(pod_at(e, q, 1.5) + Vector2(0, 8.0 * i - 4.0), e)
		n.state = "fight"
		n.hunt = true
		n.up = 0.0

## Where a pod is on the floor plan; out: how far off its side.
func pod_at(e: Dictionary, q: Dictionary, out := 1.0) -> Vector2:
	return (e.p as Vector2) + Vector2(q.at.x, q.at.y * out).rotated(float(e.face)) * PU

## A blow lands. True when it was one of theirs.
func blow(e: Dictionary, mv: String, tg: Dictionary) -> bool:
	match mv:
		"nip":
			b._sound("claw_swipe", e.p, -12.0)
			if b._strike(e, tg, 1.0, 30.0, 1.2) and mine(tg):
				s.player.snag = SNAG_T
		"prick":
			b._sound("claw_swipe", e.p)
			b._strike(e, tg, 0.6, 58.0, 0.6)
		"stomp":
			b._sound("slam", e.p, 0.0)
			var at: Vector2 = e.p + Vector2.from_angle(float(e.face)) * 34.0
			s.acts.smoke(at, 5.0, 1.0, true)
			s.acts.chips(at, Vector2.from_angle(float(e.face)), 6, 4.0, "vx_act_plate")
			if s.player.p.distance_to(e.p) < 240.0:
				s.shake = maxf(float(s.shake), 0.5)
			b._strike(e, tg, 1.0, 66.0, 1.1)
		"hatch":
			hatch(e)
		"cleave":
			b._sound("claw_swipe", e.p, 0.0)
			b._strike(e, tg, 1.0, 72.0, 1.3)
		"loose":
			pass
		_:
			return false
	return true

## Is it you it is after?
static func mine(tg: Dictionary) -> bool:
	return not tg.is_empty() and tg.get("ally") == null and not tg.get("vip", false) and not tg.has("foe") and not tg.has("beast")

## On to what follows a move of theirs. True when it did.
func next_move(e: Dictionary, mv: String) -> bool:
	if mv == "gather":
		b._go(e, "hop")
		var to: Vector2 = s.player.p - e.p
		var tg: Dictionary = s.target_of(e)
		if not tg.is_empty():
			to = (tg.p as Vector2) - e.p
		e.dash = to.limit_length(float(HOP_R[1])) / b.length("hop")
		e.face = to.angle()
		return true
	if mv == "hop":
		e.p = s.clear_spot(e.p)
		b._go(e, "nip")
		e.z = 0.0
		return true
	return false

# ---------------------------------------------------------------- being shot

func hurt(e: Dictionary, dmg: float, from: Vector2, blast: bool) -> float:
	if str(e.get("brood", "")) != "carrier":
		return dmg
	if blast:
		for q in alive_pods(e):
			_pod_hit(e, q, dmg * 0.4)
		return dmg
	var at := (from - (e.p as Vector2)).rotated(-float(e.face))      # as it sees you: +x ahead, +y its right
	if at.length() < 1.0 or absf(at.angle()) < 0.6:
		return dmg * SHELL_K
	# the pod on that side nearest the line of the shot
	var best := {}
	for q in alive_pods(e):
		if signf(q.at.y) == signf(at.y) and (best.is_empty() or absf(q.at.x * PU - at.x) < absf(best.at.x * PU - at.x)):
			best = q
	if not best.is_empty():
		_pod_hit(e, best, dmg)
		return dmg * 0.6
	return dmg

func _pod_hit(e: Dictionary, q: Dictionary, dmg: float):
	q.hp = float(q.hp) - dmg
	q.hit = 1.0
	if float(q.hp) > 0.0:
		return
	e.hp = maxf(1.0, float(e.hp) - float(e.max_hp) * POD_LOSS)
	var p := pod_at(e, q, 1.2)
	gibs.append({"p": p, "t": 0.0, "z": q.at.z * PU})
	b._sound("acid_splash", p, 0.0)
	b._sound("brood_hiss", p, -4.0)
	for i in range(6):
		s.acts.bit("", p, q.at.z * PU, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 80.0), rng.randf_range(20.0, 80.0), 0.8, rng.randf_range(0.3, 0.6), "vx_act_plate")

func lost(e: Dictionary):
	if str(e.brood) == "carrier":
		for q in alive_pods(e):
			q.hp = 0.0
		b._sound("slam", e.p, 0.0)
		s.shake = maxf(float(s.shake), 0.5)
		s.acts.smoke(e.p, 8.0, 1.4, true)

## What a bite does to your pace.
func pace() -> float:
	return SNAG_K if float(s.player.get("snag", 0.0)) > 0.0 else 1.0

func step(dt: float):
	if float(s.player.get("snag", 0.0)) > 0.0:
		s.player.snag = 0.0 if float(s.player.get("roll", 0.0)) > 0.0 else float(s.player.snag) - dt
	for e in s.enemies:
		if e.has("pods"):
			for q in e.pods:
				q.open = maxf(0.0, float(q.open) - dt)
				q.hit = maxf(0.0, float(q.hit) - dt * 4.0)
	for q in gibs:
		q.t = float(q.t) + dt
	gibs = gibs.filter(func(q): return float(q.t) < 0.5)
	if not placed:
		placed = true
		_place()
	for q in people:
		_live(q, dt)
	people = people.filter(func(q): return str(q.st) != "gone")

# ---------------------------------------------------- those who don't fight

## One or two at work in a Vharr place, away from where you come in. Same
## place, same people: their dice come from the site's seed.
func _place():
	if str(s.mission.get("foe", "")) != "husk" or str(s.mission.get("type", "")) in ["hunt", "horde"] or s.get("rooms") == null or s.rooms.size() < 3:
		return
	rng.seed = hash([int(s.mission.get("seed", 1)), 0xb200e])
	var n := 1 + rng.randi() % 2
	for i in range(n):
		var k := "tender" if i == 1 or s.tier_n() >= 2 and rng.randf() < 0.3 else "worker"
		put(k, 1 + rng.randi() % (s.rooms.size() - 1))

## Puts one to work in a room; {} when there is no walking room.
func put(k: String, room: int) -> Dictionary:
	var r := Rect2(s.rooms[room])
	var at := func() -> Vector2:
		return s.clear_spot(Vector2(r.position.x + rng.randf_range(1.2, r.size.x - 1.2), r.position.y + rng.randf_range(1.2, r.size.y - 1.2)) * s.T)
	var a: Vector2 = at.call()
	var c: Vector2 = a
	for i in range(12):
		var p: Vector2 = at.call()
		if s.los(a, p) and p.distance_to(a) > c.distance_to(a):
			c = p
	if s.blocked(a, 6.0) or not s.floor_at(a) or c.distance_to(a) < 40.0:
		return {}
	var q := {"k": k, "p": a, "a": a, "b": c, "to": c, "st": "work", "t": rng.randf_range(0.5, 2.5), "face": rng.randf() * TAU, "walk": 0.0, "moving": false,
		"v": Vector2.ZERO, "load": k == "worker", "room": room, "n": -10 - people.size(), "z": 0.0}
	people.append(q)
	s.g.codex.discover("lore_workers")
	return q

## 0 at peace, 1 a fight near, 2 frightened by you.
func fear(q: Dictionary) -> int:
	var p: Vector2 = q.p
	for o in s.bullets:
		if o.get("player", false) and p.distance_to(o.p) < SCARE:
			return 2
	if p.distance_to(s.player.p) < SCARE and s.los(p, s.player.p):
		return 2
	if s.alarm or s.enemies.any(func(e): return not e.dead and str(e.state) == "fight" and int(e.room) == int(q.room) and e.p.distance_to(p) < 260.0):
		return 1
	return 0

func _live(q: Dictionary, dt: float):
	q.moving = false
	q.t = float(q.t) - dt
	match str(q.st):
		"work":
			var f := fear(q)
			if f > 0:
				q.load = false
				q.st = "cry" if str(q.k) == "tender" and f == 2 else "cower"
				q.t = 0.9 if str(q.st) == "cry" else 0.7
				b._sound("brood_call" if str(q.st) == "cry" else "brood_hiss", q.p, 0.0 if str(q.st) == "cry" else -8.0)
			elif float(q.t) <= 0.0:
				if q.p.distance_to(q.to) < 12.0 or float(q.t) < (-12.0 if not q.has("far") else -90.0):
					q.load = str(q.k) == "worker" and (q.to as Vector2) == q.a      # full one way, empty the other
					q.to = q.b if (q.to as Vector2) == q.a else q.a
					q.t = rng.randf_range(1.6, 3.4)
				else:
					var to: Vector2 = q.to
					if q.has("far"):         # right across a nest (stations/nest_life.gd)
						s.walk_path(q, to, 34.0 if q.load else 46.0, dt)
					else:
						s.walk_to(q, to, 30.0 if q.load else 40.0, dt)
					q.to = to
		"cry":
			q.face = s.turn(float(q.face), ((s.player.p as Vector2) - q.p).angle(), dt)
			if float(q.t) <= 0.0:
				cry(q)
				_bolt(q)
		"cower":
			if float(q.t) <= 0.0:
				_bolt(q)
		"run":
			if float(q.t) <= 0.0 or q.p.distance_to(q.to) < 12.0:
				q.st = "dig"
				q.t = 0.45
				b.holes.append({"p": q.p, "t": 0.0})
				b._sound("burrow", q.p, -6.0)
				s.acts.smoke(q.p, 4.0, 1.0, true)
			else:
				var to: Vector2 = q.to
				s.walk_to(q, to, 96.0, dt)
				q.to = to
		"dig":
			if float(q.t) <= 0.0:
				q.st = "gone"

## Away from you, for a moment, and then down.
func _bolt(q: Dictionary):
	var best: Vector2 = q.p
	var far := 0.0
	for i in range(10):
		var p: Vector2 = q.p + Vector2.from_angle(i * TAU / 10.0) * 110.0
		if s.floor_at(p) and not s.blocked(p, 7.0) and s.los(q.p, p) and p.distance_to(s.player.p) > far:
			far = p.distance_to(s.player.p)
			best = p
	q.to = best
	q.st = "run"
	q.t = 1.8

## The nearest soldiers hear a tender.
func cry(q: Dictionary) -> int:
	var near: Array = s.enemies.filter(func(e): return not e.dead and not e.get("surrendered", false) and str(e.get("role", "")) != "turret" and e.p.distance_to(q.p) < CRY_R)
	near.sort_custom(func(x, y): return x.p.distance_to(q.p) < y.p.distance_to(q.p))
	near = near.slice(0, CRY_N)
	for e in near:
		if str(e.state) == "patrol":
			e.state = "fight"
		e.hunt = true
	return near.size()

static func person_frame(q: Dictionary) -> String:
	var w := "%d" % posmod(int(float(q.walk) / 11.0), 4)
	match str(q.st):
		"cry":
			return "_a"
		"still":                         # the heart that kept them going has stopped
			return "_down"
		"cower":
			return "" if str(q.k) == "tender" else "_p%d" % (int(float(q.t) * 6.0) % 2)
		"dig":
			return ""
	if q.get("load", false):
		return "_cw" + w if q.moving else "_c"
	return "_w" + w if q.moving else ""

# ------------------------------------------------------------------- drawing

func draw_pods(v, e: Dictionary, z: float, tn: Color, f: String):
	var low: float = {"_h0": 1.4, "_a": 2.8}.get(f, 0.0)
	var rear: float = {"_m0": 5.0, "_m1": -2.0}.get(f, 0.0)
	for q in e.pods:
		var p := pod_at(e, q)
		var up: float = (q.at.z - 6.0 - low + rear * (0.5 + q.at.x / 18.0)) * PU
		var on := float(q.hp) > 0.0
		var beat := 1.0 + (0.05 * sin(s.t * 3.0 + q.at.x) if on else 0.0)
		var side: float = p.y - (e.p as Vector2).y
		v.put("vx_vh_pod" + ("_b" if not on else "_o" if float(q.open) > 0.0 else ""), p, float(e.face) + (0.0 if q.at.y > 0.0 else PI), beat,
			Color(tn.r, tn.g, 0.6 * maxf(float(q.hit), tn.b), 1), z + up, e.p.y + 0.1 + side * 0.02)
		if on:
			v.add_light(p, z + up + 9.0, 46.0, Color(1.0, 0.2, 0.25), 0.6 + (0.9 if float(q.open) > 0.0 else 0.0))

func draw(v):
	for q in people:
		if not s.visible_at(q.p, 40.0):
			continue
		var z: float = s.ground_lift(q.p)
		var sc := 1.0
		if str(q.st) == "dig":
			var u := 1.0 - clampf(float(q.t) / 0.45, 0.0, 1.0)
			sc = 1.0 - 0.7 * u
			z += sin(PI * u) * 12.0
		v.put("vx_vh_" + str(q.k) + person_frame(q), q.p, float(q.face), sc, Color(0, 0, 0, 1), z, q.p.y + 0.1)
		if str(q.k) == "tender":
			v.add_light(q.p + Vector2.from_angle(float(q.face)) * 12.0, z + 26.0, 80.0 if str(q.st) == "cry" else 48.0, Color(1.0, 0.25, 0.28), 1.2 if str(q.st) == "cry" else 0.7)
	for q in gibs:
		var u := float(q.t) / 0.5
		v.add_light(q.p, float(q.z), 90.0 * (1.0 - u), Color(1.0, 0.25, 0.3), 1.6 * (1.0 - u))
