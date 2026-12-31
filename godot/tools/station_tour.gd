extends SceneTree
## Dev tool: several screenshots of one station in one run, much quicker
## than station_shot.gd once each.
##   xvfb-run godot --fixed-fps 60 --path godot -s res://tools/station_tour.gd -- out_dir SYSTEM_KEY floor:x:y[:zoom[:secs]] ... (secs: how long the place has been running, for things that move)
## x and y are tiles on that floor (a station has one, 0); zoom 1 is what you see in
## the game, 0.3 takes in
## most of a station; floor:busy stands you in its thickest crowd,
## floor:mixed[:zoom] by humans, Oruun and Thessil who are together,
## floor:fest[:zoom[:secs[:south]]] at a festival's ground (TOUR_FEST=song or bloom),
## floor:at:<zone>:<n> at the n-th thing on sale in that shop, once the camera has leaned in,
## floor:ship:<hull key>[:zoom] aboard a ship on show at a tube station,
## floor:shop:<zone>[:zoom] on that shop's floor (guns, armour, ...), before the first prop of a model (vx_int_vending) or the great piece (wonder). Add "bench" to print frame times too. TOUR_PHONE=1: an
## iPhone's shape with the touch controls. TOUR_QUARTER=1: the Oruun quarter up in the tower, where there is one. TOUR_HOUR=12: the time of day there. NOHUD=1 hides the
## screen furniture.

var game: Node
var frame := 0
var out := "/tmp"
var sys_key := "clan_hold"
var stops: Array = []
var at := -1
var since := 0
var t0 := 0
var bench := false
var hold := Vector2.INF           # the camera stays here (before a great piece, its top would be off the screen)
var zoom0 := 0.0                # the station's own zoom

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	sys_key = args[1]
	for a in args.slice(2):
		if a == "bench":
			bench = true
		elif a.begins_with("--"):
			continue                # the game's own (--no-loading)
		else:
			var q := a.split(":")
			var z := float(q[3]) if q.size() > 3 else 1.0
			stops.append([int(q[0]), -1.0, -1.0, 1.0] if q[1] == "busy" else [int(q[0]), -2.0, 0.0, float(q[2]) if q.size() > 2 else 1.0] if q[1] == "mixed" else [int(q[0]), -3.0, float(q[4]) if q.size() > 4 else 0.0, float(q[2]) if q.size() > 2 else 1.0] if q[1] == "fest" else [int(q[0]), q[2], float(q[3]), -1.0] if q[1] == "at" else [int(q[0]), q[2], 0.0, z] if q[1] == "shop" else [int(q[0]), "ship:" + q[2], 0.0, z] if q[1] == "ship" else [int(q[0]), float(q[1]), float(q[2]), z])
			stops[-1].append(float(q[4]) if q.size() > 4 else -1.0)
	# nothing is drawn but the last frames before each picture: many times quicker without a graphics card.
	# Run with --fixed-fps 60, or the undrawn frames take no time in the game
	RenderingServer.render_loop_enabled = bench
	root.size = Vector2i(320, 180)      # small until the first stop: docking is slow to draw
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

## The spot with the most people round it on this floor.
func busiest(room, mixed := false) -> Vector2:
	var here: Array = room.crowd.npcs.filter(func(n): return int(n.fl) == int(room.fl))
	var best := Vector2.ZERO
	var most := -1
	for a in here:
		var k := here.filter(func(b): return absf(b.p.x - a.p.x) < 150.0 and absf(b.p.y - a.p.y) < 80.0).size()
		if mixed:
			var kinds := {}
			for b in here:
				if (b.p as Vector2).distance_to(a.p) < 110.0:
					kinds[room.crowd.people(b)] = true
			k = k * 0 if room.crowd.people(a) != "thessil" else k + kinds.size() * 50
		if k > most:
			most = k
			best = a.p
	return best + Vector2(0, 14)

func _process(_dt: float) -> bool:
	frame += 1
	if OS.has_environment("TOUR_LOG"):
		print("f%d at%d %d" % [frame, at, Time.get_ticks_msec()])
	var g = game
	if frame == 3:
		g.visible = false                   # space is slow to draw and not wanted
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		if OS.has_environment("TOUR_HOUR"):        # the station's clock: shops keep hours
			g.S.play_time = (float(OS.get_environment("TOUR_HOUR")) - 9.0) * 60.0
		g.rebuild_all()
		var wi: int = g.db.capital_planet(g.db.system_by_key(sys_key))
		g.S.current = wi
		for q in g.exchange.ports(wi):
			if str(q.kind) == "exchange":
				g.S.player = q.entry
				var o := {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
				if OS.has_environment("TOUR_FEST"):      # song or bloom, and how far the light turns to it
					var f := OS.get_environment("TOUR_FEST").split(":")
					o["festival"] = f[0]
					o["festival_dim"] = float(f[1]) if f.size() > 1 else 1.0
				if OS.has_environment("TOUR_QUARTER"):   # the Oruun's rooms up in its tower
					o["quarter"] = true
				g.exchange._swap(g.exchange.hall_scene(o), o)      # straight in: the hangar is slow to draw
				break
	if frame < 40 or g.exchange.busy():
		return false
	var room = g.exchange.node
	if room == null:
		return false
	if not room.has_method("open_modal"):
		g.exchange.to_concourse()
		return false
	since += 1
	if hold != Vector2.INF:
		room.cam = hold
	RenderingServer.render_loop_enabled = bench or (at >= 0 and since >= (3 if stops[at][3] >= 0.0 else 258))
	if at >= 0 and since == 6:
		t0 = Time.get_ticks_usec()
	if at >= 0 and stops[at][3] > 0.0 and "lean" in room:
		room.lean.reset()              # these show the place, not what you stand at
	if at >= 0 and since < (26 if bench else 270 if stops[at][3] < 0.0 else 8):
		return false
	if at >= 0:
		var s: Array = stops[at]
		if bench:
			print("%s %d:%d:%d  %.1f ms a frame, %d quads" % [sys_key, s[0], int(s[1]), int(s[2]), (Time.get_ticks_usec() - t0) / 20000.0, room.vox.drawn])
		root.get_texture().get_image().save_png("%s/%s_%d_%d_%d.png" % [out, sys_key, s[0], int(s[1]), int(s[2])])
	if at < 0:
		root.size = Vector2i(1600, 900) if not OS.has_environment("TOUR_SMALL") else Vector2i(960, 540)
		if OS.has_environment("TOUR_PHONE"):
			root.size = Vector2i(1704, 786)
			g.set_touch(true)
	if OS.has_environment("NOHUD"):
		room.panel.visible = false
		g.ui.visible = false
		g.foot_map.visible = false
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	var n: Array = stops[at]
	hold = Vector2.INF
	if n[0] != room.fl:
		room.enter_floor(n[0])
	if n[1] is String and n[1].begins_with("ship:"):
		var key: String = n[1].substr(5)
		for d in room.rooms.show.ships:
			if d.key == key:
				room.player.p = d.foot
				room.rooms.show.step(0.0)
				room.player.p = d.ship.clear_near(d.ship.tile(d.ship.cc, d.ship.deck * 0.6))
				room.player.face = -PI * 0.5
				n[1] = int(d.hull)
	elif n[1] is String and n[1].begins_with("vx_"):          # floor:shop:<model>: before the first of that prop
		var l: Array = room.props[n[0]].filter(func(pr): return str(pr[0]) == n[1])
		print("%s: %d of them" % [n[1], l.size()])
		room.player.p = l[0][1] + Vector2(0, 30.0) if not l.is_empty() else room.player.p
		n[1] = hash(n[1]) % 1000
		n[2] = 0
	elif n[1] is String and n[3] < 0.0:
		var z: int = preload("res://src/stations/shop_items.gd").zone_index(n[1])
		var l: Array = room.displays.filter(func(d): return int(d.zone) == z)
		var d: Dictionary = l[int(n[2]) % l.size()]
		print("%s %d of %d: %s" % [n[1], n[2], l.size(), str(d.item)])
		room.player.p = d.get("ap", d.p + Vector2(0, 19))
		room.player.face = -PI * 0.5
		n[1] = 900 + int(n[2])
	elif n[1] is String and n[1] == "wonder":               # floor:shop:wonder: before the station's great piece
		room.player.p = room.wonders.list[0].p + Vector2(0, 118.0)
		hold = room.player.p - Vector2(0, 130.0)
		n[1] = 7
		n[2] = 0
	elif n[1] is String:
		var r: Rect2 = room.shop_rect(preload("res://src/stations/shop_items.gd").zone_index(n[1]))
		n[1] = (r.position.x + r.size.x * 0.5) / room.T
		n[2] = (r.position.y + r.size.y * 0.62) / room.T
		room.player.p = Vector2(n[1], n[2]) * room.T
	elif n[1] == -3.0:                  # floor:fest[:zoom[:secs[:how far south]]]: the festival's ground
		room.player.p = room.fest.c + Vector2(0, 130.0 + n[2])
	else:
		room.player.p = room.at(n[0], n[1], n[2]) if n[1] >= 0.0 else busiest(room, n[1] < -1.5)
	room.cam = room.player.p
	if OS.has_environment("TOUR_CLEAN"):       # the place alone, no panels over it
		for q in room.get_children():
			if q is CanvasItem and q != room.world and q != room.bg and q != room.get("sky") and not q is ColorRect:
				q.visible = false
		for q in root.find_children("*", "CanvasLayer", true, false):
			if not q.is_ancestor_of(room):
				q.visible = false
	if zoom0 == 0.0:
		zoom0 = room.ZOOM
	room.ZOOM = zoom0 * (float(n[3]) if n[3] > 0.0 else 1.0)
	if n[4] >= 0.0:
		room.t = n[4]
	return false
