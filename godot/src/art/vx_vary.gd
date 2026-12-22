extends RefCounted
## Floor tile variety (v0.29): the voxel pipeline builds worn, uneven floor
## tiles with variants (art/voxel/pipeline/kit_rough.py add_floor_variants):
## a few plain ones with different plates lifted, then one each with a
## feature set in (a hatch, a vent, a cable run, a scuffed patch). tile()
## picks one per grid cell from its position, so a big floor reads as real
## plating rather than one stamp repeated, and the same cell always gets the
## same tile.

## base tile -> [plain variants, feature variants] (named _v2, _v3, ...)
const VARIANTS := {
	"vx_int_floor_dark": [2, 4],
	"vx_int_floor_walk": [2, 4],
	"vx_int_floor_plaza": [1, 2],
	"vx_int_ship_floor": [2, 3],
	"vx_int_bay_floor": [1, 3],
	"vx_int_hangar_deck": [2, 4],
	"vx_int_wall_back": [0, 7],     # v0.37 wall fittings (vent, lamp, cables, sign, pipes, screen, panel)
	"vx_int_deck_front": [0, 7],    # the same fittings on the mezzanine front
	"vx_int_hull_ew": [0, 7],       # and squeezed onto ship hull walls and base partitions
	"vx_bw_wall": [0, 8],           # the home base's own walls (art/voxel/pipeline/walls.py): shelf, screen, planting, art...
	"vx_bw_low": [1, 1],            # its cut-away south walls: a handrail or planting, now and then a ledge
	"vx_bw_side": [1, 0],
	"vx_bw_ice_wall": [0, 7], "vx_bw_ice_low": [1, 1], "vx_bw_ice_side": [1, 0],
	"vx_bw_forge_wall": [0, 7], "vx_bw_forge_low": [1, 1], "vx_bw_forge_side": [1, 0],
	"vx_bw_den_wall": [0, 7], "vx_bw_den_low": [1, 1], "vx_bw_den_side": [1, 0],
	"vx_bw_flank": [0, 2],          # its outer hull
	"vx_at_wall_wood": [0, 2],
	"vx_pr_rock_floor": [3, 1],     # Gravelock prison (art/voxel/pipeline/prison.py): cave floor
	"vx_pr_conc": [0, 3],           # cell block concrete
	"vx_pr_rock_wall": [0, 5],      # rock face walls (mine prop, lamp, pipe, ore, level mark)
	"vx_pr_wall": [0, 4],           # cell block walls (camera, speaker, floodlight, rules board)
}
## per-tile share of plain cells where the default PLAIN is wrong
const PLAIN_OF := {
	"vx_bw_wall": 35, "vx_bw_ice_wall": 30, "vx_bw_forge_wall": 30, "vx_bw_den_wall": 30,
	"vx_bw_flank": 72,
	"vx_at_wall_wood": 50,
	"vx_int_wall_back": 50,
	"vx_int_deck_front": 55,
	"vx_int_hull_ew": 55,
	"vx_pr_rock_floor": 85,
	"vx_pr_conc": 92,
	"vx_pr_rock_wall": 60,
	"vx_pr_wall": 60,
}
## share of cells (out of 100) that get a plain tile
const PLAIN := 90

static func cell_hash(x: int, y: int, salt := 0) -> int:
	var h := (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7fffffff

## The tile to draw at grid cell (x, y) for base tile nm.
static func tile(nm: String, x: int, y: int, salt := 0) -> String:
	var v: Array = VARIANTS.get(nm, [])
	if v.is_empty():
		return nm
	var h := cell_hash(x, y, salt)
	var r := (h / 100) % 9973
	if int(v[1]) == 0 or h % 100 < int(PLAIN_OF.get(nm, PLAIN)):
		var k := r % (int(v[0]) + 1)
		return nm if k == 0 else "%s_v%d" % [nm, 1 + k]
	return "%s_v%d" % [nm, 2 + int(v[0]) + r % int(v[1])]
