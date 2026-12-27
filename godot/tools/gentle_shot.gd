extends SceneTree
## Dev tool: the gentle animals of open space (flight/gentle.gd) in the running game.
##   xvfb-run godot --path godot --rendering-driver opengl3 --fixed-fps 60 -s res://tools/gentle_shot.gd -- out_dir animal[:zoom[:seconds]] ... --no-loading
## animal: whale, turtle, dragon, cuttle; follow (a dragon leading you); clean, escort (the turtle, a whale with small fish).
var game: Node
var frame := 0
var out := ""
var shots: Array = []
var n := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	shots = Array(a.slice(1)).filter(func(s): return not str(s).begins_with("--"))
	RenderingServer.render_loop_enabled = false        # until a picture is due
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
	if frame < 50:
		return false
	RenderingServer.render_loop_enabled = n >= 7       # (needs --fixed-fps)
	var q: PackedStringArray = str(shots[0]).split(":")
	var k: String = {"follow": "dragon", "clean": "turtle", "escort": "whale"}.get(q[0], q[0])
	var f = g.gentle
	if n == 0:
		for wi in range(g.db.planets.size()):
			var hs: Array = f.homes(wi).filter(func(h): return h.k == k)
			if not hs.is_empty():
				if wi != int(g.S.current):
					g.travel(wi)
				g.rocks.ensure(wi)
				f.clear()
				g.S.player = f.now(hs[0]) + {"whale": Vector2(60, 230), "turtle": Vector2(-190, 90), "dragon": Vector2(-250, 100), "cuttle": Vector2(-150, 120)}[k]
				g.drifter.st().gone = str(g.drifter.where(wi).get("id", ""))      # they stay away from the Chain
				g.drifter.clear()
				g.S.velocity = Vector2.ZERO
				g.S.facing = -0.6
				g.rocks.rebuild(wi)
				f.step(0.016)
				f.still = 9.0
				var fish: Array = []
				if q[0] in ["clean", "escort"]:
					for i in range(7):
						fish.append(g.life.make("sprat" if i < 5 else "char", (f.groups.values()[0].list[0].p as Vector2) + Vector2.from_angle(i * 0.9) * 120.0))
						fish[-1].t = 0.0
					g.life.herds["shot"] = {"p": f.groups.values()[0].list[0].p, "list": fish, "giant": "", "water": "ice", "id": "shot", "met": true}
				var secs := float(q[2]) if q.size() > 2 else 6.0
				for i in range(int(secs * 60.0)):
					g.S.play_time = float(g.S.play_time) + 1.0 / 60.0
					if q[0] == "follow":
						g.S.player = (f.groups.values()[0].list[0].p as Vector2) + Vector2(-210, 90)
					f.step(1.0 / 60.0)
					if not fish.is_empty():
						g.life.herds["shot"].p = f.groups.values()[0].list[0].p
						for one in fish:
							if not one.has("friend"):
								one.t = 0.0
							g.life._live(g.life.herds["shot"], one, Vector2(-9000, 0), false, 1.0 / 60.0)
				if k == "whale":
					g.S.player = (f.groups.values().filter(func(e): return e.h.k == k)[0].list[0].p as Vector2) + Vector2(40, 210)
				break
	for i in g.ui.note_items:
		if is_instance_valid(i[0]):
			i[0].queue_free()
	g.ui.note_items.clear()
	g.S.velocity = Vector2.ZERO
	g.ui.visible = false
	var them: Array = f.groups.values().filter(func(e): return e.h.k == k)
	if not them.is_empty():
		g.camera.position = (them[0].list[0].p as Vector2).lerp(g.S.player, 0.45)
	g.zoom = float(q[1]) if q.size() > 1 else 1.3
	g.zoom_target = g.zoom
	n += 1
	if n < 12:
		return false
	root.get_texture().get_image().save_png("%s/%s.png" % [out, q[0]])
	n = 0
	shots.pop_front()
	if shots.is_empty():
		OS.kill(OS.get_process_id())
		return true
	return false
