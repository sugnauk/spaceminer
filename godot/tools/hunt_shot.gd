extends SceneTree
## Dev tool: stills of the big hunt (careers/big_hunts.gd). Run under xvfb-run:
##   godot --path godot --fixed-fps 60 -s res://tools/hunt_shot.gd -- out_dir <what,what...> [px wide] [kind]
## what: camp (Hedda, her fire and her bait), wild (a giant nobody sent you
## to, going about its business), card (her hunt in the Contracts app).
## kind: worm, hill, kraken, ray, stilt, crab, for camp and wild. The trophy wall with
## Elite heads: base_shot.gd armoury_full. A picture each: <what>_<kind>.png

const Giants := preload("res://src/planets/giants/giants.gd")

var game: Node
var out := "/tmp/hunt"
var todo: Array = []
var kind := "worm"
var frame := 0
var at := 0
var what := ""
var room
var lit := 0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	todo = Array(a[1].split(","))
	var px := int(a[2]) if a.size() > 2 else 1600
	if a.size() > 3:
		kind = a[3]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(px, px * 9 / 16)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func fresh():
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
	g.S.stats["alphas"] = Giants.NEED
	g.bhunts.st().met = true
	g.S.hull_owned.append(range(g.db.data.HULLS.size()).filter(func(i): return g.pay.hull_rank(i) >= 4)[0])
	g.bhunts.auto = false

func begin():
	fresh()
	var g = game
	match what:
		"camp", "wild":
			var s: Dictionary = g.sites.all().filter(func(q): return bool(q.get("wild", false)) and not q.get("story", false) and Giants.Biomes.key_of(q) in Giants.KINDS[kind].biomes)[0]
			if what == "wild":
				g.bhunts.put_stray(s, kind)
			else:
				g.ground.st().active = g.giants.make(kind, g.db.system_of(g.sites.planet_of(s)), s)
				g.loadout.pack_add("meat", 4)
			g.S.current = g.sites.planet_of(s)
			g.sites.enter(str(s.key), 0, {})
		"card":
			for k in ["worm", "hill"]:
				g.bhunts.learn(k)
				g.giants.st().kills[k] = 1
				g.giants.st().heads.append({"kind": k, "name": "Old", "t": 0.0, "tier": 4 if k == "worm" else 3, "wi": 0})
			for i in range(200):
				if g.bhunts.open().is_empty() or g.bhunts.knows(str(g.bhunts.open().hunt.kind)):
					g.bhunts.st().open = {}
					g.bhunts.ring()
			g.contracts_app.sel = "hunt:" + str(g.bhunts.open().id)
			g.ui.open("contracts")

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
		begin()
		frame = 1000
		return false
	var n := frame - 1000
	if n == 6 and what in ["camp", "wild"]:
		room = game.sites.scene()
		if room == null:
			frame = 1005
			return false
		room.pfly = null
		room._dev_storm = 0.0
		room.player.p = room.giant.host + Vector2(24, 40) if what == "camp" else room.giant.camp
		room.cam = room.player.p
	if what == "wild" and n > 6 and lit == 0:
		var q: Vector2 = room.giant.loose.at()
		room.player.p = room.giant.inside(q + (Vector2(-30, 40) if kind == "ray" else Vector2(-70, 110)), 40.0)
		room.cam = room.player.p
	if lit == 0 and (n > 150 and (what != "wild" or room.giant.loose.shown()) or n > 3000):
		lit = 1
	elif lit > 0:
		lit += 1
	if lit > 26:
		lit = 0
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, what, kind])
		print(what, " done at frame ", n)
		what = ""
		room = null
		at += 1
		frame = 41
	return false
