extends SceneTree
## Dev tool: several screenshots of one on-foot contract site in one run,
## much quicker than site_shot.gd once each.
##   xvfb-run godot --path godot -s res://tools/site_tour.gd -- out_dir JOB SEED [bench] SPOT ...
## JOB picks the theme (clear: derelict, raid: bunker, vault: facility,
## defend: outpost, bounty: cave, beam: a puzzle chamber, SEED its index),
## or is a hull model (vx_ship_packhorse): that ship boarded, lawful if SEED is odd.
## SPOT is "map", a room index, "x:y" in tiles, or "hall" (the corridor tile
## farthest from every room). "power" throws a deserted station's breaker
## first; "quiet" removes the guards. "bench" prints frame times.

var game: Node
var frame := 0
var out := "/tmp"
var job := "clear"
var seed_n := 4242
var stops: Array = []
var at := -1
var since := 0
var t0 := 0
var bench := false
var power := false
var quiet := false

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	job = args[1]
	seed_n = int(args[2])
	for a in args.slice(3):
		match a:
			"bench": bench = true
			"power": power = true
			"quiet": quiet = true
			_: stops.append(a)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true          # god mode, not saved
		g.settings[g.devmode.GOD] = true
		if job.begins_with("vx_"):
			g.S.player = Vector2(1600, 0)
			var o: Dictionary = g.combat.spawn(int(g.S.current), "concord" if seed_n % 2 == 1 else "rust", "corvette", g.S.player + Vector2(40, 0))
			o.merge({"model": job, "trader": true, "call": "KX-%d" % seed_n, "outlaw": seed_n % 2 == 0, "goods": {"parts": 12, "meds": 10}, "disabled": true, "hp": 1.0}, true)
			g.boarding.board(o)
			return false
		var m: Dictionary = g.ground.make_offer(false, "beam") if job == "beam" else g.ground.make_offer(false)
		if job == "beam":
			m.chamber = seed_n
		else:
			m.merge({"type": job, "foe": "guard", "tier": 3, "seed": seed_n}, true)
		m.wi = int(g.S.current)
		g.ground.st().active = m
		g.ground.board()
	if frame < 40 or g.scenes.busy() or g.scenes.mode != "derelict" or g.scenes.mode_node == null:
		return false
	var room = g.scenes.mode_node
	if at < 0:
		if quiet:
			for e in room.enemies:
				e.dead = true
			if not room.sec.is_empty():
				room.sec["found"] = room.enemies.duplicate()
		if power and not room.power.is_empty():
			room.SitePower.restore(room, true)
		if bench:
			var kinds := {}
			for pr in room.props:
				if str(pr[0]).begins_with("vx_sd_"):
					kinds[pr[0]] = int(kinds.get(pr[0], 0)) + 1
			var t1 := Time.get_ticks_usec()
			var again = room.SiteDepth.new(room)
			print("built in %d ms: %d mass, %d platforms, %d channels, %s" % [(Time.get_ticks_usec() - t1) / 1000, room.sdepth.mass.size(), room.sdepth.isles.size(), room.sdepth.chans.size(), str(kinds)])
			again = null
	since += 1
	if at >= 0 and since == 6:
		t0 = Time.get_ticks_usec()
	if at >= 0 and since < (20 if bench else 8):
		return false
	if at >= 0:
		if bench:
			print("%s %s  %.1f ms a frame, %d quads" % [job, stops[at], (Time.get_ticks_usec() - t0) / 14000.0, room.vox.drawn])
		root.get_texture().get_image().save_png("%s/%s_%d_%s.png" % [out, job, seed_n, str(stops[at]).replace(":", "_")])
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	var s := str(stops[at])
	room.overview = 0.0
	if s == "map":
		room.overview = 0.32
	elif s == "hall":
		var best := -1.0
		for q in room.tiles:
			var p: Vector2 = (Vector2(q) + Vector2(0.5, 0.5)) * room.T
			var d := INF
			for r: Rect2i in room.rooms:
				d = minf(d, p.distance_to(p.clamp(Vector2(r.position) * room.T, Vector2(r.end) * room.T)))
			if d > best and d < INF and not room.blocked(p, 8.0):
				best = d
				room.player.p = p
	elif ":" in s:
		room.player.p = Vector2(float(s.get_slice(":", 0)), float(s.get_slice(":", 1))) * room.T
	else:
		room.player.p = room.clear_spot(room.room_centre(int(s)))
	room.cam = room.player.p
	return false
