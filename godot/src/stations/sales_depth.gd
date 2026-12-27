extends RefCounted
## Depth for the ship Sales Hall (sales_hall.gd): the makers' zones are
## platforms a step up from the aisles, grated channels cross the nave,
## columns carry lights over it, the makers' lounges upstairs stand on
## timber stages, planting trails from the mezzanine, and the ships, the
## furniture and the people cast shadows.
## Each maker's platform has its own floor, a back wall with its emblem and
## name, a showpiece and floodlit stands for its two full-size ships: rings
## of blocks laid round the ship's oval, so they fit a hull of any size.
## Models: art/voxel/pipeline/sales.py (vx_sl_*), the station halls' (art/voxel/pipeline/depth.py) and shops'
## (shop_depth.py).

const Vary := preload("res://src/art/vx_vary.gd")

const STEP_Z := 6.0             # platform and stage height (4 voxels)
const RAMP := 4.0
const CHANNELS := [23, 32, 62, 74, 88, 96]             # nave rows sunk under a grate
const CHANNEL_LIFT := -18.0
const COLUMN_ROWS := [16.5, 38.5, 64.5, 81.0, 98.0]
const COLUMN_SC := 2.2
const FEST_SC := 2.3
const FEST_LIFT := 76.0
const FEST_ROWS := [38.5, 81.0, 98.0]     # none at 16.5: it hung over the foot of the grand stair and hid you
const AISLES := [[11, 14], [37, 40], [63, 66], [89, 92], [115, 118]]      # rows between the zones
const LOUNGE := Vector2i(7, 3)  # a lounge's stage in tiles, from row 1
const WALL_L := 72.0            # a back wall or floor block (3 tiles)
const WALL_GAPS := [3, 6, 16]   # wall blocks left out as ways through
const RUNNER_POSTS := [17.0, 21.0, 26.0, 30.0, 35.0, 39.0, 65.0, 69.0, 77.0, 84.0, 91.0, 99.0]
const RING_GAP := 24.0          # spacing of a stand's blocks
const SUN := Vector2(0.29, 0.52)

var hall
var bare := false
var steps: Array = []           # raised Rect2s
var shades: Array = []          # [ground point, size, height, floor height]

## shadows_only: for a hall laid out another way (ship_hall.gd).
func _init(h, shadows_only := false):
	hall = h
	bare = shadows_only
	if bare:
		return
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
	for z in range(hall.ZONES.size()):
		_zone(z)
	# lights along the runner
	for py in RUNNER_POSTS:
		for sg in [-1.0, 1.0]:
			hall.add_prop("vx_sl_post", Vector2((75.0 + sg * 2.6) * T, py * T), slot, 0.0, 1.2, Vector2(10, 8))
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
		hall.add_prop("vx_sl_crest_" + maker(k), Vector2(c.x, r.position.y - 6.0), hall.BRAND_SLOT + k, 0.0, 1.0, Vector2.ZERO, hall.DECK_Z + 66.0, r.position.y + 5.0)

## A maker's sign is two models side by side, west and east: one sheet can't
## hold it. Put each half sign_half() apart, the pair centred on the sign.
static func sign_parts(who: String) -> Array:
	return ["vx_sl_sign_" + who, "vx_sl_name_" + who]

## Width of one half in voxels, without its sheet's empty border.
static func sign_half(s: Dictionary) -> float:
	return (float(s.w) - 2.0 * float(s.get("pad", 1))) * float(s.get("fine", 1.0))

func maker(z: int) -> String:
	return str(hall.ZONES[z].short).to_lower()

## A maker's back wall and sign, its showpiece, and the masts that light its
## ships.
func _zone(z: int):
	var T: float = hall.T
	var r: Rect2 = hall.zone_rect(z)
	var who := maker(z)
	var slot: int = hall.BRAND_SLOT + z
	var west: bool = int(hall.ZONES[z].side) < 0
	var y := r.position.y + 5.0
	var halves := sign_parts(who)
	var half_w: float = sign_half(hall.vox.sprite(halves[0])) * hall.V
	var sign_w := half_w * 2.0
	var mid := r.position.x + (33.5 if west else 29.5) * T
	for k in range(int(r.size.x / WALL_L)):
		if k in WALL_GAPS or absf(r.position.x + (k + 0.5) * WALL_L - mid) < sign_w * 0.5 - 37.0:      # a way through, or behind the sign
			continue
		hall.add_prop("vx_sl_wall_" + who, Vector2(r.position.x + (k + 0.5) * WALL_L, y), slot, 0.0, 1.0, Vector2(WALL_L, 8))
	for i in range(2):
		hall.add_prop(halves[i], Vector2(mid + (i - 0.5) * half_w, y + 9.0), slot, 0.0, 1.0, Vector2(half_w, 14))
	hall.add_lamp(Vector2(mid, y + 50.0), 60.0, 170.0, Color(str(hall.ZONES[z].light)), 0.8)
	# the showpiece: in front of the gap between the two ships
	var show := Vector2(mid, r.position.y + 19.6 * T)
	hall.add_prop("vx_sl_show_" + who, show, slot, 0.0, 1.0, Vector2(74, 46))
	hall.add_lamp(show + Vector2(0, 20), 60.0, 120.0, Color(str(hall.ZONES[z].light)), 0.5)
	var ships := 0
	for d in hall.displays:
		if str(d.kind) != "ship" or int(d.zone) != z:
			continue
		ships += 1
		for a in [-2.1, -1.04]:
			var p: Vector2 = d.p + (Vector2(cos(a) * (float(d.rx) + 24.0), sin(a) * (float(d.ry) + 24.0))).rotated(float(d.tilt))
			p.y = maxf(p.y, y + 22.0)
			hall.add_prop("vx_sl_mast", p, slot, 0.0, 1.0, Vector2(18, 12))
	if ships < 2:
		_salon(r.position + Vector2(21.0 if west else 42.0, 10.5) * T, slot, Color(str(hall.ZONES[z].light)))

## Seats among planting, where a maker has no second ship to stand.
func _salon(c: Vector2, slot: int, light: Color):
	for sy in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			var q := c + Vector2(sx * 96.0, sy * 62.0)
			hall.add_prop("vx_decor_sofa", q + Vector2(-40.0, 0), slot, 0.0, 1.0, Vector2(44, 16))
			hall.add_prop("vx_decor_sofa", q + Vector2(40.0, 0), slot, 0.0, 1.0, Vector2(44, 16))
			hall.add_prop("vx_decor_table_round", q, slot, 0.0, 1.0, Vector2(18, 14))
			hall.add_prop("vx_sl_post", c + Vector2(sx * 200.0, sy * 92.0), slot, 0.0, 1.4, Vector2(10, 8))
		for k in [-1.5, -0.5, 0.5, 1.5]:
			hall.add_prop("vx_int_dp_trough", c + Vector2(k * 60.0, sy * 100.0), hall.HALL_SLOT, 0.0, 1.0, Vector2(46, 13))
	for sx in [-1.0, 1.0]:
		hall.add_prop("vx_int_planter_big", c + Vector2(sx * 200.0, 0), hall.HALL_SLOT, 0.0, 1.0, Vector2(28, 20))
	hall.add_lamp(c, 80.0, 260.0, light, 0.8)
	hall.pools.append([c, 240.0, light, 0.16])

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

## Plain polished stone: aisles, nave and mezzanine.
static func stone(x: int, y: int) -> String:
	return "vx_sl_nave" + ["", "_v2", "_v3"][Vary.cell_hash(x, y, 31) % 3]

## One cell of the nave's floor: lit kerbs down its sides, an inlaid runner
## as wide as the grand stair down the middle.
func nave_tile(x: int, y: int) -> Array:
	var T: float = hall.T
	var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
	var nm := stone(x, y)
	var ang := 0.0
	if x == hall.NAVE_X0 or x == hall.NAVE_X1 - 1:
		nm = "vx_sl_kerb"
		ang = 0.0 if x == hall.NAVE_X0 else PI
	elif x >= 73 and x < 77 and y > hall.DECK_D + 1:
		nm = "vx_sl_runner" + ("_v2" if (x + y) % 2 == 0 else "")
	return [nm, p, 0.0, -10000.0 + p.y, hall.HALL_SLOT, ang]

## A maker's floor and the stands on it.
func zone_tiles(z: int) -> Array:
	var T: float = hall.T
	var r: Rect2 = hall.zone_rect(z)
	var slot: int = hall.BRAND_SLOT + z
	var nm := "vx_sl_floor_" + maker(z)
	var out: Array = []
	for i in range(int(r.size.x / WALL_L)):
		var x := r.position.x + (i + 0.5) * WALL_L
		for ey in [r.position.y + T * 0.5, r.end.y - T * 0.5]:
			out.append(["vx_sl_edge_" + maker(z), Vector2(x, ey), STEP_Z, -10000.0 + ey, slot, 0.0])
		for j in range(int((r.size.y - 2.0 * T) / WALL_L)):
			var p := Vector2(x, r.position.y + T + (j + 0.5) * WALL_L)
			out.append([nm + ("_v2" if Vary.cell_hash(i, j, 71 + z) % 9 == 0 else ""), p, STEP_Z, -10000.0 + p.y, slot, 0.0])
	for d in hall.displays:
		if str(d.kind) == "ship" and int(d.zone) == z:
			_stand(out, d, slot)
	return out

## A ship's stand: deck plates inside, then the lit rim, then a lower step
## round the outside, each a ring of blocks turned to face outward.
func _stand(out: Array, d: Dictionary, slot: int):
	var T: float = hall.T
	var c: Vector2 = d.p
	var rx := float(d.rx)
	var ry := float(d.ry)
	var tilt := float(d.tilt)
	for i in range(-int(rx / T) - 1, int(rx / T) + 2):
		for j in range(-int(ry / T) - 1, int(ry / T) + 2):
			var q := Vector2(i, j) * T
			var e := Vector2(q.x / (rx - 30.0), q.y / (ry - 30.0))
			if e.length() < 1.0:
				var p := c + q.rotated(tilt)
				out.append(["vx_sl_plate" + ("_v2" if (i + j) % 2 == 0 else ""), p, STEP_Z, -7000.0 + p.y, slot, tilt])
	for ring in [["vx_sl_step", 10.0, -5000.0], ["vx_sl_rim", 27.0, -3000.0]]:
		for s in ring_spots(rx - ring[1], ry - ring[1], RING_GAP):
			var p2: Vector2 = c + (s[0] as Vector2).rotated(tilt)
			out.append([ring[0], p2, STEP_Z, ring[2] + p2.y, slot, float(s[1]) + tilt])

## Evenly spaced points round an ellipse: [offset, the angle that turns a
## block's front outward].
static func ring_spots(rx: float, ry: float, gap: float) -> Array:
	const N := 720
	var at := PackedFloat32Array([0.0])
	var prev := Vector2(rx, 0)
	for i in range(1, N + 1):
		var q := Vector2(cos(TAU * i / N) * rx, sin(TAU * i / N) * ry)
		at.append(at[i - 1] + prev.distance_to(q))
		prev = q
	var n := ceili(at[N] / gap)
	var out: Array = []
	var k := 0
	for i in range(n):
		while at[k + 1] < at[N] * i / n:
			k += 1
		var u := TAU * k / N
		out.append([Vector2(cos(u) * rx, sin(u) * ry), Vector2(cos(u) / rx, sin(u) / ry).angle() - PI * 0.5])
	return out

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
					tl.append([stone(x, y), p, 0.0, -10000.0 + p.y])
			out.append({"rect": Rect2(cols[0] * T - 8.0, rows[0] * T - 6.0, (cols[1] - cols[0]) * T + 16.0, (rows[1] - rows[0]) * T + 6.0), "tiles": tl})
	# down both sides of every platform: by the nave and by the outer walls
	for cols in [[0, 3], [hall.NAVE_X0 - 1, hall.NAVE_X0], [hall.NAVE_X1, hall.NAVE_X1 + 1], [hall.W - 3, hall.W]]:
		var tg: Array = []
		for y in range(AISLES[0][1], AISLES[-1][0]):
			for x in range(cols[0], cols[1]):
				var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
				tg.append([stone(x, y), p, 0.0, -10000.0 + p.y])
		out.append({"rect": Rect2(cols[0] * T, AISLES[0][1] * T - 2.0, (cols[1] - cols[0]) * T, (AISLES[-1][0] - AISLES[0][1]) * T + 2.0), "tiles": tg})
	for z in range(hall.ZONES.size()):
		var r: Rect2 = hall.zone_rect(z)
		var slot: int = hall.BRAND_SLOT + z
		out.append({"rect": Rect2(r.position.x - 4.0, r.position.y - 24.0, r.size.x + 8.0, r.size.y + 24.0), "tiles": zone_tiles(z)})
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
		if str(d.kind) == "ship" and not bare:
			_stand_shadow(ci, d)
	if not bare:                     # ship_hall.gd paints them block by block
		draw_shades(ci, shades)

## The shadows of a list of props (shades).
func draw_shades(ci: CanvasItem, list: Array):
	var vt: float = hall.vt
	for sh in list:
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

func _ellipse(c: Vector2, rx: float, ry: float, tilt: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(48):
		var u := TAU * i / 48.0
		pts.append(c + Vector2(cos(u) * rx, sin(u) * ry).rotated(tilt))
	return pts

## The stand's shadow on the platform, cut where the stand itself covers it
## (the stand is baked into the floor below this layer).
func _stand_shadow(ci: CanvasItem, d: Dictionary):
	var up := Vector2(0, STEP_Z * hall.vt)
	var foot := _ellipse(d.p - up, float(d.rx), float(d.ry), float(d.tilt))
	var lid := _ellipse(d.p - up - Vector2(0, hall.PLINTH_H * hall.vt), float(d.rx) - 16.0, float(d.ry) - 16.0, float(d.tilt))
	for k in range(3):
		var g := k * 2.0
		for a in Geometry2D.clip_polygons(_ellipse(d.p - up + SUN * 20.0, float(d.rx) + g, float(d.ry) + g, float(d.tilt)), foot):
			for b in Geometry2D.clip_polygons(a, lid):
				if not Geometry2D.is_polygon_clockwise(b) and not Geometry2D.triangulate_polygon(b).is_empty():
					ci.draw_colored_polygon(b, Color(0, 0, 0, 0.16))

func _oval(ci: CanvasItem, c: Vector2, rx: float, ry: float, tilt: float, a: float):
	for k in range(3):
		var pts := PackedVector2Array()
		for i in range(40):
			var u := TAU * i / 40.0
			pts.append(c + Vector2(cos(u) * (rx + k * 5.0), sin(u) * (ry + k * 5.0)).rotated(tilt))
		ci.draw_colored_polygon(pts, Color(0, 0, 0, a))

## A full-size hull's shadow on its plinth (the plinth is baked: _stand()).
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
