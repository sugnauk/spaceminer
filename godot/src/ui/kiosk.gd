extends RefCounted
## Kiosk kit (v0.28, issue #98): the one frame for every counter and terminal
## on foot. A right-hand kit plate (gunmetal, chamfered, 2 px edge in the
## brand's colour, a corner tab), a header with the brand icon, name and your
## standing, tabs, a list, a stat sheet with deltas against what you have
## fitted, then one big action bar with its key. Footer: "[Esc] leave counter
## · [Q][E] browse".
##
## CharPanels.Base (every on-foot panel), the sales hall Deal and Desk, and
## the exchange's display card all build from these helpers, so learning one
## counter teaches them all. Colours come from ui_style.gd only ("kit for
## hardware": plates, not neon glass). Styleboxes are cached per colour.

const Style := preload("res://src/ui/ui_style.gd")

## Width of the kiosk on desktop (share of the screen, clamped) and on touch
## (the proposal's right 60%).
const DESK_SHARE := 0.36
const DESK_MIN := 380.0
const DESK_MAX := 600.0
const TOUCH_SHARE := 0.6
## Finger-sized targets on touch (logical px; the touch view is 640x360, so
## one px is about one dp on a phone held in landscape).
const TOUCH_BAR_H := 44.0
const TOUCH_ROW_H := 32.0
const DESK_BAR_H := 38.0

static var _frames := {}
static var _bars := {}

## Kit plate 9-patch: gunmetal gradient, 2 px edge in the tint, cut top-left
## and bottom-right corners, a tint tab on the top-left cut.
static func frame(tint: Color, margin := 12.0) -> StyleBoxTexture:
	var key := tint.to_html() + str(margin)
	if _frames.has(key):
		return _frames[key]
	var n := 40
	var cut := 9
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var edge := Style.STEEL.lerp(tint, 0.55)
	var top := Color(Style.GUN.r, Style.GUN.g, Style.GUN.b, 0.97)
	var bot := Color(Style.GUN_DEEP.r, Style.GUN_DEEP.g, Style.GUN_DEEP.b, 0.98)
	for y in range(n):
		var fill := top.lerp(bot, float(y) / float(n - 1))
		for x in range(n):
			var a := x + y
			var b := (n - 1 - x) + (n - 1 - y)
			if a < cut or b < cut:
				continue
			var d := mini(mini(x, y), mini(n - 1 - x, n - 1 - y))
			var on_edge := d < 2 or a < cut + 2 or b < cut + 2
			img.set_pixel(x, y, edge if on_edge else fill)
	# the brand tab along the cut corner and a short bar on the top edge
	for k in range(cut + 2):
		for t in range(3):
			var px := k
			var py := cut - k + t
			if px >= 0 and py >= 0 and px < n and py < n:
				img.set_pixel(px, py, tint)
	for x in range(cut, cut + 12):
		for y in range(3):
			img.set_pixel(x, y, tint)
	var st := StyleBoxTexture.new()
	st.texture = ImageTexture.create_from_image(img)
	for s in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		st.set_texture_margin(s, 18)
	st.content_margin_left = margin
	st.content_margin_right = margin
	st.content_margin_top = margin * 0.8
	st.content_margin_bottom = margin * 0.6
	st.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	st.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	_frames[key] = st
	return st

## Flat bar faces (action bars, list rows). state: "lit" (brand fill),
## "line" (outlined), "sel" (selected row), "off" (disabled).
static func bar(state: String, tint: Color) -> StyleBoxFlat:
	var key := state + tint.to_html()
	if _bars.has(key):
		return _bars[key]
	var s := StyleBoxFlat.new()
	s.set_border_width_all(2)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	s.corner_detail = 1
	match state:
		"lit":
			s.bg_color = tint
			s.border_color = tint.lightened(0.25)
		"hot":
			s.bg_color = tint.lightened(0.18)
			s.border_color = Style.WHITE
		"sel":
			s.bg_color = Color(tint.r, tint.g, tint.b, 0.16)
			s.border_color = tint
		"off":
			s.bg_color = Color(Style.GUN.r, Style.GUN.g, Style.GUN.b, 0.7)
			s.border_color = Color(Style.STEEL.r, Style.STEEL.g, Style.STEEL.b, 0.7)
		_:
			s.bg_color = Color(Style.GUN_DEEP.r, Style.GUN_DEEP.g, Style.GUN_DEEP.b, 0.75)
			s.border_color = Style.STEEL_LIGHT
	_bars[key] = s
	return s

## A key in a chip, e.g. [E]. Empty text gives an empty (hidden) chip.
static func key_chip(g, text: String, col: Color = Style.WHITE, ink := false) -> Label:
	var l: Label = g.ui.lbl(text, 8, Style.INK if ink else col)
	l.add_theme_font_override("font", g.ui.ui_bold)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0, 0, 0, 0.12) if ink else Color(col.r, col.g, col.b, 0.1)
	s.border_color = Style.INK if ink else col
	s.set_border_width_all(1)
	s.content_margin_left = 5
	s.content_margin_right = 5
	l.add_theme_stylebox_override("normal", s)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.visible = text != ""
	return l

## Tracked-caps label (tabs, section heads).
static func caps(g, text: String, col: Color, size := 8) -> Label:
	var l: Label = g.ui.lbl(text, size, col)
	l.add_theme_font_override("font", g.ui.ui_caps)
	return l

## The key label for an action on the device in use ("" on touch: you tap).
static func key_for(g, action: String) -> String:
	if g.touch:
		return ""
	if action == "accept":
		return "A" if g.controls.shown_device() == "pad" else "Enter"
	return str(g.controls.label(action))

## Big action bar: the brand fill, the label in tracked caps and the key chip
## on the right. lit false gives the outlined secondary bar. The button's
## text stays the plain label so code and tests can find it.
static func action_bar(g, text: String, cb: Callable, tint: Color, key := "", lit := true, disabled := false, tip := "") -> Button:
	var b: Button = g.ui.btn(text, cb, disabled, tip, 8)
	b.add_theme_font_override("font", g.ui.ui_caps)
	b.custom_minimum_size.y = TOUCH_BAR_H if g.touch else DESK_BAR_H
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ink := lit and not disabled
	var fc: Color = Style.INK if ink else (g.ui.C_DIM if disabled else Style.WHITE)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, fc)
	b.add_theme_color_override("font_disabled_color", g.ui.C_DIM)
	b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	if disabled:
		for k in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(k, bar("off", tint))
	elif lit:
		b.add_theme_stylebox_override("normal", bar("lit", tint))
		b.add_theme_stylebox_override("hover", bar("hot", tint))
		b.add_theme_stylebox_override("pressed", bar("hot", tint))
		b.add_theme_stylebox_override("focus", bar("hot", tint))
	else:
		b.add_theme_stylebox_override("normal", bar("line", tint))
		b.add_theme_stylebox_override("hover", bar("sel", tint))
		b.add_theme_stylebox_override("pressed", bar("sel", tint))
		b.add_theme_stylebox_override("focus", bar("sel", tint))
	if key != "":
		var chip := key_chip(g, key, Style.WHITE, ink)
		chip.anchor_left = 1.0
		chip.anchor_right = 1.0
		chip.anchor_top = 0.5
		chip.anchor_bottom = 0.5
		chip.offset_left = -10.0
		chip.offset_right = -10.0
		chip.offset_top = -10.0
		chip.offset_bottom = 10.0
		chip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		chip.grow_vertical = Control.GROW_DIRECTION_BOTH
		chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(chip)
		b.set_meta("key_chip", chip)
	return b

## List row (a thing you can pick): name on top, a gold or red sub line.
static func list_row(g, title: String, sub: String, sub_col: Color, tint: Color, selected: bool, cb: Callable, disabled := false) -> Button:
	var b: Button = g.ui.btn(title + "\n" + sub if sub != "" else title, cb, disabled, "", 8)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = (TOUCH_ROW_H + 8.0 if sub != "" else TOUCH_ROW_H) if g.touch else 0.0
	b.add_theme_stylebox_override("normal", bar("sel" if selected else "line", tint))
	b.add_theme_stylebox_override("hover", bar("sel", tint))
	b.add_theme_stylebox_override("pressed", bar("sel", tint))
	b.add_theme_color_override("font_color", Style.WHITE if not disabled else g.ui.C_DIM)
	b.add_theme_color_override("font_hover_color", Style.WHITE)
	b.add_theme_color_override("font_pressed_color", Style.WHITE)
	b.add_theme_color_override("font_hover_pressed_color", Style.WHITE)
	if sub != "":
		b.set_meta("sub_col", sub_col)
	return b

## Tab strip: tracked caps with the brand underline on the open tab.
## tabs: [[id, label], ...]. on_pick(id).
static func tab_strip(g, tabs: Array, current: String, tint: Color, on_pick: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	for tb in tabs:
		var id: String = str(tb[0])
		var on: bool = id == current
		var b: Button = g.ui.btn(str(tb[1]), func(): on_pick.call(id), false, "", 8)
		b.add_theme_font_override("font", g.ui.ui_caps)
		b.custom_minimum_size.y = TOUCH_BAR_H if g.touch else 0.0
		var line := Style.tab_line(tint, on, 9)
		for k in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, line if k != "hover" or on else Style.tab_line(tint, true, 9))
		var fc: Color = Style.WHITE if on else g.ui.C_DIM
		b.add_theme_color_override("font_color", fc)
		b.add_theme_color_override("font_hover_color", Style.WHITE)
		b.add_theme_color_override("font_pressed_color", Style.WHITE)
		b.set_meta("tab_id", id)
		h.add_child(b)
	return h

## Stat sheet: rows of [label, value, delta text, good] where good is true
## (green), false (red) or null (no colour). Returns a GridContainer.
static func stat_sheet(g, rows: Array) -> GridContainer:
	var gr := GridContainer.new()
	gr.columns = 3
	gr.add_theme_constant_override("h_separation", 10)
	gr.add_theme_constant_override("v_separation", 2)
	for r in rows:
		var k: Label = g.ui.lbl(str(r[0]), 8, g.ui.C_TEXT)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gr.add_child(k)
		var v: Label = g.ui.lbl(str(r[1]), 8, Style.WHITE)
		v.add_theme_font_override("font", g.ui.ui_bold)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		gr.add_child(v)
		var dcol: Color = g.ui.C_DIM
		if r.size() > 3 and r[3] != null:
			dcol = Style.GOOD if bool(r[3]) else Style.BAD
		var d: Label = g.ui.lbl(str(r[2]) if r.size() > 2 else "", 8, dcol)
		d.add_theme_font_override("font", g.ui.ui_bold)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		d.custom_minimum_size.x = 44
		gr.add_child(d)
	return gr

# ------------------------------------------------------------ deltas

## Stat names and which way is better for ship equipment numbers.
const EQ_STATS := {
	"dmg": ["Damage", true], "range": ["Range", true], "energy": ["Energy use", false], "heat": ["Heat", false],
	"mass": ["Mass", false], "thrust": ["Thrust", true], "speed": ["Top speed", true], "turn": ["Turn rate", true],
	"cap": ["Capacity", true], "output": ["Power output", true], "capacitor": ["Capacitor", true],
	"rare": ["Rare finds", true], "labels": ["Labels", true], "reach": ["Reach", true], "rate": ["Pull rate", true],
	"streams": ["Streams", true], "cool": ["Cooling", true], "buffer": ["Heat buffer", true], "boost": ["Boost", true],
}

static func num_text(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return str(int(roundf(v)))
	return "%.1f" % v

static func delta_text(d: float) -> String:
	if absf(d) < 0.001:
		return "="
	return ("+" if d > 0.0 else "-") + num_text(absf(d))

## Stat rows of a piece of ship equipment against what's fitted in its slot.
static func equipment_rows(g, slot: String, i: int) -> Array:
	var list: Array = g.db.data.EQUIPMENT.get(slot, [])
	if i < 0 or i >= list.size():
		return []
	var m: Dictionary = list[i]
	var cur_i := int(g.S.equipment.get(slot, -1)) if g.S.has("equipment") else -1
	var cur: Dictionary = list[cur_i] if cur_i >= 0 and cur_i < list.size() else {}
	var rows: Array = []
	for k in EQ_STATS:
		if not m.has(k) or not (m[k] is float or m[k] is int):
			continue
		var v := float(m[k])
		var info: Array = EQ_STATS[k]
		if cur.is_empty() or cur_i == i:
			rows.append([info[0], num_text(v), "", null])
			continue
		var d := v - float(cur.get(k, 0.0))
		var good = null if absf(d) < 0.001 else ((d > 0.0) == bool(info[1]))
		rows.append([info[0], num_text(v), delta_text(d), good])
	return rows

## Name of what's fitted in a ship slot, or "".
static func fitted_name(g, slot: String) -> String:
	var list: Array = g.db.data.EQUIPMENT.get(slot, [])
	var cur_i := int(g.S.equipment.get(slot, -1)) if g.S.has("equipment") else -1
	return str(list[cur_i].name) if cur_i >= 0 and cur_i < list.size() else ""

## Stat rows of a hull (s) against the one you fly (c), both as
## sales_ui Sheet.stats dictionaries; same: it is the one you fly.
static func hull_rows(s: Dictionary, c: Dictionary, same: bool) -> Array:
	var defs := [["Hull", "hull", true], ["Shields", "shield", true], ["Cargo cells", "cargo", true], ["Agility", "agility", true], ["Top speed", "speed", true]]
	var rows: Array = []
	for dfn in defs:
		var v := float(s[dfn[1]])
		if same:
			rows.append([dfn[0], num_text(v), "", null])
		else:
			var d := v - float(c[dfn[1]])
			rows.append([dfn[0], num_text(v), delta_text(d), null if absf(d) < 0.001 else d > 0.0])
	return rows

# ----------------------------------------------------------- standing

## "Concord standing: Friendly (-3%)" for the station you're at, or "".
static func standing_text(g) -> String:
	var rp = g.get("reputation")
	if rp == null or not rp.has_method("station_faction"):
		return ""
	var key: String = str(rp.station_faction(int(rp.here())))
	if key == "" or not rp.known(key):
		return ""
	var r: int = rp.rank(key)
	var disc: float = rp.DISCOUNT[clampi(r, 0, rp.DISCOUNT.size() - 1)]
	return "%s standing: %s%s" % [str(rp.name_of(key)), str(rp.rank_name(key)), (" (-%d%%)" % int(roundf(disc * 100.0))) if disc > 0.0 else ""]

static var _skins := {}

## The UI theme re-tinted for a brand (hover, pressed and focus take its
## colour), cached per theme and tint.
static func skin(g, tint: Color) -> Theme:
	var base: Theme = g.ui.theme_res
	var key := "%d%s" % [base.get_instance_id(), tint.to_html()]
	if not _skins.has(key):
		if _skins.size() > 40:
			_skins.clear()
		_skins[key] = Style.skin(base, tint)
	return _skins[key]

## Stat rows of a personal gun against the one you hold (personal.gd WEAPONS).
static func gun_rows(g, key: String) -> Array:
	var p = g.get("personal")
	if p == null:
		return []
	var w: Dictionary = p.WEAPONS.get(key, {})
	if w.is_empty():
		return []
	var cur_key := str(p.gun().get("key", ""))
	var c: Dictionary = p.WEAPONS.get(cur_key, {})
	var rows: Array = []
	for dfn in [["Damage", "dmg", true], ["Shots a second", "rate", true], ["Magazine", "mag", true], ["Range (m)", "range", true]]:
		# range in metres, as the card's description gives it (10 wu a metre)
		var unit := 0.1 if dfn[1] == "range" else 1.0
		var v := float(w.get(dfn[1], 0.0)) * (float(w.get("pellets", 1)) if dfn[1] == "dmg" else 1.0) * unit
		if c.is_empty() or cur_key == key:
			rows.append([dfn[0], num_text(v), "", null])
		else:
			var cv := float(c.get(dfn[1], 0.0)) * (float(c.get("pellets", 1)) if dfn[1] == "dmg" else 1.0) * unit
			var d := v - cv
			rows.append([dfn[0], num_text(v), delta_text(d), null if absf(d) < 0.001 else d > 0.0])
	return rows

## Ship abilities stage 3: a hull's built-in abilities (abilities.gd HULL),
## one row each with its key, a tile in the ability's colour and what it
## does, for ship shops, the sales hall and the shipyard. null if none.
static func ability_box(g, hull_id: int, width := 300.0) -> Control:
	var ab = g.get("abilities")
	if ab == null:
		return null
	var ks: Array = ab.listed(hull_id)
	if ks.is_empty():
		return null
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.add_child(caps(g, "BUILT-IN ABILITIES", Style.CYAN))
	for i in range(ks.size()):
		var d: Dictionary = ab.def(str(ks[i]))
		var col: Color = d.get("col", Color.WHITE)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var tile := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col, 0.18)
		sb.border_color = col
		sb.set_border_width_all(1)
		sb.set_content_margin_all(2)
		tile.add_theme_stylebox_override("panel", sb)
		tile.custom_minimum_size = Vector2(34, 22)
		var tl: Label = g.ui.lbl(str(d.get("short", "?")), 8, col.lightened(0.3))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.add_child(tl)
		row.add_child(tile)
		var txt := VBoxContainer.new()
		txt.add_theme_constant_override("separation", 0)
		var nm: Label = g.ui.lbl("%d  %s" % [i + 1, str(d.get("name", ks[i]))], 8, Style.WHITE)
		nm.add_theme_font_override("font", g.ui.ui_bold)
		txt.add_child(nm)
		txt.add_child(g.ui.wrap_lbl(str(d.get("desc", "")), 7, g.ui.C_DIM, width - 44.0))
		row.add_child(txt)
		box.add_child(row)
	if g.get("ults") != null:
		var u: Dictionary = g.ults.def(g.ults.kind(hull_id))
		var un: Label = g.ui.lbl("%s  %s" % [g.controls.label("ult"), str(u.name)], 8, Color("#ffd24a"))
		un.add_theme_font_override("font", g.ui.ui_bold)
		box.add_child(caps(g, "ULTIMATE (WAR CHARGE)", Color("#ffd24a")))
		box.add_child(un)
		box.add_child(g.ui.wrap_lbl(str(u.desc), 7, g.ui.C_DIM, width))
	return box
