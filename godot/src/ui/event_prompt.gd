extends CanvasLayer
## Travel event card (v0.26): the prompt for a travel event (distress call,
## interdiction, derelict, meteor storm) with its two choices and the time
## left to answer, then a compact status line while the event runs. Sits
## top-centre under the location title. Enter answers yes, Backspace no.
## The rules live in src/flight/travel_events.gd (g.travel_events.prompt()).

const Style = preload("res://src/ui/ui_style.gd")

var g
var root: Control
var card: PanelContainer
var title: Label
var body: Label
var timer: ProgressBar
var row: HBoxContainer
var yes_btn: Button
var no_btn: Button
var sig := ""

func _init(game):
	g = game
	layer = 6
	name = "EventPrompt"

func _ready():
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if g.ui != null and g.ui.get("theme_res") != null:
		root.theme = g.ui.theme_res
	add_child(root)
	card = PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)
	title = g.ui.lbl("", 16, Color.WHITE)
	if g.ui.ui_caps != null:
		title.add_theme_font_override("font", g.ui.ui_caps)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	body = g.ui.wrap_lbl("", 8, g.ui.C_TEXT, 320.0)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(body)
	timer = ProgressBar.new()
	timer.show_percentage = false
	timer.custom_minimum_size = Vector2(320, 4)
	timer.max_value = 1.0
	timer.step = 0.0
	vb.add_child(timer)
	row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)
	yes_btn = Button.new()
	yes_btn.focus_mode = Control.FOCUS_NONE
	yes_btn.pressed.connect(func(): _answer(true))
	row.add_child(yes_btn)
	no_btn = Button.new()
	no_btn.focus_mode = Control.FOCUS_NONE
	no_btn.pressed.connect(func(): _answer(false))
	row.add_child(no_btn)
	card.hide()

func _answer(yes: bool):
	if g.travel_events.answer(yes) and g.audio != null:
		g.audio.play("tick", Vector2.ZERO)

func _process(_dt: float):
	if g.S.is_empty() or g.get("travel_events") == null:
		return
	var in_mode: bool = g.get("scenes") != null and g.scenes.in_mode()
	var p: Dictionary = g.travel_events.prompt() if not in_mode else {}
	if p.is_empty():
		if card.visible:
			card.hide()
			sig = ""
		return
	var s: float = g.ui.ui_scale
	root.scale = Vector2.ONE * s
	root.size = get_viewport().get_visible_rect().size / s
	var asking := float(p.left) >= 0.0
	var col: Color = p.col
	var key := "%s|%s|%s" % [str(p.title), str(asking), col.to_html()]
	if key != sig:
		sig = key
		card.add_theme_stylebox_override("panel", Style.panel(col, 10.0))
		title.text = str(p.title)
		title.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.3))
		yes_btn.text = "%s  [Enter]" % str(p.yes)
		no_btn.text = "%s  [Backspace]" % str(p.no)
	body.text = str(p.body)
	row.visible = asking
	timer.visible = asking
	if asking:
		timer.value = float(p.left) / float(g.travel_events.PROMPT_TIME)
	card.show()
	card.reset_size()
	card.position = Vector2(round((root.size.x - card.size.x) * 0.5), 92.0)

func _unhandled_input(event):
	if not card.visible or not row.visible:
		return
	if g.ui != null and g.ui.blocking():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_answer(true)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_BACKSPACE:
			_answer(false)
			get_viewport().set_input_as_handled()
