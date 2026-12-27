extends SceneTree
## Dev tool: mini bosses (src/onfoot/ringleaders.gd) where you meet them. Run
## under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/leader_shot.gd -- out_dir
## Writes row1.png and row2.png (all of them, five at a time, you in front), dark.png (the
## lights are out), charge.png (head down) and card.png (a contract).
var game: Node
var out := "/tmp"
var frame := 0
var room
var row: Array = []
var at := Vector2.ZERO

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	root.size = Vector2i(1280, 800)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func snap(what: String):
	root.get_texture().get_image().save_png("%s/%s.png" % [out, what])

func contract(nm: String) -> Dictionary:
	var g = game
	for i in range(200):
		var m: Dictionary = g.ground.make_offer(false, "bounty")
		if not m.is_empty() and not m.has("site_key"):
			m.merge({"boss": nm, "foe": "bandit", "tier": 2, "theme": "bunker", "seed": 4242}, true)
			m.erase("mtwist")
			return m
	return {}

func start():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.S.unlocked = g.db.planets.size()
	g.ground.st().done = 40
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	var m := contract("Hob Carrow")
	g.S.current = int(m.wi)
	g.ground.st().active = m
	g.ground.board()

func pose():
	room = game.scenes.mode_node
	var boss: Dictionary = room.enemies.filter(func(e): return e.has("leader"))[0]
	for e in room.enemies:
		if not is_same(e, boss):
			e.p = Vector2(-900, -900)
	var names: Array = game.leaders.ROSTER.keys()
	var c: Vector2 = boss.p
	row = [boss]
	for i in range(1, names.size()):
		var e: Dictionary = room.spawn_enemy(c, int(boss.room), "")
		game.leaders.fit(e, {"type": "bounty", "boss": names[i]})
		row.append(e)
	for e in row:
		e.line = ""
		e.state = "still"
		e.face = PI / 2
	at = c
	line_up(0)

## Five of them side by side, out of the way of the furniture.
func line_up(from: int):
	for i in range(row.size()):
		row[i].p = at + Vector2((i - from - 2) * 36.0, 26.0) if i >= from and i < from + 5 else Vector2(-900, -900)
	room.player.p = at + Vector2(0, 76)
	room.cam = at + Vector2(0, 20)

func _process(_dt: float) -> bool:
	frame += 1
	var f := frame - 41
	if f < 0:
		RenderingServer.render_loop_enabled = false
		return false
	# software rendering is the slow part: only the moments kept are drawn (needs --fixed-fps 60)
	RenderingServer.render_loop_enabled = f in range(140, 161) or f in range(170, 180) or f in range(200, 210) or f >= 260
	if f == 0:
		start()
	if f == 130:
		pose()
	if f == 148:
		snap("row1")
		line_up(5)
	if f == 160:
		snap("row2")
		for e in row:
			e.p = Vector2(-900, -900)
		row[1].p = at
		row[1].line = "Lights out, little one."
		row[1].state = "fight"
		room.player.p = row[1].p + Vector2(-60, 40)
		room.blackout = 60.0
		room.relight()
	if f == 179:
		snap("dark")
		room.blackout = 0.0
		room.relight()
		row[1].p = Vector2(-900, -900)
		row[0].p = room.player.p + Vector2(90, -20)
		row[0].state = "fight"
		row[0].rush = 0.35
	if f == 209:
		snap("charge")
		room.leave()
	if f == 240:
		var g = game
		g.ground.abandon()
		var m := contract("Marrow Quint")
		g.ground.st().merge({"offers": {"legal": [m], "illegal": []}, "made": {"legal": g.time, "illegal": g.time}, "made_si": {"legal": g.ground.system_here(), "illegal": -1}}, true)
		g.contracts_app.sel = "ground:" + str(m.id)
		g.contracts_app.show_locked = true
		g.ui.open("contracts")
	if f == 268:
		snap("card")
		OS.kill(OS.get_process_id())
		return true
	return false
