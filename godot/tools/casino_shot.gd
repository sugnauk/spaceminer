extends SceneTree
## Dev tool: stills of the casino.
##   xvfb-run godot --path godot --fixed-fps 60 -s res://tools/casino_shot.gd -- out_dir stop ...
## stop: x:y[:zoom] stands you on that tile of its deck; "out" is the whole
## place from space, with the star behind it. HOUR=23 sets the stations' clock,
## DEN=kitchens (split, liner) goes to that criminal base instead. GALA=1 makes
## it gala night.

const Voxel := preload("res://src/art/voxel.gd")
const DECK := "res://src/stations/casino_deck.tscn"

var game: Node
var frame := 0
var out := "/tmp"
var stops: Array = []
var at := -1
var since := 0
var show: Node

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	stops = args.slice(1)
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 1:
		RenderingServer.render_loop_enabled = false
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.credits = 250000.0
		if OS.get_environment("HOUR") != "":
			g.S.play_time = fposmod(float(OS.get_environment("HOUR")) - g.routines.FIRST, 24.0) * g.routines.HOUR
		if OS.get_environment("GALA") != "":
			g.S.play_time = fposmod(float(g.S.play_time), 1440.0) + 1440.0 * g.casino.night.GALA
		var den := OS.get_environment("DEN")
		g.exchange._swap(DECK if den == "" else g.exchange.LAIR, {"wi": int(g.S.current)} if den == "" else g.dens.dock_opts(den))
	if frame < 100 or g.exchange.busy() or g.exchange.node == null:
		return false
	var room = g.exchange.node
	g.ui.modal.hide()
	g.wristlink.chip.modulate.a = 0.0
	room.talk.visible = false
	since += 1
	var wait := 70 if at >= 0 and str(stops[at]).begins_with("out") else 14
	# only the last frames before a picture are drawn: run it with --fixed-fps 60
	RenderingServer.render_loop_enabled = at >= 0 and since > wait - 5
	if at >= 0 and since < wait:
		return false
	if at >= 0:
		root.get_texture().get_image().save_png("%s/casino_%s.png" % [out, str(stops[at]).replace(":", "_")])
	if at < 0:
		root.size = Vector2i(1600, 900)
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	if show != null:
		show.queue_free()
		show = null
	if str(stops[at]).begins_with("out"):
		_outside(str(stops[at]).substr(4))
		return false
	var s := str(stops[at]).split(":")
	room.panel.visible = false
	g.foot_map.view.visible = false
	g.wristlink.chip.visible = false
	room.talk.visible = false
	room.player.p = room.at(0, float(s[0]), float(s[1]))
	room.cam = room.player.p
	room.ZOOM = 4.2 * (float(s[2]) if s.size() > 2 else 1.0)
	return false

## Only the model, on a sky of its own: where it hangs is the game's business.
func _outside(model := ""):
	model = "casino" if model == "" else model
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var vs := Vector2(root.size)
	var sky := ColorRect.new()
	sky.color = Color("#07040a")
	sky.size = vs
	layer.add_child(sky)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in range(420):
		var d := ColorRect.new()
		d.color = Color(1.0, 0.92, 0.84, r.randf_range(0.2, 0.9))
		d.size = Vector2.ONE * (2.0 if r.randf() < 0.2 else 1.0)
		d.position = Vector2(r.randf() * vs.x, r.randf() * vs.y)
		layer.add_child(d)
	var star := ColorRect.new()
	star.size = vs
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/sun.gdshader")
	m.set_shader_parameter("tint", Color(1.0, 0.66, 0.3))
	m.set_shader_parameter("centre", Vector2(vs.x * 0.7, vs.y * 0.2))
	m.set_shader_parameter("radius", 150.0)
	m.set_shader_parameter("power", 0.55)
	star.material = m
	layer.add_child(star)
	var hub := Node2D.new()
	hub.position = Vector2(vs.x * 0.5, vs.y * 0.56)
	hub.scale = Vector2.ONE * 0.5
	layer.add_child(hub)
	show = layer
	var v = Voxel.new(null)
	v.material.set_shader_parameter("sun_dir", Vector3(-0.2, 0.55, 0.8))
	v.material.set_shader_parameter("sun_power", 0.3)
	v.material.set_shader_parameter("amb_col", Color(0.3, 0.24, 0.27))
	v.view_tan = tan(deg_to_rad(33.0))
	v.draw_fn = func(q):
		for k in range(8):
			q.put("vx_%s_%d" % [model, k], Vector2((k - 3.5) * 360.0, 0), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, -1000.0 + k)
		for l in [[0, 60, 420, 900, "#ffc070", 0.7], [0, 480, 160, 700, "#ffc070", 0.6]]:
			q.add_light(Vector2(l[0], l[1]), l[2], l[3], Color(l[4]), l[5])
	hub.add_child(v)
