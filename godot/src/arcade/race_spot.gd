extends RefCounted
## A drone course where it stands (spots.gd kind "race"): the desk where you sign up, the
## stands the drones wait on, the three you race and those who look on, and out over the lane
## (race_courses.gd) the gates, with the others at practice round it. While you race
## (race_table.gd, `a.play`) the lane and what flies in it are drawn there.
##
## a: {p, key: which course, course, folk: [who runs it, the three, who looks on], high: how high they fly
##   at each point, slots: three colours of the room's voxel layer for the others' paint}
## Models: art/voxel/pipeline/race_drones.py.

const Race := preload("res://src/arcade/race.gd")
const Courses := preload("res://src/arcade/race_courses.gd")
const Kit := preload("res://src/arcade/race_kit.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Voxel := preload("res://src/art/voxel.gd")
const PLAIN := Color(0, 0, 0, 1)
const LINE := Vector2(0, 40)     # where you stand
const SLOTS := {"river": [46, 47, 45], "hangar": [49, 50, 51]}      # paint slots nothing else there uses
const STANDS := [Vector2(66, 14), Vector2(104, 14), Vector2(142, 14)]
const PILOTS := [Vector2(66, -18), Vector2(106, -20), Vector2(144, -16)]
const LOOKS := [Vector2(-32, 42), Vector2(-88, 26), Vector2(78, 46), Vector2(126, 48)]
const PACE := 255.0              # how fast they practise
const TOLD := 330.0              # this near a drone turns heads
const RESTS := 26.0              # s one of them stands still, in turn
const AMBER := Color(1.0, 0.7, 0.25)
const CYAN := Color(0.25, 0.8, 1.0)

static func make(p: Vector2, key: String, course: Dictionary, r: RandomNumberGenerator) -> Dictionary:
	var a := {"kind": "race", "p": p, "key": key, "course": course, "play": null, "folk": [], "high": PackedFloat32Array(), "slots": SLOTS[key], "painted": false}
	a.folk.append(_one(Folk.make("engineer", 311 if key == "river" else 402), p + Vector2(-46, -4), 0.5))
	var l: Array = Kit.LOCALS[key]
	for i in range(l.size()):
		a.folk.append(_one(Folk.make(str(l[i].wear), int(l[i].seed)), p + PILOTS[i], PI * 0.5))
	for i in range(LOOKS.size()):
		a.folk.append(_one(Folk.make(["jacket", "coat", "overalls", "bomber", "dockhand"][r.randi() % 5], r.randi() % 997), p + LOOKS[i], [-0.6, -0.2, -0.7, -PI * 0.6][i]))
	return a

static func _one(who: Dictionary, p: Vector2, face: float) -> Dictionary:
	return {"who": who, "p": p, "face": face}

static func solids(a: Dictionary) -> Array:
	var p: Vector2 = a.p
	var out: Array = [Rect2(p + Vector2(-34, -10), Vector2(68, 24))]
	for q in STANDS:
		out.append(Rect2(p + q - Vector2(15, 10), Vector2(30, 20)))
	for d in a.folk:
		out.append(Rect2(d.p - Vector2(5, 4), Vector2(10, 8)))
	return out

## How high they fly at each point of the lane: so far above the ground, with every rise taken early and gently.
static func heights(a: Dictionary, lift: Callable):
	var c: Dictionary = a.course
	var n: int = c.way.size()
	var fly: float = Courses.COURSES[a.key].fly
	var top := PackedFloat32Array()
	for i in range(n):
		var h := 0.0
		for s in [-0.6, 0.0, 0.6]:
			var d: Vector2 = c.dir[i]
			h = maxf(h, float(lift.call(c.way[i] + Vector2(-d.y, d.x) * c.half * s)))
		top.append(h)
	var wide := PackedFloat32Array()
	for i in range(n):
		var h := 0.0
		for s in range(-9, 10):
			h = maxf(h, top[posmod(i + s, n)])
		wide.append(h)
	a.high.resize(n)
	for i in range(n):
		var h := 0.0
		for s in range(-9, 10):
			h += wide[posmod(i + s, n)]
		a.high[i] = h / 19.0 + fly
	a.ground = top

# ------------------------------------------------------------------ drawing

static func paint(v, slot: int, look: Dictionary):
	v.set_tint(slot, Color(str(Kit.PAINT[look.paint].col)), Color("#e9e4d8") if look.paint != "yellow" else Color("#26272c"))

## A drone of these parts. slot: its paint; rot: which way its blades stand (0 or 1); heat: how hard its lights burn.
static func drone(v, look: Dictionary, p: Vector2, a: float, z: float, order: float, slot: int, k := 1.0, rot := 0, heat := 0.0):
	var nm := "vx_rd_%s_%s_%d" % [look.body, look.rotor, rot]
	v.put(nm, p, a, k, Color(slot / 255.0, 0, 0, 1), z, order)
	v.put("vx_rd_%s_glow" % look.body, p, a, k, v.energy(Color(str(Kit.LIGHT[look.light].col)), heat), z, order + 0.02)
	var s = v.sprite(nm)
	if s != null and s.has("pack"):
		var u: float = Voxel.VOXEL * float(s.get("fine", 1.0)) * k
		v.put("vx_rd_pack_" + str(look.get("pack", "plain")), p + Vector2(float(s.pack[0]) * u, 0).rotated(a), a, k, PLAIN, z + float(s.pack[1]) * u, order + 0.01)

## The edges of the lane in view: buoys where there is water, lights in the air where there is none.
static func edges(v, a: Dictionary, view: Rect2, t: float, wet: Callable):
	var c: Dictionary = a.course
	for i in range(0, c.way.size(), 8):
		if not view.grow(140.0).has_point(c.way[i]):
			continue
		for s in [-1.0, 1.0]:
			var p := at(a, i, float(c.half) * s)
			var w: bool = wet.is_valid() and wet.call(p)
			v.put("vx_rd_buoy" if w else "vx_rd_mark", p, 0.0, 0.8, PLAIN, (float(a.ground[i]) + 1.2 * sin(t * 1.7 + i) if w else float(a.high[i]) - 14.0), p.y)

## The gates and rings in view, and what crosses the lane. next: the row of the gate to go
## for (its lights are amber), got: rings no longer there.
static func lane(v, a: Dictionary, view: Rect2, t: float, next := -1, got := {}):
	var c: Dictionary = a.course
	for j in range(c.gates.size()):
		var q: Dictionary = c.gates[j]
		var p := at(a, int(q.i), float(q.side))
		if not view.grow(110.0).has_point(p):
			continue
		var d: float = (c.dir[int(q.i)] as Vector2).angle()
		var z: float = a.high[int(q.i)] - 37.0
		for h in ["n", "s"]:
			var off := Vector2(0, -34.0 if h == "n" else 34.0).rotated(d)      # the nearer half goes over who flies through
			v.put("vx_rd_gate_%s%s" % [h, "_on" if j == next else ""], p, d, 1.0, PLAIN, z, p.y + off.y)
		v.add_light(p, z + 30.0, 120.0, AMBER if j == next else CYAN, 0.95 if j == next else 0.6)
	for j in range(c.rings.size()):
		var q: Dictionary = c.rings[j]
		var p := at(a, int(q.i), float(q.side))
		if not got.has(j) and view.grow(60.0).has_point(p):
			v.put("vx_rd_ring", p, (c.dir[int(q.i)] as Vector2).angle(), 1.0, PLAIN, a.high[int(q.i)] - 18.0 + 2.0 * sin(t * 2.4 + j), p.y)
	for q in a.things.call(t):
		if view.grow(60.0).has_point(q.p):
			v.put(q.model, q.p, (c.dir[q.i] as Vector2).angle() + PI * 0.5 * q.way, 1.0, PLAIN, a.high[q.i] - 8.0, q.p.y)

static func at(a: Dictionary, i: int, side: float) -> Vector2:
	var n: int = a.course.way.size()
	var d: Vector2 = a.course.dir[posmod(i, n)]
	return a.course.way[posmod(i, n)] + Vector2(-d.y, d.x) * side

## Where somebody at practice is: [place, which way, height], or [] while they are back on their stand.
static func practice(a: Dictionary, who: int, t: float) -> Array:
	var c: Dictionary = a.course
	var n: int = c.way.size()
	var lap: float = n * Race.STEP / PACE
	var round_ := lap * 2.0 + RESTS            # two laps, then a rest
	var u := fposmod(t + who * round_ / 3.0, round_)
	if u >= lap * 2.0:
		return []
	var x := u * PACE / Race.STEP
	var p := _line(a, x, who)
	var q := _line(a, x + 1.5, who)
	var i := int(x) % n
	return [p, (q - p).angle(), lerpf(a.high[i], a.high[(i + 1) % n], fposmod(x, 1.0)) + 1.5 * sin(t * 3.0 + who)]

## The way through the middle of every gate, more or less.
static func _line(a: Dictionary, x: float, who: int) -> Vector2:
	var c: Dictionary = a.course
	var n: int = c.way.size()
	var l: Array = c.gates
	x = fposmod(x, n)
	var j := l.size() - 1
	for k in range(l.size()):
		if float(l[k].i) > x:
			j = k - 1
			break
	var to: Dictionary = l[(j + 1) % l.size()]
	var from: Dictionary = l[j]
	var far := float(posmod(int(to.i) - int(from.i), n))
	var side := lerpf(from.side, to.side, smoothstep(0.1, 0.95, (x - float(from.i)) / far)) + (who - 1) * 7.0
	return at(a, int(x), side).lerp(at(a, int(x) + 1, side), fposmod(x, 1.0))

static func draw(v, a: Dictionary, view: Rect2, lift: Callable, t: float, wet := Callable()):
	if a.high.is_empty():
		heights(a, lift)
		var r := Race.new()
		r.course = a.course
		a.things = r.things
		a.rules = r
	var l: Array = Kit.LOCALS[a.key]
	if not a.painted:
		a.painted = true
		for i in range(3):
			paint(v, a.slots[i], l[i])
	var out: Array = []
	edges(v, a, view, t, wet)
	if a.play == null:
		lane(v, a, view, t)
	else:
		a.play.draw_things(v)
	for i in range(3):
		var q: Array = practice(a, i, t) if a.play == null else a.play.whereabouts(i)
		out.append(q)
		if a.play == null and not q.is_empty() and view.grow(80.0).has_point(q[0]):
			v.shadow("vx_rd_%s_three_0" % l[i].body, q[0], q[1], 1.0, q[0].y - 60.0, lift.call(q[0]), q[2] - lift.call(q[0]))
			drone(v, l[i], q[0], q[1], q[2], q[0].y, a.slots[i], 1.0, int(t * 24.0) % 2)
			v.add_light(q[0] - Vector2(12, 0).rotated(q[1]), q[2], 44.0, Color(str(Kit.LIGHT[l[i].light].col)), 0.9)
	if view.grow(200.0).has_point(a.p):
		_desk(v, a, lift.call(a.p), t, out, l)

static func _desk(v, a: Dictionary, z: float, t: float, out: Array, l: Array):
	var p: Vector2 = a.p
	v.put("vx_rd_desk", p, 0.0, 1.0, PLAIN, z, p.y)
	v.add_light(p + Vector2(0, 14), z + 44.0, 90.0, AMBER, 0.7)
	for i in range(3):
		var q: Vector2 = p + STANDS[i]
		v.put("vx_rd_pad", q, 0.0, 1.0, PLAIN, z, q.y - 14.0)
		if out[i].is_empty():
			drone(v, l[i], q, -PI * 0.5 + 0.3 * (i - 1), z + 4.0, q.y, a.slots[i], 1.0, 0, -0.5)
	var by := Vector2.INF            # the one that flies past nearest
	for q in out:
		if not q.is_empty() and q[0].distance_to(p) < minf(TOLD, by.distance_to(p)):
			by = q[0]
	for i in range(a.folk.size()):
		var d: Dictionary = a.folk[i]
		var what := "mind" if i == 0 else ("watch" if i > 3 else "idle")
		var see: Vector2 = by
		var arms := ""
		if i > 0 and i < 4:              # with its box in hand while the drone is out
			if out[i - 1].is_empty():
				see = p + STANDS[i - 1]
				arms = Folk.doing(d.who, "talk", t)
			else:
				arms = "slate%d" % (int(t * 3.0 + i) % 2)
				if see == Vector2.INF:
					see = out[i - 1][0]
		else:
			arms = Folk.doing(d.who, what, t)
		if see == Vector2.INF:
			see = d.p + Vector2.from_angle(d.face + Folk.glance(d.who, t)) * 60.0
		Folk.draw(v, d.who, d.p, d.face, z, d.p.y, 0.0, false, arms, "", Folk.toward(d.p, d.face, see))
