extends RefCounted
## Balance probe (dev): prints the numbers the balance pass tunes against.
## Run: godot --headless --path godot -- --smoke --balance [--income]

var g
var t

func _init(game, tests):
	g = game
	t = tests

func run():
	if "--income" in OS.get_cmdline_user_args():
		income()
	colonies()
	raids()
	incursion()
	milestones()

## Earnings in the opening hour of real autoplay.
func income():
	t.fresh()
	print("== income (autoplay, planet 1)")
	var marks := [300.0, 600.0, 1200.0, 1800.0, 2700.0, 3600.0]
	var mi := 0
	var dt := 1.0 / 20.0
	var tt := 0.0
	g.settings.assist = true
	var buy_t := 0.0
	while mi < marks.size():
		tt += dt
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
		buy_t += dt
		if buy_t >= 1.0:
			buy_t = 0.0
			for k in ["laser", "cargo", "engine", "tractor"]:
				if int(g.S.upgrades.get(k, 0)) < 8:
					g.buy_upgrade(k)
			g.buy_unit([0, 0, 1, 2, 0, 3][g.world().units.size() % 6])
		if tt >= marks[mi]:
			print("  t=%4d min  earned %s  credits %s  units %d" % [int(tt / 60.0), g.fmt(float(g.S.earned)), g.fmt(float(g.S.credits)), g.progress.units_total()])
			mi += 1

func colonies():
	print("== colonies")
	for wi in [0, 8, 19]:
		for tp in ["balanced", "commercial", "research"]:
			t.fresh()
			var co = g.colonies
			g.S.credits = 1e9
			for i in range(g.db.res_count):
				g.S.stock[i] = 100000
			var c: Dictionary = co.colony(wi)
			var cost: float = co.colony_cost(wi)
			c.stage = 1
			c.template = tp
			c.pop = 200.0
			c.jobs = []
			var line := "  %-6s %-10s cost %s" % [g.db.planets[wi].name, tp, g.fmt(cost)]
			var hub_at := -1.0
			var fuel0 := int(g.S.stock[39])
			for m in range(1, 241):
				for k in range(6):
					co.step(wi, 10.0)
				if hub_at < 0.0 and float(c.pop) >= co.HUB_POP:
					hub_at = m
				if m in [15, 30, 60, 120, 240]:
					line += "  | %dm pop %d tax %.1f/s" % [m, int(c.pop), co.tax_rate(wi)]
			var fuel_used := fuel0 - int(g.S.stock[39])
			line += "  | hub-ready %s min, fuel %d/4h, payback %.0f min" % [str(hub_at), fuel_used, cost / maxf(0.01, co.tax_rate(wi) * (1.0 - float(c.budget))) / 60.0]
			print(line)

func raids():
	print("== raids")
	var cb = g.combat
	for scen in [[3, 4], [6, 8], [10, 20], [15, 40]]:
		t.fresh()
		g.S.unlocked = scen[0]
		var extra: int = scen[1]
		var wi := 0
		while extra > 0 and wi < scen[0]:
			g.S.worlds[wi].stub = false
			var secs: Array = g.claims.sectors(wi)
			for k in range(secs.size()):
				if extra > 0 and str(secs[k].owner) == "":
					secs[k].owner = "you"
					extra -= 1
			wi += 1
		var esc: float = cb.escalation()
		var e: Dictionary = g.factions.econ("vharr")
		print("  unlocked %d, extra sectors %d: escalation %.2f, raid %s CR (vharr treasury %s), first raid in %ds" % [scen[0], scen[1], esc, g.fmt(cb.raid_size("vharr")), g.fmt(float(e.credits)), int(600.0 / (1.0 + esc * 0.15))])
	# a raid vs a home guard at Halo
	for setup in [[["fighter", "fighter", "gunship"], 6000.0], [["gunship", "gunship", "corvette", "fighter", "fighter"], 15000.0], [["destroyer", "frigate", "gunship", "gunship", "corvette"], 40000.0]]:
		t.fresh()
		var vp := 19
		g.S.worlds[vp].stub = false
		for k in setup[0]:
			cb.spawn(vp, "you", k, Vector2(0, 300))
		g.factions.econ("vharr").credits = 1e7
		var n: int = cb.launch(vp, "vharr", setup[1], cb.raid_origin(vp, "vharr"), true)
		var lost := 0.0
		var lost0 := int(g.S.stats.get("ships_lost", 0))
		var killed0 := int(g.S.stats.get("ships_destroyed", 0))
		var tt := 0.0
		while tt < 240.0 and cb.enemies_present(vp):
			cb.step_world(vp, 0.1, false)
			tt += 0.1
		var mine := 0
		for s in g.S.worlds[vp].warships:
			if str(s.fac) == "you":
				mine += 1
		print("  guard %s vs raid of %s CR (%d ships): %s after %ds, lost %d, killed %d" % [str(setup[0]), g.fmt(setup[1]), n, "held" if not cb.enemies_present(vp) else "overrun", int(tt), int(g.S.stats.get("ships_lost", 0)) - lost0, int(g.S.stats.get("ships_destroyed", 0)) - killed0])

func incursion():
	print("== incursion")
	var eg = g.endgame
	var m: float = 1.0 + eg.ARC_ESCALATION * 0.25
	print("  triggers at escalation %.1f; waves %s CR" % [eg.ARC_ESCALATION, str([g.fmt(25000.0 * m), g.fmt(50000.0 * m), g.fmt(100000.0 * m)])])

func milestones():
	print("== milestones")
	var eg = g.endgame
	for cat in eg.CATS:
		var parts: Array = []
		for m in eg.MILESTONES[cat]:
			parts.append("%s@%s:%s CR+%d RP" % [m[1], g.fmt(float(m[0])) if float(m[0]) >= 1000 else str(m[0]), g.fmt(float(m[2])), int(m[3])])
		print("  %-14s %s" % [cat, "  ".join(parts)])
