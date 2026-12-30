extends SceneTree
## Dev tool: stills of flying into a dock or out of it (stations/dock_fly.gd).
##   xvfb-run godot --path godot --fixed-fps 60 -s res://tools/dock_shot.gd -- out_dir place[:hull key][,place...] in|out|play t,t,t
## play: the real thing, from pressing dock to being back in space: stills t
##   seconds after you dock, and those written L1.5 so long after you launch.
## place: a system key (its station), "base", "ship:vharr" or "base:rust" (a
## mothership or war base), "kitchens", "casino"...

const DockFly := preload("res://src/stations/dock_fly.gd")
var g
var frame := 0
var a: PackedStringArray
var todo: Array = []
var busy := false

func _initialize():
	a = OS.get_cmdline_user_args()
	todo = Array(a[1].split(","))
	DirAccess.make_dir_recursive_absolute(a[0])
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	# drawn only while the planet bakes and for the stills: needs --fixed-fps
	if frame < 50:
		RenderingServer.render_loop_enabled = frame < 3
	if frame == 5:
		g.settings["ui_v192_card"] = true
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.queue_free()
			g.ui.front = null
		g.ui.menu = false
		g.S = g.new_state(true)
		g.guided.st().step = "done"
		g.rebuild_all()
	if frame > 50 and not busy:
		busy = true
		run()
	return false

func run():
	for job in todo:
		await one(str(job))
	OS.kill(OS.get_process_id())

func one(job: String):
	var what := job.get_slice("@", 0)
	var hull := job.get_slice("@", 1) if job.contains("@") else "harrow"
	for i in g.db.data.HULLS.size():
		if str(g.db.hull(i).key) == hull:
			g.S.hull_id = i
			if not g.S.hull_owned.has(i):
				g.S.hull_owned.append(i)
	var wi := 0
	var big: Dictionary = g.mothers.by_id(what)
	if not big.is_empty():
		wi = int(big.wi)
	elif g.dens.DENS.has(what):
		wi = g.universe.station_planet(g.dens.si_of(what))
	elif what == "base":
		wi = g.base.base_wi()
	else:
		wi = g.universe.station_planet(g.db.system_by_key("crossroads" if what.begins_with("board:") else what))
	if int(g.S.current) != wi:
		g.explore.chart(g.db.system_of(wi))
		g.travel(wi)
	if what == "base":
		g.home.dev_full()
	for i in 3:
		await process_frame
	RenderingServer.render_loop_enabled = true
	var pt := {}
	for q in g.exchange.ports(wi):
		if (what == "base" and str(q.kind) == "base") or (not big.is_empty() and str(q.get("mother", "")) == what) or (q.has("lair") and str(q.lair) == what) or (pt.is_empty() and str(q.kind) == "exchange" and what != "base" and big.is_empty()):
			pt = q
	g.entrances.stop()                    # no first look round the place over the stills
	g.entrances.process_mode = Node.PROCESS_MODE_DISABLED
	if what.begins_with("board:"):           # board:<faction>:<class>: a crippled warship
		var q: Vector2 = g.exchange.spots(wi)[0] + Vector2(-2300, 900)
		g.S.player = q + Vector2(120, 600)
		var o: Dictionary = g.combat.spawn(wi, what.get_slice(":", 1), what.get_slice(":", 2), q)
		o.a = 0.25
		o.disabled = true
		o.items = {"copper": 6}
		pt = DockFly.ship_port(g, o)
	print(what, " ", pt.get("kind"), " ", pt.get("model"))
	g.S.player = pt.entry
	g.camera.position = g.S.player
	g.zoom = 0.42
	g.zoom_target = 0.42
	var n := 0
	while n < 60:
		n += 1
		RenderingServer.render_loop_enabled = n > 2
		await process_frame
		var r = g.planet_view.hd.material.get_shader_parameter("ready")
		if n > 20 and r != null and float(r) > 0.5:
			break
	if a[2] == "play":
		await play(job, pt)
		return
	g.visible = false
	g.ui.visible = false
	g.bg.get_parent().visible = false
	g.planet_view.visible = false
	for l in root.find_children("*", "CanvasLayer", true, false):      # radio calls, the title fading out
		l.visible = false
	var host := CanvasLayer.new()
	host.layer = 50
	root.add_child(host)
	var fly := DockFly.new()
	host.add_child(fly)
	var o := {"out": a[2] == "out", "dev_t": 0.0}
	if what.begins_with("board:"):
		o.merge({"name": "Crippled " + what.get_slice(":", 2), "spot": "Airlock"})
	fly.setup(g, pt, o)
	for ts in a[3].split(","):
		fly.t = float(ts)
		fly.clock = fly.t
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var t0 := Time.get_ticks_usec()
		fly._show()
		var cost := Time.get_ticks_usec() - t0
		var im := root.get_texture().get_image()
		im.save_png("%s/%s_%s_%04.1f.png" % [a[0], job.replace(":", "-"), a[2], float(ts)])
		print("saved ", ts, " models ", fly.place.pool.filter(func(b): return b.n.visible).size(), " script ms ", cost / 1000.0)
	host.queue_free()
	g.visible = true
	g.ui.visible = true
	g.bg.get_parent().visible = true
	g.planet_view.visible = true
	await process_frame

func play(job: String, pt: Dictionary):
	var ex = g.exchange
	if is_instance_valid(g.loading):
		g.loading.visible = false
	RenderingServer.render_loop_enabled = false
	if pt.has("ship"):
		for o in g.S.worlds[int(g.S.current)].warships:
			if int(o.id) == int(pt.ship):
				print("board ", g.boarding.board(o), " ", g.boarding.boardable(o))
	else:
		print("dock ", ex.dock(pt))
	var from := 0.0
	var clock := 0.0
	for ts in a[3].split(","):
		if ts.begins_with("L") and from == 0.0:
			for i in 1200:                  # landed, and nothing moves any more
				await process_frame
				clock += 1.0 / 60.0
				if ex.node != null and not ex.busy() and float(ex.node.arrive) < 0.0 and ex.node.get("fly") == null:
					break
			print("landed after ", snappedf(clock, 0.1), " ", ex.node, " launch ", ex.node.start_launch() if ex.node != null else null)
			from = clock
		var to := from + float(ts.trim_prefix("L"))
		while clock < to:
			RenderingServer.render_loop_enabled = to - clock < 0.07
			await process_frame
			clock += 1.0 / 60.0
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		root.get_texture().get_image().save_png("%s/%s_play_%s.png" % [a[0], job.replace(":", "-"), ts.lpad(5, "0")])
		print("saved ", ts, " way '", ex.run.way, "' k ", snappedf(ex.run.k, 0.01), " node ", ex.node != null, " mode ", g.scenes.mode, " busy ", ex.busy())
