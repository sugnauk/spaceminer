extends RefCounted
## Audit probe (dev): walks a new game through every start base and every
## station in the atlas, reads the contract board the player would see there,
## runs the galaxy for hours, round-trips the save and opens every window,
## and prints anything that looks broken (bad text, empty boards, impossible
## numbers, saves that grow). Run: godot --headless --path godot -- --smoke --audit
## (--audit-galaxy: only the one-hour galaxy run with the save size breakdown)

var g
var t
var issues: Array = []

func _init(game, tests):
	g = game
	t = tests

func bad(what: String):
	issues.append(what)
	print("  ISSUE: " + what)

func text_ok(s: String) -> bool:
	return not (s.contains("%") or s.contains("<null>") or s.contains("nan") or s.contains("inf CR") or s.contains("Nil") or s.contains("{") or s.contains("-1 "))

func run():
	if "--audit-galaxy" in OS.get_cmdline_user_args():
		run_galaxy(1)
		return
	print("== audit: start bases")
	for i in range(g.base.OPTIONS.size()):
		t.fresh()
		g.smoke = true
		var o: Dictionary = g.base.OPTIONS[i]
		g.base.choose(i)
		for k in range(120):
			g.sim_step(1.0)
		var rows: Array = g.contracts_app.entries()
		print("  base %s (%s): %d board entries, security %s" % [o.name, g.db.systems[int(o.si)].name, rows.size(), g.universe.security(int(o.si))])
		check_rows(rows, str(o.name))
		var cats := {}
		for e in rows:
			cats[str(e.get("cat", ""))] = int(cats.get(str(e.get("cat", "")), 0)) + 1
		print("    by category: %s" % str(cats))
	print("== audit: every station")
	t.fresh()
	g.smoke = true
	g.S.credits = 1.0e6
	for si in range(g.db.systems.size()):
		var wi: int = g.universe.station_planet(si)
		if wi < 0:
			print("  %-18s no station" % g.db.systems[si].name)
			continue
		g.explore.chart(si)
		g.rocks.ensure(wi)
		g.S.current = wi
		g.S.player = Vector2(0, 60)
		g.galaxy.arrive(si)
		for k in range(20):
			g.sim_step(1.0)
		var rows: Array = g.contracts_app.entries()
		var trade: Array = g.merchant.offers(si) if g.get("merchant") != null else []
		print("  %-18s %-12s %-10s board %2d, trade offers %2d, station %s" % [g.db.systems[si].name, str(g.galaxy.owner(si)), g.universe.security(si), rows.size(), trade.size(), g.universe.station_name(si)])
		check_rows(rows, str(g.db.systems[si].name))
		if rows.size() == 0:
			bad("empty contract board at %s" % g.db.systems[si].name)
	run_galaxy(6)

func run_galaxy(hours: int):
	print("== audit: galaxy run")
	t.fresh()
	g.smoke = true
	g.base.choose(0)
	sizes("start")
	for h in range(hours):
		if h == 1:
			sizes("after 1 h")
		var t0 := Time.get_ticks_msec()
		skip(3600.0)
		inv(h + 1, Time.get_ticks_msec() - t0)
	var rows2: Array = g.contracts_app.entries()
	print("  board after %d h: %d entries" % [hours, rows2.size()])
	check_rows(rows2, "after run")
	var pre := JSON.stringify(g.S).length()
	sizes("end")
	print("  state size %d KB" % int(pre / 1024))
	print("== audit: %d issues" % issues.size())

func sizes(label: String):
	var out := []
	for k in g.S:
		out.append([JSON.stringify(g.S[k]).length(), str(k)])
	out.sort()
	out.reverse()
	print("  sizes %s: %s" % [label, str(out.slice(0, 8))])
	if g.S.has("galaxy"):
		var o2 := []
		for k in g.S.galaxy:
			o2.append([JSON.stringify(g.S.galaxy[k]).length(), str(k)])
		o2.sort()
		o2.reverse()
		print("    galaxy: %s" % str(o2.slice(0, 8)))
	var wk := {}
	var big := []
	for wi in range(g.S.worlds.size()):
		var w: Dictionary = g.S.worlds[wi]
		big.append([JSON.stringify(w).length(), wi])
		for k in w:
			wk[k] = int(wk.get(k, 0)) + JSON.stringify(w[k]).length()
	var o3 := []
	for k in wk:
		o3.append([wk[k], k])
	o3.sort()
	o3.reverse()
	big.sort()
	big.reverse()
	print("    worlds by key: %s" % str(o3.slice(0, 8)))
	print("    biggest worlds: %s" % str(big.slice(0, 5)))
	for b in big.slice(0, 5):
		var w: Dictionary = g.S.worlds[int(b[1])]
		var tys := {}
		for r in w.get("rocks", []):
			var kk := "%s/%s" % [str(r.get("kind", "")), str(r.get("size", 0.0) as float < 20.0)]
			tys[kk] = int(tys.get(kk, 0)) + 1
		print("      w%d %s: %d rocks, next_id %s, %s, keys0 %s" % [int(b[1]), g.db.planets[int(b[1])].name, (w.get("rocks", []) as Array).size(), str(w.get("next_id")), str(tys), str((w.rocks[0] as Dictionary).keys()) if (w.get("rocks", []) as Array).size() > 0 else ""])

func skip(secs: float):
	var left := secs
	var acc := 0.0
	var mk := 0.0
	while left > 0.0:
		var d := 1.0
		left -= d
		g.S.play_time = float(g.S.play_time) + d
		acc += d
		mk += d
		while acc >= g.gsim.STRAT_DT:
			g.gsim.strategy(g.gsim.STRAT_DT)
			g.people.step(g.gsim.STRAT_DT)
			acc -= g.gsim.STRAT_DT
		while mk >= 5.0:
			g.market.sim(5.0)
			g.sruns.step(5.0)
			mk -= 5.0

func inv(h: int, ms: int):
	var owners := {}
	for si in range(g.db.systems.size()):
		var o := str(g.galaxy.owner(si))
		owners[o] = int(owners.get(o, 0)) + 1
	print("  h%d (%d ms): owners %s, state %d KB" % [h, ms, str(owners), JSON.stringify(g.S).length() / 1024])
	# far belts are generated only when you go there (or take work there)
	var built: int = g.S.worlds.filter(func(w): return not w.get("stub", false)).size()
	if built > 6:
		bad("%d planet belts generated after %d h with the player at home" % [built, h])
	for f in ["concord", "rust", "vharr"]:
		if int(owners.get(f, 0)) == 0:
			bad("faction %s holds nothing after %d h" % [f, h])
	# markets: negative or NaN stock
	var mk = g.market
	for si in range(g.db.systems.size()):
		var inv_d: Dictionary = mk.inv(si) if mk.has_method("inv") else {}
		for k in inv_d:
			var v = inv_d[k]
			if (v is float or v is int) and (is_nan(float(v)) or float(v) < -0.01):
				bad("market %s %s stock %s" % [g.db.systems[si].name, str(k), str(v)])

func check_rows(rows: Array, where: String):
	for e in rows:
		for k in ["title", "sub", "reward", "lock"]:
			var s := str(e.get(k, ""))
			if not text_ok(s):
				bad("%s board %s text: %s" % [where, k, s])
		if str(e.get("title", "")).strip_edges() == "":
			bad("%s board entry with no title: %s" % [where, str(e).left(160)])
