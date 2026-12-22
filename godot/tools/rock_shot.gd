extends SceneTree
## Dev tool: asteroids and loose ore as they look in space.
##   xvfb-run -a godot --path godot -s res://tools/rock_shot.gd -- outdir what[,what...] [zoom] [frames]
## what: rocks (all ten variants), sizes (one variant, small to huge), giant
## (a named formation), ore (every kind of pickup), pop (ore thrown off a
## rock), mined (rocks part cut away), field (a packed belt, for timing).
## Saves `frames` (1) frames of each and prints the median frame time.

var game: Node
var args: PackedStringArray
var todo: PackedStringArray
var frame := 0
var at := 0
var n := 0
var last := 0
var times: Array = []

func _initialize():
	args = OS.get_cmdline_user_args()
	todo = args[1].split(",")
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
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		for c in g.find_children("*", "CanvasLayer", true, false):
			if c.layer >= 0:
				c.visible = false
		at = frame
		stage(todo[0])
		return false
	g.zoom = float(args[2]) if args.size() > 2 else 1.6
	g.zoom_target = g.zoom
	g.S.velocity = Vector2.ZERO
	g.S.fuel = 1e6
	var now := Time.get_ticks_usec()
	if frame - at > 20:
		times.append((now - last) / 1000.0)
	last = now
	if todo[0] == "pop" and (frame - at) % 45 == 30:
		throw_ore()
	if frame - at >= (400 if todo[0] == "mined" else 60) + n * 5:
		root.get_texture().get_image().save_png("%s/%s_%d.png" % [args[0], todo[0], n])
		n += 1
		if n >= (int(args[3]) if args.size() > 3 else 1):
			times.sort()
			print("%s: %.1f ms, %d quads" % [todo[0], times[times.size() / 2], g.vworld.layer.drawn])
			times.clear()
			n = 0
			at = frame
			todo.remove_at(0)
			if todo.is_empty():
				quit()
				return false
			stage(todo[0])
	return false

func throw_ore():
	var g = game
	for i in range(10):
		var d := Vector2.from_angle(i * TAU / 10.0)
		g.rocks.spawn_ore(g.world(), g.S.player + Vector2(120, 0) + d * 30.0, [5, 1, 9, 21, 18][i % 5], [1, 5, 12][i % 3], d * 55.0)

func rock(p: Vector2, size: float, shape: int, type: int) -> Dictionary:
	var g = game
	var w: Dictionary = g.world()
	var rng := RandomNumberGenerator.new()
	rng.seed = shape * 97 + int(size)
	var r: Dictionary = g.rocks.add_rock(w, p, size, type, 2, 20, int(g.S.current), rng, false)
	r.shape = 0
	while g.vworld.variant(r) != shape:
		r.shape += 1
	r.spin = shape * 0.7
	r.spin_w = 0.05
	r.speed = 0.0
	return r

func stage(what: String):
	var g = game
	var w: Dictionary = g.world()
	var me := Vector2(-2600, 2200)
	g.S.player = me
	g.S.facing = 0.0
	w.rocks.clear()
	w.ore.clear()
	w.warships = []
	w.units = []
	var kinds := [5, 1, 2, 18, 7, 9, 21, 27, 3, 0]
	match what:
		"rocks":
			for k in range(10):
				rock(me + Vector2((k % 5 - 2) * 175.0, -110.0 if k < 5 else 130.0), 56.0, k, kinds[k])
			g.S.player = me + Vector2(0, 10)
		"sizes":
			var x := -420.0
			for s in [8.0, 14.0, 20.0, 28.0, 38.0, 52.0, 74.0]:
				rock(me + Vector2(x + s, -80), s, 3, 1)
				rock(me + Vector2(x + s, 110), s, 7, 5)
				x += s * 2.0 + 24.0
		"giant":
			var r := rock(me + Vector2(150, -30), 150.0, 7, 5)
			r.layers = [{"type": 7, "amount": 50, "hp": 1000.0}]
			rock(me + Vector2(-190, -130), 36.0, 2, 1)
		"ore":
			var i := 0
			for t in range(32):
				for c in range(3):
					w.ore.append({"p": me + Vector2((t % 8 - 4) * 70.0 + c * 21.0, (t / 8 - 2) * 62.0 + 20.0), "v": Vector2.ZERO, "type": t, "n": [1, 5, 12][c]})
				i += 1
			g.S.player = me + Vector2(0, 190)
		"pop":
			rock(me + Vector2(120, 0), 40.0, 0, 5)
		"mined":
			for k in range(6):
				var r := rock(me + Vector2((k % 3 - 1) * 190.0 + 40.0, -100.0 if k < 3 else 110.0), 56.0, [0, 2, 3, 4, 7, 8][k], kinds[k])
				r.hp = float(r.max) * [0.75, 0.5, 0.3, 0.15, 0.4, 0.6][k]
			g.S.player = me + Vector2(-330, 0)
		"field":
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for k in range(150):
				rock(me + Vector2(rng.randf_range(-620, 620), rng.randf_range(-440, 440)), rng.randf_range(14, 50), k % 10, kinds[k % 10])
			for k in range(80):
				w.ore.append({"p": me + Vector2(rng.randf_range(-450, 450), rng.randf_range(-300, 300)), "v": Vector2.ZERO, "type": kinds[k % 10], "n": 1 + k % 12})
	g.rocks.rebuild(int(g.S.current))
