extends SceneTree
## Dev tool: stills of the crime side (careers/blackmarket.gd, flight/watch.gd).
##   xvfb-run -a godot --path godot -s res://tools/crime_shot.gd -- out_dir what [what ...]
## what: page (Black Market Contracts), stash (a drug crew's store with a huge
## stash), depot (a company storeroom), ring (at the satellite ring), cutter (a
## customs cutter and its scan range at a gate, a load aboard)

const SiteRob := preload("res://src/stations/site_rob.gd")
var game: Node
var frame := 0
var at := 0
var out := "/tmp/crime"
var what: Array = []

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	what = a.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _setup(k: String):
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	if g.scenes.in_mode():
		g.scenes._unmount()
	g.ui.menu = false
	g.ui.close()
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	g.S.bmarket = {"done": 3, "open": true}
	g.ground.st().done = 5
	var wi: int = g.universe.station_planet(0)
	match k:
		"page":
			g.ui.open("c_backroom")
		"stash", "depot":
			var r := RandomNumberGenerator.new()
			r.seed = 5
			var m: Dictionary = g.bmarket.offer(r, "crew_store" if k == "stash" else "depot")
			m.stash = {"illicit:starsalt": 340, "illicit:burnrush": 160} if k == "stash" else {"goods:meds": 60, "goods:cores": 24}
			m.seed = 4242
			for x in ["mtwist", "dil"]:
				m.erase(x)
			g.ground.st().active = m
			g.ground.board()
		"ring":
			g.S.current = wi
			g.S.player = g.watch.sats(wi)[2] + Vector2(-90, 60)
			g.zoom = 1.0
		"cutter":
			for gt in g.gates.of_system(0):
				if g.watch.guarded(gt):
					g.S.current = int(gt.wi)
					g.contraband.st().hold = {"starsalt": 30}
					g.S.player = g.watch.cutter(gt, g.watch.clock() + 1.0).p + Vector2(430, 240)
					break

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		_setup(what[at])
	if what[at] == "cutter" and frame > 60 and frame < 169 or frame == 167 and what[at] == "cutter":
		for q in g.watch.cutters(int(g.S.current)):
			if g.S.player.distance_to(q.p) < 3500.0:
				g.S.player = q.p + Vector2(460, 200)
				g.S.velocity = Vector2.ZERO
				g.contraband.scan_t = -1.0
	if frame > 60 and str(what[at]) in ["stash", "depot"] and g.scenes.mode_node != null:
		var room = g.scenes.mode_node
		for e in room.enemies:
			e.dead = true
		var c: Array = room.cargo.filter(func(x): return x.has("stash"))
		if frame == 100 and not c.is_empty():
			room.player.p = c[0].p + Vector2(26, 26)
			room.cam = room.player.p
	if frame == 170:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, what[at]])
		at += 1
		if at >= what.size():
			return true
		frame = 39
	return false
