extends SceneTree
## Dev tool: stills of a mid-space drop-off (careers/dead_drop.gd).
##   xvfb-run -a godot --path godot --fixed-fps 60 -s res://tools/drop_shot.gd -- out_dir what [what ...]
## what: page (its card on the Black Market page), here (at the mark, lit), out1,
## out2, out3 (your lights and engines going out), dark (all out, somebody's radio), patrol
## (dark, a police ship passing), swept (its searchlight on your hull), come (a ship comes in out of the dark), swap, money (the case coming back), trap

const OUT := {"out1": 0.7, "out2": 1.5, "out3": 2.1, "dark": 4.2}      # seconds since you cut them, less the half second it films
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
	j.drop.how = "patrol" if k in ["patrol", "swept"] else ("crew" if k == "trap" else "clean")
	g.drops._set_wait(j)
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
	g.S.fuel = 1.0e6

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	var k: String = what[at]
	# Frames nobody sees are not drawn, which is several times faster without a
	# GPU. Needs --fixed-fps 60; take it out if the game gets GPU particles.
	RenderingServer.render_loop_enabled = frame > 5 + {"patrol": 62, "swept": 62, "come": 62, "trap": 124, "dark": 62}.get(k, 84)
	if frame == 40 and Engine.get_process_frames() < 150:
		frame = 39            # the title is still fading
	elif frame == 40:
		_setup(k)
	if frame > 40:
		g.drops.lights.beam = 1.0 if k == "swept" else g.drops.lights.beam
		g.S.velocity = Vector2.ZERO
		g.zoom = 1.3 if k in ["swap", "money"] else 1.0 if k in ["page", "patrol", "come", "trap"] else 1.7
		g.zoom_target = g.zoom
	if frame == 60:
		g.drops.lights.up = 1.0
		if k == "page":
			g.ui.open("c_backroom")
		elif k != "here":
			g.drops.cut(j)
	if frame == 64 and OUT.has(k):
		g.drops.lights.step(float(OUT[k]), true)
		if k == "dark":
			g.comms.whisper(g.drops.lights.SCRAPS.clean[1])
	if frame == 62 and not k in ["page", "here"] and not OUT.has(k):
		for i in range(2400):
			g.drops.step(1.0 / 30.0)
			if k in ["patrol", "swept"]:
				var p: Dictionary = g.combat.find(g.S.worlds[g.S.current], int(j.drop.get("pat", -1)))
				if not p.is_empty() and (p.p as Vector2).distance_to(g.S.player) < 330.0:
					break
			elif k == "come":
				var s: Dictionary = g.combat.find(g.S.worlds[g.S.current], int(j.drop.get("ship", -1)))
				if not s.is_empty() and (s.p as Vector2).distance_to(g.S.player) < 560.0:
					break
			elif str(j.drop.st) == "fight":
				break
			elif float(j.drop.t) > g.drops.SWAP_T * (0.8 if k == "money" else 0.3) and str(j.drop.st) == "swap":
				break
	var go := frame > (68 if k in ["patrol", "swept", "come"] else 90)
	if k in ["trap", "dark"]:
		go = frame > 130
	if go or frame > 400:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, k])
		at += 1
		frame = 39 if at < what.size() else frame
		if at >= what.size():
			OS.kill(OS.get_process_id())
			return true
	return false
