extends SceneTree
## Dev tool: pictures of walking aboard your ship on a planet pad
## (planets/pad_walk.gd). Run under xvfb-run for a real renderer.
##   godot --path godot -s res://tools/pad_walk_shot.gd -- out_dir [site key] [hull key] [w h]
## Writes outside.png (at the ramp), ramp.png (just up it), cabin.png (amidships)
## and seat.png (in the pilot seat).

const PadWalk := preload("res://src/planets/pad_walk.gd")

var game: Node
var frame := 0
var out := "/tmp/padwalk"
var key := "city_terra"
var hull := ""
var sc = null

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: key = args[1]
	if args.size() >= 3: hull = args[2]
	root.size = Vector2i(int(args[3]), int(args[4])) if args.size() >= 5 else Vector2i(1600, 900)
	DirAccess.make_dir_recursive_absolute(out)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func shot(name: String):
	root.get_texture().get_image().save_png(out + "/" + name + ".png")

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.hull(i).key) == hull:
				g.S.hull_id = i
		g.rebuild_all()
		g.landing.st().site = key
		g.landing.st().pad = g.landing.assign_pad(key)
		g.landing.st().hull = int(g.S.hull_id)
		g.landing.st().shuttle = g.landing.needs_shuttle()
		g.landing.st().body = str(g.landing.site(key).body)
		g.landing.resumed = true
		g.sites.enter(key, int(g.landing.st().pad))
	if frame == 90:
		sc = g.sites.scene()
		sc.enemies.clear()
		sc.player.p = sc.ramp_p + Vector2(0, 6)
		sc.player.face = -PI * 0.5
	if frame == 220:
		shot("outside")
		PadWalk.board(sc)
	if frame == 330:
		shot("ramp")
		var room = sc.inside
		room.player.p = room.ship.clear_near(room.ship.tile(room.ship.cc, room.ship.deck * 0.5))
	if frame == 460:
		shot("cabin")
		var room = sc.inside
		room.player.p = room.ship.seat_p
		room.player.seated = true
		room.player.face = -PI * 0.5
	if frame == 580:
		shot("seat")
		quit()
	return false
