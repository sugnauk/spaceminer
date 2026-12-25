extends SceneTree
## The stories of your crew in the game.
##   xvfb-run -a godot --path godot --rendering-driver opengl3 -s res://tools/crew_story_shot.gd -- OUT.png [k=v ...]
## k=v: view = word (somebody wants a word), talk, card, list (the Wristlink);
## page = ask, more, take, end, thanks (which part of the talk); who = a
## crew_gen.gd JOBS key, or a SPECIAL one with a story of their own (then page =
## end, pick0 or pick1 is their choice and what they say to it); hull = <key>; bond = <points>; zoom=<n>; secs=<n>;
## size=1600x900; at=<x,y> your place from theirs; seed=<text> who they are.

const Gen := preload("res://src/onfoot/crew_gen.gd")
const CrewUI := preload("res://src/ui/crew_ui.gd")
var game: Node
var frame := 0
var o := {"view": "word", "who": "cook", "page": "ask", "bond": "200", "seed": "pic", "hull": "sojourn", "zoom": "1.6", "secs": "6", "size": "1600x900", "at": "26,16"}
var out := "/tmp/crew_story.png"
var node
var her := {}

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
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	var view := str(o.view)
	if frame == 12:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		for i in range(g.db.data.HULLS.size()):
			if str(g.db.data.HULLS[i].key) == o.hull:
				g.S.hull_id = i
		g.ground.st().done = 12
		var jobs: Array = Gen.JOBS.keys()
		jobs.erase(o.who)
		if not Gen.JOBS.has(o.who):
			jobs.pop_back()
		jobs.push_front(o.who)
		for k in jobs.slice(0, 6):
			var c: Dictionary = Gen.roll(str(o.seed) + str(k)) if Gen.JOBS.has(k) else Gen.special(k)
			if Gen.JOBS.has(k):
				c.job = k
			c = g.crew.hire(c, 0.0)
			c.bond = float(o.bond) if k == o.who else 80.0
		g.exchange._swap(g.exchange.HANGAR, {"wi": g.S.current, "aboard": true, "label": "ABOARD", "sub": ""})
	if frame == 40:
		node = g.exchange.node
		var m = node.mates
		m.refresh()
		for i in range(int(float(o.secs) * 20.0)):
			m.step(0.05)
		m.chat.wait = 99.0
		m.chat._end()
		her = m.folk[0]
		var beds: Array = m.places.filter(func(q): return str(q.kind) == "bunk")
		var kinds := {}
		for q in m.places:
			kinds[q.kind] = kinds.get(q.kind, []) + [q.p]
		print("places ", kinds)
		var brew: Array = m.places.filter(func(q): return str(q.kind) == str(o.get("stand", "brew")))
		if not brew.is_empty():
			m._arrive(her, brew[0])
			her.p = m._stand(her, brew[0])
		her.till = 1e9
		for b in m.folk:
			b.till = 1e9
			b.hi = true
		var off := Vector2(float(str(o.at).get_slice(",", 0)), float(str(o.at).get_slice(",", 1)))
		node.player.p = m.nearest_free(her.p + off)
		node.player.face = (her.p - node.player.p).angle()
		her.face = (node.player.p - her.p).angle()
		var c: Dictionary = her.c
		if c.has("special") and str(o.page) in ["end", "pick0", "pick1"]:
			g.bonds.tale(c).merge({"state": "end", "step": 3}, true)
		elif str(o.page) in ["take", "end", "thanks"]:
			g.bonds.take(c)
		if str(o.page) in ["end", "thanks"] and not c.has("special"):
			if g.ground.active().has("mate"):
				g.ground.complete()
			else:
				g.economy.complete(g.S.contracts.active[0])
			g.comms.clear()
		match view:
			"talk":
				node.modal = load("res://src/ui/crew_talk.gd").new(g, node, c)
				if str(o.page) in ["thanks", "pick0", "pick1"]:
					g.bonds.answer(c, str(o.page))
				node.modal.said = "" if str(o.page) in ["ask", "end"] else str(o.page)
				node.add_child(node.modal)
			"card":
				node.modal = CrewUI.Mate.new(g, node, c)
				node.add_child(node.modal)
	if frame > 40:
		g.goals.toasts.clear()
		g.ui.notes.visible = false
		node.zoom_now = node.zoom * float(o.zoom)
	if frame >= int(o.get("frames", "75")):
		root.get_texture().get_image().save_png(out)
		quit()
	return false

