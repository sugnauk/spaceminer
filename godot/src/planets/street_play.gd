extends "res://src/onfoot/pastimes.gd"
## What people do with their time in a city's streets and at an outpost
## (onfoot/pastimes.gd), and a city's children: they play ball, tag and
## hopscotch, sit and listen to whoever plays, and walk hand in hand with a
## grown-up. They are out from breakfast to bedtime.
##
## Children are only ever scenery. They are in none of the lists anything looks
## in for somebody to hire, follow, rob, shoot at or hurt (`npcs`, `enemies`,
## `allies`), a gun drawn near them sends them running, and there are none
## while a job is on in the streets, at outposts, or with the Swarm. Keep it so.
## Models: art/voxel/pipeline/kids.py, people: folk.gd child().

const Circle := preload("res://src/stations/circle.gd")
const Gait := preload("res://src/onfoot/gait.gd")
const CITY := ["music", "cards", "fix", "photo", "paint", "ease", "ball", "tag", "hop", "cards", "music", "photo", "ball", "tag", "hop", "ease", "fix", "music", "cards", "paint", "tag", "ball"]
const TOWN := ["music", "fix", "cards"]
const GAMES := {"ball": Vector2(130, 78), "tag": Vector2(150, 76), "hop": Vector2(118, 66)}
const OUT := [7.5, 20.5]         # when children are out
const APART := 230.0
const HANDS := 9                 # children out with a grown-up
const JOG := 46.0
const RUN := 62.0
const AWAY := 150.0              # how near a gun has to be
const REACH := Vector2(12.5, 0)  # where a child walks, from whose hand they hold
const TALL := 1.55               # their steps are this much shorter
const HOPS := [0, 0, 1, 0, 1, 0, 0]   # the chalk: 1 is two squares side by side
const SQUARE := 12.75

var games: Array = []            # {game, p, area, on, kids, ...}
var hands: Array = []            # {n (whose hand), kid, side}
var scare := 0.0

func _init(scene):
	super(scene)
	rng.seed = int(s.site.get("seed", 1)) ^ 0x51d3
	mix = Neighbours.mix(g, int(g.db.system_of(int(g.sites.planet_of(s.site)))))
	if s.outpost_day:
		_outpost()
	else:
		_city()

# ---------------------------------------------------------------- the places

func _city():
	var zones: Array = s.map.npc_zones.filter(func(z): return z.size.x > 100.0)
	if zones.is_empty():
		return
	zones.sort_custom(func(a, b): return (a as Rect2).get_center().distance_squared_to(s.map.focus) < (b as Rect2).get_center().distance_squared_to(s.map.focus))
	var many := CITY.size() if bool(s.map.get("whole", false)) else 6
	for i in range(many):
		var kind: String = CITY[i]
		for _try in range(60):
			var z: Rect2 = zones[mini(int(pow(rng.randf(), 1.3) * zones.size()), zones.size() - 1)]      # more of it in the middle of town
			var p := z.position + Vector2(rng.randf() * z.size.x, rng.randf() * z.size.y)
			if _room(p, GAMES[kind] if GAMES.has(kind) else KINDS[kind][2]):
				if GAMES.has(kind):
					_game(kind, p)
				else:
					_place(kind, p)
				break
	for e in list:                   # two or three sit down in front of the music
		if str(e.kind) == "music":
			var q := rng.randi() % 100000
			for i in range(2 + rng.randi() % 2):
				var o: Vector2 = [Vector2(-14, 32), Vector2(9, 35), Vector2(-1, 42)][i]
				var n := _person(e, Folk.child(q, i), o, (Vector2(0, -14) - o).angle(), "child")
				n["claps"] = i == 1
	for n in s.npcs:                 # who stands in the middle of one of them moves on
		if taken(n.p) and n.has("zone"):
			Circle.leave(n)
			for _try in range(12):
				var z: Rect2 = n.zone
				var p := z.position + Vector2(rng.randf() * z.size.x, rng.randf() * z.size.y)
				if not s.blocked(p, 6.0) and not taken(p):
					n.p = p
					n.to = p
					break
	var from: Array = s.npcs.filter(func(n): return str(n.model) == "folk" and n.has("zone") and not n.has("rt") and not n.has("dog") and not n.has("regular") and not n.has("face_id") and str(n.folk.job) != "officer" and not n.has("bag"))
	for i in range(mini(HANDS if many > 6 else 2, from.size())):
		var n: Dictionary = from.pop_at(rng.randi() % from.size())
		n["child"] = true
		var c := _child(rng.randi() % 100000)
		c.p = n.p + REACH
		hands.append({"n": n, "kid": c, "side": 1.0 if i % 2 else -1.0})

func _outpost():
	if s.day.squares.is_empty():
		return
	var by: Vector2 = s.day.squares[-1]          # the middle of town
	for kind in TOWN:
		for i in range(160):
			var p: Vector2 = by + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 80.0 + i * 3.0)
			if _room(p, (KINDS[kind][2] as Vector2) * 0.8) and not s.day.way(by, p).is_empty():
				_place(kind, p)
				break

func _place(kind: String, p: Vector2):
	var e := add(kind, p)
	if bool(KINDS[kind][3]):
		s.solids.append_array(solids(e))
		if s.outpost_day:            # those with a routine walk round it
			for x in range(-1, 2):
				s.day.grid.set_point_solid(s.day.Gen.tile_of(p + Vector2(x * 20.0, 0)))

## Is p in the middle of something here? Nobody strolls to a stop there.
func taken(p: Vector2) -> bool:
	for e in list + games:
		if _patch(e).has_point(p):
			return true
	return false

func _patch(e: Dictionary) -> Rect2:
	var size: Vector2 = GAMES[e.game] if e.has("game") else KINDS[e.kind][2]
	return Rect2((e.p as Vector2) - size * 0.5, size)

## Clear level ground with a way past it, away from doors, your ship, trains and one another.
func _room(p: Vector2, size: Vector2) -> bool:
	for e in list + games:
		if (e.p as Vector2).distance_to(p) < APART:
			return false
	if p.distance_to(s.map.spawn) < 130.0 or p.distance_to(s.ramp_p) < 130.0 or p.distance_to(s.ship_pad.c) < s.ship_len * 0.5 + 60.0:
		return false
	if s.map.pads.any(func(q): return Rect2(Vector2(q.r.position) * s.T, Vector2(q.r.size) * s.T).grow(s.T).intersects(Rect2(p - size * 0.5, size))):
		return false
	if s.map.has("train_y") and absf(p.y - float(s.map.train_y)) < size.y * 0.5 + 70.0:      # never on the rails
		return false
	for d in s.map.get("stops", {}):
		if (s.map.stops[d] as Vector2).distance_to(p) < 150.0:
			return false
	if s.day != null and s.day.get("shops") is Array:
		for x in s.day.shops:
			if absf(x.door.x - p.x) < size.x * 0.5 + 16.0 and p.y - x.door.y > -20.0 and p.y - x.door.y < size.y * 0.5 + 26.0:
				return false
	if s.map.get("stores", []).any(func(q): return (q.r as Rect2).grow(20.0).intersects(Rect2(p - size * 0.5, size))):      # nor in a big shop
		return false
	if s.outpost_day:
		for q in s.day.spots + s.day.goods + s.day.drops:
			if Rect2(p - size * 0.5, size).grow(8.0).has_point(q.p if q is Dictionary else q):
				return false
	var l: float = s.ground_lift(p)
	for x in range(-int(size.x * 0.5), int(size.x * 0.5) + 1, 10):
		for y in range(-int(size.y * 0.5), int(size.y * 0.5) + 1, 10):
			var q := p + Vector2(x, y)
			if s.blocked(q, 6.0) or absf(s.ground_lift(q) - l) > 0.5 or not s.step_ok(q, q, 6.0):
				return false
	# nothing tall stands before it
	return not s.props.any(func(pr): return absf((pr[1] as Vector2).x - p.x) < size.x * 0.5 + 24.0 and (pr[1] as Vector2).y > p.y and (pr[1] as Vector2).y - p.y < size.y * 0.5 + 70.0)

# ---------------------------------------------------------------- the children

func _child(seed_: int, nr := 0) -> Dictionary:
	return {"folk": Folk.child(seed_, nr), "p": Vector2.ZERO, "face": rng.randf() * TAU, "walk": 0.0, "moving": false, "arms": "", "legs": "", "z": 0.0, "dip": 0.0, "turn": 0.0, "t": 0.0, "hi": 0.0, "to": Vector2.INF}

func _game(kind: String, p: Vector2):
	var size: Vector2 = GAMES[kind]
	var e := {"game": kind, "p": p, "area": Rect2(p - size * 0.5, size), "on": child_hour(), "kids": [], "t": 0.0}
	var q := rng.randi() % 100000
	for i in range(3 if kind != "tag" else 4):
		e.kids.append(_child(q, i))
	games.append(e)
	_line_up(e)

func _line_up(e: Dictionary):
	for i in range(e.kids.size()):
		var c: Dictionary = e.kids[i]
		c.to = Vector2.INF
		match str(e.game):
			"ball":
				c["home"] = e.p + [Vector2(-46, 4), Vector2(44, -12), Vector2(6, 26)][i]
			"tag":
				c["home"] = e.p + [Vector2(-50, -16), Vector2(38, 20), Vector2(54, -20), Vector2(-20, 24)][i]
			"hop":
				c["home"] = e.p + Vector2(-SQUARE * 4.3 - i * 13.0 + 6.0, 14.0 * i)
		c.p = c.home
	match str(e.game):
		"ball":
			e["ball"] = {"p": e.kids[0].p + Vector2(9, 0), "z": 0.0, "from": Vector2.ZERO, "to": Vector2.ZERO, "t": 0.0, "dur": 0.0, "high": 0.0, "roll": 0.0}
			e["who"] = 0
			e["hold"] = 0.6
		"tag":
			e["it"] = 0
			e["hold"] = 1.0
		"hop":
			e["who"] = 0
			e["u"] = 0.0

static func _out(h: float) -> bool:
	return Routines.within(h, OUT[0], OUT[1])

func child_hour() -> bool:
	return _out(hour())

func settle():
	super()
	for e in games:
		e.on = child_hour()
		_line_up(e)

func about(q: Dictionary) -> bool:
	return bool(q.get("on", true)) and not bool(q.n.get("abed", false))

func step(dt: float):
	var due := tick - dt <= 0.0
	super(dt)
	if dt <= 0.0 or s.outpost_day:
		return
	dt = minf(dt, 0.1)
	scare = 3.0 if s.in_stance() else maxf(0.0, scare - dt)
	if due:
		for e in games:
			if bool(e.on) != child_hour() and not seen(e, 110.0):
				e.on = child_hour()
				_line_up(e)
		for q in hands:
			if bool(q.get("on", true)) != child_hour() and not seen(q.kid, 40.0):
				q["on"] = child_hour()
	for e in games:
		if bool(e.on) and seen(e, 160.0):
			_step_game(e, dt)
	for q in hands:
		if about(q) and seen(q.kid, 120.0):
			_step_hand(q, dt)
		elif about(q):
			q.kid.p = q.n.p + REACH

func _step_game(e: Dictionary, dt: float):
	var you: Vector2 = s.player.p
	for c in e.kids:
		c.moving = false
		c.arms = ""
		c.legs = ""
		c.z = 0.0
		c.dip = 0.0
		c.turn = 0.0
	if scare > 0.0 and you.distance_to(e.p) < AWAY + 60.0:
		for c in e.kids:
			var off: Vector2 = c.p - you
			if off.length() < AWAY:
				_go(c, c.p + off.normalized() * 30.0, RUN * 1.25, dt)
			else:
				c.face = Gait.turn(float(c.face), (-off).angle(), dt, 6.0)
		e["fled"] = true
		return
	if e.get("fled", false):         # back to where they were
		var home := true
		for c in e.kids:
			home = _go(c, c.home, JOG, dt) and home
			if not bool(c.moving) and (c.p as Vector2).distance_to(c.home) > 6.0 and not seen(c, 20.0):
				c.p = c.home
		if home:
			e.fled = false
			_line_up(e)
		return
	match str(e.game):
		"ball":
			_ball(e, dt)
		"tag":
			_tag(e, dt)
		"hop":
			_hop(e, dt)
	for c in e.kids:                 # a wave for you, now and then
		c.t = float(c.t) - dt
		if not bool(c.moving) and str(c.arms) == "" and str(c.legs) == "" and (c.p as Vector2).distance_to(you) < 62.0:
			if float(c.t) < -9.0:
				c.t = 1.6
			c.turn = Folk.toward(c.p, float(c.face), you)
			if float(c.t) > 0.0:
				c.arms = "wave%d" % (int(float(c.t) * 6.0) % 2)

## One step towards a place; true when they are there.
func _go(c: Dictionary, to: Vector2, pace: float, dt: float) -> bool:
	var d: Vector2 = to - c.p
	if d.length() <= maxf(1.5, pace * dt):
		return true
	var np: Vector2 = s.move(c.p, d.normalized() * pace * dt, 4.0)
	var gone := np.distance_to(c.p)
	c.moving = gone > 0.01
	c.walk = float(c.walk) + gone * TALL
	c.face = Gait.turn(float(c.face), d.angle(), dt, 12.0)
	c.p = np
	return false

func _in_area(e: Dictionary, p: Vector2) -> Vector2:
	return p.clamp(e.area.position + Vector2(8, 8), e.area.end - Vector2(8, 8))

# ----- ball

func _kick(e: Dictionary, to: Vector2, high: float):
	var b: Dictionary = e.ball
	b.from = b.p
	b.to = to
	b.t = 0.0
	b.high = high
	b.dur = clampf(b.from.distance_to(to) / 85.0, 0.35, 1.3)

func _ball(e: Dictionary, dt: float):
	var b: Dictionary = e.ball
	if float(b.dur) > 0.0:
		b.t = minf(float(b.t) + dt / float(b.dur), 1.0)
		var u := float(b.t)
		b.p = (b.from as Vector2).lerp(b.to, 1.0 - pow(1.0 - u, 1.5))
		b.z = absf(sin(minf(u * 1.35, 1.0) * PI)) * float(b.high) + (absf(sin((u - 0.74) / 0.26 * PI)) * float(b.high) * 0.25 if u > 0.74 else 0.0)
		b.roll = float(b.roll) + dt * 14.0
		if u >= 1.0:
			b.dur = 0.0
			b.z = 0.0
	# a ball at your feet: you pass it back
	var off: Vector2 = b.p - s.player.p
	if off.length() < 11.0 and float(b.z) < 9.0 and bool(s.player.get("moving", false)) and float(b.get("yours", 0.0)) <= 0.0:
		var to := _in_area(e, b.p + (off.normalized() if off != Vector2.ZERO else Vector2.RIGHT) * 70.0)
		b["yours"] = 0.8
		_kick(e, to, 5.0)
		e.who = _nearest(e, to)
		e.hold = 0.35
	b["yours"] = maxf(0.0, float(b.get("yours", 0.0)) - dt)
	for i in range(e.kids.size()):
		var c: Dictionary = e.kids[i]
		if i == int(e.who):
			if float(b.dur) > 0.0 and float(b.t) < 0.35:
				c.face = Gait.turn(float(c.face), ((b.p as Vector2) - c.p).angle(), dt, 10.0)
				continue
			var goal: Vector2 = b.to if float(b.dur) > 0.0 else b.p
			if (c.p as Vector2).distance_to(goal) > 9.5:
				_go(c, goal, RUN, dt)
				continue
			if float(b.dur) > 0.0:
				continue
			e.hold = float(e.hold) - dt
			var next: int = (i + 1 + int(Folk.dice(c.folk, int(s.t)) > 0.5)) % e.kids.size()
			var mate: Dictionary = e.kids[next]
			c.face = Gait.turn(float(c.face), ((mate.p as Vector2) - c.p).angle(), dt, 10.0)
			if float(e.hold) < 0.16:
				c.legs = "kick"
				c.arms = "hup"
			if float(e.hold) <= 0.0:
				_kick(e, _in_area(e, mate.p + Vector2(rng.randf_range(-20, 20), rng.randf_range(-13, 13))), rng.randf_range(4.0, 17.0))
				e.who = next
				e.hold = rng.randf_range(0.35, 0.9)
				c["cool"] = 0.25
			continue
		if float(c.get("cool", 0.0)) > 0.0:      # the foot is still up
			c.cool = float(c.cool) - dt
			c.legs = "kick"
			c.arms = "hup"
			continue
		if _go(c, c.home, JOG, dt):
			c.face = Gait.turn(float(c.face), ((b.p as Vector2) - c.p).angle(), dt, 8.0)
			if float(b.z) > 10.0 and Folk.dice(c.folk, int(s.t * 0.4)) < 0.4:
				c.arms = "cheer"

func _nearest(e: Dictionary, p: Vector2) -> int:
	var best := 0
	for i in range(e.kids.size()):
		if (e.kids[i].p as Vector2).distance_squared_to(p) < (e.kids[best].p as Vector2).distance_squared_to(p):
			best = i
	return best

# ----- tag

func _tag(e: Dictionary, dt: float):
	var it: Dictionary = e.kids[int(e.it)]
	e.hold = float(e.hold) - dt
	var best := -1
	var bd := INF
	for i in range(e.kids.size()):
		if i == int(e.it):
			continue
		var c: Dictionary = e.kids[i]
		var d: float = (c.p as Vector2).distance_to(it.p) + (60.0 if i == int(e.get("last", -1)) else 0.0)
		if d < bd:
			bd = d
			best = i
		if (c.p as Vector2).distance_to(it.p) < 52.0 or (c.to != Vector2.INF and (c.p as Vector2).distance_to(c.to) > 5.0):
			if c.to == Vector2.INF or (c.p as Vector2).distance_to(c.to) < 6.0:
				c.to = _flee(e, c.p, it.p)
			_go(c, c.to, 53.0, dt)
			if not bool(c.moving):
				c.to = Vector2.INF
		else:
			c.to = Vector2.INF
			c.face = Gait.turn(float(c.face), ((it.p as Vector2) - c.p).angle(), dt, 8.0)
			c.arms = "hup" if Folk.dice(c.folk, int(s.t * 0.7)) < 0.35 else ""
	if float(e.hold) > 0.0:              # caught: counts, then after them
		it.arms = "clap%d" % (int(s.t * 4.0) % 2)
		return
	_go(it, e.kids[best].p, RUN, dt)
	it.arms = "point" if fmod(s.t, 2.0) < 0.8 else ""
	if (it.p as Vector2).distance_to(e.kids[best].p) < 9.0:
		it.arms = "cheer"
		e["last"] = e.it
		e.it = best
		e.hold = 1.5

## The way out of a chase: far from whoever is after them, not past them.
func _flee(e: Dictionary, p: Vector2, from: Vector2) -> Vector2:
	var best := p
	var bw := -INF
	for _i in range(9):
		var a: Rect2 = e.area.grow(-8.0)
		var q := a.position + Vector2(rng.randf() * a.size.x, rng.randf() * a.size.y)
		var w := q.distance_to(from) - (90.0 if (q - p).dot(from - p) > 0.0 and p.distance_to(from) < 60.0 else 0.0) + minf(q.distance_to(p), 60.0) * 0.5
		if w > bw:
			bw = w
			best = q
	return best

# ----- hopscotch

func _hop(e: Dictionary, dt: float):
	var start: Vector2 = e.p - Vector2(SQUARE * 4.3, 0)
	for i in range(e.kids.size()):
		var c: Dictionary = e.kids[i]
		var at := posmod(i - int(e.who), e.kids.size())        # 0 hops, the others wait their turn
		if at > 0:
			if _go(c, start + Vector2(-13.0 * (at - 1), 13.0 * at), JOG, dt):
				var hopping: Dictionary = e.kids[int(e.who)]
				c.face = Gait.turn(float(c.face), ((hopping.p as Vector2) - c.p).angle(), dt, 8.0)
				c.arms = "clap%d" % (int(s.t * 5.0 + i) % 2) if float(e.u) > float(HOPS.size()) - 0.6 else ""
			continue
		if float(e.u) <= 0.0:
			if _go(c, start, JOG, dt):
				c.face = Gait.turn(float(c.face), 0.0, dt, 10.0)
				e.t = float(e.t) + dt
				if float(e.t) > 0.9:
					e.u = 0.001
					e.t = 0.0
			continue
		if float(e.u) < HOPS.size():
			e.u = float(e.u) + dt / 0.46
			var u := minf(float(e.u), HOPS.size())
			var k := mini(int(u), HOPS.size() - 1)
			var f := smoothstep(0.0, 0.7, u - k)
			c.p = start + Vector2((k + f) * SQUARE + 1.0, 0)
			c.face = 0.0
			c.z = sin(clampf((u - k) / 0.7, 0.0, 1.0) * PI) * 5.5
			c.arms = "hup"
			c.legs = "hop" if HOPS[k] == 0 or f < 0.8 else ""
			continue
		# turns round, arms up, and walks back past the others
		e.t = float(e.t) + dt
		c.face = Gait.turn(float(c.face), PI * 0.5, dt, 8.0)
		c.arms = "cheer"
		if float(e.t) > 1.1:
			e.t = 0.0
			e.u = 0.0
			e.who = (int(e.who) + 1) % e.kids.size()

# ----- hand in hand

func _step_hand(q: Dictionary, dt: float):
	var c: Dictionary = q.kid
	var n: Dictionary = q.n
	var face := float(n.face)
	var side := float(q.side)
	var to: Vector2 = n.p + Vector2(REACH.x * side, 0).rotated(face + PI * 0.5)
	if s.blocked(to, 4.0) or absf(s.ground_lift(to) - s.ground_lift(n.p)) > 2.0:
		var over: Vector2 = n.p - Vector2(REACH.x * side, 0).rotated(face + PI * 0.5)
		if not s.blocked(over, 4.0) and absf(s.ground_lift(over) - s.ground_lift(n.p)) < 2.0:
			q.side = -side           # to the other hand
		to = over
	c.moving = false
	c.legs = ""
	c.z = 0.0
	var gap := (c.p as Vector2).distance_to(to)
	if gap > 90.0:
		c.p = to
	elif gap > (0.4 if bool(n.moving) else 1.5):
		var np: Vector2 = (c.p as Vector2).move_toward(to, (34.0 + gap * 5.0) * dt)
		c.walk = float(c.walk) + np.distance_to(c.p) * TALL
		c.p = np
		c.moving = true
	c.face = Gait.turn(float(c.face), face, dt, 9.0)
	q["still"] = 0.0 if bool(n.moving) else float(q.get("still", 0.0)) + dt
	# the grown-up's hands are busy talking: they wait, look about, and hop on the spot
	c["held"] = bool(n.moving) or float(q.still) < 0.6
	c.arms = ("hold1" if side > 0.0 else "hold0") if gap < 6.0 and c.held else ""
	c.turn = 0.0 if bool(n.moving) else Folk.glance(c.folk, s.t)
	if float(q.still) > 6.0 and fmod(float(s.t) + float(c.folk.seed % 50), 11.0) < 2.4:
		var h := fmod(float(s.t), 0.5) / 0.5
		c.z = sin(h * PI) * 3.2
		c.legs = "hop"
		c.arms = "hup"
	elif float(q.still) > 2.0 and (c.p as Vector2).distance_to(s.player.p) < 60.0:
		c.turn = Folk.toward(c.p, float(c.face), s.player.p)
		if fmod(float(s.t) + float(c.folk.seed % 50), 9.0) < 1.6:
			c.arms = "wave%d" % (int(float(s.t) * 6.0) % 2)

# ------------------------------------------------------- the children listening

func _play(e: Dictionary, t: float, dt: float):
	super(e, t, dt)
	for n in e.cast:
		if str(n.part) != "child":
			continue
		n["gone"] = not child_hour() or scare > 0.0 and (s.player.p as Vector2).distance_to(n.p) < AWAY + 60.0
		n.legs = "sit"
		n.arms = "clap%d" % (int(t * 6.8) % 2) if thanks(t) or bool(n.claps) and fmod(t, 9.0) < 5.0 else ""
		n.turn = 0.22 * sin(t * 1.7)
		if not bool(n.claps) and fmod(t, 12.0) > 7.0 and not thanks(t):       # up and dancing
			n.legs = "" if fmod(t, 0.8) < 0.4 else "hop"
			n.arms = "cheer" if fmod(t, 0.8) < 0.4 else "hup"
			n.z = absf(sin(t / 0.4 * PI)) * 2.4

func lift(p: Vector2) -> float:
	return s.ground_lift(p)

func seen(e: Dictionary, r: float) -> bool:
	return s.visible_at(e.p, r)

func person(v, n: Dictionary):
	if not bool(n.get("gone", false)):
		super(v, n)

func draw(v):
	super(v)
	if s.outpost_day:
		return
	for e in games:
		if str(e.game) == "hop" and seen(e, 80.0):               # chalk stays when they go in
			var p: Vector2 = e.p
			things["hop"] = true
			v.put("vx_pt_hop", p, 0.0, 1.0, Color(0, 0, 0, 1), lift(p), p.y - 40.0)
		if not bool(e.on) or not seen(e, 120.0):
			continue
		if e.has("ball"):
			var b: Dictionary = e.ball
			thing(v, "ball_%d" % (int(b.roll) % 2), b.p, float(b.roll) * 0.3, float(b.z))
		for c in e.kids:
			person(v, c)
	for q in hands:
		if about(q) and seen(q.kid, 30.0):
			person(v, q.kid)

func shade(blob: Callable):
	super(blob)
	if s.outpost_day:
		return
	for e in games:
		if bool(e.on) and seen(e, 120.0):
			for c in e.kids:
				blob.call(c.p, 8.0)
			if e.has("ball"):
				blob.call(e.ball.p, 4.0)
	for q in hands:
		if about(q) and seen(q.kid, 20.0):
			blob.call(q.kid.p, 8.0)
