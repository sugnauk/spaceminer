extends SceneTree
## Dev tool: the walkable decks of several ships in one run (maker-styled
## cabins, stations/ship_layout.gd).
##   xvfb-run godot --path godot -s res://tools/ship_tour.gd -- out_dir STOP ...
## STOP is hull[:where[:row[:zoom]]]: where is "air" (walking her in space),
## "bay" (a station hangar) or "home" (your own hangar); row is how far aft
## you stand, 0 the nose to 1 the ramp, or a room ("hab", "cargo", "bridge",
## "bay", "engine"); zoom multiplies the usual one; a fifth part is how full
## her hold is, 0 to 1 (nomad:air:0.5:1:0.9). "bench" prints frame times,
## --size=1280x1100 sets the picture's, --no-loading skips the start-up screen.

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
	root.size = Vector2i(1280, 720)
	for a in args.slice(1):
		if a == "bench":
			bench = true
		elif a.begins_with("--size="):
			root.size = Vector2i(int(a.get_slice("=", 1).get_slice("x", 0)), int(a.get_slice("x", 1)))
		elif a.begins_with("--"):
			continue                 # --no-loading: no start-up screen over the first picture
		else:
			stops.append(a)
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
	var s = node.ship
	var row := 0.4
	if q.size() > 2 and q[2] != "":
		var r0: int = s.first_row(q[2])
		row = q[2].to_float() if r0 < 0 else (r0 + s.last_row(q[2]) + 1.0) * 0.5 / s.deck
	if q.size() > 3:
		node.zoom *= q[3].to_float()
	node.player.p = s.tile(s.cc, s.deck * row)
	node.player.seated = false
	node.player.face = -PI * 0.5
	node.cam = node.player.p

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 20:
		return false
	if frame == 20:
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
