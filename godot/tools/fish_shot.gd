extends SceneTree
## Dev tool: space fishing (careers/fishing.gd) in the running game.
##   xvfb-run godot --path godot -s res://tools/fish_shot.gd -- out_dir water[:view[:fish[:hull]]] ... [zoom=1.5] [size=1600x900]
## page:log|box|orders|tackle[:fish] is the angler's log. "touch" for the phone's layout.
## views: shoal (just the fish), drift, bite, run, reel, landed. water: a key
## of WATERS.

var game: Node
var frame := 0
var out := "/tmp/fish"
var shots: Array = []
var zoom := 1.5
var n := 0
var size := Vector2i(1600, 900)
var touch := false

func _initialize():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("zoom="):
			zoom = float(a.substr(5))
		elif a.begins_with("size="):
			size = Vector2i(int(a.substr(5).get_slice("x", 0)), int(a.get_slice("x", 1)))
		elif a == "touch":
			touch = true
		elif "/" in a:
			out = a
		else:
			shots.append(a.split(":"))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = size
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		root.size = size
		if touch:
			g.set_touch(true)
		g.S = g.new_state(true)
		g.rebuild_all()
	if frame < 50:
		return false
	var q: Array = Array(shots[0])
	if q[0] == "page":
		return _page(q)
	var water: String = q[0]
	var view: String = q[1] if q.size() > 1 else "reel"
	var f = g.fishing
	if n == 0:
		if q.size() > 3 and q[3] != "":
			for i in range(g.db.hulls.size()):
				if str(g.db.hull(i).key) == q[3]:
					g.S.hull_owned.append(i)
					g.S.hull_id = i
			g.rebuild_all()
		f._to("")
		f.on = {}
		f.here = {}
		for k in f.Data.FISH:
			if f.Data.FISH[k].water == water:
				f.st().log[k] = [2, 1.0, 0.0]
		for i in range(g.db.planets.size()):
			if (f.water_of(i) == water) or (water == "wreck" and i == 4):
				if i != int(g.S.current):
					g.travel(i)
				break
		var s: Dictionary = {}
		for x in f.shoals(int(g.S.current)):
			if x.water == water:
				s = x
				break
		var angle := -0.5
		g.S.player = (s.p as Vector2) + Vector2(-150, 85)
		g.S.velocity = Vector2.ZERO
		g.S.facing = angle
		f._fill(s)
		var key: String = q[2] if q.size() > 2 and q[2] != "" else f._kinds(water)[2]
		var fish: Dictionary = {"k": key, "p": s.p, "a": 0.3, "goal": s.p, "t": 0.0, "beat": 1.0, "bend": 0.2, "wary": 0.0, "z": 0.0, "size": 0.7, "fast": 1.0}
		if not f.shadow.is_empty() and f.shadow.k == key:
			fish = f.shadow
		elif view != "shoal":
			f.fish.append(fish)
		for i in range(60):
			f._school(1.0 / 20.0)
		if view != "shoal":
			f.boom = 1.0
			f.lure = (s.p as Vector2) + Vector2(70, -30)
			f.on = fish
			fish.p = f.lure - Vector2(20, -8)
			fish.a = -0.4
			if view == "drift":
				f._to("drift")
				f.on = {}
			elif view == "bite":
				f._to("bite")
			else:
				f._hook()
				f.stam = 0.6
				if view == "landed":
					f._land()
	g.zoom = zoom
	g.zoom_target = zoom
	if view == "run":
		f.run_t = -0.4
		f.strain = 0.74
	elif view == "reel":
		f.run_t = 3.0
		f.strain = 0.58
		f.side = 0.0
	elif view == "bite":
		f.t = 0.0
	elif view == "drift":
		f.t = 0.0
	n += 1
	if n >= 14:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, "_".join(q)])
		n = 0
		shots.pop_front()
		if shots.is_empty():
			quit()
			return true
	return false

## The angler's log, with a few things in it.
func _page(q: Array) -> bool:
	var g = game
	var f = g.fishing
	if n == 0:
		f.stop()
		f.phase = ""
		g.S.credits = 9000
		var i := 0
		for k in f.Data.FISH:
			i += 1
			var d: Dictionary = f.Data.FISH[k]
			f.st().log.erase(k)
			if i % 4 != 0 and i % 7 != 0 or k == "rime":
				f.st().log[k] = [9 - 2 * int(d.rank), lerpf(d.kg[0], d.kg[1], 0.8), 0.0]
		f.st().box = [["sprat", 1.2], ["pike", 31.0], ["squid", 8.2], ["crab", 11.0], ["silkfin", 1.9], ["lamper", 40.0], ["carp", 3.0], ["biter", 4.1]]
		f.st().lures = ["spoon", "ice"]
		var w = load("res://src/ui/win_fishing.gd")
		if q[1] == "map":
			f.chart(int(g.S.current), g.S.player, 1.0e6)
			g.ui.open("local")
			n += 1
			return false
		w.tab = q[1]
		w.open = q[2] if q.size() > 2 else ""
		g.ui.open("fishing")
	n += 1
	if n >= 40:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, "_".join(q)])
		n = 0
		shots.pop_front()
		if shots.is_empty():
			quit()
			return true
	return false
