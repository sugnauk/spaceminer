extends RefCounted
## The live ground of a giant's den, sand or (soil) the earth of a plain: heaps, holes, furrows and waves that rise,
## run and settle as something moves under, through and over it, and the sand
## it throws in the air. Whatever moves it says so each step:
##   live(kind, ...)    a shape that is there for this step only
##   leave(kind, ...)   a shape that stays, and settles over its life
##   crown, spray, pour, puff    sand in the air
## It is drawn as a height map (sand_stamp.gdshader) that sand_bed.gdshader
## looks at from the camera, with the great bowl (giant_hunt.gd pit) in it, and
## two sets of grains (sand_grains.gdshader), behind and in front of whatever
## stands in it. height() is the same ground for the rules and for where a body
## goes in. It rolls its own dice, so how it looks changes no fight.

const STAMP := preload("res://shaders/sand_stamp.gdshader")
const BED := preload("res://shaders/sand_bed.gdshader")
const GRAINS := preload("res://shaders/sand_grains.gdshader")
const HEAP := 0
const HOLE := 1
const WAVE := 2
const TROUGH := 3
const MAP := Vector2i(512, 384)
const TILE := 64.0
const MANY := 1500                # grains in the air in front, and as many behind
const LEFT := 90                  # shapes that stay, at most

var h                             # giant_hunt.gd
var rng := RandomNumberGenerator.new()
var now: Array = []               # this step's shapes
var kept: Array = []              # {k, p, a, half, up, down, t, life, seed, grow}
var shapes: Array = []            # all of them, as they are now: [kind, p, a, half, up, down, seed, reach]
var node: Node2D                  # the bed
var vp: SubViewport
var paint: Node2D
var mat: ShaderMaterial
var airs: Array = []              # [behind, in front]: MultiMeshInstance2D
var next := [0, 0]
var texel := 3.0
var at := Vector2.ZERO            # the map's corner
var deep := 0.0
var tall := 0.0
var tiles := {}
var on := true                    # nothing to see without a screen

func _init(hunt, low: Node, look: Dictionary, pal: Dictionary, soil := false):
	h = hunt
	rng.seed = 88
	on = DisplayServer.get_name() != "headless"
	vp = SubViewport.new()
	vp.size = MAP
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	low.add_child(vp)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.size = Vector2(MAP)
	vp.add_child(black)
	paint = Node2D.new()
	paint.material = _mat(STAMP)
	if soil:
		paint.material.set_shader_parameter("torn_up", 1.7)
	paint.draw.connect(_paint)
	vp.add_child(paint)
	node = Node2D.new()
	mat = _mat(BED)
	node.material = mat
	node.draw.connect(_draw_bed)
	low.add_child(node)
	var cols := {"sand": Color(str(pal.get("ter_sand", "#d8c193"))), "dark": Color(str(pal.get("ter_dirt", "#9c8259"))), "sun_dir": look.sun_dir, "sun_col": look.sun_col, "amb": look.amb_col}
	if soil:                                          # a plain: torn earth under the grass
		cols.sand = Color(str(pal.get("ter_dirt", "#7a5a3c"))).lerp(Color("#6b5a48"), 0.35).darkened(0.12)
		cols.dark = Color(str(pal.get("ter_dirt2", "#553c28"))).lerp(Color("#3a2f28"), 0.4)
	for i in range(2):
		var mi := MultiMeshInstance2D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_colors = true
		mm.use_custom_data = true
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		mm.mesh = q
		mm.instance_count = MANY
		for k in range(MANY):
			mm.set_instance_transform_2d(k, Transform2D.IDENTITY)
			mm.set_instance_color(k, Color(0, 0, 0, 0))
			mm.set_instance_custom_data(k, Color(0, 0, 0, 0))
		mm.custom_aabb = AABB(Vector3(-1e5, -1e5, -1), Vector3(2e5, 2e5, 2))
		mi.multimesh = mm
		mi.material = _mat(GRAINS)
		for c in cols:
			mi.material.set_shader_parameter(c, cols[c])
		airs.append(mi)
	for c in cols:
		mat.set_shader_parameter(c, cols[c])
	mat.set_shader_parameter("map", vp.get_texture())
	low.add_child(airs[0])

func _mat(s: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	return m

# ------------------------------------------------------------------ shapes

func live(kind: int, p: Vector2, half: Vector2, up: float, down := 0.0, a := 0.0, sd := 0.37):
	now.append([kind, p, a, half, up, down, sd, maxf(half.x, half.y)])

## half may grow: to `grow` times itself over its life. up and down settle.
func leave(kind: int, p: Vector2, half: Vector2, up: float, down: float, life: float, a := 0.0, grow := 1.0):
	if kind == HOLE or kind == TROUGH:                # over one just like it: that one starts again
		for x in kept:
			if x.k == kind and x.half.x > half.x * 0.7 and (x.p as Vector2).distance_to(p) < half.x * 0.62 and absf(angle_difference(float(x.a) * 2.0, a * 2.0)) < 1.4:
				x.up = maxf(up, float(x.up) * (1.0 - float(x.t) / float(x.life)))
				x.down = maxf(down, float(x.down) * (1.0 - float(x.t) / float(x.life)))
				if float(x.t) > 1.0:
					h.trod(kind, p, half, a, up, grow)
				x.t = 0.0
				x.life = life
				return
	h.trod(kind, p, half, a, up, grow)
	if kept.size() >= LEFT:
		kept.pop_front()
	kept.append({"k": kind, "p": p, "a": a, "half": half, "up": up, "down": down, "t": 0.0, "life": life, "seed": rng.randf(), "grow": grow})

func begin():
	now = []

func step(dt: float):
	for x in kept:
		x.t = float(x.t) + dt
	kept = kept.filter(func(x): return float(x.t) < float(x.life))
	shapes = now.duplicate()
	for x in kept:
		var u: float = float(x.t) / float(x.life)
		var half: Vector2 = x.half
		var k := 1.0 - smoothstep(0.15, 1.0, u)
		if int(x.k) == WAVE:
			half *= lerpf(1.0, float(x.grow), 1.0 - (1.0 - u) * (1.0 - u))
			k = (1.0 - u) * (1.0 - u) * smoothstep(0.0, 0.08, u)
		else:                                         # the hole fills first, the heap outlasts it
			half *= lerpf(1.0, float(x.grow), u)
		shapes.append([int(x.k), x.p, float(x.a), half, float(x.up) * k, float(x.down) * pow(1.0 - u, 1.7) if int(x.k) != WAVE else float(x.down) * k, float(x.seed), maxf(half.x, half.y)])
	deep = 0.0
	tall = 2.0
	for s in shapes:
		deep = maxf(deep, s[5])
		tall = maxf(tall, s[4])

## How far the sand at p stands over where it lay (the pit is not in this).
func height(p: Vector2) -> float:
	var z := 0.0
	for s in shapes:
		var d: Vector2 = p - s[1]
		var reach: float = s[7]
		if absf(d.x) > reach or absf(d.y) > reach:
			continue
		if s[2] != 0.0:
			d = d.rotated(-float(s[2]))
		var u: Vector2 = d / s[3]
		var r := u.length()
		if r >= 1.0 and s[0] != TROUGH:
			continue
		match int(s[0]):
			HEAP:
				z += float(s[4]) * (1.0 - r * r) * (1.0 - r * r)
			HOLE:
				var b := smoothstep(0.52, 0.0, r)
				z += float(s[4]) * exp(-pow((r - 0.55) / (0.2 if r > 0.55 else 0.10), 2.0)) - float(s[5]) * b
			WAVE:
				z += float(s[4]) * exp(-pow((r - 0.86) / 0.075, 2.0))
			TROUGH:
				if absf(u.x) < 1.0 and absf(u.y) < 1.0:
					var e := smoothstep(1.0, 0.55, absf(u.x))
					z += e * (float(s[4]) * exp(-pow((absf(u.y) - 0.62) / 0.17, 2.0)) - float(s[5]) * smoothstep(0.62, 0.1, absf(u.y)))
	return z

# ------------------------------------------------------------ in the air

func _throw(front: bool, p: Vector2, z: float, v: Vector2, vz: float, life: float, size: float, tone: float, wait := 0.0):
	if not on:
		return
	var i := 1 if front else 0
	var mm: MultiMesh = airs[i].multimesh
	var k: int = next[i]
	next[i] = (k + 1) % MANY
	mm.set_instance_transform_2d(k, Transform2D(0.0, p))
	mm.set_instance_color(k, Color(z, life, size, tone))
	mm.set_instance_custom_data(k, Color(v.x, v.y, vz, fposmod(h.sc.t + wait, 64.0)))

func grain(front: bool, p: Vector2, z: float, v: Vector2, vz: float, life := 1.4):
	var big := rng.randf()
	_throw(front, p, z, v, vz, life * rng.randf_range(0.8, 1.2), 1.7 + 3.6 * big * big * big, rng.randf() * 0.9)

func puff(front: bool, p: Vector2, z: float, size: float, v := Vector2.ZERO, vz := 10.0, life := 1.2, wait := 0.0):
	_throw(front, p, z, v, vz, life * rng.randf_range(0.8, 1.25), size * rng.randf_range(0.8, 1.2), 2.0 + rng.randf(), wait)

## Sand flung up all round something that breaks through: a wall of it that
## leans outwards, torn into tongues, dust rolling away along the ground.
func crown(p: Vector2, r: float, force := 1.0, dir := Vector2.ZERO, dusty := 1.0):
	var tongues: Array = []
	for i in range(9):
		tongues.append([rng.randf() * TAU, rng.randf_range(0.65, 1.25)])
	for i in range(int(330 * force)):
		var tg: Array = tongues[rng.randi() % tongues.size()]
		var a: float = float(tg[0]) + rng.randfn(0.0, 0.26)
		var d := Vector2.from_angle(a)
		var k: float = float(tg[1]) * rng.randf_range(0.25, 1.0) * force
		grain(d.y > 0.0, p + d * r * rng.randf_range(0.75, 1.05), 2.0, d * lerpf(105.0, 45.0, k) * rng.randf_range(0.7, 1.2) + dir * 40.0 * k, 270.0 * k, 2.0)
	for i in range(int(16 * force * dusty)):
		var d := Vector2.from_angle(rng.randf() * TAU)
		puff(d.y > 0.0, p + d * r * 0.9, rng.randf_range(4.0, 14.0), rng.randf_range(46.0, 84.0) * sqrt(force), d * rng.randf_range(70.0, 190.0) * force + dir * 40.0, rng.randf_range(10.0, 60.0) * force, 1.7)
	for i in range(int(8 * force * dusty)):
		var d := Vector2.from_angle(rng.randf() * TAU)
		puff(d.y > 0.0, p + d * r * 0.6, 10.0, rng.randf_range(40.0, 66.0) * sqrt(force), d * rng.randf_range(20.0, 60.0), rng.randf_range(150.0, 330.0) * force, 1.3)

## A long blow into the sand: it goes up along both sides.
func splash(a: Vector2, b: Vector2, r: float, force := 1.0):
	var d := (b - a).normalized()
	var side := d.orthogonal()
	var l := a.distance_to(b)
	for i in range(int(l * 1.1 * force)):
		var s := 1.0 if rng.randf() < 0.5 else -1.0
		var q := a.lerp(b, rng.randf()) + side * s * r
		grain((side * s).y > 0.0, q, 1.0, side * s * rng.randf_range(30.0, 130.0) * force + d * rng.randf_range(-20.0, 40.0), rng.randf_range(30.0, 210.0) * force, 1.7)
	for i in range(int(l / 16.0)):
		var s := 1.0 if i % 2 else -1.0
		puff((side * s).y > 0.0, a.lerp(b, rng.randf()) + side * s * r * 0.9, rng.randf_range(3.0, 10.0), rng.randf_range(44.0, 76.0) * sqrt(force), side * s * rng.randf_range(60.0, 170.0) * force, rng.randf_range(8.0, 46.0), 1.6)

# ----------------------------------------------------------------- drawing

func place(view: Rect2, scale: Vector2, vt: float, lift: float, pit: Dictionary):
	if not on:
		return
	var front: Node = airs[1]
	if front.get_parent() == null:                    # over the models, under the marks
		var w: Node = h.sc.world
		w.add_child(front)
		w.move_child(front, h.sc.fx_node.get_index())
	for mi in airs:
		mi.material.set_shader_parameter("t", fposmod(h.sc.t, 64.0))
		mi.material.set_shader_parameter("view_tan", vt)
		mi.material.set_shader_parameter("lift", lift)
	node.position = Vector2(0, -lift * vt)
	var big: Rect2 = view.grow_individual(40.0, 40.0, 40.0, 110.0)
	big.position.y += lift * vt
	texel = maxf(3.0, ceilf(maxf(big.size.x / MAP.x, big.size.y / MAP.y) * 2.0) * 0.5)
	at = (big.position / texel).floor() * texel
	# only where something is: a tile a piece
	tiles = {}
	var bottom: float = deep + (float(pit.d) + 8.0 if pit.d > 0.5 else 0.0)
	var seen := Rect2(view.position + Vector2(0, lift * vt), view.size)
	var areas: Array = shapes.map(func(s): return Rect2(s[1] - Vector2(s[7], s[7]), Vector2(s[7], s[7]) * 2.0))
	if pit.d > 0.5:
		areas.append(Rect2(pit.p - Vector2(1.2, 1.2) * float(pit.r), Vector2(2.4, 2.4) * float(pit.r)))
	for a in areas:
		var r: Rect2 = (a as Rect2).grow_individual(2.0, tall * vt + 4.0, 2.0, 2.0).intersection(seen)
		if not r.has_area():
			continue
		for x in range(floori(r.position.x / TILE), floori(r.end.x / TILE) + 1):
			for y in range(floori(r.position.y / TILE), floori(r.end.y / TILE) + 1):
				tiles[Vector2i(x, y)] = true
	node.visible = not tiles.is_empty()
	if not node.visible:
		return
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	paint.queue_redraw()
	node.queue_redraw()
	var size: Vector2 = h.sc.get_viewport_rect().size
	mat.set_shader_parameter("map_at", at)
	mat.set_shader_parameter("map_size", Vector2(MAP) * texel)
	mat.set_shader_parameter("to_uv", scale / size)
	mat.set_shader_parameter("top", minf(64.0, tall * 1.6 + 6.0))
	mat.set_shader_parameter("bottom", bottom * 1.1 + 6.0)
	mat.set_shader_parameter("view_tan", vt)
	mat.set_shader_parameter("t", h.sc.t)
	mat.set_shader_parameter("pit_at", pit.p)
	mat.set_shader_parameter("pit_r", float(pit.r))
	mat.set_shader_parameter("pit_d", float(pit.d))
	mat.set_shader_parameter("spin", 1.0 if float(pit.pull) > 0.0 else 0.35)

func _paint():
	var white: Texture2D = _white()
	for s in shapes:
		var half: Vector2 = s[3] / texel
		paint.draw_set_transform((s[1] - at) / texel, float(s[2]), Vector2.ONE)
		paint.draw_texture_rect(white, Rect2(-half, half * 2.0), false, Color(float(s[0]) / 8.0, clampf(float(s[4]) / 64.0, 0.0, 1.0), clampf(float(s[5]) / 128.0, 0.0, 1.0), float(s[6])))

static var _w: ImageTexture
static func _white() -> Texture2D:
	if _w == null:
		var im := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		_w = ImageTexture.create_from_image(im)
	return _w

func _draw_bed():
	for x in tiles:
		node.draw_rect(Rect2(Vector2(x) * TILE, Vector2(TILE, TILE)), Color.WHITE)
