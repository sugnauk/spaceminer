extends RefCounted
## Interface checks for the renovated front end (title screen, pause card,
## notifications), run as part of the headless suite in tests.gd.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_front_menu]

func ok(c: bool, what: String):
	t.ok(c, what)

func test_front_menu():
	var ui = g.ui
	var fm = ui.front
	var started := [0]
	fm.show_title(func(): started[0] += 1)
	ok(fm.title_active() and ui.blocking(), "Title screen blocks play")
	ok(not ui.left_col.visible and not ui.cmd_bar.visible, "Title screen hides the HUD")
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
