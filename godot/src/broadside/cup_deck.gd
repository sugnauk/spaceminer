extends RefCounted
## A Broadside cup on a station's deck: the round the final is played on, its
## tables, the board, the trophy, those who play and those who look on. It
## stands on the deck's roomiest square, where a festival would (never both).
## Models: art/voxel/pipeline/cup.py.

const Fest := preload("res://src/stations/festival_deck.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const People := preload("res://src/broadside/people.gd")
const Ships := preload("res://src/broadside/ships.gd")
const V := 1.5
const NONE := Color(0, 0, 0, 1)
const WARM := Color(1.0, 0.76, 0.42)
## look: "lamps" the warm one; "fleet" dark, with the match in the air over it.
const LIGHT := {"lamps": {"amb": "#5a4636", "lamp": "#ffb765", "hall": "#8a6a4c", "pool": "#ff9a3c30", "bg": "#0a0806", "lamp_k": 1.0},
	"fleet": {"amb": "#1e2a4c", "lamp": "#6f9be0", "hall": "#4a5f92", "pool": "#3c78ff28", "bg": "#04060d", "lamp_k": 0.6}}

var room
var look := "lamps"
var trophy := "vx_cup_orbit"
var c := Vector2.INF
var kept := Rect2()
var square := -1
var pieces: Array = []           # [model, p, lift, order]
var seats: Array = []            # {p, who, face}
var places: Array = []
var lights: Array = []

func _init(r, k: String):
	room = r
	look = k

static func light(rs: Dictionary, k: String) -> Dictionary:
	var out := rs.duplicate()
	for w in LIGHT[k]:
		out[w] = LIGHT[k][w] if w == "lamp_k" else "#" + Color(str(rs[w])).lerp(Color(str(LIGHT[k][w])), 0.85).to_html()
	return out

func claim(i: int):
	square = i
	if i < 0:
		return
	var s: Array = room.plan.squares[i]
	c = room.at(0, s[0] + s[2] * 0.5, s[1] + s[3] * 0.5)
	room.solids.append(Rect2(c - Vector2(84, 74), Vector2(168, 112)))
	kept = Rect2(c - Vector2(250, 180), Vector2(500, 340))
	room.doorways.append(kept)

func _strips(nm: String, n: int, p: Vector2, lift: float, order: float):
	var s = room.vox.sprite(nm + "_0")
	if s == null:
		return
	var w: float = (float(s.w) - 2.0 * float(s.pad) - 2.0) * 0.5 * V
	for i in range(n):
		pieces.append(["%s_%d" % [nm, i], p + Vector2((i - (n - 1) * 0.5) * w, 0), lift, order])

func build():
	if c == Vector2.INF:
		return
	room.doorways.erase(kept)
	var z: float = room.floor_z(c)
	_strips("vx_cup_dais", 3, c, z, c.y - 110.0)
	_strips("vx_cup_board", 3, c + Vector2(0, -88), z, c.y - 88.0)
	pieces.append(["vx_cup_plinth", c + Vector2(0, -44), z + 6.0, c.y - 44.0])
	pieces.append([trophy, c + Vector2(0, -44), z + 6.0 + 19.0 * V, c.y - 43.8])
	_table(c + Vector2(0, 14), z + 6.0, ["mother", "halloran"])
	for s in [[-1.0, ["oda", "tamsin"]], [1.0, ["sable", "scan"]]]:      # the round's other tables, where there is room
		for o in [Vector2(146, 10), Vector2(136, 44), Vector2(120, 78), Vector2(146, -30), Vector2(96, 104), Vector2(168, 60)]:
			var p := c + Vector2(o.x * s[0], o.y)
			if [Vector2(-36, 0), Vector2(36, 0), Vector2(0, -20), Vector2(0, 24), Vector2.ZERO].any(func(q): return room.blocked(p + q, 7.0)):
				continue
			_table(p, z, s[1])
			lights.append([p + Vector2(0, 14), 46.0, 100.0, WARM, 0.7])
			room.glow(p + Vector2(0, 6), 80.0, Color(WARM, 0.24))
			break
	for i in range(44):               # they stand round it and look on
		var a := (i + 0.5) * TAU / 44.0
		var p := c + Vector2(cos(a) * (112.0 + 15.0 * (i % 3)), sin(a) * (70.0 + 13.0 * (i % 3)))
		if sin(a) < -0.2 or absf(p.x - c.x) < 22.0:
			continue
		if not room.blocked(p, 6.0):
			places.append(p)
			room.add_spot("watch", p, (c - p).angle(), 0)
	for s in [-1.0, 1.0]:
		var a := c + Vector2(s * 42.0, 124.0)      # the way in, between two strings of cards
		var e := a + Vector2(s * 165.0, 0.0)
		if not room.blocked(a, 5.0) and not room.blocked(e, 5.0):
			pieces.append(["vx_cup_string", (a + e) * 0.5, z + 32.0, a.y])
			for p in [a, e]:
				pieces.append(["vx_cup_post", p, z, p.y + 0.1])
				room.solids.append(Rect2(p - Vector2(5, 4), Vector2(10, 8)))
		lights.append([c + Vector2(s * 64.0, -70), 60.0, 120.0, WARM, 0.7])
	lights.append([c + Vector2(0, -20), 74.0, 150.0, WARM, 1.0 if look == "lamps" else 0.5])
	room.glow(c + Vector2(0, 10), 170.0, Color(WARM, 0.2) if look == "lamps" else Color(0.3, 0.6, 1.0, 0.16))

func _table(p: Vector2, z: float, who: Array):
	pieces.append(["vx_decor_cards", p, z, p.y])
	room.solids.append(Rect2(p - Vector2(44, 10), Vector2(88, 20)))
	for i in range(2):
		seats.append({"p": p + Vector2(-17.0 if i == 0 else 17.0, 1.0), "z": z, "face": 0.0 if i == 0 else PI, "who": Folk.make(str(People.who(who[i]).folk), 7 + str(who[i]).hash() % 50)})

func gather(crowd):
	var n := 0
	for p in crowd.npcs:
		if n < places.size() and not p.has("day"):
			crowd.settle_in(p, places[(n * 7) % places.size()] if places.size() % 7 != 0 else places[n])
			n += 1

func draw(v):
	if c == Vector2.INF or not room.visible_at(c, 320.0, 220.0):
		return
	var t: float = room.t
	for q in pieces:
		v.put(q[0], q[1], 0.0, 1.0, NONE, q[2], q[3])
	for s in seats:
		Folk.draw(v, s.who, s.p, s.face + 0.05 * sin(t * 0.9 + s.p.x), float(s.z) + 5.0, s.p.y + 0.6, 0.0, false, "", "sit")
	for l in lights:
		if v.lights.size() < 11:
			v.add_light(l[0], l[1], l[2], l[3], l[4])
	if look == "fleet":
		_fleet(v, t)

## The ships of the final, in light, large enough for the whole deck to follow it.
func _fleet(v, t: float):
	var z: float = room.floor_z(c) + 44.0
	var l := [["ghostrunner", "talon", "concord.frigate", "seeker"], ["rust.frigate", "dragline", "vharr.fighter", "culverin"]]
	for s in range(2):
		for i in range(4):
			var m := str(Ships.card(str(l[s][i])).model)
			var size: Vector2 = v.size_of(m)
			var k := 38.0 / maxf(1.0, maxf(size.x, size.y))
			var p := c + Vector2((-1.0 if s == 0 else 1.0) * (34.0 + 26.0 * (i % 2)) + 2.0 * sin(t * 0.7 + i), 2.0 + i * 17.0)
			v.put(m, p, 0.0 if s == 0 else PI, k, v.energy(Color(0.35, 0.95, 1.0) if s == 0 else Color(1.0, 0.62, 0.3), 0.0, 0.0), z + 3.0 * sin(t * 1.3 + i * 1.7), c.y + 200.0 + p.y * 0.01)
	v.add_light(c + Vector2(-46, 0), z, 150.0, Color(0.3, 0.8, 1.0), 0.8)
	v.add_light(c + Vector2(46, 0), z, 150.0, Color(1.0, 0.55, 0.25), 0.8)
