extends RefCounted
## The great stations inside (stations/station_deck.gd): one deck each, in the
## shape the station has from space. Run with the headless suite in tests.gd.

const Plans := preload("res://src/stations/station_plans.gd")
const Shapes := preload("res://src/stations/station_shapes.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Dock := preload("res://src/stations/exchange_dock.gd")
const Signs := preload("res://src/stations/shop_signs.gd")
const LairDeck := preload("res://src/stations/lair_deck.gd")
const MotherDeck := preload("res://src/stations/mother_deck.gd")
const FS := preload("res://src/factions/faction_style.gd")
const T := 24.0
const STEP := 6.0
const SYSTEMS := {"concord_prime": "concord", "clan_hold": "clans", "vharr_hive": "swarm", "free_port": "free_port", "haven": "", "narrows": ""}

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_plans, test_decks, test_trams, test_docks, test_map, test_shop_signs]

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
	for sh in Shapes.SHAPES:
		if not Plans.PLANS.has(sh):
			bad.append(sh)
			continue
		var pl: Dictionary = Plans.PLANS[sh]
		for z in Items.ZONES:
			if not pl.shops.has(str(z.id)):
				bad.append("%s: no %s" % [sh, z.id])
			elif str(pl.shops[str(z.id)][2]) != str(z.row):
				bad.append("%s: %s opens the wrong way" % [sh, z.id])
		for i in range(Dock.DOCKS.size()):
			var d: Array = Shapes.SHAPES[sh].docks[i]
			var from: Vector2 = Vector2(pl.docks[i][0], pl.docks[i][1]) * Plans.K + Vector2(pl.at[0], pl.at[1])
			if absf(angle_difference(deg_to_rad(float(pl.docks[i][2])), deg_to_rad(float(d[0])))) > 0.01 or from.distance_to(Vector2(d[1], d[2])) > 60.0:
				bad.append("%s: dock %d is not where it is outside" % [sh, i])
	ok(Plans.PLANS.size() == Shapes.SHAPES.size() and bad.is_empty(), "all %d station shapes have a deck plan %s" % [Shapes.SHAPES.size(), str(bad)])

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
			var q: Vector2 = room.dock_point(i, 2.6) * T
			if not _near(seen, q, 40.0):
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

## Every shop, gun house and fleet shop has a sign to hang and its name to set
## in the floor, and a deck puts up one for each shop that is open.
func test_shop_signs():
	var names: Array = ["LOCAL WORKSHOP"]
	for z in Items.ZONES:
		if str(z.id) != "guns":          # it trades under its house's name
			names.append(str(z.name))
	for h in Items.GunData.HOUSES:
		names.append(str(Items.GunData.HOUSES[h].name))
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
	room = _enter("ember_verge")          # Medi-Spark backs onto Rustbanner Systems here
	var med: Rect2 = room.shop_rect(Items.zone_index("pharmacy"))
	var sys: Array = room.shop_signs.all.filter(func(s): return s.nm == "vx_sg_rustbanner_systems")
	ok(sys.size() == 1 and room.shop_signs.aside(sys[0], med.get_center()) and not room.shop_signs.aside(sys[0], sys[0].p + Vector2(0, 60)), "a sign steps aside while you are in the shop behind it")
	_off()
