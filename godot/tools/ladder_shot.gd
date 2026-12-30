extends "res://tools/heist_shot.gd"
## Dev tool: stills of the two big jobs of careers/crew_work.gd. Run under xvfb-run:
##   godot --path godot --fixed-fps 30 -s res://tools/ladder_shot.gd -- /tmp/out name:<vault|burn>:<way>:<x>,<y>[:open|alarm|stop|robots] ...
## x and y are tiles. CLEAN=1 leaves the screen's own things out.

func start(s: PackedStringArray):
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "blackout"
	g.personal.st().guns = [{"key": "rifle", "r": 1}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	if g.scenes.in_mode():
		g.scenes._unmount()
	var m := contract(s)
	g.ground.st().active = m
	g.S.current = int(m.wi)
	g.ground.ensure_mode()
	ResourceLoader.load_threaded_request(str(g.scenes.modes[str(m.scene)].scene))
	g.scenes._mount(str(m.scene), {"mission": m})

## The job the stills are of.
func contract(s: PackedStringArray) -> Dictionary:
	var c := "cinder_hand" if s[1] == "vault" else "lantern"
	game.crewwork.st().step[c] = 3
	var m: Dictionary = game.crewwork.make(c, s[2])
	m.stash = {"illicit:starsalt": 260, "illicit:burnrush": 200, "illicit:driftmoss": 180}
	return m

func stage(s: PackedStringArray):
	var n = game.scenes.mode_node
	var q := s[3].split(",")
	n.player.p = Vector2(float(q[0]), float(q[1])) * 24.0
	n.cam = n.player.p
	if OS.get_environment("CLEAN") != "":
		for l in root.find_children("*", "CanvasLayer", true, false):
			l.visible = l.is_ancestor_of(n)
		for k in ["hud", "suit", "panel", "talk"]:
			var h = n.get(k)
			if h is CanvasItem or h is CanvasLayer:
				h.visible = false
	match s[4] if s.size() > 4 else "":
		"open":
			for x in n.goals.duplicate():
				if str(x.k) in ["cold", "gate"] and not x.done:
					n._finish(x)
		"stop":
			n._finish(n.lever())
		"alarm":
			n.raise_alarm()
