extends RefCounted
## Depth for the station shops (exchange.gd, owned by hall_depth.gd): each
## shop is a room with levels. Its floor is its trade's own material; the
## back of a mezzanine shop (counter, keeper, wall of stock) is a stage a
## step up behind a lit riser, with a grated trench across the entrance (its last row); a
## front-row shop, seen from behind, has its sales floor raised instead and
## the counter in the well behind it. A short wall beside the counters parts
## the neighbours: in front of it you walk from shop to shop. The trade's
## goods hang from a rail overhead.
## The mezzanine lounges stand on a terrace of the hall's paving.
## Models: art/voxel/pipeline/shop_depth.py (vx_sd_*).
##
## Showroom.gd lays the fittings out on a flat floor; settle() then lifts
## whatever stands on a stage, so it needs to know nothing about them.

const Items := preload("res://src/stations/shop_items.gd")
const LocalShops := preload("res://src/stations/local_shops.gd")
const Vary := preload("res://src/art/vx_vary.gd")

const STAGE_Z := 6.0            # stage height (4 voxels)
const RAMP := 4.0               # how far out from its edge you start to step up
const TRENCH_LIFT := -18.0
const HANG_LIFT := 33.0         # the low end of what hangs overhead
const WALL := Vector2(6.0, 51.0)  # a dividing wall: beside the counters only, the shop floors join in front of it
const WALL_Y := 25.5            # its centre from the back wall (mezzanine shops)
const WALL_Y_S := 29.5          # and from the south end in a front-row shop, whose counter is there

## What each trade's floor, trench and rail look like.
const TRADE := {
	"barber": "timber", "threads": "timber", "bar": "timber", "cafe": "timber",
	"noodles": "tile", "grill": "tile", "food2": "tile", "rations": "steel", "pharmacy": "tile",
	"guns": "steel", "armour": "steel", "helmets": "steel", "ordnance": "steel",
	"decor": "stone", "contracts": "ops", "hidden": "office", "law": "office", "yard": "office", "modules": "office", "haulers": "office"}
## Stage depth in world units from the back wall, where the fittings need
## other than STAGE_D: it ends just past the counter, clear of the stock.
const STAGE_D := 37.0
const STAGES := {"guns": 50.0, "armour": 54.0, "barber": 48.0, "threads": 42.0,
	"noodles": 36.0, "grill": 36.0, "cafe": 36.0, "bar": 36.0}
## Front-row shops: the raised sales floor, from here in whole tiles.
const SOUTH_Y := 10.0
const SOUTH_ROWS := 3
const SOUTH_ROWS_FOOD := 2
## Mezzanine lounges: floor id -> [first column, columns].
const LOUNGES := {"lobby": [18, 8], "food": [36, 12], "gear": [36, 10], "ship": [52, 8], "quarter": [34, 7]}
const LOUNGE_ROWS := 4

var room
var stages: Array = []          # per floor: raised Rect2s (room space)

static func trade(zone_id: String) -> String:
	return str(TRADE.get(zone_id, "works"))

## What shop z's floor is laid with: its trade's, or the local one.
func laid(z: int) -> String:
	var id := str(Items.ZONES[z].id)
	return LocalShops.floor_of(room.kit) if not LocalShops.at(room.local_key(), id).is_empty() else trade(id)

func _init(r):
	room = r
	for f in range(r.FLOORS.size()):
		stages.append([lounge(f)])
	for z in range(Items.ZONES.size()):
		if r.zone_open(z):
			stages[r.zone_floor(z)].append(stage(z))

## The raised part of shop z.
func stage(z: int) -> Rect2:
	var r: Rect2 = room.shop_rect(z)
	var id := str(Items.ZONES[z].id)
	if room.big_store(z):
		return room.Stores.stage(id, r)
	if str(Items.ZONES[z].row) == "n":
		return Rect2(r.position, Vector2(r.size.x, STAGES.get(id, STAGE_D)))
	var rows := SOUTH_ROWS_FOOD if room.Showroom.FOOD_SHOPS.has(id) else SOUTH_ROWS
	rows += room.shop_size(z).y - room.SHOP_D
	return Rect2(r.position + Vector2(0, SOUTH_Y), Vector2(r.size.x, rows * room.T))

func lounge(f: int) -> Rect2:
	if not LOUNGES.has(str(room.FLOORS[f].id)):
		return Rect2(-1e6, -1e6, 0, 0)
	var l: Array = LOUNGES[str(room.FLOORS[f].id)]
	return Rect2(room.at(f, float(l[0]), 0.0), Vector2(int(l[1]), LOUNGE_ROWS) * room.T)

## How far a point stands above the floor round it.
func rise(f: int, p: Vector2) -> float:
	for r: Rect2 in stages[f]:
		if not r.grow(RAMP).has_point(p):
			continue
		var out := maxf(maxf(r.position.x - p.x, p.x - r.end.x), maxf(r.position.y - p.y, p.y - r.end.y))
		if out < RAMP:
			return STAGE_Z * clampf(1.0 - out / RAMP, 0.0, 1.0)
	return 0.0

# ------------------------------------------------------------------ build

## The floor tile at (x, y) of floor f, in shop z.
func floor_tile(z: int, f: int, x: int, y: int, lift: float, order: float):
	var tr := laid(z)
	var p: Vector2 = room.at(f, x + 0.5, y + 0.5)
	var slot: int = room.ZONE_SLOT + int(Items.ZONES[z].sector)
	var col := int(floor((p.x - room.shop_rect(z).position.x) / room.T))
	var row := int(floor((p.y - room.shop_rect(z).position.y) / room.T))
	var sz: Vector2i = room.shop_size(z)
	if row == sz.y - 1 and str(Items.ZONES[z].row) == "n" and room.zone_open(z) and col > 0 and col < sz.x - 1:
		room.add_static("vx_sd_trench_%s%s" % [tr, "_v2" if x % 2 == 1 else ""], p, slot, 0.0, lift + TRENCH_LIFT, order)
	else:
		room.add_static("vx_sd_floor_%s%s" % [tr, "_v2" if Vary.cell_hash(x, y, 63) % 4 == 0 else ""], p, slot, 0.0, lift, order)

## The stage, walls and rail of shop z.
func build(z: int):
	if room.big_store(z):
		return
	var zd: Dictionary = Items.ZONES[z]
	var T: float = room.T
	var f: int = room.zone_floor(z)
	var north := str(zd.row) == "n"
	var fz: float = room.shop_z(z)
	var slot: int = room.ZONE_SLOT + int(zd.sector)
	var tr := laid(z)
	var r: Rect2 = room.shop_rect(z)
	var s := stage(z)
	var rows := ceili(s.size.y / T)
	for y in range(rows):
		for x in range(room.shop_size(z).x):
			var p := Vector2(r.position.x + (x + 0.5) * T, s.end.y - (rows - y - 0.5) * T)
			room.add_static("vx_sd_stage_" + tr, p, slot, 0.0, fz + STAGE_Z, -8800.0 + p.y - room.oy(f))
	for x in range(room.shop_size(z).x):
		room.add_static("vx_sd_riser", Vector2(r.position.x + (x + 0.5) * T, s.end.y), slot, 0.0, fz, -7600.0)
	# neighbours share the wall between them
	for wx in [r.position.x, r.end.x]:
		var c := Vector2(wx, r.position.y + (WALL_Y if north else r.size.y - WALL_Y_S))
		var rect := Rect2(c - WALL * 0.5, WALL)
		if room.solids.has(rect):
			continue
		room.solids.append(rect)
		room.add_prop("vx_sd_wall" if north else "vx_sd_wall_low", c, room.HALL_SLOT, 0.0, Vector2.ZERO, fz, r.position.y + 12.0 if north else rect.position.y)
		for k in range(2):
			var h: float = [28.0, 18.0][k] if north else 8.0
			room.depth.shades[f].append([c + Vector2(0, -12.5 + k * 25.5), Vector2(6, 25), h * room.V, fz])
	if north:
		# the kitchens' menu boards fill their wall: lanterns hang over the tables instead
		var hy := r.position.y + (r.size.y - 8.0 if room.Showroom.FOOD_SHOPS.has(str(zd.id)) else 14.0)
		room.add_prop("vx_sd_hang_" + tr, Vector2(r.get_center().x, hy), slot, 0.0, Vector2.ZERO, fz + HANG_LIFT, hy)
	else:
		for x in range(room.shop_size(z).x):
			var lp := Vector2(r.position.x + (x + 0.5) * T, r.end.y + 4.0)
			room.add_prop("vx_sd_ledge", lp, room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0, lp.y)
		room.solids.append(Rect2(r.position.x, r.end.y + 1.0, r.size.x, 6.0))

## The terrace under floor f's mezzanine lounge.
func build_lounge(f: int):
	var T: float = room.T
	var r := lounge(f)
	for x in range(int(r.size.x / T)):
		for y in range(LOUNGE_ROWS):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			room.add_static("vx_int_dp_isle" + ["", "_v2", "_v3"][Vary.cell_hash(int(p.x), int(p.y), 41) % 3], p, room.HALL_SLOT, 0.0, room.DECK_Z + STAGE_Z, -8800.0 + y)
		room.add_static("vx_int_dp_kerb", Vector2(r.position.x + (x + 0.5) * T, r.end.y), room.HALL_SLOT, 0.0, room.DECK_Z, -7600.0)
	for y in range(LOUNGE_ROWS):
		for side in [[r.position.x, PI * 0.5], [r.end.x, -PI * 0.5]]:
			room.add_static("vx_int_dp_kerb", Vector2(side[0], r.position.y + (y + 0.5) * T), room.HALL_SLOT, side[1], room.DECK_Z, -8000.0)

## Lift what shop z's fittings put on its floor since the marks (see marks())
## onto the stage. Whatever is already off the floor keeps its height.
func settle(z: int, from: Dictionary):
	var f: int = room.zone_floor(z)
	var fz: float = room.shop_z(z)
	for i in range(int(from.props), room.props[f].size()):
		var pr: Array = room.props[f][i]
		if is_equal_approx(float(pr[4]), fz):
			pr[4] = fz + rise(f, pr[1])
	for i in range(int(from.shades), room.depth.shades[f].size()):
		var sh: Array = room.depth.shades[f][i]
		if is_equal_approx(float(sh[3]), fz):
			sh[3] = fz + rise(f, sh[0])
	for i in range(int(from.keepers), room.keepers.size()):
		room.keepers[i].z = fz + rise(f, room.keepers[i].p)

func marks(f: int) -> Dictionary:
	return {"props": room.props[f].size(), "shades": room.depth.shades[f].size(), "keepers": room.keepers.size()}

# ---------------------------------------------------------------- shadows

## Each stage shades the floor at its foot (drawn into the baked floor).
func draw_fixed(ci: CanvasItem, f: int, rect: Rect2):
	for r: Rect2 in stages[f]:
		var up: float = room.base_z(r.get_center())
		var y: float = r.end.y + 3.0 - up * room.vox.view_tan
		if rect.grow(200.0).has_point(Vector2(r.get_center().x, y)):
			for k in range(3):
				ci.draw_rect(Rect2(r.position.x + 3.0, y, r.size.x - 6.0, 2.0 + k * 2.5), Color(0, 0, 0, 0.13))
