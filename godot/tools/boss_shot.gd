extends SceneTree
## Dev tool: a named boss (src/onfoot/bosses.gd) in the fight, just after
## they fall, and on their contract in the Contracts app. Run under xvfb-run:
##   godot --path godot -s res://tools/boss_shot.gd -- out_dir [boss keys, or all]
## Writes <boss>_fight.png, <boss>_down.png and <boss>_card.png.
var game: Node
var out := "/tmp"
var keys: Array = []
var frame := 0
var n := 0
var key := ""
var room
var boss: Dictionary

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	keys = Array(a.slice(1))
	root.size = Vector2i(1280, 800)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func snap(what: String):
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, key, what])

## A system that posts them and has somewhere to fight.
func home(g) -> int:
	for si in g.bosses.homes(key):
		if not g.bosses.make(key, si).is_empty():
			return si
	return 0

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
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	var m: Dictionary = g.bosses.make(key, int(home(g)))
	m.seed = 4242
	g.S.current = int(m.wi)
	g.ground.st().active = m
	if m.has("site_key"):
		g.sites.enter(str(m.site_key))
	else:
		g.ground.board()

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 40:
		if keys.is_empty() or keys[0] == "all":
			keys = game.bosses.TABLE.keys()
	if frame < 41:
		RenderingServer.render_loop_enabled = false
		return false
	var f := (frame - 41) % 330
	# only the moments kept are drawn: software rendering is the slow part
	RenderingServer.render_loop_enabled = f in range(150, 159) or f in range(238, 246) or f >= 318
	if f == 0:
		if n >= keys.size():
			OS.kill(OS.get_process_id())
			return true
		key = str(keys[n])
		n += 1
		start()
	if f == 130:
		room = game.scenes.mode_node
		boss = room.enemies.filter(func(e): return e.has("named"))[0]
		for e in room.enemies:
			if not is_same(e, boss):
				e.p = Vector2(-900, -900)
		room.player.p = room.clear_spot(boss.p + Vector2(-72, 30))
		room.cam = room.player.p + Vector2(36, -15)
		boss.state = "fight"
		boss.cool = 0.1
		boss.max_hp = 99999.0
		boss.hp = 70000.0
	if f > 130 and f < 200:
		boss.to = boss.p
		boss.flank = 9.0
		root.warp_mouse(room.world.position + boss.p * room.world.scale)
	if f == 158:
		snap("fight")
	if f == 200:
		room.hurt_enemy(boss, 1.0e6, room.player.p)
	if f == 245:
		snap("down")
		room.leave()
	if f == 300:
		var g = game
		var m: Dictionary = g.bosses.make(key, int(home(g)))
		g.ground.st().merge({"offers": {"legal": [m], "illegal": []}, "made": {"legal": g.time, "illegal": g.time}, "made_si": {"legal": g.ground.system_here(), "illegal": -1}}, true)
		g.contracts_app.sel = "ground:" + str(m.id)
		g.contracts_app.show_locked = true
		g.ui.open("contracts")
	if f == 326:
		snap("card")
	return false
