extends SceneTree
## Dev tool: stills of the casino.
##   xvfb-run godot --path godot -s res://tools/casino_shot.gd -- out_dir stop ...
## stop: x:y[:zoom] stands you on that tile of its deck; "out" is the whole
## place from space, with the star behind it.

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
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.credits = 250000.0
		g.exchange._swap(DECK, {"wi": int(g.S.current)})
	if frame < 40 or g.exchange.busy() or g.exchange.node == null:
		return false
	var room = g.exchange.node
	since += 1
	if at >= 0 and since < 14:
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
	if str(stops[at]) == "out":
		_outside()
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
func _outside():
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
	m.set_shader_parameter("centre", Vector2(vs.x * 0.5, vs.y * 0.27))
	m.set_shader_parameter("radius", 235.0)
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
			q.put("vx_casino_%d" % k, Vector2((k - 3.5) * 360.0, 0), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, -1000.0 + k)
		for l in [[0, 60, 300, 700, "#ffb850", 1.4], [-708, 210, 240, 330, "#ff4a4a", 1.0], [708, 210, 240, 330, "#40e0ff", 0.9], [0, 520, 120, 500, "#ffb850", 0.9]]:
			q.add_light(Vector2(l[0], l[1]), l[2], l[3], Color(l[4]), l[5])
		var ships := ["vx_ship_kestrel", "vx_ship_cruiser", "vx_ship_nomad", "vx_ship_aurelia", "vx_ship_lancer"]
		for i in range(5):
			q.put(ships[i], Vector2((i - 2) * 279.0, 552.0), -PI * 0.5, 0.6, Color(0, 0, 0, 1), 40.0, 600.0 + i)
	hub.add_child(v)
