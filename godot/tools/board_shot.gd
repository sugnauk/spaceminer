extends SceneTree
## Dev tool: boards a disabled ship on foot and saves a screenshot of the
## breaching play (stations/site_breach.gd). Run under xvfb-run:
##   godot --path godot -s res://tools/board_shot.gd -- out.png <model> <spot> [zoom] [lawful]
## model: a hull model (vx_ship_packhorse, vx_ship_leviathan, vx_rust_hauler,
## vx_ship_harrow...). spot: map (the whole deck zoomed out; zoom 0.3 by
## default), door (cutting the first pressure door), vent (just after
## venting the section beyond it, the pull on), cut (through a cut door into
## a vented section), pa (the captain venting the section by the bridge with
## you in it), destruct (the self-destruct counting, at the helm). God mode
## is on so the crew can't knock you out before the shot.
var game: Node
var frame := 0
var out := "/tmp/board.png"
var model := "vx_ship_packhorse"
var spot := "map"
var zoom := 0.3
var lawful := false
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 3:
		out = args[0]
		model = args[1]
		spot = args[2]
	if args.size() >= 4:
		zoom = float(args[3])
	lawful = "lawful" in args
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
		g.S.player = Vector2(1600, 0)
		var o: Dictionary = g.combat.spawn(int(g.S.current), "concord" if lawful else "rust", "corvette", g.S.player + Vector2(40, 0))
		o.model = model
		o.trader = true
		o.call = "KX-%d" % (100 + int(o.id) % 900)
		if lawful:
			o.items = {"ore:3": 30, "ore:5": 18}
			o.goods = {"meds": 8}
		else:
			o.outlaw = true
			o.drugs = {"starsalt": 10}
			o.goods = {"parts": 12, "meds": 10}
		o.disabled = true
		o.hp = 1.0
		g.boarding.board(o)
	if frame == 200:
		var room = g.scenes.mode_node
		var br: Dictionary = room.breach
		var SB = room.SiteBreach
		var T: float = room.T
		match spot:
			"map":
				room.overview = zoom
			"door", "vent", "cut":
				if not br.doors.is_empty():
					var d: Dictionary = br.doors[br.doors.size() - 1]
					room.player.p = d.p + Vector2(T * 0.4, T * 1.4)
					if spot == "door":
						room.player.p = d.p + Vector2(T * 0.9, T * 1.1)
						room.update_near()
						SB.use(room, {"kind": "br_door", "door": d})
						br.cutting.t = 1.6
					elif spot == "vent":
						room.player.p = (d.panel as Vector2) + Vector2(T * 0.6, T * 1.1) if d.panel != Vector2.INF else room.player.p
						SB.vent(room, int(d.fore), true)
						SB.open_door(room, d, true)
						room.build_ship_nav()
					else:
						SB.vent(room, int(d.fore), true)
						br.pull = {}
						SB.open_door(room, d)
						room.player.p = d.p + Vector2(0, -T * 1.5)
			"pa":
				var near: int = room.goal_room + 1
				for d in br.doors:
					if int(d.fore) != room.goal_room:
						SB.open_door(room, d, true)
				room.build_ship_nav()
				room.player.p = room.clear_spot(room.room_centre(near))
				for e in room.enemies:
					if not e.get("captain", false):
						e.dead = true
				br.cap_vent = true
			"destruct":
				for d in br.doors:
					SB.open_door(room, d, true)
				room.build_ship_nav()
				for e in room.enemies:
					if not e.get("captain", false):
						e.dead = true
				SB.arm(room, room.captain)
				room.player.p = SB._helm(room) + Vector2(T * 0.8, T * 0.6)
				room.update_near()
				SB.use(room, {"kind": "br_abort"})
				br.abort.t = 1.8
	if frame > 200 and frame < 290 and g.scenes.mode_node != null:
		var rm = g.scenes.mode_node
		if spot == "door" and not (rm.breach.cutting as Dictionary).is_empty():
			rm.breach.cutting.t = minf(float(rm.breach.cutting.t), 2.4)
		if spot == "destruct" and not (rm.breach.abort as Dictionary).is_empty():
			rm.breach.abort.t = minf(float(rm.breach.abort.t), 2.2)
		if spot == "vent" and not (rm.breach.pull as Dictionary).is_empty():
			rm.breach.pull.t = maxf(float(rm.breach.pull.t), 1.6)
	if frame == 290:
		root.get_texture().get_image().save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false
