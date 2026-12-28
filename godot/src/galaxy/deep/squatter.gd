extends "res://src/galaxy/deep/broadside.gd"
## The Squatter, a hermit crab as big as a frigate that lives in a gutted warship and
## drags it wherever it goes. It needs a BIG ship, like the Old Ram (broadside.gd has
## what the two share), but where that one swims past you this one walks: on the deck
## of an abandoned outlaw base (dead_base.gd), slowly, always turning its claws to you and with
## 600 units of ship behind it. You go round it.
##
## `mouth` and `way` are the end of its ship and where that opens to; `at` is the crab,
## in front of it or, pulled in (`pull`), inside. While it walks the ship trails after
## it (_walk). It never leaves the ship. `pools` are its soft back: four holes burned through
## the deck, two on each side, and two more that it bursts open for the last stage (`torn`).
## squat_body.gd draws it. A claw that misses you sticks in the deck (`_m_stuck`).

const Body := preload("res://src/galaxy/deep/squat_body.gd")
const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const Limbs := preload("res://src/art/limbs.gd")

const NAME := "THE SQUATTER"
const COL := Body.RED
const DEATH := ["THE SQUATTER IS DEAD", "It never let go of its ship"]
const RISE := [[], ["THE OLD SHIP WAKES", "Its guns still turn, and something is turning them"], ["IT HAS SPLIT ITS SHIP", "It has outgrown it. Yours is the right size"]]
const WAY_IN := "Outlaws dug this place out and left in a hurry. Something moved in"
const BLOWS := {}

const HAND := 7                   # what struck() says of its big claw; SPOTS is the rest of it
const SETS := [[0, 3], [1, 2], [4, 5]]
const REACH := 80.0
const SLIP := 165.0               # how far a planted foot can be left behind
const PHASES := [1.0, 0.667, 0.334]
const U := Body.U

const STAND := -26.0              # how high it carries itself, and its ship
const FLOOR := -150.0
const CROUCH := -88.0             # ... in its cave
const BACKS := 460.0              # how fast it goes in backwards
const DASH := 330.0               # how far it strikes out of it
const PACE := 150.0
const TRAIL := 380.0              # how far behind its mouth the ship drags
const TWIST := 1.15               # as far as it can look round with the ship on
const LUNGE := 300.0
const GRAB := 360.0               # how far it comes at you to take hold of your ship, and how far off it holds you
const HELD := 455.0
const SWING := 690.0              # nothing further from it than this is hit by its ship
const ROUND := 1.12               # how many times it goes round
const BAND := 40.0                # half as wide as a live line
const GRIP := 3                   # broadsides that make it let go
const HOLD_T := 3.6
const TOUGH := 1.6
const DRAWN := 0.6                # of a shot into a hole while its back isn't swollen up in it

const SEQS := [
	[["snap", "hide"], ["den", "hide"], ["swing", "snap", "hide"], ["drum", "snap", "hide"]],
	[["den", "hide"], ["snap", "swing", "hide"], ["drum", "den", "hide"], ["swing", "snap", "hide"]],
	[["clutch", "hide"], ["snap", "den", "hide"], ["swing", "clutch", "hide"], ["drum", "den", "hide"]],
]
const HINTS := {
	"den": "It is backing into its cave. Its sides are open until it gets there",
	"snap": "It is drawing back its big claw. It strikes in a straight line",
	"swing": "It has dug its legs in. Get out of reach of that ship",
	"drum": "It is waking the old power lines. Keep between the ones that glow",
	"hide": "It has shut its door. Its back swells up in the holes: go round and fire",
	"clutch": "Both claws are open. It wants your ship: get out from in front of it",
}
const AGAIN := ["Holes on both sides: when one side is dark, go round it", "Its claw sticks in the deck when it misses you", "Hold fire and your ship turns her side to it by herself"]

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
var denned := false               # in its cave, or on its way in or out: the hill hides it
var torn := false                 # its last two holes are open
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
	put_down(h.IN_IT, PI / 2, 1.0)
	denned = true
	high = CROUCH
	high_to = CROUCH

func size_up(tier: int):
	super(tier)
	top *= TOUGH                                     # it is slow, and always somewhere you can hit it
	hp = top
	for i in range(SPOTS):
		pools[i] = top / SPOTS

## Beside it, where its claw won't reach, it has something else for you.
func start(what: String, warn := 1.2):
	if what == "snap" and (trace.is_empty() or trace.back() != "swing") and absf(wrapf((me() - at).angle() - way, -PI, PI)) > TWIST + 0.45:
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
	return mouth - ahead() * 250.0

# ----------------------------------------------- what the engine asks of it

func spot_name(_i: int) -> String:
	return "SOFT BACK"

func tender(k: int) -> bool:
	return k >= 0 and k < SPOTS and (goals.down or goals.now().has(k))

func back_at() -> Vector2:
	return Vector2(0, 470)

func eye() -> Vector2:
	if stage == "tunnel":
		return Vector2(0, -500)
	return (mouth - ahead() * 170.0).clamp(Vector2(-900, -600), Vector2(900, 600))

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
	denned = false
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
	var out := v3(Body.home(at, yaw, i), FLOOR)
	if pull < 0.02:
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
	a = way + clampf(wrapf(a - way, -PI, PI), -TWIST, TWIST) * (1.0 - pull)
	var lag := 0.0                                      # no faster than its feet can follow
	for i in range(feet.size()):
		if float(feet[i].u) >= 1.0:
			lag = maxf(lag, v2(feet[i].p).distance_to(v2(_foot(i))))
	quick *= clampf((SLIP - 15.0 - lag) / 70.0, 0.08, 1.0)
	yaw += clampf(wrapf(a - yaw, -PI, PI), -quick * dt, quick * dt)

## Walks: `go` which way and how fast. The ship comes after, end last.
func _walk(dt: float, go: Vector2):
	vel = vel.move_toward(go, 420.0 * dt)
	var was := at
	at = (at + vel * dt).clamp(Vector2(-700, -900 if move in ["den", "arrive"] else -380), Vector2(700, 400))
	if dt <= 0.0:
		return
	var by := at - was
	way = wrapf(way + by.dot(ahead().rotated(PI / 2)) / TRAIL, -PI, PI)
	mouth = at - ahead() * gap()

## Pulled in or out: the ship stays where it is.
func _slide(dt: float):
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
		if pull > 0.02:
			f.p = (f.p as Vector3).lerp(want, minf(1.0, dt * 9.0))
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
			f.u = minf(1.0, float(f.u) + dt * haste)
			var u := smoothstep(0.0, 1.0, float(f.u))
			f.p = (f.from as Vector3).lerp(f.to, u) + Vector3(0, 0, 70.0 * sin(u * PI))
			if float(f.u) >= 1.0:
				chip(f.p, Vector3(rng.randf_range(-60, 60), rng.randf_range(-60, 60), 120), 0.35, rng.randi() % 3)
				g.audio.play("vc_step", h.at + v2(f.p), 0.0, 0.55)
				d.quake(1.6)
		elif (up < 1 or up < 2 and float(feet[i ^ 3].u) < 1.0) and (v2(f.p).distance_to(v2(want)) > 58.0 or absf((f.p as Vector3).z - FLOOR) > 8.0) and not (up > 0 and float(feet[i ^ 1].u) < 1.0):
			f.from = f.p
			f.to = v3(at + (v2(want) - at).rotated(clampf(spin * 0.28, -0.35, 0.35)) + vel * 0.30, FLOOR)
			f.u = 0.0
			up += 1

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
	for i in range(aims.size()):
		var out := v3(ahead().orthogonal() * signf(float(Body.GUNS[i][1])))
		var to := v3((me() - v2(Body.gun(hull(), i))).normalized())
		var on: bool = p > 0 and stage == "fight" and to.dot(out) > 0.1
		aims[i] = (aims[i] as Vector3).lerp(to if on else out, minf(1.0, dt * 3.0)).normalized()

## The deck under q goes, and pieces of it fly.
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

## chips: 0 to 2 pieces of plate and strut, 3 of its shell, 4 rock.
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
			if not s.has("id") and Geometry2D.get_closest_point_to_segment(s.p, e[0], e[1]).distance_to(s.p) < 30.0:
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

## Over the rock and in along the dock, to the cave at the end of it.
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
		d.hint("An outlaw base, dug into the rock. Nobody has answered for years")
	if close > 0.5 and once("step"):
		g.audio.play("rock_creak", h.at + Vector2(0, -600), 2.0, 0.4)
		d.quake(5.0)
	if close > 0.62 and once("see2"):
		d.hint("Something has broken into the hill at the end of the dock, from the inside")
	# it is in its cave already: that is all of it you see
	mouth = h.IN_IT + Vector2(0, h.slid - h.ROWS_IN * h.PITCH)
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
	put_down(h.IN_IT, PI / 2, 1.0)
	denned = true
	high = CROUCH
	high_to = CROUCH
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
	look(dt, me(), 1.1)
	var on := clampf((o.length() - near_) / 120.0, -0.4, 1.0)
	_walk(dt, face() * on * PACE * (1.0 + 0.15 * p))

func done(wait := 0.4):
	move = ""
	lane = []
	breathe = wait
	open_t = 0.0
	goals.up()
	goals.fall = "hide"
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
		if s.has("id"):
			s.erase("id")
			s.v = Vector2.ZERO
	put_down(Vector2(-60, -340), 0.9, 0.0)
	done(1.6)

## Two eyes in the dark at the end of the dock. Then the rest of it.
func _m_arrive(dt: float):
	if ms == 0:
		pull_to = 1.0 if mt < 0.9 else 0.3           # its claw goes from the door, and it looks at you
		_pose(1 if mt < 0.9 else 3)
		if mt > 0.9 and once("creak"):
			g.audio.play("rock_creak", h.at + mouth, 4.0, 0.5)
			swell_to = 0.7
			shiver = 0.8
			d.hint("There are eyes in there")
		if mt > 2.0:
			told["from"] = at
			to_ms(1)
	elif ms == 1:
		swell_to = 0.0
		if mt > 0.3 and once("up"):
			d.title(NAME)
			d.roar(1.3)
			g.audio.play("hill_call", h.at + at, 0.0, 0.7)
			d.quake(10.0)
			_rubble()
		if _come_out(dt, 130.0, 540.0):
			to_ms(2)
	else:
		_pose(2, 4.0)
		look(dt, me(), 1.2)
		_walk(dt, Vector2.ZERO)
		if mt > 1.2:
			d.hint("Its claws are always turned to you. Its sides are not: go round it", "side")
			done(0.2)

## Out of its cave with the ship behind it, until its middle is at y. True once it is.
func _come_out(dt: float, y: float, fast: float) -> bool:
	pull_to = 0.0
	if at.y > -330.0:
		high_to = STAND
	_pose(2, 6.0)
	look(dt, at + Vector2(0, 400), 2.0)
	vel = Vector2(0, fast)
	_walk(dt, vel)
	if at.y < y:
		return false
	denned = false
	return true

## Stones off the edge of the cave.
func _rubble():
	for i in range(16):
		chip(Vector3(rng.randf_range(-280, 280), h.FRONT + 20.0, rng.randf_range(-40, 20)), Vector3(rng.randf_range(-120, 120), rng.randf_range(40, 320), rng.randf_range(0, 160)), rng.randf_range(0.6, 1.8), 4)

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
	if ms == 0:                                          # it swells up in there until the deck gives
		pull_to = 1.0
		_pose(1, 8.0)
		swell_to = 1.0
		shiver = 1.0
		list_to = 0.16 * sin(mt * 9.0)
		_walk(dt, Vector2.ZERO)
		if fposmod(mt, 0.22) < dt:
			chip(Body.hole(hull(), 4 + rng.randi() % 2), Vector3(rng.randf_range(-120, 120), rng.randf_range(-120, 120), 200), 0.7, rng.randi() % 3)
			g.audio.play("rock_creak", h.at + mouth, 2.0, 0.6)
		if mt > 1.5:
			torn = true
			list_to = 0.0
			for c in [4, 5]:
				var q := Body.hole(hull(), c)
				d.burst(v2(q), 100.0)
				light(q + Vector3(0, 0, 30), 420.0, 1.4, 0.7, COL)
				for i in range(10):
					chip(q, Vector3(rng.randf_range(-320, 320), rng.randf_range(-320, 320), rng.randf_range(120, 380)), rng.randf_range(0.8, 1.4), i % 3)
			d.roar(1.4)
			d.quake(13.0)
			g.audio.play("break_big", h.at + bulk(), 5.0, 0.5)
			to_ms(1)
	else:
		if mt > 0.5:
			pull_to = 0.0
			swell_to = 0.0
			_pose(2, 6.0)
			look(dt, me(), 1.2)
		if mt > 1.6:
			done(0.2)

# its big claw -----------------------------------------------------------------

func _m_snap(dt: float):
	var m := me()
	var o := m - at
	var H: Dictionary = hands[Body.BIG]
	match ms:
		0:
			look(dt, m, 1.5)
			_walk(dt, (o.normalized() * 0.5 + face() * 0.5) * PACE * 1.35 * (1.0 if o.length() > 430.0 else 0.0))
			var off := absf(wrapf(o.angle() - yaw, -PI, PI))
			if off < 0.22 and o.length() < 640.0 or mt > 4.0:
				d.growl()
				to_ms(1)
		1:                                               # back it goes, wide open
			var warn := tell * (0.85 if p == 2 else 1.0)
			_walk(dt, Vector2.ZERO)
			H.p_to = Vector3(186, 156, 138)                      # up over its head
			H.way_to = Vector3(1, 0.05, 0.10).normalized()
			H.open_to = 1.0
			H.k = 5.0
			hands[1].p_to = Vector3(262, -132, -20)
			if mt < warn - 0.34:
				look(dt, m + (g.S.velocity as Vector2) * 0.18, 1.6)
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
	if absf(q.x) > 1250.0 or absf(q.y) > 1000.0 or p == 2 and si < seq.size() and str(seq[si]) == "snap":
		to_ms(3)
		return
	start("stuck")

## Along, with the ship after it: a lunge.
func _step_to(q: Vector2):
	var by := q - at
	at = q
	way = wrapf(way + by.dot(ahead().rotated(PI / 2)) / TRAIL, -PI, PI)
	mouth = at - ahead() * gap()

## Its claw has gone through the deck, and it can't get it out.
func _m_stuck(dt: float):
	var H: Dictionary = hands[Body.BIG]
	if ms == 0:
		var q := tip()
		told["at"] = Vector3(q.x, q.y, FLOOR + 6.0)
		_break(v2(q))
		d.slam(v2(q))
		marks.append({"p": v2(q), "r": 120.0, "t": 0.3, "of": 0.34})
		d.hint("Its claw is stuck in the deck. Round its side, quickly", "stuck")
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

# its cave ------------------------------------------------------------------------

## Backs into the hill, strikes out of the dark, and then comes out with everything it has.
func _m_den(dt: float):
	var m := me()
	match ms:
		0:                                               # to the middle of the dock, its ship to the cave
			var o := Vector2(0, 170) - at
			pull_to = 0.0
			_pose(0)
			look(dt, at + Vector2(0, 400), 1.6)
			vel = vel.move_toward(o.limit_length(90.0) / 90.0 * 300.0, 900.0 * dt)
			at += vel * dt
			way = rotate_toward(way, PI / 2, 1.25 * dt)
			mouth = at - ahead() * gap()
			if o.length() < 30.0 and absf(wrapf(way - PI / 2, -PI, PI)) < 0.05 or mt > 6.0:
				way = PI / 2
				mouth = at - ahead() * gap()
				denned = true
				d.growl()
				told["from"] = at
				told["n"] = 0
				to_ms(1)
		1:                                               # in, backwards
			vel = Vector2(0, -BACKS * minf(1.0, mt * 2.5))
			look(dt, at + Vector2(0, 400), 2.0)
			at += vel * dt
			at.x = lerpf(at.x, 0.0, minf(1.0, dt * 4.0))
			pull_to = 0.12                               # drawn up a little, its feet scrabbling along
			_pose(0, 8.0)
			if at.y < -120.0:
				high_to = CROUCH
			mouth = at - ahead() * gap()
			if fposmod(mt, 0.12) < dt:
				chip(Vector3(rng.randf_range(-260, 260), h.FRONT + 20.0, 0), Vector3(rng.randf_range(-80, 80), rng.randf_range(20, 160), 60), 0.9, 4)
			if mouth.y <= h.IN_IT.y:
				vel = Vector2.ZERO
				mouth = h.IN_IT
				at = mouth + ahead() * gap()
				d.quake(7.0)
				_rubble()
				g.audio.play("tin_clang", h.at + mouth, 3.0, 0.4)
				d.hint("It is watching you from in there. Don't stay in front of the cave", "cave")
				to_ms(2)
		2:                                               # eyes in the dark, and its claw drawn back
			vel = Vector2.ZERO
			high_to = CROUCH
			pull_to = 0.2
			_pose(3, 6.0)
			hands[Body.BIG].p_to = Vector3(196, 134, -44)
			hands[Body.BIG].open_to = 1.0
			var warn := tell * (1.1 if int(told.n) == 0 else 0.7)
			if mt < warn - 0.36:
				var a := (m + (g.S.velocity as Vector2) * 0.2 - at).angle()
				told["aim"] = Vector2.from_angle(PI / 2 + clampf(wrapf(a - PI / 2, -PI, PI), -0.62, 0.62))
			else:
				light(tip(), 190.0, 0.45, 0.12)
			if told.has("aim"):
				lane = [at, at + (told.aim as Vector2) * 900.0, 0.15]
			if mt > warn:
				told["from"] = at
				d.landed.erase("den")
				g.audio.play("warp", h.at + at, 3.0, 0.7)
				d.roar(0.7)
				_rubble()
				to_ms(3)
		3:                                               # out it comes, as far as its ship lets it
			var a: Vector2 = told.aim
			var u := clampf(mt / (0.30 * sqrt(slow())), 0.0, 1.0)
			pull = 0.0
			pull_to = 0.0
			yaw = lerp_angle(yaw, a.angle(), minf(1.0, dt * 14.0))
			at = (told.from as Vector2) + a * DASH * u
			mouth = Vector2(at.x * 0.4, at.y) - ahead() * gap()
			_pose(3, 12.0)
			var H: Dictionary = hands[Body.BIG]
			H.p_to = Vector3(336, 60, 10)
			H.way_to = Vector3(1, -0.02, -0.02).normalized()
			H.k = 26.0
			H.open_to = 1.0 if u < 0.9 else 0.0
			lane = [at, v2(tip()), u]
			var K := keel()
			var q: PackedVector2Array = Geometry2D.get_closest_points_between_segments(K[0], K[1], at + a * 60.0, v2(tip()))
			if q[0].distance_to(q[1]) < 56.0 + beam() * 0.5 and d.blow(0.24, at, "den", a * 620.0):
				g.audio.play("tin_clang", h.at + m, 5.0, 0.5)
				if move != "den" or d.over != "":
					return
			if u >= 1.0 and mt > 0.55:
				lane = []
				d.passed("den")
				told["n"] = int(told.n) + 1
				told["from"] = at
				if int(told.n) > p:                          # and that was the last of them: all of it
					d.growl()
					to_ms(5)
				else:
					to_ms(4)
		4:                                               # and back into the dark
			var u := smoothstep(0.0, 0.55, mt)
			at = (told.from as Vector2).lerp(h.IN_IT + Vector2(0, Body.NECK * U), u)
			mouth = Vector2(at.x * 0.4 * (1.0 - u), at.y) - ahead() * gap()
			yaw = lerp_angle(yaw, PI / 2, minf(1.0, dt * 6.0))
			_pose(3, 9.0)
			if mt > 0.6:
				told.erase("aim")
				to_ms(2)
		5:
			if mt < 0.35:
				_pose(2, 8.0)
				return
			mouth.x = move_toward(mouth.x, at.x, 200.0 * dt)
			var out := _come_out(dt, 160.0, 760.0)
			var K := keel()
			var q: PackedVector2Array = Geometry2D.get_closest_points_between_segments(K[0], K[1], at + Vector2(-190, 190), at + Vector2(190, 190))
			if q[0].distance_to(q[1]) < 70.0 + beam() * 0.5 and d.blow(0.20, at, "charge", Vector2((m - at).x, 300).normalized() * 520.0):
				if move != "den" or d.over != "":
					return
			if out:                                      # so hard that its claw goes through the deck
				d.passed("charge")
				vel = Vector2.ZERO
				d.quake(9.0)
				start("stuck")

# the frame ----------------------------------------------------------------------

func _m_drum(dt: float):
	var beats := 3 + (1 if p > 0 else 0)
	var n := int(told.get("n", 0))
	var beat := tell * (1.18 if n > 0 else 1.45)
	_walk(dt, Vector2.ZERO)
	look(dt, me(), 0.8)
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

# your ship ----------------------------------------------------------------------

## It comes at you with both claws open, and takes hold of your ship.
func _m_clutch(dt: float):
	var m := me()
	var o := m - at
	match ms:
		0:                                               # as near as it can get
			look(dt, m, 1.5)
			_walk(dt, (o.normalized() * 0.5 + face() * 0.5) * PACE * 1.5 * (1.0 if o.length() > 480.0 else 0.0))
			if absf(wrapf(o.angle() - yaw, -PI, PI)) < 0.22 and o.length() < 700.0 or mt > 3.6:
				d.growl()
				to_ms(1)
		1:                                               # both of them, wide open
			_walk(dt, Vector2.ZERO)
			_pose(2, 6.0)
			high_to = STAND - 14.0
			feel = 1.0
			if mt < tell - 0.3:
				look(dt, m + (g.S.velocity as Vector2) * 0.2, 1.6)
			lane = [at, at + face() * (GRAB + 400.0), 0.15]
			if mt > tell:
				told["from"] = at
				told["aim"] = face()
				g.audio.play("warp", h.at + at, 3.0, 0.6)
				to_ms(2)
		2:                                               # and at you
			var a: Vector2 = told.aim
			var of := 0.42 * sqrt(slow())
			var u := clampf(mt / of, 0.0, 1.0)
			vel = Vector2.ZERO
			_step_to((told.from as Vector2) + a * GRAB * u / slow())
			lane = [at, at + a * 420.0, u]
			var K := keel()
			var q: PackedVector2Array = Geometry2D.get_closest_points_between_segments(K[0], K[1], at + a * 180.0, at + a * 430.0)
			if q[0].distance_to(q[1]) < 74.0 + beam() * 0.5 and d.blow(0.08, at, "clutch", Vector2.ZERO):
				if move != "clutch":
					return
				lane = []
				grip = GRIP
				told["shots"] = fired
				d.hint("It has got hold of you. Fire, or burn hard, to throw it off", "hold")
				g.audio.play("tin_clang", h.at + m, 6.0, 0.5)
				to_ms(3)
				return
			if u >= 1.0 and mt > of + 0.1:               # shut on nothing
				lane = []
				d.passed("clutch")
				d.slam_at(at + a * 400.0)
				to_ms(4)
		3:                                               # it squeezes
			_walk(dt, Vector2.ZERO)
			_hold(m, 0.10 + 0.08 * maxf(0.0, sin(mt * 7.8)))
			high_to = STAND + 10.0
			g.S.velocity = ((at + face() * HELD - m) * 5.0).limit_length(420.0)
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
				g.S.velocity = face() * 420.0
				open_t = goals.open(3.5)
				shiver = 1.4
				to_ms(5)
			elif mt > HOLD_T:                              # and lets you drop
				g.S.velocity = face() * 420.0
				to_ms(4)
		4:
			_pose(3 if d.landed.is_empty() else 0, 6.0)
			_walk(dt, Vector2.ZERO)
			if mt > 1.0:
				done(0.2)
		5:                                               # off its feet, its ship laid over
			_pose(3, 7.0)
			_walk(dt, Vector2.ZERO)
			high_to = STAND - 24.0
			swell_to = 0.8
			list_to = 0.22
			if open_t <= 0.0:
				done(0.3)

## A claw on either side of the ship it holds.
func _hold(m: Vector2, open: float):
	var to := into(v3(m))
	for i in range(2):
		var q: Dictionary = hands[i]
		var sd := 1.0 if i == Body.BIG else -1.0
		var w := Vector3(1, -0.16 * sd, 0.05).normalized()
		q.way_to = w
		q.p_to = Vector3(to.x, to.y + sd * (beam() + 58.0 * [1.0, 0.62][i]), 12.0) - w * float(Body.HAND[i]) * 0.72
		q.open_to = open
		q.k = 14.0

# ------------------------------------------------------- it against you, you against it

## How near its hide is to the line a-b: [gap, the place on it].
func near(a: Vector2, b: Vector2) -> Array:
	var best := [INF, Vector2.ZERO]
	var L: Array = [[at + face() * 60.0, at + face() * 130.0, 84.0], [mouth - ahead() * 80.0, mouth - ahead() * (Body.HULL - 80.0), Body.WIDE * 0.86]]
	for q in L:
		var c: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a, b, q[0], q[1])
		var k := c[0].distance_to(c[1]) - float(q[2])
		if k < float(best[0]):
			best = [k, c[1]]
	return best

func _touch():
	if d.gone() or move == "swing" and ms == 2 or move == "clutch" and ms in [2, 3]:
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

## Which part of it a round at `q` meets: -2 none, a soft place, SPOTS for its hide, HAND for its big claw.
func struck(q: Vector2) -> int:
	if stage in ["tunnel", "dead"]:
		return -2
	var H: Dictionary = hands[Body.BIG]
	if Geometry2D.get_closest_point_to_segment(q, v2(out_of(H.p)), v2(tip())).distance_to(q) < 46.0:
		return HAND
	var o := (mouth - q).rotated(-way) / U
	if o.x > 0.0 and o.x < Body.HULL / U and absf(o.y) < Body.WIDE / U:
		for i in range(SPOTS):
			if alive(i) and shows(i) and not covered(i) and absf(o.x - float(Body.HOLES[i][0])) < 46.0 and o.y * float(Body.HOLES[i][1]) > 0.0:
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
			if alive(c) and shows(c):
				wound(c, amt)
				return
	if i < 0 or i >= SPOTS or not alive(i):
		flash = maxf(flash, 0.10)
		return
	wound(i, amt * (DRAWN if open_t <= 0.0 else 1.0))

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
		chip(q, Vector3(rng.randf_range(-260, 260), rng.randf_range(-260, 260), rng.randf_range(60, 240)), rng.randf_range(0.6, 1.1), i % 3)
	d.quake(10.0)
	d.roar(0.9)
	g.audio.play("hill_call", h.at + v2(q), 3.0, 0.9)
	if left() > 0:
		d.say("BURST", v2(q))
		if goals.now().size() == 1 and once_ever("other"):
			d.hint("That side is done. The other hole is on its far side", "far")
	goals.broke(c)

## The middle of a soft place, where it shows.
func _soft(i: int) -> Vector3:
	return Body.hole(hull(), i)

## Whether hole i is open yet.
func shows(i: int) -> bool:
	return i < 4 or torn

## Whether the hill is over hole i.
func covered(i: int) -> bool:
	return denned and h.under(spot_at(i))

func spot_at(i: int) -> Vector2:
	return v2(_soft(i))

func _targets():
	var off: Vector2 = h.at + Vector2(0, 30000)
	var now: Array = goals.now()
	for c in range(targets.size()):
		var s: Dictionary = targets[c]
		var ok: bool = stage == "fight" and alive(c) and (now.has(c) or goals.down) and shows(c) and not covered(c) and not (move == "clutch" and ms in [2, 3])
		var q := Vector2.ZERO
		if ok:
			q = spot_at(c)
			ok = (me() - (mouth - ahead() * float(Body.HOLES[c][0]) * U)).dot(ahead().rotated(PI / 2)) * Body.hole_side(c) > 0.0
		s.disabled = not ok
		s.p = q + h.at if ok else off
		s.hp = maxf(1.0, float(pools[c]) if ok else 1.0)

## In its claws, every gun you have looks at it.
func aim_at() -> Vector2:
	if move == "clutch" and ms == 3:
		return at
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

## It drags itself back in, and pulls its claw across the door. Then the ship goes down with it.
func _dying(dt: float):
	d.safe_t = maxf(d.safe_t, 0.5)
	_walk(dt, -ahead() * 26.0 * absf(sin(mt * 3.0)) if mt < 2.6 else Vector2.ZERO)
	list_to = 0.10 * sin(mt * 5.0) if mt < 2.6 else 0.34
	if mt > 0.4 and once("call"):
		g.audio.play("hill_call", h.at + at, 3.0, 0.6)
		shiver = 1.0
	if mt > 2.6:
		pull_to = minf(1.0, (mt - 2.6) / 1.6)
		_pose(1, 2.0)
		high_to = STAND - 90.0 * smoothstep(3.6, 5.4, mt)
		if once("low"):
			g.audio.play("hill_call", h.at + at, -2.0, 0.4)
			d.hint("It is pulling its door shut")
	if mt > 5.2 and once("down"):
		for x: float in [60.0, 240.0, 420.0]:
			var q := mouth - ahead() * x
			_break(q)
			d.burst(q, 120.0)
		d.quake(13.0)
		g.audio.play("break_big", h.at + bulk(), 5.0, 0.5)
	if mt > 7.0:
		stage = "dead"
		d.won()

# --------------------------------------------------------------------- drawing

func _off(q: Vector3) -> Vector3:
	return q + v3(h.at)

func draw(v, under: bool):
	if under:
		h.draw_motes(v)
		return
	if stage == "tunnel" and close < 0.52:
		return
	var w := axes()
	var st: Array = []
	var ht: Array = []
	for i in range(SPOTS):
		st.append(-1 if not shows(i) else 2 if not alive(i) else 1 if stage == "fight" and (goals.now().has(i) or goals.down) else 0)
		ht.append(minf(0.5, float(hot.get(i, 0.0)) * 0.6))
	var cl: Array = []
	for i in range(2):
		var q: Dictionary = hands[i]
		var x := w * (q.way as Vector3)
		cl.append([_off(out_of(q.p)), x, w.x if pull > 0.6 and i == Body.BIG else w.z, float(q.open)])
	var fe: Array = []
	for sd in [1.0, -1.0]:
		fe.append(Body.feeler(_off(v3(at, high)), w, sd, sin(t * 1.9 + sd) * 0.7 + 0.3 * sin(t * 5.3 + sd), feel))
	var shp := hull()
	shp[0] = _off(shp[0])
	h.over = denned
	if denned:
		h.draw_over(v)
	Body.draw(v, {"at": _off(v3(at, high)), "way": w, "roof": h.at.y + h.FRONT if denned else -INF, "hull": shp, "in": pull > 0.72, "guns": aims,
		"feet": feet.map(func(f): return _off(f.p)), "claws": cl, "spots": st, "swell": swell, "hot": ht, "eyes": eyes, "shut": shut, "feel": fe if stage != "dead" else fe,
		"chew": t * 7.0 if stage != "dead" else 0.0, "flash": flash * 0.35})

func draw_rest(v):
	var c := v3(h.at)
	for s in h.stones:
		Eater.hulk(v, s, v3(s.p) + c)
	for k in chips:
		var x := float(k.a) + float(k.t) * 5.0
		var s := float(k.s) * minf(1.0, (2.4 - float(k.t)) * 1.5)
		v.put_limb("vx_dp_dead_stone" if int(k.k) == 4 else Body.N + ("bit_%d" % mini(int(k.k), 2)), (k.p as Vector3) + c, Limbs.aim(Vector3(cos(x), sin(x), sin(x * 1.3))), Vector3(0, 0, 4), s, 0.0)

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
		if not alive(i) or not shows(i) or covered(i):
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
		ci.draw_line(from, h.at + (e[1] as Vector2), Color(Body.ARC, k * 0.40), 22.0)
		ci.draw_line(from, h.at + (e[1] as Vector2), Color(Body.ARC.lightened(0.4), k * 0.7), 7.0)
		var beat := int(float(l.t) * 14.0)
		for i in range(int((e[0] as Vector2).distance_to(e[1]) / 26.0)):
			var r := _dice(i * 7 + beat * 31 + int(l.n) * 113)
			if r > 0.25 + 0.6 * u:
				continue
			var off := (_dice(i * 17 + beat * 5) - 0.5) * 2.0 * BAND * (0.3 + 0.7 * u)
			_square(ci, from + x * 26.0 * i + x.orthogonal() * roundf(off / 6.0) * 6.0, x, 4.0 + 4.0 * roundf(_dice(i + beat)), Color(Body.ARC.lightened(0.5 * r), k))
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
	for i in goals.now() if not goals.now().is_empty() else range(SPOTS).filter(func(k): return alive(k) and shows(k)):
		var q := spot_at(i)
		var out := ahead().rotated(PI / 2) * Body.hole_side(i)
		var spot := (q + out * 360.0).clamp(Vector2(-1080, -540), Vector2(1080, 620))
		if best == Vector2.INF or spot.distance_to(m) < want.distance_to(m):
			want = spot
			best = q
	if near(m, want)[0] < 40.0:              # round the end of it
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
		elif move == "den" and ms in [2, 3, 4, 5]:
			want = Vector2(760.0 * (1.0 if m.x > 0.0 else -1.0), 60)
			dash = ms in [3, 5] and absf(m.x) < 260.0
		elif move == "clutch" and ms == 1:
			var side := face().orthogonal()
			want = m + side * (1.0 if (m - at).dot(side) > 0.0 else -1.0) * 300.0
			dash = mt > tell - 0.1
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
	if move == "clutch" and ms == 3:
		return [go.limit_length(1.0), true, false, Vector2.INF]
	return [go.limit_length(1.0), best != Vector2.INF and best.distance_to(m) < 720.0, dash, best]
