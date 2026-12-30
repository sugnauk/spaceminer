extends SceneTree
## Your crew (onfoot/crew.gd) in the game.
##   xvfb-run -a godot --path godot --rendering-driver opengl3 -s res://tools/crew_shot.gd -- OUT.png [k=v ...]
## play=1 starts a game of cards, chore=<kind|all> sets them to work.
## k=v: view = aboard (in flight), docked, home, alarm, ask (someone in a
## station's crowd), haggle, mate, desk, list (Wristlink), pods, city;
## hull=<key>; n=<crew>; secs=<how long they have lived there first>;
## zoom=<n>; wi=<planet>; size=1600x900.

const Gen := preload("res://src/onfoot/crew_gen.gd")

var game: Node
var frame := 0
var o := {"view": "aboard", "secs": "4", "n": "6", "size": "1280x720", "hull": "", "zoom": "1.5", "wi": ""}
var out := "/tmp/crew.png"
var node

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	for q in a.slice(1):
		o[q.get_slice("=", 0)] = q.get_slice("=", 1)
	root.size = Vector2i(int(str(o.size).get_slice("x", 0)), int(str(o.size).get_slice("x", 1)))
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	# no picture until the last frames: they are what takes the time (needs --fixed-fps)
	RenderingServer.render_loop_enabled = frame < 3 or frame > int(o.get("frames", "60")) - 6
	var g = game
	var view := str(o.view)
	if frame == 12:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.S.credits = 250000.0
		if o.wi != "":
			g.travel(int(o.wi))
		if o.hull != "":
			for i in range(g.db.data.HULLS.size()):
				if str(g.db.data.HULLS[i].key) == o.hull:
					g.S.hull_id = i
		var ks: Array = Gen.SPECIAL.keys()
		for i in range(int(o.n)):
			var c: Dictionary = Gen.special(ks[i / 2 % ks.size()]) if i % 2 == 0 else Gen.roll("shot:%d" % i)
			g.crew.hire(c, 0.0)
		match view:
			"aboard", "alarm":
				g.exchange._swap(g.exchange.HANGAR, {"wi": g.S.current, "aboard": true, "label": "ABOARD", "sub": ""})
			"docked":
				g.exchange._swap(g.exchange.HANGAR, {"wi": g.S.current, "label": "HANGAR", "sub": ""})
			"home":
				g.home.take_new()
				g.home.cells()
				g.exchange._swap(g.exchange.BASE, {"wi": g.base.base_wi(), "home": true, "label": "HOME BASE", "sub": ""})
			"ask", "haggle", "desk", "mate":
				g.exchange._swap(g.exchange.SCENE, {"wi": g.S.current, "label": "STATION", "sub": ""})
			"pods":
				pass
				g.S.fuel = 90.0
				g.S.player = Vector2(-5200, 1800)
				g.crew.wrecked(g.S.player + Vector2(200, 0))
			"list":
				g.ui.open("crew")
	if frame == 40 and view in ["aboard", "alarm", "docked", "home", "ask", "haggle", "desk", "mate"]:
		node = g.exchange.node
		if view in ["aboard", "alarm", "docked", "home"]:
			var m = node.mates
			m.refresh()
			if view == "alarm":
				g.aboard.alarm = true
			for i in range(int(float(o.secs) * 20.0)):
				m.step(0.05)
			if o.has("play"):
				print("game ", m.game.start(), " ", m.game.hub)
				for i in range(500):
					if not m.game.live:
						m.step(0.05)
			if o.has("chore"):               # everybody at it: chore=sweep, or all for one of each
				for i in range(m.folk.size()):
					var b: Dictionary = m.folk[i]
					m.chores.give(b, m.chores.KINDS[i % 5] if o.chore == "all" else str(o.chore))
				for i in range(160):
					m.step(0.05)
				for b in m.folk:
					b.till = 1e9
			print("places ", m.places.size(), " folk ", m.folk.map(func(b): return [b.c.name, b.p, b.sit, b.place.kind if b.place != null else "-"]))
			var mid := Vector2.ZERO
			for b in m.folk:
				mid += b.p / m.folk.size()
			node.player.p = m.nearest_free((mid if m.game.on.is_empty() else m.game.hub) + Vector2(10, 40) + (Vector2(0, 90) if o.has("off") else Vector2.ZERO))
		else:
			if view == "desk":
				g.crew.wrecked(Vector2.ZERO)
				node.player.p = node.desk_p + Vector2(10, 22)
				print("desk ", node.desk_p)
			else:
				for n in node.npcs:
					if n.has("mate"):
						node.enter_floor(node.floor_of(n.p))
						node.player.p = n.p + Vector2(14, 14)
						n.moving = false
						n["wait"] = 99.0
						break
			node.player.moving = false
			node.update_near()
			if node.near == null:
				node.near = node.meet_near()
			print("near ", node.near.title if node.near != null else null)
			if view in ["haggle", "desk"]:
				node.interact()
			if view == "haggle" and node.modal != null:
				if node.modal.has_method("offer"):
					node.modal.offer(node.modal.bid)
			if view == "mate":
				node.open_modal(preload("res://src/ui/crew_ui.gd").Mate.new(g, node, g.crew.list()[0]))
	if frame > 40 and node != null and view in ["aboard", "alarm", "docked", "home"]:
		if node.get("ZOOM") != null:
			node.ZOOM = 2.9 * float(o.zoom)
		else:
			node.zoom_now = node.zoom * float(o.zoom)
	if frame >= int(o.get("frames", "60")):
		root.get_texture().get_image().save_png(out)
		quit()
	return false
