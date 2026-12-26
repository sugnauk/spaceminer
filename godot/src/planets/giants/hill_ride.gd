extends RefCounted
## You on the Hillback's back. While it is down (can()) you can run up a leg.
## Then it gets up with you on it, and does one thing after another to be rid of
## you, always in the same order (ORDER), and always with its own warning:
##   shake   its back goes flat and trembles for 1 s, then it shakes itself: roll
##           through it, or be near the spine. shake_two: and again
##   lean    dips to one side, then hangs over to the other: walk uphill
## Break the three scutes on its spine from there and its shell splits. From
## then on what is under it glows, and:
##   spit    hot sap out of the crack, which comes down round you and lies there
##   tip     it rears, and goes over on its back. Jump clear before it does
## hillback.gd asks here where you stand (carry(), step()) and runs act() as
## its state "ride"; what comes after a tip is its opening "over".
##
## seat is where you stand in the beast's own directions (x its front, y its
## right, world units), so you go wherever it goes.

const Body := preload("res://src/planets/giants/hill_body.gd")
const V := 1.5
const ROOM := Vector2(79.0, 47.0) * V                # the ground up there, to its edge
const CLIMB_T := 0.75
const LEAP_T := 0.7
const LEAP := 152.0                                  # how far past the edge a jump takes you
const FLAT_T := 1.0                                  # s its back trembles before it shakes
const AGAIN_T := 0.95                                # ... and from one shake to the next
const SLIP := 60.0                                   # how far a shake throws you
const DIP_T := 0.8
const LEAN_T := 1.6
const LEAN_V := 82.0
const SPIT_T := 0.9
const FALL_T := 1.0                                  # s a blob of sap is in the air
const SAP_R := 27.0
const POOL_T := 2.4
const TIP_T := 2.0
const CRACK_T := 1.5
const GAP := [1.9, 1.0]                              # s of peace between two of them, at first and later
const ORDER := [["shake", "lean", "shake_two", "lean"], ["spit", "shake", "spit", "lean", "spit", "tip"]]
const PLATE := 0.045                                 # of its health, each scute
const SPLIT := 0.5
const GOLD := Color("#ffd27a")

var w                                                # hillback.gd
var h
var sc
var rng: RandomNumberGenerator
var mode := ""                                       # "" | climb | on | off
var t := 0.0
var seat := Vector2.ZERO
var glue := Vector2.INF                              # where you were put a step ago
var way := 0.0                                       # ... and which way it faced
var z := 0.0                                         # how high you are over the plain
var from := Vector3.ZERO
var to := Vector2.ZERO
var sting := 0.0                                     # what the landing costs you
var slip := Vector2.ZERO                             # what is moving you, units a second
var slip_t := 0.0
var plate: Array = []                                # health left
var lit: Array = [-9.0, -9.0, -9.0]
var act_ := ""                                       # what it is doing to you
var at := 0.0                                        # ... for how long
var next_i := 0
var acts_done := 0
var side := 1.0
var struck := 0
var blobs: Array = []                                # sap in the air: {q, a, t, id}
var pools: Array = []                                # ... and on its back: {q, t, id}
var toss: Array = []                                 # trees it has lost: {a, p, t, r, k}

func _init(beast):
	w = beast
	h = w.h
	sc = w.sc
	rng = w.rng
	for i in range(Body.PLATES.size()):
		plate.append(w.top * PLATE)

func on() -> bool:
	return mode == "on"

func going() -> bool:
	return mode != ""

func whole() -> int:
	return plate.filter(func(x): return float(x) > 0.0).size()

# ------------------------------------------------------------------ up and off

## Down low enough, and for long enough yet.
func can() -> bool:
	return mode == "" and h.phase == "fight" and h.down <= 0.0 and not sc.dead and float(w.lift) < 26.0 and (w.st == "stun" and w.t < -1.0 or w.st in ["wind", "kneel"] and w.t > 0.3 and w.wane > 0.4)

## The foot of each of its legs, where you start to climb.
func legs() -> Array:
	return Body.LEGS.map(func(l): return w.p + Vector2(l.x * V, l.y * (Body.WY * V + 14.0)).rotated(w.yaw))

func leg_near(q: Vector2) -> Vector2:
	var all := legs()
	all.sort_custom(func(a, b): return q.distance_to(a) < q.distance_to(b))
	return all[0]

func climb():
	if not can():
		return
	if sc.spare_mags() <= 0 and int(sc.player.ammo) < int(sc.stats().mag) / 2:
		w.brain.mags()
	var q: Vector2 = (sc.player.p - w.p).rotated(-w.yaw)
	mode = "climb"
	t = 0.0
	from = Vector3(sc.player.p.x, sc.player.p.y, 0.0)
	seat = _inside(Vector2(q.x, signf(q.y) * ROOM.y), 0.72)
	slip = Vector2.ZERO
	slip_t = 0.0
	sc.player.roll = 0.0
	w.brain.stop()
	w.move = ""
	w._to("ride")
	do("up")
	h.sound("hill_groan", 0.0)
	if not w.told.has("ride"):
		w.told["ride"] = true
		sc.g.notify("You're on its back. Break the shell along its spine" if not w.changed else "You're on its back. Shoot into the crack", GOLD)

## Off it, `dir` in its own directions. hurt: of your health, when you land.
func leap(dir: Vector2, hurt := 0.0):
	if mode != "on":
		return
	mode = "off"
	t = 0.0
	sting = hurt
	from = Vector3(sc.player.p.x, sc.player.p.y, z)
	dir = dir.normalized() if dir.length() > 0.1 else Vector2(0, side)
	var q: Vector2 = dir * (1.0 / maxf((dir / ROOM).length(), 0.001) + LEAP)
	to = sc.clear_spot(h.inside(w.p + q.rotated(w.yaw), 40.0))
	sc.player.roll = 0.0
	blobs = []
	pools = []

## The shortest way to the edge.
func out() -> Vector2:
	return Vector2(0, signf(seat.y) if absf(seat.y) > 1.0 else -side)

func drop():
	mode = ""
	glue = Vector2.INF
	z = 0.0
	blobs = []
	pools = []

func _inside(q: Vector2, k := 1.0) -> Vector2:
	var e := (q / ROOM).length() / k
	return q / e if e > 1.0 else q

## How near the edge you are: 1 there.
func edge() -> float:
	return (seat / ROOM).length()

func spot(q: Vector2) -> Vector3:
	return Body.stand_at(w.o, q.x / V, q.y / V)

## How high you, or anything else on its back, is over the plain.
func carry(x: Vector2) -> float:
	if mode == "":
		return 0.0
	if x.distance_to(sc.player.p) < 2.0:
		return z
	if mode != "on":
		return 0.0
	var q: Vector2 = seat + (x - sc.player.p).rotated(-w.yaw)
	return spot(_inside(q)).z - h.ground(x) if (q / ROOM).length() < 1.2 else 0.0

## After the beast has its pose.
func step(dt: float):
	for x in toss:
		x.t = float(x.t) + dt
		if float(x.t) >= 1.0:
			h.burst_turf(x.p, 6, 0.8)
			h.sound("hill_tree", -6.0)
	toss = toss.filter(func(x): return float(x.t) < 1.0)
	if mode == "":
		return
	t += dt
	var pl: Dictionary = sc.player
	match mode:
		"climb":
			var u := clampf(t / CLIMB_T, 0.0, 1.0)
			var a := spot(seat)
			pl.p = Vector2(from.x, from.y).lerp(Vector2(a.x, a.y), smoothstep(0.0, 1.0, u))
			z = lerpf(0.0, a.z - h.ground(pl.p), smoothstep(0.05, 0.9, u))
			pl.face = (Vector2(a.x, a.y) - Vector2(from.x, from.y)).angle()
			if u >= 1.0:
				mode = "on"
				t = 0.0
				glue = pl.p
				way = w.yaw
				w._kick({"z": -14.0})
		"off":
			var u := clampf(t / LEAP_T, 0.0, 1.0)
			pl.p = Vector2(from.x, from.y).lerp(to, u)
			z = lerpf(from.z, 0.0, u * u) + sin(u * PI) * 34.0
			if u >= 1.0:
				drop()
				h.dust(pl.p, 2.0, 0.9, 16.0)
				h.quake(0.35, pl.p, 300.0)
				h.sound("hill_step", -5.0)
				if sting > 0.0:
					sc.hurt_player(sting, w.p, true)
		"on":
			_on(dt, pl)

func _on(dt: float, pl: Dictionary):
	seat += (pl.p - glue).rotated(-way)
	if slip_t > 0.0:
		slip_t -= dt
		seat += slip * dt
	for i in range(Body.STONES.size()):                  # the stones it still carries hold you, too
		if w.stones[i]:
			var s: Array = Body.STONES[i]
			var c := Vector2(s[0], Body.shell_at(s[0], s[2]).x * s[1]) * V
			var d := seat - c
			var r: float = 19.0 * float(s[3])
			if d.length() < r:
				seat = c + (d.normalized() if d.length() > 0.5 else Vector2(1, 0)) * r
	if edge() > 1.0:
		if act_ == "tip":
			leap(seat)
			return
		if slip_t > 0.0:                                 # over the side with you
			sc.g.notify("It has thrown you off", Color("#ff8a4a"))
			leap(seat, w.bite() * 0.2)
			w._rest(1.0)
			return
		seat = _inside(seat)
	var a := spot(seat)
	pl.p = Vector2(a.x, a.y)
	z = a.z - h.ground(pl.p)
	glue = pl.p
	way = w.yaw
	for x in blobs:
		x.t = float(x.t) + dt / FALL_T
		if float(x.t) >= 1.0:
			_lands(x)
	blobs = blobs.filter(func(x): return float(x.t) < 1.0)
	for x in pools:
		x.t = float(x.t) + dt
		if float(x.t) < POOL_T - 0.4 and seat.distance_to(x.q) < SAP_R - 4.0 and float(pl.roll) <= 0.0 and sc.t - float(w.told.get("burn", -9.0)) > 0.45:
			w.told["burn"] = sc.t
			sc.hurt_player(w.bite() * 0.08, pl.p, true)
	pools = pools.filter(func(x): return float(x.t) < POOL_T)
	for b in sc.bullets:                                 # what flies on past its edge is gone
		if bool(b.player) and ((seat + (b.p - pl.p).rotated(-w.yaw)) / ROOM).length() > 1.15:
			b.life = -1.0

# --------------------------------------------------------- what it does to you

func do(x: String):
	act_ = x
	at = 0.0
	struck = 0
	w.brain.fresh()
	match x:
		"up":
			next_i = 0
			acts_done = 0
		"lean", "tip":
			side = 1.0 if rng.randf() < 0.5 else -1.0
			h.sound("hill_groan" if x == "lean" else "hill_call", 1.0)
		"shake", "shake_two":
			h.sound("hill_snort", 0.0)
		"spit":
			h.sound("hill_groan", 0.0)

func gap() -> float:
	return lerpf(GAP[0], GAP[1], clampf(acts_done / 8.0, 0.0, 1.0))

func _then():
	acts_done += 1
	do("calm")

func _pick():
	if w.changed and w.brain.gone("spine"):
		do("tip")
		return
	var list: Array = ORDER[1 if w.changed else 0]
	do(list[next_i % list.size()])
	next_i += 1

## Its state while you are up there.
func act(dt: float):
	at += dt
	w._ease_off(dt)
	w.want_split = SPLIT if w.changed else 0.0
	if mode == "on":
		keep_clear(dt)
	var stroll := 0.0
	var high := 1.5 * sin(sc.t * 5.0)
	match act_:
		"up":
			w._stance(dt, Body.STAND, 0.0, 60.0, -0.3, 3.2)
			w.roll = 0.05 * sin(at * 11.0) * (1.0 - smoothstep(0.6, 1.5, at))
			w.sway = sin(at * 13.0) * (1.0 - smoothstep(0.6, 1.4, at))
			if at > 0.55 and struck == 0:
				struck = 1
				lose_trees()
			if at > 1.7:
				do("calm")
			return
		"calm":
			stroll = 74.0
			if at > gap() and mode == "on":
				_pick()
		"shake", "shake_two":
			_shake(dt)
			return
		"lean":
			_lean(dt)
			return
		"spit":
			_spit(dt)
			return
		"crack":
			var k := smoothstep(0.0, 0.3, at) * (1.0 - smoothstep(1.0, CRACK_T, at))
			w._stance(dt, Body.STAND + 4.0, 0.09 * k, 76.0, 0.15 * k, 5.0)
			w.want_gape = k
			h.quake(0.5 * k, w.p, 900.0)
			w._walk(dt, 0.0)
			if at > CRACK_T:
				next_i = 0
				_then()
			return
		"tip":
			_tip(dt)
			return
	w._stance(dt, Body.STAND + high, 0.0, 56.0, -0.35)
	var c: Vector2 = h.field.get_center() + Vector2.from_angle(sc.t * 0.22) * h.field.size * 0.16
	var off: float = w._face(dt, c, 0.5)
	w._eye(dt, sc.player.p, 0.6)
	w._walk(dt, stroll * clampf(1.4 - off, 0.3, 1.0))
	if mode == "":                                       # you got off
		w._rest(1.0)

## Nothing it walks over may stand up through it.
func keep_clear(dt: float):
	h.fell(w.p, 150.0, w.fwd())
	for s in h.slabs:                                    # nor stand in front of it
		var d: Vector2 = w.p - s.p
		if int(s.state) < 2 and d.length() < 225.0:
			w.p += d.normalized() * minf(170.0 * dt, 225.0 - d.length())
	for x in w.drops.filter(func(q): return (q.p as Vector2).distance_to(w.p) < 130.0):
		w._smash(x)
	var r: Rect2 = h.field.grow(-240.0)
	w.p = Vector2(clampf(w.p.x, r.position.x, r.end.x), clampf(w.p.y, r.position.y, r.end.y))

func lose_trees():
	for i in range(w.trees.size()):
		if w.trees[i]:
			w.trees[i] = false
			var q: Array = Body.TREES[i]
			var a := Body.on_shell(w.o, q[0], q[1], q[2])
			var d := Vector2(rng.randf_range(-0.5, 0.5), q[1]).rotated(w.yaw)
			toss.append({"a": a, "p": h.inside(w.p + d * rng.randf_range(190.0, 260.0), 30.0), "t": -0.12 * i, "r": float(q[4]), "k": float(q[3])})
	h.sound("hill_tree", 0.0)
	w._shed(12)

func _shake(dt: float):
	var n := 2 if act_ == "shake_two" else 1
	w._walk(dt, 0.0)
	var last := FLAT_T + AGAIN_T * (n - 1)
	var to_blow := FLAT_T + AGAIN_T * struck - at
	var k := smoothstep(0.0, 0.5, at) if struck == 0 else 1.0
	var wild := 0.0
	for i in range(struck):
		wild = maxf(wild, 1.0 - smoothstep(0.1, 0.55, at - FLAT_T - AGAIN_T * i))
	w._stance(dt, Body.STAND - 11.0 * k * (1.0 - wild), 0.0, 42.0, -0.55, 8.0)
	w.sway = 0.35 * k * sin(at * 34.0) + wild * sin(at * 21.0)
	w.roll = 0.014 * k * sin(at * 38.0) + 0.20 * wild * sin(at * 21.0)
	w.nod = -0.3 * wild * sin(at * 21.0)
	if to_blow < w.TELL and struck < n and w.brain.once("tell%d" % struck):
		w._told()
	if struck < n and to_blow <= 0.0:
		struck += 1
		h.sound("hill_roar", -4.0)
		h.quake(0.8, w.p, 700.0)
		w._kick({"z": 60.0, "sway": 9.0})
		w._shed(8)
		if mode == "on":
			if float(sc.player.roll) > 0.0:
				w.brain.dodged()
			else:
				slip = Vector2(0, signf(seat.y) if absf(seat.y) > 2.0 else side) * SLIP / 0.34
				slip_t = 0.34
				sc.hurt_player(w.bite() * 0.10, sc.player.p, true)
	if at > last + 0.7:
		_then()

func _lean(dt: float):
	w._walk(dt, 0.0)
	var dip := smoothstep(0.0, 0.4, at) * (1.0 - smoothstep(DIP_T - 0.2, DIP_T, at))
	var over := smoothstep(DIP_T, DIP_T + 0.35, at) * (1.0 - smoothstep(DIP_T + LEAN_T, DIP_T + LEAN_T + 0.4, at))
	w._stance(dt, Body.STAND - 6.0 * over, 0.0, 50.0, -0.4, 6.0)
	w.roll = side * (0.30 * over - 0.09 * dip) + 0.01 * over * sin(at * 23.0)
	w.nod = -0.2 * side * over
	if at > DIP_T - w.TELL and w.brain.once("tell"):
		w._told()
	if over > 0.05 and mode == "on" and float(sc.player.roll) <= 0.0:
		slip = Vector2(0, side) * LEAN_V * over
		slip_t = 0.05
		if rng.randf() < 0.4:
			w._shed(1)
	if at > DIP_T + LEAN_T + 0.4:
		_then()

func _spit(dt: float):
	w._walk(dt, 0.0)
	w.want_split = 0.75
	var k := smoothstep(0.0, SPIT_T, at)
	w._stance(dt, Body.STAND - 10.0 * k * (1.0 - smoothstep(SPIT_T, SPIT_T + 0.2, at)), 0.0, 40.0, -0.5, 6.0)
	w.sway = 0.25 * k * sin(at * 23.0)
	var n: int = 5 if h.tier() < 5 else 7
	if struck < n and at > SPIT_T + 0.24 * struck and mode == "on":
		var q := seat if struck % 2 == 0 else seat + Vector2.from_angle(struck * 2.4 + acts_done) * rng.randf_range(48.0, 80.0)
		var x := clampf(seat.x + rng.randf_range(-60.0, 60.0), -80.0, 80.0)
		blobs.append({"q": _inside(q, 0.95), "a": Vector2(x, 0), "t": 0.0, "id": struck + acts_done, "r": rng.randf() * TAU})
		struck += 1
		w._kick({"z": -30.0, "sway": 3.0})
		h.sound("giant_spit", -3.0)
	if at > SPIT_T + 0.24 * n + FALL_T + 0.3:
		_then()

func _lands(x: Dictionary):
	pools.append({"q": x.q, "t": 0.0, "id": x.id, "r": x.r})
	h.sound("giant_gulp", -7.0)
	h.quake(0.2, sc.player.p, 260.0)
	var a := spot(x.q)
	for i in range(6):
		sc.acts.bit("", Vector2(a.x, a.y), a.z + 4.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 110.0), rng.randf_range(60.0, 150.0), 0.6, rng.randf_range(0.5, 1.0), "vx_gb_hill_sap")
	if seat.distance_to(x.q) < SAP_R:
		if float(sc.player.roll) > 0.0:
			w.brain.dodged()
		else:
			sc.hurt_player(w.bite() * 0.3, sc.player.p, true)

## Up on its hind legs, and over.
func _tip(dt: float):
	w._walk(dt, 0.0)
	var u := clampf(at / TIP_T, 0.0, 1.0)
	w._stance(dt, Body.STAND + 12.0 * u, 0.26 * smoothstep(0.0, 0.6, u), 78.0, 0.3, 5.0)
	w.roll = side * 0.34 * smoothstep(0.35, 1.0, u) + 0.03 * sin(at * 17.0)
	w.want_gape = 1.0
	h.quake(0.4 * u, w.p, 700.0)
	for i in range(2):
		w.feet[i].t = 1.0
		w.feet[i].p = w._home(i, w.p + w.fwd() * 16.0 * u, w.yaw)
		w.feet[i].up = 70.0 * smoothstep(0.0, 0.5, u) + 10.0 * sin(at * 12.0 + i * 2.0)
	if struck == 0:
		struck = 1
		h.sound("hill_roar", 3.0)
		if mode == "on":
			sc.g.notify("It's going over. Jump clear!", Color("#ff8a4a"))
	if at >= TIP_T:
		if mode == "on":                                 # under it, very nearly
			leap(Vector2(0, -side), w.bite() * 0.7)
		w.go_over(side)

# ------------------------------------------------------------ what you shoot at

func spots() -> Array:
	var all: Array = []
	if mode != "on":
		return all
	for i in range(plate.size()):
		if float(plate[i]) > 0.0:
			var a := Body.plate_at(w.o, i)
			all.append([Vector2(a.x, a.y), "plate%d" % i, a, 25.0])
	if w.changed:
		for x in [-52.0, -26.0, 0.0, 26.0, 52.0]:
			var a: Vector3 = Body.point(w.o, Vector3(x, 0, 78))
			all.append([Vector2(a.x, a.y), "spine", a, 19.0])
	return all

func hurt(i: int, dmg: float):
	if float(plate[i]) <= 0.0:
		return
	plate[i] = float(plate[i]) - dmg
	lit[i] = sc.t
	if float(plate[i]) > 0.0:
		return
	plate[i] = 0.0
	var a := Body.plate_at(w.o, i)
	h.sound("giant_crack", 2.0)
	h.sound("hill_hurt", 0.0)
	h.quake(0.8, sc.player.p)
	sc.feel.hold = maxf(float(sc.feel.hold), 0.12)
	w.flash = 1.0
	w._kick({"z": -60.0, "sway": 9.0, "pitch": 0.4})
	for k in range(9):
		sc.acts.bit("", Vector2(a.x, a.y), a.z + 6.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(50.0, 190.0), rng.randf_range(80.0, 230.0), 1.4, rng.randf_range(0.8, 1.7), "vx_gb_hill_chip_%d" % (rng.randi() % 3))
	if whole() > 0:
		sc.g.notify("%d more to break" % whole(), GOLD)
	else:
		w.split_open()
		do("crack")

## How strongly a scute glows: only once you are up there with it.
func glow(i: int) -> float:
	if not on() or float(plate[i]) <= 0.0:
		return 0.0
	return maxf(0.55 + 0.14 * sin(float(sc.t) * 6.0), 1.0 - (float(sc.t) - float(lit[i])) / 0.12)

# --------------------------------------------------------------------- drawing

func draw(v):
	for x in toss:
		var u := clampf(float(x.t), 0.0, 1.0)
		var q := Vector2(x.a.x, x.a.y).lerp(x.p, u)
		v.put_limb("vx_gb_hill_tree", Vector3(q.x, q.y, lerpf(x.a.z, h.ground(x.p), u) + sin(u * PI) * 60.0), Basis(Vector3(0.5, 0.86, 0).normalized(), u * 3.4) * Basis(Vector3(0, 0, 1), float(x.r)), Vector3(0, 0, 14), float(x.k), 0.0, q.y + 120.0)
	if mode != "on":
		return
	var under: float = w._order() + 2.0
	for x in pools:
		var a := spot(x.q)
		var k := smoothstep(0.0, 0.2, float(x.t)) * (1.0 - smoothstep(POOL_T - 0.6, POOL_T, float(x.t)))
		v.put("vx_gb_hill_pool_%d" % (int(x.id) % 2), Vector2(a.x, a.y), float(x.r), (0.45 + 0.4 * k) * smoothstep(0.0, 0.1, k), Color(0, 0, 0.12, 1), a.z - 1.0, under)
		v.add_light(Vector2(a.x, a.y), a.z + 10.0, 80.0, Color(0.85, 1.0, 0.3), 0.8 * k)
	for x in blobs:
		var u: float = x.t
		var a := spot(x.a)
		var b := spot(x.q)
		var c := a.lerp(b, u) + Vector3(0, 0, sin(u * PI) * 135.0)
		var go := (b - a) + Vector3(0, 0, cos(u * PI) * PI * 135.0)
		v.put_limb("vx_gb_hill_blob", c, Body.Limbs.aim(go.normalized()), Vector3(8, 0, 12.5), 0.85, 0.12, maxf(c.y, sc.player.p.y) + 30.0)
		v.add_light(Vector2(b.x, b.y), b.z + 6.0, 30.0 + 40.0 * u, Color(0.85, 1.0, 0.3), 0.8 * u)      # the light of it, where it is coming down
