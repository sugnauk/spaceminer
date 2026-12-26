extends SceneTree
## Dev tool: screenshots aboard a mothership, a war base or a criminal base.
##   xvfb-run godot --path godot -s res://tools/mother_tour.gd -- out_dir ship:concord floor:x:y[:zoom] ...
## x and y are tiles. zoom 0.3 takes in most of a deck. A stop called
## panel:war_table (or admiral, harbour) opens that counter where you stand.
## keeper:guns/cheer@0.2[:zoom] is that shop's keeper in that state
## (shopkeep.gd), so many seconds in; guns/work with you out of sight.
## den:kitchens is a criminal base; there panel:work (or vats, you) opens the
## boss's table.

var game: Node
var frame := 0
var out := "/tmp"
var id := "ship:concord"
var stops: Array = []
var at := -1
var since := 0
var keep := {}
var how: PackedStringArray = []

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	id = args[1]
	stops = args.slice(2)
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	# draw only the last frames before a picture: slow without a graphics card (run with --fixed-fps 60)
	RenderingServer.render_loop_enabled = at >= 0 and since >= 2
	var g = game
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.ui.visible = false
		g.S = g.new_state(true)
		g.rebuild_all()
		var den := id.begins_with("den:")
		if den:
			g.dens.find(id.substr(4))
		var yard := id.begins_with("line:")          # a station of the old freight line
		var m: Dictionary = g.dens.one(id.substr(4)) if den else (g.yards.one(id.substr(5)) if yard else g.mothers.by_id(id))
		if yard:
			g.S.credits = 2.0e6
			g.story.st().flags[g.line.STATIONS[id.substr(5)].flags[0]] = true
		var wi := int(m.wi)
		g.S.current = wi
		var o: Dictionary = (g.dens if den else g.mothers).dock_opts(id.substr(4) if den else id) if not yard else g.yards.dock_opts(id.substr(5))      # straight aboard: the hangar is slow to draw
		o["wi"] = wi
		g.exchange._swap(g.exchange.LAIR if den else (g.exchange.LINE if yard else g.exchange.MOTHER), o)
	if frame < 300 or g.exchange.busy():      # the title fades out
		return false
	var room = g.exchange.node
	if room == null:
		return false
	since += 1
	if not keep.is_empty():
		keep["play"] = []
		g.exchange.node.gaze = keep.p - Vector2(0, (float(keep.z) + 14.0) * g.exchange.node.vox.view_tan)
		g.exchange.node.cam = g.exchange.node.gaze
		g.exchange.node.panel.visible = false
		g.ui.visible = false
		keep["calm"] = 9.0
		keep.state = str(how[0]) if how[0] != "work" else "idle"
		keep.st = float(how[1]) if how.size() > 1 else 0.2
		if how[0] == "work":
			keep.room = Rect2()
	if at >= 0 and since < 6:
		return false
	if at >= 0:
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, id.replace(":", "_"), str(stops[at]).replace(":", "_").replace("/", "_")])
	if at < 0:
		root.size = Vector2i(1600, 900)
	at += 1
	since = 0
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	var s := str(stops[at]).split(":")
	if room.modal != null:
		room.modal.close()
	keep = {}
	room.gaze = null
	if s[0] == "keeper":
		how = s[1].get_slice("/", 1).split("@")
		for k in room.keepers:
			if room.Shopkeep.shop_of(k) == s[1].get_slice("/", 0):
				keep = k
		if int(keep.fl) != room.fl:
			room.enter_floor(int(keep.fl))
		room.player.p = keep.p + Vector2(26, 50)
		if how[0] == "point":           # at something you look at
			for d in room.displays:
				if d.zone == keep.zone and d.p.y > keep.p.y + 30.0:
					room.player.p = d.p + Vector2(0, 14)
		room.ZOOM = 4.2 * (float(s[2]) if s.size() > 2 else 1.0)
		return false
	if s[0] == "panel" and id.begins_with("den:"):
		var tb = (room.Desk.Pit if s[1] == "pit" else room.Desk.Table).new(game, room)
		if s[1] != "pit":
			tb.tab = s[1]
		room.open_modal(tb)
		tb.rebuild()
		return false
	if s[0] == "panel" and id.begins_with("line:"):
		var dk = room.Desk.new(game, room)
		dk.tab = s[1]
		room.open_modal(dk)
		dk.rebuild()
		return false
	if s[0] == "panel":
		room.near = {"item": {"kind": s[1], "key": ""}, "info": {}, "p": room.player.p, "zone": 0}
		room.interact()
		return false
	if int(s[0]) != room.fl:
		room.enter_floor(int(s[0]))
	room.player.p = room.at(int(s[0]), float(s[1]), float(s[2]))
	room.cam = room.player.p
	room.ZOOM = 4.2 * (float(s[3]) if s.size() > 3 else 1.0)
	return false
