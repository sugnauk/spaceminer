extends SceneTree
## Dev tool: frames of you getting on a tram or a city's mag-train, riding it
## and getting off.
##   xvfb-run -a godot --path godot --fixed-fps 60 -s res://tools/ride_film.gd -- out_dir concord_prime [line] [end] [step] [away]
##   ... -- out_dir concord_prime [from stop] [to stop] [step]    (a station with a tube, 0 to 4)
##   ... -- out_dir city_terra [from] [to] [step]
## step: game frames between pictures (12). "away" starts with the tram at the
## other end, so it has to come. Names are ride_<key>_<nn>.png. Add "stills"
## to picture only the stops of a station (both ends of every line).

var game: Node
var frame := 0
var out := "/tmp"
var key := "concord_prime"
var args: Array = []
var every := 12
var room = null
var since := 0
var shots := 0
var away := false
var stills := false
var at := 0
var started := false

func _initialize():
	args = Array(OS.get_cmdline_user_args())
	away = args.has("away")
	stills = args.has("stills")
	args = args.filter(func(a): return not (a in ["away", "stills"]))
	out = args[0]
	key = args[1]
	if args.size() > 4:
		every = int(args[4])
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _shot():
	if DisplayServer.get_name() == "headless":       # no picture: say where things stand instead
		var c = room.trams[maxi(room.riding, 0)].car if not key.begins_with("city_") else (room._train(room.ride.at) if not room.ride.is_empty() else null)
		print("%02d %s" % [shots, "%s doors %.2f roof %.2f you %s car %s" % [c.stage, c.k, c.roof, room.player.p, c.p] if c != null else "off"])
		shots += 1
		return
	root.get_texture().get_image().save_png("%s/ride_%s_%02d.png" % [out, key, shots])
	shots += 1

func _end() -> bool:
	OS.kill(OS.get_process_id())
	return true

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	var city := key.begins_with("city_")
	if frame == 3 and not city:
		g.visible = false
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		if city:
			var st: Dictionary = g.landing.st()
			st.site = key
			st.pad = g.landing.assign_pad(key)
			st.body = str(g.landing.site(key).body)
			g.landing.resumed = true
			g.sites.enter(key, int(st.pad), {"district": str(args[2]) if args.size() > 2 else "port"})
		else:
			var wi: int = g.db.capital_planet(g.db.system_by_key(key))
			g.S.current = wi
			g.exchange._swap(g.exchange.hall_scene({"wi": wi}), {"wi": wi, "label": "", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))})
	if city and g.entrances.on():
		g.entrances.skip()
	if frame < 34 or (g.scenes.busy() if city else g.exchange.busy()):
		return false
	room = g.sites.scene() if city else g.exchange.node
	if room == null:
		return false
	var over := _city() if city else _station()
	# only draw what is pictured, and a few frames before it for the floors to bake
	RenderingServer.render_loop_enabled = stills or shots == 0 or every - since % every <= 4
	return over

func _station() -> bool:
	since += 1
	if not started:
		if since < 3:
			return false
		started = true
		since = 0
		root.size = Vector2i(960, 540)
		var line := int(args[2]) if args.size() > 2 else 0
		var e := int(args[3]) if args.size() > 3 else 0
		if stills:
			line = 0
			e = 0
		_stand(line, e)
		return false
	game.entrances.stop()             # a warship seen outside would slow the clock
	if stills:
		if since < 6:
			return false
		_shot()
		at += 1
		since = 0
		if at >= room.stops.size():
			return _end()
		_stand(int(room.stops[at].line), int(room.stops[at].end))
		return false
	if since == 4:
		_shot()
		if room.has_method("ride_tube"):
			room.ride_tube(int(args[3]) if args.size() > 3 else 1)
		else:
			room.interact()
	elif since > 4 and since % every == 0:
		_shot()
		if room.riding < 0:
			return _end()
	return false

func _stand(line: int, e: int):
	if room.has_method("ride_tube"):
		for c in room.bank.cars:
			c.rest()
		room.player.p = room.stops[e if stills else line].p + Vector2(14, 8)
		room.cam = room.player.p
		room.update_near()
		return
	var s: Dictionary = room.stops.filter(func(q): return q.line == line and q.end == e)[0]
	var tr: Dictionary = room.trams[line]
	tr.at = float(tr.hi if (e == 0) == away else tr.lo)
	tr.wait = 5.0
	room._place_tram(tr)
	for c in room.bank.cars:
		c.rest()                    # you came by lift: done with it
	room.player.p = s.p + (Vector2(0, 26) if room.trams[line].car.out().y * float(tr.sides[e]) > 0.5 else Vector2(10, 10))
	room.cam = room.player.p
	room.update_near()

func _city() -> bool:
	if not started:
		started = true
		root.size = Vector2i(960, 540)
		room.player.p = room.map.stops[str(args[2]) if args.size() > 2 else "port"] + Vector2(60, -20)
		room.cam = room.player.p
		return false
	if not room.terrain.ready_for(room.view_rect, room.vox.view_tan) and room.ride.is_empty() and shots == 0:
		return false
	since += 1
	if since == 30:
		_shot()
		room._ride(str(args[3]) if args.size() > 3 else "market")
	elif since > 30 and since % every == 0:
		_shot()
		if room.ride.is_empty():
			return _end()
	return false
