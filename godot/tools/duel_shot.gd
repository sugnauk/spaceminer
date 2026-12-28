extends SceneTree
## Dev tool: a duel boss (src/onfoot/duel.gd) in the real fight, one still a
## moment asked for. Run under xvfb-run:
##   godot --path godot -s res://tools/duel_shot.gd -- out_dir boss "phase:move@seconds[@distance], ..." [WxH]
## A move can also be an opening (phase:open.stuck@0.5), "wait", "intro",
## "turn" or "won". A fourth part sets their own variables first, with ";"
## between: 0:open.vent@1@90@hot=2;warm=9 (you=Vector2(0,90): where you are; on=Vector2(53,47): the tile they stand on, no spaces). You stand still and can't die, `distance` in front of them.
var game: Node
var out := "/tmp"
var key := "tinman"
var want: Array = ["0:swing@0.4"]
var frame := 0
var room
var i := -1
var hold := 0
var spec := {}
var home := Vector2.ZERO         # where the boss is found

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else out
	key = a[1] if a.size() > 1 else key
	want = Array(a[2].split(", " if a[2].contains(", ") else ",")) if a.size() > 2 else want
	var wide: PackedStringArray = (a[3] if a.size() > 3 else "1280x800").split("x")
	root.size = Vector2i(int(wide[0]), int(wide[1]))
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func start():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.S.unlocked = g.db.planets.size()
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	var m := {}
	for si in g.bosses.homes(key):
		m = g.bosses.make(key, si)
		if not m.is_empty():
			break
	m.seed = 4242
	g.S.current = int(m.wi)
	g.ground.st().active = m
	if m.has("site_key"):
		g.sites.enter(str(m.site_key))
	else:
		g.ground.board()

func next():
	i += 1
	if i == 0:
		home = room.duel.at
	if i >= want.size():
		OS.kill(OS.get_process_id())
		return
	var p: PackedStringArray = str(want[i]).split("@")
	var q: PackedStringArray = p[0].split(":")
	spec = {"phase": int(q[0]) if q.size() > 1 else 0, "mv": q[-1], "t": float(p[1]) if p.size() > 1 else 0.0, "d": float(p[2]) if p.size() > 2 else 70.0, "name": str(want[i]).replace(":", "_").replace("@", "_").get_slice(";", 0).replace("=", "_")}
	var d = room.duel
	for e in room.enemies:
		if not d.owns(e):
			e.dead = true
	room.leaving = false
	d.b.reset()
	d.phase = spec.phase
	d.stop()
	d.at = d.box.get_center() + Vector2(0, -50)
	d.e.hp = float(d.e.max_hp) * [1.0, 0.6, 0.28][spec.phase]
	room.player.p = d.at + Vector2(float(spec.d) * 0.42, float(spec.d) * 0.9)
	d.yaw = d.to_you().angle()
	room.aim = -d.to_you().normalized()
	room.player.face = room.aim.angle()
	d.ph = "fight"
	d.pt = 5.0
	d.rest = 99.0
	if d.learn:
		if spec.phase > 0:                 # what the turn does to them and the room
			d.b.turned(spec.phase)
			if d.b.has_method("arrive") and spec.phase == 2 and str(spec.mv) != "turn":       # a boss who goes somewhere else
				d.b.arrive()
				room.player.p = d.at + Vector2(float(spec.d) * 0.42, float(spec.d) * 0.9)
				d.yaw = d.to_you().angle()
		for x in (p[3].split(";") if p.size() > 3 else PackedStringArray()):
			if x.begins_with("you="):          # where you stand, from where they were found
				room.player.p = home + (str_to_var(x.get_slice("=", 1)) as Vector2)
				continue
			if x.begins_with("on="):
				d.at = (str_to_var(x.get_slice("=", 1)) as Vector2) * 24.0
				room.player.p = d.at + Vector2(float(spec.d) * 0.42, float(spec.d) * 0.9)
				d.yaw = d.to_you().angle()
				continue
			d.b.set(x.get_slice("=", 0), str_to_var(x.get_slice("=", 1)))
		d.scars = []
		d.new_aims()
	match str(spec.mv):
		"wait":
			d.at = home
			room.player.p = home + Vector2(54, 96)
			room.spawn_enemy(d.box.position + Vector2(40, 60), room.goal_room, "")      # with a guard left he stays at it
			d.ph = "off"
		"intro":
			d.begin("intro")
		"turn":
			d.phase = maxi(1, int(spec.phase))
			d.begin("turn")
			d.b.turned(d.phase)
		"won":
			room.hurt_enemy(d.e, 1.0, room.player.p, true)
			d.e.dead = true
			d.over()
		"shown":
			pass
		_:
			if str(spec.mv).begins_with("open."):
				d.open_up(str(spec.mv).substr(5), 9.0)
			else:
				d.seq = [str(spec.mv)]
				d.si = 0
	room.cam = room.frame_on(room.player.p)
	clock = 0.0

var clock := 0.0

func _process(dt: float) -> bool:
	frame += 1
	if frame == 40:
		start()
	if frame < 170 or room == null and game.scenes.mode_node == null:
		RenderingServer.render_loop_enabled = false
		return false
	if room == null:
		room = game.scenes.mode_node
		room.SitePower.restore(room, true)
		next()
		return false
	if hold > 0:
		room.hurt_flash = 0.0
		hold -= 1
		if hold == 0:
			root.get_texture().get_image().save_png("%s/%s.png" % [out, spec.name])
			room.set_process(true)
			RenderingServer.render_loop_enabled = false
			next()
		return false
	clock += dt
	var d = room.duel
	room.player.hp = game.personal.max_hp()      # nothing kills you, and nothing is saved in the settings
	room.hurt_flash = 0.0
	if game.ui.get("notes") != null:
		game.ui.notes.modulate.a = 0.0
	if game.ui.get("toasts") is Array:
		game.ui.toasts.clear()
	if str(spec.mv) == "wait":
		d.ph = "wait"
		d.provoked = 0
	var look: Vector2 = room.world.position + (d.at - Vector2(0, 20 + d.up)) * room.world.scale
	Input.warp_mouse(look)
	var at: float = d.mt if d.mv != "" and d.ph == "fight" else clock
	if at >= float(spec.t) and (d.mv != "" or clock > 0.05) or clock > 8.0:
		room.set_process(false)
		RenderingServer.render_loop_enabled = true
		hold = 4
	return false
