extends RefCounted
## Menus: settings, home base choice, reset confirmation, achievements,
## racing and the away report. Split out of ui.gd, which keeps forwarders.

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

## ON/OFF switch: a lit accent pill when on, a dark steel one when off.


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
	tabs.add_theme_constant_override("separation", 2)
	for p in ui.SETTINGS_PAGES:
		var tb := ui.btn(p[1], func():
			ui.settings_page = p[0]
			ui.capture = "", false, "", 8)
		tb.add_theme_font_override("font", ui.ui_caps)
		var on: bool = ui.settings_page == p[0]
		tb.add_theme_stylebox_override("normal", ui.Style.tab_line(ui.C_ACC, on))
		tb.add_theme_stylebox_override("hover", ui.Style.tab_line(ui.C_ACC if on else ui.C_STEEL_LIGHT, true))
		tb.add_theme_color_override("font_color", Color.WHITE if on else ui.C_DIM)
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
			var tmodes := ["auto", "on", "off"]
			ui.body.add_child(ui.setting_row("Touch controls", "Auto shows them on phones and tablets, or whenever the screen is touched", ui.option(["Auto", "Always on", "Off"], maxi(0, tmodes.find(str(g.settings.get("touch", "auto")))), func(i):
				g.settings.touch = tmodes[i]
				g.saver.save_settings()
				g.set_touch(g.detect_touch()))))
		"access":
			ui.body.add_child(ui.slider("Screen shake", "shake", 0, 1, "How hard impacts and explosions shake the camera"))
			ui.body.add_child(ui.check("Flashing effects", "flash", "Turn off to remove screen flashes and fast light blinking", true))
			ui.body.add_child(ui.check("Reduced motion", "motion", "Less parallax, fewer particles, steadier rocks and no sliding interface"))
			ui.body.add_child(ui.check("Colour assistance", "colorblind", "Adds category symbols to scanned rocks so ore types never rely on colour alone"))
		"controls":
			ui.body.add_child(ui.check("Flight assist", "assist", "Arcade handling (on) or full inertia (off). V toggles it in flight.", true))
			ui.body.add_child(ui.wrap_lbl("Click a key, then press the new key. Esc cancels.", 8, ui.C_DIM, 640))
			ui.body.add_child(ui.spacer(2))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 24)
			grid.add_theme_constant_override("v_separation", 2)
			for a in g.ACTIONS:
				var ev: Array = InputMap.action_get_events(a)
				var key_name := "—"
				if not ev.is_empty() and ev[0] is InputEventKey:
					key_name = OS.get_keycode_string(ev[0].physical_keycode)
				var b := ui.btn("Press a key…" if ui.capture == a else key_name, func(): ui.capture = a, false, "", 8)
				b.custom_minimum_size.x = 110
				if ui.capture == a:
					b.add_theme_color_override("font_color", ui.C_ACC)
				var l := ui.lbl(g.ACTION_NAMES[a], 8)
				l.custom_minimum_size.x = 210
				grid.add_child(ui.hbox([l, b]))
			ui.body.add_child(grid)
		"game":
			var gs = g.guided
			ui.body.add_child(ui.setting_row("Guided start", "Skip the rest of the opening (base, walking, flying, docking and the first combat contract)." if gs.active() else "The guided start is finished. Start fresh runs it again in a new game.",
				ui.btn("Skip tutorial", func(): gs.skip(), not gs.active(), "End the guided start now; your base and contracts stay", 8)))
			ui.body.add_child(ui.setting_row("Start fresh", "Begin a brand new game. Your current save is backed up first, never erased. Settings are kept.", ui.btn("Start fresh…", func(): confirm_fresh(), false, "Back up this save and start a new game", 8)))
			ui.body.add_child(ui.spacer(8))
			ui.body.add_child(ui.header("Danger zone"))
			var rb := ui.btn("Reset progress…", func(): ui.confirm_reset(), false, "Erase your save and start a new game", 8)
			rb.add_theme_color_override("font_color", ui.C_BAD)
			ui.body.add_child(ui.setting_row("Reset progress", "Erase your save and its backups and start a brand new game. Settings are kept.", rb))

## New game: pick where your base goes. Everything you own lives there.
## Each choice shows where it is and what it is like to live there; the
## guided start (src/progression/guided_start.gd) runs from here unless the
## switch is off or you skip it.
var guided_pick := true

func choose_base():
	for c in ui.modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(520, 0)
	ui.modal.add_child(v)
	v.add_child(ui.lbl("CHOOSE YOUR HOME BASE", 16, ui.C_ACC))
	v.add_child(ui.wrap_lbl("Your base is where everything you own lives: hangar, fleet, industry, storage and med bay. You start there on foot. Other systems have trade stations, so mining far away means hiring a hauler to carry the ore home.", 8, ui.C_TEXT, 500))
	v.add_child(ui.spacer(6))
	for i in range(g.base.OPTIONS.size()):
		var o: Dictionary = g.base.OPTIONS[i]
		var si := int(o.si)
		var sysname: String = str(g.db.systems[si].name)
		var wi := int(g.db.systems[si].first)
		var sec: String = g.universe.security(si)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ui.Style.panel(ui.C_STEEL_LIGHT, 8.0))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 2)
		card.add_child(cv)
		cv.add_child(ui.lbl(str(o.name), 10, ui.C_TEXT))
		cv.add_child(ui.lbl("%s system  ·  planet %s  ·  %s space" % [sysname, str(g.db.planets[wi].name), g.universe.security_name(si)], 8, ui.C_CYAN))
		cv.add_child(ui.wrap_lbl(str(o.tag) + ". " + str(o.desc), 8, ui.C_DIM, 480))
		cv.add_child(ui.lbl("Hauler hire %s CR  ·  raid risk %d%%" % [g.fmt(float(g.base.RENT.get(sec, 1000.0))), int(100.0 * float(g.base.RAID_CHANCE.get(sec, 0.35)))], 8, ui.C_GOLD))
		var idx := i
		cv.add_child(ui.btn("Set up base here" + ("  (default)" if i == g.guided.DEFAULT_BASE else ""), func():
			ui.modal.hide()
			g.guided.pick(idx, guided_pick), false, "", 8))
		v.add_child(card)
	v.add_child(ui.spacer(4))
	v.add_child(ui.setting_row("Guided start", "Walk to your ship, launch, learn to fly and fight your first contract. Recommended for new pilots.", ui.switch(guided_pick, func():
		guided_pick = not guided_pick
		choose_base())))
	var sk := ui.btn("Skip tutorial (base at %s)" % str(g.base.OPTIONS[g.guided.DEFAULT_BASE].name), func():
		ui.modal.hide()
		g.guided.skip(), false, "Start playing at once with the default base", 8)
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
	v.add_child(ui.wrap_lbl("This permanently erases your save, including its backups, and starts a brand new game. Credits, ships, research, fleets, factions and colonies are all lost. Your settings and key bindings are kept.", 8, ui.C_TEXT, 400))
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
	var go := ui.btn("Back up and start fresh", func(): pass, false, "", 8)
	go.pressed.connect(func():
		go.disabled = true
		go.text = "Starting…"
		g.saver.start_fresh())
	v.add_child(go)
	v.add_child(ui.btn("Cancel", func(): ui.modal.hide()))
	ui.modal.show()


func build_achievements():
	var n := 0
	var all: Array = g.db.data.ACHIEVEMENTS
	for a in all:
		if g.S.achievements.get(a.key, false):
			n += 1
	var head := ui.hbox([ui.lbl("%d / %d" % [n, all.size()], 16, ui.C_GOLD), ui.lbl("  UNLOCKED", 8, ui.C_DIM)])
	ui.body.add_child(head)
	var pb := ui.bar(640, 6, ui.C_GOLD)
	pb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pb.value = float(n) / maxf(1.0, all.size())
	ui.body.add_child(pb)
	ui.body.add_child(ui.spacer(6))
	var grid := GridContainer.new()
	grid.columns = 2 if g.touch else (4 if ui.root.size.x > 1340 else 3)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	ui.body.add_child(grid)
	# unlocked first, then the rest in content order
	var order: Array = all.filter(func(a): return g.S.achievements.get(a.key, false)) + all.filter(func(a): return not g.S.achievements.get(a.key, false))
	for a in order:
		var on: bool = g.S.achievements.get(a.key, false)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ui.Style.panel(ui.C_GOLD if on else Color(0, 0, 0, 0), 10.0, Color(ui.C_GOLD, 0.9) if on else Color(ui.C_STEEL_LIGHT, 0.6)))
		card.custom_minimum_size = Vector2(300, 62)
		var badge := ui.lbl("★" if on else "◇", 32, ui.C_GOLD if on else Color(ui.C_STEEL_LIGHT, 0.9))
		badge.custom_minimum_size.x = 40
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var nm := ui.lbl(str(a.name).to_upper(), 8, Color.WHITE if on else ui.C_DIM)
		nm.add_theme_font_override("font", ui.ui_caps)
		var info := ui.vbox([nm, ui.wrap_lbl(str(a.desc), 8, ui.C_TEXT if on else Color(ui.C_DIM, 0.8), 230)])
		info.add_theme_constant_override("separation", 1)
		var h := ui.hbox([badge, info])
		h.add_theme_constant_override("separation", 8)
		card.add_child(h)
		grid.add_child(card)

## Drone racing: buy racing drones and launch into the circuit for prize money.


func build_racing():
	var RS = preload("res://src/racing/race_sim.gd")
	var c: Dictionary = RS.career(g.S)
	var R: Dictionary = RS.money(g.S)
	ui.body.add_child(ui.wrap_lbl("Station racing event: you take the controls of a small, nimble remote racing drone through hoops around the rocks of the " + RS.COURSE_NAME + ", against three faction rivals, for prize money. Crash it and the drone is gone, but nobody gets hurt. Your mines, fleets and factories keep working while you race.", 8, ui.C_DIM, 640))
	ui.body.add_child(ui.spacer(6))
	ui.body.add_child(ui.header(RS.COURSE_NAME.to_upper() + "  //  %d LAPS" % RS.LAPS))
	ui.body.add_child(ui.lbl("Entry fee " + g.fmt(R.fee) + " CR   •   Prizes  1st " + g.fmt(R.prizes[0]) + "  2nd " + g.fmt(R.prizes[1]) + "  3rd " + g.fmt(R.prizes[2]) + " CR", 8, ui.C_GOLD))
	ui.body.add_child(ui.lbl("Stakes grow with your corporation's earnings: currently x%.1f of the rookie purse" % float(R.k), 8, ui.C_DIM))
	ui.body.add_child(ui.lbl("Missed hoop: +%.1f s   •   Hoops refill boost   •   Three hard impacts destroy the drone" % RS.MISS_PENALTY, 8, ui.C_DIM))
	ui.body.add_child(ui.spacer(6))
	ui.body.add_child(ui.lbl("Racing drones in your hangar: %d" % int(c.drones), 16, ui.C_TEXT if int(c.drones) > 0 else ui.C_BAD))
	var can_buy: bool = float(g.S.credits) >= float(R.drone)
	var buy := func():
		if RS.buy_drone(g.S):
			g.notify("Racing drone delivered to the paddock", ui.C_GOOD)
		ui.refresh()
	var launch := func():
		var why: String = preload("res://src/racing/race_entry.gd").start(g)
		if why != "":
			g.notify(why, ui.C_BAD)
	ui.body.add_child(ui.hbox([
		ui.btn("Buy racing drone  (" + g.fmt(R.drone) + " CR)", buy, not can_buy, "A racing drone. If it crashes, it's lost."),
		ui.btn("Launch into a race", launch, RS.entry_lock(g.S) != "", RS.entry_lock(g.S)),
	]))
	var lock: String = RS.entry_lock(g.S)
	if lock != "":
		ui.body.add_child(ui.lbl(lock, 8, ui.C_BAD))
	ui.body.add_child(ui.spacer(8))
	ui.body.add_child(ui.header("CAREER"))
	var best := "-" if float(c.best) <= 0.0 else "%d:%05.2f" % [int(c.best) / 60, fmod(float(c.best), 60.0)]
	var best_lap := "-" if float(c.best_lap) <= 0.0 else "%d:%05.2f" % [int(c.best_lap) / 60, fmod(float(c.best_lap), 60.0)]
	ui.body.add_child(ui.lbl("Races %d   •   Wins %d   •   Podiums %d   •   Drones lost %d" % [int(c.races), int(c.wins), int(c.podiums), int(c.lost)], 8))
	ui.body.add_child(ui.lbl("Best race " + best + "   •   Best lap " + best_lap + "   •   Prize money " + g.fmt(float(c.prizes)) + " CR   •   Spent " + g.fmt(float(c.spent)) + " CR", 8, ui.C_DIM))

## "While you were away": a report card with headline stat tiles, then the
## details (ores, belts, raids, trade, galaxy news).


func show_offline(rep: Dictionary):
	for c in ui.modal.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(560, 0)
	v.add_theme_constant_override("separation", 6)
	ui.modal.add_child(v)
	var secs := int(rep.seconds)
	var plate := ui.title_lbl("WHILE YOU WERE AWAY", 16, ui.Style.INK)
	plate.add_theme_stylebox_override("normal", ui.Style.title_plate(ui.C_ACC))
	plate.add_theme_color_override("font_shadow_color", Color(1, 1, 1, 0))
	plate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(plate)
	v.add_child(ui.lbl("%dh %02dm of autonomous operation%s  •  %s" % [secs / 3600, secs / 60 % 60, " (capped at 8h)" if rep.capped else "", g.version_label()], 8, ui.C_DIM))
	var total := 0
	for i in rep.extracted:
		total += int(rep.extracted[i])
	var tiles := [["CREDITS", g.fmt(float(rep.credits)) + " CR", ui.C_GOLD], ["ORE MINED", g.fmt(float(total)), ui.C_ACC],
		["BATCHES", str(int(rep.processed)), ui.C_CYAN], ["RESEARCH", str(int(rep.rp)) + " RP", ui.C_GOOD]]
	if float(rep.get("colony", 0.0)) > 0.0:
		tiles.append(["COLONY TAX", g.fmt(float(rep.colony)) + " CR", ui.C_GOLD])
	var trd: Dictionary = rep.get("trade", {})
	if int(trd.get("trips", 0)) > 0:
		tiles.append(["TRADE", g.fmt(float(trd.credits)) + " CR", ui.C_GOLD])
	var grid := GridContainer.new()
	grid.columns = 4 if tiles.size() == 4 else mini(tiles.size(), 3)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for t in tiles:
		var tile := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.04, 0.07, 0.11, 0.9)
		st.border_color = Color(t[2], 0.7)
		st.border_width_top = 2
		st.content_margin_left = 10
		st.content_margin_right = 10
		st.content_margin_top = 5
		st.content_margin_bottom = 6
		tile.add_theme_stylebox_override("panel", st)
		tile.custom_minimum_size.x = 134 if tiles.size() == 4 else 180
		var k := ui.lbl(t[0], 8, ui.C_DIM)
		k.add_theme_font_override("font", ui.ui_caps)
		var val := ui.lbl(t[1], 16, t[2])
		tile.add_child(ui.vbox([k, val]))
		grid.add_child(tile)
	v.add_child(grid)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 3)
	var parts: Array = []
	for i in rep.extracted:
		parts.append(str(rep.extracted[i]) + " " + g.db.res(int(i)).name)
	if not parts.is_empty():
		details.add_child(ui.wrap_lbl("Ore: " + ", ".join(parts), 8, ui.C_TEXT, 540))
	if not rep.cleared.is_empty():
		details.add_child(ui.wrap_lbl("Belts cleared: " + ", ".join(rep.cleared), 8, ui.C_GOOD, 540))
	var mil: Dictionary = rep.get("military", {})
	if int(mil.get("raids", 0)) > 0:
		details.add_child(ui.wrap_lbl("Raids: %d, %d repelled. Ore lost: %s CR (no ships or territory are lost while away)" % [int(mil.raids), int(mil.repelled), g.fmt(float(mil.lost))], 8, ui.C_BAD if float(mil.lost) > 0.0 else ui.C_GOOD, 540))
	if int(trd.get("trips", 0)) > 0:
		var gp: Array = []
		for f in trd.goods:
			if int(trd.goods[f]) > 0:
				gp.append("%d %s" % [int(trd.goods[f]), g.ftech.GOODS[f].name])
		details.add_child(ui.wrap_lbl("Trade: %d freighter trips sold %d units. " % [int(trd.trips), int(trd.sold)] + ("Brought back " + ", ".join(gp) + ". " if not gp.is_empty() else "") + ("Raiders took %d units (losses stay under a tenth of route sales while you are away)." % int(trd.stolen) if int(trd.stolen) > 0 else "No cargo lost."), 8, ui.C_TEXT, 540))
	var gch: Array = rep.get("galaxy", {}).get("changes", [])
	if not gch.is_empty():
		details.add_child(ui.wrap_lbl("Across the galaxy: " + ", ".join(gch.slice(0, 6)) + (" and %d more" % (gch.size() - 6) if gch.size() > 6 else ""), 8, ui.C_CYAN, 540))
	if details.get_child_count() > 0:
		v.add_child(ui.header("Details"))
		v.add_child(details)
	v.add_child(ui.wrap_lbl("Offline output is limited by your fleet's mining and hauling capacity, the asteroids that remain, storage space and processing capacity. Nothing respawns.", 8, Color(ui.C_DIM, 0.8), 540))
	var go := ui.btn("CONTINUE", func(): ui.modal.hide(), false, "", 16)
	go.add_theme_font_override("font", ui.ui_caps)
	go.custom_minimum_size = Vector2(200, 36)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	v.add_child(go)
	ui.modal.show()
