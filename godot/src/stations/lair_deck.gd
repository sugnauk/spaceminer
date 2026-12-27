extends "res://src/stations/deck_room.gd"
## Aboard a criminal base (galaxy/dens.gd): one deck in the shape seen from
## outside (lair_plans.gd). It is dark, what light there is comes off the vats
## and a few red lamps, the crew's guards turn to watch you and people stop
## talking when you come near. The lift marked YOUR BERTH goes down to your
## ship. Models: art/voxel/pipeline/lair_decks.py, lair_yard.py (Splitrock).

const Plans := preload("res://src/stations/lair_plans.gd")
const Desk := preload("res://src/stations/lair_desk.gd")
const Courts := preload("res://src/stations/deck_courts.gd")
const Wonders := preload("res://src/stations/deck_wonders.gd")
const LairItems := preload("res://src/stations/lair_items.gd")
const CargoFx := preload("res://src/art/cargo_fx.gd")
const CargoPanel := preload("res://src/stations/cargo_panel.gd")
const BackRoom := preload("res://src/stations/back_room.gd")
const PARK := 150.0
const PILE := 40                # units in one of the crates that stand for your store
const WATCH_R := 230.0          # a guard follows you with their eyes from here
const HUSH_R := 74.0            # talk stops this close to you
const TABLE_R := 210.0          # the boss speaks when you come this near

const SIGNS := {"kitchens": {
	"hidden": ["THE SCALES", "We buy what customs won't"], "guns": ["FILED OFF", "Guns with no numbers"], "bar": ["THE DREGS", "Stout and things that burn"], "noodles": ["STAFF MEALS", "What the cooks eat"],
	"food2": ["SLAKE'S OWN", "Stims you won't find anywhere else"], "rations": ["BREAKAGES", "Grenades · shield cells"], "pharmacy": ["THE SAWBONES", "Medpens, cash only"]},
	"split": {"hidden": ["LOST PROPERTY", "We buy what customs won't"], "systems": ["PULLED THIS MORNING", "Engines and reactors, no papers"], "ordnance": ["LAST OWNER", "Ship guns that changed hands"], "bar": ["THE OFFCUT", "Where the shift ends"],
		"gear": ["THE BONE PILE", "Drills, beams, scanners"], "paint": ["NEW SKIN", "Paint by the morning"], "rations": ["SHORT FUSE", "Grenades · shield cells"], "fleet": ["STRAYS", "Drones without a home"], "pharmacy": ["STITCH", "Medpens, no names"], "bots": ["WIPED CLEAN", "Bots that forgot who owned them"]},
	"liner": {"bar": ["LAST ORDERS", "Bar · the good bottles are gone"], "hidden": ["THE CLOAKROOM", "Leave it with us, no ticket"], "armour": ["EVENING WEAR", "Suits for not being seen in"], "guns": ["THE QUIET ROOM", "Umbra guns, by appointment"],
		"decor": ["LEFT BEHIND", "What the passengers forgot"], "rations": ["PARTY FAVOURS", "Grenades · shield cells"], "pharmacy": ["SHIP'S DOCTOR", "Medpens, no charge sheet"]}}
const LOOK := {"kitchens": {"bg": "#030504", "amb": "#262c26", "lamp": "#d9e2b0", "lamp_k": 0.62, "pool": "#b9e06a1c", "hall": "#4a4038", "sun": 0.34, "grain": 0.2,
	"crowd": {"plate": "scav", "guard": 0.0, "crew": 0.5, "helmet": 0.3, "bot": 0.0, "size": 1.35, "oruun": 0.0}},
	"split": {"bg": "#050305", "amb": "#2b2428", "lamp": "#ffd9b0", "lamp_k": 0.62, "pool": "#ff7a3a1c", "hall": "#443a3a", "sun": 0.34, "grain": 0.2,
		"crowd": {"plate": "scav", "guard": 0.0, "crew": 0.6, "helmet": 0.35, "bot": 0.0, "size": 1.35, "oruun": 0.0}},
	"liner": {"bg": "#050207", "amb": "#2a2029", "lamp": "#ffd2a8", "lamp_k": 0.62, "pool": "#ff4a6a1c", "hall": "#3a3040", "sun": 0.34, "grain": 0.18,
		"crowd": {"plate": "nightblade", "guard": 0.0, "crew": 0.12, "helmet": 0.2, "bot": 0.0, "size": 1.35, "oruun": 0.06}}}
## Who is behind the table: their seat, table, clothes and head (folk.gd), and
## the room the table takes.
const BOSS := {"slake": {"chair": "chair", "table": "table", "job": "chef", "seed": 11, "cloth": 5, "head": "7", "name": "Slake's table", "up": 7.0, "size": Vector2(98, 36)},
	"cutler": {"chair": "cutler_chair", "table": "cutler_table", "job": "engineer", "seed": 4, "cloth": 13, "head": "12", "name": "Cutler's table", "up": 15.0, "size": Vector2(118, 40)},
	"fairweather": {"chair": "fairweather_chair", "table": "fairweather_table", "job": "blazer", "seed": 21, "cloth": 9, "head": "18", "name": "Fairweather's table", "up": 15.0, "size": Vector2(126, 48)}}

var lair := "kitchens"
var pads: Array = []
var store := Vector2.INF        # what the crew keeps for you, on pallets by your berth
var posts: Array = []           # {p, z, face, home, model}
var boss := Vector2.INF
var who: Dictionary = {}        # the boss, as a person (folk.gd)
var greeted := false
var hush := false
var steam: Node2D
var back                        # the back room (back_room.gd)
var bout := 0.0
var ring := Vector2.INF         # the middle of the fight pit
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

func make_crowd(seed_: int):
	return keep_hours(super(seed_), "lair")

func make_plan() -> Dictionary:
	var p: Dictionary = Plans.plan(lair)
	Courts.walk(self, p.floors[0].grid, "lair:" + lair)
	return p

func setup(game, o := {}):
	super(game, o)
	steam = Node2D.new()
	steam.draw.connect(_draw_steam)
	world.add_child(steam)
	if g.get("smuggling") != null:
		g.smuggling.meet(g.db.system_of(int(o.get("wi", g.S.current))))
	if o.get("at_pit", false):       # back from the sand (careers/pit.gd)
		o.erase("at_pit")
		player.p = at(0, 63.0, 33.4)
		player.face = -PI * 0.5
		cam = player.p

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
	back = BackRoom.new(self, lair)
	for m in deck.marks:
		_place(str(m[0]), at(f, m[1], m[2]), m[3] if m.size() > 3 else 0)
	for q in deck.posts:
		var p := at(f, q[0], q[1])
		posts.append({"p": p, "z": base_z(p), "face": float(q[2]), "home": float(q[2]), "model": str(q[3])})
		solids.append(Rect2(p - Vector2(9, 6), Vector2(18, 12)))
	back.fill(deck)
	for l in deck.lights:                 # what they throw on the floor
		var c := Color(str(l[4]))
		glow(at(f, l[0], l[1]), float(l[3]) * 0.8, Color(c, 0.3 if str(l[4]) == Plans.RED else 0.12))
	# one hard lamp to a room, and the dark between
	for l in deck.lamps:
		lamp(at(f, l[0], l[1]))
	wonders = Wonders.new(self, "lair:" + lair)
	wonders.build()
	_rail_spots(f)
	seat_games("lair:" + lair)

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
		"store":
			store = p
			add_static("vx_ds_pallet", p, HALL_SLOT, 0.0, 0.5, -7000.0)
			solids.append(Rect2(p - Vector2(38, 28), Vector2(76, 56)))
			add_display(p + Vector2(0, 32), {"kind": "store", "key": ""}, 0, "none", 0.0, 0.0, false, Vector2.ZERO)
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
		"couch", "mattress", "litter", "redtube":
			add_prop(ld(kind), p, HALL_SLOT, 0.0, {"couch": Vector2(98, 30), "mattress": Vector2(58, 30), "litter": Vector2(28, 24), "redtube": Vector2(50, 4)}[kind])
			if kind == "redtube":
				glow(p + Vector2(0, 34), 130.0, Color(1.0, 0.06, 0.1, 0.4))
		"fire":
			back.fires.append(p)
			add_prop(ld("fire"), p, HALL_SLOT, 0.0, Vector2(20, 18))
			glow(p, 120.0, Color(1.0, 0.45, 0.14, 0.4))
		"strips":
			add_static(ld("strips"), p, HALL_SLOT, 0.0, 0.0, p.y)
		"stack":
			back.stacks.append(p)
			solids.append(Rect2(p - Vector2(18, 14), Vector2(36, 28)))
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
		"wreck":
			# too wide for a baked chunk, too tall to be floor: a prop of its own
			var sz := Vector2(270.0, 118.0 - 6.0 * int(k))
			add_prop(ld("wreck_%d" % int(k)), p, HALL_SLOT, 0.0, sz)
			glow(p + Vector2(40, 0), 170.0, Color(1.0, 0.5, 0.2, 0.2))
			for x in [-70.0, -10.0, 60.0, 110.0]:
				_watch(p, Vector2(x, sz.y * 0.5 + 14.0))
		"torch":
			add_prop(ld("torch"), p, HALL_SLOT, 0.0, Vector2(40, 34))
			_watch(p, Vector2(-34, 10))
		"bells":
			add_prop(ld("bells"), p, HALL_SLOT, 0.0, Vector2(136, 40))
			_watch(p, Vector2(-20, 34))
			_watch(p, Vector2(34, 34))
		"plates":
			add_prop(ld("plates_%d" % int(k)), p, HALL_SLOT, 0.0, Vector2(132, 34))
			_watch(p, Vector2(10, 32))
		"sorted":
			add_prop(ld("sorted"), p, HALL_SLOT, 0.0, Vector2(104, 18))
		"bay":
			# open to the front: you can walk in as far as the ship
			add_prop(ld("bay_%d" % int(k)), p, HALL_SLOT, 0.0, Vector2(120, 62))
			glow(p + Vector2(0, 52), 110.0, Color([Color("#ff3a30"), Color("#2fb8b0"), Color("#ffb23a"), Color("#a060ff")][int(k)], 0.24))
			_watch(p, Vector2(-26, 66))
			_watch(p, Vector2(30, 66))
		"hook":
			add_prop(ld("hook"), p, HALL_SLOT, 0.0, Vector2(50, 30))
		"trophy":
			add_prop(ld("trophy"), p, HALL_SLOT, 0.0, Vector2(156, 20))
		"pool":
			big.append([ld("pool"), p, -7900.0])
			solids.append(Rect2(p - Vector2(86, 44), Vector2(172, 88)))
			glow(p, 170.0, Color(1.0, 0.16, 0.26, 0.4))
			for x in [-60.0, 0.0, 60.0]:
				_watch(p, Vector2(x, 60.0))
		"lounger":
			add_prop(ld("lounger_%d" % int(k)), p, HALL_SLOT, 0.0, Vector2(24, 56))
		"booth":
			add_prop(ld("booth"), p, HALL_SLOT, 0.0, Vector2(72, 44))
		"rope", "easel", "loot", "board":
			add_prop(ld(kind), p, HALL_SLOT, 0.0, {"rope": Vector2(100, 10), "easel": Vector2(80, 14), "loot": Vector2(154, 22), "board": Vector2(134, 12)}[kind])
			if kind != "rope":
				_watch(p, Vector2(-20, 30))
				_watch(p, Vector2(24, 32))
		"chandelier":
			add_prop(ld("chandelier"), p, HALL_SLOT, 0.0, Vector2(100, 78))
			glow(p, 90.0, Color(1.0, 0.6, 0.25, 0.22))
		"piano":
			add_prop(ld("piano"), p, HALL_SLOT, 0.0, Vector2(76, 58))
		"luggage":
			add_prop(ld("luggage_%d" % int(k)), p, HALL_SLOT, 0.0, Vector2(74, 34))
		"pillar", "mast":
			add_prop(ld(kind), p, HALL_SLOT, 0.0, Vector2(24, 18))
		"gate":
			# you walk under it: only its posts are in the way
			add_static(ld("gate"), p, HALL_SLOT, 0.0, 0.0, p.y)
			for s in [-1.0, 1.0]:
				solids.append(Rect2(p + Vector2(s * 51.0 - 10.0, -10.0), Vector2(20, 20)))
			add_display(p + Vector2(0, 26), {"kind": "pit", "key": ""}, 0, "none", 0.0, 0.0, false, Vector2.ZERO)
		"ring":
			ring = p
			for i in range(16):
				var q := p + Vector2.from_angle(i * TAU / 16.0) * Vector2(7.2, 6.7) * T
				if FLOORS[bf].grid.at(int(q.x / T), int((q.y - oy(bf)) / T)) != Grid.VOID and base_z(q) > 20.0:
					add_spot("lean", q, (p - q).angle(), 1)
		"slake", "cutler", "fairweather":
			var b: Dictionary = BOSS[kind]
			add_prop(ld(b.chair), p + Vector2(0, -38), HALL_SLOT, 0.0, Vector2(26, 18))
			boss = p + Vector2(0, -23)
			add_prop(ld(b.table), p, HALL_SLOT, 0.0, b.size)
			add_display(p + Vector2(0, 22), {"kind": "boss", "key": ""}, 0, "none", 0.0, 0.0, false, Vector2.ZERO)
			who = Folk.make(b.job, b.seed, b.cloth)
			who.head = b.head            # no work hat on them

func map_pois(f: int) -> Array:
	var out: Array = [{"p": at(f, deck.back.at[0], deck.back.at[1]), "kind": "service", "name": str(deck.back.name), "minor": false}]
	for m in deck.marks:
		if BOSS.has(m[0]):
			out.append({"p": at(f, m[1], m[2]) + Vector2(0, 1.5 * T), "kind": "desk", "name": BOSS[m[0]].name, "minor": false})
		elif m[0] == "store":
			out.append({"p": at(f, m[1], m[2]) + Vector2(0, 40), "kind": "service", "name": "Your store", "minor": false})
		elif m[0] == "vat":
			out.append({"p": at(f, m[1], m[2]), "kind": "service", "name": "The big vat", "minor": true})
		elif m[0] == "bay" and int(m[3]) == 1:
			out.append({"p": at(f, m[1], m[2]) + Vector2(0, 60), "kind": "service", "name": "Paint bays", "minor": true})
		elif m[0] == "wreck" and int(m[3]) == 1:
			out.append({"p": at(f, m[1], m[2]), "kind": "service", "name": "Cutting floor", "minor": true})
		elif m[0] == "gate":
			out.append({"p": at(f, m[1], m[2]) + Vector2(0, 30), "kind": "desk", "name": "The fight pit", "minor": false})
		elif m[0] == "pool":
			out.append({"p": at(f, m[1], m[2]), "kind": "service", "name": "The pool", "minor": true})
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
	back.step(dt if modal == null else 0.0)
	for q in posts:
		var d: Vector2 = player.p - q.p
		q.face = lerp_angle(float(q.face), d.angle() if d.length() < WATCH_R else float(q.home), minf(1.0, dt * 2.6))
	if not greeted and boss != Vector2.INF and player.p.distance_to(boss) < TABLE_R:
		greeted = true
		g.comms.say(g.people.name_of(str(g.dens.DENS[lair].boss)), str(g.dens.DENS[lair].name).to_upper(), Desk.greeting(g, lair), g.dens.DENS[lair].glow)
	if steam != null:
		steam.queue_redraw()

func draw_more(v):
	wonders.draw(v)
	back.draw(v)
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
		var m := "vx_ship_" + str(g.db.hull(int(g.S.hull_id)).key) if int(pd.i) == 0 else ("vx_pirate_marlinspike" if int(pd.i) == 1 else "vx_pirate_flenser")
		if lair == "liner" and int(pd.i) > 0:       # the guests come in something nicer
			m = "vx_ship_kestrel" if int(pd.i) == 1 else "vx_hunter_headsman"
		if lair == "split" and int(pd.i) == 1:      # the last ship you brought them
			m = g.chop.on_floor()
			if m == "":
				continue
		var s = v.sprite(m)
		if s != null:
			v.put(m, pd.p, 0.0, minf(1.0, PARK / (Voxel.dims(s).x * V)), v.engines(Color(0, 0, 0, 1), v.ENGINES_IDLE), 10.0, (pd.p as Vector2).y + 30.0)
	if store != Vector2.INF and visible_at(store, 120.0):
		_draw_store(v)
	for i in range(deck.sparks.size()):
		var q: Array = deck.sparks[i]
		var p := at(0, q[0], q[1])
		if burning(i) and visible_at(p, 140.0):
			v.add_light(p, base_z(p) + float(q[2]) + 8.0, 130.0, Color("#ffc080"), 1.5 * (0.6 + 0.4 * sin(t * 47.0 + i * 5.0) * sin(t * 31.0)))
	if ring != Vector2.INF and visible_at(ring, 160.0):
		_draw_bout(v)
	if boss != Vector2.INF and visible_at(boss, 60.0):
		var d: Vector2 = player.p - boss
		var close := d.length() < TABLE_R
		Folk.draw(v, who, boss, PI * 0.5, base_z(boss) + float(BOSS[g.dens.DENS[lair].boss].up), boss.y + 0.2, 0.0, false, Folk.doing(who, "talk" if close and d.length() < 90.0 else "idle", t), "", clampf(angle_difference(PI * 0.5, d.angle()), -0.9, 0.9) if close else 0.0)

## Your crates on their pallets, two deep and three high at the most: one for
## every PILE units, so a huge stash is a wall of them.
func _draw_store(v):
	var i := 0
	for l in g.cbay.lots("den:" + lair):
		for k in range(ceili(float(l.units) / PILE)):
			if i >= 18:
				return
			var q := store + Vector2(((i % 6) % 3 - 1) * 25.0, ((i % 6) / 3) * 26.0 - 13.0)
			v.put(CargoFx.hold_crate(str(l.id), "2x2"), q, 0.0, 0.66, CargoFx.tint(str(l.id)), base_z(q) + 5.0 + (i / 6) * 15.0, q.y + 0.1 * (i / 6))
			i += 1

## Two of the regulars warming up. They stop when somebody steps on the sand.
func _draw_bout(v):
	var still: bool = player.p.distance_to(ring) < 6.2 * T and base_z(player.p) < 10.0
	if not still:
		bout += get_process_delta_time()
	for i in range(2):
		var a := bout * 0.55 + PI * i
		var r := 52.0 - 22.0 * pow(maxf(0.0, sin(bout * 1.1)), 8.0)       # in, a swing, and out again
		var p := ring + Vector2(cos(a) * r, sin(a) * r * 0.8)
		var to: Vector2 = (player.p if still else ring) - p
		Folk.armoured(v, {"set": ["scrapmail", "marine"][i], "cloth": [13, 6][i]}, p, to.angle(), "idle" if still else Gait.pose(bout * 1.6, true), base_z(p), p.y + 0.1)

## Torches burn a while, stop, and burn again.
func burning(i: int) -> bool:
	return fmod(t * 0.23 + i * 0.37, 1.0) < 0.62

## What comes off the brew, and off the torches.
func _draw_steam():
	if g.get("vworld") == null:
		return
	var tx: Texture2D = g.vworld.disc_soft()
	var vt: float = vox.view_tan
	for i in range(deck.sparks.size()):
		var q: Array = deck.sparks[i]
		var c := at(0, q[0], q[1])
		if not burning(i) or not visible_at(c, 100.0):
			continue
		c.y -= (base_z(c) + float(q[2])) * vt
		var f := 0.6 + 0.4 * sin(t * 47.0 + i * 5.0) * sin(t * 31.0)
		steam.draw_texture_rect(tx, Rect2(c - Vector2.ONE * 15.0 * f, Vector2.ONE * 30.0 * f), false, Color(1.0, 0.8, 0.5, 0.8))
		steam.draw_rect(Rect2(c - Vector2(1.5, 1.5), Vector2(3, 3)), Color(1.0, 0.98, 0.9))
		for j in range(12):                   # it falls, and bounces once
			var u := fmod(t * 1.5 + j * 0.0833, 1.0)
			var side := sin(j * 12.9898 + floorf(t * 1.5 + j * 0.0833) * 7.1)
			var drop := float(q[2]) * vt
			var y := -10.0 * u + 74.0 * u * u
			if y > drop:
				y = drop - 5.0 * sin((u - 0.6) * 7.0)
			steam.draw_rect(Rect2(c + Vector2(side * 30.0 * u, minf(y, drop)), Vector2(1.5, 1.5)), Color(1.0, 0.75 - 0.4 * u, 0.3 - 0.2 * u, 1.0 - u * u))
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

func meet_near():
	var n: Dictionary = back.near()
	return n.merged({"kind": "person", "back": n}, true) if not n.is_empty() else super()

func interact():
	if near is Dictionary and near.has("back"):
		back.use(near.back)
		return
	if near is Dictionary and near.has("item") and str(near.item.kind) == "boss":
		open_modal(Desk.Table.new(g, self))
		return
	if near is Dictionary and near.has("item") and str(near.item.kind) == "store":
		open_modal(CargoPanel.new(g, self, "den:" + lair))
		return
	if near is Dictionary and near.has("item") and str(near.item.kind) == "pit":
		open_modal(Desk.Pit.new(g, self))
		return
	super()
