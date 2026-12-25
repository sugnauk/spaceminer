extends SceneTree
## Dev tool: the escape pod (flight/escape_pod.gd) in the game.
##   xvfb-run godot --path godot -s res://tools/pod_shot.gd -- out_dir SHOT ...
## SHOT: "away" (thrown clear), "rescue" (on the tractor beam), "pirate" (one
## after you), "ask" (the ransom), "wreck" (back for your gear), "lost" (the loss
## screen).

var game
var out := "/tmp"
var jobs: Array = []
var frame := 0
var at := -1
var since := 0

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
	g.ui.modal.hide()
	g.comms.clear()
	g.guided.st().step = "done"
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == "nomad":
			g.S.hull_id = i
			if not g.S.hull_owned.has(i): g.S.hull_owned.append(i)
	g.rebuild_all()
	g.loadout.boxes().clear()
	g.world()["warships"] = []
	g.S.relaunch = 0.0
	g.loss_screen.next = {}
	g.S.player = Vector2(-2600, 2200)
	g.S.velocity = Vector2.ZERO
	g.S.credits = 60000.0
	g.epod.testing = true
	g.pilot.die("rust")

func stage(job: String):
	var g = game
	var ep = g.epod
	ep.pod.p = Vector2(-2600, 2200) + Vector2(260, 120)
	ep.pod.t = 0.5
	ep.pod.call = -1.0
	ep.pod.ship = {}
	match job:
		"rescue":
			ep.pod.t = 6.0
			ep.pod.call = 1.0
			ep.pod.ship = {"kind": "rescue", "name": "The rescue tug", "model": ep.TUG, "p": ep.pod.p + Vector2(320, -160), "left": 9.0, "a": PI, "i": -1}
		"pirate", "ask":
			var s: Dictionary = g.combat.spawn_pirate(int(g.S.current), "fighter", ep.pod.p + Vector2(420, 120))
			ep.pod.foe = {"s": s, "kind": "grab"}
			ep.pod.t = 3.0
			ep.pod.v = Vector2(-90, 30)
			if job == "ask":
				ep._caught()
		"wreck", "lost":
			ep._end("rescue")
			g.S.relaunch = 0.0
			if job == "wreck":
				g.loss_screen.next = {}
				g.S.player = Vector2(-2600, 2200) + Vector2(170, 90)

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
	g.zoom = 1.5
	g.zoom_target = 1.5
	if g.get("rewards") != null and g.rewards.card != null and g.rewards.card.visible: g.rewards.close_card()
	var wait: int = {"lost": 170, "wreck": 70, "rescue": 47, "pirate": 47}.get(str(jobs[at]), 50) if at >= 0 else 0
	if at >= 0 and since == 40: stage(jobs[at])
	if at >= 0 and since == wait:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, jobs[at]])
	if at < 0 or since > wait:
		at += 1
		since = 0
		if at >= jobs.size():
			quit()
			return false
		begin(jobs[at])
	return false
