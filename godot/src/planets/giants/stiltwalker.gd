extends RefCounted
## The Stiltwalker: the biggest tree in the wood, until it stands up. It
## walks over you on eight legs and spears at your shadow, and you fight it
## from underneath. You learn it like a boss (learned.gd): it attacks in
## orders. Only its front four legs strike, and a joint lights up on the one
## that comes next. Most orders end with a leg so deep in the ground that it
## can't get it out for a while, with the bright joint down where you are.
## Break three legs and it comes down, head and all.
##
##   spear   a leg goes up over you and comes down. late holds it up longer
##           than you'd think; pin is three to a beat, flurry four
##   march   walks straight over you: every foot is a blow, but between its
##           feet there is nothing to fear
##   sweep   a front leg flat along the ground: roll over it, or be under
##           its belly. scythe is one from each side
##   drop    if you are under its belly it lets itself fall on you, and a wave
##           runs out through the ground
##   grab    its two front legs open wide and shut on you. Held between them
##           you can still shoot: shoot yourself free before it throws you.
##           With a great tree in the way they go into that, and are caught
##  past the middle it pulls the wood down round you:
##   fell    a great tree comes over, along a line
##   cage    all its legs come down round you, and then the rest of it
##  at bay it crawls:
##   lunge   throws itself along a line behind the points of two legs
##   snap    both of those legs in at once, quicker than the grab. scythe
##  and from the middle on it can shut itself up as a tree again:
##   roots   stands up straight, winds its legs into a trunk and is hard as
##           one, while its roots come up along lines, and then between them
##
## Openings: stuck, caught, spent, drained, crash.
##
## stilt_body.gd draws it. How it holds itself is a set of springs (SPRING)
## that the moves only ask for a pose; where its feet are is `feet`.

const Body := preload("res://src/planets/giants/stilt_body.gd")
const Learned := preload("res://src/planets/giants/learned.gd")
const N := "vx_gb_stilt_"
const V := Body.VOX
const HP := [5900.0, 8800.0, 9800.0]
const WARN := [1.20, 1.08, 0.97]
const OPEN := [1.0, 0.9, 0.80]
const BITE := [84.0, 148.0, 196.0]                   # its biggest blow, before armour (storm_ray.gd)
const JOINT := 0.07                                  # of its health, in each leg's joint
const PART := {"face": 0.10}
const HALF := 0.6                                    # it pulls the wood down
const FLEE := 0.25
const PARTS := [["legs", "Legs"], ["points", "Points"], ["face", "Face"]]
const TARGETS := [["legs"], ["face"], ["back"]]      # what glows in each stage (learned.gd): its joints one at a time, the leg that is about to strike
const HEART := 0.07                                  # of its health, in the wood of its back once its leaves are off
const SPEAR_R := 40.0
const FOOT_R := 34.0
const REACH := 262.0                                 # how far from under it a leg can sweep
const UNDER := 112.0                                 # nearer than this you're under its belly
const FALL_R := 128.0
const RING_V := 500.0
const RING_R := 380.0
const GRAB_R := 48.0
const HOLD_T := 3.4
const HOLD := 0.018                                  # of its health, to shoot yourself free
const TREE_L := 250.0
const TREE_R := 34.0
const ROOT_L := 460.0
const ROOT_R := 17.0
const PIN := [0.0, 0.60, 1.20]
const FLURRY := [[0.0, 0.46, 0.92, 1.66], [0.0, 0.74, 1.20, 1.66]]
const KNEE_V := 6.0                                          # how fast a thigh can turn, radians a second
const OPENS := {"stuck": 3.2, "spent": 2.6, "drained": 4.2, "caught": 4.6, "crash": 5.4}
const SEQS := [
	[
		{"k": "spears", "moves": ["spear", "late"], "end": "stuck"},
		{"k": "over", "moves": ["march", "spear"], "end": "stuck"},
		{"k": "beat", "moves": ["pin"], "end": "stuck"},
		{"k": "reap", "moves": ["sweep", "late"], "end": "stuck"},
		{"k": "belly", "moves": ["drop", "sweep"], "end": "spent", "far": 215.0},
		{"k": "snatch", "moves": ["spear", "grab"], "end": "spent"},
	],
	[
		{"k": "timber", "moves": ["fell", "march", "spear"], "end": "stuck"},
		{"k": "pen", "moves": ["cage", "late"], "end": "stuck"},
		{"k": "scissors", "moves": ["scythe", "pin"], "end": "stuck"},
		{"k": "hail", "moves": ["flurry"], "end": "stuck"},
		{"k": "clasp", "moves": ["grab", "drop"], "end": "spent"},
		{"k": "clearing", "moves": ["fell", "sweep", "grab"], "end": "spent"},
		{"k": "grove", "moves": ["roots", "march"], "end": "drained"},
	],
	[
		{"k": "rush", "moves": ["lunge", "snap"], "end": "spent"},
		{"k": "roots", "moves": ["roots", "lunge"], "end": "drained"},
		{"k": "thrash", "moves": ["scythe", "snap", "snap"], "end": "spent"},
		{"k": "last", "moves": ["lunge", "lunge", "roots"], "end": "drained"},
	]]

## How it holds itself: z how high its waist hangs; hx hy hz where its head is
## from there; lp, ly which way that looks; bu bc bs its back (stilt_body.gd).
const REST := {"z": 100.0, "pitch": 0.0, "roll": 0.0, "hx": 30.0, "hy": 0.0, "hz": -2.4, "lp": -0.42, "ly": 0.0, "lr": 0.0, "bu": 0.30, "bc": 0.13, "bs": 0.0}
const POSES := {
	"stand": {},
	"raise": {"z": 98.0, "pitch": 0.10, "hz": 2.4, "lp": -0.55, "bu": 0.42},
	"strike": {"z": 92.0, "pitch": -0.16, "hz": -6.0, "lp": -0.70, "bu": 0.12},
	"march": {"z": 118.0, "hz": -4.8, "lp": -0.30, "bu": 0.22},
	"wind": {"z": 88.0, "pitch": -0.04, "hz": -1.2, "lp": -0.45, "bu": 0.36},
	"sweep": {"z": 80.0, "pitch": -0.06, "hz": -3.6, "lp": -0.4},
	"high": {"z": 144.0, "pitch": 0.06, "hz": 2.4, "lp": -0.95, "bu": 0.55, "bc": 0.2},
	"down": {"z": 33.0, "hz": 4.8, "lp": 0.42, "bu": 0.05, "bc": 0.05},
	"look": {"z": 102.0, "pitch": 0.08, "hx": 25.6, "hz": 9.6, "lp": -0.62, "bu": 0.5},
	"grab": {"z": 76.0, "pitch": -0.16, "hx": 32.2, "hz": 2.4, "lp": -0.42, "bu": 0.7},
	"lift": {"z": 106.0, "pitch": 0.12, "hx": 30.0, "hz": 8.4, "lp": -0.24, "bu": 0.34},
	"stuck": {"z": 82.0, "pitch": -0.13, "hz": -3.6, "lp": -0.5, "bu": 0.45},
	"spent": {"z": 66.0, "pitch": -0.06, "hx": 31.1, "hz": -1.2, "lp": -0.05, "bu": 0.02, "bc": 0.08},
	"caught": {"z": 68.0, "pitch": -0.10, "hx": 32.2, "hz": 1.2, "lp": -0.14, "bu": 0.5},
	"crash": {"z": 31.0, "pitch": -0.10, "roll": 0.10, "hx": 32.2, "hz": 4.8, "lp": 0.46, "bu": 0.05, "bc": 0.05},
	"crawl": {"z": 46.0, "pitch": 0.02, "hx": 31.1, "hz": 4.8, "lp": 0.34, "bu": 0.16, "bc": 0.10},
	"coil": {"z": 40.0, "pitch": 0.10, "hx": 23.4, "hz": 7.2, "lp": 0.55, "bu": 0.5, "bc": 0.16},
	"drive": {"z": 40.0, "pitch": -0.08, "hx": 36.6, "hz": 7.2, "lp": 0.1, "bu": 0.05},
	"cry": {"z": 124.0, "pitch": 0.36, "hx": 27.8, "hz": 13.2, "lp": 0.30, "bu": -0.1, "bc": 0.2},
	"sleep": {"z": 92.0, "hx": 12.4, "hz": -8.4, "lp": -1.0, "bu": 0.3, "bc": 0.13},
	"dead": {"z": 27.0, "pitch": -0.06, "roll": 0.20, "hx": 31.1, "hz": 6.0, "lp": 0.3, "lr": 0.5, "ly": 0.4, "bu": 0.02, "bc": 0.03, "bs": 0.05},
}
## What it holds itself like as a tree.
const TREE := {"z": 112.0, "pitch": -1.50, "hx": 24.5, "hy": 0.0, "hz": -1.8, "lp": -1.5, "ly": 0.0, "lr": 0.0, "bu": 0.30, "bc": 0.13, "bs": 0.0}
## [how quick, how firm] (under 1 it swings past and back)
const SPRING := {"z": [6.0, 0.55], "pitch": [5.4, 0.45], "roll": [5.0, 0.42], "hx": [6.0, 0.6], "hy": [5.0, 0.6], "hz": [6.4, 0.5], "lp": [6.0, 0.6], "ly": [5.2, 0.7], "lr": [5.0, 0.5],
	"bu": [3.6, 0.36], "bc": [3.2, 0.34], "bs": [3.4, 0.36]}
const PACE := 210.0
## How it wakes, s from the start: the first leg tears loose, the trunk goes
## over, it is up and shakes itself, and it sets off.
const TEAR := 3.3
const HEAVE := 5.35
const RISE := 6.7
const OFF := 8.1
const LEGS_OUT := [1, 0, 3, 2, 5, 4, 7, 6]           # in this order they leave the trunk, whenever it unfolds
const FOURS := [[0, 3, 4, 7], [1, 2, 5, 6]]
const AMBER := Color(1.0, 0.72, 0.25)

var h                                                # giant_hunt.gd
var sc
var rng: RandomNumberGenerator
var brain: Learned
var hp := 1.0
var top := 1.0
var legs: Array = []                                 # health left in each joint
var part := {}
var st := "sleep"
var mt := 0.0
var t := 0.0
var p := Vector2.ZERO
var vel := Vector2.ZERO
var yaw := PI * 0.5
var yaw_v := 0.0
var feet: Array = []                                 # {at, a, b, u, dur, hi, own, lean, sunk, deep}
var turn := 0                                        # which four step next
var q := {}                                          # its springs: key: [now, speed]
var want := {}
var brisk := 1.0
var free := false                                    # its head goes where the pose says, not after you
var tense := 0.0
var tight := 0.0
var changed := false
var flash := 0.0
var heat := {}                                       # joints lit by a hit
var storm := 0.0                                     # (giant_hunt.gd rain())
var crown := 1.0                                     # of the leaves it shakes off as it wakes
var bare := 0.0                                      # how many of the rest it has lost
var lit: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]    # how far open each joint is: it lights up only on a leg that strikes, or is caught
var knees: Array = []                                        # which way each thigh points, so that no knee jumps
var form := 1.0                                      # 1 a tree, 0 a spider, and all the way between
var form_to := 1.0
var form_s := 1.2                                    # s it takes from one to the other
var free_of: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]        # how far each leg has pulled out of the trunk while the rest still is one
var peer := 0.0                                      # how far its face has bent out of the bark, before the rest of it
var tilt := Vector2.ZERO                             # how the whole trunk leans, and
var tilt_to := Vector2.ZERO                          # where to
var tilt_v := Vector2.ZERO
var shut := true
var bait := {}
var bitten := false
var early := false                                   # shot awake
var spears: Array = []                               # legs on their way: {i, p, t, w, r, id, deep, dmg, from}
var hits: Array = []                                 # feet about to land, in a march: {p, t, w, r}
var rings: Array = []                                # {p, t, id}
var line := {}
var arc := {}                                        # a sweep: {i, a0, a1, a, s}
var falling := {}                                    # a great tree on its way over: {s, d, u}
var logs: Array = []                                 # {p, a}
var limbs: Array = []                                # legs that lie about: {p, a, u, d, i}
var roots: Array = []                                # {a, t, w, id}: lines from where it was
var root_at := Vector2.ZERO
var held := {}                                       # {t, need}
var spots: Array = []
var o := {}
var taken := false
var wane := 0.0
var turn_s := 1.0
var away := Vector2.ZERO
var sit_t := 0.0                                     # not before then does it sit down on you again
var under_t := 0.0                                   # s you have been under it
var fell_once := false                               # three legs off: it has come down for it
var hang := Vector2.ZERO                             # how what hangs off it swings
var hang_v := Vector2.ZERO
var beat_n := 0

func _init(hunt):
	h = hunt
	sc = h.sc
	rng = h.rng
	brain = Learned.new(h)
	brain.aims = TARGETS
	top = h.by_tier(HP) * float(h.terms.get("weak", 1.0))
	hp = top
	brain.own = {"back": top * HEART}
	for i in range(Body.LEGS):
		legs.append(top * JOINT)
	for k in PART:
		part[k] = top * float(PART[k])
	for k in h.terms.get("broken", []):
		if part.has(k):
			part[k] = 0.0
		elif str(k).length() == 2:
			legs[int(str(k)[1])] = 0.0
	fell_once = gone_legs() >= 3
	for k in REST:
		q[k] = [REST[k], 0.0]
	want = REST.duplicate()
	p = h.lair
	yaw = -PI * 0.5 + 0.35                              # its face to the trees: from the clearing it is only bark
	for i in range(Body.LEGS):
		var at := _tucked(i)
		feet.append({"at": at, "a": at, "b": at, "u": 1.0, "dur": 0.4, "hi": 40.0, "own": false, "lean": Vector3.ZERO, "sunk": 0.0, "deep": 0.0})
	if slain():
		_lie_dead()
	else:
		pose("sleep")
		for k in q:
			q[k] = [want[k], 0.0]
		_settle()

func slain() -> bool:
	return bool(h.terms.get("done", false))

func frac() -> float:
	return hp / top

func gone(i: int) -> bool:
	return float(legs[i]) <= 0.0

func gone_legs() -> int:
	return range(Body.LEGS).filter(func(i): return gone(i)).size()

func broken(k: String) -> bool:
	if k == "points":
		return range(Body.STRIKE).any(gone)
	return gone_legs() >= 3 if k == "legs" else float(part.get(k, 1.0)) <= 0.0

func broken_parts() -> Array:
	var out: Array = PARTS.map(func(x): return x[0]).filter(func(k): return broken(k))
	for i in range(Body.LEGS):
		if gone(i):
			out.append("l%d" % i)
	return out

func pieces() -> Array:
	return PARTS.map(func(x):
		var k := 0.0
		if x[0] == "legs":                               # three of them bring it down
			var left: Array = legs.map(func(y): return clampf(float(y) / (top * JOINT), 0.0, 1.0))
			left.sort()
			k = (left[0] + left[1] + left[2]) / 3.0
		elif x[0] == "points":                           # any of the four it strikes with
			k = clampf(float(legs.slice(0, Body.STRIKE).min()) / (top * JOINT), 0.0, 1.0)
		else:
			k = maxf(0.0, float(part[x[0]])) / (top * float(PART[x[0]]))
		return {"key": x[0], "name": x[1], "k": k, "gone": broken(x[0])})

func warn() -> float:
	return h.by_tier(WARN) + (0.22 if h.read("holes") else 0.0)

func bite() -> float:
	return h.by_tier(BITE)

func open() -> float:
	return 1.0 if st in OPENS else 0.35 if h.fighting() else 0.0

func ate() -> bool:
	return bitten

func fwd() -> Vector2:
	return Vector2.from_angle(yaw)

func high() -> float:
	return float(q.z[0]) * V

func marker() -> Vector2:
	return loot_at().get("p", sc.ramp_p) if st == "dead" else p

func look_at() -> Vector2:
	return p - Vector2(0, high() * sc.vox.view_tan * (1.05 + 0.75 * form))

## How far the camera stands back while it sleeps: you see the whole tree as you come up to it.
func wide() -> float:
	return 0.75 * (1.0 - smoothstep(330.0, 460.0, (sc.player.p as Vector2).distance_to(p))) if st == "sleep" else 0.0

func rising() -> float:
	return smoothstep(0.3, 2.6, t) * (1.0 - smoothstep(9.0, 11.5, t)) if h.phase == "wake" else 0.5 * form if h.fighting() else 0.0

func holds() -> bool:
	return not held.is_empty()

## How high it has you off the ground (giant_hunt.gd rise()).
func carry(x: Vector2) -> float:
	return float(held.get("z", 0.0)) if not held.is_empty() and x.distance_to(sc.player.p) < 2.0 else 0.0

func text() -> String:
	if not held.is_empty():
		return "It has you! Shoot until it lets go"
	match st:
		"dying":
			return "%s is coming down" % h.terms.name
		"crash":
			return "It's down: everything you have!"
		"stuck":
			return "Its leg is stuck. Shoot the bright joint!"
		"caught":
			return "Its legs are caught in the tree. Shoot the bright joints!"
		"spent", "drained":
			return "It's worn out: shoot now!"
		"spear", "pin", "flurry":
			return "Watch its shadow on the ground, and get off it"
		"late":
			return "It's holding that leg up. Wait for it"
		"march":
			return "Let it walk over you: stay between its feet"
		"sweep", "scythe":
			return "Slide under its leg, or get under its belly"
		"drop", "cage":
			return "Get out from under it, and slide through the wave"
		"grab":
			return "Those two legs will shut on you. Slide, or put a great tree in the way"
		"fell":
			return "That tree is coming down. Get off its line"
		"lunge":
			return "Get off its line, or put a great tree on it"
		"snap":
			return "Slide away as those two legs shut"
		"roots":
			return "It's a tree again: stand between the lines, then move onto them"
	if h.phase == "run":
		return "It's limping back to where it slept. Follow it, and reload"
	return "Stay under it. Break three legs to bring its head down" if h.phase != "last" else "It can only crawl now. Mind its front legs"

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
	if not free:                                         # it watches you
		var d: Vector2 = (sc.player.p as Vector2) - p
		want.ly = float(want.ly) + clampf(angle_difference(yaw, d.angle()), -0.55, 0.55) * smoothstep(30.0, 120.0, d.length())
	want.roll = float(want.roll) + clampf(yaw_v * 0.10, -0.12, 0.12)
	want.bs = float(want.bs) + clampf(yaw_v * 0.09, -0.12, 0.12)
	var push := ((vel - _vel_was) / dt).limit_length(900.0)
	_vel_was = vel
	want.pitch = float(want.pitch) + clampf(push.dot(fwd()) * 0.00022, -0.10, 0.10)
	var n := ceili(dt / 0.02)
	var d := dt / maxi(1, n)
	for k in q:
		var w: float = float(SPRING[k][0]) * brisk
		var z: float = SPRING[k][1]
		for i in range(n):
			q[k][1] = float(q[k][1]) + (w * w * (float(want[k]) - float(q[k][0])) - 2.0 * z * w * float(q[k][1])) * d
			q[k][0] = float(q[k][0]) + float(q[k][1]) * d
	q.z[0] = maxf(24.0, float(q.z[0]))
	for i in range(n):                                   # what hangs off it swings after it
		hang_v += (-push * 0.012 - vel * 0.006 - hang * 26.0 - hang_v * 1.9) * d
		hang += hang_v * d
	hang = hang.limit_length(1.2)
	for i in range(n):
		tilt_v += ((tilt_to - tilt) * 90.0 - tilt_v * 7.0) * d
		tilt += tilt_v * d
	tilt = tilt.limit_length(0.3)

func _face() -> float:
	return ((sc.player.p as Vector2) - p).angle()

func _turn_to(dt: float, a: float, rate := 1.5):
	var d := angle_difference(yaw, a)
	yaw_v = lerpf(yaw_v, clampf(d * 2.6, -rate, rate), minf(1.0, dt * 5.0))
	yaw = wrapf(yaw + yaw_v * dt, -PI, PI)

## Walks to a place, facing where it likes; its feet follow by themselves.
func _go(dt: float, at: Vector2, a: float, pace := PACE, rate := 1.6):
	_turn_to(dt, a, rate)
	var d := at - p
	vel = vel.lerp(d.normalized() * minf(d.length() * 2.6, pace), minf(1.0, dt * 3.6))
	p = h.inside(p + vel * dt, 96.0)

func _stand(dt: float, rate := 1.3):
	_go(dt, p, _face(), 0.0, rate)

## You, and where you are going.
func _lead(s := 0.4) -> Vector2:
	var pl: Dictionary = sc.player
	var mv: Vector2 = pl.get("vel", Vector2.ZERO) if pl.get("vel") is Vector2 else Vector2.ZERO
	return h.inside(pl.p + (mv if mv != Vector2.ZERO else away) * s, 16.0)

## Where it wants to stand, `r` from you: on the far side from the camera as
## a rule, so that it doesn't hide you.
func _perch(r: float) -> Vector2:
	var a := (p - (sc.player.p as Vector2)).angle()
	a = clampf(angle_difference(-PI * 0.5, a), -1.05, 1.05) - PI * 0.5
	return h.inside(sc.player.p + Vector2.from_angle(a) * r, 100.0)

## Comes near enough for its next move: true when it is.
func _near(dt: float, r: float, limit := 2.0, pace := PACE * 1.25) -> bool:
	if brain.told.has("near"):
		return true
	pose("stand" if h.phase != "last" else "crawl")
	var at := _perch(r)
	_go(dt, at, _face(), pace, 2.2)
	if p.distance_to(at) < 46.0 and absf(angle_difference(yaw, _face())) < 0.7 or mt > limit:
		brain.once("near")
		mt = 0.0
		return true
	return false

# ----------------------------------------------------------------- its feet

func _tucked(i: int) -> Vector3:
	var a: float = yaw + [0.42, -0.35, 1.15, -1.3, 1.9, -2.05, 2.75, -2.65][i]
	var c: Vector2 = p + Vector2.from_angle(a) * [50.0, 46.0, 56.0, 50.0, 48.0, 58.0, 52.0, 46.0][i]
	return Vector3(c.x, c.y, h.ground(c))

func _spread() -> float:
	return 1.24 if float(q.z[0]) < 60.0 else 1.0

func _home(i: int, ahead := 0.0) -> Vector2:
	if form_to > 0.5:                                    # they come in under it, and wind together
		var c := _tucked(i)
		return Vector2(c.x, c.y)
	return Body.home(p + vel * ahead, yaw + yaw_v * ahead, i, _spread())

func _on_ground(c: Vector2) -> Vector3:
	return Vector3(c.x, c.y, h.ground(c))

func _send(i: int, to: Vector3, dur: float, hi: float):
	var f: Dictionary = feet[i]
	f.a = f.at
	f.b = to
	f.u = 0.0
	f.dur = dur
	f.hi = hi

## Every foot: planted, on its way, or doing something of its own.
func _walk_feet(dt: float):
	var pace := vel.length()
	var busy := false
	for i in range(Body.LEGS):
		var f: Dictionary = feet[i]
		f.sunk = move_toward(float(f.sunk), float(f.deep), dt * (240.0 if float(f.deep) > float(f.sunk) else 80.0))
		if gone(i):                                      # the stump paws about where the foot would be
			var c := _home(i)
			f.at = _on_ground(c) + Vector3(0, 0, 60.0 + 18.0 * sin(t * 3.1 + i))
			f.lean = Vector3.ZERO
			f.sunk = 0.0
			f.deep = 0.0
			continue
		if f.own:
			continue
		f.lean = (f.lean as Vector3).lerp(Vector3.ZERO, minf(1.0, dt * 9.0)) if (f.lean as Vector3).length() > 0.02 else Vector3.ZERO
		if float(f.u) < 1.0:
			busy = true
			var was := float(f.u)
			f.u = minf(1.0, was + dt / float(f.dur))
			var u := float(f.u)
			var e := smoothstep(0.0, 1.0, u)
			var a: Vector3 = f.a
			f.at = a.lerp(f.b, e) + Vector3(0, 0, sin(PI * pow(u, 0.8)) * float(f.hi))
			if u >= 1.0:
				_footfall(i)
	if form_to > 0.5:                                    # into a tree they all come in, one just after the other
		for i in range(Body.LEGS):
			if not gone(i) and not feet[i].own and float(feet[i].u) >= 1.0 and Vector2(feet[i].at.x, feet[i].at.y).distance_to(_home(i)) > 8.0:
				_send(i, _on_ground(_home(i)), 0.52 + 0.03 * i, 40.0)
		return
	if busy:
		return
	var worst := 0.0
	for i in range(Body.LEGS):
		if not gone(i) and not feet[i].own:
			worst = maxf(worst, Vector2(feet[i].at.x, feet[i].at.y).distance_to(_home(i)))
	if worst < 40.0 + pace * 0.16:                       # few long steps, not many short ones
		return
	turn = 1 - turn
	var dur := clampf(0.62 - pace * 0.0010, 0.30, 0.58) + clampf((worst - 60.0) * 0.0022, 0.0, 0.25)
	var any := false
	for k in range(2):
		for i in FOURS[turn]:
			if not gone(i) and not feet[i].own and Vector2(feet[i].at.x, feet[i].at.y).distance_to(_home(i)) > 12.0:
				var c: Vector2 = h.inside(_home(i, dur * 1.7), -40.0)
				_send(i, _on_ground(c), dur, 40.0 + pace * 0.13)       # the four go as one
				any = true
				if st == "march" and brain.told.has("go"):
					hits.append({"p": c, "t": -dur, "w": dur, "r": FOOT_R})
		if any:
			break
		turn = 1 - turn

## A foot comes down: the ground takes it, and so does the rest of the beast.
func _footfall(i: int):
	var f: Dictionary = feet[i]
	var c := Vector2(f.at.x, f.at.y)
	var k := 0.6 if st != "march" else 1.0
	h.sound("sw_step", -11.0 + 7.0 * k)
	h.quake(0.16 + 0.3 * (k - 0.6), c, 460.0)
	h.trample(c, 34.0)
	_kick("z", 5.0)
	_kick("roll", 0.10 if i % 2 else -0.10)
	_kick("hz", -2.4)
	if h.bed != null:
		h.bed.leave(h.SandBed.HOLE, c, Vector2(16, 13), 3.0, 5.0, 14.0)
		for n in range(8):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 90.0)
			h.bed.grain(v.y > 0.0, c, 2.0, v, rng.randf_range(30.0, 110.0) * k)
		h.bed.puff(true, c, 4.0, 34.0, Vector2.ZERO, 12.0, 0.9)
	if st == "march" and brain.told.has("go"):
		brain.land("foot%d" % rng.randi(), func(x): return x.distance_to(c) < FOOT_R, bite() * 0.55, c, 30.0)

## A joint opens and lights up when its leg is up to strike, and stays so
## while that leg is stuck in the ground. Down on its belly, all of them do.
func _light(dt: float):
	var next := -1                                       # of several legs up at once, the one that comes down first
	var least := INF
	if spears.size() > 1 and st != "cage":
		for x in spears:
			if float(x.w) - float(x.t) < least:
				least = float(x.w) - float(x.t)
				next = int(x.i)
	for i in range(Body.LEGS):
		var on: bool = st in OPENS or feet[i].own and form < 0.3
		if form > 0.3 or st in ["wake", "sleep", "dying", "dead", "run", "bay", "break"]:
			on = false
		elif next >= 0 and i != next and spears.any(func(x): return int(x.i) == i):
			on = false
		lit[i] = move_toward(float(lit[i]), 1.0 if on else 0.0, dt * (6.0 if on else 3.0))

func _let_go(i: int):
	var f: Dictionary = feet[i]
	f.own = false
	f.deep = 0.0
	var c := _home(i, 0.1)
	_send(i, _on_ground(c), 0.5, 46.0)

func _let_all():
	for i in range(Body.LEGS):
		if feet[i].own:
			_let_go(i)
	spears = []
	arc = {}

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
	for x in limbs:
		x.u = minf(1.0, float(x.u) + dt / 1.1)
		if float(x.u) >= 1.0 and not x.has("done"):
			x.done = true
			h.quake(0.6, x.p, 500.0)
			h.sound("sw_drop", -9.0)
			h.dust(x.p + (x.d as Vector2) * 90.0, 4.0, 1.4, 16.0)
	if st == "dead":
		_settle()
		_push()
		return
	if h.phase in ["signs", "bait"]:
		_sleep(dt)
		return
	if h.phase == "gone":
		return
	if off and st != "dying":
		form = move_toward(form, 0.0, dt)
		form_to = 0.0
		pose("stand" if h.phase != "last" else "crawl")
		held = {}
		_stand(dt)
		_walk_feet(dt)
		_ease(dt)
		_settle()
		return
	_light(dt)
	brisk = 1.0
	tight = 0.0
	free = false
	form_to = 0.0
	tilt_to = Vector2.ZERO
	if st != "wake":
		peer = 0.0
		for i in range(Body.LEGS):
			free_of[i] = 0.0
	under_t = under_t + dt if (sc.player.p as Vector2).distance_to(p) < UNDER else maxf(0.0, under_t - dt * 2.0)
	if not held.is_empty():
		_holding(dt)
	elif has_method("_st_" + st):
		call("_st_" + st, dt)
	elif has_method("_op_" + st):
		wane -= dt
		call("_op_" + st, dt)
	tense = lerpf(tense, tight, minf(1.0, dt * (5.0 if tight > tense else 12.0)))
	form = move_toward(form, form_to, dt / form_s)
	_effects(dt)
	_walk_feet(dt)
	_ease(dt)
	_settle()
	if not held.is_empty():
		_carried()
	_aim_points()
	_push()
	_allies()

# ------------------------------------------------------------- the big tree

## The biggest tree in the wood. It breathes, if you stand long enough to see.
func _sleep(dt: float):
	pose("sleep", {"z": 94.0 + 0.9 * sin(t * 0.8), "roll": 0.012 * sin(t * 0.8 + 0.6)})
	free = true
	shut = (sc.player.p as Vector2).distance_to(p) > 190.0 or fmod(t, 6.0) < 3.4       # and it looks at you now and then
	_ease(dt)
	_settle()
	if fmod(t, 2.2) < dt and sc.visible_at(p, 300.0):
		_leaves(1, 90.0, 220.0)

func wake(b: Dictionary):
	_old_wounds()
	bait = b
	t = 0.0
	_to("wake")
	h.sound("sw_creak", -2.0)

## What the signs told you, once you have read them.
func _old_wounds():
	if h.read("wreck") and (h.terms.get("broken", []) as Array).is_empty():
		legs[1] *= 0.5                                   # the crawler's saw was in it
	if h.read("rub"):
		legs[0] *= 0.5                                   # and it broke the point of the other off in a tree

## Shot in its sleep: no bait, no warning.
func poke(b: Dictionary, to: Vector2):
	if st != "sleep" or not _tree_hit(b.p, to):
		return
	b.life = -1.0
	_old_wounds()
	early = true
	bitten = true
	h.bait_at = sc.player.p
	h.to("wake")
	h.t = h.WAKE_T - 7.6
	_to("wake")
	t = 2.8
	sc.g.notify("That was no tree. You've woken %s" % h.terms.name, h.RED)

func _tree_hit(a: Vector2, b: Vector2) -> bool:
	for up in [20.0, 80.0, 150.0]:
		var c := p - Vector2(0, up)
		if Geometry2D.get_closest_point_to_segment(c, a, b).distance_to(c) < 58.0:
			return true
	return false

func _leaves(n: int, r: float, z: float, force := 1.0):
	for i in range(n):
		var v := Vector2.from_angle(rng.randf() * TAU)
		var c := p + v * r * sqrt(rng.randf())
		sc.acts.bit("", c, h.ground(c) + z * rng.randf_range(0.6, 1.1), v * rng.randf_range(10.0, 60.0) * force, rng.randf_range(-10.0, 60.0) * force, rng.randf_range(1.6, 2.8), rng.randf_range(0.9, 1.5), N + "fly_%d" % (rng.randi() % 3))

## Still a tree, but not for long.
func _stirs(dt: float):
	pose("sleep")
	form_to = 1.0
	var c: Vector2 = sc.player.p if early else h.bait_at
	var to := c - p
	for i in range(Body.LEGS):                           # its roots hold while the trunk wrings round over them
		feet[i].own = true
	yaw_v = 0.0
	yaw = wrapf(yaw + clampf(angle_difference(yaw, to.angle()) * 2.4, -1.5, 1.5) * smoothstep(0.9, 1.7, t) * dt, -PI, PI)
	# three shudders, each worse than the last, and it holds still in between
	var k := 0.0
	for x in [[0.3, 0.35], [1.3, 0.6], [2.4, 1.0]]:
		k = maxf(k, float(x[1]) * smoothstep(0.0, 0.1, t - float(x[0])) * (1.0 - smoothstep(0.3, 0.65, t - float(x[0]))))
		if t > float(x[0]) and t < TEAR and brain.once("stir%s" % x[0]):
			h.sound("sw_creak" if float(x[1]) < 1.0 else "sw_roots", -5.0 + 5.0 * float(x[1]))
			h.quake(0.5 * float(x[1]), p, 1000.0)
			_leaves(int(12 * float(x[1])), 105.0, 230.0, 1.2)
			_ridges(3, 60.0 + 34.0 * float(x[1]))
	tilt_to = Vector2(sin(t * 26.0), 0.5 * sin(t * 21.0)) * 0.045 * k
	shut = t < 2.3
	peer = smoothstep(2.25, 3.1, t)
	if t < TEAR:
		return
	tight = 0.6
	for n in range(4):
		_tear(LEGS_OUT[n], (t - TEAR - 0.36 * n) / 0.92, 270.0)
	tilt_to -= to.normalized() * 0.13 * smoothstep(TEAR + 0.9, HEAVE - 0.2, t)      # it leans away, to swing over
	if _tick(dt, 0.09):
		_leaves(2, 110.0, 235.0, 1.4)

## It hauls itself over on its front legs, stands, and shakes itself.
func _heaves(dt: float):
	var u := t - HEAVE
	form_s = 1.3
	tilt_to = Vector2.ZERO
	peer = 1.0 - smoothstep(0.0, 0.5, u)
	shut = false
	tight = 0.7
	if brain.once("unfold"):
		h.sound("sw_wake", 3.0)
		h.quake(1.0, p, 1100.0)
		h.burst_turf(p, 22, 1.3)
		_leaves(18, 120.0, 230.0, 2.0)
		h.trample(p, 90.0)
		if h.bed != null:
			h.bed.crown(p, 64.0, 1.2)
			h.bed.leave(h.SandBed.HOLE, p, Vector2(58, 44), 6.0, 9.0, 24.0)
	for n in range(4, Body.LEGS):
		_tear(LEGS_OUT[n], (u - 0.20 - 0.17 * (n - 4)) / 0.62, 96.0)
	if t < RISE:                                         # down between its legs under its own weight
		pose("wind", {"z": lerpf(100.0, 66.0, smoothstep(0.3, 1.1, u)), "hz": -7.0})
		return
	for f in feet:
		if f.own:
			f.own = false
			f.deep = 0.0
			f.u = 1.0
	u = t - RISE                                         # and up, higher than it will stand
	pose("cry", {"z": 142.0 - 22.0 * smoothstep(0.7, 1.3, u)})
	brisk = 1.25
	_turn_to(dt, _face() if early else (h.bait_at - p).angle(), 1.3)
	vel = Vector2.ZERO
	var wet := smoothstep(0.25, 0.4, u) * (1.0 - smoothstep(0.85, 1.15, u))       # like a wet dog
	want.roll = 0.20 * wet * sin(u * 24.0)
	want.bs = -0.22 * wet * sin(u * 24.0 - 0.8)
	crown = 1.0 - smoothstep(0.2, 1.1, u)
	if wet > 0.3 and _tick(dt, 0.04):
		_leaves(6, 135.0, 260.0, 2.6)
	if u > 0.25 and brain.once("cry"):
		h.sound("sw_roar", 4.0)
		h.quake(1.2, sc.player.p, 1300.0)
		h.title()
		_leaves(26, 150.0, 260.0, 2.6)

## One leg out of the trunk, u 0..1: it peels away, reaches up and out, hangs
## there, and stabs into the ground where it is going to stand.
func _tear(i: int, u: float, up: float):
	if u <= 0.0 or gone(i):
		return
	var f: Dictionary = feet[i]
	if brain.once("tear%d" % i):
		var c := Vector2(f.at.x, f.at.y)
		f.a = f.at
		h.sound("sw_creak", -3.0)
		h.burst_turf(c, 6, 0.9)
		if h.bed != null:
			h.bed.leave(h.SandBed.HOLE, c, Vector2(17, 13), 3.0, 6.0, 20.0)
	if brain.told.has("dug%d" % i):
		return
	u = minf(u, 1.0)
	free_of[i] = smoothstep(0.0, 0.5, u)
	var to := Body.home(p, yaw, i) - p                   # round the trunk, not through it
	var from := Vector2(f.a.x, f.a.y) - p
	var out := smoothstep(0.0, 0.62, u)
	var c := p + Vector2.from_angle(lerp_angle(from.angle(), to.angle(), out)) * lerpf(from.length(), to.length() * 1.12, out)
	var down := pow(clampf((u - 0.74) / 0.26, 0.0, 1.0), 2.0)
	c = c.lerp(p + to, down)
	f.at = Vector3(c.x, c.y, lerpf(float(f.a.z), h.ground(c), out) + up * smoothstep(0.0, 0.55, u) * (1.0 - down))
	if u >= 1.0 and brain.once("dug%d" % i):
		f.deep = 9.0
		h.sound("sw_spear", -4.0 if i < Body.STRIKE else -9.0)
		_footfall(i)
		h.quake(0.55 if i < Body.STRIKE else 0.35, p, 900.0)
		h.burst_turf(c, 8 if i < Body.STRIKE else 4, 1.0)
		tilt_v += to.normalized() * (0.55 if i < Body.STRIKE else 0.0)      # the whole tree feels it
		_leaves(4, 110.0, 230.0, 1.5)

## The ground lifts along its roots.
func _ridges(n: int, r: float):
	if h.bed == null:
		return
	for i in range(n):
		var a := rng.randf() * TAU
		h.bed.leave(h.SandBed.HEAP, p + Vector2.from_angle(a) * r, Vector2(rng.randf_range(30.0, 46.0), 12.0), rng.randf_range(5.0, 9.0), 0.0, 14.0, a)

## The tree shudders, and wrings itself round until there are eyes in the bark.
## Its front legs tear out of the trunk one by one, reach up and stab into the
## ground; on those it hauls itself over, the others ripping out behind it, and
## stands up out of its own leaves. Then it comes for whatever knocked.
func _st_wake(dt: float):
	if h.phase != "wake":
		_let_all()
		_next()
		return
	free = t < OFF
	if t < HEAVE:
		_stirs(dt)
		return
	if t < OFF:
		_heaves(dt)
		return
	if early:
		pose("stand")
		_go(dt, _perch(190.0), _face(), PACE)
		return
	# to the bait, and through it
	var c: Vector2 = h.bait_at
	var at := c + (p - c).normalized() * 165.0
	if not bitten:
		pose("stand")
		_go(dt, at, (c - p).angle(), PACE * 2.0, 2.0)
		if (p.distance_to(at) < 60.0 or t > 10.8) and spears.is_empty() and brain.once("aim"):
			_spear(c, 0.8, 6.0, 0.0)
		for x in spears:
			x.follow = false
		if brain.told.has("aim") and spears.is_empty():
			bitten = true
			_leaves(6, 60.0, 60.0)
	else:
		pose("look")
		_go(dt, p, _face(), 0.0)
		for i in range(Body.LEGS):
			if feet[i].own and mt > 0.4:
				_let_go(i)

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

func _st_fight(_dt: float):
	_next()

func _next():
	line = {}
	arc = {}
	if h.phase == "run":                                 # whatever held it up is over: home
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
	for i in range(Body.LEGS):                                   # what is still in the ground comes out
		if feet[i].own:
			_let_go(i)
	if under_t > 4.0 and t > sit_t and phase_n() < 2 and not m in ["drop", "cage", "march"]:
		under_t = 0.0
		sit_t = t + 16.0
		m = "drop"                                       # you can't live under there
	if m == "fell" and _great_tree().is_empty():
		m = "cage"
	_to(m)

## The living leg that reaches it best: a front one if it can.
func _striker(at: Vector2, not_these := [], side := 0.0) -> int:
	var best := INF
	var pick := -1
	for i in range(Body.LEGS):
		if gone(i) or not_these.has(i) or feet[i].own:
			continue
		var c: Vector3 = Body.point(o, Body.HIPS[i])
		var walks := 600.0 if i >= Body.STRIKE else 0.0   # only the front four strike, while one of them is free
		var d: float = Vector2(c.x, c.y).distance_to(at) + ([0.0, 60.0, 130.0, 170.0][i / 2]) + walks
		var out_x: float = (o.way as Basis).y.x * (1.0 if i % 2 == 0 else -1.0)
		d -= 140.0 * side * out_x                        # one that comes from the side you see
		if d < best:
			best = d
			pick = i
	return pick

## Sends a leg up over a place. follow: how long its shadow goes with you, 0..1 of w.
func _spear(at: Vector2, w: float, deep := 12.0, dmg := 0.8, follow := 0.6, not_these := []) -> int:
	var side := signf(at.x - p.x) if absf(at.x - p.x) > 40.0 else 0.0
	var i := _striker(at, not_these, side)
	if i < 0:
		return i
	if side == 0.0:
		side = signf(float(Body.point(o, Body.HIPS[i]).x) - p.x + 0.01)
	var f: Dictionary = feet[i]
	f.own = true
	f.deep = 0.0
	spears.append({"i": i, "p": at, "t": 0.0, "w": w, "r": SPEAR_R, "id": "spear%d" % rng.randi(), "deep": deep, "dmg": dmg, "from": f.at, "follow": follow > 0.0, "till": follow, "lead": 0.0, "wide": side})
	h.sound("sw_raise", -3.0)
	_kick("roll", 0.5 if i % 2 else -0.5)
	return i

func _spears(dt: float):
	for x in spears:
		var f: Dictionary = feet[int(x.i)]
		var w: float = x.w
		x.t = float(x.t) + dt
		var s: float = x.t
		if gone(int(x.i)):
			x.done = true
			f.own = false
			continue
		if x.follow and s < w * float(x.till):
			x.p = (x.p as Vector2).lerp(_lead(0.18), minf(1.0, dt * 7.0))
		var at := _on_ground(x.p)
		var back := (p - (x.p as Vector2)).limit_length(1.0)
		var tip := at + Vector3(back.x * 14.0, back.y * 14.0, 0)
		if s < w:                                        # up and up, shaking, then drawn back that last bit
			var u := s / w
			var hi := 240.0 * smoothstep(0.0, 0.55, u) + 34.0 * u + 56.0 * smoothstep(0.80, 1.0, u)
			var own := Vector2(float(x.wide), 0)             # out to the side, clear of its body, where you see it
			var wide := 120.0 * smoothstep(0.0, 0.5, u) * (1.0 - 0.45 * smoothstep(0.80, 1.0, u))
			var over := tip + Vector3(own.x * wide, own.y * wide, hi) + Vector3(sin(t * 33.0), cos(t * 29.0), sin(t * 41.0)) * 2.4 * u
			f.at = (x.from as Vector3).lerp(over, smoothstep(0.0, 0.5, u)) + Vector3(0, 0, 50.0 * sin(PI * minf(1.0, u * 2.0)))
			f.lean = Vector3(back.x * 0.55 * u + own.x * 0.35 * u, back.y * 0.55 * u + own.y * 0.35 * u, 1.0)
			x.top = f.at
			if s > w - 0.24 and not x.has("told"):
				x.told = true
				h.sound("sw_tell", 0.0)
				heat["l%d" % int(x.i)] = 0.8
			continue
		var e := minf(1.0, (s - w) / 0.09)
		f.at = (x.get("top", tip + Vector3(0, 0, 285.0)) as Vector3).lerp(at, e * e)
		f.lean = Vector3(back.x * 0.4, back.y * 0.4, 1.0)
		if e >= 1.0:
			x.done = true
			f.at = at
			f.deep = float(x.deep)
			_speared(x)
	spears = spears.filter(func(x): return not x.has("done"))

func _speared(x: Dictionary):
	var c: Vector2 = x.p
	if float(x.dmg) > 0.0:
		brain.land(x.id, func(y): return y.distance_to(c) < float(x.r) + 4.0, bite() * float(x.dmg), c, 34.0)
	h.sound("sw_spear", 2.0)
	h.quake(0.9, c, 620.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.03)
	h.trample(c, 60.0)
	h.fell(c, 44.0, (c - p).normalized())
	_kick("pitch", -1.1)
	_kick("z", -34.0)
	_kick("hz", -24.0)
	_kick("bu", 1.4)
	if h.bed != null:
		h.bed.leave(h.SandBed.HOLE, c, Vector2(50, 40), 9.0, 20.0, 16.0)
		h.bed.leave(h.SandBed.WAVE, c, Vector2(40, 32), 7.0, 0.0, 0.55, 0.0, 3.0)
		h.bed.crown(c, 26.0, 0.85)
	h.burst_turf(c, 7, 0.9)

func _st_spear(dt: float):
	_one_spear(dt, warn(), false)

## The same leg up, and it stays there: it twitches where the quick one would have come.
func _st_late(dt: float):
	_one_spear(dt, warn() * 1.65, true)

func _one_spear(dt: float, w: float, late: bool):
	if not _near(dt, 165.0):
		return
	if brain.once("go"):
		if _spear(_lead(0.3), w, _depth(), 0.85, 0.62 if not late else 0.8) < 0:
			_next()
			return
		mt = 0.0
	_stand(dt, 0.9)
	if mt < w:
		var u := mt / w
		pose("raise", {"pitch": 0.03 + 0.15 * u, "z": 104.0 - 12.0 * u, "bu": 0.3 + 0.3 * u})
		tight = 0.2 + 0.7 * u
		if late and mt > warn() * 0.9 and brain.once("twitch"):
			_kick("z", -60.0)
			_kick("pitch", -1.4)
			h.sound("sw_tell", -5.0)
	else:
		pose("strike")
		brisk = 1.8
	if mt > w + 0.42:
		_next()

## How deep: the last blow of an order that ends with it stuck goes right in.
func _depth() -> float:
	return 34.0 if brain.ending == "stuck" and brain.si >= brain.seq.size() else 12.0

func _st_pin(dt: float):
	_beats(dt, PIN, warn() * 0.92)

func _st_flurry(dt: float):
	if brain.once("beat"):
		beat_n = rng.randi() % 2
	_beats(dt, FLURRY[beat_n], warn() * 0.86)

## Leg after leg, to a beat.
func _beats(dt: float, row: Array, w: float):
	if not _near(dt, 150.0):
		return
	_go(dt, _perch(150.0), _face(), 95.0, 1.3)
	pose("raise", {"roll": 0.10 * sin(mt * 6.0)})
	tight = 0.5
	for i in range(row.size()):
		if mt >= float(row[i]) and brain.once("b%d" % i):
			for k in range(Body.LEGS):                           # the one that went in first comes out again
				if i > 1 and feet[k].own and not spears.any(func(x): return int(x.i) == k):
					_let_go(k)
					feet[k].u = 1.0
					feet[k].b = feet[k].at
					break
			_spear(_lead(0.35 if i % 2 == 0 else 0.0), w, _depth() if i >= row.size() - 2 else 12.0, 0.55, 0.55)
	if mt > float(row[-1]) + w + 0.4:
		_next()

## Straight over you and out at the other side.
func _st_march(dt: float):
	if line.is_empty():
		pose("stand")
		var side := _perch(250.0)
		_go(dt, side, _face(), PACE * 1.3, 2.4)
		if (p.distance_to(side) < 60.0 or mt > 1.6) and mt > 0.3:
			var d := (_lead(0.4) - p).normalized()
			var far := 0.0
			while far < 640.0 and h.field.grow(-110.0).has_point(p + d * (far + 20.0)):
				far += 20.0
			line = {"a": p, "d": d, "l": maxf(far, 120.0), "v": 0.0}
			mt = 0.0
			h.sound("sw_roar", -4.0)
		return
	var w := warn() * 0.9
	var d: Vector2 = line.d
	if mt < w:                                           # it leans back, and stamps
		var u := mt / w
		pose("march", {"z": lerpf(86.0, 132.0, u), "pitch": lerpf(-0.05, 0.2, u), "hz": 11.0 * u, "lp": -0.4})
		tight = u
		_go(dt, (line.a as Vector2) - d * 34.0 * u, d.angle(), 60.0, 2.4)
		if mt > w - 0.25 and brain.once("tell"):
			h.sound("sw_tell", 2.0)
		return
	brain.once("go")
	pose("march", {"pitch": -0.08, "bu": 0.2 + 0.08 * sin(mt * 9.0)})
	line.v = move_toward(float(line.v), 345.0, dt * 900.0)
	vel = d * float(line.v)
	p += vel * dt
	_turn_to(dt, d.angle(), 2.5)
	h.quake(0.18, p, 500.0)
	if ((p - (line.a as Vector2)).dot(d)) > float(line.l) or mt > w + 3.0:
		hits = []
		_next()

func _sweeper() -> int:
	var s := 1.0 if angle_difference(yaw, _face()) >= 0.0 else -1.0
	for k in ([0, 1, 2, 3, 4, 5, 6, 7] if s < 0.0 else [1, 0, 3, 2, 5, 4, 7, 6]):      # the leg on the far side comes across
		if not gone(k) and not feet[k].own:
			return k
	return -1

func _st_sweep(dt: float):
	if not _near(dt, 185.0):
		return
	if brain.once("leg"):
		var i := _sweeper()
		if i < 0:
			_next()
			return
		_start_arc(i, _face())
	if _reap(dt, warn() * 1.0, 0.62, mt) and mt > warn() + 0.95:
		_next()

func _start_arc(i: int, mid: float):
	var s := -1.0 if i % 2 else 1.0                      # its right comes round from its right
	arc = {"i": i, "mid": mid, "a0": mid + s * 1.55, "a1": mid - s * 1.45, "a": mid + s * 1.1, "s": s, "cut": 99.0}
	feet[i].own = true
	feet[i].deep = 0.0
	arc.from = feet[i].at
	h.sound("sw_raise", -2.0)

## One leg out flat and round. True once it is through.
func _reap(dt: float, w: float, long: float, s: float) -> bool:
	if arc.is_empty():
		return true
	var i: int = arc.i
	var f: Dictionary = feet[i]
	var flat: bool = h.phase == "last"
	if gone(i):
		arc = {}
		return true
	if s < w:                                            # drawn back, further and further
		var u := s / w
		pose("wind" if not flat else "coil", {"roll": 0.16 * float(arc.s) * u, "bs": -0.10 * float(arc.s) * u, "pitch": 0.05 * u})
		tight = 0.2 + 0.7 * u
		_turn_to(dt, float(arc.mid) + float(arc.s) * 0.45 * u, 1.6)
		arc.a = lerpf(float(arc.mid) + float(arc.s) * 1.0, float(arc.a0), smoothstep(0.0, 1.0, u))
		var r := REACH * lerpf(0.72, 0.94, u)
		var c := p + Vector2.from_angle(float(arc.a)) * r
		f.at = (arc.from as Vector3).lerp(_on_ground(c) + Vector3(0, 0, 26.0 + 74.0 * sin(PI * minf(1.0, u * 1.15)) + 2.0 * sin(t * 37.0) * u), smoothstep(0.0, 0.6, u))
		if s > w - 0.24 and brain.once("tell%d" % i):
			h.sound("sw_tell", 1.0)
			flash = maxf(flash, 0.3)
	else:
		var u := clampf((s - w) / long, 0.0, 1.0)
		if brain.once("go%d" % i):
			h.sound("sw_sweep", 3.0)
			_kick("roll", -1.5 * float(arc.s))
		pose("sweep" if not flat else "crawl", {"roll": -0.14 * float(arc.s), "bs": 0.12 * float(arc.s)})
		brisk = 1.8
		var was := float(arc.a)
		arc.a = lerpf(float(arc.a0), float(arc.a1), smoothstep(0.0, 1.0, u) * 0.6 + u * 0.4)
		_turn_to(dt, float(arc.mid) - float(arc.s) * 0.35, 2.6)
		var c := p + Vector2.from_angle(float(arc.a)) * REACH
		f.at = _on_ground(c) + Vector3(0, 0, 7.0)
		if u < 1.0:
			var a0 := was
			var a1 := float(arc.a)
			brain.land("arc%d" % i, func(x: Vector2):
				var r := x.distance_to(p)
				var b := angle_difference(float(arc.mid), (x - p).angle())
				var lo := minf(angle_difference(float(arc.mid), a0), angle_difference(float(arc.mid), a1)) - 0.09
				var hi := maxf(angle_difference(float(arc.mid), a0), angle_difference(float(arc.mid), a1)) + 0.09
				return r > (UNDER if not flat else 86.0) and r < REACH + 20.0 and b > lo and b < hi, bite() * 0.8, p, 56.0)
			if h.bed != null:
				var dir := Vector2.from_angle(float(arc.a))
				var side := dir.orthogonal() * -float(arc.s)
				for n in range(4):
					var e: Vector2 = p + dir * rng.randf_range(UNDER, REACH)
					h.bed.grain(side.y > 0.0, e, 3.0, side * rng.randf_range(60.0, 200.0), rng.randf_range(50.0, 170.0))
				h.bed.live(h.SandBed.HEAP, p + dir * 190.0 + side * 16.0, Vector2(80, 16), 9.0, 0.0, float(arc.a))
				if absf(float(arc.a) - float(arc.cut)) > 0.11:       # two furrows, bent the way it goes round
					arc.cut = float(arc.a)
					for r in [REACH - 6.0, REACH - 52.0]:
						h.bed.leave(h.SandBed.TROUGH, p + dir * r, Vector2(25, 11), 3.0, 6.0, 7.0, float(arc.a) + PI * 0.5)
					h.bed.puff(true, c, 5.0, 40.0, side * 50.0, 18.0, 1.0)
			h.trample(p + Vector2.from_angle(float(arc.a)) * 200.0, 60.0)
			h.fell(p + Vector2.from_angle(float(arc.a)) * 210.0, 52.0, Vector2.from_angle(float(arc.a)).orthogonal() * -float(arc.s))
	var a := Vector2.from_angle(float(arc.a))
	f.lean = Vector3(-a.x, -a.y, 0.42 if s >= w else 0.9 - 0.4 * s / w)
	if s > w + long + 0.12:
		_let_go(i)
		arc = {}
		return true
	return false

## One from each side, the second close behind the first.
func _st_scythe(dt: float):
	if not _near(dt, 175.0):
		return
	if brain.once("one"):
		var i := _sweeper()
		if i < 0:
			_next()
			return
		_start_arc(i, _face())
		scythe_0 = i
	var w := warn() * 0.95
	if not brain.told.has("two"):
		if _reap(dt, w, 0.58, mt):
			var i := scythe_0 ^ 1
			if gone(i) or feet[i].own:
				i = -1
				for k in range(Body.LEGS):
					if not gone(k) and not feet[k].own and k != scythe_0 and k % 2 != scythe_0 % 2:
						i = k
						break
			brain.once("two")
			mt = 0.0
			if i >= 0:
				_start_arc(i, _face())
		return
	if _reap(dt, w * 0.62, 0.55, mt) and mt > w * 0.62 + 0.8:
		_next()
var scythe_0 := 0

func _st_drop(dt: float):
	if not _near(dt, 60.0, 1.4):
		return
	_belly(dt, warn() * 1.05, 0.0)

## It lets itself fall. s0: how far into the move that begins.
func _belly(dt: float, w: float, s0: float):
	var s := mt - s0
	if s < w:
		var u := s / w
		pose("high", {"z": lerpf(98.0, 150.0, smoothstep(0.0, 0.9, u)), "roll": 0.05 * sin(s * 11.0) * u, "bu": 0.3 + 0.5 * u})
		tight = 0.3 + 0.7 * u
		_go(dt, h.inside(sc.player.p, 100.0) if u < 0.55 else p, yaw, 130.0, 1.0)
		if s > w - 0.26 and brain.once("tell"):
			h.sound("sw_tell", 2.0)
			_kick("z", 40.0)
		return
	vel = Vector2.ZERO
	pose("down")
	brisk = 3.4 if s < w + 0.4 else 1.2
	if s > w + 0.13 and brain.once("thud"):
		_slam(p, 1.0)
		brain.land("belly", func(x): return x.distance_to(p) < FALL_R, bite() * 1.0, p, 60.0)
		rings.append({"p": p, "t": 0.0, "id": "belly"})      # whoever it fell on has had enough
	if s > w + 1.15:
		_next()

func _slam(at: Vector2, k: float):
	h.sound("sw_drop", 4.0)
	h.quake(1.5 * k, at, 1000.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.06)
	_kick("z", 95.0)
	_kick("bu", -2.4)
	_kick("hz", -30.0)
	h.trample(at, 130.0)
	h.fell(at, 130.0, fwd())
	_leaves(8, 90.0, 120.0, 1.5)
	if h.bed != null:
		h.bed.leave(h.SandBed.HOLE, at, Vector2(118, 92), 13.0, 14.0, 14.0)
		h.bed.crown(at, 100.0, 1.4 * k)

func _st_cage(dt: float):
	var w := warn() * 0.95
	if not _near(dt, 120.0, 1.5):
		return
	if brain.once("legs"):
		cage_at = h.inside(sc.player.p, 130.0)
		for i in range(Body.LEGS):
			if not gone(i) and not feet[i].own:
				var c: Vector2 = cage_at + (Body.HOME[i] as Vector2).normalized().rotated(yaw) * 158.0
				feet[i].own = true
				feet[i].deep = 0.0
				spears.append({"i": i, "p": c, "t": -0.04 * i, "w": w, "r": 30.0, "id": "bar%d" % rng.randi(), "deep": 20.0, "dmg": 0.55, "from": feet[i].at, "follow": false, "till": 0.0, "wide": 0.0})
		h.sound("sw_roar", -1.0)
	_go(dt, cage_at, yaw, 260.0, 1.0)
	if mt < w + 0.35:
		pose("high", {"z": 114.0, "roll": 0.04 * sin(mt * 13.0)})
		tight = 0.6
		return
	_belly(dt, warn() * 0.92, w + 0.35)
var cage_at := Vector2.ZERO

# ---------------------------------------------------- two legs at once

var claws: Array = []                                # [the one on its right, the one on its left]

## Takes the foremost leg it has left on either side.
func _take():
	claws = []
	for side in [0, 1]:
		for i in [side, side + 2, side + 4, side + 6]:
			if not gone(i):
				claws.append(i)
				feet[i].own = true
				feet[i].deep = 0.0
				break
	h.sound("sw_raise", -2.0)

## Has them reach for a place: apart, how far each point is out to its side;
## up, how high over the ground; back, how flat they lie toward its body.
func _reach(dt: float, at: Vector2, apart: float, up: float, quick: float, back := 0.2):
	var d := (at - p).normalized()
	for i in claws:
		if gone(i):
			continue
		var out := d.rotated(PI * 0.5) * (1.0 if i % 2 == 0 else -1.0)
		var f: Dictionary = feet[i]
		f.own = true
		f.at = (f.at as Vector3).lerp(_on_ground(at + out * apart) + Vector3(0, 0, up), 1.0 - exp(-dt * quick))
		var way := Vector3(out.x * 0.75 - d.x * back, out.y * 0.75 - d.y * back, 1.0)
		f.lean = (f.lean as Vector3).lerp(way, 1.0 - exp(-dt * minf(quick, 14.0))) if (f.lean as Vector3).length() > 0.02 else way

## Between their points.
func _clasp() -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for i in claws:
		if not gone(i):
			c += feet[i].at
			n += 1
	return c / n if n > 0 else _on_ground(p + fwd() * 165.0)

func _tree_near(at: Vector2, r: float) -> Dictionary:
	for s in h.slabs:
		if int(s.state) < 2 and (((s.p as Vector2) - at) / Vector2(1.0, 0.8)).length() < r:
			return s
	return {}

func _st_grab(dt: float):
	if not _near(dt, 215.0):
		return
	if brain.once("take"):
		_take()
	var w := warn() * 1.12
	if mt < w:
		var u := mt / w
		if u < 0.66:
			grab_at = _lead(0.2)
		pose("look", {"hz": 3.0 + 13.0 * u, "hx": 29.0 - 8.0 * u, "pitch": 0.02 + 0.14 * u, "lr": 0.10 * sin(mt * 9.0) * u})
		tight = 0.2 + 0.8 * u
		_go(dt, grab_at - (grab_at - p).normalized() * 165.0, (grab_at - p).angle(), 170.0, 2.4)
		_reach(dt, grab_at, 60.0 + 95.0 * u, 60.0 + 130.0 * u, 9.0)      # wide open, one on either side of you
		if u < 0.7 and _tick(dt, 0.2):
			h.sound("sw_click", -6.0 + 5.0 * u)
		if mt > w - 0.25 and brain.once("tell"):
			h.sound("sw_tell", 2.0)
		return
	pose("grab")
	brisk = 2.7 if mt < w + 0.5 else 1.0
	_go(dt, grab_at - (grab_at - p).normalized() * 150.0, (grab_at - p).angle(), 330.0, 3.0)
	_reach(dt, grab_at, 13.0, 4.0, 26.0)
	if mt > w + 0.17 and brain.once("shut"):
		h.sound("sw_grab", 2.0)
		h.quake(0.6, grab_at, 500.0)
		var tr := _tree_near(grab_at.lerp(p, 0.12), 58.0)
		if not tr.is_empty():
			_catch(tr)
			return
		if h.bed != null:
			h.bed.leave(h.SandBed.TROUGH, grab_at, Vector2(40, 26), 5.0, 10.0, 8.0, yaw)
			h.bed.crown(grab_at, 26.0, 0.6)
		var had := false
		if not sc.dead and not h.hold() and (sc.player.p as Vector2).distance_to(grab_at) < GRAB_R:
			if float(sc.player.roll) > 0.0:
				brain.dodged()
			else:
				had = true
		if had:
			_seize()
			return
	if mt > w + 0.85:
		_next()
var grab_at := Vector2.ZERO

func _seize():
	held = {"t": 0.0, "need": top * HOLD, "z": 0.0, "k": 0.0}
	sc.player.roll = 0.0
	line = {}
	h.sound("sw_click", 2.0)
	sc.hurt_flash = 1.0
	sc.g.notify("It has you! Shoot until it lets go", h.RED)

func _holding(dt: float):
	held.t = float(held.t) + dt
	held.k = minf(1.0, float(held.k) + dt * 1.5)
	var u: float = float(held.t) / HOLD_T
	pose("lift", {"roll": 0.09 * sin(t * 7.0), "hy": 5.0 * sin(t * 7.0 + 0.6), "lr": 0.22 * sin(t * 7.0 + 1.0), "hz": 14.0 + 6.0 * sin(t * 9.0)})      # it shakes you
	tight = u
	free = true
	_go(dt, p, yaw, 0.0)
	_reach(dt, p + fwd() * 170.0 + fwd().orthogonal() * 16.0 * sin(t * 7.0), 12.0, 104.0 * smoothstep(0.0, 0.7, float(held.k)) + 9.0 * sin(t * 9.0), 12.0, 0.5)
	if sc.dead:
		held = {}
		return
	if float(held.need) <= 0.0:
		_drop_you(true)
	elif float(held.t) >= HOLD_T:
		_drop_you(false)

## You hang between its points.
func _carried():
	var c := _clasp()
	var at := Vector2(c.x, c.y)
	sc.player.p = h.inside(at, 14.0)
	held.z = maxf(0.0, (c.z - h.ground(at) - 16.0)) * smoothstep(0.0, 0.6, float(held.k))
	sc.player.moving = false

func _drop_you(cut: bool):
	held = {}
	var at: Vector2 = h.inside(p + fwd() * 250.0 + fwd().orthogonal() * rng.randf_range(-50, 50), 30.0)
	sc.player.p = sc.clear_spot(at)
	sc.player.since_hit = 0.0
	if cut:
		h.sound("sw_hurt", 2.0)
		sc.g.notify("It let go! Now, while it reels", Color("#ffcf4a"))
		for i in claws:                                  # you shot at what held you
			if not gone(i):
				legs[i] = maxf(top * 0.004, float(legs[i]) - top * 0.01)
		brain.stop()
		_kick("hz", 36.0)
		_kick("lr", 4.0)
		_open_up("spent")
	else:
		h.sound("sw_grab", 4.0)
		sc.hurt_player(bite() * 1.15, p, true)
		h.quake(0.9, at, 500.0)
		_next()

## Its points are deep in a great tree.
func _catch(tr: Dictionary):
	h.hit_crag(tr, (Vector2(tr.p) - p).normalized())
	_chips(tr.p, 14)
	brain.stop()
	h.sound("sw_crack", 2.0)
	h.sound("sw_hurt", 0.0)
	line = {}
	_let_all()
	_take()
	wane = _long("caught")
	caught_at = tr.p
	_to("caught")
	sc.feel.hold = maxf(float(sc.feel.hold), 0.09)
	sc.g.notify("Its legs are caught in the tree!", Color("#ffcf4a"))
var caught_at := Vector2.ZERO

func _chips(at: Vector2, n: int):
	for i in range(n):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 170.0)
		sc.acts.bit("", at + v * 0.1, h.ground(at) + rng.randf_range(16.0, 90.0), v, rng.randf_range(50.0, 200.0), rng.randf_range(0.9, 1.6), rng.randf_range(0.8, 1.5), N + "chip_%d" % (rng.randi() % 3))

# ------------------------------------------------------- it pulls the wood down

func _great_tree() -> Dictionary:
	var best := INF
	var out := {}
	for s in h.slabs:
		if int(s.state) < 2:
			var d: float = (s.p as Vector2).distance_to(sc.player.p)
			if d < minf(best, 330.0) and d > 70.0:
				best = d
				out = s
	return out

func _st_fell(dt: float):
	if line.is_empty():
		if brain.once("pick"):
			fell_s = _great_tree()
		if fell_s.is_empty():
			_next()
			return
		pose("stand")
		var c: Vector2 = fell_s.p
		var d := ((sc.player.p as Vector2) - c).normalized()
		var at: Vector2 = h.inside(c - d * 120.0, 100.0)
		_go(dt, at, (c - p).angle(), PACE * 1.7, 2.6)
		if p.distance_to(at) < 60.0 or mt > 2.4:
			mt = 0.0
			line = {"a": c, "d": d, "l": TREE_L, "v": 0.0, "tree": true}
			for i in [0, 1]:
				if not gone(i) and not feet[i].own:
					feet[i].own = true
					feet[i].deep = 0.0
					_send(i, feet[i].at, 0.4, 0.0)
			h.sound("sw_raise", 0.0)
		return
	var w := warn() * 1.15
	var d: Vector2 = line.d
	var c: Vector2 = line.a
	if mt < w:                                           # it has it by the top, and rocks it loose
		var u := mt / w
		if u < 0.5:
			line.d = (d.lerp((_lead(0.2) - c).normalized(), minf(1.0, dt * 4.0))).normalized()
		pose("raise", {"z": 114.0, "pitch": 0.10 + 0.12 * sin(mt * 8.0) * u, "hz": 5.0})
		tight = 0.3 + 0.7 * u
		_turn_to(dt, d.angle(), 1.6)
		vel = Vector2.ZERO
		fell_s.shake = maxf(float(fell_s.shake), 0.3 + 0.9 * u)
		fell_s.lean = 0.10 * u * sin(mt * 8.0)
		for i in [0, 1]:
			if feet[i].own:
				var side := d.orthogonal() * (13.0 if i == 0 else -13.0)
				var g := Vector3(c.x + side.x - d.x * 12.0, c.y + side.y - d.y * 12.0, h.ground(c) + 104.0 + 4.0 * sin(mt * 16.0 + i))
				feet[i].at = (feet[i].at as Vector3).lerp(g, minf(1.0, dt * 7.0))
				feet[i].lean = Vector3(-d.x * 0.9, -d.y * 0.9, 0.7)
		if _tick(dt, 0.12):
			_chips(c, 1)
			h.quake(0.25 * u, c, 600.0)
		if mt > 0.2 and brain.once("creak"):
			h.sound("sw_creak", 2.0)
		if mt > w - 0.24 and brain.once("tell"):
			h.sound("sw_tell", 1.0)
		return
	pose("strike", {"z": 102.0})
	if brain.once("over"):
		h.sound("sw_fell", 3.0)
		falling = {"s": fell_s, "d": d, "u": 0.0}
		sc.solids.erase(fell_s.box)
		fell_s.erase("lean")
		fell_s.state = 3                                 # nothing is drawn there while it falls
	for i in [0, 1]:
		if feet[i].own and mt > w + 0.18:
			_let_go(i)
	if mt > w + 1.0:
		_next()
var fell_s := {}

func _fall_step(dt: float):
	if falling.is_empty():
		return
	falling.u = minf(1.0, float(falling.u) + dt / 0.5)
	if float(falling.u) < 1.0:
		return
	var s: Dictionary = falling.s
	var d: Vector2 = falling.d
	var c: Vector2 = s.p
	falling = {}
	s.state = 2
	s.shake = 1.0
	logs.append({"p": c + d * 128.0, "a": d.angle()})
	brain.land("tree%d" % rng.randi(), func(x): return Geometry2D.get_closest_point_to_segment(x, c + d * 16.0, c + d * TREE_L).distance_to(x) < TREE_R, bite() * 1.0, c + d * 100.0, 40.0)
	h.sound("sw_drop", 3.0)
	h.quake(1.2, c + d * 120.0, 800.0)
	h.fell(c + d * 120.0, 70.0, d)
	if h.bed != null:
		h.bed.leave(h.SandBed.TROUGH, c + d * 130.0, Vector2(112, 30), 6.0, 5.0, 16.0, d.angle())
		h.bed.splash(c + d * 20.0, c + d * TREE_L, 20.0, 1.0)
	for i in range(5):
		_chips(c + d * (40.0 + 42.0 * i), 3)
		h.dust(c + d * (40.0 + 42.0 * i), 4.0, 1.2, 14.0)

# --------------------------------------------------------------- it crawls

func _st_lunge(dt: float):
	if line.is_empty():
		pose("crawl")
		var at := _perch(260.0)
		_go(dt, at, _face(), PACE * 0.9, 2.2)
		if (p.distance_to(at) < 90.0 or mt > 1.1) and mt > 0.25:
			var d := (_lead(0.35) - p).normalized()
			line = {"a": p, "d": d, "l": clampf(p.distance_to(sc.player.p) + 120.0, 260.0, 460.0), "v": 0.0}
			mt = 0.0
			_take()
			h.sound("sw_click", 0.0)
		return
	var w := warn() * 1.0
	var d: Vector2 = line.d
	if mt < w:
		var u := mt / w
		if u < 0.5:
			line.d = (d.lerp((_lead(0.3) - p).normalized(), minf(1.0, dt * 5.0))).normalized()
		pose("coil", {"hx": 29.0 - 9.0 * u, "z": 48.0 - 12.0 * u, "bu": 0.2 + 0.5 * u, "bs": 0.08 * sin(mt * 8.0) * u})
		tight = 0.3 + 0.7 * u
		_go(dt, (line.a as Vector2) - d * 40.0 * u, d.angle(), 80.0, 3.0)
		_reach(dt, p + d * (175.0 - 45.0 * u), 66.0 - 20.0 * u, 50.0 + 95.0 * u, 9.0, 0.6)       # drawn back, points at you
		if mt > w - 0.24 and brain.once("tell"):
			h.sound("sw_tell", 2.0)
		return
	pose("drive")
	brisk = 2.0
	if brain.once("go"):
		h.sound("sw_roar", 0.0)
		_kick("bu", -2.0)
	line.v = move_toward(float(line.v), 640.0 if (p - (line.a as Vector2)).dot(d) < float(line.l) - 70.0 else 60.0, dt * 2900.0)
	vel = d * float(line.v)
	p = h.inside(p + vel * dt, 70.0)
	_turn_to(dt, d.angle(), 3.0)
	_reach(dt, p + d * 190.0, 24.0, 22.0, 45.0, 1.3)     # its two points go first
	var nose := p + d * 185.0
	if float(line.v) > 200.0:
		var back := p - d * 20.0
		brain.land("lunge", func(x): return Geometry2D.get_closest_point_to_segment(x, back, nose).distance_to(x) < 62.0, bite() * 0.95, p, 50.0)
		var tr := _tree_near(p + d * 150.0, 62.0)
		if not tr.is_empty():
			vel = Vector2.ZERO
			_catch(tr)
			return
		h.fell(nose, 66.0, d)
		h.trample(nose, 60.0)
		h.quake(0.3, p, 500.0)
		if h.bed != null:
			for s in [-1.0, 1.0]:
				var e: Vector2 = p + d * 60.0 + d.orthogonal() * s * 50.0
				h.bed.grain(s > 0.0, e, 3.0, d.orthogonal() * s * rng.randf_range(40, 150) + d * 60.0, rng.randf_range(40.0, 170.0))
			if _tick(dt, 0.04):
				h.bed.leave(h.SandBed.TROUGH, p + d * 40.0, Vector2(50, 44), 6.0, 5.0, 9.0, d.angle())
				h.bed.puff(true, p - d * 30.0, 6.0, 52.0, -d * 40.0, 16.0, 1.1)
	if mt > w + 0.45 and brain.once("shut"):
		h.sound("sw_grab", 0.0)
	if mt > w + 0.95:
		_next()

func _st_snap(dt: float):
	if not _near(dt, 200.0, 0.8):
		return
	if brain.once("take"):
		_take()
	var w := warn() * 0.80
	if mt < w:
		var u := mt / w
		if u < 0.6:
			grab_at = _lead(0.15)
		pose("coil", {"hx": 31.0 - 10.0 * u, "hy": 6.0 * sin(mt * 12.0) * u, "lr": 0.25 * u * (1.0 if brain.si % 2 else -1.0)})
		tight = u
		_go(dt, grab_at - (grab_at - p).normalized() * 215.0, (grab_at - p).angle(), 150.0, 3.0)
		_reach(dt, grab_at, 50.0 + 70.0 * u, 50.0 + 110.0 * u, 11.0)
		if mt > w - 0.22 and brain.once("tell"):
			h.sound("sw_tell", 0.0)
		return
	pose("drive")
	brisk = 3.0
	_go(dt, grab_at - (grab_at - p).normalized() * 190.0, (grab_at - p).angle(), 420.0, 3.0)
	_reach(dt, grab_at, 14.0, 0.0, 40.0)
	if mt > w + 0.10 and brain.once("shut"):
		h.sound("sw_grab", 2.0)
		h.quake(0.5, grab_at, 500.0)
		brain.land("snap", func(x): return x.distance_to(grab_at) < 56.0, bite() * 0.75, p, 44.0)
		if h.bed != null:
			h.bed.leave(h.SandBed.TROUGH, grab_at, Vector2(42, 28), 5.0, 8.0, 8.0, yaw)
			h.bed.crown(grab_at, 26.0, 0.5)
	if mt > w + 0.55:
		_next()

## It stands up straight, winds its legs together and is a tree again, hard as
## one. Its roots come up along lines out from it, and then between them; and
## it opens, and is a spider.
func _st_roots(dt: float):
	if not _near(dt, 230.0, 1.2):
		return
	var w := maxf(warn() * 1.15, 1.25)
	var end := w + (1.55 if h.tier() >= 5 else 0.85) + 0.35
	_go(dt, p, yaw, 0.0)
	var n := 7
	if brain.once("in"):
		root_at = p
		h.sound("sw_roots", 1.0)
		h.sound("sw_creak", 0.0)
		var a: float = _face()
		for i in range(n):
			roots.append({"a": a + TAU * i / n, "t": -w, "w": w, "id": "root%d" % rng.randi()})
			roots.append({"a": a + TAU * (i + 0.5) / n, "t": -w - 0.85, "w": 0.85, "id": "root%d" % rng.randi()})
		if h.tier() >= 5:
			for i in range(n):
				roots.append({"a": a + TAU * i / n, "t": -w - 1.55, "w": 0.7, "id": "root%d" % rng.randi()})
	pose("stand" if h.phase != "last" else "crawl")
	if mt < end:
		form_to = 1.0
		form_s = 1.25
		tight = 0.5 * form
		h.quake(0.22, sc.player.p, 700.0)
		return
	_unfold(1.3)
	if form <= 0.03:
		shut = false
		_next()

## Out of the tree: the ground lets go of it, and its legs swing out.
func _unfold(s: float):
	form_s = s
	if brain.once("unfold"):
		h.sound("sw_wake", 0.0)
		h.quake(0.7, p, 900.0)
		_kick("pitch", 0.8)
		tilt_v -= fwd() * 0.9
		_leaves(14, 120.0, 230.0, 1.8)
		for f in feet:
			h.burst_turf(Vector2(f.at.x, f.at.y), 4, 0.8)

func _roots_step(dt: float):
	for r in roots:
		var was := float(r.t)
		r.t = was + dt
		if was < 0.0 and was > -float(r.w) and rng.randf() < dt * 26.0 * (1.2 + was / float(r.w)):      # the turf stirs over it
			h.burst_turf(root_at + Vector2.from_angle(float(r.a)) * rng.randf_range(80.0, ROOT_L), 1, 0.45)
		if was < 0.0 and float(r.t) >= 0.0:
			var d := Vector2.from_angle(float(r.a))
			var a: Vector2 = root_at + d * 70.0
			var b: Vector2 = root_at + d * ROOT_L
			brain.land(r.id, func(x): return Geometry2D.get_closest_point_to_segment(x, a, b).distance_to(x) < ROOT_R, bite() * 0.6, root_at, 14.0)
			h.sound("sw_spear", -4.0)
			h.quake(0.5, sc.player.p, 700.0)
			if h.bed != null:
				for i in range(Body.LEGS):
					h.bed.leave(h.SandBed.HEAP, a.lerp(b, (i + 0.5) / 6.0), Vector2(44, 17), 9.0, 0.0, 6.0, float(r.a))
				h.bed.splash(a, b, 9.0, 0.5)
	roots = roots.filter(func(r): return float(r.t) < 1.1)

# --------------------------------------------------------------- openings

func _open_up(k: String):
	if sc.spare_mags() <= 0 and int(sc.player.ammo) < int(sc.stats().mag) / 2:
		_mags()
	if k == "stuck" and not feet.any(func(f): return f.own):
		k = "spent"
	brain.fresh()
	wane = _long(k)
	if k != "stuck":
		_let_all()
		h.sound("sw_tired", 0.0)
	else:
		h.sound("sw_creak", 0.0)
	_to(k)

func _mags():
	sc.g.loadout.restock(false)
	sc.g.notify("Your ship dropped you full magazines", Color("#8fe07a"))

## All that glowed is broken: down it goes, wherever it is.
func topple():
	if st in OPENS:
		wane = brain.long(wane)
	elif held.is_empty() and form < 0.3 and not st in ["wake", "sleep", "break", "run", "bay", "rise", "dying", "dead"]:
		_crash("It can't see where it steps. It's coming down!" if h.phase != "last" else "Its back is broken. It's coming down!")

func _long(k: String) -> float:
	return brain.long(float(OPENS[k]) * h.by_tier(OPEN) * (1.25 if k == "caught" and h.read("rub") else 1.0))

## Up to the joint in the ground: it hauls, and hauls, and then it's out.
func _op_stuck(dt: float):
	var pull := maxf(0.0, sin(mt * 4.6)) * (1.0 if wane > 0.4 else 1.6)
	pose("stuck", {"pitch": -0.13 + 0.17 * pull, "z": 82.0 + 13.0 * pull, "roll": 0.09 * sin(mt * 4.6), "hz": -3.6 + 6.0 * pull, "ly": 0.3 * sin(mt * 2.3)})
	tight = pull
	vel = Vector2.ZERO
	yaw_v = lerpf(yaw_v, 0.0, minf(1.0, dt * 4.0))
	for i in range(Body.LEGS):
		if feet[i].own:
			feet[i].deep = 34.0 - 7.0 * pull
			if pull > 0.8 and _tick(dt, 0.4):
				h.sound("sw_creak", -8.0)
				h.burst_turf(Vector2(feet[i].at.x, feet[i].at.y), 3, 0.6)
	if wane <= 0.0 or not feet.any(func(f): return f.own):
		for i in range(Body.LEGS):
			if feet[i].own:
				h.burst_turf(Vector2(feet[i].at.x, feet[i].at.y), 9, 1.1)
				_let_go(i)
		_kick("pitch", 1.8)
		_kick("z", 60.0)
		_next()

func _op_spent(dt: float):
	_pant(dt, "spent" if h.phase != "last" else "crawl")

func _op_drained(dt: float):
	_pant(dt, "spent" if h.phase != "last" else "down")

func _pant(dt: float, n: String):
	var b := sin(mt * 5.2)
	pose(n, {"hz": float((POSES[n] as Dictionary).get("hz", 0.0)) + 2.0 * b, "z": float((POSES[n] as Dictionary).z) + 2.5 * b, "roll": 0.05 * sin(mt * 2.1)})
	_go(dt, p, _face(), 0.0, 0.5)
	if wane <= 0.0:
		_next()

func _op_caught(dt: float):
	var pull := maxf(0.0, sin(mt * 5.0))
	pose("caught", {"pitch": -0.12 + 0.2 * pull, "roll": 0.12 * sin(mt * 2.5), "hx": 33.0 - 5.0 * pull, "lr": 0.2 * sin(mt * 5.0)})
	free = true
	tight = pull
	var d := (caught_at - p).normalized()
	_go(dt, caught_at - d * (172.0 + 10.0 * pull), d.angle(), 160.0, 2.4)
	_reach(dt, caught_at - d * 12.0, 13.0, 46.0 + 7.0 * pull, 24.0, 0.5)
	if pull > 0.9 and _tick(dt, 0.35):
		h.sound("sw_creak", -5.0)
		_chips(caught_at, 2)
		for s in h.slabs:
			if s.p == caught_at:
				s.shake = 0.7
	if wane <= 0.0:
		_chips(caught_at, 8)
		h.sound("sw_crack", -2.0)
		_kick("hx", -34.0)
		_kick("pitch", 1.5)
		_next()

func _crash(say: String):
	brain.stop()
	held = {}
	line = {}
	hits = []
	roots = []
	_let_all()
	_to("crash")
	wane = _long("crash")
	sc.g.notify(say, Color("#ffcf4a"))
	h.sound("sw_hurt", 3.0)

func _op_crash(dt: float):
	pose("crash")
	brisk = 1.9
	free = true
	vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 4.0))
	p = h.inside(p + vel * dt, 90.0)
	yaw_v = lerpf(yaw_v, 0.0, minf(1.0, dt * 3.0))
	if float(q.z[0]) < 42.0 and brain.once("thud"):
		_slam(p, 1.2)
		h.sound("sw_crash", 4.0)
	if mt > 1.4 and _tick(dt, 0.7):                     # it scrabbles
		_kick("roll", rng.randf_range(-1.6, 1.6))
		_kick("hz", 13.2)
		_kick("ly", rng.randf_range(-3.0, 3.0))
		var live: Array = range(Body.LEGS).filter(func(i): return not gone(i) and not feet[i].own and float(feet[i].u) >= 1.0)
		if not live.is_empty():
			var i: int = live[rng.randi() % live.size()]
			_send(i, _on_ground(_home(i) + Vector2.from_angle(rng.randf() * TAU) * 30.0), 0.35, 60.0)
	if wane <= 0.0:
		brain.stop()
		_to("rise")

func _st_rise(dt: float):
	pose("stand" if h.phase != "last" else "crawl")
	_stand(dt)
	if brain.once("up"):
		h.sound("sw_roar", -1.0)
		h.burst_turf(p, 12, 1.4)
		_kick("z", 60.0)
	if mt > 0.9:
		_next()

# ------------------------------------------------------ it turns, runs, ends

## Past the middle: it rears, and the wood comes down round you.
func _st_break(dt: float):
	pose("cry", {"roll": 0.12 * sin(mt * 6.0), "z": 126.0 + 8.0 * sin(mt * 5.0), "ly": 0.4 * sin(mt * 4.0)})
	free = mt < 2.0
	tight = 0.8
	_go(dt, p, _face(), 0.0, 0.8)
	if brain.once("cry"):
		h.sound("sw_roar", 4.0)
		h.quake(1.0, sc.player.p, 1200.0)
		sc.g.notify("It has stopped stalking you. Now it's pulling the wood down", h.RED)
	for i in range(h.trees.size()):                      # everything thin goes over, away from it
		var x: Dictionary = h.trees[i]
		if mt > 0.5 + 0.10 * i and brain.once("t%d" % i) and float(x.fell) < 0.0 and (x.p as Vector2).distance_to(p) < 620.0:
			h.fell(x.p, 4.0, ((x.p as Vector2) - p).normalized())
	for i in [0, 1, 2, 3]:                               # it stamps
		if mt > 0.35 + 0.42 * i and brain.once("s%d" % i):
			var k: int = [0, 1, 0, 1][i]
			if not gone(k) and not feet[k].own:
				_send(k, _on_ground(_home(k)), 0.34, 96.0)
			_kick("pitch", -1.2)
			h.quake(0.6, p, 900.0)
	if mt > 2.5:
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
	h.sound("sw_hurt", 2.0)
	sc.g.notify("It's hurt, and limping back to where it slept", Color("#ffcf4a"))

func _st_run(dt: float):
	var c: Vector2 = h.lair
	pose("march", {"roll": 0.12 * sin(mt * 6.0), "z": 90.0 + 9.0 * sin(mt * 6.0), "hz": -6.0})
	free = true
	var d := c - p
	_go(dt, c, d.angle() if d.length() > 60.0 else _face(), PACE * 1.5, 2.0)
	if _tick(dt, 0.5):                                   # it bleeds light
		sc.acts.bit("", p, h.ground(p) + high(), Vector2.from_angle(rng.randf() * TAU) * 40.0, 20.0, 1.4, 1.2, "vx_act_ember")
	if (p.distance_to(c) < 70.0 and mt > 3.0 or mt > 9.0) and ((sc.player.p as Vector2).distance_to(c) < 560.0 or mt > 13.0):
		h.to("last")
		_mags()
		_to("bay")

## Back where it slept it tries to be a tree once more. It hasn't the strength:
## it comes apart, its legs give way, and it goes on anyway.
func _st_bay(dt: float):
	_go(dt, p, yaw if mt < BAY else _face(), 0.0, 1.4)
	if mt < BAY:
		pose("stand", {"roll": 0.10 * sin(mt * 19.0) * smoothstep(1.4, BAY, mt)})
		form_to = 1.0
		form_s = 1.3
		if mt > 1.4 and _tick(dt, 0.12):
			_leaves(2, 100.0, 230.0)
			h.quake(0.25, p, 900.0)
		return
	_unfold(0.8)
	var u := mt - BAY
	pose("down" if u < 1.1 else "crawl", {"hz": 8.0 if u > 1.1 else 1.2})
	brisk = 1.6
	if form < 0.3 and float(q.z[0]) < 44.0 and brain.once("thud"):
		_slam(p, 1.0)
	if u > 1.3 and brain.once("cry"):
		h.sound("sw_roar", 3.0)
		h.quake(0.9, sc.player.p, 900.0)
		sc.g.notify("Its legs won't carry it any more. It's crawling", h.RED)
	if u > 2.2:
		shut = false
		brain.stop()
		brain.recent = []
		_next()
const BAY := 2.1

func _die():
	hp = 0.0
	brain.stop()
	held = {}
	hits = []
	rings = []
	roots = []
	line = {}
	_let_all()
	_to("dying")
	h.sound("sw_roar", 4.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.2)

## It gets up on its legs once more, all the way, and folds.
func _st_dying(dt: float):
	free = true
	vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 3.0))
	yaw_v = lerpf(yaw_v, 0.0, minf(1.0, dt * 2.0))
	if mt < 1.9:
		var u := mt / 1.9
		pose("cry", {"z": lerpf(60.0, 104.0, smoothstep(0.0, 0.8, u)), "roll": 0.16 * sin(mt * 7.0) * u, "ly": 0.5 * sin(mt * 5.0)})
		tight = 1.0
		if _tick(dt, 0.12):
			_leaves(2, 80.0, 160.0)
			h.quake(0.3, p, 900.0)
		return
	pose("dead")
	brisk = 1.25 if mt < 2.9 else 0.8
	if float(q.z[0]) < 46.0 and brain.once("thud"):
		_slam(p, 1.3)
		h.sound("sw_crash", 5.0)
		for i in range(10):
			h.dust(p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 200.0), 4.0, rng.randf_range(1.0, 1.8), 18.0)
	if mt > 2.8:                                         # like any spider: they curl in
		for i in range(Body.LEGS):
			if mt > 2.9 + 0.16 * i and brain.once("curl%d" % i) and not gone(i):
				feet[i].own = true
				feet[i].from = feet[i].at
			if feet[i].own and feet[i].has("from"):
				var u := smoothstep(2.9 + 0.16 * i, 4.2 + 0.16 * i, mt)
				feet[i].at = (feet[i].from as Vector3).lerp(_curled(i), u) + Vector3(0, 0, 26.0 * sin(PI * u))
				feet[i].lean = _curl_lean(i) * u + Vector3(0, 0, 1.0 - u)
	shut = mt > 4.6
	if mt > 6.0:
		_lie_dead()
		h.killed()

func _curled(i: int) -> Vector3:
	var c: Vector2 = p + (Body.HOME[i] as Vector2).rotated(yaw) * V * [0.86, 0.72, 0.80, 0.92, 0.74, 0.84, 0.78, 0.9][i]
	return _on_ground(c) + Vector3(0, 0, 12.0 + 7.0 * (i % 3))

func _curl_lean(i: int) -> Vector3:
	var d := (Body.HOME[i] as Vector2).rotated(yaw).normalized()
	return Vector3(d.x * 0.9, d.y * 0.9, 0.55)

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
	crown = 0.0
	form = 0.0
	form_to = 0.0
	shut = true
	yaw_v = 0.0
	vel = Vector2.ZERO
	hang = Vector2.ZERO
	pose("dead")
	for k in q:
		q[k] = [want[k], 0.0]
	for i in range(Body.LEGS):
		feet[i].own = true
		feet[i].at = _curled(i)
		feet[i].lean = _curl_lean(i)
		feet[i].sunk = 0.0
		feet[i].u = 1.0
	_settle()

func loot_at() -> Dictionary:
	if st != "dead" or taken:
		return {}
	var c := Body.head_at(o, Vector3(66, 40, 0))
	return {"p": sc.clear_spot(Vector2(c.x, c.y))}

func loot() -> Array:
	taken = true
	h.terms.taken = true
	return sc.g.giants.loot(h.terms)

## You are back on your feet at the camp (giant_hunt.gd fall()): it starts
## this half of the fight again, what you broke stays broken.
func again():
	held = {}
	hits = []
	rings = []
	roots = []
	line = {}
	falling = {}
	_let_all()
	if h.phase == "last":
		hp = maxf(hp, top * FLEE)
	else:
		hp = maxf(hp, top * (HALF if changed else 1.0))
		if not changed:
			hp = minf(hp, top * maxf(HALF + 0.05, 1.0 - JOINT * gone_legs()))
	brain.again()
	sc.rolls.edge = 0.0
	under_t = 0.0
	p = h.lair if h.phase == "last" else h.inside(Vector2(h.camp.x, h.field.end.y - 618.0), 110.0)
	vel = Vector2.ZERO
	yaw = _face()
	for i in range(Body.LEGS):
		feet[i].own = false
		feet[i].u = 1.0
		feet[i].deep = 0.0
		feet[i].at = _on_ground(_home(i))
		feet[i].b = feet[i].at
	_to("rise")
	mt = 0.3

# -------------------------------------------------------------- what runs on

func _effects(dt: float):
	_spears(dt)
	_fall_step(dt)
	_roots_step(dt)
	for x in hits:
		x.t = float(x.t) + dt
	hits = hits.filter(func(x): return float(x.t) < 0.0)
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
					h.bed.live(h.SandBed.HEAP, c + a * now, Vector2(30.0 + 6.0 * sin(i * 1.9), now * 0.21), (13.0 + 4.0 * sin(i * 3.3)) * k + 3.0, 0.0, a.angle(), 0.1 + 0.03 * i)
					if i % 2 == 0:
						h.bed.grain(a.y > 0.0, c + a * now, 3.0, a * 130.0, rng.randf_range(50.0, 150.0) * (0.3 + k))
			h.trample(sc.player.p, 20.0 if absf((sc.player.p as Vector2).distance_to(c) - now) < 30.0 else 1.0)
	rings = rings.filter(func(r): return 60.0 + RING_V * float(r.t) < RING_R)

# ------------------------------------------------------------------ hitting

func _spot(v: Vector3, key: String, r: float):
	var gz: float = h.ground(Vector2(v.x, v.y))
	spots.append([Vector2(v.x, v.y - (v.z - gz - sc.GUN_H) * sc.vox.view_tan), key, v, r])

func _aim_points():
	spots = []
	if o.is_empty():
		return
	for i in range(Body.LEGS):
		if not gone(i):
			var b: Array = Body.bones(o, i)
			_spot(b[2], "l%d" % i, 25.0)
	_spot(Body.head_at(o, Vector3(24, 0, 4)), "face", 38.0)
	_spot(Vector3(o.at.x, o.at.y, o.at.z - 14.0), "belly", 40.0)
	var bk: Array = Body.back(o)
	_spot(bk[0][0], "back", 38.0)
	_spot(bk[2][0], "back", 32.0)

func under() -> bool:
	return (sc.player.p as Vector2).distance_to(p) < UNDER + 20.0

## How much of a round gets through there.
func soft(key: String) -> float:
	if h.phase == "wake" or st in ["break", "run", "bay", "dying"]:
		return 0.05
	if form > 0.55:                                      # nothing but bark
		return 0.06
	var on: bool = st in OPENS
	if key.length() == 2:
		var i := int(key[1])
		if h.phase == "fight" and gone_legs() >= 3:
			return 0.45 if on else 0.2                   # three it can't do without
		if st in ["stuck", "caught"] and feet[i].own:
			return 1.45
		return 1.1 if on else 0.95 if float(lit[i]) > 0.5 else 0.30       # shut, it is mostly wood
	var down: bool = st in ["crash", "caught", "drained"]
	match key:
		"face":
			return (1.3 if broken("face") else 1.1) if on else 0.32
		"belly":
			return 0.9 if on else 0.42 if under() else 0.16
		"back":
			return 0.5 if down else 0.10
	return 0.2

func _hit(a: Vector2, b: Vector2, from: Vector2, skip := []) -> Array:
	var best := INF
	var at: Array = []
	for x in spots:
		if skip.has(x[1]):
			continue
		var c := Geometry2D.get_closest_point_to_segment(x[0], a, b)
		if c.distance_to(x[0]) < float(x[3]):
			var d: float = (x[0] as Vector2).distance_to(from) - (46.0 if str(x[1]).length() == 2 else 0.0)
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
		sc.acts.chips(c - dir * 14.0, -dir, 2, sc.GUN_H, "vx_act_ember", 0.6)
	else:
		sc.acts.chips(c - dir * 14.0, -dir, 2, sc.GUN_H, N + "chip_0", 0.5)
	if int(b.get("pierce", 0)) > 0:
		b.pierce = int(b.pierce) - 1
		b.wild = b.get("wild", []) + [x[1]]
	else:
		b.life = -1.0

func on_line(a: Vector2, b: Vector2) -> bool:
	return not _hit(a, b, a).is_empty()

func _strike(x: Array, dmg: float) -> float:
	var key: String = x[1]
	var limb := key.length() == 2
	var k: float = brain.worth(("legs" if float(lit[int(key[1])]) > 0.5 else "") if limb else key, soft(key))
	if k > 0.4:
		sc.feel.mark("hit")
	if key.length() == 2:
		heat[key] = 1.0 if k > 0.6 else 0.6
		var i := int(key[1])
		if not gone(i) and not st in ["dying", "dead"]:
			legs[i] = float(legs[i]) - dmg * k
			if h.phase == "fight" and gone_legs() > 3:   # it will not stand on two
				legs[i] = maxf(1.0, float(legs[i]))
			if gone(i):
				_snap_leg(i)
	else:
		flash = maxf(flash, 0.32 if k > 0.6 else 0.14)
		if brain.hurt_own(key, dmg * k):
			_break(key)
		if part.has(key) and not broken(key) and st != "dying":
			part[key] = float(part[key]) - dmg * k
			if broken(key):
				_break(key)
	_wound(dmg * k)
	return k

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

func _snap_leg(i: int):
	legs[i] = 0.0
	var b: Array = Body.bones(o, i)
	var f: Vector3 = feet[i].at
	var c := Vector2(f.x, f.y)
	var d := (c - p).normalized().rotated(rng.randf_range(-0.7, 0.7))
	limbs.append({"p": c, "a": d.angle(), "d": d, "u": 0.0, "i": i})
	feet[i].own = false
	spears = spears.filter(func(x): return int(x.i) != i)
	if not arc.is_empty() and int(arc.i) == i:
		arc = {}
	h.sound("sw_snap", 3.0)
	h.sound("sw_hurt", 0.0)
	h.quake(0.8, c, 700.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.11)
	flash = 1.0
	_kick("roll", 1.8 if i % 2 else -1.8)
	_kick("z", -70.0)
	for n in range(12):
		var at: Vector3 = (b[2] as Vector3).lerp(b[1], rng.randf() * 0.4)
		sc.acts.bit("", Vector2(at.x, at.y), at.z, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 180.0), rng.randf_range(30.0, 180.0), 1.5, rng.randf_range(0.8, 1.6), N + "chip_%d" % (n % 4) if n % 3 else "vx_act_ember")
	var n := gone_legs()
	if i < Body.STRIKE and range(Body.STRIKE).filter(gone).size() == 1:
		sc.g.giants.on_break(h.terms, "points")
	if n >= 3 and not fell_once:
		fell_once = true
		sc.g.giants.on_break(h.terms, "legs")
		if hp > 0.0:
			_crash("Three legs gone. It's coming down!")
	elif n < 3:
		sc.g.notify("That leg is gone. %s and it falls" % ("One more" if n == 2 else "Two more"), Color("#ffcf4a"))
		if st == "stuck" and not feet.any(func(y): return y.own):
			wane = minf(wane, 0.9)

func _break(key: String):
	h.sound("sw_snap", 1.0)
	h.sound("sw_hurt", 1.0)
	h.quake(0.8, sc.player.p)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	flash = 1.0
	for x in spots:
		if x[1] == key:
			var at: Vector3 = x[2]
			for i in range(Body.LEGS):
				sc.acts.bit("", Vector2(at.x, at.y), at.z, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 190.0), rng.randf_range(60.0, 220.0), 1.6, rng.randf_range(0.9, 1.7), N + "chip_%d" % (3 if i % 2 else 0))
	sc.g.notify(str({"face": "Its face is split: its head is soft now", "back": "The wood of its back is split"}[key]), Color("#ffcf4a"))
	if part.has(key):
		sc.g.giants.on_break(h.terms, key)

func swing(r: float, arc_: float, dmg: float) -> bool:
	if not held.is_empty():
		held.need = float(held.need) - dmg
		return true
	for x in spots:
		var c: Vector3 = x[2]
		var g := Vector2(c.x, c.y)
		var up: float = c.z - h.ground(g)
		if str(x[1]).length() == 2:                      # a leg is in reach all the way down
			up = 0.0
		var d := g - (sc.player.p as Vector2)
		if d.length() < r + float(x[3]) and up < 74.0 and absf(angle_difference(sc.aim.angle(), d.angle())) < arc_ + 0.4:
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
		if gd < r + float(x[3]) * 0.7 and c.z - h.ground(Vector2(c.x, c.y)) < 125.0:
			if not best.has(x[1]) or gd < float(best[x[1]][0]):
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

func low() -> bool:
	return float(q.z[0]) < 56.0 and form < 0.5

func blocks(x: Vector2) -> bool:
	return st in ["crash", "dead"] and x.distance_to(p) < 70.0

## Its legs are in your way, and all the rest of it once it is down.
func _push():
	var bars: Array = []
	for i in range(Body.LEGS):
		if not gone(i) and st != "dead" and float(feet[i].at.z) - h.ground(Vector2(feet[i].at.x, feet[i].at.y)) < 12.0:
			bars.append([Vector2(feet[i].at.x, feet[i].at.y), Vector2(feet[i].at.x, feet[i].at.y), 13.0])
	if low() and st != "sleep":
		var f := fwd()
		bars.append([p + f * 60.0, p - f * 80.0, 36.0])
		var c := Body.head_at(o, Vector3(24, 0, 4))
		bars.append([p + f * 60.0, Vector2(c.x, c.y), 32.0])
	for who in [sc.player] + sc.allies:
		if who.has("down") and bool(who.down) or is_same(who, sc.player) and not held.is_empty():
			continue
		for b in bars:
			var c: Vector2 = Geometry2D.get_closest_point_to_segment(who.p, b[0], b[1]) if b[0] != b[1] else b[0]
			var d: Vector2 = who.p - c
			if d.length() < float(b[2]):
				who.p = sc._move(who.p, ((d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * (float(b[2]) - d.length())).limit_length(9.0), 5.0)

# ----------------------------------------------------------------- drawing

## A great weight held up: a tremble that grows with the strain, over a slow heave.
func _shake(a: float) -> float:
	return tense * (0.5 * sin(t * 31.0 + a) + 0.3 * sin(t * 47.0 + a * 2.3) + 0.8 * sin(t * 7.3 + a))

func _settle():
	bare = move_toward(bare, 0.62 if st == "dead" else 0.45 if h.phase in ["run", "last"] else 0.2 if changed else 0.0, 0.004)
	var x := {}
	for k in q:
		x[k] = float(q[k][0])
	var tr := form * form * (3.0 - 2.0 * form)            # a tree stands on its head, its legs wound round it
	if tr > 0.0:
		var up := smoothstep(0.08, 0.92, form)
		var lift := 13.0 * sin(PI * up)                  # it heaves itself up and over
		for k in TREE:
			x[k] = lerpf(x[k], TREE[k], up if k in ["pitch", "lp", "hx", "hy", "hz"] else tr)
		x.z += lift
		x.lp = lerpf(x.lp, -0.75, peer * tr)
		x.hx = lerpf(x.hx, 30.0, peer * tr)
	var br := sin(t * (1.0 if st == "sleep" else 2.3 if not st in OPENS else 5.2)) if st != "dead" else 0.0
	var g: float = h.site_z(p) if low() else h.ground(p)
	var way := Body.axes(yaw, x.pitch + 0.012 * _shake(0.4), x.roll + 0.016 * _shake(2.0))
	var trunk := Body.axes(yaw, clampf(float(q.pitch[0]) * 0.5, -0.2, 0.2) * (1.0 - tr), float(q.roll[0]) * 0.7)
	var foot := Vector2.ZERO
	if tilt.length() > 0.0005:                           # the whole of it leans, from where it stands
		var over := Basis(Vector3(-tilt.y, tilt.x, 0).normalized(), tilt.length())
		way = over * way
		trunk = over * trunk
		foot = tilt * x.z * V
	o = {"at": Vector3(p.x + foot.x, p.y + foot.y, g + (x.z + 0.8 * br + 0.9 * _shake(1.0)) * V), "way": way, "ground": h.ground, "order": p.y + (0.0 if not low() else -30.0),
		"feet": feet.map(func(f): return (f.at as Vector3) - Vector3(0, 0, float(f.sunk) * V)), "lean": feet.map(func(f): return f.lean),
		"sunk": feet.map(func(f): return f.sunk), "turn": [0.0, 0.0, 0.4, 2.0, 1.1, 3.0, 5.2, 4.1], "tuck": smoothstep(0.05, 0.95, form), "tucks": range(Body.LEGS).map(_tuck), "trunk": trunk, "bare": bare, "swing": hang, "dip": clampf(-float(q.z[1]) * 0.0022, -0.3, 0.4), "sway": t,
		"lit": lit,
		"shut": shut or form > 0.62 and peer < 0.05, "roll": x.lr, "back_up": x.bu + 0.02 * br, "back_curl": x.bc + 0.008 * br, "back_side": x.bs, "breath": br,
		"flash": flash * 0.5, "heat": heat, "lost": {}, "hang": range(Body.LEGS).map(func(i): return hang + Vector2(sin(t * 1.3 + i), cos(t * 1.1 + i * 2.0)) * 0.05)}
	for i in range(Body.LEGS):
		if gone(i):
			o.lost["l%d" % i] = true
	for k in part:
		if broken(k):
			o.lost[k] = true
	o.head = Body.point(o, Vector3(x.hx, x.hy, x.hz + 0.6 * br))
	var a: float = yaw + x.ly
	o.look = Vector3(cos(a) * cos(x.lp), sin(a) * cos(x.lp), sin(x.lp))
	if form < 0.4:                                       # its chin stays out of the ground
		var tip := Body.head_at(o, Vector3(48, 0, -18))
		var under_z: float = h.ground(Vector2(tip.x, tip.y)) + 2.0
		if tip.z < under_z:
			o.head += Vector3(0, 0, under_z - tip.z)
	knees = Body.knee_step(o, knees, feet.map(func(f): return KNEE_V / 60.0 * (3.0 if f.own and form < 0.1 else 1.0)))
	o.knees = knees

## How far a leg is wound into the trunk: they leave it one after another,
## and come back the other way round.
func _tuck(i: int) -> float:
	var late := 0.30 * (1.0 - LEGS_OUT.find(i) / 7.0)
	return minf(smoothstep(0.05 + late, 0.65 + late, form), 1.0 - float(free_of[i]))

func marks() -> Array:
	var out: Array = []
	for x in spears:
		out.append({"p": x.p, "r": float(x.r), "k": clampf(float(x.t) / float(x.w), 0.0, 1.0), "leg": true})
	for x in hits:
		out.append({"p": x.p, "r": float(x.r), "k": 1.0 + float(x.t) / float(x.w), "foot": true})
	for r in rings:
		out.append({"p": r.p, "r": 60.0 + RING_V * float(r.t), "k": 1.0, "ring": true})
	for r in roots:
		if float(r.t) < 0.0 and float(r.t) > -float(r.w):
			var d := Vector2.from_angle(float(r.a))
			out.append({"p": root_at + d * 70.0, "to": root_at + d * ROOT_L, "r": ROOT_R - 3.0, "k": 1.0 + float(r.t) / float(r.w), "root": true})
	if not arc.is_empty():
		out.append({"p": p, "r": REACH + 14.0, "a0": arc.a0, "a1": arc.a1, "k": clampf(mt / (warn() * (0.6 if brain.told.has("two") else 1.0)), 0.0, 1.0), "in": UNDER})
	if not falling.is_empty():
		var c: Vector2 = falling.s.p
		out.append({"p": c, "to": c + (falling.d as Vector2) * TREE_L, "r": TREE_R - 4.0, "k": 1.0})
	if not line.is_empty() and not line.has("skip"):
		if line.has("tree"):
			if not brain.told.has("over"):
				out.append({"p": line.a, "to": (line.a as Vector2) + (line.d as Vector2) * TREE_L, "r": TREE_R - 4.0, "k": clampf(mt / (warn() * 1.15), 0.0, 1.0)})
		elif st == "lunge":
			var d: Vector2 = line.d
			var on := maxf(0.0, (p - (line.a as Vector2)).dot(d))
			out.append({"p": (line.a as Vector2) + d * minf(on + 90.0, float(line.l) + 100.0), "to": (line.a as Vector2) + d * (float(line.l) + 130.0), "r": 54.0, "k": clampf(mt / warn(), 0.0, 1.0) if float(line.v) <= 0.0 else 1.0})
	match st:
		"grab", "snap":
			if brain.told.has("near") and not brain.told.has("shut") and held.is_empty():
				out.append({"p": grab_at, "r": GRAB_R if st == "grab" else 54.0, "k": clampf(mt / (warn() * (1.12 if st == "grab" else 0.8)), 0.0, 1.0)})
		"drop":
			if brain.told.has("near") and not brain.told.has("thud"):
				out.append({"p": p, "r": FALL_R, "k": clampf(mt / (warn() * 1.05), 0.0, 1.0)})
		"cage":
			var w := warn() * 0.95 + 0.35
			if brain.told.has("near") and mt > w * 0.6 and not brain.told.has("thud"):
				out.append({"p": p, "r": FALL_R, "k": clampf((mt - w * 0.6) / (warn() * 0.92 + w * 0.4), 0.0, 1.0)})
	return out

func draw(v):
	var none := Color(0, 0, 0, 1)
	for x in logs:
		if sc.visible_at(x.p, 160.0):
			v.put(N + "log", x.p, float(x.a), 1.25, none, h.site_z(x.p) - 1.0, x.p.y - 40.0)
	if not falling.is_empty():
		var s: Dictionary = falling.s
		var d: Vector2 = falling.d
		var lean := Basis(Vector3(-d.y, d.x, 0), 1.46 * ease(float(falling.u), 2.4)) * Basis(Vector3(0, 0, 1), 0.0)
		v.put(N + "tree_%d_r" % int(s.v), s.p, 0.0, 1.0, none, h.site_z(s.p) - 1.0, s.p.y - 20.0)
		v.put_limb(N + "tree_%d" % int(s.v), Vector3(s.p.x, s.p.y, h.site_z(s.p) + 18.0), lean, Vector3(0, 0, 10), 1.0, 0.0, s.p.y + 30.0, h.site_z(s.p))
	for x in limbs:
		if sc.visible_at(x.p, 200.0):
			_draw_limb(v, x)
	for r in roots:
		if float(r.t) >= 0.0:
			var d := Vector2.from_angle(float(r.a))
			var up := smoothstep(0.0, 0.10, float(r.t)) * (1.0 - smoothstep(0.65, 1.1, float(r.t)))
			for i in range(8):
				var c: Vector2 = root_at + d * (90.0 + 52.0 * i) + d.orthogonal() * (6.0 if i % 2 else -6.0)
				if sc.visible_at(c, 40.0):
					var z := h.ground(c) as float
					var tilt := Vector3(d.x * 0.35 + 0.2 * sin(i * 2.3), d.y * 0.35 + 0.2 * cos(i * 3.1), 1.0)
					var k := 0.52 + 0.10 * sin(i * 4.7)
					v.put_limb(N + "spear_%d" % (i % 2), Vector3(c.x, c.y, z - 78.0 * (1.0 - up)), Body.Limbs.aim(tilt), Vector3(-30, 0, 13), k, 0.0, c.y, z)
	if h.phase == "gone" or o.is_empty() or not sc.visible_at(p - Vector2(0, high() * 0.5), 480.0):
		return
	o.gild = brain.glows(["legs", "face", "back"])
	Body.draw(v, o)

## A leg it has lost: it topples like the tree it looks like.
func _draw_limb(v, x: Dictionary):
	var d: Vector2 = x.d
	var u := ease(float(x.u), 2.3)
	var up := Vector3(d.x * sin(u * 1.5), d.y * sin(u * 1.5), cos(u * 1.5)).normalized()
	var i: int = x.i
	var g: float = h.site_z(x.p)
	var foot := Vector3(x.p.x, x.p.y, g + 9.0 * u - 14.0 * (1.0 - u))
	var ank := foot + up * Body.foot_len(i)
	var bend := up.rotated(Vector3(0, 0, 1), 0.28 * u)
	var kn := ank + bend * Body.SH * V * 0.80
	var none := Vector3(d.y, -d.x, 0)
	v.put_limb(N + "shank_%d" % ((i + i / 3) % 3), kn, Body.Limbs.aim(ank - kn, none), Vector3(-42, 0, 21), Body.BIG, 0.0, x.p.y + 1.0, g)
	v.put_limb(N + (("spear_%d" % (i % 2)) if i < Body.STRIKE else ("foot_%d" % (i / 2 % 2))), ank, Body.Limbs.aim(foot - ank, none), Vector3(-40, 0, 20), Body.BIG, 0.0, x.p.y + 1.1, g)
	v.put_limb(N + "knot_x", ank, Body.Limbs.aim(foot - ank, none), Vector3(0, 0, 20), Body.BIG, 0.0, x.p.y + 1.2, g)

## Its shadow lies under it, legs and all: that is where to look.
func shade():
	if h.phase == "gone" or o.is_empty():
		return
	var off := func(z: float) -> Vector2: return Vector2(z * 0.24, z * 0.14)
	var put := func(c: Vector3, r: float, k: float):
		var g: float = h.ground(Vector2(c.x, c.y))
		sc._shadow(Vector2(c.x, c.y) + off.call(maxf(0.0, c.z - g)), r, k)
	for b in Body.boughs(o, Body.back(o)):               # leaves let some light through
		put.call((b[0] as Vector3) + (b[1] as Basis).x * 84.0 * V, 74.0 * (1.0 - 0.5 * bare), 0.34)
	var one := 1.0 - 0.8 * smoothstep(0.2, 0.9, form)    # drawn together its legs throw one shadow, not eight
	for i in range(Body.LEGS):
		var b: Array = Body.bones(o, i)
		for s in [[0, 1, 3], [1, 2, 5], [2, 3, 3]]:
			if s[0] > 0 and gone(i):
				break
			for k in range(s[2]):
				put.call((b[s[0]] as Vector3).lerp(b[s[1]], (k + 0.5) / s[2]), 23.0, 0.50 * one)
	put.call(o.at, 74.0, 0.75 * lerpf(1.0, one, 0.5))
	for x in Body.back(o):
		put.call(x[0], 50.0, 0.42 * one)
	put.call(Body.head_at(o, Vector3(24, 0, 4)), 48.0, 0.7 * one)
	for x in spears:                                     # the point of a spear, over where it will come down
		sc._shadow(x.p, 16.0 + 22.0 * clampf(float(x.t) / float(x.w), 0.0, 1.0), 0.9)

## Is any of it between you and the camera?
func covers(x: Vector2) -> bool:
	var vt: float = sc.vox.view_tan
	var at: Vector2 = x - Vector2(0, h.ground(x) * vt + 14.0)
	var bits: Array = [[o.at, 62.0], [Body.head_at(o, Vector3(24, 0, 4)), 46.0]]
	for y in Body.back(o):
		bits.append([y[0], 38.0])
	for b in Body.boughs(o, Body.back(o)):
		for k in [0.55, 0.95]:
			bits.append([(b[0] as Vector3) + (b[1] as Basis).x * Body.BOUGH * k * V, 50.0])
	for y in bits:
		var c: Vector3 = y[0]
		if Vector2(c.x, c.y - c.z * vt).distance_to(at) < float(y[1]):
			return true
	return false

var hid := 0.0

func fx(ci: CanvasItem, vt: float):
	if h.fighting() and held.is_empty():                 # you are never lost under it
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
		h.after.wave(ci, c, l, a)

## Between its legs: how nearly you are out of them, and how long you have.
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
