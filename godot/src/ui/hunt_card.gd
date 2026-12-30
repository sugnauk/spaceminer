extends RefCounted
## The card of a big hunt (src/careers/big_hunts.gd): who sends you, the
## kinds of giant as tiles, three to a row (a question mark until you have met one, then your
## best kill), what you have learned if you know what this one is, and what
## bait you can bring. Used by the Contracts app (app_contracts.gd) and the
## station boards (contract_board.gd), beside run_card.gd.

const Style := preload("res://src/ui/ui_style.gd")
const Kit := preload("res://src/ui/ui_kit.gd")
const PageKit := preload("res://src/ui/page_kit.gd")
const Hunts := preload("res://src/careers/big_hunts.gd")
const Giants := preload("res://src/planets/giants/giants.gd")

static func wants(_g, e: Dictionary) -> bool:
	return e.get("gm") is Dictionary and Giants.on(e.gm) and Hunts.hers(e.gm)

static func build(g, m: Dictionary, w: float) -> VBoxContainer:
	var ui = g.ui
	var kind := str(m.hunt.kind)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.set_meta("hunt", kind)
	var pd: Dictionary = g.people.def(Hunts.WHO)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(PageKit.face(g.people.name_of(Hunts.WHO), str(pd.get("role", "")), str(pd.get("side", "")), 4))
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_child(ui.lbl(g.people.name_of(Hunts.WHO), 8, Style.WHITE))
	hv.add_child(ui.lbl(str(pd.get("title", "")), 8, Style.DIM))
	h.add_child(hv)
	v.add_child(h)
	v.add_child(Kit.text(ui, "label", "Your hunts", Style.ACCENT))
	var row := GridContainer.new()
	row.columns = 3
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	v.add_child(row)
	var ks: Array = Giants.KINDS.keys()
	var tw := floorf((w - 6.0 * (row.columns - 1)) / row.columns)
	for k in ks:
		row.add_child(_tile(g, str(k), str(k) == kind and g.bhunts.knows(kind), tw))
	if g.bhunts.knows(kind):
		v.add_child(ui.wrap_lbl("You know this one: a %s. %s." % [str(Giants.row(m.hunt).name), str(Giants.row(m.hunt).tip)], 8, Style.GOOD, w))
	else:
		v.add_child(ui.wrap_lbl("Nobody can say what it is. The signs near the camp will tell you.", 8, Style.TEXT, w))
	var bring: Array = []
	for b in Hunts.BAITS:
		var need: Array = Hunts.BAITS[b].need
		bring.append("%d x %s (you have %d)" % [int(need[1]), str(g.loadout.item_name(str(need[0]))).to_lower(), g.loadout.pack_count(str(need[0]))])
	v.add_child(ui.wrap_lbl("Bait is waiting at the camp. For a better one, bring %s." % " or ".join(bring), 8, Style.DIM, w))
	return v

static func _tile(g, kind: String, here: bool, w: float) -> PanelContainer:
	var known: bool = g.bhunts.knows(kind)
	var n: int = g.giants.kills(kind)
	var best := 0
	for x in g.giants.st().heads:
		if str(x.kind) == kind:
			best = maxi(best, int(x.tier))
	var col: Color = Style.GOLD if n > 0 else (Style.CYAN if known else Style.STEEL_LIGHT)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(w, 86)
	p.set_meta("hunt_tile", "killed" if n > 0 else ("met" if known else "blank"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(col, 0.20 if here else 0.10)
	sb.border_color = Color(col, 1.0 if here else 0.45)
	sb.set_border_width_all(2 if here else 1)
	sb.set_content_margin_all(5)
	p.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var pic: Texture2D = g.vworld.thumb(str(Giants.KINDS[kind].get("trophy", "vx_gb_worm_jaw")), Vector2i(72, 40)) if known and g.get("vworld") != null else null
	if pic != null:
		var r := TextureRect.new()
		r.texture = pic
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		r.custom_minimum_size = Vector2(w - 12.0, 36)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(r)
	var lines: Array = [["?", 22, Style.DIM]]
	if known:
		lines = [[str(Giants.KINDS[kind].name), 11, Style.WHITE], ["%d killed, %s" % [n, g.ground.tier_name({"tier": best})] if n > 0 and best > 0 else ("%d killed" % n if n > 0 else "Not killed yet"), 10, col]]
	for x in lines:
		var l: Label = g.ui.lbl(str(x[0]), 8, x[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = w - 12.0
		l.add_theme_font_size_override("font_size", int(x[1]))
		v.add_child(l)
	return p
