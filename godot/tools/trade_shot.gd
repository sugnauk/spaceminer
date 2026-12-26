extends SceneTree
## Dev tool: stills of the drug trade (careers/black_trade.gd).
##   xvfb-run -a godot --path godot --fixed-fps 20 -s res://tools/trade_shot.gd -- out_dir what [what ...]
## what: prices (the Wristlink page), sell, lot, elsewhere (a black market's
## counter at Slake's Kitchens), store_kitchens, store_split, store_liner (your
## pallets there), corner (a city dealer), talk (their panel), deal (a guard
## coming round during a hand-over). A capital's system number after a colon
## picks the city: corner:4. runs: the cargo screen at your base with a crew to
## carry contraband, out: with one on its way. room_kitchens, room_split,
## room_liner: the back rooms. ladder_kitchens, ladder_split, ladder_liner: a
## boss's table, their big job next
const HOLD := 50
var game: Node
var frame := 0
var at := 0
var since := -1
var out := ""
var what: Array = []
var sc = null

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	what = a.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _setup(k: String, n: int):
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	if g.exchange.node != null:
		g.exchange._unmount()
	g.ui.menu = false
	g.ui.close()
	g.S = g.new_state(true)
	g.rebuild_all()
	g.S.bmarket = {"done": 3, "open": true}
	g.S.credits = 42000.0
	g.contraband.st().hold = {"starsalt": 84, "driftmoss": 40, "burnrush": 26}
	sc = null
	for i in range(g.db.systems.size()):
		g.progress.open_system(i)
	for id in g.dens.DENS:
		g.dens.find(id)
	if k == "prices":
		g.cbay.items("den:kitchens")["illicit:starsalt"] = 340
		g.ui.open("c_trade")
	elif k in ["runs", "out"]:
		g.cbay.items("base")["illicit:starsalt"] = 84
		g.cbay.items("base")["illicit:driftmoss"] = 300
		g.cbay.items("base")["ore:3"] = 60
		if k == "out":
			g.cbay.send("base", "den:kitchens", "illicit:driftmoss", 300)
		g.exchange._swap(g.exchange.BASE, {"wi": g.base.base_wi(), "home": true, "label": "HOME BASE", "sub": ""})
		sc = g.exchange.node
		var p = load("res://src/stations/cargo_panel.gd").new(g, sc, "base", "away")
		p.dest = "den:kitchens"
		sc.open_modal(p)
		p.rebuild()
	elif k in ["corner", "talk", "deal"]:
		var si: int = n if n >= 0 else int(g.btrade.cities()[0])
		var site: Dictionary = g.sites.capitals.city_site(si)
		g.S.current = int(g.sites.planet_of(site))
		g.stores.section(g.entrances).seen[str(site.key)] = 1
		g.sites.enter(str(site.key), 0, {})
	else:
		var id := k.trim_prefix("store_") if k.begins_with("store_") and k != "store_room" else k.trim_prefix("room_") if k.begins_with("room_") else k.trim_prefix("ladder_") if k.begins_with("ladder_") else "kitchens"
		var m: Dictionary = g.dens.one(id)
		g.S.current = int(m.wi)
		var o: Dictionary = g.dens.dock_opts(id)
		o["wi"] = int(m.wi)
		g.exchange._swap(g.exchange.LAIR, o)
		sc = g.exchange.node
		g.cbay.items("den:" + id)["illicit:starsalt"] = 340
		g.cbay.items("den:" + id)["illicit:burnrush"] = 160
		if k == "store_room" or k.begins_with("room_"):
			var q: Array = sc.deck.back.at
			sc.set_meta("at", sc.at(0, q[0], q[1] + 1.3))
		elif k.begins_with("store_"):
			sc.set_meta("at", sc.store + Vector2(56, 52))
		elif k.begins_with("ladder_"):
			g.crewwork.st().step[g.crewwork.crew_of(id)] = 3
			sc.open_modal(load("res://src/stations/lair_desk.gd").Table.new(g, sc))
		else:
			var f = load("res://src/stations/fence_desk.gd").new(g, sc)
			sc.open_modal(f)
			f.pick_tab({"elsewhere": "prices"}.get(k, k))

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	if frame < 20 or g.scenes.busy():
		return false
	var bits := str(what[at]).split(":")
	var k := bits[0]
	if since < 0:
		if g.scenes.in_mode():
			g.scenes.exit({})
			return false
		_setup(k, int(bits[1]) if bits.size() > 1 else -1)
		since = 0
		return false
	if k in ["corner", "talk", "deal"]:
		if g.sites.scene() == null:
			return false
		if sc == null:
			sc = g.sites.scene()
			g.entrances.stop()
			print("dealer ", sc.dealer.p, " market ", sc.map.stops.get("market"))
			sc.player.p = sc.dealer.p + Vector2(20, 24)
			sc.cam = sc.player.p
			if k == "talk":
				sc.dealer.use()
		var d = sc.dealer
		if k != "talk":                 # the pair come by; at a deal they look the other way
			for i in range(2):
				d.guards[i].p = d.p + Vector2(130 + 22 * i, -14 + 10 * i)
				d.guards[i].to = d.guards[i].p
				d.guards[i].face = 2.95 if k == "corner" else 0.35
		if k == "deal" and since == 2:
			d.start(str(g.btrade.wants(d.si)[0]), 6)
	since += 1
	# only the last frames are drawn (needs --fixed-fps): software drawing is slow
	RenderingServer.render_loop_enabled = since < 3 or since >= HOLD - 4
	if (k.begins_with("store_") or k.begins_with("room_")) and since < HOLD - 4:
		sc.player.p = sc.get_meta("at")
		sc.cam = sc.player.p - Vector2(0, 62 if k == "store_room" or k.begins_with("room_") else 0)
	if (k == "store_room" or k.begins_with("room_")) and since == HOLD - 4:      # the room, not what it has to tell you
		for q in root.find_children("*", "CanvasLayer", true, false):
			q.visible = q.is_ancestor_of(sc)
	if since < HOLD:
		return false
	root.get_texture().get_image().save_png("%s/%s.png" % [out, str(what[at]).replace(":", "_")])
	at += 1
	since = -1
	if at >= what.size():
		OS.kill(OS.get_process_id())
		return true
	return false
