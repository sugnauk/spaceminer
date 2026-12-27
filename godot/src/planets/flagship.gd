extends RefCounted
## Flagship stores on open ground (outposts): there is room out here, so a
## store is a whole building you walk into, laid out like the station shops
## but several times the size, round something worth crossing the yard for.
##
##   * arms   a gun house's hall: a giant revolver turning on its plinth,
##            the house's range in glass cases, walls of rifles and
##            ammunition behind the counter, three firing lanes in the west
##            wing, and in the east wing the local gunsmith's forge, selling
##            what is made here and nowhere else (local_makes.gd);
##   * yard   a ship maker's yard: two small ships full size on lit stands,
##            each with its own sales terminal, scale models of the medium
##            ones, the maker's showpiece, a hull half built under a
##            travelling crane, and ship upgrades at the parts counter;
##   * suits, food   the armour hall and the food hall (flagship_halls.gd).
##
## Two halves, like city_depth.gd: static functions called by surface_gen.gd
## while the map is built (the layouts are in tiles from a store's north-west
## corner and match the floors painted in the kit), and one instance per
## scene (surface.gd `store`) that hangs the signs, picks the ships, and
## draws the floors (under the cast shadows) and everything that moves.
## Models: art/voxel/pipeline/flagship.py (vx_fs_*).

const Gen := preload("res://src/planets/surface_gen.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Signs := preload("res://src/stations/shop_signs.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Energy := preload("res://src/art/energy.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const Voxel := preload("res://src/art/voxel.gd")
const Halls := preload("res://src/planets/flagship_halls.gd")
const SalesDepth := preload("res://src/stations/sales_depth.gd")

const T := 24.0
const V := 1.5
const ARMS := Vector2i(28, 17)          # the stores in tiles
const YARD := Vector2i(38, 26)
const FLOOR_CH := 6.0                   # voxels of a floor under its paving
const STAND_Z := 5.0                    # a ship stand's deck
const ARMS_SLOT := 48                   # livery slots nothing else uses at an outpost
const YARD_SLOT := 55
## Each gun house's colour on its hall.
const HOUSE_COL := {"kessler": "#a8323a", "atlas": "#3f7d4f", "rust": "#c4622a", "vharr": "#8e1626", "gilded": "#c89632",
	"umbra": "#6a3fa0", "wartech": "#c42a2a", "optimus": "#d9a512", "helix": "#1fa8c4", "corvane": "#2f4a96"}
const MAKER_COL := {"optimus": "#e0a80a", "atlas": "#3f7d4f", "corvane": "#2f4a96", "wartech": "#c42a2a", "helix": "#1fa8c4", "umbra": "#6a3fa0"}

# ---- the gun hall's layout, in tiles
const HERO := Vector2(14.0, 9.6)
const CASES := [Vector2(9.0, 6.6), Vector2(19.0, 6.6), Vector2(8.8, 9.6), Vector2(19.2, 9.6), Vector2(9.0, 12.6)]      # a house makes five guns
const RACKS := [Vector2(19.0, 12.6), Vector2(11.5, 6.1), Vector2(16.5, 6.1)]
const MAGS := [Vector2(9.0, 3.3), Vector2(10.4, 3.3), Vector2(17.6, 3.3), Vector2(19.0, 3.3)]
const LANES := [1.4, 3.6, 5.8]
const FORGE := Vector2(26.0, 2.7)
const LOCALS := [Vector2(23.0, 9.2), Vector2(26.0, 9.2), Vector2(23.0, 11.8), Vector2(26.0, 11.8), Vector2(24.5, 14.2)]
# ---- the ship yard's
const STANDS := [Vector2(8.4, 10.3), Vector2(15.4, 20.1)]
const TERMS := [Vector2(16.0, 13.6), Vector2(8.0, 23.4)]
const MODELS := [Vector2(18.6, 8.2), Vector2(21.6, 8.2), Vector2(20.1, 10.8)]
const PARTS := [Vector2(2.0, 3.1), Vector2(4.4, 3.1), Vector2(6.8, 3.1), Vector2(9.2, 3.1), Vector2(11.6, 3.1)]
const BERTH := Vector2(31.3, 14.9)
const BERTH_R := Rect2(25.4, 5.2, 11.8, 19.8)
const GANTRY_Y := 9.4
const WELDERS := [[Vector2(27.7, 19.4), false], [Vector2(34.9, 18.6), true], [Vector2(27.6, 12.2), false], [Vector2(35.0, 11.6), true]]

# =================================================================== the map

static func _p(o: Vector2i, q: Vector2) -> Vector2:
	return (Vector2(o) + q) * T

static func _put(m: Dictionary, model: String, p: Vector2, solid := Vector2.ZERO, slot := 0, sc := 1.0, ang := 0.0):
	Gen._prop(m, model, p, ang, sc, solid, slot)

## A wall prop that hangs or sorts apart: row is what it sorts by, z how high
## it hangs (world units).
static func _hang(m: Dictionary, model: String, p: Vector2, row: float, z: float, slot := 0, sc := 1.0):
	Gen._prop(m, model, p, 0.0, sc, Vector2.ZERO, slot)
	m.props[-1].append_array([row, z])

static func _dais(m: Dictionary, r: Rect2i):
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			m.surf[Gen.idx(x, y)] = Gen.SURF_DAIS

static func _wall(m: Dictionary, x: float, y: float, w: float, h: float):
	m.solids.append(Rect2(x, y, w, h))

## The ground a store needs, flat, with room to walk round it.
static func plan(m: Dictionary, kind: String, o: Vector2i):
	var sz := size(kind)
	Gen._stamp(m, Rect2i(o - Vector2i(2, 2), sz + Vector2i(4, 5)), 2, Gen.SURF_GROUND)
	Gen._stamp(m, Rect2i(o - Vector2i(1, 1), sz + Vector2i(2, 3)), 2, Gen.SURF_PLAZA)
	m.stores = m.get("stores", []) + [{"kind": kind, "o": o, "r": Rect2(Vector2(o) * T, Vector2(sz) * T)}]

static func size(kind: String) -> Vector2i:
	return {"arms": ARMS, "yard": YARD, "suits": Halls.SUITS, "food": Halls.FOOD}[kind]

static func build(m: Dictionary, site: Dictionary):
	for s in m.stores:
		match str(s.kind):
			"arms":
				_arms(m, s, site)
			"yard":
				_yard(m, s, site)
			"suits":
				Halls.suits(m, s)
			"food":
				Halls.food(m, s)

## Back wall bays from tile x0, 64 voxels (4 tiles) each.
static func _bays(m: Dictionary, o: Vector2i, x0: float, names: Array, slot: int):
	for i in range(names.size()):
		var p := _p(o, Vector2(x0 + 2.0 + 4.0 * i, 0.3))
		_put(m, "vx_fs_wall_" + str(names[i]), p, Vector2(96, 14), slot)

## A side wall or partition running south from tile (x, y), n pieces of 4 tiles.
static func _run(m: Dictionary, o: Vector2i, model: String, x: float, y: float, n: int, slot: int):
	for i in range(n):
		_put(m, model, _p(o, Vector2(x, y + 2.0 + 4.0 * i)), Vector2(8, 96), slot)

static func _stand(m: Dictionary, zone: String, n: int, p: Vector2, pick: String, base := ""):
	if not m.has("shop_stands"):
		m.shop_stands = []
	var d := {"p": p, "zone": zone, "n": n, "pick": pick}
	if base != "":
		d["base"] = base
	m.shop_stands.append(d)

static func _arms(m: Dictionary, s: Dictionary, site: Dictionary):
	var o: Vector2i = s.o
	var r: Rect2 = s.r
	var sl := ARMS_SLOT
	_dais(m, Rect2i(o + Vector2i(7, 0), Vector2i(14, 5)))
	# walls: scarred plate behind the range, rifles, the sign's panel, ammunition
	_bays(m, o, 0.0, ["plain"], sl)
	_bays(m, o, 4.0, ["guns"], sl)
	_put(m, "vx_fs_wall_sign", _p(o, Vector2(14, 0.3)), Vector2(288, 14), sl)
	_bays(m, o, 20.0, ["ammo"], sl)
	_bays(m, o, 24.0, ["plain"], sl)
	_run(m, o, "vx_fs_side", 0.2, 0.6, 2, sl)
	_run(m, o, "vx_fs_side_low", 0.2, 8.6, 2, sl)
	_run(m, o, "vx_fs_side", 27.8, 0.6, 2, sl)
	_run(m, o, "vx_fs_side_low", 27.8, 8.6, 2, sl)
	# glass between the wings, open towards the doors
	_run(m, o, "vx_fs_glass", 7.0, 0.8, 1, sl)
	_run(m, o, "vx_fs_glass", 7.0, 5.0, 1, sl)
	_run(m, o, "vx_fs_glass", 21.0, 0.8, 1, sl)
	_run(m, o, "vx_fs_glass", 21.0, 5.0, 1, sl)
	# the front: show windows either side of a wide way in, a second door to the forge
	for x in [2.3, 6.8, 9.6, 18.4, 21.2]:
		_put(m, "vx_fs_window", _p(o, Vector2(x, 16.7)), Vector2(108, 18), sl)
	for x in [11.6, 16.4, 23.3, 27.4]:
		_put(m, "vx_fs_pylon", _p(o, Vector2(x, 16.9)), Vector2(22, 18), sl)
		m.lamps.append(_p(o, Vector2(x, 17.8)))
	# the counter on the stage, its keepers behind it
	var till := _p(o, Vector2(14, 2.7))
	_put(m, "vx_sh_counter", till, Vector2(51, 18), sl)
	_put(m, "vx_sh_counter_lid", till, Vector2.ZERO, sl)
	m.props[-1].append(till.y + 0.4)
	for x in [9.0, 19.0]:
		_put(m, "vx_sh_ammo_wall", _p(o, Vector2(x, 1.1)), Vector2(48, 12), sl)
	m.kiosks.append({"kind": "sf_shop", "zone": "guns", "p": till, "label": "Gun hall · the whole house range", "model": "vx_sh_counter", "store": true,
		"room": Rect2(r.position + Vector2(7, 0) * T, Vector2(14, 17) * T)})
	m.staff = m.get("staff", []) + [{"p": till + Vector2(-9, -18), "zone": "guns"}, {"p": _p(o, Vector2(8.0, 6.4)), "zone": "guns", "face": 0.4},
		{"p": _p(o, Vector2(23.0, 5.0)), "zone": "guns", "smith": true, "face": -0.5}, {"p": _p(o, Vector2(6.3, 12.4)), "zone": "guns", "face": PI}]
	for i in range(MAGS.size()):
		_stand(m, "guns", i, _p(o, MAGS[i]), "mag")
	for i in range(CASES.size()):
		_stand(m, "guns", i, _p(o, CASES[i]), "gun", "case")
	# the centrepiece
	var c := _p(o, HERO)
	_put(m, "vx_fs_plinth", c, Vector2(128, 78), sl)
	m.lamps.append(c + Vector2(0, 40))
	# more of the range to look at, somewhere to sit
	for q in RACKS:
		_put(m, "vx_fs_carousel", _p(o, q), Vector2(62, 22), sl)
	for sg in [-1.0, 1.0]:
		_put(m, "vx_decor_sofa", _p(o, Vector2(14.0 + sg * 3.4, 14.4)), Vector2(44, 16), sl)
		_put(m, "vx_int_planter_big", _p(o, Vector2(14.0 + sg * 6.2, 15.0)), Vector2(28, 14))
	# the firing lanes
	_put(m, "vx_fs_booth", _p(o, Vector2(3.6, 10.9)), Vector2(162, 16), sl)
	for q in [Vector2(1.2, 14.8), Vector2(5.6, 14.9)]:
		_put(m, "vx_sh_nade_crate", _p(o, q), Vector2(20, 14), sl)
	# the gunsmith's forge
	_put(m, "vx_fs_forge", _p(o, FORGE), Vector2(78, 42), sl)
	_put(m, "vx_fs_anvil", _p(o, Vector2(24.2, 5.6)), Vector2(24, 14), sl)
	_put(m, "vx_fs_barrels", _p(o, Vector2(22.6, 2.0)), Vector2(46, 16), sl)
	m.lamps.append(_p(o, FORGE + Vector2(-0.6, 1.6)))
	var bench := _p(o, Vector2(26.3, 7.9))
	_put(m, "vx_fs_lathe", bench, Vector2(66, 22), sl)
	var ws := _p(o, Vector2(22.6, 7.6))
	_put(m, "vx_int_kiosk_brand", ws, Vector2(16, 10), sl)
	m.kiosks.append({"kind": "sf_workshop", "zone": "guns", "p": ws, "label": str(site.get("workshop", "Local workshop")) + " · local makes, sold only here", "model": "vx_int_kiosk_brand", "store": true,
		"room": Rect2(r.position + Vector2(21, 0) * T, Vector2(7, 17) * T)})
	for i in range(LOCALS.size()):
		_stand(m, "guns", i, _p(o, LOCALS[i]), "local")
	# customers
	_folk(m, Rect2(_p(o, Vector2(10.6, 12.5)), Vector2(7.0, 1.2) * T), 3)
	_folk(m, Rect2(_p(o, Vector2(1.0, 11.8)), Vector2(5.4, 1.8) * T), 1)

static func _folk(m: Dictionary, z: Rect2, n: int):
	m.npc_zones.append(z)
	for i in range(n):
		m.npcs.append(z.position + z.size * Vector2((i + 0.5) / n, 0.3 + 0.4 * (i % 2)))

static func _yard(m: Dictionary, s: Dictionary, site: Dictionary):
	var o: Vector2i = s.o
	var r: Rect2 = s.r
	var sl := YARD_SLOT
	_dais(m, Rect2i(o, Vector2i(38, 4)))
	for i in range(9):
		_put(m, "vx_fs_wall_yard" + ("_v2" if i % 3 == 1 else ""), _p(o, Vector2(2.0 + 4.0 * i + (2.0 if i == 8 else 0.0), 0.3)), Vector2(96, 14), sl)
	_put(m, "vx_fs_wall_yard", _p(o, Vector2(34.0, 0.25)), Vector2.ZERO, sl)
	_run(m, o, "vx_fs_side", 0.2, 0.6, 1, sl)
	_run(m, o, "vx_fs_side_low", 0.2, 4.6, 3, sl)
	_run(m, o, "vx_fs_side_low", 0.2, 21.6, 1, sl)
	_run(m, o, "vx_fs_side", 37.8, 0.6, 1, sl)
	_run(m, o, "vx_fs_side_low", 37.8, 4.6, 5, sl)
	# the front rail, open where the painted way comes in, and a west gate
	for i in range(5):
		_put(m, "vx_fs_rail", _p(o, Vector2(2.2 + 4.0 * i, 25.8)), Vector2(96, 8), sl)
	for i in range(3):
		_put(m, "vx_fs_rail", _p(o, Vector2(27.6 + 4.0 * i, 25.8)), Vector2(96, 8), sl)
	for q in [Vector2(22.4, 25.8), Vector2(25.9, 25.8), Vector2(0.2, 16.9), Vector2(0.2, 21.2)]:
		_put(m, "vx_fs_pylon", _p(o, q), Vector2(22, 18), sl)
		m.lamps.append(_p(o, q + Vector2(0, 0.9)))
	# the parts counter, west along the stage
	for x in [2.4, 6.8, 11.2]:
		_put(m, "vx_sh_parts_wall", _p(o, Vector2(x, 0.95)), Vector2(48, 12), sl)
	var pt := _p(o, Vector2(4.6, 1.5))
	_put(m, "vx_int_counter", pt, Vector2(50, 14), sl)
	m.kiosks.append({"kind": "sf_shop", "zone": "outfit", "p": pt, "label": "Parts counter · ship upgrades", "model": "vx_int_counter", "store": true,
		"room": Rect2(r.position, Vector2(13, 4.6) * T)})
	for i in range(PARTS.size()):
		_stand(m, "outfit", i, _p(o, PARTS[i]), "")
	# the sales desk under the maker's name
	var desk := _p(o, Vector2(19.0, 2.6))
	_put(m, "vx_fs_desk", desk, Vector2(106, 18), sl)
	m.kiosks.append({"kind": "sf_showroom", "zone": "yard", "p": desk, "label": str(site.get("maker", "Ship")) + " yard · small and medium ships", "model": "vx_fs_desk", "store": true, "room": r})
	m.staff = m.get("staff", []) + [{"p": desk + Vector2(-18, -18), "zone": "yard"}, {"p": desk + Vector2(24, -18), "zone": "yard"}, {"p": pt + Vector2(0, -16), "zone": "outfit"},
		{"p": _p(o, TERMS[0] + Vector2(1.0, 0.2)), "zone": "yard"}, {"p": _p(o, Vector2(28.6, 22.6)), "zone": "outfit", "face": -PI * 0.4}]
	# the east end of the stage: engines and the maker's showpiece
	_put(m, "vx_fs_engine", _p(o, Vector2(26.6, 2.3)), Vector2(56, 30), sl)
	_put(m, "vx_sl_show_" + str(site.get("maker", "Optimus")).to_lower(), _p(o, Vector2(31.4, 2.2)), Vector2(74, 44), sl)
	_put(m, "vx_fs_engine", _p(o, Vector2(35.7, 2.3)), Vector2(56, 30), sl)
	# full-size ships: what stands on them is picked by the scene
	m.hulls = []
	for i in range(STANDS.size()):
		var c := _p(o, STANDS[i])
		m.hulls.append({"p": c, "i": i})
		# an oval, as four boxes: you can walk close round it
		for b in [Vector2(332, 104), Vector2(270, 168), Vector2(190, 216), Vector2(90, 240)]:
			_wall(m, c.x - b.x * 0.5, c.y - b.y * 0.5, b.x, b.y)
		var tp := _p(o, TERMS[i])
		_put(m, "vx_sl_term", tp, Vector2(20, 12), sl)
		m.kiosks.append({"kind": "sf_showroom", "zone": "yard", "hull": i, "p": tp, "label": "", "model": "vx_sl_term", "store": true})
	for q in [Vector2(2.0, 5.6), Vector2(15.6, 5.6), Vector2(8.2, 16.6), Vector2(22.4, 16.0)]:
		_put(m, "vx_sl_mast", _p(o, q), Vector2(18, 12), sl)
	for q in [Vector2(23.0, 8.0), Vector2(23.0, 13.0), Vector2(23.0, 20.0)]:
		_put(m, "vx_sl_post", _p(o, q), Vector2(10, 8), sl, 1.4)
	for i in range(MODELS.size()):
		_stand(m, "yard", i, _p(o, MODELS[i]), "hull", "berth")
	# the lounge on its timber deck
	_put(m, "vx_decor_sofa", _p(o, Vector2(3.6, 18.5)), Vector2(44, 16), sl)
	_put(m, "vx_decor_table_round", _p(o, Vector2(3.6, 20.2)), Vector2(18, 14))
	_put(m, "vx_decor_sofa", _p(o, Vector2(3.6, 23.2)), Vector2(44, 16), sl)
	_put(m, "vx_int_planter_big", _p(o, Vector2(2.2, 24.6)), Vector2(28, 14))
	# the build berth, railed off: nobody walks under the crane
	_wall(m, r.position.x + BERTH_R.position.x * T, r.position.y + BERTH_R.position.y * T, BERTH_R.size.x * T, BERTH_R.size.y * T)
	for q in [Vector2(31.3, 9.4), Vector2(31.3, 14.6), Vector2(31.3, 19.4)]:
		_put(m, "vx_fs_cradle", _p(o, q), Vector2.ZERO, sl, 1.4)
	_put(m, "vx_fs_plates", _p(o, Vector2(28.6, 23.2)), Vector2.ZERO, sl)
	_put(m, "vx_fs_engine", _p(o, Vector2(34.0, 23.2)), Vector2.ZERO, sl)
	m.lamps.append(_p(o, Vector2(31.3, 22.0)))
	_folk(m, Rect2(_p(o, Vector2(16.6, 11.9)), Vector2(6.0, 2.0) * T), 1)
	_folk(m, Rect2(_p(o, Vector2(1.4, 21.2)), Vector2(4.2, 1.2) * T), 1)

# ================================================================= the scene

var sc                                   # surface.gd
var g
var floors: Node2D                       # drawn between the ground and the cast shadows
var ships: Array = []                    # {p, model, k, hull}
var staff: Array = []
var arms := {}
var yard := {}
var maker := ""
var halls                                # the armour and food halls (flagship_halls.gd)

func _init(scene):
	sc = scene
	g = sc.g
	for s in sc.map.stores:
		if str(s.kind) == "arms":
			arms = s
		elif str(s.kind) == "yard":
			yard = s
	halls = Halls.new(self)
	floors = Voxel.new(null)
	floors.show_behind_parent = false
	floors.draw_fn = _draw_floors

## Once the scene's props are in: liveries, signs, ships.
func setup():
	floors.material = sc.vox.material       # the same sun, tints and lamps
	floors.view_tan = sc.vox.view_tan
	staff = (sc.map.get("staff", []) as Array).duplicate(true)
	halls.setup()
	if not arms.is_empty():
		var it = Items.new(g)
		it.city = true
		it.outpost = true
		var h: String = it.house()
		sc.vox.set_tint(ARMS_SLOT, Color(str(HOUSE_COL.get(h, "#a8323a"))))
		_sign(Signs.model(str(Items.GunData.HOUSES[h].name)), _p(arms.o, Vector2(14, 0.8)), 24.0 * V, 1.7)
		_sign(Signs.model("LOCAL WORKSHOP"), _p(arms.o, Vector2(22.7, 0.8)), 40.0 * V, 1.0)
		_mat(Signs.model(str(Items.GunData.HOUSES[h].name)), _p(arms.o, Vector2(14, 18.0)))
	if not yard.is_empty():
		maker = g.sites.capitals.maker(int(sc.site.get("si", 0)))
		sc.vox.set_tint(YARD_SLOT, Color(str(MAKER_COL.get(maker.to_lower(), "#e0a80a"))))
		var halves: Array = SalesDepth.sign_parts(maker.to_lower())
		var half_w: float = SalesDepth.sign_half(sc.vox.sprite(halves[0])) * V * 1.7
		for i in range(2):
			_sign(halves[i], _p(yard.o, Vector2(19.0, 0.8)) + Vector2((i - 0.5) * half_w, 0), 30.0 * V, 1.7, YARD_SLOT)
		_sign(Signs.model("OUTFITTER"), _p(yard.o, Vector2(6.8, 0.8)), 42.0 * V, 1.0)
		var small := range_of(g, maker, "S")
		for i in range(mini(small.size(), (sc.map.hulls as Array).size())):
			var hd: Dictionary = g.db.hull(int(small[i]))
			ships.append({"p": sc.map.hulls[i].p, "model": "vx_ship_" + str(hd.key), "k": ShipLayout.hull_k("S"), "hull": int(small[i])})
			for k in sc.kiosks:
				if k.has("hull") and int(k.hull) == i:
					k.hull = int(small[i])
					k.label = "%s · ₢%s" % [str(hd.name), g.fmt(float(hd.price))]

func _sign(model: String, p: Vector2, z: float, k: float, slot := 0):
	sc.props.append([model, p, 0.0, k, slot, Vector2.ZERO, p.y, z])

func _mat(model: String, p: Vector2):
	sc.props.append([model + "_mat", p, 0.0, 1.0, 0, Vector2.ZERO, p.y - 60.0, 0.0])

## Ships of a class a yard sells: the maker's own first, then the others'.
static func range_of(g, mk: String, cls: String) -> Array:
	var own: Array = []
	var rest: Array = []
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		if str(h.get("cls", "")) != cls or int(h.get("price", 0)) <= 0 or g.laurels.earned_only(i):
			continue
		(own if g.sites.capitals.maker_builds(mk, i) else rest).append(i)
	return own + rest

func _tint(slot: int, flash := 0.0) -> Color:
	return Color(float(slot) / 255.0, 0, flash, 1)

func _in(p: Vector2, r: float) -> bool:
	return sc.visible_at(p, r)

func _draw_floors(v):
	halls.draw_floors(v)
	for q in [[arms, "vx_fs_floor_arms", ARMS_SLOT], [yard, "vx_fs_floor_yard", YARD_SLOT]]:
		if (q[0] as Dictionary).is_empty():
			continue
		var r: Rect2 = q[0].r
		var c := r.get_center()
		if sc.view_rect.grow(120.0).intersects(r):
			v.put(q[1], c, 0.0, 1.0, _tint(q[2]), sc.ground_lift(r.position + Vector2(20, r.size.y - 20)) - FLOOR_CH * V, r.position.y - 40.0)
	for s in ships:
		if _in(s.p, 220.0):
			v.put("vx_fs_stand", s.p, 0.0, 1.0, _tint(YARD_SLOT), sc.ground_lift(s.p), s.p.y)

## Shadows on the floors: the ships, the staff, what swings from the crane.
func shade(ci: CanvasItem):
	var vt: float = sc.vox.view_tan
	for s in ships:
		if _in(s.p, 220.0):
			var at: Vector2 = s.p - Vector2(0, (sc.ground_lift(s.p) + STAND_Z * V) * vt) + Vector2(14, 22)
			ci.draw_texture_rect(sc.blob(), Rect2(at - Vector2(170, 92), Vector2(340, 184)), false, Color(1, 1, 1, 1))
	for k in staff:
		if _in(k.p, 30.0):
			sc._shadow(k.p, 11.0)
	halls.shade()
	if not yard.is_empty() and _in(_p(yard.o, BERTH), 260.0):
		var b: Vector2 = _p(yard.o, BERTH) - Vector2(0, sc.ground_lift(_p(yard.o, BERTH)) * vt)
		ci.draw_texture_rect(sc.blob(), Rect2(b + Vector2(20, 26) - Vector2(105, 165), Vector2(210, 330)), false, Color(1, 1, 1, 1))

func draw(v):
	var t: float = sc.t
	for k in staff:
		if not _in(k.p, 30.0):
			continue
		if not k.has("folk"):
			k["folk"] = Folk.make("engineer" if k.get("smith", false) or str(k.zone) == "outfit" else Folk.keeper_job(str(k.zone)), int(k.p.x + k.p.y))
		Folk.keeper(v, k, sc.ground_lift(k.p), k.p.y, t, sc.player.p)
	if not arms.is_empty():
		_draw_arms(v, t)
	if not yard.is_empty():
		_draw_yard(v, t)
	halls.draw(v)

func _draw_arms(v, t: float):
	var o: Vector2i = arms.o
	var c := _p(o, HERO)
	var gl: float = sc.ground_lift(c)
	if _in(c, 140.0):
		v.put("vx_fs_revolver", c, sin(t * 0.22) * 0.55, 1.0, _tint(ARMS_SLOT), gl + 12.0 * V, c.y + 30.0)
		v.add_light(c + Vector2(0, 30), gl + 70.0, 130.0, Color(1.0, 0.82, 0.55), 0.9)
	# targets run down their lanes, stop, and come back
	for i in range(LANES.size()):
		var u := 0.5 - 0.5 * cos(clampf(fposmod(t * 0.11 + i * 0.37, 1.0) * 1.6 - 0.3, 0.0, 1.0) * TAU)
		var p := _p(o, Vector2(LANES[i], lerpf(1.6, 6.2, u)))
		if _in(p, 40.0):
			v.put("vx_fs_target" + ("_v2" if i % 2 == 1 else ""), p, 0.05 * sin(t * 3.0 + i), 1.2, _tint(ARMS_SLOT), sc.ground_lift(p), p.y)
	var f := _p(o, FORGE)
	if _in(f, 80.0):
		var fl := 0.85 + 0.12 * sin(t * 9.0) + 0.08 * sin(t * 23.0)
		v.add_light(f + Vector2(-12, 26), sc.ground_lift(f) + 24.0, 150.0, Color(1.0, 0.46, 0.14), 1.5 * fl)
		for i in range(3):
			var u2 := fposmod(t * 0.35 + i / 3.0, 1.0)
			Energy.puff(v, f + Vector2(-7.0 + 14.0 * u2, -6.0), u2, 0.5 + 0.5 * u2, Energy.NONE, sc.ground_lift(f) + 74.0 + 40.0 * u2, f.y + 12.0)

func _draw_yard(v, t: float):
	var o: Vector2i = yard.o
	for i in range(ships.size()):
		var s: Dictionary = ships[i]
		if not _in(s.p, 220.0):
			continue
		var z: float = sc.ground_lift(s.p) + STAND_Z * V
		var a := 0.1 if i == 0 else PI - 0.1
		var ord: float = s.p.y + 60.0
		v.put(s.model, s.p, a, s.k, v.engines(Color(0, 0, 0, 1), v.ENGINES_IDLE), z + 3.0, ord)
		Gear.draw(v, s.model, s.p, a, s.k, 1.0, 0.0, z, ord)
		v.add_light(s.p + Vector2(0, 40), z + 90.0, 230.0, Color(1.0, 0.92, 0.8), 0.5)
	var b := _p(o, BERTH)
	if not _in(b, 330.0):
		return
	var gl: float = sc.ground_lift(b)
	v.put("vx_fs_frame", b, PI * 0.5, ShipLayout.hull_k("S"), _tint(YARD_SLOT), gl + 14.0, b.y + 70.0)
	# the crane rolls up and down its rails, its trolley across
	var gy := GANTRY_Y + 2.6 * sin(t * 0.09)
	var gp := _p(o, Vector2(31.3, gy))
	v.put("vx_fs_gantry", gp, 0.0, 1.0, _tint(YARD_SLOT), gl, gp.y + 150.0)
	var tp := gp + Vector2(66.0 * sin(t * 0.17), 0)
	v.put("vx_fs_trolley", tp, 0.0, 1.0, _tint(YARD_SLOT), gl + 27.0 * V, gp.y + 149.0)
	for i in range(WELDERS.size()):
		var w: Array = WELDERS[i]
		var p := _p(o, w[0])
		var beat := fposmod(t * 0.23 + i * 0.31, 1.0)
		var on := beat < 0.55
		var turn := (PI if bool(w[1]) else 0.0) + 0.2 * sin(t * 0.5 + i * 1.7)
		v.put("vx_fs_welder" + ("" if int(t * 0.46 + i * 0.62) % 2 == 0 else "_v2"), p, turn, 1.3, _tint(YARD_SLOT), gl, p.y + 80.0)
		if on:
			var tip := p + Vector2(27.0, 0).rotated(turn)
			var j := fposmod(t * 9.0 + i, 1.0)
			Energy.flash(v, tip, float(int(t * 9.0) * 2 + i), j, 0.35, v.energy(Color(0.55, 0.8, 1.0)), gl + 40.0, p.y + 81.0)
			v.add_light(tip, gl + 40.0, 90.0, Color(0.5, 0.75, 1.0), 1.1 * (0.6 + 0.4 * sin(t * 61.0 + i)))
