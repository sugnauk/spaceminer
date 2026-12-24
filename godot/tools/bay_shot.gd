extends SceneTree
## Dev tool: a dock's loading bay and its cargo lift (stations/dock_lift.gd).
##   xvfb-run godot --path godot -s res://tools/bay_shot.gd -- out_dir SYSTEM_KEY CLASS shot ...
## CLASS (S, M, XL, X) picks the dock. Shots: up, sink (half way down), down,
## yours (your cargo coming up), post (stand at its post), desk (the rescue
## desk). Saves <system>_<class>_<shot>.png.

var game: Node
var frame := 0
var out := "/tmp"
var key := "kepler"
var cls := "S"
var shots: Array = []
var at := -1
var since := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	key = args[1]
	cls = args[2]
	shots = args.slice(3)
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 3:
		g.visible = false
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		var wi: int = g.db.capital_planet(g.db.system_by_key(key))
		g.S.current = wi
		var o := {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi)), "dock_cls": cls}
		g.exchange._swap(g.exchange.SCENE, o)
	if frame < 40 or g.exchange.busy():
		return false
	var room = g.exchange.node
	var b = room.my_bay()
	if at >= 0:
		_pose(b, str(shots[at]))
	since += 1
	if at >= 0 and since < 12:
		return false
	if at >= 0:
		root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out, key, cls, shots[at]])
	else:
		root.size = Vector2i(1600, 900)
	at += 1
	since = 0
	if at >= shots.size():
		OS.kill(OS.get_process_id())
		return true
	room.player.p = b.front() + Vector2(-70, 34)
	if str(shots[at]) == "post":
		room.player.p = b.post_front()
	if str(shots[at]) == "desk":
		room.player.p = room.desk_p + Vector2(60, 66)
	room.cam = room.player.p
	return false

func _pose(b, what: String):
	b.going = false
	b.hold = 9.0
	b.crates = 3
	b.goods = ["ore:0", "ore:3", "goods:electronics"] if what == "yours" else []
	b.state = "up"
	b.z = 0.0
	if what in ["sink", "down", "yours"]:
		b.state = "below"
		b.z = {"sink": -34.0, "down": -92.0, "yours": -14.0}[what]
