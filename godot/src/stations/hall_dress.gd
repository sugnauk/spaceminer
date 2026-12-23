extends RefCounted
## What makes the grand ship hall (ship_hall.gd) a place where ships are
## worked on: the crews and their gear round every ship, a big working piece
## per kind of ship, pits sunk in the open floor (a reactor, a turning
## hologram, a fan), light rigs over the promenade, wear on the floor, and
## everything that moves or glows: sparks, steam, dust in the light, cleaning
## robots, drones, lights that run round the pads.
## Models: art/voxel/pipeline/ship_hall.py (vx_gh_*).

const Folk := preload("res://src/onfoot/folk.gd")
const Vary := preload("res://src/art/vx_vary.gd")

const T := 24.0
const V := 1.5                      # world units per voxel
const PIT_R := 5.0 * T
const PIT_D := 58.0                 # how deep a pit is
const RIG_LIFT := 129.0             # the beam on its legs
const RIG_HALF := 82.0 * V
const LAMPS := [-66, -44, -22, 0, 22, 44, 66]
const SPARK := Color(0.62, 0.82, 1.0)
## Gear by what the ship does (AREAS), beside what every crew has.
const GEAR := ["vx_gh_chest", "vx_gh_jack", "vx_gh_hose", "vx_gh_cone", "vx_gh_worklight", "vx_gh_power", "vx_gh_steps"]
const TRADE := [["vx_int_clut_barrels", "vx_int_clut_canisters"], ["vx_sh_missiles", "vx_int_cover_cases"], ["vx_int_clut_crates", "vx_int_crates"],
	["vx_int_clut_canisters", "vx_int_crates"], ["vx_int_clut_junk", "vx_int_clut_pipes"], ["vx_sh_missiles", "vx_int_clut_canisters"]]

var hall
var rng := RandomNumberGenerator.new()
var pits: Array = []                # {p, kind, line}
var rigs: Array = []                # the middle of each beam, on the floor
var crew: Array = []                # {p, face, who, weld}
var cables: Array = []              # [points, colour]
var stains: Array = []              # [pos, size, strength]
var tracks: Array = []              # tyre marks: points
var vents: Array = []
var lines: Array = []               # painted ways from the desk: [points, colour]
var stills: Array = []              # big things that never move, drawn once: {parts, rect, order, shot}
var posts: Array = []               # the wall columns

func _init(h):
	hall = h
	rng.seed = 7741

# ------------------------------------------------------------------ build

## Before the seats and the planting: what needs the most room.
func big_pieces():
	_pits()
	_rigs()
	_walls()

func _pits():
	var spots: Array = []
	for y in range(12, int(hall.H) - 22, 2):
		for x in range(8, int(hall.W) - 8, 2):
			var p := Vector2(x, y) * T
			var open: float = minf(hall.near_ship[y * hall.W + x], 30.0)
			if open < 8.0 or not hall.clear_floor(p, PIT_R + 34.0) or hall.signs.any(func(q): return absf(q.x - p.x) < 330.0 and absf(q.y - p.y) < 190.0) or _by_way(p) < PIT_R + 80.0:
				continue
			spots.append([open - absf(x - hall.W * 0.5) * 0.06, p])
	spots.sort_custom(func(a, b): return a[0] > b[0])
	for s in spots:
		if pits.size() >= 4:
			break
		if pits.any(func(q): return (q.p as Vector2).distance_to(s[1]) < 34.0 * T):
			continue
		_pit(s[1], ["reactor", "holo", "fan", "holo"][pits.size()])

func _by_way(p: Vector2) -> float:
	var best := INF
	for q in hall.way:
		best = minf(best, p.distance_to(q))
	return best

func _pit(c: Vector2, kind: String):
	var line: PackedVector2Array = []
	for i in range(65):
		line.append(c + Vector2.from_angle(TAU * i / 64.0) * PIT_R)
	pits.append({"p": c, "kind": kind, "line": line, "tilt": rng.randf() * TAU})
	var z: float = hall.floor_z(c)
	var ring: Array = [[], []]           # the far half of the rail, and the near one
	var n := roundi(TAU * PIT_R / T)
	for i in range(n):
		var u := TAU * (i + 0.5) / n
		var q := c + Vector2.from_angle(u) * (PIT_R + 5.0)
		ring[int(q.y > c.y)].append(["vx_int_rail", q, u + PI * 0.5, 1.0, hall.COOL_SLOT, z, q.y])
	for i in range(8):
		var u := TAU * (i + 0.5) / 8.0
		var q := c + Vector2.from_angle(u) * (PIT_R + 15.0)
		ring[int(q.y > c.y)].append(["vx_sl_post", q, 0.0, 1.4, hall.COOL_SLOT, z, q.y])
	if kind == "reactor":
		ring[0].append(["vx_gh_reactor", c, 0.0, 1.35, hall.HALL_SLOT, -PIT_D, c.y])
	var w := PIT_R + 44.0
	still(ring[0], Rect2(c - Vector2(w, w + 40.0), Vector2(w * 2.0, w + 120.0)), c.y)
	still(ring[1], Rect2(c - Vector2(w, 46.0), Vector2(w * 2.0, w + 60.0)), c.y + PIT_R)
	# solid as a stack of strips, so you walk round a circle and not a box
	var h := 12.0
	var y := -PIT_R - 8.0
	while y < PIT_R + 8.0:
		var half := sqrt(maxf(0.0, pow(PIT_R + 12.0, 2) - pow(y + h * 0.5, 2)))
		hall.solids.append(Rect2(c.x - half, c.y + y, half * 2.0, h))
		y += h
	for sg in [-1.0, 1.0]:
		hall.add_prop("vx_gh_totem", c + Vector2(sg * (PIT_R + 44.0), 64.0), hall.COOL_SLOT, 0.0, 1.0, Vector2(18, 12))

## parts are as in hall.props; ship_hall.gd bakes them with the parked ships.
func still(parts: Array, rect: Rect2, order: float):
	stills.append({"parts": parts, "rect": rect, "order": order})

func draw_still(v, st: Dictionary):
	for pr in st.parts:
		v.put(pr[0], pr[1], pr[2], pr[3], hall.tint(pr[4]), pr[5], pr[6])

## Trusses of lamps across the promenade, a leg either side.
func _rigs():
	var last := -INF
	var run := 0.0
	for i in range(1, hall.way.size()):
		run += hall.way[i].distance_to(hall.way[i - 1])
		var p: Vector2 = hall.way[i]
		if run - last < 17.0 * T or p.y > (hall.H - 21.0) * T or p.y < 8.0 * T:
			continue
		for off in [0.0, -40.0, 40.0, -76.0, 76.0]:
			var c := p + Vector2(off, 0)
			if [-1.0, 1.0].all(func(sg): return hall.clear_floor(c + Vector2(sg * RIG_HALF, 0), 16.0)) and not hall.signs.any(func(q): return absf(q.x - c.x) < 300.0 and absf(q.y - c.y) < 130.0):
				last = run
				rigs.append(c)
				var parts: Array = [["vx_gh_beam", c, 0.0, 1.0, hall.HALL_SLOT, RIG_LIFT, c.y + 0.4]]
				for sg in [-1.0, 1.0]:
					var foot := c + Vector2(sg * RIG_HALF, 0)
					parts.append(["vx_gh_leg", foot, 0.0, 1.0, hall.COOL_SLOT, 0.0, c.y])
					hall.solids.append(Rect2(foot - Vector2(11, 12), Vector2(22, 24)))
					hall.depth.cast("vx_gh_leg", foot, 1.0, Vector2(22, 24), 0.0)
				still(parts, Rect2(c - Vector2(RIG_HALF + 24.0, 176.0), Vector2(RIG_HALF * 2.0 + 48.0, 200.0)), c.y + 0.4)
				break

## Down both side walls: columns with a lamp, pipes between them.
func _walls():
	for x in [20.0, hall.W * T - 20.0]:
		for k in range(int(hall.H / 9.0)):
			var p := Vector2(x, (k * 9.0 + 5.0) * T)
			if hall.blocked(p, 16.0):
				continue
			posts.append(p)
			hall.add_prop("vx_bd_pillar", p, hall.HALL_SLOT if k % 2 == 0 else hall.COOL_SLOT, 0.0, 1.3, Vector2(34, 26))
			for j in [2.7, 6.3]:
				var q := p + Vector2(-6.0 if x < 100.0 else 6.0, j * T)
				if q.y < (hall.H - 6.0) * T and not hall.blocked(q, 14.0):
					hall.add_prop("vx_bd_rack" + ("_v2" if (k + int(j)) % 2 == 0 else ""), q, hall.HALL_SLOT, PI * 0.5, 1.0, Vector2(20, 70))

## A painted line from the sales desk to each area's sign, in its colour.
func _lines():
	var grid: AStarGrid2D = hall.walk_grid()
	for a in range(hall.signs.size()):
		var start: Vector2 = hall.DESK_P * T + Vector2(-240.0 if hall.signs[a].x < hall.DESK_P.x * T else 240.0, -110.0)
		var pts: PackedVector2Array = hall.walk_path(grid, start, hall.signs[a] + Vector2(0, 74.0))
		if pts.size() < 3:
			continue
		for _k in range(5):
			for i in range(1, pts.size() - 1):
				pts[i] = pts[i] * 0.5 + (pts[i - 1] + pts[i + 1]) * 0.25
		var out: PackedVector2Array = []
		for i in range(pts.size()):
			out.append(pts[i] + (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal() * (a - 2.5) * 11.0)
		lines.append([out, Color(str(hall.AREAS[a].col))])

func draw_lines(ci: CanvasItem):
	for l in lines:
		var pts: PackedVector2Array = l[0]
		ci.draw_polyline(pts, Color(0, 0, 0, 0.4), 8.0)
		ci.draw_polyline(pts, Color(l[1], 0.55), 5.0)
		for i in range(4, pts.size() - 1, 7):        # which way it goes
			var dir := (pts[i + 1] - pts[i]).normalized()
			var n := dir.orthogonal()
			ci.draw_polyline(PackedVector2Array([pts[i] - dir * 7.0 + n * 8.0, pts[i] + dir * 5.0, pts[i] - dir * 7.0 - n * 8.0]), Color(l[1].lightened(0.3), 0.9), 4.0)
		ci.draw_circle(pts[pts.size() - 1], 11.0, Color(l[1], 0.7))
		ci.draw_circle(pts[pts.size() - 1], 5.0, Color("#14181f"))

## The crew at work on each ship, once everything else stands.
func crews():
	for d in hall.ships:
		if int(d.area) >= 0:
			_crew_of(d)
	_lines()
	# worn floor: spills, and the marks of the tugs that brought the ships
	for _i in range(int(hall.W * hall.H / 150.0)):
		stains.append([Vector2(rng.randf_range(3, hall.W - 3), rng.randf_range(3, hall.H - 3)) * T, Vector2(rng.randf_range(20, 90), rng.randf_range(16, 60)), rng.randf_range(0.12, 0.34)])
	for d in hall.ships:
		if int(d.area) < 0 or rng.randf() < 0.35 or hall.way.is_empty():
			continue
		var a: Vector2 = d.foot + Vector2(0, 40)
		var b: Vector2 = hall.way[0]
		for q in hall.way:
			if q.distance_to(a) < b.distance_to(a):
				b = q
		var pts: PackedVector2Array = []
		for i in range(25):
			var k := i / 24.0
			pts.append(a.bezier_interpolate(a + Vector2(0, 160), b + Vector2(0, 120), b, k))
		tracks.append(pts)
	for _i in range(600):
		if vents.size() >= 7:
			break
		var p := Vector2(rng.randf_range(6, hall.W - 6), rng.randf_range(8, hall.H - 19)) * T
		if hall.area_at(p) < 0 and hall.clear_floor(p, 40.0) and vents.all(func(q): return (q as Vector2).distance_to(p) > 26.0 * T):
			vents.append(p)

func _crew_of(d: Dictionary):
	var line: PackedVector2Array = hall.pad_line(d, 20.0)
	var tr: Array = TRADE[int(d.area)]
	var want := clampi(int((float(d.beam) + float(d.len)) / 105.0), 3, 11)
	var put: Array = []
	var bag: Array = GEAR + tr
	var off := rng.randi() % bag.size()
	for i in range(80):
		if put.size() >= want:
			break
		# half of it by the stern, where you walk up
		var u := rng.randi_range(4, 44) if i % 2 == 0 else rng.randi_range(0, 95)
		var p := line[u]
		var nm: String = bag[(off + put.size() * 2) % bag.size()]
		var sz: Vector2 = hall.Voxel.dims(hall.vox.sprite(nm)) * V
		if p.distance_to(d.foot + Vector2(0, 30)) < 84.0 + sz.x * 0.5 or absf(p.x - d.term.x) < 60.0 and absf(p.y - d.term.y) < 70.0 or hall.blocked(p, maxf(16.0, sz.x * 0.5)):
			continue
		if put.any(func(q): return (q as Vector2).distance_to(p) < 70.0):
			continue
		put.append(p)
		var solid := Vector2.ZERO if nm == "vx_gh_hose" else (sz * 0.72).min(Vector2(70, 34))
		hall.add_prop(nm, p, hall.BRAND_SLOT + int(d.zone), 0.0, 1.0, solid)
		var into: Vector2 = (d.p - p).normalized()
		if nm == "vx_gh_power" or nm == "vx_gh_worklight":        # its lead runs to the hull
			var pts: PackedVector2Array = []
			var to: Vector2 = p + Vector2(into.x * 60.0, into.y * 30.0)
			for k in range(13):
				pts.append(p.bezier_interpolate(p + Vector2(30, 26), to + Vector2(-20, 34), to, k / 12.0))
			cables.append([pts, Color("#c0392f") if nm == "vx_gh_power" else Color("#20242c")])
		elif nm == "vx_gh_chest" or nm == "vx_gh_jack":            # someone is using it
			var q := p + Vector2(26.0 if into.x < 0.0 else -26.0, 5.0)
			if not hall.blocked(q, 9.0):
				var weld := nm == "vx_gh_jack"
				crew.append({"p": q, "face": into.angle(), "who": Folk.make("engineer" if weld else "dockhand", crew.size() * 31 + 5), "weld": weld, "at": q + into * 15.0})
				hall.solids.append(Rect2(q - Vector2(8, 5), Vector2(16, 10)))
	# the bigger ships are roped off beside the ramp
	if float(d.beam) > 250.0:
		for k in [1, 2]:
			var p: Vector2 = d.foot + Vector2(-3.4 * T - (k - 1) * 46.0, 34.0)
			if not hall.blocked(p, 24.0):
				hall.add_prop("vx_gh_rope", p, hall.BRAND_SLOT + int(d.zone), 0.0, 1.0, Vector2(46, 8))

# ----------------------------------------------------------------- light

## More for the hall's light map: hot under the rigs, cold out of the pits.
func paint(lm, r: Rect2, Light):
	for c: Vector2 in rigs:
		if r.grow(9.0 * T).has_point(c):
			for x in [-60.0, 0.0, 60.0]:
				lm.pool(c + Vector2(x, 40.0), 5.0 * T, Light.WARM, 1.5)
	for pt in pits:
		if r.grow(12.0 * T).has_point(pt.p):
			lm.pool(pt.p, 10.5 * T, glow(pt), 1.1)
	for i in range(posts.size()):
		if r.grow(9.0 * T).has_point(posts[i]):
			lm.pool(posts[i], 7.5 * T, Light.WARM if i % 2 == 0 else Light.CYAN, 0.9)

func glow(pt: Dictionary) -> Color:
	return {"reactor": Color(0.3, 0.85, 1.0), "holo": Color(0.45, 0.6, 1.0), "fan": Color(1.0, 0.62, 0.3)}[pt.kind]

# ------------------------------------------------------------ the floor

func wear_marks(mark: Callable):
	for s in stains:
		mark.call(func(ci): ci.draw_texture_rect(hall.pool_tex(), Rect2(s[0] - s[1] * 0.5, s[1]), false, Color(0.02, 0.02, 0.03, s[2])))
	for pts: PackedVector2Array in tracks:
		for sg in [-1.0, 1.0]:
			var one: PackedVector2Array = []
			for i in range(pts.size()):
				var dir := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized().orthogonal()
				one.append(pts[i] + dir * 15.0 * sg)
			mark.call(func(ci): ci.draw_polyline(one, Color(0.02, 0.02, 0.03, 0.2), 6.0))

func draw_cable(ci: CanvasItem, c: Array):
	var low: PackedVector2Array = []
	for q in c[0]:
		low.append(q + Vector2(1.5, 3.0))
	ci.draw_polyline(low, Color(0, 0, 0, 0.45), 4.0)
	ci.draw_polyline(c[0], c[1], 3.0)
	ci.draw_polyline(c[0], Color(1, 1, 1, 0.16), 1.0)

## A hole in the floor: its far wall lit from below, its bottom deep down.
func draw_pit(ci: CanvasItem, pt: Dictionary):
	var down: float = PIT_D * hall.vt
	var line: PackedVector2Array = pt.line.slice(1)
	var c: Vector2 = pt.p
	var col := glow(pt)
	ci.draw_colored_polygon(line, Color("#0a0d13"))
	# the wall, panel by panel, darker to the sides
	var n := 26
	for i in range(n):
		var u0 := PI + PI * i / n
		var u1 := PI + PI * (i + 1) / n
		var a := c + Vector2.from_angle(u0) * PIT_R
		var b := c + Vector2.from_angle(u1) * PIT_R
		var face := 0.35 + 0.65 * sin(PI * (i + 0.5) / n)
		var base := Color("#39414d").lerp(Color("#2c333d"), 1.0 if i % 2 else 0.0)
		var dn := Vector2(0, down + 2.0)
		var top := Color(base.r * face, base.g * face, base.b * face)
		var low := top.lerp(Color(col.r, col.g, col.b), 0.34 * face)
		ci.draw_polygon(PackedVector2Array([a, b, b + dn, a + dn]), PackedColorArray([top, top, low, low]))
		ci.draw_line(a, a + dn, Color(0, 0, 0, 0.4), 2.0)
		ci.draw_line(a + dn * 0.3, b + dn * 0.3, Color(0, 0, 0, 0.45), 3.0)
		ci.draw_line(a + dn * 0.36, b + dn * 0.36, Color(1, 1, 1, 0.08 * face), 1.5)
		ci.draw_line(a + dn * 0.72, b + dn * 0.72, Color(col, 0.75 * face), 3.0)
		if i % 4 == 2:                    # a pipe down it
			var m := (a + b) * 0.5
			ci.draw_line(m, m + dn, Color("#171b22"), 8.0)
			ci.draw_line(m - Vector2(2, 0), m - Vector2(2, 0) + dn, Color("#7d5a3a"), 3.0)
	# the bottom
	var floor_line: PackedVector2Array = []
	for q in line:
		floor_line.append(q + Vector2(0, down))
	for k in Geometry2D.intersect_polygons(floor_line, line):
		ci.draw_colored_polygon(k, Color("#141922"))
		for r in [0.9, 0.62, 0.34]:
			var ring: PackedVector2Array = []
			for q in line:
				ring.append(c + (q - c) * r + Vector2(0, down))
			for part in Geometry2D.intersect_polyline_with_polygon(ring, line):
				ci.draw_polyline(part, Color(col, 0.35), 2.0)
		for j in range(12):
			var dir := Vector2.from_angle(TAU * j / 12.0)
			for part in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([c + dir * PIT_R * 0.34 + Vector2(0, down), c + dir * PIT_R + Vector2(0, down)]), line):
				ci.draw_polyline(part, Color(0, 0, 0, 0.5), 3.0)
	var edge: PackedVector2Array = pt.line
	ci.draw_polyline(edge, Color("#0c0f15"), 12.0)
	ci.draw_polyline(edge, Color("#8a93a0"), 5.0)
	ci.draw_polyline(edge, Color(col, 0.9), 1.8)

# ---------------------------------------------------------- what moves

func draw_live(v):
	var t: float = hall.t
	for c in crew:
		if not hall.visible_at(c.p, 40.0):
			continue
		var on := bool(c.weld) and _sparking(c)
		var arms: String = "work%d" % (int(t * 3.0 + c.p.x) % 2) if on else Folk.doing(c.who, "work", t)
		Folk.draw(v, c.who, c.p, c.face, hall.floor_z(c.p), c.p.y + 0.1, 0.0, false, arms)
		if on and c.p.distance_to(hall.player.p) < 260.0:
			v.add_light(c.at, 16.0, 110.0, SPARK, 0.5 + 0.9 * _flick(c, t))
	draw_holo(v)
	for p in vents:
		if hall.visible_at(p, 50.0):
			v.put("vx_gh_vent", p, t * 1.7, 1.0, hall.tint(hall.HALL_SLOT), -6.0, -4000.0 + p.y)
	for k in range(5):
		var m := mop(k)
		if hall.visible_at(m[0], 30.0):
			v.put("vx_gh_mop", m[0], t * 0.9 + k, 1.0, hall.tint(hall.COOL_SLOT), hall.floor_z(m[0]), m[0].y)
	for k in range(4):
		var f := drone(k)
		if hall.visible_at(f[0], 60.0, 160.0):
			v.put("vx_drone_collector", f[0], f[1], 0.7, hall.tint(hall.HALL_SLOT), 120.0, f[0].y + 60.0)

## The pits' holograms: models made of light, hung over the hole.
func draw_holo(v):
	for pt in pits:
		if pt.kind == "holo" and hall.visible_at(pt.p, 260.0, 160.0):
			var star := star_of(pt)
			if not star.is_empty():
				v.put(star.model, pt.p, hall.t * 0.35 + float(pt.tilt), 176.0 / maxf(1.0, float(star.dims.length()) * V), v.energy(Color(0.35, 0.8, 1.0), 0.25), 22.0 + 4.0 * sin(hall.t), pt.p.y)

## The dearest ship of the area nearest a pit.
func star_of(pt: Dictionary) -> Dictionary:
	if not pt.has("star"):
		var by: Array = hall.ships.filter(func(d): return int(d.area) >= 0)
		by.sort_custom(func(a, b): return (a.p as Vector2).distance_to(pt.p) - float(a.len) < (b.p as Vector2).distance_to(pt.p) - float(b.len))
		pt["star"] = by[0] if not by.is_empty() else {}
	return pt.star

func mop(k: int) -> Array:
	var way: PackedVector2Array = hall.way
	if way.size() < 2:
		return [Vector2.ZERO]
	var span := float(way.size() - 1)
	var u := pingpong(hall.t * 0.32 + k * span * 0.43, span)
	var i := mini(int(u), way.size() - 2)
	var dir := (way[i + 1] - way[i]).normalized().orthogonal()
	return [way[i].lerp(way[i + 1], u - i) + dir * (30.0 * sin(hall.t * 0.5 + k * 2.0) + (8.0 if k % 2 == 0 else -8.0))]

func drone(k: int) -> Array:
	var c := Vector2(hall.W * (0.3 + 0.13 * k), hall.H * (0.36 + 0.12 * (k % 3))) * T
	var r := Vector2(hall.W * 0.2, hall.H * 0.2) * T
	var u: float = hall.t * (0.06 + 0.012 * k) * (1.0 if k % 2 == 0 else -1.0) + k * 1.7
	var p := c + Vector2(cos(u) * r.x, sin(u * 2.0) * r.y * 0.6)
	var q := c + Vector2(cos(u + 0.01) * r.x, sin((u + 0.01) * 2.0) * r.y * 0.6)
	return [p, ((q - p) * (1.0 if k % 2 == 0 else -1.0)).angle()]

func _sparking(c: Dictionary) -> bool:
	return fposmod(hall.t * 0.21 + c.p.x * 0.013, 1.0) < 0.6

func _flick(c: Dictionary, t: float) -> float:
	return Vary.cell_hash(int(t * 24.0), int(c.p.x), 7) % 100 / 100.0

## What turns down in a fan pit, painted: a model this wide costs too much.
func _draw_fan(ci: CanvasItem, pt: Dictionary):
	var c: Vector2 = pt.p + Vector2(0, PIT_D * 0.62 * hall.vt)
	for i in range(7):
		var u: float = hall.t * 1.6 + TAU * i / 7.0
		var lit := 0.5 + 0.5 * cos(u + 2.2)
		var pts := PackedVector2Array([c + Vector2.from_angle(u - 0.12) * 16.0, c + Vector2.from_angle(u - 0.05) * PIT_R * 0.7,
			c + Vector2.from_angle(u + 0.36) * PIT_R * 0.72, c + Vector2.from_angle(u + 0.3) * 16.0])
		ci.draw_colored_polygon(pts, Color("#2b323c").lerp(Color("#8a94a2"), lit))
		ci.draw_line(pts[0], pts[1], Color(1.0, 0.75, 0.45, 0.35 + 0.5 * lit), 2.5)
	ci.draw_circle(c, 20.0, Color("#1a1f27"))
	ci.draw_circle(c - Vector2(0, 5), 15.0, Color("#59636f"))
	ci.draw_circle(c - Vector2(0, 6), 5.0, Color("#ffbf73"))
	for k in range(-3, 4):                       # the guard over it
		var w := sqrt(1.0 - pow(k / 4.0, 2)) * PIT_R * 0.8
		ci.draw_line(c + Vector2(-w, k * PIT_R * 0.17), c + Vector2(w, k * PIT_R * 0.17), Color("#0b0e13"), 3.0)

func draw_shadows(ci: CanvasItem):
	for pt in pits:
		if pt.kind == "fan" and hall.visible_at(pt.p, PIT_R * 1.5):
			_draw_fan(ci, pt)
	for k in range(4):
		var f := drone(k)
		ci.draw_texture_rect(hall.pool_tex(), Rect2(f[0] - Vector2(34, 22) + Vector2(30, 40), Vector2(68, 44)), false, Color(0, 0, 0, 0.45))

## Additive: lamp cones, running lights, sparks, steam and dust.
func draw_glow(ci: CanvasItem):
	var t: float = hall.t
	var vt: float = hall.vt
	var tex: Texture2D = hall.pool_tex()
	for c: Vector2 in rigs:
		if not hall.visible_at(c, 200.0, 160.0):
			continue
		var ly := c.y - (RIG_LIFT + 4.0) * vt
		for i in range(LAMPS.size()):
			var x: float = c.x + LAMPS[i] * V
			var warm := Color(1.0, 0.82, 0.55) if i % 2 == 0 else Color(0.55, 0.85, 1.0)
			var sway := sin(t * 0.4 + i * 1.3 + c.y) * 10.0
			ci.draw_polygon(PackedVector2Array([Vector2(x - 4, ly), Vector2(x + 4, ly), Vector2(x + sway + 34, c.y + 46), Vector2(x + sway - 34, c.y + 46)]),
				PackedColorArray([Color(warm, 0.3), Color(warm, 0.3), Color(warm, 0.0), Color(warm, 0.0)]))
			ci.draw_texture_rect(tex, Rect2(x + sway - 42, c.y + 14, 84, 62), false, Color(warm, 0.16))
			ci.draw_texture_rect(tex, Rect2(x - 12, ly - 12, 24, 24), false, Color(warm, 0.8))
	for d in hall.ships:                    # a light runs round each pad
		if int(d.area) < 0 or not hall.visible_at(d.p, float(d.beam), float(d.len)):
			continue
		if not d.has("rim"):
			d["rim"] = hall.pad_line(d, 0.0)
		var line: PackedVector2Array = d.rim
		var col: Color = hall.zone_col(int(d.zone))
		for s in range(2):
			var at := int(fposmod(t * 9.0 + s * 48.0 + d.p.x, 96.0))
			for k in range(9):
				var i := (at + k) % 96
				ci.draw_line(line[i], line[i + 1], Color(col.lerp(Color.WHITE, k / 14.0), 0.1 + 0.09 * k), 5.0)
	var way: PackedVector2Array = hall.way
	for i in range(way.size() - 1):         # and along the promenade's edges
		if not hall.visible_at(way[i], 60.0):
			continue
		var side := (way[i + 1] - way[i]).normalized().orthogonal() * 1.9 * T
		var k := pow(0.5 + 0.5 * sin(i * 0.55 - t * 2.4), 6.0)
		for sg in [-1.0, 1.0]:
			ci.draw_texture_rect(tex, Rect2(way[i] + side * sg - Vector2(9, 7), Vector2(18, 14)), false, Color(1.0, 0.8, 0.5, 0.25 + 0.7 * k))
	for pt in pits:
		if not hall.visible_at(pt.p, PIT_R * 1.6, 160.0):
			continue
		var col2 := glow(pt)
		var beat := 0.85 + 0.15 * sin(t * 2.2)
		ci.draw_texture_rect(tex, Rect2(pt.p - Vector2(PIT_R, PIT_R) * 1.25, Vector2(PIT_R, PIT_R) * 2.5), false, Color(col2, 0.26 * beat))
		ci.draw_polygon(PackedVector2Array([pt.p + Vector2(-PIT_R * 0.8, 0), pt.p + Vector2(PIT_R * 0.8, 0), pt.p + Vector2(PIT_R * 1.05, -150), pt.p + Vector2(-PIT_R * 1.05, -150)]),
			PackedColorArray([Color(col2, 0.2 * beat), Color(col2, 0.2 * beat), Color(col2, 0.0), Color(col2, 0.0)]))
	for c in crew:
		if not c.weld or not _sparking(c) or not hall.visible_at(c.p, 80.0):
			continue
		var at: Vector2 = c.at - Vector2(0, 12.0 * vt)
		var f := _flick(c, t)
		ci.draw_texture_rect(tex, Rect2(at - Vector2.ONE * 26.0, Vector2.ONE * 52.0), false, Color(SPARK, 0.4 + 0.6 * f))
		ci.draw_circle(at, 2.4 + 2.0 * f, Color.WHITE)
		for k in range(9):
			var life := fposmod(t * 1.9 + k * 0.137 + c.p.y, 1.0)
			var dir := Vector2.from_angle(k * 2.4 + floorf(t * 1.9 + k * 0.137 + c.p.y) * 1.7)
			var q := at + Vector2(dir.x * 40.0 * life, dir.y * 14.0 * life - 26.0 * life + 60.0 * life * life)
			ci.draw_line(q, q - Vector2(dir.x * 6.0, -4.0 + 8.0 * life), Color(1.0, 0.8, 0.45, 1.0 - life), 1.8)
	for p: Vector2 in vents:
		if not hall.visible_at(p, 80.0, 140.0):
			continue
		for k in range(7):
			var life := fposmod(t * 0.28 + k / 7.0, 1.0)
			var w := 26.0 + 58.0 * life
			var q := p + Vector2(sin(t * 0.7 + k * 1.9) * 12.0 * life, -110.0 * life)
			ci.draw_texture_rect(tex, Rect2(q - Vector2(w, w) * 0.5, Vector2(w, w)), false, Color(0.7, 0.82, 0.95, 0.17 * sin(PI * life)))
	_dust(ci, t)

## Motes that hang in the light: one per block of floor, drifting.
func _dust(ci: CanvasItem, t: float):
	const C := 92.0
	var r: Rect2 = hall.view_rect
	if r.size.x > 3400.0:
		return
	for y in range(int(r.position.y / C), int(r.end.y / C) + 1):
		for x in range(int(r.position.x / C), int(r.end.x / C) + 1):
			var h := Vary.cell_hash(x, y, 23)
			var p := Vector2(x + (h % 97) / 97.0, y + (h / 97 % 89) / 89.0) * C + Vector2(sin(t * 0.3 + h % 13) * 22.0, cos(t * 0.23 + h % 17) * 16.0)
			if p.y > 0.0:
				ci.draw_rect(Rect2(p, Vector2(2.2, 2.6)), Color(1.0, 0.9, 0.7, 0.1 + 0.28 * absf(sin(t * 0.6 + h % 31))))
