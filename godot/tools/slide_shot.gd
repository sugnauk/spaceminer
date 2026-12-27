extends SceneTree
## Dev tool: the slide (onfoot/skid.gd) in a place with no fighting, a strip of
## moments cut out round you, two slides on end.
##   xvfb-run godot --path godot --fixed-fps 60 -s res://tools/slide_shot.gd -- out.png [hangar|ship|station|hall|base] [dx dy] [armour set] [x y]
## dx dy: which way (1 0 is right). x y: tiles from where you would stand.
## Last of all "run": a sprint that ends in a slide; "wall": one slide, on into whatever is there.

var at := [0.02, 0.12, 0.26, 0.42, 0.62, 0.9]
var what := ""

var game: Node
var frame := 0
var a: PackedStringArray
var where := "hangar"
var way := Vector2.RIGHT
var room
var t0 := -1.0
var second := false
var strip: Array = []
var from := Vector2.ZERO

func _initialize():
	a = OS.get_cmdline_user_args()
	if a[-1] in ["run", "wall"]:
		what = a[-1]
		a.remove_at(a.size() - 1)
		if what == "run":
			at = [0.3, 0.35, 0.4, 0.45, 0.62, 0.72, 0.85, 1.0, 1.12]
		else:
			at = [0.1, 0.2, 0.3, 0.36, 0.42, 0.48, 0.54, 0.6, 0.7]
	if a.size() > 1:
		where = a[1]
	if a.size() > 3:
		way = Vector2(float(a[2]), float(a[3])).normalized()
	root.size = Vector2i(1280, 800)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = false
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		for sl in ["torso", "legs", "helmet"]:
			g.personal.look()[sl] = a[4] if a.size() > 4 else "marine"
		g.S.current = g.db.capital_planet(g.db.system_by_key("concord_prime"))
		var o := {"wi": int(g.S.current), "bay": 1, "label": "", "sub": ""}
		var X = g.exchange
		if where == "station":
			X._swap(X.hall_scene(o), o)
		elif where == "hall":
			X._swap("res://src/stations/ship_hall.tscn", o)
		elif where == "base":
			o.home = true
			X._swap(X.BASE, o)
		else:
			X._swap(X.HANGAR, o)
		room = X.node
	if frame == 60:
		room.player.seated = false
		if where in ["ship", "hangar"] and room.ship != null:
			room.player.p = room.ship.tile(room.ship.cc, room.ship.deck * 0.6) if where == "ship" else room.ship.ramp_foot() + Vector2(0, 7.0 * room.T)
		if a.size() > 6:
			room.player.p += Vector2(float(a[5]), float(a[6])) * room.T
		from = room.player.p
	if frame < 100:
		return false
	if t0 < 0.0:
		room.player.face = way.angle()
		t0 = room.t
		if what == "run":
			Input.action_press("sprint")
			Input.action_press("move_right" if way.x > 0.4 else "move_left" if way.x < -0.4 else "move_down" if way.y > 0.0 else "move_up")
		else:
			room.skid.press()
	if not second and room.t - t0 > (0.55 if what == "run" else 0.4):
		second = true
		if what != "wall":
			room.skid.press()
	if strip.size() < at.size() and room.t - t0 >= float(at[strip.size()]):
		RenderingServer.render_loop_enabled = true
		RenderingServer.force_draw(false)
		var im := root.get_texture().get_image()
		var c: Vector2 = room.world.position + (room.player.p - Vector2(0, 12)) * room.world.scale
		im = im.get_region(Rect2i(clampi(int(c.x) - 160, 0, 960), clampi(int(c.y) - 130, 0, 540), 320, 260))
		im.resize(640, 520, Image.INTERPOLATE_NEAREST)
		strip.append(im)
	if strip.size() == at.size():
		var sheet := Image.create(640 * 3, 520 * ((at.size() + 2) / 3), false, strip[0].get_format())
		for i in range(strip.size()):
			sheet.blit_rect(strip[i], Rect2i(0, 0, 640, 520), Vector2i(640 * (i % 3), 520 * (i / 3)))
		sheet.save_png(a[0])
		print("moved ", room.player.p - from, " slides ", room.skid.count)
		OS.kill(OS.get_process_id())
		return true
	return false
