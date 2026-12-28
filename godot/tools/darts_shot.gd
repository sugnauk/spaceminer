extends SceneTree
## Dev tool: a match of darts in a bar (src/arcade/darts_table.gd).
##   xvfb-run -a godot --path godot --fixed-fps 60 -s res://tools/darts_shot.gd -- OUTDIR PLACE shot [shot ...]
## shot: room (nobody plays), ask, aim (before you hold), steady, tired, fly, hit, them, over.
## PLACE,PLACE goes through several. TOUCH=1 for a phone.

const DT := 1.0 / 60.0
var g
var room
var m
var a: Dictionary
var frame := 0
var out := ""
var places: PackedStringArray
var shots: Array = []
var i := -1
var since := 0

func _initialize():
	var l := OS.get_cmdline_user_args()
	out = l[0]
	places = l[1].split(",")
	shots = Array(l.slice(2))
	root.size = Vector2i(1688, 780) if OS.has_environment("TOUCH") else Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func enter():
	if g.exchange.node != null:
		g.exchange._unmount()
	g.S.current = g.db.capital_planet(g.db.system_by_key(places[0]))
	var o := {"wi": g.S.current, "label": "X", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(g.S.current))}
	g.exchange._swap(g.exchange.hall_scene(o), o)
	room = null
	i = -1

func run(s: float):
	for k in range(int(s / DT)):
		m._process(DT)

func until(phase: String):
	for k in range(6000):
		if m.phase == phase:
			return
		m._process(DT)

func shoot(p: Vector2, hold := 1.1):
	m.hand.aim = p
	m._hold(-1)
	run(hold)
	m._release()

func stage(s: String):
	if s == "room":
		room.player.p = a.p + Vector2(-20, 74)
		room.player.face = -PI * 0.5
		room.cam = room.player.p
		return
	if m == null:
		room.player.p = a.p + Vector2(-22, 52)
		room.games.open(room, a)
		m = room.modal
		m.set_process(false)
		m.rng.seed = 5
		run(1.0)
	if s == "ask":
		m.stake = 50
		m._buttons()
		return
	if s == "over":
		m.game.left[0] = 20
		m.game.before = 20
		until("you")
		m.game.thrown = []
		shoot(m.Darts.spot(20))
		until("over")
		return
	if m.phase == "ask":
		m.begin()
	until("them" if s == "them" else "you")
	match s:
		"aim":
			m.hand.aim = m.Darts.spot(20, 3)
			run(0.3)
		"steady", "tired":
			if m.game.thrown.is_empty():
				shoot(m.Darts.spot(20, 3))
				run(1.7)
			m.hand.aim = m.Darts.spot(20, 3)
			m._hold(-1)
			run(1.2 if s == "steady" else 2.9)
		"fly":
			m._release()
			run(0.15)
		"hit":
			run(0.35)
		"them":
			run(3.0)

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = frame < 3 or i >= 0 and since > 3      # drawn only for the pictures; needs --fixed-fps
	if frame == 40:
		g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.S.credits = 4825.0
		g.rebuild_all()
		if OS.has_environment("TOUCH"):
			g.set_touch(true)
		g.ui.visible = false
		var lk: Dictionary = g.personal.look()
		lk.torso = "marine"
		lk.legs = "marine"
		g.personal.st().guns = []
		enter()
	if frame < 200 or g.loading != null and is_instance_valid(g.loading) or g.exchange.busy():
		return false
	if room == null:
		room = g.exchange.node
		g.personal.apply_tints(room.vox)
		a = room.games.list.filter(func(q): return q.kind == "darts")[0]
		m = null
	if i >= 0:
		since += 1
		if m != null:
			m._look(DT)
			m.hud.queue_redraw()
			m._buttons()
			room.cam = room.gaze
			m.FootZoom.shown = m.FootZoom.level
		if since < 9:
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
		frame = 150
		enter()
		return false
	stage(shots[i])
	return false
