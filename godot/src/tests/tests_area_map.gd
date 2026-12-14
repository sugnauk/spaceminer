extends RefCounted
## v0.55 area maps (src/onfoot/area_map.gd, src/ui/area_map_ui.gd,
## src/onfoot/foot_map.gd): every walkable place has a floor plan, routes
## find their way across floors and lifts, derelicts are mapped as you go.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_station_map, test_other_maps, test_derelict_fog]

func ok(c: bool, what: String):
	t.ok(c, what)

func _place(info: Dictionary, fi: int, name: String) -> Dictionary:
	for p in g.area_map.places(info, fi):
		if str(p.name).to_lower() == name.to_lower():
			return p
	return {}

func _floor_ok(f: Dictionary) -> bool:
	return f.tex is Texture2D and f.img is Image and (f.img as Image).get_width() > 10 and (f.rect as Rect2).size.x > 0.0

func test_station_map():
	var am = g.area_map
	var ex = g.exchange
	ok(am != null and not am.available(), "no area map while flying")
	ok(g.ui.hub.map_page() == "local", "M opens the local map in flight")
	g.ui.open("area")
	ok(g.ui.tab == "area", "the Area tab opens in flight (and says there's nothing to map)")
	g.ui.close()
	ok(ex.dock() and ex.in_hangar(), "dock into a hangar")
	var info: Dictionary = am.current()
	ok(not info.is_empty() and (info.floors as Array).size() == 5, "the hangar map holds the hangar and the exchange's four floors")
	if info.is_empty():
		return
	ok(str(info.floors[int(info.fl)].id) == "hangar", "you are on the hangar floor")
	var all_ok := true
	for f in info.floors:
		all_ok = all_ok and _floor_ok(f)
	ok(all_ok, "every floor has a drawn plan")
	ok(g.ui.hub.map_page() == "area", "M opens the area map on foot")
	ok(not _place(info, int(info.fl), "Lift to the concourse").is_empty() and not _place(info, int(info.fl), "Pilot seat").is_empty(),
		"the hangar lists its lift and your ship's pilot seat")
	var gear: int = am.floor_index(info, "gear")
	var ih := _place(info, gear, "Ironhide")
	ok(not ih.is_empty(), "the armour shop is on the L3 plan")
	am.set_dest(info, gear, ih.p, str(ih.name))
	var gd: Dictionary = am.guide(info)
	ok(not gd.is_empty() and str(gd.text).contains("lift to L1") and str(gd.hop.to) == "lobby", "from the hangar the route starts at the concourse lift (%s)" % str(gd.get("text", "")))
	g.ui.open("win_map")
	ok(g.ui.tab == "area" and g.ui.body.get_child_count() > 1, "the Area page builds for the hangar")
	g.ui.close()
	ok(ex.to_concourse() and not ex.in_hangar(), "up to the concourse")
	info = am.current()
	ok(str(info.floors[int(info.fl)].id) == "lobby", "the map follows you to L1")
	var rooms := 0
	for f in info.floors:
		rooms += (f.rooms as Array).size()
	ok(rooms >= preload("res://src/stations/shop_items.gd").ZONES.size(), "every shop of the exchange is a room on its floor's plan")
	gd = am.guide(info)
	ok(not gd.is_empty() and str(gd.text).contains("lift to L3") and str(gd.hop.kind) == "lift", "on the concourse the route takes the lift to L3 (%s)" % str(gd.get("text", "")))
	var room = ex.node
	room.fl = room.floor_index("gear")
	room.player.p = ih.p + Vector2(200, 0)
	info = am.current()
	gd = am.guide(info)
	ok(not gd.is_empty() and float(gd.dist) > 5.0 and (gd.p as Vector2).distance_to(ih.p) < 1.0, "on L3 the route points straight at the shop")
	room.player.p = ih.p
	gd = am.guide(am.current())
	ok(gd.is_empty() and am.dest.is_empty(), "walking in clears the route")
	# a spot on the plan works too, and Clear removes it
	am.set_dest(info, int(info.fl), room.player.p + Vector2(300, 0), "Marker")
	ok(not am.guide(am.current()).is_empty(), "a marker on the plan is a route")
	am.clear_dest()
	ok(am.guide(am.current()).is_empty(), "Clear route removes it")
	g.ui.open("area")
	ok(g.ui.tab == "area", "the Area page builds on the concourse")
	g.ui.close()
	ok(g.sales_hall_enter(), "into the sales hall")
	info = am.current()
	ok(str(info.get("title", "")) == "SHIP SALES HALL" and (info.floors[0].rooms as Array).size() == 6, "the sales hall maps its six makers' zones")
	g.ui.open("area")
	g.ui.close()
	if g.scenes.in_mode():
		g.scenes.exit()
	if ex.node != null:
		ex.undock()
		if ex.node != null and ex.node.has_method("start_launch"):
			ex.node.start_launch()
			ex.launch_done()

func test_other_maps():
	var am = g.area_map
	# your ship, walked in open space
	if g.aboard.enter({}):
		var info: Dictionary = am.current()
		ok(not info.is_empty() and str(info.floors[0].id) == "ship" and not _place(info, 0, "Pilot seat").is_empty(), "walking your ship maps its deck")
		var names: Array = []
		for rm in info.floors[0].rooms:
			names.append(str(rm.name))
		ok(names.size() >= 1, "the deck names its rooms (%s)" % ", ".join(names))
		g.scenes.exit()
	# a planet site
	ok(g.sites.enter("greenfall", 0, {}), "land on foot at Greenfall")
	var sc = g.sites.scene()
	if sc != null:
		var info: Dictionary = am.current()
		ok(not info.is_empty() and str(info.kind) == "surface" and _floor_ok(info.floors[0]), "a planet site has a terrain plan")
		var pads := 0
		for rm in info.floors[0].rooms:
			if str(rm.name).begins_with("Pad"):
				pads += 1
		ok(pads >= 1 and not _place(info, 0, "Your ship").is_empty(), "the site map shows its pads and your ship")
		g.ui.open("area")
		ok(g.ui.tab == "area", "the Area page builds on a planet")
		g.ui.close()
	if g.scenes.in_mode():
		g.scenes.exit()

func test_derelict_fog():
	var am = g.area_map
	var gm: Dictionary = g.ground.make_offer(false)
	gm.wi = int(g.S.current)
	gm.erase("site_key")     # a landing-site contract is reached by landing, not boarding
	gm.type = "clear"        # a strike would need its picket broken before boarding
	gm.tier = 1
	g.ground.st().active = gm
	g.ground.board()
	var room = g.scenes.mode_node
	if room == null:
		ok(false, "board a derelict")
		return
	var info: Dictionary = am.current()
	ok(not info.is_empty() and info.get("fog", false), "a derelict is mapped as you explore")
	var seen: PackedByteArray = info.get("seen", PackedByteArray())
	var n0 := 0
	for b in seen:
		n0 += int(b)
	ok(n0 > 0 and n0 < seen.size(), "only the airlock end is uncovered at first")
	var far := Vector2.ZERO
	for i in range((room.rooms as Array).size()):
		var c: Vector2 = room.room_centre(i)
		if c.distance_to(room.player.p) > far.distance_to(room.player.p):
			far = c
	ok(not am.seen_at(info, info.floors[0], far), "the far rooms are still dark")
	room.player.p = far
	info = am.current()
	ok(am.seen_at(info, info.floors[0], far), "walking there uncovers them")
	ok(not _place(info, 0, "Airlock (leave)").is_empty(), "the way out stays on the map")
	if g.scenes.in_mode():
		g.scenes.exit()
