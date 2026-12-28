extends "res://src/stations/warbase_raid.gd"
## High over a capital city at night: what the rooftops (rooftops.gd) and the
## break-ins at the top of a tower (after_hours.gd) share. You come up from the
## street by lift (street_lift.gd) and go back down to it.
##
##   * the city below: housing blocks and towers a long way down, drawn once
##     and sliding a little slower than what you stand on, with traffic;
##   * floors of any shape at any height on a deck_grid.gd (`gr`), laid as a
##     picture in pieces (Quilt), with street walls hanging from their south
##     edges and falling away into the haze;
##   * sight and shots cross the gaps between roofs, your feet don't;
##   * the weather: clear, fog or rain. Guards see less in it, and so do you.
##
## Being noticed, chasing, the light and the fight are warbase_raid.gd's and
## derelict.gd's. Models: art/voxel/pipeline/roofs.py (vx_rf_*).

const CityForm := preload("res://src/planets/city_form.gd")
const Houses := preload("res://src/art/houses.gd")
const FACE_H := 84.0             # one length of street wall (world units)
const FACES := 2
const DROP := 330.0              # how far down the city lies
const SLIDE := 0.24              # how much of your walk the city below follows
const FACE_OF := {"neon": "a", "ice": "a", "rust": "b", "hive": "b", "sand": "b", "glass": "c"}
const NEON_OF := {"neon": ["cyan", "pink"], "ice": ["cyan", "cyan"], "rust": ["amber", "pink"], "hive": ["amber", "pink"], "sand": ["amber", "cyan"], "glass": ["pink", "cyan"]}
const NEON := {"cyan": Color(0.25, 0.85, 1.0), "pink": Color(1.0, 0.35, 0.8), "amber": Color(1.0, 0.66, 0.25)}
## The air over each kind of world.
const AIR := {"desert": Color(0.3, 0.19, 0.12), "metallic": Color(0.26, 0.2, 0.15), "volcanic": Color(0.34, 0.1, 0.07), "toxic": Color(0.15, 0.22, 0.09),
	"frozen": Color(0.1, 0.2, 0.3), "ocean": Color(0.07, 0.15, 0.27), "crystalline": Color(0.21, 0.08, 0.29), "anomalous": Color(0.27, 0.06, 0.2)}
const WEATHER := {"clear": 1.0, "rain": 0.76, "fog": 0.55}      # how far anyone sees

var look := "neon"               # the city's housing (city_form.gd FORMS)
var air := Color(0.17, 0.09, 0.25)
var site := {}
var weather := "clear"
var skyline := PackedFloat32Array()    # height of every tile, the gaps filled in
var below: Node2D
var deep                         # the traffic down there (voxel.gd)
var cars: Array = []
var fog_tex: GradientTexture2D
var drops_t := 0.0
var way_out := []                # the lifts: [{p, at}]; exit_p is the nearer one
var mass := {}                   # wall tiles inside a building: not floor, not air
var no_edge := {}                # tiles without a wall on their edges (stairs, planks)

# ------------------------------------------------------------- the floor

## A big flat picture in pieces, each painted when you come near it.
class Quilt extends Node2D:
	const N := 16                # tiles a side
	const KEEP := 16
	const KEEP_LEAN := 11        # on a phone, which also paints LAY_LEAN a frame:
	const LAY_LEAN := 3          # each needs twice its memory until it is done
	var s
	var calm := false
	var live
	var parts := {}
	var sc := Vector2.ONE
	var vt := 1.0
	var todo: Array = []

	func _init(scene, live_vox):
		s = scene
		live = live_vox
		show_behind_parent = true

	func bake(world_scale: Vector2, view_tan: float):
		sc = world_scale
		vt = view_tan
		for c in parts:
			parts[c].bake(sc, vt)

	func _part(c: Vector2i):
		var r := Rect2(Vector2(c) * N * T, Vector2(N, N) * T)
		if not s.at_piece.has(c):
			return
		var list: Array = s.at_piece[c]
		var b = Voxel.Baked.new(live, r, func(v):
			for st in list:
				v.put(st[0], st[1], st[2], 1.0, s.tint(st[3]), st[4], st[5]))
		b.calm = true
		b.thin = true
		b.material = s.sea_material()
		b.show_behind_parent = true
		parts[c] = b
		add_child(b)
		b.bake(sc, vt)

	func step(view: Rect2):
		if sc == Vector2.ONE:
			return
		var a := ((view.position / (N * T)) - Vector2(0.4, 0.4)).floor()
		var z := ((view.end / (N * T)) + Vector2(0.4, 0.4)).floor()
		var lean := Voxel.Packed.lean()
		var before := parts.size()
		for y in range(int(a.y), int(z.y) + 1):
			for x in range(int(a.x), int(z.x) + 1):
				if not parts.has(Vector2i(x, y)) and not (lean and parts.size() - before >= LAY_LEAN):
					_part(Vector2i(x, y))
		if parts.size() > (KEEP_LEAN if lean else KEEP):
			for c in parts.keys():
				if not Rect2i(Vector2i(a) - Vector2i.ONE, Vector2i(z - a) + Vector2i(3, 3)).has_point(c):
					parts[c].queue_free()
					parts.erase(c)

## What the floor's liquids are drawn with (null: art/liquid.gd's own).
func sea_material() -> ShaderMaterial:
	return null

var at_piece := {}               # Quilt piece -> the statics seen in it

func _sort_floor():
	var vt := tan(deg_to_rad(view_deg))
	var side := Quilt.N * T
	statics.sort_custom(func(a, b): return float(a[5]) < float(b[5]))
	for st in statics:
		var sp = vox.sprite(str(st[0]))
		if sp == null:
			continue
		var f: float = V * float(sp.get("fine", 1.0))
		var half := Vector2(float(sp.w), float(sp.h)) * f * 0.5
		var p: Vector2 = st[1]
		var r := Rect2(p.x - half.x, p.y - half.y - (float(st[4]) + float(sp.depth) * f) * vt, half.x * 2.0, half.y * 2.0 + float(sp.depth) * f * vt)
		for y in range(floori(r.position.y / side), floori(r.end.y / side) + 1):
			for x in range(floori(r.position.x / side), floori(r.end.x / side) + 1):
				var c := Vector2i(x, y)
				if not at_piece.has(c):
					at_piece[c] = []
				at_piece[c].append(st)

func make_floor() -> Node2D:
	_sort_floor()
	_below()
	var q := Quilt.new(self, vox)
	var haze := Node2D.new()
	haze.show_behind_parent = true
	var b := _haze_mesh()
	haze.draw.connect(func():
		if not (b[2] as PackedInt32Array).is_empty():
			RenderingServer.canvas_item_add_triangle_array(haze.get_canvas_item(), b[2], b[0], b[1]))
	(func(): world.add_child(haze); world.move_child(haze, floor_layer.get_index() + 1)).call_deferred()
	return q

## The street walls fade into the air as they go down, until the next roof
## south of them covers what is left.
func _haze_mesh() -> Array:
	var vt := tan(deg_to_rad(view_deg))
	var b: Array = [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]
	var c0 := Color(air.darkened(0.55), 0.0)
	var c1 := Color(air.darkened(0.55), 0.62)
	var c2 := Color(air.darkened(0.4), 1.0)
	for x in range(mw):
		for y in range(mh):
			if not full(x, y) or full(x, y + 1) or no_edge.has(Vector2i(x, y)):
				continue
			var y0: float = (y + 1) * T - gr.zb[y * mw + x] * vt
			var y1: float = y0 + FACE_H * FACES * vt
			for k in range(y + 2, mini(mh, y + 14)):
				if full(x, k) and not no_edge.has(Vector2i(x, k)):
					y1 = minf(y1, k * T - gr.za[k * mw + x] * vt)
					break
			var full: float = FACE_H * FACES * vt
			var at := func(u: float) -> Color: return c0.lerp(c1, u * 2.0) if u < 0.5 else c1.lerp(c2, u * 2.0 - 1.0)
			var ys: Array = [y0]
			if y1 > y0 + full * 0.5:
				ys.append(y0 + full * 0.5)
			ys.append(maxf(y1, y0 + 1.0))
			for i in range(ys.size() - 1):
				var n: int = b[0].size()
				for q in [Vector2(x * T, ys[i]), Vector2((x + 1) * T, ys[i]), Vector2((x + 1) * T, ys[i + 1]), Vector2(x * T, ys[i + 1])]:
					b[0].append(q)
					b[1].append(at.call((q.y - y0) / full))
				for j in [0, 1, 2, 0, 2, 3]:
					b[2].append(n + j)
	return b

# ---------------------------------------------------------- the city below

## Blocks, towers and lit streets a long way down: painted once, small.
func _below():
	below = Node2D.new()
	below.show_behind_parent = true
	world.add_child(below)
	var r := RandomNumberGenerator.new()
	r.seed = int(mission.seed) ^ 0xb10c
	var area := Rect2(-460, -420, mw * T + 920, mh * T + 900)
	var list: Array = []
	var deal = null                      # the city's own houses, if it has a set
	if Houses.has(look):
		deal = Houses.deal(look, int(site.get("seed", mission.seed)))
		vox.material.set_shader_parameter("livery_from", int(Houses.SLOTS[0]))
		Houses.paint(vox, look, int(site.get("seed", mission.seed)))
	var y := area.position.y
	var row := 0
	while y < area.end.y + 420.0:
		var x := area.position.x - r.randf() * 60.0
		while x < area.end.x + 80.0:
			var u := r.randf()
			if u < 0.16:
				list.append(["vx_city_tower_%d" % (r.randi() % 8), Vector2(x + 34.0, y + r.randf_range(-10, 10)), -DROP + r.randf_range(-30.0, 70.0), 0.95, 0])
				x += 92.0
			elif u < 0.3:
				var h: Array = deal.next(Vector2(x, y) / T, 99.0, true) if deal != null else ["vx_cb_low_" + look, 0]
				list.append([h[0], Vector2(x + 60.0, y), -DROP, 1.0, h[1]])
				x += 132.0
			else:
				var k := r.randi() % 6
				var h: Array = deal.next(Vector2(x, y) / T, 99.0, false) if deal != null else ["vx_cb_block_" + look + ("" if k == 0 else "_v%d" % (k + 1)), 0]
				list.append([h[0], Vector2(x + 60.0, y + r.randf_range(-6, 6)), -DROP + r.randf_range(-26.0, 26.0), 1.0, h[1]])
				x += r.randf_range(122.0, 160.0)
		y += 150.0 if row % 2 == 0 else 118.0
		row += 1
	for e in list.duplicate():
		if not vox.has_sprite(str(e[0])):
			list.erase(e)
	var paint := func(v):
		for e in list:
			v.put(e[0], e[1], 0.0, float(e[3]), Color(float(e[4]) / 255.0, 0, 0, 1), float(e[2]), (e[1] as Vector2).y)
	var ground := ColorRect.new()
	ground.color = air.darkened(0.62)
	ground.position = area.position
	ground.size = area.size
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	below.add_child(ground)
	# lit streets between the rows
	var streets := Node2D.new()
	var neon: Array = NEON_OF.get(look, NEON_OF.neon)
	streets.draw.connect(func():
		var yy: float = area.position.y + 74.0 + DROP * vox.view_tan
		for i in range(row):
			var c: Color = NEON[neon[i % 2]]
			for w in [[34.0, 0.07], [16.0, 0.12], [3.0, 0.4]]:
				streets.draw_rect(Rect2(area.position.x, yy - float(w[0]) * 0.5, area.size.x, float(w[0])), Color(c, float(w[1])))
			yy += 150.0 if i % 2 == 0 else 118.0)
	below.add_child(streets)
	var b = Voxel.Baked.new(vox, area, paint)
	b.show_behind_parent = false
	b.tune = _far_light
	b.thin = true
	b.modulate = Color(0.42, 0.46, 0.68)
	below.add_child(b)
	below.set_meta("bake", b)
	deep = Voxel.new(null)
	deep.sprites = vox.sprites
	deep.draw_fn = _draw_deep
	deep.modulate = Color(0.6, 0.63, 0.84)
	deep.show_behind_parent = false
	below.add_child(deep)
	# the air between you and all that
	var veil := ColorRect.new()
	veil.color = Color(air, 0.42 if weather == "clear" else (0.56 if weather == "rain" else 0.8))
	veil.position = area.position
	veil.size = area.size
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	below.add_child(veil)
	for i in range(12):
		cars.append({"y": area.position.y + r.randf() * area.size.y + DROP, "x": r.randf(), "v": r.randf_range(26.0, 62.0) * (1.0 if i % 2 else -1.0), "k": r.randi() % 3, "z": -DROP + r.randf_range(110.0, 210.0)})

func _far_light(m: ShaderMaterial):
	m.set_shader_parameter("room_lights", false)
	m.set_shader_parameter("amb_col", Color(0.3, 0.28, 0.42))
	m.set_shader_parameter("sun_col", Color(0.66, 0.6, 0.84))
	m.set_shader_parameter("sun_power", 0.3)

func _draw_deep(v):
	var w := mw * T + 920.0
	for c in cars:
		var x: float = -460.0 + fposmod(float(c.x) * w + float(c.v) * t, w)
		var p := Vector2(x, float(c.y))
		if view_rect.grow(160.0).has_point(p + below.position - Vector2(0, float(c.z) * vox.view_tan)):
			v.put("vx_cd_car" + ["", "_v2", "_v3"][int(c.k)], p, 0.0 if float(c.v) > 0.0 else PI, 0.8, Color(0, 0, 0, 1), float(c.z), p.y)

func _step_below():
	if below == null:
		return
	below.position = (cam - Vector2(mw, mh) * T * 0.5) * SLIDE
	var b = below.get_meta("bake")
	if is_inside_tree() and (b.baked_scale == Vector2.ZERO or absf(deep.view_tan - vox.view_tan) > 0.005 and view_deg == g.cams.foot_want(self)):
		_far_light(deep.material)
		deep.view_tan = vox.view_tan
		var k := 0.42
		b.bake(Vector2(ZOOM * k, ZOOM * k * cos(deg_to_rad(view_deg))), vox.view_tan)
	deep.queue_redraw()

# ------------------------------------------------------------- laying it

## The rooftops, the prison ship, the refinery and the nest have two maps each;
## the contract says which.
func second() -> bool:
	return int(mission.get("map", 0)) == 1

## Whose city this is, and tonight's weather.
func read_city():
	side = "rust"
	raised = true
	site = g.sites.site(str(mission.get("site_key", ""))) if g.get("sites") != null else {}
	look = str(CityForm.FORMS.get(CityForm.form_of(site), {}).get("look", "neon")) if not site.is_empty() else "neon"
	air = AIR.get(str(site.get("ptype", "")), air)
	weather = str(mission.get("weather", ["clear", "clear", "fog", "rain", "clear", "rain", "fog"][absi(int(mission.seed) / 3) % 7]))
	var o: Array = OS.get_cmdline_user_args()
	if "--weather" in o:
		weather = str(o[o.find("--weather") + 1])

## Is there anything here to stand on or run into?
func full(x: int, y: int) -> bool:
	return gr.at(x, y) != Grid.VOID or mass.has(Vector2i(x, y))

func neon(i: int) -> String:
	return str((NEON_OF.get(look, NEON_OF.neon) as Array)[i % 2])

## tiles, plan and the height of the air over the gaps, once `gr` is laid.
func settle(names: Array):
	for y in range(mh):
		for x in range(mw):
			if gr.at(x, y) != Grid.VOID:
				tiles[Vector2i(x, y)] = 1
	plan = {"theme": theme_name(), "w": mw, "h": mh, "rooms": [], "dist": [], "doors": [], "tiles": tiles}
	var boxes := {}
	for q in tiles:
		var nm: String = gr.place(q.x, q.y)
		if nm != "":
			var one := Rect2i(q, Vector2i.ONE)
			boxes[nm] = one if not boxes.has(nm) else (boxes[nm] as Rect2i).merge(one)
	for i in range(names.size()):
		rooms.append(boxes.get(names[i], Rect2i(2, 2, 3, 3)))
		plan.rooms.append({"r": rooms[i], "kind": str(names[i]), "big": rooms[i].get_area() > 200})
		plan.dist.append(i)
	_skyline()

func theme_name() -> String:
	return "roofs"

func low_kit() -> Dictionary:
	return {}

func _skyline():
	skyline.resize(mw * mh)
	var seen := PackedByteArray()
	seen.resize(mw * mh)
	var ring: Array = []
	for q in tiles:
		var i: int = q.y * mw + q.x
		skyline[i] = (gr.za[i] + gr.zb[i]) * 0.5
		seen[i] = 1
		ring.append(q)
	while not ring.is_empty():
		var next: Array = []
		for q: Vector2i in ring:
			for d in Grid.DIRS:
				var n: Vector2i = q + d
				if n.x < 0 or n.y < 0 or n.x >= mw or n.y >= mh or seen[n.y * mw + n.x]:
					continue
				seen[n.y * mw + n.x] = 1
				skyline[n.y * mw + n.x] = skyline[q.y * mw + q.x]
				next.append(n)
		ring = next

func floor_rise(p: Vector2) -> float:
	if gr == null:
		return 0.0
	var x := floori(p.x / T)
	var y := floori(p.y / T)
	if gr.at(x, y) != Grid.VOID:
		return gr.height(p / T)
	if skyline.is_empty():
		return 0.0
	# over a gap: from one side's height to the other's
	var q := p / T - Vector2(0.5, 0.5)
	var x0 := clampi(floori(q.x), 0, mw - 2)
	var y0 := clampi(floori(q.y), 0, mh - 2)
	var u := clampf(q.x - x0, 0.0, 1.0)
	var w := clampf(q.y - y0, 0.0, 1.0)
	var i := y0 * mw + x0
	return lerpf(lerpf(skyline[i], skyline[i + 1], u), lerpf(skyline[i + mw], skyline[i + mw + 1], u), w)

func pick(nm: String, n: int, x: int, y: int, odds := 14) -> String:
	var h := Vary.cell_hash(x, y, 3)
	if h % 100 >= odds or n < 2:
		return nm
	return "%s_v%d" % [nm, 2 + (h / 100) % (n - 1)]

## Two tiles of plank or stair from (x, y); `wide` across.
func stair_run(x: int, y0: int, y1: int, z_top: float, z_foot: float):
	var n := y1 - y0
	for k in range(n):
		for c in range(2):
			gr.put(x + c, y0 + k, 0.0, "tread", "")
			var i: int = (y0 + k) * mw + x + c
			gr.kind[i] = Grid.STAIR
			gr.za[i] = lerpf(z_top, z_foot, float(k) / n)
			gr.zb[i] = lerpf(z_top, z_foot, float(k + 1) / n)
			no_edge[Vector2i(x + c, y0 + k)] = true
		var i0: int = (y0 + k) * mw + x
		for h in range(2):
			var z := lerpf(gr.za[i0], gr.zb[i0], (h + 1) * 0.5)
			statics.append(["vx_rf_tread", Vector2(x + 1, y0 + k + 0.25 + 0.5 * h) * T, 0.0, RUST_SLOT, z - 1.0, -9000.0 + (y0 + k + h * 0.5) * T])

func lay_floors(kinds: Dictionary):
	for q in tiles:
		var nm: String = gr.model(q.x, q.y)
		if not kinds.has(nm):
			continue
		var z: float = gr.za[q.y * mw + q.x]
		statics.append([pick("vx_rf_" + nm, int(kinds[nm][0]), q.x, q.y, int(kinds[nm][1])), (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, z - 1.5, -10000.0 + z * 10.0 + q.y * T])

## The low wall round a roof and the street wall under it.
func lay_edges(neon_of: Callable):
	var f := str(FACE_OF.get(look, "a"))
	for e in gr.edges():
		var q := Vector2i(e[0], e[1])
		if no_edge.has(q):
			continue
		var d: int = e[2]
		var nb: Vector2i = q + Grid.DIRS[d]
		if no_edge.has(nb) or mass.has(nb):
			continue
		var z: float = e[3]
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		var nc: String = neon_of.call(q)
		var tail := "" if nc == "" else "_" + nc
		match d:
			Grid.N:
				stand("vx_rf_para_n" + tail, c + Vector2(0, -T * 0.5 + 1.0), z, c.y - T * 0.5 - 2.0)
				covers.append(Rect2(q.x * T, q.y * T - 3.0, T, 5.0))
			Grid.S:
				stand("vx_rf_para_s" + tail, c + Vector2(0, T * 0.5 - 1.0), z, c.y + T * 0.5 + 1.0)
				covers.append(Rect2(q.x * T, (q.y + 1) * T - 2.0, T, 5.0))
				hang(q, z, f)
			_:
				var s := 1.0 if d == Grid.E else -1.0
				stand("vx_rf_para_w" + tail, c + Vector2(s * (T * 0.5 - 1.0), 0), z, c.y)
				covers.append(Rect2((q.x + (1 if s > 0 else 0)) * T - 2.5, q.y * T, 5.0, T))

## The street wall going down from a tile's south edge.
func hang(q: Vector2i, z: float, f: String):
	var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
	for k in range(FACES):
		var nm := pick("vx_rf_face_" + f, 3, q.x, q.y + k * 31, 45)
		statics.append([nm, c + Vector2(0, T * 0.5 - 3.0), 0.0, RUST_SLOT, z - 2.0 - FACE_H * (k + 1), -20000.0 + z * 10.0 + c.y - k])

## Is this footprint all on one floor and clear of what stands there already?
func free_at(p: Vector2, sz: Vector2, place: String, gap := 15.0) -> bool:
	var r := Rect2(p - sz * 0.5, sz)
	for y in range(floori((r.position.y - 9.0) / T), floori((r.end.y + 9.0) / T) + 1):
		for x in range(floori((r.position.x - 9.0) / T), floori((r.end.x + 9.0) / T) + 1):
			if gr.place(x, y) != place:
				return false
	var big := r.grow(gap)
	for l in [solids, covers]:
		for o: Rect2 in l:
			if o.size.x > 6.0 and o.size.y > 6.0 and o.intersects(big):
				return false
	return true

# -------------------------------------------------------------- geometry

## Only what stands up stops an eye or a round: gaps don't.
func los(a: Vector2, b: Vector2) -> bool:
	if b.x < -200.0 or b.y < -200.0 or b.x > mw * T + 200.0 or b.y > mh * T + 200.0:
		return false
	for s: Rect2 in solids:
		if s.has_point(a) or s.has_point(b):
			if s.has_point(b) and not s.has_point(a):
				return false
			continue
		if _crosses(s, a, b):
			return false
	return not doorways.stops(a, b)

static func _crosses(r: Rect2, a: Vector2, b: Vector2) -> bool:
	if maxf(a.x, b.x) < r.position.x or minf(a.x, b.x) > r.end.x or maxf(a.y, b.y) < r.position.y or minf(a.y, b.y) > r.end.y:
		return false
	var d := b - a
	var t0 := 0.0
	var t1 := 1.0
	for k in range(2):
		if absf(d[k]) < 0.001:
			continue
		var u := (r.position[k] - a[k]) / d[k]
		var w := (r.end[k] - a[k]) / d[k]
		t0 = maxf(t0, minf(u, w))
		t1 = minf(t1, maxf(u, w))
	return t0 <= t1

func see_r() -> float:
	return super() * float(WEATHER[weather])

# ------------------------------------------------------------------ frame

func _process(dt: float):
	super(dt)
	if g == null or floor_layer == null:
		return
	floor_layer.step(view_rect)
	_step_below()

func light_mood() -> String:
	return "rooftop"

func edge_light(_q: Vector2i) -> Array:
	return []

func live_lamp(_p: Vector2) -> bool:
	return false

func outdoors() -> bool:
	return true

## Fog closes in round you; rain falls across the lights.
func draw_hud():
	var vs := get_viewport_rect().size
	var at: Vector2 = world.position + (player.p - Vector2(0, floor_rise(player.p) * vox.view_tan)) * world.scale
	if weather == "fog" and outdoors():
		if fog_tex == null:
			var gd := Gradient.new()
			var c := air.lightened(0.16)
			gd.offsets = PackedFloat32Array([0.0, 0.3, 0.62, 1.0])
			gd.colors = PackedColorArray([Color(c, 0.0), Color(c, 0.05), Color(c, 0.5), Color(c, 0.86)])
			fog_tex = GradientTexture2D.new()
			fog_tex.gradient = gd
			fog_tex.width = 256
			fog_tex.height = 256
			fog_tex.fill = GradientTexture2D.FILL_RADIAL
			fog_tex.fill_from = Vector2(0.5, 0.5)
			fog_tex.fill_to = Vector2(1.0, 0.5)
		var r := maxf(vs.x, vs.y) * 0.75
		var drift := Vector2(sin(t * 0.21) * 40.0, cos(t * 0.17) * 26.0)
		hud.draw_texture_rect(fog_tex, Rect2(at + drift - Vector2(r, r * 0.8), Vector2(r, r * 0.8) * 2.0), false)
		for k in [Rect2(0, 0, vs.x, at.y + drift.y - r * 0.8), Rect2(0, at.y + drift.y + r * 0.8, vs.x, vs.y)]:
			if k.size.y > 0.0:
				hud.draw_rect(k, Color(air.lightened(0.16), 0.86))
	elif weather == "rain" and outdoors() and not bool(g.settings.get("motion", false)):
		var pts := PackedVector2Array()
		for i in range(150):
			var h := Vary.cell_hash(i, 7, 5)
			var sp := 900.0 + h % 500
			var x := fposmod(float(h % 4099) - t * 130.0 - cam.x * world.scale.x, vs.x + 60.0)
			var y := fposmod(float(h / 7 % 3001) + t * sp - cam.y * world.scale.y, vs.y + 60.0) - 30.0
			pts.append(Vector2(x, y))
			pts.append(Vector2(x - 4.0, y + 22.0 + h % 14))
		hud.draw_multiline(pts, Color(0.72, 0.82, 1.0, 0.26), 1.2)
	super()

# ------------------------------------------------------------- back down

func nearest_way() -> Dictionary:
	var best := {}
	for w in way_out:
		if w.get("shut", false):
			continue
		if best.is_empty() or (w.p as Vector2).distance_squared_to(player.p) < (best.p as Vector2).distance_squared_to(player.p):
			best = w
	return best

## Down to the street: paid there and then when the work is done.
func leave():
	if leaving:
		return
	close_loot()
	SiteOffer.leaving(self)
	if g.get("roles") != null:
		g.roles.squad_back(downed(true), objective.done)
		g.roles.set_injury(g.personal.max_hp() - float(player.hp))
	if objective.done:
		g.ground.complete(" · loot: " + ", ".join(loot_log.slice(0, 4)) if not loot_log.is_empty() else "")
	leaving = true
	down()

func down():
	if g.get("scenes") == null:
		return
	if opts.has("site_key"):
		g.scenes.switch("surface", {"site_key": str(opts.site_key), "pad": int(opts.get("pad", 1)), "spot": "lift", "lift_p": opts.get("lift_p", Vector2.INF),
			"label": "DOWN TO THE STREET", "sub": str(mission.site)})
	else:
		g.scenes.exit({"exit_label": "DOWN TO THE STREET", "exit_sub": str(mission.site)})
