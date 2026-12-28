extends "res://src/galaxy/deep/broadside.gd"
## The Squatter, a hermit crab as big as a frigate that lives in a gutted warship and
## drags it wherever it goes. It needs a BIG ship, like the Old Ram (broadside.gd has
## what the two share), but where that one swims past you this one walks: on the frame
## of the breakers' yard (yard.gd), slowly, always turning its claws to you and with
## 600 units of ship behind it. You go round it.
##
## `mouth` and `way` are the end of its ship and where that opens to; `at` is the crab,
## in front of it or, pulled in (`pull`), inside. While it walks the ship trails after
## it (_walk). `pools` are its soft back: four holes burned through the ship's deck, two
## on each side, and once it has lost the ship (`husk`) two lengths of it, bare. squat_body.gd
## draws it. A claw that misses you sticks in the frame (`_m_stuck`).

const Body := preload("res://src/galaxy/deep/squat_body.gd")
const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const Limbs := preload("res://src/art/limbs.gd")

const NAME := "THE SQUATTER"
const COL := Body.RED
const DEATH := ["THE SQUATTER IS DEAD", "It got as far as its ship"]
const RISE := [[], ["THE OLD SHIP WAKES", "Its guns still turn, and something is turning them"], ["IT HAS LOST ITS SHIP", "It wants another. Yours is the right size"]]
const WAY_IN := "They cut up warships here, until one of them got up and walked"
const BLOWS := {}

const HAND := 7                   # what struck() says of its big claw; SPOTS is the rest of it
const SETS := [[0, 3], [1, 2], [4, 5]]
const REACH := 80.0
const SLIP := 165.0               # how far a planted foot can be left behind
const PHASES := [1.0, 0.667, 0.334]
const U := Body.U

const STAND := -26.0              # how high it carries itself, and its ship
const FLOOR := -150.0
const PACE := 150.0               # with the ship on its back, and without
const BARE := 430.0
const TRAIL := 380.0              # how far behind its mouth the ship drags
const TWIST := 1.15               # as far as it can look round with the ship on
const LUNGE := 300.0
const SWING := 690.0              # nothing further from it than this is hit by its ship
const ROUND := 1.12               # how many times it goes round
const BAND := 40.0                # half as wide as a live line
const GRIP := 3                   # broadsides that make it let go
const HOLD_T := 3.6
const TOUGH := 1.6
const DRAWN := 0.6                # of a shot into a hole while its back isn't swollen up in it

const SEQS := [
	[["snap", "hide"], ["swing", "snap", "hide"], ["drum", "snap", "hide"]],
	[["snap", "swing", "hide"], ["drum", "hide"], ["snap", "drum", "hide"], ["swing", "hide"]],
	[["clutch", "try"], ["snap", "snap", "try"], ["snap", "clutch", "try"], ["drum", "clutch", "try"]],
]
const HINTS := {
	"snap": "It is drawing back its big claw. It strikes in a straight line",
	"swing": "It has dug its legs in. Get out of reach of that ship",
	"drum": "It is waking the old power lines. Keep between the ones that glow",
	"hide": "It has shut its door. Its back swells up in the holes: go round and fire",
	"clutch": "It wants to wear you. Get out from under it",
	"try": "It is trying on a wreck that is too small. Now, its back",
}
const AGAIN := ["Holes on both sides: when one side is dark, go round it", "Its claw sticks in the girders when it misses you", "Hold fire and your ship turns her side to it by herself"]

var tension := 0.0
var close := 0.0                  # the way in, 0..1

var at := Vector2(0, -300)
var mouth := Vector2.ZERO
var way := 0.0                    # where the ship's mouth opens to
var yaw := 0.0                    # where the crab looks
var vel := Vector2.ZERO
var pull := 1.0                   # 0 out of its ship .. 1 in it
var pull_to := 1.0
var high := STAND
var high_to := STAND
var list := 0.0                   # how far its ship leans over
var list_to := 0.0
var swell := 0.0
var swell_to := 0.0
var feet: Array = []              # {p, from, to, u}: u under 1 while it is on its way
var spin := 0.0                   # how fast it turns, and where it looked a moment ago
var faced := 0.0
var hands: Array = []             # {p, way, open, p_to, way_to, open_to, k}: from its joint, along its own axes
var eyes := Vector2.ZERO
var shut := 1.0
var feel := 1.0                   # how far its feelers are laid back
var shiver := 0.0
var curl := 0.6
var husk := {}                    # the ship it has left: {mouth, way, z, roll, v, down}
var naked := false
var aims: Array = []              # where the ship's guns point
var shells: Array = []            # {p, v, t, id}
var arcs: Array = []              # a line that has just gone off: {a, b, t, of, seed}
var grip := 0
var gun_t := 0.0
var spawn := 3.0
var ground := 0.0                 # how brightly the frame round it is lit

func _init(deep):
	d = deep
	g = d.g
	h = d.h
	rng.seed = 50505
	own_col = COL
	h.wide_of_you = beam() + 14.0
	size_up(d.tier)
	for i in range(2):
		hands.append({"p": Vector3.ZERO, "way": Vector3.RIGHT, "open": 0.0, "p_to": Vector3.ZERO, "way_to": Vector3.RIGHT, "open_to": 0.0, "k": 6.0})
	for i in range(Body.GUNS.size()):
		aims.append(Vector3.RIGHT)
	put_down(Vector2(120, -330), 0.55, 1.0)

func size_up(tier: int):
	super(tier)
	top *= TOUGH                                     # it is slow, and always somewhere you can hit it
	hp = top
	for i in range(SPOTS):
		pools[i] = top / SPOTS

## Beside it, where its claw won't reach, it has something else for you.
func start(what: String, warn := 1.2):
	if what == "snap" and not naked and (trace.is_empty() or trace.back() != "swing") and absf(wrapf((me() - at).angle() - way, -PI, PI)) > TWIST + 0.45:
		what = "swing"
	super(what, warn)

func _orders() -> Array:
	return SEQS

func _says() -> Dictionary:
	return HINTS

func _sets() -> Array:
	return SETS

func _rest_by() -> String:
	return "hide"

func bulk() -> Vector2:
	return at if naked else mouth - ahead() * 250.0

# ----------------------------------------------- what the engine asks of it

func spot_name(i: int) -> String:
	return "SOFT BACK" if i < 4 else "BARE BACK"

func tender(k: int) -> bool:
	return k >= 0 and k < SPOTS and (goals.down or goals.now().has(k))

func back_at() -> Vector2:
	return Vector2(0, 470)

func eye() -> Vector2:
	if stage == "tunnel":
		return Vector2(0, -500)
	return (at if naked else mouth - ahead() * 170.0).clamp(Vector2(-900, -600), Vector2(900, 600))

# ---------------------------------------------------------------- how it goes

func ahead() -> Vector2:
	return Vector2.from_angle(way)

func face() -> Vector2:
	return Vector2.from_angle(yaw)

## From the ship's mouth to the crab's joint: under 0 while it is inside.
func gap() -> float:
	return lerpf(Body.NECK, Body.IN, pull) * U

func axes() -> Basis:
	return Limbs.aim(v3(face()), Vector3(0, 0, 1))

func hull() -> Array:
	var up := Vector3(0, 0, 1).rotated(v3(ahead()), list + shiver * 0.05 * sin(t * 41.0))
	return [v3(mouth, high + 6.0), Limbs.aim(v3(ahead()), up)]

func put_down(p: Vector2, a: float, in_: float):
	mouth = p
	way = a
	yaw = a
	faced = a
	spin = 0.0
	pull = in_
	pull_to = in_
	vel = Vector2.ZERO
	at = mouth + ahead() * gap()
	high = STAND
	high_to = STAND
	feet = []
	for i in range(4):
		var f := _foot(i)
		feet.append({"p": f, "from": f, "to": f, "u": 1.0})
	_pose(0)
	for q in hands:
		q.p = q.p_to
		q.way = q.way_to
		q.open = q.open_to
	for i in range(aims.size()):
		aims[i] = v3(ahead().orthogonal() * signf(float(Body.GUNS[i][1])))

## Where foot i should stand: under it, or folded round the mouth of its ship.
func _foot(i: int) -> Vector3:
	var out := v3(Body.home(at, yaw, i, 0.9 if naked else 1.0), FLOOR)
	if pull < 0.02 or naked:
		return out
	var w := axes()
	var q := Vector3(142.0 - 10.0 * (i % 2), (-22.0 if i < 2 else 22.0) * (1.0 + 0.9 * (i % 2)), -26.0 + 10.0 * (i % 2))
	return out.lerp(Body.on_crab(v3(at, high), w, q), smoothstep(0.0, 1.0, pull))

## How it holds its claws: 0 ready, 1 shut in, 2 wide open, 3 tired, 4 up on its frame.
## Out along its axes, world units: ahead, out to its big claw's side, up.
func _pose(k: int, quick := 6.0):
	var P: Array = [
		[Vector3(284, 146, -14), Vector3(1, -0.10, -0.04), 0.75, Vector3(268, -128, -26), Vector3(1, 0.14, -0.08), 0.65],
		[Vector3(236, 122, -14), Vector3(0.06, -1, 0.0), 0.0, Vector3(196, -92, -30), Vector3(0.75, 0.65, -0.1), 0.0],
		[Vector3(236, 158, 70), Vector3(1, 0.22, 0.30), 1.0, Vector3(226, -140, 50), Vector3(1, -0.20, 0.30), 1.0],
		[Vector3(274, 116, -74), Vector3(1, -0.04, -0.18), 0.35, Vector3(256, -96, -70), Vector3(1, 0.06, -0.2), 0.3],
		[Vector3(262, 122, 66), Vector3(1, -0.1, -0.5), 0.1, Vector3(244, -100, 50), Vector3(1, 0.1, -0.5), 0.1]][k]
	for i in range(2):
		var q: Dictionary = hands[i]
		q.p_to = P[i * 3]
		q.way_to = (P[i * 3 + 1] as Vector3).normalized()
		q.open_to = P[i * 3 + 2]
		q.k = quick

## From its joint, along its axes, to the place itself.
func out_of(q: Vector3) -> Vector3:
	var w := axes()
	return v3(at, high) + w.x * q.x + w.y * q.y + w.z * q.z

func into(q: Vector3) -> Vector3:
	return axes().transposed() * (q - v3(at, high))

## The big claw's points.
func tip() -> Vector3:
	var q: Dictionary = hands[Body.BIG]
	return out_of((q.p as Vector3) + (q.way as Vector3).normalized() * float(Body.HAND[Body.BIG]))

## Turns to look at q, as far as its ship lets it.
func look(dt: float, q: Vector2, quick := 1.4):
	var a := (q - at).angle()
	if not naked:
		a = way + clampf(wrapf(a - way, -PI, PI), -TWIST, TWIST) * (1.0 - pull)
	var lag := 0.0                                      # no faster than its feet can follow
	for i in range(feet.size()):
		if float(feet[i].u) >= 1.0:
			lag = maxf(lag, v2(feet[i].p).distance_to(v2(_foot(i))))
	quick *= clampf((SLIP - 15.0 - lag) / 70.0, 0.08, 1.0)
	yaw += clampf(wrapf(a - yaw, -PI, PI), -quick * dt, quick * dt)

## Walks: `go` which way and how fast. The ship comes after, end last.
func _walk(dt: float, go: Vector2):
	vel = vel.move_toward(go, (420.0 if not naked else 1500.0) * dt)
	var was := at
	at = (at + vel * dt).clamp(Vector2(-700, -430), Vector2(700, 400))
	if naked or dt <= 0.0:
		return
	var by := at - was
	way = wrapf(way + by.dot(ahead().rotated(PI / 2)) / TRAIL, -PI, PI)
	mouth = at - ahead() * gap()

## Pulled in or out: the ship stays where it is.
func _slide(dt: float):
	if naked:
		pull = 0.0
		return
	var k := move_toward(pull, pull_to, dt * 2.0)
	if k != pull:
		pull = k
		at = mouth + ahead() * gap()
		yaw = lerp_angle(yaw, way, minf(1.0, dt * 6.0))

func _legs(dt: float):
	spin = lerpf(spin, wrapf(yaw - faced, -PI, PI) / maxf(dt, 0.001), minf(1.0, dt * 10.0))
	faced = yaw
	var up := 0
	for f in feet:
		if float(f.u) < 1.0:
			up += 1
	var turn := range(4)                                # the one left furthest behind steps first
	var left: Array = turn.map(func(i): return v2(feet[i].p).distance_to(v2(_foot(i))))
	turn.sort_custom(func(a, b): return left[a] > left[b])
	var haste := remap(clampf(float(left.max()), 70.0, 140.0), 70.0, 140.0, 2.9, 7.0)
	for i in turn:
		var f: Dictionary = feet[i]
		var want := _foot(i)
		if pull > 0.02 and not naked or move == "clutch" and ms in [1, 2]:
			f.p = (f.p as Vector3).lerp(want if ms != 2 or move != "clutch" else _hug(i), minf(1.0, dt * 9.0))
			f.u = 1.0
			f.to = f.p
			continue
		if float(f.u) < 1.0 and v2(f.to).distance_to(v2(want)) > SLIP:
			f.to = v3(v2(want) + (v2(f.to) - v2(want)).limit_length(SLIP), FLOOR)
			f.from = v3(v2(want) + (v2(f.from) - v2(want)).limit_length(SLIP), FLOOR)
		if v2(f.p).distance_to(v2(want)) > SLIP and float(f.u) >= 1.0:       # thrown round: its points are dragged over the frame
			f.p = v3(v2(want) + (v2(f.p) - v2(want)).limit_length(SLIP), FLOOR)
			f.to = f.p
		if float(f.u) < 1.0:
			f.u = minf(1.0, float(f.u) + dt * (5.5 if naked else haste))
			var u := smoothstep(0.0, 1.0, float(f.u))
			f.p = (f.from as Vector3).lerp(f.to, u) + Vector3(0, 0, (54.0 if naked else 70.0) * sin(u * PI))
			if float(f.u) >= 1.0:
				chip(f.p, Vector3(rng.randf_range(-60, 60), rng.randf_range(-60, 60), 120), 0.35, rng.randi() % 3)
				g.audio.play("vc_step", h.at + v2(f.p), -6.0 if naked else 0.0, 0.8 if naked else 0.55)
				if not naked:
					d.quake(1.6)
		elif (up < 1 or up < 2 and (naked or float(feet[i ^ 3].u) < 1.0)) and (v2(f.p).distance_to(v2(want)) > (70.0 if naked else 58.0) or absf((f.p as Vector3).z - FLOOR) > 8.0) and not (up > 0 and float(feet[i ^ 1].u) < 1.0):
			f.from = f.p
			f.to = v3(at + (v2(want) - at).rotated(clampf(spin * 0.28, -0.35, 0.35)) + vel * (0.16 if naked else 0.30), FLOOR)
			f.u = 0.0
			up += 1

## Its legs round your ship.
func _hug(i: int) -> Vector3:
	var f := Vector2.from_angle(float(g.S.facing))
	return v3(me() + f * half() * [0.45, -0.35, 0.45, -0.35][i] + f.rotated(PI / 2) * (beam() + 16.0) * (1.0 if (at - me()).dot(f.rotated(PI / 2)) * (1.0 if i < 2 else -1.0) > 0.0 else -1.0), 6.0)

func _body(dt: float):
	_slide(dt)
	high = lerpf(high, high_to, minf(1.0, dt * 5.0))
	list = lerpf(list, list_to, minf(1.0, dt * 3.0))
	swell = lerpf(swell, swell_to, minf(1.0, dt * 4.0))
	shiver = maxf(0.0, shiver - dt * 1.4)
	shut = lerpf(shut, clampf(pull * 1.2, 0.0, 1.0), minf(1.0, dt * 6.0))
	feel = lerpf(feel, 1.0 if pull > 0.5 else 0.25 if vel.length() > 200.0 else 0.0, minf(1.0, dt * 3.0))
	eyes = eyes.lerp(Vector2(clampf(wrapf((me() - at).angle() - yaw, -PI, PI), -1.2, 1.2), 0), minf(1.0, dt * 5.0))
	for q in hands:
		var k := minf(1.0, dt * float(q.k))
		q.p = (q.p as Vector3).lerp(q.p_to, k)
		q.way = (q.way as Vector3).lerp(q.way_to, k).normalized()
		q.open = lerpf(q.open, q.open_to, minf(1.0, dt * 9.0))
	_legs(dt)
	if not naked:
		for i in range(aims.size()):
			var out := v3(ahead().orthogonal() * signf(float(Body.GUNS[i][1])))
			var to := v3((me() - v2(Body.gun(hull(), i))).normalized())
			var on: bool = p > 0 and alive_guns() and to.dot(out) > 0.1
			aims[i] = (aims[i] as Vector3).lerp(to if on else out, minf(1.0, dt * 3.0)).normalized()
	if not husk.is_empty() and not husk.down:
		husk.v = float(husk.v) - 260.0 * dt
		husk.z = float(husk.z) + float(husk.v) * dt
		husk.roll = float(husk.roll) + 0.22 * dt
		if float(husk.z) < FLOOR + 40.0:
			_landed()

func alive_guns() -> bool:
	return stage == "fight" and not naked

## The ship it left comes down on the frame.
func _landed():
	husk.z = FLOOR + 40.0
	husk.down = true
	var a := Vector2.from_angle(float(husk.way))
	for x in [40.0, 200.0, 360.0, 520.0]:
		var q: Vector2 = (husk.mouth as Vector2) - a * x
		_break(q)
		d.burst(q, 130.0)
		light(v3(q, -60), 420.0, 1.2, 0.8, Color(1.0, 0.6, 0.3))
	d.quake(15.0)
	g.audio.play("break_big", h.at + (husk.mouth as Vector2), 5.0, 0.5)
	g.audio.play("explode", h.at + (husk.mouth as Vector2), 2.0, 0.4)

## The girder under q goes, and pieces of it fly.
func _break(q: Vector2):
	var on: Vector2 = h.snap_at(q)
	if on == Vector2.INF:
		return
	for i in range(7):
		chip(v3(on, FLOOR), Vector3(rng.randf_range(-220, 220), rng.randf_range(-220, 220), rng.randf_range(80, 330)), rng.randf_range(0.7, 1.3), rng.randi() % 3)
	g.audio.play("tin_clang", h.at + on, 2.0, 0.6)

# ---------------------------------------------------------------- each step

func step(dt: float):
	t += dt
	mt += dt
	flash = maxf(0.0, flash - dt * 5.0)
	edge = maxf(0.0, edge - dt)
	open_t = maxf(0.0, open_t - dt)
	for k in hot.keys():
		hot[k] = float(hot[k]) - dt * 5.0
		if float(hot[k]) <= 0.0:
			hot.erase(k)
	tension = move_toward(tension, 1.0 if stage == "fight" else 0.45, dt * 0.6)
	d.drag = Vector2.ZERO
	_guns(dt)
	match stage:
		"tunnel":
			_in(dt)
		"fight":
			_fight(dt)
		"dying":
			_dying(dt)
	if d.h != h or d.w != self:
		return                      # (out already: tests have no dark)
	_body(dt)
	h.go(dt)
	for f in [_wrecks, _shells, _lines]:
		f.call(dt)
		if d.h != h or d.w != self:
			return
	_loose(dt)
	h.red_at = bulk()
	h.red = lerpf(h.red, 0.22 + 0.55 * swell, minf(1.0, dt * 2.0)) * (0.0 if stage == "dead" else 1.0)
	for i in range(marks.size() - 1, -1, -1):
		marks[i].t = float(marks[i].t) + dt
		if float(marks[i].t) >= float(marks[i].of):
			marks.remove_at(i)
	if stage == "fight":
		_touch()
	_targets()

## chips: 0 to 2 pieces of plate and girder, 3 of its shell.
func _loose(dt: float):
	for i in range(chips.size() - 1, -1, -1):
		var c: Dictionary = chips[i]
		c.t = float(c.t) + dt
		c.v = (c.v as Vector3) * (1.0 - 0.7 * dt)
		c.p = (c.p as Vector3) + (c.v as Vector3) * dt
		if float(c.t) > 2.4:
			chips.remove_at(i)
	for i in range(flares.size() - 1, -1, -1):
		flares[i].t = float(flares[i].t) - dt
		if float(flares[i].t) <= 0.0:
			flares.remove_at(i)

## The wrecks level with you: drifting in, knocked away by its ship, and broken.
func _wrecks(dt: float):
	if stage != "fight":
		return
	spawn -= dt
	if h.stones.size() < 3 and spawn <= 0.0:
		spawn = 5.0
		var x := rng.randf_range(420, 960) * (1.0 if rng.randf() < 0.5 else -1.0)
		var s: Dictionary = h.wreck(Vector2(x, -1250), Vector2(-x * 0.02, 130))
		s.stop = rng.randf_range(-300, 380)
		h.stones.append(s)
	for i in range(h.stones.size() - 1, -1, -1):
		var s: Dictionary = h.stones[i]
		if s.has("id"):
			s.t = float(s.t) + dt
			var K := keel()
			var q := Geometry2D.get_closest_point_to_segment(s.p, K[0], K[1])
			if q.distance_to(s.p) < float(s.r) * 0.8 + beam():
				var from: Vector2 = s.p
				break_up(i)
				d.blow(0.18, from, str(s.id), (me() - from).normalized() * 380.0)
				return
			if float(s.t) > 1.7 or (s.p as Vector2).length() > 1900.0:
				d.passed(str(s.id))
				break_up(i)
			continue
		if s.has("stop") and s.p.y > float(s.stop):
			s.v = (s.v as Vector2).move_toward(Vector2.ZERO, 60.0 * dt)
		if s.has("worn"):
			continue
		var n := near(s.p, s.p)
		if float(n[0]) < float(s.r) * 0.7 and move != "swing":
			s.p = (s.p as Vector2) + ((s.p as Vector2) - (n[1] as Vector2)).normalized() * minf(220.0 * dt, float(s.r) * 0.7 - float(n[0]))

func break_up(i: int):
	var s: Dictionary = h.stones[i]
	h.stones.remove_at(i)
	d.burst(s.p, 110.0)
	g.blasts.add((s.p as Vector2) + h.at, 80.0)
	g.audio.play("break_big", h.at + (s.p as Vector2), 3.0, 0.7)
	for k in range(16):
		chip(v3(s.p), Vector3(rng.randf_range(-420, 420), rng.randf_range(-420, 420), rng.randf_range(-120, 260)), rng.randf_range(0.8, 1.6), k % 3)

## Shells from the old ship's guns.
func _shells(dt: float):
	for i in range(shells.size() - 1, -1, -1):
		var s: Dictionary = shells[i]
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		s.t = float(s.t) + dt
		var hit := false
		for w in h.stones:
			if (w.p as Vector2).distance_to(s.p) < float(w.r) * 0.8:
				hit = true
		if hit:
			d.burst(s.p, 34.0)
			light(v3(s.p), 200.0, 0.8, 0.25, Color(1.0, 0.7, 0.35))
			shells.remove_at(i)
			continue
		var K := keel()
		if stage == "fight" and Geometry2D.get_closest_point_to_segment(s.p, K[0], K[1]).distance_to(s.p) < beam() * 0.8 + 12.0:
			var v: Vector2 = s.v
			shells.remove_at(i)
			d.blow(0.10, s.p, str(s.id), v.normalized() * 180.0)
			return
		if float(s.t) > 5.0 or (s.p as Vector2).length() > 1700.0:
			d.passed(str(s.id))
			shells.remove_at(i)

## The power lines it has woken: they flicker, and then they go off.
func _lines(dt: float):
	for i in range(arcs.size() - 1, -1, -1):
		arcs[i].t = float(arcs[i].t) - dt
		if float(arcs[i].t) <= 0.0:
			arcs.remove_at(i)
	var off := false
	for i in range(h.live.size() - 1, -1, -1):
		var l: Dictionary = h.live[i]
		l.t = float(l.t) + dt
		if float(l.t) < float(l.of):
			continue
		h.live.remove_at(i)
		var e: Array = h.ends(int(l.axis), int(l.n))
		arcs.append({"a": e[0], "b": e[1], "t": 0.42, "of": 0.42, "seed": rng.randi() % 1000})
		off = true
		for k in range(h.stones.size() - 1, -1, -1):     # wrecks that hang over it burn through
			var s: Dictionary = h.stones[k]
			if not s.has("id") and not s.has("worn") and Geometry2D.get_closest_point_to_segment(s.p, e[0], e[1]).distance_to(s.p) < 30.0:
				break_up(k)
		if stage != "fight":
			continue
		var K := keel()
		var q: PackedVector2Array = Geometry2D.get_closest_points_between_segments(K[0], K[1], e[0], e[1])
		if q[0].distance_to(q[1]) < BAND + beam() * 0.35:
			var n := (me() - Geometry2D.get_closest_point_to_segment(me(), e[0], e[1]) + Vector2(0.1, 0.1)).normalized()
			d.blow(0.17, q[1], str(l.id), n * 260.0, "SHOCKED")
			if d.h != h or stage != "fight" or h.live.is_empty():
				return
	if off:
		d.quake(7.0)
		g.audio.play("dax_arc", h.at + me(), 4.0, 0.7)
		g.audio.play("ab_arc", h.at, 2.0, 0.5)

func wake(axis: int, odd: int, secs: float, id: String):
	var n: int = h.HIGH_N if axis == 0 else h.WIDE_N
	for i in range(-n, n + 1):
		if posmod(i, 2) == odd:
			h.live.append({"axis": axis, "n": i, "t": 0.0, "of": secs, "id": id})

# ------------------------------------------------------------- the way in

## Over the yard: rows of dead ships in their cradles, and one of them has legs.
func _in(dt: float):
	close = minf(1.0, close + dt / 17.0)
	h.far = minf(0.99, close)
	spawn -= dt
	if spawn <= 0.0 and close < 0.80:
		spawn = 1.7
		var n := int(told.get("n", 0))
		told["n"] = n + 1
		var x := clampf(me().x + rng.randf_range(-160, 160), -900, 900) if n % 2 == 0 else rng.randf_range(-1000, 1000)
		h.stones.append(h.wreck(Vector2(x, -1300), Vector2(rng.randf_range(-20, 20), 280)))
	h.stones = h.stones.filter(func(s): return (s.p as Vector2).y < 1250.0)
	if close > 0.26 and once("see"):
		d.hint("Something has dragged a hull across the girders")
	if close > 0.5 and once("step"):
		g.audio.play("rock_creak", h.at + Vector2(0, -600), 2.0, 0.4)
		d.quake(5.0)
	if close > 0.62 and once("see2"):
		d.hint("That wreck was not there on the chart")
	# it lies there as one more of them, and comes nearer as you do
	var u := smoothstep(0.55, 1.0, close)
	mouth = Vector2(120, -330) + Vector2(60, -1150) * (1.0 - u)
	at = mouth + ahead() * gap()
	for i in range(4):
		feet[i].p = _foot(i)
	if close >= 1.0:
		size_up(d.tier)
		begin()

func begin():
	stage = "fight"
	close = 1.0
	h.far = 1.0
	h.stones = [h.wreck(Vector2(-720, 40), Vector2.ZERO, 0), h.wreck(Vector2(760, 330), Vector2.ZERO, 1)]
	put_down(Vector2(120, -330), 0.55, 1.0)
	move = "arrive"
	ms = 0
	mt = 0.0
	told = {}
	d.drag = Vector2.ZERO
	if not g.smoke:
		g.zoom_target = 0.62

# ------------------------------------------------------------------ the fight

func _fight(dt: float):
	if move == "":
		breathe -= dt
		_stalk(dt)
		if breathe <= 0.0:
			_next()
		return
	call("_m_" + move, dt)

## After you, claws first. With the ship on it is slow, and you can get beside it.
func _stalk(dt: float, near_ := 470.0):
	var o := me() - at
	look(dt, me(), 1.1 if not naked else 3.0)
	if naked:
		var side := o.orthogonal().normalized() * (1.0 if int(t * 0.35) % 2 == 0 else -1.0)
		_walk(dt, (side + o.normalized() * clampf((o.length() - 430.0) / 160.0, -1.0, 1.0)).limit_length(1.0) * BARE)
		return
	var on := clampf((o.length() - near_) / 120.0, -0.4, 1.0)
	_walk(dt, face() * on * PACE * (1.0 + 0.15 * p))

func done(wait := 0.4):
	move = ""
	lane = []
	breathe = wait
	open_t = 0.0
	goals.up()
	goals.fall = "try" if naked else "hide"
	pull_to = 0.0
	swell_to = 0.0
	list_to = 0.0
	high_to = STAND
	grip = 0
	_pose(0)
	d.landed = {}

## Back to the beginning of an order: you were put down.
func again():
	seq = []
	si = 0
	last = -1
	shells = []
	marks = []
	arcs = []
	h.live = []
	for s in h.stones:
		s.erase("worn")
		if s.has("id"):
			s.erase("id")
			s.v = Vector2.ZERO
	if naked:
		at = Vector2(0, -330)
		vel = Vector2.ZERO
	else:
		put_down(Vector2(-60, -340), 0.9, 0.0)
	done(1.6)

## One more wreck in the row. Then its feelers come out, and the rest of it.
func _m_arrive(dt: float):
	if ms == 0:
		pull_to = 1.0
		_pose(1)
		if mt > 0.9 and once("creak"):
			g.audio.play("rock_creak", h.at + mouth, 4.0, 0.5)
			swell_to = 0.7
			shiver = 0.8
		if mt > 2.0:
			to_ms(1)
	elif ms == 1:
		pull_to = 0.0
		swell_to = 0.0
		_pose(2, 4.0)
		look(dt, me(), 1.2)
		if mt > 0.7 and once("up"):
			d.title(NAME)
			d.roar(1.3)
			g.audio.play("hill_call", h.at + at, 0.0, 0.7)
			d.quake(10.0)
			for i in range(8):
				chip(v3(mouth), v3(ahead()) * rng.randf_range(60, 300) + Vector3(rng.randf_range(-200, 200), rng.randf_range(-200, 200), 120), 1.0, i % 3)
		if mt > 2.3:
			d.hint("Its claws are always turned to you. Its sides are not: go round it", "side")
			done(0.2)

## A stage lost.
func _m_reel(dt: float):
	if p == 1:                                           # something in there finds the guns
		_stalk(dt, 700.0)
		shiver = maxf(shiver, 0.5 if mt < 1.2 else 0.0)
		if fposmod(mt, 0.24) < dt and mt < 1.5:
			var i := rng.randi() % Body.GUNS.size()
			light(Body.gun(hull(), i) + Vector3(0, 0, 30), 260.0, 1.0, 0.4, Color(1.0, 0.75, 0.35))
			g.audio.play("gun_clang", h.at + v2(Body.gun(hull(), i)), 0.0, 0.7)
		if mt > 1.9:
			done(0.2)
		return
	if ms == 0:                                          # it tears itself out
		_pose(4, 5.0)
		shiver = 1.0
		list_to = 0.3 * sin(mt * 9.0)
		if mt > 1.1:
			husk = {"mouth": mouth, "way": way, "z": high + 6.0, "roll": list, "v": 30.0, "down": false}
			naked = true
			pull = 0.0
			goals.fall = "try"
			vel = face() * 520.0
			curl = 0.75
			_pose(2, 8.0)
			d.roar(1.4)
			for i in range(12):
				chip(v3(mouth), v3(ahead()) * rng.randf_range(20, 340) + Vector3(rng.randf_range(-260, 260), rng.randf_range(-260, 260), rng.randf_range(0, 240)), 1.1, i % 3)
			to_ms(1)
	else:
		look(dt, me(), 3.0)
		_walk(dt, face() * (300.0 if mt < 0.5 else 0.0))
		if mt > 1.5:
			done(0.2)

# its big claw -----------------------------------------------------------------

func _m_snap(dt: float):
	var m := me()
	var o := m - at
	var H: Dictionary = hands[Body.BIG]
	match ms:
		0:
			look(dt, m, 1.5 if not naked else 4.0)
			if naked:
				_walk(dt, o.normalized() * (BARE if o.length() > 470.0 else 0.0))
			else:
				_walk(dt, (o.normalized() * 0.5 + face() * 0.5) * PACE * 1.35 * (1.0 if o.length() > 430.0 else 0.0))
			var off := absf(wrapf(o.angle() - yaw, -PI, PI))
			if off < 0.22 and o.length() < 640.0 or mt > (1.6 if naked else 4.0):
				d.growl()
				to_ms(1)
		1:                                               # back it goes, wide open
			var warn := tell * (0.85 if naked else 1.0)
			_walk(dt, Vector2.ZERO)
			H.p_to = Vector3(186, 156, 138)                      # up over its head
			H.way_to = Vector3(1, 0.05, 0.10).normalized()
			H.open_to = 1.0
			H.k = 5.0
			hands[1].p_to = Vector3(262, -132, -20)
			if mt < warn - 0.34:
				look(dt, m + (g.S.velocity as Vector2) * 0.18, 1.6 if not naked else 4.0)
			else:
				light(tip(), 170.0, 0.35, 0.12)
			if mt > warn:
				told["from"] = at
				told["aim"] = face()
				g.audio.play("warp", h.at + at, 3.0, 0.7)
				to_ms(2)
		2:                                               # and out
			var a: Vector2 = told.aim
			H.p_to = Vector3(336, 60, -8)
			H.way_to = Vector3(1, -0.02, -0.02).normalized()
			H.k = 26.0
			var u := clampf(mt / 0.20, 0.0, 1.0)
			vel = Vector2.ZERO
			_walk(0.0, Vector2.ZERO)
			_step_to((told.from as Vector2) + a * LUNGE * u / slow())
			H.open_to = 1.0 if u < 0.9 else 0.0
			lane = [at, v2(tip()), u]
			var K := keel()
			var q: PackedVector2Array = Geometry2D.get_closest_points_between_segments(K[0], K[1], at + a * 150.0, v2(tip()))
			if q[0].distance_to(q[1]) < 52.0 + beam() * 0.5:
				if d.blow(0.26, at, "snap", a * 620.0):
					g.audio.play("tin_clang", h.at + m, 5.0, 0.5)
					if move == "" or d.over != "":
						return
			if u >= 1.0 and mt > 0.30:
				_after_snap()
		3:                                               # it has had you
			H.k = 5.0
			_pose(0)
			_stalk(dt, 600.0)
			if mt > 0.7:
				done(0.2)

func _after_snap():
	lane = []
	var had: bool = d.landed.has("snap")
	d.passed("snap")
	if had:
		to_ms(3)
		return
	var q := v2(tip())
	if absf(q.x) > 1250.0 or absf(q.y) > 1000.0 or naked and si < seq.size() and str(seq[si]) == "snap":
		to_ms(3)
		return
	start("stuck")

## Along, with the ship after it: a lunge.
func _step_to(q: Vector2):
	var by := q - at
	at = q
	if not naked:
		way = wrapf(way + by.dot(ahead().rotated(PI / 2)) / TRAIL, -PI, PI)
		mouth = at - ahead() * gap()

## Its claw has gone through the frame, and it can't get it out.
func _m_stuck(dt: float):
	var H: Dictionary = hands[Body.BIG]
	if ms == 0:
		var q := tip()
		told["at"] = Vector3(q.x, q.y, FLOOR + 6.0)
		_break(v2(q))
		d.slam(v2(q))
		marks.append({"p": v2(q), "r": 120.0, "t": 0.3, "of": 0.34})
		d.hint("Its claw is stuck in the girders. Round its side, quickly", "stuck")
		open_t = goals.open(3.5)
		to_ms(1)
	elif ms == 1:
		# the points stay where they are while it pulls
		var tug := maxf(0.0, sin(mt * 7.0)) * minf(1.0, mt)
		high_to = STAND - 14.0 + 26.0 * tug
		var end := into(told.at)
		var w := Vector3(0.80, -0.10, -0.60).normalized()
		H.way_to = w
		H.p_to = end - w * float(Body.HAND[Body.BIG])
		H.open_to = 0.1
		H.k = 16.0
		_walk(dt, Vector2.ZERO)
		if tug > 0.95 and fposmod(mt, 0.9) < dt * 2.0:
			chip(told.at, Vector3(rng.randf_range(-160, 160), rng.randf_range(-160, 160), 220), 0.8, rng.randi() % 3)
			g.audio.play("rock_creak", h.at + v2(told.at), 0.0, 0.8)
		if goals.down:
			list_to = 0.42
		if open_t <= 0.0:
			_break(v2(told.at) + face() * 60.0)
			g.audio.play("break", h.at + v2(told.at), 3.0, 0.8)
			to_ms(2)
	else:
		_pose(0, 8.0)
		high_to = STAND
		if mt > 0.4:
			done(0.3)

# its ship ---------------------------------------------------------------------

func _m_swing(dt: float):
	var m := me()
	var o := m - at
	match ms:
		0:                                               # as near as it can get
			look(dt, m, 1.4)
			_walk(dt, (o.normalized() * 0.5 + face() * 0.5) * PACE * 1.5 * (1.0 if o.length() > 380.0 else 0.0))
			if o.length() < 460.0 or mt > 2.6:
				# round the way that brings the end of it to you last
				told["way"] = 1.0 if wrapf(o.angle() - (way + PI), -PI, PI) > 0.0 else -1.0
				told["back"] = way
				d.growl()
				g.audio.play("rock_creak", h.at + mouth, 5.0, 0.5)
				to_ms(1)
		1:                                               # it digs in, and winds up
			var warn := tell * 1.25
			high_to = STAND - 24.0
			_pose(4, 5.0)
			_walk(dt, Vector2.ZERO)
			_turn(float(told.back) - float(told.way) * 0.42 * smoothstep(0.0, warn, mt))
			d.rumble(1.2)
			if fposmod(mt, 0.18) < dt:
				var e := mouth - ahead() * rng.randf_range(200, 580)
				chip(v3(e, -80), Vector3(rng.randf_range(-90, 90), rng.randf_range(-90, 90), 120), 0.6, rng.randi() % 3)
			if mt > warn:
				told["went"] = 0.0
				told["v"] = 0.6
				d.roar(1.0)
				g.audio.play("warp", h.at + mouth, 5.0, 0.4)
				to_ms(2)
		2:                                               # round
			_pose(3, 4.0)
			told.v = minf(3.3 / sqrt(slow()), float(told.v) + 5.0 * dt)
			if float(told.went) > TAU * ROUND - 1.0:
				told.v = maxf(0.9, float(told.v) - 11.0 * dt)
			told.went = float(told.went) + float(told.v) * dt
			_turn(way + float(told.way) * float(told.v) * dt)
			d.rumble(2.4)
			var end := mouth - ahead() * Body.HULL
			lane = [mouth, end, 0.6]
			if fposmod(mt, 0.10) < dt:
				g.strikes.dust(end + h.at, 60.0)
				_break(mouth - ahead() * 470.0)
			var on := ahead().rotated(-PI / 2 * float(told.way))       # which way the ship goes now
			for i in range(h.stones.size() - 1, -1, -1):
				var s: Dictionary = h.stones[i]
				if not s.has("id") and Geometry2D.get_closest_point_to_segment(s.p, mouth, end).distance_to(s.p) < float(s.r) * 0.7 + Body.WIDE * 0.7:
					var to := (m - (s.p as Vector2)).normalized()
					s.v = (to if to.dot(on) > -0.2 else on) * 620.0 / slow()
					s.spin = 4.0
					s.t = 0.0
					s.id = "thrown%d" % i
					s.erase("stop")
					d.burst(s.p, 70.0)
					g.audio.play("tin_clang", h.at + (s.p as Vector2), 5.0, 0.4)
			var K := keel()
			var q: PackedVector2Array = Geometry2D.get_closest_points_between_segments(K[0], K[1], mouth, end)
			if q[0].distance_to(q[1]) < Body.WIDE * 0.72 + beam() * 0.4:
				if d.blow(0.28, q[1], "swing", (on * 0.8 + (m - at).normalized() * 0.6) * 640.0):
					g.audio.play("tin_clang", h.at + m, 6.0, 0.4)
					if move == "" or d.over != "":
						return
			if float(told.went) > TAU * ROUND:
				lane = []
				d.passed("swing")
				shiver = 1.0
				to_ms(3)
		3:                                               # giddy
			_pose(3, 4.0)
			high_to = STAND - 20.0 + 6.0 * sin(mt * 9.0)
			if mt > 1.0:
				done(0.2)

## The ship and the crab, round the crab.
func _turn(a: float):
	way = wrapf(a, -PI, PI)
	yaw = lerp_angle(yaw, way, 0.25)
	mouth = at - ahead() * gap()

# the frame ----------------------------------------------------------------------

func _m_drum(dt: float):
	var beats := 3 + (1 if p == 1 else 0)
	var n := int(told.get("n", 0))
	var beat := tell * (1.18 if n > 0 else 1.45)
	_walk(dt, Vector2.ZERO)
	look(dt, me(), 0.8 if not naked else 2.5)
	if ms == 0:                                          # up
		_pose(4, 7.0)
		high_to = STAND + 26.0
		if mt > 0.55:
			to_ms(1)
	elif ms == 1:                                        # and down on it
		_pose(3, 22.0)
		high_to = STAND - 22.0
		if mt > 0.12 and once("hit%d" % n):
			var odd := (n + int(told.get("odd", 0))) % 2
			if n == 0:
				told["odd"] = rng.randi() % 2
				told["axis"] = rng.randi() % 2
				odd = int(told.odd)
			for i in range(2):
				var q := v2(out_of(Vector3(430, 90 - 180 * i, 0)))
				d.burst(q, 70.0)
				marks.append({"p": q, "r": 60.0, "t": 0.3, "of": 0.34})
			d.quake(8.0)
			g.audio.play("tin_clang", h.at + at, 6.0, 0.35)
			if p == 0:
				wake((int(told.axis) + n) % 2, odd, beat, "arc%d" % n)
			else:
				wake(0, odd, beat, "arc%d" % n)
				wake(1, odd, beat, "arc%d" % n)
		if mt > maxf(0.35, beat - 0.55):
			told["n"] = n + 1
			to_ms(0 if n + 1 < beats else 2)
	elif mt > 1.1:
		for i in range(beats):
			d.passed("arc%d" % i)
		done(0.2)

# its door -----------------------------------------------------------------------

## Into its ship, and the big claw across the way in. Its back has to go somewhere.
func _m_hide(dt: float):
	_walk(dt, Vector2.ZERO)
	if ms == 0:
		pull_to = 1.0
		_pose(1, 9.0)
		if mt > 0.55:
			g.audio.play("tin_clang", h.at + mouth, 5.0, 0.45)
			d.quake(5.0)
			shiver = 0.5
			open_t = goals.open(4.8 - 0.2 * p)
			gun_t = 0.7
			told["n"] = 0
			if goals.down:
				d.roar(0.9)
			to_ms(1)
	elif ms == 1:
		swell_to = 1.0
		high_to = STAND - 16.0
		list_to = 0.55 if goals.down else 0.05 * sin(mt * 3.0)
		if p > 0 and not goals.down:
			_fire(dt)
		if open_t <= 0.0:
			pull_to = 0.0
			swell_to = 0.0
			list_to = 0.0
			high_to = STAND
			_pose(2, 5.0)
			to_ms(2)
	elif mt > 0.6:
		for i in range(int(told.n)):
			d.passed("shell%d" % i)
		done(0.3)

## The guns on your side of it, one after the other: a fan with a hole in it.
func _fire(dt: float):
	gun_t -= dt
	if gun_t > 0.0 or open_t < 0.5:
		return
	gun_t = 0.62 * slow()
	var up: Array = []
	for i in range(Body.GUNS.size()):
		var out := ahead().orthogonal() * signf(float(Body.GUNS[i][1]))
		if (me() - v2(Body.gun(hull(), i))).normalized().dot(out) > 0.15:
			up.append(i)
	if up.is_empty():
		return
	var n := int(told.n)
	told["n"] = n + 1
	var i: int = up[n % up.size()]
	var from := Body.gun(hull(), i) + (aims[i] as Vector3) * 66.0
	var a := (me() - v2(from)).angle()
	for k in [-0.34, -0.17, 0.17, 0.34] if n % 2 == 0 else [-0.26, 0.0, 0.26]:
		shells.append({"p": v2(from), "v": Vector2.from_angle(a + k) * 350.0 / slow(), "t": 0.0, "id": "shell%d" % n})
	light(from, 300.0, 1.3, 0.25, Color(1.0, 0.75, 0.4))
	g.strikes.dust(v2(from) + h.at, 34.0)
	g.audio.play("gun_clang", h.at + v2(from), 4.0, 0.6)

# without it ----------------------------------------------------------------------

## Onto your ship: it wants to live in it.
func _m_clutch(dt: float):
	var m := me()
	var o := m - at
	match ms:
		0:
			look(dt, m, 4.0)
			if mt < 0.6 and o.length() > 560.0:
				_walk(dt, o.normalized() * BARE)
			else:
				_walk(dt, Vector2.ZERO)
			_pose(2, 6.0)
			high_to = STAND - 34.0
			curl = lerpf(curl, 0.35, minf(1.0, dt * 4.0))
			if mt > 0.6 and once("low"):
				d.growl()
			if mt > 0.6 + tell:
				told["from"] = at
				told["to"] = at + (m + (g.S.velocity as Vector2) * 0.30 - at).limit_length(820.0)
				g.audio.play("warp", h.at + at, 3.0, 0.8)
				to_ms(1)
		1:                                               # over
			var of := 0.62 * sqrt(slow())
			var u := clampf(mt / of, 0.0, 1.0)
			at = (told.from as Vector2).lerp(told.to, u)
			high = STAND + 34.0 * u + 190.0 * sin(u * PI)
			high_to = high
			if u >= 1.0:
				var K := keel()
				var q := Geometry2D.get_closest_point_to_segment(at, K[0], K[1])
				if q.distance_to(at) < 120.0 + beam() * 0.5:
					if d.blow(0.08, at, "clutch", Vector2.ZERO):
						if move != "clutch":
							return
						grip = GRIP
						told["shots"] = fired
						told["side"] = signf(o.cross(Vector2.from_angle(float(g.S.facing))) + 0.01)
						d.hint("It has got hold of you. Fire, or burn hard, to throw it off", "hold")
						to_ms(2)
						return
				d.passed("clutch")
				d.slam_at(at)
				_break(at)
				marks.append({"p": at, "r": 130.0, "t": 0.3, "of": 0.34})
				high_to = STAND
				to_ms(3)
		2:                                               # it squeezes
			at = at.lerp(m - Vector2.from_angle(float(g.S.facing)) * 60.0, minf(1.0, dt * 14.0))
			look(dt, m + Vector2.from_angle(float(g.S.facing)) * 400.0, 6.0)
			high_to = 84.0
			_pose(3, 8.0)
			g.S.velocity = (g.S.velocity as Vector2) * (1.0 - minf(1.0, 2.4 * dt))
			d.rumble(1.4)
			var n := int(mt / 0.8)
			if n > 0 and once("sq%d" % n):
				d.hurt(0.045, at + h.at)
				if d.h != h or move != "clutch":
					return
				d.quake(6.0)
				g.audio.play("rock_creak", h.at + m, 5.0, 0.9)
			if fired > int(told.shots):
				told.shots = fired
				grip -= 1
				flash = 0.5
				shiver = 0.7
			if d.gone() and mt > 0.6:                      # (the dash: d.safe_t of the blow is over by then)
				grip = 0
			if grip <= 0:
				d.say("THROWN OFF", at)
				d.quake(9.0)
				vel = (at - m + Vector2(1, 0)).normalized() * 200.0
				told["from"] = at
				told["to"] = (at + Vector2.from_angle(float(g.S.facing) + PI / 2 * float(told.side)) * 430.0).clamp(Vector2(-680, -410), Vector2(680, 380))
				start_off()
			elif mt > HOLD_T:
				told["from"] = at
				told["to"] = (at - Vector2.from_angle(float(g.S.facing)) * 380.0).clamp(Vector2(-680, -410), Vector2(680, 380))
				to_ms(5)
		3:
			_pose(3, 6.0)
			_walk(dt, Vector2.ZERO)
			if mt > 1.0:
				done(0.2)
		4:                                               # on its back, and up again
			at = (told.from as Vector2).lerp(told.to, 1.0 - pow(1.0 - clampf(mt / 0.5, 0.0, 1.0), 2.0))
			high_to = STAND - 30.0
			_pose(3, 4.0)
			if open_t <= 0.0:
				done(0.3)
		5:                                               # it doesn't fit
			at = (told.from as Vector2).lerp(told.to, clampf(mt / 0.5, 0.0, 1.0))
			high_to = STAND
			if mt > 0.8:
				done(0.3)

func start_off():
	open_t = goals.open(3.5)
	shiver = 1.4
	to_ms(4)

## It backs into a wreck. It is always too small.
func _m_try(dt: float):
	var m := me()
	if ms == 0:
		if not told.has("w"):
			var L: Array = h.stones.filter(func(s): return not s.has("id") and absf(s.p.x) < 900.0 and absf(s.p.y) < 620.0)
			if L.is_empty():
				# nothing near: it curls up as it is
				open_t = goals.open(4.2)
				to_ms(1)
				return
			L.sort_custom(func(a, b): return (a.p as Vector2).distance_to(at) < (b.p as Vector2).distance_to(at))
			told["w"] = L[0]
			L[0]["worn"] = true
		var s: Dictionary = told.w
		s.v = (s.v as Vector2).move_toward(Vector2.ZERO, 200.0 * dt)
		var to := (s.p as Vector2) + ((m - (s.p as Vector2)).orthogonal().normalized()) * 300.0 * (1.0 if (at - (s.p as Vector2)).dot((m - (s.p as Vector2)).orthogonal()) > 0.0 else -1.0)
		var o := to - at
		look(dt, at + (at - (s.p as Vector2)), 4.0)
		_walk(dt, (o / 0.35).limit_length(BARE * 1.2))
		if o.length() < 60.0 and absf(wrapf((at - (s.p as Vector2)).angle() - yaw, -PI, PI)) < 0.4 or mt > 4.0 or goals.owed and mt > 2.2:
			g.audio.play("tin_clang", h.at + (s.p as Vector2), 4.0, 0.7)
			d.quake(4.0)
			open_t = goals.open(4.4)
			if goals.down:
				d.roar(0.9)
			to_ms(1)
	elif ms == 1:
		_walk(dt, Vector2.ZERO)
		curl = lerpf(curl, 0.12, minf(1.0, dt * 4.0))
		swell_to = 1.0
		_pose(3 if goals.down else 0, 5.0)
		high_to = STAND + 8.0 * sin(mt * 8.0)
		if told.has("w"):                                # wriggling into it
			var s: Dictionary = told.w
			var T := Body.tail(v3(at, high), axes(), curl, 0.0)
			var end := v2(Body.tail_mid(T, 3)) - face() * (18.0 + 10.0 * sin(mt * 8.0))
			s.p = (s.p as Vector2).lerp(end, minf(1.0, dt * 5.0))
			s.v = Vector2.ZERO
			if fposmod(mt, 0.8) < dt:
				g.audio.play("rock_creak", h.at + (s.p as Vector2), 0.0, 1.0)
				chip(v3(s.p), Vector3(rng.randf_range(-160, 160), rng.randf_range(-160, 160), 160), 0.8, rng.randi() % 3)
		if open_t <= 0.0:
			if told.has("w"):
				var i: int = h.stones.find(told.w)
				if i >= 0:
					break_up(i)
				d.say("TOO SMALL", at)
			curl = 0.75
			to_ms(2)
	elif mt > 0.5:
		done(0.3)

# ------------------------------------------------------- it against you, you against it

## How near its hide is to the line a-b: [gap, the place on it].
func near(a: Vector2, b: Vector2) -> Array:
	var best := [INF, Vector2.ZERO]
	var L: Array = [[at + face() * 60.0, at + face() * 130.0, 84.0]]
	if naked:
		L.append([at, at - face() * 230.0, 58.0])
	else:
		L.append([mouth - ahead() * 80.0, mouth - ahead() * (Body.HULL - 80.0), Body.WIDE * 0.86])
	for q in L:
		var c: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a, b, q[0], q[1])
		var k := c[0].distance_to(c[1]) - float(q[2])
		if k < float(best[0]):
			best = [k, c[1]]
	return best

func _touch():
	if d.gone() or move == "swing" and ms == 2 or move == "clutch" and ms in [1, 2]:
		return
	var K := keel()
	var q := near(K[0], K[1])
	var deep := beam() * 0.6 - float(q[0])
	if deep <= 0.0:
		return
	var n := (me() - (q[1] as Vector2)).normalized()
	if not d.landed.has("rub"):
		d.landed["rub"] = true
		d.hurt(0.02, (q[1] as Vector2) + h.at)
	d.shove(n * minf(deep, 14.0), n)

func _tail() -> Array:
	return Body.tail(v3(at, high), axes(), curl * (1.0 + 0.10 * sin(t * 3.0)), 0.06 * sin(t * 2.1)) if naked else []

## Which part of it a round at `q` meets: -2 none, a soft place, SPOTS for its hide, HAND for its big claw.
func struck(q: Vector2) -> int:
	if stage in ["tunnel", "dead"]:
		return -2
	var H: Dictionary = hands[Body.BIG]
	if Geometry2D.get_closest_point_to_segment(q, v2(out_of(H.p)), v2(tip())).distance_to(q) < 46.0:
		return HAND
	if naked:
		var T := _tail()
		for i in range(4):
			if v2(Body.tail_mid(T, i)).distance_to(q) < [70.0, 66.0, 50.0, 40.0][i]:
				return 4 + i if i < 2 and alive(4 + i) else SPOTS
	else:
		var o := (mouth - q).rotated(-way) / U
		if o.x > 0.0 and o.x < Body.HULL / U and absf(o.y) < Body.WIDE / U:
			for i in range(4):
				if alive(i) and absf(o.x - float(Body.HOLES[i][0])) < 46.0 and o.y * float(Body.HOLES[i][1]) > 0.0:
					return i
			return SPOTS
	if (at + face() * 95.0).distance_to(q) < 100.0:
		return SPOTS
	return -2

func shot(i: int, amt: float):
	if stage != "fight":
		return
	amt *= EDGE_K if edge > 0.0 else 1.0
	if goals.down:                                   # it lies there: anywhere will do
		for c in range(SPOTS):
			if alive(c) and (c > 3) == naked:
				wound(c, amt)
				return
	if i < 0 or i >= SPOTS or not alive(i):
		flash = maxf(flash, 0.10)
		return
	wound(i, amt * (DRAWN if i < 4 and open_t <= 0.0 else 1.0))

func _burst(c: int):
	flash = 1.0
	shiver = 1.0
	var q := _soft(c)
	for k in range(18):
		g.fx_spark(v2(q) + h.at + Vector2.from_angle(k * 2.4) * (10.0 + k * 3.0), COL, 9.0)
	g.blasts.add(v2(q) + h.at, 60.0)
	g.blasts.shock(v2(q) + h.at, 320.0, 0.7, COL)
	light(q, 700.0, 2.0, 0.9)
	for i in range(8):
		chip(q, Vector3(rng.randf_range(-260, 260), rng.randf_range(-260, 260), rng.randf_range(60, 240)), rng.randf_range(0.6, 1.1), i % 3 if c < 4 else 3)
	d.quake(10.0)
	d.roar(0.9)
	g.audio.play("hill_call", h.at + v2(q), 3.0, 0.9)
	if left() > 0:
		d.say("BURST", v2(q))
		if goals.now().size() == 1 and c < 4 and once_ever("other"):
			d.hint("That side is done. The other hole is on its far side", "far")
	goals.broke(c)

## The middle of a soft place, where it shows.
func _soft(i: int) -> Vector3:
	return Body.hole(hull(), i) if i < 4 else Body.tail_mid(_tail() if naked else Body.tail(v3(at, high), axes(), curl, 0.0), i - 4)

func spot_at(i: int) -> Vector2:
	return v2(_soft(i))

func _targets():
	var off: Vector2 = h.at + Vector2(0, 30000)
	var now: Array = goals.now()
	for c in range(targets.size()):
		var s: Dictionary = targets[c]
		var ok: bool = stage == "fight" and alive(c) and (now.has(c) or goals.down) and (c > 3) == naked and not (move == "clutch" and ms in [1, 2])
		var q := Vector2.ZERO
		if ok:
			q = spot_at(c)
			if c < 4:
				ok = (me() - (mouth - ahead() * float(Body.HOLES[c][0]) * U)).dot(ahead().rotated(PI / 2)) * Body.hole_side(c) > 0.0
			else:
				ok = (me() - q).normalized().dot(face()) < 0.55
		s.disabled = not ok
		s.p = q + h.at if ok else off
		s.hp = maxf(1.0, float(pools[c]) if ok else 1.0)

## With its legs round you, every gun you have looks at it.
func aim_at() -> Vector2:
	if move == "clutch" and ms == 2:
		return me() + Vector2.from_angle(float(g.S.facing) + PI / 2 * float(told.get("side", 1.0))) * 200.0
	return super()

# ------------------------------------------------------------------- the end

func _die():
	stage = "dying"
	ms = 0
	mt = 0.0
	told = {}
	shells = []
	arcs = []
	h.live = []
	marks = []
	lane = []
	volley = []
	open_t = 0.0
	goals.up()
	d.drag = Vector2.ZERO
	swell_to = 0.0
	_pose(3, 4.0)
	if high > 0.0:
		high_to = STAND
	d.roar(1.5)
	d.quake(14.0)

## Back to the ship it left, as far as it gets.
func _dying(dt: float):
	d.safe_t = maxf(d.safe_t, 0.5)
	var home: Vector2 = husk.mouth + Vector2.from_angle(float(husk.way)) * 170.0 if not husk.is_empty() else at + face() * 200.0
	var o := home - at
	var k := clampf(1.0 - mt / 4.6, 0.0, 1.0)
	look(dt, home, 1.6 * k)
	_walk(dt, o.limit_length(1.0) * 150.0 * k * (0.4 + 0.6 * absf(sin(mt * 3.0))) if o.length() > 60.0 else Vector2.ZERO)
	high_to = STAND - 20.0 - 70.0 * smoothstep(3.4, 6.0, mt)
	shut = lerpf(shut, 1.0, minf(1.0, dt * smoothstep(3.0, 5.0, mt)))
	if mt > 0.4 and once("call"):
		g.audio.play("hill_call", h.at + at, 3.0, 0.6)
		shiver = 1.0
	if mt > 3.4 and once("low"):
		g.audio.play("hill_call", h.at + at, -2.0, 0.4)
		d.hint("It is trying to get home")
	if mt > 5.4 and once("down"):
		d.burst(at, 120.0)
		d.quake(8.0)
		_break(at + face() * 80.0)
	if mt > 7.0:
		stage = "dead"
		d.won()

# --------------------------------------------------------------------- drawing

func _off(q: Vector3) -> Vector3:
	return q + v3(h.at)

func draw(v, under: bool):
	if under:
		h.draw_motes(v)
		if not husk.is_empty():
			var a := Vector2.from_angle(float(husk.way))
			var up := Vector3(0, 0, 1).rotated(v3(a), float(husk.roll))
			var st: Array = range(SPOTS).map(func(i): return 0 if alive(i) else 2)
			Body.ship(v, [_off(v3(husk.mouth, float(husk.z))), Limbs.aim(v3(a), up)], {"empty": true, "spots": st, "hot": [0, 0, 0, 0, 0, 0], "under": -1.0e6, "guns": aims})
		return
	if stage == "tunnel" and close < 0.52:
		return
	var w := axes()
	var st: Array = []
	var ht: Array = []
	for i in range(SPOTS):
		st.append(2 if not alive(i) else 1 if stage == "fight" and (goals.now().has(i) or goals.down) else 0)
		ht.append(minf(0.5, float(hot.get(i, 0.0)) * 0.6))
	var cl: Array = []
	for i in range(2):
		var q: Dictionary = hands[i]
		var x := w * (q.way as Vector3)
		cl.append([_off(out_of(q.p)), x, w.x if pull > 0.6 and i == Body.BIG else w.z, float(q.open)])
	var fe: Array = []
	for sd in [1.0, -1.0]:
		fe.append(Body.feeler(_off(v3(at, high)), w, sd, sin(t * 1.9 + sd) * 0.7 + 0.3 * sin(t * 5.3 + sd), feel))
	var shp := []
	if not naked:
		shp = hull()
		shp[0] = _off(shp[0])
	Body.draw(v, {"at": _off(v3(at, high)), "way": w, "hull": shp, "in": pull > 0.72, "guns": aims, "tail": _tail().map(func(q): return [_off(q[0]), q[1]]),
		"feet": feet.map(func(f): return _off(f.p)), "claws": cl, "spots": st, "swell": swell, "hot": ht, "eyes": eyes, "shut": shut, "feel": fe if stage != "dead" else fe,
		"chew": t * 7.0 if stage != "dead" else 0.0, "flash": flash * 0.35})

func draw_rest(v):
	var c := v3(h.at)
	for s in h.stones:
		Eater.hulk(v, s, v3(s.p) + c)
	for k in chips:
		var x := float(k.a) + float(k.t) * 5.0
		var s := float(k.s) * minf(1.0, (2.4 - float(k.t)) * 1.5)
		v.put_limb(Body.N + ("bit_%d" % mini(int(k.k), 2)), (k.p as Vector3) + c, Limbs.aim(Vector3(cos(x), sin(x), sin(x * 1.3))), Vector3(0, 0, 4), s, 0.0)

func lamps(v):
	for f in flares:
		var u := float(f.t) / float(f.of)
		h.lamp(f.p, float(f.r), f.col, float(f.k) * u)
		if v != null:
			v.add_light(v2(f.p) + h.at, maxf((f.p as Vector3).z, 0.0) + 60.0, float(f.r) * 0.8, f.col, 0.7 * float(f.k) * u)
	for s in shells:
		h.lamp(v3(s.p), 150.0, Color(1.0, 0.6, 0.25), 0.7)
	for a in arcs:
		h.lamp(v3((a.a as Vector2).lerp(a.b, 0.35), FLOOR), 700.0, Body.ARC, 1.0 * float(a.t) / float(a.of))
	if stage == "dead" or stage == "tunnel" and close < 0.52:
		return
	for i in range(SPOTS):
		if not alive(i) or (i > 3) != naked:
			continue
		var on: bool = stage == "fight" and (goals.now().has(i) or goals.down)
		var q := _soft(i)
		h.lamp(q, 260.0, COL, (0.5 if on else 0.2) + 0.5 * swell)
		if v != null and on:
			v.add_light(v2(q) + h.at, q.z + 34.0, 150.0, COL, 0.55 + 0.45 * swell)

func draw_flat(ci: CanvasItem):
	draw_rounds(ci)
	for s in shells:                                 # hot iron, in squares
		var q: Vector2 = (s.p as Vector2) + h.at
		var x: Vector2 = (s.v as Vector2).normalized()
		for k in range(4):
			_square(ci, q - x * (17.0 * k), x, 14.0 - 2.5 * k, Color(1.0, 0.86 - 0.18 * k, 0.55 - 0.14 * k, 1.0 - 0.22 * k))
	for l in h.live:                                 # sparks along the line it wakes, thicker to the end
		var u := float(l.t) / float(l.of)
		var e: Array = h.ends(int(l.axis), int(l.n))
		var x: Vector2 = ((e[1] as Vector2) - e[0]).normalized()
		var from: Vector2 = h.at + (e[0] as Vector2)
		var k := (0.45 + 0.45 * u) * (0.75 + 0.25 * sin(float(l.t) * lerpf(14.0, 40.0, u)))
		ci.draw_line(from, h.at + (e[1] as Vector2), Color(Body.ARC, k * 0.45), 9.0)
		var beat := int(float(l.t) * 14.0)
		for i in range(int((e[0] as Vector2).distance_to(e[1]) / 26.0)):
			var r := _dice(i * 7 + beat * 31 + int(l.n) * 113)
			if r > 0.25 + 0.6 * u:
				continue
			var off := (_dice(i * 17 + beat * 5) - 0.5) * 2.0 * BAND * (0.3 + 0.7 * u)
			_square(ci, from + x * 26.0 * i + x.orthogonal() * roundf(off / 6.0) * 6.0, x, 3.0 + 3.0 * roundf(_dice(i + beat)), Color(Body.ARC.lightened(0.5 * r), k))
	for a in arcs:
		_bolt(ci, a)

static func _dice(k: int) -> float:
	return fposmod(sin(float(k) * 12.9898) * 43758.5, 1.0)

func _square(ci: CanvasItem, q: Vector2, x: Vector2, r: float, col: Color):
	var y := x.orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([q + (x + y) * r, q + (x - y) * r, q - (x + y) * r, q + (y - x) * r]), col)

## A line gone off, in steps.
func _bolt(ci: CanvasItem, a: Dictionary):
	var u := float(a.t) / float(a.of)
	var x := ((a.b as Vector2) - (a.a as Vector2)).normalized()
	var y := x.orthogonal()
	var n := int((a.a as Vector2).distance_to(a.b) / 30.0)
	for j in range(2):
		var was := 0.0
		for i in range(n):
			var r := _dice(i * 13 + j * 71 + int(a.seed) + int(u * 7.0) * 29)
			var on := roundf((r - 0.5) * 7.0) * 9.0
			var q: Vector2 = h.at + (a.a as Vector2) + x * 30.0 * i
			var c := Color(Body.ARC.lightened(0.55 if j == 0 else 0.1), minf(1.0, u * 1.6))
			var th := 9.0 if j == 0 else 6.0
			ci.draw_line(q + y * was, q + y * on, c, th)
			ci.draw_line(q + y * on - x * th * 0.5, q + y * on + x * (30.0 + th * 0.5), c, th)
			was = on

# ---------------------------------------------------------- the test player

func bot() -> Array:
	var m := me()
	if stage in ["dying", "dead"]:
		return [Vector2.ZERO, false, false, Vector2.INF]
	var heed: bool = float(hash(trace.size() * 7 + 3) % 100) < d.care * 100.0
	var go := Vector2.ZERO
	if stage == "tunnel":
		go = ((Vector2(m.x * 0.8, 470) - m) / 120.0).limit_length(1.0)
		for s in h.stones:
			var o: Vector2 = m - (s.p as Vector2)
			if o.y > -120.0 and o.y < 620.0 and absf(o.x) < float(s.r) + 130.0:
				go.x += 2.0 * (signf(o.x) if absf(m.x) < 900.0 else -signf(m.x))
		return [go.limit_length(1.0), false, false, Vector2.INF]
	var dash := false
	# beside a hole that is still whole
	var want := m
	var best := Vector2.INF
	for i in goals.now() if not goals.now().is_empty() else range(SPOTS).filter(func(k): return alive(k) and (k > 3) == naked):
		var q := spot_at(i)
		var out := ahead().rotated(PI / 2) * Body.hole_side(i) if i < 4 else -face()
		var spot := (q + out * 360.0).clamp(Vector2(-1080, -540), Vector2(1080, 620))
		if best == Vector2.INF or spot.distance_to(m) < want.distance_to(m):
			want = spot
			best = q
	if not naked and near(m, want)[0] < 40.0:              # round the end of it
		var o := m - bulk()
		want = bulk() + o.rotated(0.5 * signf(o.cross(want - bulk()) + 0.01)).normalized() * 560.0
	if heed:
		if move == "snap" and ms in [1, 2]:
			var side := face().orthogonal()
			var x := (m - at).dot(side)
			want = m + side * (signf(x) if absf(x) > 12.0 else 1.0) * 300.0 if absf(x) < 240.0 and (m - at).dot(face()) > 0.0 else m
			dash = ms == 2 and absf(x) < 170.0
		elif move == "swing" and ms in [1, 2]:
			want = at + (m - at).normalized() * 860.0 if m.distance_to(at) < 800.0 else m
			var end := mouth - ahead() * Body.HULL
			dash = ms == 2 and Geometry2D.get_closest_point_to_segment(m, mouth, end).distance_to(m) < 210.0
		elif move == "clutch" and ms == 1:
			want = m + (m - (told.to as Vector2) + Vector2(1, 0)).normalized() * 300.0
			dash = mt > 0.35
		elif not h.live.is_empty():
			var go_ := Vector2.ZERO
			for l in h.live:
				var e: Array = h.ends(int(l.axis), int(l.n))
				var o := m - Geometry2D.get_closest_point_to_segment(m, e[0], e[1])
				if o.length() < 200.0:
					go_ += o.normalized() if o.length() > 1.0 else Vector2(1, 1)
			want = m + go_ * 200.0
		for s in shells:
			var e: Vector2 = m - (s.p as Vector2)
			if e.length() < 260.0 and e.dot(s.v) > 0.0:
				var side := (s.v as Vector2).orthogonal().normalized()
				want = m + side * signf(e.dot(side) + 0.01) * 200.0
		for s in h.stones:
			if s.has("id"):
				var e: Vector2 = m - (s.p as Vector2)
				var side := (s.v as Vector2).orthogonal().normalized()
				want = m + side * signf(e.dot(side) + 0.01) * 300.0
	want = want.clamp(Vector2(-1080, -540), Vector2(1080, 620))
	go += ((want - m) / 90.0).limit_length(1.0)
	best = Vector2.INF
	for s in targets:
		if not s.disabled and ((s.p as Vector2) - h.at).distance_to(m) < best.distance_to(m):
			best = (s.p as Vector2) - h.at
	if move == "clutch" and ms == 2:
		return [go.limit_length(1.0), true, false, Vector2.INF]
	return [go.limit_length(1.0), best != Vector2.INF and best.distance_to(m) < 720.0, dash, best]
