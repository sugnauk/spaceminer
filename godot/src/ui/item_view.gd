extends Control
## A voxel model turning slowly in a menu, on a ring of light: what the
## crafting bench is about to make (win_crafting.gd). Drag to turn it.
## live false: one still picture, for cards.

const Voxel := preload("res://src/art/voxel.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const TILT := 1.15               # how far the camera leans over the model
const PIECES := {"helmet": [27.0, 18.0], "torso": [18.0, 22.0], "legs": [7.0, 17.0], "pack": [18.0, 17.0]}      # one piece of armour: its middle height and size, world units
const RING := Color(0.31, 0.82, 0.92)

var g
var vp: SubViewport
var vox
var model := ""
var suit := {}                   # armour instead of a model: {slot: set}
var live := true
var turn := -0.45
var dragging := false
var zoom := 1.0                  # closer than it would fit by itself
var ground := 0.0                # where the model stands, down from the top

func _init(game, m: String, armour: Dictionary, px: Vector2, moving := true):
	g = game
	model = m
	suit = armour
	live = moving
	custom_minimum_size = px
	mouse_filter = Control.MOUSE_FILTER_STOP if live else Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if live else SubViewport.UPDATE_ONCE
	add_child(vp)
	vox = Voxel.new(null)
	var lay = g.vworld.layer if g.get("vworld") != null and g.vworld != null else null
	if lay != null:
		vox.material = lay.material.duplicate()
		vox.tints_img.copy_from(lay.tints_img)
		vox.tints_tex.update(vox.tints_img)
		vox.material.set_shader_parameter("tints", vox.tints_tex)
	vox.view_tan = TILT
	vox.material.set_shader_parameter("amb_col", Color(0.36, 0.40, 0.46))
	vox.draw_fn = _model
	vp.add_child(vox)
	var pic := TextureRect.new()
	pic.texture = vp.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pic)
	resized.connect(_fit)
	_fit()

func _fit():
	var s := size if size.x > 4.0 else custom_minimum_size
	vp.size = Vector2i(maxi(32, int(s.x * 2.0)), maxi(32, int(s.y * 2.0)))
	var sq := cos(atan(TILT))
	var wide := 30.0
	var high := 24.0
	var up := 8.0
	if not suit.is_empty():
		var pc: Array = PIECES.get(str(suit.keys()[0]), [17.0, 40.0])
		wide = pc[1]
		high = pc[1] * 1.5
		up = pc[0] * 2.0
	else:
		var sp = vox.sprite(model)
		if sp != null:
			var f: float = Voxel.VOXEL * float(sp.get("fine", 1.0))
			var d := Voxel.dims(sp) * Voxel.VOXEL
			wide = Vector2(d.x, d.y).length()
			up = float(sp.get("depth", 32)) * f + (float(sp.get("base", 0)) * f) * 2.0
			high = minf(d.x, d.y) * 1.2 + up * TILT
	var z := minf(vp.size.x * 0.8 / wide, vp.size.y * 0.8 / (high * sq))
	z *= zoom
	vox.scale = Vector2(z, z * sq)
	ground = s.y * 0.5 + up * TILT * 0.25 * z * sq * s.y * 2.0 / vp.size.y
	vox.position = Vector2(vp.size) * 0.5 + Vector2(0, up * TILT * 0.5 * z * sq)
	if not live:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vox.queue_redraw()

func _gui_input(e: InputEvent):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
		accept_event()
	elif e is InputEventMouseMotion and dragging:
		turn += e.relative.x * 0.012
		accept_event()

func _process(dt: float):
	if not live or not is_visible_in_tree():
		return
	if not dragging:
		turn += dt * 0.35
	vox.queue_redraw()

func _model(v):
	v.lights.clear()
	if not suit.is_empty():
		if g.get("personal") != null:
			g.personal.apply_tints(v)
		armour(v)
	elif v.has_sprite(model):
		v.put(model, Vector2.ZERO, turn, 1.0, Color(0, 0, 0, 1), 0.0, 0.0)
	v.add_light(Vector2(-26, 34), 40.0, 120.0, Color(0.85, 0.93, 1.0), 0.45)

## One piece of armour by itself, turning (a pack from its own side).
func armour(v):
	var slot := str(suit.keys()[0])
	var key := str(suit[slot])
	var a := PI * 0.5 + (turn if live else 0.0)
	var cloth := Color(61.0 / 255.0, 0, 0, 1)
	match slot:
		"helmet":
			v.put("vx_chr_helmet_" + key, Vector2.ZERO, a, 1.0, Color(60.0 / 255.0, 0, 0, 1))
		"torso":
			Suits.put_torso(v, key, Vector2.ZERO, a, cloth, 0.0, 0.0)
			Personal.put_arms(v, key, "idle", Vector2.ZERO, a, cloth, 0.0, 0.01)
		"legs":
			v.put("vx_chr_legs_%s_idle" % key, Vector2.ZERO, a, 1.0, cloth)
		"pack":
			v.put("vx_chr_pack_" + key, Vector2.ZERO, a + PI, 1.0, cloth)

## The ring of light it stands on.
func _draw():
	if not live:
		return
	var c := Vector2(size.x * 0.5, minf(ground, size.y * 0.84))
	var w := minf(size.x * 0.36, size.y * 0.62)
	draw_set_transform(c, 0.0, Vector2(1.0, 0.28))
	for i in range(6):
		draw_circle(Vector2.ZERO, w * (1.0 - i * 0.13), Color(RING, 0.035))
	draw_arc(Vector2.ZERO, w, 0, TAU, 64, Color(RING, 0.75), 2.0)
	draw_arc(Vector2.ZERO, w * 0.72, 0, TAU, 48, Color(RING, 0.3), 1.5)
	draw_set_transform(Vector2.ZERO)
