extends RefCounted
## The great stations inside (stations/station_deck.gd): one deck each, in the
## shape the station has from space. Run with the headless suite in tests.gd.

const Plans := preload("res://src/stations/station_plans.gd")
const Shapes := preload("res://src/stations/station_shapes.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Dock := preload("res://src/stations/exchange_dock.gd")
const LocalShops := preload("res://src/stations/local_shops.gd")
const Signs := preload("res://src/stations/shop_signs.gd")
const TransitMap := preload("res://src/stations/transit_map.gd")
const LairDeck := preload("res://src/stations/lair_deck.gd")
const MotherDeck := preload("res://src/stations/mother_deck.gd")
const FS := preload("res://src/factions/faction_style.gd")
const Courts := preload("res://src/stations/deck_courts.gd")
const Festival := preload("res://src/stations/festival_deck.gd")
const T := 24.0
const STEP := 6.0
const SYSTEMS := {"concord_prime": "concord", "clan_hold": "clans", "vharr_hive": "swarm", "free_port": "free_port", "haven": "", "narrows": ""}

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_plans, test_decks, test_slants, test_trams, test_picker, test_tram_solid, test_docks, test_cargo_lift, test_map, test_shop_signs, test_local_shops, test_roomy_shop, test_dressed_shops, test_browse_zoom, test_tube, test_show_ships, test_tube_more, test_tube_hold, test_tube_hive, test_tube_concord, test_tube_concord_out, test_tube_clans, test_tube_swarm, test_tube_free, test_tube_rides, test_tube_map, test_big_stores, test_hours, test_day, test_day_tube, test_day_den, test_circles, test_regulars, test_shopkeep, test_roster, test_hangar_staff, test_hangar_south, test_foot_works, test_foot_far, test_foot_pale, test_foot_brood, test_foot_iron]

func ok(c: bool, what: String):
	t.ok(c, what)

## Straight onto the deck at a system's capital station.
func _enter(sys_key: String, more := {}):
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	var si: int = g.db.system_by_key(sys_key)
	var wi: int = g.db.capital_planet(si)
	g.S.current = wi
	var o := {"wi": wi, "label": ex.label(wi).to_upper(), "region": FS.station_key(g, si)}
	o.merge(more, true)
	ex._swap(ex.SCENE, o)
	return ex.node

## Onto the tube at Concord Prime, or another station that has one (stations/tube_deck.gd).
func _tube(more := {}, key := "concord_prime"):
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	var wi: int = g.db.capital_planet(g.db.system_by_key(key))
	g.S.current = wi
	var o := {"wi": wi, "label": ex.label(wi).to_upper(), "region": FS.station_key(g, g.db.system_by_key(key))}
	o.merge(more, true)
	ex._swap(ex.hall_scene(o), o)
	return ex.node

## Round decks have slanted walls: nobody gets through one, and you slide along it.
func test_slants():
	for key in ["kepler", "clan_hold", "vharr_hive", "free_port"]:
		var room = _enter(key)
		var l: Array = room.cuts[0]
		ok(l.size() > 8 and l.any(func(s): return s.back) and l.any(func(s): return not s.back), "%s: slanted walls at the back and the front" % key)
		var gr = room.FLOORS[0].grid
		ok(range(room.row_of.size()).all(func(y): return range(room.row_of[y].length()).all(func(x): return room.row_of[y][x] in [" ", "#"] or gr.at(x, y) != 0)), "%s: they leave nothing of the plan outside" % key)
		ok(l.all(func(s): return not s.props.is_empty() and s.props.all(func(pr): return room.vox.has_sprite(pr[0].get_slice("#", 2)))), "%s: every one of them stands" % key)
		var held := true
		var slid := 0
		var tried := 0
		for s in l:
			var x: float = s.x + s.n * 0.5
			var up := -1.0 if s.back else 1.0
			var p: Vector2 = room.at(0, x, room.DeckSlants.line(s, x)) - Vector2(0, up * (6.0 + 7.0 * absf(s.slope)))
			held = held and room.blocked(p + Vector2(0, up * 14.0), 7.0) and room.blocked(p + Vector2(0, up * 24.0), 7.0)
			if room.blocked(p, 7.0):
				continue                       # something stands there
			tried += 1
			room.player.p = p
			var q := p
			for i in range(30):
				var step: Vector2 = room.slide(q, Vector2(0, up * 1.5))
				if room.blocked(q + step, 7.0):
					break
				q += step
				held = held and (q.x < s.x * T or q.x > (s.x + s.n) * T or (q.y - room.at(0, 0, room.DeckSlants.line(s, q.x / T)).y) * up < 0.0)
			if absf(q.x - p.x) > 4.0:
				slid += 1
		ok(held, "%s: nobody gets through a slanted wall" % key)
		ok(tried > 3 and slid * 10 >= tried * 7, "%s: walking into one takes you along it (%d of %d)" % [key, slid, tried])
	_off()

func _off():
	g.exchange._unmount()
	g.S.current = 0

func _walk(room, p: Vector2) -> Dictionary:
	var a := Vector2i((p / STEP).round())
	var seen := {a: true}
	var q: Array = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and not room.blocked(Vector2(n) * STEP, 7.0):
				seen[n] = true
				q.append(n)
	return seen

func _near(seen: Dictionary, p: Vector2, r: float) -> bool:
	var c := Vector2i((p / STEP).round())
	var k := ceili(r / STEP)
	for y in range(-k, k + 1):
		for x in range(-k, k + 1):
			if Vector2(x, y).length() * STEP <= r and seen.has(c + Vector2i(x, y)):
				return true
	return false

## Every shape has a plan, with every shop on the side it opens to and every
## dock where, and facing the way, it does outside.
func test_plans():
	var bad: Array = []
	var own := {}                   # each station's own layout: key -> where its shops are
	for sh in Shapes.SHAPES:
		if not Plans.PLANS.has(sh):
			bad.append(sh)
			continue
		_plan_agrees(sh, sh, Plans.PLANS[sh], bad)
	for key in Courts.COURTS:
		var sh: String = Courts.COURTS[key][0]
		if sh == key:               # the only station in its hull
			continue
		var pl: Dictionary = Courts.Layouts.plan(sh, key)
		if pl == Plans.PLANS[sh] or own.values().has(str(pl.shops)):
			bad.append("%s: no layout of its own" % key)
		own[key] = str(pl.shops)
		_plan_agrees(key, sh, pl, bad)
		if Festival.pick(Courts.apply(sh, key)) < 0:
			bad.append("%s: no square for a festival" % key)
	var alone: Array = own.keys().filter(func(k): return ResourceLoader.exists("res://assets/voxel/vx_sm_core_m_%s.png" % k.replace("_", "")))
	var seen: Array = alone.filter(func(k): return g.exchange.tower_name(g.universe.station_planet(g.db.system_by_key(k))).ends_with("_" + k.replace("_", "")))
	ok(alone.size() == own.size() and seen == alone, "a tower of a station's own stands on its deck and over its hull: %s" % str(alone))
	ok(own.size() == 22, "22 stations that share a hull are laid out each in its own way")
	ok(Plans.PLANS.size() == Shapes.SHAPES.size() and bad.is_empty(), "all %d station shapes have a deck plan %s" % [Shapes.SHAPES.size(), str(bad)])

func _plan_agrees(what: String, sh: String, pl: Dictionary, bad: Array):
	for z in Items.ZONES:
		if not pl.shops.has(str(z.id)):
			bad.append("%s: no %s" % [what, z.id])
		elif str(pl.shops[str(z.id)][2]) != str(z.row):
			bad.append("%s: %s opens the wrong way" % [what, z.id])
	for i in range(Dock.DOCKS.size()):
		var d: Array = Shapes.SHAPES[sh].docks[i]
		var from: Vector2 = Vector2(pl.docks[i][0], pl.docks[i][1]) * Plans.K + Vector2(pl.at[0], pl.at[1])
		if absf(angle_difference(deg_to_rad(float(pl.docks[i][2])), deg_to_rad(float(d[0])))) > 0.01 or from.distance_to(Vector2(d[1], d[2])) > 60.0:
			bad.append("%s: dock %d is not where it is outside" % [what, i])

func test_decks():
	var shapes := {}
	var banners := {}
	for sys_key in SYSTEMS:
		var room = _enter(sys_key)
		if room == null or not room.has_method("chart"):
			ok(false, "%s has a deck" % sys_key)
			continue
		shapes[room.shape] = true
		ok(SYSTEMS[sys_key] == "" and str(room.shape).begins_with("colony") or room.shape == SYSTEMS[sys_key], "%s: the deck has its station's shape (%s)" % [sys_key, room.shape])
		var seen := _walk(room, room.lift_front(room.hangar_lift()))
		var far: Array = []
		for z in range(Items.ZONES.size()):
			if room.zone_open(z) and not _near(seen, room.shop_entry(z), 16.0):
				far.append(Items.ZONES[z].id)
		for i in range(room.plan.docks.size()):
			var q: Vector2 = room.bays[i].front() if room.bays.size() > i else room.dock_point(i, 2.6) * T
			if not _near(seen, q, 14.0):
				far.append("dock %d" % i)
		for m in room.plan.marks:
			var r := Rect2(Vector2(m[1], m[2]) * T, Vector2(m[3], m[4]) * T)
			if not _near(seen, Vector2(r.position.x + T, r.get_center().y), 80.0):
				far.append(m[0])
		for s in room.stops:
			if not _near(seen, s.p, 46.0):
				far.append("tram stop")
		ok(far.is_empty(), "%s: every shop, dock, landmark and tram stop can be walked to %s" % [sys_key, str(far)])
		var stuck := 0
		for d in room.displays:
			if str(d.base) != "none" and not _near(seen, d.get("ap", d.p), 44.0):
				stuck += 1
				print("  out of reach: ", d.item, " ", d.base, " ", d.p / T)
		ok(room.displays.size() >= 30 and stuck == 0, "%s: %d displays, all in reach (%d not)" % [sys_key, room.displays.size(), stuck])
		var people: Array = room.crowd.floors[0]
		var off := 0
		for n in people:
			var q: Vector2 = n.p / T
			if room.FLOORS[0].grid.at(floori(q.x), floori(q.y)) == 0:
				off += 1
				print("  off the deck: ", n.state, " ", q)
		ok(people.size() >= 30 and off == 0, "%s: %d people about, all on the deck" % [sys_key, people.size()])
		var gone := {}
		for pr in room.props[0]:
			if not room.vox.has_sprite(str(pr[0])):
				gone[str(pr[0])] = true
		ok(gone.is_empty(), "%s: everything that stands there has a model %s" % [sys_key, str(gone.keys())])
		banners[sys_key] = room.props[0].filter(func(pr): return str(pr[0]).begins_with("vx_int_banner")).size()
		t.test_shop_depth(room)
	ok(shapes.size() == Plans.PLANS.size(), "the six stations are six shapes %s" % str(shapes.keys()))
	ok(int(banners.clan_hold) >= int(banners.concord_prime) + 6, "Clan Hold hangs its war banners along the streets (%d)" % int(banners.clan_hold))
	_off()

func test_trams():
	var pads: Array = []
	var off: Array = []
	var sizes: Array = []
	for key in ["haven", "concord_prime", "clan_hold"]:
		var rm = _enter(key)
		sizes.append(rm.trams.size())
		if not rm.trams.any(func(tr): return int(tr.dock) == rm.TramLines.PADS) and not rm.TramLines.SHUT.has(rm.shape):
			pads.append(key)
		for s in rm.stops:
			var tr: Dictionary = rm.trams[int(s.line)]
			tr.at = float(tr.lo if int(s.end) == 0 else tr.hi)
			rm._place_tram(tr)
			tr.car.side = float(tr.sides[int(s.end)])
			for x in tr.car.d.at:
				if rm.blocked(tr.car.front(float(x) * 1.5), 6.0):
					off.append([key, s.line, s.end])
	ok(sizes.all(func(n): return n >= 2 and n <= 3) and pads.is_empty(), "two or three trams to a station %s, one of them to the shuttle pads where a track fits %s" % [str(sizes), str(pads)])
	ok(off.is_empty(), "nothing stands before a tram's doors %s" % str(off))
	var room = _enter("concord_prime")
	ok(room.stops.size() == room.trams.size() * 2, "Concord Prime runs %d trams" % room.trams.size())
	var bad: Array = []
	var steps: Array = []
	for i in range(room.trams.size()):
		for e in [0, 1]:
			var from: Vector2 = room.stops[i * 2 + e].p
			var to: Vector2 = room.stops[i * 2 + 1 - e].p
			room.player.p = from + Vector2(0, 6)
			room.ride_tram(i, e)
			var seen: Array = []
			var out := 0.0          # how far you ever were from the tram while it ran
			var secs := 0.0
			while room.riding >= 0 and secs < 40.0:
				room._step_trams(0.05)
				secs += 0.05
				var car = room.trams[i].car
				if car.stage != "" and (seen.is_empty() or seen[-1] != car.stage):
					seen.append(car.stage)
				if car.stage == "ride":
					out = maxf(out, room.player.p.distance_to(car.spot()))
			steps = seen
			if room.riding >= 0 or room.player.p.distance_to(to) > 75.0 or room.blocked(room.player.p, 6.0) or out > 1.0 or secs > 18.0:
				bad.append([i, e, seen, secs, room.player.p.distance_to(to)])
	ok(steps == ["in", "turn", "shut", "ride", "open", "out"], "you walk in, turn round, the doors shut, it runs, they open, you walk out %s" % str(steps))
	ok(bad.is_empty(), "each carries you from one end to the other and you step off clear of the rails %s" % str(bad))
	room.player.p = room.stops[0].p
	for tr in room.trams:
		tr.at = float(tr.len) * 0.5
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "tram", "stand at a stop to get on")
	_off()

## Every train and tram has the same stop picker and the same strip over the
## ride: a tram's line here, and the tube.
func test_picker():
	for key in ["clan_hold", "vharr_hive", "tube"]:
		var tube: bool = key == "tube"
		var room = _tube() if tube else _enter(key)
		room.player.p = room.stops[0].p + Vector2(4, 4)
		room.update_near()
		ok(room.near is Dictionary and str(room.near.what) == "Pick a stop", "%s: the card at a stop asks you to pick" % key)
		if tube:
			room.mode = "stand"
			room.trams[0].at = room.stop_at(0)
		else:
			room.trams[0].at = room.trams[0].lo
		room._place_tram(room.trams[0])
		room.update_near()
		ok(str(room.near.verb) == "Get on" and room.on_train(room.to_screen(room.trams[0].car.p, 30.0)) and not room.on_train(room.to_screen(room.trams[0].car.p + Vector2(0, 400))), "%s: you press the train itself, not a machine" % key)
		room.interact()
		var m = room.modal
		ok(m != null and m.get_script() == TransitMap and m.rows.size() == (room.stops.size() if tube else 2), "%s: using it opens the stop picker" % key)
		if m == null:
			continue
		ok(m.rows.filter(func(r): return r.here).size() == 1 and m.rows.all(func(r): return r.here or float(r.time) > 0.0) and m.open(m.sel), "it knows where you are, how long each ride is, and has one picked")
		var to: int = m.sel
		var way: PackedVector2Array = m.tr.way.call(m.rows[to].to)
		var i: int = m.rows.find(m.rows.filter(func(r): return r.here)[0])
		ok(way[0].distance_to(m.rows[i].p) < 1.0 and way[-1].distance_to(m.rows[to].p) < 1.0, "the way it lights runs from your stop to that one")
		var goal: String = m.rows[to].name
		m.ride(to)
		var seen: Array = []
		var back := false
		var last := 0.0
		var secs := 0.0
		while room.riding >= 0 and secs < 60.0:
			var d: Dictionary = room.transit_ride()
			if seen.is_empty() or seen[-1] != d.stage:
				seen.append(d.stage)
			back = back or float(d.u) < last - 0.001 or str(d.stops[-1].name) != goal
			last = d.u
			room._step_trams(0.05)
			secs += 0.05
		if seen[0] == "coming":
			seen.pop_front()
		ok(seen == ["aboard", "ride", "off"] and not back and last > 0.999 and room.transit_ride().is_empty(), "the strip follows you to %s and goes when you step off %s" % [goal, str(seen)])
		_off()

## A tram stops you at its nose and its tail as it does at its sides, and lets
## you out if you are ever inside it.
func test_tram_solid():
	var through: Array = []
	var stuck: Array = []
	for key in ["kepler", "concord_prime", "clan_hold"]:
		var room = _enter(key)
		for i in range(room.trams.size()):
			var tr: Dictionary = room.trams[i]
			tr.at = float(tr.len) * 0.5
			room._place_tram(tr)
			var c: Vector2 = tr.car.p
			var f := Vector2.from_angle(tr.car.a)
			for way in [f, -f, f.orthogonal(), -f.orthogonal()]:
				var ends: bool = absf(way.dot(f)) > 0.5
				room.player.p = c + way * (170.0 if ends else 60.0)
				_stride(room, -way, 400)
				if (room.player.p - c).dot(way) < (room.TRAM_L if ends else room.TRAM_W) - 1.0:
					through.append([key, i, way])
				room.player.p = c + way * 4.0
				_stride(room, way, 400)
				if room._tram_depth(tr, room.player.p) > 0.0:
					stuck.append([key, i, way])
	ok(through.is_empty(), "no walking through a tram, from its ends or its sides %s" % str(through))
	ok(stuck.is_empty(), "and nobody is stuck inside one %s" % str(stuck))
	_off()

## Steps of one unit, an axis at a time, as exchange.gd walk() takes them.
func _stride(room, dir: Vector2, n: int):
	for _i in range(n):
		var p: Vector2 = room.player.p
		if not room.blocked(p + Vector2(dir.x, 0), 7.0):
			p.x += dir.x
		if not room.blocked(p + Vector2(0, dir.y), 7.0):
			p.y += dir.y
		room.player.p = p

## You come out at the dock your ship's class berths at, and go back that way.
func test_docks():
	var at := {}
	for cls in ["S", "M", "XL"]:
		var room = _enter("haven", {"dock_cls": cls})
		var i: int = room.my_dock()
		var p: Vector2 = Vector2(room.plan.docks[i][0], room.plan.docks[i][1]) * T
		ok(room.player.p.distance_to(p) < 18.0 * T and not room.blocked(room.player.p, 6.0), "a class %s ship: you come in at the %s" % [cls, room.DOCK_NAMES[i].to_lower()])
		at[i] = true
		for c in room.bank.cars:
			ok(not room.blocked(c.front(), 6.0) and not room.blocked(c.front() + Vector2(0, 20), 6.0), "with room to walk up to its lift")
		room.player.p = room.hangar_lift().p + Vector2(0, 6)
		room.update_near()
		ok(room.near is Dictionary and str(room.near.kind) == "lift" and int(room.near.to) == -1, "and the way back to your ship is there")
	ok(at.size() == 3, "each class has its own dock")
	_off()

## Every dock's street ends in a cargo lift you can walk up to; the hands work
## it, what you move at its post rides on it, and the rescue desk has a stand.
func test_cargo_lift():
	for key in ["kepler", "haven", "concord_prime", "clan_hold", "vharr_hive", "free_port"]:
		var room = _enter(key)
		var seen := _walk(room, room.lift_front(room.hangar_lift()))
		var bad: Array = range(room.plan.docks.size()).filter(func(i): return not room.bays.any(func(b): return b.dock == i))
		bad.append_array(room.bays.filter(func(b): return not _near(seen, b.front(), 14.0) or not _near(seen, b.post_front(), 12.0)).map(func(b): return "shut %d" % b.dock))
		ok(bad.is_empty(), "%s (%s): a cargo lift at every dock %s" % [key, room.shape, str(bad)])
		ok(not room.lifts.any(func(l): return str(l.id) == "dock"), "%s: you leave by the lifts only" % key)
		if room.desk_p != Vector2.INF:
			ok(room.desk_p == room.desk_at and _near(seen, room.desk_p + Vector2(0, 20), 12.0), "%s: the rescue desk stands in its own place" % key)
			ok(room.bank.cars.any(func(c): return room.desk_p.distance_to(c.p) < 9.0 * T), "%s: by the lifts" % key)
	_at_hour(12.0)
	var room = _enter("free_port")
	var b = room.my_bay()
	ok(b.site != null and is_same(b.site.lift, b), "your dock's hands work its lift")
	_stand(room, b.post_front())
	room.update_near()
	ok(room.near is Dictionary and room.near.get("cargo", false), "its post is there to use")
	var been := {}
	var over := 0
	for i in range(3600):
		room._process(0.05)
		been[b.state] = true
		over = maxi(over, int(b.site.n[1]))
		if b.state != "up" and b.z < 0.0 and b.can_take():
			been["wrong"] = true
	ok(been.has("sink") and been.has("below") and been.has("rise") and not been.has("wrong") and over > 0, "it goes down and comes back while they work (%d over)" % over)
	b.reset()
	b._moved(g, {"ore:0": 40})
	ok(b.to_deck.size() == 1 or int(b._held(g).get("ore:0", 0)) >= 40, "cargo you unload is sent for")
	b.to_deck = ["ore:0"]
	for i in range(400):
		b.step(0.05)
		if b.state == "up" and not b.goods.is_empty():
			break
	ok(b.goods == ["ore:0"], "and comes up on it")
	room.interact()
	ok(room.modal != null, "the post opens the cargo panel")
	room.modal.queue_free()
	room.modal = null
	_off()

func test_map():
	var am = g.area_map
	var room = _enter("free_port")
	var info: Dictionary = am.current()
	var f: Dictionary = info.floors[int(info.fl)]
	ok(str(f.id) == "deck" and f.tex is Texture2D, "the map draws the deck in its own shape")
	ok(f.rooms.size() >= room.deck.shops.size() + room.plan.marks.size() and f.pois.filter(func(q): return str(q.kind) == "door").size() == 4, "with the shops, the landmarks and the other ships' docks")
	var mark: Dictionary = f.rooms[-1]
	am.set_dest(info, int(info.fl), (mark.r as Rect2).get_center(), str(mark.name))
	ok(str(am.guide(am.current()).get("text", "")).contains(str(mark.name)), "and routes to a landmark (%s)" % str(mark.name))
	am.clear_dest()
	_off()

## Five areas, each a place of its own: everything in one can be walked to
## from its platform, and nothing outside it.
func test_tube():
	var room = _tube()
	_tube_areas(room, "Concord Prime", 5)
	ok(room.has_hall(), "the hall of big ships opens off the sales stop")
	room.player.p = room.gate_point()
	room.update_near()
	ok(room.near is Dictionary and int(room.near.get("to", 0)) == -2, "through its gate")
	room = _tube({"zone": "yard", "from_hall": true})
	ok(room.player.p.distance_to(room.gate_point()) < 60.0 and not room.blocked(room.player.p, 6.0), "and you come back out of the hall by the gate")
	_off()

## The ships on a sales floor: everybody can walk round them, you can walk into them.
func test_show_ships():
	for key in ["concord_prime", "free_port", "kepler", "clan_hold", "vharr_hive"]:
		var room = _tube({}, key)
		var show = room.rooms.show
		ok(show.ships.size() == (3 if key == "kepler" else 6), "%s: %d ships on show" % [key, show.ships.size()])
		var a: int = room.area_of(show.ships[0].foot / T)
		var seen := _walk(room, room.stops[a].p)
		var bad: Array = []
		for d in show.ships:
			if not _near(seen, d.foot + Vector2(0, 14), 12.0):
				bad.append([d.key, "no way to its ramp"])
			if not room.blocked(d.foot - Vector2(0, 2.5 * T), 6.0):
				bad.append([d.key, "the crowd walks in"])
			room.player.p = d.foot + Vector2(0, 6)
			show.step(0.0)
			if not is_same(show.open_d, d) or show.cut.k < 1.0:
				bad.append([d.key, "stays shut"])
				continue
			show.step(0.0)               # its doors know who is there
			var inside := {}
			var from := _walk(room, d.foot + Vector2(0, 14))
			for c in from:
				var p := Vector2(c) * STEP
				if (d.deck as Rect2).has_point(p) and room.floor_z(p) >= d.ship.DECK_Z:
					inside[d.ship.rows[clampi(int((p.y - d.ship.o.y) / T), 0, d.ship.rows.size() - 1)][2]] = true
			if inside.is_empty() or not from.has(Vector2i((room.stops[a].p / STEP).round())):
				bad.append([d.key, "no way in and out"])
			room.player.p = room.stops[a].p
			show.step(0.0)
			show.step(0.0)
			if show.open_d != null or show.deck_bake != null:
				bad.append([d.key, "stays open"])
		ok(bad.is_empty(), "%s: every one of them can be walked into %s" % [key, str(bad)])
	_off()

## The two built after it: the great market with five stops, a middling one with
## three, and what their decks had is still there.
func test_tube_more():
	var room = _tube({}, "free_port")
	_tube_areas(room, "Free Port", 5)
	ok(room.has_hall() and room.house() == "round", "the ship auction is held at the Free Port")
	room.player.p = room.gate_point()
	room.update_near()
	ok(room.near is Dictionary and int(room.near.get("to", 0)) == -2, "through its own doors")
	room = _tube({"zone": "", "from_auction": true}, "free_port")
	ok(room.player.p.distance_to(room.gate_point()) < 60.0 and not room.blocked(room.player.p, 6.0), "and you come back out by them")
	_common(room, "Free Port")
	_yards(room, 3)
	room = _tube({}, "kepler")
	_tube_areas(room, "Kepler", 3)
	ok(room.sales == -1 and not room.has_hall() and room.transit().stops.all(func(d): return d.shut == ""), "nothing at Kepler waits for your first ship")
	ok(room.shelter != null, "the animal shelter has its counter")
	_common(room, "Kepler")
	_yards(room, 2)
	var f: Dictionary = g.area_map.current().floors[-1]
	ok(f.areas.size() == 3 and str(f.sub).begins_with("Three"), "the map knows its three areas")
	# taken by another power it gets that one's hull, and the line doesn't fit in it
	var Tube = load("res://src/stations/tube_deck.gd")
	var body: String = Tube.Tube.PLANS.kepler.body
	ok(Tube.plan_of(g, g.S.current) == ("kepler" if g.exchange.shape(g.S.current) == body else ""), "the line is there while its hull is")
	_off()

## Clan Hold: the dead warship, with its Banner Wall by the line.
func test_tube_hold():
	var room = _tube({}, "clan_hold")
	_tube_areas(room, "Clan Hold", 5)
	ok(room.has_hall() and room.stores != null, "Clan Hold sells every hull, and has the two big stores")
	ok(room.props[0].filter(func(pr): return str(pr[0]) == "vx_md_rust_banner").size() > 25 and room.plan.sights.any(func(s): return s[0] == "banners"), "the Banner Wall hangs by the line")
	_common(room, "Clan Hold")
	_yards(room, 3)
	_off()

## Vharr Hive: only Vharr live by its line, and it runs through open space.
func test_tube_hive():
	var room = _tube({}, "vharr_hive")
	_tube_areas(room, "Vharr Hive", 5)
	ok(room.day == null and not room.plan.has("squares"), "the Swarm keeps no hours and holds no festival")
	ok(not room.wonders.list.is_empty(), "the Comb stands")
	ok(room.yards.folk.all(func(n): return room.vox.has_sprite("vx_vh_" + str(n.who.job)) and room.vox.has_sprite("vx_vh_%s_w3" % n.who.job)), "its streets are the broods' own")
	var out := 0
	for q in room.plan.line:
		out += 1 if [Vector2i(-5, 0), Vector2i(5, 0), Vector2i(0, -5), Vector2i(0, 5)].all(func(d): return room.ch(int(q[0]) + d.x, int(q[1]) + d.y) in [" ", "r"]) else 0
	ok(out > 20, "the line crosses open space between the claws (%d)" % out)
	_rides(room, "Vharr Hive")
	_yards(room, 3)
	_off()

## The Concord's middling stations: each has its own trade by the line, and its own streets.
func test_tube_concord():
	_medium({"highbank": ["vaults", "vx_ss_vault"], "aurora": ["lightfall", "vx_ss_fallarch"]})

func test_tube_concord_out():
	_medium({"glacier": ["iceworks", "vx_ss_icesaw"], "ember": ["thecut", "vx_ss_digger"]})

## The clans' working stations, iron and fire beside the line.
func test_tube_clans():
	_medium({"anvil": ["smelter", "vx_ss_furnace"], "cinder": ["burning", "vx_ss_vent"], "foundry": ["printers", "vx_ss_printer"]})

## The Vharr's: no cards or old machines there.
func test_tube_swarm():
	_medium({"keth": ["resin", "vx_ss_resin"], "silith": ["glassbeds", "vx_ss_glass"], "vharr_gate": ["scanner", "vx_ss_scanner"]}, false)

## The independents'.
func test_tube_free():
	_medium({"haven": ["shaft", "vx_ss_headgear"], "eidolon": ["fold", "vx_ss_foldstone"], "crossroads": ["lanes", "vx_ss_lanegate"], "narrows": ["tolls", "vx_ss_tollbooth"]})

## Three stops, every shop, the landmark, the cards and the rides, homes and yards, and what only it has beside the line.
func _medium(them: Dictionary, played := true):
	for key in them:
		var room = _tube({}, key)
		_tube_areas(room, key, 3)
		if played:
			_common(room, key)
		else:
			_rides(room, key)
		var ways := {room.yards.between: true}
		for q in room.plan.quarters:
			ways[q] = true
		_yards(room, ways.size())
		ok(room.plan.sights.any(func(s): return s[0] == them[key][0]) and room.props[0].any(func(pr): return str(pr[0]).get_slice("#", 0) == them[key][1]), "%s: its own trade is beside the line" % key)
		var gone := {}
		for pr in room.props[0] + room.statics[0]:
			if not room.vox.has_sprite(str(pr[0])):
				gone[pr[0]] = true
		ok(gone.is_empty(), "%s: every model that stands there is there (%s)" % [key, str(gone.keys())])
		var on_line := []
		for a in room.plan.sights:
			for b in room.plan.blocks:
				if Rect2(a[1], a[2], a[3], a[4]).intersects(Rect2(b[0], b[1], b[2], b[3])):
					on_line.append([a, b])
		ok(on_line.is_empty(), "%s: no house stands in a sight" % key)
	_off()

## The small stations: no tube, everything on foot from the lifts (stations/walk_deck.gd).
func test_foot_works():
	_foot("abandoned_works", 1, "vx_lw_press_cold")

func test_foot_far():
	_foot("farwatch", 3, "vx_ob_masttall")

func test_foot_pale():
	_foot("pale_reach", 4, "vx_wo_relic_stone")

func test_foot_brood():
	_foot("broodfall", 3, "vx_sm_eggs", false)

func test_foot_iron():
	_foot("ironwake", 3, "vx_oh_pithead_0", false)

## Every shop, shelf, lift and place can be walked to from any lift, people are about
## in all of them, its own tower stands and so does what only it has.
func _foot(key: String, many: int, its: String, played := true):
	var room = _tube({}, key)
	ok(room.scene_file_path == g.exchange.WALK and room.areas.size() == many and room.stops.is_empty(), "%s: %d places and no tube" % [key, many])
	var seen := _walk(room, room.lift_front(room.hangar_lift()))
	var lost: Array = []
	for z in range(Items.ZONES.size()):
		if room.zone_open(z) and not _near(seen, room.shop_entry(z), 16.0):
			lost.append(Items.ZONES[z].id)
	for d in room.displays:
		if str(d.base) != "none" and not _near(seen, d.get("ap", d.p), 44.0):
			lost.append(d.item)
	for c in room.bank.cars:
		if not _near(seen, c.front(), 12.0):
			lost.append("a lift")
	if not _near(seen, room.rooms.desk, 50.0):
		lost.append("the ore market")
	ok(lost.is_empty(), "%s: everything can be walked to (%d) %s" % [key, seen.size(), str(lost)])
	var per: Array = []
	per.resize(many)
	per.fill(0)
	var off := 0
	for n in room.crowd.floors[0]:
		if room.FLOORS[0].grid.at(floori(n.p.x / T), floori(n.p.y / T)) == 0:
			off += 1
		elif room.area_of(n.p / T) >= 0:
			per[room.area_of(n.p / T)] += 1
	ok(off == 0 and per.all(func(n): return n >= 8), "%s: people in every place %s" % [key, str(per)])
	var gone := {}
	for pr in room.props[0] + room.statics[0]:
		if not room.vox.has_sprite(str(pr[0])):
			gone[str(pr[0])] = true
	ok(gone.is_empty(), "%s: every model that stands there is there %s" % [key, str(gone.keys())])
	ok(room.props[0].any(func(pr): return str(pr[0]).get_slice("#", 0) == its), "%s: what only it has is there" % key)
	ok(not room.wonders.list.is_empty(), "%s: its landmark stands" % key)
	if played:
		ok(room.court.cards_at != Vector2.INF and room.corners.groups.size() >= 2, "%s: people play Broadside" % key)
	room.player.p = room.rooms.desk + Vector2(0, 40)
	room.update_near()
	ok(room.near is Dictionary and room.near.has("market"), "%s: ore is sold at the counter" % key)
	var am = g.area_map
	var info: Dictionary = am.current()
	var f: Dictionary = info.floors[int(info.fl)]
	ok(f.areas.is_empty() and f.tex is Texture2D, "%s: the map shows its places" % key)
	var to: Vector2 = room.shop_entry(Items.zone_index("contracts"))
	am.set_dest(info, int(info.fl), to, "Contracts")
	var gd: Dictionary = am.guide(am.current())
	ok(not str(gd.get("text", "")).contains("tube"), "%s: the way there is on foot (%s)" % [key, str(gd.get("text", ""))])
	am.clear_dest()
	_off()

## The neighbourhood by a line (Kepler, Free Port): small places between the houses, people in
## them, other streets by the stops than between, on ground nothing else has.
func _yards(room, ways: int):
	var y = room.yards
	ok(y != null and y.folk.size() > 60, "people live along the line")
	var kinds := {}
	var looks := {}
	var bad: Array = []
	for q in room.plan.yards:
		kinds[q[0]] = true
		var r := Rect2(q[1], q[2], q[3], q[4])
		for b in room.plan.blocks:
			if r.intersects(Rect2(b[0], b[1], b[2], b[3])):
				bad.append(q)
	for q in room.plan.road:
		looks[y.look(q[0] + q[2] * 0.5, q[1])] = true
	ok(kinds.size() == y.floors.size() and looks.size() == ways, "every kind of place, and all %d kinds of street" % ways)
	ok(bad.is_empty(), "no house stands in a yard (%s)" % str(bad))
	var gone: Array = []
	for st in y.streets.values():
		for nm in st.front + st.tree + st.tub + [st.lamp, st.string]:
			if not ResourceLoader.exists("res://assets/voxel/%s.png" % nm):
				gone.append(nm)
	for q in y.roofs:
		for nm in q[1].map(func(e): return e[0]) + [q[0] if not str(q[0]).begins_with("/") else "vx_sm_eave" + str(q[0]).substr(1)]:
			if not ResourceLoader.exists("res://assets/voxel/%s.png" % nm):
				gone.append(nm)
	ok(gone.is_empty(), "every model in it is there (%s)" % str(gone))

func _common(room, what: String):
	ok(not room.wonders.list.is_empty(), "%s: its landmark stands" % what)
	ok(room.court.cards_at != Vector2.INF and room.corners.groups.size() >= 2, "%s: people play Broadside (%d tables)" % [what, room.corners.groups.size()])
	ok(room.games.list.size() == room.games.AT.get(room.games.place, []).size(), "%s: all its old machines are there" % what)
	_rides(room, what)

func _rides(room, what: String):
	var bad: Array = []
	for a in range(room.stops.size()):
		for b in range(room.stops.size()):
			if a == b:
				continue
			room.player.p = room.stops[a].p
			var secs := 0.0
			var went: bool = room.ride_tube(b)
			while room.riding >= 0 and secs < 60.0:
				room._step_trams(0.1)
				secs += 0.1
			if not went or room.area_here() != b or secs < 6.0 or secs > 36.0:
				bad.append([a, b, went, room.area_here(), secs])
	ok(bad.is_empty(), "%s: every ride ends where you asked %s" % [what, str(bad)])

func _tube_areas(room, what: String, many: int):
	ok(room.has_method("ride_tube") and room.stops.size() == many, "%s has a tube with %d stops" % [what, many])
	var lost: Array = []
	var out: Array = []
	for i in range(room.stops.size()):
		var seen := _walk(room, room.stops[i].p)
		for z in range(Items.ZONES.size()):
			if room.zone_open(z) and room.area_of(room.shop_entry(z) / T) == i and not _near(seen, room.shop_entry(z), 16.0):
				lost.append(Items.ZONES[z].id)
		for c in seen:
			if room.area_of(Vector2(c) * STEP / T) != i:
				out.append([i, Vector2(c) * STEP / T])
				break
		for d in room.displays:
			if room.area_of(d.p / T) == i and str(d.base) != "none" and not _near(seen, d.get("ap", d.p), 44.0):
				lost.append(d.item)
		for c in room.bank.cars:                    # your ship's, and the one to the Oruun homes
			if room.area_of(c.front() / T) == i and not _near(seen, c.front(), 12.0):
				lost.append("a lift")
		if room.plan.kinds[i] == "exchange" and not _near(seen, room.rooms.desk, 50.0):
			lost.append("the ore market")
		if room.plan.kinds[i] == "sales" and room.has_hall() and not _near(seen, room.gate_point(), 12.0):
			lost.append("the Sales Hall")
	ok(room.bank.cars.all(func(c): return room.area_of(c.front() / T) >= 0), "no lift stands outside the areas")
	ok(lost.is_empty(), "every shop, shelf, lift and counter can be walked to from its stop %s" % str(lost))
	ok(out.is_empty(), "and the only way from one area to the next is the tube %s" % str(out))
	var homeless := range(Items.ZONES.size()).filter(func(z): return room.zone_open(z) and room.area_of(room.shop_entry(z) / T) < 0)
	ok(homeless.is_empty(), "every shop is in one of the areas %s" % str(homeless))
	var per: Array = []
	per.resize(many)
	per.fill(0)
	var stray := 0
	for n in room.crowd.floors[0]:
		var a: int = room.area_of(n.p / T)
		if a < 0 or room.FLOORS[0].grid.at(floori(n.p.x / T), floori(n.p.y / T)) == 0:
			stray += 1
		else:
			per[a] += 1
	ok(stray == 0 and per.all(func(n): return n >= 12), "there are people in all of them %s" % str(per))
	var gone := {}
	for pr in room.props[0]:
		if not room.vox.has_sprite(str(pr[0])):
			gone[str(pr[0])] = true
	ok(gone.is_empty(), "everything along the line has a model %s" % str(gone.keys()))
	room.player.p = room.rooms.desk + Vector2(0, 40)
	room.update_near()
	ok(room.near is Dictionary and room.near.has("market"), "ore is sold at the counter on the trade floor")

func test_tube_rides():
	var room = _tube()
	var bad: Array = []
	var steps: Array = []
	var longest := 0.0
	for r in [[0, 1], [1, 2], [2, 3], [3, 4], [4, 0], [0, 3], [3, 1], [1, 4], [4, 2], [2, 0]]:
		room.player.p = room.stops[r[0]].p
		var went: bool = room.ride_tube(r[1])
		var seen: Array = []
		var secs := 0.0
		var off := 0.0
		while room.riding >= 0 and secs < 60.0:
			room._step_trams(0.05)
			secs += 0.05
			var car = room.trams[0].car
			if car.stage != "" and (seen.is_empty() or seen[-1] != car.stage):
				seen.append(car.stage)
			if car.stage == "ride":
				off = maxf(off, room.player.p.distance_to(car.spot()))
		steps = seen
		longest = maxf(longest, secs)
		if not went or room.area_here() != r[1] or room.blocked(room.player.p, 6.0) or off > 1.0:
			bad.append([r, went, room.area_here(), secs, off])
	ok(steps == ["in", "turn", "shut", "ride", "open", "out"], "you walk in, the doors shut, it runs, they open, you walk out %s" % str(steps))
	ok(bad.is_empty(), "each ride, both ways round, ends on the platform you picked %s" % str(bad))
	ok(longest < 22.0, "the longest takes %.0f s, doors and all" % longest)
	var rides: Array = []          # [how far, seconds]
	for a in range(room.areas.size()):
		for b in range(room.areas.size()):
			if a != b:
				rides.append([absf(room.between(a, b)), room.ride_time(a, b)])
	ok(rides.all(func(p): return rides.all(func(q): return p[0] < q[0] * 1.2 or p[1] > q[1] * 1.1)), "a stop a fifth further takes a tenth longer at least")
	room.player.p = room.stops[2].p
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "tram", "stand on a platform to pick a stop")
	room.interact()
	ok(room.modal != null and room.modal.rows.size() == 5 and room.modal.rows[2].here, "the map there shows all five and which one this is")
	room.modal.closed.emit()
	_off()

## The gun hall and the armour hall: goods on show, everything has a model, the
## track goes round and waits for you, and the floors are where the plan is.
func test_big_stores():
	var room = _tube()
	var gone := {}
	for id in ["guns", "armour"]:
		var z := Items.zone_index(id)
		var r: Rect2 = room.shop_rect(z)
		ok(room.big_store(z) and r.size.x >= 28.0 * T and r.size.y >= 17.0 * T, "the %s hall is several shops wide" % id)
		var on: Array = room.displays.filter(func(d): return int(d.zone) == z)
		ok(on.size() >= 4 and on.all(func(d): return r.has_point(d.p)), "%d things for sale in it, all inside" % on.size())
		ok(room.keepers.filter(func(k): return int(k.zone) == z and r.has_point(k.p)).size() >= 3, "with staff of its own")
		room.player.p = r.get_center() + Vector2(0, r.size.y * 0.5 - 40.0)
		ok(not room.blocked(room.player.p, 6.0), "and its door is open")
	var parts: Array = []
	for st in room.stores.stills.values():
		parts.append_array(st.parts)
	ok(parts.size() > 60, "%d fittings stand in them" % parts.size())
	for pr in parts:
		if not room.vox.has_sprite(str(pr[0])):
			gone[pr[0]] = true
	for q in room.stores.RIFLE:
		if not room.vox.has_sprite("vx_ss_rifle_" + str(q[0])):
			gone[q[0]] = true
	ok(gone.is_empty(), "every piece has a model %s" % str(gone.keys()))
	var suit: Dictionary = room.stores.parade[0]
	var was: Vector2 = suit.p
	room.near = null
	for i in range(40):
		room.stores.step(0.05)
	ok(suit.p.distance_to(was) > 5.0, "the suits ride round")
	room.near = suit
	for i in range(40):
		room.stores.step(0.05)
	was = suit.p
	room.stores.step(0.5)
	ok(suit.p.distance_to(was) < 0.01, "and wait while you look at one")
	room.near = null
	_off()

func test_tube_map():
	var am = g.area_map
	var room = _tube()
	var info: Dictionary = am.current()
	var f: Dictionary = info.floors[int(info.fl)]
	ok(str(f.id) == "deck" and f.areas.size() == 5 and f.tex is Texture2D, "the map shows the five areas and the line")
	var z := Items.zone_index("guns")
	am.set_dest(info, int(info.fl), room.shop_entry(z), "Guns")
	var gd: Dictionary = am.guide(am.current())
	ok(str(gd.get("text", "")).contains("tube to Shops") and (gd.p as Vector2).distance_to(room.stops[0].p) < 30.0, "a route to another area says which stop, and leads to your platform (%s)" % str(gd.get("text", "")))
	room.player.p = room.stops[2].p
	gd = am.guide(am.current())
	ok(not str(gd.get("text", "")).contains("tube") and gd.p.distance_to(room.shop_entry(z)) < 1.0, "from its stop it leads to the shop")
	am.clear_dest()
	room.player.p = room.stops[0].p
	var way: Array = room.way_to(room.shop_entry(z), "GUNS")
	ok(way[0] == room.stops[0].p and str(way[1]) == "TUBE: SHOPS", "the tutorial's guide leads you to the platform first (%s)" % str(way[1]))
	_off()

## Every shop, gun house and fleet shop has a sign to hang and its name to set
## in the floor, and a deck puts up one for each shop that is open.
func test_shop_signs():
	var names: Array = ["LOCAL WORKSHOP"]
	for z in Items.ZONES:
		if str(z.id) != "guns":          # it trades under its house's name
			names.append(str(z.name))
	for h in Items.GunData.HOUSES:
		names.append(str(Items.GunData.HOUSES[h].name))
	for key in LocalShops.SHOPS:
		for k in LocalShops.SHOPS[key]:
			names.append(str(LocalShops.SHOPS[key][k][0]))
	for fac in MotherDeck.SIGNS:
		for k in MotherDeck.SIGNS[fac]:
			names.append(str(MotherDeck.SIGNS[fac][k][0]))
	for id in LairDeck.SIGNS:
		for k in LairDeck.SIGNS[id]:
			names.append(str(LairDeck.SIGNS[id][k][0]))
	var want: Array = ["vx_sg_gantry", "vx_sg_ship_sales_hall"]
	for n in names:
		want.append(Signs.model(n))
		want.append(Signs.model(n) + "_mat")
	for s in Signs.NEON:
		want.append("vx_sg_%s_off" % s)
	var gone: Array = []
	for m in want:
		if not FileAccess.file_exists("res://assets/voxel/%s.json" % m):
			gone.append(m)
	ok(gone.is_empty(), "every shop has a sign and a floor plate (%d models) %s" % [want.size(), str(gone)])
	var room = _enter("free_port")
	var open := 0
	var bare: Array = []
	for z in range(Items.ZONES.size()):
		if room.zone_open(z):
			open += 1
			var nm: String = Signs.model(str(room.shop_sign(z)[0]))
			if not room.shop_signs.all.any(func(s): return s.nm == nm and absf(s.p.x - room.shop_rect(z).get_center().x) < 1.0):
				bare.append(nm)
	ok(open > 8 and bare.is_empty(), "a sign hangs at each of the %d open shops %s" % [open, str(bare)])
	var over: Array = room.shop_signs.all.filter(func(s): return s.nm == "vx_sg_gantry")
	ok(not over.is_empty() and room.shop_signs.hides(over[0].p - Vector2(0, 12), 0.9) and not room.shop_signs.hides(over[0].p + Vector2(0, 30), 0.9), "you show through a sign you stand behind, and only then")
	var z0: int = Items.zone_index("pharmacy")       # as if another shop backed onto Medi-Spark
	var med: Rect2 = room.shop_rect(z0)
	var before := {"p": Vector2(med.get_center().x, med.end.y + 6.0), "z": room.shop_z(z0) + 30.0, "fl": room.zone_floor(z0)}
	before["covers"] = room.shop_signs._covers(before)
	ok(room.shop_signs.aside(before, med.get_center()) and not room.shop_signs.aside(before, before.p + Vector2(0, 60)), "a sign steps aside while you are in the shop behind it")
	_off()

## Each great station has two or three shops of its own among the chains, on
## their own floor, and its own stalls; the Swarm's and your own stations don't.
## A shop with more room (layouts/kepler.json): wider lanes, and nothing of the
## deck's own standing on its floor.
func test_roomy_shop():
	var room = _enter("kepler")
	var z: int = Items.zone_index("guns")
	var r: Rect2 = room.shop_rect(z)
	ok(room.shop_size(z) == Vector2i(10, 7) and r.size.is_equal_approx(Vector2(10, 7) * room.T), "Kepler's gun shop has more floor than the usual 8 x 5")
	var out: Array = room.displays.filter(func(d): return int(d.zone) == z and not r.has_point(d.p)).map(func(d): return str(d.item.key))
	ok(out.is_empty(), "all it sells is inside it %s" % str(out))
	var odd: Array = room.props[0].filter(func(pr): return r.grow(-4.0).has_point(pr[1]) and (str(pr[0]).begins_with("vx_decor_") or str(pr[0]).begins_with("vx_ls_"))).map(func(pr): return pr[0])
	ok(odd.is_empty(), "no trees or stalls grow in it %s" % str(odd))
	var c: Dictionary = room.displays.filter(func(d): return int(d.zone) == z and str(d.base) == "case")[0]
	var tight := 0
	for by in [Vector2(28, 0), Vector2(-28, 0), Vector2(0, 15), Vector2(0, -15)]:      # past the glass case on every side
		if room.blocked(c.p + by, 6.5):
			tight += 1
	ok(tight == 0, "you can walk right round the glass case (%d places blocked)" % tight)

## The room is furnished for the trade, and you still get to all the goods.
func test_dressed_shops():
	for key in ["kepler", "vharr_hive", "highbank"]:
		var room = _enter(key)
		var bare: Array = []
		var lost: Array = []
		for z in range(Items.ZONES.size()):
			if not room.zone_open(z) or room.shop_size(z).x * room.shop_size(z).y <= 40:
				continue
			if room.dressed.get(z, []).size() < 2:
				bare.append(str(Items.ZONES[z].id))
			var been := _walk_from(room, room.shop_entry(z), room.shop_rect(z).grow(40.0))
			for d in room.displays:              # (the contract hub lays out its own floor)
				if int(d.zone) == z and str(Items.ZONES[z].id) != "contracts" and not been.any(func(p): return p.distance_to(d.get("ap", d.p)) < 26.0):
					lost.append("%s:%s" % [Items.ZONES[z].id, d.item.get("key", d.item.kind)])
		ok(bare.size() <= 4, "%s: the bigger shops are furnished, but for a few full of goods %s" % [key, str(bare)])
		ok(lost.is_empty(), "%s: you can walk to everything on sale %s" % [key, str(lost)])
	_off()

func _walk_from(room, from: Vector2, inside: Rect2) -> Array:
	var seen := {}
	var todo: Array = []
	for k in range(-8, 9):                 # in from anywhere along the front
		todo.append(Vector2i(k * 3, 0))
	todo = todo.filter(func(c): return not room.blocked(from + Vector2(c) * 4.0, 6.5))
	var out: Array = []
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var p := from + Vector2(c) * 4.0
		if seen.has(c) or not inside.has_point(p):
			continue
		seen[c] = true
		if not room.blocked(p, 6.5):
			out.append(p)
			for s in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				todo.append(c + s)
	return out

## The camera leans in when you stop at something, not when you walk by.
func test_browse_zoom():
	var b = preload("res://src/stations/browse_zoom.gd").new()
	var d := {"item": {}}
	for i in range(60):
		b.step(0.05, d, Vector2(50, 50), true, true, false)
	ok(b.factor() == 1.0 and b.focus(Vector2.ZERO, Vector2(100, 60), true) == Vector2.ZERO, "walking past a display moves nothing")
	for i in range(60):
		b.step(0.05, d, Vector2(50, 50), false, true, false)
	ok(b.settled() and b.factor() > 1.3, "standing at one brings the camera in (%.2f)" % b.factor())
	for i in range(8):
		b.step(0.05, {}, Vector2.ZERO, true, true, false)
	ok(b.on, "it stays while you step to the next one")
	for i in range(80):
		b.step(0.05, {}, Vector2.ZERO, true, true, false)
	ok(b.settled() and b.factor() == 1.0, "and goes back out when you walk on")
	for i in range(60):
		b.step(0.05, d, Vector2(50, 50), false, false, false)
	ok(b.factor() == 1.0, "reduced motion keeps it still")

func test_local_shops():
	var bad: Array = []
	var seen := {}
	for key in LocalShops.SHOPS:
		var own: Dictionary = LocalShops.SHOPS[key]
		if g.db.system_by_key(key) < 0 or own.size() < 2 or own.size() > 3 or not FileAccess.file_exists("res://assets/voxel/%s.json" % LocalShops.stall(key)):
			bad.append(key)
		for z in own:
			if Items.zone_index(z) < 0 or seen.has(own[z][0]):
				bad.append(own[z][0])
			seen[own[z][0]] = true
	ok(bad.is_empty(), "%d shops only one station has %s" % [seen.size(), str(bad)])
	var chains := Items.ZONES.map(func(z): return str(z.name))
	for key in ["clan_hold", "narrows"]:
		var room = _enter(key)
		var shut: Array = LocalShops.SHOPS[key].keys().filter(func(z): return not room.zone_open(Items.zone_index(z)))
		var wrong: Array = LocalShops.SHOPS[key].keys().filter(func(z): return room.shop_sign(Items.zone_index(z))[0] != LocalShops.SHOPS[key][z][0] or Items.title(g, Items.zone_index(z))[0] != LocalShops.SHOPS[key][z][0] or room.depth.shops.laid(Items.zone_index(z)) != LocalShops.floor_of(room.kit))
		ok(shut.is_empty() and wrong.is_empty(), "%s: its own shops are open under their own names %s %s" % [key, str(shut), str(wrong)])
		var kept := range(Items.ZONES.size()).filter(func(z): return room.zone_open(z) and chains.has(str(room.shop_sign(z)[0]))).size()
		ok(kept >= 8, "%s: the chains are still there (%d)" % [key, kept])
		ok(not room.props[0].any(func(q): return str(q[0]) == "vx_city_stall"), "%s: no striped stall from elsewhere" % key)
	var hive = _enter("vharr_hive")
	ok(hive.local_key() == "", "the Swarm keeps its own names")
	_off()

# ----------------------------------------------------------- people's days

const Routines := preload("res://src/stations/routines.gd")

func _at_hour(h: float):
	g.S.play_time = fposmod(h - Routines.FIRST, 24.0) * Routines.HOUR

## Let a deck run; the furthest anybody in sight with a routine moved in a step.
func _live(room, secs: float) -> float:
	var most := 0.0
	var all: Array = room.day.hands.duplicate()
	for s in room.day.shops:
		all.append_array(s.staff)
	for i in range(int(secs * 10.0)):
		var was: Array = all.map(func(n): return [n.p, str(n.state) != "gone"])
		g.S.play_time += 0.1
		room.t += 0.1
		room.crowd.step(0.1, 0)
		room.day.step(0.1)
		for k in range(all.size()):
			var n: Dictionary = all[k]
			if was[k][1] and str(n.state) != "gone" and n.vis:
				most = maxf(most, (n.p as Vector2).distance_to(was[k][0]))
	return most

func _shop_of(room, id: String) -> Dictionary:
	for s in room.day.shops:
		if str(s.id) == id:
			return s
	return {}

func _stand(room, p: Vector2):
	room.player.p = p
	room.view_rect = Rect2(p - Vector2(320, 200), Vector2(640, 400))

## The shops' hours, the shifts and who you know.
func test_hours():
	var ids := Items.ZONES.map(func(z): return str(z.id))
	ok((Routines.HOURS.keys() + Routines.RELIEF.keys()).all(func(i): return ids.has(i)), "hours are for shops there are")
	var worst := 0
	var gaps := 0
	for k in range(96):
		var h := k * 0.25
		worst = maxi(worst, ids.filter(func(i): return Routines.duty(i, h) == -1).size())
		if range(3).filter(func(i): return Routines.gang(i, h) == "work").size() != 1:
			gaps += 1
	ok(Routines.HOURS.values().all(func(r): return is_equal_approx(fposmod(r[1] - r[0], 24.0), 16.0)), "every shop that shuts is open twice as long as it is closed")
	ok(worst * 2 <= ids.size(), "never more than half the shops are shut (%d of %d)" % [worst, ids.size()])
	ok(gaps == 0, "one dock gang is always at work")
	ok(ids.all(func(i): return Routines.duty(i, 12.0) != -1 or Routines.HOURS[i][0] > 12.0), "only the night trades are shut at noon")
	var bed := func(h): return range(120).filter(func(i): return Routines.abed(i, h)).size()
	ok(bed.call(2.0) > 40 and bed.call(13.0) < 25, "the town sleeps at night (%d of 120, %d by day)" % [bed.call(2.0), bed.call(13.0)])
	ok(Routines.night(12.0) == 0.0 and Routines.night(1.0) == 1.0 and Routines.night(8.0) == 0.0, "the light sinks at night")
	var r = g.routines
	_at_hour(12.0)
	ok(r.clock() == "12:00", "the clock reads noon")
	var a: Array = r.faces_at(3)
	ok(a.size() == Routines.HERE and r.faces_at(3) == a, "the same travellers while you are about")
	ok(r.faces_at(5).all(func(i): return not a.has(i)), "nobody is at two stations at once")
	for i in range(Routines.MOST + 20):
		r.meet("x%d" % i)
	ok(g.S.routines.met.size() == Routines.MOST and r.met("x5") == 0 and r.meet("x100") == 2, "who you met is remembered, the oldest forgotten")
	g.S.routines = r.store_default()

## Shopkeepers notice you: a greeting, a sale by its size, goods you look at,
## no sale, regulars, the wanted (stations/shopkeep.gd).
func test_shopkeep():
	_at_hour(12.0)
	var room = _enter("free_port")
	var sk = room.shopkeep
	var k: Dictionary = _shop_of(room, "guns").k
	var run := func(sec: float) -> Array:
		var l: Array = []
		for i in range(int(sec * 20.0)):
			sk.step(0.05, [k])
			if l.is_empty() or l[-1] != k.state:
				l.append(k.state)
		return l
	var away: Vector2 = k.p + Vector2(900, 0)
	var at: Vector2 = (k.room as Rect2).get_center()
	var was_wanted = g.S.law.wanted.duplicate()
	g.S.law.wanted.clear()
	room.near = null
	room.player.p = away
	run.call(3.0)
	room.player.p = at
	ok(run.call(3.0) == ["wave", "idle"], "a keeper waves when you come in")
	sk.manner = "salute"
	ok(sk.hello(k) == ["salute", "wave"], "with a salute in the Concord")
	sk.manner = ""
	for q in [[50.0, "nod"], [900.0, "clap"], [9000.0, "pump"], [90000.0, "cheer"]]:
		sk.sold(k.zone, q[0], [k])
		ok(k.state == q[1], "a sale of %d: %s" % [int(q[0]), k.state])
	ok(run.call(9.0)[-1] == "idle", "and calms down")
	sk.refused(k.zone, [k])
	ok(k.state == "shrug", "a shrug when you can't pay")
	run.call(3.0)
	var goods: Array = room.displays.filter(func(d): return d.zone == k.zone)
	room.near = goods[0]
	ok(run.call(5.0) == ["point", "lean"], "points at what you look at, then leans and watches")
	room.near = null
	room.player.p = away
	ok(run.call(2.0)[0] == "wave", "waves a customer off")
	room.player.p = at
	run.call(9.0)
	room.player.p = away
	ok(run.call(0.5) == ["sigh"], "sighs when you leave with nothing")
	run.call(3.0)
	# a menu: seen by the credits
	room.player.p = at
	run.call(3.0)
	var had := float(g.S.credits)
	g.S.credits = 50000.0
	var menu := Control.new()
	room.modal = menu
	run.call(0.1)
	g.S.credits = 41000.0
	ok(run.call(0.2) == ["pump"], "sees what you buy in a menu")
	run.call(9.0)
	room.modal = null
	menu.free()
	ok(run.call(0.2) == ["pump"], "and shows it again as the menu closes")
	g.S.credits = had
	# regulars, and the wanted
	run.call(9.0)
	for i in range(sk.REGULAR):
		g.routines.meet(sk._id(k))
	ok(sk.hello(k) == ["open", "wave"], "a regular gets open arms")
	room.player.p = away
	run.call(3.0)
	g.S.law.wanted[str(g.law.here())] = 3
	room.player.p = at
	ok(run.call(1.0) == ["idle"] and k.scared, "no wave for the wanted")
	g.S.law.wanted = was_wanted
	# every pose has its model
	var Folk := preload("res://src/onfoot/folk.gd")
	var none: Array = []
	for job in Folk.KEEPERS.values() + ["vendor"]:
		for a in Folk.STAND_IN.keys():
			var own: bool = not a.left(-1) in Folk.WORKED
			if own or a.left(-1) == str(Folk.CRAFTS.get(job, "")) or job == "armourer" and a.left(-1) == "polish":
				if not FileAccess.file_exists("res://assets/voxel/vx_folk_%s_a_%s.json" % [job, a]):
					none.append(job + " " + a)
	ok(none.is_empty(), "every keeper has every pose, missing %s" % str(none.slice(0, 6)))

## A shop shuts and opens, two keepers change over, dock hands go for a drink:
## all of it on foot while you watch.
func test_day():
	_at_hour(20.9)
	var t0 := Time.get_ticks_msec()
	var room = _enter("free_port")
	var d = room.day
	print("  deck with its day: %d ms" % (Time.get_ticks_msec() - t0))
	ok(d.sites.size() == d.SITES and d.shops.size() >= 20 and not d.seats.is_empty() and d.doors.size() > 4, "a station has dock work, shopkeepers, a bar and front doors")
	var y := _shop_of(room, "yard")
	_stand(room, y.door + Vector2(60, 0))
	ok(int(y.on) == 0 and not y.shut and not y.k.has("away"), "open before nine")
	var jump := _live(room, 40.0)
	ok(y.shut and int(y.on) == -1 and y.k.has("away"), "shut after")
	ok(jump < 14.0, "its keeper walked out, no jumps (%.1f)" % jump)
	_stand(room, (room.shop_rect(int(y.z)) as Rect2).get_center())
	ok(room.open_terminal(), "a shut shop still sells")
	if room.modal != null:
		room.modal.queue_free()
		room.modal = null
	_at_hour(4.95)
	d.settle()
	_stand(room, y.door + Vector2(60, 0))
	jump = _live(room, 110.0)
	ok(int(y.on) == 0 and not y.shut and not y.k.has("away") and jump < 14.0, "and opens in the morning (%.1f)" % jump)
	# two keepers change over
	var l := _shop_of(room, "law")
	_at_hour(18.95)
	d.settle()
	_stand(room, l.door + Vector2(60, 0))
	var was: Dictionary = l.k.folk
	jump = _live(room, 110.0)
	ok(int(l.on) == 1 and l.k.folk != was and not l.shut and jump < 14.0, "the night keeper took over (%.1f)" % jump)
	# the docks
	_at_hour(13.0)
	d.settle()
	var s: Dictionary = d.sites[0]
	_stand(room, (s.a + s.b) * 0.5 + Vector2(0, 60))
	jump = _live(room, 50.0)
	var held: int = d.hands.filter(func(n): return int(n.rt.site) == 0 and bool(n.rt.load)).size()
	ok(int(s.n[0]) + int(s.n[1]) + held == d.CRATES and int(s.n[0]) < d.CRATES and jump < 14.0, "crates move from one pallet to the other, none lost")
	_live(room, 130.0)
	var gang: Array = d.hands.filter(func(n): return int(n.rt.gang) == 0)
	ok(gang.all(func(n): return str(n.rt.at) in ["bar", "home"] and not n.rt.load) and gang.any(func(n): return str(n.rt.at) == "bar"), "the early gang is in the bar after its shift")
	ok(d.hands.filter(func(n): return int(n.rt.gang) == 1).all(func(n): return str(n.rt.at) == "work"), "the next one is at work")
	# cleaners and guards, day and night
	var on := func(k: String): return d.staff.filter(func(n): return str(n.duty.kind) == k and str(n.state) != "gone")
	ok(on.call("clean").size() == d.CLEANERS and on.call("guard").size() == d.PAIRS * 2, "cleaners and guards are about")
	var still: Array = []                  # (people far from you wait where they are, so look in on each)
	for n in on.call("clean") + on.call("guard"):
		var from: Vector2 = n.p
		_stand(room, from + Vector2(50, 0))
		_live(room, 20.0)
		if (n.p as Vector2).distance_to(from) <= 12.0:
			still.append(str(n.duty.kind))
	ok(still.size() <= 1, "and walk their rounds (stood still: %s)" % [still])
	ok(d.arms(on.call("clean")[0], true).begins_with("sweep"), "broom in hand")
	_at_hour(2.0)
	d.settle()
	ok(on.call("clean").size() == d.CLEANERS and d.arms(on.call("guard")[0], true) == "torch", "at night too, with a torch")
	ok(room.spots[0].any(func(q): return q.has("food")) and room.crowd.npcs.any(func(n): return n.has("bag")), "people eat, and carry their shopping")
	# someone you know
	var f: Dictionary = d.faces[0]
	g.S.routines.met[str(f.face_id)] = Routines.KNOWN - 1
	d.seen.clear()
	f.state = "idle"
	f.t = 9.0
	_stand(room, f.p + Vector2(30, 0))
	_live(room, 0.5)
	ok(f.has("hail") and d.arms(f, false).begins_with("wave"), "someone you keep meeting waves")
	_off()
	room = _enter("vharr_hive")
	ok(room.day == null, "the Swarm keeps no hours")
	_off()
	_at_hour(Routines.FIRST)

## Concord Prime: between areas they take the tube.
func test_day_tube():
	_at_hour(13.9)
	var room = _tube()
	var d = room.day
	ok(d.sites.size() == d.SITES and d.shops.size() >= 15, "the tube station keeps hours")
	var s: Dictionary = d.sites[0]
	_stand(room, (s.a + s.b) * 0.5 + Vector2(0, 60))
	var rode := {}
	for i in range(100):
		_live(room, 1.0)
		for n in d.hands:
			if str(n.rt.leg) == "ride":
				rode[n.rt.id] = true
	ok(not rode.is_empty(), "the gang rides to the bar (%d)" % rode.size())
	var gang: Array = d.hands.filter(func(n): return int(n.rt.gang) == 0 and int(n.rt.site) == 0)
	_live(room, 60.0)
	ok(gang.all(func(n): return str(n.rt.at) in ["bar", "home"]), "and gets there")
	_off()
	_at_hour(Routines.FIRST)

## Who runs a hangar deck (stations/hangar_staff.gd).
func test_hangar_staff():
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	g.S.current = g.db.capital_planet(g.db.system_by_key("free_port"))
	ex._swap(ex.HANGAR, {"wi": int(g.S.current), "bay": 0, "label": "TEST"})
	var room = ex.node
	var s = room.staff
	ok(s.posts.size() == room.BAYS and s.posts.all(func(a): return not room.blocked(a.p, 7.0)), "an attendant at every bay (%d)" % s.posts.size())
	ok(s.rounds.filter(func(n): return str(n.kind) == "guard").size() == 2 and s.rounds.any(func(n): return str(n.kind) == "clean"), "guards and cleaners on the walkway")
	var tr: Dictionary = room.traffic[0]
	tr.state = "parked"
	ok(not s.guiding(int(tr.bay)), "standing by")
	tr.state = "landing"
	ok(s.guiding(int(tr.bay)), "wands out when a ship comes in")
	tr.state = "parked"
	tr.wait = 999.0
	var from: Array = s.rounds.map(func(n): return n.p)
	for i in range(900):
		s.step(0.1)
	ok(range(from.size()).all(func(i): return (s.rounds[i].p as Vector2) != from[i] and not room.blocked(s.rounds[i].p, 3.0)), "they keep moving")
	_off()

## The open area past a hangar's walkway (stations/deck_south.gd): each style has
## its own at every size, all of it can be walked to, and home has none.
func test_hangar_south():
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	var KIT: Dictionary = preload("res://src/stations/lift_car.gd").KIT
	for region in ["concord", "clans", "swarm", "free_port", "colony", "syndicate"]:
		for size in (["S_pad", "M"] if region != "colony" else ["S_pad", "M", "L", "XL"]):
			ex._swap(ex.HANGAR, {"wi": int(g.S.current), "bay": 0, "label": "TEST", "region": region, "size": size})
			var room = ex.node
			var s = room.south
			var at := "%s, %s" % [region, size]
			if s == null:
				ok(false, "%s: something lies south" % at)
				continue
			ok(s.style == KIT[region] and s.tiles.size() > 300, "%s: an own area (%d tiles)" % [at, s.tiles.size()])
			ok(s.tiles.keys().all(func(q): return q.x >= 0 and q.x < room.W), "%s: within the deck" % at)
			ok(s.shut <= 12, "%s: hardly any of it is cut off (%d tiles)" % [at, s.shut])
			var gone := {}
			for q in s.pcs + s.plates:
				if not room.vox.has_sprite(str(q[0])):
					gone[q[0]] = true
			ok(gone.is_empty(), "%s: every piece has its model (%s)" % [at, str(gone.keys())])
			ok(room.blocked(Vector2(-10, (room.H + 3) * 24.0), 5.0) and room.blocked(Vector2(room.W * 12.0, room.end_y() + 12.0), 5.0), "%s: nobody walks out into space" % at)
			ok(range(20).all(func(_i): return not room.blocked(room.rand_spot(), 8.0)), "%s: the crew can walk there" % at)
	ex._swap(ex.HANGAR, {"wi": int(g.S.current), "bay": 0, "label": "TEST", "home": true})
	ok(ex.node.south == null, "your own hangar ends at its walkway")
	_off()

## People stand and talk by twos, threes and fours on every kind of deck.
func test_circles():
	_at_hour(13.0)
	for key in ["haven", "concord_prime"]:
		var room = _enter(key)
		var sizes := {}
		var mixed := 0
		var wrong := 0
		var share := 0.0
		var turns := 0
		_stand(room, room.crowd.floors[0][0].p)
		for i in range(900):
			room.t += 0.1
			room.crowd.step(0.1, 0)
			if i % 60:
				continue
			var seen: Array = []
			var there := 0
			var about: int = room.crowd.floors[0].filter(func(n): return str(n.state) != "gone").size()
			for n in room.crowd.floors[0]:
				var c = n.get("ring")
				if c == null:
					wrong += int(str(n.state) == "talk" and float(n.get("chat_t", 0.0)) > 1.0)
					continue
				wrong += int(not c.who.any(func(m): return is_same(m, n)) or c.who.size() < 2 or c.who.size() > 4 or str(n.state) == "gone")
				there += int(str(n.state) == "talk")
				if seen.any(func(q): return is_same(q, c)):
					continue
				seen.append(c)
				sizes[c.who.size()] = int(sizes.get(c.who.size(), 0)) + 1
				var first: String = room.crowd.people(c.who[0])
				mixed += int(c.who.any(func(m): return room.crowd.people(m) != first))
			share += float(there) / about
			turns += 1
		ok(sizes.size() == 3 and mixed > 0, "%s: twos, threes and fours stand talking, peoples mixed (%s, %d mixed, %d%% of everyone)" % [key, sizes, mixed, roundi(share / turns * 100.0)])
		ok(wrong == 0, "nobody talks to someone who isn't there (%d)" % wrong)
		_off()

## The familiar faces: the same people every visit, who say hello.
func test_regulars():
	_at_hour(9.0)
	g.S.routines = g.routines.store_default()
	var names: Array = []
	for visit in range(2):
		var room = _enter("free_port")
		var r = room.regulars
		ok(r != null and r.all.size() == 4, "a station has four regulars")
		var who: Array = r.all.map(func(n): return str(n.regular.name))
		if visit == 0:
			names = who
			ok(r.all.map(func(n): return room.crowd.people(n)) == ["human", "oruun", "thessil", "human"], "of all three peoples")
			ok(r.all.all(func(n): return not n.haunt.is_empty() and str(n.state) == "act"), "each in their own corner")
		else:
			ok(who == names, "the same ones when you come back (%s)" % [names])
		var n: Dictionary = r.all[1]
		_stand(room, n.p + Vector2(30, 0))
		n.vis = true
		r.greeted.clear()
		for m in r.all:
			if not is_same(m, n):
				r.greeted[m.regular.id] = true
		r.step(0.1, room.player.p, true)
		ok(not n.has("hail"), "not while you are busy")
		r.step(0.1, room.player.p, false)
		ok(n.has("hail") and room.talk.greeting() and is_same(room.talk.cur.who, n) and room.crowd._hands(n, false).begins_with("wave"), "one waves and says: %s" % str(room.talk.cur.get("line", "")))
		ok(g.routines.met(str(n.regular.id)) == visit + 1, "and remembers you")
		ok(str(g.crew.person(room, n).name) == str(n.regular.name), "they go by that name when you talk to them")
		_off()
	var Reg = load("res://src/stations/regulars.gd")
	for place in range(40):
		for c in Reg.cast("x:%d" % place, {"oruun": 0.1, "thessil": 0.1}):
			for t in [1, 2, 3, 4, 5, 6, 7, 8]:
				var x = Reg.new(g, "x", null, Callable())
				var s: String = x.line(c, t)
				if s.contains("{") or s == "":
					ok(false, "a hello with a gap: " + s)
	var hive = _enter("vharr_hive")
	ok(hive.regulars == null, "nobody greets you among the Swarm")
	_off()
	g.S.routines = g.routines.store_default()

## Whoever keeps a shop or sweeps a stretch is the same person every visit.
func test_roster():
	g.S.routines = g.routines.store_default()
	var first := {}
	for visit in range(2):
		_at_hour(9.0)
		var room = _enter("free_port")
		var r = room.roster
		var who := {}
		for x in room.day.shops:
			for n in x.staff:
				who[r.id_of(n)] = [r.called(n), str(n.folk.head), int(n.folk.cloth)]
		for n in r._cleaners():
			who[r.id_of(n)] = [r.called(n), str(n.folk.head), (n.duty.own as Vector2).round()]
		if visit == 0:
			first = who
			ok(who.size() >= 24 and r._cleaners().size() == room.day.CLEANERS, "shopkeepers and cleaners have a post each (%d)" % who.size())
		else:
			ok(who == first, "the same people in the same places when you come back")
		var x := _shop_of(room, "law")
		var k: Dictionary = x.k
		var id: String = r.id_of(k)
		ok(id == str(x.staff[int(x.on)].rt.id) and r.called(k) == r.called(x.staff[int(x.on)]), "whoever is on duty is behind the counter")
		ok(r.pal(k) == r.called(x.staff[1 - int(x.on)]).get_slice(" ", 0), "and knows who has the other shift")
		k = _shop_of(room, "yard").k
		id = r.id_of(k)
		for q in room.keepers:
			q["inside"] = is_same(q, k)
		r.greeted.clear()
		r.step(0.1, k.p, true)
		ok(not room.talk.greeting(), "nothing while you are busy")
		r.step(0.1, k.p, false)
		ok(room.talk.greeting() and is_same(room.talk.cur.who, k) and room.talk.tag == r.called(k), "%s says: %s" % [room.talk.tag, room.talk.cur.get("line", "")])
		ok(g.routines.met(id) == visit + 1, "and remembers you")
		room.talk._end()
		r.step(0.1, k.p, false)
		ok(not room.talk.greeting(), "once a visit")
		if visit == 0:
			r.bought(k, 90000.0)
			ok(r.last_of(id) == r.BIG and r.mood(k, 4) == "big" and r.mood(k, 5) == "friend", "a big sale isn't forgotten")
			r.looked(k)
			ok(r.mood(k, 4) == "looked", "nor is leaving with nothing")
		# a cleaner stops for you
		var c: Dictionary = r._cleaners()[0]
		_stand(room, c.p + Vector2(20, 0))
		c.vis = true
		for q in room.keepers:
			q["inside"] = false
		for m in r._staff() + r._cleaners():
			if not is_same(m, c):
				r.greeted[r.id_of(m)] = true
		r.step(0.1, room.player.p, false)
		ok(c.has("hail") and room.talk.tag == r.called(c) and room.day.arms(c, false).begins_with("wave"), "a cleaner says: %s" % str(room.talk.cur.get("line", "")))
		var d: Dictionary = {"kind": "person", "n": c, "c": g.crew.person(room, c)}
		ok(str(d.c.name) == r.called(c), "they go by that name when you talk to them")
		room.talk._end()
		preload("res://src/ui/crew_ui.gd").talk_to(g, room, d)
		ok(room.talk.greeting() and room.modal == null, "and have work already")
		var day_one: String = r.called(c)
		_at_hour(23.0)
		room.day.settle()
		ok(r.called(c) != day_one and r.pal(c) == day_one.get_slice(" ", 0), "somebody else sweeps at night")
		for m in r._staff() + r._cleaners() + room.keepers:
			for asked in [false, true]:
				for times in range(1, 9):
					for sc in [false, true]:
						m["scared"] = sc
						var s: String = r.line(m, times, asked)
						if s == "" or s.contains("{"):
							ok(false, "a hello with a gap: " + s)
			m.erase("scared")
		_off()
	ok(_enter("vharr_hive").roster == null, "nobody introduces themselves among the Swarm")
	_off()
	g.S.routines = g.routines.store_default()
	_at_hour(Routines.FIRST)

## Gallows Rock lives by night: the same day, turned round.
func test_day_den():
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	var wi: int = g.universe.station_planet(g.universe.outlaw_si())
	g.S.current = wi
	_at_hour(12.5)
	ex._swap(ex.DEN, {"wi": wi, "style": "den", "label": "GALLOWS ROCK"})
	var room = ex.node
	var d = room.day
	var about := func(): return room.crowd.npcs.filter(func(n): return not n.has("rt") and str(n.state) != "gone").size()
	var noon: int = about.call()
	ok(d != null and d.sites.is_empty() and d.shops.size() >= 8, "the outlaw port has hours, and no dock work")
	ok(int(_shop_of(room, "haulers").on) == -1 and _shop_of(room, "haulers").k.has("away") and int(_shop_of(room, "bar").on) >= 0, "a counter is empty at noon, the bar never is")
	_at_hour(23.0)
	d.settle()
	ok(noon * 2 < int(about.call()), "the halls fill up at night (%d at noon, %d at night)" % [noon, about.call()])
	ok(d.shops.filter(func(s): return bool(s.shut)).size() <= 1, "and nearly every counter is open then")
	# a keeper goes home while you watch: out of the shop, to the lift
	var y := _shop_of(room, "armour")
	_at_hour(9.95)
	d.settle()
	room.enter_floor(int(y.k.fl))
	_stand(room, y.door + Vector2(60, 0))
	ok(int(y.on) == 0, "a counter is still open in the morning")
	var jump := 0.0
	for i in range(500):
		var was: Vector2 = y.staff[0].p
		var there := str(y.staff[0].state) != "gone"
		g.S.play_time += 0.1
		room.t += 0.1
		room.crowd.step(0.1, room.fl)
		d.step(0.1)
		if there and str(y.staff[0].state) != "gone" and y.staff[0].vis:
			jump = maxf(jump, was.distance_to(y.staff[0].p))
	ok(int(y.on) == -1 and y.shut and jump < 14.0, "then its keeper walks out (%.1f)" % jump)
	ok(range(room.crowd.floors.size()).all(func(f): return room.crowd.floors[f].all(func(n): return int(n.fl) == f)), "and everyone is on the floor they are listed on")
	_off()
