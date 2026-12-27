extends RefCounted
## Life in the scenery: the plants and rocks of open ground come in several
## shapes, and trees lean in the wind, fountains run, adverts change, the
## barber's pole turns and the grill burns. Everything is a voxel model swapped
## for the next one (art/voxel/pipeline: nature.py, street.py, shops.py).
##
## varied() picks a prop's shape from where it stands, so a place always looks
## the same and layouts (seeded, checked by tests) never change. pose() gives
## the model to draw this frame. Visual only.

const Vary := preload("res://src/art/vx_vary.gd")

## name -> how many shapes it has (named _v2, _v3 ...)
const SHAPES := {"vx_ter_tree_0": 3, "vx_ter_tree_1": 2, "vx_ter_bush": 2, "vx_ter_grass": 2}
## boulders wear the ground they lie on (SurfaceGen's styles)
const STONE := {"sand": "_sand", "ash": "_ash", "snow": "_snow"}
## name -> [frames, frames a second]: base, _f1, _f2 ...
const FRAMES := {
	"vx_city_fountain": [4, 6.0],
	"vx_city_billboard": [3, 0.2],
	"vx_sh_barber_pole": [4, 5.0],
	"vx_sh_kitchen_grill": [3, 7.0],
	"vx_we_drip": [4, 5.0],
}
## Biome plants with wind poses (flora.py), all shapes
const WINDY := ["palm", "palm_v2", "acacia", "jungle", "willow", "birch", "birch_v2", "snowpine", "snowpine_v2", "dead", "bamboo", "lumen", "spore",
	"broad", "broad_v2", "reeds", "tallgrass", "tallgrass_v2", "bloom"]
## Washing on lines and poles (wear.py)
const WASHING := ["vx_we_wash_a", "vx_we_wash_b", "vx_we_rail_a", "vx_we_rail_b"]
const WIND := 0.9            # how fast a gust passes, radians a second
const LEAN := 0.4            # how much of the wave a plant stands upright through

static var plants := {}      # every shape of plant that has wind poses
static var last_load := -1   # drawn frame that last loaded a new model

static func setup():
	for nm in WINDY:
		plants["vx_fl_" + nm] = true
	for nm in WASHING:
		plants[nm] = true
	for nm in SHAPES:
		plants[nm] = true
		for k in range(2, int(SHAPES[nm]) + 1):
			plants["%s_v%d" % [nm, k]] = true

## The shape of model nm that grows or lies at p, on ground of this style.
static func varied(nm: String, p: Vector2, style := "") -> String:
	if nm.begins_with("vx_ter_boulder_"):
		var st := str(STONE.get(style, ""))
		return nm if nm.ends_with(st) else nm + st
	var n: int = SHAPES.get(nm, 1)
	if n < 2:
		return nm
	var k := (Vary.cell_hash(int(p.x), int(p.y), 5) / 7) % n
	return nm if k == 0 else "%s_v%d" % [nm, k + 1]

## The wind pose of a plant at p now.
static func lean(nm: String, p: Vector2, t: float) -> String:
	if not plants.has(nm):
		return nm
	# gusts cross the field from the west; a sway of its own on top
	var s := sin(t * WIND - p.x * 0.006 - p.y * 0.002) + 0.35 * sin(t * 2.3 + p.x * 0.31 + p.y * 0.17)
	return nm + "_w1" if s > LEAN else nm + "_w0" if s < -LEAN - 0.3 else nm

## Which model to draw for nm at p, t seconds into the scene.
static func pose(v, nm: String, p: Vector2, t: float) -> String:
	if plants.is_empty():
		setup()
	var to := lean(nm, p, t)
	if to == nm and FRAMES.has(nm):
		var f: Array = FRAMES[nm]
		var k := int(t * float(f[1]) + p.x * 0.37) % int(f[0])
		if k > 0:
			to = "%s_f%d" % [nm, k]
	if to == nm or ready_now(v, to):
		return to
	return nm

## Load at most one new pose a frame, so a wood coming into view never hitches.
static func ready_now(v, nm: String) -> bool:
	if not v.sprites.has(nm):
		var now := Engine.get_process_frames()
		if now == last_load:
			return false
		last_load = now
	return v.sprite(nm) != null
