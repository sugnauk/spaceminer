extends SceneTree
## The record player of your base (stations/record_player.gd) and the sleeves.
##   xvfb-run -a godot --path godot --fixed-fps 60 -s res://tools/record_shot.gd -- OUT_DIR VIEW [VIEW ...]
## VIEW: sheet (every sleeve), or in the base, with ":" and what else you want:
## room (as you walk up), close (nearer), panel (choosing); then got=N, how many
## you have found, on=KEY, what plays, pick=KEY, the one you look at. As in
## panel:got=9:on=river. A record where it lies: sign_shot.gd PLACE record.

const Stage3D := preload("res://src/ui/stage3d.gd")
const Discs := preload("res://src/core/discs.gd")

var game: Node
var frame := 0
var out := "/tmp"
var views: Array = []
var o := {}
var since := 0
var sheet

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	views = Array(a.slice(1))
	root.size = Vector2i(1600, 900)
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func start():
	var g = game
	o = {"view": views[0].get_slice(":", 0), "got": "2", "on": "", "pick": ""}
	for q in views[0].split(":").slice(1):
		o[q.get_slice("=", 0)] = q.get_slice("=", 1)
	if g.exchange.node != null:
		g.exchange._unmount()
	if sheet != null:
		sheet.queue_free()
		sheet = null
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	if o.view == "sheet":
		_sheet()
		return
	g.S = g.new_state(true)
	g.rebuild_all()
	g.home.take_new()
	g.home.cells()
	for k in Discs.DISCS.keys().slice(2, int(o.got)):
		g.discs.st().got.append(k)
	g.discs.play(o.on)
	var wi: int = g.base.base_wi()
	g.travel(wi)
	g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})

func _sheet():
	sheet = ColorRect.new()
	sheet.color = Color("#20242e")
	sheet.size = Vector2(root.get_visible_rect().size)
	var top := CanvasLayer.new()
	top.layer = 100
	root.add_child(top)
	top.add_child(sheet)
	var st = Stage3D.new(game)
	st.size = sheet.size
	sheet.add_child(st)
	st.begin()
	var i := 0
	var c: Vector2 = (sheet.size - Vector2(0, 14)) / Vector2(5, 4)
	for k in Discs.DISCS:
		var at := Control.new()
		at.position = Vector2(i % 5, i / 5) * c + Vector2(6, 2)
		at.size = c - Vector2(12, 16)
		sheet.add_child(at)
		st.show_item(k, at, "vx_rec_" + k, {"lie": "up", "yaw": 1.25, "pitch": 0.12, "room": 0.96, "fit": true, "life": false})
		var l: Label = game.ui.lbl(str(Discs.DISCS[k].title), 8, Color.WHITE)
		l.position = at.position + Vector2(0, at.size.y - 1)
		l.size.x = at.size.x
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sheet.add_child(l)
		i += 1
	st.finish()

func _process(_dt: float) -> bool:
	if game.loading != null and is_instance_valid(game.loading):
		return false
	frame += 1
	if frame < 30:
		return false
	if since == 0:
		start()
	since += 1
	# only the last frames are drawn, which is several times quicker without a
	# graphics card; needs --fixed-fps
	RenderingServer.render_loop_enabled = since >= 54
	var node = game.exchange.node
	if o.view != "sheet":
		if since == 20:
			node.player.seated = false
			for s in node.stations:
				if str(s.kind) == "records":
					node.player.p = s.p + (Vector2(-46, 10) if o.view == "close" else Vector2(0, 6))
					node.player.face = -PI * 0.5
			node.update_near()
			node.cam = node.player.p
			if o.view == "panel":
				node.interact()
				if o.pick != "":
					node.modal.pick = o.pick
					node.modal.rebuild()
			if o.view == "close":
				node.ZOOM = 5.8
		if since > 20 and o.view == "close":
			node.cam = node.players[0].p
		if since > 20 and o.view == "panel":
			node.close_up = 1.0
	if since < 60:
		return false
	root.get_texture().get_image().save_png("%s/%s.png" % [out, views[0].replace(":", "_").replace("=", "")])
	views.pop_front()
	since = 0
	if views.is_empty():
		OS.kill(OS.get_process_id())
		return true
	return false
