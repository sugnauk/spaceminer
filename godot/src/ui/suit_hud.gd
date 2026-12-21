extends Control
## Suit HUD (v0.28, issue #98): the one on-foot HUD, shared by the home
## base, the hangar, the trade exchange and derelict boarding (combat).
## It replaces the four separate on-foot HUDs (base Hud header and prompt
## card, the hangar's raw draw_string header and prompt box, the exchange
## header and the derelict's raw draw_hud) with the Visor's widgets:
##
##   top-left      place chip (where, floor, law status) and an objective
##                 panel (contract objective, docking steps)
##   top-right     credits, crimestat chip (when not zero), notifications
##   bottom-left   routes (Wristlink, Map) over the vitals: health, armour,
##                 meal buff, health shots
##   bottom-right  in combat: weapon block (gun, ammo, reload) and squad line
##   in the world  one prompt chip over the thing you can use, the same
##                 widget as the flight prompt line ("[E] Habitat Works")
##
## A scene adds one (SuitHud.new(g)) as a child of its HUD control, so photo
## mode hides it with the rest, and feeds it with set_place(), set_prompt(),
## set_objective() and set_combat(). Text refreshes at 10 Hz and labels are
## only written when their text changes (web build frame time).

const Kit := preload("res://src/ui/hud_kit.gd")
const Style := preload("res://src/ui/ui_style.gd")
const STEP := 0.1

var g
var place: PanelContainer
var place_title: Label
var place_sub: Label
var objective: PanelContainer
var obj_cap: Label
var obj_box: VBoxContainer
var obj_sig := ""
var credits: Label
var crime
var notes: VBoxContainer
var note_t := 0.0
var nav
var vitals: PanelContainer
var hp_bar
var hp_lbl: Label
var ar_bar
var ar_lbl: Label
var st_bar                     # shops stage 3: stamina (combat only)
var st_lbl: Label
var vit_line: Label
var weapon: PanelContainer
var gun_lbl: Label
var ammo_lbl: Label
var keys_lbl: Label
var squad_lbl: Label
var prompt_box: PanelContainer
var prompt_line
var prompt_at = null            # screen point the chip floats over, or null
var prompt_sig := ""
var combat := {}
var t := 0.0
var show_nav := true
var re_prompt := RegEx.new()

func _init(game):
	g = game
	name = "SuitHud"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if g.ui != null and g.ui.get("theme_res") != null:
		theme = g.ui.theme_res
	re_prompt.compile("\\[([^\\]]+)\\]\\s*([^\\[]*)")
	_build()

func _build():
	var ui = g.ui
	# place chip
	place = PanelContainer.new()
	place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.add_theme_stylebox_override("panel", Kit.neon_box(Style.EXCHANGE, true, 0.72, 10.0))
	place.position = Vector2(16, 14)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 0)
	pv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place.add_child(pv)
	place_title = Kit.caps(ui, "", Style.EXCHANGE.lightened(0.25))
	pv.add_child(place_title)
	place_sub = ui.lbl("", 8, Style.TEXT)
	pv.add_child(place_sub)
	add_child(place)
	# objective panel under it
	objective = PanelContainer.new()
	objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective.add_theme_stylebox_override("panel", Kit.neon_box(Style.ACCENT, false, 0.72, 10.0))
	var ov := VBoxContainer.new()
	ov.add_theme_constant_override("separation", 2)
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective.add_child(ov)
	obj_cap = Kit.caps(ui, "", Style.ACCENT)
	ov.add_child(obj_cap)
	obj_box = VBoxContainer.new()
	obj_box.add_theme_constant_override("separation", 2)
	obj_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.add_child(obj_box)
	objective.hide()
	add_child(objective)
	# credits, crimestat and notifications, top-right
	var right := VBoxContainer.new()
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.offset_left = -360
	right.offset_right = -16
	right.offset_top = 12
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_theme_constant_override("separation", 6)
	add_child(right)
	credits = ui.title_lbl("", 16, Style.GOLD)
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(credits)
	crime = Kit.CrimeChip.new(ui)
	crime.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.add_child(crime)
	notes = VBoxContainer.new()
	notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notes.add_theme_constant_override("separation", 3)
	right.add_child(notes)
	# bottom-left: routes over the vitals
	var bl := VBoxContainer.new()
	bl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	bl.offset_left = 16
	bl.offset_bottom = -14
	bl.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl.add_theme_constant_override("separation", 8)
	add_child(bl)
	nav = Kit.PromptLine.new(ui, 3)
	bl.add_child(nav)
	vitals = PanelContainer.new()
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.add_theme_stylebox_override("panel", Kit.neon_box(Style.CYAN, true, 0.72, 10.0))
	bl.add_child(vitals)
	var vv := VBoxContainer.new()
	vv.add_theme_constant_override("separation", 2)
	vv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.add_child(vv)
	vv.add_child(Kit.caps(ui, "VITALS", Style.DIM))
	hp_bar = ui.bar(230, 9, Color("#ff5a4a"))
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_lbl = ui.lbl("", 8, Color.WHITE)
	hp_lbl.custom_minimum_size.x = 70
	vv.add_child(ui.hbox([hp_bar, hp_lbl]))
	ar_bar = ui.bar(230, 5, Style.CYAN)
	ar_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ar_lbl = ui.lbl("", 8, Style.DIM)
	ar_lbl.custom_minimum_size.x = 70
	vv.add_child(ui.hbox([ar_bar, ar_lbl]))
	st_bar = ui.bar(230, 4, Color("#ffb347"))
	st_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	st_lbl = ui.lbl("", 8, Style.DIM)
	st_lbl.custom_minimum_size.x = 70
	vv.add_child(ui.hbox([st_bar, st_lbl]))
	vit_line = Kit.caps(ui, "", Style.GOOD)
	vv.add_child(vit_line)
	# bottom-right: weapon block and squad line (combat only)
	weapon = PanelContainer.new()
	weapon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon.add_theme_stylebox_override("panel", Kit.neon_box(Style.ACCENT, true, 0.72, 10.0))
	weapon.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	weapon.offset_right = -16
	weapon.offset_bottom = -14
	weapon.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	weapon.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 1)
	wv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon.add_child(wv)
	squad_lbl = Kit.caps(ui, "", Style.CYAN)
	wv.add_child(squad_lbl)
	gun_lbl = ui.lbl("", 8, Color.WHITE)
	gun_lbl.add_theme_font_override("font", ui.ui_bold)
	wv.add_child(gun_lbl)
	ammo_lbl = ui.title_lbl("", 16, Color.WHITE)
	wv.add_child(ammo_lbl)
	keys_lbl = ui.lbl("", 8, Style.DIM)
	wv.add_child(keys_lbl)
	weapon.hide()
	add_child(weapon)
	# the world prompt chip
	prompt_box = PanelContainer.new()
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_box.add_theme_stylebox_override("panel", Kit.neon_box(Style.EXCHANGE, true, 0.85, 9.0))
	prompt_line = Kit.PromptLine.new(ui, 3)
	prompt_box.add_child(prompt_line)
	prompt_box.hide()
	add_child(prompt_box)

# ------------------------------------------------------------- feeding

## Where you are: "KEPLER REACH EXCHANGE", "L4 Shipworks · weapons holstered".
func set_place(title: String, sub: String):
	var tt := title.to_upper()
	if place_title.text != tt:
		place_title.text = tt
	if place_sub.text != sub:
		place_sub.text = sub
	place_sub.visible = sub != ""

## The objective panel: a caption and lines [[text, colour], ...]; an empty
## list hides it.
func set_objective(caption: String, lines: Array):
	var sig := caption + "|" + str(lines)
	if sig == obj_sig:
		return
	obj_sig = sig
	objective.visible = not lines.is_empty()
	obj_cap.text = caption
	obj_cap.visible = caption != ""
	for c in obj_box.get_children():
		obj_box.remove_child(c)
		c.queue_free()
	for l in lines:
		var lb: Label = g.ui.lbl(str(l[0]), 8, l[1] if l.size() > 1 else Style.TEXT)
		lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		obj_box.add_child(lb)

## The world prompt: text with "[key] what" parts (as controls.fill() and
## controls.prompt() write them). at = screen point to float over, or null
## for the bottom centre. "" hides it.
func set_prompt(text: String, at = null):
	prompt_at = at
	if text == prompt_sig:
		return
	prompt_sig = text
	if text == "":
		prompt_box.hide()
		return
	var items: Array = []
	for m in re_prompt.search_all(text):
		items.append([m.get_string(1), m.get_string(2).strip_edges()])
	if items.is_empty():
		items.append(["", text])
	prompt_line.set_items(items)
	prompt_box.show()
	prompt_box.reset_size()

## Combat block: {hp, max_hp, shield, max_shield, gun, gun_col, ammo, keys,
## squad, squad_col}. {} hides it (out of combat the vitals read your suit).
func set_combat(d: Dictionary):
	combat = d
	weapon.visible = not d.is_empty() and not g.touch     # touch: the combat buttons sit there

func set_nav(on: bool):
	show_nav = on

# ------------------------------------------------------------- drawing

## Scenes hang the HUD under controls that may have no size of their own,
## so it sizes itself to the screen.
func _fit():
	var vs := get_viewport_rect().size
	if size != vs or position != Vector2.ZERO:
		set_anchors_preset(Control.PRESET_TOP_LEFT)
		position = Vector2.ZERO
		size = vs

func _ready():
	_fit()

func _process(dt: float):
	if g == null or g.S.is_empty():
		return
	_fit()
	if prompt_box.visible:
		var vs := get_viewport_rect().size
		var p: Vector2
		if prompt_at is Vector2:
			p = (prompt_at as Vector2) - Vector2(prompt_box.size.x * 0.5, prompt_box.size.y + 10.0)
		else:
			p = Vector2((vs.x - prompt_box.size.x) * 0.5, vs.y - 96.0 - prompt_box.size.y)
		prompt_box.position = p.clamp(Vector2(8, 8), vs - prompt_box.size - Vector2(8, 8)).round()
	t += dt
	if t < STEP:
		return
	t = 0.0
	refresh()

func _put(l: Label, s: String):
	if l.text != s:
		l.text = s

func refresh():
	var ui = g.ui
	var cr := float(g.S.credits)
	_put(credits, ("DEBT " + g.fmt(-cr) if cr < 0.0 else g.fmt(cr)) + " CR")
	ui.font_col(credits, Style.BAD if cr < 0.0 else Style.GOLD)
	var lw = g.get("law")
	if lw != null:
		var extra := ""
		if lw.fines() > 0.0:
			extra = "FINES " + g.fmt(lw.fines())
		crime.set_level(mini(5, lw.wanted()), extra)
	objective.position = Vector2(place.position.x, place.position.y + place.size.y + 8.0)
	# routes (keys follow rebinding and the device)
	nav.visible = show_nav and not g.touch
	if nav.visible:
		var wl: String = g.controls.label("wristlink")
		var mp: String = g.controls.label("map") if g.controls.by_id.has("map") else g.controls.label("win_map")
		nav.set_items([[wl, "Wristlink", func(): g.wristlink.toggle() if g.get("wristlink") != null else null], [mp, "Map", func(): g.wristlink.open_map() if g.get("wristlink") != null else null]])
	# vitals: the fight's numbers in combat, else your suit
	var p = g.personal
	var hp: float
	var mh: float
	var sh: float
	var ms: float
	if not combat.is_empty():
		hp = float(combat.get("hp", 0.0))
		mh = maxf(1.0, float(combat.get("max_hp", 1.0)))
		sh = float(combat.get("shield", 0.0))
		ms = float(combat.get("max_shield", 0.0))
	else:
		mh = maxf(1.0, p.max_hp())
		var inj: float = g.roles.injury() if g.get("roles") != null and g.roles.has_method("injury") else 0.0
		hp = maxf(1.0, mh - inj)
		ms = p.max_shield()
		sh = ms
	hp_bar.value = clampf(hp / mh, 0.0, 1.0)
	hp_bar.queue_redraw()
	_put(hp_lbl, "%d / %d" % [int(hp), int(mh)])
	ar_bar.get_parent().visible = ms > 0.0
	if ms > 0.0:
		ar_bar.value = clampf(sh / ms, 0.0, 1.0)
		ar_bar.queue_redraw()
		_put(ar_lbl, "armour %d" % int(sh))
	var stam := float(combat.get("stam", -1.0))
	st_bar.get_parent().visible = stam >= 0.0
	if stam >= 0.0:
		st_bar.value = clampf(stam / p.STAMINA_MAX, 0.0, 1.0)
		st_bar.queue_redraw()
		var cap := float(combat.get("stam_cap", p.STAMINA_MAX))
		_put(st_lbl, ("sprint %d" if combat.get("sprint", false) else "stamina %d") % int(stam) + ("" if cap >= p.STAMINA_MAX else "  hungry"))
	var parts: Array = []
	if float(p.st().get("fed", 0.0)) > 0.0:
		var fk := str(p.st().get("fed_key", ""))
		var fd: Dictionary = p.FOODS.get(fk, {})
		var buff := ""
		if float(fd.get("dmg", 0.0)) != 0.0:
			buff = " %+d%% AIM" % int(round(float(fd.dmg) * 100.0))
		elif float(fd.get("spd", 0.0)) != 0.0:
			buff = " %+d%% SPEED" % int(round(float(fd.spd) * 100.0))
		elif float(fd.get("cut", 0.0)) != 0.0:
			buff = " -%d%% DAMAGE" % int(round(float(fd.cut) * 100.0))
		parts.append("FED%s  %d MIN" % [buff, int(ceilf(float(p.st().fed) / 60.0))])
	parts.append("HEALTH SHOTS %d" % int(p.st().get("medpens", 0)))
	if stam >= 0.0 and g.get("gear") != null:
		parts.append("FOOD %d" % g.gear.count(g.gear.st().pouch))
	# a deserted station's airless sections (stations/site_power.gd)
	var air: Array = combat.get("air", [])
	if not air.is_empty():
		parts.push_front(str(air[0]))
	ui.font_col(vit_line, air[1] if not air.is_empty() else Style.GOOD)
	_put(vit_line, "  ·  ".join(parts))
	# combat block
	if weapon.visible:
		_put(gun_lbl, str(combat.get("gun", "")))
		ui.font_col(gun_lbl, combat.get("gun_col", Color.WHITE))
		_put(ammo_lbl, str(combat.get("ammo", "")))
		ui.font_col(ammo_lbl, Style.GOLD if str(combat.get("ammo", "")) == "RELOADING" else Color.WHITE)
		_put(keys_lbl, str(combat.get("keys", "")))
		_put(squad_lbl, str(combat.get("squad", "")))
		squad_lbl.visible = squad_lbl.text != ""
		ui.font_col(squad_lbl, combat.get("squad_col", Style.CYAN))
	# the space HUD's notifications are hidden on foot: mirror the newest
	note_t -= STEP
	if note_t <= 0.0:
		note_t = 0.25
		_mirror_notes()

func _mirror_notes():
	var items: Array = g.ui.note_items
	var want: Array = []
	for i in range(maxi(0, items.size() - 4), items.size()):
		var c2 = items[i][0]
		if is_instance_valid(c2):
			want.append(str(c2.get_meta("text", "")))
	var have: Array = []
	for c in notes.get_children():
		have.append(c.get_meta("text", ""))
	if have == want:
		return
	for c in notes.get_children():
		notes.remove_child(c)
		c.queue_free()
	for s in want:
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size_flags_horizontal = Control.SIZE_SHRINK_END
		card.add_theme_stylebox_override("panel", Kit.neon_box(Style.CYAN, false, 0.78, 8.0))
		card.set_meta("text", s)
		var l: Label = g.ui.lbl(s, 8, Style.TEXT)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(l)
		notes.add_child(card)
