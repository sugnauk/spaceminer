extends SceneTree
## One of your crew beside you on the mission they asked you for.
##   xvfb-run -a godot --path godot --rendering-driver opengl3 -s res://tools/crew_site_shot.gd -- OUT.png <job> [k=v ...]
## job: a crew_gen.gd JOBS key with a mission on foot; k=v: seed=<text> who they
## are, zoom=<n>, secs=<n> played first, foes=<n> put near you, at=<x,y> theirs from you.
const Gen := preload("res://src/onfoot/crew_gen.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
var game: Node
var frame := 0
var a := []
var o := {"seed": "pic", "zoom": "1.45", "secs": "3", "foes": "2", "at": "34,-8"}
var room
var c := {}

func _initialize():
	a = OS.get_cmdline_user_args()
	for q in a.slice(2):
		if "=" in q:
			o[q.get_slice("=", 0)] = q.get_slice("=", 1)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame == 12:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		for si in range(g.db.systems.size()):
			g.progress.open_system(si)
		g.S.unlocked = g.db.planets.size()
		g.ground.st().done = 12
		c = Gen.roll(str(o.seed) + str(a[1]))
		c.job = a[1]
		c = g.crew.hire(c, 0.0)
		c.bond = 200.0
		g.bonds.take(c)
		g.S.current = int(g.bonds.tale(c).at.wi)
		var m: Dictionary = g.ground.active()
		print(m.name, " / ", m.desc)
		if m.has("site_key"):
			g.sites.enter(str(m.site_key))
		else:
			g.ground.board()
	if room == null and frame > 12 and g.scenes.mode_node != null and g.scenes.mode_node.get("allies") != null:
		room = g.scenes.mode_node
		frame = 100
	if room == null:
		return false
	var who: Dictionary = room.vip if room.vip.has("mate") else room.allies.filter(func(x): return x.has("mate"))[0]
	if frame == 130:
		FootZoom.level = float(o.zoom)
		FootZoom.shown = float(o.zoom)
		var off := Vector2(float(str(o.at).get_slice(",", 0)), float(str(o.at).get_slice(",", 1)))
		who.p = room.clear_spot(room.player.p + off)
		for i in range(mini(int(o.foes), room.enemies.size())):
			var e: Dictionary = room.enemies[i]
			e.p = room.clear_spot(room.player.p + Vector2(20.0 + 40.0 * i, -110.0))
			e.hp = 9999.0
			e.state = "fight"
	if frame > 130:
		g.goals.toasts.clear()
		g.ui.notes.visible = false
	if frame >= 130 + int(float(o.secs) * 30.0):
		root.get_texture().get_image().save_png(a[0])
		quit()
	return false
