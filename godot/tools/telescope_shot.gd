extends SceneTree
## The telescope of your base (stations/telescope.gd), and the observation deck it stands on.
##   xvfb-run -a godot --path godot -s res://tools/telescope_shot.gd -- OUTDIR [size=1600x900]
## Writes deck.png, one still a sight (0.png ...), the first one closer (close.png)
## and the armoury (armoury.png).

var game: Node
var frame := 0
var out := "/tmp"
var node
var k := -1
var wait := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	var s := a[1].get_slice("=", 1) if a.size() > 1 else "1600x900"
	root.size = Vector2i(int(s.get_slice("x", 0)), int(s.get_slice("x", 1)))
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func save(nm: String):
	root.get_texture().get_image().save_png("%s/%s.png" % [out, nm])

func stand(kind: String):
	for s in node.stations:
		if str(s.kind) == kind:
			node.player.seated = false
			node.player.p = s.p
			node.player.face = -PI * 0.5
			node.cam = s.p

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.home.take_new()
		g.S.credits = 1e6
		g.home.buy("obs")
		g.home.cells()
		var wi: int = g.base.base_wi()
		g.travel(wi)
		g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	if frame == 60:
		node = g.exchange.node
		stand("armoury")
		node.player.p -= Vector2(150, 0)
	if frame == 80:
		save("armoury")
		stand("telescope")
	if frame == 100:
		save("deck")
		node.interact()
		k = 0
	if frame > 100:
		var m = node.modal
		RenderingServer.render_loop_enabled = m.focus > 0.9 or wait > 55 or wait % 3 == 0      # the globe bakes on drawn frames
		wait += 1
		m._process(0.05)                 # it needn't take real time
		var done: bool = m.focus >= 1.0 or int(m.list[m.i].pi) < 0 and wait > 60
		if done and wait > 40 and (not m.closer or m.near >= 1.0):
			save("close" if m.closer else str(k))
			wait = 0
			if m.closer:
				quit()
			elif k + 1 < m.list.size():
				k += 1
				m.turn(1)
			else:
				m.turn(1)
				m.closer = true
	return false
