extends SceneTree
## Dev tool: the giant stag in its meadow, before there is a fight. Under xvfb-run:
##   godot --rendering-driver opengl3 --path godot --fixed-fps 60 -s res://tools/stag_shot.gd -- out_ [zoom] [pose,pose...]
## A pose: stand, back, front, charge, gallop, or "yaw/gait/stride/charge/rake/lit/turn". One picture each.
const Body := preload("res://src/planets/giants/stag_body.gd")
const POSES := {"stand": "1.95/0/0/0/0/0/0.35", "lit": "0.25/0/0/0/0/1/0.5", "back": "3.7/0/0/0/0/0/0.3", "side": "0.15/0/0/0/0/0/0.9", "front": "1.4/0/0/0/0/0.35/0", "charge": "2.1/0/0/1/1/1/0.1",
	"gallop": "0.3/0.12/1/1/0/1/0", "gallop2": "0.3/0.55/1/1/0/1/0", "walk": "2.7/0.3/0.25/0/0/0/0", "dark": "0.25/0/0/0/0/0/0"}
const START := 330                # the place's name has faded by then
var game: Node
var frame := 0
var out := "/tmp/stag_"
var zoom := 0.0
var names: Array = ["stand"]
var sc = null
var stag = null

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: zoom = float(a[1])
	if a.size() > 2: names = Array(a[2].split(","))
	root.size = Vector2i(1920, 1200)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	if frame > 41 and sc == null:
		RenderingServer.render_loop_enabled = frame % 20 == 0
		sc = game.sites.scene()
		if sc == null:
			if frame > 900: quit(1)
			return false
		frame = 60
	var i := (frame - START) / 12
	var u := (frame - START) % 12
	RenderingServer.render_loop_enabled = frame in [70, 78, 86] or (frame >= START and u > 7)
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		var st: Dictionary = g.sites.all().filter(func(q): return bool(q.get("wild", false)) and load("res://src/planets/biomes.gd").key_of(q) == "glowwild")[0]
		st.kind = "den"
		st.beast = "stag"
		g.S.current = g.sites.planet_of(st)
		g.sites.enter(str(st.key), 0, {})
	if frame == 60:
		if sc.pfly != null:
			sc.pfly.queue_free()
			sc.pfly = null
		sc.mission_look(sc.look)
		sc.player.p = Vector2(sc.map.field.get_center()) * 24.0
		sc.hud.visible = false
		sc.hud.modulate.a = 0.0
		stag = Body.new(sc, sc)
		var was: Callable = sc.vox.draw_fn
		sc.vox.draw_fn = func(v):
			was.call(v)
			stag.draw(v)
	if frame > 60:
		if zoom > 0.0: sc.zoom = zoom
		sc.mission["cam"] = 50.0                    # as a giant's fight has it
		for c in g.ui.find_children("*", "Control", true, false):
			c.modulate.a = 0.0                      # the place's name and the maps
		var p: Vector2 = sc.player.p
		var nm: String = names[clampi(i, 0, names.size() - 1)]
		var f: Array = Array(str(POSES.get(nm, nm)).split("/")).map(func(x): return float(x))
		stag.o = {"at": Vector3(p.x + 70.0, p.y - 25.0, 0), "yaw": f[0], "gait": f[1], "stride": f[2], "charge": f[3], "rake": f[4], "lit": f[5], "turn": f[6], "spots": 0.0 if nm == "dark" else 1.0}
		if u == 11 and frame >= START:
			root.get_texture().get_image().save_png(out + nm.replace("/", "_") + ".png")
			if OS.get_environment("BARE") != "":
				stag.bare.get_texture().get_image().save_png(out + nm.replace("/", "_") + "_bare.png")
			if i >= names.size() - 1:
				quit()
	return false
