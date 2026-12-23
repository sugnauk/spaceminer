extends SceneTree
## Dev tool: a fight in the pit of the Last Call (stations/pit_fight.gd), or a
## break-in planned there, from the inside. Run under xvfb-run:
##   godot --path godot --fixed-fps 30 -s res://tools/pit_shot.gd -- /tmp/out pit:<fighter 0-7>[:won|lost|dark] ... heist:<bank|home|works>[:open] ...
## Saves out/pit_0.png and so on.

var game: Node
var out := "/tmp/pit"
var list: Array = []
var at := -1
var wait := 90
var frame := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	list = Array(a.slice(1))
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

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
	g.scenes._unmount()
	g.ground.ensure_mode()
	ResourceLoader.load_threaded_request(str(g.scenes.modes["pit" if s[0] == "pit" else "afterhours"].scene))
	if s[0] == "pit":
		var i := int(s[1])
		g.pit.st().beaten = i
		var m := {"type": "pit", "foe": "bandit", "tier": g.pit.TIER[i], "seed": 41 + i, "illegal": false, "name": "The pit", "site": "The Last Call", "wi": 0, "reward": 0}
		g.scenes._mount("pit", {"mission": m, "fighter": i, "stake": g.pit.stake_of(i, 1), "purse": g.pit.purse(i)})
	else:
		var m: Dictionary = g.heists.make(0, s[1], 5)
		m.plan = "roof"
		m.crew = ["wire", "box"]
		g.ground.st().active = m
		g.scenes._mount("afterhours", {"mission": m, "way": "roof", "site_key": m.site_key})

func stage(s: PackedStringArray):
	var n = game.scenes.mode_node
	var how := s[2] if s.size() > 2 else ""
	if s[0] == "pit":
		if how == "call":
			return
		if how == "":
			n.bout_t = 99.0
			n.player.p = n.clear_spot(n.mid + Vector2(-50, 74))
		for e in n.enemies:
			e.hp = float(e.max_hp) * 0.6
		match how:
			"dark":
				n.bout = "fight"
				n.hurt_enemy(n.rivals[0], 1.0, n.player.p)
			"won":
				n.bout = "fight"
				for e in n.rivals:
					n.hurt_enemy(e, 1.0e6, n.player.p)
			"lost":
				n.bout = "fight"
				n.die()
	else:
		n.player.p = n.clear_spot(n.prize_p + Vector2(34, 60))
		n.cam = n.player.p
		for e in n.enemies:
			if e.p.distance_to(n.player.p) < 260.0:
				e.p = Vector2(-900, -900)
		if how == "open":
			n._finish(n.goals[0])

func _process(_dt: float) -> bool:
	frame += 1
	if frame < wait:
		return false
	if at < 0:
		at = 0
		start(list[0].split(":"))
		frame = 0
		wait = 40
		return false
	if wait == 40:
		stage(list[at].split(":"))
		wait = 41
		frame = 0 if not "call" in list[at] else 38
		return false
	root.get_texture().get_image().save_png("%s/%s.png" % [out, list[at].replace(":", "_")])
	at += 1
	if at >= list.size():
		quit()
		return true
	start(list[at].split(":"))
	frame = 0
	wait = 40
	return false
