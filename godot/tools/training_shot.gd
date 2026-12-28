extends SceneTree
## Dev tool: stills of the shooting course and the loading dock
## (stations/set_piece.gd), one per part, with the tutorial's card.
##   xvfb-run godot --path godot --fixed-fps 60 -s res://tools/training_shot.gd -- outdir range|loaddock

## Where you stand, which way you aim (tiles), and what is set up first.
const AT := {
	"range": [["hip", Vector2(8.4, 10.2), Vector2(18, 8)], ["aim", Vector2(8.4, 10.2), Vector2(30, 6)], ["vault", Vector2(9.4, 15.6), Vector2(20, 15.6)], ["cover", Vector2(24.4, 15.6), Vector2(29, 15.6)], ["door", Vector2(33.4, 16.4), Vector2(38, 16)], ["done", Vector2(37, 18.6), Vector2(40, 10)]],
	"loaddock": [["yard", Vector2(6.4, 12.4), Vector2(14, 12.4)], ["floor", Vector2(20.4, 12.4), Vector2(28, 13)], ["door", Vector2(29.4, 10.4), Vector2(34, 10)], ["burst", Vector2(32.6, 10.4), Vector2(36, 10)], ["last", Vector2(41.4, 10.4), Vector2(45, 14)], ["free", Vector2(43.6, 8.2), Vector2(45, 7)]],
}

var game: Node
var frame := 0
var a: PackedStringArray
var room
var k := 0
var wait := 0
var going := false
var was := {}

func _initialize():
	a = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 1000)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _begin():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	for q in [g.devmode.KEY, g.devmode.GOD]:
		was[q] = g.settings.get(q, false)
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	g.guided.dev_jump("range" if a[1] == "range" else "job:dock")
	if a[1] != "range":            # that one goes in from the base: _process
		g.ground.active().picket_done = true
		g.ground.board()

func _quit():
	game.settings.merge(was, true)
	game.saver.save_settings()
	OS.kill(OS.get_process_id())

func _pose():
	var q: Array = AT[a[1]][k]
	room.player.p = q[1] * room.T
	room.cam = room.player.p
	match str(q[0]):
		"aim", "vault", "cover", "done":
			while room.now() != str(q[0]):
				room.begin(room.step_i + 1)
		"door" when a[1] == "range":
			while room.now() != "door":
				room.begin(room.step_i + 1)
			room.doorways.burst(room.doorways.list[0], room.player.p)
		"floor":
			_fell(0)
		"door":
			_fell(1)
		"burst":
			room.doorways.burst(room.doorways.list[0], room.player.p - Vector2(40, 0))
		"free":
			_fell(2)

func _fell(r: int):
	for e in room.enemies:
		if int(e.room) == r and not e.has("dog"):
			e.dead = true

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = false
	if frame == 40:
		_begin()
	if frame < 200 or game.scenes.busy():
		return false
	if game.scenes.mode_node == null:
		if not going and game.exchange.node != null and not game.exchange.busy():
			going = game.home.enter_range()
		return false
	if room == null:
		room = game.scenes.mode_node
	if wait == 0:
		_pose()
	var q: Array = AT[a[1]][k]
	for e in room.enemies:
		if not e.has("target"):
			e.stagger = 99.0
	root.warp_mouse(room.to_screen(q[2] * room.T, 20.0))
	wait += 1
	if wait < (420 if k == 0 else 170):            # Glim has finished the sentence
		return false
	wait = 0
	game.guided.refresh_card()
	RenderingServer.render_loop_enabled = true
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [a[0], a[1], k + 1, q[0]])
	k += 1
	if k >= AT[a[1]].size():
		_quit()
		return true
	return false
