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
##   bottom-left   routes (Wristlink, Map) over the vitals: health, armour
##                 and stamina bars, hunger and thirst, meal buff, health shot and food tiles
##   bottom-right  in combat: a picture of each gun you carry, ammo, and a
##                 tile per ability (grenade, strike, roll, light, flare)
##   in the world  one prompt chip over the thing you can use, the same
##                 widget as the flight prompt line ("[E] Habitat Works")
##
## A scene adds one (SuitHud.new(g)) as a child of its HUD control, so photo
## mode hides it with the rest, and feeds it with set_place(), set_prompt(),
## set_objective() and set_combat(). Text refreshes at 10 Hz and labels are
## only written when their text changes (web build frame time).

const Kit := preload("res://src/ui/hud_kit.gd")
const Law := preload("res://src/ui/law_kit.gd")
const Style := preload("res://src/ui/ui_style.gd")
const STEP := 0.1
const NEED_LOOK := {"hunger": ["food", "#e8a860"], "thirst": ["water", "#5fb8f0"]}      # icon, colour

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
var need_bars := {}            # hunger and thirst (onfoot/needs.gd): two thin bars in one row
var vit_line: Label
var belt: HBoxContainer         # health shot and food tiles
var med_tile
var food_tile
var weapon: PanelContainer
var gun_row: HBoxContainer      # one picture tile per gun carried
var tile_row: HBoxContainer     # ability tiles
var ammo_bar
var gun_lbl: Label
var ammo_lbl: Label
var hints                      # reload and aim keys
var squad_lbl: Label
var prompt_box: PanelContainer
var prompt_line
var corner_r: VBoxContainer      # credits, crimestat, notifications
var corner_l: VBoxContainer      # routes and vitals
var on_touch := false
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
	corner_r = right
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
	corner_l = bl
	nav = Kit.PromptLine.new(ui, 3)
	bl.add_child(nav)
	vitals = PanelContainer.new()
	vitals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.add_theme_stylebox_override("panel", Kit.neon_box(Style.CYAN, true, 0.72, 10.0))
	bl.add_child(vitals)
	var vv := VBoxContainer.new()
	vv.add_theme_constant_override("separation", 2)
	vv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vh := HBoxContainer.new()
	vh.add_theme_constant_override("separation", 12)
	vh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.add_child(vh)
	vh.add_child(vv)
	vv.alignment = BoxContainer.ALIGNMENT_CENTER
	belt = HBoxContainer.new()
	belt.add_theme_constant_override("separation", 4)
	belt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	belt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vh.add_child(belt)
	med_tile = _tile()
	belt.add_child(med_tile)
	food_tile = _tile()
	belt.add_child(food_tile)
	hp_bar = ui.bar(200, 9, Color("#ff5a4a"))
	hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_lbl = ui.lbl("", 8, Color.WHITE)
	hp_lbl.custom_minimum_size.x = 70
	vv.add_child(ui.hbox([Kit.Icon.new("health", Color("#ff5a4a"), 14.0), hp_bar, hp_lbl]))
	ar_bar = ui.bar(200, 5, Style.CYAN)
	ar_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ar_lbl = ui.lbl("", 8, Style.DIM)
	ar_lbl.custom_minimum_size.x = 70
	vv.add_child(ui.hbox([Kit.Icon.new("armour", Style.CYAN, 14.0), ar_bar, ar_lbl]))
	st_bar = ui.bar(200, 4, Color("#f6e3a6"))
	st_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	st_lbl = ui.lbl("", 8, Style.DIM)
	st_lbl.custom_minimum_size.x = 70
	vv.add_child(ui.hbox([Kit.Icon.new("stamina", Color("#f6e3a6"), 14.0), st_bar, st_lbl]))
	var nr := []
	for k in NEED_LOOK:
		var nb = ui.bar(86, 4, Color(NEED_LOOK[k][1]))
		nb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		need_bars[k] = nb
		nr.append_array([Kit.Icon.new(NEED_LOOK[k][0], Color(NEED_LOOK[k][1]), 14.0), nb])
	vv.add_child(ui.hbox(nr))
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
	var wh := HBoxContainer.new()
	wh.add_theme_constant_override("separation", 12)
	wh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon.add_child(wh)
	gun_row = HBoxContainer.new()
	gun_row.add_theme_constant_override("separation", 4)
	gun_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gun_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wh.add_child(gun_row)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 2)
	wv.alignment = BoxContainer.ALIGNMENT_CENTER
	wv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wh.add_child(wv)
	tile_row = HBoxContainer.new()
	tile_row.add_theme_constant_override("separation", 4)
	tile_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wh.add_child(tile_row)
	squad_lbl = Kit.caps(ui, "", Style.CYAN)
	wv.add_child(squad_lbl)
	gun_lbl = ui.lbl("", 8, Color.WHITE)
	gun_lbl.add_theme_font_override("font", ui.ui_bold)
	wv.add_child(gun_lbl)
	ammo_lbl = ui.title_lbl("", 16, Color.WHITE)
	wv.add_child(ammo_lbl)
	ammo_bar = ui.bar(150, 5, Style.ACCENT)
	wv.add_child(ammo_bar)
	hints = Kit.PromptLine.new(ui, 3)
	wv.add_child(hints)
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

func _tile(px := Vector2(62, 64)):
	return Kit.IconTile.new(g.ui.ui_bold if g.ui.ui_bold != null else g.ui.get_theme_default_font(), px)

## Show one tile per state in a row, reusing the tiles already there.
func _tiles(row: HBoxContainer, states: Array, px := Vector2(62, 64)):
	while row.get_child_count() > states.size():
		var c := row.get_child(row.get_child_count() - 1)
		row.remove_child(c)
		c.queue_free()
	while row.get_child_count() < states.size():
		row.add_child(_tile(px))
	for i in range(states.size()):
		row.get_child(i).set_state(states[i])
	row.visible = not states.is_empty()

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

## Combat block: {hp, max_hp, shield, max_shield, gun, gun_col, ammo, load
## (0..1 of the magazine, or of the reload), hints ([[key, what], ...]),
## guns and tiles (Kit.IconTile states), squad, squad_col}. {} hides it (out of combat the vitals read your suit).
func set_combat(d: Dictionary):
	combat = d
	vitals.visible = not bool(d.get("quiet", false))       # a safe site on a phone needs the room more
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
	if g.touch != on_touch:
		_touch_layout(g.touch)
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

## On touch (touch.gd) the thumbs own the bottom corners and the map and the
## small buttons the top right one: the vitals stand between the thumbs and the
## credits beside the buttons. HEAL has a button, so the belt goes.
func _touch_layout(on: bool):
	on_touch = on
	belt.visible = not on
	corner_l.offset_left = 178 if on else 16
	corner_l.offset_bottom = -10 if on else -14
	corner_r.offset_right = -318 if on else -16
	for b in [hp_bar, ar_bar, st_bar]:
		b.custom_minimum_size.x = 130 if on else 200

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
		Law.feed_chip(g, crime)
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
	var numb: bool = combat.get("numb", false)       # Driftmoss: you can't tell (highs.gd)
	hp_bar.value = 1.0 if numb else clampf(hp / mh, 0.0, 1.0)
	hp_bar.modulate.a = 0.3 if numb else 1.0
	hp_bar.queue_redraw()
	_put(hp_lbl, "can't feel it" if numb else "%d / %d" % [int(hp), int(mh)])
	ar_bar.get_parent().visible = ms > 0.0
	if ms > 0.0:
		ar_bar.value = clampf(sh / ms, 0.0, 1.0)
		ar_bar.queue_redraw()
		_put(ar_lbl, "armour %d" % int(sh))
	var stam := float(combat.get("stam", -1.0))
	st_bar.get_parent().visible = stam >= 0.0
	if stam >= 0.0:
		st_bar.value = clampf(stam / maxf(p.STAMINA_MAX, p.stamina_cap()), 0.0, 1.0)
		st_bar.queue_redraw()
		_put(st_lbl, ("sprint %d" if combat.get("sprint", false) else "stamina %d") % int(stam))
	for k in need_bars:
		var nv: float = g.needs.value(k)
		need_bars[k].value = nv / 100.0
		need_bars[k].col = Color("#ff5a4a") if nv <= g.needs.LOW else Color(NEED_LOOK[k][1])
		need_bars[k].queue_redraw()
	var parts: Array = []
	for w in ["fed", "sip"]:
		if float(p.st().get(w, 0.0)) <= 0.0:
			continue
		var fk := str(p.st().get(w + "_key", ""))
		var fd: Dictionary = p.FOODS.get(fk, {})
		var buff := ""
		if float(fd.get("dmg", 0.0)) != 0.0:
			buff = " %+d%% AIM" % int(round(float(fd.dmg) * 100.0))
		elif float(fd.get("spd", 0.0)) != 0.0:
			buff = " %+d%% SPEED" % int(round(float(fd.spd) * 100.0))
		elif float(fd.get("cut", 0.0)) != 0.0:
			buff = " %+d%% DAMAGE TAKEN" % -int(round(float(fd.cut) * 100.0))
		if buff != "":
			parts.append("%s  %d MIN" % [buff.strip_edges(), int(ceilf(float(p.st()[w]) / 60.0))])
	# out of a fight the belt only counts: its keys work in the field
	var shots := int(p.st().get("medpens", 0))
	var field: bool = not combat.is_empty() and not g.touch
	med_tile.set_state({"icon": "medpen", "col": Color("#ff7a6a"), "name": "Heal", "key": g.controls.label("medpen") if field else "",
		"count": str(shots), "dim": shots <= 0, "hot": field and shots > 0 and hp < mh * 0.4})
	food_tile.visible = g.get("gear") != null and g.opening.taught("food")
	if food_tile.visible:
		var meals: int = g.gear.count(g.gear.st().pouch)
		food_tile.set_state({"icon": "food", "col": Color("#f6e3a6"), "name": "Eat", "key": g.controls.label("eat") if field and stam >= 0.0 else "",
			"count": str(meals), "dim": meals <= 0})
	# a deserted station's airless sections (stations/site_power.gd)
	var air: Array = combat.get("air", [])
	if not air.is_empty():
		parts.push_front(str(air[0]))
	ui.font_col(vit_line, air[1] if not air.is_empty() else Style.GOOD)
	_put(vit_line, "  ·  ".join(parts))
	vit_line.visible = not parts.is_empty()
	# combat block
	if weapon.visible:
		_put(gun_lbl, str(combat.get("gun", "")))
		ui.font_col(gun_lbl, combat.get("gun_col", Color.WHITE))
		_put(ammo_lbl, str(combat.get("ammo", "")))
		ammo_lbl.visible = ammo_lbl.text != ""
		ui.font_col(ammo_lbl, Style.GOLD if str(combat.get("ammo", "")) == "RELOADING" else Color.WHITE)
		var fill := float(combat.get("load", -1.0))
		ammo_bar.visible = fill >= 0.0
		if fill >= 0.0:
			ammo_bar.value = clampf(fill, 0.0, 1.0)
			ammo_bar.queue_redraw()
		hints.set_items(combat.get("hints", []))
		hints.visible = not combat.get("hints", []).is_empty()
		_tiles(gun_row, combat.get("guns", []), Vector2(92, 64))
		_tiles(tile_row, combat.get("tiles", []))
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
	for i in range(maxi(0, items.size() - 3), items.size()):
		var c2 = items[i][0]
		if is_instance_valid(c2):
			var cnt := int(c2.get_meta("count", 1))
			want.append([str(c2.get_meta("text", "")) + ("  ×%d" % cnt if cnt > 1 else ""), c2.get_meta("tint", Style.CYAN)])
	var have: Array = []
	for c in notes.get_children():
		have.append(c.get_meta("note", []))
	if have == want:
		return
	for c in notes.get_children():
		notes.remove_child(c)
		c.queue_free()
	for n in want:
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size_flags_horizontal = Control.SIZE_SHRINK_END
		card.add_theme_stylebox_override("panel", Kit.neon_box(n[1], false, 0.78, 8.0))
		card.set_meta("note", n)
		var l: Label = g.ui.lbl(n[0], 8, Style.TEXT)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(g.ui.hbox([Kit.Icon.new("", n[1], 9.0), l]))
		notes.add_child(card)
