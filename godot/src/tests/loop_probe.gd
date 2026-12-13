extends RefCounted
## Loop probe (dev): plays one round of every gameplay loop from the same
## mid-game state and prints what each round changed in the shared
## currencies (credits, corp XP, research, stock, standing, faction goods,
## milestones). Then it flags loops that are cut off: no XP, credits only,
## nothing another loop uses, or a payout that falls behind the game.
## v0.26: credits per minute are compared with payscale.gd's mid-game rate.
## Run: godot --headless --path godot -- --smoke --loops

var g
var t
var rows := {}      # loop -> {key: delta}
var mins := {}      # loop -> minutes of play the round stands for

const AIS := ["vharr", "rust", "concord"]

func _init(game, tests):
	g = game
	t = tests

# ------------------------------------------------------------------ setup

func setup():
	t.fresh()
	g.S.credits = 2.0e6
	for i in range(g.db.res_count):
		g.S.stock[i] = 400 if i < 32 else 120
	for tk in g.db.data.TECH:
		if not g.S.research.has(str(tk.key)):
			g.S.research[str(tk.key)] = true
	g.goals.state()
	g.ship.compute()
	# settle the milestones this state already earns, so no round is paid for them
	if g.get("endgame"):
		g.endgame.check_milestones()

func xp_total() -> float:
	var c: Dictionary = g.goals.state()
	var x := float(c.xp)
	for l in range(1, int(c.level)):
		x += g.goals.xp_need(l)
	return x

func stock_value(lo: int, hi: int) -> float:
	var v := 0.0
	for i in range(lo, mini(hi, g.db.res_count)):
		v += float(g.S.stock[i]) * float(g.db.res(i).value)
	return v

func snap() -> Dictionary:
	var s := {
		"credits": float(g.S.credits), "xp": xp_total(), "rp": float(g.S.rp), "bp": float(g.S.blueprints),
		"raw": stock_value(0, 32), "made": stock_value(32, 999),
		"milestones": float(g.endgame.milestone_count()) if g.get("endgame") else 0.0,
	}
	for f in AIS:
		s["rep_" + f] = g.factions.standing(f)
	if g.get("ftech"):
		var gd := 0.0
		for f in AIS:
			gd += float(g.ftech.goods_of(f))
		s["fgoods"] = gd
	return s

func record(loop: String, before: Dictionary, minutes: float):
	var after := snap()
	var d := {}
	for k in after:
		var x := float(after[k]) - float(before.get(k, 0.0))
		if absf(x) > 0.5:
			d[k] = x
	rows[loop] = d
	mins[loop] = minutes

# ------------------------------------------------------------------ loops

func run():
	print("== loop probe (one round of each loop, mid-game state)")
	loop_mining()
	loop_crafting()
	loop_exchange()
	loop_combat()
	loop_territory()
	loop_colonies()
	loop_trade()
	loop_diplomacy()
	loop_racing()
	loop_exploration()
	loop_research()
	report()

func loop_mining():
	setup()
	var b := snap()
	var dt := 1.0 / 20.0
	g.settings.assist = true
	var n := int(180.0 / dt)
	for k in range(n):
		var st: Dictionary = g.ship.st
		var full: bool = g.total(g.S.cargo) >= int(st.cap)
		var target := Vector2.ZERO
		var loose: Dictionary = g.rocks.nearest(0, g.S.player, 600.0, Callable(), true)
		if not full:
			if not loose.is_empty():
				target = loose.p
			else:
				var r: Dictionary = g.rocks.nearest(0, g.S.player, 6000.0, func(x): return not x.has("layers"))
				target = r.p if not r.is_empty() else Vector2.ZERO
		var to: Vector2 = target - g.S.player
		g.input_dir = to.normalized() if to.length() > (40.0 if full or not loose.is_empty() else 70.0) else Vector2.ZERO
		g.bot_fire = not full and loose.is_empty()
		if g.input_dir != Vector2.ZERO:
			g.S.facing = to.angle()
		g.sim_step(dt)
	g.input_dir = Vector2.ZERO
	g.bot_fire = false
	record("mining", b, 3.0)

func loop_crafting():
	setup()
	var b := snap()
	var made := 0
	for c in g.goals.craft_list():
		if g.goals.craft_lock(c) == "" and g.goals.can_craft(c, 1):
			made += g.goals.craft(str(c.key), 1)
	print("  crafting: %d crafts" % made)
	record("crafting", b, 2.0)

func loop_exchange():
	setup()
	var b := snap()
	var items = preload("res://src/stations/shop_items.gd").new(g)
	var bought := 0
	for z in ["outfit", "gear", "fleet"]:
		for it in items.stock(z):
			if items.buy(it):
				bought += 1
	print("  exchange: %d purchases" % bought)
	record("exchange", b, 2.0)

func loop_combat():
	setup()
	var cb = g.combat
	var wi := 0
	for k in ["frigate", "frigate", "corvette", "gunship", "gunship"]:
		cb.spawn(wi, "you", k, Vector2(900, 0) + Vector2(randf_range(-80, 80), randf_range(-80, 80)))
	var b := snap()
	for k in ["corvette", "gunship", "fighter", "fighter"]:
		cb.spawn(wi, "vharr", k, Vector2(1500, 0) + Vector2(randf_range(-80, 80), randf_range(-80, 80)))
	var tt := 0.0
	while cb.enemies_present(wi) and tt < 300.0:
		cb.step_world(wi, 0.25, false)
		tt += 0.25
	# fly over the wrecks to salvage them
	for x in g.S.worlds[wi].get("wrecks", []).duplicate():
		if str(x.fac) != "you":
			cb.salvage(wi, x)
	if g.get("endgame"):
		g.endgame.check_milestones()
	print("  combat: battle over in %ds" % int(tt))
	record("combat", b, 3.0)

func chart(si: int, n := 0) -> int:
	var wi := int(g.db.systems[si].first) + n
	g.S.unlocked = maxi(int(g.S.unlocked), wi + 1)
	g.S.permits[str(si)] = true
	g.rocks.ensure(wi)
	return wi

func claim_up_to(wi: int, n: int) -> int:
	var got := 0
	for pass_i in range(3):
		for k in range(g.claims.sectors(wi).size()):
			if g.claims.owned_count(wi) < n and g.claims.claim(wi, k):
				got += 1
	return got

func loop_territory():
	setup()
	var b := snap()
	var got := claim_up_to(0, 6)
	print("  territory: %d sectors claimed" % got)
	record("territory", b, 2.0)

func loop_colonies():
	setup()
	var co = g.colonies
	claim_up_to(0, 4)
	var b := snap()
	print("  colonies: found lock '%s'" % co.found_lock(0))
	var ok: bool = co.found(0, "commercial")
	for k in range(60):
		co.step(0, 10.0)
	print("  colonies: founded %s, pop %d" % [ok, int(co.colony(0).get("pop", 0))])
	record("colonies", b, 10.0)

func loop_trade():
	setup()
	var tr = g.trade
	var b := snap()
	for i in range(3):
		tr.buy_freighter()
	var opened := 0
	for si in range(3):
		chart(si, 1)
	print("  trade: freighters %d, ports %d, lock '%s'" % [tr.idle(), tr.ports().size(), tr.open_lock(0, int(tr.ports()[0].wi), int(tr.ports()[0].k)) if tr.ports().size() > 0 else "no ports"])
	for p in tr.ports():
		if opened == 0:
			var r: Dictionary = tr.open_route(0, int(p.wi), int(p.k))
			if not r.is_empty():
				tr.set_freighters(int(r.id), 3)
				opened += 1
	for k in range(600 * 10):
		tr.step(0.1)
	print("  trade: %d route(s)" % opened)
	record("trade", b, 10.0)

func loop_diplomacy():
	setup()
	var b := snap()
	var gifts := 0
	for f in ["rust", "concord"]:
		if g.factions.gift(f):
			gifts += 1
	var signed := 0
	for f in ["rust", "concord"]:
		for td in g.diplomacy.TREATIES:
			if g.diplomacy.sign_treaty(f, str(td.key)):
				signed += 1
	print("  diplomacy: %d gifts, %d treaties" % [gifts, signed])
	record("diplomacy", b, 2.0)

func loop_racing():
	setup()
	var RS = preload("res://src/racing/race_sim.gd")
	var b := snap()
	RS.buy_drone(g.S)
	var won := 0.0
	var tt := 0.0
	for race in range(3):
		if not RS.pay_fee(g.S):
			break
		var r = RS.new(7 + race)
		var n := 0
		while r.state in ["countdown", "race"] and n < 60 * 240:
			var ap: Array = r.autopilot()
			r.step(1.0 / 60.0, ap[0], ap[1], ap[2], false)
			n += 1
		tt += n / 60.0
		var prize: float = r.settle(g.S)
		if prize > 0.0:
			g.earn(prize)
			won += prize
		if r.state == "finished":
			g.goals.on_race(int(r.place))     # what race_view does at the flag
	print("  racing: 3 races, %s CR in prizes over %d min" % [g.fmt(won), int(tt / 60.0)])
	record("racing", b, maxf(1.0, tt / 60.0))

func loop_exploration():
	setup()
	var b := snap()
	var found := 0
	for wi in [0, 1, 2]:
		for p in g.discoveries.open(wi):
			g.discoveries.claim(wi, p)
			found += 1
	var surveyed := 0
	for si in range(g.db.systems.size()):
		if surveyed < 2 and g.galaxy.survey_lock(si) == "" and g.galaxy.survey(si):
			surveyed += 1
	for k in range(600):
		g.galaxy.step_probes(1.0)
	print("  exploration: %d discoveries, %d surveys" % [found, surveyed])
	record("exploration", b, 6.0)

func loop_research():
	t.fresh()
	g.S.credits = 2.0e6
	g.S.rp = 1.0e6
	for i in range(g.db.res_count):
		g.S.stock[i] = 400 if i < 32 else 120
	g.goals.state()
	var b := snap()
	var n := 0
	for tk in g.db.data.TECH:
		if g.progress.research(str(tk.key)):
			n += 1
	g.S.rp = float(g.S.rp)
	print("  research: %d techs" % n)
	record("research", b, 5.0)

# ------------------------------------------------------------------ report

const KEYS := ["credits", "xp", "rp", "bp", "raw", "made", "rep_vharr", "rep_rust", "rep_concord", "fgoods", "milestones"]

func report():
	print("")
	var head := "  %-12s" % "loop"
	for k in KEYS:
		head += "%11s" % k
	print(head)
	for loop in rows:
		var line := "  %-12s" % loop
		for k in KEYS:
			var v := float(rows[loop].get(k, 0.0))
			line += "%11s" % ("." if v == 0.0 else g.fmt(v))
		print(line)
	print("")
	print("== flags")
	for loop in rows:
		var d: Dictionary = rows[loop]
		var gains: Array = []
		for k in d:
			if float(d[k]) > 0.0:
				gains.append(k)
		if not d.has("xp") or float(d.xp) <= 0.0:
			print("  %-12s gives no corp XP: it does not feed progression" % loop)
		if gains == ["credits"] or gains == ["credits", "xp"] or gains == ["xp", "credits"]:
			print("  %-12s pays only credits and XP: no goods, standing or research come out of it" % loop)
		if gains.is_empty():
			print("  %-12s gains nothing measurable" % loop)
	var cpm := {}
	for loop in rows:
		cpm[loop] = float(rows[loop].get("credits", 0.0)) / maxf(0.1, float(mins[loop]))
	print("  credits per minute by loop: %s" % str(cpm))
	# v0.26 targets (payscale.gd): the probe's state is mid-game, so a loop
	# should pay about the rank-2 rate; flag loops far off it either way
	var mid: float = g.pay.rate(2)
	for loop in cpm:
		var c := float(cpm[loop])
		if c > 1.4 * mid:
			print("  %-12s pays %d CR/min, over 1.4x the mid-game rate (%d)" % [loop, int(c), int(mid)])
		elif c > 0.0 and c < 0.25 * mid:
			print("  %-12s pays %d CR/min, under a quarter of the mid-game rate (%d): it needs its other rewards" % [loop, int(c), int(mid)])
