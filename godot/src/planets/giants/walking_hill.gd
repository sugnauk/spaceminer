extends "res://src/planets/giants/hillback.gd"
## The Hillback of the story (hill_walk.gd): the same animal and the same
## fight, but a village has been built on it. Before the fight it means nobody
## any harm: it shakes in its sleep, gets up, strolls about, comes to a herding
## horn and lies down to listen. It can't be hurt then, only annoyed. Led home,
## it turns round and round and goes back to sleep.

const STROLL := 58.0
const CALLED := 122.0            # ... when it comes to a horn
const ARRIVE := 290.0            # it stops this far from one
const LISTEN := 13.0             # s it lies there
const SPIN := 4.2                # s it turns round before it lies down for good
const SINK := 3.0                # ... and s that takes
const ANGER := 140.0             # damage it takes from you before it has had enough
const FACES := PI * 0.5 + 0.95
const HOUSES := [["vx_st_home_1", 34, 1, 0.16, 0.74, -FACES], ["vx_st_home_2", -38, -1, 0.16, 0.66, -FACES + 0.3], ["vx_st_bell", -3, 1, 0.12, 0.95, -FACES]]
const RIDE := [[6, 1, 0.34], [-14, 1, 0.36]]          # where the two up there stand

var built: Array = []            # what still stands on it
var loose: Array = []            # ... and what has just come off: {nm, a, p, t, k, r}
var litter: Array = []           # where that lies
var tremble := 0.0
var call_to := Vector2.INF
var far_call := false            # the long horn: home
var roam_to := Vector2.INF
var leg := 0
var anger := 0.0
var shot_t := -99.0
var swung := 0.0                 # how far it has turned, lying down

func _init(hunt):
	var led: bool = str(hunt.terms.get("way", "")) == "led"
	if led:                                            # done, but not dead
		hunt.terms.done = false
	super(hunt)
	if led:
		hunt.terms.done = true
	if not h.story():
		return
	p = h.trail_bed() if led else h.hill_p()
	yaw = FACES
	built = HOUSES.duplicate(true)
	for i in [0, 1, 4]:
		trees[i] = false
	if h.phase == "walk":                              # you left while it was up
		for k in ["answer", "up", "name", "roar"]:
			told[k] = true
		bed = {"p": p, "yaw": yaw}
		lift = Body.STAND
		_roam()
	_plant()
	_pose()

func slain() -> bool:
	return st in ["dying", "dead"]

func _pose():
	super()
	if h.story() or not built.is_empty():
		o.built = built

func up() -> bool:
	return st in ["roam", "come", "listen", "balk", "settle"]

func _roam():
	_to("roam")
	call_to = Vector2.INF
	far_call = false
	roam_to = Vector2.INF

## A horn at q. False while it has other things on its mind.
func hear(q: Vector2, home := false) -> bool:
	if not st in ["roam", "come", "listen"]:
		return false
	call_to = q
	far_call = home
	_to("come")
	h.sound("hill_call", -5.0)
	return true

# ------------------------------------------------------------------- states

func _st_sleep(dt: float):
	super(dt)
	tremble = move_toward(tremble, 0.0, dt * 0.5)
	lift += 3.5 * tremble * sin(sc.t * 27.0)
	roll = 0.02 * tremble * sin(sc.t * 23.0)
	sway = lerpf(sway, sin(sc.t * 25.0), tremble * 0.7)

func _st_stir(dt: float):
	super(dt)
	if h.phase == "walk":
		if st == "paw":                                # it was only stretching
			_roam()
	elif not built.is_empty() and t > 7.0:
		_throw_off()

func _amble(dt: float, at: Vector2, v: float, rate := 0.85) -> float:
	var off := _face(dt, at, rate)
	_eye(dt, at, 0.5)
	want_gape = 0.0
	want_split = 0.0
	roll = lerpf(roll, 0.0, minf(1.0, dt * 4.0))
	nod = lerpf(nod, 0.0, minf(1.0, dt * 4.0))
	tail_up = lerpf(tail_up, 26.0, minf(1.0, dt * 2.0))
	sway = lerpf(sway, 0.14 * sin(sc.t * 2.0), minf(1.0, dt * 3.0))
	_stance(dt, Body.STAND + 1.5 * sin(sc.t * 5.0) * clampf(absf(speed) / 80.0, 0.0, 1.0), 0.0, 54.0, -0.35, 2.4)
	_walk(dt, v * clampf(1.25 - off, 0.12, 1.0) if lift > Body.STAND * 0.7 else 0.0)
	_give_way(dt)
	return p.distance_to(at)

## Nowhere in particular.
func _st_roam(dt: float):
	if roam_to == Vector2.INF or t > 16.0 or p.distance_to(roam_to) < 90.0:
		roam_to = h.stroll(leg)
		leg += 1
		t = 0.0
	_amble(dt, roam_to, STROLL)

func _st_come(dt: float):
	var d := _amble(dt, h.trail_bed() if far_call else call_to, CALLED, 1.1)
	if h.fence_on and fwd().x < -0.2 and p.x + fwd().x * NOSE < h.fence_x + 26.0 and p.x > h.fence_x:
		_balk()
	elif far_call and d < 34.0:
		_to("settle")
		swung = 0.0
	elif not far_call and (d < ARRIVE or t > 22.0):
		_to("listen")
		h.sound("hill_groan", -4.0)

## Down on its belly by the horn, humming to itself.
func _st_listen(dt: float):
	speed = move_toward(speed, 0.0, dt * 300.0)
	_go(dt)
	_face(dt, call_to, 0.4)
	_eye(dt, call_to, 0.6)
	var b := sin(t * 2.1)
	_stance(dt, 3.0 + b, -0.02, 22.0 + 3.0 * b, -0.14, 2.6)
	want_gape = 0.14 + 0.10 * b
	tail_up = lerpf(tail_up, 10.0, minf(1.0, dt * 2.0))
	sway = lerpf(sway, 0.2 * sin(sc.t * 2.1), minf(1.0, dt * 2.0))
	if not struck and lift < 9.0:
		struck = true
		_kick({"z": -26.0, "sway": -4.0, "tail_z": -90.0})
		h.quake(0.5, p, 600.0)
		h.sound("hill_step", -1.0)
		for i in range(10):
			h.dust(p + fwd() * rng.randf_range(-100.0, 100.0) + fwd().orthogonal() * (95.0 if i % 2 else -95.0), 2.0, rng.randf_range(0.6, 1.1), 18.0)
	if t > LISTEN and not h.climbing:
		_roam()

## Down far enough for a rope to reach.
func low() -> bool:
	return st == "listen" and lift < 10.0

## The live fence: up on its hind legs, and back the way it came.
func _balk():
	_to("balk")
	call_to = Vector2.INF
	far_call = false
	h.sound("hill_hurt", 0.0)
	h.zap(p + fwd() * NOSE)
	_kick({"pitch": 1.4, "z": 60.0, "sway": 8.0})

func _st_balk(dt: float):
	if t < 1.0:
		speed = move_toward(speed, 0.0, dt * 700.0)
		_go(dt)
		_stance(dt, Body.STAND + 8.0, 0.24, 78.0, 0.3, 6.0)
		want_gape = 0.8
		return
	if not struck:
		struck = true
		h.sound("hill_roar", -2.0)
		_throw(1)
	_amble(dt, h.stroll(0), 190.0, 1.9)
	if t > 5.0:
		_roam()

## Round and round, like a dog in a basket, and down.
func _st_settle(dt: float):
	if t < SPIN:
		var turn_ := TAU / SPIN * dt
		yaw = wrapf(yaw + turn_, -PI, PI)
		speed = move_toward(speed, 26.0, dt * 200.0)
		_go(dt)
		_stance(dt, Body.STAND - 6.0, 0.0, 30.0, -0.6, 3.0)
		head_a = lerpf(head_a, 0.6, minf(1.0, dt * 3.0))
		if t + dt >= SPIN:
			swung = lift
		return
	var u := (t - SPIN) / SINK
	speed = move_toward(speed, 0.0, dt * 200.0)
	_go(dt)
	var k := smoothstep(0.0, 1.0, u)
	lift = lerpf(swung, Body.LIE, k)
	pitch = 0.05 * sin(k * PI)
	head_a = lerpf(head_a, 0.0, minf(1.0, dt * 2.0))
	head_z = lerpf(30.0, 4.0, k)
	head_out = lerpf(48.0, 40.0, k)
	tilt = lerpf(-0.6, -0.1, k)
	tail_up = lerpf(tail_up, 4.0, minf(1.0, dt * 2.0))
	want_gape = 0.5 * sin(clampf(u * 1.4, 0.0, 1.0) * PI)      # a yawn
	shut = u > 0.75
	if rng.randf() < 0.6:
		var e := (Vector2.from_angle(rng.randf() * TAU) * Vector2(Body.LX, Body.WY) * V).rotated(yaw)
		_clods(p + e, e.normalized(), 8, 0.6, 0.6)
	if not struck and u > 0.45:
		struck = true
		h.quake(0.9, p, 900.0)
		h.sound("giant_slam", -2.0)
		_kick({"z": -30.0, "sway": 6.0})
		h.bed.leave(h.bed.WAVE, p, Vector2(165, 165), 12.0, 5.0, 1.5, 0.0, 2.4)
	if u >= 1.0:
		pitch = 0.0
		_to("sleep")
		h.asleep()

func _sunk() -> float:
	return 26.0 * (1.0 - smoothstep(SPIN + SINK * 0.4, SPIN + SINK, t)) if st == "settle" else super()

# ----------------------------------------------------------- into the fight

func wake(b: Dictionary):
	if st == "sleep":
		super(b)
		return
	bait = b
	call_to = Vector2.INF
	_to("rouse")
	h.sound("hill_snort", 1.0)

## It gets its feet under it and turns to whoever blew that horn. The rest is
## how it wakes anywhere (_st_stir, from its roar on).
func _st_rouse(dt: float):
	speed = move_toward(speed, 0.0, dt * 300.0)
	_go(dt)
	_face(dt, h.bait_at, 1.6)
	_eye(dt, h.bait_at)
	_stance(dt, Body.STAND, 0.0, 60.0, -0.35, 4.0)
	want_gape = 0.0
	roll = lerpf(roll, 0.0, minf(1.0, dt * 4.0))
	if t > 1.6:
		for k in ["answer", "up"]:
			told[k] = true
		for k in ["name", "roar"]:
			told.erase(k)
		head_out = 48.0
		_to("stir")
		t = 6.9

## Whatever is still standing up there goes over its shoulder.
func _throw_off():
	for q in built:
		var a := Body.on_shell(o, q[1], q[2], q[3])
		var away := fwd().orthogonal() * float(q[2]) + fwd() * rng.randf_range(-0.5, 0.5)
		loose.append({"nm": q[0], "a": a, "p": h.inside(p + away.normalized() * rng.randf_range(190.0, 250.0), 40.0), "t": 0.0, "k": q[4], "r": yaw + float(q[5])})
	built = []
	_shed(16)
	h.sound("hill_crash", -3.0)

func step(dt: float, off: bool):
	super(dt, off)
	for x in loose:
		x.t = float(x.t) + dt / 1.1
		if float(x.t) >= 1.0:
			litter.append({"p": x.p, "r": x.r})
			h.stones_fly(x.p, 14)
			h.quake(0.5, x.p, 420.0)
			h.sound("giant_crack", -4.0)
	loose = loose.filter(func(x): return float(x.t) < 1.0)

func _footfall(i: int, q: Vector2, run: float):
	super(i, q, run)
	if h.phase == "walk" and not sc.dead and float(sc.player.roll) <= 0.0 and sc.player.p.distance_to(q) < 28.0:
		sc.hurt_player(bite() * 0.2, q, true)
		h.shove(sc.player, q, 34.0)

# ------------------------------------------------- it can't be hurt, not yet

func shot(b: Dictionary, q: Vector2):
	if h.story() and not up():
		if st == "sleep" and _hill_hit(b.p, q):
			b.life = -1.0
		return
	super(b, q)

func _strike(key: String, dmg: float) -> float:
	if not h.story():
		return super(key, dmg)
	_annoy(dmg)
	return 0.05

func _wound(dmg: float):
	if not h.story():
		super(dmg)

func blast(at: Vector2, r: float, dmg: float):
	if not h.story():
		super(at, r, dmg)
	elif spots.any(func(x): return Vector2(x[2].x, x[2].y).distance_to(at) < r + float(x[3])):
		_annoy(dmg)

func _annoy(dmg: float):
	if not up() or st == "settle":
		return
	if h.freed:
		anger += dmg
		if anger > ANGER:
			h.provoked()
	elif sc.t - shot_t > 5.0:                          # it shakes itself, with people on it
		shot_t = sc.t
		h.say("shot")
		h.sound("hill_snort", 0.0)
		_kick({"roll": 0.8 * side, "sway": 9.0})
		_throw(1)

# ----------------------------------------------------------------- drawing

## Where somebody up there stands: [on the ground plane, height].
func rider(i: int) -> Array:
	var q: Array = RIDE[i]
	var a := Body.on_shell(o, q[0], q[1], q[2], 1.0)
	return [Vector2(a.x, a.y), a.z]

## The side of it you see, and the ground there: where a rope comes down.
func rope_p() -> Vector2:
	var n := fwd().orthogonal()
	n = n if n.y > 0.0 else -n
	return p + n * (Body.WY * V + 20.0)

func draw(v):
	super(v)
	for x in litter:
		if sc.visible_at(x.p, 70.0):
			v.put("vx_st_rubble", x.p, float(x.r), 1.3, Color(0, 0, 0, 1), h.ground(x.p), x.p.y)
	for x in loose:
		var u: float = x.t
		var a: Vector3 = x.a
		var q := Vector2(a.x, a.y).lerp(x.p, u)
		v.put_limb(str(x.nm), Vector3(q.x, q.y, lerpf(a.z, h.ground(x.p), u) + sin(u * PI) * 70.0), Basis(Vector3(0.5, 0.86, 0).normalized(), u * 4.0) * Basis(Vector3(0, 0, 1), float(x.r)), Vector3(0, 0, 10), float(x.k), 0.0, q.y + 120.0)
