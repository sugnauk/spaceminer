extends SceneTree
## Dev tool: stills of the Broadside cup (broadside/cup*.gd) in the game.
##   xvfb-run -a godot --path godot --fixed-fps 20 -s res://tools/cup_shot.gd -- out_dir stop ...
## Stops: board (the names, before the first match), semi (after it), lamps and
## fleet (the deck, two ways), trophies, cards (the winner's card, three ways).
## trophy=<model>, at=<system key>.

const Tile := preload("res://src/broadside/album_tile.gd")
const Edition := preload("res://src/broadside/edition.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Look := preload("res://src/broadside/look.gd")
const Page := preload("res://src/broadside/cup_page.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")

var game: Node
var frame := 0
var out := "/tmp"
var key := "crossroads"
var trophy := "vx_cup_orbit"
var stops: Array = []
var i := -1
var since := 0
var over: CanvasLayer

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	for a in args.slice(1):
		if a.begins_with("--"):
			continue
		if a.begins_with("at="):
			key = a.substr(3)
		elif a.begins_with("trophy="):
			trophy = a.substr(7)
		else:
			stops.append(a)
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _start():
	var g = game
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.credits = 5000.0
	var si: int = g.db.system_by_key(key)
	g.S.current = g.universe.station_planet(si)
	g.rocks.ensure(int(g.S.current))
	g.broadside.cup.plan("lanes", si, "galactic", "palatine", 14)
	root.size = Vector2i(1600, 900)

func _sheet() -> Control:
	var c := Control.new()
	c.size = Vector2(1600, 900)
	c.draw.connect(func(): Look.bed(c, Rect2(6, 6, 1588, 888), Color("#141b26"), Color("#8a6430"), Color("#ff9e42"), load("res://src/broadside/board.gd").glow_tex()))
	over.add_child(c)
	return c

func _go(s: String):
	var g = game
	if over != null:
		over.queue_free()
	over = CanvasLayer.new()
	over.layer = 90
	root.add_child(over)
	if s in ["lamps", "fleet"]:
		if g.exchange.node != null:
			g.exchange._unmount()
		var wi := int(g.S.current)
		g.exchange._swap(g.exchange.SCENE, {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.db.system_of(wi)), "cup": s, "cup_trophy": trophy})
		var room = g.exchange.node
		room.player.p = room.cup.c + Vector2(0, 100)
		room.player.face = -PI * 0.5
		room.cam = room.cup.c + Vector2(0, -30)
		g.ui.visible = false
		return
	if s in ["board", "semi"]:
		var b = load("res://src/broadside/board.gd").new(g, null)
		over.add_child(b)
		if s == "semi":
			g.broadside.cup.played(true)
		var p = Page.new(b)
		p.trophy = trophy
		b._page(p)
		return
	var c := _sheet()
	if s == "trophies":
		var st = Stage3D.new(g)
		st.size = c.size
		c.add_child(st)
		st.begin()
		for n in range(3):
			var at := Control.new()
			at.position = Vector2(60 + n * 500, 90)
			at.size = Vector2(480, 640)
			c.add_child(at)
			st.show_item("t%d" % n, at, ["vx_cup_orbit", "vx_cup_prow", "vx_cup_gate"][n], {"lie": "up", "yaw": 0.45 - PI * 0.5, "pitch": 0.3, "room": 0.96, "fit": true, "life": false})
			_name(c, ["A   Orbit", "B   Prow", "C   Gate"][n], 60 + n * 500, 480)
		st.finish()
	else:
		var n := 0
		for k in ["enamel", "cast", "glass"]:
			for q in range(2):
				var im := SubViewportContainer.new()
				var vp := SubViewport.new()
				vp.size = Vector2i(460, 376)
				vp.transparent_bg = true
				im.add_child(vp)
				im.position = Vector2(70 + n * 500, 32 + q * 390)
				c.add_child(im)
				var t = Tile.new(g, Ships.card(["palatine", "ghostrunner"][q]), "cup", 150.0, "Champion")
				t.scale = Vector2(3, 3)
				vp.add_child(t)
				t.draw.connect(func(): pass)
				t.set_meta("k", k)
				looks.append([vp, k, t])
			_name(c, ["A   Enamel", "B   Cast in gold", "C   Stained glass"][n], 70 + n * 500, 460)
			n += 1

var looks: Array = []

func _name(c: Control, text: String, x: float, w: float):
	c.draw.connect(func(): c.draw_string(Look.FACE, Vector2(x, 856), text, HORIZONTAL_ALIGNMENT_CENTER, w, 34, Color("#f2c78a")))

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 3:
		game.visible = false
	if frame == 20:
		_start()
	RenderingServer.render_loop_enabled = since >= 8 or not looks.is_empty()      # slow without a graphics card
	if frame < 30:
		return false
	since += 1
	if i >= 0 and i < stops.size() and stops[i] in ["lamps", "fleet"]:
		game.exchange.node.cam = game.exchange.node.cup.c + Vector2(0, -14)
	if not looks.is_empty():         # one look at a time: it is a setting for all of them
		var n := since / 3
		for l in looks:
			var on: bool = n < 3 and l[1] == ["enamel", "cast", "glass"][n]
			l[0].render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
			if on:
				Edition.cup_look = l[1]
				l[2].queue_redraw()
	if i >= 0 and since == 14:
		root.get_texture().get_image().save_png("%s/%s.png" % [out, stops[i]])
		print("saved ", stops[i])
	if i < 0 or since > 14:
		i += 1
		since = 0
		if i >= stops.size():
			OS.kill(OS.get_process_id())
			return true
		_go(stops[i])
	return false
