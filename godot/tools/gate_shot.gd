extends SceneTree
## Dev tool: puts the ship at a jump gate and saves a screenshot.
##   godot --path godot -s res://tools/gate_shot.gd -- out.png [from_key] [to_key] [zoom] [phase]
## phase: queue, scan, spool, fire, or burst (the arrival shockwave), with an
## optional ":k" for how far into it (0..1), e.g. "spool:0.8", "fire:0.85".

var game: Node
var frame := 0
var out := "/tmp/gate.png"
var from_key := "narrows"
var to_key := "vharr_gate"
var zoom := 0.5
var ph := "spool"

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: from_key = args[1]
	if args.size() >= 3: to_key = args[2]
	if args.size() >= 4: zoom = float(args[3])
	if args.size() >= 5: ph = args[4]
	root.size = Vector2i(1600, 900)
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
		g.S.credits = 42000.0
		var si: int = g.db.system_by_key(from_key)
		g.explore.chart(si)
		g.travel(g.universe.station_planet(si))
	if frame == 60:
		var gt: Dictionary = g.gates.toward(g.db.system_by_key(from_key), g.db.system_by_key(to_key))
		print("gate ", gt.get("name", "?"), " at ", gt.get("p"))
		g.S.player = Vector2(gt.p) - Vector2(gt.dir) * 160.0
		g.zoom = zoom
		if ph != "" and not ph.begins_with("burst"):
			g.gates.start(gt)
	if frame > 60 and frame < 200:
		g.camera.position = g.S.player
		var gt2: Dictionary = g.gates.toward(g.db.system_by_key(from_key), g.db.system_by_key(to_key))
		var bits := ph.split(":")
		var k := float(bits[1]) if bits.size() > 1 else 0.5
		match bits[0]:
			"spool":
				g.gates.seq.phase = "spool"
				g.gates.seq.t = g.gates.SPOOL * (1.0 - k)
			"fire":
				g.gates.seq.phase = "fire"
				g.gates.seq.t = g.gates.FIRE_T * (1.0 - k)
			"burst":
				g.gates.burst = {"id": str(gt2.id), "t": g.gates.BURST_T * (1.0 - k), "s": g.S}
			"":
				pass
			_:
				g.gates.seq.phase = bits[0]
				g.gates.seq.t = 999.0
	if frame == 200:
		root.get_texture().get_image().save_png(out)
		quit()
	return false
