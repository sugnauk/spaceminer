extends RefCounted
## Depth for the ship Sales Hall (sales_hall.gd): the makers' zones are
## platforms a step up from the aisles, grated channels cross the nave,
## columns carry lights over it, the makers' lounges upstairs stand on
## timber stages, planting trails from the mezzanine, and the ships, the
## furniture and the people cast shadows.
## Models: the station halls' (art/voxel/pipeline/depth.py) and shops'
## (shop_depth.py).

const Vary := preload("res://src/art/vx_vary.gd")

const STEP_Z := 6.0             # platform and stage height (4 voxels)
const RAMP := 4.0
const CHANNELS := [23, 32, 62, 70]             # nave rows sunk under a grate
const CHANNEL_LIFT := -18.0
const COLUMN_ROWS := [16.5, 38.5, 64.5, 72.0]
const COLUMN_SC := 2.2
const FEST_SC := 2.3
const FEST_LIFT := 76.0
const FEST_ROWS := [16.5, 38.5, 72.0]
const AISLES := [[11, 14], [37, 40], [63, 66], [89, 92]]      # rows between the zones
const LOUNGE := Vector2i(7, 3)  # a lounge's stage in tiles, from row 1
const SUN := Vector2(0.29, 0.52)

var hall
var steps: Array = []           # raised Rect2s
var shades: Array = []          # [ground point, size, height, floor height]

func _init(h):
	hall = h
	for z in range(h.ZONES.size()):
		steps.append(h.zone_rect(z))
	for k in range(h.LOUNGES.size()):
		steps.append(lounge(k))

func lounge(k: int) -> Rect2:
	var T: float = hall.T
	return Rect2((float(hall.LOUNGES[k]) - LOUNGE.x * 0.5) * T, T, LOUNGE.x * T, LOUNGE.y * T)

func rise(p: Vector2) -> float:
	for r: Rect2 in steps:
		var out := maxf(maxf(r.position.x - p.x, p.x - r.end.x), maxf(r.position.y - p.y, p.y - r.end.y))
		if out < RAMP:
			return STEP_Z * clampf(1.0 - out / RAMP, 0.0, 1.0)
	return 0.0

# ------------------------------------------------------------------ build

func build():
	var T: float = hall.T
	var slot: int = hall.HALL_SLOT
	# columns down both sides of the nave and lights strung between them
	for py in COLUMN_ROWS:
		for sg in [-1.0, 1.0]:
			hall.add_prop("vx_int_dp_column", Vector2((75.0 + sg * 8.5) * T, py * T), slot, 0.0, COLUMN_SC, Vector2(36, 24))
	for py in FEST_ROWS:
		hall.add_prop("vx_int_dp_festoon", Vector2(75.0 * T, py * T), slot, 0.0, FEST_SC, Vector2.ZERO, FEST_LIFT, py * T + 0.5)
	# planting over the mezzanine's edge and at its foot
	var dy: float = hall.DECK_D * T
	var last := -9
	for x in range(2, hall.W - 2):
		if not _clear(x):
			continue
		var h := Vary.cell_hash(x, 3, 57)
		if h % 100 < 40:
			hall.add_prop("vx_int_dp_drape" + ["", "_v2", "_v3"][h / 100 % 3], Vector2((x + 0.5) * T, dy + 9.5), slot, 0.0, 1.0, Vector2.ZERO, 7.5, dy + 9.5)
		if x - last >= 7 and _clear(x + 1):
			hall.add_prop("vx_int_dp_trough", Vector2((x + 1.0) * T, dy + 17.0), slot, 0.0, 1.0, Vector2(46, 13))
			last = x
	# the lounges: somewhere to sit under the maker's lights
	for k in range(hall.LOUNGES.size()):
		var r := lounge(k)
		var c := r.get_center()
		for sg in [-1.0, 1.0]:
			hall.add_prop("vx_decor_sofa", c + Vector2(sg * 44.0, 6), 0, 0.0, 1.0, Vector2(44, 16))
		hall.add_prop("vx_decor_table_round", c + Vector2(0, 8), 0, 0.0, 1.0, Vector2(18, 14))
		hall.add_prop("vx_sd_hang_office", Vector2(c.x, r.position.y + 4.0), hall.BRAND_SLOT + k, 0.0, 1.0, Vector2.ZERO, hall.DECK_Z + 30.0, r.position.y + 4.0)

func _clear(x: int) -> bool:
	for k in [-1, 0, 1]:
		if hall.is_stair(Vector2((x + k + 0.5) * hall.T, hall.DECK_D * hall.T)):
			return false
	for l: Vector2 in hall.STAGE_LIFTS:
		if absf(l.x - x - 0.5) < 3.0:
			return false
	return true

func channel(x: int, y: int) -> bool:
	return CHANNELS.has(y) and x > hall.NAVE_X0 + 2 and x < hall.NAVE_X1 - 3

## More baked floor: the aisles between the platforms, the platforms' lit
## edges in their makers' colours. Chunks as in sales_hall.gd build_tiles().
func chunks() -> Array:
	var T: float = hall.T
	var out: Array = []
	for rows in AISLES:
		for cols in [[0, hall.NAVE_X0], [hall.NAVE_X1, hall.W]]:
			var tl: Array = []
			for y in range(rows[0], rows[1]):
				for x in range(cols[0], cols[1]):
					var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
					tl.append([Vary.tile("vx_int_floor_walk", x, y, 13), p, 0.0, -10000.0 + p.y])
			out.append({"rect": Rect2(cols[0] * T - 8.0, rows[0] * T - 6.0, (cols[1] - cols[0]) * T + 16.0, (rows[1] - rows[0]) * T + 6.0), "tiles": tl})
	for z in range(hall.ZONES.size()):
		var r: Rect2 = hall.zone_rect(z)
		var slot: int = hall.BRAND_SLOT + z
		var tl2: Array = []
		for x in range(int(r.size.x / T)):
			tl2.append(["vx_sd_riser", Vector2(r.position.x + (x + 0.5) * T, r.end.y), 0.0, 0.0, slot, 0.0])
		out.append({"rect": Rect2(r.position.x - 4.0, r.end.y - 14.0, r.size.x + 8.0, 22.0), "tiles": tl2})
		for side in [[r.position.x, PI * 0.5], [r.end.x, -PI * 0.5]]:
			var tl3: Array = []
			for y in range(int(r.size.y / T)):
				tl3.append(["vx_sd_riser", Vector2(side[0], r.position.y + (y + 0.5) * T), 0.0, 0.0, slot, side[1]])
			out.append({"rect": Rect2(side[0] - 8.0, r.position.y - 12.0, 16.0, r.size.y + 14.0), "tiles": tl3})
	return out

## The lounges' stages, drawn with the mezzanine chunk that covers columns
## x0..x1.
func stage_tiles(x0: int, x1: int) -> Array:
	var T: float = hall.T
	var out: Array = []
	for k in range(hall.LOUNGES.size()):
		var r := lounge(k)
		var slot: int = hall.BRAND_SLOT + k
		if r.end.x < x0 * T or r.position.x > x1 * T:
			continue
		for x in range(LOUNGE.x):
			for y in range(LOUNGE.y):
				var p := r.position + Vector2(x + 0.5, y + 0.5) * T
				out.append(["vx_sd_stage_timber", p, hall.DECK_Z + STEP_Z, -8800.0 + p.y, slot, 0.0])
			out.append(["vx_sd_riser", Vector2(r.position.x + (x + 0.5) * T, r.end.y), hall.DECK_Z, -7600.0, slot, 0.0])
		for y in range(LOUNGE.y):
			for side in [[r.position.x, PI * 0.5], [r.end.x, -PI * 0.5]]:
				out.append(["vx_sd_riser", Vector2(side[0], r.position.y + (y + 0.5) * T), hall.DECK_Z, -8000.0, slot, side[1]])
	return out

# ---------------------------------------------------------------- shadows

func cast(nm: String, p: Vector2, sc: float, solid: Vector2, z: float):
	var s = hall.vox.sprite(nm)
	if s != null:
		shades.append([p, solid, minf(float(s.get("depth", 16)) * float(s.get("fine", 1.0)) * sc * hall.V, 90.0), z])

## What stands still: drawn once, over the floor and its markings.
func draw_fixed(ci: CanvasItem):
	var T: float = hall.T
	var vt: float = hall.vt
	for k in range(5):
		for x in range(hall.W):
			if not hall.is_stair(Vector2((x + 0.5) * T, hall.DECK_D * T + 4.0)):
				ci.draw_rect(Rect2(x * T, hall.DECK_D * T + 6.0, T, 8.0 + k * 8.0), Color(0, 0, 0, 0.1))
	for r: Rect2 in steps:
		var up: float = hall.DECK_Z if r.position.y < hall.DECK_D * T else 0.0
		for k in range(3):
			ci.draw_rect(Rect2(r.position.x + 3.0, r.end.y + 3.0 - up * vt, r.size.x + k * 1.5, 2.0 + k * 3.0), Color(0, 0, 0, 0.16))
	for d in hall.displays:
		if str(d.kind) == "ship":
			# the plinth on the platform, then the hull on the plinth
			_oval(ci, d.p + SUN * 16.0 - Vector2(0, STEP_Z * vt), float(d.rx), float(d.ry), float(d.tilt), 0.16)
	for sh in shades:
		var p: Vector2 = sh[0] - Vector2(0, float(sh[3]) * vt)
		var h: Vector2 = sh[1] * 0.5
		var o: Vector2 = SUN * float(sh[2])
		for k in range(3):
			var g := h + Vector2.ONE * (float(k) * 2.0 - 1.0)
			var pts := PackedVector2Array()
			for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				pts.append(p + g * c)
				pts.append(p + g * c * 0.9 + o)
			ci.draw_colored_polygon(Geometry2D.convex_hull(pts).slice(1), Color(0, 0, 0, 0.14))

func _oval(ci: CanvasItem, c: Vector2, rx: float, ry: float, tilt: float, a: float):
	for k in range(3):
		var pts := PackedVector2Array()
		for i in range(40):
			var u := TAU * i / 40.0
			pts.append(c + Vector2(cos(u) * (rx + k * 5.0), sin(u) * (ry + k * 5.0)).rotated(tilt))
		ci.draw_colored_polygon(pts, Color(0, 0, 0, a))

## A full-size hull's shadow on its plinth (over draw_plinth()).
func hull_shadow(ci: CanvasItem, d: Dictionary):
	var c: Vector2 = d.p + SUN * 26.0 - Vector2(0, (STEP_Z + hall.PLINTH_H) * hall.vt)
	_oval(ci, c, float(d.rx) - 52.0, float(d.ry) - 44.0, float(d.tilt), 0.17)

## People's shadows, redrawn as they walk.
func draw_live(ci: CanvasItem):
	for n in hall.npcs:
		_blob(ci, n.p)
	for r in hall.reps:
		_blob(ci, r.p)
	_blob(ci, hall.player.p)

func _blob(ci: CanvasItem, p: Vector2):
	if hall.visible_at(p, 30.0, hall.floor_z(p)):
		var c := p + Vector2(2.5, 2.0 - hall.floor_z(p) * hall.vt)
		ci.draw_texture_rect(hall.pool_tex(), Rect2(c.x - 12.0, c.y - 8.4, 24.0, 16.8), false, Color(0, 0, 0, 0.55))
