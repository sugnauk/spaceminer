extends RefCounted
## A talk with one of your crew about something of their own (onfoot/crew.gd).
## Two looks, to choose from:
##   Side  the card every counter and every crew member already has
##   Wide  a strip along the foot of the screen: the ship stays in sight, they
##         stand big on the left with the thing they brought aboard beside them

const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const CrewUI := preload("res://src/ui/crew_ui.gd")
const Crew := preload("res://src/onfoot/crew.gd")
const Gen := preload("res://src/onfoot/crew_gen.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")
const Look := preload("res://src/onfoot/crew_look.gd")

const BONDS := ["New aboard", "Settled in", "Trusted", "Family"]

## Four hearts' worth of a bar: how at home they are.
class Bond extends Control:
	var at := 0
	var part := 0.0
	var col := Color.WHITE

	func _init(n: int, k: float, tint: Color):
		at = n
		part = k
		col = tint
		custom_minimum_size = Vector2(150, 7)

	func _draw():
		var w := (size.x - 9.0) / 4.0
		for i in range(4):
			var r := Rect2(i * (w + 3.0), 0, w, size.y)
			draw_rect(r, Color(1, 1, 1, 0.12))
			var k := 1.0 if i <= at else (part if i == at + 1 else 0.0)
			draw_rect(Rect2(r.position, Vector2(w * k, size.y)), Color(col, 1.0 if i <= at else 0.55))

class Side extends CrewUI.Card:
	var d := {}

	func _init(game, r, who: Dictionary, talk: Dictionary):
		c = who
		d = talk
		super(game, r)

	func rebuild():
		clear()
		if c.is_empty():
			return
		heading(str(c.name).to_upper(), str(d.title))
		var stage = list_stage()
		stage.begin()
		var h := row([])
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(170, 210)
		h.add_child(pic)
		CrewUI.Card.figure(stage, "who", pic, c)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(v)
		v.add_child(g.ui.lbl("%s  %s" % [str(Gen.JOBS[c.job].name), stars(int(c.skill))], 12, Color.WHITE))
		v.add_child(g.ui.lbl(BONDS[int(d.bond)], 9, col(c)))
		v.add_child(Bond.new(int(d.bond), 0.3, col(c)))
		var it := Control.new()
		it.custom_minimum_size = Vector2(120, 120)
		v.add_child(it)
		stage.show_item("thing", it, "vx_mate_" + str(c.special), {"lie": "up", "yaw": 0.35, "pitch": 0.35, "fit": true, "clip": true, "glow": Color(col(c), 0.35)})
		stage.finish()
		for t in d.lines:
			quote(str(t))
		for i in range((d.say as Array).size()):
			action(str(d.say[i]), close, false, "", i == 0)

class Wide extends Control:
	signal closed
	var g
	var room
	var c := {}
	var d := {}

	func _init(game, r, who: Dictionary, talk: Dictionary):
		g = game
		room = r
		c = who
		d = talk
		set_anchors_preset(Control.PRESET_FULL_RECT)
		theme = Kiosk.skin(g, Crew.COL)

	func _ready():
		var tint := CrewUI.Card.col(c)
		var vs := get_viewport_rect().size
		var sc := clampf(vs.y / 720.0, 0.7, 2.0)
		var hgt := 236.0 * sc
		var shade := TextureRect.new()
		var gr := Gradient.new()
		gr.offsets = [0.0, 0.34, 1.0]
		gr.colors = [Color(0.01, 0.02, 0.04, 0.0), Color(0.01, 0.02, 0.04, 0.93), Color(0.01, 0.02, 0.04, 1.0)]
		var gt := GradientTexture2D.new()
		gt.gradient = gr
		gt.fill_to = Vector2(0, 1)
		gt.width = 4
		shade.texture = gt
		shade.position = Vector2(0, vs.y - hgt - 90.0 * sc)
		shade.size = Vector2(vs.x, hgt + 90.0 * sc)
		add_child(shade)
		var page := Control.new()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var stage := Stage3D.new(g)
		stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(page)
		add_child(stage)
		page.size = vs
		stage.size = vs
		stage.begin()
		var pic := Control.new()
		pic.position = Vector2(30 * sc, vs.y - 372 * sc)
		pic.size = Vector2(250 * sc, 372 * sc)
		page.add_child(pic)
		CrewUI.Card.figure(stage, "who", pic, c, false, {"room": 0.94, "clip": false})
		var it := Control.new()
		it.position = Vector2(248 * sc, vs.y - 176 * sc)
		it.size = Vector2(150, 150) * sc
		page.add_child(it)
		stage.show_item("thing", it, "vx_mate_" + str(c.special), {"lie": "up", "yaw": 0.35, "pitch": 0.38, "fit": true, "glow": Color(tint, 0.3)})
		stage.finish()
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", int(7 * sc))
		v.position = Vector2(425 * sc, vs.y - 222 * sc)
		v.size = Vector2(vs.x - 465 * sc, 200 * sc)
		add_child(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", int(14 * sc))
		h.add_child(_lbl(str(c.name).to_upper(), 21 * sc, tint.lightened(0.35)))
		var b := VBoxContainer.new()
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_child(_lbl("%s, %s" % [str(Gen.JOBS[c.job].name), BONDS[int(d.bond)].to_lower()], 12 * sc, g.ui.C_DIM))
		b.add_child(Bond.new(int(d.bond), 0.3, tint))
		h.add_child(b)
		v.add_child(h)
		var l := _lbl(" ".join(d.lines), 17 * sc, Color.WHITE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = v.size.x
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(l)
		var acts := HBoxContainer.new()
		acts.add_theme_constant_override("separation", int(10 * sc))
		v.add_child(acts)
		for i in range((d.say as Array).size()):
			var a := Kiosk.action_bar(g, str(d.say[i]), func(): closed.emit(), Crew.COL, "", i == 0, false, "")
			a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			a.custom_minimum_size.y = 40 * sc
			acts.add_child(a)

	func _lbl(t: String, px: float, col_: Color) -> Label:
		var l := Label.new()
		l.text = t
		l.add_theme_font_override("font", g.ui.ui_bold)
		l.add_theme_font_size_override("font_size", int(px))
		l.add_theme_color_override("font_color", col_)
		return l
