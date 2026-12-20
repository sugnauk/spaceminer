extends SceneTree
## Dev tool: screenshots the galaxy map zoomed all the way out and panned to
## a corner, to check the nebula backdrop fills the view. Run under xvfb-run.
##   godot --path godot -s res://tools/map_shot.gd -- /tmp/map
## Writes <prefix>_out.png (min zoom) and <prefix>_pan.png (min zoom, panned).

var game: Node
var frame := 0
var out := "/tmp/map"
var gm: Node

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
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
		g.S = g.new_state(true)
		g.rebuild_all()
		g.ui.open("galaxy")
	if frame == 50:
		gm = root.get_tree().get_first_node_in_group("galaxy_map")
		gm.st.gz = gm.GZ_MIN
		gm.goal_gz = gm.GZ_MIN
		gm.goal_pan = null
		gm.st.pan = Vector2.ZERO
	if frame == 70:
		root.get_texture().get_image().save_png("%s_out.png" % out)
		gm.st.pan = Vector2(520, 300)
	if frame == 90:
		root.get_texture().get_image().save_png("%s_pan.png" % out)
		quit()
	return false
