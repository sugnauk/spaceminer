extends SceneTree
## Dev tool: the air of many places in one run (src/art/air.gd): each spot is
## drawn with Atmosphere off and then full, from the same standpoint.
##   godot --path godot -s res://tools/air_shot.gd -- <out dir> <spot> [spot ...] [--full] [--time] [--quiet] [--boom]
## A spot: home:<room key>[:zoom] (home base, every room built: core,
## quarters, workshop, armoury, hydro, trophy, hire, obs, paint, cargo ...),
## home:deck / home:out (aboard or beside your ship), hangar[:<station style>],
## aboard (your ship in flight), or a jump of developer
## mode, <cat>/<key>[@<x>,<y>][:zoom] (place/station:3 ...;
## src/core/dev_jump.gd), standing at that tile if one is given.
## wild:<biome>[@x,y] (wild:jungle; src/planets/biomes.gd), in clear weather.
## Writes <spot>_off.png and <spot>.png; --full only the second. --time also
## prints how long a frame takes in each (software renderer: compare only).
## --quiet: as if you had stood still for a while (the HUD fades).
## --boom: a grenade goes off beside you as the picture is taken.
## Run under xvfb-run.

var WAIT := 60                 # (--wait=n) frames a place gets to settle
var game: Node
var out := "/tmp/air"
var spots: Array = []
var only_full := false
var timed := false
var quiet := false
var boom := false
var frame := 0
var at := -1
var step := 0
var node
var clock := 0
var tile = null                # where to stand, once the place is open

func _initialize():
	for a in OS.get_cmdline_user_args():
		match a:
			"--full": only_full = true
			"--time": timed = true
			"--quiet": quiet = true
			"--boom": boom = true
			_:
				if a.begins_with("--wait="):
					WAIT = int(a.get_slice("=", 1))
				elif a.begins_with("/"):
					out = a
				else:
					spots.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func scene_now():
	var g = game
	if g.exchange.node != null and is_instance_valid(g.exchange.node):
		return g.exchange.node
	return g.scenes.mode_node

func begin(g):
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	for k in ["nomad", "forge", "kestrel"]:
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.hull(i).key) == k:
				g.S.hull_owned.append(i)
				if k == "nomad":
					g.S.hull_id = i
	g.home.take_new()
	g.home.cells()
	g.S.credits = 1e7
	for k in ["hydro", "trophy", "hire", "obs", "paint", "storage", "range"]:
		g.home.buy(k)
	g.home.st().arm = {"wall": 4, "pod": 4}
	for k in ["rifle", "smg", "revolver", "machpistol", "pistol"]:
		g.home.guns().append({"key": k})

func name_of(s: String) -> String:
	return s.replace("/", "_").replace(":", "_").replace("@", "_").replace(",", "_")

func enter(g, s: String):
	var zoom := 1.0
	tile = null
	if s.begins_with("home:"):
		var b := s.split(":")
		if b.size() > 2:
			zoom = float(b[2])
		var wi: int = g.base.base_wi()
		if g.exchange.node == null or not is_instance_valid(g.exchange.node) or g.exchange.node.get("rooms") == null:
			g.travel(wi)
			g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
		node = scene_now()
		if b[1] == "deck":
			node.player.p = node.ship.tile(node.ship.cc, node.ship.deck * 0.55)
		elif b[1] == "out":
			node.player.p = node.ship.ramp_foot() + Vector2(0, 6.0 * node.T)
		else:
			var r: Dictionary = node.first_room(b[1])
			node.player.p = node.at(r, float(r.rect.size.x) * 0.5, float(r.rect.size.y) * 0.62)
	elif s.begins_with("hangar") or s.begins_with("aboard"):
		if g.exchange.node != null and is_instance_valid(g.exchange.node):
			g.exchange._unmount()
		if s.begins_with("hangar"):
			var o := {"wi": int(g.S.current), "bay": 1, "label": "HANGAR", "sub": ""}
			if ":" in s:
				o["region"] = s.get_slice(":", 1)
			g.exchange._swap(g.exchange.HANGAR, o)
		else:
			g.aboard.enter({})
	else:
		var z := s.split(":")
		if z.size() > 1 and z[-1].is_valid_float() and "." in z[-1]:
			zoom = float(z[-1])
			s = s.substr(0, s.length() - z[-1].length() - 1)
		if "@" in s:
			var xy := s.get_slice("@", 1).split(",")
			tile = Vector2(float(xy[0]), float(xy[1]))
			s = s.get_slice("@", 0)
		var c := [s.get_slice("/", 0), s.substr(s.find("/") + 1)]      # a key may have a / of its own
		if g.scenes.in_mode():
			g.scenes._unmount()
		if g.exchange.node != null:
			g.exchange.step_out()
		g.visible = true
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings["dev_mode"] = true
		g.settings["dev_god"] = true
		g.settings["dev_test"] = true
		g.ui.front.mode = ""
		g.ui.front.back = ""
		node = null
		if s.begins_with("wild:"):
			for one in g.sites.all():
				if str(one.kind) != "city" and load("res://src/planets/biomes.gd").key_of(one) == s.trim_prefix("wild:"):
					g.S.current = g.sites.planet_of(one)
					print(s, " ", one.key, " ", one.kind)
					g.sites.enter(str(one.key), 0, {})
					break
			node = scene_now()
			return
		print("jump ", s, " ", g.devmode.jump.go({"cat": c[0], "key": c[1], "tier": 0, "kit": "auto"}))
		node = scene_now()
	if node != null and zoom != 1.0 and node.get("ZOOM") != null and not node.get_script().get_script_constant_map().has("ZOOM"):
		node.ZOOM = float(node.ZOOM) * zoom

func snap(suffix: String):
	root.get_texture().get_image().save_png(out.path_join(name_of(spots[at]) + suffix + ".png"))

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		return false
	if frame == 40:
		begin(g)
		return false
	if at < 0 or step > (WAIT + 26):
		at += 1
		step = 0
		if at >= spots.size():
			quit()
			return true
		g.settings["air"] = "full" if only_full else "off"
		enter(g, spots[at])
		return false
	step += 1
	if g.get("entrances") != null and step > 10:
		g.entrances.stop()               # no arrival film
	if step < 20:                       # a jump may still be opening its scene
		var now = scene_now()
		if now != null:
			node = now
	if step == 20 and tile != null and node != null:
		node.player.p = tile * 24.0
		if "cam" in node:
			node.cam = node.player.p
	if node != null and spots[at].begins_with("wild:") and node.get("wx") is Dictionary and node.wx.has("strength"):
		node.wx.strength = 0.0
	if quiet and node != null and node.get_node_or_null("Air") != null:
		node.get_node("Air").idle = 99.0
	if step == WAIT - 10:
		clock = Time.get_ticks_usec()
	if boom and node != null and node.has_method("explode") and step in [WAIT - 3, WAIT + 23]:
		node.explode(node.player.p + Vector2(110, -20), false, 64.0, 0.0)
	if step == WAIT:
		if timed:
			print("%s off %.1f ms" % [spots[at], (Time.get_ticks_usec() - clock) / 10000.0])
		if only_full:
			step = WAIT + 26
			snap("")
			return false
		snap("_off")
		g.settings["air"] = "full"
	if step == WAIT + 10:
		clock = Time.get_ticks_usec()
	if step == WAIT + 20:
		if timed:
			print("%s full %.1f ms" % [spots[at], (Time.get_ticks_usec() - clock) / 10000.0])
	if step == WAIT + 26:
		snap("")
	return false
