extends RefCounted
## Visor HUD (flight), v0.28 (issue #98). "The HUD is for now": each zone
## shows only what you need in the next ten seconds.
##
##   top-left      objectives (pinned contracts, tutorial step, goals)
##   top-centre    location, belt progress, crimestat chip, status line
##   top-right     credits, radar (click: waypoint; LOCAL label: Map),
##                 notifications under it, alert cards on the right edge
##   round the ship  arc gauges: shield/hull left, energy/heat right,
##                 ship abilities under, speed and assist above (visor.gd)
##   on the target brackets, name, distance, bars, missile lock ring
##   bottom        prompt line (left), cargo/fuel strip (centre),
##                 weapon block (right)
##
## Prison and the black market are cards and a
## comms panel (comms key), not boxes inside the HUD.
##
## Frame time (web build): text refreshes at 10 Hz (ui.HUD_STEP) and only
## writes a label when its text changes; styleboxes are cached (hud_kit.gd);
## the gauges and target box move every frame but redraw at 10 Hz.
## ui.gd keeps forwarders with the same names, so callers use g.ui as before.

const UI := preload("res://src/ui/ui.gd")
const Law := preload("res://src/ui/law_kit.gd")
const Kit := preload("res://src/ui/hud_kit.gd")
const Visor := preload("res://src/ui/visor.gd")
const Style := preload("res://src/ui/ui_style.gd")

var ui: UI
var g

var gauges                      # Visor.Gauges round the ship
var target                      # Visor.TargetBox on the locked / nearest hostile
var front                   # visor.gd FrontBar, up in a fleet battle
var far                         # Visor.FarMarkers: lightspeed targets with distances (v0.68)
var far_src: Array = []         # [world point] for far.items, refreshed at 10 Hz
var target_id := -1
var crime                       # Kit.CrimeChip under the location
var danger_lbl: Label           # task 6.3: danger to you here, under the location
var status_lbl: Label           # contraband, hauler, merc ... one dim line
var obj_head: Label
var obj_rows: Array = []        # [row hbox, dot, text, value, sub]
var obj_btns: HBoxContainer     # tutorial: take contract / skip
var guided_act: Button
var guided_skip: Button
var credit_sub: Label
var radar_lbl
var prompts                     # Kit.PromptLine, bottom-left
var strip: PanelContainer       # cargo and fuel, bottom-centre
var weapon: PanelContainer      # weapon block, bottom-right
var wpn_head: Label
var wpn_key: Label
var wpn_name: Label
var wpn_ord: Label
var wpn_rack: HBoxContainer      # v0.202: weapon tiles (Kit.IconTile)
var wpn_tiles: Array = []
const RACK_MAX := 7
var gauge_icons := {}             # v0.202: cargo / fuel / drive icons on the strip
var prison_seen := false        # the prison card opened itself once this stay
var comms_open := ""            # "fence" while the black market panel is up
var style_now := ""
var pod_box
var pod_call: Button
var drive_box                   # Kit.Card: out of drive fuel with no way to buy it (fuel.gd 4.5)
var drive_burn: Button
var drive_call: Button

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

func hud_card() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc

## The flight HUD layout: always the visor gauges round the ship (v0.71
## removed the compact corner-card option; touch still shows the card for
## credits).
func hud_style() -> String:
	return "visor"

func build_hud():
	ui.left_col = VBoxContainer.new()
	ui.left_col.position = Vector2(12, 12)
	ui.left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.left_col.add_theme_constant_override("separation", 8)
	ui.root.add_child(ui.left_col)
	_build_corner_card()
	_build_objectives()
	_build_top()
	_build_right()
	_build_bottom()
	_build_cards()
	# visor gauges and the target box (world-anchored, drawn under the panels)
	gauges = Visor.Gauges.new(ui.ui_caps)
	ui.root.add_child(gauges)
	ui.root.move_child(gauges, 1)
	target = Visor.TargetBox.new(ui.ui_caps)
	ui.root.add_child(target)
	ui.root.move_child(target, 2)
	target.hide()
	front = Visor.FrontBar.new(ui.ui_caps)
	front.set_anchors_preset(Control.PRESET_CENTER_TOP)
	front.position.y = 30.0
	ui.root.add_child(front)
	ui.root.move_child(front, 3)
	front.hide()
	far = Visor.FarMarkers.new(ui.ui_caps)
	ui.root.add_child(far)
	ui.root.move_child(far, 1)
	ui.banner = ui.title_lbl("", 32, ui.C_GOLD)
	ui.banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	ui.banner.position.y = 120
	ui.banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.root.add_child(ui.banner)
	ui.banner_sub = ui.lbl("", 16, ui.C_TEXT)
	ui.banner_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	ui.banner_sub.position.y = 160
	ui.banner_sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.banner_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.root.add_child(ui.banner_sub)
	# logistics overlay diagnosis (O), above the weapon block
	var bp := PanelContainer.new()
	bp.anchor_left = 1.0
	bp.anchor_right = 1.0
	bp.anchor_top = 1.0
	bp.anchor_bottom = 1.0
	bp.offset_right = -12
	bp.offset_bottom = -110
	bp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bp.add_theme_stylebox_override("panel", Kit.neon_box(Style.CYAN, true))
	ui.root.add_child(bp)
	ui.bottleneck = ui.lbl("", 8, ui.C_TEXT)
	ui.bottleneck.custom_minimum_size.x = 300
	ui.bottleneck.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bp.add_child(ui.bottleneck)
	bp.visible = false
	ui.bottleneck.set_meta("panel", bp)

## The compact corner card: ship name, four bars and the loadout line. With
## the visor gauges on it is hidden (on touch it carries the credits).
func _build_corner_card():
	var left := PanelContainer.new()
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_theme_stylebox_override("panel", Kit.neon_box(Style.CYAN, true))
	ui.hud_panel = left
	ui.left_col.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 3)
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(lv)
	ui.ship_name = ui.lbl("", 16, Color.WHITE)
	ui.ship_name.add_theme_font_override("font", ui.ui_caps)
	lv.add_child(ui.ship_name)
	ui.ship_sub = ui.lbl("", 8, ui.C_DIM)
	lv.add_child(ui.ship_sub)
	for k in [["shield", "SHIELD", "#56d8ff"], ["hull", "HULL", "#ff8a5a"], ["energy", "ENERGY", "#56d8ff"], ["heat", "HEAT", "#ff6a2a"]]:
		var l := ui.lbl(k[1], 8, Color("#8fd8ff"))
		l.add_theme_font_override("font", ui.ui_caps)
		l.custom_minimum_size.x = 62
		var b := ui.bar(150, 8, Color(k[2]))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var v := ui.lbl("", 8, ui.C_TEXT)
		v.custom_minimum_size.x = 56
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ui.bars[k[0]] = [b, v]
		var row := ui.hbox([l, b, v])
		row.set_meta("bar_row", true)
		lv.add_child(row)
	ui.pilot_lbl = ui.lbl("", 8, ui.C_DIM)
	lv.add_child(ui.pilot_lbl)
	# kept for older callers: the law line is now the crimestat chip
	ui.law_lbl = ui.lbl("", 8, ui.C_BAD)
	ui.law_lbl.hide()
	lv.add_child(ui.law_lbl)
	ui.hud_ship = lv

## Objective tracker: up to three pinned items (contracts, the tutorial
## step, goals), each a coloured square, the text, a distance or count on
## the right and a dim second line.
func _build_objectives():
	ui.tracker = PanelContainer.new()
	ui.tracker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.tracker.add_theme_stylebox_override("panel", Kit.neon_box(Style.CYAN, true))
	ui.left_col.add_child(ui.tracker)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.tracker.add_child(tv)
	obj_head = Kit.caps(ui, "OBJECTIVES", ui.C_ACC)
	tv.add_child(obj_head)
	ui.tracker_rows = VBoxContainer.new()
	ui.tracker_rows.add_theme_constant_override("separation", 3)
	ui.tracker_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(ui.tracker_rows)
	for i in range(3):
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(8, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tl := ui.lbl("", 8, Color.WHITE)
		tl.custom_minimum_size.x = 250
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.add_theme_font_override("font", ui.ui_bold)
		var tr := ui.lbl("", 8, ui.C_TEXT)
		tr.custom_minimum_size.x = 56
		tr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var sub := ui.lbl("", 8, ui.C_DIM)
		sub.custom_minimum_size.x = 250
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# v0.202: a slim progress bar under goals that have one
		var pb: UI.Bar = ui.bar(250, 4, ui.C_CYAN)
		pb.hide()
		var col := ui.vbox([tl, sub, pb])
		col.add_theme_constant_override("separation", 1)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row := ui.hbox([dot, col, tr])
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.tracker_rows.add_child(row)
		obj_rows.append([row, dot, tl, tr, sub, pb])
	obj_btns = HBoxContainer.new()
	obj_btns.add_theme_constant_override("separation", 8)
	guided_act = ui.btn("Take contract", func():
		if g.get("guided") != null:
			g.guided._act(), false, "", 8)
	obj_btns.add_child(guided_act)
	guided_skip = ui.btn("Skip tutorial", func():
		if g.get("guided") != null:
			g.guided._skip_pressed()
			guided_skip.text = g.guided.skip_btn.text, false, "Click twice to end the tutorial", 8)
	guided_skip.add_theme_color_override("font_color", ui.C_DIM)
	obj_btns.add_child(guided_skip)
	obj_btns.hide()
	tv.add_child(obj_btns)

## Location, belt progress, crimestat chip and the status line.
func _build_top():
	var top := VBoxContainer.new()
	ui.top_bar = top
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.position.y = 8
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 3)
	ui.root.add_child(top)
	ui.title = ui.title_lbl("", 16, Color.WHITE)
	ui.title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(ui.title)
	ui.title_sub = ui.lbl("", 8, ui.C_DIM)
	ui.title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(ui.title_sub)
	danger_lbl = ui.lbl("", 8, ui.C_DIM)
	danger_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	danger_lbl.add_theme_font_override("font", ui.ui_caps)
	top.add_child(danger_lbl)
	crime = Kit.CrimeChip.new(ui)
	var cc2 := CenterContainer.new()
	cc2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc2.add_child(crime)
	top.add_child(cc2)
	status_lbl = ui.lbl("", 8, ui.C_DIM)
	status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(status_lbl)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH

## Credits, the radar, notifications under it, then the alert cards.
func _build_right():
	var right := VBoxContainer.new()
	ui.right_col = right
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.position = Vector2(-188, 8)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.add_theme_constant_override("separation", 6)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.root.add_child(right)
	ui.ledger = hud_card()
	ui.ledger.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	right.add_child(ui.ledger)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 0)
	gv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.ledger.add_child(gv)
	ui.hud_left = ui.title_lbl("", 16, ui.C_GOLD)
	ui.hud_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gv.add_child(ui.hud_left)
	ui.hud_sub = ui.lbl("", 8, ui.C_DIM)
	ui.hud_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gv.add_child(ui.hud_sub)
	# corporation level now lives in the Wristlink's Home; kept hidden for callers
	ui.corp_lbl = ui.lbl("", 8, Color("#8fd8ff"))
	ui.corp_bar = ui.bar(90, 6, ui.C_CYAN)
	ui.corp_row = ui.hbox([ui.corp_lbl, ui.corp_bar])
	ui.corp_row.hide()
	gv.add_child(ui.corp_row)
	ui.minimap = ui.Minimap.new(g)
	right.add_child(ui.minimap)
	radar_lbl = Kit.PromptItem.new(ui, "M", "LOCAL", func(): ui.toggle("win_map"))
	radar_lbl.alignment = BoxContainer.ALIGNMENT_CENTER
	radar_lbl.text.add_theme_font_override("font", ui.ui_caps)
	radar_lbl.text.add_theme_color_override("font_color", ui.C_DIM)
	radar_lbl.tooltip_text = "Open the map"
	right.add_child(radar_lbl)
	# notifications stack under the radar and fade (ui.notify)
	ui.notes = VBoxContainer.new()
	ui.notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.notes.add_theme_constant_override("separation", 3)
	ui.notes.alignment = BoxContainer.ALIGNMENT_BEGIN
	right.add_child(ui.notes)
	ui.notes_more = Kit.caps(ui, "", ui.C_DIM)
	ui.notes_more.add_theme_stylebox_override("normal", Kit.neon_box(Style.STEEL_LIGHT, true, 0.7, 6.0))
	ui.notes_more.size_flags_horizontal = Control.SIZE_SHRINK_END
	ui.notes_more.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.notes_more.hide()
	ui.notes.add_child(ui.notes_more)
	# alerts: hazard-striped cards on the right edge, under the notifications
	ui.alerts = VBoxContainer.new()
	ui.alerts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.alerts.add_theme_constant_override("separation", 6)
	right.add_child(ui.alerts)
	for i in range(3):
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.size_flags_horizontal = Control.SIZE_SHRINK_END
		var row2 := HBoxContainer.new()
		row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hz := ui.Style.hazard_rect(Style.WARN, 8)
		row2.add_child(hz)
		var al := ui.lbl("", 8, ui.C_TEXT)
		al.custom_minimum_size.x = 250
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row2.add_child(al)
		card.add_child(row2)
		card.hide()
		ui.alerts.add_child(card)
		ui.alert_cards.append([card, hz, al])

## Prompt line (bottom-left), cargo/fuel strip (bottom-centre) and the
## weapon block (bottom-right).
func _build_bottom():
	prompts = Kit.PromptLine.new(ui, 3)
	prompts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	prompts.offset_left = 14
	prompts.offset_bottom = -14
	prompts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.root.add_child(prompts)
	# kept for callers and tests: the old one-line hint is the prompt line now
	ui.hint = ui.lbl("", 8, ui.C_DIM)
	ui.hint.hide()
	ui.root.add_child(ui.hint)
	strip = PanelContainer.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", Kit.neon_box(Style.CYAN, true, 0.7, 10.0))
	strip.anchor_left = 0.5
	strip.anchor_right = 0.5
	strip.anchor_top = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_bottom = -10
	strip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.root.add_child(strip)
	var sr := BoxContainer.new()
	sr.add_theme_constant_override("separation", 16)
	sr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(sr)
	# v0.202: each gauge leads with its icon (crate, fuel drop, drive core)
	for k in [["cargo", "CARGO", "#ffb43c"], ["fuel", "FUEL", "#8fe07a"], ["drive", "JUMP DRIVE", "#9fb8ff"]]:
		var l := Kit.caps(ui, k[1], ui.C_DIM)
		var b := ui.bar(84 if k[0] == "drive" else 104, 7, Color(k[2]))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var v := ui.lbl("", 8, ui.C_TEXT)
		v.custom_minimum_size.x = 50
		ui.bars[k[0]] = [b, v]
		var col := ui.vbox([l, ui.hbox([b, v])])
		col.add_theme_constant_override("separation", 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Kit.Icon.new(k[0], Color(k[2]), 22.0)
		gauge_icons[k[0]] = ic
		var row := ui.hbox([ic, col])
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sr.add_child(row)
		l.set_meta("caption", true)
	weapon = PanelContainer.new()
	weapon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon.add_theme_stylebox_override("panel", Kit.neon_box(Style.ACCENT, true, 0.72, 10.0))
	weapon.anchor_left = 1.0
	weapon.anchor_right = 1.0
	weapon.anchor_top = 1.0
	weapon.anchor_bottom = 1.0
	weapon.offset_right = -12
	weapon.offset_bottom = -12
	weapon.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	weapon.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.root.add_child(weapon)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 1)
	wv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon.add_child(wv)
	wpn_head = Kit.caps(ui, "", ui.C_ACC)
	wpn_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wpn_key = Kit.key_chip(ui, "")
	var hr := ui.hbox([wpn_head, wpn_key])
	hr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wv.add_child(hr)
	# v0.202 (UI overhaul stage 4): the loadout rack, a tile per weapon
	wpn_rack = HBoxContainer.new()
	wpn_rack.add_theme_constant_override("separation", 4)
	wpn_rack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wv.add_child(wpn_rack)
	for i in range(RACK_MAX):
		var t := Kit.IconTile.new(ui.ui_bold if ui.ui_bold != null else ui.get_theme_default_font())
		t.hide()
		wpn_rack.add_child(t)
		wpn_tiles.append(t)
	wpn_name = ui.lbl("", 8, ui.C_TEXT)
	wpn_name.custom_minimum_size.x = 250
	wv.add_child(wpn_name)
	wpn_ord = ui.lbl("", 8, ui.C_DIM)
	wv.add_child(wpn_ord)

## Danger cards (out of fuel, ship destroyed, prison). Out of fuel and ship
## destroyed are pad surfaces: you cannot fly then anyway, and the pad needs
## to reach their buttons.
func _build_cards():
	var sc := Kit.Card.new(ui, "danger", 460.0)
	ui.strand_box = sc
	sc.set_text("SHIP SYSTEMS", "OUT OF FUEL", "Your ship is drifting. A tug can tow you home for a fee (on credit if you cannot pay: you then mine off the debt), or a refuelling drone can reach you.")
	ui.strand_btn = sc.add_button("Call rescue tug", func(): g.fuel.call_rescue(), true)
	_centre(sc, 70.0)
	sc.add_to_group("pad_surface")
	ui.root.add_child(sc)
	sc.hide()
	# out of drive fuel with nowhere to buy it: burn hold fuel or call a
	# courier. Kept near the top so you can still fly (and mine hydrogen).
	var dc := Kit.Card.new(ui, "report", 420.0)
	drive_box = dc
	dc.set_text("JUMP DRIVE", "NO DRIVE FUEL", "Not enough drive fuel to jump out, and nowhere here to buy it. Burn fuel cells or hydrogen from the hold, or a courier brings a full tank (on credit if you cannot pay).")
	drive_burn = dc.add_button("Burn hold fuel", func(): g.fuel.harvest(), false)
	drive_call = dc.add_button("Call fuel courier", func(): g.fuel.call_courier(), true)
	dc.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	dc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dc.position.y += 90.0
	ui.root.add_child(dc)
	dc.hide()
	# in an escape pod (escape_pod.gd): over the pod, clear of it
	var ec := Kit.Card.new(ui, "danger", 420.0)
	pod_box = ec
	ec.set_text("SHIP LOST", "ESCAPE POD", "")
	pod_call = ec.add_button("Call for rescue", func(): g.epod.call_rescue(), true)
	ec.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	ec.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ec.position.y += 90.0
	ui.root.add_child(ec)
	ec.hide()
	var cl := Kit.Card.new(ui, "danger", 460.0)
	ui.claim_box = cl
	cl.set_text("INSURANCE CLAIM", "SHIP DESTROYED", "")
	ui.claim_lbl = cl.body
	ui.claim_btn = cl.add_button("Expedite claim", func(): g.pilot.expedite(), true)
	_centre(cl, 70.0)
	cl.add_to_group("pad_surface")
	ui.root.add_child(cl)
	cl.hide()
	# prison: a danger card that opens itself when you are jailed, then folds
	# away into the crimestat chip; the comms key (or the chip) reopens it
	var pc := Kit.Card.new(ui, "danger", 480.0)
	ui.prison_box = pc
	pc.set_text("CONCORD CUSTODY", "GRAVELOCK PRISON", "")
	ui.prison_lbl = pc.body
	var rest_b: Button = pc.add_button("Rest in cell", func(): g.law.set_rest(not bool(g.law.st().prison.get("rest", false))), false,
		"Sit out your time: the sentence runs %d times faster, but you earn no merits." % int(g.law.REST_SPEED))
	var kit_b: Button = pc.add_button("Trade %d merits for a charge" % g.law.KIT_MERITS, func(): g.law.trade_kit(), false,
		"Another inmate sells you a cutting charge. The merits stop counting toward your release.")
	ui.prison_btn = pc.add_button("Break out", func(): g.law.try_escape(); close_prison(), true,
		"Blow the yard fence with your cutting charge and fly for the marked exit before the guards stop you. Caught: a longer sentence.")
	pc.add_button("Close", func(): close_prison(), false, "Fold this card away (the comms key brings it back)")
	pc.set_meta("rest", rest_b)
	pc.set_meta("kit", kit_b)
	_centre(pc, 40.0)
	ui.root.add_child(pc)
	pc.hide()
	# black market: no box in the HUD any more, a comms panel (ui.modal)
	ui.fence_box = Control.new()
	ui.fence_box.hide()
	ui.fence_btn = null
	ui.comp_btn = null

func _centre(c: Control, dy: float):
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.position.y += dy

## The cargo strip sits just above the bottom edge.
func place_bottom():
	if strip == null or g.touch:
		return
	strip.offset_bottom = -10.0
	strip.offset_top = strip.offset_bottom

## Key chips follow the bindings and the device in use: keyboard keys, or on
## a pad only the buttons it has.
func refresh_key_chips():
	if g.get("controls") == null:
		return
	if prompts != null:
		prompts.sig = ""      # rebuild the prompt line with the new keys
	if ui.dock == null or ui.dock.get_child_count() == 0:
		return
	var pad: bool = g.controls.shown_device() == "pad"
	for c in ui.dock.get_child(0).get_children():
		if c is Button:
			_key_chip(c, pad)

func _key_chip(b: Button, pad: bool):
	if b == null or not b.has_meta("action") or not b.has_meta("key_lbl"):
		return
	var a := str(b.get_meta("action"))
	var k: Label = b.get_meta("key_lbl")
	var key: String = g.controls.label(a, "pad" if pad else "kb")
	if pad and g.controls.bindings(a, "pad").is_empty():
		key = ""
	k.text = key
	k.position = Vector2(-4 - 8.0 * key.length(), 1)
	b.tooltip_text = str(b.get_meta("key_tip")) + ("  [" + key + "]" if key != "" else "")

## The first of these actions that exists (the key map may rename actions).
func act(ids: Array) -> String:
	for a in ids:
		if g.controls.by_id.has(a):
			return a
	return str(ids[0])

func key(ids) -> String:
	var a: String = act(ids) if ids is Array else str(ids)
	var k: String = g.controls.label(a)
	return "" if k == "—" else k

## Show the alert cards: raids, the Vharr offensive, fuel and debt.
func update_alerts():
	var S: Dictionary = g.S
	var list: Array = []
	var w: Dictionary = g.world()
	# failed ship systems (damage.gd): one card, a short line each
	var fails: Array = g.damage.failures() if g.get("damage") != null and not g.combat.flag_down() else []
	if not fails.is_empty():
		list.append([ui.C_BAD, "\n".join(fails)])
	# v0.71 crew jobs: what your engineer and co-pilot are up to
	var cl: String = g.companions.crew_line() if g.get("companions") != null and not g.combat.flag_down() else ""
	if cl != "":
		list.append([ui.C_CYAN, "CREW  •  " + cl])
	var r: Dictionary = w.get("raid", {})
	if r.get("warned", false) and r.has("fac"):
		list.append([ui.C_BAD, "RAID INBOUND  •  %s in %ds\nRally your warships in Fleet (Wristlink %s)" % [g.factions.def(str(r.fac)).name, int(maxf(0.0, float(r.t))), g.controls.prompt("wristlink")]])
	var eg = g.get("endgame")
	if eg != null:
		var a: Dictionary = eg.state().arc
		if not a.is_empty() and not a.get("done", false) and int(a.get("wi", -1)) >= 0:
			list.append([ui.C_BAD, "VHARR OFFENSIVE  •  %s, wave %d%s" % [g.db.planets[int(a.wi)].name, int(a.wave) + 1, " attacking" if a.get("live", false) else " in %ds" % int(maxf(0.0, float(a.t)))]])
	# region hazard (region_fx.gd): warning and countdown, then a while after
	var rl: String = g.rfx.alert_line() if g.get("rfx") != null and not g.combat.flag_down() else ""
	if rl != "":
		list.append([Style.WARN, rl])
	var low: bool = float(S.fuel) < g.ship.fuel_to_home() and g.fuel.pump_dist() > g.fuel.DOCK_R * 3.0
	if g.deep.inside():
		pass                            # your tank waits outside with everything else
	elif low and not g.fuel.stranded():
		list.append([Style.WARN, "BINGO FUEL  •  not enough to get home\n%s return now" % g.controls.prompt("return")])
	elif g.fuel.frac() < 0.25 and not g.fuel.stranded():
		list.append([Style.WARN, "FUEL %d%%  •  %s return to refuel" % [int(g.fuel.frac() * 100.0), g.controls.prompt("return")]])
	if not g.fuel.courier.is_empty():
		list.append([Style.WARN, "FUEL COURIER  •  arriving in %d s" % int(ceil(float(g.fuel.courier.t)))])
	elif not g.fuel.sells(g.db.system_of(int(S.current))):
		list.append([Style.WARN, "NO FUEL SOLD HERE  •  %d drive fuel left" % int(g.universe.drive())])
	if float(S.credits) < 0.0:
		list.append([ui.C_BAD, "IN DEBT  •  %s CR\nMining and sales pay it off" % g.fmt(-float(S.credits))])
	for i in range(ui.alert_cards.size()):
		var c: Array = ui.alert_cards[i]
		if i < list.size():
			c[0].show()
			var col: Color = list[i][0]
			if c[1].get_meta("col", Color.BLACK) != col:
				c[1].texture = ui.Style.hazard(col)
				c[1].set_meta("col", col)
				c[0].add_theme_stylebox_override("panel", Kit.neon_box(col, true, 0.8))
			if c[2].text != list[i][1]:
				c[2].text = list[i][1]
			ui.font_col(c[2], col.lerp(Color.WHITE, 0.35))
		else:
			c[0].hide()

## Objectives: the tutorial step first, then an active job, goal chains,
## other jobs. Up to three rows.
func update_tracker():
	var rows: Array = []        # [colour, text, value, sub]
	var gs = g.get("guided")
	var tut: bool = guided_here()
	if tut:
		var o: Array = gs.objective()
		rows.append([ui.C_ACC, str(o[1]), "", str(o[0]) + ("  ·  " + str(o[2]) if str(o[2]) != "" else "")])
	var con = g.S.get("contracts", {})
	var jobs: Array = con.get("active", []) if typeof(con) == TYPE_DICTIONARY else []
	# v0.28: jobs pinned in the Wristlink's Contracts app come first
	var pinned: Array = []
	if g.get("contracts_app") != null:
		for p in g.contracts_app.tracker_lines():
			if rows.size() < 3:
				var pr: Array = p
				rows.append([pr[0], str(pr[1]), str(pr[2]) if pr.size() > 2 else "", str(pr[3]) if pr.size() > 3 else ""])
				pinned.append(str(pr[1]))
	# v0.55: the tracked job (mission_marks.gd), the one the maps point at
	var tm = g.get("marks")
	var tr: Dictionary = tm.tracked() if tm != null else {}
	if not tr.is_empty() and rows.size() < 3 and not pinned.has(str(tr.title)):
		var nxt: String = g.brief.now_text_for(str(tr.key)) if g.get("brief") != null else ""
		rows.append([tm.MISSION, str(tr.title), tm.where_text(tr), ("▸ " + nxt) if nxt != "" else "Tracked on your maps"])
		pinned.append(str(tr.title))
	if not jobs.is_empty() and rows.size() < 3 and not pinned.has(str(jobs[0].get("text", "Job"))):
		rows.append([ui.C_GOLD, str(jobs[0].get("text", "Job")), g.jobs.where_text(jobs[0]), ("▸ " + g.brief.now_text(jobs[0])) if g.get("brief") != null and g.brief.now_text(jobs[0]) != "" else ""])
	var gl = g.get("goals")
	# faction work first (goals.faction_lines), then station and craft goals
	var glines: Array = []
	if gl != null and gl.has_method("faction_lines") and not tut:
		glines.append_array(gl.faction_lines())
	if gl != null and gl.has_method("tracker_lines"):
		glines.append_array(gl.tracker_lines())
	if not glines.is_empty():
		for e in glines:
			if rows.size() >= 2:
				break
			var v: String = str(e.get("value_text", ""))
			if v == "" and e.has("progress"):
				v = "%d%%" % int(float(e.progress) * 100.0)
			rows.append([e.get("color", ui.C_CYAN), str(e.get("text", "")), v, "", float(e.get("progress", -1.0))])
	if gl != null and gl.has_method("corp_level"):
		var cl: Dictionary = gl.corp_level()
		ui.corp_lbl.text = "CORP LV %d" % int(cl.get("level", 1))
		ui.corp_bar.value = float(cl.get("frac", 0.0))
	for o in jobs.slice(1):
		if rows.size() >= 2:
			break
		if pinned.has(str(o.get("text", "Job"))):
			continue
		rows.append([ui.C_GOLD, str(o.get("text", "Job")), g.jobs.where_text(o), ""])
	for i in range(obj_rows.size()):
		var r: Array = obj_rows[i]
		var on: bool = i < rows.size()
		r[0].visible = on
		if on:
			r[1].color = rows[i][0]
			_put(r[2], rows[i][1])
			_put(r[3], rows[i][2])
			ui.font_col(r[3], rows[i][0])
			_put(r[4], rows[i][3])
			r[4].visible = rows[i][3] != ""
			var pf: float = float(rows[i][4]) if rows[i].size() > 4 else -1.0
			var pb: UI.Bar = r[5]
			pb.visible = pf >= 0.0
			if pb.visible and (pb.value != pf or pb.col != rows[i][0]):
				pb.value = pf
				pb.col = rows[i][0]
				pb.queue_redraw()
	# the tutorial's own buttons ride in the tracker in flight
	# (the careers card has its own row of buttons, so it never rides here)
	obj_btns.visible = tut and str(gs.step()) != "careers"
	if obj_btns.visible:
		var k: String = str(gs.step())
		guided_act.text = gs.act_text(k)
		guided_act.visible = guided_act.text != ""
		guided_skip.visible = true
		if guided_skip.text != str(gs.skip_btn.text):
			guided_skip.text = str(gs.skip_btn.text)
	_put(obj_head, "TUTORIAL" if tut else "OBJECTIVES")
	ui.tracker.visible = not rows.is_empty() and not g.touch and not g.deep.inside()

## True while the guided start's step shows in the visor's tracker (in
## space): its own card then stays hidden (guided_start.gd asks this).
func guided_here() -> bool:
	var gs = g.get("guided")
	if gs == null or gs.card == null or not gs.shown():
		return false
	return not gs.on_foot() and not g.touch and str(gs.step()) != "careers"

## Set a label's text only when it changes (a text write relayouts it).
func _put(l: Label, t: String):
	if l.text != t:
		l.text = t

## On the touch layout the status panel fills the top-left, so the planet
## title centres on the free space beside it.
func place_top():
	var cx: float = ui.root.size.x / 2.0
	if g.touch:
		var lo: float = ui.hud_panel.global_position.x + ui.hud_panel.size.x * ui.ui_scale + 6.0
		var hi: float = ui.right_col.global_position.x - 6.0
		cx = (lo + hi) / 2.0
	ui.top_bar.position.x = cx - ui.top_bar.size.x / 2.0

## Crimestat: wanted level pips plus the most useful number beside them.
func update_crime():
	Law.feed_chip(g, crime, g.controls.prompt(act(["comms_yes"])))

func refresh_hud():
	var S: Dictionary = g.S
	var visor: bool = hud_style() == "visor"
	if visor != (style_now == "visor"):
		style_now = hud_style()
		apply_style()
	ui.place_top()
	_update_far()
	var cr := float(S.credits)
	ui.shown_credits = lerpf(ui.shown_credits, cr, 0.6) if absf(cr - ui.shown_credits) > 1.0 else cr
	if float(S.credits) < 0.0:
		_put(ui.hud_left, "DEBT " + g.fmt(-ui.shown_credits) + " CR")
		ui.font_col(ui.hud_left, ui.C_BAD)
	else:
		_put(ui.hud_left, g.fmt(ui.shown_credits) + " CR")
		ui.font_col(ui.hud_left, ui.C_GOLD)
	_put(ui.hud_sub, str(g.plans.owned_count()) + " plans")
	var st: Dictionary = g.ship.st
	var c: int = g.total(S.cargo)
	var pl = g.pilot
	var claim: bool = pl.claim_pending()
	var hull_f: float = g.combat.flag_hp() / maxf(1.0, g.combat.flag_max())
	var sh_f: float = (pl.shield("f") + pl.shield("r")) / maxf(1.0, 2.0 * pl.shield_max())
	var en_f: float = float(S.energy) / maxf(1.0, float(st.capacitor))
	var ht_f: float = float(S.heat) / maxf(1.0, float(st.heat_cap))
	var hull_t: String = ("PREP %ds" % int(float(S.get("relaunch", 0.0)))) if claim else str(int(g.combat.flag_hp()))
	ui.set_bar("hull", hull_f, hull_t)
	ui.set_bar("shield", sh_f, "%d / %d" % [int(pl.shield("f")), int(pl.shield("r"))])
	ui.set_bar("energy", en_f, str(int(S.energy)) + ("  BROWNOUT" if g.ship.brownout < 1.0 else ""))
	ui.set_bar("heat", ht_f, "OVERHEAT" if g.ship.overheated else str(int(S.heat)))
	ui.set_bar("cargo", float(c) / maxf(1, int(st.cap)), str(c) + "/" + str(st.cap))
	var h: Dictionary = g.db.hull(int(S.hull_id))
	if visor:
		gauges.v.shield = sh_f
		gauges.v.hull = hull_f
		gauges.v.energy = en_f
		gauges.v.heat = ht_f
		gauges.t.shield = "SHD %d" % int(sh_f * 100.0)
		gauges.t.hull = hull_t if claim else "HULL %d" % int(hull_f * 100.0)
		gauges.t.energy = "BROWNOUT" if g.ship.brownout < 1.0 else "NRG %d" % int(en_f * 100.0)
		gauges.t.heat = "OVERHEAT" if g.ship.overheated else "HEAT %d" % int(ht_f * 100.0)
		gauges.warn.hull = hull_f < 0.3
		gauges.warn.shield = sh_f < 0.15 and pl.shield_max() > 0.0
		gauges.warn.energy = g.ship.brownout < 1.0
		gauges.warn.heat = g.ship.overheated or ht_f > 0.85
		gauges.tiles = not g.touch      # on touch the abilities are buttons
		gauges.abil = g.abilities.hud_slots() if g.get("abilities") != null else []
		gauges.ult = g.ults.hud() if g.get("ults") != null else {}
		gauges.combo = g.abilities.hud_combo() if g.get("abilities") != null else {}
		gauges.speed = "%d m/s" % int((S.velocity as Vector2).length())
		gauges.mode = ("AUTOPILOT" if g.ship.autopilot else ("ASSIST" if g.settings.get("assist", true) else "DECOUPLED")) + ("  ·  PAUSED" if g.paused else "")
		# lightspeed (lightspeed.gd), then cruise state (ship.gd): engaged,
		# spooling, or why it can't engage
		var ls = g.get("lightspeed")
		if ls != null and ls.jumping():
			gauges.mode = "LIGHTSPEED  ·  " + gauges.mode
		elif ls != null and ls.busy():
			gauges.mode = "LIGHTSPEED SPOOLING %d%%  ·  " % int(100.0 * ls.spool_frac()) + gauges.mode
		elif g.ship.cruising():
			gauges.mode = ("FIELD CRUISE  ·  " if g.ship.cruise_field else "CRUISE  ·  ") + gauges.mode
		elif g.ship.cruise_spool > 0.0:
			gauges.mode = "CRUISE SPOOLING %d%%  ·  " % int(100.0 * g.ship.cruise_spool / g.ship.CRUISE_SPOOL) + gauges.mode
		elif g.ship.cruise_why != "":
			gauges.mode = "NO CRUISE: " + g.ship.cruise_why.to_upper() + "  ·  " + gauges.mode
		gauges.queue_redraw()
	else:
		_put(ui.ship_name, str(h.name).to_upper() + "  ·  " + str(h.get("role", "")))
		_put(ui.ship_sub, ("Assist" if g.settings.get("assist", true) else "Decoupled") + " flight  •  " + g.ship.E("weapon").name + \
			("  •  AUTOPILOT" if g.ship.autopilot else "") + ("  •  PAUSED" if g.paused else "") + ("  •  Mastery " + str(g.progress.mastery_level()) if g.progress.mastery_level() > 0 else ""))
		_put(ui.pilot_lbl, pl.hud_line())
	# a fleet battle's front bar (fleet_battle.gd)
	front.d = g.battle.front() if g.get("scenes") != null and not g.scenes.in_mode() and ui.left_col.visible else {}
	if g.progress.banner.has("time"):
		front.d.erase("goal")      # the banner is in its place
	front.visible = not front.d.is_empty()
	for l in [ui.title, ui.title_sub, danger_lbl]:
		l.visible = not front.visible and not g.deep.inside()      # the bar takes the place name's spot
	ui.top_bar.position.y = (154.0 if not (front.d.get("goal", {}) as Dictionary).is_empty() else 104.0) if front.visible else 8.0
	if front.visible:
		front.queue_redraw()
	# status line: one dim line for the other careers' readouts
	var lt: Array = []
	for t_ in [g.base.hud_text(), g.flagship.hud_text() if g.get("flagship") != null else "", g.contraband.hud_text(), g.nav.hud_text() if g.get("nav") != null else "", g.gates.hud_text() if g.get("gates") != null else "", g.universe.hud_text(), g.merchant.hud_text(), g.explore.hud_text(), g.ground.hud_text(), g.losses.hud_text(), g.merc.hud_text(), g.outlaws.hud_text(), g.gevents.hud_text(), g.haul.hud_text(), g.roles.hud_text(), g.rfx.hud_text() if g.get("rfx") != null else ""]:
		if t_ != "":
			lt.append(t_)
	_put(status_lbl, "  ·  ".join(lt))
	status_lbl.visible = status_lbl.text != "" and not g.deep.inside()
	update_crime()
	var title_up: bool = ui.front != null and ui.front.title_active()
	# prison: the card opens itself once per stay, then folds into the chip
	var jail: bool = g.law.in_prison()
	if jail and not prison_seen and not title_up:
		prison_seen = true
		ui.prison_box.show()
	elif not jail:
		prison_seen = false
		ui.prison_box.hide()
	if ui.prison_box.visible:
		_fill_prison()
	if comms_open == "fence":
		# the fence panel closes itself when you fly out of reach
		if ui.modal.visible and not g.contraband.black_market():
			ui.modal.hide()
		if not ui.modal.visible:
			comms_open = ""
	ui.claim_box.visible = claim and not title_up and not g.battle.pod_on() and not g.epod.on()     # a pod has its own label
	pod_box.visible = g.epod.on() and not title_up and not g.epod.pod.held
	weapon.visible = not g.touch and not g.epod.on()
	if g.epod.on():
		var pod_t: Array = g.epod.card()
		_put(pod_box.body, str(pod_t[1]))
		pod_box.body.show()
		pod_call.visible = str(pod_t[2]) != ""
		pod_call.text = str(pod_t[2])
	if claim:
		_put(ui.claim_lbl, "Your cargo is lost. You are at %s.\nYour next ship is prepped in %d s." % [str(g.db.planets[int(S.current)].name), int(float(S.get("relaunch", 0.0)))])
		ui.claim_lbl.show()
		ui.claim_btn.text = "Expedite claim: %s CR" % g.fmt(pl.expedite_fee())
	var fu: float = g.fuel.frac()
	var low: bool = float(S.fuel) < g.ship.fuel_to_home() and g.fuel.pump_dist() > g.fuel.DOCK_R * 3.0
	var ftxt := str(int(S.fuel))
	if g.rescue_active():
		ftxt = "TOW"
	elif float(S.fuel) <= 0.0:
		ftxt = "EMPTY"
	elif low:
		ftxt += "  BINGO"
	ui.set_bar("fuel", fu, ftxt)
	var fb: UI.Bar = ui.bars.fuel[0]
	var blink := (fu < 0.25 or low) and fmod(g.time, 0.8) < 0.4
	fb.col = Color("#ff8a96") if blink else Color("#9be37a")
	gauge_icons.fuel.set_icon("fuel", fb.col)
	var full_c: bool = c >= int(st.cap) and int(st.cap) > 0
	(ui.bars.cargo[0] as UI.Bar).col = Color("#ff8a96") if full_c else Color("#dff2fa")
	gauge_icons.cargo.set_icon("cargo", Color("#ff8a96") if full_c else Color("#dff2fa"))
	var uv = g.get("universe")
	if uv != null and uv.has_method("drive"):
		var dv: float = uv.drive()
		var dmax: float = maxf(1.0, float(uv.DRIVE_TANK))
		ui.set_bar("drive", dv / dmax, "%d/%d" % [int(dv), int(dmax)])
		var dlow: bool = dv < dmax * 0.25
		(ui.bars.drive[0] as UI.Bar).col = Color("#ff8a96") if dlow else Color("#9fb8ff")
		gauge_icons.drive.set_icon("drive", Color("#ff8a96") if dlow else Color("#9fb8ff"))
	# stranded: offer the rescue tug
	var str_on: bool = g.fuel.stranded()
	ui.strand_box.visible = str_on and not title_up
	if str_on:
		var fee: int = g.fuel.rescue_fee()
		ui.strand_btn.text = "Call rescue tug: " + str(fee) + " CR" + (" (on credit)" if float(S.credits) < fee else "") + ("" if g.touch else "  " + g.controls.prompt("return"))
	var dr_on: bool = not str_on and g.fuel.drive_stranded()
	drive_box.visible = dr_on and not title_up
	if dr_on:
		var hv: float = g.fuel.harvest_value()
		drive_burn.visible = hv > 0.0
		drive_burn.text = "Burn hold fuel: +%d" % int(minf(hv, g.universe.DRIVE_TANK - g.universe.drive()))
		var cf: int = g.fuel.courier_fee()
		drive_call.text = "Call fuel courier: %d CR" % cf + (" (on credit)" if float(S.credits) < cf else "")
	var wi := int(S.current)
	var p: Dictionary = g.db.planets[wi]
	var env: Dictionary = p.env
	_put(ui.title, p.name.to_upper())
	_put(ui.title_sub, g.db.systems[int(p.system)].name + "  •  " + str(env.get("label", "")))
	if g.get("authority") != null:
		_put(danger_lbl, "DANGER TO YOU: " + g.authority.danger_name(int(p.system)).to_upper())
		ui.font_col(danger_lbl, g.authority.danger_col(int(p.system)))
	ui.update_alerts()
	ui.update_tracker()
	_weapon_block()
	_prompt_line()
	var bn: Dictionary = g.progress.banner
	if bn.has("time"):
		_put(ui.banner, bn.text)
		_put(ui.banner_sub, bn.sub)
		var a := clampf(float(bn.time), 0.0, 1.0)
		ui.font_col(ui.banner, Color(bn.color, a))
		ui.font_col(ui.banner_sub, Color(ui.C_TEXT, a))
	else:
		_put(ui.banner, "")
		_put(ui.banner_sub, "")
	var bp: Control = ui.bottleneck.get_meta("panel")
	bp.visible = g.overlay
	if g.overlay:
		_put(ui.bottleneck, ui.diagnose(wi))
	bp.offset_bottom = -12.0 - (weapon.size.y + 8.0 if weapon.visible else 0.0)
	place_bottom()
	_update_target()

## Weapon block: weapons free or safe, then the loadout rack: the mining
## laser, a tile per combat gun type (count, ammo bar, cooldown or rail
## charge), missiles (lock state) and flares; the aim and lock line below.
func _weapon_block():
	var pl = g.pilot
	var s: Dictionary = pl.st()
	var free: bool = pl.weapons_free
	_put(wpn_head, "WEAPONS FREE" if free else "WEAPONS SAFE")
	ui.font_col(wpn_head, ui.C_BAD if free else ui.C_DIM)
	_put(wpn_key, key("weapons_free"))
	wpn_key.visible = wpn_key.text != "" and not g.touch
	var keys: bool = not g.touch
	var tiles: Array = []
	var special: String = g.crafting.hud_text() if g.get("crafting") != null else ""
	var mn: String = str(g.ship.E("weapon").name)
	if g.ship.can_mine():
		tiles.append({"icon": "mining", "col": Style.CYAN, "name": "DRILL" if g.ship.digs() else "MINING", "key": key("mine") if keys else "",
			"count": "", "bar": -1.0, "hot": not free, "dim": free})
	var sg = g.get("sguns")
	var guns := ""
	if sg != null:
		var f: Array = sg.fit()
		var am: Array = sg.ammo_list()
		var by := {}
		for i in range(f.size()):
			var k := str(f[i])
			if not by.has(k):
				by[k] = {"n": 0, "a": 0, "m": 0, "cd": 0.0}
			var e: Dictionary = by[k]
			e.n += 1
			if i < am.size() and int(am[i]) >= 0:
				e.a += int(am[i])
				e.m += sg.ammo_max(i)
			if i < sg.cds.size():
				e.cd = maxf(float(e.cd), float(sg.cds[i]) / maxf(0.01, float(sg.t(k).cad)))
		for k in sg.ORDER:
			if not by.has(k):
				continue
			var e: Dictionary = by[k]
			var d: Dictionary = sg.t(k)
			tiles.append({"icon": k, "col": d.col, "name": str(d.short).to_upper(), "key": key("fire_pointer") if keys and tiles.size() == 1 else "",
				"count": ("%d×" % int(e.n)) if int(e.n) > 1 else "", "bar": (float(e.a) / float(e.m)) if int(e.m) > 0 else -1.0,
				"warn": int(e.m) > 0 and int(e.a) <= 0, "cd": clampf(float(e.cd), 0.0, 1.0) if free else 0.0,
				"charge": sg.charge_frac() if k == "rail" else 0.0, "dim": not free, "hot": free})
		var amt: String = sg.ammo_text()
		if amt != "":
			guns = amt
		if sg.charge_frac() > 0.0:
			guns += ("  ·  " if guns != "" else "") + "RAIL %d%%" % int(sg.charge_frac() * 100.0)
	var mm: int = pl.missiles_max()
	var locking: bool = pl.lock_id >= 0
	tiles.append({"icon": "missile", "col": Style.ACCENT, "name": "LOCKED" if locking and pl.locked() else "MISSILE", "key": key("missile") if keys else "",
		"count": "%d/%d" % [int(s.missiles), mm], "bar": float(s.missiles) / float(maxi(1, mm)), "warn": int(s.missiles) <= 0 and mm > 0,
		"hot": locking and pl.locked()})
	var fm: int = pl.flares_max()
	tiles.append({"icon": "flare", "col": Style.GOLD, "name": "FLARES", "key": key("flares") if keys else "",
		"count": "%d/%d" % [int(s.flares), fm], "bar": float(s.flares) / float(maxi(1, fm)), "warn": int(s.flares) <= 0 and fm > 0,
		"hot": pl.m_tgt.has(-1) and int(s.flares) > 0})
	for i in range(wpn_tiles.size()):
		var t: Kit.IconTile = wpn_tiles[i]
		t.visible = i < tiles.size()
		if t.visible:
			t.set_state(tiles[i])
	var aim := "Aim: %s%s" % [pl.aim_name(), (" [%s]" % key("sub_aim")) if key("sub_aim") != "" and not g.touch else ""]
	_put(wpn_name, mn + ("  ·  " + special if special != "" else "") + "  ·  " + aim)
	var lock := ""
	if locking:
		lock = "LOCKED" if pl.locked() else "locking"
	var bits: Array = []
	for b_ in [guns, lock]:
		if b_ != "":
			bits.append(b_)
	_put(wpn_ord, "   ·   ".join(bits))
	wpn_ord.visible = wpn_ord.text != ""

## Prompt line: the always-on routes (Wristlink, Map, Commands) and the
## context actions that apply now, each with its live key chip.
func _prompt_line():
	# hidden on touch (its buttons are the prompts) and under the title screen
	prompts.visible = not g.touch and ui.left_col.visible
	if not prompts.visible:
		return
	var items: Array = []
	if g.deep.inside():                 # nothing here but the flying and the fight
		prompts.set_items(context_prompts().slice(0, 6))
		return
	# v0.58: the interact key leads when there is something to use here
	var it: Dictionary = g.interact.current() if g.get("interact") != null else {}
	if not it.is_empty():
		var held := str(it.get("held", ""))
		items.append([key("use"), str(it.text) + (("  (" + held + ")") if held != "" else ""), func(): g.do_action("use")])
	var ct := comms_target()
	if ct != "":
		items.append([key(["comms_yes"]), {"fence": "Black market", "prison": "Prison: your options"}.get(ct, ct), func(): open_comms()])
	# what you are doing now leads: a fight, a trip or mining (context_prompts)
	items.append_array(context_prompts().slice(0, 4))
	var wl := act(["wristlink"])
	items.append([key(wl), "Wristlink", func():
		if g.get("wristlink") != null:
			g.wristlink.toggle()])
	items.append([key(["win_map"]), "Map", func(): ui.toggle("win_map")])
	items.append([key(["command_wheel", "quick_menu"]), "Pilot console", func(): g.controls.open_quick()])
	prompts.set_items(items.slice(0, 9))

## The keys for what you are doing in flight right now, as prompt items:
## in a fight fire, missile (once locked), flares (a missile inbound) and
## boost; travelling the course key, cruise and lightspeed; mining the
## trigger, unload and return. Keys with no binding drop out.
func context_prompts() -> Array:
	var out: Array = []
	if g.epod.on():
		return out           # nothing aboard a pod but its beacon (interact.gd)
	var pl = g.get("pilot")
	var fight: bool = pl != null and pl.engaged()
	if fight:
		var fk: Array = []
		for a in ["fire_pointer", "mine"]:
			if key(a) != "" and not key(a) in fk:
				fk.append(key(a))
		out.append([" / ".join(fk), "Fire", null])
		var s: Dictionary = pl.st()
		if pl.lock_id >= 0 and int(s.missiles) > 0:
			out.append([key("missile"), "Missile" + ("" if pl.locked() else " (locking)"), func(): g.do_action("missile")])
		if int(s.flares) > 0 and pl.m_tgt.has(-1):
			out.append([key("flares"), "Flares: missile inbound", func(): g.do_action("flares")])
		if float(g.ship.st.get("boost", 1.0)) > 1.0:
			out.append([key("boost"), "Boost (hold)", null])
	else:
		var nv = g.get("nav")
		if nv != null and g.get("marks") != null:
			if nv.paused():
				out.append([key("nav"), "Resume course", func(): g.do_action("nav")])
			elif not nv.active() and g.marks.tracked_key() != "":
				out.append([key("nav"), "Course to mission", func(): g.do_action("nav")])
		var low: bool = g.fuel.frac() < 0.3
		var full: bool = g.total(g.S.cargo) >= int(g.ship.st.cap)
		if low or full:
			out.append([key("return"), "Return to drop-off", func(): g.do_action("return")])
		if g.total(g.S.cargo) > 0:
			out.append([key("unload"), "Unload to transport", null])
		if not full and g.ship.has_method("pick_target") and not g.ship.pick_target(false, Vector2.ZERO).is_empty():
			out.append([key("mine"), "Mine (hold)", null])
		elif not (nv != null and nv.active()) and not g.ship.cruising():
			out.append([key("cruise"), "Cruise (hold)", null])
	var keep: Array = []
	for it in out:
		if str(it[0]) != "":
			keep.append(it)
	return keep

# --------------------------------------------------------------- comms

## What the comms key (Enter / pad B) opens when no travel event is asking:
## "fence" at an Outer Rim black market, "prison" in Gravelock, else "".
func comms_target() -> String:
	if g.law.in_prison():
		return "prison"
	if g.contraband.black_market():
		return "fence"
	return ""

func open_comms():
	match comms_target():
		"prison":
			ui.prison_box.visible = not ui.prison_box.visible
			if ui.prison_box.visible:
				_fill_prison()
		"fence":
			open_fence()

func close_prison():
	ui.prison_box.hide()

func _fill_prison():
	var S: Dictionary = g.S
	var pr: Dictionary = g.law.st().prison
	var lw = g.law
	var rest_b: Button = ui.prison_box.get_meta("rest")
	var kit_b: Button = ui.prison_box.get_meta("kit")
	var t := ""
	if lw.breaking():
		t = "BREAKOUT! Reach the marked exit: %d s left, %d m to go.\nGet shot down or run out of time and the sentence grows by half." % [int(pr.brk.t), int((S.player as Vector2).distance_to(pr.brk.to))]
	elif pr.get("rest", false):
		t = "%d:%02d left. Resting in your cell: time runs %d times faster.\nMerits so far: %d" % [int(lw.sentence()) / 60, int(lw.sentence()) % 60, int(lw.REST_SPEED), int(pr.get("merits", 0))]
	else:
		t = "%d:%02d left. You serve on foot in the cell block: drill the tunnels, every ore is a merit (-%ds).\nMerits so far: %d%s" % [int(lw.sentence()) / 60, int(lw.sentence()) % 60, int(lw.MERIT_SECONDS), int(pr.get("merits", 0)), "  ·  you have a cutting charge" if pr.get("kit", false) else ""]
	_put(ui.prison_lbl, t)
	ui.prison_lbl.show()
	ui.prison_btn.visible = pr.get("kit", false) and not lw.breaking()
	rest_b.visible = not lw.breaking()
	var rt: String = "Back to the yard work" if pr.get("rest", false) else "Rest in cell"
	if rest_b.text != rt:
		rest_b.text = rt
	kit_b.visible = not lw.breaking() and not pr.get("kit", false)
	kit_b.disabled = lw.kit_lock() != ""

## The black market comms panel (in ui.modal, so a pad can drive it and
## Esc / B closes it): fence contraband, fit a shielded compartment.
func open_fence():
	var cb_ = g.contraband
	if not cb_.black_market():
		return
	for ch in ui.modal.get_children():
		ui.modal.remove_child(ch)
		ch.queue_free()
	var card := Kit.Card.new(ui, "choice", 420.0, ui.C_GOLD)
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	card.set_text("OUTER RIM  ·  BLACK MARKET", "THE FENCE", "No names, no receipts. Contraband sells here at the fence's price; a shielded compartment hides more of it from scans.")
	var lv_ := int(cb_.st().compartment) + 1
	if cb_.total() > 0:
		card.add_button("Fence %d units: %s CR" % [cb_.total(), g.fmt(cb_.sale_value())], func():
			cb_.sell_all()
			open_fence(), true)
	else:
		card.body.text += "\n\nYou carry no contraband."
	if lv_ < cb_.COMPARTMENT.size():
		card.add_button("Fit shielded compartment (%d units): %s CR" % [cb_.COMPARTMENT[lv_], g.fmt(cb_.COMPARTMENT_PRICE[lv_])], func():
			cb_.buy_compartment()
			open_fence())
	card.add_button("Leave  " + g.controls.prompt("menu"), func(): ui.modal.hide())
	ui.modal.add_child(card)
	ui.modal.show()
	comms_open = "fence"

# -------------------------------------------------------------- per frame

## Every frame: move the gauges and the target box to their screen points
## (a position change, no redraw), so they stay glued to moving ships.
func frame(_dt: float):
	if gauges == null:
		return
	var show_g: bool = style_now == "visor" and not g.pilot.claim_pending() and ui.left_col.visible and not (g.get("scenes") != null and g.scenes.in_mode())
	if gauges.visible != show_g:
		gauges.visible = show_g
	var xf: Transform2D = g.get_global_transform_with_canvas()
	var s: float = maxf(0.1, ui.ui_scale)
	if show_g:
		gauges.position = ((xf * Vector2(g.S.player)) / s).round()
		var r: float = clampf(Visor.Gauges.R * sqrt(maxf(0.2, g.zoom) / 0.85), 62.0, 120.0)
		if absf(r - gauges.radius) > 1.0:
			gauges.radius = r
			gauges.queue_redraw()
	if far != null and far.visible and far_src.size() == far.items.size():
		far.ship_pt = (xf * Vector2(g.S.player)) / s
		for i in range(far_src.size()):
			far.items[i].pt = (xf * Vector2(far_src[i])) / s
		far.queue_redraw()
	if target.visible and target_id >= 0:
		var t: Dictionary = g.combat.find(g.world(), target_id)
		if t.is_empty():
			target.hide()
		else:
			target.position = ((xf * Vector2(t.p)) / s).round()
			if target.lock >= 0.0 and not target.locked:
				target.lock = clampf(g.pilot.lock_t / g.pilot.MISSILE_LOCK, 0.0, 1.0)
				target.locked = g.pilot.locked()
				target.queue_redraw()

## Far markers: the lightspeed targets (lightspeed.gd), nearest first,
## with the key's pick marked. Hidden off the flight view and inside the
## exchange; the waypoint has its own marker, so it only shows when far.
const FAR_MAX := 8
func _update_far():
	if far == null:
		return
	var ls = g.get("lightspeed")
	var on: bool = ls != null and ui.left_col.visible and not (g.get("scenes") != null and g.scenes.in_mode()) \
		and not g.exchange.inside() and not g.pilot.claim_pending() and not g.deep.inside()
	far.visible = on
	if not on:
		far.items = []
		far_src = []
		return
	var pk: Dictionary = ls.target if ls.busy() else ls.pick()
	far.key_t = key("lightspeed")
	far.items = []
	far_src = []
	for o in ls.targets():
		if far_src.size() >= FAR_MAX:
			break
		if float(o.d) < 600.0:
			continue
		far.items.append({"name": o.name, "d": o.d, "kind": o.kind, "far": float(o.d) >= ls.MIN_D,
			"pick": not pk.is_empty() and str(pk.key) == str(o.key), "pt": Vector2.ZERO})
		far_src.append(o.p)

## Pick the target: the missile lock, else the nearest hostile in range.
func _update_target():
	var pl = g.pilot
	var w: Dictionary = g.world()
	var id: int = pl.lock_id
	if id < 0:
		var bd: float = pl.MISSILE_RANGE
		for o in w.get("warships", []):
			if not g.combat.foe_of_player(o) or o.get("disabled", false):
				continue
			var d: float = (o.p as Vector2).distance_to(g.S.player)
			if d < bd:
				bd = d
				id = int(o.id)
	var t: Dictionary = g.combat.find(w, id) if id >= 0 else {}
	var on: bool = not t.is_empty() and ui.left_col.visible and not pl.claim_pending()
	target.visible = on
	target_id = id if on else -1
	if not on:
		return
	var fac := str(t.fac)
	var fd: Dictionary = g.factions.def(fac) if g.get("factions") != null else {}
	var cls: Dictionary = g.combat.CLASSES.get(str(t.get("cls", "")), {})
	target.name_t = str(cls.get("name", "Contact")).to_upper()
	var crew: String = g.combat_view.crew(t) if not t.has("model") else ""
	var ship: String = g.combat_view.crew_ship_name(t) if crew != "" else ""
	var yard: String = g.combat_view.bought(t)
	if yard != "":
		target.name_t = yard.get_slice("_", 2).to_upper() + "  ·  " + target.name_t
	if ship != "":
		target.name_t = ship.to_upper() + "  ·  " + target.name_t
	if t.has("ace"):
		target.name_t = "ACE " + str(t.ace).to_upper() + "  ·  " + target.name_t
	if t.get("flee", false) and g.get("tactics") != null:
		target.name_t += "  ·  " + ("DRIVE DOWN" if g.combat.esub(t, "engines") < g.tactics.SPOOL_ENGINES else "JUMP %d%%" % int(g.tactics.spool_frac(t) * 100.0))
	target.sub_t = "%s  ·  %s" % [str(g.combat_view.FStyle.CREWS[crew].name) if ship != "" else str(t.get("band", "Pirates" if g.combat.is_pirate(t) else fd.get("name", fac.capitalize()))), _dist(float((t.p as Vector2).distance_to(g.S.player)))]
	var mh: float = g.combat.max_hp(fac, str(t.get("cls", "")))
	var ms: float = g.combat.max_sh(fac, str(t.get("cls", "")))
	target.hull = float(t.hp) / maxf(1.0, mh)
	target.has_shield = ms > 0.0
	target.shield = float(t.get("sh", 0.0)) / maxf(1.0, ms)
	target.col = ui.C_BAD if g.combat.foe_of_player(t) else ui.C_GOLD
	var locking: bool = int(pl.lock_id) == id
	target.lock = clampf(pl.lock_t / pl.MISSILE_LOCK, 0.0, 1.0) if locking else -1.0
	target.locked = locking and pl.locked()
	target.box = clampf(18.0 + 30.0 * g.zoom, 18.0, 46.0)
	# aimed targeting: the condition of its engines, weapons and shields
	target.subs = []
	target.aim = -1
	var keys: Array = g.combat.ENEMY_SUBS.duplicate()
	if t.has("deep"):                   # a giant's weak place (galaxy/deep/)
		keys = []
		target.name_t = g.deep.name_of(t)
		target.sub_t = _dist(float((t.p as Vector2).distance_to(g.S.player)))
		target.has_shield = false
		target.hull = g.deep.left_in(t)
	if cls.get("static", false):
		keys.erase("engines")     # batteries have no engines to hit
	var short := {"engines": "ENG", "weapons": "WPN", "shields": "SHD"}
	for k in keys:
		target.subs.append([short[k], g.combat.esub(t, k)])
	target.aim = keys.find(str(pl.aim_sub))
	var nose: Vector2 = g.get_global_transform_with_canvas().basis_xform(Vector2.from_angle(float(t.get("a", 0.0))))
	target.nose = nose.normalized() if nose.length() > 0.001 else Vector2.RIGHT
	target.queue_redraw()

func _dist(d: float) -> String:
	return "%.1f km" % (d / 1000.0) if d >= 1000.0 else "%d m" % int(d)

# ------------------------------------------------------------- layouts

## Visor gauges round the ship; the corner card shows only on touch.
func apply_style():
	style_now = hud_style()
	var visor: bool = style_now == "visor"
	for row in ui.hud_ship.get_children():
		if row.has_meta("bar_row"):
			row.visible = not visor
	ui.ship_name.visible = not visor and not g.touch
	ui.ship_sub.visible = not visor and not g.touch
	ui.pilot_lbl.visible = not visor
	# the corner card shows in card mode, and on touch (it holds the credits)
	ui.hud_panel.visible = not visor or g.touch
	if gauges != null:
		gauges.visible = visor

func apply_touch():
	var t: bool = g.touch
	ui.theme_res = ui.make_theme()
	ui.root.theme = ui.theme_res
	ui.portrait.theme = ui.theme_res
	ui.touch_ctrl.visible = t
	ui.alerts.visible = not t
	radar_lbl.visible = not t
	weapon.visible = not t
	prompts.visible = not t
	# on touch the credits ride in the corner card (the right column holds
	# the touch buttons under the minimap); on desktop they sit over the radar
	var into: Node = ui.hud_ship if t else ui.ledger.get_child(0)
	for i in range(2):
		var n: Control = [ui.hud_left, ui.hud_sub][i]
		if n.get_parent() != into:
			n.get_parent().remove_child(n)
			into.add_child(n)
			into.move_child(n, i)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if t else HORIZONTAL_ALIGNMENT_RIGHT
	ui.ledger.visible = not t
	_touch_gauges(t)
	while ui.note_items.size() > (4 if t else 6):
		var o: Array = ui.note_items.pop_front()
		o[0].queue_free()
	# windows sit between the top HUD and the bottom row on desktop
	ui.win.anchor_top = 0.1 if t else 0.0
	ui.win.anchor_bottom = 0.9 if t else 1.0
	ui.win.offset_top = 0.0 if t else 92.0
	ui.win.offset_bottom = 0.0 if t else -96.0
	ui.resize_text(ui.root)
	var ms := 112.0 if t else 176.0
	ui.minimap.custom_minimum_size = Vector2(ms, ms)
	ui.minimap.size = Vector2(ms, ms)
	ui.right_col.offset_left = -(ms + 12.0) if t else -280.0
	ui.right_col.offset_right = -8.0 if t else -12.0
	ui.minimap.size_flags_horizontal = Control.SIZE_SHRINK_END
	radar_lbl.size_flags_horizontal = Control.SIZE_SHRINK_END
	ui.hint.visible = false
	var bp: Control = ui.bottleneck.get_meta("panel")
	if t:
		bp.anchor_left = 0.0
		bp.anchor_right = 0.0
		bp.anchor_top = 0.0
		bp.anchor_bottom = 0.0
		bp.offset_left = 8
		bp.offset_top = 136
		bp.grow_horizontal = Control.GROW_DIRECTION_END
		bp.grow_vertical = Control.GROW_DIRECTION_END
	else:
		bp.anchor_left = 1.0
		bp.anchor_right = 1.0
		bp.anchor_top = 1.0
		bp.anchor_bottom = 1.0
		bp.offset_right = -12
		bp.offset_bottom = -110
		bp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		bp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	apply_style()
	if ui.win.visible:
		ui.refresh()

## On touch the thumbs own the bottom of the screen: cargo, fuel and drive
## stand under the credits with the notifications below them. Otherwise they
## are the strip along the bottom, and notifications go under the radar.
func _touch_gauges(t: bool):
	var sr: BoxContainer = strip.get_child(0)
	sr.vertical = t
	sr.add_theme_constant_override("separation", 1 if t else 16)
	for l in strip.find_children("*", "Label", true, false):
		if l.has_meta("caption"):
			l.visible = not t
	for k in ["cargo", "fuel", "drive"]:
		(ui.bars[k][0] as Control).custom_minimum_size.x = 56.0 if t else (84.0 if k == "drive" else 104.0)
	for k in gauge_icons:
		(gauge_icons[k] as Control).custom_minimum_size = Vector2.ONE * (14.0 if t else 22.0)
	for n in [strip, ui.notes]:
		var into: Node = ui.left_col if t else (ui.root if n == strip else ui.right_col)
		if n.get_parent() != into:
			n.get_parent().remove_child(n)
			into.add_child(n)
	strip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	ui.hud_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if t else Control.SIZE_FILL
	if not t:
		ui.right_col.move_child(ui.notes, ui.alerts.get_index())
		strip.anchor_left = 0.5
		strip.anchor_right = 0.5
		strip.anchor_top = 1.0
		strip.anchor_bottom = 1.0
		strip.offset_left = 0
		strip.offset_right = 0
		strip.offset_top = -10
		strip.offset_bottom = -10

## Identify whether mining, transport or processing limits the operation.
func diagnose(wi: int) -> String:
	var w: Dictionary = g.S.worlds[wi]
	var f: Dictionary = g.industry.flow_of(wi)
	var loose := 0
	for o in w.ore:
		loose += int(o.n)
	var miners := 0
	var idle_m := 0
	var haulers := 0
	var full_h := 0
	for u in w.units:
		var r: String = g.fleet.role(u)
		if r in ["miner", "robot", "capital", "minehauler", "platform"]:
			miners += 1
			if int(u.get("tid", -1)) < 0 and u.state != "attached" and u.state != "anchored":
				idle_m += 1
		if g.fleet.capacity(u) > 0:
			haulers += 1
			if g.total(u.cargo) >= g.fleet.capacity(u) * 0.9:
				full_h += 1
	var starved := 0
	var plants := 0
	for b in w.structures:
		if b.key in ["refinery", "factory"]:
			plants += 1
			if str(b.get("status", "")).begins_with("starved"):
				starved += 1
	var out = "LOGISTICS — " + g.db.planets[wi].name.to_upper() + "\n"
	out += "Ore released " + str(snappedf(float(f.r_mined), 0.1)) + "/s • delivered " + str(snappedf(float(f.r_delivered), 0.1)) + "/s • batches " + str(snappedf(float(f.r_processed) * 60.0, 0.1)) + "/min\n"
	out += "Miners " + str(miners) + " (" + str(idle_m) + " idle) • carriers " + str(haulers) + " (" + str(full_h) + " full) • loose ore " + str(loose) + "\n"
	out += "Storage " + str(g.industry.stock_total()) + "/" + str(g.industry.storage_cap()) + " • power " + str(int(g.industry.power(wi).x)) + "/" + str(int(g.industry.power(wi).y)) + "\n"
	var diag := ""
	if w.rocks.is_empty() and loose == 0:
		diag = "Belt exhausted."
	elif loose > 150 and loose > float(f.r_delivered) * 20.0:
		diag = "BOTTLENECK: TRANSPORT. Ore is piling up; add collectors, shuttles or a field depot."
	elif miners == 0 or (idle_m == 0 and haulers > miners * 2 and loose < 30):
		diag = "BOTTLENECK: MINING. Carriers are waiting for ore; add miners or robots."
	elif plants > 0 and starved == plants:
		diag = "BOTTLENECK: PROCESSING INPUTS. Plants are starved; set policies to keep inputs."
	elif g.industry.stock_total() >= g.industry.storage_cap() * 0.95:
		diag = "BOTTLENECK: STORAGE. Build storage depots or sell stock."
	elif g.industry.power(wi).x < g.industry.power(wi).y:
		diag = "BOTTLENECK: POWER. Build a power station."
	else:
		diag = "Operation balanced."
	return out + diag

