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
##   Barber (FADE & FLUX): a chair before each mirror on the back wall, a
##     till and a waiting bench. Sit in a chair and the character screen
##     opens (creator.gd); hair styles are bought there, not off shelves.
##   Clothes (NEBULA THREADS): racks of tops, trousers and hats to walk
##     between, each opening the character screen on its section, a few
##     dressed mannequins, fitting rooms and a table of folded shirts.
##   Helmets (HALO HELMS, front row): each helmet on a head on a bust.
##   Pharmacy (MEDI-SPARK, front row): health shots in a lit white cabinet,
##     grenades in an open crate.
## Stage 4b, the food places (FOOD_SHOPS): every dish lies under the glass of
## one long counter with the till at its end, the kitchen and its menu
## boards behind it (KITCHENS), tables to eat at in front.
## These shops (FITTED) have no generic counter; their models are in
## art/voxel/pipeline/shops.py.
## Stage 4c, the Shipworks floor (SHIP_SHOPS): real parts instead of
## holograms (models: art/voxel/pipeline/shipworks.py). _ship_shop() gives
## every item a fitting by its kind (fitting()):
##   Outfitters, Rustbanner, Ordnance: parts and ship guns on timber
##     benches, missiles in a cradle, plans on a drafting easel, the
##     fabricator bench itself; a wall of tools or shells behind.
##   Drone Fleets: each craft (and the mech) on a landing pad.
##   Habitat Works, Haulage: scale models on a regolith table.
##   Bolt & Beep: bots on charging docks. Green Thumb: furniture on a low
##     timber platform. Chroma Works: your ship on turntables, each in the
##     scheme it sells (exchange.gd PAINT_SLOTS), under a wall of paint.
## Stage 4d, the concourse (LOBBY_SHOPS), laid out the same way:
##   Yards: each hull in a ship cradle, insurance on benches, the ship
##     directory on its own stand.
##   Contract Hub: contract_hub.gd. Back Room: the fence's table, shelves of
##     unmarked goods, and that file's shady company.
##   Security Office: the booking terminal, evidence lockers, a holding
##     cell and a waiting bench (_law_office()).

## Stage 5, the capital cities' walk-in shops (city_gen.gd _shop()): the same
## walls (city_walls()) and fittings (city_fitting(), draw_stand()) round
## the four display stands surface.gd fills in each shop.

const Keepsakes := preload("res://src/stations/keepsakes.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Refit := preload("res://src/core/refit.gd")

const ContractHub := preload("res://src/stations/contract_hub.gd")

const Jukebox := preload("res://src/stations/jukebox.gd")
const V := 1.5
## Kept in step with showroom.py.
const BAYS := [-10.5, 0.0, 10.5]
const RACK_LIFT := 3.0
const CASE_BED := 8.0
const COUNTER_BED := 9.0
## Centre of each barrier beside a counter, out from its middle (shop_depth.py
## build_bar, 45 voxels long: from the counter's end to the shop's wall).
const BAR_X := 59.25
const BAR_PANEL := 15.75        # from one of its panels to the next
const MANNEQUIN_LIFT := 3.0
## Shops laid out here, and the bases this file draws.
const SHOPS := ["guns", "armour"]
const FLOOR_SHOPS := ["barber", "threads", "helmets", "pharmacy", "cafe", "noodles", "grill", "bar", "food2", "rations",
	"outfit", "outfit2", "gear", "systems", "ordnance", "paint", "fleet", "modules", "haulers", "bots", "decor",
	"contracts", "hidden", "yard", "law"]
const FOOD_SHOPS := ["cafe", "noodles", "grill", "bar"]
const SHIP_SHOPS := ["outfit", "outfit2", "gear", "systems", "ordnance", "paint", "fleet", "modules", "haulers", "bots", "decor"]
const LOBBY_SHOPS := ["contracts", "hidden", "yard", "law"]
const FOOD_BED := 8.0
## Shops whose build_floor() also stands their own counter and keeper.
const FITTED := ["contracts", "barber", "threads", "cafe", "noodles", "grill", "bar"]
const KITCHENS := {"noodles": "noodles", "grill": "grill", "cafe": "cafe", "bar": "bar"}
## Kept in step with shops.py: where dishes lie on the food counter.
const DELI_BED := 10.0
const DELI_BAYS := [-26.0, -11.0, 4.0, 19.0]
const DELI_TILL := 33.0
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
	"garments": ["", 0.0, 0.0, Vector2(46, 14)],
	"chair": ["", 0.0, 0.0, Vector2(18, 14)],
}
const BASES := ["rack", "case", "counter", "mannequin", "plinth", "ammo", "bust", "dummy", "cabinet", "crate",
	"bench", "pad", "table", "turntable", "dais", "dock", "berth", "whole", "desk", "garments", "chair", "deli"]
## A head layer starts this high on a character: busts are this tall.
const BUST_TOP := 14.0

static func handles(zone_id: String, north: bool) -> bool:
	return north and SHOPS.has(zone_id)

## A showroom's front: low and open, so its whole floor shows from the
## walkway (the tall shopfronts would hide everything past the counter).
static func front_model(zone_id: String, north: bool) -> String:
	return "vx_int_shopfront_low" if handles(zone_id, north) or (north and FLOOR_SHOPS.has(zone_id)) else ""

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

## The same in a shop with more room (shop_size()): the places below are for the
## usual 8 x 5 tiles and spread over what there is, all but the counter's end,
## which keeps its depth. ly counts from the shop's back wall.
const BACK := 2.0
static func spread(room, z: int, lx: float, ly: float) -> Vector2:
	var sz: Vector2i = room.shop_size(z)
	return Vector2(lx * sz.x / room.SHOP_W, ly if ly <= BACK else BACK + (ly - BACK) * (sz.y - BACK) / (room.SHOP_D - BACK))

static func _slot(room, z: int) -> int:
	return room.ZONE_SLOT + int(Items.ZONES[z].sector)

## The counter, the keeper behind it and its queue. Returns the counter's
## centre.
static func _counter(room, z: int, model: String, ly: float) -> Vector2:
	var f: int = room.zone_floor(z)
	var r: Rect2 = room.shop_rect(z)
	var half: float = r.size.x * 0.5
	var till := _at(room, z, half / room.T, ly)
	room.add_prop(model, till, _slot(room, z), 0.0, Vector2(52, 18), room.shop_z(z), till.y)
	var kp := till + Vector2(0, -0.95 * room.T)
	room.keepers.append({"p": kp, "zone": z, "fl": f, "room": r.grow(-2.0), "face": PI * 0.5, "state": "idle", "st": 0.0, "inside": false, "z": room.shop_z(z)})
	room.solids.append(Rect2(kp - Vector2(10, 6), Vector2(20, 12)))
	# close the gaps beside the counter so nobody walks round behind it
	room.solids.append(Rect2(r.position.x, till.y - 9.0, till.x - 26.0 - r.position.x, 18.0))
	room.solids.append(Rect2(till.x + 26.0, till.y - 9.0, r.end.x - till.x - 26.0, 18.0))
	# and it shows: a barrier as high as the counter across each gap
	for k in [-1.0, 1.0]:
		var out := BAR_X
		while true:                   # a second one in a wide shop, on by whole panels
			var bp := till + Vector2(k * out, 0)
			room.add_prop("vx_sd_bar", bp, room.HALL_SLOT, 0.0, Vector2.ZERO, room.shop_z(z), bp.y)
			if out + BAR_X - 26.0 >= half:
				break
			out += ceilf((half - out - BAR_X + 26.0) / BAR_PANEL) * BAR_PANEL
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
	var bench := {}
	for it in stock:
		if str(it.kind) == "mag":
			mags.append(it)
		elif str(it.kind) == "gunbench":
			bench = it
		elif str(it.kind) != "gun":
			other.append(it)
		elif room.g.personal.gun_cls(str(it.key)) == "side":
			sides.append(it)
		else:
			bigs.append(it)
	bigs.sort_custom(func(a, b): return float(room.g.personal.WEAPONS[str(a.key)].price) < float(room.g.personal.WEAPONS[str(b.key)].price))
	# back wall: the rack (west), the counter (middle), the ammo wall (east).
	# The counter closes the wall off, so you ask for those across it
	var ask: float = _at(room, z, 0.0, 1.6).y + 16.0
	var w := float(room.shop_size(z).x)
	var deep: float = room.shop_size(z).y - room.SHOP_D      # rows more than the usual shop
	var rack := _at(room, z, 0.2 * w - 0.2, 0.0) + Vector2(0, 4.5)
	room.add_prop("vx_sh_gunrack", rack, slot, 0.0, Vector2.ZERO, room.shop_z(z), rack.y)
	room.solids.append(Rect2(rack.x - 24.0, rack.y - 5.0, 48.0, 10.0))
	var ammo := _at(room, z, w - (0.2 * w - 0.2), 0.0) + Vector2(0, 4.5)
	room.add_prop("vx_sh_ammo_wall", ammo, slot, 0.0, Vector2.ZERO, room.shop_z(z), ammo.y)
	room.solids.append(Rect2(ammo.x - 24.0, ammo.y - 5.0, 48.0, 10.0))
	for i in range(mini(3, mags.size())):
		var p := ammo + Vector2(float(BAYS[i]) * V, 10.0)
		room.add_display(p, mags[i], z, "ammo", 0.0, 0.0, false, Vector2(14, 8))["ap"] = Vector2(p.x, ask)
		_browse(room, p)
	var till := _counter(room, z, "vx_sh_counter", 1.6)
	room.add_prop("vx_sh_counter_lid", till, slot, 0.0, Vector2.ZERO, room.shop_z(z), till.y + 0.4)
	for i in range(mini(3, sides.size())):
		var p := till + Vector2(float(BAYS[i]) * V, 0)
		room.add_display(p, sides[i], z, "counter", COUNTER_BED, 0.0, false, Vector2.ZERO)
	# the dearest big guns in vitrines, the rest in the rack
	var n_case := clampi(bigs.size() - 2, 1 if bigs.size() >= 2 else 0, 3)
	var in_rack: Array = bigs.slice(0, bigs.size() - n_case)
	var in_case: Array = bigs.slice(bigs.size() - n_case)
	for i in range(in_rack.size()):
		var p := rack + Vector2(float(BAYS[i]) * V, 4.0)
		room.add_display(p, in_rack[i], z, "rack", RACK_LIFT + 14.0, 0.0, false, Vector2.ZERO)["ap"] = Vector2(p.x, ask)
		_browse(room, p)
	var spots := [Vector2(0.2 * w, 2.9), Vector2(0.8 * w, 2.9), Vector2(0.5 * w, 3.9)]
	if deep > 0.0:                           # room to walk right round each of them
		var ly := 3.4 + 0.45 * deep
		spots = [[Vector2(w * 0.5, ly)], [Vector2(w * 0.3, ly), Vector2(w * 0.7, ly)], [Vector2(0.25 * w, ly - 0.4), Vector2(0.75 * w, ly - 0.4), Vector2(w * 0.5, ly + 0.8)]][clampi(in_case.size() - 1, 0, 2)]
	for i in range(mini(3, in_case.size())):
		var p := _at(room, z, spots[i].x, spots[i].y)
		room.add_prop("vx_sh_case", p, slot, 0.0, Vector2(40, 20), room.shop_z(z), p.y)
		room.add_prop("vx_sh_case_lid", p, slot, 0.0, Vector2.ZERO, room.shop_z(z), p.y + 0.4)
		room.add_display(p, in_case[i], z, "case", CASE_BED + 8.0, 0.0, false, Vector2.ZERO)
		room.lamp(p)
		_browse(room, p)
	if not bench.is_empty():                 # attachments (ui/gun_fit.gd)
		var tp := _at(room, z, 0.7, 4.3 if deep <= 0.0 else deep + 3.4)
		room.add_prop("vx_int_terminal", tp, slot, 0.0, Vector2(14, 8), room.shop_z(z))
		room.add_display(tp + Vector2(0, 6), bench, z, "none", 0.0, 0.0, false, Vector2.ZERO)
		_browse(room, tp)
	for i in range(other.size()):
		var p := _at(room, z, 2.7 + i * 2.6, 4.3) if deep <= 0.0 else _at(room, z, w - 0.8, 3.2 + i * (1.0 + 0.5 * deep))
		room.add_display(p, other[i], z, "pedestal", 9.0, 0.0, true, Vector2(16, 12))
	room.lamp(_at(room, z, 2.0, 1.4))
	room.lamp(_at(room, z, w - 2.0, 1.4))
	var lc: Color = Items.livery(z)
	room.glow(_at(room, z, w * 0.5, 3.4), 120.0, Color(lc.r, lc.g, lc.b, 0.14))

# ----------------------------------------------------------------- armour

static func _armour(room, z: int, stock: Array):
	var slot := _slot(room, z)
	var w0 := float(room.shop_size(z).x)
	var more: float = room.shop_size(z).y - room.SHOP_D
	for lx in [0.2 * w0 - 0.2, 0.8 * w0 + 0.2]:
		var w := _at(room, z, lx, 0.0) + Vector2(0, 4.5)
		room.add_prop("vx_sh_helmet_wall", w, slot, 0.0, Vector2.ZERO, room.shop_z(z), w.y)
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
		var lx := w0 * (0.5 + (float(i) - (n - 1) * 0.5) * 0.225)
		var p := _at(room, z, lx, 3.3 + 0.3 * more)
		room.add_prop("vx_sh_mannequin", p, slot, 0.0, Vector2(20, 14), room.shop_z(z), p.y)
		room.add_display(p, sets[i], z, "mannequin", MANNEQUIN_LIFT + 22.0, 0.0, false, Vector2.ZERO)
		_browse(room, p)
	for i in range(mini(2, small.size())):
		var p := _at(room, z, 0.8 if i == 0 else w0 - 0.8, 2.0 if more <= 0.0 else 2.7)
		room.add_prop("vx_sh_plinth", p, slot, 0.0, Vector2(16, 14), room.shop_z(z), p.y)
		room.add_display(p, small[i], z, "plinth", 6.0, 0.0, false, Vector2.ZERO)
	room.lamp(_at(room, z, 2.0, 2.6))
	room.lamp(_at(room, z, w0 - 2.0, 2.6 + 0.5 * more))
	var lc: Color = Items.livery(z)
	room.glow(_at(room, z, w0 * 0.5, 3.3 + 0.5 * more), 130.0, Color(lc.r, lc.g, lc.b, 0.14))

# ------------------------------------------------------ stage 4a: floors

## Lay out a FLOOR_SHOPS shop's stock (the counter is already built).
## north: a mezzanine shop (back wall at the top, floor at DECK_Z); else a
## front-row shop seen from behind (back at the bottom, floor at 0).
static func build_floor(room, z: int, stock: Array, north: bool):
	var slot := _slot(room, z)
	var fz: float = room.shop_z(z)
	var lane := 0 if north else 3
	var r: Rect2 = room.shop_rect(z)
	# ly counts tiles in from the shop's back wall (the top of a mezzanine
	# shop, the bottom of a front-row one)
	var at := func(lx: float, ly: float) -> Vector2:
		var q := spread(room, z, lx, ly)
		return Vector2(r.position.x + q.x * room.T, (r.position.y + q.y * room.T) if north else (r.end.y - q.y * room.T))
	var browse := func(p: Vector2):
		room.add_spot("browse", p + Vector2(11, 15 if north else -15), -PI * 0.5 - 0.5 if north else PI * 0.5 + 0.5, lane, p.x + 11)
	var items: Array = []
	for it in stock:
		match str(it.kind):
			"wardrobe":
				# the clothes shop's fitting rooms: the open booth is the mirror
				var mp: Vector2 = at.call(6.75, 0.0) + Vector2(0, 11)
				room.add_prop("vx_sh_fitting", mp, slot, 0.0, Vector2(54, 20), fz, mp.y)
				room.add_display(mp + Vector2(13, 8), it, z, "none", 0.0, 0.0, false, Vector2.ZERO)
			"suitshop", "catalogue", "paintshop":
				var tp: Vector2 = at.call(7.0, 3.6 if not north and not SHIP_SHOPS.has(str(Items.ZONES[z].id)) else 1.2)
				room.add_prop("vx_int_terminal", tp, slot, 0.0, Vector2(14, 8), fz)
				room.add_display(tp + Vector2(0, 6), it, z, "none", 0.0, 0.0, false, Vector2.ZERO)
				browse.call(tp)
			_:
				items.append(it)
	var mid: float = 0.4 * (room.shop_size(z).y - room.SHOP_D)      # with more room, what stood by the counter comes out on the floor
	var zid := str(Items.ZONES[z].id)
	if FOOD_SHOPS.has(zid):
		zid = "food"
	elif zid == "contracts" and north:
		hub(room).build(z, items)
		return
	elif zid == "law":
		_law_office(room, z, items, at, browse, slot, fz)
	elif SHIP_SHOPS.has(zid) or LOBBY_SHOPS.has(zid):
		_ship_shop(room, z, items, at, browse, slot, fz, north)
	match zid:
		"food":
			_food(room, z, items, at, slot, fz, north)
		"barber":
			_barber(room, z, items, at, slot, fz, north)
		"helmets":
			_busts(room, z, items, at, browse, slot, fz, "bust", 1.9 + mid, 6)
		"threads":
			_threads(room, z, items, at, browse, slot, fz, north)
		"pharmacy":
			for i in range(2):
				var it: Dictionary = items[i % items.size()]     # health shots fill both cabinets
				var p: Vector2 = at.call(2.4 + i * 3.2, 2.0 + mid)
				var med := str(it.kind) == "medpen"
				room.add_prop("vx_sh_med_cabinet" if med else "vx_sh_nade_crate", p, slot, 0.0, Vector2(24, 12) if med else Vector2(18, 12), fz, p.y)
				room.add_display(p, it, z, "cabinet" if med else "crate", 0.0, 0.0, false, Vector2.ZERO)
				browse.call(p)
		"food2", "rations":
			_supplies(room, z, items, at, browse, slot, fz, zid == "food2")
	room.lamp(at.call(2.0, 2.4))
	room.lamp(at.call(6.0, 2.4))
	var lc: Color = Items.livery(z)
	room.glow(at.call(4.0, 2.6), 120.0, Color(lc.r, lc.g, lc.b, 0.14))

## What stands on a shop's floor for its stock: the barber sells from the
## chair, the clothes shop from its racks (with a few outfits on show).
static func floor_items(zone_id: String, stock: Array) -> Array:
	if zone_id == "barber":
		return [{"kind": "chair", "key": ""}, {"kind": "chair", "key": ""}]
	if zone_id == "threads":
		var out := ["torso", "legs", "helmet"].map(func(k): return {"kind": "rack", "key": k})
		out.append_array(stock.filter(func(it): return str(it.kind) == "torso"))
		return out
	return stock

## A keeper on their feet at p.
static func _keeper(room, z: int, p: Vector2, face: float, fz: float):
	room.keepers.append({"p": p, "zone": z, "fl": room.zone_floor(z), "room": room.shop_rect(z).grow(-2.0), "face": face, "state": "idle", "st": 0.0, "inside": false, "z": fz})
	room.solids.append(Rect2(p - Vector2(8, 5), Vector2(16, 10)))

## A table with a seat either side, for the crowd to eat or wait at.
static func _table(room, p: Vector2, fz: float, lane: int):
	room.add_prop("vx_decor_table_round", p, 0, 0.0, Vector2(18, 14), fz)
	for sx in [-1.0, 1.0]:
		var c := p + Vector2(sx * 17.0, 0)
		var face := 0.0 if sx < 0.0 else PI
		room.add_prop("vx_decor_chair_cafe", c, 0, face + PI * 0.5, Vector2(12, 10), fz)
		room.add_spot("sit", c + Vector2(0, 1), face, lane)

## The barber: three mirrors with a chair before each. The first chair has
## a customer in it now and then; the other two are yours to sit in.
static func _barber(room, z: int, items: Array, at: Callable, slot: int, fz: float, north: bool):
	var lane := 0 if north else 3
	var chairs := floor_items("barber", items)
	for i in range(3):
		var lx := 1.2 + i * 2.05
		var w: Vector2 = at.call(lx, 0.0) + Vector2(0, 6.0 if north else -6.0)
		room.add_prop("vx_sh_barber", w, slot, 0.0 if north else PI, Vector2(34, 10), fz, w.y)
		var c: Vector2 = at.call(lx, 1.35)
		if i == 0:
			room.add_prop("vx_sh_barber_chair", c, slot, 0.0, Vector2(18, 14), fz, c.y - 1.0)
			room.add_spot("sit", c + Vector2(0, 0.5), PI * 0.5, lane, c.x)
		else:
			room.add_display(c, chairs[i - 1], z, "chair", 0.0, 0.0, false, Vector2(18, 14))
	_keeper(room, z, at.call(2.2, 1.35), PI, fz)
	var till: Vector2 = at.call(7.05, 1.5)
	room.add_prop("vx_sh_till", till, slot, 0.0 if north else PI, Vector2(30, 16), fz, till.y)
	# somewhere to wait, and the pole by the door
	var bp: Vector2 = at.call(1.3, 3.7)
	room.add_prop("vx_decor_bench", bp, 0, 0.0, Vector2(46, 14), fz)
	for k in [-1.0, 1.0]:
		room.add_spot("sit", bp + Vector2(k * 9.0, 3.0), PI * 0.5, lane)
	room.add_prop("vx_decor_fern", at.call(2.75, 3.65), 0, 0.0, Vector2(12, 10), fz)
	room.add_prop("vx_sh_barber_pole", at.call(7.5, 4.3), slot, 0.0, Vector2(10, 8), fz)

## The clothes shop: a rail on the wall, the till, the fitting rooms, then
## racks across the floor and dressed mannequins in the window.
static func _threads(room, z: int, items: Array, at: Callable, browse: Callable, slot: int, fz: float, north: bool):
	var rp: Vector2 = at.call(1.3, 0.0) + Vector2(0, 4.5 if north else -4.5)
	room.add_prop("vx_sh_clothes_rail", rp, slot, 0.0 if north else PI, Vector2.ZERO, fz, rp.y)
	room.solids.append(Rect2(rp.x - 24.0, rp.y - 5.0, 48.0, 10.0))
	var till: Vector2 = at.call(3.85, 1.15)
	room.add_prop("vx_sh_till", till, slot, 0.0 if north else PI, Vector2(30, 16), fz, till.y)
	_keeper(room, z, at.call(3.85, 0.45), PI * 0.5 if north else -PI * 0.5, fz)
	var on_floor := floor_items("threads", items)
	for i in range(3):
		var p: Vector2 = at.call(1.35 + i * 2.65, 2.75)
		room.add_display(p, on_floor[i], z, "garments", 0.0, 0.0, false, Vector2(46, 14))
		browse.call(p)
	var fits: Array = on_floor.slice(3)
	var si: int = room.g.db.system_of(int(room.g.S.current))
	for i in range(mini(3, fits.size())):
		var p: Vector2 = at.call([0.7, 6.0, 7.3][i], 4.15)
		room.add_prop("vx_sh_mannequin", p, slot, 0.0, Vector2(20, 14), fz, p.y)
		var d: Dictionary = room.add_display(p, fits[0 if i == 0 or fits.size() < 2 else 1 + posmod(si + i, fits.size() - 1)], z, "dummy", MANNEQUIN_LIFT, 0.0, false, Vector2.ZERO)
		d.cloth = room.ZONE_SLOT + (i * 2 + 1) % Items.SECTORS.size()     # each in a colour of its own
	var tp: Vector2 = at.call(2.2, 4.15)
	room.add_prop("vx_sh_fold_table", tp, slot, 0.0, Vector2(40, 18), fz, tp.y)

## A food place: everything is ordered at one counter.
static func _food(room, z: int, items: Array, at: Callable, slot: int, fz: float, north: bool):
	var lane := 0 if north else 3
	var dir := 1.0 if north else -1.0
	var turn := 0.0 if north else PI
	var zid := str(Items.ZONES[z].id)
	if north:
		var k: Vector2 = at.call(4.0, 0.0) + Vector2(0, 7.0)
		room.add_prop("vx_sh_kitchen_" + str(KITCHENS[zid]), k, slot, 0.0, Vector2(114, 14), fz, k.y)
	# take-away: the fridge stands at the counter's till end
	var fp: Vector2 = at.call(7.45 if north else 0.55, 1.75)
	room.add_prop("vx_sh_food_fridge", fp, slot, 0.0, Vector2(22, 12), fz, fp.y)
	var c: Vector2 = at.call(4.0, 1.95)
	room.add_prop("vx_sh_deli", c, slot, turn, Vector2(112, 20), fz, c.y)
	room.add_prop("vx_sh_deli_lid", c, slot, turn, Vector2.ZERO, fz, c.y + (0.4 if north else 0.1))
	# a plant closes the gap at the other end
	room.add_prop("vx_decor_fern", at.call(0.65 if north else 7.35, 1.95), 0, 0.0, Vector2(34, 12), fz)
	room.solids.append(Rect2((at.call(4.0, 1.95) as Vector2) - Vector2(4.0 * room.T, 5.0), Vector2(8.0 * room.T, 10.0)))
	_keeper(room, z, at.call(4.6, 1.02), PI * 0.5 * dir, fz)
	for i in range(mini(DELI_BAYS.size(), items.size())):
		var p := c + Vector2(float(DELI_BAYS[i]) * V * dir, 0)
		var d: Dictionary = room.add_display(p, items[i], z, "deli", DELI_BED, 0.0, false, Vector2.ZERO)
		d.ap = p + Vector2(0, 20.0 * dir)
	var till := c + Vector2(DELI_TILL * V * dir, 0)
	var q := {"slots": [], "occ": [], "face": -PI * 0.5 * dir, "lane": lane, "zone": z}
	for k in range(3):
		q.slots.append(till + Vector2(0, dir * (19.0 + 13.0 * k)))
		q.occ.append(null)
	room.queues[room.zone_floor(z)].append(q)
	for lx in [1.35, 4.0]:
		_table(room, at.call(lx, 4.0), fz, lane)
	if zid == "bar" and room.takes_jukebox():
		room.jukebox = Jukebox.new(room, at.call(7.05, 3.8 if north else 4.3))

## The stim shop and field supplies: a stand for each thing they sell, with
## stocked cabinets or open crates either side of the counter.
static func _supplies(room, z: int, items: Array, at: Callable, browse: Callable, slot: int, fz: float, stims: bool):
	for lx in [0.95, 7.05]:
		var w: Vector2 = at.call(lx, 0.85)
		room.add_prop("vx_sh_med_cabinet" if stims else "vx_sh_nade_crate", w, slot, 0.0, Vector2(24, 12) if stims else Vector2(18, 12), fz, w.y)
	for i in range(mini(6, items.size())):
		var p: Vector2 = at.call(1.3 + i * 1.8, 2.75) if i < 4 else at.call(1.3 if i < items.size() - 1 else 6.7, 4.15)      # the region's own, by the window
		room.add_prop("vx_sh_stand", p, slot, 0.0, Vector2(24, 14), fz, p.y)
		room.add_display(p, items[i], z, "bench", 0.0, 0.0, false, Vector2.ZERO)
		browse.call(p)

## The FITTINGS base an item of the Shipworks floor is shown on.
static func fitting(item: Dictionary) -> String:
	match str(item.kind):
		"unit":
			return "pad"
		"groundkit":
			return "pad" if str(item.key) == "mech" else "bench"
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
		"chair":
			return "chair"
		"rack":
			return "garments"
		"plan", "missile", "flare", "fabricator", "botchip", "shipdir":
			return "whole"
	return "bench"

## A Shipworks shop: a back wall either side of the counter (mezzanine
## shops), then the stock on its fittings in rows of three.
static func _ship_shop(room, z: int, items: Array, at: Callable, browse: Callable, slot: int, fz: float, north: bool):
	var zid := str(Items.ZONES[z].id)
	if north:
		var wall: String = {"ordnance": "vx_sh_shell_wall", "paint": "vx_sh_paint_wall", "hidden": "vx_sh_stash_wall"}.get(zid, "vx_sh_parts_wall")
		for lx in [1.15, 6.85]:
			var w: Vector2 = at.call(lx, 0.0) + Vector2(0, 4.5)
			room.add_prop(wall, w, slot, 0.0, Vector2.ZERO, fz, w.y)
			room.solids.append(Rect2(w.x - 24.0, w.y - 5.0, 48.0, 10.0))
		if zid == "hidden":
			hub(room).back_room(z)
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
			room.add_prop(str(ft[0]), p, int(room.PAINT_SLOTS[i]) if base == "turntable" else slot, 0.0, ft[3], fz, p.y - LOW.get(base, 0.0))
		var d: Dictionary = room.add_display(p, items[i], z, base, float(ft[1]), 0.0, false, Vector2.ZERO if str(ft[0]) != "" else ft[3])
		if base == "turntable":
			# each scheme in its own colours
			var pd: Dictionary = Refit.paint_def(str(items[i].key))
			d.slot = int(room.PAINT_SLOTS[i])
			Refit.coat(room.vox, d.slot, pd, int(room.g.S.hull_id))
		browse.call(p)

static func hub(room):
	if room.hub == null:
		room.hub = ContractHub.new(room)
	return room.hub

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
			v.begin_group()
			if v.has_sprite("vx_chr_legs_%s_idle" % key):
				v.put("vx_chr_legs_%s_idle" % key, p, PI * 0.5, 1.0, Color(ts / 255.0, 0, fl2, 1), l, p.y + 0.105)
			Suits.put_torso(v, key, p, PI * 0.5, Color(ts / 255.0, 0, fl2, 1), l, p.y + 0.11)
			Personal.put_arms(v, key, "idle", p, PI * 0.5, Color(ts / 255.0, 0, fl2, 1), l, p.y + 0.112)
			v.put("vx_chr_helmet_" + key, p, PI * 0.5, 1.0, Color(hs / 255.0, 0, fl2, 1), l, p.y + 0.12)
			v.end_group()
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
			# a dressed mannequin: the outfit on a plain body, trousers on
			var pl2 = room.g.personal
			var top := key if str(d.item.kind) == "torso" else ""
			var low := key if str(d.item.kind) == "legs" else "slacks"
			var ct := Color(float(d.get("cloth", pl2.SLOT_TORSO)) / 255.0, 0, fl2, 1)
			var l2 := dz + MANNEQUIN_LIFT * V
			v.begin_group()
			v.put("vx_chr_body_idle", p, PI * 0.5, 1.0, tint, l2, p.y + 0.1)
			v.put("vx_chr_legs_%s_idle" % low, p, PI * 0.5, 1.0, ct if top == "" else tint, l2, p.y + 0.105)
			if top != "":
				Suits.put_torso(v, top, p, PI * 0.5, ct, l2, p.y + 0.11)
				pl2.put_arms(v, top, "idle", p, PI * 0.5, ct, l2, p.y + 0.112)
			v.put("vx_chr_head_round", p, PI * 0.5, 1.0, Color(pl2.SLOT_SKIN / 255.0, 0, fl2, 1), l2, p.y + 0.12)
			v.end_group()
		"cabinet", "crate":
			pass        # the cabinet and the crate are the display
		"food", "deli":
			var m2 := str(inf.get("model", ""))
			if m2 != "" and v.has_sprite(m2):
				v.put(m2, p, -PI * 0.5 + sin(t * 0.4 + p.x * 0.05) * 0.4, 1.25, Color(float(_livery(room, d)) / 255.0, 0, fl2, 1), dz + (FOOD_BED if str(d.base) == "food" else DELI_BED) * V, p.y + 0.2)
		"bench", "pad", "table", "turntable", "dais", "dock", "berth", "whole", "desk", "garments", "chair":
			_draw_fitted(room, v, d, inf, dz, fl2)
		"plinth":
			var m := str(inf.get("model", ""))
			if m != "" and v.has_sprite(m):
				# a pack is a character layer: it hangs behind the body's centre,
				# so turn it to show its outside and pull it onto the plinth
				var pk := str(d.item.kind) == "pack"
				var ang := (-PI * 0.5 if pk else PI * 0.5) + sin(t * 0.4) * 0.25
				v.put(m, p + Vector2(0, -6.0 if pk else 0.0), ang, 1.0, tint, dz + (1.0 if pk else 7.0) * V, p.y + 0.2)
	Rarity.light(v, p, dz + 20.0, Rarity.of_item(d.item), t)
	if hl:
		v.add_light(p, dz + 20.0, 44.0, Color(1.0, 0.85, 0.6), 1.1)

## A Shipworks item on its fitting, at rest: parts at their own size,
## craft, modules and ships scaled to their stand.
static func _draw_fitted(room, v, d: Dictionary, inf: Dictionary, dz: float, flash: float):
	var m := str(d.get("model", inf.get("model", "")))
	if m == "" or not v.has_sprite(m):
		return
	var base := str(d.base)
	var ft: Array = FITTINGS[base]
	var s = v.sprite(m)
	var across := maxf(float(s.w), float(s.h)) * float(s.get("fine", 1.0))
	var sc := float(ft[2]) / across if float(ft[2]) > 0.0 else 1.0
	if base == "dais":
		sc = minf(1.0, minf(sc, 22.0 / (float(s.get("depth", 22)) * float(s.get("fine", 1.0)))))    # a tall tree shows small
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
	elif base in ["whole", "desk", "garments", "chair"]:
		tint = Color(float(_livery(room, d)) / 255.0, 0, flash, 1)
	if m.begins_with("vx_ship_"):
		tint = v.engines(tint, v.ENGINES_IDLE)
	v.put(m, d.p, ang, sc, tint, dz + float(ft[1]) * V, d.p.y + (0.2 if base != "chair" else -1.0))
	Keepsakes.put_part(v, m, d.p, ang, sc, tint, dz + float(ft[1]) * V, d.p.y + 0.2, float(room.t))

# -------------------------------------------------- stage 5: city shops

## Fittings low enough to step on, and how far back their edge is: drawn from
## there, so they go under whoever stands on them.
const LOW := {"pad": 21.0, "turntable": 21.0, "dais": 17.0, "berth": 20.0}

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
	"deli": ["", "", Vector2.ZERO],
}
## What stands against a city shop's back wall, either side of its counter.
const CITY_WALLS := {
	"guns": ["vx_sh_ammo_wall", "vx_sh_ammo_wall"], "armour": ["vx_sh_helmet_wall", "vx_sh_helmet_wall"], "helmets": ["vx_sh_helmet_wall", "vx_sh_helmet_wall"],
	"threads": ["vx_sh_clothes_rail", "vx_sh_clothes_rail"], "barber": ["vx_sh_barber", "vx_sh_barber"], "pharmacy": ["vx_sh_med_cabinet", "vx_sh_med_cabinet"],
	"food2": ["vx_sh_med_cabinet", "vx_sh_med_cabinet"], "rations": ["vx_sh_shell_wall", "vx_sh_shell_wall"],
	"ordnance": ["vx_sh_shell_wall", "vx_sh_shell_wall"], "paint": ["vx_sh_paint_wall", "vx_sh_paint_wall"], "decor": ["vx_decor_shelf", "vx_decor_tree_small"],
	"law": ["vx_int_locker", "vx_int_locker"], "haulers": ["vx_int_crate_2x2", "vx_int_crate_2x2"],
}

static func city_walls(zone_id: String) -> Array:
	if CITY_WALLS.has(zone_id):
		return CITY_WALLS[zone_id]
	if FOOD_SHOPS.has(zone_id):
		return ["", ""]          # the kitchen takes the whole wall
	return ["vx_sh_parts_wall", "vx_sh_parts_wall"]

## The base a single stand shows an item on, whatever shop it is from.
static func city_fitting(item: Dictionary) -> String:
	match str(item.kind):
		"gun", "localgun":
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
		v.put(str(ft[0]), d.p, 0.0, 1.0, tint, dz, d.p.y - LOW.get(base, 0.0))
	draw(room, v, d, inf, dz, hl)
	if str(ft[1]) != "":
		v.put(str(ft[1]), d.p, 0.0, 1.0, tint, dz, d.p.y + 0.4)
