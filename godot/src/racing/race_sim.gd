extends RefCounted
## Drone racing simulation: one course, your racing drone, three rival drones,
## lap timing, hoops, collisions and the race result. Pure logic with no
## drawing (race_view.gd draws it), so a real 3D view can drive the same race
## later. World axes: x right, y up, z forward; the course is a closed loop.
##
## Every ship is a remote drone: a crash destroys the drone (it costs you a
## new one) but nobody dies. The money side lives in the RULES below and in
## the static helpers at the end, which read and write g.S.racing.

const LAPS := 3
const STEP := 10.0             # centreline sample spacing (world units)
const CORRIDOR := 72.0         # radius of the flyable tube around the centreline
const DRONE_R := 5.0
const CRUISE := 330.0          # top speed without boost
const BOOST := 490.0           # top speed while boosting
const ACCEL := 150.0
const STEER := 170.0           # lateral speed at full stick
const DRIFT := 0.3             # how hard corners push you outward
const DRIFT_MAX := 100.0       # cap on that push (units/s)
const HOOP_BOOST := 0.28       # boost meter refilled per hoop
const MISS_PENALTY := 1.0      # seconds added per missed hoop
const COUNTDOWN := 3.0

## Money: entry fee, drone price and prizes by finishing place.
const RULES := {"fee": 400.0, "drone": 2500.0, "prizes": [2400.0, 1100.0, 500.0, 0.0], "hull": 100.0}
const COURSE_NAME := "Shardline Circuit"

## Rival drones: name, sprite, faction glow, pace (fraction of cruise), boost use.
const RIVALS := [
	["Vharr \"Needle\"", "vx_race_vharr", Color("#ff4a3d"), 1.045, 0.55],
	["Concord \"Halo\"", "vx_race_concord", Color("#4ff0d2"), 1.0, 0.5],
	["Rustbanner \"Scrapjack\"", "vx_race_rust", Color("#8fe07a"), 0.955, 0.4],
]

var rng := RandomNumberGenerator.new()
var pts := PackedVector3Array()     # centreline samples, STEP apart
var fwd := PackedVector3Array()
var rgt := PackedVector3Array()
var upv := PackedVector3Array()
var curv := PackedFloat32Array()    # signed curvature toward the right (1/units)
var length := 0.0
var rocks: Array = []               # {p: Vector3, r, k (variant), spin, s, u, v, hit (obstacle)}
var hoops: Array = []               # {s, u, v, r, passed, missed}
var drone := {}
var rivals: Array = []
var state := "countdown"            # countdown, race, finished, crashed
var t := 0.0                        # time since the countdown started
var race_t := 0.0                   # race clock (after the countdown)
var events: Array = []              # [{kind, ...}] for the view: hoop, miss, hit, scrape, lap, finish, crash
var place := 0                      # finishing place (1-based) once finished
var results: Array = []             # [{name, time, you}] sorted

func _init(seed := 7):
	rng.seed = seed
	build_course()
	reset()

# ------------------------------------------------------------------ course

func build_course():
	# a lumpy closed loop: radius and height wander around a ring
	var ctrl: Array = []
	var n := 12
	for i in range(n):
		var a := float(i) / n * TAU
		var r := 1100.0 + rng.randf_range(-200.0, 200.0)
		var h := rng.randf_range(-200.0, 200.0)
		ctrl.append(Vector3(cos(a) * r, h, sin(a) * r * 0.8))
	# Catmull-Rom, densely sampled, then resampled by arc length
	var dense := PackedVector3Array()
	for i in range(n):
		var p0: Vector3 = ctrl[(i - 1 + n) % n]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[(i + 1) % n]
		var p3: Vector3 = ctrl[(i + 2) % n]
		for k in range(60):
			var q := float(k) / 60.0
			dense.append(p1.cubic_interpolate(p2, p0, p3, q))
	pts.clear()
	pts.append(dense[0])
	var acc := 0.0
	for i in range(1, dense.size() + 1):
		var a: Vector3 = dense[i - 1]
		var b: Vector3 = dense[i % dense.size()]
		var d := a.distance_to(b)
		while acc + d >= STEP:
			var f := (STEP - acc) / d
			a = a.lerp(b, f)
			d = a.distance_to(b)
			acc = 0.0
			pts.append(a)
		acc += d
	if pts[pts.size() - 1].distance_to(pts[0]) < STEP * 0.5:
		pts.remove_at(pts.size() - 1)
	length = pts.size() * STEP
	var m := pts.size()
	fwd.resize(m)
	rgt.resize(m)
	upv.resize(m)
	curv.resize(m)
	for i in range(m):
		var f: Vector3 = (pts[(i + 1) % m] - pts[(i - 1 + m) % m]).normalized()
		var r := f.cross(Vector3.UP).normalized()
		fwd[i] = f
		rgt[i] = r
		upv[i] = r.cross(f)
	for i in range(m):
		var df: Vector3 = fwd[(i + 6) % m] - fwd[(i - 6 + m) % m]
		curv[i] = df.dot(rgt[i]) / (STEP * 12.0)
	place_obstacles()

func place_obstacles():
	rocks.clear()
	hoops.clear()
	# start gate hoop
	var s := 260.0
	var side := 1.0
	while s < length - 300.0:
		var kind := rng.randi_range(0, 9)
		if kind < 6:
			# an obstacle rock with a hoop around it on the far side
			var dir := Vector2.from_angle(rng.randf_range(-PI, PI))
			if absf(dir.y) > 0.8:
				dir = Vector2(side, dir.y * 0.5).normalized()
			side = -side
			var rr := rng.randf_range(22.0, 32.0)
			var ro := dir * rng.randf_range(12.0, 24.0)
			add_rock(s, ro.x, ro.y, rr, true)
			var ho := -dir * 44.0
			hoops.append({"s": s, "u": ho.x, "v": ho.y, "r": 19.0})
		elif kind < 8:
			# a slalom pair of hoops
			hoops.append({"s": s, "u": 36.0 * side, "v": rng.randf_range(-20.0, 20.0), "r": 20.0})
			hoops.append({"s": s + 150.0, "u": -36.0 * side, "v": rng.randf_range(-20.0, 20.0), "r": 20.0})
			s += 150.0
		else:
			# a rock pair forming a gap with the hoop threaded through it
			var gv := rng.randf_range(-25.0, 25.0)
			add_rock(s, -46.0, gv, 24.0, true)
			add_rock(s + 20.0, 46.0, gv + 10.0, 22.0, true)
			hoops.append({"s": s + 10.0, "u": 0.0, "v": gv + 5.0, "r": 18.0})
		s += rng.randf_range(300.0, 430.0)
	# scenery: rocks outside the corridor, near and far
	var dist := 0.0
	while dist < length:
		for k in range(2):
			var a := rng.randf_range(-PI, PI)
			var off := rng.randf_range(CORRIDOR + 70.0, 620.0)
			var r := rng.randf_range(10.0, 40.0) * (1.0 + off / 400.0)
			add_rock(dist + rng.randf_range(0.0, 160.0), cos(a) * off, sin(a) * off * 0.7, r, false)
		dist += 160.0
	# a few huge rocks far off the line, for scale
	for k in range(10):
		var a := rng.randf_range(-PI, PI)
		add_rock(rng.randf_range(0.0, length), cos(a) * 1400.0, sin(a) * 800.0, rng.randf_range(160.0, 280.0), false)

func add_rock(s: float, u: float, v: float, r: float, obstacle: bool):
	s = fposmod(s, length)
	rocks.append({"p": at(s, u, v), "s": s, "u": u, "v": v, "r": r, "k": rng.randi_range(0, 9),
		"spin": rng.randf_range(-0.6, 0.6), "a0": rng.randf_range(0.0, TAU), "hit": obstacle})

## Sample index and blend for a distance along the course.
func idx(s: float) -> int:
	return int(fposmod(s, length) / STEP) % pts.size()

func centre(s: float) -> Vector3:
	s = fposmod(s, length)
	var i := int(s / STEP) % pts.size()
	var f := (s - i * STEP) / STEP
	return pts[i].lerp(pts[(i + 1) % pts.size()], f)

## World position at distance s with offset (u right, v up) in the tube.
func at(s: float, u: float, v: float) -> Vector3:
	var i := idx(s)
	return centre(s) + rgt[i] * u + upv[i] * v

func frame(s: float) -> Basis:
	var i := idx(s)
	return Basis(rgt[i], upv[i], fwd[i])

# ------------------------------------------------------------------- race

func reset():
	state = "countdown"
	t = 0.0
	race_t = 0.0
	place = 0
	results.clear()
	drone = {"s": 0.0, "dist": 0.0, "u": 0.0, "v": 0.0, "vu": 0.0, "vv": 0.0, "speed": 0.0, "boost": 0.6,
		"boosting": false, "hull": float(RULES.hull), "lap": 0, "lap_t": 0.0, "best_lap": 0.0, "penalty": 0.0,
		"hoop": 0, "time": 0.0, "steer": 0.0, "climb": 0.0, "hits": 0, "hoops_hit": 0, "hoops_missed": 0}
	rivals.clear()
	for i in range(RIVALS.size()):
		var rv: Array = RIVALS[i]
		rivals.append({"name": rv[0], "sprite": rv[1], "glow": rv[2], "pace": rv[3], "boosty": rv[4],
			"s": 50.0 + 40.0 * i, "dist": 50.0 + 40.0 * i, "u": [-34.0, 34.0, 0.0][i], "v": [-8.0, -8.0, 14.0][i],
			"speed": 0.0, "hoop": 0, "time": 0.0, "steer": 0.0, "wob": rng.randf_range(0.0, TAU), "boosting": false})
	# your drone starts at the back of the grid: overtake all three to win
	for h in hoops:
		h.passed = false
		h.missed = false

## One frame. steer/climb in -1..1, boost/brake held.
func step(dt: float, steer: float, climb: float, boost: bool, brake: bool):
	events.clear()
	t += dt
	if state == "countdown":
		if t >= COUNTDOWN:
			state = "race"
			events.append({"kind": "go"})
		return
	if state == "race":
		race_t += dt
	for r in rivals:
		step_rival(r, dt)
	if state == "race":
		step_drone(dt, steer, climb, boost, brake)
	elif state == "finished":
		# coast through the finish
		step_drone(dt, 0.0, 0.0, false, true)

func step_drone(dt: float, steer: float, climb: float, boost: bool, brake: bool):
	var d := drone
	d.steer = lerpf(float(d.steer), steer, minf(1.0, dt * 8.0))
	d.climb = lerpf(float(d.climb), climb, minf(1.0, dt * 8.0))
	d.boosting = boost and float(d.boost) > 0.0 and state == "race"
	var top := BOOST if d.boosting else CRUISE
	if brake:
		top = 170.0
	if d.boosting:
		d.boost = maxf(0.0, float(d.boost) - dt * 0.4)
	var acc := ACCEL * (2.2 if d.boosting else 1.0)
	if float(d.speed) > top:
		d.speed = maxf(top, float(d.speed) - 260.0 * dt)
	else:
		d.speed = minf(top, float(d.speed) + acc * dt)
	# lateral: stick plus the corner pushing you outward
	var sp := float(d.speed)
	var push := clampf(-curv[idx(d.s)] * sp * sp * DRIFT, -DRIFT_MAX, DRIFT_MAX)
	d.vu = lerpf(float(d.vu), steer * STEER + push, minf(1.0, dt * 6.0))
	d.vv = lerpf(float(d.vv), climb * STEER * 0.85, minf(1.0, dt * 6.0))
	d.u = float(d.u) + float(d.vu) * dt
	d.v = float(d.v) + float(d.vv) * dt
	var off := Vector2(d.u, d.v)
	if off.length() > CORRIDOR:
		# the tube wall: magnetic guide beacons shove you back and scrape speed
		off = off.limit_length(CORRIDOR)
		d.u = off.x
		d.v = off.y
		d.vu = float(d.vu) * -0.3
		d.vv = float(d.vv) * -0.3
		d.speed = float(d.speed) * (1.0 - 1.2 * dt)
		if rng.randf() < dt * 6.0:
			events.append({"kind": "scrape"})
	var s0 := float(d.s)
	var ds := sp * dt
	d.s = s0 + ds
	d.dist = float(d.dist) + ds
	if state == "race":
		d.lap_t = float(d.lap_t) + dt
		check_hoops(s0, float(d.s))
		check_rocks()
		# lap line at s = 0 (multiples of length)
		if floor(float(d.dist) / length) > float(d.lap) - 0.5 and float(d.dist) >= (int(d.lap) + 1) * length:
			d.lap = int(d.lap) + 1
			var lt := float(d.lap_t)
			if float(d.best_lap) <= 0.0 or lt < float(d.best_lap):
				d.best_lap = lt
			d.lap_t = 0.0
			for h in hoops:
				h.passed = false
				h.missed = false
			if int(d.lap) >= LAPS:
				finish()
			else:
				events.append({"kind": "lap", "lap": d.lap, "time": lt})

func check_hoops(s0: float, s1: float):
	var a := fposmod(s0, length)
	var b := a + (s1 - s0)
	for h in hoops:
		var hs := float(h.s)
		if h.passed or h.missed:
			continue
		if (a < hs and hs <= b) or (a < hs + length and hs + length <= b):
			var miss := Vector2(drone.u, drone.v).distance_to(Vector2(h.u, h.v))
			if miss <= float(h.r):
				h.passed = true
				drone.boost = minf(1.0, float(drone.boost) + HOOP_BOOST)
				drone.hoops_hit = int(drone.hoops_hit) + 1
				events.append({"kind": "hoop", "s": hs})
			else:
				h.missed = true
				drone.penalty = float(drone.penalty) + MISS_PENALTY
				drone.hoops_missed = int(drone.hoops_missed) + 1
				events.append({"kind": "miss", "s": hs})

func check_rocks():
	var s := fposmod(float(drone.s), length)
	for r in rocks:
		if not r.hit:
			continue
		var ds := absf(s - float(r.s))
		ds = minf(ds, length - ds)
		if ds > float(r.r) + DRONE_R:
			continue
		var rel := Vector3(float(drone.u) - float(r.u), float(drone.v) - float(r.v), ds)
		if rel.length() < float(r.r) + DRONE_R:
			hit_rock(r, Vector2(rel.x, rel.y))
			return

func hit_rock(r: Dictionary, rel: Vector2):
	var dmg := 15.0 + float(drone.speed) * 0.07
	drone.hull = float(drone.hull) - dmg
	drone.hits = int(drone.hits) + 1
	drone.speed = float(drone.speed) * 0.35
	# shove the drone clear of the rock, across the tube
	var push := rel.normalized() if rel.length() > 0.1 else Vector2(1, 0)
	var clear := push * (float(r.r) + DRONE_R + 2.0)
	drone.u = float(r.u) + clear.x
	drone.v = float(r.v) + clear.y
	drone.vu = push.x * 120.0
	drone.vv = push.y * 120.0
	drone.s = float(drone.s) + 2.0
	events.append({"kind": "hit", "damage": dmg})
	if float(drone.hull) <= 0.0:
		drone.hull = 0.0
		state = "crashed"
		events.append({"kind": "crash"})

func step_rival(r: Dictionary, dt: float):
	var racing := state != "countdown"
	if not racing:
		return
	r.wob = float(r.wob) + dt
	# aim for the next hoop if it is close, else the racing line
	var s := fposmod(float(r.s), length)
	var tu := 0.0
	var tv := 0.0
	var best := 1e9
	for h in hoops:
		var ahead := fposmod(float(h.s) - s, length)
		if ahead < best and ahead < 320.0:
			best = ahead
			tu = float(h.u)
			tv = float(h.v)
	if best > 320.0:
		tu = sin(float(r.wob) * 0.7) * 20.0
		tv = cos(float(r.wob) * 0.5) * 12.0
	r.u = move_toward(float(r.u), tu, STEER * 0.8 * dt)
	r.v = move_toward(float(r.v), tv, STEER * 0.7 * dt)
	r.steer = clampf((tu - float(r.u)) / 40.0, -1.0, 1.0)
	# pace with bursts of boost, slowing a little in tight corners
	r.boosting = fposmod(float(r.wob) * 0.37, 1.0) < float(r.boosty) * 0.45
	var top := CRUISE * float(r.pace) * (1.0 - minf(0.15, absf(curv[idx(s)]) * 60.0))
	if r.boosting:
		top *= 1.22
	r.speed = move_toward(float(r.speed), top, ACCEL * 1.3 * dt)
	r.s = float(r.s) + float(r.speed) * dt
	r.dist = float(r.dist) + float(r.speed) * dt
	if float(r.time) <= 0.0 and float(r.dist) >= LAPS * length:
		r.time = race_t

func finish():
	state = "finished"
	drone.time = race_t + float(drone.penalty)
	# rivals still racing get a projected time from their pace
	results.clear()
	for r in rivals:
		var tm := float(r.time)
		if tm <= 0.0:
			var left := LAPS * length - float(r.dist)
			tm = race_t + left / maxf(60.0, CRUISE * float(r.pace) * 1.05)
		results.append({"name": r.name, "time": tm, "you": false})
	results.append({"name": "You", "time": float(drone.time), "you": true})
	results.sort_custom(func(x, y): return float(x.time) < float(y.time))
	for i in range(results.size()):
		if results[i].you:
			place = i + 1
	events.append({"kind": "finish", "place": place})

## Live race order (1-based place of the player) by distance flown.
func live_place() -> int:
	var p := 1
	for r in rivals:
		if float(r.dist) > float(drone.dist):
			p += 1
	return p

func lap_progress() -> float:
	return fposmod(float(drone.dist), length) / length

## A simple pilot for tests and screenshots: heads for the next hoop and
## leans into corners. Returns [steer, climb, boost].
func autopilot() -> Array:
	var d := drone
	var s := fposmod(float(d.s), length)
	var tu := 0.0
	var tv := 0.0
	var best := 1e9
	for h in hoops:
		if h.get("passed", false) or h.get("missed", false):
			continue
		var ahead := fposmod(float(h.s) - s, length)
		if ahead < best:
			best = ahead
			tu = float(h.u)
			tv = float(h.v)
	if best > 500.0:
		tu = 0.0
		tv = 0.0
	var sp := float(d.speed)
	var ff := clampf(curv[idx(s)] * sp * sp * DRIFT, -DRIFT_MAX, DRIFT_MAX) / STEER
	var steer := clampf((tu - float(d.u)) / 18.0 - float(d.vu) / 300.0 + ff, -1.0, 1.0)
	var climb := clampf((tv - float(d.v)) / 18.0 - float(d.vv) / 300.0, -1.0, 1.0)
	return [steer, climb, float(d.boost) > 0.3 and best > 160.0]

# ------------------------------------------------------------ money helpers

## How far the stakes scale with your progress: 1 for a new corporation,
## growing with the square root of lifetime earnings (40k CR -> 1x,
## 4M CR -> 10x), so prizes stay worth racing for all game.
static func stake(S: Dictionary) -> float:
	return clampf(sqrt(maxf(float(S.get("earned", 0.0)), 1.0) / 40000.0), 1.0, 250.0)

## Entry fee, drone price and prizes at your current progress, rounded to
## tidy numbers. k overrides the scale (a race keeps the stake it launched with).
static func money(S: Dictionary, k := -1.0) -> Dictionary:
	if k <= 0.0:
		k = stake(S)
	var r := func(x: float) -> float:
		var m := pow(10.0, floor(log(maxf(x, 1.0)) / log(10.0)) - 1.0)
		return round(x / m) * m
	return {"k": k, "fee": r.call(RULES.fee * k), "drone": r.call(RULES.drone * k),
		"prizes": [r.call(RULES.prizes[0] * k), r.call(RULES.prizes[1] * k), r.call(RULES.prizes[2] * k), 0.0]}

## Racing career state inside the shared save.
static func career(S: Dictionary) -> Dictionary:
	if not S.has("racing") or typeof(S.racing) != TYPE_DICTIONARY:
		S.racing = {}
	var c: Dictionary = S.racing
	for k in ["drones", "races", "wins", "podiums", "lost"]:
		if not c.has(k):
			c[k] = 0
	for k in ["best", "best_lap", "prizes", "spent"]:
		if not c.has(k):
			c[k] = 0.0
	return c

## Why you can't race right now ("" when you can).
static func entry_lock(S: Dictionary) -> String:
	var c := career(S)
	if int(c.drones) < 1:
		return "You need a racing drone"
	var fee := float(money(S).fee)
	if float(S.credits) < fee:
		return "Entry fee is " + str(int(fee)) + " CR"
	return ""

static func buy_drone(S: Dictionary) -> bool:
	var c := career(S)
	var price := float(money(S).drone)
	if float(S.credits) < price:
		return false
	S.credits = float(S.credits) - price
	c.drones = int(c.drones) + 1
	c.spent = float(c.spent) + price
	return true

## Pay the entry fee when the drone launches.
static func pay_fee(S: Dictionary) -> bool:
	if entry_lock(S) != "":
		return false
	var c := career(S)
	var m := money(S)
	S.credits = float(S.credits) - float(m.fee)
	c.spent = float(c.spent) + float(m.fee)
	c.stake = float(m.k)          # the race pays out at the stake it launched with
	c.races = int(c.races) + 1
	return true

## Settle a race: prize for a finish, a lost drone for a crash. Returns the prize.
func settle(S: Dictionary) -> float:
	var c := career(S)
	if state == "crashed":
		c.drones = maxi(0, int(c.drones) - 1)
		c.lost = int(c.lost) + 1
		return 0.0
	if state != "finished":
		return 0.0     # abandoned mid-race: the fee is gone, the drone flies home
	var prize := float(money(S, float(c.get("stake", 1.0))).prizes[clampi(place - 1, 0, 3)])
	c.prizes = float(c.prizes) + prize
	if place == 1:
		c.wins = int(c.wins) + 1
	if place <= 3:
		c.podiums = int(c.podiums) + 1
	if float(c.best) <= 0.0 or float(drone.time) < float(c.best):
		c.best = float(drone.time)
	if float(drone.best_lap) > 0.0 and (float(c.best_lap) <= 0.0 or float(drone.best_lap) < float(c.best_lap)):
		c.best_lap = float(drone.best_lap)
	return prize
