extends SceneTree
## Dev tool: the trade terminal with deals and the refinery, and the cards of
## loads that need looking after, in flight.
##   xvfb-run -a godot --path godot -s res://tools/cargo_shot.gd -- outdir trade,ore,care [scroll px]

var game: Node
var args: PackedStringArray
var todo: PackedStringArray
var frame := 0
var at := 0

func _initialize():
	args = OS.get_cmdline_user_args()
	todo = args[1].split(",")
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _stage(what: String):
	var g = game
	g.S.credits = 48200.0
	g.merchant.st().jobs = []
	if what == "care":
		var n := 0
		for tw in g.special.KINDS:
			g.merchant.st().jobs.append({"id": 7000 + n, "from": 0, "to": 1, "res": g.special.KINDS[tw].goods[0], "n": 10, "pay": 6200.0, "twist": tw, "hops": 1, "tier": 1,
				"t0": float(g.S.play_time) - 190.0, "hull0": g.combat.flag_hp(), "dmg": 0.0, "care": [0.4, 0.8, 0.45][n], "harm": 0.12 if tw == "live" else 0.0})
			n += 1
		g.S.player = Vector2(-2600, 2200)
		return
	var ores: Array = g.db.planets[int(g.S.current)].resources
	for i in range(mini(3, ores.size())):
		g.S.cargo[int(ores[i])] = [24, 12, 9][i]
	g.refinery.start(int(ores[0]), "slow")
	g.refinery.st().batches[0].t0 = float(g.S.play_time) - 250.0
	g.refinery.st().batches[0].ready = float(g.S.play_time) + 350.0
	g.S.cargo[int(ores[0])] = 16
	g.ui.open("trade")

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
		g.S.hull_id = g.db.data.HULLS.find_custom(func(h): return str(h.key) == "mule")
		g.S.hull_owned.append(g.S.hull_id)
		g.S.current = g.universe.station_planet(g.db.system_of(int(g.S.current)))
		g.rebuild_all()
		g.ship.compute()
	if todo.is_empty():
		quit()
		return false
	if frame < 60:
		return false
	if at == 0:
		_stage(todo[0])
		at = frame
	g.S.velocity = Vector2.ZERO
	for j in g.merchant.st().jobs:
		if str(j.twist) == "live":
			j.care = 0.8
	for s in root.find_children("*", "ScrollContainer", true, false):
		if todo[0] == "ore" and frame - at > 6:
			s.scroll_vertical = int(args[2]) if args.size() > 2 else 700
	if frame - at >= 16:
		root.get_texture().get_image().save_png("%s/cargo_%s.png" % [args[0], todo[0]])
		g.ui.close()
		todo.remove_at(0)
		at = 0
	return false
