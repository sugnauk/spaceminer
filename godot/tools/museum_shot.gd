extends SceneTree
## Dev tool: stills of the museum at your home base (stations/museum_hall.gd).
##   godot --path godot -s res://tools/museum_shot.gd -- out.png look zoom x y [share] [panel]
## look: day, night or old; x, y: the camera, tiles from the room's corner. share: how
## much of each wing is filled (1); panel: desk:<tab>, or a wing to read about.
var game
var node
var frame := 0
var a: PackedStringArray

func _initialize():
	a = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = frame > 104
	var g = game
	if frame == 38:
		root.size = Vector2i(int(OS.get_environment("W")), int(OS.get_environment("H"))) if OS.has_environment("W") else Vector2i(2560, 1440)
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.credits = 1e6
		var mu = g.museum
		mu.st().begun = true
		mu.set_look(a[1])
		g.bhunts.st().met = true
		g.giants.st().heads.append({"kind": "worm", "name": "Old Tremor", "t": 1700000000, "tier": 3, "wi": 2})
		g.giants.st().kills["worm"] = 1
		var part := float(a[5]) if a.size() > 5 else 1.0
		var day := int(Time.get_unix_time_from_system()) - 86400 * 40
		var rnd := RandomNumberGenerator.new()
		rnd.seed = 7
		for w in mu.WINGS:
			var ids: Array = mu.ids(w)
			if part < 1.0:                                  # not the first of each: some of everything
				for i in range(ids.size() - 1, 0, -1):
					var j := rnd.randi() % (i + 1)
					var x = ids[i]
					ids = ids.duplicate() if i == ids.size() - 1 else ids
					ids[i] = ids[j]
					ids[j] = x
			for i in range(ceili(ids.size() * part)):
				mu.add(w, ids[i], 1 + i % 5, false)
				mu.st().got["%s:%s" % [w, ids[i]]].t = day + 86400 * i
		for k in mu.ids("stories"):
			var n: int = g.story.length(k)
			g.story.st().chains[k] = {"step": n if mu.has("stories", k) else rnd.randi() % n, "branch": 0, "opened": true, "closed": mu.has("stories", k)}
		for k in mu.WORKS:
			if mu.has("works", k):
				g.mlog.tally(str(mu.WORKS[k].keys[0]) + ("plain" if k == "cargo" else "")).done = [1, 4, 12, 30, 55, 80][rnd.randi() % 6] if part < 1.0 else 60
		mu.st().till = mu.till_room() * 0.7
		g.home.buy("museum")
		var wi: int = g.base.base_wi()
		g.travel(wi)
		g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	if frame == 60:
		node = g.exchange.node
		g.ui.visible = false
		node.hud.visible = false
		if a.size() > 6:
			if a[6].begins_with("desk"):
				var d = node.MuseumUI.Desk.new(g, node)
				d.pick_tab(a[6].get_slice(":", 1))
				node.open_modal(d)
			else:
				node.open_modal(node.MuseumUI.Exhibit.new(g, node, a[6]))
	if frame == 108:
		for c in root.find_children("*", "CanvasLayer", true, false):
			if not c.is_ancestor_of(node):
				c.visible = false
		if node.decor_ui.get("deco_btn") != null:
			node.decor_ui.deco_btn.modulate.a = 0.0
	if frame >= 60:
		var r: Dictionary = node.first_room("museum")
		node.player.p = node.at(r, float(a[3]) + 1.5, clampf(float(a[4]) + 4.0, 5.0, 44.0))
		node.player.face = PI
		if OS.has_environment("ME"):
			node.player.p = node.at(r, float(OS.get_environment("ME").get_slice(",", 0)), float(OS.get_environment("ME").get_slice(",", 1)))
			node.player.face = PI * 0.5
		if OS.has_environment("LINEUP"):
			node.player.p = node.at(r, 25.2, 37.6)
			node.player.face = PI * 0.5
		node.ZOOM = 2.9 * float(a[2])
		node.cam = node.at(r, float(a[3]), float(a[4]))
	if frame == 112:
		root.get_texture().get_image().save_png(a[0])
		quit()
	return false
