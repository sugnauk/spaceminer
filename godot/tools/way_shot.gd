extends SceneTree
## Dev tool: a ship's stern door and ramp or stairs (art/gangway.gd) in the
## game, stopped part way, as a strip of stills.
##   xvfb-run -a godot --path godot -s res://tools/way_shot.gd -- out.png HULL[:where[:row]] ... [ks=0,0.4,0.7,1] [zoom=1.6]
## where: bay (a station hangar), next (the ship in the next bay), home, or pad
## (a landing pad on a planet).
## row: how far aft you stand, 0 the nose to 1 the stern; past 1 you are outside.
## One row of pictures a ship; a pad goes last.

const CELL := Vector2i(560, 480)
var game: Node
var frame := 0
var out := ""
var stops: Array = []
var ks: Array = [0.0, 0.4, 0.7, 1.0]
var zoom := 1.6
var at := -1
var i := 0
var wait := 0
var node = null
var sheet: Image

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	for s in a.slice(1):
		if s.begins_with("ks="):
			ks = Array(s.trim_prefix("ks=").split(",")).map(func(q): return float(q))
		elif s.begins_with("zoom="):
			zoom = float(s.trim_prefix("zoom="))
		else:
			stops.append(s)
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
	var where := q[1] if q.size() > 1 else "bay"
	if g.scenes.mode_node != null:       # one landing pad a run, and last
		push_warning("put the pad last")
	if where == "pad":
		var key := ""
		for st in g.sites.all():
			if key == "" and str(st.get("kind", "")) == "lz":
				key = str(st.key)
		g.landing.st().site = key
		g.landing.st().pad = g.landing.assign_pad(key)
		g.landing.st().hull = int(g.S.hull_id)
		g.landing.st().shuttle = false
		g.landing.st().body = str(g.landing.site(key).body)
		g.landing.resumed = true
		g.landing.fly_in = false
		g.sites.enter(key, int(g.landing.st().pad))
		node = null
		return
	g.exchange._swap(g.exchange.HANGAR, {"wi": int(g.S.current), "bay": 1, "label": "DEV", "sub": "", "home": where == "home"})
	node = g.exchange.node
	node.hud.visible = false
	node.zoom *= zoom
	var s = node.ship
	var row := q[2].to_float() if q.size() > 2 else 1.25
	node.player.seated = false
	node.player.p = s.tile(s.cc, s.deck * row) if row <= 1.0 else s.ramp_foot() + Vector2(0, (row - 1.0) * 100.0)
	node.player.face = -PI * 0.5
	node.cam = node.player.p

## The middle of the pictures.
func _sill() -> Vector2:
	if node.get("ramp_p") != null:
		return node.ramp_p
	if (stops[at] as String).contains(":next"):
		var tr = node.traffic.filter(func(q): return str(q.state) == "parked")[0]
		return node.bay_centre(int(tr.bay)) + Vector2(0, node.hull_len(str(tr.model)) * 0.5)
	return node.ship.way.sill()

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 20:
		return false
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		sheet = Image.create(CELL.x * ks.size(), CELL.y * stops.size(), false, Image.FORMAT_RGB8)
		RenderingServer.render_loop_enabled = false
	wait -= 1
	if node != null:
		node.vox.queue_redraw()          # (limbs.gd fills its table anew each frame)
	if wait > 0:
		return false
	if at >= 0 and wait == 0:
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var mid: Vector2 = node.world.position + _sill() * node.world.scale
		var r := Rect2i(Vector2i(mid) - Vector2i(CELL.x / 2, CELL.y / 2 - 30), CELL)
		r.position = r.position.clamp(Vector2i.ZERO, im.get_size() - CELL)
		sheet.blit_rect(im, r, Vector2i(i * CELL.x, at * CELL.y))
		RenderingServer.render_loop_enabled = false
		i += 1
	if at < 0 or i >= ks.size():
		at += 1
		i = 0
		if at >= stops.size():
			sheet.save_png(out)
			return true
		enter(stops[at])
	if node == null:                 # the surface comes in a moment later
		RenderingServer.render_loop_enabled = true
		node = g.scenes.mode_node if g.scenes.mode_node != null and g.scenes.mode_node.get("ramp_p") != null else null
		if node == null:
			return false
		node.hud.visible = false
	node.set_process(true)
	var where := (stops[at] as String).split(":")
	if where.size() > 1 and where[1] in ["pad", "next"]:
		node.player.p = _sill() + Vector2(50, 60)
		if node.get("cam") is Vector2:
			node.cam = _sill()
		for n in range(6):
			node._process(0.05)
		if where[1] == "pad":
			node.way_k = ks[i]
		for tr in node.traffic:
			tr["way"] = ks[i]
		node.set_process(false)
		node.vox.queue_redraw()
	else:
		node.ship.way.hold = ks[i]
		for n in range(6):
			node._process(0.05)
	RenderingServer.render_loop_enabled = true
	wait = 16 if i == 0 else 4            # (a new deck is baked first)
	return false
