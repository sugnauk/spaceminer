extends SceneTree
## Dev tool: damage that spreads (flight/spread.gd), its card and the loss screen.
##   xvfb-run godot --path godot -s res://tools/spread_shot.gd -- out_dir SHOT ...
## SHOT is hull:what[:zoom]: "fire" (one room burning), "spread" (two, the reactor
## heating up), "crit" (the countdown), "dark" (reactor shut down), "aboard"
## (two fires on the deck, the card over it), "lost" (the loss screen) or "eject".

var game
var frame := 0
var out := "/tmp"
var jobs: Array = []
var at := -1
var since := 0
var zoom := 1.8

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	jobs = Array(a.slice(1))
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func begin(job: String):
	var g = game
	var q := job.split(":")
	zoom = float(q[2]) if q.size() > 2 else 1.8
	g.ui.modal.hide()
	g.comms.clear()
	g.guided.st().step = "done"
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == q[0]:
			g.S.hull_id = i
			if not g.S.hull_owned.has(i): g.S.hull_owned.append(i)
	g.rebuild_all()
	g.S.relaunch = 0.0
	g.S.player = Vector2(-2600, 2200)
	g.S.velocity = Vector2.ZERO
	g.S.fuel = 1e6
	g.S.credits = 60000.0
	g.S.facing = 0.0
	var dm = g.damage
	dm.repaired()
	dm.rng.seed = 12
	g.S.flag_hp = g.combat.flag_max() * 0.4
	for d in [Vector2(260, -160), Vector2(-60, 300), Vector2(-300, -120)]:
		dm.tear(0.05, g.S.player + d)
		dm.st().scar += 0.05
	for w in dm.wounds():
		w.f = 0.0
		w.t = 3.0
	var sp = dm.spread
	dm.wounds()[0].f = 1.0
	dm.wounds()[0].b = 14.0
	sp.plan()
	if q[1] != "fire":
		sp.light(sp.last())
		dm.st().blaze[0].b = sp.SPREAD_T
		sp.st().heat = 0.45
	match q[1]:
		"crit":
			g.S.flag_hp = 1.0
			sp.critical("rust", "hull")
		"dark":
			sp.act()
			sp.st().crit = 14.0
			sp.dark_t = 7.0
		"aboard":
			dm.st().blaze[0].b = 20.0
			sp.st().heat = 0.0
			g.aboard.enter({})
		"lost", "eject":
			g.gear.rack().append({"key": "shotgun", "r": 1})
			g.loadout.locker()["gold"] = 3
			var s = sp.slips
			g.S.play_time = 5000.0
			s.add("dock", 0.22, 22.0)
			g.S.play_time = 5110.0
			s.add("shield", 9.0)
			g.S.play_time = 5131.0
			s.add("fire", 74.0)
			s.add("reactor", 28.0)
			g.S.play_time = 5180.0
			sp.critical("rust", "fire")
			s.counting(20.0)
			g.S.play_time = 5205.0
			g.pilot.die("rust", q[1] == "eject")

func _process(_d) -> bool:
	frame += 1
	var g = game
	if frame < 20: return false
	if frame == 20:
		if g.ui.get("front") != null and g.ui.front != null: g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
	since += 1
	g.zoom = zoom
	g.zoom_target = zoom
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible: g.rewards.close_card()
	var film: bool = at >= 0 and str(jobs[at]).split(":")[1] in ["lost", "eject"]
	if at >= 0 and since == (150 if film else 45):
		root.get_texture().get_image().save_png("%s/%s.png" % [out, str(jobs[at]).replace(":", "_")])
	if at < 0 or since > (150 if film else 45):
		if g.aboard.active(): g.aboard.force_exit()
		at += 1
		since = 0
		if at >= jobs.size():
			quit()
			return false
		begin(jobs[at])
	return false
