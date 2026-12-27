extends RefCounted
## The giant stag of the flower meadow, its body: every joint placed live (art/limbs.gd).
## Models: art/voxel/pipeline/giant_stag.py. It is drawn on its own into a picture, which its
## own shader (shaders/stag_light.gdshader) makes see-through and starry as a whole, so that no part
## shows through another; that picture then goes among the rest of the scene. Its light is
## rows of the "stag" colours turned up and down here.
##
## The body's own space: x its front, y its right, z up, in heights of its shoulder.
## Pose (o): at, yaw, gait (how far it has walked, in strides), stride (0 standing .. 1 at
## full gallop), charge (0..1: antlers down), rake (0..1 a forefoot scraping), nod, turn (its
## head to its right, radians), lit (antlers 0..1), spots (0..1), lie (0..1: legs folded under
## it), tilt (its face up, radians), lost (1 or -1: the palm of that antler is gone), up (how far off the
## ground it is), gold {part of WEAK: 0..1, how strongly it shows as something to shoot at}.

const Limbs := preload("res://src/art/limbs.gd")
const Voxel := preload("res://src/art/voxel.gd")
const LOOK := preload("res://shaders/stag_light.gdshader")
const N := "vx_gb_stag_"
const S := 165.0                  # world units to its shoulder
const ROOM := Vector2(620, 520)   # the picture, world units on the screen
const FOOT := Vector2(310, 350)   # where it stands in that
const ARM := 0.27
const CANNON := 0.21
const THIGH := 0.235
const SHANK := 0.325
const HOCK := 0.247
const NECK := 0.56
const BLOCK := 1.5                # one of its blocks, world units
const LEAN := 0.9076              # the antlers lie back this far from its brow (52 degrees)
const PHASE := [0.0, 0.14, 0.52, 0.64]       # when each foot lands at a gallop: fore right, fore left, hind right, hind left
const WALK := [0.0, 0.5, 0.75, 0.25]
## Where each thing to shoot at lies: [the part it is on, where on it, how wide in world units]
const WEAK := {"brow": [["head", Vector3(0.05, 0, 0.0), 34.0], ["horn_in", Vector3(0.12, -0.08, 0.04), 30.0]],
	"ruff": [["neck", Vector3(0.20, 0, -0.03), 46.0], ["trunk_f", Vector3(0.34, 0, 0.72), 42.0]],
	"flank": [["trunk_r", Vector3(-0.42, 0, 0.74), 54.0], ["trunk_m", Vector3(-0.12, 0, 0.76), 46.0]]}
const GROUND := 0.075             # its fetlock over the ground, standing
const COL0 := 192                 # the first of a book's colours in the palette
const GLOW := 20                  # its antlers' rows in the "stag" book, 7; then the spots', 4
const PALE := Color(0.80, 0.78, 1.0)

static var style := 0             # how what to shoot at shows (stag_light.gdshader)
static var roots := {}

var sc
var vox                           # draws the bare model
var bare := SubViewport.new()
var done := SubViewport.new()     # with its light and stars
var sheet := ColorRect.new()
var fit := 0.0                    # pixels of the picture to a world unit: the screen's own, or its blocks blur
var near := 0.0
var still := 9
var pal: Image
var pal_tex: ImageTexture
var book := 0                     # its colours' row in the palette
var shone := Vector2(-1, -1)
var o := {"at": Vector3.ZERO, "yaw": 0.0}
var tips: Array = []              # the ends of its antlers in the world, right and left

func _init(scene, home: Node):
	sc = scene
	for vp in [bare, done]:
		vp.transparent_bg = true
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vox = Voxel.new(null)
	vox.draw_fn = _paint
	bare.add_child(vox)
	done.add_child(bare)
	sheet.material = ShaderMaterial.new()
	sheet.material.shader = LOOK
	sheet.material.set_shader_parameter("beast", bare.get_texture())
	sheet.material.set_shader_parameter("room", ROOM)
	sheet.material.set_shader_parameter("block", BLOCK)
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sheet.material.set_shader_parameter("ground", FOOT.y)
	done.add_child(sheet)
	home.add_child(done)
	var m: ShaderMaterial = vox.material
	m.set_shader_parameter("sun_dir", Vector3(-0.50, 0.30, 0.80))
	m.set_shader_parameter("sun_col", Color(1.0, 0.97, 0.98))
	m.set_shader_parameter("sun_power", 0.85)
	m.set_shader_parameter("amb_col", Color(0.20, 0.20, 0.28))
	m.set_shader_parameter("fill_col", Color(0.36, 0.36, 0.44))
	m.set_shader_parameter("rim_col", Color(0.62, 0.62, 1.0))
	m.set_shader_parameter("bands", 6.0)
	m.set_shader_parameter("grain", 0.10)
	m.set_shader_parameter("grid_k", 0.08)
	var s = vox.sprite(N + "head")
	pal = (load("res://assets/voxel/palette.png") as Texture2D).get_image()
	if s != null and pal != null:
		pal = pal.duplicate()
		book = int(round(s.tex.get_image().get_pixel(0, 0).a * 255.0)) * 2
		pal_tex = ImageTexture.create_from_image(pal)
		m.set_shader_parameter("palette", pal_tex)

## Its light, turned up or down: how strongly each of its rows burns, and how much of its
## own colour is left when it is out.
func _shine(lit: float, spots: float):
	var k := (Vector2(lit, spots) * 40.0).round() / 40.0
	if pal_tex == null or k == shone:
		return
	shone = k
	var from: Image = (load("res://assets/voxel/palette.png") as Texture2D).get_image()
	for i in range(11):
		var x := COL0 + GLOW + i
		var a := from.get_pixel(x, book)
		var e := from.get_pixel(x, book + 1)
		var on: float = k.x if i < 7 else k.y
		var out := Color("#4a4c9c").lerp(Color("#8c88d0"), i / 6.0) if i < 7 else Color("#4354b8").lerp(Color("#8fa2ee"), (i - 7) / 3.0)
		pal.set_pixel(x, book, out.lerp(a, on))
		pal.set_pixel(x, book + 1, Color(e.r * on, e.g, e.b, 1))
	pal_tex.update(pal)

static func axes(yaw: float, pitch := 0.0) -> Basis:
	var x := Vector3(cos(yaw) * cos(pitch), sin(yaw) * cos(pitch), sin(pitch))
	var y := Vector3(-sin(yaw), cos(yaw), 0)
	return Basis(x, y, x.cross(y))

## Where two bones, l and m long, meet between a and b, bent towards out.
static func bend(a: Vector3, b: Vector3, l: float, m: float, out: Vector3) -> Vector3:
	var d := b - a
	var n := clampf(d.length(), absf(l - m) + 0.01, (l + m) * 0.999)
	var x := d.normalized()
	var u := (l * l - m * m + n * n) / (2.0 * n)
	return a + x * u + (out - x * out.dot(x)).normalized() * sqrt(maxf(l * l - u * u, 0.0))

## A bone's axes: z from its lower joint up to its upper one, x to its front.
static func bone(low: Vector3, top: Vector3) -> Basis:
	var z := (top - low).normalized()
	var y := z.cross(Vector3(1, 0, 0)).normalized()
	return Basis(y.cross(z), y, z)

## One foot: how far on it is from where it stands, and how high it is held.
static func step(i: int, gait: float, stride: float) -> Vector2:
	var u := fposmod(gait + lerpf(WALK[i], PHASE[i], smoothstep(0.35, 0.7, stride)), 1.0)
	var down := lerpf(0.62, 0.34, stride)          # this much of the time it is on the ground
	var reach := (0.30 + 0.55 * stride) * minf(1.0, stride * 5.0)
	if u < down:
		return Vector2(reach * (0.5 - u / down), 0.0)
	var v := (u - down) / (1.0 - down)
	return Vector2(reach * (-0.5 + smoothstep(0.0, 1.0, v)), sin(v * PI) * (0.07 + 0.20 * stride) * minf(1.0, stride * 5.0))

## All its joints in the body's own space: [part, where, axes, mirrored] and what else is asked.
static func pose(q: Dictionary) -> Dictionary:
	var stride: float = q.get("stride", 0.0)
	var gait: float = q.get("gait", 0.0)
	var ch: float = q.get("charge", 0.0)
	var rake: float = q.get("rake", 0.0)
	var t: float = q.get("t", 0.0)
	var run := smoothstep(0.35, 0.8, stride)
	var up := run * 0.045 * sin(TAU * (gait + 0.10)) + 0.004 * sin(t * 1.5)
	var tip := -0.10 * ch * (1.0 - run) + run * 0.10 * cos(TAU * (gait + 0.05))      # nose up
	var lie: float = q.get("lie", 0.0)
	var hips := Vector3(-0.40, 0, 0.76 - 0.43 * lie)
	var body := Basis(Vector3(cos(tip), 0, sin(tip)), Vector3(0, 1, 0), Vector3(-sin(tip), 0, cos(tip)))
	var to := func(p: Vector3) -> Vector3: return hips + body * (p - Vector3(-0.40, 0, 0.76)) + Vector3(0, 0, up)
	var all: Array = []
	for k in ["r", "m", "f"]:
		all.append(["trunk_" + k, to.call(Vector3.ZERO), body, 0.0])
	var feet: Array = []
	for i in range(4):
		var g := 1.0 if i % 2 == 0 else -1.0
		var fore := i < 2
		var s := step(i, gait, stride)
		var toe := 0.0
		if fore:
			var el: Vector3 = to.call(Vector3(0.265 + 0.10 * run * (s.x / 0.42), 0.128 * g, 0.565 + 0.02 * absf(s.x)))
			var ft := Vector3(0.285 + 0.02 * g + s.x + 0.09 * ch * (1.0 - run), 0.125 * g * (1.0 + 0.25 * ch), GROUND + 0.015 + s.y)
			if g > 0.0 and rake > 0.0:
				var r := 0.5 + 0.5 * sin(t * 5.0)
				ft = ft.lerp(Vector3(0.36 + 0.13 * r, 0.12 * g, 0.21 + 0.10 * r), rake)
				toe = -0.9 * rake
			toe -= s.y * 4.5
			if lie > 0.0:
				ft = ft.lerp(Vector3(0.20, 0.13 * g, 0.045), lie)
				toe -= 1.5 * lie
			var kn := bend(el, ft, ARM, CANNON, Vector3(1, 0, 0.1))
			if (ft - el).length() > ARM + CANNON:
				ft = el + (ft - el).normalized() * (ARM + CANNON) * 0.999
			all.append(["arm", kn, bone(kn, el), g])
			all.append(["cannon", ft, bone(ft, kn), g])
			all.append(["hoof", ft, axes(0.0, toe), g])
			feet.append(ft)
		else:
			var hip: Vector3 = to.call(Vector3(-0.36, 0.092 * g, 0.76))
			var ft := Vector3(-0.425 - 0.05 * g * (1.0 - run) + s.x, 0.125 * g, GROUND + 0.017 + s.y)
			toe = -s.y * 4.0
			if lie > 0.0:
				ft = ft.lerp(Vector3(-0.20, 0.20 * g, 0.045), lie)
			var st: Vector3 = hip + Vector3(0.125 + 0.16 * s.x, 0.045 * g, -0.195 + 0.05 * absf(s.x) + 0.25 * s.y).normalized() * THIGH
			if (ft - st).length() > (SHANK + HOCK) * 0.985:
				ft = st + (ft - st).normalized() * (SHANK + HOCK) * 0.985
			var hk := bend(st, ft, SHANK, HOCK, Vector3(-1, 0, 0))
			all.append(["thigh", st, bone(st, hip), g])
			all.append(["shank", hk, bone(hk, st), g])
			all.append(["hock", ft, bone(ft, hk), g])
			all.append(["hoof", ft, axes(0.0, toe), g])
			feet.append(ft)
	# neck, head, antlers
	var turn: float = q.get("turn", 0.0)
	var base: Vector3 = to.call(Vector3(0.315, 0, 0.85))
	var nod: float = float(q.get("nod", 0.0)) + 0.05 * run * sin(TAU * gait)
	var rise := lerpf(lerpf(0.955, 0.62, run), 0.40, ch) - nod
	var along := Vector3(cos(rise) * cos(turn * 0.6), cos(rise) * sin(turn * 0.6), sin(rise))
	var poll := base + along * NECK
	all.append(["neck", base, Limbs.aim(along), 0.0])
	var pitch := deg_to_rad(lerpf(-30.0, -36.0, ch)) - nod * 0.6 + float(q.get("tilt", 0.0))
	var hd := axes(turn, pitch)
	all.append(["head", poll, hd, 0.0])
	var root := poll + hd * Vector3(-0.005, 0, 0.035)
	var face := (hd.z * cos(LEAN) - hd.x * sin(LEAN)).normalized()
	var fwd := (hd.x * cos(LEAN) + hd.z * sin(LEAN)).normalized()
	var ends: Array = []
	for g in [1.0, -1.0]:
		var w := Basis(hd.y * g, -face, fwd)
		all.append(["horn_in", root, w, g])
		all.append(["horn_out", root, w, g])
		ends.append(root + w * Vector3(0.80, -0.45, 0.10))
	return {"parts": all, "feet": feet, "ends": ends, "poll": poll}

static func world(q: Dictionary, p: Vector3) -> Vector3:
	return (q.at as Vector3) + axes(float(q.yaw)) * p * S

## How each part lies towards the camera: its middle, along itself.
const MIDS := {"trunk_r": Vector3(-0.42, 0, 0.78), "trunk_m": Vector3(-0.05, 0, 0.78), "trunk_f": Vector3(0.3, 0, 0.78), "neck": Vector3(0.28, 0, -0.04), "head": Vector3(0.12, 0, 0), "horn_in": Vector3(0.25, -0.15, 0.05),
	"horn_out": Vector3(0.75, -0.4, 0.05), "arm": Vector3(0, 0, 0.10), "cannon": Vector3(0, 0, 0.1), "thigh": Vector3(0, 0, 0.10), "shank": Vector3(0, 0, 0.16), "hock": Vector3(0, 0, 0.12), "hoof": Vector3.ZERO}

func _paint(v):
	var j := pose(o)
	var way := axes(float(o.yaw))
	for x in j.parts:
		var n: String = x[0]
		if n == "horn_out" and float(x[3]) == float(o.get("lost", 0.0)):
			continue
		var s = v.sprite(N + n)
		if s == null:
			continue
		if not roots.has(n):
			roots[n] = Vector3(s.root[0], s.root[1], s.root[2])
		var w: Basis = way * (x[2] as Basis)
		var at: Vector3 = way * (x[1] as Vector3) * S
		var m: Vector3 = at + w * (MIDS[n] as Vector3) * S
		var order: float = m.y * v.view_tan + m.z                          # how near the camera
		if n in ["arm", "thigh"]:
			order += (way * Vector3(0, float(x[3]), 0)).y * 60.0 - 14.0      # outside the ribs, or behind them
		v.put_limb(N + n, at, w, roots[n], 1.0, float(o.get("flash", 0.0)), order, 0.0)

## Nobody sees it: its pictures wait.
func rest(on: bool):
	var m := SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS
	if bare.render_target_update_mode != m:
		bare.render_target_update_mode = m
		done.render_target_update_mode = m

## Puts it into the scene. Its feet part the flowers, its light falls on them.
func draw(v):
	o.t = sc.t
	var at: Vector3 = o.at
	var big: Transform2D = sc.get_viewport().get_screen_transform() * v.get_global_transform_with_canvas()
	var k := clampf(big.x.length(), 0.5, 3.0)
	still = still + 1 if absf(k - near) < 0.0005 else 0
	near = k
	if still < 3:                                  # the camera is on its way: not a new picture every frame
		k = snappedf(k, 0.1)
	var cs := 1.0 / sqrt(1.0 + v.view_tan * v.view_tan)
	if k != fit:
		fit = k
		var px := Vector2i(ROOM * fit)
		bare.size = px
		done.size = px
		sheet.size = Vector2(px)
	vox.view_tan = v.view_tan
	vox.scale = Vector2(fit, fit * cs)
	vox.position = FOOT * fit
	vox.queue_redraw()
	var lit: float = o.get("lit", 0.0)
	var spots: float = o.get("spots", 1.0)
	_shine(lit, spots)
	var j := pose(o)
	var way := axes(float(o.yaw))
	var tall: float = v.view_tan * cs
	var mt: ShaderMaterial = sheet.material
	var mid := way * Vector3(0, 0, 0.75) * S
	mt.set_shader_parameter("mid", FOOT + Vector2(mid.x, mid.y * cs - mid.z * tall))
	mt.set_shader_parameter("t", sc.t)
	var weak := PackedVector4Array()
	var gold: Dictionary = o.get("gold", {})
	for key in gold:
		for spot in WEAK[key]:
			for x in j.parts:
				if x[0] == spot[0] and weak.size() < 8:
					var w: Vector3 = way * ((x[1] as Vector3) + (x[2] as Basis) * (spot[1] as Vector3)) * S
					weak.append(Vector4(FOOT.x + w.x, FOOT.y + w.y * cs - w.z * tall, spot[2], float(gold[key])))
	mt.set_shader_parameter("weak", weak)
	mt.set_shader_parameter("weak_n", weak.size())
	mt.set_shader_parameter("style", style)
	mt.set_shader_parameter("lit", lit)
	mt.set_shader_parameter("dark", 1.0 - maxf(lit, spots))
	var r := Rect2(at.x - FOOT.x, at.y - at.z * v.view_tan - FOOT.y / cs, ROOM.x, ROOM.y / cs)
	v.put_picture(done.get_texture(), r, Rect2(Vector2.ZERO, Vector2(done.size)), at.y + 6.0, sc.player.p.y < at.y)
	if sc.meadow != null:
		for x in [-0.36, 0.22]:                       # its shade, longer than it is wide
			var under := world(o, Vector3(x, 0, 0))
			sc.meadow.shades.append([Vector2(under.x, under.y - 4.0), 125.0, 0.42 * (1.0 - 0.5 * clampf(float(o.get("up", 0.0)) / 90.0, 0.0, 1.0))])
		for i in range(4):
			var f: Vector3 = j.feet[i]
			if f.z < 0.16 and float(o.get("up", 0.0)) < 8.0:
				var p := world(o, f)
				sc.meadow.tread("stag%d" % i, Vector2(p.x, p.y), 21.0, p.y < at.y - 4.0)
	v.add_light(Vector2(at.x, at.y), 60.0, 210.0, Color(0.50, 0.56, 1.0), 0.14 + 0.22 * spots)
	tips = []
	for i in range(2):
		var p := world(o, j.ends[i])
		tips.append(p)
		if float(o.get("lost", 0.0)) == (1.0 if i == 0 else -1.0):
			continue
		if lit > 0.02:
			v.add_light(Vector2(p.x, p.y), p.z * 0.6, 250.0, PALE, 0.62 * lit)
