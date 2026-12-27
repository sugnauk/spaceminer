extends "res://tools/ladder_shot.gd"
## Dev tool: stills of the drug labs (stations/drug_lab.gd). Run under xvfb-run:
##   godot --path godot --fixed-fps 30 -s res://tools/lab_shot.gd -- /tmp/out name:<tunnels|farm|kitchen|works>:<x>,<y>[:door|burn] ...
## x and y are tiles. door: the bosses' door open, and they haven't seen you.
## CLEAN=1 leaves the screen's own things out, FAR=0.6 zooms out.

func contract(s: PackedStringArray) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 8
	return game.bmarket.offer(r, "hit_lab", true, {"lab": s[1]})

func stage(s: PackedStringArray):
	super(PackedStringArray([s[0], s[1], "", s[2]]))
	var n = game.scenes.mode_node
	var how := s[3] if s.size() > 3 else ""
	if OS.get_environment("FAR") != "":          # further off than you ever stand: a whole room
		n.overview = float(OS.get_environment("FAR"))
		n.overview_at = n.player.p
	for e in n.enemies:
		e.notice = 0.0
	if how != "":
		n.life.blind = true
		for k in ["key", "door"]:
			for q in n.goals:
				if str(q.k) == k and not q.done:
					n._finish(q)
	if how == "burn":
		n.enemies.clear()
		for q in n.goals:
			if str(q.k) == "burn" and not q.done:
				n._finish(q)
		for f in n.fires:                        # half a minute on: they are all at full height
			f.t0 -= 30.0
