extends RefCounted
## v0.47 mission suite: plays every mission type to the end through the real
## game code (spawning, movement, combat hooks, the on-foot scene), checks it
## pays and lands in the mission record (mission_log.gd) as taken and
## finished. A type that can't be finished here is broken in the game.
## Also covers failure paths, mining under fire and trading through risk.
## Run with the headless suite in tests.gd (dev: -- --smoke --missions-only).

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_board_posts, test_space_classic, test_convoy, test_blockade, test_mining_under_fire,
		test_foot_types, test_foot_failures, test_merc, test_cargo, test_risk_trade, test_record, test_tiers, test_tiers_more, test_tier_places, test_local_contracts, test_playtest_fixes, test_contract_tabs, test_audit_board, test_contract_board, test_outlaw_port, test_story, test_story_dead_air, test_job_odds, test_story_forges, test_briefings, test_twists, test_foot_twists, test_deserted_power, test_deserted_places, test_work_places, test_dark_caves, test_facility_stealth, test_bunker_assault, test_site_depth, test_planet_jobs, test_hunting]

func ok(c: bool, what: String):
	t.ok(c, what)

func _log(key: String, what: String) -> int:
	return g.mlog.count(key, what)

# ------------------------------------------------------------- space board

var _n := 0
func _mk(kind: String, tier := 0, here := true) -> Dictionary:
	_n += 1
	var fac: String = "concord"
	var o := {"id": 7000 + _n, "faction": fac, "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
	var r := {"credits": 0.0, "rp": 0.0, "bp": 0, "items": {}, "rep": 10.0}
	ok(g.jobs.make(o, r, 0), "a %s mission can be made" % kind)
	o.reward = r
	if here and kind in ["convoy", "blockade", "extract"]:
		o.planet = int(g.S.current)
		o.site = g.jobs.rim_pos(int(g.S.current)) if kind != "extract" else g.jobs.ring_pos(int(g.S.current), TAU)
	g.S.contracts.offers.append(o)
	return o

func _space_setup():
	var fac: String = "concord"
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	g.S.unlocked = maxi(2, int(g.S.unlocked))
	g.S.standing[fac] = 55.0
	if not g.S.hull_owned.has(3):
		g.S.hull_owned.append(3)
	g.S.current = 0
	g.S.player = Vector2(0, 300)
	g.S.velocity = Vector2.ZERO
	g.S.worlds[0].warships = []

func test_board_posts():
	_space_setup()
	var kinds := {}
	for i in range(300):
		var o: Dictionary = g.economy.make_contract()
		if not o.is_empty():
			kinds[str(o.kind)] = true
	ok(kinds.has("convoy") and not kinds.has("blockade"), "the board posts convoy escorts; blockade runs come only from real blockades (conflict contracts)")
	ok(g.jobs.category({"kind": "convoy"}) == "escort" and g.contracts_app._space_cat({"kind": "blockade"}) == "combat", "convoys and blockades file under combat")

## The four classic field missions, start to finish, with the record.
func test_space_classic():
	_space_setup()
	var J = g.jobs
	var e = g.economy
	var ext := _mk("extract", 1, false)
	var bty := _mk("jumpers", 0, false)
	var sal := _mk("salvage", 0, false)
	var pro := _mk("prospect", 0, false)
	for o in [ext, bty, sal, pro]:
		ok(e.accept(int(o.id)), "took a %s mission" % o.kind)
	ok(_log("space:extract", "taken") == 1 and _log("space:salvage", "taken") == 1, "taking a mission is recorded")
	var wi := int(ext.planet)
	g.travel(wi)
	J.step(wi, g.S.player, 0.1)
	var hold: Array = g.empty_cargo()
	hold[int(ext.res)] = int(ext.n)
	g.industry.deliver(wi, hold, Vector2.ZERO, false)
	ok(not g.S.contracts.active.has(ext) and _log("space:extract", "done") == 1, "extraction played to the end")
	if int(bty.planet) != wi:
		g.travel(int(bty.planet))
	J.step(int(bty.planet), g.S.player, 0.1)
	var tgt: Dictionary = J.target_ship(bty)
	ok(not tgt.is_empty(), "the claim-jumper is out there")
	if not tgt.is_empty():
		g.combat.destroy(int(bty.planet), tgt)
	ok(not g.S.contracts.active.has(bty) and _log("space:jumpers", "done") == 1, "claim-jumper bounty played to the end")
	if int(sal.planet) != int(g.S.current):
		g.travel(int(sal.planet))
	for i in range(40):
		J.step(int(sal.planet), sal.site, 1.0)
	ok(not g.S.contracts.active.has(sal) and _log("space:salvage", "done") == 1, "salvage played to the end")
	for p in g.discoveries.open(int(pro.planet)):
		if int(p.id) == int(pro.poi):
			g.discoveries.claim(int(pro.planet), p)
	J.step(int(g.S.current), g.S.player, 0.1)
	ok(not g.S.contracts.active.has(pro) and _log("space:prospect", "done") == 1, "prospecting played to the end")
	g.travel(0)

## Clear raider waves off a convoy until enough freighters reach the rim.
func _run_convoy(o: Dictionary, kill_raiders: bool, kill_freighters := false) -> Dictionary:
	var J = g.jobs
	var wi := int(o.planet)
	var w: Dictionary = g.S.worlds[wi]
	var waves := 0
	for i in range(8000):
		var ships: Array = J.convoy(o)
		if not ships.is_empty():
			g.S.player = J.convoy_centre(ships) + Vector2(0, 60)
		if kill_freighters and not ships.is_empty():
			for x in ships:
				g.combat.destroy(wi, x)
		J.step(wi, g.S.player, 0.1)
		for x in w.warships.duplicate():
			if int(x.get("guard", -1)) == int(o.id) and x.has("prey"):
				if kill_raiders:
					g.combat.destroy(wi, x)
		waves = maxi(waves, int(o.get("wave", 0)))
		if not g.S.contracts.active.has(o):
			break
	return {"waves": waves}

func test_convoy():
	_space_setup()
	var o := _mk("convoy", 1)
	ok(int(o.n) == 3 and int(o.need) == 2 and int(o.waves) == 2, "a Standard convoy has 3 freighters, 2 must get through, 2 raider waves")
	var cr := float(g.S.credits)
	ok(g.economy.accept(int(o.id)), "took the convoy escort")
	ok(g.jobs.convoy(o).size() == 3, "the freighters form up when you take it here")
	var g0: Vector2 = g.jobs.convoy(o)[0].p
	g.S.player = Vector2(9000, 9000)
	g.jobs.step(0, g.S.player, 1.0)
	ok(g.jobs.convoy(o)[0].p == g0, "the convoy waits for you")
	var r := _run_convoy(o, true)
	ok(int(r.waves) == 2, "both raider waves came for the convoy")
	ok(not g.S.contracts.active.has(o) and float(g.S.credits) > cr and _log("space:convoy", "done") == 1, "convoy escort played to the end")
	# a lost convoy fails, and the port it was feeding runs short
	var o2 := _mk("convoy", 0)
	g.economy.accept(int(o2.id))
	g.merchant.st().events.clear()
	_run_convoy(o2, false, true)
	ok(not g.S.contracts.active.has(o2) and _log("space:convoy", "failed") == 1, "a destroyed convoy fails the mission")
	ok(not g.merchant.st().events.is_empty(), "a lost convoy leaves a shortage behind")
	var left := 0
	for x in g.S.worlds[0].warships:
		if int(x.get("guard", -1)) == int(o2.id):
			left += 1
	ok(left == 0, "a failed convoy clears its raiders")

func test_blockade():
	_space_setup()
	var J = g.jobs
	var o := _mk("blockade", 1)
	ok(g.economy.accept(int(o.id)), "took the blockade run")
	var cord: Array = J.cordon(o)
	ok(cord.size() == int(o.cordon) and int(o.cordon) == 5, "the cordon rings the outpost (%d ships)" % cord.size())
	ok(not cord[0].get("aggro", false), "the cordon hasn't seen you yet")
	J.step(0, cord[0].p + Vector2(60, 0), 0.1)
	ok(cord[0].get("aggro", false) and o.spotted, "fly close and the blockade spots you")
	g.S.velocity = Vector2.ZERO
	g.S.player = o.site + Vector2(40, 0)
	var cr := float(g.S.credits)
	J.step(0, g.S.player, 0.1)
	ok(not g.S.contracts.active.has(o) and float(g.S.credits) > cr and _log("space:blockade", "done") == 1, "blockade run played to the end")
	ok(float(o.reward.credits) > g.pay.job_pay(1, J.MINUTES.blockade), "blockade runs pay a risk premium")
	# lose your ship and the relief cargo is gone
	var o2 := _mk("blockade", 0)
	g.economy.accept(int(o2.id))
	g.bus.emit_event("ship_destroyed", {"who": "player", "cls": "", "p": Vector2.ZERO, "wi": 0, "by": "rust"})
	ok(not g.S.contracts.active.has(o2) and _log("space:blockade", "failed") == 1, "losing your ship fails a blockade run")
	ok(J.cordon(o2).is_empty(), "a failed blockade clears its cordon")

func test_mining_under_fire():
	_space_setup()
	var J = g.jobs
	var o := _mk("extract", 1)
	g.economy.accept(int(o.id))
	J.step(0, g.S.player, 0.1)
	var r: Dictionary = J.prize_rock(o)
	ok(not r.is_empty(), "the prize rock is charted here")
	if r.is_empty():
		return
	var w: Dictionary = g.S.worlds[0]
	for x in w.warships.duplicate():
		if int(x.get("guard", -1)) == int(o.id):
			w.warships.erase(x)      # the claim-jumpers are another test
	g.ship.firing = true
	g.ship.target_id = int(r.id)
	g.S.player = r.p + Vector2(120, 0)
	for i in range(7):
		J.step(0, g.S.player, 1.0)
	var pirates: Array = []
	for x in w.warships:
		if int(x.get("harass", -1)) == int(o.id):
			pirates.append(x)
	ok(pirates.size() >= 2, "cutting a Priority prize rock draws a pirate wave (%d)" % pirates.size())
	if pirates.is_empty():
		return
	ok(J.laser_jam() == 1.0 or pirates[0].p.distance_to(g.S.player) < J.HARASS_JAM, "far pirates don't jam the laser")
	pirates[0].p = g.S.player + Vector2(100, 0)
	ok(J.laser_jam() < 1.0, "pirates close by jam your mining laser")
	# they go for your drones
	if not w.has("units"):
		w.units = []
	var u := {"p": pirates[0].p + Vector2(300, 0), "kind": 0, "cargo": g.empty_cargo(), "disabled": 0.0}
	w.units.append(u)
	pirates[0].hcd = 0.0
	for i in range(200):
		J.step_harassers(0, 0.1)
		if float(u.get("disabled", 0.0)) > 0.0:
			break
	ok(float(u.get("disabled", 0.0)) > 0.0, "pirates knock out a mining drone near the cut")
	w.units.erase(u)
	for i in range(30):
		J.step(0, g.S.player, 1.0)
	var waves := int(o.get("hwave", 0))
	ok(waves == 2, "a Priority cut draws two waves (%d)" % waves)
	g.economy.abandon(int(o.id))
	var left := 0
	for x in w.warships:
		if int(x.get("harass", -1)) == int(o.id):
			left += 1
	ok(left == 0 and _log("space:extract", "abandoned") >= 1, "abandoning clears the pirates and is recorded")
	g.ship.firing = false
	# a Standard job in a starter ship stays quiet
	var calm := _mk("extract", 0)
	ok(g.pay.rank() >= 1 or not J.harass_on(calm), "Standard extraction in the starter ship draws no pirates")

# ------------------------------------------------------------- on foot

func _top_up(room):
	room.player.hp = g.personal.max_hp()
	room.player.shield = g.personal.max_shield()

func _tick(room, secs: float):
	var n := int(secs / 0.05)
	for i in range(n):
		_top_up(room)
		room._process(0.05)

## Wait at the airlock for whoever follows you to catch up.
func _wait_done(room, secs: float):
	for i in range(int(secs / 0.05)):
		_top_up(room)
		room._process(0.05)
		if room.objective.done:
			return

func _kill_all(room, vip_too := false):
	for e in room.enemies:
		if not e.dead and (vip_too or not e.get("vip", false)):
			room.hurt_enemy(e, 99999.0, e.p)

## Walk the corridors to a spot (followers keep up through _process).
func _walk(room, to: Vector2, kill := true):
	var path: Array = room.path_to(room.player.p, to)
	for wp in path:
		var guard := 0
		while room.player.p.distance_to(wp) > 4.0 and guard < 400:
			guard += 1
			var d: Vector2 = wp - room.player.p
			room.player.p += d.normalized() * minf(d.length(), room.SPEED * 0.85 * 0.05)
			if kill:
				_kill_all(room)
			_top_up(room)
			room._process(0.05)

func _leave(room):
	_walk(room, room.exit_p)
	room.near = {"kind": "exit"}
	room.interact()

## Start an on-foot contract of a type here and board it (strike: break
## the picket first). Returns the derelict scene, or null.
## powered: throw a deserted station's breaker at once (site_power.gd), so
## suites about other things walk straight to the goal.
## A guard still standing sees you at it (site_rob.gd).
func _seen(room):
	var e: Dictionary = room.enemies.filter(func(x): return not x.boss)[0]
	var was := [e.dead, e.state]
	e.dead = false
	e.state = "fight"
	room.SiteRob.step(room)
	e.dead = was[0]
	e.state = was[1]

func _board(ty: String, seed_v := 4242, patch := {}, powered := true) -> Variant:
	var gr = g.ground
	if not gr.active().is_empty():
		gr.abandon()
	gr.st().done = maxi(1, int(gr.st().done))
	if g.get("law") != null:
		for si in range(g.db.systems.size()):
			g.law.set_wanted(si, 0)
	var illegal := bool(gr.TYPES[ty].legal) == false
	var m: Dictionary = gr.make_offer(illegal)
	m.type = ty
	m.foe = str(gr.TYPES[ty].foes[0])
	m.wi = int(g.S.current)
	m.tier = 1      # Easy: the starter ship can take it
	m.seed = seed_v      # the station layout: the suite tries several
	if ty == "assassin":
		m.boss = "Test Fixer"
	for k in patch:
		if patch[k] == null:
			m.erase(k)
		else:
			m[k] = patch[k]
	gr.st().offers["illegal" if illegal else "legal"].append(m)
	ok(gr.accept(str(m.id)), "took an on-foot %s contract" % ty)
	if ty == "strike":
		ok(not gr.board() and gr.board_lock(gr.active()) != "", "strike: the picket keeps you from boarding")
		g.S.worlds[int(m.wi)].warships = []
		g.S.player = gr.site_pos(gr.active()) + Vector2(400, 0)
		g.S.velocity = Vector2.ZERO
		gr.step(0.1)
		var pk: Array = gr.picket(gr.active())
		ok(pk.size() >= 3, "strike: the picket scrambles when you close in (%d ships)" % pk.size())
		for s in pk:
			g.combat.destroy(int(m.wi), s)
		gr.step(0.1)
		ok(gr.board_lock(gr.active()) == "", "strike: a broken picket opens the bunker")
	ok(gr.board(), "boarded the %s site" % ty)
	var room = g.scenes.mode_node
	if room == null or g.scenes.mode != "derelict":
		ok(false, "the %s site scene is up" % ty)
		return null
	if powered and not room.power.is_empty():
		room.SitePower.restore(room, true)
	if powered and not room.sec.is_empty():
		room.SiteStealth.quiet(room)      # facility: doors open, cameras off
	if powered and not room.bunker.is_empty():
		room.SiteBunker.quiet(room)       # bunker: command doors open, relay cut
	return room

func _finish(room, ty: String, key: String):
	var cr := float(g.S.credits)
	room.check_objective()
	ok(room.objective.done, "%s: the objective is done" % ty)
	_leave(room)
	ok(g.scenes.mode == "" and g.ground.active().is_empty() and float(g.S.credits) > cr, "%s: leaving by the airlock pays" % ty)
	ok(_log(key, "done") >= 1, "%s: played to the end and recorded" % ty)

func test_foot_types():
	g.S.current = 0
	g.S.worlds[0].warships = []
	var runs: Array = []
	for ty in ["clear", "rescue", "bounty", "core", "vault", "raid", "strike", "defend", "hostage", "escort", "assassin"]:
		# types where someone follows you out get several station layouts
		for sd in ([101, 2027, 31337, 777, 4096, 4242] if ty in ["rescue", "hostage", "escort"] else [4242, 99, 1717]):
			runs.append([ty, sd])
	for run in runs:
		var ty: String = run[0]
		var room = _board(ty, int(run[1]))
		if room == null:
			continue
		ok(room.objective_text() != "", "%s: the suit shows the objective" % ty)
		match ty:
			"clear":
				_kill_all(room)
			"rescue":
				_kill_all(room)
				_walk(room, room.crew.p)
				room.near = {"kind": "crew"}
				room.interact()
				_walk(room, room.exit_p)
				_wait_done(room, 20.0)
			"bounty":
				for e in room.enemies:
					if e.boss:
						room.hurt_enemy(e, 99999.0, e.p)
			"core", "vault":
				_walk(room, room.objective.p)
				room.near = {"kind": "objective"}
				room.interact()
				room.close_loot()
				_seen(room)
				ok(room.alarm, "%s: being seen with the prize trips the alarm" % ty)
			"raid", "strike":
				ok((room.objective.charges as Array).size() == 3, "%s: three relay cores to charge" % ty)
				for c in room.objective.charges:
					_walk(room, c.p)
					room.near = {"kind": "charge", "c": c}
					room.interact()
				ok(room.charges_left() == 0 and room.alarm, "%s: every charge planted, alarm up" % ty)
			"defend":
				ok(room.alive() == 0, "defend: the outpost starts quiet")
				var waves := 0
				for i in range(1200):
					_top_up(room)
					room._process(0.05)
					if room.alive() > 0:
						waves = maxi(waves, int(room.objective.wave))
						_kill_all(room)
					if room.objective.done:
						break
				ok(waves == int(room.objective.waves), "defend: every wave came (%d of %d)" % [waves, int(room.objective.waves)])
			"hostage":
				_kill_all(room)
				ok(room.hostages.size() >= 2, "hostage: more than one to free (%d)" % room.hostages.size())
				for h in room.hostages:
					_walk(room, h.p)
					room.near = {"kind": "hostage", "h": h}
					room.interact()
				_walk(room, room.exit_p)
				_wait_done(room, 30.0)
			"escort":
				_kill_all(room)
				_walk(room, room.objective.p)
				for i in range(400):
					_top_up(room)
					room._process(0.05)
					if str(room.objective.stage) != "lead":
						break
				ok(str(room.objective.stage) != "lead", "escort: the engineer follows you to the relay")
				for i in range(800):
					_kill_all(room)
					_top_up(room)
					room._process(0.05)
					if str(room.objective.stage) == "return":
						break
				ok(str(room.objective.stage) == "return" and not room.vip.dead, "escort: the relay gets fixed with the engineer alive")
				_walk(room, room.exit_p)
				_wait_done(room, 20.0)
			"assassin":
				var w0: int = g.law.wanted(g.db.system_of(int(g.S.current)))
				for e in room.enemies:
					if e.get("vip", false):
						room.hurt_enemy(e, 99999.0, e.p)
				room.check_objective()
				_seen(room)
				ok(g.law.wanted(g.db.system_of(int(g.S.current))) > w0, "assassin: a kill somebody saw puts a crimestat on you")
		_finish(room, "%s (layout %d)" % [ty, int(run[1])], "foot:" + ty)
	if g.get("law") != null:
		for si in range(g.db.systems.size()):
			g.law.set_wanted(si, 0)

func test_foot_failures():
	g.S.current = 0
	# the target runs for the escape pod (several layouts: the run must work in each)
	var room = null
	for sd in [4242, 99, 1717, 31337]:
		room = _board("assassin", sd)
		if room == null:
			continue
		var vip: Dictionary = {}
		for e in room.enemies:
			if e.get("vip", false):
				vip = e
		ok(not vip.is_empty() and room.pod_p != Vector2.INF, "assassin: a target and an escape pod")
		room.raise_alarm()
		for i in range(2000):
			_top_up(room)
			room.flee(vip, 0.05)
			if room.objective.get("failed", false):
				break
		ok(room.objective.failed and g.ground.active().is_empty() and _log("foot:assassin", "failed") >= 1, "assassin (layout %d): a target that reaches the pod fails the contract" % sd)
		_leave(room)
		ok(g.scenes.mode == "", "you still walk out after a failed contract")
	# the engineer dies
	room = _board("escort")
	if room != null:
		room.hurt_vip(99999.0, room.vip.p)
		ok(room.objective.failed and g.ground.active().is_empty() and _log("foot:escort", "failed") == 1, "escort: losing the engineer fails the contract")
		_leave(room)
	# abandoning is recorded
	var gr = g.ground
	if not gr.active().is_empty():
		gr.abandon()     # a contract left over from the escort run above
	var m: Dictionary = gr.offers("legal")[0]
	m.tier = 1      # offers can roll a tier above yours (locked): take one you can
	ok(gr.accept(str(m.id)), "took a contract to abandon")
	var key: String = gr.log_key(m)
	var a0 := _log(key, "abandoned")
	gr.abandon()
	ok(_log(key, "abandoned") == a0 + 1, "abandoning an on-foot contract is recorded")
	if g.get("law") != null:
		for si in range(g.db.systems.size()):
			g.law.set_wanted(si, 0)

# ------------------------------------------------------------- merc and cargo

func test_merc():
	var mc = g.merc
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	mc.st().cz_t = 9999.0
	mc.st().trader_t = 9999.0
	var esc: Dictionary = {}
	var bo: Dictionary = {}
	for i in range(12):
		for o in mc.offers(wi):
			if str(o.kind) == "escort" and esc.is_empty():
				esc = o
			if str(o.kind) == "bounty" and bo.is_empty():
				bo = o
		if not esc.is_empty() and not bo.is_empty():
			break
		mc.st().offers.erase(str(wi))
	# they may come from two different boards: post both on the last one
	for o in [esc, bo]:
		if not o.is_empty() and not mc.offers(wi).any(func(x): return int(x.id) == int(o.id)):
			mc.offers(wi).append(o)
	ok(not esc.is_empty() and not bo.is_empty(), "the merc board posts escorts and bounties")
	if not esc.is_empty():
		esc.tier = 0
		mc.accept(int(esc.id))
		var j: Dictionary = mc.job(int(esc.id))
		for i in range(8000):
			var f: Dictionary = g.combat.find(w, int(j.get("ship", -1)))
			if not f.is_empty():
				g.S.player = f.p + Vector2(0, 80)
			mc.step(0.1)
			for o in w.warships.duplicate():
				if o.has("prey"):
					w.warships.erase(o)
			if mc.job(int(esc.id)).is_empty():
				break
		ok(_log("merc:escort", "taken") == 1 and _log("merc:escort", "done") == 1, "merc freighter escort played to the end")
	if not bo.is_empty():
		mc.st().offers.erase(str(wi))
		var list: Array = mc.offers(wi)
		list.append(bo)
		bo.tier = 0
		mc.accept(int(bo.id))
		var j2: Dictionary = mc.job(int(bo.id))
		if int(j2.wi) != int(g.S.current):
			g.travel(int(j2.wi))
		g.S.player = j2.p
		mc.step(0.1)
		var ace: Dictionary = mc.bounty_ship(j2)
		ok(not ace.is_empty(), "the outlaw ace shows up on your scanner")
		if not ace.is_empty():
			g.combat.destroy(int(g.S.current), ace)
		mc.step(0.1)
		ok(_log("merc:bounty", "done") == 1, "merc outlaw bounty played to the end")
		g.travel(0)

func test_cargo():
	var m = g.merchant
	g.S.current = 0
	g.S.player = Vector2(0, 60)
	g.S.credits = 100000.0
	ok(m.docked(), "docked at the home station")
	var dest := -1
	for si in range(1, g.db.systems.size()):
		if g.progress.system_open(si) and g.universe.lawful(si):
			dest = si
			break
	ok(dest >= 0, "a lawful destination is open")
	if dest < 0:
		return
	# a plain run and a smuggling run, side by side
	var plain: Dictionary = m.make_offer(0, dest)
	plain.twist = ""
	var smug: Dictionary = m.make_offer(0, dest)
	smug.twist = "smuggle"
	smug.res = "driftmoss"
	smug.n = 8
	plain.tier = 0      # Easy: the starter ship can take both
	smug.tier = 0
	m.offers(0).append_array([plain, smug])
	var used0: int = m.used()
	ok(m.accept(int(plain.id)) and m.accept(int(smug.id)), "took a cargo run and a smuggling run")
	ok(m.used() == used0 + int(plain.n), "a smuggled load rides in the contraband holds, not the freight hold")
	ok(m.contra_have("driftmoss") >= 8, "the smuggled load is aboard as contraband")
	ok(_log("cargo:plain", "taken") == 1 and _log("cargo:smuggle", "taken") == 1, "cargo contracts are recorded by twist")
	g.travel(g.universe.station_planet(dest))
	g.S.player = Vector2(0, 60)
	var cr := float(g.S.credits)
	m.step_jobs()
	ok(m.st().jobs.is_empty() and float(g.S.credits) > cr, "both loads delivered")
	ok(_log("cargo:plain", "done") == 1 and _log("cargo:smuggle", "done") == 1 and m.contra_have("driftmoss") == 0, "cargo and smuggling runs played to the end")
	g.travel(0)
	g.S.player = Vector2(0, 60)
	# a scan that finds the load ends the job
	var s2: Dictionary = m.make_offer(0, dest)
	s2.twist = "smuggle"
	s2.res = "starsalt"
	s2.n = 5
	m.offers(0).append(s2)
	s2.tier = 0
	m.accept(int(s2.id))
	g.bus.emit_event("scanned", {"by": "police", "wi": 0, "found": {"starsalt": 5}})
	ok(m.st().jobs.is_empty() and _log("cargo:smuggle", "failed") == 1, "a scan that finds the smuggled load fails the run")

func test_risk_trade():
	var m = g.merchant
	ok(m.risk_premium(0) <= 1.0 or g.universe.security(0) != "core", "safe core stations pay no risk premium")
	ok(float(m.RISK_PREMIUM.outer) > float(m.RISK_PREMIUM.frontier) and float(m.RISK_PREMIUM.frontier) > float(m.RISK_PREMIUM.core), "the more dangerous the space, the better it pays")
	var risky := -1
	for si in range(g.db.systems.size()):
		if g.universe.security(si) == "outer":
			risky = si
			break
	if risky >= 0:
		var k: String = m.profile(risky).consumes[0]
		var core_like: float = float(m.GOODS[k].price) * 1.3 * float(m.profile(risky).noise[k])
		ok(m.sell_price(risky, k) > core_like * 1.2, "a lawless station pays well over list for what it needs")
	# a raid leaves a shortage you can rush to fill
	m.st().events.clear()
	var e: Dictionary = m.raid_shortage(0)
	ok(not e.is_empty() and str(e.kind) == "raided" and m.event_mult(0, str(e.res)) == 2.0, "a raided convoy doubles what the port pays")
	ok(m.event_text(0).begins_with("Convoy raided"), "the trade terminal names the raid")
	# freight in hostile space draws interdictions
	var outer_wi := -1
	for wi in range(mini(g.S.worlds.size(), g.db.planets.size())):
		if g.universe.security_of_planet(wi) == "outer" and not g.universe.has_station(wi):
			outer_wi = wi
			break
	if outer_wi >= 0:
		var cur := int(g.S.current)
		g.S.current = outer_wi
		g.S.player = Vector2(4000, 0)
		m.st().hold = {"meds": 60}
		m.interdict_cd = 0.0
		var te = g.travel_events
		te.ev = {}
		te.st().last = -99999.0
		te.st().since = 99
		g.S.play_time = 100000.0
		m.step_interdict(100000.0)
		ok(str(te.ev.get("kind", "")) == "ambush" and te.ev.get("freight", false), "hauling freight through lawless space draws pirates")
		m.st().hold = {}
		te.ev = {}
		g.S.current = cur

# ------------------------------------------------------------- the record

func test_record():
	var ml = g.mlog
	ml.st().types = {}
	ml.note("space:convoy", "taken")
	ml.note("space:convoy", "taken")
	ml.note("space:convoy", "done")
	ml.note("space:convoy", "failed")
	ml.note("space:convoy", "nonsense")
	ok(ml.count("space:convoy", "taken") == 2 and ml.rate("space:convoy") == 0.5, "the record counts per type and works out a finish rate")
	ok(ml.rate("foot:raid") < 0.0, "an untried type has no rate")
	ok(ml.rows().size() == 1 and str(ml.rows()[0][0]) == "Convoy escort", "the record lists the types you've tried")
	for k in ml.TYPES:
		ok(ml.type_name(k) != "", "record type %s has a name" % k)
	var back = str_to_var(var_to_str(g.S.mission_log))
	ok(int(back.types["space:convoy"].done) == 1, "the record survives a save")
	g.ui.open("c_active")
	ok(g.ui.win.visible and g.ui.tab == "c_active", "the Contracts app shows the record on the Active tab")
	g.ui.close()

# ------------------------------------------------------- difficulty tiers

## v0.48: one five-tier scale, Easy to Elite, on every kind of mission.
func test_tiers():
	var T = preload("res://src/careers/tiers.gd")
	ok(T.COUNT == 5 and T.NAMES[0] == "Easy" and T.NAMES[4] == "Elite", "five tiers, Easy to Elite")
	var mono := true
	for i in range(1, 5):
		mono = mono and int(T.PAY_RANK[i]) > int(T.PAY_RANK[i - 1]) and int(T.SHIP_RANK[i]) >= int(T.SHIP_RANK[i - 1])
	ok(mono, "each tier pays more and expects at least as much ship as the one below")
	# a new pilot: Easy work only, everywhere
	t.fresh()
	var fac: String = "concord"
	ok(g.jobs.lock_text({"faction": fac, "kind": "salvage", "tier": 0}) == "", "board: Easy missions are open to the starter ship")
	ok(g.jobs.lock_text({"faction": fac, "kind": "salvage", "tier": 1}) != "", "board: Standard missions need more")
	ok(g.ground.tier_lock({"tier": 1}) == "" and g.ground.tier_lock({"tier": 2}) != "", "on foot: Easy is open, Standard needs a bought ship")
	ok(g.merc.lock_text({"tier": 0}) == "" and g.merc.lock_text({"tier": 2}) != "", "merc: Easy is open, Hard needs a medium hull")
	ok(g.merchant.lock_text({"tier": 0, "twist": "", "to": 0}) == "" and g.merchant.lock_text({"tier": 3, "twist": "blockade", "to": 0}) != "", "cargo: plain runs are open, blockade runs need a large hull")
	var seen := {}
	for i in range(60):
		seen[int(g.ground.make_offer(false).tier)] = true
	ok(seen.has(1) and not seen.has(3) and not seen.has(4) and not seen.has(5), "a new pilot is offered Easy ground work, now and then a Standard job to aim for")
	# space board: every kind can be made at every tier, and gets harder.
	# Elite work is posted on the far Outer Rim (v0.60), so map the galaxy
	_space_setup()
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
	g.S.standing[fac] = 85.0
	g.S.hull_owned.append(10)
	var J = g.jobs
	for kind in ["convoy", "blockade", "extract", "jumpers", "salvage"]:
		var made := 0
		var pay: Array = []
		for tier in range(5):
			var o := {"id": 7900 + made, "faction": fac, "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
			var r := {"credits": 0.0, "rp": 0.0, "bp": 0, "items": {}, "rep": 10.0}
			if J.make(o, r, 0):
				made += 1
				pay.append(float(r.credits))
		var rising: bool = pay.size() == 5 and float(pay[4]) > float(pay[0])
		ok(made == 5 and rising, "board: %s missions at all five tiers, Elite pays more than Easy (%s vs %s)" % [kind, g.fmt(pay[4] if pay.size() == 5 else 0.0), g.fmt(pay[0] if not pay.is_empty() else 0.0)])
	ok(int(J.CONVOY_SHIPS[4]) > int(J.CONVOY_SHIPS[0]) and int(J.CORDON_SIZE[4]) > int(J.CORDON_SIZE[0]) and J.JUMPER_CLASS[4] != J.JUMPER_CLASS[0], "board: Elite convoys, cordons and claim-jumpers are bigger than Easy ones")
	ok(J.tier_unlocked(fac) == 4 and not J.locked({"faction": fac, "kind": "convoy", "tier": 4}), "board: Honoured rep and a large hull open Elite")
	var ec := _mk("convoy", 4)
	ok(int(ec.n) == int(J.CONVOY_SHIPS[4]) and int(ec.waves) == int(J.CONVOY_WAVES[4]), "an Elite convoy has %d freighters and %d raider waves" % [int(ec.n), int(ec.waves)])
	ok(g.economy.accept(int(ec.id)), "took an Elite convoy")
	_run_convoy(ec, true)
	ok(not g.S.contracts.active.has(ec), "an Elite convoy played to the end")
	var eb := _mk("blockade", 4)
	ok(g.economy.accept(int(eb.id)) and J.cordon(eb).size() == int(J.CORDON_SIZE[4]), "an Elite blockade rings the outpost with %d ships" % J.cordon(eb).size())
	g.S.velocity = Vector2.ZERO
	g.S.player = eb.site + Vector2(40, 0)
	J.step(0, g.S.player, 0.1)
	ok(not g.S.contracts.active.has(eb), "an Elite blockade run played to the end")
	# on foot: Elite needs a large hull and Veteran jobs done
	var gr = g.ground
	gr.st().veteran = 0
	ok(gr.tier_lock({"tier": 4}) == "" and gr.tier_lock({"tier": 5}).contains("Veteran"), "on foot: a large hull opens Veteran, Elite wants Veteran jobs done first")
	gr.st().veteran = gr.ELITE_NEED
	ok(gr.tier_lock({"tier": 5}) == "", "on foot: %d Veteran jobs done opens Elite" % gr.ELITE_NEED)
	ok(gr.pay_for(5) > gr.pay_for(4) and gr.pay_for(4) > gr.pay_for(3) and gr.pay_for(2) > gr.pay_for(1), "on foot: every tier pays more than the one below")
	g.S.current = 0
	g.S.worlds[0].warships = []
	var room = _board_tier("clear", 5)
	if room != null:
		ok(int(room.mission.tier) == 5, "boarded an Elite clear site")
		_kill_all(room)
		_finish(room, "clear (Elite)", "foot:clear")
	gr.st().veteran = 0
	room = _board_tier("clear", 4)
	if room != null:
		_kill_all(room)
		_finish(room, "clear (Veteran)", "foot:clear")
	ok(int(gr.st().veteran) == 1, "a finished Veteran job counts toward Elite")
	# merc: offers carry a tier, and Elite aces bring a wing
	var mc = g.merc
	g.S.hull_id = 10
	mc.st().offers.erase("0")
	var tiers_ok := true
	for o in mc.offers(0):
		tiers_ok = tiers_ok and o.has("tier") and int(o.tier) >= 0 and int(o.tier) <= 4
	ok(tiers_ok, "merc offers carry a tier")
	var bo := {"id": 9950, "kind": "bounty", "wi": 0, "p": Vector2(2600, 0), "name": "Test Ace", "tier": 4, "pay": 1.0}
	mc.st().offers["0"] = [bo]
	ok(mc.accept(9950), "took an Elite bounty in a large hull")
	g.S.player = Vector2(2600, 40)
	mc.step(0.1)
	var ace: Dictionary = mc.bounty_ship(mc.job(9950))
	var wing := 0
	for x in g.S.worlds[0].warships:
		if x.get("home", null) == bo.p and not x.has("bounty"):
			wing += 1
	ok(not ace.is_empty() and str(ace.cls) == mc.ACE_CLASS[4] and wing == int(mc.ACE_ESCORTS[4]), "an Elite ace flies a %s with %d escorts" % [str(ace.get("cls", "?")), wing])
	g.S.worlds[0].warships = []
	mc.st().jobs.clear()
	# cargo: the twist sets the tier, outer space adds one
	var m = g.merchant
	var core_si := -1
	var outer_si := -1
	for si in range(g.db.systems.size()):
		var sec: String = g.universe.security(si)
		if sec == "core" and core_si < 0:
			core_si = si
		if sec == "outer" and outer_si < 0:
			outer_si = si
	ok(m.tier_of({"twist": "", "to": core_si}) == 0 and m.tier_of({"twist": "ambush", "to": core_si}) == 2, "cargo: a plain run is Easy, an ambush run Hard")
	if outer_si >= 0:
		ok(m.tier_of({"twist": "blockade", "to": outer_si}) == 4, "cargo: a blockade run into outer space is Elite")
	# the Contracts app shows a difficulty on every kind of work
	_mk("salvage", 2, false)
	var cats := {}
	for e in g.contracts_app.entries():
		if int(e.get("tier", -1)) >= 0:
			cats[str(e.key).get_slice(":", 0)] = true
	ok(cats.has("job") and cats.has("ground") and cats.has("merc"), "the Contracts app shows a difficulty on space, on-foot and merc work (%s)" % ", ".join(cats.keys()))

## Height and layers in every kind of site (stations/site_depth.gd): its
## models exist, nothing round a room hides its floor, platforms swallow or
## miss what stands there, and the tall pieces block no way through.
func test_site_depth():
	t.fresh()
	for ty in ["clear", "vault", "raid", "defend", "bounty"]:
		for seed_v in [4242, 77]:
			var room = _board(ty, seed_v)
			if room == null:
				continue
			var d = room.sdepth
			var where := "%s %d" % [ty, seed_v]
			var gone := {}
			for m in d.mass:
				if room.vox.sprite(m[0]) == null:
					gone[m[0]] = true
			for pr in room.props:
				if room.vox.sprite(pr[0]) == null:
					gone[pr[0]] = true
			ok(d.mass.size() > 400 and gone.is_empty(), "%s: the site is cut into something, every model there %s" % [where, str(gone.keys())])
			var hides := 0
			var vt := tan(deg_to_rad(room.view_deg))
			for q in d.high:
				for u in range(1, 5):
					if room.tiles.has(q - Vector2i(0, u)) and float(d.high[q]) * 1.5 * vt > (u - 1) * room.T + 8.0:
						hides += 1
			ok(hides == 0, "%s: nothing stands over the floor behind it (%d)" % [where, hides])
			var cut := 0
			for r: Rect2 in d.isles:
				for c: Rect2 in room.solids + room.covers:
					if c.intersects(r) and not r.encloses(c):
						cut += 1
				ok(is_equal_approx(d.rise(r.get_center()), d.ISLE_Z) and d.rise(r.end + Vector2(40, 40)) == 0.0, "%s: a platform stands above the floor" % where)
			ok(cut == 0, "%s: no platform edge runs through a prop" % where)
			var with: int = d._reached()
			var solids: Array = room.solids.duplicate()
			for pr in room.props:
				if "_stand" in str(pr[0]):
					room.solids = room.solids.filter(func(c): return not c.has_point(pr[1]))
			room.build_nav()
			ok(with == d._reached(), "%s: the tall pieces shut no room off (%d of %d reached)" % [where, with, d._reached()])
			room.solids = solids
			_leave(room)

## Board an on-foot clear contract at a tier (1-5) here.
func _board_tier(ty: String, tier: int) -> Variant:
	var gr = g.ground
	if not gr.active().is_empty():
		gr.abandon()
	gr.st().done = maxi(1, int(gr.st().done))
	var m: Dictionary = gr.make_offer(false)
	m.type = ty
	m.foe = str(gr.TYPES[ty].foes[0])
	m.wi = int(g.S.current)
	m.tier = tier
	m.seed = 4242
	gr.st().offers["legal"].append(m)
	ok(gr.accept(str(m.id)), "took a tier-%d %s contract" % [tier, ty])
	ok(gr.board(), "boarded the tier-%d %s site" % [tier, ty])
	var room = g.scenes.mode_node
	if room == null or g.scenes.mode != "derelict":
		ok(false, "the tier-%d site scene is up" % tier)
		return null
	return room

## v0.60: missions are posted where their difficulty lives, so with no jump
## permits the board itself shows safe and dangerous space.
func test_tier_places():
	t.fresh()
	var u = g.universe
	var core_si: int = u.first_of_security("core")
	ok(u.mission_band(core_si) == Vector2i(0, 1), "home core space posts Easy and Standard work")
	ok(u.mission_band(0).x == 0, "the starting system posts Easy work")
	var worst := 0
	var best := 4
	var valid := true
	for si in range(g.db.home_systems, g.db.systems.size()):
		var b: Vector2i = u.mission_band(si)
		valid = valid and b.x <= b.y and b.x >= 0 and b.y <= 4
		worst = maxi(worst, b.y)
		best = mini(best, b.x)
	ok(valid, "every system's band is a valid tier range")
	ok(worst == 4, "somewhere out in the galaxy posts Elite work")
	ok(best <= 1, "generated core space still posts easy work")
	for si in range(g.db.systems.size()):
		if u.security(si) == "outer" and not g.db.is_home(si):
			ok(u.mission_band(si).x >= 2, "the Outer Rim posts Hard work or worse")
			break
	ok(u.fit_tier(4, core_si) == 1 and u.fit_tier(0, core_si) == 0, "a tier is fitted into a system's band")
	# the space board: every mission lands in a system whose band holds its tier
	# (Elite work lives on the far Outer Rim, so map the galaxy first)
	_space_setup()
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
	var fac: String = "concord"
	g.S.standing[fac] = 85.0
	g.S.hull_owned.append(10)
	var placed := true
	var elite_far := false
	for i in range(40):
		var tier := i % 5
		var o := {"id": 8800 + i, "faction": fac, "kind": ["extract", "jumpers", "salvage", "convoy"][i % 4], "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
		var r := {"credits": 0.0, "rp": 0.0, "bp": 0, "items": {}, "rep": 10.0}
		if not g.jobs.make(o, r, 0):
			continue
		var b: Vector2i = u.mission_band_of_planet(int(o.planet))
		placed = placed and int(o.tier) >= b.x and int(o.tier) <= b.y
		if int(o.tier) == 4 and not g.db.is_home(g.db.system_of(int(o.planet))):
			elite_far = true
	ok(placed, "every board mission sits in a system whose band holds its tier")
	ok(elite_far, "Elite work sends you out of the home cluster")
	# ground, merc and cargo boards follow the same bands
	var gb: Vector2i = u.mission_band(g.ground.system_here())
	var ground_ok := true
	for i in range(30):
		var m: Dictionary = g.ground.make_offer(false)
		ground_ok = ground_ok and int(m.tier) - 1 >= gb.x and int(m.tier) - 1 <= gb.y
	ok(ground_ok, "on-foot contracts here stay in this system's band")
	var dests: Array = g.merchant.destinations(0)
	if not dests.is_empty():
		var cargo_ok := true
		for i in range(30):
			var to_si: int = dests[i % dests.size()]
			var j: Dictionary = g.merchant.make_offer(0, to_si)
			var cb: Vector2i = u.mission_band(to_si)
			cargo_ok = cargo_ok and int(j.tier) >= cb.x and int(j.tier) <= cb.y
		ok(cargo_ok, "cargo runs take the tier of the drop's system")
	# rescue calls and mining plot contracts too
	var rescue_ok := true
	for k in range(4):
		g.roles.st().offers.erase(str(int(g.S.current)))
		for r in g.roles.offers(int(g.S.current)):
			var rb: Vector2i = u.mission_band_of_planet(int(r.wi))
			rescue_ok = rescue_ok and int(r.tier) >= rb.x and int(r.tier) <= rb.y
	ok(rescue_ok, "rescue calls come from systems whose band holds their tier")
	var plot_ok := true
	g.plots.st().offers.erase(str(int(g.S.current)))
	var pb: Vector2i = u.mission_band_of_planet(int(g.S.current))
	for j in g.plots.offers(int(g.S.current)):
		plot_ok = plot_ok and int(j.tier) >= pb.x and int(j.tier) <= pb.y
	ok(plot_ok, "plot contracts take this system's band")

## Contracts stay within galaxy.LOCAL jumps of the board they are on, at every
## station with the whole atlas charted; story steps may be anywhere.
func test_local_contracts():
	t.fresh()
	g.S.unlocked = g.db.planets.size()
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	var far: Array = []
	var seen := {}
	var honest := true
	var last := -1
	for si in range(g.db.systems.size()):
		var wi: int = g.universe.station_planet(si)
		if wi < 0:
			continue
		# the board is not wiped between stops: what you left behind comes down
		g.S.current = wi
		g.S.player = Vector2(0, 60)
		for st_ in [g.merc, g.merchant, g.roles]:
			st_.st().offers.clear()
		g.economy.step(1.0)
		g.cjobs.sync()
		var local: Dictionary = g.galaxy.local(si)
		var rows: Array = []
		for o in g.S.contracts.offers:
			if o.has("story"):
				continue
			if o.has("client"):
				rows.append(["ore order", int(o.client)])
			elif int(o.planet) >= 0:
				rows.append([str(o.kind), g.db.system_of(int(o.planet))])
		for o in g.merc.offers(wi) + g.roles.offers(wi):
			rows.append([str(o.get("kind", "rescue")), g.db.system_of(int(o.wi))])
		for o in g.merchant.offers(si):
			rows.append(["cargo", int(o.to)])
			honest = honest and int(o.hops) == maxi(1, g.jobs.jumps(wi, g.universe.station_planet(int(o.to)))) and int(o.hops) <= g.galaxy.LOCAL
		for r in rows:
			seen[r[0]] = true
			if not local.has(int(r[1])):
				far.append([str(g.db.systems[si].name)] + r)
		last = si
	ok(far.is_empty(), "every contract is close to its board (far: %s)" % str(far.slice(0, 4)))
	ok(seen.size() >= 10 and seen.has("cargo") and seen.has("rescue") and seen.has("bounty") and seen.has("combat"), "all the boards were read (%d kinds)" % seen.size())
	ok(honest, "a cargo run's jumps are the jumps you fly")
	# what old saves kept: far offers on a station's own boards come down
	var out: Array = range(g.db.systems.size()).filter(func(s): return not g.galaxy.local(last).has(s) and g.universe.station_planet(s) >= 0)
	var old := {"id": 99001, "wi": g.universe.station_planet(int(out[0])), "kind": "bounty"}
	var list: Array = [old]
	g.jobs.keep_local(list, g.universe.station_planet(last))
	ok(list.is_empty(), "a far offer from an old save comes off the board")
	# a story step stays, however far
	g.S.contracts.offers = [{"id": 99002, "kind": "jumpers", "planet": old.wi, "story": "x"}, {"id": 99003, "kind": "jumpers", "planet": old.wi}]
	g.economy.drop_far()
	ok(g.S.contracts.offers.size() == 1 and g.S.contracts.offers[0].has("story"), "story missions stay on the board from any distance")
	# the wanted list follows you, but not the warrants you took
	g.outlaws.st().list.clear()
	g.S.current = g.universe.station_planet(last)
	var ro: Array = g.outlaws.roster()
	for o in ro:
		o.wi = old.wi
	ro[0].hunted = true
	g.outlaws._come_near()
	var here: Dictionary = g.galaxy.local()
	ok(int(ro[0].wi) == int(old.wi) and ro.slice(1).all(func(o): return here.has(g.db.system_of(int(o.wi)))), "outlaws on the wanted list are close by, and a warrant you hold stays put")
	t.fresh()

## v0.60: the combat ladder, rescue calls and mining plot contracts on the
## same five tiers.
func test_tiers_more():
	t.fresh()
	var L = g.ladder
	var ok_rungs := true
	for r in range(L.RUNGS.size()):
		ok_rungs = ok_rungs and int(L.make_offer(r, 0).tier) == r and int(L.board_rows()[r].tier) == r
	ok(ok_rungs, "the five ladder rungs are the five tiers, Drone sweep Easy to Warlord hunt Elite")
	# rescue calls
	var rl = g.roles
	g.S.current = 0
	g.S.worlds[0].warships = []
	rl.st().offers.clear()
	var seen := {}
	for i in range(12):
		rl.st().offers.clear()
		for o in rl.offers(0):
			seen[int(o.get("tier", -1))] = true
	ok(not seen.has(-1) and not seen.has(2) and seen.has(0), "rescue calls carry a tier: Easy for a new pilot, now and then Standard")
	ok(rl.lock_text({"tier": 0}) == "" and rl.lock_text({"tier": 1}) != "", "a Standard rescue call needs a bought ship")
	ok(rl.rescue_pay(0, 2, 4) > rl.rescue_pay(0, 2, 0), "an Elite rescue pays more than an Easy one")
	var call := {"id": 9970, "wi": 0, "p": Vector2(2400, 0), "n": 3, "pod": true, "aboard": false, "med": false, "tier": 3, "pay": 1000.0}
	rl.rescues().append(call)
	g.S.player = Vector2(2400, 900)
	g.S.velocity = Vector2.ZERO
	rl.tick = 1.0
	rl.step(0.1, false)
	var guards := 0
	for x in g.S.worlds[0].warships:
		if x.get("home", null) == call.p:
			guards += 1
	ok(call.get("guarded", false) and guards == (rl.RESCUE_GUARD[3] as Array).size(), "raiders circle a Veteran rescue call (%d)" % guards)
	g.S.worlds[0].warships = []
	rl.rescues().clear()
	# mining plot contracts
	var pp = g.plots
	var wi := int(g.S.current)
	pp.st().offers.erase(str(wi))
	var tiers_ok := true
	for o in pp.offers(wi):
		var nn: Vector2i = pp.PLOT_N[pp.tier_of(o)]
		tiers_ok = tiers_ok and o.has("tier") and int(o.n) >= nn.x and int(o.n) <= nn.y
	ok(tiers_ok, "mining contracts carry a tier, and the load fits it")
	ok(pp.lock_text({"tier": 0}) == "" and pp.lock_text({"tier": 2}) != "", "a Hard mining contract needs a medium hull")
	var j := {"id": 9980, "wi": wi, "k": 5, "n": 200, "tier": 2, "pay": 1.0, "got": 0}
	pp.spawn_raiders(j)
	ok(j.raided and g.S.worlds[wi].warships.size() == (pp.PLOT_RAIDERS[2] as Array).size(), "claim raiders come for a Hard contract plot")
	g.S.worlds[wi].warships = []
	# the app shows them all
	var keys := {}
	g.S.contracts.offers.append(L.make_offer(0, 0))
	g.S.contracts.offers.back().id = 99990
	for e in g.contracts_app.entries():
		if int(e.get("tier", -1)) >= 0:
			keys[str(e.key).get_slice(":", 0)] = true
	ok(keys.has("plot") and keys.has("job"), "the Contracts app shows tiers on mining contracts and ladder rungs (%s)" % ", ".join(keys.keys()))


## Fixes from the mission playtest bot (tests/mission_bot.gd).
func test_playtest_fixes():
	_space_setup()
	var J = g.jobs
	# a combat-ladder group whose last raiders are disabled (they drift; your
	# guns won't target them) finishes the job instead of waiting forever
	var o: Dictionary = g.ladder.make_offer(1, 0)
	g.S.contracts.active.append(o)
	J.step(0, g.S.player, 0.1)
	var grp: Array = J.group(o)
	ok(grp.size() == 2, "the wing patrol is out (%d)" % grp.size())
	g.combat.destroy(0, grp[0])
	grp[1].hp = 1.0
	g.combat.disable(grp[1])
	var cr := float(g.S.credits)
	J.step(0, g.S.player, 0.1)
	ok(not g.S.contracts.active.has(o) and float(g.S.credits) > cr, "a ladder job ends when its last raider is disabled")
	g.S.worlds[0].warships = []
	# a claim-jumper bounty pays when the target is disabled
	var b := _mk("jumpers", 0, false)
	b.planet = 0
	g.economy.accept(int(b.id))
	J.step(0, g.S.player, 0.1)
	var tgt: Dictionary = J.target_ship(b)
	ok(not tgt.is_empty(), "the claim-jumper is out")
	if not tgt.is_empty():
		g.combat.disable(tgt)
	J.step(0, g.S.player, 0.1)
	ok(not g.S.contracts.active.has(b), "a disabled claim-jumper pays the bounty")
	g.S.worlds[0].warships = []
	# extraction on a planet without a hub: home is your base, and once the
	# hold is empty the marker goes back to the site for a new prize rock
	var far := -1
	for wi in range(1, g.S.worlds.size()):
		if g.progress.planet_open(wi) and not g.base.has_hub(wi):
			far = wi
			break
	if far >= 0:
		var e := _mk("extract", 0, false)
		e.planet = far
		e.rock_id = 4242
		g.S.contracts.active.append(e)
		g.S.cargo[int(e.res)] = 5
		var tg: Dictionary = J.target(e)
		ok(int(tg.planet) == g.base.base_wi() and str(tg.label).begins_with("BRING"), "extraction ore goes home to your base (%s)" % str(tg.label))
		g.S.cargo[int(e.res)] = 0
		ok(int(J.target(e).planet) == far, "with the hold empty the marker goes back for another prize rock")
		g.S.contracts.active.erase(e)
	# v0.86: a station exchange takes extraction ore
	var xw := -1
	for wi in range(g.S.worlds.size()):
		if g.progress.planet_open(wi) and not J.exchange_at(wi).is_empty() and not g.base.has_hub(wi):
			xw = wi
			break
	if xw >= 0:
		var hx := _mk("extract", 0, false)
		hx.planet = xw
		hx.rock_id = 4243
		g.S.contracts.active.append(hx)
		g.S.cargo[int(hx.res)] = int(hx.n)
		ok(str(J.target(hx).label).begins_with("HAND IN") and int(J.target(hx).planet) == xw, "extraction ore goes to the exchange on the mission planet")
		var crx := float(g.S.credits)
		J.step_handin(hx, xw, J.exchange_at(xw)[0] + Vector2(0, g.exchange.BODY_R + 200.0))
		ok(not g.S.contracts.active.has(hx) and float(g.S.credits) > crx and int(g.S.cargo[int(hx.res)]) == 0, "handing the ore in at the exchange finishes the job")
	# prize rocks are worth the name even before rare ores are known
	var pz: int = J.prize_ore(int(g.S.current), 0)
	ok(g.db.rarity(pz) >= 1, "a prize rock is never plain stone or iron (%s)" % g.db.res(pz).name)
	# board titles: first letter up, pay not repeated, "T8" kept whole
	ok(g.contracts_app.title_case("escort a freighter to Fuel Stop T8 (₢7800)") == "Escort a freighter to Fuel Stop T8", "board titles keep their words and drop the repeated pay")
	ok(g.contracts_app.title_case("escape pod with 1 aboard off Null (₢3650, 5475 with a med bay)") == "Escape pod with 1 aboard off Null", "rescue titles read as sentences")
	# the autopilot flies round the exchange instead of wedging in its docks
	var spots: Array = g.exchange.spots(0)
	if not spots.is_empty():
		var c: Vector2 = spots[0]
		var r: float = float(g.exchange.BODY_R)
		# from your base straight across the exchange (the line the bot's
		# Drone sweep took when it wedged in a dock)
		var dirv := (c - Vector2.ZERO).normalized()
		g.S.player = Vector2.ZERO
		g.S.velocity = Vector2.ZERO
		g.S.fuel = g.fuel.cap()
		g.input_dir = Vector2.ZERO
		var dest: Vector2 = c + dirv * (r + 900.0)
		g.set_waypoint(dest)
		g.ship.autopilot = true
		var reached := false
		for k in range(20 * 90):
			g.input_dir = Vector2.ZERO      # the keys, read fresh each frame in play
			g.sim_step(0.05)
			if g.S.player.distance_to(dest) < 120.0 or not g.ship.autopilot:
				reached = g.S.player.distance_to(dest) < 200.0
				break
		ok(reached, "the autopilot gets past the exchange to a waypoint behind it (%d m short)" % int(g.S.player.distance_to(dest)))
		g.ship.autopilot = false
		g.waypoint = null
	# v0.86: mining contracts are priced on the pay scale at every tier
	var pp = g.plots
	var band_ok := true
	for tier in range(5):
		var nn: Vector2i = pp.PLOT_N[tier]
		var n := (nn.x + nn.y) / 2
		var mins: float = float(n) / float(pp.UNITS_PM[tier]) + pp.TRIP_MIN
		var per_min: float = pp.pay_for(n, tier, "C") / mins
		band_ok = band_ok and per_min >= 0.8 * g.pay.rate(tier) and per_min <= 1.2 * g.pay.rate(tier)
	ok(band_ok, "mining contracts pay the tier's rate for the minutes they take")
	ok(pp.pay_for(270, 4, "C") > 5.0 * pp.pay_for(55, 0, "C"), "an Elite mining contract pays far more than an Easy one (%s vs %s)" % [g.fmt(pp.pay_for(270, 4, "C")), g.fmt(pp.pay_for(55, 0, "C"))])
	# a new game's missile rack fits the starter ship
	ok(int(g.pilot.store_default().missiles) <= g.pilot.missiles_max(), "a new game's missile count fits the starter's rack")

## Audit recommendations (Dec 2026): faction filter, Nearest first, far
## conflict work locked for a new pilot, faction objectives, Scoria.
func test_audit_board():
	_space_setup()
	var ca = g.contracts_app
	var a: Dictionary = g.ladder.make_offer(0, 0)
	a.faction = "concord"
	var b: Dictionary = g.ladder.make_offer(0, 0)
	b.faction = "rust"
	g.S.contracts.offers.append_array([a, b])
	ca.set_fac("rust")
	var rows: Array = ca.filtered("c_all").filter(func(e): return str(e.key).begins_with("job:"))
	ok(not rows.is_empty() and rows.all(func(e): return e.active or str(e.fac) == "rust"), "the faction filter shows only that faction's offers")
	ca.set_fac("")
	ok(ca.filtered("c_all").size() > rows.size(), "All factions shows every offer again")
	g.ui.open("c_all")
	ok(_find_meta(g.ui.body, "fac_filter") != null and _find_meta(g.ui.body, "near_sort") != null, "the board has a faction filter and a Nearest first toggle")
	ca.set_near(true)
	var open: Array = ca.filtered("c_all").filter(func(e): return not e.active and e.accept is Callable)
	var js: Array = open.map(func(e): return int(e.jumps) if int(e.jumps) >= 0 else 99)
	var sorted := js.duplicate()
	sorted.sort()
	ok(js == sorted, "Nearest first sorts open offers by jumps away")
	ca.set_near(false)
	# far conflict work needs a ship you bought
	var far := {"faction": "concord", "kind": "jumpers", "tier": 0, "min_ship": 1}
	g.S.hull_owned = [0]
	ok(g.pay.rank() >= 1 or g.jobs.lock_text(far) == "Needs a ship you bought", "conflict work 2+ jumps away is locked until you buy a ship")
	# objectives lead with faction work
	g.S.contracts.active.clear()
	var fl: Array = g.goals.faction_lines()
	ok(not fl.is_empty() and str(fl[0].text).begins_with("Take a faction contract"), "with no contract running, the objectives say to take a faction contract")
	ok(fl.any(func(x): return str(x.text).begins_with("Reach ")), "the objectives name the next standing rank to reach")
	# the Ember Verge planet no longer shares the Cinder system's name
	var names: Array = g.db.planets.map(func(pl): return str(pl.name))
	ok(not names.has("Cinder") and names.has("Scoria"), "Ember Verge's planet Cinder is now Scoria")

## v0.89: a Contracts tab per career, with locked jobs folded away.
func test_contract_tabs():
	_space_setup()
	var ca = g.contracts_app
	ok(ca._space_cat({"kind": "extract"}) == "mining" and ca._space_cat({"kind": "prospect"}) == "mining"
		and ca._space_cat({"kind": "deliver"}) == "mining" and ca._space_cat({"kind": "haul"}) == "cargo"
		and ca._space_cat({"kind": "salvage"}) == "salvage", "mining missions file under Mining, hauls under Cargo")
	var plots: Array = ca.entries().filter(func(e): return str(e.key).begins_with("plot:"))
	ok(plots.is_empty() or plots.all(func(e): return e.cat == "mining"), "mining plots file under Mining")
	ok(ca.filtered("c_mining").all(func(e): return e.cat == "mining"), "the Mining tab shows only mining work")
	var easy: Dictionary = g.ladder.make_offer(0, 0)
	var elite: Dictionary = g.ladder.make_offer(4, 0)
	g.S.contracts.offers.append_array([easy, elite])
	var combat: Array = ca.filtered("c_combat")
	var locked: Array = combat.filter(func(e): return ca.is_locked(e))
	var open: Array = combat.filter(func(e): return not ca.is_locked(e))
	ok(not locked.is_empty() and not open.is_empty(), "the combat tab has jobs you can take and locked ones (%d/%d)" % [open.size(), locked.size()])
	ok(combat.all(func(e): return str(e.where) != "" or e.active == false and not str(e.key).begins_with("job:")), "every space offer says where it is")
	ca.show_locked = false
	g.ui.open("c_combat")
	var rows := _contract_rows(g.ui.body)
	var fold := _find_meta(g.ui.body, "locked_fold")
	ok(fold != null and int(fold.get_meta("locked_fold")) == locked.size(), "locked jobs fold under one button")
	ok(not rows.has(str(locked[0].key)) and rows.has(str(open[0].key)), "folded locked jobs aren't listed")
	fold.pressed.emit()
	ok(_contract_rows(g.ui.body).has(str(locked[0].key)), "the button unfolds them")
	ca.show_locked = false
	g.ui.open("c_mining")
	ok(g.ui.win.visible and g.ui.tab == "c_mining", "the Mining tab opens")
	g.ui.close()

func _contract_rows(n: Node) -> Array:
	var out: Array = []
	if n.has_meta("contract"):
		out.append(str(n.get_meta("contract")))
	for c in n.get_children():
		out.append_array(_contract_rows(c))
	return out

func _find_meta(n: Node, k: String) -> Node:
	if n.has_meta(k):
		return n
	for c in n.get_children():
		var f := _find_meta(c, k)
		if f != null:
			return f
	return null

## v0.92: the Contract Hub / atrium board / Back Room is a terminal in the
## Security office's style: tabs, career stripe rows, a job card with the
## reward, and Accept on the lit bar (Enter).
func test_contract_board():
	_space_setup()
	var CB = preload("res://src/stations/contract_board.gd")
	var was_touch: bool = g.touch
	g.set_touch(false)
	g.S.contracts.offers.append(g.ladder.make_offer(0, 0))
	var b = CB.Board.new(g, null, "legal")
	g.add_child(b)
	b.layout()
	ok(b.head_title.text == "CONTRACT BOARD" and b.tab_row.visible, "the board has the terminal header and tabs")
	var rows := _contract_rows(b.box)
	ok(not rows.is_empty(), "the board lists open jobs as stripe rows (%d)" % rows.size())
	ok(b.jobs().all(func(e): return str(e.cat) != "backroom"), "no Back Room work on the legal board")
	var acc: Button = b.primary()
	ok(acc != null and acc.text.begins_with("Accept"), "the picked job's lit bar is Accept")
	var n0: int = g.contracts_app.active_count()
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	b._unhandled_input(enter)
	ok(g.contracts_app.active_count() == n0 + 1, "Enter accepts the job")
	b.pick_tab("active")
	ok(b.jobs().all(func(e): return e.active) and not _contract_rows(b.box).is_empty(), "the Active tab lists your jobs")
	b.pick_tab("record")
	ok(b.box.get_child_count() > 0, "the Record tab shows your mission record")
	b.free()
	var br = CB.Board.new(g, null, "illegal")
	g.add_child(br)
	ok(br.head_title.text == "BLACK MARKET CONTRACTS" and br.jobs().all(func(e): return str(e.cat) == "backroom"), "the Back Room board shows only illegal work")
	br.free()
	g.set_touch(true)
	var bt = CB.Board.new(g, null, "legal")
	g.add_child(bt)
	bt.layout()
	var vs: Vector2 = bt.get_viewport_rect().size
	ok(bt.frame.position.x > vs.x * 0.2 and bt.find_children("*", "Button", true, false).all(func(x): return x.custom_minimum_size.y == 0.0 or x.custom_minimum_size.y >= 32.0), "on touch it is the right-hand kiosk with finger-sized bars")
	bt.free()
	g.set_touch(was_touch)

## v0.93 Gallows Rock: the outlaw port in Ember Verge (until the galaxy remap
## tags a system with outlaw_port). Black Market Contracts are posted
## everywhere, its prizes only there; lawful stations have no Back Room.
func test_outlaw_port():
	var u = g.universe
	var ex = g.exchange
	ok(u.outlaw_si() == g.db.system_by_key("outlaw_port") and not u.lawful(u.outlaw_si()), "Gallows Rock has its own lawless system on the atlas")
	g.db.systems[3]["outlaw_port"] = true
	u._outlaw_of = Vector2i(-1, -1)      # it is looked for once a galaxy
	ok(u.outlaw_si() == 3, "a system tagged outlaw_port takes it (the galaxy remap)")
	g.db.systems[3].erase("outlaw_port")
	u._outlaw_of = Vector2i(-1, -1)
	var wi: int = u.outlaw_wi()
	g.S.current = 0
	ok(ex.den_port(0).is_empty() and not ex.ports(0).any(func(p): return str(p.kind) == "den"), "no outlaw port at Kepler Reach")
	g.ground.st().done = 5      # the fixer deals with you
	var ca = g.contracts_app
	ok(ca.entries().any(func(e): return str(e.cat) == "backroom" and not e.active), "Black Market Contracts are posted everywhere")
	g.S.current = wi
	var dp: Dictionary = ex.den_port(wi)
	ok(not dp.is_empty() and ex.ports(wi).any(func(p): return str(p.kind) == "den"), "Gallows Rock is a port in Ember Verge's space")
	ok(ex.bodies(wi).any(func(b): return (b[0] as Vector2).distance_to(dp.c) < 1.0), "and a solid body ships fly round")
	g.S.player = dp.entry
	ok(str(ex.port_here().get("kind", "")) == "den", "at its lane beacon you can dock there")
	ok(ex.dock(dp) and ex.in_hangar() and ex.at_den(), "docking lands you in its hangar")
	ok(ex.to_concourse() and ex.at_den(), "and the lift goes up to its concourse")
	var room = ex.node
	var I = room.Items
	ok(room.den and room.zone_open(I.zone_index("hidden")) and not room.zone_open(I.zone_index("law")) and not room.zone_open(I.zone_index("yard")),
		"the den has a Back Room, no Security office and no showroom")
	ok(room.displays.any(func(d): return str(d.item.kind) == "missions" and str(d.item.key) == "illegal"), "its contract board is the Back Room's")
	ok(not room.displays.any(func(d): return str(d.item.kind) == "missions" and str(d.item.key) == "legal"), "and there is no legal contract board")
	ok(ca.entries().any(func(e): return str(e.cat) == "backroom" and not e.active), "Back Room jobs are posted here")
	ex.undock()
	if ex.in_hangar():
		ex.node.start_launch()
		ex.launch_done()
	ok(not ex.inside(), "you can leave again")
	g.S.current = 0

# ------------------------------------------------------------- story chains

func _story_offers(k: String) -> Array:
	return g.S.contracts.offers.filter(func(o): return str(o.get("story", "")) == k)

## Story chains (9.5b): a chain opens with standing, posts one step at a time
## at its system, the finale offers two branches and the one you finish
## applies its outcome once; the chain's state survives a save.
func test_story():
	t.fresh()
	_space_setup()
	var sy = g.story
	var k := "leaky_lane"
	var d: Dictionary = sy.def(k)
	ok(not d.is_empty() and sy.steps(k).size() >= 2 and (d.finale as Array).size() == 2, "the Leaky Lane chain is in the content")
	g.S.standing["concord"] = 20.0
	sy.sync()
	ok(sy.lock_text(k) != "" and _story_offers(k).is_empty(), "the chain stays shut below its standing")
	g.S.standing["concord"] = 55.0
	sy.sync()
	var offs := _story_offers(k)
	ok(sy.is_open(k) and offs.size() == 1, "with standing the chain opens and posts its first step")
	var o: Dictionary = offs[0]
	ok(g.db.system_of(int(o.planet)) == int(g.db.system_by_key("kepler")) and str(o.foe) == "pirates", "the first step happens at Kepler against pirates")
	ok(g.people.giver(o) == g.people.name_of("okafor"), "the card names Okafor as the giver")
	ok(g.story.card_desc(o).find("Okafor") >= 0 and str(o.cname).begins_with("The Leaky Lane 1/"), "the card carries her line and the step count")
	ok(not g.jobs.locked(o), "the first step is open to the ship you fly")
	var before: int = g.economy.board_count()
	sy.sync()
	ok(_story_offers(k).size() == 1 and g.economy.board_count() == before, "the chain posts one step at a time, outside the board's limit")
	# walk the steps
	var n: int = sy.steps(k).size()
	for i in range(n):
		o = _story_offers(k)[0]
		ok(int(o.sstep) == i, "step %d on the board" % (i + 1))
		g.S.contracts.offers.erase(o)
		g.S.contracts.active.append(o)
		g.economy.complete(o)
		ok(int(sy.rec(k).step) == i + 1, "finishing step %d moves the chain on" % (i + 1))
		g.economy.complete(o)
		ok(int(sy.rec(k).step) == i + 1, "an old copy of a step never moves it twice")
		sy.sync()
	var fin := _story_offers(k)
	ok(fin.size() == 2 and fin.all(func(x): return x.has("branch")), "the finale posts both branches")
	ok(fin.any(func(x): return str(x.faction) == "lantern" and str(x.foe) == "concord"), "Morrow's deal is posted by the Lantern Syndicate against customs")
	var turn: Dictionary = fin.filter(func(x): return int(x.branch) == 0)[0]
	g.S.unlocked = maxi(int(g.S.unlocked), 3)
	for h in [5, 8, 12]:
		if not g.S.hull_owned.has(h) and h < g.db.data.HULLS.size():
			g.S.hull_owned.append(h)
	g.S.contracts.active.clear()
	ok(g.economy.accept(int(turn.id)) or g.jobs.locked(turn), "the finale can be taken (or asks for a ship)")
	if not g.S.contracts.active.has(turn):
		g.S.contracts.offers.erase(turn)
		g.S.contracts.active.append(turn)
		sy.on_accept(turn)
	ok(_story_offers(k).is_empty(), "taking one branch takes the other off the board")
	var cust: float = g.orgs.value("customs") if g.orgs.known("customs") else 0.0
	g.economy.complete(turn)
	var r: Dictionary = sy.rec(k)
	ok(bool(r.closed) and int(r.branch) == 0 and sy.flag("morrow_exposed") and not sy.flag("morrow_bought"), "turning Morrow in closes the chain on that branch")
	ok(not g.orgs.known("customs") or g.orgs.value("customs") > cust, "customs thinks better of you")
	var dl: Dictionary = g.people.last_deed("morrow")
	ok(not dl.is_empty() and str(dl.text).find("Arrested") >= 0, "Morrow's record says what you did")
	var cust2: float = g.orgs.value("customs") if g.orgs.known("customs") else 0.0
	sy.settle(turn, "")
	ok(not g.orgs.known("customs") or g.orgs.value("customs") == cust2, "the outcome applies once")
	sy.sync()
	ok(_story_offers(k).is_empty(), "a closed chain posts nothing more")
	ok(sy.rows().any(func(x): return str(x.key) == k and bool(x.closed) and str(x.line).find("Morrow") >= 0), "the People page shows how it ended")
	# save and load
	var path := "user://test_story.save"
	ok(g.saver.save(path) and g.saver.load_game(path), "save and load")
	ok(bool(g.story.rec(k).closed) and g.story.flag("morrow_exposed"), "the chain's ending survives a save")
	t.fresh()

## Cold Forges: the Clan chain's ending fills the Keelyard's store, and the
## other branch sells Kell out to the Concord.
## Act 1 of the main story (content_story.py "dead_air"): salvage, a boarding,
## a landing and a meeting, each played to its end through its own system, with
## a decision after them that moves standing and the next mission's odds.
func test_story_dead_air():
	t.fresh()
	_space_setup()
	var sy = g.story
	var k := "dead_air"
	sy.sync()
	ok(sy.is_open(k) and _story_offers(k).size() == 1, "Dead Air opens whatever your standing")
	# 1: the satellite
	var o: Dictionary = _story_offers(k)[0]
	ok(str(o.kind) == "salvage" and int(o.get("sweep", 0)) > 0 and not g.jobs.locked(o), "it starts with a debris field a starter ship can cut up")
	ok(g.economy.accept(int(o.id)), "the first step can be taken")
	g.economy.complete(o)
	sy.sync()
	var q: Dictionary = sy.pending(k)
	ok(not q.is_empty() and str(q.key) == "talbot" and _story_offers(k).is_empty(), "a decision waits and holds the next step back")
	ok(sy.entries(g.contracts_app).size() == 1, "the open decision is listed with your contracts")
	var c0: float = g.factions.standing("concord")
	var r0: float = g.factions.standing("rust")
	ok(sy.effects(q.options[1]).any(func(e): return float(e[1]) < 0.0), "the card shows what an option costs you")
	ok(sy.choose(k, 1), "an option can be taken")
	ok(g.factions.standing("rust") > r0 and g.factions.standing("concord") < c0 and sy.flag("air_clans"), "letting the Clans listen wins them over and costs the Concord")
	ok(sy.pending(k).is_empty() and not sy.choose(k, 0), "a decision is made once")
	# 2: Sela Roake
	o = _story_offers(k)[0]
	ok(o.get("board", false) and str(o.help) == "rust" and g.jobs.helpers(o) == [["rust", 1]], "the Clans fly with you on the next job")
	ok(g.economy.accept(int(o.id)), "the bounty can be taken")
	ok(str(o.get("twist", "")) == "", "no twist gets in the way of the boarding")
	g.S.current = int(o.planet)
	g.S.player = o.site
	g.jobs.step(int(g.S.current), g.S.player, 0.1)
	var s: Dictionary = g.jobs.target_ship(o)
	ok(not s.is_empty() and str(s.captain) == "Sela Roake" and s.get("boardjob", false), "her ship is out there")
	ok(g.jobs.help_ships(o).size() == 1, "one Clan ship came along")
	g.combat.hit(int(o.planet), s, 99999.0)
	ok(s.get("disabled", false) and float(s.hp) > 0.0, "her ship is crippled, never blown up")
	ok(g.boarding.boardable(s), "and it can be boarded")
	g.jobs.step(int(g.S.current), g.S.player, 0.1)
	ok(g.S.contracts.active.has(o), "crippling her is not enough")
	sy.on_boarded(s, "")
	ok(g.S.contracts.active.has(o), "leaving with the captain still fighting is not enough")
	sy.on_boarded(s, "surrendered")
	ok(not g.S.contracts.active.has(o) and int(sy.rec(k).step) == 2, "beating her on her bridge is")
	ok(g.S.worlds[int(o.planet)].warships.all(func(x): return not x.has("ally_job")), "the Clan ship goes home")
	ok(str(sy.pending(k).key) == "Sela Roake", "alive, she asks what she is worth")
	ok(sy.choose(k, 1) and sy.flag("roake_free"), "she can be let go")
	# 3: Choir Fall
	o = _story_offers(k)[0]
	ok(str(o.kind) == "land" and int(g.jobs.target(o).planet) == g.sites.planet_of(g.sites.site("choir_fall")), "the crash site is on Glasswater")
	g.ground.st().active = g.ground.tutorial_contract()
	ok(g.jobs.locked(o), "a landing waits while you have an on-foot contract")
	g.ground.st().active = {}
	ok(g.economy.accept(int(o.id)), "then it can be taken")
	var m: Dictionary = g.ground.active()
	ok(int(m.get("story_job", -1)) == int(o.id) and str(m.site_key) == "choir_fall" and int(m.beasts) == 2, "you land on its contract, with fewer hunters for a friend of the Clans")
	g.ground.abandon()
	ok(not g.S.contracts.active.has(o) and int(sy.rec(k).step) == 2, "dropping the landing drops the step")
	sy.sync()
	o = _story_offers(k)[0]
	ok(g.economy.accept(int(o.id)), "it is posted again")
	g.economy.abandon(int(o.id))
	ok(g.ground.active().is_empty(), "dropping the step drops the landing")
	sy.sync()
	o = _story_offers(k)[0]
	g.economy.accept(int(o.id))
	var cr: float = g.S.credits
	g.ground.complete("test")
	ok(int(sy.rec(k).step) == 3 and g.S.credits > cr and g.ground.active().is_empty(), "cutting the recorder out finishes and pays it")
	ok(sy.choose(k, 0) and sy.flag("fall_shared"), "the wreck can be shared")
	# 4: the Oruun
	o = _story_offers(k)[0]
	ok(str(o.kind) == "talk" and int(g.jobs.target(o).planet) == g.db.capital_planet(g.db.system_by_key("crossroads")), "Singer Auren is at Crossroads")
	g.economy.accept(int(o.id))
	ok(not sy.on_talk("envoy") and sy.on_talk("story"), "only Auren can hear it")
	ok(int(sy.pending(k).step) == -1 and not bool(sy.rec(k).closed), "the last decision ends the act")
	ok(sy.choose(k, 0) and bool(sy.rec(k).closed) and sy.flag("song_shared"), "singing it aloud closes Dead Air")
	ok(_story_offers(k).is_empty(), "nothing is left on the board")
	# a dead captain decides for you
	t.fresh()
	_space_setup()
	var r: Dictionary = sy.rec(k)
	r.opened = true
	r.step = 1
	sy.sync()
	o = _story_offers(k)[0]
	g.economy.accept(int(o.id))
	g.S.current = int(o.planet)
	g.S.player = o.site
	g.jobs.step(int(g.S.current), g.S.player, 0.1)
	sy.on_boarded(g.jobs.target_ship(o), "dead")
	ok(sy.flag("roake_dead") and sy.pending(k).is_empty(), "with Roake dead there is nothing to decide")
	t.fresh()

## Standing decides who flies with you and how many you face (jobs.gd helpers()).
func test_job_odds():
	t.fresh()
	_space_setup()
	var o := {"id": 1, "kind": "jumpers", "faction": "concord", "foe": "rust", "tier": 1, "planet": int(g.S.current)}
	g.S.standing["concord"] = 0.0
	g.S.standing["rust"] = 0.0
	ok(g.jobs.helpers(o).is_empty() and g.jobs.grudge(o) == 0, "strangers get neither help nor grudges")
	g.S.standing["concord"] = 20.0
	g.S.standing["rust"] = -30.0
	ok(g.jobs.helpers(o) == [["concord", 1]] and g.jobs.grudge(o) == 1, "a friend sends a ship, an enemy brings one more")
	g.S.standing["concord"] = 60.0
	ok(g.jobs.helpers(o) == [["concord", 2]] and g.jobs.odds_text(o).contains("2 ships"), "a trusted pilot gets two, and the card says so")
	t.fresh()

func test_story_forges():
	t.fresh()
	_space_setup()
	var sy = g.story
	var k := "cold_forges"
	g.S.standing["rust"] = 0.0
	sy.sync()
	ok(not sy.is_open(k), "the Clan chain waits for Clan standing")
	g.S.standing["rust"] = 40.0
	sy.sync()
	var o: Dictionary = _story_offers(k)[0]
	ok(str(o.faction) == "rust" and str(o.foe) == "vharr" and str(o.kind) == "convoy", "Kell's first job is a Clan ore convoy against the Swarm")
	ok(g.reputation.rival_of(o) == "vharr", "it hurts the Swarm")
	sy.rec(k).step = sy.steps(k).size()
	g.S.contracts.offers.erase(o)
	sy.sync()
	var fin := _story_offers(k)
	ok(fin.size() == 2, "the finale has two branches")
	var lit: Dictionary = fin.filter(func(x): return int(x.branch) == 0)[0]
	var fsi: int = g.db.system_by_key("foundry")
	var pl: float = g.market.stock(fsi, "plating")
	g.S.contracts.offers.erase(lit)
	g.S.contracts.active.append(lit)
	sy.on_accept(lit)
	g.economy.complete(lit)
	ok(sy.flag("keelyard_lit") and g.market.stock(fsi, "plating") > pl, "lighting the forges fills the Keelyard's plating")
	t.fresh()

## Missions pass 1 (briefing.gd): every space job has a briefing, a live
## objective checklist and an optional bonus that pays extra when met.
func test_briefings():
	_space_setup()
	var B = g.brief
	for k in ["extract", "jumpers", "salvage", "prospect", "convoy", "blockade"]:
		var o := _mk(k, 1)
		var b: Dictionary = B.briefing(o)
		ok(str(b.text) != "" and not "{" in str(b.text), "%s has a filled-in briefing: %s" % [k, str(b.text).left(60)])
		var obs: Array = B.objectives(o)
		ok(obs.size() >= 2 and obs.filter(func(x): return str(x.state) == "now").size() == 1, "%s has objectives with one current step" % k)
		ok(o.has("bonus") and B.bonus_text(o) != "", "%s rolled a bonus objective (%s)" % [k, str(o.get("bonus", ""))])
	# the Contracts app's detail card shows them
	var oc := _mk("convoy", 1)
	var e: Dictionary = {}
	for x in g.contracts_app.entries():
		if str(x.key) == "job:%d" % int(oc.id):
			e = x
	var card: VBoxContainer = g.contracts_app._detail(e, 300.0)
	var n := 0
	for c in card.get_children():
		if c.has_meta("objective"):
			n += 1
	ok(n >= 3, "the detail card lists the objectives (%d)" % n)
	card.free()
	# a blockade run that stays unseen pays the bonus
	var J = g.jobs
	var o := _mk("blockade", 1)
	o.bonus = "unseen"
	g.economy.accept(int(o.id))
	ok(str(B.objectives(o)[-1].state) == "bonus", "the bonus is still open on accept")
	g.S.velocity = Vector2.ZERO
	g.S.player = o.site + Vector2(40, 0)
	var cr := float(g.S.credits)
	J.step(0, g.S.player, 0.1)
	J.step(0, g.S.player, 0.1)
	ok(not g.S.contracts.active.has(o), "the unseen run finished")
	ok(float(g.S.credits) - cr >= float(o.reward.credits) * 1.24, "an unseen run pays the bonus (a level-up may add more) (%d of %d)" % [int(float(g.S.credits) - cr), int(o.reward.credits)])
	# spotted: the bonus is missed, the base pay stands
	var o2 := _mk("blockade", 1)
	o2.bonus = "unseen"
	g.economy.accept(int(o2.id))
	var cord: Array = []
	J.step(0, Vector2(9000, 9000), 0.1)
	cord = J.cordon(o2)
	J.step(0, cord[0].p + Vector2(60, 0), 0.1)
	ok(B.bonus_state(o2) == "missed", "being spotted misses the bonus")
	g.S.player = o2.site + Vector2(40, 0)
	g.S.velocity = Vector2.ZERO
	cr = float(g.S.credits)
	J.step(0, g.S.player, 0.1)
	ok(float(g.S.credits) - cr < float(o2.reward.credits) * 1.2, "a spotted run pays no bonus")
	# hull and par time
	var o3 := _mk("jumpers", 0)
	o3.bonus = "hull"
	g.economy.accept(int(o3.id))
	o3.hull_min = 0.3
	ok(B.bonus_state(o3) == "missed", "dropping below half hull misses the hull bonus")
	var o4 := _mk("salvage", 0)
	o4.bonus = "fast"
	g.economy.accept(int(o4.id))
	ok(int(o4.par) >= 1 and B.bonus_state(o4) == "bonus", "a par time is set on accept (%d min)" % int(o4.par))
	g.S.play_time = float(g.S.play_time) + float(o4.par) * 60.0 + 5.0
	ok(B.bonus_state(o4) == "missed", "running past par misses the speed bonus")
	ok(B.now_text_for("job:%d" % int(o4.id)) != "", "the tracker gets the current step")

## Missions play item 1 (twists.gd): every space job rolls one hidden twist
## on accept, and each kind plays out: reinforcements, a rival crew, a
## runner and a distress call.
func _twist_job(kind: String, tw: String, tier := 1) -> Dictionary:
	var o := _mk(kind, tier)
	o.planet = 0
	if not o.get("site", null) is Vector2 or kind in ["jumpers", "salvage"]:
		o.site = g.jobs.rim_pos(0)
	if tw != "":
		o.mtwist = tw
	g.S.player = Vector2(0, 300)
	ok(g.economy.accept(int(o.id)), "took a %s job (twist %s)" % [kind, tw])
	return o

func test_twists():
	_space_setup()
	var J = g.jobs
	var T = g.twists
	# rolling: one hidden twist per job; Easy jobs only a distress call
	var seen := {}
	for i in range(12):
		var o := _mk(["extract", "jumpers", "salvage", "convoy"][i % 4], 1 + i % 3)
		T.on_accept(o)
		seen[str(o.get("mtwist", ""))] = true
		ok(o.has("mtwist") and T.SPACE[str(o.kind)].has(str(o.mtwist)), "a %s job rolls a twist from its pool (%s)" % [o.kind, str(o.get("mtwist", ""))])
	ok(seen.size() >= 3, "twists vary between jobs (%s)" % str(seen.keys()))
	var easy := _mk("jumpers", 0)
	T.on_accept(easy)
	ok(str(easy.get("mtwist", "")) == "distress", "an Easy job only gets a distress call")
	g.S.contracts.offers.clear()
	# reinforcements jump in once you've been at the site a while
	var o1 := _twist_job("extract", "reinforce", 2)
	g.S.player = o1.site + Vector2(200, 0)
	var before: int = J.group(o1).size()
	for i in range(int((T.REINFORCE_AT + 16.0) / 0.5)):
		T.step(o1, 0, g.S.player, 0.5)
	ok(bool(o1.get("tw_on", false)) and T.ships(o1).size() >= 1 and J.group(o1).size() > before, "reinforcements arrived and joined the job's group (%d)" % T.ships(o1).size())
	var line: Dictionary = T.line(o1)
	ok(str(line.get("state", "")) == "now" and g.brief.now_text(o1) == str(line.text), "the reinforcements are the current objective")
	J.on_abandon(o1)
	ok(T.ships(o1).is_empty(), "abandoning the job sends them away")
	g.S.contracts.active.erase(o1)
	# a rival crew strips the wreck you came to salvage
	var o2 := _twist_job("salvage", "rival")
	g.S.player = o2.site + Vector2(300, 0)
	for i in range(int((T.RIVAL_AT + 1.0) / 0.5)):
		T.step(o2, 0, g.S.player, 0.5)
	var rv: Array = T.ships(o2)
	ok(rv.size() >= 2 and str(rv[0].fac) == T.rival_fac(o2) and not rv[0].has("guard"), "a rival crew of another outfit shows up (%d %s)" % [rv.size(), str(rv[0].fac) if not rv.is_empty() else "-"])
	o2.t = 5.0
	for s in rv:
		s.p = o2.site
	T.step(o2, 0, g.S.player, 1.0)
	ok(float(o2.t) < 5.0, "a rival over the wreck strips your salvage progress")
	g.economy.complete(o2)
	ok(T.ships(o2).is_empty(), "the rival crew pulls out when the job is done")
	# the bounty runs: disable them before the jump drive spools
	var o3 := _twist_job("jumpers", "flee")
	g.S.player = o3.site + Vector2(250, 0)
	J.spawn(o3)
	var tg: Dictionary = J.target_ship(o3)
	ok(not tg.is_empty(), "the bounty target is out on the rim")
	T.step(o3, 0, g.S.player, 0.1)
	ok(not bool(o3.get("tw_on", false)), "a healthy target doesn't run")
	tg.hp = g.combat.hp_cap(tg) * 0.3
	var p0: Vector2 = tg.p
	T.step(o3, 0, g.S.player, 0.1)
	ok(bool(o3.get("tw_on", false)) and tg.get("scripted", false) and float(o3.tw_left) > 10.0, "a badly hurt target runs for the jump point (%d s)" % int(o3.get("tw_left", 0)))
	T.step(o3, 0, g.S.player, 2.0)
	ok(tg.p.distance_to(g.S.player) > p0.distance_to(g.S.player), "the runner flies away from you")
	var failed := _log("space:jumpers", "failed")
	for i in range(int(float(o3.tw_left) / 1.0) + 2):
		J.step(0, g.S.player, 1.0)
		if not g.S.contracts.active.has(o3):
			break
	ok(not g.S.contracts.active.has(o3) and _log("space:jumpers", "failed") == failed + 1 and J.target_ship(o3).is_empty(), "a target that jumps out loses the job")
	var o4 := _twist_job("jumpers", "flee")
	J.spawn(o4)
	var tg4: Dictionary = J.target_ship(o4)
	tg4.hp = g.combat.hp_cap(tg4) * 0.3
	T.step(o4, 0, g.S.player, 0.1)
	tg4.disabled = true
	T.step(o4, 0, g.S.player, 0.1)
	ok(str(o4.get("tw_end", "")) == "caught" and not tg4.has("scripted"), "disabling the runner stops them")
	ok("caught" in T.debrief(o4), "the debrief tells the twist: %s" % T.debrief(o4))
	g.S.contracts.active.erase(o4)
	# a distress call: answer it for a reward, or find a lure
	var o5 := _twist_job("convoy", "distress")
	T.step(o5, 0, g.S.player, T.DISTRESS_AT + 0.5)
	ok(bool(o5.get("tw_on", false)) and o5.get("tw_p", null) is Vector2, "a distress call comes in")
	ok(str(g.brief.objectives(o5)[-2].state) == "bonus" and "distress" in str(g.brief.objectives(o5)[-2].text), "it shows as an optional objective")
	o5.tw_lure = false
	var cr := float(g.S.credits)
	T.step(o5, 0, o5.tw_p, 0.1)
	ok(str(o5.tw_end) == "met" and float(g.S.credits) - cr >= T.tw_pay(o5) - 1.0 and T.tw_pay(o5) > 0.0, "answering it pays (+%d)" % int(float(g.S.credits) - cr))
	g.S.contracts.active.erase(o5)
	var o6 := _twist_job("convoy", "distress")
	T.step(o6, 0, g.S.player, T.DISTRESS_AT + 0.5)
	o6.tw_lure = true
	T.step(o6, 0, o6.tw_p, 0.1)
	ok(str(o6.tw_end) == "lure" and T.ships(o6).size() == 2, "a lure brings out raiders")
	g.S.contracts.active.erase(o6)
	var o7 := _twist_job("convoy", "distress")
	T.step(o7, 0, g.S.player, T.DISTRESS_AT + 0.5)
	T.step(o7, 0, g.S.player, T.DISTRESS_LIFE + 1.0)
	ok(str(o7.tw_end) == "missed" and str(T.line(o7).state) == "missed", "an unanswered call goes silent")
	g.S.contracts.active.erase(o7)
	g.S.worlds[0].warships = []

## Missions play item 1 on foot: bonus objectives and twists in the sites.
func test_foot_twists():
	g.S.current = 0
	g.S.worlds[0].warships = []
	var gr = g.ground
	# offers roll a bonus objective (and a hidden twist where the type has one)
	var nb := 0
	var nsafe := 0
	for i in range(12):
		var m: Dictionary = gr.make_offer(i % 3 == 0)
		if str(m.type) == "beam":
			nsafe += 1       # field engineering is safe work: no bonus, no twist
			ok(not m.has("bonus") and not m.has("mtwist"), "a beam job has no bonus or twist")
			continue
		if m.has("bonus") and g.brief.foot_text(m) != "":
			nb += 1
		ok(not m.has("mtwist") or g.twists.FOOT[str(m.type)].has(str(m.mtwist)), "a %s offer's twist is from its pool" % str(m.type))
	ok(nb == 12 - nsafe, "every combat on-foot offer has a bonus objective (%d of %d)" % [nb, 12 - nsafe])
	# reinforcements come through the airlock
	var room = _board("clear", 4242, {"mtwist": "reinforce", "bonus": "unhurt"})
	if room == null:
		return
	ok(not room.twist.is_empty(), "the site knows its twist")
	var n0: int = room.alive()
	_tick(room, float(room.twist.at) + 0.5)
	ok(bool(gr.active().get("tw_on", false)) and room.alive() > n0, "reinforcements arrived (%d -> %d hostiles)" % [n0, room.alive()])
	var hud: Array = room.SiteTwist.hud(room)
	ok(hud.size() >= 1 and "health" in str(hud[-1][0]), "the Suit HUD shows the bonus objective")
	_kill_all(room)
	var cr := float(g.S.credits)
	var rw := float(gr.active().reward)
	_finish(room, "clear", "foot:clear")
	ok(float(g.S.credits) - cr >= rw * 1.24, "an unhurt clear pays the bonus (+%d on %d)" % [int(float(g.S.credits) - cr), int(rw)])
	# a rival crew boards and fights the holders as well as you
	room = _board("clear", 4243, {"mtwist": "rival", "bonus": null})
	if room == null:
		return
	_tick(room, float(room.twist.at) + 0.5)
	var rivals: Array = room.twist.rivals
	ok(rivals.size() >= 2 and rivals[0].rival and str(rivals[0].model) != str(room.foe.model), "a rival crew boarded with its own look (%d)" % rivals.size())
	var holder: Dictionary = {}
	for e in room.enemies:
		if not e.dead and not e.get("rival", false):
			holder = e
			break
	holder.p = rivals[0].p + Vector2(40, 0)
	var tg: Dictionary = room.target_of(holder)
	ok(tg.get("foe") == rivals[0] or tg.get("ally", 1) == null, "the holders turn their guns on the rivals")
	var hp0 := float(holder.hp)
	room.bullets.append({"p": rivals[0].p, "v": (holder.p - rivals[0].p).normalized() * 540.0, "dmg": 5.0, "player": false, "life": 1.0, "col": Color.RED, "rv": true, "from": rivals[0].p})
	room.step_bullets(0.05)
	room.step_bullets(0.05)
	ok(float(holder.hp) < hp0, "a rival's shot hurts a holder")
	gr.abandon()
	g.scenes.exit({})
	# a distress call: patch up the stranded crewman for a reward
	room = _board("clear", 4244, {"mtwist": "distress"})
	if room == null:
		return
	_tick(room, room.SiteTwist.DISTRESS_T + 0.5)
	ok(bool(gr.active().get("tw_on", false)) and room.twist.has("sos"), "a distress call comes over the radio")
	room.player.p = room.twist.sos.p + Vector2(10, 0)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "sos", "you can patch up the survivor")
	cr = float(g.S.credits)
	room.interact()
	ok(str(gr.active().get("tw_end", "")) == "met" and float(g.S.credits) > cr, "patching them up pays (+%d)" % int(float(g.S.credits) - cr))
	gr.abandon()
	g.scenes.exit({})
	# the bounty's boss runs for an escape shuttle
	room = _board("bounty", 4245, {"mtwist": "flee"})
	if room == null:
		return
	var boss: Dictionary = {}
	for e in room.enemies:
		if e.boss:
			boss = e
	boss.hp = float(boss.max_hp) * 0.4
	room._process(0.05)
	ok(boss.get("runner", false) and room.pod_p != Vector2.INF, "a badly hurt boss runs for an escape shuttle")
	var failed := _log("foot:bounty", "failed")
	boss.p = room.pod_p + Vector2(10, 0)
	boss.state = "fight"
	room._process(0.05)
	ok(gr.active().is_empty() and _log("foot:bounty", "failed") == failed + 1, "a boss who reaches the shuttle gets away")
	g.scenes.exit({})
	# bonus judging
	var mm := {"bonus": "fast", "par": 6, "site_s": 400.0, "reward": 1000.0}
	ok(g.brief.foot_state(mm) == "missed", "too long on site misses the speed bonus")
	mm = {"bonus": "sweep", "left": 0, "reward": 1000.0}
	ok(g.brief.foot_state(mm, true) == "met", "leaving no hostile standing meets the sweep bonus")

## Every hand-drawn deserted station (stations/dead_plans.gd), whole and cut down for
## an easy job: each room can be walked to once the power is on, the job's room
## and a breaker are where they should be, and nobody stands inside furniture.
func test_deserted_places():
	g.S.current = 0
	g.S.worlds[0].warships = []
	var DP = preload("res://src/stations/dead_plans.gd")
	for n in DP.PLACES:
		DP.only = n
		for tier in [1, 4]:
			for lit in [false, true]:
				if not g.ground.active().is_empty():
					g.ground.abandon()
				var m: Dictionary = g.ground.make_offer(false)
				m.erase("mtwist")
				m.merge({"type": "clear", "foe": "bandit", "tier": tier, "seed": 4242 + tier, "powered": lit, "wi": int(g.S.current)}, true)
				g.ground.st().active = m
				g.ground.board()
				var room = g.scenes.mode_node
				if room == null:
					ok(false, "%s: no room" % n)
					continue
				var at := "%s, tier %d" % [n, tier]
				ok(room.art() != null and str(room.plan.place) == n, "%s: drawn by hand" % at)
				if lit:
					var lost := []
					for i in range(room.rooms.size()):
						if room.path_to(room.exit_p, room.room_centre(i)).size() < 2 and i != room.start_room or room.blocked(room.room_centre(i), 8.0):
							lost.append(i)
					ok(lost.is_empty(), "%s: every room can be walked to (%s)" % [at, str(lost)])
					var gone := []
					for pr in room.props:
						if not room.vox.has_sprite(str(pr[0])):
							gone.append(pr[0])
					ok(gone.is_empty(), "%s: every piece has its model (%s)" % [at, str(gone)])
				else:
					var pw: Dictionary = room.power
					ok(pw.seals.any(func(q): return int(q.room) == room.goal_room), "%s: the job's room is sealed" % at)
					ok(pw.breaker != Vector2.INF and room.path_to(room.exit_p, pw.breaker + Vector2(0, 15)).size() > 1, "%s: the breaker can be reached in the dark" % at)
					ok(not (pw.vac as Dictionary).is_empty() or not (pw.vent as Dictionary).is_empty(), "%s: part of it has no air" % at)
					ok(not room.crates.is_empty() and not room.enemies.is_empty(), "%s: loot and guards (%d, %d)" % [at, room.crates.size(), room.enemies.size()])
				_leave(room)
			# a boss's hall on top: one way in, and no way round it
			var rng := RandomNumberGenerator.new()
			var b: Dictionary = room_plan(tier, rng)
			var hall: Rect2i = b.rooms[b.goal].r
			ok(hall.size == Vector2i(22, 14) and int(b.dist[b.goal]) >= 2 and int(b.dist[b.goal]) < 99 and b.cuts[b.goal].size() in range(1, 8),
				"%s, tier %d: a boss's hall opens on the station once (%s, %d away)" % [n, tier, str(b.cuts[b.goal]), int(b.dist[b.goal])])
	DP.only = ""

## Every hand-drawn facility and outpost (stations/work_plans.gd), whole and as an
## easy job gets it: each room can be walked to, the pieces have their models, a
## facility's last room is behind keycard doors with a terminal you can reach.
func test_work_places():
	g.S.current = 0
	g.S.worlds[0].warships = []
	var WP = preload("res://src/stations/work_plans.gd")
	for th in WP.PLACES:
		for n in WP.PLACES[th]:
			WP.only = n
			for tier in ([1, 4] if n != "pit" else [3]):
				for ty in (["core", "assassin"] if th == "facility" else ["defend"]):
					if not g.ground.active().is_empty():
						g.ground.abandon()
					var m: Dictionary = g.ground.make_offer(false)
					m.erase("mtwist")
					m.merge({"type": ty, "foe": "bandit", "tier": tier, "seed": 4242 + tier, "wi": int(g.S.current)}, true)
					g.ground.st().active = m
					g.ground.board()
					var room = g.scenes.mode_node
					var at := "%s, tier %d, %s" % [n, tier, ty]
					if room == null:
						ok(false, "%s: no room" % at)
						continue
					ok(room.art() != null and str(room.plan.place) == n, "%s: drawn by hand" % at)
					if th == "facility":
						var sc: Dictionary = room.sec
						ok(sc.locks.size() == 1 and int(sc.locks[0].room) == room.goal_room, "%s: the last room is locked" % at)
						ok(sc.terms.any(func(q): return str(q.kind) == "access" and room.path_to(room.exit_p, q.p + Vector2(0, 20)).size() > 1), "%s: its terminal can be reached" % at)
						ok(sc.terms.size() == 2 and not sc.cams.is_empty() and not sc.panels.is_empty(), "%s: security console, cameras, alarm" % at)
						room.SiteStealth.quiet(room)
					var lost := []
					for i in range(room.rooms.size()):
						if room.path_to(room.exit_p, room.room_centre(i)).size() < 2 and i != room.start_room or room.blocked(room.room_centre(i), 8.0):
							lost.append(i)
					ok(lost.is_empty(), "%s: every room can be walked to (%s)" % [at, str(lost)])
					var gone := {}
					for pr in room.props + room.statics:
						if not room.vox.has_sprite(str(pr[0])):
							gone[pr[0]] = true
					ok(gone.is_empty(), "%s: every piece has its model (%s)" % [at, str(gone.keys())])
					ok(not room.crates.is_empty() and (ty == "defend" or not room.enemies.is_empty()), "%s: loot and guards (%d, %d)" % [at, room.crates.size(), room.enemies.size()])
					var stuck := 0
					for en in room.enemies:
						if room.blocked(en.p, 6.0) and not room.flies(en):
							stuck += 1
					ok(stuck == 0, "%s: no guard stands in the furniture (%d)" % [at, stuck])
					_leave(room)
				var b: Dictionary = room_plan(tier, RandomNumberGenerator.new(), th)
				ok((b.rooms[b.goal].r as Rect2i).size == Vector2i(22, 14) and int(b.dist[b.goal]) in range(2, 99) and b.cuts[b.goal].size() in range(1, 8),
					"%s, tier %d: a boss's hall opens on the place once (%s, %d away)" % [n, tier, str(b.cuts[b.goal]), int(b.dist[b.goal])])
	WP.only = ""

func room_plan(tier: int, rng: RandomNumberGenerator, theme := "derelict") -> Dictionary:
	return preload("res://src/stations/site_layout.gd").plan(theme, tier, rng, Vector2i(22, 14))

## Missions play item 2: a deserted station's power and air
## (stations/site_power.gd). Sealed sections until the breaker is thrown,
## dormant turrets that wake with the power, airless sections where the suit
## runs on its own air.
func test_deserted_power():
	g.S.current = 0
	g.S.worlds[0].warships = []
	var SP = preload("res://src/stations/site_power.gd")
	var sealed := 0
	var seeds := [4242, 99, 1717, 2027, 31337, 777]
	for sd in seeds:
		var room = _board("clear", sd, {"mtwist": null}, false)
		if room == null:
			continue
		var pw: Dictionary = room.power
		ok(not pw.is_empty(), "seed %d: a derelict site has a power system" % sd)
		ok(not room.powered() and room.light_mood() == "deserted", "seed %d: the station starts dark" % sd)
		ok(pw.breaker != Vector2.INF, "seed %d: there is a breaker" % sd)
		ok(room.path_to(room.player.p, pw.breaker + Vector2(0, room.T * 0.6)).size() > 1, "seed %d: the breaker can be walked to with the power off (room %d, %s)" % [sd, int(pw.broom), str(pw.breaker / room.T)])
		var gc: Vector2 = room.room_centre(room.goal_room)
		if not (pw.seals as Array).is_empty():
			sealed += 1
			ok(room.path_to(room.player.p, gc).size() <= 1, "seed %d: the goal module is sealed off" % sd)
		var turrets: Array = pw.turrets
		ok(not turrets.is_empty(), "seed %d: sentry turrets stand in the station" % sd)
		var asleep := true
		for e in turrets:
			asleep = asleep and bool(e.dormant)
		ok(asleep, "seed %d: the turrets sleep while the power is off" % sd)
		# stand in front of a sleeping turret: it holds fire
		var tp: Vector2 = turrets[0].p
		room.player.p = room.clear_spot(tp + Vector2(0, room.T * 2.0))
		var b0: int = room.bullets.size()
		for e in room.enemies:
			if str(e.get("role", "")) != "turret":
				e.dead = true
		_tick(room, 1.5)
		ok(room.bullets.size() == b0, "seed %d: a dormant turret doesn't shoot" % sd)
		# throw the breaker
		room.player.p = pw.breaker + Vector2(0, room.T * 0.6)
		room.update_near()
		ok(room.near is Dictionary and str(room.near.kind) == "breaker", "seed %d: the breaker offers to restore power" % sd)
		room.interact()
		ok(room.powered() and room.light_mood() == "restored" and bool(room.mission.powered), "seed %d: power restored, the lights come up, the contract remembers" % sd)
		_tick(room, 3.0)
		ok(bool(pw.open) and room.path_to(room.player.p, gc).size() > 1, "seed %d: the blast doors open" % sd)
		var awake := 0
		for e in turrets:
			if not e.dead and not bool(e.dormant):
				awake += 1
		ok(awake == turrets.size(), "seed %d: every turret woke with the power" % sd)
		ok(room.alive() == 0, "seed %d: turrets aren't crew (clear doesn't wait on them)" % sd)
		var shot := false
		room.player.p = room.clear_spot(tp + Vector2(0, room.T * 2.0))
		for i in range(60):
			_top_up(room)
			room._process(0.05)
			if float(room.player.hp) + float(room.player.shield) < g.personal.max_hp() + g.personal.max_shield():
				shot = true
				break
		ok(shot, "seed %d: an awake turret opens fire (los %s, %d away, dead %s, dormant %s)" % [sd, str(room.los(tp, room.player.p)), int(tp.distance_to(room.player.p)), str(turrets[0].dead), str(turrets[0].dormant)])
		for e in turrets:
			room.hurt_enemy(e, 99999.0, e.p)
		ok(room.drops.filter(func(d): return d.p == tp).is_empty(), "seed %d: a wrecked turret leaves no body" % sd)
		_leave(room)
	ok(sealed >= seeds.size() - 1, "most layouts seal the goal (%d of %d)" % [sealed, seeds.size()])
	# air: a seed with vented modules or breaches
	var room = _board("clear", 4242, {"mtwist": null}, false)
	if room == null:
		return
	var pw: Dictionary = room.power
	var vac := Vector2.INF
	for q in pw.vent:
		vac = (Vector2(q) + Vector2(0.5, 0.5)) * room.T
		break
	if vac == Vector2.INF:
		for q in pw.vac:
			vac = (Vector2(q) + Vector2(0.5, 0.5)) * room.T
			break
	ok(vac != Vector2.INF, "the station has an airless section")
	for e in room.enemies:
		e.dead = true
	room.player.p = vac
	ok(SP.vacuum(room, vac), "no air there")
	for i in range(int(10.0 / 0.05)):
		room._process(0.05)
	ok(float(pw.air) < SP.AIR_MAX - 8.0 and float(pw.air) > SP.AIR_MAX - 12.0, "the suit runs on its own air in the vacuum (%.1f s left)" % float(pw.air))
	room.feed_suit()
	ok(not SP.air(room).is_empty(), "the suit HUD shows the air left")
	pw.air = 0.5
	var hp0: float = room.player.hp
	for i in range(40):
		room._process(0.05)
	ok(float(room.player.hp) < hp0, "an empty tank hurts (%.1f -> %.1f)" % [hp0, float(room.player.hp)])
	room.player.p = room.exit_p
	room.player.hp = g.personal.max_hp()
	for i in range(80):
		room._process(0.05)
	ok(float(pw.air) >= SP.AIR_MAX - 0.01 and SP.air(room).is_empty(), "back in the air the tank refills")
	if not (pw.vent as Dictionary).is_empty():
		var vq: Vector2i = pw.vent.keys()[0]
		SP.restore(room, true)
		ok(not SP.vacuum(room, (Vector2(vq) + Vector2(0.5, 0.5)) * room.T), "power brings the air back to the vented modules")
	_leave(room)

## Missions play item 3 (site_dark.gd): dark caves where the suit light
## matters, ambushes from side tunnels, a boss who bolts for a back exit.
func test_dark_caves():
	g.S.current = 0
	g.S.worlds[0].warships = []
	var gr = g.ground
	var room = _board("bounty", 4246, {"mtwist": "reinforce"})
	if room == null:
		return
	ok(room.theme() == "cave" and not room.dark.is_empty(), "a bounty is a cave with the dark helpers on")
	var lit: int = room.dark.lit.size()
	ok(lit >= 2 and lit < room.rooms.size(), "only some caverns keep their lanterns (%d of %d)" % [lit, room.rooms.size()])
	ok(room.dark.lit.has(room.start_room) and room.dark.lit.has(room.goal_room), "the entry and the hideout stay lit")
	var unlit := 0
	for i in range(room.lamps.size()):
		if room.lamp_light(i, room.lamps[i]).is_empty():
			unlit += 1
	ok(unlit > 0, "cave lamps in dark caverns are out (%d of %d)" % [unlit, room.lamps.size()])
	ok(not room.dark.pockets.is_empty(), "the cave has side tunnels (%d)" % room.dark.pockets.size())
	ok(not room.dark.ambush.is_empty(), "guards wait in a side tunnel (%d squads)" % room.dark.ambush.size())
	if not room.dark.ambush.is_empty():
		var am: Dictionary = room.dark.ambush[0]
		var e: Dictionary = am.squad[0]
		ok(str(e.state) == "ambush" and e.p.distance_to(am.pk.end) < room.T * 3.0, "an ambusher lurks at the tunnel's end")
		room.t = 10.0
		room.player.p = room.exit_p
		room.step_enemy(e, 0.05)
		ok(str(e.state) == "ambush", "it waits while you are far off")
		room.player.p = room.clear_spot(am.pk.mouth)
		room.step_enemy(e, 0.05)
		ok(str(e.state) == "fight" and bool(e.get("hunt", false)) and am.sprung, "passing the mouth springs the ambush")
		for o in am.squad:
			ok(str(o.state) == "fight", "the whole squad rushes out")
	# the suit light: off in the dark, they only spot you close
	var dark_p := Vector2.INF
	for q in room.tiles:
		var p: Vector2 = (Vector2(q) + Vector2(0.5, 0.5)) * room.T
		if room.lmap.at(p).get_luminance() < 0.05:
			dark_p = p
			break
	ok(dark_p != Vector2.INF, "the cave has pitch-dark floor")
	room.player.p = dark_p
	room.player.last_shot = -99.0
	room._process(0.05)
	ok(is_equal_approx(room.see_r(), room.SEE_R), "with the suit light on they see you as far as ever")
	room.SiteDark.toggle(room)
	room._process(0.05)
	ok(not room.dark.on and room.see_r() < room.SEE_R * 0.5, "light off in the dark: spotted only up close (%d)" % int(room.see_r()))
	room.player.last_shot = room.t
	room._process(0.05)
	ok(is_equal_approx(room.see_r(), room.SEE_R), "a shot gives you away")
	room.player.p = room.exit_p
	room.player.last_shot = -99.0
	room._process(0.05)
	ok(room.see_r() > room.SEE_R * 0.5, "in the lit entry cavern the dark doesn't hide you")
	room.SiteDark.toggle(room)
	ok(room.dark.on, "the light switches back on")
	# a cave boss may bolt for the back exit without the flee twist
	room.dark.run = true
	var boss: Dictionary = {}
	for e in room.enemies:
		if e.boss:
			boss = e
	boss.hp = float(boss.max_hp) * 0.4
	room._process(0.05)
	var at_end := false
	for pk in room.dark.pockets:
		if room.pod_p.distance_to(pk.end) < 1.0:
			at_end = true
	ok(boss.get("runner", false) and at_end, "a badly hurt cave boss runs for a back exit down a side tunnel")
	ok(not bool(gr.active().get("tw_on", false)), "the run doesn't use up the contract's own twist")
	var failed := _log("foot:bounty", "failed")
	boss.p = room.pod_p + Vector2(8, 0)
	boss.state = "fight"
	room._process(0.05)
	ok(gr.active().is_empty() and _log("foot:bounty", "failed") == failed + 1, "a boss who reaches the back exit gets away")
	g.scenes.exit({})

## Missions play item 4 (site_stealth.gd): facility cameras that sound the
## alarm, guards who run for alarm panels, hacking terminals for a keycard
## or to loop the cameras, keycard doors on the goal suite.
func test_facility_stealth():
	g.S.current = 0
	g.S.worlds[0].warships = []
	var SS = preload("res://src/stations/site_stealth.gd")
	var locked := 0
	var seeds := [4242, 99, 1717, 2027, 31337]
	for sd in seeds:
		var room = _board("core" if sd % 2 == 0 else "vault", sd, {"mtwist": null}, false)
		if room == null:
			continue
		var sc: Dictionary = room.sec
		ok(room.theme() == "facility" and not sc.is_empty(), "seed %d: a facility has security" % sd)
		ok(sc.cams.size() >= 2, "seed %d: cameras watch the rooms (%d)" % [sd, sc.cams.size()])
		ok(sc.panels.size() >= 2, "seed %d: alarm panels on the walls (%d)" % [sd, sc.panels.size()])
		var sec_t: Array = sc.terms.filter(func(tm): return str(tm.kind) == "security")
		ok(not sec_t.is_empty(), "seed %d: there is a security console" % sd)
		var gc: Vector2 = room.room_centre(room.goal_room)
		if sc.locks.is_empty():
			continue
		locked += 1
		ok(room.path_to(room.player.p, gc).size() <= 1, "seed %d: the goal suite is locked" % sd)
		var acc: Array = sc.terms.filter(func(tm): return str(tm.kind) == "access")
		ok(acc.size() == 1, "seed %d: there is an access terminal" % sd)
		var off: Array = room.enemies.filter(func(e): return e.get("officer", false))
		ok(off.size() == 1, "seed %d: a security officer carries a keycard" % sd)
		if acc.is_empty():
			continue
		var tm: Dictionary = acc[0]
		ok(room.path_to(room.player.p, SS._front(tm.p)).size() > 1, "seed %d: the access terminal can be walked to" % sd)
		for e in room.enemies:
			e.dead = true
		# a hack left early is lost
		room.player.p = SS._front(tm.p)
		room.update_near()
		ok(room.near is Dictionary and str(room.near.kind) == "hack", "seed %d: the terminal offers a hack" % sd)
		room.interact()
		_tick(room, 1.0)
		room.player.p = room.exit_p
		_tick(room, 0.2)
		ok((sc.hack as Dictionary).is_empty() and not bool(tm.done), "seed %d: walking off interrupts the hack" % sd)
		# stay for it
		room.player.p = SS._front(tm.p)
		room.update_near()
		room.interact()
		_tick(room, SS.HACK_T + 0.3)
		ok(bool(tm.done) and bool(sc.card), "seed %d: a finished hack prints a keycard" % sd)
		var lr: Rect2 = sc.locks[0].rects[0]
		room.player.p = room.clear_spot(lr.get_center() + Vector2(0, -lr.size.y * 1.2)) if room.floor_at(lr.get_center() + Vector2(0, -lr.size.y * 1.2)) else lr.get_center()
		SS._doors(room)
		ok(bool(sc.open) and room.path_to(room.exit_p, gc).size() > 1 and bool(room.mission.fc_open), "seed %d: the keycard opens the security doors" % sd)
		_leave(room)
	ok(locked >= seeds.size() - 1, "most facilities lock the goal suite (%d of %d)" % [locked, seeds.size()])
	# a camera that holds you in view sounds the alarm
	var room = _board("core", 4242, {"mtwist": null}, false)
	if room == null:
		return
	var sc: Dictionary = room.sec
	for e in room.enemies:
		e.dead = true
	room.t = 10.0
	var c: Dictionary = {}
	var spot := Vector2.INF
	for cm in sc.cams:
		for ln in [60.0, 90.0, 120.0]:
			var p: Vector2 = cm.p + Vector2.from_angle(float(cm.a)) * ln
			if room.floor_at(p) and room.los(cm.p, p):
				c = cm
				spot = p
				break
		if not c.is_empty():
			break
	ok(not c.is_empty(), "a camera has floor in front of it")
	if not c.is_empty():
		room.player.p = spot
		room.player.last_shot = -99.0
		_tick(room, 0.3)
		ok(float(c.sus) > 0.0 and bool(c.see), "the camera sees you")
		ok(not bool(sc.alarm), "a moment in view isn't enough")
		_tick(room, SS.CAM_T + 0.5)
		ok(bool(sc.alarm) and room.alarm, "held in view, the camera sounds the alarm")
		ok(room.light_mood() == "lockdown", "the alarm turns the lights red")
	_leave(room)
	# guards run for a panel; drop them first and it stays quiet
	room = _board("core", 99, {"mtwist": null}, false)
	if room == null:
		return
	sc = room.sec
	room.t = 10.0
	var guards: Array = room.enemies.filter(func(e): return not e.dead and not e.boss and str(e.role) != "drone")
	for e in room.enemies:
		if e != guards[0]:
			e.dead = true
	room.player.p = room.exit_p
	for cm in sc.cams:
		cm.dead = true          # (cameras have their own check)
	sc.found = room.enemies.filter(func(e): return e.dead)     # bodies seen already
	var gd: Dictionary = guards[0]
	var far := -1
	for i in range(room.rooms.size()):
		if i != room.start_room and i != room.goal_room and (far < 0 or SS._panel_d(room, room.room_centre(i)) > SS._panel_d(room, room.room_centre(far))):
			far = i
	gd.p = room.clear_spot(room.room_centre(far))
	gd.room = far
	gd.state = "fight"
	room._process(0.05)
	ok((sc.caller as Dictionary).is_empty(), "a guard who sees you fights a moment before breaking for a panel")
	for i in range(int((SS.CALL_WAIT + 0.5) / 0.05)):
		_top_up(room)
		room._process(0.05)
		if not (sc.caller as Dictionary).is_empty() or bool(sc.alarm):
			break
	ok(sc.caller == gd and bool(gd.get("caller", false)), "a guard who saw you calls it in")
	ok(int(sc.panel) >= 0, "and runs for the nearest alarm panel")
	room.hurt_enemy(gd, 99999.0, gd.p)
	room._process(0.05)
	ok((sc.caller as Dictionary).is_empty() and not bool(sc.alarm), "drop them before the panel and it stays quiet")
	# a body found raises it again; with the panels offline they radio in
	var g2: Dictionary = room.spawn_enemy(gd.p + Vector2(room.T * 2.0, 0), int(gd.room), "")
	g2.p = room.clear_spot(gd.p + Vector2(room.T * 1.5, 0))
	g2.face = (gd.p - g2.p).angle()
	g2.seen_t = room.t - 10.0
	sc.found = sc.found.filter(func(b): return b != gd)
	room.player.p = room.exit_p
	room._process(0.05)
	ok(str(g2.state) == "fight" and (sc.found as Array).has(gd), "a guard who finds a body raises the alarm")
	var sct: Array = sc.terms.filter(func(tm): return str(tm.kind) == "security")
	if not sct.is_empty():
		ok(not bool(sc.alarm), "(not yet)")
		SS.finish(room, sct[0])
		ok(bool(sc.looped), "the security console loops the cameras")
		sc.caller = {}
		g2.erase("caller")
		for i in range(int((SS.CALL_WAIT + 0.5) / 0.05)):
			_top_up(room)
			room._process(0.05)
			if float(sc.radio) > 0.0 or bool(sc.alarm):
				break
		ok(float(sc.radio) > 0.0 and int(sc.panel) < 0, "with the panels offline the guard radios it in")
		room.player.p = room.exit_p
		g2.stagger = 99.0
		_tick(room, SS.RADIO_T + 0.3)
		ok(bool(sc.alarm), "a radio call left alone sounds the alarm")
	_leave(room)
	# the officer's keycard, and shooting out a camera
	room = _board("vault", 1717, {"mtwist": null}, false)
	if room == null:
		return
	sc = room.sec
	if not sc.locks.is_empty():
		var off: Array = room.enemies.filter(func(e): return e.get("officer", false))
		if not off.is_empty():
			room.hurt_enemy(off[0], 99999.0, off[0].p)
			room._process(0.05)
			ok(sc.cards.size() == 1, "the officer drops a keycard")
			room.player.p = sc.cards[0]
			for e in room.enemies:
				e.dead = true
			room._process(0.05)
			ok(bool(sc.card) and sc.cards.is_empty(), "walk over the card to take it")
	var cam: Dictionary = sc.cams[0]
	room.bullets.append({"p": cam.p + Vector2(0, 40), "v": Vector2(0, -900), "dmg": 10.0, "player": true, "life": 1.0, "col": Color.WHITE})
	_tick(room, 0.1)
	ok(bool(cam.dead), "a shot takes out a camera")
	_leave(room)

## Missions play item 5 (site_bunker.gd): gun nests covering the trenches,
## breach charges for the command bunker's doors, a comms relay that calls
## reinforcements until you cut it.
func test_bunker_assault():
	g.S.current = 0
	g.S.worlds[0].warships = []
	var SB = preload("res://src/stations/site_bunker.gd")
	var sealed := 0
	var nests := 0
	var seeds := [4242, 99, 1717, 2027, 31337]
	for sd in seeds:
		var room = _board("raid", sd, {"mtwist": null}, false)
		if room == null:
			continue
		var bk: Dictionary = room.bunker
		ok(room.theme() == "bunker" and not bk.is_empty(), "seed %d: a bunker has defences" % sd)
		ok(not (bk.relay as Dictionary).is_empty() and not bool(bk.cut), "seed %d: a comms relay is up" % sd)
		ok(room.path_to(room.exit_p, SB._front(bk.relay.p)).size() > 1, "seed %d: the relay can be walked to" % sd)
		nests += (bk.guns as Array).size()
		for e in bk.guns:
			ok(room.floor_at(e.p) and absf(float(e.rest) - PI * 0.5) < 0.01, "seed %d: a gun nest stands on the floor facing down the trench" % sd)
		if bk.locks.is_empty():
			_leave(room)
			continue
		sealed += 1
		var gc: Vector2 = room.room_centre(room.goal_room)
		ok(room.path_to(room.exit_p, gc).size() <= 1, "seed %d: the command bunker is shut" % sd)
		ok(not (bk.locker as Dictionary).is_empty() and room.path_to(room.exit_p, SB._front(bk.locker.p)).size() > 1, "seed %d: the demolitions locker can be walked to" % sd)
		ok(int(bk.charges) == SB.CHARGES, "seed %d: you bring breach charges" % sd)
		_leave(room)
	ok(sealed >= seeds.size() - 1, "most bunkers shut the command bunker (%d of %d)" % [sealed, seeds.size()])
	ok(nests >= seeds.size(), "gun nests guard the lines (%d)" % nests)
	# a gun nest fires down its trench, not behind itself; its shield soaks shots
	var room = _board("raid", 4242, {"mtwist": null}, false)
	if room == null:
		return
	var bk: Dictionary = room.bunker
	for e in room.enemies:
		if not e.get("emplace", false):
			e.dead = true
	room.t = 10.0
	if not bk.guns.is_empty():
		var gn: Dictionary = bk.guns[0]
		var spot := Vector2.INF
		for k in [4.0, 3.0, 2.0]:
			var p: Vector2 = gn.p + Vector2(0, room.T * k)
			if room.floor_at(p) and room.los(gn.p, p):
				spot = p
				break
		ok(spot != Vector2.INF, "the gun nest looks down a trench")
		room.player.p = spot
		ok(_gun_hits(room, 3.0) > 0.0, "the gun nest shoots you in its arc")
		var behind: Vector2 = room.clear_spot(gn.p + Vector2(0, -room.T * 1.2))
		ok(not SB.in_arc(gn, behind), "behind a gun nest is outside its arc")
		room.player.p = behind
		_tick(room, 0.5)
		room.bullets.clear()
		ok(_gun_hits(room, 2.0) == 0.0, "it can't swing round on you behind it")
		var h0: float = float(gn.hp)
		room.hurt_enemy(gn, 20.0, gn.p + Vector2.from_angle(float(gn.face)) * 100.0)
		var front_loss: float = h0 - float(gn.hp)
		room.hurt_enemy(gn, 20.0, gn.p - Vector2.from_angle(float(gn.face)) * 100.0)
		ok(front_loss < 20.0 * 0.5 and h0 - front_loss - float(gn.hp) > front_loss, "the gun shield soaks shots from the front")
		# a breach charge set on it from behind
		room.player.p = behind
		room.update_near()
		ok(room.near is Dictionary and str(room.near.kind) == "breach" and room.near.get("gun") != null, "you can set a charge on a gun nest")
		room.interact()
		room.player.p = room.exit_p
		_tick(room, SB.FUSE + 0.2)
		ok(gn.dead and int(bk.charges) == SB.CHARGES - 1, "the charge destroys the gun nest")
	_leave(room)
	# breach the command bunker, take spares, cut the relay
	room = _board("raid", 4242, {"mtwist": null}, false)
	bk = room.bunker
	room.t = 10.0
	if not bk.locks.is_empty():
		var lc: Dictionary = bk.locker
		for e in room.enemies:
			if not room.in_room(e.p, room.goal_room):
				e.dead = true
		room.player.p = SB._front(lc.p)
		room.update_near()
		ok(room.near is Dictionary and str(room.near.kind) == "bk_locker", "the locker offers breach charges")
		room.interact()
		ok(int(bk.charges) == SB.CHARGES + SB.CACHE and bool(room.mission.bk_cache), "the locker holds spare charges")
		var rc: Rect2 = bk.locks[0].rects[0]
		var at := Vector2.INF
		for d in [Vector2(0, 1.2), Vector2(0, -1.2), Vector2(1.2, 0), Vector2(-1.2, 0)]:
			var p: Vector2 = rc.get_center() + d * room.T
			if room.floor_at(p) and room.path_to(room.exit_p, p).size() > 1:
				at = p
				break
		room.player.p = at
		room.update_near()
		ok(room.near is Dictionary and str(room.near.kind) == "breach" and room.near.get("lock") != null, "the armoured door takes a breach charge")
		room.interact()
		ok(not bool(bk.open) and (bk.armed as Array).size() == 1, "the charge burns down first")
		room.player.p = room.exit_p
		_tick(room, SB.FUSE + 0.1)
		var gc: Vector2 = room.room_centre(room.goal_room)
		ok(bool(bk.open) and bool(room.mission.bk_open) and room.path_to(room.exit_p, gc).size() > 1, "the breach blows the door in")
		var stunned: Array = room.enemies.filter(func(e): return not e.dead and room.in_room(e.p, room.goal_room) and float(e.stagger) > 1.5)
		var inside: Array = room.enemies.filter(func(e): return not e.dead and room.in_room(e.p, room.goal_room))
		ok(not inside.is_empty() and stunned.size() == inside.size(), "everyone inside is stunned (%d of %d)" % [stunned.size(), inside.size()])
	_leave(room)
	# the relay calls squads once you're seen; cut it and nobody comes
	room = _board("raid", 99, {"mtwist": null}, false)
	bk = room.bunker
	room.t = 10.0
	for e in room.enemies:
		e.dead = true
	room.player.p = room.exit_p
	room.raise_alarm()
	ok(room.alarm_wave == 0 and float(bk.call) > 0.0, "the alarm goes out over the relay, not to a team at the airlock")
	var n0: int = room.enemies.filter(func(e): return not e.dead).size()
	_tick(room, SB.CALL_T + 0.3)
	var n1: int = room.enemies.filter(func(e): return not e.dead).size()
	ok(n1 == n0 + SB.squad(room), "a squad comes up from the rear (%d)" % (n1 - n0))
	for e in room.enemies:
		e.dead = true
	var rl: Dictionary = bk.relay
	room.player.p = SB._front(rl.p)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.kind) == "bk_relay", "the relay can be cut")
	room.interact()
	_tick(room, 1.0)
	room.player.p = room.exit_p
	_tick(room, 0.2)
	ok(not bool(bk.cut), "walking off stops the cut")
	room.player.p = SB._front(rl.p)
	room.update_near()
	room.interact()
	_tick(room, SB.CUT_T + 0.3)
	ok(bool(bk.cut) and bool(room.mission.bk_cut), "stay at the cabinet and the relay is cut")
	_tick(room, SB.WAVE_GAP + 1.0)
	ok(room.enemies.filter(func(e): return not e.dead).is_empty(), "with the relay cut no more squads come")
	_leave(room)
	# shot out instead
	room = _board("raid", 1717, {"mtwist": null}, false)
	bk = room.bunker
	for k in range(8):
		room.bullets.append({"p": bk.relay.p + Vector2(0, 4), "v": Vector2(0, -10), "dmg": 12.0, "player": true, "life": 1.0})
		room.SiteBunker._relay_hits(room, 0.05)
	ok(bool(bk.cut), "shooting the relay out cuts it too")
	_leave(room)

## Damage you take over secs, at full health throughout (shield and all).
func _gun_hits(room, secs: float) -> float:
	var lost := 0.0
	for i in range(int(secs / 0.05)):
		_top_up(room)
		var h0: float = float(room.player.hp) + float(room.player.get("shield", 0.0))
		room._process(0.05)
		lost += maxf(0.0, h0 - float(room.player.hp) - float(room.player.get("shield", 0.0)))
	return lost

# ----------------------------------------------- planet jobs (play item 7)

## Offers at a world with wild sites, collected by type.
func _surface_offers() -> Dictionary:
	var out := {}
	for i in range(160):
		var o: Dictionary = g.ground.surface_offer()
		if o.is_empty():
			continue
		var ty := str(o.type)
		if not out.has(ty):
			out[ty] = []
		out[ty].append(o)
	return out

## Land on foot at a surface job's site with the contract running.
func _land(o: Dictionary, patch := {}) -> Variant:
	var gr = g.ground
	if not gr.active().is_empty():
		gr.abandon()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	var m: Dictionary = o.duplicate(true)
	for k in patch:
		if patch[k] == null:
			m.erase(k)
		else:
			m[k] = patch[k]
	gr.st().active = m
	if not g.sites.enter(str(m.site_key), 0, {}):
		ok(false, "landed at %s" % str(m.site_key))
		return null
	var sc = g.sites.scene()
	if sc == null or not is_same(sc.contract, m):
		ok(false, "the %s job's site is up" % str(m.type))
		return null
	return sc

## Missions play item 7: night jobs with flares, dropships (the surface
## twists) and a fighting retreat to your ship.
func test_planet_jobs():
	var fh: int = g.db.capital_planet(1)
	g.S.current = fh
	g.settings[g.devmode.KEY] = false
	var by := _surface_offers()
	ok(by.has("clear") and by.has("bounty"), "the world posts surface clear and bounty jobs (%s)" % str(by.keys()))
	if not by.has("clear") or not by.has("bounty"):
		return
	# offers: surface twists from their own pool, some go in at night
	var nights := 0
	var all := 0
	var pooled := true
	for ty in by:
		for o in by[ty]:
			all += 1
			if bool(o.get("night", false)):
				nights += 1
				pooled = pooled and "night op" in str(o.desc).to_lower()
			if o.has("mtwist") and not g.twists.SURFACE[ty].has(str(o.mtwist)):
				pooled = false
	ok(nights > 0 and nights < all and pooled, "some surface jobs go in at night, and say so (%d of %d)" % [nights, all])
	# a night job: dark, so they spot you late; a flare lights the ground
	var sc = _land(by.clear[0], {"night": true, "mtwist": null, "tier": 2})
	if sc == null:
		return
	ok(sc.NightOps.on(sc) and not sc.dark.is_empty(), "a night job starts with flares and the suit light")
	var lamps: Array = sc.terrain.lamps
	sc.player.p = sc.ramp_p + Vector2(0, -60)
	for l in lamps:
		if sc.player.p.distance_to(l[0]) < float(l[2]):
			sc.player.p = sc.clear_spot(sc.map.focus + Vector2(0, 260))
	sc.player.last_shot = -99.0
	sc.dark.on = false
	_tick(sc, 0.2)
	var dark_r: float = sc.see_r()
	sc.dark.on = true
	_tick(sc, 0.1)
	var light_r: float = sc.see_r()
	ok(sc.NightOps.lit_at(sc, sc.player.p) or dark_r < sc.OPEN_SEE * 0.5, "in the dark they spot you late (%d of %d)" % [int(dark_r), int(sc.OPEN_SEE)])
	ok(light_r > dark_r or sc.NightOps.lit_at(sc, sc.player.p), "your suit light gives you away further off")
	var f0: int = sc.NightOps.flares(sc)
	sc.aim = Vector2.RIGHT
	ok(sc.flare() and sc.NightOps.flares(sc) == f0 - 1, "G throws a flare (%d left)" % sc.NightOps.flares(sc))
	_tick(sc, 1.2)
	var fl: Dictionary = sc.night.list[0] if not sc.night.list.is_empty() else {}
	ok(not fl.is_empty() and sc.NightOps.lit_at(sc, fl.p), "the flare lands and lights the ground")
	sc.player.p = fl.get("p", sc.player.p)
	_tick(sc, 0.1)
	ok(is_equal_approx(sc.see_r(), sc.OPEN_SEE * sc.see_mult()), "standing in its light they see you as far as by day")
	_tick(sc, sc.NightOps.BURN_T + 0.5)
	ok(sc.night.list.is_empty(), "the flare burns out")
	# they put up a flare over you once they're on to you
	var hunter: Dictionary = {}
	for e in sc.enemies:
		if not e.dead:
			hunter = e
			break
	if not hunter.is_empty():
		hunter.state = "fight"
		hunter.p = sc.clear_spot(sc.player.p + Vector2(300, 0))
		sc.night.cd = 0.0
		sc.calm = true
		_tick(sc, 0.1)
		var theirs := false
		for f in sc.night.list:
			theirs = theirs or not f.mine
		ok(theirs, "an alerted guard fires a red flare over you")
		sc.calm = false
	# reinforcements come down in a dropship
	sc = _land(by.clear[0], {"night": null, "mtwist": "reinforce", "tier": 2})
	if sc == null:
		return
	ok(not sc.twist.is_empty() and sc.NightOps.on(sc) == false, "a day job knows its twist")
	var n0: int = sc.alive()
	_tick(sc, float(sc.twist.at) + 0.3)
	ok(bool(g.ground.active().get("tw_on", false)) and sc.ships.size() == 1 and str(sc.ships[0].state) == "down", "a dropship is coming in")
	var dz: float = float(sc.ships[0].z) if not sc.ships.is_empty() else 0.0
	_tick(sc, sc.Dropships.DOWN_T + 0.3)
	var dropped := 0
	for e in sc.enemies:
		if e.get("dropped", false) and not e.dead:
			dropped += 1
	ok(dz > 100.0 and dropped >= 2 and sc.alive() >= n0, "it sets down and a squad comes off (%d)" % dropped)
	_tick(sc, sc.Dropships.SIT_T + sc.Dropships.UP_T + 0.5)
	ok(sc.ships.is_empty(), "the dropship lifts off again")
	ok("dropship" in g.twists.foot_debrief(g.ground.active()), "the debrief says a dropship brought them")
	# a bounty on the run heads for a pickup dropship
	sc = _land(by.bounty[0], {"mtwist": "flee", "tier": 2, "night": null})
	if sc == null:
		return
	var boss: Dictionary = {}
	for e in sc.enemies:
		if e.boss:
			boss = e
	ok(not boss.is_empty(), "the bounty's boss is on site")
	if boss.is_empty():
		return
	boss.hp = float(boss.max_hp) * 0.4
	_tick(sc, 0.1)
	ok(bool(boss.get("runner", false)) and sc.pod_p != Vector2.INF and sc.ships.size() == 1 and bool(sc.ships[0].pickup), "the boss runs for a pickup dropship")
	boss.p = sc.pod_p
	_tick(sc, 0.2)
	ok(bool(sc.objective.get("failed", false)) and g.ground.active().is_empty() and "dropship" in sc.escape_text(boss), "reaching it, they get away on the dropship and the job is lost")
	# the fighting retreat: a bounty done, they drop a squad on your way out
	sc = _land(by.bounty[0], {"mtwist": null, "tier": 3, "night": null})
	if sc == null:
		return
	for e in sc.enemies:
		if e.boss:
			sc.hurt_enemy(e, 99999.0, e.p)
	_tick(sc, 0.2)
	ok(sc.objective.done, "the bounty is down")
	sc.player.p = sc.clear_spot(sc.map.focus)
	_tick(sc, sc.Dropships.QRF_DELAY + 0.4)
	ok(bool(sc.xfil.qrf) and sc.ships.size() == 1, "they call in a dropship between you and your ship")
	if not sc.ships.is_empty():
		var d: Dictionary = sc.ships[0]
		var on_way: float = (d.p as Vector2).distance_to(sc.player.p) + (d.p as Vector2).distance_to(sc.ramp_p)
		ok(on_way < sc.player.p.distance_to(sc.ramp_p) * 1.6 + 200.0, "it lands on your way back")
	_tick(sc, sc.Dropships.DOWN_T + 0.3)
	ok(sc.xfil.squad.size() >= 2 and sc.Dropships.hud(sc).size() >= 1, "a squad hunts you on the way out (%d)" % sc.xfil.squad.size())
	# take off under fire: the engines spool while you hold the ramp
	sc.player.p = sc.ramp_p
	var e0: Dictionary = sc.xfil.squad[0] if not sc.xfil.squad.is_empty() else {}
	if not e0.is_empty():
		e0.p = sc.clear_spot(sc.ramp_p + Vector2(160, 0))
		e0.state = "fight"
	var cr := float(g.S.credits)
	sc.near = {"kind": "sf_ship", "at": sc.ramp_p}
	sc.interact()
	ok(sc.Dropships.spooling(sc) and not sc.leaving, "with them on you, the engines spool first")
	sc.player.p = sc.ramp_p + Vector2(0, 200)
	_tick(sc, 0.1)
	ok(not sc.Dropships.spooling(sc), "leaving the ramp stops the spool")
	sc.player.p = sc.ramp_p
	sc.near = {"kind": "sf_ship", "at": sc.ramp_p}
	sc.interact()
	sc.calm = true
	for i in range(int((sc.Dropships.SPOOL_T + 0.5) / 0.05)):
		if sc.leaving:
			break
		sc.player.p = sc.ramp_p
		_top_up(sc)
		sc._process(0.05)
	ok(sc.leaving and g.ground.active().is_empty() and float(g.S.credits) > cr, "holding the ramp, you lift off and get paid")
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	# a downed pilot waits out in the wilds (the distress twist)
	var cl: Dictionary = by.get("rescue", by.clear)[0]
	sc = _land(cl, {"mtwist": "distress", "tier": 2, "night": null})
	if sc == null:
		return
	ok(sc.twist.has("sos") and sc.floor_at(sc.twist.sos.p) and sc.twist.sos.p.distance_to(sc.ramp_p) > 400.0, "a downed pilot is out off the beaten track")
	_tick(sc, sc.SiteTwist.DISTRESS_T + 0.2)
	sc.player.p = sc.twist.sos.p + Vector2(10, 0)
	var c2 := float(g.S.credits)
	sc.update_near()
	sc.interact()
	ok(float(g.S.credits) > c2 and str(g.ground.active().get("tw_end", "")) == "met", "patching them up pays")
	g.ground.abandon()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})

# --------------------------------------------------------- hunting (hunting.gd)

## Put your shots into a beast from close by until it drops.
func _put_down(sc, a: Dictionary, shots := 1):
	for i in range(shots):
		sc.fauna.hunt.shot({"p": a.p - Vector2(30, 0), "v": Vector2(900, 0), "dmg": a.hp + 1.0 if i == shots - 1 else 1.0, "life": 1.0, "from": a.p - Vector2(80, 0)}, a.p + Vector2(10, 0))

func test_hunting():
	const Hunting := preload("res://src/planets/hunting.gd")
	const Biomes := preload("res://src/planets/biomes.gd")
	var cr = g.crafting
	var lo = g.loadout
	g.S.current = g.db.capital_planet(1)
	g.settings[g.devmode.KEY] = false
	# the tables agree with the animals, the items and the models
	var bad: Array = []
	for land in Biomes.LANDS:
		var kinds: Array = Biomes.LANDS[land].herds.map(func(h): return str(h[0]))
		if Hunting.HUNTERS.has(land):
			kinds.append(Hunting.HUNTERS[land][0] + Hunting.HUNTERS[land][1])
		for k in kinds:
			if not Hunting.GAME.has(k.trim_suffix("_v2")) or not FileAccess.file_exists("res://assets/voxel/vx_an_%s_d.json" % k):
				bad.append("%s: %s" % [land, k])
	for k in Hunting.GAME:
		for e in Hunting.GAME[k][4]:
			if not lo.LOOT.has(e[0]):
				bad.append("%s drops %s" % [k, e[0]])
	ok(bad.is_empty(), "every animal can be hunted, and leaves a body and parts (%s)" % str(bad))
	# contracts: every kind of hunt comes up, with terms and a clear brief
	var modes := {}
	for i in range(900):
		var o: Dictionary = g.ground.surface_offer()
		if str(o.get("type", "")) == "hunt":
			modes[o.hunt.mode] = o
			if str(o.desc) == "" or float(o.reward) <= 0.0:
				bad.append(o.name)
		if modes.size() == 3:
			break
	ok(modes.size() == 3 and bad.is_empty(), "hunts for an alpha, a pack and hides are posted (%s)" % str(modes.keys()))
	if modes.size() < 3:
		return
	# an alpha: no people about, it hunts you, it warns before it springs
	var sc = _land(modes.alpha, {"mtwist": null, "night": false, "tier": 1})
	if sc == null:
		return
	var h = sc.fauna.hunt
	ok(sc.enemies.is_empty() and h.quarry().size() == 1 and not sc.objective.done, "the alpha is there and no soldiers are")
	var boss: Dictionary = h.quarry()[0]
	ok(boss.alpha and boss.name == modes.alpha.hunt.name and str(modes.alpha.hunt.name) in sc.objective_text(), "it goes by its name: %s" % sc.objective_text())
	ok(boss.p.distance_to(sc.ramp_p) > 270.0, "it dens away from your ship (%d)" % int(boss.p.distance_to(sc.ramp_p)))
	for a in sc.fauna.beasts.duplicate():
		if a.has("hp") and a.temper == "hunter" and not is_same(a, boss):
			_put_down(sc, a)
	sc.player.p = sc.clear_spot(boss.p + Vector2(70, 0))
	h._rouse(boss)
	boss.cd = 0.0
	var seen := {}
	var hp0: float = float(sc.player.hp) + float(sc.player.shield)
	for i in range(240):
		sc.t += 1.0 / 30.0
		h.step(boss, 1.0 / 30.0)
		seen[boss.st] = true
		if float(sc.player.hp) + float(sc.player.shield) < hp0:
			break
	ok(seen.has("wind") and ["leap", "dive", "slam"].any(func(s): return seen.has(s)) and float(sc.player.hp) + float(sc.player.shield) < hp0, "it crouches, springs and bites (%s)" % str(seen.keys()))
	sc.player.roll = 0.3
	boss.merge({"st": "wind", "t": 0.01, "cd": 0.0}, true)
	hp0 = float(sc.player.hp) + float(sc.player.shield)
	for i in range(14):
		h.step(boss, 1.0 / 30.0)
	ok(float(sc.player.hp) + float(sc.player.shield) == hp0, "a roll gets you out from under it")
	sc.player.roll = 0.0
	_put_down(sc, boss)
	sc.check_objective()
	ok(sc.objective.done and h.quarry().is_empty(), "killing it finishes the hunt")
	var body: Dictionary = sc.drops.filter(func(d): return d.has("an") and d.an.alpha)[0]
	var gives: Array = body.items.map(func(i): return i.k)
	ok(body.items.all(func(i): return i.has("hid")), "you find it all by searching")
	ok(gives.has("trophy") and gives.has("prime"), "an alpha gives a trophy and a prime hide (%s)" % str(gives))
	sc.near = null
	sc.player.p = body.p + Vector2(12, 0)
	if sc.player.p.distance_to(sc.ramp_p) > sc.SHIP_R:
		sc.crates.clear()
		sc.drops = [body]
		sc.update_near()
		ok(sc.near is Dictionary and str(sc.near.kind) == "drop" and "Skin" in sc.prompt, "you skin it where it lies: %s" % sc.prompt)
		sc.interact()
		_tick(sc, 0.6)
		ok(sc.loot_ui != null, "the loot screen opens")
		sc.close_loot()
	# clean kills against butchery
	var many := {"clean": 0, "blast": 0}
	for how in many:
		for i in range(200):
			var a := {"kind": "woolback", "max": 170.0, "hits": 2, "blast": how == "blast", "alpha": false, "temper": "stout"}
			for it in h.body(a):
				if it.k in ["pelt", "prime"]:
					many[how] += int(it.n) * (4 if it.k == "prime" else 1)
	ok(many.clean > many.blast * 1.6, "clean kills give more and better hide than explosives (%d against %d)" % [many.clean, many.blast])
	# stout ones turn on you, shy ones run
	var bull: Dictionary = h._herd("woolback", "", 1, 240.0)[0]
	h.hurt(bull, 5.0, bull.p + Vector2(50, 0))
	ok(bull.st == "hunt" and bull.mad > 0.0, "a woolback you hurt charges")
	# a cull and the count, kept if you come back
	sc = _land(modes.cull, {"mtwist": null, "night": false, "tier": 1})
	h = sc.fauna.hunt
	ok(h.quarry().size() >= int(h.terms.n), "enough of the pack to cull (%d of %d)" % [h.quarry().size(), int(h.terms.n)])
	_put_down(sc, h.quarry()[0])
	sc.check_objective()
	ok(int(sc.contract.hunt.got) == 1 and not sc.objective.done, "each kill is counted on the contract")
	while not h.quarry().is_empty() and int(h.terms.got) < int(h.terms.n):
		_put_down(sc, h.quarry()[0])
	sc.check_objective()
	ok(sc.objective.done, "culling the pack finishes it")
	# hides: carried back and handed over
	sc = _land(modes.hides, {"mtwist": null, "night": false, "tier": 1})
	h = sc.fauna.hunt
	var item := str(h.terms.item)
	lo.pack().clear()
	ok(h.quarry().size() >= int(h.terms.n), "enough animals for the outfitter's order (%d)" % h.quarry().size())
	sc.check_objective()
	ok(not sc.objective.done, "nothing to hand over yet")
	lo.pack_add(item, int(h.terms.n) + 1)
	sc.check_objective()
	ok(sc.objective.done and h.hand_over() and lo.pack_count(item) == 1, "the order is taken from your pack and the rest is yours")
	g.scenes.exit({})
	g.ground.abandon()
	# recipes: everyone knows them, from pack and lockers, at a fair price
	lo.pack().clear()
	lo.locker().clear()
	for b in cr.of_kind("hide"):
		if not cr.has(str(b.key)) or cr.shop_price(b) != float(b.ref) or (cr.cost_ratio(b) != 0.0 and (cr.cost_ratio(b) < 0.6 or cr.cost_ratio(b) > 0.9)):
			bad.append("%s %.2f of %d" % [b.key, cr.cost_ratio(b), int(cr.shop_price(b))])
	ok(bad.is_empty() and cr.of_kind("hide").size() >= 10, "hide recipes are known and cost 60 to 90%% of the shop price (%s)" % str(bad))
	ok("Needs" in cr.lock("hide_stag_helmet", "workshop"), "the Wild Hunt helmet needs parts: %s" % cr.lock("hide_stag_helmet", "workshop"))
	lo.pack_add("horn", 3)
	lo.pack_add("pelt", 2)
	lo.locker()["prime"] = 1
	g.crafting.st().queue.clear()
	ok(cr.craft("hide_stag_helmet", "workshop") and lo.pack_count("horn") == 0 and not lo.locker().has("prime"), "made from your pack and the lockers")
	cr.step(100.0)
	ok(g.personal.owns("helmet", "stag") and cr.lock("hide_stag_helmet", "workshop") == "You already own one", "and it is yours to wear")
	lo.pack_add("meat", 3)
	ok(cr.craft("meal_huntroast", "galley") and lo.pack_count("meat") == 0, "game meat cooks into a roast")
	cr.step(100.0)
