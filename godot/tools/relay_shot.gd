extends SceneTree
## Dev tool: stills of "The desert that sings" (planets/giants/relay_hunt.gd).
## Run under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/relay_shot.gd -- out_dir <what,what...> [px wide]
## what: land, patrol, relay, cut (just pulled), wake (it comes up at the relay),
## throat (standing by one), throw (the shard lies there), take (it takes the
## throat), three (all down, it has the shard), map. A picture each: <what>.png

var game: Node
var out := "/tmp/relay"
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
	print("relay_shot ", todo)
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
	var wi: int = g.sites.planet_of(g.sites.site("singing_relay"))
	g.ground.st().active = g.story.land_contract({"id": 900, "planet": wi, "cname": "The Hunt 4/6: The desert that sings"}, g.story.steps("the_hunt")[3])
	g.S.current = wi
	g.sites.enter("singing_relay", 0, {})

func setup():
	room = game.sites.scene()
	room.pfly = null
	room._dev_storm = 0.0
	h = room.giant
	w = h.beast
	var x: Dictionary = h.throats[0]
	match what:
		"patrol":
			room.player.p = h._spot(0.5, 1.12)
		"relay":
			h.fed = true
			room.player.p = h.cradle + Vector2(16, 26)
			room.enemies = room.enemies.filter(func(e): return e.p.distance_to(h.relay) > 200.0)
		"cut", "wake":
			h.fed = true
			room.player.p = h.breaker + Vector2(4, 26) if what == "cut" else h.relay + Vector2(-150, 60)
			h._baited({"key": "cut", "p": h.breaker})
			if what == "wake":
				w.p = h.bait_at + Vector2(200, 0)
		"throat", "throw", "take", "three":
			h.fed = true
			h._take()
			room.player.p = x.p + Vector2(200, 92)
			room.aim = (x.p - room.player.p).normalized()
			if what != "throat":
				h._throw()
				h.shard.p = x.p + Vector2(42, 30)
				w.p = x.p + Vector2(260, -40)
				w.cd = 0.0
				room.enemies = room.enemies.filter(func(e): return e.p.distance_to(x.p) < 180.0)
				for i in range(room.enemies.size()):
					room.enemies[i].p = x.p + Vector2.from_angle(i * 1.5 + 0.4) * Vector2(105, 74)
			if what == "three":
				h._break_throat(1)
				h._break_throat(2)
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
		if lit > (160 if what == "cut" else 24):      # the ground loads one piece a frame
			lit = 0
			root.get_texture().get_image().save_png("%s/%s.png" % [out, what])
			print(what, " at frame ", frame - 1006, " worm ", w.st, " phase ", h.phase)
			what = ""
			room = null
			at += 1
			frame = 41
	return false

func ready() -> bool:
	var n := frame - 1006
	match what:
		"patrol":
			return w.st == "path" and w.s > 860.0
		"wake":
			return w.st == "path" and w.s > 930.0
		"cut":
			return n > 60
		"throw":
			return w.st == "heave" and w.t > -0.35
		"take":
			return w.st == "path" and w.s > 900.0
		"three":
			return h.phase == "over" and w.st == "path" and w.s > 930.0 and h.shard.is_empty()
	return n > 150
