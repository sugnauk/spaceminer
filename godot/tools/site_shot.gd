extends SceneTree
## Dev tool: boards an on-foot contract site and saves a screenshot. Run
## under xvfb-run:
##   godot --path godot -s res://tools/site_shot.gd -- out.png <job type> <seed> <map|room index> [zoom] [tier]
## job type picks the theme (clear: derelict, raid: bunker, vault: facility,
## defend: outpost, bounty: cave); map is the whole site zoomed out (layout
## review; zoom 0.32 by default, smaller shows more). A deserted station
## (clear) also takes breaker, power (the breaker thrown), seal, turret.
var game: Node
var frame := 0
var out := "/tmp/site.png"
var kind := "clear"
var seed_n := 4242
var spot := "map"
var zoom := 0.32
var tier := 3
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 4:
		out = args[0]
		kind = args[1]
		seed_n = int(args[2])
		spot = args[3]
	if args.size() >= 5:
		zoom = float(args[4])
	if args.size() >= 6:
		tier = int(args[5])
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
		m.tier = tier
		m.seed = seed_n
		m.wi = int(g.S.current)
		gr.st().active = m
		gr.board()
	if frame == 200:
		var room = g.scenes.mode_node
		if spot == "map":
			room.overview = zoom
		elif spot in ["breaker", "power"] and not room.power.is_empty():
			# a deserted station's breaker (site_power.gd): dark, or thrown
			room.player.p = room.power.breaker + Vector2(0, room.T * 2.2)
			if spot == "power":
				room.SitePower.restore(room, true)
		elif spot in ["seal", "turret"] and not room.power.is_empty():
			# the sealed goal module's blast doors, or a sentry turret
			if spot == "seal" and not room.power.seals.is_empty():
				room.player.p = room.clear_spot((room.power.seals[0].rects[0] as Rect2).get_center() + Vector2(0, room.T * 3.0))
			elif spot == "turret" and not room.power.turrets.is_empty():
				room.SitePower.restore(room, true)
				room.player.p = room.clear_spot(room.power.turrets[0].p + Vector2(0, room.T * 3.0))
		else:
			room.player.p = room.room_centre(int(spot))
	if frame == 290:
		root.get_texture().get_image().save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false
