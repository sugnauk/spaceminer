extends SceneTree
## Dev tool: Broadside against itself, many times, and what came of it.
##   godot --headless --path godot -s res://tools/broadside_sim.gd -- [games] [level] [level] [seed]
## Prints how often each side wins, how long matches are, raises and folds, and
## how every ship's fleets do and how often its move is made.

const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const AI := preload("res://src/broadside/ai.gd")

func _initialize():
	var a := OS.get_cmdline_user_args()
	var games := int(a[0]) if a.size() > 0 else 100
	var lv: Array = [a[1] if a.size() > 1 else "veteran", a[2] if a.size() > 2 else (a[1] if a.size() > 1 else "veteran")]
	var sd := int(a[3]) if a.size() > 3 else 1
	var ai := [AI.new(), AI.new()]
	var n := {"wins": [0, 0], "draws": 0, "rounds": 0, "raises": [0, 0], "folds": [0, 0], "thrown": [0, 0]}
	var by := {}                     # ship -> [matches, won, moves made]
	for id in Ships.ids():
		by[id] = [0, 0, 0]
	var usec := 0
	var worst := 0
	var steps := 0
	for i in range(games):
		var m := Rules.new()
		m.start(sd * 100000 + i)
		for k in range(2):
			ai[k].rng.seed = sd * 7919 + i * 2 + k
		while not m.over:
			var p := m.turn
			var t := Time.get_ticks_usec()
			ai[p].think(m.view(p), lv[p])
			while not ai[p].step(1000000):
				pass
			t = Time.get_ticks_usec() - t
			usec += t
			steps += 1
			worst = maxi(worst, t)
			if not m.play(ai[p].best):
				print("ILLEGAL ", m.phase, ai[p].best)
				quit(1)
				return
			for e in m.told:
				match str(e[0]):
					"raise": n.raises[p] += 1
					"fold": n.folds[p] += 1
					"change": n.thrown[p] += e[2].size()
					"move": by[e[4]][2] += 1
		var w := m.winner()
		n.rounds += m.round_
		if w < 0: n.draws += 1
		else: n.wins[w] += 1
		for p in range(2):
			for s in m.fleets[p]:
				by[s.id][0] += 1
				by[s.id][1] += 1 if w == p else 0
	print("%s against %s: %s" % [lv[0], lv[1], n])
	print("rounds a match %.2f, thinking %.1f ms on average, %.0f at worst" % [float(n.rounds) / games, usec / 1000.0 / steps, worst / 1000.0])
	for id in by:
		print("%-20s fleets win %3.0f%%, moves %.2f a match" % [id, 100.0 * by[id][1] / maxf(by[id][0], 1), float(by[id][2]) / maxf(by[id][0], 1)])
	quit()
