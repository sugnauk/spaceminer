extends "res://src/stations/deck_room.gd"
## Aboard a station of the old freight line you have opened again
## (galaxy/line_yards.gd): one deck in the shape seen from outside
## (line_plans.gd). Robots do the work and one person runs it, at a desk of
## their own. Models: art/voxel/pipeline/line_decks.py.

const Plans := preload("res://src/stations/line_plans.gd")
const Cast := preload("res://src/onfoot/cast.gd")
const Bots := preload("res://src/stations/service_bots.gd")
const Desk := preload("res://src/stations/line_desk.gd")
const LineItems := preload("res://src/stations/line_items.gd")
const PARK := 150.0
const PACE := 34.0              # units a second a robot goes on its round
const DESK_R := 210.0           # whoever runs it speaks when you come this near

const LOOK := {"works": {"bg": "#04060c", "amb": "#2c303c", "lamp": "#ffe2b8", "lamp_k": 0.7, "pool": "#ffd9a01c", "hall": "#4a505c", "sun": 0.42, "grain": 0.1,
	"crowd": {"plate": "brace", "guard": 0.0, "crew": 0.7, "helmet": 0.2, "bot": 0.2, "size": 1.0, "oruun": 0.06}},
	"trade": {"bg": "#04060c", "amb": "#30333c", "lamp": "#ffe2b8", "lamp_k": 0.7, "pool": "#ffd9a01c", "hall": "#4e525c", "sun": 0.42, "grain": 0.1,
	"crowd": {"plate": "brace", "guard": 0.0, "crew": 0.6, "helmet": 0.2, "bot": 0.25, "size": 1.0, "oruun": 0.1}},
	"gate": {"bg": "#04060c", "amb": "#30343e", "lamp": "#ffe2b8", "lamp_k": 0.7, "pool": "#ffd9a01c", "hall": "#525862", "sun": 0.42, "grain": 0.08,
	"crowd": {"plate": "brace", "guard": 0.0, "crew": 0.6, "helmet": 0.15, "bot": 0.2, "size": 1.0, "oruun": 0.12}}}
## Who is behind the desk (cast.gd), and what they say when you come in.
const RUNS := {"works": {"who": "lund", "desk": "The yard office",
	"hi": ["The kettle's on. What's broken?", "Yours again! I never let anybody else touch it."]},
	"trade": {"who": "penrose", "desk": "The counting house",
	"hi": ["Good morning. Ore on the left, complaints on the right. There is nobody on the right.", "Your account, pilot. It is up to date. It always was."]},
	"gate": {"who": "sloane", "desk": "The surgeon's desk",
	"hi": ["Sit. No, not there, that's sterile. Where does it hurt?", "It's only you today. Good. I hate a queue."]}}

var line := "works"
var pads: Array = []
var boss := Vector2.INF
var greeted := false
var hot: Node2D
var big: Array = []             # [model, p, order]: wider than a baked chunk's margin

func make_items():
	return LineItems.new(g)

func pick_region(o: Dictionary, args: Array):
	line = str(o.get("line", "works"))
	items.line = line
	super(o, args)
	rs = rs.duplicate()
	rs.merge(LOOK[line], true)
	rs["sub"] = str(o.get("sub", ""))
	lamp_col = Color(str(rs.lamp))
	lamp_k = float(rs.lamp_k)
	pool_col = Color(str(rs.pool))

func make_plan() -> Dictionary:
	var p: Dictionary = Plans.plan(line)
	if g != null and g.line.way(line) == 1:
		p.floors[0].crowd = 0           # yours alone: only its robots
	return p

func setup(game, o := {}):
	super(game, o)
	hot = Node2D.new()
	hot.draw.connect(_draw_hot)
	world.add_child(hot)

func floor_name(f: int) -> String:
	return str(FLOORS[f].name)

func adverts() -> bool:
	return false

func lw(nm: String) -> String:
	return "vx_lw_" + nm

func draw_statics_chunk(v, f: int, r: Rect2, pool_ := false):
	super(v, f, r, pool_)
	for q in big:
		if r.grow(130.0).has_point(q[1]):
			v.put(q[0], q[1], 0.0, 1.0, tint(HALL_SLOT), base_z(q[1]) + 0.5, q[2])

# ----------------------------------------------------------------- dressing

func furnish(f: int):
	for m in deck.marks:
		_place(str(m[0]), at(f, m[1], m[2]))
	for l in deck.lights:
		glow(at(f, l[0], l[1]), float(l[3]) * 0.75, Color(Color(str(l[4])), 0.3 if str(l[4]) == Plans.FIRE else 0.1))
	for l in deck.lamps:
		lamp(at(f, l[0], l[1]))
	for q in deck.ships:                  # what they lie on is as long as they are
		solids.append(Rect2(at(f, q[1], q[2]) - Vector2(float(q[5]), 40), Vector2(float(q[5]) * 2.0, 80)))

func _watch(p: Vector2, d: Vector2):
	add_spot("watch", p + d, (-d).angle(), 1)

## Something round to walk round.
func _round(p: Vector2, r: Vector2):
	for i in range(13):
		var y := (i - 6) / 6.5
		var w := sqrt(1.0 - y * y) * r.x
		solids.append(Rect2(p + Vector2(-w, y * r.y - r.y / 13.0), Vector2(w * 2.0, r.y / 6.5)))

func _place(kind: String, p: Vector2):
	match kind:
		"forge":
			big.append([lw("forge"), p, -8000.0])
			for i in range(13):
				var y := -84.0 + i * 14.0
				var w := sqrt(maxf(0.0, 1.0 - pow(y / 98.0, 2.0))) * 110.0
				solids.append(Rect2(p + Vector2(-w, y - 7.0), Vector2(w * 2.0, 14.0)))
			for i in range(5):
				_watch(p, Vector2.from_angle(0.3 + i * 0.6) * Vector2(132, 118))
		"heap":
			big.append([lw("heap"), p, -7000.0])       # over the raised floor
			_round(p, Vector2(127, 116))
			for i in range(5):
				_watch(p, Vector2.from_angle(0.3 + i * 0.6) * Vector2(146, 132))
		"silo_iron", "silo_ice", "silo_gold", "silo_coal":
			add_prop(lw(kind), p, HALL_SLOT, 0.0, Vector2.ZERO)
			_round(p, Vector2(59, 56))
			_watch(p, Vector2(20, 72))
		"ear":
			big.append([lw("ear"), p, -7000.0])
			_round(p, Vector2(74, 70))
			for i in range(6):
				_watch(p, Vector2.from_angle(0.2 + i * 0.55) * Vector2(92, 88))
		"lens":
			big.append([lw("lens"), p, -7000.0])
			_round(p, Vector2(56, 53))
			for i in range(3):
				_watch(p, Vector2.from_angle(1.0 + i * 0.57) * Vector2(74, 72))
		"surgery":
			add_prop(lw("surgery"), p, HALL_SLOT, 0.0, Vector2(138, 60))
		"sickbed", "sickbed_2":
			add_prop(lw(kind), p, HALL_SLOT, 0.0, Vector2(54, 92))
		"belt":
			add_prop(lw("belt"), p, HALL_SLOT, 0.0, Vector2(196, 34))
		"crane":
			add_prop(lw("crane_n"), p + Vector2(0, -124), HALL_SLOT, 0.0, Vector2(60, 22), 0.5)
			add_prop(lw("crane"), p, HALL_SLOT, 0.0, Vector2.ZERO, 0.5, p.y + 125.0)
			solids.append(Rect2(p + Vector2(-30, 113), Vector2(60, 22)))
		"rib":
			add_prop(lw("rib"), p, HALL_SLOT, 0.0, Vector2(54, 30), 0.5)
		"pad":
			big.append(["vx_ld_pad", p, -8000.0])
			pads.append(p)
			solids.append(Rect2(p - Vector2(66, 34), Vector2(132, 68)))
		"cradle":
			add_static(lw("cradle"), p, HALL_SLOT, 0.0, 0.5, p.y - 60.0)
		"plates_0", "plates_1":
			add_prop("vx_ld_" + kind, p, HALL_SLOT, 0.0, Vector2(132, 34))
		"rollers", "press", "lathe", "tools", "board", "board_2", "board_3", "medwall", "reels", "stretcher", "engine", "lockers", "wagon", "scales", "spout", "ledgers":
			var sz: Vector2 = {"rollers": Vector2(218, 62), "press": Vector2(84, 46), "lathe": Vector2(150, 34), "tools": Vector2(156, 18), "board": Vector2(180, 12), "board_2": Vector2(180, 12), "board_3": Vector2(180, 12), "medwall": Vector2(162, 20), "reels": Vector2(124, 26), "stretcher": Vector2(92, 30), "wagon": Vector2(126, 62), "ledgers": Vector2(90, 18), "scales": Vector2(134, 38), "spout": Vector2(60, 34), "engine": Vector2(126, 52), "lockers": Vector2(134, 22)}[kind]
			if kind == "spout":            # its mast stands at the back of it, over the gallery's edge
				add_prop(lw(kind), p, HALL_SLOT, 0.0, Vector2.ZERO)
				solids.append(Rect2(p + Vector2(-30, -62), Vector2(60, 36)))
			else:                          # the board has a lamp lit for every station open
				var lit: int = g.line.opened().size() if g != null and kind.begins_with("board") else 1
				add_prop(lw("board_%d" % lit if lit > 1 else kind), p, HALL_SLOT, 0.0, sz)
			if kind in ["press", "lathe", "engine", "board", "board_2", "board_3", "wagon", "reels"]:
				_watch(p, Vector2(-14, sz.y * 0.5 + 14.0))
		"crates":
			add_prop(["vx_int_crate_2x2", "vx_int_crates", "vx_int_cargo_box"][int(p.x) % 3], p, HALL_SLOT, 0.0, Vector2(32, 24))
		"loader":
			add_prop("vx_int_loader_bot", p, HALL_SLOT, 0.0, Vector2(20, 16))
		"seats":
			add_prop("vx_md_rust_table", p, HALL_SLOT, 0.0, Vector2(30, 14))
			for s in [-1.0, 1.0]:
				add_spot("sit", p + Vector2(s * 11.0, 1.0), 0.0 if s < 0 else PI, 1)
		"desk", "counter", "surgeon":
			boss = p + Vector2(0, -40)
			add_prop(lw(kind), p, HALL_SLOT, 0.0, Vector2(120, 38) if kind == "desk" else Vector2(120, 42))
			solids.append(Rect2(boss - Vector2(9, 7), Vector2(18, 14)))
			add_display(p + Vector2(0, 30), {"kind": "yard", "key": ""}, 0, "none", 0.0, 0.0, false, Vector2.ZERO)

func map_pois(f: int) -> Array:
	var out: Array = []
	for m in deck.marks:
		var nm: String = {"forge": "The forge", "desk": str(RUNS[line].desk), "board": "The line's board", "board_2": "The line's board", "board_3": "The line's board", "counter": str(RUNS[line].desk), "surgeon": str(RUNS[line].desk), "surgery": "The operating table", "ear": "The listening table", "lens": "The harbour light", "heap": "The stockpile"}.get(str(m[0]), "")
		if nm != "":
			out.append({"p": at(f, m[1], m[2]) + Vector2(0, 1.5 * T), "kind": "desk" if m[0] in ["desk", "counter", "surgeon"] else "service", "name": nm, "minor": not m[0] in ["desk", "counter", "surgeon"]})
	return out

# ------------------------------------------------------------------- moving

func _process(dt: float):
	super(dt)
	if g == null or crowd == null:
		return
	if not greeted and boss != Vector2.INF and player.p.distance_to(boss) < DESK_R:
		greeted = true
		g.comms.say(str(g.line.STATIONS[line].runs), str(g.line.STATIONS[line].name).to_upper(), str(RUNS[line].hi[maxi(0, g.line.way(line))]), g.yards.COL)
	if hot != null:
		hot.queue_redraw()

func burning(i: int) -> bool:
	return fmod(t * 0.21 + i * 0.37, 1.0) < 0.62

func draw_more(v):
	for i in range(deck.lights.size()):
		var l: Array = deck.lights[i]
		var p := at(0, l[0], l[1])
		if visible_at(p, float(l[3])):
			var k := 0.88 + 0.12 * sin(t * 2.3 + i) * sin(t * 1.1) if str(l[4]) == Plans.FIRE else 1.0
			v.add_light(p, base_z(p) + float(l[2]), float(l[3]), Color(str(l[4])), float(l[5]) * k)
	for q in deck.ships:
		var p := at(0, q[1], q[2])
		if visible_at(p, 240.0):
			v.put(str(q[0]), p, float(q[3]), 1.0, v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF), float(q[4]), p.y + 30.0)
	for p in pads:
		if visible_at(p, 160.0):
			var m := "vx_ship_" + str(g.db.hull(int(g.S.hull_id)).key)
			var s = v.sprite(m)
			if s != null:
				v.put(m, p, PI, minf(1.0, PARK / (Voxel.dims(s).x * V)), v.engines(Color(0, 0, 0, 1), v.ENGINES_IDLE), 10.0, (p as Vector2).y + 30.0)
	for i in range(deck.robots.size()):
		_robot(v, deck.robots[i], i)
	for i in range(deck.sparks.size()):
		var q: Array = deck.sparks[i]
		var p := at(0, q[0], q[1])
		if burning(i) and visible_at(p, 140.0):
			v.add_light(p, float(q[2]) + 8.0, 120.0, Color("#bfe0ff"), 1.5 * (0.6 + 0.4 * sin(t * 47.0 + i * 5.0) * sin(t * 31.0)))
	if boss != Vector2.INF and visible_at(boss, 60.0):
		Cast.meet(v, str(RUNS[line].who), boss, base_z(boss), boss.y + 0.2, player.p, t)

## At its bench, or back and forth between two places, giving way to you.
func _robot(v, q: Array, i: int):
	var p := at(0, q[1], q[2])
	if q.size() == 4:
		if visible_at(p, 60.0):
			Bots.draw_npc(v, {"p": p, "bot": q[0], "face": q[3], "t": i * 0.7, "busy": true}, player.p, t, base_z(p))
		return
	var b := at(0, q[3], q[4])
	var way := absf(b.x - p.x) + absf(b.y - p.y)
	var u := fposmod(t * PACE + i * 260.0, way * 2.0)
	var back := u > way
	var s := way * 2.0 - u if back else u
	var along := minf(s, absf(b.y - p.y))           # first across, then along
	var here := p + Vector2(0.0, along * signf(b.y - p.y))
	var dir := Vector2(0.0, signf(b.y - p.y))
	if s >= absf(b.y - p.y):
		here = Vector2(p.x + (s - absf(b.y - p.y)) * signf(b.x - p.x), b.y)
		dir = Vector2(signf(b.x - p.x), 0.0)
	if visible_at(here, 60.0):
		var face := (-dir if back else dir).angle()
		Bots.draw(v, str(q[0]), here, face, face + 0.5 * sin(t * 0.8 + i), t, base_z(here), here.y + 0.1, false, i * 2.1)

## The air over the forge, and what the welders throw off.
func _draw_hot():
	if g.get("vworld") == null:
		return
	var tx: Texture2D = g.vworld.disc_soft()
	var vt: float = vox.view_tan
	for m in deck.marks:
		if m[0] != "forge" or not visible_at(at(0, m[1], m[2]), 240.0):
			continue
		var c := at(0, m[1], m[2])
		hot.draw_texture_rect(tx, Rect2(c - Vector2(120, 100), Vector2(240, 180)), false, Color(1.0, 0.45, 0.15, 0.22 + 0.04 * sin(t * 2.1)))
		for j in range(22):                   # embers going up
			var f := fmod(t * (0.16 + 0.05 * (j % 3)) + j * 0.137, 1.0)
			var p := c + Vector2(sin(j * 12.9) * 38.0 + sin(t * 1.3 + j) * 9.0 * f, cos(j * 7.7) * 26.0 - (16.0 + f * 130.0) * vt)
			hot.draw_rect(Rect2(p, Vector2.ONE * (2.0 if j % 4 == 0 else 1.5)), Color(1.0, 0.75 - 0.45 * f, 0.3 - 0.25 * f, 1.0 - f))
	for i in range(deck.pours.size()):         # ore out of the arms, in long pulls
		var q: Array = deck.pours[i]
		var c := at(0, q[0], q[1])
		if fmod(t * 0.07 + i * 0.31, 1.0) > 0.7 or not visible_at(c, 120.0):
			continue
		c.y -= float(q[2]) * vt
		for j in range(34):
			var u := fmod(t * 1.6 + j * 0.0294, 1.0)
			var p := c + Vector2(sin(j * 12.9898) * (3.0 + 4.0 * u), float(q[3]) * vt * u * u)
			hot.draw_rect(Rect2(p, Vector2.ONE * (2.5 if j % 3 else 3.5)), [Color("#a8542e"), Color("#c8703a"), Color("#6e3a26")][j % 3])
		hot.draw_texture_rect(tx, Rect2(c + Vector2(-22, float(q[3]) * vt - 12), Vector2(44, 26)), false, Color(0.62, 0.45, 0.34, 0.25))
	for i in range(deck.sparks.size()):
		var q: Array = deck.sparks[i]
		var c := at(0, q[0], q[1])
		if not burning(i) or not visible_at(c, 100.0):
			continue
		c.y -= float(q[2]) * vt
		var f := 0.6 + 0.4 * sin(t * 47.0 + i * 5.0) * sin(t * 31.0)
		hot.draw_texture_rect(tx, Rect2(c - Vector2.ONE * 15.0 * f, Vector2.ONE * 30.0 * f), false, Color(0.7, 0.86, 1.0, 0.8))
		for j in range(12):
			var u := fmod(t * 1.5 + j * 0.0833, 1.0)
			var side := sin(j * 12.9898 + floorf(t * 1.5 + j * 0.0833) * 7.1)
			hot.draw_rect(Rect2(c + Vector2(side * 28.0 * u, minf(-10.0 * u + 64.0 * u * u, float(q[2]) * vt)), Vector2(1.5, 1.5)), Color(1.0, 0.78 - 0.4 * u, 0.4 - 0.2 * u, 1.0 - u * u))

# --------------------------------------------------------------- what you do

func interact():
	if near is Dictionary and near.has("item") and str(near.item.kind) == "yard":
		open_modal(Desk.new(g, self))
		return
	super()
