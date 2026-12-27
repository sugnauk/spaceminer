extends SceneTree
## Dev tool: the real places on a world's globe (planets/ground_places.gd),
## up close or whole, without flying there. Run under xvfb-run.
##   godot --path godot -s res://tools/place_sheet.gd -- out_dir views [face]
## views: comma list of planet:site:radius[:tilt[:light[:hot]]]. site: a kind
## ("city", "camp" ...), or "" for the whole globe; radius: the globe's on
## screen, in pixels; tilt in radians (0.489 as in play); light "night" puts
## the sun behind; face: atlas texels (default 512, the game uses 1024).
## A planet name with a + gets a claim with one of each module first.

const PlanetHD = preload("res://src/galaxy/planet_hd.gd")
const Places = preload("res://src/planets/ground_places.gd")
const PLAY := 0.4887

var game
var hd
var rect: ColorRect

func _initialize():
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
	_run.call_deferred()

func _run():
	var a := OS.get_cmdline_user_args()
	for k in 6:
		await process_frame
	var g = game
	g.S = g.new_state(true)
	g.rebuild_all()
	# only its data is wanted: nothing of the game itself is drawn
	g.process_mode = Node.PROCESS_MODE_DISABLED
	for n in g.find_children("*", "CanvasLayer", true, false):
		n.visible = false
	g.visible = false
	var top := CanvasLayer.new()
	top.layer = 100
	root.add_child(top)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.05)
	bg.size = Vector2(4000, 4000)
	top.add_child(bg)
	rect = ColorRect.new()
	top.add_child(rect)
	hd = PlanetHD.new(int(a[2]) if a.size() > 2 else 512)
	root.add_child(hd)
	rect.material = hd.material
	var was := ""
	for v in a[1].split(","):
		var f := Array(v.split(":"))
		if f[0] != was:
			was = f[0]
			await _planet(was)
		_view(f)
		for k in 2:
			await RenderingServer.frame_post_draw
		var file := "%s/%s.png" % [a[0], v.replace(":", "_").replace("+", "")]
		root.get_texture().get_image().save_png(file)
		print("saved ", file)
	OS.kill(OS.get_process_id())

var list: Array = []
var spots: Dictionary = {}

func _planet(nm: String):
	var g = game
	var wi := -1
	for i in g.db.planets.size():
		if g.landing.planet_key(str(g.db.planets[i].name)) == nm.trim_suffix("+"):
			wi = i
	if nm.ends_with("+"):
		_claim(wi)
	var bk: String = g.landing.planet_key(str(g.db.planets[wi].name))
	var look: Dictionary = PlanetHD.describe(g.db.planets[wi])
	hd.show_planet(look)
	await hd.baked
	var b = g.landing.beacons
	var pose: Basis = look.pose * Basis(Vector3.RIGHT, -PLAY)
	b.on_disc(bk)
	b._dry[bk] = b.land_map(hd.textures[2].get_image(), pose, hd.face, hd.GUTTER)
	b._spots.erase(bk)
	spots = b.on_disc(bk)
	list = g.landing.sites_on(bk)
	var gp = g.planet_view.places
	var t0 := Time.get_ticks_msec()
	for s in list:
		var k: String = gp.look_key(s)
		gp.made[k] = Places.City.new(s) if str(s.kind) == "city" else gp.paint(s)
		while gp.made[k] is Places.City:
			var done = gp.made[k].work()
			if done != null:
				gp.made[k] = done
		print(s.key, " ", s.kind, " painted by ", Time.get_ticks_msec() - t0, " ms")
	gp.pack(hd.material, list, spots, PLAY, float(g.rocks.ring(wi).r) * 0.5)

func _claim(wi: int):
	var O = game.outposts
	O.claims()[str(wi)] = {"cells": [], "seed": 4001 + wi * 7717}
	var c: Dictionary = O.claim_of(wi)
	var at := {"terminal": [4, 5], "pad_m": [0, 7], "pad_l": [6, 6], "drill": [1, 1], "silo": [3, 1], "refinery": [5, 1], "solar": [8, 0],
		"geo": [8, 2], "hab": [2, 4], "lifesup": [1, 3], "garage": [4, 3], "turret": [9, 4], "uplink": [7, 4], "lab": [4, 8]}
	for k in at:
		O._add_cell(c, k, at[k][0], at[k][1])
	O.rev += 1

func _view(f: Array):
	var r := float(f[2])
	var tilt := float(f[3]) if f.size() > 3 and f[3] != "" else PLAY
	var m: ShaderMaterial = hd.material
	var c := Vector2.ZERO
	for s in list:
		if str(s.kind) == f[1]:
			c = spots[str(s.key)]
			var up: Vector3 = Basis(Vector3.RIGHT, tilt - PLAY) * game.landing.beacons.out_of(c)
			c = Vector2(up.x, up.y) / game.planet_view.FACE_K
	var view := Vector2(root.get_visible_rect().size)
	var k := view.y / 900.0
	rect.size = Vector2.ONE * r * k / 0.88 * 2.0
	rect.position = view * 0.5 - c * r * k - rect.size * 0.5
	m.set_shader_parameter("body", 0.88)
	m.set_shader_parameter("tilt", tilt)
	m.set_shader_parameter("face_k", game.planet_view.FACE_K)
	m.set_shader_parameter("light_dir", Vector3(0.75, 0.5, -0.42) if f.size() > 4 and f[4] == "night" else Vector3(-0.55, -0.6, 0.58))
	# a sixth part, "hot", picks the site out as when you aim for it
	var hot := PackedVector4Array()
	for i in Places.MAX:
		var on: bool = f.size() > 5 and i < list.size() and str(list[i].kind) == f[1]
		var hc: Color = game.landing.beacons.COLS.get(f[1], Color.WHITE)
		hot.append(Vector4(hc.r, hc.g, hc.b, 1.0 if on else 0.0))
	m.set_shader_parameter("place_hot", hot)
	m.set_shader_parameter("ring_in", 50.0)
	m.set_shader_parameter("ring_out", 51.0)
