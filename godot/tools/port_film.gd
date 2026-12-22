extends SceneTree
## Dev tool: a film strip of a whole docking, launch or landing, run for real
## at 30 steps a second and photographed at the times you ask for.
##   xvfb-run -a godot --path godot -s res://tools/port_film.gd -- out what hull 1.0,2.5,4 [site kind]
## what: dock, launch (station hangar), land, lift (planet), base_in, base_out
## (the base's roof), door (your bay's door from the deck). hull: a hull key, or - for the starter.
## Writes out_1.png, out_2.png ... one per time (seconds from the start).

const DT := 1.0 / 30.0
var game: Node
var frame := 0
var out := "/tmp/film"
var what := "dock"
var hull := "-"
var times: Array = []
var kind := "lz"
var node = null
var t := 0.0
var shot := 0
var wait := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	what = a[1]
	hull = a[2]
	for s in a[3].split(","):
		times.append(float(s))
	if a.size() > 4:
		kind = a[4]
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _start(g):
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.ui.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	if hull != "-":
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.hull(i).key) == hull:
				g.S.hull_owned.append(i)
				g.S.hull_id = i
	var ex = g.exchange
	match what:
		"dock", "launch", "door":
			var o := {"wi": int(g.S.current), "bay": 1, "label": "DEV HANGAR"}
			if what == "dock":
				o["arrive"] = true
				o["flown"] = true
			ex._swap(ex.HANGAR, o)
			node = ex.node
			if what == "launch":
				node.start_launch()
			elif what == "door":
				node.doors[1].request(true)
		"base_in", "base_out":
			ex._swap(ex.BASE, {"wi": g.base.base_wi(), "home": true, "label": "HOME BASE", "sub": "", "arrive": what == "base_in"})
			node = ex.node
			if what == "base_out":
				node.start_launch()
			else:
				node.arrive = 0.0
		"land", "lift":
			var key := ""
			for s in g.sites.all():
				if str(s.get("kind", "")) == kind:
					key = str(s.key)
					break
			g.landing.st().site = key
			g.landing.st().pad = g.landing.assign_pad(key)
			g.landing.st().body = str(g.landing.site(key).body)
			g.landing.resumed = true
			g.landing.fly_in = what == "land"
			g.sites.enter(key, int(g.landing.st().pad))
		"entry":
			var sk := ""
			for s in g.sites.all():
				if str(s.get("kind", "")) == kind:
					sk = str(s.key)
					break
			var bk := str(g.landing.site(sk).body)
			g.scenes.enter(g.landing.MODE, {"phase": "descent", "site": sk, "pad": 1, "body": bk, "airless": g.landing.airless(bk), "seen": true, "label": sk.to_upper()})

## One step of the scene, with nobody at the stick (bay control or the tower flies).
func _tick():
	var fl = node.get("pfly" if what in ["land", "lift"] else "fly")
	if fl is Control:
		fl.auto = true
	if what == "door":
		node.doors[1].want = true
		node.launch = -1.0
	node._process(DT)
	t += DT

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		_start(g)
		return false
	if frame < 41:
		return false
	if node == null:
		node = g.sites.scene() if what != "entry" else g.scenes.mode_node
		if node == null or frame < 60:
			node = null
			if frame > 400:
				quit(1)
			return false
		if what == "lift":
			node.start_pad_fly("out")
	if node.is_processing():
		node.set_process(false)
	if wait > 0:
		wait -= 1
		if wait == 0:
			root.get_texture().get_image().save_png("%s_%d.png" % [out, shot + 1])
			shot += 1
			if shot >= times.size():
				quit()
		return false
	while t < float(times[shot]) and is_instance_valid(node):
		if what == "door":
			node.set("launch", 0.0 if t < 0.05 else -1.0)
		_tick()
	wait = 4
	return false
