extends SceneTree
## Dev tool (gun overhaul): boards an on-foot contract site, hands you a
## gun and fires it at the nearest guard, then saves a screenshot of the
## shots, muzzle flash and casings in flight. Run under xvfb-run:
##   godot --path godot -s res://tools/fight_shot.gd -- out.png <gun> [job type] [seed] [frames of fire]
var game: Node
var frame := 0
var out := "/tmp/fight.png"
var gun := "rifle"
var kind := "clear"
var seed_n := 4242
var shots := 14
var target := Vector2.ZERO
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2:
		out = args[0]
		gun = args[1]
	if args.size() >= 3:
		kind = args[2]
	if args.size() >= 4:
		seed_n = int(args[3])
	if args.size() >= 5:
		shots = int(args[4])
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		var gr = g.ground
		var m: Dictionary = gr.make_offer(false)
		m.type = kind
		m.foe = "guard"
		m.tier = 3
		m.seed = seed_n
		m.wi = int(g.S.current)
		gr.st().active = m
		gr.board()
	if frame == 200:
		var room = g.scenes.mode_node
		g.personal.st().guns = [{"key": gun, "r": 0}, {"key": "pistol", "r": 0}]
		g.personal.st().gun = 0
		room.swapped()
		var e: Dictionary = room.enemies[0]
		for en in room.enemies:
			en.hp = 99999.0
		room.player.p = e.p + Vector2(-150, 30)
		target = e.p
		room.player.ammo = 99
	if frame > 200 and frame <= 220 + shots:
		var room = g.scenes.mode_node
		for en in room.enemies:
			en.stagger = 1.0      # the guards hold still and don't fire back
		room.player.ammo = 99
		# aim through the mouse, which the room reads every frame
		var dir: Vector2 = (target - room.player.p).normalized()
		var scr: Vector2 = room.world.position + (room.player.p + dir * 300.0) * room.world.scale
		root.warp_mouse(scr)
		if frame > 220:
			room.aim = dir
			room.fire()
	if frame == 222 + shots:
		root.get_texture().get_image().save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false
