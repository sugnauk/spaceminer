extends SceneTree
## Dev tool: a station's storage deck (stations/store_deck.gd), staged and saved
## as screenshots. Run under xvfb-run:
##   godot --path godot --fixed-fps 20 -s res://tools/store_shot.gd -- out_dir hatch|lock seed[:map] spot [spot ...] [clean] [bench]
## Spots:
##   all        the whole deck, small       space   the outside, from your ship
##   0 .. 9     in that room (store_deck.gd PLACES)
##   start      where you come in           <use>   at that thing (open, cage, cut, crane, breaker)
##   guard      in front of a guard         hand    a dock hand who has seen you
##   load       robots carrying goods out   crane   a container in the air
##   patrol     out of the goods lift       dark    the breaker pulled
const HOLD := 34
var game: Node
var a: PackedStringArray
var spots: Array = []
var clean := false
var bench := false
var frame := 0
var at := 0
var since := 0
var sc = null
var us := 0.0
var n := 0

func _initialize():
	a = OS.get_cmdline_user_args()
	for x in a.slice(3):
		if x == "clean":
			clean = true
		elif x == "bench":
			bench = true
		else:
			spots.append(x)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame < 10 or g.scenes.busy():
		return false
	if spots[0] == "space" and since > 0:
		_space()
		return false
	if sc == null:
		if g.scenes.in_mode() and g.scenes.mode == "store":
			sc = g.scenes.mode_node
		elif g.scenes.in_mode():
			g.scenes.exit({})
		else:
			_enter()
		return false
	sc.hud.visible = not clean
	if clean:
		for l in root.find_children("*", "CanvasLayer", true, false):
			if l.get_script() != null and str(l.get_script().resource_path).begins_with("res://src/ui/"):
				l.offset.x = 9000.0
	if since == 0 or since == HOLD - 4:
		RenderingServer.viewport_set_active(root.get_viewport_rid(), since > 0)
	since += 1
	if since == 1:
		_set_up(spots[at])
	sc.player.hp = 9999.0
	if spots[at] != "patrol":            # nobody looks up at a still
		for e in sc.enemies:
			e.notice = minf(float(e.notice), 0.3)
	if bench and since > 12:
		us += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		n += 1
	if since < HOLD:
		return false
	if bench:
		print("%s: %.1f ms of game code a frame, %d quads, %d enemies" % [spots[at], us / n, sc.vox.drawn, sc.enemies.size()])
	root.get_texture().get_image().save_png("%s/store_%s%s.png" % [a[0], spots[at], "_map2" if sc.second() else ""])
	at += 1
	since = 0
	us = 0.0
	n = 0
	if at >= spots.size():
		OS.kill(OS.get_process_id())
		return true
	return false

func _enter():
	var g = game
	g.ui.menu = false
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	var m: Dictionary = g.sraid.offer_at(int(g.S.current), int(a[2].get_slice(":", 0)))
	if ":" in a[2]:
		m.map = int(a[2].get_slice(":", 1))
		m.lay = int(a[2].get_slice(":", 0))
	m.way = a[1]
	g.ground.st().active = m
	if spots[0] == "space":
		_space()
		return
	g.ground.board()

func _space():
	var g = game
	if since == 0:
		g.S.player = g.sraid.port(int(g.S.current), a[1]).p + Vector2(-60, 160)
		g.S.velocity = Vector2.ZERO
		g.camera.position = g.S.player
		g.zoom = 1.4
		g.zoom_target = 1.4
		g.S.fuel = 50.0
		g.S.raiders = []
	g.ui.visible = false
	g.ground.armed = false
	since += 1
	if since > 45:
		root.get_texture().get_image().save_png("%s/store_space_%s.png" % [a[0], a[1]])
		OS.kill(OS.get_process_id())

func _go(p: Vector2, look := Vector2.INF):
	sc.player.p = sc.clear_spot(p)
	sc.cam = sc.player.p
	if look != Vector2.INF:
		sc.aim = (look - sc.player.p).normalized()

func _set_up(spot: String):
	sc.overview = 0.0
	match spot:
		"all":
			sc.overview = 0.15 if not sc.second() else 0.12
			sc.cam = Vector2(sc.mw, sc.mh) * sc.T * 0.5
		"start":
			_go(sc.player.p)
		"guard":
			for e in sc.enemies:
				if int(e.room) == sc.STORE:
					_go(e.p + Vector2(-60, 90), e.p)
					return
		"hand":
			for h in sc.hands:
				if int(h.room) == sc.YARD:
					_go(h.p + Vector2(50, 110), h.p)
					h.st = "run"
					h.to = sc._nearest_call(h.p)
					return
		"dark":
			sc.dark_t = 40.0
			sc.relight()
			_go(sc.room_centre(sc.STORE) + Vector2(0, 40))
		"load", "crane", "patrol":
			sc.stage(spot)
			_go(sc.stage_p)
			since = HOLD - 12
		_:
			if spot.is_valid_int():
				_go(sc.room_centre(int(spot)) + Vector2(0, 30))
				return
			for u in sc.uses:
				if str(u.k) == spot:
					_go(u.p + Vector2(0, 6), u.p + Vector2(0, -20))
					return
