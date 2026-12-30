extends SceneTree
## Dev tool: stills of coming down to a planet or leaving it, from the game.
##   xvfb-run godot --path godot --fixed-fps 30 -s res://tools/land_shot.gd -- out_dir <site key or kind> fly|out|<stage> t,t,t [hull key]
## fly: the whole landing as it plays, from space to the ramp: a still every so
##   many seconds after you press land (one flight takes about 20). out: leaving.
## <stage>: one stage of planets/pad_fly.gd frozen at t: high, hover, settle,
##   rise, climb, or down (landed, no flight).
## For the flight alone, without the game: tools/arrival_sheet.gd.
## Nothing is drawn between stills, which needs --fixed-fps.

var g
var frame := 0
var clock := 0.0
var dir := "/tmp/land"
var kind := "lz"
var stg := "fly"
var times: Array = []
var hull := ""
var key := ""
var from := -1.0                 # when the landing or the take-off began
var sc = null

func _initialize():
	var a := OS.get_cmdline_user_args()
	dir = a[0]
	kind = a[1]
	stg = a[2]
	times = Array(a[3].split(",")).map(func(x): return float(x))
	hull = a[4] if a.size() > 4 else ""
	DirAccess.make_dir_recursive_absolute(dir)
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func _process(dt: float) -> bool:
	frame += 1
	clock += dt
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.guided.st().step = "done"          # no dark opening over the stills
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.hull(i).key) == hull:
				g.S.hull_id = i
		g.rebuild_all()
		for s in g.sites.all():
			if key == "" and (str(s.get("kind", "")) == kind or str(s.key) == kind):
				key = str(s.key)
		var wi: int = g.landing.body_wi(str(g.landing.site(key).body))
		if wi != int(g.S.current):
			g.travel(wi)
		g.S.player = g.landing.site_pos(key)
		g.camera.position = g.S.player
		g.landing.resumed = true
		g.landing._curtain(0.0, true)       # up, if the save it started from was on a planet
		g.S.credits = 50000.0
		g.stores.section(g.entrances).seen[key] = true      # no first look round the city over the stills
		g.planet_view.places.budget = 60000000
		print("site ", key)
	if frame == 60 and stg != "fly":
		var x: Dictionary = g.landing.st()
		x.site = key
		x.pad = g.landing.assign_pad(key)
		x.hull = int(g.S.hull_id)
		x.shuttle = g.landing.needs_shuttle()
		x.body = str(g.landing.site(key).body)
		g.landing.pending = {"site": key, "pad": int(x.pad)}
		g.sites.enter(key, int(x.pad))
	if frame == 120:
		sc = g.sites.scene()
		if stg == "fly":
			g.S.fuel = 1000.0
			if not g.landing.begin(key):
				print("no landing: ", g.landing.lock(key))
				quit()
			from = clock
		elif sc != null and stg != "down":
			sc.start_pad_fly("out" if stg in ["out", "rise", "climb"] else "in")
			from = clock
			if stg != "out":
				sc.pfly.dev_stage(stg, times[0], true)
				times = [1.0]
		else:
			from = clock
			times = [1.0]
	# drawn only for a still, for a change of scene (it keeps the last picture) and while the globe bakes
	RenderingServer.render_loop_enabled = from >= 0.0 and not times.is_empty() and clock - from > float(times[0]) - 0.14 or g.scenes.busy() and (not g.scenes.trans.done or float(g.scenes.trans.t) < float(g.scenes.trans.dur) * 0.6) or not _baked()
	if from >= 0.0 and not times.is_empty() and clock - from >= float(times[0]):
		var t: float = times.pop_front()
		root.get_texture().get_image().save_png("%s/%s_%s_%04.1f.png" % [dir, key, stg, t])
		print("%.1f  mode %s  t %s" % [t, g.scenes.mode, g.scenes.mode_node.get("t") if g.scenes.mode_node != null else "-"])
	if from >= 0.0 and times.is_empty():
		quit()
	return false

func _baked() -> bool:
	var r = g.planet_view.hd.material.get_shader_parameter("ready")
	return frame > 45 and r != null and float(r) > 0.5
