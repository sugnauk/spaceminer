extends RefCounted
## Named bosses who carry the rare gear (src/onfoot/bosses.gd): their
## contracts, the fight, the drops, and nothing of theirs for sale. Run as
## part of the headless suite in tests.gd (dev: -- --smoke --group=bosses).

const Bosses := preload("res://src/onfoot/bosses.gd")
const Tactics := preload("res://src/onfoot/foe_tactics.gd")
const Suits := preload("res://src/onfoot/suits.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_boss_table, test_boss_contracts, test_boss_drops, test_boss_sites, test_boss_landing, test_not_for_sale, test_collection]

func ok(c: bool, what: String):
	t.ok(c, what)

func system_of(key: String) -> int:
	var all: Array = g.regions.systems_in(str(Bosses.TABLE[key].region))
	return int(all[0])

func open_all():
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.S.unlocked = g.db.planets.size()
	g.ground.st().done = 40

func test_boss_table():
	var missing: Array = []
	for k in Bosses.TABLE:
		var d: Dictionary = Bosses.TABLE[k]
		if not Suits.is_set(str(d.set)) or not g.personal.WEAPONS.has(str(d.gun)) or g.regions.systems_in(str(d.region)).is_empty():
			missing.append(k)
		for n in ["fall0", "fall1", "down"]:
			if not FileAccess.file_exists("res://assets/voxel/vx_act_set_%s_%s.json" % [d.set, n]):
				missing.append("%s %s" % [d.set, n])
		if not Tactics.GUNS.has(str(d.gun)):
			missing.append(str(d.gun))
	ok(missing.is_empty(), "every boss has a real set, gun, region and a fall %s" % str(missing))
	ok(Bosses.odds(2) == [0.4, 0.15] and Bosses.odds(5) == [0.5, 0.25], "40% armour and 15% gun, up to 50% and 25% on Elite")

func test_boss_contracts():
	var b = g.bosses
	var si := system_of("ivy")
	ok(b.offer(si).is_empty(), "a new pilot isn't trusted with a named boss")
	open_all()
	for k in Bosses.TABLE:
		var m: Dictionary = b.offer(system_of(k))
		ok(str(m.get("named", "")) == k and str(m.boss) == str(Bosses.TABLE[k].name) and float(m.reward) > 0.0 and g.db.system_of(int(m.wi)) == system_of(k) and not "%" in str(m.desc),
			"%s is wanted in their own region (%s)" % [Bosses.TABLE[k].name, str(m.get("site", ""))])
	ok(b.offer(0).is_empty() or str(b.offer(0).named) == b.here(0), "and nowhere else")
	# on the real board, and taken from it
	g.S.current = g.db.planets.find(g.db.planets.filter(func(p): return g.db.system_of(g.db.planets.find(p)) == si)[0])
	g.ground.st().offers.legal = []
	var got: Array = g.ground.offers("legal").filter(func(o): return o.has("named"))
	ok(got.size() == 1 and g.ground.offers("legal").size() == 4, "the board posts one beside the usual jobs")
	ok(got.all(func(o): return str(o.get("mtwist", "")) != "flee"), "they don't run off with their armour")
	var pic = b.portrait(got[0], Vector2(200, 200))
	ok(pic != null and str(pic.look.torso) == "oni", "the contract carries their picture")
	pic.free()
	ok(b.portrait({"type": "bounty"}, Vector2(200, 200)) == null, "an ordinary bounty has none")
	# after a win it comes back now and then, never while you're on it
	b.st().wins = {"ivy": 1}
	var n := 0
	for i in range(200):
		n += 0 if b.offer(si).is_empty() else 1
	ok(n > 60 and n < 140, "after a win the contract is back about half the time (%d of 200)" % n)
	g.ground.st().active = got[0]
	ok(range(40).all(func(_i): return b.offer(si).is_empty()), "not while you're on it")
	g.ground.st().active = {}
	var pay0: float = b.make("ivy", si).reward
	own_all("ivy")
	ok(b.all_won("ivy") and float(b.make("ivy", si).reward) > pay0 * 1.6, "with all of it yours, the job pays far more instead")

func own_all(key: String):
	for sl in Suits.SLOTS:
		g.personal.grant(sl, str(Bosses.TABLE[key].set))
	g.gear.rack().append({"key": str(Bosses.TABLE[key].gun), "r": 3})

func test_boss_drops():
	var b = g.bosses
	open_all()
	var si := system_of("king")
	var e := {"named": "king"}
	var tally := {"suit": 0, "gun": 0, "none": 0}
	for i in range(1200):
		var its: Array = b.spoils(e, {"tier": 5})
		tally.none += 1 if its.is_empty() else 0
		for it in its:
			tally[str(it.k).split(":")[0]] += 1
	ok(absi(int(tally.suit) - 600) < 70 and absi(int(tally.gun) - 300) < 60 and int(tally.none) > 350, "drops are luck: %s of 1200 wins" % str(tally))
	# one roll a contract, whatever you do
	var m := {"tier": 5}
	var w0: int = b.wins("king")
	var first: Array = b.spoils(e, m)
	ok(range(20).all(func(_i): return b.spoils(e, m) == first) and b.wins("king") == w0 + 1, "a second trip can't roll again")
	# never a piece you have
	g.personal.grant("helmet", "dread")
	g.loadout.locker()["suit:legs:dread"] = 1
	var seen := {}
	for i in range(200):
		for it in b.spoils(e, {"tier": 5}):
			seen[str(it.k)] = true
	ok(seen.has("suit:torso:dread") and not seen.has("suit:helmet:dread") and not seen.has("suit:legs:dread"), "only pieces you don't have drop %s" % str(seen.keys()))
	g.loadout.locker().erase("suit:legs:dread")
	own_all("king")
	ok(range(60).all(func(_i): return b.spoils(e, {"tier": 5}).is_empty()), "nothing twice")
	ok(b.spoils({}, {"tier": 5}).is_empty(), "nobody else drops any of it")

## Each boss on their own ground, fought in armour with their own gun.
func test_boss_sites():
	open_all()
	for k in ["ivy", "dax", "tinman", "king"]:
		var d: Dictionary = Bosses.TABLE[k]
		var m: Dictionary = g.bosses.make(k, system_of(k))
		g.S.current = int(m.wi)
		g.ground.st().active = m
		ok(g.ground.board(), "%s: board %s" % [d.name, m.site])
		var room = g.scenes.mode_node
		ok(str(room.theme()) == str(d.theme), "%s: a %s" % [d.name, d.theme])
		var them: Array = room.enemies.filter(func(x): return x.has("named"))
		ok(them.size() == 1 and them[0].boss and str(them[0].name) == str(d.name) and str(room.feel.foe_gun(them[0])) == str(d.gun), "%s: one of them, with the gun" % d.name)
		var e: Dictionary = them[0]
		room.enemies = [e]
		room.player.hp = 9000.0
		room.player.p = room.clear_spot(e.p + Vector2(60, 0))
		e.state = "fight"
		e.cool = 0.0
		var shots := 0
		for i in range(300):
			room.step_enemy(e, 1.0 / 60.0)
			shots = maxi(shots, room.bullets.size())
		ok(shots > 0, "%s: shoots back" % d.name)
		m.spoils = ["suit:torso:%s" % d.set, "gun:%s:3" % d.gun]
		room.hurt_enemy(e, 99999.0, room.player.p)
		var body: Array = room.drops.filter(func(x): return str(x.kind) == "body")
		ok(e.dead and body.size() == 1 and body[0].items.any(func(it): return str(it.k) == "suit:torso:" + str(d.set)) and body[0].items.any(func(it): return str(it.k) == "gun:%s:3" % d.gun), "%s: what they wore is on the body" % d.name)
		ok(room.acts.fallen.is_empty() or str(room.acts.fallen[-1].n) == "vx_act_set_" + str(d.set), "%s: falls in it" % d.name)
		room.leave()
		g.ground.abandon()

func test_boss_landing():
	open_all()
	var m: Dictionary = g.bosses.make("vesna", system_of("vesna"))
	ok(m.has("site_key") and bool(m.night) and str(g.sites.site(str(m.site_key)).kind) in ["camp", "bunker"], "Vesna Kroll camps on a planet, by night")
	g.S.current = int(m.wi)
	g.ground.st().active = m
	ok(g.sites.enter(str(m.site_key)), "land there")
	var room = g.scenes.mode_node
	var them: Array = room.enemies.filter(func(x): return x.has("named"))
	ok(them.size() == 1 and str(them[0].outfit.torso) == "kestrel" and str(them[0].gun) == "caromel", "she's there in the Kestrel suit")
	room.leave()
	if g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""
	g.ground.abandon()

func test_not_for_sale():
	var items = preload("res://src/stations/shop_items.gd").new(g)
	g.S.credits = 1.0e7
	var bad: Array = []
	for si in range(g.db.systems.size()):
		var ws: Array = range(g.db.planets.size()).filter(func(i): return g.db.system_of(i) == si)
		if ws.is_empty():
			continue
		g.S.current = ws[0]
		for it in items.stock("armour") + items.stock("guns"):
			if Bosses.earned(str(it.key)) or Bosses.earned_gun(str(it.key)):
				bad.append([si, it.key])
	ok(bad.is_empty(), "no station sells any of it %s" % str(bad))
	var cr := float(g.S.credits)
	ok(not items.buy_set("oni") and not g.personal.buy("torso", "dread") and float(g.S.credits) == cr, "nor takes money for it")
	ok(items.buy_set("marine"), "ordinary sets still sell")
	own_all("ivy")
	ok(items.buy_set("oni") and str(g.personal.look().torso) == "oni", "what you own you can still put on")
	# crates and other enemies
	var m: Dictionary = g.ground.make_offer(false, "clear")
	m.tier = 5
	m.foe = "rust"
	g.ground.st().active = m
	g.ground.board()
	var room = g.scenes.mode_node
	var found := {}
	var top := {"crate": 0, "guard": 0}
	for i in range(400):
		for it in room.crate_loot({"rare": false}):
			found[str(it.k)] = true
			if str(it.k).begins_with("gun:"):
				top.crate = maxi(int(top.crate), int(str(it.k).split(":")[2]))
		for it in room.body_loot({"boss": false, "name": "x"}):
			found[str(it.k)] = true
			if str(it.k).begins_with("gun:"):
				top.guard = maxi(int(top.guard), int(str(it.k).split(":")[2]))
	bad = found.keys().filter(func(k): return (str(k).begins_with("suit:") and Bosses.earned(str(k).split(":")[2])) or (str(k).begins_with("gun:") and Bosses.earned_gun(str(k).split(":")[1])))
	ok(bad.is_empty(), "no crate or guard has any of it %s" % str(bad))
	ok(int(top.guard) == 0 and int(top.crate) == 2, "guards carry Common guns, crates up to Epic %s" % str(top))
	room.leave()
	g.ground.abandon()
	ok(range(40).all(func(_i): return not Bosses.earned_gun(str(g.crafting.bp(g.crafting.roll("vault", 5, 1.0)).get("gun", "")))), "no vault has their blueprints")

## The armoury as a collection (stations/armoury_wall.gd, home_base.gd): every
## gun and suit has one place, none is empty, and the bosses' stand apart.
func test_collection():
	var AW = load("res://src/stations/armoury_wall.gd")
	var hm = g.home
	var named: Array = Bosses.TABLE.values().map(func(b): return str(b.gun))
	var bad: Array = []
	for walls in range(1, 5):
		for n in range(walls * 4 + 1):
			for rare in range(n + 1):
				var guns: Array = []
				for i in range(n):
					guns.append({"key": named[i % named.size()] if i < rare else "rifle", "r": 1})
				var got: Dictionary = AW.arrange(guns, walls)
				var seen: Array = []
				for l in got.boards + got.walls:
					seen.append_array(l)
					if l.size() > 4:
						bad.append("crowded %d/%d/%d" % [walls, n, rare])
				seen.sort()
				if seen != range(n) or got.boards.size() - 1 + got.walls.size() != walls:
					bad.append("%d walls, %d guns, %d named" % [walls, n, rare])
	ok(bad.is_empty(), "every gun has one place on the walls, however many there are %s" % str(bad.slice(0, 4)))
	for k in range(4):
		if not FileAccess.file_exists("res://assets/voxel/vx_arm_wall_%d.json" % k):
			bad.append(k)
	for k in named:
		if not FileAccess.file_exists("res://assets/voxel/vx_arm_named_%s.json" % k):
			bad.append(k)
	ok(bad.is_empty(), "a wall for every number of guns, a brass plate for every boss's gun %s" % str(bad))
	# in the room, and closing up when a gun or a suit goes
	var st: Dictionary = hm.st()
	var was: Array = [st.guns.duplicate(true), st.arm.duplicate(), g.personal.st().duplicate(true), g.gear.st().duplicate(true)]
	st.arm = {"wall": 2, "pod": 1}
	st.guns.clear()
	for k in ["rifle", "arc9", "dmr", "smg"]:
		st.guns.append({"key": k, "r": 1})
	for sl in ["helmet", "torso", "legs"]:
		g.personal.st().owned[sl] = ["marine", "dread", "courier"]
		g.personal.wear(sl, "marine")
	g.personal.st().guns = [{"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	var ex = g.exchange
	g.travel(g.base.base_wi())
	for q in ex.ports(g.base.base_wi()):
		if str(q.kind) == "base":
			ex.dock(q)
	if ex.in_hangar():
		ex.to_concourse()
	var room = ex.node
	ok(room.arm_boards.size() == 1 and room.arm_boards[0][2] == [1] and room.arm_walls.map(func(w): return w[2]) == [[0, 2], [3]], "the Arc-9 hangs in the middle, the rest share the two walls: %s" % str(room.arm_walls))
	ok(room.stand_spots.size() == 2 and room.stand_spots[0][2].rare and str(room.stand_spots[0][2].e.key) == "dread" and not room.stand_spots[1][2].rare, "the Dread King stands on a plinth, the Courier in a pod")
	var solids: int = room.solids.size()
	for s in room.stations:
		if str(s.kind) == "gun_bay" and int(s.i) == 1:
			room.near = s
	room.player.seated = false
	room.interact()
	room.step_armoury()
	ok(g.personal.st().guns.any(func(x): return str(x.key) == "arc9") and room.arm_boards[0][2].is_empty() and st.guns.size() == 3, "you take it off the board, and the hall closes up")
	st.guns.pop_back()
	room.step_armoury()
	ok(room.arm_walls.map(func(w): return w[2]) == [[0], [1]], "a gun fewer leaves no gap on a wall")
	for sl in ["helmet", "torso", "legs"]:
		g.personal.st().owned[sl].erase("courier")
	room.step_armoury()
	ok(room.stand_spots.size() == 1 and room.solids.size() == solids - 1, "nor does a suit fewer on the floor")
	ex.undock()
	if ex.node != null and ex.node.has_method("room_at") and float(ex.node.launch) >= 0.0:
		ex.launch_done()
	if ex.in_hangar():
		ex.node.start_launch()
		ex.launch_done()
	ok(not ex.inside(), "and back out to space")
	st.guns = was[0]
	st.arm = was[1]
	g.personal.st().merge(was[2], true)
	g.gear.st().merge(was[3], true)
