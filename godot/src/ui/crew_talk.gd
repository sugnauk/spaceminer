extends Control
## A talk with one of your crew about something of their own (onfoot/crew_bonds.gd):
## a strip along the foot of the screen. The room stays in sight, they stand big
## on the left, and the thing they brought aboard is beside them.
##
##   CrewTalk.new(g, room, c)     # a room's modal, as the counters are
##   CrewTalk.new(g, room, them, o)     # somebody a story sent you to: contract o
##   Bond.new(level, part, tint)  # the bar of how at home they are, for any page

const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const CrewUI := preload("res://src/ui/crew_ui.gd")
const Crew := preload("res://src/onfoot/crew.gd")
const Gen := preload("res://src/onfoot/crew_gen.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const Wristlink := preload("res://src/onfoot/wristlink.gd")
const Bond := preload("res://src/ui/crew_bond.gd")

const TALL := 236.0              # the strip, on a screen 720 high

signal closed
var g
var room
var c := {}
var said := ""                   # the answer that brought this page up
var now := {}                    # the page (crew_bonds.gd page())
var buttons: Array = []
var body: Control
var hid := false
var gone := false
var job := {}                    # their contract, when they are not one of yours
var on_done := Callable()        # after the last page, for a scene that goes on

func _init(game, r, who: Dictionary, o := {}):
	g = game
	room = r
	c = who
	job = o
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = Kiosk.skin(g, Crew.COL)
	add_to_group("pad_surface")          # a pad drives its buttons (controls.gd)
	add_to_group(Wristlink.FULL)         # and the Wristlink's tab keeps off it

func _ready():
	if room.get("hud") is CanvasItem and room.hud.visible:
		hid = true
		room.hud.visible = false
	resized.connect(rebuild)
	rebuild()

func _exit_tree():
	if hid and is_instance_valid(room.hud):
		room.hud.visible = true

func close():
	if gone:
		return
	gone = true
	closed.emit()
	queue_free()

func pick(act: String):
	g.audio.play("tick", Vector2.ZERO)
	if not job.is_empty():
		said = g.bonds.meet_answer(job, act)
	else:
		said = g.bonds.answer(c, act) if act != "close" else ""
	if said == "":
		close()
		if on_done.is_valid():
			on_done.call()
	else:
		rebuild()

func _unhandled_input(e: InputEvent):
	if gone:
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		# the same as the last button: not today, or the only thing to say
		var last: Dictionary = (now.say as Array).back()
		if str(last.act).begins_with("pick"):
			close()                      # the choice waits for you
		else:
			pick("later" if str(last.act) == "later" else ("close" if str(last.act) != "thanks" else "thanks"))
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo and (e.keycode == KEY_ENTER or e.keycode == KEY_KP_ENTER):
		if not buttons.is_empty() and not (buttons[0] as Button).disabled:
			(buttons[0] as Button).pressed.emit()
			get_viewport().set_input_as_handled()

func rebuild():
	if body != null:
		remove_child(body)
		body.queue_free()
	buttons = []
	now = g.bonds.page(c, said) if job.is_empty() else g.bonds.meet_page(job)
	var tint := CrewUI.Card.col(c)
	var vs := size if size.x > 0.0 else get_viewport_rect().size
	var sc := clampf(vs.y / 720.0, 0.7, 2.0)
	var wide := vs.x / sc
	body = Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	body.size = vs
	var more := 34.0 if (now.say as Array).any(func(x): return x.has("does")) else 0.0     # two lines under an ending
	var hgt := (TALL + more) * sc
	var shade := TextureRect.new()
	var gr := Gradient.new()
	gr.offsets = [0.0, 0.34, 1.0]
	gr.colors = [Color(0.01, 0.02, 0.04, 0.0), Color(0.01, 0.02, 0.04, 0.93), Color(0.01, 0.02, 0.04, 1.0)]
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	shade.texture = gt
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.position = Vector2(0, vs.y - hgt - 90.0 * sc)
	shade.size = Vector2(vs.x, hgt + 90.0 * sc)
	body.add_child(shade)
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stage := Stage3D.new(g)
	body.add_child(page)
	body.add_child(stage)
	page.size = vs
	stage.size = vs
	stage.begin()
	var pic := Control.new()
	pic.position = Vector2(30 * sc, vs.y - 372 * sc)
	pic.size = Vector2(250, 372) * sc
	page.add_child(pic)
	CrewUI.Card.figure(stage, "who", pic, c, false, {"room": 0.94, "clip": false})
	var left := 425.0
	if wide > 980.0 and job.is_empty():
		var it := Control.new()
		it.position = Vector2(248 * sc, vs.y - 176 * sc)
		it.size = Vector2(150, 150) * sc
		page.add_child(it)
		stage.show_item("thing", it, g.bonds.thing(c), {"lie": "up", "yaw": 0.35, "pitch": 0.38, "fit": true, "glow": Color(tint, 0.3)})
	else:
		left = 270.0
	stage.finish()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", int(7 * sc))
	v.position = Vector2(left * sc, vs.y - (222 + more) * sc)
	body.add_child(v)
	v.size = Vector2(vs.x - (left + 40.0) * sc, (206 + more) * sc)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", int(14 * sc))
	h.add_child(_lbl(str(c.name).to_upper(), 21 * sc, tint.lightened(0.35)))
	var b := VBoxContainer.new()
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if job.is_empty():
		b.add_child(_lbl("%s, %s" % [str(Gen.JOBS[c.job].name), g.bonds.name_of(c).to_lower()], 12 * sc, g.ui.C_DIM))
		b.add_child(Bond.new(g.bonds.level(c), g.bonds.part(c), tint))
	else:
		b.add_child(_lbl(str(c.title), 12 * sc, g.ui.C_DIM))
	h.add_child(b)
	v.add_child(h)
	var l := _lbl(" ".join(now.lines), 17 * sc, Color.WHITE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = v.size.x
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(l)
	if str(now.get("gift", "")) != "":
		var gl := _lbl(str(now.gift), 13 * sc, Color("#ffce69"))
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gl.custom_minimum_size.x = v.size.x
		v.add_child(gl)
	var acts := HBoxContainer.new()
	acts.add_theme_constant_override("separation", int(10 * sc))
	for x in now.say:
		var d: Dictionary = x
		var off := str(d.get("off", ""))
		if off != "":
			var ol := _lbl(off, 12 * sc, Crew.BAD)
			ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ol.custom_minimum_size.x = v.size.x
			v.add_child(ol)
		var a := Kiosk.action_bar(g, str(d.text), func(): pick(str(d.act)), Crew.COL, "", buttons.is_empty(), off != "", off)
		a.custom_minimum_size.y = maxf(a.custom_minimum_size.y, 40 * sc)
		if d.has("does"):                # an ending, with what it changes under it
			var col := VBoxContainer.new()
			var half := (v.size.x - 24.0 * sc) * 0.5
			col.custom_minimum_size.x = half
			col.add_child(a)
			var dl := _lbl(str(d.does), 12 * sc, Color("#ffce69"))
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dl.custom_minimum_size.x = half
			col.add_child(dl)
			acts.add_child(col)
		else:
			acts.add_child(a)
		buttons.append(a)
	v.add_child(acts)

func _lbl(t: String, px: float, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", g.ui.ui_bold)
	l.add_theme_font_size_override("font_size", int(px))
	l.add_theme_color_override("font_color", col)
	return l
