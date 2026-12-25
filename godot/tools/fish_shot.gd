extends SceneTree
## Dev tool: the wild animals of space (flight/space_life.gd) in the running game.
##   xvfb-run godot --path godot -s res://tools/fish_shot.gd -- out_dir view:animal[:hull] ... [zoom=1.5] [size=1600x900] [touch]
## views: herd (going about its business), visit (a slow ship gets looked at),
## flee, hunt (you are shooting it), tell, go (its attack; :1 picks another
## one), body, deep (a giant below you), map, codex:thr_wild_ice.

var game: Node
var frame := 0
var out := "/tmp/fish"
var shots: Array = []
var zoom := 1.5
var n := 0
var size := Vector2i(1600, 900)
var touch := false
var a := {}                 # the animal in the picture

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
	if n == 0:
		_stage(q)
	if q[0] in ["map", "codex"]:
		n += 1
		return _snap(q) if n >= 40 else false
	var f = g.life
	g.zoom = zoom
	g.zoom_target = zoom
	if g.combat.flag_hp() < g.combat.flag_max() * 0.7:
		g.S.flag_hp = g.combat.flag_max()
	match str(q[0]):
		"hunt":
			g.bot_fire = true
			a.hp = maxf(float(a.hp), float(a.max) * 0.55)
		"tell":
			a.mad = 9.0
			a["do"] = "tell"
			a.dt = minf(float(a.dt), 0.5)
	n += 1
	return _snap(q) if n >= (30 if q[0] == "hunt" else 7) else false

func _snap(q: Array) -> bool:
	root.get_texture().get_image().save_png("%s/%s.png" % [out, "_".join(q)])
	game.bot_fire = false
	n = 0
	shots.pop_front()
	if shots.is_empty():
		quit()
		return true
	return false

func _stage(q: Array):
	var g = game
	var f = g.life
	if q[0] == "codex":
		for k in g.codex.by_key:
			if str(k).begins_with("thr_wild"):
				g.codex.discover(k, true)
		g.codex.ui_cat = "threats"
		g.codex.ui_entry = q[1]
		g.ui.open("codex")
		return
	if q[0] == "map":
		f.homes.clear()
		f.chart(int(g.S.current), g.S.player, 1.0e6)
		g.ui.open("local")
		return
	var k: String = q[1]
	var d: Dictionary = f.Data.KINDS[k]
	if q.size() > 2 and q[2].length() > 1:
		for i in range(g.db.hulls.size()):
			if str(g.db.hull(i).key) == q[2]:
				g.S.hull_owned.append(i)
				g.S.hull_id = i
		g.rebuild_all()
	f.clear()
	for i in range(g.db.planets.size()):
		if f.water_of(i) == d.water or (d.water == "wreck" and i == 4):
			if i != int(g.S.current):
				g.travel(i)
			break
	f.wi_was = int(g.S.current)
	f.homes.clear()
	g.rocks.ensure(int(g.S.current))
	g.rocks.rebuild(int(g.S.current))
	var at := Vector2.ZERO
	for h in f.about(int(g.S.current)):
		if h.water == d.water or at == Vector2.ZERO:
			at = h.p
			if h.water == d.water and not str(h.id).ends_with(":g"):
				break
	var giant := int(d.rank) == 3
	f.homes[int(g.S.current)] = []      # only the ones placed here
	for i in g.ui.note_items:
		if is_instance_valid(i[0]):
			i[0].queue_free()
	g.ui.note_items.clear()
	g.S.player = at + Vector2(-170 if giant else -115, 55)
	for r in g.rocks.query(int(g.S.current), g.S.player, 60.0):
		r.p += ((r.p as Vector2) - (g.S.player as Vector2)).normalized() * 90.0
	g.rocks.rebuild(int(g.S.current))
	g.S.velocity = Vector2.ZERO
	g.S.facing = -0.3
	var h := {"p": at, "water": d.water, "giant": k if giant else "", "id": "shot", "list": [], "met": true}
	f.rng.seed = 11
	if not giant:
		for x in f._kinds(d.water):
			for j in range(int(f.Data.KINDS[x].shoal)):
				h.list.append(f.make(x, at + Vector2.from_angle(j * 2.4 + 0.7 * h.list.size()) * (50.0 + 26.0 * j)))
	a = f.make(k, at + Vector2(40, -20))
	a.size = 0.7
	a.a = 2.6
	h.list.append(a)
	f.herds = {"shot": h}
	for i in range(80 if q[0] in ["herd", "visit"] else 1):
		f._live(h, a, g.S.player, false, 0.0)
		for x in h.list:
			if not is_same(x, a) or q[0] == "herd":
				f._live(h, x, g.S.player, false, 0.05)
	match str(q[0]):
		"visit":
			for i in range(h.list.size()):
				h.list[i].p = (g.S.player as Vector2) + Vector2.from_angle(i * 1.1) * (75.0 + 9.0 * i)
				h.list[i].a = i * 1.1 + PI
				h.list[i].goal = g.S.player
				h.list[i].t = 9.0
		"flee":
			f.startle(g.S.player, 900.0)
			for i in range(14):
				for x in h.list:
					f._live(h, x, g.S.player, false, 0.05)
		"hunt", "tell", "go":
			a.z = 0.0
			a.p = at + Vector2(60, -30)
			f._anger(a, 60.0)
			a.n = int(q[2]) if q.size() > 2 and q[2].length() == 1 else 0
			a.a = ((g.S.player as Vector2) - (a.p as Vector2)).angle()
			a.dir = Vector2.from_angle(a.a)
			a.hp = float(a.max) * 0.62
			if q[0] == "go":
				a["do"] = "go"
				a.dt = 0.0
				f._strike(a, f.how(a), g.S.player)
				for i in range({"bolts": 9, "rings": 9, "embers": 6}.get(f.how(a), 0)):
					f._step_haz(0.05)
		"deep":
			a.z = -95.0
			a.p = (g.S.player as Vector2) + Vector2(60, -20)
		"body":
			a.hits = 3
			f.hurt(h, a, 1.0e9, a.p)
