extends RefCounted
## A dartboard on its stand in a bar, with the regular who plays there and
## somebody looking on (spots.gd kind "darts"). While you don't play, they throw
## three, walk up for them and start again. In a match (darts_table.gd, `a.play`)
## the same people and the same darts belong to that.
##
## a: {p: the stand's foot, folk: [the player, who looks on], stuck: [{p, by, age}], fly: {} or
## {p, by, from, z, k}}. Whoever walks (walk(), step()) is a Dictionary with p, face, walk, moving
## and path, as the room's own player is.
## Models: art/voxel/pipeline/darts.py, whose LEAN, MID and FACE these are.

const Folk := preload("res://src/onfoot/folk.gd")
const U := 0.75                  # world units a voxel
const LEAN := 0.34
const MID := 38.0
const FACE := -3.0
const TINT := Color(0, 0, 0, 1)
const LINE := Vector2(0, 48)     # where you throw from
const PULL := Vector2(0, 22)     # where you stand to take the darts out
const SIDE := [Vector2(-40, 40), Vector2(42, 34)]     # and wait: you, the regular
const LOOKS := Vector2(-46, 14)
const WEAR := ["dockhand", "flannel", "jacket", "pilot"]     # folk.py PLAYERS: those with arms for it
const PACE := 78.0
const LAP := 17.0                # s, three darts of the regular's own
const THROWS := [1.8, 4.2, 6.6]
const FLIGHT := 0.26
const HAND := Vector3(6.4, 2.0, 26.6)      # the dart in a hand drawn back, facing the board (right, back, up)

static func make(p: Vector2, who: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var a := {"kind": "darts", "p": p, "stuck": [], "fly": {}, "play": null, "who": who, "folk": []}
	a.folk.append({"who": Folk.make(str(who.wear), int(who.seed)), "p": p + LINE, "face": -PI * 0.5, "walk": 0.0, "moving": false, "path": [], "arms": ""})
	a.folk.append({"who": Folk.make(["jacket", "coat", "engineer", "bomber"][r.randi() % 4], r.randi() % 997), "p": p + LOOKS, "face": 0.35, "walk": 0.0, "moving": false, "path": [], "arms": ""})
	return a

## A place on the board in the room: [the point of the floor under it, its height over that].
static func on_board(a: Dictionary, q: Vector2) -> Array:
	var z := q.y / sqrt(1.0 + LEAN * LEAN)
	return [a.p + Vector2(q.x, -(FACE + z * LEAN)) * U, (MID + z) * U]

## The other way: the place on the board you see at w of the room, whose floor is at low there.
static func seen_at(a: Dictionary, w: Vector2, low: float, tan_: float) -> Vector2:
	var z: float = ((a.p.y - low * tan_ - w.y) / U - FACE - MID * tan_) / (LEAN + tan_)
	return Vector2((w.x - a.p.x) / U, z * sqrt(1.0 + LEAN * LEAN))

static func send(d: Dictionary, path: Array):
	d["path"] = path.duplicate()

## Walk on along the path. Returns whether they still are.
static func walk(d: Dictionary, dt: float) -> bool:
	var go := PACE * dt
	while not (d.get("path", []) as Array).is_empty() and go > 0.0:
		var to: Vector2 = d.path[0]
		var way := to - (d.p as Vector2)
		if way.length() <= go:
			d.p = to
			go -= way.length()
			d.path.pop_front()
		else:
			d.p += way.normalized() * go
			d.face = way.angle()
			d.walk = float(d.walk) + go
			go = 0.0
	d.moving = not (d.get("path", []) as Array).is_empty()
	return d.moving

static func put(a: Dictionary, p: Vector2, by: int):
	a.stuck.append({"p": p, "by": by, "age": 0.0})

static func throw_(a: Dictionary, p: Vector2, by: int, from: Vector2):
	a.fly = {"p": p, "by": by, "from": from + Vector2(3, -8), "z": 27.0, "k": 0.0}

## Returns true when the dart in the air lands.
static func step(a: Dictionary, dt: float) -> bool:
	for s in a.stuck:
		s.age += dt
	if a.fly.is_empty():
		return false
	a.fly.k += dt / FLIGHT
	if a.fly.k < 1.0:
		return false
	put(a, a.fly.p, a.fly.by)
	a.fly = {}
	return true

## Nobody plays: the regular's own three, over and over, each lap worked out from the clock.
static func idle(a: Dictionary, t: float):
	var d: Dictionary = a.folk[0]
	var tt := t + float(posmod(hash(a.p), 160)) * 0.1
	var lap := int(tt / LAP)
	var s := tt - lap * LAP
	var r := RandomNumberGenerator.new()
	r.seed = hash([lap, a.p])
	a.stuck.clear()
	a.fly = {}
	d.arms = ""
	for i in range(3):
		var q := Vector2(r.randfn(0.0, 6.0), 6.0 + r.randfn(0.0, 6.0)).limit_length(15.5)
		var on: float = s - THROWS[i]
		if on > -1.0 and on < 0.0:
			d.arms = "swing0"
		elif on >= 0.0 and on < 0.4:
			d.arms = "swing1"
		if on >= FLIGHT and s < 11.2:
			a.stuck.append({"p": q, "by": 1, "age": on - FLIGHT})
		elif on >= 0.0 and on < FLIGHT:
			throw_(a, q, 1, a.p + LINE)
			a.fly.k = on / FLIGHT
	var there := smoothstep(0.0, 1.0, (s - 10.0) / 0.9) - smoothstep(0.0, 1.0, (s - 12.0) / 0.9)
	d.p = (a.p + LINE).lerp(a.p + PULL, there)
	d.moving = s > 10.0 and s < 10.9 or s > 12.0 and s < 12.9
	d.walk = there * LINE.distance_to(PULL)
	d.face = PI * 0.5 if s > 12.0 and s < 12.9 else -PI * 0.5

static func draw(v, a: Dictionary, z: float, t: float):
	if a.play == null:
		idle(a, t)
	v.put("vx_bg_oche", a.p + Vector2(0, 30), 0.0, 1.0, TINT, z, a.p.y - 60.0)
	v.put("vx_bg_darts", a.p, 0.0, 1.0, TINT, z, a.p.y)
	v.add_light(a.p + Vector2(0, 14), z + 40.0, 80.0, Color(1.0, 0.88, 0.68), 0.4)
	for s in a.stuck:
		var b := on_board(a, s.p)
		var shake := 0.3 * exp(-float(s.age) * 9.0) * sin(float(s.age) * 70.0)      # it quivers a moment
		v.put("vx_bg_dart_%d" % s.by, b[0] + Vector2(0, 2.5), -PI * 0.5 + shake, 1.0, TINT, z + float(b[1]) - 3.0, a.p.y + 0.5)
	if not a.fly.is_empty():
		var k: float = a.fly.k
		var b := on_board(a, a.fly.p)
		var p: Vector2 = (a.fly.from as Vector2).lerp(b[0] + Vector2(0, 2.5), k)
		v.put("vx_bg_dart_%d" % a.fly.by, p, -PI * 0.5, 1.0, TINT, z + lerpf(a.fly.z, b[1], k) + 14.0 * k * (1.0 - k) - 3.0, p.y + 0.6)
	for i in range(2):
		var d: Dictionary = a.folk[i]
		var arms: String = d.arms if i == 0 and d.arms != "" else ("" if d.moving or i == 0 and a.play == null else Folk.doing(d.who, "watch", t))
		Folk.draw(v, d.who, d.p, d.face, z, d.p.y, d.walk, d.moving, arms, "", 0.0 if d.moving else Folk.toward(d.p, d.face, a.p))
		if i == 0 and d.arms == "swing0":
			held(v, d.p, z, 1)

## The dart in the hand of somebody at p who is about to throw it.
static func held(v, p: Vector2, z: float, by: int):
	v.put("vx_bg_dart_%d" % by, p + Vector2(HAND.x, HAND.y), -PI * 0.5, 1.0, TINT, z + HAND.z, p.y + 0.8)
