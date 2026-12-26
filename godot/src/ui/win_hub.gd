extends CanvasLayer
## The Wristlink hub (v0.28, issue #98): one full-screen shell for every
## information screen, in space and on foot. It replaces the command window
## (8 hubs, 20 tabs), the command bar and the on-foot Wristlink board, map
## and records overlays. Left rail of 7 apps, sub-tabs along the top, the
## page on the right; on touch the rail becomes a bottom bar of five apps
## plus "More". In the pilot seat it wears its "ship console" skin.
##
## The page builders are today's (ui.gd forwards, win_*.gd, ui_career.gd,
## win_codex.gd) plus the new ones in hub_apps.gd and app_contracts.gd; the
## route table (routes.gd) says which page belongs to which app. ui.gd keeps
## its public face: ui.win (this shell's frame), ui.body, ui.tab, ui.open(),
## ui.toggle(), ui.close(), ui.refresh().
##
## Inputs: Tab / pad View(Back) opens and closes it (wristlink action), 1-0
## jump to an app, Q / E step through the tabs (and on into the next app),
## pad LB/RB switch app and LT/RT switch tab, B or Esc closes. It sits on
## its own canvas layer above the on-foot scenes, so it works everywhere.

const Style := preload("res://src/ui/ui_style.gd")
const Kit := preload("res://src/ui/ui_kit.gd")
const Routes := preload("res://src/ui/routes.gd")

## Touch bottom bar: these five, then "More" for the rest (proposal 5.3).
const TOUCH_MAIN := ["home", "contracts", "map", "inventory", "ship"]
const SET_CARD := "ui_v192_card"      # settings: the "controls changed" card was seen (controls audit scheme)
const DIGITS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]

var ui
var g
var root: Control
var app := "home"                  # app shown
var last_page := {}                # app -> page last opened in it (focus memory)
var rail: PanelContainer
var rail_btns := {}                # app id -> Button
var bar: VBoxContainer             # touch bottom bar
var bar_btns := {}                 # app id -> Button (touch)
var more_row: HBoxContainer
var more_btn: Button
var tabs: HFlowContainer
var footer: HBoxContainer
var badge_name: Label
var badge_sub: Label
var badge_icon: TextureRect
var trig := {}                     # pad trigger axis -> held
var card_t := 0.0

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g
	layer = 68          # above the on-foot scenes (60) and their HUDs
	name = "WristlinkHub"
	process_mode = Node.PROCESS_MODE_ALWAYS

## Build the shell into ui (called from ui.build_window). The layer is added
## to the game next to the UI layer: a child layer would hide with the HUD.
func build():
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = ui.theme_res
	add_child(root)
	var win := PanelContainer.new()
	win.add_theme_stylebox_override("panel", Kit.sheet(true, Color(0, 0, 0, 0), 12.0))
	win.mouse_filter = Control.MOUSE_FILTER_STOP
	ui.win = win
	root.add_child(win)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	win.add_child(v)
	# header: device badge, app title, credits, close
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	badge_icon = Style.icon_rect("records", 2, Style.CYAN)
	badge_icon.texture = Kit.icon_tex("jobs", Style.CYAN, 2)
	top.add_child(badge_icon)
	badge_name = Kit.text(ui, "label", "Wristlink", Style.CYAN)
	badge_sub = ui.lbl("", 8, Style.DIM)
	var bv: VBoxContainer = ui.vbox([badge_name, badge_sub])
	bv.add_theme_constant_override("separation", 0)
	bv.custom_minimum_size.x = 150
	top.add_child(bv)
	ui.win_title = ui.title_lbl("", 32, Color.WHITE)
	ui.win_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(ui.win_title)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	ui.win_credits = ui.title_lbl("", 16, Color.WHITE)
	ui.win_credits.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(ui.win_credits)
	var xb: Button = ui.btn("X", func(): ui.close(), false, "Close [Esc / B]", 16)
	xb.custom_minimum_size = Vector2(36, 32)
	top.add_child(xb)
	# middle: app rail | tabs over the page
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 10)
	v.add_child(mid)
	rail = PanelContainer.new()
	rail.add_theme_stylebox_override("panel", Kit.rail_line())
	mid.add_child(rail)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 5)
	rail.add_child(rv)
	for i in range(Routes.APPS.size()):
		var a: Array = Routes.APPS[i]
		var id: String = a[0]
		var b := _app_button(a, i)
		b.custom_minimum_size = Vector2(176, 0)
		rail_btns[id] = b
		rv.add_child(b)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	mid.add_child(right)
	tabs = HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 6)
	right.add_child(tabs)
	for p in Routes.pages() + Routes.PAUSE_PAGES:
		var page: String = p
		var tb: Button = ui.btn(Routes.page_label(page) if page != "settings" else "Settings", func(): ui.open(page), false, "", 8)
		tb.add_theme_font_override("font", ui.ui_caps)
		ui.tab_btns[page] = tb
		tabs.add_child(tb)
	ui.scroll = ScrollContainer.new()
	ui.scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ui.scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	ui.scroll.follow_focus = true    # a pad's focus scrolls into view
	right.add_child(ui.scroll)
	ui.body = VBoxContainer.new()
	ui.body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ui.scroll.add_child(ui.body)
	# touch: bottom bar of five apps plus More (the rest on a second row)
	bar = VBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	v.add_child(bar)
	more_row = HBoxContainer.new()
	more_row.add_theme_constant_override("separation", 4)
	more_row.hide()
	bar.add_child(more_row)
	var main_row := HBoxContainer.new()
	main_row.add_theme_constant_override("separation", 4)
	bar.add_child(main_row)
	for i in range(Routes.APPS.size()):
		var a: Array = Routes.APPS[i]
		var tb := _app_button(a, i, true)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar_btns[a[0]] = tb
		(main_row if TOUCH_MAIN.has(a[0]) else more_row).add_child(tb)
	more_btn = ui.btn("MORE", func(): more_row.visible = not more_row.visible, false, "The other five apps", 8)
	more_btn.icon = Style.icon("menu", Style.ACCENT, 2)
	more_btn.add_theme_font_override("font", ui.ui_caps)
	more_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	more_btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	more_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	more_btn.custom_minimum_size = Vector2(Kit.TOUCH_MIN * 1.6, Kit.TOUCH_MIN + 12.0)
	main_row.add_child(more_btn)
	# footer: the controls, as live prompt chips
	footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	v.add_child(footer)
	win.hide()
	layout()

## One app button: icon, name, and its number key on desktop.
func _app_button(a: Array, i: int, touch := false) -> Button:
	var id: String = a[0]
	var b: Button = ui.btn(str(a[1]).to_upper(), func(): open_app(id), false,
		"%s  [%s]" % [a[1], str((i + 1) % 10)], 8)
	b.icon = Kit.icon_tex(str(a[2]), Style.ACCENT, 2)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER if touch else HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", ui.ui_caps)
	if touch:
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size = Vector2(Kit.TOUCH_MIN * 1.6, Kit.TOUCH_MIN + 12.0)
	else:
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(st, Kit.rail_button("hover" if st == "hover" else "normal"))
		b.add_theme_color_override("font_color", Style.TEXT)
	b.set_meta("app", id)
	return b

## Desktop or touch layout, and the frame's size on screen.
func layout():
	if ui.win == null:
		return
	var t: bool = g.touch
	var w: Control = ui.win
	w.set_anchors_preset(Control.PRESET_FULL_RECT)
	w.anchor_left = 0.0 if t else 0.03
	w.anchor_right = 1.0 if t else 0.97
	w.anchor_top = 0.0 if t else 0.05
	w.anchor_bottom = 1.0 if t else 0.95
	var m := 6.0 if t else 0.0
	w.offset_left = m
	w.offset_right = -m
	w.offset_top = m
	w.offset_bottom = -m
	rail.visible = not t
	bar.visible = t
	footer.visible = not t
	for k in ui.tab_btns:
		(ui.tab_btns[k] as Button).custom_minimum_size.y = Kit.TOUCH_MIN if t else 0.0
	if root != null:
		root.theme = ui.theme_res
		ui.resize_text(root)

func _ready():
	fit(ui.ui_scale)
	get_viewport().size_changed.connect(func(): fit(ui.ui_scale))

func fit(s: float):
	if root == null:
		return
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.scale = Vector2.ONE * s
	root.size = get_viewport().get_visible_rect().size / s if is_inside_tree() else Vector2(1280, 720) / s

# ------------------------------------------------------------- navigation

## Turn any id (page, app, feature, old window id, hotkey action) into the
## page to show: "" when there is nothing to open.
func target(t: String) -> String:
	if t.begins_with("@app:"):
		var id := t.substr(5)
		var adef: Array = Routes.app_def(id)
		var was := str(last_page.get(id, adef[3][0][0])) if not adef.is_empty() else ""
		return was if g.opening.page_lock(was) == "" or not g.opening.app_open(id) else g.opening.first_page(id)
	var r: String = Routes.resolve(t)
	if not Routes.app_def(t).is_empty() and Routes.app_of(t) == "":
		r = str(last_page.get(t, r))     # an app by name: where you left it
	match r:
		"@last":
			r = str(ui.last_tab) if Routes.app_of(str(ui.last_tab)) != "" else "home"
		"@map":
			r = map_page()
	return r

## M opens the map at its most useful level: Local in flight; on foot the
## floor plan of where you are (v0.55 Area), or the system you're in.
func map_page() -> String:
	if g.controls.on_foot():
		return "area" if g.get("area_map") != null and g.area_map.available() else "system"
	return "local"

## Open an app where you left it (its first page the first time).
func open_app(id: String):
	ui.open("@app:" + id)

## Called by ui.open once the page is known: remember it and light the rail.
func shown(page: String):
	var a := Routes.app_of(page)
	if a != "":
		app = a
		last_page[a] = page
		ui.last_tab = page
	more_row.visible = more_row.visible and g.touch

## Before a rebuild: title, badge, tab strip and lit app.
func dress(page: String):
	var a := Routes.app_of(page)
	var console: bool = not g.controls.on_foot()
	badge_name.text = ("SHIP CONSOLE" if console else "WRISTLINK")
	badge_sub.text = (str(g.db.hull(int(g.S.hull_id)).name) + "  ·  pilot seat") if console and not g.S.is_empty() else "On your wrist"
	var adef := Routes.app_def(a)
	ui.win_title.text = (str(adef[1]).to_upper() if not adef.is_empty() else Routes.page_label(page).to_upper() if page != "settings" else "SETTINGS")
	var hub_page := a != ""
	rail.visible = hub_page and not g.touch
	bar.visible = hub_page and g.touch
	for k in ui.tab_btns:
		var tb: Button = ui.tab_btns[k]
		tb.visible = hub_page and Routes.app_of(k) == a and g.opening.page_lock(k) == ""
		var on: bool = k == page
		if not tb.has_meta("on") or tb.get_meta("on") != on:
			tb.set_meta("on", on)
			tb.add_theme_stylebox_override("normal", Style.tab_line(Style.ACCENT, on))
			tb.add_theme_stylebox_override("hover", Style.tab_line(Style.ACCENT if on else Style.STEEL_LIGHT, true))
			tb.add_theme_color_override("font_color", Style.INK if on else Style.TEXT)
			tb.add_theme_color_override("font_hover_color", Style.INK if on else Color.WHITE)
	for id in rail_btns:
		rail_btns[id].visible = g.opening.app_open(id)
		bar_btns[id].visible = g.opening.app_open(id)
		var lit: bool = id == a
		var rb: Button = rail_btns[id]
		if not rb.has_meta("lit") or rb.get_meta("lit") != lit:
			rb.set_meta("lit", lit)
			rb.add_theme_stylebox_override("normal", Kit.rail_button("lit" if lit else "normal"))
			rb.add_theme_stylebox_override("hover", Kit.rail_button("lit" if lit else "hover"))
			rb.add_theme_color_override("font_hover_color", Style.INK if lit else Color.WHITE)
			rb.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
			rb.add_theme_color_override("font_color", Style.INK if lit else Style.TEXT)
		var tb2: Button = bar_btns[id]
		if not tb2.has_meta("lit") or tb2.get_meta("lit") != lit:
			tb2.set_meta("lit", lit)
			tb2.add_theme_color_override("font_color", Style.CYAN if lit else Style.TEXT)
	_badge_counts()
	_footer(hub_page)

## Live count on the Contracts button (active jobs), like the mockup's "3".
func _badge_counts():
	var n := 0
	if g.get("contracts_app") != null:
		n = g.contracts_app.active_count()
	var b: Button = rail_btns.get("contracts")
	if b != null:
		b.text = "CONTRACTS" + ("  %d" % n if n > 0 else "")

func _footer(hub_page: bool):
	for c in footer.get_children():
		footer.remove_child(c)
		c.queue_free()
	var pad: bool = g.controls.shown_device() == "pad"
	if hub_page:
		if pad:
			footer.add_child(Kit.prompt_chip(g, "LB RB", "Switch app"))
			footer.add_child(Kit.prompt_chip(g, "LT RT", "Switch tab"))
		else:
			footer.add_child(Kit.prompt_chip(g, "Q E", "Switch tab"))
			footer.add_child(Kit.prompt_chip(g, "1-0", "Jump to app"))
		footer.add_child(Kit.prompt_chip(g, "wristlink", "Wristlink"))
	footer.add_child(Kit.prompt_chip(g, "B" if pad else "Esc", "Close"))

## Step through the tabs. spill: past the last tab go on into the next app
## (keyboard Q / E); without it, wrap inside the app (pad triggers).
func cycle_page(step: int, spill := true):
	var page := str(ui.tab)
	var a := Routes.app_of(page)
	if a == "":
		return
	var list: Array = []
	for s in Routes.app_def(a)[3]:
		if g.opening.page_lock(s[0]) == "":
			list.append(s[0])
	var i := list.find(page) + step
	if i >= 0 and i < list.size():
		ui.open(list[i])
	elif not spill:
		ui.open(list[posmod(i, list.size())])
	else:
		var subs: Array = Routes.APPS[next_app(Routes.app_index(a), 1 if step > 0 else -1)][3].filter(func(s): return g.opening.page_lock(s[0]) == "")
		ui.open(subs[0][0] if step > 0 else subs[-1][0])

func cycle_app(step: int):
	var ai := Routes.app_index(app)
	if Routes.app_of(str(ui.tab)) == "":
		ai = -1 if step > 0 else 0
	open_app(Routes.APPS[next_app(ai, step)][0])

## The next app along that has a page open (opening.gd).
func next_app(ai: int, step: int) -> int:
	for i in range(Routes.APPS.size()):
		ai = posmod(ai + step, Routes.APPS.size())
		if g.opening.app_open(Routes.APPS[ai][0]):
			break
	return ai

## Keys while the hub is open: 1-7 jump to an app, Q / E step the tabs.
## Pad triggers switch tab (the bumpers are handled in controls.gd).
func _input(e: InputEvent):
	if ui == null or ui.win == null or not ui.win.visible or str(ui.capture) != "":
		return
	if e is InputEventJoypadMotion and (e.axis == JOY_AXIS_TRIGGER_LEFT or e.axis == JOY_AXIS_TRIGGER_RIGHT):
		var down: bool = e.axis_value > 0.6
		if down and not trig.get(e.axis, false) and g.controls.active_surface() == ui.win:
			cycle_page(1 if e.axis == JOY_AXIS_TRIGGER_RIGHT else -1, false)
			get_viewport().set_input_as_handled()
		if down or e.axis_value < 0.3:
			trig[e.axis] = down
		return
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	var fo := get_viewport().gui_get_focus_owner()
	if fo is LineEdit or fo is TextEdit:
		return
	if g.controls.hit(e, "menu"):
		# Esc closes the hub (or its card) before a kiosk or scene behind it
		ui.escape()
		get_viewport().set_input_as_handled()
		return
	if ui.modal.visible:
		return
	var k: int = e.physical_keycode if e.physical_keycode != 0 else e.keycode
	var di := DIGITS.find(k)
	if di >= 0 and di < Routes.APPS.size():
		open_app(Routes.APPS[di][0])
		get_viewport().set_input_as_handled()
	elif k == KEY_Q or k == KEY_E:
		cycle_page(-1 if k == KEY_Q else 1)
		get_viewport().set_input_as_handled()
	elif g.controls.on_foot() and g.controls.hit(e, "interact"):
		# the scene behind doesn't get its use key while the hub is up
		get_viewport().set_input_as_handled()

# ------------------------------------------------------ controls changed

## One-time card for players who knew the old keys (proposal 8): shown once
## the game is running, then never again (kept in the settings file).
func _process(dt: float):
	card_t += dt
	if card_t < 1.0:
		return
	card_t = 0.0
	if ui == null or g.S.is_empty() or g.smoke or g.settings.get(SET_CARD, false):
		return
	if (ui.front != null and ui.front.title_active()) or ui.blocking() or ui.win.visible or (g.get("loading") != null and is_instance_valid(g.loading)):
		return
	if float(g.S.get("play_time", 0.0)) < 120.0:
		# a new pilot learns the new keys from the start: no card needed
		mark_card_seen()
		return
	show_controls_card()

func mark_card_seen():
	g.settings[SET_CARD] = true
	if g.saver != null and not g.smoke:
		g.saver.save_settings()

func show_controls_card():
	var c = g.controls
	var lines := [
		"Launch: in the pilot seat, hold %s (thrust). Space now only fires and mines in flight." % c.prompt("move_up", "kb"),
		"On foot: %s throws a grenade, %s takes a health shot, %s / %s change gun and the mouse wheel zooms everywhere. Left mouse fires." % [c.prompt("grenade", "kb"), c.prompt("medpen", "kb"), c.prompt("gun_prev", "kb"), c.prompt("gun_next", "kb")],
		"Gamepad: %s sets a course to your tracked mission, hold %s to cruise, %s pings the scanner; zoom is on the pilot console." % [c.prompt("nav", "pad"), c.prompt("cruise", "pad"), c.prompt("ping", "pad")],
		"The prompt line at the bottom left now shows the keys for what you're doing: fighting, travelling or mining.",
		"Change any key in Settings > Controls.",
	]
	for ch in ui.modal.get_children():
		ch.queue_free()
	ui.modal.add_child(Kit.card(ui, "report", "Controls changed", lines, [
		["Controls", func():
			mark_card_seen()
			ui.modal.hide()
			ui.settings_page = "controls"
			ui.open("settings")],
		["Got it", func():
			mark_card_seen()
			ui.modal.hide()],
	]))
	ui.modal.show()
	mark_card_seen()
