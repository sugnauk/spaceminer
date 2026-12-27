extends SceneTree
## Dev tool: the giant stag's meadow (planets/meadow.gd), empty but for you. Under xvfb-run:
##   godot --rendering-driver opengl3 --path godot -s res://tools/meadow_shot.gd -- out.png [zoom] [x,y in tiles from the middle] [seconds] [lamp]
## lamp: a light over it where the stag's antlers would be. Prints how long a frame takes.

var game: Node
var frame := 0
var out := "/tmp/meadow.png"
var zoom := 0.0
var off := Vector2.ZERO
var secs := 3.0
var lamp := false
var sc = null
var began := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: zoom = float(a[1])
	if a.size() > 2: off = Vector2(float(a[2].get_slice(",", 0)), float(a[2].get_slice(",", 1)))
	if a.size() > 3: secs = float(a[3])
	lamp = a.size() > 4 and a[4] == "lamp"
	root.size = Vector2i(1920, 1200)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if frame > 41 and sc == null:                     # on its way there
		RenderingServer.render_loop_enabled = frame % 20 == 0
		sc = game.sites.scene()
		if sc == null:
			if frame > 900:
				quit(1)
			return false
		frame = 60
	# drawn only near the picture: run with --fixed-fps 60, and drop this if the game gets GPU particles
	var end := 90 + int(secs * 60.0)
	RenderingServer.render_loop_enabled = frame in [70, 78, 86] or frame > end - 5
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		var st: Dictionary = g.sites.all().filter(func(q): return bool(q.get("wild", false)) and load("res://src/planets/biomes.gd").key_of(q) == "glowwild")[0]
		st.kind = "den"
		st.beast = "stag"
		g.S.current = g.sites.planet_of(st)
		g.sites.enter(str(st.key), 0, {})
	if frame == 60:
		if sc.pfly != null:
			sc.pfly.queue_free()
			sc.pfly = null
		sc.mission_look(sc.look)
		sc.player.p = (Vector2(sc.map.field.get_center()) + off) * 24.0
		sc.hud.visible = false
		for n in [g.ui.get("minimap"), g.ui.get("map_card")]:
			if n is CanvasItem:
				n.modulate.a = 0.0
		sc.hud.modulate.a = 0.0
		print("flowers ", sc.map.get("meadow", []).size())
	if frame > 60:
		if zoom > 0.0:
			sc.zoom = zoom
		if lamp:
			var was: Callable = sc.vox.draw_fn
			if frame == 61:
				sc.vox.draw_fn = func(v):
					was.call(v)
					v.add_light(sc.player.p + Vector2(-90, -60), 90.0, 260.0, Color(0.2, 0.74, 1.0), 1.3)
	if frame == end - 4:
		began = Time.get_ticks_msec()
	if frame == end:
		print("a frame: ", (Time.get_ticks_msec() - began) / 4.0, " ms, patches ", sc.meadow.rows, " of ", sc.meadow.patches.size(), ", sheet ", sc.flora.sheet.size)
		root.get_texture().get_image().save_png(out)
		var area := 0.0
		for e in sc.map.meadow:
			if sc.view_rect.has_point(e[1]):
				var s: Vector2 = sc.meadow.cut[e[0]][e[2]][2]
				area += s.x * s.y
		print("drawn over itself ", area / sc.view_rect.get_area(), " times")
		var u := Time.get_ticks_usec()
		for i in range(50):
			sc.meadow.draw(sc.vox)
		print("its own work: ", (Time.get_ticks_usec() - u) / 50.0, " usec a frame")
		if OS.get_environment("COST") == "":
			quit()
		sc.meadow.under.visible = false
		sc.meadow.over.visible = false
	if frame == end + 5:
		began = Time.get_ticks_msec()
	if frame == end + 13:
		print("without it: ", (Time.get_ticks_msec() - began) / 8.0, " ms")
		quit()
	return false
