extends RefCounted
## The Moon worm: how it hunts you through its tunnels and how it fights
## round the crystal it lives on. deep/deep.gd has the ship, the rock and your
## tries; trail.gd how its body follows its head; moon_body.gd draws it.
## Positions count from the crystal, world units; heights from your plane.
##
## A Souls fight: it plays orders (SEQS), a few moves strung together that
## never change, and every order ends with it open. A dash through a blow
## costs nothing and makes your shots bite harder for a while (EDGE_*).
## Its health is in the bands of light along it: nine of them are swollen and
## can be shot out, one by one, whenever you can reach them. While it is open
## they take far more. The rest of it is hide.

const Body := preload("res://src/galaxy/deep/moon_body.gd")
const Trail := preload("res://src/galaxy/deep/trail.gd")
const Worm := preload("res://src/planets/giants/worm_body.gd")
const Energy := preload("res://src/art/energy.gd")

const NAME := "THE MOON WORM"
const PINK := Color(1.0, 0.30, 0.55)
const BLUE := Color(0.35, 0.72, 1.0)
const COL := PINK
const DEATH := ["THE MOON WORM IS DEAD", "The crystal is lighting up again"]
const RISE := [[], ["IT IS HURT", "It breathes in now, and rings you round"], ["IT IS STARVING", "It will eat the crystal to live: make it let go"]]
const WAY_IN := "Follow the split down. Something lives at the end of it"
const BLOWS := {"lunge": "head", "bite": "head", "inhale": "maw"}     # which blow a move strikes with
const R := 66.0                   # its body
const REACH := R + 11.0           # ... and how near it your hull gets
const CORE := 104.0               # the crystal's foot, at your height
const LUNGE := 1500.0
const DEEP := 2500.0              # how fast it goes where you can't see it
const BEHIND := 170.0             # how far behind a mouth it waits
const EDGE_T := 2.0
const EDGE_K := 1.35
const CLUSTERS := [2, 6, 10, 15, 20, 25, 30, 35, 40]     # the first of each pair of swollen bands
const BAND := 0.082               # what one of those holds, of all it has
const BURST := 0.03               # and what losing it costs besides
const HIDE := 0.05                # of a shot that lands on hide
const CLENCH := 0.7               # on a band while it is not open
const OPEN := 1.6                 # and while it is
const THROAT := 1.5
const CHOKE := 0.035              # what it takes to choke it, of all it has
const GRIP := 0.075               # and to shake it off the crystal
const HEAL := 0.011               # it wins back a second, eating
const PHASES := [1.0, 0.66, 0.33]

## The orders, a list a stage. A move is a name, or [name, how many seconds of
## warning]. The last one leaves it open.
const SEQS := [
	[["lunge", "lunge", "stuck"], ["spit", "bite"], ["lunge", "spit", "stuck"], ["bite", ["lunge", 0.8], "stuck"]],
	[["noose", "lunge", "inhale"], ["scream", "bite"], ["fall", "lunge", ["stuck", 0.8]], ["spit", "inhale"], ["noose", "scream", "stuck"]],
	[["coil"], [["lunge", 0.7], ["lunge", 0.6], ["lunge", 0.55], ["stuck", 0.7]], ["fall", "noose", "inhale"], ["scream", ["lunge", 0.6], ["lunge", 0.55], "bite"], ["fall", "coil"]],
]
## What to learn, once each, while it is happening.
const HINTS := {
	"lunge": "Its glow shows which hole, and the light on the floor which way: get off the line",
	"spit": "Fly through the gaps between the rocks",
	"bite": "It draws back before it strikes: dash as it comes",
	"inhale": "Boost away from its mouth, or put shots down its throat until it chokes",
	"noose": "It is closing a ring round you: get out through the gap behind its tail",
	"scream": "The crystal shows where the ring will be broken: be there",
	"fall": "Watch the marks: that is where the rock comes down",
	"coil": "It is eating the crystal to heal: shoot its bands until it lets go",
}

var d                             # deep.gd
var g
var h                             # hollow.gd
var body: Trail
var rng := RandomNumberGenerator.new()
var t := 0.0
var stage := "tunnel"             # tunnel, fight, dying, dead
var hp := 1.0
var top := 1.0
var pools: Array = []             # what is left in each of its nine bands
var targets: Array = []           # ... and what your guns see of them (warships)
var throat: Dictionary = {}
var p := 0                        # which stage of the fight, 0 to 2
var seq: Array = []
var si := 0
var last := -1
var move := ""                    # what it is doing, how far in, and for how long
var ms := 0
var mt := 0.0
var tell := 1.1
var breathe := 1.5
var open_t := 0.0                 # seconds it still lies open
var gape := 0.0                   # its mouth, 0 to 1 (eased)
var gape_to := 0.0
var crown := 0.0
var crown_to := 0.0
var flash := 0.0
var hot := {}                     # length: 0..1, just hit
var lit := 1.0
var a := 0                        # the hole it comes out of, and the one it leaves by
var b := 0
var aim := Vector2.ZERO
var lane: Array = []              # the line it is about to take: [from, to, 0..1 how sure]
var told := {}
var hinted := {}
var edge := 0.0
var speed := 0.0
var rocks: Array = []             # {p, v, z, vz, r, k, a, w, t}: thrown and falling rock
var marks: Array = []             # {p, r, t, of}: where some is about to land
var rings: Array = []             # {r, gaps [angles]}: its scream, coming back off the crystal
var spokes: Array = []            # [angle, 0..1]: where a ring will be broken
var fed := 0.0                    # how much of the crystal it has eaten
var grip := 0.0
var choke := 0.0
var neck_v := Vector3.ZERO
var neck_to := Vector3.ZERO
var out := 0.0
var cross := 0                    # how many times it has crossed your way in
var tension := 0.0
var shake := 0.0
var trace: Array = []             # tests: every move, as it begins

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 90210
	body = Trail.new()
	# asleep in the rock, off the end of its first tunnel
	var q: Array = []
	for i in range(26):
		q.append(Vector3(-3100.0 - i * 100.0, 270.0, 0))
	body.lay(q)
	body.made()

## The fight's size, from the guns it is fought with.
func size_up(tier: int):
	var dps: float = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 44.0 * sqrt(dps * normal)
	hp = top
	pools = []
	for i in range(CLUSTERS.size()):
		pools.append(top * BAND)

# what deep.gd asks of any beast that lives in one of its places

## How many places on it your guns can lock on to, their names and what is left.
func spots() -> int:
	return CLUSTERS.size() + 1

func armed(i: int, s: Dictionary):
	if i < CLUSTERS.size():
		targets.append(s)
	else:
		throat = s

func spot_name(i: int) -> String:
	return "OPEN MAW" if i >= CLUSTERS.size() else "BAND OF LIGHT"

func spot_left(i: int) -> float:
	return frac() if i >= CLUSTERS.size() or pools.is_empty() else clampf(float(pools[i]) / maxf(1.0, top * BAND), 0.0, 1.0)

func spot_hit(i: int, amt: float):
	if i < CLUSTERS.size():
		wound(i, amt)
	else:
		shot(-1, amt * 2.2)          # a missile down its throat

func dots() -> Array:
	return range(pools.size()).map(func(i): return spot_left(i))

## Still on the way to it: nothing to fight yet, and walls on both sides.
func on_way() -> bool:
	return stage == "tunnel"

func tender(k: int) -> bool:
	return k == -1 or cluster(k) >= 0

func blocks(q: Vector2) -> bool:
	return stage != "tunnel" and q.length() < CORE * 0.7

func back_at() -> Vector2:
	return Vector2(-344, 264)

## Where rock came down behind you, or INF.
func door() -> Vector2:
	return Vector2(-430, 330) if stage != "tunnel" else Vector2.INF

func gone_out(m: Vector2) -> bool:
	return stage == "tunnel" and m.y > 1180.0

func bright() -> float:
	return 1.0 - 0.45 * fed if stage != "dead" else 1.35

func eye() -> Vector2:
	return Vector2.INF

func frac() -> float:
	return clampf(hp / maxf(top, 1.0), 0.0, 1.0)

func broken() -> Dictionary:
	var o := {}
	for i in range(CLUSTERS.size()):
		if i < pools.size() and float(pools[i]) <= 0.0:
			o[int(CLUSTERS[i])] = true
			o[int(CLUSTERS[i]) + 1] = true
	return o

func sore() -> Dictionary:
	var o := {}
	for i in range(pools.size()):
		if float(pools[i]) > 0.0:
			o[int(CLUSTERS[i])] = true
			o[int(CLUSTERS[i]) + 1] = true
	return o

func me() -> Vector2:
	return (g.S.player as Vector2) - h.at

func mouth(i: int) -> Vector2:
	return h.holes[i][0]

func way_in(i: int) -> Vector2:
	return h.holes[i][1]

static func v3(q: Vector2, z := 0.0) -> Vector3:
	return Vector3(q.x, q.y, z)

static func v2(q: Vector3) -> Vector2:
	return Vector2(q.x, q.y)

func once(k: String) -> bool:
	if told.has(k):
		return false
	told[k] = true
	return true

# ---------------------------------------------------------------- each step

func step(dt: float):
	t += dt
	flash = maxf(0.0, flash - dt * 5.0)
	edge = maxf(0.0, edge - dt)
	for k in hot.keys():
		hot[k] = float(hot[k]) - dt * 6.0
		if float(hot[k]) <= 0.0:
			hot.erase(k)
	gape = lerpf(gape, gape_to, minf(1.0, dt * 7.0))
	crown = lerpf(crown, crown_to, minf(1.0, dt * 6.0))
	shake = maxf(0.0, shake - dt)
	tension = move_toward(tension, 1.0 if stage == "fight" else 0.4 if speed > 200.0 else 0.0, dt * 0.6)
	match stage:
		"tunnel":
			_tunnel(dt)
		"fight":
			_fight(dt)
		"dying":
			_dying(dt)
	body.made()
	_rocks(dt)
	_rings(dt)
	if stage in ["tunnel", "fight"]:
		_touch()
	_targets()

func run(v: float, dt: float):
	speed = v
	body.go(v * dt)

# ------------------------------------------------------------ on your way in

## The three places it crosses the way: [tunnel, how far along the way, how
## far short of it you are when it comes].
const CROSS := [[0, Vector2(-1850, 150), 360.0], [0, Vector2(-1080, -60), 380.0], [1, Vector2(-1190, 660), 400.0]]

func _tunnel(dt: float):
	if me().distance_to(Vector2(-430, 330)) < 150.0:
		size_up(d.tier)
		begin()
		d.hint("Its light swells between the plates: that is where it can be hurt", "bands")
		if not g.smoke:
			g.zoom_target = 0.8
		return
	var at := float(h.along(me())[0])
	if move == "":
		if cross < CROSS.size() and at > float(h.along(CROSS[cross][1])[0]) - float(CROSS[cross][2]):
			_come(cross)
			cross += 1
		return
	mt += dt
	if move == "cross":
		var u := body.mark(v3(aim))
		if ms == 0:
			# it slows in the rock beside you, long enough to see its light come
			run(clampf((u - body.x - 330.0) * 3.2, 240.0, DEEP), dt)
			d.rumble(0.5)
			if mt > 0.9 and u - body.x < 420.0:
				ms = 1
				d.roar(1.0)
				gape_to = 0.6
		else:
			run(LUNGE, dt)
			if once("dust") and body.x > u - 60.0:
				d.burst(aim, 130.0)
				d.quake(9.0)
			if body.left() < 5.0:
				gape_to = 0.0
				speed = 0.0
				move = ""
				_shed(5)

func _come(i: int):
	var q: Array = h.d.bores[int(CROSS[i][0])]
	var pts: Array = []
	for e in q:
		pts.append(Vector3(float(e[0]), float(e[1]), 0))
	aim = CROSS[i][1]
	var k := 0
	var best := INF
	for j in range(pts.size()):
		if v2(pts[j]).distance_to(aim) < best:
			best = v2(pts[j]).distance_to(aim)
			k = j
	var from: Array = pts.slice(maxi(0, k - 3), k + 1)
	var to: Array = pts.slice(k + 1, k + 3)
	var dir := (pts[k] - pts[maxi(0, k - 1)] as Vector3).normalized()
	# it starts out of sight, however far it got last time
	var back: Array = []
	for j in range(30):
		back.append((from[0] as Vector3) - ((from[1] if from.size() > 1 else pts[k]) - from[0] as Vector3).normalized() * (40.0 + j * 100.0))
	if v2(body.head).distance_to(v2(back[0])) > 60.0:
		body.lay(back)
	var tail: Vector3 = to[-1] if not to.is_empty() else pts[k]
	var end: Vector3 = tail + dir * 200.0
	# then on, deep under the hollow, and out of sight
	body.send(from + to + [end + Vector3(0, 0, -200), end + dir * 900.0 + Vector3(0, 0, -900), end + dir * 2600.0 + Vector3(0, 0, -1500)])
	move = "cross"
	ms = 0
	mt = 0.0
	told = {}
	trace.append("cross")

## Rock it shook loose comes down ahead of you.
func _shed(n: int):
	var at := float(h.along(me())[0])
	for i in range(n):
		var k := clampi(int((at + 120.0 + i * 85.0) / h.WAY), 0, h.way.size() - 1)
		var q: Vector2 = h.way[k] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 48.0)
		mark(q, 40.0, 0.9 + i * 0.22)

## You are in the hollow: it comes round once, slowly, to look at you.
func begin():
	stage = "fight"
	move = "arrive"
	ms = 0
	mt = 0.0
	told = {}
	a = 3
	lane = []
	rocks = []
	marks = []
	var q: Array = []
	var o := v3(mouth(a)) - v3(way_in(a)) * 420.0
	for i in range(30):
		q.append(o - v3(way_in(a)) * i * 100.0)
	body.lay(q)
	body.send(_curl(a, 1, 330.0, 1.05))

# ------------------------------------------------------------------ the fight

func phase() -> int:
	return 2 if frac() <= PHASES[2] else 1 if frac() <= PHASES[1] else 0

func _fight(dt: float):
	mt += dt
	open_t = maxf(0.0, open_t - dt)
	if move == "":
		run(0.0, dt)
		breathe -= dt
		if breathe <= 0.0:
			_next()
		return
	call("_m_" + move, dt)

func _next():
	if si >= seq.size():
		var was := p
		p = maxi(p, phase())
		if p != was:
			d.stage_up(p)
		var L: Array = SEQS[p]
		var i := 0 if p != was else rng.randi() % L.size()
		if i == last and p == was:
			i = (i + 1) % L.size()
		last = i
		seq = L[i]
		si = 0
	var m = seq[si]
	si += 1
	start(str(m[0]) if m is Array else str(m), float(m[1]) if m is Array else 1.1 - 0.12 * p)

func start(what: String, warn := 1.0):
	move = what
	tell = warn
	ms = 0
	mt = 0.0
	told = {}
	choke = 0.0
	trace.append(what)
	gape_to = 0.0
	crown_to = 0.1
	if HINTS.has(what if what != "stuck" else "lunge") and not hinted.has(what if what != "stuck" else "lunge"):
		hinted[what if what != "stuck" else "lunge"] = true
		d.hint(str(HINTS[what if what != "stuck" else "lunge"]))

func done(rest := 0.35):
	move = ""
	lane = []
	spokes = []
	breathe = rest
	open_t = 0.0
	gape_to = 0.0
	crown_to = 0.05
	d.landed = {}

## Back to the beginning of an order: you were put down.
func again():
	_let_go()
	seq = []
	si = 0
	last = -1
	rocks = []
	marks = []
	rings = []
	spokes = []
	done(2.4)
	_dive()

## Its front comes back in, and it goes away under the rock.
func _let_go():
	if body.neck:
		body.neck = false
		body.back(260.0)

func _dive():
	var o := v2(body.head)
	var n := (o / (h.hall as Vector2)).normalized() if o.length() > 10.0 else Vector2.RIGHT
	body.send([v3(o + n * 500.0, -40), v3(o + n * 1500.0, -300), v3(o + n * 3200.0, -300)])
	move = "dive"
	ms = 0
	mt = 0.0

func _m_dive(dt: float):
	run(1700.0, dt)
	if body.left() < 10.0 or mt > 2.4:
		done(0.8)

## Round behind the rock from where it is to hole i, and up to just inside it.
func _round(i: int) -> Array:
	var from := v2(body.head)
	var e: Vector2 = (h.hall as Vector2) + Vector2(620, 620)
	var o := mouth(i) - way_in(i) * 620.0
	var a0 := (from / e).angle()
	var a1 := (o / e).angle()
	var da := wrapf(a1 - a0, -PI, PI)
	var out_: Array = []
	var n := int(absf(da) / 0.42)
	for k in range(1, n + 1):
		out_.append(v3(Vector2.from_angle(a0 + da * k / (n + 1)) * e, -30.0))
	out_.append(v3(o))
	out_.append(v3(mouth(i) - way_in(i) * BEHIND))
	return out_

## Out of hole i, once round the crystal r units off (turns of a circle), and
## out by the hole nearest to where that ends.
func _curl(i: int, way: int, r: float, turns: float, r2 := 0.0) -> Array:
	var out_: Array = [v3(mouth(i)), v3(mouth(i) + way_in(i) * 90.0)]
	var a0 := mouth(i).angle() + way * 0.55
	var n := int(turns * 12.0)
	for k in range(n + 1):
		var u := float(k) / n
		var q := Vector2.from_angle(a0 + way * turns * TAU * u) * (lerpf(r, r2, u) if r2 > 0.0 else r)
		out_.append(v3(Vector2(q.x * 1.12, q.y * 0.94), 16.0 * sin(u * 9.0)))
	var end := v2(out_[-1])
	var j := _hole(end + (end - v2(out_[-2])).normalized() * 420.0, i)
	b = j
	return out_ + _leave(j)

func _leave(j: int) -> Array:
	return [v3(mouth(j) + way_in(j) * 110.0), v3(mouth(j)), v3(mouth(j) - way_in(j) * 300.0), v3(mouth(j) - way_in(j) * 900.0)]

func _hole(q: Vector2, but := -1) -> int:
	var best := INF
	var o := 0
	for i in range(h.holes.size()):
		if i != but and mouth(i).distance_to(q) < best:
			best = mouth(i).distance_to(q)
			o = i
	return o

func _m_arrive(dt: float):
	if ms == 0:
		run(430.0 if mt < 5.0 else 900.0, dt)
		gape_to = 0.9 if mt > 1.6 and mt < 3.4 else 0.1
		crown_to = 1.0 if mt > 1.4 and mt < 3.8 else 0.2
		if mt > 1.7 and once("roar"):
			d.roar(1.4)
			d.title(NAME)
		if body.left() < 40.0:
			done(0.6)

# ----------------------------------------------------------------- the lunge

## Which hole: not under your nose, and one with a line that means something.
func _far_hole(least := 420.0) -> int:
	var L: Array = []
	for i in range(h.holes.size()):
		var q := mouth(i).distance_to(me())
		# not one its own body is still coming out of
		if q > least and i != b:
			L.append(i)
	return L[rng.randi() % L.size()] if not L.is_empty() else (b + 3) % h.holes.size()

func _come_up(dt: float) -> bool:
	# in the rock, on its way to hole a; it slows down before the mouth
	run(clampf(body.left() * 6.0, 300.0, DEEP), dt)
	return body.left() < 14.0

func _m_lunge(dt: float):
	match ms:
		0:
			a = _far_hole()
			body.send(_round(a))
			ms = 1
		1:
			if _come_up(dt):
				ms = 2
				mt = 0.0
				d.growl()
		2:
			run(0.0, dt)
			gape_to = 0.75
			_line(dt)
			if mt >= tell:
				ms = 3
				_launch(false)
		3:
			run(LUNGE, dt)
			_past()
			if body.left() < 700.0:
				d.passed("lunge")
				done(0.15 + 0.1 * (2 - p))

## The line it will take: it follows you until the last third of a second.
func _line(_dt: float):
	if mt < tell - 0.34 or lane.is_empty():
		var lead: Vector2 = (g.S.velocity as Vector2) * 0.28
		aim = (me() + lead)
		if aim.length() < CORE + R + 20.0:
			aim = aim.normalized() * (CORE + R + 20.0) if aim.length() > 1.0 else Vector2(0, 200)
	var o := mouth(a)
	var dir := (aim - o).normalized()
	lane = [o, o + dir * h.reach(o + way_in(a) * 60.0, dir), clampf(mt / tell, 0.0, 1.0)]
	d.rumble(0.35)

func _launch(stay: bool):
	var o := mouth(a)
	var dir := (aim - o).normalized()
	var end: Vector2 = o + dir * (h.reach(o + way_in(a) * 60.0, dir) + 50.0)
	lane = [o, end, 1.0]
	told = {}
	if stay:
		b = -1
		body.send([v3(o), v3(aim, 6), v3(end + dir * 34.0)])
	else:
		b = _hole(end, a)
		body.send([v3(o), v3(aim, 6), v3(aim.lerp(mouth(b), 0.6), 10)] + _leave(b))
	d.roar(0.8)
	d.quake(5.0)
	d.burst(o, 110.0)
	d.landed.erase("head")

func _past():
	if once("lane") :
		pass
	if body.x > 260.0 and mt > tell + 0.5:
		lane = []

func _m_stuck(dt: float):
	match ms:
		0, 1, 2:
			if ms == 2 and mt + dt >= tell:
				ms = 3
				run(0.0, dt)
				_launch(true)
				return
			_m_lunge(dt)
		3:
			run(LUNGE, dt)
			if mt > tell + 0.5:
				lane = []
			if body.left() < 4.0:
				d.passed("lunge")
				ms = 4
				mt = 0.0
				open_t = 4.4
				d.slam(v2(body.head))
				d.hint("It has run itself into the wall: shoot the swollen bands", "open")
				for i in range(4):
					mark(me() + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 260.0), 46.0, 1.0 + i * 0.3)
		4:
			run(0.0, dt)
			gape_to = 0.35
			if open_t <= 0.0:
				ms = 5
				mt = 0.0
				d.burst(v2(body.head), 120.0)
				var dir := (body.head - body.trail[2]).normalized()
				body.send([body.head + dir * 500.0, body.head + dir * 1900.0])
				d.growl()
		5:
			run(lerpf(200.0, 1300.0, clampf(mt / 0.7, 0.0, 1.0)), dt)
			if body.left() < 700.0:
				done(0.2)

# ------------------------------------------------------------ out of a hole

## Its front leaves the hole: `to` is where the head wants to be.
func _emerge():
	body.neck = true
	body.base = v3(way_in(a))
	body.tip = body.head + v3(way_in(a)) * 12.0
	body.look = v3(way_in(a))
	neck_v = Vector3.ZERO

const SNAP := 3400.0             # the fastest its head ever goes
func _neck(to: Vector3, look: Vector3, dt: float, stiff := 60.0, damp := 11.0):
	neck_to = to
	neck_v = (neck_v + ((to - body.tip) * stiff - neck_v * damp) * dt).limit_length(SNAP)
	body.tip += neck_v * dt
	body.look = body.look.slerp(look.normalized(), minf(1.0, dt * 9.0)) if body.look.dot(look.normalized()) > -0.95 else (body.look + Vector3(0.05, 0.05, 0)).normalized()

func _to_me(z := 0.0) -> Vector3:
	return (v3(me(), z) - body.tip).normalized()

## Where its head hangs when it waits, `l` out of the hole.
func _hang(l: float, z := 26.0) -> Vector3:
	var o := mouth(a)
	var dir := (way_in(a) * 1.3 + (me() - o).normalized()).normalized()
	return v3(o + dir * l + dir.orthogonal() * 18.0 * sin(t * 1.7), z + 9.0 * sin(t * 2.3))

func _near_hole() -> int:
	var L: Array = range(h.holes.size())
	L.sort_custom(func(i, j): return mouth(i).distance_to(me()) < mouth(j).distance_to(me()))
	return L[0] if mouth(L[0]).distance_to(me()) > 260.0 else L[1]

## The first part of every move it makes from a hole.
func _poke(dt: float, near := true) -> bool:
	match ms:
		0:
			a = _near_hole() if near else _far_hole(520.0)
			b = -1
			body.send(_round(a))
			ms = 1
		1:
			if _come_up(dt):
				ms = 2
				mt = 0.0
				d.growl()
		2:
			run(0.0, dt)
			d.rumble(0.3)
			if mt >= tell * 0.7:
				ms = 3
				mt = 0.0
				_emerge()
				d.burst(mouth(a), 90.0)
				d.quake(3.0)
				return true
	return ms >= 3

## ... and the last: back in, tail first, and away. true once it is gone.
func _sink(dt: float) -> bool:
	if body.neck:
		var o := body.head
		_neck(o, v3(way_in(a)), dt, 70.0, 13.0)
		gape_to = 0.0
		crown_to = 0.0
		if body.tip.distance_to(o) < 18.0:
			body.neck = false
			ms += 1
			mt = 0.0
		return false
	speed = 1100.0
	body.back(1100.0 * dt)
	return mt > 0.45

func _lie_open(sec: float, why: String):
	open_t = sec
	d.hint(why, "open")

func _m_bite(dt: float):
	if not _poke(dt):
		return
	var bites := 2 + (1 if p > 0 else 0)
	match ms:
		3:
			# up and back: the wind-up, a different length each time
			var n := int(told.get("n", 0))
			var wind: float = [0.85, 1.2, 0.72][n % 3]
			var u := clampf(mt / wind, 0.0, 1.0)
			var back := _hang(lerpf(210.0, 150.0, u), 40.0 + 34.0 * u)
			_neck(back, _to_me(), dt, 80.0, 13.0)
			gape_to = 0.35 + 0.65 * u
			crown_to = u
			if mt < wind - 0.26:
				aim = me() + (g.S.velocity as Vector2) * 0.16
				aim = mouth(a) + (aim - mouth(a)).limit_length(640.0)
			lane = [mouth(a) + (aim - mouth(a)).normalized() * 120.0, aim, u]
			if mt >= wind:
				ms = 4
				mt = 0.0
				d.landed.erase("head")
				d.roar(0.4)
		4:
			var dir := (v3(aim, 0) - v3(mouth(a))).normalized()
			_neck(v3(aim, 0) + dir * 40.0, dir, dt, 420.0, 26.0)
			gape_to = 1.0 if mt < 0.12 else 0.0
			lane = []
			if mt > 0.42:
				d.passed("bite")
				told["n"] = int(told.get("n", 0)) + 1
				mt = 0.0
				ms = 3 if int(told.n) < bites else 5
				if ms == 5:
					_lie_open(3.0, "Spent: its front lies there until it has its breath back")
		5:
			_neck(v3(aim.lerp(mouth(a), 0.35), -14.0 + 5.0 * sin(t * 6.0)), (body.look * Vector3(1, 1, 0)).normalized(), dt, 22.0, 8.0)
			gape_to = 0.45 + 0.2 * sin(t * 5.0)
			crown_to = 0.15
			if open_t <= 0.0:
				ms = 6
				mt = 0.0
		6, 7:
			if _sink(dt):
				done()

func _m_spit(dt: float):
	if not _poke(dt, false):
		return
	match ms:
		3:
			var u := fmod(mt, 0.95)
			var n := int(mt / 0.95)
			_neck(_hang(190.0 - 46.0 * smoothstep(0.35, 0.8, u) + (70.0 if u < 0.2 and n > 0 else 0.0), 20.0), _to_me(), dt, 95.0, 14.0)
			gape_to = 0.3 + 0.7 * smoothstep(0.3, 0.8, u)
			crown_to = 0.6
			if n > 0 and once("v%d" % n):
				_volley(n)
			if n >= 3 + (1 if p > 0 else 0) and u > 0.3:
				ms = 6
				mt = 0.0
		6, 7:
			if _sink(dt):
				done()

func _volley(n: int):
	var o := v2(body.tip) + v2(body.look) * 80.0
	var to := (me() - o).angle()
	var k := 6 + (n + p) % 2
	for i in range(k):
		var an := to + (i - (k - 1) * 0.5) * 0.3
		rocks.append({"p": o, "v": Vector2.from_angle(an) * (330.0 + 26.0 * p), "z": 4.0, "vz": 0.0, "r": 17.0, "k": 2 if i % 3 else 1, "a": rng.randf() * TAU, "w": rng.randf_range(-4.0, 4.0), "t": 0.0, "id": "spit%d" % n, "thrown": true})
	d.roar(0.25)
	d.quake(3.0)
	d.burst(o, 60.0)

## It breathes in, and everything goes to its mouth.
func _m_inhale(dt: float):
	if not _poke(dt, false):
		return
	match ms:
		3:
			_neck(_hang(215.0, 22.0), _to_me(), dt, 50.0, 11.0)
			gape_to = 0.5
			crown_to = clampf(mt / 0.7, 0.0, 1.0)
			if mt > 0.75:
				ms = 4
				mt = 0.0
				d.landed.erase("maw")
				d.roar(0.9)
		4:
			_neck(_hang(225.0, 14.0), _to_me(), dt, 40.0, 10.0)
			gape_to = 1.0
			crown_to = 1.1
			var o := v2(body.tip) + v2(body.look) * 60.0
			var to := o - me()
			var far := to.length()
			var pull: float = lerpf(0.95, 0.42, clampf((far - 120.0) / 900.0, 0.0, 1.0)) * float(g.ship.st.get("top", 250.0)) * smoothstep(0.0, 0.6, mt) * [0.9, 1.0, 1.08][p]
			d.drag = to.normalized() * pull
			d.rumble(0.7)
			_draw_in(o, dt)
			if far < 92.0 and d.blow(0.34, o, "maw", -to.normalized() * 620.0, "It swallowed you, and thought better of it"):
				mt = 9.0
			if choke >= top * CHOKE:
				d.drag = Vector2.ZERO
				ms = 5
				mt = 0.0
				d.passed("inhale")
				_lie_open(5.0, "It is choking: shoot down its throat")
				d.quake(10.0)
				g.blasts.shock(o + h.at, 260.0, 0.7, PINK)
				d.burst(o, 90.0)
				d.say("CHOKED", o)
			elif mt > 3.8:
				d.drag = Vector2.ZERO
				d.passed("inhale")
				ms = 6
				mt = 0.0
		5:
			var w := Vector2(sin(t * 7.0), cos(t * 5.3)) * 46.0
			_neck(v3(mouth(a) + way_in(a) * 280.0 + w, -6.0 + 20.0 * sin(t * 9.0)), v3(way_in(a) + Vector2(w.y, w.x) * 0.006), dt, 60.0, 9.0)
			gape_to = 0.75 + 0.25 * sin(t * 11.0)
			crown_to = 0.5 + 0.4 * sin(t * 8.0)
			if open_t <= 0.0:
				ms = 6
				mt = 0.0
		6, 7:
			d.drag = Vector2.ZERO
			if _sink(dt):
				done()

func _draw_in(o: Vector2, dt: float):
	told["dust"] = float(told.get("dust", 0.0)) - dt
	if float(told.dust) > 0.0:
		return
	told["dust"] = 0.055
	var q := o + v2(body.look).rotated(rng.randf_range(-0.75, 0.75)) * rng.randf_range(260.0, 620.0)
	if h.rock(q) < -10.0 and rocks.size() < 40:
		rocks.append({"p": q, "v": (o - q).normalized() * 260.0, "z": rng.randf_range(-20.0, 40.0), "vz": 0.0, "r": 0.0, "k": 3, "a": rng.randf() * TAU, "w": 6.0, "t": 0.0, "id": "dust", "to": o})

# ------------------------------------------------------- the ring, the scream

func _m_noose(dt: float):
	match ms:
		0:
			a = _far_hole(300.0)
			body.send(_round(a))
			ms = 1
		1:
			if _come_up(dt):
				ms = 2
				mt = 0.0
				d.growl()
				# a ring round where you are, as far as the walls let it
				var c := me()
				aim = Vector2(clampf(c.x, -330.0, 330.0), clampf(c.y, -190.0, 190.0))
				told["way"] = 1 if rng.randf() < 0.5 else -1
				told["a0"] = (mouth(a) - aim).angle() + int(told.way) * 0.35
		2:
			run(0.0, dt)
			gape_to = 0.5
			d.rumble(0.4)
			told["ring"] = clampf(mt / tell / 1.4, 0.0, 1.0)
			if mt >= tell * 1.4:
				ms = 3
				mt = 0.0
				var way := int(told.way)
				var a0 := float(told.a0)
				var pts: Array = [v3(mouth(a))]
				var turns := 1.55
				for k in range(int(turns * 14.0) + 1):
					var u := k / (turns * 14.0)
					var r := lerpf(372.0, 150.0, smoothstep(0.35, 1.0, u))
					pts.append(v3(aim + Vector2.from_angle(a0 + way * turns * TAU * u) * r * Vector2(1.06, 0.94), 8.0 * sin(k * 1.1)))
				b = _hole(v2(pts[-1]) + (v2(pts[-1]) - v2(pts[-2])).normalized() * 500.0, a)
				body.send(pts + _leave(b))
				d.roar(0.8)
				d.quake(5.0)
		3:
			run(1240.0, dt)
			told["ring"] = maxf(0.0, 1.0 - mt * 1.2)
			gape_to = 0.6
			if body.left() < 760.0:
				d.passed("noose")
				done(0.3)

func _m_scream(dt: float):
	if not _poke(dt, false):
		return
	match ms:
		3:
			_neck(_hang(200.0, 34.0), v3(-v2(body.tip)).normalized(), dt, 50.0, 11.0)
			var every := 1.75
			var n := int(mt / every)
			var u := fmod(mt, every)
			gape_to = 0.3 + 0.7 * smoothstep(0.5, 1.0, u)
			crown_to = smoothstep(0.4, 1.0, u)
			if n < 3:
				if once("g%d" % n):
					var g0 := me().angle() + rng.randf_range(0.45, 0.95) * (1.0 if rng.randf() < 0.5 else -1.0)
					told["gaps"] = [g0, g0 + PI + rng.randf_range(-0.4, 0.4)]
				spokes = []
				for q in told.gaps:
					spokes.append([float(q), smoothstep(0.0, 0.7, u)])
				if u > 1.25 and once("r%d" % n):
					rings.append({"r": CORE, "gaps": told.gaps.duplicate(), "id": "ring%d" % n})
					d.roar(0.7)
					d.quake(6.0)
					g.blasts.shock(h.at, 420.0, 0.8, PINK)
			else:
				spokes = []
				ms = 6
				mt = 0.0
		6, 7:
			if _sink(dt) and rings.is_empty():
				done()

const GAP_W := 0.42               # half of a gap, radians
func _rings(dt: float):
	var i := rings.size() - 1
	while i >= 0:
		var q: Dictionary = rings[i]
		q.r = float(q.r) + 330.0 * dt
		if float(q.r) > 940.0:
			rings.remove_at(i)
			i -= 1
			continue
		var m := me()
		if absf(m.length() - float(q.r)) < 17.0:
			var safe := false
			for o in q.gaps:
				safe = safe or absf(wrapf(m.angle() - float(o), -PI, PI)) < GAP_W
			if not safe:
				d.blow(0.2, Vector2.ZERO, str(q.id), m.normalized() * 260.0, "")
			elif not d.landed.has(str(q.id)):
				d.passed(str(q.id))
		i -= 1

# --------------------------------------------------------------- falling rock

func _m_fall(dt: float):
	if ms == 0:
		ms = 1
		a = _far_hole()
		b = -1
		var pts := _round(a)
		body.send(pts)
	run(clampf(body.left() * 5.0, 0.0, 1500.0), dt)
	d.rumble(1.0)
	d.quake(2.0)
	told["next"] = float(told.get("next", 0.2)) - dt
	if float(told.next) <= 0.0 and mt < 4.0:
		told["next"] = [0.4, 0.34, 0.28][p]
		var n := int(told.get("n", 0))
		told["n"] = n + 1
		var q := me() + (g.S.velocity as Vector2) * 0.8 if n % 2 == 0 else Vector2.from_angle(rng.randf() * TAU) * Vector2(640, 470) * sqrt(rng.randf())
		mark(q, 54.0 + 14.0 * rng.randf(), 1.15)
	if mt > 5.0:
		done(0.1)

func mark(q: Vector2, r: float, sec: float):
	q = h.clear(q, 30.0)[0]
	if q.length() < CORE + 20.0 and stage == "fight":
		q = q.normalized() * (CORE + 40.0) if q.length() > 1.0 else Vector2(CORE + 40.0, 0)
	marks.append({"p": q, "r": r, "t": sec, "of": sec, "k": rng.randi() % 2, "a": rng.randf() * TAU})

func _rocks(dt: float):
	# (you may go down in the middle of this, which clears both: again())
	var mk := marks
	var rk := rocks
	var i := mk.size() - 1
	while i >= 0:
		var m: Dictionary = mk[i]
		m.t = float(m.t) - dt
		if float(m.t) <= 0.0:
			mk.remove_at(i)
			d.burst(m.p, float(m.r) * 1.5)
			d.quake(2.5)
			if me().distance_to(m.p) < float(m.r) + 8.0:
				d.blow(0.17, m.p, "fall%d" % int(t * 5.0), (me() - (m.p as Vector2)).normalized() * 200.0, "")
			for j in range(3):
				var an := rng.randf() * TAU
				rk.append({"p": m.p, "v": Vector2.from_angle(an) * rng.randf_range(60.0, 170.0), "z": 6.0, "vz": rng.randf_range(80.0, 170.0), "r": 0.0, "k": 3, "a": an, "w": 7.0, "t": 0.0, "id": ""})
		i -= 1
	i = rk.size() - 1
	while i >= 0:
		var q: Dictionary = rk[i]
		q.t = float(q.t) + dt
		if q.has("to"):
			q.v = ((q.to as Vector2) - (q.p as Vector2)).normalized() * ((q.v as Vector2).length() + 760.0 * dt)
		q.p += (q.v as Vector2) * dt
		q.a = float(q.a) + float(q.w) * dt
		if not q.has("thrown") and not q.has("to"):
			q.vz = float(q.vz) - 260.0 * dt
		q.z = float(q.z) + float(q.vz) * dt
		var gone: bool = float(q.t) > 5.0 or float(q.z) < -130.0 or (q.has("to") and (q.p as Vector2).distance_to(q.to) < 40.0)
		if q.has("thrown"):
			if h.rock(q.p) > -8.0 or (q.p as Vector2).length() < CORE - 10.0:
				gone = true
				d.burst(q.p, 26.0)
			elif me().distance_to(q.p) < float(q.r) + 12.0:
				d.blow(0.13, q.p, str(q.id), (q.v as Vector2).normalized() * 160.0, "")
				gone = true
				d.burst(q.p, 30.0)
		if gone:
			rk.remove_at(i)
		i -= 1

# -------------------------------------------------------- eating the crystal

func _m_coil(dt: float):
	match ms:
		0:
			a = _far_hole(300.0)
			body.send(_round(a))
			ms = 1
		1:
			if _come_up(dt):
				ms = 2
				mt = 0.0
				var way := 1 if rng.randf() < 0.5 else -1
				var a0 := mouth(a).angle() + way * 0.5
				var pts: Array = [v3(mouth(a)), v3(mouth(a) + way_in(a) * 120.0)]
				for k in range(29):
					var u := k / 28.0
					var r := lerpf(262.0, 176.0, smoothstep(0.0, 0.75, u))
					pts.append(v3(Vector2.from_angle(a0 + way * 1.95 * TAU * u) * r, lerpf(-30.0, 118.0, smoothstep(0.3, 1.0, u))))
				body.send(pts)
				d.roar(0.8)
		2:
			run(1050.0, dt)
			gape_to = 0.5
			if body.left() < 6.0:
				ms = 3
				mt = 0.0
				grip = top * GRIP
				told = {}
		3:
			# wound round it, its head bowed into the crystal
			run(0.0, dt)
			if not body.neck:
				body.neck = true
				body.base = (body.head - body.trail[1]).normalized()
				body.tip = body.head + body.base * 14.0
				body.look = body.base
				neck_v = Vector3.ZERO
			var c := Vector3(0, 0, 84.0)
			var from := body.head
			_neck(from.lerp(c, 0.52) + Vector3(0, 0, 40.0 + 13.0 * sin(t * 7.0)), (c - body.tip + Vector3(0, 0, -30)).normalized(), dt, 60.0, 11.0)
			gape_to = 0.55 + 0.45 * sin(t * 7.0)
			crown_to = 0.7
			open_t = 0.2
			fed = minf(0.9, fed + dt * 0.028)
			hp = maxf(hp, minf(minf(top * PHASES[p], bound()), hp + top * HEAL * dt))
			var n := int(mt / 1.55)
			if n > 0 and once("s%d" % n):
				_shards(n)
			if grip <= 0.0:
				ms = 4
				mt = 0.0
				d.passed("coil")
				_lie_open(4.6, "It has let go: now")
				d.roar(1.2)
				d.quake(12.0)
				d.say("IT LETS GO", Vector2(0, -160))
				g.blasts.shock(h.at, 520.0, 0.9, BLUE)
			elif mt > 9.0:
				ms = 5
				mt = 0.0
		4:
			_neck(body.head + Vector3(0, 0, -120.0) + v3(v2(body.head).normalized() * 170.0), v3(v2(body.head).normalized()), dt, 26.0, 7.0)
			gape_to = 0.4 + 0.2 * sin(t * 6.0)
			crown_to = 0.1
			if open_t <= 0.0:
				ms = 5
				mt = 0.0
		5:
			if body.neck:
				# its head goes on from where it hangs
				var tip := body.tip
				body.neck = false
				body.trail = body.line.slice(1, body.KEEP)
				body.head = tip
				body.rest = tip.distance_to(body.trail[0])
				b = _hole(v2(tip) + v2(body.look) * 500.0)
				var side := v2(tip).normalized() * 300.0
				body.send([v3(side, 20)] + _leave(b))
			run(900.0, dt)
			gape_to = 0.1
			if body.left() < 500.0:
				done(0.3)

## The crystal cracks as it is eaten, and throws splinters.
func _shards(n: int):
	var k := 9
	for i in range(k):
		var an := TAU * i / k + n * 0.35
		rocks.append({"p": Vector2.from_angle(an) * 270.0, "v": Vector2.from_angle(an) * 270.0, "z": 4.0, "vz": 0.0, "r": 14.0, "k": 9, "a": an, "w": 0.0, "t": 0.0, "id": "shard%d" % n, "thrown": true})
	d.quake(4.0)
	g.blasts.shock(h.at, 300.0, 0.6, BLUE)

# --------------------------------------------------------------- its body, you

## It is a wall wherever it lies, and its head is a blow.
func _touch():
	var m := me()
	var L := body.line
	if L.size() < 4:
		return
	if d.gone():
		return
	# the head, from the lip back
	var look := body.look if body.neck else (L[0] - L[2]).normalized()
	var o := v2(L[0]) + v2(look) * 50.0
	if absf(L[0].z) < 95.0 and Geometry2D.get_closest_point_to_segment(m, v2(L[0]), o).distance_to(m) < REACH + 4.0:
		if speed > 500.0 and not body.neck or move == "bite" and ms == 4 and mt < 0.27:
			var side := v2(look).orthogonal() * signf((m - o).dot(v2(look).orthogonal()) + 0.001)
			d.blow(0.34 if not body.neck else 0.27, o, "head", side * 520.0 + v2(look) * 200.0, "")
	var near := INF
	var at := Vector2.ZERO
	for i in range(0, mini(L.size(), int(2300.0 / Trail.STEP))):
		var q := L[i]
		if absf(q.z) > 90.0:
			continue
		var e := (q.x - m.x) * (q.x - m.x) + (q.y - m.y) * (q.y - m.y)
		if e < near:
			near = e
			at = v2(q)
	near = sqrt(near)
	if near < REACH:
		var n := (m - at) / maxf(near, 0.01)
		d.shove(n * (REACH - near), n)
		if speed > 250.0:
			d.blow(0.07, at, "rub%d" % int(t * 1.6), n * 260.0, "")
	# the crystal in the middle is solid too
	if stage == "fight" and m.length() < CORE:
		d.shove(m.normalized() * (CORE - m.length()), m.normalized())

## Where on its body a shot at q lands: [length number, -1 its mouth, -2 it misses].
func struck(q: Vector2) -> int:
	var L := body.line
	if gape > 0.45 and not L.is_empty():
		var look := body.look if body.neck else (L[0] - L[mini(2, L.size() - 1)]).normalized()
		if (v2(L[0]) + v2(look) * 62.0).distance_to(q) < 44.0:
			return -1
	var best := (R * 0.9) * (R * 0.9)
	var k := -2
	var l := 0.0
	var on := 0.0
	for i in range(L.size()):
		if i > 0:
			l += L[i - 1].distance_to(L[i])
		if l > Body.along(Body.LONG):
			break
		if absf(L[i].z) > 100.0:
			continue
		var e := (L[i].x - q.x) * (L[i].x - q.x) + (L[i].y - q.y) * (L[i].y - q.y)
		if e < best:
			best = e
			on = l
			k = 0
	if k == -2:
		return -2
	return clampi(roundi((on - Body.along(0) + Body.GAP * 0.35) / Body.GAP), 0, Body.LONG - 1)

func cluster(i: int) -> int:
	for c in range(CLUSTERS.size()):
		if i >= int(CLUSTERS[c]) - 1 and i <= int(CLUSTERS[c]) + 2 and c < pools.size() and float(pools[c]) > 0.0:
			return c
	return -1

## A shot on length i (-1: down its throat).
func shot(i: int, amt: float):
	if stage != "fight":
		hot[maxi(i, 0)] = 0.5
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	hot[maxi(i, 0)] = 1.0
	if i == -1:
		amt *= THROAT
		choke += amt
		_lose(amt)
		return
	var c := cluster(i)
	if c < 0:
		_lose(amt * HIDE)
		return
	wound(c, amt)

func wound(c: int, amt: float):
	if stage != "fight" or c >= pools.size() or float(pools[c]) <= 0.0:
		return
	amt *= OPEN if open_t > 0.0 else CLENCH
	amt = minf(amt, float(pools[c]))
	hot[int(CLUSTERS[c])] = 1.0
	hot[int(CLUSTERS[c]) + 1] = 1.0
	pools[c] = float(pools[c]) - amt
	if move == "coil" and ms == 3:
		grip -= amt
	_lose(amt)
	if float(pools[c]) <= 0.5:
		pools[c] = 0.0
		_burst(c)

func _burst(c: int):
	_lose(top * BURST)
	flash = 1.0
	var q := v2(body.place(Body.along(int(CLUSTERS[c]))))
	for k in range(14):
		g.fx_spark(q + h.at + Vector2.from_angle(k * 2.4) * (12.0 + k * 3.0), PINK, 9.0)
	g.blasts.shock(q + h.at, 240.0, 0.8, PINK)
	d.quake(8.0)
	d.roar(0.7)
	d.say("BAND BROKEN  %d left" % left(), q)

## It can have no more than its bands still hold.
func bound() -> float:
	return top * (left() * (BAND + BURST) + 0.01)

func left() -> int:
	return pools.filter(func(q): return float(q) > 0.0).size()

func _lose(amt: float):
	if stage != "fight":
		return
	hp = minf(hp - amt, bound())
	if hp <= 0.0 or left() == 0:
		hp = 0.0
		_die()

## What your guns lock on to: its bands, while they are where you can hit them.
func _targets():
	var on := stage == "fight"
	for c in range(targets.size()):
		var s: Dictionary = targets[c]
		var q := body.place(Body.along(int(CLUSTERS[c])) - Body.GAP * 0.1)
		var w := v2(q)
		var ok: bool = on and c < pools.size() and float(pools[c]) > 0.0 and absf(q.z) < 100.0 and h.rock(w) < 10.0
		s.disabled = not ok
		s.p = w + h.at if ok else h.at + Vector2(0, 30000)
		s.hp = maxf(1.0, float(pools[c]) if ok else 1.0)
	if not throat.is_empty():
		var ok: bool = on and gape > 0.6 and body.neck
		throat.disabled = not ok
		throat.p = v2(body.tip) + v2(body.look) * 60.0 + h.at if ok else h.at + Vector2(0, 30000)
		throat.hp = maxf(1.0, hp)

# --------------------------------------------------------------------- the end

func _die():
	stage = "dying"
	d.drag = Vector2.ZERO
	rocks = []
	marks = []
	rings = []
	spokes = []
	lane = []
	open_t = 0.0
	mt = 0.0
	told = {}
	d.roar(1.6)
	d.quake(14.0)
	if body.neck:
		var tip := body.tip
		body.neck = false
		body.trail = body.line.slice(1, body.KEEP)
		body.head = tip
		body.rest = maxf(0.5, tip.distance_to(body.trail[0]))
	# one last way through the hollow, past the crystal, slower and slower
	var o := v2(body.head)
	if h.rock(o) > -20.0:
		var i := _hole(o)
		o = mouth(i) + way_in(i) * 150.0
		body.send([v3(mouth(i)), v3(o)] + _last(o))
	else:
		body.send(_last(o))

func _last(o: Vector2) -> Array:
	var s := 1.0 if o.x < 0.0 else -1.0
	return [v3(Vector2(o.x * 0.5, 300.0)), v3(Vector2(120.0 * s, 330.0), -10), v3(Vector2(430.0 * s, 190.0), -40), v3(Vector2(520.0 * s, -60.0), -84), v3(Vector2(400.0 * s, -230.0), -100)]

func _dying(dt: float):
	mt += dt
	if body.x < 4.0 and h.rock(v2(body.head)) > 30.0:
		run(1800.0, dt)
	run(maxf(0.0, lerpf(900.0, 0.0, clampf(mt / 3.4, 0.0, 1.0))), dt)
	gape_to = 0.8 if mt < 3.0 else 0.35
	crown_to = 0.9 if mt < 3.0 else 0.2
	lit = clampf(1.0 - (mt - 1.0) / 3.2, 0.0, 1.0)
	told["n"] = float(told.get("n", 0.0)) - dt
	if mt < 4.2 and float(told.n) <= 0.0:
		told["n"] = 0.13
		var q := v2(body.place(Body.along(rng.randi() % 40)))
		if h.rock(q) < 0.0:
			d.burst(q, rng.randf_range(24.0, 58.0))
			for k in range(5):
				g.fx_spark(q + h.at + Vector2.from_angle(k * 1.26) * 26.0, PINK, 8.0)
			d.quake(4.0)
	if mt > 4.3 and once("end"):
		g.blasts.shock(v2(body.head) + h.at, 700.0, 1.4, PINK)
		g.flash(Color(1.0, 0.6, 0.8), 0.5)
		d.quake(16.0)
		fed = 0.0
	if mt > 5.6:
		stage = "dead"
		d.won()

# --------------------------------------------------------------------- drawing

func looks() -> Dictionary:
	var o := {"open": gape, "crown": crown, "sore": sore() if stage != "dead" else {}, "broken": broken(), "lit": lit, "flash": flash * 0.6, "hot": hot,
		"sway": func(i): return 0.05 * sin(t * 2.6 + i * 1.7) * (1.0 + 2.0 * gape), "jaw": func(i): return 0.06 * sin(t * 3.4 + i * 2.1) * gape}
	if body.neck:
		o.look = body.look
	var beat := t * (7.0 if open_t > 0.0 else 3.0)
	var big := 0.05 if open_t > 0.0 else 0.018
	o.swell = func(i): return 1.0 + big * sin(beat - i * 0.5)
	if lit < 0.98:
		# its lights go out from the tail
		var b_: Dictionary = o.broken
		for i in range(Body.LONG):
			if i > lit * Body.LONG:
				b_[i] = true
	return o

## v: a voxel layer. under: only what is down its holes; else only the rest.
func draw(v, under: bool):
	if body.line.size() < 4:
		return
	var o := looks()
	var at: Vector2 = h.at
	var L := PackedVector3Array()
	var c := v3(at)
	for q in body.line:
		L.append(q + c)
	o.clear = func(q: Vector3) -> bool:
		var k: float = h.rock(Vector2(q.x - at.x, q.y - at.y))
		return (k > 6.0 and k < 190.0) if under else k <= 6.0
	Body.draw(v, L, o)

## The rock it throws, what falls, and the crystal it all goes round.
func draw_rest(v):
	var at: Vector2 = h.at
	for q in rocks:
		var way := Basis(Vector3(0.3, 0.5, 0.8).normalized(), float(q.a)) if int(q.k) < 9 else Body.Limbs.aim(v3(Vector2.from_angle(float(q.a))))
		var w := v3((q.p as Vector2) + at, float(q.z))
		if int(q.k) < 9:
			v.put_limb("vx_dp_worm_rock_%d" % int(q.k), w, way, Vector3(0, 0, [26.0, 17.0, 11.0, 6.0][int(q.k)]), 1.15 if float(q.r) > 0.0 else 1.0)
		else:
			v.put_limb("vx_dp_worm_crys_3", w, way, Vector3(0, 0, 8.0), 1.0)
	for m in marks:
		var u := 1.0 - float(m.t) / float(m.of)
		if float(m.t) < 0.55:
			var z := float(m.t) * 900.0
			v.put_limb("vx_dp_worm_rock_%d" % int(m.k), v3((m.p as Vector2) + at, z - 20.0), Basis(Vector3(0.6, 0.2, 0.7).normalized(), u * 5.0 + float(m.a)), Vector3(0, 0, 20), float(m.r) / 34.0)
	_heart(v)
	for q in rings:
		_ring(v, q)

## [way round, how far out it leans, size, kind]
const HEART := [[0.2, 0.10, 1.35, 0], [1.1, 0.34, 1.1, 1], [2.0, 0.46, 1.0, 0], [2.9, 0.30, 1.25, 1], [3.7, 0.5, 0.95, 2], [4.4, 0.36, 1.15, 0], [5.2, 0.44, 1.05, 1], [5.9, 0.56, 0.95, 2],
	[0.7, 0.72, 1.0, 2], [1.6, 0.80, 0.9, 3], [2.5, 0.76, 1.05, 2], [3.3, 0.84, 0.85, 3], [4.1, 0.78, 1.0, 2], [4.9, 0.82, 0.9, 3], [5.6, 0.74, 0.95, 2]]

func _heart(v):
	var at: Vector2 = h.at
	for i in range(HEART.size()):
		var q: Array = HEART[i]
		var out_ := Vector2.from_angle(float(q[0]))
		var dead := fed * HEART.size() > float((i * 7) % HEART.size()) + 0.5
		var up := Vector3(out_.x * float(q[1]), out_.y * float(q[1]), 1.0).normalized()
		var foot := v3(out_ * 46.0 * (0.4 + float(q[1])) + at, -128.0)
		var n: String = "vx_dp_worm_crys_%d" % int(q[3])
		var beat := 0.10 * maxf(0.0, sin(t * 1.6 - i * 0.7)) if not dead else 0.0
		# the ones nearer you stand in front
		v.put_limb(n + ("_d" if dead else ""), foot, Body.Limbs.aim(up, Vector3(out_.x, out_.y, 0.0)), Vector3(-[56.0, 44.0, 32.0, 21.0][int(q[3])], 0, 13), float(q[2]) * 1.32, beat, at.y + out_.y * 60.0 * float(q[1]) + 40.0)

func _ring(v, q: Dictionary):
	var at: Vector2 = h.at
	var r := float(q.r)
	var n := int(TAU * r / 34.0)
	var tint: Color = v.energy(PINK, 0.0, clampf((r - 640.0) / 340.0, 0.0, 0.8))
	for i in range(n):
		var an := TAU * i / n
		var safe := false
		for o in q.gaps:
			safe = safe or absf(wrapf(an - float(o), -PI, PI)) < GAP_W
		if safe:
			continue
		var w := Vector2.from_angle(an) * r
		if h.rock(w) > 0.0 or not g.drawer.visible(w + at, 60.0):
			continue
		Energy.mid(v, "vx_fx_bolt_%d" % ((i * 5 + int(t * 14.0)) % 6), w + at, 6.0 + 5.0 * sin(an * 9.0 + t * 8.0), an + PI * 0.5, 1.0, tint)

## Lamps for the rock, and for the models (v, or null).
func lamps(v):
	var L := body.line
	var broke := broken()
	var eye := me()
	var c: Array = []
	var k := 3
	for i in range(0, mini(L.size(), int(Body.along(Body.LONG) / Trail.STEP)), 5):
		var q := L[i]
		var w := v2(q)
		if h.rock(w) > 120.0 or w.distance_to(eye) > 1300.0:
			continue
		k = clampi(int((i * Trail.STEP - Body.along(0)) / Body.GAP), 0, Body.LONG - 1)
		if k > lit * Body.LONG:
			continue
		c.append([w.distance_to(eye), q, 0.22 if broke.has(k) else 0.62])
	c.sort_custom(func(x, y): return x[0] < y[0])
	var pulse := 1.0 + (0.5 + 0.4 * sin(t * 9.0) if open_t > 0.0 else 0.0)
	for i in range(mini(c.size(), 11)):
		h.lamp((c[i][1] as Vector3) + Vector3(0, 0, 34), 300.0, PINK, float(c[i][2]) * pulse)
		if v != null and i < 4:
			var w: Vector2 = v2(c[i][1]) + h.at
			v.add_light(w, 60.0, 260.0, PINK, 0.35 * pulse)
	if gape > 0.3 and not L.is_empty():
		var look := body.look if body.neck else (L[0] - L[2]).normalized()
		h.lamp(L[0] + look * 110.0, 360.0, Color(1.0, 0.45, 0.55), 1.1 * gape)
	if stage == "tunnel" and move == "cross" and ms == 0:
		h.lamp(v3(aim, 10), 420.0, PINK, clampf(mt, 0.0, 1.0) * (0.8 + 0.3 * sin(t * 22.0)))
	# the hole it is about to come out of
	if stage == "fight" and ms == 2 and move in ["lunge", "stuck", "bite", "spit", "inhale", "noose", "scream", "coil"] or ms == 1 and move == "coil":
		var u := clampf(mt / maxf(tell, 0.1), 0.0, 1.0)
		h.lamp(v3(mouth(a) + way_in(a) * 40.0, 10), 260.0 + 170.0 * u, PINK, (0.7 + 1.5 * u) * (0.85 + 0.15 * sin(t * 30.0)))
	if not lane.is_empty() and (lane[0] as Vector2).distance_to(lane[1]) > 1.0:
		for i in range(4):
			h.lamp(v3((lane[0] as Vector2).lerp(lane[1], (i + 0.7) / 4.4), -70), 190.0, PINK, 0.55 * float(lane[2]))
	for q in spokes:
		for i in range(2):
			h.lamp(v3(Vector2.from_angle(float(q[0])) * (260.0 + 240.0 * i), -50), 230.0, BLUE, 1.0 * float(q[1]))
	for q in rings:
		pass
	var glow := (0.55 + 0.12 * sin(t * 1.6)) * (1.0 - fed)
	h.lamp(Vector3(0, 0, 40), 720.0, BLUE, glow * 1.25)
	if v != null:
		v.add_light(h.at + Vector2(0, 70), 10.0, 420.0, BLUE, 0.4 * glow)

## Flat marks under and over it all.
func draw_flat(ci: CanvasItem):
	var at: Vector2 = h.at
	if not lane.is_empty() and (lane[0] as Vector2).distance_to(lane[1]) > 1.0:
		var f: Vector2 = (lane[0] as Vector2) + at
		var e: Vector2 = (lane[1] as Vector2) + at
		var u := float(lane[2])
		var n := (e - f).normalized().orthogonal()
		var w := R * (0.35 + 0.65 * u)
		ci.draw_colored_polygon(PackedVector2Array([f - n * w, f + n * w, e + n * w, e - n * w]), Color(PINK, 0.05 + 0.09 * u))
		for s in [-1.0, 1.0]:
			ci.draw_dashed_line(f + n * w * s, e + n * w * s, Color(PINK, 0.35 + 0.4 * u), 2.4, 16.0)
	for m in marks:
		var u := 1.0 - float(m.t) / float(m.of)
		var q: Vector2 = (m.p as Vector2) + at
		ci.draw_circle(q, float(m.r) * (0.35 + 0.65 * u), Color(0.02, 0.02, 0.06, 0.45))
		ci.draw_arc(q, float(m.r), 0, TAU, 40, Color(1.0, 0.62, 0.45, 0.35 + 0.5 * u), 2.4)
	if move == "noose" and float(told.get("ring", 0.0)) > 0.0:
		var k := float(told.ring)
		ci.draw_set_transform(aim + at, 0.0, Vector2(1.06, 0.94))
		# drawn the way round it will close: the end of it is the way out
		var a0 := float(told.a0)
		ci.draw_arc(Vector2.ZERO, 372.0, a0, a0 + int(told.way) * TAU * 0.86 * k, 64, Color(PINK, 0.75), 3.0)
		ci.draw_arc(Vector2.ZERO, 372.0, 0, TAU, 64, Color(PINK, 0.05 * k), R * 1.6)
		ci.draw_set_transform(Vector2.ZERO)

# ---------------------------------------------------------- the test player

## Which way a careful pilot would steer, and whether to shoot.
func bot() -> Array:
	if stage == "tunnel":
		return _bot_way()
	if stage != "fight":
		return [Vector2.ZERO, false, false, Vector2.INF]
	var m := me()
	var go := Vector2.ZERO
	var dash := false
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
	# off the line it is about to take
	if not lane.is_empty() and heed:
		var f: Vector2 = lane[0]
		var e: Vector2 = lane[1]
		var c := Geometry2D.get_closest_point_to_segment(m, f, e)
		if c.distance_to(m) < REACH + 60.0:
			var n := (e - f).normalized().orthogonal()
			var s := signf((m - c).dot(n) + 0.01)
			if h.rock(m + n * s * 120.0) > -30.0:
				s = -s
			go += n * s * 3.0
			dash = float(lane[2]) > 0.93
	for q in marks:
		var o := m - (q.p as Vector2)
		if o.length() < float(q.r) + 55.0:
			go += (o.normalized() if o.length() > 1.0 else Vector2.RIGHT) * 2.5
	for q in rocks:
		if float(q.r) > 0.0:
			var o := m - (q.p as Vector2)
			if o.length() < 260.0 and (q.v as Vector2).dot(o) > 0.0:
				var n := (q.v as Vector2).normalized().orthogonal()
				var s := o.dot(n)
				if absf(s) < float(q.r) + 30.0:
					go += n * signf(s + 0.01) * 2.2
	if not spokes.is_empty() or not rings.is_empty():
		var gaps: Array = told.get("gaps", [])
		if not rings.is_empty():
			for q in rings:
				if float(q.r) < m.length() + 20.0:
					gaps = q.gaps
					break
		if not gaps.is_empty():
			var best := 9.0
			for q in gaps:
				var da := wrapf(float(q) - m.angle(), -PI, PI)
				if absf(da) < absf(best):
					best = da
			if absf(best) > 0.12:
				go += m.normalized().orthogonal() * -signf(best) * 3.0
			go += m.normalized() * clampf((330.0 - m.length()) / 80.0, -1.0, 1.0)
	if d.drag.length() > 10.0 and heed:
		go = -d.drag.normalized() * 3.0
		dash = d.drag.length() > 170.0 and v2(body.tip).distance_to(m) < 420.0
	if move == "noose" and ms >= 2 and heed:
		var gap := Vector2.from_angle(float(told.a0) + int(told.way) * TAU * 0.9)
		if (m - aim).length() < 480.0:
			go = (aim + gap * 520.0 - m).normalized() * 3.0
			dash = ms == 3
	if move == "bite" and ms == 4 and heed:
		go += (m - mouth(a)).normalized().orthogonal() * 3.0
		dash = true
	# off its body, and out of its head's way
	var near := INF
	var at := Vector2.ZERO
	for i in range(0, mini(body.line.size(), 104), 2):
		var q := v2(body.line[i])
		if q.distance_squared_to(m) < near:
			near = q.distance_squared_to(m)
			at = q
	near = sqrt(near)
	if near < REACH + 70.0:
		go += (m - at).normalized() * 2.6
	# to where its bands can be shot
	var best_t := Vector2.INF
	var bd := INF
	for s in targets + [throat]:
		if s.is_empty() or s.disabled:
			continue
		var q: Vector2 = (s.p as Vector2) - h.at
		if q.distance_to(m) < bd:
			bd = q.distance_to(m)
			best_t = q
	if best_t != Vector2.INF:
		if bd > 270.0:
			go += (best_t - m).normalized() * 1.1
		elif bd < 170.0:
			go -= (best_t - m).normalized() * 0.8
	elif go.length() < 0.5:
		go += (Vector2(0, 250) - m) / 220.0
	if m.length() < (410.0 if move == "coil" and ms < 3 else CORE + 60.0):
		go += m.normalized() * 2.0
	if h.rock(m) > -75.0:
		go += h.off(m) * 2.0
	return [go.limit_length(1.0), best_t != Vector2.INF and bd < 380.0, dash, best_t]

## Along the way in, waiting out what crosses it.
func _bot_way() -> Array:
	var x: float = h.along(me())[0]
	var to: Vector2 = h.way[mini(int(x / h.WAY) + 4, h.way.size() - 1)]
	var go := (to - me()).normalized() * 0.85
	if move == "cross" and me().distance_to(aim) > 110.0 and x < float(h.along(aim)[0]) and (g.S.velocity as Vector2).length() * 0.5 + 150.0 > me().distance_to(aim):
		go = Vector2.ZERO
	return [go, false, false, Vector2.INF]
