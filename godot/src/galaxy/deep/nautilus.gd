extends RefCounted
## The Black hole nautilus. It floats at the edge of a black hole on the light in
## the rooms of its shell. Break them one after another and it sinks towards the
## hole, until the hole takes it. deep/deep.gd has the ship and your tries; verge.gd
## the hole; naut_body.gd draws it; naut_heart.gd is the end of it, inside its shell. Positions count from the middle of the hole, y
## down; heights from your plane. It asks the same of the engine as moon_worm.gd.
##
## Everything it has is in its rooms: nine of them, three a stage, and those of
## the stage it is in glow gold. It is so big that you fly over its shell to them:
## the shell lies under your plane, in the gas (`sunk`), and only its arms and head
## come up round you. The hole pulls at you all the time, at rocks in flight too,
## and harder each stage; fly over its edge and it throws you out. With the last
## room dark you fly in through the broken shell, to its heart.

const Body := preload("res://src/galaxy/deep/naut_body.gd")
const Goals := preload("res://src/galaxy/deep/goals.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Heart := preload("res://src/galaxy/deep/naut_heart.gd")
const Verge := preload("res://src/galaxy/deep/verge.gd")

const NAME := "THE BLACK HOLE NAUTILUS"
const BLUE := Color(0.32, 0.86, 1.0)
const FIRE := Color(1.0, 0.56, 0.24)
const COL := BLUE
const DEATH := ["THE HOLE HAS IT", "Its heart stops, and nothing holds it up any more"]
const RISE := [[], ["IT IS SINKING", "The hole pulls harder down here. Keep your distance"], ["IT CLINGS ON", "Three lights hold it up now. Its arms won't let go of you"]]
const WAY_IN := "Let the hole pull you in, and keep clear of what falls with you"
const BLOWS := {}

const ROOMS := Body.ROOMS
const CLUSTERS := [0, 2, 4, 6, 8, 10, 12, 14, 16]     # (goals.gd counts in pairs)
const SETS := [[0, 1, 2], [3, 4, 5], [6, 7, 8]]
const BIG := 3.4                  # how much bigger than its model
const S := BIG / 1.25             # (what was drawn for a small one, at this size)
const REACH := 40.0
const EDGE_T := 2.0
const EDGE_K := 1.35
const HIDE := 0.05                # of a shot that lands on bare shell
const CLENCH := 0.30              # on a room while it is shut
const OPEN := 1.6                 # and while it is open
const HEART := 0.14               # of all its health is in its heart
const PHASES := [1.0, 0.713, 0.427]
const HIGH := 1330.0              # how far from the hole it floats, whole ...
const LOW := 1020.0               # ... and with one room left
const NEAR := 610.0               # how far from you it likes to be
const RING_V := 600.0             # how fast fire goes out from the hole
const HAND_V := 0.80              # how fast a hand of fire goes round it, radians a second
const ROOM_R := 135.0             # how near the middle of a room a round has to come

const PHASE_WARN := 0.12
const SEQS := [
	[["rise", "grab", "fill"], ["world", "fill"], ["sweep", "grab", "fill"], ["river", "fill"]],
	[["rise", "sweep", "fill"], ["tide", "fill"], ["belch", "grab", "fill"], ["river", ["world", 0.8], "fill"]],
	[["rise", "grab", "sweep", "fill"], ["tide", "belch", "fill"], ["river", "grab", "fill"], ["world", "tide", "fill"]],
]
const HINTS := {
	"rise": "It is down in the gas, under you. Where its lights stop, it comes up",
	"grab": "When its long arms draw back, get off the line, or dash",
	"sweep": "It winds up, and all its arms come round: dash through, or be over its shell",
	"river": "It drags the fire round with it. Dash through as it comes",
	"world": "It has hold of a world. Find the gap between the pieces",
	"belch": "It feeds the hole, and the hole spits fire. Dash through the ring",
	"tide": "The hole is pulling: fly outwards, and round what comes in",
	"fill": "It has to fill its shell with light again: fly over it and shoot the rooms",
}
## Said as you go in again.
const AGAIN := ["The gold rooms take a shot in full, whatever it is doing", "The hole pulls all the time. Fight it from outside, not from under it", "A dash goes through fire and arms alike"]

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
var core := 1.0                   # ... and in its heart
var targets: Array = []           # what your guns see: its rooms, and its heart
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

var sunk := 0.0                   # how deep in the gas it lies: 0 on it .. 1 under it
var sunk_to := 0.0
var swell := 0.0                  # its lights under the gas, about to come up
var grip := {}                    # the world it has hold of: {p, z, crack, k}
var inner: Heart                  # what is inside its shell, once you are

var q := Vector2(-560, -380)      # the middle of its shell
var qv := Vector2.ZERO
var to := Vector2(-560, -380)
var pace := 640.0                 # the most it does towards that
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
var arms: Array = []              # {t, out, hold, at, bow, back, id, met, load}: the two long ones; t < 0: at rest
var limp: Array = []              # its other arms as they are: {p, v}, a point a knot
var claw := 0.0                   # their points hooked in
var claw_to := 0.0
var gather := 0.0                 # all drawn together ahead of it
var gather_to := 0.0
var jet := 0.0                    # s until it next draws breath and jets
var stroke := -1.0                # s into a stroke, under 0: gliding
var rock_ := Vector2.ZERO         # its shell rocks: how far it is tipped (x, y) ...
var rock_v := Vector2.ZERO        # ... and how fast
var wind := 0.0                   # how far its body is wound up, away from you
var wind_to := 0.0
var shake := 0.0
var wince := 0.0                  # s its eye stays shut
var blink := 3.0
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
	arms = _rest()
	size_up(d.tier)
	h.far = 0.2
	_fall_in(0.0)

func _rest() -> Array:
	return [0, 1].map(func(_i): return {"t": -1.0, "at": Vector2.ZERO, "bow": 0.0, "back": 0.0, "load": 0.0})

func size_up(tier: int):
	var dps: float = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 90.0 * sqrt(dps * normal)
	hp = top
	core = top * HEART
	goals = Goals.new(self, SETS, "fill")
	pools = []
	for i in range(ROOMS):
		pools.append(room_full())

# ----------------------------------------------- what the engine asks of it

## What is in a whole room.
func room_full() -> float:
	return maxf(1.0, top * (1.0 - HEART) / ROOMS)

func spots() -> int:
	return ROOMS + 1

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_name(i: int) -> String:
	return "LIT ROOM" if i < ROOMS else "HEART"

func spot_left(i: int) -> float:
	return clampf(float(pools[i]) / room_full() if i < ROOMS else core / (top * HEART), 0.0, 1.0)

func spot_hit(i: int, amt: float):
	shot(i, amt) if i >= ROOMS else wound(i, amt)

func dots() -> Array:
	return range(ROOMS).map(func(i): return spot_left(i))

func on_way() -> bool:
	return stage == "tunnel"

func tender(k: int) -> bool:
	return inner != null or k >= 0 and k < ROOMS and (open_t > 0.0 or goals.down or goals.now().has(k))

## What goes in there doesn't come out.
func blocks(at: Vector2) -> bool:
	return stage != "tunnel" and inner == null and at.length() < h.HOLE

## Some way round the hole from it.
func back_at() -> Vector2:
	return inner.back_at() if inner != null else Vector2.from_angle(q.angle() + 0.95) * 1450.0

func door() -> Vector2:
	return Vector2.INF

func gone_out(m: Vector2) -> bool:
	return stage == "tunnel" and m.y > 960.0

func bright() -> float:
	return 1.0

func eye() -> Vector2:
	return q if stage == "fight" and inner == null and me().distance_to(q) < 2400.0 else Vector2.INF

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
	# a top that is set spinning leans, and its lean goes round
	var lean := minf(1.0, absf(spin) / 17.0) * 0.20
	var up := Vector3(0.05 * sin(t * 0.7) + rock_.x + lean * cos(t * 9.0), 0.10 + 0.55 * tip + 0.04 * sin(t * 0.9 + 1.0) + rock_.y + lean * sin(t * 9.0), 1.0).normalized()
	var look := a + wind
	var f := Vector3(cos(look), sin(look), 0.0)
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
	shake = maxf(0.0, shake - dt * 1.6)
	wince = maxf(0.0, wince - dt)
	blink -= dt
	if blink < -0.13:
		blink = rng.randf_range(1.8, 5.5)
	tension = move_toward(tension, 1.0 if stage == "fight" else 0.45, dt * 0.6)
	pull = 0.0
	if inner != null:
		inner.step(dt)
		if inner != null and d.w == self and d.h == h:
			_loose(dt)
			_targets()
		return
	match stage:
		"tunnel":
			_chase(dt)
		"fight":
			_fight(dt)
		"dying":
			_dying(dt)
	if inner != null or d.h != h or d.w != self:
		return                      # (out already: tests have no dark)
	_drift(dt)
	_trail(dt)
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

## It swims as such animals do: it draws breath, its head goes in and its arms
## open; then it jets, all of them snap together, and it glides, shell rocking.
func _drift(dt: float):
	var was_v := qv
	if stage in ["fight", "dying"]:
		if stage == "fight" and not (move == "rise" and ms < 3):
			_swim(dt)
		q += qv * dt
	sunk = move_toward(sunk, sunk_to, dt * (0.85 if sunk_to > sunk else 5.5))
	z = 26.0 * sin(t * 0.7) + (16.0 * shake * sin(t * 61.0)) - 240.0 * sunk
	if absf(spin) > 0.01:
		a = wrapf(a + spin * dt, -PI, PI)
	elif stage == "fight":
		a = rotate_toward(a, (me() - q).angle(), turn * dt * clampf(absf(angle_difference(a, (me() - q).angle())) * 2.0, 0.1, 1.0))
	tuck = lerpf(tuck, maxf(tuck_to, maxf(_breath() * 0.24, 0.45 if wince > 0.16 else 0.0)), minf(1.0, dt * (5.0 if wince <= 0.0 else 16.0)))
	flare = lerpf(flare, flare_to, minf(1.0, dt * 6.0))
	claw = lerpf(claw, claw_to, minf(1.0, dt * 7.0))
	gather = lerpf(gather, gather_to, minf(1.0, dt * 8.0))
	tip = lerpf(tip, tip_to, minf(1.0, dt * 3.5))
	if not (move == "sweep" and ms == 1):
		wind = lerpf(wind, wind_to, minf(1.0, dt * (4.0 if absf(wind_to) > absf(wind) else 15.0)))
	glow = lerpf(glow, 1.0 if open_t > 0.0 else 0.2, minf(1.0, dt * 6.0))
	# its shell hangs from its light like a bell: every push sets it rocking
	var push := (qv - was_v) / 900.0
	rock_v += (-push.limit_length(0.5) * 1.5) - (rock_ * 21.0 + rock_v * 2.1) * dt
	rock_ = (rock_ + rock_v * dt).limit_length(0.62)

## 0 .. 1: how full of breath it is.
func _breath() -> float:
	return 0.0 if stroke < 0.0 else smoothstep(0.0, 0.42, stroke) * (1.0 - smoothstep(0.46, 0.56, stroke))

func _swim(dt: float):
	qv *= exp(-1.05 * dt)
	var far := to - q
	if stroke < 0.0:
		jet -= dt * (0.5 + clampf(far.length() / 330.0, 0.0, 1.8))
		if jet <= 0.0:
			stroke = 0.0
		return
	var was := stroke
	stroke += dt
	if was < 0.46 and stroke >= 0.46:                 # out it goes
		qv += far.limit_length(560.0) * clampf(pace / 560.0, 0.2, 1.5)
		for i in range(3):
			g.strikes.dust(h.at + mouth() - far.normalized() * (40.0 + 66.0 * i), 74.0 - 16.0 * i)
	if stroke > 0.95:
		stroke = -1.0
		jet = 1.25

## A blow to its shell at a place: it rocks away from there, and shuts its eye.
func jolt(at: Vector2, k: float):
	rock_v += (q - at).normalized() * 3.4 * k
	shake = maxf(shake, 0.6 * k)
	wince = maxf(wince, 0.5 * k)

## Its arms follow where they want to be the way rope does: the root at once, the
## point last, too far, and back again. The hole draws at them as well.
func _trail(dt: float):
	var o := _pose()
	# what it is doing with its breath goes on top of what the move asks
	var b := _breath()
	var out := smoothstep(0.46, 0.54, stroke) * (1.0 - smoothstep(0.72, 0.95, stroke)) if stroke >= 0.0 else 0.0
	o.flare = maxf(flare, 0.55 * b)
	o.gather = maxf(gather, out)
	var fresh := limp.size() != Body.ARMS
	if fresh:
		limp = range(Body.ARMS).map(func(_i): return {"p": [], "v": []})
	var ease_ := absf(spin) * 0.012
	for i in range(Body.ARMS):
		var want: Array = Body.arm_line(o, i, t)
		var L: Dictionary = limp[i]
		var P: Array = L.p
		var V: Array = L.v
		if P.size() != want.size() or (P[0] as Vector3).distance_to(want[0]) > 420.0:
			L.p = want
			L.v = want.map(func(_k): return Vector3.ZERO)
			continue
		P[0] = want[0]
		var seg := (want[1] as Vector3).distance_to(want[0])
		for k in range(1, P.size()):
			var f := float(k) / (P.size() - 1)
			var stiff := lerpf(330.0, 46.0, sqrt(f)) * (1.0 + ease_ * 6.0) * (5.0 if move == "sweep" and ms == 1 else 1.0)
			var x: Vector3 = P[k]
			var v: Vector3 = V[k]
			var in_ := Vector3(-x.x, -x.y, 0.0).normalized()
			v += (((want[k] as Vector3) - x) * stiff - v * 0.95 * sqrt(stiff) + in_ * (180.0 + 1500.0 * h.surge) * f) * dt
			var y := x + v * dt
			var d := y - (P[k - 1] as Vector3)
			y = (P[k - 1] as Vector3) + (d.normalized() if d.length() > 0.01 else Vector3(1, 0, 0)) * seg
			V[k] = ((y - x) / maxf(dt, 0.001)).limit_length(7000.0)
			P[k] = y

## Where it floats with nothing on its mind: round the hole, lower the fewer
## rooms it has left, on your side of it.
func float_r() -> float:
	return lerpf(LOW, HIGH, clampf((left() - 1) / float(ROOMS - 1), 0.0, 1.0))

func _float():
	var m := me()
	var off := angle_difference(m.angle(), orbit)
	# never right on top of you
	var want := m.angle() + signf(off + 0.001) * NEAR / float_r()
	orbit = rotate_toward(orbit, want, 0.42 / 60.0)
	to = Vector2.from_angle(orbit) * float_r()
	pace = 560.0

# ------------------------------------------------------- what the hole does

## It pulls at you, more the nearer you are, and takes you round with it a little.
func _tug(_dt: float):
	var m := me()
	var r := maxf(m.length(), 60.0)
	var inward := -m / r
	var k := clampf(52.0 * pow(1200.0 / r, 1.4), 16.0, 230.0) * (1.0 + 0.25 * p) + 215.0 * pull * clampf(1.25 - r / 5200.0, 0.6, 1.0)
	d.drag = inward * k + inward.orthogonal() * 16.0 * pow(1200.0 / r, 1.2)
	if held > 0.0:
		d.drag += inward * 260.0
	if move == "broken":                               # the hole in its shell draws you in
		var o := way_in() - m
		var by := maxf(clampf(1.0 - (o.length() - 100.0) / 420.0, 0.0, 1.0), 0.8 if mt > 25.0 else 0.0)
		d.drag = (d.drag as Vector2) * (1.0 - by) + o.normalized() * 300.0 * by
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
	h.waves.append({"r": h.HOLE + 90.0, "wide": 66.0, "k": 1.0, "id": id})
	h.gulp(1.0)
	d.quake(9.0)
	d.roar(0.8)
	g.audio.play("ray_strike", h.at, 0.0, 0.5)

func _waves(dt: float):
	var m := me()
	for w in h.waves:
		var was := float(w.r)
		w.r = was + RING_V * dt
		w.k = clampf((h.OUT + 800.0 - float(w.r)) / 500.0, 0.0, 1.0)
		if not w.has("met") and m.length() < float(w.r) + 30.0 and m.length() > was - 30.0 and stage == "fight":
			if d.blow(0.22, m * 0.5, str(w.id), m.normalized() * 260.0) or d.gone():
				w["met"] = true

## Rocks in flight: the hole bends their way too, and swallows what it catches.
func stone(at: Vector2, v: Vector2, r: float, share: float, id: String):
	h.stones.append({"p": at, "v": v, "r": r, "k": 0 if r > 80.0 else 1 if r > 50.0 else 2, "turn": rng.randf() * TAU, "spin": rng.randf_range(-2.4, 2.4), "share": share, "id": id, "t": 0.0})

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
			s.v = (s.v as Vector2) - at / r * 170.0 * pow(1000.0 / r, 1.5) * dt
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
		elif (s.p as Vector2).length() > 3300.0 or float(s.t) > 14.0:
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
		c.v = (c.v as Vector3) - Vector3(at.x, at.y, 0).normalized() * 700.0 * dt
		c.p = at + (c.v as Vector3) * dt
		if float(c.t) > 3.2 or inner == null and v2(c.p).length() < h.HOLE:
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
			g.fx_spark(at + h.at + Vector2.from_angle(rng.randf() * TAU) * 50.0, BLUE, 8.0)
		if float(k.t) <= 0.0:
			motes.remove_at(i)

# ------------------------------------------------------------- the way in

func _fall_in(k: float):
	h.far = lerpf(0.20, 1.0, k * k * (3.0 - 2.0 * k))
	h.mid = Vector2(0, lerpf(-600.0, -900.0, smoothstep(0.15, 1.0, k)))
	h.sky = h.mid * 0.35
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
		stone(Vector2(x, -940.0), Vector2(rng.randf_range(-60.0, 60.0), rng.randf_range(430.0, 610.0)), rng.randf_range(34.0, 84.0), 0.15, "fall")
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
	# from here on everything counts from the hole
	var by: Vector2 = h.mid
	h.mid = Vector2.ZERO
	g.S.player = (g.S.player as Vector2) - by
	g.camera.position -= by
	q -= by
	to = q
	limp = []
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
		g.zoom_target = 0.62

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
	sunk_to = 0.0
	swell = 0.0
	grip = {}
	if inner == null:
		h.hands = []
	turn = 1.6
	tuck_to = 0.0
	flare_to = 0.0
	tip_to = 0.0
	claw_to = 0.0
	gather_to = 0.0
	wind_to = 0.0
	for x in arms:
		x.load = 0.0
		if float(x.t) < 0.0:
			x.back = 0.0
	orbit = q.angle()
	d.landed = {}

## Back to the beginning of an order: you were put down.
func again():
	if inner != null:
		inner.again()
		return
	seq = []
	si = 0
	last = -1
	# (new lists: this can come from inside a walk over one of them)
	h.stones = []
	h.waves = []
	held = 0.0
	arms = _rest()
	done(2.0)
	qv = Vector2.ZERO

func _m_arrive(_dt: float):
	_float()
	flare_to = 0.9 if mt > 0.6 and mt < 2.0 else 0.0
	claw_to = 0.7 if mt > 1.0 and mt < 2.0 else 0.0
	for x in arms:
		x.back = smoothstep(0.4, 1.1, mt) * (1.0 - smoothstep(1.7, 2.3, mt))
	if mt > 2.6:
		done(0.3)

## A stage lost: it drops, and catches itself.
func _m_sink(_dt: float):
	_float()
	pace = 760.0
	sunk_to = 0.55 if mt < 1.0 else 0.0
	tip_to = 0.7 if mt < 1.0 else 0.0
	flare_to = 1.0 if mt < 1.6 else 0.0
	if mt > 2.0:
		done(0.2)

## Its rooms have to fill with light again: it lies over, and they are open. Yours.
func _m_fill(_dt: float):
	_float()
	pace = 190.0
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
			qv += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 26.0
			flare_to = 0.5
			tip_to = 1.0 + 0.35 * sin(mt * 2.1)          # it rolls, and can't right itself
			wince = 0.1
		if open_t <= 0.0:
			tip_to = 0.0
			tuck_to = 0.0
			to_ms(2)
	elif mt > 0.4:
		done(0.4)

## Down into the gas, along under you, and up again through it.
func _m_rise(dt: float):
	if ms < 3:
		sunk_to = 1.0
		tuck_to = 1.0
		qv = qv.move_toward(Vector2.ZERO, dt * 900.0)
	if ms == 0:
		if once("down"):
			d.growl()
		if mt > 1.35:
			to_ms(1)
	elif ms == 1:                                        # its lights come after you
		var o := me() - q
		qv = o.limit_length(265.0 + 25.0 * p) * minf(1.0, mt * 2.0)
		if q.length() < 900.0 and qv.dot(q) < 0.0:
			qv -= q.normalized() * qv.dot(q.normalized())
		a = rotate_toward(a, o.angle(), dt * 0.7)
		if mt > (1.9 if int(told.get("n", 0)) == 0 else 1.2) + 0.5 * rng.randf():
			to_ms(2)
	elif ms == 2:                                        # they stop, and swell
		swell = smoothstep(0.0, 0.9 * tell, mt)
		d.rumble(0.8 * swell)
		if once("up%d" % int(told.get("n", 0))):
			g.audio.play("ray_nova", h.at + q, 2.0, 0.3)
		if mt > 0.95 * tell:
			marks.append({"p": q, "r": 560.0, "t": 0.0, "of": 0.12})
			to_ms(3)
	elif ms == 3:
		sunk_to = 0.0
		tuck_to = 0.0
		tuck = minf(tuck, 0.55)
		swell = 0.0
		flare_to = 1.0
		claw_to = 0.3
		tip_to = 0.45
		if once("out%d" % int(told.get("n", 0))):
			h.gulp(0.5)
			d.quake(18.0)
			d.roar(1.5)
			g.blasts.shock(h.at + q, 1150.0, 1.1, FIRE)
			light(v3(q, 100), 1300.0, 1.6, 0.8, FIRE)
			rock_v += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 1.8
			for i in range(60):
				var e := Vector2.from_angle(i * 0.41)
				g.fx_spark(h.at + q + e * (420.0 + 60.0 * (i % 4)), FIRE, 13.0)
				if i % 5 == 0:
					g.strikes.dust(h.at + q + e * 640.0, 34.0)
			g.audio.play("explode", h.at + q, 5.0, 0.4)
		if mt < 0.22 and outside(me()) < -30.0:
			d.blow(0.27, q, "rise%d" % int(told.get("n", 0)), (me() - q).normalized() * 700.0)
			if move != "rise":
				return                  # that put you down
		if mt > 0.9:
			d.passed("rise%d" % int(told.get("n", 0)))
			told["n"] = int(told.get("n", 0)) + 1
			flare_to = 0.2
			if int(told.n) < (2 if p == 2 else 1):
				to_ms(0)
				mt = 0.5
			else:
				to_ms(4)
	elif mt > 0.6:
		done(0.3)

## Where a world hangs that it has hold of.
func held_at() -> Vector2:
	return on_it(Vector2(170.0, Body.MOUTH + 8.0))

## A world up out of the dark, in all its arms, until it breaks; the pieces come
## at you in a fan, and in every fan one is missing.
func _m_world(_dt: float):
	_float()
	pace = 130.0
	var n := 2 + p
	if ms == 0:
		var u := clampf(mt / (1.7 * tell), 0.0, 1.0)
		flare_to = 1.25 * (1.0 - 0.35 * smoothstep(0.5, 0.9, u))
		claw_to = 1.25 * smoothstep(0.35, 0.9, u)
		grip = {"p": held_at(), "z": lerpf(-620.0, 40.0, smoothstep(0.0, 0.6, u)), "crack": 0.0, "k": 1.0}
		if u > 0.6:
			shake = maxf(shake, 0.7)
			d.rumble(1.0)
			grip.crack = 0.10 * (u - 0.6)
		if once("growl"):
			d.growl()
		if u >= 1.0:
			told["n"] = 0
			told["gap"] = -1
			h.gulp(0.3)
			d.quake(15.0)
			d.roar(1.1)
			g.audio.play("break", h.at + held_at(), 6.0, 0.4)
			light(v3(held_at(), 80), 1200.0, 2.2, 1.0, FIRE)
			to_ms(1)
			mt = 9.0
	elif ms == 1:
		grip.p = held_at()
		grip.crack = move_toward(float(grip.crack), 0.35 + 0.65 * int(told.n) / n, 0.02)
		grip.k = 1.0 - 0.45 * int(told.n) / n
		claw_to = 0.6
		flare_to = 1.3
		if mt > (0.98 if p == 0 else 0.86):
			if int(told.n) >= n:
				to_ms(2)
				return
			var from: Vector2 = grip.p
			var o := me() - from
			var gap := rng.randi_range(2, 5)
			if gap == int(told.gap):
				gap = 2 + (gap - 1) % 4
			told["gap"] = gap
			for i in range(8):
				if i == gap:
					continue
				var dir := Vector2.from_angle(o.angle() + (i - 3.5) * 0.24)
				stone(from + dir * 150.0, dir * (520.0 + 25.0 * p), 56.0 + 16.0 * (i % 2), 0.17, "bit%d_%d" % [int(told.n), i])
			rock_v -= o.normalized() * 1.5
			light(v3(from, 70), 900.0, 1.8, 0.5, FIRE)
			g.blasts.shock(h.at + from, 420.0, 0.6, FIRE)
			g.audio.play("explode", h.at + from, 1.0, 0.6)
			d.quake(7.0)
			told["n"] = int(told.n) + 1
			to_ms(1)
	else:
		grip.k = maxf(0.0, 0.55 * (1.0 - mt / 0.5))
		if mt > 0.9:
			done(0.3)

## One of its long ones goes out to a place, and back. id "": it doesn't hurt.
func _lash(i: int, at: Vector2, out: float, hold: float, id: String):
	var x: Dictionary = arms[i]
	x.merge({"t": 0.0, "out": out, "hold": hold, "at": at, "id": id, "met": false, "bow": rng.randf_range(-46.0, 46.0) * S, "load": 0.0}, true)

## How far out it is on its way there, 0..1.
func _reached(x: Dictionary) -> float:
	var s := float(x.t)
	if s < 0.0:
		return 0.0
	if s <= float(x.out):
		return s / float(x.out)
	return 1.0 - smoothstep(0.0, HOME, s - float(x.out) - float(x.hold))

const HOME := 0.80                # s an arm takes to come back

## The line of one of them now, in the fight's own units.
func _long(i: int) -> Array:
	var x: Dictionary = arms[i]
	return Body.long_line(_pose(), 1.0 if i == 0 else -1.0, t, v3(x.at, 0.0) if float(x.t) >= 0.0 else null, _reached(x), float(x.back), float(x.bow))

func _arms(dt: float):
	var m := me()
	for i in range(2):
		var x: Dictionary = arms[i]
		if float(x.t) < 0.0:
			continue
		x.t = float(x.t) + dt
		if float(x.t) > float(x.out):
			x.back = move_toward(float(x.back), 0.0, dt * 4.0)
		if float(x.t) >= float(x.out) + float(x.hold) + HOME:
			x.t = -1.0
			if str(x.id) != "":
				d.passed(str(x.id))
			continue
		var u := float(x.t) / float(x.out)
		if str(x.id) != "" and not bool(x.met) and u > 0.45 and float(x.t) < float(x.out) + 0.18 and stage == "fight":
			var L := _long(i)
			for k in range(1, L.size()):
				if (L[k] as Vector3).z > 190.0:
					continue                                  # still over your head
				if Geometry2D.get_closest_point_to_segment(m, v2(L[k - 1]), v2(L[k])).distance_to(m) < 66.0:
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
	pace = 260.0
	turn = 2.4 if ms == 0 else 0.7
	if ms == 0:
		told["n"] = int(told.get("n", 0))
		var x: Dictionary = arms[int(told.n) % 2]
		var warn := tell * (0.95 if int(told.n) == 0 else 0.72)
		x.back = smoothstep(0.0, warn * 0.8, mt)
		flare_to = 0.35
		claw_to = 0.55
		wind_to = (0.38 if int(told.n) % 2 == 0 else -0.38) * float(x.back)
		if mt > warn - 0.16:                         # a last jerk back
			wind_to *= 1.5
		if once("growl%d" % int(told.n)):
			d.growl()
		if mt > warn:
			var m := me()
			var o := m + (g.S.velocity as Vector2) * 0.15 - mouth()
			var far := clampf(o.length() + 320.0, 700.0, 2100.0)
			_lash(int(told.n) % 2, mouth() + o.normalized() * far, 0.27, 0.40, "arm%d" % int(told.n))
			wind_to = -0.20 * signf(wind_to)
			gather_to = 0.7
			qv += o.normalized() * 210.0
			g.audio.play("warp", h.at + mouth(), 0.0, 0.9)
			to_ms(1)
	elif ms == 1:
		if mt > 0.3:
			gather_to = 0.0
			wind_to = 0.0
		if mt > 0.5:
			told["n"] = int(told.n) + 1
			to_ms(0 if int(told.n) < 2 + p else 2)
	elif mt > 0.7:
		done(0.35)

## It winds its whole body up, and every arm it has comes round at once.
func _m_sweep(_dt: float):
	var side := float(told.get("side", 0.0))
	if ms == 0:
		if side == 0.0:
			side = 1.0 if rng.randf() < 0.5 else -1.0
			told["side"] = side
			told["n"] = 0
			d.growl()
		var far := me() - q
		to = q + (far - far.normalized() * 700.0).limit_length(400.0)      # as near as its arms need
		if to.length() < LOW * 0.95:
			to = to.normalized() * LOW * 0.95
		pace = 420.0
		var warn := tell * (1.35 if int(told.n) == 0 else 0.75)
		var u := clampf(mt / warn, 0.0, 1.0)
		wind_to = -1.15 * side * smoothstep(0.0, 0.7, u) * (1.12 if u > 0.86 else 1.0)
		flare_to = 0.9 * (1.0 - smoothstep(0.55, 0.9, u))
		gather_to = 0.55 * smoothstep(0.55, 0.9, u)
		tip_to = 0.3 * u
		if u >= 1.0:
			told["from"] = wind
			g.audio.play("warp", h.at + q, 3.0, 0.45)
			to_ms(1)
	elif ms == 1:
		to = q
		flare_to = 0.0
		gather_to = 0.55
		var u := clampf(mt / 0.72, 0.0, 1.0)
		wind = lerpf(float(told.from), 1.15 * side, smoothstep(0.0, 1.0, u))
		wind_to = wind
		if mt > 0.10 and mt < 0.86 and _under_arms(me()):
			var o := (me() - q).normalized()
			d.blow(0.25, q, "sweep%d" % int(told.n), (o * 0.5 + o.orthogonal() * side).normalized() * 640.0)
			if move != "sweep":
				return                  # that put you down
		if fposmod(t, 0.05) < _dt:
			for i in [1, 6, 11]:
				g.fx_spark(h.at + v2((limp[i].p as Array)[-3]), FIRE, 11.0)
		if mt > 0.92:
			d.passed("sweep%d" % int(told.n))
			d.quake(6.0)
			told["n"] = int(told.n) + 1
			told["side"] = -side
			to_ms(0 if int(told.n) < 1 + mini(p, 1) else 2)
	else:
		gather_to = 0.0
		wind_to = 0.0
		if mt > 0.9:
			done(0.3)

## Whether one of its arms is on a place, as they lie now.
func _under_arms(m: Vector2) -> bool:
	for L in limp:
		var P: Array = L.p
		for k in range(2, P.size()):
			if absf((P[k] as Vector3).z) < 260.0 and Geometry2D.get_closest_point_to_segment(m, v2(P[k - 1]), v2(P[k])).distance_to(m) < 52.0:
				return true
	return false

## An arm down in the fire round the hole, and out again with a hand of it, which
## goes on round the hole by itself like the hand of a clock.
func _m_river(dt: float):
	_float()
	pace = 150.0
	var x: Dictionary = arms[0]
	if ms == 0:
		if once("side"):
			told["dir"] = signf(angle_difference(q.angle(), me().angle()) + 0.001)
			told["a"] = q.angle()
			told["was"] = [1.0, 1.0]
			d.growl()
			_lash(0, Vector2.from_angle(q.angle()) * h.HOT * 1.15, 0.5, 60.0, "")
		wind_to = 0.5 * signf(angle_difference(a, (-q).angle()))
		x.at = Vector2.from_angle(float(told.a)) * h.HOT * 1.15
		var u := clampf((mt - 0.5) / (1.1 * tell), 0.0, 1.0)
		if u > 0.0:
			h.flare = maxf(h.flare, 0.6 * u)
			d.rumble(0.6 * u)
			h.hands = [{"a": told.a, "k": 0.10 + 0.40 * u * u, "dir": told.dir}]
			if p == 2:
				h.hands.append({"a": float(told.a) + PI, "k": 0.10 + 0.40 * u * u, "dir": told.dir})
		if u >= 1.0:
			told["left"] = TAU * (0.62 if p == 2 else 0.9)
			g.audio.play("ray_strike", h.at + q, 3.0, 0.4)
			d.quake(10.0)
			to_ms(1)
	elif ms == 1:
		var go := HAND_V * (1.0 + 0.08 * p) * minf(1.0, mt * 1.5)
		told["left"] = float(told.left) - go * dt
		var m := me()
		var out := smoothstep(0.0, 0.35, float(told.left))
		for i in range(h.hands.size()):
			var k: Dictionary = h.hands[i]
			k.a = float(k.a) + float(k.dir) * go * dt
			k.k = move_toward(float(k.k), out, dt * 1.4)
			var off := angle_difference(m.angle(), Verge.hand_at(k, m.length())) * m.length() * float(k.dir)      # under 0: still to come
			if absf(off) < Verge.HAND_W * 0.8 and float(k.k) > 0.4 and not told.has("met%d" % i):
				if d.blow(0.24, m * 0.6, "hand%d" % i, m.normalized().orthogonal() * -float(k.dir) * 420.0) or d.gone():
					told["met%d" % i] = true
				if move != "river":
					return              # that put you down
		if mt < 1.1:                                   # it leads the way as far as it reaches
			x.at = Vector2.from_angle(float(h.hands[0].a)) * h.HOT * (1.15 + 0.5 * mt)
			wind_to = 0.0
		elif once("loose"):
			x.t = float(x.out) + float(x.hold)
		if float(told.left) <= 0.0:
			h.hands = []
			for i in range(2):
				d.passed("hand%d" % i)
			done(0.4)

func from_hole() -> Vector2:
	return q.normalized()

## It feeds the hole a rock, and the hole spits.
func _m_belch(_dt: float):
	_float()
	var n := 1 + p
	if ms == 0:
		var k := int(told.get("n", 0))
		var x: Dictionary = arms[k % 2]
		var warn := tell * (1.0 if k == 0 else 0.7)
		x.back = smoothstep(0.0, warn * 0.8, mt)
		x.load = 110.0 * smoothstep(0.0, 0.2, mt)
		flare_to = 0.6
		wind_to = 0.4 * float(x.back) * (1.0 if k % 2 == 0 else -1.0)
		if mt > warn:
			wind_to = 0.0
			rock_v += from_hole() * 1.6
			var from: Vector2 = v2(_long(k % 2)[-1])
			stone(from, -from.normalized() * 1250.0, 110.0, 0.0, "food")
			_lash(k % 2, from.lerp(Vector2.ZERO, 0.45), 0.14, 0.12, "")
			g.audio.play("warp", h.at + from, -4.0, 0.7)
			told["n"] = k + 1
			to_ms(0 if k + 1 < n else 1)
	elif h.stones.all(func(s): return str(s.id) != "food") and h.waves.all(func(w): return float(w.r) > me().length() + 90.0) or mt > 6.0:
		done(0.3)

## It holds on, and the hole pulls: at you, and at every rock behind you.
func _m_tide(dt: float):
	to = q
	pace = 100.0
	shake = maxf(shake, 0.5 * pull)
	if ms == 0:
		flare_to = 1.0
		pull = 0.35 * smoothstep(0.0, tell, mt)
		if once("say"):
			d.roar(0.9)
		if mt > tell * 1.1:
			to_ms(1)
	elif ms == 1:
		pull = 1.0
		flare_to = 0.8
		claw_to = 0.6                                # holding on
		d.rumble(0.8)
		spawn -= dt
		if spawn <= 0.0 and mt < 4.2:
			spawn = 0.42 - 0.05 * p
			var m := me()
			var off := rng.randf_range(-0.42, 0.42) if rng.randf() < 0.65 else 0.0
			var at := Vector2.from_angle(m.angle() + off) * maxf(2300.0, m.length() + 900.0)
			stone(at, -at.normalized() * rng.randf_range(520.0, 700.0), rng.randf_range(44.0, 92.0), 0.17, "tide")
		if mt > 5.0:
			to_ms(2)
	else:
		flare_to = 0.0
		pull = 0.3
		if mt > 0.7:
			done(0.2)

# ------------------------------------------------------- it against you, you against it

## A dash tears you out of its arms.
func _touch():
	if held > 0.0 and d.gone():
		held = 0.0
		for x in arms:
			if float(x.t) >= 0.0:
				x.t = maxf(float(x.t), float(x.out) + float(x.hold))

## Which part of it a round at `at` meets: -2 none, a room's number, or ROOMS for
## bare shell. Its shell lies flat under your guns, so a round skims over it to
## the gold room you aim at, also one on the far side. When it is down, all of it
## is there to be hit.
func struck(at: Vector2) -> int:
	if inner != null:
		return ROOMS if inner.meets(at) else -2
	if stage in ["tunnel", "dead"] or sunk > 0.4 or outside(at) > 0.0:
		return -2
	var best := ROOM_R
	var on := -2
	for c in range(ROOMS):
		if float(pools[c]) > 0.0 and (goals.down or goals.now().has(c)):
			var x := room_at(c).distance_to(at)
			if x < best:
				best = x
				on = c
	return ROOMS if on < 0 and goals.down and at.distance_to(q) < 260.0 else on

func shot(i: int, amt: float):
	if stage != "fight":
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	if inner != null:
		inner.wound(amt)
		return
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
	if stage != "fight" or inner != null or c >= pools.size() or float(pools[c]) <= 0.0:
		return
	var n: int = goals.now().find(c)
	# the rooms of a later stage lie deeper, behind these
	amt *= goals.worth(c, OPEN if open_t > 0.0 else CLENCH) if n >= 0 or goals.down else HIDE
	if goals.down and p < 2 and left() <= 6 - 3 * p - 1:
		return                                       # one ahead is as much as it gives you
	amt = minf(amt, float(pools[c]))
	hot[c] = 0.6
	if wince <= 0.0 and rng.randf() < 0.12:
		jolt(room_at(c), 0.35)
	pools[c] = float(pools[c]) - amt
	if float(pools[c]) <= 0.5:
		pools[c] = 0.0
		_burst(c)
	hp = core
	for k in pools:
		hp += float(k)
	if left() == 0:
		again()
		start("broken")

## A room breaks: its light runs out, and it drops a little further.
func _burst(c: int):
	flash = 1.0
	var at := room_at(c)
	for k in range(16):
		g.fx_spark(at + h.at + Vector2.from_angle(k * 2.4) * (30.0 + k * 8.0), BLUE, 13.0)
	g.blasts.shock(at + h.at, 560.0, 0.8, BLUE)
	light(v3(at, 60), 1200.0, 2.0, 0.9)
	motes.append({"c": c, "t": 2.4})
	for i in range(6):
		chip(v3(at, 40), Vector3(rng.randf_range(-560, 560), rng.randf_range(-560, 560), rng.randf_range(60, 240)), rng.randf_range(0.7, 1.5))
	jolt(at, 1.0)
	qv += (q - at).normalized() * 200.0 - q.normalized() * 200.0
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
		var full := float(pools[c]) if c < ROOMS else core
		var ok: bool = stage == "fight" and full > 0.0 and (inner == null and sunk < 0.4 and (now.has(c) or goals.down) if c < ROOMS else inner != null)
		s.disabled = not ok
		s.p = (room_at(c) if c < ROOMS else Vector2.ZERO) + h.at if ok else off
		s.hp = maxf(1.0, full if ok else 1.0)

# ------------------------------------------------------- the way into its shell

## The hole in its shell, where its first room was.
func way_in() -> Vector2:
	return room_at(0)

## Every room is dark: only its heart holds it up. In you go.
func _m_broken(_dt: float):
	_float()
	pace = 90.0
	turn = 0.25
	tip_to = 0.25
	flare_to = 0.5 + 0.3 * sin(t * 1.3)
	wince = maxf(wince, 0.1)
	var at := way_in()
	var o := at - me()
	if once("say"):
		d.title("ITS SHELL IS BROKEN")
		d.sub_s = "Its heart still beats. Fly in through the hole"
		d.roar(1.4)
	if d.hint_t <= 0.0:
		d.hint("Fly into the hole in its shell, where the blue light runs out")
	if mt > 3.0 and fposmod(mt, 6.5) < _dt:
		fire("last%d" % int(mt))
	if fposmod(t, 0.07) < _dt:
		var e := at + Vector2.from_angle(rng.randf() * TAU) * 120.0
		g.fx_spark(h.at + e, BLUE, 8.0)
	if o.length() < 95.0 and not d.then.is_valid():
		d.safe_t = maxf(d.safe_t, 1.0)
		g.audio.play("warp", h.at + at, 2.0, 0.5)
		d.dark(_go_inside)

func _go_inside():
	inner = Heart.new(self)

## Its heart has stopped: out through the break in its shell, and it goes down.
func thrown_out():
	d.dark(_out_again)

func _out_again():
	inner = null
	var out := Vector2.from_angle(q.angle() + 0.55) * minf(q.length() + 260.0, 1700.0)
	d.swap(Verge, "hole", out)
	h = d.h
	limp = []
	arms = _rest()
	move = ""
	g.S.velocity = out.normalized() * 420.0
	if not g.smoke:
		g.zoom_target = 0.62
	light(v3(way_in(), 60), 1500.0, 2.4, 1.2)
	g.blasts.shock(h.at + way_in(), 1100.0, 1.1, BLUE)
	_die()

# ------------------------------------------------------------------- the end

func _die():
	stage = "dying"
	ms = 0
	mt = 0.0
	told = {"r": q.length(), "a": q.angle()}
	if inner == null:
		h.hands = []
	grip = {}
	sunk_to = 0.0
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
		var r := lerpf(float(told.r), 70.0, pow(u, 2.2))
		told["a"] = float(told.a) - dt * 0.42 * pow(1100.0 / maxf(r, 210.0), 1.5) * minf(1.0, mt)
		var was := q
		q = Vector2.from_angle(float(told.a)) * r
		qv = (q - was) / maxf(dt, 0.001)
		to = q
		tuck_to = 0.0
		flare_to = 0.8 if mt < 3.0 else 0.0
		claw_to = 0.5 + 0.5 * sin(mt * 5.0) if mt < 3.4 else 0.0          # clutching at nothing
		rock_v += Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 5.0 * dt * (1.0 - u)
		a = rotate_toward(a, (-q).angle() + PI, dt * (1.0 + 2.0 * u))       # its arms trail away from the hole
		stretch = 1.0 + 1.5 * smoothstep(0.55, 1.0, u)
		size = BIG * (1.0 - 0.80 * smoothstep(0.62, 1.0, u))
		h.surge = maxf(h.surge, u)
		pull = u
		if mt > 0.7 and once("reach") or mt > 2.0 and once("reach2"):
			_lash(0 if told.has("reach2") else 1, mouth() + (m - mouth()).limit_length(1300.0), 0.7, 0.9, "")
		if fposmod(t, 0.16) < dt and u < 0.9:
			d.rumble(1.0)
			chip(v3(q + Vector2(rng.randf_range(-90, 90), rng.randf_range(-90, 90)) * size, 40), Vector3(rng.randf_range(-120, 120), rng.randf_range(-120, 120), 90), rng.randf_range(0.6, 1.3))
		if u >= 1.0:
			g.flash(Color(1.0, 0.82, 0.6), 0.7)
			h.gulp(1.6)
			h.waves.append({"r": h.HOLE + 30.0, "wide": 100.0, "k": 1.0, "id": "end", "met": true})
			g.blasts.shock(h.at, 1900.0, 1.6, FIRE)
			d.quake(16.0)
			d.roar(1.8)
			to_ms(1)
	elif mt > 1.2:
		stage = "dead"
		d.won()

# --------------------------------------------------------------------- drawing

func _pose() -> Dictionary:
	return {"p": v3(q, z), "way": way(), "scale": size, "tuck": tuck, "flare": flare, "claw": claw, "gather": gather, "live": 0.35 if goals.down or tuck > 0.5 else 1.0}

func gone() -> bool:
	return stage == "dead" or stage == "dying" and ms > 0

func draw(v, under: bool):
	if inner != null:
		if not under:
			inner.draw(v)
		return
	if under:
		h.draw_belt(v)
	if gone():
		h.over = Rect2()
		return
	# its arms and its head are up among the ships, unless all of it is down
	var down := sunk > 0.5
	if not under and down:
		return
	var o := _pose()
	var c := v3(h.at)
	o.p = (o.p as Vector3) + c
	if not under or down:
		var lines: Array = []
		for i in range(Body.ARMS):
			lines.append((limp[i].p as Array).map(func(b): return (b as Vector3) + c) if limp.size() == Body.ARMS and not (limp[i].p as Array).is_empty() else Body.arm_line(o, i, t))
		o.arms = lines
		o.longs = [0, 1].map(func(i): return _long(i).map(func(b): return (b as Vector3) + c))
	var lit: Array = []
	var gild := {}
	var gold: Dictionary = goals.gild()
	for i in range(ROOMS):
		# light runs out through its rooms from the middle, and dies the same way
		if stage == "dying" or left() == 0:
			lit.append(-1.0)
			continue
		if stage == "fight" and move == "fill" and ms == 1 and open_t > 0.0 and mt < 0.07 * (ROOMS - i):
			lit.append(0.2 if float(pools[i]) > 0.0 else -1.0)
			continue
		lit.append(-1.0 if float(pools[i]) <= 0.0 else (0.2 if goals.now().has(i) and open_t <= 0.0 else glow) if stage == "fight" else 1.0)
		gild[i] = float(gold.get(int(CLUSTERS[i]), 0.0))
	var beat := 0.0 if stage == "dying" else 1.0
	o.merge({"lit": lit, "gild": gild, "heart": beat, "flash": flash * 0.5, "hot": hot, "cocked": arms.map(func(x): return float(x.back) > 0.25), "shut": wince > 0.0 or blink < 0.0 or tuck > 0.6,
		"only": "" if under and down else "shell" if under else "limbs"})
	if under:
		_bed()
	elif not grip.is_empty():
		_world(v)
	Body.draw(v, o)

## The gas it lies in: open where its shell stands out, and lit from below by its
## rooms where it doesn't.
func _bed():
	if stage == "tunnel":
		h.over = Rect2()
		return
	h.over = Rect2(q - Vector2(1250, 1250), Vector2(2500, 2500))
	if not h.hands.is_empty() or not h.waves.is_empty():
		h.over = Rect2(-4200, -3400, 8400, 6800)
	var k := size / BIG
	var out := 1.0 - smoothstep(0.0, 0.85, sunk)
	for x in [[0.0, 0.0, 540.0], [2.2, 300.0, 380.0], [-1.2, 330.0, 470.0], [-2.3, 250.0, 420.0], [0.6, 230.0, 400.0]]:
		var at := q + Vector2.from_angle(a + wind + float(x[0])) * float(x[1]) * k + Vector2(0, -z * 0.35)
		h.parts.append(Vector4(at.x, at.y, float(x[2]) * k * (0.45 + 0.55 * out), out))
	if sunk > 0.2:
		var gold: Array = goals.now()
		for i in range(ROOMS):
			if float(pools[i]) > 0.0:
				h.lamp(v3(room_at(i)), (250.0 + 190.0 * swell) * k, Color(1.0, 0.85, 0.4) if gold.has(i) else BLUE, sunk * (0.95 + 1.5 * swell + 0.15 * sin(t * 5.0 + i)))

## The world it is breaking.
func _world(v):
	var c := v3(h.at)
	var e: Vector2 = grip.p
	var k := float(grip.k)
	if k <= 0.02:
		return
	var look := Vector2.from_angle(a + wind)
	for s: float in [-1.0, 1.0]:
		var side := look.orthogonal() * s
		var open_ := float(grip.crack)
		v.put_limb("vx_dp_naut_world_0", v3(e + side * (62.0 + 200.0 * open_), float(grip.z)) + c, Limbs.aim(v3(side, 0.15), Vector3(0.2 + 0.5 * open_ * s, 0.3, 1.0)), Vector3(0, 0, 40), 2.3 * sqrt(k), 0.0, -1.0e6 + s)
	if float(grip.crack) > 0.0:
		if fposmod(t, 0.05) < 0.017:
			g.fx_spark(e + h.at + Vector2.from_angle(t * 7.0) * 60.0, FIRE, 9.0)
		for j in range(7):
			h.lump(v, j % 4, v3(e + Vector2.from_angle(j * 2.4 + 0.5 + t * 0.3) * (60.0 + 190.0 * float(grip.crack) + 26.0 * j), 50.0) + c, (30.0 + 9.0 * (j % 4)) * k, j)
		h.lamp(v3(e, 60), 900.0, FIRE, 0.7 + 1.6 * float(grip.crack))
		v.add_light(e + h.at, 120.0, 700.0, FIRE, 0.7 + 1.0 * float(grip.crack))

func draw_rest(v):
	var c := v3(h.at)
	for s in h.stones if inner == null else []:
		h.lump(v, int(s.k), v3(s.p, 0.0) + c, float(s.r), float(s.turn))
	for i in range(2):                                   # what it is about to throw
		if float(arms[i].load) > 1.0 and not gone():
			var e: Vector3 = _long(i)[-1]
			h.lump(v, 0 if float(arms[i].load) > 80.0 else 1, e + c + Vector3(0, 0, 14), float(arms[i].load), t * 0.7)
	for k in chips:
		var b := Limbs.aim(Vector3(cos(float(k.a) + float(k.t) * 3.0), sin(float(k.a) + float(k.t) * 3.0), sin(float(k.t) * 4.0)))
		v.put_limb(Body.N + "chip_%d" % int(k.k), (k.p as Vector3) + c, b, Vector3(0, 0, 6), 3.2 * float(k.s) * minf(1.0, (3.2 - float(k.t)) * 2.0))

func lamps(v):
	for f in flares:
		var u := float(f.t) / float(f.of)
		h.lamp(f.p, float(f.r), f.col, float(f.k) * u)
		if v != null:
			v.add_light(v2(f.p) + h.at, 60.0, float(f.r) * 0.8, f.col, 0.7 * float(f.k) * u)
	if v == null:
		return
	if inner != null:
		inner.lamps(v)
		return
	# the hole's own fire, on whatever is near it
	var hole: Vector2 = h.mid + h.at
	for i in range(3):
		v.add_light(hole + Vector2.from_angle(i * TAU / 3.0 - t * 0.8) * 690.0 * h.far, 90.0, 1430.0 * h.far, FIRE, 0.75 + 0.5 * h.flare)
	for w in h.waves:
		var m := me()
		h.lamp(v3(m.normalized() * float(w.r), 10), 400.0, FIRE, float(w.k))
		if absf(m.length() - float(w.r)) < 320.0:
			v.add_light(m.normalized() * float(w.r) + h.at, 20.0, 260.0, FIRE, 0.8 * float(w.k))
	for x in h.hands:
		var m := me()
		var at := Vector2.from_angle(Verge.hand_at(x, m.length())) * m.length()
		if at.distance_to(m) < 900.0:
			v.add_light(at + h.at, 60.0, 520.0, FIRE, 1.1 * float(x.k))
	if gone() or stage == "dying":
		return
	if left() == 0:
		var beat := 1.1 + 0.5 * sin(t * 4.2)
		h.lamp(v3(way_in(), 40), 520.0, BLUE, 1.5 * beat)
		v.add_light(way_in() + h.at, 60.0, 380.0, BLUE, 1.2 * beat)
		return
	var n := left() / float(ROOMS)
	var k := (1.0 - 0.8 * sunk) * (0.45 + 0.75 * glow) * (0.35 + 0.65 * n) * (1.0 + 0.10 * sin(t * 2.3))
	h.lamp(v3(q, 80), 400.0 * size, BLUE, k)
	v.add_light(q + h.at, 120.0 * size, 300.0 * size, BLUE, 0.5 * k)
	v.add_light(v2(_long(0)[-1]) + h.at, 60.0, 220.0, BLUE, 0.4)

func draw_flat(_ci: CanvasItem):
	pass

# ---------------------------------------------------------- the test player

func bot() -> Array:
	if inner != null:
		return inner.bot()
	var m := me()
	if stage in ["dying", "dead"]:
		return [m.normalized() * 0.4 if m.length() < 1300.0 else Vector2.ZERO, false, false, Vector2.INF]
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
	var go := Vector2.ZERO
	var dash := false
	var want := Vector2(0, 430)
	if stage == "fight":
		# over its shell's edge, a gun's length from the nearest gold room
		var near := q
		var nd := INF
		for c in goals.now():
			var at := room_at(c)
			if at.distance_to(m) < nd:
				nd = at.distance_to(m)
				near = at
		want = near + (near.normalized() + (m - near).normalized()).normalized() * 230.0
	if move == "broken":
		want = way_in()
	elif heed and stage == "fight":
		var off := m - q
		match move:
			"rise":
				if ms < 3:
					want = m + (off.normalized() if off.length() > 5.0 else m.normalized()) * 300.0
					if want.length() < 800.0 or want.length() > 1850.0:
						want = m + off.orthogonal().normalized() * 300.0
				dash = ms == 2 and mt > 0.93 * tell - 0.06 and outside(m) < 60.0
			"sweep":
				want = q + off.limit_length(260.0)
				dash = ms == 1 and off.length() > 420.0 and mt > 0.18
			"river":
				for i in range(h.hands.size()):
					var k: Dictionary = h.hands[i]
					var x := angle_difference(m.angle(), Verge.hand_at(k, m.length())) * m.length() * float(k.dir)
					if ms == 1 and x > -190.0 and x < 60.0 and not told.has("met%d" % i):
						go = m.normalized().orthogonal() * float(k.dir) * 3.0
						dash = x > -150.0
			"world":
				if ms == 1:
					want = m
			"grab":
				var x: Dictionary = arms[int(told.get("n", 0)) % 2]
				if ms == 0:
					want = m + off.orthogonal().normalized() * 200.0
				dash = ms == 1 and mt < 0.16 and mt > 0.05 and float(x.t) >= 0.0
			"tide":
				want = m.normalized() * 1700.0
		if held > 0.0:
			go += m.normalized() * 3.0
			dash = true
		for w in h.waves:
			var x := m.length() - float(w.r)
			if x > -10.0 and x < 80.0:
				go = -m.normalized() * 3.0
				dash = true
	go += ((want - m) / 70.0).limit_length(1.6)
	if m.length() < 760.0 and stage == "fight" and not dash and move != "broken":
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
