extends SceneTree
## Dev tool: stills of "What the shaft woke" (planets/giants/lake_hunt.gd).
## Run under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/lake_shot.gd -- out_dir <what,what...> [px wide]
## what: land, white (the White Ravager jumps clear), run (and runs), clock,
## charge, knock (an arm rears beside it), slam (and lies across it), fire (they
## have all just gone off), wake (it comes up), quiet (it looks at you), back
## (the White Ravager on the shore), den, map. A picture each: <what>.png. One a run is safest:
## a scene that has moved on does not always let go of the next

var game: Node
var out := "/tmp/lake"
var todo: Array = []
var px := 1600
var frame := 0
var at := 0
var what := ""
var waited := 0
var lit := 0
var room
var h
var w

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	todo = Array(a[1].split(","))
	print("lake_shot ", todo)
	if a.size() > 2:
		px = int(a[2])
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(px, px * 9 / 16)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func board():
	var g = game
	if g.ui.get("front") != null and g.ui.front != null:
		g.ui.front.visible = false
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.ui.menu = false
	g.S = g.new_state(true)
	g.rebuild_all()
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	for sl in ["torso", "legs", "helmet"]:
		g.personal.look()[sl] = "marine"
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	var wi: int = g.sites.planet_of(g.sites.site("stillwater"))
	g.ground.st().active = g.story.land_contract({"id": 900, "planet": wi, "cname": "The White Ravager 3/4: What the shaft woke"}, g.story.steps("white_ravager")[2])
	g.S.current = wi
	g.sites.enter("stillwater", 0, {})

func setup():
	room = game.sites.scene()
	room.pfly = null
	room._dev_storm = 0.0
	h = room.giant
	w = h.beast
	var x: Dictionary = h.charges[1]
	h.shown = not what in ["land", "white", "run"]
	h.told["clock"] = true
	h.beat = 0.0
	match what:
		"white", "run":
			room.player.p = h._spot(0.5, 0.9)
		"clock":
			room.player.p = h.clock + Vector2(38, 30)
		"charge":
			room.player.p = x.p + Vector2(-34, 30)
			w.p = x.p + Vector2(230, 120)
		"knock", "slam":
			room.player.p = x.p + Vector2(-60, 74)
			h.beat = h.KNOCK - 0.5
			w.p = x.p + Vector2(230, 60)
		"fire", "wake":
			room.player.p = h.clock + Vector2(0, 30) if what == "wake" else x.p + Vector2(40, 170)
			h._baited({"key": "clock", "p": h.clock})
		"quiet", "back":
			for i in range(3):
				h._pull(i)
			room.player.p = x.p + Vector2(10, 40)
			w.p = x.p + Vector2(200, 160)
		"den":
			room.player.p = h.den + Vector2(30, 90)
		"map":
			room.zoom = 0.62
	room.cam = room.player.p

func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = lit > 0
	if frame < 40:
		return false
	if what == "":
		if at >= todo.size():
			quit(0)
			return true
		what = str(todo[at])
		board()
		frame = 1000
		return false
	if frame < 1006:
		return false
	if frame == 1006:
		if game.sites.scene() == null:
			frame = 1005
			waited += 1
			if waited % 60 == 0:
				print("waiting ", waited)
			if waited > 900:
				quit(1)
			return false
		setup()
	if room != null and frame > 1006:
		room.warn_t = 0.0
		if lit == 0 and (ready() or frame > 1006 + 1500):
			lit = 1                                        # the next frames are drawn, the last is kept
		elif lit > 0:
			lit += 1
		if lit > (4 if what in ["fire", "white", "slam"] else 24):      # the ground loads one piece a frame
			lit = 0
			root.get_texture().get_image().save_png("%s/%s.png" % [out, what])
			print(what, " at frame ", frame - 1006, " kraken ", w.st, " phase ", h.phase)
			what = ""
			room = null
			at += 1
			frame = 41
	return false

func ready() -> bool:
	var n := frame - 1006
	match what:
		"white":
			return h.show > 0.0 and float(h.white.get("hop", -1.0)) > 0.35
		"run":
			return h.white.has("ran") and float(h.white.hop) < 0.0
		"knock":
			return w.arms.any(func(a): return a.st == "rear" and a.t > -0.6)
		"slam":
			return w.arms.any(func(a): return a.st == "stuck" and a.t > 0.25)
		"fire":
			return n > 14
		"wake":
			return w.shown and w.gape > 0.7
		"quiet":
			return h.t > 4.4
		"back":
			return not h.white.is_empty() and float(h.white.t) > 3.6
	return n > 150
