extends SceneTree
## Dev tool: a debris field in the running game (careers/orbit_junk.gd), your
## ship cutting it up, and a satellite still in service.
##   godot --path godot -s res://tools/junk_shot.gd -- out_dir [planet] [field] [zoom] [views]
## views: comma list of field, cut (the beam at work on the satellite), live
## (a working satellite), steal (the beam on it) and wide (zoomed out). Run under xvfb-run.

var game: Node
var frame := 0
var out := "/tmp/junk"
var wi := 0
var fi := 0
var zoom := 1.4
var views: Array = ["field", "cut", "live", "wide"]
var n := 0

## Runs after the game's own step, which lets go of the beam each frame.
class Late extends Node:
	var tool
	func _process(_dt):
		tool.late()

func late():
	if views.is_empty() or not views[0] in ["cut", "steal"] or n == 0:
		return
	var sv = game.salvage
	var h: Dictionary = sv.hulk(str((game.junk.fields(wi)[fi].pieces[0] if views[0] == "cut" else game.junk.live(wi)[0]).id))
	if h.is_empty():
		return
	var i: int = sv.nearest_block(h, game.S.player)
	if n < 10:
		sv.scrape(h, i)
		i = sv.nearest_block(h, game.S.player)
	sv.beam_on = true
	sv.cut_id = str(h.id)
	sv.beam_to = sv.block_pos(h, i)
	sv.jet.show_at(sv.beam_to)

func _initialize():
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	if a.size() > 1: wi = int(a[1])
	if a.size() > 2: fi = int(a[2])
	if a.size() > 3: zoom = float(a[3])
	if a.size() > 4: views = Array(a[4].split(","))
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		if wi != int(g.S.current):
			g.travel(wi)
		var l := Late.new()
		l.tool = self
		l.process_priority = 1000
		root.add_child(l)
	if frame < 50:
		return false
	var f: Dictionary = g.junk.fields(wi)[fi]
	var view: String = views[0]
	g.zoom = zoom
	g.zoom_target = zoom
	g.S.velocity = Vector2.ZERO
	g.S.facing = -0.6
	match view:
		"field":
			g.S.player = f.p + Vector2(20, 105)
		"cut":
			g.S.player = f.pieces[0].p + Vector2(75, 75)
			g.S.facing = -2.4
		"live", "steal":
			var up: Array = g.junk.live(wi)
			if not up.is_empty():
				g.S.player = up[0].p + Vector2(-60, 90)
		"wide":
			g.zoom = 0.45
			g.zoom_target = 0.45
			g.S.player = f.p + Vector2(0, 420)
	n += 1
	if n >= 14:
		root.get_texture().get_image().save_png("%s/%s_%d_%d.png" % [out, view, wi, fi])
		n = 0
		views.pop_front()
		if views.is_empty():
			quit()
			return true
	return false
