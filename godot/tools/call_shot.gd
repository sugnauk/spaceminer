extends SceneTree
## Dev tool: a call for help or a storm (flight/calls.gd, travel_events.gd).
##   godot --path godot -s res://tools/call_shot.gd -- out_dir kind[:story] [zoom]
## kind: air, raid, core, fake, dead, storm, trader (there only); story: a key of dead_ship.gd STORIES.
## Writes <kind>_offer.png (the line as it comes in), <kind>_quiet.png (left
## alone), <kind>_there.png (you alongside) and, for dead, <kind>_aboard.png and
## <kind>_log.png on foot. Run under xvfb-run.

var g: Node
var frame := 0
var out := "/tmp/calls"
var kind := "air"
var story := ""
var zoom := 0.8
var t := -1.0
var step := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1:
		kind = a[1].get_slice(":", 0)
		story = a[1].get_slice(":", 1) if ":" in a[1] else ""
	if a.size() > 2: zoom = float(a[2])
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func snap(what: String):
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, kind + ("_" + story if story != "" else ""), what])
	print("%s %s t %.1f %s" % [kind, what, t, g.travel_events.prompt()])
	step += 1

func begin():
	var te = g.travel_events
	var rg: Dictionary = g.rocks.ring(int(g.S.current))
	g.S.player = (rg.c as Vector2) + Vector2.from_angle(g.rocks.base_angle() + 1.2) * (float(rg.out) + 900.0)
	te.ev = {}
	te.queue("storm" if kind == "storm" else ("derelict" if kind == "dead" else "distress"), int(g.S.current))
	te.ev.sec = "frontier"
	te.ev.call = kind
	if kind == "storm":
		te.ev.erase("call")
	te.start()
	if story != "":
		te.calls.ship().ghost.story = story

func _process(dt: float) -> bool:
	frame += 1
	if frame == 1:
		g.settings["ui_v192_card"] = true
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.credits = 40000.0
		g.S.play_time = 5000.0
		g.guided.st().step = "done"
		g.travel(4)
		g.S.hull_id = 2
		for sl in ["torso", "legs", "helmet"]:
			g.personal.look()[sl] = "marine"
	if frame < 60:
		return false
	if kind == "trader":
		var tr = g.travel_events.trader
		if t < 0.0:
			t = 0.0
			for slot in range(6, 400):
				g.S.play_time = slot * tr.SLOT + 130.0
				var a: Dictionary = tr.at(g.db.system_of(int(g.S.current)))
				if not a.is_empty():
					if int(a.wi) != int(g.S.current):
						g.travel(int(a.wi))
					g.S.player = (a.p as Vector2) + Vector2(110, 50)
					break
		t += dt
		g.zoom = zoom
		g.S.velocity = Vector2.ZERO
		if t > 3.0:
			print(tr.prompt())
			snap("there")
			quit()
			return true
		return false
	if t < 0.0:
		begin()
		t = 0.0
	t += dt
	var te = g.travel_events
	var ev: Dictionary = te.ev
	if step < 4 and g.get("scenes") != null and not g.scenes.in_mode():
		g.zoom = zoom
		g.S.velocity = Vector2.ZERO
	match step:
		0:
			if t > 3.0: snap("offer")
		1:
			if t > 5.0:
				ev.t = te.OFFER_T + 6.0
				step += 1
				t = 0.0
		2:
			if t > 1.0:
				snap("quiet")
				if kind == "storm":
					ev.stage = "active"
					ev.t = 0.0
					ev.rocks = 0
				g.S.player = (ev.p as Vector2) + (Vector2(70, 20) if kind == "dead" else Vector2(150, 60))
				if kind == "raid" or kind == "fake":
					te.answer(true)
				t = 0.0
		3:
			if t > (2.5 if kind != "storm" else 16.0):
				snap("there")
				if kind != "dead":
					quit()
					return true
				g.boarding.answer(true)
				t = 0.0
		4:
			if t > 6.0 and g.scenes.in_mode():
				snap("aboard")
				var r = g.scenes.mode_node
				r.player.p = (r.objective.logs[1] as Vector2) + Vector2(0, 22)
				r.update_near()
				t = 0.0
		5:
			if t > 1.0:
				g.scenes.mode_node.interact()
				t = 0.0
				step += 1
		6:
			if t > 2.5:
				snap("log")
				quit()
				return true
	if t > 60.0:
		print("stuck at ", step)
		quit()
		return true
	return false
