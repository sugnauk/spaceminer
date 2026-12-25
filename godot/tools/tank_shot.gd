extends SceneTree
## The fish tank of your base (stations/fish_tank.gd) in the game.
##   xvfb-run godot --path godot -s res://tools/tank_shot.gd -- OUT [k=v ...]
## OUT: a .png, or a folder with frames=N for a film (add --fixed-fps 24
## before the --, so it runs at an even pace).
## k=v: plants, piece, back, air, water, sand, cabinet (keys of PARTS);
## fish=koi:2,jelly:1; view=room (as you walk up), panel[:tab] or close (no
## panel); secs=how long it has run first; feed=1; size=1600x900.

var game: Node
var frame := 0
var o := {"view": "close", "secs": "6", "frames": "1", "size": "1600x900"}
var out := "/tmp/tank.png"
var node
var shot := 0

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
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		g.home.take_new()
		g.home.cells()
		var wi: int = g.base.base_wi()
		g.travel(wi)
		g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	if frame == 60:
		node = g.exchange.node
		var tk = node.tank
		for part in tk.PARTS:
			if o.has(part):
				assert(tk.choose(part, str(o[part])))
		if o.has("fish"):
			tk.set_up.fish = {}
			for f in str(o.fish).split(","):
				tk.set_up.fish[f.get_slice(":", 0)] = int(f.get_slice(":", 1))
			tk.saved(g.home.lay())
			tk.restock()
		node.tank_lit()
		for s in node.stations:
			if str(s.kind) == "tank":
				node.player.p = s.p + (Vector2(-44, 6) if o.view == "close" else Vector2(0, 8))
				node.player.face = -PI * 0.5
				node.near = s
		if str(o.view).begins_with("panel"):
			node.interact()
			if ":" in str(o.view):
				node.modal.pick_tab(str(o.view).get_slice(":", 1))
		if o.view == "close":
			node.ZOOM = 2.9 * 2.0
		if o.has("feed"):
			tk.feed()
		for i in range(int(float(o.secs) * 24.0)):
			tk.step(1.0 / 24.0)
		node.cam = node.player.p
	if frame > 60 and o.view != "room" and o.view != "close":
		node.close_up = 1.0
	if frame > 60 and o.view == "close":
		node.cam = node.tank.p + Vector2(0, -6)
	if frame >= 70:
		if int(o.frames) == 1:
			root.get_texture().get_image().save_png(out)
			quit()
			return false
		DirAccess.make_dir_recursive_absolute(out)
		root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, shot], 0.95)
		shot += 1
		if shot >= int(o.frames):
			quit()
	return false
