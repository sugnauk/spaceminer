extends SceneTree
## The flight down to a place and back up, as stills, without the game: any kind
## of planet, a city or a small site, in about half a minute.
##   xvfb-run godot --path godot -s res://tools/arrival_sheet.gd --rendering-method gl_compatibility -- out_dir type:seed:kind[:city key] in|out t,t,t [ship] [lines]
## A small copy (src, shaders, content.json, a few models) will do: no import
## of the rest is needed.
const PlanetHD := preload("res://src/galaxy/planet_hd.gd")
const Places := preload("res://src/planets/ground_places.gd")
const Fly := preload("res://src/planets/planet_fly.gd")
const ShipView := preload("res://src/art/ship_view.gd")
const Descent := preload("res://src/planets/descent.gd")
const V := Vector2(1280, 720)

func _initialize():
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(V)
	go.call_deferred()

func go():
	var a := OS.get_cmdline_user_args()
	var what: PackedStringArray = a[1].split(":")
	var moon: bool = what[0] == "moon"
	var hd := PlanetHD.new(1024 if not moon else 400)
	root.add_child(hd)
	var site := {"kind": what[2], "seed": 77, "ptype": what[0], "key": what[3] if what.size() > 3 else "x"}
	var d: Dictionary = Fly.moon_look({"seed": int(what[1])}) if moon else PlanetHD.describe({"type": what[0], "seed": int(what[1]), "color": "#ffffff"})
	hd.show_planet(d)
	var p = Places.City.new(site) if what[2] == "city" else Places.paint(site)
	while p is Places.City:
		var got = p.work()
		if got != null:
			p = got
	p.tiles = Places.Tiles.new(p)
	var t1 := Time.get_ticks_msec()
	while not p.tiles.work(p):
		pass
	print("small blocks laid out in ", Time.get_ticks_msec() - t1, " ms")
	await hd.baked
	var fly := Fly.new()
	fly.size = V
	root.add_child(fly)
	if a.size() > 5:
		fly.lines = float(a[5])
	var pose: Basis = d.pose
	fly.town = Places.glow(site)
	fly.show_place(hd, pose * Vector3(0.1, -0.2, 0.95).normalized(), pose * Vector3.RIGHT, p, 0.17 if what[2] == "city" else 0.06, Places.pad_cell(p, 3), moon)
	var ship := ShipView.new()
	ship.size = V
	ship.model = "vx_ship_" + (a[4] if a.size() > 4 else "harrow")
	root.add_child(ship)
	var out: bool = a[2] == "out"
	for ts in a[3].split(","):
		var t := float(ts)
		var w := Fly.on(Fly.LEAVE if out else Fly.ARRIVE, t)
		var t0 := Time.get_ticks_msec()
		fly.look(w, 0.0, 0.0)
		ship.clock = t
		ship.heat = 0.0 if out or moon else Descent.fire(t)
		ship.burn = 1.2 if out else 0.4
		Descent.pose_ship(ship, fly, w, 0.0)
		for i in 3:
			await process_frame
			await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s_%04.1f.png" % [a[0], what[0], a[2], t])
		print(ts, " ", (Time.get_ticks_msec() - t0) / 3, " ms a frame  sees ", w)
	quit()
