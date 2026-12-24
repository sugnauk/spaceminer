extends RefCounted
## Records window (v0.27, issue #109): the Codex and Achievements pages.
##
## One builder fills any container: since v0.28 they are the Wristlink's
## Records app (the "codex" and "achievements" pages), in space and on foot
## alike. The page state (chosen
## category and entry, achievement filter) lives on g.codex so it survives
## rebuilds.
##
## Codex: categories down the left with their counts and NEW marks, the
## entries of the chosen category in the middle (??? for locked ones), and
## the chosen entry's text on the right, or its hint while locked.
## Achievements: totals per tier, a category filter, and tiered cards with
## progress toward the ones still locked.

const Style := preload("res://src/ui/ui_style.gd")
const PageStage := preload("res://src/ui/page_stage.gd")
const Models := preload("res://src/ui/page_model.gd")
const CodexModel := preload("res://src/ui/codex_model.gd")
const PlanetHD := preload("res://src/galaxy/planet_hd.gd")
const Feats := preload("res://src/progression/feats.gd")

var g
var ui
var on_change: Callable          # rebuild after a click (the overlay); the window refreshes itself

func _init(game, changed := Callable()):
	g = game
	ui = game.ui
	on_change = changed

func _changed():
	if on_change.is_valid():
		on_change.call()

## A button that changes page state. In the command window ui.btn refreshes
## the window after the callback; in the overlay on_change rebuilds it.
func _btn(text: String, cb: Callable, tip := "") -> Button:
	var b: Button = ui.btn(text, func():
		cb.call()
		_changed(), false, tip, 8)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	return b

func build(parent: Container, page: String, width := 900.0):
	if g.get("codex") == null or g.S.is_empty():
		parent.add_child(ui.lbl("Nothing recorded yet.", 8, ui.C_DIM))
		return
	if page == "achievements":
		build_achievements(parent, width)
	else:
		build_codex(parent, width)

# ------------------------------------------------------------------ codex

func build_codex(parent: Container, width: float):
	var cx = g.codex
	parent = PageStage.page(ui, parent)
	var n: int = cx.count()
	var tot: int = cx.total()
	var head: HBoxContainer = ui.hbox([ui.lbl("%d / %d" % [n, tot], 16, ui.C_CYAN), ui.lbl("  ENTRIES DISCOVERED", 8, ui.C_DIM)])
	if cx.unread() > 0:
		head.add_child(ui.lbl("   %d NEW" % cx.unread(), 8, ui.C_GOLD))
	parent.add_child(head)
	var pb = ui.bar(minf(640.0, width), 6, ui.C_CYAN)
	pb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pb.value = float(n) / maxf(1.0, float(tot))
	parent.add_child(pb)
	parent.add_child(ui.spacer(6))
	var known := false
	for c in cx.cats():
		if str(c.key) == cx.ui_cat:
			known = true
	if not known and not cx.cats().is_empty():
		cx.ui_cat = str(cx.cats()[0].key)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	# categories
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 190
	left.add_theme_constant_override("separation", 3)
	row.add_child(left)
	for c in cx.cats():
		var key := str(c.key)
		var nn: int = cx.unread(key)
		var label := "%s  %d/%d%s" % [str(c.name), cx.count(key), cx.in_cat(key).size(), ("  • %d new" % nn) if nn > 0 else ""]
		var b := _btn(label, func():
			cx.ui_cat = key
			cx.ui_entry = "")
		b.custom_minimum_size.x = 190
		if key == cx.ui_cat:
			b.add_theme_stylebox_override("normal", ui.theme_res.get_stylebox("pressed", "Button"))
			b.add_theme_color_override("font_color", Style.INK)
		left.add_child(b)
	# entries of the category
	var list: Array = cx.in_cat(cx.ui_cat)
	if cx.ui_entry == "" or str(cx.entry(cx.ui_entry).get("cat", "")) != cx.ui_cat:
		cx.ui_entry = ""
		for e in list:
			if cx.is_unlocked(str(e.key)):
				cx.ui_entry = str(e.key)
				break
		if cx.ui_entry == "" and not list.is_empty():
			cx.ui_entry = str(list[0].key)
	var mid := VBoxContainer.new()
	mid.custom_minimum_size.x = 240
	mid.add_theme_constant_override("separation", 2)
	row.add_child(mid)
	for e in list:
		var key := str(e.key)
		var on: bool = cx.is_unlocked(key)
		var label := (str(e.title) if on else "???") + ("  NEW" if cx.is_new(key) else "")
		var b := _btn(label, func(): cx.ui_entry = key, "" if on else str(e.hint))
		b.custom_minimum_size.x = 240
		if key == cx.ui_entry:
			b.add_theme_stylebox_override("normal", ui.theme_res.get_stylebox("pressed", "Button"))
			b.add_theme_color_override("font_color", Style.INK)
		elif not on:
			b.add_theme_color_override("font_color", ui.C_DIM)
		elif cx.is_new(key):
			b.add_theme_color_override("font_color", ui.C_CYAN)
		mid.add_child(b)
	# the entry
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", Style.panel(ui.C_CYAN, 10.0, Color(ui.C_CYAN, 0.6)))
	var tw := maxf(260.0, width - 470.0)
	right.custom_minimum_size = Vector2(tw, 200)
	right.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(right)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	right.add_child(v)
	var e: Dictionary = cx.entry(cx.ui_entry)
	if e.is_empty():
		v.add_child(ui.lbl("No entries here yet.", 8, ui.C_DIM))
		return
	v.add_child(_picture(str(e.key), cx.is_unlocked(str(e.key)), tw - 24.0))
	v.add_child(ui.lbl(cx.cat_name(str(e.cat)).to_upper(), 8, ui.C_DIM))
	if cx.is_unlocked(str(e.key)):
		v.add_child(ui.title_lbl(str(e.title).to_upper(), 16, Color.WHITE))
		v.add_child(ui.wrap_lbl(str(e.text), 8, ui.C_TEXT, tw - 24.0))
		cx.mark_read(str(e.key))
	else:
		v.add_child(ui.title_lbl("???", 16, ui.C_DIM))
		v.add_child(ui.wrap_lbl("Not yet discovered.  Hint: " + str(e.hint), 8, ui.C_DIM, tw - 24.0))

## The entry itself, standing over a projector: turn it by dragging. One you
## have not found yet: a ship is a dark shape, anything else is not shown.
func _picture(key: String, on: bool, w: float) -> Control:
	var px := Vector2(w, clampf(w * 0.5, 180.0, 330.0))
	var d: Dictionary = CodexModel.of(g, key)
	if d.has("world") and on:
		return PageStage.plate(_globe(str(d.world), px), ui.C_CYAN)
	if d.is_empty() or d.has("world") or not (on or key.begins_with("ship_")):
		var q: Label = ui.lbl("?", 32, Color(ui.C_DIM, 0.6))
		q.custom_minimum_size = px
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return PageStage.plate(q, ui.C_DIM, false)
	var spec: Dictionary = (d.spec as Dictionary).merged({"glow": Color(ui.C_CYAN, 0.7 if on else 0.35), "room": float(d.spec.room) * 0.9, "dim": 0.0 if on else 0.94}, true)
	return PageStage.plate(PageStage.showpiece(str(d.model), spec, px), ui.C_CYAN, on)

const GLOBE := {"body": 0.86, "tilt": 0.5, "lights": 0.8, "ring_in": 50.0, "ring_out": 51.0}

## A world of that kind.
func _globe(kind: String, px: Vector2) -> Control:
	var box := Control.new()
	box.custom_minimum_size = px
	var hd = PlanetHD.new(256)
	box.add_child(hd)
	var r := ColorRect.new()
	r.material = hd.material
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size = Vector2(px.y, px.y)
	r.position = (px - r.size) * 0.5
	box.add_child(r)
	for k in GLOBE:
		hd.material.set_shader_parameter(k, GLOBE[k])
	hd.show_planet(PlanetHD.describe({"type": kind, "seed": 1000 + hash(kind) % 500, "color": "#ffffff"}))
	return box

# ------------------------------------------------------------ achievements

func build_achievements(parent: Container, width: float):
	var fe = g.codex.feats
	var all: Array = fe.all()
	var n: int = fe.count_unlocked()
	var head: HBoxContainer = ui.hbox([ui.lbl("%d / %d" % [n, all.size()], 16, ui.C_GOLD), ui.lbl("  UNLOCKED", 8, ui.C_DIM)])
	for t in ["bronze", "silver", "gold"]:
		var have := 0
		var of := 0
		for a in all:
			if Feats.tier_of(a) == t:
				of += 1
				if fe.unlocked(str(a.key)):
					have += 1
		head.add_child(ui.lbl("    %s %d/%d" % [str(Feats.TIER_NAMES[t]).to_upper(), have, of], 8, Feats.TIER_COL[t]))
	parent.add_child(head)
	var pb = ui.bar(minf(640.0, width), 6, ui.C_GOLD)
	pb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pb.value = float(n) / maxf(1.0, float(all.size()))
	parent.add_child(pb)
	parent.add_child(ui.spacer(4))
	# category filter
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 4)
	chips.add_theme_constant_override("v_separation", 4)
	parent.add_child(chips)
	var cats: Array = [""] + fe.categories()
	if not g.codex.ui_ach_cat in cats:
		g.codex.ui_ach_cat = ""
	for c in cats:
		var key := str(c)
		var b := _btn("All" if key == "" else key, func(): g.codex.ui_ach_cat = key)
		if key == g.codex.ui_ach_cat:
			b.add_theme_stylebox_override("normal", ui.theme_res.get_stylebox("pressed", "Button"))
			b.add_theme_color_override("font_color", Style.INK)
		chips.add_child(b)
	parent.add_child(ui.spacer(6))
	var grid := GridContainer.new()
	grid.columns = 2 if g.touch else (4 if width > 1300.0 else 3)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	var shown: Array = all.filter(func(a): return g.codex.ui_ach_cat == "" or Feats.cat_of(a) == g.codex.ui_ach_cat)
	# unlocked first, then the rest in content order
	var order: Array = shown.filter(func(a): return fe.unlocked(str(a.key))) + shown.filter(func(a): return not fe.unlocked(str(a.key)))
	fe.cache.clear()
	for a in order:
		grid.add_child(card(a))

func card(a: Dictionary) -> PanelContainer:
	var fe = g.codex.feats
	var on: bool = fe.unlocked(str(a.key))
	var tier := Feats.tier_of(a)
	var col: Color = Feats.TIER_COL.get(tier, ui.C_GOLD)
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", Style.panel(col if on else Color(0, 0, 0, 0), 10.0, Color(col, 0.9) if on else Color(ui.C_STEEL_LIGHT, 0.6)))
	c.custom_minimum_size = Vector2(300, 66)
	var m := Models.of("feat", Feats.cat_of(a), g.db.data.ACHIEVEMENTS.find(a))
	var badge := PageStage.plate(PageStage.slot(m.model, m.spec.merged({"hover": c, "glow": Color(col, 0.55 if on else 0.0), "dim": 0.0 if on else 0.75}), Vector2(66, 58)), col if on else ui.C_STEEL_LIGHT, on)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nm: Label = ui.lbl(str(a.name).to_upper(), 8, Color.WHITE if on else ui.C_DIM)
	nm.add_theme_font_override("font", ui.ui_caps)
	var sub := Feats.cat_of(a) + ("  ·  " + str(Feats.TIER_NAMES[tier]) if tier != "" else "") + "  ·  +%d XP" % int(Feats.xp_of(a))
	var info: VBoxContainer = ui.vbox([nm, ui.wrap_lbl(str(a.desc), 8, ui.C_TEXT if on else Color(ui.C_DIM, 0.8), 210), ui.lbl(sub, 8, Color(col, 0.85) if on else Color(ui.C_DIM, 0.7))])
	var pr: Array = fe.progress_of(a)
	if not on and pr.size() == 2 and float(pr[1]) > 1.0:
		var bar = ui.bar(200, 4, col)
		bar.value = clampf(float(pr[0]) / float(pr[1]), 0.0, 1.0)
		info.add_child(ui.hbox([bar, ui.lbl("  %s / %s" % [g.fmt(minf(float(pr[0]), float(pr[1]))), g.fmt(float(pr[1]))], 8, ui.C_DIM)]))
	info.add_theme_constant_override("separation", 1)
	var h: HBoxContainer = ui.hbox([badge, info])
	h.add_theme_constant_override("separation", 8)
	c.add_child(h)
	c.set_meta("key", str(a.key))
	return c
