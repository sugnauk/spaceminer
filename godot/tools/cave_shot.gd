extends SceneTree
## Dev tool: screenshot a cave hideout's dark (missions play item 3,
## src/stations/site_dark.gd). Run under xvfb-run:
##   godot --path godot -s res://tools/cave_shot.gd -- out.png <seed> <on|off|map> [tier]
## on / off: you stand in the dark a few tiles from a side tunnel's lurkers,
## aiming at them, with the suit light on or off (the ambush held back for
## the shot); map: the whole cave zoomed out, to see which caverns are lit.
var game: Node
var frame := 0
var out := "/tmp/cave.png"
var seed_n := 4242
var mode := "on"
var tier := 3
var room = null
var am: Dictionary = {}

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 3:
		out = args[0]
		seed_n = int(args[1])
		mode = args[2]
	if args.size() >= 4:
		tier = int(args[3])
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
		var gr = g.ground
		var m: Dictionary = gr.make_offer(false)
		m.type = "bounty"
		m.foe = "bandit"
		m.tier = tier
		m.seed = seed_n
		m.wi = int(g.S.current)
		m.erase("mtwist")
		gr.st().active = m
		gr.board()
	if frame == 200:
		room = g.scenes.mode_node
		g.smoke = true          # aim where we say, not at the mouse
		if mode == "map":
			room.overview = 0.32
		elif not room.dark.ambush.is_empty():
			am = room.dark.ambush[0]
			room.t = 0.0
			var end: Vector2 = am.pk.end
			var mouth: Vector2 = am.pk.mouth
			room.player.p = room.clear_spot(end + (mouth - end).normalized() * room.T * 6.5)
			if mode == "off":
				room.dark.on = false
	if frame > 200 and room != null and not am.is_empty():
		room.t = minf(room.t, 1.0)       # hold the ambush back for the shot
		room.aim = (am.pk.end - room.player.p).normalized()
		room.player.face = room.aim.angle()
	if frame == 300:
		root.get_texture().get_image().save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false
