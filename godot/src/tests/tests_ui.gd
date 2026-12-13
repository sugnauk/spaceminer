extends RefCounted
## Interface checks for the renovated front end (title screen, pause card,
## notifications), run as part of the headless suite in tests.gd.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_front_menu, test_toasts, test_settings_pages, test_offline_card]

func ok(c: bool, what: String):
	t.ok(c, what)

func test_front_menu():
	var ui = g.ui
	var fm = ui.front
	var started := [0]
	fm.show_title(func(): started[0] += 1)
	ok(fm.title_active() and ui.blocking(), "Title screen blocks play")
	ui.refresh_hud()
	ok(not ui.left_col.visible and not ui.cmd_bar.visible and not ui.tut_card.visible, "Title screen hides the HUD and objective card")
	fm.open_window("settings")
	ok(ui.win.visible and ui.tab == "settings" and fm.title_active(), "Settings opens over the title screen")
	ui.close()
	ok(fm.mode == "title" and fm.visible and not ui.win.visible, "Closing settings returns to the title screen")
	fm._start()
	ok(started[0] == 1 and not fm.active() and not ui.blocking(), "Continue starts play once")
	ok(ui.left_col.visible and ui.cmd_bar.visible, "HUD comes back after the title screen")
	ui.escape()
	ok(fm.mode == "pause" and ui.blocking(), "Esc opens the pause card")
	fm.open_window("achievements")
	ok(ui.tab == "achievements" and not fm.visible, "Achievements opens from the pause card")
	ui.escape()
	ok(fm.mode == "pause" and ui.menu, "Closing a window returns to the pause card")
	ui.escape()
	ok(not fm.active() and not ui.blocking(), "Esc on the pause card resumes")
	ui.open("menu")
	ok(fm.mode == "pause", "Opening the old menu tab shows the pause card")
	fm.resume()

func test_toasts():
	var ui = g.ui
	for n in ui.note_items:
		n[0].queue_free()
	ui.note_items.clear()
	ui.notify("Toast check", ui.C_GOOD)
	ui.notify("Toast check", ui.C_GOOD)
	ok(ui.note_items.size() == 1 and ui.note_items[0][0].get_meta("label").text.ends_with("×2"), "Repeated notifications stack into one toast")
	for i in range(12):
		ui.notify("Toast %d" % i)
	ok(ui.note_items.size() <= 7, "Toast column stays capped")
	var last: int = g.progress.TUTORIAL.size() - 1
	g.S.tutorial = 0
	ui.refresh_hud()
	ok(ui.tut_card.visible and ui.tut_head.text.begins_with("OBJECTIVE  1 /"), "Tutorial shows as an objective card with a step counter")
	g.S.tutorial = last
	for i in range(20):
		ui.tick(1.0)
	ok(int(g.S.tutorial) == last + 1 and g.progress.tutorial_text() == "", "Training complete card clears itself")
	ui.refresh_hud()
	ok(not ui.tut_card.visible, "Objective card hides once training is done")

func test_settings_pages():
	var ui = g.ui
	for p in ui.SETTINGS_PAGES:
		ui.settings_page = p[0]
		ui.open("settings")
		ok(ui.body.get_child_count() > 2, "Settings page %s builds" % p[0])
	ui.settings_page = "access"
	ui.open("settings")
	var before: bool = g.settings.get("motion", false)
	var sw: Button = null
	for c in ui.body.get_children():
		if c is PanelContainer and c.get_child(0).get_child(0).get_child(0).text == "Reduced motion":
			sw = c.get_child(0).get_child(1)
	ok(sw != null and sw.text == ("ON" if before else "OFF"), "Reduced motion switch shows its state")
	if sw:
		sw.pressed.emit()
		ok(g.settings.get("motion", false) != before, "Switch toggles the setting")
		g.settings.motion = before
		g.saver.save_settings()
	ui.open("achievements")
	ok(ui.body.get_child_count() >= 3, "Achievements page builds as a badge grid")
	ui.close()
	ui.settings_page = "audio"

func test_offline_card():
	var ui = g.ui
	var rep: Dictionary = g.saver.offline(3600.0)
	ui.show_offline(rep)
	ok(ui.modal.visible and ui.modal.get_child_count() > 0, "Offline report opens as a card")
	ui.modal.hide()
