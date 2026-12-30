extends RefCounted
## The criminal bases (galaxy/dens.gd, stations/lair_deck.gd): hidden until
## found, the deck, the boss's table, the vats, the work and what she cooks.
## Run with the headless suite in tests.gd.

const Grid := preload("res://src/stations/deck_grid.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Desk := preload("res://src/stations/lair_desk.gd")
const T := 24.0

const Bosses := preload("res://src/onfoot/bosses.gd")
const FoeTactics := preload("res://src/onfoot/foe_tactics.gd")
var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_found, test_docking, test_deck, test_split_deck, test_market, test_table, test_vats, test_rival_lab, test_raid, test_cooked,
		test_yard, test_split_table, test_prize, test_lift, test_liner_deck, test_pit, test_pit_tricks, test_heists]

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
	_walk_deck(room, "kitchens")
	var seen := _walk(room, (room.lifts[0].p as Vector2) + Vector2(0, 1.2 * T))
	ok(_near(seen, room.at(0, 54, 18.4), 10.0) and room.base_z(room.at(0, 54, 18.4)) > 20.0, "the gantry takes you over the big vat")
	_off()

func test_split_deck():
	t.fresh()
	g.chop.yard().append({"name": "Test hull", "cls": "corvette", "model": "vx_ship_nomad", "lawful": true})
	var room = _aboard("split")
	_walk_deck(room, "split")
	ok(room.is_up(room.boss) and room.base_z(room.boss) > 60.0, "she sits two floors over the cutting floor")
	ok(is_equal_approx(g.reputation.discount(), 0.12), "parts with no papers cost less")
	ok(g.reputation.refusal() == "", "and nobody outside can have you refused")
	_off()
	ok(g.dens.shop_cut() == 0.0, "only in there")

## Every deck: reach everything, guards on their feet, quiet when you come.
func _walk_deck(room, id: String):
	ok(room != null and room.lair == id, "you can walk aboard %s" % id)
	ok(g.dens.aboard() == id and room.fence, "with a black market, whatever the law outside says")
	var from: Vector2 = (room.lifts[0].p as Vector2) + Vector2(0, 1.2 * T)
	var seen := _walk(room, from)
	for d in room.displays:
		ok(_near(seen, d.get("ap", d.p + Vector2(0, 10)), room.REACH - 2.0), "you can reach the %s %s" % [d.item.kind, d.item.key])
	for z in range(Items.ZONES.size()):
		if room.zone_open(z):
			ok(_near(seen, room.shop_rect(z).get_center(), 60.0), "and walk into the %s" % Items.ZONES[z].id)
	var gr = room.FLOORS[0].grid
	ok(gr.reach(int(from.x / T), int(from.y / T)).size() == gr.count(), "no floor is cut off")
	for q in room.posts:
		ok(gr.at(int(q.p.x / T), int(q.p.y / T)) != Grid.VOID and ResourceLoader.exists("res://assets/voxel/%s.json" % q.model), "a guard stands on the deck at %s" % str(q.p / T))
	# they watch you and go quiet
	room.player.p = room.boss + Vector2(0, 60)
	room._process(0.05)
	ok(room.greeted, "the boss speaks when you come to the table")
	room.crowd.floors[0][0].p = room.player.p + Vector2(20, 0)
	room._process(0.05)
	ok(room.hush, "people stop talking when you are close")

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
	room.near = {"item": {"kind": "boss", "key": ""}, "info": {}, "p": room.player.p, "zone": 0}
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

func _start(kind: String, id := "kitchens") -> Dictionary:
	t.fresh()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	for w in g.S.worlds:
		w.warships = []
	g.S.current = int(g.dens.one(id).wi)
	var o: Dictionary = {}
	for i in range(20):
		o = g.dens.job(id, kind)
		if g.jobs.lock_text(o) == "":
			break
	g.dens.slips = {id: {"t": 0.0, "list": [o], "S": g.S}}
	ok(g.dens.take(id, o) == "", "%s taken" % kind)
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

# ------------------------------------------------------------------ Splitrock

## A crippled ship beside you, two jumps or less from Splitrock.
func _hulk(cls: String, fac: String) -> Dictionary:
	var s: Dictionary = g.combat.spawn(int(g.S.current), fac, cls, (g.S.player as Vector2) + Vector2(150, 0))
	s.disabled = true
	return s

func test_yard():
	t.fresh()
	var ch = g.chop
	var wi: int = int(g.dens.one("split").wi)
	g.S.current = wi
	g.S.player = (g.rocks.ring(wi).c as Vector2) + Vector2(0, 9000)
	g.S.velocity = Vector2.ZERO
	g.S.worlds[wi].warships = []
	var s := _hulk("corvette", "concord")
	ok(ch.prompt().is_empty(), "no tug from people you have never met")
	g.dens.find("split")
	var pr: Dictionary = ch.prompt()
	ok(not pr.is_empty() and str(pr.kind) == "tow" and str(pr.held) == "", "once you know them the tug is a key away")
	for k in [["bounty", 3], ["boardjob", true], ["ghost", true], ["sjob", 4], ["looted", true]]:
		s[k[0]] = k[1]
		ok(ch.target().is_empty(), "not a ship somebody else needs (%s)" % k[0])
		s.erase(k[0])
	s.disabled = false
	ok(ch.target().is_empty(), "nor one still flying")
	s.disabled = true
	var v := _hulk("fighter", "vharr")
	ok(not ch.wants(v), "nor a Swarm hull")
	g.S.worlds[wi].warships.erase(v)
	var w0: int = g.law.wanted()
	ok(ch.hand_over(s) and ch.yard().size() == 1 and g.S.worlds[wi].warships.is_empty(), "the tug takes it")
	ok(bool(ch.yard()[0].lawful) and bool(s.pirated) and g.law.wanted() >= w0, "and it was piracy")
	ok(ch.tugs.size() == 1, "you see it go")
	for i in range(200):
		ch.step(0.1)
	ok(ch.tugs.is_empty(), "and leave")
	for i in range(2):
		ok(ch.hand_over(_hulk("frigate", "rust")), "another")
	ok(ch.lock() != "" and not ch.hand_over(_hulk("frigate", "rust")), "three fill the floor")
	g.S.worlds[wi].warships = []
	# what it pays
	var p1: float = ch.price(0)
	var before := float(g.S.credits)
	var rep: float = g.orgs.value("shears")
	var loot: float = float(g.combat.cls("corvette").cost) * 0.16 * g.pay.found_mult()
	ok(p1 > loot * 1.5, "whole pays better than stripping it (%.0f against %.0f)" % [p1, loot])
	ok(is_equal_approx(ch.sell(0), p1) and is_equal_approx(float(g.S.credits) - before, p1) and ch.yard().size() == 2, "sold")
	ok(g.orgs.value("shears") > rep, "and they think more of you")
	var r0: Array = g.S.stock.duplicate()
	var back: Dictionary = ch.cut_up(0)
	ok(not back.is_empty() and back.keys().all(func(r): return int(g.S.stock[int(r)]) == int(r0[int(r)]) + int(back[r])), "or cut up, with the parts in your stores")
	var p2: float = ch.price(0)
	_rank("shears", 5)
	ok(ch.price(0) > p2, "friends get more")
	ok(ch.on_floor() != "" and ResourceLoader.exists("res://assets/voxel/%s.json" % ch.on_floor()), "the last one stands on the floor")
	var far := -1
	for si in range(g.db.systems.size()):
		if not ch.in_reach(si):
			far = si
	ok(far >= 0, "it doesn't fly everywhere")
	g.S.current = 0

func test_split_table():
	t.fresh()
	var room = _aboard("split")
	g.chop.yard().append({"name": "Test hull", "cls": "corvette", "model": "vx_ship_nomad", "lawful": false})
	room.near = {"item": {"kind": "boss", "key": ""}, "info": {}, "p": room.player.p, "zone": 0}
	room.interact()
	ok(room.modal is Desk.Table, "she has you sit down")
	for tab in room.modal.kiosk_tabs():
		room.modal.pick_tab(str(tab[0]))
		ok(room.modal.box.get_child_count() > 3, "%s has something to say" % tab[1])
	room.modal.close()
	var list: Array = g.dens.offers("split")
	ok(list.size() == 2 and str(list[0].kind) == "prize" and str(list[1].kind) == "lift", "a ship to bring in and one to steal")
	var near: Dictionary = g.galaxy.local(g.dens.si_of("split"))
	for o in list:
		ok(near.has(g.db.system_of(int(o.planet))) and str(o.text).contains(str(o.ship)), "%s: close, and it has a name" % o.kind)
	var a := Desk.greeting(g, "split")
	g.chop.yard().clear()
	ok(a != Desk.greeting(g, "split"), "she talks about what you brought")
	_off()

func _guards(o: Dictionary) -> Array:
	return g.sjobs.ships(o).filter(func(s): return not s.get("disabled", false))

func test_prize():
	var o := _start("prize", "split")
	var wi := int(o.planet)
	var s: Dictionary = g.combat.find(g.S.worlds[wi], int(o.spots[0].ship))
	ok(str(s.model) == str(o.hull) and ResourceLoader.exists("res://assets/voxel/%s.json" % o.hull), "there it is")
	g.S.player = (s.p as Vector2) + Vector2(300, 0)
	_step(0.3)
	g.combat.hit(wi, s, 99999.0)
	ok(s.get("disabled", false), "it can't be blown up")
	_step(0.2)
	ok(str(o.spots[0].st) == "hook" and not g.chop.tug_of(int(o.id)).is_empty() and not g.S.worlds[wi].warships.has(s), "crippled, the tug comes for it")
	ok(str(g.jobs.target(o).label) == "GUARD THE TUG" and _guards(o).size() >= 2, "and so do its friends")
	for e in _guards(o):
		e.p = (o.spots[0].p as Vector2) + Vector2(60, 0)
	_step(3.0)
	ok(float(o.spots[0].t) == 0.0 and o.jam, "it can't hook up with them that close")
	var pay := float(g.S.credits)
	var rep: float = g.orgs.value("shears")
	for e in _guards(o):
		g.S.worlds[wi].warships.erase(e)
	_step(g.sjobs.tow_time(o) + 1.0)
	ok(not g.S.contracts.active.has(o) and float(g.S.credits) > pay and g.orgs.value("shears") > rep, "home safe, and paid")
	# one that gets away
	o = _start("prize", "split")
	s = g.combat.find(g.S.worlds[int(o.planet)], int(o.spots[0].ship))
	s.p = o.dest
	_step(0.2)
	ok(not g.S.contracts.active.has(o) and g.chop.tug_of(int(o.id)).is_empty(), "let it jump and the job is lost")
	g.S.current = 0

func test_lift():
	var o := _start("lift", "split")
	ok(o.spots.size() == 5 and ResourceLoader.exists("res://assets/voxel/vx_den_mooring.json"), "four clamps and a ship")
	ok(str(g.jobs.target(o).label) == "MOORING CLAMP", "the marker shows a clamp")
	for i in range(4):
		for e in _guards(o):
			e.p = (o.site as Vector2) + Vector2(0, 900)
			e.home = e.p
		g.S.player = o.spots[i].p
		ok(str(o.spots[4].st) == "held", "still clamped")
		_step(g.sjobs.CLAMP_T + 0.3)
		ok(str(o.spots[i].st) == "done", "clamp %d off" % (i + 1))
	ok(str(o.spots[4].st) == "hook" and o.get("charged", false), "loose, and everybody knows")
	ok(g.jobs.progress_of(o) > 0.5 and g.jobs.progress_of(o) < 1.0, "more than half way")
	var lv: Array = g.sjobs.steps(o, true, "Go")
	ok(lv.size() == 3 and bool(lv[1][1]) and not bool(lv[2][1]), "the list says so")
	for e in _guards(o):
		g.S.worlds[int(o.planet)].warships.erase(e)
	_step(g.sjobs.tow_time(o) + 1.0)
	ok(not g.S.contracts.active.has(o) and g.mlog.count("space:lift", "done") == 1, "the tug has it")
	g.S.current = 0

# -------------------------------------------------------------- the Last Call

func test_liner_deck():
	t.fresh()
	var room = _aboard("liner")
	_walk_deck(room, "liner")
	ok(g.dens.offers("liner").is_empty(), "no space work on his table")
	for z in room.deck.shops:
		for i in room.items.stock(z):
			ok(str(room.items.info(i).name) != "", "a name for %s %s" % [i.kind, i.key])
	ok(room.items.stock("armour").size() == 6 and room.items.house() == "umbra", "stealth suits and Umbra guns")
	for f in g.pit.FIGHTERS:
		for w in f.who:
			ok(not Bosses.earned(w[1]) and not Bosses.earned_gun(w[2]) and FoeTactics.GUNS.has(w[2]), "%s wears and carries what shops sell" % w[0])
			for h in ["fall0", "fall1", "down"]:
				ok(ResourceLoader.exists("res://assets/voxel/vx_act_set_%s_%s.json" % [w[1], h]), "%s can go down (%s)" % [w[0], h])
	for tab in ["work", "you"]:
		var p = Desk.Table.new(g, room)
		p.tab = tab
		p.rebuild()
		ok(p.box.get_child_count() > 3, "his table has a %s page" % tab)
		p.free()
	g.heists.st().done = g.bigjob.FIRST          # the casino comes up, stage by stage
	for s in ["", "case", "plan", "go"]:
		g.bigjob.st().merge({"stage": s, "found": ["dock"] if s in ["plan", "go"] else [], "way": "dock"}, true)
		var p = Desk.Table.new(g, room)
		p.tab = "work"
		p.rebuild()
		ok(p.box.get_child_count() > 3 and (p.way == "dock") == (s in ["plan", "go"]), "the big job on his table, stage '%s'" % s)
		p.free()
	g.bigjob.drop()
	var d = Desk.Pit.new(g, room)
	ok(d.actions.get_child_count() >= 3, "the doorman takes bets")
	d.free()
	_off()

func _bout(i: int, stake := 0.0):
	if g.scenes.in_mode():
		g.scenes._unmount()
	_aboard("liner")
	g.pit.st().beaten = i
	g.pit.st().rest = {}
	ok(g.pit.enter(i, stake), "fight %d: through the gate" % i)
	return g.scenes.mode_node

func _go(room, secs: float, until := Callable()):
	var k := 0
	while k * 0.05 < secs and is_instance_valid(room) and not room.leaving and not (until.is_valid() and until.call()):
		room._process(0.05)
		k += 1

func test_pit():
	t.fresh()
	g.S.credits = 1.0e6
	_aboard("liner")
	ok(g.pit.lock(1) != "" and g.pit.lock(0) == "" and g.pit.card() == [0], "you start with the first name")
	var last := 0.0
	for i in range(g.pit.FIGHTERS.size()):
		g.pit.st().beaten = i
		ok(g.pit.purse(i) >= last, "a better name pays more (%d: %d)" % [i, int(g.pit.purse(i))])
		last = g.pit.purse(i)
	g.pit.st().beaten = 1
	ok(g.pit.purse(0) < last * 0.5, "a rematch pays less")
	# a win, backed
	var stake: float = 500.0
	var was: float = g.S.credits
	var room = _bout(0, stake)
	ok(g.exchange.node == null and g.scenes.mode == "pit" and g.S.credits == was - stake, "the deck makes way for the sand, and the stake is down")
	var purse := float(room.opts.purse)
	var hp: float = room.rivals[0].hp
	room.hurt_enemy(room.rivals[0], 50.0, room.player.p)
	ok(room.rivals[0].hp == hp, "nothing counts before the bell")
	_go(room, 5.0, func(): return room.bout == "fight")
	ok(room.bout == "fight", "the bell goes")
	ok(not room.medpen() and not room.grenade(), "no pens, no grenades")
	ok(room.path_to(room.player.p, room.rivals[0].p).size() > 1, "they can get at each other")
	room.hurt_enemy(room.rivals[0], 1.0e6, room.player.p)
	room._process(0.05)
	ok(room.bout == "won" and room.drops.is_empty(), "down is a win, and nobody goes through their pockets")
	ok(is_equal_approx(g.S.credits, was + stake + purse) and g.pit.beaten() == 1, "the purse, and double the stake")
	ok(g.pit.lock(0) != "" and g.pit.lock(1) == "", "the next name comes down; the first is being stitched up")
	_go(room, 6.0)
	ok(not g.scenes.in_mode() and g.exchange.node != null and g.dens.aboard() == "liner" and g.exchange.node.player.p.distance_to(g.exchange.node.at(0, 63.0, 33.4)) < 40.0, "back by the doorman")
	# a loss costs the stake and nothing else
	was = g.S.credits
	var deaths := int(g.ground.st().deaths)
	room = _bout(1, stake)
	ok(room.rivals.size() == 2, "two sisters")
	_go(room, 5.0, func(): return room.bout == "fight")
	room.hurt_player(99999.0, room.rivals[0].p)
	ok(room.bout == "lost" and g.S.credits == was - stake and g.pit.beaten() == 1, "losing costs the stake")
	_go(room, 6.0)
	ok(g.dens.aboard() == "liner" and int(g.ground.st().deaths) == deaths and g.loadout.boxes().is_empty(), "and you walk out in your own gear")
	_off()

## Every one of them fights, tricks and all, for a while without help.
func test_pit_tricks():
	t.fresh()
	g.S.credits = 1.0e6
	for i in range(g.pit.FIGHTERS.size()):
		var room = _bout(i)
		_go(room, 5.0, func(): return room.bout == "fight")
		room.player.hp = 1.0e6
		var way: Array = []
		var start: float = room.player.hp + float(room.player.shield)
		var rushed := false
		for k in range(240):
			room._process(0.05)
			if k % 40 == 0:
				way.append([str(room.rivals[0].p.round()), str(room.rivals[0].state), int(room.rivals[0].p.distance_to(room.player.p))])
			rushed = rushed or room.rivals[0].has("rush_a")
			for e in room.enemies:
				if room.gr.place(floori(e.p.x / room.T), floori(e.p.y / room.T)) not in ["The Pit", "The Fighters' Gate"]:
					ok(false, "%s stays on the sand %s" % [e.name, str(e.p / room.T)])
		ok(room.player.hp + float(room.player.shield) < start, "%s hurts you %s" % [g.pit.FIGHTERS[i].name, str(way)])
		var trick := str(g.pit.FIGHTERS[i].get("trick", ""))
		if trick == "charge":
			ok(rushed, "he charges")
		if trick != "":
			room.rivals[0].hp = float(room.rivals[0].max_hp) * 0.45
			room.hurt_enemy(room.rivals[0], 1.0, room.player.p)
		if trick == "dark":
			ok(room.dark_t > 0.0, "she puts the lights out")
		if trick == "friends":
			ok(room.enemies.size() == 3, "his doormen come over the rail")
		g.scenes._unmount()
	_off()

func test_heists():
	t.fresh()
	var h = g.heists
	var list: Array = h.offers()
	ok(list.size() == 3 and str(list[0].sv) == "bank", "three jobs on the table, a bank first")
	var near: Dictionary = g.galaxy.local(g.dens.si_of("liner"))
	for o in list:
		ok(near.has(g.db.system_of(int(o.wi))) and str(g.sites.site(str(o.site_key)).kind) == "city" and not "%" in str(o.desc), "%s is near, in a city, and says what it is" % o.name)
	var m: Dictionary = list[0]
	m.tier = 1
	ok(h.lock(m, ["wire", "box"]) != "" and h.lock(m, ["wire"]) == "", "he lends you one of his to begin with")
	_rank("evening_set", 3)
	ok(h.hands() == 2 and h.lock(m, ["wire", "box"]) == "", "two for a friend")
	ok(h.pay(m, "front", ["wire"]) < h.pay(m, "roof", ["wire"]) and h.pay(m, "roof", ["wire"]) < float(m.full), "help and a pass both cost a share")
	ok(h.take(m, "front", ["wire", "box"]) and g.ground.active() == m and bool(m["pass"]) and not list.has(m), "taken, with the pass in your pocket")
	ok(h.lock(list[0], []) != "", "one at a time")
	# the bank, and what each of them does
	var alone = _floor({}, "service")
	for i in range(alone.rooms.size()):
		ok(alone.path_to(alone.exit_p, alone.clear_spot(alone.room_centre(i))).size() > 1 or not alone.sec.open, "the bank's %s can be walked to" % alone.pd.rooms[i][0])
	ok(not alone.blocked(alone.goals[0].p, 7.0), "nothing stands before the vault")
	var guards: int = alone.enemies.size()
	var slow: float = alone.work_t()
	alone.raise_alarm()
	ok(alone.shut_way.get("shut", false), "on your own the way in shuts behind you")
	var police: float = alone.police_t
	var room = _floor({"crew": ["wire", "driver", "inside", "box"], "plan": "service"}, "service")
	ok(bool(room.sec.looped), "the wire: no cameras")
	ok(bool(room.sec.open) and room.enemies.size() < guards, "the inside man: an open door and fewer guards (%d, %d)" % [room.enemies.size(), guards])
	ok(room.work_t() < slow * 0.6, "the box man: quicker")
	room.raise_alarm()
	ok(not room.shut_way.get("shut", false) and room.police_t > police + 20.0, "the driver: your way stays open and the police are late")
	# paid, and they think better of you
	var rep: float = g.orgs.value("evening_set")
	var cr: float = g.S.credits
	room._finish(room.goals[0])
	g.scenes._unmount()
	g.ground.complete()
	ok(g.S.credits > cr and g.orgs.value("evening_set") > rep and int(h.st().done) == 1, "brought home: paid, and he remembers")
	g.S.current = 0

func _floor(patch: Dictionary, way: String):
	if g.scenes.in_mode():
		g.scenes._unmount()
	var m: Dictionary = g.ground.active()
	for k in ["crew", "plan", "took", "fc_open"]:
		m.erase(k)
	m.merge(patch, true)
	m.merge({"sv": "bank", "tier": 1, "seed": 4242}, true)
	g.ground.ensure_mode()
	g.scenes.enter("afterhours", {"mission": m, "site_key": str(m.site_key), "way": way, "lift_p": Vector2(900, 900)})
	return g.scenes.mode_node
