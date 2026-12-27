extends SceneTree
## Dev tool: many screenshots of your home base or a hangar in one run.
##   xvfb-run godot --path godot -s res://tools/base_tour.gd -- out_dir base full room:x:y:zoom ...
##   xvfb-run godot --path godot -s res://tools/base_tour.gd -- out_dir hangar HULL far:x:y:zoom ...
## base: add "+SYSTEM" to stand in another location's base (full+2 the ice
## one, +1 the clans', +20 the outlaws'). "full" buys every room first ("start" = a new base, "station" = a mining station you own); a stop is a
## room key and room tiles. hangar: HULL is a hull key ("-" = the starter)
## and x, y are deck tiles; add "home" to the hull (skiff+home) for your own
## hangar. claim: "own" is your own claim with every module on it, or give a
## site key (drywell, greenfall), or a wild site by kind and ground style
## (camp+snow, cave+glass, ore+meadow), or a site of a biome (biome-jungle,
## see src/planets/biomes.gd); x and y are map tiles,
## or water:N:rows for the Nth longest stream (rows south of its middle). zoom multiplies the on-foot zoom. Only the frames it saves are
## rendered, so a stop costs a few seconds on a software renderer.
## In a base a fifth part opens the ship editor (workshop:9:6.8:.9:edit, or
## a system: engine, guns, mods; a sixth turns that many ships on).
## "holoN" there instead runs the workshop's hologram on by N seconds
## (workshop:7:6:.9:holo4).
## The first few stops still show the loading screen: put some to spare first.
## Prints the models' graphics memory at the end. Add "bench" to print frame times.

const SHIPS := ["nomad", "forge", "kestrel", "packhorse"]

var game: Node
var frame := 0
var out := "/tmp"
var mode := "base"
var what := "full"
var stops: Array = []
var at := -1
var since := 0
var node
var bench := false
var z0 := 1.0
var t0 := 0
var t1 := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	mode = args[1]
	what = args[2]
	for a in args.slice(3):
		if a == "bench":
			bench = true
		else:
			stops.append(a.split(":"))
	root.size = Vector2i(1600, 900)
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func hull_i(key: String) -> int:
	for i in range(game.db.data.HULLS.size()):
		if str(game.db.hull(i).key) == key:
			return i
	return 0

func enter():
	var g = game
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.ui.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	if mode == "claim":
		var key := what
		if what == "own":
			for w in range(g.db.planets.size()):
				if g.outposts.ptype(w) in ["desert", "rocky", "temperate"] and w != g.db.capital_planet(g.db.system_of(w)):
					g.S.current = w
					break
			key = g.outposts.dev_full(int(g.S.current))
		elif key.begins_with("biome-"):
			for one in g.sites.all():
				if str(one.kind) != "city" and load("res://src/planets/biomes.gd").key_of(one) == key.trim_prefix("biome-"):
					key = str(one.key)
					break
			g.S.current = g.sites.planet_of(g.sites.site(key))
		elif "+" in key:
			var q := key.split("+")
			for one in g.sites.all():
				if bool(one.get("wild", false)) and str(one.kind) == q[0] and str(one.ground) == q[1]:
					key = str(one.key)
					break
			g.S.current = g.sites.planet_of(g.sites.site(key))
		if not g.sites.site(key).is_empty() and what != "own":
			g.S.current = g.sites.planet_of(g.sites.site(key))     # its own makers and gun house
		g.sites.enter(key, 0, {"spot": "plot"} if what == "own" else {})
		return
	if mode == "hangar":
		var q := what.split("+")
		if q[0] != "-":
			g.S.hull_id = hull_i(q[0])
			g.S.hull_owned.append(g.S.hull_id)
		var o := {"wi": int(g.S.current), "bay": 1, "label": "DEV HANGAR", "sub": ""}
		if q.size() > 1:
			o["home"] = true
		g.exchange._swap(g.exchange.HANGAR, o)
		return
	var wh := what.split("+")
	if wh.size() > 1 and mode == "base":
		g.base.st().wi = g.universe.station_planet(int(wh[1]))
		what = wh[0]
	if what == "full":
		g.S.credits = 1e6
		for k in SHIPS:
			g.S.hull_owned.append(hull_i(k))
		g.S.hull_id = hull_i("nomad")
		g.home.take_new()
		g.home.cells()
		for k in ["range", "paint", "storage", "storage", "ore", "hydro", "trophy", "hire", "obs"]:
			g.home.buy(k)
		g.home.st().arm = {"wall": 3, "pod": 3}
	var wi: int = g.base.base_wi()
	if what == "station":
		wi = 1
		g.colonies.colony(wi).stage = 1
		g.colonies.colony(wi).template = "mining"
	g.travel(wi)
	g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": what != "station", "label": "HOME BASE", "sub": ""})

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 20:
		enter()
	if frame < 40:
		return false
	if node == null:
		node = game.scenes.mode_node if mode == "claim" else game.exchange.node
		if node == null:
			return false                # still loading
		z0 = node.ZOOM if mode == "base" else node.zoom
		node.hud.visible = false
		if mode == "claim":
			node._dev_storm = 0.0       # clear weather
	since += 1
	if at >= 0 and since == 1 and stops[at].size() > 4 and str(stops[at][4]).begins_with("holo"):
		for i in range(int(float(stops[at][4].trim_prefix("holo")) * 20.0)):
			node.editor_holo.step(0.05, node.editor_holo.position, node.editor_holo.table)
	elif at >= 0 and since == 1 and stops[at].size() > 4:
		node.open_modal(node.ShipEditor.new(game, node))
		game.S.owned.engine = [0, 1, 3]
		if stops[at].size() > 5:
			node.modal.turn(int(stops[at][5]))
		if stops[at][4] != "edit":
			node.modal.choose(stops[at][4])
		node.modal.built = 3.0
	if at >= 0 and since == 4:
		RenderingServer.render_loop_enabled = true
		t0 = Time.get_ticks_usec()
	if at >= 0 and bench and since == 27:
		t1 = Time.get_ticks_usec()      # the ground is baked by now
	if at >= 0 and since < (50 if bench else (16 if mode == "claim" else 7)):
		return false
	if at >= 0:
		var n: String = "%s_%s" % [mode if mode != "claim" else what.replace("+", "_"), "_".join(stops[at])]
		if bench or at == stops.size() - 1:
			var mb := 0.0
			for nm in node.vox.sprites:
				var s0 = node.vox.sprites[nm]
				if s0 is Dictionary and s0.has("tex"):
					mb += float(s0.w) * float(s0.h) * (float(s0.get("depth", 0)) + 1.0) / 1.0e6
			print("%s  models loaded: %.0f MB of graphics memory in the desktop game, %.0f in a browser" % [n, mb * 4.0, mb])
		if bench:
			print("%s  %.1f ms a frame once settled, %.1f while the ground bakes, %d quads" % [n, (Time.get_ticks_usec() - t1) / 23000.0, (t1 - t0) / 23000.0, node.vox.drawn])
		root.get_texture().get_image().save_png("%s/%s.png" % [out, n])
		RenderingServer.render_loop_enabled = false
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	var s: PackedStringArray = stops[at]
	var p := Vector2(float(s[1]), float(s[2]))
	if mode != "claim":
		node.player.seated = false
	if mode == "claim" and s[0] == "water":        # water:N:rows: the bank of the Nth longest gully
		var runs: Array = node.map.get("gullies", []).duplicate()
		runs.sort_custom(func(a, b): return a.size() > b.size())
		var run: Array = runs[mini(int(p.x), runs.size() - 1)]
		p = Vector2(run[run.size() / 2]) + Vector2(0.5, p.y)
	node.player.p = node.at(node.first_room(s[0]), p.x, p.y) if mode == "base" else p * node.T
	if mode == "base":
		node.ZOOM = z0 * float(s[3])
	else:
		node.zoom = z0 * float(s[3])
		if mode == "hangar":
			node.zoom_now = node.zoom
	node.cam = node.player.p
	node.baked_scale = Vector2.ZERO
	return false
