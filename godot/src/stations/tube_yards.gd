extends RefCounted
## The streets among the houses by the tube (tube_deck.gd), which you see from
## the train: paving, lamps and green, the small places people use between the
## houses (a cafe, washing lines, a garden, a stall, a green, a yard to mend
## things in), and a few people in them. Where it all is comes from the plan
## (tube_plans.gd "yards", "street", "road", "walks"). Nobody can walk there, so
## its people are drawn by the clock and are not in the crowd.

const Folk := preload("res://src/onfoot/folk.gd")
const Routines := preload("res://src/stations/routines.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const FLOOR := {"cafe": "tile", "washing": "stone", "garden": "stone", "stall": "tile", "green": "stone", "work": "decking"}
const PACE := 24.0              # how fast they stroll
const REST := 5.0               # and how long they stand at the end of it
const NEAR := Vector2(760, 520) # who is drawn, from the middle of the screen

var room
var T := 24.0
var folk: Array = []            # {who, p, face, act, legs}, and {to} for who walks

func _init(r):
	room = r
	T = r.T

func build():
	for q in room.plan.road:
		for i in range(int(q[2])):
			for j in range(2):
				_tile("tile", q[0] + i, q[1] + j)
	for q in room.plan.street:
		var p: Vector2 = room.at(0, q[0], q[1])
		_put(["vx_ob_lamppost", "vx_fl_tub", "vx_fl_birch", "vx_decor_tree_small", "vx_city_bench"][int(q[2])], p)
		if int(q[2]) == 0:
			room.lamp(p + Vector2(0, 14))
		elif int(q[2]) == 4 and int(q[0]) % 2 == 0:
			_who("town", p + Vector2(6, 1), PI * 0.5, "sit", int(q[0]) * 11 + int(q[1]), "sit")
	for q in room.plan.yards:
		for y in range(int(q[4])):
			for x in range(int(q[3])):
				_tile(FLOOR[q[0]], q[1] + x, q[2] + y)
		var foot: Vector2 = room.at(0, q[1] + q[3] * 0.5, q[2] + q[4])       # the middle of its street side
		room.lamp(foot - Vector2(0, 50))
		call("_" + str(q[0]), foot, q[3] * T * 0.5, folk.size() * 31 + int(q[1]))
	for q in room.plan.walks:
		var a: Vector2 = room.at(0, q[0], q[2] - 0.7)
		_who("town", a, 0.0, "", int(q[0]) * 7 + int(q[2]) * 13)
		folk[-1]["to"] = room.at(0, q[1], q[2] - 0.7)

## Slabs the size of the path's own; here and there something grows between them.
static func ground(x: int, y: int) -> String:
	var k := Vary.cell_hash(x, y, 8) % 40
	return "vx_rf_pave" + ("_v2" if k == 0 else "_v3" if k < 4 else "")

func _tile(kind: String, x: int, y: int):
	room.add_static("vx_sd_floor_" + kind + ("_v2" if posmod(x * 7 + y * 5, 3) == 0 else ""), room.at(0, x + 0.5, y + 0.5), room.HALL_SLOT, 0.0, 0.0, -9700.0 + y * T)

func _put(nm: String, p: Vector2, ang := 0.0, slot := -1):
	room.add_prop(nm, p, room.HALL_SLOT if slot < 0 else slot, ang, Vector2.ZERO, 0.0)

func _who(job: String, p: Vector2, face: float, act: String, seed_: int, legs := ""):
	folk.append({"who": Folk.child(seed_, seed_ % 3) if job == "kid" else Folk.make(job, seed_), "p": p, "face": face, "act": act, "legs": legs})

# ------------------------------------------------------------------ places

## Tables under a string of lamps, before a counter.
func _cafe(p: Vector2, half: float, k: int):
	_put("vx_cd_stall", p + Vector2(-half + 42, -74))
	_put("vx_ob_lampstring", p + Vector2(18, -92))
	for i in range(3):
		var q := p + Vector2([-52, 2, 54][i], [-22, -36, -20][i])
		_put("vx_decor_table_round", q)
		for s in [-1.0, 1.0]:
			_put("vx_decor_chair_cafe", q + Vector2(s * 15.0, 0), 0.0 if s < 0.0 else PI)
			if (k + i * 2 + int(s)) % 3 != 0:
				_who("town", q + Vector2(s * 14.0, 0.5), 0.0 if s < 0.0 else PI, "eat", k + i * 5 + int(s), "sit")
	_who("chef", p + Vector2(half - 22, -58), PI * 0.5, "watch", k)

func _washing(p: Vector2, half: float, k: int):
	_put("vx_ob_clothline_%d" % (k % 2), p + Vector2(-4, -88))
	_put("vx_ob_clothline_%d" % ((k + 1) % 2), p + Vector2(6, -38))
	_put("vx_fl_tub", p + Vector2(-half + 16, -14))
	_who("town", p + Vector2(20, -24), -PI * 0.5, "work", k)

## Beds in rows, and whoever minds them.
func _garden(p: Vector2, half: float, k: int):
	for y in [-92, -56, -20]:
		for x in [-0.5, 0.5]:
			_put("vx_int_dp_trough", p + Vector2(x * half * 1.02, y))
	_put("vx_decor_tree_small", p + Vector2(half - 10, -104))
	_who("overalls", p + Vector2(-26, -38), -PI * 0.5, "work", k)
	if k % 2:
		_who("town", p + Vector2(22, -40), PI * 0.8, "talk", k + 1)

func _stall(p: Vector2, half: float, k: int):
	_put("vx_city_stall", p + Vector2(-34, -60), 0.0, room.ZONE_SLOT + k % 6)
	_put("vx_city_foodcart", p + Vector2(36, -66), 0.0, room.ZONE_SLOT + (k + 2) % 6)
	_put("vx_cd_trolley", p + Vector2(half - 16, -20))
	_who("vendor", p + Vector2(-2, -58), PI * 0.5, "serve", k)
	_who("town", p + Vector2(-38, -30), -PI * 0.5, "browse", k + 1)
	_who("town", p + Vector2(34, -34), -PI * 0.5, "queue", k + 2)

## A tree to sit under.
func _green(p: Vector2, _half: float, k: int):
	_put("vx_decor_tree_big", p + Vector2(0, -78))
	_put("vx_city_bench", p + Vector2(-42, -24))
	_put("vx_fl_tub", p + Vector2(54, -92))
	_who("town", p + Vector2(-48, -23), PI * 0.5, "sit", k, "sit")
	if k % 3:
		_who("town", p + Vector2(-34, -23), PI * 0.5, "sit", k + 1, "sit")
	for i in range(2):
		_who("kid", p + Vector2(30 + i * 20, -22), PI * i, "talk", k + i)

func _work(p: Vector2, half: float, k: int):
	_put("vx_ob_barrels_0", p + Vector2(-half + 36, -86))
	_put("vx_ob_barrow_0", p + Vector2(half - 32, -28))
	_put("vx_cd_trolley", p + Vector2(half - 28, -90))
	_who("engineer", p + Vector2(4, -56), -PI * 0.2, "work", k)
	_who("dockhand", p + Vector2(-34, -30), 0.0, "talk", k + 1)

# ------------------------------------------------------------------- drawing

func draw(v):
	var t: float = room.t
	var late: bool = room.day != null and Routines.night(room.day.hour()) > 0.5
	for i in range(folk.size()):
		var n: Dictionary = folk[i]
		if late and i % 3:                  # most are in bed
			continue
		var p: Vector2 = n.p
		if absf(p.y - room.cam.y) > NEAR.y or absf(p.x - room.cam.x) > NEAR.x and not n.has("to"):
			continue
		var face: float = n.face
		var gone := 0.0
		var going := false
		if n.has("to"):
			var L: float = (n.to as Vector2).distance_to(p)
			var leg := L / PACE + REST
			var u := fmod(t + float(n.who.seed % 997), leg * 2.0)
			var back := u >= leg
			gone = minf(fmod(u, leg) * PACE, L)
			going = gone < L
			p = (n.to as Vector2).move_toward(p, gone) if back else p.move_toward(n.to, gone)
			face = (PI if back else 0.0) if going else PI * 0.5
			if absf(p.x - room.cam.x) > NEAR.x:
				continue
		Folk.draw(v, n.who, p, face, 0.0, p.y, gone, going, "" if going else Folk.doing(n.who, str(n.act) if n.act != "" else "idle", t), n.legs, 0.0 if going else Folk.glance(n.who, t))
