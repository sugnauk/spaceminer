extends RefCounted
## The criminal bases (galaxy/dens.gd, stations/lair_deck.gd): hidden until
## found, the deck, the boss's table, the vats, the work and what she cooks.
## Run with the headless suite in tests.gd.

const Grid := preload("res://src/stations/deck_grid.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Desk := preload("res://src/stations/lair_desk.gd")
const T := 24.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_found, test_docking, test_deck, test_market, test_table, test_vats, test_rival_lab, test_raid, test_cooked]

func ok(c: bool, what: String):
	t.ok(c, what)

func _aboard(id: String):
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	var m: Dictionary = g.dens.one(id)
	g.S.current = int(m.wi)
	var o: Dictionary = g.dens.dock_opts(id)
	o["wi"] = int(m.wi)
	ex._swap(ex.LAIR, o)
	return ex.node

func _off():
	g.exchange._unmount()
	g.S.current = 0

func _rank(org: String, r: int):
	g.orgs.change(org, 3000.0 * r)
	while g.orgs.rank(org) > r:
		g.orgs.change(org, -20.0)
	ok(g.orgs.rank(org) == r, "%s rates you %d" % [org, r])

func test_found():
	t.fresh()
	for id in g.dens.DENS:
		var m: Dictionary = g.dens.one(id)
		ok(int(m.si) >= 0 and not g.dens.found(id), "%s is out there and nobody has told you" % id)
		ok(g.dens.known_in(int(m.si)).is_empty(), "so no chart has a mark for it")
		g.dens.on_ping(int(m.wi), g.dens.pos(id) + Vector2(90000, 0), 500.0)
		ok(not g.dens.found(id), "a scan far away finds nothing")
		g.dens.on_ping(int(m.wi), g.dens.pos(id) + Vector2(800, 0), 900.0)
		ok(g.dens.found(id) and g.dens.known_in(int(m.si)).size() == 1, "one close by does")
		ok(g.codex.is_unlocked("den_" + id), "and the codex has its page")
	t.fresh()
	ok(not g.dens.found("kitchens"), "a new game forgets it")
	g.dens.ask_around()
	ok(not g.dens.found("kitchens"), "a stranger isn't told")
	g.smuggling.st().met["quill"] = true
	g.smuggling.st().trust["quill"] = 4
	g.dens.ask_around()
	ok(g.dens.found("kitchens"), "a contact who trusts you gives it away")

func test_docking():
	t.fresh()
	g.dens.find("kitchens")
	var m: Dictionary = g.dens.one("kitchens")
	var ps: Array = g.dens.ports(int(m.wi))
	ok(ps.size() == 1 and str(ps[0].lair) == "kitchens", "found, it has a dock")
	ok((ps[0].entry as Vector2).x > (ps[0].door as Vector2).x and (ps[0].bay as Vector2).x < (ps[0].door as Vector2).x, "you fly in from outside the mouth to the berth inside")
	ok(g.dens.refusal("kitchens") == "", "a stranger may dock")
	g.orgs.change("cinder_hand", -5000.0)
	ok(g.dens.hostile("kitchens") and g.dens.refusal("kitchens") != "", "an enemy may not")

## Where you can walk from p, on a 6 wu lattice.
func _walk(room, p: Vector2) -> Dictionary:
	var a := Vector2i((p / 6.0).round())
	var seen := {a: true}
	var q: Array = [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and not room.blocked(Vector2(n) * 6.0, 7.0):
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

func test_deck():
	t.fresh()
	var room = _aboard("kitchens")
	ok(room != null and room.lair == "kitchens", "you can walk aboard")
	ok(g.dens.aboard() == "kitchens" and room.fence, "with a black market, whatever the law outside says")
	var seen := _walk(room, (room.lifts[0].p as Vector2) + Vector2(0, 1.2 * T))
	for d in room.displays:
		ok(_near(seen, d.get("ap", d.p + Vector2(0, 10)), room.REACH - 2.0), "you can reach the %s %s" % [d.item.kind, d.item.key])
	for z in range(Items.ZONES.size()):
		if room.zone_open(z):
			ok(_near(seen, room.shop_rect(z).get_center(), 60.0), "and walk into the %s" % Items.ZONES[z].id)
	ok(_near(seen, room.at(0, 54, 18.4), 10.0) and room.base_z(room.at(0, 54, 18.4)) > 20.0, "the gantry takes you over the big vat")
	var gr = room.FLOORS[0].grid
	ok(gr.reach(70, 40).size() == gr.count(), "no floor is cut off")
	for q in room.posts:
		ok(gr.at(int(q.p.x / T), int(q.p.y / T)) != Grid.VOID and ResourceLoader.exists("res://assets/voxel/%s.json" % q.model), "a guard stands on the deck at %s" % str(q.p / T))
	# they watch you and go quiet
	room.player.p = room.boss + Vector2(0, 60)
	room._process(0.05)
	ok(room.greeted, "the boss speaks when you come to the table")
	room.crowd.floors[0][0].p = room.player.p + Vector2(20, 0)
	room._process(0.05)
	ok(room.hush, "people stop talking when you are close")
	_off()

func test_market():
	t.fresh()
	g.S.current = int(g.dens.one("kitchens").wi)
	var out := {}
	for k in g.contraband.GOODS:
		out[k] = g.contraband.price(k)
	var room = _aboard("kitchens")
	ok(g.contraband.black_market(), "the black market is open")
	for k in g.contraband.GOODS:
		var up: float = g.contraband.price(k) / maxf(1.0, float(out[k]))
		ok(up > 1.2 if k in g.dens.DENS.kitchens.goods else up < 1.05, "%s: its own goods fetch more here and no others (%.2f)" % [k, up])
	var own: Array = room.items.stock("food2")
	ok(own.size() == 4 and own.all(func(i): return i.key in g.boosts.COOKED and str(room.items.info(i).name) != ""), "the stim shop sells only what the house cooks")
	for i in own:
		ok(ResourceLoader.exists("res://assets/voxel/vx_boost_%s.json" % i.key), "%s has a model" % i.key)
	for z in room.deck.shops:
		for i in room.items.stock(z):
			ok(str(room.items.info(i).name) != "", "a name for %s %s" % [i.kind, i.key])
	_off()
	var plain = Items.new(g)
	for z in ["food2", "rations", "pharmacy"]:
		ok(not plain.stock(z).any(func(i): return i.key in g.boosts.COOKED), "no other shop has them (%s)" % z)

func test_table():
	t.fresh()
	var room = _aboard("kitchens")
	room.near = {"item": {"kind": "slake", "key": ""}, "info": {}, "p": room.player.p, "zone": 0}
	room.interact()
	ok(room.modal is Desk.Table, "she has you sit down")
	for tab in room.modal.kiosk_tabs():
		room.modal.pick_tab(str(tab[0]))
		ok(room.modal.box.get_child_count() > 3, "%s has something to say" % tab[1])
	room.modal.close()
	var list: Array = g.dens.offers("kitchens")
	ok(list.size() == 2 and str(list[0].kind) == "plunder" and str(list[1].kind) == "rivallab", "a raid and a lab to burn for a stranger")
	ok(g.dens.offers("kitchens") == list, "the same two while you think about it")
	var near: Dictionary = g.galaxy.local(int(g.dens.one("kitchens").si))
	for o in list:
		ok(near.has(g.db.system_of(int(o.planet))), "%s: no more than two jumps away" % o.kind)
	var o: Dictionary = list[1]
	ok(g.dens.take("kitchens", o) == "" and g.S.contracts.active.has(o) and g.dens.offers("kitchens").size() == 1, "taken, it leaves the table")
	ok(g.smuggling.met("quill"), "you have met her fixer")
	_rank("cinder_hand", 4)
	g.dens.slips = {}
	ok(g.dens.offers("kitchens").size() == 4, "people she rates get more")
	# every greeting fits what you have done
	var said := {Desk.greeting(g): true}
	g.S.stats["ships_destroyed"] = 60
	said[Desk.greeting(g)] = true
	g.orgs.change("cinder_hand", -5000.0)
	said[Desk.greeting(g)] = true
	ok(said.size() >= 2, "she has heard about you")
	_off()

func test_vats():
	t.fresh()
	_aboard("kitchens")
	var hold: Dictionary = g.merchant.st().hold
	g.S.credits = 1e6
	ok(g.dens.cook("kitchens", "driftmoss") == 0, "nothing in, nothing out")
	hold["biomass"] = 40
	hold["volatiles"] = 40
	hold["meds"] = 40
	ok(g.dens.cook_lock("kitchens", "burnrush") != "" and g.dens.cook("kitchens", "burnrush") == 0, "her best isn't for strangers")
	var have := int(g.contraband.st().hold.get("driftmoss", 0)) + int(g.contraband.st().hidden.get("driftmoss", 0))
	var fee: float = g.dens.cook_fee("kitchens", "driftmoss")
	var n: int = g.dens.cook("kitchens", "driftmoss")
	ok(n > 0 and int(hold.biomass) == 40 - 2 * n, "two biomass make a unit")
	ok(int(g.contraband.st().hold.get("driftmoss", 0)) + int(g.contraband.st().hidden.get("driftmoss", 0)) == have + n, "and it lands in your hold")
	ok(is_equal_approx(float(g.S.credits), 1e6 - fee * n), "for her cut")
	ok(fee < g.contraband.price("driftmoss"), "it sells for more than she takes")
	var cap: int = g.dens.VAT_CAP[g.dens.rank("kitchens")]
	ok(g.dens.vat_left("kitchens") == cap - n, "the batch fills the vats")
	g.S.play_time = float(g.S.get("play_time", 0.0)) + g.dens.VAT_T + 1.0
	ok(g.dens.vat_left("kitchens") == cap, "until it is off the heat")
	_rank("cinder_hand", 4)
	ok(g.dens.cook_fee("kitchens", "driftmoss") < fee and g.dens.vat_left("kitchens") > cap and g.dens.cook_lock("kitchens", "burnrush") == "", "she takes less and cooks more for people she rates")
	_off()

func _start(kind: String) -> Dictionary:
	t.fresh()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	for w in g.S.worlds:
		w.warships = []
	g.S.current = int(g.dens.one("kitchens").wi)
	var o: Dictionary = {}
	for i in range(20):
		o = g.dens.job("kitchens", kind)
		if g.jobs.lock_text(o) == "":
			break
	g.dens.slips = {"kitchens": {"t": 0.0, "list": [o], "S": g.S}}
	ok(g.dens.take("kitchens", o) == "", "%s taken" % kind)
	g.rocks.ensure(int(o.planet))
	g.S.current = int(o.planet)
	g.S.player = (o.site as Vector2) + Vector2(3000, 0)
	g.S.velocity = Vector2.ZERO
	_step(0.1)
	return o

func _step(secs: float):
	for i in range(maxi(1, int(secs / 0.1))):
		g.jobs.step(int(g.S.current), g.S.player, 0.1)

func _kill(o: Dictionary, s: Dictionary):
	if g.combat.hit(int(o.planet), s, 99999.0):
		g.combat.destroy(int(o.planet), s)

func test_rival_lab():
	var o := _start("rivallab")
	var rigs: Array = o.spots.map(func(sp): return g.combat.find(g.S.worlds[int(o.planet)], int(sp.ship)))
	ok(rigs.size() == int(o.need) and rigs.all(func(s): return str(s.model) == g.sjobs.LAB and float(s.sub.weapons) == 0.0), "the rigs are there and don't shoot")
	ok(ResourceLoader.exists("res://assets/voxel/%s.json" % g.sjobs.LAB), "with a model")
	var guards: Array = g.sjobs.ships(o).filter(func(s): return s.get("watch", false))
	ok(guards.size() >= 2, "with guns round them")
	var w0: float = g.orgs.value("cinder_hand")
	var cr := float(g.S.credits)
	_kill(o, rigs[0])
	_step(0.2)
	ok(int(o.got) == 1 and g.sjobs.ships(o).filter(func(s): return s.get("watch", false)).is_empty(), "one burns and the guns wake up")
	ok(str(g.jobs.target(o).label) != "", "the marker leads on")
	for s in rigs.slice(1):
		_kill(o, s)
	_step(0.2)
	ok(not g.S.contracts.active.has(o) and g.mlog.count("space:rivallab", "done") == 1, "all of them burned finishes it")
	ok(g.orgs.value("cinder_hand") > w0 and float(g.S.credits) > cr, "she pays, and thinks more of you")

func test_raid():
	var o := _start("plunder")
	var w0: float = g.orgs.value("cinder_hand")
	g.S.player = (o.spots[0].p as Vector2) + Vector2(300, 0)
	_step(0.3)
	for i in range(int(o.need)):
		var s: Dictionary = g.combat.find(g.S.worlds[int(o.planet)], int(o.spots[i].get("ship", -1)))
		g.combat.hit(int(o.planet), s, 99999.0)
		_step(0.1)
	ok(not g.S.contracts.active.has(o) and g.orgs.value("cinder_hand") > w0, "a raid for the kitchens counts with the Cinder Hand")
	ok(g.merchant.room() == 0 or int(g.merchant.st().hold.get("volatiles", 0)) > 0, "and pays part in what the cooks need")

## Stands in for the scene you fight in.
class Ground extends RefCounted:
	var player := {"hp": 50.0}
	var dead := false

func test_cooked():
	t.fresh()
	var bo = g.boosts
	var p = g.personal
	p.st().fed = 0.0
	var room := Ground.new()
	bo.clear()
	var sp0: float = p.speed_mult()
	for k in bo.COOKED:
		ok(bo.text(k) != "" and bo.is_stim(k), "%s says what it does" % k)
	bo.add("hookline", 1)
	ok(bo.use_stim(room) and p.speed_mult() > sp0 * 1.3 and bo.free_sprint(), "Hookline is faster than any shop stim")
	bo.step(10.0)
	ok(float(room.player.hp) < 40.0, "and eats your health")
	for i in range(60):
		bo.left = 40.0
		bo.step(1.0)
	ok(float(room.player.hp) == 1.0, "but never kills you")
	bo.clear()
	bo.add("blackout", 1)
	ok(bo.use_stim(room) and bo.buff("dmg") > 0.4, "Blackout hits hard")
	bo.step(41.0)
	bo.add("rush", 1)
	ok(bo.crashing() and not bo.use_stim(room) and p.speed_mult() < sp0, "then you crash")
	bo.step(21.0)
	ok(not bo.crashing() and is_equal_approx(p.speed_mult(), sp0), "and get over it")
	bo.clear()
