extends SceneTree
## Dev tool: screenshot the hub base (careers/home.gd hub layout,
## stations/home_base.gd): the round hub and its holo table, or the north
## hangar gallery with a few ships.
##   godot --path godot -s res://tools/base_shot.gd -- out.png [what] [zoom]
## what: hub (the holo table), wide (the whole base), gallery (the hangar
## row), term (the hangar terminal open), glide (a ship mid-move along the
## row on the gantry), build (a new bay being built), quarters (the cosy
## quarters: kitchen, bed, lounge), armoury (the west wing's gun walls, suit
## pods and plinth; armoury_full: every slot fitted, the range bought, a head of each giant beast;
## trophies_left, trophies_right: the same, close to the giants' figures at that end),
## workshop (the east wing: upgrade bay, bench, paint bay, a rack), paint
## (the paint and mods bay's booth), south (the quarters' wing grown: garden,
## lounge, crew deck, observation deck), lounge / garden / crew (one of those
## rooms up close), obs (the observation deck's glass),
## sleep (asleep in your bed), outside (a few strides off the ship you fly:
## its whole hull, hull_cut.gd), deck (aboard
## the ship you fly in its gallery bay), seat (at its helm), launch (lifting
## out through the roof door), cargo (the cargo bay with crates stored),
## cargo_move (drones carrying crates in from your ship), cargo_panel (the
## cargo control console open), decor / decor_on (station specials standing in
## the quarters, or the pieces in DECOR=a,b; _on with the Decorate mode open), photos
## (the pictures in PHOTOS=a.png,b.png hung in ROOM=quarters, along the wall or at
## AT=column,row:frame;.. ; photos_on: picking one,
## photos_look: looking at one), reach (north of the drafting table, with its
## prompt and the room's pins), menu (the base menu), editor (the ship editor
## open), suitbench (the armour bench open); zoom: the on-foot zoom
## level ("-" = a default for the view); theme: a base theme key to try
## (home.gd THEMES); hull: the ship you fly (default nomad; e.g. skiff, the
## starter). Run under xvfb-run.

const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const SHIPS := ["nomad", "forge", "kestrel", "packhorse"]
const SOUTH_ROOM := {"lounge": "trophy", "garden": "hydro", "crew": "hire"}

var game: Node
var frame := 0
var out := "/tmp/base.png"
var what := "hub"
var zoom := -1.0
var theme := ""
var flown := "nomad"
var node

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: what = args[1]
	if args.size() >= 3 and args[2] != "-": zoom = float(args[2])
	if args.size() >= 4 and args[3] != "-": theme = args[3]
	if args.size() >= 5: flown = args[4]
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func hull_i(g, key: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == key:
			return i
	return -1

## Station specials on every other free tile of a room.
func furnish(g, id: int):
	var ui = node.decor_ui
	var few := OS.get_environment("DECOR")       # DECOR=pool_home,reel_home: just these, with room between
	var keys: Array = g.decor.keys_in("keepsake") if few == "" else Array(few.split(","))
	var step := 2 if few == "" else 3
	for k in keys:
		g.decor.grant(k)
	ui.hroom = id
	var r: Rect2i = node.room_by_id[id].rect
	var n := 0
	for y in range(0, r.size.y):
		for x in range(y % 2, r.size.x, step):
			if n < keys.size() and g.decor.place(keys[n], ui.space(), x, y, 0, ui.ok_tile) >= 0:
				n += 1
	print("placed ", n, " of ", keys.size(), " in ", r)
	if what == "decor_on":
		g.decor.grant("fern")
		ui.enter()
		ui.pick("fern")

## Photos along a room's walls, in every frame.
func hang(g, id: int):
	var ui = node.decor_ui
	ui.hroom = id
	var ids: Array = []
	for f in OS.get_environment("PHOTOS").split(",", false):
		ids.append(g.pictures.add(Image.load_from_file(f)))
	var keep: int = ids.pop_back() if what == "photos_on" else -1
	var r: Rect2i = node.room_by_id[id].rect
	var n := 0
	for a in OS.get_environment("AT").split(";", false):          # AT=10,0:photo_oak_wide_l;..
		var q := a.get_slice(":", 0).split(",")
		print("at ", a, " ", g.decor.hang(ids[n], a.get_slice(":", 1), ui.space(), int(q[0]), int(q[1]), ui.ok_tile))
		n += 1
	for y in range(r.size.y):
		for x in range(r.size.x):
			if n < ids.size() and not OS.has_environment("AT"):
				var k: String = g.pictures.key(g.pictures.LOOKS[n % 3][0], g.pictures.shot(ids[n]).shape, OS.get_environment("SMALL").find(str(n)) < 0)
				if g.decor.hang(ids[n], k, ui.space(), x, y, ui.ok_tile if ui.in_sight(k, x, y) else func(_a, _b): return false) >= 0:
					print("hung ", k, " at ", x, ",", y)
					n += 1
	print("photos ", ids.size(), " hung ", n, " bytes ", g.pictures.st().shots.map(func(s): return s.pic.size()))
	if what == "photos_on":
		ui.enter()
		ui.pick_photo(keep)
		ui.hroom = id
		ui.hover_lock = true
		for x in range(r.size.x):
			ui.hover = Vector2i(r.size.x - 1 - x, 0)
			if ui.ghost_fits():
				break
	if what == "photos_look":
		var e: Dictionary = g.decor.st().placed[int(OS.get_environment("LOOK"))]
		node.player.p = g.decor.centre(e, ui.tiles_of(e)) + Vector2(0, 26)
		node.near = g.pictures.near(ui, node.player.p)
		node.interact()

func _process(_dt: float) -> bool:
	frame += 1
	if what.begins_with("photos"):
		RenderingServer.render_loop_enabled = frame > 147
	if what == "decor":
		RenderingServer.render_loop_enabled = frame > 85
	if what in ["armoury_full", "trophies_left", "trophies_right"]:
		RenderingServer.render_loop_enabled = frame > 124      # nothing to see before; software drawing is slow
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		if what != "hub":
			for k in SHIPS:
				g.S.hull_owned.append(hull_i(g, k))
			if hull_i(g, flown) not in g.S.hull_owned:
				g.S.hull_owned.append(hull_i(g, flown))
			g.S.hull_id = hull_i(g, flown)
		if theme != "":
			g.home.st().theme = theme
		g.home.take_new()
		g.home.cells()
		if what in ["armoury_full", "trophies_left", "trophies_right"]:
			var kinds: Array = g.giants.KINDS.keys()
			var first := OS.get_environment("FIRST")               # FIRST=stag: that figure in the first place (the newest)
			if kinds.has(first):
				kinds.erase(first)
				kinds.push_back(first)
			for k in kinds:
				g.giants.st().heads.append({"kind": k, "name": g.giants.KINDS[k].names[0], "t": 0, "tier": 5 if k in ["worm", "ray"] else 4, "wi": 0})
			# every wall and pod fitted, guns on the walls, the range bought
			g.S.credits = 1e6
			g.home.buy("range")
			g.home.st().arm = {"wall": 4, "pod": 4}
			for k in ["rifle", "smg", "revolver", "machpistol", "pistol", "rifle", "smg", "revolver", "pistol"]:
				g.home.guns().append({"key": k})
		if what in ["workshop", "paint"]:
			# the east wing grown: the paint and mods bay and a rack
			g.S.credits = 1e6
			g.home.buy("paint")
			g.home.buy("storage")
			g.purchases.refit.apply_paint(int(g.S.hull_id), "teal")
		if what in ["south", "obs", "lounge", "garden", "crew"] or what.begins_with("photos"):
			# the quarters grown: garden, lounge, crew deck, observation deck
			g.S.credits = 1e6
			for k in ["hydro", "trophy", "hire", "obs"]:
				g.home.buy(k)
		if what.begins_with("cargo"):
			# crates in the bay: ore, trade goods, and a load aboard to store
			var gk: Array = g.merchant.GOODS.keys()
			g.cbay.st().base = {"ore:0": 66, "ore:2": 30, "goods:" + str(gk[0]): 24, "ore:7": 9}
			g.S.cargo[1] = 24
			g.S.cargo[4] = 12
		if what == "build":
			g.S.hull_owned.append(hull_i(g, "lodestar"))
			g.home.cells()
		var wi: int = g.base.base_wi()
		g.travel(wi)
		g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	if frame == 60:
		node = g.exchange.node
		var core: Dictionary = node.first_room("core")
		match what:
			"hub":
				node.player.p = node.at(core, 5.0, 6.6)
			"wide":
				node.player.p = node.at(core, 5.0, 3.0)
			"outside":
				node.player.p = node.ship.ramp_foot() + Vector2(0, 6.0 * node.T)
			"deck", "seat", "launch":
				node.player.p = node.ship.tile(node.ship.cc, node.ship.deck * 0.55)
				if what != "deck":
					node.player.p = node.ship.seat_p
					node.player.seated = true
			"south":
				node.player.p = node.at(node.first_room("trophy"), 5.0, 4.0)
			"lounge", "garden", "crew":
				node.player.p = node.at(node.first_room(SOUTH_ROOM[what]), 5.0, 4.6)
			"obs":
				node.player.p = node.at(node.first_room("obs"), 4.0, 4.0)
			"workshop":
				node.player.p = node.at(node.first_room("workshop"), 8.0, 6.6)
			"paint":
				node.player.p = node.at(node.first_room("paint"), 2.2, 2.0)
			"armoury", "armoury_full", "trophies_left", "trophies_right":
				var ar: Dictionary = node.first_room("armoury")
				node.player.p = node.at(ar, {"trophies_left": 7.4, "trophies_right": 13.2}.get(what, 11.0), 6.6 if what.begins_with("trophies") else 4.6)
			"decor", "decor_on":
				var dr: Dictionary = node.first_room("quarters")
				node.player.p = node.at(dr, 5.0, 4.0)
				furnish(g, int(dr.id))
			"photos", "photos_on", "photos_look":
				var ph: Dictionary = node.first_room(OS.get_environment("ROOM") if OS.has_environment("ROOM") else "quarters")
				node.player.p = node.at(ph, 5.0, 4.0)
				hang(g, int(ph.id))
			"quarters", "sleep":
				var qr: Dictionary = node.first_room("quarters")
				node.player.p = node.at(qr, 5.0, 4.0)
				if what == "sleep":
					node.player.p = node.bed[1]
					node.sleep_t = 0.0
			"reach", "menu", "suitbench", "editor":
				var wr: Dictionary = node.first_room("workshop")
				node.player.p = node.at(wr, 9.5, 2.4)
				node.player.face = PI * 0.5
				g.S.credits = 4000.0
				if what == "menu":
					node.open_terminal()
				for sk in ["armour" if what == "suitbench" else "", "engine" if what == "editor" else ""]:
					if sk == "armour":
						var SU = load("res://src/onfoot/suits.gd")
						var low: Array = SU.SET_ORDER.filter(func(k): return int(SU.SETS[k].tier) == 1)
						g.personal.st().mk = {}
						for pr in [["torso", 0], ["helmet", 1], ["legs", 0], ["torso", 3], ["legs", 5], ["helmet", 7], ["torso", 6]]:
							var key: String = low[pr[1] % low.size()]
							if not g.personal.owns(pr[0], key):
								g.personal.st().owned[pr[0]].append(key)
							if pr[1] < 2:
								g.personal.wear(pr[0], key)
					elif sk == "engine":
						g.S.owned.engine = [0, 1, 2]
				if what in ["suitbench", "editor"]:
					for s in node.stations:
						if str(s.kind) == ("suitbench" if what == "suitbench" else "workshop"):
							node.near = s
					node.interact()
			"cargo", "cargo_move", "cargo_panel":
				var cr: Dictionary = node.first_room("cargo")
				node.player.p = node.at(cr, 18.6, 14.6)
				if what == "cargo_move":
					g.cbay.store_all("base")
				if what == "cargo_panel":
					for s in node.stations:
						if str(s.kind) == "cargo":
							node.near = s
					node.interact()
			_:
				node.player.p = Vector2(6.0, -3.0) * node.T
		if what == "term":
			for s in node.stations:
				if str(s.kind) == "hterm":
					node.player.p = s.p
					node.near = s
			node.interact()
		if what == "glide":
			node.before_change()
			g.home.move_ship(hull_i(g, "nomad"), 2)
			node.relayout()
	if frame == 62 and what == "glide":
		node = g.exchange.node
	if frame >= 60 and node != null and is_instance_valid(node):
		var zl: float = zoom if zoom > 0.0 else {"hub": 1.0, "wide": 0.55, "term": 0.8, "quarters": 0.9, "decor": 0.8, "decor_on": 0.8, "armoury": 0.75, "workshop": 0.55, "paint": 1.0, "south": 0.42, "obs": 1.0, "lounge": 0.9, "garden": 0.9, "crew": 0.9, "armoury_full": 0.5, "trophies_left": 1.0, "trophies_right": 1.0, "sleep": 0.9, "deck": 0.8, "outside": 0.8, "seat": 0.8, "launch": 0.4, "cargo": 0.55, "cargo_move": 0.45, "cargo_panel": 0.6}.get(what, 0.6)
		if what == "launch" and frame == 61:
			node.start_launch()
		if what == "launch" and node.launch > 0.3:
			node.launch = 0.3
		if what == "sleep" and node.sleep_t > 0.42:
			node.sleep_t = 0.42           # hold the night for the shot
		node.ZOOM = 2.9 * zl
		node.cam = node.player.p + (Vector2(0, -12.0 * node.T) if what in ["gallery", "glide", "build"] else Vector2.ZERO)
		if what in ["deck", "seat"]:
			node.cam = node.player.p
		if what == "outside":
			node.cam = node.ship.tile(node.ship.cc, node.ship.deck * 0.6)
		if what == "launch":
			node.cam = node.flown_bay().p
		if what == "armoury":
			node.cam = node.at(node.first_room("armoury"), 10.5, 3.6)
		if what == "south":
			node.cam = node.at(node.first_room("trophy"), 5.0, 4.0)
		if what == "obs":
			node.cam = node.at(node.first_room("obs"), 5.0, 3.8)
		if SOUTH_ROOM.has(what):
			node.cam = node.at(node.first_room(SOUTH_ROOM[what]), 5.0, 3.8)
		if what in ["workshop", "reach"]:
			node.cam = node.at(node.first_room("workshop"), 14.0, 3.6)
		if what == "paint":
			node.cam = node.at(node.first_room("paint"), 5.0, 3.6)
		if what in ["armoury_full", "trophies_left", "trophies_right"]:
			node.cam = node.at(node.first_room("armoury"), {"trophies_left": 4.0, "trophies_right": 23.0}.get(what, 0.0), 3.6)
		if what.begins_with("photos"):
			var at_x := float(OS.get_environment("CAMX")) if OS.has_environment("CAMX") else 5.0
			node.cam = node.at(node.first_room(OS.get_environment("ROOM") if OS.has_environment("ROOM") else "quarters"), at_x, 2.4)
		if what in ["quarters", "sleep", "decor", "decor_on"]:
			node.cam = node.at(node.first_room("quarters"), 5.0, 3.6)
		if what.begins_with("cargo"):
			node.cam = node.at(node.first_room("cargo"), {"cargo": 13.0, "cargo_move": 21.0, "cargo_panel": 16.0}[what], 8.5)
	var at := 72 if what in ["build", "glide"] else (125 if what == "cargo_move" else 150)
	if frame == at:
		if what.begins_with("cargo") and node.get("cargo") != null:
			for d in node.cargo.drones:
				print("drone ", d.p, " z ", d.z, " job ", d.job.get("dir", ""), " carry ", d.carry)
			print("cargo jobs ", node.cargo.jobs.size(), " ramp ", node.cargo.ramp_p(), " player ", node.player.p)
		for b in node.bays:
			if b.has("gk") or b.has("bk"):
				print("animating ", g.db.hull(int(b.hull)).name, " glide ", b.get("gk", -1), " build ", b.get("bk", -1))
		root.get_texture().get_image().save_png(out)
		quit()
	return false
