extends RefCounted
## The consumables floor: combat stims, throwables and shield cells
## (src/onfoot/boosts.gd), and that no two shops sell the same goods.

const Boosts := preload("res://src/onfoot/boosts.gd")
const Halls := preload("res://src/planets/flagship_halls.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Plans := preload("res://src/stations/station_plans.gd")
const MotherPlans := preload("res://src/stations/mother_plans.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_no_overlap, test_regional_food, test_regional_goods, test_buying, test_in_a_fight, test_local_stims, test_local_throwables, test_station_specials, test_decorate_base, test_hang_photos]

func ok(c: bool, what: String):
	t.ok(c, what)

func _clean():
	g.boosts.st().clear()
	g.personal.st().erase("nade")
	g.personal.st().erase("stim")
	g.boosts.clear()

## Goods sold by more than one of these shops.
func _twice(items, zones: Array) -> Array:
	var seen := {}
	var out: Array = []
	for z in zones:
		for it in items.stock(z):
			var k := "%s:%s" % [it.kind, it.key]
			if seen.has(k) and seen[k] != z:
				out.append("%s in %s and %s" % [k, seen[k], z])
			seen[k] = z
	return out

func test_no_overlap():
	var items = Items.new(g)
	var zones: Array = Items.ZONES.map(func(z): return str(z.id))
	var was := int(g.S.current)
	var bad: Array = []
	for w in range(0, g.S.worlds.size(), 5):
		g.S.current = w
		for b in _twice(items, zones):
			bad.append("%d: %s" % [w, b])
	g.S.current = was
	ok(bad.is_empty(), "no two shops of a station sell the same thing %s" % str(bad.slice(0, 3)))
	for z in ["cafe", "noodles", "grill", "bar", "food2", "rations"]:
		ok(items.stock(z).size() >= 3, "%s has a shelf of its own (%d)" % [z, items.stock(z).size()])
	# both improve your mining laser: they mustn't stand together
	var near: Array = []
	const Courts = preload("res://src/stations/deck_courts.gd")
	for k in Plans.PLANS.keys() + Courts.COURTS.keys():
		var s: Dictionary = (Plans.PLANS[k] if Plans.PLANS.has(k) else Courts.Layouts.plan(Courts.COURTS[k][0], k)).shops
		if Vector2(s.outfit2[0], s.outfit2[1]).distance_to(Vector2(s.gear[0], s.gear[1])) < 14.0:
			near.append(k)
	ok(near.is_empty(), "the two mining equipment shops stand apart in every station %s" % str(near))
	var row: Array = preload("res://src/planets/city_gen.gd").SHOW_SHOPS
	ok(absi(row.find("outfit2") - row.find("gear")) > 1 and absi(row.find("outfit") - row.find("systems")) > 1, "and in the cities' ship row")
	var mi = preload("res://src/stations/mother_items.gd").new(g)
	for id in ["ship:concord", "ship:rust", "ship:vharr", "base:concord", "base:rust", "base:vharr"]:
		mi.fleet = id.get_slice(":", 1)
		mi.open = MotherPlans.plan(id).shops.keys()
		var tw := _twice(mi, mi.open)
		ok(tw.is_empty(), "nor aboard %s %s" % [id, str(tw)])

func test_regional_food():
	var items = Items.new(g)
	var p = g.personal
	var was := int(g.S.current)
	var seen := {}
	for r in Items.REGION_MENU:
		for z in Items.STAPLE:
			for k in Items.menu(z, r):
				ok(p.FOODS.has(k) and float(p.FOODS[k].price) > 0.0, "%s is a dish with a price" % k)
				var own: bool = k != Items.STAPLE[z]
				ok(Items.region_of(k) == (r if own else ""), "%s belongs to %s" % [k, r if own else "everyone"])
				if own:
					ok(not seen.has(k), "%s is on one menu only" % k)
					seen[k] = true
	ok(seen.size() == 40, "eight dishes a region (%d)" % seen.size())
	# every station, city and outpost cooks its own region's food
	var CityShop = load("res://src/planets/city_shop.gd")
	var regions := {}
	for w in range(g.S.worlds.size()):
		var si: int = g.db.system_of(w)
		if regions.has(si):
			continue
		g.S.current = w
		var r: String = items.region()
		regions[si] = r
		if str(g.galaxy.sys(si).get("key", "")) == "crossroads":
			ok(r == "traders", "Crossroads cooks the free ports' food")
		else:
			ok(r == g.galaxy.culture_key(si), "%s cooks its own region's food" % g.db.systems[si].name)
		for z in Items.STAPLE:
			var got: Array = items.stock(z).map(func(it): return str(it.key))
			ok(got == Items.menu(z, r), "%s in %s sells %s" % [z, r, str(got)])
		var shop = CityShop.new(g, null, "noodles", {"kind": "outpost"})
		ok(shop.list().map(func(it): return str(it.key)) == Items.menu("noodles", r), "an outpost sells the local dishes too")
		shop.free()
	for r in Items.REGION_MENU:
		ok(regions.values().has(r), "somewhere cooks %s food" % r)
	ok(str(items.info({"kind": "food", "key": "clan_roast"}).desc).contains("Only in Rustbanner space"), "a dish's card says where it is sold")
	ok(not str(items.info({"kind": "food", "key": "coffee"}).desc).contains("Only"), "a staple's doesn't")
	g.S.current = was
	# aboard a fleet you eat its food, wherever it is parked
	var mi = preload("res://src/stations/mother_items.gd").new(g)
	for f in mi.MESS:
		mi.fleet = f
		var got: Array = mi.stock(mi.MESS[f]).map(func(it): return str(it.key))
		ok(got[0] == mi.DISH[f] and got.all(func(k): return Items.region_of(k) in ["", f]), "%s mess: %s" % [f, str(got)])
	# meals must be cookable anywhere: no ingredient sold in one region only
	for b in g.db.data.CRAFTING.bps:
		for k in b.get("ing", {}):
			if p.FOODS.has(str(k)):
				ok(Items.region_of(str(k)) == "", "%s needs %s, sold everywhere" % [b.name, k])

## Each region's shops sell one stim, one throwable and one suit of
## armour of their own, and nobody else's.
func test_regional_goods():
	_clean()
	var items = Items.new(g)
	var p = g.personal
	var was := int(g.S.current)
	var Bosses = g.bosses
	var Suits = Items.Suits
	var wear := {}
	for k in Suits.SET_ORDER:
		if Suits.region_of(k) != "":
			wear[k] = Suits.region_of(k)
	ok(Items.REGION_MENU.keys().all(func(r): return Boosts.LOCAL.has(r) and wear.values().count(r) == 1), "every region has goods of its own")
	ok(Boosts.LOCAL.values().map(func(l): return str(l.stim)) == Boosts.LOCAL_STIMS and Boosts.LOCAL.values().all(func(l): return Boosts.NADES.has(l.nade)), "all of them can be used")
	var seen := {}
	for w in range(g.S.worlds.size()):
		g.S.current = w
		var r: String = items.region()
		if seen.has(g.db.system_of(w)):
			continue
		seen[g.db.system_of(w)] = r
		var st: Array = items.stock("food2").map(func(it): return str(it.key))
		var na: Array = items.stock("rations").map(func(it): return str(it.key))
		ok(st == Boosts.STIMS + [Boosts.LOCAL[r].stim], "%s stims: %s" % [r, str(st)])
		ok(na == ["grenade"] + Boosts.SUPPLIES + [Boosts.LOCAL[r].nade], "%s supplies: %s" % [r, str(na)])
		var sets: Array = items.stock("armour").filter(func(it): return str(it.kind) == "suitset").map(func(it): return str(it.key))
		ok(sets.filter(func(k): return wear.has(k)) == [Bosses.local_set(r)] and wear[Bosses.local_set(r)] == r and sets.size() >= 2, "%s armour shows its own: %s" % [r, str(sets)])
		var hall: Array = Halls.sets_for(g.db.system_of(w), Halls.SETS.size(), r)
		ok(hall.filter(func(k): return wear.has(k)) == [Bosses.local_set(r)] and hall.size() == Halls.SETS.size(), "and so do its big armour halls: %s" % str(hall))
	for r in Boosts.LOCAL:
		ok(seen.values().has(r), "somewhere is %s space" % r)
		var says: String = Items.REGION_NAME[r]
		for k in Boosts.LOCAL[r].values():
			ok(str(items.info({"kind": "boost", "key": k}).desc).contains("Only " + says), "%s says where it is sold" % k)
	for k in wear:
		for it in [{"kind": "suitset", "key": k}, {"kind": "torso", "key": k}]:
			ok(str(items.info(it).desc).contains("Only " + Items.REGION_NAME[wear[k]]), "%s says where it is sold" % k)
	ok(not str(items.info({"kind": "boost", "key": "rush"}).desc).contains("Only"), "Rush is sold everywhere")
	# the catalogue lists what this region sells, and what you already own
	var Creator = load("res://src/stations/creator.gd")
	g.S.current = was
	var here: String = items.region()
	var away: String = wear.keys().filter(func(k): return wear[k] != here)[0]
	var cr = Creator.new(g, FakeShop.new(items), "armour")
	for sc in ["sets", "torso", "legs"]:
		var got: Array = cr.options(sc).map(func(o): return str(o.key))
		ok(got.has(Bosses.local_set(here)) and not got.has(away), "the catalogue leaves out other regions' %s" % sc)
	p.grant("torso", away)
	ok(cr.options("torso").any(func(o): return str(o.key) == away and o.owned), "but not the ones you brought")
	cr.free()
	(p.st().owned.torso as Array).erase(away)
	_clean()

class FakeShop:
	extends RefCounted
	var items
	func _init(i):
		items = i

func test_buying():
	_clean()
	var bo = g.boosts
	var items = Items.new(g)
	g.S.credits = 10000.0
	var missing: Array = (Boosts.ITEMS.keys() + ["frag"]).filter(func(k): return not FileAccess.file_exists("res://assets/voxel/vx_boost_%s.json" % k))
	ok(missing.is_empty(), "every stim and supply has a model %s" % str(missing))
	for it in items.stock("food2") + items.stock("rations"):
		var d: Dictionary = items.info(it)
		ok(str(d.name) != "" and float(d.price) > 0.0 and not str(d.desc).contains("{"), "%s has a card" % d.name)
	var price: float = items.info({"kind": "boost", "key": "rush"}).price
	ok(items.buy({"kind": "boost", "key": "rush"}) and bo.count("rush") == 1 and float(g.S.credits) >= 10000.0 - price - 1.0 and float(g.S.credits) < 10000.0, "buying a stim puts it on your belt")
	items.buy({"kind": "boost", "key": "redline"})
	items.buy({"kind": "boost", "key": "redline"})
	var cr := float(g.S.credits)
	ok(not items.buy({"kind": "boost", "key": "steady"}) and float(g.S.credits) == cr and str(items.info({"kind": "boost", "key": "steady"}).lock) != "", "three stims is all you can carry")
	ok(items.buy({"kind": "boost", "key": "smoke"}) and bo.room("smoke") == 1, "throwables have their own room")
	var e := {"k": "boost:cell", "n": 5}
	ok(g.loadout.take_lock("boost:cell") == "" and g.loadout.take(e) == 2 and int(e.n) == 3 and g.loadout.take_lock("boost:cell") != "", "picking them up stops when you're full")
	ok(g.loadout.item_name("boost:cell") == "Shield cell", "and they have a name in your inventory")
	_clean()

func test_in_a_fight():
	_clean()
	var gr = g.ground
	var bo = g.boosts
	var p = g.personal
	gr.st().active = {}
	var m: Dictionary = gr.make_offer(false)
	m.type = "clear"
	m.foe = "guard"
	m.tier = 2
	m.seed = 77
	m.wi = int(g.S.current)
	m.erase("site_key")          # the board may have picked a job on a planet
	gr.st().active = m
	ok(gr.board(), "board a site")
	var room = g.scenes.mode_node
	if room == null:
		return
	p.st().fed = 0.0
	# stims
	ok(not room.stim() and not bo.active(), "nothing happens without a stim")
	for k in ["rush", "redline"]:
		bo.add(k, 1)
	var sp0: float = p.speed_mult()
	ok(room.stim() and is_equal_approx(p.speed_mult(), sp0 * 1.2) and bo.free_sprint(), "Rush makes you a fifth faster and sprinting free")
	ok(not room.stim() and bo.count("redline") == 1, "one stim at a time")
	bo.step(61.0)
	ok(not bo.active() and is_equal_approx(p.speed_mult(), sp0), "it wears off")
	var d0: float = room.stats().dmg
	ok(room.stim() and is_equal_approx(float(room.stats().dmg), d0 * 1.2), "Redline adds a fifth to your damage")
	bo.clear()
	bo.add("ironskin", 1)
	bo.add("steady", 1)
	var c0: float = p.damage_cut()
	room.stim()
	ok(is_equal_approx(1.0 - p.damage_cut(), (1.0 - c0) * 0.75), "Ironskin takes a quarter off every hit")
	bo.clear()
	var r0: float = room.stats().reload
	room.stim()
	ok(is_equal_approx(float(room.stats().reload), r0 * 0.7), "Steadyhand reloads faster")
	bo.clear()
	# shield cell
	bo.add("cell", 1)
	room.player.shield = p.max_shield()
	ok(not room.shield_cell() and bo.count("cell") == 1, "a full shield doesn't waste a cell")
	p.grant("helmet", "marine")
	p.wear("helmet", "marine")
	room.player.shield = 0.0
	var hp: float = room.player.hp
	ok(room.shield_cell() and float(room.player.shield) == p.max_shield() and p.max_shield() > 0.0 and float(room.player.hp) == hp, "a cell fills the shield, not your health")
	# throwables
	for e in room.enemies:
		e.dead = true
	p.st().grenades = 1
	bo.add("shock", 1)
	bo.add("smoke", 1)
	ok(bo.nade() == "frag" and room.nade_next() and bo.nade() == "shock", "the key changes grenade")
	t.open_floor(room)
	room.aim = Vector2.RIGHT
	room.player.roll = 0.0
	ok(room.grenade() and bo.count("shock") == 0 and int(p.st().grenades) == 1 and str(room.nades[0].kind) == "shock", "you throw the one you picked")
	var foe: Dictionary = room.spawn_enemy(room.nades[0].p1, 4, "")
	foe.state = "fight"
	var fh := float(foe.hp)
	for k in range(120):
		room.step_nades(1.0 / 60.0)
	ok(float(foe.get("shocked", 0.0)) == Boosts.STUN and float(foe.hp) == fh and room.nades.is_empty(), "a shock grenade stuns without hurting")
	var at: Vector2 = foe.p
	foe.cool = 0.0
	room.bullets.clear()
	for k in range(60):
		room.step_enemy(foe, 1.0 / 60.0)
	ok(foe.p == at and room.bullets.is_empty(), "the stunned don't move or shoot")
	for k in range(200):
		room.step_enemy(foe, 1.0 / 60.0)
	ok(float(foe.shocked) <= 0.0, "and come round")
	foe.p = room.player.p + Vector2(60, 0)
	ok(room.sees(foe), "an enemy across the room sees you")
	room.smokes.append({"p": room.player.p + Vector2(20, 0), "t": 1.0, "a": 0.0})
	ok(not room.sees(foe) and room.target_of(foe).is_empty(), "but not through smoke")
	foe.p = room.player.p + Vector2(20, 0)
	ok(room.sees(foe), "up close it does")
	for k in range(int(Boosts.SMOKE_T * 60.0)):
		room.step_nades(1.0 / 60.0)
	ok(room.smokes.is_empty(), "the smoke clears")
	ok(room.hud_tiles().size() >= 3, "the HUD lists what you carry")
	_clean()
	gr.abandon()
	g.scenes.exit({})

## A site with nobody in it but who the test puts there.
func _site():
	_clean()
	var gr = g.ground
	gr.st().active = {}
	var m: Dictionary = gr.make_offer(false)
	m.type = "clear"
	m.foe = "guard"
	m.tier = 2
	m.seed = 77
	m.wi = int(g.S.current)
	m.erase("site_key")          # the board may have picked a job on a planet
	gr.st().active = m
	ok(gr.board(), "board a site")
	var room = g.scenes.mode_node
	for e in room.enemies:
		e.dead = true
	t.open_floor(room)
	room.aim = Vector2.RIGHT
	return room

func _leave():
	_clean()
	g.ground.abandon()
	g.scenes.exit({})

func _foe(room, off: Vector2, role := "") -> Dictionary:
	var e: Dictionary = room.spawn_enemy(room.player.p + off, 4, role)
	e.p = room.player.p + off
	e.state = "fight"
	e.cool = 9.0
	return e

## Throw one straight at a spot and wait for it to go off.
func _throw(room, k: String, off: Vector2):
	room.throw_nade(room.player.p, room.player.p + off, true, k)
	for i in range(80):
		room.step_nades(1.0 / 60.0)

func test_local_stims():
	var room = _site()
	var bo = g.boosts
	var p = g.personal
	p.st().fed = 0.0
	var take := func(k: String):
		bo.clear()
		bo.st().clear()
		bo.add(k, 1)
		ok(bo.ready_stim() == k and room.stim(), "%s can be taken" % k)
	var r0: float = p.stamina_regen()
	take.call("wind")
	ok(is_equal_approx(p.stamina_regen(), r0 * 2.5), "Second Wind brings stamina back faster")
	bo.clear()
	var s0: float = room.stats().spread
	take.call("clearhead")
	ok(is_equal_approx(float(room.stats().spread), s0 * 0.65) and bo.left == 120.0, "Clearhead steadies your aim")
	bo.clear()
	var d0: float = room.stats().dmg
	var v0: float = p.speed_mult()
	take.call("furnace")
	ok(is_equal_approx(float(room.stats().dmg), d0 * 1.35) and is_equal_approx(p.speed_mult(), v0 * 0.85), "Furnace hits harder and slows you")
	take.call("moult")
	room.player.hp = 20.0
	room.player.moving = false
	bo.step(2.0)
	ok(float(room.player.hp) == 20.0, "Moult does nothing while you stand still")
	room.player.moving = true
	bo.step(2.0)
	ok(is_equal_approx(float(room.player.hp), 23.2), "and closes wounds on the move")
	room.player.hp = p.max_hp()
	bo.step(1.0)
	ok(float(room.player.hp) == p.max_hp(), "never past full")
	# luck: the same bodies, with and without
	var n := [0, 0]
	for j in range(2):
		if j == 1:
			take.call("streak")
		for i in range(60):
			room.drops.clear()
			var e := {"p": room.player.p, "boss": false, "n": 900 + i, "role": ""}
			room.leave_body(e)
			for d in room.drops:
				for it in d.items:
					n[j] += int(it.n) if str(it.k) != "cr" else 1
	ok(n[1] > n[0] * 1.25 and n[1] < n[0] * 2.2, "a Lucky Streak finds more on the bodies (%d, %d)" % n)
	_leave()

func test_local_throwables():
	var room = _site()
	var th = room.thrown
	var dt := 1.0 / 60.0
	# flash
	var a := _foe(room, Vector2(80, 0))
	var hp := float(a.hp)
	_throw(room, "flash", Vector2(60, 0))
	ok(float(a.blind) > 2.0 and float(a.hp) == hp and float(a.get("shocked", 0.0)) <= 0.0, "a flash charge blinds without hurting")
	a.cool = 0.0
	room.bullets.clear()
	for i in range(100):
		room.step_enemy(a, dt)
	ok(room.bullets.is_empty(), "the blinded don't shoot")
	for i in range(80):
		room.step_enemy(a, dt)
	ok(float(a.blind) <= 0.0, "and see again")
	# foam
	a.dead = true
	var before: int = room.covers.size()
	_throw(room, "foam", Vector2(60, 0))
	var at: Vector2 = room.player.p + Vector2(60, 0)
	ok(th.foams.size() >= 3 and room.covers.size() == before + th.foams.size() and room.blocked(at, 6.0), "foam sets into a wall (%d lumps)" % th.foams.size())
	ok(room.cover_mult(at - Vector2(16, 0), at + Vector2(120, 0)) == 0.5, "that covers whoever is behind it")
	for i in range(int(th.FOAM_T * 60.0)):
		th.step(dt)
	ok(th.foams.is_empty() and room.covers.size() == before and not room.blocked(at, 6.0), "it crumbles and leaves nothing behind")
	_throw(room, "foam", Vector2(4, 0))
	ok(not room.blocked(room.player.p, 6.0), "it never sets round your legs")
	for i in range(int(th.FOAM_T * 60.0)):
		th.step(dt)
	# nail bomb
	var b := _foe(room, Vector2(85, 0))
	b.hp = 400.0
	b.max_hp = 400.0
	_throw(room, "nail", Vector2(60, 0))
	var cut: float = 400.0 - float(b.hp)
	ok(cut > 20.0 and float(b.bleed) > 5.0, "a nail bomb cuts them (%.0f) and they bleed" % cut)
	for i in range(400):
		th.step(dt)
	var bled: float = 400.0 - cut - float(b.hp)
	ok(float(b.bleed) <= 0.0 and bled > 35.0 and bled < 48.0, "for %.0f more" % bled)
	b.dead = true
	var dr := _foe(room, Vector2(85, 20), "drone")
	dr.hp = 400.0
	_throw(room, "nail", Vector2(60, 0))
	ok(float(dr.get("bleed", 0.0)) <= 0.0, "a drone doesn't bleed")
	dr.dead = true
	# resin
	var c := _foe(room, Vector2(60, 0))
	_throw(room, "resin", Vector2(60, 0))
	var from: Vector2 = c.p
	var held := 0.0
	for i in range(int(8.0 * 60.0)):
		th.step(dt)
		room.tricks.step(dt)
		c.v = Vector2.ZERO if held == 0.0 else c.get("v", Vector2.ZERO)
		room.walk_to(c, room.player.p, 60.0, dt)
		if c.p.distance_to(from) < 1.0:
			held += dt
	ok(held > 4.0 and held < 6.0, "resin holds them by the feet, then they tear loose (%.1f s)" % held)
	th.pools.clear()
	c.dead = true
	# decoy
	var d := _foe(room, Vector2(120, 0))
	_throw(room, "decoy", Vector2(60, 40))
	var tg: Dictionary = room.target_of(d)
	ok(tg.get("ally") != null and tg.ally.has("decoy") and room.sees(d), "enemies go for the decoy, though they see you")
	var ph := float(room.player.hp)
	room.hurt_ally(tg.ally, 40.0, d.p)
	ok(float(tg.ally.hp) == th.DECOY_HP - 40.0 and float(room.player.hp) == ph, "what hits it doesn't hit you")
	room.bullets = [{"p": tg.p + Vector2(20, 0), "v": Vector2(-900, 0), "dmg": 10.0, "player": false, "life": 1.0, "col": Color.WHITE}]
	room.step_bullets(1.0 / 30.0)
	ok(room.bullets.is_empty() and float(tg.ally.hp) == th.DECOY_HP - 50.0, "it stops rounds")
	room.hurt_ally(tg.ally, 500.0, d.p)
	th.step(dt)
	ok(th.decoys.is_empty() and room.target_of(d).get("ally") == null, "broken, they turn back to you")
	_leave()

## The one thing each station sells and nobody else does (keepsakes.gd).
func test_station_specials():
	var K = load("res://src/stations/keepsakes.gd")
	var items = Items.new(g)
	var was := int(g.S.current)
	var missing: Array = []
	var wrong: Array = []
	var names := {}
	for si in range(g.db.systems.size()):
		var ports: Array = range(g.db.planets.size()).filter(func(w): return g.db.system_of(w) == si and g.exchange.ports(w).any(func(q): return str(q.kind) == "exchange"))
		for w in ports:
			g.S.current = w
			var on: Array = items.stock("modules").filter(func(i): return str(i.key).begins_with(K.PREFIX)).map(func(i): return str(i.key))
			var want: String = K.of(str(g.db.systems[si].key))
			if want == "" or on != [want]:
				missing.append(str(g.db.systems[si].key))
			names[str(g.decor.info(want).get("name", ""))] = true
			for z in Items.ZONES:
				if str(z.id) != "modules" and items.stock(str(z.id)).any(func(i): return str(i.kind) == "decor" and str(i.key).begins_with(K.PREFIX)):
					wrong.append(str(z.id))
	ok(missing.is_empty(), "every station shows its own special at Habitat Works%s" % ("" if missing.is_empty() else ": not " + ", ".join(missing)))
	ok(wrong.is_empty() and names.size() == K.ITEMS.size(), "no other shop has one, and all %d are different" % names.size())
	var parts: Array = K.ITEMS.keys().filter(func(k): return not ResourceLoader.exists("res://assets/voxel/%s%s.png" % [K.MODEL, k]) or (K.ITEMS[k].has("part") and not ResourceLoader.exists("res://assets/voxel/%s%s_m.png" % [K.MODEL, k])))
	ok(parts.is_empty(), "every special and its moving part is drawn")
	# its board hangs in every station, and says which shop
	var bare: Array = []
	for si in range(g.db.systems.size()):
		var key := str(g.db.systems[si].key)
		if not ResourceLoader.exists("res://assets/voxel/vx_as_relief_keep_%s.png" % key):
			bare.append(key + " (no board)")
			continue
		var w: int = g.db.capital_planet(si)
		g.S.current = w
		var o := {"wi": w, "label": "X", "region": g.exchange.FStyle.station_key(g, si)}
		g.exchange._swap(g.exchange.hall_scene(o), o)
		var room = g.exchange.node
		if room.ads.hung.size() < 2 or not room.ads.hung.all(func(b): return b.pic == key and float(b.wide) > 40.0):
			bare.append("%s (%d of %d walls)" % [key, room.ads.hung.size(), room.ads.fronts().size()])
		g.exchange.step_out()
	ok(bare.is_empty(), "every station hangs its special's banner in two places or more%s" % ("" if bare.is_empty() else ": not " + ", ".join(bare)))
	# only at its own station, never in a city or on open ground
	g.S.current = g.db.capital_planet(g.db.system_by_key("clan_hold"))
	g.S.credits = 1e5
	g.S.decor = g.decor.store_default()
	ok(not items.buy({"kind": "decor", "key": "keep_kepler"}) and g.decor.buy_lock("keep_kepler").contains(g.universe.station_name(0)), "a special can't be bought away from its station, and the card says where it is sold")
	ok(items.buy({"kind": "decor", "key": "keep_clan_hold"}) and g.decor.owned("keep_clan_hold") == 1 and g.decor.specials() == 1, "its own station sells it")
	items.city = true
	ok(items.keepsake() == "", "a city doesn't sell it")
	items.city = false
	# the galaxy map names it once you have been
	var win = load("res://src/ui/win_galaxy.gd").new(g.ui)
	var far: int = g.db.system_by_key("farwatch")
	var vis: Dictionary = g.galaxy.state().get("visited", {})
	var had: bool = vis.has(str(far))
	vis.erase(str(far))
	ok(not str(win.local_facts(far)[0]).contains("listening set"), "the map only hints at a station you haven't seen")
	vis[str(far)] = true
	g.galaxy.state()["visited"] = vis
	ok(str(win.local_facts(far)[0]).contains("listening set") and str(win.local_facts(far)[1]).length() > 20, "after a visit it names the special and the local food")
	if not had:
		vis.erase(str(far))
	g.S.current = was

## Decorate mode in the home base (base_decor.gd).
func test_decorate_base():
	var wi: int = g.base.base_wi()
	g.travel(wi)
	g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	var node = g.exchange.node
	var d = g.decor
	d.st().placed = []
	d.st().inv = {}
	var ui = node.decor_ui
	var r: Dictionary = node.first_room("quarters")
	node.player.p = node.at(r, 5.0, 4.0)
	ok(ui != null and ui.can_decorate(), "you can decorate your home base")
	d.grant("keep_kepler")
	ui.enter()
	ui.pick("keep_kepler")
	var spot := Vector2i(-1, -1)
	ui.hroom = int(r.id)
	for y in range(r.rect.size.y):
		for x in range(r.rect.size.x):
			if spot.x < 0 and ui.ok_tile(Vector2i(x, y), "main"):
				spot = Vector2i(x, y)
	ok(spot.x >= 0, "the quarters have a free tile")
	ui.hover = spot
	ui.click()
	var c := (Vector2(spot + (r.rect as Rect2i).position) + Vector2(0.5, 0.5)) * 24.0
	ok(d.placed_in(ui.space()).size() == 1 and node.blocked(c, 6.0), "a special stands in the room and blocks walking")
	ok(ui.tile_at(node.to_screen(c, ui.lift(c))) == spot, "the tile under the pointer is the one it stands on")
	ok(ui.tidy() == 0, "a piece in its place stays there")
	var bays: Array = node.rooms.filter(func(q): return ui.CLEAR.has(str(q.key)))
	ok(not bays.is_empty() and not ui.free_tile(int(bays[0].id), Vector2i(3, 3), "main"), "bays and corridors stay clear")
	# into another room
	var core: Dictionary = node.first_room("workshop")
	ui.hover = spot
	ui.click()
	ui.hroom = int(core.id)
	for y in range(core.rect.size.y):
		for x in range(core.rect.size.x):
			if ui.carry >= 0 and ui.ok_tile(Vector2i(x, y), "main"):
				ui.hover = Vector2i(x, y)
				ui.click()
	ok(ui.carry < 0 and d.placed_in(ui.space()).size() == 1 and not node.blocked(c, 6.0), "it can be carried into another room")
	# a room that is gone gives its pieces back
	d.st().placed[0].space = ui.prefix() + "9999"
	ok(ui.tidy() == 1 and d.owned("keep_kepler") == 1, "a piece whose room is gone is back in your inventory")
	ui.leave()
	d.st().inv = {}
	g.exchange.step_out()

## Your photos in frames on the base's walls (stations/pictures.gd).
func test_hang_photos():
	var pc = g.pictures
	var d = g.decor
	pc.st().shots = []
	d.st().placed = []
	d.st().inv = {}
	# a noisy picture is the worst case for its size in the save
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var img := Image.create(1280, 720, false, Image.FORMAT_RGBA8)
	for y in range(0, 720, 8):
		for x in range(0, 1280, 8):
			img.fill_rect(Rect2i(x, y, 8, 8), Color(rng.randf(), rng.randf(), rng.randf()))
	var id: int = pc.add(img)
	var s: Dictionary = pc.shot(id)
	ok(id > 0 and str(s.shape) == "wide" and maxi(pc.texture(id).get_width(), pc.texture(id).get_height()) == pc.LONG, "a photo lands in your album, made small")
	ok((s.pic as PackedByteArray).size() < 40000, "even a noisy one stays small (%d bytes)" % s.pic.size())
	ok([2.2, 1.0, 0.8, 1.6].map(func(a): return pc.shape_for(a)) == ["pano", "square", "tall", "wide"], "each shape of photo has its frame")
	for k in pc.rows():
		var o: Dictionary = pc.rows()[k]
		ok(ResourceLoader.exists("res://assets/voxel/%s.png" % o.model), "frame %s exists" % k)
	ok(d.inventory().is_empty() and d.buy_lock("photo_oak_wide_l") != "", "frames are not something you own or buy")
	# on a wall
	var wi: int = g.base.base_wi()
	g.travel(wi)
	g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	var node = g.exchange.node
	var ui = node.decor_ui
	var r: Dictionary = node.first_room("quarters")
	node.player.p = node.at(r, 5.0, 4.0)
	ui.enter()
	ui.pick_photo(id)
	ui.hroom = int(r.id)
	var spot := Vector2i(-1, -1)
	ui.hroom = int(r.id)
	for x in range(r.rect.size.x):
		ui.hover = Vector2i(x, 0)
		if spot.x < 0 and ui.ghost_fits():
			spot = ui.hover
	ok(spot.x >= 0, "the quarters have a wall for a large photo")
	ui.hover = spot
	ui.click()
	ok(pc.hanging() == [id] and pc.loose().is_empty() and ui.sel_key == "", "a click hangs it")
	var e: Dictionary = d.st().placed[0]
	ok(not ui.in_sight("photo_oak_wide_l", 12, 0), "a photo can't hang behind the bookshelf")
	var c: Vector2 = d.centre(e, ui.tiles_of(e))
	var stand := Vector2.INF
	for y in range(16, 46, 3):
		for x in range(-30, 31, 6):
			if stand == Vector2.INF and not node.blocked(c + Vector2(x, y), 5.0):
				stand = c + Vector2(x, y)
	ok(stand != Vector2.INF, "you can stand before it")
	ok(ui.tidy() == 0 and pc.near(ui, stand) == null, "it stays, and there is no prompt while you decorate")
	ui.click()
	ui.turn()
	ok(ui.carry == int(e.id) and str(e.key) == "photo_brass_wide_l", "in your hand, R changes its frame")
	ui.reframe(ui.look, false)
	ui.put_back()
	ok(str(e.key) == "photo_oak_wide_l" and int(e.x) == ui.anchor_for(e.key, 0).x, "putting it back undoes that")
	ui.leave()
	var n = pc.near(ui, stand)
	ok(n != null and str(n.kind) == "photo", "you can look at it")
	# the album's room: the one on the wall is never dropped
	var tiny := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for i in range(pc.MOST + 3):
		pc.add(tiny)
	ok((pc.st().shots as Array).size() == pc.MOST and not pc.shot(id).is_empty(), "a full album drops the oldest loose photo, not one on a wall")
	# in the save, and so in a copy of it
	var path := "user://test_pictures.save"
	ok(g.saver.save(path), "photos save")
	var back: Dictionary = g.saver.read(path)
	ok(back.pictures.shots[0].pic == s.pic and int(back.decor.placed[0].shot) == id, "and come back byte for byte, on their wall")
	for x in ["", ".bak1", ".bak2"]:
		if FileAccess.file_exists(path + x):
			DirAccess.remove_absolute(path + x)
	var old := {"credits": 1.0}
	g.stores.migrate(old, 15)
	ok((old.pictures.shots as Array).is_empty(), "an older save starts with an empty album")
	ok(d.remove(int(e.id)) and d.owned("photo_oak_wide_l") == 0 and pc.loose().size() == pc.MOST, "taken down, it is back in your album")
	pc.st().shots = []
	g.exchange.step_out()
