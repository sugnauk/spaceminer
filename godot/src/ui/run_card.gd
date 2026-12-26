extends RefCounted
## The card of a linked run (src/careers/runs.gd): the contact, the three jobs
## and the boss as four tiles in a row (blank until you reach them, ticked or
## crossed after), and what your jobs have set up for the end. Used by the
## Contracts app (app_contracts.gd) and the station boards (contract_board.gd).

const Style := preload("res://src/ui/ui_style.gd")
const Kit := preload("res://src/ui/ui_kit.gd")
const PageKit := preload("res://src/ui/page_kit.gd")
const ICONS := {"rob": "backroom", "store": "backroom", "tail": "onfoot", "chase": "onfoot", "witness": "onfoot", "rooftop": "combat", "afterhours": "onfoot", "clear": "combat", "hostage": "onfoot", "rescue": "onfoot", "defend": "combat",
	"escort": "onfoot", "bounty": "combat", "salvage": "salvage", "convoy": "combat", "settle": "combat", "ride": "combat", "hulk": "combat", "refinery": "combat", "nest": "combat", "assault": "combat", "fallen": "salvage", "jumpers": "combat",
	"raid": "combat", "strike": "combat", "beam": "onfoot", "hunt": "onfoot"}

static func build(g, key: String, w: float) -> VBoxContainer:
	var runs = g.runs
	var ui = g.ui
	var r: Dictionary = runs.rec(key)
	var on: bool = runs.state(key) == "on"
	var now := int(r.get("step", 0)) if on else -1
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.set_meta("run", key)
	# who it is for
	var pk := str(runs.RUNS[key].who)
	var pd: Dictionary = g.people.def(pk)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(PageKit.face(runs.who(key), str(pd.get("role", "")), str(pd.get("side", "")), 4))
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_child(ui.lbl(runs.who(key), 8, Style.WHITE))
	hv.add_child(ui.lbl(str(pd.get("title", "")), 8, Style.DIM))
	h.add_child(hv)
	v.add_child(h)
	# the three jobs and the fight
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	var tw := floorf((w - 18.0) / 4.0)
	for i in range(runs.STEPS + 1):
		row.add_child(_tile(g, key, r, i, now, tw))
	# what is waiting at the end
	var fx: Array = runs.effects(key) if on else []
	if not fx.is_empty():
		v.add_child(Kit.text(ui, "label", "What you've set up", Style.ACCENT))
		for x in fx:
			v.add_child(ui.wrap_lbl(("✓  " if x.good else "✗  ") + str(x.text), 8, Style.GOOD if x.good else Style.BAD, w))
	elif not on:
		v.add_child(ui.wrap_lbl("Three jobs, then the boss. How you do each one changes the next, and the fight at the end.", 8, Style.DIM, w))
	v.add_child(ui.wrap_lbl("Finish the run: half of the three jobs' pay again. " + str(runs.PERKS[key]) + ".", 8, Style.GOLD, w))
	return v

static func _tile(g, key: String, r: Dictionary, i: int, now: int, w: float) -> PanelContainer:
	var runs = g.runs
	var last: bool = i >= runs.STEPS
	var here := i == now
	var past := now >= 0 and i < now
	var ok: bool = past and bool(r.res[i].ok)
	var known := last or here or past
	var col: Color = Style.BAD if last else (Style.GOOD if ok else (Style.DIM if past else (Style.CYAN if here else Style.STEEL_LIGHT)))
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(w, 74)
	p.set_meta("run_tile", "boss" if last else ("done" if ok else ("lost" if past else ("now" if here else "blank"))))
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
	var nm := "?"
	if last:
		nm = str(runs.boss(key).name)
	elif known:
		nm = str(runs.step_def(key, i).name)
	if known:
		var ic: TextureRect = Style.icon_rect("combat" if last else str(ICONS.get(str(runs.step_def(key, i).type), "onfoot")), 2, col.lightened(0.25))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
	var mark := "✓ " if ok else ("✗ " if past else "")
	var l: Label = g.ui.lbl(mark + nm, 8, (Style.WHITE if here or last else col.lightened(0.2)) if known else Style.DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w - 12.0
	l.add_theme_font_size_override("font_size", 11 if known else 22)
	v.add_child(l)
	return p
