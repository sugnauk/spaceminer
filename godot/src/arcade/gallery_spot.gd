extends RefCounted
## A shooting gallery where it stands: a stall in a city (spots.gd kind "stall") or cans on
## a fence at an outpost ("cans"), with whoever looks after it and somebody looking on.
## While you play (gallery_table.gd, `a.play`) the same targets and people belong to that.
##
## a: {p, look: which sign or fence, game: gallery.gd Stall or Cans, folk: [who keeps it, who looks on]}
## Models: art/voxel/pipeline/gallery.py.

const Rules := preload("res://src/arcade/gallery.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Walks := preload("res://src/arcade/darts_spot.gd")      # send(), walk()
const U := 0.75                  # world units a voxel
const TINT := Color(0, 0, 0, 1)
const LINE := Vector2(0, 46)     # where you stand
const LOOK := {"city_prime": 1, "city_grindstone": 0, "city_slagfall": 3, "city_smeltmoor": 2,      # gallery.py: the sign
	"outpost_hoarfrost": 0, "outpost_redmarch": 0, "outpost_ashfall": 1, "outpost_pithead": 1, "outpost_wakefall": 1}      # or the fence
const NEON := [Color(1.0, 0.35, 0.7), Color(0.35, 0.9, 1.0), Color(1.0, 0.72, 0.3), Color(1.0, 0.36, 0.32)]
const KEEP := {"stall": Vector2(-60, 14), "cans": Vector2(-62, 6)}
const BY := {"stall": Vector2(29, 45), "cans": Vector2(56, 34)}
const CRATE := Vector2(-50, -4)

static func is_one(kind: String) -> bool:
	return kind in ["stall", "cans"]

static func make(kind: String, p: Vector2, place: String, r: RandomNumberGenerator) -> Dictionary:
	var a := {"kind": kind, "p": p, "look": int(LOOK.get(place, r.randi() % (2 if kind == "cans" else 4))), "play": null, "folk": [], "game": null}
	var who: Array = ["dockhand", "engineer", "overalls"] if kind == "cans" else ["bomber", "jacket", "coat"]
	a.folk.append(_one(Folk.make(who[r.randi() % 3], r.randi() % 997), p + KEEP[kind], PI * 0.35))
	var by: String = ["jacket", "pilot", "racer", "coat"][r.randi() % 4]
	if kind == "stall":              # a customer, who shoots until you do
		a.folk.append(_one(Folk.armed(by, r.randi() % 997), p + BY.stall, -PI * 0.5))
		a.next = 1.5
	else:
		a.folk.append(_one(Folk.make(by, r.randi() % 997), p + BY.cans, -PI * 0.7))
	fresh(a)
	return a

static func _one(who: Dictionary, p: Vector2, face: float) -> Dictionary:
	return {"who": who, "p": p, "face": face, "walk": 0.0, "moving": false, "path": []}

## As it is while nobody shoots.
static func fresh(a: Dictionary):
	if a.kind == "cans":
		a.game = Rules.Cans.new()
		a.game.set_up()
	else:
		a.game = Rules.Stall.new(hash(a.p))

## What nobody can walk through, the way from you to the targets with it.
static func solids(a: Dictionary) -> Array:
	var p: Vector2 = a.p
	var out: Array = []
	if a.kind == "stall":
		out.append(Rect2(p + Vector2(-49, -28), Vector2(98, 56)))
	else:
		out.append(Rect2(p + Vector2(-46, -3), Vector2(92, 6)))
		out.append(Rect2(p + Vector2(-50, -30), Vector2(100, 14)))
		out.append(Rect2(p + CRATE - Vector2(10, 7), Vector2(20, 14)))
	out.append(Rect2(p + Vector2(-13, 0), Vector2(26, LINE.y - 8.0)))
	for d in a.folk:
		out.append(Rect2(d.p - Vector2(5, 4), Vector2(10, 8)))
	return out

## Room for all of it, no shop hidden behind it and nothing tall in front.
static func fits(p: Vector2, free: Callable, flat: Callable, kind := "stall") -> bool:
	for y in range(-2, 8 if kind == "cans" else 7):
		for x in range(-4, 5):
			var q := p + Vector2(x * 18.0, y * 17.0)
			if not flat.call(q) or not free.call(q, 9.0 if y < 5 else 5.0):
				return false
	return kind == "cans" or [-120.0, -96.0, -72.0, -50.0].all(func(y): return [-40.0, 0.0, 40.0].all(func(x): return free.call(p + Vector2(x, y), 4.0)))

static func at(a: Dictionary, q: Vector3) -> Vector2:
	return a.p + Vector2(q.x, -q.y) * U

static func draw(v, a: Dictionary, z: float, t: float):
	var p: Vector2 = a.p
	if a.kind == "stall":
		_stall(v, a, z, t)
	else:
		v.put("vx_sg_fence_%d" % a.look, p, 0.0, 1.0, TINT, z, p.y)
		v.put("vx_sg_crate", p + CRATE, 0.0, 1.0, TINT, z, p.y + CRATE.y)
		for c in a.game.cans:
			var k := posmod(roundi(float(c.turn) / (PI * 0.25)), 4)
			var up: float = c.z - (2.4 if k > 0 else 0.0)
			v.put("vx_sg_can_%d_%d" % [c.c, k], at(a, Vector3(c.x, c.y, 0)), 0.0, 1.0, TINT, z + maxf(0.0, up) * U, p.y + (0.3 if c.y < 3.0 or c.z > Rules.Cans.RAIL else -5.0))
	for i in range(a.folk.size()):
		var d: Dictionary = a.folk[i]
		var arms := "" if d.moving else Folk.doing(d.who, "mind" if i == 0 and a.kind == "stall" else "watch", t)
		if i == 0 and a.play != null and a.play.phase == "set":
			arms = "reach0"
		var who: Dictionary = d.who
		if who.has("gun"):
			if a.play == null:
				arms = ""
			else:                        # they put it down and watch
				who = who.duplicate()
				who.erase("gun")
		Folk.draw(v, who, d.p, d.face, z, d.p.y, d.walk, d.moving, arms, "", 0.0 if d.moving else Folk.toward(d.p, d.face, p + LINE if a.play != null and int(t / 4.0 + i) % 2 == 0 else p))

static func _stall(v, a: Dictionary, z: float, t: float):
	var p: Vector2 = a.p
	if a.play == null:
		_customer(v, a, z, t)
	v.put("vx_sg_back", p, 0.0, 1.0, TINT, z, p.y - 27.0)
	v.put("vx_sg_sign_%d" % a.look, p + Vector2(0, -25), 0.0, 1.0, TINT, z + 59.0, p.y - 26.5)
	for e in a.game.targets():
		var q: Vector3 = e.p
		v.put("vx_sg_" + str(e.kind), at(a, q), float(e.yaw), 1.0, TINT, z + (q.z - Rules.Stall.STICK) * U, p.y - q.y * U)
	v.put("vx_sg_front", p, 0.0, 1.0, TINT, z, p.y + 24.0)
	if a.play == null:
		v.put("vx_sg_rifle", p + Vector2(4, 21.5), 0.12, 1.0, TINT, z + 15.6, p.y + 24.2)
	v.add_light(p + Vector2(0, 8), z + 56.0, 100.0, Color(1.0, 0.86, 0.62), 0.85)
	v.add_light(p + Vector2(0, -10), z + 74.0, 90.0, NEON[a.look], 0.7 + 0.05 * sin(t * 9.0) * sin(t * 2.1))

## Somebody else's game: a shot now and then, and most of them hit.
static func _customer(v, a: Dictionary, z: float, t: float):
	a.game.t = t
	if absf(float(a.next) - t) > 9.0:
		a.next = t + 1.0
	if t > float(a.next):
		var l: Array = a.game.targets().filter(func(e): return e.up and e.kind != "friend" and absf(e.p.x) < 40.0)
		var d := hash([a.p, int(t * 10.0)])
		a.next = t + 0.7 + float(posmod(d, 17)) * 0.1
		if not l.is_empty() and posmod(d, 5) > 0:
			var e: Dictionary = l[posmod(d, l.size())]
			a.game.down[e.id] = [e.lap, t]
			a.folk[1].face = (at(a, e.p) - (a.folk[1].p as Vector2)).angle()
			a.flash = t
	if t - float(a.get("flash", -9.0)) < 0.06:
		v.add_light(a.folk[1].p + Vector2(0, -14), z + 24.0, 40.0, Color(1.0, 0.8, 0.5), 1.0)
