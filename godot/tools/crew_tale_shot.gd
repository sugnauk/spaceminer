extends SceneTree
## A mission of one of the big crew stories (onfoot/crew_tales_own.gd), as you play it.
##   xvfb-run -a godot --path godot --rendering-driver opengl3 -s res://tools/crew_tale_shot.gd -- OUT.png <who> <step 1..3> [k=v ...]
## Works out where it is: somebody on a station's deck, a site on foot or space.
## k=v: page=<n> of the talk (0: before it), goal=1 stand by what you came for
## (its number for several), done=<n> of those already seen to, out=1 supper is
## over, run=<n> seconds of the mission itself played first in space (as it starts,
## with a few rings or ships about), op=1 the doctor at work on the prison ship, at=<x,y> your place from there, zoom=<n>, secs=<n> played first, size=1600x900.
const Gen := preload("res://src/onfoot/crew_gen.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
var game: Node
var frame := 0
var a := []
var o := {"zoom": "1.45", "secs": "0.4", "size": "1600x900", "page": "0", "at": "", "goal": "0", "done": "0", "out": "0", "run": "0", "op": "0"}
var c := {}
var sd := {}
var job := {}
var room
var began := -1
var played := 0.0

func _initialize():
	a = OS.get_cmdline_user_args()
	for q in a.slice(3):
		o[q.get_slice("=", 0)] = q.get_slice("=", 1)
	root.size = Vector2i(int(str(o.size).get_slice("x", 0)), int(str(o.size).get_slice("x", 1)))
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _off(d: Vector2) -> Vector2:
	return d if str(o.at) == "" else Vector2(float(str(o.at).get_slice(",", 0)), float(str(o.at).get_slice(",", 1)))

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame == 12:
		_go(g)
	if frame > 12 and room == null:
		var n = g.exchange.node if g.exchange.node != null else g.scenes.mode_node
		if n != null and n.get("player") != null:
			room = n
			began = frame + 8
		elif g.bonds.in_space(sd) and str(sd.at) == "space":
			room = g
			began = frame + 30
	if room == null or frame < began:
		return false
	if frame == began:
		_place(g)
	g.goals.toasts.clear()
	g.rewards.close_card()
	g.ui.notes.visible = false
	if room != g:
		if room.get("zoom_now") != null and room.get("meet") != null:
			room.zoom_now = room.zoom * float(o.zoom)
	else:
		_hold(g)
	if frame >= began + int(float(o.secs) * 30.0):
		root.get_texture().get_image().save_png(a[0])
		quit()
	return false

func _go(g):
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
	g.ground.st().done = 12
	c = g.crew.hire(Gen.special(a[1]), 0.0)
	c.bond = 200.0
	g.bonds.tale(c).step = int(a[2]) - 1
	sd = g.bonds.step_def(c)
	print(g.bonds.take(c), " ", g.bonds.now_text(c))
	g.S.current = int(g.bonds.tale(c).at.wi)
	if not g.bonds.in_space(sd):
		var m: Dictionary = g.ground.active()
		if str(m.type) == "afterhours":
			g.ground.ensure_mode()
			g.scenes.enter("afterhours", {"label": "UP", "sub": "", "mission": m, "way": "roof"})
		elif m.has("site_key"):
			g.sites.enter(str(m.site_key), 0)
		else:
			g.ground.board()
		return
	job = g.S.contracts.active.back()
	if str(sd.at) == "meet":
		var p := {"wi": int(job.planet), "label": g.bonds.station_name(int(job.planet)).to_upper(), "sub": ""}
		g.exchange._swap(g.exchange.hall_scene(p), p)
	else:
		g.S.player = job.site + _off(Vector2(-260, 90))
		g.S.velocity = Vector2.ZERO

func _place(g):
	FootZoom.level = float(o.zoom)
	FootZoom.shown = float(o.zoom)
	if room == g:
		return
	if str(sd.at) == "meet":
		room.enter_floor(room.meet.fl)
		room.player.p = room.meet.p + _off(Vector2(-22, 26))
		room.player.face = (room.meet.p - room.player.p).angle()
		if int(o.page) > 0:
			room._process(0.02)
			room.meet.open()
			for i in range(int(o.page) - 1):
				room.modal.pick("on")
		return
	var ob: Dictionary = room.objective
	if int(o.op) > 0:
		for i in range(room.cells.size()):
			if str(room.cells[i].kind) == "target":
				var bed: Dictionary = room.cells[i]
				room.unlock(i)
				room.player.p = room.clear_spot(bed.p + Vector2(30, 70.0 if bed.north else -70.0))
				room.player.face = PI * 0.5 if bed.north else -PI * 0.5
				for x in room.allies:
					x.p = room.player.p
				room._step_job(0.05)
				room.squad_t = 0.4
		return
	for i in range(int(o.done)):
		room.plant(ob.charges[i])
	var to: Vector2 = room.player.p
	if int(o.goal) > 0:
		to = ob.charges[int(o.goal) - 1].p if ob.has("charges") else ob.p
		for u in (room.uses if room.get("uses") != null else []):
			if str(u.k) == "royal":
				to = u.p
		if str(sd.get("scene", "")) == "supper":
			to = room.at_deck(room.TABLE)
	room.player.p = room.clear_spot(to + _off(Vector2(-10, 34))) if int(o.goal) > 0 else to + _off(Vector2.ZERO)
	room.player.face = (to - room.player.p).angle() if int(o.goal) > 0 else -PI * 0.5
	for x in room.allies:
		x.p = room.clear_spot(room.player.p + Vector2(34, 8) * (1.0 + 0.9 * int(x.slot)))
	if int(o.page) > 0:
		room.sit()
		for i in range(int(o.page) - 1):
			room.talk.pick("on")
	if int(o.out) > 0:
		room.up()
		room.player.p = room.clear_spot(room.gate_box.get_center() + _off(Vector2(30, -50)))

## In space: keep beside the ship the job is about.
func _hold(g):
	var s := {}
	if played < float(o.run):                 # the first of it, quickly
		for i in range(int(float(o.run) / 0.05)):
			var ring: Dictionary = job.get("ring", {})
			g.S.velocity = Vector2.ZERO
			g.S.player = (g.mjobs.target(job).p as Vector2) + (Vector2.from_angle(float(ring.gap)) * 300.0 if ring.has("gap") else Vector2(40, 60) if str(job.st) == "wait" or str(job.way) == "song" else Vector2.ZERO)
			g.mjobs.step(job, int(job.planet), g.S.player, 0.05)
		played = float(o.run)
	match str(job.kind):
		"shadow":
			if str(job.way) in ["song", "night"]:
				var ring: Dictionary = job.get("ring", {})
				s = {"p": g.mjobs.target(job).p}
				if ring.has("gap"):
					g.S.player = (s.p as Vector2) + Vector2.from_angle(float(ring.gap)) * 300.0
					g.S.velocity = Vector2.ZERO
					return
			elif str(job.way) == "slip" and str(job.st) == "run":
				return
			else:
				s = g.mjobs.prey(job)
		"jumpers":
			s = g.jobs.target_ship(job)
		"rounds":
			s = g.tjobs.urgent(job)
		"convoy":
			var l: Array = g.jobs.convoy(job)
			s = l[0] if not l.is_empty() else {}
	if not s.is_empty():
		g.S.player = (s.p as Vector2) + _off(Vector2(-200, 110))
		g.S.velocity = s.get("v", Vector2.ZERO)
