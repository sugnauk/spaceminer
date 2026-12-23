extends RefCounted
## The consumables floor: combat stims, throwables and shield cells
## (src/onfoot/boosts.gd), and that no two shops sell the same goods.

const Boosts := preload("res://src/onfoot/boosts.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Plans := preload("res://src/stations/station_plans.gd")
const MotherPlans := preload("res://src/stations/mother_plans.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_no_overlap, test_regional_food, test_buying, test_in_a_fight]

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
	for k in Plans.PLANS:
		var s: Dictionary = Plans.PLANS[k].shops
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
	room.player.p = room.room_centre(4)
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
