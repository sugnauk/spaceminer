extends SceneTree
## Dev tool: what moves inside the ships (stations/ship_moves.gd), stopped at a
## moment, in the running game.
##   K=0.5 T=3 xvfb-run godot --path godot -s res://tools/moves_shot.gd -- out_dir --no-loading STOP ...
## K: how far open everything that opens stands, 0 to 1 (left out: it answers to
## where you are). T: seconds the machines have run. AT=x,y: you stand that many
## tiles right of the middle, and that many aft of the nose.
## STOP is hull[:where[:row[:zoom]]]: where is "air" (walking her in space),
## "bay" (a station hangar) or "home" (your own hangar); row is how far aft
## you stand, 0 the nose to 1 the ramp, or a room ("hab", "cargo", "bridge",
## "bay", "engine"); zoom multiplies the usual one; a fifth part is how full
## her hold is, 0 to 1 (nomad:air:0.5:1:0.9). "bench" prints frame times.

var game: Node
var frame := 0
var out := "/tmp"
var stops: Array = []
var at := -1
var since := 0
var node
var bench := false
var t0 := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	for a in args.slice(1):
		if a == "bench":
			bench = true
		elif not a.begins_with("--"):
			stops.append(a)
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1500, 1500)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func enter(stop: String):
	var q := stop.split(":")
	var g = game
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == q[0]:
			if not g.S.hull_owned.has(i):
				g.S.hull_owned.append(i)
			g.S.hull_id = i
	if q.size() > 4:
		g.S.cargo.fill(0)
		var n := int(g.db.hull(g.S.hull_id).cargo) * int(g.ship.CELL_UNITS) * q[4].to_float()
		for part in [[1, 0.35], [3, 0.3], [6, 0.2], [0, 0.15]]:
			g.S.cargo[part[0]] = roundi(n * part[1])
	var where := q[1] if q.size() > 1 else "air"
	var o := {"wi": int(g.S.current), "bay": 1, "label": "DEV", "sub": ""}
	if where == "air":
		o = {"aboard": true, "label": "ABOARD"}
	elif where == "home":
		o["home"] = true
	g.exchange._swap(g.exchange.HANGAR, o)
	node = g.exchange.node
	node.hud.visible = false
	for c in node.get_children():
		if c is Control and c.get("deco_btn") != null: c.deco_btn.modulate.a = 0.0
	var s = node.ship
	var row := 0.4
	if q.size() > 2 and q[2] != "":
		var r0: int = s.first_row(q[2])
		row = q[2].to_float() if r0 < 0 else (r0 + s.last_row(q[2]) + 1.0) * 0.5 / s.deck
	if q.size() > 3:
		node.zoom *= q[3].to_float()
	node.player.p = s.tile(s.cc, q[2].to_float() * s.deck if OS.has_environment("NOSE") else s.deck * 0.5 + 1.0)
	node.player.seated = false
	node.player.face = -PI * 0.5
	if OS.has_environment("AT"):
		var at_p := OS.get_environment("AT").split(",")
		node.player.p = s.tile(s.cc + at_p[0].to_float(), at_p[1].to_float())
	print("%s: %d rows, you at row %.1f, %d moving pieces" % [q[0], s.deck, (node.player.p.y - s.tile(0, 0).y) / 24.0, s.moves.pieces.size()])
	node.cam = node.player.p
	var open_k := OS.get_environment("K").to_float() if OS.has_environment("K") else -1.0
	s.moves.hold = open_k
	var secs := OS.get_environment("T").to_float() if OS.has_environment("T") else 0.0
	while secs > 0.0:
		s.moves.step(0.05, [node.player.p], where == "air")
		secs -= 0.05

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 20:
		return false
	if frame == 20:
		if g.loading != null and is_instance_valid(g.loading):
			g.loading.queue_free()
			g.loading = null
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.cargo[1] = 8
		g.S.cargo[18] = 12
	since += 1
	# software rendering is slow: only the frames that count are drawn
	if at >= 0 and since < 14 and node.cut != null:
		node.cut.k = maxf(node.cut.k, 0.99)      # open at once
	if at >= 0 and since == 14:
		RenderingServer.render_loop_enabled = true
	if at >= 0 and since == 16:
		t0 = Time.get_ticks_usec()
	var last := 21 if bench else 17
	if at >= 0 and since == last:
		if bench:
			print("%s %.0f ms a frame" % [stops[at], (Time.get_ticks_usec() - t0) / 5000.0])
		root.get_texture().get_image().save_png("%s/%s.png" % [out, str(stops[at]).replace(":", "_")])
	if at < 0 or since == last:
		at += 1
		since = 0
		if at >= stops.size():
			quit()
			return false
		RenderingServer.render_loop_enabled = false
		enter(stops[at])
	return false
