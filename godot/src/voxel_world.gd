extends RefCounted
## Voxel presentation of the world: which objects are drawn as voxel models,
## voxel asteroids that are carved away voxel by voxel as they are mined, and
## the additive effects layer (engine plumes, beam glow, lamp halos).
## Visual only: reads game state, never changes it (saves are unaffected).

const Voxel = preload("res://src/voxel.gd")
const VOXEL := 1.5
const ROCK_VARIANTS := 10
const DECK := 6.0          # refinery deck height (voxels) that its moving parts stand on

## Vehicle kinds with voxel models (content.json UNITS keys).
const UNIT_SPRITES := {"drone": "vx_drone_miner", "collector": "vx_drone_collector", "robot": "vx_drone_robot"}
const HULL_SPRITES := {"prospector": "vx_ship_prospector"}
const STRUCT_SPRITES := {"refinery": "vx_refinery"}

var g
var layer             # Voxel node (lit voxel objects, behind the game node's own drawing)
var fx: Node2D        # additive glow on top of the world

# rock volumes: variant -> {s, z, mat: PackedByteArray, top: PackedByteArray, bot: PackedByteArray, r}
var vols := {}
var rock_cache := {}  # "variant|N" -> ImageTexture (pristine)
var rock_state := {}  # rock id -> {img, tex, n, s, v, removed, last_p, ...}
var seen_rocks := {}  # id -> last position (for break-up bursts)

func _init(game):
	g = game
	layer = Voxel.new(game)
	layer.draw_fn = draw_layer
	fx = Node2D.new()
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fx.material = m
	fx.draw.connect(draw_fx)

func attach(parent: Node):
	parent.add_child(layer)
	parent.add_child(fx)

func redraw():
	layer.queue_redraw()
	fx.queue_redraw()

func has_unit(u: Dictionary) -> bool:
	return UNIT_SPRITES.has(str(g.db.unit(int(u.kind)).key))

func has_hull() -> bool:
	return HULL_SPRITES.has(str(g.db.hull(int(g.S.hull_id)).key))

func has_struct(b: Dictionary) -> bool:
	return STRUCT_SPRITES.has(str(b.key))

# ------------------------------------------------------------ voxel layer

func draw_layer(v):
	if g.S.is_empty():
		return
	var d = g.drawer
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	v.material.set_shader_parameter("rock_tint", rock_tone(str(g.db.planets[wi].type)))
	for b in w.structures:
		if has_struct(b) and d.visible(b.p, 140):
			draw_refinery(v, b)
	for o in w.ore:
		if d.visible(o.p, 8) and not d.behind(o.p):
			draw_ore(v, o)
	var alive := {}
	for r in w.rocks:
		if d.visible(r.p, float(r.size) * 1.3) and not d.behind(r.p):
			draw_rock(v, r)
			alive[int(r.id)] = true
	burst_destroyed(alive)
	for u in w.units:
		if float(u.get("transit", 0.0)) <= 0.0 and has_unit(u) and d.visible(u.p, 40) and not d.behind(u.p):
			draw_unit(v, u)
	if has_hull():
		var name: String = HULL_SPRITES[str(g.db.hull(int(g.S.hull_id)).key)]
		v.put(name, g.S.player, float(g.S.facing))
	# local lights: mining impacts and laser flares light nearby voxels
	for b in g.beams:
		v.add_light(b[1], 10.0, 70.0 + float(b[3]) * 10.0, b[2], 1.4)
	if has_hull() and float(g.ship.thrust_vis) > 0.05:
		for p in v.anchor("vx_ship_prospector", "engine", g.S.player, float(g.S.facing)):
			v.add_light(p - Vector2.from_angle(float(g.S.facing)) * 8.0, 6.0, 45.0, Color(0.35, 0.65, 1.0), float(g.ship.thrust_vis))

func rock_tone(tone: String) -> Color:
	match tone:
		"volcanic": return Color(1.08, 0.86, 0.78)
		"frozen": return Color(0.9, 1.0, 1.15)
		"crystalline": return Color(0.98, 0.92, 1.12)
		"metallic": return Color(0.92, 0.96, 1.05)
		"desert": return Color(1.15, 1.0, 0.8)
		"toxic": return Color(0.95, 1.08, 0.85)
	return Color(1.0, 0.97, 0.94)

func draw_unit(v, u: Dictionary):
	var key := str(g.db.unit(int(u.kind)).key)
	var name: String = UNIT_SPRITES[key]
	var ang := float(u.angle)
	v.put(name, u.p, ang)
	if key == "robot":
		var R: Dictionary = g.fleet.R(u)
		var mounts: Array = v.anchor(name, "arm", u.p, ang)
		var k := 0
		for m in mounts:
			var side := -1.0 if k == 0 else 1.0
			var swing := 0.0
			if u.state == "attached":
				swing = sin(float(R.get("arm", 0.0)) * 3.0 + k) * 0.5
			var a := ang + side * (0.35 + swing)
			# the arm sprite's pivot is at its root; offset so the root sits on the mount
			var piv: Vector2 = Vector2(10.5, 0).rotated(a)
			v.put("vx_drone_robot_arm", m + piv, a, 1.0, Color(0, 0, 0, 1), 3.0, u.p.y + 0.1)
			k += 1

func draw_refinery(v, b: Dictionary):
	var s = v.sprite("vx_refinery")
	if s == null:
		return
	var p: Vector2 = b.p
	var working := str(b.get("status", "")) in ["working", "researching"]
	v.put("vx_refinery", p, 0.0)
	var parts: Dictionary = s.parts
	var lift := DECK * VOXEL
	var o := p.y + 0.5
	var t: float = g.time
	if parts.has("drum"):
		var dr: Dictionary = parts.drum
		v.put(dr.sprite, p + Vector2(dr.pos[0], dr.pos[1]), t * (2.4 if working else 0.3), 1.0, Color(0, 0, 0, 1), lift * 0.5, o)
	if parts.has("fan"):
		var fa: Dictionary = parts.fan
		v.put(fa.sprite, p + Vector2(fa.pos[0], fa.pos[1]), t * 6.0, 1.0, Color(0, 0, 0, 1), lift, o)
	if parts.has("conveyor"):
		var cv: Dictionary = parts.conveyor
		var fr := int(t * float(cv.fps)) % int(cv.frames) if working else 0
		v.put(str(cv.sprite) % fr, p + Vector2(cv.pos[0], cv.pos[1]), 0.0, 1.0, Color(0, 0, 0, 1), lift * 0.5, o)
	if parts.has("crane"):
		var cr: Dictionary = parts.crane
		var sw: Array = cr.swing_deg
		var k := 0.5 + 0.5 * sin(t * 0.35)
		var deg: float = lerpf(float(sw[0]), float(sw[1]), smoothstep(0.1, 0.9, k)) if working else float(cr.rest_deg)
		v.put(cr.sprite, p + Vector2(cr.pos[0], cr.pos[1]), deg_to_rad(deg), 1.0, Color(0, 0, 0, 1), lift, o + 0.1)
	# furnace glow lights the deck around it
	for f in v.anchor("vx_refinery", "furnace", p, 0.0):
		var fl := 0.8 + 0.2 * sin(t * 13.0) + 0.1 * sin(t * 31.0)
		v.add_light(f, 14.0, 70.0, Color(1.0, 0.5, 0.15), (1.2 if working else 0.4) * fl)

func hull_half_length() -> float:
	var name: String = HULL_SPRITES[str(g.db.hull(int(g.S.hull_id)).key)]
	return layer.size_of(name).x * 0.56

# --------------------------------------------------------------- loose ore
# Small voxel nuggets (2-4 voxels across), tinted by the ore's resource
# colour; crystal-type ores glow.

var nugget_tex: Array = []

func nugget(sc: int) -> Texture2D:
	if nugget_tex.is_empty():
		var shapes := [
			[[0, 2, 2, 0], [2, 3, 2, 1], [1, 2, 2, 0], [0, 1, 0, 0]],
			[[0, 2, 2, 1, 0], [2, 3, 4, 2, 1], [2, 4, 3, 3, 1], [1, 2, 3, 2, 0], [0, 1, 1, 0, 0]],
			[[0, 0, 2, 2, 1, 0], [0, 2, 4, 4, 2, 1], [2, 3, 5, 4, 3, 1], [1, 3, 4, 5, 3, 2], [0, 2, 3, 3, 2, 0], [0, 0, 1, 2, 0, 0]],
		]
		for sh in shapes:
			var n: int = sh.size() + 2
			var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			for y in range(sh.size()):
				for x in range(sh[y].size()):
					var h: int = sh[y][x]
					if h > 0:
						var m := 240 if (x + y) % 3 else 241
						img.set_pixel(x + 1, y + 1, Color8(h, m, 230, 255))
			nugget_tex.append(ImageTexture.create_from_image(img))
	return nugget_tex[sc]

func draw_ore(v, o: Dictionary):
	var n := int(o.n)
	var sc := 0 if n < 3 else (1 if n < 8 else 2)
	var spin := fposmod(o.p.x * 0.037 + o.p.y * 0.021 + g.time * 0.6, TAU)
	v.put_tex(nugget(sc), o.p, spin, 1.3, Color(float(o.type) / 255.0, 0, 0, 1))

# ------------------------------------------------------------- asteroids

func volume(k: int) -> Dictionary:
	if vols.has(k):
		return vols[k]
	var name := "vx_rock_%02d" % k
	var man = layer.sprite(name)
	var img: Image = load("res://assets/voxel/" + name + "_vol.png").get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var S := int(man.vol_size[0])
	var Z := int(man.vol_size[2])
	var raw := img.get_data()
	var mat := PackedByteArray()
	mat.resize(S * S * Z)
	var top := PackedByteArray()
	top.resize(S * S)
	var bot := PackedByteArray()
	bot.resize(S * S)
	var tmat := PackedByteArray()
	tmat.resize(S * S)
	var W := S * Z
	for y in range(S):
		var row := S - 1 - y
		for x in range(S):
			var t := 0
			var b := 255
			var tm := 0
			for z in range(Z):
				var o := (row * W + z * S + x) * 4
				if raw[o + 3] > 127:
					var m := raw[o]
					mat[(z * S + y) * S + x] = m
					t = z + 1
					tm = m
					if b == 255:
						b = z
			top[y * S + x] = t
			bot[y * S + x] = 0 if b == 255 else b
			tmat[y * S + x] = tm
	var tm := 0
	for q in range(S * S):
		tm = maxi(tm, top[q])
	var vd := {"s": S, "z": Z, "mat": mat, "top": top, "bot": bot, "tmat": tmat, "r": float(man.radius), "top_max": tm}
	vols[k] = vd
	return vd

func variant(r: Dictionary) -> int:
	return (int(r.get("shape", 0)) * 7 + int(r.id)) % ROCK_VARIANTS

## Scale from canonical volume voxels to this rock's voxels.
func rock_scale(r: Dictionary, vd: Dictionary) -> float:
	return (float(r.size) / VOXEL) / float(vd.r)

## Data map (R height, G material, B AO, A solid) of a rock at N x N.
func build_rock_image(vd: Dictionary, s: float, n: int) -> Image:
	var S: int = vd.s
	var data := PackedByteArray()
	data.resize(n * n * 4)
	var top: PackedByteArray = vd.top
	var tmat: PackedByteArray = vd.tmat
	var off := (float(S) - float(n) / s) * 0.5
	var hs := PackedFloat32Array()
	hs.resize(n * n)
	for j in range(n):
		var cy := int(floor((float(n - 1 - j) + 0.5) / s + off))   # image row j -> y index
		for i in range(n):
			var cx := int(floor((float(i) + 0.5) / s + off))
			var o := (j * n + i) * 4
			if cx < 0 or cy < 0 or cx >= S or cy >= S or top[cy * S + cx] == 0:
				continue
			var h := maxf(1.0, round(float(top[cy * S + cx]) * s))
			var b := clampf(floor(float(vd.bot[cy * S + cx]) * s), 0.0, minf(h - 1.0, 127.0))
			hs[j * n + i] = h
			data[o] = int(minf(h, 255.0))
			data[o + 1] = tmat[cy * S + cx]
			data[o + 3] = 255 - int(b)           # bottom of the column, for the angled camera
	bake_ao(data, hs, n)
	return Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, data)

## Cheap AO: columns lower than their neighbours sit in shade.
func bake_ao(data: PackedByteArray, hs: PackedFloat32Array, n: int, rect := Rect2i()):
	var x0 := 0
	var y0 := 0
	var x1 := n
	var y1 := n
	if rect.size.x > 0:
		x0 = maxi(0, rect.position.x)
		y0 = maxi(0, rect.position.y)
		x1 = mini(n, rect.end.x)
		y1 = mini(n, rect.end.y)
	for j in range(y0, y1):
		for i in range(x0, x1):
			var h := hs[j * n + i]
			if h <= 0.0:
				continue
			var occ := 0.0
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				var x: int = i + d.x
				var y: int = j + d.y
				if x >= 0 and y >= 0 and x < n and y < n:
					occ += clampf((hs[y * n + x] - h) * 0.18, 0.0, 1.0)
			data[(j * n + i) * 4 + 2] = int(clampf(1.0 - occ * 0.22, 0.25, 1.0) * 255.0)

func rock_tex(r: Dictionary) -> Array:
	var k := variant(r)
	var vd := volume(k)
	var s := rock_scale(r, vd)
	var n := int(ceil(float(vd.s) * s)) + 2
	var st = rock_state.get(int(r.id))
	if st != null and st.n == n:
		return [st.tex, st]
	var key := str(k) + "|" + str(n)
	if not rock_cache.has(key):
		rock_cache[key] = ImageTexture.create_from_image(build_rock_image(vd, s, n))
	return [rock_cache[key], null]

func draw_rock(v, r: Dictionary):
	var frac := clampf(float(r.hp) / maxf(1.0, float(r.max)), 0.0, 1.0)
	if frac < 0.999:
		carve(r, frac)
	var t := rock_tex(r)
	var pos: Vector2 = r.p
	var hit := float(r.get("hit", 0.0))
	if hit > 0.0:
		r.hit = hit - 0.016
	var tint := Color(float(r.type) / 255.0, float(maxi(0, int(r.get("sec", -1)))) / 255.0, clampf(hit * 3.0, 0.0, 0.5), 1.0)
	var vd := volume(variant(r))
	v.put_tex(t[0], pos, float(r.spin), 1.0, tint, float(vd.top_max) * rock_scale(r, vd) + 1.0)
	seen_rocks[int(r.id)] = [pos, float(r.size), int(r.type)]

# ----------------------------------------------------- voxel-by-voxel mining

## Remove voxels from a damaged rock until its carved fraction matches the
## damage. Voxels go from the column tops nearest the impact point, so craters
## grow where the beam hits; each removed voxel can fly off as debris.
func carve(r: Dictionary, frac: float):
	var id := int(r.id)
	var k := variant(r)
	var vd := volume(k)
	var s := rock_scale(r, vd)
	var n := int(ceil(float(vd.s) * s)) + 2
	var st = rock_state.get(id)
	if st == null or st.n != n:
		var img := build_rock_image(vd, s, n)
		var data := img.get_data()
		var hs := PackedFloat32Array()
		hs.resize(n * n)
		var total := 0.0
		for q in range(n * n):
			hs[q] = float(data[q * 4]) if data[q * 4 + 3] > 0 else 0.0
			total += hs[q]
		st = {"n": n, "s": s, "v": k, "data": data, "hs": hs, "total": total, "removed": 0.0,
			"tex": ImageTexture.create_from_image(img), "dirty": false}
		rock_state[id] = st
	# carve up to ~45% of the visible volume by the time the rock breaks
	var target: float = (1.0 - frac) * float(st.total) * 0.45
	var budget := 60
	if st.removed >= target:
		return
	var impact := impact_point(r)
	# rock-local texel coords of the impact (undo position, spin, scale)
	var lp: Vector2 = (impact - r.p).rotated(-float(r.spin)) / VOXEL + Vector2(n, n) * 0.5
	var data: PackedByteArray = st.data
	var hs: PackedFloat32Array = st.hs
	var touched := Rect2i(int(lp.x) - 4, int(lp.y) - 4, 9, 9)
	while st.removed < target and budget > 0:
		budget -= 1
		# best column: tallest within a small radius of the impact, nearest first
		var best := -1
		var best_score := -1e9
		var c := Vector2i(int(clampf(lp.x, 0, n - 1)), int(clampf(lp.y, 0, n - 1)))
		var rad := 2 + int(st.removed / maxf(1.0, float(st.total)) * 14.0)
		for j in range(c.y - rad, c.y + rad + 1):
			if j < 0 or j >= n:
				continue
			for i in range(c.x - rad, c.x + rad + 1):
				if i < 0 or i >= n:
					continue
				var h := hs[j * n + i]
				if h <= 0.0:
					continue
				var dd := Vector2(i, j).distance_to(lp)
				var score := h * 0.6 - dd * 1.0
				if score > best_score:
					best_score = score
					best = j * n + i
		if best < 0:
			# nothing near the impact: take from the nearest solid column anywhere
			var bd := 1e9
			for q in range(n * n):
				if hs[q] > 0.0:
					var dd2 := Vector2(q % n, q / n).distance_squared_to(lp)
					if dd2 < bd:
						bd = dd2
						best = q
			if best < 0:
				break
		var bi := best % n
		var bj := best / n
		var nh := hs[best] - 1.0
		var old_mat := data[best * 4 + 1]
		var bottom := float(vd.bot[canon(vd, s, n, bi, bj)]) * s
		if nh <= bottom + 0.5:
			hs[best] = 0.0
			data[best * 4 + 3] = 0
			data[best * 4] = 0
		else:
			hs[best] = nh
			data[best * 4] = int(nh)
			data[best * 4 + 1] = interior(vd, s, n, bi, bj, nh)
		st.removed += 1.0
		touched = touched.merge(Rect2i(bi - 2, bj - 2, 5, 5))
		spawn_debris(r, bi, bj, n, old_mat)
	bake_ao(data, hs, n, touched)
	st.tex.update(Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, data))

func canon(vd: Dictionary, s: float, n: int, i: int, j: int) -> int:
	var S: int = vd.s
	var off := (float(S) - float(n) / s) * 0.5
	var cx := clampi(int(floor((float(i) + 0.5) / s + off)), 0, S - 1)
	var cy := clampi(int(floor((float(n - 1 - j) + 0.5) / s + off)), 0, S - 1)
	return cy * S + cx

## Material inside the rock at a column and height (from the 3D volume).
func interior(vd: Dictionary, s: float, n: int, i: int, j: int, h: float) -> int:
	var S: int = vd.s
	var ci := canon(vd, s, n, i, j)
	var z := clampi(int(floor((h - 0.5) / s)), 0, int(vd.z) - 1)
	var m: int = vd.mat[z * S * S + ci]
	if m == 0:
		m = 35
	return m

func impact_point(r: Dictionary) -> Vector2:
	var best: Vector2 = r.p
	var bd := 1e18
	for b in g.beams:
		var e: Vector2 = b[1]
		var dd := e.distance_squared_to(r.p)
		if dd < bd and dd < pow(float(r.size) * 1.6, 2):
			bd = dd
			best = e
	if bd == 1e18:
		# no beam (drones, charges): chip the side facing the player
		best = r.p + (g.S.player - r.p).normalized() * float(r.size) * 0.7
	return best

var pal_cache: Image
func spawn_debris(r: Dictionary, i: int, j: int, n: int, m: int):
	if g.parts.size() > 600 or randf() > 0.55:
		return
	var local := (Vector2(i, j) + Vector2(0.5, 0.5) - Vector2(n, n) * 0.5) * VOXEL
	var p: Vector2 = r.p + local.rotated(float(r.spin))
	var out: Vector2 = (p - r.p).normalized()
	var col: Color
	if m >= 240:
		col = g.res_color(int(r.type) if m != 242 else maxi(0, int(r.get("sec", -1)))).lightened(0.2)
	else:
		if pal_cache == null:
			pal_cache = load("res://assets/voxel/palette.png").get_image()
		col = pal_cache.get_pixel(m, 0) * 0.9
	g.part(p, out.rotated(randf_range(-0.8, 0.8)) * randf_range(12, 45) + Vector2(randf_range(-6, 6), randf_range(-6, 6)), randf_range(0.6, 1.4), col, VOXEL * randf_range(1.0, 2.0))

## A rock that vanished since the last frame broke apart: throw voxels.
func burst_destroyed(alive: Dictionary):
	for id in seen_rocks.keys():
		if alive.has(id):
			continue
		var info: Array = seen_rocks[id]
		seen_rocks.erase(id)
		rock_state.erase(id)
		var p: Vector2 = info[0]
		var size: float = info[1]
		if not g.drawer.visible(p, size):
			continue
		var c: Color = g.res_color(int(info[2]))
		for k in range(int(clampf(size * 0.8, 10, 50))):
			var a := randf() * TAU
			var rr := randf() * size * 0.8
			var col := Color(0.42, 0.38, 0.35) if randf() < 0.7 else c
			g.part(p + Vector2.from_angle(a) * rr, Vector2.from_angle(a) * randf_range(15, 70), randf_range(0.8, 1.8), col, VOXEL * randf_range(1.2, 2.6))

# ------------------------------------------------------------- additive fx

func draw_fx():
	if g.S.is_empty():
		return
	var t: float = g.time
	# engine plumes (electric blue), brighter with thrust
	if has_hull():
		var th := float(g.ship.thrust_vis)
		var ang := float(g.S.facing)
		var back := Vector2.from_angle(ang + PI)
		for p in layer.anchor("vx_ship_prospector", "engine", g.S.player, ang):
			plume(p, back, th, Color(0.3, 0.6, 1.0), 1.0)
	for u in g.world().units:
		if has_unit(u) and float(u.get("transit", 0.0)) <= 0.0 and g.drawer.visible(u.p, 40):
			var key := str(g.db.unit(int(u.kind)).key)
			var R: Dictionary = g.fleet.R(u)
			for p in layer.anchor(UNIT_SPRITES[key], "engine", u.p, float(u.angle)):
				plume(p, Vector2.from_angle(float(u.angle) + PI), float(R.get("th", 0.0)), Color(0.3, 0.6, 1.0), 0.5)
	# beam bloom
	for b in g.beams:
		var a: Vector2 = b[0]
		var e: Vector2 = b[1]
		var col: Color = b[2]
		var w: float = b[3]
		fx.draw_line(a, e, Color(col, 0.1), w * 4.5)
		fx.draw_line(a, e, Color(col, 0.2), w * 2.2)
		halo(e, 10.0 + w * 2.5 + sin(t * 40.0) * 2.0, col, 0.45)
		halo(a, 8.0 + w * 2.0, col, 0.35)
	# refinery furnace and lamps
	var w: Dictionary = g.world()
	for b in w.structures:
		if has_struct(b) and g.drawer.visible(b.p, 140):
			var working := str(b.get("status", "")) in ["working", "researching"]
			for f in layer.anchor("vx_refinery", "furnace", b.p, 0.0):
				halo(f, 26.0 + sin(t * 9.0) * 2.0, Color(1.0, 0.45, 0.12), 0.5 if working else 0.2)
			var i := 0
			for l in layer.anchor("vx_refinery", "lights", b.p, 0.0):
				if fmod(t + i * 0.37, 1.6) < 0.25:
					halo(l, 6.0, Color(1.0, 0.75, 0.35), 0.6)
				i += 1
	# ship nav lamps
	if has_hull():
		var i2 := 0
		for l in layer.anchor("vx_ship_prospector", "lights", g.S.player, float(g.S.facing)):
			var on := fmod(t + i2 * 0.45, 1.3) < 0.2
			halo(l, 7.0 if on else 3.5, [Color(1.0, 0.7, 0.3), Color(1, 0.25, 0.25), Color(0.3, 1.0, 0.45)][i2 % 3], 0.7 if on else 0.25)
			i2 += 1

func plume(p: Vector2, back: Vector2, th: float, col: Color, scale: float):
	var idle := 0.25
	var k := maxf(idle, th)
	var length := (6.0 + 26.0 * th) * scale * (0.9 + 0.1 * sin(g.time * 40.0 + p.x))
	halo(p, 7.0 * scale * (0.7 + 0.5 * k), col, 0.55 * k)
	var steps := 6
	for s in range(steps):
		var f := float(s) / steps
		var q := p + back * length * f
		var r := (3.2 - 2.2 * f) * scale * (0.6 + 0.6 * k)
		fx.draw_circle(q, r, Color(col.lerp(Color(0.85, 0.95, 1.0), 1.0 - f), 0.5 * k * (1.0 - f)))

func halo(p: Vector2, r: float, col: Color, a: float):
	fx.draw_circle(p, r, Color(col, a * 0.18))
	fx.draw_circle(p, r * 0.55, Color(col, a * 0.3))
	fx.draw_circle(p, r * 0.22, Color(col.lightened(0.5), a * 0.6))
