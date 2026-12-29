extends SceneTree
## Dev tool: a shooting gallery in its city or at its outpost (src/arcade/gallery_table.gd).
##   xvfb-run -a godot --path godot --fixed-fps 60 -s res://tools/gallery_shot.gd -- OUTDIR PLACE[,PLACE] shot [shot ...]
## shot: idle (from where you walk up), ask, play, late (near the end), set (the cans go up again), over.
## TOUCH=1 for a phone. NEAR=1.6 brings idle nearer.

const DT := 1.0 / 60.0
var g
var room
var m
var a: Dictionary
var frame := 0
var since := 0
var i := -1
var out := ""
var places: PackedStringArray
var shots: Array = []
var rng := RandomNumberGenerator.new()

func _initialize():
	var l := OS.get_cmdline_user_args()
	out = l[0]
	places = l[1].split(",")
	shots = Array(l.slice(2))
	rng.seed = 7
	root.size = Vector2i(1688, 780) if OS.has_environment("TOUCH") else Vector2i(1600, 900)
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func enter():
	var st: Dictionary = g.landing.st()
	st.site = places[0]
	st.pad = g.landing.assign_pad(places[0])
	st.body = str(g.landing.site(places[0]).body)
	g.landing.resumed = true
	g.sites.enter(places[0], int(st.pad), {"district": "port"})
	room = null
	m = null
	i = -1

func run(s: float):
	for n in range(int(s / DT)):
		m.advance(DT)

## Shoot as a fair shot would, for so long.
func play(s: float, every := 0.42):
	var w := 0.0
	for n in range(int(s / DT)):
		m.advance(DT)
		w += DT
		if m.phase == "play" and w > every and m.game.can_fire():
			var p: Vector2 = m.game.best(m.lean())
			if p != Vector2.INF:
				w = 0.0
				m.point(p + Vector2(rng.randfn(0.0, 2.2), rng.randfn(0.0, 2.2)))
				m.fire()

func stage(s: String):
	if s == "idle":
		room.player.p = a.p + Vector2(-34, 88)
		room.player.face = -PI * 0.4
		room.cam = room.player.p
		if OS.has_environment("NEAR"):
			room.zoom = room.SF_ZOOM * float(OS.get_environment("NEAR"))
		return
	room.zoom = room.SF_ZOOM
	if m == null:
		room.player.p = a.p + Vector2(0, 60)
		room.games.open(room, a)
		m = room.modal
		m.set_process(false)
		m.rng.seed = 5
		run(1.5)
	if s != "ask" and m.phase in ["ask", "over"]:
		m.ended = 9.0
		m.begin()
	match s:
		"play":
			play(9.0 if a.kind == "stall" else 2.2)
			for n in range(400):         # stop on a shot that hits
				if m.phase == "play" and m.game.can_fire() and m.game.gun.kick < 0.2 and m.game.best(m.lean()) != Vector2.INF:
					break
				m.advance(DT)
			m.point(m.game.best(m.lean()))
			m.fire()
			run(0.05)
		"late":
			play(m.game.left - 6.0)
		"set":
			while m.phase != "set" and m.phase != "over":
				play(0.5)
			run(1.6)
		"over":
			while m.phase != "over":
				play(0.5)
			run(1.0)

func _process(_dt: float) -> bool:
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	Engine.time_scale = 10.0 if g.scenes.mode == "landing" else 1.0
	if frame == 3:
		g.visible = false
	if frame == 20:
		g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		if OS.has_environment("TOUCH"):
			g.set_touch(true)
		g.ui.visible = false
		g.settings["ui_v192_card"] = true
		g.S.play_time = fposmod(15.0 - g.routines.FIRST, 24.0) * g.routines.HOUR
		var lk: Dictionary = g.personal.look()
		lk.torso = "marine"
		lk.legs = "marine"
		enter()
	if frame < 40 or g.scenes.busy():
		return false
	if g.scenes.mode_node == null or g.scenes.mode_node.get("view_rect") == null:
		return false
	if g.entrances.on():
		g.entrances.stop()
	if room == null:
		RenderingServer.render_loop_enabled = true
		g.visible = true
		room = g.scenes.mode_node
		if room.games == null or room.games.list.is_empty():
			print("nothing here: ", places[0])
			OS.kill(OS.get_process_id())
			return true
		a = room.games.list[0]
		print("%s: %s at %s" % [places[0], a.kind, (a.p / 24.0).round()])
	if i >= 0:
		since += 1
		if not room.terrain.ready_for(room.view_rect, room.vox.view_tan):
			since = mini(since, 1)
		if m != null:
			m._buttons()
			m.hud.queue_redraw()
			room.gaze_k = 1.0
			room.cam = room.gaze
		if since < 14:
			return false
		root.get_texture().get_image().save_png("%s/%s_%s%s.png" % [out, places[0], shots[i], "_touch" if OS.has_environment("TOUCH") else ""])
	i += 1
	since = 0
	if i >= shots.size():
		places.remove_at(0)
		if places.is_empty():
			OS.kill(OS.get_process_id())
			return true
		if m != null:
			m.close()
		RenderingServer.render_loop_enabled = false
		g.scenes.exit({})
		enter()
		return false
	stage(shots[i])
	return false
