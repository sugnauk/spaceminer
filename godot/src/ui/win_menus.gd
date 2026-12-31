extends RefCounted
## Menus: settings, the new game's home base, reset confirmation and the
## away report (achievements moved to win_codex.gd in v0.27). Split out of ui.gd, which keeps forwarders.

const UI := preload("res://src/ui/ui.gd")

var ui: UI
var g

func _init(owner_ui):
	ui = owner_ui
	g = owner_ui.g

func setting_row(name: String, desc: String, ctrl: Control) -> PanelContainer:
	var row := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.06, 0.1, 0.15, 0.55)
	st.border_color = Color(ui.Style.NEON.r, ui.Style.NEON.g, ui.Style.NEON.b, 0.18)
	st.border_width_bottom = 1
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	row.add_theme_stylebox_override("panel", st)
	row.custom_minimum_size.x = 640
	row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(ui.lbl(name, 8, ui.C_TEXT))
	if desc != "":
		v.add_child(ui.wrap_lbl(desc, 8, ui.C_DIM, 380))
	h.add_child(v)
	ctrl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ctrl)
	return row

## ON/OFF switch: a lit ice pill when on, dark glass when off.


func switch(on: bool, cb: Callable) -> Button:
	var b := ui.btn("ON" if on else "OFF", cb, false, "", 8)
	b.custom_minimum_size = Vector2(72, 24)
	b.add_theme_font_override("font", ui.ui_caps)
	if on:
		b.add_theme_stylebox_override("normal", ui.Style.button("pressed", ui.C_ACC, 6.0))
		b.add_theme_stylebox_override("hover", ui.Style.button("pressed", ui.C_ACC, 6.0))
		b.add_theme_color_override("font_color", ui.Style.INK)
		b.add_theme_color_override("font_hover_color", ui.Style.INK)
	else:
		b.add_theme_color_override("font_color", ui.C_DIM)
	return b


func slider(name: String, key: String, lo: float, hi: float, desc := "") -> Control:
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = float(g.settings.get(key, 1.0))
	s.custom_minimum_size = Vector2(200, 16)
	var pct := ui.lbl("%d%%" % int(round(s.value * 100.0)), 8, ui.C_CYAN)
	pct.custom_minimum_size.x = 44
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v):
		pct.text = "%d%%" % int(round(v * 100.0))
		g.settings[key] = v
		g.apply_settings()
		g.saver.save_settings())
	return ui.setting_row(name, desc, ui.hbox([s, pct]))


func check(name: String, key: String, tip := "", default := false) -> Control:
	var on: bool = g.settings.get(key, default)
	return ui.setting_row(name, tip, ui.switch(on, func():
		g.settings[key] = not g.settings.get(key, default)
		g.apply_settings()
		g.saver.save_settings()))


func build_settings():
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	for p in ui.SETTINGS_PAGES:
		var tb := ui.btn(p[1], func():
			ui.settings_page = p[0]
			ui.capture = "", false, "", 8)
		tb.add_theme_font_override("font", ui.ui_caps)
		var on: bool = ui.settings_page == p[0]
		tb.add_theme_stylebox_override("normal", ui.Style.tab_line(ui.C_ACC, on))
		tb.add_theme_stylebox_override("hover", ui.Style.tab_line(ui.C_ACC if on else ui.C_STEEL_LIGHT, true))
		tb.add_theme_color_override("font_color", ui.Style.INK if on else ui.C_TEXT)
		tb.add_theme_color_override("font_hover_color", ui.Style.INK if on else Color.WHITE)
		tabs.add_child(tb)
	ui.body.add_child(tabs)
	ui.body.add_child(ui.spacer(6))
	match ui.settings_page:
		"audio":
			ui.body.add_child(ui.slider("Master volume", "master", 0, 1, "Overall loudness"))
			ui.body.add_child(ui.slider("Music", "music", 0, 1, "Procedural soundtrack"))
			ui.body.add_child(ui.slider("Ambience", "ambience", 0, 1, "Station crowds, hangar machinery, life support and deep-space air"))
			ui.body.add_child(ui.slider("Sound effects", "sfx", 0, 1, "Lasers, impacts, pickups and interface"))
		"display":
			var scales := [1.0, 1.25, 1.5, 2.0]
			ui.body.add_child(ui.setting_row("Interface scale", "Size of the HUD and windows", ui.option(["1x", "1.25x", "1.5x", "2x"], maxi(0, scales.find(float(g.settings.get("ui_scale", 1.0)))), func(i):
				g.settings.ui_scale = scales[i]
				g.apply_settings()
				g.saver.save_settings()
				ui.refresh())))
			if not g.touch:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				ui.body.add_child(ui.setting_row("Fullscreen", "", ui.switch(full, func():
					g.toggle_fullscreen()
					ui.refresh.call_deferred())))
			if OS.has_feature("web") and g.render_scale:
				var rmodes := ["auto", "full", "fast"]
				var nat: float = g.render_scale.native()
				ui.body.add_child(ui.setting_row("Render resolution", "Auto drops the resolution on sharp (high-DPI) screens when frames run slow. Fast always draws one pixel per screen point." + (" This screen is %.3gx." % nat if nat > 1.01 else " This screen is standard DPI, so all three look the same."), ui.option(["Auto", "Full", "Fast"], maxi(0, rmodes.find(str(g.settings.get("render", "auto")))), func(i):
					g.settings.render = rmodes[i]
					g.saver.save_settings()
					g.render_scale.apply())))
			var amodes := ["full", "light", "off"]
			ui.body.add_child(ui.setting_row("Atmosphere", "Moving light, glow, haze and dust in the air. Light leaves out the haze and dust, for slower computers.",
				ui.option(["Full", "Light", "Off"], maxi(0, amodes.find(str(g.settings.get("air", "full")))), func(i):
				g.settings.air = amodes[i]
				g.saver.save_settings())))
			ui.body.add_child(ui.setting_row("Camera height", "Moves: the camera comes down low for boss fights, stations, big arrivals and a won fight, and goes back up when you are shot at. Always low is for flying.",
				ui.option(g.cams.NAMES, maxi(0, g.cams.MODES.find(g.cams.mode())), func(i):
				g.settings.space_cam = g.cams.MODES[i]
				g.saver.save_settings())))
			var fleets := [0, 40, 60, 80, 120]
			ui.body.add_child(ui.setting_row("Fleet battle size", "Warships in the air at once in a fleet battle. Auto is %d here; more needs a faster computer." % (g.battle.CAP_WEB if OS.has_feature("web") else g.battle.CAP),
				ui.option(["Auto", "40", "60", "80", "120"], maxi(0, fleets.find(int(g.settings.get("battle_ships", 0)))), func(i):
				g.settings.battle_ships = fleets[i]
				g.saver.save_settings())))
			var tmodes := ["auto", "on", "off"]
			ui.body.add_child(ui.setting_row("Touch controls", "Auto shows them on phones and tablets, or whenever the screen is touched", ui.option(["Auto", "Always on", "Off"], maxi(0, tmodes.find(str(g.settings.get("touch", "auto")))), func(i):
				g.settings.touch = tmodes[i]
				g.saver.save_settings()
				g.set_touch(g.detect_touch()))))
			ui.body.add_child(ui.check("On-foot minimap", "foot_map", "A small floor plan bottom right when you walk a station, ship, city or site; it points the way to a route set on the Area map", true))
		"access":
			ui.body.add_child(ui.slider("Screen shake", "shake", 0, 1, "How hard impacts and explosions shake the camera"))
			ui.body.add_child(ui.check("Flashing effects", "flash", "Turn off to remove screen flashes and fast light blinking", true))
			ui.body.add_child(ui.check("Reduced motion", "motion", "Less parallax, fewer particles, steadier rocks and no sliding interface"))
			ui.body.add_child(ui.check("Colour assistance", "colorblind", "Adds category symbols to scanned rocks so ore types never rely on colour alone"))
		"controls":
			preload("res://src/ui/win_controls.gd").build(ui, g)
		"dev":
			g.devmode.build(ui)
		"game":
			var gs = g.guided
			ui.body.add_child(ui.setting_row("Guided start", "Skip the rest of the opening (a tour of your base, an easy first job and a trip to the shops)." if gs.active() else "The guided start is finished. Start fresh runs it again in a new game.",
				ui.btn("Skip tutorial", func(): gs.skip(), not gs.active(), "End the guided start now; your base and contracts stay", 8)))
			ui.body.add_child(ui.setting_row("Start fresh", "Begin a brand new game. Your current save is backed up first, never erased. Settings are kept.", ui.btn("Start fresh…", func(): confirm_fresh(), false, "Back up this save and start a new game", 8)))
			if g.page_saver != null:
				ui.body.add_child(ui.setting_row("Copy of your save", "Keep your game as a file, or load one: after clearing the browser, or to play on another device.", ui.btn("Copy or load…", func(): g.page_saver.copies(), false, "Save your game as a file, or load one", 8)))
			ui.body.add_child(ui.spacer(8))
			ui.body.add_child(ui.header("Danger zone"))
			var rb := ui.btn("Reset progress…", func(): ui.confirm_reset(), false, "Erase your save and start a new game", 8)
			rb.add_theme_color_override("font_color", ui.C_BAD)
			ui.body.add_child(ui.setting_row("Reset progress", "Erase your save and its backups and start a brand new game. Settings are kept.", rb))

## New game: where your base is and what comes first. Every new pilot starts
## at the same place (guided_start.gd START_BASE); a base moves later, from its
## planner (home.gd relocate()).
func choose_base():
	for c in ui.modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(640, 0)
	ui.modal.add_child(v)
	v.add_child(ui.lbl("YOUR HOME BASE", 16, ui.C_ACC))
	v.add_child(ui.wrap_lbl("Your base is where everything you own lives: hangar, fleet, industry, storage and med bay. You start there on foot. Other systems have trade stations, so mining far away means hiring a hauler to carry the ore home.", 8, ui.C_TEXT, 620))
	v.add_child(ui.spacer(6))
	var o: Dictionary = g.base.OPTIONS[g.guided.START_BASE]
	var si := int(o.si)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", ui.Style.panel(ui.C_STEEL_LIGHT, 8.0))
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 2)
	card.add_child(cv)
	cv.add_child(ui.lbl(str(o.name), 10, ui.C_TEXT))
	cv.add_child(ui.lbl("%s system  ·  planet %s  ·  %s space" % [str(g.db.systems[si].name), str(g.db.planets[g.universe.station_planet(si)].name), g.universe.security_name(si)], 8, ui.C_CYAN))
	cv.add_child(ui.wrap_lbl(str(o.desc), 8, ui.C_DIM, 600))
	cv.add_child(ui.wrap_lbl("You can move your base to another system once you have earned ₢%s in all." % g.fmt(g.home.RELOCATE_AT), 8, ui.C_GOLD, 600))
	v.add_child(card)
	v.add_child(ui.spacer(4))
	v.add_child(ui.wrap_lbl("The tutorial shows you round your base, takes you on an easy first job, then to the nearest station to spend your pay.", 8, ui.C_TEXT, 620))
	v.add_child(ui.btn("Start with the tutorial", func():
		ui.modal.hide()
		g.guided.pick(g.guided.START_BASE), false, "Recommended for new pilots", 8))
	var sk := ui.btn("Skip tutorial", func():
		ui.modal.hide()
		g.guided.skip(), false, "Start playing at once", 8)
	sk.add_theme_color_override("font_color", ui.C_DIM)
	v.add_child(sk)
	ui.modal.show()

## Confirmation for wiping the save: the button has to be held for a few
## seconds, so a stray click or tap can never erase progress.


func confirm_reset():
	for c in ui.modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(420, 0)
	ui.modal.add_child(v)
	v.add_child(ui.lbl("RESET PROGRESS?", 16, ui.C_BAD))
	v.add_child(ui.wrap_lbl("This permanently erases your save, including its backups, and starts a brand new game. Credits, ships, plans, fleets, factions and colonies are all lost. Your settings and key bindings are kept.", 8, ui.C_TEXT, 400))
	v.add_child(ui.spacer(4))
	v.add_child(ui.wrap_lbl("Hold the button below for 3 seconds to confirm.", 8, ui.C_DIM, 400))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(400, 8)
	bar.modulate = ui.C_BAD
	v.add_child(bar)
	var hold := Button.new()
	hold.text = "Hold to erase save"
	hold.add_theme_font_size_override("font_size", ui.fs(8))
	hold.add_theme_color_override("font_color", ui.C_BAD)
	hold.focus_mode = Control.FOCUS_NONE
	var tw := [null]
	hold.button_down.connect(func():
		tw[0] = ui.create_tween()
		tw[0].tween_property(bar, "value", 100.0, 3.0).from(0.0)
		tw[0].tween_callback(func():
			if ui.modal.visible:
				hold.disabled = true
				hold.text = "Erasing…"
				g.reset_progress()))
	hold.button_up.connect(func():
		if tw[0] and bar.value < 100.0:
			tw[0].kill()
			bar.value = 0.0)
	v.add_child(hold)
	v.add_child(ui.btn("Cancel", func(): ui.modal.hide()))
	ui.modal.show()


## Start fresh: a new game, with the current save backed up beside it
## (save.gd backup_current) instead of erased. One confirm click.
func confirm_fresh():
	for c in ui.modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(420, 0)
	ui.modal.add_child(v)
	v.add_child(ui.lbl("START FRESH?", 16, ui.C_ACC))
	v.add_child(ui.wrap_lbl("Start a brand new game from the beginning. Your current save is backed up first as a separate file (beltbreaker.fresh-<date>.save, the newest %d are kept), so nothing is erased. Settings and key bindings are kept." % g.saver.FRESH_KEEP, 8, ui.C_TEXT, 400))
	v.add_child(ui.spacer(4))
	var oops: Label = ui.wrap_lbl("Your save couldn't be backed up, so nothing was reset. Check that the disk isn't full, then try again.", 8, ui.C_BAD, 400)
	oops.visible = false
	v.add_child(oops)
	var go := ui.btn("Back up and start fresh", func(): pass, false, "", 8)
	var bad := func():
		if is_instance_valid(go):
			oops.visible = true
			go.disabled = false
			go.text = "Back up and start fresh"
	go.pressed.connect(func():
		go.disabled = true
		go.text = "Starting…"
		if not g.saver.start_fresh(bad):
			bad.call())
	v.add_child(go)
	v.add_child(ui.btn("Cancel", func(): ui.modal.hide()))
	ui.modal.show()

## A save picked to be loaded (page_saver.gd): what is in it, and what you
## would leave for it.
func confirm_load(from: String):
	for c in ui.modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(420, 0)
	ui.modal.add_child(v)
	var why: String = g.saver.look(from)
	v.add_child(ui.lbl("LOAD THIS SAVE?" if why == "" else "CAN'T LOAD THIS", 16, ui.C_ACC if why == "" else ui.C_BAD))
	if why != "":
		v.add_child(ui.wrap_lbl(why + " Your game has not been changed.", 8, ui.C_TEXT, 400))
		v.add_child(ui.btn("Close", func(): ui.modal.hide()))
		ui.modal.show()
		return
	v.add_child(ui.wrap_lbl(g.saver.about(g.saver.read(from)), 8, ui.C_GOLD, 400))
	var now: String = g.saver.about(g.saver.read(g.saver.here()))
	if now != "":
		v.add_child(ui.spacer(4))
		v.add_child(ui.wrap_lbl("It takes the place of the game you have now, which is backed up first. You can go back to it from the same page in Settings:", 8, ui.C_TEXT, 400))
		v.add_child(ui.wrap_lbl(now, 8, ui.C_DIM, 400))
	v.add_child(ui.spacer(4))
	var oops: Label = ui.wrap_lbl("It couldn't be stored, so nothing was changed. Free up some space on this device, then try again.", 8, ui.C_BAD, 400)
	oops.visible = false
	v.add_child(oops)
	var go := ui.btn("Load it", func(): pass, false, "", 8)
	var no := ui.btn("Cancel", func(): ui.modal.hide())
	go.pressed.connect(func():
		go.disabled = true
		no.disabled = true
		go.text = "Loading…"
		g.page_saver.load_copy(from, func():
			if is_instance_valid(go):
				oops.visible = true
				go.disabled = false
				no.disabled = false
				go.text = "Load it"))
	v.add_child(go)
	v.add_child(no)
	ui.modal.show()
