extends SceneTree
## Dev tool: frames of a big entrance (src/galaxy/entrances.gd) as it plays.
##   xvfb-run -a godot --path godot -s res://tools/entrance_shot.gd -- out_dir what [secs,secs,...] [WxH]
## what: a mothership's or war base's id (ship:vharr, base:rust), fleet, titan,
## a great station (station:concord_prime), or a capital's site key (city_terra). Saves out_dir/<what>_<secs>.png.

var game: Node
var frame := 0
var out := "/tmp"
var what := "ship:vharr"
var at: Array = [0.0, 1.2, 3.0, 6.5, 9.0]
var e: Dictionary = {}
var began := false

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	what = a[1]
	if a.size() > 2:
		at = Array(a[2].split(",")).map(func(x): return float(x))
	var size := a[3].split("x") if a.size() > 3 else PackedStringArray(["1280", "720"])
	root.size = Vector2i(int(size[0]), int(size[1]))
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _stage():
	var g = game
	g.settings["ui_v192_card"] = true
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.entrances.clear()
	g.S.fuel = 1e6
	if what.begins_with("city_"):
		var st: Dictionary = g.landing.st()
		st.site = what
		st.pad = g.landing.assign_pad(what)
		st.body = str(g.landing.site(what).body)
		g.landing.resumed = true
		g.scenes.enter("surface", {"site_key": what, "district": "port"})
		return
	if what in ["fleet", "titan"]:
		var si: int = g.db.system_of(int(g.S.current))
		var gs: Dictionary = g.galaxy.state()
		gs.owner[str(si)] = "concord"
		gs.strength[str(si)] = 125.0
		gs.known[str(si)] = 1
		gs.contested[str(si)] = {"att": "vharr", "def": "concord", "s": 130.0, "from": si, "t": 0.0}
		e = g.gevents.open(si)
		e.siege = what == "titan"
		g.gevents.join(int(e.id), "concord")
		g.S.player = e.p + Vector2(1150, 60)
		if what == "titan":
			g.stores.section(g.entrances).seen["fleet:vharr"] = 1
		return
	if what.begins_with("station:"):
		for i in range(g.db.systems.size()):
			if str(g.db.systems[i].key) == what.get_slice(":", 1):
				g.entrances._known_stations()
				g.explore.chart(i)
				g.travel(g.universe.station_planet(i))
		g.S.player = (g.exchange.spots(int(g.S.current))[0] as Vector2) + Vector2(500, 1500)
		return
	var m: Dictionary = g.mothers.by_id(what)
	g.explore.chart(int(m.si))
	g.travel(int(m.wi))
	g.S.player = g.mothers.pos(int(m.wi), str(m.kind)) + Vector2(1500, 1500 if str(m.kind) == "ship" else -1500)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame == 20:
		_stage()
	if frame < 40:
		return false
	var en = g.entrances
	if not began:
		began = not en.cur.is_empty()
		if frame > 1500:
			print("never began: ", what)
			OS.kill(OS.get_process_id())
		return false
	if en.cur.is_empty() or en.t >= float(at[0]):
		var name := "%s/%s_%s.png" % [out, what.replace(":", "_"), str(at[0])]
		root.get_texture().get_image().save_png(name)
		print("saved ", name, " t ", en.t, " zoom ", g.zoom, " hud ", g.ui.visible)
		at.pop_front()
		if at.is_empty():
			OS.kill(OS.get_process_id())
			return true
	return false
