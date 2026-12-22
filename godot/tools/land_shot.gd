extends SceneTree
## Dev tool: screenshot a planet landing or lift-off at a stage, frozen there.
##   godot --path godot -s res://tools/land_shot.gd -- out.png [site kind] [stage] [t] [hull key]
## site kind: lz, outpost, city (its spaceport), wild... (the first such site).
## stage, flown in the surface scene itself (planets/pad_fly.gd): high, hover,
## settle (landing), rise, climb (lift-off), down (landed, no flight).
## hull key: fly this ship (an XL or X one comes down by shuttle).
## descent:<stage> renders the descent scene instead (entry, clouds,
## approach: the old stand-in site). Run under xvfb-run for a real renderer.

var game: Node
var frame := 0
var out := "/tmp/land.png"
var kind := "lz"
var stg := "hover"
var at := 1.0
var hull := ""
var sc = null

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: kind = args[1]
	if args.size() >= 3: stg = args[2]
	if args.size() >= 4: at = float(args[3])
	if args.size() >= 5: hull = args[4]
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.hull(i).key) == hull:
				g.S.hull_id = i
		g.rebuild_all()
		var key := ""
		for s in g.sites.all():
			if str(s.get("kind", "")) == kind:
				key = str(s.key)
				break
		print("site ", key)
		if stg.begins_with("descent:"):
			var bk := str(g.landing.site(key).body)
			g.scenes.enter(g.landing.MODE, {"phase": "descent", "site": key, "pad": 1, "body": bk, "airless": g.landing.airless(bk),
				"seen": true, "label": key.to_upper(), "dev_stage": stg.trim_prefix("descent:"), "dev_t": at})
			return false
		g.landing.st().site = key
		g.landing.st().pad = g.landing.assign_pad(key)
		g.landing.st().hull = int(g.S.hull_id)
		g.landing.st().shuttle = g.landing.needs_shuttle()
		g.landing.st().body = str(g.landing.site(key).body)
		g.landing.resumed = true
		g.landing.fly_in = stg in ["high", "hover", "settle"]
		g.sites.enter(key, int(g.landing.st().pad))
	if frame == 90 and not stg.begins_with("descent:"):
		sc = g.sites.scene()
		if sc != null and stg in ["rise", "climb"]:
			sc.start_pad_fly("out")
		if sc != null and sc.pfly != null:
			sc.pfly.dev_stage(stg, at, true)
	if frame == (420 if stg.begins_with("descent:") else 160):
		root.get_texture().get_image().save_png(out)
		quit()
	return false
