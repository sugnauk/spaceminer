extends RefCounted
## The Moon drinker, a jellyfish that has sat down on a small moon, cracked it
## and is drinking what is melted inside. It never leaves its hole: the ground
## is what it fights with. deep/deep.gd has the ship and your tries; wound.gd
## the moon; drinker_body.gd draws it. Positions count from the middle of the
## place, y down; heights from your plane, the ground at Wound.GROUND. It asks
## the same of the engine as moon_worm.gd.
##
## `pools` are its six drinking arms, two a stage, and all the length of one can
## be shot. `fill` is how full its dome is: the arms of the stage fill it, fast
## while it drinks (`_m_drink`, its opening), a cut one lets some out. Full, it
## runs over (`_m_flood`): only right in under it are you safe, and its arms
## heal. Each stage splits the moon further (wound.gd `open_to`).

const Body := preload("res://src/galaxy/deep/drinker_body.gd")
const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const Wound := preload("res://src/galaxy/deep/wound.gd")
const Goals := preload("res://src/galaxy/deep/goals.gd")
const Limbs := preload("res://src/art/limbs.gd")

const NAME := "THE MOON DRINKER"
const HOT := Color(1.0, 0.56, 0.18)
const COL := HOT
const DEATH := ["IT GIVES THE MOON BACK", "What it drank has run back in, and the cracks are closing"]
const RISE := [[], ["THE GROUND SPLITS", "It has four arms left, and it drinks harder"], ["THE MOON IS COMING APART", "Two arms hold it up. Cut them"]]
const WAY_IN := "It has cracked that moon open. Mind what it throws off"
const BLOWS := {}

const SPOTS := 6
const CLUSTERS := [0, 2, 4, 6, 8, 10]     # (goals.gd counts in pairs)
const SETS := [[0, 1], [2, 3], [4, 5]]
const BIG := 1.29
const REACH := 60.0
const EDGE_T := 2.0
const EDGE_K := 1.35
const HIDE := 0.05                # of a shot on a part it isn't the turn of
const CLENCH := 0.45
const OPEN := 1.6
const PHASES := [1.0, 0.667, 0.334]
const STAND := 455.0
const HOME := Vector3(0, -60, STAND)
const FOOT := Vector2(128, 92)    # how wide its arms stand in the hole ...
const WIDE := Vector2(330, 215)   # ... and the two of the stage, out on the rock where you see them
const FRONT := [2.62, 0.52, 3.35, -0.21, 4.05, -0.90, 1.98, 1.16]   # where round it they stand: this stage's, the next one's, the last's, those cut
const ROOTED := 104.0             # as near as you get to them
const UNDER := 285.0              # what its dome keeps the flood off
const OPENS := [0.20, 0.38, 0.55] # how far the moon has split, a stage
const SIP := 0.0085               # how fast an arm fills it, a second ...
const GULP := 0.034               # ... and while it drinks

const PHASE_WARN := 0.10
const SEQS := [
	[["split", "rain", "drink"], ["whirl", "split", "drink"], ["rain", "whirl", "drink"], ["split", "whirl", "drink"]],
	[["hose", "split", "drink"], ["vents", "whirl", "drink"], ["split", "hose", "drink"], ["rain", "vents", "hose", "drink"]],
	[["stomp", "split", "drink"], ["hose", "stomp", "drink"], ["vents", "stomp", "drink"], ["split", "hose", "whirl", "drink"]],
]
const HINTS := {
	"split": "A crack is running at you. Get off it before it blows",
	"rain": "It spits what it drank. Watch the ground light up",
	"whirl": "Its crown is turning. Get out from under those arms",
	"hose": "It has pulled an arm out, and it is still running",
	"vents": "The ground is opening under you. Don't stop",
	"stomp": "It has let go of the ground. It will come down hard",
	"drink": "It is drinking. Shoot the gold arms before it is full",
	"flood": "It is full, and it runs over. Get in right under it",
}
## Said as you go in again.
const AGAIN := ["The gold arms take a shot in full, whatever it is doing", "Every arm you cut lets some of it out again", "When it is full, the only dry place is under its dome"]

var d                             # deep.gd
var g
var h                             # wound.gd
var rng := RandomNumberGenerator.new()
var goals: Goals
var t := 0.0
var stage := "tunnel"             # tunnel (coming down to it), fight, dying, dead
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

var fill := 0.35
var q := HOME                     # the middle of its dome's foot
var qv := Vector3.ZERO
var to := HOME
var pull := 3.0
var lean := 0.0
var lean_to := 0.0
var nod := 0.0
var nod_to := 0.0
var sq := 0.0
var sqv := 0.0
var sq_to := INF                  # INF: it breathes by itself
var turn := 0.0                   # its crown, round
var spin := 0.0
var spin_to := 0.0
var whirl := 0.0
var whirl_to := 0.0
var reach := 600.0
var crown := 0.0                  # -1 shut over its dome, 0 at rest, 1 flung open
var crown_to := 0.0
var plates: Array = []            # those it has left
var roots: Array = Body.ROOTS.duplicate()   # where round it each arm hangs now
var feet: Array = []              # {p, want, pull}: the ends of its arms
var gulps: Array = []             # {i, u}: what goes up them
var gulp_t := 0.0
var lag := Vector3.ZERO
var close := 0.0                  # the way in, 0..1
var lane: Array = []
var marks: Array = []             # {p, r, t, of}
var splits: Array = []            # {q (wound.gd rift), t, warn, id, blew}
var vents: Array = []             # {p, t, warn, r, id}
var globs: Array = []             # {a, b, t, of, up, id}
var rings: Array = []             # {r, v, id, gaps, far, wet}
var spouts: Array = []            # {p, t, of, s, k}
var stones: Array = []            # the way in: {dir, u, k, s, id}
var chips: Array = []
var flares: Array = []
var spawn := 0.4

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 80808
	size_up(d.tier)
	h.near = 0.13
	for i in range(Body.ARMS):
		feet.append({"p": rooted(i), "want": rooted(i), "pull": 4.0})
	for i in range(Body.PLATES):
		plates.append(true)

func size_up(tier: int):
	var dps: float = maxf(20.0, g.ship.gun_dps(g.ship.guns(), "frigate"))
	var normal: float = [70.0, 110.0, 160.0, 210.0, 260.0][clampi(tier - 1, 0, 4)]
	top = 94.0 * sqrt(dps * normal)
	hp = top
	goals = Goals.new(self, SETS, "drink")
	pools = []
	for i in range(SPOTS):
		pools.append(top / SPOTS)

# ----------------------------------------------- what the engine asks of it

func spots() -> int:
	return SPOTS

func armed(_i: int, s: Dictionary):
	targets.append(s)

func spot_name(_i: int) -> String:
	return "DRINKING ARM"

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

## The camera keeps its dome in the picture.
func eye() -> Vector2:
	return Vector2(0, -1040.0) if stage in ["fight", "dying"] else Vector2(0, -700.0) if stage == "tunnel" else Vector2.INF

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

func hub() -> Vector2:
	return v2(HOME)

func rooted(i: int) -> Vector3:
	var a := front(i)
	var r := WIDE if i / 2 == p and stage != "tunnel" else FOOT
	return Vector3(HOME.x + cos(a) * r.x, HOME.y + sin(a) * r.y, Wound.GROUND - 26.0)

func front(i: int) -> float:
	return FRONT[i % 2 + (6 if i / 2 < p else (i / 2 - p) * 2)]

# ---------------------------------------------------------------- where it is

func _pose() -> Dictionary:
	return {"p": q, "way": Eater.frame(Body.axis(lean + 0.025 * sin(t * 0.5), nod + 0.02 * sin(t * 0.37))), "scale": BIG, "roots": roots, "t": t, "sq": sq, "fill": fill,
		"turn": turn, "whirl": whirl, "reach": reach, "lag": lag, "flash": flash * 0.35, "glow": smoothstep(0.75, 1.0, fill)}

func _line(o: Dictionary, i: int) -> Array:
	return Body.arm(o, i, feet[i].p)

func spot_at(i: int) -> Vector2:
	return Eater.flat(_line(_pose(), i)[17])

func middle() -> Vector2:
	return Eater.flat(q)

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
			_down(dt)
		"fight":
			_fight(dt)
		"dying":
			_dying(dt)
	if d.h != h or d.w != self:
		return                      # (out already: tests have no dark)
	_drift(dt)
	h.go(dt)
	for f in [_splits, _vents, _globs, _rings]:
		f.call(dt)
		if d.h != h or d.w != self:
			return
	_loose(dt)
	for i in range(marks.size() - 1, -1, -1):
		marks[i].t = float(marks[i].t) + dt
		if float(marks[i].t) >= float(marks[i].of):
			marks.remove_at(i)
	if stage == "fight":
		_touch()
	_targets()

func _drift(dt: float):
	qv += ((to - q) * pull * pull - qv * 1.8 * pull) * dt
	q += qv * dt
	var own := 0.45 * sin(t * 1.25) + 0.25 * sin(t * 2.5)
	sqv += (((own if sq_to == INF else sq_to) - sq) * 60.0 - sqv * 8.0) * dt
	sq = clampf(sq + sqv * dt, -1.6, 1.6)
	lean = lerpf(lean, lean_to, minf(1.0, dt * 2.4))
	nod = lerpf(nod, nod_to, minf(1.0, dt * 2.8))
	crown = lerpf(crown, crown_to, minf(1.0, dt * 4.5))
	spin = lerpf(spin, spin_to, minf(1.0, dt * 2.6))
	turn = wrapf(turn + spin * dt, 0.0, TAU)
	whirl = move_toward(whirl, whirl_to, dt * 1.5)
	lag = lag.lerp((-qv / 900.0).limit_length(0.5), minf(1.0, dt * 3.0))
	for i in range(Body.ARMS):
		roots[i] = lerpf(roots[i], front(i), minf(1.0, dt * 1.6))
	for f in feet:
		f.p = (f.p as Vector3).lerp(f.want, 1.0 - exp(-dt * float(f.pull)))
	h.drink = lerpf(h.drink, 1.0 if move == "drink" and ms == 1 and not goals.down else 0.12, minf(1.0, dt * 3.0))
	h.shade = Vector4(q.x + 70.0, q.y + 46.0, 400.0, clampf(1.15 - q.z / 2600.0, 0.3, 0.9) if stage != "tunnel" else 0.7)
	gulp_t -= dt * (1.0 + 2.6 * h.drink)
	if gulp_t <= 0.0 and stage != "dead" and not goals.down and stage != "dying":
		gulp_t = 1.5
		for i in range(Body.ARMS):
			if alive(i) and (feet[i].want as Vector3).z < -100.0:
				gulps.append({"i": i, "u": -0.12 * (i % 3)})
	for i in range(gulps.size() - 1, -1, -1):
		gulps[i].u = float(gulps[i].u) + dt * (0.42 + 0.5 * h.drink)
		if float(gulps[i].u) >= 1.0 or not alive(int(gulps[i].i)):
			gulps.remove_at(i)

func light(at: Vector3, r: float, k: float, of := 0.6, col := HOT):
	flares.append({"p": at, "r": r, "k": k, "t": of, "of": of, "col": col})

func mark_k(m: Dictionary) -> float:
	return clampf(float(m.t) / float(m.of), 0.0, 1.0)

## k: 0, 1 a splinter of its crown, 2 to 4 moon rock, 5 a drop of the melt.
func chip(at: Vector3, v: Vector3, s: float, k: int):
	if chips.size() < 60:
		chips.append({"p": at, "v": v, "s": s, "k": k, "t": 0.0, "a": rng.randf() * TAU})

func spout(at: Vector2, s: float, of := 0.85):
	if spouts.size() < 40:
		spouts.append({"p": at, "t": 0.0, "of": of, "s": s, "k": rng.randi() % 3})
	for i in range(2 if s < 0.7 else 4):
		chip(v3(at, Wound.GROUND + 60.0), Vector3(rng.randf_range(-170, 170), rng.randf_range(-150, 150), rng.randf_range(260, 520)) * maxf(s, 0.6), rng.randf_range(0.5, 1.0), 5 if i % 2 == 0 else 2 + rng.randi() % 3)

# ------------------------------------------------------ what the ground does

## Runs a crack from the hole through `at`; it blows once it is there.
func crack(ang: float, far: float, warn: float, id: String):
	var dir := Vector2.from_angle(ang)
	var a := hub() + dir * Vector2(190, 160)
	splits.append({"q": h.rift(a, hub() + dir * far, 7.5), "t": 0.0, "warn": warn, "id": id, "blew": -1.0})
	g.audio.play("break", h.at + a, 0.0, 0.7)

func _splits(dt: float):
	for i in range(splits.size() - 1, -1, -1):
		var s: Dictionary = splits[i]
		var r: Dictionary = s.q
		s.t = float(s.t) + dt
		r.x = minf(float(r.len), float(r.x) + dt * float(r.len) / (float(s.warn) * 0.72))
		if float(s.blew) < 0.0:
			var u := float(s.t) / float(s.warn)
			r.gape = 0.30 + 0.25 * u
			r.hot = 0.55 + 0.35 * u
			var tip: Vector2 = Wound.on(r, r.x)
			light(v3(tip, -80), 210.0, 0.35, 0.12)
			if float(r.x) < float(r.len) and fposmod(float(s.t), 0.06) < dt:
				g.strikes.dust(tip + h.at + Vector2(0, 100), 22.0)
				chip(v3(tip, -110), Vector3(rng.randf_range(-90, 90), rng.randf_range(-90, 90), rng.randf_range(120, 260)), 0.4, 2 + rng.randi() % 3)
			d.rumble(0.8)
			if u >= 1.0:
				s.blew = 0.0
				d.quake(8.0)
				g.audio.play("explode", h.at + tip, 1.0, 0.7)
			continue
		var was := float(s.blew)
		s.blew = was + dt * 2300.0                       # it goes up from the hole outwards
		r.gape = 1.0
		r.hot = 1.0
		var x := ceilf(was / 82.0) * 82.0
		while x < float(s.blew) and x < float(r.len):
			var at: Vector2 = Wound.on(r, x)
			spout(at, 0.62 + 0.20 * sin(x))
			light(v3(at, 10), 300.0, 0.8, 0.5)
			x += 82.0
		if stage == "fight":
			var m := me()
			var k := clampf((m - (r.pts[0] as Vector2)).dot(((r.pts[-1] as Vector2) - (r.pts[0] as Vector2)).normalized()), 0.0, float(r.len))
			if float(s.blew) > k and float(s.blew) < k + 1000.0 and m.distance_to(Wound.on(r, k)) < 50.0:
				if d.blow(0.22, Wound.on(r, k), str(s.id), (m - Wound.on(r, k)).normalized() * 420.0) and splits.size() <= i:
					return
		if float(s.blew) > float(r.len) + 1000.0:
			d.passed(str(s.id))
			splits.remove_at(i)

## The ground opens at one place: it glows, it bulges, it goes up.
func vent(at: Vector2, warn := 0.8, id := "vent"):
	vents.append({"p": at, "t": 0.0, "warn": warn, "r": 66.0, "id": id})
	for k in range(3):
		var a := k * 2.1 + rng.randf()
		var r: Dictionary = h.rift(at - Vector2.from_angle(a) * 14.0, at + Vector2.from_angle(a) * rng.randf_range(80, 130), warn + 2.6)
		r.x = r.len
		r.gape = 0.25
		r.hot = 0.5

func _vents(dt: float):
	for i in range(vents.size() - 1, -1, -1):
		var s: Dictionary = vents[i]
		s.t = float(s.t) + dt
		var u := float(s.t) / float(s.warn)
		light(v3(s.p, -90), 260.0, 0.2 + 0.7 * u * u, 0.1)
		if u < 1.0:
			if fposmod(float(s.t), 0.09) < dt:
				chip(v3(s.p, -110) + Vector3(rng.randf_range(-30, 30), rng.randf_range(-30, 30), 0), Vector3(0, 0, 190.0 + 200.0 * u), 0.35, 2 + rng.randi() % 3)
			continue
		vents.remove_at(i)
		spout(s.p, 1.0, 1.0)
		h.burn(s.p, 52.0, 3.2)
		marks.append({"p": s.p, "r": s.r, "t": 0.3, "of": 0.34})
		light(v3(s.p, 30), 480.0, 1.3, 0.6)
		d.quake(6.0)
		g.audio.play("explode", h.at + (s.p as Vector2), -1.0, 0.85)
		if stage == "fight" and me().distance_to(s.p) < float(s.r):
			d.blow(0.20, s.p, str(s.id), (me() - (s.p as Vector2)).normalized() * 380.0)
			if vents.size() < i:
				return

func _globs(dt: float):
	for i in range(globs.size() - 1, -1, -1):
		var s: Dictionary = globs[i]
		s.t = float(s.t) + dt
		var u := float(s.t) / float(s.of)
		if u < 0.0:
			continue
		light(v3(s.b, -100), 230.0, 0.75 * u * u, 0.1)           # it lights the ground it is about to hit
		if u < 1.0:
			continue
		globs.remove_at(i)
		spout(s.b, 0.52, 0.6)
		h.burn(s.b, 46.0, 4.0)
		marks.append({"p": s.b, "r": 58.0, "t": 0.3, "of": 0.34})
		light(v3(s.b, 10), 330.0, 0.9, 0.4)
		g.audio.play("explode", h.at + (s.b as Vector2), -7.0, 1.2)
		if stage == "fight" and me().distance_to(s.b) < 58.0:
			d.blow(0.16, s.b, str(s.id), (me() - (s.b as Vector2)).normalized() * 300.0)
			if globs.size() < i:
				return

func glob_at(s: Dictionary) -> Vector3:
	var u := clampf(float(s.t) / float(s.of), 0.0, 1.0)
	var a: Vector3 = s.a
	var b := v3(s.b, Wound.GROUND)
	return a.lerp(b, u) + Vector3(0, 0, float(s.up) * 4.0 * u * (1.0 - u))

## A wave that goes out from it over the ground: rock (with gaps) or the melt (with none).
func _rings(dt: float):
	for i in range(rings.size() - 1, -1, -1):
		var s: Dictionary = rings[i]
		s.r = float(s.r) + float(s.v) * dt
		var m := me() - hub()
		if stage == "fight" and absf(m.length() - float(s.r)) < (58.0 if bool(s.wet) else 36.0) and not _gap(s, m.angle()):
			d.blow(0.32 if bool(s.wet) else 0.20, hub(), str(s.id), m.normalized() * 460.0)
			if rings.size() <= i:
				return
		if float(s.r) > float(s.far):
			d.passed(str(s.id))
			rings.remove_at(i)

func _gap(s: Dictionary, a: float) -> bool:
	return (s.gaps as Array).any(func(k): return absf(angle_difference(float(k), a)) < 0.30)

func _loose(dt: float):
	for i in range(chips.size() - 1, -1, -1):
		var c: Dictionary = chips[i]
		c.t = float(c.t) + dt
		c.v = (c.v as Vector3) * (1.0 - 0.5 * dt) - Vector3(0, 0, 420.0 * dt)
		c.p = (c.p as Vector3) + (c.v as Vector3) * dt
		if float(c.t) > 2.4 or (c.p as Vector3).z < Wound.GROUND:
			chips.remove_at(i)
	for i in range(spouts.size() - 1, -1, -1):
		spouts[i].t = float(spouts[i].t) + dt
		if float(spouts[i].t) >= float(spouts[i].of):
			spouts.remove_at(i)
	for i in range(flares.size() - 1, -1, -1):
		flares[i].t = float(flares[i].t) - dt
		if float(flares[i].t) <= 0.0:
			flares.remove_at(i)

# ------------------------------------------------------------- the way in

## Down out of the sky to the moon, through what it breaks off it.
func _down(dt: float):
	close = minf(1.0, close + dt / 19.0)
	h.near = lerpf(0.13, 1.0, close * close * (0.35 + 0.65 * close))
	h.open = 0.2
	spawn -= dt
	if spawn <= 0.0 and close > 0.10 and close < 0.86:
		spawn = 0.62
		var n := int(told.get("n", 0))
		told["n"] = n + 1
		var o := me() - Wound.SEEN
		var a := o.angle() + rng.randf_range(-0.12, 0.12) if n % 3 == 0 else rng.randf_range(-0.2, PI + 0.2)
		stones.append({"dir": Vector2.from_angle(a), "far": rng.randf_range(0.9, 1.1) * maxf(o.length(), 300.0) if n % 3 == 0 else rng.randf_range(380, 900), "u": 0.0, "k": rng.randi() % 3, "s": rng.randf_range(0.8, 1.5), "id": "stone%d" % n, "a": rng.randf() * TAU})
	for i in range(stones.size() - 1, -1, -1):
		var s: Dictionary = stones[i]
		var was := float(s.u)
		s.u = was + dt * 0.42
		var at := stone_at(s)
		if was < 1.0 and float(s.u) > 0.86 and at.distance_to(me()) < 40.0 * float(s.s) + 14.0:
			if d.blow(0.10, at, str(s.id), (me() - at).normalized() * 320.0):
				for k in range(5):
					chip(v3(at), Vector3(rng.randf_range(-260, 260), rng.randf_range(-260, 260), 200), 0.5, 2 + k % 3)
				if stones.size() > i:
					stones.remove_at(i)
				continue
		if float(s.u) > 1.45:
			stones.remove_at(i)
	if close > 0.34 and once("see"):
		d.hint("That light is what the moon is made of inside")
	if close > 0.70 and once("see2"):
		d.roar(0.7)
		d.hint("It has not seen you. It is drinking")
	if close >= 1.0:
		size_up(d.tier)
		begin()

func stone_at(s: Dictionary) -> Vector2:
	return Wound.SEEN + (s.dir as Vector2) * float(s.far) * pow(float(s.u), 2.2)

func begin():
	stage = "fight"
	close = 1.0
	h.near = 1.0
	h.open_to = OPENS[0]
	stones = []
	q = HOME
	qv = Vector3.ZERO
	to = HOME
	move = "arrive"
	ms = 0
	mt = 0.0
	told = {}
	d.drag = Vector2.ZERO
	if not g.smoke:
		g.zoom_target = 0.70

# ------------------------------------------------------------------ the fight

func phase() -> int:
	return 0 if left() > 4 else 1 if left() > 2 else 2

func _fight(dt: float):
	var drinks: Array = goals.now()
	if move not in ["arrive", "flood", "reel"] and not goals.down:
		fill += dt * drinks.size() * (GULP if move == "drink" and ms == 1 else SIP)
	if fill > 0.75 and once_ever("near"):
		d.hint("Its dome is nearly full. Cut an arm, or get ready to hide under it")
	if move == "":
		breathe -= dt
		_sit()
		if breathe <= 0.0:
			_next()
		return
	call("_m_" + move, dt)

func once_ever(k: String) -> bool:
	if hinted.has(k):
		return false
	hinted[k] = true
	return true

func _next():
	if goals.owed and p < 2:
		start(goals.fall)
		return
	if phase() > p:
		p = phase()
		d.stage_up(p)
		h.open_to = OPENS[p]
		seq = []
		si = 0
		start("reel")
		return
	if fill >= 1.0:
		start("flood")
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

func done(rest := 0.45):
	move = ""
	lane = []
	marks = []
	breathe = rest
	open_t = 0.0
	goals.up()
	to = HOME
	pull = 3.0
	lean_to = 0.0
	nod_to = 0.0
	sq_to = INF
	crown_to = 0.0
	spin_to = 0.0
	whirl_to = 0.0
	for i in range(Body.ARMS):
		plant(i)
	d.landed = {}

func plant(i: int, speed := 5.0):
	feet[i].want = rooted(i)
	feet[i].pull = speed

## Back to the beginning of an order: you were put down.
func again():
	seq = []
	si = 0
	last = -1
	# (new lists: this can come from inside a walk over one of them)
	splits = []
	vents = []
	globs = []
	rings = []
	fill = minf(fill, 0.6)
	done(2.0)

## It leans to where you are.
func _sit():
	to = HOME + Vector3(clampf(me().x * 0.06, -44.0, 44.0), 0, 14.0 * sin(t * 0.6))
	lean_to = clampf(me().x * 0.00022, -0.16, 0.16)

## It lifts itself off what it was drinking, and looks at you.
func _m_arrive(_dt: float):
	_sit()
	if ms == 0:
		crown_to = -0.8
		sq_to = -0.8
		if mt > 1.2:
			d.title(NAME)
			d.roar(1.3)
			d.quake(9.0)
			crown_to = 1.0
			sq_to = 1.3
			spin_to = 0.5
			for k in range(7):
				spout(hub() + Vector2.from_angle(k * 0.9) * 170.0, 0.8, 1.1)
			to_ms(1)
	elif mt > 2.0:
		d.hint("Two of its arms are gold. Cut them before its dome is full", "arms")
		done(0.3)

## A stage lost: plates fall off it, and the ground goes.
func _m_reel(_dt: float):
	_sit()
	sq_to = 1.0 * sin(mt * 20.0) if mt < 1.1 else -0.6
	lean_to = 0.22 * sin(mt * 6.0)
	crown_to = -0.5 if mt < 1.1 else 0.8
	d.rumble(2.0)
	if mt > 0.25 and mt < 1.8 and fposmod(mt, 0.24) < _dt:
		var a := rng.randf() * TAU
		spout(hub() + Vector2.from_angle(a) * rng.randf_range(210, 620), 0.8, 1.0)
	if mt > 2.1:
		done(0.2)

## It drives its arms in, and the ground splits towards you.
func _m_split(_dt: float):
	_sit()
	var n := 3
	if ms == 0:
		to = HOME + Vector3(0, 0, 90)                     # up ...
		sq_to = -1.0
		crown_to = 0.4
		if once("g"):
			d.growl()
		if mt > tell * (0.75 if int(told.get("n", 0)) == 0 else 0.42):
			var k := int(told.get("n", 0))
			told["n"] = k + 1
			to = HOME - Vector3(0, 0, 80)                    # ... and down on them
			qv.z -= 420.0
			sq_to = 1.2
			var m := me() + (g.S.velocity as Vector2) * 0.35 - hub()
			var wide := 0 if p == 0 else p
			for j in range(-wide, wide + 1):
				crack(m.angle() + j * (0.46 if p == 1 else 0.40), maxf(m.length() + 330.0, 560.0), 0.95 - 0.06 * p, "split%d" % k)
			d.quake(8.0)
			to_ms(1)
	elif mt > (0.95 if p == 0 else 1.25):
		if int(told.n) < n:
			to_ms(0)
		elif splits.is_empty() or mt > 2.2:
			done(0.3)

## Its dome squeezes, and what is in it goes up and comes down round you.
func _m_rain(_dt: float):
	_sit()
	var n := 2 + mini(p, 1)
	if ms == 0:
		sq_to = -1.4
		crown_to = -0.55
		if once("g%d" % int(told.get("n", 0))):
			d.growl()
		if mt > tell * (0.85 if int(told.get("n", 0)) == 0 else 0.6):
			var k := int(told.get("n", 0))
			told["n"] = k + 1
			sq_to = 1.5
			crown_to = 0.9
			var from := Body.spot(_pose(), Body.TALL, 0, 0)
			for i in range(8 + 2 * p):
				var b := me() + (g.S.velocity as Vector2) * (0.55 if i == 0 else 0.25) + (Vector2.ZERO if i == 0 else Vector2.from_angle(i * 2.4 + k) * rng.randf_range(110, 390))
				b = b.clamp(Vector2(-900, 40), Vector2(900, 640))
				globs.append({"a": from, "b": b, "t": -0.05 * i, "of": rng.randf_range(1.25, 1.5) if i == 0 else rng.randf_range(1.2, 1.9), "up": rng.randf_range(210, 330), "id": "rain%d" % k})
			fill = maxf(0.05, fill - 0.03)
			d.quake(7.0)
			light(from, 700.0, 1.2, 0.5)
			g.audio.play("ray_strike", h.at + hub(), 0.0, 0.6)
			to_ms(1)
	elif mt > 0.9:
		if int(told.n) < n:
			to_ms(0)
		elif globs.is_empty():
			for k in range(n):
				d.passed("rain%d" % k)
			done(0.3)

## The crown turns, and its thin arms stand out from it at your height.
func _m_whirl(_dt: float):
	to = HOME - Vector3(0, 0, 60.0)
	if ms == 0:
		crown_to = -0.7
		spin_to = -0.9                                   # wound up the wrong way first
		reach = 430.0
		if once("g"):
			d.growl()
		if mt > tell:
			spin_to = 2.3 + 0.25 * p
			whirl_to = 1.0
			crown_to = 1.0
			g.audio.play("warp", h.at + hub(), 2.0, 0.4)
			to_ms(1)
	elif ms == 1:
		reach = minf(610.0, reach + _dt * 130.0)
		d.rumble(1.0)
		if whirl > 0.7 and swept(me()) < 30.0:
			d.blow(0.18, me() - Vector2.from_angle((me() - hub()).angle() + PI / 2) * 30.0, "whirl%d" % int(mt / 1.1), Vector2.from_angle((me() - hub()).angle() + 0.7) * 520.0)
			if move != "whirl":
				return
		if mt > 3.6 + 0.4 * p:
			whirl_to = 0.0
			spin_to = 0.0
			d.passed("whirl%d" % int(mt / 1.1))
			to_ms(2)
	elif mt > 0.7:
		done(0.25)

## How near you are to one of its flung arms where it is low enough to meet you.
func swept(at: Vector2) -> float:
	var o := _pose()
	var best := INF
	for i in range(Body.TENTS):
		var line := Body.tent(o, i)
		for k in range(4, line.size() - 1):
			if absf((line[k + 1] as Vector3).z) < 90.0:
				best = minf(best, Geometry2D.get_closest_point_to_segment(at, v2(line[k]), v2(line[k + 1])).distance_to(at))
	return best

## An arm comes up out of the hole with the melt still running through it.
func _m_hose(_dt: float):
	_sit()
	if ms == 0:
		if once("pick"):
			var L: Array = range(Body.ARMS).filter(func(i): return alive(i))
			var side := signf(me().x + 0.01)
			L.sort_custom(func(a, b): return cos(roots[a]) * side > cos(roots[b]) * side)
			told["i"] = int(L[0])
			told["s"] = -side if int(told.get("n", 0)) == 0 else -float(told.s)
			d.growl()
		var i := int(told.i)
		var a0 := (me() - hub()).angle() - float(told.s) * 1.05
		told["a"] = a0
		feet[i].want = v3(hub() + Vector2.from_angle(a0) * 270.0, 26.0)
		feet[i].pull = 5.0
		lean_to = 0.14 * signf(cos(a0))
		sq_to = -0.9
		if mt > tell * 1.15:
			g.audio.play("ray_strike", h.at + hub(), 1.0, 0.5)
			d.landed.erase("hose")
			to_ms(1)
	elif ms == 1:
		var u := clampf(mt / (1.9 - 0.15 * p), 0.0, 1.0)
		var a := float(told.a) + float(told.s) * 2.1 * u
		var i := int(told.i)
		feet[i].want = v3(hub() + Vector2.from_angle(a) * 270.0, 26.0)
		feet[i].pull = 14.0
		sq_to = 0.6 + 0.3 * sin(mt * 30.0)
		var from := v2(feet[i].p)
		var dir := (from - hub()).normalized()
		var far := minf(1000.0, mt * 3400.0)
		told["jet"] = [from, from + dir * far]
		lane = [from, from + dir * far, 1.0]
		d.rumble(1.2)
		fill = maxf(0.05, fill - _dt * 0.02)
		if fposmod(mt, 0.09) < _dt:
			h.burn(from + dir * rng.randf_range(180, 760), rng.randf_range(22, 36), 2.4)
		var near := Geometry2D.get_closest_point_to_segment(me(), from, from + dir * far)
		if near.distance_to(me()) < 38.0:
			d.blow(0.22, near, "hose", dir.orthogonal() * float(told.s) * 260.0 + dir * 260.0)
			if move != "hose":
				return
		if u >= 1.0:
			d.passed("hose")
			lane = []
			told.erase("jet")
			told["n"] = int(told.get("n", 0)) + 1
			if int(told.n) < 1 + p:
				told.erase("pick")
				to_ms(0)
				tell = 0.7
			else:
				plant(i)
				to_ms(2)
	elif mt > 0.6:
		done(0.3)

## The ground opens where you are, again and again.
func _m_vents(_dt: float):
	_sit()
	sq_to = 0.9 if fposmod(mt, 0.5) < 0.2 else -0.5
	var n := 6 + 2 * p
	if ms == 0:
		crown_to = 0.5
		if once("g"):
			d.growl()
		if mt > tell * 0.6:
			to_ms(1)
	elif ms == 1:
		if mt > 0.46:
			var k := int(told.get("n", 0))
			told["n"] = k + 1
			vent((me() + (g.S.velocity as Vector2) * 0.42).clamp(Vector2(-930, -200), Vector2(930, 650)), 0.80, "vent%d" % k)
			to_ms(1 if k + 1 < n else 2)
	elif vents.is_empty() and mt > 0.5:
		for k in range(n):
			d.passed("vent%d" % k)
		done(0.3)

## Up off the moon with all its arms, and down on it again.
func _m_stomp(_dt: float):
	var n := 2
	if ms == 0:
		to = HOME + Vector3(0, 0, 330)
		pull = 3.4
		crown_to = -0.6
		sq_to = 1.2
		for i in range(Body.ARMS):
			feet[i].want = rooted(i) * Vector3(0.6, 1, 1) + Vector3(0, 0, 210)
			feet[i].pull = 4.0
		if once("g%d" % int(told.get("n", 0))):
			d.growl()
		if mt > tell * (1.1 if int(told.get("n", 0)) == 0 else 0.85):
			g.audio.play("warp", h.at + hub(), 3.0, 0.4)
			to_ms(1)
	elif ms == 1:
		to = HOME - Vector3(0, 0, 190)
		pull = 11.0
		crown_to = 1.0
		for i in range(Body.ARMS):
			plant(i, 16.0)
		if q.z < STAND - 60.0 or mt > 0.5:
			var k := int(told.get("n", 0))
			told["n"] = k + 1
			sqv -= 16.0
			var a := (me() - hub()).angle() + rng.randf_range(0.45, 0.85) * (1.0 if rng.randf() < 0.5 else -1.0)
			rings.append({"r": 200.0, "v": 470.0, "id": "stomp%d" % k, "gaps": [a, a + 2.1, a - 2.1], "far": 1150.0, "wet": false})
			d.slam_at(hub())
			d.quake(16.0)
			g.audio.play("break", h.at + hub(), 5.0, 0.45)
			for j in range(6):
				spout(hub() + Vector2.from_angle(j * 1.05) * 190.0, 0.9)
			light(v3(hub(), 40), 900.0, 1.5, 0.7)
			to_ms(2)
	elif mt > (0.9 if int(told.n) < n else 2.3):
		pull = 3.0
		if int(told.n) < n:
			to_ms(0)
		else:
			done(0.3)

## Its crown is wide open and all it has is down in the hole: its arms are yours.
func _m_drink(dt: float):
	if ms == 0:
		to = HOME - Vector3(0, 0, 40)
		sq_to = -1.0
		crown_to = -0.3
		if once("g"):
			d.roar(0.7)
		if mt > (0.4 if goals.owed else tell * 0.75):
			open_t = goals.open(4.4 - 0.2 * p)
			g.audio.play("warp", h.at + hub(), 1.0, 0.35)
			to_ms(1)
	elif ms == 1:
		if goals.down:                                       # its arms give: it sits down in its own hole
			to = HOME + Vector3(26.0 * sin(mt * 3.0), 0, -170)
			pull = 4.0
			nod_to = 0.30
			lean_to = 0.18 * sin(mt * 1.9)
			crown_to = 0.9
			sq_to = 0.7 * sin(mt * 9.0)
		else:
			to = HOME + Vector3(0, 0, 40.0 * sin(mt * 6.5))
			crown_to = 1.0
			sq_to = 0.9 * sin(mt * 6.5)
			d.rumble(0.7)
			if p > 0 and open_t > 1.0:                        # ... but the ground you hang over isn't
				told["v"] = float(told.get("v", 0.9)) - dt
				if float(told.v) <= 0.0:
					told["v"] = 1.25 - 0.2 * p
					vent((me() + (g.S.velocity as Vector2) * 0.3).clamp(Vector2(-930, -200), Vector2(930, 650)), 0.95, "sip%d" % int(mt * 10.0))
		if open_t <= 0.0:
			to_ms(2)
	elif mt > 0.35:
		done(0.35)

## Full: everything it has drunk comes out over its edge.
func _m_flood(_dt: float):
	to = HOME + Vector3(0, 0, 30)
	if ms == 0:
		fill = 1.0
		sq_to = -1.5 + 0.3 * sin(mt * 34.0)
		crown_to = lerpf(crown_to, -1.0, 0.05)
		d.rumble(2.4)
		if once("g"):
			d.roar(1.4)
			d.title("IT IS FULL")
			d.sub_s = "Get in right under its dome"
		light(q + Vector3(0, 60, 60), 900.0, 0.5 + 0.5 * minf(mt, 2.0), 0.1)
		if mt > 2.6:
			crown_to = 1.0
			sq_to = 1.6
			rings.append({"r": UNDER + 60.0, "v": 540.0, "id": "flood", "gaps": [], "far": 1350.0, "wet": true})
			d.quake(18.0)
			d.roar(1.5)
			g.audio.play("explode", h.at + hub(), 5.0, 0.4)
			to_ms(1)
	elif ms == 1:
		fill = move_toward(fill, 0.10, _dt * 0.6)
		if fposmod(mt, 0.12) < _dt:
			var a := rng.randf() * TAU
			h.burn(hub() + Vector2.from_angle(a) * rng.randf_range(330, 800) * Vector2(1.0, 0.9), rng.randf_range(40, 70), 5.0)
		if mt > 1.7:
			for c in goals.now():                             # what was wounded has closed over
				pools[c] = minf(top / SPOTS, float(pools[c]) + 0.35 * top / SPOTS)
			_count()
			open_t = goals.open(3.0)
			d.hint("It is empty, and its arms have healed some. Shoot them now", "spent")
			to_ms(2)
	elif ms == 2:
		nod_to = 0.25
		sq_to = 0.4 * sin(mt * 5.0)
		crown_to = 0.7
		if open_t <= 0.0:
			done(0.4)

# ------------------------------------------------------- it against you, you against it

## Its arms are in your way.
func _touch():
	if d.gone() or move == "stomp":
		return
	var o := me() - hub()
	if o.length() > ROOTED:
		return
	var n := o.normalized() if o.length() > 0.5 else Vector2.DOWN
	if not d.landed.has("rub"):
		d.landed["rub"] = true
		d.hurt(0.02, hub() + h.at)
	d.shove(n * minf(ROOTED - o.length(), 26.0), n)

## Which part of it a round at `at` meets: -2 none, the number of an arm that glows, or SPOTS for the rest of it.
func struck(at: Vector2) -> int:
	if stage in ["tunnel", "dead"]:
		return -2
	if absf(at.x - hub().x) > 520.0 or at.y > 130.0:
		return -2
	var o := _pose()
	var gold: Array = goals.now()
	var best := 36.0
	var on := -2
	for i in range(SPOTS):
		if not alive(i) or not (gold.has(i) or goals.down):
			continue
		var line := _line(o, i)
		for k in range(4, line.size() - 1, 2):
			var x := Geometry2D.get_closest_point_to_segment(at, Eater.flat(line[k]), Eater.flat(line[mini(k + 2, line.size() - 1)])).distance_to(at)
			if x < best:
				best = x
				on = i
	if on >= 0:
		return on
	return SPOTS if ((at - middle()) * Vector2(1.0, 1.9)).length() < 380.0 else -2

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
	fill = maxf(0.08, fill - 0.10 * amt / (top / SPOTS))      # it leaks
	if float(pools[c]) <= 0.5:
		pools[c] = 0.0
		_burst(c)
	_count()
	if left() == 0:
		_die()

func _count():
	hp = 0.0
	for k in pools:
		hp += float(k)

## An arm is through: it drops, and what was in it runs out.
func _burst(c: int):
	flash = 1.0
	var line := _line(_pose(), c)
	var at := Eater.flat(line[14])
	for k in range(18):
		g.fx_spark(at + h.at + Vector2.from_angle(k * 2.4) * (10.0 + k * 3.0), HOT, 9.0)
	g.blasts.add(at + h.at, 60.0)
	g.blasts.shock(at + h.at, 300.0, 0.7, HOT)
	light(line[14], 700.0, 2.0, 0.9)
	for i in range(14):
		chip((line[6 + i % 14] as Vector3), Vector3(rng.randf_range(-300, 300), rng.randf_range(-200, 300), rng.randf_range(40, 360)), rng.randf_range(0.7, 1.3), 5 if i % 3 else i % 2)
	for j in range(4):
		spout(v2(rooted(c)) + Vector2.from_angle(j * 1.6 + c) * rng.randf_range(20, 90), 0.8, 1.2)
	h.burn(v2(rooted(c)) + Vector2.from_angle(roots[c]) * 90.0, 90.0, 9.0)
	var gone := 0
	for i in range(Body.PLATES):                         # and plates come off its crown over it
		var k := (i * 5 + c * 3) % Body.PLATES
		if plates[k] and gone < 2:
			gone += 1
			plates[k] = false
			var a: float = (k + 0.5) / Body.PLATES * TAU + turn
			for j in range(5):
				chip(q + Vector3(cos(a), sin(a) * 0.9, 0.0) * 330.0, Vector3(cos(a) * 160.0 + rng.randf_range(-90, 90), sin(a) * 160.0 + rng.randf_range(-90, 90), rng.randf_range(0, 200)), rng.randf_range(1.6, 2.6), j % 2)
	fill = maxf(0.08, fill - 0.28)
	sqv += 14.0
	d.quake(10.0)
	d.roar(0.8)
	g.audio.play("break", h.at + at, 3.0, 0.6)
	if left() > 0:
		d.say("ARM CUT", at)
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

func _die():
	stage = "dying"
	ms = 0
	mt = 0.0
	told = {}
	splits = []
	vents = []
	globs = []
	rings = []
	marks = []
	lane = []
	open_t = 0.0
	goals.up()
	whirl_to = 0.0
	spin_to = 0.0
	d.drag = Vector2.ZERO
	d.roar(1.6)
	d.quake(14.0)

## Nothing holds it up: it comes down in its hole, empties, and the moon cools round it.
func _dying(dt: float):
	d.safe_t = maxf(d.safe_t, 0.5)
	sq_to = 0.9 * sin(mt * (10.0 - mt * 1.2)) * maxf(0.0, 1.0 - mt / 4.0) - 0.5 * smoothstep(3.0, 6.0, mt)
	crown_to = 1.0
	lean_to = 0.26 * smoothstep(1.0, 3.0, mt)
	nod_to = 0.32 * smoothstep(1.4, 4.0, mt)
	pull = 1.7
	to = HOME + Vector3(30.0, 30.0, -390.0) * smoothstep(0.8, 2.6, mt)
	h.open_to = 0.60
	fill = minf(fill, lerpf(maxf(fill, 0.3), 0.0, smoothstep(1.6, 4.4, mt)))
	h.heat = 1.0 - 0.94 * smoothstep(3.6, 6.8, mt)
	if fposmod(mt, 0.16) < dt and mt < 4.4:
		var a := rng.randf() * TAU
		spout(hub() + Vector2.from_angle(a) * rng.randf_range(150, 330) * Vector2(1, 0.85), rng.randf_range(0.7, 1.2), 1.0)
		light(v3(hub(), 30), 700.0, 0.6, 0.3)
	if mt > 2.3 and once("sat"):
		d.slam_at(hub())
		d.quake(18.0)
		g.audio.play("break", h.at + hub(), 5.0, 0.4)
		for i in range(20):
			var a := i * 0.63
			chip(v3(hub() + Vector2.from_angle(a) * 300.0, -60), Vector3(cos(a) * 260.0, sin(a) * 220.0, rng.randf_range(200, 420)), rng.randf_range(0.8, 1.7), i % 5)
	if mt > 3.4 and once("quiet"):
		d.hint("It is running back in")
	if mt > 7.0:
		stage = "dead"
		d.won()

# --------------------------------------------------------------------- drawing

func draw(v, under: bool):
	if under:
		h.draw_motes(v)
		return
	var c := v3(h.at)
	var n: float = h.near
	var base := v3(hub(), Wound.GROUND)
	var o := _pose()
	var gold: Dictionary = goals.gild()
	o.crown = plates.map(func(k): return crown if k else null)
	o.empty = fill < 0.02
	o.arms = []
	for i in range(Body.ARMS):
		var line := _line(o, i)
		o.arms.append({"line": line.map(func(x): return base + ((x as Vector3) - base) * n + c), "dead": not alive(i) or stage in ["dying", "dead"], "gild": float(gold.get(int(CLUSTERS[i]), 0.0)) if stage == "fight" else 0.0,
			"hot": float(hot.get(i, 0.0)), "gulps": gulps.filter(func(k): return int(k.i) == i and float(k.u) > 0.0).map(func(k): return k.u)})
	o.p = base + (q - base) * n + c
	o.scale = BIG * n
	if n < 1.0:
		o.reach = reach * n
	Body.draw(v, o)

func draw_rest(v):
	var c := v3(h.at)
	for s in stones:
		var u := float(s.u)
		var x := float(s.a) + u * 4.0
		v.put_limb(Body.N + "slab_%d" % int(s.k), v3(stone_at(s)) + c, Limbs.aim(Vector3(cos(x), sin(x), 0.5 * sin(x * 0.7)), Vector3(0.6 * cos(x * 1.1), 0.3, 1.0).normalized()), Vector3(0, 0, 18), float(s.s) * clampf(u * u, 0.03, 1.3))
	for s in spouts:
		var u := float(s.t) / float(s.of)
		var tall := sin(minf(1.0, u * 1.35 + 0.12) * PI * 0.5) * (1.0 - smoothstep(0.62, 1.0, u) * 0.55)
		var thin := 1.0 - smoothstep(0.45, 1.0, u)
		if thin > 0.04:
			var at := v3(s.p, Wound.GROUND - 8.0) + c
			v.put_limb(Body.N + "spout_%d" % int(s.k), at, Basis(Vector3(maxf(thin, 0.1), 0, 0), Vector3(0, maxf(thin, 0.1), 0), Vector3(0, 0, maxf(tall, 0.1))), Vector3(0, 0, 0), float(s.s) * 0.95, 0.0, at.y + 40.0)
	for s in globs:
		if float(s.t) >= 0.0:
			var x := float(s.t) * 6.0
			v.put_limb(Body.N + "glob", glob_at(s) + c, Limbs.aim(Vector3(cos(x), sin(x), 0.4)), Vector3(0, 0, 14), 1.25)
	for s in rings:
		_wave(v, s, c)
	if told.has("jet") and move == "hose":
		var a: Vector2 = told.jet[0]
		var b: Vector2 = told.jet[1]
		var dir := (b - a).normalized()
		var L := a.distance_to(b)
		for i in range(int(L / 200.0) + 1):
			var x := i * 200.0 + fposmod(t * 1500.0, 200.0) - 200.0
			if x > L:
				break
			var at := v3(a + dir * maxf(x, 0.0), 18.0) + c
			v.put_limb(Body.N + "spout_%d" % (i % 3), at, Limbs.aim(Vector3(0, 0, 1).cross(v3(dir)), v3(dir)), Vector3(0, 0, 0), 0.72 + 0.10 * sin(t * 40.0 + i), 0.0, v.near(at) + 30.0)
	for k in chips:
		var x := float(k.a) + float(k.t) * 5.0
		var s := float(k.s) * minf(1.0, (2.4 - float(k.t)) * 1.5)
		var what: String = ["shard_0", "shard_1", "slab_0", "slab_1", "slab_2", "glob"][int(k.k)]
		v.put_limb(Body.N + what, (k.p as Vector3) + c, Limbs.aim(Vector3(cos(x), sin(x), sin(x * 1.3))), Vector3(0, 0, 7), s * (0.42 if int(k.k) in [2, 3, 4] else 0.8))

func _wave(v, s: Dictionary, c: Vector3):
	var r := float(s.r)
	var n := clampi(int(r * TAU / (86.0 if bool(s.wet) else 74.0)), 12, 46)
	for i in range(n):
		var a := i * TAU / n + r * 0.0004
		if _gap(s, a):
			continue
		var at := hub() + Vector2.from_angle(a) * r
		if absf(at.x) > 1250.0 or at.y > 900.0 or at.y < -420.0:
			continue
		if bool(s.wet):
			v.put_limb(Body.N + "spout_%d" % (i % 3), v3(at, Wound.GROUND) + c, Basis(Vector3(1.25, 0, 0), Vector3(0, 1.25, 0), Vector3(0, 0, 0.80 + 0.22 * sin(t * 15.0 + i * 2.0))), Vector3.ZERO, 0.95, 0.0, at.y + c.y + 40.0)
		else:
			var x := a * 5.0 + r * 0.012
			v.put_limb(Body.N + "slab_%d" % (i % 3), v3(at, 10.0 + 34.0 * sin(i * 2.4 + r * 0.02)) + c, Limbs.aim(Vector3(cos(x), sin(x), 0.5), Vector3(0.5 * sin(x), 0.3, 1.0).normalized()), Vector3(0, 0, 18), 0.60 + 0.16 * sin(i * 1.9))

func lamps(v):
	for f in flares:
		var u := float(f.t) / float(f.of)
		h.lamp(f.p, float(f.r), f.col, float(f.k) * u)
		if v != null:
			v.add_light(v2(f.p) + h.at, maxf((f.p as Vector3).z, 40.0), float(f.r) * 0.8, f.col, 0.7 * float(f.k) * u)
	var n: float = h.near
	h.lamp(v3(hub(), -40), 640.0, HOT, 0.75 * h.heat * n)
	for s in rings:
		if bool(s.wet):
			for i in range(6):
				h.lamp(v3(hub() + Vector2.from_angle(i * 1.047 + 0.5) * float(s.r), -20), 380.0, HOT, 0.8)
	if v == null:
		return
	var base := v3(hub(), Wound.GROUND)
	var mid := base + (Body.spot(_pose(), 50.0, 0.0, 0.0) - base) * n
	var k := fill * (0.8 + 0.5 * smoothstep(0.75, 1.0, fill))
	v.add_light(v2(mid) + h.at + Vector2(0, 120) * n, mid.z + 60.0, 560.0 * n, HOT, k)
	v.add_light(hub() + h.at + Vector2(0, 40), -70.0 * n, 460.0 * n, Color(1.0, 0.50, 0.16), 1.5 * h.heat)
	for s in spouts:
		v.add_light((s.p as Vector2) + h.at, -20.0, 190.0 * float(s.s), HOT, 0.9 * (1.0 - float(s.t) / float(s.of)))
	if told.has("jet") and move == "hose":
		for i in range(3):
			var at: Vector2 = (told.jet[0] as Vector2).lerp(told.jet[1], 0.15 + 0.3 * i)
			h.lamp(v3(at, 0), 330.0, HOT, 0.8)
			v.add_light(at + h.at, 40.0, 240.0, HOT, 0.8)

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
		for s in stones:
			var o := m - stone_at(s)
			if float(s.u) < 1.1 and float(s.u) > 0.45:
				var end := Wound.SEEN + (s.dir as Vector2) * float(s.far)
				if m.distance_to(end) < 130.0:
					go += (m - end + Vector2(1, 0)).normalized() * 2.0
			if o.length() < 100.0:
				go += o.normalized()
		return [go.limit_length(1.0), false, false, Vector2.INF]
	var dash := false
	var want := Vector2(230.0 * sin(t * 0.45), 330.0)
	if heed:
		match move:
			"whirl":
				want = hub() + (m - hub()).normalized() * 690.0
				if want.y > 630.0:
					want = Vector2(0, 640)
				dash = ms == 1 and swept(m) < 60.0
			"hose":
				if ms == 1 and told.has("jet"):
					var a := (m - hub()).angle_to((told.jet[0] as Vector2) - hub()) * -float(told.s)
					want = m + (m - hub()).orthogonal().normalized() * float(told.s) * (-300.0 if a > 0.0 else 300.0)
					dash = absf(a) < 0.16
			"flood":
				want = hub() + Vector2(0, 200) if ms < 2 else want
			"stomp":
				for s in rings:
					if not _gap(s, (m - hub()).angle()):
						var gap := (s.gaps as Array).reduce(func(x, y): return x if absf(angle_difference(float(x), (m - hub()).angle())) < absf(angle_difference(float(y), (m - hub()).angle())) else y) as float
						want = hub() + Vector2.from_angle(gap) * maxf((m - hub()).length(), 420.0)
						dash = absf((m - hub()).length() - float(s.r) - 40.0) < 40.0
		for s in splits:
			var r: Dictionary = s.q
			var a: Vector2 = r.pts[0]
			var b: Vector2 = r.pts[-1]
			var o := m - Geometry2D.get_closest_point_to_segment(m, a, b)
			if o.length() < 110.0:
				go += (o.normalized() if o.length() > 2.0 else (b - a).orthogonal().normalized()) * 2.4
		for s in vents:
			var o := m - (s.p as Vector2)
			if o.length() < 130.0:
				go += (o.normalized() if o.length() > 2.0 else Vector2.RIGHT) * 2.2
		for s in globs:
			var o := m - (s.b as Vector2)
			if o.length() < 95.0 and float(s.t) > 0.0:
				go += (o.normalized() if o.length() > 2.0 else Vector2.RIGHT) * 1.8
	want = want.clamp(Vector2(-880, 40), Vector2(880, 635))
	go += ((want - m) / 70.0).limit_length(1.6)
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
