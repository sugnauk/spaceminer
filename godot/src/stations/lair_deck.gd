extends "res://src/stations/deck_room.gd"
## Aboard a criminal base (galaxy/dens.gd): one deck in the shape seen from
## outside (lair_plans.gd). It is dark, what light there is comes off the vats
## and a few red lamps, the crew's guards turn to watch you and people stop
## talking when you come near. The lift marked YOUR BERTH goes down to your
## ship. Models: art/voxel/pipeline/lair_decks.py.

const Plans := preload("res://src/stations/lair_plans.gd")
const Desk := preload("res://src/stations/lair_desk.gd")
const LairItems := preload("res://src/stations/lair_items.gd")
const PARK := 150.0
const WATCH_R := 230.0          # a guard follows you with their eyes from here
const HUSH_R := 74.0            # talk stops this close to you
const TABLE_R := 210.0          # the boss speaks when you come this near

const SIGNS := {"kitchens": {
	"hidden": ["THE SCALES", "We buy what customs won't"], "guns": ["FILED OFF", "Guns with no numbers"], "bar": ["THE DREGS", "Stout and things that burn"], "noodles": ["STAFF MEALS", "What the cooks eat"],
	"food2": ["SLAKE'S OWN", "Stims you won't find anywhere else"], "rations": ["BREAKAGES", "Grenades · shield cells"], "pharmacy": ["THE SAWBONES", "Medpens, cash only"]}}
const LOOK := {"kitchens": {"bg": "#030504", "amb": "#262c26", "lamp": "#d9e2b0", "lamp_k": 0.62, "pool": "#b9e06a1c", "hall": "#4a4038", "sun": 0.34, "grain": 0.2,
	"crowd": {"plate": "scav", "guard": 0.0, "crew": 0.5, "helmet": 0.3, "bot": 0.0, "size": 1.0, "oruun": 0.0}}}

var lair := "kitchens"
var pads: Array = []
var posts: Array = []           # {p, z, face, home, model}
var boss := Vector2.INF
var who: Dictionary = {}        # the boss, as a person (folk.gd)
var greeted := false
var hush := false
var steam: Node2D
var big: Array = []             # [model, p, order]: wider than a baked chunk's margin

func make_items():
	return LairItems.new(g)

func pick_region(o: Dictionary, args: Array):
	lair = str(o.get("lair", "kitchens"))
	items.lair = lair
	super(o, args)
	fence = true
	items.fence = true
	rs = rs.duplicate()
	rs.merge(LOOK[lair], true)
	rs["sub"] = str(o.get("sub", ""))
	lamp_col = Color(str(rs.lamp))
	lamp_k = float(rs.lamp_k)
	pool_col = Color(str(rs.pool))
	kit = "den"

func make_plan() -> Dictionary:
	return Plans.plan(lair)

func setup(game, o := {}):
	super(game, o)
	steam = Node2D.new()
	steam.draw.connect(_draw_steam)
	world.add_child(steam)
	if g.get("smuggling") != null:
		g.smuggling.meet(g.db.system_of(int(o.get("wi", g.S.current))))

func shop_sign(z: int) -> Array:
	return SIGNS[lair].get(str(Items.ZONES[z].id), super(z))

func floor_name(f: int) -> String:
	return str(FLOORS[f].name)

func flyway(f: int) -> Vector2:
	return pads[0].p if not pads.is_empty() else super(f)

## The gantry hangs in the air: no wall under it, only its rails.
func wall_model(what: String, x: int, y: int) -> String:
	if what == "drop" and FLOORS[bf].grid.model(x, y) == Plans.GRATE:
		return ""
	if what == "back" and x % 4 == 1:
		return Vary.tile("vx_int_wall_back", x, y, 21)     # no windows: nobody looks in
	return super(what, x, y)

func ld(nm: String) -> String:
	return "vx_ld_" + nm

func draw_statics_chunk(v, f: int, r: Rect2, pool_ := false):
	super(v, f, r, pool_)
	for q in big:
		if r.grow(130.0).has_point(q[1]):
			v.put(q[0], q[1], 0.0, 1.0, tint(HALL_SLOT), 0.5, q[2])

# ----------------------------------------------------------------- dressing

func furnish(f: int):
	for m in deck.marks:
		_place(str(m[0]), at(f, m[1], m[2]), m[3] if m.size() > 3 else 0)
	for q in deck.posts:
		var p := at(f, q[0], q[1])
		posts.append({"p": p, "z": base_z(p), "face": float(q[2]), "home": float(q[2]), "model": str(q[3])})
		solids.append(Rect2(p - Vector2(9, 6), Vector2(18, 12)))
	for l in deck.lights:                 # what they throw on the floor
		var c := Color(str(l[4]))
		glow(at(f, l[0], l[1]), float(l[3]) * 0.8, Color(c, 0.3 if str(l[4]) == Plans.RED else 0.12))
	# one hard lamp to a room, and the dark between
	for l in [[36, 22], [70, 19.6], [33, 29.6], [48, 29.6], [63, 29.4], [79, 29.6], [94, 27.6], [62.4, 39.4], [77, 39.6], [53, 9.6], [69, 9.6]]:
		lamp(at(f, l[0], l[1]))
	_rail_spots(f)

func _rail_spots(f: int):
	var gr = FLOORS[f].grid
	for e in edge_of[f]:
		if int(e[2]) == Grid.S and float(e[4]) != INF and float(e[4]) > 0.0 and int(e[0]) % 4 == 0 and gr.at(int(e[0]) + 1, int(e[1]) + 1) != Grid.STAIR and gr.at(int(e[0]) - 1, int(e[1]) + 1) != Grid.STAIR:
			add_spot("lean", at(f, e[0] + 0.5, e[1] + 0.55), PI * 0.5, 0)

func _watch(p: Vector2, d: Vector2):
	add_spot("watch", p + d, (-d).angle(), 1)

func _place(kind: String, p: Vector2, k):
	match kind:
		"pad":
			add_static(ld("pad"), p, HALL_SLOT, 0.0, 0.5, -8000.0)
			pads.append({"p": p, "i": int(k)})
			solids.append(Rect2(p - Vector2(66, 34), Vector2(132, 68)))
		"vat":
			# sunk in the deck, over the tiles and under the gantry that crosses it
			big.append([ld("vat"), p, -8400.0])
			for s in [-1.0, 1.0]:
				solids.append(Rect2(p + Vector2(s * 72.0 - 44.0, -72.0), Vector2(88.0, 144.0)))
			glow(p, 230.0, Color(0.5, 0.95, 0.2, 0.5))
			for x in [-132.0, 132.0]:
				_watch(p, Vector2(x, 20.0))
		"pot":
			add_prop(ld("pot_%d" % int(k)), p, HALL_SLOT, 0.0, Vector2(62, 48))
			glow(p, 84.0, Color(0.5, 0.95, 0.2, 0.34))
			_watch(p, Vector2(6, 38))
		"still":
			add_prop(ld("still"), p, HALL_SLOT, 0.0, Vector2(86, 28))
			_watch(p, Vector2(-14, 30))
		"bench":
			add_prop(ld("bench_%d" % int(k)), p, HALL_SLOT, 0.0, Vector2(64, 24))
			_watch(p, Vector2(-12, 26))
			_watch(p, Vector2(14, 26))
		"rack":
			add_prop(ld("rack_%d" % int(k)), p, HALL_SLOT, 0.0, Vector2(100, 8))
		"hung":
			add_prop(ld("hung"), p, HALL_SLOT, 0.0, Vector2(150, 40))
			glow(p + Vector2(0, 20), 150.0, Color(1.0, 0.1, 0.12, 0.22))
		"cage":
			add_prop(ld("cage"), p, HALL_SLOT, 0.0, Vector2(26, 20), base_z(p) + 16.0)
		"names":
			add_prop(ld("names"), p, HALL_SLOT, 0.0, Vector2(100, 10))
		"pipes":
			add_prop(ld("pipes"), p, HALL_SLOT, 0.0, Vector2(140, 10))
		"drums":
			add_prop(ld("drums"), p, HALL_SLOT, 0.0, Vector2(48, 32))
		"column":
			add_prop(ld("column"), p, HALL_SLOT, 0.0, Vector2(20, 14))
		"crates":
			add_prop(["vx_int_crate_2x2", "vx_int_crates", "vx_int_cargo_box"][int(p.x) % 3], p, HALL_SLOT, 0.0, Vector2(32, 24))
		"loader":
			add_prop("vx_int_loader_bot", p, HALL_SLOT, 0.0, Vector2(20, 16))
		"seats":
			add_prop("vx_md_rust_table", p, HALL_SLOT, 0.0, Vector2(30, 14))
			for s in [-1.0, 1.0]:
				add_spot("sit", p + Vector2(s * 11.0, 1.0), 0.0 if s < 0 else PI, 1)
		"slake":
			add_prop(ld("chair"), p + Vector2(0, -38), HALL_SLOT, 0.0, Vector2(26, 18))
			boss = p + Vector2(0, -23)
			add_prop(ld("table"), p, HALL_SLOT, 0.0, Vector2(98, 36))
			add_display(p + Vector2(0, 22), {"kind": "slake", "key": ""}, 0, "none", 0.0, 0.0, false, Vector2.ZERO)
			who = Folk.make("chef", 11, 5)
			who.head = "7"            # no cook's hat on her

func map_pois(f: int) -> Array:
	var out: Array = []
	for m in deck.marks:
		if m[0] == "slake":
			out.append({"p": at(f, m[1], m[2]) + Vector2(0, 1.5 * T), "kind": "desk", "name": "Slake's table", "minor": false})
		elif m[0] == "vat":
			out.append({"p": at(f, m[1], m[2]), "kind": "service", "name": "The big vat", "minor": true})
	return out

# ------------------------------------------------------------------- moving

func _process(dt: float):
	if g == null or crowd == null:
		super(dt)
		return
	hush = false
	for n in crowd.floors[fl]:
		if (n.p as Vector2).distance_to(player.p) < HUSH_R and str(n.state) != "gone":
			hush = true
			break
	super(dt)
	for q in posts:
		var d: Vector2 = player.p - q.p
		q.face = lerp_angle(float(q.face), d.angle() if d.length() < WATCH_R else float(q.home), minf(1.0, dt * 2.6))
	if not greeted and boss != Vector2.INF and player.p.distance_to(boss) < TABLE_R:
		greeted = true
		g.comms.say(g.people.name_of("slake"), str(g.dens.DENS[lair].name).to_upper(), Desk.greeting(g), g.dens.DENS[lair].glow)
	if steam != null:
		steam.queue_redraw()

func draw_more(v):
	for i in range(deck.lights.size()):
		var l: Array = deck.lights[i]
		var p := at(0, l[0], l[1])
		if visible_at(p, float(l[3])):
			var k := 0.9 + 0.1 * sin(t * 1.7 + i * 1.9)
			if str(l[4]) == Plans.RED and i % 3 == 0 and fmod(t * 1.3 + i, 6.0) < 0.3:
				k = 0.25                       # a lamp on its way out
			v.add_light(p, float(l[2]), float(l[3]), Color(str(l[4])), float(l[5]) * k)
	for q in posts:
		if visible_at(q.p, 60.0):
			v.put(str(q.model), q.p, float(q.face), 1.0, tint(HALL_SLOT), float(q.z), (q.p as Vector2).y + 0.1)
	for pd in pads:
		if not visible_at(pd.p, 160.0):
			continue
		# yours on the first, two of theirs behind it
		var mine := int(pd.i) == 0
		var m := "vx_ship_" + str(g.db.hull(int(g.S.hull_id)).key) if mine else ("vx_pirate_marlinspike" if int(pd.i) == 1 else "vx_pirate_flenser")
		var s = v.sprite(m)
		if s != null:
			v.put(m, pd.p, 0.0, minf(1.0, PARK / (Voxel.dims(s).x * V)), v.engines(Color(0, 0, 0, 1), v.ENGINES_IDLE), 10.0, (pd.p as Vector2).y + 30.0)
	if boss != Vector2.INF and visible_at(boss, 60.0):
		var d: Vector2 = player.p - boss
		var close := d.length() < TABLE_R
		Folk.draw(v, who, boss, PI * 0.5, base_z(boss) + 7.0, boss.y + 0.2, 0.0, false, Folk.doing(who, "talk" if close and d.length() < 90.0 else "idle", t), "", clampf(angle_difference(PI * 0.5, d.angle()), -0.9, 0.9) if close else 0.0)

## What comes off the brew.
func _draw_steam():
	if g.get("vworld") == null:
		return
	var tx: Texture2D = g.vworld.disc_soft()
	var vt: float = vox.view_tan
	var n := 5
	for i in range(deck.steam.size()):
		var q: Array = deck.steam[i]
		var c := at(0, q[0], q[1])
		if not visible_at(c, 140.0):
			continue
		for j in range(n):
			var f := fmod(t * 0.16 + float(j) / n + i * 0.37, 1.0)
			var p := c + Vector2(sin(i * 2.3 + j * 1.7 + t * 0.5) * (6.0 + 16.0 * f), -(float(q[2]) + f * 80.0) * vt)
			var r := 12.0 + 34.0 * f
			steam.draw_texture_rect(tx, Rect2(p - Vector2(r, r * 0.8), Vector2(r * 2.0, r * 1.6)), false, Color(0.62, 0.78, 0.42, 0.26 * sin(f * PI)))

# --------------------------------------------------------------- what you do

func interact():
	if near is Dictionary and near.has("item") and str(near.item.kind) == "slake":
		open_modal(Desk.Table.new(g, self))
		return
	super()
