extends SceneTree
## Dev tool: stills of Gravelock (stations/prison.gd, prison_shafts.gd,
## planets/prison_run.gd). Run under xvfb-run with --fixed-fps 20:
##   godot --path godot -s res://tools/prison_shot.gd -- out_dir [prison|shafts|ice] spot...
## A spot is name:x:y[:key=value...], x and y in the scene's own tiles (ORIGIN
## for the prison). Keys: phase (0-4), zoom (the whole map at this scale),
## wait (frames), carry, alarm, hud, plan (0-3), cut (in the crawler, theirs behind).

var game: Node
var frame := 0
var a: PackedStringArray
var at := 0
var since := 0
var sc = null

func _initialize():
	a = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame < 10 or g.scenes.busy():
		return false
	var want: String = {"prison": "prison", "shafts": "prison_shafts", "ice": "surface"}[a[1]]
	if sc == null:
		if g.scenes.mode == want:
			sc = g.scenes.mode_node
		elif g.scenes.mode == "prison":
			g.law.breakout_started()
			if want == "prison_shafts":
				g.scenes.switch("prison_shafts", {})
			else:
				g.law.run_outside()
		elif g.scenes.in_mode():
			g.scenes.exit({})
		else:
			g.ui.menu = false
			if g.ui.get("front") != null:
				g.ui.front.visible = false
			g.S = g.new_state(true)
			g.rebuild_all()
			g.law.set_wanted(0, 3)
			g.law.imprison()
			g.law.enter_cells()
		return false
	var s := a[2 + at].split(":")
	var o := {}
	for k in range(3, s.size()):
		o[s[k].get_slice("=", 0)] = s[k].get_slice("=", 1)
	since += 1
	if since == 1:
		if g.get("law_card") != null:
			g.law_card.clear()
		sc.hud.visible = o.has("hud")
		if o.has("phase"):
			sc.phase = -1
			sc._new_phase(int(o.phase))
			sc._shut_cells(int(o.phase) == 4)
			sc.relight()
		if o.has("cut"):
			sc.mech.p = Vector2(float(s[1]), float(s[2])) * 24.0
			sc.mech.board()
			sc.mech.speed = 200.0
			for i in range(sc.street.job.cars.size()):
				sc.street.job.cars[i].p = sc.mech.p + Vector2(-110.0 - 70.0 * i, 36.0 - 80.0 * i)
				sc.street.job.cars[i].wait = 0.0
		if o.has("carry"):
			sc.carry = o.carry
		if o.has("plan"):               # the way out: 1 somebody wants a word, 2 on it, 3 with the code
			var pr: Dictionary = g.law.st().prison
			pr.full = 840.0
			pr.left = 830.0
			pr.plan = mini(2, int(o.plan)) if o.plan != "0" else 0
			if o.plan == "3":
				pr.code = "4417"
			if o.plan == "0":
				sc.tip_t = 999.0
			elif o.plan == "2":
				sc._start_plan()
		if o.has("alarm"):
			sc.raise_alarm()
		if want == "surface":
			sc.zoom = float(o.get("zoom", sc.zoom))
		else:
			sc.overview = float(o.get("zoom", 0.0))
		var p := Vector2(float(s[1]), float(s[2]))
		if p != Vector2.ZERO:
			sc.player.p = sc.spot(p.x, p.y) if want == "prison" else p * 24.0
		sc.cam = sc.player.p
	if since < int(o.get("wait", 32)):
		return false
	root.get_texture().get_image().save_png("%s/%s.png" % [a[0], s[0]])
	print("shot ", s[0])
	at += 1
	since = 0
	if at >= a.size() - 2:
		OS.kill(OS.get_process_id())
	return false
