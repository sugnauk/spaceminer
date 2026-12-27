extends SceneTree
## Dev tool: the living ground of wild country: tracks, parted grass, dens and
## who is about at that hour.
##   xvfb-run godot --path godot -s res://tools/alive_shot.gd -- out_dir BIOME HOUR stop[@zoom] ...
## BIOME: a key of src/planets/biomes.gd (its Nth site: savanna+2), or a site's
## key. HOUR: 0 to 24. Stops:
##   walk    you, with your own tracks behind you, on open ground
##   grass   you, on your way through the thickest grass
##   plants_walk, _run, _slide, _shots, _blast, _mech   what each leaves in the thickest of what grows
##   fox, herd, rest   the animals: a fox, the biggest herd, one lying down
##   den_burrow, den_mound, den_nest, den_lair   a home, with who lives there
##   trail   the animals' own path
##   bats    where they fly
##   see_KIND   the most of a kind together, wild (planets/quiet_life.gd) or kept
## WAIT=200: frames before each picture (a city lays its ground as you come).
## "bench" prints what a frame costs in scripts, with and without tracks and parting; "bench_plants"
## what the plants cost where most of them stand: nobody about, people walking, a blast. "bench_ground":
## what drawing the picture takes with nothing laid flat, and with nearly all of it.

var game: Node
var frame := 0
var out := "/tmp"
var land := "meadow"
var hour := 10.0
var stops: Array = []
var at := -1
var since := 0
var node
var z0 := 1.0
var look := Vector2.INF          # where the camera stays

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	land = a[1]
	hour = float(a[2])
	stops = Array(a.slice(3))
	root.size = Vector2i(1600, 900)
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func enter():
	var g = game
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.settings["ui_v192_card"] = true
	g.settings["foot_map"] = false
	g.ui.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	var key := land
	var nth := int(land.get_slice("+", 1)) if "+" in land else 0
	for one in g.sites.all():
		if bool(one.get("wild", false)) and load("res://src/planets/biomes.gd").key_of(one) == land.get_slice("+", 0):
			key = str(one.key)
			nth -= 1
			if nth < 0:
				break
	g.S.current = g.sites.planet_of(g.sites.site(key))
	g.S.play_time = fposmod(hour - g.routines.FIRST, 24.0) * g.routines.HOUR
	g.bhunts.auto = false            # no giant takes the place over
	g.sites.enter(key)
	print(key, " hour ", g.routines.hour())

func _go(p: Vector2):
	node.player.p = p
	node.cam = p
	look = p

## Walk there, as if by foot, so that everything that follows feet does.
func _walk(from: Vector2, to: Vector2):
	node.player.p = from
	var n := int(from.distance_to(to) / 3.0)
	for i in range(n + 1):
		node.player.p = from.lerp(to, float(i) / n)
		node.t += 0.03
		node.tracks.tick = 0.0
		node.tracks.step(0.03)
		if i == n - 24:
			node.cam = node.player.p
			look = node.player.p
	node.player.walk = 7.0
	node.player.moving = true
	node.player.face = (to - from).angle()

func _open_line(l: float) -> Array:
	var f = node.fauna
	for k in range(4000):
		var p: Vector2 = f._spot(120.0)
		var q := p + Vector2(l, l * 0.25)
		var good := true
		for i in range(12):
			var c := p.lerp(q, i / 11.0)
			good = good and f._ok(c, 12.0) and node.map.surf[node.Gen.idx(node.Gen.tile_of(c).x, node.Gen.tile_of(c).y)] == node.Gen.SURF_GROUND and not node.tracks.ground(c).is_empty()
		if good:
			return [p, q]
	return [node.player.p, node.player.p + Vector2(60, 0)]

func stage(s: String):
	var f = node.fauna
	var far := Vector2(0, 170)
	match s.get_slice("_", 0):
		"walk":
			var l := _open_line(230.0)
			var mid: Vector2 = l[0].lerp(l[1], 0.5) + Vector2(0, -34)
			_walk(l[0], mid)
			_walk(mid, l[1])
		"grass":
			var best := Vector2.ZERO
			var most := -1
			var soft: Array = node.map.flora.filter(func(e): return node.flora.kind_of(node.flora.SOFT, e[0]) != null)
			for e in soft:
				var n: int = soft.filter(func(q): return (q[1] as Vector2).distance_to(e[1]) < 60.0).size()
				if n > most and range(1, 9).all(func(k): return f._ok(e[1] + Vector2(0, k * 25.0), 14.0)) and f._ok(e[1], 12.0) and f._ok(e[1] - Vector2(60, 0), 10.0):
					most = n
					best = e[1]
			_walk(best - Vector2(90, 20), best)
		"plants":
			var p := _thick()
			var fl = node.flora
			var a := p - Vector2(150, 30)
			var b := p + Vector2(120, 20)
			_go(p + Vector2(0, 60))
			node.t += 30.0                   # what the last picture left has stood up
			match s.get_slice("_", 1):
				"walk", "run", "slide", "mech":
					var fast: float = {"walk": 100.0, "run": 200.0, "slide": 300.0, "mech": 120.0}[s.get_slice("_", 1)]
					var who := {"roll": 0.2 if "slide" in s else 0.0}
					for i in range(int(a.distance_to(b) / 5.0) + 1):
						node.t += 5.0 / fast
						node.player.p = a.lerp(b, i * 5.0 / a.distance_to(b))
						fl.tread(who, node.player.p, 1.0, "mech" in s)
					node.player.walk = 7.0
					node.player.moving = true
					node.player.face = (b - a).angle()
				"shots":
					node.player.p = a
					node.player.face = (b - a).angle()
					for i in range(3):
						var to := b + Vector2(60, (i - 1) * 60.0)
						node.bullets.append({"p": to, "o": a, "v": Vector2.ZERO, "life": 0.01, "dmg": 0.0, "player": true})
					node.view_rect = Rect2(a, b - a).abs().grow(300.0)
					fl.shots()
				"blast":
					node.player.p = p + Vector2(-130, 40)
					node.explode(p, true)
			look = p
		"den":
			var kind := s.get_slice("_", 1)
			if kind == "lair" and not f.homes.list.any(func(o): return o.kind == kind):
				var pack: Array = f.beasts.filter(func(a): return a.kind == "stalker")
				if pack.is_empty():
					for i in range(3):
						f._add("stalker", "", node.player.p + Vector2(200, 0), 40.0)
						pack.append(f.beasts[-1])
				for a in pack:
					a["hole"] = f.homes._settle(a)
			for o in f.homes.list:
				if o.kind == kind:
					_go(o.p + far)
					for a in f.beasts:
						if a.has("hole") and is_same(a.hole, o):
							a.merge({"hid": false, "deep": false, "act": "", "dive": false, "run": 0.0}, true)
							a.p = o.mouth + Vector2(node.rng.randf_range(-46, 46), node.rng.randf_range(4, 40))
					look = o.p
					return
			print("no ", kind)
		"see":
			var kind := s.trim_prefix("see_")
			var l: Array = (f.beasts + (node.pets.list if node.pets != null else [])).filter(func(a): return a.kind == kind)
			if l.is_empty():
				print("no ", kind)
				return
			var best: Dictionary = l[0]
			var most := -1
			for a in l:
				a.merge({"hid": false, "deep": false, "dive": false, "no_dive": 99.0}, true)
				var n: int = l.filter(func(b): return (b.p as Vector2).distance_to(a.p) < 120.0).size()
				if n > most:
					most = n
					best = a
			_go(best.p + Vector2(44, 40))
			node.calm = true                 # so that nothing runs from you
			look = best.p
			print(kind, " ", l.size(), " ", l.map(func(a): return str(f.frame(a) if a in f.beasts else node.pets.frame(a)).trim_prefix("vx_an_")))
		"fox", "herd", "rest":
			var l: Array = f.beasts.filter(func(a): return a.kind == "fox" if s == "fox" else a.kind in ["antler", "loper", "woolback", "tapir"])
			if l.is_empty():
				print("no ", s)
				return
			for a in l:
				a.merge({"hid": false, "deep": false, "dive": false, "no_dive": 99.0, "run": 0.0, "act": "", "p": a.p if s != "fox" else a.hole.mouth + Vector2(node.rng.randf_range(-60, 60), 40) if a.has("hole") else a.p}, true)
				if s == "rest":
					a.p = l[0].p + Vector2.from_angle(l.find(a) * 2.4) * 26.0 * sqrt(l.find(a))
					a.merge({"act": "rest", "lies": a != l[-1], "at": a.p, "at_t": 60.0, "going": false}, true)
			_go(l[0].p + {"fox": Vector2(170, 90), "rest": Vector2(0, 330)}.get(s, far))
			look = l[0].p
		"trail":
			var tk = node.tracks
			for i in range(tk.trails):
				if i > 12:
					var p: Vector2 = tk.multimesh.get_instance_transform_2d(i).origin
					_go(p + far)
					look = p
					return
		"bats":
			_go(f.homes.roost + Vector2(0, 60))

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 20:
		enter()
	if frame < 40:
		return false
	if node == null:
		node = game.scenes.mode_node
		if node == null:
			return false
		z0 = node.zoom
		node.hud.visible = false
		node.pfly = null
		node._dev_storm = 0.0
	since += 1
	game.ui.visible = false
	if look != Vector2.INF and node != null:
		node.cam = look
		node.cam_rate = 0.0
	if at >= 0 and since == 4:
		RenderingServer.render_loop_enabled = true
	if at >= 0 and since < maxi(18, int(OS.get_environment("WAIT"))):
		return false
	if at >= 0:
		root.get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out, land.replace("+", ""), str(int(hour)), str(stops[at]).replace("@", "_")])
		RenderingServer.render_loop_enabled = false
	at += 1
	since = 0
	if at < stops.size() and str(stops[at]).begins_with("bench"):
		if str(stops[at]) == "bench":
			bench()
		elif str(stops[at]) == "bench_ground":
			bench_ground()
		else:
			bench_plants()
		at += 1
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	var s := str(stops[at])
	node.zoom = z0 * (float(s.get_slice("@", 1)) if "@" in s else 1.0)
	stage(s.get_slice("@", 0))
	return false

## Where most of what bends stands together, on ground you can walk.
func _thick() -> Vector2:
	var best: Vector2 = node.player.p
	var most := -1
	var soft: Array = node.map.flora.filter(func(e): return node.flora.kind_of(node.flora.SOFT, e[0]) != null)
	for e in soft:
		var n: int = soft.filter(func(q): return (q[1] as Vector2).distance_to(e[1]) < 110.0).size()
		if n > most and node.fauna._ok(e[1], 12.0):
			most = n
			best = e[1]
	return best

func bench_ground():
	RenderingServer.render_loop_enabled = true
	for turn in range(3):
		for flat in [false, true]:
			node.t += 40.0
			if flat:
				node.flora.lay(look, look, 700.0, 0.95)
			node.flora.draw(node.vox)
			node.vox.queue.clear()
			RenderingServer.force_draw()
			var t0 := Time.get_ticks_usec()
			for i in range(12):
				RenderingServer.force_draw()
				root.get_texture().get_image()
			print("%s: %.1f ms to draw (laid_k %s)" % ["flat" if flat else "standing", (Time.get_ticks_usec() - t0) / 12000.0, node.water.mat.get_shader_parameter("laid_k")])

func bench_plants():
	var p := _thick()
	_go(p)
	node.view_rect = Rect2(p - Vector2(480, 270), Vector2(960, 540))
	var fl = node.flora
	fl.draw(node.vox)
	var seen: Array = node.map.flora.filter(func(e): return node.view_rect.has_point(e[1]))
	print("plants in view %d, of them soft %d, on the map %d" % [seen.size(), seen.filter(func(e): return fl.kind_of(fl.SOFT, e[0]) != null).size(), node.map.flora.size()])
	var crowd: Array = []
	for i in range(12):
		crowd.append({"p": p, "dead": false})
	for part in ["nobody", "walkers", "blasts"]:
		node.npcs = [] if part == "nobody" else crowd
		var best := INF
		for turn in range(5):
			var spent := 0
			for i in range(200):
				node.t += 0.016
				for k in range(crowd.size()):
					crowd[k].p = p + Vector2.from_angle(k + node.t * 0.7) * (60.0 + 14.0 * k)
				if part == "nobody":
					node.player.p = p + Vector2(0, 900)
				else:
					node.player.p = p + Vector2.from_angle(node.t * 2.0) * 70.0
				var t0 := Time.get_ticks_usec()
				if part == "blasts" and i % 60 == 0 and fl.has_method("struck"):
					fl.struck(p, 90.0)
				fl.draw(node.vox)
				spent += Time.get_ticks_usec() - t0
				node.vox.queue.clear()
			best = minf(best, spent / 200000.0)
		print("%s: %.3f ms a frame" % [part, best])
	if fl.has_method("struck"):
		for r in [90.0, 200.0]:
			var t0 := Time.get_ticks_usec()
			fl.struck(p, r)
			print("a blast %d wide, once: %.2f ms" % [r, (Time.get_ticks_usec() - t0) / 1000.0])

func bench():
	var l := _open_line(230.0)
	_go(l[0])
	for part in ["tracks", "feet", "homes"]:
		var t := Time.get_ticks_usec()
		for i in range(300):
			node.player.p = l[0].lerp(l[1], i / 300.0)
			node.t += 0.016
			match part:
				"tracks":
					node.tracks.step(0.016)
				"feet":
					node.flora._feet()
				"homes":
					node.fauna.homes.tick_on(0.016)
					for a in node.fauna.beasts:
						node.fauna.homes.step(a, 0.016)
		print("%s: %.3f ms a frame" % [part, (Time.get_ticks_usec() - t) / 300000.0])
