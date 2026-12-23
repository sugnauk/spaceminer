extends SceneTree
## Dev tool: stills of "The hill gets up" (planets/giants/hill_walk.gd).
## Run under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/walk_shot.gd -- out_dir <what,what...> [px wide]
## what: land, door, village (from further back), rise (it gets up), roam,
## listen (it lies by the horn), rope (they climb down), fence, balk, long (the
## long horn), home (it turns round), asleep, hunters, fight (the houses come
## off). A picture each: <what>.png. One a run is safest

var game: Node
var out := "/tmp/walk"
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
	print("walk_shot ", todo)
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
	var wi: int = g.sites.planet_of(g.sites.site("barrow_hill"))
	g.ground.st().active = g.story.land_contract({"id": 900, "planet": wi, "cname": "Higher Ground 3/3: The hill gets up"}, g.story.steps("higher_ground")[2])
	g.S.current = wi
	g.sites.enter("barrow_hill", 0, {})

func setup():
	room = game.sites.scene()
	room.pfly = null
	room._dev_storm = 0.0
	h = room.giant
	w = h.beast
	if not what in ["land", "door", "village"]:
		for i in range(3):
			h._knock(i)
		for a in h.folk:
			if a.st == "run":
				a.p = a.path.back()
				a.st = "wait"
	if what in ["roam", "listen", "rope", "balk", "home", "asleep", "fight"]:
		h.terms.stage = "up"
		h.to("walk")
		w.lift = w.Body.STAND
		w.bed = {"p": w.p, "yaw": w.yaw}
		w._roam()
	if what in ["balk", "home", "asleep", "fight"]:
		for a in h.folk:
			if a.st == "ride":
				a.p = h._wait_p(int(a.i))
				a.z = 0.0
				a.st = "wait"
		h.freed = true
	match what:
		"land":
			room.player.p = room.ramp_p + Vector2(0, 10)
		"door":
			room.player.p = h.homes[1].door + Vector2(6, 8)
		"village":
			room.player.p = h._spot(0.56, 0.78)
		"rise", "roam":
			room.player.p = w.p + Vector2(20, 290)
		"listen", "rope":
			var q: Vector2 = h.horns[1]
			w.p = q + Vector2(330, -120)
			room.player.p = q + Vector2(10, 26)
			w.hear(q)
		"fence":
			room.player.p = h.switch + Vector2(20, 30)
		"balk":
			w.p = Vector2(h.fence_x + 240, h._spot(0, 0.5).y)
			w.yaw = PI
			room.player.p = w.p + Vector2(60, 200)
			w.hear(h.long_horn, true)
		"long":
			room.player.p = h.long_horn + Vector2(30, 40)
		"home", "asleep":
			h.fence_on = false
			w.p = h.trail_bed() + Vector2(70, -10)
			w.yaw = PI
			room.player.p = h.trail_bed() + Vector2(60, 290)
			w.hear(h.long_horn, true)
		"hunters":
			room.player.p = h.baits[0].p
		"fight":
			w.p = h.hunters + Vector2(-430, 120)
			room.player.p = h.hunters + Vector2(-190, 250)
			h._baited({"key": "hunters", "p": h.hunters})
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
			Engine.time_scale = 0.0
			lit = 1                                        # the next frames are drawn, the last is kept
		elif lit > 0:
			lit += 1
		if lit > 30:      # the ground loads one piece a frame
			lit = 0
			Engine.time_scale = 1.0
			root.get_texture().get_image().save_png("%s/%s.png" % [out, what])
			print(what, " at frame ", frame - 1006, " hill ", w.st, " phase ", h.phase)
			what = ""
			room = null
			at += 1
			frame = 41
	return false

func ready() -> bool:
	var n := frame - 1006
	match what:
		"rise":
			return w.st == "stir" and w.t > 5.2
		"listen":
			return w.st == "listen" and w.t > 4.0
		"rope":
			if w.low() and not h.climbing and not h.freed:
				room.player.p = w.rope_p()
				h._rope()
			return h.climbing and h.folk.any(func(a): return a.st == "climb" and float(a.t) > 0.6)
		"balk":
			return w.st == "balk" and w.t > 0.7
		"home":
			return w.st == "settle" and w.t > 5.4
		"asleep":
			return h.phase == "over" and h.t > 2.0
		"fight":
			return not w.loose.is_empty() and float(w.loose[0].t) > 0.4
	return n > 150
