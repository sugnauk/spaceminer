extends SceneTree
## Dev tool: an old machine up close (src/arcade/machine.gd), played by itself.
##   xvfb-run -a godot --path godot -s res://tools/arcade_shot.gd -- out.png [game] [seconds in] [touch] [title|over]
## Where they stand in the world: sign_shot.gd PLACE ar_swarm (or ar_pool).

const DT := 1.0 / 60.0
var game: Node
var m
var frame := 0
var args: PackedStringArray

func _initialize():
	args = OS.get_cmdline_user_args()
	root.size = Vector2i(1688, 780) if args.has("touch") else Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = frame > 50
	if frame == 40:
		game.ui.front.visible = false
		game.ui.menu = false
		game.S = game.new_state(true)
		game.rebuild_all()
		if args.has("touch"):
			game.set_touch(true)
		var over := CanvasLayer.new()
		over.layer = 90
		game.add_child(over)
		m = game.arcade.Machine.new(game, args[1] if args.size() > 1 else "swarm", "crossroads")
		over.add_child(m)
		m.set_process(false)
		if not args.has("title"):
			m.go()
		m.game.start(5)
		var left := float(args[2]) if args.size() > 2 else 12.0
		while left > 0.0 and not m.game.over:
			var q: Array = m.game.demo()
			m.ax = q[0]
			m.fire = q[1]
			m.game.step(DT, q[0], q[1])
			left -= DT
		if args.has("over"):
			m.game.over = true
			m.ended = 2.0
			m.rank = game.arcade.played(m.id, m.place, m.game.score)
		print("score %d wave %d lives %d" % [m.game.score, m.game.wave, m.game.lives])
	if frame < 62:
		return false
	root.get_texture().get_image().save_png(args[0])
	OS.kill(OS.get_process_id())
	return true
