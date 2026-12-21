extends SceneTree
## Dev tool: boards an on-foot contract site and saves a screenshot. Run
## under xvfb-run:
##   godot --path godot -s res://tools/site_shot.gd -- out.png <job type> <seed> <map|room index>
## job type picks the theme (clear: derelict, raid: bunker, vault: facility,
## defend: outpost); map is the whole site zoomed out (layout review).
var game: Node
var frame := 0
var out := "/tmp/site.png"
var kind := "clear"
var seed_n := 4242
var spot := "map"
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 4:
		out = args[0]
		kind = args[1]
		seed_n = int(args[2])
		spot = args[3]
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
		# god mode (not saved) so the site's guards can't knock you out
		# before the shot
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		var gr = g.ground
		var m: Dictionary = gr.make_offer(false)
		m.type = kind
		m.foe = "guard"
		m.tier = 3
		m.seed = seed_n
		m.wi = int(g.S.current)
		gr.st().active = m
		gr.board()
	if frame == 200:
		var room = g.scenes.mode_node
		if spot == "map":
			room.overview = 0.32
		else:
			room.player.p = room.room_centre(int(spot))
	if frame == 290:
		root.get_texture().get_image().save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false
