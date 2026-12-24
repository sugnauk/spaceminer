extends RefCounted
## The Ice kraken: it lives under a frozen lake, and the lake is the floor you
## stand on. Whatever it does breaks some of that, and what is broken stays
## broken (ice_lake.gd). It has two halves:
##
##  arms, up to four at once, each with its own orders:
##   punch   the ice cracks in a ring, and an arm comes up through it
##   slam    leans back, and down along a line. It lies there stuck for two
##           seconds: that is when to cut it. On an old thick floe it leaves no
##           hole and stays stuck longer
##   sweep   low over the ice, round in a half circle: roll as it comes
##   throw   tears a slab out of the lake and lobs it where you are going
##   cross   (Veteran) two arms come down across each other
##  with four arms cut the head comes to look for you:
##   ram     swims under where you run and breaks the ice all along it, then
##           throws itself out on top. Into a thick floe it knocks itself out
##   loom    stands up out of a hole and spits, beak wide open
##   run, last  see giant_hunt.gd. At bay it hauls its whole length out on the
##           ice and drags itself at you. Its eyes are what to shoot
##
## kraken_body.gd draws it. An arm is a pose (six angles) eased to the next.

const Body := preload("res://src/planets/giants/kraken_body.gd")
const V := 1.5
const HP := [4500.0, 7600.0, 9200.0]
const WARN := [1.2, 1.0, 0.8]
const OPEN := [1.0, 0.9, 0.75]
const BITE := [72.0, 126.0, 152.0]                   # its biggest blow, before armour
const PACE := [170.0, 190.0, 215.0]                  # swimming
const UP := [2, 3, 3]                                # arms above the ice at once
const ARMS := 4
const EACH := 0.10                                   # of its health, in an arm
const TURN := 0.6                                    # what is left when they are gone
const FLEE := 0.25
const PARTS := [["arms", "Arms"], ["crown", "Crown"], ["fins", "Fins"], ["eye", "Eye"]]
const FLAT := 2.0                                    # s a slammed arm lies there
const STUCK := 4.4                                   # ... on a thick floe
const DOWN := -40.0                                  # an arm's root, when it stands
const GONE := -380.0                                 # ... and when none of it shows
const PUNCH_R := 50.0
const SLAM_R := 32.0
const FLY := 1.05                                    # s a slab is in the air
const RAM_R := 48.0
const RAM_V := 640.0
const LONG := 560.0                                  # a ram's longest line
const LIMP := [80.0, 14.0, -4.0, 0.0, 0.0, 0.0]

var h                                                # giant_hunt.gd
var sc
var lake
var rng: RandomNumberGenerator
var hp := 1.0
var top := 1.0
var part := {}                                       # key: health left (the arms keep their own)
var arms: Array = []
var stubs: Array = []                                # arms cut off, lying about: {list, t, z}
var st := "none"
var t := 0.0
var p := Vector2.ZERO                                # under the ice: where its head is
var yaw := PI * 0.5
var speed := 0.0
var glow := 0.35                                     # how bright its eyes are under the ice
var deep := 1.0                                      # 1 far down, 0 just under the ice
var cd := 1.6
var bag: Array = []
var last := ""
var changed := false
var again := 0                                       # orders still to give in this go
var again_t := 0.0
var ram := {}                                        # {a, b, d, l, s, opened, hit, floe}
var hp3 := Vector3.ZERO                              # the skull, when it shows
var look := Vector3(0, 1, 0)
var roll := 0.0
var gape := 0.0
var want_gape := 0.0
var shut := 0.0
var want_shut := 0.0
var frown := 0.3
var reach := 0.3                                     # its short arms: how far they stretch
var body: Array = []
var trail: Array = []                                # where it has dragged itself
var shown := false                                   # its head is above the ice
var stun := false
var struck := false
var turn := 0
var reel := 0.0
var gulp := 0.0
var flash := 0.0
var fly: Array = []                                  # slabs and spit in the air
var lips: Array = []                                 # rings of broken ice: {p, k, a}
var blots: Array = []
var bait := {}
var bitten := false
var way: Array = []
var spots: Array = []                                # this frame's targets: [place on the gun plane, piece, place, radius, arm]
var mouth := Vector2.INF
var taken := false
var told := {}
var o := {}                                          # the head's pose, for kraken_body.gd
var wary := 0
var arm_reach := 300.0
var push := 0.0                                      # how hard it is pulling itself along
var sing := 0.0

func _init(hunt):
	h = hunt
	sc = h.sc
	lake = h.lake
	rng = h.rng
	top = h.by_tier(HP) * float(h.terms.get("weak", 1.0))      # a story's can be a smaller one
	hp = top
	for q in PARTS:
		part[q[0]] = part_top(q[0])
	for k in h.terms.get("broken", []):
		part[k] = 0.0
	for i in range(ARMS):
		arms.append(_new_arm(i))
	if broken("arms"):
		for a in arms:
			a.st = "gone"
			a.hp = 0.0
	elif h.read("rig"):                               # one of them has had a drill through it
		arms[0].hp = arms[0].top * 0.5
	var ln: Array = Body.arm(Vector3.ZERO, {"pitch": Body.POSES.flat, "ground": func(_q): return 0.0, "rest": 1.0})
	arm_reach = Vector2(ln[-1][0].x, ln[-1][0].y).length() + 74.0
	p = h.lair
	glow = 0.0
	if slain():
		_lie_dead()

func slain() -> bool:
	return bool(h.terms.get("done", false))

func _new_arm(i: int) -> Dictionary:
	return {"i": i, "hp": top * EACH, "top": top * EACH, "st": "under", "t": 0.0, "p": Vector2.ZERO, "bear": 0.0, "pose": Body.POSES.poke.duplicate(), "turn": [0.0, 0.0, 0.0], "wave": 0.6, "rest": 0.0,
		"z": GONE, "to": Vector2.ZERO, "flash": 0.0, "hold": 0.0, "line": [], "done": false, "ph": i * 1.9, "guest": false, "cut": 1.0, "then": "", "seen": []}

func part_top(k: String) -> float:
	return top * (0.10 if k == "crown" else 0.08 if k == "fins" else 0.11)

func frac() -> float:
	return hp / top

func broken(k: String) -> bool:
	return part.has(k) and float(part[k]) <= 0.0

func broken_parts() -> Array:
	return part.keys().filter(func(k): return broken(k))

func pieces() -> Array:
	return PARTS.map(func(q):
		var k: float = clampf(float(part[q[0]]) / part_top(q[0]), 0.0, 1.0)
		if q[0] == "arms" and not broken("arms"):
			k = arms.reduce(func(s, a): return s + maxf(0.0, float(a.hp)) / float(a.top), 0.0) / ARMS
		return {"name": q[1], "k": k, "gone": broken(q[0])})

func warn() -> float:
	return h.by_tier(WARN) + (0.25 if h.read("carcass") else 0.0) + (0.15 if broken("eye") else 0.0)

func bite() -> float:
	return h.by_tier(BITE) * (1.0 if lake.wet.is_empty() else 0.6)      # water takes the worst of it

## How much of it can be hurt now, 0..1.
func open() -> float:
	if st == "lie" or reel > 0.0 or st == "pant":
		return 1.0
	if arms.any(func(a): return a.st in ["flat", "stuck"]):
		return 1.0
	return 0.5 if shown and st in ["loom", "last", "spit"] else 0.0

func ate() -> bool:
	return bitten

func whole() -> Array:
	return arms.filter(func(a): return not a.guest and float(a.hp) > 0.0)

func fwd() -> Vector2:
	return Vector2.from_angle(yaw)

func marker() -> Vector2:
	if st == "dead":
		return loot_at().get("p", sc.ramp_p)
	if not changed and h.phase == "fight":
		var a := _nearest(func(x): return x.st in ["flat", "stuck", "idle", "rear"])
		return a.p if not a.is_empty() else p
	return p

func look_at() -> Vector2:
	if h.phase == "wake":
		return h.bait_at
	if shown:
		return Vector2(hp3.x, hp3.y - 40.0)
	if not changed and h.phase == "fight":
		var c := Vector2.ZERO
		var n := 0
		for a in arms:
			if a.st not in ["under", "gone"]:
				c += a.p
				n += 1
		return c / n - Vector2(0, 50.0) if n > 0 else sc.player.p
	return p

func text() -> String:
	if st == "dying":
		return "%s is down" % h.terms.name
	if not lake.wet.is_empty():
		return "Swim for the edge!"
	match h.phase:
		"run":
			return "It's under the ice. Follow its light"
		"last":
			return "Shoot its eyes, and keep away from its beak" if reel <= 0.0 else "It's reeling: everything you have!"
	if changed:
		if st == "lie":
			return "It's out on the ice: shoot its head!"
		if st in ["line", "ram"]:
			return "It's coming up under you. Get off its line!"
		if st == "loom":
			return "Its beak is open: shoot its eyes, or feed it a grenade"
		return "Watch for its eyes under the ice. Put a thick floe between you"
	if arms.any(func(a): return a.st == "stuck"):
		return "The arm is stuck in the thick ice: cut it off!"
	if arms.any(func(a): return a.st == "flat"):
		return "The arm is down: shoot it now!"
	return "Cut its arms: %d left. They can't break the old thick floes" % whole().size()

# ------------------------------------------------------------------- states

func _to(x: String):
	st = x
	t = 0.0
	struck = false

func _put(a: Dictionary, x: String):
	a.st = x
	a.t = 0.0
	a.done = false

func wake(b: Dictionary):
	bait = b
	_to("stir")
	var from: Vector2 = lake.inside(h.bait_at + Vector2(620.0 if h.bait_at.x < h.field.get_center().x else -620.0, -90.0))
	p = from
	h.sound("krak_groan", 0.0)

func step(dt: float, off: bool):
	t += dt
	flash = maxf(0.0, flash - dt * 6.0)
	gape = move_toward(gape, want_gape, dt * 3.4)
	shut = move_toward(shut, want_shut, dt * 6.0)
	_fly_step(dt)
	for x in blots:
		x.t = float(x.t) + dt
	blots = blots.filter(func(x): return float(x.t) < 80.0)
	for x in stubs:
		x.t = float(x.t) + dt
		if float(x.t) > 9.0:
			x.z = float(x.z) - dt * 14.0
	stubs = stubs.filter(func(x): return float(x.t) < 13.0)
	if st == "dead":
		_pose()
		_push()
		return
	if h.phase in ["signs", "bait"]:
		_lurk(dt)
		_under()
		return
	if off and st != "dying":
		for a in arms:
			if a.st not in ["under", "gone"]:
				_ease(a, dt, "up", 2.0)
				_shape(a)
		_pose()
		_aim_points()
		_under()
		return
	if has_method("_st_" + st):
		call("_st_" + st, dt)
	for a in arms:
		_arm_step(a, dt)
	if h.phase == "fight":
		if not changed:
			_order(dt)
			if whole().is_empty() and st != "surface":
				_surface()
		elif frac() < FLEE and st == "swim":
			_run()
	_pose()
	_push()
	_gulp(dt)
	_aim_points()
	_allies()
	_under()

# ---------------------------------------------------------- before it comes

## Something under the ice: long, dark, never quite where you look.
func _lurk(dt: float):
	if h.phase not in ["signs", "bait"]:
		return
	glow = lerpf(glow, 0.16 + 0.12 * sin(sc.t * 0.5), dt)
	deep = 1.0
	var at: Vector2 = h.field.get_center() + Vector2(cos(sc.t * 0.055) * h.field.size.x * 0.40, sin(sc.t * 0.083) * h.field.size.y * 0.30)
	if sc.player.p.distance_to(p) < 460.0:            # it knows you're there
		at = lake.inside(sc.player.p + (p - sc.player.p).orthogonal().normalized() * 160.0)
		if not told.has("shape"):
			told["shape"] = true
			h.sound("krak_groan", -6.0)
			sc.g.notify("Something long went by under the ice", Color("#7fe6ff"))
	_swim(dt, at, 78.0, 0.8)

func _swim(dt: float, at: Vector2, pace: float, rate := 1.6) -> float:
	var d := at - p
	if d.length() > 6.0:
		yaw = rotate_toward(yaw, d.angle(), rate * dt)
	speed = move_toward(speed, pace * clampf(d.length() / 60.0, 0.15, 1.0), dt * 260.0)
	p += fwd() * speed * dt
	p = p if lake.on(p) else p.move_toward(h.field.get_center(), speed * 1.2 * dt)
	return d.length()

## The bait goes down the hole it hung in, and then it is everywhere.
func _st_stir(dt: float):
	var at: Vector2 = h.bait_at
	glow = lerpf(glow, 0.75, dt * 1.4)
	if t < 5.0:                                       # its lights come in from far off
		deep = 0.6
		var far := _swim(dt, at, 210.0 if t > 1.0 else 90.0, 2.4)
		if far < 120.0:
			t = maxf(t, 4.2)
		h.quake(0.16 * clampf(1.0 - far / 500.0, 0.0, 1.0), at, 900.0)
		if t > 2.6 and not told.has("ring"):
			told["ring"] = true
			h.sound("krak_crack", -2.0)
			lake.crack(at, 130.0, 0.7)
		return
	if not told.has("gulp"):
		told["gulp"] = true
		bitten = true
		p = at
		_break_out(at, 46.0, 1.1)
		h.sound("giant_gulp", 0.0)
		for i in range(7):
			sc.acts.bit("", at, h.ground(at) + 20.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 80.0), rng.randf_range(60.0, 160.0), 0.9, 0.6, "vx_act_chip")
	var u := t - 5.0
	if u > 0.9:
		var n := mini(4 if not broken("arms") else 2, int((u - 0.9) / 0.65) + 1)
		var left: Array = whole() if not broken("arms") else []
		for i in range(mini(n, left.size())):
			var a: Dictionary = left[i]
			if a.st == "under":
				var q := _spot_by(at, 170.0, 230.0, -PI * 0.5 + (i - (left.size() - 1) * 0.5) * 1.25)
				_mark(a, q, 0.55)
	if u > 3.0 and not told.has("head"):              # and in the middle of them, what they belong to
		told["head"] = true
		_break_out(at, 74.0, 1.6)
		h.quake(1.0, at, 1200.0)
	if u > 3.0:
		shown = u < 7.2
		var k := smoothstep(3.0, 4.0, u) * (1.0 - smoothstep(6.2, 7.2, u))
		var f: Vector2 = (sc.player.p - at)
		yaw = lerp_angle(yaw, f.angle(), minf(1.0, dt * 3.0))
		p = at
		_stand_head(at, lerpf(-150.0, 128.0, k), u)
		frown = 0.2 + 0.7 * smoothstep(4.0, 4.6, u)
		want_gape = smoothstep(4.0, 4.4, u) * (1.0 - smoothstep(5.8, 6.2, u))
		if u > 4.0 and not told.has("roar"):
			told["roar"] = true
			h.title()
			h.sound("krak_roar", 2.0)
		if u > 4.0 and u < 5.8:
			h.quake(0.45, at, 1000.0)
	if u > 7.3:
		shown = false
		_to("swim" if broken("arms") else "deep")
		if broken("arms"):
			changed = true
			sc.g.notify("It has no arms left to spare. It'll come for you itself", Color("#ff8a4a"))

func _break_out(at: Vector2, r: float, k := 1.0):
	lake.open(at, r)
	lake.crack(at, r * 2.4, 0.8)
	lake.splash(at, k)
	lake.burst(at, r / 50.0)
	_ring(at, r / 50.0)
	_debris(at, int(14 * k), k)

func _ring(at: Vector2, k: float):
	if not h.rock(at, 10.0).is_empty():
		return
	lips.append({"p": at, "k": k * 0.80, "a": rng.randf() * TAU, "t": sc.t})
	if lips.size() > 12:
		lips.pop_front()

func _debris(at: Vector2, n: int, k := 1.0, way_ := Vector2.ZERO):
	var z: float = h.ground(at)
	for i in range(n):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 170.0) * k + way_ * rng.randf()
		sc.acts.bit("", at + v * 0.12, z + 8.0, v, rng.randf_range(90.0, 260.0) * k, rng.randf_range(0.8, 1.6), rng.randf_range(0.7, 1.7), "vx_gb_krak_shard_%d" % (rng.randi() % 4))

## Its head up out of the water at `at`, z over the ice, facing the player.
func _stand_head(at: Vector2, z: float, u: float):
	var g: float = h.site_z(at)
	var f := fwd()
	var side := f.orthogonal()
	var sway := sin(u * 2.1) * 12.0
	hp3 = Vector3(at.x, at.y, g + z) + Vector3(f.x, f.y, 0) * 46.0 + Vector3(side.x, side.y, 0) * sway
	look = Vector3(f.x, f.y, -0.42 + 0.5 * gape + 0.05 * sin(u * 3.0)).normalized()
	roll = 0.08 * sin(u * 1.7)
	body = [Vector3(at.x, at.y, g + z - 78.0) - Vector3(f.x, f.y, 0) * 62.0 + Vector3(side.x, side.y, 0) * sway * 0.4,
		Vector3(at.x, at.y, g + z - 190.0) - Vector3(f.x, f.y, 0) * 78.0, Vector3(at.x, at.y, g + z - 420.0) - Vector3(f.x, f.y, 0) * 80.0]
	reach = lerpf(0.15, 0.55, gape)
	if z > -60.0:                                      # water off its crown, and the lake heaving round it
		for _k in range(2 if fmod(t, 40.0) < 3.4 else 0):
			_drip(hp3 + Vector3(rng.randf_range(-70, 70), rng.randf_range(-20, 40), rng.randf_range(-10, 30)), 20.0)
		if sc.t > float(told.get("ring", 0.0)):
			told["ring"] = sc.t + 0.6
			lake.wave(at, 0.48)

# -------------------------------------------------------------------- places

## A place r0..r1 from q for something to come up: on the lake, off the floes.
func _spot_by(q: Vector2, r0: float, r1: float, a := INF) -> Vector2:
	var best: Vector2 = lake.inside(q)
	var bs := -INF
	for i in range(18):
		var ang := (a + rng.randf_range(-0.5, 0.5)) if a != INF else rng.randf() * TAU
		var c := q + Vector2.from_angle(ang) * rng.randf_range(r0, r1)
		if not lake.on(c) or not h.rock(c, 46.0).is_empty():
			continue
		var s := rng.randf()
		for x in arms:
			if x.st not in ["under", "gone"]:
				s -= clampf(1.0 - (x.p as Vector2).distance_to(c) / 190.0, 0.0, 1.0) * 3.0
		s -= 1.2 if lake.hole(c) else 0.0             # it would rather break something
		s += 0.5 if c.y < q.y else 0.0                 # behind you it hides from the camera
		if s > bs:
			bs = s
			best = c
	return best

func _nearest(f: Callable) -> Dictionary:
	var best := {}
	for a in arms:
		if f.call(a) and (best.is_empty() or sc.player.p.distance_to(a.p) < sc.player.p.distance_to(best.p)):
			best = a
	return best

func _lead(s := 0.45) -> Vector2:
	return sc.player.p + (sc.player.get("vel", Vector2.ZERO) as Vector2) * s

# --------------------------------------------------------------- the arms

func _mark(a: Dictionary, at: Vector2, w := 1.0):
	a.p = at
	a.bear = (sc.player.p - at).angle() if sc.player.p.distance_to(at) > 40.0 else PI * 0.5
	a.z = GONE
	a.pose = Body.POSES.poke.duplicate()
	a.rest = 0.0
	a.turn = [0.0, 0.0, 0.0]
	_put(a, "mark")
	a.t = -warn() * w
	h.sound("krak_crack", -3.0)
	lake.crack(at, 78.0, 0.45)

func _ease(a: Dictionary, dt: float, pose: String, quick: float, mix := "", k := 0.0):
	var q: Array = Body.pose(pose, mix, k)
	for i in range(6):
		a.pose[i] = lerpf(a.pose[i], q[i], minf(1.0, dt * quick))

func _twist(a: Dictionary, dt: float, q: Array, quick: float):
	for i in range(3):
		a.turn[i] = lerpf(a.turn[i], q[i], minf(1.0, dt * quick))

func _arm_step(a: Dictionary, dt: float):
	a.t = float(a.t) + dt
	a.flash = maxf(0.0, float(a.flash) - dt * 6.0)
	if a.st in ["under", "gone"]:
		return
	call("_arm_" + str(a.st), a, dt)
	_shape(a)

func _shape(a: Dictionary):
	if a.st in ["under", "gone", "mark"]:
		a.line = []
		return
	var g: float = h.site_z(a.p)
	a.line = Body.arm(Vector3(a.p.x, a.p.y, g + float(a.z)), {"bear": a.bear, "pitch": a.pose, "turn": a.turn, "wave": a.wave, "t": sc.t + float(a.ph), "rest": a.rest, "ground": h.ground, "to": a.cut, "big": a.get("big", 1.0),
		"jolt": float(a.t) if a.st in ["flat", "stuck"] and not a.get("soft", false) else -1.0})
	_run_off(a)

## Water off an arm that has just come up out of the lake, and rings round
## where it stands in it.
func _run_off(a: Dictionary):
	var now: float = sc.t
	if a.st == "punch":
		a.dry = now + 3.2
	if now > float(a.get("ring", 0.0)) and a.z > -200.0 and a.st not in ["flat", "stuck"]:
		a.ring = now + rng.randf_range(0.7, 1.1)
		lake.wave(a.p, 0.45)
	var left := (float(a.get("dry", 0.0)) - now) / 3.2
	if left > 0.0 and a.line.size() > 4 and rng.randf() < 0.75 * left + 0.1:
		_drip(a.line[rng.randi_range(3, a.line.size() - 1)][0], 13.0)

func _drip(q: Vector3, r: float):
	var up: float = q.z - h.site_z(Vector2(q.x, q.y))
	if up > 14.0:
		sc.acts.bit("", Vector2(q.x, q.y) + Vector2.from_angle(rng.randf() * TAU) * r, q.z - 10.0, Vector2.ZERO, 0.0, sqrt(up / 150.0), rng.randf_range(0.9, 1.7), "vx_gb_krak_drop_%d" % (rng.randi() % 2))

func _arm_mark(a: Dictionary, _dt: float):
	h.quake(0.10, a.p, 260.0)
	if rng.randf() < 0.10:
		sc.acts.bit("", a.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(6.0, 40.0), h.ground(a.p) + 2.0, Vector2.ZERO, rng.randf_range(30.0, 80.0), 0.5, 0.6, "vx_gb_krak_shard_3")
	if a.t >= 0.0:
		_put(a, "punch")

func _arm_punch(a: Dictionary, dt: float):
	a.wave = 0.25
	a.z = lerpf(GONE, DOWN, ease(clampf(a.t / 0.26, 0.0, 1.0), 0.45))
	_ease(a, dt, "poke" if a.t < 0.22 else "up", 9.0 if a.t > 0.22 else 20.0)
	if a.t > 0.05 and not a.done:
		a.done = true
		if not lake.hole(a.p):
			_break_out(a.p, 44.0)
		else:
			lake.splash(a.p, 0.9)
		h.sound("krak_burst", 0.0)
		h.quake(0.6, a.p, 420.0)
		h.blow(a.p, PUNCH_R + 4.0, bite() * (0.7 if h.phase != "wake" else 0.4))
	if a.t > 0.85:
		_put(a, "idle")
		if a.then != "":                               # it was sent up to do something
			_do(a, a.then)

## Standing there, feeling for you.
func _arm_idle(a: Dictionary, dt: float):
	var d: Vector2 = sc.player.p - a.p
	a.bear = rotate_toward(a.bear, d.angle(), 1.5 * dt)
	a.z = lerpf(a.z, DOWN + 5.0 * sin(sc.t * 1.3 + a.ph), minf(1.0, dt * 4.0))
	a.wave = lerpf(a.wave, 0.8, dt * 2.0)
	a.rest = move_toward(a.rest, 0.0, dt * 3.0)
	_ease(a, dt, "up", 2.6, "hook", 0.5 + 0.5 * sin(sc.t * 0.7 + a.ph * 2.0))
	_twist(a, dt, [0.0, 0.12 * sin(sc.t + a.ph), 0.5 * sin(sc.t * 0.8 + a.ph)], 2.0)
	if a.guest and a.t > 1.2 or h.phase == "fight" and d.length() > arm_reach + 170.0 and a.t > 1.5:
		_sink(a)

func _sink(a: Dictionary):
	_put(a, "sink")
	h.sound("krak_splash", -8.0)

func _arm_sink(a: Dictionary, dt: float):
	_ease(a, dt, "under", 5.0)
	_twist(a, dt, [0.0, 0.0, 0.0], 5.0)
	a.rest = move_toward(a.rest, 0.0, dt * 4.0)
	a.wave = 0.2
	a.z = move_toward(a.z, GONE, dt * lerpf(60.0, 620.0, clampf(a.t / 0.6, 0.0, 1.0)))
	if a.z <= GONE + 1.0:
		_put(a, "under")
		a.guest = false

func _do(a: Dictionary, what: String):
	a.then = ""
	a.to = _lead(0.3)
	a.seen = []
	match what:
		"slam":
			_put(a, "rear")
			a.t = -warn()
			h.sound("krak_rise", -3.0)
		"sweep":
			_put(a, "wind")
			a.t = -warn() * 0.95
			a.side = 1.0 if rng.randf() < 0.5 else -1.0
			a.mid = (sc.player.p - a.p).angle()
			h.sound("krak_rise", -5.0)
		"throw":
			_put(a, "grab")
			a.t = -warn() - 0.35
			h.sound("krak_crack", 0.0)
			if not lake.hole(a.p):
				lake.open(a.p, 44.0)
		"sink":
			_sink(a)

## Where a slam will land: from the root out along the way it faces.
func _slam_end(a: Dictionary) -> Vector2:
	return a.p + Vector2.from_angle(a.bear) * (arm_reach if not a.get("short", false) else arm_reach * 0.8)

func _arm_rear(a: Dictionary, dt: float):
	a.soft = false
	var k := clampf(1.0 + a.t / warn(), 0.0, 1.0)
	_ease(a, dt, "rear" if k < 0.62 else "cock", 6.0)   # up, and then back for the blow
	_twist(a, dt, [0.0, 0.0, 0.06 * sin(sc.t * 30.0) * k], 8.0)
	a.wave = lerpf(a.wave, 0.12, dt * 6.0)
	a.z = lerpf(a.z, DOWN + 8.0, dt * 5.0)
	if k < 0.45:
		a.bear = rotate_toward(a.bear, (_lead(0.25) - a.p).angle(), 2.2 * dt)
	if a.t >= 0.0:
		_put(a, "slam")

func _arm_slam(a: Dictionary, dt: float):
	var k := clampf(a.t / 0.19, 0.0, 1.0)
	_ease(a, dt, "slam", 24.0 if k < 0.6 else 10.0, "flat", smoothstep(0.35, 1.0, k))
	a.rest = smoothstep(0.6, 1.0, k)
	a.wave = 0.0
	if k < 1.0:
		return
	a.pose = Body.POSES.flat.duplicate()
	a.rest = 1.0
	var e := _slam_end(a)
	var d: Vector2 = (e - a.p).normalized()
	var c := Geometry2D.get_closest_point_to_segment(sc.player.p, a.p, e)
	h.blow(c, SLAM_R, bite())
	for x in sc.allies:
		if not x.down and Geometry2D.get_closest_point_to_segment(x.p, a.p, e).distance_to(x.p) < SLAM_R:
			sc.hurt_ally(x, bite() * 0.5, a.p)
	h.sound("krak_slam", 1.0)
	h.quake(0.95, a.p.lerp(e, 0.6), 620.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.05)
	var floe := {}
	for i in range(3, 10):
		var f: Dictionary = h.rock(a.p.lerp(e, i * 0.1), -8.0)
		if not f.is_empty():
			floe = f
			break
	for i in range(8):
		var q: Vector2 = a.p.lerp(e, 0.25 + i * 0.1)
		if i % 3 == 1:
			lake.wave(q, 0.8 if floe.is_empty() and lake.on(q) else -1.0)
		if i % 2 == 0:
			h.dust(q + d.orthogonal() * rng.randf_range(-18, 18), 4.0, rng.randf_range(0.7, 1.2), 14.0)
		_debris(q, 2, 0.8, d.orthogonal() * (60.0 if i % 2 else -60.0))
	if not floe.is_empty():
		_put(a, "stuck")
		a.hold = STUCK * h.by_tier(OPEN) + (1.2 if h.read("dome") else 0.0)
		_hit_floe(floe)
		sc.g.notify("It's stuck fast in the old ice", Color("#8fe07a")) if not told.has("floe") else null
		told["floe"] = true
	else:
		_put(a, "flat")
		a.hold = FLAT * h.by_tier(OPEN) + (0.5 if h.read("dome") else 0.0)
		var wet_: bool = lake.on(a.p.lerp(e, 0.7))
		if wet_:                                       # the arm lies over what it broke
			lake.open_line(a.p + d * 70.0, a.p + d * (arm_reach - 30.0), 25.0)
			lake.crack(a.p.lerp(e, 0.6), 150.0, 0.6)
			for i in range(3):
				lake.splash(a.p.lerp(e, 0.35 + i * 0.25), 0.7, true)

func _hit_floe(s: Dictionary):
	s.state = int(s.state) + 1
	s.shake = 1.0
	h.sound("krak_crack", 2.0)
	_debris(s.p, 18, 1.1)
	if int(s.state) >= 2:
		h.sound("krak_burst", 0.0)
		lake.open(s.p, 74.0, false)
		lake.open(s.p + Vector2(-50, 0), 44.0, false)
		lake.open(s.p + Vector2(50, 0), 44.0, false)

func _arm_flat(a: Dictionary, dt: float):
	_ease(a, dt, "flat", 8.0)
	_twist(a, dt, [0.0, 0.03 * sin(a.t * 9.0), 0.10 * sin(a.t * 7.0)], 6.0)
	a.wave = 0.10 + 0.25 * smoothstep(a.hold - 0.5, a.hold, a.t)
	a.rest = 1.0
	if a.t > 0.42 and a.t - dt <= 0.42 and not a.line.is_empty() and not a.get("soft", false):      # the tip comes down last
		var e: Vector3 = a.line[-1][0]
		var at := Vector2(e.x, e.y)
		h.dust(at, 3.0, 0.8, 12.0)
		lake.wave(at, -0.7)
		h.quake(0.35, at, 380.0)
		h.sound("krak_slam", -9.0)
	if a.t > a.hold:
		a.dry = sc.t + 1.6
		_put(a, "lift")

func _arm_stuck(a: Dictionary, dt: float):
	_arm_flat(a, dt)
	a.wave = 0.12 + 0.35 * absf(sin(a.t * 5.0))       # it wrenches at it

func _arm_lift(a: Dictionary, dt: float):
	a.rest = move_toward(a.rest, 0.0, dt * 2.4)
	a.wave = 0.4
	_ease(a, dt, "up", 4.0)
	_twist(a, dt, [0.0, 0.0, 0.0], 4.0)
	if a.t > 0.75:
		_put(a, "idle")

## Drawn round to one side and low, then the whole way across.
func _arm_wind(a: Dictionary, dt: float):
	var k := clampf(1.0 + a.t / (warn() * 0.95), 0.0, 1.0)
	_ease(a, dt, "heave", 5.0, "flat", 0.65)
	_twist(a, dt, [0.0, -0.5 * a.side, -1.1 * a.side], 5.0)
	a.rest = move_toward(a.rest, 0.5, dt * 1.5)
	a.wave = 0.1
	if k < 0.55:
		a.mid = rotate_toward(a.mid, (sc.player.p - a.p).angle(), 1.6 * dt)
	a.bear = lerp_angle(a.bear, a.mid - a.side * 1.25, minf(1.0, dt * 6.0))
	if a.t >= 0.0:
		_put(a, "sweep")
		h.sound("krak_whoosh", 1.0)

const SWEEP_T := 0.80
func _arm_sweep(a: Dictionary, dt: float):
	var k := clampf(a.t / SWEEP_T, 0.0, 1.0)
	a.bear = a.mid + a.side * lerpf(-1.25, 1.25, smoothstep(0.0, 1.0, k))
	_ease(a, dt, "flat", 12.0)
	_twist(a, dt, [0.0, -0.45 * a.side, -0.75 * a.side], 9.0)
	a.rest = 0.9
	a.wave = 0.0
	for who in [sc.player] + sc.allies:
		if a.seen.any(func(x): return is_same(x, who)) or a.line.is_empty():
			continue
		for i in range(4, a.line.size()):
			var q: Vector3 = a.line[i][0]
			if Vector2(q.x, q.y).distance_to(who.p) < 27.0:
				if is_same(who, sc.player):
					if sc.dead or float(who.roll) > 0.0:
						break
					sc.hurt_player(bite() * 0.7, a.p, true)
					who.p = sc._move(who.p, Vector2.from_angle(a.bear + a.side * PI * 0.5) * 62.0, 6.0)
					h.sound("giant_bite", -3.0)
				elif not who.down:
					sc.hurt_ally(who, bite() * 0.4, a.p)
				a.seen.append(who)
				break
	if rng.randf() < 0.6 and a.line.size() > 12:
		var q: Vector3 = a.line[rng.randi_range(9, a.line.size() - 1)][0]
		h.dust(Vector2(q.x, q.y), 3.0, rng.randf_range(0.5, 0.9), 12.0)
	if k >= 1.0:
		a.soft = true                                  # it slides to a stop: no blow
		_put(a, "flat")
		a.hold = 1.1 * h.by_tier(OPEN)

## Tears a slab out of the lake, holds it up, and throws.
func _arm_grab(a: Dictionary, dt: float):
	var all := warn() + 0.35
	var k := clampf(1.0 + a.t / all, 0.0, 1.0)
	_ease(a, dt, "heave" if k < 0.3 else "hold", 7.0)
	a.wave = 0.15
	a.bear = rotate_toward(a.bear, (sc.player.p - a.p).angle(), 2.0 * dt)
	if k > 0.3 and not a.done:
		a.done = true
		h.sound("krak_burst", -4.0)
		lake.splash(a.p, 0.9, true)
	if k < 0.80:
		a.to = _lead(0.75)
	if a.t >= 0.0:
		_put(a, "fling")
		h.sound("krak_whoosh", -1.0)
		var q: Vector3 = a.line[-1][0] if not a.line.is_empty() else Vector3(a.p.x, a.p.y, 200.0)
		fly.append({"a": q, "p": a.to, "t": 0.0, "kind": "chunk", "r": rng.randf() * TAU, "done": false})

func _arm_fling(a: Dictionary, dt: float):
	_ease(a, dt, "fling", 16.0)
	a.wave = 0.1
	if a.t > 0.6:
		_put(a, "idle")

func _arm_cut(a: Dictionary, dt: float):
	a.cut = 0.42
	a.rest = move_toward(a.rest, 0.0, dt * 5.0)
	a.wave = 2.6
	_ease(a, dt, "poke", 5.0)
	if rng.randf() < 0.5 and not a.line.is_empty() and a.t < 1.6:
		var q: Array = a.line[-1]
		var v := Vector2(q[1].x, q[1].y) * 90.0 + Vector2.from_angle(rng.randf() * TAU) * 40.0
		sc.acts.bit("", Vector2(q[0].x, q[0].y), q[0].z, v, rng.randf_range(60.0, 140.0), 0.8, rng.randf_range(0.4, 0.9), "vx_act_ember")
	if a.t > 1.4:
		a.z = move_toward(a.z, GONE, dt * 260.0)
		if a.z <= -220.0:
			_put(a, "gone")

## Half of it comes away and lies there, still winding.
func _cut(a: Dictionary):
	a.hp = 0.0
	var piece: Array = []
	for q in a.line:
		if float(q[4]) >= 0.42:
			piece.append(q)
	if piece.size() > 3:
		stubs.append({"list": piece, "t": 0.0, "z": 0.0, "ph": rng.randf() * TAU, "from": (piece[0][0] as Vector3).z})
		var q: Vector3 = piece[0][0]
		_blot(Vector2(q.x, q.y), 1.8)
		for i in range(12):
			var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 160.0)
			sc.acts.bit("", Vector2(q.x, q.y), q.z + 10.0, v, rng.randf_range(60.0, 200.0), 1.1, rng.randf_range(0.5, 1.2), "vx_act_ember" if i % 2 else "vx_gb_krak_shard_%d" % (rng.randi() % 4))
	_put(a, "cut")
	h.sound("krak_cut", 1.0)
	h.sound("krak_hurt", 2.0)
	h.quake(0.8, a.p, 900.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	if a.guest:
		return
	var n := whole().size()
	hp = minf(hp, top * (1.0 - EACH * (ARMS - n)))
	if n > 0:
		sc.g.notify("An arm is off. %d to go" % n, Color("#ffcf4a"))
	else:
		part.arms = 0.0
		sc.g.notify("Its arms are cut. Now it has to come itself", Color("#ffcf4a"))
		sc.g.giants.on_break(h.terms, "arms")

func _blot(at: Vector2, k := 1.0):
	blots.append({"p": at, "k": k * rng.randf_range(0.8, 1.3), "a": rng.randf() * TAU, "t": 0.0})

# ---------------------------------------------------------- giving the orders

func _st_deep(dt: float):                              # while its arms fight, it lies below and watches
	glow = lerpf(glow, 0.5, dt)
	deep = 1.0
	_swim(dt, lake.inside(sc.player.p + Vector2(sin(sc.t * 0.3) * 260.0, -190.0 + 60.0 * cos(sc.t * 0.41))), 90.0, 0.9)

func _st_none(_dt: float):
	if h.phase == "fight":
		_to("swim" if broken("arms") else "deep")

func _busy(a: Dictionary) -> bool:
	return a.st in ["mark", "rear", "slam", "wind", "sweep", "grab"]

func _order(dt: float):
	if sc.dead:
		return
	if not lake.wet.is_empty() and lake.mercy > 0.0:   # nobody can dodge in the water: it lets you get out
		cd = maxf(cd, 0.8)
		again = 0
		return
	cd -= dt
	if again > 0:
		again_t -= dt
		if again_t <= 0.0:
			again = 0
			_attack(true)
		return
	var up := arms.filter(func(a): return a.st not in ["under", "gone", "cut", "sink"])
	if arms.any(func(a): return _busy(a)):
		return
	var want := mini(int(h.by_tier(UP)), whole().size())
	if up.size() < want and cd < 0.9:                  # fewer than it likes: another comes up near you
		var a: Dictionary = whole().filter(func(x): return x.st == "under").pick_random() if whole().any(func(x): return x.st == "under") else {}
		if not a.is_empty():
			_mark(a, _spot_by(sc.player.p, 150.0, 235.0))
			cd = maxf(cd, 0.7)
			return
	if cd > 0.0 or up.is_empty():
		return
	_attack(false)
	var n := whole().size()
	cd = rng.randf_range(1.2, 1.8) * h.by_tier([1.75, 1.3, 1.6]) * (0.85 if n <= 2 else 1.0)
	if h.tier() >= 5 and rng.randf() < 0.4:            # Elite: two at once
		again = 1
		again_t = rng.randf_range(0.3, 0.6)

func _attack(second: bool):
	var you: Vector2 = sc.player.p
	var free := arms.filter(func(a): return a.st == "idle")
	var near_ := free.filter(func(a): return (a.p as Vector2).distance_to(you) < arm_reach + 24.0)
	if bag.is_empty():
		bag = ["slam", "slam", "sweep", "throw", "slam", "punch"]
		if h.tier() >= 4:
			bag.append("cross")
		bag.shuffle()
	var k: String = bag.pop_back()
	if k == last and not bag.is_empty() and k != "slam":
		k = bag.pop_back()
	if k == "cross" and (near_.size() < 2 or second):
		k = "slam"
	if k in ["slam", "sweep"] and near_.is_empty():
		k = "throw" if not free.is_empty() and rng.randf() < 0.5 else "punch"
	if k == "throw" and free.is_empty():
		k = "punch"
	last = k
	match k:
		"slam":
			_do(near_.pick_random(), "slam")
		"cross":
			near_.shuffle()
			_do(near_[0], "slam")
			_do(near_[1], "slam")
			near_[1].t = near_[0].t - 0.18
		"sweep":
			_do(near_.pick_random(), "sweep")
		"throw":
			free.sort_custom(func(a, b): return (a.p as Vector2).distance_to(you) > (b.p as Vector2).distance_to(you))
			_do(free[0], "throw")
		"punch":                                       # one goes under, and comes up beneath you
			var a: Dictionary = {}
			for x in whole():
				if x.st == "under":
					a = x
			if a.is_empty() and not free.is_empty():
				free.sort_custom(func(x, y): return (x.p as Vector2).distance_to(you) > (y.p as Vector2).distance_to(you))
				_sink(free[0])
				return
			if not a.is_empty():
				var at := _lead(0.5)
				_mark(a, at if lake.on(at) and h.rock(at, 40.0).is_empty() else _spot_by(you, 110.0, 200.0))

# --------------------------------------------------------- the head comes up

func _surface():
	_to("surface")
	p = _spot_by(sc.player.p, 210.0, 280.0, -PI * 0.5)
	h.sound("krak_groan", 3.0)
	lake.crack(p, 210.0, 0.9)

func _st_surface(dt: float):
	glow = lerpf(glow, 1.0, dt * 2.0)
	h.quake(0.35 * smoothstep(0.0, 1.4, t) * (1.0 - smoothstep(4.6, 5.0, t)), p, 1000.0)
	if t < 1.5:
		deep = lerpf(deep, 0.0, dt * 2.0)
		return
	if not struck:
		struck = true
		_break_out(p, 78.0, 1.7)
		h.sound("krak_burst", 3.0)
		h.blow(p, 96.0, bite() * 0.6)
	shown = t < 5.3
	yaw = lerp_angle(yaw, (sc.player.p - p).angle(), minf(1.0, dt * 3.0))
	_stand_head(p, lerpf(-150.0, 134.0, smoothstep(1.5, 2.2, t) * (1.0 - smoothstep(4.6, 5.3, t))), t)
	frown = 1.0
	want_gape = smoothstep(2.1, 2.5, t) * (1.0 - smoothstep(4.2, 4.5, t))
	if t > 2.2 and not told.has("roar2"):
		told["roar2"] = true
		h.sound("krak_roar", 3.0)
		sc.g.notify("Now %s comes itself. Its eyes show under the ice: don't be where they're going" % h.terms.name, Color("#ff8a4a"))
	if t > 5.3:
		shown = false
		changed = true
		bag = ["loom", "ram", "ram"]
		cd = 1.4
		_to("swim")

## Under the ice, round you, its eyes always on you.
func _st_swim(dt: float):
	shown = false
	want_gape = 0.0
	want_shut = 0.0
	stun = false
	glow = lerpf(glow, 0.95, dt * 3.0)
	deep = lerpf(deep, 0.35, dt * 2.0)
	cd -= dt
	var you: Vector2 = sc.player.p
	var a := (p - you).angle() + 0.9 * (1.0 if sin(sc.t * 0.23) > 0.0 else -1.0)
	_swim(dt, lake.inside(you + Vector2.from_angle(a) * 250.0), h.by_tier(PACE) * (0.72 if broken("fins") else 1.0), 2.2)
	if cd > 0.0 or sc.dead:
		return
	if p.distance_to(you) > 460.0 and t < 4.0:
		return
	if bag.is_empty():
		bag = ["ram", "loom", "ram", "arms", "ram"]
		bag.shuffle()
	var k: String = bag.pop_back()
	if k == last and k != "ram" and not bag.is_empty():
		k = bag.pop_back()
	if k == "ram" and (wary > 0 or not lake.on(you) and h.rock(you).is_empty()):
		k = "loom" if last != "loom" else "arms"
	wary = maxi(0, wary - 1)
	last = k
	match k:
		"ram":
			_line_up()
		"loom":
			_loom()
		"arms":
			var n := 2 if h.tier() >= 4 else 1
			for i in range(n):
				var g := _guest()
				_mark(g, _spot_by(you, 150.0, 215.0), 1.0 + 0.3 * i)
				g.then = "slam" if i == 0 or rng.randf() < 0.5 else "sweep"
			cd = 2.6

## It has more arms than the four you cut, though none it will leave up long.
func _guest() -> Dictionary:
	for a in arms:
		if a.guest and a.st in ["under", "gone"]:
			arms.erase(a)
			break
	var a := _new_arm(arms.size())
	a.guest = true
	a.hp = top * 0.05
	a.top = a.hp
	a.big = 0.9
	arms = arms.filter(func(x): return x.st != "gone" or not x.guest)
	arms.append(a)
	return a

# ------------------------------------------------------------------ the ram

func _line_up():
	_to("line")
	t = -(warn() + 0.15)
	h.sound("krak_sing", 0.0)
	var d := _lead(0.4) - p
	if d.length() < 150.0:                             # too close to get up speed: from further off
		p = lake.inside(p - d.normalized() * 120.0)
	_track()

func _track():
	var d: Vector2 = _lead(0.45) - p
	yaw = d.angle()
	var f := fwd()
	var l := clampf(d.length() + 170.0, 300.0, LONG * (0.8 if broken("fins") else 1.0))
	while l > 120.0 and not lake.on(p + f * l):
		l -= 20.0
	var floe := {}
	var s := 60.0
	while s < l:
		var r: Dictionary = h.rock(p + f * s, 0.0)
		if not r.is_empty():
			floe = r
			l = maxf(60.0, s - 6.0)
			break
		s += 12.0
	ram = {"a": p, "b": p + f * l, "l": l, "s": 0.0, "opened": 0.0, "floe": floe}

func _st_line(dt: float):
	var k := clampf(1.0 + t / (warn() + 0.15), 0.0, 1.0)
	glow = lerpf(glow, 1.5, dt * 4.0)
	deep = lerpf(deep, 0.0, dt * 3.0)
	speed = 0.0
	if k < 0.6:
		_track()
	h.quake(0.18 * k, p, 500.0)
	if rng.randf() < 0.25 * k:
		var q: Vector2 = (ram.a as Vector2).lerp(ram.b, rng.randf())
		sc.acts.bit("", q, h.ground(q) + 2.0, Vector2.ZERO, rng.randf_range(30.0, 90.0), 0.5, 0.6, "vx_gb_krak_shard_3")
	if t >= 0.0:
		_to("ram")
		lake.crack((ram.a as Vector2).lerp(ram.b, 0.5), float(ram.l) * 0.55, 0.45)
		h.sound("krak_burst", 1.0)

func _st_ram(dt: float):
	var v: float = RAM_V * (0.74 if broken("fins") else 1.0)
	ram.s = minf(float(ram.l), float(ram.s) + v * dt)
	speed = v
	var f := fwd()
	p = (ram.a as Vector2) + f * float(ram.s)
	h.quake(0.6, p, 420.0)
	while float(ram.opened) < float(ram.s) - 20.0:
		ram.opened = float(ram.opened) + 44.0
		var q: Vector2 = (ram.a as Vector2) + f * float(ram.opened)
		if float(ram.opened) > 70.0:
			lake.open(q + f.orthogonal() * rng.randf_range(-10, 10), rng.randf_range(27.0, 37.0), int(ram.opened / 44.0) % 3 == 0)
			_debris(q, 3, 1.0, f * 90.0)
			if int(ram.opened / 44.0) % 2 == 0:
				lake.splash(q, 0.75, true)
	if not struck:
		var was: float = sc.player.hp
		if h.blow(p, RAM_R, bite()):
			struck = true
			h.shove(sc.player, p - f * 40.0, 60.0)
			h.sound("giant_bite", 0.0)
	else:
		for a in sc.allies:
			if not a.down and a.p.distance_to(p) < RAM_R and sc.t - float(a.get("run_t", -9.0)) > 1.0:
				a.run_t = sc.t
				sc.hurt_ally(a, bite() * 0.4, p)
	if float(ram.s) >= float(ram.l) - 1.0:
		var fl: Dictionary = ram.floe
		stun = not fl.is_empty() and int(fl.state) < 2
		if stun:
			_hit_floe(fl)
			wary = 2
			h.quake(1.4, p, 900.0)
			h.sound("krak_slam", 3.0)
			h.sound("krak_hurt", 1.0)
			_wound(top * 0.015)
			sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
			sc.g.notify("It hit the thick ice head first!", Color("#8fe07a"))
		_breach()

## Out of the water with everything it has, and down on top of the ice.
var out := {}                                        # {p, f, far, hold}
func _breach():
	_to("lie")
	var f := fwd()
	var far := 210.0 if not stun else 280.0
	if stun:                                         # thrown up over the floe's edge, or along it
		f = f.rotated(0.35 * (1.0 if rng.randf() < 0.5 else -1.0))
		yaw = f.angle()
	out = {"p": p, "f": f, "far": far, "hold": (2.7 if not stun else 4.8 + (0.8 if h.read("dome") else 0.0)) * h.by_tier(OPEN) + (0.9 if broken("crown") else 0.0)}
	_break_out(p, 66.0, 1.5)
	h.sound("krak_roar", -1.0)
	shown = true
	want_gape = 0.8
	speed = 0.0

func _st_lie(dt: float):
	var f: Vector2 = out.f
	var u := t
	var up := 0.62
	var g: float = h.site_z(out.p)
	var side := f.orthogonal()
	if u < up:                                        # the leap
		var k := u / up
		var at: Vector2 = out.p + f * float(out.far) * smoothstep(0.0, 1.0, k)
		var z := lerpf(-90.0, 44.0, k) + sin(k * PI) * 138.0
		hp3 = Vector3(at.x, at.y, g + z)
		look = Vector3(f.x, f.y, lerpf(1.1, -0.55, smoothstep(0.1, 0.95, k))).normalized()
		want_shut = 0.0
	elif u < up + float(out.hold):
		var at: Vector2 = out.p + f * float(out.far)
		if not struck:
			struck = true
			h.blow(at + f * 30.0, 74.0, bite() * 0.6)
			h.quake(1.2, at, 900.0)
			h.sound("krak_slam", 2.0)
			for i in range(7):
				h.dust(at + side * rng.randf_range(-70, 70) - f * rng.randf_range(-40, 90), 4.0, rng.randf_range(0.9, 1.5), 16.0)
			lake.crack(at, 190.0, 0.7)
			lake.wave(at, -1.0)
			lake.wave(at - f * 90.0, 1.1)
		var b := sin((u - up) * (3.0 if stun else 4.6))
		var end := smoothstep(float(out.hold) - 0.5, float(out.hold), u - up)
		hp3 = hp3.lerp(Vector3(at.x, at.y, h.ground(at) + 42.0 + 3.0 * b + 16.0 * end), minf(1.0, dt * 12.0))
		look = look.lerp(Vector3(f.x, f.y, -0.06 + 0.04 * b).rotated(Vector3(0, 0, 1), 0.10 * b).normalized(), minf(1.0, dt * 9.0))
		roll = lerpf(roll, (0.26 if stun else 0.10) * sin((u - up) * 1.7 + 0.6), minf(1.0, dt * 4.0))
		want_gape = (0.35 if stun else 0.25) + 0.15 * b
		want_shut = 0.55 if stun and fmod(u, 1.6) < 0.5 else 0.0
		frown = lerpf(frown, 0.0 if stun else 0.6, dt * 4.0)
		reach = 0.75 + 0.2 * b
	else:                                             # it lets itself slide back
		var k := smoothstep(0.0, 1.0, (u - up - float(out.hold)) / 1.0)
		var at: Vector2 = out.p + f * lerpf(float(out.far), -20.0, k)
		hp3 = Vector3(at.x, at.y, lerpf(hp3.z, g + lerpf(52.0, -130.0, smoothstep(0.4, 1.0, k)), minf(1.0, dt * 10.0)))
		look = Vector3(f.x, f.y, 0.35 * k).normalized()
		roll = lerpf(roll, 0.0, dt * 5.0)
		want_gape = 0.1
		reach = 1.0
		if k > 0.6 and not told.has("slid%d" % int(sc.t)):
			told["slid%d" % int(sc.t)] = true
			lake.splash(out.p, 1.2)
		if k >= 1.0:
			shown = false
			p = lake.inside(out.p)
			cd = rng.randf_range(0.8, 1.6)
			_to("swim")
			return
	# its body runs back over the ice and down the hole it came out of
	var back := Vector2(hp3.x, hp3.y)
	var l: float = maxf(20.0, back.distance_to(out.p))
	var hi: float = clampf(hp3.z - g, 0.0, 300.0)
	body = []
	for q in [[0.55, 0.62, 36.0], [0.95, 0.35, 34.0]]:
		if l > 120.0:
			var c: Vector2 = back.lerp(out.p, q[0]) + side * 14.0 * sin(sc.t * 1.6 + q[0] * 4.0)
			body.append(Vector3(c.x, c.y, g + maxf(q[2], hi * q[1])))
	var hole := out.p as Vector2
	body.append(Vector3(hole.x, hole.y, g - 30.0) - Vector3(f.x, f.y, 0) * 34.0)
	body.append(Vector3(hole.x, hole.y, g - 230.0) - Vector3(f.x, f.y, 0) * 44.0)
	body.append(Vector3(hole.x, hole.y, g - 460.0) - Vector3(f.x, f.y, 0) * 44.0)

# --------------------------------------------------------------- it looks out

func _loom():
	_to("loom")
	p = _spot_by(sc.player.p, 215.0, 270.0)
	t = -warn()
	volley = 0
	h.sound("krak_crack", 0.0)
	lake.crack(p, 120.0, 0.7)

var volley := 0
func _st_loom(dt: float):
	speed = 0.0
	glow = lerpf(glow, 1.3, dt * 4.0)
	deep = lerpf(deep, 0.0, dt * 4.0)
	if t < 0.0:
		return
	if not struck:
		struck = true
		_break_out(p, 68.0, 1.4)
		h.blow(p, 78.0, bite() * 0.7)
		h.sound("krak_burst", 1.0)
		h.quake(0.9, p, 600.0)
	shown = true
	if reel > 0.0:
		reel -= dt
		_stand_head(p, 92.0, t)
		look = Vector3(fwd().x, fwd().y, -0.8 + 0.12 * sin(sc.t * 9.0)).normalized()
		roll = 0.3 * sin(sc.t * 5.0)
		want_gape = 0.6
		want_shut = 0.5
		t = minf(t, 4.0)
		return
	var n := 2 if h.tier() < 5 else 3
	var stay := 1.0 + 1.25 * n + 0.6
	var k := smoothstep(0.0, 0.5, t) * (1.0 - smoothstep(stay, stay + 0.6, t))
	yaw = rotate_toward(yaw, (sc.player.p - p).angle(), 2.4 * dt)
	_stand_head(p, lerpf(-150.0, 118.0, k), t)
	frown = 0.8
	want_shut = 0.0
	var u := t - 0.7 - volley * 1.25                    # a breath, then it spits
	want_gape = (0.9 if u > 0.15 and u < 1.05 else 0.25) if volley < n else 0.2
	if volley < n and u > 0.62:
		volley += 1
		_spit(1 if h.tier() < 4 else 2)
	if t > stay + 0.6:
		shown = false
		cd = rng.randf_range(0.9, 1.6)
		lake.splash(p, 1.2)
		_to("swim")

func _spit(n: int):
	h.sound("krak_spit", 0.0)
	var m := Body.head_at(_o(), Vector3(30, 0, -6))
	for i in range(n):
		var at := _lead(0.6) + (Vector2.ZERO if i == 0 else Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(70.0, 120.0))
		fly.append({"a": m, "p": h.inside(at, 20.0), "t": -0.10 * i, "kind": "ink", "r": rng.randf() * TAU, "done": false})

func _fly_step(dt: float):
	for x in fly:
		x.t = float(x.t) + dt
		if float(x.t) >= FLY and not x.done:
			x.done = true
			var ink: bool = x.kind == "ink"
			h.blow(x.p, 40.0 if ink else 48.0, bite() * (0.42 if ink else 0.6))
			h.quake(0.35 if ink else 0.75, x.p, 340.0)
			h.sound("krak_splash" if ink else "krak_slam", -4.0 if ink else -1.0)
			_debris(x.p, 5 if ink else 14, 0.8 if ink else 1.1)
			h.dust(x.p, 4.0, 1.1, 14.0)
			if ink:
				_blot(x.p, 1.5)
				lake.crack(x.p, 84.0, 0.6)
				if lake.on(x.p):
					lake.open(x.p, 24.0, false)
			else:
				var s: Dictionary = h.rock(x.p)
				if s.is_empty():
					lake.open(x.p, 37.0)
					lake.splash(x.p, 0.9, true)
				lake.crack(x.p, 110.0, 0.7)
	fly = fly.filter(func(x): return not x.done)

# ------------------------------------------------------------- it runs

func _run():
	h.fled("run")
	h.refilled = false
	_to("run")
	var c: Vector2 = h.field.get_center()
	var x: float = h.field.size.x * (0.30 if sc.player.p.x < c.x else -0.30)
	way = [lake.inside(c + Vector2(x, 60.0)), h.lair]
	for a in arms:
		if a.st not in ["under", "gone", "cut"]:
			_sink(a)
	h.sound("krak_hurt", 2.0)
	sc.g.notify("It has had enough and gone deep. Reload, take the second box at the camp, and follow its light", Color("#8fe07a"))

func _st_run(dt: float):
	shown = false
	glow = lerpf(glow, 1.0 + 0.4 * sin(sc.t * 5.0), dt * 4.0)
	deep = lerpf(deep, 0.2, dt * 2.0)
	var far: float = p.distance_to(sc.player.p)
	var d := _swim(dt, way[0], 200.0 if far < 540.0 else 70.0, 1.8)
	if blots.is_empty() or (blots[-1].p as Vector2).distance_to(p) > 58.0:
		_blot(p + Vector2(rng.randf_range(-20, 20), rng.randf_range(-12, 12)), 0.9)
		lake.crack(p, 60.0, 0.4)
	if d < 50.0:
		if way.size() > 1:
			way.pop_front()
		elif far < 430.0:
			_haul()
		elif t > 40.0:                                 # you're taking your time: it comes looking
			way = [lake.inside(sc.player.p, 160.0)]

# ------------------------------------------------------------------- at bay

func _haul():
	h.to("last")
	_to("haul")
	yaw = (sc.player.p - p).angle()
	lake.crack(p, 200.0, 1.0)
	h.sound("krak_groan", 2.0)
	trail = []
	reel = 0.0

## Its whole length up out of the lake, an arm at a time.
func _st_haul(dt: float):
	var f := fwd()
	var g: float = h.site_z(p)
	h.quake(0.4, p, 900.0)
	if t < 1.0:
		glow = lerpf(glow, 1.5, dt * 3.0)
		return
	if not struck:
		struck = true
		out = {"p": p, "f": f}
		_break_out(p, 84.0, 1.8)
		h.blow(p, 100.0, bite() * 0.6)
		h.sound("krak_burst", 3.0)
		for s in [-1.0, 1.0]:
			var a := _guest()
			a.hand = s
			a.big = 0.78
			a.short = true
			_put(a, "hand")
	shown = true
	var k := smoothstep(1.0, 3.4, t)
	var pull := absf(sin((t - 1.0) * PI / 0.8))
	var at: Vector2 = (out.p as Vector2) + f * lerpf(0.0, 250.0, k)
	p = at
	hp3 = Vector3(at.x, at.y, g + lerpf(-70.0, 62.0, smoothstep(1.0, 1.7, t)) + 16.0 * pull)
	look = Vector3(f.x, f.y, 0.25 - 0.3 * k).normalized()
	want_gape = 0.5 + 0.5 * pull
	frown = 1.0
	push = pull
	_drag_body()
	if t > 3.5:
		h.sound("krak_roar", 3.0)
		turn = 0
		_to("last")
		t = -0.6

## Its body follows where its head has been.
func _drag_body():
	var q := Vector2(hp3.x, hp3.y)
	if trail.is_empty():
		trail = [q - fwd() * 40.0]
	if q.distance_to(trail[0]) > 14.0:
		trail.push_front(q)
		if trail.size() > 46:
			trail.pop_back()
	var g: float = h.site_z(q)
	body = []
	var hole: Vector2 = out.p
	var gone := 0.0
	var was := q
	var want := 92.0
	for x in trail:
		gone += was.distance_to(x)
		was = x
		if gone >= want and body.size() < 5:
			want += 84.0
			body.append(Vector3(x.x, x.y, h.ground(x) + 38.0 - 5.0 * body.size() + 5.0 * push * sin(body.size() * 1.4)))
	if body.size() < 5:                               # what hasn't come out yet hangs in the hole
		var f: Vector2 = out.f
		for i in range(5 - body.size()):
			var z := -40.0 - 150.0 * i
			body.append(Vector3(hole.x - f.x * 30.0, hole.y - f.y * 30.0, g + z))

func _crawl(dt: float, pace: float):
	push = pow(maxf(0.0, sin(sc.t * 3.6)), 1.4)
	var you: Vector2 = sc.player.p
	yaw = rotate_toward(yaw, (you - p).angle(), 0.95 * dt)
	speed = pace * push
	var q: Vector2 = h.inside(p + fwd() * speed * dt, 70.0)
	p = q
	if rng.randf() < 0.3 * push:
		h.dust(p + fwd().orthogonal() * rng.randf_range(-60, 60) - fwd() * 20.0, 3.0, rng.randf_range(0.5, 0.9), 8.0)
	if blots.is_empty() or (blots[-1].p as Vector2).distance_to(p) > 60.0:
		_blot(p, 1.2)
		lake.crack(p, 90.0, 0.55)

func _head_low(dt: float, z: float, tl: float, quick := 6.0):
	var f := fwd()
	var g: float = h.ground(p)
	hp3 = Vector3(p.x, p.y, lerpf(hp3.z, g + z, minf(1.0, dt * quick)))
	look = look.lerp(Vector3(f.x, f.y, tl).normalized(), minf(1.0, dt * quick)).normalized()
	_drag_body()

const CRAWL := [66.0, 74.0, 84.0]
func _st_last(dt: float):
	want_gape = 0.3
	want_shut = 0.0
	frown = 0.9
	reach = 0.4 + 0.4 * push
	roll = lerpf(roll, 0.05 * sin(sc.t * 3.6), dt * 4.0)
	_crawl(dt, h.by_tier(CRAWL))
	_head_low(dt, 56.0 + 10.0 * push, -0.08 + 0.12 * push)
	var you: Vector2 = sc.player.p
	var d := p.distance_to(you)
	var off := absf(angle_difference(yaw, (you - p).angle()))
	if t < 0.9 or sc.dead:
		return
	if d < 235.0 and off < 0.5 and last != "snap":
		_snap()
		return
	if t < 2.0:
		return
	turn += 1
	if turn % 2 == 1 or broken_hands():
		_to("spit")
		t = -warn() * 0.8
		last = "spit"
		volley = 0
		h.sound("giant_inhale", 0.0)
	else:
		last = "slap"
		_to("slap")
		var hands := arms.filter(func(a): return a.st == "hand")
		var a: Dictionary = hands.pick_random()
		a.bear = (you - _shoulder(a)).angle()
		_put(a, "hrear")
		a.t = -warn()
		if h.tier() >= 5 and hands.size() > 1:
			for b in hands:
				if not is_same(a, b):
					_put(b, "hrear")
					b.t = -warn() - 0.45

func broken_hands() -> bool:
	return not arms.any(func(a): return a.st == "hand")

func _snap():
	_to("snap")
	last = "snap"
	t = -warn()
	h.sound("krak_rise", 0.0)

func _snap_at() -> Vector2:
	return p + fwd() * 205.0

## Its beak: drawn back, then all of it at once.
func _st_snap(dt: float):
	var w := warn()
	if t < 0.0:
		var k := 1.0 + t / w
		if k < 0.55:
			yaw = rotate_toward(yaw, (sc.player.p - p).angle(), 1.8 * dt)
		p -= fwd() * 26.0 * dt
		want_gape = 0.35 + 0.65 * k
		push = 0.0
		_head_low(dt, 92.0, 0.10)
		reach = 0.1
		return
	if t < 0.20:
		p = h.inside(p + fwd() * 640.0 * dt, 60.0)
		_head_low(dt, 38.0, -0.1, 18.0)
		reach = 1.0
		return
	if not struck:
		struck = true
		want_gape = 0.0
		gape = 0.1
		var at := p + fwd() * 74.0
		h.blow(at, 68.0, bite())
		h.quake(0.9, at, 600.0)
		h.sound("giant_bite", 1.0)
		_debris(at, 10)
		if lake.on(at) and h.rock(at).is_empty():
			lake.open(at + fwd() * 26.0, 34.0)
		_to("pant")

## Spent: the best time there is.
func _st_pant(dt: float):
	push = 0.0
	var b := sin(t * 5.0)
	_head_low(dt, 40.0 + 3.0 * b, -0.05 + 0.03 * b, 5.0)
	want_gape = 0.3 + 0.15 * b
	want_shut = 0.0
	frown = 0.1
	reach = 0.7 + 0.2 * b
	if t > 2.3 * h.by_tier(OPEN):
		_to("last")

func _st_slap(dt: float):
	push = 0.0
	want_gape = 0.4
	_head_low(dt, 60.0, 0.0)
	yaw = rotate_toward(yaw, (sc.player.p - p).angle(), 0.5 * dt)
	if not arms.any(func(a): return a.st in ["hrear", "hslam"]) and t > 0.4:
		_to("last")

func _st_spit(dt: float):
	push = 0.0
	if reel > 0.0:
		_reel(dt)
		return
	yaw = rotate_toward(yaw, (sc.player.p - p).angle(), 1.2 * dt)
	_head_low(dt, 84.0, 0.06)
	want_gape = 0.95
	reach = 0.2
	var n := 2 if h.tier() < 5 else 3
	if t > 0.75 * volley and volley < n:
		volley += 1
		_spit(1 if h.tier() < 4 else 2)
	if t > 0.75 * n + 0.5:
		_to("last")

func _reel(dt: float):
	reel -= dt
	push = 0.0
	want_gape = 0.5 + 0.2 * sin(sc.t * 9.0)
	want_shut = 0.45
	frown = 0.0
	roll = 0.28 * sin(sc.t * 4.0)
	_head_low(dt, 34.0, -0.12 + 0.08 * sin(sc.t * 7.0))
	if reel <= 0.0:
		_to("last")

func _shoulder(a: Dictionary) -> Vector2:
	var f := fwd()
	return Vector2(hp3.x, hp3.y) - f * 78.0 + f.orthogonal() * 62.0 * float(a.get("hand", 1.0))

## The two arms it drags itself with, one after the other.
func _arm_hand(a: Dictionary, dt: float):
	var s: float = a.hand
	a.p = _shoulder(a)
	a.z = lerpf(a.z, 26.0, minf(1.0, dt * 6.0))
	var u := sin(sc.t * 3.6 + (0.5 if s > 0.0 else 0.0))
	a.bear = lerp_angle(a.bear, yaw + s * lerpf(1.55, 0.95, 0.5 + 0.5 * u), minf(1.0, dt * 6.0))
	_ease(a, dt, "grip", 6.0)
	_twist(a, dt, [0.0, -0.45 * s, -1.0 * s], 5.0)
	a.rest = lerpf(a.rest, 0.95, dt * 5.0)
	a.wave = 0.12

func _arm_hrear(a: Dictionary, dt: float):
	a.p = _shoulder(a)
	a.rest = move_toward(a.rest, 0.0, dt * 4.0)
	_ease(a, dt, "rear", 6.0)
	_twist(a, dt, [0.0, 0.0, 0.0], 6.0)
	if a.t < -warn() * 0.42:
		a.bear = rotate_toward(a.bear, (_lead(0.2) - a.p).angle(), 2.6 * dt)
	if a.t >= 0.0:
		_put(a, "hslam")

func _arm_hslam(a: Dictionary, dt: float):
	if not a.done:
		var k := clampf(a.t / 0.19, 0.0, 1.0)
		_ease(a, dt, "slam", 24.0, "flat", smoothstep(0.35, 1.0, k))
		a.rest = smoothstep(0.6, 1.0, k)
		a.wave = 0.0
		if k >= 1.0:
			a.done = true
			var e := _slam_end(a)
			var f: Vector2 = (e - a.p).normalized()
			h.blow(Geometry2D.get_closest_point_to_segment(sc.player.p, a.p, e), SLAM_R, bite() * 0.85)
			h.sound("krak_slam", 0.0)
			h.quake(0.8, a.p.lerp(e, 0.6), 520.0)
			if h.rock(e).is_empty():
				lake.open_line(a.p + f * 150.0, a.p + f * (arm_reach - 40.0), 22.0)
			for i in range(5):
				_debris(a.p.lerp(e, 0.35 + i * 0.13), 2, 0.8)
		return
	_ease(a, dt, "flat", 8.0)
	a.rest = 1.0
	if a.t > 1.2:
		_put(a, "hand")

# --------------------------------------------------------------- the pose

func _o() -> Dictionary:
	return {"head": hp3, "look": look, "roll": roll}

func _pose():
	o = {}
	if not shown:
		mouth = Vector2.INF
		return
	var lost := {}
	for k in broken_parts():
		lost[k] = true
	var you: Vector2 = sc.player.p
	o = {"head": hp3, "look": look, "roll": roll, "open": gape, "shut": shut, "aim": Vector3(you.x, you.y, h.ground(you) + 24.0), "lost": lost, "body": body, "frown": frown,
		"flap": 0.12 * sin(sc.t * 2.2) + (0.35 * push if h.phase == "last" else 0.0), "glow": 0.0 if st == "dead" else clampf(glow, 0.0, 1.2) * (1.0 - shut * 0.8), "flash": flash * 0.24, "ground": h.ground, "order": hp3.y - 4.0}
	o.arms = [] if hp3.z < h.site_z(p) - 20.0 else Body.feelers(o, sc.t, reach) if st != "dead" else Body.feelers(o, 0.6, 0.9)
	var m := Body.head_at(o, Vector3(27, 0, -7))
	mouth = Vector2(m.x, m.y - (m.z - h.ground(Vector2(m.x, m.y)) - sc.GUN_H) * sc.vox.view_tan)

## What the ice shows of it.
func _under():
	lake.under = []
	lake.eyes = []
	if st in ["none", "dead", "dying"] and h.phase not in ["signs", "bait"]:
		return
	var f := fwd()
	var side := f.orthogonal()
	if not shown:
		var k := lerpf(1.0, 0.72, deep)
		var was := p + f * 26.0 * k
		for i in range(5):                             # head, and the long body behind, swaying
			var q := p - f * (30.0 + i * 52.0) * k + side * sin(sc.t * 2.6 - i * 0.9) * (3.0 + 6.0 * i) * clampf(speed / 120.0, 0.25, 1.0)
			lake.under.append([was, q, [44.0, 47.0, 42.0, 30.0, 13.0][i] * k])
			was = q
		for s in [-1.0, 1.0]:
			var q: Vector2 = p - f * 190.0 * k + side * s * 12.0
			lake.under.append([q, q - f * 26.0 + side * s * (52.0 + 14.0 * sin(sc.t * 5.0)) * k, 12.0 * k])
			if s < 0.0 or not broken("eye"):
				lake.eyes.append([p + f * 16.0 * k + side * s * 36.0 * k, glow, lerpf(34.0, 25.0, deep)])

# -------------------------------------------------------------- being hit

func _spot(q: Vector3, key: String, r: float, a = null):
	var gz: float = h.ground(Vector2(q.x, q.y))
	if q.z < h.site_z(Vector2(q.x, q.y)) - 12.0:
		return
	spots.append([Vector2(q.x, q.y - (q.z - gz - sc.GUN_H) * sc.vox.view_tan), key, q, r, a])

func _aim_points():
	spots = []
	for a in arms:
		if a.st in ["under", "gone", "mark", "cut"]:
			continue
		for i in range(1, a.line.size(), 2):
			var q: Array = a.line[i]
			_spot(q[0], "arm", 25.0 * float(q[3]), a)
	if not shown or o.is_empty():
		return
	for s in [-1.0, 1.0]:
		var e := Body.head_at(o, Body.EYE * Vector3(1.15, s * 1.1, 1.1))
		_spot(e, "eyeR" if s > 0.0 else "eyeL", 25.0)
	_spot(Body.head_at(o, Vector3(4, 0, 4)), "head", 46.0)
	_spot(Body.head_at(o, Vector3(24, 0, -4)), "head", 30.0)
	var line := Body.Line.curve([hp3, hp3 - look * 90.0] + body, 6)
	var row := Body.Line.places(line, 60.0, 42.0, 5)
	for i in range(row.size()):
		_spot(row[i][0], "crown" if i < 3 else "fins", 44.0 if i < 3 else 34.0)

## How much of a round gets through there.
func soft(key: String, a = null) -> float:
	if h.phase == "wake" or st in ["surface", "haul"]:
		return 0.05
	if key == "arm":
		if a.get("hand", 0.0) != 0.0:
			return 0.45 if a.st == "hslam" and a.done else 0.2
		return 1.0 if a.st in ["flat", "stuck"] else 0.5 if a.st == "lift" else 0.28
	var down: bool = st in ["lie", "pant"] or reel > 0.0
	match key:
		"eyeL", "eyeR":
			if key == "eyeR" and broken("eye"):
				return 0.7
			return (1.15 if down else 1.0) * (1.0 - 0.6 * shut)
		"mouth":
			return 1.1
		"head":
			return 0.85 if down else 0.22
		"crown":
			return (0.9 if broken("crown") else 0.45) * (1.0 if down else 0.45)
		"fins":
			return 0.7 if broken("fins") else 0.45
	return 0.2

func _hit(a: Vector2, b: Vector2, from: Vector2, skip := []) -> Array:
	var best := INF
	var at: Array = []
	if mouth != Vector2.INF and gape > 0.55 and Geometry2D.get_closest_point_to_segment(mouth, a, b).distance_to(mouth) < 24.0:
		return [mouth, "mouth", hp3, 24.0, null]
	for x in spots:
		if skip.has(x[1]):
			continue
		var c := Geometry2D.get_closest_point_to_segment(x[0], a, b)
		if c.distance_to(x[0]) < float(x[3]):
			var d: float = (x[0] as Vector2).distance_to(from) - (60.0 if str(x[1]).begins_with("eye") else 0.0)
			if d < best:
				best = d
				at = x
	return at

func shot(b: Dictionary, q: Vector2):
	var x := _hit(b.p, q, b.p, b.get("wild", []))
	if x.is_empty():
		return
	var dir: Vector2 = (b.v as Vector2).normalized()
	var c: Vector2 = Geometry2D.get_closest_point_to_segment(x[0], b.p, q)
	var k := _strike(x, float(b.dmg))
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

func on_line(a: Vector2, b: Vector2) -> bool:
	return not _hit(a, b, a).is_empty()

func _strike(x: Array, dmg: float) -> float:
	var key: String = x[1]
	var k := soft(key, x[4])
	if k > 0.4:
		sc.feel.mark("hit")
	if key == "arm":
		var a: Dictionary = x[4]
		a.flash = 0.8 if k > 0.4 else 0.35
		var real := minf(dmg * k, maxf(0.0, float(a.hp)))
		a.hp = float(a.hp) - dmg * k
		if a.guest:
			_wound(dmg * k * (0.6 if not a.has("hand") else 0.5))
			if a.hp <= 0.0 and not a.has("hand"):
				_cut(a)
		else:
			_wound(real)
			if a.hp <= 0.0:
				_cut(a)
		return k
	_wound(dmg * k)
	flash = maxf(flash, 0.5 if k > 0.4 else 0.25)
	var pk: String = {"eyeL": "eye", "eyeR": "eye", "head": "", "mouth": "eye"}.get(key, key)
	if pk != "" and not broken(pk) and st != "dying":
		part[pk] = float(part[pk]) - dmg * maxf(k, 0.16) * (0.6 if pk == "eye" and h.phase != "last" else 1.0)
		if broken(pk):
			_break(pk)
	if key.begins_with("eye") and st == "last":        # it flinches, and shuts them a moment
		shut = maxf(shut, 0.30)
	return k

func _wound(dmg: float):
	if st in ["dying", "dead"]:
		return
	if h.phase == "fight" and changed and hp - dmg <= top * 0.02:
		dmg = maxf(0.0, hp - top * 0.02)                # it dies at its lair, not before
	if h.phase == "run":
		return
	hp -= dmg
	if hp <= 0.0:
		_die()

func _break(key: String):
	h.sound("giant_crack", 2.0)
	h.sound("krak_hurt", 1.0)
	h.quake(0.8, sc.player.p)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	flash = 1.0
	for x in spots:
		if x[1] == key or key == "eye" and x[1] == "eyeR":
			var at: Vector3 = x[2]
			for i in range(6):
				sc.acts.bit("", Vector2(at.x, at.y), at.z, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 190.0), rng.randf_range(60.0, 220.0), 1.6, rng.randf_range(0.6, 1.2), "vx_gb_krak_hook" if key == "crown" and i % 2 else "vx_act_ember")
	sc.g.notify(str({"crown": "Its crown of bone is broken: a ram leaves it lying longer now", "fins": "Its fins are torn: it swims and rams slower", "eye": "One eye is out: it's slower to find you"}[key]), Color("#ffcf4a"))
	sc.g.giants.on_break(h.terms, key)
	if h.phase == "last" and st in ["last", "spit", "slap", "snap", "pant"]:
		_to("spit")
		reel = 2.6 * h.by_tier(OPEN)

func swing(r: float, arc: float, dmg: float) -> bool:
	for x in spots:
		var c: Vector3 = x[2]
		var d := Vector2(c.x, c.y) - (sc.player.p as Vector2)
		if d.length() < r + float(x[3]) and c.z - h.ground(Vector2(c.x, c.y)) < 80.0 and absf(angle_difference(sc.aim.angle(), d.angle())) < arc + 0.4:
			_strike(x, dmg)
			return true
	return false

func blast(at: Vector2, r: float, dmg: float):
	var best := {}
	for x in spots:
		var c: Vector3 = x[2]
		var gd := Vector2(c.x, c.y).distance_to(at)
		if gd < r + float(x[3]) * 0.7 and c.z - h.ground(Vector2(c.x, c.y)) < 100.0:
			var id: String = str(x[1]) + (str(x[4].i) if x[4] != null else "")
			if not best.has(id) or gd < float(best[id][0]):
				best[id] = [gd, x]
	for id in best:
		_strike(best[id][1], dmg * (1.0 - 0.5 * clampf(float(best[id][0]) / (r + 30.0), 0.0, 1.0)) * (0.7 if id.begins_with("eye") else 0.9))
	lake.crack(at, r, 0.5)

## A grenade that crosses its open beak goes down.
func _gulp(dt: float):
	if gulp > 0.0:
		gulp -= dt
		if gulp <= 0.0:
			h.sound("explode", 0.0)
			h.sound("krak_hurt", 2.0)
			h.quake(1.0, sc.player.p, 900.0)
			sc.feel.hold = maxf(float(sc.feel.hold), 0.14)
			for i in range(8):
				sc.acts.smoke(Vector2(hp3.x, hp3.y) + Vector2.from_angle(rng.randf() * TAU) * 30.0, hp3.z, 1.5)
			for i in range(12):
				sc.acts.bit("", Vector2(hp3.x, hp3.y), hp3.z, fwd().rotated(rng.randf_range(-0.7, 0.7)) * rng.randf_range(60.0, 220.0), rng.randf_range(-20.0, 120.0), 1.1, rng.randf_range(0.6, 1.2), "vx_act_ember")
			flash = 1.0
			reel = 3.2 * h.by_tier(OPEN)
			if h.phase == "last":
				_to("spit")
				reel = 3.2 * h.by_tier(OPEN)
			_wound(top * 0.05)
		return
	if not shown or gape < 0.35 or mouth == Vector2.INF or not st in ["loom", "last", "spit", "snap", "pant"]:
		return
	var vt: float = sc.vox.view_tan
	for nd in sc.nades:
		if not bool(nd.player) or str(nd.kind) != "shock" and str(nd.kind) in sc.Boosts.HARMLESS:
			continue
		var q: Vector2 = nd.p - Vector2(0, (sc.nade_z(nd) - sc.GUN_H) * vt)
		if q.distance_to(mouth) < 42.0 or (nd.p as Vector2).distance_to(Vector2(hp3.x, hp3.y) + fwd() * 60.0) < 44.0:
			sc.nades.erase(nd)
			gulp = 0.55
			want_gape = 0.0
			h.sound("giant_gulp", 0.0)
			return

func _allies():
	if open() < 0.3 or spots.is_empty() or not h.fighting():
		return
	for a in sc.allies:
		if a.down or sc.t < float(a.get("giant_t", 0.0)):
			continue
		var good := spots.filter(func(x): return soft(x[1], x[4]) > 0.4)
		if good.is_empty():
			return
		var x: Array = good[rng.randi() % good.size()]
		var d: Vector2 = (x[0] as Vector2) - a.p
		if d.length() < 430.0:
			a.giant_t = sc.t + rng.randf_range(0.25, 0.5)
			a.face = d.angle()
			sc.bullets.append({"p": a.p + d.normalized() * 14.0, "o": a.p, "v": d.normalized() * 1100.0, "dmg": 9.0, "player": true, "from": a.p, "life": 0.5, "life0": 0.5, "col": Color("#ffd27a"), "shot": "tracer", "gun": ""})

## Whether it is in the way at q, for someone climbing out there.
func blocks(q: Vector2) -> bool:
	for a in arms:
		if a.st not in ["under", "gone", "mark"] and not a.has("hand") and float(a.z) >= -150.0 and q.distance_to(a.p) < 46.0:
			return true
	return shown and q.distance_to(Vector2(hp3.x, hp3.y)) < 120.0

## You can't walk through it.
func _push():
	for who in [sc.player] + sc.allies:
		if who.has("down") and bool(who.down):
			continue
		for a in arms:
			if a.st in ["under", "gone", "mark"] or a.has("hand") or float(a.z) < -150.0:
				continue
			var d: Vector2 = who.p - a.p
			if d.length() < 38.0:
				who.p = _shift(who.p, a.p + (d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * 38.0)
		if not shown or hp3.z - h.site_z(p) > 100.0 and st == "lie":
			continue
		var a0 := Vector2(hp3.x, hp3.y) + Vector2(look.x, look.y) * 40.0
		var a1 := Vector2(hp3.x, hp3.y) - Vector2(look.x, look.y) * 60.0
		var all: Array = [[a0, a1, 66.0]]
		if st in ["lie", "dead", "last", "pant", "slap", "spit", "snap"] and body.size() > 2:
			var was := a1
			for i in range(mini(3, body.size())):
				if body[i].z < h.site_z(p) - 4.0:
					break
				var q := Vector2(body[i].x, body[i].y)
				all.append([was, q, 50.0 - 9.0 * i])
				was = q
		for x in all:
			var c := Geometry2D.get_closest_point_to_segment(who.p, x[0], x[1])
			var d: Vector2 = who.p - c
			if d.length() < float(x[2]):
				who.p = _shift(who.p, c + (d.normalized() if d.length() > 0.5 else Vector2(0, 1)) * float(x[2]))

## Aside, though never into the water, nor against someone swimming out of it.
func _shift(from: Vector2, to: Vector2) -> Vector2:
	if lake.hole(from) or lake.hole(from + (to - from).limit_length(9.0)):
		return from
	return sc._move(from, (to - from).limit_length(9.0), 5.0)

# ----------------------------------------------------------------- its end

func _die():
	hp = 0.0
	fly = []
	reel = 0.0
	_to("dying")
	if not shown:
		out = {"p": p, "f": fwd()}
		shown = true
	for a in arms:
		if a.st not in ["under", "gone", "cut"]:
			_put(a, "limp")
	h.sound("krak_death", 3.0)
	h.quake(1.2, sc.player.p, 900.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.3)

func _arm_limp(a: Dictionary, dt: float):
	if a.has("hand"):
		a.p = _shoulder(a)
	if a.t < 2.2:
		a.wave = 1.6
		a.rest = move_toward(a.rest, 0.0, dt * 2.0)
		_ease(a, dt, "rear", 4.0)
	else:
		a.wave = lerpf(a.wave, 0.0, dt * 3.0)
		_ease(a, dt, "grip" if a.has("hand") else "flat", 5.0)
		a.rest = move_toward(a.rest, 1.0, dt * 2.5)
		_twist(a, dt, [0.0, 0.3, 0.8], 2.0)

## Up as far as it can still go, and over on its side; its lights go out.
func _st_dying(dt: float):
	var f := fwd()
	var g: float = h.ground(p)
	push = 0.0
	if t < 2.2:
		hp3 = hp3.lerp(Vector3(p.x, p.y, g + 118.0), minf(1.0, dt * 3.0))
		look = look.lerp(Vector3(f.x, f.y, 0.75).rotated(Vector3(0, 0, 1), 0.5 * sin(t * 8.0)).normalized(), minf(1.0, dt * 6.0)).normalized()
		roll = 0.35 * sin(t * 7.0)
		want_gape = 1.0
		want_shut = 0.0
		reach = 0.5 + 0.5 * sin(t * 11.0)
		glow = 1.2 + 0.4 * sin(t * 21.0)
		h.quake(0.4, p, 900.0)
	else:
		var u := clampf((t - 2.2) / 0.55, 0.0, 1.0)
		hp3 = Vector3(p.x, p.y, g + lerpf(118.0, 36.0, ease(u, 2.4)))
		look = look.lerp(Vector3(f.x, f.y, -0.05).normalized(), minf(1.0, dt * 9.0)).normalized()
		roll = lerpf(roll, 0.42, minf(1.0, dt * 6.0))
		want_gape = 0.30
		want_shut = 0.95 * smoothstep(3.0, 4.6, t)
		reach = 0.9
		glow = 1.0 * (1.0 - smoothstep(3.0, 4.8, t))
		if u >= 1.0 and not told.has("down"):
			told["down"] = true
			h.quake(1.6, sc.player.p, 1200.0)
			h.sound("krak_slam", 4.0)
			for i in range(14):
				h.dust(p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 130.0), 4.0, rng.randf_range(0.9, 1.6), 18.0)
			lake.crack(p, 240.0, 0.9)
	_drag_body()
	if t > 5.2:
		_lie_dead()
		h.killed()

func _lie_dead():
	st = "dead"
	t = 0.0
	taken = bool(h.terms.get("taken", false))
	if h.terms.has("lie"):
		var q: Array = h.terms.lie
		p = Vector2(float(q[0]), float(q[1]))
		yaw = float(q[2])
		for k in h.terms.get("broken", []):
			part[k] = 0.0
	else:
		h.terms.lie = [p.x, p.y, yaw]
		h.terms.broken = broken_parts()
	hp = 0.0
	shown = true
	gape = 0.3
	want_gape = 0.3
	shut = 0.95
	want_shut = 0.95
	roll = 0.42
	reach = 0.9
	glow = 0.0
	var f := fwd()
	look = Vector3(f.x, f.y, -0.05).normalized()
	var g: float = h.ground(p)
	hp3 = Vector3(p.x, p.y, g + 36.0)
	if body.size() < 4 or trail.is_empty():
		out = {"p": p - f * 420.0, "f": f}
		body = []
		var side := f.orthogonal()
		for i in range(5):
			var c := p - f * (92.0 + 84.0 * i) + side * 16.0 * i * (0.4 + 0.3 * i) * 0.5
			body.append(Vector3(c.x, c.y, g + 36.0 - 5.0 * i))
	arms = arms.filter(func(a): return a.st == "limp")
	_pose()

func loot_at() -> Dictionary:
	return {} if st != "dead" or taken else {"p": _reach_spot()}

## Where you can stand at its head: in front of its face, or the nearest place
## to that with ice under it and nothing in the way.
func _reach_spot() -> Vector2:
	var c := Vector2(hp3.x, hp3.y)
	for r in [112.0, 130.0, 150.0]:
		for k in range(13):
			var q: Vector2 = c + fwd().rotated((k + 1) / 2 * 0.24 * (1.0 if k % 2 else -1.0)) * r
			if lake.firm(q, 12.0) and not sc.blocked(q, 7.0):
				return q
	# the ice is gone round its face: the nearest that is left, on any side
	for r in range(112, 640, 24):
		for k in range(24):
			var q: Vector2 = c + fwd().rotated((k + 1) / 2 * TAU / 24.0 * (1.0 if k % 2 else -1.0)) * r
			if lake.firm(q, 12.0) and not sc.blocked(q, 7.0):
				return q
	return c + fwd() * 112.0

func loot() -> Array:
	taken = true
	h.terms.taken = true
	return sc.g.giants.loot(h.terms)

# ----------------------------------------------------------------- drawing

func marks() -> Array:
	var out_: Array = []
	for a in arms:
		match str(a.st):
			"mark":
				out_.append({"p": a.p, "r": PUNCH_R, "k": 1.0 + a.t / warn()})
			"rear", "hrear", "slam", "hslam":
				if a.st in ["slam", "hslam"] and a.t > 0.2:
					continue
				var root: Vector2 = a.p + Vector2.from_angle(a.bear) * 34.0
				out_.append({"p": root, "to": _slam_end(a), "r": SLAM_R - 4.0, "k": minf(1.0, 1.0 + a.t / warn())})
			"wind":
				out_.append({"p": a.p, "r": arm_reach + 6.0, "a0": a.mid - a.side * 1.25, "a1": a.mid + a.side * 1.25, "k": 1.0 + a.t / warn()})
			"sweep":
				out_.append({"p": a.p, "r": arm_reach + 6.0, "a0": a.bear, "a1": a.mid + a.side * 1.25, "k": 1.0})
			"grab":
				if a.t > -warn() * 0.6:
					out_.append({"p": a.to, "r": 48.0, "k": 0.25})
	for x in fly:
		out_.append({"p": x.p, "r": 40.0 if x.kind == "ink" else 48.0, "k": 0.3 + 0.7 * clampf(float(x.t) / FLY, 0.0, 1.0)})
	match st:
		"line":
			out_.append({"p": ram.a, "to": ram.b, "r": RAM_R - 6.0, "k": 1.0 + t / (warn() + 0.15)})
		"ram":
			out_.append({"p": p, "to": ram.b, "r": RAM_R - 6.0, "k": 1.0})
			if (ram.floe as Dictionary).is_empty():
				out_.append({"p": (ram.b as Vector2) + fwd() * 210.0, "r": 74.0, "k": float(ram.s) / float(ram.l) * 0.6})
		"lie":
			if t < 0.62:
				out_.append({"p": (out.p as Vector2) + (out.f as Vector2) * (float(out.far) + 30.0), "r": 74.0, "k": 0.6 + 0.4 * t / 0.62})
		"loom":
			if t < 0.0:
				out_.append({"p": p, "r": 78.0, "k": 1.0 + t / warn()})
		"surface":
			if t < 1.5:
				out_.append({"p": p, "r": 96.0, "k": t / 1.5})
		"haul":
			if t < 1.0:
				out_.append({"p": p, "r": 100.0, "k": t})
		"snap":
			if t < 0.2:
				out_.append({"p": _snap_at() if t < 0.0 else p + fwd() * 74.0, "r": 68.0, "k": 1.0 + minf(0.0, t) / warn()})
	return out_

func draw(v):
	var none := Color(0, 0, 0, 1)
	for x in blots:
		if sc.visible_at(x.p, 30.0) and not lake.hole(x.p):
			v.put("vx_gb_krak_blot", x.p, x.a, float(x.k) * minf(1.0, 0.3 + float(x.t) * 3.0), none, h.ground(x.p), x.p.y - 60.0)
	for x in lips:
		if sc.visible_at(x.p, 110.0):
			v.put("vx_gb_krak_lip", x.p, x.a, float(x.k), none, sc.site_lift(x.p) - 1.5, x.p.y - 46.0 * float(x.k))
	for x in stubs:
		_draw_stub(v, x)
	for a in arms:
		if not a.line.is_empty() and sc.visible_at(a.p, 420.0):
			Body.draw_arm(v, a.line, {"ground": h.ground, "flash": float(a.flash) * 0.24, "cut": float(a.cut) < 1.0, "order": -80.0 if a.has("hand") else 0.0})
			if a.st == "grab" and a.done and a.line.size() > 3:
				var q: Vector3 = a.line[-1][0] + (a.line[-1][1] as Vector3) * 40.0
				v.put("vx_gb_krak_chunk", Vector2(q.x, q.y), a.bear + 0.4, 1.15, none, q.z - 26.0, maxf(a.p.y, q.y) + 2.0)
	for x in fly:
		if float(x.t) < 0.0:
			continue
		var k := float(x.t) / FLY
		var a: Vector3 = x.a
		var q := Vector2(a.x, a.y).lerp(x.p, k)
		var z := lerpf(a.z, h.ground(x.p), k) + sin(k * PI) * 95.0
		if x.kind == "ink":
			for i in range(3):
				var kk := maxf(0.0, k - i * 0.035)
				var qq := Vector2(a.x, a.y).lerp(x.p, kk)
				v.put("vx_gb_krak_shard_%d" % i, qq, float(x.r) + sc.t * 6.0, 1.7 - 0.4 * i, Color(0, 0, 0.35, 1), lerpf(a.z, h.ground(x.p), kk) + sin(kk * PI) * 95.0, x.p.y + 2.0)
			v.add_light(q, z, 70.0, Color(0.33, 0.94, 1.0), 0.8)
		else:
			v.put_limb("vx_gb_krak_chunk", Vector3(q.x, q.y, z), Basis(Vector3(0.3, 1, 0.2).normalized(), sc.t * 5.0) * Basis(Vector3(0, 0, 1), float(x.r)), Vector3(0, 0, 11), 1.15, 0.0, x.p.y + 2.0)
	if shown and not o.is_empty():
		o.ground = h.ground
		Body.draw(v, o)

## An arm that has been cut off: it falls, winds about, and slips under.
func _draw_stub(v, x: Dictionary):
	var u: float = x.t
	var fall := smoothstep(0.0, 0.35, u)
	var live := 1.0 - smoothstep(2.0, 7.0, u)
	var out_: Array = []
	var l: Array = x.list
	for i in range(l.size()):
		var q: Array = l[i]
		var k := float(i) / l.size()
		var at: Vector3 = q[0]
		var d2 := Vector2(q[1].x, q[1].y)
		if d2.length() < 0.2:
			d2 = Vector2.from_angle(float(x.ph))
		var w := sin(u * 7.0 - k * 6.0 + float(x.ph)) * live
		var s := d2.normalized().orthogonal() * w * 16.0 * (0.3 + k)
		var root := Vector2(l[0][0].x, l[0][0].y)
		var along: Vector2 = root.lerp(Vector2(at.x, at.y), 1.0)
		if Vector2(l[-1][0].x, l[-1][0].y).distance_to(root) < 90.0:         # it stood on end: it falls over
			along = root + Vector2.from_angle(float(x.ph)) * i * 17.0 * fall + (Vector2(at.x, at.y) - root) * (1.0 - fall)
			d2 = Vector2.from_angle(float(x.ph)) * fall + d2 * (1.0 - fall)
		along += s
		var low: float = h.ground(along) + 19.0 * float(q[3])
		var z := lerpf(at.z, low, fall) + absf(w) * 7.0 * k + float(x.z)
		var dir := Vector3(d2.x, d2.y, lerpf(q[1].z, 0.0, fall)).normalized()
		out_.append([Vector3(along.x, along.y, z), dir, Vector3(0, 0, 1), q[3], q[4]])
	Body.draw_arm(v, out_, {"ground": h.ground, "root_cut": true, "flash": 0.0})

func shade():
	for a in arms:
		if a.line.is_empty():
			continue
		sc._shadow(a.p, 44.0, 0.7)
		if a.st in ["flat", "stuck", "sweep", "hand", "hslam", "wind"]:
			for i in range(3, a.line.size(), 3):
				var q: Vector3 = a.line[i][0]
				sc._shadow(Vector2(q.x, q.y), 34.0 * float(a.line[i][3]) + 8.0, 0.75)
		elif a.st == "rear":
			sc._shadow((a.p as Vector2).lerp(_slam_end(a), 0.45), 60.0, 0.4)
	for x in fly:
		sc._shadow(x.p, 22.0 + 26.0 * clampf(float(x.t) / FLY, 0.0, 1.0), 0.6)
	if shown and hp3 != Vector3.ZERO:
		sc._shadow(Vector2(hp3.x, hp3.y), 104.0, clampf(1.0 - (hp3.z - h.site_z(p)) / 260.0, 0.2, 0.9))
		if st in ["lie", "last", "pant", "slap", "spit", "snap", "dead", "dying"]:
			for i in range(mini(4, body.size())):
				if body[i].z > h.site_z(p):
					sc._shadow(Vector2(body[i].x, body[i].y), 82.0 - 12.0 * i, 0.8)
