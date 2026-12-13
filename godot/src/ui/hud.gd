extends RefCounted
## HUD: the command bar, ship card, alerts, mission tracker, live refresh,
## bottleneck diagnosis and touch layout. Split out of ui.gd; ui.gd keeps
## forwarders with the same names, so callers use g.ui as before.

const UI := preload("res://src/ui/ui.gd")

var ui: UI
var g

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

func hud_card() -> PanelContainer:
	var pc := PanelContainer.new()
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc

## Neon HUD. Each zone has one job: pilot card (your ship, top-left),
## tracker (pinned goals), location (top-centre), ledger and minimap
## (top-right), alerts (bottom-right), tutorial / context line and the
## event log (bottom), and the command bar of hubs (bottom-centre).


func build_hud():
	ui.left_col = VBoxContainer.new()
	ui.left_col.position = Vector2(8, 8)
	ui.left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.left_col.add_theme_constant_override("separation", 8)
	ui.root.add_child(ui.left_col)
	# pilot card
	var left := ui.hud_card()
	ui.hud_panel = left
	ui.left_col.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 3)
	left.add_child(lv)
	ui.ship_name = ui.lbl("", 16, Color.WHITE)
	ui.ship_name.add_theme_font_override("font", ui.ui_caps)
	lv.add_child(ui.ship_name)
	ui.ship_sub = ui.lbl("", 8, ui.C_DIM)
	lv.add_child(ui.ship_sub)
	for k in [["hull", "HULL", "#ff6a5a"], ["shield", "SHIELD", "#7fd3ff"], ["cargo", "CARGO", "#ffb43c"], ["fuel", "FUEL", "#8fe07a"], ["energy", "ENERGY", "#56d8ff"], ["heat", "HEAT", "#ff6a2a"]]:
		var l := ui.lbl(k[1], 8, Color("#8fd8ff"))
		l.add_theme_font_override("font", ui.ui_caps)
		l.custom_minimum_size.x = 62
		var b := ui.bar(150, 8, Color(k[2]))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var v := ui.lbl("", 8, ui.C_TEXT)
		v.custom_minimum_size.x = 56
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		ui.bars[k[0]] = [b, v]
		lv.add_child(ui.hbox([l, b, v]))
	ui.pilot_lbl = ui.lbl("", 8, ui.C_DIM)
	lv.add_child(ui.pilot_lbl)
	ui.law_lbl = ui.lbl("", 8, ui.C_BAD)
	lv.add_child(ui.law_lbl)
	ui.hud_ship = lv
	# tracker: pinned goals
	ui.tracker = ui.hud_card()
	ui.left_col.add_child(ui.tracker)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	ui.tracker.add_child(tv)
	var th := ui.lbl("TRACKER", 8, ui.C_ACC)
	th.add_theme_font_override("font", ui.ui_caps)
	tv.add_child(th)
	ui.tracker_rows = VBoxContainer.new()
	ui.tracker_rows.add_theme_constant_override("separation", 2)
	tv.add_child(ui.tracker_rows)
	for i in range(3):
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(6, 6)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tl := ui.lbl("", 8, ui.C_TEXT)
		tl.custom_minimum_size.x = 230
		tl.clip_text = true
		var tr := ui.lbl("", 8, ui.C_TEXT)
		ui.tracker_rows.add_child(ui.hbox([dot, tl, tr]))
	# location
	var top := VBoxContainer.new()
	ui.top_bar = top
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.position.y = 8
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	ui.root.add_child(top)
	ui.title = ui.title_lbl("", 16, Color.WHITE)
	ui.title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(ui.title)
	ui.title_sub = ui.lbl("", 8, ui.C_DIM)
	ui.title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(ui.title_sub)
	ui.clear_bar = ui.bar(180, 5, ui.C_ACC)
	var cc := CenterContainer.new()
	cc.add_child(ui.clear_bar)
	top.add_child(cc)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# ledger and minimap
	var right := VBoxContainer.new()
	ui.right_col = right
	right.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	right.position = Vector2(-188, 8)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.add_theme_constant_override("separation", 10)
	ui.root.add_child(right)
	ui.ledger = ui.hud_card()
	right.add_child(ui.ledger)
	var gv := VBoxContainer.new()
	gv.add_theme_constant_override("separation", 0)
	ui.ledger.add_child(gv)
	ui.hud_left = ui.title_lbl("", 16, ui.C_GOLD)
	gv.add_child(ui.hud_left)
	ui.hud_sub = ui.lbl("", 8, ui.C_DIM)
	gv.add_child(ui.hud_sub)
	# corporation level (filled by g.goals.corp_level() when that exists)
	ui.corp_lbl = ui.lbl("", 8, Color("#8fd8ff"))
	ui.corp_lbl.add_theme_font_override("font", ui.ui_caps)
	ui.corp_bar = ui.bar(90, 6, ui.C_CYAN)
	ui.corp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ui.corp_row = ui.hbox([ui.corp_lbl, ui.corp_bar])
	ui.corp_row.hide()
	gv.add_child(ui.corp_row)
	ui.minimap = ui.Minimap.new(g)
	right.add_child(ui.minimap)
	var mrow := HBoxContainer.new()
	mrow.alignment = BoxContainer.ALIGNMENT_CENTER
	mrow.add_theme_constant_override("separation", 4)
	right.add_child(mrow)
	var ob := ui.btn("Overlay O", func(): g.overlay = not g.overlay, false, "Industrial logistics overlay", 8)
	ob.icon = ui.Style.icon("overlay", ui.C_ACC, 1)
	mrow.add_child(ob)
	mrow.add_child(ui.btn("Map M", func(): ui.toggle("galaxy"), false, "Galaxy map", 8))
	mrow.add_child(ui.btn("Wrist Tab", func():
		if g.get("wristlink") != null:
			g.wristlink.toggle(), false, "Wristlink: the mission board from anywhere", 8))
	# command bar
	ui.cmd_bar = PanelContainer.new()
	ui.cmd_bar.anchor_left = 0.5
	ui.cmd_bar.anchor_right = 0.5
	ui.cmd_bar.anchor_top = 1.0
	ui.cmd_bar.anchor_bottom = 1.0
	ui.cmd_bar.offset_bottom = -6
	ui.cmd_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.cmd_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.root.add_child(ui.cmd_bar)
	ui.dock = VBoxContainer.new()
	ui.cmd_bar.add_child(ui.dock)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	ui.dock.add_child(row)
	for h in ui.HUBS:
		var hb := ui.hub_button(h[0], h[1], h[2], func(): ui.toggle(h[3][0]))
		ui.hub_btns[h[0]] = hb
		row.add_child(hb)
	row.add_child(ui.hub_button("menu", "Menu", "Esc", func(): ui.escape()))
	# event log
	ui.notes = VBoxContainer.new()
	ui.notes.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ui.notes.position = Vector2(10, -150)
	ui.notes.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.notes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.notes.add_theme_constant_override("separation", 3)
	ui.root.add_child(ui.notes)
	# tutorial objective card above the command bar
	ui.tut_card = PanelContainer.new()
	ui.tut_card.add_theme_stylebox_override("panel", ui.Style.panel(ui.C_ACC, 14.0))
	ui.tut_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	ui.tut_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.tut_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.tut_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tvb := VBoxContainer.new()
	tvb.add_theme_constant_override("separation", 1)
	ui.tut_card.add_child(tvb)
	ui.tut_head = ui.lbl("", 8, ui.C_ACC)
	ui.tut_head.add_theme_font_override("font", ui.ui_caps)
	ui.tut_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tvb.add_child(ui.tut_head)
	ui.tut = ui.lbl("", 16, Color.WHITE)
	ui.tut.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tvb.add_child(ui.tut)
	ui.root.add_child(ui.tut_card)
	# alerts: hazard-striped cards, bottom-right
	ui.alerts = VBoxContainer.new()
	ui.alerts.anchor_left = 1.0
	ui.alerts.anchor_right = 1.0
	ui.alerts.anchor_top = 1.0
	ui.alerts.anchor_bottom = 1.0
	ui.alerts.offset_right = -10
	ui.alerts.offset_bottom = -80
	ui.alerts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ui.alerts.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.alerts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.alerts.add_theme_constant_override("separation", 6)
	ui.root.add_child(ui.alerts)
	for i in range(3):
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var row2 := HBoxContainer.new()
		var hz := ui.Style.hazard_rect(ui.C_ACC, 8)
		row2.add_child(hz)
		var al := ui.lbl("", 8, ui.C_TEXT)
		al.custom_minimum_size.x = 250
		al.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row2.add_child(al)
		card.add_child(row2)
		card.hide()
		ui.alerts.add_child(card)
		ui.alert_cards.append([card, hz, al])
	# out of fuel prompt
	ui.strand_box = VBoxContainer.new()
	ui.strand_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ui.strand_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.strand_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	ui.strand_box.position.y += 70
	ui.strand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var sl := ui.title_lbl("OUT OF FUEL", 32, ui.C_BAD)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.strand_box.add_child(sl)
	var sl2 := ui.lbl("Your ship is drifting. A tug can tow you home for a fee (on credit if you\ncannot pay: you then mine off the debt), or a refuelling drone can reach you.", 8, ui.C_TEXT)
	sl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.strand_box.add_child(sl2)
	ui.strand_btn = ui.btn("Call rescue tug", func(): g.fuel.call_rescue(), false, "", 16)
	ui.strand_box.add_child(ui.strand_btn)
	ui.root.add_child(ui.strand_box)
	ui.strand_box.hide()
	# ship destroyed: insurance claim prompt
	ui.claim_box = VBoxContainer.new()
	ui.claim_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ui.claim_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.claim_box.grow_vertical = Control.GROW_DIRECTION_BOTH
	ui.claim_box.position.y += 70
	ui.claim_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var cl := ui.title_lbl("SHIP DESTROYED", 32, ui.C_BAD)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.claim_box.add_child(cl)
	ui.claim_lbl = ui.lbl("", 8, ui.C_TEXT)
	ui.claim_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.claim_box.add_child(ui.claim_lbl)
	ui.claim_btn = ui.btn("Expedite claim", func(): g.pilot.expedite(), false, "", 16)
	ui.claim_box.add_child(ui.claim_btn)
	ui.root.add_child(ui.claim_box)
	ui.claim_box.hide()
	# Gravelock prison
	ui.prison_box = VBoxContainer.new()
	ui.prison_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	ui.prison_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.prison_box.position.y += 90
	ui.prison_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var pt := ui.title_lbl("GRAVELOCK PRISON", 16, ui.C_BAD)
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.prison_box.add_child(pt)
	ui.prison_lbl = ui.lbl("", 8, ui.C_TEXT)
	ui.prison_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.prison_box.add_child(ui.prison_lbl)
	ui.prison_btn = ui.btn("Attempt escape", func(): g.law.try_escape(), false, "", 8)
	ui.prison_box.add_child(ui.prison_btn)
	ui.root.add_child(ui.prison_box)
	ui.prison_box.hide()
	# Outer Rim black market (docked)
	ui.fence_box = VBoxContainer.new()
	ui.fence_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	ui.fence_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.fence_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ui.fence_box.position.y -= 120
	ui.fence_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var ft := ui.lbl("BLACK MARKET", 8, ui.C_GOLD)
	ft.add_theme_font_override("font", ui.ui_caps)
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.fence_box.add_child(ft)
	ui.fence_btn = ui.btn("Fence contraband", func(): g.contraband.sell_all(), false, "", 8)
	ui.fence_box.add_child(ui.fence_btn)
	ui.comp_btn = ui.btn("Fit shielded compartment", func(): g.contraband.buy_compartment(), false, "", 8)
	ui.fence_box.add_child(ui.comp_btn)
	ui.root.add_child(ui.fence_box)
	ui.fence_box.hide()
	ui.hint = ui.lbl("", 8, ui.C_DIM)
	ui.hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	ui.hint.position.y = -22
	ui.hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.root.add_child(ui.hint)
	ui.banner = ui.title_lbl("", 32, ui.C_GOLD)
	ui.banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	ui.banner.position.y = 90
	ui.banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.root.add_child(ui.banner)
	ui.banner_sub = ui.lbl("", 16, ui.C_TEXT)
	ui.banner_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	ui.banner_sub.position.y = 130
	ui.banner_sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ui.banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.root.add_child(ui.banner_sub)
	var bp := PanelContainer.new()
	bp.anchor_left = 1.0
	bp.anchor_right = 1.0
	bp.anchor_top = 1.0
	bp.anchor_bottom = 1.0
	bp.offset_right = -8
	bp.offset_bottom = -72
	bp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.root.add_child(bp)
	ui.bottleneck = ui.lbl("", 8, ui.C_TEXT)
	ui.bottleneck.custom_minimum_size.x = 300
	ui.bottleneck.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bp.add_child(ui.bottleneck)
	bp.visible = false
	ui.bottleneck.set_meta("panel", bp)

## Command bar button: glowing hub icon over the hub name, key hint in the corner.


func hub_button(id: String, text: String, key: String, cb: Callable) -> Button:
	var b := ui.btn(text.to_upper(), cb, false, text + "  [" + key + "]", 8)
	b.icon = ui.Style.icon(id, ui.C_ACC, 2)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.custom_minimum_size = Vector2(74 if id != "menu" else 58, 50)
	b.add_theme_font_override("font", ui.ui_caps)
	b.add_theme_font_size_override("font_size", ui.fs(8) - 3)
	var k := ui.lbl(key, 8, Color("#bff6ff"))
	k.add_theme_font_size_override("font_size", ui.fs(8) - 4)
	k.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	k.position = Vector2(-4 - 8.0 * key.length(), 1)
	k.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(k)
	b.set_meta("key_lbl", k)
	b.set_meta("key_tip", text)
	if HUB_ACTIONS.has(id):
		b.set_meta("action", HUB_ACTIONS[id])
	return b

## The action each command bar button's key chip shows (controls.gd).
const HUB_ACTIONS := {"ship": "win_upgrades", "fleet": "win_fleet", "industry": "win_industry", "research": "win_research",
	"factions": "win_factions", "galaxy": "win_galaxy", "exchange": "win_market", "menu": "menu"}

## Key chips on the command bar follow the bindings and the device in use:
## keyboard keys, or on a pad only the buttons it has (Start, Back).
func refresh_key_chips():
	if g.get("controls") == null:
		return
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

## Show the alert cards: raids, the Vharr offensive, fuel and debt.


func update_alerts():
	var S: Dictionary = g.S
	var list: Array = []
	var w: Dictionary = g.world()
	# failed ship systems (damage.gd): one card, a short line each
	var fails: Array = g.damage.failures() if g.get("damage") != null and not g.combat.flag_down() else []
	if not fails.is_empty():
		list.append([ui.C_BAD, "\n".join(fails)])
	var r: Dictionary = w.get("raid", {})
	if r.get("warned", false) and r.has("fac"):
		list.append([ui.C_BAD, "RAID INBOUND  •  %s in %ds\nRally your warships in Fleet %s" % [g.factions.def(str(r.fac)).name, int(maxf(0.0, float(r.t))), g.controls.prompt("win_fleet")]])
	var eg = g.get("endgame")
	if eg != null:
		var a: Dictionary = eg.state().arc
		if not a.is_empty() and not a.get("done", false) and int(a.get("wi", -1)) >= 0:
			list.append([ui.C_BAD, "VHARR OFFENSIVE  •  %s, wave %d%s" % [g.db.planets[int(a.wi)].name, int(a.wave) + 1, " attacking" if a.get("live", false) else " in %ds" % int(maxf(0.0, float(a.t)))]])
	var low: bool = float(S.fuel) < g.ship.fuel_to_home() and g.fuel.pump_dist() > g.fuel.DOCK_R * 3.0
	if low and not g.fuel.stranded():
		list.append([ui.C_ACC, "BINGO FUEL  •  not enough to get home\n%s return now" % g.controls.prompt("return")])
	elif g.fuel.frac() < 0.25 and not g.fuel.stranded():
		list.append([ui.C_ACC, "FUEL %d%%  •  %s return to refuel" % [int(g.fuel.frac() * 100.0), g.controls.prompt("return")]])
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
			c[2].text = list[i][1]
			c[2].add_theme_color_override("font_color", col.lerp(Color.WHITE, 0.35))
		else:
			c[0].hide()

## Tracker: up to three pinned goals (contracts, galaxy share, races).


func update_tracker():
	var rows: Array = []
	# goal chains from the progression system come first, when it exists:
	# g.goals.tracker_lines() -> [{text, progress 0..1, value_text, color}]
	# an active job comes first, then goal chains, then other jobs
	var con = g.S.get("contracts", {})
	var jobs: Array = con.get("active", []) if typeof(con) == TYPE_DICTIONARY else []
	if not jobs.is_empty():
		rows.append([ui.C_GOLD, str(jobs[0].get("text", "Job")), g.jobs.where_text(jobs[0])])
	var gl = g.get("goals")
	if gl != null and gl.has_method("tracker_lines"):
		for e in gl.tracker_lines():
			if rows.size() >= 2:
				break
			var v: String = str(e.get("value_text", ""))
			if v == "" and e.has("progress"):
				v = "%d%%" % int(float(e.progress) * 100.0)
			rows.append([e.get("color", ui.C_ACC), str(e.get("text", "")), v])
	if gl != null and gl.has_method("corp_level"):
		var cl: Dictionary = gl.corp_level()
		ui.corp_row.show()
		ui.corp_lbl.text = "CORP LV %d" % int(cl.get("level", 1))
		ui.corp_bar.value = float(cl.get("frac", 0.0))
		ui.corp_bar.queue_redraw()
	for o in jobs.slice(1):
		if rows.size() >= 2:
			break
		rows.append([ui.C_GOLD, str(o.get("text", "Job")), g.jobs.where_text(o)])
	var eg = g.get("endgame")
	if eg != null and rows.size() < 3:
		rows.append([ui.C_CYAN, "Galaxy share", "%.1f%%" % (eg.galaxy_share() * 100.0)])
	for i in range(ui.tracker_rows.get_child_count()):
		var row: HBoxContainer = ui.tracker_rows.get_child(i)
		row.visible = i < rows.size()
		if i < rows.size():
			row.get_child(0).color = rows[i][0]
			row.get_child(1).text = rows[i][1]
			row.get_child(2).text = rows[i][2]
	ui.tracker.visible = not rows.is_empty() and not g.touch

## On the small touch layout the status panel fills the top-left, so the
## planet title and tutorial line centre on the free space beside it.


func place_top():
	var cx: float = ui.root.size.x / 2.0
	if g.touch:
		var lo: float = ui.hud_panel.global_position.x + ui.hud_panel.size.x * ui.ui_scale + 6.0
		var hi: float = ui.right_col.global_position.x - 6.0
		cx = (lo + hi) / 2.0
		ui.tut.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ui.tut.custom_minimum_size.x = maxf(80.0, hi - lo - 30.0)
		ui.tut_card.size.x = ui.tut.custom_minimum_size.x + 30.0
		ui.tut_card.position.x = cx - ui.tut_card.size.x / 2.0
	ui.top_bar.position.x = cx - ui.top_bar.size.x / 2.0


func refresh_hud():
	var S: Dictionary = g.S
	ui.place_top()
	var cr := float(S.credits)
	ui.shown_credits = lerpf(ui.shown_credits, cr, 0.6) if absf(cr - ui.shown_credits) > 1.0 else cr
	var cap: int = g.industry.storage_cap()
	if float(S.credits) < 0.0:
		ui.hud_left.text = "DEBT " + g.fmt(-ui.shown_credits) + " CR"
		ui.font_col(ui.hud_left, ui.C_BAD)
	else:
		ui.hud_left.text = g.fmt(ui.shown_credits) + " CR"
		ui.font_col(ui.hud_left, ui.C_GOLD)
	ui.hud_sub.text = str(int(S.rp)) + " RP  •  " + str(int(S.blueprints)) + " BP" + ("" if g.touch else "\nstock " + str(g.industry.stock_total()) + "/" + str(cap) + "  •  +" + g.fmt(g.royalty()) + "/s")
	var st: Dictionary = g.ship.st
	var c: int = g.total(S.cargo)
	var pl = g.pilot
	var claim: bool = pl.claim_pending()
	ui.set_bar("hull", g.combat.flag_hp() / maxf(1.0, g.combat.flag_max()), ("CLAIM %ds" % int(float(S.get("relaunch", 0.0)))) if claim else str(int(g.combat.flag_hp())))
	ui.set_bar("shield", (pl.shield("f") + pl.shield("r")) / maxf(1.0, 2.0 * pl.shield_max()), "%d / %d" % [int(pl.shield("f")), int(pl.shield("r"))])
	var ht: String = g.base.hud_text()
	ui.pilot_lbl.text = pl.hud_line() + ("  WEAPONS FREE" if pl.weapons_free else "") + (("\n" + ht) if ht != "" else "")
	var lt: Array = []
	for t_ in [g.law.hud_text(), g.contraband.hud_text(), g.merchant.hud_text(), g.explore.hud_text(), g.ground.hud_text(), g.merc.hud_text(), g.roles.hud_text()]:
		if t_ != "":
			lt.append(t_)
	ui.law_lbl.text = "  ".join(lt)
	var cb_ = g.contraband
	ui.fence_box.visible = cb_.black_market() and not ui.jail_now()
	if ui.fence_box.visible:
		ui.fence_btn.visible = cb_.total() > 0
		ui.fence_btn.text = "Fence %d units: %s CR" % [cb_.total(), g.fmt(cb_.sale_value())]
		var lv_ := int(cb_.st().compartment) + 1
		ui.comp_btn.visible = lv_ < cb_.COMPARTMENT.size()
		if ui.comp_btn.visible:
			ui.comp_btn.text = "Fit shielded compartment (%d units): %s CR" % [cb_.COMPARTMENT[lv_], g.fmt(cb_.COMPARTMENT_PRICE[lv_])]
	ui.law_lbl.visible = ui.law_lbl.text != ""
	var jail: bool = g.law.in_prison()
	ui.prison_box.visible = jail and not (ui.front != null and ui.front.title_active())
	if jail:
		var pr: Dictionary = g.law.st().prison
		ui.prison_lbl.text = "%d:%02d left. Mine the yard: every ore you haul in is a merit (-%ds).\nMerits so far: %d" % [int(g.law.sentence()) / 60, int(g.law.sentence()) % 60, int(g.law.MERIT_SECONDS), int(pr.get("merits", 0))]
		ui.prison_btn.visible = pr.get("kit", false)
	ui.claim_box.visible = claim and not (ui.front != null and ui.front.title_active())
	if claim:
		ui.claim_lbl.text = "Your cargo is lost. You woke in the med bay at %s.\nThe insurer delivers a replacement hull in %d s." % [str(g.db.planets[int(S.current)].name), int(float(S.get("relaunch", 0.0)))]
		ui.claim_btn.text = "Expedite claim: %s CR" % g.fmt(pl.expedite_fee())
	ui.set_bar("cargo", float(c) / maxf(1, int(st.cap)), str(c) + "/" + str(st.cap))
	ui.set_bar("energy", float(S.energy) / maxf(1.0, float(st.capacitor)), str(int(S.energy)) + ("  BROWNOUT" if g.ship.brownout < 1.0 else ""))
	ui.set_bar("heat", float(S.heat) / maxf(1.0, float(st.heat_cap)), "OVERHEAT" if g.ship.overheated else str(int(S.heat)))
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
	fb.col = Color("#ff8a4a") if blink else Color("#9be37a")
	# stranded: offer the rescue tug
	var str_on: bool = g.fuel.stranded()
	ui.strand_box.visible = str_on and not (ui.front != null and ui.front.title_active())
	if str_on:
		var fee: int = g.fuel.rescue_fee()
		ui.strand_btn.text = "Call rescue tug: " + str(fee) + " CR" + (" (on credit)" if float(S.credits) < fee else "") + ("" if g.touch else "  " + g.controls.prompt("return"))
	var wi := int(S.current)
	var p: Dictionary = g.db.planets[wi]
	var env: Dictionary = p.env
	ui.title.text = p.name.to_upper()
	ui.title_sub.text = g.db.systems[int(p.system)].name + "  •  " + str(env.get("label", "")) + "  •  " + str(int(g.rocks.clearance(wi) * 100.0)) + "% cleared"
	ui.clear_bar.value = g.rocks.clearance(wi)
	ui.clear_bar.queue_redraw()
	var h: Dictionary = g.db.hull(int(S.hull_id))
	ui.ship_name.text = str(h.name).to_upper() + "  ·  " + str(h.get("role", ""))
	ui.ship_sub.text = ("Assist" if g.settings.get("assist", true) else "Inertial") + " flight  •  " + g.ship.E("weapon").name + \
		("  •  AUTOPILOT" if g.ship.autopilot else "") + ("  •  PAUSED" if g.paused else "") + ("  •  Mastery " + str(g.progress.mastery_level()) if g.progress.mastery_level() > 0 else "")
	ui.update_alerts()
	ui.update_tracker()
	var open_hub := ui.hub_of(ui.tab) if ui.win.visible else ""
	if open_hub != ui.lit_hub:
		# theme overrides relayout the button: touch them only on a change
		ui.lit_hub = open_hub
		for k in ui.hub_btns:
			var hb: Button = ui.hub_btns[k]
			if k == open_hub:
				hb.add_theme_stylebox_override("normal", ui.theme_res.get_stylebox("hover", "Button"))
				hb.add_theme_color_override("font_color", ui.C_ACC)
			else:
				hb.remove_theme_stylebox_override("normal")
				hb.remove_theme_color_override("font_color")
	var ctl = g.controls
	var keys := "SPACE mine • RMB waypoint • R return • F unload • wheel zoom"
	if ctl.shown_device() == "pad":
		keys = ctl.fill("{mine} mine • {aim} aim and fire • {boost} boost • {unload} unload • {quick_menu} quick menu")
	elif ctl.customised("mine", "kb") or ctl.customised("waypoint", "kb") or ctl.customised("return", "kb") or ctl.customised("unload", "kb"):
		keys = "%s mine • %s waypoint • %s return • %s unload • wheel zoom" % [ctl.label("mine"), ctl.label("waypoint"), ctl.label("return"), ctl.label("unload")]
	ui.hint.text = h.name + " • " + ("ASSIST" if g.settings.get("assist", true) else "INERTIAL") + " flight " + ctl.prompt("assist") + " • " + g.ship.E("weapon").name + \
		(" • AUTOPILOT" if g.ship.autopilot else "") + (" • PAUSED " + ctl.prompt("pause") if g.paused else "") + "   |   " + keys
	ui.tut.text = g.progress.tutorial_text()
	var ti := int(S.tutorial)
	var tn: int = g.progress.TUTORIAL.size() - 1
	ui.tut_head.text = ("OBJECTIVE  %d / %d" % [ti + 1, tn]) if ti < tn else "TRAINING COMPLETE"
	ui.tut_card.visible = ui.tut.text != "" and not (ui.front != null and ui.front.title_active()) and not ui.win.visible and not (g.scenes != null and g.scenes.in_mode())
	var bn: Dictionary = g.progress.banner
	if bn.has("time"):
		ui.banner.text = bn.text
		ui.banner_sub.text = bn.sub
		var a := clampf(float(bn.time), 0.0, 1.0)
		ui.font_col(ui.banner, Color(bn.color, a))
		ui.font_col(ui.banner_sub, Color(ui.C_TEXT, a))
	else:
		ui.banner.text = ""
		ui.banner_sub.text = ""
	var bp: Control = ui.bottleneck.get_meta("panel")
	bp.visible = g.overlay
	if g.overlay:
		ui.bottleneck.text = ui.diagnose(wi)
	ui.alerts.offset_bottom = -80.0 - (bp.size.y + 8.0 if bp.visible and not g.touch else 0.0)

## Set a label's colour override only when it changes: every override call
## re-themes and relayouts the control, which was a large share of the
## browser build's frame time when done for the whole HUD every frame.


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


func apply_touch():
	var t: bool = g.touch
	ui.theme_res = ui.make_theme()
	ui.root.theme = ui.theme_res
	ui.portrait.theme = ui.theme_res
	ui.touch_ctrl.visible = t
	ui.dock.visible = not t
	ui.cmd_bar.visible = not t
	ui.alerts.visible = not t
	ui.right_col.get_child(2).visible = not t
	# on touch the credits ride in the pilot card (the right column holds
	# the touch buttons under the minimap); on desktop they get the ledger
	var into: Node = ui.hud_ship if t else ui.ledger.get_child(0)
	for i in range(2):
		var n: Control = [ui.hud_left, ui.hud_sub][i]
		if n.get_parent() != into:
			n.get_parent().remove_child(n)
			into.add_child(n)
			into.move_child(n, i)
	ui.ledger.visible = not t
	# the compact touch card keeps to credits and gauges
	ui.ship_name.visible = not t
	ui.ship_sub.visible = not t
	while ui.note_items.size() > (4 if t else 7):
		var o: Array = ui.note_items.pop_front()
		o[0].queue_free()
	# windows sit between the top HUD and the command bar on desktop
	ui.win.anchor_top = 0.1 if t else 0.0
	ui.win.anchor_bottom = 0.9 if t else 1.0
	ui.win.offset_top = 0.0 if t else 92.0
	ui.win.offset_bottom = 0.0 if t else -96.0
	ui.resize_text(ui.root)
	var ms := 112.0 if t else 176.0
	ui.minimap.custom_minimum_size = Vector2(ms, ms)
	ui.minimap.size = Vector2(ms, ms)
	ui.right_col.offset_left = -(ms + 12.0)
	ui.right_col.offset_right = -8.0
	ui.hint.visible = false
	# offsets (not position) so the layout holds whatever the root size is
	ui.tut_card.anchor_left = 0.5
	ui.tut_card.anchor_right = 0.5
	ui.tut_card.offset_left = 0
	ui.tut_card.offset_right = 0
	if t:
		ui.tut_card.anchor_top = 0.0
		ui.tut_card.anchor_bottom = 0.0
		ui.tut_card.offset_top = 64
		ui.tut_card.offset_bottom = 64
		ui.tut_card.grow_vertical = Control.GROW_DIRECTION_END
		ui.tut.add_theme_font_size_override("font_size", ui.fs(8))
	else:
		ui.tut_card.anchor_top = 1.0
		ui.tut_card.anchor_bottom = 1.0
		ui.tut_card.offset_top = -104
		ui.tut_card.offset_bottom = -104
		ui.tut_card.grow_vertical = Control.GROW_DIRECTION_BEGIN
		ui.tut.autowrap_mode = TextServer.AUTOWRAP_OFF
		ui.tut.custom_minimum_size.x = 0
		ui.tut.add_theme_font_size_override("font_size", ui.fs(16) - 2)
	ui.tut_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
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
		bp.offset_right = -8
		bp.offset_bottom = -72
		bp.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		bp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	if ui.win.visible:
		ui.refresh()

# -------------------------------------------------------------- windows
