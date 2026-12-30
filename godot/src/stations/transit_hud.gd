extends Control
## What you see of a train or tram besides the picker (transit_map.gd), the same
## on a station's tube, its trams and a city's mag-train: the card at the stop,
## and the strip at the top while you ride, with the next stop, the line with
## you on it, and the time left. At a stop you press the train itself (a click
## or a tap on it: the room's on_train(screen point) says whether), or the use
## key. Hold the use key, or the strip, to go faster.
##
## The room calls show_ride(transit_ride()) every frame: {} when you aren't on
## one, else {title, to (index in stops), u (0..1 of the way), left (seconds),
## stage: "coming", "aboard", "ride", "off", stops: [{name, col, u}] from where
## you got on to where you get off}. A room whose own cards look different also
## calls show_stop(title, what, screen point), "" to hide it.

const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const W := 460.0
const H := 84.0
const BUTTONS := 326.0          # what the round buttons and the map take of a phone's top right corner

var g
var d := {}
var card: PanelContainer
var card_box: VBoxContainer
var card_sig := ""
var use := Callable()
var struck := Callable()        # is this screen point on the train you stand by?
var suit                         # the on-foot HUD, whose place chip it keeps clear of
var pressing := false

func _init(game, suit_, on_use := Callable(), on_train := Callable()):
	struck = on_train
	g = game
	suit = suit_
	use = on_use
	name = "TransitHud"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Kiosk.skin(g, Style.NEON)
	hide()

func show_ride(ride: Dictionary):
	d = ride
	var on := not d.is_empty()
	if not on:
		let_go()
	mouse_filter = Control.MOUSE_FILTER_STOP if on and g.touch else Control.MOUSE_FILTER_IGNORE
	visible = true
	if on:
		var vs := get_viewport_rect().size
		var chip: Rect2 = suit.place.get_global_rect()
		var from := chip.end.x + 10.0
		var to := vs.x - (BUTTONS if g.touch else 16.0)
		var top := 14.0
		if to - from < 270.0:                     # a long name: under it
			from = 16.0
			top = chip.end.y + 8.0
		size = Vector2(minf(W, to - from), H)
		position = Vector2(clampf((vs.x - size.x) * 0.5, from, to - size.x), top).round()
	queue_redraw()

func show_stop(title: String, what := "", at := Vector2.ZERO):
	if title == "":
		if card != null:
			card.hide()
		return
	if card == null:
		card = PanelContainer.new()
		card.top_level = true
		card.theme = theme
		card.add_theme_stylebox_override("panel", Kiosk.frame(Style.EXCHANGE, 10.0))
		card_box = VBoxContainer.new()
		card_box.add_theme_constant_override("separation", 4)
		card_box.custom_minimum_size.x = 132.0
		card.add_child(card_box)
		add_child(card)
	var sig: String = title + what + g.controls.shown_device() + str(g.touch)
	if sig != card_sig:
		card_sig = sig
		for c in card_box.get_children():
			card_box.remove_child(c)
			c.queue_free()
		card_box.add_child(Kiosk.caps(g, title, Style.EXCHANGE.lightened(0.4)))
		card_box.add_child(g.ui.lbl(what, 8, g.ui.C_TEXT))
		card_box.add_child(Kiosk.action_bar(g, "Get on", func(): use.call(), Style.EXCHANGE, Kiosk.key_for(g, "interact")))
	visible = true
	card.show()
	card.reset_size()
	var vs := get_viewport_rect().size
	var p := (at - Vector2(card.size.x * 0.5, card.size.y + 10.0)).round()
	card.position = Vector2(clampf(p.x, 6.0, vs.x - card.size.x - 6.0), maxf(p.y, 6.0))

## Press the train. A finger that lands on a button or the stick never gets here
## (touch.gd), and the mouse click an engine makes of a tap is left alone.
func _unhandled_input(e: InputEvent):
	var tap: bool = e is InputEventScreenTouch and e.pressed
	var click: bool = e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION
	if (tap or click) and struck.is_valid() and struck.call(e.position):
		get_viewport().set_input_as_handled()
		use.call()

func _gui_input(e: InputEvent):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and not d.is_empty():
			pressing = true
			Input.action_press("interact")
		else:
			let_go()
		accept_event()

func let_go():
	if pressing:
		pressing = false
		Input.action_release("interact")

func _exit_tree():
	let_go()

func _draw():
	if d.is_empty():
		return
	var f: Font = g.ui.ui_bold
	var stops: Array = d.stops
	var last: Dictionary = stops[-1]
	draw_style_box(Kiosk.frame(Style.NEON, 10.0), Rect2(Vector2.ZERO, size))
	var in_ := size.x - 36.0
	var word: String = {"coming": "The next one is pulling in", "aboard": "Mind the doors", "ride": "Next stop", "off": "You have arrived"}[d.stage]
	draw_string(f, Vector2(18, 24), str(d.title), HORIZONTAL_ALIGNMENT_LEFT, in_, 13, Style.NEON.lightened(0.35))
	draw_string(f, Vector2(18, 24), word, HORIZONTAL_ALIGNMENT_RIGHT, in_, 13, Style.DIM)
	draw_string(f, Vector2(18, 44), str(last.name), HORIZONTAL_ALIGNMENT_LEFT, in_ - 60.0, 18, Style.WHITE)
	if d.stage in ["ride", "aboard", "coming"]:
		draw_string(f, Vector2(18, 44), "%d s" % ceili(d.left), HORIZONTAL_ALIGNMENT_RIGHT, in_, 16, Style.WHITE)
	var a := Vector2(28, 62)
	var b := Vector2(size.x - 28.0, 62)
	var hurry := ""
	if d.stage == "ride" and not g.touch:
		hurry = "Hold %s: faster" % Kiosk.key_for(g, "interact")
	elif d.stage == "ride":
		hurry = "Hold here: faster"
	if hurry != "":
		var hw := f.get_string_size(hurry, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(f, Vector2(size.x - 18.0 - hw, 66), hurry, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Style.DIM)
		b.x -= hw + 14.0
	else:
		var hw := f.get_string_size("Hold here: faster", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		b.x -= hw + 14.0
	draw_line(a, b, Style.GUN_DEEP, 9.0)
	draw_line(a, b, Color(Style.STEEL_LIGHT, 0.7), 4.0)
	var at := a.lerp(b, d.u)
	draw_line(a, at, Style.CYAN, 4.0)
	for s in stops:
		var p := a.lerp(b, s.u)
		draw_circle(p, 8.0, Style.GUN_DEEP)
		draw_circle(p, 6.0, s.col)
	draw_circle(at, 7.0, Style.GUN_DEEP)
	draw_circle(at, 5.0, Style.WHITE)
