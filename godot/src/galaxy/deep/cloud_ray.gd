extends RefCounted
## The Storm cloud ray: a thunderhead with a face, as wide as half the eye of
## the storm it keeps (eye.gd). deep/deep.gd has the ship, the place and your
## tries; planets/giants/ray_body.gd draws it, the same that poses its cousins on
## the ground. Positions count from the middle of the eye, world units; heights
## from your plane. It flies under you, so it never hides you, and what of it
## comes up through your plane is what hits you. It asks the same of the engine
## as moon_worm.gd.
##
##   curtain  its veil stands up behind it, alight from end to end, and it flies
##            under you: through the middle, over its tails, or over a wing that
##            has gone out
##   gust     cracks its veil like a sheet: the wind takes you to where the
##            lightning falls
##   clap     a ring of thunder: dash through it
##   whip     its three ribbons come up and strike side by side: be between them
##   bolts    lightning where you are going, to a beat
##   rise     sinks, and comes up under you. Then it lies there
##   knife    goes out of sight and comes through on its side, thin and quick
##   wheel    hangs in the middle with lightning standing out of it, and turns
##
## What glows, stage by stage: both wings, its ribbons, its heart.
##
## The veil is cloth. _sway() gives it weight (it trails in a turn, hangs when
## the beast climbs, streams up when it sinks), voxel.gdshader ripples it.

const Ray := preload("res://src/planets/giants/ray_body.gd")
const Foot := preload("res://src/planets/giants/storm_ray.gd")
const Energy := preload("res://src/art/energy.gd")
const Eye := preload("res://src/galaxy/deep/eye.gd")
const Goals := preload("res://src/galaxy/deep/goals.gd")

const NAME := "THE STORM CLOUD RAY"
const WIRE := Color(0.42, 0.86, 1.0)
const GOLD := Color(1.0, 0.68, 0.22)
const COL := WIRE
const DEATH := ["THE STORM CLOUD RAY IS DEAD", "The rain stops, all at once"]
const RISE := [[], ["ITS WINGS ARE FAILING", "It hides in the storm now. Watch for the light in the wall"], ["ITS HEART IS OPEN", "The storm is all it has left"]]
const WAY_IN := "Follow the clear air in. Wait for the lightning to pass"
const BLOWS := {}
const AGAIN := ["Its veil is open in the middle. Go over its tails", "Fly into the wind and not with it", "After it comes up under you it lies still. Save your missiles for that"]
const HINTS := {
	"curtain": "Its veil is up and alight: slip over its tails, where it's open",
	"gust": "Fly into the wind! Lightning falls where it blows you",
	"clap": "Thunder: dash through the ring",
	"whip": "Its ribbons strike straight at you: get between them",
	"bolts": "Keep moving, and change your line on the beat",
	"rise": "Light swelling in the cloud: it comes up there",
	"knife": "It's in the wall. Watch where it flickers, and get off that line",
	"wheel": "Go round with the lightning. It turns back once",
}

const LOW := Eye.LOW
const BIG := 1.7                  # its size, to the one on the ground
const U := Ray.VOX * BIG          # world units in a voxel of it
const REACH := 40.0               # half as wide as a ribbon's blow
const EDGE_T := 2.0
const EDGE_K := 1.35
const CRUISE := -125.0
const DOWN := -520.0
const SIGHT := 0.62               # (leviathan.gd)
const PHASES := [1.0, 0.66, 0.33]
const LEFT := 0
const RIGHT := 1
const TAIL := 2
const HEART := 3
const CLUSTERS := [0, 1, 2, 3]
const SHARE := [0.14, 0.14, 0.17, 0.30]        # what each holds, of all it has
const SETS := [[LEFT, RIGHT], [TAIL], [HEART]]
const BURST := 0.02
const SHUT := 0.45                # what a shot is worth while it is not open ...
const OPEN := 1.6                 # ... and while it is
const HEM := [74.0, 372.0]        # its veil when it stands: from there to there out from the middle
const HEM_BACK := 170.0
const WIND := 235.0
const RING_V := 640.0
const SEQS := [
	[["curtain", "clap", "rise"], ["gust", "whip", "rise"], ["bolts", "curtain", "rise"], ["whip", "clap", "rise"]],
	[["knife", "curtain", "rise"], ["gust", "bolts", "rise"], ["whip", "knife", "rest"], ["curtain", "gust", "rest"]],
	[["wheel", "rest"], ["knife", "curtain", "wheel", "rest"], ["gust", "clap", "rise"], ["bolts", "wheel", "rest"]],
]
const POSES := {
	"glide": {"alt": CRUISE},
	"fast": {"lift": 0.10, "curl": 0.12, "sweep": -30.0, "amp": 0.12, "pitch": -0.05, "alt": CRUISE, "tlift": 0.03, "twave": 0.3},
	"hover": {"lift": 0.14, "curl": 0.34, "amp": 0.46, "pitch": 0.10, "tlift": -0.1, "alt": -105.0},
	"spread": {"lift": 0.03, "curl": 0.04, "sweep": 2.0, "amp": 0.07, "alt": -95.0, "charge": 0.8, "tlift": 0.05, "twave": 0.25},
	"up": {"lift": 0.75, "curl": 0.55, "sweep": 8.0, "amp": 0.0, "pitch": 0.24, "alt": -90.0},
	"clap": {"lift": -0.40, "curl": -0.50, "sweep": -14.0, "amp": 0.0, "pitch": -0.08, "alt": -120.0, "tlift": 0.2},
	"sink": {"lift": 0.35, "curl": 0.5, "sweep": -30.0, "amp": 0.05, "pitch": -0.5, "alt": DOWN, "tlift": -0.4},
	"leap": {"lift": 0.55, "curl": 0.75, "sweep": -26.0, "amp": 0.0, "pitch": 0.95, "alt": 70.0, "tlift": 0.1, "charge": 1.0},
	"spent": {"lift": -0.03, "curl": 0.06, "sweep": -8.0, "amp": 0.34, "pitch": 0.08, "alt": -75.0, "tlift": 0.0, "twave": 0.25},
	"wheel": {"lift": 0.20, "curl": 0.1, "amp": 0.06, "alt": -100.0, "charge": 1.0, "tlift": 0.05},
}

var d                             # deep.gd
var g
var h                             # eye.gd
var rng := RandomNumberGenerator.new()
var goals: Goals
var t := 0.0
var stage := "tunnel"             # tunnel, fight, dying, dead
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
var edge := 0.0
var told := {}
var hinted := {}
var trace: Array = []
var lit := 1.0
# how it flies
var at := Vector2(0, -2400)
var vel := Vector2.ZERO
var yaw := PI * 0.5
var yaw_v := 0.0
var beat := 0.0
var q := {}                       # its springs: {key: [now, speed]} (storm_ray.gd SPRING)
var want := {}
var brisk := 1.0
var turn_s := 1.0
var veil := [8.0, 0.0, 0.0, 0.0]  # ray_body.gd: ripple, its time, aside, up
var veil_v := [0.0, 0.0]
var hang := 0.0                   # how far up it holds the veil itself
var snap := 0.0                   # it has just cracked it
var lash := 0.0                   # how much of its ribbons is held at `aims`
var aims: Array = []
var o := {}                       # the pose, for ray_body.gd
# what it throws
var way := Vector2.RIGHT
var base := Vector2.ZERO
var lane: Array = []              # [from, to, 0..1]
var lanes: Array = []             # ... all of them
var marks: Array = []             # {p, r, t, of}
var rings: Array = []             # {o, r, id}
var spokes: Array = []            # [angle, 0..1, burning]
var bolts: Array = []             # {a, b, t, of, w}
var flares: Array = []            # {p, r, c, k, t, of}
var sparks: Array = []            # its lightning for show, which hurts nobody: {a, b, t, w}, places on it in arcs {a: [side, vein, how far], b}
var sheet: Array = []             # the cloud lit up from inside: {p, r, k, t, of}
var next_spark := 0.0
var next_fork := 0.8
var next_sheet := 0.3
var show_rng := RandomNumberGenerator.new()    # (its own, so what is only for show never changes the fight)
var puffs: Array = []             # {p, v, r, t}
var gates: Array = []
var glow := Vector3.ZERO          # the light that swells before it comes up
var by := 0                       # how often it has gone by under you on the way in

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 40417
	for k in Foot.REST:
		q[k] = [float(Foot.REST[k]), 0.0]
	pose("glide")
	q.alt[0] = DOWN
	size_up(d.tier)
	for i in range(h.d.gates.size()):
		var x: Array = h.d.gates[i]
		gates.append({"a": Vector2(x[0], x[1]), "b": Vector2(x[2], x[3]), "t0": i * 0.77, "of": 3.0})
	_settle()

func size_up(tier: int):
	var dps: float = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 90.0 * sqrt(dps * normal)                       # (it is under you all the time, so it is hit more than the others)
	hp = top
	goals = Goals.new(self, SETS, "rise")
	pools = SHARE.map(func(x): return top * float(x))

# ----------------------------------------------- what the engine asks of it

func spots() -> int:
	return CLUSTERS.size()

## How many of them still hold.
func left() -> int:
	return pools.filter(func(x): return float(x) > 0.0).size()

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_name(i: int) -> String:
	return ["LEFT WING", "RIGHT WING", "RIBBONS", "HEART"][i]

func spot_left(i: int) -> float:
	return clampf(float(pools[i]) / maxf(1.0, top * float(SHARE[i])), 0.0, 1.0)

func spot_hit(i: int, amt: float):
	shot(i, amt)

func dots() -> Array:
	return range(CLUSTERS.size()).map(func(i): return spot_left(i))

func on_way() -> bool:
	return stage == "tunnel"

func tender(k: int) -> bool:
	return k >= 0

func blocks(_q: Vector2) -> bool:
	return false

func back_at() -> Vector2:
	return Vector2(-420, 260)

func door() -> Vector2:
	return Vector2.INF if stage == "tunnel" else Vector2(-880, 262)

func gone_out(m: Vector2) -> bool:
	return stage == "tunnel" and m.x < -3640.0

func bright() -> float:
	return 1.25 if stage == "dead" else 1.0 - 0.10 * p

func eye() -> Vector2:
	return at if stage == "fight" and height() > LOW else Vector2.INF

func frac() -> float:
	return clampf(hp / maxf(top, 1.0), 0.0, 1.0)

func height() -> float:
	return float(q.alt[0])

func me() -> Vector2:
	return (g.S.player as Vector2) - h.at

static func v3(x: Vector2, z := 0.0) -> Vector3:
	return Vector3(x.x, x.y, z)

static func v2(x: Vector3) -> Vector2:
	return Vector2(x.x, x.y)

static func seen(x: Vector3) -> Vector2:
	return Vector2(x.x, x.y - x.z * SIGHT)

func once(k: String) -> bool:
	if told.has(k):
		return false
	told[k] = true
	return true

func dead_wing(s: float) -> bool:
	return float(pools[LEFT if s < 0.0 else RIGHT]) <= 0.0

# ---------------------------------------------------------------- each step

func step(dt: float):
	t += dt
	flash = maxf(0.0, flash - dt * 5.0)
	edge = maxf(0.0, edge - dt)
	glow.z = maxf(0.0, glow.z - dt * 2.5)
	brisk = 1.0
	match stage:
		"tunnel":
			_tunnel(dt)
		"fight":
			_fight(dt)
		"dying":
			_dying(dt)
	if d.w != self:
		return                      # (out already: tests have no dark)
	h.wild = lerpf(h.wild, [0.25, 0.6, 1.0][p] if stage == "fight" else 0.4 if stage == "tunnel" else 0.0, dt * 0.5)
	h.hole = lerpf(h.hole, [0.55, 0.7, 1.0][p], dt * 0.5)
	_ease(dt)
	_sway(dt)
	_marks(dt)
	_rings(dt)
	_drift(dt)
	_settle()
	_crackle(dt)
	_targets()

func pose(n: String, over := {}):
	want = (Foot.REST as Dictionary).duplicate()
	want.merge(POSES[n], true)
	want.merge(over, true)

func _kick(k: String, v: float):
	q[k][1] = float(q[k][1]) + v

func _ease(dt: float):
	var roll: float = float(want.roll) - clampf(yaw_v * 0.46, -0.75, 0.75)
	var turn: float = float(want.tturn) - clampf(yaw_v * 0.55, -1.0, 1.0)
	var n := ceili(dt / 0.02)
	var s := dt / maxi(1, n)
	for k in q:
		var w: float = float(Foot.SPRING[k][0]) * brisk
		var z: float = Foot.SPRING[k][1]
		var to: float = roll if k == "roll" else turn if k == "tturn" else float(want[k])
		for i in range(n):
			q[k][1] = float(q[k][1]) + (w * w * (to - float(q[k][0])) - 2.0 * z * w * float(q[k][1])) * s
			q[k][0] = float(q[k][0]) + float(q[k][1]) * s
	q.charge[0] = clampf(float(q.charge[0]), 0.0, 1.0)
	beat += dt * (3.6 if float(want.amp) > 0.3 else 2.4)

## What the veil does of itself: two springs, for how it swings aside and up.
func _sway(dt: float):
	snap = maxf(0.0, snap - dt * 1.5)
	var fast := vel.length()
	var full := clampf(8.0 + fast * 0.005 + absf(float(q.alt[1])) * 0.012 + 9.0 * snap, 6.0, 20.0) * (0.25 + 0.75 * lit)
	veil[0] = lerpf(float(veil[0]), full, minf(1.0, dt * 4.0))
	veil[1] = fposmod(float(veil[1]) + dt * (2.2 + fast * 0.004 + 7.0 * snap), TAU * 1000.0)
	var to := [clampf(yaw_v * 15.0 - vel.dot(fwd().orthogonal()) * 0.04, -26.0, 26.0), clampf(hang - float(q.alt[1]) * 0.05, -48.0, 78.0)]
	var n := ceili(dt / 0.02)
	var s := dt / maxi(1, n)
	for i in range(2):
		for k in range(n):
			veil_v[i] = float(veil_v[i]) + (30.0 * (float(to[i]) - float(veil[2 + i])) - 4.2 * float(veil_v[i])) * s
			veil[2 + i] = float(veil[2 + i]) + float(veil_v[i]) * s

func fwd() -> Vector2:
	return Vector2.from_angle(yaw)

func _turn(dt: float, a: float, rate := 2.4):
	yaw_v = lerpf(yaw_v, clampf(angle_difference(yaw, a) * 3.2, -rate, rate), minf(1.0, dt * 6.0))
	yaw = wrapf(yaw + yaw_v * dt, -PI, PI)

## Flying: it can't turn on the spot, it banks round.
func _steer(dt: float, to: Vector2, pace: float, rate := 2.4):
	_turn(dt, (to - at).angle(), rate)
	vel = vel.lerp(fwd() * pace, minf(1.0, dt * 3.6))
	at += vel * dt

## Hanging about a place, facing where it likes.
func _hover(dt: float, to: Vector2, a: float, pace := 300.0, rate := 2.6):
	_turn(dt, a, rate)
	var c := to - at
	vel = vel.lerp(c.normalized() * minf(c.length() * 2.4, pace), minf(1.0, dt * 3.0))
	at += vel * dt

## Flies there and slows. true when it is near enough, or has tried for long.
func _reach(dt: float, to: Vector2, near := 90.0, pace := 780.0, long := 2.4) -> bool:
	if at.distance_to(to) < near or mt > long:
		return true
	if at.distance_to(to) > 330.0:
		_steer(dt, to, pace, 3.4)
	else:
		_hover(dt, to, (me() - at).angle(), 480.0, 3.4)
	return false

## A place in the clear air, well off its walls.
func _in(x: Vector2, r := 170.0) -> Vector2:
	var k := Vector2(x.x / (960.0 - r), x.y / (720.0 - r))
	return x / k.length() if k.length() > 1.0 else x

func _ahead(sec: float) -> Vector2:
	return _in(me() + (g.S.velocity as Vector2) * sec, 60.0)

# ------------------------------------------------------------ on your way in

func _tunnel(dt: float):
	var m := me()
	if m.distance_to(Vector2(-760, 215)) < 190.0:
		size_up(d.tier)
		begin()
		return
	var x: float = h.along(m)[0]
	# it goes by, far down, with all its lightning on
	if by < 2 and x > [700.0, 1900.0][by]:
		by += 1
		var to: Vector2 = h.way[mini(int(x / h.WAY) + 9, h.way.size() - 1)]
		way = Vector2.from_angle(-0.5 if by == 1 else 2.2)
		at = to - way * 1300.0
		yaw = way.angle()
		q.alt[0] = -330.0
		told["by"] = 4.5
		d.roar(0.8)
	if float(told.get("by", 0.0)) > 0.0:
		told["by"] = float(told.by) - dt
		pose("fast", {"alt": -205.0 if float(told.by) > 1.8 else DOWN, "charge": 0.7, "amp": 0.3})
		_steer(dt, at + way * 600.0, 640.0)
		d.rumble(0.6)
	else:
		vel = Vector2.ZERO
	# lightning from wall to wall: it crackles, then it jumps
	for x_ in gates:
		var u := fposmod(t + float(x_.t0), float(x_.of))
		x_.u = u
		var c: Vector2 = ((x_.a as Vector2) + (x_.b as Vector2)) * 0.5
		if c.distance_to(m) > 1100.0 or u <= 2.1:
			continue
		if u - dt <= 2.1:
			g.audio.play("ray_strike", c + h.at, -4.0, 0.7)
			flares.append({"p": v3(c, 10), "r": 480.0, "c": WIRE, "k": 1.7, "t": 0.8, "of": 0.8})
		if Geometry2D.get_closest_point_to_segment(m, x_.a, x_.b).distance_to(m) < 24.0:
			var n := ((x_.b as Vector2) - (x_.a as Vector2)).normalized().orthogonal()
			d.landed.erase("gate")
			d.blow(0.15, c, "gate", n * signf((m - c).dot(n) + 0.01) * 330.0, "")

## You are in the eye: it comes up out of the far wall to look at you.
func begin():
	stage = "fight"
	move = "arrive"
	ms = 0
	mt = 0.0
	told = {}
	gates = []
	at = Vector2(620, -760)
	yaw = 2.5
	vel = Vector2.ZERO
	q.alt[0] = -430.0
	d.hint("Shoot the wings: they're what glows gold. It flies under you", "wings")
	if not g.smoke:
		g.zoom_target = 0.72

# ------------------------------------------------------------------ the fight

func phase() -> int:
	return 2 if frac() <= PHASES[2] else 1 if frac() <= PHASES[1] else 0

func _fight(dt: float):
	mt += dt
	open_t = maxf(0.0, open_t - dt)
	if move != "curtain" and move != "gust":
		hang = move_toward(hang, 0.0, dt * 110.0)
	if move != "whip":
		lash = move_toward(lash, 0.0, dt * 2.2)
	if move == "":
		pose("glide")
		_circle(dt)
		breathe -= dt
		if breathe <= 0.0:
			_next()
		return
	call("_m_" + move, dt)

## Round and round under you, banked into it.
func _circle(dt: float, pace := 520.0):
	var c := me() * 0.55
	var k := Vector2(470.0, 330.0)
	_steer(dt, _in(c + Vector2.from_angle(((at - c) / k).angle() + 0.75 * turn_s) * k), pace, 2.8)

func _next():
	if goals.owed:
		start(goals.fall, 0.9)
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
	si += 1
	start(seq[si - 1], [1.12, 0.96, 0.84][p])

func start(what: String, warn := 1.0):
	move = what
	tell = warn
	ms = 0
	mt = 0.0
	told = {}
	turn_s = 1.0 if rng.randf() < 0.5 else -1.0
	trace.append(what)
	if HINTS.has(what) and not hinted.has(what):
		hinted[what] = true
		d.hint(str(HINTS[what]))

func done(rest := 0.3):
	move = ""
	lane = []
	lanes = []
	spokes = []
	breathe = rest
	open_t = 0.0
	goals.up()
	d.drag = Vector2.ZERO
	d.landed = {}

## Back to the beginning of an order: you were put down.
func again():
	seq = []
	si = 0
	last = -1
	marks = []
	rings = []
	glow.z = 0.0
	done(2.4)

func _m_arrive(dt: float):
	pose("fast" if mt < 1.6 else "hover", {"alt": -60.0, "amp": 0.4, "charge": clampf(mt - 1.0, 0.0, 1.0)})
	_steer(dt, Vector2(-520, -120) if mt < 2.4 else Vector2(300, 260), 640.0 if mt < 2.2 else 420.0, 2.2)
	if mt > 0.5 and once("out"):
		splash(at, 1.4)
	if mt > 1.9 and once("roar"):
		d.roar(1.5)
		d.quake(9.0)
		d.title(NAME)
		snap = 1.0
		for i in range(5):
			_sky(at + Vector2.from_angle(i * 1.3) * 330.0)
	if mt > 5.0:
		done(0.2)

# ----------------------------------------------------------------- curtain

## Which sides of its veil are alight.
func _lit() -> Array:
	return [-1.0, 1.0].filter(func(s): return not dead_wing(s))

## The foot of its veil on that side: where it starts and where it ends.
func hem(s: float) -> Array:
	var c := at - fwd() * HEM_BACK
	return [c + fwd().orthogonal() * s * float(HEM[0]), c + fwd().orthogonal() * s * float(HEM[1])]

func _m_curtain(dt: float):
	match ms:
		0:
			if _lit().is_empty():                        # nothing left to light it with
				start("whip", tell)
				return
			pose("fast")
			if not told.has("from"):                     # from the far side of the eye
				told["from"] = _in((-me().normalized() if me().length() > 60.0 else Vector2.UP) * 620.0, 200.0)
				var l := _lit()
				told["side"] = l[rng.randi() % l.size()]
			if _reach(dt, told.from):
				ms = 1
				mt = 0.0
				way = (me() - at).normalized()
				g.audio.play("ray_charge", at + h.at, 1.0, 0.8)
		1:
			var u := mt / (tell * 1.15)
			pose("spread", {"charge": u, "pitch": 0.10})
			hang = 74.0 * smoothstep(0.1, 0.8, u)
			if u < 0.8:                                  # one half of the veil comes for you
				var c := (_ahead(0.35) - at).normalized()
				way = (_ahead(0.35) - c.orthogonal() * float(told.side) * 225.0 - at).normalized()
			_turn(dt, way.angle(), 5.0)
			vel = vel.lerp(-way * 60.0, minf(1.0, dt * 3.0))
			at += vel * dt
			if u >= 1.0:
				ms = 2
				mt = 0.0
				told["l"] = at.distance_to(me()) + 520.0
				told["o"] = at
				d.landed.erase("curtain")
				g.audio.play("ray_pass", at + h.at, 3.0, 0.7)
		2:
			pose("spread")
			hang = 74.0
			_turn(dt, way.angle(), 5.0)
			vel = vel.lerp(way * 640.0, minf(1.0, dt * 3.4))
			at += vel * dt
			for s in _lit():
				var e := hem(s)
				if Geometry2D.get_closest_point_to_segment(me(), e[0], e[1]).distance_to(me()) < 30.0:
					d.blow(0.24, e[0], "curtain", way * 260.0, "")
				if rng.randf() < dt * 30.0:              # its light jumps along it
					var a: Vector2 = (e[0] as Vector2).lerp(e[1], rng.randf())
					bolt(v3(a, -70.0), v3(a + e[0].direction_to(e[1]) * rng.randf_range(-70, 70), rng.randf_range(10, 50)), 0.14, 0.6)
			if at.distance_to(told.o) > float(told.l) or mt > 3.0:
				d.passed("curtain")
				hang = 20.0
				done(0.35)

# -------------------------------------------------------------------- gust

func _m_gust(dt: float):
	match ms:
		0:
			pose("fast")
			if not told.has("from"):                     # between you and the middle, or past it: there is room to be blown
				told["from"] = _in(me() + (me().direction_to(Vector2.ZERO).rotated(rng.randf_range(-0.7, 0.7))) * -260.0 if me().length() > 420.0 else me() + Vector2.from_angle(rng.randf() * TAU) * 400.0, 110.0)
			if _reach(dt, told.from):
				ms = 1
				mt = 0.0
				g.audio.play("ray_breath", at + h.at, 1.0, 0.7)
		1:
			var u := mt / (tell * 1.2)
			pose("up", {"charge": 0.7 * u, "pitch": 0.45 * u, "lift": 0.2 + 0.45 * u, "curl": 0.6})
			hang = 46.0 * smoothstep(0.1, 0.8, u)
			_hover(dt, told.from, (me() - at).angle(), 200.0, 4.0)
			if u >= 1.0:
				ms = 2
				mt = 0.0
				way = (me() - at).normalized()
				told["o"] = me()
				snap = 1.0
				hang = -44.0
				_kick("lift", -8.0)
				_kick("pitch", -3.0)
				g.audio.play("ray_clap", at + h.at, 1.0, 0.8)
				g.audio.play("ray_wing", at + h.at, 5.0, 0.6)
				d.quake(9.0)
		2:
			pose("clap", {"lift": -0.05, "curl": -0.1, "alt": -100.0, "charge": 0.3})
			hang = move_toward(hang, 0.0, dt * 50.0)
			vel = vel.lerp(-way * 70.0, minf(1.0, dt * 3.0))
			at += vel * dt
			d.drag = way * WIND * smoothstep(0.0, 0.15, mt) * (1.0 - smoothstep(1.35, 1.6, mt))
			for i in range(3):                           # where you'd be by then if you only let it carry you
				var when := 0.70 + 0.38 * i
				if mt > when - 0.55 and once("f%d" % i):
					strike(_in((told.o as Vector2) + way * WIND * (when - 0.1), 40.0), 74.0, 0.55)
			for i in range(2):                           # rags of cloud go by you, and show which way
				if puffs.size() < 30 and rng.randf() < dt * 30.0:
					var a := me() - way * rng.randf_range(120.0, 460.0) + way.orthogonal() * rng.randf_range(-330.0, 330.0)
					puffs.append({"p": v3(a, -50.0), "v": v3(way * rng.randf_range(620.0, 900.0)), "t": 0.0, "r": rng.randf_range(24.0, 54.0), "wind": true})
			if mt > 1.75:
				d.drag = Vector2.ZERO
				done(0.3)

# -------------------------------------------------------------------- clap

func _m_clap(dt: float):
	match ms:
		0:
			pose("hover")
			if _reach(dt, _in(me() + (at - me()).normalized() * 250.0, 150.0), 110.0):
				ms = 1
				mt = 0.0
				g.audio.play("ray_scream", at + h.at, -4.0, 0.7)
		1:
			var u := mt / tell
			pose("up", {"charge": u, "lift": 0.75 + 0.05 * sin(mt * 29.0) * u})
			_hover(dt, _in(me() + (at - me()).normalized() * 230.0, 150.0), (me() - at).angle(), 160.0)
			if u >= 1.0:
				ms = 2
				mt = 0.0
				told["n"] = int(told.get("n", 0)) + 1
				pose("clap")
				_kick("lift", -13.0)
				_kick("curl", -9.0)
				snap = 1.0
				rings.append({"o": at, "r": 70.0, "id": "clap%d" % int(told.n)})
				d.landed.erase("clap%d" % int(told.n))
				g.audio.play("ray_clap", at + h.at, 4.0, 0.6)
				g.blasts.shock(at + h.at, 520.0, 0.8, WIRE)
				flares.append({"p": v3(at, -60), "r": 700.0, "c": WIRE, "k": 1.5, "t": 0.5, "of": 0.5})
				d.quake(11.0)
		2:
			pose("clap")
			_hover(dt, at, yaw)
			if mt > 0.45:
				if int(told.n) < 1 + mini(p, 1):
					ms = 1
					mt = tell * 0.35
				elif rings.is_empty() or mt > 1.1:
					done(0.35)

func _rings(dt: float):
	var i := rings.size() - 1
	while i >= 0 and i < rings.size():
		var x: Dictionary = rings[i]
		x.r = float(x.r) + RING_V * dt
		if absf(me().distance_to(x.o) - float(x.r)) < 24.0:
			d.blow(0.20, x.o, x.id, (me() - (x.o as Vector2)).normalized() * 420.0, "")
		if i < rings.size() and float(x.r) > 1150.0:
			rings.remove_at(i)
			d.passed(x.id)
		i -= 1

# -------------------------------------------------------------------- whip

func _m_whip(dt: float):
	match ms:
		0:
			pose("fast")
			if _reach(dt, _in(me() + (at - me()).normalized() * 430.0, 120.0), 100.0):
				ms = 1
				mt = 0.0
				g.audio.play("ray_charge", at + h.at, 0.0, 1.1)
		1:                                               # it turns its back on you, and up they come
			var u := mt / (tell * 1.1)
			var c := (me() - at).angle()
			pose("glide", {"alt": -100.0, "pitch": -0.16 * u, "lift": 0.3, "charge": 0.4 * u, "tlift": -0.9 * u, "twave": 0.8})
			_hover(dt, _in(me() + (at - me()).normalized() * 400.0, 90.0), wrapf(c + PI, -PI, PI), 260.0, 6.0)
			if u < 0.86:
				var to := (_ahead(0.12) - tail_root()).angle()
				told["a"] = rotate_toward(float(told.get("a", to)), to, dt * 4.0)
				told["z"] = move_toward(float(told.get("z", 150.0)), 150.0, dt * 800.0)       # (up again from the last one)
				_fan(float(told.z))
			lash = move_toward(lash, 0.42 * smoothstep(0.3, 0.9, u) * smoothstep(0.0, 0.7, -fwd().dot(Vector2.from_angle(float(told.a)))), dt * 2.4)      # (only once its back is turned: held in front of it they would flip over)
			for l in lanes:
				l[2] = u
			lane = lanes[0] if not lanes.is_empty() else []
			if u >= 1.0:
				ms = 2
				mt = 0.0
				told["n"] = int(told.get("n", 0)) + 1
				d.landed.erase("whip%d" % int(told.n))
				g.audio.play("ray_lash", at + h.at, 5.0, 0.7)
				g.audio.play("ray_pass", at + h.at, 0.0, 1.2)
		2:                                               # and down, all three
			pose("glide", {"alt": -80.0, "pitch": 0.10, "tlift": 0.1, "charge": 0.6})
			_hover(dt, at, yaw)
			lash = move_toward(lash, 1.0, dt * 6.0)
			told["z"] = lerpf(150.0, 4.0, smoothstep(0.0, 0.13, mt))
			_fan(float(told.z))
			if mt > 0.09 and mt < 0.24:
				if once("hit%d" % int(told.n)):
					d.quake(8.0)
					for l in lanes:
						g.blasts.shock((l[1] as Vector2) + h.at, 180.0, 0.4, WIRE)
						flares.append({"p": v3(l[1], 10), "r": 300.0, "c": WIRE, "k": 1.3, "t": 0.35, "of": 0.35})
				for l in lanes:
					if Geometry2D.get_closest_point_to_segment(me(), l[0], l[1]).distance_to(me()) < REACH:
						d.blow(0.22, l[0], "whip%d" % int(told.n), (me() - at).normalized() * 380.0, "")
			if mt > 0.62:
				d.passed("whip%d" % int(told.n))
				if int(told.n) < 2 + mini(p, 1):
					ms = 1
					mt = tell * 0.42
				else:
					done(0.3)

func tail_root() -> Vector2:
	return at - fwd() * 58.0 * U

## Where its three ribbons are held: side by side at you, so high.
func _fan(z: float):
	var c := tail_root()
	var a: float = told.a
	var l := float(Ray.tail_l(Ray.FORMS.cloud)) * 0.86 * BIG
	aims = []
	lanes = []
	for k in [0.0, -0.46, 0.46]:
		var e := c + Vector2.from_angle(a + k) * l
		aims.append(v3(e + h.at, z))
		lanes.append([c, e, 1.0])

# ------------------------------------------------------------------- bolts

func _m_bolts(dt: float):
	pose("glide", {"charge": 0.6})
	_circle(dt)
	var row: Array = Foot.BEAT[rng.randi() % 3 if not told.has("row") else int(told.row)]
	if not told.has("row"):
		told["row"] = Foot.BEAT.find(row)
		g.audio.play("ray_charge", at + h.at, -2.0, 0.9)
	for i in range(row.size()):
		if mt - 0.4 >= float(row[i]) and once("b%d" % i):
			strike(_ahead(0.62 if i % 2 == 0 else 0.15), 76.0, 0.80 * tell)
			for k in range(p):
				strike(_in(me() + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(170.0, 300.0), 40.0), 64.0, 0.80 * tell + 0.08)
	if mt > 0.4 + float(row[-1]) + tell + 0.1:
		done(0.3)

func strike(x: Vector2, r: float, sec: float):
	marks.append({"p": x, "r": r, "t": sec, "of": sec})

func _marks(dt: float):
	# (you may go down in the middle of this, which clears them: again())
	var i := marks.size() - 1
	while i >= 0 and i < marks.size():
		var m: Dictionary = marks[i]
		m.t = float(m.t) - dt
		if rng.randf() < dt * (6.0 + 24.0 * mark_k(m)):      # the cloud spits up there before it is struck
			var a := (m.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, float(m.r) * 0.8)
			bolt(v3(a, LOW + 90.0), v3(a + Vector2(rng.randf_range(-18, 18), 0), rng.randf_range(-40, 20)), 0.09, 0.45)
		if float(m.t) <= 0.0:
			marks.remove_at(i)
			var x: Vector2 = m.p
			bolt(_vein(), v3(x, 0.0), 0.28, 1.2)
			_sky(x)
			g.blasts.shock(x + h.at, float(m.r) * 1.6, 0.4, WIRE)
			if me().distance_to(x) < float(m.r) + 6.0:
				d.blow(0.16, x, "mark%d" % int(t * 5.0), (me() - x).normalized() * 180.0, "")
		i -= 1

func mark_k(m: Dictionary) -> float:
	return 1.0 - float(m.t) / float(m.of)

## Somewhere along a branch of it that is still alight.
func _vein() -> Vector3:
	var s := rng.randi() % 2
	if dead_wing(-1.0 if s == 0 else 1.0):
		s = 1 - s
	return Ray.vein(o, s, rng.randi() % 2, 0.6) - v3(h.at)

func bolt(a: Vector3, b: Vector3, sec := 0.28, w := 1.0):
	if bolts.size() < 26:
		bolts.append({"a": a, "b": b, "t": sec, "of": sec, "w": w})

## Down out of the sky into the cloud.
func _sky(x: Vector2):
	bolt(v3(x + Vector2(rng.randf_range(-70, 70), -40), 420.0), v3(x, LOW + 30.0), 0.30, 1.3)
	flares.append({"p": v3(x, 6), "r": 380.0, "c": WIRE, "k": 1.7, "t": 0.32, "of": 0.32})
	g.audio.play("ray_strike", x + h.at, -3.0, 0.6 + rng.randf() * 0.2)

# -------------------------------------------------------------------- rise

func _m_rise(dt: float):
	match ms:
		0:                                               # down into the cloud, all of it
			pose("sink")
			_steer(dt, at + fwd() * 300.0, 300.0)
			if height() < LOW + 30.0 and once("in"):
				splash(at, 1.0)
			if height() < LOW - 110.0:
				ms = 1
				mt = 0.0
				d.growl()
		1:
			pose("sink", {"pitch": 0.9, "lift": 0.5, "curl": 0.8})
			if mt < tell - 0.55 or not told.has("aim"):
				told["aim"] = _in(_ahead(0.25), 150.0)
			var a: Vector2 = told.aim
			at = at.lerp(a, minf(1.0, dt * 9.0))
			vel = Vector2.ZERO
			_turn(dt, (a - me()).angle() if a.distance_to(me()) > 40.0 else -PI * 0.5, 3.0)
			_swell(a, clampf(mt / tell, 0.0, 1.0))
			if mt >= tell:
				ms = 2
				mt = 0.0
				at = a
				d.landed.erase("rise")
				splash(a, 1.7)
				d.roar(1.0)
				g.audio.play("ray_scream", a + h.at, 2.0, 0.6)
		2:
			brisk = 2.1
			pose("leap", {"alt": 110.0 if mt < 0.5 else -40.0, "pitch": 0.95 if mt < 0.6 else 0.2})
			if height() > -70.0 and mt < 0.8 and me().distance_to(at) < 165.0:
				d.blow(0.28, at, "rise", (me() - at + Vector2(0.1, 0)).normalized() * 560.0, "")
			vel = vel.lerp(Vector2.ZERO, minf(1.0, dt * 4.0))
			at += vel * dt
			if mt > 1.0:
				d.passed("rise")
				d.slam_at(at)
				_lie_open(3.6)
				ms = 3
				mt = 0.0
		3:
			_lie(dt)

func _swell(x: Vector2, k: float):
	glow = Vector3(x.x, x.y, maxf(0.05, k))

## Worn out: it hangs there close under you, with all it has laid bare.
func _m_rest(dt: float):
	if once("open"):
		_lie_open(3.8)
		g.audio.play("ray_tired", at + h.at, 2.0, 0.7)
	_lie(dt)

func _lie_open(sec: float):
	open_t = goals.open(sec)
	d.hint("It lies open: shoot it now")

func _lie(dt: float):
	pose("spent", {"roll": 0.10 * sin(mt * 1.3)})
	_hover(dt, _in(at), yaw + 0.2 * turn_s, 60.0, 0.3)
	if open_t <= 0.0:
		done(0.5)

# ------------------------------------------------------------------- knife

func _m_knife(dt: float):
	match ms:
		0:                                               # away into the wall
			pose("fast", {"alt": -210.0})
			if not told.has("to"):
				told["to"] = (at if at.length() > 80.0 else Vector2.RIGHT).normalized().rotated(rng.randf_range(-0.6, 0.6)) * 1150.0
			_steer(dt, told.to, 1000.0, 3.2)
			if at.length() > 1010.0 or mt > 1.8:
				_from_wall()
		1:                                               # it flickers where it is, and nothing else of it shows
			var u := mt / (tell * 1.05)
			pose("fast", {"alt": -300.0, "charge": 1.0})
			vel = Vector2.ZERO
			if u < 0.72:
				way = (_ahead(0.45) - at).normalized()
			yaw = way.angle()
			lane = [at, at + way * 2300.0, u]
			if rng.randf() < dt * 16.0:
				var a := at + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 190.0)
				bolt(v3(a, -120.0), v3(a + way * 90.0, rng.randf_range(-40, 90)), 0.12, 0.8)
				flares.append({"p": v3(at, -20), "r": 520.0, "c": WIRE, "k": 1.4, "t": 0.16, "of": 0.16})
				g.audio.play("ray_strike", at + h.at, -9.0, 0.8)
			if u >= 1.0:
				ms = 2
				mt = 0.0
				told["n"] = int(told.get("n", 0)) + 1
				told["o"] = at
				q.alt[0] = -90.0
				q.roll[0] = 1.25 * turn_s
				d.landed.erase("knife%d" % int(told.n))
				g.audio.play("ray_pass", at + h.at, 5.0, 0.6)
				g.audio.play("ray_scream", at + h.at, 0.0, 0.8)
		2:                                               # on its side, through you and out
			brisk = 1.6
			pose("fast", {"alt": -20.0, "roll": 1.28 * turn_s, "lift": 0.0, "curl": 0.05, "amp": 0.0, "sweep": -46.0, "charge": 1.0})
			_turn(dt, way.angle(), 5.0)
			vel = way * 1450.0
			at += vel * dt
			d.rumble(1.0)
			if Geometry2D.get_closest_point_to_segment(me(), at - way * 230.0, at + way * 150.0).distance_to(me()) < 62.0:
				var n := way.orthogonal()
				d.blow(0.26, at, "knife%d" % int(told.n), n * signf((me() - at).dot(n) + 0.01) * 520.0, "")
			if at.distance_to(told.o) > 2050.0:
				d.passed("knife%d" % int(told.n))
				lane = []
				if int(told.n) < 1 + p:
					_from_wall()
				else:
					q.roll[0] = 0.0
					done(0.3)

## It comes from somewhere else round the wall.
func _from_wall():
	ms = 1
	mt = 0.0
	turn_s = -turn_s
	var a := me().angle() + PI + rng.randf_range(-1.1, 1.1)
	at = Vector2(cos(a) * 1080.0, sin(a) * 850.0)
	q.alt[0] = -300.0
	way = (me() - at).normalized()

# ------------------------------------------------------------------- wheel

func _m_wheel(dt: float):
	match ms:
		0:
			pose("fast")
			if _reach(dt, Vector2.ZERO, 80.0):
				ms = 1
				mt = 0.0
				told["a0"] = me().angle() + 0.5
				told["w"] = 0.0
				g.audio.play("ray_charge", at + h.at, 3.0, 0.6)
		_:
			pose("wheel", {"lift": 0.2 + 0.05 * sin(mt * 21.0)})
			_hover(dt, Vector2.ZERO, yaw + 1.2 * float(told.w), 120.0, 1.5)
			base = at
			var n: int = 3 + int(d.tier) / 3
			var burning := mt > tell * 1.2
			var to := 0.0 if not burning else turn_s * 0.54 * (1.0 if mt < tell * 1.2 + 2.7 else -1.0)
			told["w"] = move_toward(float(told.w), to, dt * 1.6)
			told["a0"] = float(told.a0) + float(told.w) * dt
			if burning and once("on"):
				g.audio.play("ray_nova", at + h.at, 2.0, 0.8)
				d.quake(8.0)
			spokes = range(n).map(func(i): return [float(told.a0) + TAU * i / n, clampf(mt / (tell * 1.2), 0.0, 1.0), burning])
			if burning:
				for s in spokes:
					var dir := Vector2.from_angle(float(s[0]))
					var x := me() - at
					if x.dot(dir) > 90.0 and absf(x.dot(dir.orthogonal())) < 26.0:
						d.landed.erase("wheel")
						d.blow(0.18, at, "wheel", dir.orthogonal() * signf(x.dot(dir.orthogonal()) + 0.01) * 300.0, "")
			if move == "wheel" and mt > tell * 1.2 + 5.4:
				spokes = []
				done(0.1)

# --------------------------------------------------------------- your shots

## What a round at x on your plane goes into: it flies under you, so a round
## meets it where you see it. Wings that are out let it by.
func struck(x: Vector2) -> int:
	if stage != "fight" or height() < LOW + 20.0 or o.is_empty():
		return -2
	var c := x + Vector2(0, height() * SIGHT) - at
	var a := c.dot(fwd()) / U
	var b := c.dot(fwd().orthogonal()) / U
	var e := Ray.edges(Ray.FORMS.cloud, absf(b))
	if absf(b) < 160.0 and a < e.x and a > e.y - 8.0:
		if absf(b) < 34.0 and a > -26.0 and a < 52.0:
			return HEART
		var k := LEFT if b < 0.0 else RIGHT
		if float(pools[k]) > 0.0 and (goals.now().has(k) or not goals.now().has(HEART)):
			return k
		return -2
	if float(pools[TAIL]) > 0.0 and o.has("line"):
		for i in range(4, o.line.size(), 4):
			var y: Vector3 = o.line[i][0]
			if seen(y - v3(h.at)).distance_to(x) < 34.0:
				return TAIL
	return -2

func shot(i: int, amt: float):
	if stage != "fight" or i < 0:
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	amt *= goals.worth(i, OPEN if open_t > 0.0 else SHUT)
	flash = maxf(flash, 0.25)
	if float(pools[i]) <= 0.0:
		_lose(amt * 0.5 if i != HEART else amt)
		return
	amt = minf(amt, float(pools[i]))
	pools[i] = float(pools[i]) - amt
	_lose(amt)
	if stage != "fight" or float(pools[i]) > 0.5:
		return
	pools[i] = 0.0
	flash = 1.0
	_burst_at(spot(i), ["WING OUT", "WING OUT", "RIBBONS CUT", "HEART BROKEN"][i])
	goals.broke(i)
	_lose(top * BURST)

func _burst_at(x: Vector3, line: String):
	for k in range(14):
		g.fx_spark(seen(x) + h.at + Vector2.from_angle(k * 2.4) * (12.0 + k * 3.0), GOLD, 9.0)
	for k in range(4):
		bolt(x, x + Vector3(rng.randf_range(-190, 190), rng.randf_range(-190, 190), rng.randf_range(0, 120)), 0.4, 1.1)
	g.blasts.shock(seen(x) + h.at, 260.0, 0.8, GOLD)
	d.quake(8.0)
	d.roar(0.7)
	d.say(line, seen(x))

func _lose(amt: float):
	if stage != "fight":
		return
	hp = maxf(0.0, hp - amt)
	if hp <= 0.0:
		_die()

## The middle of that place, as it is now.
func spot(i: int) -> Vector3:
	var x: Vector3
	match i:
		HEART:
			x = Ray.at(o, Vector3(12, 0, 12))
		TAIL:
			x = o.line[o.line.size() / 3][0]
		_:
			x = Ray.at(o, Vector3(-12, 62.0 * (-1.0 if i == LEFT else 1.0), 6))
	return x - v3(h.at)

func _targets():
	for i in range(targets.size()):
		var s: Dictionary = targets[i]
		var ok: bool = stage == "fight" and (float(pools[i]) > 0.0 or i == HEART) and height() > LOW + 30.0 and (i != HEART or p == 2 or open_t > 0.0)
		s.disabled = not ok
		s.p = seen(spot(i)) + h.at if ok else h.at + Vector2(0, 30000)
		s.hp = maxf(1.0, float(pools[i])) if ok else 1.0

# ------------------------------------------------------------------- the end

func _die():
	stage = "dying"
	mt = 0.0
	told = {}
	marks = []
	rings = []
	spokes = []
	lane = []
	lanes = []
	open_t = 0.0
	goals.up()
	d.drag = Vector2.ZERO
	d.roar(1.6)
	d.quake(14.0)

## All its lightning runs out of it, and it settles into its own cloud.
func _dying(dt: float):
	mt += dt
	d.safe_t = maxf(d.safe_t, 0.5)
	hang = move_toward(hang, 30.0 * smoothstep(3.0, 5.0, mt), dt * 60.0)
	lash = 0.0
	lit = clampf(1.0 - (mt - 1.6) / 3.0, 0.0, 1.0)
	if mt < 3.2:
		pose("up", {"alt": -50.0, "charge": 1.0, "lift": 0.45 + 0.12 * sin(mt * 24.0), "roll": 0.18 * sin(mt * 9.0), "tlift": 0.3})
	else:
		pose("spent", {"alt": lerpf(-120.0, DOWN, smoothstep(3.6, 7.0, mt)), "lift": 0.30, "curl": 0.5, "amp": 0.0, "roll": 0.35 * smoothstep(3.0, 6.0, mt), "charge": 0.0})
	_hover(dt, at * 0.98, yaw + 0.3, 60.0, 0.5)
	if mt < 3.6 and rng.randf() < dt * 14.0:
		var x := spot(rng.randi() % 4)
		bolt(x, x + Vector3(rng.randf_range(-420, 420), rng.randf_range(-320, 320), rng.randf_range(-60, 200)), 0.3, 1.2)
		flares.append({"p": x, "r": 420.0, "c": WIRE, "k": 1.4, "t": 0.3, "of": 0.3})
		d.quake(3.0)
	if mt > 3.2 and once("out"):
		g.flash(Color(0.7, 0.9, 1.0), 0.8)
		g.blasts.shock(at + h.at, 900.0, 1.4, WIRE)
		g.audio.play("ray_nova", at + h.at, 5.0, 0.6)
	if height() < LOW + 20.0 and once("in"):
		splash(at, 1.2)
	if mt > 6.8:
		stage = "dead"
		d.won()

# --------------------------------------------------------------- small things

## Cloud thrown up where it goes in or comes out.
func splash(x: Vector2, k := 1.0):
	for i in range(int(12 * k)):
		if puffs.size() > 30:
			break
		var a := rng.randf() * TAU
		var v := rng.randf_range(150.0, 380.0) * k
		puffs.append({"p": v3(x + Vector2.from_angle(a) * rng.randf_range(40.0, 170.0) * k, LOW), "v": v3(Vector2.from_angle(a) * v * 0.7, rng.randf_range(170.0, 420.0) * sqrt(k)), "t": 0.0, "r": rng.randf_range(50.0, 100.0) * k})
	flares.append({"p": v3(x, -160), "r": 620.0 * k, "c": WIRE, "k": 1.0, "t": 0.7, "of": 0.7})
	d.quake(8.0 * k)
	g.audio.play("explode", x + h.at, 0.0, 0.45)

func _drift(dt: float):
	for L in [bolts, flares]:
		for i in range(L.size() - 1, -1, -1):
			L[i].t = float(L[i].t) - dt
			if float(L[i].t) <= 0.0:
				L.remove_at(i)
	for i in range(puffs.size() - 1, -1, -1):
		var x: Dictionary = puffs[i]
		x.t = float(x.t) + dt
		if not x.has("wind"):
			x.v.z = float(x.v.z) - 520.0 * dt
		x.p += (x.v as Vector3) * dt
		if (x.p as Vector3).z < LOW - 50.0 or float(x.t) > (0.9 if x.has("wind") else 4.0):
			puffs.remove_at(i)

## With "Flashing effects" off it glows and hardly blinks.
func _calm() -> bool:
	return not bool(g.settings.get("flash", true))

## Its lightning never rests: arcs creep over its back from vein to vein and
## down its ribbons, forks fall from it into the cloud, and the cloud all about
## answers. None of it hurts: what does comes up to your height.
func _crackle(dt: float):
	for L in [sparks, sheet]:
		for i in range(L.size() - 1, -1, -1):
			L[i].t = float(L[i].t) - dt
			if float(L[i].t) <= 0.0:
				L.remove_at(i)
	if g.smoke or _calm():
		return
	next_sheet -= dt
	if next_sheet <= 0.0:
		next_sheet = show_rng.randf_range(0.25, 1.1) - 0.12 * p
		var x := me() + Vector2.from_angle(show_rng.randf() * TAU) * show_rng.randf_range(260.0, 760.0)
		sheet.append({"p": v3(x, LOW - show_rng.randf_range(10.0, 90.0)), "r": show_rng.randf_range(320.0, 620.0), "k": show_rng.randf_range(2.2, 4.2), "t": 0.42, "of": 0.42})
	if o.is_empty() or not stage in ["fight", "dying"] or lit < 0.15 or height() < LOW - 40.0:
		return
	next_spark -= dt
	if next_spark <= 0.0 and sparks.size() < 12:
		next_spark = show_rng.randf_range(0.02, 0.09) / (1.0 + 0.8 * float(q.charge[0]) + 0.25 * p)
		var s := show_rng.randi() % 2
		if dead_wing(-1.0 if s == 0 else 1.0):
			s = 1 - s
		var secs := show_rng.randf_range(0.07, 0.17)
		if o.has("line") and float(pools[TAIL]) > 0.0 and show_rng.randf() < 0.28:       # down a ribbon
			var n: int = o.line.size()
			var i := show_rng.randi_range(2, maxi(3, n - 9))
			sparks.append({"line": [i, mini(n - 1, i + show_rng.randi_range(4, 8))], "t": secs, "w": 0.6})
		elif not dead_wing(-1.0 if s == 0 else 1.0):
			var k := show_rng.randf_range(0.15, 0.85)
			var v := show_rng.randi() % 3
			if show_rng.randf() < 0.22 and _lit().size() == 2:                         # right over its back, from one wing to the other
				sparks.append({"a": [0, v, k], "b": [1, v, k], "t": 0.16, "w": 0.95, "arch": 46.0})
				return
			sparks.append({"a": [s, v, k], "b": [s, (v + 1 + show_rng.randi() % 2) % 3, clampf(k + show_rng.randf_range(-0.4, 0.4), 0.05, 1.0)], "t": secs, "w": show_rng.randf_range(0.5, 0.85)})
	next_fork -= dt
	if next_fork <= 0.0:                                 # from a wing down into the cloud
		next_fork = show_rng.randf_range(0.5, 1.5) - 0.15 * p
		var s := show_rng.randi() % 2
		if not dead_wing(-1.0 if s == 0 else 1.0):
			var a := [s, show_rng.randi() % 3, show_rng.randf_range(0.7, 1.0)]
			var x := _arc_at(a)
			var to := v3(v2(x) + Vector2.from_angle(show_rng.randf() * TAU) * show_rng.randf_range(20.0, 130.0), LOW - 10.0)
			sparks.append({"a": a, "to": to, "t": 0.22, "w": 0.8})
			sheet.append({"p": to, "r": 330.0, "k": 2.4, "t": 0.34, "of": 0.34})
			g.audio.play("ray_strike", v2(to) + h.at, -17.0, 0.5 + show_rng.randf() * 0.3)

## A place on one of its veins, as it is this moment.
func _arc_at(x: Array) -> Vector3:
	return Ray.vein(o, x[0], x[1], x[2]) - v3(h.at) + Vector3(0, 0, 7)

## Lightning blinks: up, nearly out, and up again.
static func blink(u: float) -> float:
	return u * (0.35 + 0.65 * absf(cos(u * 13.0)))

# --------------------------------------------------------------------- drawing

func _shake(a: float) -> float:
	return 0.018 * sin(t * 7.3 + a) + 0.03 * float(q.charge[0]) * sin(t * 33.0 + a)

## The pose, for ray_body.gd: where it is in the world, not from the middle.
func _settle():
	var x := {}
	for k in q:
		x[k] = float(q[k][0])
	var show := lit * (0.94 + 0.06 * sin(t * 14.0) if open_t > 0.0 else 1.0)
	o = {"form": "cloud", "scale": BIG, "p": v3(at + h.at, float(x.alt)), "yaw": yaw, "pitch": x.pitch, "roll": x.roll, "t": t, "beat": t * 3.1, "charge": x.charge, "live": 0.0 if _calm() else lit,
		"shut": 1.0 if stage == "dead" or stage == "dying" and lit < 0.1 else 0.0, "glow": show, "flash": flash * 0.5, "order": at.y + h.at.y + float(x.alt) / 0.78 - 60.0, "veil": veil,
		"lost": {}, "tail": {"turn": x.tturn, "late": x.tlate, "lift": x.tlift, "wave": x.twave, "t": t, "to": 0.45 if float(pools[TAIL]) <= 0.0 else 1.0},
		"veins": range(2).map(func(s): return range(3).map(func(v): return show if spot_left(s) > float(v) / 3.0 else 0.0)),
		"wings": [Ray.wing({"lift": x.lift + x.lean + _shake(0.0), "curl": x.curl + _shake(1.3), "sweep": x.sweep, "twist": x.twist, "amp": x.amp, "beat": beat}),
			Ray.wing({"lift": x.lift - x.lean + _shake(2.1), "curl": x.curl + _shake(3.7), "sweep": x.sweep, "twist": x.twist, "amp": x.amp, "beat": beat})]}
	if lash > 0.01 and aims.size() == 3:
		o.tail.merge({"aimed": lash, "aim": aims[0], "aims": aims.slice(1)}, true)
	if float(pools[TAIL]) <= 0.0:
		o.lost["tail"] = true
	Ray.settle(o)
	o.line = Ray.tail(o)

func gild() -> Dictionary:
	var out := {}
	if stage != "fight":
		return out
	for i in range(4) if goals.down else goals.now():
		if float(pools[i]) > 0.0:
			out[["left", "right", "tail", "back"][i]] = 0.40 + 0.08 * sin(t * 9.0) if goals.down else 0.72 + 0.16 * sin(t * 6.0)
	return out

func draw(v, under: bool):
	if not under:
		h.draw_motes(v)
	if stage in ["tunnel"] and float(told.get("by", 0.0)) <= 0.0 or stage == "dead":
		return
	var z := height()
	if z < LOW - 260.0 or (z > LOW + 210.0 if under else z < LOW - 170.0):
		return
	o.gild = gild()
	o.cut = (func(_x): return -9999.0) if under else (func(_x): return LOW - 14.0)
	Ray.draw(v, o)

func draw_rest(v):
	var tint: Color = v.energy(WIRE)
	if not o.is_empty():
		var near: float = at.y + h.at.y + 260.0                # over its back, whichever way it is turned
		for x in sparks:
			var a: Vector3
			var b: Vector3
			if x.has("line"):
				if int(x.line[1]) >= o.line.size():
					continue
				a = o.line[x.line[0]][0] - v3(h.at) + Vector3(0, 0, 9)
				b = o.line[x.line[1]][0] - v3(h.at) + Vector3(0, 0, 9)
			else:
				a = _arc_at(x.a)
				b = x.to if x.has("to") else _arc_at(x.b)
			Energy.bolt(v, v2(a) + h.at, v2(b) + h.at, tint, int(t * 24.0) * 5 + hash(x.w) % 97, float(x.w), a.z, 0.0 if x.has("to") else float(x.get("arch", 14.0)), null if x.has("to") else near, b.z)
	for x in bolts:
		Energy.bolt(v, v2(x.a) + h.at, v2(x.b) + h.at, tint, int(t * 22.0) * 7 + int(x.a.x), float(x.w), x.a.z, 0.0, null, x.b.z)
	for x in gates:
		var u := float(x.get("u", 0.0))
		var a: Vector2 = (x.a as Vector2) + h.at
		var b: Vector2 = (x.b as Vector2) + h.at
		if not g.drawer.visible((a + b) * 0.5, 320.0):
			continue
		if u > 2.1:
			Energy.bolt(v, a, b, tint, int(t * 20.0), 1.25, 14.0, 26.0)
			Energy.bolt(v, a, b, tint, int(t * 17.0) + 90, 0.8, 4.0, 40.0)
		elif u > 1.0:
			var k := (u - 1.0) / 1.1 * 0.32
			Energy.bolt(v, a, a.lerp(b, k), tint, int(t * 20.0), 0.7, 14.0, 6.0)
			Energy.bolt(v, b, b.lerp(a, k), tint, int(t * 18.0) + 40, 0.7, 14.0, 6.0)
	for s in spokes:
		var dir := Vector2.from_angle(float(s[0]))
		var from := base + dir * 120.0
		if s[2]:
			Energy.bolt(v, from + h.at, base + dir * 620.0 + h.at, tint, int(t * 26.0), 1.4, height() + 40.0, 0.0, null, 6.0)
			Energy.bolt(v, base + dir * 620.0 + h.at, base + dir * 1300.0 + h.at, tint, int(t * 26.0) + 5, 1.4, 6.0)
			Energy.bolt(v, from + h.at, base + dir * 1100.0 + h.at, tint, int(t * 23.0) + 50, 0.8, 4.0)
		elif fposmod(t * 9.0 + float(s[0]) * 3.0, 1.0) < 0.6:
			Energy.bolt(v, from + h.at, base + dir * (160.0 + 420.0 * float(s[1])) + h.at, tint, int(t * 20.0), 0.6, height() + 40.0, 0.0, null, 0.0)

func lamps(v):
	for x in flares:
		var u := float(x.t) / float(x.of)
		h.lamp(x.p, float(x.r), x.c, float(x.k) * u)
		if v != null:
			v.add_light(v2(x.p) + h.at, maxf(20.0, float(x.p.z)), float(x.r) * 0.8, x.c, float(x.k) * u * 0.7)
	for x in rings:                                      # the thunder pushes the cloud out before it
		for i in range(18):
			var a := TAU * i / 18.0 + float(x.r) * 0.0009
			var c: Vector2 = (x.o as Vector2) + Vector2.from_angle(a) * float(x.r)
			if h.rock(c) < 40.0:
				h.foam(c + Vector2(0, -LOW * 0.78), 66.0 + float(x.r) * 0.07, 1.5)
				if i % 3 == 0:
					h.lamp(v3(c, 0.0), 210.0, WIRE, 0.7)
	for x in puffs:
		var a: Vector3 = x.p
		h.foam(Vector2(a.x, a.y - (a.z - LOW) * 0.78), float(x.r) * (1.0 + float(x.t) * 0.7), clampf((0.9 if x.has("wind") else 1.5) - float(x.t), 0.0, 1.0) * (0.6 if x.has("wind") else 1.0))
	if glow.z > 0.02:
		h.lamp(Vector3(glow.x, glow.y, LOW - 60.0), 320.0 + 300.0 * glow.z, WIRE, 4.4 * glow.z * (0.86 + 0.14 * sin(t * 26.0)))
		h.swell(Vector2(glow.x, glow.y), 210.0, 90.0 * glow.z)
	var z := height()
	if stage != "dead" and z > LOW - 280.0 and (stage != "tunnel" or float(told.get("by", 0.0)) > 0.0):
		var c := v3(at, z)
		var k: float = lit * (0.7 + 0.7 * float(q.charge[0]))
		for s in range(2):
			if spot_left(s) > 0.0:
				var x: Vector3 = Ray.vein(o, s, 1, 0.55) - v3(h.at)
				h.lamp(Vector3(x.x, x.y, minf(z - 40.0, x.z)), 430.0, WIRE, k * (0.75 + 0.25 * sin(t * 11.0 + s) if _calm() else 0.45 + 0.95 * absf(sin(t * 17.0 + s * 2.0) * sin(t * 6.3 + s))))
		# it presses the cloud down under it, and tears it where it goes in
		h.swell(at, 300.0, -46.0 * clampf(1.0 - (z - LOW) / 220.0, 0.0, 1.0) if z > LOW else 60.0 * clampf(1.0 - (LOW - z) / 260.0, 0.0, 1.0))
		var near := clampf(1.0 - absf(z - LOW) / 90.0, 0.0, 1.0)
		if near > 0.05:
			for i in range(-3, 4):
				h.foam(v2(c) + fwd().orthogonal() * i * 105.0 - fwd() * absf(i) * 22.0, 150.0, 0.85 * near)
	if move == "curtain" and ms >= 1:
		for s in _lit():
			var e := hem(s)
			for i in range(3):
				h.lamp(v3((e[0] as Vector2).lerp(e[1], 0.2 + 0.3 * i), 10.0), 240.0, WIRE, 0.9 * clampf(hang / 70.0, 0.0, 1.0))
	for s in spokes:
		if s[2]:
			for i in range(3):
				h.lamp(v3(base + Vector2.from_angle(float(s[0])) * (240.0 + 300.0 * i), 0), 260.0, WIRE, 0.9)
	for x in sheet:                                      # (last but for the gates: the first to go if there are too many lamps)
		h.lamp(x.p, float(x.r), WIRE, float(x.k) * blink(float(x.t) / float(x.of)))
	for x in gates:
		var u := float(x.get("u", 0.0))
		if u > 1.0 and u <= 2.1:
			h.lamp(v3(x.a, 20), 190.0, WIRE, 0.5 * (u - 1.0))
			h.lamp(v3(x.b, 20), 190.0, WIRE, 0.5 * (u - 1.0))
		elif u > 2.1:
			h.lamp(v3((x.a as Vector2).lerp(x.b, 0.5), 20), 400.0, WIRE, 1.0 + 0.3 * sin(t * 50.0))
	# lightning in the walls, for nobody
	var far := fposmod(t * 0.55, 1.0)
	if far < 0.10 + 0.06 * h.wild and stage != "dead":
		var n := hash(int(t * 0.55))
		var a := float(n % 628) * 0.01
		h.lamp(v3(Vector2(cos(a) * 1150.0, sin(a) * 900.0) if stage != "tunnel" else me() + Vector2.from_angle(a) * 420.0, -110.0), 700.0, WIRE, 1.5 * (0.5 + 0.5 * sin(t * 60.0)))

func draw_flat(_ci: CanvasItem):
	pass

# ---------------------------------------------------------- the test player

func bot() -> Array:
	var m := me()
	if on_way():
		var x: float = h.along(m)[0]
		var go_ := ((h.way[mini(int(x / h.WAY) + 3, h.way.size() - 1)] as Vector2) - m).normalized() * 0.8
		for y in gates:
			var c: Vector2 = ((y.a as Vector2) + (y.b as Vector2)) * 0.5
			var far: float = float(h.along(c)[0]) - x if c.distance_to(m) < 420.0 else -1.0
			if far > 0.0 and far < 190.0 and float(y.get("u", 0.0)) > 0.75:
				go_ = -(g.S.velocity as Vector2) * 0.01 if far > 90.0 else -go_
		return [go_, false, false, Vector2.INF]
	if stage != "fight":
		return [Vector2.ZERO, false, false, Vector2.INF]
	var go := Vector2.ZERO
	var dash := false
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
	if heed:
		if glow.z > 0.1:
			var x := m - Vector2(glow.x, glow.y)
			if x.length() < 360.0:
				go += (x.normalized() if x.length() > 4.0 else Vector2.RIGHT) * 3.0
				dash = glow.z > 0.97 and x.length() < 200.0
		for y in marks:
			var x := m - (y.p as Vector2)
			if x.length() < float(y.r) + 45.0:
				go += (x.normalized() if x.length() > 1.0 else Vector2.RIGHT) * (3.0 - float(y.t))
				dash = dash or float(y.t) < 0.1 and x.length() < float(y.r)
		if d.drag.length() > 20.0:
			go -= d.drag.normalized() * 2.0
		for y in rings:
			var far := m.distance_to(y.o) - float(y.r)
			dash = dash or far > 0.0 and far < 60.0
			if far > 0.0 and far < 130.0:
				go = ((y.o as Vector2) - m).normalized() * 3.0
		if move == "curtain" and ms >= 1:                # over its tails, or through at the last
			var x := m - at
			var off := x.dot(way.orthogonal())
			if x.dot(way) > -HEM_BACK - 40.0:
				if not (dead_wing(-1.0) and off < 0.0 or dead_wing(1.0) and off > 0.0):
					go = way.orthogonal() * -signf(off) * (3.0 if absf(off) > 24.0 else 0.0)
				var far := x.dot(way) + HEM_BACK
				dash = dash or ms == 2 and far > 0.0 and far < 60.0 and absf(off) > 60.0
		if move == "whip" and not lanes.is_empty():
			var a := wrapf((m - tail_root()).angle() - float(told.a), -PI, PI)
			var n := (m - tail_root()).normalized().orthogonal()
			go += n * (3.0 if a > 0.0 else -3.0) * (1.0 if absf(a) < 0.23 else -1.0)
			dash = dash or ms == 2 and mt < 0.12 and absf(absf(a) - 0.23) > 0.10
		elif not lane.is_empty():
			var c := Geometry2D.get_closest_point_to_segment(m, lane[0], lane[1])
			var n := ((lane[1] as Vector2) - (lane[0] as Vector2)).normalized().orthogonal()
			if c.distance_to(m) < 130.0:
				go += n * signf((m - c).dot(n) + 0.01) * 3.0
				dash = dash or ms == 2 and at.distance_to(m) < 330.0
		for s in spokes:
			var dir := Vector2.from_angle(float(s[0]))
			var x := m - base
			var a := wrapf(x.angle() - float(s[0]), -PI, PI)
			if absf(a) < PI / spokes.size():             # half way between two of them, and round with them
				var w := float(told.get("w", 0.0))
				go += dir.orthogonal() * (w * x.length() / 260.0 + (PI / spokes.size() - absf(a)) * signf(a) * 1.6)
				dash = dash or s[2] and absf(x.dot(dir.orthogonal())) < 44.0
				if x.length() < 300.0:
					go += x.normalized() * 1.5
	var best := Vector2.INF
	var bd := INF
	for i in range(targets.size()):
		var s: Dictionary = targets[i]
		if s.disabled:
			continue
		var x: Vector2 = (s.p as Vector2) - h.at
		var far := x.distance_to(m) - (400.0 if goals.now().has(i) else 0.0)
		if far < bd:
			bd = far
			best = x
	if best != Vector2.INF:
		var far := best.distance_to(m)
		if far > 260.0:
			go += (best - m).normalized() * 1.1
		elif far < 150.0:
			go -= (best - m).normalized() * 0.6
	if h.rock(m) > -90.0:
		go += h.off(m) * 2.5
	return [go.limit_length(1.0), best != Vector2.INF and best.distance_to(m) < 430.0, dash, best]
