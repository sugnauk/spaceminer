extends SceneTree
## Dev tool: stills of a mid-space drop-off (careers/dead_drop.gd).
##   xvfb-run -a godot --path godot --fixed-fps 60 -s res://tools/drop_shot.gd -- out_dir what [what ...]
## what: page (its card on the Black Market page), here (at the mark, lit), patrol
## (dark, a police ship passing), signal (a ship blinks), swap, money (the case coming back), trap

var game: Node
var frame := 0
var at := 0
var out := "/tmp/drop"
var what: Array = []
var j: Dictionary = {}

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	what = a.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _setup(k: String):
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.ui.close()
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	g.S.bmarket = {"done": 3, "open": true}
	g.S.hull_owned.append(3)
	g.S.hull_id = 3
	j = g.drops.make(0, int(g.jobs.site_worlds().filter(g.drops.fits)[0]))
	j.tier = 2
	j.res = "burnrush"
	j.n = 20
	j.drop.how = "patrol" if k == "patrol" else ("crew" if k == "trap" else "clean")
	j.drop.sig = 3
	g.drops._agree(j)
	j.t0 = 0.0
	j.dmg = 0.0
	j.hull0 = g.combat.flag_hp()
	g.merchant.st().jobs = [j]
	g.contraband.st().hold = {"burnrush": 20}
	g.S.current = int(j.drop.wi)
	g.rebuild_all()
	g.S.player = j.drop.p
	g.S.facing = -0.35
	g.camera.position = g.S.player
	g.S.velocity = Vector2.ZERO

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	var k: String = what[at]
	# Frames nobody sees are not drawn, which is several times faster without a
	# GPU. Needs --fixed-fps 60; take it out if the game gets GPU particles.
	RenderingServer.render_loop_enabled = frame > {"patrol": 62, "trap": 124}.get(k, 84)
	if frame == 40:
		_setup(k)
	if frame > 40:
		g.S.velocity = Vector2.ZERO
		g.zoom = 1.0 if not k in ["swap", "money"] else 1.3
		g.zoom_target = g.zoom
	if frame == 60:
		if k == "page":
			g.ui.open("c_backroom")
		elif k != "here":
			g.drops.cut(j)
	if frame == 62 and not k in ["page", "here"]:
		for i in range(2400):
			g.drops.step(1.0 / 30.0)
			if k == "patrol":
				var p: Dictionary = g.combat.find(g.S.worlds[g.S.current], int(j.drop.get("pat", -1)))
				if not p.is_empty() and (p.p as Vector2).distance_to(g.S.player) < 330.0:
					break
			elif str(j.drop.st) == "signal":
				if k in ["swap", "money", "trap"]:
					g.drops.answer(j)
				if not k in ["swap", "money"]:
					break
			elif float(j.drop.t) > g.drops.SWAP_T * (0.8 if k == "money" else 0.3) and str(j.drop.st) == "swap":
				break
	var go := frame > (68 if k == "patrol" else 90)
	if k == "signal":
		go = frame > 90 and str(j.drop.st) == "signal" and g.drops.lit(3, g.time - float(j.drop.from)) and g.drops.lit(3, g.time - float(j.drop.from) - 0.1)
	if k == "trap":
		go = frame > 130
	if go or frame > 400:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, k])
		at += 1
		frame = 39 if at < what.size() else frame
		if at >= what.size():
			OS.kill(OS.get_process_id())
			return true
	return false
