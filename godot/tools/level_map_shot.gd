extends SceneTree
## Dev tool: the close-up maps of the Wristlink (Map > Local and Map > Area) as
## the game draws them, one run for several places.
##   xvfb-run -a godot --path godot -s res://tools/level_map_shot.gd -- out_dir stop [stop ...]
## stop: local[:<planet index>][:<zoom>] the belt round a planet, station:<system key> a
## station's deck from inside, site:<key> a planet site or city, ship[:<hull>],
## base, hangar, hall (ship sales), wreck, mother:<id>, den:<id>, near:<den id>. "hud" after a place (local:0:hud) leaves the
## window shut, for the minimap. In the environment: ORE=<index> lights that
## ore up, TO="<place>" sets a route there, AT="<place>" stands you at one first (AT=stairs:<n> below a flight of stairs), ZOOM=whole or a number, HOLD=<frames> waits longer. Saves out_dir/<stop>.png.

var game: Node
var frame := 0
var out := "/tmp/maps"
var stops: Array = []
var at := -1
var since := 0
var hold_for := int(OS.get_environment("HOLD")) if OS.get_environment("HOLD") != "" else 60
var ore := ""             # ORE=<index> in the environment: light that ore up

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	stops = args.slice(1)
	ore = OS.get_environment("ORE")
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _go(stop: String):
	var g = game
	var q := stop.split(":")
	g.ui.close()
	if q[0] == "local":
		if g.exchange.node != null:
			return
		var wi := int(q[1]) if q.size() > 1 else 0
		g.S.current = wi
		g.rocks.ensure(wi)
		var rg: Dictionary = g.rocks.ring(wi)
		g.S.player = rg.c + Vector2.from_angle(g.rocks.base_angle() + 0.12) * float(rg.r)
	elif q[0] == "station":
		var wi: int = g.db.capital_planet(g.db.system_by_key(q[1]))
		g.S.current = wi
		var o := {"wi": wi, "label": g.exchange.label(wi).to_upper(), "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
		g.exchange._swap(g.exchange.hall_scene(o), o)

	elif q[0] == "site":
		var st: Dictionary = g.landing.st()
		st.site = q[1]
		st.pad = g.landing.assign_pad(q[1])
		st.body = str(g.landing.site(q[1]).body)
		g.landing.resumed = true
		g.sites.enter(q[1], int(st.pad), {"district": "port"})
	elif q[0] == "ship":
		if q.size() > 1:
			for i in range(g.db.hulls.size()):
				if str(g.db.hulls[i].name).to_lower() == q[1]:
					g.S.hull_id = i
		g.aboard.enter({})
	elif q[0] in ["base", "hangar", "hall"]:
		var wi: int = g.base.base_wi()
		if q[0] == "base":
			g.travel(wi)
			for k in ["hydro", "trophy", "hire", "obs"]:
				g.home.buy(k)
		var o := {"wi": wi, "bay": 1, "home": q[0] == "base", "label": q[0].to_upper(), "sub": ""}
		g.exchange._swap({"base": g.exchange.BASE, "hangar": g.exchange.HANGAR, "hall": "res://src/stations/sales_hall.tscn"}[q[0]], o)
	elif q[0] == "wreck":
		var gm: Dictionary = g.ground.make_offer(false)
		gm.wi = int(g.S.current)
		gm.erase("site_key")
		gm.type = "clear"
		gm.tier = 1
		g.ground.st().active = gm
		g.ground.board()
	elif q[0] == "mother":                # mother:ship:concord
		g.S.current = int(g.mothers.by_id("%s:%s" % [q[1], q[2]]).wi)
		g.exchange._swap(g.exchange.MOTHER, g.mothers.dock_opts("%s:%s" % [q[1], q[2]]))
	elif q[0] == "den":                   # den:kitchens, a criminal base
		g.dens.find(q[1])
		g.S.current = int(g.dens.one(q[1]).wi)
		g.exchange._swap(g.exchange.LAIR, g.dens.dock_opts(q[1]))
	elif q[0] == "near":                  # near:kitchens, the Local map beside one
		g.dens.find(q[1])
		g.S.current = int(g.dens.one(q[1]).wi)
		g.rocks.ensure(int(g.S.current))
		g.S.player = g.dens.pos(q[1]) + Vector2(0, 900)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	RenderingServer.render_loop_enabled = since > 21
	if frame < 30:
		return false
	if frame == 30:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		return false
	if since == 24 and ore != "" and str(stops[at]).begins_with("local"):
		load("res://src/ui/belt_map.gd").ore = int(ore)
		g.ui.refresh()
	if since == 15 and OS.get_environment("AT") != "":
		var now: Dictionary = g.area_map.current()
		var by := OS.get_environment("AT").split(":")
		if by[0] == "stairs":
			var st: Dictionary = now.floors[int(now.fl)].stairs[int(by[1])]
			g.area_map.scene().player.p = st.r.get_center() - st.up * 50.0
		for p in g.area_map.places(now, int(now.fl)):
			if str(p.name) == OS.get_environment("AT"):
				g.area_map.scene().player.p = p.p + Vector2(0, 30)
	if since == 23 and OS.get_environment("TO") != "":
		var am = g.area_map
		var info: Dictionary = am.current()
		for p in am.places(info, int(info.fl)):
			if str(p.name) == OS.get_environment("TO"):
				am.set_dest(info, int(info.fl), p.p, str(p.name))
		g.ui.refresh()
	if since == 26 and OS.get_environment("ZOOM") != "":
		for b in root.find_children("*", "Control", true, false):
			if b.has_method("whole") and b.has_method("look"):
				var z := OS.get_environment("ZOOM")
				if z == "whole":
					b.look(b.rect.get_center(), b.whole())
				else:
					b.look(g.area_map.current().player if OS.get_environment("AT") != "" else b.to_at, float(z))
	if at < 0 or since > hold_for:
		if at >= 0:
			root.get_texture().get_image().save_png("%s/%s.png" % [out, str(stops[at]).replace(":", "_")])
			print("saved ", stops[at])
		at += 1
		since = 0
		if at >= stops.size():
			OS.kill(OS.get_process_id())
			return true
		_go(stops[at])
		return false
	if g.entrances.on():
		g.entrances.skip()
	if g.exchange.busy() or g.scenes.busy():
		return false
	since += 1
	if g.comms is CanvasItem or g.comms is CanvasLayer:
		g.comms.visible = false          # nobody calls across the picture
	if since == 20 and not str(stops[at]).ends_with("hud"):
		g.ui.open("local" if str(stops[at]).split(":")[0] in ["local", "near"] else "area")
	return false
