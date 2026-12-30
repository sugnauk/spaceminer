extends Control
## A ship seen from any side, flying: its hull with your paint and marks, the
## engines burning, and the fire of coming into air (shaders/entry_fire.gdshader).
## Anything with a camera that isn't overhead can use it: give it the camera's
## axes and the ship's, in any one right-handed space.
##
##   var view := ShipView.new()
##   view.model = "vx_ship_harrow"
##   view.at = Vector2(0.5, 0.58)  ;  view.long = 0.46      # shares of the screen
##   view.pose(rgt, upv, fwd, nose, top, sun)

const Voxel := preload("res://src/art/voxel.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const FREE := preload("res://shaders/voxel_free.gdshader")
const FIRE := preload("res://shaders/entry_fire.gdshader")
const EYE := 3.2                    # how far off you are, in ship lengths

var vox                             # looks models up and holds the paint
var model := ""
var coat := 0                        # the tint slot its paint is in (core/refit.gd paint_into(view.vox, slot, ...))
var at := Vector2(0.5, 0.58)        # its middle, shares of the screen
var long := 0.46                    # its length, a share of the screen's height
var burn := 0.0                     # engines, 0..1.5
var heat := 0.0                     # fire, 0..1
var key := Color("#fff0dc")
var fill := Color("#5a7290")
var rim := Color("#7ab4e6")
var clock := 0.0
var cubes := {}                     # name -> Cube
var fires: Array = []
var glow: Node2D
var _way := Basis.IDENTITY
var _k := 1.0
var _eye := 400.0
var _ln := 100.0
var _wide := 60.0
var _pv := Vector3.ZERO

class Cube extends Node2D:
	var half := 10.0
	func _draw():
		draw_rect(Rect2(-half, -half, half * 2.0, half * 2.0), Color.WHITE)

func _init():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vox = Voxel.new(null)
	for i in 2:                       # behind the hull, and a thinner one over it
		var f := ColorRect.new()
		f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.material = ShaderMaterial.new()
		f.material.shader = FIRE
		f.visible = false
		f.z_index = i * 5
		add_child(f)
		fires.append(f)
	glow = Node2D.new()
	glow.material = CanvasItemMaterial.new()
	glow.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.z_index = 6
	glow.draw.connect(_draw_glow)
	add_child(glow)

func _notification(what: int):
	if what == NOTIFICATION_PREDELETE and is_instance_valid(vox):
		vox.free()

func _cube(nm: String) -> Cube:
	if not cubes.has(nm):
		var c := Cube.new()
		var m := ShaderMaterial.new()
		m.shader = FREE
		m.set_shader_parameter("palette", load(Voxel.DIR + "palette.png"))
		m.set_shader_parameter("coats", load(Voxel.DIR + "coats.png"))
		c.material = m
		add_child(c)
		cubes[nm] = c
	return cubes[nm]

## The camera's right, up and forward, the ship's nose and top, and the way to
## the sun.
func pose(rgt: Vector3, upv: Vector3, fwd: Vector3, nose: Vector3, top: Vector3, sun: Vector3):
	var see := func(a: Vector3) -> Vector3: return Vector3(a.dot(rgt), a.dot(upv), -a.dot(fwd))
	top = (top - nose * top.dot(nose)).normalized()
	_way = Basis(see.call(nose), see.call(nose.cross(top)), see.call(top))
	var body := volume(model)
	if body.is_empty() or size.y < 2.0:
		return
	var big := Vector3(body.size) * float(body.unit)
	_ln = big.x
	_wide = big.y
	_eye = _ln * EYE
	_k = long * size.y / _ln
	_pv = Vector3(0, 0, big.z * 0.45)
	var sl: Vector3 = see.call(sun)
	var parts: Array = [["hull", model, Vector3.ZERO, 1.0, _pv]]
	if burn > 0.03:
		var pf := "vx_fx_plume_%d" % (int(clock * 14.0) % 4)
		var pl := volume(pf)
		if not pl.is_empty():
			var i := 0
			for e in Gear.spec(vox, model).engines:
				var ps: float = clampf(float(e[3]) / 5.0, 0.3, 1.1) * (0.2 + 0.75 * minf(burn, 1.4))
				var pb := Vector3(pl.size) * float(pl.unit)
				parts.append(["jet%d" % i, pf, Vector3(float(e[0]) - pb.x * 0.5 * ps, e[1], float(e[2]) - _pv.z), ps, Vector3(0, 0, pb.z * 0.5)])
				i += 1
	parts.sort_custom(func(a, b): return (_way * (a[2] as Vector3)).z < (_way * (b[2] as Vector3)).z)
	var seen := {}
	var z := 1
	for p in parts:
		var c := _cube(p[0])
		seen[p[0]] = true
		c.visible = true
		c.z_index = z
		z = mini(z + 1, 4)
		move_child(c, -1)
		_put(c, volume(p[1]), _way * (p[2] as Vector3), p[4], float(p[3]), sl, p[0] == "hull")
	for k in cubes:
		if not seen.has(k):
			cubes[k].visible = false
	move_child(glow, -1)
	_burn_air()
	glow.queue_redraw()

func spot(p: Vector3) -> Vector2:
	return at * size + Stage3D.seen(_way * p, _eye) * _k

var _vols := {}
func volume(nm: String) -> Dictionary:
	if _vols.has(nm):
		return _vols[nm]
	var s = vox.sprite(nm)
	var out := {}
	if s != null and s.get("volume_atlas", false):
		var packed: bool = "file" in s.tex
		var n := 4 + int(s.depth)
		out = {"tex": s.tex, "size": Vector3i(int(s.w), int(s.h), int(s.depth)), "unit": Voxel.VOXEL * float(s.get("fine", 1.0)),
			"cols": (n if s.tex.get_height() == int(s.h) else (n + 1) / 2) if packed else 1 + int(s.depth), "first": 4 if packed else 1}
	_vols[nm] = out
	return out

func _put(c: Cube, v: Dictionary, q: Vector3, pivot: Vector3, k: float, sl: Vector3, hull: bool):
	var n := Vector3(v.size)
	var mid := Vector3(n.x * 0.5, n.y * 0.5, 0.0) + pivot / float(v.unit)
	k *= _k * _eye / maxf(_eye - q.z, 1.0)
	var r := 0.0
	for a in 8:
		var s := Stage3D.seen(_way * (Vector3(n.x * (a & 1), n.y * ((a >> 1) & 1), n.z * ((a >> 2) & 1)) - mid) * float(v.unit), _eye).abs() * k
		r = maxf(r, maxf(s.x, s.y))
	r = ceilf(r) + 2.0
	if absf(c.half - r) > 0.5:
		c.half = r
		c.queue_redraw()
	c.position = at * size + Stage3D.seen(q, _eye) * _k
	var m: ShaderMaterial = c.material
	var set_ := {"tints": vox.tints_tex, "atlas": v.tex, "size": v.size, "cols": v.cols, "first": v.first, "way": _way, "mid": mid, "px": k * float(v.unit), "eye": _eye / float(v.unit),
		"key_dir": sl, "key_col": Vector3(key.r, key.g, key.b) * 1.5,
		"fill_col": Vector3(fill.r, fill.g, fill.b) * 1.15 + Vector3(0.4, 0.15, 0.04) * heat}
	var rc := rim.lerp(Color(1.6, 0.7, 0.2), heat)
	set_.rim_col = Vector3(rc.r, rc.g, rc.b)
	set_.rim_dir = _way.x if heat > 0.05 else Vector3(-sl.x, 0.3, -0.6)
	if hull:
		set_.li = coat
	for u in set_:
		m.set_shader_parameter(u, set_[u])

func _burn_air():
	var front := spot(Vector3(_ln * 0.72, 0, 0))
	var back := spot(Vector3(-_ln * 1.9, 0, 0))
	var ax := front - back
	for i in 2:
		var f: ColorRect = fires[i]
		f.visible = heat > 0.02
		if not f.visible:
			continue
		var h := maxf(_wide, _ln * 0.4) * _k * 3.6
		f.size = Vector2(ax.length() / 0.93, h)
		f.pivot_offset = Vector2(0, h * 0.5)
		f.position = back - Vector2(0, h * 0.5)
		f.rotation = ax.angle()
		f.material.set_shader_parameter("hot", heat * (1.0 if i == 0 else 0.55))
		f.material.set_shader_parameter("cell", 4.0 * size.y / 720.0 / f.size.x)
		f.material.set_shader_parameter("seedf", floorf(clock * 12.0) * 0.37)

static var _soft: GradientTexture2D
static func soft() -> GradientTexture2D:
	if _soft == null:
		var gr := Gradient.new()
		gr.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
		_soft = GradientTexture2D.new()
		_soft.gradient = gr
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(1.0, 0.5)
		_soft.width = 128
		_soft.height = 128
	return _soft

func _draw_glow():
	var s := long * size.y
	if heat > 0.02:
		var p := spot(Vector3(_ln * 0.5, 0, 0))
		glow.draw_texture_rect(soft(), Rect2(p - Vector2(s, s) * 0.55, Vector2(s, s) * 1.1), false, Color(1.0, 0.5, 0.2, 0.3 * heat))
	if burn > 0.05:
		var p := spot(Vector3(-_ln * 0.5, 0, 0))
		var r := s * 0.7 * minf(burn, 1.3)
		glow.draw_texture_rect(soft(), Rect2(p - Vector2(r, r) * 0.5, Vector2(r, r)), false, Color(0.35, 0.65, 1.0, 0.28))
