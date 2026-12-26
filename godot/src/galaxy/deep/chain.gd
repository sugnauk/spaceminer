extends RefCounted
## The Chain, once you have shot at it: a hundred jellyfish on one long body, and
## you in the ring of it. It never comes after anybody (flight/drifter.gd has it
## in open space, where it is harmless), so there are three ways out of here: stop
## shooting for CALM seconds and it lets you go; shoot a bright bell out and fly
## through the gap where its threads are dead; or put all its lights out, when it
## comes apart into lengths that each swim off. deep/deep.gd has the ship and
## your tries; haze.gd the cloud; chain_body.gd shapes and draws it. Positions
## count from the middle of the place, y down. It asks the same of the engine as
## moon_worm.gd.
##
## `pools` are five bright bells and the heart in its great bell, two a stage.
## `o` is how its body wants to lie (Body.lie()): most moves only change that, and
## `line` follows. `far[i]` is how far the threads at bell i are flung out.

const Body := preload("res://src/galaxy/deep/chain_body.gd")
const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const Goals := preload("res://src/galaxy/deep/goals.gd")
const Limbs := preload("res://src/art/limbs.gd")

const NAME := "THE CHAIN"
const PINK := Body.PINK
const COL := Color(0.80, 0.50, 1.0)
const DEATH := ["IT COMES APART", "Every length of it swims off by itself"]
const RISE := [[], ["IT PULLS TOGETHER", "Its ring can close on itself now"], ["IT LOOKS AT YOU", "One bright bell left, and the light in its mouth"]]
const WAY_IN := "It is drawing its ring round you"
const BLOWS := {}

const SPOTS := 6
const CLUSTERS := [0, 2, 4, 6, 8, 10]     # (goals.gd counts in pairs)
const SETS := [[0, 1], [2, 3], [4, 5]]
const LIT := [10, 24, 17, 31, 13]        # which bell each of the first five is
const HEART := 5
const WAY := -1.0
const REACH := 90.0
const EDGE_T := 2.0
const EDGE_K := 1.35
const HIDE := 0.05
const CLENCH := 0.45
const OPEN := 1.6
const PHASES := [1.0, 0.667, 0.334]
const WIDE := 770.0               # half its ring at rest
const SKIN := 58.0                # as near as you get to its body
const MOUTH := 150.0              # half as wide as its great bell reaches
const CALM := 13.0                # s without a shot of yours and it lets you go
const PHASE_WARN := 0.10
const SEQS := [
	[["rain", "run", "draw"], ["lunge", "rain", "draw"], ["squeeze", "run", "draw"], ["lunge", "squeeze", "draw"]],
	[["clap", "rain", "draw"], ["shed", "run", "draw"], ["lunge", "clap", "draw"], ["squeeze", "shed", "lunge", "draw"]],
	[["clap", "lunge", "draw"], ["run", "shed", "draw"], ["rain", "clap", "squeeze", "draw"]],
]
const HINTS := {
	"run": "A light is running down its body, and the threads lash out as it goes by. Dash through",
	"rain": "Those bells are filling. Find the gap in what they spit",
	"lunge": "Its great bell is drawing back. Get off its line",
	"squeeze": "The ring is closing. Stay in the middle of it",
	"clap": "Two sides are coming together. Get on the line of light",
	"shed": "Some of its bells have let go. They burst: shoot them or keep away",
	"draw": "It draws you in, and its lights are open. Shoot the gold ones",
}
const AGAIN := ["Hold your fire and it will let you go", "Where a bright bell is out the threads are dead. You can fly out there", "The gold lights take a shot in full, whatever it is doing"]

var d                             # deep.gd
var g
var h                             # haze.gd
var rng := RandomNumberGenerator.new()
var goals: Goals
var t := 0.0
var stage := "tunnel"             # tunnel (it closes round you), fight, calm (it lets you go), dying, dead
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
var breathe := 1.2
var open_t := 0.0
var flash := 0.0
var hot := {}
var edge := 0.0
var tension := 0.0
var trace: Array = []
var told := {}
var hinted := {}
var quiet := 0.0                  # s since you last shot at it

var line: Array = []              # its body, Body.POINTS places
var o := {}                       # how it lies ...
var to := {}                      # ... and what it is on its way to
var ease := 2.2
var turn := 0.05                  # how fast the ring is to go round ...
var turn_now := 0.05              # ... and does
var reach := 1.2
var reach_to := 1.2
var vel := {}                     # how fast each part of `o` goes (Body.glide())
var soft: Array = []              # its body a moment ago
var hq_soft := Vector3.ZERO
var neck := {}
var lash := {}                    # how far out the threads at a bell really are, more than `reach`
var pull_now := 3.0
var lit := {}                     # `glow` as you see it
var hq := Vector3.ZERO            # the middle of its great bell's mouth
var hv := Vector3.ZERO
var h_to := Vector3.ZERO
var face := Vector3(0, 1, 0)
var face_to := Vector3(0, 1, 0)
var face_mid := Vector3(0, 1, 0)
var pull := 3.0
var jaw := 0.4                    # how far its arms are spread
var jaw_to := 0.4
var loose := false                # the bell is away from its place in the ring
var far := {}
var glow := {}
var lane: Array = []
var marks: Array = []
var runs: Array = []              # {u, v, id}: lights on their way down it
var drops: Array = []             # {p, v, t, of, id}
var mines: Array = []             # {p, v, t, k, id}
var bits: Array = []              # {p, v, t, k, a}
var flares: Array = []
var parts: Array = []             # {off, v}: its lengths, as they part

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 100100
	size_up(d.tier)
	o = {"c": Vector2(0, -20), "rx": WIDE * 1.45, "ry": WIDE * 1.45, "a0": 2.35, "way": WAY, "gap": 1.9, "curl": 880.0, "fold": 0.0, "fold_a": 0.0, "high": 26.0}
	to = {"c": Vector2(0, -20), "rx": WIDE, "ry": WIDE, "gap": 1.12, "fold": 0.0}
	_rest()
	hq = h_to
	hq_soft = hq
	face = face_to
	face_mid = face_to
	_lay(1.0)

func size_up(tier: int):
	var dps: float = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 76.0 * sqrt(dps * normal)
	hp = top
	goals = Goals.new(self, SETS, "draw")
	pools = []
	for i in range(SPOTS):
		pools.append(top / SPOTS)

# ----------------------------------------------- what the engine asks of it

func spots() -> int:
	return SPOTS

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_name(i: int) -> String:
	return "BRIGHT BELL" if i < HEART else "HEART"

func spot_left(i: int) -> float:
	return clampf(float(pools[i]) / maxf(1.0, top / SPOTS), 0.0, 1.0)

func spot_hit(i: int, amt: float):
	wound(i, amt)

func dots() -> Array:
	return range(SPOTS).map(func(i): return spot_left(i))

func on_way() -> bool:
	return stage == "tunnel"

func tender(k: int) -> bool:
	return k >= 0 and k < SPOTS and (open_t > 0.0 or goals.down or goals.now().has(k))

func blocks(_at: Vector2) -> bool:
	return false

func back_at() -> Vector2:
	return Vector2(0, 60)

func door() -> Vector2:
	return Vector2.INF

## Out through a gap in it, or past where it was.
func gone_out(m: Vector2) -> bool:
	return stage in ["fight", "calm"] and m.length() > 1200.0

func bright() -> float:
	return 1.0

func eye() -> Vector2:
	return Vector2(0, -60.0) if stage != "dead" else Vector2.INF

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

func mark_k(m: Dictionary) -> float:
	return clampf(float(m.t) / float(m.of), 0.0, 1.0)

# ---------------------------------------------------------------- where it is

## The bells whose threads are dead: the ones either side of a bright one that is out.
func dead() -> Dictionary:
	var out := {}
	if stage in ["dying", "dead"]:
		return out
	for c in range(HEART):
		if not alive(c):
			for k in [-1, 0, 1]:
				out[int(LIT[c]) + k] = true
	return out

func bell_at(i: int) -> Vector3:
	return Body.bell(line, i, WAY, 1.0)

func heart_at() -> Vector3:
	return Body.heart({"p": hq, "face": face}, 1.0)

func spot3(c: int) -> Vector3:
	return heart_at() if c == HEART else bell_at(LIT[c])

func spot_at(c: int) -> Vector2:
	return Eater.flat(spot3(c))

## The place in its ring where the great bell hangs when it wants nothing.
func _rest():
	var a := float(o.a0) - WAY * 0.10
	var at := (o.c as Vector2) + Vector2(cos(a) * float(o.rx), sin(a) * float(o.ry))
	var look := (me() - at).normalized()
	var inn := ((o.c as Vector2) - at).normalized()
	look = inn if look.dot(inn) < 0.35 else look
	h_to = v3(at + inn * 215.0, 40.0 + 12.0 * sin(t * 0.7))
	face_to = v3(look, 0.18).normalized()

func _lay(k: float, dt := 0.0):
	var want := Body.lie(o.merged({"t": t}, true))
	if dt <= 0.0:
		neck = {}
	Body.lead(want, hq, face, 1.0, neck, dt)
	if line.is_empty():
		line = want
		return
	for i in range(line.size()):                     # (its neck keeps up with the great bell, the rest comes after)
		line[i] = (line[i] as Vector3).lerp(want[i], lerpf(1.0, k, smoothstep(0.0, 9.0, i)))

## The nearest of it on your plane: [where, how far along, how far off].
func near(m: Vector2) -> Array:
	var best := INF
	var at := Vector2.ZERO
	var u := 0.0
	for i in range(0, line.size() - 2, 2):
		var a := v2(line[i])
		var b := v2(line[i + 2])
		var q := Geometry2D.get_closest_point_to_segment(m, a, b)
		var off := q.distance_squared_to(m)
		if off < best:
			best = off
			at = q
			u = (i + (2.0 * q.distance_to(a) / maxf(1.0, a.distance_to(b)))) / (line.size() - 1)
	return [at, u, sqrt(best)]

static func bell_near(u: float) -> int:
	return clampi(roundi((u - Body.FIRST) / (Body.LAST - Body.FIRST) * (Body.BELLS - 1)), 0, Body.BELLS - 1)

func inside_ring(m: Vector2) -> bool:
	var ring := PackedVector2Array()
	for i in range(0, int(Body.RING * (Body.POINTS - 1)) + 1, 4):
		ring.append(v2(line[i]))
	return Geometry2D.is_point_in_polygon(m, ring)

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
	for k in glow.keys():
		glow[k] = float(glow[k]) - dt * 2.2
		if float(glow[k]) <= 0.0:
			glow.erase(k)
	for k in far.keys():
		far[k] = float(far[k]) - dt * 2.6
		if float(far[k]) <= 0.0:
			far.erase(k)
	tension = move_toward(tension, 1.0 if stage == "fight" and quiet < 5.0 else 0.3, dt * 0.5)
	d.drag = Vector2.ZERO
	match stage:
		"tunnel":
			_close(dt)
		"fight":
			_fight(dt)
		"calm":
			_let_go(dt)
		"dying":
			_dying(dt)
	if d.h != h or d.w != self:
		return                      # (out already: tests have no dark)
	_drift(dt)
	h.go(dt)
	for f in [_runs, _drops, _mines]:
		f.call(dt)
		if d.h != h or d.w != self:
			return
	_loose(dt)
	if stage in ["fight", "tunnel", "calm"]:
		_touch()
		if d.h != h or d.w != self:
			return
	_targets()

func _drift(dt: float):
	for key in ["c", "rx", "ry", "gap", "fold"]:
		Body.glide(o, vel, key, to[key], ease, dt)
	var own := {"turn": turn_now, "jaw": jaw, "reach": reach}
	Body.glide(own, vel, "turn", turn, 2.5, dt)
	Body.glide(own, vel, "jaw", jaw_to, 4.0, dt)
	Body.glide(own, vel, "reach", reach_to, 3.0, dt)
	turn_now = own.turn
	jaw = own.jaw
	reach = own.reach
	o.a0 = wrapf(float(o.a0) + turn_now * dt, 0.0, TAU)
	if not loose:
		_rest()
	pull_now = lerpf(pull_now, pull, 1.0 - exp(-dt * 9.0))
	hv += ((h_to - hq) * pull_now * pull_now - hv * 1.9 * pull_now) * dt
	hq += hv * dt
	var k := 1.0 - exp(-dt * 5.5)
	face_mid = face_mid.slerp(face_to, k).normalized()
	face = face.slerp(face_mid, k).normalized()
	_lay(1.0 - exp(-dt * 7.0), dt)
	for b in far:
		lash[b] = lash.get(b, 0.0)
	for b in lash.keys():                            # out in a sixth of a second, and back
		Body.glide(lash, vel, b, 2.7 if float(far.get(b, 0.0)) > 0.5 else 0.0, 9.0, dt)
		if not far.has(b) and absf(float(lash[b])) < 0.01:
			lash.erase(b)
			vel.erase(b)
	Body.trail(soft, line, dt)
	hq_soft = hq_soft.lerp(hq, 1.0 - exp(-dt * 4.0))
	Body.kindle(lit, glow, dt)

func light(at: Vector3, r: float, k: float, of := 0.6, col := PINK):
	flares.append({"p": at, "r": r, "k": k, "t": of, "of": of, "col": col})

## k: 0, 1 a scrap of skin, 2 a drop of light.
func bit(at: Vector3, v: Vector3, k: int):
	if bits.size() < 40:
		bits.append({"p": at, "v": v, "k": k, "t": 0.0, "a": rng.randf() * TAU})

func _loose(dt: float):
	for i in range(bits.size() - 1, -1, -1):
		var c: Dictionary = bits[i]
		c.t = float(c.t) + dt
		c.v = (c.v as Vector3) * (1.0 - 0.8 * dt)
		c.p = (c.p as Vector3) + (c.v as Vector3) * dt
		if float(c.t) > 2.6:
			bits.remove_at(i)
	for i in range(flares.size() - 1, -1, -1):
		flares[i].t = float(flares[i].t) - dt
		if float(flares[i].t) <= 0.0:
			flares.remove_at(i)

# ------------------------------------------------------ what it sends at you

## A light runs down it from u; what hangs there lashes in as it goes by.
func _runs(dt: float):
	for i in range(runs.size() - 1, -1, -1):
		var s: Dictionary = runs[i]
		s.u = float(s.u) + float(s.v) * dt
		var b := bell_near(float(s.u))
		if float(s.u) > Body.FIRST and float(s.u) < 0.80:
			if int(s.at) != b:
				s.at = b
				glow[b] = 1.0
				if not dead().has(b):
					far[b] = 1.0
					light(bell_at(b), 420.0, 0.9, 0.5, COL)
					if b % 5 == 0:
						g.audio.play("ray_strike", h.at + v2(bell_at(b)), -8.0, 1.5)
		if float(s.u) > 0.95 or float(s.u) < 0.02:
			d.passed(str(s.id))
			runs.remove_at(i)
	if runs.is_empty() or stage != "fight":
		return
	for b in far:
		if flung(int(b)) > reach + 1.2 and lash_near(int(b), me()) < 34.0:
			var from := v2(Body.at(line, Body.bell_u(int(b))))
			d.blow(0.17, from, str(runs[0].id), (me() - from).normalized() * 330.0, "STUNG")
			return

## How near you are to the threads at bell b as they are flung out.
func lash_near(b: int, m: Vector2) -> float:
	var u := Body.bell_u(b)
	var a := v2(Body.at(line, u))
	return Geometry2D.get_closest_point_to_segment(m, a, a + v2(Body.inward(line, u, WAY)) * Body.sting(b, 1.0, flung(b))).distance_to(m)

func flung(b: int) -> float:
	return reach + maxf(0.0, float(lash.get(b, 0.0)))

func _drops(dt: float):
	for i in range(drops.size() - 1, -1, -1):
		var s: Dictionary = drops[i]
		s.t = float(s.t) + dt
		if float(s.t) < 0.0:
			continue
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		if stage == "fight" and (s.p as Vector2).distance_to(me()) < 27.0:
			d.blow(0.12, (s.p as Vector2) - (s.v as Vector2) * 0.1, str(s.id), (s.v as Vector2) * 0.5)
			if i < drops.size():
				drops.remove_at(i)
			return
		if float(s.t) > float(s.of):
			drops.remove_at(i)

func _mines(dt: float):
	for i in range(mines.size() - 1, -1, -1):
		var s: Dictionary = mines[i]
		s.t = float(s.t) + dt
		var off := me() - (s.p as Vector2)
		s.v = (s.v as Vector2).lerp(off.normalized() * (120.0 + 14.0 * p), minf(1.0, dt * 1.1))
		for q in mines:                                         # each keeps to itself
			var x := (s.p as Vector2) - (q.p as Vector2)
			if q != s and x.length() < 120.0:
				s.v += x.normalized() * 220.0 * dt
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		if off.length() < 52.0 or float(s.t) > 8.5 or float(s.k) <= 0.0 or stage != "fight":
			mines.remove_at(i)
			_pop(s)
			if off.length() < 88.0 and stage == "fight":
				d.blow(0.15, s.p, str(s.id), off.normalized() * 360.0, "STUNG")
				return

func _pop(s: Dictionary):
	g.blasts.shock((s.p as Vector2) + h.at, 130.0, 0.4, PINK)
	light(v3(s.p, 10), 320.0, 1.2, 0.4)
	for k in range(4):
		bit(v3(s.p), Vector3(rng.randf_range(-160, 160), rng.randf_range(-160, 160), rng.randf_range(0, 140)), k % 3)
	g.audio.play("ray_strike", h.at + (s.p as Vector2), -4.0, 1.7)

# ------------------------------------------------------------- it closes, it opens

func _close(_dt: float):
	if once("in"):
		d.roar(0.6)
	d.safe_t = maxf(d.safe_t, 0.3)
	if mt > 2.0:
		begin()

func begin():
	stage = "fight"
	move = "arrive"
	ms = 0
	mt = 0.0
	quiet = 0.0
	told = {}
	for k in to:
		o[k] = to[k] if d.g.smoke else o[k]
	if not g.smoke:
		g.zoom_target = 0.64

func phase() -> int:
	return 0 if left() > 4 else 1 if left() > 2 else 2

func _fight(dt: float):
	quiet = 0.0 if g.dogfight.trigger_held else quiet + dt
	if quiet > CALM and not goals.down:
		_soothe()
		return
	if quiet < 0.5:
		hinted.erase("calm")
	elif quiet > 5.5 and once_ever("calm"):
		d.hint("It is slowing down. Keep holding your fire")
	if move == "":
		breathe -= dt
		if breathe <= 0.0 and quiet < CALM * 0.6:      # (it starts nothing new while you leave it be)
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
	if HINTS.has(what) and once_ever(what):
		d.hint(HINTS[what])

func to_ms(k: int):
	ms = k
	mt = 0.0

func done(rest := 0.5):
	move = ""
	lane = []
	marks = []
	breathe = rest
	open_t = 0.0
	goals.up()
	_ease_back()
	d.landed = {}

func _ease_back():
	to = {"c": Vector2(0, -20), "rx": WIDE, "ry": WIDE, "gap": 1.12, "fold": 0.0}
	ease = 2.2
	turn = 0.05 + 0.02 * p
	reach_to = 1.2
	loose = false
	pull = 3.0
	jaw_to = 0.4

func again():
	seq = []
	si = 0
	last = -1
	runs = []
	drops = []
	mines = []
	far = {}
	done(2.0)

func _m_arrive(_dt: float):
	if ms == 0:
		if mt > 0.5:
			d.title(NAME)
			d.sub_s = "It only wants you to stop"
			d.roar(0.9)
			for i in range(Body.BELLS):
				glow[i] = 1.0
			to_ms(1)
	elif mt > 2.0:
		d.hint("Hold your fire and it will let you go. Or shoot out the gold bells", "ways")
		done(0.6)

func _m_reel(_dt: float):
	o.high = 26.0 + 60.0 * maxf(0.0, 1.0 - mt)
	reach_to = 0.4
	turn = 0.5 * sin(mt * 7.0)
	if fposmod(mt, 0.1) < _dt:
		glow[rng.randi() % Body.BELLS] = 1.0
	d.rumble(1.2)
	if mt > 1.9:
		o.high = 26.0
		done(0.2)

## Lights run down it from the front, one after another, and later up it as well.
func _m_run(_dt: float):
	var n := 2 + mini(p, 1)
	if ms == 0:
		reach_to = 0.55
		jaw_to = 1.0
		to.rx = WIDE * 0.84
		to.ry = WIDE * 0.84
		if once("g"):
			d.growl()
		if fposmod(mt, 0.12) < _dt:
			light(hq, 520.0, 0.5 + 0.5 * mt, 0.2)
		if mt > tell * 1.1:
			to_ms(1)
	elif ms == 1:
		var k := int(told.get("n", 0))
		if k < n and mt > k * 1.45:
			told["n"] = k + 1
			var back := p > 0 and k % 2 == 1
			runs.append({"u": 0.80 if back else Body.FIRST, "v": (-1.0 if back else 1.0) * (0.25 + 0.03 * p), "at": -1, "id": "run%d" % k})
			g.audio.play("warp", h.at + v2(hq), -2.0, 1.3)
		if k >= n and runs.is_empty():
			done(0.35)

## Nine bells next to each other fill and spit straight across, but for one of them.
func _m_rain(_dt: float):
	var n := 3 + mini(p, 1)
	if ms == 0:
		if once("pick"):
			var c := bell_near(near(me())[1]) if int(told.get("n", 0)) == 0 else rng.randi_range(9, 30)
			told["b"] = clampi(c, 9, 30)
			told["hole"] = rng.randi_range(-2, 2)
			d.growl()
		for k in range(-4, 5):
			if k != int(told.hole):
				glow[int(told.b) + k] = minf(1.0, mt * 1.6)
		if mt > tell * (0.95 if int(told.get("n", 0)) == 0 else 0.7):
			var k := int(told.get("n", 0))
			told["n"] = k + 1
			var gone := dead()
			var mid := v2(Body.at(line, Body.bell_u(int(told.b))))
			var aim := (me() + (g.S.velocity as Vector2) * 0.3 - mid).normalized()
			for j in range(-4, 5):
				var b := int(told.b) + j
				if j == int(told.hole) or gone.has(b):
					continue
				var from := v2(Body.at(line, Body.bell_u(b)))
				for x in range(2):
					drops.append({"p": from, "v": aim * (430.0 + 25.0 * p), "t": -0.15 * x, "of": 4.4, "id": "rain%d" % k})
			light(v3(mid, 20), 700.0, 1.0, 0.5)
			g.audio.play("ray_strike", h.at + mid, 0.0, 0.8)
			told.erase("pick")
			to_ms(1)
	elif mt > 0.55:
		if int(told.n) < n:
			to_ms(0)
		elif mt > 2.4:
			for k in range(n):
				d.passed("rain%d" % k)
			done(0.2)

## Its great bell comes across the ring at you, mouth first.
func _m_lunge(_dt: float):
	var n := 1 + mini(p, 2)
	loose = true
	if ms == 0:
		if once("aim"):
			told["from"] = hq
		jaw_to = 0.0
		pull = 4.0
		var way := me() - v2(told.from)
		if mt < tell * 0.60:
			told["dir"] = (me() + (g.S.velocity as Vector2) * 0.2 - v2(hq)).normalized()
		face_to = v3(told.dir)
		h_to = v3(v2(told.from) - way.normalized() * 110.0, 20.0)
		lane = [v2(hq), v2(hq) + (told.dir as Vector2) * 1350.0, clampf(mt / tell, 0.0, 1.0)]
		if once("g%d" % int(told.get("n", 0))):
			d.growl()
		if mt > tell:
			told["n"] = int(told.get("n", 0)) + 1
			told["x"] = 0.0
			told["a"] = v2(hq)
			d.roar(0.8)
			g.audio.play("warp", h.at + v2(hq), 2.0, 0.6)
			to_ms(1)
	elif ms == 1:
		jaw_to = 1.0
		pull = 12.0
		told["x"] = minf(1250.0, float(told.x) + 1650.0 * _dt)
		var at := (told.a as Vector2) + (told.dir as Vector2) * float(told.x)
		at = at.limit_length(620.0) if at.length() > 620.0 and at.dot(told.dir) > 0.0 else at
		h_to = v3(at, 10.0)
		face_to = v3(told.dir)
		if (me() - v2(hq)).dot(told.dir) > -150.0 and Geometry2D.get_closest_point_to_segment(me(), v2(hq) - (told.dir as Vector2) * 90.0, v2(hq) + (told.dir as Vector2) * 150.0).distance_to(me()) < MOUTH * 0.82:
			d.blow(0.26, v2(hq) - (told.dir as Vector2) * 60.0, "lunge%d" % int(told.n), (told.dir as Vector2) * 480.0 + (told.dir as Vector2).orthogonal() * 200.0 * signf((me() - v2(hq)).cross(told.dir) + 0.01) * -1.0)
			if move != "lunge":
				return
		if mt > 0.95:
			lane = []
			d.passed("lunge%d" % int(told.n))
			d.quake(5.0)
			to_ms(2)
	elif ms == 2:                                          # it hangs there, winded
		pull = 2.6
		jaw_to = 0.7
		if mt > (0.55 if int(told.n) < n else 1.5):
			if int(told.n) < n:
				told.erase("aim")
				tell = 0.8
				to_ms(0)
			else:
				loose = false
				done(0.5)

## The whole ring draws in with its threads out, somewhere other than where you are.
func _m_squeeze(_dt: float):
	if ms == 0:
		if once("g"):
			d.growl()
			told["c"] = (me() * -0.35 + Vector2.from_angle(rng.randf() * TAU) * 90.0).limit_length(230.0)
		reach_to = 1.35
		for i in range(9, 33, 2):
			glow[i] = maxf(float(glow.get(i, 0.0)), 0.5)
		if mt > tell:
			to_ms(1)
	elif ms == 1:
		to.c = told.c
		to.rx = WIDE * (0.60 - 0.03 * p)
		to.ry = WIDE * (0.60 - 0.03 * p)
		ease = 1.7
		turn = 0.32
		d.rumble(1.0)
		if mt > 1.0:
			_combed("squeeze", 0.18)
			if move != "squeeze":
				return
		if mt > 3.0:
			d.passed("squeeze")
			to_ms(2)
	elif mt > 0.9:
		to.c = Vector2(0, -20)
		done(0.3)

## Two sides of it come together. Only the line between its two ends is free.
func _m_clap(_dt: float):
	if ms == 0:
		if once("pick"):
			o.fold_a = me().angle() + PI / 2 + rng.randf_range(-0.35, 0.35)
			d.growl()
		to.fold = 0.10
		turn = 0.0
		reach_to = 1.3
		for i in range(8, 34):
			if fposmod(mt * 9.0 + i, 3.0) < 0.3:
				glow[i] = 0.8
		if mt > tell * 1.15:
			g.audio.play("warp", h.at, 3.0, 0.45)
			to_ms(1)
	elif ms == 1:
		to.fold = 0.62
		ease = 2.6
		d.rumble(1.4)
		if mt > 0.65:
			_combed("clap", 0.22)
			if move != "clap":
				return
		if mt > 1.9:
			d.quake(8.0)
			d.passed("clap")
			to_ms(2)
	elif mt > 0.8:
		done(0.35)

## You are in among its threads.
func _combed(id: String, share: float):
	var q := near(me())
	var b := bell_near(q[1])
	if not dead().has(b) and float(q[1]) < 0.80 and float(q[2]) < Body.sting(b, 1.0, reach) * 0.92:
		d.blow(share, q[0], id, (me() - (q[0] as Vector2)).normalized() * 380.0, "STUNG")

## Bells let go of it and swim after you.
func _m_shed(_dt: float):
	if ms == 0:
		if once("g"):
			d.growl()
		reach_to = 0.4
		if mt > tell * 0.8:
			for k in range(4 + p):
				var b := 9 + (k * 5 + rng.randi() % 3) % 24
				var at := v2(Body.at(line, Body.bell_u(b)))
				glow[b] = 1.0
				mines.append({"p": at, "v": -at.normalized() * 260.0, "t": -0.2 * k, "k": top / SPOTS * 0.06, "id": "shed%d" % k})
			g.audio.play("ray_strike", h.at, 0.0, 0.7)
			to_ms(1)
	elif mt > 2.6 and (mines.is_empty() or mt > 5.0):
		for k in range(4 + p):
			d.passed("shed%d" % k)
		done(0.2)

## Its mouth is wide open and it draws the cloud in, and you: all its lights are bare.
func _m_draw(_dt: float):
	if ms == 0:
		jaw_to = 1.0
		if once("g"):
			d.roar(0.7)
		if mt > (0.4 if goals.owed else tell * 0.75):
			open_t = goals.open(4.6 - 0.2 * p)
			g.audio.play("warp", h.at + v2(hq), 1.0, 0.35)
			to_ms(1)
	elif ms == 1:
		if goals.down:                                       # it hangs slack
			turn = 0.0
			reach_to = 0.25
			to.rx = WIDE * 1.08
			to.ry = WIDE * 0.94
			o.high = lerpf(float(o.high), 70.0, 0.02)
			jaw_to = 0.6 + 0.4 * sin(mt * 5.0)
		else:
			jaw_to = 1.0
			reach_to = 0.45
			h.suck = lerpf(h.suck, 0.8, 0.05)
			var way := v2(hq) + v2(face) * 60.0 - me()
			d.drag = way.normalized() * (120.0 + 18.0 * p) * clampf(way.length() / 200.0, 0.0, 1.0)
			d.rumble(0.6)
			if way.length() < 120.0:
				d.blow(0.24, v2(hq) - v2(face) * 60.0, "draw", v2(face) * 700.0, "SPAT OUT")
				if move != "draw":
					return
		if open_t <= 0.0:
			o.high = 26.0
			d.passed("draw")
			to_ms(2)
	elif mt > 0.35:
		done(0.4)

# ------------------------------------------------------- it against you, you against it

## Its body stops you, but where its threads are dead it lets you through.
func _touch():
	var m := me()
	var q := near(m)
	var b := bell_near(q[1])
	var off: float = q[2]
	if stage == "calm" or float(q[1]) > Body.LAST or float(q[1]) < 0.02:
		return
	if dead().has(b) and stage == "fight":
		if off < 120.0 and once_ever("gap"):
			d.hint("Its threads are dead here. Fly out, if you want to")
		return
	var into := v2(Body.inward(line, float(q[1]), WAY))
	var out := not inside_ring(m)
	if out and off < 460.0 and m.length() > 300.0:            # through it, or it passed over you: back in
		d.shove(((q[0] as Vector2) + into * SKIN - m).limit_length(18.0), into)
	elif off < SKIN:
		d.shove((m - (q[0] as Vector2)).normalized() * minf(SKIN - off, 18.0), (m - (q[0] as Vector2)).normalized())
	else:
		return
	if not d.landed.has("rub") and not d.gone():
		d.landed["rub"] = true
		d.hurt(0.02, (q[0] as Vector2) + h.at)

## Which part of it a round at `at` meets: -2 none, a light, SPOTS for the rest, over 100 a loose bell.
func struck(at: Vector2) -> int:
	if stage in ["tunnel", "dead", "dying", "calm"]:
		return -2
	for i in range(mines.size()):
		if (mines[i].p as Vector2).distance_to(at) < 40.0:
			return 100 + i
	var gold: Array = goals.now()
	var best := INF
	var on := -2
	for c in range(SPOTS):
		if not alive(c) or not (gold.has(c) or goals.down):
			continue
		var x := minf(spot_at(c).distance_to(at), v2(spot3(c)).distance_to(at))
		if x < (92.0 if c == HEART else 74.0) and x < best:
			best = x
			on = c
	if on >= 0:
		return on
	if v2(heart_at()).distance_to(at) < 150.0:
		return SPOTS
	if at.length() < 330.0 or loose and at.length() < 500.0:
		return -2
	var q := near(at)
	return SPOTS if float(q[2]) < 26.0 or float(q[2]) < 110.0 and not inside_ring(at) else -2

func shot(i: int, amt: float):
	quiet = 0.0
	if i >= 100:
		if i - 100 < mines.size():
			mines[i - 100].k = float(mines[i - 100].k) - amt
		return
	if stage != "fight":
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	if goals.down or open_t > 0.0 and i == SPOTS:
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
	quiet = 0.0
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

func _burst(c: int):
	flash = 1.0
	var at3 := spot3(c)
	var at := Eater.flat(at3)
	for k in range(18):
		g.fx_spark(at + h.at + Vector2.from_angle(k * 2.4) * (10.0 + k * 3.0), PINK, 9.0)
	g.blasts.add(at + h.at, 50.0)
	g.blasts.shock(at + h.at, 280.0, 0.7, COL)
	light(at3, 700.0, 1.8, 0.9)
	for i in range(12):
		bit(at3, Vector3(rng.randf_range(-260, 260), rng.randf_range(-260, 260), rng.randf_range(0, 260)), i % 3)
	for i in range(Body.BELLS):
		glow[i] = 0.8
	d.quake(8.0)
	d.roar(0.8)
	g.audio.play("break", h.at + at, 2.0, 0.8)
	if left() > 0:
		d.say("BELL OUT" if c < HEART else "HEART OUT", at)
	goals.broke(c)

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

func _still():
	runs = []
	drops = []
	mines = []
	far = {}
	marks = []
	lane = []
	open_t = 0.0
	goals.up()
	d.drag = Vector2.ZERO

## You stopped, so it does.
func _soothe():
	stage = "calm"
	move = ""
	mt = 0.0
	told = {}
	_still()
	_ease_back()
	d.title("IT LETS YOU GO")
	d.sub_s = "It never wanted anything else"
	for i in range(Body.BELLS):
		glow[i] = 1.0

func _let_go(_dt: float):
	d.safe_t = maxf(d.safe_t, 0.5)
	to.gap = 2.4
	to.rx = WIDE * 1.25
	to.ry = WIDE * 1.25
	turn = 0.10
	reach_to = 0.7
	if fposmod(mt, 0.11) < _dt:
		glow[int(mt / 0.11) % Body.BELLS] = 1.0
	if mt > 5.5 and once("out"):
		d.leave("calm")

func _die():
	stage = "dying"
	move = ""
	ms = 0
	mt = 0.0
	told = {}
	_still()
	_ease_back()
	loose = true
	h_to = hq
	d.roar(1.2)
	d.quake(10.0)
	parts = []
	var cut := -1
	for k in range(Body.SEGS):
		if k in [0, 3, 5, 8, 10]:
			cut += 1
			var mid := v2(line[mini(k + 1, Body.SEGS - 1) * Body.KN]).normalized()
			parts.append({"v": v3(mid.rotated(0.35 * (1 if cut % 2 == 0 else -1)), 0.05) * (120.0 + 22.0 * cut), "off": Vector3.ZERO, "from": k})

## It parts where its bells are out, they light again, and each length swims off its own way.
func _dying(dt: float):
	d.safe_t = maxf(d.safe_t, 0.5)
	turn = 0.0
	reach_to = 0.9
	if mt < 1.6 and fposmod(mt, 0.08) < dt:
		glow[rng.randi() % Body.BELLS] = 1.0
	if mt > 1.6:
		if once("part"):
			g.audio.play("warp", h.at, 2.0, 0.6)
			d.hint("None of them is hurt. They were always a hundred, not one")
			for i in range(Body.BELLS):
				glow[i] = 1.0
		for x in parts:
			x.off = (x.off as Vector3) + (x.v as Vector3) * dt * smoothstep(1.6, 4.0, mt) * (1.0 + 0.45 * sin(mt * 2.4 + int(x.from)))
		h_to += face * 130.0 * dt * smoothstep(2.0, 4.5, mt)
		face_to = v3(v2(hq).normalized(), 0.1).normalized()
		if fposmod(mt, 0.2) < dt:
			glow[(int(mt * 5.0) * 7) % Body.BELLS] = 1.0
	if mt > 7.0:
		stage = "dead"
		d.won()

## How far each length of it has drifted from where it was.
func offs() -> Array:
	var out: Array = []
	if parts.is_empty():
		return out
	var x := 0
	for k in range(Body.SEGS):
		while x + 1 < parts.size() and int(parts[x + 1].from) <= k:
			x += 1
		out.append(parts[x].off)
	return out

# --------------------------------------------------------------------- drawing

func look() -> Dictionary:
	var c := v3(h.at)
	var gold: Dictionary = goals.gild()
	var q := {"line": line.map(func(x): return (x as Vector3) + c), "way": WAY, "t": t, "scale": 1.0, "flash": flash * 0.25, "glow": lit, "soft": soft.map(func(x): return (x as Vector3) + c), "dead": dead(), "bright": {}, "gild": {}, "hot": {}, "reach": reach, "far": {}, "off": offs(),
		"head": {"p": hq + c, "drag": ((hq_soft - hq) * 0.6).limit_length(120.0), "face": face, "open": jaw, "sq": 0.6 * sin(t * 1.8), "gild": float(gold.get(int(CLUSTERS[HEART]), 0.0)) if stage == "fight" else 0.0, "hot": float(hot.get(HEART, 0.0)), "dead": not alive(HEART) and not stage in ["dying", "dead"]}}
	for i in range(0, Body.BELLS, 4):
		q.bright[i] = true
	for b in lash:
		q.far[b] = flung(int(b))
	for k in range(HEART):
		q.bright[int(LIT[k])] = true
		if alive(k) and stage == "fight":
			q.gild[int(LIT[k])] = float(gold.get(int(CLUSTERS[k]), 0.0))
			q.hot[int(LIT[k])] = float(hot.get(k, 0.0))
	return q

func draw(v, under: bool):
	if under:
		h.draw_motes(v)
		return
	Body.draw(v, look())

func draw_rest(v):
	var c := v3(h.at)
	for s in drops:
		if float(s.t) >= 0.0:
			var a := float(s.t) * 7.0
			v.put_limb(Body.N + "pearl", v3(s.p, 8.0) + c, Limbs.aim(Vector3(cos(a), sin(a), 0.3)), Vector3(0, 0, 10), 1.15)
	for s in mines:
		var beat := sin(float(s.t) * 6.0)
		var w := Eater.frame(v3((s.v as Vector2).normalized(), 0.35).normalized())
		var k := 0.92 + 0.10 * maxf(0.0, float(s.t) - 7.0) * sin(t * 26.0)
		v.put_limb(Body.N + "gut", v3(s.p) + c, w, Vector3(0, 0, 18), k, 0.3 + 0.2 * beat)
		v.glass = true
		v.put_limb(Body.N + "bell", v3(s.p) + c - w.x * 30.0 * k, Basis(w.x * (1.0 + 0.08 * beat), w.y * (1.0 - 0.1 * beat), w.z), Vector3(-22.5, 0, 0), k)
		v.glass = false
	for k in bits:
		var x := float(k.a) + float(k.t) * 4.0
		v.put_limb(Body.N + ["rag_0", "rag_1", "pearl"][int(k.k)], (k.p as Vector3) + c, Limbs.aim(Vector3(cos(x), sin(x), sin(x * 1.3))), Vector3(0, 0, 7), (0.9 if int(k.k) < 2 else 0.55) * minf(1.0, (2.6 - float(k.t)) * 1.4))

func lamps(v):
	for f in flares:
		var u := float(f.t) / float(f.of)
		h.lamp(f.p, float(f.r), f.col, float(f.k) * u)
		if v != null:
			v.add_light(v2(f.p) + h.at, maxf((f.p as Vector3).z, 40.0), float(f.r) * 0.8, f.col, 0.7 * float(f.k) * u)
	var mouth := hq + face * 40.0
	h.lamp(mouth, 620.0, PINK, 0.8 + 0.4 * jaw)
	h.red = 0.30
	h.red_at = v2(hq)
	if move != "draw":
		h.suck = lerpf(h.suck, 0.0, 0.08)
	for i in range(4, Body.BELLS, 5):
		h.lamp(bell_at(i), 470.0, COL, 0.62 + 0.5 * float(lit.get(i, 0.0)))
	if v == null:
		return
	v.add_light(v2(mouth) + h.at, mouth.z + 40.0, 420.0, PINK, 0.9 + 0.5 * jaw)
	for i in range(5):
		var b := bell_at(8 + i * 6)
		v.add_light(v2(b) + h.at, 60.0, 400.0, COL, 0.7)
	for c in goals.now():
		if c != HEART:
			v.add_light(spot_at(c) + h.at, 50.0, 240.0, Color(1.0, 0.72, 0.25), 1.1)
			h.lamp(spot3(c), 380.0, Color(1.0, 0.70, 0.28), 0.9)

func draw_flat(ci: CanvasItem):
	# the line that is free as two sides come together
	if move == "clap" and ms < 2:
		var ax := Vector2.from_angle(float(o.fold_a))
		var k := clampf(mt / 0.5, 0.0, 1.0) if ms == 0 else clampf(1.9 - mt, 0.0, 1.0)
		for i in range(-9, 10):
			var a: Vector2 = h.at + (o.c as Vector2) + ax * (i * 88.0 - 26.0)
			ci.draw_line(a, a + ax * 52.0, Color(0.72, 0.95, 1.0, 0.85 * k * (0.6 + 0.4 * sin(t * 9.0 - absf(i)))), 9.0)

# ---------------------------------------------------------- the test player

func bot() -> Array:
	var m := me()
	if stage in ["dying", "dead", "calm", "tunnel"]:
		return [Vector2.ZERO, false, false, Vector2.INF]
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
	var go := Vector2.ZERO
	var want := Vector2(150.0 * sin(t * 0.5), 60.0 + 120.0 * cos(t * 0.4))
	for c in goals.now():                            # in reach of a light
		var at := spot_at(c)
		if at.distance_to(m) < want.distance_to(m) + 500.0 or c == goals.now()[0]:
			want = at - (at - v2(hq + face * 420.0) if c == HEART else at).normalized() * 335.0
	var dash := false
	if heed:
		match move:
			"lunge":
				if told.has("dir"):
					var s := signf((m - v2(hq)).cross(told.dir) + 0.01)
					want = m + (told.dir as Vector2).orthogonal() * s * -300.0
					if want.length() > 560.0:
						want = m + (told.dir as Vector2).orthogonal() * s * 300.0
					var ahead := (m - v2(hq)).dot(told.dir)
					dash = ms == 1 and ahead > -60.0 and ahead < 400.0
			"squeeze":
				want = told.get("c", Vector2.ZERO) if ms < 2 else want
			"clap":
				var ax := Vector2.from_angle(float(o.fold_a))
				want = (o.c as Vector2) + ax * clampf(m.dot(ax), -200.0, 200.0)
			"draw":
				want = v2(hq) + v2(face) * 390.0 if p == 2 or v2(hq).distance_to(m) < 330.0 else want
			"run":
				want = (o.c as Vector2) + (want - (o.c as Vector2)).limit_length(300.0)
				for b in far:
					if flung(int(b)) > reach + 1.2 and lash_near(int(b), m) < 70.0:
						dash = true
		for s in drops:
			var x := m - (s.p as Vector2)
			var side := x - (s.v as Vector2).normalized() * x.dot((s.v as Vector2).normalized())
			if x.length() < 230.0 and x.dot(s.v) > 0.0 and side.length() < 64.0:
				go += (side.normalized() if side.length() > 3.0 else (s.v as Vector2).normalized().orthogonal()) * 1.2
				dash = dash or x.length() < 70.0 and side.length() < 30.0
		for s in mines:
			var x := m - (s.p as Vector2)
			if x.length() < 220.0:
				go += x.normalized() * 1.5
	want = want.limit_length(WIDE - 90.0)                # (or it strays out through a gap)
	go += ((want - m) / 70.0).limit_length(1.5)
	var best := Vector2.INF
	var bd := INF
	for s in mines:
		if (s.p as Vector2).distance_to(m) < 330.0 and (s.p as Vector2).distance_to(m) < bd:
			bd = (s.p as Vector2).distance_to(m)
			best = s.p
	if best == Vector2.INF:
		for s in targets:
			if not s.disabled and ((s.p as Vector2) - h.at).distance_to(m) < bd:
				best = (s.p as Vector2) - h.at
				bd = best.distance_to(m)
	return [go.limit_length(1.0), best != Vector2.INF, dash, best]
