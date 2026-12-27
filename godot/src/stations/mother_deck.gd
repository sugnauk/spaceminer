extends "res://src/stations/deck_room.gd"
## Aboard a mothership or a war base (galaxy/motherships.gd): its harbour deck
## with the main street, gun rooms and engine hall, and its command deck with
## the war room and the bridge. The floor plans are cut to the outside models
## (mother_plans.gd); the rooms are dressed here in each fleet's own way.
## The lift marked YOUR BERTH goes down to your ship (hangar.gd), which is
## where you repair, refit and change ships; the harbour master does the
## quick jobs. Models: art/voxel/pipeline/mother_decks.py.

const Cast := preload("res://src/onfoot/cast.gd")
const Plans := preload("res://src/stations/mother_plans.gd")
const Desk := preload("res://src/stations/mother_desk.gd")
const MotherItems := preload("res://src/stations/mother_items.gd")
const Courts := preload("res://src/stations/deck_courts.gd")
const Wonders := preload("res://src/stations/deck_wonders.gd")
const StoryStops := preload("res://src/stations/story_stops.gd")
const PARK := 150.0             # a parked ship is drawn no longer than this
const DAIS_Z := 6.0             # the admiral's step
const DECK_TINT := Color(0, 0, 0, 1)
const Blasts := preload("res://src/art/blasts.gd")
const ALARM := Color("#ff2a1a")

## Shops aboard trade under the fleet's own names.
const SIGNS := {
	"concord": {"guns": ["FLEET ARMOURY", "Service weapons"], "armour": ["THE QUARTERMASTER", "Concord plate"], "cafe": ["OFFICERS' TEA ROOM", "Orbit tea and buns"],
		"pharmacy": ["SICK BAY", "Medpens"], "yard": ["FLEET YARD", "Small ships · insurance"], "rations": ["BATTLE STORES", "Grenades · shield cells"], "haulers": ["SUPPLY OFFICE", "Haulers and crews"]},
	"vharr": {"guns": ["THE FANG RACK", "Guns outsiders may hold"], "grill": ["FEEDING POOL", "Hive jelly and skewers"], "ordnance": ["SPITTER GLANDS", "Ship guns · missiles"],
		"armour": ["SHED SKINS", "Carapace and plate"], "pharmacy": ["SALVE SACS", "Medpens"], "fleet": ["DRONE CRADLE", "Drones and fleet craft"]},
	"rust": {"guns": ["BANG & SONS", "Guns, mostly safe"], "bar": ["THE BILGE", "Stout, ale and shots"], "armour": ["PLATES FROM PLATES", "Armour off old hulls"], "noodles": ["BOILER NOODLES", "Stew and noodles"],
		"bots": ["SPARE HANDS", "Companion bots"], "yard": ["CLAN SLIPWAY", "Small ships · insurance"], "haulers": ["TOW & HAUL", "Haulers and crews"]}}
const KEEPERS := {"concord": "", "vharr": "vx_vh_trader", "rust": ""}
## The Vharr trader's frames (vharr_brood.py) for what a shopkeeper does
## (shopkeep.gd): [frames, frames a second], or one that stays.
const TRADER := {"wave": [["_a", "_u"], 1.6], "open": [["_u"], 1.0], "nod": [["_n", ""], 3.0], "bow": [["_n"], 1.0], "clap": [["_k0", "_k1"], 6.0], "pump": [["_u", "_k1"], 4.0],
	"cheer": [["_u", "_a"], 4.5], "shrug": [["_h"], 1.0], "sigh": [["_n"], 1.0], "point": [["_g"], 1.0], "lean": [["", "_a"], 0.4]}
const GUARDS := {"concord": "", "vharr": "vharr", "rust": "vx_chr_rust"}
## Who is about: mostly crew of the fleet, with some traders.
const MIX := {"concord": {"guard": 0.34, "crew": 0.3, "helmet": 0.05, "bot": 0.1, "size": 1.0, "plate": "warden"},
	"vharr": {"guard": 0.44, "crew": 0.36, "helmet": 0.7, "bot": 0.0, "size": 1.0},
	"rust": {"guard": 0.3, "crew": 0.36, "helmet": 0.25, "bot": 0.06, "size": 1.0}}
const LAMP_K := {"concord": 0.9, "vharr": 1.0, "rust": 0.72}
const GLOW := {"concord": Color(0.3, 0.9, 1.0), "vharr": Color(1.0, 0.18, 0.28), "rust": Color(1.0, 0.5, 0.15)}

var fac := "concord"
var info: Dictionary = {}       # g.mothers.by_id()
var pads: Array = []            # {p, i}
var cores: Array = []           # what beats, turns or burns: {p, k}
var tables: Array = []
var admiral := Vector2.INF
var greeted := false
var alarm := 0.0                # seconds since the order to abandon ship (mother_siege.gd)
var stops                       # people a story sends you to (story_stops.gd)
var calm: Array = []            # the lamps before it: [colour, strength]

func make_items():
	return MotherItems.new(g)

func pick_region(o: Dictionary, args: Array):
	var id := str(o.get("mother", "ship:concord"))
	fac = id.get_slice(":", 1)
	info = g.mothers.by_id(id)
	items.fleet = fac
	super(o, args)
	rs = rs.duplicate()
	rs["crowd"] = MIX[fac]
	lamp_k *= float(LAMP_K[fac])
	rs["sub"] = str(o.get("sub", ""))

func make_plan() -> Dictionary:
	var p: Dictionary = Plans.plan(str(opts.get("mother", "ship:concord")))
	items.open = p.shops.keys()
	Courts.walk(self, p.floors[0].grid, str(opts.get("mother", "ship:concord")))
	return p

func make_crowd(seed_: int):
	var c = super(seed_)
	c.guard_model = GUARDS[fac]
	return keep_hours(c, "mother") if fac != "vharr" else c        # the Swarm never sleeps

func shop_sign(z: int) -> Array:
	return SIGNS[fac].get(str(Items.ZONES[z].id), super(z))

func floor_name(f: int) -> String:
	return str(FLOORS[f].name)

## The ship's own people, wherever it is now.
func keeper_who(k: Dictionary) -> Dictionary:
	if not k.has("folk"):
		var z: Dictionary = Items.ZONES[k.zone]
		k["folk"] = Folk.make(Folk.keeper_job(str(z.id)), absi(hash([opts.get("mother", ""), z.id])) % 99991, Folk.near(Items.SECTORS[int(z.sector)].livery))
	return k.folk

func draw_keeper(v, k: Dictionary):
	if KEEPERS[fac] == "":
		super(v, k)
	else:
		var hop := 1.6 * absf(sin(float(k.st) * 7.0)) if str(k.state) == "cheer" else 0.0
		v.put(KEEPERS[fac] + trader_pose(k), k.p, float(k.face), 1.0, tint(HALL_SLOT), float(k.z) + hop, k.p.y + 0.1)

## The frame a Vharr trader is in; with nobody there it looks over its jars.
func trader_pose(k: Dictionary) -> String:
	if TRADER.has(str(k.state)):
		var m: Array = TRADER[str(k.state)]
		return m[0][int(float(k.st) * float(m[1])) % m[0].size()]
	if k.get("inside", false) or fmod(t + k.p.x, 9.0) > 6.5:
		return ""
	return "_t%d" % (int(t * 1.2) % 2)

func flyway(f: int) -> Vector2:
	return pads[0].p if f == 0 and not pads.is_empty() else super(f)

## A model of this fleet's.
func md(nm: String) -> String:
	return "vx_md_%s_%s" % [fac, nm]

func wall_model(what: String, x: int, y: int) -> String:
	# the bridge and the war room look out over the hull
	if bf == 1:
		if what == "front" or what == "side":
			return md("glass" if what == "front" else "glass_side")
		if what == "back" and x % 2 == 0:
			return "vx_int_wall_back_window"
	return super(what, x, y)

# ----------------------------------------------------------------- dressing

func furnish(f: int):
	for m in deck.marks:
		if int(m[1]) == f:
			_place(str(m[0]), at(f, m[2], m[3]), m[4] if m.size() > 4 else 0)
	_light_rooms(f)
	if f == 0:
		wonders = Wonders.new(self, str(opts.get("mother", "ship:concord")))
		wonders.build()
		_rail_spots(f)

## Lamps along every open stretch of floor.
func _light_rooms(f: int):
	var gr = FLOORS[f].grid
	for y in range(3, gr.h, 5):
		for x in range(3, gr.w, 6):
			var xx: int = x + (3 if (y / 5) % 2 == 1 else 0)
			if gr.at(xx, y) != Grid.VOID:
				lamp(at(f, xx + 0.5, y + 0.5))

## People lean on the gallery rail.
func _rail_spots(f: int):
	var gr = FLOORS[f].grid
	for e in edge_of[f]:
		if int(e[2]) == Grid.S and float(e[4]) != INF and float(e[4]) > 0.0 and int(e[0]) % 3 == 0 and gr.at(int(e[0]) + 1, int(e[1]) + 1) != Grid.STAIR and gr.at(int(e[0]) - 1, int(e[1]) + 1) != Grid.STAIR:
			add_spot("lean", at(f, e[0] + 0.5, e[1] + 0.55), PI * 0.5, 0)

func _watch(p: Vector2, d: Vector2):
	add_spot("watch", p + d, (-d).angle(), 1)

func _place(kind: String, p: Vector2, k):
	var gl: Color = GLOW[fac]
	match kind:
		"pad":
			add_static(md("pad"), p, HALL_SLOT, 0.0, 0.5, -8000.0)
			pads.append({"p": p, "i": int(k)})
			solids.append(Rect2(p - Vector2(66, 34), Vector2(132, 68)))
			for s in [-1.0, 1.0]:
				lamp(p + Vector2(s * 80.0, -56.0))
			_watch(p, Vector2(-40.0, 58.0))
		"harbour":
			add_prop("vx_int_hangar_terminal", p, HALL_SLOT, 0.0, Vector2(20, 12))
			add_display(p + Vector2(0, 6), {"kind": "harbour", "key": ""}, 0, "none", 0.0, 0.0, false, Vector2.ZERO)
			lamp(p + Vector2(0, 14))
		"core":
			add_prop(md("core_base"), p, HALL_SLOT, 0.0, Vector2(92, 66))
			cores.append({"p": p, "fl": bf})
			glow(p + Vector2(0, 20), 150.0, Color(gl.r, gl.g, gl.b, 0.4))
			_watch(p, Vector2(-50, 52))
			_watch(p, Vector2(44, 54))
		"names":                       # Old Thunder's foundry: every lost crew (duels/kell.gd has it too)
			add_prop("vx_kell_names", p, HALL_SLOT, PI, Vector2(150, 14))
			for s in [-40.0, 0.0, 40.0]:
				lamp(p + Vector2(s, 14))
		"engine":
			add_prop(md("engine"), p, HALL_SLOT, 0.0, Vector2(64, 40))
			glow(p, 80.0, Color(gl.r, gl.g, gl.b, 0.25))
			_watch(p, Vector2(46, 12))
		"rail_gun":
			# k: which side the muzzle looks out of, -1 north
			add_prop(md("gun" if int(k) < 0 else "gun_s"), p, HALL_SLOT, 0.0, Vector2(54, 52))
			var side := Vector2(2.0 * T, 0.4 * T)
			add_prop(md("shells"), p + side, HALL_SLOT, 0.0, Vector2(20, 26))
			add_spot("watch", p + Vector2(-1.7 * T, 0.6 * T), 0.0, 1)
			lamp(p + Vector2(0, 30))
		"fountain":
			depth.centrepiece(bf, p)
			for s in [Vector2(-34, 8), Vector2(34, 8)]:
				_watch(p, s)
		"board":
			add_prop("vx_int_mission_board", p, ZONE_SLOT + 5, 0.0, Vector2(64, 10))
			add_display(p + Vector2(0, T), {"kind": "missions", "key": "legal"}, 0, "none", 0.0, 0.0, false, Vector2.ZERO)
			for s in [-1.4, 1.4]:
				_watch(p, Vector2(s * T, 1.4 * T))
			lamp(p + Vector2(0, T))
		"column":
			add_prop(md("column"), p, HALL_SLOT, 0.0, Vector2(20, 14))
			lamp(p + Vector2(0, 16))
			glow(p + Vector2(0, 8), 46.0, Color(gl.r, gl.g, gl.b, 0.14))
		"banner":
			add_prop(md("banner"), p, HALL_SLOT, 0.0, Vector2(12, 6))
		"garden":
			add_prop(md("garden"), p, HALL_SLOT, 0.0, Vector2(38, 26))
		"stall":
			add_prop(md("stall_%d" % int(k)), p, HALL_SLOT, 0.0, Vector2(50, 22))
			lamp(p + Vector2(0, 16))
			for s in [-14.0, 12.0]:
				_watch(p, Vector2(s, 24.0))
		"home":
			add_prop(md("home_%d" % int(k)), p, HALL_SLOT, 0.0, Vector2(76, 30))
			lamp(p + Vector2(0, 24))
			_watch(p, Vector2(-20, 32))
		"pod":
			add_prop(md("pod_%d" % int(k)), p, HALL_SLOT, 0.0, Vector2(36, 28))
			glow(p + Vector2(0, 8), 44.0, Color(1.0, 0.2, 0.25, 0.3))
			_watch(p, Vector2(4, 28))
		"ribs":
			add_prop(md("ribs"), p, HALL_SLOT, 0.0, Vector2(236, 96))
			for x in [-70.0, 0.0, 70.0]:
				lamp(p + Vector2(x, 60.0))
				_watch(p, Vector2(x + 10.0, 62.0))
		"crane":
			add_prop(md("crane"), p, HALL_SLOT, 0.0, Vector2(26, 20))
		"crates":
			add_prop(["vx_int_crate_2x2", "vx_int_crates", "vx_int_cargo_box"][int(p.x) % 3], p, HALL_SLOT, 0.0, Vector2(32, 24))
		"cart":
			add_prop("vx_int_fuel_cart", p, HALL_SLOT, 0.0, Vector2(26, 16))
		"loader":
			add_prop("vx_int_loader_bot", p, HALL_SLOT, 0.0, Vector2(20, 16))
		"seats":
			var tb: String = md("table")
			add_prop(tb, p, HALL_SLOT, 0.0, Vector2(30, 14))
			for s in [-1.0, 1.0]:
				add_spot("sit", p + Vector2(s * 11.0, 1.0), 0.0 if s < 0 else PI, 1)
		"table":
			add_prop(md("war_table"), p, HALL_SLOT, 0.0, Vector2(100, 52))
			tables.append(p)
			add_display(p + Vector2(0, 26), {"kind": "war_table", "key": ""}, 0, "none", 0.0, 0.0, false, Vector2.ZERO)
			glow(p, 120.0, Color(gl.r, gl.g, gl.b, 0.34))
			for s in [Vector2(-60, 0), Vector2(60, 4), Vector2(-28, -36), Vector2(28, -36)]:
				_watch(p, s)
		"map":
			add_prop("vx_int_screen", p + Vector2(0, -4), HALL_SLOT, 0.0, Vector2.ZERO)
		"helm":
			add_prop(md("helm"), p, HALL_SLOT, 0.0, Vector2(24, 46))
			glow(p, 60.0, Color(gl.r, gl.g, gl.b, 0.3))
			add_spot("watch", p + Vector2(-22, 0), 0.0, 1)
		"admiral":
			add_static(md("dais"), p, HALL_SLOT, 0.0, 0.5, -8000.0)
			add_prop(md("chair"), p + Vector2(-16, 0), HALL_SLOT, 0.0, Vector2(18, 18), DAIS_Z)
			admiral = p + Vector2(17, 8)
			solids.append(Rect2(admiral - Vector2(7, 6), Vector2(14, 12)))
			add_display(admiral + Vector2(0, 12), {"kind": "admiral", "key": ""}, 0, "none", 0.0, 0.0, false, Vector2.ZERO)
			lamp(p + Vector2(0, 26))

const MAP := {"table": ["desk", "War table"], "admiral": ["desk", "The admiral"], "harbour": ["desk", "Harbour master"], "board": ["desk", "Job board"],
	"core": ["service", "Engine core"], "rail_gun": ["service", "Broadside gun"]}

func map_pois(f: int) -> Array:
	var out: Array = []
	for m in deck.marks:
		if int(m[1]) == f and MAP.has(m[0]):
			out.append({"p": at(f, m[2], m[3]) + Vector2(0, T), "kind": MAP[m[0]][0], "name": MAP[m[0]][1], "minor": MAP[m[0]][0] == "service"})
	return out

# ------------------------------------------------------------------- moving

func _process(dt: float):
	super(dt)
	if g == null or g.get("msiege") == null:
		return
	if stops == null:
		stops = StoryStops.new(self)
	stops.step(dt)
	if g.msiege.countdown() < 0.0:
		if g.msiege.jolt > 0.0 and calm.is_empty():
			calm = [lamp_col, lamp_k]
		if not calm.is_empty():
			# a hit outside: the lamps dip
			lamp_k = float(calm[1]) * (1.0 - 0.6 * clampf(g.msiege.jolt, 0.0, 1.0))
		return
	if calm.is_empty():
		calm = [lamp_col, lamp_k]
	if alarm == 0.0:
		for n in crowd.npcs:
			n.speed = float(n.speed) * 2.2       # everyone runs for the pods
			if str(n.state) in ["act", "talk"]:
				n.t = 0.0
	alarm += dt
	var beat := 0.5 + 0.5 * sin(alarm * 5.0)
	lamp_col = (calm[0] as Color).lerp(ALARM, minf(1.0, alarm * 1.5))
	lamp_k = float(calm[1]) * (0.35 + 1.1 * beat)

## Fires on the decks, more of them as the time runs out.
func _draw_fires(v):
	var ls: Array = lamps[fl]
	var n := mini(ls.size(), 3 + int(alarm / 5.0))
	for i in range(n):
		var p: Vector2 = ls[(i * 7 + 3) % ls.size()] + Vector2(18.0 * (1.0 if i % 2 == 0 else -1.0), -14.0)
		if not visible_at(p, 90.0):
			continue
		for j in range(2):
			Blasts.flame(v, p + Vector2(j * 11.0 - 5.0, j * 4.0), t + i * 0.31 + j * 0.4, 0.55 + 0.15 * sin(t * 3.0 + i + j), i * 1.3 + j, floor_z(p), p.y + 6.0 + j)
		v.add_light(p, floor_z(p) + 20.0, 120.0, Color(1.0, 0.5, 0.18), 1.2 + 0.3 * sin(t * 12.0 + i))

func draw_more(v):
	if fl == 0:
		wonders.draw(v)
	if alarm > 0.0:
		_draw_fires(v)
	if stops != null:
		stops.draw(v)
	var gl: Color = GLOW[fac]
	var fs: Dictionary = FStyle.SHIPS[fac]
	for pd in pads:
		if fl != 0 or not visible_at(pd.p, 160.0):
			continue
		# yours on the first pad, the fleet's own on the others
		var m := "vx_ship_" + str(g.db.hull(int(g.S.hull_id)).key) if int(pd.i) == 0 else str(fs.gunship if int(pd.i) == 1 else fs.interceptor)
		var s = v.sprite(m)
		if s != null:
			var long: float = Voxel.dims(s).x * V
			v.put(m, pd.p, 0.0, minf(1.0 if int(pd.i) == 0 else 1.6, PARK / long), v.engines(DECK_TINT, v.ENGINES_IDLE), 10.0, (pd.p as Vector2).y + 30.0)
	for c in cores:
		if int(c.fl) == fl and visible_at(c.p, 120.0):
			_draw_core(v, c.p)
	if fl != 1:
		return
	for p in tables:
		if not visible_at(p, 120.0):
			continue
		v.put(md("holo"), p, 0.0, 1.0, tint(HALL_SLOT), 21.0 + sin(t * 1.4) * 1.2, (p as Vector2).y + 27.0)
		v.add_light(p, 50.0, 130.0, gl, 0.8 + 0.12 * sin(t * 2.3))
	if admiral != Vector2.INF and visible_at(admiral, 60.0):
		var d: Vector2 = player.p - admiral
		var face := d.angle() if d.length() < 90.0 else 0.0
		var who := Cast.key_of(g.people.name_of(g.people.admiral_of(fac)))
		if who != "":
			Cast.meet(v, who, admiral, DAIS_Z, admiral.y + 0.2, player.p, t, 1.2)
			return
		v.put(_admiral_model(), admiral, face, 1.3, tint(HALL_SLOT), DAIS_Z, admiral.y + 0.2)

func _admiral_model() -> String:
	return {"concord": "vx_foe_guard_boss_idle", "vharr": "vx_foe_husk_boss_idle", "rust": "vx_foe_rust_boss_idle"}[fac]

## Concord: rings turning round a lit column. Vharr: the heart beats. Rust:
## the furnace glows and its flywheel turns.
func _draw_core(v, p: Vector2):
	var gl: Color = GLOW[fac]
	var beat := 0.5 + 0.5 * sin(t * 2.2)
	match fac:
		"vharr":
			var b := pow(maxf(0.0, sin(t * 3.0)), 6.0) + 0.6 * pow(maxf(0.0, sin(t * 3.0 - 0.9)), 6.0)
			beat = b
			v.put(md("core"), p, 0.0, 1.0 + 0.07 * b, tint(HALL_SLOT), 12.0, p.y + 34.0)
		"rust":
			v.put(md("core"), p, t * 0.9, 1.0, tint(HALL_SLOT), 42.0, p.y + 34.0)
		_:
			v.put(md("core"), p, t * 0.5, 1.0, tint(HALL_SLOT), 20.0 + sin(t) * 2.0, p.y + 34.0)
			v.put(md("core"), p, -t * 0.7, 0.8, tint(HALL_SLOT), 44.0 - sin(t) * 2.0, p.y + 34.1)
	v.add_light(p + Vector2(0, 24), 40.0, 190.0, gl, 0.7 + 0.5 * beat)

# --------------------------------------------------------------- what you do

func enter_floor(f: int):
	super(f)
	if f == 1 and not greeted and g.get("comms") != null:
		greeted = true
		Desk.greet(g, info)

func interact():
	if near is Dictionary and near.has("item"):
		match str(near.item.kind):
			"story_stop":
				stops.use(near)
				return
			"war_table":
				open_modal(Desk.WarTable.new(g, self))
				return
			"admiral":
				open_modal(Desk.Admiral.new(g, self))
				return
			"harbour":
				open_modal(Desk.Harbour.new(g, self))
				return
	super()
