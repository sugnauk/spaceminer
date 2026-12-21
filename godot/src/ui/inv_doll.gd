extends Control
## Your character in the inventory screen (UI overhaul stage 1): the pilot
## drawn through the voxel shader in a small viewport, wearing exactly what
## you have on, guns slung, on a lit plinth. Drag sideways to turn it; left
## alone it turns slowly back to face you. Redraws while it's on screen, so
## a helmet or plate you swap in shows straight away.

const Voxel = preload("res://src/art/voxel.gd")

var g
var vp: SubViewport
var vox
var view: TextureRect
var face := PI * 0.5          # facing the camera
var spin := 0.0               # turn added by dragging
var dragging := false
var zoom := 4.2
var pose := "idle"

func _init(game, min_size := Vector2(260, 320)):
	g = game
	custom_minimum_size = min_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	tooltip_text = "Drag to turn"
	vp = SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(vp)
	vox = Voxel.new(null)
	var lay = g.vworld.layer if g.get("vworld") != null and g.vworld != null else null
	if lay != null:
		vox.material = lay.material.duplicate()
		vox.tints_img.copy_from(lay.tints_img)
		vox.tints_tex.update(vox.tints_img)
		vox.material.set_shader_parameter("tints", vox.tints_tex)
	vox.view_tan = 0.75
	vox.draw_fn = _draw_fn
	vp.add_child(vox)
	view = TextureRect.new()
	view.texture = vp.get_texture()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(view)
	resized.connect(_fit)

func _ready():
	_fit()

func _fit():
	var s := size if size.x > 4.0 else custom_minimum_size
	vp.size = Vector2i(maxi(64, int(s.x * 2.0)), maxi(64, int(s.y * 2.0)))   # supersampled
	vox.position = Vector2(vp.size.x * 0.5, vp.size.y * 0.84)
	zoom = float(vp.size.y) / 58.0
	vox.scale = Vector2(zoom, zoom)

func _gui_input(e: InputEvent):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		dragging = e.pressed
		accept_event()
	elif e is InputEventMouseMotion and dragging:
		spin += e.relative.x * 0.02
		accept_event()

func _process(dt: float):
	if not is_visible_in_tree():
		return
	if not dragging:
		spin = lerpf(spin, 0.0, clampf(dt * 0.8, 0.0, 1.0)) if absf(spin) > 0.01 else 0.0
	if g.get("personal") != null:
		g.personal.apply_tints(vox)
	vox.queue_redraw()
	queue_redraw()

func _draw_fn(v):
	var f := face + spin + sin(float(Time.get_ticks_msec()) / 1600.0) * 0.12
	# a soft key light from the front left and a cool rim behind
	v.add_light(Vector2(-10, 16), 30.0, 80.0, Color(1.0, 0.94, 0.85), 1.8)
	v.add_light(Vector2(12, 10), 22.0, 60.0, Color(1.0, 0.85, 0.7), 0.9)
	v.add_light(Vector2(14, -12), 30.0, 70.0, Color(0.35, 0.85, 1.0), 0.9)
	if g.get("personal") != null:
		g.personal.draw(v, Vector2.ZERO, f, 0.0, 0.0, pose)

func _draw():
	# the plinth: a lit disc the character stands on
	var c := Vector2(size.x * 0.5, size.y * 0.8)
	var w := minf(size.x * 0.42, 120.0)
	for i in range(6):
		var k := 1.0 - float(i) / 6.0
		draw_set_transform(c, 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, w * (0.55 + 0.45 * k), Color(0.25, 0.82, 0.95, 0.05 + 0.04 * (1.0 - k)))
	draw_set_transform(c, 0.0, Vector2(1.0, 0.32))
	draw_arc(Vector2.ZERO, w * 0.62, 0, TAU, 48, Color(0.4, 0.9, 1.0, 0.55), 2.0)
	draw_set_transform(Vector2.ZERO)
