extends SceneTree
## Dev tool: screenshot the lightspeed / gate jump tunnel at a moment.
##   godot --path godot -s res://tools/tunnel_shot.gd -- out.png [kind] [t] [steer_x] [steer_y]
## kind: jump (lightspeed between systems), gate (a gate jump, Vharr red),
## or trip (a long flown trip to another planet in the system).
## t: seconds into the tunnel (a jump lasts 2.4 s, a trip 20 s here); several,
## comma separated, go to out_0.png, out_1.png ... in one run. Each waits GAP
## frames, so the planets passed have time to bake and fade in.

const GAP := 90

var game: Node
var frame := 0
var out := "/tmp/tunnel.png"
var kind := "jump"
var at := 0.8
var ats: Array = []
var shot := 0
var steer := Vector2.ZERO

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1: out = args[0]
	if args.size() >= 2: kind = args[1]
	if args.size() >= 3: ats = Array(args[2].split(",")).map(func(x): return float(x))
	if ats.size() > 0: at = ats[0]
	if args.size() >= 5: steer = Vector2(float(args[3]), float(args[4]))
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
		g.S = g.new_state(true)
		g.rebuild_all()
	if frame == 60:
		var opts := {}
		if kind == "gate":
			opts["gate"] = Color("#ff6a5a")
		elif kind == "trip":
			opts["dur"] = 20.0
			opts["route"] = {"from": int(g.S.current), "to": int(g.S.current) + 3}
		g.scenes.transition("jump", "KESTREL REACH", Callable(), Callable(), "Frontier system", opts)
	if frame > 60 and not g.scenes.trans.is_empty():
		var tr: Dictionary = g.scenes.trans
		tr.t = at
		tr.done = at >= float(tr.dur) * 0.5
		tr.steer = steer
		tr.steer_v = steer * 0.5
	if frame >= 60 + GAP and (frame - 60) % GAP == 0:
		root.get_texture().get_image().save_png(out if ats.size() < 2 else "%s_%d.png" % [out.get_basename(), shot])
		shot += 1
		if shot >= ats.size():
			quit()
			return true
		at = ats[shot]
	return false
