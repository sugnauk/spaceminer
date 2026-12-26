extends SceneTree
## Dev tool: stills of the Larder (stations/larder.gd, larder_gullet.gd,
## larder_split.gd). Run under xvfb-run with --fixed-fps 20:
##   godot --path godot -s res://tools/larder_shot.gd -- out_dir larder|gullet|split name:x:y[:zoom=0.5:wait=32:stay=1:torn=1:scent=60:dbl=x/y:mouse=0.7/0.5] ...
## x and y are the scene's tiles; zoom shows the map at that scale; any number the scene keeps can be set.

const SCENES := {"larder": "larder", "gullet": "larder_gullet", "split": "larder_split"}
var game: Node
var a: PackedStringArray
var sc = null
var frame := 0
var at := 0
var since := 0

func _initialize():
	a = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if sc == null:
		RenderingServer.render_loop_enabled = false
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame < 10 or g.scenes.busy():
		return false
	if sc == null:
		if g.scenes.mode == SCENES[a[1]]:
			sc = g.scenes.mode_node
		elif g.scenes.mode == "larder":
			g.law.st().prison.loose = true
			g.scenes.switch(SCENES[a[1]], {})
		elif g.scenes.in_mode():
			g.scenes.exit({})
		else:
			g.ui.menu = false
			if g.ui.get("front") != null:
				g.ui.front.visible = false
			g.S = g.new_state(true)
			g.rebuild_all()
			g.law.imprison(1.0, "", "swarm")
			g.law.ensure_mode()
			g.law.enter_cells()
		return false
	var s := a[2 + at].split(":")
	var o := {}
	for k in range(3, s.size()):
		o[s[k].get_slice("=", 0)] = s[k].get_slice("=", 1)
	RenderingServer.render_loop_enabled = since >= 24        # draw only what is about to be saved (needs --fixed-fps)
	since += 1
	if since == 1:
		if g.get("law_card") != null:
			g.law_card.clear()
		sc.hud.visible = o.has("hud")
		sc.overview = float(o.get("zoom", 0.0))
		sc.overview_at = Vector2(float(s[1]), float(s[2])) * 24.0
		if not o.has("stay") and not o.has("zoom"):
			sc.player.p = Vector2(float(s[1]), float(s[2])) * 24.0
		if o.has("torn"):
			g.law.st().prison.merge({"torn": true, "plan": 1}, true)
		if o.has("dbl"):
			if "crack" in sc:
				sc.crack = 9.0
			sc.set_double(Vector2(float(o.dbl.get_slice("/", 0)), float(o.dbl.get_slice("/", 1))) * 24.0)
		for k in o:
			if k in sc and sc.get(k) is float:
				sc.set(k, float(o[k]))
		if o.has("mouse"):
			root.warp_mouse(Vector2(root.size) * Vector2(float(o.mouse.get_slice("/", 0)), float(o.mouse.get_slice("/", 1))))
		sc.cam = Vector2(float(s[1]), float(s[2])) * 24.0
	if since < int(o.get("wait", 32)):
		return false
	root.get_texture().get_image().save_png("%s/%s.png" % [a[0], s[0]])
	print("shot ", s[0])
	at += 1
	since = 0
	if at >= a.size() - 2:
		OS.kill(OS.get_process_id())
	return false
