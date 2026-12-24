extends SceneTree
## Dev tool: a freight charter (src/careers/freight.gd) with a real train.
##   xvfb-run -a godot --path godot -s res://tools/freight_shot.gd -- outdir yard,turn,cut,loose,drop [zoom] [hull key] [box kind] [hud]
## yard hooking up, turn the train swinging round, cut a pirate at the chain,
## loose one cut off, drop coming into the other yard.

const DT := 1.0 / 30.0

var game: Node
var args: PackedStringArray
var todo: PackedStringArray
var frame := 0
var at := 0
var o := {}
var held: Array = []                 # the train as staged, kept still for the picture
var facing := 0.0
var place := Vector2.ZERO

func _initialize():
	args = OS.get_cmdline_user_args()
	todo = args[1].split(",")
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _arg(i: int, d: String) -> String:
	return args[i] if args.size() > i else d

func _stage(what: String):
	var g = game
	g.freight.clear()
	g.S.contracts.active.clear()
	g.world().warships = []
	var tier := 4
	o = {"id": 9300 + todo.size(), "faction": "concord", "kind": "freight", "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
	var r := {"credits": 0.0, "items": {}, "rep": 20.0}
	if not g.jobs.make(o, r, 0):
		print("no charter from here")
	o.reward = r
	o.box = _arg(4, "dry")
	if what == "drop":
		o.to = int(g.S.current)
	g.S.contracts.active.append(o)
	g.S.velocity = Vector2.ZERO
	g.S.facing = 0.0
	g.S.player = (o.site as Vector2) + Vector2(230, 40)
	for i in range(int((3.4 if what == "yard" else 9.0) / DT)):
		g.freight.step(o, int(g.S.current), g.S.player, DT)
	if what in ["turn", "cut", "loose"]:
		var p := Vector2(-2600, 2200) if what == "turn" else Vector2(-2700, 2350)
		g.S.player = p
		g.freight._line_up()
		var bend := 1.0 if what == "turn" else 0.28
		for i in range(66):
			g.S.facing = float(g.S.facing) - bend * DT
			g.S.velocity = Vector2.from_angle(float(g.S.facing)) * 230.0
			g.S.player = (g.S.player as Vector2) + Vector2(g.S.velocity) * DT
			g.freight._tow(DT)
	if what in ["cut", "loose"]:
		o.clock = 1000.0
		g.freight._raid(o, int(g.S.current), g.S.player, 0.0)
		o.waves = 99
		var tail: Vector2 = g.freight.tail()
		var k := 0
		for s in g.freight.pirates(o, int(g.S.current)):
			s.p = tail + ([Vector2(40, 90), Vector2(80, -100), Vector2(-120, 190), Vector2(-210, -120), Vector2(-60, 260)][k % 5] as Vector2)
			k += 1
		if what == "loose":
			g.freight.cut_last(int(g.freight.pirates(o, int(g.S.current))[0].id))
			for i in range(30):
				g.freight._loose(o, int(g.S.current), DT)
	if what == "drop":
		g.S.player = (o.site as Vector2) + Vector2(420, 260)
		g.S.facing = PI + 0.5
		g.freight._line_up()
	held = g.freight.sim.map(func(s): return [s.p, s.a])
	facing = g.S.facing
	place = g.S.player
	g.S.velocity = Vector2.ZERO

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		return false
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.rewards.visible = false
		g.S = g.new_state(true)
		g.S.hull_id = g.db.data.HULLS.find_custom(func(h): return str(h.key) == _arg(3, "stevedore"))
		g.S.hull_owned.append(g.S.hull_id)
		g.S.current = g.universe.station_planet(g.db.system_of(int(g.S.current)))
		g.rebuild_all()
		g.ship.compute()
	if todo.is_empty():
		quit()
		return false
	if at == 0:
		_stage(todo[0])
		at = frame
	g.zoom = float(_arg(2, "1.0"))
	g.zoom_target = g.zoom
	g.S.velocity = Vector2.ZERO
	g.S.fuel = 100.0
	g.S.facing = facing
	g.S.player = place
	for i in range(mini(held.size(), g.freight.sim.size())):
		g.freight.sim[i].p = held[i][0]
		g.freight.sim[i].a = held[i][1]
		g.freight.sim[i].v = Vector2.ZERO
	if _arg(5, "") == "":
		for l in g.find_children("*", "CanvasLayer", true, false):
			l.visible = l.layer < 0
	if frame - at >= 9:
		root.get_texture().get_image().save_png("%s/freight_%s.png" % [args[0], todo[0]])
		todo.remove_at(0)
		at = 0
	return false
