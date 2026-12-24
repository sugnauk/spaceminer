extends RefCounted
## The Volcano crab: a small volcano in a lake of lava, until it gets up. It
## walks sideways, wades where you can't follow, and hits with two claws that
## don't match. You learn it like a boss (learned.gd): it attacks in orders,
## and each order ends in something you can use.
##
##   smash   the big claw goes up over you and comes down. late holds it up
##           longer than you'd think; hammer is four to a beat, claw and claw
##   snip    the long claw, straight out along a line, twice
##   sweep   a claw flat along the ground: roll through it
##   scuttle turns its side to you and runs. Into a basalt column, if you
##           stand right
##   bombs   the volcano coughs: burning lumps that leave pools
##   erupt   shell and all: a ring of bombs round you, then one on you. After
##           that its back stands open
##  past the middle the lava rises, and it uses it:
##   dive    under, and up again in the lava nearest to you
##   tide    a wall of lava over the ground: a column stops it, or roll through
##   spray   a stream from its mouth that comes round
##   rings   the ground bursts in bands round it, first one set, then the other
##   grab    the long claw shuts on you. Shoot yourself free
##   leap    all of it, on you, and a wave that runs out
##  at bay, its shell half gone:
##   spin    both claws out, round and round, and after you
##
## Openings: open (after it erupts), stuck, jammed, burst, spent.
##
## crab_body.gd draws it. How it holds itself is a set of springs (SPRING) the
## moves ask a pose of; a claw that has to be somewhere is held there (grip);
## where its feet are is `feet`.

const Body := preload("res://src/planets/giants/crab_body.gd")
const Learned := preload("res://src/planets/giants/learned.gd")
const N := "vx_gb_crab_"
const V := Body.VOX
const HP := [5600.0, 8200.0, 10400.0]
const WARN := [1.12, 0.97, 0.79]
const OPEN := [1.0, 0.9, 0.74]
const BITE := [84.0, 148.0, 226.0]                   # its biggest blow, before armour (storm_ray.gd)
const PART := {"c0": 0.13, "c1": 0.11, "back": 0.13, "eyes": 0.055}      # of its health, in each part
const HALF := 0.6                                    # the lava rises
const FLEE := 0.25
const PARTS := [["c0", "Crusher"], ["c1", "Cutter"], ["back", "Shell"], ["eyes", "Eyes"]]
const NEARBY := 218.0                                # from its middle to where its claws come down best
const HIT_R := [50.0, 42.0]
const SNIP_L := 350.0
const SNIP_R := 30.0
const REACH := 300.0                                 # how far out a sweeping claw's points are
const INNER := 104.0                                 # and inside of this they don't come
const RUN_R := 88.0                                  # half the breadth it needs when it runs
const RUN_V := 640.0
const BOMB_R := 40.0
const FALL_R := 126.0
const RING_V := 480.0
const RING_R := 390.0
const SURGE_V := 330.0
const SURGE_W := 215.0
const SURGE_L := 780.0
const SPRAY_L := 380.0
const BANDS := [92.0, 184.0, 276.0, 368.0, 460.0]
const GRAB_R := 48.0
const HOLD_T := 3.4
const HOLD := 0.018                                  # of its health, to shoot yourself free
const WAVE_R := 205.0                                # what coming up throws over the shore
const BEATS := [[0, 0.0], [1, 0.50], [0, 1.0], [1, 1.72]]
const KNEE_V := 7.0                                  # how fast a thigh can turn, radians a second
const OPENS := {"open": 6.0, "stuck": 3.4, "jammed": 4.6, "burst": 4.8, "spent": 2.6}
const SEQS := [
	[
		{"k": "pound", "moves": ["smash", "late"], "end": "stuck"},
		{"k": "reach", "moves": ["snip", "sweep"], "end": "spent"},
		{"k": "side", "moves": ["scuttle", "smash"], "end": "stuck"},
		{"k": "cough", "moves": ["bombs", "snip"], "end": "spent"},
		{"k": "blow", "moves": ["sweep", "erupt"], "end": "open"},
		{"k": "boil", "moves": ["smash", "erupt"], "end": "open"},
	],
	[
		{"k": "flood", "moves": ["tide", "dive"], "end": "spent"},
		{"k": "under", "moves": ["dive", "hammer"], "end": "stuck"},
		{"k": "pot", "moves": ["rings", "erupt"], "end": "open"},
		{"k": "pinch", "moves": ["grab", "leap"], "end": "spent"},
		{"k": "rain", "moves": ["bombs", "tide", "erupt"], "end": "open"},
		{"k": "rush", "moves": ["scuttle", "scuttle", "sweep"], "end": "spent"},
		{"k": "pour", "moves": ["spray", "late"], "end": "stuck"},
	],
	[
		{"k": "mill", "moves": ["spin", "leap"], "end": "spent"},
		{"k": "last", "moves": ["rings", "erupt"], "end": "open"},
		{"k": "wild", "moves": ["scuttle", "hammer"], "end": "stuck"},
		{"k": "burn", "moves": ["spray", "bombs", "erupt"], "end": "open"},
	]]

## How it holds itself. z: how high the rim of its shell stands. For each claw
## (0 its right, 1 its left): x y h where the wrist is, y counted outwards; a
## the way the hand points, outwards; e how far up; r how far turned over; o open.
const REST := {"z": 50.0, "pitch": 0.0, "roll": 0.0, "pet": 0.0, "m": 0.12,
	"x0": 92.0, "y0": 90.0, "h0": 8.0, "a0": -0.70, "e0": -0.10, "r0": 0.25, "o0": 0.5,
	"x1": 96.0, "y1": 88.0, "h1": 4.0, "a1": -0.55, "e1": -0.10, "r1": 0.2, "o1": 0.4}
const POSES := {
	"stand": {},
	"walk": {"z": 54.0, "h0": 14.0, "h1": 10.0},
	"wind0": {"z": 44.0, "pitch": 0.10, "roll": -0.07, "x0": 60.0, "y0": 124.0, "h0": 96.0, "a0": -0.05, "e0": 0.80, "r0": 0.35, "o0": 0.95, "m": 0.6, "h1": 0.0},
	"wind1": {"z": 44.0, "pitch": 0.10, "roll": 0.07, "x1": 60.0, "y1": 120.0, "h1": 92.0, "a1": -0.05, "e1": 0.80, "r1": 0.35, "o1": 0.95, "m": 0.6, "h0": 0.0},
	"struck": {"z": 42.0, "pitch": -0.10, "m": 0.7},
	"draw": {"z": 42.0, "pitch": 0.05, "x1": 56.0, "y1": 118.0, "h1": 18.0, "a1": -0.30, "e1": 0.0, "r1": 0.5, "o1": 1.0, "x0": 98.0, "y0": 70.0, "m": 0.4},
	"arms": {"z": 42.0, "x0": 58.0, "y0": 128.0, "h0": 6.0, "a0": 0.9, "x1": 58.0, "y1": 126.0, "h1": 6.0, "a1": 0.9, "e0": -0.05, "e1": -0.05, "o0": 0.7, "o1": 0.7, "m": 0.5},
	"side": {"z": 36.0, "x0": 74.0, "y0": 112.0, "h0": 22.0, "a0": 0.5, "x1": 74.0, "y1": 110.0, "h1": 22.0, "a1": 0.5, "o0": 0.1, "o1": 0.1},
	"run": {"z": 48.0, "x0": 70.0, "y0": 124.0, "h0": 14.0, "a0": 1.0, "x1": 70.0, "y1": 122.0, "h1": 14.0, "a1": 1.0, "o0": 0.0, "o1": 0.0, "m": 0.5},
	"brace": {"z": 27.0, "pitch": 0.03, "x0": 84.0, "y0": 104.0, "h0": 0.0, "a0": 0.5, "e0": -0.22, "x1": 86.0, "y1": 102.0, "h1": 0.0, "a1": 0.5, "e1": -0.22, "o0": 0.1, "o1": 0.1, "m": 0.05},
	"blow": {"z": 33.0, "pitch": 0.02, "pet": 0.92, "x0": 80.0, "y0": 110.0, "h0": 2.0, "a0": 0.85, "e0": -0.2, "x1": 82.0, "y1": 108.0, "h1": 2.0, "a1": 0.85, "e1": -0.2, "o0": 0.9, "o1": 0.8, "m": 0.95},
	"open": {"z": 25.0, "pitch": -0.05, "pet": 0.95, "x0": 78.0, "y0": 116.0, "h0": -8.0, "a0": 0.7, "e0": -0.25, "x1": 78.0, "y1": 114.0, "h1": -8.0, "a1": 0.75, "e1": -0.25, "o0": 0.5, "o1": 0.5, "m": 0.6},
	"stuck": {"z": 38.0, "pitch": -0.12, "roll": 0.05, "pet": 0.10, "m": 0.55, "x1": 92.0, "y1": 100.0, "h1": -4.0, "a1": 0.1},
	"jammed": {"z": 30.0, "pitch": 0.05, "roll": 0.30, "pet": 0.50, "x0": 74.0, "y0": 116.0, "h0": -6.0, "a0": 0.8, "x1": 70.0, "y1": 104.0, "h1": 40.0, "a1": 0.4, "e1": 0.4, "o0": 0.8, "o1": 0.9, "m": 0.9},
	"burst": {"z": 26.0, "pitch": -0.10, "pet": 0.62, "x0": 88.0, "y0": 90.0, "h0": -8.0, "a0": -0.2, "x1": 88.0, "y1": 92.0, "h1": -6.0, "a1": 0.0, "o0": 0.7, "o1": 0.8, "m": 1.0},
	"spent": {"z": 30.0, "pitch": -0.07, "pet": 0.26, "x0": 90.0, "y0": 98.0, "h0": -8.0, "a0": -0.1, "e0": -0.2, "x1": 92.0, "y1": 98.0, "h1": -8.0, "a1": 0.0, "e1": -0.2, "m": 0.8},
	"scoop": {"z": 34.0, "pitch": -0.10, "x0": 74.0, "y0": 122.0, "h0": -14.0, "a0": 0.7, "e0": -0.3, "r0": 1.0, "x1": 74.0, "y1": 120.0, "h1": -14.0, "a1": 0.7, "e1": -0.3, "r1": 1.0, "o0": 0.0, "o1": 0.0},
	"heave": {"z": 58.0, "pitch": 0.22, "x0": 100.0, "y0": 78.0, "h0": 60.0, "a0": -0.1, "e0": 0.6, "r0": 1.0, "x1": 100.0, "y1": 78.0, "h1": 58.0, "a1": -0.1, "e1": 0.6, "r1": 1.0, "o0": 0.3, "o1": 0.3, "m": 0.9},
	"spit": {"z": 46.0, "pitch": -0.04, "x0": 84.0, "y0": 116.0, "a0": 0.4, "x1": 84.0, "y1": 114.0, "a1": 0.4, "m": 1.0},
	"swell": {"z": 56.0, "pitch": 0.16, "x0": 84.0, "y0": 112.0, "a0": 0.3, "h0": 20.0, "x1": 84.0, "y1": 110.0, "a1": 0.3, "h1": 20.0, "m": 0.0},
	"both": {"z": 56.0, "pitch": 0.14, "x0": 70.0, "y0": 84.0, "h0": 92.0, "a0": -0.2, "e0": 0.7, "o0": 0.0, "x1": 72.0, "y1": 84.0, "h1": 90.0, "a1": -0.2, "e1": 0.7, "o1": 0.0, "m": 0.9},
	"crouch": {"z": 18.0, "pitch": 0.04, "x0": 80.0, "y0": 104.0, "h0": 14.0, "a0": 0.2, "x1": 82.0, "y1": 102.0, "h1": 14.0, "a1": 0.2, "o0": 0.0, "o1": 0.0},
	"air": {"z": 66.0, "x0": 72.0, "y0": 118.0, "h0": 34.0, "a0": 0.6, "x1": 72.0, "y1": 116.0, "h1": 34.0, "a1": 0.6, "o0": 1.0, "o1": 1.0, "m": 1.0},
	"flat": {"z": 15.0, "x0": 78.0, "y0": 124.0, "h0": 0.0, "a0": 0.7, "x1": 78.0, "y1": 122.0, "h1": 0.0, "a1": 0.7},
	"wings": {"z": 44.0, "x0": 26.0, "y0": 146.0, "h0": 2.0, "a0": 1.25, "e0": -0.06, "x1": 26.0, "y1": 144.0, "h1": 2.0, "a1": 1.25, "e1": -0.06, "o0": 1.0, "o1": 1.0, "m": 0.8},
	"lift": {"z": 54.0, "pitch": 0.06, "x1": 70.0, "y1": 122.0, "h1": 74.0, "a1": 0.10, "e1": 0.12, "r1": 0.5, "o1": 0.12, "m": 1.0, "x0": 78.0, "y0": 116.0, "h0": 6.0, "a0": 0.4},
	"cry": {"z": 60.0, "pitch": 0.24, "pet": 0.35, "x0": 60.0, "y0": 126.0, "h0": 72.0, "a0": 0.5, "e0": 0.7, "o0": 1.0, "x1": 60.0, "y1": 124.0, "h1": 70.0, "a1": 0.5, "e1": 0.7, "o1": 1.0, "m": 1.0},
	"sleep": {"z": -36.0, "x0": 62.0, "y0": 60.0, "h0": -74.0, "e0": -0.5, "x1": 62.0, "y1": 60.0, "h1": -74.0, "e1": -0.5, "o0": 0.0, "o1": 0.0, "m": 0.0},
	"dead": {"z": 14.0, "pitch": -0.05, "roll": 0.10, "pet": 0.55, "x0": 92.0, "y0": 98.0, "h0": -10.0, "a0": -0.25, "e0": -0.12, "r0": 0.5, "x1": 88.0, "y1": 110.0, "h1": -10.0, "a1": 0.35, "e1": -0.12, "r1": 0.8, "o0": 0.35, "o1": 0.7, "m": 0.5},
}
## [how quick, how firm] (under 1 it swings past and back)
const SPRING := {"z": [6.4, 0.5], "pitch": [5.4, 0.42], "roll": [5.2, 0.40], "pet": [7.5, 0.34], "m": [8.0, 0.55],
	"x": [6.4, 0.6], "y": [6.0, 0.6], "h": [6.2, 0.52], "a": [6.0, 0.55], "e": [6.0, 0.5], "r": [5.6, 0.55], "o": [9.0, 0.5]}
const PACE := 215.0
const FOURS := [[0, 3, 4, 7], [1, 2, 5, 6]]
const HOT := Color(1.0, 0.56, 0.18)

var h                                                # giant_hunt.gd
var sc
var lake                                             # lava_lake.gd
var rng: RandomNumberGenerator
var brain: Learned
var hp := 1.0
var top := 1.0
var part := {}
var st := "sleep"
var mt := 0.0
var t := 0.0
var p := Vector2.ZERO
var vel := Vector2.ZERO
var yaw := PI * 0.5
var yaw_v := 0.0
var up := 0.0                                        # how far off the ground a leap has it, world units
var feet: Array = []                                 # {at, a, b, u, dur, hi, lean}
var turn := 0
var q := {}                                          # its springs: key: [now, speed]
var want := {}
var brisk := 1.0
var tense := 0.0
var tight := 0.0
var glow := 0.12                                     # how bright its back is
var glow_to := 0.12
var changed := false
var flash := 0.0
var heat := {}
var grip := [{}, {}]                                 # a claw held to a place: {w, tip, d, roll, open}
var look := [Vector2.ZERO, Vector2.ZERO]             # where each eye looks
var knees: Array = []
var shut := true
var bait := {}
var bitten := false
var early := false
var blows: Array = []                                # claws on their way: {i, p, t, w, id, dmg, deep, follow}
var bombs: Array = []                                # {p, a, t, w, id, r, k}
var rings: Array = []                                # {p, t, id}
var bands: Array = []                                # {p, t, w, i, id}: rings of ground about to burst
var line := {}
var arc := {}                                        # a sweep: {i, mid, a0, a1, a, s}
var jet := {}                                        # {a, a0, a1, u}: the stream from its mouth
var held := {}
var spots: Array = []
var o := {}
var taken := false
var wane := 0.0
var away := Vector2.ZERO
var under := false                                   # nothing of it to be seen

func _init(hunt):
	h = hunt
	sc = h.sc
	lake = h.lake
	rng = h.rng
	brain = Learned.new(h)
	top = h.by_tier(HP) * float(h.terms.get("weak", 1.0))
	hp = top
	for k in PART:
		part[k] = top * float(PART[k])
	for k in h.terms.get("broken", []):
		if part.has(k):
			part[k] = 0.0
	if h.read("moult"):
		part.c0 *= 0.5
	for k in REST:
		q[k] = [REST[k], 0.0]
	want = REST.duplicate()
	p = h.lair
	yaw = PI * 0.5 - 0.3
	for i in range(Body.LEGS):
		var at := _on_ground(_home(i))
		feet.append({"at": at, "a": at, "b": at, "u": 1.0, "dur": 0.3, "hi": 30.0, "lean": Vector3.ZERO})
	if slain():
		_lie_dead()
	else:
		pose("sleep")
		for k in q:
			q[k] = [want[k], 0.0]
		_tuck()
		_settle()

func slain() -> bool:
	return bool(h.terms.get("done", false))

func frac() -> float:
	return hp / top

func broken(k: String) -> bool:
	return float(part.get(k, 1.0)) <= 0.0

func broken_parts() -> Array:
	return PARTS.map(func(x): return x[0]).filter(func(k): return broken(k))

func pieces() -> Array:
	return PARTS.map(func(x): return {"name": x[1], "k": clampf(float(part[x[0]]) / (top * float(PART[x[0]])), 0.0, 1.0), "gone": broken(x[0])})

func warn() -> float:
	return h.by_tier(WARN) + (0.22 if h.read("tracks") else 0.0)

func bite() -> float:
	return h.by_tier(BITE)

func open() -> float:
	return 1.0 if st in OPENS else 0.35 if h.fighting() else 0.0

func ate() -> bool:
	return bitten

func fwd() -> Vector2:
	return Vector2.from_angle(yaw)

func marker() -> Vector2:
	return loot_at().get("p", sc.ramp_p) if st == "dead" else p

func look_at() -> Vector2:
	return p - Vector2(0, (maxf(0.0, float(q.z[0])) * V + 34.0 + up * 0.5) * sc.vox.view_tan)

## The camera stands back as you come up to it: you see the volcano, and where it lies.
func wide() -> float:
	return 0.55 * (1.0 - smoothstep(360.0, 500.0, (sc.player.p as Vector2).distance_to(p))) if st == "sleep" else 0.0

func rising() -> float:
	return smoothstep(0.3, 2.2, t) * (1.0 - smoothstep(7.0, 10.0, t)) if h.phase == "wake" else 0.0

func holds() -> bool:
	return not held.is_empty()

func carry(x: Vector2) -> float:
	return float(held.get("z", 0.0)) if not held.is_empty() and x.distance_to(sc.player.p) < 2.0 else 0.0

func text() -> String:
	if not held.is_empty():
		return "It has you! Shoot until it lets go"
	match st:
		"dying":
			return "%s is going out" % h.terms.name
		"open":
			return "Its back is open: shoot into the fire!"
		"stuck":
			return "Its claw is stuck. Break it!"
		"jammed":
			return "It ran into the rock. Shoot the gap in its shell!"
		"burst":
			return "The claw is cracked, and it's reeling: shoot now!"
		"spent":
			return "It's getting its breath back. Shoot!"
		"smash", "hammer":
			return "Watch the claw, and get off the mark as it falls"
		"late":
			return "It's holding that claw up. Wait for it"
		"snip":
			return "Step off the line. It comes twice"
		"sweep":
			return "Roll through the claw as it comes round"
		"scuttle":
			return "It runs sideways. Get off its line, or put a column on it"
		"bombs":
			return "Keep moving, and mind the pools they leave"
		"erupt":
			return "Stay inside the ring, then get out of the middle"
		"dive":
			return "It's gone under. Get away from the lava"
		"tide":
			return "Behind a column, or roll through the wave"
		"spray":
			return "Roll through the stream as it comes round"
		"rings":
			return "Stand on the dark ground, then on the ground that has burst"
		"grab":
			return "It's reaching for you. Get off the mark"
		"leap":
			return "Get out from under it, and roll through the wave"
		"spin":
			return "Keep out of reach, or roll through the claws"
	if h.phase == "run":
		return "It's gone back into the lava. Follow it, and reload"
	return "Its shell is hard. Crack a claw, or wait until it erupts" if h.phase != "last" else "Half its shell is gone. Shoot into the fire"

# ------------------------------------------------------------ how it moves

func _to(x: String):
	st = x
	mt = 0.0

func pose(n: String, over := {}):
	want = REST.duplicate()
	want.merge(POSES.get(n, {}), true)
	want.merge(over, true)

func _kick(k: String, v: float):
	q[k][1] = float(q[k][1]) + v

var _vel_was := Vector2.ZERO
func _ease(dt: float):
	if dt <= 0.0:
		return
	want.roll = float(want.roll) + clampf(yaw_v * 0.05, -0.08, 0.08)
	var push := ((vel - _vel_was) / dt).limit_length(1200.0)
	_vel_was = vel
	want.pitch = float(want.pitch) + clampf(push.dot(fwd()) * 0.00016, -0.09, 0.09)
	want.roll = float(want.roll) - clampf(push.dot(fwd().orthogonal()) * 0.00016, -0.11, 0.11)
	var n := ceili(dt / 0.02)
	var d := dt / maxi(1, n)
	for k: String in q:
		var sp: Array = SPRING[k] if SPRING.has(k) else SPRING[k.left(1)]
		var w: float = float(sp[0]) * brisk
		var z: float = sp[1]
		for i in range(n):
			q[k][1] = float(q[k][1]) + (w * w * (float(want[k]) - float(q[k][0])) - 2.0 * z * w * float(q[k][1])) * d
			q[k][0] = float(q[k][0]) + float(q[k][1]) * d
	q.pet[0] = clampf(float(q.pet[0]), 0.0, 1.25)
	q.m[0] = clampf(float(q.m[0]), 0.0, 1.1)
	for i in range(2):
		q["o%d" % i][0] = clampf(float(q["o%d" % i][0]), 0.0, 1.15)

func _face() -> float:
	return ((sc.player.p as Vector2) - p).angle()

func _turn_to(dt: float, a: float, rate := 1.5):
	var d := angle_difference(yaw, a)
	yaw_v = lerpf(yaw_v, clampf(d * 2.8, -rate, rate), minf(1.0, dt * 6.0))
	yaw = wrapf(yaw + yaw_v * dt, -PI, PI)

## Walks to a place, facing where it likes: a crab goes any way it wants.
func _go(dt: float, at: Vector2, a: float, pace := PACE, rate := 1.6):
	_turn_to(dt, a, rate)
	var d := at - p
	vel = vel.lerp(d.normalized() * minf(d.length() * 2.8, pace), minf(1.0, dt * 4.0))
	_move(vel * dt)

## It walks round a standing column rather than through it.
func _move(d: Vector2):
	p = h.inside(p + d, 120.0)
	for s in h.slabs:
		if int(s.state) < 2:
			var e: Vector2 = p - (s.p as Vector2)
			if e.length() < 128.0:
				p = h.inside((s.p as Vector2) + (e.normalized() if e.length() > 1.0 else Vector2(0, -1)) * minf(128.0, e.length() + 5.0), 120.0)

## You, and where you are going. Blind, it only knows where you were.
func _lead(s := 0.4) -> Vector2:
	var pl: Dictionary = sc.player
	var mv: Vector2 = pl.get("vel", Vector2.ZERO) if pl.get("vel") is Vector2 else Vector2.ZERO
	return h.inside(pl.p + (mv if mv != Vector2.ZERO else away) * (s if not broken("eyes") else -0.12), 16.0)

## Where it wants to stand, r from you: on the far side from the camera as a
## rule, so that it doesn't hide you.
func _perch(r: float) -> Vector2:
	var a := (p - (sc.player.p as Vector2)).angle()
	a = clampf(angle_difference(-PI * 0.5, a), -1.0, 1.0) - PI * 0.5
	return h.inside(sc.player.p + Vector2.from_angle(a) * r, 120.0)

## Comes near enough for its next move: true when it is.
func _near(dt: float, r: float, limit := 1.8, pace := PACE * 1.35) -> bool:
	if brain.told.has("near"):
		return true
	pose("walk")
	var at := _perch(r)
	_go(dt, at, _face(), pace, 2.4)
	if p.distance_to(at) < 44.0 and absf(angle_difference(yaw, _face())) < 0.5 or mt > limit:
		brain.once("near")
		mt = 0.0
		return true
	return false

func _tell(k := 0.0):
	h.sound("vc_tell", k)
	flash = maxf(flash, 0.28)

# ----------------------------------------------------------------- its feet

func _home(i: int, ahead := 0.0) -> Vector2:
	return Body.home(p + vel * ahead, yaw + yaw_v * ahead, i, 1.0 + 0.10 * smoothstep(45.0, 20.0, float(q.z[0]) if not q.is_empty() else 50.0))

## Where a foot stands: on the bottom, in lava.
func _on_ground(c: Vector2) -> Vector3:
	return Vector3(c.x, c.y, h.ground(c) - (24.0 * smoothstep(0.0, 14.0, lake.deep(c)) if lake != null else 0.0))

## Folded up under it, in the lava: only the volcano shows.
var tucked := false
func _tuck():
	tucked = true
	for i in range(Body.LEGS):
		var c := p + (_home(i) - p) * 0.62
		feet[i].at = Vector3(c.x, c.y, h.ground(p) - 150.0)
		feet[i].b = feet[i].at
		feet[i].u = 1.0

## And out from there, each to its place.
func _unfold(dur := 0.5):
	tucked = false
	for i in range(Body.LEGS):
		feet[i].a = feet[i].at
		feet[i].b = _on_ground(_home(i))
		feet[i].u = 0.0
		feet[i].dur = dur * rng.randf_range(0.8, 1.2)
		feet[i].hi = 40.0

func _walk_feet(dt: float):
	tucked = tucked and float(q.z[0]) < -10.0 or float(q.z[0]) < -30.0
	if tucked:
		_tuck()
		return
	if up > 4.0 or under:                                # they hang, or are out of sight
		for i in range(Body.LEGS):
			var c := _home(i)
			var e := (c - p) * (0.86 if up > 4.0 else 0.8)
			var to := _on_ground(p + e) + Vector3(0, 0, maxf(0.0, up - 10.0))
			feet[i].at = (feet[i].at as Vector3).lerp(to, minf(1.0, dt * 16.0))
			feet[i].u = 1.0
			feet[i].b = feet[i].at
		return
	var pace := vel.length()
	var busy := false
	for i in range(Body.LEGS):
		var f: Dictionary = feet[i]
		if float(f.u) < 1.0:
			busy = true
			f.u = minf(1.0, float(f.u) + dt / float(f.dur))
			var u := float(f.u)
			f.at = (f.a as Vector3).lerp(f.b, smoothstep(0.0, 1.0, u)) + Vector3(0, 0, sin(PI * pow(u, 0.8)) * float(f.hi))
			if u >= 1.0:
				_footfall(i)
		var lag := _home(i) - Vector2(f.at.x, f.at.y)
		var s := fwd().orthogonal() * (1.0 if i % 2 == 0 else -1.0)
		var most := 78.0 - 40.0 * maxf(0.0, lag.normalized().dot(s))      # and never far in under it
		if lag.length() > most:                          # dragged along rather than left behind
			var c := _on_ground(_home(i) - lag.normalized() * most)
			f.at = Vector3(c.x, c.y, maxf(c.z, f.at.z))
	if busy:
		return
	var worst := 0.0
	for i in range(Body.LEGS):
		worst = maxf(worst, Vector2(feet[i].at.x, feet[i].at.y).distance_to(_home(i)))
	if worst < 20.0 + pace * 0.06:
		return
	turn = 1 - turn
	var dur := clampf(0.34 - pace * 0.0004, 0.11, 0.32)
	for i in FOURS[turn]:
		if Vector2(feet[i].at.x, feet[i].at.y).distance_to(_home(i)) > 8.0:
			var f: Dictionary = feet[i]
			f.a = f.at
			f.b = _on_ground(_home(i, dur * (1.5 + pace * 0.0012)))
			f.u = 0.0
			f.dur = dur * rng.randf_range(0.94, 1.06)
			f.hi = 24.0 + pace * 0.05

func _footfall(i: int):
	var f: Dictionary = feet[i]
	var c := Vector2(f.at.x, f.at.y)
	var k := clampf(vel.length() / 400.0, 0.2, 1.0)
	if i % 2 == 0:
		h.sound("vc_step", -13.0 + 7.0 * k)
	h.quake(0.10 + 0.16 * k, c, 440.0)
	_kick("z", 7.0)
	_kick("roll", 0.10 if i % 2 else -0.10)
	if lake.on(c):
		lake.wave(c, 0.22 + 0.2 * k)
	elif h.bed != null:
		h.bed.leave(h.SandBed.HOLE, c, Vector2(15, 12), 2.5, 5.0, 12.0)
		for n in range(5):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 80.0)
			h.bed.grain(v.y > 0.0, c, 2.0, v, rng.randf_range(30.0, 90.0))
		h.bed.puff(true, c, 4.0, 26.0, Vector2.ZERO, 10.0, 0.8)

func _plant():
	tucked = false
	for i in range(Body.LEGS):
		feet[i].at = _on_ground(_home(i))
		feet[i].b = feet[i].at
		feet[i].u = 1.0

func _let_all():
	blows = []
	arc = {}
	jet = {}
	for i in range(2):
		if not grip[i].is_empty():
			grip[i].off = true

# --------------------------------------------------------------- stepping

var _was := Vector2.INF

func step(dt: float, off: bool):
	t += dt
	mt += dt
	flash = maxf(0.0, flash - dt * 5.0)
	for k in heat:
		heat[k] = maxf(0.0, float(heat[k]) - dt * 5.0)
	if _was != Vector2.INF and dt > 0.0:                # how you are moving, whoever moves you
		away = away.lerp((((sc.player.p as Vector2) - _was) / dt).limit_length(170.0), minf(1.0, dt * 8.0))
	_was = sc.player.p
	if st == "dead":
		_settle()
		_push()
		return
	brain.step(dt)
	if h.phase in ["signs", "bait"]:
		_sleep(dt)
		return
	if h.phase == "gone":
		return
	if off and st != "dying":
		pose("stand")
		held = {}
		up = move_toward(up, 0.0, dt * 300.0)
		_go(dt, p, _face(), 0.0, 1.0)
		_walk_feet(dt)
		_ease(dt)
		_settle()
		return
	brisk = 1.0
	tight = 0.0
	glow_to = 0.16 if h.phase != "last" else 0.55
	if not held.is_empty():
		_holding(dt)
	elif has_method("_st_" + st):
		call("_st_" + st, dt)
	elif has_method("_op_" + st):
		wane -= dt
		call("_op_" + st, dt)
	tense = lerpf(tense, tight, minf(1.0, dt * (5.0 if tight > tense else 12.0)))
	glow = lerpf(glow, glow_to, minf(1.0, dt * (7.0 if glow_to > glow else 2.2)))
	_effects(dt)
	_walk_feet(dt)
	_ease(dt)
	_settle()
	if not held.is_empty():
		_carried()
	_aim_points()
	_push()
	_allies()

# ------------------------------------------------------- a small volcano

## It lies in the lake with only the volcano out of it, and smokes a little.
func _sleep(dt: float):
	var peek := (sc.player.p as Vector2).distance_to(p) < 400.0 and fmod(t, 7.0) > 4.0       # its eyes, now and then
	pose("sleep", {"z": (-22.0 if peek else -36.0) + 1.1 * sin(t * 0.7)})
	shut = not peek
	glow_to = 0.10 + 0.05 * sin(t * 0.7)
	glow = lerpf(glow, glow_to, minf(1.0, dt * 2.0))
	_ease(dt)
	_tuck()
	_settle()
	if _tick(dt, 0.7) and sc.visible_at(p, 300.0):
		_smoke(0.7)

func _smoke(k: float):
	var c := Body.crater(o)
	sc.acts.smoke(Vector2(c.x, c.y), c.z, 1.1 * k)
	if rng.randf() < 0.5:
		_ember(Vector2(c.x, c.y), c.z, 60.0)

func _ember(c: Vector2, z: float, vz: float, push := Vector2.ZERO):
	sc.acts.bit("", c, z, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 34.0) + push, rng.randf_range(0.6, 1.2) * vz, rng.randf_range(0.8, 1.5), rng.randf_range(0.5, 1.0), "vx_act_ember")

func wake(b: Dictionary):
	bait = b
	t = 0.0
	_to("wake")
	h.sound("vc_groan", 0.0)

## Shot in its sleep: no bait, no warning.
func poke(b: Dictionary, to: Vector2):
	if st != "sleep" or not _hill_hit(b.p, to):
		return
	b.life = -1.0
	early = true
	bitten = true
	h.bait_at = sc.player.p
	h.to("wake")
	h.t = h.WAKE_T - 7.0
	_to("wake")
	t = 1.6
	sc.g.notify("That was no hill. You've woken %s" % h.terms.name, h.RED)

func _hill_hit(a: Vector2, b: Vector2) -> bool:
	for up_ in [14.0, 60.0]:
		var c := p - Vector2(0, up_)
		if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < 74.0:
			return true
	return false

## The volcano grumbles, and comes up; and there is a crab under it. It wades
## to whatever is freezing its shore, and puts a stop to that.
func _st_wake(dt: float):
	if h.phase != "wake":
		_let_all()
		_next()
		return
	if t < 2.2:
		_tuck()
		var k := smoothstep(0.0, 2.0, t)
		pose("sleep", {"roll": 0.03 * k * sin(t * 19.0), "z": -36.0 + 14.0 * k + 1.6 * k * sin(t * 25.0), "pet": 0.10 * k * absf(sin(t * 11.0))})
		glow_to = 0.1 + 0.6 * k
		shut = t < 1.2
		if _tick(dt, 0.16):
			_smoke(1.0)
			lake.wave(p + Vector2.from_angle(rng.randf() * TAU) * 110.0, 0.35 * k)
			h.quake(0.25 * k, sc.player.p, 900.0)
		return
	if brain.once("up"):
		shut = false
		h.sound("vc_wake", 3.0)
		_unfold()
		for i in range(5):
			lake.burst(p + Vector2.from_angle(i * TAU / 5.0 + 0.4) * rng.randf_range(100.0, 150.0), rng.randf_range(0.7, 1.1))
		h.quake(1.0, sc.player.p, 1300.0)
		_kick("z", 60.0)
	var u := t - 2.2
	if u < 2.7:
		pose("stand" if u < 1.0 else "cry")
		brisk = 0.8
		_turn_to(dt, _face() if early else (h.bait_at - p).angle(), 1.2)
		if u > 1.35 and brain.once("cry"):
			h.sound("vc_roar", 4.0)
			h.quake(1.2, sc.player.p, 1300.0)
			h.title()
			_spout(1.0)
		return
	if early:
		pose("walk")
		_go(dt, _perch(NEARBY), _face(), PACE)
		return
	var c: Vector2 = h.bait_at
	var at := c + (p - c).normalized() * 205.0
	if not bitten:
		if not brain.told.has("aim"):
			pose("walk")
			_go(dt, at, (c - p).angle(), PACE * 1.9, 2.2)
			if p.distance_to(at) < 60.0 or t > 9.2:
				brain.once("aim")
				_blow(0, c, 0.85, 0.0, false)
		else:
			_go(dt, p, (c - p).angle(), 0.0, 2.0)
			pose("wind0")
			if blows.is_empty():
				bitten = true
				mt = 0.0
	else:
		pose("struck" if mt < 0.6 else "stand")
		_go(dt, p, _face(), 0.0)
		if mt > 0.5:
			_loose(0)

var _tock := 0.0
func _tick(dt: float, every: float) -> bool:
	_tock -= dt
	if _tock > 0.0:
		return false
	_tock = every * rng.randf_range(0.7, 1.3)
	return true

# -------------------------------------------------------------- its orders

func phase_n() -> int:
	return 2 if h.phase == "last" else 1 if changed else 0

func _st_none(_dt: float):
	_next()

func _next():
	line = {}
	arc = {}
	jet = {}
	under = false
	up = 0.0
	if h.phase == "run":
		_to("run")
		return
	if h.phase == "fight" and not changed and frac() <= HALF:
		_let_all()
		_to("break")
		return
	if h.phase == "fight" and changed and frac() <= FLEE:
		_run()
		return
	var m: String = brain.next(SEQS[phase_n()], p.distance_to(sc.player.p), rng)
	if m.begins_with("end:"):
		_open_up(m.substr(4))
		return
	_loose(0)
	_loose(1)
	_to(m)

# --------------------------------------------------------------- its claws

func _shoulder(i: int) -> Vector2:
	var c := Body.point(o, Vector3(Body.SHOULDER.x, Body.SHOULDER.y * (1.0 if i == 0 else -1.0), Body.SHOULDER.z))
	return Vector2(c.x, c.y)

## Holds a claw to a place in the world: its points at tip, the hand along d.
func _hold(i: int, w: float, tip: Vector3, d: Vector3, roll := 0.3, open_ := 0.0):
	grip[i] = {"w": w, "tip": tip, "d": d.normalized(), "roll": roll, "open": open_}

func _loose(i: int):
	if not grip[i].is_empty():
		grip[i].off = true

## Sends a claw up over a place. follow: how much of w its mark goes with you.
func _blow(i: int, at: Vector2, w: float, dmg := 0.8, follow := true, deep := false, till := 0.6):
	blows.append({"i": i, "p": at, "t": 0.0, "w": w, "id": "blow%d" % rng.randi(), "dmg": dmg, "follow": follow, "deep": deep, "till": till})
	_loose(i)
	h.sound("vc_raise", -3.0)

func _blows(dt: float):
	for x in blows:
		var i: int = x.i
		var w: float = x.w
		x.t = float(x.t) + dt
		var s: float = x.t
		if x.follow and s < w * float(x.till):
			x.p = (x.p as Vector2).lerp(_lead(0.16), minf(1.0, dt * 7.0))
		if s < w:
			if s > w - 0.24 and not x.has("told"):
				x.told = true
				_tell()
				heat["c%d" % i] = 0.7
				_kick("h%d" % i, 90.0)
			continue
		var e := minf(1.0, (s - w) / 0.10)
		var c: Vector2 = x.p
		var a := (c - _shoulder(i)).normalized()
		_hold(i, e * e, Vector3(c.x, c.y, h.ground(c) - (16.0 if x.deep else 3.0)), Vector3(a.x, a.y, -0.42), 0.25, 0.12)
		if e >= 1.0:
			x.done = true
			_struck(x)
	blows = blows.filter(func(x): return not x.has("done"))

func _struck(x: Dictionary):
	var c: Vector2 = x.p
	var i: int = x.i
	var r: float = HIT_R[i]
	if float(x.dmg) > 0.0:
		brain.land(x.id, func(y): return y.distance_to(c) < r + 5.0, bite() * float(x.dmg) * (1.0 if not broken("c%d" % i) else 0.7), c, 34.0)
	h.sound("vc_smash", 2.0 if i == 0 else 0.0)
	h.quake(0.95 if i == 0 else 0.7, c, 640.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.04)
	_kick("pitch", -1.2)
	_kick("z", -30.0)
	_ground_hit(c, 1.0 if i == 0 else 0.8)

## What the ground does where it is struck: a crater, a ring of earth, stones;
## or, in the lake, lava in the air.
func _ground_hit(c: Vector2, k: float):
	if lake.on(c):
		lake.burst(c, k)
		return
	if h.bed != null:
		h.bed.leave(h.SandBed.HOLE, c, Vector2(56, 44) * k, 10.0 * k, 17.0 * k, 15.0)
		h.bed.leave(h.SandBed.WAVE, c, Vector2(44, 35) * k, 7.0, 0.0, 0.55, 0.0, 3.0)
		h.bed.crown(c, 28.0 * k, 0.85 * k)
	for n in range(int(9 * k)):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 170.0)
		sc.acts.bit("", c + v * 0.12, h.ground(c) + 6.0, v, rng.randf_range(80.0, 220.0), rng.randf_range(0.8, 1.4), rng.randf_range(0.7, 1.5), N + "chip_%d" % (n % 4))

func _st_smash(dt: float):
	_one_blow(dt, warn(), false)

## The same claw up, and it stays there: it twitches where the quick one would have come.
func _st_late(dt: float):
	_one_blow(dt, warn() * 1.62, true)

func _one_blow(dt: float, w: float, late: bool):
	if not _near(dt, NEARBY):
		return
	if brain.once("go"):
		_blow(0, _lead(0.3), w, 0.92, true, _deep(), 0.62 if not late else 0.82)
		mt = 0.0
	if mt < w:
		var u := mt / w
		_go(dt, _perch(NEARBY) if u < 0.6 else p, _face(), 110.0, 1.6)
		pose("wind0", {"h0": 64.0 + 38.0 * u, "e0": 0.40 + 0.6 * u, "pitch": 0.04 + 0.12 * u, "roll": -0.03 - 0.08 * u})
		tight = 0.2 + 0.8 * u
		if late and mt > warn() * 0.9 and brain.once("twitch"):
			_kick("h0", -150.0)
			_kick("pitch", -1.0)
			h.sound("vc_tell", -7.0)
	else:
		pose("struck")
		brisk = 1.8
		vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 8.0))
	if mt > w + 0.45:
		_next()

## The last blow of an order that ends with it stuck goes right in.
func _deep() -> bool:
	return brain.ending == "stuck" and brain.si >= brain.seq.size()

## Claw and claw to a beat, and the last one late.
func _st_hammer(dt: float):
	if not _near(dt, NEARBY - 8.0):
		return
	var w := warn() * 0.84
	_go(dt, _perch(NEARBY - 8.0), _face(), 100.0, 1.7)
	var next := 0
	for i in range(BEATS.size()):
		var c: int = BEATS[i][0] if i < 3 else 0
		var at: float = BEATS[i][1]
		if mt >= at and brain.once("b%d" % i):
			_blow(c, _lead(0.3 if i % 2 == 0 else 0.0), w * (1.0 if i < 3 else 1.15), 0.58 if i < 3 else 0.85, true, i == 3 and _deep(), 0.55)
		if mt > at + w * 0.35:
			next = c
	pose("wind%d" % next, {"roll": 0.09 * (1.0 if next else -1.0)})
	tight = 0.6
	if mt > float(BEATS[-1][1]) + w * 1.15 + 0.42:
		_next()

## The long claw, drawn back to its shoulder and then straight out, twice.
func _st_snip(dt: float):
	if not _near(dt, 250.0):
		return
	var w := warn() * 0.96
	var again_ := w * 0.62
	for k in range(2):
		var from := 0.0 if k == 0 else w + 0.42
		var w_ := w if k == 0 else again_
		if mt < from:
			break
		var s := mt - from
		if s > w_ + 0.42:
			continue
		if s < w_:
			if s < w_ * 0.62 or not line.has("n") or int(line.n) != k:
				var a := _shoulder(1)
				line = {"n": k, "a": a, "d": (_lead(0.22) - a).normalized(), "l": SNIP_L}
			var u := s / w_
			_go(dt, _perch(240.0) if u < 0.5 else p, (line.d as Vector2).angle(), 120.0, 2.2)
			pose("draw", {"x1": 66.0 - 20.0 * u, "pitch": 0.09 * u, "roll": 0.08 * u})
			tight = 0.2 + 0.8 * u
			_loose(1)
			if s > w_ - 0.22 and brain.once("tell%d" % k):
				_tell(-1.0)
				heat.c1 = 0.7
		else:
			var u := clampf((s - w_) / 0.11, 0.0, 1.0)
			var d: Vector2 = line.d
			pose("struck", {"x1": 120.0, "y1": 60.0, "h1": -6.0, "a1": 0.0})
			brisk = 2.0
			if brain.once("out%d" % k):
				h.sound("vc_snip", 2.0)
				_kick("pitch", -0.7)
			var tip: Vector2 = _shoulder(1) + d * lerpf(120.0, 268.0, u)
			if s < w_ + 0.28:
				_hold(1, minf(1.0, u * 1.6), Vector3(tip.x, tip.y, h.ground(tip) + 15.0), Vector3(d.x, d.y, -0.05), 0.4, 0.75 if u < 1.0 else 0.0)
			else:
				_loose(1)
			vel = d * 330.0 * (1.0 - u)                  # it throws itself after it
			_move(vel * dt)
			var a: Vector2 = line.a
			if u > 0.4 and u < 1.0:
				brain.land("snip%d" % k, func(x): return Geometry2D.get_closest_point_to_segment(x, a, a + d * SNIP_L).distance_to(x) < SNIP_R + 5.0, bite() * 0.62 * (1.0 if not broken("c1") else 0.7), p, 40.0)
			if u >= 1.0 and brain.once("end%d" % k):
				h.quake(0.45, tip, 500.0)
				if h.bed != null and not lake.on(tip):
					h.bed.leave(h.SandBed.TROUGH, tip - d * 50.0, Vector2(96, 20), 4.0, 7.0, 9.0, d.angle())
					h.bed.splash(tip - d * 110.0, tip, 12.0, 0.5)
	if mt > w + 0.42 + again_ + 0.55:
		_next()

func _start_arc(i: int, mid: float):
	var s := 1.0 if i == 0 else -1.0                     # its right comes round from its right
	arc = {"i": i, "mid": mid, "a0": mid + s * 1.75, "a1": mid - s * 1.30, "a": mid + s * 1.2, "s": s, "cut": 99.0}
	h.sound("vc_raise", -2.0)

func _st_sweep(dt: float):
	if not _near(dt, 195.0):
		return
	if brain.once("claw"):
		_start_arc(rng.randi() % 2, _face())
	if _reap(dt, warn() * 1.02, 0.58, mt) and mt > warn() * 1.02 + 0.85:
		_next()

## A claw out flat and round, the whole beast behind it. True once it is through.
func _reap(dt: float, w: float, long: float, s: float) -> bool:
	if arc.is_empty():
		return true
	var i: int = arc.i
	var sd: float = arc.s
	var n := str(i)
	if s < w:                                            # wound up, further and further
		var u := s / w
		pose("arms", {"x" + n: lerpf(58.0, 6.0, u), "y" + n: 132.0, "h" + n: 6.0 + 20.0 * sin(PI * u), "a" + n: lerpf(0.9, 1.7, u), "r" + n: 0.2, "o" + n: 0.9, "roll": 0.10 * sd * u, "x" + str(1 - i): 96.0, "y" + str(1 - i): 74.0, "a" + str(1 - i): -0.6})
		tight = 0.2 + 0.8 * u
		_go(dt, p, float(arc.mid) + sd * 0.55 * u, 0.0, 1.8)
		if s > w - 0.24 and brain.once("tell" + n):
			_tell()
			heat["c" + n] = 0.7
		return false
	var u := clampf((s - w) / long, 0.0, 1.0)
	if brain.once("go" + n):
		h.sound("vc_sweep", 3.0)
		_kick("roll", -1.3 * sd)
	pose("arms", {"x" + n: 96.0, "y" + n: 90.0, "a" + n: -0.3, "roll": -0.12 * sd, "z": 38.0})
	brisk = 1.8
	var was := float(arc.a) if u > 0.0 and arc.has("on") else float(arc.a0)
	arc.on = true
	arc.a = lerpf(float(arc.a0), float(arc.a1), smoothstep(0.0, 1.0, u) * 0.6 + u * 0.4)
	_go(dt, p, float(arc.mid) - sd * 0.75, 0.0, 4.6)
	var a: float = arc.a
	var d := Vector2.from_angle(a)
	var tip := p + d * REACH
	var lean := d.rotated(sd * 0.32)                     # the hand trails a little behind its arm
	_hold(i, minf(1.0, u * 7.0), Vector3(tip.x, tip.y, h.ground(tip) + 13.0), Vector3(lean.x, lean.y, -0.04), 0.2, 0.7)
	if u < 1.0:
		var m: float = arc.mid
		var lo := minf(angle_difference(m, was), angle_difference(m, a)) - 0.09
		var hi := maxf(angle_difference(m, was), angle_difference(m, a)) + 0.09
		brain.land("arc" + n, func(x: Vector2):
			var r := x.distance_to(p)
			var b := angle_difference(m, (x - p).angle())
			return r > INNER and r < REACH + 18.0 and b > lo and b < hi, bite() * 0.8 * (1.0 if not broken("c" + n) else 0.7), p, 56.0)
		_plough(d, d.orthogonal() * -sd, a)
	if s > w + long + 0.10:
		_loose(i)
		arc = {}
		return true
	return false

## What a claw flat along the ground pushes in front of it.
func _plough(d: Vector2, side: Vector2, a: float):
	var tip := p + d * (REACH - 26.0)
	if lake.on(tip):
		if _tick(1.0 / 60.0, 0.09):
			lake.wave(tip, 0.45)
		return
	if h.bed == null:
		return
	for n in range(4):
		var e: Vector2 = p + d * rng.randf_range(REACH * 0.55, REACH)
		h.bed.grain(side.y > 0.0, e, 3.0, side * rng.randf_range(60.0, 200.0), rng.randf_range(50.0, 170.0))
	h.bed.live(h.SandBed.HEAP, p + d * 225.0 + side * 16.0, Vector2(74, 17), 9.0, 0.0, a)
	if arc.is_empty() or absf(a - float(arc.cut)) > 0.11:
		if not arc.is_empty():
			arc.cut = a
		for r in [REACH - 12.0, REACH - 62.0]:
			h.bed.leave(h.SandBed.TROUGH, p + d * r, Vector2(25, 13), 3.0, 6.0, 7.0, a + PI * 0.5)
		h.bed.puff(true, tip, 5.0, 40.0, side * 50.0, 18.0, 1.0)

# ------------------------------------------------------------- it runs

func _column(at: Vector2, r: float) -> Dictionary:
	for s in h.slabs:
		if int(s.state) < 2 and (((s.p as Vector2) - at) / Vector2(1.0, 0.9)).length() < r:
			return s
	return {}

## It turns its side to you, digs in, and goes.
func _st_scuttle(dt: float):
	if line.is_empty():
		pose("walk")
		var at := _perch(330.0)
		var side := _face() + PI * 0.5 * (1.0 if angle_difference(yaw, _face() + PI * 0.5) * angle_difference(yaw, _face() + PI * 0.5) < angle_difference(yaw, _face() - PI * 0.5) * angle_difference(yaw, _face() - PI * 0.5) else -1.0)
		_go(dt, at, side, PACE * 1.5, 3.6)
		if (p.distance_to(at) < 80.0 or mt > 1.5) and mt > 0.3:
			line = {"a": p, "d": (_lead(0.35) - p).normalized(), "l": 0.0, "v": 0.0, "s": 1.0 if angle_difference(yaw, _face()) > 0.0 else -1.0}
			mt = 0.0
			h.sound("vc_raise", 0.0)
		return
	var w := warn() * 1.0
	var d: Vector2 = line.d
	var sd: float = line.s                                # which of its sides goes first
	if mt < w:
		var u := mt / w
		if u < 0.62:
			line.d = d.lerp((_lead(0.3) - p).normalized(), minf(1.0, dt * 5.0)).normalized()
			d = line.d
			var far := 0.0
			while far < 720.0 and (h.field as Rect2).grow(-124.0).has_point(p + d * (far + 20.0)):
				far += 20.0
			line.l = maxf(far, 140.0)
		pose("side", {"z": 44.0 - 14.0 * u, "roll": -0.16 * sd * u, "m": 0.3 + 0.5 * u})
		tight = 0.3 + 0.7 * u
		_go(dt, (line.a as Vector2) - d * 44.0 * u, d.angle() - sd * PI * 0.5, 80.0, 4.0)
		if _tick(dt, 0.09):                              # its feet drum
			var i := rng.randi() % 8
			_kick("z", 14.0)
			h.sound("vc_step", -14.0 + 8.0 * u)
			if h.bed != null:
				h.bed.puff(true, Vector2(feet[i].at.x, feet[i].at.y), 3.0, 24.0, -d * 60.0, 12.0, 0.8)
		if mt > w - 0.24 and brain.once("tell"):
			_tell(1.0)
		return
	pose("run", {"roll": 0.10 * sd})
	brisk = 1.6
	if brain.once("go"):
		h.sound("vc_scuttle", 3.0)
	var on := (p - (line.a as Vector2)).dot(d)
	line.v = move_toward(float(line.v), RUN_V if on < float(line.l) - 90.0 else 90.0, dt * (2600.0 if on < float(line.l) - 90.0 else 2100.0))
	vel = d * float(line.v)
	yaw_v = 0.0
	yaw = rotate_toward(yaw, d.angle() - sd * PI * 0.5, dt * 3.0)
	p = h.inside(p + vel * dt, 118.0)
	h.quake(0.32, p, 520.0)
	if float(line.v) > 180.0:
		var a := p - d * 40.0
		var b := p + d * 150.0
		brain.land("run", func(x): return Geometry2D.get_closest_point_to_segment(x, a, b).distance_to(x) < RUN_R, bite() * 0.95, p, 60.0)
		var s := _column(p + d * 118.0, 84.0)
		if not s.is_empty():
			_jam(s, d)
			return
		if h.bed != null and not lake.on(p):
			for k in [-1.0, 1.0]:
				h.bed.grain(k > 0.0, p + d.orthogonal() * k * 80.0, 3.0, d.orthogonal() * k * rng.randf_range(40, 150) + d * 90.0, rng.randf_range(40.0, 170.0))
			if _tick(dt, 0.05):
				h.bed.puff(true, p - d * 60.0 + d.orthogonal() * rng.randf_range(-70, 70), 6.0, 54.0, -d * 50.0, 16.0, 1.2)
		elif _tick(dt, 0.08):
			lake.burst(p + d * 90.0 + d.orthogonal() * rng.randf_range(-70, 70), 0.55)
	if on > float(line.l) - 14.0 or float(line.v) <= 95.0 and mt > w + 0.3 or mt > w + 2.4:
		_next()

func _jam(s: Dictionary, d: Vector2):
	h.hit_crag(s, d)
	h.sound("vc_smash", 4.0)
	h.quake(1.3, s.p, 900.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.09)
	vel = -d * 120.0
	_kick("roll", 2.0 * float(line.s))
	_kick("pet", 5.0)
	brain.stop()
	h.sound("vc_hurt", 0.0)
	_open_up("jammed")
	sc.g.notify("It ran into the rock, and its shell has sprung open!", Color("#ffcf4a"))

# -------------------------------------------------------------- it erupts

## A lump of lava on its way from the crater to a place on the ground.
func _bomb(at: Vector2, w: float, wait := 0.0, r := BOMB_R, id := ""):
	bombs.append({"p": h.inside(at, 10.0), "t": -wait, "w": w, "r": r, "id": id if id != "" else "bomb%d" % rng.randi(), "k": rng.randi() % 2, "a": rng.randf() * TAU, "s": rng.randf_range(0.9, 1.25) * r / BOMB_R})

## Fire out of its crater.
func _spout(k: float):
	var c := Body.crater(o)
	sc.acts.seqs.append({"n": N + "jet_", "k": 6, "p": Vector2(c.x, c.y), "z": c.z - 14.0, "a": rng.randf() * TAU, "sc": k, "t0": sc.t, "dur": 0.75 + 0.2 * k, "vz": 30.0, "loop": 0.0, "order": 90.0})
	sc.acts._trim()
	for i in range(int(8 * k)):
		_ember(Vector2(c.x, c.y), c.z, 240.0 * k)
	glow = maxf(glow, 0.9)

func _st_bombs(dt: float):
	if brain.once("near"):
		h.sound("vc_rumble", -2.0)
	var w := warn() * 0.85
	var n := 6 if h.tier() < 5 else 8
	var gap := 0.30
	var s := mt - w
	_go(dt, _perch(330.0), _face(), 130.0, 1.4)
	if s < 0.0:
		var u := mt / w
		pose("brace", {"z": 46.0 - 16.0 * u, "pet": 0.05 + 0.10 * absf(sin(mt * 13.0)) * u})
		glow_to = 0.2 + 0.7 * u
		tight = u
		if _tick(dt, 0.12):
			_smoke(0.9)
		return
	pose("spit", {"pet": 0.22, "m": 0.3, "z": 42.0})
	glow_to = 0.9
	for i in range(n):
		if s >= i * gap and brain.once("b%d" % i):
			var at := _lead(0.75) if i % 2 == 0 else (sc.player.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 130.0)
			_bomb(at, maxf(0.95, w))
			_spout(0.55)
			h.sound("vc_bomb", -2.0)
			_kick("z", -42.0)
			_kick("pet", 2.0)
	if s > n * gap + 0.55:
		_next()

## All of it: it digs in, its shell jumps and rattles, and then it goes off. A
## ring of bombs comes down round where you stood, and then the middle.
func _st_erupt(dt: float):
	var w := warn() * 1.45
	if mt < w:
		var u := mt / w
		_go(dt, _perch(270.0) if u < 0.5 else p, _face(), 150.0, 1.6)
		pose("brace", {"z": 44.0 - 20.0 * u, "pet": 0.16 * u * absf(sin(mt * (9.0 + 12.0 * u)))})
		glow_to = u
		tight = u
		h.quake(0.35 * u, sc.player.p, 900.0)
		if brain.once("rumble"):
			h.sound("vc_rumble", 3.0)
		if _tick(dt, 0.10):
			_smoke(1.2)
		if mt > w - 0.26 and brain.once("tell"):
			_tell(2.0)
		return
	pose("blow")
	glow_to = 1.0
	brisk = 1.5
	vel = Vector2.ZERO
	var s := mt - w
	if brain.once("boom"):
		h.sound("vc_boom", 5.0)
		h.quake(1.6, p, 1200.0)
		sc.feel.hold = maxf(float(sc.feel.hold), 0.07)
		_kick("z", -90.0)
		_kick("pet", 16.0)
		var c: Vector2 = h.inside(_lead(0.2), 40.0)
		erupt_at = c
		var f := 1.05 + 0.25 * (warn() - 0.84)
		var a0 := rng.randf() * TAU
		for i in range(7):                               # round you ...
			_bomb(c + Vector2.from_angle(a0 + TAU * i / 7.0) * 112.0, f, 0.03 * i, 44.0, "round")
		_bomb(c, f, 0.78, 66.0)                          # ... and then on you
		for i in range(6):
			_bomb(c + Vector2.from_angle(a0 + 0.4 + TAU * i / 6.0) * rng.randf_range(230.0, 330.0), f, rng.randf_range(0.0, 0.9), 34.0)
	for i in range(5):
		if s > 0.24 * i and brain.once("j%d" % i):
			_spout(1.7 - 0.2 * i)
	h.quake(0.4, sc.player.p, 900.0)
	if s > 1.15:
		_next()
var erupt_at := Vector2.ZERO

func _bombs(dt: float):
	for x in bombs:
		x.t = float(x.t) + dt
		if float(x.t) >= float(x.w):
			var c: Vector2 = x.p
			x.done = true
			brain.land(x.id, func(y): return y.distance_to(c) < float(x.r), bite() * 0.52, c, 26.0)
			h.sound("vc_splash", -5.0 if float(x.r) < 60.0 else 1.0)
			h.quake(0.35 * float(x.r) / BOMB_R, c, 480.0)
			lake.burst(c, 0.5 * float(x.r) / BOMB_R)
			lake.pool(c, float(x.r) * 0.9, h.by_tier([5.5, 7.0, 8.5]))
	bombs = bombs.filter(func(x): return not x.has("done"))

# -------------------------------------------------------- what the lava does

## The lava nearest to a place that is deep enough to hide it.
func _depths(at: Vector2) -> Vector2:
	var best := INF
	var out: Vector2 = h.lair
	for c in lake.lamps + [h.lair]:
		if lake.deep(c) > 58.0 and (h.field as Rect2).grow(-90.0).has_point(c):
			var d: float = c.distance_to(at)
			if d < best:
				best = d
				out = c
	return out

func _st_dive(dt: float):
	if not brain.told.has("in"):                         # into the lava, wherever that is
		var c := _depths(p)
		pose("walk")
		_go(dt, c, _face(), PACE * 1.8, 1.8)
		if p.distance_to(c) < 46.0 or mt > 2.6 and lake.deep(p) > 20.0 or mt > 4.0:
			brain.once("in")
			mt = 0.0
			h.sound("vc_dive", 2.0)
			_kick("z", 40.0)
		return
	if not brain.told.has("up"):
		pose("sleep", {"z": -112.0})
		brisk = 1.1
		glow_to = 0.8
		vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 6.0))
		if mt < 0.9:
			if _tick(dt, 0.12):
				lake.wave(p + Vector2.from_angle(rng.randf() * TAU) * 90.0, 0.5)
			if mt > 0.35 and brain.once("splash"):
				lake.burst(p, 1.5)
			return
		under = true
		if brain.once("route"):
			dive_to = _depths(_lead(0.6))
			dive_from = p
		var long := clampf(dive_from.distance_to(dive_to) / 640.0, 0.35, 1.7)
		var u := clampf((mt - 0.9) / long, 0.0, 1.0)
		p = dive_from.lerp(dive_to, smoothstep(0.0, 1.0, u))
		yaw = _face()
		if _tick(dt, 0.07):                              # you can see where it is
			if lake.on(p):
				lake.wave(p, 0.6)
			elif h.bed != null:
				h.bed.leave(h.SandBed.HEAP, p, Vector2(70, 50), 10.0, 0.0, 0.9)
				h.bed.puff(true, p, 4.0, 40.0, Vector2.ZERO, 26.0, 0.9)
				_ember(p, h.ground(p), 120.0)
			h.quake(0.35, p, 700.0)
		if u >= 1.0 and brain.once("up"):
			mt = 0.0
			_plant()
			h.sound("vc_rumble", 0.0)
		return
	var w := warn() * 0.95
	if mt < w:                                           # it boils there first
		var u := mt / w
		pose("sleep", {"z": -112.0 + 26.0 * u})
		glow_to = 1.0
		tight = u
		h.quake(0.4 * u, p, 900.0)
		if _tick(dt, 0.10):
			lake.wave(p + Vector2.from_angle(rng.randf() * TAU) * 80.0 * u, 0.5 + 0.5 * u)
		if mt > w - 0.24 and brain.once("tell"):
			_tell(2.0)
		return
	under = false
	pose("cry", {"z": 62.0})
	brisk = 1.9
	_turn_to(dt, _face(), 2.0)
	if brain.once("out"):
		_unfold(0.3)
		h.sound("vc_wake", 4.0)
		h.quake(1.4, p, 1000.0)
		_kick("z", 160.0)
		var c := p
		brain.land("wave", func(x): return x.distance_to(c) < WAVE_R, bite() * 0.85, c, 60.0)
		for i in range(8):
			lake.burst(p + Vector2.from_angle(TAU * i / 8.0) * rng.randf_range(100.0, 170.0), rng.randf_range(0.8, 1.3))
		for i in range(5):
			_bomb(p + Vector2.from_angle(TAU * i / 5.0 + rng.randf()) * rng.randf_range(260.0, 340.0), 0.95, 0.1 * i, 34.0)
	if mt > w + 1.1:
		_next()
var dive_to := Vector2.ZERO
var dive_from := Vector2.ZERO

## Both claws down into the lava, or the ground where there is none, and a
## wall of it comes over the land.
func _st_tide(dt: float):
	var w := warn() * 1.2
	if not brain.told.has("set"):
		pose("walk")
		var at := _perch(360.0)
		_go(dt, at, _face(), PACE * 1.5, 2.2)
		if p.distance_to(at) < 60.0 or mt > 1.5:
			brain.once("set")
			mt = 0.0
			h.sound("vc_raise", 0.0)
		return
	if mt < w:
		var u := mt / w
		pose("scoop", {"z": 42.0 - 12.0 * u, "pitch": -0.04 - 0.10 * u, "x0": 88.0 - 26.0 * u, "x1": 88.0 - 26.0 * u})
		tight = u
		if u < 0.7:
			line = {"a": p + fwd() * 60.0, "d": (_lead(0.3) - p).normalized(), "l": SURGE_L, "tide": true}
		_go(dt, p, (line.d as Vector2).angle(), 0.0, 2.2)
		glow_to = 0.7 * u
		if _tick(dt, 0.12):
			for s in [-1.0, 1.0]:
				var c: Vector2 = p + fwd() * 130.0 + fwd().orthogonal() * s * 120.0
				if lake.on(c):
					lake.wave(c, 0.6)
				else:
					h.burst(c, 3, 0.5, 1.0)
		if mt > w - 0.24 and brain.once("tell"):
			_tell(2.0)
		return
	pose("heave" if mt < w + 0.7 else "stand")
	brisk = 1.9
	if brain.once("go"):
		h.sound("vc_surge", 4.0)
		h.quake(1.0, p, 900.0)
		_kick("pitch", 1.0)
		lake.surge = {"a": line.a, "d": line.d, "wide": SURGE_W, "x": 40.0, "long": 210.0, "k": 1.0, "id": "tide%d" % rng.randi()}
		line = {}
	if mt > w + 1.15:
		_next()

func _surge(dt: float):
	var s: Dictionary = lake.surge
	if s.is_empty():
		return
	var was: float = s.x
	s.x = was + SURGE_V * dt
	s.k = clampf((SURGE_L - float(s.x)) / 130.0, 0.0, 1.0)
	var a: Vector2 = s.a
	var d: Vector2 = s.d
	if float(s.k) <= 0.0:
		lake.surge = {}
		return
	if float(s.x) < SURGE_L - 90.0:
		brain.land(s.id, func(x: Vector2):
			var on := (x - a).dot(d)
			return on > was - 20.0 and on < float(s.x) + 10.0 and absf((x - a).dot(d.orthogonal())) < SURGE_W - 8.0 and not sheltered(x, a, d), bite() * 0.72, sc.player.p - d * 20.0, 46.0)
	h.quake(0.35, a + d * float(s.x), 600.0)
	if _tick(dt, 0.06):
		var c: Vector2 = a + d * float(s.x) + d.orthogonal() * rng.randf_range(-SURGE_W, SURGE_W)
		_ember(c, h.ground(c) + 10.0, 120.0, d * 80.0)

## Is there a column between you and what is coming along d?
func sheltered(x: Vector2, a: Vector2, d: Vector2) -> bool:
	for s in h.slabs:
		if int(s.state) < 2:
			var c: Vector2 = s.p
			if (c - a).dot(d) < (x - a).dot(d) + 6.0 and (x - c).dot(d) < 130.0 and absf((x - c).dot(d.orthogonal())) < 50.0:
				return true
	return false

## A stream from its mouth, from one side to the other.
func _st_spray(dt: float):
	if not _near(dt, 260.0):
		return
	var w := warn() * 1.05
	var long := 1.5
	if brain.once("arc"):
		var s := 1.0 if rng.randf() < 0.5 else -1.0
		var a := _face()
		jet = {"mid": a, "a0": a + s * 1.15, "a1": a - s * 1.15, "a": a + s * 1.15, "on": false, "s": s}
	if jet.is_empty():
		_next()
		return
	if mt < w:
		var u := mt / w
		pose("swell", {"pitch": 0.05 + 0.13 * u, "m": 0.15 * u})
		tight = u
		glow_to = 0.8 * u
		_go(dt, p, float(jet.a0), 0.0, 2.0)
		if _tick(dt, 0.14):
			var c := Body.point(o, Vector3(70, 0, -10))
			_ember(Vector2(c.x, c.y), c.z, 30.0)
		if mt > w - 0.24 and brain.once("tell"):
			_tell(1.0)
		return
	var u := clampf((mt - w) / long, 0.0, 1.0)
	pose("spit", {"m": 1.0 if u < 1.0 else 0.4})
	if u < 1.0:
		if brain.once("go"):
			h.sound("vc_spray", 3.0)
		var was: float = jet.a
		jet.on = true
		jet.a = lerpf(float(jet.a0), float(jet.a1), u)
		_go(dt, p, float(jet.a), 0.0, 3.4)
		var m: float = jet.mid
		var lo := minf(angle_difference(m, was), angle_difference(m, float(jet.a))) - 0.07
		var hi := maxf(angle_difference(m, was), angle_difference(m, float(jet.a))) + 0.07
		brain.land("spray", func(x: Vector2):
			var b := angle_difference(m, (x - p).angle())
			return x.distance_to(p) < SPRAY_L and x.distance_to(p) > 70.0 and b > lo and b < hi and not sheltered(x, p, (x - p).normalized()), bite() * 0.62, p, 34.0)
		var d := Vector2.from_angle(float(jet.a))
		for i in range(2):
			var c := p + d * rng.randf_range(150.0, SPRAY_L)
			_ember(c, h.ground(c) + 6.0, 110.0, d * 40.0)
		if _tick(dt, 0.17):
			lake.pool(p + d * (SPRAY_L - 26.0), 25.0, 3.6)
	else:
		jet.on = false
	if mt > w + long + 0.4:
		jet = {}
		_next()

## It beats the ground, and the ground bursts in bands: every other one, and
## then those between.
func _st_rings(dt: float):
	if not _near(dt, 215.0):
		return
	var w := warn() * 1.2
	if mt < 0.42:
		pose("both")
		tight = 0.7
		_go(dt, p, _face(), 0.0, 1.4)
		return
	if brain.once("pound"):
		var c := p
		h.sound("vc_smash", 3.0)
		h.quake(1.0, p, 900.0)
		_kick("z", -60.0)
		_kick("pitch", -1.4)
		for i in range(2):
			var at := p + fwd().rotated(0.62 * (1.0 if i == 0 else -1.0)) * 190.0
			_ground_hit(at, 0.8)
		var first := rng.randi() % 2
		for i in range(4):
			bands.append({"p": c, "t": -w - (0.92 if i % 2 != first else 0.0), "w": w if i % 2 == first else 0.92, "i": i, "id": "band%d" % rng.randi()})
			if h.tier() >= 5 and i % 2 == first:
				bands.append({"p": c, "t": -w - 1.78, "w": 0.86, "i": i, "id": "band%d" % rng.randi()})
	pose("brace", {"z": 34.0})
	brisk = 1.5 if mt < 0.7 else 1.0
	vel = Vector2.ZERO
	yaw_v = 0.0
	glow_to = 0.8
	tight = 0.5
	h.quake(0.2, p, 700.0)
	if mt > 0.42 + w + (2.0 if h.tier() >= 5 else 1.15):
		_next()

func _bands(dt: float):
	for x in bands:
		var was := float(x.t)
		x.t = was + dt
		if was < 0.0 and float(x.t) >= 0.0:
			var c: Vector2 = x.p
			var lo: float = BANDS[x.i]
			var hi: float = BANDS[int(x.i) + 1]
			brain.land(x.id, func(y): return y.distance_to(c) > lo + 7.0 and y.distance_to(c) < hi - 7.0, bite() * 0.62, c, 0.0)
			if brain.once("bang%d" % int(round(mt * 10.0))):
				h.sound("vc_boom", -3.0)
			h.quake(0.6, sc.player.p, 800.0)
			var m := (lo + hi) * 0.5
			var n := int(m / 30.0)
			for k in range(n):
				var at := c + Vector2.from_angle(TAU * (k + 0.35 * sin(k * 5.1 + x.i)) / n) * (m + 12.0 * sin(k * 3.3))
				if (h.field as Rect2).has_point(at) and sc.visible_at(at, 40.0):
					sc.acts.seqs.append({"n": N + "jet_", "k": 6, "p": at, "z": h.ground(at) - 6.0, "a": rng.randf() * TAU, "sc": rng.randf_range(0.5, 0.85), "t0": sc.t + rng.randf() * 0.12, "dur": 0.8, "vz": 0.0, "loop": 0.0, "order": 6.0})
					_ember(at, h.ground(at), 190.0)
					if h.bed != null and not lake.on(at):
						h.bed.leave(h.SandBed.HEAP, at, Vector2(34, 30), 8.0, 0.0, 3.0)
			sc.acts._trim()
	bands = bands.filter(func(x): return float(x.t) < 0.5)

# ------------------------------------------------------------ it has you

func _st_grab(dt: float):
	if not _near(dt, 235.0):
		return
	var w := warn() * 1.12
	if mt < w:
		var u := mt / w
		if u < 0.66:
			grab_at = _lead(0.2)
		pose("draw", {"x1": 70.0 - 14.0 * u, "h1": 14.0 + 22.0 * u, "a1": -0.35, "m": 0.4 + 0.6 * u, "pitch": 0.10 * u})
		tight = 0.2 + 0.8 * u
		_go(dt, grab_at - (grab_at - p).normalized() * 220.0, (grab_at - p).angle(), 170.0, 2.4)
		if u < 0.7 and _tick(dt, 0.2):
			h.sound("vc_click", -6.0 + 5.0 * u)
			_kick("o1", -6.0)
		if mt > w - 0.25 and brain.once("tell"):
			_tell(2.0)
			_kick("o1", 5.0)
		return
	var u := clampf((mt - w) / 0.14, 0.0, 1.0)
	pose("struck", {"x1": 118.0, "y1": 56.0, "h1": 0.0, "a1": -0.1, "o1": 0.0})
	brisk = 2.2
	_go(dt, grab_at - (grab_at - p).normalized() * 205.0, (grab_at - p).angle(), 330.0, 3.0)
	if mt < w + 0.5:
		var d := (grab_at - _shoulder(1)).normalized()
		_hold(1, u, Vector3(grab_at.x + d.x * 22.0, grab_at.y + d.y * 22.0, h.ground(grab_at) + 14.0), Vector3(d.x, d.y, -0.18), 0.1, 1.0 if u < 1.0 else 0.0)
	else:
		_loose(1)
	if u >= 1.0 and brain.once("shut"):
		h.sound("vc_grab", 2.0)
		h.quake(0.6, grab_at, 500.0)
		_ground_hit(grab_at, 0.5)
		if not sc.dead and not h.hold() and (sc.player.p as Vector2).distance_to(grab_at) < GRAB_R:
			if float(sc.player.roll) > 0.0:
				brain.dodged()
			elif broken("c1"):                           # nothing left to hold you with
				brain.land("butt", func(x): return x.distance_to(grab_at) < GRAB_R, bite() * 0.6, p, 50.0)
			else:
				_seize()
				return
	if mt > w + 0.9:
		_next()
var grab_at := Vector2.ZERO

func _seize():
	held = {"t": 0.0, "need": top * HOLD, "z": 0.0, "k": 0.0}
	sc.player.roll = 0.0
	line = {}
	_loose(1)
	h.sound("vc_click", 2.0)
	sc.hurt_flash = 1.0
	sc.g.notify("It has you! Shoot until it lets go", h.RED)

func _holding(dt: float):
	held.t = float(held.t) + dt
	held.k = minf(1.0, float(held.k) + dt * 1.5)
	var u: float = float(held.t) / HOLD_T
	pose("lift", {"roll": 0.06 * sin(t * 7.0), "h1": 74.0 + 8.0 * sin(t * 7.0) - 34.0 * u * u, "a1": 0.10 - 1.1 * u * u, "x1": 70.0 + 26.0 * u * u})      # and slowly round to its mouth
	tight = u
	glow_to = 0.7
	_go(dt, p, yaw, 0.0)
	if sc.dead:
		held = {}
	elif float(held.need) <= 0.0:
		_drop_you(true)
	elif float(held.t) >= HOLD_T:
		_drop_you(false)

## You hang from the points of its claw.
func _carried():
	var c := Body.claw_tip(o, 1)
	var at := Vector2(c.x, c.y)
	sc.player.p = h.inside(at, 14.0)
	held.z = maxf(0.0, c.z - h.ground(at) - 18.0) * smoothstep(0.0, 0.5, float(held.k))
	sc.player.moving = false

func _drop_you(cut: bool):
	held = {}
	var at: Vector2 = h.inside(p + fwd() * 265.0 + fwd().orthogonal() * rng.randf_range(-50, 50), 30.0)
	if lake.hole(at):
		at = lake.edge(at)
	sc.player.p = sc.clear_spot(at)
	sc.player.since_hit = 0.0
	if cut:
		h.sound("vc_hurt", 2.0)
		sc.g.notify("It let go! Now, while it reels", Color("#ffcf4a"))
		if float(part.c1) > 0.0:
			part.c1 = maxf(top * 0.004, float(part.c1) - top * 0.02)
		brain.stop()
		_kick("h1", 90.0)
		_open_up("spent")
	else:
		h.sound("vc_grab", 4.0)
		sc.hurt_player(bite() * 1.15, p, true)
		h.quake(0.9, at, 500.0)
		_next()

# ---------------------------------------------------- all of it at once

func _st_leap(dt: float):
	if not _near(dt, 260.0, 1.0):
		return
	var w := warn() * 0.95
	var fly := 0.62
	if mt < w:                                           # down, down, and
		var u := mt / w
		pose("crouch", {"z": 46.0 - 30.0 * u})
		tight = u
		leap_from = p
		leap_to = _lead(0.45)
		_go(dt, p, _face(), 0.0, 2.0)
		if mt > w - 0.2 and brain.once("tell"):
			_tell(2.0)
		return
	var s := mt - w
	if s < fly:
		if brain.once("off"):
			h.sound("vc_scuttle", 1.0)
			h.quake(0.8, p, 700.0)
			h.burst(p, 10, 1.2)
			_kick("z", 120.0)
		var u := s / fly
		if u < 0.45:
			leap_to = leap_to.lerp(_lead(0.3), minf(1.0, dt * 6.0))
		pose("air")
		brisk = 1.6
		up = 190.0 * sin(PI * pow(u, 0.85))
		p = h.inside(leap_from.lerp(leap_to, smoothstep(0.0, 1.0, u)), 110.0)
		vel = Vector2.ZERO
		return
	up = 0.0
	pose("flat" if s < fly + 0.75 else "stand")
	brisk = 2.4 if s < fly + 0.5 else 1.0
	if brain.once("thud"):
		_plant()
		_thud(p, 1.0)
		var c := p
		brain.land("leap", func(x): return x.distance_to(c) < FALL_R, bite() * 1.0, c, 70.0)
		rings.append({"p": p, "t": 0.0, "id": "leap"})   # whoever it fell on has had enough
	if s > fly + 1.05:
		_next()
var leap_from := Vector2.ZERO
var leap_to := Vector2.ZERO

func _thud(at: Vector2, k: float):
	h.sound("vc_crash", 4.0)
	h.quake(1.5 * k, at, 1000.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.07)
	_kick("z", -120.0)
	_kick("pet", 7.0)
	if lake.on(at):
		for i in range(6):
			lake.burst(at + Vector2.from_angle(TAU * i / 6.0) * 110.0, 1.1 * k)
	elif h.bed != null:
		h.bed.leave(h.SandBed.HOLE, at, Vector2(128, 98), 13.0, 13.0, 14.0)
		h.bed.crown(at, 108.0, 1.4 * k)

## Both claws out, and round.
func _st_spin(dt: float):
	if not _near(dt, 270.0, 1.2):
		return
	var w := warn() * 1.1
	var turns := 2.0
	if brain.once("way"):
		spin_way = 1.0 if rng.randf() < 0.5 else -1.0
		spun = 0.0
	if mt < w:
		var u := mt / w
		pose("wings", {"z": 44.0 - 8.0 * u, "roll": 0.08 * spin_way * u})
		tight = u
		_go(dt, p, yaw - spin_way * 0.9 * u, 0.0, 0.9)
		if mt > w - 0.24 and brain.once("tell"):
			_tell(2.0)
		return
	pose("wings", {"pitch": -0.03})
	if spun < TAU * turns:
		var v := 4.1 * minf(1.0, (mt - w) * 3.0 + 0.2) * clampf((TAU * turns - spun) / 1.2, 0.25, 1.0)
		var was := yaw
		yaw = wrapf(yaw + spin_way * v * dt, -PI, PI)
		yaw_v = 0.0
		spun += v * dt
		vel = vel.lerp(((sc.player.p as Vector2) - p).limit_length(1.0) * 105.0, minf(1.0, dt * 2.5))
		_move(vel * dt)
		if int(spun / PI) != int((spun - v * dt) / PI) or brain.once("whoosh"):
			h.sound("vc_sweep", 1.0)
		for i in range(2):
			var side := 1.24 * (1.0 if i == 0 else -1.0)
			var a0 := was + side
			var a1 := yaw + side
			brain.land("spin%d_%d" % [i, int(spun / TAU)], func(x: Vector2):
				var b := (x - p).angle()
				var r := x.distance_to(p)
				return r > INNER and r < REACH - 14.0 and minf(absf(angle_difference(a0, b)), absf(angle_difference(a1, b))) < 0.12, bite() * 0.66, p, 50.0)
			if _tick(dt, 0.03):
				_plough(Vector2.from_angle(a1), Vector2.from_angle(a1).orthogonal() * spin_way, a1)
		brain.once("spinning")
		mt = minf(mt, w + 1.0)
		return
	pose("spent", {"roll": 0.10 * sin(mt * 9.0)})
	vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 6.0))
	if mt > w + 1.5:
		_next()
var spin_way := 1.0
var spun := 0.0

# --------------------------------------------------------------- openings

func _open_up(k: String):
	if sc.spare_mags() <= 0 and int(sc.player.ammo) < int(sc.stats().mag) / 2:
		_mags()
	brain.fresh()
	wane = _long(k)
	line = {}
	if k == "stuck" and grip[0].is_empty():
		k = "spent"
	if k != "stuck":
		_let_all()
		h.sound("vc_tired", 0.0)
	else:
		_loose(1)
		grip[0].erase("off")
		stuck_at = grip[0].tip
		h.sound("vc_crack", -4.0)
	_to(k)
var stuck_at := Vector3.ZERO

func _mags():
	sc.g.loadout.restock(false)
	sc.g.notify("Your ship dropped you full magazines", Color("#8fe07a"))

func _long(k: String) -> float:
	return float(OPENS[k]) * h.by_tier(OPEN) * (1.25 if k == "open" and h.read("wreck") else 1.0)

## Its back stands open and burning; it paws at the slabs and can't shut them.
func _op_open(dt: float):
	var b := sin(mt * 4.6)
	var try_ := maxf(0.0, sin(mt * 2.1)) * 0.22
	pose("open", {"z": 25.0 + 2.6 * b, "pet": 0.95 - try_, "roll": 0.05 * sin(mt * 1.9), "m": 0.6 + 0.3 * b})
	glow_to = 1.0
	_go(dt, p, _face(), 0.0, 0.35)
	if _tick(dt, 0.25):
		_smoke(0.8)
	if wane <= 0.5 and brain.once("shutting"):
		h.sound("vc_crack", -2.0)
	if wane <= 0.5:
		want.pet = 0.0
	if wane <= 0.0:
		_kick("pet", -3.0)
		_next()

## The big claw is in the ground to the wrist: it hauls, and hauls, and then it's out.
func _op_stuck(dt: float):
	var pull := maxf(0.0, sin(mt * 4.6)) * (1.0 if wane > 0.4 else 1.6)
	pose("stuck", {"pitch": -0.12 + 0.20 * pull, "z": 38.0 + 10.0 * pull, "roll": 0.05 + 0.08 * sin(mt * 4.6)})
	tight = pull
	vel = Vector2.ZERO
	yaw_v = lerpf(yaw_v, 0.0, minf(1.0, dt * 4.0))
	if not grip[0].is_empty():
		grip[0].tip = stuck_at + Vector3(0, 0, 6.0 * pull)
	if pull > 0.8 and _tick(dt, 0.4):
		h.sound("vc_step", -5.0)
		h.stones_fly(Vector2(stuck_at.x, stuck_at.y), 2)
	if wane <= 0.0 or grip[0].is_empty():
		if not grip[0].is_empty():
			h.stones_fly(Vector2(stuck_at.x, stuck_at.y), 9)
			_loose(0)
		_kick("pitch", 1.5)
		_kick("h0", 120.0)
		_next()

func _op_jammed(dt: float):
	pose("jammed", {"roll": 0.30 + 0.05 * sin(mt * 6.0), "pet": 0.50 + 0.08 * sin(mt * 9.0), "h1": 40.0 + 14.0 * sin(mt * 5.0)})
	_reel(dt)

func _op_burst(dt: float):
	pose("burst", {"roll": 0.12 * sin(mt * 3.3), "z": 26.0 + 3.0 * sin(mt * 5.0)})
	_reel(dt)

func _reel(dt: float):
	glow_to = 0.85
	vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 4.0))
	_move(vel * dt)
	yaw_v = lerpf(yaw_v, 0.0, minf(1.0, dt * 3.0))
	if _tick(dt, 0.3):
		_smoke(0.7)
		_kick("z", rng.randf_range(8.0, 24.0))
	if wane <= 0.0:
		brain.stop()
		_to("rise")

func _op_spent(dt: float):
	var b := sin(mt * 5.2)
	pose("spent", {"z": 30.0 + 2.5 * b, "roll": 0.04 * sin(mt * 2.1), "m": 0.6 + 0.3 * b, "pet": 0.24 + 0.05 * b})
	glow_to = 0.55
	_go(dt, p, _face(), 0.0, 0.5)
	if wane <= 0.0:
		_next()

func _st_rise(dt: float):
	pose("stand")
	_go(dt, p, _face(), 0.0, 1.3)
	if brain.once("up"):
		h.sound("vc_roar", -2.0)
		_kick("z", 60.0)
	if mt > 0.8:
		_next()

# ------------------------------------------------------ it turns, runs, ends

## Past the middle: it rears up, and the lake comes up with it.
func _st_break(dt: float):
	if mt < 3.4 and not brain.told.has("cry") and lake.deep(p) < 10.0 and mt < 1.6:
		pose("walk")                                      # back to the lake first
		_go(dt, _depths(p), _face(), PACE * 2.0, 2.0)
		return
	if brain.once("cry"):
		mt = 1.6
		h.sound("vc_roar", 4.0)
		h.quake(1.2, sc.player.p, 1200.0)
		lake.flood(1.0)
		sc.g.notify("The lava is rising. Keep off the shore", h.RED)
	var u := mt - 1.6
	pose("cry", {"roll": 0.08 * sin(mt * 6.0), "z": 58.0 + 5.0 * sin(mt * 5.0)})
	tight = 0.8
	glow_to = 1.0
	_go(dt, p, _face(), 0.0, 0.8)
	for i in range(6):
		if u > 0.2 + 0.34 * i and brain.once("s%d" % i):
			_spout(1.1)
			h.sound("vc_bomb", -1.0)
			lake.burst(p + Vector2.from_angle(i * 2.4) * rng.randf_range(120.0, 190.0), 1.0)
			_bomb((sc.player.p as Vector2) + Vector2.from_angle(i * 2.4) * rng.randf_range(170.0, 280.0), 1.1, 0.0, 34.0)
	if u > 2.5:
		changed = true
		_mags()
		brain.stop()
		brain.recent = []
		_next()

func _run():
	brain.stop()
	_let_all()
	h.fled("run")
	_to("run")
	h.sound("vc_hurt", 2.0)
	sc.g.notify("It's hurt, and going back into the lava", Color("#ffcf4a"))

func bay_at() -> Vector2:
	return h.inside(h.lair + Vector2(0, 88), 120.0)

func _st_run(dt: float):
	var c := bay_at()
	if not brain.told.has("in"):
		var d := _depths(p)
		pose("run")
		_go(dt, d, _face(), PACE * 2.1, 2.0)
		if _tick(dt, 0.3):
			_smoke(1.0)
		if p.distance_to(d) < 50.0 or mt > 4.0:
			brain.once("in")
			mt = 0.0
			h.sound("vc_dive", 2.0)
		return
	pose("sleep", {"z": -112.0})
	vel = Vector2.ZERO
	if mt > 1.0:
		under = true
		p = p.move_toward(c, dt * 420.0)
		if _tick(dt, 0.10):
			if lake.on(p):
				lake.wave(p, 0.5)
			else:
				h.dust(p, 2.0, 0.8, 14.0)
	if mt > 2.0 and p.distance_to(c) < 10.0 and ((sc.player.p as Vector2).distance_to(c) < 520.0 or mt > 12.0):
		under = false
		_plant()
		h.to("last")
		_mags()
		_to("bay")

## Up it comes for the last time, and the pressure takes half its shell off.
func _st_bay(dt: float):
	glow_to = 1.0
	_turn_to(dt, _face(), 1.4)
	if mt < 0.9:
		pose("sleep", {"z": -60.0})
		tight = 1.0
		h.quake(0.5, p, 900.0)
		return
	pose("cry", {"pet": 0.6})
	brisk = 1.3
	if brain.once("up"):
		_unfold(0.45)
		h.sound("vc_wake", 3.0)
		for i in range(6):
			lake.burst(p + Vector2.from_angle(TAU * i / 6.0) * rng.randf_range(100.0, 160.0), 1.1)
	if mt > 1.9 and brain.once("bang"):
		blown = true
		h.sound("vc_boom", 5.0)
		h.sound("vc_roar", 3.0)
		h.quake(1.5, sc.player.p, 1000.0)
		_spout(1.8)
		var c := Body.crater(o)
		for i in range(22):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 260.0)
			sc.acts.bit("", Vector2(c.x, c.y), c.z, v, rng.randf_range(60.0, 260.0), 1.7, rng.randf_range(1.2, 2.6), N + "chip_%d" % (i % 4))
		sc.g.notify("It has blown its own shell open. It can't hide in there now", h.RED)
	if mt > 3.2:
		brain.stop()
		brain.recent = []
		_next()
var blown := false                                   # slabs it lost by itself

func _die():
	hp = 0.0
	brain.stop()
	held = {}
	rings = []
	bands = []
	bombs = []
	line = {}
	lake.surge = {}
	under = false
	up = 0.0
	_let_all()
	_to("dying")
	h.sound("vc_roar", 4.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.2)

## It rears up burning from end to end, and goes out.
func _st_dying(dt: float):
	vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 3.0))
	yaw_v = lerpf(yaw_v, 0.0, minf(1.0, dt * 2.0))
	if mt < 2.3:
		var u := mt / 2.3
		pose("cry", {"pet": 0.4 + 0.7 * u, "z": 60.0 + 6.0 * sin(mt * 11.0), "roll": 0.13 * sin(mt * 7.0) * u})
		tight = 1.0
		glow_to = 1.0
		if brain.once("shore"):                          # it dies on the land, if it can
			die_at = h.inside(_landfall(), 120.0)
		p = p.lerp(die_at, minf(1.0, dt * 1.6))
		vel = (die_at - p) * 1.2
		for i in range(5):
			if mt > 0.35 * i and brain.once("j%d" % i):
				_spout(1.0 + 0.2 * i)
				h.quake(0.6, p, 900.0)
				h.sound("vc_bomb", 0.0)
		return
	vel = Vector2.ZERO
	pose("dead")
	brisk = 1.3 if mt < 3.4 else 0.8
	glow_to = 0.55 if mt < 3.4 else 0.0
	if brain.once("go"):
		h.sound("vc_boom", 3.0)
	if float(q.z[0]) < 26.0 and brain.once("thud"):
		_plant()
		_thud(p, 1.2)
		for i in range(10):
			h.dust(p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 200.0), 4.0, rng.randf_range(1.0, 1.8), 18.0)
	if _tick(dt, 0.12):
		_smoke(1.3 if mt < 5.0 else 0.7)
	shut = mt > 4.4
	if mt > 6.2:
		_lie_dead()
		h.killed()
var die_at := Vector2.ZERO

## Dry ground for its claws at least.
func _landfall() -> Vector2:
	var e: Vector2 = lake.edge(p) if lake.deep(p) > -40.0 else p
	return p if lake.deep(p) < -40.0 else e + (e - p).normalized() * 70.0

func _lie_dead():
	_to("dead")
	taken = bool(h.terms.get("taken", false))
	if h.terms.has("lie"):
		var l: Array = h.terms.lie
		p = Vector2(float(l[0]), float(l[1]))
		yaw = float(l[2])
		for k in h.terms.get("broken", []):
			if part.has(k):
				part[k] = 0.0
	else:
		h.terms.broken = broken_parts()
		h.terms.lie = [p.x, p.y, yaw]
	hp = 0.0
	shut = true
	blown = true
	under = false
	up = 0.0
	glow = 0.0
	yaw_v = 0.0
	vel = Vector2.ZERO
	grip = [{}, {}]
	pose("dead")
	for k in q:
		q[k] = [want[k], 0.0]
	_plant()
	_settle()

func loot_at() -> Dictionary:
	if st != "dead" or taken:
		return {}
	var c := p + fwd() * 150.0
	if lake.deep(c) > -20.0:
		c = lake.edge(c)
	return {"p": sc.clear_spot(c)}

func loot() -> Array:
	taken = true
	h.terms.taken = true
	return sc.g.giants.loot(h.terms)

## You are back on your feet at the camp (giant_hunt.gd fall()): it starts this
## part of the fight again, what you broke stays broken.
func again():
	held = {}
	rings = []
	bands = []
	bombs = []
	line = {}
	lake.surge = {}
	lake.pools = []
	under = false
	up = 0.0
	_let_all()
	if h.phase == "last":
		hp = maxf(hp, top * FLEE)
	else:
		hp = maxf(hp, top * (HALF if changed else 1.0))
		if not changed:
			for k in ["c0", "c1"]:
				if broken(k):
					hp = minf(hp, top * maxf(HALF + 0.05, 1.0 - float(PART[k]) * 1.2))
	brain.stop()
	brain.recent = []
	brain.edge = 0.0
	p = bay_at() if h.phase == "last" else h.lair
	vel = Vector2.ZERO
	yaw = _face()
	_plant()
	_to("rise")
	mt = 0.3

# -------------------------------------------------------------- what runs on

func _effects(dt: float):
	_blows(dt)
	_bombs(dt)
	_bands(dt)
	_surge(dt)
	for i in range(2):                                   # a claw let go swings back to where it is carried
		if grip[i].has("off"):
			grip[i].w = float(grip[i].w) - dt / 0.34
			if float(grip[i].w) <= 0.0:
				grip[i] = {}
	for r in rings:
		var was: float = 60.0 + RING_V * float(r.t)
		r.t = float(r.t) + dt
		var now: float = 60.0 + RING_V * float(r.t)
		var c: Vector2 = r.p
		if now < RING_R:
			if was > FALL_R - 20.0:
				brain.land(r.id, func(x): return x.distance_to(c) > was - 12.0 and x.distance_to(c) < now + 8.0, bite() * 0.5, c, 40.0)
			if h.bed != null:                            # a swell of earth, never the same height twice
				var k := 1.0 - now / RING_R
				var n := 22
				for i in range(n):
					var a := Vector2.from_angle(TAU * (i + 0.3 * sin(i * 2.7)) / n)
					if lake.on(c + a * now):
						continue
					h.bed.live(h.SandBed.HEAP, c + a * now, Vector2(30.0 + 6.0 * sin(i * 1.9), now * 0.21), (13.0 + 4.0 * sin(i * 3.3)) * k + 3.0, 0.0, a.angle(), 0.1 + 0.03 * i)
					if i % 2 == 0:
						h.bed.grain(a.y > 0.0, c + a * now, 3.0, a * 130.0, rng.randf_range(50.0, 150.0) * (0.3 + k))
	rings = rings.filter(func(r): return 60.0 + RING_V * float(r.t) < RING_R)
	for i in range(2):                                   # each eye finds you by itself
		var e := Body.point(o, Vector3(Body.EYE.x, Body.EYE.y * (1.0 if i == 0 else -1.0), Body.EYE.z + 10.0)) if not o.is_empty() else Vector3.ZERO
		var d: Vector2 = (sc.player.p as Vector2) - Vector2(e.x, e.y)
		var to := Vector2(clampf(angle_difference(yaw, d.angle()), -1.2, 1.2), clampf(-atan2(e.z - 20.0, maxf(40.0, d.length())), -0.9, 0.4))
		if st in OPENS and st != "stuck":
			to = Vector2(0.9 * sin(t * 3.1 + i * 2.0), 0.5 * sin(t * 2.3 + i))
		look[i] = (look[i] as Vector2).lerp(to, minf(1.0, dt * (5.0 + 2.0 * i)))

# ------------------------------------------------------------------ hitting

func _spot(v: Vector3, key: String, r: float):
	var gz: float = h.ground(Vector2(v.x, v.y))
	spots.append([Vector2(v.x, v.y - (v.z - gz - sc.GUN_H) * sc.vox.view_tan), key, v, r])

func _aim_points():
	spots = []
	if o.is_empty() or under or float(q.z[0]) < -60.0:
		return
	for i in range(2):
		var b := Body.claw_bones(o, i)
		_spot((b[2] as Vector3) + (b[3] as Basis).x * 40.0 * Body.CLAW[i] * V, "c%d" % i, 40.0 if i == 0 else 33.0)
	_spot(Body.core_at(o), "core" if pet() > 0.15 or broken("back") or blown else "back", 52.0)
	_spot(Body.point(o, Vector3(62, 0, -10)), "face", 32.0)
	if not broken("eyes"):
		for s in [-1.0, 1.0]:
			_spot(Body.point(o, Vector3(66, 24.0 * s, 24)), "eyes", 15.0)
	for s in [-1.0, 1.0]:
		_spot(Body.point(o, Vector3(0, 62.0 * s, 8)), "shell", 44.0)

func pet() -> float:
	return clampf(float(q.pet[0]) / 0.9, 0.0, 1.0)

## How much of a round gets through there.
func soft(key: String) -> float:
	if h.phase == "wake" or st in ["break", "run", "bay", "dying"]:
		return 0.05
	var on: bool = st in OPENS
	match key:
		"c0", "c1":
			if broken(key):
				return 0.7 if on else 0.42
			if st == "stuck" and key == "c0":
				return 1.45
			return 1.0 if on else 0.60
		"core":
			return maxf(lerpf(0.12, 1.40, pet()), 0.55 if broken("back") else 0.42 if blown else 0.0)
		"back":
			return 0.24
		"face":
			return 0.95 if on else 0.36
		"eyes":
			return 0.9 if on else 0.45
	return 0.08

func _hit(a: Vector2, b: Vector2, from: Vector2, skip := []) -> Array:
	var best := INF
	var at: Array = []
	for x in spots:
		if skip.has(x[1]):
			continue
		var c := Geometry2D.get_closest_point_to_segment(x[0], a, b)
		if c.distance_to(x[0]) < float(x[3]):
			var d: float = (x[0] as Vector2).distance_to(from)
			if x[1] == "core":                           # it stands over the rest of it
				d -= 170.0
			elif x[1] == "shell":
				d += 60.0
			elif x[1] == "eyes":
				d -= 26.0
			elif st == "stuck" and x[1] == "c0":
				d -= 60.0
			if d < best:
				best = d
				at = x
	return at

func shot(b: Dictionary, to: Vector2):
	if not held.is_empty():                              # you can't miss from in there
		if bool(b.get("player", true)):
			held.need = float(held.need) - float(b.dmg)
			flash = maxf(flash, 0.3)
			sc.feel.mark("hit")
		b.life = -1.0
		return
	var x := _hit(b.p, to, b.p, b.get("wild", []))
	if x.is_empty():
		return
	var dir: Vector2 = (b.v as Vector2).normalized()
	var c: Vector2 = Geometry2D.get_closest_point_to_segment(x[0], b.p, to)
	var k := _strike(x, float(b.dmg) * (brain.bonus() if bool(b.get("player", true)) else 1.0))
	if k > 0.3:
		sc.acts.splash(c - dir * 10.0, dir.angle(), sc.GUN_H)
		sc.acts.chips(c - dir * 14.0, -dir, 2, sc.GUN_H, "vx_act_ember", 0.7)
	else:
		sc.acts.chips(c - dir * 14.0, -dir, 2, sc.GUN_H, N + "chip_0", 0.4)
	if int(b.get("pierce", 0)) > 0:
		b.pierce = int(b.pierce) - 1
		b.wild = b.get("wild", []) + [x[1]]
	else:
		b.life = -1.0

func on_line(a: Vector2, b: Vector2) -> bool:
	return not _hit(a, b, a).is_empty()

func _strike(x: Array, dmg: float) -> float:
	var key: String = x[1]
	var k := soft(key)
	if k > 0.4:
		sc.feel.mark("hit")
	var pc := "back" if key == "core" else key
	if key in ["core", "back"]:
		heat["core"] = 1.0 if k > 0.6 else 0.5
	elif part.has(key):
		heat[key] = 1.0 if k > 0.6 else 0.6
	flash = maxf(flash, 0.18 if k > 0.6 else 0.06)
	if part.has(pc) and not broken(pc) and st != "dying" and h.phase != "wake":
		var was := lost_slabs()
		part[pc] = float(part[pc]) - dmg * (k if key != "core" else minf(k, 0.8) * 0.5)      # the slabs take half of what goes past them
		if pc == "back" and lost_slabs() > was:
			_slab_off(lost_slabs())
		if broken(pc):
			_break(pc)
	_wound(dmg * k)
	return k

## How many of the five slabs are shot away.
func lost_slabs() -> int:
	return clampi(int(5.99 * (1.0 - maxf(0.0, float(part.back)) / (top * float(PART.back)))), 0, 5)

const SLABS := [1, 4, 2, 0, 3]                       # which goes when
func _slab_off(n: int):
	var i: int = SLABS[n - 1]
	var c := Body.point(o, Body.CONE + Vector3(cos(Body.PET[i]) * 40.0, -sin(Body.PET[i]) * 40.0, 30))
	h.sound("vc_crack", 0.0)
	for k in range(8):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 180.0)
		sc.acts.bit("", Vector2(c.x, c.y), c.z, v, rng.randf_range(40.0, 180.0), 1.5, rng.randf_range(1.0, 2.0), N + "chip_%d" % (k % 4))

func _wound(dmg: float):
	if st in ["dying", "dead"] or h.phase in ["run", "wake"]:
		return
	if h.phase == "fight":                               # it never runs from one half into the next
		var low := top * (FLEE if changed else HALF)
		if hp - dmg <= low and hp > low - 1.0:
			dmg = maxf(0.0, hp - low)
			if st in OPENS:
				wane = minf(wane, 0.6)
	hp -= dmg
	if hp <= 0.0:
		_die()

func _break(key: String):
	part[key] = 0.0
	h.sound("vc_crack", 3.0)
	h.sound("vc_hurt", 1.0)
	h.quake(0.9, sc.player.p)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	flash = 1.0
	for x in spots:
		if x[1] == key:
			var at: Vector3 = x[2]
			for i in range(12):
				sc.acts.bit("", Vector2(at.x, at.y), at.z, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 190.0), rng.randf_range(60.0, 220.0), 1.6, rng.randf_range(0.9, 1.9), N + "chip_%d" % (i % 4))
	sc.g.giants.on_break(h.terms, key)
	if key.begins_with("c"):
		if h.fighting() and h.phase != "run" and hp > 0.0 and st != "break":
			blows = []
			brain.stop()
			_open_up("burst")
			sc.g.notify("Its %s is cracked open. It's reeling!" % ("crusher" if key == "c0" else "cutter"), Color("#ffcf4a"))
	else:
		sc.g.notify(str({"back": "Its shell is in pieces: its back is never safe now", "eyes": "It's half blind: it only hits where you were"}[key]), Color("#ffcf4a"))

func swing(r: float, arc_: float, dmg: float) -> bool:
	if not held.is_empty():
		held.need = float(held.need) - dmg
		return true
	for x in spots:
		var c: Vector3 = x[2]
		var g := Vector2(c.x, c.y)
		var d := g - (sc.player.p as Vector2)
		if d.length() < r + float(x[3]) + (24.0 if x[1] == "core" else 0.0) and c.z - h.ground(g) < 118.0 and absf(angle_difference(sc.aim.angle(), d.angle())) < arc_ + 0.4:
			_strike(x, dmg * brain.bonus())
			return true
	return false

func blast(at: Vector2, r: float, dmg: float):
	if not held.is_empty():
		held.need = -1.0
		return
	var best := {}
	for x in spots:
		var c: Vector3 = x[2]
		var gd := Vector2(c.x, c.y).distance_to(at)
		if gd < r + float(x[3]) * 0.8 and (not best.has(x[1]) or gd < float(best[x[1]][0])):
			best[x[1]] = [gd, x]
	var n := best.size()
	for id in best:
		_strike(best[id][1], dmg * (1.0 - 0.5 * clampf(float(best[id][0]) / (r + 30.0), 0.0, 1.0)) * (0.9 if n < 3 else 0.55))

func _allies():
	if spots.is_empty() or not h.fighting():
		return
	for a in sc.allies:
		if a.down or sc.t < float(a.get("giant_t", 0.0)):
			continue
		var x: Array = spots[rng.randi() % spots.size()]
		var d: Vector2 = (x[0] as Vector2) - a.p
		if d.length() < 460.0:
			a.giant_t = sc.t + rng.randf_range(0.25, 0.5)
			a.face = d.angle()
			sc.bullets.append({"p": a.p + d.normalized() * 14.0, "o": a.p, "v": d.normalized() * 1100.0, "dmg": 9.0, "player": true, "from": a.p, "life": 0.5, "life0": 0.5, "col": Color("#ffd27a"), "shot": "tracer", "gun": ""})

func blocks(x: Vector2) -> bool:
	return not under and x.distance_to(p) < 80.0

## Its body and its claws are in your way.
func _push():
	if under or up > 30.0 or o.is_empty() or float(q.z[0]) < -40.0:
		return
	var f := fwd()
	var bars: Array = [[p + f * 12.0 - f.orthogonal() * 50.0, p + f * 12.0 + f.orthogonal() * 50.0, 72.0]]
	for i in range(2):
		var b := Body.claw_bones(o, i)
		var a: Vector3 = b[2]
		var c := Body.claw_tip(o, i)
		if a.z - h.ground(Vector2(a.x, a.y)) < 46.0 and (grip[i].is_empty() or float(grip[i].w) >= 1.0):
			bars.append([Vector2(a.x, a.y), Vector2(a.x, a.y).lerp(Vector2(c.x, c.y), 0.55), 22.0])
	for who in [sc.player] + sc.allies:
		if who.has("down") and bool(who.down) or is_same(who, sc.player) and (not held.is_empty() or sc.dead):
			continue
		for b in bars:
			var c: Vector2 = Geometry2D.get_closest_point_to_segment(who.p, b[0], b[1])
			var d: Vector2 = who.p - c
			if d.length() < float(b[2]):
				who.p = sc._move(who.p, ((d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * (float(b[2]) - d.length())).limit_length(9.0), 5.0)

# ----------------------------------------------------------------- drawing

## A great weight held up: a tremble that grows with the strain, over a slow heave.
func _shake(a: float) -> float:
	return tense * (0.5 * sin(t * 31.0 + a) + 0.3 * sin(t * 47.0 + a * 2.3) + 0.8 * sin(t * 7.3 + a))

func _settle():
	var x := {}
	for k in q:
		x[k] = float(q[k][0])
	var br := sin(t * (0.7 if st == "sleep" else 2.1 if not st in OPENS else 5.0)) if st != "dead" else 0.0
	var g: float = h.site_z(p)
	var way := Body.axes(yaw, x.pitch + 0.010 * _shake(0.4), x.roll + 0.014 * _shake(2.0))
	var at := Vector3(p.x, p.y, g + up + (x.z + 0.7 * br + 0.8 * _shake(1.0)) * V)
	var claw: Array = []
	var old: Array = o.get("claw", [])
	for i in range(2):
		var n := str(i)
		var s := 1.0 if i == 0 else -1.0
		var a: float = x["a" + n] + 0.02 * _shake(i * 2.0)
		var e: float = x["e" + n]
		var c: Array = [Vector3(x["x" + n], x["y" + n] * s, x["h" + n] + 0.8 * br + 1.6 * _shake(3.0 + i)), Vector3(cos(a) * cos(e), sin(a) * cos(e) * s, sin(e)), x["r" + n], x["o" + n] + 0.06 * _shake(5.0 + i)]
		if not grip[i].is_empty():
			var w := smoothstep(0.0, 1.0, float(grip[i].w))
			var r := Body.reach_to(at, way, i, grip[i].tip, grip[i].d, float(grip[i].roll), float(grip[i].open))
			c = [(c[0] as Vector3).lerp(r[0], w), ((c[1] as Vector3).lerp(r[1], w)).normalized(), lerpf(c[2], r[2], w), lerpf(c[3], r[3], w)]
		if not old.is_empty() and st != "dead":              # quick as it is, it is there in between
			c[0] = (old[i][0] as Vector3) + ((c[0] as Vector3) - (old[i][0] as Vector3)).limit_length(26.0)
			var turn_ := (old[i][1] as Vector3).angle_to(c[1])
			if turn_ > 0.34:
				c[1] = (old[i][1] as Vector3).slerp(c[1], 0.34 / turn_).normalized()
		claw.append(c)
	var lost := {}
	for i in range(2):
		if broken("c%d" % i):
			lost["c%d" % i] = true
	for i in range(maxi(lost_slabs(), 2 if blown else 0)):
		lost["p%d" % SLABS[i]] = true
	var pt: Array = []
	for i in range(5):
		pt.append(clampf(x.pet * [0.92, 1.08, 0.96, 1.12, 0.90][i] + (0.03 * _shake(i * 1.7) if x.pet > 0.03 or tense > 0.5 else 0.0), 0.0, 1.35))
	var was: Array = knees
	o = {"at": at, "way": way, "ground": h.ground, "order": p.y + up * 0.4, "feet": feet.map(func(f): return f.at), "claw": claw, "petal": pt, "core": clampf(glow + 0.05 * br, 0.0, 1.0), "mouth": x.m,
		"eyes": look, "tuck": tucked, "shut": shut or broken("eyes") and st != "sleep", "lost": lost, "flash": flash * 0.5, "heat": heat}
	knees = Body.knee_step(o, was, KNEE_V / 60.0)
	o.knees = knees

func marks() -> Array:
	var out: Array = []
	for x in blows:
		out.append({"p": x.p, "r": HIT_R[x.i], "k": clampf(float(x.t) / float(x.w), 0.0, 1.0), "id": x.id})
	for x in bombs:
		if float(x.t) > 0.0:
			out.append({"p": x.p, "r": float(x.r), "k": clampf(float(x.t) / float(x.w), 0.0, 1.0), "id": str(x.id) + str(x.a), "bomb": true})
	for r in rings:
		out.append({"p": r.p, "r": 60.0 + RING_V * float(r.t), "k": 1.0, "ring": true})
	for x in bands:
		if float(x.t) < 0.0 and float(x.t) > -float(x.w):
			out.append({"p": x.p, "r": BANDS[int(x.i) + 1], "in": BANDS[x.i], "k": 1.0 + float(x.t) / float(x.w), "nova": true, "band": true, "id": x.id})
	if not arc.is_empty():
		out.append({"p": p, "r": REACH + 10.0, "a0": arc.a0, "a1": arc.a1, "k": clampf(mt / (warn() * 1.02), 0.0, 1.0), "at": arc.a, "in": INNER})
	if not jet.is_empty():
		out.append({"p": p, "r": SPRAY_L, "a0": jet.a0, "a1": jet.a1, "k": clampf(mt / (warn() * 1.05), 0.0, 1.0), "at": jet.a, "in": 70.0, "jet": true})
	if not lake.surge.is_empty():
		var s: Dictionary = lake.surge
		out.append({"p": s.a, "r": SURGE_W, "k": 1.0, "nova": true, "surge": true, "d": s.d, "x": s.x, "id": s.id})
	match st:
		"snip":
			if line.has("n"):
				var from := 0.0 if int(line.n) == 0 else warn() * 0.96 + 0.42
				var w := warn() * 0.96 * (1.0 if int(line.n) == 0 else 0.62)
				if mt - from < w + 0.12:
					out.append({"p": (line.a as Vector2) + (line.d as Vector2) * 60.0, "to": (line.a as Vector2) + (line.d as Vector2) * SNIP_L, "r": SNIP_R, "k": clampf((mt - from) / w, 0.0, 1.0)})
		"scuttle":
			if not line.is_empty():
				var d: Vector2 = line.d
				var on := maxf(0.0, (p - (line.a as Vector2)).dot(d))
				out.append({"p": (line.a as Vector2) + d * minf(on + 110.0, float(line.l) + 120.0), "to": (line.a as Vector2) + d * (float(line.l) + 135.0), "r": RUN_R - 6.0, "k": clampf(mt / warn(), 0.0, 1.0) if float(line.v) <= 0.0 else 1.0, "run": true})
		"tide":
			if line.has("tide"):
				out.append({"p": line.a, "to": (line.a as Vector2) + (line.d as Vector2) * (SURGE_L - 90.0), "r": SURGE_W, "k": clampf(mt / (warn() * 1.2), 0.0, 1.0), "tide": true})
		"grab":
			if brain.told.has("near") and not brain.told.has("shut") and held.is_empty():
				out.append({"p": grab_at, "r": GRAB_R, "k": clampf(mt / (warn() * 1.12), 0.0, 1.0)})
		"dive":
			if brain.told.has("up") and not brain.told.has("out"):
				out.append({"p": p, "r": WAVE_R, "k": clampf(mt / (warn() * 0.95), 0.0, 1.0)})
		"leap":
			if brain.told.has("near") and not brain.told.has("thud"):
				out.append({"p": leap_to if leap_to != Vector2.ZERO else p, "r": FALL_R, "k": clampf(mt / (warn() * 0.95 + 0.62), 0.0, 1.0)})
		"spin":
			if brain.told.has("way") and spun < TAU * 2.0:
				out.append({"p": p, "r": REACH - 8.0, "k": clampf(mt / (warn() * 1.1), 0.0, 1.0), "nova": true, "spin": true})
	return out

func draw(v):
	var none := Color(0, 0, 0, 1)
	for x in bombs:
		if float(x.t) < 0.0:
			continue
		var u := float(x.t) / float(x.w)
		var c := Body.crater(o)
		var a := Vector2(c.x, c.y)
		var at := a.lerp(x.p, u)
		var z := lerpf(c.z, h.ground(x.p), u) + 520.0 * u * (1.0 - u) * 1.6
		if sc.visible_at(at - Vector2(0, z), 60.0):
			v.put_limb(N + "bomb_%d" % int(x.k), Vector3(at.x, at.y, z), Basis(Vector3(sin(float(x.a)), cos(float(x.a)), 0.3).normalized(), t * 6.0), Vector3(0, 0, 11), 1.1 * float(x.s), 0.0, at.y + 200.0)
			if u > 0.5:
				v.add_light(x.p, h.ground(x.p) + 18.0, 70.0, HOT, u - 0.4)
	if not lake.surge.is_empty():                        # the crest of it
		var s: Dictionary = lake.surge
		var d: Vector2 = s.d
		for i in range(11):
			var c: Vector2 = (s.a as Vector2) + d * (float(s.x) + 13.0 * sin(i * 2.3 + t * 5.0)) + d.orthogonal() * (i - 5) * SURGE_W / 5.4
			if sc.visible_at(c, 60.0):
				var z: float = h.ground(c)
				v.put(N + "jet_%d" % (int(t * 9.0 + i * 1.7) % 3), c, i * 1.3, (0.62 + 0.10 * sin(i * 3.7)) * float(s.k), none, z - 6.0, c.y)
		var m: Vector2 = (s.a as Vector2) + d * float(s.x)
		v.add_light(m, h.ground(m) + 26.0, 210.0, HOT, 1.0 * float(s.k))
	if bool(jet.get("on", false)):
		_draw_jet(v)
	if h.phase == "gone" or o.is_empty() or under or not sc.visible_at(p - Vector2(0, 40.0 + up), 420.0):
		return
	Body.draw(v, o)

## The stream: lumps strung from its mouth to the ground, thicker as they fall.
func _draw_jet(v):
	var a := Body.point(o, Vector3(74, 0, -10))
	var d := Vector2.from_angle(float(jet.a))
	for i in range(34):
		var u := fposmod((i + t * 44.0) / 34.0, 1.0)
		var g := p + d * lerpf(92.0, SPRAY_L - 20.0, u)
		var z := lerpf(a.z, h.ground(g), u * u) + 26.0 * sin(PI * u)
		var c := Vector3(lerpf(a.x, g.x, minf(1.0, u * 3.0)), lerpf(a.y, g.y, minf(1.0, u * 3.0)), z) + Vector3(sin(i * 3.1), cos(i * 4.7), sin(i * 1.9)) * (2.0 + 8.0 * u)
		var lump := i % 6 == 0
		v.put_limb(N + ("bomb_%d" % (i / 6 % 2) if lump else "chip_%d" % (2 + i % 2)), c, Basis(Vector3(0.3, sin(i), cos(i)).normalized(), t * 9.0 + i), Vector3(0, 0, 11 if lump else 6), (0.35 + 0.5 * u) if lump else (1.7 + 1.5 * u), 0.0, c.y + 30.0)
	var e := p + d * (SPRAY_L - 60.0)
	v.add_light(e, h.ground(e) + 16.0, 130.0, HOT, 1.0)

func shade():
	if h.phase == "gone" or o.is_empty() or under or st == "sleep":
		return
	var off := func(z: float) -> Vector2: return Vector2(z * 0.24, z * 0.14)
	var put := func(c: Vector3, r: float, k: float):
		var e := Vector2(c.x, c.y)
		if not lake.on(e):
			sc._shadow(e + off.call(maxf(0.0, c.z - h.ground(e))), r, k)
	var f := fwd()
	var s := f.orthogonal()
	for x in [-1.5, -0.5, 0.5, 1.5]:
		put.call(o.at + Vector3(s.x, s.y, 0) * 62.0 * x, 82.0 - 10.0 * absf(x), 0.62)
	for i in range(Body.LEGS):
		var b: Array = Body.bones(o, i)
		for j in [[0, 1], [1, 2], [2, 3]]:
			for k in range(2):
				put.call((b[j[0]] as Vector3).lerp(b[j[1]], (k + 0.5) / 2.0), 21.0, 0.46)
	for i in range(2):
		var b := Body.claw_bones(o, i)
		put.call(b[1], 30.0, 0.5)
		for k in [0.2, 0.55, 0.9]:
			put.call((b[2] as Vector3).lerp(Body.claw_tip(o, i), k), 40.0 - 16.0 * k, 0.6)
	if up > 20.0:
		sc._shadow(leap_to, 60.0 + 70.0 * clampf(mt / (warn() + 0.6), 0.0, 1.0), 0.7)

## Is any of it between you and the camera?
func covers(x: Vector2) -> bool:
	if o.is_empty() or under:
		return false
	var vt: float = sc.vox.view_tan
	var at: Vector2 = x - Vector2(0, h.ground(x) * vt + 14.0)
	var bits: Array = [[o.at, 74.0], [Body.core_at(o), 60.0], [Body.point(o, Vector3(0, 60, 4)), 50.0], [Body.point(o, Vector3(0, -60, 4)), 50.0]]
	for i in range(2):
		var b := Body.claw_bones(o, i)
		bits.append([(b[2] as Vector3).lerp(Body.claw_tip(o, i), 0.4), 44.0])
	for y in bits:
		var c: Vector3 = y[0]
		if c.y > x.y - 6.0 and Vector2(c.x, c.y - c.z * vt).distance_to(at) < float(y[1]):
			return true
	return false

var hid := 0.0

func fx(ci: CanvasItem, vt: float):
	if h.fighting() and held.is_empty():                 # you are never lost behind it
		hid = lerpf(hid, 1.0 if covers(sc.player.p) else 0.0, 0.2)
		if hid > 0.05:
			var c: Vector2 = sc.player.p - Vector2(0, h.ground(sc.player.p) * vt + 12.0)
			for i in range(4):
				var a := PI * 0.25 + PI * 0.5 * i
				ci.draw_arc(c, 23.0, a - 0.42, a + 0.42, 10, Color(0.80, 0.97, 1.0, 0.9 * hid), 3.0)
			ci.draw_circle(c, 4.0, Color(0.80, 0.97, 1.0, 0.75 * hid))
	for r in rings:
		var l: float = 60.0 + RING_V * float(r.t)
		var c: Vector2 = r.p - Vector2(0, h.ground(r.p) * vt)
		var a := 0.55 * (1.0 - l / RING_R) + 0.15
		ci.draw_arc(c, l, 0.0, TAU, 80, Color(1.0, 0.55, 0.22, a), 3.0)
		ci.draw_arc(c, maxf(4.0, l - 9.0), 0.0, TAU, 80, Color(1.0, 0.70, 0.35, a * 0.35), 9.0)
	for x in bands:                                      # the bands about to burst, hotter and hotter
		if float(x.t) >= 0.0 or float(x.t) < -float(x.w):
			continue
		var k := 1.0 + float(x.t) / float(x.w)
		var c: Vector2 = x.p - Vector2(0, h.site_z(x.p) * vt)
		var lo: float = BANDS[x.i]
		var hi: float = BANDS[int(x.i) + 1]
		ci.draw_arc(c, (lo + hi) * 0.5, 0.0, TAU, 90, Color(1.0, 0.34, 0.08, 0.10 + 0.26 * k * k), hi - lo - 8.0)
		for y in [lo + 5.0, hi - 5.0]:
			ci.draw_arc(c, y, 0.0, TAU, 90, Color(1.0, 0.55, 0.2, 0.35 + 0.55 * k), 2.2)
		for i in range(26):                              # cracks across it
			var a := TAU * i / 26.0 + 0.8 * sin(i * 7.7)
			var d := Vector2.from_angle(a)
			ci.draw_polyline(PackedVector2Array([c + d * (lo + 8.0), c + d.rotated(0.05) * lerpf(lo, hi, 0.5), c + d.rotated(-0.02) * lerpf(lo + 8.0, hi - 6.0, k)]), Color(1.0, 0.72, 0.28, 0.25 + 0.6 * k), 1.8)
	if st == "spin" and brain.told.has("way") and spun < TAU * 2.0:
		var c := p - Vector2(0, h.ground(p) * vt)
		var k := clampf(mt / (warn() * 1.1), 0.0, 1.0)
		ci.draw_arc(c, REACH - 8.0, 0.0, TAU, 90, Color(1.0, 0.42, 0.16, 0.25 + 0.4 * k), 2.0)

## In its claw: how nearly you are out of it, and how long you have.
func hud(ci: Control, caps: Font):
	if held.is_empty():
		return
	var sz: Vector2 = ci.get_viewport_rect().size
	var left := 1.0 - float(held.t) / HOLD_T
	var done := 1.0 - clampf(float(held.need) / (top * HOLD), 0.0, 1.0)
	var tx := "SHOOT UNTIL IT LETS GO"
	var w := caps.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var c := Vector2(sz.x * 0.5, sz.y * 0.70)
	ci.draw_string(caps, Vector2(c.x - w * 0.5, c.y), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.95, 0.98, 1.0))
	ci.draw_rect(Rect2(c.x - 160.0, c.y + 12.0, 320.0, 8.0), Color(0, 0, 0, 0.6))
	ci.draw_rect(Rect2(c.x - 160.0, c.y + 12.0, 320.0 * done, 8.0), Color("#ffd27a"))
	ci.draw_rect(Rect2(c.x - 160.0, c.y + 25.0, 320.0 * left, 3.0), Color("#8fd8ea"))
