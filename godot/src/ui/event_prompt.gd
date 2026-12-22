extends CanvasLayer
## The visor's comms card: top-centre under the location, the HUD kit's choice
## card with the same key chips as the prompt line. It asks when somebody is
## waiting on you: pirates in an ambush, a customs hail, a ship to board.
##
## Everything else a trip brings (distress calls, dead ships, meteor storms) is
## a signal, and gets one slim line instead (`strip`): what it is, how long it
## has left, how far. For the first seconds it offers its keys, then it
## shrinks to a name and a clock until it runs out. It never waits for you.
##
## The answers are rebindable actions (Settings > Controls > Flight):
##   comms_yes  Enter / pad B   fight, board, set a course for a signal
##   comms_no   Backspace       pay, strip, take a signal's line away
##   comms_alt  Z               dump cargo (an ambush), bribe (customs)
## With no event asking, comms_yes opens what the visor offers instead (the
## black market or the prison card: hud.gd comms_target()).
## Pad B is the only pad button free in flight, so comms_no has no pad
## default: on a pad B takes the choice the timer would not make (set a
## course for a signal; pay a pirate's toll),
## and letting the timer run out takes the other. Bind a pad button to
## comms_no and B goes back to plain "yes".
## The rules live in src/flight/travel_events.gd (g.travel_events.prompt()).
## Task 6.5: a customs hail (careers/smuggling.gd prompt()) uses the same
## card: yes declares, no stays quiet, and a third button (comms_alt,
## Z) offers a bribe where the officials take them.

const Style = preload("res://src/ui/ui_style.gd")
const Kit = preload("res://src/ui/hud_kit.gd")
const Law = preload("res://src/ui/law_kit.gd")
const LawCard = preload("res://src/ui/law_card.gd")

const YES := "comms_yes"
const NO := "comms_no"
const ALT := "comms_alt"          # the third answer: a bribe at a customs hail (task 6.5)

var g
var root: Control
var card: PanelContainer
var title: Label
var body: Label
var timer: ProgressBar
var row: HBoxContainer
var ways: VBoxContainer          # a customs hail: what you carry and what each answer leads to
var strip: PanelContainer        # a signal's line
var strip_name: Label
var strip_body: Label
var strip_clock: Label
var strip_keys: Label
var strip_sig := ""
var yes_btn: Button
var no_btn: Button
var alt_btn: Button
var sig := ""
var src := ""                     # "" a travel event, "boarding" a disabled ship (v0.48), "customs" a customs hail (6.5)

func _init(game):
	g = game
	layer = 6
	name = "EventPrompt"

## The two answer actions, registered with the key map so they show (and
## rebind) under Flight in Settings > Controls.
func register_actions():
	if g.get("controls") == null:
		return
	if not g.controls.by_id.has(YES):
		g.controls.register(YES, "Comms: answer / fight / set course (travel events, black market, prison)", "Flight", "flight", [KEY_ENTER, KEY_KP_ENTER], [JOY_BUTTON_B])
	if not g.controls.by_id.has(NO):
		g.controls.register(NO, "Comms: not now / pay (travel events)", "Flight", "flight", [KEY_BACKSPACE], [], {"pad": YES})
	if not g.controls.by_id.has(ALT):
		g.controls.register(ALT, "Comms: third answer (bribe an official, dump cargo)", "Flight", "flight", [KEY_Z], [], {"pad": YES})

func _ready():
	register_actions()
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if g.ui != null and g.ui.get("theme_res") != null:
		root.theme = g.ui.theme_res
	add_child(root)
	var c := Kit.Card.new(g.ui, "choice", 360.0)
	card = c
	title = c.title
	title.add_theme_font_size_override("font_size", g.ui.fs(16))
	body = c.body
	timer = ProgressBar.new()
	timer.show_percentage = false
	timer.custom_minimum_size = Vector2(360, 4)
	timer.max_value = 1.0
	timer.step = 0.0
	c.box.add_child(timer)
	c.box.move_child(timer, c.row.get_index())
	row = c.row
	ways = VBoxContainer.new()
	ways.add_theme_constant_override("separation", 4)
	c.box.add_child(ways)
	c.box.move_child(ways, timer.get_index())
	yes_btn = c.add_button("", func(): _answer(true), true)
	no_btn = c.add_button("", func(): _answer(false))
	alt_btn = c.add_button("", func(): _bribe())
	alt_btn.hide()
	root.add_child(card)
	card.hide()
	_make_strip()

func _make_strip():
	strip = PanelContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_answer(true))
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 12)
	strip.add_child(h)
	for i in range(4):
		var l := Label.new()
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", g.ui.fs(9 if i in [0, 1] else 8))
		if i < 2:
			l.add_theme_font_override("font", g.ui.ui_bold)
		h.add_child(l)
	strip_clock = h.get_child(0)
	strip_name = h.get_child(1)
	strip_body = h.get_child(2)
	strip_keys = h.get_child(3)
	strip_body.add_theme_color_override("font_color", Style.TEXT)
	strip_keys.add_theme_color_override("font_color", Style.DIM)
	root.add_child(strip)
	strip.hide()

func _show_strip(p: Dictionary):
	strip.visible = not p.is_empty()
	if p.is_empty():
		strip_sig = ""
		return
	var offer: bool = p.offer
	var col: Color = p.col
	var full: bool = offer or g.travel_events.went()
	var key := "%s|%s|%s|%s" % [str(p.title), col.to_html(), str(offer), g.controls.shown_device()]
	if key != strip_sig:
		strip_sig = key
		strip.add_theme_stylebox_override("panel", Kit.Kit.card_box(col))
		strip_name.add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.3))
		strip_name.text = str(p.title)
		strip_keys.text = ("Set course%s   Not now%s" % [chip(YES), "" if pad_split() else chip(NO)]).strip_edges()
		strip.mouse_filter = Control.MOUSE_FILTER_STOP if offer else Control.MOUSE_FILTER_IGNORE
	strip_keys.visible = offer
	strip_body.visible = full
	strip_body.text = str(p.body)
	strip_clock.visible = p.has("clock")
	if p.has("clock"):
		var left := ceili(float(p.clock))
		strip_clock.text = "%d:%02d" % [left / 60, left % 60]
		strip_clock.add_theme_color_override("font_color", Style.BAD if left <= 15 else Color.WHITE)
	strip.modulate.a = 1.0 if full else 0.75
	strip.reset_size()
	strip.position = Vector2(round((root.size.x - strip.size.x) * 0.5), LawCard.top_y(g) - 6.0)

func _answer(yes: bool):
	var done := false
	if src == "customs" and g.get("smuggling") != null:
		done = g.smuggling.answer(yes)
	elif src == "trader":
		done = g.travel_events.trader.answer(yes)
	elif src == "boarding" and g.get("boarding") != null:
		done = g.boarding.answer(yes)
	else:
		done = g.travel_events.answer(yes)
	if done and g.audio != null:
		g.audio.play("tick", Vector2.ZERO)

func _bribe():
	if src == "customs" and g.get("smuggling") != null and g.smuggling.choose("bribe") != "" and g.audio != null:
		g.audio.play("tick", Vector2.ZERO)
	elif src == "" and g.travel_events.answer_alt() and g.audio != null:
		g.audio.play("tick", Vector2.ZERO)

## "[Enter]" / "[B]" for an answer, or "" when it has no key on this device.
func chip(action: String) -> String:
	if g.get("controls") == null or not g.controls.by_id.has(action):
		return ""
	var k: String = g.controls.label(action)
	return "" if k == "—" or k == "" else "  [" + k + "]"

## True while a pad shows prompts and comms_no has no pad button of its own:
## B then takes the choice the timer would not make.
func pad_split() -> bool:
	if g.get("controls") == null or g.controls.shown_device() != "pad":
		return false
	return g.controls.bindings(NO, "pad").is_empty()

## The answer pad B gives: the opposite of what running out the timer does
## (travel_events.gd: an ambush turns into a fight, a signal passes).
func pad_answer() -> bool:
	if src in ["boarding", "trader"]:
		return true
	if src == "customs":
		return false     # the timer stays quiet, so B declares
	var ev: Dictionary = g.travel_events.ev if g.get("travel_events") != null else {}
	return str(ev.get("kind", "")) != "ambush"

func _process(_dt: float):
	if g.S.is_empty() or g.get("travel_events") == null:
		return
	var in_mode: bool = g.get("scenes") != null and g.scenes.in_mode()
	# task 6.5: a customs hail comes first (it holds a scan)
	var p: Dictionary = g.smuggling.prompt() if not in_mode and g.get("smuggling") != null else {}
	var line := {}                 # a signal: its own slim line, never the card
	if not in_mode:
		var t: Dictionary = g.travel_events.prompt()
		if t.get("quiet", false):
			line = t
		elif p.is_empty():
			p = t
	# v0.48: alongside a disabled cargo ship, board it or crack its hold
	if p.is_empty() and not in_mode and g.get("boarding") != null:
		p = g.boarding.prompt()
	if p.is_empty() and not in_mode:
		p = g.travel_events.trader.prompt()
	src = str(p.get("src", ""))
	var s: float = g.ui.ui_scale
	root.scale = Vector2.ONE * s
	root.size = get_viewport().get_visible_rect().size / s
	_show_strip(line if p.is_empty() else {})
	if p.is_empty():
		if card.visible:
			card.hide()
			sig = ""
		return
	var asking := float(p.left) >= 0.0
	var col: Color = p.col
	var dev: String = g.controls.shown_device() if g.get("controls") != null else "kb"
	var key := "%s|%s|%s|%s|%s" % [str(p.title), str(asking), col.to_html(), dev, str(p.get("alt", "")) + str(p.yes)]
	if key != sig:
		sig = key
		(card as Kit.Card).set_variant("choice", col)
		(card as Kit.Card).set_text(({"boarding": "DOCKING", "trader": "PARKED TRADER", "customs": "CUSTOMS  ·  HAIL"}.get(src, "COMMS  ·  INCOMING")) if asking else "COMMS", str(p.title), str(p.body))
		_fill_ways(p, col)
		alt_btn.visible = p.has("alt")
		alt_btn.text = str(p.get("alt", "")) + chip(ALT)
		var pad_yes: bool = pad_answer()
		if pad_split():
			yes_btn.text = str(p.yes) + (chip(YES) if pad_yes else "")
			no_btn.text = str(p.no) + ("" if pad_yes else chip(YES))
		else:
			yes_btn.text = str(p.yes) + chip(YES)
			no_btn.text = str(p.no) + chip(NO)
	if body.text != str(p.body):
		body.text = str(p.body)
	row.visible = asking
	timer.visible = asking and src in ["", "customs"]
	if asking and src in ["", "customs"]:
		timer.value = float(p.left) / float(p.get("max", g.travel_events.PROMPT_TIME))
	card.show()
	card.reset_size()
	card.position = Vector2(round((root.size.x - card.size.x) * 0.5), LawCard.top_y(g))

func _fill_ways(p: Dictionary, col: Color):
	for c in ways.get_children():
		ways.remove_child(c)
		c.queue_free()
	ways.visible = p.has("ways")
	if not ways.visible:
		return
	ways.add_child(Law.goods(g, p.goods))
	for w in p.ways:
		var h := Law.fact(g.ui, str(w[0]), str(w[1]), col)
		var nm: Label = h.get_child(1)
		nm.custom_minimum_size.x = 72.0
		nm.add_theme_font_override("font", g.ui.ui_bold)
		var t: Label = g.ui.wrap_lbl(str(w[2]), 8, Style.TEXT, 270.0)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(t)
		ways.add_child(h)

func _unhandled_input(event):
	if g.ui != null and g.ui.blocking():
		return
	if g.get("controls") == null or g.controls.on_foot():
		return
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return
	var yes: bool = g.controls.by_id.has(YES) and event.is_action_pressed(YES) and not event.is_echo()
	var no: bool = g.controls.by_id.has(NO) and event.is_action_pressed(NO) and not event.is_echo()
	var alt: bool = g.controls.by_id.has(ALT) and event.is_action_pressed(ALT) and not event.is_echo()
	if alt and card.visible and row.visible and alt_btn.visible:
		_bribe()
		get_viewport().set_input_as_handled()
		return
	if not yes and not no:
		return
	if card.visible and row.visible:
		if yes and event is InputEventJoypadButton and pad_split():
			_answer(pad_answer())
		else:
			_answer(yes)
		get_viewport().set_input_as_handled()
	elif strip.visible and g.travel_events.offering():
		_answer(yes)
		get_viewport().set_input_as_handled()
	elif yes and g.ui.get("w_hud") != null and g.ui.w_hud.comms_target() != "":
		g.ui.w_hud.open_comms()
		get_viewport().set_input_as_handled()
