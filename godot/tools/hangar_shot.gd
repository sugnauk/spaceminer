extends SceneTree
## Dev tool: screenshot a hangar deck (stations/hangar.gd) after it settles.
##   godot --path godot -s res://tools/hangar_shot.gd -- out.png [where] [hull] [x y] [zoom] [frames]
## where: station or home (your own hangar at your base); hull: a hull key
## ("" = the starting ship); x y: where you stand, in deck tiles ("-" = the
## default spot); zoom: the deck zoom ("-" = the size's own); frames: how
## long to let the deck run first (crew walk, traffic moves; default 240).
## "ship" stands you aboard, at the weapon wall (the ship camera and its
## see-through walls; x y then nudge you from there, in tiles).
## "term" as where opens your bay's services terminal (hangar_ops.gd) on a
## damaged ship; "work" sends the repair crew, munitions and fuel cart out;
## "ore" opens it at another system's station with mined ore in the hold.
## "guide" has ships coming in on every other bay, with the attendants waving.
## "deck" stands you mid-deck aboard; "far" stands you a few strides off your ship's ramp (its whole hull) and
## "near" at the foot of it (the hull cut open to its deck, hull_cut.gd).
## "--region clans" (any faction_style.gd STATIONS key) shows that station style.
## "--nohud" hides the screen furniture.
## "--guest marr,nomad,rare_radar" parks an auction rival on a bay in what they won.
## Run under xvfb-run for a real renderer.

var game: Node
var frame := 0
var out := "/tmp/hangar.png"
var where := "station"
var hull := ""
var xy := Vector2(-1, -1)
var zoom := -1.0
var settle := 240
var node

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: where = args[1]
	if args.size() >= 3 and args[2] != "-": hull = args[2]
	if args.size() >= 5 and args[3] != "-": xy = Vector2(float(args[3]), float(args[4]))
	if args.size() >= 6 and args[5] != "-": zoom = float(args[5])
	if args.size() >= 7: settle = int(args[6])
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	# only the last frames need drawing: far quicker on a software renderer
	RenderingServer.render_loop_enabled = frame >= 40 + settle - 3
	var g = game
	if frame == 40:
		var args := OS.get_cmdline_user_args()
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		if hull != "":
			for i in range(g.db.data.HULLS.size()):
				if str(g.db.hull(i).key) == hull:
					g.S.hull_owned.append(i)
					g.S.hull_id = i
		if where == "ore":
			g.travel(g.universe.station_planet(1))
			for i in [18, 11, 26, 1, 2]:
				g.S.cargo[i] = 12
		var opts := {"wi": int(g.S.current), "bay": 1, "label": "DEV HANGAR", "sub": ""}
		var rg := args.find("--region")
		if rg >= 0:
			opts["region"] = args[rg + 1]     # any station style (faction_style.gd STATIONS)
		if where in ["home"]:
			opts["home"] = true
		g.exchange._swap(g.exchange.HANGAR, opts)
		node = g.exchange.node
		if zoom > 0.0:
			node.zoom = zoom
		var gi := args.find("--guest")
		if gi >= 0:
			var w: PackedStringArray = args[gi + 1].split(",")
			g.auctions.st().flown = {w[0]: {"hull": g.purchases._hull_id(w[1]), "paint": w[2]}}
			for i in range(200):
				if not node.traffic.any(func(tr): return tr.has("guest")):
					node.call_in(node.traffic[i % node.traffic.size()])
			for tr in node.traffic:
				if tr.has("guest"):
					tr.state = "parked"
					tr.wait = 999.0
					print("guest in bay ", tr.bay, " ", tr.guest)
					node.player.p = node.bay_centre(int(tr.bay)) + Vector2(0, 7.0 * node.T)
					node.player.seated = false
		if where == "ship" and node.ship != null:
			var at: Vector2 = node.ship.seat_p
			for e in node.ship.storage:
				if e.kind == "wall":
					at = e.use
					break
			node.player.p = at + (xy * node.T if xy.x > -1.0 else Vector2.ZERO)
			node.player.seated = false
			node.player.face = -PI * 0.5
		elif where in ["far", "near", "deck"] and node.ship != null:
			node.player.p = node.ship.ramp_foot() + Vector2(0, (6.0 if where == "far" else 1.0) * node.T)
			if where == "deck":
				node.player.p = node.ship.tile(node.ship.cc, node.ship.deck * 0.6)
			node.player.seated = false
			node.player.face = -PI * 0.5
		elif xy.x >= 0.0:
			node.player.p = xy * node.T
			node.player.seated = false
		node.cam = node.player.p
	if frame == 40 + 30 and where == "ore":
		node.open_ops()
	if frame == 40 + 30 and where in ["term", "work"]:
		# some battle damage and spent missiles, so the crew have work
		for k in g.pilot.SUBSYSTEMS:
			g.pilot.st().sub[k] = 0.6
		g.pilot.st().missiles = 0
		g.S.credits = 50000.0
		if where == "work":
			node.ops.order_repair()
			node.ops.order_rearm()
			node.ops.arrived()
		else:
			node.open_ops()
	if where == "guide" and frame > 40:      # ships coming in at every bay, their attendants at work
		for tr in node.traffic:
			tr.state = "landing"
			tr.k = 0.45
	if frame == 41 and OS.get_cmdline_user_args().has("--nohud"):
		node.hud.visible = false
		for c in g.find_children("*", "CanvasLayer", true, false):
			if not c.is_ancestor_of(node):
				c.visible = false
	if frame == 41 + settle:
		if node.get("ops") != null:
			print("PA ", node.ops.pa, " crew ", node.ops.crew.map(func(c): return [c.p / node.T, c.get("at_work", false)]), " ramp ", node.ramp_low() / node.T, " term ", node.ops.term_p / node.T, " cart ", node.ops.cart.get("p", Vector2.ZERO) / node.T)
		root.get_texture().get_image().save_png(out)
		quit()
	return false
