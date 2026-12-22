extends SceneTree
## Dev tool: a pirate ambush (flight/ambush.gd) in open space, frame by frame.
##   godot --path godot -s res://tools/ambush_shot.gd -- out_dir [crew] [answer] [times] [zoom]
## crew: pack, guns, boarders, hunter, or a boss (dax, vesna...); answer: none, fight, pay, dump (given 6 s in);
## times: seconds after the snare closes to save, as <out_dir>/<crew>_<answer>_<n>.png.
## Prints what is going on each second. Run under xvfb-run.

const DT := 1.0 / 30.0
var g: Node
var frame := 0
var out := "/tmp/ambush"
var crew := "guns"
var answer := "fight"
var times: Array = [1.5, 5.0, 8.0, 14.0]
var zoom := 0.8
var t := -1.0
var shot := 0
var said := false

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: crew = a[1]
	if a.size() > 2: answer = a[2]
	if a.size() > 3 and a[3] != "": times = Array(a[3].split(",")).map(func(x): return float(x))
	if a.size() > 4: zoom = float(a[4])
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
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
		g.S.cargo[0] = 40
		g.travel(4)
		g.S.hull_id = 2
		g.ship.recalc() if g.ship.has_method("recalc") else null
	if frame < 60:
		return false
	var te = g.travel_events
	if t < 0.0:
		var rg: Dictionary = g.rocks.ring(int(g.S.current))
		g.S.player = (rg.c as Vector2) + Vector2.from_angle(g.rocks.base_angle() + 1.2) * (float(rg.out) + 900.0)
		te.ev = {}
		te.queue("ambush", int(g.S.current))
		te.ev.sec = "outer"
		if crew == "hunter":
			te.amb.owe({"kind": "piracy"})
			te.st().debt.at = -9999.0
		elif g.bosses.TABLE.has(crew):
			te.ev.boss = crew
		var ks: Array = te.amb.ROLLED
		for i in range(40):             # the dice until the crew asked for turns up
			var st: int = te.rng.state
			if str(ks[te.rng.randi() % ks.size()]) == crew:
				te.rng.state = st
				break
		te.start()
		t = 0.0
	t += _dt
	g.zoom = zoom
	g.S.velocity = Vector2.ZERO if t < 6.0 else g.S.velocity
	if t > 6.0 and not said:
		said = true
		match answer:
			"fight": te.answer(true)
			"pay": te.answer(false)
			"dump": te.answer_alt()
	if shot < times.size() and t >= float(times[shot]):
		root.get_texture().get_image().save_png("%s/%s_%s_%d.png" % [out, crew, answer, shot])
		print("t %.1f stage %s ships %d hull %.0f snared %s last %s" % [t, te.ev.get("stage", "-"), te.pirates_left().size() if not te.ev.is_empty() else 0, g.combat.flag_hp(), te.amb.snared(), te.last_result])
		shot += 1
	if shot >= times.size():
		quit()
		return true
	return false
