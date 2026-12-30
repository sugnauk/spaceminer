extends RefCounted
## Depth for the station halls (exchange.gd): what makes a floor read as a
## place with height instead of a flat plan. The atrium islands are terraces
## a step up from the lanes, the lane between them runs over grated channels,
## columns carry strings of lights over each terrace, plants (or cloth, or
## resin) trail from the mezzanine, and everything casts a shadow.
## Models: art/voxel/pipeline/depth.py (vx_int_dp_*), one look per hall kit.
##
## Fixed shadows are drawn once into the baked floor; live() draws the ones
## that move, under the voxel layer, each frame.

const Vary := preload("res://src/art/vx_vary.gd")
const ShopDepth := preload("res://src/stations/shop_depth.gd")

const ISLE_Z := 6.0             # terrace height (4 voxels)
const RAMP := 4.0               # how far out from its edge you start to step up
const CHANNEL_LIFT := -18.0     # a channel's grate is level with the floor (12 voxels deep)
const SPAN := 85.5              # half the distance between the two columns of a string of lights
const FEST_LIFT := 33.0         # its low end (the model hangs from its top)
const SUN := Vector2(0.29, 0.52)   # shadow offset per unit of height (the hall's sun_dir)
const MAX_H := 46.0
const DRONES := 2               # parcel drones over each floor
const DRONE_Z := 82.0

## Light moving under the grates and round the centrepiece, per region kit.
const FLOW := {"": Color(1.0, 0.72, 0.35, 0.2), "white": Color(0.35, 0.9, 1.0, 0.2), "clan": Color(1.0, 0.4, 0.1, 0.34),
	"hive": Color(1.0, 0.15, 0.25, 0.3), "gilt": Color(0.3, 0.95, 0.85, 0.22)}

var room
var isles: Array = []           # per floor: terrace Rect2s (room space)
var shades: Array = []          # per floor: [ground point, footprint size, height, floor height]
var centres: Array = []         # per floor: centrepiece points
var flow: Color
var shops                       # the shops' stages, trenches, walls and rails (shop_depth.gd)

func _init(r):
	room = r
	flow = FLOW.get(r.kit, FLOW[""])
	for f in range(r.FLOORS.size()):
		shades.append([])
		centres.append([])
		isles.append(_isles(f))
	shops = ShopDepth.new(r)

## The terraces of floor f, on whole tiles.
func _isles(f: int) -> Array:
	var T: float = room.T
	var ais: Array = room.aisles(f)
	var out: Array = []
	var bands: Array = [[14, 25]] if room.is_quarter(f) else [[14, 19], [20, 25]]
	for i in range(1, ais.size() - 1):
		var x0 := -1
		var x1 := -1
		for x in range(int(ais[i]), int(ais[i + 1]) + 1):
			if room._in_isle(ais, x + 0.5, 16.5) and x + 0.5 > float(ais[i]) and x + 0.5 < float(ais[i + 1]):
				x0 = x if x0 < 0 else x0
				x1 = x + 1
		if x0 < 0:
			continue
		for rows in bands:
			out.append(Rect2(x0 * T, room.oy(f) + rows[0] * T, (x1 - x0) * T, (rows[1] - rows[0]) * T))
	return out

## How far a point stands above the atrium floor: a short ramp at each edge.
func rise(f: int, p: Vector2) -> float:
	for r: Rect2 in isles[f]:
		if p.y < r.position.y - RAMP or p.y > r.end.y + RAMP or p.x < r.position.x - RAMP or p.x > r.end.x + RAMP:
			continue
		var out := maxf(maxf(r.position.x - p.x, p.x - r.end.x), maxf(r.position.y - p.y, p.y - r.end.y))
		return ISLE_Z * clampf(1.0 - out / RAMP, 0.0, 1.0)
	return 0.0

# ------------------------------------------------------------------ build

func build(f: int):
	_terraces(f)
	_columns(f)
	_edge(f)

func _terraces(f: int):
	var T: float = room.T
	var slot: int = room.HALL_SLOT
	for r: Rect2 in isles[f]:
		var nx := int(round(r.size.x / T))
		var ny := int(round(r.size.y / T))
		for y in range(ny):
			for x in range(nx):
				var p := r.position + Vector2(x + 0.5, y + 0.5) * T
				var k := Vary.cell_hash(int(p.x), int(p.y), 41) % 25      # _v4 has a stud in it
				room.add_static("vx_int_dp_isle" + (["", "_v2", "_v3"][k % 3] if k > 0 else "_v4"), p, slot, 0.0, ISLE_Z, -8500.0 + p.y - room.oy(f))
			for side in [[r.position.x, PI * 0.5], [r.end.x, -PI * 0.5]]:
				room.add_static("vx_int_dp_kerb", Vector2(side[0], r.position.y + (y + 0.5) * T), slot, side[1], 0.0, -8400.0)
		for x in range(nx):
			var px := r.position.x + (x + 0.5) * T
			room.add_static("vx_int_dp_kerb", Vector2(px, r.position.y), slot, PI, 0.0, -8450.0)
			room.add_static("vx_int_dp_kerb", Vector2(px, r.end.y), slot, 0.0, 0.0, -8300.0)
		room.add_static("vx_int_dp_step", Vector2(r.get_center().x, r.end.y + 8.0), slot, 0.0, 0.0, -8200.0)

## Is this atrium tile a grated channel (the lane between two terraces)?
func channel(f: int, x: int, y: int) -> bool:
	if room.is_quarter(f):
		return room.quarter.stream(x, y)
	if y != 19:
		return false
	var px: float = (x + 0.5) * room.T
	for r: Rect2 in isles[f]:
		if px > r.position.x and px < r.end.x:
			return true
	return false

## Two columns at the back of each north terrace and the lights between them.
func _columns(f: int):
	var T: float = room.T
	for r: Rect2 in isles[f]:
		if int(round((r.position.y - room.oy(f)) / T)) != 14:
			continue
		if room.is_quarter(f) and r.size.x < 10.0 * T:
			continue          # the kitchen and the workshop stand against its back edge
		var c := Vector2(r.get_center().x, r.position.y + 11.0)
		if r.size.x < SPAN * 2.0 + 12.0:
			room.add_prop("vx_int_dp_column", c, room.HALL_SLOT, 0.0, Vector2(20, 14))
			continue
		for s in [-1.0, 1.0]:
			room.add_prop("vx_int_dp_column", c + Vector2(s * SPAN, 0), room.HALL_SLOT, 0.0, Vector2(20, 14))
		room.add_prop("vx_int_dp_festoon", c, room.HALL_SLOT, 0.0, Vector2.ZERO, FEST_LIFT + ISLE_Z, c.y + 0.5)
		var lc: Color = room.lamp_col
		room.glow(c + Vector2(0, 0.8 * T), 100.0, Color(lc.r, lc.g, lc.b, 0.13))

## The mezzanine's edge: things trailing over it, planting at its foot.
func _edge(f: int):
	var T: float = room.T
	var dy: float = room.oy(f) + room.DECK_D * T
	var bays: Array = room.FLOORS[f].get("bays", [])
	var last := -9
	for x in range(10, room.floor_w(f) - 1):
		if not _clear(f, x, bays):
			continue
		var h := Vary.cell_hash(x, f, 57)
		if h % 100 < 45:
			room.add_prop("vx_int_dp_drape" + ["", "_v2", "_v3"][h / 100 % 3], Vector2((x + 0.5) * T, dy + 9.5), room.HALL_SLOT, 0.0, Vector2.ZERO, 7.5, dy + 9.5)
		# not in front of a door (every seventh facade tile)
		if x - last >= 6 and _clear(f, x + 1, bays) and x % 7 != 3 and (x + 1) % 7 != 3:
			room.add_prop("vx_int_dp_trough", Vector2((x + 1.0) * T, dy + 17.0), room.HALL_SLOT, 0.0, Vector2(46, 13))
			last = x

func _clear(f: int, x: int, bays: Array) -> bool:
	for k in [-1, 0, 1]:
		if room._is_stair_col(f, x + k):
			return false
	for b in bays:
		if x >= int(b) - 1 and x <= int(b) + 6:
			return false
	return x < room.floor_w(f) - 1

## The plaza's centrepiece.
func centrepiece(f: int, p: Vector2):
	room.add_prop("vx_int_dp_centre", p, room.HALL_SLOT, 0.0, Vector2(44, 38))
	room.lamp(p + Vector2(0, room.T))
	room.glow(p, 74.0, Color(flow.r, flow.g, flow.b, 0.22))
	centres[f].append(p)

# ---------------------------------------------------------------- shadows

## A solid thing standing at p throws a shadow (nm: its model, for height).
func cast(f: int, nm: String, p: Vector2, foot: Vector2, z: float):
	var s = room.vox.sprite(nm)
	if s != null:
		shades[f].append([p, foot, minf(float(s.get("depth", 16)) * float(s.get("fine", 1.0)) * room.V, MAX_H), z])

## Fixed shadows, drawn into a baked floor chunk (ci) covering rect.
func draw_fixed(ci: CanvasItem, f: int, rect: Rect2):
	var T: float = room.T
	# the mezzanine and the terraces shade the floor at their foot
	var dy: float = room.oy(f) + room.DECK_D * T + 6.0
	for k in range(5):
		for x in range(room.floor_w(f)):
			if not room._is_stair_col(f, x) and rect.grow(T).has_point(Vector2(x * T, dy)):
				ci.draw_rect(Rect2(x * T, dy, T, 7.0 + k * 7.0), Color(0, 0, 0, 0.09))
	for r: Rect2 in isles[f]:
		for k in range(3):
			ci.draw_rect(Rect2(r.position.x + 3.0, r.end.y + 3.0, r.size.x + k * 1.5, 1.5 + k * 2.0), Color(0, 0, 0, 0.12))
	shops.draw_fixed(ci, f, rect)
	draw_casts(ci, f, rect)

## What stands on the floor throws its shadow.
func draw_casts(ci: CanvasItem, f: int, rect: Rect2):
	var vt: float = room.vox.view_tan
	for sh in shades[f]:
		var p: Vector2 = sh[0] - Vector2(0, float(sh[3]) * vt)
		if not rect.grow(70.0).has_point(p):
			continue
		var h: Vector2 = sh[1] * 0.5
		var o: Vector2 = SUN * float(sh[2])
		for k in range(3):
			var g := h + Vector2.ONE * (float(k) * 2.0 - 1.0)
			var pts := PackedVector2Array()
			for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				pts.append(p + g * c)
				pts.append(p + g * c * 0.9 + o)
			ci.draw_colored_polygon(Geometry2D.convex_hull(pts).slice(1), Color(0, 0, 0, 0.13))

## Shadows of what moves: people, bots and the drones overhead.
func draw_live(ci: CanvasItem):
	var f: int = room.fl
	for n in room.crowd.floors[f]:
		if n.vis and str(n.state) != "gone":
			_blob(ci, n.p, 12.0, 0.5)
	if room.pets != null:
		room.pets.shade(func(p, r): _blob(ci, p, r, 0.5))
	if room.fun != null:
		room.fun.shade(func(p, r): _blob(ci, p, r, 0.5))
	if room.day != null:
		room.day.draw_dark(ci)
	for k in room.keepers:
		if int(k.fl) == f and not k.has("away") and room.visible_at(k.p, 30.0, float(k.z)):
			_blob(ci, k.p, 12.0, 0.5)
	_blob(ci, room.player.p, 12.0, 0.55)
	for i in range(DRONES):
		var p := drone_at(f, i)
		if room.visible_at(p, 40.0):
			_blob(ci, p + SUN * 30.0, 24.0, 0.42)

func _blob(ci: CanvasItem, p: Vector2, r: float, a: float):
	var c := p + Vector2(2.5, 2.0 - room.floor_z(p) * room.vox.view_tan)
	ci.draw_texture_rect(room.pool_tex, Rect2(c.x - r, c.y - r * 0.7, r * 2.0, r * 1.4), false, Color(0, 0, 0, a))

# ----------------------------------------------------------------- moving

## Light drifting along the channels and playing round the centrepieces.
func draw_flow(ci: CanvasItem):
	var f: int = room.fl
	if room.is_quarter(f):
		room.quarter.draw_flow(ci, room.pool_tex)
		return
	for i in range(isles[f].size()):
		var r: Rect2 = isles[f][i]
		if i % 2 == 1:
			continue          # one channel to each pair of terraces
		var y: float = r.end.y + 0.5 * room.T
		for k in range(3):
			var u := fposmod(room.t * 0.045 + k / 3.0 + i * 0.13, 1.0)
			var p := Vector2(lerpf(r.position.x, r.end.x, u), y)
			if room.visible_at(p, 50.0):
				var a := flow.a * sin(u * PI)
				ci.draw_texture_rect(room.pool_tex, Rect2(p - Vector2(40, 11), Vector2(80, 22)), false, Color(flow.r, flow.g, flow.b, a))
	for c in centres[f]:
		if room.visible_at(c, 90.0):
			var k2 := 0.75 + 0.15 * sin(room.t * 2.1) + 0.1 * sin(room.t * 5.3)
			ci.draw_texture_rect(room.pool_tex, Rect2(c - Vector2(52, 62), Vector2(104, 92)), false, Color(flow.r, flow.g, flow.b, flow.a * k2))

## Parcel drones cross each floor high over the outer lanes.
func drone_at(f: int, i: int) -> Vector2:
	var w: float = room.floor_w(f) * room.T
	var run := w + 400.0
	var x := fposmod(room.t * (34.0 + i * 9.0) + i * run * 0.55 + f * 210.0, run) - 200.0
	return Vector2(x if i % 2 == 0 else w - x, room.lane_y(f, 1 if i % 2 == 0 else 3) + sin(room.t * 0.5 + i) * 6.0)

func draw_drones(v):
	for i in range(DRONES):
		var p := drone_at(room.fl, i)
		if not room.visible_at(p, 60.0, DRONE_Z):
			continue
		var z: float = DRONE_Z + sin(room.t * 1.7 + i * 2.0) * 2.0
		v.put("vx_int_clut_crates", p, 0.0, 0.7, room.tint(room.HALL_SLOT), z - 13.0, p.y)
		v.put("vx_drone_collector", p, 0.0 if i % 2 == 0 else PI, 0.6, room.tint(room.HALL_SLOT), z, p.y + 0.2)
