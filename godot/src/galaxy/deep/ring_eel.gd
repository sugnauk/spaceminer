extends RefCounted
## The Ring eel: how you catch it, race it, follow it through a mountain of ice
## and lead it into a gap it doesn't fit. deep/deep.gd has the ship and your
## tries; ring.gd the ice going by; eel_body.gd draws it. Positions count from the
## middle of what you see, x along the lane, y down; heights from your plane. It
## asks the same of the engine as moon_worm.gd.
##
## It never stops, so this fight is a race. Its head goes where a move sends it
## (`to`), and the rest of it goes where its head went: `trail` is kept in how far
## along the lane it was, so every swing runs back down its body as the ice goes
## by. Cold, it is crusted in ice and shut, and shots do next to nothing. Running
## flat out it has to open its vents, and those are its health. In the last third
## it lets you by and comes after you: only wedged in a gap does it hold still.

const Body := preload("res://src/galaxy/deep/eel_body.gd")
const Energy := preload("res://src/art/energy.gd")
const Goals := preload("res://src/galaxy/deep/goals.gd")

const NAME := "THE RING EEL"
const RED := Color(1.0, 0.34, 0.16)
const COLD := Color(0.62, 0.85, 1.0)
const COL := RED
const DEATH := ["THE RING EEL IS DEAD", "It burns out, and the planet takes it"]
const RISE := [[], ["ITS ICE IS GONE", "It will go through anything now. Stay in the hole it burns"], ["IT LETS YOU BY", "Now it hunts you: find a gap you fit and it doesn't"]]
const WAY_IN := "Get into its wake: it pulls you along"
const BLOWS := {}

const R := Body.R
const REACH := R + 11.0           # how near its middle line your hull gets
const EDGE_T := 2.0
const EDGE_K := 1.35
const CLUSTERS := [3, 7, 11, 15, 19, 24, 29, 34]     # the first of each pair of vents
const BAND := 0.075               # what a pair holds, of all it has
const BURST := 0.012              # and what losing it costs besides
const HIDE := 0.05                # of a shot that lands on ice or hide
const CLENCH := 0.30              # on a vent while it is shut
const OPEN := 1.6                 # and while it is open
const THROAT := 1.5
const PHASES := [1.0, 0.66, 0.33]
const FAST := 1150.0              # the lane goes by this fast ...
const SLOW := 720.0               # ... and the mountain this fast
const STEP := 20.0                # units between two points of the line
const KEEP := 5600.0              # how much of its trail is kept: its wake too
const WAKE := 105.0               # how far from the middle of it you still ride it
const LOST := -1010.0             # this far back, it has got away from you
const SIDE := 185.0               # where it runs when it runs beside you
const EDGE_Y := 306.0             # as near the ice as its middle goes

const SEQS := [
	[["slam", "shed", "flat"], ["jets", "slam", "flat"], ["shed", "jets", "flat"], ["pull", "flat"]],
	[["burrow", "flat"], ["slam", "ram", "flat"], ["pull", "jets", "flat"], ["shed", ["slam", 0.8], "flat"], ["burrow", "ram", "flat"]],
	[["bite", "bite", "gap"], ["breath", "bite", "gap"], ["ram", "breath", "gap"], ["bite", "ram", ["bite", 0.7], "gap"]],
]
const HINTS := {
	"slam": "It swings right across the lane: dash through it as it comes",
	"shed": "It shakes its ice off: find the gap in each row",
	"jets": "Its vents spit before they fire: stay between them",
	"flat": "Flat out it has to open its vents: draw level and shoot them",
	"pull": "It is getting away: tuck in behind its tail",
	"ram": "It breaks the ice ahead of it: keep out of the shadows",
	"burrow": "Follow it down the hole before the walls close behind you",
	"bite": "It bites down the line: get off it, or dash as it comes",
	"breath": "Its fire swings across: dash through it",
	"gap": "You fit through that gap. It doesn't",
}

## Which of its CLUSTERS glow in each stage (goals.gd).
const SETS := [[0, 1, 2, 3], [4, 5, 6, 7]]
## Said as you go in again.
const AGAIN := ["It can only be hurt when it burns. Stay level with it then", "Its vents glow before they fire. Fly between them", "Late on, lead it into the gap: you fit, it doesn't"]

var d                             # deep.gd
var g
var h                             # ring.gd
var rng := RandomNumberGenerator.new()
var goals: Goals
var t := 0.0
var stage := "tunnel"             # tunnel (catching it), fight, dying, dead
var hp := 1.0
var top := 1.0
var pools: Array = []             # what is left in each pair of vents
var targets: Array = []           # what your guns see: its vents, then its throat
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
var flare := 0.0
var heat := 0.0                   # 0 crusted in ice .. 1 bare and burning, from its head back
var heat_to := 0.0
var flash := 0.0
var hot := {}
var edge := 0.0
var tension := 0.0
var trace: Array = []
var told := {}
var hinted := {}

var q := Vector2(3300, 0)         # its head
var qv := Vector2.ZERO
var to := Vector2(3300, 0)
var pace := Vector2(500, 420)     # the most it does towards that, each way
var z := 0.0
var look := Vector3.RIGHT
var trail := PackedVector3Array() # x how far along the lane, y, z; oldest first
var line := PackedVector3Array()  # what is drawn: from its head back
var swim := 1.0                   # how much it wriggles
var close := 0.0                  # how near you are to catching it, 0..1
var laps := 0
var lane: Array = []              # a strip about to be hit: [from, to, 0..1]
var jets: Array = []              # {c, side, t, of, id}: a vent about to fire, and firing
var marks: Array = []             # {p, r, t, of}: a lump about to come down
var walls: Array = []             # {x, gap, wide, id, n}: rows of what it shed
var beam: Array = []              # its breath: [from, angle, on]
var chips: Array = []             # {p: Vector3, v: Vector3, s, k, t}: ice off its back
var flares: Array = []            # {p, r, c, k, t, of}
var shutting := -INF              # behind here the hole has closed
var spawn := 1.0
var nose := 0.0                   # which way your ship points while there is nothing to aim at

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 90210
	size_up(d.tier)
	for i in range(int(KEEP / 40.0)):
		var x: float = h.run + q.x - KEEP + i * 40.0
		trail.append(Vector3(x, _course(x), 0.0))
	q.y = _course(h.run + q.x)
	_string()

func size_up(tier: int):
	var dps: float = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 50.0 * sqrt(dps * normal)
	hp = top
	goals = Goals.new(self, SETS, "flat")
	pools = []
	for i in range(CLUSTERS.size()):
		pools.append(top * BAND)

# ----------------------------------------------- what the engine asks of it

func spots() -> int:
	return CLUSTERS.size() + 1

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_name(i: int) -> String:
	return "VENTS" if i < CLUSTERS.size() else "THROAT"

func spot_left(i: int) -> float:
	return clampf(float(pools[i]) / maxf(1.0, top * BAND), 0.0, 1.0) if i < CLUSTERS.size() else frac()

func spot_hit(i: int, amt: float):
	if i < CLUSTERS.size():
		wound(i, amt)
	else:
		shot(-1, amt)

func dots() -> Array:
	return range(CLUSTERS.size()).map(func(i): return spot_left(i))

func on_way() -> bool:
	return stage == "tunnel"

func tender(k: int) -> bool:
	return k == -1 or cluster(k) >= 0 and open_t > 0.0

func blocks(_p: Vector2) -> bool:
	return false

func back_at() -> Vector2:
	return Vector2(-260 if p < 2 else 330, -signf(q.y + 0.01) * 200.0)

func door() -> Vector2:
	return Vector2.INF

func gone_out(_m: Vector2) -> bool:
	return stage == "tunnel" and laps >= 3

func bright() -> float:
	return 1.25 if stage == "dead" else 1.0

## Behind you, it has to stay in sight: that is where its next blow comes from.
func eye() -> Vector2:
	return Vector2(-1000, clampf(q.y, -200.0, 200.0) * 0.5) if p == 2 and stage == "fight" else Vector2.INF

func frac() -> float:
	return clampf(hp / maxf(top, 1.0), 0.0, 1.0)

func broken() -> Dictionary:
	var o := {}
	for i in range(pools.size()):
		if float(pools[i]) <= 0.0:
			o[int(CLUSTERS[i])] = true
			o[int(CLUSTERS[i]) + 1] = true
	return o

func left() -> int:
	return pools.filter(func(k): return float(k) > 0.0).size()

func me() -> Vector2:
	return (g.S.player as Vector2) - h.at

static func v3(a: Vector2, height := 0.0) -> Vector3:
	return Vector3(a.x, a.y, height)

static func v2(a: Vector3) -> Vector2:
	return Vector2(a.x, a.y)

func once(k: String) -> bool:
	if told.has(k):
		return false
	told[k] = true
	return true

# ---------------------------------------------------------------- each step

func step(dt: float):
	t += dt
	mt += dt
	flash = maxf(0.0, flash - dt * 5.0)
	edge = maxf(0.0, edge - dt)
	open_t = maxf(0.0, open_t - dt)
	for k in hot.keys():
		hot[k] = float(hot[k]) - dt * 6.0
		if float(hot[k]) <= 0.0:
			hot.erase(k)
	gape = lerpf(gape, gape_to, minf(1.0, dt * 7.0))
	flare = lerpf(flare, 1.0 if open_t > 0.0 else 0.35 * heat, minf(1.0, dt * 5.0))
	tension = move_toward(tension, 1.0 if stage == "fight" else 0.45, dt * 0.6)
	h.go(dt)
	_heat(dt)
	_stones(dt)
	match stage:
		"tunnel":
			_chase(dt)
		"fight":
			_fight(dt)
		"dying":
			_dying(dt)
	if d.h != h or d.w != self:
		return                      # (out already: tests have no dark)
	_swim(dt)
	_jets(dt)
	_marks(dt)
	_walls(dt)
	_drift(dt)
	if stage == "fight":
		_touch()
	if stage != "dead":
		_hold()
	_targets()
	_face(dt)

## Its head on its way to `to`, and the rest of it after it.
func _swim(dt: float):
	var want := (to - q) * 4.2
	want = Vector2(clampf(want.x, -pace.x, pace.x), clampf(want.y, -pace.y, pace.y))
	qv = qv.lerp(want, minf(1.0, dt * 7.0))
	q += qv * dt
	var x: float = h.run + q.x
	while not trail.is_empty() and trail[-1].x > x - 2.0:
		trail.remove_at(trail.size() - 1)
	if trail.is_empty() or x - trail[-1].x > STEP * 0.7:
		trail.append(Vector3(x, q.y, z))
		if trail.size() > 700:
			trail = trail.slice(trail.size() - 560)
	_string()

## Where it went by, as a place along the lane now under x.
func been(x: float) -> Vector3:
	var s: float = x + h.run
	var a := 0
	var b := trail.size() - 1
	if b < 1 or s >= trail[b].x:
		return Vector3(x, q.y, z)
	while b - a > 1:
		var m := (a + b) >> 1
		if trail[m].x > s:
			b = m
		else:
			a = m
	var f := clampf((s - trail[a].x) / maxf(1.0, trail[b].x - trail[a].x), 0.0, 1.0)
	return Vector3(x, lerpf(trail[a].y, trail[b].y, f), lerpf(trail[a].z, trail[b].z, f))

func _string():
	line = PackedVector3Array()
	var x := q.x
	var l := 0.0
	var was := Vector3(q.x, q.y, z)
	line.append(was)
	# (its first length is stiff: a head on a neck)
	while line.size() < 104:
		x -= STEP
		l += STEP
		var c := been(x)
		var k := smoothstep(60.0, 1100.0, l) * swim
		c.y += k * 25.0 * sin(t * 5.2 - l * 0.0062)
		c.z += 10.0 * k * sin(t * 3.1 - l * 0.0048)
		c.y = clampf(c.y, -EDGE_Y - 20.0, EDGE_Y + 20.0) if h.hill >= INF else c.y
		var u := c - was
		if u.length() < STEP * 0.5:
			continue
		var n := int(u.length() / STEP)
		for i in range(n):
			was += u.normalized() * STEP
			line.append(was)
	var a := line[0] - line[4]
	look = look.lerp(a.normalized(), 0.35).normalized()

## The place l units from its head, along it.
func place(l: float) -> Vector3:
	var f := clampf(l / STEP, 0.0, line.size() - 1.001)
	return line[int(f)].lerp(line[int(f) + 1], f - int(f))

func _heat(dt: float):
	var was := int(heat * Body.LONG)
	heat = move_toward(heat, heat_to, dt * (0.9 if heat_to > heat else 0.5))
	if int(heat * Body.LONG) > was and stage != "tunnel":
		var c := place(Body.along(was))
		for i in range(3):
			chip(c + Vector3(rng.randf_range(-20, 20), rng.randf_range(-R, R), R * 0.7), Vector3(rng.randf_range(-520, -160), rng.randf_range(-230, 230), rng.randf_range(60, 260)), rng.randf_range(0.5, 1.4))

func chip(at: Vector3, v: Vector3, s: float):
	if chips.size() < 26:
		chips.append({"p": at, "v": v, "s": s, "k": rng.randi() % 3, "t": 0.0, "a": rng.randf() * TAU})

func _drift(dt: float):
	for i in range(chips.size() - 1, -1, -1):
		var c: Dictionary = chips[i]
		c.t = float(c.t) + dt
		c.v = (c.v as Vector3) + Vector3(-520.0 * h.pace / FAST, 0, -90.0) * dt
		c.p = (c.p as Vector3) + (c.v as Vector3) * dt
		if float(c.t) > 2.6 or (c.p as Vector3).x < -1500.0:
			chips.remove_at(i)
	for i in range(flares.size() - 1, -1, -1):
		flares[i].t = float(flares[i].t) - dt
		if float(flares[i].t) <= 0.0:
			flares.remove_at(i)

func light(at: Vector3, r: float, k: float, of := 0.6):
	flares.append({"p": at, "r": r, "k": k, "t": of, "of": of})

# ------------------------------------------------------------- loose ice

## A lump coming down the lane at you.
func stone(at: Vector2, r: float, share: float, id: String, v := Vector2.ZERO):
	h.stones.append({"p": at, "v": v, "r": r, "k": rng.randi() % 6, "turn": rng.randf() * TAU, "spin": rng.randf_range(-0.6, 0.6), "share": share, "id": id})

func _stones(dt: float):
	var m := me()
	var L: Array = h.stones
	for i in range(L.size() - 1, -1, -1):
		var s: Dictionary = L[i]
		var v: Vector2 = (s.v as Vector2) - Vector2(h.pace, 0)
		s.p = (s.p as Vector2) + v * dt
		s.turn = float(s.turn) + float(s.spin) * dt
		var o := m - (s.p as Vector2)
		if o.length() < float(s.r) * 0.92 + 20.0 and v.length() > 200.0:
			d.landed.erase(str(s.id))
			if d.blow(float(s.share), s.p, str(s.id), o.normalized() * 240.0 + Vector2(-120, 0)) or d.gone():
				d.burst(s.p, float(s.r))
				L.remove_at(i)
				continue
		if (s.p as Vector2).x < -1500.0:
			L.remove_at(i)

## You stay in the lane, and in front of what is behind you.
func _hold():
	var m := me()
	if m.x > 1080.0:
		g.S.player.x = h.at.x + 1080.0
		g.S.velocity.x = minf(0.0, g.S.velocity.x)
	if m.x < LOST - 60.0:
		g.S.player.x = h.at.x + LOST - 60.0
		g.S.velocity.x = maxf(0.0, g.S.velocity.x)

## In a race you look where you are going, however you slide about, and your
## engine never lets up. In the fight your nose goes where you aim.
func _face(dt: float):
	if h.pace > 200.0:
		g.ship.thrust_vis = maxf(float(g.ship.thrust_vis), 0.65)
	if stage == "tunnel" or p < 2 and move in ["pull", "burrow"] and targets.all(func(s): return s.disabled):
		nose = lerp_angle(nose, clampf((g.S.velocity as Vector2).y / 520.0, -0.55, 0.55), minf(1.0, dt * 8.0))
		g.S.facing = nose
	else:
		nose = float(g.S.facing)

# -------------------------------------------------------------- catching it

## The line it takes while you are still after it.
static func _course(x: float) -> float:
	return 185.0 * sin(x / 1900.0) + 55.0 * sin(x / 900.0 + 1.3)

func riding() -> bool:
	var m := me()
	return absf(m.y - been(m.x).y) < WAKE

func _chase(dt: float):
	var m := me()
	heat_to = 0.55
	var on := riding()
	close = clampf(close + dt * (0.046 if on else -0.018), 0.0, 1.0)
	d.drag = d.drag.lerp(Vector2(70.0 if m.x < 0.0 else 0.0, (been(m.x).y - m.y) * 0.8) if on else Vector2(-165, 0), minf(1.0, dt * 3.0))
	to = Vector2(lerpf(3300.0, 1500.0, smoothstep(0.0, 1.0, close)), 0)
	to.y = _course(h.run + q.x)
	pace = Vector2(500, 900)
	spawn -= dt
	if spawn <= 0.0 and close < 0.93:
		# lumps in the lane: it went round them, so its wake does too
		spawn = lerpf(0.62, 0.40, close) * (1.0 if d.tier < 3 else 0.85)
		var y := rng.randf_range(-330.0, 330.0)
		var r := rng.randf_range(42.0, 88.0)
		if absf(y - been(1500.0).y) > r + 78.0:
			stone(Vector2(1500, y), r, 0.16, "berg")
	if on and once("ride"):
		d.hint("That is it. Stay in the red, round the ice")
	if m.x < LOST:
		laps += 1
		close = maxf(0.0, close - 0.25)
		if laps < 3:
			d.title("IT HAS GONE ROUND THE PLANET")
			d.sub_s = "Here it comes again: get into its wake"
			d.blow(0.10, m + Vector2(-60, 0), "lost", Vector2(420, 0))
			g.S.player = h.at + Vector2(-420, 0)
			g.S.velocity = Vector2.ZERO
	if close >= 1.0 and h.stones.is_empty() or close >= 1.0 and h.stones.all(func(s): return (s.p as Vector2).x < m.x - 100.0):
		size_up(d.tier)
		begin()

## You have caught it: it drops back to have a look at you.
func begin():
	stage = "fight"
	move = "arrive"
	ms = 0
	mt = 0.0
	told = {}
	laps = 0
	h.stones.clear()
	d.drag = Vector2.ZERO
	d.title(NAME)
	d.hint("Cold, it is shut in its ice. Shoot its vents when they open", "vents")
	d.roar(1.2)
	if not g.smoke:
		g.zoom_target = 0.74

# ------------------------------------------------------------------ the fight

func phase() -> int:
	return 2 if frac() <= PHASES[2] + 0.004 else 1 if frac() <= PHASES[1] else 0

func _fight(dt: float):
	if move == "":
		breathe -= dt
		if p < 2:
			_beside()
		else:
			_behind()
		if breathe <= 0.0:
			_next()
		return
	call("_m_" + move, dt)

func _next():
	if goals.owed and p < 2:
		start(goals.fall)
		return
	if si >= seq.size() or p < 2 and phase() == 2:
		var was := p
		p = maxi(p, phase())
		if p != was:
			d.stage_up(p)
			if p == 2:
				seq = []
				si = 0
				start("turn")
				return
		var L: Array = SEQS[p]
		var i := 0 if p != was else rng.randi() % L.size()
		if i == last and p == was:
			i = (i + 1) % L.size()
		last = i
		seq = L[i]
		si = 0
	var m = seq[si]
	si += 1
	start(m[0] if m is Array else m, float(m[1]) if m is Array else 1.1 - 0.12 * p)

func start(what: String, warn := 1.0):
	move = what
	tell = warn
	ms = 0
	mt = 0.0
	told = {}
	d.landed = {}
	trace.append(what)
	if HINTS.has(what) and not hinted.has(what):
		hinted[what] = true
		d.hint(HINTS[what])

func to_ms(k: int):
	ms = k
	mt = 0.0

func done(rest := 0.45):
	move = ""
	lane = []
	jets = []
	beam = []
	breathe = rest
	open_t = 0.0
	goals.up()
	gape_to = 0.0
	swim = 1.0
	h.want = FAST
	d.drag = Vector2.ZERO
	d.landed = {}

## Back to the beginning of an order: you were put down.
func again():
	seq = []
	si = 0
	last = -1
	# (new lists: this can come from inside a walk over one of them)
	marks = []
	walls = []
	jets = []
	h.stones = []
	h.hill = INF
	shutting = -INF
	h.pace = FAST
	done(2.0)
	heat_to = 0.0
	if p == 2:
		q = Vector2(-1500, 0)
		to = Vector2(-1040, 0)
	else:
		_beside()

## Where it runs with nothing on its mind: level with you, on the other side.
func _beside():
	var y := signf(q.y + 0.01) * SIDE
	to = Vector2(690, y)
	pace = Vector2(520, 380)

func _behind():
	to = Vector2(-1000, clampf(me().y * 0.5, -200.0, 200.0))
	pace = Vector2(700, 380)

func _m_arrive(_dt: float):
	heat_to = 0.0
	to = Vector2(690, -signf(me().y + 0.01) * SIDE)
	pace = Vector2(620, 420)
	if mt > 2.6:
		done(0.4)

## Flat out: straight as a rail, everything open. Yours.
func _m_flat(_dt: float):
	var y := signf(q.y + 0.01) * 200.0
	to = Vector2(720, y + 26.0 * sin(t * 1.3))
	pace = Vector2(420, 380)
	heat_to = 1.0
	swim = lerpf(swim, 0.45, 0.05)
	if ms == 0:
		gape_to = 0.35
		if mt > 0.9:
			open_t = goals.open(4.6 if p == 0 else 4.0)
			d.roar(0.8)
			to_ms(1)
	elif ms == 1:
		gape_to = 0.5
		if open_t <= 0.0:
			to_ms(2)
	elif mt > 0.35:
		heat_to = 0.12 if p == 0 else 0.3          # and it freezes over again
		done(0.5)

## Right across the lane and back, and every length of it after its head.
func _m_slam(_dt: float):
	pace = Vector2(420, 760 if ms > 0 else 420)
	heat_to = maxf(heat_to, 0.0)
	if ms == 0:
		to = Vector2(640, signf(q.y + 0.01) * EDGE_Y)
		gape_to = 0.5
		if once("growl"):
			d.growl()
		if mt > tell * 0.9:
			told["n"] = 0
			to_ms(1)
	elif ms == 1:
		if once("go%d" % int(told.n)):
			to = Vector2(600, -signf(q.y + 0.01) * EDGE_Y)
			d.landed = {}
			g.audio.play("warp", h.at, -6.0, 0.7)
		if absf(q.y - to.y) < 34.0:
			_crash()
			told["n"] = int(told.n) + 1
			to_ms(2)
	elif ms == 2:
		if mt > (0.9 if int(told.n) < 2 + p else 1.7):
			if int(told.n) < 2 + p:
				to_ms(1)
			else:
				d.passed("body")
				done(0.4)

## Its shoulder meets the ice at the edge of the lane.
func _crash():
	var s := signf(q.y)
	d.quake(6.0)
	d.burst(Vector2(q.x - 60.0, s * (h.HALF + 10.0)), 80.0)
	g.audio.play("break", h.at + q, 0.0, 0.7)
	light(v3(q, 30), 300.0, 0.9)
	for i in range(8):
		chip(Vector3(q.x - 40.0 * i, s * h.HALF, rng.randf_range(-20, 60)), Vector3(rng.randf_range(-700, -200), -s * rng.randf_range(40, 330), rng.randf_range(20, 200)), rng.randf_range(0.8, 2.4))

## It shakes the ice off its back: rows of it, each with a way through.
func _m_shed(_dt: float):
	to = Vector2(980, signf(q.y + 0.01) * (SIDE + 20.0))
	pace = Vector2(420, 380)
	if ms == 0:
		swim = lerpf(swim, 2.6, 0.06)
		if mt > tell * 0.8:
			heat_to = 1.0
			told["n"] = 0
			told["y"] = rng.randf_range(-150.0, 150.0)
			d.roar(0.5)
			to_ms(1)
	elif ms == 1:
		var n := 3 + p
		if int(told.n) < n and mt > int(told.n) * (1.05 if p == 0 else 0.9):
			var y := clampf(float(told.y) + (1.0 if int(told.n) % 2 == 0 else -1.0) * rng.randf_range(120.0, 260.0), -290.0, 290.0)
			told["y"] = y
			walls.append({"x": 1240.0, "gap": y, "wide": 104.0, "id": "row%d" % int(told.n), "a": rng.randf() * TAU})
			told["n"] = int(told.n) + 1
		if int(told.n) >= n and walls.is_empty():
			done(0.2)
	swim = lerpf(swim, 1.0, 0.02) if ms == 1 else swim

func _walls(dt: float):
	var m := me()
	var L: Array = walls
	for i in range(L.size() - 1, -1, -1):
		var w: Dictionary = L[i]
		var was := float(w.x)
		w.x = was - 640.0 * dt
		if m.x < was + 24.0 and m.x > float(w.x) - 24.0 and absf(m.y - float(w.gap)) > float(w.wide) - 14.0:
			d.blow(0.18, Vector2(float(w.x), m.y), str(w.id), Vector2(-260, 0))
		if float(w.x) < -1450.0:
			d.passed(str(w.id))
			L.remove_at(i)

## Fire out of its flanks, straight across the lane.
func _m_jets(_dt: float):
	to = Vector2(760, signf(q.y + 0.01) * 70.0)
	pace = Vector2(420, 260)
	swim = lerpf(swim, 0.25, 0.05)
	heat_to = 1.0
	if ms == 0:
		if mt > 0.7:
			told["n"] = 0
			to_ms(1)
	elif ms == 1:
		var n := 3 + p
		var beat := 1.55 if p == 0 else 1.3
		if int(told.n) < n and mt > int(told.n) * beat:
			for c in range(CLUSTERS.size()):
				if c % 2 == int(told.n) % 2:
					for sd in [-1.0, 1.0]:
						jets.append({"c": c, "sd": sd, "t": 0.0, "warn": tell * 0.95, "id": "jet%d" % int(told.n)})
			told["n"] = int(told.n) + 1
		if int(told.n) >= n and jets.is_empty():
			done(0.3)

## A jet as a line: from its flank to the ice.
func jet(j: Dictionary) -> Array:
	var c := place(Body.along(int(CLUSTERS[int(j.c)])) + Body.GAP * 0.5)
	return [Vector2(c.x, c.y + float(j.sd) * R * 0.8), Vector2(c.x - 26.0, float(j.sd) * (h.HALF + 20.0))]

func _jets(dt: float):
	var m := me()
	var L: Array = jets
	for i in range(L.size() - 1, -1, -1):
		var j: Dictionary = L[i]
		var was := float(j.t)
		j.t = was + dt
		var u := float(j.t) - float(j.warn)
		if u < 0.0 and rng.randf() < dt * (6.0 + 30.0 * float(j.t) / float(j.warn)):      # it spits before it fires
			g.fx_spark((jet(j)[0] as Vector2) + h.at + Vector2(rng.randf_range(-16, 16), float(j.sd) * rng.randf_range(0.0, 22.0)), RED, 3.0)
		if u >= 0.0 and was < float(j.warn) and int(j.c) < 2 and float(j.sd) > 0.0:
			g.audio.play("ray_strike", h.at + m, -5.0, 0.6)
			d.quake(3.0)
		if u > 0.0 and u < 0.55:
			var J := jet(j)
			if Geometry2D.get_closest_point_to_segment(m, J[0], J[1]).distance_to(m) < 34.0:
				d.blow(0.21, J[0], str(j.id), Vector2(signf(m.x - (J[0] as Vector2).x + 0.1) * 260.0, 0))
		if u > 0.7:
			if int(j.c) < 2 and float(j.sd) > 0.0:
				d.passed(str(j.id))
			L.remove_at(i)

## It pulls away, and only its wake will carry you after it.
func _m_pull(dt: float):
	pace = Vector2(900, 420)
	h.want = FAST * 1.35
	heat_to = 0.5
	var m := me()
	if ms == 0:
		to = Vector2(2250, signf(q.y + 0.01) * 120.0)
		if mt > 2.0:
			told["y0"] = h.run
			to_ms(1)
	elif ms == 1:
		var x: float = h.run + q.x
		to = Vector2(2250, 215.0 * sin((x - float(told.y0)) / 1500.0))
		var on := riding()
		d.drag = d.drag.lerp(Vector2(40.0 if m.x < -60.0 else 0.0, (been(m.x).y - m.y) * 0.7) if on else Vector2(-265 - 30 * p, 0), minf(1.0, dt * 3.0))
		spawn -= dt
		if spawn <= 0.0:
			spawn = 0.5
			var y := rng.randf_range(-320.0, 320.0)
			if absf(y - been(1300.0).y) > 160.0:
				stone(Vector2(1300, y), rng.randf_range(40.0, 80.0), 0.16, "berg")
		if m.x < LOST + 20.0:
			d.blow(0.28, m + Vector2(-70, 0), "lost", Vector2(700, 0))
			g.S.player.x = h.at.x - 420.0
			d.drag = Vector2.ZERO
			done(0.6)
		elif mt > 6.0:
			d.passed("lost")
			done(0.3)

## It rams the ice ahead of it: lumps thrown back at you.
func _m_ram(_dt: float):
	if p < 2:
		to = Vector2(1080, signf(q.y + 0.01) * 210.0)
	else:
		_behind()
	pace = Vector2(520, 420)
	heat_to = 0.7
	if ms == 0:
		if mt > 0.6:
			told["n"] = 0
			to_ms(1)
	elif ms == 1:
		var n := 6 + p * 2
		if int(told.n) < n and mt > int(told.n) * 0.42:
			var m := me()
			var at := m + (g.S.velocity as Vector2) * 0.5 if int(told.n) % 2 == 0 else Vector2(m.x + rng.randf_range(-330, 330), rng.randf_range(-300, 300))
			at.x = clampf(at.x, -700.0, 850.0)
			at.y = clampf(at.y, -330.0, 330.0)
			marks.append({"p": at, "r": 92.0, "t": 0.0, "of": tell + 0.05, "k": rng.randi() % 6, "id": "lump%d" % int(told.n)})
			told["n"] = int(told.n) + 1
			if p < 2:
				_crash()
		if int(told.n) >= n and marks.is_empty():
			done(0.3)

func _marks(dt: float):
	var m := me()
	var L: Array = marks
	for i in range(L.size() - 1, -1, -1):
		var k: Dictionary = L[i]
		k.t = float(k.t) + dt
		if float(k.t) >= float(k.of):
			if m.distance_to(k.p) < float(k.r):
				d.blow(0.22, k.p, str(k.id), (m - (k.p as Vector2)).normalized() * 320.0)
			d.passed(str(k.id))
			d.burst(k.p, 74.0)
			d.quake(4.0)
			for j in range(5):
				chip(v3(k.p, 10), Vector3(rng.randf_range(-700, -100), rng.randf_range(-300, 300), rng.randf_range(80, 260)), rng.randf_range(0.8, 2.0))
			L.remove_at(i)

## Through a mountain of ice. The hole it burns is the only way, and it closes.
func _m_burrow(dt: float):
	var m := me()
	heat_to = 1.0
	if ms == 0:
		to = Vector2(1500, 0)
		pace = Vector2(620, 420)
		if once("say"):
			d.title("ICE AHEAD")
			d.sub_s = "Follow it through"
			d.roar(1.0)
			h.raise(3000.0)
		h.want = SLOW
		if h.hill < 1300.0:
			to_ms(1)
	if ms >= 1:
		# (well ahead of you, its tail in sight)
		q.x = lerpf(q.x, 2380.0, minf(1.0, dt * 0.9))
		to = Vector2(q.x, h.hole(q.x) if h.in_hill(q.x) else 0.0)
		pace = Vector2(10, 1500)
		q.y = lerpf(q.y, to.y, minf(1.0, dt * 9.0))
		swim = lerpf(swim, 0.12, 0.05)
		open_t = 0.2                               # its tail is all you see of it, and that is open
		var end: float = h.hill + float(h.peak.long)
		if h.in_hill(m.x + 70.0) and not h.in_hill(m.x) and absf(m.y - h.hole(m.x + 70.0)) > h.HOLE - 10.0:
			d.blow(0.28, m + Vector2(60, 0), "face", Vector2(-60, (h.hole(m.x + 70.0) - m.y) * 1.4))
			if move != "burrow":
				return                  # that put you down
		if ms == 1 and h.hill < -260.0:
			shutting = -1300.0
			to_ms(2)
			d.hint("It is closing behind you")
		if ms == 2:
			shutting = move_toward(shutting, -430.0 + 60.0 * d.tier * 0.5, dt * 190.0)
			d.rumble(1.0)
			if h.in_hill(m.x) and m.x < shutting:
				d.landed.erase("shut")
				d.blow(0.26, m + Vector2(-60, 0), "shut", Vector2(620, 0))
				if move != "burrow":
					return                  # that put you down
				g.S.player.x = h.at.x + maxf(m.x, shutting + 40.0)
			if fposmod(t, 0.11) < dt:
				var y: float = h.hole(shutting)
				d.burst(Vector2(shutting - 30.0, y + rng.randf_range(-130, 130)), rng.randf_range(40, 90))
				chip(Vector3(shutting, y + rng.randf_range(-150, 150), 80), Vector3(rng.randf_range(-300, 200), rng.randf_range(-120, 120), -60), rng.randf_range(1.2, 3.0))
			if end < -500.0:
				shutting = -INF
				d.passed("shut")
				h.want = FAST
				done(0.5)
				_beside()

# ------------------------------------------------------- when it is behind you

## It lets you by.
func _m_turn(_dt: float):
	heat_to = 1.0
	pace = Vector2(760, 420)
	if ms == 0:
		to = Vector2(-1500, signf(q.y + 0.01) * 250.0)
		if q.x < -1250.0 or mt > 4.5:
			d.roar(1.4)
			to_ms(1)
	else:
		_behind()
		gape_to = 0.9
		if mt > 1.4:
			done(0.3)

## Down a line at you, mouth first.
func _m_bite(dt: float):
	var m := me()
	heat_to = 1.0
	if ms == 0:
		pace = Vector2(700, 560)
		to = Vector2(-880, clampf(m.y, -270.0, 270.0))
		gape_to = 1.0
		lane = [Vector2(q.x + 60.0, q.y), Vector2(1200, q.y), clampf(mt / tell, 0.0, 1.0)]
		if mt > tell * 0.75:
			told["y"] = q.y
			g.audio.play("warp", h.at + q, 0.0, 0.5)
			to_ms(1)
	elif ms == 1:                                    # it has made up its mind
		to = Vector2(-940, float(told.y))
		lane = [Vector2(q.x + 60.0, float(told.y)), Vector2(1200, float(told.y)), 1.0]
		if mt > tell * 0.38:
			lane = []
			to_ms(2)
	elif ms == 2:
		to = Vector2(minf(m.x + 420.0, 760.0) if mt < 0.1 else to.x, float(told.y))
		pace = Vector2(3400, 200)
		qv.x = lerpf(qv.x, 3300.0, minf(1.0, dt * 12.0))
		if absf(m.y - q.y) < 66.0 and absf(m.x - (q.x + 70.0)) < 110.0:
			d.blow(0.32, q, "body", Vector2(200, signf(m.y - q.y + 0.01) * 420.0))
			if move != "bite":
				return                  # that put you down
		if q.x > to.x - 60.0 or mt > 0.8:
			gape_to = 0.1
			d.quake(7.0)
			g.audio.play("break", h.at + q, 2.0, 0.8)
			to_ms(3)
	elif ms == 3:
		pace = Vector2(1000, 200)
		to = Vector2(-1000, q.y)
		if once("open"):
			open_t = 1.5                            # stretched out beside you, all of it lit
		if q.x < -760.0 or mt > 2.4:
			d.passed("body")
			done(0.25)

## Fire from its throat, across the whole lane.
func _m_breath(dt: float):
	heat_to = 1.0
	pace = Vector2(700, 420)
	to = Vector2(-900, 0)
	if ms == 0:
		gape_to = 1.0
		if mt > tell * 0.5:
			told["way"] = 1.0 if me().y > 0.0 else -1.0
			told["n"] = 0
			beam = [Vector2.ZERO, -0.42 * float(told.way), 0.0]
			to_ms(1)
	elif ms == 1:
		beam[0] = q + Vector2(110, 0)
		beam[2] = clampf(mt / (tell * 0.8), 0.0, 0.99)
		if mt > tell * 0.8:
			beam[2] = 1.0
			d.roar(0.9)
			to_ms(2)
	elif ms == 2:
		beam[0] = q + Vector2(110, 0)
		beam[1] = float(beam[1]) + float(told.way) * dt * 0.62
		var o := me() - (beam[0] as Vector2)
		var dir := Vector2.from_angle(float(beam[1]))
		if o.dot(dir) > 0.0 and absf(o.dot(dir.orthogonal())) < 36.0:
			d.blow(0.24, beam[0], "beam", dir.orthogonal() * float(told.way) * -300.0)
			if move != "breath":
				return                  # that put you down
		if absf(float(beam[1])) > 0.42 and signf(float(beam[1])) == signf(float(told.way)):
			d.passed("beam")
			told["n"] = int(told.n) + 1
			if int(told.n) >= 2:
				beam = []
				done(0.3)
			else:
				told["way"] = -float(told.way)
				beam[2] = 0.0
				to_ms(1)

const GAP_W := 82.0               # half of what you have to go through

## A wall of ice across the lane with one small way through. You fit.
func _m_gap(_dt: float):
	var m := me()
	heat_to = 1.0
	if ms == 0:
		_behind()
		gape_to = 0.9
		if once("wall"):
			told["y"] = rng.randf_range(90.0, 200.0) * (1.0 if rng.randf() < 0.5 else -1.0)
			var x := 1750.0 + 260.0 * tell
			var y := float(told.y)
			for s: float in [-1.0, 1.0]:
				var e := y + s * GAP_W
				while absf(e) < h.HALF + 40.0:
					var r := rng.randf_range(76.0, 92.0)
					stone(Vector2(x + rng.randf_range(-18, 18), e + s * r * 0.92), r, 0.26, "wall")
					e += s * r * 1.72
			for q_ in h.stones:
				if str(q_.id) == "wall":
					q_.spin = 0.0
		h.want = 860.0
		if _wall_x() < 700.0:
			to = Vector2(-900, float(told.y))
			pace = Vector2(700, 760)
		if _wall_x() < m.x - 90.0 or _wall_x() < -240.0:
			to_ms(1)
	elif ms == 1:                                    # straight at the gap after you
		h.want = 0.0
		h.pace = move_toward(h.pace, 0.0, 26.0)
		to = Vector2(_wall_x() + 34.0, float(told.y))
		pace = Vector2(1900, 900)
		if q.x > to.x - 60.0 or mt > 1.4:
			h.pace = 0.0
			d.slam(Vector2(_wall_x(), float(told.y)))
			d.title("IT IS WEDGED")
			d.sub_s = "Shoot down its throat"
			open_t = 5.4 - 0.35 * d.tier
			told["for"] = open_t
			gape_to = 1.25
			to_ms(2)
	elif ms == 2:
		h.want = 0.0
		h.pace = 0.0
		swim = lerpf(swim, 0.5, 0.05)
		to = Vector2(_wall_x() + 34.0 + 10.0 * sin(t * 17.0), float(told.y) + 7.0 * sin(t * 23.0))
		pace = Vector2(300, 300)
		if fposmod(t, 0.7) < 1.0 / 60.0:
			d.quake(3.0)
			chip(Vector3(q.x, q.y + rng.randf_range(-90, 90), 60), Vector3(rng.randf_range(-60, 200), rng.randf_range(-120, 120), 60), 1.6)
		if mt > float(told["for"]):
			to_ms(3)
			gape_to = 0.3
			h.want = FAST
			d.roar(1.3)
			d.quake(12.0)
			for s in h.stones:
				d.burst(s.p, float(s.r))
				for i in range(4):
					chip(v3(s.p, 20), Vector3(rng.randf_range(-300, 500), rng.randf_range(-300, 300), rng.randf_range(60, 300)), rng.randf_range(1.0, 2.6))
			h.stones.clear()
	elif ms == 3:
		_behind()
		if mt > 1.0:
			d.passed("wall")
			done(0.3)

func _wall_x() -> float:
	var n := 0
	var x := 0.0
	for s in h.stones:
		if str(s.id) == "wall":
			n += 1
			x += (s.p as Vector2).x
	return x / n if n > 0 else -2000.0

# ------------------------------------------------------- it against you, you against it

## Its body is as solid as the ice.
func _touch():
	var m := me()
	var best := INF
	var at := 0
	for i in range(0, line.size(), 2):
		var k := v2(line[i]).distance_squared_to(m)
		if k < best and absf(line[i].z) < 70.0:
			best = k
			at = i
	best = sqrt(best)
	if best > REACH or best == INF:
		return
	var i := clampi(at, 1, line.size() - 2)
	var along := (v2(line[i - 1]) - v2(line[i + 1])).normalized()
	var o := m - v2(line[at])
	var n := along.orthogonal() * signf(o.dot(along.orthogonal()) + 0.01)
	if d.gone():
		d.blow(0.0, v2(line[at]), "body", Vector2.ZERO)
		return                      # a dash takes you over it
	if move == "slam" and ms > 0:
		d.blow(0.27, v2(line[at]), "body", n * 430.0, "")
	elif move != "gap" and not d.landed.has("rub"):
		d.landed["rub"] = true
		d.hurt(0.03, v2(line[at]) + h.at)
	var y := m.y + n.y * (REACH - best)
	if absf(y) > h.HALF - 24.0:
		# nowhere to go between it and the ice: over it
		n = -n
		best = -best
	d.shove(n * minf(REACH - best, 26.0), n)

## Which part of it a round at `a` meets: -2 none, -1 its throat, else a length.
func struck(a: Vector2) -> int:
	if stage == "tunnel" and close < 0.5 or stage == "dead":
		return -2
	if gape > 0.45 and stage == "fight" and (q + Vector2(look.x, look.y) * 112.0).distance_to(a) < 52.0:
		return -1
	var best := (R * 0.94) * (R * 0.94)
	var on := -1
	for i in range(0, line.size()):
		var e := v2(line[i]).distance_squared_to(a)
		if e < best:
			best = e
			on = i
	if on < 0:
		if (q + Vector2(look.x, look.y) * 66.0).distance_to(a) < 44.0:
			return 0
		return -2
	var k := 0
	while k < Body.LONG - 1 and Body.along(k + 1) < on * STEP + 20.0:
		k += 1
	return k

func cluster(i: int) -> int:
	for c in range(CLUSTERS.size()):
		if i >= int(CLUSTERS[c]) - 1 and i <= int(CLUSTERS[c]) + 2 and float(pools[c]) > 0.0:
			return c
	return -1

func shot(i: int, amt: float):
	if stage != "fight":
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	hot[maxi(i, 0)] = 1.0 if i >= 0 else 0.35
	if i == -1:
		_lose(amt * THROAT * (OPEN if open_t > 0.0 else 0.6))
		return
	var c := cluster(i)
	if c < 0 and goals.down:
		_lose(amt * Goals.STAG_K)
		return
	if c < 0:
		# (it has nothing left but its throat, once it is hunting you)
		_lose(amt * (HIDE if p < 2 or open_t <= 0.0 else 0.35))
		return
	wound(c, amt)

func wound(c: int, amt: float):
	if stage != "fight" or c >= pools.size() or float(pools[c]) <= 0.0:
		return
	amt *= goals.worth(c, OPEN if open_t > 0.0 else CLENCH) if heat > 0.5 or goals.down else HIDE
	amt = minf(amt, float(pools[c]))
	hot[int(CLUSTERS[c])] = 1.0
	hot[int(CLUSTERS[c]) + 1] = 1.0
	pools[c] = float(pools[c]) - amt
	_lose(amt)
	if float(pools[c]) <= 0.5:
		pools[c] = 0.0
		_lose(top * BURST)
		flash = 1.0
		var at := place(Body.along(int(CLUSTERS[c])))
		for k in range(14):
			g.fx_spark(v2(at) + h.at + Vector2.from_angle(k * 2.4) * (12.0 + k * 3.0), RED, 9.0)
		g.blasts.shock(v2(at) + h.at, 220.0, 0.7, RED)
		light(at + Vector3(0, 40, 40), 420.0, 1.8)
		d.quake(7.0)
		d.roar(0.6)
		d.say("VENTS BURNT OUT  %d left" % left(), v2(at))
		goals.broke(c)

func _lose(amt: float):
	if stage != "fight":
		return
	hp = maxf(hp - amt, 0.0 if p == 2 else top * PHASES[2])
	if p < 2 and left() == 0:
		hp = top * PHASES[2]
	if hp <= 0.0:
		_die()

func _targets():
	var n := CLUSTERS.size()
	var off := h.at + Vector2(0, 30000) as Vector2
	var m := me()
	for c in range(targets.size()):
		var s: Dictionary = targets[c]
		var ok := false
		var at := Vector2.ZERO
		if stage == "fight" and c < n:
			if float(pools[c]) > 0.0 and open_t > 0.0:
				at = v2(place(Body.along(int(CLUSTERS[c])) + Body.GAP * 0.5))
				at.y += signf(m.y - at.y) * R * 0.45
				ok = absf(at.x) < 1150.0
		elif stage == "fight":
			ok = gape > 0.6 and open_t > 0.0 and q.x > -1150.0
			at = q + Vector2(look.x, look.y) * 112.0
		s.disabled = not ok
		s.p = at + h.at if ok else off
		s.hp = maxf(1.0, (float(pools[c]) if c < n else hp) if ok else 1.0)

# ------------------------------------------------------------------- the end

func _die():
	stage = "dying"
	ms = 0
	mt = 0.0
	told = {}
	for L in [marks, walls, jets, h.stones]:
		L.clear()
	lane = []
	beam = []
	open_t = 0.0
	h.want = 420.0
	d.drag = Vector2.ZERO
	d.roar(1.6)
	d.quake(14.0)

## It burns out from the head back, and falls away towards the planet.
func _dying(dt: float):
	d.safe_t = maxf(d.safe_t, 0.5)
	gape_to = 1.2 if mt < 2.4 else 0.4
	heat_to = 1.0
	swim = lerpf(swim, 1.6 if mt < 2.4 else 0.6, 0.04)
	to = Vector2(330.0, 40.0 + maxf(0.0, mt - 2.4) * 40.0)
	pace = Vector2(380, 300)
	h.want = 300.0
	told["n"] = float(told.get("n", 0.0)) - dt
	if mt < 3.6 and float(told.n) <= 0.0:
		told["n"] = 0.14
		var at := place(Body.along(rng.randi() % 26))
		for k in range(5):
			g.fx_spark(v2(at) + h.at + Vector2.from_angle(k * 1.26) * 26.0, RED, 9.0)
		light(at + Vector3(0, 30, 50), 320.0, 1.4, 0.4)
		d.burst(v2(at), rng.randf_range(24.0, 50.0))
		d.quake(4.0)
	if mt > 2.4 and once("out"):
		g.flash(Color(1.0, 0.7, 0.55), 0.8)
		g.blasts.shock(q + h.at, 760.0, 1.2, RED)
		d.quake(14.0)
	if mt > 2.6:
		z -= dt * 150.0 * minf(1.6, mt - 2.6)
		for i in range(trail.size()):
			trail[i].z -= dt * 120.0 * minf(1.6, mt - 2.6)
	if mt > 5.2:
		stage = "dead"
		d.won()

# --------------------------------------------------------------------- drawing

func skins() -> PackedStringArray:
	var o := PackedStringArray()
	var broke := broken()
	var ash := smoothstep(2.0, 4.6, mt) if stage == "dying" else 1.0 if stage == "dead" else 0.0
	for i in range(Body.LONG):
		var vent := i in CLUSTERS or i - 1 in CLUSTERS
		if broke.has(i) or ash > 0.0 and i < ash * Body.LONG:
			o.append("x")
		elif i > heat * Body.LONG:
			o.append("c")
		elif open_t > 0.0 and vent or stage == "dying" and i % 2 == 0:
			o.append("o")
		else:
			o.append("p")
	return o

func draw(v, under: bool):
	if under:
		return
	var c := v3(h.at)
	Body.draw(v, PackedVector3Array(Array(line).map(func(a): return a + c)), {"t": t, "open": gape, "flare": flare, "skin": skins(), "flash": flash * 0.5, "hot": hot, "gild": goals.gild() if goals != null and heat > 0.4 else {}, "look": look})

static func _lump(v, k: int, at: Vector3, r: float, turn: float, small := false):
	var b := Body.Limbs.aim(Vector3(cos(turn), sin(turn), 0.0))
	v.put_limb("vx_dp_eel_%s_%d" % ["chip" if small else "berg", k], at, b, Vector3(0, 0, 12.4 if small else 46.7), r / (13.5 if small else 51.0))

func draw_rest(v):
	var c := v3(h.at)
	for s in h.stones:
		_lump(v, int(s.k), v3(s.p) + c, float(s.r), float(s.turn))
	for w in walls:
		var y: float = -h.HALF - 20.0
		var i := 0
		while y < h.HALF + 20.0:
			if absf(y - float(w.gap)) > float(w.wide) + 6.0:
				_lump(v, i % 6, Vector3(float(w.x) + 16.0 * sin(i * 2.3), y, 4.0) + c, 30.0 + 6.0 * sin(i * 1.7), float(w.a) + i * 1.9 + t * 0.8)
			y += 62.0
			i += 1
	for k in marks:
		var u := float(k.t) / float(k.of)
		_lump(v, int(k.k), Vector3((k.p as Vector2).x + 900.0 * (1.0 - u), (k.p as Vector2).y, 520.0 * (1.0 - u) * (0.35 + u)) + c, 60.0, float(k.of) * 3.0 + t * 1.4)
	for k in chips:
		_lump(v, int(k.k), (k.p as Vector3) + c, 13.5 * float(k.s), float(k.a) + float(k.t) * 3.0, true)
	var fire: Color = v.energy(RED)
	for j in jets:
		var u := float(j.t) - float(j.warn)
		if u > 0.0 and u < 0.62:
			var L := jet(j)
			var w := 15.0 * minf(1.0, u * 9.0) * minf(1.0, (0.62 - u) * 9.0)
			Energy.beam(v, (L[0] as Vector2) + h.at, (L[1] as Vector2) + h.at, fire, t + int(j.c), maxf(3.0, w), 6.0, "jet")
	if beam.size() == 3 and float(beam[2]) >= 1.0:
		var o: Vector2 = beam[0]
		Energy.beam(v, o + h.at, o + Vector2.from_angle(float(beam[1])) * 2100.0 + h.at, fire, t, 22.0, 8.0, "jet")

func lamps(v):
	h.eye = (g.camera.position as Vector2) - h.at
	var m := me()
	for f in flares:
		var u := float(f.t) / float(f.of)
		h.lamp(f.p, float(f.r), RED, float(f.k) * u)
	var skin := skins()
	var c: Array = []
	for i in range(0, Body.LONG - 2, 3):
		var a := place(Body.along(i) + Body.GAP)
		if absf(a.x - h.eye.x) > 1500.0:
			continue
		var k := 0.05
		if skin[i] == "p" or skin[i] == "x" and not i in CLUSTERS:
			k = 0.42 * heat
		if skin[mini(i + 1, Body.LONG - 1)] == "o" or skin[i] == "o":
			k = 1.0
		if stage == "dead" or stage == "dying" and skin[i] == "x":
			k = 0.0
		if k > 0.02:
			c.append([v2(a).distance_to(m), a, k])
	c.sort_custom(func(x, y): return x[0] < y[0])
	for i in range(mini(c.size(), 11)):
		var a: Vector3 = c[i][1]
		var k: float = float(c[i][2]) * (1.0 + 0.14 * sin(t * 13.0 + i * 2.0))
		h.lamp(a + Vector3(0, 30, 40), 520.0, RED, k * 0.95)
		if v != null and i < 4:
			v.add_light(v2(a) + h.at, 60.0, 250.0, RED, 0.30 * k)
	if absf(q.x - h.eye.x) < 1400.0 and stage != "dead":
		h.lamp(v3(q + Vector2(130, 0), 10), 360.0, RED, 0.35 + 0.9 * gape)
		if v != null:
			v.add_light(q + h.at + Vector2(100, 0), 40.0, 230.0, RED, 0.25 + 0.4 * gape)
	for j in jets:
		if float(j.t) > float(j.warn) and int(j.c) % 2 == 0 or float(j.t) > float(j.warn) and jets.size() < 9:
			var L := jet(j)
			h.lamp(v3((L[0] as Vector2).lerp(L[1], 0.6), 10), 230.0, RED, 0.9)
	if beam.size() == 3:
		for i in range(4):
			h.lamp(v3((beam[0] as Vector2) + Vector2.from_angle(float(beam[1])) * (200.0 + 330.0 * i), 10), 330.0, RED, float(beam[2]) if float(beam[2]) >= 1.0 else 0.25 * float(beam[2]))
	if h.hill < 1700.0:                               # the melt in its walls
		for i in range(5):
			var x: float = -900.0 + fposmod(-h.run + i * 450.0, 2250.0)
			if h.in_hill(x):
				h.lamp(Vector3(x, h.hole(x), -60.0), 300.0, RED, 0.75)
	# its wake: warm steam, all the way back past you
	var tail_x := place(Body.long()).x
	if stage == "tunnel" or move == "pull":
		for i in range(12):
			var x := minf(tail_x, 1150.0) - 30.0 - i * 195.0
			h.wake(Vector2(x, been(x).y), 74.0, 0.85)
		for i in range(4):
			var x := minf(tail_x, 1000.0) - 60.0 - i * 480.0
			h.lamp(Vector3(x, been(x).y, -30.0), 260.0, RED, 0.34)
	else:
		for i in range(10):
			var a := place(100.0 + i * 215.0)
			if skin[mini(int(i * 4.4) + 1, Body.LONG - 1)] != "c":
				h.wake(v2(a) + Vector2(-60, 0), 96.0, 0.35 * heat)

func draw_flat(ci: CanvasItem):
	var at: Vector2 = h.at
	for k in marks:                                      # the shadow of a lump of ice as it falls
		var u := mark_k(k)
		ci.draw_circle((k.p as Vector2) + at, float(k.r) * (0.35 + 0.65 * u), Color(0.02, 0.03, 0.08, 0.2 + 0.4 * u))
	# the ways through: not what hits you, but where you fit
	if move == "gap" and ms == 0 and told.has("y"):
		var x := _wall_x()
		if x < 1500.0:
			var o := Vector2(x, float(told.y)) + at
			var k := 0.55 + 0.35 * sin(t * 9.0)
			for s in [-1.0, 1.0]:
				ci.draw_line(o + Vector2(-70, s * (GAP_W - 12.0)), o + Vector2(70, s * (GAP_W - 12.0)), Color(0.66, 0.94, 1.0, k), 3.0)
	if move == "burrow" and ms == 0 and h.hill < 1500.0:
		var o := Vector2(h.hill + 40.0, h.hole(h.hill + 90.0)) + at
		for s in [-1.0, 1.0]:
			ci.draw_line(o + Vector2(-60, s * h.HOLE), o + Vector2(60, s * h.HOLE), Color(0.66, 0.94, 1.0, 0.7), 3.0)

func mark_k(m: Dictionary) -> float:
	return clampf(float(m.t) / float(m.of), 0.0, 1.0)

# ---------------------------------------------------------- the test player

func bot() -> Array:
	var m := me()
	var go := Vector2.ZERO
	var dash := false
	if stage == "dying" or stage == "dead":
		return [Vector2.ZERO, false, false, Vector2.INF]
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
	var want := Vector2(-260, m.y)
	if stage == "tunnel" or move == "pull":
		if stage == "tunnel" or ms == 1 and heed:
			want = Vector2(-300, been(m.x + 40.0).y)
	elif p < 2:
		want = Vector2(60, clampf(v2(place(maxf(0.0, q.x - m.x))).y - signf(q.y + 0.01) * 255.0, -300, 300))
	else:
		want = Vector2(330, clampf(m.y, -220, 220))
	if move == "flat" or move == "bite" and ms == 3:
		# level with the nearest vents it has left
		var bx := INF
		for c in range(CLUSTERS.size()):
			var x := place(Body.along(int(CLUSTERS[c]))).x
			if float(pools[c]) > 0.0 and absf(x - m.x) < absf(bx - m.x):
				bx = x
		if bx < INF:
			want.x = clampf(bx, -650.0, 850.0)
	if heed:
		match move:
			"slam":
				# meet it as it comes over: a dash through it
				var y := place(maxf(0.0, q.x - m.x)).y
				var up := place(maxf(0.0, q.x - m.x - 90.0)).y
				want = Vector2(60, -signf(y + 0.01) * 200.0)
				if absf(y - m.y) < REACH + 95.0 and absf(up - m.y) < absf(y - m.y):
					go = Vector2(0, signf(y - m.y)) * 3.0
					dash = absf(y - m.y) < REACH + 48.0
					want = m
			"burrow":
				want = Vector2(-120, h.hole(m.x + 130.0) if h.hill < 1300.0 else 0.0)
			"bite":
				if ms <= 2 and q.x < m.x:
					want = Vector2(330, -signf(q.y + 0.01) * 210.0 if absf(q.y) > 20.0 else 220.0)
					dash = ms == 2 and absf(m.y - q.y) < 90.0
				else:
					want.y = clampf(q.y - signf(q.y + 0.01) * 230.0, -300, 300)
			"gap":
				if ms == 0 and told.has("y"):
					want = Vector2(240, float(told.y))
				elif ms >= 1:
					want = Vector2(_wall_x() + 420.0, float(told.get("y", 0.0)))
			"jets":
				want.x = m.x
				var bx := INF
				for j in jets:
					var x: float = (jet(j)[0] as Vector2).x
					if absf(x - m.x) < absf(bx):
						bx = x - m.x
				if absf(bx) < 84.0:
					want.x = m.x - signf(bx + 0.01) * 120.0
			"shed":
				var bx := INF
				for w in walls:
					if float(w.x) > m.x - 30.0 and float(w.x) < bx:
						bx = float(w.x)
						want = Vector2(-240, float(w.gap))
	go += ((want - m) / 70.0).limit_length(1.6)
	if beam.size() == 3 and heed:
		var o := m - (beam[0] as Vector2)
		var dir := Vector2.from_angle(float(beam[1]))
		var off := o.dot(dir.orthogonal())
		if absf(off) < 130.0:
			go = Vector2(0, -float(told.get("way", 1.0))) * 3.0
			dash = float(beam[2]) >= 1.0 and absf(off) < 80.0
	if heed:
		for k in marks:
			var o := m - (k.p as Vector2)
			if o.length() < float(k.r) + 34.0:
				go += (o.normalized() if o.length() > 1.0 else Vector2.RIGHT) * 3.0
				dash = dash or float(k.t) > float(k.of) - 0.10 and o.length() < float(k.r)
		for s in h.stones:
			var o := m - (s.p as Vector2)
			if str(s.id) != "wall" and o.x < 40.0 and o.x > -620.0 and absf(o.y) < float(s.r) + 44.0:
				go += Vector2(0, signf(o.y + 0.01) * 2.6)
	var best := Vector2.INF
	var bd := INF
	for s in targets:
		if s.disabled:
			continue
		var a: Vector2 = (s.p as Vector2) - h.at
		if a.distance_to(m) < bd:
			bd = a.distance_to(m)
			best = a
	return [go.limit_length(1.0), best != Vector2.INF and bd < 460.0, dash, best]
