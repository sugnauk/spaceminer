extends RefCounted
## Everything in the game turns up in some mission (careers/casting.gd). The
## first suites go through the content tables and name whatever no mission uses,
## so new content that is left out fails here; the rest play what casting.gd
## hands out: kits, convoy goods, crates, stolen ships.

const Brood := preload("res://src/onfoot/brood.gd")
const Robots := preload("res://src/onfoot/foe_robots.gd")
const Wreckers := preload("res://src/onfoot/foe_wreckers.gd")
const Company := preload("res://src/onfoot/foe_company.gd")
const Hunting := preload("res://src/planets/hunting.gd")
const Biomes := preload("res://src/planets/biomes.gd")
const Quiet := preload("res://src/planets/quiet_life.gd")
const Giants := preload("res://src/planets/giants/giants.gd")
const Derelict := preload("res://src/stations/derelict.gd")
const Loot := preload("res://src/onfoot/crate_loot.gd")
const Personal := preload("res://src/onfoot/personal.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")
const Reveal := preload("res://src/ui/loot_reveal.gd")
const ShopItems := preload("res://src/stations/shop_items.gd")
const N := 400                   # jobs looked at: far more than any list is long

var t
var g
var h

func _init(tests):
	t = tests
	g = tests.g
	h = preload("res://src/tests/tests_missions.gd").new(tests)

func suites() -> Array:
	return [test_ships, test_foes, test_animals, test_goods, test_gear, test_crates, test_reveal, test_tiers, test_landing_again, test_kit, test_convoy, test_stolen, test_calls]

func ok(c: bool, what: String):
	t.ok(c, what)

## Names what is missing.
func all_in(want: Array, got: Dictionary, what: String):
	var out: Array = want.filter(func(k): return not got.has(k))
	ok(out.is_empty(), "%s in some mission (missing: %s)" % [what, ", ".join(out.map(func(k): return str(k)))])

func test_ships():
	t.fresh()
	var got := {}
	var ca = g.casting
	var sj = g.sjobs
	for i in range(N):
		for tier in range(5):
			got[ca.ship("prize", sj.PRIZE_SIZE[tier], i)] = true
			got[ca.ship("lift", sj.PARKED_SIZE[tier], i)] = true
		for c in g.travel_events.calls.SHIPS:
			got[ca.ship(c, [str(g.travel_events.calls.SHIPS[c][1])], i)] = true
	# the two you earn fly for the police and the pirates
	var crews := str(ca.FStyle.CREWS)
	for k in ["outrider", "gaff"]:
		ok("_" + k in crews, "the %s flies in a crew" % k)
		got["vx_ship_" + k] = true
	for m in preload("res://src/factions/kith_ships.gd").SHIPS:      # and the peaceful aliens fly their own (traffic.gd)
		got[m] = true
	all_in(g.db.data.HULLS.map(func(x): return "vx_ship_" + str(x.key)), got, "every ship")
	for part in ca.PARTS:
		for sz in ["S", "M", "L"]:
			ok(not ca.hulls(part, [sz]).is_empty(), "somebody can play %s in size %s" % [part, sz])
	ok(ca.hulls("suspect", ["S", "M", "L"]).all(func(x): return not ca.warship(x)), "no warship passes for an honest hauler")

func test_foes():
	var got := {}
	for d in [g.ground.TYPES, g.runs.RUNS]:
		for f in g.ground.FOES:
			if "\"%s\"" % f in str(d).replace("[", "[\"").replace("]", "\"]").replace(", ", "\", \""):
				got[f] = true
	got["wrecker"] = g.ground.WRECKERS > 0.0          # they take bandit jobs over
	all_in(g.ground.FOES.keys(), got, "every enemy crew")
	# and every kind among them. Not in the mix: led by rule or by story.
	var also := {"Vharr": ["brute", "officer", "carrier", "sketh"], "machine": ["warden"], "Wrecker": [], "company": ["gundrone"]}
	for c in [["Vharr", Brood], ["machine", Robots], ["Wrecker", Wreckers], ["company", Company]]:
		var mix := {}
		for tier in c[1].MIX:
			for k in tier:
				mix[k] = true
		all_in(c[1].KINDS.keys().filter(func(k): return not k in also[c[0]]), mix, "every %s kind" % c[0])

func test_animals():
	t.fresh()
	var wild := {}
	var lands := {}
	for si in range(g.db.systems.size()):
		for s in g.sites.sites_in_system(si):
			if str(s.kind) in ["camp", "crash", "ore", "cave", "bunker"]:
				lands[Biomes.key_of(s)] = true
				var hu: Array = Hunting.HUNTERS.get(Biomes.key_of(s), [])
				if not hu.is_empty():
					wild[hu[0]] = true
				for e in Biomes.of(s).herds:
					wild[str(e[0]).trim_suffix("_v2")] = true
				for e in Quiet.LAND.get(Biomes.key_of(s), []):
					wild[str(e[0])] = true
				if int(Biomes.of(s).birds) >= 0:
					wild["bird"] = true
				if load("res://src/planets/homes.gd").FOXES.has(Biomes.key_of(s)):
					wild["fox"] = true
	# not in the country: these live among people, in towns and cities
	var town := ["raccoon", "rat", "cat", "dog", "terrier", "ox", "hen", "goat", "pig", "piglet"]
	all_in(Hunting.GAME.keys().filter(func(k): return not k in town), wild, "every wild animal")
	all_in(Biomes.LANDS.keys(), lands, "every kind of country")
	var big := {}
	for k in g.haunts.HOMES:                          # one with a home is met there, once its system is charted
		g.progress.open_system(g.db.system_of(g.haunts.planet(k)))
	for k in Giants.KINDS:
		for si in range(g.db.systems.size()):
			if not g.giants.make(k, si).is_empty():
				big[k] = true
	all_in(Giants.KINDS.keys(), big, "every giant beast")

func test_goods():
	t.fresh()
	var ca = g.casting
	var got := {}
	var regs := {}
	for wi in range(g.db.planets.size()):
		regs[ca.region(g.db.system_of(wi))] = wi
	all_in(ca.ShopItems.REGION_MENU.keys(), regs, "every region")
	for r in regs:
		for i in range(N):
			var o := {"id": i, "tier": 3}
			got[ca.freight(o, int(regs[r]))] = true
			if o.has("thanks"):
				got[str(o.thanks.k)] = true
			for ill in [false, true]:
				for ty in ["clear", "hunt"]:
					var m := {"type": ty, "seed": i, "wi": int(regs[r]), "illegal": ill, "desc": "X."}
					ca.kit(m)
					if m.has("kit"):
						got[str(m.kit.k)] = true
	all_in(ca.Boosts.ITEMS.keys().filter(func(k): return not str(ca.Boosts.ITEMS[k].kind) in ["gift", "drug"]).map(func(k): return "boost:" + str(k)), got, "every stim and throwable")
	all_in(Personal.FOODS.keys().map(func(k): return "food:" + str(k)), got, "every dish")
	all_in(g.merchant.ORDER.map(func(k): return str(g.merchant.goods_name(k)).to_lower()), got, "every trade good")

func test_gear():
	t.fresh()
	var ca = g.casting
	var sets := {}
	var guns := {}
	for k in g.bosses.TABLE:
		sets[str(g.bosses.TABLE[k].set)] = true
		if str(g.bosses.TABLE[k].gun) != "":
			guns[str(g.bosses.TABLE[k].gun)] = true
	for si in range(g.db.systems.size()):
		sets[ca.Bosses.local_set(ca.region(si))] = true
		for k in ca.house_guns(si):
			guns[k] = true
	for k in ca.Bosses.sold_sets():
		sets[k] = true                # crates (onfoot/crate_loot.gd)
	for sk in g.db.data.STORIES:      # the target's own, off a story's finale
		guns[str(g.db.data.STORIES[sk].get("flagship", {}).get("gun", ""))] = true
	for l in Derelict.LOOT_GUNS.values():
		for k in l:
			guns[k] = true
	var parts := {}                   # made at your bench from what giants leave
	for k in Giants.KINDS:
		for x in Giants.KINDS[k].parts.values() + [Giants.KINDS[k].always]:
			parts[x] = true
	for b in g.crafting.bps():
		if str(b.get("item", "")).begins_with("suit:") and b.get("loot", {}).keys().any(func(x): return parts.has(x)):
			sets[str(b.item).get_slice(":", 2)] = true
	# The Strategos waits for its boss, who is still being built: its row in bosses.gd
	# TABLE makes this line do nothing, and then the line can go.
	all_in(ca.Suits.SET_ORDER, sets, "every suit of armour")
	all_in(ca.Guns.WEAPONS.keys(), guns, "every gun")
	var mods := {}                    # on better guns you find on site (derelict.gd)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in range(60):
		for k in guns:
			if k != "" and not ca.Bosses.earned_gun(k):
				for m in g.gmods.on(g.gmods.from_item(g.gmods.found("gun:%s:2" % k, rng))):
					mods[m] = true
	all_in(g.gmods.MODS.keys(), mods, "every gun attachment")

## What crates hold (onfoot/crate_loot.gd): every line of the table is a real
## thing you can take, boss gear is in none, and harder jobs pay better.
func test_crates():
	t.fresh()
	if g.scenes.in_mode():
		g.scenes.exit({})        # whatever the suite before left open
	g.S.current = 0
	g.S.worlds[0].warships = []
	var room = h._board("clear", 4243, {"foe": "guard", "mtwist": null, "dil": null})
	var lo = g.loadout
	var bad := {}
	var worth: Array = []            # mean sale value of a crate, by tier
	var tops: Array = []             # share of crates with something Epic or better
	var relics: Array = []
	var guns := {}
	for tier in range(1, 6):
		room.mission.tier = tier
		var v := 0.0
		var top := 0
		var rel := 0
		for i in range(1500):
			var its: Array = Loot.sort(room.merge(Loot.roll(room, {"rare": false})))
			var best := Loot.best(its)
			top += 1 if best != "" else 0
			rel += 1 if best != "" and Loot.band_of(best) == 3 else 0
			for e in its:
				var k := str(e.k)
				v += float(e.n) if k == "cr" else lo.value_of(k) * int(e.n)
				if int(e.n) < 1 or lo.item_name(k) in ["", k, k.get_slice(":", 1), k.get_slice(":", 2)]:
					bad[k] = true
				if k.begins_with("gun:"):
					guns[k.get_slice(":", 1)] = true
					if g.casting.Bosses.earned_gun(k.get_slice(":", 1)):
						bad[k] = true
				elif k.begins_with("suit:") and g.casting.Bosses.earned(k.get_slice(":", 2)):
					bad[k] = true
		worth.append(roundi(v / 1500.0))
		tops.append(top / 1500.0)
		relics.append(rel / 1500.0)
	if "--timings" in OS.get_cmdline_user_args():
		print("crates by tier: worth %s, epic or better %s, relic %s" % [worth, tops, relics])
	ok(bad.is_empty(), "every find is real and for the taking %s" % str(bad.keys()))
	for i in range(1, 5):
		ok(worth[i] > worth[i - 1] and tops[i] > tops[i - 1], "tier %d crates beat tier %d" % [i + 1, i])
	ok(tops[0] > 0.04 and relics[0] > 0.0, "even an Easy job can hold something great")
	ok(relics[4] < 0.15, "and Relic finds stay rare")
	ok(guns.size() >= 45, "guns from every house (%d)" % guns.size())
	# each line of each band gives what its band says
	for b in range(4):
		for l in Loot.TABLE[b]:
			for e in Loot._item(room, b, str(l[1]), int(l[3])):
				var sp := str(e.k).get_slice(":", 0)
				if str(e.k) != "cr" and sp in ["gun", "suit"]:
					ok(Loot.band_of(str(e.k)) >= mini(b, 2), "%s belongs in band %d" % [e.k, b])
	g.scenes.exit({})

## A crate is searched one find at a time (ui/loot_reveal.gd): what is still
## covered can't be taken, and what was found stays found.
func test_reveal():
	t.fresh()
	if g.scenes.in_mode():
		g.scenes.exit({})
	var room = h._board("clear", 4243, {"foe": "guard", "mtwist": null, "dil": null})
	var c := {"p": room.player.p, "open": false, "rare": false}
	room.crates.append(c)
	room.open_crate(c)
	var its: Array = c.items
	ok(its.size() > 1 and Reveal.found(its).is_empty(), "a crate opens with everything covered")
	ok(g.loadout.take_all(Reveal.found(its)).is_empty(), "nothing to take before the search")
	var cards := _reveals()
	ok(cards.size() == 1, "the crate's screen searches it (%d)" % cards.size())
	if cards.is_empty():
		g.scenes.exit({})
		return
	cards[0].search(0.9)
	var n1: int = Reveal.found(its).size()
	ok(n1 >= 1 and n1 < its.size(), "the first finds come up first (%d of %d)" % [n1, its.size()])
	room.close_loot()
	room.open_crate(c)
	ok(Reveal.found(its).size() == n1, "what you found stays found if you close it")
	for x in _reveals():
		for i in range(60):
			x.search(0.5)
	ok(Reveal.found(its).size() == its.size(), "and the search ends with all of it uncovered")
	# bodies are searched the same way
	var e: Dictionary = room.enemies[0]
	e.boss = true                            # (always something on a boss)
	var on: Array = []
	for i in range(40):
		room.drops.clear()
		room.leave_body(e)
		if not room.drops.is_empty():
			on = room.drops[0].items
			break
	ok(not on.is_empty() and Reveal.found(on).is_empty(), "everything on a body is covered")
	room.open_drop(room.drops[0])
	cards = _reveals().filter(func(n): return is_same(n.items, on))
	ok(cards.size() == 1, "searching it opens the same screen (%d)" % cards.size())
	for x in cards:
		for i in range(on.size() * 4):
			x.search(0.5)
	ok(Reveal.found(on).size() == on.size(), "which finds it all")
	room.close_loot()
	room.open_drop(room.drops[0])
	ok(Reveal.found(on).size() == on.size(), "once: it isn't covered again")
	room.close_loot()
	g.scenes.exit({})

func _reveals() -> Array:
	return g.get_tree().root.find_children("*", "HFlowContainer", true, false).filter(func(n): return n.get_script() == Reveal and not n.is_queued_for_deletion())

## One set of tiers for the whole game (onfoot/rarity.gd): prices and strength
## follow them, and no shop sells a Relic.
func test_tiers():
	t.fresh()
	if g.scenes.in_mode():
		g.scenes.exit({})
	var lo = g.loadout
	ok([lo.tier_of("gun:rifle:0"), lo.tier_of("gun:rifle:2"), lo.tier_of("chip"), lo.tier_of("jewel")] == [0, 2, Rarity.of("chip"), 3], "guns and valuables have a tier")
	var flat: Array = []
	for l in Loot.TABLE[0] + Loot.TABLE[1] + Loot.TABLE[2] + Loot.TABLE[3]:
		var k := str(l[1])
		if lo.LOOT.has(k) and not ResourceLoader.exists("res://assets/voxel/vx_find_%s.png" % k):
			flat.append(k)
	ok(flat.is_empty(), "every valuable of a crate has a model %s" % str(flat))
	for r in range(1, 4):
		ok(Rarity.PRICE[r] > Rarity.PRICE[r - 1] and Personal.RARITY_MULT[r] > Personal.RARITY_MULT[r - 1] and g.personal.mag_mult(r) > g.personal.mag_mult(r - 1), "%s guns cost more and are stronger" % Rarity.title(r))
	var it = ShopItems.new(g)
	var fine := 0
	var bad: Array = []
	for i in range(40):
		g.S.play_time = ShopItems.FINE_T * i + 10.0
		var guns: Array = it.graded([{"kind": "gun", "key": "smg"}, {"kind": "gun", "key": "rifle"}, {"kind": "gun", "key": "dmr"}])
		var cheap: Dictionary = guns.reduce(func(a, b): return a if g.personal.WEAPONS[a.key].price <= g.personal.WEAPONS[b.key].price else b)
		if int(cheap.get("r", 0)) > 0 or guns.any(func(x): return int(x.get("r", 0)) > 2):
			bad.append(i)
		fine += guns.filter(func(x): return int(x.get("r", 0)) == 2).size()
		if guns.filter(func(x): return int(x.get("r", 0)) == 1).size() != 1:
			bad.append(i)
	ok(bad.is_empty() and fine > 15 and fine < 38, "a shop has one Rare gun, sometimes an Epic, never a Relic (%d of 40 %s)" % [fine, bad])
	var cr0 := float(g.S.credits)
	g.S.credits = 1.0e6
	var p: float = it.gun_price("dmr", 2)
	ok(p > it.gun_price("dmr", 1) and it.gun_price("dmr", 1) > it.gun_price("dmr", 0), "a better copy costs more")
	ok(g.personal.buy_gun("dmr", 2, p) and is_equal_approx(float(g.S.credits), 1.0e6 - p), "and costs what the tag says")
	ok((lo.equipped() + lo.stowed()).any(func(x): return str(x.key) == "dmr" and int(x.r) == 2), "you get the copy you paid for")
	g.S.credits = cr0

## Landing again doesn't fill the crates you emptied.
func test_landing_again():
	t.fresh()
	if g.scenes.in_mode():
		g.scenes.exit({})        # whatever the suite before left open
	var s: Dictionary = g.sites.opened("somewhere")
	s["1"] = []
	ok(g.sites.opened("somewhere").has("1"), "an opened crate is remembered")
	g.S.play_time = float(g.S.get("play_time", 0.0)) + g.sites.RESTOCK + 1.0
	ok(g.sites.opened("somewhere").is_empty(), "and there are new ones in time")
	# in the place itself
	var key := ""
	for x in g.sites.all():
		if str(x.kind) == "camp":
			key = str(x.key)
			break
	for i in range(2):
		g.sites.enter(key)
		var room = g.scenes.mode_node
		if room.crates.is_empty():
			ok(false, "a camp has crates")
		elif i == 0:
			room.crates[0].open = true
			room.crates[0].items = [{"k": "gold", "n": 1}]
			room.save_crate(room.crates[0])
		else:
			ok(room.crates[0].open and str(room.crates[0].items[0].k) == "gold", "the crate you opened still holds what you left")
		g.scenes.exit({})

func test_kit():
	t.fresh()
	g.personal.st()["boosts"] = {}
	var m := {"type": "clear", "seed": 0, "wi": 0, "illegal": false, "desc": "Clear it."}
	while not m.has("kit"):
		m.seed += 1
		g.casting.kit(m)
	ok("You go in with their" in m.desc and "%" not in m.desc, "the card says what you are given: %s" % m.desc)
	m.kit = {"k": "boost:foam", "n": 2}
	g.casting.hand_kit(m)
	ok(g.boosts.count("foam") == 2, "you have it on site")
	g.boosts.add("foam", -2)
	g.casting.hand_kit(m)
	ok(g.boosts.count("foam") == 0, "once")
	var b: Dictionary = {"type": "beam", "seed": m.seed, "wi": 0, "illegal": false, "desc": "Safe work."}
	g.casting.kit(b)
	ok(not b.has("kit"), "nobody arms you for a puzzle")
	# walking in hands it over
	g.S.current = 0
	g.S.worlds[0].warships = []
	var room = h._board("rescue", 4242, {"foe": "machine", "kit": {"k": "boost:nail", "n": 2}, "mtwist": null, "dil": null})
	ok(room != null and g.boosts.count("nail") == 2, "boarding hands it over")
	ok(room.enemies.size() > 0, "machines hold the crew")
	g.scenes.exit({})

func test_convoy():
	t.fresh()
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	var o := {"id": 1, "faction": "concord", "kind": "convoy", "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": 0}
	var r := {"credits": 100.0, "items": {}, "rep": 1.0}
	while not str(o.get("thanks", {}).get("k", "")).begins_with("boost:"):
		o.id += 1
		o.tier = 0
		ok(g.jobs.make(o, r, 0), "a convoy can be posted") if o.id == 2 else g.jobs.make(o, r, 0)
	o.reward = r
	ok(g.casting.goods_name(str(o.thanks.k)) in o.text, "the card names what it carries: %s" % o.text)
	g.S.contracts.active.append(o)
	g.rocks.ensure(int(o.planet))
	g.jobs.spawn_convoy(o)
	var ships: Array = g.jobs.convoy(o)
	ok(ships.size() == int(o.n) and ships.all(func(s): return not g.boarding.hull_of(str(s.model)).is_empty()), "yard freighters fly in it")
	var k := str(o.thanks.k).get_slice(":", 1)
	g.personal.st()["boosts"] = {}
	g.economy.complete(o)
	ok(g.boosts.count(k) == 1, "and the crews thank you with some")

func test_stolen():
	t.fresh()
	var out: Dictionary = g.outlaws.roster()[0]
	g.S.current = int(out.wi)
	g.rocks.ensure(int(out.wi))
	g.S.worlds[int(out.wi)].warships = []
	g.outlaws.spawn(out)
	var a: Dictionary = g.outlaws.ace_ship(out)
	ok(str(a.get("model", "")) == g.outlaws.hull(out), "an outlaw flies the ship on the warrant")
	ok(g.casting.warship(g.boarding.hull_of(str(a.model))), "and it is a warship")
	var o := {"id": 77, "kind": "patrol", "faction": "concord", "planet": 0, "tier": 2, "site": Vector2(3000, 0)}
	g.sjobs.size(o)
	g.rocks.ensure(0)
	g.sjobs.setup(o)
	ok(g.sjobs.ships(o).all(func(s): return ResourceLoader.exists("res://assets/voxel/%s.json" % s.model)), "every suspect has a ship")

## Any hull can be the one that calls, and be walked through.
func test_calls():
	t.fresh()
	for x in g.casting.hulls("dead", ["M", "L"]):
		var o := {"cls": "corvette", "fac": "concord", "model": "vx_ship_" + str(x.key), "disabled": true}
		ok(g.boarding.walkable(o), "you can board a %s" % str(x.name))
