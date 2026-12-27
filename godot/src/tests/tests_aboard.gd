extends RefCounted
## Walking around aboard the motherships and war bases (stations/mother_deck.gd
## on deck_room.gd). Run with the headless suite in tests.gd.

const Grid := preload("res://src/stations/deck_grid.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Desk := preload("res://src/stations/mother_desk.gd")
const T := 24.0
const SHIPS := ["ship:concord", "ship:vharr", "ship:rust", "base:concord", "base:vharr", "base:rust"]

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_grid, test_decks, test_way_in, test_shops, test_traders, test_desks, test_map]

func ok(c: bool, what: String):
	t.ok(c, what)

func _aboard(id: String):
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	var m: Dictionary = g.mothers.by_id(id)
	g.S.current = int(m.wi)
	var o: Dictionary = g.mothers.dock_opts(id)
	o["wi"] = int(m.wi)
	ex._swap(ex.MOTHER, o)
	return ex.node

func _off():
	g.exchange._unmount()
	g.S.current = 0

## Where you can walk on floor f from p, on a 6 wu lattice.
func _walk(room, p: Vector2) -> Dictionary:
	var step := 6.0
	var a := Vector2i((p / step).round())
	var seen := {a: true}
	var q: Array = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and not room.blocked(Vector2(n) * step, 7.0):
				seen[n] = true
				q.append(n)
	return seen

func _near(seen: Dictionary, p: Vector2, r: float) -> bool:
	var c := Vector2i((p / 6.0).round())
	var k := ceili(r / 6.0)
	for y in range(-k, k + 1):
		for x in range(-k, k + 1):
			if Vector2(x, y).length() * 6.0 < r and seen.has(c + Vector2i(x, y)):
				return true
	return false

func test_grid():
	var gr := Grid.new(12, 10)
	gr.from_mask([
		"............",
		".aaaaaaaa...",
		".aaaaaaaa...",
		"...^^.......",
		"...^^.......",
		".bbbbbbbbbb.",
		".bbbbbbbbbb."], {"a": {"z": 36.0, "tile": "up", "place": "Up"}, "b": {"z": 0.0, "tile": "low"}})
	ok(gr.at(1, 1) == Grid.FLOOR and gr.at(0, 0) == Grid.VOID and gr.at(3, 3) == Grid.STAIR, "a mask makes floor, gaps and stairs")
	ok(gr.height(Vector2(2, 1.5)) == 36.0 and absf(gr.height(Vector2(3.5, 4.0)) - 18.0) < 0.1, "stairs climb between the two heights")
	ok(gr.reach(1, 6).size() == gr.count() and not gr.open(3, 3, Grid.W), "you climb by the stairs, not off their side")
	ok(gr.place(1, 1) == "Up" and gr.model(1, 5) == "low", "tiles know their place and model")

func test_decks():
	for id in SHIPS:
		var room = _aboard(id)
		ok(room != null and room.has_method("make_plan"), "%s has decks of her own" % id)
		for l in room.lifts:
			var seen := _walk(room, (l.p as Vector2) + Vector2(0, 1.2 * T))
			var f := int(l.fl)
			for k in room.lifts:
				if int(k.fl) == f:
					ok(_near(seen, k.p + Vector2(0, 1.2 * T), 22.0), "%s: the lift %s can be walked to from %s" % [id, k.label, l.label])
			for d in room.displays:
				if int(d.fl) == f:
					ok(_near(seen, d.get("ap", d.p + Vector2(0, 10)), room.REACH - 2.0), "%s: you can reach the %s %s" % [id, d.item.kind, d.item.key])
			for z in range(Items.ZONES.size()):
				if room.zone_open(z) and room.zone_floor(z) == f:
					var r: Rect2 = room.shop_rect(z)
					var south: bool = room.base_z(r.get_center()) > 0.0
					var front := Vector2(r.get_center().x, r.end.y + 0.9 * T if south else r.position.y - 0.9 * T)
					ok(_near(seen, front, 18.0) and _near(seen, r.get_center(), 60.0), "%s: the way into the %s is clear" % [id, Items.ZONES[z].id])
			# nothing of the floor is cut off
			var gr = room.FLOORS[f].grid
			var lost := 0
			for y in range(gr.h):
				for x in range(gr.w):
					if gr.at(x, y) == Grid.FLOOR and not room.blocked(room.at(f, x + 0.5, y + 0.5), 7.0) and not _near(seen, room.at(f, x + 0.5, y + 0.5), 13.0):
						var shop := false
						for z in range(Items.ZONES.size()):
							shop = shop or (room.zone_open(z) and room.zone_floor(z) == f and room.shop_rect(z).has_point(room.at(f, x + 0.5, y + 0.5)))
						lost += 0 if shop else 1        # behind a counter
			ok(lost <= 3, "%s: all of %s can be walked (%d tiles cut off)" % [id, room.FLOORS[f].name, lost])
		for nm in ["pad", "core_base", "core", "engine", "column", "banner", "garden", "war_table", "holo", "helm", "dais", "chair", "glass", "glass_side", "table", "stall_0", "stall_1"]:
			ok(ResourceLoader.exists("res://assets/voxel/%s.png" % room.md(nm)), "%s: model %s is there" % [id, nm])
		for m in room.deck.marks:
			if str(m[0]) in ["home", "stall", "pod"]:
				ok(ResourceLoader.exists("res://assets/voxel/%s.png" % room.md("%s_%d" % [m[0], int(m[4])])), "%s: %s %d is there" % [id, m[0], int(m[4])])
		if room.deck.outside.has("rim"):
			ok(ResourceLoader.exists("res://assets/voxel/%s.png" % room.deck.outside.plate), "%s: its hull plate is there" % id)
		for k in range(int(room.deck.outside.get("pieces", 0))):
			ok(ResourceLoader.exists("res://assets/voxel/%s_%d.png" % [room.deck.outside.model, k]), "%s: hull piece %d is there" % [id, k])
		ok(room.crowd.npcs.size() > 10, "%s: there are people about" % id)
	_off()

func test_way_in():
	var ex = g.exchange
	var m: Dictionary = g.mothers.by_id("ship:concord")
	g.S.current = int(m.wi)
	var pt: Dictionary = g.mothers.ports(int(m.wi)).filter(func(q): return str(q.mother) == "ship:concord")[0]
	g.S.player = pt.entry
	ok(ex.dock(pt) and ex.in_hangar(), "you land in her hangar")
	ok(ex.to_concourse() and ex.node.has_method("make_plan") and ex.node.fac == "concord", "and the lift comes out on her harbour deck")
	var room = ex.node
	ok(room.player.p.distance_to(room.hangar_lift().p) < 60.0, "by the lift from your berth")
	ok(g.reputation.station_faction(g.reputation.here()) == "concord", "aboard, her fleet's word is law")
	room.ride(1)
	ok(room.fl == 1 and room.floor_of(room.player.p) == 1 and not room.blocked(room.player.p, 6.0), "the other lift goes up to the command deck")
	room.ride(0)
	ok(room.fl == 0, "and back down")
	room.near = {"kind": "lift", "p": room.hangar_lift().p, "to": -1}
	room.leave()
	for i in range(200):
		if ex.in_hangar():
			break
		ex._process(0.05)
	ok(ex.in_hangar(), "the berth lift goes down to your ship")
	_off()
	ok(g.reputation.aboard() == "", "back outside the system's own rules hold")

func test_shops():
	for id in ["ship:concord", "ship:vharr", "ship:rust"]:
		var room = _aboard(id)
		var fac := str(room.fac)
		var guns: Array = room.items.stock("guns").filter(func(i): return i.kind == "gun").map(func(i): return i.key)
		ok(guns == room.items.GUNS[fac] and guns.all(func(k): return g.personal.WEAPONS.has(k)), "%s sells its soldiers' guns" % fac)
		var food: Array = room.items.stock(room.items.MESS[fac])
		ok(food[0].key == room.items.DISH[fac] and g.personal.FOODS.has(food[0].key), "%s cooks its own dish" % fac)
		var a: Array = room.items.stock("armour")
		ok(a.any(func(i): return i.kind == "suitset" and i.key == g.wranks.ARMOUR[fac]) != g.wranks.given(fac), "%s shows its own armour, unless it is only given" % fac)
		for z in room.deck.shops:
			for i in room.items.stock(z):
				ok(str(room.items.info(i).name) != "", "%s: a name for %s %s" % [id, i.kind, i.key])
	_off()

## Every move of a shopkeeper has a frame for the Vharr's traders; the Clans' are people with names.
func test_traders():
	var room = _aboard("ship:vharr")
	var k: Dictionary = room.keepers[0]
	var bad: Array = []
	for st in room.Shopkeep.LAST.keys() + ["point", "lean", "idle", "hup"]:
		k["state"] = st
		for i in range(20):
			k["st"] = i * 0.1
			room.t = i * 0.7
			if not FileAccess.file_exists("res://assets/voxel/%s.json" % (room.HiveLook.KEEPER + room.HiveLook.pose(k, room.t))):
				bad.append([st, room.HiveLook.pose(k, room.t)])
	ok(bad.is_empty(), "a Vharr trader has a frame for everything it does %s" % [bad])
	ok(room.roster == null, "and doesn't give a name")
	var looks: Array = []
	for visit in range(2):
		room = _aboard("ship:rust")
		looks.append(room.keepers.map(func(q): return [room.roster.called(q), room.keeper_who(q).head]))
	ok(looks[0] == looks[1] and looks[0].size() >= 4, "the Clans' shopkeepers are the same people every visit")
	_off()

func test_desks():
	var room = _aboard("ship:concord")
	g.S.credits = 1e6
	for i in range(g.db.data.HULLS.size()):
		if g.pay.rank() < 3:
			g.S.hull_owned = [0, i]
			g.S.hull_id = i
			g.ship.compute()
	# the harbour master
	room.near = {"item": {"kind": "harbour", "key": ""}, "info": {}, "p": room.player.p, "zone": 0}
	room.interact()
	ok(room.modal is Desk.Harbour, "the harbour master answers")
	room.modal.close()
	# the war table: only this fleet's work
	room.near = {"item": {"kind": "war_table", "key": ""}, "info": {}, "p": room.player.p, "zone": 0}
	room.interact()
	ok(room.modal is Desk.WarTable and room.modal.jobs().all(func(e): return str(e.fac) == "concord"), "the war table has this fleet's work alone")
	room.modal.tab = "front"
	room.modal.rebuild()
	ok(room.modal.box.get_child_count() > 5, "and shows the front")
	room.modal.close()
	# the admiral's orders grow with your rank
	ok(Desk.order_count(0) == 1 and Desk.order_count(4) > Desk.order_count(1), "a higher war rank gets more orders")
	var si: int = g.mothers.by_id("ship:concord").si
	g.gsim.gs().contested[str(si)] = {"att": "vharr", "def": "concord", "s": 90.0, "from": 0, "t": 0.0}
	room.near = {"item": {"kind": "admiral", "key": ""}, "info": {}, "p": room.player.p, "zone": 0}
	room.interact()
	ok(room.modal is Desk.Admiral, "the admiral speaks to you")
	var list: Array = room.modal.list
	ok(list.all(func(o): return str(o.faction) == "concord" and o.order), "with orders from her own fleet")
	if not list.is_empty():
		var o: Dictionary = list[0]
		var n: int = g.S.contracts.active.size()
		var why: String = Desk.take(g, o)
		ok(why == "" and g.S.contracts.active.size() == n + 1, "you can take one (%s)" % why)
		ok(Desk.orders(g, "concord").all(func(q): return q.cbase != o.cbase), "and she doesn't hand out the same one twice")
	else:
		ok(false, "there is an order when her fleet is under attack")
	room.modal.close()
	g.gsim.gs().contested.erase(str(si))
	_off()

func test_map():
	var A = g.area_map
	var room = _aboard("base:rust")
	var info: Dictionary = A.current()
	ok(not info.is_empty() and info.floors.size() == 2 and info.title == "CHAINROCK", "the map shows her two decks")
	ok(info.floors[0].rooms.size() == room.deck.shops.size(), "with every shop")
	ok(info.floors[1].pois.any(func(p): return p.name == "War table"), "the war table and the admiral are marked")
	room.enter_floor(1)
	ok(int(A.current().fl) == 1, "and it follows you up")
	_off()

