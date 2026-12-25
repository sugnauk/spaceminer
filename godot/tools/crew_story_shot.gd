extends SceneTree
## The stories of your crew in the game.
##   xvfb-run -a godot --path godot --rendering-driver opengl3 -s res://tools/crew_story_shot.gd -- OUT.png [k=v ...]
## k=v: view = word (somebody wants a word), side, wide (the talk, two looks),
## things (what they bring aboard, side by side), bunks; who=<SPECIAL key>;
## hull=<key>; zoom=<n>; secs=<n>; size=1600x900; at=<x,y> your place from theirs.

const Gen := preload("res://src/onfoot/crew_gen.gd")
const Talk := preload("res://src/ui/crew_talk.gd")
const Style := preload("res://src/ui/ui_style.gd")
const LINES := {
	"marlow": ["Got a minute, captain? It's about this pot.", "I taught somebody to cook in it, once. Best hands I ever saw. You'll know her as Mother Slake, and what she cooks now isn't stew. She's still got my book."],
	"tock": ["This clock came out of a dead ship. It hasn't run for nineteen years. Last night it started. It is running backwards, and I have worked out when it stops."],
}
const SAY := {"marlow": ["Let's go and get your book", "Tell me about her", "Not today"], "tock": ["Show me where it came from", "What happens then?", "Not today"]}

var game: Node
var frame := 0
var o := {"view": "word", "who": "marlow", "hull": "sojourn", "zoom": "1.6", "secs": "6", "size": "1600x900", "at": "26,16"}
var out := "/tmp/crew_story.png"
var node
var her := {}
var tag: Control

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
		var ks: Array = Gen.SPECIAL.keys()
		ks.erase(o.who)
		ks.push_front(o.who)
		if str(o.get("ks", "")) != "":
			ks = str(o.ks).split(",")
		for k in ks.slice(0, 6):
			g.crew.hire(Gen.special(k), 0.0)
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
		if view in ["side", "wide"]:
			var talk := {"title": "Has something to tell you", "bond": 2, "lines": LINES[o.who], "say": SAY[o.who]}
			node.modal = (Talk.Side if view == "side" else Talk.Wide).new(g, node, her.c, talk)
			node.add_child(node.modal)
		elif view == "word":
			tag = PanelContainer.new()
			tag.add_theme_stylebox_override("panel", Style.glass(Color(0.02, 0.10, 0.14, 0.8), Color(0.01, 0.05, 0.08, 0.9), Color("#ffce69"), Color(0, 0, 0, 0), 0, 6.0, 2))
			tag.add_child(g.ui.lbl("%s wants a word" % str(her.c.name), 9, Color("#ffe3a6")))
			node.add_child(tag)
	if frame > 40:
		g.wristlink.chip.modulate.a = 0.0      # its tab, which the talk puts away
		if view in ["side", "wide"]:
			node.near = null
		node.zoom_now = node.zoom * float(o.zoom)
		if tag != null:
			tag.position = node.to_screen(her.p, node.floor_z(her.p) + 40.0) - Vector2(tag.size.x * 0.5, tag.size.y)
	if frame >= int(o.get("frames", "75")):
		root.get_texture().get_image().save_png(out)
		quit()
	return false

