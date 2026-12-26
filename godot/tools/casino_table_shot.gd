extends SceneTree
## Dev tool: the casino's tables up close (src/casino/), one picture each.
##   xvfb-run -a godot --path godot -s res://tools/casino_table_shot.gd -- OUTDIR [touch] [orbit@2.5 redline meteors@0.6 reels ...]
## game@s: so many seconds into the spin, the deal or the throw (default: when it is over).

const DT := 1.0 / 60.0
const PUTS := {"orbit": ["n17", "n17", "t2", "ember", "n4", "high"], "redline": ["bet", "bet"], "meteors": ["safe", "6", "dust"], "reels": ["bet", "bet"]}
var game: Node
var m
var frame := 0
var args: PackedStringArray
var list: Array = []
var i := -1
var wait := 0

func _initialize():
	args = OS.get_cmdline_user_args()
	root.size = Vector2i(1688, 780) if args.has("touch") else Vector2i(1600, 900)
	list = Array(args).slice(1).filter(func(a): return a != "touch")
	if list.is_empty():
		list = ["orbit", "redline", "meteors", "reels"]
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _open(what: String):
	var id := what.get_slice("@", 0)
	var room = game.exchange.node
	for q in room.tables:
		if q.id == id:
			room.player.p = q.p + Vector2(0, 52)
			room._play(id, q.p)
			break
	m = room.modal
	m.set_process(false)
	for k in range(120):
		m._process(DT)
		room._process(DT)
	m._process(DT)
	for k in PUTS[id]:
		m.lay_chip(k)
	if what.contains("@0") and what.get_slice("@", 1) == "0":
		return
	match id:
		"orbit": m.spin(17)
		"redline": m.deal(5)
		"meteors": m.throw_(2, 4)
		"reels": m.pull([1, 0, 1])
	var s := float(what.get_slice("@", 1)) if what.contains("@") else 9.0
	for k in range(int(s / DT)):
		m._process(DT)

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = frame < 3 or frame > 59 and wait < 5       # drawn only for the pictures
	if frame == 40:
		game.ui.front.visible = false
		game.ui.menu = false
		game.S = game.new_state(true)
		game.S.credits = 48250.0
		game.rebuild_all()
		if args.has("touch"):
			game.set_touch(true)
		game.exchange._swap("res://src/stations/casino_deck.tscn", {"wi": int(game.S.current)})
	if frame < 60 or game.exchange.busy() or game.exchange.node == null or game.exchange.node.bank.busy():
		return false
	if wait == 0:
		if m != null and is_instance_valid(m):
			root.get_texture().get_image().save_png("%s/table_%s.png" % [args[0], str(list[i]).replace("@", "_")])
			m.close()
		i += 1
		if i >= list.size():
			quit()
			return true
		_open(str(list[i]))
		wait = 5
	wait -= 1
	m._process(DT)
	return false
