extends RefCounted
## Page kit (v0.218): the picture cards the Wristlink pages are built from, so
## a list reads as pictures, names, chips and bars instead of lines of text.
##
##   const Page = preload("res://src/ui/page_kit.gd")
##   var gr := Page.grid(ui, 300.0)                 # as many columns as fit
##   gr.add_child(Page.card(ui, Page.cell_w(gr), {"icon": "ship", "col": c, "title": "Skiff",
##       "tag": "OWNED", "sub": "Starter runabout", "chips": [["Class S", c]], "bar": 0.4, "acts": [btn]}))
##   body.add_child(Page.tiles(ui, [["LEVEL", "4", 0.3, c], ...]))
##   Page.face("vosk", "leader", "rust", 5)         # a drawn portrait

const Cast := preload("res://src/onfoot/cast.gd")
const Portrait := preload("res://src/ui/portrait.gd")
const Style := preload("res://src/ui/ui_style.gd")
const PageStage := preload("res://src/ui/page_stage.gd")
const GAP := 8

## A grid with as many columns as fit cards at least min_w wide.
static func grid(ui, min_w := 300.0, max_cols := 4) -> GridContainer:
	var w: float = ui.content_size().x - 26.0
	var gr := GridContainer.new()
	gr.columns = clampi(int((w + GAP) / (min_w + GAP)), 1, max_cols)
	gr.add_theme_constant_override("h_separation", GAP)
	gr.add_theme_constant_override("v_separation", GAP)
	gr.set_meta("cell_w", floorf((w - GAP * (gr.columns - 1)) / gr.columns))
	return gr

static func cell_w(gr: GridContainer) -> float:
	return float(gr.get_meta("cell_w", 300.0))

static func box(col: Color, on := true) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.063, 0.161, 0.227, 0.6 if on else 0.35)
	sb.border_color = Color(Style.NEON.lerp(col, 0.35), 0.5 if on else 0.22)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(9)
	return sb

## The square picture tile at a card's left: any control on a tinted plate.
static func plate(pic: Control, col: Color, px := Vector2(48, 48)) -> PanelContainer:
	var t := PanelContainer.new()
	var ts := StyleBoxFlat.new()
	ts.bg_color = Color(col, 0.14)
	ts.border_color = Color(col, 0.5)
	ts.set_border_width_all(1)
	t.add_theme_stylebox_override("panel", ts)
	t.custom_minimum_size = px
	t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.add_child(pic)
	return t

static func chip(ui, text: String, col: Color) -> Label:
	var l: Label = ui.lbl(text, 8, col)
	l.add_theme_stylebox_override("normal", Style.chip(col))
	return l

## One card, w wide. d: a 3D model with its spec (page_model.gd gives both; the page
## must be on a page_stage.gd), or icon (ui_style.gd icon name), or pic (a control); px,
## col, title, tag + tag_col (right of the title), sub, lines [[text, colour]],
## extra [controls], bar (0..1) + bar_col, chips [[text, colour]], acts [controls], tip, dim.
static func card(ui, w: float, d: Dictionary) -> PanelContainer:
	var dim: bool = d.get("dim", false)
	var col: Color = d.get("col", Style.CYAN)
	var c := PanelContainer.new()
	c.custom_minimum_size.x = w
	c.add_theme_stylebox_override("panel", box(col, not dim))
	if d.has("tip"):
		c.tooltip_text = str(d.tip)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(h)
	var px: Vector2 = d.get("px", Vector2(48, 48))
	var pic: Control = d.get("pic")
	if pic == null and d.has("model") and not d.get("tile", false):
		px = d.get("px", Vector2(78, 60))
		pic = PageStage.slot(str(d.model), {"glow": Color(col, 0.45), "hover": c, "dim": 0.45 if dim else 0.0}.merged(d.get("spec", {})), px - Vector2(2, 2))
	if pic == null and d.has("icon"):
		pic = Style.icon_rect(str(d.icon), 3, col.lightened(0.15))
	var tw := w - 22.0
	if pic != null:
		var p := plate(pic, col, px)
		if dim and not d.has("model"):
			p.modulate = Color(1, 1, 1, 0.45)
		h.add_child(p)
		tw -= px.x + 10.0
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var nm: Label = ui.lbl(str(d.get("title", "")), 8, Style.DIM if dim else Color.WHITE)
	nm.add_theme_font_override("font", ui.ui_bold)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(nm)
	if str(d.get("tag", "")) != "":
		var tg: Label = ui.lbl(str(d.tag), 8, d.get("tag_col", col))
		tg.add_theme_font_override("font", ui.ui_bold)
		top.add_child(tg)
	v.add_child(top)
	if str(d.get("sub", "")) != "":
		var sub: Label = ui.wrap_lbl(str(d.sub), 8, Style.DIM, tw)
		c.set_meta("sub", sub)        # for ui.add_live
		v.add_child(sub)
	for x in d.get("extra", []):
		v.add_child(x)
	if d.has("bar"):
		var b: Control = ui.bar(tw, 6, d.get("bar_col", col))
		b.value = clampf(float(d.bar), 0.0, 1.0)
		c.set_meta("bar", b)
		v.add_child(b)
	for l in d.get("lines", []):
		v.add_child(ui.wrap_lbl(str(l[0]), 8, l[1], tw))
	if not (d.get("chips", []) as Array).is_empty():
		var f := flow()
		for k in d.chips:
			f.add_child(chip(ui, str(k[0]), k[1]))
		v.add_child(f)
	if not (d.get("acts", []) as Array).is_empty():
		var f2 := flow()
		for a in d.acts:
			f2.add_child(a)
		v.add_child(f2)
	return c

## A card with its picture on top, w wide: the picture is a 3D model
## (page_stage.gd) on a plate high px tall, and turns while you point at the
## card. d as in card(), with model and spec for the picture.
static func tile(ui, w: float, high: float, d: Dictionary) -> PanelContainer:
	var col: Color = d.get("col", Style.CYAN)
	var c := card(ui, w, d.merged({"tile": true}))
	var words: Control = c.get_child(0)
	c.remove_child(words)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pic := PageStage.slot(str(d.model), {"glow": Color(col, 0.5), "hover": c}.merged(d.get("spec", {})), Vector2(0, high))
	v.add_child(PageStage.plate(pic, col, not d.get("dim", false)))
	v.add_child(words)
	c.add_child(v)
	return c

static func flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5)
	f.add_theme_constant_override("v_separation", 4)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f

## A row of stat tiles: [[label, value, bar (-1 none), colour], ...].
static func tiles(ui, items: Array, w := 118.0) -> HFlowContainer:
	var f := flow()
	for it in items:
		var t: Control = ui.w_galaxy._tile(str(it[0]), str(it[1]), float(it[2]), it[3])
		t.custom_minimum_size.x = w
		f.add_child(t)
	return f

const MADE_ICONS := {"Silicon wafer": "chip", "Electronics": "chip", "Superconductor": "chip", "Advanced components": "chip", "Quantum core": "chip",
	"Machinery": "gear", "Drone parts": "gear", "Fuel cells": "canister", "Coolant": "canister"}

## What resource i looks like: a loose piece of the ore itself, or an icon
## for what plants make out of it.
static func res_pic(g, i: int, px := 40.0) -> Control:
	var r: Dictionary = g.db.res(i)
	if str(r.cat) in ["refined", "component"] or g.vworld == null:
		return Style.icon_rect(str(MADE_ICONS.get(str(r.name), "ingot")), maxi(2, int(px / 13.0)), Color(str(r.color)).lightened(0.15))
	var t: Texture2D = g.vworld.thumb(g.vworld.ore_name(i, 8), Vector2i(48, 48), -0.4, Color(i / 255.0, 0, 0, 1))
	return g.ui.vicon(t, Vector2(px, px))

## A page's one-line introduction.
static func intro(ui, text: String) -> Label:
	return ui.wrap_lbl(text, 8, Style.DIM, maxf(300.0, ui.content_size().x - 30.0))

## The systems' career_lines() ("Escorts 3  //  bounties 1") as a card: every
## "name number" part becomes a stat, everything else stays a line.
static func stat_card(ui, w: float, look: Dictionary, col: Color, title: String, lines: Array) -> PanelContainer:
	var re := RegEx.create_from_string("^([^\\d]+?):? ([x+-]?₢?\\d[\\d.,KMBT]*(?: of \\d+)?(?: \\([^)]*\\))?)$")
	var chips: Array = []
	var rest: Array = []
	for ln in lines:
		for part in str(ln).replace("  ·  ", "  //  ").split("  //  "):
			var m := re.search(part.strip_edges())
			if m != null:
				var zero := m.get_string(2) in ["0", "₢0"]
				chips.append(["%s  %s" % [m.get_string(1).left(1).to_upper() + m.get_string(1).substr(1), m.get_string(2)], Style.DIM if zero else col])
			elif part.strip_edges() != "":
				rest.append([part.strip_edges(), Style.TEXT])
	return card(ui, w, {"col": col, "title": title, "chips": chips, "lines": rest}.merged(look))

# --------------------------------------------------------------- portraits

const SIDE_COL := {"concord": "#7fb2ff", "customs": "#7fb2ff", "rust": "#e8655a", "vharr": "#c77bff", "charter": "#5fe0c0",
	"toll_line": "#d9b36a", "colonies": "#8fe07a", "frontier": "#9fd0c0", "prospectors": "#ffce69", "wreckwrights": "#ff9a4a",
	"lantern": "#ffcf5a", "cinder_hand": "#ff5a4a", "shears": "#c9604a", "evening_set": "#e07aa8", "oruun": "#b48cff", "thessil": "#8fcd6e"}
const SKIN := ["#f0c8a4", "#dca67c", "#b97d55", "#8d5a3b", "#6a4029", "#e6b48e"]
const HAIR := ["#2a2224", "#4a3024", "#7a4a2a", "#b98a4a", "#8a8f98", "#d8dce2", "#a8442a"]
const HATCH := ["#8a5fb8", "#5f7fb0", "#a85f8a"]          # Vharr chitin
const BEARDS := ["Sorrel", "Tarrant", "Teague", "Faulk", "Harrow", "Achterberg", "Rennick"]
const FACE_N := 20

static var _faces := {}

static func side_col(side: String) -> Color:
	return Color(str(SIDE_COL.get(side, "#9fb4c8")))

## A drawn head and shoulders for a named character: the same look every
## time for the same name. role and side pick the clothes (an admiral's cap,
## a fixer's hood, a broker's headset, a hunter's visor), the Vharr are not
## human at all.
static func face(who: String, role: String, side: String, scale := 5) -> TextureRect:
	var r := TextureRect.new()
	r.texture = face_pic(who, role, side, scale)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2.ONE * (FACE_N * scale / 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## The picture by itself (the radio card draws it too).
static func face_pic(who: String, role: String, side: String, scale := 5) -> Texture2D:
	var key := "%s|%s|%s|%d" % [who, role, side, scale]
	if not _faces.has(key):
		var px := FACE_N * scale / 2
		var pic := Cast.portrait(who if Cast.has(who) else Cast.key_of(who))      # the stories' own people
		if pic == null:
			pic = Portrait.of(Portrait.person(who))
		_faces[key] = pic if pic != null else DPITexture.create_from_string(_face_svg(who, role, side, px))
	return _faces[key]

static func _face_svg(who: String, role: String, side: String, px: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(who)
	var cells := {}
	var fill := func(x0: int, y0: int, x1: int, y1: int, c: Color):
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				cells[Vector2i(x, y)] = c
	var coat := side_col(side).darkened(0.45)
	var trim := side_col(side)
	var gold := Color("#ffce69")
	# shoulders and collar
	fill.call(4, 16, 15, 16, coat)
	fill.call(2, 17, 17, 17, coat)
	fill.call(1, 18, 18, 19, coat)
	fill.call(9, 16, 10, 19, coat.darkened(0.3))
	fill.call(7, 16, 8, 16, trim)
	fill.call(11, 16, 12, 16, trim)
	if role in ["leader", "admiral"]:
		fill.call(2, 17, 4, 17, gold)
		fill.call(15, 17, 17, 17, gold)
	if role == "admiral":
		fill.call(13, 18, 15, 18, gold)
	if side == "vharr":
		var ch := Color(HATCH[rng.randi() % HATCH.size()])
		fill.call(8, 14, 11, 15, ch.darkened(0.4))
		fill.call(6, 5, 13, 12, ch)
		fill.call(7, 13, 12, 13, ch.darkened(0.15))
		fill.call(12, 5, 13, 12, ch.darkened(0.25))
		var horn := 1 + rng.randi() % 3
		for k in range(horn + 1):
			fill.call(5 - k, 5 - k, 6 - k, 5 - k, ch.lightened(0.2))
			fill.call(13 + k, 5 - k, 14 + k, 5 - k, ch.lightened(0.2))
		fill.call(9, 3, 10, 6, ch.lightened(0.25))
		var eye := Color("#8dffea")
		for e in [Vector2i(7, 8), Vector2i(8, 8), Vector2i(11, 8), Vector2i(12, 8), Vector2i(8, 10), Vector2i(11, 10)]:
			cells[e] = eye
		fill.call(9, 12, 10, 13, ch.darkened(0.55))
	elif side == "oruun":
		# purple and gold: a swept crest where humans have hair, four gold eyes
		var ok := Color("#8a68c8").lightened(rng.randf() * 0.15)
		fill.call(8, 13, 11, 15, ok.darkened(0.3))
		fill.call(6, 5, 13, 12, ok)
		fill.call(7, 13, 12, 13, ok.darkened(0.12))
		fill.call(13, 5, 13, 12, ok.darkened(0.2))
		for k in range(4):
			fill.call(6 + k, 4 - k, 14 + k, 4 - k, ok.darkened(0.35 - 0.08 * k))
			fill.call(14, 5 + k, 16 - k / 2, 5 + k, ok.darkened(0.3))
		fill.call(9, 1, 10, 6, gold.darkened(0.1))
		for e in [Vector2i(7, 9), Vector2i(8, 9), Vector2i(11, 9), Vector2i(12, 9), Vector2i(8, 7), Vector2i(11, 7)]:
			cells[e] = gold.lightened(0.25)
		fill.call(9, 12, 10, 12, ok.darkened(0.45))
	else:
		var sk := Color(SKIN[rng.randi() % SKIN.size()])
		var hr := Color(HAIR[rng.randi() % HAIR.size()])
		if who.contains("Elder") or who.contains("Old ") or who.contains("Mother"):
			hr = Color("#d8dce2")
		fill.call(8, 13, 11, 15, sk.darkened(0.25))
		fill.call(6, 5, 13, 13, sk)
		fill.call(13, 6, 13, 12, sk.darkened(0.16))
		fill.call(7, 14, 12, 14, sk.darkened(0.12))
		cells.erase(Vector2i(6, 13))
		cells.erase(Vector2i(13, 13))
		cells[Vector2i(5, 9)] = sk.darkened(0.1)
		cells[Vector2i(14, 9)] = sk.darkened(0.2)
		# brows, eyes, nose, mouth
		fill.call(7, 8, 8, 8, hr.darkened(0.2))
		fill.call(11, 8, 12, 8, hr.darkened(0.2))
		for ex in [7, 11]:
			cells[Vector2i(ex, 9)] = Color("#f4f6f8")
			cells[Vector2i(ex + 1, 9)] = Color("#1d2430")
		fill.call(10, 10, 10, 11, sk.darkened(0.18))
		fill.call(8 if rng.randf() < 0.5 else 9, 12, 11, 12, sk.darkened(0.42))
		# hair: crop, side part, long, bun, shaved, mohawk
		var hs := rng.randi() % 6
		if hs != 4:
			fill.call(6, 4, 13, 5, hr)
		match hs:
			0:
				fill.call(6, 6, 6, 7, hr)
				fill.call(13, 6, 13, 7, hr)
			1:
				fill.call(5, 5, 9, 6, hr)
				fill.call(5, 7, 5, 9, hr)
			2:
				fill.call(5, 5, 5, 14, hr)
				fill.call(14, 5, 14, 14, hr)
				fill.call(6, 6, 7, 6, hr)
			3:
				fill.call(8, 1, 11, 3, hr)
				fill.call(5, 5, 5, 8, hr)
				fill.call(14, 5, 14, 8, hr)
			4:
				fill.call(7, 4, 12, 4, sk.lightened(0.08))
			5:
				fill.call(9, 2, 11, 5, hr.lightened(0.15))
		if BEARDS.any(func(b): return who.ends_with(b)):
			fill.call(6, 11, 6, 13, hr)
			fill.call(13, 11, 13, 13, hr)
			fill.call(7, 13, 12, 14, hr)
			fill.call(9, 12, 10, 12, sk.darkened(0.42))
		match role:
			"admiral":
				fill.call(5, 2, 14, 4, coat)
				fill.call(5, 5, 14, 5, trim)
				fill.call(5, 6, 14, 6, Color("#161b24"))
				fill.call(9, 3, 10, 4, gold)
			"dealer":
				fill.call(5, 3, 14, 4, coat)
				fill.call(4, 5, 5, 15, coat)
				fill.call(14, 5, 15, 15, coat.darkened(0.2))
				fill.call(6, 5, 13, 6, coat.darkened(0.45))
			"broker":
				fill.call(4, 8, 5, 10, Color("#2b3442"))
				fill.call(5, 11, 7, 12, Color("#2b3442"))
				cells[Vector2i(8, 12)] = Color("#3ee8ff")
				fill.call(11, 9, 13, 9, Color("#3ee8ff"))
			"rival":
				fill.call(6, 8, 13, 9, Color("#ff7a3a"))
				fill.call(6, 8, 13, 8, Color("#ffb37a"))
	var by := {}
	for c in cells:
		var h: String = (cells[c] as Color).to_html(false)
		if not by.has(h):
			by[h] = PackedStringArray()
		by[h].append('<rect x="%d" y="%d" width="1.04" height="1.04" rx="0.16"/>' % [c.x, c.y])
	var out := PackedStringArray()
	out.append('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d"><defs><linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#%s"/><stop offset="1" stop-color="#0b111b"/></linearGradient><linearGradient id="s" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#ffffff" stop-opacity="0.16"/><stop offset="1" stop-color="#000000" stop-opacity="0.28"/></linearGradient></defs><rect width="%d" height="%d" fill="url(#b)"/>' % [px, px, FACE_N, FACE_N, trim.darkened(0.62).to_html(false), FACE_N, FACE_N])
	for h in by:
		out.append('<g fill="#%s">%s</g>' % [h, "".join(by[h])])
	out.append('<rect width="%d" height="%d" fill="url(#s)"/></svg>' % [FACE_N, FACE_N])
	return "".join(out)
