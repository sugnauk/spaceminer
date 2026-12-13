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
	return [test_drones, test_spill_and_haul, test_full_hold, test_board, test_traffic_raid, test_runner_contract, test_heist_contract]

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
	ok(not ctl.is_empty() and str(ctl.ctx) == "flight", "the haul key is a flight key")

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
