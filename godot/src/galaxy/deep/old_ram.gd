extends RefCounted
## The Old Ram, a scarred whale with a slab of bone on its brow, and the one giant
## that needs a BIG ship: it is fought broadside. deep/deep.gd has the ship and
## your tries; whaling.gd the place; ram_body.gd draws it. Positions count from
## the middle of the place, y down; heights from your plane. It asks the same of
## the engine as moon_worm.gd.
##
## It swims: `head`, `dir` and `spd` are where its snout is going, and its trunk
## follows over the same ground (`trail`), bent by what it is doing (_line).
## `pools` are its six star clusters, one on each side a stage, so it has to be
## met on both. While you hold fire your ship turns her nearer side to where you
## aim (helm(), from dogfight.gd) and all her guns on it go off from bow to stern
## (battery(), from combat.gd): guns that have waited CHARGE seconds hit twice as
## hard. A wreck between you and its charge stuns it (`_m_dazed`), and once its
## bone is cracked so does a volley on the brow while it winds up.

const Body := preload("res://src/galaxy/deep/ram_body.gd")
const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const Whaling := preload("res://src/galaxy/deep/whaling.gd")
const Goals := preload("res://src/galaxy/deep/goals.gd")
const Limbs := preload("res://src/art/limbs.gd")

const NAME := "THE OLD RAM"
const TEAL := Body.TEAL
const COL := TEAL
const DEATH := ["THE OLD RAM GOES DOWN", "Its light goes out, and the ground is quiet"]
const RISE := [[], ["ITS BONE IS CRACKED", "It knows you now, and it will come from under you"], ["ITS BROW IS BROKEN", "It has nothing left but anger"]]
const WAY_IN := "Whalers came here for one animal. These are the ones it met"
const BLOWS := {}

const SPOTS := 6
const HEAD := 7                   # what struck() says of its brow; SPOTS is the rest of it
const CLUSTERS := [0, 2, 4, 6, 8, 10]     # (goals.gd counts in pairs)
const SETS := [[1, 4], [0, 3], [2, 5]]
const REACH := 130.0
const EDGE_T := 2.0
const EDGE_K := 1.35
const HIDE := 0.05                # of a shot on a part it isn't the turn of
const CLENCH := 0.55
const OPEN := 1.9
const PHASES := [1.0, 0.667, 0.334]

# your ship
const HALF := {"S": 40.0, "M": 70.0, "L": 125.0, "XL": 165.0, "X": 215.0}     # half as long, half as wide, guns a side
const BEAM := {"S": 24.0, "M": 36.0, "L": 46.0, "XL": 62.0, "X": 84.0}
const GUNS := {"S": 3, "M": 4, "L": 6, "XL": 8, "X": 10}
const RELOAD := 0.8
const CHARGE := 2.0               # s your guns wait for a volley at twice the strength
const ARC := 0.60                 # how far off her side they still aim
const SLACK := 0.42
const SHOT_V := 900.0
const SHOT_T := 0.80
const HELP := 0.55                # rad/s her helm is quicker by while you hold fire

# it
const STEP := 20.0
const POINTS := 60
const LONG := Body.END * Body.U
const LEVEL := 130.0              # as far off your plane as it still meets you
const RUSH := 1650.0
const RUN := Vector2(1500, 960)   # it turns back past this
const BROW := 1.7                 # seconds of your guns on its cracked brow that turn a charge

const SEQS := [
	[["ram", "ram", "spent"], ["song", "ram", "spent"], ["ram", "slap", "spent"]],
	[["breach", "spent"], ["butt", "ram", "spent"], ["song", "breach", "spent"], ["slap", "ram", "spent"]],
	[["gore", "spent"], ["breach", "slap", "spent"], ["song", "gore", "spent"], ["butt", "gore", "spent"]],
]
const HINTS := {
	"ram": "It is winding up. It charges in a straight line: be beside it, not before it",
	"slap": "Its tail is up. Get away from the end of it",
	"song": "It is singing. Go through the gaps",
	"breach": "It has gone under you. Don't stay over that light",
	"butt": "It wants that wreck. It means to throw it at you",
	"gore": "It won't stop at one charge",
	"spent": "It is out of breath. Lay your side to the gold stars and fire",
}
## Said as you go in again.
const AGAIN := ["Hold fire and your ship turns her side to it by herself", "Guns that have waited two seconds hit twice as hard", "Put a wreck between you and its brow, and let it charge"]

var d                             # deep.gd
var g
var h                             # whaling.gd
var rng := RandomNumberGenerator.new()
var goals: Goals
var t := 0.0
var stage := "tunnel"             # tunnel (flying in), fight, dying, dead
var hp := 1.0
var top := 1.0
var dps := 20.0                   # what your guns do a second
var pools: Array = []
var targets: Array = []
var p := 0
var seq: Array = []
var si := 0
var last := -1
var move := ""
var ms := 0
var mt := 0.0
var tell := 1.2
var breathe := 1.5
var open_t := 0.0
var flash := 0.0
var hot := {}
var edge := 0.0
var tension := 0.0
var trace: Array = []
var told := {}
var hinted := {}
var close := 0.0                  # the way in, 0..1
var lane: Array = []
var marks: Array = []             # {p, r, t, of}: where a blow has just landed

var head := Vector3(-3000, 0, -600)
var dir := Vector3.RIGHT
var spd := 0.0
var trail := PackedVector3Array()
var rest := 0.0
var line := PackedVector3Array()  # its middle from the snout back, as it is drawn
var fr: Array = []                # Body.frames of it
var stroke := 0.0
var beat := 1.0                   # how hard it beats its tail
var turning := 0.0                # rad/s, smoothed: it leans into it
var coil := 0.0                   # 0 stretched out .. 1 drawn up to charge
var coil_to := 0.0
var roll := 0.0
var roll_to := 0.0
var jaw := 0.0
var jaw_to := 0.0
var tail := Vector3.ZERO          # how far its flukes are swung from where they would be
var tail_to := Vector3.ZERO
var tail_pull := 4.0
var shiver := 0.0
var brow := 0.0                   # how its brow glows as it winds up
var ropes: Array = []             # the lines that trail from it
var rings: Array = []             # its song: {c, r, v, id, gaps}
var chips: Array = []
var flares: Array = []
var puff_t := 0.0
var spawn := 0.0

var held_t := 0.0                 # you hold fire
var load_t := 0.0                 # your guns are ready again in ...
var charge := CHARGE              # and have waited so long
var volley: Array = []            # rounds of it still to go: {t, x, side, dmg, k}
var fired := 0                    # tests

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 70707
	h.wide_of_you = beam() + 14.0
	size_up(d.tier)
	lay(Vector3(-2600, -100, -480), Vector3.RIGHT)
	_shape(0.0)

func size_up(tier: int):
	dps = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 43.0 * sqrt(dps * normal)
	hp = top
	goals = Goals.new(self, SETS, "spent")
	pools = []
	for i in range(SPOTS):
		pools.append(top / SPOTS)

# ----------------------------------------------- what the engine asks of it

func spots() -> int:
	return SPOTS

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_name(_i: int) -> String:
	return "STAR CLUSTER"

func spot_left(i: int) -> float:
	return clampf(float(pools[i]) / maxf(1.0, top / SPOTS), 0.0, 1.0)

func spot_hit(i: int, amt: float):
	wound(i, amt)

func dots() -> Array:
	return range(SPOTS).map(func(i): return spot_left(i))

func on_way() -> bool:
	return stage == "tunnel"

func tender(k: int) -> bool:
	return k == HEAD and _brow_bare() or k >= 0 and k < SPOTS and (goals.down or goals.now().has(k))

func blocks(_at: Vector2) -> bool:
	return false

func back_at() -> Vector2:
	return Vector2(0, 420)

func door() -> Vector2:
	return Vector2.INF

func gone_out(m: Vector2) -> bool:
	return stage == "tunnel" and m.y > 960.0

func bright() -> float:
	return 1.0

## The camera keeps some of it in the picture.
func eye() -> Vector2:
	if stage == "tunnel":
		return Vector2(0, -500)
	if head.z < -300.0:
		return Vector2.INF
	return v2(line[14]).clamp(Vector2(-1000, -700), Vector2(1000, 700))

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

func once_ever(k: String) -> bool:
	if hinted.has(k):
		return false
	hinted[k] = true
	return true

func alive(i: int) -> bool:
	return float(pools[i]) > 0.0

# --------------------------------------------------------------- your ship

func cls() -> String:
	return str(g.db.hull(int(g.S.hull_id)).get("cls", "L"))

func half() -> float:
	return float(HALF.get(cls(), 125.0))

## How much more time a ship this heavy needs to get out of the way: 1 to 1.6.
func slow() -> float:
	return clampf(230.0 / maxf(60.0, float(g.ship.st.top)), 1.0, 1.6)

func beam() -> float:
	return float(BEAM.get(cls(), 46.0))

## The two ends of what of her can be hit: not her last plates, so that lying side on to it isn't a mistake.
func keel() -> Array:
	var f := Vector2.from_angle(float(g.S.facing)) * maxf(half() * 0.72 - beam() * 0.6, 4.0)
	return [me() + f, me() - f]

## Where you aim: the pointer, or the gold cluster you can see, or all of it.
func aim_at() -> Vector2:
	if g.dogfight.face_at != null:
		return (g.dogfight.face_at as Vector2) - h.at
	var best := Vector2.INF
	for s in targets:
		if not s.disabled and ((s.p as Vector2) - h.at).distance_to(me()) < best.distance_to(me()):
			best = (s.p as Vector2) - h.at
	return best if best != Vector2.INF else v2(line[22])

## The way her nose must point to bring her nearer side to bear, or null: you aren't firing.
func helm():
	if stage != "fight" or held_t <= 0.0:
		return null
	var f := float(g.S.facing)
	var a := (aim_at() - me()).angle()
	var off := INF
	for sd in [-1.0, 1.0]:
		var o := wrapf(a + sd * PI / 2 - f, -PI, PI)
		if absf(o) < absf(off):
			off = o
	return f + signf(off) * maxf(0.0, absf(off) - SLACK)

## All her guns on one side, from bow to stern. dmg: what her guns do a second. true: her nose guns stay still.
func battery(dmg: float, _dt: float) -> bool:
	if stage != "fight":
		return false
	held_t = 0.25
	if load_t > 0.0 or not volley.is_empty():
		return true
	var o := wrapf((aim_at() - me()).angle() - float(g.S.facing), -PI, PI)
	if absf(absf(o) - PI / 2) > ARC:
		return true                                      # she is still coming round
	var n := int(GUNS.get(cls(), 6))
	var k := 2.0 if charge >= CHARGE else 1.0
	for i in range(n):
		volley.append({"t": 0.045 * i, "x": lerpf(0.72, -0.72, float(i) / (n - 1)) * half(), "side": signf(o), "dmg": dmg * RELOAD * k / n, "k": k})
	load_t = RELOAD
	charge = 0.0
	fired += 1
	g.S.velocity = (g.S.velocity as Vector2) - Vector2.from_angle(float(g.S.facing) + signf(o) * PI / 2) * 16.0 * k
	d.quake(3.0 * k)
	g.audio.play("sw_capital", g.S.player, 1.0 + k, 1.0 if k < 2.0 else 0.8)
	if k > 1.0:
		g.float_text(g.S.player + Vector2(0, -60), "FULL BROADSIDE", Color("#ffe0a0"))
	return true

func _guns(dt: float):
	held_t = maxf(0.0, held_t - dt)
	load_t = maxf(0.0, load_t - dt)
	if held_t <= 0.0:
		charge = minf(CHARGE, charge + dt)
	else:
		var want = helm()
		if want != null:
			g.S.facing = float(g.S.facing) + clampf(wrapf(float(want) - float(g.S.facing), -PI, PI), -HELP * dt, HELP * dt)
	for i in range(volley.size() - 1, -1, -1):
		var s: Dictionary = volley[i]
		s.t = float(s.t) - dt
		if float(s.t) > 0.0:
			continue
		volley.remove_at(i)
		var f := float(g.S.facing)
		var out := f + float(s.side) * PI / 2
		var from: Vector2 = g.S.player + Vector2.from_angle(f) * float(s.x) + Vector2.from_angle(out) * beam()
		var a := out + clampf(wrapf((aim_at() - me()).angle() - out, -PI, PI), -ARC, ARC)
		var way := Vector2.from_angle(a)
		g.dogfight.spawn(from, way * SHOT_V, SHOT_T, float(s.dmg), 0, "you", 1)
		g.cfx.muzzle(from, way, 0, Color("#ffcf80"), "sw_cannon", 1.5 * float(s.k))
		g.strikes.dust(from + way * 26.0, 15.0 * float(s.k))

# ---------------------------------------------------------------- how it goes

## Puts it down in a straight line behind `at`.
func lay(at: Vector3, way: Vector3):
	head = at
	dir = way.normalized()
	rest = STEP
	trail = PackedVector3Array()
	for i in range(1, POINTS + 4):
		trail.append(at - dir * STEP * i)

## On towards `aim` (a direction), at `speed`, turning no quicker than `turn`.
func swim(dt: float, aim: Vector3, speed: float, turn := 1.5, quick := 700.0):
	aim = aim.normalized() if aim.length() > 0.01 else dir
	var was := v2(dir).angle()
	var a := dir.angle_to(aim)
	if a > 0.001:
		var axis := dir.cross(aim)
		axis = axis.normalized() if axis.length() > 0.001 else Vector3(0, 0, 1)
		dir = dir.rotated(axis, minf(a, turn * dt)).normalized()
	if dt > 0.0:
		turning = lerpf(turning, wrapf(v2(dir).angle() - was, -PI, PI) / dt if absf(dir.z) < 0.8 else 0.0, minf(1.0, dt * 4.0))
	spd = move_toward(spd, speed, quick * dt)
	var go := spd * dt
	while go > 0.0:
		var s := minf(go, STEP * 0.5)
		go -= s
		head += dir * s
		rest += s
		if rest >= STEP:
			trail.insert(0, head - dir * (rest - STEP))
			rest -= STEP
	if trail.size() > POINTS + 4:
		trail.resize(POINTS + 4)

## Towards a place on your plane.
func to_place(q: Vector2) -> Vector3:
	var o := (q - v2(head)).normalized()
	return Vector3(o.x, o.y, clampf(-head.z * 0.004, -0.7, 0.7))

func ahead() -> Vector2:
	var o := v2(dir)
	return o.normalized() if o.length() > 0.05 else Vector2.RIGHT

func _place(u: float) -> Vector3:
	if u < rest:
		return head.lerp(trail[0], u / maxf(rest, 0.01))
	var f := clampf((u - rest) / STEP, 0.0, trail.size() - 1.001)
	var i := int(f)
	return trail[i].lerp(trail[i + 1], f - i)

func _shape(dt: float):
	stroke += dt * (1.6 + spd * 0.0052)
	coil = lerpf(coil, coil_to, minf(1.0, dt * (2.6 if coil_to > coil else 9.0)))
	roll = lerpf(roll, roll_to, minf(1.0, dt * 2.0))
	jaw = lerpf(jaw, jaw_to, minf(1.0, dt * 5.0))
	tail = tail.lerp(tail_to, 1.0 - exp(-dt * tail_pull))
	beat = lerpf(beat, clampf(0.35 + spd / 700.0, 0.35, 1.5) if stage != "dead" else 0.0, minf(1.0, dt * 2.0))
	shiver = maxf(0.0, shiver - dt * 1.6)
	var out := PackedVector3Array()
	var ax := dir
	var side := Vector3(-ahead().y, ahead().x, 0)
	for i in range(POINTS):
		var u := i * STEP
		var f := u / LONG
		var q := _place(u)
		q -= ax * coil * 150.0 * (1.0 - 0.45 * f)                           # drawn back ...
		q.z += coil * (105.0 * sin(clampf(f, 0.0, 1.0) * PI) - 34.0 * (1.0 - smoothstep(0.0, 0.22, f)))      # ... its back up and its brow down
		q.z += beat * 84.0 * pow(f, 1.7) * sin(stroke - f * 3.0)
		q += side * (coil * 60.0 * f * sin(t * 2.4) + shiver * 22.0 * sin(t * 34.0 + f * 5.0))
		q += tail * smoothstep(0.42, 1.0, f) * (0.35 + 0.65 * f)
		out.append(q)
	line = out
	var lean := clampf(turning * 0.38, -0.55, 0.55) + roll
	fr = Body.frames(line, STEP, Vector2(lean, lean * 0.6))

## The way out to your side of it: 1 its w.y side, -1 the other.
func side_of(q: Vector2) -> float:
	return signf((q - v2(line[18])).dot(v2(fr[3][1].y)) + 0.001)

## How near its hide is to your hull at your height: [gap, the place on its middle line, how far back].
func near(a: Vector2, b: Vector2) -> Array:
	var best := [INF, Vector2.ZERO, 0.0]
	for i in range(0, POINTS, 2):
		var q := line[i]
		if absf(q.z) > LEVEL:
			continue
		var s := i * STEP / Body.U
		var gap := Geometry2D.get_closest_point_to_segment(v2(q), a, b).distance_to(v2(q)) - Body.girth(s).x * Body.U * 0.9
		if gap < float(best[0]):
			best = [gap, v2(q), i * STEP]
	return best

# ---------------------------------------------------------------- each step

func step(dt: float):
	t += dt
	mt += dt
	flash = maxf(0.0, flash - dt * 5.0)
	edge = maxf(0.0, edge - dt)
	open_t = maxf(0.0, open_t - dt)
	brow = maxf(0.0, brow - dt * 1.5)
	for k in hot.keys():
		hot[k] = float(hot[k]) - dt * 5.0
		if float(hot[k]) <= 0.0:
			hot.erase(k)
	tension = move_toward(tension, 1.0 if stage == "fight" else 0.45, dt * 0.6)
	d.drag = Vector2.ZERO
	_guns(dt)
	match stage:
		"tunnel":
			_in(dt)
		"fight":
			_fight(dt)
		"dying":
			_dying(dt)
	if d.h != h or d.w != self:
		return                      # (out already: tests have no dark)
	_shape(dt)
	h.go(dt)
	for f in [_wrecks, _song]:
		f.call(dt)
		if d.h != h or d.w != self:
			return
	_loose(dt)
	h.red_at = v2(line[20])
	h.red = lerpf(h.red, 0.30 + 0.5 * brow, minf(1.0, dt * 2.0)) * (0.0 if stage == "dead" else 1.0)
	for i in range(marks.size() - 1, -1, -1):
		marks[i].t = float(marks[i].t) + dt
		if float(marks[i].t) >= float(marks[i].of):
			marks.remove_at(i)
	if stage == "fight":
		_touch()
	_targets()

func light(at: Vector3, r: float, k: float, of := 0.6, col := TEAL):
	flares.append({"p": at, "r": r, "k": k, "t": of, "of": of, "col": col})

func mark_k(m: Dictionary) -> float:
	return clampf(float(m.t) / float(m.of), 0.0, 1.0)

## k: 0, 1 a splinter of its bone, 2 a scrap of a wreck, 3 rock.
func chip(at: Vector3, v: Vector3, s: float, k: int):
	if chips.size() < 60:
		chips.append({"p": at, "v": v, "s": s, "k": k, "t": 0.0, "a": rng.randf() * TAU})

func _loose(dt: float):
	for i in range(chips.size() - 1, -1, -1):
		var c: Dictionary = chips[i]
		c.t = float(c.t) + dt
		c.v = (c.v as Vector3) * (1.0 - 0.7 * dt)
		c.p = (c.p as Vector3) + (c.v as Vector3) * dt
		if float(c.t) > 2.4:
			chips.remove_at(i)
	for i in range(flares.size() - 1, -1, -1):
		flares[i].t = float(flares[i].t) - dt
		if float(flares[i].t) <= 0.0:
			flares.remove_at(i)
	# the lines whalers left in it run out behind
	while ropes.size() < Body.LINES:
		var a := Body.ring(fr, ropes.size())
		var L := PackedVector3Array()
		for i in range(12):
			L.append(a - dir * 27.0 * i)
		ropes.append(L)
	for k in range(ropes.size()):
		var L: PackedVector3Array = ropes[k]
		L[0] = Body.ring(fr, k)
		for i in range(1, L.size()):
			var o := L[i] - L[i - 1] - Vector3(0, 0, 14.0 * dt)
			L[i] = L[i - 1] + (o.normalized() if o.length() > 0.1 else -dir) * 27.0
		ropes[k] = L

# ---------------------------------------------------------- wrecks and song

## The wrecks level with you: drifting, thrown, and broken.
func _wrecks(dt: float):
	if stage != "fight":
		return
	spawn -= dt
	if h.stones.size() < 2 and spawn <= 0.0:
		spawn = 5.0
		var x := rng.randf_range(300, 900) * (1.0 if rng.randf() < 0.5 else -1.0)
		var s: Dictionary = h.wreck(Vector2(x, -1250), Vector2(-x * 0.03, 120))
		s.stop = rng.randf_range(-260, 330)
		h.stones.append(s)
	for i in range(h.stones.size() - 1, -1, -1):
		var s: Dictionary = h.stones[i]
		if s.has("id"):
			s.t = float(s.t) + dt
			var K := keel()
			var at := Geometry2D.get_closest_point_to_segment(s.p, K[0], K[1])
			if at.distance_to(s.p) < float(s.r) * 0.8 + beam():
				var from: Vector2 = s.p
				break_up(i)
				d.blow(0.22, from, str(s.id), (me() - from).normalized() * 380.0)
				return
			if float(s.t) > 1.7 or (s.p as Vector2).length() > 1900.0:
				d.passed(str(s.id))
				break_up(i)
			continue
		if s.has("stop") and s.p.y > float(s.stop):
			s.v = (s.v as Vector2).move_toward(Vector2.ZERO, 60.0 * dt)
		# its flank pushes them aside
		var n := near(s.p, s.p)
		if float(n[0]) < float(s.r) * 0.7 and not move in ["ram", "gore", "butt"]:
			s.p = (s.p as Vector2) + ((s.p as Vector2) - (n[1] as Vector2)).normalized() * minf(200.0 * dt, float(s.r) * 0.7 - float(n[0]))

func break_up(i: int):
	var s: Dictionary = h.stones[i]
	h.stones.remove_at(i)
	d.burst(s.p, 110.0)
	g.blasts.add((s.p as Vector2) + h.at, 80.0)
	g.audio.play("break_big", h.at + (s.p as Vector2), 3.0, 0.7)
	for k in range(16):
		chip(v3(s.p), Vector3(rng.randf_range(-420, 420), rng.randf_range(-420, 420), rng.randf_range(-120, 260)), rng.randf_range(0.8, 2.2), 2)

func _song(dt: float):
	for i in range(rings.size() - 1, -1, -1):
		var s: Dictionary = rings[i]
		s.r = float(s.r) + float(s.v) * dt
		if stage == "fight":
			var K := keel()
			for q in [K[0], me(), K[1]]:
				var o: Vector2 = (q as Vector2) - (s.c as Vector2)
				if absf(o.length() - float(s.r)) < 24.0 and not _gap(s, o.angle()):
					d.blow(0.17, s.c, str(s.id), o.normalized() * 420.0)
					if rings.size() <= i:
						return
					break
		if float(s.r) > 1900.0:
			d.passed(str(s.id))
			rings.remove_at(i)

func _gap(s: Dictionary, a: float) -> bool:
	return (s.gaps as Array).any(func(k): return absf(angle_difference(float(k), a)) < 0.40)

# ------------------------------------------------------------- the way in

## Up through the whalers it has met, while it goes by under you.
func _in(dt: float):
	close = minf(1.0, close + dt / 19.0)
	h.far = minf(0.99, close)
	spawn -= dt
	if spawn <= 0.0 and close < 0.80:
		spawn = 1.5
		var n := int(told.get("n", 0))
		told["n"] = n + 1
		var x := clampf(me().x + rng.randf_range(-160, 160), -900, 900) if n % 2 == 0 else rng.randf_range(-1000, 1000)
		h.stones.append(h.wreck(Vector2(x, -1300), Vector2(rng.randf_range(-20, 20), 300)))
	h.stones = h.stones.filter(func(s): return (s.p as Vector2).y < 1250.0)
	if close > 0.16 and once("by"):
		lay(Vector3(-1500, -260, -470), Vector3(1, 0.10, 0.02))
		d.growl()
	if close > 0.30 and once("see"):
		d.hint("All of them are holed from the side")
	if close > 0.56 and once("by2"):
		lay(Vector3(1650, 420, -330), Vector3(-1, -0.34, 0.03))
		d.roar(0.7)
	if close > 0.62 and once("see2"):
		d.hint("Nose guns won't do. Give it your side")
	swim(dt, dir, 620.0)
	if close >= 1.0:
		size_up(d.tier)
		begin()

func begin():
	stage = "fight"
	close = 1.0
	h.far = 1.0
	h.stones = [h.wreck(Vector2(-560, 90), Vector2.ZERO, 0), h.wreck(Vector2(610, -120), Vector2.ZERO, 1)]
	lay(Vector3(-1750, -520, -160), Vector3(1, 0.05, 0.1))
	spd = 700.0
	move = "arrive"
	ms = 0
	mt = 0.0
	told = {}
	d.drag = Vector2.ZERO
	if not g.smoke:
		g.zoom_target = 0.62

# ------------------------------------------------------------------ the fight

func phase() -> int:
	return 0 if left() > 4 else 1 if left() > 2 else 2

func _fight(dt: float):
	if move == "":
		breathe -= dt
		_cruise(dt)
		if breathe <= 0.0:
			_next()
		return
	call("_m_" + move, dt)

## Round you, out of your way.
func _cruise(dt: float, speed := 430.0):
	var o := v2(head) - me()
	var tan_ := o.orthogonal().normalized()
	if tan_.dot(ahead()) < 0.0:
		tan_ = -tan_
	var want := tan_ + o.normalized() * clampf((640.0 - o.length()) / 300.0, -1.0, 1.0)
	if absf(head.x) > RUN.x or absf(head.y) > RUN.y:
		want = -v2(head).normalized()
	swim(dt, Vector3(want.x, want.y, clampf(-head.z * 0.004, -0.7, 0.7)), speed, 1.5)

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
	start(m, 1.45 - 0.10 * p)

func start(what: String, warn := 1.2):
	move = what
	tell = warn * slow()
	ms = 0
	mt = 0.0
	told = {}
	d.landed = {}
	trace.append(what)
	if HINTS.has(what) and once_ever(what):
		d.hint(HINTS[what])

func to_ms(k: int):
	ms = k
	mt = 0.0

func done(wait := 0.4):
	move = ""
	lane = []
	breathe = wait
	open_t = 0.0
	goals.up()
	coil_to = 0.0
	roll_to = 0.0
	jaw_to = 0.0
	tail_to = Vector3.ZERO
	tail_pull = 4.0
	d.landed = {}

## Back to the beginning of an order: you were put down.
func again():
	seq = []
	si = 0
	last = -1
	rings = []
	marks = []
	for s in h.stones:
		if s.has("id"):
			s.erase("id")
			s.v = Vector2.ZERO
	lay(Vector3(-1500, -620, 0), Vector3(1, 0, 0))
	spd = 400.0
	done(1.6)

## In along the top of the place, and round to look at you.
func _m_arrive(dt: float):
	if ms == 0:
		swim(dt, to_place(me() + Vector2(-200, -430)), 560.0, 1.3)
		if head.x > -520.0 or mt > 3.5:
			d.title(NAME)
			d.roar(1.4)
			g.audio.play("hill_call", h.at + v2(head), 0.0, 0.5)
			d.quake(9.0)
			to_ms(1)
	else:
		swim(dt, to_place(me() + Vector2(0, -430)), 170.0, 0.9)
		jaw_to = 1.0 if mt < 1.4 else 0.0
		if mt > 2.0:
			d.hint("Hold fire: your ship turns her side to it, and every gun goes off", "side")
			done(0.2)

## A stage lost: bone comes off its brow, and it shakes.
func _m_reel(dt: float):
	swim(dt, to_place(v2(head) + ahead() * 200.0), 240.0, 0.6)
	jaw_to = 0.8 if mt < 1.0 else 0.0
	roll_to = 0.35 * sin(mt * 5.0)
	if once("crack"):
		shiver = 1.4
		var at := Body.spot(fr, -20, 0, 20)
		for i in range(18):
			chip(at + Vector3(rng.randf_range(-60, 60), rng.randf_range(-60, 60), rng.randf_range(-40, 60)), dir * rng.randf_range(20, 340) + Vector3(rng.randf_range(-260, 260), rng.randf_range(-260, 260), rng.randf_range(-60, 240)), rng.randf_range(0.8, 1.7), i % 2)
		light(at, 600.0, 1.4, 0.8)
		g.audio.play("break_big", h.at + v2(at), 4.0, 0.6)
	if mt > 1.9:
		done(0.2)

# its charge ------------------------------------------------------------------

func _brow_bare() -> bool:
	return p > 0 and stage == "fight" and ms == 1 and move in ["ram", "gore"]

func _m_ram(dt: float):
	_charge(dt, 1)

func _m_gore(dt: float):
	_charge(dt, 3)

## Round to face you, drawn up with its brow down, and then straight on.
func _charge(dt: float, times: int):
	var m := me()
	var o := m - v2(head)
	var n := int(told.get("n", 0))
	match ms:
		0:
			var off := ahead().angle_to(o)
			if o.length() < 640.0 and absf(off) > 0.5 or told.has("out"):
				# too near to turn: out, and round
				if not told.has("out"):
					told["out"] = true
				swim(dt, to_place(v2(head) - o.normalized() * 300.0 + ahead() * 260.0), 760.0, 1.7, 1100.0)
				if o.length() > 760.0 or absf(head.x) > RUN.x or absf(head.y) > RUN.y:
					told.erase("out")
			else:
				swim(dt, to_place(m), 430.0, 2.1 + 0.2 * p, 900.0)
				if absf(off) < 0.14 and o.length() > 420.0 or mt > 6.5:
					d.growl()
					g.audio.play("rock_creak", h.at + v2(head), 4.0, 0.5)
					told["brow"] = 0.0
					to_ms(1)
		1:                                               # the wind-up
			var warn := tell * (1.0 if n == 0 else 0.74)
			coil_to = 1.0
			jaw_to = 0.25
			brow = minf(1.0, mt / warn)
			swim(dt, to_place(m + (g.S.velocity as Vector2) * 0.12) if mt < warn - 0.42 else dir, 0.0, 1.5, 1000.0)
			d.rumble(1.2)
			if fposmod(mt, 0.2) < dt:
				chip(Body.spot(fr, 30, rng.randf_range(-60, 60), -20), -dir * 200.0 + Vector3(rng.randf_range(-90, 90), rng.randf_range(-90, 90), -40), 0.5, 3)
			if mt > warn:
				dir = v3(ahead())
				told["far"] = clampf(o.length() + 720.0, 1100.0, 1900.0)
				told["went"] = 0.0
				told["from"] = v2(head)
				d.roar(1.1)
				d.landed.erase("ram%d" % n)
				spd = 500.0
				to_ms(2)
		2:                                               # straight on
			coil_to = 0.0
			jaw_to = 0.0
			swim(dt, dir, RUSH / slow(), 0.0, 5200.0)
			told.went = float(told.went) + spd * dt
			lane = [told.from, v2(head), 1.0]
			d.rumble(2.2)
			for i in range(h.stones.size() - 1, -1, -1):
				var s: Dictionary = h.stones[i]
				if (s.p as Vector2).distance_to(v2(head) + ahead() * 40.0) < float(s.r) * 0.8 + 95.0:
					break_up(i)
					d.slam(v2(head))
					d.hint("It ran into that wreck. Now, while it is dazed", "wreck")
					d.passed("ram%d" % n)
					start("dazed")
					return
			var K := keel()
			var q := near(K[0], K[1])
			if float(q[0]) < beam() * 0.7 and float(q[2]) < 330.0:
				var out: Vector2 = (m - v2(head)).normalized()
				if d.blow(0.30, v2(head), "ram%d" % n, ahead() * 520.0 + out * 260.0):
					d.slam(v2(head) + ahead() * 60.0)
					if move == "" or d.over != "":
						return
			if float(told.went) > float(told.far):
				d.passed("ram%d" % n)
				lane = []
				to_ms(3)
		3:                                               # it runs out, and round
			swim(dt, to_place(m), 460.0, 0.9, 1500.0)
			if mt > (0.35 if n + 1 < times else 0.9):
				told["n"] = n + 1
				if n + 1 < times:
					told.erase("out")
					to_ms(0)
				else:
					done(0.2)

## It hit something harder than you.
func _m_dazed(dt: float):
	if ms == 0:
		lane = []
		coil_to = 0.0
		spd = 60.0
		shiver = 1.6
		open_t = goals.open(3.8)
		for i in range(8):
			chip(Body.spot(fr, -30, rng.randf_range(-50, 50), 10), Vector3(rng.randf_range(-300, 300), rng.randf_range(-300, 300), rng.randf_range(0, 240)), 1.0, i % 2)
		g.audio.play("hill_call", h.at + v2(head), -2.0, 0.42)
		to_ms(1)
	elif ms == 1:
		_adrift(dt)
		if open_t <= 0.0:
			to_ms(2)
	elif mt > 0.4:
		done(0.4)

## Lying open: slow, leaning over, the clusters bright.
func _adrift(dt: float):
	swim(dt, Vector3(dir.x, dir.y, clampf(-head.z * 0.004, -0.5, 0.5)), 80.0, 0.25, 500.0)
	jaw_to = 0.45 + 0.35 * sin(mt * 4.0)
	roll_to = 0.95 * float(told.get("lean", 1.0)) if goals.down else 0.22 * sin(mt * 1.7)
	tail_to = Vector3(0, 0, -60)
	puff_t -= dt
	if puff_t <= 0.0:
		puff_t = 0.9
		var at := Body.spot(fr, 60, 0, 70)
		g.strikes.dust(v2(at) + h.at, 60.0)
		light(at, 260.0, 0.6, 0.5)

# its tail ----------------------------------------------------------------------

## Past you, and then its flukes come over.
func _m_slap(dt: float):
	var m := me()
	var o := m - v2(head)
	match ms:
		0:
			var sd := signf(ahead().cross(o) + 0.01)
			var by := m - ahead().orthogonal() * sd * -1.0 * -400.0
			var u := -o.dot(ahead())                       # how far past you it is
			if u < 0.0:
				swim(dt, to_place(by + ahead() * 300.0), 620.0, 1.6, 900.0)
			else:
				swim(dt, v3(ahead()) + Vector3(0, 0, clampf(-head.z * 0.004, -0.5, 0.5)), 560.0, 1.0)
			if u > 560.0 and u < 1350.0 and o.length() < 1500.0 or mt > 5.0:
				d.growl()
				to_ms(1)
		1:                                               # up it goes
			var end := _place(LONG - STEP)
			var warn := tell * (1.0 if int(told.get("n", 0)) == 0 else 0.75)
			swim(dt, Vector3(dir.x, dir.y, clampf(-head.z * 0.004, -0.5, 0.5)), 90.0, 0.4, 900.0)
			if mt < warn * 0.55:
				told["at"] = m + (g.S.velocity as Vector2) * 0.25
			var reach := ((told.at as Vector2) - v2(end)).limit_length(620.0)
			told["hit"] = v2(end) + reach
			tail_pull = 3.6
			tail_to = v3(reach * 0.55, 330.0)
			if fposmod(mt, 0.25) < dt:
				light(line[POINTS - 4], 220.0, 0.5, 0.4)
			if mt > warn:
				g.audio.play("warp", h.at + v2(end), 3.0, 0.5)
				told["over"] = reach
				to_ms(2)
		2:                                               # and down
			swim(dt, dir, 60.0, 0.0)
			tail_pull = 20.0
			tail_to = v3(told.over, -30.0)
			if mt > 0.20:
				var at: Vector2 = told.hit
				var n := int(told.get("n", 0))
				told["n"] = n + 1
				marks.append({"p": at, "r": 180.0, "t": 0.3, "of": 0.34})
				d.slam_at(at)
				d.burst(at, 190.0)
				for i in range(12):
					chip(v3(at), Vector3(cos(i * 0.52) * 360.0, sin(i * 0.52) * 360.0, 60), 0.7, 3)
				var K := keel()
				if Geometry2D.get_closest_point_to_segment(at, K[0], K[1]).distance_to(at) < 180.0:
					d.blow(0.24, at, "slap%d" % n, (m - at).normalized() * 480.0)
					if move != "slap":
						return
				d.passed("slap%d" % n)
				to_ms(3)
		3:
			swim(dt, dir, 240.0, 0.0)
			tail_pull = 5.0
			if mt > 0.35:
				tail_to = Vector3.ZERO
			if mt > 0.5 and int(told.n) < 1 + mini(p, 1) and o.length() < 1500.0:
				to_ms(1)
			elif mt > 0.75:
				done(0.2)

# its song ----------------------------------------------------------------------

func _m_song(dt: float):
	var n := 3 + p
	if ms == 0:
		var at := Vector2(-260.0 * signf(ahead().x + 0.01), -420)
		swim(dt, to_place(at), 640.0, 1.8, 900.0)
		if v2(head).distance_to(at) < 260.0 or mt > 5.0:
			to_ms(1)
	elif ms == 1:
		var k := int(told.get("n", 0))
		swim(dt, Vector3(signf(ahead().x + 0.01), 0.12, clampf(-head.z * 0.004, -0.5, 0.5)), 90.0, 0.8, 800.0)
		coil_to = 0.45
		jaw_to = 0.0 if mt < tell * 0.45 else 1.0
		if mt < tell * 0.6:
			brow = minf(0.7, mt / tell)
		if mt > (tell if k == 0 else 1.30 - 0.07 * p):
			told["n"] = k + 1
			coil_to = -0.10
			var c := v2(Body.spot(fr, 10, 0, 0))
			var a := (me() - c).angle() + rng.randf_range(0.22, 0.50) * (1.0 if k % 2 == 0 else -1.0)
			rings.append({"c": c, "r": 110.0, "v": (330.0 + 25.0 * p) / slow(), "id": "song%d" % k, "gaps": [a, a + 2.3, a - 2.0]})
			g.audio.play("hill_call", h.at + c, 2.0, 0.55 + 0.09 * (k % 3))
			d.quake(5.0)
			light(v3(c), 620.0, 1.2, 0.7)
			to_ms(1 if k + 1 < n else 2)
	elif mt > 1.4:
		done(0.2)

# from under you ------------------------------------------------------------------

func _m_breach(dt: float):
	var m := me()
	match ms:
		0:                                               # down
			swim(dt, Vector3(dir.x * 0.6, dir.y * 0.6, -1.0), 860.0, 1.7, 900.0)
			if line[POINTS - 1].z < -420.0 or mt > 2.6:
				told["at"] = m
				lay(Vector3(m.x, m.y - 300.0, -1500), Vector3(0, 0, 1))
				to_ms(1)
		1:                                               # under you
			told.at = (told.at as Vector2).lerp(m + (g.S.velocity as Vector2) * 0.35, minf(1.0, dt * 5.0))
			d.rumble(0.8 + mt)
			if mt > tell * 0.8:
				d.growl()
				var out := -(told.at as Vector2)
				told["fall"] = out.normalized() if out.length() > 160.0 else Vector2(signf(out.x + 0.01), 0)
				lay(v3(told.at, -880.0), Vector3(0, 0, 1))
				spd = 300.0
				to_ms(2)
		2:                                               # it comes: you see it now
			d.rumble(2.4)
			swim(dt, Vector3(0, 0, 1), 1500.0, 0.0, 1500.0)
			jaw_to = 0.0
			if fposmod(mt, 0.07) < dt:
				chip(v3((told.at as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20, 180), -80), Vector3(0, 0, rng.randf_range(160, 460)), 0.6, 3)
			if head.z > -70.0:
				d.slam_at(told.at)
				d.burst(told.at, 200.0)
				d.roar(1.3)
				marks.append({"p": told.at, "r": 175.0, "t": 0.3, "of": 0.34})
				g.blasts.shock((told.at as Vector2) + h.at, 520.0, 0.9, TEAL)
				to_ms(3)
		3:                                               # out, over, and down on its side
			var f: Vector2 = told.fall
			swim(dt, Vector3(f.x, f.y, 1.4 if mt < 0.30 else clampf(-0.35 - head.z * 0.0016, -0.9, 0.0) if head.z > 60.0 else 0.0), 1250.0 if mt < 0.5 else 760.0, 2.3, 1200.0)
			jaw_to = 0.0
			var K := keel()
			var q := near(K[0], K[1])
			if float(q[0]) < beam() * 0.5 and (q[1] as Vector2).distance_to(told.at) < 260.0:
				d.blow(0.28, told.at, "breach", (m - (told.at as Vector2) + Vector2(1, 0)).normalized() * 560.0)
				if move != "breach":
					return
			if mt > 1.2 and head.z < 70.0 or mt > 3.4:
				d.passed("breach")
				d.quake(10.0)
				d.burst(v2(head), 160.0)
				shiver = 0.6
				done(0.15)

# what it throws ------------------------------------------------------------------

func _m_butt(dt: float):
	var m := me()
	if not told.has("w"):
		var L: Array = h.stones.filter(func(s): return not s.has("id"))
		if L.is_empty():
			start("ram", tell)
			return
		L.sort_custom(func(a, b): return (a.p as Vector2).distance_to(v2(head)) < (b.p as Vector2).distance_to(v2(head)))
		told["w"] = L[0]
	var s: Dictionary = told.w
	if not h.stones.has(s):
		done(0.1)
		return
	var from: Vector2 = ((s.p as Vector2) - m).normalized()
	match ms:
		0:                                               # in behind it
			var at := (s.p as Vector2) + from * 520.0
			var lined := absf(ahead().angle_to((s.p as Vector2) - v2(head)))
			if told.has("there"):
				swim(dt, to_place(s.p), 330.0, 2.4, 900.0)
				if lined < 0.16 or mt > 6.0:
					d.growl()
					to_ms(1)
			else:
				swim(dt, to_place(at), 680.0, 1.9, 900.0)
				if v2(head).distance_to(at) < 190.0 or mt > 4.0:
					told["there"] = true
		1:
			coil_to = 0.8
			brow = minf(1.0, mt / 0.7)
			swim(dt, to_place(s.p), 0.0, 1.6, 1000.0)
			if mt > tell * 0.7:
				spd = 400.0
				to_ms(2)
		2:
			coil_to = 0.0
			swim(dt, to_place(s.p), 1300.0, 3.0, 5000.0)
			if v2(head).distance_to(s.p) < float(s.r) * 0.7 + 90.0:
				s.v = ((m + (g.S.velocity as Vector2) * 0.4) - (s.p as Vector2)).normalized() * (660.0 + 50.0 * p) / slow()
				s.spin = 4.0
				s.t = 0.0
				s.id = "butt"
				s.erase("stop")
				d.slam(v2(head) + ahead() * 70.0)
				spd = 200.0
				to_ms(3)
			elif mt > 1.6:
				to_ms(3)
		3:
			swim(dt, dir, 260.0, 0.0)
			if mt > 1.0:
				done(0.2)

# its opening ----------------------------------------------------------------------

## Alongside you, out of breath.
func _m_spent(dt: float):
	var m := me()
	if ms == 0:
		var o := v2(head) - m
		var tan_ := o.orthogonal().normalized()
		if tan_.dot(ahead()) < 0.0:
			tan_ = -tan_
		var want := tan_ + o.normalized() * clampf((430.0 - o.length()) / 200.0, -1.2, 1.2)
		swim(dt, Vector3(want.x, want.y, clampf(-head.z * 0.004, -0.6, 0.6)), 560.0 if o.length() > 620.0 else 330.0, 2.0, 700.0)
		if absf(o.length() - 430.0) < 150.0 and absf(tan_.dot(ahead())) > 0.8 and o.dot(ahead()) > 60.0 or mt > (1.4 if goals.owed else 4.0):
			told["lean"] = -side_of(m)
			open_t = goals.open(4.6 - 0.2 * p)
			g.audio.play("hill_call", h.at + v2(head), -4.0, 0.38)
			if goals.down:
				d.roar(0.9)
				shiver = 1.2
			to_ms(1)
	elif ms == 1:
		_adrift(dt)
		if open_t <= 0.0:
			roll_to = 0.0
			to_ms(2)
	elif mt > 0.35:
		done(0.35)

# ------------------------------------------------------- it against you, you against it

## Its flank pushes you off.
func _touch():
	if d.gone():
		return
	var K := keel()
	var q := near(K[0], K[1])
	var deep := beam() * 0.6 - float(q[0])
	if deep <= 0.0:
		return
	var n := (me() - (q[1] as Vector2)).normalized()
	if not d.landed.has("rub"):
		d.landed["rub"] = true
		d.hurt(0.02, (q[1] as Vector2) + h.at)
	d.shove(n * minf(deep, 14.0), n)

## Which part of it a round at `at` meets: -2 none, a cluster, SPOTS for its hide, HEAD for its brow.
func struck(at: Vector2) -> int:
	if stage in ["tunnel", "dead"] or line.is_empty():
		return -2
	for i in range(0, POINTS, 2):
		var q := line[i]
		if absf(q.z) > LEVEL + 40.0:
			continue
		var s := i * STEP / Body.U
		if v2(q).distance_to(at) > maxf(Body.girth(s).x * Body.U, 40.0):
			continue
		if s < 48.0:
			return HEAD
		var on := v2(q)
		var j := i
		for k in range(maxi(0, i - 4), mini(POINTS, i + 8)):     # the place on it nearest to where it hit
			if v2(line[k]).distance_to(at) < on.distance_to(at):
				on = v2(line[k])
				j = k
		s = j * STEP / Body.U
		var sd := 0 if (at - on).dot(v2(Body.way(fr, s).y)) > 0.0 else 3
		for k in range(3):
			if absf(s - (Body.VEINS[k][1] as Vector3).x) < 62.0 and alive(k + sd):
				return k + sd
		return SPOTS
	return -2

func shot(i: int, amt: float):
	if stage != "fight":
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	if goals.down:                                   # it lies there: anywhere will do
		for c in range(SPOTS):
			if alive(c):
				wound(c, amt)
				return
	if i == HEAD:
		flash = maxf(flash, 0.12)
		if _brow_bare():
			told["brow"] = float(told.get("brow", 0.0)) + amt
			brow = 1.0
			if float(told.brow) > dps * BROW:
				d.say("TURNED ASIDE", v2(head))
				d.slam(v2(head))
				d.passed("ram%d" % int(told.get("n", 0)))
				start("dazed")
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
	hot[c] = 0.7
	flash = maxf(flash, 0.06)
	pools[c] = float(pools[c]) - amt
	if float(pools[c]) <= 0.5:
		pools[c] = 0.0
		_burst(c)
	hp = 0.0
	for k in pools:
		hp += float(k)
	if left() == 0:
		_die()

## A cluster goes dark.
func _burst(c: int):
	flash = 1.0
	shiver = 1.0
	var at := Body.vein(fr, c)
	var out := Body.vein_out(fr, c)
	for k in range(18):
		g.fx_spark(v2(at) + h.at + Vector2.from_angle(k * 2.4) * (10.0 + k * 3.0), Body.STARS, 9.0)
	g.blasts.add(v2(at) + h.at, 60.0)
	g.blasts.shock(v2(at) + h.at, 320.0, 0.7, Body.STARS)
	light(at, 700.0, 2.0, 0.9)
	for i in range(8):
		chip(at, out * rng.randf_range(120, 380) + Vector3(rng.randf_range(-160, 160), rng.randf_range(-160, 160), 60), rng.randf_range(0.6, 1.1), i % 2)
	d.quake(10.0)
	d.roar(0.9)
	g.audio.play("hill_call", h.at + v2(at), 3.0, 0.7)
	if left() > 0:
		d.say("STARS OUT", v2(at))
		if goals.now().size() == 1 and once_ever("other"):
			d.hint("That side is dark. The other gold stars are on its far side", "far")
	goals.broke(c)

func spot_at(i: int) -> Vector2:
	return v2(Body.vein(fr, i))

func _targets():
	var off: Vector2 = h.at + Vector2(0, 30000)
	var now: Array = goals.now()
	for c in range(targets.size()):
		var s: Dictionary = targets[c]
		var ok: bool = stage == "fight" and alive(c) and (now.has(c) or goals.down)
		if ok:
			var at := Body.vein(fr, c)
			ok = absf(at.z) < LEVEL + 60.0 and (me() - v2(at)).dot(v2(Body.vein_out(fr, c))) > 0.0
		s.disabled = not ok
		s.p = spot_at(c) + h.at if ok else off
		s.hp = maxf(1.0, float(pools[c]) if ok else 1.0)

# ------------------------------------------------------------------- the end

func _die():
	stage = "dying"
	ms = 0
	mt = 0.0
	told = {}
	rings = []
	marks = []
	lane = []
	volley = []
	open_t = 0.0
	goals.up()
	coil_to = 0.0
	d.drag = Vector2.ZERO
	d.roar(1.6)
	d.quake(14.0)
	told["lean"] = -side_of(me())

## One more call, and then it leans over and goes down among those it broke.
func _dying(dt: float):
	d.safe_t = maxf(d.safe_t, 0.5)
	var u := smoothstep(1.6, 6.0, mt)
	swim(dt, Vector3(ahead().x, ahead().y, -0.42 * u), 190.0 - 60.0 * u, 0.35, 400.0)
	jaw_to = 1.0 if mt < 1.6 else 0.35
	roll_to = 1.25 * float(told.lean) * smoothstep(1.0, 4.6, mt)
	tail_to = Vector3(0, 0, -120.0 * u)
	if mt > 0.3 and once("call"):
		g.audio.play("hill_call", h.at + v2(head), 4.0, 0.4)
		shiver = 1.2
	if fposmod(mt, 0.35) < dt and mt < 4.5:
		var at := Body.vein(fr, rng.randi() % SPOTS)
		light(at, 300.0, 0.7 * (1.0 - u), 0.5)
		g.strikes.dust(v2(at) + h.at, 40.0)
	if mt > 3.6 and once("low"):
		g.audio.play("hill_call", h.at + v2(head), 0.0, 0.3)
		d.hint("It goes down among the ships it broke")
	if mt > 7.0:
		stage = "dead"
		d.won()

# --------------------------------------------------------------------- drawing

func draw(v, under: bool):
	if under:
		h.draw_motes(v)
		return
	if stage == "tunnel" and close < 0.16:
		return
	if move == "breach" and ms == 1:
		return
	var c := v3(h.at)
	var gold: Dictionary = goals.gild()
	var veins: Array = []
	for i in range(SPOTS):
		veins.append({"on": alive(i) and stage != "dead", "gild": float(gold.get(int(CLUSTERS[i]), 0.0)) if stage == "fight" else 0.0, "hot": maxf(float(hot.get(i, 0.0)), 0.35 * coil if alive(i) else 0.0)})
	var f := fr.map(func(k): return [(k[0] as Vector3) + c, k[1]])
	var lines := ropes.map(func(L):
		var o := PackedVector3Array()
		for q in L:
			o.append(q + c)
		return o)
	var row := 0.30 * sin(stroke * 0.5) * beat
	Body.draw(v, f, {"jaw": jaw, "ram": p, "veins": veins, "flash": flash * 0.35, "brow": brow * 0.30, "fins": [row + 0.25 * coil - turning * 0.35, row + 0.25 * coil + turning * 0.35],
		"sweep": clampf((spd - 500.0) / 900.0, 0.0, 0.75), "tail": clampf(-0.35 * beat * cos(stroke - 3.0) + tail.z * 0.0022, -0.8, 0.9), "curl": 0.0, "lines": lines})

func draw_rest(v):
	var c := v3(h.at)
	for s in h.stones:
		Eater.hulk(v, s, v3(s.p) + c)
	for s in rings:
		_wave(v, s, c)
	for k in chips:
		var x := float(k.a) + float(k.t) * 5.0
		var s := float(k.s) * minf(1.0, (2.4 - float(k.t)) * 1.5)
		var what: String = [Body.N + "bit_0", Body.N + "bit_1", "vx_wreck_chunk_%d" % (int(float(k.a) * 10.0) % 2), Body.N + "rock_%d" % (int(float(k.a) * 10.0) % 3)][int(k.k)]
		v.put_limb(what, (k.p as Vector3) + c, Limbs.aim(Vector3(cos(x), sin(x), sin(x * 1.3))), Vector3(0, 0, 4), s * (0.45 if int(k.k) == 3 else 0.9))

## Its song, seen by the loose stone it carries along.
func _wave(v, s: Dictionary, c: Vector3):
	var r := float(s.r)
	var n := clampi(int(r * TAU / 92.0), 10, 60)
	for i in range(n):
		var a := i * TAU / n + r * 0.0003
		var at := (s.c as Vector2) + Vector2.from_angle(a) * r
		if _gap(s, a) or absf(at.x) > 1500.0 or absf(at.y) > 1100.0:
			continue
		var x := a * 5.0 + r * 0.02
		v.put_limb(Body.N + "rock_%d" % (i % 3), v3(at, 12.0 + 22.0 * sin(i * 2.4 + r * 0.03)) + c, Limbs.aim(Vector3(cos(x), sin(x), 0.5)), Vector3(0, 0, 14), 0.24 + 0.10 * sin(i * 1.9))

func lamps(v):
	for f in flares:
		var u := float(f.t) / float(f.of)
		h.lamp(f.p, float(f.r), f.col, float(f.k) * u)
		if v != null:
			v.add_light(v2(f.p) + h.at, maxf((f.p as Vector3).z, 0.0) + 60.0, float(f.r) * 0.8, f.col, 0.7 * float(f.k) * u)
	if move == "breach" and ms in [1, 2]:                # what you see of it from above
		var k := clampf(mt / 0.8, 0.2, 1.0) if ms == 1 else 1.0
		h.lamp(v3(told.at, -100), 420.0 + (260.0 * mt if ms == 2 else 0.0), TEAL, 1.1 * k)
		h.lamp(v3(told.at, -60), 190.0, Color(0.7, 1.0, 0.95), 1.0 * k)
	if fr.is_empty() or stage == "dead" or stage == "tunnel" and close < 0.16:
		return
	for i in range(SPOTS):
		if not alive(i):
			continue
		var at := Body.vein(fr, i) + Body.vein_out(fr, i) * 34.0
		var col := Color(1.0, 0.78, 0.30) if stage == "fight" and (goals.now().has(i) or goals.down) else Body.STARS
		h.lamp(at, 300.0, col, 0.5 + 0.3 * coil)
		if v != null:
			v.add_light(v2(at) + h.at, at.z + 20.0, 170.0, col, 0.7 + 0.6 * coil)
	if v != null and brow > 0.05:
		var at := Body.spot(fr, -50, 0, -10)
		v.add_light(v2(at) + h.at, at.z + 40.0, 260.0, TEAL, 1.2 * brow)
		h.lamp(at, 360.0, TEAL, 0.9 * brow)

func draw_flat(ci: CanvasItem):
	var df = g.dogfight
	for i in range(df.b_pos.size()):                     # her heavy rounds, each with its tail
		if df.b_own[i] == 0 and df.b_kind[i] == 1:
			var a: Vector2 = df.b_pos[i]
			var way: Vector2 = (df.b_vel[i] as Vector2).normalized()
			ci.draw_line(a - way * 62.0, a, Color(1.0, 0.52, 0.16, 0.28), 17.0)
			ci.draw_line(a - way * 46.0, a, Color(1.0, 0.70, 0.28, 0.80), 9.0)
			ci.draw_line(a - way * 26.0, a + way * 5.0, Color(1.0, 0.97, 0.82), 5.0)
	for s in rings:
		var r := float(s.r)
		var c: Vector2 = (s.c as Vector2) + h.at
		var cuts: Array = (s.gaps as Array).map(func(k): return fposmod(float(k), TAU))
		cuts.sort()
		for i in range(cuts.size()):
			var a := float(cuts[i]) + 0.40
			var b := float(cuts[(i + 1) % cuts.size()]) - 0.40 + (TAU if i + 1 == cuts.size() else 0.0)
			if b <= a:
				continue
			var n := maxi(8, int((b - a) * r / 40.0))
			for k in range(4):
				ci.draw_arc(c, maxf(4.0, r - k * 15.0), a + 0.02 * k, b - 0.02 * k, n, Color(TEAL.lightened(0.45 - 0.12 * k), (0.62 - 0.15 * k) * clampf(2.2 - r / 900.0, 0.35, 1.0)), 9.0 - k)

# ---------------------------------------------------------- the test player

func bot() -> Array:
	var m := me()
	if stage in ["dying", "dead"]:
		return [Vector2.ZERO, false, false, Vector2.INF]
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
	var go := Vector2.ZERO
	if stage == "tunnel":
		go = ((Vector2(m.x * 0.8, 420) - m) / 120.0).limit_length(1.0)
		for s in h.stones:
			var o: Vector2 = m - (s.p as Vector2)
			if o.y > -120.0 and o.y < 620.0 and absf(o.x) < float(s.r) + 130.0:
				go.x += 2.0 * (signf(o.x) if absf(m.x) < 900.0 else -signf(m.x))
		return [go.limit_length(1.0), false, false, Vector2.INF]
	var dash := false
	var on := v2(line[20])
	var o := m - on
	var want := on + o.normalized() * 400.0
	if heed:
		if move in ["ram", "gore"] and (ms == 1 or ms == 2 or ms == 0 and mt > 0.6):
			var side := ahead().orthogonal()
			var x := (m - v2(head)).dot(side)
			var s := signf(x) if absf(x) > 20.0 else -signf(m.dot(side) + 0.01)
			want = m + side * s * 300.0 if absf(x) < 330.0 else m
			dash = ms == 2 and absf(x) < 210.0 and (m - v2(head)).dot(ahead()) > 0.0
		elif move == "slap" and told.has("hit") and ms in [1, 2]:
			want = m + (m - (told.hit as Vector2) + Vector2(1, 0)).normalized() * 300.0 if m.distance_to(told.hit) < 380.0 else m
			dash = ms == 1 and mt > tell * 0.75 and m.distance_to(told.hit) < 330.0
		elif move == "breach" and told.has("at") and ms in [1, 2, 3]:
			want = m + (m - (told.at as Vector2) + Vector2(1, 0)).normalized() * 340.0 if m.distance_to(told.at) < 420.0 else m
			dash = ms == 2 and m.distance_to(told.at) < 330.0
		for s in rings:
			var e: Vector2 = m - (s.c as Vector2)
			if e.length() > float(s.r) - 60.0:
				var gap := (s.gaps as Array).reduce(func(x, y): return x if absf(angle_difference(float(x), e.angle())) < absf(angle_difference(float(y), e.angle())) else y) as float
				want = (s.c as Vector2) + Vector2.from_angle(gap) * e.length()
				break
		for s in h.stones:
			if s.has("id"):
				var e: Vector2 = m - (s.p as Vector2)
				var side := (s.v as Vector2).orthogonal().normalized()
				want = m + side * signf(e.dot(side) + 0.01) * 300.0
	want = want.clamp(Vector2(-1080, -540), Vector2(1080, 620))
	go += ((want - m) / 90.0).limit_length(1.0)
	var best := Vector2.INF
	for s in targets:
		if not s.disabled and ((s.p as Vector2) - h.at).distance_to(m) < best.distance_to(m):
			best = (s.p as Vector2) - h.at
	var ready: bool = best != Vector2.INF and best.distance_to(m) < 720.0
	return [go.limit_length(1.0), ready, dash, best]
