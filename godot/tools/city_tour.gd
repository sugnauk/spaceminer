extends SceneTree
## Dev tool: several screenshots of one capital city in one run.
##   xvfb-run godot --path godot -s res://tools/city_tour.gd -- out_dir SITE_KEY district:x:y [district:x:y ...]
## District is port, market or show; x and y are tiles in it, or "all" for
## tiles of the whole city. A fourth number sets the city's clock (city_day.gd),
## and "shop:cafe:0:23" or "yard:0:0:14" goes to a shop's front or the dock
## hands, "clean:0:0:14" or "guard:0:0:22" to somebody on duty,
## "vx_city_stall:0:2" two rows south of the first of that prop,
## "reg:0:0:14" to a regular saying hello, "chat:0:0:14" to people in a group. Add "bench" to print
## frame times, "nohud" to hide the HUD, "zoom=1.5" for a wider or closer view than the default.

var game: Node
var frame := 0
var out := "/tmp"
var key := "city_terra"
var stops: Array = []
var at := -1
var since := 0
var t0 := 0
var bench := false
var zoom := 0.0
var here := ""
var nohud := false
var seen = null

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	key = args[1]
	for a in args.slice(2):
		if a == "bench":
			bench = true
		elif a == "nohud":
			nohud = true
		elif a.begins_with("zoom="):
			zoom = float(a.trim_prefix("zoom="))
		else:
			var q := a.split(":")
			stops.append([q[0], q[1] if q[0] == "shop" else float(q[1]), float(q[2]), float(q[3]) if q.size() > 3 else -1.0])
	root.size = Vector2i(1600, 900) if not OS.has_environment("TOUR_SMALL") else Vector2i(960, 540)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false                  # the start-up screen hides the world
	frame += 1
	Engine.time_scale = 10.0 if g.scenes.mode == "landing" else 1.0      # nobody wants to watch the way down here
	if g.scenes.mode == "landing" and is_instance_valid(g.scenes.mode_node):
		g.scenes.mode_node.visible = false
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.current = g.db.capital_planet(int(g.landing.site(key).si))       # what is sold there, and by whom
		var st: Dictionary = g.landing.st()
		st.site = key
		st.pad = g.landing.assign_pad(key)
		st.body = str(g.landing.site(key).body)
		g.landing.resumed = true
		_open("all" if str(stops[0][0]) in ["shop", "yard", "clean", "guard", "reg", "chat"] or str(stops[0][0]).begins_with("vx_") else str(stops[0][0]))
	if frame < 30 or g.scenes.busy():
		since = 0                     # the veil takes a few frames to clear
		return false
	var sc = g.sites.scene()
	if g.entrances.on():
		g.entrances.skip()            # the first sight of the city
	if sc == null:
		_open(here)
		return false
	if at >= 0 and sc != seen:            # a fresh scene: go to the stop again
		at -= 1
	if at >= 0:
		since += 1
		# the ground bakes one chunk a frame: wait for all of it
		if not sc.terrain.ready_for(sc.view_rect, sc.vox.view_tan):
			since = mini(since, 0)
			t0 = 0
			sc.vox.visible = false        # nobody looks yet: spend the time on the ground
			return false
		sc.vox.visible = true
		if since < 4:
			return false
		if bench and since == 4:
			t0 = Time.get_ticks_usec()
		if bench and since < 24:
			return false
		var s: Array = stops[at]
		if bench:
			printerr("%s %d:%d  %.1f ms a frame, %d quads" % [s[0], int(s[1]), int(s[2]), (Time.get_ticks_usec() - t0) / 20000.0, sc.vox.drawn])
		root.get_texture().get_image().save_png("%s/%s_%s_%s_%d%s.png" % [out, key, s[0], str(s[1]).get_slice(".", 0), int(s[2]), "" if s[3] < 0.0 else "_%02d" % int(s[3])])
	if at + 1 >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	var n: Array = stops[at + 1]
	at += 1
	seen = sc
	since = 0
	if zoom > 0.0:
		sc.zoom = zoom
	sc.hud.visible = not nohud
	var off := Vector2.ZERO
	for a in sc.map.areas:
		if str(a.d) == str(n[0]):
			off = Vector2(a.r.position)
	if n[3] >= 0.0:
		g.S.play_time = fposmod(n[3] - g.routines.FIRST, 24.0) * g.routines.HOUR
		sc.day.settle()
	if str(n[0]) == "shop":
		sc.player.p = sc.day.shops.filter(func(x): return x.id == n[1])[0].door + Vector2(50, 26)
	elif str(n[0]) in ["clean", "guard"]:
		sc.player.p = sc.day.staff.filter(func(q): return str(q.rt.kind) == n[0])[int(n[1])].p + Vector2(40, 30)
	elif str(n[0]) == "reg":
		sc.player.p = sc.regulars.all[int(n[1])].p + Vector2(30, 22)
	elif str(n[0]) == "chat":
		var l: Array = sc.npcs.filter(func(q): return q.get("ring") != null and is_same(q.ring.who[0], q))
		l.sort_custom(func(a, b): return a.ring.who.size() > b.ring.who.size())
		sc.player.p = l[int(n[1])].ring.mid + Vector2(44, 34)
	elif str(n[0]).begins_with("vx_"):          # model:nth:rows south of it
		var l: Array = sc.props.filter(func(pr): return str(pr[0]) == n[0])
		print("%s: %d of them" % [n[0], l.size()])
		if not l.is_empty():
			sc.player.p = l[int(n[1]) % l.size()][1] + Vector2(0, n[2] * sc.T)
	elif str(n[0]) == "yard":
		sc.player.p = (sc.day.sites[0].a + sc.day.sites[0].b) * 0.5 + Vector2(0, 62)
	else:
		sc.player.p = sc._free_spot((Vector2(n[1], n[2]) + off) * sc.T)
	sc.cam = sc.player.p
	sc._process(0.0)
	if str(n[0]) == "reg":
		sc.regulars.greeted.clear()
		sc.regulars.hello(sc.regulars.all[int(n[1])])
		sc.talk.cur.len = 90.0
		sc.regulars.all[int(n[1])].hail = 60.0
	return false

func _open(d: String):
	here = d
	if d == "all":
		d = "port"
	if game.scenes.in_mode():
		var o: Dictionary = game.scenes.mode_opts.duplicate()
		o.district = d
		game.scenes.switch("surface", o)
	else:
		game.sites.enter(key, int(game.landing.st().pad), {"district": d})
