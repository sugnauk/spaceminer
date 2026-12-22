extends SceneTree
## Dev tool: film cargo being moved, as a sheet of frames.
##   godot --path godot --fixed-fps 30 -s res://tools/cargo_shot.gd -- out.png [what] [first] [every] [count] [columns] [zoom]
## what: bay (the base cargo bay: ramp, drones, crates set down), space (a
## cracked freighter, its crates loose and your loader drones at work),
## blown (a freighter's load scattered burning), hangar (the loader robots
## at a station), boarded (the robots carrying a load off a ship you boarded),
## hold (your own ship's hold with ore, goods and contraband in it). first, every: which frames to take, in frames at 30 a
## second; zoom multiplies the view's own. Run under xvfb-run.

var game: Node
var frame := 0
var out := "/tmp/cargo.png"
var what := "bay"
var first := 0
var every := 12
var count := 6
var cols := 3
var zoom := 1.0
var node
var shots: Array = []

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() >= 1: out = a[0]
	if a.size() >= 2: what = a[1]
	if a.size() >= 3: first = int(a[2])
	if a.size() >= 4: every = int(a[3])
	if a.size() >= 5: count = int(a[4])
	if a.size() >= 6: cols = int(a[5])
	if a.size() >= 7: zoom = float(a[6])
	root.size = Vector2i(1280, 720)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func hull(key: String):
	for i in range(game.db.data.HULLS.size()):
		if str(game.db.hull(i).key) == key:
			game.S.hull_owned.append(i)
			game.S.hull_id = i

func start(g):
	g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.stats.earned = 1.0
	var goods: Array = g.merchant.GOODS.keys()
	match what:
		"space", "blown":
			g.haul.dev_demo("haul")
			g.S.facing = PI
			# clear of the gate the demo parks beside
			var off := Vector2(900.0, 2600.0)
			g.S.player += off
			if g.camera != null:
				g.camera.position = g.S.player
			for s in g.S.worlds[int(g.S.current)].warships:
				if bool(s.get("disabled", false)):
					s.p += off
					if what == "blown":
						g.haul.clear()
						g.haul.spill(int(g.S.current), s.p, {"illicit:burnrush": 14, "goods:" + str(goods[0]): 20, "ore:4": 40}, true)
						g.blasts.call("kill" if g.blasts.has_method("kill") else "break_ship", s)
						g.S.worlds[int(g.S.current)].warships.erase(s)
						break
			if what == "space":
				var i := 0
				for c in g.haul.crates:
					c.p += off
					if i % 3 == 0:
						c.item = "goods:" + str(goods[0])
					i += 1
		"hangar":
			hull("packhorse")
			g.S.cargo[1] = 24
			g.exchange._swap(g.exchange.HANGAR, {"wi": int(g.S.current), "bay": 1, "label": "DEV HANGAR", "sub": ""})
			node = g.exchange.node
			node.pile = ["2x2", "1x2", "1x1"]
			for sz in ["2x2", "1x2", "1x1"]:
				node.jobs.append({"dir": "off", "size": sz})
			node.jobs.append({"dir": "on", "size": "2x2"})
		"boarded":
			g.boarding.dev_board("corvette")
		"hold":
			hull("packhorse")
			g.S.cargo[0] = 12
			g.S.cargo[4] = 12
			g.S.cargo[5] = 6
			g.hold.load_units("goods:" + str(goods[0]), 12)
			g.hold.load_units("illicit:burnrush", 6)
			g.aboard.enter({"at_bay": true})
		_:
			g.home.take_new()
			g.home.cells()
			g.cbay.st().base = {"ore:0": 40, "ore:2": 30, "goods:" + str(goods[0]): 24, "ore:7": 9, "ore:5": 14, "illicit:burnrush": 15}
			g.S.cargo[1] = 12
			g.S.cargo[4] = 12
			var wi: int = g.base.base_wi()
			g.travel(wi)
			g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
			node = g.exchange.node

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		start(g)
	if frame == 60 and what == "bay":
		node.player.p = node.at(node.first_room("cargo"), 18.6, 14.6)
		node.player.seated = false
		g.cbay.store_all("base")
	if frame == 60 and what in ["boarded", "hold"]:
		# these fade in: hold the count until you're there
		if g.scenes.busy() or g.scenes.mode_node == null:
			frame = 59
			return false
		node = g.scenes.mode_node
		if what == "boarded":
			for e in node.enemies:
				e.dead = true
			for cg in node.cargo.slice(0, 3):
				node.tag_cargo(cg)
		else:
			node.player.p = node.ship.tile(node.ship.cc, node.ship.first_row("cargo") + 1.5)
	if frame > 60 and what == "boarded" and node != null:
		# stay with the robot that is carrying, else the first one out
		var b: Dictionary = node.bots[0]
		for o in node.bots:
			if str(o.carry) != "":
				b = o
				break
		node.player.p = b.p + Vector2(0, 40)
		node.cam = b.p
	elif frame > 60 and what == "hold" and node != null:
		node.player.seated = false
		node.cam = node.player.p
	elif frame > 60 and node != null:
		node.hud.visible = false
		if what == "bay":
			node.cam = node.at(node.first_room("cargo"), 22.0, 7.0)
			node.ZOOM = 1.85 * zoom
		else:
			node.player.seated = false
			node.player.p = node.pile_p() + Vector2(-60, 40)
			node.cam = node.pile_p().lerp(node.ramp_low(), 0.5) + Vector2(0, -10)
			node.zoom = 2.9 * zoom
	if frame > 41 and node == null and not what in ["boarded", "hold"]:
		g.ui.visible = false
		g.S.velocity = Vector2.ZERO
		g.S.fuel = 100.0
		g.zoom = 1.9 * zoom
		g.zoom_target = g.zoom
	# only the frames that are kept are drawn: the rest just run
	var n := frame - 62 - first
	RenderingServer.render_loop_enabled = frame < 3 or (n >= -1 and (n % every == 0 or n % every == every - 1))
	if n >= 0 and n % every == 0:
		_take.call_deferred()
	return false

func _take():
	await RenderingServer.frame_post_draw
	if shots.size() >= count:
		return
	if what == "bay":
		print("drones ", node.cargo.drones.map(func(d): return [d.p.round(), roundi(d.z), d.st, d.ramp]), " ramp ", node.cargo.ramp_p())
	shots.append(root.get_texture().get_image())
	if shots.size() < count:
		return
	var w: int = shots[0].get_width()
	var h: int = shots[0].get_height()
	var sheet := Image.create(w * cols, h * ceili(float(count) / cols), false, shots[0].get_format())
	for i in range(count):
		sheet.blit_rect(shots[i], Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
	sheet.save_png(out)
	quit()
