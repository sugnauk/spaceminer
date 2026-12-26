extends SceneTree
## Dev tool: stills of a station's docks at work (flight/dockside.gd). Under xvfb-run.
##   godot --path godot -s res://tools/dockside_shot.gd -- out_dir [system key] [names]
## names: comma list of wide, line, tow, out, fuel (default all). Prints what is going on in each.

var game: Node
var out := "/tmp"
var key := "concord_prime"
var names: Array = ["wide", "line", "tow", "out", "fuel"]
var frame := 0
var i := -1
var wait := 0
var look := Vector2.ZERO
var wi := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: key = args[1]
	if args.size() >= 3: names = args[2].split(",")
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		return false
	if frame == 40:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings["air"] = "light"           # the star's shafts leave a band across the picture on a software renderer
		wi = g.universe.station_planet(g.db.system_by_key(key))
		g.S.current = wi
		g.rebuild_all()
		g.traffic.build()
	if i >= 0:
		g.S.player = look
		g.S.velocity = Vector2.ZERO
		g.exchange.zoom_before = 1.0          # hold our own zoom by a station
		g.zoom = g.zoom_target
		g.camera.position = look
		wait -= 1
		if wait == 0:
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, key, names[i]])
		if wait > 0:
			return false
	i += 1
	if i >= names.size():
		quit()
		return false
	_stage(str(names[i]))
	wait = 45
	return false

func _run(sec: float, until: Callable):
	for n in range(int(sec / 0.05)):
		game.time += 0.05
		game.traffic.step(0.05)
		if until.call():
			return

func _stage(what: String):
	var g = game
	var ds = g.traffic.dockside
	ds.open(wi)
	var c: Vector2 = ds.centre
	g.S.player = c + Vector2(-2600, -2600)
	g.S.velocity = Vector2.ZERO
	var z := 1.0
	look = c + Vector2(0, -150)
	match what:
		"wide":
			z = 0.3
			_run(45.0, func(): return false)
		"line":
			z = 0.75
			ds.next_t = 1.0e9
			while ds._waiting(2).size() < 2:
				ds.arrive(2)
				_run(12.0, func(): return false)
			for b in ds.berths:
				b.until = 200.0
				if int(b.i) == 2 and str(b.model) == "":
					b.model = ds.PARKED.S[int(b.j)]
			_run(8.0, func(): return false)
			look = (ds.marks[2][0] as Vector2).lerp(ds.ports[2].piece, 0.45)
		"tow", "out":
			ds.next_t = 1.0e9
			var b: Dictionary = ds.berth(0, 0)
			for a in ds._mine():
				g.traffic.remove(a)
			var a: Dictionary
			if what == "tow":
				b.model = ""
				a = ds._agent("XL", 0, ds.PARKED.XL[0])
				a["mark_n"] = 0
				a.leg = ds._wait_leg(0, 0).merged({"t": 10.0})
				_run(60.0, func(): return a.leg.has("lit") and str(a.leg.k) == "fly")
				_run(5.5, func(): return false)
			else:
				b.model = ds.PARKED.XL[1]
				b.face = float(ds.ports[0].a) + PI
				a = ds.leave(b)
				_run(60.0, func(): return a.leg.has("astern"))
				_run(9.0, func(): return false)
			z = 0.95
			look = (g.traffic.where(a)[0] as Vector2).lerp(ds.ports[0].door, 0.4)
		"fuel":
			var b: Dictionary = ds.berth(ds.ARM, 0)
			ds.next_t = 1.0e9
			for a in ds._mine():
				g.traffic.remove(a)
			b.model = ds.PARKED.XL[2]
			b.until = 1.0e9
			var boat: Dictionary = ds.boats[2]
			_run(60.0, func(): return float(boat.job.get("t", 0.0)) > 2.0)
			z = 1.1
			look = b.p
	print(what, ": ", ds._mine().map(func(a): return [a.model, a.task, a.leg.k]), " boats ", ds.boats.map(func(b): return [b.kind, b.p, b.job.keys()]))
	g.zoom = z
	g.zoom_target = z
