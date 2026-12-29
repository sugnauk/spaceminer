extends SceneTree
## Dev tool: a drone course and its race (src/arcade/race_table.gd).
##   xvfb-run -a godot --path godot --fixed-fps 60 -s res://tools/race_shot.gd -- OUTDIR PLACE shot [shot ...]
## PLACE: river or hangar. shot: idle (from where you walk up), wide, garage, locked (a part still to win),
## line (the countdown), a number (so many seconds into a race), over.
## TOUCH=1 for a phone. CLASS=ace. HULL=<index> for another ship, so another hangar.

const DT := 1.0 / 60.0
var g
var room
var m
var a: Dictionary
var frame := 0
var since := 0
var i := -1
var out := ""
var place := ""
var shots: Array = []

func _initialize():
	var l := OS.get_cmdline_user_args()
	out = l[0]
	place = l[1]
	shots = Array(l.slice(2))
	root.size = Vector2i(1688, 780) if OS.has_environment("TOUCH") else Vector2i(1600, 900)
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func enter():
	if place == "hangar":
		if OS.has_environment("HULL"):
			g.S.hull_owned.append(int(OS.get_environment("HULL")))
			g.S.hull_id = int(OS.get_environment("HULL"))
		var wi: int = g.db.capital_planet(g.db.system_by_key("kepler"))
		g.S.current = wi
		g.exchange._swap(g.exchange.HANGAR, {"wi": wi, "bay": 1, "label": "RING DOCKS", "sub": "", "region": "colony"})
		return
	var st: Dictionary = g.landing.st()
	st.site = "city_terra"
	st.pad = g.landing.assign_pad("city_terra")
	st.body = str(g.landing.site("city_terra").body)
	g.landing.resumed = true
	g.sites.enter("city_terra", int(st.pad), {"district": "port"})

func run(s: float):
	for n in range(int(s / DT)):
		m.advance(DT)

func stage(s: String):
	if s in ["idle", "wide"]:
		room.player.p = a.p + Vector2(-20, 74)
		room.player.face = -PI * 0.4
		if place == "hangar":
			room.arrive = -1.0
			room.player.seated = false
		room.gaze = null if s == "idle" else a.p + Vector2(100, -40)
		room.gaze_see = 520.0
		return
	if m == null:
		room.player.p = a.p + Vector2(0, 40)
		room.games.open(room, a)
		m = room.modal
		m.still = true
		m.bot = true
		m._place()
	if s in ["garage", "locked"]:
		run(1.0)
		if s == "locked":
			m.look.rotor = "twin"
			m.look.paint = "rose"
			m.row = 1
			m._buttons()
		return
	if m.phase == "garage" or m.phase == "over" and s != "over":
		m.look = g.racing.mine()
		m.ended = 9.0
		if OS.has_environment("CLASS"):
			m.cls = OS.get_environment("CLASS")
		m.begin()
	if s == "line":
		run(1.7)
	elif s == "over":
		while m.phase != "over":
			run(0.5)
		run(1.2)
	else:
		while m.race.t < float(s):
			run(DT * 1.5)

func _process(_dt: float) -> bool:
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame == 5:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		if OS.has_environment("TOUCH"):
			g.touch = true
	if frame == 8:
		enter()
	if g.get("entrances") != null and g.entrances.on() and frame > 20:
		g.entrances.skip()
	if frame < 20:
		return false
	if room == null:
		room = g.exchange.node if place == "hangar" else g.sites.scene()
		if room == null or room.get("games") == null:
			room = null
			return frame > 600
		a = room.games.list.filter(func(q): return q.kind == "race")[0]
	since += 1
	if since == 1:
		i += 1
		if i >= shots.size():
			OS.kill(OS.get_process_id())
			return true
		stage(shots[i])
	if m != null and m.race != null or room.gaze != null:
		room.cam = room.gaze
		if room.get("zoom_now") != null:
			room.zoom_now = room.get_viewport_rect().size.y / (room.gaze_see * cos(deg_to_rad(room.view_deg)))
	if since == 40:
		RenderingServer.render_loop_enabled = true
	if since == 44:
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, place, shots[i]])
		print("shot ", shots[i])
		RenderingServer.render_loop_enabled = false
		since = 0
	return false
