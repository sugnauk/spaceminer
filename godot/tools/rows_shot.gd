extends SceneTree
## Dev tool: the low cover along the ways through contract sites
## (site_furnish.gd rows()), several sites in one run, you beside a piece with
## somebody to shoot at.
##   xvfb-run -a godot --path godot --fixed-fps 60 -s res://tools/rows_shot.gd -- out_dir kind:seed:pick[:zoom[:x,y]] [...]
## kind: land.<type>[.<plan>] for a planet (devmode.jump keys: land.clear.ford,
## land.assault); there zoom is the scene's own (1.0 to 1.8) and pick can be
## "door", a yard's door with you in front of it. Or a job type (site_shot.gd), or a key of tests/moves_probe.gd with
## "/" and "+" for ":" (foot/deep+hulk/riot, war/rust). pick: which piece, best view first, or "map".
## zoom: 0.4 to 0.7 shows more of the place, without the HUD; x,y is what it
## is centred on (printed by an earlier run: the same view of another build).

const Probe := preload("res://src/tests/moves_probe.gd")

var game: Node
var frame := 0
var out := "/tmp/rows"
var stops: Array = []
var at := -1
var since := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	stops = a.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
	# no screen over a planet: it shows itself again every frame, so at the last moment
	RenderingServer.frame_pre_draw.connect(func():
		if at >= 0 and at < stops.size() and str(stops[at]).begins_with("land."):
			game.ui.visible = false
			for c in root.find_children("*", "CanvasLayer", true, false):
				if game.scenes.mode_node != null and not c.is_ancestor_of(game.scenes.mode_node):
					c.visible = false)

func _board(q: PackedStringArray):
	var g = game
	if q[0].begins_with("land."):
		var god: bool = g.settings.get(g.devmode.KEY, false) == true
		g.settings[g.devmode.KEY] = true
		g.settings[g.saver.TEST] = true         # never your own save
		seed(int(q[1]))
		g.ground.rng.seed = int(q[1])
		g.devmode.jump.go({"cat": "foot", "key": "land:" + q[0].trim_prefix("land.").replace(".", "/"), "tier": 3, "kit": "late", "by_day": true})
		g.settings[g.devmode.KEY] = god
		return
	g.S = g.new_state(true)
	g.rebuild_all()
	g.ui.menu = false
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	if "/" in q[0]:
		Probe.enter(g, q[0].replace("+", ":"), 3, int(q[1]))
		return
	var m: Dictionary = g.ground.make_offer(false)
	for k in ["run", "named", "mtwist", "offer", "optional", "ob"]:
		m.erase(k)
	m.merge({"type": q[0], "foe": "guard" if q[0] in ["core", "vault"] else "bandit", "tier": 3, "seed": int(q[1]), "wi": int(g.S.current)}, true)
	g.ground.st().active = m
	g.ground.board()

func _place(q: PackedStringArray):
	var room = game.scenes.mode_node
	if room.get("map") is Dictionary:
		_ground(room, q)
		return
	if q[2] == "map":
		room.overview = float(q[3]) if q.size() > 3 else 0.32
		return
	if q.size() > 3:
		room.overview = float(q[3])
		game.ui.offset = Vector2(9999, 0)     # it shows itself again every frame
	if q.size() > 4:
		room.overview_at = Vector2(float(q[4].split(",")[0]), float(q[4].split(",")[1]))
		room.player.p = room.clear_spot(room.overview_at)
		return
	var best: Array = []
	for r: Rect2 in room.covers:
		if room.vaults.tall(r) < 4.0 or room.vaults.tall(r) > room.vaults.HIGH:
			continue
		var c := r.get_center()
		var view := Rect2(c - Vector2(190, 100), Vector2(380, 180))
		var n: int = 2 * room.covers.filter(func(o): return view.has_point((o as Rect2).get_center()) and room.vaults.tall(o) >= 4.0 and room.vaults.tall(o) <= room.vaults.HIGH).size()
		n += 2 * room.enemies.filter(func(e): return (e.p as Vector2).distance_to(c) < 280.0 and room.los(c, e.p)).size()
		best.append([n, c, r])
	best.sort_custom(func(x, y): return x[0] > y[0] or x[0] == y[0] and x[1].x < y[1].x)
	var it: Array = best[mini(int(q[2]) * 4, best.size() - 1)]
	var foes: Array = room.enemies.filter(func(e): return room.los(it[1], e.p))
	foes.sort_custom(func(x, y): return (x.p as Vector2).distance_to(it[1]) < (y.p as Vector2).distance_to(it[1]))
	var d := Vector2.UP if foes.is_empty() else ((foes[0].p as Vector2) - (it[1] as Vector2)).normalized()
	room.overview_at = it[1]
	print("VIEW %s:%s %d,%d" % [q[0], q[1], it[1].x, it[1].y])
	room.player.p = room.clear_spot((it[1] as Vector2) - d * 30.0)
	room.aim = d
	room.player.face = d.angle()

## Fewer things in the way: every layer over the place out of sight. The
## place's own panels stay.
func _bare(n: Node):
	for c in n.get_children():
		if c is CanvasLayer and not c.is_ancestor_of(game.scenes.mode_node) and c.layer > 0:
			c.visible = false
		else:
			_bare(c)

func _ground(room, q: PackedStringArray):
	room._dev_storm = 0.0
	room.zoom = float(q[3]) if q.size() > 3 else 1.3
	var p: Vector2 = room.map.boss_p
	if q.size() > 4:
		p = Vector2(float(q[4].split(",")[0]), float(q[4].split(",")[1]))
	elif q[2] == "door" and not room.doorways.list.is_empty():
		var d: Dictionary = room.doorways.list[0]
		p = (d.p as Vector2) - (((room.map.yards[0].p as Vector2) - d.p) * (d.n as Vector2).abs()).normalized() * 34.0
	elif q[2].is_valid_int():
		var low: Array = room.covers.filter(func(r): return room.vaults.tall(r) >= 4.0 and room.vaults.tall(r) <= room.vaults.HIGH and room.rooms.any(func(o): return (o as Rect2i).has_point(Vector2i((r as Rect2).get_center() / 24.0))))
		p = (low[(int(q[2]) * 7) % low.size()] as Rect2).get_center() + Vector2(0, 26)
	print("VIEW %s:%s %d,%d" % [q[0], q[1], p.x, p.y])
	room.player.p = room.clear_spot(p)
	room.cam = room.player.p
	if q[2] == "door" and not room.doorways.list.is_empty():
		room.aim = ((room.doorways.list[0].p as Vector2) - p).normalized()
		room.player.face = room.aim.angle()

## Where each low thing is in the picture, for drawing round it afterwards.
func _marks():
	var room = game.scenes.mode_node
	var tr: Transform2D = room.world.get_global_transform_with_canvas()
	for r: Rect2 in room.covers:
		var h: float = room.vaults.tall(r)
		if h >= 4.0 and h <= room.vaults.HIGH and (room.rows.is_empty() or room.rows.any(func(q): return q[0] == r)):
			var up: float = h
			if room.get("map") is Dictionary:
				up += room.ground_lift(r.get_center())
			elif room.raised:
				up += room.floor_rise(r.get_center())
			var b := tr * Rect2(r.position - Vector2(0, up * room.vox.view_tan), r.size + Vector2(0, h * room.vox.view_tan))
			print("LOW %s %d %d %d %d" % [str(stops[at]), b.position.x, b.position.y, b.size.x, b.size.y])

func _process(_dt: float) -> bool:
	frame += 1
	# drawn only for the last frames before a picture: needs --fixed-fps
	RenderingServer.render_loop_enabled = at >= 0 and since > 414
	if frame == 1:                        # the HUD and its cards show themselves again every frame
		RenderingServer.frame_pre_draw.connect(func(): if at >= 0 and at < stops.size() and since > 330 and str(stops[at]).split(":").size() > 3: _bare(root))
	if frame < 40:
		return false
	since += 1
	if at < 0 or since > 420:
		if at >= 0:
			_marks()
			root.get_texture().get_image().save_png("%s/%s.png" % [out, str(stops[at]).replace(":", "_").replace("/", "_")])
		at += 1
		since = 0
		if at >= stops.size():
			OS.kill(OS.get_process_id())
			return true
		if game.scenes.in_mode():
			game.scenes.exit({})
	elif since == 120:
		_board(str(stops[at]).split(":"))
	elif since == 320:
		if game.scenes.mode_node == null:
			print("no room for ", stops[at])
			OS.kill(OS.get_process_id())
			return true
		_place(str(stops[at]).split(":"))
	if since > 320:
		for e in game.scenes.mode_node.enemies:
			e.stagger = maxf(float(e.get("stagger", 0.0)), 9.0)
		game.scenes.mode_node.player.hp = 1.0e5
	return false
