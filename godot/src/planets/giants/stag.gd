extends RefCounted
## The Lantern stag, the giant of the flower meadow (planets/meadow.gd): how it lives and how it
## fights. Its body: stag_body.gd. It is the fast one: it runs at you, and what wins is where you
## stand when it does.
##   1  its spots burn. It stalks you, paws the ground, its antlers light up and it charges. A great
##      old tree behind you catches its antlers: it is stuck, and its brow is right there
##   2  its lights go out. It circles you in the dark; the flowers part where it runs, and its
##      antlers light only just before it comes. It overruns, and shows you its flank
##   3  at bay it has torn one antler off in a tree. Short wild charges, one after another; its
##      hooks only reach the side the antler is on
## In all of them it scoops earth up with its antlers and throws it, bounds at you, and sweeps its
## antlers at whoever stands close.
##
## Orders, openings and the glowing parts are learned.gd's.

const Body := preload("res://src/planets/giants/stag_body.gd")
const Learned := preload("res://src/planets/giants/learned.gd")
const S := Body.S
const HP := [5400.0, 8300.0, 9700.0]
const WARN := [1.12, 0.96, 0.84]
const OPEN := [1.0, 0.9, 0.8]
const BITE := [82.0, 142.0, 184.0]            # its biggest blow, before armour
const PACE := [610.0, 670.0, 730.0]           # flat out
const HALF := 0.6                             # health at which its lights go out
const FLEE := 0.25                            # ... and at which it runs
const PARTS := [["brow", "Brow"], ["flank", "Flank"], ["ruff", "Ruff"], ["antler", "Antler"]]
const PART := {"brow": 0.13, "flank": 0.13, "ruff": 0.08}     # of its health
const TARGETS := [["brow"], ["flank"], ["ruff"]]
const OPENS := {"stuck": 5.0, "winded": 3.6, "skid": 3.8, "stumble": 4.0, "down": 5.0}
const SEQS := [[
		{"k": "stalk", "moves": ["run", "run_late"], "end": "winded", "near": 200.0},
		{"k": "earth", "moves": ["throw", "run"], "end": "winded", "near": 160.0},
		{"k": "close", "moves": ["sweep", "leap", "run"], "end": "winded", "far": 330.0},
		{"k": "bounds", "moves": ["leap", "sweep", "run_late"], "end": "winded"}],
	[
		{"k": "out", "moves": ["dark", "dark_late"], "end": "skid"},
		{"k": "double", "moves": ["dark", "throw", "dark"], "end": "skid"},
		{"k": "near", "moves": ["sweep", "leap", "dark"], "end": "skid", "far": 330.0},
		{"k": "rain", "moves": ["throw", "leap", "dark_late"], "end": "skid"}],
	[
		{"k": "wild", "moves": ["wild", "wild", "wild"], "end": "stumble"},
		{"k": "hook", "moves": ["hook", "wild", "hook"], "end": "stumble"},
		{"k": "rage", "moves": ["wild", "leap", "hook"], "end": "stumble"},
		{"k": "scoop", "moves": ["throw", "wild", "wild"], "end": "stumble"}]]
const LANE := 54.0                            # half the width of what a charge hits
const NOSE := 0.80 * S                        # its lowered brow, ahead of its middle
const LONG := 860.0                           # how far it runs at most
const WILD := 440.0                           # ... and in its last stand
const LOCK := 0.80                            # share of the wind-up after which it no longer turns with you
const SWEEP_R := 172.0
const HOOKS := {"sweep": [-1.35, 1.35], "hook": [-0.30, 2.0]}      # how far round they reach, its left to its right
const SWING_T := 0.34
const FLY := 0.80                             # s a bound lasts
const LAND_R := 112.0
const CLOD_T := 1.0                           # s a clod is in the air
const CLOD_R := 50.0
const LOST := -1.0                            # the antler it tears off: its left
const OFF := 6.2                              # s into waking when it runs through the bait

var h                                         # giant_hunt.gd
var sc
var rng: RandomNumberGenerator
var brain: Learned
var body: Body
var hp := 1.0
var top := 1.0
var part := {}                                # key: health left
var changed := false
var st := "graze"
var move := ""                                # the attack it is in
var after := ""                               # ... or is about to begin, when it has stalked enough
var t := 0.0
var mt := 0.0                                 # s in this state
var wane := 0.0                               # s of an opening left
var wait := 0.0
var p := Vector2.ZERO                         # under the middle of it
var yaw := 0.0
var speed := 0.0
var gait := 0.0
var up := 0.0                                 # how far off the ground
var way := 1.0                                # which way round you it goes
var q := {"charge": 0.0, "rake": 0.0, "nod": 0.0, "turn": 0.0, "lit": 0.0, "spots": 1.0, "lie": 0.0, "tilt": 0.0}
var o := {}                                   # the pose, for stag_body.gd
var line := {}                                # a charge: {a, d, far}
var hop := {}                                 # a bound: {a, b}
var clods: Array = []                         # earth in the air: {a, b, t, v}
var spots: Array = []                         # what a shot can meet: [from, to (on the gun plane), part, where, radius]
var horn := {}                                # the antler it lost: {p, a}
var held: Dictionary = {}                     # the tree its antlers are in
var bitten := false
var taken := false
var flash := 0.0
var step_t := 0.0
var to := Vector2.ZERO                        # where it grazes next
var had := Vector2.INF                        # where you were, and which way you go
var away := Vector2.ZERO
var count := 0

func _init(hunt):
	h = hunt
	sc = h.sc
	rng = h.rng
	body = Body.new(sc, sc)
	brain = Learned.new(h)
	brain.aims = TARGETS
	top = h.by_tier(HP) * float(h.terms.get("weak", 1.0))
	hp = top
	for k in PART:
		part[k] = top * float(PART[k])
		if (h.terms.get("broken", []) as Array).has(k):
			part[k] = 0.0
	if h.read("rub") and not broken("brow"):
		part.brow = float(part.brow) * 0.6             # it has been scraping it raw
	p = h.lair
	to = p
	yaw = 2.6
	if bool(h.terms.get("done", false)):
		_lie_dead()
	_settle()

# ------------------------------------------------------- what the hunt asks

func frac() -> float:
	return hp / top

func broken(k: String) -> bool:
	return not horn.is_empty() if k == "antler" else float(part.get(k, 1.0)) <= 0.0

func broken_parts() -> Array:
	return PARTS.map(func(x): return x[0]).filter(func(k): return broken(k))

func pieces() -> Array:
	return PARTS.map(func(x): return {"key": x[0], "name": x[1], "gone": broken(x[0]),
		"k": clampf((frac() - FLEE) / (1.0 - FLEE), 0.0, 1.0) if x[0] == "antler" else maxf(0.0, float(part[x[0]])) / (top * float(PART[x[0]]))})

func warn() -> float:
	return h.by_tier(WARN) + (0.2 if h.read("run") else 0.0)

func bite() -> float:
	return h.by_tier(BITE)

func phase_n() -> int:
	return 2 if h.phase == "last" else 1 if changed else 0

func open() -> float:
	return 1.0 if st in OPENS else 0.3 if h.fighting() else 0.0

func ate() -> bool:
	return bitten

func fwd() -> Vector2:
	return Vector2.from_angle(yaw)

func nose() -> Vector2:
	return p + fwd() * NOSE

func marker() -> Vector2:
	return loot_at().get("p", sc.ramp_p) if st == "dead" else p

func look_at() -> Vector2:
	return p + fwd() * 30.0 - Vector2(0, 0.7 * S * sc.vox.view_tan)

## The camera steps back as you come up to it, or you would only ever see its legs.
func wide() -> float:
	return 0.85 * (1.0 - smoothstep(400.0, 560.0, (sc.player.p as Vector2).distance_to(p))) if st == "graze" else 0.0

func rising() -> float:
	return smoothstep(7.0, 8.0, t) * (1.0 - smoothstep(10.5, 12.0, t)) if h.phase == "wake" else 0.0

func blocks(x: Vector2) -> bool:
	return st in ["dead", "down"] and _along(x).distance_to(x) < 46.0

func text() -> String:
	match st:
		"dying":
			return "%s is falling" % h.terms.name
		"stuck":
			return "Its antlers are caught. Shoot its brow!"
		"skid":
			return "It ran past you. Shoot its flank!"
		"winded", "stumble":
			return "It's out of breath: shoot now!"
		"down":
			return "It's down: everything you have!"
		"run", "run_late":
			return "Its antlers are lit: it's going to run. Get a great tree behind you, and roll aside"
		"dark", "dark_late":
			return "It's out there in the dark. Watch the flowers, and wait for its antlers"
		"wild":
			return "Roll through it, and turn round at once: it comes again"
		"sweep":
			return "Get away from its antlers, or roll under them"
		"hook":
			return "It has one antler left. Get round to its other side"
		"leap":
			return "It's coming down on you. Move!"
		"throw":
			return "It's throwing earth. Don't stand where it will land"
	if h.phase == "run":
		return "It's hurt. Follow it"
	return ["It's stalking you. Put a great tree at your back", "Its lights are out. Break its flank as it runs past", "One antler left, and it's furious. Break its ruff"][phase_n()]

## Data, never drawn before the blow: what the dust fills afterwards, and the moths feel coming.
func marks() -> Array:
	var out: Array = []
	for x in clods:
		out.append({"p": x.b, "r": CLOD_R, "k": clampf(float(x.t) / CLOD_T, 0.0, 1.0), "id": "c%d" % int(x.id)})
	if not hop.is_empty() and not brain.told.has("landed"):
		out.append({"p": hop.b, "r": LAND_R, "k": clampf(mt / (_wind() + FLY), 0.0, 1.0), "id": "hop"})
	if not line.is_empty() and not brain.told.has("over"):
		var d: Vector2 = line.d
		var on := maxf(0.0, (nose() - (line.a as Vector2)).dot(d))
		out.append({"p": (line.a as Vector2) + d * on, "to": (line.a as Vector2) + d * maxf(on + 40.0, float(line.far) + NOSE), "r": LANE, "k": clampf(mt / _wind(), 0.0, 1.0)})
	if st in HOOKS and not brain.told.has("swung"):
		var a: Array = _reach()
		out.append({"p": p, "r": SWEEP_R, "a0": yaw + a[0], "a1": yaw + a[1], "k": clampf(mt / _wind(), 0.0, 1.0), "way": 1.0, "in": 0.0})
	return out

func _reach() -> Array:
	return HOOKS[st]

# ----------------------------------------------------------------- stepping

func step(dt: float, off: bool):
	t += dt
	mt += dt
	flash = maxf(0.0, flash - dt * 5.0)
	var you: Vector2 = sc.player.p
	if had != Vector2.INF and dt > 0.0:
		away = away.lerp(((you - had) / dt).limit_length(170.0), minf(1.0, dt * 8.0))
	had = you
	if st == "dead" or h.phase == "gone":
		_settle()
		_push()
		return
	if off and st != "dying":
		_calm(dt)
	elif h.phase in ["signs", "bait"]:
		_graze(dt)
	elif has_method("_st_" + st):
		call("_st_" + st, dt)
	elif st in OPENS:
		wane -= dt
		call("_op_" + st, dt)
	else:
		_next()
	_earth(dt)
	_walk(dt)
	_settle()
	_push()
	if h.fighting():
		_allies()

func _to(x: String):
	st = x
	mt = 0.0

## Towards what it means to look like: {name: value}, everything else back to rest.
func _pose(want: Dictionary, dt: float, rate := 5.0):
	for k in q:
		var rest: float = 0.0 if k != "spots" else [1.0, 0.0, 0.35][phase_n()]
		q[k] = lerpf(q[k], float(want.get(k, rest)), minf(1.0, dt * (rate if k != "spots" else 1.8)))

func _face(at: Vector2) -> float:
	return (at - p).angle()

func _turn(dt: float, a: float, rate: float):
	yaw = rotate_toward(yaw, a, rate * dt)

## It goes where its head points, like anything on four legs.
func _go(dt: float, at: Vector2, pace: float, rate := 3.2):
	var a := _face(at)
	for x in ([0.0, 0.7, -0.7, 1.4, -1.4] if way > 0.0 else [0.0, -0.7, 0.7, -1.4, 1.4]):     # round the trees
		if h.crag(p + Vector2.from_angle(a + x) * 120.0, 46.0).is_empty():
			a += x
			break
	_turn(dt, a, rate)
	var k := clampf(cos(angle_difference(yaw, a)) * 1.3, 0.2, 1.0)
	speed = move_toward(speed, pace * k, dt * (1100.0 if pace * k > speed else 1500.0))

func _halt(dt: float, hard := 1500.0):
	speed = move_toward(speed, 0.0, dt * hard)

var turned := 0.0
var torn := 0.0                               # how far it has run since petals last flew
func _walk(dt: float):
	if up <= 0.0:
		var from := p
		p = h.inside(p + fwd() * speed * dt, 74.0)
		if speed > 260.0:                              # a road through the flowers behind it, and its wind on both sides
			var hard := 0.95 if st in ["run", "run_late", "dark", "dark_late", "wild", "brake"] else 0.6
			h.flatten(from, p, 118.0, 0.24, fwd())
			h.flatten(from, p + fwd() * 20.0, 62.0, hard, fwd())
			torn += speed * dt
			if torn > 34.0:
				torn = 0.0
				h.petals_fly(p + fwd() * 40.0 + fwd().orthogonal() * rng.randf_range(-40.0, 40.0), 2, 0.9, fwd() * 120.0)
	var s := _stride()
	var long := (0.30 + 0.55 * s) / lerpf(0.62, 0.34, s) * minf(1.0, s * 5.0) * S
	var by := absf(angle_difference(turned, yaw))
	turned = yaw
	if up > 0.0:
		gait += dt * 0.35
	elif speed > 8.0:
		gait += speed * dt / maxf(long, 24.0)
	elif by > 0.002:
		gait += by * 0.5                             # it steps round on the spot
	if up <= 0.0 and speed > 40.0:
		step_t -= dt * (0.8 + speed / 210.0)
		if step_t <= 0.0:
			step_t = 1.0
			h.sound("hill_step", lerpf(-22.0, -6.0, clampf(speed / 600.0, 0.0, 1.0)) - p.distance_to(sc.player.p) / 90.0, 1.5)
			if speed > 300.0:
				h.quake(0.30, p, 420.0)
				h.burst_turf(p - fwd() * 40.0, 2, 0.6)

func _stride() -> float:
	if up > 0.0:
		return 1.0
	return maxf(clampf(speed / 600.0, 0.0, 1.0), 0.13 if absf(angle_difference(turned, yaw)) > 0.004 else 0.0)

# -------------------------------------------------------- before you wake it

## It feeds along the back of its meadow, and lifts its head when you come near.
func _graze(dt: float):
	var d: float = (sc.player.p as Vector2).distance_to(p)
	if d < 330.0:                                     # it looks at you, and moves off
		wait = maxf(wait, 0.0)
		var a := clampf(angle_difference(yaw, _face(sc.player.p)), -1.1, 1.1)
		_pose({"turn": a, "nod": -0.12}, dt, 4.0)
		if d < 230.0 and to.distance_to(p) < 60.0:
			var far: Array = [Vector2(0.18, 0.16), Vector2(0.5, 0.2), Vector2(0.82, 0.16), Vector2(0.92, 0.5), Vector2(0.08, 0.5)].map(func(x): return h.field.position + h.field.size * x)
			far.sort_custom(func(x, y): return (sc.player.p as Vector2).distance_to(x) > (sc.player.p as Vector2).distance_to(y))
			to = far[0]
		if d < 260.0 and to.distance_to(p) > 60.0:
			_go(dt, to, 210.0, 2.4)
		else:
			_halt(dt, 300.0)
		return
	if to.distance_to(p) > 40.0:
		_go(dt, to, 62.0, 1.2)
		_pose({"nod": 0.06}, dt, 2.0)
		wait = rng.randf_range(5.0, 9.0)
		return
	_halt(dt, 300.0)
	wait -= dt
	_pose({"charge": 0.55, "nod": 1.02 + 0.04 * sin(t * 2.2), "tilt": 0.35} if fmod(t, 9.0) < 6.4 else {"turn": 0.4 * sin(t * 0.5)}, dt, 2.2)
	if wait <= 0.0:
		to = h.field.position + h.field.size * Vector2(rng.randf_range(0.15, 0.85), rng.randf_range(0.12, 0.30))
		wait = 4.0

func wake(b: Dictionary):
	t = 0.0
	brain.fresh()
	_to("wake")
	bitten = str(b.key) == "shot"
	h.sound("hill_call", -4.0, 1.7)

## You shot it as it fed.
func poke(b: Dictionary, at: Vector2):
	if st != "graze" or _hit(b.p, at).is_empty():
		return
	b.life = -1.0
	h.bait_at = sc.player.p
	h.to("wake")
	h.t = h.WAKE_T - 6.5
	wake({"key": "shot"})
	t = h.WAKE_T - 6.5
	sc.g.notify("You've made it very angry. %s is coming for you" % h.terms.name, h.RED)

## It hears a rival, comes at the run, goes through the bait, and turns to you.
func _st_wake(dt: float):
	if h.phase != "wake":
		_next()
		return
	if t < 2.2 and not bitten:
		_halt(dt)
		_turn(dt, _face(h.bait_at), 2.5)
		_pose({"nod": -0.22, "lit": smoothstep(1.2, 2.2, t)}, dt)
		return
	if not bitten:
		_go(dt, h.bait_at, PACE[0], 4.0)
		_pose({"lit": 1.0, "charge": smoothstep(420.0, 200.0, p.distance_to(h.bait_at))}, dt)
		if nose().distance_to(h.bait_at) < 60.0 or p.distance_to(h.bait_at) < 90.0 or t > OFF + 3.0:
			bitten = true
			wait = t
			h.stones_fly(h.bait_at, 14, fwd() * 160.0)
			h.sound("giant_crack", -2.0)
			h.quake(0.7, h.bait_at)
		return
	if speed > 60.0 and brain.told.is_empty():
		_halt(dt, 620.0)
		_pose({"lit": 1.0}, dt)
		return
	if brain.once("name"):
		h.title()
		h.sound("hill_roar", 2.0, 1.45)
		h.quake(0.6, sc.player.p, 1200.0)
		h.gale(p, 420.0, 0.7)                       # its call bends the field
	_halt(dt)
	_turn(dt, _face(sc.player.p), 2.6)
	_pose({"nod": -0.30, "lit": 1.0, "tilt": 0.25}, dt, 4.0)

# -------------------------------------------------------------- its orders

func _next():
	line = {}
	hop = {}
	held = {}
	up = 0.0
	move = ""
	if h.phase == "run":
		_to("flee")
		return
	if h.phase == "fight" and not changed and frac() <= HALF:
		brain.stop()
		_to("break")
		return
	if h.phase == "fight" and changed and frac() <= FLEE:
		_flee()
		return
	var m: String = brain.next(SEQS[phase_n()], p.distance_to(sc.player.p), rng)
	if m.begins_with("end:"):
		_open(m.substr(4))
		return
	after = m
	if brain.si == 1:                                   # a new order: it takes its time first
		way = 1.0 if rng.randf() < 0.5 else -1.0
		wait = rng.randf_range(0.9, 1.7) if phase_n() < 2 else 0.4
		_to("stalk")
	else:
		_begin(m)

func _begin(m: String):
	brain.fresh()
	move = m
	_to(m)

## Round you, watching, never quite in front of you.
func _st_stalk(dt: float):
	var you: Vector2 = sc.player.p
	var from := p - you
	var at := you + from.normalized().rotated(0.55 * way) * (330.0 if phase_n() == 0 else 400.0)
	if h.inside(at, 80.0).distance_to(at) > 40.0:
		way = -way
	_go(dt, h.inside(at, 90.0), 170.0 if phase_n() == 0 else 330.0, 3.4)
	_pose({"turn": clampf(angle_difference(yaw, _face(you)), -1.2, 1.2), "nod": 0.10}, dt)
	if mt > wait:
		_begin(after)

## How long this move winds up.
func _wind() -> float:
	return warn() * float({"run": 1.05, "run_late": 1.65, "dark": 0.80, "dark_late": 1.25, "wild": 0.68, "sweep": 0.80, "hook": 0.72, "leap": 0.72, "throw": 0.90}.get(st, 1.0))

func _tell(lit: float):
	if lit > 0.05 and brain.once("tell"):
		h.sound("hill_snort", 2.0, 1.25)
		h.sound("ray_charge", -8.0, 1.5)

# the charge ------------------------------------------------------------

func _st_run(dt: float):
	_charge(dt, LONG)

func _st_run_late(dt: float):
	_charge(dt, LONG)

func _st_wild(dt: float):
	_charge(dt, WILD)

## It paws the ground with its antlers down and lit, turning with you, until it has made up its mind.
func _charge(dt: float, far: float):
	var w := _wind()
	if mt < w:
		_halt(dt)
		var u := mt / w
		if u < LOCK:
			_turn(dt, _face(sc.player.p), 4.2)
			line = {"a": nose(), "d": fwd(), "far": far}
		var k := smoothstep(0.0, 0.45, u)
		_tell(k)
		_pose({"charge": k, "lit": k, "rake": 1.0 if u < 0.86 and st != "wild" else 0.0, "nod": 0.06 if u < 0.86 else 0.16}, dt, 9.0)
		if st != "wild" and fmod(mt, 0.42) < dt:
			h.burst_turf(p + fwd() * 60.0, 3, 0.7)
			h.sound("hill_snort", -10.0, 1.5)
		return
	if brain.once("go"):
		line.a = nose()
		line.d = fwd()
		h.sound("hill_horn", -3.0, 1.6)
	speed = move_toward(speed, h.by_tier(PACE) * (1.0 if st != "wild" else 0.9), dt * 2600.0)
	_turn(dt, _face(sc.player.p), 0.22)                   # it leans after you, no more
	_pose({"charge": 1.0, "lit": 1.0}, dt, 9.0)
	var a := p - fwd() * 30.0
	var b := nose()
	brain.land("run", func(x): return Geometry2D.get_closest_point_to_segment(x, a, b).distance_to(x) < LANE, bite() * (1.0 if st != "wild" else 0.62), _along(sc.player.p) - fwd() * 8.0, 80.0)
	var s: Dictionary = h.crag(b, 30.0)
	if s.is_empty():
		s = h.crag(b - fwd() * 50.0, 24.0)
	if not s.is_empty():
		_catch(s)
		return
	var gone := (b - (line.a as Vector2)).dot(line.d)
	var past := (b - (sc.player.p as Vector2)).dot(line.d)
	if gone > float(line.far) or gone > 260.0 and past > 280.0 or h.inside(p + fwd() * 8.0, 74.0).distance_to(p + fwd() * 8.0) > 3.0:
		brain.once("over")
		_brake()

func _brake():
	line = {}
	_to("brake")
	h.sound("hill_snort", -4.0, 1.1)

## Its hooves plough up the field before it stands.
func _st_brake(dt: float):
	_halt(dt, 1250.0)
	_pose({"nod": -0.12, "lit": 0.2}, dt, 6.0)
	if speed > 150.0 and fmod(mt, 0.06) < dt:
		h.burst_turf(p + fwd() * 50.0, 3, 0.9)
	if speed <= 20.0 and mt > 0.35:
		_next()

## Its antlers go into the trunk. An old tree takes two of these.
func _catch(s: Dictionary):
	brain.stop()
	speed = 0.0
	line = {}
	held = s
	h.hit_crag(s, fwd())
	h.sound("sw_crash", 2.0)
	h.sound("hill_hurt", 0.0, 1.4)
	h.quake(1.3, nose(), 900.0)
	h.gale(nose(), 260.0, 0.6)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.10)
	flash = 1.0
	_wound(top * 0.012)
	_hurt("brow", top * float(PART.brow) * 0.30)
	if st in OPENS or st in ["dying", "break"]:          # that was the last of its brow, and it went down
		return
	_open("stuck")
	sc.g.notify("Its antlers are stuck in the tree" if int(s.state) < 2 else "The tree broke, and it's reeling", Color("#ffcf4a"))

# out of the dark ---------------------------------------------------------

func _st_dark(dt: float):
	_circle(dt)

func _st_dark_late(dt: float):
	_circle(dt)

## Unlit, round you at a gallop. Then it stops, its antlers come on, and it runs.
func _circle(dt: float):
	var you: Vector2 = sc.player.p
	if not brain.told.has("turned"):
		var from := p - you
		var at := you + from.normalized().rotated(0.6 * way) * 440.0
		if h.inside(at, 80.0).distance_to(at) > 120.0 and brain.once("back"):
			way = -way
		_go(dt, h.inside(at, 90.0), 470.0, 3.6)
		_pose({"nod": 0.12, "spots": 0.0}, dt, 6.0)
		if mt > (1.7 if st == "dark" else 2.5) and p.distance_to(you) > 230.0 or mt > 4.0:
			brain.once("turned")
			mt = 0.0
		return
	_charge(dt, LONG)

# close to it ---------------------------------------------------------------

func _st_sweep(dt: float):
	_swing(dt)

func _st_hook(dt: float):
	_swing(dt)

## Its head goes low and to its left, and comes all the way round.
func _swing(dt: float):
	var w := _wind()
	var a: Array = _reach()
	if mt < w:
		var u := mt / w
		if p.distance_to(sc.player.p) > SWEEP_R * 0.8 and u < 0.6:
			_go(dt, sc.player.p, 300.0, 4.0)
		else:
			_halt(dt)
			if u < LOCK:
				_turn(dt, _face(sc.player.p) - (0.45 if st == "hook" else 0.0), 3.4)
		_tell(u - 0.2)
		_pose({"charge": 1.0, "lit": smoothstep(0.1, 0.6, u), "turn": -1.15 * smoothstep(0.2, 0.8, u), "nod": 0.15}, dt, 9.0)
		return
	var v := (mt - w) / SWING_T
	_halt(dt)
	if brain.once("swing"):
		h.sound("sw_sweep", 0.0, 1.25)
	if v < 1.0:
		q.turn = lerpf(-1.15, 1.2, v)
		_pose({"charge": 1.0, "lit": 1.0, "turn": q.turn, "nod": 0.22}, dt, 9.0)
		var now := yaw + lerpf(a[0], a[1], v)
		var out := Vector2.from_angle(now)
		h.flatten(p + out * 60.0, p + out * (SWEEP_R - 16.0), 34.0, 0.85, out.orthogonal())      # it mows
		h.petals_fly(p + out * rng.randf_range(80.0, SWEEP_R), 1, 0.8, out.orthogonal() * 200.0)
		brain.land("swing", func(x): return x.distance_to(p) < SWEEP_R and absf(angle_difference(now, (x - p).angle())) < 0.42, bite() * 0.62, p, 70.0)
		return
	if brain.once("swung"):
		h.burst_turf(p + fwd() * 110.0, 8, 1.0)
	_pose({"turn": 0.6, "charge": 0.5}, dt, 5.0)
	if v > 2.1:
		_next()

## It gathers itself, and comes down where you were going.
func _st_leap(dt: float):
	var w := _wind()
	if mt < w:
		_halt(dt)
		if mt < w * LOCK:
			_turn(dt, _face(sc.player.p), 4.0)
			var b: Vector2 = sc.player.p + away * 0.45
			hop = {"a": p, "b": h.inside(p + (b - p).limit_length(520.0), 90.0)}
		_tell(mt / w - 0.1)
		_pose({"nod": 0.28 * smoothstep(0.2, 0.9, mt / w), "charge": 0.35, "lie": 0.30 * smoothstep(0.3, 0.95, mt / w), "lit": 0.55}, dt, 9.0)
		return
	var u := (mt - w) / FLY
	if u < 1.0:
		if brain.once("off"):
			hop.a = p
			speed = 0.0
			gait = 0.42
			h.sound("ray_pass", -3.0, 1.3)
			h.burst_turf(p, 8, 1.1)
			h.flatten(p, p, 70.0, 0.7)
		p = (hop.a as Vector2).lerp(hop.b, u)
		if (hop.b as Vector2).distance_to(hop.a) > 30.0:
			_turn(dt, ((hop.b as Vector2) - (hop.a as Vector2)).angle(), 6.0)
		up = maxf(0.5, 105.0 * 4.0 * u * (1.0 - u))
		_pose({"lit": 0.7, "nod": -0.05}, dt, 9.0)
		return
	if brain.once("landed"):
		up = 0.0
		var c: Vector2 = hop.b
		brain.land("land", func(x): return x.distance_to(c) < LAND_R, bite() * 0.72, c, 60.0)
		h.quake(1.0, c, 700.0)
		h.sound("hill_crash", -2.0, 1.35)
		h.burst_turf(c, 22, 1.5)
		h.flatten(c, c, LAND_R, 0.95)
		h.gale(c, 300.0, 0.8)
		h.petals_fly(c, 14, 1.4)
		_scar(c, 74.0)
	_pose({"lie": 0.22 if mt < w + FLY + 0.18 else 0.0, "nod": 0.12}, dt, 12.0)
	if u > 1.0 + 0.45 / FLY:
		_next()

## Antlers into the ground, and a load of earth and flowers goes up over you.
func _st_throw(dt: float):
	var w := _wind()
	_halt(dt)
	if mt < w:
		var u := mt / w
		_turn(dt, _face(sc.player.p), 2.4)
		_tell(u - 0.1)
		_pose({"charge": 1.0, "nod": 0.75 * smoothstep(0.1, 0.55, u), "tilt": 0.3 * smoothstep(0.1, 0.55, u), "lit": 0.6 * u}, dt, 8.0)
		if u > 0.4 and fmod(mt, 0.16) < dt:
			h.burst_turf(nose(), 3, 0.7)
		return
	if brain.once("toss"):
		var you: Vector2 = sc.player.p + away * 0.6
		var out := (you - p).normalized()
		var n := 5 if h.tier() >= 4 else 4
		for i in range(n):
			var k := i - (n - 1) * 0.5
			var b := you + out.orthogonal() * k * 96.0 + out * (rng.randf_range(-24.0, 24.0) + (40.0 if i % 2 else -20.0))
			count += 1
			clods.append({"a": nose(), "b": h.inside(b, 20.0), "t": -0.05 * absf(k), "v": i, "id": count})
		h.burst_turf(nose(), 16, 1.6)
		h.flatten(nose(), nose(), 58.0, 0.9)
		h.petals_fly(nose(), 8, 1.2, out * 120.0)
		h.sound("giant_sand", 0.0, 1.2)
		h.sound("sw_sweep", -2.0, 0.9)
		_scar(nose(), 46.0)
	_pose({"nod": -0.45, "tilt": 0.35, "lit": 0.3}, dt, 14.0)
	if mt > w + 0.7:
		_next()

func _earth(dt: float):
	for x in clods:
		x.t = float(x.t) + dt
		if float(x.t) >= CLOD_T:
			var c: Vector2 = x.b
			brain.land("clod%d" % int(x.id), func(y): return y.distance_to(c) < CLOD_R, bite() * 0.42, c, 24.0)
			h.burst_turf(c, 7, 0.9)
			h.flatten(c, c, CLOD_R + 6.0, 0.8)
			h.petals_fly(c, 3, 1.0)
			h.quake(0.3, c, 260.0)
			h.sound("giant_stone", -7.0, 1.1)
	clods = clods.filter(func(x): return float(x.t) < CLOD_T)

func _scar(c: Vector2, r: float):
	if h.bed != null:
		h.bed.leave(h.SandBed.HOLE, c, Vector2(r, r * 0.8), 5.0, 5.0, 14.0)

# --------------------------------------------------------------- openings

func _open(k: String):
	if sc.spare_mags() <= 0 and int(sc.player.ammo) < int(sc.stats().mag) / 2:
		brain.mags()
	brain.fresh()
	wane = brain.long(float(OPENS[k]) * h.by_tier(OPEN) * (1.25 if k == "stuck" and h.read("tree") else 0.7 if k == "stuck" and not held.is_empty() and int(held.state) >= 2 else 1.0))
	h.sound("hill_groan", -4.0, 1.5)
	_to(k)
	move = ""

## All that glowed is broken: its legs go, wherever it is.
func topple():
	if st in OPENS:
		wane = brain.long(wane)
	elif up <= 0.0 and not st in ["wake", "graze", "break", "flee", "bay", "rise", "dying", "dead"]:
		brain.stop()
		line = {}
		hop = {}
		h.sound("hill_hurt", 2.0, 1.4)
		_open("down")

func _done():
	if wane <= 0.0:
		_next()

## It hauls, and shakes the whole tree, and blossom comes down.
func _op_stuck(dt: float):
	_halt(dt)
	var pull := maxf(0.0, sin(mt * 5.2))
	_pose({"charge": 1.0, "nod": 0.10 - 0.16 * pull, "turn": 0.22 * sin(mt * 7.0), "lit": 0.55 + 0.4 * pull, "lie": 0.10 * pull}, dt, 12.0)
	if not held.is_empty() and int(held.state) < 2:
		held.shake = maxf(float(held.shake), 0.45 * pull)
		if pull > 0.9 and fmod(mt, 0.3) < dt:
			h.stones_fly(held.p, 3)
			h.sound("sw_creak", -8.0, 1.2)
	if wane <= 0.0:
		h.stones_fly(nose(), 10, -fwd() * 80.0)
		h.sound("giant_crack", -4.0, 1.2)
	_done()

func _op_winded(dt: float):
	_halt(dt, 500.0)
	_pose({"nod": 0.34 + 0.07 * sin(mt * 6.0), "charge": 0.35, "lit": 0.12}, dt, 4.0)
	_done()

## It slides round broadside, its flank to you.
func _op_skid(dt: float):
	_halt(dt, 700.0)
	var a := _face(sc.player.p) + PI * 0.5
	if absf(angle_difference(yaw, a)) > PI * 0.5:
		a += PI
	if mt < 0.9:
		_turn(dt, a, 3.4)
	_pose({"nod": 0.30 + 0.07 * sin(mt * 6.0), "lit": 0.10, "spots": 0.5, "turn": 0.25 * sin(mt * 1.4)}, dt, 4.0)
	_done()

func _op_stumble(dt: float):
	_halt(dt, 500.0)
	_pose({"lie": 0.32 + 0.05 * sin(mt * 5.0), "nod": 0.42 + 0.08 * sin(mt * 5.6), "lit": 0.10}, dt, 5.0)
	_done()

func _op_down(dt: float):
	_halt(dt, 900.0)
	if mt > 0.22 and brain.once("thud"):
		h.quake(1.0, p, 800.0)
		h.sound("hill_crash", 0.0, 1.2)
		h.burst_turf(p, 20, 1.4)
		_flop()
	_pose({"lie": 1.0, "nod": 0.45 + 0.10 * sin(mt * 4.0), "turn": 0.4 * sin(mt * 1.7), "lit": 0.05}, dt, 8.0)
	if wane <= 0.0:
		_to("rise")

## All of it comes down on its side.
func _flop():
	h.flatten(p - fwd() * 0.45 * S, p + fwd() * 0.5 * S, 74.0, 0.95)
	h.gale(p, 320.0, 0.8)
	h.petals_fly(p, 12, 1.4)

func _st_rise(dt: float):
	_halt(dt)
	_pose({"nod": -0.2}, dt, 6.0)
	if mt > 0.8:
		_next()

func _calm(dt: float):
	up = 0.0
	line = {}
	hop = {}
	_halt(dt)
	_pose({}, dt, 3.0)

# ------------------------------------------------- it turns, it runs, it ends

## Its lights go out.
func _st_break(dt: float):
	_halt(dt)
	_turn(dt, _face(sc.player.p), 2.0)
	if mt < 1.3:
		q.spots = 1.0
		_pose({"nod": -0.34, "tilt": 0.35, "lit": 1.0, "spots": 1.0}, dt, 6.0)
	else:
		_pose({"nod": 0.05, "spots": 0.0}, dt, 6.0)
	if brain.once("cry"):
		h.sound("hill_roar", 4.0, 1.4)
		h.quake(0.9, sc.player.p, 1200.0)
		h.gale(p, 420.0, 0.7)
	if mt > 1.3 and brain.once("out"):
		h.sound("ray_breath", 0.0, 0.8)
		sc.g.notify("Its lights are out", h.RED)
	if mt > 2.5:
		changed = true
		brain.mags()
		brain.stop()
		brain.recent = []
		_next()

func _flee():
	brain.stop()
	h.fled("run")
	_to("flee")
	h.sound("hill_hurt", 2.0, 1.4)
	sc.g.notify("It's hurt, and running for the old trees", Color("#ffcf4a"))

func _st_flee(dt: float):
	_go(dt, h.lair, 430.0, 3.0)
	_pose({"spots": 0.5, "nod": 0.15}, dt)
	if p.distance_to(h.lair) < 60.0 and mt > 2.0 or mt > 7.0:
		if (sc.player.p as Vector2).distance_to(p) < 560.0 or mt > 12.0:
			h.to("last")
			brain.mags()
			brain.fresh()
			_to("bay")
		else:
			_halt(dt)

## Blind with anger it goes for the nearest thing that stands, and leaves half its pride in it.
func _st_bay(dt: float):
	if not brain.told.has("torn"):
		_halt(dt)
		q.lit = 0.5 + 0.5 * sin(mt * 23.0)
		_pose({"charge": 1.0, "turn": 1.0 * sin(mt * 6.0), "lit": q.lit, "nod": 0.1}, dt, 12.0)
		if mt > 1.3:
			brain.once("torn")
			_tear()
		return
	_turn(dt, _face(sc.player.p), 2.6)
	_pose({"nod": -0.32, "tilt": 0.35, "lit": 1.0}, dt, 6.0)
	if mt > 2.0 and brain.once("cry"):
		h.sound("hill_roar", 4.0, 1.55)
		h.quake(0.9, sc.player.p, 900.0)
		h.gale(p, 420.0, 0.7)
	if mt > 3.0:
		brain.stop()
		brain.recent = []
		_next()

func _tear():
	if horn.is_empty():
		var c := p + fwd().rotated(-1.1) * 150.0
		horn = {"p": sc.clear_spot(c), "a": yaw - 0.8, "u": 0.0}
		sc.g.giants.on_break(h.terms, "antler")
	h.sound("sw_snap", 4.0)
	h.sound("hill_hurt", 2.0, 1.5)
	h.quake(1.0, p, 900.0)
	h.stones_fly(p + fwd() * 60.0, 14, fwd().rotated(-1.1) * 120.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	flash = 1.0
	sc.g.notify("It has torn off one of its antlers. Stay on that side of it", Color("#ffcf4a"))

func _die():
	hp = 0.0
	brain.stop()
	line = {}
	hop = {}
	clods = []
	up = 0.0
	_to("dying")
	h.sound("hill_death", 3.0, 1.4)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.2)

## Its light comes back once, all of it, and then goes out for good.
func _st_dying(dt: float):
	_halt(dt, 700.0)
	if mt < 1.8:
		_pose({"nod": -0.30, "tilt": 0.3, "lit": 1.0, "spots": 1.0}, dt, 4.0)
		return
	if brain.once("thud"):
		h.quake(1.0, p, 900.0)
		h.sound("hill_crash", 0.0, 1.2)
		h.burst_turf(p, 24, 1.5)
		_flop()
	_pose(_laid(), dt, 2.6)
	if mt > 5.0:
		_lie_dead()
		h.killed()

func _laid() -> Dictionary:
	return {"lie": 1.0, "charge": 1.0, "nod": 0.80, "tilt": 0.75, "turn": 0.5, "lit": 0.0, "spots": 0.12}

func _lie_dead():
	_to("dead")
	taken = bool(h.terms.get("taken", false))
	if h.terms.has("lie"):
		var l: Array = h.terms.lie
		p = Vector2(float(l[0]), float(l[1]))
		yaw = float(l[2])
		if (h.terms.get("broken", []) as Array).has("antler"):
			horn = {"p": p + Vector2.from_angle(yaw - 1.1) * 150.0, "a": yaw - 0.8, "u": 1.0}
	else:
		h.terms.broken = broken_parts()
		h.terms.lie = [p.x, p.y, yaw]
	hp = 0.0
	speed = 0.0
	turned = yaw
	q.merge(_laid(), true)

func loot_at() -> Dictionary:
	if st != "dead" or taken:
		return {}
	return {"p": sc.clear_spot(p + Vector2(0, 62))}

func loot() -> Array:
	taken = true
	h.terms.taken = true
	return sc.g.giants.loot(h.terms)

## You are back on your feet at the camp: this part of the fight again, what you broke stays broken.
func again():
	clods = []
	line = {}
	hop = {}
	up = 0.0
	hp = maxf(hp, top * (FLEE if h.phase == "last" else HALF if changed else 1.0))
	brain.again()
	speed = 0.0
	p = h.lair if h.phase == "last" else h.inside(h.camp + Vector2(0, -620.0), 110.0)
	yaw = _face(sc.player.p)
	_to("rise")

# ------------------------------------------------------------------ hitting

func _settle():
	turned = yaw if up > 0.0 else turned
	var g: float = h.ground(p)
	var j := _stride()
	o = {"at": Vector3(p.x, p.y, g + up), "yaw": yaw, "gait": gait, "stride": j, "up": up, "flash": flash}
	o.merge(q)
	if not horn.is_empty():
		o.lost = LOST
	spots = []
	if h.phase == "gone":
		return
	var m := Body.pose(o)
	var body_at := func(x: float, z: float) -> Vector3: return Body.world(o, Vector3(x, 0, z - 0.43 * float(q.lie)))
	var head: Vector3 = Body.world(o, m.poll)
	_spot(head, head + (Vector3(fwd().x, fwd().y, -0.5)) * 24.0, "brow", 36.0)
	for z in [0.78, 0.45, 0.18]:                              # its trunk, and its legs below: they count as what stands over them
		_spot(body_at.call(0.10, z), body_at.call(0.36, z), "ruff", 34.0)
		_spot(body_at.call(-0.42, z), body_at.call(0.06, z), "flank", 34.0)

func _spot(a: Vector3, b: Vector3, key: String, r: float):
	var gz: float = h.ground(p)
	var flat := func(v: Vector3) -> Vector2: return Vector2(v.x, v.y - maxf(0.0, v.z - gz - sc.GUN_H) * sc.vox.view_tan)
	spots.append([flat.call(a), flat.call(b), key, (a + b) * 0.5, r])

## Which part a round from a to b meets first.
func _hit(a: Vector2, b: Vector2, skip := []) -> Array:
	var best := INF
	var at: Array = []
	for x in spots:
		if skip.has(x[2]):
			continue
		var c := Geometry2D.get_closest_points_between_segments(a, b, x[0], x[1])
		if c[0].distance_to(c[1]) < float(x[4]):
			var d := c[0].distance_to(a) - (30.0 if brain.left().has(x[2]) else 0.0)
			if d < best:
				best = d
				at = x + [c[0]]
	return at

func on_line(a: Vector2, b: Vector2) -> bool:
	return not _hit(a, b).is_empty()

## How much of a round gets through there.
func soft(key: String) -> float:
	if h.phase == "wake" or st in ["break", "flee", "bay", "dying"]:
		return 0.05
	if not st in OPENS:
		return 0.34
	return 1.35 if st == "stuck" and key == "brow" or st == "skid" and key == "flank" else 1.15 if broken(key) else 1.0

func shot(b: Dictionary, at: Vector2):
	var x := _hit(b.p, at, b.get("wild", []))
	if x.is_empty():
		return
	var dir: Vector2 = (b.v as Vector2).normalized()
	var k := _strike(x[2], float(b.dmg) * (brain.bonus() if bool(b.get("player", true)) else 1.0))
	if k > 0.3:
		sc.acts.splash(x[5] - dir * 8.0, dir.angle(), sc.GUN_H)
	sc.acts.chips(x[5] - dir * 12.0, -dir, 2, sc.GUN_H, "vx_gb_stag_chip_3", 0.6)
	if int(b.get("pierce", 0)) > 0:
		b.pierce = int(b.pierce) - 1
		b.wild = b.get("wild", []) + [x[2]]
	else:
		b.life = -1.0

func _strike(key: String, dmg: float) -> float:
	var k: float = brain.worth(key, soft(key))
	if k > 0.4:
		sc.feel.mark("hit")
	flash = maxf(flash, 0.30 if k > 0.6 else 0.12)
	if not st in ["dying", "dead"]:
		_hurt(key, dmg * k)
	_wound(dmg * k)
	return k

func _hurt(key: String, dmg: float):
	if k_open(key):
		part[key] = float(part[key]) - dmg
		if broken(key):
			_break(key)

## Whether that part can be broken now: each stage has its own.
func k_open(key: String) -> bool:
	return part.has(key) and not broken(key) and brain.left().has(key)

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
	h.sound("giant_crack", 1.0, 1.2)
	h.sound("hill_hurt", 1.0, 1.5)
	h.quake(0.8, sc.player.p)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	flash = 1.0
	h.stones_fly(nose() if key == "brow" else p, 14)
	sc.g.notify(str({"brow": "Its brow is split", "flank": "Its flank is torn open", "ruff": "You've cut through its ruff"}[key]), Color("#ffcf4a"))
	sc.g.giants.on_break(h.terms, key)

func swing(r: float, arc: float, dmg: float) -> bool:
	var best := INF
	var key := ""
	for x in spots:
		var c := Geometry2D.get_closest_point_to_segment(sc.player.p, _ground(x[0], x[3]), _ground(x[1], x[3]))
		var d := c - (sc.player.p as Vector2)
		var l := d.length() - (20.0 if brain.left().has(x[2]) else 0.0)
		if d.length() < r + float(x[4]) and l < best and absf(angle_difference(sc.aim.angle(), d.angle())) < arc + 0.4:
			best = l
			key = x[2]
	if key != "":
		_strike(key, dmg * brain.bonus())
	return key != ""

## A place in its picture, back down on the ground under it.
func _ground(a: Vector2, at: Vector3) -> Vector2:
	return a + Vector2(0, maxf(0.0, at.z - h.ground(p) - sc.GUN_H) * sc.vox.view_tan)

func blast(at: Vector2, r: float, dmg: float):
	var best := {}
	for x in spots:
		var d := Geometry2D.get_closest_point_to_segment(at, _ground(x[0], x[3]), _ground(x[1], x[3])).distance_to(at)
		if d < r + float(x[4]) * 0.7:
			best[x[2]] = minf(d, float(best.get(x[2], INF)))
	for k in best:
		_strike(k, dmg * (1.0 - 0.5 * clampf(float(best[k]) / (r + 30.0), 0.0, 1.0)) * (0.9 if best.size() < 3 else 0.6))

func _allies():
	if spots.is_empty():
		return
	for a in sc.allies:
		if a.down or sc.t < float(a.get("giant_t", 0.0)):
			continue
		var x: Array = spots[rng.randi() % spots.size()]
		var d: Vector2 = ((x[0] as Vector2) + (x[1] as Vector2)) * 0.5 - (a.p as Vector2)
		if d.length() < 460.0:
			a.giant_t = sc.t + rng.randf_range(0.25, 0.5)
			a.face = d.angle()
			sc.bullets.append({"p": a.p + d.normalized() * 14.0, "o": a.p, "v": d.normalized() * 1100.0, "dmg": 9.0, "player": true, "from": a.p, "life": 0.5, "life0": 0.5, "col": Color("#ffd27a"), "shot": "tracer", "gun": ""})

## The nearest place under its body.
func _along(x: Vector2) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(x, p - fwd() * 0.40 * S, p + fwd() * 0.36 * S)

func _push():
	if up > 20.0 or h.phase == "gone":
		return
	for who in [sc.player] + sc.allies:
		if who.has("down") and bool(who.down) or float(who.get("roll", 0.0)) > 0.0:
			continue
		var c := _along(who.p)
		var d: Vector2 = who.p - c
		if d.length() < 30.0:
			who.p = sc._move(who.p, ((d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * (30.0 - d.length())).limit_length(9.0), 5.0)

# ----------------------------------------------------------------- drawing

func draw(v):
	if not horn.is_empty() and sc.visible_at(horn.p, 200.0):
		horn.u = minf(1.0, float(horn.get("u", 1.0)) + 0.03)
		v.put("vx_gb_stag_horn_out", horn.p, float(horn.a), 1.0, Color(0, 0, 0, 1), h.ground(horn.p) + 90.0 * (1.0 - float(horn.u) * float(horn.u)), horn.p.y)
	for x in clods:
		var u := clampf(float(x.t) / CLOD_T, 0.0, 1.0)
		var at: Vector2 = (x.a as Vector2).lerp(x.b, u)
		var z: float = h.ground(at) + lerpf(60.0, 0.0, u) + 190.0 * 4.0 * u * (1.0 - u)
		v.put("vx_gb_stag_clod_%d" % (int(x.v) % 2), at, float(x.v) * 1.7 + 5.0 * u, 1.0, Color(0, 0, 0, 1), z, at.y + 10.0)
	var on: bool = h.phase != "gone" and sc.visible_at(p - Vector2(0, 90), 330.0)
	body.rest(not on)
	if not on:
		return
	o.gold = brain.glows(["brow", "flank", "ruff"]) if q.spots > 0.1 or q.lit > 0.1 or st in OPENS else {}      # in the dark you see nothing of it burn
	body.o = o
	body.draw(v)

func shade():
	if h.phase == "gone":
		return
	for x in [-0.34, 0.0, 0.30]:
		sc._shadow(p + fwd() * x * S + Vector2(up * 0.24, up * 0.14), 56.0 - 0.1 * up, 0.62)
	for x in clods:
		sc._shadow((x.a as Vector2).lerp(x.b, clampf(float(x.t) / CLOD_T, 0.0, 1.0)), 22.0, 0.6)
