extends SceneTree
## Dev tool: the ship auctions (stations/auction_house.gd) in the running game.
## Run under xvfb-run:
##   godot --fixed-fps 10 --path godot -s res://tools/auction_shot.gd -- out_dir <round|drop> <view> ... [--touch] [--size WxH]
## Views: walk, lots, sell, bid (a few bids in), sold (you win), door (its way in
## from the station), a one-off's key (lot_evening: it stands on the stage). Saves out_dir/<house>_<view>.png.

var g
var out := "/tmp/auction"
var house := "round"
var views: Array = []
var at := -1
var since := 0
var frame := 0
var size := Vector2i(1600, 900)

func _initialize():
	var a := Array(OS.get_cmdline_user_args())
	var i := a.find("--size")
	if i >= 0:
		size = Vector2i(int(str(a[i + 1]).get_slice("x", 0)), int(str(a[i + 1]).get_slice("x", 1)))
		a = a.slice(0, i) + a.slice(i + 2)
	a = a.filter(func(x): return not str(x).begins_with("--"))
	out = a[0]
	house = a[1]
	views = a.slice(2)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	g = main if main.get("S") != null else main.get_child(0)

func start():
	g.loader.jobs.clear()
	g.loader.warmed = true
	if g.loading != null and is_instance_valid(g.loading):
		g.loading.queue_free()
		g.loading = null
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.credits = 480000.0
	for i in [0, 3, 12, 14]:
		if not g.S.hull_owned.has(i):
			g.S.hull_owned.append(i)
	g.auctions.st().seed = 77
	var wi: int = g.db.capital_planet(g.db.system_by_key(str(g.auctions.HOUSES[house].system)))
	g.S.current = wi
	var o := {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
	if house == "drop":
		o["style"] = "den"
	if views[0] == "door":
		g.exchange._swap(g.exchange.hall_scene(o), o)
	else:
		o.merge({"house": house})
		g.exchange._swap("res://src/stations/auction_house.tscn", o)

func show(v: String):
	var room = g.exchange.node
	if v == "door":
		print("door at ", room.gate_point(), " hall ", room.has_hall())
		room.player.p = room.gate_point() + Vector2(20, 34)
		if room.get("zoom_to") != null:
			room.zoom_to = 1.2
			room.zoom = 1.2
		room.cam = room.player.p
		return
	if not room.has_method("show_lot"):
		g.exchange._swap("res://src/stations/auction_house.tscn", {"house": house, "wi": int(g.S.current)})
		room = g.exchange.node
	if room.modal != null:
		var open = room.modal
		open.closed.emit()
		if is_instance_valid(open):
			open.queue_free()
		room.modal = null
	g.auctions.finish()
	var U = room.AuctionUI
	var n: int = room.sale().lots.size() - 1
	if v.begins_with("lot_"):
		var p: Dictionary = room.Refit.paint_def(v)
		var l: Dictionary = room.sale().lots[0]
		l.hull = g.purchases._hull_id(str(p.hull))
		l.paint = v
		l.worth = g.auctions.worth(l.hull, v)
		room.lot = {}
		room.show_lot(0)
		room.lot.t = 2.0
		room.hold(true, 0.02)
		room.overlay.visible = false
		return
	match v:
		"walk":
			room.player.p = room.C + Vector2(-60, 326)
		"lots":
			room.show_lot(n)
			room.open_modal(U.Lots.new(g, room))
			g.auctions.look(house, n, "engines")
			g.auctions.look(house, n, "plating")
			g.auctions.nudge_limit(room.sale().lots[n], 1)
			room.modal.page = n
			room.modal.rebuild()
		"sell":
			room.open_modal(U.Lots.new(g, room))
			room.modal.page = -1
			room.modal.rebuild()
		"bid", "sold":
			for s in g.auctions.PARTS:
				g.auctions.look(house, n, s)
			room.sale().lots[n].to = ""
			room.begin(n)
			room.lot.t = 2.0

func _process(_dt: float) -> bool:
	frame += 1
	if frame == 3:
		g.visible = false
	if frame == 6:
		start()
	if frame < 9 or g.exchange.busy():
		return false
	since += 1
	if at >= 0 and views[at] == "door":
		g.exchange.node.player.p = g.exchange.node.gate_point() + Vector2(20, 34)     # not pushed along by the crowd
	var b: Dictionary = g.auctions.bid
	if at >= 0 and views[at] == "sold" and not b.is_empty() and not b.over:
		for s in b.seats:
			s.max = 0.0
		g.auctions.bid_up()
		b.t = 9.0
	if at >= 0 and since < 18:
		return false
	if at >= 0:
		if views[at] == "door":
			print("door at the end, you at ", g.exchange.node.player.p)
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, house, views[at]])
		print("saved ", views[at])
	else:
		root.size = size
	at += 1
	since = 0
	if at >= views.size():
		OS.kill(OS.get_process_id())
		return true
	show(views[at])
	return false
