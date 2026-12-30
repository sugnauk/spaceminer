extends RefCounted
## The Storm ray: it flies, and only comes down when you bring it down. It lives in the thunderheads over high iron
## rock, and hangs lightning under itself. You learn it like a boss
## (learned.gd): it attacks in orders, each of them ends in an opening, and
## between them you cut the three bright veins on each wing. A vein that is
## cut hangs no more lightning, so a side with none is a side to stand on;
## three on one wing and it falls out of the sky.
##
##   pass    flies over you with a line of lightning hanging from each vein:
##           stand between two of them, or roll across one
##   clap    claps its wings over the ground: a ring of thunder runs out, roll
##           through it. clap_late holds its wings up longer than you'd think
##   lash    whips round on the spot, its tail out along the ground
##   bolts   strikes where you are going, to a beat. Three beats to know
##   skim    swoops low along a line over you, and is spent after it.
##           Into a storm spire and it knocks itself down
##  past the middle the storm breaks:
##   orbs    ball lightning that drifts after you: shoot it, or lead it away
##   cage    a ring of lightning closes round you with one gap in it
##   cross   one pass, and at once another across it
##  at bay, over its roost:
##   spin    beams from its veins sweep the ground round it, and turn back once
##   nova    everything it has at once: a storm spire between you, or a roll
##
## Openings: feed (it hangs low over a charged spire, jaws open: shoot it, or
## shoot the spire until that bursts under it), spent, crash.
##
## Its cousins are files of their own on top of this one, for what they do
## differently: stone_ray.gd. Which of them a hunt has is terms.form
## (giants.gd FORMS).
##
## ray_body.gd draws it. How it holds itself is a set of springs (SPRING) that
## the moves only ask for a pose (POSES), so its weight carries over.

const Body := preload("res://src/planets/giants/ray_body.gd")
const Learned := preload("res://src/planets/giants/learned.gd")
const Energy := preload("res://src/art/energy.gd")
const V := 1.5
const HP := [5200.0, 8500.0, 10300.0]
const WARN := [1.18, 1.05, 0.93]
const OPEN := [1.0, 0.9, 0.78]
const BITE := [84.0, 172.0, 220.0]                   # its biggest blow, before armour: at the top it goes through a full shield
const VEIN := 0.07                                   # of its health, in each vein
const HALF := 0.6                                    # the storm breaks
const FLEE := 0.25
const PARTS := [["left", "Left wing"], ["right", "Right wing"], ["back", "Shoulders"], ["tail", "Sting"], ["horns", "Scoops"]]
const TARGETS := [["back"], ["left", "right"], ["horns"]]      # what glows in each stage (learned.gd): the pale patches on its shoulders, the veins, the fins at its mouth
const HEART := 0.07                                  # of its health, in its shoulders
const LANES := [205.0, 140.0, 75.0]                  # how far out under it each vein's line hangs
const LANE_R := 17.0
const HIGH := 275.0                                 # it is a flyer: its shadow lies well clear of it
const RING_V := 540.0
const RING_R := 480.0
const SKIM_R := 92.0
const BEAT := [[0.0, 0.5, 1.0, 1.5], [0.0, 0.26, 1.0, 1.26, 1.9], [0.0, 0.75, 1.2, 1.5, 1.7]]
const CAGE_R := [330.0, 104.0]
const CAGE_T := 2.7
const BEAM_L := 560.0
const OPENS := {"feed": 3.8, "spent": 2.4, "drained": 4.2, "crash": 5.0, "stuck": 4.0}      # stuck: stone_ray.gd
const SEQS := [
	[
		{"k": "sweep", "moves": ["pass", "clap"], "end": "feed"},
		{"k": "rain", "moves": ["bolts", "lash"], "end": "feed"},
		{"k": "stoop", "moves": ["clap", "skim"], "end": "spent"},
		{"k": "two", "moves": ["pass", "pass"], "end": "feed"},
		{"k": "feint", "moves": ["clap_late", "lash"], "end": "spent"},
	],
	[
		{"k": "cross", "moves": ["cross", "cross", "clap"], "end": "feed"},
		{"k": "balls", "moves": ["orbs", "pass", "clap_late"], "end": "spent"},
		{"k": "cage", "moves": ["cage", "bolts"], "end": "feed"},
		{"k": "stoops", "moves": ["skim", "clap", "skim"], "end": "spent"},
		{"k": "whirl", "moves": ["lash", "clap_late", "clap"], "end": "feed"},
	],
	[
		{"k": "star", "moves": ["spin", "nova"], "end": "drained"},
		{"k": "thunder", "moves": ["clap", "clap_late", "lash"], "end": "spent"},
		{"k": "pen", "moves": ["cage", "nova"], "end": "drained"},
		{"k": "dive", "moves": ["orbs", "skim"], "end": "spent"},
	]]

## How it holds itself. lift, curl, sweep, twist, amp: its wings (ray_body.gd
## wing()); lean: one wing up, one down; tturn..twave: its tail.
const REST := {"lift": 0.08, "curl": 0.26, "sweep": -4.0, "twist": 0.0, "amp": 0.36, "lean": 0.0, "pitch": 0.0, "roll": 0.0, "alt": HIGH, "open": 0.25, "grip": 0.3,
	"tturn": 0.0, "tlate": 0.0, "tlift": 0.10, "twave": 0.42, "charge": 0.0, "head": 0.0}
const POSES := {
	"glide": {},
	"hover": {"lift": 0.14, "curl": 0.34, "amp": 0.46, "pitch": 0.16, "tlift": -0.25, "alt": 245.0},
	"dash": {"lift": 0.10, "curl": 0.12, "sweep": -34.0, "amp": 0.10, "pitch": -0.06, "tlift": 0.03, "twave": 0.2, "open": 0.05},
	"up": {"lift": 0.80, "curl": 0.55, "sweep": 8.0, "amp": 0.0, "pitch": 0.26, "alt": 270.0, "open": 0.7, "tlift": -0.45, "grip": 0.0},
	"clap": {"lift": -0.42, "curl": -0.52, "sweep": -16.0, "amp": 0.0, "pitch": -0.10, "alt": 185.0, "open": 1.0, "tlift": 0.4},
	"coil": {"lift": 0.22, "curl": 0.3, "amp": 0.2, "alt": 165.0, "tturn": 1.5, "tlate": 0.9, "tlift": -0.5, "twave": 0.1, "pitch": 0.10},
	"lash": {"lift": 0.10, "curl": 0.5, "amp": 0.0, "alt": 86.0, "tturn": -0.9, "tlate": -0.4, "tlift": -0.95, "twave": 0.05, "pitch": 0.05},
	"rear": {"lift": 0.5, "curl": 0.4, "amp": 0.34, "pitch": 0.42, "alt": 265.0, "open": 1.0, "tlift": -0.7, "grip": 0.0},
	"back": {"lift": 0.55, "curl": 0.4, "sweep": -30.0, "amp": 0.0, "pitch": 0.35, "alt": 310.0, "tlift": 0.1, "open": 0.5},
	"skim": {"lift": 0.24, "curl": 0.16, "sweep": -44.0, "amp": 0.0, "pitch": -0.03, "alt": 88.0, "tlift": 0.06, "twave": 0.15, "open": 1.0, "grip": 0.0},
	"feed": {"lift": 0.34, "curl": 0.62, "sweep": -6.0, "amp": 0.30, "pitch": -0.42, "alt": 200.0, "open": 1.0, "grip": 0.95, "tlift": 0.55, "twave": 0.6},
	"spent": {"lift": -0.02, "curl": 0.05, "sweep": -10.0, "amp": 0.44, "pitch": 0.10, "alt": 150.0, "open": 0.7, "tlift": -0.2, "twave": 0.25},
	"crash": {"lift": -0.30, "curl": -0.15, "sweep": -20.0, "amp": 0.03, "pitch": -0.05, "alt": 23.0, "open": 0.55, "grip": 0.1, "tlift": -0.4, "twave": 0.2},
	"spin": {"lift": 0.30, "curl": 0.1, "amp": 0.06, "pitch": 0.06, "alt": 215.0, "open": 1.0, "tlift": 0.3, "tturn": 0.9},
	"gather": {"lift": 0.62, "curl": 0.9, "sweep": 14.0, "amp": 0.02, "pitch": 0.2, "alt": 285.0, "open": 0.0, "grip": 1.0, "tturn": 0.5, "tlate": 1.3, "tlift": -0.3},
	"burst": {"lift": -0.22, "curl": -0.35, "sweep": -8.0, "amp": 0.0, "pitch": 0.10, "alt": 215.0, "open": 1.0, "tlift": 0.3, "grip": 0.0},
}
## [how quick, how firm] (under 1 it swings past and back)
const SPRING := {"lift": [6.0, 0.50], "curl": [5.0, 0.42], "sweep": [5.0, 0.6], "lean": [4.0, 0.5], "amp": [3.4, 1.0], "pitch": [4.6, 0.55], "roll": [4.2, 0.55], "alt": [3.4, 0.62],
	"open": [9.0, 0.8], "grip": [6.0, 0.5], "tturn": [4.2, 0.45], "tlate": [3.4, 0.40], "tlift": [3.8, 0.5], "twave": [3.0, 1.0], "charge": [7.0, 1.0], "twist": [6.0, 0.6], "head": [5.0, 0.7]}
const BLUE := Color(0.42, 0.86, 1.0)
const HOT := Color(0.80, 0.95, 1.0)

var form := "storm"                                  # ray_body.gd FORMS
var orders: Array = SEQS
var parts: Array = PARTS
var bits := "vx_gb_ray_shard_%d"                     # what flies off it
var h                                                # giant_hunt.gd
var sc
var rng: RandomNumberGenerator
var brain: Learned
var hp := 1.0
var top := 1.0
var veins: Array = []                                # health left in each: [left 3, right 3]
var part := {}                                       # tail, horns: health left
var st := "none"
var mt := 0.0
var t := 0.0
var p := Vector2.ZERO
var vel := Vector2.ZERO
var yaw := PI * 0.5
var yaw_v := 0.0
var beat := 0.0
var beat_was := 0.0
var q := {}                                          # its springs: key: [now, speed]
var want := {}
var brisk := 1.0
var shown := false                                   # it's here, not only its shadow
var changed := false
var flash := 0.0
var shut := 0.0
var glow := 1.0
var tense := 0.0                                     # how hard it strains against its own wings: it never hangs still
var tight := 0.0
var flick := 0.0                                     # lightning lights the sky
var storm := 0.35                                    # how hard it rains (surface.gd)
var fell_l := false                                  # that wing has thrown it down once
var fell_r := false
var bait := {}
var bitten := false
var line := {}                                       # a pass or a skim: {a, b, d, l, s, lanes}
var rings: Array = []                                # thunder: {p, t, id}
var hits: Array = []                                 # bolts to come: {p, t, id, s, v}
var orbs: Array = []                                 # {p, v, t, z}
var cage := {}                                       # {p, t, gap, id}
var beams: Array = []                                # angles, while it spins
var zaps: Array = []                                 # lightning seen: {a, b, t, life, w, sd}
var scars: Array = []                                # scorch marks: {p, a, v, t}
var spire := {}                                      # the slab it feeds at
var strain := 0.0                                    # what that spire has taken
var spots: Array = []                                # this frame's targets: [place on the gun plane, piece, place, radius]
var o := {}                                          # the pose, for ray_body.gd
var taken := false
var told := {}
var wane := 0.0                                      # s of an opening left
var cruise := 0.0
var lane := 0.0                                      # the line its shadow follows
var turn_s := 1.0
var away := Vector2.ZERO

func _init(hunt):
	h = hunt
	sc = h.sc
	rng = h.rng
	brain = Learned.new(h)
	brain.aims = TARGETS
	top = h.by_tier(HP) * float(h.terms.get("weak", 1.0))
	brain.own = {"back": top * HEART}
	hp = top
	for k in REST:
		q[k] = [REST[k], 0.0]
	want = REST.duplicate()
	veins = [[1.0, 1.0, 1.0], [1.0, 1.0, 1.0]]
	for s in range(2):
		for v in range(3):
			veins[s][v] = top * VEIN
	part = {"tail": top * 0.07, "horns": top * 0.06}
	for k in h.terms.get("broken", []):
		if part.has(k):
			part[k] = 0.0
		elif str(k).length() == 2:                   # l0..r2: one vein
			veins[0 if str(k)[0] == "l" else 1][int(str(k)[1])] = 0.0
	fell_l = _dead(0)
	fell_r = _dead(1)
	if h.read("wreck") and not (h.terms.get("broken", []) as Array).any(func(k): return str(k).length() == 2):
		veins[1][0] *= 0.5                           # the drone it flew into left its wing in it
	p = h.lair
	if slain():
		_lie_dead()

func slain() -> bool:
	return bool(h.terms.get("done", false))

func frac() -> float:
	return hp / top

func _dead(s: int) -> bool:
	return veins[s].all(func(x): return float(x) <= 0.0)

func broken(k: String) -> bool:
	return _dead(0) if k == "left" else _dead(1) if k == "right" else brain.gone(k) if brain.own.has(k) else float(part.get(k, 1.0)) <= 0.0

func broken_parts() -> Array:
	var out: Array = parts.map(func(x): return x[0]).filter(func(k): return broken(k))
	for s in range(2):
		for v in range(3):
			if float(veins[s][v]) <= 0.0:
				out.append(("l%d" if s == 0 else "r%d") % v)
	return out

func pieces() -> Array:
	return parts.map(func(x):
		var k := 0.0
		match str(x[0]):
			"left", "right":
				k = (veins[0 if x[0] == "left" else 1] as Array).reduce(func(s, y): return s + maxf(0.0, float(y)), 0.0) / (3.0 * top * VEIN)
			"back":
				k = maxf(0.0, float(brain.own.back)) / (top * HEART)
			_:
				k = maxf(0.0, float(part[x[0]])) / (top * (0.07 if x[0] == "tail" else 0.06))
		return {"key": x[0], "name": x[1], "k": k, "gone": broken(x[0])})

func warn() -> float:
	return h.by_tier(WARN) + (0.22 if h.read("scar") else 0.0)

func bite() -> float:
	return h.by_tier(BITE)

## How much of it can be hurt now, 0..1.
func open() -> float:
	return 1.0 if st in OPENS else 0.3 if shown and h.fighting() else 0.0

func ate() -> bool:
	return bitten

func fwd() -> Vector2:
	return Vector2.from_angle(yaw)

func alt() -> float:
	return float(q.alt[0])

func marker() -> Vector2:
	return loot_at().get("p", sc.ramp_p) if st == "dead" else p

func look_at() -> Vector2:
	if h.phase == "wake" and t < 5.5:
		return h.bait_at
	return p - Vector2(0, alt() * sc.vox.view_tan * 1.05)

func rising() -> float:
	return smoothstep(6.0, 9.0, t) if h.phase == "wake" else 0.0

func holds() -> bool:
	return false

func text() -> String:
	match st:
		"dying":
			return "%s is coming down" % h.terms.name
		"feed":
			return "It's feeding: shoot its veins, or burst the spire under it"
		"crash":
			return "It's down: everything you have!"
		"spent", "drained":
			return "It's spent: shoot its veins now!"
		"clap", "clap_late":
			return "Thunder is coming: slide through the ring"
		"pass", "cross":
			return "Stand between the lines of lightning, or slide across one"
		"lash":
			return "Its tail is coming round: slide as it reaches you"
		"skim":
			return "It's diving. Get off its line, or put a storm spire on it"
		"orbs":
			return "Shoot the ball lightning before it reaches you"
		"cage":
			return "Find the gap and get out of the ring"
		"spin":
			return "Walk round with its beams. They turn back once"
		"nova":
			return "Get behind a storm spire, or slide as it bursts"
	if h.phase == "run":
		return "It's making for its roost. Follow its shadow, and reload"
	return "Cut the three bright veins on each wing" if h.phase != "last" else "It's at bay. Learn the beat, and shoot when it's spent"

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

func _ease(dt: float):
	want.roll = float(want.roll) - clampf(yaw_v * 0.46, -0.75, 0.75)
	want.tturn = float(want.tturn) - clampf(yaw_v * 0.55, -1.0, 1.0)
	var n := ceili(dt / 0.02)
	var d := dt / maxi(1, n)
	for k in q:
		var w: float = float(SPRING[k][0]) * brisk
		var z: float = SPRING[k][1]
		for i in range(n):
			q[k][1] = float(q[k][1]) + (w * w * (float(want[k]) - float(q[k][0])) - 2.0 * z * w * float(q[k][1])) * d
			q[k][0] = float(q[k][0]) + float(q[k][1]) * d
	q.open[0] = clampf(float(q.open[0]), 0.0, 1.1)
	q.charge[0] = clampf(float(q.charge[0]), 0.0, 1.0)
	q.alt[0] = maxf(20.0, float(q.alt[0]))
	beat_was = beat
	beat += dt * (5.4 if float(want.amp) > 0.3 else 3.4)
	if st not in ["crash", "dead", "dying"] and fposmod(beat, TAU) < fposmod(beat_was, TAU) and float(q.amp[0]) > 0.12 and shown:
		_downwash()

## Every beat of its wings comes down on the rock.
func _downwash():
	var k := clampf((330.0 - alt()) / 220.0, 0.0, 1.0) * clampf(float(q.amp[0]) / 0.3, 0.3, 1.2)
	if k < 0.08:
		return
	h.sound("ray_wing", -13.0 + 7.0 * k)
	_kick("alt", 16.0 * k)
	if h.bed == null:
		return
	for s in [-1.0, 1.0]:
		var c: Vector2 = p + fwd().orthogonal() * s * 120.0
		h.flatten(c, c, 75.0, 0.42 * minf(1.0, k))         # wind bends, it breaks nothing
		for i in range(int(7 * k) + 2):
			var a := Vector2.from_angle(rng.randf() * TAU)
			h.bed.puff(a.y > 0.0, c + a * 40.0, 5.0, 44.0, a * rng.randf_range(70.0, 150.0) * k, 6.0, 1.1)
			h.bed.grain(a.y > 0.0, c + a * 30.0, 2.0, a * rng.randf_range(60.0, 190.0) * k, rng.randf_range(20.0, 70.0))

## Flying: it can't turn on the spot, it banks round.
func _steer(dt: float, to: Vector2, pace: float, rate := 2.4):
	_turn(dt, (to - p).angle(), rate)
	vel = vel.lerp(fwd() * pace, minf(1.0, dt * 3.6))
	p += vel * dt

func _turn(dt: float, a: float, rate := 2.4):
	var d := angle_difference(yaw, a)
	yaw_v = lerpf(yaw_v, clampf(d * 3.2, -rate, rate), minf(1.0, dt * 6.0))
	yaw = wrapf(yaw + yaw_v * dt, -PI, PI)

## Hanging in the air about a place, facing where it likes.
func _hang(dt: float, at: Vector2, a: float, pace := 240.0, rate := 2.6):
	_turn(dt, a, rate)
	var d := at - p
	vel = vel.lerp(d.normalized() * minf(d.length() * 2.4, pace), minf(1.0, dt * 3.0))
	p += vel * dt

## Round and round over you, banked into it. It keeps to the far side, so what
## you see of it is always above you on the screen and its shadow by your feet.
func _circle(dt: float, pace := 360.0):
	var c: Vector2 = sc.player.p + Vector2(0, -150.0)
	var k := Vector2(300.0, 130.0)
	var a := ((p - c) / k).angle() + 0.75 * turn_s
	_steer(dt, h.inside(c + Vector2.from_angle(a) * k, 30.0), pace, 3.2)

## Flies there and slows: true when it has come near enough.
func _reach(dt: float, at: Vector2, near := 50.0, pace := 430.0) -> bool:
	var d := p.distance_to(at)
	if d < near:
		return true
	if d > 210.0:
		_steer(dt, at, pace, 3.4)
	else:
		_hang(dt, at, (sc.player.p - p).angle(), 330.0)
	return false

func _face() -> float:
	return (sc.player.p - p).angle()

func _lead(s := 0.4) -> Vector2:
	var pl: Dictionary = sc.player
	var mv: Vector2 = pl.get("vel", Vector2.ZERO) if pl.get("vel") is Vector2 else Vector2.ZERO
	return h.inside(pl.p + (mv if mv != Vector2.ZERO else away) * s, 16.0)

## Somewhere round you to hang, on the far side of you from the camera, so it
## never hides you.
func _perch(r: float) -> Vector2:
	var a := (p - (sc.player.p as Vector2)).angle()
	a = clampf(angle_difference(-PI * 0.5, a), -1.15, 1.15) - PI * 0.5
	var c: Vector2 = sc.player.p + Vector2.from_angle(a) * r
	return h.inside(c, 40.0)

# ------------------------------------------------------------------ stepping

var _was := Vector2.INF

func step(dt: float, off: bool):
	t += dt
	mt += dt
	flash = maxf(0.0, flash - dt * 5.0)
	flick = maxf(0.0, flick - dt * 3.4)
	if _was != Vector2.INF and dt > 0.0:                # how you are moving, whoever moves you
		away = away.lerp((((sc.player.p as Vector2) - _was) / dt).limit_length(170.0), minf(1.0, dt * 8.0))
	_was = sc.player.p
	for z in zaps:
		z.t = float(z.t) + dt
	zaps = zaps.filter(func(z): return float(z.t) < float(z.life))
	for s in scars:
		s.t = float(s.t) + dt
	storm = move_toward(storm, 0.0 if st == "dead" and mt > 3.0 else 0.6 if changed or h.phase in ["run", "last"] else 0.42 if h.phase in ["wake", "fight"] else 0.3, dt * 0.25)
	if st == "dead":
		_settle()
		_push()
		return
	if h.phase in ["signs", "bait"]:
		_lurk(dt)
		return
	if off and st != "dying":
		pose("glide")
		_steer(dt, p + fwd().rotated(0.6) * 200.0, 200.0, 0.8)
		_ease(dt)
		_settle()
		return
	brisk = 1.0
	tight = 0.0
	if has_method("_st_" + st):
		call("_st_" + st, dt)
	elif has_method("_op_" + st):
		wane -= dt
		call("_op_" + st, dt)
	tense = lerpf(tense, tight, minf(1.0, dt * (5.0 if tight > tense else 12.0)))
	_effects(dt)
	_ease(dt)
	_settle()
	_aim_points()
	_push()
	_allies()

# ---------------------------------------------------------- before it comes

## Only its shadow, crossing the ground now and then.
func _lurk(dt: float):
	shown = false
	cruise -= dt
	if st != "cross_over":
		if cruise < 0.0:
			st = "cross_over"
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var c: Vector2 = h.field.get_center()
			p = Vector2(c.x - side * (h.field.size.x * 0.5 + 420.0), sc.player.p.y + rng.randf_range(-160.0, 60.0))
			lane = p.y
			yaw = 0.0 if side > 0.0 else PI
			vel = fwd() * 380.0
			if rng.randf() < 0.6:
				h.sound("ray_call", -14.0)
		return
	pose("glide", {"alt": 420.0})
	q.alt[0] = 420.0
	_steer(dt, Vector2(p.x + signf(vel.x) * 300.0, lane + 40.0 * sin(t)), 380.0)
	_ease(dt)
	_settle()
	if absf(p.x - h.field.get_center().x) > h.field.size.x * 0.5 + 430.0:
		st = "none"
		cruise = rng.randf_range(7.0, 15.0)

func wake(b: Dictionary):
	bait = b
	shown = false
	t = 0.0
	_to("wake")
	var side := 1.0 if h.bait_at.x > h.field.get_center().x else -1.0
	p = h.bait_at + Vector2(side * 1500.0, 60.0)
	yaw = PI if side > 0.0 else 0.0
	turn_s = side
	vel = fwd() * 200.0
	h.sound("ray_call", -4.0)

## The rod calls the storm. Its shadow comes over you, then the lightning
## walks in behind it, and then the ray itself drops out of the cloud.
func _st_wake(dt: float):
	if h.phase != "wake":
		_next()
		return
	var c: Vector2 = h.bait_at
	if t < 6.4:                                        # its shadow, once across
		pose("glide", {"alt": 400.0})
		q.alt[0] = 400.0
		_steer(dt, c + Vector2(-turn_s * 1500.0, -60.0), 520.0 if t > 1.2 else 260.0, 0.8)
		if t > 2.2 and _tick(dt, 0.9):
			_sky(h.inside(c + Vector2(rng.randf_range(-500, 500), rng.randf_range(-260, 160)), 40.0))
		return
	if brain.once("turn"):
		p = c + Vector2(turn_s * 260.0, -760.0)
		yaw = PI * 0.5
		vel = Vector2(0, 200)
		q.alt[0] = 430.0
		h.sound("ray_call", 2.0)
	if t < 9.4:                                        # down out of the cloud, over the rod
		shown = true
		pose("back" if t < 7.6 else "rear", {"alt": lerpf(430.0, 265.0, smoothstep(6.4, 8.6, t))})
		_hang(dt, c + Vector2(0, -110.0), PI * 0.5, 420.0)
		if t > 8.2 and _tick(dt, 0.35):
			_sky(c + Vector2(rng.randf_range(-260, 260), rng.randf_range(-120, 120)))
		return
	if brain.once("strike"):
		bitten = true
		h.title()
		_kick("lift", -9.0)
		_kick("curl", -8.0)
		h.sound("ray_scream", 3.0)
		h.sound("ray_strike", 2.0)
		h.quake(1.2, sc.player.p, 1200.0)
		flick = 1.0
		_scar(c)
		for s in range(2):
			for v in range(3):
				_zap(Body.vein(o, s, v, 0.5), Vector3(c.x, c.y, h.ground(c)), 0.35, 0.9)
		h.stones_fly(c, 10)
		h.burst(c, 14, 1.3)
	pose("rear" if t < 10.6 else "hover", {"charge": 0.8 if t < 10.4 else 0.0, "twave": 0.8})
	_hang(dt, c + Vector2(0, -120.0), _face(), 180.0)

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

func _st_none(dt: float):
	_next(dt)

func _next(_dt := 0.0):
	line = {}
	beams = []
	want.charge = 0.0
	if h.phase == "fight" and not changed and frac() <= HALF:
		_to("break")
		return
	if h.phase == "fight" and changed and frac() <= FLEE:
		_run()
		return
	var m: String = brain.next(orders[phase_n()], p.distance_to(sc.player.p), rng)
	if m.begins_with("end:"):
		_open_up(m.substr(4))
		return
	if m in ["pass", "cross"] and _lanes().is_empty():
		m = "skim"                                     # no lightning left to hang
	_to(m)

func _st_fight(dt: float):
	_next(dt)

## Between two moves.
func _then():
	_next()

func _lanes() -> Array:
	var out: Array = []
	for s in range(2):
		for v in range(3):
			if float(veins[s][v]) > 0.0:
				out.append([float(LANES[v]) * (-1.0 if s == 0 else 1.0), s, v])
	return out

func _st_pass(dt: float):
	_run_pass(dt, warn(), true)

## The second one comes across the first, and sooner.
func _st_cross(dt: float):
	_run_pass(dt, warn() * 0.86, false)

func _run_pass(dt: float, w: float, room: bool):
	if line.is_empty():
		# out to where it can come at you from
		pose("glide")
		var at: Vector2 = line_from(room)
		if (_reach(dt, at, 90.0, 520.0) or mt > 2.0) and mt > 0.15:
			mt = 0.0
			var lanes := _lanes()
			var aim := _lead(0.35)
			var d := (aim - p).normalized()
			var hit: Array = lanes[rng.randi() % lanes.size()]    # one of its lines goes over where you are
			var c := aim - d.orthogonal() * float(hit[0])
			d = (c - p).normalized()
			line = {"a": p, "d": d, "l": p.distance_to(c) + 520.0, "s": 0.0, "lanes": lanes, "v": 0.0}
			line.b = p + d * float(line.l)
			h.sound("ray_charge", 0.0)
		return
	var d: Vector2 = line.d
	if mt < w:
		pose("back", {"charge": smoothstep(0.0, w, mt), "alt": 275.0, "pitch": 0.2})
		_turn(dt, d.angle(), 5.0)
		vel = vel.lerp(-d * 40.0, minf(1.0, dt * 4.0))
		p += vel * dt
		line.a = p
		return
	pose("dash", {"charge": 0.75, "alt": 225.0})
	brisk = 1.8
	if brain.once("go"):
		h.sound("ray_pass", 2.0)
		_kick("lift", -5.0)
	_turn(dt, d.angle(), 5.0)
	line.v = move_toward(float(line.v), 690.0, dt * 2600.0)
	vel = d * float(line.v)
	p += vel * dt
	line.s = (p - (line.a as Vector2)).dot(d)
	var g: float = h.ground(p)
	for l in line.lanes:
		var c: Vector2 = p + d.orthogonal() * float(l[0]) - d * 24.0
		if float(veins[int(l[1])][int(l[2])]) <= 0.0:
			continue
		var was: Vector2 = c - vel * dt
		brain.land("line", func(x): return Geometry2D.get_closest_point_to_segment(x, was, c).distance_to(x) < LANE_R + 5.0, bite() * 0.72, c, 34.0)
		_drag(c, d, g, dt)
		_charge_near(c, 46.0)
	h.quake(0.3, p, 420.0)
	if float(line.s) >= float(line.l):
		_then()

func line_from(room: bool) -> Vector2:
	if room or not brain.told.has("from"):
		if brain.once("from"):
			var a := (p - (sc.player.p as Vector2)).angle()
			if not room:
				a += PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0)
			line_at = a
	return sc.player.p + Vector2.from_angle(line_at) * (430.0 if room else 380.0) * Vector2(1, 0.8)
var line_at := 0.0

## What a line of lightning does to the ground it is dragged over.
var _dragged := 0.0
func _drag(c: Vector2, d: Vector2, _g: float, dt: float):
	if h.bed != null:
		h.bed.live(h.SandBed.WAVE, c, Vector2(34.0, 26.0), 7.0, 2.0, d.angle())
		for i in range(2):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0)
			h.bed.grain(v.y > 0.0, c, 3.0, v - d * 60.0, rng.randf_range(60.0, 230.0))
	_dragged += dt
	if _dragged > 0.028:
		_dragged = 0.0
		if rng.randf() < 0.4:
			_scar(c)
		if h.bed != null:
			h.bed.leave(h.SandBed.TROUGH, c, Vector2(26.0, 12.0), 3.0, 9.0, 7.0, d.angle())
			h.bed.puff(c.y > p.y + 60.0, c, 6.0, 40.0, -d * 30.0, 26.0, 1.0)

func _st_clap(dt: float):
	_clap(dt, warn() * 0.92, false)

## The same wings up, held: it twitches where the quick one would have come.
func _st_clap_late(dt: float):
	_clap(dt, warn() * 1.62, true)

func _clap(dt: float, w: float, late: bool):
	if not brain.told.has("near"):
		pose("hover")
		if _reach(dt, _perch(175.0), 60.0) or mt > 1.6:
			brain.once("near")
			mt = 0.0
			h.sound("ray_breath", 0.0)
		return
	_hang(dt, _perch(165.0), _face(), 70.0 if mt < w * 0.7 else 0.0)
	if mt < w:
		var u := mt / w                                  # hauling them up, higher and higher, shaking with it
		pose("up", {"charge": 0.85 if mt > w - 0.24 else 0.1 + 0.3 * u, "lift": lerpf(-0.25, 0.95, smoothstep(0.12, 0.95, u)), "curl": lerpf(0.05, 0.42, u),
			"pitch": lerpf(-0.08, 0.36, u), "alt": lerpf(195.0, 300.0, u), "tlift": 0.2 - 0.9 * u, "lean": 0.10 * sin(mt * 9.0) * u})
		brisk = 1.5
		tight = 0.25 + 0.75 * u
		if late and mt > warn() * 0.84 and brain.once("twitch"):
			_kick("lift", -5.5)
			_kick("alt", -60.0)
		if mt > w - 0.24 and brain.once("tell"):
			h.sound("ray_tell", 1.0)
			flash = maxf(flash, 0.6)
		return
	pose("clap", {"charge": 0.4 if mt < w + 0.2 else 0.0})
	brisk = 2.6
	if mt > w + 0.10 and brain.once("clap"):
		_thunder(p)
	if mt > w + (0.95 if not late else 0.8):
		_then()

func _thunder(at: Vector2):
	rings.append({"p": at, "t": 0.0, "id": "ring%d" % rng.randi()})
	h.sound("ray_clap", 4.0)
	h.quake(1.1, at, 900.0)
	flick = maxf(flick, 0.7)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.05)
	if h.bed != null:
		h.bed.leave(h.SandBed.HOLE, at, Vector2(90, 74), 6.0, 13.0, 6.0)
		h.bed.crown(at, 70.0, 1.4)
	for i in range(3):
		_zap(Body.vein(o, i % 2, i % 3, 0.7), Vector3(at.x + rng.randf_range(-90, 90), at.y + rng.randf_range(-60, 60), h.ground(at)), 0.25, 0.8)

func _st_lash(dt: float):
	var w := warn() * 0.95
	if not brain.told.has("near"):
		pose("hover")
		if _reach(dt, _perch(200.0), 70.0) or mt > 1.6:
			brain.once("near")
			mt = 0.0
			turn_s = 1.0 if rng.randf() < 0.5 else -1.0
			away_a = _face()
			h.sound("ray_breath", -2.0)
		return
	var dead := broken("tail")
	if mt < w:                                         # round with its tail to you, coiled
		var u := mt / w
		pose("coil", {"tturn": (1.0 + 0.8 * u) * turn_s, "tlate": (0.5 + 0.8 * u) * turn_s, "lean": 0.30 * u * turn_s, "alt": 200.0 - 60.0 * u, "twave": 0.1 + 0.3 * u})
		tight = 0.2 + 0.6 * u
		_turn(dt, away_a + PI + turn_s * 0.9, 4.4)
		vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 4.0))
		p += vel * dt
		away_a = lerp_angle(away_a, _face(), minf(1.0, dt * 3.0))
		if mt > w - 0.22 and brain.once("tell"):
			h.sound("ray_tell", 1.0)
			flash = maxf(flash, 0.5)
		return
	brisk = 2.4
	pose("lash", {"tturn": -0.7 * turn_s, "tlate": -0.5 * turn_s})
	if brain.once("go"):
		h.sound("ray_lash", 3.0)
	var u := clampf((mt - w) / 0.62, 0.0, 1.0)
	yaw_v = -turn_s * 5.6 * sin(PI * minf(1.0, u * 1.02)) * (0.75 if dead else 1.0)
	yaw = wrapf(yaw + yaw_v * dt, -PI, PI)
	if u < 1.0 and mt > w + 0.06:
		var g: float = h.ground(p)
		for x in _tail():
			var c: Vector3 = x[0]
			if c.z - g < 80.0 and float(x[4]) > 0.2:
				brain.land("lash", func(y): return y.distance_to(Vector2(c.x, c.y)) < 30.0, bite() * 0.85, p, 60.0)
				if h.bed != null and c.z - g < 44.0 and rng.randf() < 0.5:
					var v := Vector2.from_angle(rng.randf() * TAU) * 70.0
					h.bed.grain(v.y > 0.0, Vector2(c.x, c.y), 4.0, v, rng.randf_range(60.0, 200.0))
					h.bed.leave(h.SandBed.TROUGH, Vector2(c.x, c.y), Vector2(20, 14), 3.0, 6.0, 5.0, (Vector2(c.x, c.y) - p).angle())
	if mt > w + 1.0:
		_then()
var away_a := 0.0

func _tail() -> Array:
	return o.get("line", [])

func _st_bolts(dt: float):
	pose("glide", {"charge": 0.45})
	_circle(dt)
	if mt < 0.5:
		return
	if brain.once("beat"):
		beat_n = rng.randi() % (2 if not changed else 3)
		h.sound("ray_charge", -2.0)
	var row: Array = BEAT[beat_n]
	for i in range(row.size()):
		if mt - 0.5 >= float(row[i]) and brain.once("b%d" % i):
			_bolt_at(_lead(warn() * 0.62) if i % 2 == 0 else h.inside(sc.player.p, 10.0), warn() * 0.92)
			if changed and i % 2 == 1:
				_bolt_at(h.inside(_lead(0.6) + Vector2.from_angle(rng.randf() * TAU) * 110.0, 10.0), warn() * 0.92)
	if mt > 0.5 + float(row[-1]) + warn() + 0.1:
		_then()
var beat_n := 0

func _bolt_at(at: Vector2, w: float, r := 44.0):
	var l := _lanes()
	var from: Array = l[rng.randi() % l.size()] if not l.is_empty() else []
	hits.append({"p": at, "t": -w, "w": w, "r": r, "id": "bolt%d" % rng.randi(), "s": int(from[1]) if not from.is_empty() else -1, "v": int(from[2]) if not from.is_empty() else 0})

func _st_skim(dt: float):
	var w := warn() * 1.05
	if line.is_empty():
		pose("glide")
		if (_reach(dt, line_from(true), 90.0, 520.0) or mt > 2.0) and mt > 0.15:
			mt = 0.0
			var d := (_lead(0.5) - p).normalized()
			line = {"a": p, "d": d, "l": p.distance_to(sc.player.p) + 430.0, "s": 0.0, "v": 0.0, "to": 0.7}
			h.sound("ray_scream", -3.0)
		return
	if mt < w:                                          # up and back, and you see which way
		pose("back")
		if mt < w * 0.72:
			line.d = Vector2.from_angle(lerp_angle((line.d as Vector2).angle(), (_lead(0.45) - p).angle(), minf(1.0, dt * 5.0)))
		var d: Vector2 = line.d
		_turn(dt, d.angle(), 5.0)
		vel = vel.lerp(-d * 90.0, minf(1.0, dt * 3.0))
		p += vel * dt
		line.a = p
		line.l = minf(1050.0, p.distance_to(sc.player.p) + 430.0)
		line.hit = _on_way(line.a, d, float(line.l))
		return
	var d: Vector2 = line.d
	brisk = 2.3
	pose("skim")
	if brain.once("go"):
		h.sound("ray_pass", 3.0)
	_turn(dt, d.angle(), 5.0)
	line.v = move_toward(float(line.v), 760.0 if float(line.s) < float(line.l) - 260.0 else 330.0, dt * 2300.0)
	vel = d * float(line.v)
	p += vel * dt
	line.s = (p - (line.a as Vector2)).dot(d)
	if alt() < 125.0:
		var c: Vector2 = p + d * 30.0
		brain.land("skim", func(x): return Geometry2D.get_closest_point_to_segment(x, c - d * 90.0, c + d * 60.0).distance_to(x) < SKIM_R - 14.0, bite(), p - d * 60.0, 90.0)
		_plough(d)
	var s: Dictionary = line.get("hit", {})
	if not s.is_empty() and (p + d * 118.0 - (s.p as Vector2)).dot(d) > 0.0:
		h.hit_crag(s, d)
		_hit_spire(s, d)
		return
	if float(line.s) >= float(line.l):
		if brain.si >= brain.seq.size():
			_next()
		else:
			_to("settle")

func _st_settle(dt: float):                             # up again after a skim, before the next
	pose("back", {"alt": 240.0})
	_steer(dt, p + vel, 360.0)
	if mt > 0.45:
		_then()

## The first storm spire on that line, if any.
func _on_way(a: Vector2, d: Vector2, l: float) -> Dictionary:
	var best := INF
	var out := {}
	for s in h.slabs:
		if int(s.state) >= 2:
			continue
		var k: float = ((s.p as Vector2) - a).dot(d)
		if k > 60.0 and k < l + 60.0 and absf(((s.p as Vector2) - a).dot(d.orthogonal())) < SKIM_R - 6.0 and k < best:
			best = k
			out = s
	return out

## The wind of it, along the ground under a swoop.
var mown := Vector2.INF
func _plough(d: Vector2):
	if h.bed == null:
		return
	if mown.distance_to(p) > 26.0:                    # the wind lays it flat; right under it, it breaks
		mown = p
		h.flatten(p - d * 30.0, p + d * 30.0, 90.0, 0.44, d)
		h.flatten(p - d * 30.0, p + d * 30.0, 34.0, 0.9, d)
	for i in range(6):
		var s := 1.0 if i % 2 else -1.0
		var v: Vector2 = d.orthogonal() * s * rng.randf_range(60.0, 190.0) + d * rng.randf_range(40.0, 200.0)
		h.bed.grain(v.y > 0.0, p + d.orthogonal() * s * rng.randf_range(10.0, 90.0) - d * 30.0, 2.0, v, rng.randf_range(20.0, 90.0))
	h.quake(0.4, p, 600.0)

func _hit_spire(s: Dictionary, d: Vector2):
	h.quake(1.5, sc.player.p, 1200.0)
	h.sound("ray_crash", 3.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	p = (s.p as Vector2) - d * 146.0
	vel = -d * 120.0
	s.charged = 0.0
	brain.stop()
	_wound(top * 0.03)
	if st != "dying":
		_crash("It flew into the rock, and it's down!")

func _st_orbs(dt: float):
	pose("glide", {"alt": 250.0, "charge": 0.6})
	_circle(dt)
	var n := 4 if h.phase != "last" else 5
	for i in range(n):
		if mt > 0.55 + i * 0.22 and brain.once("o%d" % i):
			var s := i % 2
			var from := Body.vein(o, s, i % 3, 0.75)
			orbs.append({"p": Vector2(from.x, from.y), "v": Vector2.from_angle(yaw + (0.9 if s else -0.9)) * 210.0, "t": 0.0, "z": from.z - h.ground(p), "id": "orb%d" % rng.randi()})
			h.sound("ray_orb", -3.0)
	if mt > 0.9 + n * 0.22:
		_then()

func _st_cage(dt: float):
	pose("glide", {"charge": 0.9})
	_circle(dt)
	if mt > 0.55 and brain.once("cage"):
		var c: Vector2 = h.inside(sc.player.p, 130.0)
		cage = {"p": c, "t": 0.0, "gap": (c - p).angle() + (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(0.5, 1.4), "way": 1.0 if rng.randf() < 0.5 else -1.0, "id": "cage%d" % rng.randi()}
		h.sound("ray_charge", 2.0)
		h.sound("ray_strike", -3.0)
		flick = maxf(flick, 0.6)
	if mt > 0.55 + CAGE_T + 1.1:
		_then()

func cage_r() -> float:
	return lerpf(CAGE_R[0], CAGE_R[1], clampf((float(cage.t) - 0.5) / (CAGE_T - 0.5), 0.0, 1.0))

func gap_a() -> float:
	return float(cage.gap) + float(cage.way) * 0.32 * float(cage.t)

func gap_w() -> float:
	return clampf(62.0 / cage_r(), 0.24, 0.62)

func _cage_step(dt: float):
	if cage.is_empty():
		return
	cage.t = float(cage.t) + dt
	var c: Vector2 = cage.p
	if float(cage.t) < CAGE_T:
		if float(cage.t) > 0.3:
			var r := cage_r()
			var ga := gap_a()
			brain.landed.erase("cage" if float(cage.t) - float(cage.get("last", -9.0)) > 0.7 else "")
			var had: bool = brain.landed.has("cage")
			brain.land("cage", func(x):
				var d: Vector2 = x - c
				return absf(d.length() - r) < 15.0 and absf(angle_difference(ga, d.angle())) > gap_w(), bite() * 0.55, c + ((sc.player.p as Vector2) - c) * (1.4 if (sc.player.p as Vector2).distance_to(c) < r else 0.6), 26.0)
			if not had and brain.landed.has("cage"):
				cage.last = cage.t
		return
	if brain.once("shut"):
		_strike_ground(c, 1.5)
		brain.land("shut", func(x): return x.distance_to(c) < float(CAGE_R[1]) + 8.0, bite() * 1.05, c, 50.0)
		h.quake(1.2, c, 900.0)
	cage = {}

func _st_spin(dt: float):
	var w := warn() + 0.2
	var c: Vector2 = h.lair + Vector2(0, -20.0)
	if not brain.told.has("near"):
		pose("hover")
		if _reach(dt, c, 60.0) or mt > 2.4:
			brain.once("near")
			mt = 0.0
			turn_s = 1.0 if rng.randf() < 0.5 else -1.0
			spin_a = rng.randf() * TAU
			h.sound("ray_charge", 2.0)
		return
	_hang(dt, c, yaw + turn_s * 0.8, 120.0)
	var n := 3 if h.tier() < 5 else 4
	var long := 5.4
	if mt < w:
		pose("spin", {"charge": smoothstep(0.0, w, mt), "lift": 0.1 + 0.3 * mt / w})
		tight = mt / w
		beams = range(n).map(func(i): return spin_a + TAU * i / n)
		return
	var u := mt - w
	pose("spin", {"charge": 0.9, "amp": 0.16, "lean": 0.16 * sin(u * 4.2), "alt": 215.0 + 16.0 * sin(u * 3.1)})
	tight = 0.45
	var turn_at := 2.7
	var k := 1.0 if u < turn_at else -1.0
	var held := absf(u - turn_at) < 0.28                # it stops, and comes back
	if held and brain.once("back"):
		h.sound("ray_tell", 2.0)
		flash = 0.7
	spin_a += turn_s * k * (0.0 if held else 0.74) * dt * smoothstep(0.0, 0.5, u)
	beams = range(n).map(func(i): return spin_a + TAU * i / n)
	if brain.once("go"):
		h.sound("ray_strike", 2.0)
	for i in range(n):
		var d := Vector2.from_angle(float(beams[i]))
		var id := "beam%d" % int(u / 0.6)
		brain.land(id, func(x): return Geometry2D.get_closest_point_to_segment(x, p + d * 40.0, p + d * BEAM_L).distance_to(x) < 15.0, bite() * 0.42, x_beside(d), 20.0)
		if rng.randf() < 0.4:
			_drag(p + d * rng.randf_range(60.0, BEAM_L), d.orthogonal(), 0.0, dt)
	h.quake(0.25, p, 700.0)
	if u > long:
		beams = []
		_then()
var spin_a := 0.0

func x_beside(d: Vector2) -> Vector2:                   # the point of that beam beside you: it throws you off it
	return Geometry2D.get_closest_point_to_segment(sc.player.p, p, p + d * BEAM_L)

func _st_nova(dt: float):
	var w := 1.9 + warn() * 0.5
	if brain.once("start"):
		heaves = 0
		h.sound("ray_nova", 3.0)
	var c := p if h.phase != "last" else p.lerp(h.lair, minf(1.0, dt * 0.8))
	_hang(dt, c, _face(), 90.0)
	if mt < w:
		var u := mt / w                                  # it wraps itself up in heaves, tighter each time
		pose("gather", {"charge": smoothstep(0.1, w - 0.2, mt), "lift": lerpf(0.0, 0.72, u), "curl": lerpf(0.15, 1.15, u), "sweep": lerpf(-10.0, 16.0, u),
			"alt": lerpf(215.0, 295.0, u), "lean": 0.14 * sin(mt * 5.2), "tturn": 0.5 + 0.9 * sin(mt * 3.4)})
		tight = 0.2 + 0.8 * u
		if mt > 0.35 + 0.42 * heaves and mt < w - 0.3:
			heaves += 1
			_kick("lift", -4.4)
			_kick("curl", 6.0)
			_kick("alt", -95.0)
			_kick("tlate", 3.0 * (1.0 if heaves % 2 == 0 else -1.0))
			h.quake(0.25 + 0.1 * heaves, p, 700.0)
		if _tick(dt, 0.16):
			var e := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(150.0, 380.0)
			_zap(Vector3(p.x + e.x, p.y + e.y, h.ground(p)), Body.vein(o, rng.randi() % 2, rng.randi() % 3, 0.6), 0.14, 0.5)
		if mt > w - 0.24 and brain.once("tell"):
			h.sound("ray_tell", 3.0)
			flash = 1.0
		return
	pose("burst", {"charge": 0.0})
	brisk = 2.4
	if brain.once("nova"):
		nova_t = sc.t
		flick = 1.0
		h.sound("ray_strike", 4.0)
		h.sound("ray_clap", 3.0)
		h.quake(1.8, sc.player.p, 1500.0)
		sc.feel.hold = maxf(float(sc.feel.hold), 0.10)
		brain.land("nova", func(x): return not covered(x), bite() * 1.1, p, 70.0)
		for i in range(16):
			var e := Vector2.from_angle(TAU * i / 16.0) * rng.randf_range(160.0, 420.0)
			_strike_ground(h.inside(p + e, 10.0), 0.8)
		for s in h.slabs:                                # what stood in its way
			if int(s.state) < 2:
				s.shake = 1.0
				s.charged = 1.0
	if mt > w + 0.75:
		_then()
var nova_t := -9.0
var heaves := 0

## Is there a storm spire between it and x?
func covered(x: Vector2) -> bool:
	for s in h.slabs:
		if int(s.state) < 2:
			var c := Geometry2D.get_closest_point_to_segment(s.p, x, p)
			if ((c - (s.p as Vector2)) / Vector2(66.0, 54.0)).length() < 1.0 and x.distance_to(s.p) < 175.0 and x.distance_to(p) > (s.p as Vector2).distance_to(p) - 6.0:
				return true
	return false

# --------------------------------------------------------------- openings

func _open_up(k: String):
	if sc.spare_mags() <= 0 and int(sc.player.ammo) < int(sc.stats().mag) / 2:
		brain.mags()
	if k == "feed":
		spire = _nearest_spire()
		if spire.is_empty():
			k = "spent"
	if k == "drained" or k == "spent":
		brain.fresh()
		wane = _long(k)
		h.sound("ray_tired", 0.0)
		_to(k)
		return
	strain = 0.0
	brain.fresh()
	_to("tofeed")

func _long(k: String) -> float:
	return brain.long(float(OPENS[k]) * h.by_tier(OPEN) * (1.35 if k == "feed" and h.read("roost") else 1.0) + (0.9 if k == "feed" and broken("horns") else 0.0))

func _nearest_spire() -> Dictionary:
	var best := INF
	var out := {}
	for s in h.slabs:
		if int(s.state) < 2:
			var d: float = (s.p as Vector2).distance_to(sc.player.p) * 0.8 + (s.p as Vector2).distance_to(p) * 0.5 - (150.0 if float(s.get("charged", 0.0)) > 0.0 else 0.0)
			if d < best:
				best = d
				out = s
	return out

func _feed_at() -> Vector2:
	return (spire.p as Vector2) + Vector2(turn_s * 118.0, -30.0)

func _st_tofeed(dt: float):
	if brain.once("side"):
		turn_s = 1.0 if p.x > (spire.p as Vector2).x else -1.0
	pose("glide" if mt < 0.6 else "hover", {"alt": 220.0})
	var at := _feed_at()
	var near := p.distance_to(at) < 60.0
	if p.distance_to(at) > 230.0:
		_steer(dt, at, 470.0, 3.4)
	else:
		_hang(dt, at, (spire.p - p).angle(), 330.0, 4.4)
	if near and brain.once("light"):                    # it lights the spire it means to drink from
		_strike_ground((spire.p as Vector2) + Vector2(0, 4), 1.0, 0.81 * h.tip(spire))
		spire.charged = 1.0
		h.sound("ray_strike", 0.0)
	if near and mt > 0.5 or mt > 3.0:
		spire.charged = 1.0
		wane = _long("feed")
		h.sound("ray_feed", 1.0)
		_to("feed")

func _op_feed(dt: float):
	pose("feed", {"charge": 0.25 + 0.2 * sin(t * 9.0)})
	_hang(dt, _feed_at(), (spire.p - p).angle(), 130.0, 3.0)
	if _tick(dt, 0.09):
		var tip := _spire_tip(spire)
		_zap(tip, Body.at(o, Vector3(70, rng.randf_range(-20, 20), -6)), 0.10, 0.5)
	if wane <= 0.0:
		spire.charged = 0.0
		_then()

func _spire_tip(s: Dictionary) -> Vector3:
	return Vector3(s.p.x, s.p.y, h.site_z(s.p) + h.tip(s))

## The spire has had all it can hold.
func _burst_spire():
	var s := spire
	var at: Vector2 = s.p
	_strike_ground(at, 1.6, 60.0)
	h.hit_crag(s, Vector2.ZERO)
	s.charged = 0.0
	h.sound("ray_strike", 4.0)
	h.quake(1.5, sc.player.p, 1100.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	brain.stop()
	_wound(top * 0.03)
	if st != "dying":
		_crash("The spire burst under it, and it's down!")

## Worn out: it flaps to stay up, in a slow round over where it stopped.
func _sag(dt: float):
	_steer(dt, h.inside(p, 170.0) + fwd().rotated(0.7 * turn_s) * 200.0, 190.0 if mt < 0.7 else 62.0, 1.0)

func _op_spent(dt: float):
	pose("spent")
	_sag(dt)
	if wane <= 0.0:
		_then()

func _op_drained(dt: float):
	pose("spent", {"alt": 130.0, "open": 1.0, "twave": 0.12})
	_sag(dt)
	if wane <= 0.0:
		_then()

## All that glowed is broken: down it goes, wherever it is.
func topple():
	if st in OPENS:
		wane = brain.long(wane)
	elif shown and not st in ["break", "run", "bay", "rise", "dying", "dead"]:
		brain.stop()
		_crash("It can't hold itself up, and it's falling!")

func _crash(say: String):
	_to("crash")
	wane = _long("crash")
	line = {}
	beams = []
	cage = {}
	hits = []
	sc.g.notify(say, Color("#ffcf4a"))
	h.sound("ray_hurt", 2.0)

func _op_crash(dt: float):
	pose("crash" if mt < wane + mt - 0.0 else "crash")
	brisk = 1.6
	glow = 0.35 + 0.25 * sin(t * 23.0) * (1.0 if fmod(t, 0.7) < 0.3 else 0.2)
	vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 2.6))
	p = h.inside(p + vel * dt, 70.0)
	yaw_v = lerpf(yaw_v, 0.0, minf(1.0, dt * 3.0))
	yaw += yaw_v * dt
	if alt() < 32.0 and brain.once("thud"):
		h.quake(1.7, sc.player.p, 1200.0)
		h.sound("ray_crash", 4.0)
		_kick("alt", 90.0)
		_kick("lift", 6.0)
		_kick("curl", 7.0)
		if h.bed != null:
			h.bed.leave(h.SandBed.HOLE, p, Vector2(130, 110), 16.0, 14.0, 14.0)
			h.bed.crown(p, 120.0, 1.6)
		for s in [-1.0, 1.0]:
			for i in range(5):
				h.dust(p + fwd().orthogonal() * s * (50.0 + i * 36.0), 4.0, rng.randf_range(1.0, 1.7), 20.0)
	if mt > 1.2 and _tick(dt, 0.8):                     # it struggles
		_kick("lift", 3.4)
		_kick("tturn", rng.randf_range(-3.0, 3.0))
		h.dust(p + fwd().orthogonal() * 170.0 * (1.0 if rng.randf() < 0.5 else -1.0), 4.0, 1.0, 14.0)
	if wane <= 0.0:
		glow = 1.0
		brain.stop()
		_to("rise")

func _st_rise(dt: float):
	pose("hover", {"alt": 230.0, "amp": 0.5})
	_hang(dt, h.inside(p, 120.0), _face(), 60.0)
	if brain.once("up"):
		h.sound("ray_scream", -1.0)
		h.burst(p, 14, 1.5)
		_kick("lift", -8.0)
	if mt > 0.9:
		_then()

# ------------------------------------------------------ it turns, runs, ends

## Past the middle: up it goes, and the storm breaks.
func _st_break(dt: float):
	pose("rear", {"alt": 255.0 + 25.0 * sin(mt * 5.0), "charge": 0.9, "amp": 0.62, "lean": 0.34 * sin(mt * 6.2), "roll": 0.20 * sin(mt * 6.2 - 0.7), "pitch": 0.30 + 0.16 * sin(mt * 3.7),
		"twave": 1.0, "tturn": 0.8 * sin(mt * 5.0), "open": 0.75 + 0.3 * sin(mt * 17.0)})
	brisk = 1.4
	tight = 0.7
	_hang(dt, _perch(150.0), _face() + 0.55 * sin(mt * 3.1), 300.0, 3.4)          # it thrashes in the middle of its own storm
	if brain.once("cry"):
		h.sound("ray_scream", 4.0)
		h.quake(1.0, sc.player.p, 1200.0)
		sc.g.notify("The storm breaks. It has new tricks now", h.RED)
	if _tick(dt, 0.16):
		_sky(h.inside(sc.player.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(150.0, 520.0), 20.0))
	for i in range(h.slabs.size()):
		if mt > 0.5 + i * 0.22 and int(h.slabs[i].state) < 2 and brain.once("s%d" % i):
			_strike_ground(h.slabs[i].p, 1.1, 0.81 * h.tip(h.slabs[i]))
			h.slabs[i].charged = 1.0
			_kick("lift", -3.4)
			_kick("lean", 2.2 * (1.0 if i % 2 == 0 else -1.0))
	if mt > 2.5:
		changed = true
		brain.mags()
		brain.stop()
		brain.recent = []
		_then()

func _run():
	brain.stop()
	h.fled("run")
	_to("run")
	h.sound("ray_hurt", 2.0)
	sc.g.notify("It's hurt, and making for its roost", Color("#ffcf4a"))

func _st_run(dt: float):
	var c: Vector2 = h.lair
	if mt < 5.0:                                        # round the edge of its country, bleeding light
		pose("glide", {"alt": 310.0})
		var a := mt * 0.9 * turn_s + (p - c).angle() * 0.0
		_steer(dt, h.field.get_center() + Vector2(cos(a) * 760.0, sin(a) * 330.0), 430.0)
		if _tick(dt, 0.4):
			_sky(p + Vector2(rng.randf_range(-60, 60), rng.randf_range(-40, 40)))
		return
	pose("hover")
	if (_reach(dt, c, 70.0) or mt > 10.0) and ((sc.player.p as Vector2).distance_to(c) < 620.0 or mt > 13.0):
		h.to("last")
		brain.mags()
		h.sound("ray_scream", 3.0)
		_to("bay")

func _st_bay(dt: float):
	pose("rear", {"charge": 0.7})
	_hang(dt, h.lair, _face(), 140.0)
	if mt > 1.3:
		brain.stop()
		brain.recent = []
		_then()

func _die():
	hp = 0.0
	brain.stop()
	rings = []
	hits = []
	orbs = []
	cage = {}
	beams = []
	line = {}
	_to("dying")
	h.sound("ray_scream", 4.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.2)
	turn_s = 1.0 if rng.randf() < 0.5 else -1.0

## Its light runs out of it, a vein at a time, and it comes down like a sail.
func _st_dying(dt: float):
	var c: Vector2 = h.inside(p, 260.0)
	if mt < 2.4:
		pose("rear", {"alt": 215.0, "charge": 1.0 - mt * 0.3, "amp": 0.3, "tturn": sin(mt * 6.0) * 0.8})
		_hang(dt, c, yaw + turn_s * 1.2, 120.0)
		if _tick(dt, 0.12):
			var e := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 330.0)
			_zap(Body.vein(o, rng.randi() % 2, rng.randi() % 3, rng.randf()), Vector3(p.x + e.x, p.y + e.y, h.ground(p)), 0.16, 0.7)
			_scar(p + e)
		for i in range(6):
			if mt > 0.5 + i * 0.3 and brain.once("v%d" % i):
				veins[i % 2][i / 2] = 0.0
				h.sound("ray_tell", -2.0)
		h.quake(0.3, p, 900.0)
		return
	glow = maxf(0.0, glow - dt * 0.7)
	pose("crash", {"roll": 0.12 * turn_s, "pitch": -0.10, "tturn": 0.5 * turn_s, "tlate": 0.4 * turn_s, "alt": 23.0, "amp": 0.0, "twave": 0.0})
	brisk = 0.62 if alt() > 60.0 else 1.6
	yaw_v = turn_s * 0.6 * clampf(alt() / 150.0, 0.0, 1.0)
	yaw += yaw_v * dt
	vel = vel.lerp(fwd() * 90.0 * clampf(alt() / 150.0, 0.0, 1.0), minf(1.0, dt * 2.0))
	p = h.inside(p + vel * dt, 150.0)
	if alt() < 38.0 and brain.once("thud"):
		h.quake(1.9, sc.player.p, 1400.0)
		h.sound("ray_crash", 5.0)
		if h.bed != null:
			h.bed.leave(h.SandBed.HOLE, p, Vector2(150, 120), 18.0, 14.0, 60.0)
			h.bed.crown(p, 150.0, 1.7)
		for i in range(14):
			h.dust(p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 240.0), 4.0, rng.randf_range(1.0, 1.8), 18.0)
	shut = smoothstep(4.0, 5.0, mt)
	if mt > 6.2:
		_lie_dead()
		h.killed()

func _lie_dead():
	_to("dead")
	taken = bool(h.terms.get("taken", false))
	if h.terms.has("lie"):
		var l: Array = h.terms.lie
		p = Vector2(float(l[0]), float(l[1]))
		yaw = float(l[2])
		turn_s = float(l[3])
		for k in h.terms.get("broken", []):
			if part.has(k):
				part[k] = 0.0
	else:
		h.terms.broken = parts.map(func(x): return x[0]).filter(func(k): return killed_with.has(k) or (part.has(k) or form != "storm" and k == "back") and broken(k))
		h.terms.lie = [p.x, p.y, yaw, turn_s]
	hp = 0.0
	shown = true
	shut = 1.0
	glow = 0.0
	storm = minf(storm, 0.5)
	veins = [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
	pose("crash", {"roll": 0.12 * turn_s, "pitch": -0.10, "tturn": 0.5 * turn_s, "tlate": 0.4 * turn_s, "alt": 23.0, "amp": 0.0, "twave": 0.0, "open": 0.4})
	yaw_v = 0.0
	for k in q:
		q[k] = [want[k], 0.0]
	_settle()
var killed_with := {}                                   # wings that were cut before the end

func loot_at() -> Dictionary:
	if st != "dead" or taken:
		return {}
	var c := Body.at(o, Vector3(118, 0, 0))
	return {"p": sc.clear_spot(Vector2(c.x, c.y))}

func loot() -> Array:
	taken = true
	h.terms.taken = true
	return sc.g.giants.loot(h.terms)

## You are back on your feet at the camp (giant_hunt.gd fall()): it starts
## this half of the fight again, what you cut stays cut.
func again():
	rings = []
	hits = []
	orbs = []
	cage = {}
	beams = []
	line = {}
	glow = 1.0
	if h.phase == "last":
		hp = maxf(hp, top * FLEE)
	else:
		hp = maxf(hp, top * (HALF if changed else 1.0) * 1.0)
		var gone := 0
		for s in range(2):
			for v in range(3):
				gone += 1 if float(veins[s][v]) <= 0.0 else 0
		if not changed:
			hp = minf(hp, top * maxf(HALF + 0.05, 1.0 - VEIN * gone))
	brain.again()
	sc.rolls.edge = 0.0
	p = h.lair if h.phase == "last" else h.inside(h.camp + Vector2(0, -620.0), 100.0)
	vel = Vector2.ZERO
	yaw = _face()
	_to("rise")
	mt = 0.3

# ------------------------------------------------------------ its lightning

func _zap(a: Vector3, b: Vector3, life: float, w: float):
	if zaps.size() < 26:
		zaps.append({"a": a, "b": b, "t": 0.0, "life": life, "w": w, "sd": rng.randi() % 9999})

func _scar(at: Vector2):
	scars.append({"p": at, "a": rng.randf() * TAU, "v": rng.randi() % 3, "t": 0.0, "k": rng.randf_range(0.5, 0.95)})
	if scars.size() > 44:
		scars.pop_front()

## A strike out of the cloud that is only there to be looked at.
func _sky(at: Vector2):
	_strike_ground(at, 0.55)

func _strike_ground(at: Vector2, k: float, up := 0.0):
	var g: float = h.ground(at) + up
	_zap(Vector3(at.x + rng.randf_range(-60, 60), at.y - 20.0, g + 430.0), Vector3(at.x, at.y, g), 0.22 + 0.10 * k, 0.8 + 0.5 * k)
	flick = maxf(flick, 0.35 * k)
	h.sound("ray_strike", -8.0 + 5.0 * k)
	if up <= 0.0:
		_scar(at)
		h.strike(at, 44.0 * (0.7 + 0.5 * k))
	h.quake(0.45 * k, at, 500.0)
	if h.bed != null and up <= 0.0:
		h.bed.leave(h.SandBed.HOLE, at, Vector2(34, 28) * (0.7 + 0.4 * k), 5.0, 12.0, 8.0)
		h.bed.crown(at, 20.0 * (0.7 + 0.5 * k), 0.8 * k)
	for i in range(int(4 * k) + 1):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 170.0)
		sc.acts.bit("", at, g + 4.0, v, rng.randf_range(80.0, 240.0), rng.randf_range(0.5, 1.0), rng.randf_range(0.6, 1.1), "vx_gb_ray_shard_%d" % (rng.randi() % 4) if i % 2 else "vx_act_ember")
	_charge_near(at, 60.0)

## Lightning in a storm spire stays there.
func _charge_near(at: Vector2, r: float):
	for s in h.slabs:
		if int(s.state) < 2 and (s.p as Vector2).distance_to(at) < r:
			s.charged = maxf(float(s.get("charged", 0.0)), 1.0)

func _effects(dt: float):
	for r in rings:
		var was: float = 30.0 + RING_V * float(r.t)
		r.t = float(r.t) + dt
		var now: float = 30.0 + RING_V * float(r.t)
		var c: Vector2 = r.p
		if now < RING_R:
			brain.land(r.id, func(x): return x.distance_to(c) > was - 14.0 and x.distance_to(c) < now + 8.0, bite() * 0.78, c, 46.0)
			if h.bed != null:
				for i in range(16):
					var a := Vector2.from_angle(TAU * (i + rng.randf()) / 16.0)
					h.bed.live(h.SandBed.WAVE, c + a * now, Vector2(20.0, now * 0.24), 11.0 * (1.0 - now / RING_R) + 3.0, 2.0, a.angle())
					h.bed.grain(a.y > 0.0, c + a * now, 3.0, a * 120.0, rng.randf_range(50.0, 150.0) * (1.2 - now / RING_R))
	rings = rings.filter(func(r): return 30.0 + RING_V * float(r.t) < RING_R)
	for b in hits:
		b.t = float(b.t) + dt
		if rng.randf() < dt * lerpf(24.0, 6.0, clampf(-float(b.t) / float(b.w), 0.0, 1.0)):      # the ground spits before it is struck
			var a := (b.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, float(b.r) * 0.8)
			var z: float = h.ground(a)
			_zap(Vector3(a.x, a.y, z), Vector3(a.x + rng.randf_range(-12, 12), a.y, z + rng.randf_range(16, 46)), 0.10, 0.35)
		if float(b.t) >= 0.0 and not b.has("done"):
			b.done = true
			var c: Vector2 = b.p
			brain.land(b.id, func(x): return x.distance_to(c) < float(b.r), bite() * 0.6, c, 30.0)
			_strike_ground(c, 0.9)
			if int(b.s) >= 0 and shown:
				_zap(Body.vein(o, int(b.s), int(b.v), 0.6), Vector3(c.x, c.y, h.ground(c)), 0.26, 0.9)
	hits = hits.filter(func(b): return not b.has("done"))
	for x in orbs:
		x.t = float(x.t) + dt
		x.z = move_toward(float(x.z), 15.0, dt * 170.0)
		var d: Vector2 = (sc.player.p as Vector2) - x.p
		x.v = (x.v as Vector2).lerp(d.normalized() * (74.0 + 14.0 * h.tier()) * (0.75 if float(x.t) < 0.8 else 1.0), minf(1.0, dt * 1.7))
		x.p += (x.v as Vector2) * dt
		var c: Vector2 = x.p
		if float(x.z) < 40.0 and d.length() < 22.0 or float(x.t) > 6.5:
			x.done = true
			brain.land(x.id, func(y): return y.distance_to(c) < 40.0, bite() * 0.5, c, 40.0)
			_pop(x)
	orbs = orbs.filter(func(x): return not x.has("done"))
	_cage_step(dt)
	for s in h.slabs:                                    # a charged spire spits at whoever leans on it
		if float(s.get("charged", 0.0)) > 0.0 and int(s.state) < 2 and h.phase != "dead":
			if not is_same(s, spire) or st != "feed":
				s.charged = maxf(0.0, float(s.charged) - dt / 14.0)
			if rng.randf() < dt * 1.6:
				var tip := _spire_tip(s)
				var e := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 74.0)
				_zap(tip - Vector3(0, 0, rng.randf_range(20, 60)), Vector3(tip.x + e.x, tip.y + e.y, h.site_z(s.p)), 0.12, 0.5)

func _pop(x: Dictionary):
	var c: Vector2 = x.p
	h.sound("ray_strike", -7.0)
	var g: float = h.ground(c)
	for i in range(3):
		var e := Vector2.from_angle(rng.randf() * TAU) * 40.0
		_zap(Vector3(c.x, c.y, g + float(x.z)), Vector3(c.x + e.x, c.y + e.y, g), 0.16, 0.6)
	h.quake(0.4, c, 400.0)

# ------------------------------------------------------------------ hitting

func _spot(v: Vector3, key: String, r: float):
	var gz: float = h.ground(Vector2(v.x, v.y))
	spots.append([Vector2(v.x, v.y - (v.z - gz - sc.GUN_H) * sc.vox.view_tan), key, v, r])

func _aim_points():
	spots = []
	if not shown or o.is_empty():
		return
	for s in range(2):
		for v in range(3):
			if float(veins[s][v]) > 0.0:
				for k in [0.18, 0.38, 0.58, 0.78, 0.95]:
					_spot(Body.vein(o, s, v, k), ("l%d" if s == 0 else "r%d") % v, 23.0)
	_spot(Body.at(o, Vector3(54, 0, 6)), "head", 40.0)
	for s in [-1.0, 1.0]:
		_spot(Body.at(o, Vector3(18, 21.0 * s, 9)), "back", 34.0)
	_spot(Body.at(o, Vector3(-4, 0, 6)), "body", 34.0)
	_spot(Body.at(o, Vector3(-40, 0, 4)), "body", 30.0)
	for s in [-1.0, 1.0] if bool(Body.form(o).horn) else []:
		var l := Body.horn_line(o, s)
		_spot(l[5][0], "horns", 20.0)
		if not broken("horns"):
			_spot(l[13][0], "horns", 17.0)
	var tl := _tail()
	for i in range(6, tl.size(), 6):
		_spot(tl[i][0], "tail", 20.0)

## How much of a round gets through there.
func soft(key: String) -> float:
	if h.phase == "wake" or st in ["break", "run", "bay", "dying"]:
		return 0.05
	var on: bool = st in OPENS
	if key.length() == 2:
		return 1.35 if on else 0.66
	match key:
		"head":
			return 1.20 if on else 0.32
		"body", "back":
			return 0.95 if on else 0.20
		"horns", "tail":
			return (0.6 if broken(key) else 0.8) if on else 0.38
	return 0.2

func _hit(a: Vector2, b: Vector2, from: Vector2, skip := []) -> Array:
	var best := INF
	var at: Array = []
	for x in spots:
		if skip.has(x[1]):
			continue
		var c := Geometry2D.get_closest_point_to_segment(x[0], a, b)
		if c.distance_to(x[0]) < float(x[3]):
			var d: float = (x[0] as Vector2).distance_to(from) - (46.0 if str(x[1]).length() == 2 else 50.0 if str(x[1]) == "back" and brain.left().has("back") else 0.0)
			if d < best:
				best = d
				at = x
	return at

func shot(b: Dictionary, to: Vector2):
	for x in orbs:
		if Geometry2D.get_closest_point_to_segment(x.p, b.p, to).distance_to(x.p) < 21.0 + float(x.z) * 0.3:
			x.done = true
			_pop(x)
			sc.feel.mark("hit")
			b.life = -1.0
			orbs = orbs.filter(func(y): return not y.has("done"))
			return
	if st == "feed" and not spire.is_empty() and bool(b.get("player", true)):
		var box: Rect2 = (spire.box as Rect2).grow_individual(6.0, 60.0, 6.0, 12.0)
		if Geometry2D.get_closest_point_to_segment(box.get_center(), b.p, to).distance_to(box.get_center()) < 48.0 and (box.has_point(to) or box.has_point(b.p)):
			_strain(float(b.dmg))
			sc.acts.chips(to, -(b.v as Vector2).normalized(), 3, sc.GUN_H, "vx_act_spark", 0.7)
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
		sc.acts.chips(c - dir * 14.0, -dir, 2, sc.GUN_H, "vx_act_spark", 0.5)
	if int(b.get("pierce", 0)) > 0:
		b.pierce = int(b.pierce) - 1
		b.wild = b.get("wild", []) + [x[1]]
	else:
		b.life = -1.0

func _strain(dmg: float):
	strain += dmg
	spire.shake = maxf(float(spire.shake), 0.5)
	sc.feel.mark("hit")
	if strain > top * 0.045:
		_burst_spire()

func on_line(a: Vector2, b: Vector2) -> bool:
	return not _hit(a, b, a).is_empty()

func _strike(x: Array, dmg: float) -> float:
	var key: String = x[1]
	var k: float = brain.worth({"l": "left", "r": "right"}[key[0]] if key.length() == 2 else key, soft(key))
	if k > 0.4:
		sc.feel.mark("hit")
	flash = maxf(flash, 0.32 if k > 0.6 else 0.14)
	if key.length() == 2:
		var s := 0 if key[0] == "l" else 1
		var v := int(key[1])
		var was := float(veins[s][v])
		if was > 0.0 and st not in ["dying", "dead"]:
			veins[s][v] = was - dmg * k
			if float(veins[s][v]) <= 0.0:
				_cut(s, v)
	elif brain.hurt_own(key, dmg * k):
		_break(key)
	elif part.has(key) and not broken(key) and st != "dying":
		part[key] = float(part[key]) - dmg * k
		if broken(key):
			_break(key)
	_wound(dmg * k)
	return k

func _wound(dmg: float):
	if st in ["dying", "dead"]:
		return
	if h.phase == "run":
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

func _cut(s: int, v: int):
	veins[s][v] = 0.0
	h.sound("ray_cut", 3.0)
	h.sound("ray_hurt", 0.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.10)
	flash = 1.0
	_kick("lean", 3.0 if s == 0 else -3.0)
	_kick("roll", -2.6 if s == 0 else 2.6)
	for i in range(8):
		var c := Body.vein(o, s, v, i / 8.0)
		sc.acts.bit("", Vector2(c.x, c.y), c.z, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 150.0), rng.randf_range(20.0, 160.0), 1.3, rng.randf_range(0.6, 1.2), "vx_act_ember")
	if _dead(s):
		var nm := "left" if s == 0 else "right"
		killed_with[nm] = true
		sc.g.giants.on_break(h.terms, nm)
		if not (fell_l if s == 0 else fell_r) and st != "dying" and hp > 0.0:
			if s == 0:
				fell_l = true
			else:
				fell_r = true
			brain.stop()
			_crash("Its %s wing has gone dark, and it's falling!" % nm)
	else:
		var left: int = (veins[s] as Array).filter(func(x): return float(x) > 0.0).size()
		sc.g.notify("One vein cut: no lightning hangs from there now. %d left on that wing" % left, Color("#ffcf4a"))

func _broke(key: String) -> String:
	return {"tail": "Its sting is off: its tail is short and slow now", "horns": "Its scoops are broken: it takes longer over every meal", "back": "The lights on its shoulders are out"}[key]

func _break(key: String):
	h.sound("giant_crack", 2.0)
	h.sound("ray_hurt", 1.0)
	h.quake(0.8, sc.player.p)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	flash = 1.0
	for x in spots:
		if x[1] == key:
			var at: Vector3 = x[2]
			for i in range(5):
				sc.acts.bit("", Vector2(at.x, at.y), at.z, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 190.0), rng.randf_range(60.0, 220.0), 1.6, rng.randf_range(0.6, 1.2), bits % (i % 4))
	sc.g.notify(_broke(key), Color("#ffcf4a"))
	sc.g.giants.on_break(h.terms, key)

func swing(r: float, arc: float, dmg: float) -> bool:
	for x in spots:
		var c: Vector3 = x[2]
		var d := Vector2(c.x, c.y) - (sc.player.p as Vector2)
		if d.length() < r + float(x[3]) and c.z - h.ground(Vector2(c.x, c.y)) < 70.0 and absf(angle_difference(sc.aim.angle(), d.angle())) < arc + 0.4:
			_strike(x, dmg * brain.bonus())
			return true
	return false

func blast(at: Vector2, r: float, dmg: float):
	for x in orbs:
		if (x.p as Vector2).distance_to(at) < r:
			x.done = true
			_pop(x)
	orbs = orbs.filter(func(x): return not x.has("done"))
	if st == "feed" and not spire.is_empty() and (spire.p as Vector2).distance_to(at) < r + 40.0:
		_strain(dmg * 1.4)
		if st != "feed":
			return
	var best := {}
	for x in spots:
		var c: Vector3 = x[2]
		var gd := Vector2(c.x, c.y).distance_to(at)
		if gd < r + float(x[3]) * 0.7 and c.z - h.ground(Vector2(c.x, c.y)) < 90.0:
			if not best.has(x[1]) or gd < float(best[x[1]][0]):
				best[x[1]] = [gd, x]
	var n := best.size()
	for id in best:
		_strike(best[id][1], dmg * (1.0 - 0.5 * clampf(float(best[id][0]) / (r + 30.0), 0.0, 1.0)) * (0.9 if n < 3 else 0.55))

func _allies():
	if open() < 0.25 or spots.is_empty() or not h.fighting():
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
	return st in ["crash", "dead"] and x.distance_to(p) < 70.0

## Down, its body is in your way. Its wings lie flat: you can walk on them.
func _push():
	if not st in ["crash", "dead", "dying"] or alt() > 60.0:
		return
	var f := fwd()
	for who in [sc.player] + sc.allies:
		if who.has("down") and bool(who.down):
			continue
		var c := Geometry2D.get_closest_point_to_segment(who.p, p + f * 96.0, p - f * 110.0)
		var r := 44.0 if (c - p).dot(f) > 0.0 else 32.0
		var d: Vector2 = who.p - c
		if d.length() < r:
			who.p = sc._move(who.p, ((d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * (r - d.length())).limit_length(9.0), 5.0)

# ----------------------------------------------------------------- drawing

## A wing held against its own weight: a tremble, quicker and wider the harder it
## strains, over a slow heave.
func _shake(a: float) -> float:
	return tense * (0.030 * sin(t * 31.0 + a) + 0.018 * sin(t * 47.0 + a * 2.3) + 0.055 * sin(t * 7.3 + a))

func _settle():
	var down: bool = st in ["crash", "dead"] or st == "dying" and mt > 2.4
	var g: float = h.site_z(p) if down else h.ground(p)
	var x := {}
	for k in q:
		x[k] = float(q[k][0])
	var tp := {}
	o = {"form": form, "p": Vector3(p.x, p.y, g + float(x.alt)), "yaw": yaw, "pitch": x.pitch, "roll": x.roll, "ground": h.top, "t": t, "beat": t * 3.1, "charge": x.charge,
		"open": x.open, "grip": x.grip, "shut": shut, "glow": glow, "flash": flash * 0.5, "order": _order(down),
		"lost": {}, "tail": {"turn": x.tturn, "late": x.tlate, "lift": x.tlift, "wave": x.twave, "t": t, "to": 0.55 if broken("tail") else 1.0},
		"veins": range(2).map(func(s): return range(3).map(func(v): return glow * (0.55 + 0.45 * clampf(float(veins[s][v]) / (top * VEIN), 0.0, 1.0)) * (1.0 if st not in ["spent", "drained"] else 0.72 + 0.28 * sin(t * 14.0)) if float(veins[s][v]) > 0.0 else 0.0)),
		"wings": [Body.wing({"lift": x.lift + x.lean + _shake(0.0), "curl": x.curl + 1.6 * _shake(1.3), "sweep": x.sweep, "twist": x.twist, "amp": x.amp, "beat": beat}),
			Body.wing({"lift": x.lift - x.lean + _shake(2.1), "curl": x.curl + 1.6 * _shake(3.7) + (0.35 if down else 0.0), "sweep": x.sweep + (16.0 if down else 0.0), "twist": x.twist, "amp": x.amp, "beat": beat})]}
	for k in part:
		if broken(k):
			o.lost[k] = true
	if down:
		o.lie = h.top
	_dress()
	Body.settle(o)
	o.line = Body.tail(o)

## What a cousin of it changes in the pose.
func _dress():
	pass

## In the air it is over everything; down, everyone walks in front of it.
func _order(down: bool) -> float:
	return p.y - 170.0 if down else p.y + 260.0 + alt()

func marks() -> Array:
	var out: Array = []
	if not line.is_empty():
		var k := clampf(mt / warn(), 0.0, 1.0) if float(line.v) <= 0.0 else 1.0
		if line.has("lanes"):
			var sd: Vector2 = (line.d as Vector2).orthogonal()
			var from: Vector2 = (line.a as Vector2) + (line.d as Vector2) * minf(float(line.l), maxf(0.0, float(line.s) + 130.0))      # clear of its face
			for l in line.lanes:
				if float(veins[int(l[1])][int(l[2])]) > 0.0:
					out.append({"p": from + sd * float(l[0]), "to": (line.a as Vector2) + (line.d as Vector2) * float(line.l) + sd * float(l[0]), "r": LANE_R, "k": k, "thin": true})
		else:
			out.append({"p": (line.a as Vector2) + (line.d as Vector2) * minf(float(line.l), maxf(0.0, float(line.s) + 130.0)), "to": (line.a as Vector2) + (line.d as Vector2) * float(line.l), "r": SKIM_R - 10.0, "k": k})
	for b in hits:
		out.append({"p": b.p, "r": float(b.r) - 2.0, "k": 1.0 + float(b.t) / float(b.w)})
	for r in rings:
		out.append({"p": r.p, "r": 30.0 + RING_V * float(r.t), "k": 1.0, "ring": true})
	for x in orbs:
		if float(x.z) < 70.0:
			out.append({"p": x.p, "r": 30.0, "k": 0.5, "orb": true})
	if not cage.is_empty():
		out.append({"p": cage.p, "r": cage_r(), "k": clampf(float(cage.t) / CAGE_T, 0.0, 1.0), "gap": gap_a(), "w": gap_w()})
	for a in beams:
		out.append({"p": p + Vector2.from_angle(float(a)) * 40.0, "to": p + Vector2.from_angle(float(a)) * BEAM_L, "r": 13.0, "k": clampf(mt / (warn() + 0.2), 0.0, 1.0), "beam": true, "way": turn_s})
	match st:
		"clap", "clap_late":
			if brain.told.has("near") and not brain.told.has("clap"):
				out.append({"p": p, "r": RING_R, "k": clampf(mt / (warn() * (0.92 if st == "clap" else 1.62)), 0.0, 1.0), "wait": true})
		"lash":
			if brain.told.has("near") and mt < warn() * 0.95 + 0.62:
				var a0 := away_a + turn_s * 1.9
				out.append({"p": p, "r": 205.0 if broken("tail") else 318.0, "a0": a0, "a1": away_a - turn_s * 2.2, "k": clampf(mt / (warn() * 0.95), 0.0, 1.0)})
		"nova":
			if not brain.told.has("nova"):
				out.append({"p": p, "r": 900.0, "k": clampf(mt / (1.9 + warn() * 0.5), 0.0, 1.0), "nova": true})
	return out

func draw(v):
	var none := Color(0, 0, 0, 1)
	for s in (scars if h.own != "spotted" else []):          # on the crystal ground they break it instead
		if sc.visible_at(s.p, 40.0):
			v.put("vx_gb_ray_scorch_%d" % int(s.v), s.p, float(s.a), float(s.k) * minf(1.0, 0.4 + float(s.t) * 6.0), Color(0, 0, 0.5 * clampf(1.0 - float(s.t) * 1.4, 0.0, 1.0), 1), h.top(s.p) + 0.4, s.p.y - 400.0)
	var sd := int(sc.t * 17.0)
	for z in zaps:
		var a: Vector3 = z.a
		var b: Vector3 = z.b
		var u: float = float(z.t) / float(z.life)
		if fposmod(float(z.t) * 23.0, 1.0) > 0.78 and u > 0.4:
			continue
		Body.bolt(v, a, b, int(z.sd) + int(float(z.t) * 20.0), float(z.w) * (1.0 - 0.5 * u), BLUE, maxf(a.y, b.y) + 40.0)
		v.add_light(Vector2(b.x, b.y), b.z + 26.0, 170.0 * float(z.w), HOT, 1.5 * (1.0 - u))
	for x in orbs:
		var g: float = h.ground(x.p)
		Energy.orb(v, x.p, 16.0 + 1.5 * sin(sc.t * 19.0), v.energy(BLUE, 0.1), sc.t, g + float(x.z) - 8.0, x.p.y + 4.0)
		v.add_light(x.p, g + float(x.z), 88.0, BLUE, 1.0)
	_draw_cage(v, sd)
	if not shown or o.is_empty() or not sc.visible_at(p - Vector2(0, alt()), 460.0):
		return
	o.gild = brain.glows(["left", "right", "back", "horns", "tail"])
	Body.draw(v, o)
	if line.has("lanes") and float(line.v) > 0.0:
		var d: Vector2 = line.d
		for l in line.lanes:
			var s := int(l[1])
			var k := int(l[2])
			if float(veins[s][k]) <= 0.0:
				continue
			var c: Vector2 = p + d.orthogonal() * float(l[0]) - d * 24.0
			var a := Body.vein(o, s, k, [0.62, 0.55, 0.36][k])
			Body.bolt(v, a, Vector3(c.x, c.y, h.ground(c)), sd + s * 9 + k * 3, 0.75, BLUE, maxf(c.y, a.y) + 3.0)
			v.add_light(c, h.ground(c) + 14.0, 96.0, HOT, 1.1)
	if not beams.is_empty() and mt > warn() + 0.2:
		var g: float = h.ground(p) + 7.0
		for i in range(beams.size()):
			var d := Vector2.from_angle(float(beams[i]))
			var a := p + d * 36.0
			Body.bolt(v, Body.vein(o, i % 2, i % 3, 0.45), Vector3(a.x, a.y, g), sd + i, 0.7, BLUE, a.y + 8.0)
			Energy.bolt(v, a, p + d * BEAM_L, v.energy(BLUE, 0.15), sd + i * 5, 0.9, g)
			v.add_light(p + d * 200.0, g + 10.0, 170.0, BLUE, 1.0)
			v.add_light(p + d * 420.0, g + 10.0, 170.0, BLUE, 1.0)

func _draw_cage(v, sd: int):
	if cage.is_empty():
		return
	var c: Vector2 = cage.p
	var r := cage_r()
	var ga := gap_a()
	var gw := gap_w()
	var n := 9
	var from := ga + gw
	var span := TAU - gw * 2.0
	var grown := clampf(float(cage.t) / 0.3, 0.0, 1.0)
	var was := Vector2.INF
	for i in range(n + 1):
		var a := c + Vector2.from_angle(from + span * i / n) * r
		var g: float = h.ground(a)
		Body.bolt(v, Vector3(a.x, a.y, g + 95.0 * grown), Vector3(a.x, a.y, g), sd + i * 7, 0.62, BLUE, a.y + 2.0, 0.5)
		if was != Vector2.INF:
			Energy.bolt(v, was, a, v.energy(BLUE, 0.15), sd * 3 + i, 0.55, g + 10.0)
		if i % 3 == 0:
			v.add_light(a, g + 20.0, 110.0, BLUE, 0.9)
		was = a

## Its shadow is the first you see of it.
func shade():
	if st == "none" and not shown or o.is_empty():
		return
	var up := alt()
	var ci: CanvasItem = sc.shade
	var vt: float = sc.vox.view_tan
	var lift: float = h.site_z(p) * vt
	var off := Vector2(up * 0.22, up * 0.12 - lift)
	var soft_ := 9.0 + up * (0.02 if shown else 0.02)
	var dark := clampf(0.80 - up * 0.0004, 0.64, 0.76) if shown else 0.86   # alone, it has to tell you what's up there
	var inner := Body.outline(o)
	var outer := Body.outline(o, soft_)
	var n := inner.size() / 2
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in range(n):
		for x in [outer[i], inner[i], inner[n * 2 - 1 - i], outer[n * 2 - 1 - i]]:
			pts.append(x + off)
		var e := smoothstep(0.0, 2.0, minf(i, n - 1 - i))
		cols.append_array([Color(0, 0, 0.02, 0), Color(0, 0, 0.02, dark * e), Color(0, 0, 0.02, dark * e), Color(0, 0, 0.02, 0)])
	for i in range(n - 1):
		for k in range(3):
			var a := i * 4 + k
			idx.append_array([a, a + 1, a + 5, a, a + 5, a + 4])
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), idx, pts, cols)
	var tl := _tail()
	for i in range(0, tl.size(), 2):
		var x: Array = tl[i]
		var c: Vector3 = x[0]
		sc._shadow(Vector2(c.x, c.y) + Vector2(up * 0.22, up * 0.12), 22.0 * float(x[3]) + 4.0, 0.6 if shown else 1.0)
	for x in orbs:
		sc._shadow(x.p, 16.0, 0.6)

## The ring of thunder as it runs, and the burst of its last trick.
func fx(ci: CanvasItem, vt: float):
	for r in rings:
		var l: float = 30.0 + RING_V * float(r.t)
		_front(ci, r.p - Vector2(0, h.ground(r.p) * vt), l, 0.35 + 0.6 * (1.0 - l / RING_R), 1.0)
	var u: float = sc.t - nova_t
	if u >= 0.0 and u < 0.5:
		_front(ci, p - Vector2(0, h.ground(p) * vt), 120.0 + 1700.0 * u, 1.0 - u / 0.5, 2.2)

## A front of lightning running out over the ground: a torn bright line, a
## thinner one close behind it, and light that trails off towards the middle.
func _front(ci: CanvasItem, c: Vector2, l: float, a: float, wide: float):
	for i in 5:
		var q: float = l - (6.0 + 13.0 * i) * wide
		if q > 4.0:
			ci.draw_arc(c, q, 0.0, TAU, 72, Color(BLUE, 0.20 * a * (1.0 - i / 5.0)), 14.0 * wide)
	var beat := int(sc.t * 24.0)
	for k in 2:
		var line := PackedVector2Array()
		var n := 96
		for i in n:
			var j: float = (float(hash([i, beat, k]) % 100) * 0.01 - 0.5) * (16.0 + 10.0 * k) * minf(wide, l / 220.0)
			line.append(c + Vector2.from_angle(TAU * i / n) * maxf(2.0, l + j - 16.0 * k * wide))
		line.append(line[0])
		if k == 0:
			ci.draw_polyline(line, Color(BLUE, 0.5 * a), 9.0)
		ci.draw_polyline(line, Color(0.88, 0.98, 1.0, (0.95 if k == 0 else 0.45) * a), 3.5 if k == 0 else 2.0)

## Lightning lights the whole sky.
func hud(ci: Control, _caps: Font):
	if flick > 0.02 and sc.g.settings.get("flash", true):
		ci.draw_rect(Rect2(Vector2.ZERO, ci.size), Color(0.75, 0.9, 1.0, 0.10 * flick * flick))
