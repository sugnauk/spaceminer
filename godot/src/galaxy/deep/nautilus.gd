extends RefCounted
## The Black hole nautilus. It floats at the edge of a black hole on the light in
## the rooms of its shell. Break them one after another and it sinks towards the
## hole, until the hole takes it. deep/deep.gd has the ship and your tries; verge.gd
## the hole; naut_body.gd draws it. Positions count from the middle of the hole, y
## down; heights from your plane. It asks the same of the engine as moon_worm.gd.
##
## Everything it has is in its rooms: nine of them, three a stage, and those of
## the stage it is in glow gold. The hole pulls at you all the time, at rocks in
## flight too, and harder each stage; fly over its edge and it throws you out.

const Body := preload("res://src/galaxy/deep/naut_body.gd")
const Goals := preload("res://src/galaxy/deep/goals.gd")
const Limbs := preload("res://src/art/limbs.gd")

const NAME := "THE BLACK HOLE NAUTILUS"
const BLUE := Color(0.32, 0.86, 1.0)
const FIRE := Color(1.0, 0.56, 0.24)
const COL := BLUE
const DEATH := ["THE HOLE HAS IT", "The last light in its shell goes out, and nothing holds it up"]
const RISE := [[], ["IT IS SINKING", "The hole pulls harder down here. Keep your distance"], ["IT CLINGS ON", "Three lights hold it up now. Its arms won't let go of you"]]
const WAY_IN := "Let the hole pull you in, and keep clear of what falls with you"
const BLOWS := {}

const ROOMS := Body.ROOMS
const CLUSTERS := [0, 2, 4, 6, 8, 10, 12, 14, 16]     # (goals.gd counts in pairs)
const SETS := [[0, 1, 2], [3, 4, 5], [6, 7, 8]]
const BIG := 1.25                 # how much bigger than its model
const REACH := 26.0               # how near its shell your hull gets
const EDGE_T := 2.0
const EDGE_K := 1.35
const HIDE := 0.05                # of a shot that lands on bare shell
const CLENCH := 0.30              # on a room while it is shut
const OPEN := 1.6                 # and while it is open
const PHASES := [1.0, 0.667, 0.334]
const HIGH := 760.0               # how far from the hole it floats, whole ...
const LOW := 440.0                # ... and with one room left
const SAW := 940.0                # how fast it comes at you, spinning
const RING_V := 430.0             # how fast fire goes out from the hole
const WHIP_R := 372.0

const PHASE_WARN := 0.12
const SEQS := [
	[["hurl", "fill"], ["grab", "whip", "fill"], ["saw", "fill"], ["belch", "grab", "fill"]],
	[["saw", "grab", "fill"], ["tide", "fill"], ["belch", "saw", "fill"], ["whip", "hurl", "grab", "fill"]],
	[["grab", "saw", "fill"], ["tide", "belch", "fill"], ["whip", ["saw", 0.8], "fill"], ["hurl", "tide", "grab", "fill"]],
]
const HINTS := {
	"hurl": "It throws what falls past it. The hole bends every rock's way",
	"grab": "When its long arms draw back, get off the line, or dash",
	"whip": "Its arms open wide: get away from it",
	"saw": "It draws its head in and spins: be somewhere else, or dash through",
	"belch": "It feeds the hole, and the hole spits fire. Dash through the ring",
	"tide": "The hole is pulling: fly outwards, and round what comes in",
	"fill": "It has to fill its shell with light again: shoot the rooms",
}
## Said as you go in again.
const AGAIN := ["The gold rooms take a shot in full, whatever it is doing", "The hole pulls all the time. Fight it from outside, not from under it", "A dash goes through fire, arms and shell alike"]

var d                             # deep.gd
var g
var h                             # verge.gd
var rng := RandomNumberGenerator.new()
var goals: Goals
var t := 0.0
var stage := "tunnel"             # tunnel (falling in), fight, dying, dead
var hp := 1.0
var top := 1.0
var pools: Array = []             # what is left in each room
var targets: Array = []           # what your guns see: its rooms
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

var q := Vector2(-560, -380)      # the middle of its shell
var qv := Vector2.ZERO
var to := Vector2(-560, -380)
var pace := 300.0                 # the most it does towards that
var z := 0.0
var a := 0.8                      # which way it looks
var turn := 1.6                   # how fast it can turn towards you
var spin := 0.0                   # ... and how fast it spins
var orbit := -2.5                 # where round the hole it floats
var tuck := 0.0                   # its head: 0 out .. 1 in its shell
var tuck_to := 0.0
var flare := 0.0                  # its arms: 0 ahead .. 1 spread
var flare_to := 0.0
var tip := 0.0                    # how far it tips its shell over towards you
var tip_to := 0.0
var glow := 0.35                  # its rooms: 0 shut .. 1 open
var drag := Vector2.ZERO
var arms: Array = []              # {t, of, out, hold, tip, at, id}: the two long ones; t < 0: at rest
var size := BIG
var stretch := 1.0                # the hole draws it out
var close := 0.0                  # the way in, 0..1
var pull := 0.0                   # how much harder than usual the hole pulls
var held := 0.0                   # s it still has hold of you
var lane: Array = []              # a strip about to be hit: [from, to, 0..1]
var marks: Array = []             # {p, r, t, of}: a round about to be hit
var chips: Array = []             # {p: Vector3, v: Vector3, k, s, t, a}: bits of shell
var flares: Array = []            # {p, r, k, t, of, col}
var motes: Array = []             # rooms that spill: {c, t}
var spawn := 1.0

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 90210
	arms = [{"t": -1.0, "tip": Vector2.ZERO, "bow": 0.0, "back": 0.0}, {"t": -1.0, "tip": Vector2.ZERO, "bow": 0.0, "back": 0.0}]
	size_up(d.tier)
	h.far = 0.2
	_fall_in(0.0)

func size_up(tier: int):
	var dps: float = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 38.0 * sqrt(dps * normal)
	hp = top
	goals = Goals.new(self, SETS, "fill")
	pools = []
	for i in range(ROOMS):
		pools.append(top / ROOMS)

# ----------------------------------------------- what the engine asks of it

func spots() -> int:
	return ROOMS

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_name(_i: int) -> String:
	return "LIT ROOM"

func spot_left(i: int) -> float:
	return clampf(float(pools[i]) / maxf(1.0, top / ROOMS), 0.0, 1.0)

func spot_hit(i: int, amt: float):
	wound(i, amt)

func dots() -> Array:
	return range(ROOMS).map(func(i): return spot_left(i))

func on_way() -> bool:
	return stage == "tunnel"

func tender(k: int) -> bool:
	return k >= 0 and k < ROOMS and (open_t > 0.0 or goals.down or goals.now().has(k))

## What goes in there doesn't come out.
func blocks(at: Vector2) -> bool:
	return stage != "tunnel" and at.length() < h.HOLE

## On the far side of the hole from it, well out.
func back_at() -> Vector2:
	return Vector2.from_angle(q.angle() + 2.2) * 800.0

func door() -> Vector2:
	return Vector2.INF

func gone_out(m: Vector2) -> bool:
	return stage == "tunnel" and m.y > 960.0

func bright() -> float:
	return 1.0

func eye() -> Vector2:
	return q if stage == "fight" and me().distance_to(q) < 1200.0 else Vector2.INF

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

# ---------------------------------------------------------------- where it is

## Its axes: it looks along `a`, its shell tipped over towards you by `tip`.
func way() -> Basis:
	var up := Vector3(0.10 * sin(t * 0.7) - 0.10 * drag.y * sin(a), 0.10 + 0.50 * tip + 0.05 * sin(t * 0.9 + 1.0), 1.0).normalized()
	var f := Vector3(cos(a), sin(a), 0.0)
	f = (f - up * up.dot(f)).normalized()
	var b := Limbs.aim(f, up)
	if stretch > 1.0:                                 # drawn out towards the hole
		var n := v3(q).normalized() if q.length() > 1.0 else Vector3(1, 0, 0)
		var k := stretch - 1.0
		var s := Basis(Vector3(1, 0, 0) + n * n.x * k, Vector3(0, 1, 0) + n * n.y * k, Vector3(0, 0, 1) + n * n.z * k)
		b = s * b
	return b

## A place on its shell, given in the shell's own voxels (looking along x).
func on_it(x: Vector2) -> Vector2:
	return q + x.rotated(a) * Body.VOX * size

func room_at(c: int) -> Vector2:
	var k: Vector3 = Body.PANES[c]
	return on_it(Vector2(k.x, k.y))

func mouth() -> Vector2:
	return on_it(Vector2(30.0, Body.MOUTH))

## How far outside its shell a place is; under 0 inside.
func outside(at: Vector2) -> float:
	var o := (at - q).rotated(-a) / (Body.VOX * size)
	return (o.length() - Body.reach(o.angle())) * Body.VOX * size

# ---------------------------------------------------------------- each step

func step(dt: float):
	t += dt
	mt += dt
	flash = maxf(0.0, flash - dt * 5.0)
	edge = maxf(0.0, edge - dt)
	open_t = maxf(0.0, open_t - dt)
	held = maxf(0.0, held - dt)
	for k in hot.keys():
		hot[k] = float(hot[k]) - dt * 6.0
		if float(hot[k]) <= 0.0:
			hot.erase(k)
	tension = move_toward(tension, 1.0 if stage == "fight" else 0.45, dt * 0.6)
	pull = 0.0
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
	_arms(dt)
	_stones(dt)
	_waves(dt)
	_marks(dt)
	_loose(dt)
	h.surge = move_toward(h.surge, clampf(pull, 0.0, 1.0), dt * 1.4)
	h.go(dt)
	if stage == "fight":
		_tug(dt)
		_touch()
	_targets()

## Its shell on its way to `to`; its head, arms and light on theirs.
func _drift(dt: float):
	if stage in ["fight", "dying"]:
		var want := ((to - q) * 2.4).limit_length(pace)
		if move != "saw" or ms != 1:
			qv = qv.lerp(want, minf(1.0, dt * 2.6))
		q += qv * dt
	z = 10.0 * sin(t * 0.8)
	var was := a
	if absf(spin) > 0.01:
		a = wrapf(a + spin * dt, -PI, PI)
	elif stage == "fight":
		a = rotate_toward(a, (me() - q).angle(), turn * dt * clampf(absf(angle_difference(a, (me() - q).angle())) * 2.0, 0.1, 1.0))
	tuck = lerpf(tuck, tuck_to, minf(1.0, dt * 5.0))
	flare = lerpf(flare, flare_to, minf(1.0, dt * 6.0))
	tip = lerpf(tip, tip_to, minf(1.0, dt * 3.5))
	glow = lerpf(glow, 1.0 if open_t > 0.0 else 0.2, minf(1.0, dt * 6.0))
	var lag := (qv / 420.0).rotated(-a) + Vector2(0, angle_difference(was, a) / maxf(dt, 0.001) * 0.35)
	drag = drag.lerp(lag.limit_length(1.3), minf(1.0, dt * 4.0))

## Where it floats with nothing on its mind: round the hole, lower the fewer
## rooms it has left, on your side of it.
func float_r() -> float:
	return lerpf(LOW, HIGH, clampf((left() - 1) / float(ROOMS - 1), 0.0, 1.0))

func _float():
	var m := me()
	var off := angle_difference(m.angle(), orbit)
	# never right on top of you
	var want := m.angle() + (signf(off + 0.001) * 0.95)
	orbit = rotate_toward(orbit, want, 0.30 / 60.0)
	to = Vector2.from_angle(orbit) * float_r()
	pace = 270.0

# ------------------------------------------------------- what the hole does

## It pulls at you, more the nearer you are, and takes you round with it a little.
func _tug(_dt: float):
	var m := me()
	var r := maxf(m.length(), 60.0)
	var inward := -m / r
	var k := clampf(62.0 * pow(520.0 / r, 1.4), 16.0, 260.0) * (1.0 + 0.25 * p) + 215.0 * pull * clampf(1.25 - r / 2600.0, 0.6, 1.0)
	d.drag = inward * k + inward.orthogonal() * 16.0 * pow(520.0 / r, 1.2)
	if held > 0.0:
		d.drag += inward * 260.0
	if r < h.HOT:
		d.landed.erase("hole")
		if d.blow(0.26, Vector2.ZERO, "hole", -inward * 860.0, "TOO CLOSE") or d.gone():
			held = 0.0
			g.S.player -= inward * (h.HOT - r + 4.0)
			if (g.S.velocity as Vector2).dot(-inward) < 420.0:
				g.S.velocity = -inward * 620.0
			h.gulp(0.5)

## A ring of fire goes out from it. (id: a blow of its own.)
func fire(id: String):
	h.waves.append({"r": h.HOLE + 40.0, "wide": 30.0, "k": 1.0, "id": id})
	h.gulp(1.0)
	d.quake(9.0)
	d.roar(0.8)
	g.audio.play("ray_strike", h.at, 0.0, 0.5)

func _waves(dt: float):
	var m := me()
	for w in h.waves:
		var was := float(w.r)
		w.r = was + RING_V * dt
		w.k = clampf((h.OUT + 460.0 - float(w.r)) / 300.0, 0.0, 1.0)
		if not w.has("met") and m.length() < float(w.r) + 20.0 and m.length() > was - 24.0 and stage == "fight":
			if d.blow(0.22, m * 0.5, str(w.id), m.normalized() * 260.0) or d.gone():
				w["met"] = true

## Rocks in flight: the hole bends their way too, and swallows what it catches.
func stone(at: Vector2, v: Vector2, r: float, share: float, id: String):
	h.stones.append({"p": at, "v": v, "r": r, "k": 0 if r > 52.0 else 1 if r > 34.0 else 2, "turn": rng.randf() * TAU, "spin": rng.randf_range(-2.4, 2.4), "share": share, "id": id, "t": 0.0})

func _stones(dt: float):
	var m := me()
	var L: Array = h.stones
	for i in range(L.size() - 1, -1, -1):
		var s: Dictionary = L[i]
		s.t = float(s.t) + dt
		var at: Vector2 = s.p
		var mid: Vector2 = h.mid
		if stage != "tunnel":
			var r := maxf(at.length(), 120.0)
			s.v = (s.v as Vector2) - at / r * 150.0 * pow(420.0 / r, 1.5) * dt
		s.p = at + (s.v as Vector2) * dt
		s.turn = float(s.turn) + float(s.spin) * dt
		var o := m - (s.p as Vector2)
		if o.length() < float(s.r) * 0.92 + 20.0 and str(s.id) != "food":
			d.landed.erase(str(s.id))
			if d.blow(float(s.share), s.p, str(s.id), o.normalized() * 300.0) or d.gone():
				d.burst(s.p, float(s.r))
				L.remove_at(i)
				continue
		if stage != "tunnel" and (s.p as Vector2).distance_to(mid) < h.HOLE:
			h.gulp(0.7 if str(s.id) != "food" else 1.0)
			L.remove_at(i)
			if str(s.id) == "food" and stage == "fight":
				fire("ring%d" % trace.size() + str(int(told.get("fed", 0))))
				told["fed"] = int(told.get("fed", 0)) + 1
		elif (s.p as Vector2).length() > 1900.0 or float(s.t) > 14.0:
			L.remove_at(i)

func _marks(dt: float):
	for i in range(marks.size() - 1, -1, -1):
		marks[i].t = float(marks[i].t) + dt
		if float(marks[i].t) >= float(marks[i].of):
			marks.remove_at(i)

func mark_k(m: Dictionary) -> float:
	return clampf(float(m.t) / float(m.of), 0.0, 1.0)

func chip(at: Vector3, v: Vector3, s: float):
	if chips.size() < 24:
		chips.append({"p": at, "v": v, "s": s, "k": rng.randi() % 3, "t": 0.0, "a": rng.randf() * TAU})

func light(at: Vector3, r: float, k: float, of := 0.6, col := BLUE):
	flares.append({"p": at, "r": r, "k": k, "t": of, "of": of, "col": col})

func _loose(dt: float):
	for i in range(chips.size() - 1, -1, -1):
		var c: Dictionary = chips[i]
		c.t = float(c.t) + dt
		var at: Vector3 = c.p
		c.v = (c.v as Vector3) - Vector3(at.x, at.y, 0).normalized() * 320.0 * dt
		c.p = at + (c.v as Vector3) * dt
		if float(c.t) > 3.2 or v2(c.p).length() < h.HOLE:
			chips.remove_at(i)
	for i in range(flares.size() - 1, -1, -1):
		flares[i].t = float(flares[i].t) - dt
		if float(flares[i].t) <= 0.0:
			flares.remove_at(i)
	for i in range(motes.size() - 1, -1, -1):            # light running out of a broken room
		var k: Dictionary = motes[i]
		k.t = float(k.t) - dt
		if rng.randf() < dt * 26.0:
			var at := room_at(int(k.c))
			g.fx_spark(at + h.at + Vector2.from_angle(rng.randf() * TAU) * 18.0, BLUE, 5.0)
		if float(k.t) <= 0.0:
			motes.remove_at(i)

# ------------------------------------------------------------- the way in

func _fall_in(k: float):
	h.far = lerpf(0.20, 1.0, k * k * (3.0 - 2.0 * k))
	h.mid = Vector2(0, lerpf(-560.0, 0.0, smoothstep(0.15, 1.0, k)))
	size = BIG * h.far
	q = h.mid + Vector2.from_angle(0.5 - 0.85 * k) * HIGH * h.far
	to = q
	a = 2.5 + 0.25 * sin(t * 0.5)

## Down towards the hole, with all that falls in beside you.
func _chase(dt: float):
	close = minf(1.0, close + dt / 19.0)
	_fall_in(close)
	d.drag = Vector2(0, -34.0 * close)
	h.surge = 0.4
	spawn -= dt
	if spawn <= 0.0 and close > 0.08 and close < 0.86:
		spawn = lerpf(0.75, 0.46, close) * (1.0 if d.tier < 3 else 0.85)
		var x := me().x + rng.randf_range(-430.0, 430.0) if rng.randf() < 0.7 else me().x
		stone(Vector2(x, -940.0), Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(430.0, 610.0)), rng.randf_range(26.0, 66.0), 0.15, "fall")
	if close > 0.55 and once("see"):
		d.hint("Something is floating beside it, with its lights on")
	if close >= 1.0 and h.stones.all(func(s): return (s.p as Vector2).y > me().y + 80.0):
		size_up(d.tier)
		begin()

## It has seen you.
func begin():
	stage = "fight"
	close = 1.0
	_fall_in(1.0)
	h.mid = Vector2.ZERO
	size = BIG
	orbit = q.angle()
	move = "arrive"
	ms = 0
	mt = 0.0
	told = {}
	h.stones = []
	d.drag = Vector2.ZERO
	d.title(NAME)
	d.hint("Its light holds it up. Break the rooms of its shell", "rooms")
	d.roar(1.2)
	if not g.smoke:
		g.zoom_target = 0.74

# ------------------------------------------------------------------ the fight

func phase() -> int:
	return 0 if left() > 6 else 1 if left() > 3 else 2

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
		h.gulp(1.0)
		seq = []
		si = 0
		start("sink")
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
	start(m[0] if m is Array else m, float(m[1]) if m is Array else 1.1 - PHASE_WARN * p)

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
	spin = 0.0
	turn = 1.6
	tuck_to = 0.0
	flare_to = 0.0
	tip_to = 0.0
	for x in arms:
		x.back = 0.0
	orbit = q.angle()
	d.landed = {}

## Back to the beginning of an order: you were put down.
func again():
	seq = []
	si = 0
	last = -1
	# (new lists: this can come from inside a walk over one of them)
	h.stones = []
	h.waves = []
	held = 0.0
	arms = [{"t": -1.0, "tip": Vector2.ZERO, "bow": 0.0, "back": 0.0}, {"t": -1.0, "tip": Vector2.ZERO, "bow": 0.0, "back": 0.0}]
	done(2.0)
	qv = Vector2.ZERO

func _m_arrive(_dt: float):
	_float()
	flare_to = 0.9 if mt > 0.6 and mt < 2.0 else 0.0
	if mt > 2.6:
		done(0.3)

## A stage lost: it drops, and catches itself.
func _m_sink(_dt: float):
	_float()
	pace = 420.0
	tip_to = 0.7 if mt < 1.0 else 0.0
	flare_to = 1.0 if mt < 1.6 else 0.0
	if mt > 2.0:
		done(0.2)

## Its rooms have to fill with light again: it lies over, and they are open. Yours.
func _m_fill(_dt: float):
	_float()
	pace = 120.0
	turn = 0.35
	if ms == 0:
		tip_to = 1.0
		tuck_to = 0.45
		if mt > 0.8:
			open_t = goals.open(4.4 if p == 0 else 4.0)
			d.growl()
			to_ms(1)
	elif ms == 1:
		if goals.down:                              # nothing holds it up
			qv += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 14.0
			flare_to = 0.5
		if open_t <= 0.0:
			tip_to = 0.0
			tuck_to = 0.0
			to_ms(2)
	elif mt > 0.4:
		done(0.4)

## What falls past it, thrown at you.
func _m_hurl(_dt: float):
	_float()
	var n := 3 + p
	if ms == 0:
		flare_to = 0.55
		if mt > tell * 0.45:
			told["n"] = 0
			to_ms(1)
	elif ms == 1:
		var beat := 0.95 if p == 0 else 0.8
		var k := int(told.n)
		var x: Dictionary = arms[k % 2]
		if k < n:
			x.back = smoothstep(0.0, beat * 0.7, mt)
			if mt > beat:
				# the other way round the hole now and then: it bends to you all the same
				var from: Vector2 = v2(_long(k % 2)[-1])
				var m := me()
				var v := 640.0 + 40.0 * p
				var aim := m + (g.S.velocity as Vector2) * (from.distance_to(m) / v) * (0.85 if k % 2 == 0 else 0.35)
				var at := (aim - from).normalized()
				at = (at + from.normalized() * 0.10).normalized()        # (it knows how the hole pulls)
				stone(from, at * v, 44.0 if k % 2 == 0 else 58.0, 0.17, "rock%d" % k)
				_lash(k % 2, from + at * 230.0, 0.12, 0.10, "")
				g.audio.play("warp", h.at + from, -8.0, 0.8)
				told["n"] = k + 1
				to_ms(1)
		elif mt > 1.5:
			done(0.3)

## One of its long ones goes out to a place, and back. id "": it doesn't hurt.
func _lash(i: int, at: Vector2, out: float, hold: float, id: String):
	var x: Dictionary = arms[i]
	x.merge({"t": 0.0, "out": out, "hold": hold, "at": at, "id": id, "met": false, "bow": rng.randf_range(-40.0, 40.0)}, true)

## The line of one of them now, in the fight's own units.
func _long(i: int) -> Array:
	var x: Dictionary = arms[i]
	return Body.long_line(_pose(), 1.0 if i == 0 else -1.0, t, v3(x.tip, z) if float(x.t) >= 0.0 else null, float(x.bow), float(x.back))

func _arms(dt: float):
	var m := me()
	for i in range(2):
		var x: Dictionary = arms[i]
		if float(x.t) < 0.0:
			continue
		if float(x.t) == 0.0:
			x["from"] = v2(Body.long_line(_pose(), 1.0 if i == 0 else -1.0, t, null, 0.0, float(x.back))[-1])
		x.t = float(x.t) + dt
		var u := float(x.t) / float(x.out)
		x.back = maxf(0.0, float(x.back) - dt / float(x.out))
		var home := v2(Body.long_line(_pose(), 1.0 if i == 0 else -1.0, t)[-1])
		if u <= 1.0:
			x.tip = (x.from as Vector2).lerp(x.at, 1.0 - pow(1.0 - u, 2.4))
		elif float(x.t) < float(x.out) + float(x.hold):
			x.tip = x.at
		else:
			var k := (float(x.t) - float(x.out) - float(x.hold)) / 0.55
			x.tip = (x.at as Vector2).lerp(home, smoothstep(0.0, 1.0, k))
			if k >= 1.0:
				x.t = -1.0
				if str(x.id) != "":
					d.passed(str(x.id))
				continue
		if str(x.id) != "" and not bool(x.met) and float(x.t) < float(x.out) + 0.18 and stage == "fight":
			var L := _long(i)
			for k in range(1, L.size()):
				if Geometry2D.get_closest_point_to_segment(m, v2(L[k - 1]), v2(L[k])).distance_to(m) < 30.0:
					var toward := (mouth() - m).normalized()
					if d.blow(0.20, v2(L[k - 1]), str(x.id), toward * 320.0):
						if p == 2 and stage == "fight":
							held = 2.4
							d.hint("It has hold of you: dash to tear loose")
					x.met = d.landed.has(str(x.id)) or d.gone()
					break

## A long arm draws back over its shell, and strikes.
func _m_grab(_dt: float):
	_float()
	pace = 150.0
	turn = 2.4 if ms == 0 else 0.7
	if ms == 0:
		told["n"] = int(told.get("n", 0))
		var x: Dictionary = arms[int(told.n) % 2]
		var warn := tell * (0.95 if int(told.n) == 0 else 0.72)
		x.back = smoothstep(0.0, warn * 0.8, mt)
		flare_to = 0.35
		if once("growl%d" % int(told.n)):
			d.growl()
		if mt > warn:
			var m := me()
			var o := m + (g.S.velocity as Vector2) * 0.15 - mouth()
			var far := clampf(o.length() + 130.0, 260.0, 860.0)
			_lash(int(told.n) % 2, mouth() + o.normalized() * far, 0.20, 0.34, "arm%d" % int(told.n))
			g.audio.play("warp", h.at + mouth(), 0.0, 0.9)
			to_ms(1)
	elif ms == 1:
		if mt > 0.5:
			told["n"] = int(told.n) + 1
			to_ms(0 if int(told.n) < 2 + p else 2)
	elif mt > 0.7:
		done(0.35)

## Every arm it has, right round itself.
func _m_whip(_dt: float):
	pace = 190.0
	if ms == 0:
		to = q + (me() - q).limit_length(170.0) if me().distance_to(q) > 250.0 else q
		if to.length() < 400.0:
			to = to.normalized() * 400.0
		flare_to = 1.0
		spin = -0.9 * smoothstep(0.0, tell, mt)
		if once("mark"):
			marks.append({"p": q, "r": WHIP_R, "t": 0.0, "of": tell * 1.15 + 0.36})
			d.growl()
		if not marks.is_empty():
			marks[0].p = q
		if mt > tell * 1.15:
			to_ms(1)
			g.audio.play("warp", h.at + q, 2.0, 0.6)
	elif ms == 1:
		to = q
		spin = 13.5
		if mt > 0.08 and mt < 0.42 and me().distance_to(q) < WHIP_R:
			var o := (me() - q).normalized()
			d.blow(0.25, q, "whip", o * 520.0)
			if move != "whip":
				return                  # that put you down
		if mt > 0.46:
			spin = 0.0
			d.quake(5.0)
			d.passed("whip")
			for i in range(10):
				g.strikes.dust(h.at + q + Vector2.from_angle(i * 0.628) * WHIP_R * 0.86, 46.0)
			to_ms(2)
	else:
		flare_to = 0.2
		if mt > 0.7:
			done(0.3)

## Head in, and spinning: its whole shell comes at you, its way bent by the hole.
func _m_saw(dt: float):
	if ms == 0:
		to = q
		tuck_to = 1.0
		var warn := tell * (1.15 if not told.has("n") else 0.62)
		spin = 17.0 * pow(clampf(mt / warn, 0.0, 1.0), 2.0) if not told.has("n") else 17.0
		d.rumble(0.7 * mt / warn)
		if once("growl"):
			d.growl()
		if mt > warn:
			var m := me()
			var o := m + (g.S.velocity as Vector2) * 0.25 - q
			qv = o.normalized() * SAW
			told["o"] = q
			told["n"] = int(told.get("n", 0)) + 1
			lane = [q, q + o.normalized() * 1150.0, 1.0]
			d.landed = {}
			g.audio.play("warp", h.at + q, 3.0, 0.5)
			to_ms(1)
	elif ms == 1:
		spin = 21.0
		var r := maxf(q.length(), 1.0)
		var inward := -q / r
		qv += inward * 420.0 * pow(420.0 / maxf(r, 260.0), 1.5) * dt
		if r < 330.0 and qv.dot(inward) > 0.0:             # it knows better than to go in: round it goes
			qv -= inward * qv.dot(inward) * minf(1.0, dt * 14.0)
			q -= inward * (330.0 - r) * minf(1.0, dt * 5.0)
		qv = qv.normalized() * SAW
		if outside(me()) < 24.0:
			var o := (me() - q).normalized()
			d.blow(0.27, q, "saw%d" % int(told.n), (o + qv.normalized() * 0.6).normalized() * 560.0)
			if move != "saw":
				return                  # that put you down
		if fposmod(t, 0.09) < dt:
			g.strikes.dust(h.at + q - qv.normalized() * 130.0, 52.0)
		if mt > 0.45 and (q.length() > 900.0 and qv.dot(q) > 0.0) or mt > 1.35:
			d.passed("saw%d" % int(told.n))
			lane = []
			to_ms(0 if int(told.n) < 1 + p else 2)
			qv *= 0.4
	else:
		to = q.limit_length(860.0)
		spin = lerpf(spin, 0.0, minf(1.0, dt * 3.0))
		if mt > 0.9:
			spin = 0.0
			tuck_to = 0.0
		if mt > 1.3:
			done(0.2)

## It feeds the hole a rock, and the hole spits.
func _m_belch(_dt: float):
	_float()
	var n := 1 + p
	if ms == 0:
		var k := int(told.get("n", 0))
		var x: Dictionary = arms[k % 2]
		var warn := tell * (1.0 if k == 0 else 0.7)
		x.back = smoothstep(0.0, warn * 0.8, mt)
		if mt > warn:
			var from: Vector2 = v2(_long(k % 2)[-1])
			stone(from, -from.normalized() * 760.0, 50.0, 0.0, "food")
			_lash(k % 2, from.lerp(Vector2.ZERO, 0.45), 0.14, 0.12, "")
			g.audio.play("warp", h.at + from, -4.0, 0.7)
			told["n"] = k + 1
			to_ms(0 if k + 1 < n else 1)
	elif h.stones.all(func(s): return str(s.id) != "food") and h.waves.all(func(w): return float(w.r) > me().length() + 60.0) or mt > 6.0:
		done(0.3)

## It holds on, and the hole pulls: at you, and at every rock behind you.
func _m_tide(dt: float):
	to = q
	pace = 60.0
	if ms == 0:
		flare_to = 1.0
		pull = 0.35 * smoothstep(0.0, tell, mt)
		if once("say"):
			d.roar(0.9)
		if mt > tell * 1.1:
			to_ms(1)
	elif ms == 1:
		pull = 1.0
		d.rumble(0.8)
		spawn -= dt
		if spawn <= 0.0 and mt < 4.2:
			spawn = 0.42 - 0.05 * p
			var m := me()
			var off := rng.randf_range(-0.42, 0.42) if rng.randf() < 0.65 else 0.0
			var at := Vector2.from_angle(m.angle() + off) * 1500.0
			stone(at, -at.normalized() * rng.randf_range(420.0, 560.0), rng.randf_range(28.0, 58.0), 0.17, "tide")
		if mt > 5.0:
			to_ms(2)
	else:
		flare_to = 0.0
		pull = 0.3
		if mt > 0.7:
			done(0.2)

# ------------------------------------------------------- it against you, you against it

## Its shell is as solid as rock.
func _touch():
	var m := me()
	if held > 0.0 and d.gone():                      # a dash tears you loose
		held = 0.0
		for x in arms:
			if float(x.t) >= 0.0:
				x.t = maxf(float(x.t), float(x.out) + float(x.hold))
	var k := outside(m)
	if k >= REACH or move == "saw" and ms == 1 or d.gone():
		return
	var n := (m - q).normalized()
	if not d.landed.has("rub"):
		d.landed["rub"] = true
		d.hurt(0.02, q + h.at)
	d.shove(n * minf(REACH - k, 26.0), n)

## Which part of it a round at `at` meets: -2 none, a room's number, or ROOMS for bare shell.
func struck(at: Vector2) -> int:
	if stage in ["tunnel", "dead"]:
		return -2
	if outside(at) > 0.0 and at.distance_to(mouth()) > 52.0 * (1.0 - tuck):
		return -2
	var best := INF
	var on := ROOMS
	var gold: Array = goals.now()
	for c in range(ROOMS):
		if float(pools[c]) <= 0.0:
			continue
		var x := room_at(c).distance_to(at) - (45.0 if gold.has(c) else 0.0)
		if x < best:
			best = x
			on = c
	return on if best < 118.0 else ROOMS

func shot(i: int, amt: float):
	if stage != "fight":
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	if goals.down:                                   # it lies there: anywhere will do
		for c in range(ROOMS):
			if float(pools[c]) > 0.0:
				wound(c, amt)
				return
	if i < 0 or i >= ROOMS or float(pools[i]) <= 0.0:
		flash = maxf(flash, 0.12)
		return
	wound(i, amt)

func wound(c: int, amt: float):
	if stage != "fight" or c >= pools.size() or float(pools[c]) <= 0.0:
		return
	var n: int = goals.now().find(c)
	# the rooms of a later stage lie deeper, behind these
	amt *= goals.worth(c, OPEN if open_t > 0.0 else CLENCH) if n >= 0 or goals.down else HIDE
	if goals.down and p < 2 and left() <= 6 - 3 * p - 1:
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

## A room breaks: its light runs out, and it drops a little further.
func _burst(c: int):
	flash = 1.0
	var at := room_at(c)
	for k in range(16):
		g.fx_spark(at + h.at + Vector2.from_angle(k * 2.4) * (10.0 + k * 3.0), BLUE, 9.0)
	g.blasts.shock(at + h.at, 230.0, 0.7, BLUE)
	light(v3(at, 60), 520.0, 2.0, 0.9)
	motes.append({"c": c, "t": 2.4})
	for i in range(6):
		chip(v3(at, 40), Vector3(rng.randf_range(-260, 260), rng.randf_range(-260, 260), rng.randf_range(60, 240)), rng.randf_range(0.7, 1.5))
	if move != "saw":
		qv += (q - at).normalized() * 120.0 - q.normalized() * 150.0
	d.quake(7.0)
	g.audio.play("break", h.at + at, 3.0, 0.8)
	if left() > 0:
		d.say("ROOM BROKEN  %d left" % left(), at)
	goals.broke(c)

func _targets():
	var off: Vector2 = h.at + Vector2(0, 30000)
	var now: Array = goals.now()
	for c in range(targets.size()):
		var s: Dictionary = targets[c]
		var ok: bool = stage == "fight" and float(pools[c]) > 0.0 and (now.has(c) or goals.down)
		s.disabled = not ok
		s.p = room_at(c) + h.at if ok else off
		s.hp = maxf(1.0, float(pools[c]) if ok else 1.0)

# ------------------------------------------------------------------- the end

func _die():
	stage = "dying"
	ms = 0
	mt = 0.0
	told = {"r": q.length(), "a": q.angle()}
	h.stones = []
	h.waves = []
	marks = []
	lane = []
	held = 0.0
	open_t = 0.0
	goals.up()
	spin = 0.0
	d.drag = Vector2.ZERO
	d.roar(1.6)
	d.quake(14.0)

const FALL := 5.6                 # s from its last light to the hole

## Its light is out. It reaches for you, goes round once more, and is drawn in.
func _dying(dt: float):
	d.safe_t = maxf(d.safe_t, 0.5)
	d.drag = Vector2.ZERO
	var m := me()
	if m.length() < h.HOT + 60.0:
		g.S.velocity = m.normalized() * 300.0
	if ms == 0:
		var u := clampf((mt - 0.9) / (FALL - 0.9), 0.0, 1.0)
		var r := lerpf(float(told.r), 40.0, pow(u, 2.2))
		told["a"] = float(told.a) - dt * 0.42 * pow(520.0 / maxf(r, 90.0), 1.5) * minf(1.0, mt)
		var was := q
		q = Vector2.from_angle(float(told.a)) * r
		qv = (q - was) / maxf(dt, 0.001)
		to = q
		tuck_to = 0.0
		flare_to = 0.8 if mt < 3.0 else 0.0
		a = rotate_toward(a, (-q).angle() + PI, dt * (1.0 + 2.0 * u))       # its arms trail away from the hole
		stretch = 1.0 + 1.5 * smoothstep(0.55, 1.0, u)
		size = BIG * (1.0 - 0.80 * smoothstep(0.62, 1.0, u))
		h.surge = maxf(h.surge, u)
		pull = u
		if mt > 0.7 and once("reach") or mt > 2.0 and once("reach2"):
			_lash(0 if told.has("reach2") else 1, mouth() + (m - mouth()).limit_length(520.0), 0.7, 0.9, "")
		if fposmod(t, 0.16) < dt and u < 0.9:
			d.rumble(1.0)
			chip(v3(q + Vector2(rng.randf_range(-90, 90), rng.randf_range(-90, 90)) * size, 40), Vector3(rng.randf_range(-120, 120), rng.randf_range(-120, 120), 90), rng.randf_range(0.6, 1.3))
		if u >= 1.0:
			g.flash(Color(1.0, 0.82, 0.6), 0.7)
			h.gulp(1.6)
			h.waves.append({"r": h.HOLE + 30.0, "wide": 44.0, "k": 1.0, "id": "end", "met": true})
			g.blasts.shock(h.at, 900.0, 1.4, FIRE)
			d.quake(16.0)
			d.roar(1.8)
			to_ms(1)
	elif mt > 1.2:
		stage = "dead"
		d.won()

# --------------------------------------------------------------------- drawing

func _pose() -> Dictionary:
	return {"p": v3(q, z), "way": way(), "scale": size, "tuck": tuck, "flare": flare, "drag": drag, "live": 1.0 if tuck < 0.5 else 0.3}

func gone() -> bool:
	return stage == "dead" or stage == "dying" and ms > 0

func draw(v, under: bool):
	if under:
		h.draw_belt(v)
		return
	if gone():
		return
	var o := _pose()
	var c := v3(h.at)
	o.p = (o.p as Vector3) + c
	var lines: Array = []
	for i in range(Body.ARMS):
		lines.append(Body.arm_line(o, i, t))
	o.arms = lines
	o.longs = [0, 1].map(func(i): return _long(i).map(func(b): return (b as Vector3) + c))
	var lit: Array = []
	var gild := {}
	var gold: Dictionary = goals.gild()
	for i in range(ROOMS):
		lit.append(-1.0 if float(pools[i]) <= 0.0 or stage == "dying" else (0.2 if goals.now().has(i) and open_t <= 0.0 else glow) if stage == "fight" else 1.0)
		gild[i] = float(gold.get(int(CLUSTERS[i]), 0.0))
	o.merge({"lit": lit, "gild": gild, "heart": 1.0 if stage != "dying" else 1.0 - mt if sin(mt * 40.0) > 0.0 else 0.0, "flash": flash * 0.5, "hot": hot})
	Body.draw(v, o)

func draw_rest(v):
	var c := v3(h.at)
	for s in h.stones:
		h.lump(v, int(s.k), v3(s.p, 0.0) + c, float(s.r), float(s.turn))
	for k in chips:
		var b := Limbs.aim(Vector3(cos(float(k.a) + float(k.t) * 3.0), sin(float(k.a) + float(k.t) * 3.0), sin(float(k.t) * 4.0)))
		v.put_limb(Body.N + "chip_%d" % int(k.k), (k.p as Vector3) + c, b, Vector3(0, 0, 6), 1.3 * float(k.s) * minf(1.0, (3.2 - float(k.t)) * 2.0))

func lamps(v):
	for f in flares:
		var u := float(f.t) / float(f.of)
		h.lamp(f.p, float(f.r), f.col, float(f.k) * u)
		if v != null:
			v.add_light(v2(f.p) + h.at, 60.0, float(f.r) * 0.8, f.col, 0.7 * float(f.k) * u)
	if v == null:
		return
	# the hole's own fire, on whatever is near it
	var hole: Vector2 = h.mid + h.at
	for i in range(3):
		v.add_light(hole + Vector2.from_angle(i * TAU / 3.0 - t * 0.8) * 300.0 * h.far, 40.0, 620.0 * h.far, FIRE, 0.75 + 0.5 * h.flare)
	for w in h.waves:
		var m := me()
		h.lamp(v3(m.normalized() * float(w.r), 10), 300.0, FIRE, float(w.k))
		if absf(m.length() - float(w.r)) < 320.0:
			v.add_light(m.normalized() * float(w.r) + h.at, 20.0, 260.0, FIRE, 0.8 * float(w.k))
	if gone() or stage == "dying":
		return
	var n := left() / float(ROOMS)
	var k := (0.45 + 0.75 * glow) * (0.35 + 0.65 * n) * (1.0 + 0.10 * sin(t * 2.3))
	h.lamp(v3(q, 80), 520.0 * size, BLUE, k)
	v.add_light(q + h.at, 120.0 * size, 300.0 * size, BLUE, 0.5 * k)
	v.add_light(v2(_long(0)[-1]) + h.at, 30.0, 90.0, BLUE, 0.4)

func draw_flat(_ci: CanvasItem):
	pass

# ---------------------------------------------------------- the test player

func bot() -> Array:
	var m := me()
	if stage in ["dying", "dead"]:
		return [m.normalized() * 0.4 if m.length() < 500.0 else Vector2.ZERO, false, false, Vector2.INF]
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
	var go := Vector2.ZERO
	var dash := false
	var want := Vector2(0, 430)
	if stage == "fight":
		# out beyond it, a gun's length off its lit side
		var o := (q.normalized() + (m - q).normalized() * 0.9).normalized()
		want = (q + o * 385.0).limit_length(980.0)
		if want.length() < 470.0:
			want = want.normalized() * 470.0
	if heed and stage == "fight":
		var off := m - q
		match move:
			"whip":
				if off.length() < WHIP_R + 60.0:
					want = q + off.normalized() * (WHIP_R + 170.0)
					if want.length() > 1000.0:
						want = q + (off.normalized() + off.orthogonal().normalized()).normalized() * (WHIP_R + 170.0)
					dash = ms == 1 and off.length() < WHIP_R + 20.0
			"saw":
				if ms == 1:
					var side := qv.normalized().orthogonal()
					want = m + side * signf(off.dot(side) + 0.01) * 240.0
					dash = off.length() < 330.0 and off.dot(qv) > 0.0 and absf(off.dot(side)) < 235.0
				else:
					want = m.normalized() * 860.0
			"grab":
				var x: Dictionary = arms[int(told.get("n", 0)) % 2]
				if ms == 0:
					want = m + off.orthogonal().normalized() * 150.0
				dash = ms == 1 and mt < 0.12 and float(x.t) >= 0.0 and int(told.n) % 2 == 0
			"tide":
				want = m.normalized() * 900.0
		if held > 0.0:
			go += m.normalized() * 3.0
			dash = true
		for w in h.waves:
			var x := m.length() - float(w.r)
			if x > -10.0 and x < 62.0:
				go = -m.normalized() * 3.0
				dash = true
	go += ((want - m) / 70.0).limit_length(1.6)
	if m.length() < 430.0 and stage == "fight" and not dash:
		go += m.normalized() * 2.6
	if heed:
		for s in h.stones:
			if str(s.id) == "food":
				continue
			var o := m - (s.p as Vector2)
			var v: Vector2 = s.v
			var when := clampf(o.dot(v) / maxf(1.0, v.length_squared()), 0.0, 0.9)
			var miss := o - v * when
			if when > 0.0 and miss.length() < float(s.r) + 60.0:
				go += (miss.normalized() if miss.length() > 4.0 else v.orthogonal().normalized()) * 3.2
	var best := Vector2.INF
	var bd := INF
	for s in targets:
		if s.disabled:
			continue
		var at: Vector2 = (s.p as Vector2) - h.at
		if at.distance_to(m) < bd:
			bd = at.distance_to(m)
			best = at
	return [go.limit_length(1.0), best != Vector2.INF and bd < 620.0, dash, best]
