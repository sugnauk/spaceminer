extends SceneTree
## Dev tool: a fleet battle in one of the battlefields (galaxy/battlefields.gd).
##   xvfb-run -a godot --path godot --fixed-fps 60 -s res://tools/battlefield_shot.gd -- out.png rocks|graves|storm|graves+rocks|storm+graves|storm+rocks [secs] [zoom] [siege] [hot|big|hide|rock]
## The last one goes to a ship that has one: a fighter or a big ship with hot guns, a frigate
## behind cover, a fighter going round a rock. It may take a while: the time is printed.

var game: Node
var frame := 0
var args: PackedStringArray
var e: Dictionary = {}
var t0 := 0.0
var done := 0
var on := -1                  # the ship we look at
var since := 0.0

func arg(i: int, d: String) -> String:
	return args[i] if args.size() > i else d

func _initialize():
	RenderingServer.render_loop_enabled = false      # nothing drawn until the shot: needs --fixed-fps 60
	args = OS.get_cmdline_user_args()
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _start():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.battle.cur = {}
	g.bfields.clear()
	g.S.fuel = 1e6
	var si: int = g.db.system_of(int(g.S.current))
	var gs: Dictionary = g.galaxy.state()
	gs.owner[str(si)] = "concord"
	gs.strength[str(si)] = 125.0
	gs.known[str(si)] = 1
	gs.contested[str(si)] = {"att": "vharr", "def": "concord", "s": 130.0, "from": si, "t": 0.0}
	e = g.gevents.open(si)
	e.siege = arg(4, "") == "siege"
	e.giants = false
	e.land = Array(arg(1, "rocks").split("+"))
	g.gevents.join(int(e.id), "concord")
	g.S.player = e.p + Vector2(170, 120)
	g.gevents.step(0.05)
	e.bt.ph = 1
	e.bt.goals = {"t": 9999.0, "n": 0, "last": "", "won": 0, "lost": 0, "cur": {}}
	g.ui.visible = false
	for s in g.battle.ships(e):
		s.p = g.battle.post(e, s)
	g.zoom = float(arg(3, "0.5"))
	g.zoom_target = g.zoom
	t0 = float(g.time)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame < 40:
		return false
	if frame == 40:
		_start()
		return false
	g.S.velocity = Vector2.ZERO
	g.S.flag_hp = g.combat.flag_max()
	if float(g.time) - t0 >= float(arg(2, "9")) and arg(5, "") != "" and not _look():
		return false
	if float(g.time) - t0 >= float(arg(2, "9")) or done > 0:
		RenderingServer.render_loop_enabled = true
		# catch a strike in the act
		if not g.bfields.strikes.is_empty() and done < 5:
			g.bfields.strikes[0].t = 0.05
		done += 1
		if done == 6:
			root.get_texture().get_image().save_png(arg(0, "/tmp/bf.png"))
			quit()
			return true
	return false

## Flies you beside a ship that shows arg 5. True once the camera is there.
func _look() -> bool:
	var g = game
	var s: Dictionary = g.combat.find(g.world(), on)
	if s.is_empty() or not _shows(s):
		on = -1
		for o in g.battle.ships(e):
			if _shows(o) and not o.has("duel"):
				on = int(o.id)
				since = float(g.time)
				print("%s: %s at %.1f s" % [arg(5, ""), o.cls, float(g.time) - t0])
				break
		return false
	g.S.player = (s.p as Vector2) + Vector2(-20, 70)
	return done > 0 or float(g.time) - since > (3.0 if arg(5, "") == "hide" else 1.0)

func _shows(s: Dictionary) -> bool:
	var g = game
	var m: Dictionary = g.bmoves.st.get(int(s.id), {})
	match arg(5, ""):
		"hot":
			return int(s.row) == 0 and g.gheat.venting(s)
		"big":
			return int(s.row) > 0 and g.gheat.venting(s)
		"hide":
			return float(m.get("hid", 0.0)) > float(g.time)
		"rock":
			return str(m.get("m", "")) == "break" and int(m.get("how", 0)) == 6
	return false
