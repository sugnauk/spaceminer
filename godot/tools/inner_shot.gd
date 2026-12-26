extends SceneTree
## Dev tool: the doors between a ship's rooms (art/gangway_kits.gd WAYS) in the
## game, shut, moving and open: a row of pictures a door.
##   xvfb-run -a godot --path godot -s res://tools/inner_shot.gd -- out.png HULL:n[:ks[:zoom[:side]]] ...
## n: which door, 0 the foremost; ks: stops between commas (0,0.5,1); side: how
## far aft of it you stand, in tiles (1.6; less than 0 is ahead of it).

const CELL := Vector2i(620, 420)
var game: Node
var frame := 0
var out := ""
var stops: Array = []
var at := -1
var i := 0
var wait := 0
var node = null
var door: Dictionary
var ks: Array = []
var sheet: Image

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	stops = Array(a.slice(1))
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func enter(stop: String):
	var g = game
	var q := stop.split(":")
	for n in range(g.db.data.HULLS.size()):
		if str(g.db.hull(n).key) == q[0]:
			g.S.hull_owned.append(n)
			g.S.hull_id = n
	g.exchange._swap(g.exchange.HANGAR, {"aboard": true, "label": "ABOARD"})
	node = g.exchange.node
	node.hud.visible = false
	for c in node.get_children():
		if c is Control and c.get("deco_btn") != null:
			c.deco_btn.modulate.a = 0.0
	node.zoom *= q[3].to_float() if q.size() > 3 else 1.6
	door = node.ship.way.doors[int(q[1])]
	ks = Array((q[2] if q.size() > 2 else "0,0.5,1").split(",")).map(func(s): return float(s))
	node.player.seated = false
	node.player.p = door.p + Vector2(0, 24.0 * (q[4].to_float() if q.size() > 4 else 1.6))
	node.player.face = -PI * 0.5
	node.cam = node.player.p

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 20:
		return false
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		root.size = Vector2i(1280, 720)
	wait += 1
	if at >= 0 and node.cut != null:
		node.cut.k = maxf(node.cut.k, 0.99)
	if at >= 0 and i < ks.size():
		node.ship.way.hold_in = ks[i]
		node.player.p = door.p + Vector2(0, node.player.p.y - door.p.y)
	var first := (60 if at == 0 else 12) if i == 0 else 0      # (the title fades out)
	if at >= 0 and wait == first + 1:
		RenderingServer.render_loop_enabled = true
	if at < 0 or wait == first + 4:
		if at >= 0:
			var im := root.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			if sheet == null:
				sheet = Image.create(CELL.x * ks.size(), CELL.y * stops.size(), false, Image.FORMAT_RGB8)
			var mid := Vector2i(node.to_screen(door.p, 12.0)) if node.has_method("to_screen") else im.get_size() / 2
			sheet.blit_rect(im, Rect2i((mid - CELL / 2).clamp(Vector2i.ZERO, im.get_size() - CELL), CELL), Vector2i(CELL.x * i, CELL.y * at))
			i += 1
		wait = 0
		if at < 0 or i >= ks.size():
			at += 1
			i = 0
			if at >= stops.size():
				sheet.save_png(out)
				quit()
				return false
			RenderingServer.render_loop_enabled = false
			enter(stops[at])
	return false
