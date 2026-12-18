extends SceneTree
## Dev tool: docks at the home exchange, opens the Security office kiosk with
## a sample record (fines in two systems) and saves a screenshot.
##   godot --path godot -s res://tools/kiosk_shot.gd -- out.png [record|standing|world]
## world: stand at the office's terminal with no kiosk open.

var game: Node
var frame := 0
var out := "/tmp/kiosk.png"
var tab := ""
var md = null

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		out = args[0]
	if args.size() >= 2:
		tab = args[1]
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 40:
		var g = game
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.credits = 42000.0
		g.travel(0)
		print("dock ", g.exchange.dock(), " busy ", g.exchange.busy())
	if frame >= 80 and frame < 2000 and md == null and not game.exchange.busy():
		if game.exchange.node == null or not game.exchange.node.has_method("open_modal"):
			print("concourse ", game.exchange.to_concourse(), " at ", frame)
			return false
		frame = 2000
	if frame == 2001:
		var g = game
		var ex = g.exchange
		var si: int = g.law.here()
		g.law.st().fines[str(si)] = {"amount": 1200.0, "since": 0.0}
		g.law.set_wanted(si, 1)
		var other := (si + 1) % 5
		g.law.st().fines[str(other)] = {"amount": 450.0, "since": 0.0}
		g.reputation.st()
		if tab == "world":
			# stand in front of the Security office's terminal instead
			md = true
			for d in ex.node.displays:
				if str(d.item.kind) == "lawdesk":
					if int(d.fl) != int(ex.node.fl):
						ex.node.enter_floor(int(d.fl))
					ex.node.player.p = (d.p as Vector2) + Vector2(-30, 34)
					print("terminal at ", d.p, " floor ", d.fl)
			return false
		md = preload("res://src/stations/char_panels.gd").LawDesk.new(g, ex.node)
		ex.node.open_modal(md)
		if tab != "" and md.has_method("pick_tab"):
			md.pick_tab(tab)
	if frame == 2060:
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		OS.kill(OS.get_process_id())
		return true
	return false
