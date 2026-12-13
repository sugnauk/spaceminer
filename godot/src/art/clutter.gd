extends RefCounted
## Set dressing (v0.29): small chunky voxel clutter for the on-foot areas,
## built by art/voxel/pipeline/clutter.py with the hall planter tree as the
## quality bar (lots of small, uneven bits that read as solid 3D voxels).
## Scenes hand pile() a callable that adds one prop their own way:
##   add.call(model: String, pos: Vector2, solid: Vector2)
## Placement is seeded from the position, so a room dresses the same way
## every visit.

const Vary := preload("res://src/art/vx_vary.gd")

const KITS := {
	"cargo": ["vx_int_clut_crates", "vx_int_clut_barrels", "vx_int_clut_canisters", "vx_int_clut_sacks", "vx_int_clut_junk"],
	"work": ["vx_int_clut_junk", "vx_int_clut_cables", "vx_int_clut_canisters", "vx_int_clut_barrels"],
	"green": ["vx_int_clut_bush", "vx_int_clut_grass", "vx_int_clut_bush"],
	"wall": ["vx_int_clut_pipes", "vx_int_clut_vent"],
}
## collision footprint (world units) for each piece
const SOLID := {
	"vx_int_clut_crates": Vector2(24, 16), "vx_int_clut_barrels": Vector2(20, 14),
	"vx_int_clut_canisters": Vector2(16, 12), "vx_int_clut_sacks": Vector2(20, 14),
	"vx_int_clut_junk": Vector2(20, 14), "vx_int_clut_cables": Vector2(16, 12),
	"vx_int_clut_bush": Vector2(16, 14), "vx_int_clut_grass": Vector2(14, 12),
	"vx_int_clut_pipes": Vector2(46, 8), "vx_int_clut_vent": Vector2(18, 10),
}

static func solid_of(model: String) -> Vector2:
	return SOLID.get(model, Vector2(16, 12))

## One piece from a kit, picked by position.
static func pick(kit: String, p: Vector2, salt := 0) -> String:
	var list: Array = KITS.get(kit, KITS.cargo)
	return list[Vary.cell_hash(int(p.x), int(p.y), salt) % list.size()]

## A small pile of n pieces from a kit around p, spread along dir (the wall
## they lean on runs along dir). Returns the models placed.
static func pile(add: Callable, kit: String, p: Vector2, n := 2, dir := Vector2.RIGHT, gap := 24.0) -> Array:
	var out: Array = []
	var list: Array = KITS.get(kit, KITS.cargo)
	var first := Vary.cell_hash(int(p.x), int(p.y), 3)
	for k in range(n):
		var m: String = list[(first + k) % list.size()]
		var jitter := float(Vary.cell_hash(int(p.x) + k, int(p.y), 5) % 7) - 3.0
		var q := p + dir * (float(k) - (n - 1) * 0.5) * gap + dir.orthogonal() * jitter
		add.call(m, q, solid_of(m))
		out.append(m)
	return out
