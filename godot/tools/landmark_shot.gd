extends SceneTree
## Dev tool: puts the ship by a system's landmark (galaxy/landmarks.gd) and
## saves a screenshot. Run under xvfb-run.
##   godot --path godot -s res://tools/landmark_shot.gd -- out.png [system_key] [zoom]

var game: Node
var frame := 0
var out := "/tmp/landmark.png"
var key := "concord_prime"
var zoom := 0.45

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: key = args[1]
	if args.size() >= 3: zoom = float(args[2])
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
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.credits = 42000.0
		var si: int = g.db.system_by_key(key)
		g.explore.chart(si)
		g.travel(g.universe.station_planet(si))
	if frame == 60:
		var lm: Dictionary = g.landmarks.of_system(g.db.system_by_key(key))
		print("landmark ", lm.get("name", "?"), " at ", lm.get("p"))
		g.S.player = Vector2(lm.p) + Vector2(0, 300)
		g.zoom = zoom
	if frame > 60 and frame < 200:
		g.camera.position = g.S.player
	if frame == 200:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
