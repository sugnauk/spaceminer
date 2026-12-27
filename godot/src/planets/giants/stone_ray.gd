extends "res://src/planets/giants/storm_ray.gd"
## The Stone stingray, the Storm ray of the iron scrub: the same fight, by
## something too heavy to stay up. What it does of its own:
##
##   sting   turns its back on you, arches its long tail over and stabs down
##           where you are, two to four times to a beat you can learn. The last
##           one goes in so deep that it sticks: its barb is right beside you
##   drop    climbs until its shadow is on you, and falls flat. All of it hurts,
##           so get out past its nose or its tail, not along a wing. Once it is
##           hurt, plates of its crust come down round it
##
## What to break: the barb, then the crust on its back, then the cracks along
## both wings. A stump of a tail still stabs, but it goes in no deeper than it
## can pull out.

const STONE_PARTS := [["left", "Left wing"], ["right", "Right wing"], ["back", "Crust"], ["tail", "Barb"]]
const STONE_AIMS := [["tail"], ["back"], ["left", "right"]]
const STONE_ORDERS := [
	[
		{"k": "nail", "moves": ["clap", "sting"], "end": "stuck"},
		{"k": "slab", "moves": ["lash", "drop"], "end": "spent"},
		{"k": "stitch", "moves": ["pass", "sting"], "end": "stuck"},
		{"k": "stoop", "moves": ["skim", "drop"], "end": "feed"},
		{"k": "feint", "moves": ["clap_late", "sting"], "end": "stuck"},
	],
	[
		{"k": "twice", "moves": ["drop", "drop", "clap"], "end": "feed"},
		{"k": "pin", "moves": ["cage", "sting"], "end": "stuck"},
		{"k": "hail", "moves": ["skim", "clap_late", "drop"], "end": "spent"},
		{"k": "both", "moves": ["drop", "lash", "sting"], "end": "stuck"},
		{"k": "cross", "moves": ["cross", "drop"], "end": "feed"},
	],
	[
		{"k": "star", "moves": ["spin", "nova"], "end": "drained"},
		{"k": "nails", "moves": ["drop", "sting"], "end": "stuck"},
		{"k": "thunder", "moves": ["clap", "clap_late", "drop"], "end": "spent"},
		{"k": "pen", "moves": ["cage", "sting"], "end": "stuck"},
	]]
const STAB := [[0.0, 0.80], [0.0, 0.62, 1.55], [0.0, 0.55, 1.10, 2.15]]      # when each comes, after the first
const STAB_R := 40.0
const STAB_T := 0.13                                 # s it takes to come down
const HELD := 0.26                                   # s it hangs still before that: it has chosen its place
const OFF := 300.0                                   # how far from you it hangs to sting
const TOP := 440.0                                   # how high it climbs before it drops
const FLAT := Vector2(132.0, 92.0)                   # what it falls on: half its wings and half its length
const PLATE_R := 30.0
const PLATE_FALL := 1.15                             # s a plate is in the air
const BARB := 80.0                                   # how far the barb reaches past the last length of its tail
const STUMP := 0.86                                  # how much of its tail is left without it

var aim3 := Vector3.ZERO                             # where the end of its tail is held
var aimed := 0.0
var struck := Vector2.ZERO                           # where it goes in
var plates: Array = []                               # {a, b, t, id, v, s}

func _init(hunt):
	form = "stone"
	orders = STONE_ORDERS
	parts = STONE_PARTS
	bits = "vx_gb_ray_st_plate_%d"
	super(hunt)
	brain.aims = STONE_AIMS
	part = {"tail": part.tail}
	if (h.terms.get("broken", []) as Array).has("back"):
		brain.own.back = 0.0

func text() -> String:
	match st:
		"sting":
			return "Its tail is over you: keep moving, and slide as it comes down"
		"drop":
			return "It's above you. Get out from under it" if mt < 0.2 or not brain.told.has("down") else "It's flat on the ground"
		"stuck":
			return "Its barb is stuck: break it now!" if not broken("tail") else "Its tail is stuck: shoot!"
		"pass", "cross", "clap", "clap_late", "lash", "skim", "cage", "spin", "nova", "feed", "crash", "dying":
			return super()
	if h.phase in ["fight", "last"] and not st in OPENS:
		return ["Break the barb on its tail", "Break the crust off its back", "Shoot the cracks along its wings"][phase_n()] if not brain.left().is_empty() else super()
	return super()

func _broke(key: String) -> String:
	return {"tail": "Its barb is off: its tail can't stick in the ground now", "back": "The crust is off its back, and it's soft under there"}[key]

func soft(key: String) -> float:
	if key == "back" and broken("back") and not h.phase == "wake" and not st in ["break", "run", "bay", "dying"]:
		return 1.2 if st in OPENS else 0.5
	return super(key)

func step(dt: float, off: bool):
	if not st in ["sting", "stuck"]:
		aimed = move_toward(aimed, 0.0, dt * 2.6)
	super(dt, off)

func _dress():
	o.tail.to = STUMP if broken("tail") else 1.0
	o.tail.aim = aim3
	o.tail.aimed = smoothstep(0.0, 1.0, aimed)
	if broken("back"):
		o.lost.back = true

func again():
	plates = []
	super()

func _die():
	plates = []
	super()

func _open_up(k: String):
	if k != "stuck":
		super(k)
	elif broken("tail") or struck == Vector2.ZERO:
		super("spent")
	else:
		if sc.spare_mags() <= 0 and int(sc.player.ammo) < int(sc.stats().mag) / 2:
			brain.mags()
		brain.fresh()
		wane = _long(k)
		h.sound("ray_hurt", -2.0)
		_to(k)

# ------------------------------------------------------------------ its tail

## Where the point of its tail is now.
func tip() -> Vector3:
	var l: Array = _tail()
	if l.is_empty():
		return Vector3(p.x, p.y, h.ground(p) + alt())
	return (l[-1][0] as Vector3) + (l[-1][1] as Vector3) * (BARB if not broken("tail") else 6.0)

## Holds the end of its tail so that its point is over x, up from the ground.
func _hold(x: Vector2, up: float, dt: float, rate: float):
	var root := Body.at(o, Body.form(o).tail_at)
	var out := (x - Vector2(root.x, root.y)).normalized()
	var past := BARB if not broken("tail") else 6.0
	var to := Vector3(x.x - out.x * past * 0.16, x.y - out.y * past * 0.16, h.ground(x) + up + past * 0.96)
	aim3 = to if aimed <= 0.01 else aim3.lerp(to, 1.0 - exp(-rate * dt))

func _st_sting(dt: float):
	var w := warn() * 1.05
	if not brain.told.has("near"):
		pose("hover", {"alt": 170.0})
		if _reach(dt, _perch(OFF), 60.0, 520.0) or mt > 2.0:
			brain.once("near")
			mt = 0.0
			struck = Vector2.ZERO
			away_a = _face()
			h.sound("ray_breath", 0.0)
		return
	var beats: Array = STAB[phase_n()]
	pose("hover", {"alt": 118.0, "lift": 0.16, "curl": 0.24, "amp": 0.24, "pitch": -0.26, "twave": 0.08, "tlift": 0.4, "charge": 0.3})
	tight = 0.35
	aimed = move_toward(aimed, 1.0, dt / (w * 0.55))
	# its back to you, and never nearer than its tail is long
	_hang(dt, _perch(OFF) if mt < w else p, _face() + PI, 200.0 if mt < w * 0.7 else 0.0, 4.6)
	var i := 0
	while i < beats.size() - 1 and mt - w >= float(beats[i]) + STAB_T + 0.20:
		i += 1
	var u: float = mt - w - float(beats[i])              # 0: it starts down
	if u < -HELD:                                        # over you, swaying, going where you go
		var sway := Vector2.from_angle(mt * 5.0) * Vector2(20.0, 12.0)
		_hold(sc.player.p + sway, 150.0, dt, 9.0)
		return
	if brain.once("lock%d" % i):
		struck = _within(_lead(0.22))
		h.sound("ray_tell", 0.0)
	if u < 0.0:                                          # drawn up, dead still
		_hold(struck, 205.0, dt, 16.0)
		tight = 1.0
		return
	if u < STAB_T:
		_hold(struck, lerpf(190.0, -26.0, pow(u / STAB_T, 1.6)), dt, 60.0)
		return
	if brain.once("hit%d" % i):
		_stabbed(i)
	var last := i == beats.size() - 1
	if last and not broken("tail") and brain.si >= brain.seq.size() and brain.ending == "stuck":
		_hold(struck, -26.0, dt, 60.0)
		if u > STAB_T + 0.30:
			_then()
		return
	_hold(struck, -26.0 if u < STAB_T + 0.10 else 150.0, dt, 14.0)
	if last and u > STAB_T + 0.7:
		_then()

## As near to x as its tail can come.
func _within(x: Vector2) -> Vector2:
	var g: float = h.ground(x)
	var at := Body.reach(o, Vector3(x.x, x.y, g + BARB))
	return Vector2(at.x, at.y)

func _stabbed(i: int):
	var c: Vector2 = struck
	brain.land("stab%d" % i, func(x): return x.distance_to(c) < STAB_R, bite() * (0.62 if not broken("tail") else 0.4), c, 34.0)
	h.sound("ray_lash", 2.0)
	h.sound("giant_crack", -3.0)
	h.quake(0.8, c, 700.0)
	_thrown(c, 6, 0.8)
	if h.bed != null:
		h.bed.leave(h.SandBed.HOLE, c, Vector2(30, 24), 9.0, 7.0, 9.0)
		h.bed.crown(c, 26.0, 1.0)

func _thrown(c: Vector2, n: int, k: float):
	for i in range(n):
		sc.acts.bit("", c, h.ground(c) + 4.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 170.0) * k, rng.randf_range(90.0, 250.0) * k, 1.3, rng.randf_range(0.25, 0.6), bits % (i % 4))

## It pulls and pulls: what holds it is a hand's breadth of rock.
func _op_stuck(dt: float):
	aimed = 1.0
	var tug := maxf(0.0, sin(mt * 5.2))
	pose("hover", {"alt": 112.0 + 26.0 * tug, "lift": 0.16 + 0.3 * tug, "amp": 0.42, "pitch": -0.2 - 0.12 * tug, "twave": 0.0, "lean": 0.14 * sin(mt * 2.6)})
	brisk = 1.3
	tight = 0.6 * tug
	var root := struck + (p - struck).limit_length(OFF)
	_hang(dt, root + fwd() * 16.0 * tug, (p - struck).angle(), 60.0, 2.0)
	_hold(struck, -26.0 + 5.0 * tug, dt, 40.0)
	if _tick(dt, 0.5):
		h.dust(struck, 4.0, 0.7, 12.0)
	if wane <= 0.0 or broken("tail"):
		h.sound("ray_tell", -2.0)
		_thrown(struck, 8, 1.0)
		h.quake(0.5, struck, 500.0)
		struck = Vector2.ZERO
		if broken("tail"):
			brain.stop()
			_crash("Its barb has snapped off in the ground, and it's falling!")
		else:
			_then()

# ---------------------------------------------------------------- its weight

func _st_drop(dt: float):
	var w := warn() * 0.95
	if not brain.told.has("up"):                         # up, and over you
		pose("up", {"alt": TOP, "lift": 0.35 + 0.35 * sin(mt * 9.0), "tlift": -0.3, "amp": 0.4})
		brisk = 1.5
		_hang(dt, _lead(0.25), yaw, 460.0, 0.6)
		if brain.once("go"):
			h.sound("ray_wing", 2.0)
		if alt() > TOP - 60.0 and p.distance_to(sc.player.p) < 80.0 and mt > 0.5 or mt > 1.9:
			brain.once("up")
			mt = 0.0
		return
	if not brain.told.has("down"):
		if mt < w:
			pose("up", {"alt": TOP, "lift": 0.1 - 0.5 * mt / w, "curl": -0.2, "amp": 0.0, "pitch": 0.0, "tlift": -0.4, "tturn": 0.0})
			tight = mt / w
			_hang(dt, _lead(0.12), yaw, 210.0 if mt < w * 0.62 else 0.0, 0.3)
			if mt > w - 0.25 and brain.once("tell"):
				h.sound("ray_tell", 2.0)
				vel = Vector2.ZERO
			return
		pose("crash", {"alt": 20.0, "lift": 0.35, "curl": 0.3, "tlift": 0.5, "roll": 0.0, "pitch": 0.0})      # its wings bend up as it comes
		vel = Vector2.ZERO
		if brain.once("fall"):
			h.sound("ray_pass", 3.0)
		q.alt[0] = maxf(20.0, TOP - 2600.0 * (mt - w) * (mt - w) - 260.0 * (mt - w))
		q.alt[1] = 0.0
		if alt() < 30.0:
			brain.once("down")
			mt = 0.0
			_landed()
		return
	pose("crash", {"alt": 22.0, "lift": -0.18, "curl": -0.1, "roll": 0.0, "pitch": 0.0, "tlift": -0.3})
	brisk = 1.7
	vel = Vector2.ZERO
	if mt > (1.0 if brain.si < brain.seq.size() else 0.8):
		_kick("lift", -7.0)
		h.burst(p, 10, 1.2)
		_then()

func _landed():
	var a := p - fwd().orthogonal() * FLAT.x
	var b := p + fwd().orthogonal() * FLAT.x
	brain.land("drop", func(x): return Geometry2D.get_closest_point_to_segment(x, a, b).distance_to(x) < FLAT.y, bite(), p, 90.0)
	h.quake(1.7, sc.player.p, 1300.0)
	h.sound("ray_crash", 4.0)
	h.sound("giant_crack", 1.0)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.09)
	_kick("lift", -5.0)
	h.trample(p, 170.0)
	if h.bed != null:
		h.bed.leave(h.SandBed.HOLE, p, Vector2(170, 110), 12.0, 14.0, 12.0, fwd().orthogonal().angle())
		h.bed.crown(p, 130.0, 1.6)
	for i in range(18):
		var e := Vector2.from_angle(TAU * i / 18.0)
		var c: Vector2 = p + fwd().orthogonal() * e.x * (FLAT.x + 60.0) + fwd() * e.y * FLAT.y
		h.dust(c, 4.0, rng.randf_range(1.0, 1.8), 18.0)
	_thrown(p, 10, 1.4)
	if changed and not broken("back"):
		_shed(7 if h.phase != "last" else 9)

## The blow shakes plates off its back, and they come down round it: one of
## them where you are going.
func _shed(n: int):
	for i in range(n):
		var c: Vector2 = _lead(0.6) if i == 0 else p + Vector2.from_angle(TAU * (i + rng.randf_range(-0.3, 0.3)) / n) * rng.randf_range(190.0, 330.0)
		var from := Body.at(o, Vector3(rng.randf_range(-40, 25), rng.randf_range(-45, 45), 16))
		plates.append({"a": from, "b": h.inside(c, 10.0), "t": -0.06 * i, "id": "plate%d" % rng.randi(), "v": i % 4, "s": rng.randf_range(-7.0, 7.0)})

func _plate_at(x: Dictionary) -> Vector3:
	var u := clampf(float(x.t) / PLATE_FALL, 0.0, 1.0)
	var g: float = h.ground(x.b)
	var a: Vector3 = x.a
	return Vector3(lerpf(a.x, x.b.x, u), lerpf(a.y, x.b.y, u), lerpf(a.z, g + 5.0, u) + 330.0 * 4.0 * u * (1.0 - u))

func _effects(dt: float):
	super(dt)
	for x in plates:
		x.t = float(x.t) + dt
		if float(x.t) >= PLATE_FALL:
			var c: Vector2 = x.b
			brain.land(x.id, func(y): return y.distance_to(c) < PLATE_R, bite() * 0.34, c, 24.0)
			h.sound("giant_crack", -9.0)
			h.quake(0.35, c, 400.0)
			h.dust(c, 4.0, 1.0, 14.0)
			_thrown(c, 3, 0.7)
			x.done = true
	plates = plates.filter(func(x): return not x.has("done"))

# ----------------------------------------------------------------- the rest

func marks() -> Array:
	var out: Array = super()
	if st == "sting" and brain.told.has("near"):
		var beats: Array = STAB[phase_n()]
		for i in range(beats.size()):
			if brain.told.has("lock%d" % i) and not brain.told.has("hit%d" % i):
				out.append({"p": struck, "r": STAB_R, "k": clampf(1.0 + (mt - warn() * 1.05 - float(beats[i]) - STAB_T) / (HELD + STAB_T), 0.0, 1.0), "id": "stab%d" % i})
	if st == "drop" and brain.told.has("up") and not brain.told.has("down"):
		var d := fwd().orthogonal() * FLAT.x
		out.append({"p": p - d, "to": p + d, "r": FLAT.y, "k": clampf(mt / (warn() * 0.95 + 0.3), 0.0, 1.0)})
	for x in plates:
		if float(x.t) > 0.0:
			out.append({"p": x.b, "r": PLATE_R, "k": clampf(float(x.t) / PLATE_FALL, 0.0, 1.0), "id": x.id})
	return out

func draw(v):
	super(v)
	for x in plates:
		if float(x.t) >= 0.0:
			var at := _plate_at(x)
			var turn := Basis(Vector3(0.6, 0.2, 0.77).normalized(), float(x.t) * float(x.s))
			v.put_limb(bits % int(x.v), at, turn, Vector3(0, 0, 5), 1.0, 0.0, at.y + 40.0, h.ground(Vector2(at.x, at.y)) - 3.0)

func shade():
	super()
	for x in plates:
		if float(x.t) >= 0.0:
			var at := _plate_at(x)
			sc._shadow(Vector2(at.x, at.y), 14.0, 0.6)
	if aimed > 0.4 and shown:                            # the point of its tail, on the ground under it
		var at := tip()
		sc._shadow(Vector2(at.x, at.y), 12.0, 0.7)

func _aim_points():
	super()
	if not shown or o.is_empty() or broken("tail"):
		return
	var at := tip()
	_spot(at.lerp(_tail()[-1][0], 0.5), "tail", 26.0)
	_spot(_tail()[-1][0], "tail", 22.0)
