extends Control
## Your character in the inventory screen (UI overhaul stage 1): the pilot
## drawn through the voxel shader in a small viewport, wearing exactly what
## you have on, guns slung, on a lit plinth. Drag sideways to turn it; left
## alone it turns slowly back to face you. Redraws while it's on screen, so
## a helmet or plate you swap in shows straight away. Seen nearly front on
## (VIEW_TAN), not from the game's high camera, so armour and faces read.
## The character creator (stations/creator.gd) sets look (a look to show in
## place of yours), close (1 frames the face) and hold (stay turned).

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
var look := {}                # {} shows you as you are
var close := 0.0              # 0 the whole body, 1 the face
var framed := 0.0             # close, eased
var hold := false             # keep the turn you dragged it to
var chair := false            # sat in the barber's chair
var disc := true              # draw the lit plinth

const VIEW_TAN := 2.4
const CHAIR_LIFT := 1.5       # how far the chair's seat lifts you
const BODY_H := 36.0          # a character's height with room for a crest (world units)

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
	vox.view_tan = VIEW_TAN
	# a low key light from the front left, so nothing hides in its own shade
	vox.material.set_shader_parameter("sun_dir", Vector3(-0.32, 0.92, 0.22))
	vox.material.set_shader_parameter("sun_power", 0.62)
	vox.material.set_shader_parameter("shade_min", 0.85)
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
	_frame()

## Zoom and centre for how close the view is. The screen height of one unit
## of lift is zoom * squash * VIEW_TAN.
func _frame():
	var sq := cos(atan(VIEW_TAN))
	var up := sq * VIEW_TAN
	var h := float(vp.size.y)
	var body := h * 0.74 / (BODY_H * up)
	var head := minf(h * 0.6, float(vp.size.x) * 0.7) / (17.0 * up)
	zoom = lerpf(body, head, framed)
	vox.scale = Vector2(zoom, zoom * sq)
	vox.position = Vector2(vp.size.x * 0.5, lerpf(h * 0.86, h * 0.5 + 26.0 * up * head, framed))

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
	if absf(framed - close) > 0.002:
		framed = lerpf(framed, close, clampf(dt * 7.0, 0.0, 1.0))
		_frame()
	if not dragging and not hold:
		spin = lerpf(spin, 0.0, clampf(dt * 0.8, 0.0, 1.0)) if absf(spin) > 0.01 else 0.0
	if g.get("personal") != null:
		g.personal.apply_tints(vox)
	vox.queue_redraw()
	queue_redraw()

func _draw_fn(v):
	var f := face + spin + sin(float(Time.get_ticks_msec()) / 1600.0) * 0.12
	# warm fill from the front, a cool rim behind
	v.add_light(Vector2(-14, 30), 26.0, 90.0, Color(1.0, 0.93, 0.84), lerpf(0.3, 0.1, close))     # softer up close: the skin keeps its own colour
	v.add_light(Vector2(18, -14), 30.0, 70.0, Color(0.35, 0.85, 1.0), lerpf(0.7, 0.15, close))
	if g.get("personal") != null:
		var sat: bool = chair and v.has_sprite("vx_sh_barber_chair")
		if sat:
			v.put("vx_sh_barber_chair", Vector2.ZERO, f - PI * 0.5, 1.0, Color(0, 0, 0, 1), 0.0, -1.0)
		g.personal.draw(v, Vector2.ZERO, f, CHAIR_LIFT if sat else 0.0, 0.0, "sit" if sat else pose, look)

func _draw():
	# the plinth: a lit disc the character stands on
	if not disc or framed > 0.6:
		return
	var c := Vector2(size.x * 0.5, size.y * 0.86)
	var w := minf(size.x * 0.42, 120.0)
	for i in range(6):
		var k := 1.0 - float(i) / 6.0
		draw_set_transform(c, 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, w * (0.55 + 0.45 * k), Color(0.25, 0.82, 0.95, 0.05 + 0.04 * (1.0 - k)))
	draw_set_transform(c, 0.0, Vector2(1.0, 0.32))
	draw_arc(Vector2.ZERO, w * 0.62, 0, TAU, 48, Color(0.4, 0.9, 1.0, 0.55), 2.0)
	draw_set_transform(Vector2.ZERO)
