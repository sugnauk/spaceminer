extends SceneTree
## Dev tool: stills of your own drug lab (stations/home_lab.gd). Run under xvfb-run:
##   godot --path godot --fixed-fps 30 -s res://tools/own_lab_shot.gd -- /tmp/out name[:what[:zoom[:x,y]]] ...
## what: hatch (the workshop, before), open (the workshop, after), start (grow
## racks only), full (all three lines, batches on), ready (batches finished),
## book (the lab book open). x,y: where you stand, in the room's tiles.

var game: Node
var out := "/tmp"
var todo: Array = []
var frame := 0
var node

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	todo = Array(a.slice(1))
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func stage(s: PackedStringArray):
	var g = game
	var what := s[1] if s.size() > 1 else "full"
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.play_time = 9000.0
	g.S.credits = 250000.0
	g.bmarket.st().open = true
	var lines: Array = [] if what == "hatch" else ["driftmoss"] if what in ["start", "open"] else g.ownlab.ORDER.duplicate()
	for k in lines:
		g.ownlab.buy(k)
		var age: float = {"driftmoss": 1100.0, "starsalt": 700.0, "burnrush": 300.0}[k]
		g.ownlab.st().lines[k] = {"n": g.ownlab.LINES[k].cap, "t": 9000.0 - (2000.0 if what == "ready" else age), "told": true}
	for m in ["biomass", "volatiles", "meds"]:
		g.cbay.items("base")["goods:" + m] = 40
	if what == "book":
		g.ownlab.st().lines.erase("burnrush")
		g.ownlab.st().lines["starsalt"].n = 0
	g.home.take_new()
	g.home.cells()
	var wi: int = g.base.base_wi()
	g.travel(wi)
	g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	node = g.exchange.node
	var p := Vector2(12.6, 9.6)
	if s.size() > 3:
		p = Vector2(float(s[3].get_slice(",", 0)), float(s[3].get_slice(",", 1)))
	node.player.p = node.lab.top + Vector2(-30, 14) if what in ["hatch", "open"] else node.lab.at(p.x, p.y)
	node.player.face = PI * 0.5
	node.cam = node.player.p
	if what == "book":
		node.open_modal(load("res://src/stations/home_lab.gd").Book.new(g, node))

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 40:
		if game.ui.get("front") != null and game.ui.front != null:
			game.ui.front.visible = false
		game.ui.menu = false
	if frame < 45:
		return false
	if todo.is_empty():
		quit()
		return false
	var s: PackedStringArray = str(todo[0]).split(":")
	var k := (frame - 45) % 130
	RenderingServer.render_loop_enabled = k < 2 or k > 100
	if k == 0:
		stage(s)
	node.ZOOM = 2.9 * (float(s[2]) if s.size() > 2 and s[2] != "" else 0.8)
	if s.size() > 4:
		node.cam = node.lab.at(float(s[4].get_slice(",", 0)), float(s[4].get_slice(",", 1)))
	if k == 129:
		root.get_texture().get_image().save_png(out + "/" + s[0] + ".png")
		print("saved ", s[0])
		todo.pop_front()
	return false
