extends RefCounted
## Interface checks for the renovated front end (title screen, pause card,
## notifications), run as part of the headless suite in tests.gd.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_front_menu, test_toasts, test_settings_pages, test_dev_mode, test_dev_jumps, test_job_models, test_ware_models, test_codex_models, test_page_stage, test_page_models, test_finder]

func ok(c: bool, what: String):
	t.ok(c, what)

func test_front_menu():
	var ui = g.ui
	var fm = ui.front
	var started := [0]
	fm.show_title(func(): started[0] += 1)
	ok(fm.title_active() and ui.blocking(), "Title screen blocks play")
	g.landing._curtain(1.0, true)
	ok(g.landing._hold_resume() and not g.landing.curtain.visible, "A save made on the ground doesn't cover the title screen")
	ui.refresh_hud()
	ok(not ui.left_col.visible and not g.guided.card.visible, "Title screen hides the HUD and objective card")
	fm.open_window("settings")
	ok(ui.win.visible and ui.tab == "settings" and fm.title_active(), "Settings opens over the title screen")
	ok(g.landing._hold_resume() and not g.landing.curtain.visible, "Nor is Settings opened from it")
	ui.close()
	ok(fm.mode == "title" and fm.visible and not ui.win.visible, "Closing settings returns to the title screen")
	fm._start()
	ok(started[0] == 1 and not fm.active() and not ui.blocking(), "Continue starts play once")
	ok(ui.left_col.visible, "HUD comes back after the title screen")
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
	ok(ui.body.find_children("*", "Label", true, false).size() >= 3, "Achievements page builds as a badge grid")
	ui.close()
	ui.settings_page = "audio"


## Developer mode (Settings > Developer): off by default, the page shows the
## cheats only when on, and the cheats do what they say.
func test_dev_mode():
	var dm = g.devmode
	var was: Dictionary = g.settings.duplicate()
	g.settings.erase(dm.KEY)
	g.settings.erase(dm.GOD)
	ok(not dm.on() and not dm.god(), "developer mode is off by default")
	g.ui.settings_page = "dev"
	g.ui.open("settings")
	var off_rows: int = g.ui.body.get_child_count()
	g.settings[dm.KEY] = true
	g.ui.open("settings")
	ok(g.ui.body.get_child_count() > off_rows + 8, "the Developer page lists the cheats once the mode is on")
	var cr := float(g.S.credits)
	dm.add_credits(1000000.0)
	ok(is_equal_approx(float(g.S.credits), cr + 1000000.0), "credits cheat pays in")
	var st0 := int(g.S.stock[0])
	dm.add_materials(100)
	ok(int(g.S.stock[0]) == st0 + 100, "materials cheat fills the stock")
	dm.own_all_hulls()
	ok(g.S.hull_owned.size() == dm.hull_count(), "every hull owned")
	dm.reveal_map()
	var all_known := true
	for si in range(g.db.systems.size()):
		all_known = all_known and g.galaxy.known(si) >= 2 and g.progress.system_open(si)
	ok(all_known, "the whole map is charted")
	var far: int = g.db.systems.size() - 1
	ok(dm.teleport(far) and g.db.system_of(int(g.S.current)) == far, "free jump lands in the picked system")
	g.settings[dm.GOD] = true
	ok(dm.god() and not g.pilot.take_hit(50.0, Vector2.ZERO, "pirate"), "god mode takes no hits")
	g.S.fuel = 0.0
	dm.keep_fuelled()
	ok(float(g.S.fuel) >= g.fuel.cap() - 0.01, "god mode keeps the tank full")
	g.settings = was
	g.ui.close()
	g.ui.settings_page = "audio"
	t.fresh()

## Its test game has a file of its own, and its jumps put you where they say.
func test_dev_jumps():
	var dm = g.devmode
	var was: Dictionary = g.settings.duplicate()
	g.settings[dm.KEY] = true
	g.settings.erase(g.saver.TEST)
	ok(g.saver.here() == g.saver.PATH, "your own save is the one played")
	ok(dm.start_test() and dm.testing() and g.saver.here() == g.saver.TEST_PATH, "the test game saves to its own file")
	var path := "user://test_settings.cfg"
	g.saver.save_settings(path)
	ok(bool(g.saver.load_settings(path).get(dm.KEY, false)), "developer mode is still on after a restart")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for c in dm.Jump.CATS:
		ok(dm.jump.list(str(c[0])).size() >= 3, "dev jumps: %s has a list" % c[1])
	var trips := [["boss", "ivy", "derelict"], ["boss", "vesna", "surface"], ["boss", "warden", "warbase"], ["giant", "worm", "surface"], ["giant", "hill", "surface"], ["giant", "ray:stone", "surface"], ["giant", "ray:spotted", "surface"],
		["foot", "site:vault", "derelict"], ["foot", "land:hunt", "surface"], ["foot", "land:chase", "surface"], ["foot", "land:rooftop", "roofs"], ["foot", "land:settle", "surface"],
		["run", "ivy:1", "derelict"], ["run", "dax:0", ""], ["run", "ivy:3", "derelict"], ["story", "dead_air:0", ""], ["story", "the_hunt:3", "surface"], ["story", "sixth_ship:%d" % g.story.steps("sixth_ship").size(), ""], ["story", "patient_light:%d" % g.story.steps("patient_light").size(), ""], ["story", "first_hands:%d" % g.story.steps("first_hands").size(), ""], ["event", "storm", ""]]
	for x in trips:
		t.fresh()
		g.settings[dm.KEY] = true
		g.settings[g.saver.TEST] = true
		ok(dm.jump.go({"cat": x[0], "key": x[1], "tier": 0, "kit": "late"}) and str(g.scenes.mode) == x[2], "dev jump: %s %s (%s)" % [x[0], x[1], g.scenes.mode])
		if x[0] == "boss":
			ok(g.scenes.mode_node.enemies.any(func(e): return str(e.get("named", "")) == x[1]), "%s is there" % x[1])
		if x[0] in ["boss", "giant", "foot"]:
			ok(str(g.personal.look().torso) == "bastion", "in the gear you picked")
		if g.scenes.in_mode():
			ok(not dm.jump.go({"cat": "event", "key": "storm"}), "another jump from in there waits for a reload")
			g.scenes.exit({})
	t.fresh()
	g.settings = was
	g.ui.settings_page = "audio"

## Every kind of job has a 3D model of what it is about (ui/job_model.gd), on
## its row and its card, and the card's can be turned.
func test_job_models():
	var JM = preload("res://src/ui/job_model.gd")
	var st = preload("res://src/ui/stage3d.gd").new(g)
	g.add_child(st)
	var bad: Array = []
	for e in JM.every(g):
		var d: Dictionary = JM.of(g, e[1])
		var v: Dictionary = st.volume(str(d.model)) if str(d.model) != "" else (st._lay(d.spec.figure, d.spec.draw) if d.spec.has("figure") else st.person(d.spec.look))
		if v.is_empty() or d.extra.any(func(x): return st.volume(str(x[0])).is_empty()):
			bad.append(e[0])
	ok(bad.is_empty(), "every kind of job has its models (without: %s)" % [bad])
	st.free()
	var hm := {"type": "hunt", "from": JM.Hunts.WHO, "hunt": {"mode": "giant", "kind": "worm"}}
	var blind := str(JM.of(g, {"gm": hm}).model)
	g.bhunts.learn("worm")
	ok(blind != str(JM.of(g, {"gm": hm}).model), "a big hunt does not show a giant you have never met")
	var ca = g.contracts_app
	ca.sel = ""
	g.ui.open("c_all")
	ok(ca.stage.items.has("hero") and ca.stage.items.has("row:" + ca.sel), "the picked job stands on its card and on its row")
	var it: Dictionary = ca.stage.items.hero
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	ca.stage._drag("hero", it.at, press)
	var move := InputEventMouseMotion.new()
	move.relative = Vector2(60, 0)
	ca.stage._drag("hero", it.at, move)
	ok(it.turn.x > 0.5, "dragging turns it")
	ca.stage.held = null
	g.ui.close()

## Every Codex entry has something to show over its projector.
func test_codex_models():
	var CM = preload("res://src/ui/codex_model.gd")
	var st = preload("res://src/ui/stage3d.gd").new(g)
	g.add_child(st)
	var bad: Array = []
	for e in g.codex.entries():
		var d: Dictionary = CM.of(g, str(e.key))
		if d.has("world"):
			continue
		if d.is_empty() or (st.person(d.spec.look) if d.spec.has("look") else (st._lay(d.spec.figure, d.spec.draw) if d.spec.has("figure") else st.volume(str(d.model)))).is_empty():
			bad.append(str(e.key))
	ok(bad.is_empty(), "every Codex entry has a model (without: %s)" % [bad])
	st.free()

## Put the open page's slots on their stages now, not at the end of the frame.
func _gather():
	for c in g.ui.body.get_children():
		if c.has_method("gather"):
			c.gather()

## The card pages: their pictures are 3D slots on two stages, only what is in
## sight is read, and a page nobody touches is not drawn again and again.
func test_page_stage():
	g.S.bmarket = {"done": 3, "open": true}      # Street prices is shut until then
	g.S.discovered["1"] = true          # an ore for the price cards
	g.codex.discover("fac_concord", true)
	g.codex.ui_cat = "factions"
	g.codex.ui_entry = "fac_concord"
	for p in ["home", "shipyard", "ships", "codex"] + g.ui.STAGED:
		g.ui.open(p)
		_gather()
		var two: Array = g.ui.get_meta("page_stages")
		ok(two[0].items.size() + two[1].items.size() > 0, "%s shows models" % p)
		if p == "ships":
			ok(two[0].items.size() == range(g.db.data.HULLS.size()).filter(func(i): return g.purchases.listed(i)).size(), "every ship on the market has its model")
	# a long page may open with its first cards and get the rest later, in order
	g.ui.later(g.ui.body, func(): return Label.new())
	ok(g.ui.late.is_empty(), "cards go on at once in the tests")
	g.ui.room = 1
	for i in range(3):
		g.ui.later(g.ui.body, func(): return g.ui.lbl(str(i)))
	ok(g.ui.late.size() == 2 and g.ui.late[0][1].call().text == "1", "the first card at once, two wait in order")
	g.ui.room = g.ui.WHOLE
	g.ui.refresh()
	ok(g.ui.late.is_empty(), "a page built again drops what was waiting")
	# ships in different paint keep their own colours side by side
	g.S.hull_owned = [0, 1]
	g.S.paint = {"0": "warcrimson", "1": "glacier"}
	g.ui.open("insurance")
	_gather()
	var slots: Array = g.ui.get_meta("page_stages")[0].items.values().map(func(it): return it.li)
	ok(slots.has(54) and slots.has(55), "every painted ship on a page has a colour slot of its own %s" % [slots])
	g.S.paint = {}
	g.S.hull_owned = [0]
	g.ui.open("home")
	_gather()
	var calm = g.ui.get_meta("page_stages")[0]
	for i in range(4):
		calm._process(0.1)
	var was: int = calm.seen_as
	calm._process(0.1)
	ok(calm.calm and calm.again <= 0 and calm.seen_as == was, "a page left alone is not drawn again")
	g.ui.close()

## Every upgrade, good, building, blueprint, base room, outpost module and
## achievement the pages list has a model.
func test_page_models():
	var Models = preload("res://src/ui/page_model.gd")
	var st = preload("res://src/ui/stage3d.gd").new(g)
	g.add_child(st)
	var all: Array = []
	for t in Models.TABLES:
		for k in Models.TABLES[t]:
			var m = Models.TABLES[t][k]
			for i in range(m.size() if m is Array else 1):
				all.append(["%s %s" % [t, k], Models.of(t, k, i)])
	for i in range(g.db.res_count):
		all.append([g.db.res(i).name, Models.res(g, i)])
	for i in range(g.db.data.UNITS.size()):
		all.append([g.db.unit(i).key, Models.unit(g, i)])
	for b in g.db.data.STRUCTURES:
		all.append([b.key, Models.struct(str(b.key))])
	for u in g.db.data.UP:
		all.append([u.key, Models.upgrade(str(u.key))])
	for b in g.crafting.listed():
		all.append([b.key, Models.blueprint(g, b)])
	var bad: Array = []
	for e in all:
		var d: Dictionary = e[1]
		if (st.worn(d.model) if d.spec.lie == "worn" else st.volume(d.model)).is_empty():
			bad.append(e[0])
	ok(all.size() > 200 and bad.is_empty(), "all %d things on the pages have a model (without: %s)" % [all.size(), bad])
	st.free()
	# nothing the game lists falls through to a table's stand-in
	var none: Array = []
	for l in [["goods", g.merchant.ORDER], ["mega", g.db.data.MEGA.map(func(x): return x.key)], ["colony", g.colonies.ORDER], ["outpost", g.outposts.MODULES.keys()], ["feat", g.codex.feats.categories()],
			["tech", g.ftech.DEFS.map(func(x): return x.key)], ["plan", g.db.data.PLANS.map(func(x): return x.key)]]:
		for k in l[1]:
			if not Models.TABLES[l[0]].has(str(k)):
				none.append("%s %s" % [l[0], k])
	for k in g.home.MODULES:
		if Models.room(str(k)).model == Models.TABLES.room[""]:
			none.append("room " + str(k))
	ok(none.is_empty(), "everything has a row of its own (without: %s)" % [none])

## Everything a shop sells has a model to show, on its row and on its card.
func test_ware_models():
	var Ware = preload("res://src/ui/ware_model.gd")
	var Items = preload("res://src/stations/shop_items.gd")
	var CityShop = preload("res://src/planets/city_shop.gd")
	var st = preload("res://src/ui/stage3d.gd").new(g)
	g.add_child(st)
	var items = Items.new(g)
	items.city = true
	var bad: Array = []
	var n := 0
	for z in Items.ZONES:
		for it in items.plain(items.stock(str(z.id))) + (items.catalogue(str(z.id)) if items.CATALOGUE.has(str(z.id)) else []):
			if CityShop.NOT_GOODS.has(str(it.kind)) or str(it.kind) == "unit":      # units are named by voxel_world.gd, not here without graphics
				continue
			n += 1
			var d: Dictionary = Ware.of(g, it, items.info(it))
			var v := {}
			if not d.is_empty():
				v = st.person(d.spec.look) if d.spec.has("look") else (st.worn(d.model) if d.spec.lie == "worn" else st.volume(d.model))
			if v.is_empty():
				bad.append("%s %s" % [it.kind, it.key])
	ok(n > 40 and bad.is_empty(), "all %d things on the shelves have a model (without: %s)" % [n, bad])
	st.free()
	# a counter: a model a row, the picked one large, and still there after a rebuild
	var sh = CityShop.new(g, null, "guns")
	g.add_child(sh)
	ok(sh.row_stage.items.size() == sh.list().size(), "every row of a counter shows its thing")
	sh.sel = 1
	sh.rebuild()
	ok(is_instance_valid(sh.card_stage) and sh.card_stage.items.ware.model == "vx_gun_" + str(sh.list()[1].key), "the picked gun stands on the card")
	sh.free()
	# the paint shop shows a scheme before you buy it
	var pc = preload("res://src/stations/paint_shop.gd").Counter.new(g, null)
	g.add_child(pc)
	Ware.repaint(pc.ship_stage, "deepsea")
	ok(int(pc.ship_stage.items.ware.li) == Ware.Refit.PAINT_SLOT, "pointing at a paint puts it on the ship")
	Ware.repaint(pc.ship_stage, "")
	ok(int(pc.ship_stage.items.ware.li) == 0, "and off again")
	pc.free()

func test_finder():
	var ui = g.ui
	var f = ui.finder
	g.opening.st().all = true
	f.forget()
	var first := func(q: String) -> Dictionary:
		var r: Array = f.results(q)
		return r[0][1][0] if not r.is_empty() else {}
	# pages, by their name and by the words people use
	ok(first.call("loadout").get("page", "") == "upgrades" and first.call("quests").get("page", "") == "c_all", "search finds pages by name and by other words")
	ok(first.call("sound").get("page", "") == "settings", "and settings")
	# every entry can be shown and opened
	var bad: Array = []
	for e in f.everything():
		if str(e.name) == "" or str(e.sub) == "" or not (e.look as Callable).is_valid() or not e.group in f.GROUPS or not preload("res://src/ui/routes.gd").routed(str(e.page)):
			bad.append(e.name)
			continue
		var d: Dictionary = e.look.call()
		if d.has("pic"):
			(d.pic as Node).free()
		elif not d.has("model") and not ui.Style.has_icon(str(d.get("icon", ""))):
			bad.append("%s: no picture" % e.name)
	ok(bad.is_empty(), "every entry has a name, a line, a picture and a page %s" % str(bad.slice(0, 6)))
	# nothing you have not found
	var hid := -1
	for si in range(g.db.systems.size()):
		if g.intel.level(si) < 1:
			hid = si
	ok(hid >= 0 and first.call(str(g.db.systems[hid].name)).get("name", "") != str(g.db.systems[hid].name), "an uncharted system is not named")
	for e in g.codex.entries():
		if not g.codex.is_unlocked(str(e.key)) and str(e.cat) == "lore":
			ok(not f.everything().any(func(x): return x.group == "Codex" and x.name == str(e.title)), "nor a Codex entry you don't have")
			break
	# a system opens on the map, a planet inside it
	var here: int = g.db.system_of(int(g.S.current))
	f.choose(first.call(str(g.db.systems[here].name)))
	ok(ui.tab == "galaxy" and ui.galaxy_ctrl.sys_sel == here, "a system opens on the galaxy map")
	var wi := int(g.S.current)
	f.choose(first.call(str(g.db.planets[wi].name)))
	ok(ui.tab == "galaxy" and ui.galaxy_ctrl.planet_sel == wi and float(ui.gmap.level) == 1.0, "a planet opens inside its system")
	# things you have say where they are
	g.S.stock[1] = 40
	g.S.discovered["1"] = true
	g.gear.rack().append({"key": "shotgun", "r": 2})
	f.forget()
	var ore: Dictionary = first.call(str(g.db.res(1).name))
	ok(ore.page == "market" and "40 in your corp's stock" in str(ore.sub), "an ore says where yours is (%s)" % str(ore.sub))
	var gun: Dictionary = first.call(g.personal.gun_name(g.gear.rack()[-1]))
	ok("weapon wall" in str(gun.sub), "a gun on the wall says so (%s)" % str(gun.sub))
	f.choose(gun)
	ok(ui.tab == "inventory" and f.named(ui.body, str(gun.name).to_lower()) != null, "and opens the inventory with it picked")
	# people
	var who: String = g.people.name_of(g.people.directory()[0][1][0])
	f.choose(first.call(who))
	ok(ui.tab == "people" and f.named(ui.body, who.to_lower()) != null, "a person opens on the People page")
	# the page, the box and a typo
	f.set_query("inventory")
	ok(ui.tab == "search" and f.shown.size() > 0 and str(f.shown[0].page) == "inventory" and ui.hub.find.text == "inventory", "typing opens the results")
	f.set_query("inventry")
	ok(f.results().is_empty() and f.shown.any(func(e): return str(e.page) == "inventory"), "a typo offers the nearest names")
	f.set_query("inventory")
	f.enter()
	ok(ui.tab == "inventory" and ui.last_tab == "inventory", "Enter opens the first one")
	# letter keys on touch
	var was: bool = g.touch
	g.touch = true
	f.set_query("")
	ui.open("search")
	for b in ui.hub.pad_keys.find_children("*", "Button", true, false):
		if b.text in ["M", "A", "P"]:
			b.pressed.emit()
	ok(ui.hub.pad_keys.visible and ui.hub.find_btn.visible and not ui.hub.find.visible and f.query.length() == 3, "on touch the letters are on the screen (%s)" % f.query)
	f.back()
	ok(f.query.length() == 2, "Delete takes one back")
	g.touch = was
	# a new pilot finds a shut page, but it stays shut
	g.opening.st().all = false
	f.set_query("industry")
	var shut: Dictionary = f.shown[0]
	if f.lock_of(shut) != "":
		f.choose(shut)
		ok(ui.tab == "search", "a page that isn't open yet can't be opened from search")
	g.opening.st().all = true
	ui.close()
	ok(f.query == "", "closing the Wristlink clears the box")
