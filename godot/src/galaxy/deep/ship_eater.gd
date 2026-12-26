extends RefCounted
## The Ship eater, a jellyfish as wide as a station that lives on lost ships.
## It hangs in the wrecks it has left and fights with them: every long arm has
## one in its grip. deep/deep.gd has the ship and your tries; graves.gd the
## field; eater_body.gd draws it. Positions count from the middle of the place,
## y down; heights from your plane, so what stands high is seen further up the
## picture (Body.flat()). It asks the same of the engine as moon_worm.gd.
##
## `pools` are the red lights on four of its arms, two a stage, then the two
## halves of its stomach. An arm whose light is out goes limp and lets its wreck
## go: that stays (graves.gd `stones`), stops shots and gives you cover, until
## the beast swallows it. Every order ends in `gulp`: what it swallows keeps it
## lying there `full` for longer.

const Body := preload("res://src/galaxy/deep/eater_body.gd")
const Goals := preload("res://src/galaxy/deep/goals.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Energy := preload("res://src/art/energy.gd")

const NAME := "THE SHIP EATER"
const RED := Color(1.0, 0.24, 0.14)
const COL := RED
const DEATH := ["IT LETS THEM GO", "The last ship it swallowed still has her lights on"]
const RISE := [[], ["TWO ARMS HANG LOOSE", "What they held is yours to hide behind. It still has four"], ["IT HAS NO ARMS TO SPARE", "Now you can see where they all went. Shoot its stomach"]]
const WAY_IN := "Ships don't come out of here. Fly round the wrecks"
const BLOWS := {}

const HOLDS := 4                  # arms with a light to shoot; the other two are behind it
const SPOTS := 6
const CLUSTERS := [0, 2, 4, 6, 8, 10]     # (goals.gd counts in pairs)
const SETS := [[0, 1], [2, 3], [4, 5]]
const BIG := 1.5
const REACH := 80.0
const EDGE_T := 2.0
const EDGE_K := 1.35
const HIDE := 0.05                # of a shot on a part it isn't the turn of
const CLENCH := 0.45
const OPEN := 1.6
const PHASES := [1.0, 0.667, 0.334]
const HOME := Vector2(0, -250)
const HANG := 40.0                # how high its rim hangs
const BELL := 290.0               # as far as its bell takes a shot, or you
const DEEP := -330.0              # down in the gas, where its arms fetch wrecks
## Where its arms hang when they have nothing to do, from its middle.
const REST := [Vector3(-470, 270, 10), Vector3(470, 270, 10), Vector3(-720, 20, 0), Vector3(720, 20, 0), Vector3(-560, -230, -50), Vector3(560, -230, -50)]
const THROW := 820.0
const STING_V := 330.0

const PHASE_WARN := 0.10
const SEQS := [
	[["swing", "sting", "gulp"], ["hurl", "swing", "gulp"], ["reach", "sting", "gulp"], ["sting", "hurl", "gulp"]],
	[["crush", "sting", "gulp"], ["reach", "swing", "gulp"], ["hurl", "crush", "gulp"], ["swing", "reach", "sting", "gulp"]],
	[["drop", "spew", "gulp"], ["crush", "drop", "gulp"], ["spew", "reach", "gulp"], ["sting", "spew", "drop", "gulp"]],
]
const HINTS := {
	"swing": "It swings what it holds. Dash through, or get out of its reach",
	"hurl": "It throws ships. Let them hit something else",
	"reach": "An arm has gone under the gas. Keep moving",
	"sting": "Its threads fly out in a ring. There are gaps",
	"crush": "One wreck on each side of you: get out from between them",
	"drop": "It has swum up. It comes down on its mouth",
	"spew": "It is bringing up what it ate",
	"gulp": "It swallows everything near it. Fly away from it",
	"full": "It ate too much to move: shoot it now",
}
## Said as you go in again.
const AGAIN := ["The gold lights take a shot in full, whatever it is doing", "A wreck it dropped stops what it throws", "The more wrecks it swallows, the longer it lies there"]

var d                             # deep.gd
var g
var h                             # graves.gd
var rng := RandomNumberGenerator.new()
var goals: Goals
var t := 0.0
var stage := "tunnel"             # tunnel (flying in), fight, dying, dead
var hp := 1.0
var top := 1.0
var pools: Array = []
var targets: Array = []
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
var flash := 0.0
var hot := {}
var edge := 0.0
var tension := 0.0
var trace: Array = []
var told := {}
var hinted := {}

var q := Vector3(0, -900, HANG)   # the middle of its rim
var qv := Vector3.ZERO
var to := Vector3(0, -250, HANG)
var pace := 150.0
var lean := 0.0                   # its axis: to the right, and its mouth round to you
var lean_to := 0.0
var nod := 0.0
var nod_to := 0.0
var sq := 0.0                     # drawn in for a stroke (1), spread (-1)
var sqv := 0.0
var sq_to := INF                  # INF: it beats by itself
var beat := 0.0
var fat := 0.0
var fat_to := 0.0
var shrink := 1.0                 # its bell gives way, at the end
var ship := 0.0                   # how far the last ship it ate has come out
var lag := Vector3.ZERO           # how its threads trail behind it
var arms: Array = []              # {tip, v, want, pull, hulk, lift, back}
var close := 0.0                  # the way in, 0..1
var lane: Array = []
var marks: Array = []             # {p, r, t, of}
var stings: Array = []            # {p, v, t, id, glob}
var thrown: Array = []            # wrecks on their way to you: {p, v, z, id, + graves.gd wreck()}
var chips: Array = []
var flares: Array = []
var spawn := 0.4

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 60611
	size_up(d.tier)
	h.far = 0.0
	for i in range(REST.size()):
		arms.append({"tip": q + (REST[i] as Vector3), "v": Vector3.ZERO, "want": REST[i], "free": true, "pull": 3.0, "hulk": h.wreck(Vector2.ZERO, Vector2.ZERO, i % 4), "lift": 0.0, "back": -1.0})

func size_up(tier: int):
	var dps: float = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 28.0 * sqrt(dps * normal)
	hp = top
	goals = Goals.new(self, SETS, "full")
	pools = []
	for i in range(SPOTS):
		pools.append(top / SPOTS)

# ----------------------------------------------- what the engine asks of it

func spots() -> int:
	return SPOTS

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_name(i: int) -> String:
	return "ARM" if i < HOLDS else "STOMACH"

func spot_left(i: int) -> float:
	return clampf(float(pools[i]) / maxf(1.0, top / SPOTS), 0.0, 1.0)

func spot_hit(i: int, amt: float):
	wound(i, amt)

func dots() -> Array:
	return range(SPOTS).map(func(i): return spot_left(i))

func on_way() -> bool:
	return stage == "tunnel"

func tender(k: int) -> bool:
	return k >= 0 and (open_t > 0.0 or goals.down or goals.now().has(k))

func blocks(_at: Vector2) -> bool:
	return false

func back_at() -> Vector2:
	return Vector2(0, 520)

func door() -> Vector2:
	return Vector2.INF

func gone_out(m: Vector2) -> bool:
	return stage == "tunnel" and m.y > 960.0

func bright() -> float:
	return 1.0

## The camera keeps its bell in the picture.
func eye() -> Vector2:
	return Vector2(q.x * 0.5, -800.0) if stage in ["fight", "dying"] else Vector2.INF

func frac() -> float:
	return clampf(hp / maxf(top, 1.0), 0.0, 1.0)

func left() -> int:
	return pools.filter(func(k): return float(k) > 0.0).size()

func me() -> Vector2:
	return (g.S.player as Vector2) - h.at

static func v3(b: Vector2, height := 0.0) -> Vector3:
	return Vector3(b.x, b.y, height)

static func v2(b: Vector3) -> Vector2:
	return Vector2(b.x, b.y)

func once(k: String) -> bool:
	if told.has(k):
		return false
	told[k] = true
	return true

func alive(i: int) -> bool:
	return float(pools[i]) > 0.0

func arm_ok(i: int) -> bool:
	return i >= HOLDS or alive(i)

## Its arms that still move, those that have a wreck first, the side you are on before the other.
func hands() -> Array:
	var side := signf(me().x - q.x + 0.01)
	var out: Array = range(arms.size()).filter(func(i): return arm_ok(i))
	var worth := func(i: int) -> float:
		return (4.0 if not (arms[i].hulk as Dictionary).is_empty() and float(arms[i].back) < 0.0 else 0.0) + (1.0 if signf(REST[i].x) == side else 0.0) - 0.1 * i
	out.sort_custom(func(a, b): return worth.call(a) > worth.call(b))
	return out

# ---------------------------------------------------------------- where it is

func _pose() -> Dictionary:
	return {"p": q, "way": Body.frame(Body.axis(lean + 0.05 * sin(t * 0.5), nod + 0.04 * sin(t * 0.37))), "scale": BIG, "t": t, "sq": sq, "full": shrink, "fat": fat, "lag": lag, "ship": ship, "flash": flash * 0.4}

func _line(o: Dictionary, i: int) -> Array:
	return Body.arm(o, i, arms[i].tip, float(arms[i].lift))

func spot_at(i: int) -> Vector2:
	var o := _pose()
	return Body.flat(_line(o, i)[Body.KNOT] if i < HOLDS else Body.lobe(o, i - HOLDS))

func mouth_at() -> Vector2:
	return Body.flat(Body.mouth(_pose()))

func middle() -> Vector2:
	return Body.flat(Body.spot(_pose(), 60.0, 0, 0))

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
	tension = move_toward(tension, 1.0 if stage == "fight" else 0.45, dt * 0.6)
	d.drag = Vector2.ZERO
	match stage:
		"tunnel":
			_chase(dt)
		"fight":
			_fight(dt)
		"dying":
			_dying(dt)
	if d.h != h or d.w != self:
		return                      # (out already: tests have no dark)
	_drift(dt)
	h.go(dt)
	_stings(dt)
	_thrown(dt)
	_loose(dt)
	for i in range(marks.size() - 1, -1, -1):
		marks[i].t = float(marks[i].t) + dt
		if float(marks[i].t) >= float(marks[i].of):
			marks.remove_at(i)
	if stage == "fight":
		_touch()
	_targets()

func _drift(dt: float):
	if stage == "tunnel":
		return
	qv = qv.lerp(((to - q) * 2.4).limit_length(pace), minf(1.0, dt * 3.0))
	# it swims: every stroke shoves it on, and its bell opens again behind that
	beat = fposmod(beat + dt * (0.42 + qv.length() * 0.0008), 1.0)
	var own := (1.0 - beat / 0.22) * 0.9 if beat < 0.22 else -0.55 * sin((beat - 0.22) / 0.78 * PI)
	var goal := own if sq_to == INF else sq_to
	sqv += ((goal - sq) * 70.0 - sqv * 9.0) * dt
	sq = clampf(sq + sqv * dt, -1.4, 1.5)
	q += qv * dt * (1.0 + 0.5 * maxf(sq, 0.0))
	lean = lerpf(lean, lean_to + clampf(qv.x * 0.0009, -0.3, 0.3), minf(1.0, dt * 2.6))
	nod = lerpf(nod, nod_to, minf(1.0, dt * 3.0))
	fat = lerpf(fat, fat_to, minf(1.0, dt * 3.0))
	lag = lag.lerp((-qv / 420.0).limit_length(0.7), minf(1.0, dt * 2.0))
	h.red_at = middle()
	h.red = lerpf(h.red, (0.55 + 0.25 * maxf(sq, 0.0) + 0.5 * fat) * shrink, minf(1.0, dt * 4.0))
	for i in range(arms.size()):
		var A: Dictionary = arms[i]
		var want: Vector3 = A.want
		if bool(A.free):                                 # hanging, each in its own time
			want = q + (REST[i] as Vector3) + Vector3(30.0 * sin(t * 0.7 + i * 2.0) - 90.0 * lean, 34.0 * sin(t * 0.55 + i * 1.3) + 26.0 * sq, 22.0 * sin(t * 0.8 + i))
			if not arm_ok(i):
				want = q + Vector3(REST[i].x * 0.55 + 20.0 * sin(t * 0.5 + i), 420.0, -60.0) + lag * 200.0
		var k := float(A.pull)
		A.v = (A.v as Vector3) + ((want - (A.tip as Vector3)) * k * k - (A.v as Vector3) * 1.7 * k) * dt
		A.tip = (A.tip as Vector3) + (A.v as Vector3) * dt
		var w: Dictionary = A.hulk
		if not w.is_empty():
			w.turn = float(w.turn) + dt * (0.12 * sin(t * 0.4 + i) + clampf((A.v as Vector3).x * 0.0016, -1.5, 1.5))
			w.roll = float(w.roll) + dt * 0.1
		if float(A.back) >= 0.0:                         # down for another one
			A.back = float(A.back) + dt
			if float(A.back) < 1.0:
				A.free = false
				A.pull = 4.0
				A.want = q + Vector3(REST[i].x * 0.8, 120.0, DEEP)
			elif (A.hulk as Dictionary).is_empty():
				A.hulk = h.wreck(Vector2.ZERO)
				A.free = true
				A.pull = 3.0
				d.rumble(0.8)
				light(A.tip, 420.0, 0.8, 0.8)
			elif float(A.back) > 2.0:
				A.back = -1.0

func hold(i: int, at: Vector3, pull := 5.0):
	arms[i].free = false
	arms[i].want = at
	arms[i].pull = pull

func let_go(i: int):
	arms[i].free = true
	arms[i].pull = 3.0
	arms[i].lift = 0.0

func light(at: Vector3, r: float, k: float, of := 0.6, col := RED):
	flares.append({"p": at, "r": r, "k": k, "t": of, "of": of, "col": col})

func mark_k(m: Dictionary) -> float:
	return clampf(float(m.t) / float(m.of), 0.0, 1.0)

func chip(at: Vector3, v: Vector3, s: float, k := -1):
	if chips.size() < 40:
		chips.append({"p": at, "v": v, "s": s, "k": rng.randi() % 2 if k < 0 else k, "t": 0.0, "a": rng.randf() * TAU})

# -------------------------------------------------------- what is in the air

func _stings(dt: float):
	var m := me()
	for i in range(stings.size() - 1, -1, -1):
		var s: Dictionary = stings[i]
		s.t = float(s.t) + dt
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		if stage == "fight" and (s.p as Vector2).distance_to(m) < (34.0 if bool(s.glob) else 27.0):
			if d.blow(0.17 if bool(s.glob) else 0.14, s.p, str(s.id), (s.v as Vector2).normalized() * 220.0) or d.gone():
				if stage != "fight" or stings.size() <= i:
					return
				stings.remove_at(i)
				continue
		if float(s.t) > 4.2 or (s.p as Vector2).length() > 1400.0 or h.rock(s.p) > 0.0:
			if bool(s.glob) and h.rock(s.p) > 0.0:
				g.strikes.dust((s.p as Vector2) + h.at, 40.0)
			stings.remove_at(i)

## Two wrecks meet, or a wreck and you.
func _wreckage(at: Vector2, r: float, big := true):
	g.blasts.add(at + h.at, r * 0.95)
	g.blasts.shock(at + h.at, r * 2.6, 0.7, Color(1.0, 0.62, 0.36))
	g.audio.play("explode", h.at + at, 2.0, 0.6)
	g.audio.play("break", h.at + at, 3.0, 0.5)
	light(v3(at, 40), r * 6.0, 1.6, 0.6, Color(1.0, 0.6, 0.3))
	d.quake(10.0 if big else 6.0)
	for i in range(9):
		var a := i * 0.7 + rng.randf() * 0.5
		chip(v3(at, 20), Vector3(cos(a), sin(a), rng.randf_range(0.0, 0.5)) * rng.randf_range(160, 420), rng.randf_range(1.2, 2.6), 2)

func _thrown(dt: float):
	var m := me()
	for i in range(thrown.size() - 1, -1, -1):
		var w: Dictionary = thrown[i]
		w.p = (w.p as Vector2) + (w.v as Vector2) * dt
		w.z = move_toward(float(w.z), 0.0, dt * 340.0)
		w.turn = float(w.turn) + dt * 2.6
		w.roll = float(w.roll) + dt * 1.9
		w.t = float(w.t) + dt
		if fposmod(float(w.t), 0.05) < dt:
			chip(v3(w.p, float(w.z)), v3((w.v as Vector2) * 0.25), 0.9, 2)
		var hit := false
		for s in h.stones:                               # what it dropped is in the way
			if (s.p as Vector2).distance_to(w.p) < (float(s.r) + float(w.r)) * 0.72:
				s.v = (s.v as Vector2) + (w.v as Vector2) * 0.12
				hit = true
				break
		if not hit and stage == "fight" and float(w.z) < 60.0 and (w.p as Vector2).distance_to(m) < float(w.r) * 0.82 + 14.0:
			hit = d.blow(0.26, w.p, str(w.id), (w.v as Vector2).normalized() * 520.0)
			if thrown.size() <= i:
				return
		if hit:
			_wreckage(w.p, float(w.r))
		if hit or absf((w.p as Vector2).x) > 1500.0 or (w.p as Vector2).y > 1150.0:
			d.passed(str(w.id))
			thrown.remove_at(i)

func _loose(dt: float):
	for i in range(chips.size() - 1, -1, -1):
		var c: Dictionary = chips[i]
		c.t = float(c.t) + dt
		c.v = (c.v as Vector3) * (1.0 - 1.1 * dt)
		c.p = (c.p as Vector3) + (c.v as Vector3) * dt
		if float(c.t) > 2.4:
			chips.remove_at(i)
	for i in range(flares.size() - 1, -1, -1):
		flares[i].t = float(flares[i].t) - dt
		if float(flares[i].t) <= 0.0:
			flares.remove_at(i)
	if stage != "fight":
		return
	for s in h.stones:                                   # they come to rest where you can use them
		s.v = (s.v as Vector2) * (1.0 - 0.5 * dt)
		if move != "gulp":
			var home := Vector2(clampf(s.p.x, -640.0, 640.0), clampf(s.p.y, 180.0, 430.0))
			s.v = (s.v as Vector2) + (home - (s.p as Vector2)) * 0.6 * dt
		for x in h.stones:
			var o := (s.p as Vector2) - (x.p as Vector2)
			if o.length() > 0.1 and o.length() < 230.0:
				s.v = (s.v as Vector2) + o.normalized() * (230.0 - o.length()) * 1.2 * dt

# ------------------------------------------------------------- the way in

## Through the field, towards what looks like a ship's lights.
func _chase(dt: float):
	close = minf(1.0, close + dt / 21.0)
	h.far = minf(close, 0.99)
	h.red_at = Vector2(0, -260)
	h.red = 0.6 * close * close * (1.0 - smoothstep(0.90, 1.0, close))
	spawn -= dt
	if spawn <= 0.0 and close < 0.86:
		spawn = 0.95
		var n := int(told.get("n", 0))
		told["n"] = n + 1
		var x := clampf(me().x + rng.randf_range(-90.0, 90.0), -760.0, 760.0) if n % 3 == 0 else rng.randf_range(-820.0, 820.0)
		var w: Dictionary = h.wreck(Vector2(x, -900.0), Vector2(rng.randf_range(-26.0, 26.0), rng.randf_range(210.0, 280.0)))
		if not h.stones.any(func(s): return (s.p as Vector2).distance_to(w.p) < 250.0):
			h.stones.append(w)
	h.stones = h.stones.filter(func(s): return (s.p as Vector2).y < 1250.0)
	if close > 0.30 and once("see"):
		d.hint("Running lights ahead. Somebody is still flying in here")
	if close > 0.62 and once("snatch"):                  # one of the wrecks ahead is taken
		told["w"] = h.wreck(Vector2(290, -90))
		d.rumble(1.0)
		d.growl()
	if close > 0.76 and once("see2"):
		d.roar(0.6)
		d.hint("Those are not running lights")
	if close >= 1.0:
		size_up(d.tier)
		begin()

func begin():
	stage = "fight"
	close = 1.0
	h.far = 1.0
	h.stones = h.stones.filter(func(s): return (s.p as Vector2).y > 60.0 and (s.p as Vector2).y < 560.0 and (s.p as Vector2).distance_to(me()) > 120.0).slice(0, 2)
	for i in range(2 - h.stones.size()):                 # a little cover from the start
		h.stones.append(h.wreck(Vector2(-560.0 if i == 0 else 580.0, 330.0 + 50.0 * i)))
	for s in h.stones:
		s.v = Vector2.ZERO
	q = Vector3(0, -1050, HANG)
	qv = Vector3.ZERO
	to = v3(HOME, HANG)
	pace = 420.0
	lean = 0.0
	nod = 0.0
	for i in range(arms.size()):
		arms[i].tip = q + (REST[i] as Vector3)
		arms[i].v = Vector3.ZERO
		let_go(i)
	move = "arrive"
	ms = 0
	mt = 0.0
	told = {}
	d.drag = Vector2.ZERO
	if not g.smoke:
		g.zoom_target = 0.72

# ------------------------------------------------------------------ the fight

func phase() -> int:
	return 0 if left() > 4 else 1 if left() > 2 else 2

func _fight(dt: float):
	if move == "":
		breathe -= dt
		_float()
		if breathe <= 0.0:
			_next()
		return
	call("_m_" + move, dt)

func _next():
	if goals.owed and p < 2:
		start(goals.fall)
		return
	if phase() > p:
		p = phase()
		d.stage_up(p)
		seq = []
		si = 0
		start("reel")
		return
	if si >= seq.size():
		var L: Array = SEQS[p]
		var i := 0 if last < 0 else rng.randi() % L.size()
		if i == last:
			i = (i + 1) % L.size()
		last = i
		seq = L[i]
		si = 0
	var m = seq[si]
	si += 1
	start(m, 1.1 - PHASE_WARN * p)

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
	marks = []
	breathe = rest
	open_t = 0.0
	goals.up()
	pace = 150.0
	lean_to = 0.0
	nod_to = 0.0
	sq_to = INF
	fat_to = 0.0
	h.suck = 0.0
	for i in range(arms.size()):
		if float(arms[i].back) < 0.0 or not (arms[i].hulk as Dictionary).is_empty():
			let_go(i)
	d.landed = {}

## Back to the beginning of an order: you were put down.
func again():
	seq = []
	si = 0
	last = -1
	# (new lists: this can come from inside a walk over one of them)
	stings = []
	thrown = []
	done(2.0)
	to = v3(HOME, HANG)

func _float():
	to = Vector3(HOME.x + clampf(me().x * 0.35, -260.0, 260.0), HOME.y + 22.0 * sin(t * 0.5), HANG)

## It comes down out of the dark with all it holds.
func _m_arrive(_dt: float):
	to = v3(HOME, HANG)
	if ms == 0:
		if mt > 1.3:
			d.title(NAME)
			d.roar(1.3)
			d.quake(8.0)
			sq_to = 1.2
			to_ms(1)
	else:
		if mt > 0.35:
			sq_to = -0.9
		if mt > 1.9:
			d.hint("The red lights on its arms: put them out and it drops what it holds", "eyes")
			done(0.3)

## A stage lost: it draws itself in, and shudders.
func _m_reel(_dt: float):
	_float()
	sq_to = 0.9 + 0.4 * sin(mt * 22.0) if mt < 1.0 else -0.8
	lean_to = 0.25 * sin(mt * 7.0)
	if mt > 1.9:
		done(0.2)

## Which arm of `hands()` the k-th blow of a move uses.
func _hand(k: int) -> int:
	var L := hands()
	return int(L[k % mini(L.size(), 2)])

## A wreck, swept through where you are, at the end of an arm.
func _m_swing(dt: float):
	_float()
	if ms == 0:
		if once("pick"):
			told["i"] = _hand(int(told.get("n", 0)))
			told["s"] = signf(REST[int(told.i)].x)
			d.growl()
		var i := int(told.i)
		var s := float(told.s)
		var hub := v2(q)
		var r := clampf(me().distance_to(hub), 380.0, 900.0)
		told["r"] = r
		var a := PI / 2 - s * 1.75                      # up and back on its own side ...
		hold(i, Vector3(hub.x + cos(a) * r, hub.y + sin(a) * r * 0.9, 130.0), 5.5)
		arms[i].lift = 90.0
		lean_to = -0.30 * s
		sq_to = 0.7
		if mt > tell * (1.0 if int(told.get("n", 0)) == 0 else 0.75):
			told["a"] = a
			told["n"] = int(told.get("n", 0)) + 1
			d.landed = {}
			g.audio.play("warp", h.at + me(), 1.0, 0.45)
			to_ms(1)
	elif ms == 1:                                        # ... and all the way round past you
		var i := int(told.i)
		var s := float(told.s)
		var u := clampf(mt / 0.80, 0.0, 1.0)
		var a := float(told.a) + s * 3.1 * (u * u * (3.0 - 2.0 * u))
		var at := Vector2(q.x + cos(a) * float(told.r), q.y + sin(a) * float(told.r))
		hold(i, v3(at, 0.0), 16.0)
		arms[i].lift = 0.0
		lean_to = 0.34 * s
		sq_to = -0.5
		var tip := v2(arms[i].tip)
		var r := float(arms[i].hulk.get("r", 40.0)) * 0.92
		lane = [tip, tip + v2(arms[i].v) * 0.02, 1.0]
		for x in h.stones:                               # it takes what lies in its way with it
			if (x.p as Vector2).distance_to(tip) < r + float(x.r) and once("st%d" % h.stones.find(x)):
				x.v = (x.v as Vector2) + v2(arms[i].v) * 0.35
				_wreckage(((x.p as Vector2) + tip) * 0.5, 46.0, false)
		if u > 0.12 and u < 0.92 and tip.distance_to(me()) < r + 16.0:
			d.blow(0.24, tip, "swing", v2(arms[i].v).limit_length(620.0))
			if move != "swing":
				return
		if fposmod(mt, 0.05) < dt:
			chip(arms[i].tip, (arms[i].v as Vector3) * 0.2, 0.9, 2)
		if u >= 1.0:
			d.passed("swing")
			lane = []
			to_ms(2)
	elif mt > 0.35:
		let_go(int(told.i))
		if int(told.n) < 2 + mini(p, 1):
			told.erase("pick")
			to_ms(0)
		elif mt > 0.7:
			done(0.3)

## It throws what it holds, and goes down into the gas for another.
func _m_hurl(_dt: float):
	_float()
	var n := 2 + p
	if ms == 0:
		if once("pick"):
			told["i"] = _hand(int(told.get("n", 0)))
			told["s"] = signf(REST[int(told.i)].x)
			d.growl()
		var i := int(told.i)
		var s := float(told.s)
		hold(i, q + Vector3(s * 520.0, -40.0, 300.0), 5.5)
		arms[i].lift = 120.0
		lean_to = 0.32 * s
		sq_to = 0.8
		if (arms[i].hulk as Dictionary).is_empty():
			arms[i].hulk = h.wreck(Vector2.ZERO)
			arms[i].back = -1.0
		if mt > tell * (1.0 if int(told.get("n", 0)) == 0 else 0.7):
			var w: Dictionary = arms[i].hulk
			var from := v2(arms[i].tip)
			var m := me()
			var aim := (m + (g.S.velocity as Vector2) * clampf(from.distance_to(m) / THROW, 0.0, 0.9) * 0.75 - from).normalized()
			told["n"] = int(told.get("n", 0)) + 1
			w.merge({"p": from, "v": aim * THROW, "z": (arms[i].tip as Vector3).z, "id": "hurl%d" % int(told.n), "t": 0.0}, true)
			thrown.append(w)
			arms[i].hulk = {}
			hold(i, v3(from + aim * 420.0, 40.0), 9.0)
			arms[i].lift = 0.0
			lean_to = -0.34 * s
			sq_to = -0.7
			g.audio.play("warp", h.at + from, 2.0, 0.5)
			d.quake(6.0)
			to_ms(1)
	elif ms == 1:
		if mt > 0.45 and once("down%d" % int(told.n)):
			arms[int(told.i)].back = 0.0
		if mt > 0.62:
			if int(told.n) < n:
				told.erase("pick")
				to_ms(0)
			elif thrown.is_empty() or mt > 1.8:
				done(0.3)

## It snaps shut, and the threads round its rim fly out in a ring.
func _m_sting(_dt: float):
	_float()
	var n := 2 + mini(p, 1)
	if ms == 0:
		sq_to = -1.2
		h.red = 0.9
		if once("g%d" % int(told.get("n", 0))):
			g.audio.play("warp", h.at + v2(q), -4.0, 1.3)
		if mt > tell * (0.95 if int(told.get("n", 0)) == 0 else 0.6):
			var k := int(told.get("n", 0))
			var from := mouth_at()
			var many := 34
			var off := rng.randf() * TAU
			for i in range(many):
				if i % 11 in [0, 1, 2]:
					continue
				var a := off + i * TAU / many
				stings.append({"p": from + Vector2.from_angle(a) * 110.0, "v": Vector2.from_angle(a) * STING_V * (1.0 + 0.08 * p), "t": 0.0, "id": "sting%d" % k, "a": a, "glob": false})
			d.landed.erase("sting%d" % k)
			told["n"] = k + 1
			sq_to = 1.4
			d.quake(6.0)
			light(v3(from, 60), 700.0, 1.6, 0.6)
			g.blasts.shock(h.at + from, 330.0, 0.6, RED)
			g.audio.play("ray_strike", h.at + from, 0.0, 0.7)
			to_ms(1)
	elif ms == 1 and mt > 0.4:
		to_ms(0 if int(told.n) < n else 2)
	elif ms == 2:
		sq_to = INF
		if mt > 1.5 or stings.is_empty():
			for k in range(n):
				d.passed("sting%d" % k)
			done(0.3)

## An arm goes under the gas, follows you there, and comes up with what it holds.
func _m_reach(_dt: float):
	_float()
	if ms == 0:
		if once("pick"):
			told["i"] = _hand(int(told.get("n", 0)))
			d.growl()
		var i := int(told.i)
		var u := clampf(mt / (tell * 1.15), 0.0, 1.0)
		var m := me() + (g.S.velocity as Vector2) * 0.12
		if u < 0.80:
			told["at"] = v2(arms[i].tip) if u < 0.3 else m.clamp(Vector2(-900, -40), Vector2(900, 640))
		hold(i, v3(told.at, DEEP * smoothstep(0.0, 0.35, u) if u < 0.80 else DEEP * 0.75), 7.0)
		d.rumble(0.9 * u)
		light(arms[i].tip, 300.0, 0.10 + 0.25 * u, 0.1)
		if u >= 1.0:
			told["n"] = int(told.get("n", 0)) + 1
			told["at"] = v2(arms[i].tip) if v2(arms[i].tip).distance_to(told.at) > 60.0 else told.at
			d.landed = {}
			to_ms(1)
	elif ms == 1:
		var i := int(told.i)
		hold(i, v3(told.at, 190.0), 17.0)
		if (arms[i].tip as Vector3).z > -70.0 and once("up%d" % int(told.n)):
			var r := float(arms[i].hulk.get("r", 50.0)) + 12.0
			marks.append({"p": told.at, "r": r, "t": 0.3, "of": 0.34})
			d.burst(told.at, r * 0.5)
			d.quake(11.0)
			g.blasts.shock(h.at + (told.at as Vector2), r * 2.6, 0.7, Color(0.55, 0.7, 1.0))
			g.audio.play("break", h.at + (told.at as Vector2), 3.0, 0.6)
			light(v3(told.at, 40), 460.0, 1.2, 0.5)
			if me().distance_to(told.at) < r:
				d.blow(0.24, told.at, "reach", (me() - (told.at as Vector2)).normalized() * 480.0)
				if move != "reach":
					return
			d.passed("reach")
		if mt > 0.62:
			let_go(i)
			if int(told.n) < 3 + p:
				told.erase("pick")
				to_ms(0)
			else:
				done(0.3)

## Two arms, a wreck in each, one on either side of you.
func _m_crush(_dt: float):
	_float()
	if ms == 0:
		if once("pick"):
			var L := hands()
			var a := int(L[0])
			var b := a
			for x in L:
				if signf(REST[x].x) != signf(REST[a].x):
					b = int(x)
					break
			told["a"] = a if REST[a].x < 0.0 else b
			told["b"] = b if REST[a].x < 0.0 else a
			for x in [a, b]:
				if (arms[x].hulk as Dictionary).is_empty():
					arms[x].hulk = h.wreck(Vector2.ZERO)
					arms[x].back = -1.0
			d.growl()
		var u := clampf(mt / (tell * 1.2), 0.0, 1.0)
		if u < 0.82:
			told["at"] = me() + (g.S.velocity as Vector2) * 0.10
		var out := 360.0 + 60.0 * smoothstep(0.8, 1.0, u)
		hold(int(told.a), v3(told.at, 50.0) - Vector3(out, 0, 0), 7.5)
		hold(int(told.b), v3(told.at, 50.0) + Vector3(out, 0, 0), 7.5)
		sq_to = 0.6
		if u >= 1.0:
			told["n"] = int(told.get("n", 0)) + 1
			d.landed = {}
			g.audio.play("warp", h.at + (told.at as Vector2), 2.0, 0.6)
			to_ms(1)
	elif ms == 1:
		hold(int(told.a), v3(told.at) - Vector3(34, 0, 0), 19.0)
		hold(int(told.b), v3(told.at) + Vector3(34, 0, 0), 19.0)
		var gap: float = arms[int(told.b)].tip.x - arms[int(told.a)].tip.x
		if gap < 190.0 and once("met%d" % int(told.n)):
			marks.append({"p": told.at, "r": 130.0, "t": 0.3, "of": 0.34})
			_wreckage(told.at, 84.0)
			d.quake(15.0)
			var o := me() - (told.at as Vector2)
			if absf(o.x) < 180.0 and absf(o.y) < 88.0:
				d.blow(0.30, told.at, "crush", Vector2(o.x * 0.4, signf(o.y + 0.01) * 520.0), "CRUSHED")
				if move != "crush":
					return
			d.passed("crush")
		if mt > 0.6:
			let_go(int(told.a))
			let_go(int(told.b))
			if int(told.n) < 2:
				told.erase("pick")
				to_ms(0)
			elif mt > 1.0:
				done(0.35)

## Up out of the picture; then all of it comes down on you, mouth first.
func _m_drop(_dt: float):
	if ms == 0:
		sq_to = 1.0 if fposmod(mt, 0.5) < 0.2 else -0.6
		pace = 1500.0
		to = Vector3(q.x, HOME.y - 60.0, 1050.0)
		if once("up"):
			d.roar(0.6)
		if mt > tell * 1.1:
			to_ms(1)
	elif ms == 1:
		var u := clampf(mt / (tell * 1.35), 0.0, 1.0)
		if u < 0.80:
			told["at"] = (me() + (g.S.velocity as Vector2) * 0.15).clamp(Vector2(-820, 60), Vector2(820, 600))
		q = Vector3(lerpf(q.x, told.at.x, 0.12), lerpf(q.y, told.at.y, 0.12), 1250.0)
		to = q
		nod_to = -0.95
		sq_to = -1.1
		d.rumble(1.2 * u)
		light(v3(told.at, 20), 380.0, 0.15 + 0.7 * u, 0.1)       # its red light on you, before it
		if u >= 1.0:
			d.landed = {}
			g.audio.play("warp", h.at + (told.at as Vector2), 4.0, 0.4)
			to_ms(2)
	elif ms == 2:
		var u := clampf(mt / 0.34, 0.0, 1.0)
		q = v3(told.at, lerpf(1250.0, 60.0, u * u))
		qv = Vector3.ZERO
		to = q
		nod = -0.95
		sq_to = 1.3
		if u >= 1.0:
			d.slam_at(told.at)
			marks.append({"p": told.at, "r": 270.0, "t": 0.3, "of": 0.34})
			g.blasts.shock(h.at + (told.at as Vector2), 620.0, 1.0, RED)
			light(v3(told.at, 60), 900.0, 1.6, 0.8)
			for s in h.stones:                               # everything loose is thrown clear
				var o: Vector2 = (s.p as Vector2) - (told.at as Vector2)
				s.v = (s.v as Vector2) + o.normalized() * 60000.0 / maxf(160.0, o.length())
			to_ms(3)
			if me().distance_to(told.at) < 262.0:
				d.blow(0.30, told.at, "drop", (me() - (told.at as Vector2)).normalized() * 620.0, "UNDER ITS MOUTH")
				if move != "drop":
					return
			d.passed("drop")
	elif ms == 3:
		to = q
		sq_to = 0.4 * sin(mt * 9.0)
		if mt > 1.5:                                     # (it lies there a moment: its stomach is right before you)
			to_ms(4)
	else:
		pace = 620.0
		to = v3(HOME, HANG + 80.0)
		nod_to = 0.0
		sq_to = INF
		if q.distance_to(to) < 130.0 or mt > 1.8:
			done(0.2)

## Its mouth comes round to you, and what it couldn't digest comes out.
func _m_spew(_dt: float):
	_float()
	nod_to = 0.45
	var n := 3
	if ms == 0:
		sq_to = -1.1
		fat_to = 0.8
		if once("g"):
			d.growl()
		if mt > tell * (1.0 if int(told.get("n", 0)) == 0 else 0.62):
			var k := int(told.get("n", 0))
			var from := mouth_at()
			var aim := (me() + (g.S.velocity as Vector2) * 0.3 - from).angle()
			var many := 15
			var gap := rng.randi_range(3, many - 6)
			for i in range(many):
				if i in [gap, gap + 1, gap + 2]:
					continue
				var a := aim + (i - (many - 1) * 0.5) * 0.115
				stings.append({"p": from + Vector2.from_angle(a) * 60.0, "v": Vector2.from_angle(a) * (430.0 + 26.0 * sin(i * 2.3)), "t": 0.0, "id": "spew%d" % k, "a": a, "glob": true})
			d.landed.erase("spew%d" % k)
			told["n"] = k + 1
			sq_to = 1.3
			d.quake(7.0)
			g.audio.play("break", h.at + from, 1.0, 0.5)
			light(v3(from, 60), 520.0, 1.4, 0.5)
			to_ms(1)
	elif ms == 1 and mt > 0.38:
		to_ms(0 if int(told.n) < n else 2)
	elif ms == 2:
		fat_to = 0.0
		nod_to = 0.0
		if mt > 1.4 or stings.is_empty():
			for k in range(n):
				d.passed("spew%d" % k)
			done(0.3)

## It opens, and everything runs to its mouth: gas, wrecks, and you.
func _m_gulp(dt: float):
	_float()
	pace = 70.0
	if ms == 0:
		nod_to = 0.55
		sq_to = -1.3
		if once("g"):
			d.roar(0.8)
		h.suck = 0.3 * clampf(mt / tell, 0.0, 1.0)
		if mt > tell * 0.9:
			told["ate"] = 0
			g.audio.play("warp", h.at + v2(q), 3.0, 0.35)
			to_ms(1)
	elif ms == 1:
		var u := clampf(mt / (3.0 + 0.3 * p), 0.0, 1.0)
		var at := mouth_at()
		h.suck = minf(1.0, 0.3 + mt * 1.4)
		sq_to = -1.3 + 0.25 * sin(mt * 26.0)
		fat_to = u
		d.rumble(1.6)
		var o := at - me()
		var top_v := maxf(200.0, float(g.ship.st.top))
		d.drag = o.normalized() * top_v * lerpf(0.42, 0.66, u) * clampf(1.25 - o.length() / 1500.0, 0.45, 1.0)
		if o.length() < 120.0:
			d.blow(0.30, at, "gulp", -o.normalized() * 820.0, "SPAT OUT")
			if move != "gulp":
				return
		for i in range(h.stones.size() - 1, -1, -1):         # the more it eats, the longer it lies there
			var s: Dictionary = h.stones[i]
			var b: Vector2 = at - (s.p as Vector2)
			s.v = (s.v as Vector2) + b.normalized() * 330.0 * dt
			s.spin = float(s.spin) + dt * 0.8
			if b.length() < 110.0:
				h.stones.remove_at(i)
				told["ate"] = int(told.ate) + 1
				_wreckage(at, 60.0, false)
				sqv += 6.0
				d.say("SWALLOWED", at)
		if rng.randf() < 0.5:
			var a := rng.randf() * TAU
			chip(v3(at + Vector2.from_angle(a) * rng.randf_range(300, 620), 10), v3(Vector2.from_angle(a + PI) * 620.0), rng.randf_range(0.6, 1.4), 2)
		if u >= 1.0:
			d.passed("gulp")
			h.suck = 0.0
			var ate := int(told.ate)
			move = "full"
			trace.append("full")
			told = {"ate": ate}
			if not hinted.has("full"):
				hinted["full"] = true
				d.hint(HINTS.full)
			to_ms(0)

## So full that it can't shut itself: its mouth to you, its belly alight. Yours.
func _m_full(_dt: float):
	_float()
	pace = 60.0
	h.suck = 0.0
	nod_to = 0.38
	fat_to = 1.0
	if ms == 0:
		sq_to = 0.2
		if mt > 0.45:
			open_t = goals.open((4.0 if p == 0 else 3.7) + 0.8 * mini(int(told.get("ate", 0)), 3))
			d.growl()
			to_ms(1)
	elif ms == 1:
		sq_to = 0.25 * sin(mt * 5.0) if not goals.down else 0.5 * sin(mt * 12.0)
		lean_to = 0.16 * sin(mt * 1.7) * (2.0 if goals.down else 1.0)
		if open_t <= 0.0:
			to_ms(2)
	elif mt > 0.35:
		while h.stones.size() < 2 and p < 2:                 # more of them come up out of the gas
			h.stones.append(h.wreck(Vector2(rng.randf_range(300, 640) * (1.0 if h.stones.size() == 0 else -1.0), 700.0), Vector2(0, -60)))
		done(0.4)

# ------------------------------------------------------- it against you, you against it

## Its bell is in your way.
func _touch():
	if d.gone() or move == "drop":
		return
	var m := me()
	var c := middle()
	var o := (m - c) * Vector2(1.0, 1.15)
	if o.length() > BELL * 0.88:
		return
	var n := o.normalized() if o.length() > 0.5 else Vector2.DOWN
	if not d.landed.has("rub"):
		d.landed["rub"] = true
		d.hurt(0.02, c + h.at)
	d.shove(n * minf(BELL * 0.88 - o.length(), 26.0), n)

## Which part of it a round at `at` meets: -2 none, the number of a light that glows, or SPOTS for the rest of it.
func struck(at: Vector2) -> int:
	if stage in ["tunnel", "dead"]:
		return -2
	var o := _pose()
	var gold: Array = goals.now()
	var best := INF
	var on := -2
	for i in range(SPOTS):
		if not alive(i) or not (gold.has(i) or goals.down):
			continue
		var x: float = Body.flat(_line(o, i)[Body.KNOT] if i < HOLDS else Body.lobe(o, i - HOLDS)).distance_to(at)
		var r := 62.0 if i < HOLDS else 120.0
		if x < r and x < best:
			best = x
			on = i
	if on >= 0:
		return on
	var c := Body.flat(Body.spot(o, 60.0, 0, 0))
	return SPOTS if ((at - c) * Vector2(1.0, 1.15)).length() < BELL * 0.8 else -2

func shot(i: int, amt: float):
	if stage != "fight":
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	if goals.down or open_t > 0.0 and i == SPOTS:    # it lies there: anywhere will do
		for c in range(SPOTS) if goals.down else goals.now():
			if alive(c):
				wound(c, amt)
				return
	if i < 0 or i >= SPOTS or not alive(i):
		flash = maxf(flash, 0.10)
		return
	wound(i, amt)

func wound(c: int, amt: float):
	if stage != "fight" or c >= pools.size() or not alive(c):
		return
	amt *= goals.worth(c, OPEN if open_t > 0.0 else CLENCH) if goals.now().has(c) or goals.down else HIDE
	if goals.down and p < 2 and left() <= 4 - 2 * p - 1:
		return                                       # one ahead is as much as it gives you
	amt = minf(amt, float(pools[c]))
	hot[c] = 0.6
	pools[c] = float(pools[c]) - amt
	if float(pools[c]) <= 0.5:
		pools[c] = 0.0
		_burst(c)
	hp = 0.0
	for k in pools:
		hp += float(k)
	if left() == 0:
		_die()

## A light goes out: that arm hangs, and the wreck it held is yours.
func _burst(c: int):
	flash = 1.0
	var o := _pose()
	var at := Body.flat(_line(o, c)[Body.KNOT] if c < HOLDS else Body.lobe(o, c - HOLDS))
	for k in range(18):
		g.fx_spark(at + h.at + Vector2.from_angle(k * 2.4) * (10.0 + k * 3.0), RED, 9.0)
	g.blasts.add(at + h.at, 56.0)
	g.blasts.shock(at + h.at, 280.0, 0.7, RED)
	light(v3(at, 60), 600.0, 2.0, 0.9)
	for i in range(12):
		chip(v3(at, 30), Vector3(rng.randf_range(-300, 300), rng.randf_range(-300, 300), rng.randf_range(0, 160)), rng.randf_range(0.8, 1.5), i % 2)
	if c < HOLDS:
		_drop_hulk(c, Vector2(signf(REST[c].x) * 30.0, 90.0))
		arms[c].back = -1.0
		let_go(c)
	sqv += 14.0
	d.quake(9.0)
	d.roar(0.8)
	g.audio.play("break", h.at + at, 3.0, 0.6)
	if left() > 0:
		d.say("ARM DOWN" if c < HOLDS else "STOMACH TORN", at)
	goals.broke(c)

func _drop_hulk(i: int, v: Vector2):
	var w: Dictionary = arms[i].hulk
	if w.is_empty():
		return
	w.p = v2(arms[i].tip)
	w.v = v
	arms[i].hulk = {}
	if h.stones.size() >= 5:
		h.stones.remove_at(0)
	h.stones.append(w)

func _targets():
	var off: Vector2 = h.at + Vector2(0, 30000)
	var now: Array = goals.now()
	for c in range(targets.size()):
		var s: Dictionary = targets[c]
		var ok: bool = stage == "fight" and alive(c) and (now.has(c) or goals.down)
		s.disabled = not ok
		s.p = spot_at(c) + h.at if ok else off
		s.hp = maxf(1.0, float(pools[c]) if ok else 1.0)

# ------------------------------------------------------------------- the end

func _die():
	stage = "dying"
	ms = 0
	mt = 0.0
	told = {}
	stings = []
	thrown = []
	marks = []
	lane = []
	open_t = 0.0
	h.suck = 0.0
	goals.up()
	d.drag = Vector2.ZERO
	d.roar(1.6)
	d.quake(14.0)

## Its arms open one after another; its bell folds, and it sinks; what it ate last drifts out, lights on.
func _dying(dt: float):
	d.safe_t = maxf(d.safe_t, 0.5)
	pace = 60.0
	nod_to = 0.30
	lean_to = 0.35
	fat_to = 0.0
	for i in range(arms.size()):
		if mt > 0.4 + 0.45 * i and once("arm%d" % i):
			_drop_hulk(i, Vector2(signf(REST[i].x) * 40.0, 26.0))
			d.rumble(1.2)
		arms[i].free = false
		arms[i].pull = 1.6
		arms[i].want = q + Vector3(REST[i].x * 0.6, 330.0, -160.0)
	sq_to = 0.9 * sin(mt * (9.0 - mt * 1.2)) * maxf(0.0, 1.0 - mt / 4.0)
	shrink = lerpf(1.0, 0.72, smoothstep(1.6, 6.0, mt))
	if fposmod(mt, 0.55) < dt and mt < 3.6:
		var at := middle() + Vector2(rng.randf_range(-190, 190), rng.randf_range(-130, 130))
		g.blasts.add(h.at + at, 46.0)
		light(v3(at, 40), 420.0, 1.2, 0.5)
	ship = clampf((mt - 2.2) / 3.2, 0.0, 1.0)
	ship = ship * ship * (3.0 - 2.0 * ship)
	to = v3(HOME, HANG) + Vector3(-160.0, -30.0, -560.0) * smoothstep(3.0, 6.4, mt)
	pace = 60.0 + 200.0 * smoothstep(3.0, 5.0, mt)
	if ship > 0.0 and once("out"):
		told["ship"] = Body.spot(_pose(), 66.0, 0.0, 56.0)
		d.hint("Something is coming out of it. Her lights are on")
	if mt > 6.4:
		stage = "dead"
		d.won()

# --------------------------------------------------------------------- drawing

func draw(v, under: bool):
	if under:
		h.draw_motes(v)
		return
	var c := v3(h.at)
	for s in h.stones:
		Body.hulk(v, s, v3(s.p, 0.0) + c)
	for w in thrown:
		Body.hulk(v, w, v3(w.p, float(w.z)) + c)
	if stage == "tunnel":
		_ahead(v, c)
		return
	if told.has("ship"):                                 # she is out, and hangs there while it sinks
		var at := _freed()
		v.put_limb(Body.INSIDE, at + c, Limbs.aim(Vector3(cos(0.5 + ship), sin(0.5 + ship), 0.1), Vector3(0.1 * sin(t), 0.25, 1).normalized()), Vector3(0, 0, 16), BIG * (0.92 + 0.10 * ship), 0.0, v.near(at + c) + 60.0)
		var nose := Vector2.from_angle(0.5 + ship)
		var warm: Color = v.energy(Color(1.0, 0.80, 0.45))
		for l in [Vector2(76, 0), Vector2(-8, 52), Vector2(-8, -52), Vector2(-70, 0)]:
			Energy.orb(v, v2(at) + h.at + nose * l.x + nose.orthogonal() * l.y, 5.0 + 1.5 * sin(t * 4.0 + l.y), warm, t, at.z + 34.0, v.near(at + c) + 70.0)
	if stage == "dead" and mt > 0.8:
		return
	var o := _pose()
	o.p = (o.p as Vector3) + c
	if told.has("ship"):
		o.ship = -1.0
	var gold: Dictionary = goals.gild()
	var lit := func(i: int) -> float: return float(gold.get(int(CLUSTERS[i]), 0.0))
	o.arms = []
	for i in range(arms.size()):
		o.arms.append({"line": Body.arm(o, i, (arms[i].tip as Vector3) + c, float(arms[i].lift)), "dead": not arm_ok(i) or stage != "fight", "hulk": arms[i].hulk, "gild": lit.call(i) if i < HOLDS else 0.0, "hot": float(hot.get(i, 0.0))})
	o.lobes = [{"on": alive(4), "gild": lit.call(4), "hot": hot.get(4, 0.0)}, {"on": alive(5), "gild": lit.call(5), "hot": hot.get(5, 0.0)}]
	o.mouths = []
	for i in range(Body.MOUTHS):
		o.mouths.append(Body.trail(o, i * 1.571 + 0.5, 0.2, 190.0, lag, i * 2.1))
	o.thins = []
	for i in range(Body.THINS):
		o.thins.append(Body.trail(o, [0.3, 2.84, 1.2, 1.9][i], 0.9, 170.0, lag * 1.3, i * 1.3))
	Body.draw(v, o)

## Where the last ship it swallowed has got to.
func _freed() -> Vector3:
	return (told.ship as Vector3).lerp(Vector3(30, 60, 10), ship)

## On the way in: three lights that hang together like a ship's. Then an arm comes down for a wreck.
func _ahead(v, c: Vector3):
	var u := smoothstep(0.12, 1.0, close)
	for i in range(3):
		var at := Vector3((i - 1) * (34.0 + 150.0 * u * u) + 14.0 * sin(t * 0.7 + i), -150.0 + 130.0 * u + 40.0 * absf(i - 1.0) - 1100.0 * smoothstep(0.90, 1.0, close), 0.0)
		v.put_limb(Body.N + "knot", at + c, Basis(), Vector3(0, 0, 21), 0.16 + 0.7 * u)
		v.add_light(v2(at + c), 30.0, 90.0 + 200.0 * u, RED, 0.9)
		h.lamp(at, 200.0 + 360.0 * u, RED, 0.8)
	if not told.has("w"):
		return
	var k := (close - 0.62) / 0.16
	if k > 1.0:
		return
	var w: Dictionary = told.w
	var at := v3(w.p) + Vector3(-90.0 * k * k, -900.0 * k * k, 40.0) + c
	var root := Vector3(120, -1500, 60) + c
	var tip := root.lerp(at, smoothstep(0.0, 0.35, k)) if k < 0.35 else at
	Body.hulk(v, w, at)
	var line := Body._line(root, root + Vector3(-260, 260, 60), tip + Vector3(180, -260, 60), tip, Body.FULL, t, 24.0, 1.0)
	Body._limb(v, {"t": t}, {"line": line, "hulk": w if k > 0.35 else {}}, v.near(tip) + 5.0, BIG)

func draw_rest(v):
	var c := v3(h.at)
	for s in stings:
		var a := float(s.a)
		if bool(s.glob):
			var x := a + float(s.t) * 5.0
			v.put_limb(Body.N + "glob", v3(s.p, 10.0) + c, Limbs.aim(Vector3(cos(x), sin(x), 0.4)), Vector3(0, 0, 10), 1.35)
		else:
			v.put_limb(Body.N + "hair_%d" % (int(absf(a) * 10.0) % 3), v3((s.p as Vector2) + Vector2.from_angle(a) * 26.0, 10.0) + c, Limbs.aim(Vector3(cos(a), sin(a), 0.0), Vector3(0.4 * sin(t * 9.0 + a * 3.0), 0.4 * cos(t * 9.0 + a), 1.0)), Vector3(48, 0, 8), 0.95)
	for k in chips:
		var x := float(k.a) + float(k.t) * 5.0
		var s := float(k.s) * minf(1.0, (2.4 - float(k.t)) * 1.5)
		if int(k.k) == 2:
			v.put_limb("vx_wreck_chunk_%d" % (int(float(k.a) * 10.0) % 2), (k.p as Vector3) + c, Limbs.aim(Vector3(cos(x), sin(x), sin(x * 1.3))), Vector3(0, 0, 3), 0.7 * s)
		else:
			v.put_limb(Body.N + "rag_%d" % int(k.k), (k.p as Vector3) + c, Limbs.aim(Vector3(cos(x), sin(x), sin(x * 1.3))), Vector3(0, 0, 4), 0.8 * s)

func lamps(v):
	for f in flares:
		var u := float(f.t) / float(f.of)
		h.lamp(f.p, float(f.r), f.col, float(f.k) * u)
		if v != null:
			v.add_light(v2(f.p) + h.at, 60.0, float(f.r) * 0.8, f.col, 0.7 * float(f.k) * u)
	if v != null and told.has("ship"):                   # her lights
		var at := _freed()
		v.add_light(v2(at) + h.at + Vector2(0, 40), at.z + 70.0, 200.0, Color(1.0, 0.84, 0.55), 1.3)
		h.lamp(at, 380.0, Color(1.0, 0.80, 0.50), 0.9)
	if v == null or stage in ["tunnel", "dead"]:
		return
	var o := _pose()
	var mid := Body.spot(o, 70.0, 0.0, 0.0)
	var k := (0.55 + 0.4 * fat) * shrink
	v.add_light(v2(mid) + h.at + Vector2(0, 30), mid.z + 40.0, 420.0, RED, k)
	var in_ := Body.spot(o, 66.0, 0.0, 56.0)              # (on the ship inside it)
	v.add_light(v2(in_) + h.at, in_.z + 70.0, 150.0, Color(1.0, 0.86, 0.7), 1.1 * shrink)
	v.add_light(v2(q) + h.at + Vector2(0, 150), 90.0, 360.0, RED, 0.55 * shrink)
	h.lamp(mid, 620.0, RED, 0.8 * k)
	for i in range(HOLDS):
		if alive(i) and stage == "fight":
			var at: Vector3 = _line(o, i)[Body.KNOT]
			h.lamp(at, 260.0, RED, 0.8)
			v.add_light(v2(at) + h.at, at.z + 50.0, 170.0, RED, 0.8)

func draw_flat(_ci: CanvasItem):
	pass

# ---------------------------------------------------------- the test player

func bot() -> Array:
	var m := me()
	if stage in ["dying", "dead"]:
		return [Vector2.ZERO, false, false, Vector2.INF]
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
	var go := Vector2.ZERO
	if stage == "tunnel":
		go = ((Vector2(m.x * 0.8, 420) - m) / 90.0).limit_length(1.0)
		for s in h.stones:
			var o := m - (s.p as Vector2)
			if o.y > -60.0 and o.y < 480.0 and absf(o.x) < float(s.r) + 80.0:
				go += Vector2(signf(o.x + 0.01) * 1.8, 0.3)
		return [go.limit_length(1.0), false, false, Vector2.INF]
	var dash := false
	var want := Vector2(q.x * 0.6 + 210.0 * sin(t * 0.5), 330.0)
	if p == 1:
		want.x = 420.0 * (1.0 if alive(3) else -1.0)
	if heed:
		match move:
			"swing":
				if ms == 1:
					var o := m - v2(arms[int(told.i)].tip)
					want = m + (m - v2(q)).normalized() * 260.0
					dash = o.length() < 210.0
			"reach":
				if ms == 0 and mt > 0.3:
					want = m + Vector2(-m.y + 300.0, m.x).normalized() * 320.0 if m.length() > 60.0 else m + Vector2(300, 0)
				dash = ms == 1 and mt < 0.1 and m.distance_to(told.at) < 130.0
			"crush":
				if ms == 0 and mt > tell * 0.9 or ms == 1:
					want = m + Vector2(0, 300.0 if m.y < 330.0 else -300.0)
					dash = ms == 1 and absf(m.y - told.at.y) < 100.0
			"drop":
				if told.has("at") and ms in [1, 2] and mt > (0.8 if ms == 1 else 0.0):
					want = m + (m - (told.at as Vector2) + Vector2(1, 0)).normalized() * 400.0
					dash = ms == 2 and m.distance_to(told.at) < 280.0
			"gulp":
				want = m + (m - mouth_at()).normalized() * 400.0
				dash = m.distance_to(mouth_at()) < 260.0
			"full":
				want = mouth_at() + Vector2(0, 300)
		for s in stings:
			var o := m - (s.p as Vector2)
			var v: Vector2 = s.v
			var when := clampf(o.dot(v) / maxf(1.0, v.length_squared()), 0.0, 0.8)
			var miss := o - v * when
			if when > 0.0 and miss.length() < 62.0:
				go += (miss.normalized() if miss.length() > 3.0 else v.orthogonal().normalized()) * 1.6
				dash = dash or when < 0.10 and miss.length() < 34.0
		for w in thrown:
			var o := m - (w.p as Vector2)
			var side := (w.v as Vector2).orthogonal().normalized()
			if o.dot(w.v) > 0.0 and absf(o.dot(side)) < float(w.r) + 60.0:
				go += side * signf(o.dot(side) + 0.01) * 3.0
				dash = dash or o.length() < 220.0
	want = want.clamp(Vector2(-880, 60), Vector2(880, 620))
	go += ((want - m) / 70.0).limit_length(1.6)
	for s in h.stones:
		var o := m - (s.p as Vector2)
		if o.length() < float(s.r) + 60.0:
			go += o.normalized() * 1.5
	var best := Vector2.INF
	var bd := INF
	for s in targets:
		if s.disabled:
			continue
		var at: Vector2 = (s.p as Vector2) - h.at
		if at.distance_to(m) < bd:
			bd = at.distance_to(m)
			best = at
	return [go.limit_length(1.0), best != Vector2.INF and bd < 760.0, dash, best]
