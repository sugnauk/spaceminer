extends SceneTree
## Dev tool: screenshot a planet outpost with a drug lab and a full silo
## (base revamp stage 8, src/planets/outposts.gd). Run under xvfb-run:
##   godot --path godot -s res://tools/outpost_shot.gd -- out.png <plot|ui>
## plot: on foot on the claim by the lab; ui: the Outposts page with the
## silo-full warning.
var game: Node
var frame := 0
var out := "/tmp/outpost.png"
var mode := "plot"
var wi := -1

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	if args.size() >= 2:
		mode = args[1]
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
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		g.smuggling.st().trust[str(g.smuggling.contacts().keys()[0])] = 3
		for si in range(g.db.systems.size()):
			if g.universe.security(si) != "outer":
				continue
			var sy: Dictionary = g.db.systems[si]
			for w2 in range(int(sy.first), int(sy.first) + int(sy.count)):
				if w2 != g.db.capital_planet(si) and str(g.db.planets[w2].type) != "gas":
					wi = w2
					break
			if wi >= 0:
				break
		g.S.current = wi
		var op = g.outposts
		var k: String = op.dev_full(wi)
		# no uplink: the silo waits for you, full
		for c in op.cells_of(wi, "uplink"):
			op.remove(wi, int(c.id))
		for i in range(4):
			var sp: Array = op.free_spots(wi, "solar")
			if not sp.is_empty():
				op.place(wi, "solar", sp[-1].x, sp[-1].y)
		if op.cells_of(wi, "lab").is_empty():
			var lp: Array = op.free_spots(wi, "lab")
			if not lp.is_empty():
				op.place(wi, "lab", lp[lp.size() / 2].x, lp[lp.size() / 2].y)
		op.rev += 1
		op.silo(wi)[str(op.seams(wi)[0].res)] = op.silo_cap(wi) - 30
		op.silo(wi)["illicit:" + op.lab_product(wi)] = 30
		op.claim_of(wi).full_t = 140.0
		if mode == "plot":
			g.sites.enter(k, 0, {"spot": "plot"})
	if frame == 120 and mode == "ui":
		g.ui.open("outposts")
	if frame == 120 and mode == "plot":
		var SG := preload("res://src/planets/surface_gen.gd")
		var lab: Array = g.outposts.cells_of(wi, "lab")
		if not lab.is_empty():
			var r: Rect2i = SG.claim_cell_rect(int(lab[0].x), int(lab[0].y), g.outposts.size_of("lab"))
			var room = g.scenes.mode_node
			room.player.p = Vector2(r.get_center()) * SG.T + Vector2(0, 110)
	if frame == 260:
		root.get_texture().get_image().save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false
