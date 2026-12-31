extends RefCounted
## v0.55 area maps (src/onfoot/area_map.gd, src/ui/area_map_ui.gd,
## src/onfoot/foot_map.gd): every walkable place has a floor plan, routes
## find their way across floors and lifts, derelicts are mapped as you go.

const Path := preload("res://src/onfoot/area_path.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_station_map, test_tube_route, test_city_ways, test_tram_ways, test_belt_map, test_station_identity, test_other_maps, test_derelict_fog]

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
	ok(not info.is_empty() and (info.floors as Array).size() == 2, "the hangar map holds the hangar and the station's deck")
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
	var deck: int = am.floor_index(info, "deck")
	var ih := _place(info, deck, "Ironhide")
	ok(not ih.is_empty(), "the armour shop is on the deck's plan before you go up")
	am.set_dest(info, deck, ih.p, str(ih.name))
	var gd: Dictionary = am.guide(info)
	ok(not gd.is_empty() and str(gd.text).contains("lift to Main deck") and str(gd.hop.to) == "deck", "from the hangar the route starts at the concourse lift (%s)" % str(gd.get("text", "")))
	g.ui.open("win_map")
	ok(g.ui.tab == "area" and g.ui.body.get_child_count() > 1, "the Area page builds for the hangar")
	g.ui.close()
	ok(ex.to_concourse() and not ex.in_hangar(), "up to the concourse")
	info = am.current()
	ok(str(info.floors[int(info.fl)].id) == "deck", "the map follows you up to the deck")
	var rooms := 0
	for f in info.floors:
		rooms += (f.rooms as Array).size()
	ok(rooms >= ex.node.deck.shops.size(), "every shop of the station is a room on the plan")
	var room = ex.node
	room.player.p = ih.p + Vector2(200, 0)
	info = am.current()
	gd = am.guide(info)
	ok(not gd.is_empty() and float(gd.dist) > 5.0 and (gd.p as Vector2).distance_to(ih.p) < 1.0, "up there the route points straight at the shop")
	_walk_ok(am, info, room)
	am.set_dest(info, am.floor_index(info, "hangar"), Vector2(100, 100), "Pilot seat")
	gd = am.guide(info)
	ok(str(gd.get("hop", {}).get("to", "")) == "hangar" and room.lifts.any(func(l): return int(l.to) == -1 and (gd.p as Vector2).distance_to(room.lift_front(l)) < 60.0), "and back to your ship by its dock (%s)" % str(gd.get("text", "")))
	am.set_dest(info, int(info.fl), ih.p, str(ih.name))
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
	ok(str(info.get("title", "")) == "SHIP SALES HALL" and (info.floors[0].rooms as Array).size() == 6, "the sales hall maps its six areas")
	g.ui.open("area")
	g.ui.close()
	if g.scenes.in_mode():
		g.scenes.exit()
	if ex.node != null:
		ex.undock()
		if ex.node != null and ex.node.has_method("start_launch"):
			ex.node.start_launch()
			ex.launch_done()

## The walk to every shop goes round what stands in the way (its own counters
## at the very end aside: the plan is too coarse for those), and every place
## on the map has an icon that exists.
func _walk_ok(am, info: Dictionary, room):
	var fi := int(info.fl)
	var f: Dictionary = info.floors[fi]
	var blind: Array = []
	var through := 0
	var where := {}
	var n := 0
	for p in am.places(info, fi):
		if not (load("res://src/ui/ui_style.gd").icon(str(p.icon), p.col, 2) is Texture2D):
			blind.append(p.icon)
		if p.kind != "room" or p.id == "":
			continue
		n += 1
		var pts: PackedVector2Array = Path.way(f, info.player, p.p)
		for i in range(pts.size() - 1):
			for k in range(1, 12):
				var q := pts[i].lerp(pts[i + 1], k / 12.0)
				if q.distance_to(p.p) > 96.0 and q.distance_to(info.player) > 48.0 and room.solids.any(func(s): return minf(s.size.x, s.size.y) > 30.0 and (s as Rect2).grow(-14.0).has_point(q)):
					through += 1
					where[str(p.id)] = q
	ok(blind.is_empty(), "every place has an icon %s" % [blind])
	ok(n > 10 and through == 0, "the walk to each of %d shops goes round walls (%d points inside one) %s" % [n, through, str(where) if through > 0 else ""])

## Concord Prime: a route to another area rides the tube, then walks on.
func test_tube_route():
	var am = g.area_map
	var ex = g.exchange
	var wi: int = g.db.capital_planet(g.db.system_by_key("concord_prime"))
	g.S.current = wi
	var o := {"wi": wi, "label": "CONCORD PRIME", "region": "concord"}
	ex._swap(ex.hall_scene(o), o)
	var info: Dictionary = am.current()
	var f: Dictionary = info.floors[int(info.fl)]
	ok((f.areas as Array).size() == 5 and (f.line as PackedVector2Array).size() > 20, "the map knows the five areas and the line between them")
	var far := {}
	for p in am.places(info, int(info.fl)):
		if p.id != "" and am._area_at(f, p.p) != am._area_at(f, info.player):
			far = p
	am.set_dest(info, int(info.fl), far.get("p", Vector2.ZERO), str(far.get("name", "")))
	var gd: Dictionary = am.guide(info)
	ok(str(gd.get("text", "")).contains("Take the tube to"), "another area is reached by tube (%s)" % str(gd.get("text", "")))
	var on: Array = am.ride_on(info)
	ok(on.size() == 2 and on[0].size() > 2 and on[1][-1].distance_to(far.p) < 60.0, "the route shows the ride and the walk after it")
	am.clear_dest()
	ex._swap(ex.SCENE, o) if ex.node == null else null
	ex.undock()
	if ex.node != null and ex.node.has_method("start_launch"):
		ex.node.start_launch()
		ex.launch_done()

## A capital's routes keep to its stairs, and take the mag-train when it is far.
func test_city_ways():
	var Gen = load("res://src/planets/surface_gen.gd")
	var am = g.area_map
	for key in ["city_forgeheart", "city_mercato"]:
		if g.scenes.in_mode():
			g.scenes.exit({})
		if g.sites.site(key).is_empty():
			continue
		ok(g.sites.enter(key, 0, {"district": "port"}), "land in %s" % key)
		var sc = g.scenes.mode_node
		var m: Dictionary = sc.map
		var info: Dictionary = am.current()
		var f: Dictionary = info.floors[0]
		ok((f.stairs as Array).size() > 3, "%s: the map marks its stairs (%d)" % [key, f.stairs.size()])
		ok(f.lines.size() == 1 and f.lines[0].stops.size() == m.stops.size(), "%s: and the mag-train with its stops" % key)
		var bad := 0
		var lost: Array = []
		var up := 0
		var n := 0
		for p in am.places(info, 0):
			if p.group == "Places" or not (m.stops as Dictionary).values().any(func(s): return s.distance_to(p.p) < 2400.0):
				continue
			var from: Vector2 = (m.stops as Dictionary).values().reduce(func(a, b): return a if a.distance_to(p.p) < b.distance_to(p.p) else b)
			var pts: PackedVector2Array = Path.way(f, from, p.p)
			n += 1
			if pts.size() < 3 and from.distance_to(p.p) > 900.0:
				lost.append(p.name)
			up += Path.stairs(f, pts).size()
			for i in range(1, pts.size() - 2):      # (its two ends may lie in a counter or a doorway)
				var was: Vector2 = pts[i]
				for k in range(1, ceili(was.distance_to(pts[i + 1]) / 3.0) + 1):
					var q: Vector2 = pts[i].move_toward(pts[i + 1], k * 3.0)
					if sc.floor_at(q) == false or absf(sc.elev(q) - sc.elev(was)) > sc.STEP_UP:
						bad += 1
					was = q
		ok(n > 10 and lost.is_empty(), "%s: a way to each of %d places %s" % [key, n, str(lost)])
		ok(bad == 0 and up > 0, "%s: by the stairs (%d flights), never over an edge (%d)" % [key, up, bad])
		# across the city: on foot to the platform, then the train
		var far: Vector2 = f.lines[0].stops[0].p if sc.player.p.x > f.rect.get_center().x else f.lines[0].stops[-1].p
		am.set_dest(info, 0, far + Vector2(0, 60), "Marker")
		var gd: Dictionary = am.guide(info)
		var here: Vector2 = f.lines[0].stops.map(func(s): return s.p).reduce(func(a, b): return a if a.distance_to(sc.player.p) < b.distance_to(sc.player.p) else b)
		ok(str(gd.how).begins_with("Take the mag-train to") and (gd.p as Vector2) == here, "%s: far across town it says to take the train (%s)" % [key, gd.text])
		ok(am.ride_on(info).size() == 2, "%s: and the map draws the ride" % key)
		sc.player.p = far
		am.set_dest(info, 0, far + Vector2(200, 40), "Marker")
		ok(str(am.guide(am.current()).how) == "", "%s: round the corner you walk" % key)
		am.clear_dest()
	if g.scenes.in_mode():
		g.scenes.exit({})

## A station's trams: on its map, and taken when they save you a walk.
func test_tram_ways():
	var am = g.area_map
	var ex = g.exchange
	var wi: int = g.db.capital_planet(g.db.system_by_key("farwatch"))
	g.S.current = wi
	var far := str(g.db.system_by_key("farwatch"))
	var law: Dictionary = g.galaxy.state().sov
	var held = law.get(far)
	law[far] = "rust"           # taken by the clans it has their hull, and so a plain deck with trams
	var o := {"wi": wi, "label": "FARWATCH", "region": ex.FStyle.station_key(g, g.galaxy.system_of(wi))}
	ex._swap(ex.hall_scene(o), o)
	var room = ex.node
	var info: Dictionary = am.current()
	var f: Dictionary = info.floors[int(info.fl)]
	ok(room.trams.size() > 0 and f.lines.size() == room.trams.size(), "the map draws each of its %d trams" % room.trams.size())
	var line: Dictionary = f.lines.reduce(func(a, b): return a if a.stops[0].p.distance_to(a.stops[1].p) > b.stops[0].p.distance_to(b.stops[1].p) else b)
	room.player.p = line.stops[0].p + Vector2(0, 40)
	am.set_dest(info, int(info.fl), line.stops[1].p + Vector2(0, 60), "Marker")
	info = am.current()
	var gd: Dictionary = am.guide(info)
	ok(str(gd.how) == "Take the tram to " + str(line.stops[1].name) and am.ride_on(info).size() == 2, "to the far end you take the tram (%s)" % str(gd.text))
	room.ride_tram(f.lines.find(line), 0)
	ok(str(am.guide(am.current()).how) == "Get off at " + str(line.stops[1].name), "aboard it says where to get off")
	room.riding = -1
	room.player.p = line.stops[1].p
	am.set_dest(info, int(info.fl), line.stops[1].p + Vector2(200, 0), "Marker")
	ok(str(am.guide(am.current()).how) == "", "and from there you walk")
	am.clear_dest()
	law.erase(far)
	if held != null:
		law[far] = held
	ex.undock()
	if ex.node != null and ex.node.has_method("start_launch"):
		ex.node.start_launch()
		ex.launch_done()

## Map > Local: fields named by their ore, pins, and picking an ore.
func test_belt_map():
	g.ui.open("local")
	ok(g.ui.tab == "local", "the Local page builds")
	var map = null
	for c in g.ui.body.find_children("*", "Control", true, false):
		if c.get_script() == load("res://src/ui/belt_map.gd"):
			map = c
	ok(map != null, "it holds the belt map")
	if map != null:
		var here := int(g.S.current)
		var rocks: Array = g.S.worlds[here].rocks
		var total := 0
		for e in map._ores():
			total += int(e[1])
		var all := 0
		for r in rocks:
			all += int(r.amount)
		ok(total == all, "the ore list adds up to the belt (%d)" % total)
		ok(map.fields.size() >= 2 or rocks.size() < 100, "the belt has named fields (%d)" % map.fields.size())
		ok(map.pins.size() > 2, "stations, gates and sites are pinned (%d)" % map.pins.size())
		var was = g.waypoint
		map._pick(map.pins[0], Vector2.ZERO)
		ok(g.waypoint != null and (g.waypoint as Vector2).distance_to(map.pins[0].p) < 1.0, "clicking a pin sets the waypoint there")
		g.waypoint = was
	g.ui.close()

## Task 5.7: each authority's station wears its own hall kit, light,
## floor names, crowd and shop mix, and its area map still builds. Clan
## Hold's station must not be mistakable for Concord Prime's.
func test_station_identity():
	var FS = preload("res://src/factions/faction_style.gd")
	var I = preload("res://src/stations/shop_items.gd")
	var ex = g.exchange
	var am = g.area_map
	var was: int = int(g.S.current)
	var seen := {}
	for sys_key in ["concord_prime", "clan_hold", "vharr_hive", "free_port", "haven", "narrows", "crossroads"]:
		var si: int = g.db.system_by_key(sys_key)
		var want: String = FS.station_key(g, si)
		var wi: int = g.db.capital_planet(si)
		g.S.current = wi
		var pt: Dictionary = {}
		for q in ex.ports(wi):
			if str(q.kind) == "exchange":
				pt = q
				break
		if pt.is_empty():
			ok(false, "%s has an exchange to dock at" % sys_key)
			continue
		g.S.player = pt.entry
		if not (ex.dock(pt) and ex.to_concourse()):
			ok(false, "dock and ride up at %s" % sys_key)
			continue
		var room = ex.node
		var rs: Dictionary = FS.station(want)
		ok(room.region == want and str(room.opts.get("sub", "")) == str(rs.sub), "%s's station wears the %s style" % [sys_key, want])
		var k: String = str(rs.kit)
		ok(room.sk("vx_int_floor_dark") == ("vx_hh_deck_00" if k == "hive" else "vx_int_floor_dark" + ("_" + k if k != "" else "")), "%s: its hall kit is %s" % [sys_key, k if k != "" else "plain steel"])
		ok(room.place_name("a") != room.DISTRICTS.a.name or k == "white", "%s: its districts go by its own names (%s)" % [sys_key, room.place_name("a")])
		var closed_ok := true
		for z in range(I.ZONES.size()):
			var id := str(I.ZONES[z].id)
			if id in ["contracts", "law", "yard"] and not room.zone_open(z):
				closed_ok = false
			if rs.closed.has(id) and room.zone_open(z):
				closed_ok = false
		ok(closed_ok, "%s: shuttered shops follow the style, the contract hub, security and yard stay open" % sys_key)
		var lawless: bool = not g.universe.lawful(si)
		var fenced: bool = room.displays.any(func(d): return str(d.item.kind) == "fence")
		ok(room.zone_open(I.zone_index("hidden")) == lawless and fenced == lawless and not room.displays.any(func(d): return str(d.item.key) == "illegal"),
			"%s: a black market Back Room only where the law allows (%s), never the fixers' jobs" % [sys_key, "lawless" if lawless else "lawful"])
		var people := 0
		for f in range(room.FLOORS.size()):
			people += (room.crowd.floors[f] as Array).size()
		var info: Dictionary = am.current()
		var maps_ok: bool = not info.is_empty() and (info.floors as Array).size() == (2 if sys_key == "crossroads" else 1)
		if maps_ok:
			for f in info.floors:
				maps_ok = maps_ok and _floor_ok(f)
		ok(maps_ok, "%s: the area map builds its deck" % sys_key)
		seen[sys_key] = {"kit": room.kit, "lamp": room.lamp_col, "hall": Color(str(rs.hall)), "people": people,
			"banners": _count_props(room, "vx_int_banner")}
		ex.undock()
		if ex.node != null and ex.node.has_method("start_launch"):
			ex.node.start_launch()
			ex.launch_done()
	if seen.has("clan_hold") and seen.has("concord_prime"):
		var a: Dictionary = seen.clan_hold
		var b: Dictionary = seen.concord_prime
		ok(a.kit != b.kit and a.lamp != b.lamp and a.hall != b.hall and int(a.banners) >= int(b.banners) + 6,
			"Clan Hold's station (%s kit, %d war banners) is not mistakable for Concord Prime's (%s kit, %d banners)" % [a.kit, a.banners, b.kit, b.banners])
	if seen.has("vharr_hive") and seen.has("free_port"):
		ok(int(seen.vharr_hive.people) < int(seen.free_port.people), "a Swarm station is quieter than a free port (%d vs %d people)" % [seen.vharr_hive.people, seen.free_port.people])
	var kits := {}
	for sk in seen:
		kits[str(seen[sk].kit)] = true
	ok(kits.size() >= 4, "the stations use at least four hall kits (%s)" % ", ".join(kits.keys()))
	g.S.current = was

func _count_props(room, model: String) -> int:
	var n := 0
	for fp in room.props:
		for pr in fp:
			if str(pr[0]) == model:
				n += 1
	return n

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
