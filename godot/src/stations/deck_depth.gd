extends RefCounted
## Depth for bases and hangars (home_base.gd and hangar.gd, `room.depth`),
## the same idea as the station halls (hall_depth.gd): terraces a step up
## from the floor, grated trenches sunk into it, arches, beams and trusses
## overhead, the hull dropping away below the walls, and a shadow under
## everything.
## Models: art/voxel/pipeline/base_depth.py (vx_bd_*) and the halls' terrace
## and channel pieces (depth.py, vx_int_dp_*).
##
##   * draw_under(): baked layers with the trenches (under the plain floor) and
##     the terraces and hull (over it), in the models' own colours;
##   * shade: one mesh of fixed shadows, built once (bake_shadows()), and
##     soft spots under what moves (draw_live());
##   * over: the trusses and the crane, on a voxel layer of their own that
##     turns see-through while you walk behind them.
##
## Terraces only change how high you stand (rise()); you walk on and off
## them anywhere, so they never block a way through.

const Voxel := preload("res://src/art/voxel.gd")
const Vary := preload("res://src/art/vx_vary.gd")

const T := 24.0
const V := 1.5
const ISLE_Z := 6.0             # terrace height (4 voxels)
const RAMP := 4.0               # how far out from its edge you start to step up
const CHANNEL_LIFT := -18.0     # a trench's grate is level with the floor
const SKIRT_LIFT := -61.0       # the hull hangs from the floor's edge
const FLANK_LIFT := -37.0       # the hull's side, its first step just under the floor
const SKIRT_ROWS := 3           # and needs this many empty tiles below it
const TRUSS_Z := 72.0
const HOIST_Z := 24.0
const SUN := Vector2(0.29, 0.52)   # shadow offset per unit of height
const MAX_H := 52.0
const SOFT := 3.5               # soft edge of a shadow
const DARK := 0.34
const DAIS_R := 72.0

## Raised floors in a hub base, room-local tiles [x, y, w, h].
const HUB_ISLES := {"armoury": [[6, 4, 10, 2]], "workshop": [[4, 2, 8, 4]], "paint": [[3, 2, 4, 4]],
	"quarters": [[7, 0, 3, 3], [6, 4, 4, 4], [19, 0, 3, 3]], "common": [[7, 2, 7, 4]], "hydro": [[0, 1, 3, 5], [7, 1, 3, 5]], "trophy": [[0, 1, 2, 6], [6, 2, 4, 4]],
	"hire": [[0, 4, 3, 3], [6, 2, 4, 4]]}
## and in a base on the old grid (a station you own).
const GRID_ISLES := {"armoury": [[2, 4, 18, 2]], "workshop": [[4, 2, 7, 4]], "quarters": [[7, 1, 3, 4]], "ops": [[2, 2, 6, 4]],
	"trophy": [[1, 2, 8, 4]], "hydro": [[1, 2, 3, 5], [6, 2, 3, 5]], "reactor": [[2, 1, 6, 5]], "lifesup": [[1, 1, 8, 4]], "ore": [[2, 1, 17, 5]]}
## Trenches: [x, y, length, 0 east-west or 1 north-south]; negative x and y
## count from the far side, length 0 runs to the far wall.
const HUB_TRENCH := {"armoury": [[0, 2, 0, 0]], "workshop": [[0, 1, 13, 0]], "paint": [[0, 1, 0, 0]], "hydro": [[3, 0, 0, 1], [6, 0, 0, 1]],
	"cargo": [[1, -5, 0, 0]]}
const GRID_TRENCH := {"armoury": [[0, 2, 0, 0]], "ore": [[0, 7, 0, 0]], "hydro": [[5, 0, 0, 1]], "reactor": [[0, 6, 0, 0]], "lifesup": [[0, 5, 0, 0]]}
const BAY_TRENCH := [[2, 1, -3, 1], [-3, 1, -3, 1]]

## Casters that aren't one block on the floor: [offset, size, underside, thickness].
const CAST := {
	"vx_bd_arch": [[Vector2(-51, 0), Vector2(9, 11), 0.0, 60.0], [Vector2(51, 0), Vector2(9, 11), 0.0, 60.0], [Vector2.ZERO, Vector2(106, 10), 44.0, 6.0]],
	"vx_bd_beam": [[Vector2(-114, 0), Vector2(8, 10), 0.0, 60.0], [Vector2(114, 0), Vector2(8, 10), 0.0, 60.0], [Vector2.ZERO, Vector2(230, 8), 44.0, 8.0]],
	"vx_at_lamp": [[Vector2.ZERO, Vector2(9, 7), 0.0, 8.0], [Vector2(4, 0), Vector2(12, 10), 28.0, 8.0]],
	"vx_at_rug": [], "vx_int_platform": [], "vx_int_lift": [], "vx_int_mat": [], "vx_at_art": [], "vx_int_banner": [], "vx_int_wall_low": [],
	"vx_int_wall_low_side": [], "vx_int_mirror": []}

var room
var kit := "_white"
var isles: Array = []           # Rect2, world units
var trenches: Array = []        # [Rect2, kit]
var dais = null                 # the hub's round dais: its centre
var tiles: Array = []           # baked pieces: [model, p, angle, lift, order, layer]
var layer := 0                  # which baked layer _put() adds to (a room's id; -1: a hangar's hull)
var trusses: Array = []         # [model, p]
var rail := Vector3.ZERO        # the hoist's run: x0, x1, y (hangars)
var shade: Node2D
var fixed: Node2D
var flows: Node2D
var over = null                 # Voxel layer for the trusses
var over_a := 1.0
var verts := PackedVector2Array()
var cols := PackedColorArray()
var idx := PackedInt32Array()
var spot: Texture2D
var glow_col := Color(0.35, 0.9, 1.0, 0.24)

func _init(r):
	room = r
	spot = _spot_tex()

static func _spot_tex() -> Texture2D:
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	var gr := Gradient.new()
	gr.set_color(0, Color.WHITE)
	gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	return gt

## How far a point stands above the plain floor: a short step at each edge.
func rise(p: Vector2) -> float:
	if dais != null:
		var d: float = p.distance_to(dais) - DAIS_R
		if d < RAMP:
			return ISLE_Z * clampf(1.0 - d / RAMP, 0.0, 1.0)
	for r: Rect2 in isles:
		if not r.grow(RAMP).has_point(p):
			continue
		var out := maxf(maxf(r.position.x - p.x, p.x - r.end.x), maxf(r.position.y - p.y, p.y - r.end.y))
		return ISLE_Z * clampf(1.0 - out / RAMP, 0.0, 1.0)
	return 0.0

# ------------------------------------------------------------- the pieces

func _put(nm: String, p: Vector2, ang: float, lift: float, order: float):
	tiles.append([nm, p, ang, lift, order, layer])

func isle(r: Rect2, k := kit):
	isles.append(r)
	var nx := int(round(r.size.x / T))
	var ny := int(round(r.size.y / T))
	for y in range(ny):
		for x in range(nx):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			var h := Vary.cell_hash(int(p.x), int(p.y), 41) % 25
			_put("vx_int_dp_isle" + (["", "_v2", "_v3"][h % 3] if h > 0 else "_v4") + k, p, 0.0, ISLE_Z, -8500.0 + p.y * 0.01)
		for side in [[r.position.x, PI * 0.5], [r.end.x, -PI * 0.5]]:
			_put("vx_int_dp_kerb" + k, Vector2(side[0], r.position.y + (y + 0.5) * T), side[1], 0.0, -8400.0)
	for x in range(nx):
		var px := r.position.x + (x + 0.5) * T
		_put("vx_int_dp_kerb" + k, Vector2(px, r.position.y), PI, 0.0, -8450.0)
		_put("vx_int_dp_kerb" + k, Vector2(px, r.end.y), 0.0, 0.0, -8300.0)

## A grated trench a tile wide over whole tiles.
func trench(r: Rect2, k := kit):
	trenches.append([r, k])
	var ns := r.size.y > r.size.x
	var n := int(round(maxf(r.size.x, r.size.y) / T))
	for i in range(n):
		var p := r.position + (Vector2(0.5, i + 0.5) if ns else Vector2(i + 0.5, 0.5)) * T
		_put("vx_int_dp_channel" + ("_v2" if Vary.cell_hash(int(p.x), int(p.y), 9) % 2 == 0 else "") + k, p, PI * 0.5 if ns else 0.0, CHANNEL_LIFT, -10000.0 + p.y)

## Is this floor tile a trench? The plain floor leaves it open, so the row to
## its south hides the trench's near side.
func open_at(q: Vector2i) -> bool:
	for tr in trenches:
		if (tr[0] as Rect2).has_point((Vector2(q) + Vector2(0.5, 0.5)) * T):
			return true
	return false

## The hull below the south edge at x, y (world units).
func skirt(p: Vector2):
	var h := Vary.cell_hash(int(p.x), int(p.y), 77) % 9
	_put("vx_bd_skirt" + ["", "", "_v2", "_v2", "_v3", "", "_v4", "_v2", ""][h], p + Vector2(0, 5), 0.0, SKIRT_LIFT, -9900.0)

## A run of truss across x0..x1 at row y, one piece every two tiles.
func truss(x0: float, x1: float, y: float):
	var n := maxi(1, int(round((x1 - x0) / 48.0)))
	for i in range(n):
		var p := Vector2(x0 + 24.0 + 48.0 * i, y)
		trusses.append([(room.kit.nm("truss") if room.get("kit") != null else "vx_bd_truss") + ["", "_v2", "_v3"][i % 3], p])

# ------------------------------------------------------------- a home base

func _seg(rect: Rect2i, s: Array) -> Rect2:
	var x := int(s[0]) if int(s[0]) >= 0 else rect.size.x + int(s[0])
	var y := int(s[1]) if int(s[1]) >= 0 else rect.size.y + int(s[1])
	var n := int(s[2])
	if n <= 0:
		n += (rect.size.y - y) if int(s[3]) == 1 else (rect.size.x - x)
	return Rect2(Vector2(rect.position + Vector2i(x, y)) * T, Vector2(1, n) * T if int(s[3]) == 1 else Vector2(n, 1) * T)

## Terraces and trenches, before the rooms are furnished: props placed on a
## terrace stand on it (home_base.add_prop()).
func plan_base():
	var th := str(room.g.home.st().theme)
	kit = "_white" if th in ["atelier", "glacier"] else ""
	for r in room.rooms:
		var key := str(r.key)
		var k: String = "" if room.wood_room(r) else kit
		var o := Vector2(r.rect.position) * T
		layer = int(r.id)
		if room.hub and key == "core":
			dais = room.at(r, 5.0, 3.9)
			_put("vx_bd_dais", dais, 0.0, 0.0, -8500.0)
		for s in (HUB_ISLES if room.hub else GRID_ISLES).get(key, []):
			isle(Rect2(o + Vector2(s[0], s[1]) * T, Vector2(s[2], s[3]) * T), k)
		var tr: Array = BAY_TRENCH if key.begins_with("hangar") else (HUB_TRENCH if room.hub else GRID_TRENCH).get(key, [])
		for s in tr:
			trench(_seg(r.rect, s), "_white" if key == "hydro" else ("" if key.begins_with("hangar") else k))

## Walls, arches and the hull below, once the rooms are furnished.
func dress_base():
	for q in room.tiles:
		if not room.tiles.has(q + Vector2i(0, 1)):
			var free := true
			for k in range(2, SKIRT_ROWS + 1):
				free = free and not room.tiles.has(q + Vector2i(0, k))
			if free:
				layer = int(room.tiles[q])
				skirt(Vector2(q.x + 0.5, q.y + 1.0) * T)
		for sd in [-1, 1]:
			if not room.tiles.has(q + Vector2i(sd, 0)):
				_flank(q, sd)
	_walls()
	if room.hub:
		_arches()
	for pr in room.props:
		cast(pr[0], pr[1], pr[2], float(pr[6]), float(pr[4]) - rise(pr[1]))
	for w in room.arm_walls:
		_block(w[0], Vector2(50, 8), 0.0, 40.0)
	for w in room.arm_boards:
		_block(w[0], Vector2(70, 8), 0.0, 52.0)
	for q in room.tiles:
		_wall_shade(q)

## The hull stepping down beside a room's east or west edge, where nothing
## stands next to it or in front.
func _flank(q: Vector2i, sd: int):
	for j in [1, 2]:
		for k in range(-4, 3):
			if room.tiles.has(q + Vector2i(sd * j, k)):
				return
	layer = int(room.tiles[q])
	var p := Vector2(q.x + (1.0 if sd > 0 else 0.0), q.y + 0.5) * T + Vector2(sd * 26.0, 0)
	_put(Vary.tile("vx_bw_flank", q.x, q.y, 43), p, 0.0 if sd > 0 else PI, FLANK_LIFT, -9950.0 + p.y * 0.001)

## Ribs, planting and trailing leaves along the tall back walls.
func _walls():
	for q in room.tiles:
		if room.tiles.has(q + Vector2i(0, -1)) or room.tiles.has(q + Vector2i(0, -2)):
			continue
		var r: Dictionary = room.room_by_id[int(room.tiles[q])]
		if not (r.rect as Rect2i).has_point(q) or str(r.key) == "museum":      # its walls are full
			continue
		var p := Vector2(q.x + 0.5, q.y) * T
		var lx: int = q.x - r.rect.position.x
		if posmod(q.x, 4) == 3:
			if _free(Rect2(p + Vector2(-9, -4), Vector2(18, 10))):
				room.add_prop("vx_bd_pilaster", p + Vector2(0, 2), 0, 0.0, Vector2(18, 8))
		elif posmod(q.x, 4) == 1 and lx > 1 and lx < r.rect.size.x - 2 and not str(r.key).begins_with("hangar") and str(r.key) != "cargo":
			if _free(Rect2(p + Vector2(-24, -4), Vector2(48, 18))):
				room.add_prop(room.BaseLook.trough(room.look, "vx_int_dp_trough" + kit), p + Vector2(0, 8), 0, 0.0, Vector2(46, 13))

func _free(r: Rect2) -> bool:
	if room.get("arm_keep") is Rect2 and (room.arm_keep as Rect2).intersects(r):
		return false
	for s in room.solids:
		if (s as Rect2).intersects(r):
			return false
	for s in room.stations:
		if r.grow(12.0).has_point(s.p):
			return false
	return true

## Portals over the ways out of the hub, roof beams where the rooms of the
## south wing meet, pillars and the crane's truss down the hangar row.
func _arches():
	for l in room.g.home.links():
		var ra: Dictionary = room.room_by_id[int(l.a)]
		var rb: Dictionary = room.room_by_id[int(l.b)]
		if str(ra.key) != "core" and str(rb.key) != "core":
			continue
		var q: Vector2i = l.q
		var ew := (l.d as Vector2i).x == 1
		var p := Vector2((q.x + 1) * room.CW, q.y * room.CH + room.CH / 2) if ew else Vector2(q.x * room.CW + room.CW / 2, (q.y + 1) * room.CH)
		p *= T
		room.add_prop("vx_bd_arch", p, 0, PI * 0.5 if ew else 0.0, Vector2.ZERO, 0.0, p.y + (52.0 if ew else 0.0))
	for r in room.rooms:
		if room.wood_room(r) and not str(r.key) in ["quarters", "common", "museum"]:
			var c: Vector2 = room.at(r, 5.0, 0.9)
			room.add_prop("vx_bd_beam", c, 0)
			for s in [-114.0, 114.0]:
				room.solids.append(Rect2(c + Vector2(s - 4.0, -5.0), Vector2(8, 10)))
	var bays: Array = room.rooms.filter(func(r): return str(r.key).begins_with("hangar"))
	if bays.is_empty():
		return
	var x0 := INF
	var x1 := -INF
	var y0 := INF
	for r in bays:
		var rc: Rect2i = r.rect
		x0 = minf(x0, rc.position.x * T)
		x1 = maxf(x1, rc.end.x * T)
		y0 = minf(y0, rc.position.y * T)
		for x in [rc.position.x - 1, rc.end.x + 1]:           # in the gap between two bays
			for y in [rc.position.y + 0.9, rc.position.y + rc.size.y * 0.55, rc.end.y - 1.4]:
				var p := Vector2(x, y) * T
				if room.floor_at(p) and _free(Rect2(p - Vector2(14, 11), Vector2(28, 22))):
					room.add_prop("vx_bd_pillar", p, room.FLOOR_SLOT, 0.0, Vector2(24, 18))
	truss(x0, x1, y0 + 0.6 * T)

# --------------------------------------------------------------- a hangar

func plan_hangar():
	var st: String = room.kit.style
	kit = "_" + st if st in ["white", "clan", "hive", "gilt"] else ""
	glow_col = Color(1.0, 0.72, 0.35, 0.24)
	var w: float = room.W * T
	var h: float = room.H * T
	if not room.external:
		var sd := float(room.spec.side) * T
		trench(Rect2(sd, room.BAY_D * T, w - sd * 2.0, T))
	layer = -1
	for x in range(room.W):
		if room.south != null and room.south.at(x):
			continue              # the deck goes on (deck_south.gd)
		skirt(Vector2((x + 0.5) * T, h))
		room.props.append(["vx_int_wall_low", Vector2((x + 0.5) * T, h + 2.0), 0.0, room.SLOT, 0.0, h + 2.0])
	var y0: int = room.lobby_y if room.external else 0
	for y in range(y0, room.H):
		for s in [[-2.0, 0], [w + 2.0, 1]]:
			var p := Vector2(s[0], (y + 0.5) * T)
			room.props.append(["vx_int_wall_low_side", p, 0.0, room.SLOT, 0.0, p.y])

## Pillars at the bays' mouths with a truss and its crane across them.
func dress_hangar():
	if not room.external:
		var y: float = (room.BAY_D - 0.4) * T
		var xs := {}
		for b in room.bays:
			xs[int(b.x0)] = true
			xs[int(b.x0) + int(b.w)] = true
		for x in xs:
			var p := Vector2(clampf(float(x) * T, 14.0, room.W * T - 14.0), y)
			room.props.append([room.kit.nm("pillar"), p, 0.0, room.SLOT, 0.0, p.y])
			room.solids.append(Rect2(p - Vector2(12, 9), Vector2(24, 18)))
		var sd := float(room.spec.side)
		truss(sd * T, (room.W - sd) * T, y)
		rail = Vector3((sd + 2.0) * T, (room.W - sd - 2.0) * T, y)
	for pr in room.props:
		cast(pr[0], pr[1], pr[2], float(pr[6]) if pr.size() > 6 else 1.0, float(pr[4]))
	for tr in trusses:
		_block(tr[1], Vector2(48, 10), 48.0, 6.0)

# -------------------------------------------------------------- the layers

## Add the layers to the world; called once the baked floors are in it and
## before the walls and the live layer.
func add_layers(world: Node2D):
	flows = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flows.material = m
	flows.draw.connect(draw_flow)
	fixed = Node2D.new()
	fixed.draw.connect(func():
		if not idx.is_empty():
			RenderingServer.canvas_item_add_triangle_array(fixed.get_canvas_item(), idx, verts, cols))
	shade = Node2D.new()
	shade.draw.connect(draw_live)
	for n in [flows, fixed, shade]:
		n.show_behind_parent = true
		world.add_child(n)

## The trusses' layer, over the live one and lit like it.
func add_over(world: Node2D):
	if trusses.is_empty():
		return
	over = Voxel.new(null)
	over.material = room.vox.material.duplicate()
	over.draw_fn = draw_over
	world.add_child(over)

## part 0: everything; -1: only the trenches (they lie under the plain floor);
## 1: all but the trenches.
func draw_under(v, which: int, part := 0):
	for s in tiles:
		if int(s[5]) == which and (part == 0 or (float(s[3]) == CHANNEL_LIFT) == (part < 0)):
			v.put(s[0], s[1], s[2], 1.0, Color(0, 0, 0, 1), s[3], s[4])

## Which way the hoist is and where it stops.
func hoist_x() -> float:
	if room.get("gantry") is Vector3:
		return room.trolley_x
	var u: float = room.t * 0.035
	return lerpf(rail.x, rail.y, 0.5 + 0.5 * sin(u * TAU + 0.6 * sin(u * 2.3)))

func draw_over(v):
	for tr in trusses:
		if room.visible_at(tr[1], 60.0, TRUSS_Z):
			v.put(tr[0], tr[1], 0.0, 1.0, Color(0, 0, 0, 1), TRUSS_Z, tr[1].y)
	if not trusses.is_empty():
		var p := Vector2(hoist_x(), trusses[0][1].y + 1.0)
		if room.visible_at(p, 60.0, HOIST_Z):
			v.put("vx_bd_hoist", p, 0.0, 1.0, Color(0, 0, 0, 1), HOIST_Z, p.y)

func step(dt: float):
	shade.queue_redraw()
	flows.queue_redraw()
	if over == null:
		return
	over.view_tan = room.vox.view_tan
	over.queue_redraw()
	# see through the truss while you are behind it
	var p: Vector2 = room.player.p
	var y: float = trusses[0][1].y
	var hid: bool = p.y < y and p.y > y - 5.0 * T
	over_a = move_toward(over_a, 0.22 if hid else 1.0, dt * 4.0)
	over.modulate.a = over_a

# ---------------------------------------------------------------- shadows

## A model at p, z0 above the floor it stands on, throws a shadow.
func cast(nm: String, p: Vector2, ang: float, k: float, z0: float):
	if CAST.has(nm):
		for c in CAST[nm]:
			var sz: Vector2 = c[1]
			if absf(sin(ang)) > 0.7:
				sz = Vector2(sz.y, sz.x)
			_block(p + (c[0] as Vector2).rotated(ang) * k, sz * k, z0 + float(c[2]) * k, float(c[3]) * k)
		return
	var s = room.vox.sprite(nm)
	if s == null or float(s.get("depth", 16)) < 5.0:
		return
	var f := V * k * float(s.get("fine", 1.0))
	var foot := Vector2(float(s.w), float(s.h)) * f * 0.8
	if absf(sin(ang)) > 0.7:
		foot = Vector2(foot.y, foot.x)
	_block(p, foot, z0, float(s.get("depth", 16)) * f * 0.85)

func _block(p: Vector2, size: Vector2, z0: float, h: float):
	var a := SUN * minf(z0, MAX_H)
	var b := SUN * minf(z0 + h, MAX_H)
	var half := size * 0.5
	var pts := PackedVector2Array()
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		pts.append(half * c + a)
		pts.append(half * c * 0.92 + b)
	var hull := Geometry2D.convex_hull(pts)
	hull.remove_at(hull.size() - 1)
	_poly(p - Vector2(0, rise(p) * tan(deg_to_rad(room.VIEW_DEG))), hull, DARK * (0.6 if z0 > 0.0 else 1.0))

## A convex shape with a soft edge, into the mesh.
func _poly(at: Vector2, hull: PackedVector2Array, dark: float):
	var n := hull.size()
	if n < 3:
		return
	var i0 := verts.size()
	var mid := Vector2.ZERO
	for q in hull:
		mid += q / float(n)
	for q in hull:
		var out := (q - mid).normalized() * SOFT
		verts.append(at + q - out * 0.4)
		cols.append(Color(0.02, 0.01, 0.0, dark))
		verts.append(at + q + out)
		cols.append(Color(0.02, 0.01, 0.0, 0.0))
	for i in range(n):
		var j := (i + 1) % n
		if i >= 2:
			idx.append_array(PackedInt32Array([i0, i0 + (i - 1) * 2, i0 + i * 2]))
		idx.append_array(PackedInt32Array([i0 + i * 2, i0 + i * 2 + 1, i0 + j * 2 + 1, i0 + i * 2, i0 + j * 2 + 1, i0 + j * 2]))

func _quad(r: Rect2, a: Array):
	var i0 := verts.size()
	for i in range(4):
		verts.append([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)][i])
		cols.append(Color(0.02, 0.01, 0.0, a[i]))
	idx.append_array(PackedInt32Array([i0, i0 + 1, i0 + 2, i0, i0 + 2, i0 + 3]))

## Walls shade the floor at their foot; the hull below fades into the dark.
func _wall_shade(q: Vector2i):
	var o := Vector2(q) * T
	if not room.tiles.has(q + Vector2i(0, -1)):
		_quad(Rect2(o, Vector2(T, 17)), [0.4, 0.4, 0.0, 0.0])
	if not room.tiles.has(q + Vector2i(-1, 0)):
		_quad(Rect2(o, Vector2(9, T)), [0.34, 0.0, 0.0, 0.34])

## The fade over the hull, and the terraces' own shadows.
func bake_shadows():
	for s in tiles:
		if str(s[0]).begins_with("vx_bd_skirt"):
			var e: Vector2 = s[1] - Vector2(T * 0.5, -6.0)
			_quad(Rect2(e, Vector2(T, 54)), [0.0, 0.0, 0.97, 0.97])
		elif str(s[0]).begins_with("vx_bw_flank"):
			var out: Array = [0.0, 0.85, 0.85, 0.0] if float(s[2]) == 0.0 else [0.85, 0.0, 0.0, 0.85]
			_quad(Rect2(s[1] + Vector2(-19, 8), Vector2(38, T)), out)
	for r: Rect2 in isles:
		_quad(Rect2(r.position.x + 2.0, r.end.y + 1.5, r.size.x + 1.0, 7.0), [0.4, 0.4, 0.0, 0.0])
		_quad(Rect2(r.end.x + 1.5, r.position.y - 3.0, 5.0, r.size.y + 4.0), [0.34, 0.0, 0.0, 0.34])
	if dais != null:
		var ring := PackedVector2Array()
		for i in range(40):
			ring.append(Vector2.from_angle(TAU * i / 40.0) * (DAIS_R + 5.0))
		var from := verts.size()
		_poly(dais + Vector2(2, 4), ring, 0.3)
		# only its rim: the dais itself lies under the mesh
		for i in range(from, verts.size(), 2):
			verts[i] = dais + (verts[i] - dais).normalized() * (DAIS_R + 1.0)
		idx = _rim_only(idx, from)

	mark = [verts.size(), cols.size(), idx.size()]
	stand_shadows()

## The suits' shadows, last in the mesh: done again when the armoury closes
## up round what is in it (home_base.gd lay_armoury()).
var mark: Array = []
func stand_shadows():
	if mark.is_empty():
		return
	verts.resize(mark[0])
	cols.resize(mark[1])
	idx.resize(mark[2])
	if room.get("stand_spots") != null:
		for s in room.stand_spots:
			_block(s[0], Vector2(22, 18), 0.0, 44.0)
	if fixed != null:
		fixed.queue_redraw()

## Drop the fan inside a ring added at vertex `from`, keeping its soft edge.
func _rim_only(ix: PackedInt32Array, from: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in range(0, ix.size(), 3):
		if ix[i] >= from and (ix[i] - from) % 2 == 0 and (ix[i + 1] - from) % 2 == 0 and (ix[i + 2] - from) % 2 == 0:
			continue
		out.append_array(ix.slice(i, i + 3))
	return out

func blob(p: Vector2, r: Vector2, a: float, z := 0.0):
	var c := p + SUN * z - Vector2(0, room.floor_z(p) * room.vox.view_tan)
	shade.draw_texture_rect(spot, Rect2(c - r, r * 2.0), false, Color(0.02, 0.01, 0.0, a))

## Under what moves: people, the hoist and the parked hulls.
func draw_live():
	var people: Array = room.npcs
	if room.get("ops") != null:
		people = people + room.ops.crew + room.ops.pilots
	for n in people:
		if room.visible_at(n.p, 30.0):
			blob(n.p + Vector2(2.5, 2), Vector2(12, 8.5), 0.5)
	if not bool(room.player.get("seated", false)) and room.arrive < 0.0 and room.launch < 0.0:
		blob(room.player.p + Vector2(2.5, 2), Vector2(12, 8.5), 0.55)
	if room.get("pets") != null:
		room.pets.shade(func(p, r): blob(p + Vector2(1.5, 1), Vector2(r, r * 0.72), 0.45))
	for b in (room.get("bots") if room.get("bots") != null else []):
		if room.visible_at(b.p, 30.0):
			blob(b.p + Vector2(3, 2), Vector2(17, 12), 0.5)
	if over != null:
		var p := Vector2(hoist_x(), trusses[0][1].y)
		if room.visible_at(p, 60.0):
			blob(p, Vector2(26, 18), 0.4, HOIST_Z)
	for h in room.hull_shades():        # [centre, size, height]
		if room.visible_at(h[0], maxf(h[1].x, h[1].y)):
			blob(h[0] + SUN * 26.0, h[1] * 0.72, 0.62, h[2])

## Light drifting along the trenches.
func draw_flow():
	for i in range(trenches.size()):
		var r: Rect2 = trenches[i][0]
		var ns := r.size.y > r.size.x
		var run := maxf(r.size.x, r.size.y)
		var n := maxi(1, int(run / 260.0))
		for k in range(n):
			var u := fposmod(room.t * 20.0 / run + float(k) / n + i * 0.37, 1.0)
			var p := Vector2(r.get_center().x, r.position.y + run * u) if ns else Vector2(r.position.x + run * u, r.get_center().y)
			if room.visible_at(p, 50.0):
				var half := Vector2(11, 38) if ns else Vector2(38, 11)
				flows.draw_texture_rect(spot, Rect2(p - half, half * 2.0), false, Color(glow_col, glow_col.a * sin(u * PI)))
