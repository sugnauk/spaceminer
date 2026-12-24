extends RefCounted
## The Nebula leviathan: how it hunts you over its sea of cloud, how it
## swallows you, and how you kill it from inside. deep/deep.gd has the ship, the
## places and your tries; trail.gd how its body follows its head; levi_body.gd
## draws it; sea.gd is the cloud, gut.gd its throat. Positions count from the
## middle of its sea, world units; heights from your plane, the cloud's face
## at SEA. It asks the same of the engine as moon_worm.gd.
##
## A Souls fight: orders (SEQS) of moves that never change, each order ending
## with it open. Outside, its health is in the lamps along its flanks, which you
## can only reach while they are out of the cloud, and its antlers, which its
## lightning comes from. When its lamps are all but out it swallows you
## (`inside`): down its throat between bones that shut to its heartbeat, to
## the heart.

const Body := preload("res://src/galaxy/deep/levi_body.gd")
const Trail := preload("res://src/galaxy/deep/trail.gd")
const Energy := preload("res://src/art/energy.gd")
const Sea := preload("res://src/galaxy/deep/sea.gd")
const Gut := preload("res://src/galaxy/deep/gut.gd")

const NAME := "THE NEBULA LEVIATHAN"
const GOLD := Color(1.0, 0.68, 0.22)
const WIRE := Color(0.35, 0.86, 1.0)      # its lightning
const TEAL := Color(0.25, 0.95, 0.80)
const COL := GOLD
const DEATH := ["THE NEBULA LEVIATHAN IS DEAD", "Its lamps go out, one after another"]
const RISE := [[], ["ITS LAMPS ARE FAILING", "It calls the storm now: watch its antlers and its fins"], ["IT SWALLOWS YOU", "Follow the light in its veins to the heart"]]
const WAY_IN := "Follow the bones of the old one. Don't boost: the eels wake"
const BLOWS := {"rake": "head", "snap": "head", "maw": "maw"}

const SEA := -80.0
const DOWN := -430.0              # where nothing of it shows any more
const R := Body.R
const REACH := R + 11.0           # how near its middle line your hull gets
const EDGE_T := 2.0
const EDGE_K := 1.35
const CLUSTERS := [2, 6, 10, 14, 18, 22, 27, 32, 37]     # the first of each pair of swollen lamps
const BAND := 0.060               # what a pair holds, of all it has
const BURST := 0.0135             # and what losing it costs besides
const HORN := 0.030               # an antler
const HIDE := 0.05                # of a shot that lands on hide
const CLENCH := 0.75              # on a lamp while it is not open
const OPEN := 1.6                 # and while it is
const THROAT := 1.4
const CHOKE := 0.035
const SHUT := 0.06                # on its heart through the bones
const PHASES := [1.0, 0.68, 0.34]
const SNAP := 3400.0             # the fastest its head ever goes
const SIGHT := 0.62               # how far up the screen a height carries a thing you shoot at

const SEQS := [
	[["breach", "flop"], ["rake", "snap"], ["storm", "flop"], ["slap", ["rake", 0.85], "snap"], ["breach", "maw"]],
	[["gale", "breach", "snap"], ["storm", "maw"], [["breach", 0.8], ["breach", 0.7], ["flop", 0.75]], ["sweep", "slap", "snap"], ["gale", "sweep", "flop"], [["rake", 0.75], ["rake", 0.65], "maw"]],
	[["beat", "spurt", "bare"], ["cords", "beat", "bare"], ["brood", "spurt", "bare"], ["cords", "spurt", "beat", "bare"]],
]
const HINTS := {
	"breach": "Light swelling under the cloud: it comes up there. Be somewhere else",
	"flop": "It throws itself across the sea: get out from under, then shoot its lamps",
	"rake": "Its glow runs along the line it will take: get off it",
	"snap": "It draws back before it strikes: dash as it comes",
	"storm": "The lightning falls on the marks. Shoot an antler off and half of it stops",
	"sweep": "Lightning is coming round like a hand on a clock: dash through it",
	"gale": "Its fins throw up a wall of cloud: fly through the gaps",
	"slap": "That is its tail, over you: get off the line",
	"maw": "Boost away from its mouth, or shoot down its throat until it chokes",
	"beat": "Every beat throws a ring: go through the gap",
	"cords": "The lines warn before they burn, and then they turn: dash through",
	"spurt": "Watch the marks, and what it spits",
	"brood": "Eels: shoot them, or outfly them",
}

var d                             # deep.gd
var g
var h                             # the place it is in: sea.gd, then gut.gd
var body: Trail
var rng := RandomNumberGenerator.new()
var t := 0.0
var stage := "tunnel"             # tunnel, fight, gullet, dying, dead
var inside := false
var hp := 1.0
var top := 1.0
var pools: Array = []             # what is left in each pair of lamps
var horns: Array = []             # ... and in its antlers, left and right
var targets: Array = []           # what your guns see: its lamps, antlers, throat, heart
var p := 0
var seq: Array = []
var si := 0
var last := -1
var move := ""
var ms := 0
var mt := 0.0
var tell := 1.1
var breathe := 1.5
var open_t := 0.0
var gape := 0.0
var gape_to := 0.0
var spread := 0.5                 # its fins
var spread_to := 0.5
var flap := 0.0
var flash := 0.0
var hot := {}
var lit := 1.0
var aim := Vector2.ZERO
var way := Vector2.RIGHT          # the direction of the move it is in
var base := Vector2.ZERO          # where its neck comes out of the cloud
var lane: Array = []              # a strip that is about to be hit: [from, to, 0..1]
var told := {}
var hinted := {}
var edge := 0.0
var speed := 0.0
var marks: Array = []             # {p, r, t, of, k}: "bolt", "rock"
var globs: Array = []             # {p, v, t, r, id}: what its heart spits
var waves: Array = []             # {o, dir, x, gaps, id}: a wall of cloud on its way
var rings: Array = []             # {r, gaps, id}: a heartbeat
var spokes: Array = []            # [angle, 0..1 how near to burning, burning]
var bolts: Array = []             # {a, b, t, of, w}: lightning, Vector3 to Vector3
var flares: Array = []            # {p, r, c, k, t, of}: a light that goes out again
var puffs: Array = []             # {p, v, r, t}: cloud thrown up
var eels: Array = []              # {pts, a, hp, st, t, id, flash}
var gates: Array = []             # on the way in: {a, b, t0, of}; in its throat: {x, t0, of}
var nests: Array = []             # where eels sleep: [place, woken]
var tail_: Dictionary = {}        # its tail, out by itself: {q, way, u (0 up .. 1 down), out}
var glow := Vector3.ZERO          # the light that swells before it comes: x, y, 0..1
var choke := 0.0
var neck_v := Vector3.ZERO
var passed_by := 0                # how often it has gone by under you
var tension := 0.0
var shut := 1.0                   # the bones over its heart
var beat := 0.0                   # 1 at a beat, falling
var trace: Array = []

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 90210
	body = Trail.new()
	_sink_at(Vector2(-4200, 200))
	size_up(d.tier)
	var ribs: Array = h.d.ribs
	for i in [3, 8, 12, 15]:
		if i + 1 < ribs.size():
			var c := Vector2(ribs[i][0], ribs[i][1])
			var n := (Vector2(ribs[i + 1][0], ribs[i + 1][1]) - Vector2(ribs[i - 1][0], ribs[i - 1][1])).normalized().orthogonal()
			gates.append({"a": c - n * 205.0, "b": c + n * 205.0, "t0": i * 0.77, "of": 3.0})
	for i in [5, 10, 14]:
		if i < ribs.size():
			nests.append([Vector2(ribs[i][0], ribs[i][1]), false])
	for q in nests:
		for k in range(2 if d.tier < 3 else 3):
			_eel(q[0] + Vector2.from_angle(k * 2.1 + 1.0) * 74.0, k * 2.1, "sleep")

func size_up(tier: int):
	var dps: float = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 44.0 * sqrt(dps * normal)
	hp = top
	pools = []
	for i in range(CLUSTERS.size()):
		pools.append(top * BAND)
	horns = [top * HORN, top * HORN]

# ----------------------------------------------- what the engine asks of it

func spots() -> int:
	return CLUSTERS.size() + 4       # its antlers, its throat, its heart

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_name(i: int) -> String:
	var n := CLUSTERS.size()
	return "LAMPS" if i < n else "ANTLER" if i < n + 2 else "OPEN MAW" if i == n + 2 else "HEART"

func spot_left(i: int) -> float:
	var n := CLUSTERS.size()
	if i < n:
		return clampf(float(pools[i]) / maxf(1.0, top * BAND), 0.0, 1.0)
	if i < n + 2:
		return clampf(float(horns[i - n]) / maxf(1.0, top * HORN), 0.0, 1.0)
	return frac() if i == n + 2 else clampf(frac() / PHASES[2], 0.0, 1.0)

func spot_hit(i: int, amt: float):
	var n := CLUSTERS.size()
	if i < n:
		wound(i, amt)
	elif i < n + 2:
		snap_horn(i - n, amt)
	else:
		shot(-1 if i == n + 2 else HEART, amt * (2.0 if i == n + 2 else 1.0))

func dots() -> Array:
	if inside:
		return []
	return [spot_left(CLUSTERS.size())] + range(CLUSTERS.size()).map(func(i): return spot_left(i)) + [spot_left(CLUSTERS.size() + 1)]

func on_way() -> bool:
	return stage in ["tunnel", "gullet"]

const EEL := 100                  # what a shot can land on besides its lengths
const ANTLER := 200
const HEART := 300

func tender(k: int) -> bool:
	return k == -1 or k >= EEL and k < HEART or k == HEART and shut < 0.4 or k >= 0 and k < EEL and cluster(k) >= 0

func blocks(q: Vector2) -> bool:
	return inside and q.length() < 60.0

func back_at() -> Vector2:
	return Vector2(-430, 60) if inside else Vector2(-520, 160)

func door() -> Vector2:
	if stage == "tunnel" or stage == "gullet":
		return Vector2.INF
	return Vector2(-590, 0) if inside else Vector2(-800, 270)

func gone_out(m: Vector2) -> bool:
	return stage == "tunnel" and m.x < -3540.0

func bright() -> float:
	return 0.82 + 0.35 * beat if inside else 1.25 if stage == "dead" else 1.0 - 0.18 * h.wild

## What the camera should keep in sight besides you.
func eye() -> Vector2:
	return base if body.neck and not inside else Vector2.INF

func frac() -> float:
	return clampf(hp / maxf(top, 1.0), 0.0, 1.0)

func broken() -> Dictionary:
	return _pairs(func(q): return q <= 0.0)

func sore() -> Dictionary:
	return _pairs(func(q): return q > 0.0)

func _pairs(f: Callable) -> Dictionary:
	var o := {}
	for i in range(pools.size()):
		if f.call(float(pools[i])):
			o[int(CLUSTERS[i])] = true
			o[int(CLUSTERS[i]) + 1] = true
	return o

func me() -> Vector2:
	return (g.S.player as Vector2) - h.at

static func v3(q: Vector2, z := 0.0) -> Vector3:
	return Vector3(q.x, q.y, z)

static func v2(q: Vector3) -> Vector2:
	return Vector2(q.x, q.y)

## Where something off your plane seems to be to a gun on it.
static func seen(q: Vector3) -> Vector2:
	return Vector2(q.x, q.y - q.z * SIGHT)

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
	beat = maxf(0.0, beat - dt * 2.6)
	for k in hot.keys():
		hot[k] = float(hot[k]) - dt * 6.0
		if float(hot[k]) <= 0.0:
			hot.erase(k)
	gape = lerpf(gape, gape_to, minf(1.0, dt * 7.0))
	spread = lerpf(spread, spread_to, minf(1.0, dt * 4.0))
	flap += dt * (2.2 + speed * 0.0022)
	tension = move_toward(tension, 1.0 if stage in ["fight", "gullet"] else 0.3, dt * 0.6)
	glow.z = maxf(0.0, glow.z - dt * 2.5)
	match stage:
		"tunnel":
			_tunnel(dt)
		"fight":
			_fight(dt)
		"gullet":
			_gullet(dt)
		"dying":
			_dying(dt)
	if d.h != h or g.deep.w != self:
		return                      # (out already: tests have no dark)
	if not inside:
		body.made()
		h.wild = lerpf(h.wild, [0.0, 0.75, 1.0][p] if stage == "fight" else 0.1, dt * 0.5)
	_marks(dt)
	_globs(dt)
	_waves(dt)
	_rings(dt)
	_eels(dt)
	_drift(dt)
	if stage == "fight" and not inside:
		_touch()
	_targets()

func run(v: float, dt: float):
	speed = v
	body.go(v * dt)

# ------------------------------------------------------------ on your way in

func _tunnel(dt: float):
	var m := me()
	if m.distance_to(Vector2(-800, 270)) < 170.0:
		size_up(d.tier)
		begin()
		return
	var x: float = h.along(m)[0]
	# the living one goes by, far down
	if passed_by < 2 and x > [620.0, 1750.0][passed_by]:
		var to: Vector2 = h.way[mini(int(x / h.WAY) + 9, h.way.size() - 1)]
		var a := 0.9 if passed_by == 0 else -2.3
		passed_by += 1
		var n := Vector2.from_angle(a)
		body.lay(range(30).map(func(i): return v3(to - n * (1500.0 + i * 100.0), -240.0)))
		body.send([v3(to - n * 700.0, -205.0), v3(to, -178.0), v3(to + n * 600.0, -200.0), v3(to + n * 1400.0, -340.0), v3(to + n * 4200.0, DOWN)])
		d.roar(1.0)
		d.quake(5.0)
	if body.left() > 5.0:
		run(620.0, dt)
		d.rumble(0.5)
	# lightning from rib to rib: it crackles, then it jumps
	for i in range(gates.size()):
		var q: Dictionary = gates[i]
		var u := fposmod(t + float(q.t0), float(q.of))
		q.u = u
		var c: Vector2 = ((q.a as Vector2) + (q.b as Vector2)) * 0.5
		if c.distance_to(m) > 1100.0:
			continue
		if u > 2.1:
			if u - dt <= 2.1:
				g.audio.play("ray_strike", c + h.at, -4.0, 0.7)
				flares.append({"p": v3(c, 10), "r": 420.0, "c": WIRE, "k": 1.6, "t": 0.8, "of": 0.8})
			if Geometry2D.get_closest_point_to_segment(m, q.a, q.b).distance_to(m) < 24.0:
				var n := ((q.b as Vector2) - (q.a as Vector2)).normalized().orthogonal()
				d.landed.erase("gate")
				d.blow(0.15, c, "gate", n * signf((m - c).dot(n) + 0.01) * 330.0, "")
	for q in nests:
		if not q[1] and (q[0] as Vector2).distance_to(m) < (300.0 if g.ship.boost else 92.0):
			q[1] = true
			for e in eels:
				if (e.pts[0] as Vector3).distance_to(v3(q[0])) < 170.0:
					e.st = "hunt"
			d.hint("You woke the eels: shoot them")

## You are over its open sea: it comes round once to look at you.
func begin():
	stage = "fight"
	move = "arrive"
	ms = 0
	mt = 0.0
	told = {}
	lane = []
	eels = []
	gates = []
	_sink_at(Vector2(1300, -900))
	body.lay(range(30).map(func(i): return v3(Vector2(980, -820) + Vector2(0.6, -0.8) * i * 100.0, -300.0)))
	body.send([v3(Vector2(700, -430), -110), v3(Vector2(430, -240), -14), v3(Vector2(60, -190), 26), v3(Vector2(-240, -260), 10), v3(Vector2(-520, -160), -6), v3(Vector2(-560, 110), -14), v3(Vector2(-300, 330), -40), v3(Vector2(60, 420), -150), v3(Vector2(420, 520), DOWN), v3(Vector2(1100, 700), -900), v3(Vector2(1300, 800), -4000)])
	d.hint("It can be hurt where its lamps have swollen, and only out of the cloud", "lamps")
	if not g.smoke:
		g.zoom_target = 0.74

# ------------------------------------------------------------------ the fight

func phase() -> int:
	return 2 if inside or frac() <= PHASES[2] + 0.004 else 1 if frac() <= PHASES[1] else 0

func _fight(dt: float):
	mt += dt
	open_t = maxf(0.0, open_t - dt)
	if move == "":
		if not inside:
			run(0.0, dt)
		breathe -= dt
		if breathe <= 0.0:
			_next()
		return
	call("_m_" + move, dt)

func _next():
	if not inside and phase() == 2:
		p = 2
		seq = []
		si = 0
		start("swallow", 1.0)
		return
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
	var what: String = m[0] if m is Array else m
	if what == "storm" and float(horns[0]) <= 0.0 and float(horns[1]) <= 0.0:
		what = "rake"
	start(what, float(m[1]) if m is Array else 1.1 - 0.12 * p)

func start(what: String, warn := 1.0):
	move = what
	tell = warn
	ms = 0
	mt = 0.0
	told = {}
	choke = 0.0
	trace.append(what)
	gape_to = 0.0
	spread_to = 0.5
	if HINTS.has(what) and not hinted.has(what):
		hinted[what] = true
		d.hint(str(HINTS[what]))

func done(rest := 0.3):
	move = ""
	lane = []
	spokes = []
	breathe = rest
	open_t = 0.0
	gape_to = 0.0
	d.drag = Vector2.ZERO
	d.landed = {}
	if not inside:
		h.whirl = Vector4.ZERO

## Back to the beginning of an order: you were put down.
func again():
	seq = []
	si = 0
	last = -1
	for L in [marks, globs, waves, rings, spokes, eels]:
		L.clear()
	tail_ = {}
	done(2.4)
	if inside:
		shut = 1.0
		return
	_unneck()
	start("dive")
	trace.pop_back()

func _m_dive(dt: float):
	if _gone(dt):
		done(0.9)

# ------------------------------------------------- in and out of the cloud

## Puts all of it far under q, head up: it can come from there.
func _sink_at(q: Vector2):
	body.lay(range(30).map(func(i): return v3(q, DOWN - i * 100.0)))
	speed = 0.0

func hidden() -> bool:
	if body.neck or body.head.z > DOWN + 120.0:
		return false
	var n := mini(body.trail.size(), int(Body.along(Body.LONG) / Trail.STEP) + 4)
	for i in range(0, n, 4):
		if body.trail[i].z > DOWN + 120.0:
			return false
	return true

## Down it goes from wherever it is, all of it. true once nothing shows.
func _gone(dt: float) -> bool:
	if hidden():
		return true
	if not told.has("down"):
		told["down"] = true
		_unneck()
		var dir := v2(body.head - body.trail[2])
		dir = dir.normalized() if dir.length() > 6.0 else way
		var o := body.head
		var L: Array = []
		if o.z > DOWN:
			L = [o + v3(dir * 190.0, -20.0 if o.z > SEA else -60.0), o + v3(dir * 420.0, -190.0), v3(v2(o) + dir * 620.0, DOWN)]
		body.send(L + [v3(v2(o) + dir * 700.0, DOWN - 500.0), v3(v2(o) + dir * 720.0, DOWN - 4600.0)])
	run(lerpf(900.0, 2300.0, clampf(mt / 0.8, 0.0, 1.0)), dt)
	return false

func _unneck():
	if body.neck:
		var tip := body.tip
		body.neck = false
		body.trail = body.line.slice(1, body.KEEP)
		body.head = tip
		body.rest = maxf(0.5, tip.distance_to(body.trail[0]))

## Its light comes up under q before it does.
func _swell(q: Vector2, u: float):
	glow = Vector3(q.x, q.y, u)
	d.rumble(0.3 + 0.5 * u)

## Cloud thrown up round q.
func splash(q: Vector2, k := 1.0):
	for i in range(int(10 * k)):
		if puffs.size() > 22:
			break
		var a := rng.randf() * TAU
		var v := rng.randf_range(120.0, 330.0) * k
		puffs.append({"p": v3(q + Vector2.from_angle(a) * rng.randf_range(20.0, 80.0) * k, SEA), "v": v3(Vector2.from_angle(a) * v * 0.7, rng.randf_range(170.0, 420.0) * sqrt(k)), "t": 0.0, "r": rng.randf_range(34.0, 74.0) * k})
	flares.append({"p": v3(q, -40), "r": 460.0 * k, "c": GOLD, "k": 0.9, "t": 0.7, "of": 0.7})
	d.quake(8.0 * k)
	g.audio.play("explode", q + h.at, 0.0, 0.45)
	g.audio.play("vc_spray", q + h.at, 2.0, 0.6)

## A place in its sea, well off the banks.
func _in(q: Vector2, r := 120.0) -> Vector2:
	for i in range(4):
		q = h.clear(q, r)[0]
	return q

func _ahead(sec: float) -> Vector2:
	return me() + (g.S.velocity as Vector2) * sec

func _m_arrive(dt: float):
	run(520.0 if mt < 6.0 else 900.0, dt)
	spread_to = 1.0
	gape_to = 1.0 if mt > 2.3 and mt < 4.3 else 0.1
	if mt > 0.6 and once("out"):
		splash(Vector2(600, -350), 1.2)
	if mt > 2.4 and once("roar"):
		d.roar(1.5)
		d.quake(9.0)
		d.title(NAME)
		g.blasts.shock(v2(body.head) + h.at, 520.0, 1.0, GOLD)
	if body.head.z < DOWN and hidden():
		done(0.3)

# ------------------------------------------------ up out of the sea, and over

func _m_breach(dt: float):
	match ms:
		0:
			if _gone(dt):
				ms = 1
				mt = 0.0
				d.growl()
		1:
			if mt < tell - 0.32 or not told.has("aim"):
				told["aim"] = true
				aim = _in(_ahead(0.22), 150.0)
			_swell(aim, clampf(mt / tell, 0.0, 1.0))
			if mt >= tell:
				# away over the open part, whichever way that is
				way = (-aim).normalized().rotated(rng.randf_range(-0.7, 0.7)) if aim.length() > 260.0 else Vector2.from_angle(rng.randf() * TAU)
				_sink_at(aim)
				body.send([v3(aim, -180), v3(aim + way * 14.0, 30), v3(aim + way * 110.0, 190), v3(aim + way * 320.0, 236), v3(aim + way * 550.0, 130), v3(aim + way * 710.0, -70), v3(aim + way * 800.0, DOWN), v3(aim + way * 830.0, DOWN - 900.0), v3(aim + way * 830.0, DOWN - 4600.0)])
				ms = 2
				mt = 0.0
				d.landed.erase("breach")
				d.roar(1.0)
		2:
			run(1500.0 if body.head.z < SEA and mt < 1.0 else 1120.0, dt)
			gape_to = 0.9 if mt < 0.9 else 0.1
			spread_to = 1.1
			if body.head.z > SEA - 20.0 and once("up"):
				splash(aim, 1.5)
				_shove_from(aim, 340.0, 420.0)
			if mt > 0.15 and body.x < 700.0:
				_strike(aim, 128.0, 0.26, "breach")
			if mt > 0.9 and body.head.z < SEA and once("in"):
				splash(v2(body.head), 1.2)
				_strike(v2(body.head), 105.0, 0.22, "fall")
				d.passed("breach")
			if mt > 1.0 and hidden():
				done(0.15)

## What is within r of q is struck by it coming up there.
func _strike(q: Vector2, r: float, share: float, id: String):
	var o := me() - q
	if o.length() < r:
		d.blow(share, q, id, (o.normalized() if o.length() > 1.0 else way.orthogonal()) * 560.0, "")

## The cloud it throws up carries you off, but does no harm.
func _shove_from(q: Vector2, r: float, v: float):
	var o := me() - q
	if o.length() < r and not d.gone():
		g.S.velocity += o.normalized() * v * (1.0 - o.length() / r)

## The same leap, but it comes down along the sea and lies there.
func _m_flop(dt: float):
	match ms:
		0:
			if _gone(dt):
				ms = 1
				mt = 0.0
				d.growl()
				# from the far side of you, over you, so all of it ends up in the open
				way = (me() * -1.0).normalized().rotated(rng.randf_range(-0.5, 0.5)) if me().length() > 200.0 else Vector2.from_angle(rng.randf() * TAU)
				if absf(way.y) > 0.72:
					way = Vector2(signf(way.x + 0.01), way.y).normalized()
				aim = _in(me() - way * 330.0, 130.0)
				var room: float = h.reach(aim, way, 1500.0)
				told["far"] = clampf(room - 130.0, 560.0, 1080.0)
		1:
			_swell(aim, clampf(mt / tell, 0.0, 1.0))
			lane = [aim, aim + way * float(told.far), clampf(mt / tell, 0.0, 1.0)]
			if mt >= tell:
				var far := float(told.far)
				_sink_at(aim)
				body.send([v3(aim, -180), v3(aim + way * 10.0, 40), v3(aim + way * far * 0.16, 200), v3(aim + way * far * 0.42, 215), v3(aim + way * far * 0.70, 96), v3(aim + way * far * 0.86, 4), v3(aim + way * far, -22)])
				ms = 2
				mt = 0.0
				d.landed.erase("flop")
				d.roar(1.0)
		2:
			run(1500.0 if body.head.z < SEA and mt < 1.0 else 1250.0, dt)
			gape_to = 0.9
			spread_to = 1.1
			if body.head.z > SEA - 20.0 and once("up"):
				splash(aim, 1.4)
			if mt > 0.15 and body.x < 700.0:
				_strike(aim, 118.0, 0.25, "flop")
			lane[2] = 1.0
			if body.left() < 4.0:
				ms = 3
				mt = 0.0
				_come_down(lane[0], lane[1])
				lane = []
				d.passed("flop")
				_lie_open(5.0, "It lies across the sea: shoot the swollen lamps")
		3:
			run(0.0, dt)
			_settle(dt)
			gape_to = 0.3 + 0.12 * sin(t * 5.0)
			spread_to = 0.25 + 0.2 * sin(t * 2.0)
			if open_t <= 0.0:
				ms = 4
				mt = 0.0
				told.erase("down")
				d.growl()
		4:
			if _gone(dt):
				done(0.15)

func _come_down(a: Vector2, b: Vector2):
	var c := Geometry2D.get_closest_point_to_segment(me(), a, b)
	var o := me() - c
	if o.length() < R + 34.0:
		var n := o.normalized() if o.length() > 1.0 else (b - a).normalized().orthogonal()
		d.blow(0.26, c, "flop", n * 520.0, "")
	for i in range(3):
		splash(a.lerp(b, 0.3 + 0.32 * i), 0.8)
	d.slam_at(b)

## What stands in the air comes down on the cloud, and rocks there.
func _settle(dt: float):
	var k := minf(1.0, dt * 9.0)
	for i in range(body.trail.size()):
		var q := body.trail[i]
		if q.z < -40.0:
			break
		q.z = lerpf(q.z, -6.0 + 7.0 * sin(t * 2.2 - i * 0.16), k)
		body.trail[i] = q
	body.head.z = lerpf(body.head.z, 0.0 + 6.0 * sin(t * 2.2), k)

func _lie_open(sec: float, why: String):
	open_t = sec
	d.hint(why, "open")

# ------------------------------------------------------- along the face of it

func _m_rake(dt: float):
	match ms:
		0:
			if _gone(dt):
				ms = 1
				mt = 0.0
				way = Vector2.from_angle(rng.randf() * TAU)
				d.growl()
		1:
			if mt < tell - 0.34 or lane.is_empty():
				var to := _ahead(0.26)
				if lane.is_empty():
					base = _in(to - way * h.reach(to, -way, 1500.0) * 0.96, 60.0)
				aim = to
			var dir := (aim - base).normalized()
			lane = [base, base + dir * h.reach(base, dir, 2200.0), clampf(mt / tell, 0.0, 1.0)]
			_swell(base, clampf(mt / tell, 0.0, 1.0))
			if mt >= tell:
				var e: Vector2 = lane[1]
				var l := base.distance_to(e)
				way = dir
				var n := dir.orthogonal() * 46.0
				body.lay(range(30).map(func(i): return v3(base - dir * (60.0 + i * 75.0), DOWN - 40.0 - i * 66.0)))
				var L: Array = [v3(base - dir * 10.0, -190), v3(base + dir * 130.0, -30)]
				var steps := int((l - 330.0) / 210.0)
				for i in range(1, steps + 1):
					L.append(v3(base + dir * (130.0 + 210.0 * i) + n * sin(i * 1.5) * (0.4 if i < 3 else 1.0), -14.0 + 10.0 * sin(i * 1.9)))
				L += [v3(e - dir * 60.0, -100), v3(e + dir * 190.0, DOWN), v3(e + dir * 330.0, DOWN - 700.0), v3(e + dir * 330.0, DOWN - 4600.0)]
				body.send(L)
				ms = 2
				mt = 0.0
				d.landed.erase("head")
				d.roar(0.8)
				d.quake(5.0)
		2:
			run(1380.0, dt)
			gape_to = 0.65
			spread_to = 0.1
			if body.x > 180.0 and once("out"):
				splash(base, 1.0)
			if mt > 0.55:
				lane = []
			if mt > 0.8 and body.head.z < SEA - 40.0 and once("past"):
				d.passed("rake")
				splash(v2(body.head), 0.8)
			if mt > 0.8 and hidden():
				done(0.12)

# --------------------------------------------------- its neck, out of the sea

## It comes up at `base`, neck first, and stays. true once it is up.
func _rise(dt: float, far: float) -> bool:
	match ms:
		0:
			if _gone(dt):
				ms = 1
				mt = 0.0
				d.growl()
				var best := -INF
				for i in range(16):
					var q := _in(me() + Vector2.from_angle(i * TAU / 16.0 + rng.randf() * 0.3) * far, 150.0)
					var s := -absf(q.distance_to(me()) - far) + rng.randf() * 60.0 - (90.0 if q.y > me().y + 60.0 else 0.0)
					if s > best:
						best = s
						base = q
		1:
			_swell(base, clampf(mt / (tell * 0.7), 0.0, 1.0))
			if mt >= tell * 0.7:
				ms = 2
				mt = 0.0
				body.lay(range(30).map(func(i): return v3(base, SEA - 90.0 - i * 100.0)))
				body.neck = true
				body.base = Vector3(0, 0, 1)
				body.tip = v3(base, SEA - 60.0)
				body.look = Vector3(0, 0, 1)
				neck_v = Vector3(0, 0, 900.0)
				splash(base, 1.1)
				_strike(base, 110.0, 0.2, "rise")
				way = (me() - base).normalized()
		_:
			return true
	return ms >= 2

func _neck(to: Vector3, look: Vector3, dt: float, stiff := 60.0, damp := 11.0):
	neck_v = (neck_v + ((to - body.tip) * stiff - neck_v * damp) * dt).limit_length(SNAP)
	body.tip += neck_v * dt
	speed = neck_v.length()
	body.look = body.look.slerp(look.normalized(), minf(1.0, dt * 9.0)) if body.look.dot(look.normalized()) > -0.95 else (body.look + Vector3(0.05, 0.05, 0)).normalized()

func _to_me(z := 0.0) -> Vector3:
	return (v3(me(), z) - body.tip).normalized()

## Where its head hangs while it waits, l out from where it stands.
func _hang(l: float, z := 60.0) -> Vector3:
	var dir := (me() - base).normalized()
	return v3(base + dir * l + dir.orthogonal() * 26.0 * sin(t * 1.5), z + 9.0 * sin(t * 2.1))

## Back down. true once its head is under.
func _down(dt: float) -> bool:
	gape_to = 0.0
	if body.neck:
		_neck(v3(base, SEA - 200.0), Vector3(0.0, 0.0, -0.2) + v3(way), dt, 46.0, 9.0)
		if body.tip.z < SEA - 95.0:
			splash(base, 0.6)
			body.neck = false
			body.head = v3(base, SEA - 190.0)
			_sink_at(base)
		return false
	return true

func _m_snap(dt: float):
	if not _rise(dt, 400.0):
		return
	var bites := 2 + (1 if p > 0 else 0)
	match ms:
		2:
			var n := int(told.get("n", 0))
			var wind: float = [0.95, 1.25, 0.75][n % 3]
			var u := clampf(mt / wind, 0.0, 1.0)
			_neck(_hang(lerpf(70.0, -60.0, u), 74.0 + 30.0 * u), _to_me(), dt, 80.0, 13.0)
			gape_to = 0.25 + 0.75 * u
			spread_to = 1.0
			if mt < wind - 0.26:
				aim = _ahead(0.16)
				aim = base + (aim - base).limit_length(640.0)
			lane = [base + (aim - base).normalized() * 110.0, aim, u]
			if mt >= wind:
				ms = 3
				mt = 0.0
				d.landed.erase("head")
				d.roar(0.5)
		3:
			var dir := v3((aim - base).normalized())
			_neck(v3(aim, -4) + dir * -20.0, dir, dt, 430.0, 26.0)
			gape_to = 1.0 if mt < 0.12 else 0.0
			lane = []
			if mt > 0.42:
				d.passed("snap")
				told["n"] = int(told.get("n", 0)) + 1
				mt = 0.0
				ms = 2 if int(told.n) < bites else 4
				if ms == 4:
					splash(aim, 0.6)
					_lie_open(3.6, "Spent: its head lies on the cloud until it has its breath back")
		4:
			_neck(v3(aim.lerp(base, 0.12), -26.0 + 6.0 * sin(t * 4.0)), (body.look * Vector3(1, 1, 0)).normalized(), dt, 22.0, 8.0)
			gape_to = 0.4 + 0.18 * sin(t * 5.0)
			spread_to = 0.2
			if open_t <= 0.0:
				ms = 5
				mt = 0.0
		5:
			if _down(dt):
				done()

# ------------------------------------------------------------ the lightning

func horn_at(i: int) -> Vector3:
	var w := Body.head_way(body.look, Vector3(0, 0, 1))
	return Body.on_skull(body.tip if body.neck else body.head, w, gape, Vector3(-2.2, 1.15 if i == 0 else -1.15, 2.1))

func sparks() -> int:
	return (1 if float(horns[0]) > 0.0 else 0) + (1 if float(horns[1]) > 0.0 else 0)

func bolt(a: Vector3, b: Vector3, sec := 0.28, w := 1.0):
	bolts.append({"a": a, "b": b, "t": sec, "of": sec, "w": w})

func _m_storm(dt: float):
	if not _rise(dt, 440.0):
		return
	match ms:
		2:
			_neck(_hang(40.0, 84.0), _to_me(), dt, 50.0, 11.0)
			spread_to = 1.1
			var every := 1.55
			var n := int(mt / every)
			var u := fmod(mt, every)
			gape_to = 0.2 + 0.6 * smoothstep(0.1, 0.5, u) * (1.0 - smoothstep(0.6, 0.9, u))
			told["charge"] = smoothstep(0.0, 0.9, u)
			if n < 3 and u > 0.1 and once("v%d" % n):
				d.roar(0.4)
				# one where you will be, the rest round you: half as many from one antler
				var k: float = (4 + p * 2 + d.tier / 2) * sparks() / 2
				strike(_ahead(0.75), 64.0, 1.0)
				var a0 := rng.randf() * TAU
				for i in range(k):
					strike(me() + Vector2.from_angle(a0 + TAU * i / k) * rng.randf_range(120.0, 330.0), 58.0, 1.0 + 0.09 * i)
			if sparks() < int(told.get("had", sparks())) and once("stun"):
				marks = []
				ms = 3
				mt = 0.0
				_lie_open(4.2, "That hurt: it can't hold itself up")
			told["had"] = sparks()
			if n >= 3 and u > 0.9:
				ms = 4
				mt = 0.0
		3:
			_neck(v3(base + way * 260.0, -22.0 + 8.0 * sin(t * 6.0)), v3(way.rotated(0.3 * sin(t * 3.0))), dt, 24.0, 7.0)
			gape_to = 0.5 + 0.3 * sin(t * 8.0)
			if open_t <= 0.0:
				ms = 4
				mt = 0.0
		4:
			told["charge"] = 0.0
			if _down(dt) and marks.is_empty():
				done()

func strike(q: Vector2, r: float, sec: float, k := "bolt"):
	q = h.clear(q, 30.0)[0]
	if inside and q.length() < 130.0:
		q = (q.normalized() if q.length() > 1.0 else Vector2.DOWN) * 135.0
	marks.append({"p": q, "r": r, "t": sec, "of": sec, "k": k})

func _marks(dt: float):
	# (you may go down in the middle of this, which clears them: again())
	var i := marks.size() - 1
	while i >= 0 and i < marks.size():
		var m: Dictionary = marks[i]
		m.t = float(m.t) - dt
		if float(m.t) <= 0.0:
			marks.remove_at(i)
			var q: Vector2 = m.p
			if str(m.k) == "bolt":
				var from := horn_at(0 if float(horns[0]) > 0.0 and (i % 2 == 0 or float(horns[1]) <= 0.0) else 1)
				bolt(v3(q + Vector2(40, -30), 330.0) if move != "storm" else from, v3(q, SEA + 20.0), 0.3, 1.3)
				flares.append({"p": v3(q, 6), "r": 330.0, "c": WIRE, "k": 1.7, "t": 0.32, "of": 0.32})
				g.blasts.shock(q + h.at, float(m.r) * 1.6, 0.4, WIRE)
				g.audio.play("ray_strike", q + h.at, -3.0, 0.6 + rng.randf() * 0.2)
			else:
				d.burst(q, float(m.r) * 0.9)
				flares.append({"p": v3(q, 0), "r": 260.0, "c": GOLD, "k": 1.0, "t": 0.4, "of": 0.4})
			if me().distance_to(q) < float(m.r) + 8.0:
				d.blow(0.16, q, "mark%d" % int(t * 5.0), (me() - q).normalized() * 180.0, "")
		i -= 1

## A line of lightning from its antlers out over the sea, coming round.
func _m_sweep(dt: float):
	if not _rise(dt, 460.0):
		return
	match ms:
		2:
			_neck(_hang(20.0, 70.0), _to_me(), dt, 60.0, 12.0)
			spread_to = 0.9
			gape_to = 0.2
			var n := int(told.get("n", 0))
			var side := 1.0 if n % 2 == 0 else -1.0
			var u := clampf(mt / tell, 0.0, 1.0)
			told["charge"] = u
			if once("a%d" % n):
				told["a"] = (me() - base).angle()
			spokes = [[float(told.a) - side * 1.05, u, false]]
			if mt >= tell:
				ms = 3
				mt = 0.0
				d.landed.erase("sweep")
				d.roar(0.6)
		3:
			var n := int(told.get("n", 0))
			var side := 1.0 if n % 2 == 0 else -1.0
			var u := mt / 1.5
			var a := float(told.a) + side * lerpf(-1.05, 1.05, u)
			_neck(_hang(20.0, 70.0), v3(Vector2.from_angle(a), -0.1), dt, 60.0, 12.0)
			told["charge"] = 1.0
			spokes = [[a, 1.0, true]]
			d.rumble(1.0)
			var o := me() - base
			var dir := Vector2.from_angle(a)
			if o.dot(dir) > 60.0 and absf(o.dot(dir.orthogonal())) < 25.0:
				d.blow(0.17, base, "sweep", dir.orthogonal() * side * 300.0, "")
			if u >= 1.0:
				d.passed("sweep")
				told["n"] = n + 1
				spokes = []
				mt = 0.0
				ms = 2 if n + 1 < 2 else 4
		4:
			told["charge"] = 0.0
			if mt < 1.3:
				# winded for a moment
				_neck(_hang(60.0, 20.0), _to_me(), dt, 40.0, 10.0)
				open_t = 0.2
				return
			if _down(dt):
				done()

# ------------------------------------------------------------- walls of cloud

func _m_gale(dt: float):
	if not _rise(dt, 520.0):
		return
	match ms:
		2:
			var every := 1.45
			var n := int(mt / every)
			var u := fmod(mt, every)
			_neck(_hang(-20.0, 70.0 + 50.0 * smoothstep(0.0, 0.8, u) * (1.0 - smoothstep(0.85, 1.1, u))), _to_me(), dt, 70.0, 12.0)
			spread_to = 1.2 if u < 0.85 else 0.3
			flap = PI * 0.5 if u < 0.85 else -PI * 0.5
			gape_to = 0.6 * smoothstep(0.8, 1.0, u)
			if n < 3:
				if u > 0.9 and once("w%d" % n):
					var dir := (me() - base).normalized()
					var side := (me() - base).dot(dir.orthogonal())
					var s := 1.0 if rng.randf() < 0.5 else -1.0
					var gaps := [side + s * rng.randf_range(150.0, 250.0), side - s * rng.randf_range(330.0, 470.0)]
					waves.append({"o": base, "dir": dir, "x": 70.0, "gaps": gaps, "id": "wave%d" % n})
					splash(base + dir * 80.0, 0.8)
					d.roar(0.5)
			else:
				ms = 3
				mt = 0.0
		3:
			if _down(dt) and waves.is_empty():
				done(0.1)

const GAP_L := 76.0               # half a gap in a wall of cloud
func _waves(dt: float):
	var i := waves.size() - 1
	while i >= 0 and i < waves.size():
		var w: Dictionary = waves[i]
		w.x = float(w.x) + 380.0 * dt
		var o := me() - (w.o as Vector2)
		var x := o.dot(w.dir)
		var y := o.dot((w.dir as Vector2).orthogonal())
		if absf(x - float(w.x)) < 22.0:
			if not w.gaps.any(func(q): return absf(y - float(q)) < GAP_L):
				d.blow(0.14, me() - (w.dir as Vector2) * 40.0, str(w.id), (w.dir as Vector2) * 420.0, "")
		elif x < float(w.x) - 40.0 and not w.has("done"):
			w.done = true
			d.passed(str(w.id))
		if float(w.x) > 1500.0:
			waves.remove_at(i)
		i -= 1

# --------------------------------------------------------------- its tail

const TAIL := 640.0
func _m_slap(dt: float):
	match ms:
		0:
			if _gone(dt):
				ms = 1
				mt = 0.0
				# (from one side, then the other: from above or below it would hide itself)
				var a := (0.0 if (int(told.get("n", 0)) % 2 == 0) == (me().x > 0.0) else PI) + rng.randf_range(-0.6, 0.6)
				way = Vector2.from_angle(a)
				base = _in(me() - way * 330.0, 60.0)
				way = (me() - base).normalized()
				d.growl()
		1:
			var up := 0.55
			var u := clampf(mt / (tell + up), 0.0, 1.0)
			if mt < 0.3:
				_swell(base, mt / 0.3)
			elif once("out"):
				splash(base, 1.0)
			tail_ = {"q": base, "way": way, "u": 0.0, "out": smoothstep(0.2, up + 0.25, mt)}
			if mt < tell + up - 0.34:
				way = way.slerp((_ahead(0.2) - base).normalized(), minf(1.0, dt * 6.0)).normalized()
			lane = [base, base + way * TAIL, u]
			if mt >= tell + up:
				ms = 2
				mt = 0.0
				d.landed.erase("slap")
		2:
			var u := clampf(mt / 0.17, 0.0, 1.0)
			tail_.u = u * u
			if u >= 1.0 and once("down%d" % int(told.get("n", 0))):
				lane = []
				var c := Geometry2D.get_closest_point_to_segment(me(), base, base + way * TAIL)
				if c.distance_to(me()) < 66.0:
					d.blow(0.23, c, "slap", (me() - c).normalized() * 480.0, "")
				d.passed("slap")
				for i in range(3):
					splash(base + way * TAIL * (0.3 + 0.32 * i), 0.7)
				d.quake(12.0)
				g.blasts.shock(base + way * TAIL * 0.6 + h.at, 340.0, 0.7, Color(0.8, 0.75, 1.0))
			if u >= 1.0 and mt < 0.8:
				var c := Geometry2D.get_closest_point_to_segment(me(), base, base + way * TAIL)
				if c.distance_to(me()) < 58.0:
					d.shove((me() - c).normalized() * (58.0 - c.distance_to(me())), (me() - c).normalized())
			if mt > 0.8:
				tail_.out = 1.0 - smoothstep(0.8, 1.4, mt)
			if mt > 1.4:
				tail_ = {}
				told["n"] = int(told.get("n", 0)) + 1
				told.erase("out")
				told.erase("aim")
				ms = 0 if int(told.n) < 2 + (1 if p > 0 else 0) else 3
				mt = 0.0
		3:
			done(0.1)

## Its tail as it stands: from under the cloud up, curling over as it falls.
func _tail_line() -> PackedVector3Array:
	var q: Vector2 = tail_.q
	var w: Vector2 = tail_.way
	var u: float = tail_.u
	var L := PackedVector3Array()
	var z := lerpf(SEA - 760.0, SEA - 40.0, float(tail_.out))
	for i in range(8, 0, -1):
		L.append(v3(q, z - i * 22.0))
	var o := v3(q, z)
	var n := int(TAIL / 22.0)
	for i in range(n + 2):
		var k := float(i) / n
		var e := lerpf(1.72 - 0.95 * k + 0.12 * sin(t * 2.0 - k * 3.0), 0.75 * pow(1.0 - k, 4.0) - 0.02, u)
		L.append(o)
		o += v3(w * cos(e), sin(e)) * 22.0
	return L

# ------------------------------------------------------------- the whirl

func _m_maw(dt: float):
	match ms:
		0:
			if _gone(dt):
				ms = 1
				mt = 0.0
				base = _in(me() + (-me()).normalized().rotated(rng.randf_range(-0.8, 0.8)) * 320.0, 230.0)
				d.growl()
		1:
			_swell(base, clampf(mt / 1.1, 0.0, 1.0))
			h.whirl = Vector4(base.x, base.y, 330.0, smoothstep(0.0, 1.1, mt))
			if mt > 1.1:
				ms = 2
				mt = 0.0
				_sink_at(base)
				body.neck = true
				body.base = Vector3(0, 0, 1)
				body.tip = v3(base, -330.0)
				body.head = v3(base, DOWN)
				body.look = Vector3(0, -0.12, 1).normalized()
				neck_v = Vector3.ZERO
				d.landed.erase("maw")
				d.roar(0.9)
		2:
			h.whirl = Vector4(base.x, base.y, 330.0, 1.0)
			var a := t * 1.4
			_neck(v3(base + Vector2.from_angle(a) * 12.0, -150.0), Vector3(0.12 * cos(a), -0.15 + 0.12 * sin(a), 1).normalized(), dt, 40.0, 10.0)
			gape_to = 1.1
			spread_to = 0.0
			var to := base - me()
			var far := to.length()
			var pull: float = lerpf(0.96, 0.40, clampf((far - 110.0) / 850.0, 0.0, 1.0)) * float(g.ship.st.get("top", 250.0)) * smoothstep(0.0, 0.7, mt) * [0.9, 1.0, 1.0][p]
			d.drag = to.normalized() * pull + to.normalized().orthogonal() * pull * 0.35
			d.rumble(0.8)
			if far < 86.0 and d.blow(0.28, base, "maw", -to.normalized() * 640.0, "It shut its jaws on you, and you were too quick to chew"):
				mt = 9.0
			if choke >= top * CHOKE:
				d.drag = Vector2.ZERO
				h.whirl = Vector4.ZERO
				ms = 3
				mt = 0.0
				d.passed("maw")
				way = -to.normalized()
				_lie_open(5.0, "It is choking: shoot down its throat")
				d.quake(10.0)
				splash(base, 1.4)
				d.say("CHOKED", base)
			elif mt > 4.2:
				d.passed("maw")
				ms = 4
				mt = 0.0
		3:
			_neck(v3(base + way * 250.0 + way.orthogonal() * 40.0 * sin(t * 4.0), -18.0 + 12.0 * sin(t * 7.0)), v3(way.rotated(0.35 * sin(t * 3.3))), dt, 34.0, 8.0)
			gape_to = 0.75 + 0.25 * sin(t * 11.0)
			if open_t <= 0.0:
				ms = 4
				mt = 0.0
		4:
			d.drag = Vector2.ZERO
			h.whirl.w = maxf(0.0, h.whirl.w - dt * 1.6)
			if _down(dt) and h.whirl.w <= 0.0:
				done()

# ------------------------------------------------------------ and down you go

func _m_swallow(dt: float):
	match ms:
		0:
			if _gone(dt):
				ms = 1
				mt = 0.0
				base = _in(me(), 200.0)
				for L in [marks, waves]:
					L.clear()
				d.hint("The cloud is opening under you")
				d.roar(1.4)
				d.title("")
		1:
			base = base.lerp(me(), minf(1.0, dt * 1.4))
			h.whirl = Vector4(base.x, base.y, 420.0, smoothstep(0.0, 1.6, mt))
			_swell(base, clampf(mt / 1.8, 0.0, 1.0))
			d.drag = (base - me()) * 1.2
			d.safe_t = maxf(d.safe_t, 0.3)
			d.quake(2.0 + 3.0 * mt)
			if mt > 1.7:
				if once("up"):
					_sink_at(base)
					body.neck = true
					body.base = Vector3(0, 0, 1)
					body.tip = v3(base, -400.0)
					body.head = v3(base, DOWN)
					body.look = Vector3(0, -0.1, 1).normalized()
					neck_v = Vector3.ZERO
				_neck(v3(base, -120.0), Vector3(0, -0.1, 1), dt, 30.0, 8.0)
				gape_to = 1.15 if mt < 2.7 else 0.2
			if mt > 2.75:
				ms = 2
				d.drag = Vector2.ZERO
				g.audio.play("break", h.at + me(), 6.0, 0.4)
				d.dark(_swallowed)
		2:
			d.safe_t = maxf(d.safe_t, 0.3)

func _swallowed():
	inside = true
	h.whirl = Vector4.ZERO
	d.swap(Gut, "gullet", Vector2(-2370, 0))
	h = d.h
	var o: Vector2 = h.way[0]
	g.S.player = h.at + o
	g.S.velocity = Vector2(160, 0)
	g.S.facing = 0.0
	body.neck = false
	stage = "gullet"
	done(1.0)
	d.landed = {}
	puffs = []
	bolts = []
	flares = []
	d.safe_t = 2.0
	hp = minf(hp, top * PHASES[2])
	d.stage_up(2)
	eels = []
	gates = []
	for i in range(5):
		gates.append({"x": -2020.0 + 290.0 * i, "t0": i * 0.85, "of": 2.7, "u": 0.0})
	if not g.smoke:
		g.zoom_target = 0.9

# --------------------------------------------------------------- inside it

## Its throat: bones on either side shut like teeth, in time with its heart.
func _gullet(dt: float):
	var m := me()
	d.drag = Vector2(34.0, 0.0)                 # it swallows
	if fposmod(t, 1.35) < dt:
		beat = 1.0
		g.audio.play("ray_nova", h.at, 0.0, 0.3)
	for q in gates:
		var was := float(q.u)
		q.u = fposmod(t + float(q.t0), float(q.of))
		if absf(m.x - float(q.x)) > 1200.0:
			continue
		if float(q.u) >= 1.75 and was < 1.75:
			g.audio.play("break", h.at + Vector2(float(q.x), m.y), -4.0, 0.9)
			d.landed.erase("gate")
		if float(q.u) >= 1.70 and absf(m.x - float(q.x)) < 30.0:
			d.blow(0.15, Vector2(q.x, m.y), "gate", Vector2(signf(m.x - float(q.x) + 0.01) * 380.0, 0.0), "")
	if m.x > -500.0:
		stage = "fight"
		gates = []
		d.drag = Vector2.ZERO
		seq = []
		si = 0
		last = -1
		breathe = 1.2
		d.title("ITS HEART")
		d.hint("The bones over it open between its blows: shoot it then", "heart")
		if not g.smoke:
			g.zoom_target = 0.82

## How far the bones of gate q are shut, 0 to 1.
static func jaws(u: float) -> float:
	return smoothstep(1.45, 1.72, u) * (1.0 - smoothstep(2.25, 2.7, u))

func _pulse(sec := 0.0):
	beat = 1.0
	d.quake(3.0 + sec)
	g.audio.play("ray_nova", h.at, 3.0, 0.32)

func _close(dt: float, to: float):
	shut = move_toward(shut, to, dt * 2.4)

func _m_beat(dt: float):
	_close(dt, 1.0)
	var every := 1.5
	var n := int(mt / every)
	var u := fmod(mt, every)
	if n < 3:
		if once("g%d" % n):
			var g0 := me().angle() + rng.randf_range(0.45, 0.9) * (1.0 if rng.randf() < 0.5 else -1.0)
			told["gaps"] = [g0, g0 + PI + rng.randf_range(-0.4, 0.4)]
		if u > 1.0 and once("r%d" % n):
			rings.append({"r": 100.0, "gaps": told.gaps.duplicate(), "id": "ring%d" % n})
			_pulse(3.0)
	elif rings.is_empty():
		done(0.2)

const GAP_W := 0.42
func _rings(dt: float):
	var i := rings.size() - 1
	while i >= 0 and i < rings.size():
		var q: Dictionary = rings[i]
		q.r = float(q.r) + 300.0 * dt
		var m := me()
		if absf(m.length() - float(q.r)) < 17.0:
			if not q.gaps.any(func(o): return absf(wrapf(m.angle() - float(o), -PI, PI)) < GAP_W):
				d.blow(0.2, Vector2.ZERO, str(q.id), m.normalized() * 240.0, "")
			elif not q.has("done") and not d.landed.has(str(q.id)):
				q.done = true
				d.passed(str(q.id))
		if float(q.r) > 640.0:
			rings.remove_at(i)
		i -= 1

## Fire along the cords it hangs by: they warn, burn, and come round.
func _m_cords(dt: float):
	_close(dt, 1.0)
	var k := 4 if d.tier < 4 else 5
	if ms == 0:
		ms = 1
		told["a"] = me().angle() + PI / k
		told["way"] = 1.0 if rng.randf() < 0.5 else -1.0
	var warn := tell + 0.35
	var u := clampf(mt / warn, 0.0, 1.0)
	var on := mt >= warn
	var turn := 0.0 if not on else float(told.way) * 0.52 * (mt - warn)
	spokes = range(k).map(func(i): return [float(told.a) + TAU * i / k + turn, u, on])
	if on:
		if once("fire"):
			_pulse(4.0)
			d.roar(0.5)
		d.rumble(0.8)
		var m := me()
		if m.length() > 90.0:
			for s in spokes:
				var dir := Vector2.from_angle(float(s[0]))
				if m.dot(dir) > 0.0 and absf(m.dot(dir.orthogonal())) < 21.0:
					if not d.gone():
						d.landed.erase("cord")
					d.blow(0.17, Vector2.ZERO, "cord", dir.orthogonal() * signf(m.dot(dir.orthogonal())) * 300.0, "")
	if mt > warn + 3.2:
		done(0.2)

func _m_spurt(dt: float):
	_close(dt, 1.0)
	var every := 0.85
	var n := int(mt / every)
	if n < 4 and once("s%d" % n):
		_pulse()
		var k := 11
		for i in range(k):
			var a := TAU * i / k + n * 0.29 + me().angle()
			globs.append({"p": Vector2.from_angle(a) * 96.0, "v": Vector2.from_angle(a) * (205.0 + 18.0 * d.tier), "t": 0.0, "r": 13.0, "id": "glob%d" % n})
		strike(_ahead(0.7), 60.0, 1.05, "fire")
	if n >= 5:
		done(0.2)

func _globs(dt: float):
	var i := globs.size() - 1
	while i >= 0 and i < globs.size():
		var q: Dictionary = globs[i]
		q.t = float(q.t) + dt
		q.p += (q.v as Vector2) * dt
		var gone: bool = h.rock(q.p) > -10.0 or float(q.t) > 5.0
		if me().distance_to(q.p) < float(q.r) + 12.0:
			d.blow(0.12, q.p, str(q.id), (q.v as Vector2).normalized() * 160.0, "")
			gone = true
		if i < globs.size() and gone:
			globs.remove_at(i)
		i -= 1

func _m_brood(dt: float):
	_close(dt, 1.0)
	if ms == 0:
		ms = 1
		_pulse(3.0)
		for i in range(3 + d.tier / 2):
			var a := me().angle() + PI + (i - 1.5) * 0.6
			_eel(Vector2.from_angle(a) * 120.0, a, "hunt")
	if mt > 3.2 or eels.is_empty() and mt > 0.8:
		done(0.2)

func _m_bare(dt: float):
	if ms == 0:
		ms = 1
		_lie_open(4.8 - 0.2 * d.tier, "Its heart is bare: everything you have")
		d.growl()
	_close(dt, 0.0 if open_t > 0.5 else 1.0)
	if fposmod(mt, 0.62) < dt:
		_pulse(-2.0)
	if open_t <= 0.0:
		done(0.35)

# ------------------------------------------------------------------- eels

const EEL_N := 7
const EEL_GAP := 24.0
func _eel(q: Vector2, a: float, st: String):
	var L := PackedVector3Array()
	for i in range(EEL_N):
		L.append(v3(q - Vector2.from_angle(a + 0.35 * sin(i * 1.3)) * EEL_GAP * i, -12.0))
	eels.append({"pts": L, "a": a, "hp": top * 0.010, "st": st, "t": rng.randf() * 6.0, "id": "eel%d" % rng.randi(), "flash": 0.0})

func _eels(dt: float):
	var i := eels.size() - 1
	while i >= 0 and i < eels.size():
		var e: Dictionary = eels[i]
		e.t = float(e.t) + dt
		e.flash = maxf(0.0, float(e.flash) - dt * 5.0)
		if e.st != "sleep":
			var L: PackedVector3Array = e.pts
			var o := v2(L[0])
			var to := me() - o
			var want := to.angle() if e.st == "hunt" else (-to).angle()
			e.a = rotate_toward(float(e.a), want + 0.5 * sin(float(e.t) * 7.0), dt * 2.7)
			var v: float = 236.0 + 10.0 * d.tier
			o += Vector2.from_angle(float(e.a)) * v * dt
			var c: Array = h.clear(o, 12.0)
			L[0] = v3(c[0], -4.0 + 6.0 * sin(float(e.t) * 3.0))
			for k in range(1, L.size()):
				var u := L[k] - L[k - 1]
				if u.length() > EEL_GAP:
					L[k] = L[k - 1] + u.normalized() * EEL_GAP
			e.pts = L
			if e.st == "hunt" and to.length() < 24.0:
				d.landed.erase(e.id)
				d.blow(0.055, o, str(e.id), to.normalized() * 60.0, "")
				e.st = "turn"
				e.until = float(e.t) + 1.3
			elif e.st == "turn" and float(e.t) > float(e.until):
				e.st = "hunt"
		i -= 1

# --------------------------------------------------------------- its body, you

## It is a wall wherever it lies at your height, and its head is a blow.
func _touch():
	var m := me()
	var L := body.line
	if L.size() < 4 or d.gone():
		return
	var look := body.look if body.neck else (L[0] - L[2]).normalized()
	var o := v2(L[0]) + v2(look) * 120.0
	var hits := move == "rake" and ms == 2 or move == "snap" and ms == 3 and mt < 0.27
	if hits and absf(L[0].z) < 95.0 and Geometry2D.get_closest_point_to_segment(m, v2(L[0]), o).distance_to(m) < REACH + 2.0:
		var side := v2(look).orthogonal() * signf((m - o).dot(v2(look).orthogonal()) + 0.001)
		d.blow(0.27 if move == "rake" else 0.23, o, "head", side * 540.0 + v2(look) * 200.0, "")
	var near := INF
	var at := Vector2.ZERO
	for i in range(0, mini(L.size(), int(Body.along(Body.LONG) / Trail.STEP))):
		var q := L[i]
		if q.z > 58.0 or q.z < -66.0:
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
			d.blow(0.06, at, "rub%d" % int(t * 1.6), n * 260.0, "")

## Where a shot at q lands: a length, -1 its throat, EEL + n, ANTLER + 0 or 1,
## HEART, or -2 for nowhere.
func struck(q: Vector2) -> int:
	for i in range(eels.size()):
		var L: PackedVector3Array = eels[i].pts
		for k in range(0, L.size(), 2):
			if v2(L[k]).distance_squared_to(q) < 340.0:
				return EEL + i
	if inside:
		return HEART if q.length() < 92.0 and stage == "fight" else -2
	var L := body.line
	if stage == "tunnel" or L.size() < 4:
		return -2
	if body.neck:
		for i in range(2):
			if float(horns[i]) > 0.0:
				var w := Body.head_way(body.look, Vector3(0, 0, 1))
				var foot := Body.on_skull(body.tip, w, gape, Vector3(-0.2, 0.5 if i == 0 else -0.5, 0.9))
				if Geometry2D.get_closest_point_to_segment(q, seen(foot), seen(horn_at(i))).distance_to(q) < 24.0:
					return ANTLER + i
	if gape > 0.45:
		var look := body.look if body.neck else (L[0] - L[2]).normalized()
		if seen(L[0] + look * 105.0).distance_to(q) < 50.0:
			return -1
	var best := (R * 0.92) * (R * 0.92)
	var k := -2
	var on := 0.0
	var l := 0.0
	for i in range(L.size()):
		if i > 0:
			l += L[i - 1].distance_to(L[i])
		if l > Body.along(Body.LONG):
			break
		if L[i].z < SEA + 8.0 or L[i].z > 250.0:
			continue
		var e := seen(L[i]).distance_squared_to(q)
		if e < best:
			best = e
			on = l
			k = 0
	if k == -2:
		return -2
	return clampi(roundi((on - Body.along(0)) / Body.GAP), 0, Body.LONG - 1)

func cluster(i: int) -> int:
	for c in range(CLUSTERS.size()):
		if i >= int(CLUSTERS[c]) - 1 and i <= int(CLUSTERS[c]) + 2 and c < pools.size() and float(pools[c]) > 0.0:
			return c
	return -1

func shot(i: int, amt: float):
	if i >= EEL and i < ANTLER:
		_hit_eel(i - EEL, amt)
		return
	if stage != "fight":
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	if i == HEART:
		if not inside:
			return
		hot[HEART] = 1.0
		_lose(amt * (lerpf(1.0, SHUT, smoothstep(0.1, 0.6, shut)) * 1.25))
		return
	if i >= ANTLER:
		snap_horn(i - ANTLER, amt)
		return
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

func _hit_eel(i: int, amt: float):
	if i >= eels.size():
		return
	var e: Dictionary = eels[i]
	e.hp = float(e.hp) - amt
	e.flash = 1.0
	if e.st == "sleep":
		e.st = "hunt"
	if float(e.hp) <= 0.0:
		var q := v2(e.pts[1])
		eels.remove_at(i)
		d.burst(q, 26.0)
		for k in range(6):
			g.fx_spark(q + h.at + Vector2.from_angle(k * 1.05) * 12.0, GOLD, 7.0)

func wound(c: int, amt: float):
	if stage != "fight" or inside or c >= pools.size() or float(pools[c]) <= 0.0:
		return
	amt *= OPEN if open_t > 0.0 else CLENCH
	amt = minf(amt, float(pools[c]))
	hot[int(CLUSTERS[c])] = 1.0
	hot[int(CLUSTERS[c]) + 1] = 1.0
	pools[c] = float(pools[c]) - amt
	_lose(amt)
	if float(pools[c]) <= 0.5:
		pools[c] = 0.0
		_lose(top * BURST)
		flash = 1.0
		_burst_at(seen(body.place(Body.along(int(CLUSTERS[c])))), "LAMPS OUT  %d left" % left())

func snap_horn(i: int, amt: float):
	if stage != "fight" or inside or float(horns[i]) <= 0.0:
		return
	amt = minf(amt * (OPEN if open_t > 0.0 else 1.0), float(horns[i]))
	horns[i] = float(horns[i]) - amt
	hot[0] = 0.6
	_lose(amt)
	if float(horns[i]) <= 0.5:
		horns[i] = 0.0
		flash = 1.0
		_burst_at(seen(horn_at(i)), "ANTLER BROKEN" if sparks() > 0 else "BOTH ANTLERS BROKEN")
		bolt(horn_at(i), v3(me().lerp(v2(horn_at(i)), 0.7), 0), 0.4, 1.4)

func _burst_at(q: Vector2, line: String):
	for k in range(14):
		g.fx_spark(q + h.at + Vector2.from_angle(k * 2.4) * (12.0 + k * 3.0), GOLD, 9.0)
	g.blasts.shock(q + h.at, 240.0, 0.8, GOLD)
	d.quake(8.0)
	d.roar(0.7)
	d.say(line, q)

func left() -> int:
	return pools.filter(func(q): return float(q) > 0.0).size()

func _lose(amt: float):
	if stage != "fight":
		return
	# outside it never dies: it has a third of its life where you can't reach
	hp = maxf(hp - amt, 0.0 if inside else top * PHASES[2])
	if not inside and left() == 0:
		hp = top * PHASES[2]
	if hp <= 0.0:
		_die()

func _targets():
	var n := CLUSTERS.size()
	var on := stage == "fight"
	var off := h.at + Vector2(0, 30000) as Vector2
	for c in range(targets.size()):
		var s: Dictionary = targets[c]
		var ok := false
		var q := Vector3.ZERO
		if c < n:
			if on and not inside and float(pools[c]) > 0.0 and body.line.size() > 4:
				q = body.place(Body.along(int(CLUSTERS[c])) + Body.GAP * 0.5)
				ok = q.z > SEA + 8.0 and q.z < 250.0
		elif c < n + 2:
			ok = on and not inside and body.neck and float(horns[c - n]) > 0.0 and move in ["storm", "sweep", "snap", "gale"] and ms >= 2
			if ok:
				q = (horn_at(c - n) + body.tip) * 0.5
				ok = q.z > SEA
		elif c == n + 2:
			ok = on and not inside and gape > 0.6 and body.neck and body.tip.z > -200.0
			q = body.tip + body.look * 105.0 if ok else q
		else:
			ok = on and inside and shut < 0.45
		s.disabled = not ok
		s.p = seen(q) + h.at if ok else off
		s.hp = maxf(1.0, (float(pools[c]) if c < n else hp) if ok else 1.0)

# ------------------------------------------------------------------- the end

func _die():
	stage = "dying"
	ms = 0
	mt = 0.0
	told = {}
	for L in [marks, globs, waves, rings, spokes, eels]:
		L.clear()
	lane = []
	open_t = 0.0
	d.drag = Vector2.ZERO
	d.roar(1.6)
	d.quake(14.0)

func _dying(dt: float):
	mt += dt
	d.safe_t = maxf(d.safe_t, 0.5)
	if ms == 0:
		# its heart goes, and takes the roof with it
		shut = move_toward(shut, 0.0, dt * 3.0)
		beat = 0.6 + 0.4 * sin(t * 30.0)
		told["n"] = float(told.get("n", 0.0)) - dt
		if float(told.n) <= 0.0:
			told["n"] = 0.12
			var q := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 90.0)
			d.burst(q, rng.randf_range(24.0, 60.0))
			for k in range(5):
				g.fx_spark(q + h.at + Vector2.from_angle(k * 1.26) * 26.0, GOLD, 9.0)
			d.quake(6.0)
		if mt > 1.7 and once("out"):
			g.flash(Color(1.0, 0.85, 0.6), 1.0)
			g.blasts.shock(h.at, 800.0, 1.2, GOLD)
			d.dark(_burst_out)
		return
	# you are out through its side, and it comes up for the last time
	run(lerpf(780.0, 150.0, smoothstep(1.5, 4.5, mt)) if body.left() > 8.0 else 0.0, dt)
	gape_to = 1.0 if mt < 3.6 else 0.35
	spread_to = 1.1 if mt < 3.0 else 0.2
	lit = clampf(1.0 - (mt - 2.2) / 3.4, 0.0, 1.0)
	if mt > 0.3 and once("up"):
		splash(Vector2(620, 40), 1.6)
		d.roar(1.6)
	told["n"] = float(told.get("n", 0.0)) - dt
	if mt > 0.8 and mt < 5.2 and float(told.n) <= 0.0:
		told["n"] = 0.16
		var at := body.place(Body.along(rng.randi() % 30))
		if at.z > SEA:
			for k in range(5):
				g.fx_spark(seen(at) + h.at + Vector2.from_angle(k * 1.26) * 26.0, GOLD, 9.0)
			d.quake(3.0)
	if mt > 4.0:
		for i in range(body.trail.size()):
			body.trail[i].z -= dt * 26.0 * minf(1.0, (mt - 4.0))
		body.head.z -= dt * 30.0 * minf(1.0, (mt - 4.0))
	if mt > 5.4 and once("end"):
		g.blasts.shock(v2(body.head) + h.at, 700.0, 1.4, GOLD)
		d.quake(12.0)
	if mt > 6.4:
		stage = "dead"
		d.won()

func _burst_out():
	inside = false
	d.swap(Sea, "reef", Vector2(-120, 330))
	h = d.h
	g.S.velocity = Vector2(-120, 160)
	ms = 1
	mt = 0.0
	told = {}
	flares = []
	bolts = []
	puffs = []
	_sink_at(Vector2(640, 40))
	body.send([v3(Vector2(620, 40), -180), v3(Vector2(590, 20), 40), v3(Vector2(470, -70), 150), v3(Vector2(250, -180), 140), v3(Vector2(-20, -200), 60), v3(Vector2(-280, -130), 4), v3(Vector2(-470, -20), -26)])

# --------------------------------------------------------------- small things

func _drift(dt: float):
	for L in [bolts, flares]:
		for i in range(L.size() - 1, -1, -1):
			L[i].t = float(L[i].t) - dt
			if float(L[i].t) <= 0.0:
				L.remove_at(i)
	for i in range(puffs.size() - 1, -1, -1):
		var q: Dictionary = puffs[i]
		q.t = float(q.t) + dt
		q.v.z = float(q.v.z) - 520.0 * dt
		q.p += (q.v as Vector3) * dt
		if (q.p as Vector3).z < SEA - 50.0:
			puffs.remove_at(i)

# --------------------------------------------------------------------- drawing

func looks() -> Dictionary:
	var o := {"t": t, "open": gape, "sore": sore() if stage != "dead" else {}, "broken": broken(), "antlers": [float(horns[0]) > 0.0, float(horns[1]) > 0.0], "lit": lit, "flash": flash * 0.6, "hot": hot,
		"spread": spread, "flap": flap, "charge": 0.45 * float(told.get("charge", 0.0)) * (0.6 + 0.4 * sin(t * 40.0)), "sea": SEA}
	if stage == "tunnel":
		o.sore = {}
	if body.neck:
		o.look = body.look
	if lit < 0.98:
		var b: Dictionary = o.broken
		for i in range(Body.LONG):
			if i > lit * Body.LONG:
				b[i] = true
	return o

func draw(v, under: bool):
	if inside:
		return
	var c := v3(h.at)
	var o := looks()
	o.under = under
	if body.line.size() >= 4:
		Body.draw(v, PackedVector3Array(Array(body.line).map(func(q): return q + c)), o)
	if not tail_.is_empty():
		o.merge({"skip": Body.LONG - 18, "head": false, "sore": {}, "hot": {}}, true)
		Body.draw(v, PackedVector3Array(Array(_tail_line()).map(func(q): return q + c)), o)

func draw_rest(v):
	var c := v3(h.at)
	for e in eels:
		Body.eel(v, PackedVector3Array(Array(e.pts).map(func(q): return q + c)), float(e.flash), -INF, 1.15)
	var tint: Color = v.energy(WIRE)
	for q in bolts:
		Energy.bolt(v, v2(q.a) + h.at, v2(q.b) + h.at, tint, int(t * 22.0) * 7 + int(q.a.x), float(q.w), q.a.z, 0.0, null, q.b.z)
	if inside:
		_draw_heart(v)
		return
	# between the ribs, and between its antlers
	for q in gates:
		var u := float(q.get("u", 0.0))
		var o: Vector2 = q.a
		var e: Vector2 = q.b
		if not g.drawer.visible((o + e) * 0.5 + h.at, 320.0):
			continue
		if u > 2.1:
			Energy.bolt(v, o + h.at, e + h.at, tint, int(t * 20.0), 1.25, 14.0, 26.0)
			Energy.bolt(v, o + h.at, e + h.at, tint, int(t * 17.0) + 90, 0.8, 4.0, 40.0)
		elif u > 1.0:
			var k := (u - 1.0) / 1.1 * 0.32
			Energy.bolt(v, o + h.at, o.lerp(e, k) + h.at, tint, int(t * 20.0), 0.7, 14.0, 6.0)
			Energy.bolt(v, e + h.at, e.lerp(o, k) + h.at, tint, int(t * 18.0) + 40, 0.7, 14.0, 6.0)
	var ch := float(told.get("charge", 0.0))
	if body.neck and sparks() > 0 and (ch > 0.1 or fposmod(t, 1.7) < 0.16) and body.tip.z > SEA:
		var a := horn_at(0)
		var b := horn_at(1)
		if sparks() < 2:
			var i := 0 if float(horns[0]) > 0.0 else 1
			a = horn_at(i)
			b = a + Vector3(30.0 * sin(t * 9.0), 40.0, -60.0)
		Energy.bolt(v, v2(a) + h.at, v2(b) + h.at, tint, int(t * 24.0), 0.6 + 0.6 * ch, a.z, 12.0, null, b.z)
	for s in spokes:
		if s[2]:
			var from := horn_at(0).lerp(horn_at(1), 0.5) if sparks() == 2 else body.tip + Vector3(0, 0, 40)
			var dir := Vector2.from_angle(float(s[0]))
			Energy.bolt(v, v2(from) + h.at, base + dir * 330.0 + h.at, tint, int(t * 26.0), 1.4, from.z, 0.0, null, 6.0)
			Energy.bolt(v, base + dir * 330.0 + h.at, base + dir * 1250.0 + h.at, tint, int(t * 26.0) + 5, 1.4, 6.0)
			Energy.bolt(v, base + dir * 60.0 + h.at, base + dir * 1100.0 + h.at, tint, int(t * 23.0) + 50, 0.8, 10.0)

func _draw_heart(v):
	var c := v3(h.at)
	for q in gates:
		if not g.drawer.visible(Vector2(float(q.x), me().y) + h.at, 260.0):
			continue
		var k := jaws(float(q.u))
		var y0 := _throat(float(q.x))
		for s: float in [-1.0, 1.0]:
			for j in range(3):
				# three bones a side, hinged on the wall, their points meeting in the middle
				var foot := Vector3(float(q.x) + (j - 1) * 25.0, y0.x + s * y0.y * 1.02, -14.0 + 20.0 * j)
				# (they lie back along the wall, and swing in)
				var a := lerpf(1.42 - 0.10 * j, 0.0, k)
				var dir := Vector3(sin(a), -s * cos(a), 0.12 + 0.25 * sin(a)).normalized()
				v.put_limb("vx_dp_levi_claw", foot + c, Body.Limbs.aim(dir, Vector3(0, -s * -0.4, 1)), Vector3(-46, 0, 8), 1.28, 0.25 * beat if k > 0.05 else 0.0)
	if stage != "gullet" or me().x > -1500.0:
		var s := 1.18 * (1.0 + 0.085 * beat)
		var over := Body.Limbs.aim(Vector3(cos(0.12 * sin(t)), 0.12 * sin(t), 0.0))
		if ms == 0 or stage != "dying" or mt < 1.9:
			v.put_limb("vx_dp_levi_heart", c + Vector3(0, 0, 0), over, Vector3(0, 0, 40), s * 1.1, clampf(float(hot.get(HEART, 0.0)) * 0.7 + 0.25 * beat, 0.0, 1.0), h.at.y)
		for i in range(7):
			var a := i * TAU / 7.0 + 0.2
			var o := Vector2.from_angle(a)
			var lift := lerpf(1.45, 0.28, shut) - 0.10 * beat
			var foot := v3(o * lerpf(104.0, 92.0, shut), -48.0)
			# out and up, then in over the top of it
			var dir := v3(o * -cos(lift), sin(lift)).normalized()
			v.put_limb("vx_dp_levi_claw", foot + c, Body.Limbs.aim(dir, v3(o, 0.35)), Vector3(-46, 0, 8), 1.22, 0.0, h.at.y + o.y * 70.0 + 14.0)
	for q in globs:
		Energy.orb(v, (q.p as Vector2) + h.at, float(q.r), v.energy(Color(1.0, 0.45, 0.12)), t + float(q.p.x))
	var hot_: Color = v.energy(Color(1.0, 0.55, 0.15))
	for s in spokes:
		if s[2]:
			var dir := Vector2.from_angle(float(s[0]))
			Energy.beam(v, dir * 92.0 + h.at, dir * h.reach(dir * 150.0, dir, 700.0) + dir * 150.0 + h.at, hot_, t, 13.0, 4.0, "jet")
	for q in rings:
		var r := float(q.r)
		var n := int(TAU * r / 34.0)
		for i in range(n):
			var an := TAU * i / n
			if q.gaps.any(func(o): return absf(wrapf(an - float(o), -PI, PI)) < GAP_W):
				continue
			var w := Vector2.from_angle(an) * r
			if h.rock(w) < 0.0 and g.drawer.visible(w + h.at, 60.0):
				Energy.mid(v, "vx_fx_bolt_%d" % ((i * 5 + int(t * 14.0)) % 6), w + h.at, 6.0 + 5.0 * sin(an * 9.0 + t * 8.0), an + PI * 0.5, 1.0, hot_)

## The middle of its throat at x, and how wide it is either side.
func _throat(x: float) -> Vector2:
	var best := INF
	var o := Vector2(0, 170)
	for q in h.d.way:
		if absf(float(q[0]) - x) < best:
			best = absf(float(q[0]) - x)
			o = Vector2(float(q[1]), float(q[2]))
	return o

func lamps(v):
	for q in flares:
		var u := float(q.t) / float(q.of)
		h.lamp(q.p, float(q.r), q.c, float(q.k) * u)
		if v != null:
			v.add_light(v2(q.p) + h.at, maxf(20.0, float(q.p.z)), float(q.r) * 0.8, q.c, float(q.k) * u * 0.7)
	if inside:
		_lamps_in(v)
		return
	var L := body.line
	var broke := broken()
	for w in waves:
		var dir: Vector2 = w.dir
		for i in range(-7, 8):
			var y := i * 84.0
			if w.gaps.any(func(q): return absf(y - float(q)) < GAP_L + 16.0):
				continue
			var q: Vector2 = (w.o as Vector2) + dir * float(w.x) + dir.orthogonal() * y
			if h.rock(q) < 30.0:
				h.foam(q, 128.0, 2.0 * smoothstep(40.0, 170.0, float(w.x)))
				if absi(i) < 3:
					h.lamp(v3(q, 40.0), 190.0, WIRE, 0.5)
	var eye := me()
	var c: Array = []
	for i in range(0, mini(L.size(), int(Body.along(Body.LONG) / Trail.STEP)), 5):
		var q := L[i]
		if q.z < SEA - 260.0 or v2(q).distance_to(eye) > 1400.0:
			continue
		var k := clampi(int((i * Trail.STEP - Body.along(0)) / Body.GAP), 0, Body.LONG - 1)
		if k <= lit * Body.LONG:
			c.append([v2(q).distance_to(eye), q, 0.16 if broke.has(k) else 0.55])
	c.sort_custom(func(x, y): return x[0] < y[0])
	var pulse := 1.0 + (0.35 + 0.3 * sin(t * 9.0) if open_t > 0.0 else 0.0)
	var under := 0
	for i in range(c.size()):
		var q: Vector3 = c[i][1]
		var sunk := smoothstep(SEA - 20.0, SEA - 170.0, q.z)
		if i < 13:
			h.lamp(q + Vector3(0, 0, lerpf(-10.0, 0.0, sunk)), lerpf(270.0, 430.0, sunk), GOLD, float(c[i][2]) * pulse * lerpf(1.0, 1.7, sunk))
		if v != null and i < 4 and q.z > SEA:
			v.add_light(v2(q) + h.at, 50.0, 240.0, GOLD, 0.28 * pulse)
		if q.z < SEA + 40.0 and q.z > SEA - 200.0 and under < 7:
			under += 1
			h.swell(v2(q), 118.0, 46.0 * (1.0 - absf(q.z - SEA + 40.0) / 200.0))
	for i in range(0, mini(L.size(), int(Body.along(Body.LONG) / Trail.STEP)), 3):
		var near := 1.0 - absf(L[i].z - SEA) / (R * 1.35)
		h.foam(v2(L[i]) + Vector2(0, lerpf(20.0, 74.0, smoothstep(SEA, SEA + 50.0, L[i].z))), 104.0 + 26.0 * _lot(i), clampf(near * 1.9, 0.0, 0.9))
	for q in puffs:
		var o: Vector3 = q.p
		h.foam(Vector2(o.x, o.y - (o.z - SEA) * tan(deg_to_rad(38.0))), float(q.r) * (1.0 + float(q.t) * 0.7), clampf(1.5 - float(q.t), 0.0, 1.0))
	if glow.z > 0.02:
		h.lamp(Vector3(glow.x, glow.y, SEA - 60.0), 250.0 + 230.0 * glow.z, GOLD, 4.2 * glow.z * (0.86 + 0.14 * sin(t * 26.0)))
		h.swell(Vector2(glow.x, glow.y), 150.0, 62.0 * glow.z)
	if gape > 0.3 and not L.is_empty() and L[0].z > SEA - 180.0:
		var look := body.look if body.neck else (L[0] - L[2]).normalized()
		h.lamp(L[0] + look * 120.0, 330.0, Color(1.0, 0.60, 0.25), 0.9 * gape)
	if not lane.is_empty():
		for i in range(4):
			h.lamp(v3((lane[0] as Vector2).lerp(lane[1], (i + 0.7) / 4.4), SEA - 50.0), 210.0, GOLD, 0.8 * float(lane[2]))
	if not tail_.is_empty() and float(tail_.out) > 0.05:
		h.foam(tail_.q, 150.0, float(tail_.out))
		if float(tail_.u) >= 1.0:
			for i in range(5):
				h.foam((tail_.q as Vector2) + (tail_.way as Vector2) * 120.0 * (i + 1), 120.0, 0.7)
	var ch := float(told.get("charge", 0.0))
	if ch > 0.05 and body.neck:
		h.lamp(horn_at(0).lerp(horn_at(1), 0.5), 420.0, WIRE, ch * (0.9 + 0.35 * sin(t * 38.0)))
		if v != null:
			v.add_light(v2(body.tip) + h.at, 130.0, 300.0, WIRE, 0.6 * ch)
	for s in spokes:
		if s[2]:
			for i in range(3):
				h.lamp(v3(base + Vector2.from_angle(float(s[0])) * (240.0 + 280.0 * i), 0), 260.0, WIRE, 0.9)
	for q in gates:
		var u := float(q.get("u", 0.0))
		if u > 1.0 and u <= 2.1:
			h.lamp(v3(q.a, 20), 190.0, WIRE, 0.5 * (u - 1.0))
			h.lamp(v3(q.b, 20), 190.0, WIRE, 0.5 * (u - 1.0))
		elif u > 2.1:
			h.lamp(v3((q.a as Vector2).lerp(q.b, 0.5), 20), 400.0, WIRE, 1.0 + 0.3 * sin(t * 50.0))
	for e in eels:
		if v2(e.pts[0]).distance_to(eye) < 700.0:
			h.lamp((e.pts[2] as Vector3) + Vector3(0, 0, 20), 150.0, GOLD, 0.45)
	# lightning far down in it, for nobody
	var far := fposmod(t * 0.37, 1.0)
	if far < 0.05 + 0.05 * h.wild and stage != "dead":
		var k := int(t * 0.37)
		h.lamp(v3(eye + Vector2.from_angle(float(hash(k) % 628) * 0.01) * (260.0 + hash(k * 3) % 420), SEA - 120.0), 560.0, WIRE, 1.1 * (0.5 + 0.5 * sin(t * 60.0)))

static func _lot(i: int) -> float:
	return Body.Worm.lot(i, 12)

func _lamps_in(v):
	var k := 0.75 + 0.75 * beat
	h.lamp(Vector3(0, 0, 90), 620.0, Color(1.0, 0.52, 0.2), k * (1.25 - 0.45 * shut))
	h.lamp(Vector3(0, 20, -40), 330.0, Color(1.0, 0.36, 0.14), k)
	if v != null:
		v.add_light(h.at + Vector2(0, 60), 40.0, 460.0, Color(1.0, 0.55, 0.25), 0.55 * k)
	# the light in its veins runs to its heart
	for i in range(5):
		var x := fposmod(t * 520.0 + i * 460.0, 2300.0) - 2400.0
		if absf(x - me().x) < 900.0 and x < -260.0:
			h.lamp(Vector3(x, _throat(x).x + 40.0 * sin(i * 2.4), -50.0), 230.0, GOLD, 0.62)
	for q in globs.slice(0, 7):
		h.lamp(v3(q.p, 6), 120.0, Color(1.0, 0.5, 0.18), 0.6)
	for s in spokes:
		for i in range(2):
			h.lamp(v3(Vector2.from_angle(float(s[0])) * (190.0 + 170.0 * i), -20), 190.0, Color(1.0, 0.5, 0.18), 0.9 if s[2] else 0.5 * float(s[1]))

func draw_flat(ci: CanvasItem):
	var at: Vector2 = h.at
	if not lane.is_empty() and (lane[0] as Vector2).distance_to(lane[1]) > 1.0:
		var f: Vector2 = (lane[0] as Vector2) + at
		var e: Vector2 = (lane[1] as Vector2) + at
		var u := float(lane[2])
		var n := (e - f).normalized().orthogonal()
		var w := R * (0.35 + 0.65 * u)
		ci.draw_colored_polygon(PackedVector2Array([f - n * w, f + n * w, e + n * w, e - n * w]), Color(GOLD, 0.04 + 0.08 * u))
		for s in [-1.0, 1.0]:
			ci.draw_dashed_line(f + n * w * s, e + n * w * s, Color(GOLD, 0.35 + 0.4 * u), 2.4, 16.0)
	if glow.z > 0.02 and move in ["breach", "flop", "swallow"]:
		ci.draw_arc(Vector2(glow.x, glow.y) + at, 128.0, 0, TAU, 48, Color(GOLD, 0.25 + 0.55 * glow.z), 2.4)
	for m in marks:
		var u := 1.0 - float(m.t) / float(m.of)
		var q: Vector2 = (m.p as Vector2) + at
		var col := WIRE if str(m.k) == "bolt" else Color(1.0, 0.62, 0.35)
		ci.draw_circle(q, float(m.r) * u, Color(col, 0.10 + 0.10 * u))
		ci.draw_arc(q, float(m.r), 0, TAU, 40, Color(col, 0.35 + 0.5 * u), 2.4)
	for s in spokes:
		if not s[2]:
			var dir := Vector2.from_angle(float(s[0]))
			var o := at if inside else base + at
			var far: float = h.reach(dir * 150.0, dir, 700.0) + 150.0 if inside else 1250.0
			ci.draw_line(o + dir * 90.0, o + dir * far, Color(GOLD if inside else WIRE, 0.15 + 0.55 * float(s[1])), 2.0 + 3.0 * float(s[1]))
	if inside and move == "beat" and told.has("gaps"):
		var u := fmod(mt, 1.5)
		for q in told.gaps:
			ci.draw_arc(at, 150.0, float(q) - GAP_W, float(q) + GAP_W, 20, Color(0.75, 0.95, 1.0, 0.7 * smoothstep(0.0, 0.6, u)), 4.0)

# ---------------------------------------------------------- the test player

func bot() -> Array:
	if on_way():
		return _bot_way()
	if stage != "fight":
		return [Vector2.ZERO, false, false, Vector2.INF]
	var m := me()
	var go := Vector2.ZERO
	var dash := false
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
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
	if glow.z > 0.1 and heed and not move in ["maw", "swallow"]:
		var o := m - Vector2(glow.x, glow.y)
		if o.length() < 260.0:
			go += (o.normalized() if o.length() > 4.0 else Vector2.RIGHT) * 3.0
			dash = dash or glow.z > 0.97 and o.length() < 150.0
	if heed:
		for q in marks:
			var o := m - (q.p as Vector2)
			if o.length() < float(q.r) + 45.0:
				go += (o.normalized() if o.length() > 1.0 else Vector2.RIGHT) * (3.0 - float(q.t))
				dash = dash or float(q.t) < 0.1 and o.length() < float(q.r)
		for q in globs:
			var o := m - (q.p as Vector2)
			if o.length() < 230.0 and (q.v as Vector2).dot(o) > 0.0:
				var n := (q.v as Vector2).normalized().orthogonal()
				var s := o.dot(n)
				if absf(s) < 40.0:
					go += n * signf(s + 0.01) * 2.0
		for w in waves:
			var o := m - (w.o as Vector2)
			var side := (w.dir as Vector2).orthogonal()
			var x := o.dot(w.dir) - float(w.x)
			if x > -30.0 and x < 620.0:
				var y := o.dot(side)
				var best := 9999.0
				for q in w.gaps:
					if absf(float(q) - y) < absf(best) and h.rock((w.o as Vector2) + (w.dir as Vector2) * (float(w.x) + x) + side * float(q)) < -20.0:
						best = float(q) - y
				if absf(best) < 9000.0 and absf(best) > 20.0:
					go += side * signf(best) * 3.0
				dash = dash or x < 26.0 and absf(best) > GAP_L
				break
		if inside and (not rings.is_empty() or move == "beat"):
			var gaps: Array = told.get("gaps", [])
			var near := INF
			for q in rings:
				if float(q.r) < m.length() + 20.0 and m.length() - float(q.r) < near:
					near = m.length() - float(q.r)
					gaps = q.gaps
			var best := 9.0
			for q in gaps:
				var da := wrapf(float(q) - m.angle(), -PI, PI)
				if absf(da) < absf(best):
					best = da
			if absf(best) < 9.0 and absf(best) > 0.12:
				go += m.normalized().orthogonal() * -signf(best) * 3.0
				go += m.normalized() * clampf((240.0 - m.length()) / 80.0, -1.0, 1.0)
			dash = dash or near < 24.0 and absf(best) > GAP_W
		for s in spokes:
			var o := m if inside else m - base
			var dir := Vector2.from_angle(float(s[0]))
			var off := o.dot(dir.orthogonal())
			if o.dot(dir) > 0.0 and absf(off) < 95.0:
				if s[2]:
					var turn := float(told.get("way", 1.0)) if inside else (1.0 if int(told.get("n", 0)) % 2 == 0 else -1.0)
					# it comes from one side: through it, or on ahead of it
					var ahead := off * turn > 0.0
					go += dir.orthogonal() * turn * (3.0 if not ahead or inside else -3.0)
					dash = dash or absf(off) < 44.0 and (not inside or absf(off) < 30.0)
				else:
					go += dir.orthogonal() * signf(off + 0.01) * 2.5
	if d.drag.length() > 10.0 and heed and move == "maw":
		go = -d.drag.normalized() * 3.0
		dash = d.drag.length() > 170.0 and base.distance_to(m) < 330.0
	if move == "snap" and ms == 3 and heed:
		go += (m - base).normalized().orthogonal() * 3.0
		dash = true
	if not inside:
		var near := INF
		var at := Vector2.ZERO
		for i in range(0, mini(body.line.size(), 108), 2):
			var z := body.line[i].z
			if z < -90.0 or z > 90.0:
				continue
			var q := v2(body.line[i])
			if q.distance_squared_to(m) < near:
				near = q.distance_squared_to(m)
				at = q
		near = sqrt(near)
		if near < REACH + 70.0:
			go += (m - at).normalized() * 2.6
	var best_t := Vector2.INF
	var bd := INF
	for e in eels:
		var q := v2(e.pts[0])
		if q.distance_to(m) < bd and e.st != "sleep":
			bd = q.distance_to(m)
			best_t = q
	for s in targets:
		if s.disabled:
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
		go += (Vector2(0, 230) - m) / 220.0
	if inside and m.length() < 170.0:
		go += m.normalized() * 2.0
	if h.rock(m) > -75.0:
		go += h.off(m) * 2.0
	return [go.limit_length(1.0), best_t != Vector2.INF and bd < 420.0, dash, best_t]

## Along the way, waiting out the lightning and the teeth.
func _bot_way() -> Array:
	var m := me()
	var x: float = h.along(m)[0]
	var to: Vector2 = h.way[mini(int(x / h.WAY) + 3, h.way.size() - 1)]
	var go := (to - m).normalized() * 0.8
	for q in gates:
		var u := float(q.get("u", 0.0))
		var far: float
		if stage == "gullet":
			far = float(q.x) - m.x
		else:
			var c: Vector2 = ((q.a as Vector2) + (q.b as Vector2)) * 0.5
			far = float(h.along(c)[0]) - x if c.distance_to(m) < 420.0 else -1.0
		var safe := u < 0.75 or u > 2.62 and stage == "gullet"
		if far > 0.0 and far < 190.0 and not safe:
			go = -(g.S.velocity as Vector2) * 0.01 if far > 90.0 else -go
	var best := Vector2.INF
	for e in eels:
		if e.st != "sleep" and v2(e.pts[0]).distance_to(m) < 420.0:
			best = v2(e.pts[0])
	return [go.limit_length(1.0), best != Vector2.INF, false, best]
