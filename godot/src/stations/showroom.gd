extends RefCounted
## Physical showrooms (shops stage 1): the station's gun shop and armour
## shop lay their stock out the way a real shop would, Star Citizen style,
## instead of holograms over pedestals. Every display is still an ordinary
## exchange.gd display ({p, item, zone}), so buying, prices and the shop
## panel work as before; this file only says where each item stands and
## draws it in its fitting.
##   Gun shop (KESSLER ARMS): sidearms lie under the glass sales counter,
##     the keeper behind it; big guns stand in the lit slatwall rack on the
##     back wall and the dearest ones in glass vitrines on the shop floor;
##     the ammunition wall behind sells spare magazines for the guns you
##     carry (shops stage 2): an open ammo box each at the wall's foot.
##   Armour shop (IRONHIDE): suit sets stand on lit mannequin plinths, a
##     backpack on a plinth, helmet walls behind, and the suit catalogue at
##     the counter.
## Both shops sit on the mezzanine (row "n"), so their back walls face the
## camera. Models: art/voxel/pipeline/showroom.py (vx_sh_*).
## Stage 4a, the rest of the outfitters floor (FLOOR_SHOPS: they keep the
## ordinary counter and keeper, build_floor() lays out the rest):
##   Barber (FADE & FLUX): two barber stations on the back wall, each hair
##     style on a head on a lit bust.
##   Clothes (NEBULA THREADS): a clothes rail on the back wall, each outfit
##     on a dressed mannequin, the wardrobe mirror by the door.
##   Helmets (HALO HELMS, front row): each helmet on a head on a bust.
##   Pharmacy (MEDI-SPARK, front row): health shots in a lit white cabinet,
##     grenades in an open crate.
## Stage 4b, the food court (FOOD_SHOPS): each dish on its own lit warmer
## in front of the bar, and a grab-and-go fridge of food to take away
## against the back wall.
## Stage 4c, the Shipworks floor (SHIP_SHOPS): real parts instead of
## holograms (models: art/voxel/pipeline/shipworks.py). _ship_shop() gives
## every item a fitting by its kind (fitting()):
##   Outfitters, Rustbanner, Ordnance: parts and ship guns on timber
##     benches, missiles in a cradle, plans on a drafting easel, the
##     fabricator bench itself; a wall of tools or shells behind.
##   Drone Fleets: each craft (and the rover) on a landing pad.
##   Habitat Works, Haulage: scale models on a regolith table.
##   Bolt & Beep: bots on charging docks. Green Thumb: furniture on a low
##     timber platform. Chroma Works: your ship on turntables, each in the
##     scheme it sells (exchange.gd PAINT_SLOTS), under a wall of paint.
## Stage 4d, the concourse (LOBBY_SHOPS), laid out the same way:
##   Yards: each hull in a ship cradle, insurance on benches, the ship
##     directory on its own stand.
##   Contract Hub: a contract desk before a wall of pinned jobs, with sofas
##     to wait on. Back Room: the fence's table, shelves of unmarked goods.
##   Security Office: the booking terminal, evidence lockers, a holding
##     cell and a waiting bench (_law_office()).

## Stage 5, the capital cities' walk-in shops (city_gen.gd _shop()): the same
## walls (city_walls()) and fittings (city_fitting(), draw_stand()) round
## the four display stands surface.gd fills in each shop.

const Items := preload("res://src/stations/shop_items.gd")
const Refit := preload("res://src/core/refit.gd")

const V := 1.5
## Kept in step with showroom.py.
const BAYS := [-10.5, 0.0, 10.5]
const RACK_LIFT := 3.0
const CASE_BED := 8.0
const COUNTER_BED := 6.0
const MANNEQUIN_LIFT := 3.0
## Shops laid out here, and the bases this file draws.
const SHOPS := ["guns", "armour"]
const FLOOR_SHOPS := ["barber", "threads", "helmets", "pharmacy", "cafe", "noodles", "grill", "bar", "food2", "rations",
	"outfit", "outfit2", "gear", "systems", "ordnance", "paint", "fleet", "modules", "haulers", "bots", "decor",
	"contracts", "hidden", "yard", "law"]
const FOOD_SHOPS := ["cafe", "noodles", "grill", "bar", "food2", "rations"]
const SHIP_SHOPS := ["outfit", "outfit2", "gear", "systems", "ordnance", "paint", "fleet", "modules", "haulers", "bots", "decor"]
const LOBBY_SHOPS := ["contracts", "hidden", "yard", "law"]
const FOOD_BED := 8.0
## Stage 4c fittings: base -> [model under the item, its bed (voxels up),
## how wide the item is shown (voxels; 0 = its own size), solid size].
## Kept in step with shipworks.py. "whole": the item is the fitting.
const FITTINGS := {
	"bench": ["vx_sh_stand", 7.0, 0.0, Vector2(24, 14)],
	"pad": ["vx_sh_pad", 2.0, 24.0, Vector2(34, 26)],
	"table": ["vx_sh_model_table", 7.0, 21.0, Vector2(44, 26)],
	"turntable": ["vx_sh_turntable", 4.0, 21.0, Vector2(34, 24)],
	"dais": ["vx_sh_dais", 2.0, 24.0, Vector2(44, 24)],
	"dock": ["vx_sh_bot_dock", 2.0, 0.0, Vector2(28, 20)],
	"berth": ["vx_sh_berth", 4.0, 30.0, Vector2(46, 26)],
	"whole": ["", 0.0, 0.0, Vector2(26, 14)],
	"desk": ["", 0.0, 0.0, Vector2(56, 24)],
}
const BASES := ["rack", "case", "counter", "mannequin", "plinth", "ammo", "bust", "dummy", "cabinet", "crate",
	"bench", "pad", "table", "turntable", "dais", "dock", "berth", "whole", "desk"]
## A head layer starts this high on a character: busts are this tall.
const BUST_TOP := 14.0

static func handles(zone_id: String, north: bool) -> bool:
	return north and SHOPS.has(zone_id)

## A showroom's front: low and open, so its whole floor shows from the
## walkway (the tall shopfronts would hide everything past the counter).
static func front_model(zone_id: String, north: bool) -> String:
	return "vx_int_shopfront_low" if handles(zone_id, north) or (north and FLOOR_SHOPS.has(zone_id)) else ""

## How high the shop's sign hangs over its front (voxels): a Shipworks
## or concourse shop has stock right behind its rail, so its sign sits on the rail.
static func sign_h(zone_id: String) -> float:
	return 2.0 if SHIP_SHOPS.has(zone_id) or LOBBY_SHOPS.has(zone_id) else 26.0

## Lay out shop z (called by exchange.gd build_shop() after its shopfront).
static func build(room, z: int, stock: Array):
	var zd: Dictionary = Items.ZONES[z]
	match str(zd.id):
		"guns":
			_guns(room, z, stock)
		"armour":
			_armour(room, z, stock)

## A point in shop z: tiles across from its west edge, tiles down from its back.
static func _at(room, z: int, lx: float, ly: float) -> Vector2:
	var r: Rect2 = room.shop_rect(z)
	return Vector2(r.position.x + lx * room.T, r.position.y + ly * room.T)

static func _slot(room, z: int) -> int:
	return room.ZONE_SLOT + int(Items.ZONES[z].sector)

## The counter, the keeper behind it and its queue. Returns the counter's
## centre.
static func _counter(room, z: int, model: String, ly: float) -> Vector2:
	var f: int = room.zone_floor(z)
	var r: Rect2 = room.shop_rect(z)
	var till := _at(room, z, 4.0, ly)
	room.add_prop(model, till, _slot(room, z), 0.0, Vector2(52, 18), room.DECK_Z, till.y)
	var kp := till + Vector2(0, -0.95 * room.T)
	room.keepers.append({"p": kp, "zone": z, "fl": f, "room": r.grow(-2.0), "face": PI * 0.5, "state": "idle", "st": 0.0, "inside": false, "z": room.DECK_Z})
	room.solids.append(Rect2(kp - Vector2(10, 6), Vector2(20, 12)))
	# close the gaps beside the counter so nobody walks round behind it
	room.solids.append(Rect2(r.position.x, till.y - 9.0, till.x - 26.0 - r.position.x, 18.0))
	room.solids.append(Rect2(till.x + 26.0, till.y - 9.0, r.end.x - till.x - 26.0, 18.0))
	var q := {"slots": [], "occ": [], "face": -PI * 0.5, "lane": 0, "zone": z}
	for k in range(3):
		q.slots.append(till + Vector2(0.8 * room.T, 17.0 + 13.0 * k))
		q.occ.append(null)
	room.queues[f].append(q)
	return till

static func _browse(room, p: Vector2):
	room.add_spot("browse", p + Vector2(11, 15), -PI * 0.5 - 0.5, 0, p.x + 11)

# ------------------------------------------------------------------- guns

static func _guns(room, z: int, stock: Array):
	var slot := _slot(room, z)
	var sides: Array = []
	var bigs: Array = []
	var other: Array = []
	var mags: Array = []
	for it in stock:
		if str(it.kind) == "mag":
			mags.append(it)
		elif str(it.kind) != "gun":
			other.append(it)
		elif room.g.personal.gun_cls(str(it.key)) == "side":
			sides.append(it)
		else:
			bigs.append(it)
	bigs.sort_custom(func(a, b): return float(room.g.personal.WEAPONS[str(a.key)].price) < float(room.g.personal.WEAPONS[str(b.key)].price))
	# back wall: the rack (west), the counter (middle), the ammo wall (east)
	var rack := _at(room, z, 1.4, 0.0) + Vector2(0, 4.5)
	room.add_prop("vx_sh_gunrack", rack, slot, 0.0, Vector2.ZERO, room.DECK_Z, rack.y)
	room.solids.append(Rect2(rack.x - 24.0, rack.y - 5.0, 48.0, 10.0))
	var ammo := _at(room, z, 6.6, 0.0) + Vector2(0, 4.5)
	room.add_prop("vx_sh_ammo_wall", ammo, slot, 0.0, Vector2.ZERO, room.DECK_Z, ammo.y)
	room.solids.append(Rect2(ammo.x - 24.0, ammo.y - 5.0, 48.0, 10.0))
	for i in range(mini(3, mags.size())):
		var p := ammo + Vector2(float(BAYS[i]) * V, 10.0)
		room.add_display(p, mags[i], z, "ammo", 0.0, 0.0, false, Vector2(14, 8))
		_browse(room, p)
	var till := _counter(room, z, "vx_sh_counter", 1.6)
	room.add_prop("vx_sh_counter_lid", till, slot, 0.0, Vector2.ZERO, room.DECK_Z, till.y + 0.4)
	for i in range(mini(3, sides.size())):
		var p := till + Vector2(float(BAYS[i]) * V, 0)
		room.add_display(p, sides[i], z, "counter", COUNTER_BED, 0.0, false, Vector2.ZERO)
	# the dearest big guns in vitrines, the rest in the rack
	var n_case := clampi(bigs.size() - 3, 1 if bigs.size() >= 2 else 0, 3)
	var in_rack: Array = bigs.slice(0, bigs.size() - n_case)
	var in_case: Array = bigs.slice(bigs.size() - n_case)
	for i in range(in_rack.size()):
		var p := rack + Vector2(float(BAYS[i]) * V, 4.0)
		room.add_display(p, in_rack[i], z, "rack", RACK_LIFT + 14.0, 0.0, false, Vector2.ZERO)
		_browse(room, p)
	var spots := [Vector2(1.6, 2.9), Vector2(6.4, 2.9), Vector2(4.0, 3.9)]
	for i in range(mini(3, in_case.size())):
		var p := _at(room, z, spots[i].x, spots[i].y)
		room.add_prop("vx_sh_case", p, slot, 0.0, Vector2(40, 20), room.DECK_Z, p.y)
		room.add_prop("vx_sh_case_lid", p, slot, 0.0, Vector2.ZERO, room.DECK_Z, p.y + 0.4)
		room.add_display(p, in_case[i], z, "case", CASE_BED + 8.0, 0.0, false, Vector2.ZERO)
		room.lamp(p)
		_browse(room, p)
	for i in range(other.size()):
		var p := _at(room, z, 2.7 + i * 2.6, 4.3)
		room.add_display(p, other[i], z, "pedestal", 9.0, 0.0, true, Vector2(16, 12))
	room.lamp(_at(room, z, 2.0, 1.4))
	room.lamp(_at(room, z, 6.0, 1.4))
	var lc: Color = Items.livery(z)
	room.glow(_at(room, z, 4.0, 3.4), 120.0, Color(lc.r, lc.g, lc.b, 0.14))

# ----------------------------------------------------------------- armour

static func _armour(room, z: int, stock: Array):
	var slot := _slot(room, z)
	for lx in [1.4, 6.6]:
		var w := _at(room, z, lx, 0.0) + Vector2(0, 4.5)
		room.add_prop("vx_sh_helmet_wall", w, slot, 0.0, Vector2.ZERO, room.DECK_Z, w.y)
		room.solids.append(Rect2(w.x - 24.0, w.y - 5.0, 48.0, 10.0))
	var till := _counter(room, z, "vx_int_counter", 1.75)
	var sets: Array = []
	var small: Array = []
	for it in stock:
		match str(it.kind):
			"suitshop":
				# the catalogue is the counter's terminal
				room.add_display(till + Vector2(0, 6), it, z, "none", 0.0, 0.0, false, Vector2.ZERO)
			"suitset":
				sets.append(it)
			_:
				small.append(it)
	var n := mini(4, sets.size())
	for i in range(n):
		var lx := 4.0 + (float(i) - (n - 1) * 0.5) * 1.8
		var p := _at(room, z, lx, 3.3)
		room.add_prop("vx_sh_mannequin", p, slot, 0.0, Vector2(20, 14), room.DECK_Z, p.y)
		room.add_display(p, sets[i], z, "mannequin", MANNEQUIN_LIFT + 22.0, 0.0, false, Vector2.ZERO)
		_browse(room, p)
	for i in range(mini(2, small.size())):
		var p := _at(room, z, 0.8 if i == 0 else 7.2, 2.0)
		room.add_prop("vx_sh_plinth", p, slot, 0.0, Vector2(16, 14), room.DECK_Z, p.y)
		room.add_display(p, small[i], z, "plinth", 6.0, 0.0, false, Vector2.ZERO)
	room.lamp(_at(room, z, 2.0, 2.6))
	room.lamp(_at(room, z, 6.0, 2.6))
	var lc: Color = Items.livery(z)
	room.glow(_at(room, z, 4.0, 3.3), 130.0, Color(lc.r, lc.g, lc.b, 0.14))

# ------------------------------------------------------ stage 4a: floors

## Lay out a FLOOR_SHOPS shop's stock (the counter is already built).
## north: a mezzanine shop (back wall at the top, floor at DECK_Z); else a
## front-row shop seen from behind (back at the bottom, floor at 0).
static func build_floor(room, z: int, stock: Array, north: bool):
	var slot := _slot(room, z)
	var fz: float = room.DECK_Z if north else 0.0
	var lane := 0 if north else 3
	var r: Rect2 = room.shop_rect(z)
	# ly counts tiles in from the shop's back wall (the top of a mezzanine
	# shop, the bottom of a front-row one)
	var at := func(lx: float, ly: float) -> Vector2:
		return Vector2(r.position.x + lx * room.T, (r.position.y + ly * room.T) if north else (r.end.y - ly * room.T))
	var browse := func(p: Vector2):
		room.add_spot("browse", p + Vector2(11, 15 if north else -15), -PI * 0.5 - 0.5 if north else PI * 0.5 + 0.5, lane, p.x + 11)
	var items: Array = []
	for it in stock:
		match str(it.kind):
			"wardrobe":
				var mp: Vector2 = at.call(7.0, 1.2)
				room.add_prop("vx_int_mirror", mp, slot, 0.0, Vector2(18, 8), fz)
				room.add_display(mp + Vector2(0, 6), it, z, "none", 0.0, 0.0, false, Vector2.ZERO)
			"suitshop", "catalogue", "paintshop":
				var tp: Vector2 = at.call(7.0, 3.6 if not north and not SHIP_SHOPS.has(str(Items.ZONES[z].id)) else 1.2)
				room.add_prop("vx_int_terminal", tp, slot, 0.0, Vector2(14, 8), fz)
				room.add_display(tp + Vector2(0, 6), it, z, "none", 0.0, 0.0, false, Vector2.ZERO)
				browse.call(tp)
			_:
				items.append(it)
	var zid := str(Items.ZONES[z].id)
	if FOOD_SHOPS.has(zid):
		zid = "food"
	elif zid == "law":
		_law_office(room, z, items, at, browse, slot, fz)
	elif SHIP_SHOPS.has(zid) or LOBBY_SHOPS.has(zid):
		_ship_shop(room, z, items, at, browse, slot, fz, north)
	match zid:
		"food":
			var fp: Vector2 = at.call(7.25, 0.45)
			room.add_prop("vx_sh_food_fridge", fp, slot, 0.0, Vector2(22, 10), fz, fp.y)
			var n := mini(4, items.size())
			for i in range(n):
				var p: Vector2 = at.call(4.0 + (float(i) - (n - 1) * 0.5) * 1.9, 3.0)
				room.add_prop("vx_sh_food_case", p, slot, 0.0, Vector2(18, 12), fz, p.y)
				room.add_display(p, items[i], z, "food", FOOD_BED, 0.0, false, Vector2.ZERO)
				browse.call(p)
		"barber":
			for lx in [1.2, 6.8]:
				var bp: Vector2 = at.call(lx, 0.55)
				room.add_prop("vx_sh_barber", bp, slot, 0.0, Vector2(24, 12), fz, bp.y)
				room.add_spot("sit", bp + Vector2(0, -2), PI * 0.5, lane, bp.x)
			_busts(room, z, items, at, browse, slot, fz, "bust", 2.9, 6)
		"helmets":
			_busts(room, z, items, at, browse, slot, fz, "bust", 1.9, 6)
		"threads":
			var rp: Vector2 = at.call(2.2, 0.0) + Vector2(0, 4.5)
			room.add_prop("vx_sh_clothes_rail", rp, slot, 0.0, Vector2.ZERO, fz, rp.y)
			room.solids.append(Rect2(rp.x - 24.0, rp.y - 5.0, 48.0, 10.0))
			var n := mini(4, items.size())
			for i in range(n):
				var p: Vector2 = at.call(4.0 + (float(i) - (n - 1) * 0.5) * 1.8, 3.2)
				room.add_prop("vx_sh_mannequin", p, slot, 0.0, Vector2(20, 14), fz, p.y)
				room.add_display(p, items[i], z, "dummy", MANNEQUIN_LIFT, 0.0, false, Vector2.ZERO)
				browse.call(p)
		"pharmacy":
			for i in range(mini(2, items.size())):
				var it: Dictionary = items[i]
				var p: Vector2 = at.call(2.4 + i * 3.2, 2.0)
				var med := str(it.kind) == "medpen"
				room.add_prop("vx_sh_med_cabinet" if med else "vx_sh_nade_crate", p, slot, 0.0, Vector2(24, 12) if med else Vector2(18, 12), fz, p.y)
				room.add_display(p, it, z, "cabinet" if med else "crate", 0.0, 0.0, false, Vector2.ZERO)
				browse.call(p)
	room.lamp(at.call(2.0, 2.4))
	room.lamp(at.call(6.0, 2.4))
	var lc: Color = Items.livery(z)
	room.glow(at.call(4.0, 2.6), 120.0, Color(lc.r, lc.g, lc.b, 0.14))

## The FITTINGS base an item of the Shipworks floor is shown on.
static func fitting(item: Dictionary) -> String:
	match str(item.kind):
		"unit":
			return "pad"
		"groundkit":
			return "pad" if str(item.key) == "rover" else "bench"
		"structure", "hauler":
			return "table"
		"paint":
			return "turntable"
		"decor":
			return "dais"
		"bot":
			return "dock"
		"hull":
			return "berth"
		"missions", "fence":
			return "desk"
		"plan", "missile", "flare", "fabricator", "botchip", "shipdir":
			return "whole"
	return "bench"

## A Shipworks shop: a back wall either side of the counter (mezzanine
## shops), then the stock on its fittings in rows of three.
static func _ship_shop(room, z: int, items: Array, at: Callable, browse: Callable, slot: int, fz: float, north: bool):
	var zid := str(Items.ZONES[z].id)
	if north:
		var wall: String = {"ordnance": "vx_sh_shell_wall", "paint": "vx_sh_paint_wall", "contracts": "vx_sh_job_wall", "hidden": "vx_sh_stash_wall"}.get(zid, "vx_sh_parts_wall")
		for lx in [1.15, 6.85]:
			var w: Vector2 = at.call(lx, 0.0) + Vector2(0, 4.5)
			room.add_prop(wall, w, slot, 0.0, Vector2.ZERO, fz, w.y)
			room.solids.append(Rect2(w.x - 24.0, w.y - 5.0, 48.0, 10.0))
		if zid == "contracts" or zid == "hidden":
			# somewhere to wait: a sofa and a lamp either side of the desk
			for sx in [-1.0, 1.0]:
				var sp: Vector2 = at.call(4.0 + sx * 2.7, 2.4)
				room.add_prop("vx_decor_sofa", sp, 0, 0.0, Vector2(44, 16), fz)
				for k in [-1.0, 1.0]:
					room.add_spot("sit", sp + Vector2(k * 9.0, 3.0), PI * 0.5, 0)
				room.add_prop("vx_decor_lamp_floor", at.call(4.0 + sx * 3.7, 3.7), 0, 0.0, Vector2(10, 8), fz)
	elif zid == "haulers":
		for lx in [1.2, 6.8]:
			var c: Vector2 = at.call(lx, 2.6)
			room.add_prop("vx_int_crate_2x2", c, slot, 0.0, Vector2(30, 24), fz)
	var n := mini(6, items.size())
	for i in range(n):
		var row := i / 3
		var cnt := mini(3, n - row * 3)
		var one := n <= 3
		var p: Vector2 = at.call(4.0 + (float(i % 3) - (cnt - 1) * 0.5) * 2.5, 3.0 if one else 2.3 + row * 1.5)
		var base := fitting(items[i])
		var ft: Array = FITTINGS[base]
		if str(ft[0]) != "":
			room.add_prop(str(ft[0]), p, int(room.PAINT_SLOTS[i]) if base == "turntable" else slot, 0.0, ft[3], fz, p.y)
		var d: Dictionary = room.add_display(p, items[i], z, base, float(ft[1]), 0.0, false, Vector2.ZERO if str(ft[0]) != "" else ft[3])
		if base == "turntable":
			# each scheme in its own colours
			var pd: Dictionary = Refit.paint_def(str(items[i].key))
			d.slot = int(room.PAINT_SLOTS[i])
			room.vox.set_tint(d.slot, Color(str(pd.col)), Refit.accent_of(pd))
		browse.call(p)

## The Security Office: the booking terminal between its evidence lockers,
## a holding cell on one side, a bench and a plant on the other.
static func _law_office(room, z: int, items: Array, at: Callable, browse: Callable, slot: int, fz: float):
	for it in items:
		var p: Vector2 = at.call(4.0, 2.7)
		room.add_prop("vx_int_kiosk_brand", p, slot, 0.0, Vector2(14, 10), fz)
		for sx in [-16.0, 16.0]:
			room.add_prop("vx_int_locker_tiny", p + Vector2(sx, -2), slot, 0.0, Vector2(10, 8), fz)
		room.add_display(p + Vector2(0, 6), it, z, "none", 0.0, 0.0, false, Vector2.ZERO)
		browse.call(p)
	var cp: Vector2 = at.call(1.5, 3.0)
	room.add_prop("vx_int_cell", cp, slot, 0.0, room.vox.size_of("vx_int_cell") * Vector2(1.0, 0.8), fz)
	var bp: Vector2 = at.call(6.6, 3.2)
	room.add_prop("vx_decor_bench", bp, 0, 0.0, Vector2(40, 12), fz)
	for k in [-1.0, 1.0]:
		room.add_spot("sit", bp + Vector2(k * 7.0, 3.0), PI * 0.5, 3)
	room.add_prop("vx_decor_fern", at.call(7.4, 2.0), 0, 0.0, Vector2(12, 10), fz)

## A row (two if they don't fit) of busts across the shop at ly.
static func _busts(room, z: int, items: Array, at: Callable, browse: Callable, slot: int, fz: float, base: String, ly: float, most: int):
	var n := mini(most, items.size())
	var per := mini(n, 6 if n <= 6 else 4)
	for i in range(n):
		var row := i / per
		var col := i % per
		var cnt := mini(per, n - row * per)
		var p: Vector2 = at.call(4.0 + (float(col) - (cnt - 1) * 0.5) * 1.15, ly + row * 1.3)
		room.add_prop("vx_sh_bust", p, slot, 0.0, Vector2(12, 10), fz, p.y)
		room.add_display(p, items[i], z, base, BUST_TOP, 0.0, false, Vector2.ZERO)
		browse.call(p)

# ------------------------------------------------------------------- draw

## The tint slot of a display's shop livery (city stands carry their own).
static func _livery(room, d: Dictionary) -> int:
	return int(d.livery) if d.has("livery") else room.ZONE_SLOT + int(Items.ZONES[int(d.zone)].sector)

## Draw display d's item in its fitting. hl: the display you're at.
static func draw(room, v, d: Dictionary, inf: Dictionary, dz: float, hl: bool):
	var t: float = room.t
	var fl2 := 0.25 + 0.25 * sin(t * 8.0) if hl else 0.0
	var tint := Color(0, 0, fl2, 1)
	var key := str(d.item.key)
	var p: Vector2 = d.p
	match str(d.base):
		"rack":
			v.put("vx_int_gun_" + key, p, 0.0, 1.0, tint, dz + RACK_LIFT * V, p.y + 1.0)
		"case":
			v.put("vx_gun_" + key, p, 0.0, 1.0, tint, dz + CASE_BED * V, p.y + 0.2)
		"counter":
			v.put("vx_gun_" + key, p, 0.0, 1.0, tint, dz + COUNTER_BED * V, p.y + 0.2)
		"ammo":
			# an open box of magazines, the gun they fit hung above it
			v.put("vx_sh_mag_box", p, 0.0, 1.0, tint, dz, p.y)
			if v.has_sprite("vx_int_gun_" + key):
				v.put("vx_int_gun_" + key, p + Vector2(0, -8.0), 0.0, 0.8, Color(0, 0, 0, 1), dz + 10.0 * V, p.y - 7.0)
		"mannequin":
			var l := dz + MANNEQUIN_LIFT * V
			var pl = room.g.get("personal")
			var ts: int = pl.SLOT_TORSO if pl != null else 61
			var hs: int = pl.SLOT_HELMET if pl != null else 60
			if v.has_sprite("vx_chr_legs_%s_idle" % key):
				v.put("vx_chr_legs_%s_idle" % key, p, PI * 0.5, 1.0, Color(ts / 255.0, 0, fl2, 1), l, p.y + 0.105)
			v.put("vx_chr_torso_" + key, p, PI * 0.5, 1.0, Color(ts / 255.0, 0, fl2, 1), l, p.y + 0.11)
			v.put("vx_chr_helmet_" + key, p, PI * 0.5, 1.0, Color(hs / 255.0, 0, fl2, 1), l, p.y + 0.12)
		"bust":
			# a head on the bust wearing the hair style or the helmet
			var pl = room.g.personal
			var face := PI * 0.5 + sin(t * 0.5 + p.x * 0.07) * 0.35
			var l := dz + BUST_TOP * V - 14.0 * V
			v.put("vx_chr_head_round", p, face, 1.0, Color(pl.SLOT_SKIN / 255.0, 0, fl2, 1), l, p.y + 0.2)
			var kind := str(d.item.kind)
			if kind == "helmet" and key != "":
				v.put("vx_chr_helmet_" + key, p, face, 1.0, Color(pl.SLOT_HELMET / 255.0, 0, fl2, 1), l, p.y + 0.21)
			elif kind == "hair" and key != "":
				v.put("vx_chr_hair_" + key, p, face, 1.0, Color(pl.SLOT_HAIR / 255.0, 0, fl2, 1), l, p.y + 0.21)
		"dummy":
			# a dressed mannequin: the outfit on a plain body
			var pl2 = room.g.personal
			var lk := {"head": "round", "torso": key, "guns": [], "gun": -1}
			if str(d.item.kind) == "legs":
				lk = {"head": "round", "legs": key, "guns": [], "gun": -1}
			pl2.draw(v, p, PI * 0.5, dz + MANNEQUIN_LIFT * V, p.y + 0.1, "idle", lk)
		"cabinet", "crate":
			pass        # the cabinet and the crate are the display
		"food":
			var m2 := str(inf.get("model", ""))
			if m2 != "" and v.has_sprite(m2):
				v.put(m2, p, -PI * 0.5 + sin(t * 0.4 + p.x * 0.05) * 0.4, 1.25, Color(float(_livery(room, d)) / 255.0, 0, fl2, 1), dz + FOOD_BED * V, p.y + 0.2)
		"bench", "pad", "table", "turntable", "dais", "dock", "berth", "whole", "desk":
			_draw_fitted(room, v, d, inf, dz, fl2)
		"plinth":
			var m := str(inf.get("model", ""))
			if m != "" and v.has_sprite(m):
				# a pack is a character layer: it hangs behind the body's centre,
				# so turn it to show its outside and pull it onto the plinth
				var pk := str(d.item.kind) == "pack"
				var ang := (-PI * 0.5 if pk else PI * 0.5) + sin(t * 0.4) * 0.25
				v.put(m, p + Vector2(0, -6.0 if pk else 0.0), ang, 1.0, tint, dz + (1.0 if pk else 7.0) * V, p.y + 0.2)
	if hl:
		v.add_light(p, dz + 20.0, 44.0, Color(1.0, 0.85, 0.6), 1.1)

## A Shipworks item on its fitting, at rest: parts at their own size,
## craft, modules and ships scaled to their stand.
static func _draw_fitted(room, v, d: Dictionary, inf: Dictionary, dz: float, flash: float):
	var m := str(inf.get("model", ""))
	if m == "" or not v.has_sprite(m):
		return
	var base := str(d.base)
	var ft: Array = FITTINGS[base]
	var s = v.sprite(m)
	var across := maxf(float(s.w), float(s.h)) * float(s.get("fine", 1.0))
	var sc := float(ft[2]) / across if float(ft[2]) > 0.0 else 1.0
	if base == "dais":
		sc = minf(1.0, minf(sc, 22.0 / float(s.get("depth", 22))))    # a tall tree shows small
	elif str(d.item.kind) == "hauler":
		sc = 28.0 / across
	elif base == "bench" and not m.begins_with("vx_sh_"):
		sc = minf(1.0, 14.0 / across)
	var ang := 0.0
	var tint := Color(0, 0, flash, 1)
	match base:
		"pad", "turntable":
			ang = -0.6 if base == "pad" else float(room.t) * 0.15 + d.p.x * 0.1
		"berth":
			ang = -0.12
		"dock":
			ang = PI * 0.5 + sin(float(room.t) * 0.5 + d.p.x * 0.07) * 0.3
	if d.has("slot"):
		tint.r = float(d.slot) / 255.0
	elif base == "whole" or base == "desk":
		tint = Color(float(_livery(room, d)) / 255.0, 0, flash, 1)
	if m.begins_with("vx_ship_"):
		tint = v.engines(tint, v.ENGINES_IDLE)
	v.put(m, d.p, ang, sc, tint, dz + float(ft[1]) * V, d.p.y + 0.2)

# -------------------------------------------------- stage 5: city shops

## Fittings of the outfitters' and food shops for a single stand: base ->
## [model behind the item, model drawn over it ("" for none), solid].
const STAND_FITTINGS := {
	"case": ["vx_sh_case", "vx_sh_case_lid", Vector2(40, 18)],
	"mannequin": ["vx_sh_mannequin", "", Vector2(20, 14)],
	"dummy": ["vx_sh_mannequin", "", Vector2(20, 14)],
	"bust": ["vx_sh_bust", "", Vector2(12, 10)],
	"plinth": ["vx_sh_plinth", "", Vector2(16, 14)],
	"cabinet": ["vx_sh_med_cabinet", "", Vector2(24, 12)],
	"crate": ["vx_sh_nade_crate", "", Vector2(18, 12)],
	"food": ["vx_sh_food_case", "", Vector2(18, 12)],
	"ammo": ["", "", Vector2(16, 10)],
}
## What stands against a city shop's back wall, either side of its counter.
const CITY_WALLS := {
	"guns": ["vx_sh_ammo_wall", "vx_sh_ammo_wall"], "armour": ["vx_sh_helmet_wall", "vx_sh_helmet_wall"], "helmets": ["vx_sh_helmet_wall", "vx_sh_helmet_wall"],
	"threads": ["vx_sh_clothes_rail", "vx_sh_clothes_rail"], "barber": ["vx_sh_barber", "vx_sh_barber"], "pharmacy": ["vx_sh_med_cabinet", "vx_sh_med_cabinet"],
	"ordnance": ["vx_sh_shell_wall", "vx_sh_shell_wall"], "paint": ["vx_sh_paint_wall", "vx_sh_paint_wall"], "decor": ["vx_decor_shelf", "vx_decor_tree_small"],
	"law": ["vx_int_locker", "vx_int_locker"], "haulers": ["vx_int_crate_2x2", "vx_int_crate_2x2"],
	"bar": ["vx_sh_food_fridge", ""], "food2": ["vx_sh_food_fridge", ""],
}

static func city_walls(zone_id: String) -> Array:
	if CITY_WALLS.has(zone_id):
		return CITY_WALLS[zone_id]
	if FOOD_SHOPS.has(zone_id):
		return ["vx_sh_food_fridge", "vx_sh_food_fridge"]
	return ["vx_sh_parts_wall", "vx_sh_parts_wall"]

## The base a single stand shows an item on, whatever shop it is from.
static func city_fitting(item: Dictionary) -> String:
	match str(item.kind):
		"gun":
			return "case"
		"mag":
			return "ammo"
		"suitset":
			return "mannequin"
		"torso", "legs":
			return "dummy"
		"helmet", "hair":
			return "bust"
		"pack":
			return "plinth"
		"medpen":
			return "cabinet"
		"grenade":
			return "crate"
		"food":
			return "food"
	return fitting(item)

static func stand_solid(base: String) -> Vector2:
	return STAND_FITTINGS[base][2] if STAND_FITTINGS.has(base) else FITTINGS[base][3]

## Draw a whole stand: its fitting, the item in it, and any lid. d is a
## display ({p, item, zone, base}) with "livery", its shop's tint slot.
static func draw_stand(room, v, d: Dictionary, inf: Dictionary, dz: float, hl: bool):
	var base := str(d.base)
	var ft: Array = STAND_FITTINGS[base] if STAND_FITTINGS.has(base) else [FITTINGS[base][0], ""]
	var tint := Color(float(d.get("slot", d.livery)) / 255.0, 0, 0, 1)
	if str(ft[0]) != "":
		v.put(str(ft[0]), d.p, 0.0, 1.0, tint, dz, d.p.y)
	draw(room, v, d, inf, dz, hl)
	if str(ft[1]) != "":
		v.put(str(ft[1]), d.p, 0.0, 1.0, tint, dz, d.p.y + 0.4)
