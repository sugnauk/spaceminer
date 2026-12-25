extends SceneTree
## Dev tool: Broadside against itself, many times, and what came of it.
##   godot --headless --path godot -s res://tools/broadside_sim.gd -- [games] [level] [level] [deck] [seed] [out.json]
## NOPICK=1: ships are dealt, not picked. ND=1: the second side never discards. BLIND=1: the second side picks blindly.
## Prints how often the first player wins, how long matches are, what is thrown
## away, how every ability does, and with out.json a file of the raw numbers.

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const AI := preload("res://src/broadside/ai.gd")

func _initialize():
	var a := OS.get_cmdline_user_args()
	var games := int(a[0]) if a.size() > 0 else 100
	var lv: Array = [a[1] if a.size() > 1 else "regular", a[2] if a.size() > 2 else (a[1] if a.size() > 1 else "regular")]
	var deck: String = a[3] if a.size() > 3 else "galactic"
	var sd := int(a[4]) if a.size() > 4 else 1
	Ships.load_data(JSON.parse_string(FileAccess.get_file_as_string("res://content.json")))
	var ai := [AI.new(), AI.new()]
	ai[1].nodump = OS.get_environment("ND") != ""
	var n := {"games": 0, "first": 0, "wins": [0, 0], "draws": 0, "ties": 0, "turns": 0, "bin": 0, "fired": 0, "sunk": 0, "ko": 0, "stuck": 0, "asked": 0, "combos": 0, "drops": 0, "dumps": 0, "swaps": 0, "passes": 0, "last": 0, "margin1": 0, "four": 0, "more": [0, 0], "low": [0, 0]}
	var ab := {}                     # ability#n -> [battles, points, final power, in a winning fleet]
	var ids := {}
	var usec := [0, 0]
	var decs := [0, 0]
	var worst := 0
	for i in range(games):
		var m = Rules.new()
		m.start(sd * 100000 + i, deck, {"pick": OS.get_environment("NOPICK") == ""})
		for k in range(2):
			ai[k].rng.seed = sd * 7919 + i * 2 + k
		var last := 0
		var bad := false
		var combo4 := false
		while not m.over:
			var p: int = m.turn
			if not m.picking() and m.opening == 0:
				n.asked += 1
				n.stuck += 1 if m.plays(p).is_empty() else 0
			var t := Time.get_ticks_usec()
			ai[p].think(m.view(p), lv[p])
			if p == 1 and m.picking() and OS.get_environment("BLIND") != "":
				ai[p].best = m.moves()[ai[p].rng.randi() % m.moves().size()]
			while not ai[p].step(50000):
				pass
			t = Time.get_ticks_usec() - t
			usec[p] += t
			decs[p] += 1
			worst = maxi(worst, t)
			last = p
			combo4 = combo4 or (ai[p].best.k == "play" and ai[p].best.cards.size() == 4)
			if not m.play(ai[p].best):
				print("ILLEGAL ", ai[p].best)
				bad = true
				break
		if bad:
			continue
		if m.all_cards().size() != 52:
			print("LOST CARDS")
		var r: Dictionary = m.result()
		n.games += 1
		n.turns += m.tally.turns
		n.bin += m.bin[0].size() + m.bin[1].size()
		n.ko += 1 if maxi(m.sunk(0), m.sunk(1)) * 2 > m.fleets[0].size() else 0
		for k in range(2):
			n.fired += m.tally.fired[k]
			n.sunk += m.tally.sunk[k]
			n.combos += m.tally.combos[k]
			n.drops += m.tally.gone[k]
			n.swaps += m.tally.swaps[k]
			n.passes += m.tally.passes[k]
			n.dumps += m.tally.dumps[k]
		if combo4: n.four += 1
		if r.tie: n.ties += 1
		if r.winner < 0:
			n.draws += 1
		else:
			n.wins[r.winner] += 1
			if r.winner == m.first: n.first += 1
			if r.winner == last: n.last += 1
			var c0: int = m.tally.cards[r.winner]
			var c1: int = m.tally.cards[1 - r.winner]
			if c0 != c1: n.more[0 if c0 > c1 else 1] += 1
		if absi(r.score[0] - r.score[1]) <= 1: n.margin1 += 1
		var ld: Array = m.leads()
		for k in range(ld.size()):
			for p in range(2):
				var s = m.fleets[p][k]
				var won := 0.5 if ld[k] == 0.0 else (1.0 if (ld[k] > 0.0) == (p == 0) else 0.0)
				var key := "%s#%d" % [s.ab, s.n]
				for q in [[ab, key], [ids, s.id]]:
					var e: Array = q[0].get(q[1], [0, 0.0, 0, 0])
					e[0] += 1
					e[1] += won
					e[2] += s.power()
					e[3] += 1 if r.winner == p else 0
					q[0][q[1]] = e
	var g := maxf(n.games, 1)
	print("%d matches, %s v %s, deck %s" % [n.games, lv[0], lv[1], deck])
	print("wins %d : %d, draws %d, decided on power %d" % [n.wins[0], n.wins[1], n.draws, n.ties])
	print("first player wins %.1f%%, who plays last wins %.1f%%" % [100.0 * n.first / maxf(g - n.draws, 1), 100.0 * n.last / maxf(g - n.draws, 1)])
	print("turns %.1f, thrown away %.1f, broadsides %.2f, ships sunk %.2f, combos %.2f, discards %.2f of %.1f cards, swaps %.2f, passes %.2f, four of a kind in %.1f%%" % [n.turns / g, n.bin / g, n.fired / g, n.sunk / g, n.combos / g, n.dumps / g, n.drops / g, n.swaps / g, n.passes / g, 100.0 * n.four / g])
	print("third ship sunk %.0f%%, nothing fits %.1f%% of turns, within one battle %.0f%%, more cards wins %d : %d" % [100.0 * n.ko / g, 100.0 * n.stuck / maxf(n.asked, 1), 100.0 * n.margin1 / g, n.more[0], n.more[1]])
	print("ms a decision %.1f / %.1f, longest %.0f" % [usec[0] / 1000.0 / maxf(decs[0], 1), usec[1] / 1000.0 / maxf(decs[1], 1), worst / 1000.0])
	var keys := ab.keys()
	keys.sort_custom(func(x, y): return ab[x][1] / ab[x][0] > ab[y][1] / ab[y][0])
	for k in keys:
		print("  %-13s battles %5d  won %.1f%%  power %.1f  fleet wins %.1f%%" % [k, ab[k][0], 100.0 * ab[k][1] / ab[k][0], float(ab[k][2]) / ab[k][0], 100.0 * ab[k][3] / ab[k][0]])
	if a.size() > 5:
		FileAccess.open(a[5], FileAccess.WRITE).store_string(JSON.stringify({"n": n, "ab": ab, "ids": ids}))
	quit()
