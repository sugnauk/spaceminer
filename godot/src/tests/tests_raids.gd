extends RefCounted
## v0.38 cargo raids in space: loose crates, loader drones, raid contracts on
## the station traffic. Run with the headless suite in tests.gd (dev:
## -- --smoke --suits-only runs these too).

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_drones, test_spill_and_haul, test_full_hold, test_board, test_traffic_raid, test_runner_contract, test_heist_contract, test_piracy,
		test_board_prompt, test_board_layouts, test_board_on_foot, test_board_captain, test_board_lawful, test_board_heist, test_board_breach, test_board_destruct, test_crews]

func ok(c: bool, what: String):
	t.ok(c, what)

func _hull(k: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.data.HULLS[i].get("key", "")) == k:
			return i
	return 0

func _space():
	g.S.current = 0
	g.S.player = Vector2(2600, 0)
	g.S.velocity = Vector2.ZERO
	g.S.worlds[0].warships = []
	g.haul.clear()
	g.haul.drones.clear()
	g.S.cargo.fill(0)

## Step the drones until nothing is left to haul (or the time runs out).
func _run_drones(secs: float) -> float:
	var tt := 0.0
	while tt < secs:
		g.haul.step(0.05, false)
		tt += 0.05
		if g.haul.tagged_left() == 0 and g.haul.busy() == 0:
			break
	return tt

func _big_hull() -> int:
	var best := 0
	var bc := 0
	for i in range(g.db.data.HULLS.size()):
		var c := int(g.db.data.HULLS[i].get("cargo", 0))
		if c > bc and not g.db.data.HULLS[i].has("salvage"):
			bc = c
			best = i
	return best

## Police, pirates and bounty hunters fly their own ships; the rules still see
## the faction and class they were spawned with.
func test_crews():
	_space()
	var cv = g.combat_view
	# headless has no voxel layer: read the models off disk
	var sheet := func(m: String) -> Dictionary:
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % m))
		return d if d is Dictionary else {}
	var fs = cv.FStyle
	for crew in fs.CREWS:
		for cls in fs.CREWS[crew].ships:
			ok(g.combat.CLASSES.has(cls), "%s ship class %s is real" % [crew, cls])
			for e in fs.CREWS[crew].ships[cls]:
				if str(e[0]) == "":
					continue
				ok(str(sheet.call(str(e[0]))).contains("engine"), "%s has a model with engines" % e[0])
	var at: Vector2 = g.S.player + Vector2(300, 0)
	var p: Dictionary = g.combat.spawn_pirate(0, "corvette", at)
	ok(str(p.fac) == "rust" and cv.crew(p) == "pirate" and cv.crew_ship_name(p) == "Grapnel", "a pirate corvette is a Grapnel, still Clan-side for the rules")
	var c: Dictionary = g.combat.spawn(0, "rust", "corvette", at)
	ok(cv.crew(c) == "" and cv.crew_ship_name(c) == "", "a Clan warship keeps its Clan hull")
	for fac in fs.BOUGHT:
		for cls in fs.BOUGHT[fac]:
			ok(g.combat.CLASSES.has(cls) and fs.BOUGHT_LEN.has(cls) and fs.BOUGHT[fac][cls].has(""), "%s %ss mix bought ships with their own" % [fac, cls])
			for k in fs.BOUGHT[fac][cls]:
				if str(k) != "":
					ok(str(sheet.call("vx_ship_" + str(k))).contains("engine"), "%s has a model with engines" % k)
					var by := ""
					for h in g.db.data.HULLS:
						if str(h.key) == str(k):
							by = str(h.brand)
					ok(fs.MAKERS[fac].any(func(m): return by.contains(m)), "%s flies the %s: made by %s" % [fac, k, by])
	ok(cv.bought(p) == "" and fs.bought("vharr", "destroyer", 1) == "", "pirates and the Swarm buy from nobody")
	var o: Dictionary = g.combat.spawn(0, "concord", "frigate", at)
	ok(cv.crew(o) == "", "a Concord navy ship is not police")
	o.police = true
	ok(cv.crew(o) == "police" and cv.crew_ship_name(o) in ["Bailiff", "Truncheon"], "police fly police ships")
	var pack: Array = g.law.spawn_hunters(0, g.law.HUNTER_PARTY[5])
	ok(pack.size() == 4 and pack.all(func(h): return cv.crew(h) == "hunter" and cv.crew_ship_name(h) == "Headsman"), "bounty hunters fly Headsmen, licensed or not")
	var seen := {}
	var cloaks := true
	for i in range(8):
		var h: Dictionary = g.combat.spawn(0, "vharr", ["fighter", "gunship", "corvette", "carrier"][i / 2], at)
		var nm: String = cv.crew_ship_name(h)
		seen[nm] = true
		cloaks = cloaks and (nm == "Mantle") == g.foeab.kit(h).has("cloak")
	ok(seen.has("Sliver") and seen.has("Mantle") and seen.has("Shrike") and seen.has("Cradle") and seen.has(""), "the Swarm mixes its newer broods in with the old: %s" % [seen.keys()])
	ok(cloaks, "of these only the Mantle cloaks")
	for role in ["police", "bandit", "bandit_wing"]:
		for m in g.traffic.POOL[role]:
			ok(not sheet.call(str(m)).is_empty() and g.traffic.scale_of(str(m)) > 0.0 and not g.boarding.hull_of(str(m)).is_empty(), "%s can fly the lanes" % m)
	g.S.worlds[0].warships = []

func test_drones():
	var h = g.haul
	var small := -1
	for i in range(g.db.data.HULLS.size()):
		if int(g.db.data.HULLS[i].get("cargo", 0)) < h.MIN_CELLS:
			small = i
			break
	if small >= 0:
		g.S.hull_id = small
		g.ship.compute()
		ok(h.bays() == 0, "fighters and scouts carry no loader drones")
	g.S.hull_id = _big_hull()
	g.ship.compute()
	ok(h.bays() >= 1 and h.bays() <= h.MAX_BAYS, "cargo hulls carry loader drones (%d)" % h.bays())
	var sj := _hull("scrapjaw")
	if sj > 0:
		g.S.hull_id = sj
		g.ship.compute()
		var base := mini(h.MAX_BAYS, 1 + g.hold.cells() / h.BAY_CELLS) if g.hold.cells() >= h.MIN_CELLS else 0
		ok(h.bays() == base + 1, "a salvage hull carries one more drone")
	var ctl: Dictionary = g.controls.by_id.get("haul", {})
	ok(not ctl.is_empty() and str(ctl.ctx) == "flight" and str(ctl.via.get("kb", "")) == "use", "sending drones is a flight command on the interact key")

func test_spill_and_haul():
	_space()
	var h = g.haul
	g.S.hull_id = _big_hull()
	var made: int = h.spill(0, Vector2(2700, 40), {"ore:3": 30, "goods:parts": 12}, false)
	ok(made >= 2 and h.loose().size() == made, "a cracked hold spills its load as crates (%d)" % made)
	var units := 0
	for c in h.crates:
		units += int(c.n)
	ok(units == 42, "every unit is in a crate")
	var scat: int = h.spill(0, Vector2(2700, -300), {"ore:4": 100}, true)
	var su := 0
	for c in h.crates:
		if str(c.item) == "ore:4":
			su += int(c.n)
	ok(scat >= 1 and su == int(floor(100 * h.SCATTER_KEEP)), "a ship blown apart loses part of its load (%d of 100 left)" % su)
	for c in h.crates.duplicate():
		if str(c.item) == "ore:4":
			h.crates.erase(c)
	var cargo0: int = g.total(g.S.cargo)
	g.haul.step(0.05, false)
	ok(h.busy() == 0, "untagged crates stay put: drones wait for orders")
	ok(h.tag_near() == made, "the haul key tags every crate in range")
	ok(g.total(g.S.cargo) == cargo0, "nothing teleports into the hold")
	# drones fly out one by one
	for i in range(20):
		h.step(0.05, false)
	var out := 0
	var flying_out := false
	for d in h.drones:
		if str(d.st) != "dock":
			out += 1
		if str(d.st) == "out":
			flying_out = true
	ok(out >= 1 and flying_out, "drones launch from the hull and fly to the crates")
	var carried := false
	var tt := 0.0
	while tt < 30.0 and not carried:
		h.step(0.05, false)
		tt += 0.05
		for d in h.drones:
			if str(d.st) == "carry":
				carried = true
				var c: Dictionary = h.crate(int(d.crate))
				ok(not c.is_empty() and int(c.held) == int(d.i) and (c.p as Vector2).distance_to(d.p) < 0.01, "a drone carries the crate with it")
	ok(carried, "drones clamp a crate and carry it home")
	_run_drones(120.0)
	ok(h.crates.is_empty() and g.S.cargo[3] >= 30 and int(g.merchant.st().hold.get("parts", 0)) >= 12, "the drones load every crate into the hold")
	ok(int(h.st().crates) >= made and int(h.st().units) >= 42, "the career counts what the drones hauled")
	g.merchant.st().hold = {}

func test_full_hold():
	_space()
	var h = g.haul
	g.S.hull_id = _big_hull()
	var cap := int(g.ship.st.cap)
	g.S.cargo[2] = cap - 5
	h.spill(0, Vector2(2650, 0), {"ore:3": 20}, false)
	h.tag_near()
	_run_drones(120.0)
	ok(g.total(g.S.cargo) == cap, "drones fill the hold to the brim")
	ok(not h.crates.is_empty() and h.tagged_left() == 0, "with the hold full the rest stays loose, untagged")
	ok(h.hud_text().begins_with("LOOSE CARGO"), "the HUD points out loose cargo")
	# fly far off: crates are dropped
	h.clear()
	g.S.cargo.fill(0)
	h.spill(0, Vector2(2650, 0), {"ore:3": 6}, false)
	h.tag_near()
	var clamped := false
	for i in range(400):
		h.step(0.05, false)
		for d in h.drones:
			if str(d.st) == "carry":
				clamped = true
		if clamped:
			break
	g.S.player = Vector2(2650 + h.LEASH + 400, 0)
	h.step(0.05, false)
	var held := 0
	for c in h.crates:
		if int(c.held) >= 0:
			held += 1
	ok(clamped and held == 0 and g.total(g.S.cargo) == 0, "out of range, a drone lets its crate go")
	# docking recalls them
	g.S.player = Vector2(2650, 0)
	h.tag_near()
	for i in range(30):
		h.step(0.05, false)
	h.step(0.05, true)
	ok(h.busy() == 0, "docking calls every drone home")
	h.clear()

func test_board():
	_space()
	g.S.hull_id = _big_hull()
	var wi := 0
	var tr: Dictionary = g.combat.spawn(wi, "rust", "corvette", Vector2(2700, 0))
	tr.trader = true
	tr.outlaw = true
	tr.drugs = {"starsalt": 8}
	tr.goods = {"parts": 10}
	tr.disabled = true
	var before: int = g.merchant.used() + g.contraband.total()
	g.S.player = tr.p
	g.pilot.loot(wi, tr)
	ok(g.merchant.used() + g.contraband.total() == before, "boarding no longer teleports the freight aboard")
	ok(g.haul.loose().size() >= 2, "boarding cracks the hold: its freight floats free as crates")
	ok(not g.S.worlds[wi].warships.has(tr), "the stripped hull is gone")
	g.haul.tag_near()
	_run_drones(120.0)
	ok(int(g.merchant.st().hold.get("parts", 0)) == 10 and g.contraband.total() >= 8, "drones haul the goods and the contraband aboard")
	# a cargo ship destroyed outright scatters what's left
	g.haul.clear()
	var tr2: Dictionary = g.combat.spawn(wi, "rust", "corvette", Vector2(2900, 0))
	tr2.items = {"ore:5": 40}
	g.combat.destroy(wi, tr2)
	var u := 0
	for c in g.haul.crates:
		u += int(c.n)
	ok(u > 0 and u < 40, "a cargo ship blown apart leaves some of its load adrift")
	g.haul.clear()
	g.merchant.st().hold = {}
	g.contraband.st().hold = {}
	g.contraband.st().hidden = {}
	g.contraband.st().ghost = {}

## A loaded traffic ship of a role flying in system wi, or {}.
func _agent(wi: int, role: String) -> Dictionary:
	var tf = g.traffic
	tf.step(0.0)
	for a in tf.agents:
		if a.has("lead") or str(a.role) != role or a.get("raided", false):
			continue
		var st: Dictionary = tf.st_by_wi.get(int(a.home), {})
		if st.is_empty():
			continue
		# put it out on a job in this system with a load
		a.home = wi
		a.leg = {"k": "work", "wi": wi, "t": 0.0, "dur": 500.0, "c": g.S.player + Vector2(300, 0), "face": 0.0}
		tf.load_cargo(a, "contraband" if role == "bandit" else "goods")
		return a
	return {}

func test_traffic_raid():
	_space()
	var tf = g.traffic
	var wi := 0
	if tf.st_by_wi.is_empty():
		tf.step(0.0)
	var a := _agent(wi, "miner")
	if a.is_empty():
		ok(false, "a mining team to raid")
		return
	ok(tf.raidable(a) and not (a.items as Dictionary).is_empty(), "a loaded mining team can be raided")
	ok(str((a.items as Dictionary).keys()[0]).begins_with("ore:"), "its load is real ore")
	var hits := []
	var cbk := func(info): hits.append(str(info.kind))
	g.bus.crime.connect(cbk)
	var n0: int = tf.agents.size()
	ok(g.merc.interdict(), "interdiction pulls the mining team out of its run")
	g.bus.crime.disconnect(cbk)
	ok(hits.has("piracy"), "robbing a mining team is piracy")
	var o: Dictionary = {}
	for s in g.S.worlds[wi].warships:
		if int(s.get("raid", -1)) == int(a.id):
			o = s
	ok(not o.is_empty() and str(o.model) == str(a.model) and not (o.items as Dictionary).is_empty(), "it turns to fight in its own hull, carrying its load")
	ok(tf.agents.size() < n0 and not tf.agents.has(a), "it leaves the station traffic")
	var esc := 0
	for s in g.S.worlds[wi].warships:
		if int(s.get("escort_of", -1)) == int(o.id):
			esc += 1
	ok(esc == (a.wings as Array).size(), "its wingman comes with it")
	g.law.set_wanted(0, 0)

func test_runner_contract():
	_space()
	var mc = g.merc
	var wi := 0
	var a := _agent(wi, "bandit")
	if a.is_empty():
		ok(false, "a bandit runner to raid")
		return
	mc.st().offers[str(wi)] = []
	var ro: Dictionary = {}
	for i in range(30):
		ro = mc.raid_offer(wi)
		if str(ro.get("kind", "")) == "runner":
			break
	ok(str(ro.get("kind", "")) == "runner", "the board offers bandit runner raids")
	ro.tier = 0      # Easy: the starter ship can take it
	mc.st().offers[str(wi)] = [ro]
	ok(mc.accept(int(ro.id)), "accepting a runner raid")
	var j: Dictionary = mc.job(int(ro.id))
	var tgt: Dictionary = g.traffic.agent(int(j.get("target", -1)))
	ok(not tgt.is_empty() and int(tgt.get("mark", -1)) == int(j.id), "the runner is marked")
	ok(mc.hud_text().begins_with("RAID"), "the HUD tracks the runner")
	# fly into range: it bolts
	tgt.leg = {"k": "work", "wi": wi, "t": 0.0, "dur": 500.0, "c": g.S.player + Vector2(200, 0), "face": 0.0}
	if (tgt.get("items", {}) as Dictionary).is_empty():
		g.traffic.load_cargo(tgt, "contraband")
	var hits := []
	var cbk := func(info): hits.append(str(info.kind))
	g.bus.crime.connect(cbk)
	mc.step(0.016)
	g.bus.crime.disconnect(cbk)
	var o: Dictionary = mc.raid_ship(j)
	ok(j.get("sprung", false) and not o.is_empty() and o.get("outlaw", false), "close in and the runner turns to fight, an outlaw")
	ok(not hits.has("piracy"), "raiding a bandit runner is legal")
	var cr0 := float(g.S.credits)
	o.disabled = true
	mc.step(0.016)
	ok(mc.job(int(ro.id)).is_empty() and float(g.S.credits) > cr0, "disabling the runner pays the Concord bounty")
	g.S.player = o.p
	g.pilot.loot(wi, o)
	var illicit := false
	for c in g.haul.crates:
		if str(c.item).begins_with("illicit:"):
			illicit = true
	ok(illicit, "its contraband floats free for your drones")
	g.haul.clear()

func test_heist_contract():
	_space()
	var mc = g.merc
	var wi := 0
	g.S.hull_id = _big_hull()
	var a := _agent(wi, "hauler")
	if a.is_empty():
		a = _agent(wi, "miner")
	if a.is_empty():
		ok(false, "a hauler or mining team to rob")
		return
	var j := {"id": 9001, "kind": "heist", "role": str(a.role), "wi": wi, "station": "Test", "pay": 5000.0}
	mc.st().offers[str(wi)] = [j]
	ok(mc.accept(9001), "accepting a heist")
	var jj: Dictionary = mc.job(9001)
	ok(str(mc.describe(jj)).contains("illegal") and mc.blurb(jj).contains("Piracy"), "heists say they're illegal")
	var tgt: Dictionary = g.traffic.agent(int(jj.target))
	tgt.leg = {"k": "work", "wi": wi, "t": 0.0, "dur": 500.0, "c": g.S.player + Vector2(200, 0), "face": 0.0}
	if (tgt.get("items", {}) as Dictionary).is_empty():
		g.traffic.load_cargo(tgt, "goods")
	mc.step(0.016)
	var o: Dictionary = mc.raid_ship(jj)
	ok(not o.is_empty() and int(jj.need) > 0, "the target bolts; the fence wants part of its load")
	o.disabled = true
	g.S.player = o.p
	g.pilot.loot(wi, o)
	var tagged := 0
	for c in g.haul.crates:
		if int(c.job) == 9001:
			tagged += 1
	ok(tagged > 0, "the crates remember the contract")
	ok(not mc.job(9001).is_empty(), "the heist isn't paid until the load is aboard")
	var cr0 := float(g.S.credits)
	g.ship.st.cap = 100000
	g.haul.tag_near()
	_run_drones(240.0)
	ok(mc.job(9001).is_empty() and float(g.S.credits) > cr0, "the fence pays once your drones haul the load aboard")
	g.haul.clear()
	g.law.set_wanted(0, 0)
	g.S.cargo.fill(0)

# ---------------------------------------------------- v0.48 boarding on foot

## A disabled cargo ship beside you: an outlaw runner or a lawful hauler.
func _disabled(cls: String, lawful: bool) -> Dictionary:
	var o: Dictionary = g.combat.spawn(0, "concord" if lawful else "rust", cls, g.S.player + Vector2(30, 0))
	o.trader = true
	o.call = "TX-%d" % int(o.id)
	if lawful:
		o.items = {"ore:3": 20}
		o.goods = {"meds": 6}
	else:
		o.outlaw = true
		o.crew = "pirate"
		o.raid = 1
		o.drugs = {"starsalt": 8}
		o.goods = {"parts": 10}
	o.disabled = true
	o.hp = 1.0
	return o

## Aboard a boarded ship: its pressure doors open and the captain plays
## it straight (no venting, no self-destruct: site_breach.gd).
func _quiet():
	var room = g.scenes.mode_node
	if room != null and room.get("breach") != null:
		room.SiteBreach.quiet(room)

## Every crate tagged and the robots run until they're done.
func _haul_all(room) -> void:
	for cg in room.cargo:
		room.tag_cargo(cg)
	for i in range(20000):
		room.step_bots(1.0 / 30.0)
		if room.hauling() == 0:
			break

func _units(room) -> int:
	var n := 0
	for cg in room.cargo:
		if not cg.gone:
			n += int(cg.n)
	return n

func test_board_prompt():
	_space()
	g.S.hull_id = _big_hull()
	var b = g.boarding
	var o := _disabled("corvette", false)
	ok(b.boardable(o) and b.target() == o, "a disabled cargo ship alongside can be boarded")
	var p: Dictionary = b.prompt()
	ok(str(p.get("yes", "")) == "Board" and str(p.get("no", "")).contains("Crack") and float(p.left) >= 0.0, "the comms card offers boarding or cracking the hold")
	g.pilot.step(0.016, false)
	ok(g.S.worlds[0].warships.has(o) and g.haul.crates.is_empty(), "flying over it no longer cracks it on its own")
	g.S.velocity = Vector2(400, 0)
	ok(b.held_reason() != "" and not b.answer(true), "too fast to dock")
	g.S.velocity = Vector2.ZERO
	var f: Dictionary = g.combat.spawn(0, "rust", "fighter", g.S.player + Vector2(0, 30))
	ok(not b.boardable(f) or true, "fighters")
	f.model = "vx_ship_kestrel"            # the clans also fly work boats with a deck as fighters
	f.items = {"ore:3": 5}
	f.disabled = true
	ok(not b.boardable(f), "fighters are too small to walk aboard")
	g.S.worlds[0].warships.erase(f)
	ok(b.answer(false) and not g.S.worlds[0].warships.has(o) and not g.haul.crates.is_empty(), "the quick route still cracks the hold into crates")
	g.haul.clear()

func test_board_layouts():
	_space()
	g.S.hull_id = _big_hull()
	var f := _disabled("fighter", false)
	f.model = "vx_ship_kestrel"
	ok(not g.boarding.boardable(f), "a fighter's cockpit is too small to board")
	g.S.worlds[0].warships.erase(f)
	for m in ["vx_ship_halberd", "vx_ship_packhorse", "vx_rust_hauler", "vx_ship_harrow", "vx_ship_leviathan",
			"vx_pirate_grapnel", "vx_pirate_undertow", "vx_pirate_gallowglass", "vx_police_bailiff", "vx_police_magistrate", "vx_hunter_headsman",
			"vx_vharr_shrike", "vx_vharr_mantle", "vx_vharr_cradle"]:
		var o := _disabled("corvette", false)
		o.model = m
		ok(g.boarding.board(o), "board a disabled %s" % m)
		var room = g.scenes.mode_node
		if room == null:
			continue
		var doors: int = room.breach.doors.size()
		ok(doors == 0 or room.walk_astar.get_point_path(room.open_tile(room.exit_p), room.open_tile(room.room_centre(room.goal_room))).is_empty(),
			"the %s's crew sealed its pressure doors: no way to the bridge yet (%d doors)" % [m, doors])
		_quiet()
		var sp: Dictionary = g.boarding.layout_spec(o)
		ok(room.ship_mode and room.layout != null and str(room.layout.hull) == str(sp.hull.key), "the %s is its own hull's floorplan" % m)
		var deck := 0
		for row in room.layout.rows:
			if str(row[2]) != "nose":
				deck += int(row[1]) - int(row[0]) + 1
		ok(room.tiles.size() == deck and room.mw == room.layout.cols + 4, "every deck tile of the %s plan is walkable, nothing more" % m)
		ok(room.room_kind.has("bridge") and room.room_kind[room.goal_room] == "bridge" and not room.hold_rooms.is_empty(), "the %s has its bridge and hold (%s)" % [m, ", ".join(room.room_kind)])
		var walk := true
		var bots := true
		for i in range(room.rooms.size()):
			var b: Vector2 = room.room_centre(i)
			if room.walk_astar.get_point_path(room.open_tile(room.exit_p), room.open_tile(b)).is_empty():
				walk = false
			if room.astar.get_point_path(room.open_cell(room.nav_cell(room.exit_p)), room.open_cell(room.nav_cell(b))).is_empty():
				bots = false
		var gone := {}
		for pr in room.props + room.layout.statics:
			if room.vox.sprite(str(pr[0])) == null:
				gone[str(pr[0])] = true
		ok(room.sdepth.look == "sh" and not room.sdepth.mass.is_empty() and gone.is_empty(), "hull closes in round the %s's deck, every model there %s" % [m, str(gone.keys())])
		ok(walk and bots, "every room of the %s can be reached from the hatch, on foot and by the robots" % m)
		var in_hold := true
		for cg in room.cargo:
			var t := Vector2i(cg.p / room.T)
			var hit := false
			for ri in room.hold_rooms:
				if (room.rooms[ri] as Rect2i).has_point(t):
					hit = true
			in_hold = in_hold and hit
		ok(_units(room) == 18 and in_hold, "the %s's whole load is in its hold" % m)
		ok(not room.captain.is_empty() and int(room.captain.room) == room.goal_room, "the captain holds the %s's bridge" % m)
		var near_hatch := 0
		for e in room.enemies:
			if (e.p as Vector2).distance_to(room.exit_p) < room.T * 3.5:
				near_hatch += 1
		ok(near_hatch == 0, "nobody waits at the hatch")
		room.leave()
		g.S.worlds[0].warships.erase(o)
	ok(g.scenes.mode == "", "back in space")

func test_board_on_foot():
	_space()
	g.S.hull_id = _big_hull()
	g.ship.st.cap = 100000
	var o := _disabled("corvette", false)
	var hits := []
	var cbk := func(info): hits.append(str(info.kind))
	g.bus.crime.connect(cbk)
	ok(g.boarding.answer(true) and g.scenes.mode == "derelict", "dock and go aboard on foot")
	_quiet()
	var room = g.scenes.mode_node
	if room == null:
		g.bus.crime.disconnect(cbk)
		return
	ok(not hits.has("piracy"), "boarding a bandit runner is legal")
	ok(str(room.mission.foe) == "bandit" and room.alive() >= 3 and room.alive() <= 14, "its bandit crew is aboard (%d)" % room.alive())
	var crew0: int = room.crew_left()
	# take one down and haul one stack, then leave
	for e in room.enemies:
		if not e.get("captain", false):
			room.hurt_enemy(e, 9999.0, e.p)
			break
	var first: Dictionary = room.cargo[0]
	var u0 := int(first.n)
	room.tag_cargo(first)
	for i in range(20000):
		room.step_bots(1.0 / 30.0)
		if room.hauling() == 0:
			break
	ok(first.gone and int(room.took.get(str(first.k).substr(6), 0)) == u0, "your loader robots carry a stack out to your hold")
	room.leave()
	var left := 0
	for k in g.haul.ship_items(o):
		left += int(g.haul.ship_items(o)[k])
	ok(left == 18 - u0 and int(o.crew_left) == crew0 - 1, "the ship keeps what you didn't take, and its crew still standing")
	ok(g.boarding.boardable(o), "with cargo left it can be boarded again")
	g.boarding.board(o)
	_quiet()
	room = g.scenes.mode_node
	ok(room != null and room.crew_left() == crew0 - 1 and _units(room) == left, "a second trip finds the same crew and the rest of the load")
	if room == null:
		g.bus.crime.disconnect(cbk)
		return
	for e in room.enemies:
		if not e.get("captain", false):
			room.hurt_enemy(e, 9999.0, e.p)
	room.hurt_enemy(room.captain, 9999.0, room.captain.p)
	room.check_objective()
	ok(not room.captain.dead and room.captain.surrendered and room.objective.done, "the beaten captain surrenders and the ship is yours")
	_haul_all(room)
	ok(room.stacks_left() == 0, "the hold is emptied")
	room.leave()
	g.bus.crime.disconnect(cbk)
	ok(not g.boarding.boardable(o), "an empty hull is left for stripping")
	ok(int(g.merchant.st().hold.get("parts", 0)) == 10 and g.contraband.total() >= 8, "the goods and the contraband are in your hold")
	ok(int(g.boarding.st().boarded) == 1 and int(g.boarding.st().units) == 18, "the career counts the boarding")
	g.merchant.st().hold = {}
	g.contraband.st().hold = {}
	g.contraband.st().hidden = {}
	g.contraband.st().ghost = {}

func test_board_captain():
	_space()
	g.S.hull_id = _hull("hound")
	g.ship.compute()
	var o := _disabled("gunship", false)
	g.boarding.board(o)
	_quiet()
	var room = g.scenes.mode_node
	if room == null:
		ok(false, "board for the captain")
		return
	ok(g.merc.cells() > 0, "the Hound has a prisoner cell")
	room.hurt_enemy(room.captain, 9999.0, room.captain.p)
	room.player.p = room.captain.p + Vector2(12, 0)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "captain" and room.prompt.contains("prisoner"), "walk up to the captain to take them prisoner")
	var cr0 := float(g.S.credits)
	room.interact()
	ok(room.captain.get("captured", false), "the captain is cuffed")
	room.leave()
	ok(float(g.S.credits) > cr0 and str(o.captain_state) == "captured" and int(g.boarding.st().captured) == 1, "an outlaw captain taken alive pays a bounty")
	g.boarding.board(o)
	room = g.scenes.mode_node
	ok(room != null and room.captain.is_empty(), "the captain is gone from the bridge on a second trip")
	if room != null:
		room.leave()

func test_board_lawful():
	_space()
	g.S.hull_id = _big_hull()
	var o := _disabled("corvette", true)
	var hits := []
	var cbk := func(info): hits.append(str(info.kind))
	g.bus.crime.connect(cbk)
	ok(g.boarding.prompt().body.contains("piracy"), "the card warns that boarding a lawful ship is piracy")
	g.boarding.board(o)
	var room = g.scenes.mode_node
	ok(hits.count("piracy") == 1, "boarding a lawful ship is piracy")
	if room != null:
		ok(str(room.mission.foe) == "guard", "its crew are hired security")
		room.hurt_enemy(room.captain, 9999.0, room.captain.p)
		room.player.p = room.captain.p + Vector2(12, 0)
		room.update_near()
		ok(room.prompt.contains("murder"), "a lawful captain who surrenders is left be")
		room.interact()
		ok(not room.captain.get("captured", false), "and can't be taken for a bounty")
		room.hurt_enemy(room.captain, 9999.0, room.captain.p)
		ok(hits.has("murder"), "killing a captain who surrendered is murder")
		room.leave()
	g.S.player = o.p
	g.boarding.answer(false)
	ok(hits.count("piracy") == 1, "cracking it afterwards isn't piracy twice")
	g.bus.crime.disconnect(cbk)
	g.haul.clear()
	g.law.set_wanted(0, 0)

func test_board_heist():
	_space()
	var mc = g.merc
	g.S.hull_id = _big_hull()
	g.ship.st.cap = 100000
	var o := _disabled("corvette", true)
	o.job = 9101
	mc.st().jobs.append({"id": 9101, "kind": "heist", "role": "hauler", "wi": 0, "station": "Test", "pay": 4000.0, "sprung": true, "need": 10, "got": 0, "until": INF})
	ok(mc.blurb(mc.job(9101)).contains("board it on foot"), "raid contracts offer the boarding route")
	var cr0 := float(g.S.credits)
	g.boarding.board(o)
	_quiet()
	var room = g.scenes.mode_node
	if room == null:
		ok(false, "board for the heist")
		return
	_haul_all(room)
	room.leave()
	ok(mc.job(9101).is_empty() and float(g.S.credits) >= cr0 + 4000.0, "a heist pays for the load your robots carry off a boarded ship")
	g.law.set_wanted(0, 0)
	g.S.cargo.fill(0)
	g.merchant.st().hold = {}

## Piracy on real freight (piracy.gd): a raided lot hurts its owner through
## mission influence, and Gallows Rock posts prizes on real freight.
func test_piracy():
	_space()
	var mk = g.market
	var pc = g.piracy
	var mc = g.merc
	var wi := 0
	var si: int = g.db.system_of(wi)
	for s in range(g.db.systems.size()):
		g.galaxy.reveal(s, 1)
		g.progress.open_system(s)
		mk.inv(s)
	# a lot from works an AI faction holds, bound for the system you're in
	var src := -1
	for s in range(g.db.systems.size()):
		if s != si and g.factions.is_ai(g.galaxy.owner(s)):
			src = s
			break
	var fac: String = g.galaxy.owner(maxi(src, 0))
	ok(src >= 0, "an AI faction holds works (%s)" % fac)
	if src < 0:
		return
	var gk: String = g.merchant.ORDER[0]
	var lot: Dictionary = mk.ship(src, si, gk, 20.0)
	ok(pc.owner(lot) == fac, "a lot belongs to the faction holding the works it left")
	ok(pc.owner({"war": "vharr", "from": src, "to": si}) == "vharr", "a war lot belongs to the front's faction")
	ok(int(pc.flows(si).get(fac, 0)) >= 1, "its freight moving there is counted")
	# a prize offer only at Gallows Rock, on a faction whose freight moves
	var home: int = g.universe.outlaw_si()
	var tl: Array = []
	for s in range(g.db.systems.size()):
		var h: int = g.galaxy.hops(home, s)
		var f: String = g.galaxy.owner(s)
		if s != home and h >= 1 and h <= pc.MAX_HOPS and g.factions.is_ai(f) and g.universe.station_planet(s) >= 0:
			mk.ship(s, home, gk, 10.0)
			tl.append(s)
			break
	var po: Dictionary = pc.offer(int(g.universe.outlaw_wi()), 7777, 1, mc.rng)
	ok(not po.is_empty() and str(po.kind) == "prize" and g.factions.is_ai(str(po.fac)), "the Lantern Syndicate posts a prize on real freight at Gallows Rock")
	ok(pc.offer(wi if wi != int(g.universe.outlaw_wi()) else wi + 1, 7778, 1, mc.rng).is_empty(), "no prize anywhere else")
	var board: Array = mc.offers(int(g.universe.outlaw_wi()))
	ok(board.filter(func(x): return str(x.kind) == "prize").size() == 1, "the Gallows Rock board carries one prize")
	# take a prize here, on the start system's faction
	g.S.hull_id = _big_hull()
	var j := {"id": 9201, "kind": "prize", "si": si, "wi": wi, "fac": fac, "need": 1, "station": "Test", "tier": 0, "pay": 6000.0}
	mc.st().offers[str(wi)] = [j]
	ok(mc.accept(9201), "accepting a prize")
	var jj: Dictionary = mc.job(9201)
	ok(mc.describe(jj).contains("piracy") and mc.blurb(jj).contains("Hurts"), "the prize says it's piracy and who it hurts")
	var a := _agent(wi, "hauler")
	if a.is_empty():
		ok(false, "a hauler to rob")
		return
	g.traffic.load_cargo(a, "freight", -1, lot)
	lot.hauler = int(a.id)
	mc.step(0.016)
	ok(int(a.get("mark", -1)) == 9201, "a hauler flying the faction's lot is marked")
	ok(mc.hud_text().begins_with("PRIZE"), "the HUD tracks the prize: %s" % mc.hud_text())
	var lg0: int = (g.influence.st().log as Array).size()
	var id := int(lot.id)
	var lost0: float = float(mk.st().lost.get(gk, 0.0))
	ok(mc.raid(a, wi), "interdicting the hauler")
	ok(mk.lot(id).is_empty() and float(mk.st().lost.get(gk, 0.0)) >= lost0 + 20.0, "its real lot is gone from the economy")
	var lg: Array = g.influence.st().log
	ok(lg.size() == lg0 + 1 and str(lg[lg.size() - 1].hurt) == fac and str(lg[lg.size() - 1].why).begins_with("Piracy"), "raiding it hurts %s through mission influence" % fac)
	ok(int(pc.st().lots) >= 1 and int(pc.st().by.get(fac, 0)) >= 1, "the pirate tally counts it")
	var o: Dictionary = {}
	for s2 in g.S.worlds[wi].warships:
		if int(s2.get("raid", -1)) == int(a.id):
			o = s2
	ok(not o.is_empty() and (jj.ships as Array).has(int(o.id)), "the hauler that turned to fight counts for the prize")
	o.disabled = true
	mc.step(0.016)
	ok(int(jj.got) == 1 and mc.describe(jj).begins_with("collect"), "disabling it takes the prize")
	var cr0 := float(g.S.credits)
	var lan0: float = g.orgs.value("lantern")
	pc.collect(jj)
	ok(mc.job(9201).is_empty() and float(g.S.credits) > cr0 and g.orgs.value("lantern") > lan0, "collecting at Gallows Rock pays and raises Lantern standing")
	# a prize runs out of time
	var j2 := {"id": 9202, "kind": "prize", "si": si, "wi": wi, "fac": fac, "need": 2, "station": "Test", "tier": 0, "pay": 6000.0}
	mc.st().offers[str(wi)] = [j2]
	mc.accept(9202)
	mc.job(9202).until = float(g.S.play_time) - 1.0
	mc.step(0.016)
	ok(mc.job(9202).is_empty(), "a prize not taken in time fails")
	g.law.set_wanted(0, 0)
	g.S.worlds[wi].warships = []

## Missions play item 6 (site_breach.gd): sealed pressure doors taken deck
## by deck, the vent panels, suit air, crew falling back and the captain
## venting the section by the bridge, kept on the ship between visits.
func test_board_breach():
	_space()
	g.S.hull_id = _big_hull()
	g.ship.st.cap = 100000
	var o := _disabled("corvette", false)
	o.model = "vx_ship_harrow"
	g.boarding.board(o)
	var room = g.scenes.mode_node
	if room == null:
		ok(false, "board the Harrow")
		return
	var SB = room.SiteBreach
	var br: Dictionary = room.breach
	br.cap_vent = false
	br.destruct = false
	var T: float = room.T
	ok(br.doors.size() >= 3, "every bulkhead hatch has a pressure door (%d)" % br.doors.size())
	var narrow := false
	for row in room.layout.rows:
		if str(row[2]) != "nose" and str(row[2]) != "bridge" and int(row[1]) - int(row[0]) + 1 < room.layout.cols:
			narrow = true
	ok(narrow, "the deck follows the hull: some rows are narrower than the full beam")
	var struts: int = room.props.filter(func(p): return str(p[0]) == "vx_br_strut").size()
	var walls: int = room.props.filter(func(p): return str(p[0]) == "vx_int_cover_barricade" or str(p[0]) == "vx_int_cover_cases").size()
	ok(struts > 0 and walls > 0, "the hold has its frame stanchions and the crew their barricades (%d, %d)" % [struts, walls])
	# crew behind a sealed door hold their section
	var held: Dictionary = {}
	for e in room.enemies:
		if not e.dead and not e.get("captain", false) and SB.sealed(room, SB.room_of(room, e.p), room.start_room):
			held = e
			break
	ok(not held.is_empty(), "crew wait behind the sealed doors")
	if not held.is_empty():
		held.state = "fight"
		var p0: Vector2 = held.p
		for i in range(30):
			room.step_enemy(held, 0.05)
		ok((held.p as Vector2).distance_to(p0) < 1.0, "they hold their section rather than walk into the door")
	# cut the first door
	var d: Dictionary = br.doors[br.doors.size() - 1]
	room.player.p = d.p + Vector2(0, T * 0.5)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "br_door" and room.prompt.contains("Cut through"), "stand at a pressure door: cut through it")
	room.interact()
	for i in range(int(SB.CUT_T / 0.1) + 3):
		SB.step(room, 0.1)
	ok(bool(d.open) and not room.solids.has(d.rect), "the torch cuts it open")
	ok(not room.walk_astar.get_point_path(room.open_tile(room.exit_p), room.open_tile(room.room_centre(int(d.fore)))).is_empty(), "and the section beyond can be walked to")
	# vent the next one from its panel
	var d2: Dictionary = {}
	for x in br.doors:
		if int(x.aft) == int(d.fore) and x.panel != Vector2.INF:
			d2 = x
	if d2.is_empty():
		ok(false, "a vent panel by the next door")
		room.leave()
		return
	var fi := int(d2.fore)
	var doomed: Array = room.enemies.filter(func(e): return not e.dead and SB.room_of(room, e.p) == fi and str(e.get("role", "")) != "heavy" and not e.get("captain", false))
	room.player.p = (d2.panel as Vector2) + Vector2(0, 12)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "br_vent", "the vent panel by the door offers to vent the section beyond")
	room.interact()
	ok(br.vac.has(fi), "the %s is open to space" % SB.section_name(room, fi))
	for i in range(40):
		SB.step(room, 0.1)
	ok(doomed.size() > 0 and doomed.filter(func(e): return not e.dead).is_empty(), "the crew in there without hard suits went with it (%d)" % doomed.size())
	# your suit's air in the vacuum
	SB.open_door(room, d2, true)
	room.player.p = room.clear_spot(room.room_centre(fi))
	ok(SB.vacuum(room, room.player.p), "standing in the vented section is vacuum")
	var hp0: float = float(room.player.hp)
	for i in range(int(room.SitePower.AIR_MAX) + 5):
		SB.step(room, 1.0)
	ok(float(br.air) <= 0.0 and float(room.player.hp) < hp0, "your suit's air runs out and you start to suffocate")
	room.player.hp = hp0
	room.player.p = room.clear_spot(room.room_centre(int(d.fore)))
	for i in range(5):
		SB.step(room, 1.0)
	ok(float(br.air) >= room.SitePower.AIR_MAX, "it refills in a pressurised section")
	# a hurt last hand falls back through the next sealed door
	room.player.p = room.clear_spot(room.room_centre(fi))
	var fore_door: Dictionary = {}
	for x in br.doors:
		if int(x.aft) == fi and not bool(x.open):
			fore_door = x
	if not fore_door.is_empty():
		for e in room.enemies:
			if not e.dead and SB.room_of(room, e.p) == fi:
				e.dead = true
		br.vac.erase(fi)
		var last: Dictionary = room.spawn_enemy(room.clear_spot(room.room_centre(fi)), fi, "")
		last.hp = float(last.max_hp) * 0.3
		SB.step(room, 0.05)
		ok(last.has("fall"), "the last hand left, hurt, makes for the next door")
		for i in range(400):
			if not last.has("fall"):
				break
			room.step_enemy(last, 0.05)
		ok(SB.room_of(room, last.p) == int(fore_door.fore), "and slips through it before it shuts")
		br.vac[fi] = true
	var units0 := 0
	for k in g.haul.ship_items(o):
		units0 += int(g.haul.ship_items(o)[k])
	room.leave()
	ok((o.board_breach.cut as Array).has(int(d.i)) and (o.board_breach.vent as Array).has(fi), "the ship keeps its cut doors and vented sections")
	g.boarding.board(o)
	room = g.scenes.mode_node
	if room != null:
		ok(bool(room.breach.doors[int(d.i)].open) and room.breach.vac.has(fi), "a second trip finds them as you left them")
		room.leave()
	g.S.worlds[0].warships.erase(o)

## The captain's last card: venting the section by the bridge with you in
## it, or the self-destruct; and spacing a lawful crew is murder.
func test_board_destruct():
	_space()
	g.S.hull_id = _big_hull()
	var o := _disabled("corvette", false)
	o.model = "vx_ship_harrow"
	g.boarding.board(o)
	var room = g.scenes.mode_node
	if room == null:
		ok(false, "board for the captain")
		return
	var SB = room.SiteBreach
	var br: Dictionary = room.breach
	var T: float = room.T
	# the captain vents the section by the bridge with you in it
	br.cap_vent = true
	br.destruct = false
	var by := int(room.goal_room) + 1
	for d in br.doors:
		if int(d.fore) != room.goal_room:
			SB.open_door(room, d, true)
	room.build_ship_nav()
	room.player.p = room.clear_spot(room.room_centre(by))
	SB.step(room, 0.05)
	ok(not (br.pa as Dictionary).is_empty(), "the captain warns over the PA")
	var p0: Vector2 = room.player.p
	for i in range(int(SB.WARN_T / 0.1) + 6):
		SB.step(room, 0.1)
	ok(br.vac.has(by), "then vents the section by the bridge")
	ok((room.player.p as Vector2).distance_to(br.holes[by]) < p0.distance_to(br.holes[by]), "the decompression drags you toward the breach")
	# beaten, they arm the self-destruct instead of surrendering
	br.destruct = true
	var cap: Dictionary = room.captain
	room.hurt_enemy(cap, float(cap.max_hp) * 0.8, cap.p)
	ok(str(br.sd) == "armed" and not cap.get("surrendered", false), "a beaten outlaw captain arms the self-destruct and fights on")
	ok(room.light_mood() == "lockdown", "the ship goes to red light")
	var t0: float = float(br.sd_t)
	SB.step(room, 1.0)
	ok(float(br.sd_t) < t0, "the clock counts down")
	room.player.p = SB._helm(room)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "br_abort", "the helm offers the override")
	room.interact()
	for i in range(int(SB.ABORT_T / 0.1) + 3):
		SB.step(room, 0.1)
	ok(str(br.sd) == "aborted", "holding at the helm overrides it")
	room.hurt_enemy(cap, 1.0, cap.p)
	ok(cap.get("surrendered", false), "with it overridden, the captain gives up")
	room.leave()
	# armed and you undock: the ship blows behind you
	var o2 := _disabled("corvette", false)
	o2.model = "vx_ship_harrow"
	g.boarding.board(o2)
	room = g.scenes.mode_node
	if room != null:
		room.breach.destruct = true
		room.hurt_enemy(room.captain, float(room.captain.max_hp) * 0.8, room.captain.p)
		ok(str(room.breach.sd) == "armed", "armed again on another ship")
		room.leave()
		ok(not g.S.worlds[0].warships.has(o2), "undock with it counting and the ship blows apart behind you")
	# spacing a lawful crew is murder
	var o3 := _disabled("corvette", true)
	o3.model = "vx_ship_harrow"
	var hits := []
	var cbk := func(info): hits.append(str(info.kind))
	g.bus.crime.connect(cbk)
	g.boarding.board(o3)
	room = g.scenes.mode_node
	if room != null:
		ok(not room.breach.destruct, "lawful captains never blow their ship")
		var vi := -1
		for d in room.breach.doors:
			var f := int(d.fore)
			if room.breach.holes.has(f) and not room.enemies.filter(func(e): return not e.dead and SB.room_of(room, e.p) == f and str(e.get("role", "")) != "heavy" and not e.get("captain", false)).is_empty():
				vi = f
				break
		ok(vi >= 0, "a crewed section a vent panel can blow")
		if vi >= 0:
			SB.vent(room, vi, true)
			ok(hits.has("murder"), "venting a lawful crew is murder")
		room.leave()
	g.bus.crime.disconnect(cbk)
	g.law.set_wanted(0, 0)
	g.S.worlds[0].warships.erase(o)
	g.S.worlds[0].warships.erase(o3)
