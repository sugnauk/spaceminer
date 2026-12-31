extends Control
## A place in space seen from anywhere: the station, base or giant ship that
## the space layer draws from overhead, with the same models standing in the
## same spots, in true perspective and with the planet under it. What stands
## there is asked of the game itself every frame (fill), so gates, trams,
## cranes and other ships move as they do in space, and none of it is new art
## or new graphics memory: the models are the ones already loaded.
##
##   var view := PlaceView.new(g)
##   view.fill = func(v): g.exchange.draw_voxel(v, wi)     # v: art/place_record.gd
##   view.look(eye, fwd, upv)            # x east, y up, z south: the game's (x, y) at height h is (x, h, y)
##
## Drawn `lines` high and laid over the screen; fewer when frames come late.

const Record := preload("res://src/art/place_record.gd")
const Packed := preload("res://src/art/packed_tex.gd")
const Voxel := preload("res://src/art/voxel.gd")
const RenderScale := preload("res://src/core/render_scale.gd")
const VOLUME := preload("res://shaders/place_volume.gdshader")
const SKY := preload("res://shaders/place_sky.gdshader")
const GLOW := preload("res://shaders/place_glow.gdshader")
const PLANET := preload("res://shaders/planet_fly.gdshader")
const FOV := 0.6                 # tan of half the view's height
const LAMPS := 8                 # a model is lit by its nearest few
const SKY_K := 0.6               # the sky's picture: a share of the lines
const GLOWS := 220

var g
var rec
var fill: Callable
var glows: Array = []            # [Vector3, size, Color] of this frame, for whoever uses this
var vp: SubViewport
var pic: TextureRect
var sky_vp: SubViewport
var sky: ColorRect
var cam: Camera3D
var world: Node3D
var pool: Array = []
var mm: MultiMesh
var lines := 540.0
var late := 0.0
var eye := Vector3.ZERO
var fwd := Vector3.FORWARD
var rgt := Vector3.RIGHT
var upv := Vector3.UP
var sun := Vector3(-0.55, 0.58, -0.6).normalized()
var planet_up := Vector3(0, 0, 1)
var planet_east := Vector3(1, 0, 0)
var high := 0.16                 # how far over the planet, in its radii
var dark := 0.0
var turn_n := 0
static var _box: ArrayMesh

func _init(game):
	g = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines = 450.0 if RenderScale.phone() else (540.0 if OS.has_feature("web") else 720.0)
	rec = Record.new(null)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vp.positional_shadow_atlas_size = 0
	add_child(vp)
	sky_vp = SubViewport.new()
	sky_vp.disable_3d = true
	sky_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.add_child(sky_vp)
	sky = ColorRect.new()
	sky.material = ShaderMaterial.new()
	sky.material.shader = PLANET
	sky_vp.add_child(sky)
	world = Node3D.new()
	vp.add_child(world)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.fov = rad_to_deg(atan(FOV)) * 2.0
	cam.near = 2.0
	cam.far = 12000.0
	world.add_child(cam)
	var back := MeshInstance3D.new()
	back.mesh = QuadMesh.new()
	back.material_override = ShaderMaterial.new()
	back.material_override.shader = SKY
	back.material_override.set_shader_parameter("sky", sky_vp.get_texture())
	back.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	world.add_child(back)
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = GLOWS
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = ShaderMaterial.new()
	mi.material_override.shader = GLOW
	mi.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	world.add_child(mi)
	pic = TextureRect.new()
	pic.texture = vp.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)

func _notification(what: int):
	if what == NOTIFICATION_PREDELETE and is_instance_valid(rec):
		rec.free()

## The planet below, as it was baked for the globe (galaxy/planet_hd.gd), and
## the spot on it you are over.
func over_planet(hd, up: Vector3, east: Vector3, airless := false):
	planet_up = up.normalized()
	planet_east = (east - planet_up * east.dot(planet_up)).normalized()
	var m: ShaderMaterial = sky.material
	for k in ["surf", "nrm", "misc", "hmax", "detail_tex", "grain_tex", "fine_tex", "F", "G", "hi", "cloud", "cloud_amt"]:
		m.set_shader_parameter(k, hd.material.get_shader_parameter(k))
	m.set_shader_parameter("site_up", planet_up)
	m.set_shader_parameter("site_east", planet_east)
	m.set_shader_parameter("plan_steps", 0)             # no town of its own
	m.set_shader_parameter("cloud_steps", 26)
	m.set_shader_parameter("fov_k", FOV)
	var rim: Color = hd.material.get_shader_parameter("rim")
	m.set_shader_parameter("haze", rim.lerp(Color(0.55, 0.72, 0.95), 0.45))
	m.set_shader_parameter("dusk", Color(1.0, 0.62, 0.38).lerp(rim, 0.12))
	m.set_shader_parameter("air", 0.0 if airless else clampf(float(hd.material.get_shader_parameter("atmo")), 0.5, 1.0))

func _out(v: Vector3) -> Vector3:
	# the place's (east, up, south) in the planet's space, whose y runs down the page
	return planet_east * v.x + planet_up * v.y + planet_up.cross(planet_east) * v.z

func look(at: Vector3, ahead: Vector3, top: Vector3):
	eye = at
	fwd = ahead.normalized()
	rgt = fwd.cross(top).normalized()
	upv = rgt.cross(fwd)
	cam.transform = Transform3D(Basis(rgt, upv, -fwd), eye)
	_fit()
	var m: ShaderMaterial = sky.material
	m.set_shader_parameter("cam", planet_up * (1.0 + high))
	m.set_shader_parameter("fwd", _out(fwd))
	m.set_shader_parameter("rgt", _out(rgt))
	m.set_shader_parameter("upv", _out(upv))
	m.set_shader_parameter("sun", _out(sun))
	_stand()

func _fit():
	var px := Vector2i(maxi(16, roundi(lines * size.x / maxf(size.y, 1.0))), maxi(16, roundi(lines)))
	if vp.size != px:
		vp.size = px
		var s := Vector2i(Vector2(px) * SKY_K)
		sky_vp.size = s
		sky.size = Vector2(s)
		sky.material.set_shader_parameter("px_size", Vector2(s))
	pic.size = size

func pace(dt: float):
	late = lerpf(late, 1.0 if dt > 1.0 / 26.0 else 0.0, 0.08)
	if late > 0.6 and lines > 240.0:
		lines = maxf(240.0, lines * 0.82)
		late = 0.0

static func box() -> ArrayMesh:
	if _box == null:
		var b := BoxMesh.new()
		b.size = Vector3.ONE
		var a := b.get_mesh_arrays()
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in vs.size():
			vs[i] += Vector3.ONE * 0.5
		a[Mesh.ARRAY_VERTEX] = vs
		_box = ArrayMesh.new()
		_box.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return _box

func _body(i: int) -> Dictionary:
	while pool.size() <= i:
		var n := MeshInstance3D.new()
		n.mesh = box()
		var m := ShaderMaterial.new()
		m.shader = VOLUME
		m.set_shader_parameter("palette", load(Voxel.DIR + "palette.png"))
		m.set_shader_parameter("coats", load(Voxel.DIR + "coats.png"))
		m.set_shader_parameter("tints", rec.tints_tex)
		m.set_shader_parameter("sun", sun)
		n.material_override = m
		world.add_child(n)
		pool.append({"n": n, "m": m, "tex": null, "li": -1, "lit": -99, "size": Vector3.ZERO})
	return pool[i]

## What the game puts there now, each model a box of its own.
func _stand():
	turn_n += 1
	rec.begin()
	if fill.is_valid():
		fill.call(rec)
	var used := 0
	var blinks: Array = []
	for i in rec.queue.size():
		var q: Array = rec.queue[i]
		var wide := float(q[7])
		var tint: Color = q[5]
		if wide <= 0.0 or tint.r8 >= 192:              # flat pictures, energy
			continue
		var tex: Texture2D = q[1]
		var sz := Vector3(wide, float(q[6]), Packed.height(tex))        # along, up, across
		var unit: float = Voxel.VOXEL * float(q[4])
		var p := Vector3(q[2].x, float(q[9]), q[2].y)
		var reach := sz.length() * 0.5 * unit
		var off := p + Vector3(0, sz.y * unit * 0.5, 0) - eye
		if off.dot(fwd) < -reach:
			continue                                    # behind you
		if reach * 2.0 < off.length() * FOV * 2.0 / lines * 1.5:
			continue                                    # a speck
		var b := _body(used)
		used += 1
		var n: MeshInstance3D = b.n
		var turned: float = float(q[3]) + (PI if str(rec.names[i]).begins_with("vx_xs_sign_") and eye.z < p.z else 0.0)      # a station's name reads from both sides
		var ca := cos(turned) * unit
		var sa := sin(turned) * unit
		var way := Basis(Vector3(ca, 0, sa), Vector3(0, unit, 0), Vector3(-sa, 0, ca))
		n.transform = Transform3D(way, p - way * Vector3(sz.x * 0.5, 0, sz.z * 0.5))
		n.visible = true
		var m: ShaderMaterial = b.m
		if b.tex != tex:
			b.tex = tex
			b.lit = -99
			var packed: bool = "file" in tex
			var d := int(sz.y)
			var n4 := 4 + d
			m.set_shader_parameter("atlas", tex)
			m.set_shader_parameter("size", Vector3i(int(sz.x), int(sz.z), d))
			m.set_shader_parameter("cols", (n4 if tex.get_height() == int(sz.z) else (n4 + 1) / 2) if packed else 1 + d)
			m.set_shader_parameter("first", 4 if packed else 1)
			n.custom_aabb = AABB(Vector3.ZERO, sz)
		if b.li != tint.r8:
			b.li = tint.r8
			m.set_shader_parameter("li", tint.r8 % 64)
		m.set_shader_parameter("eye", eye)
		m.set_shader_parameter("pa", 2.0 * FOV / lines)
		m.set_shader_parameter("dark", dark)
		if turn_n - int(b.lit) > 20 + used % 10:
			b.lit = turn_n
			_light(m, p + Vector3(0, sz.y * unit * 0.5, 0), reach)
		var s = rec.sprites.get(rec.names[i])
		if s != null and s.get("anchors") is Dictionary:
			var kf: float = float(q[4]) / float(s.get("fine", 1.0)) / unit
			for a in s.anchors.get("blink", []):
				blinks.append(n.transform * (Vector3(float(a[0]) * kf + sz.x * 0.5, float(a[2]) * kf, float(a[1]) * kf + sz.z * 0.5)))
	for i in range(used, pool.size()):
		pool[i].n.visible = false
	_glow(blinks)

func _light(m: ShaderMaterial, mid: Vector3, reach: float):
	var near: Array = []
	for l in rec.lights:
		var p := Vector3(l[0].x, float(l[1]), l[0].y)
		var d: float = p.distance_to(mid) - reach
		if d < float(l[2]):
			near.append([d / float(l[2]) - float(l[4]) * 0.2, p, l])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var at := PackedVector4Array()
	var col := PackedVector4Array()
	for i in LAMPS:
		if i < near.size():
			var l: Array = near[i][2]
			var c: Color = l[3]
			at.append(Vector4(near[i][1].x, near[i][1].y, near[i][1].z, float(l[2])))
			col.append(Vector4(c.r, c.g, c.b, 0.0) * float(l[4]) * 2.2)
		else:
			at.append(Vector4(0, 0, 0, 1))
			col.append(Vector4.ZERO)
	m.set_shader_parameter("lamp_at", at)
	m.set_shader_parameter("lamp_col", col)
	m.set_shader_parameter("lamps", mini(near.size(), LAMPS))

func _glow(blinks: Array):
	var all := glows.duplicate()
	var t: float = float(g.time) if g != null else 0.0
	for i in blinks.size():
		var f := fmod(t + i * 0.43, 2.4)
		if f < 0.5:
			all.append([blinks[i], 16.0, Color(1.0, 0.36, 0.26, 0.9 * sin(f / 0.5 * PI))])
	var n := mini(all.size(), GLOWS)
	for i in n:
		var a: Array = all[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(a[1])), a[0]))
		mm.set_instance_color(i, a[2])
	mm.visible_instance_count = n

## Where a point of the place is on the screen, in shares of it.
func spot(p: Vector3) -> Vector2:
	var d := p - eye
	var z := maxf(d.dot(fwd), 0.1)
	var k := size.y / maxf(size.x, 1.0)
	return Vector2(0.5 + d.dot(rgt) / z / FOV * 0.5 * k, 0.5 - d.dot(upv) / z / FOV * 0.5)
