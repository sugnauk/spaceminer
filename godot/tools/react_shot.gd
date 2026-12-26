extends SceneTree
## Dev tool: other ships reacting to you (flight/reactions.gd) in pictures.
##   xvfb-run -s "-screen 0 1600x900x24" godot --path godot -s res://tools/react_shot.gd -- out_dir stage ...
## way: a hauler going round you. greet: a courier blinking its lights. beside: a
## friend off your wing. flee: traders running from a fight. patrol, friend:
## somebody fighting on your side. holdup: a bandit after a trader, real: the same
## once you are there. chase: a patrol after a smuggler.

var game: Node
var frame := 0
var out := ""
var stops: Array = []
var at := -1
var wi := 0
var keep: Array = []            # pirates that go on shooting
var until := 0.0                # seconds of the scene before the picture
var ran := 0.0               # of the game's own clock, which is slower than ours here
var began := 0.0

func _initialize():
	var a := OS.get_cmdline_user_args()
	out = a[0]
	stops = a.slice(1)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(320, 180)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	frame += 1
	var g = game
	if frame == 20:
		if g.ui.get("front") != null:
			g.ui.front.visible = false
		g.ui.menu = false
	if frame < 40:
		return false
	if at >= 0:
		g.S.fuel = g.fuel.cap()
		g.S.flag_hp = g.combat.flag_max()
		g.goals.cards.clear()
		g.damage.spread.reset()
		for s in keep:
			s.calm = 0.0
			s.hp = maxf(float(s.hp), g.combat.hp_cap(s) * 0.5)
		ran = float(g.time) - began
		if root.size.x < 1600 and ran > until - 0.4:
			root.size = Vector2i(1600, 900)
		if ran < until or root.size.x < 1600:
			return false
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("%s/%s.png" % [out, stops[at]])
		print("shot ", stops[at], " ", ran, " ", g.traffic.reactions.shots, " ", g.traffic.reactions.chase_t, " ", g.traffic.agents.map(func(a): return [a.role, a.leg.get("mode", a.leg.k), g.traffic.where(a)[0]]))
	at += 1
	if at >= stops.size():
		OS.kill(OS.get_process_id())
		return true
	root.size = Vector2i(320, 180)
	_go(str(stops[at]))
	began = float(g.time)
	ran = 0.0
	return false

func _ship(role: String, p: Vector2, dir: Vector2, model := "") -> Dictionary:
	var tf = game.traffic
	var a: Dictionary = tf.make(role, tf.st_by_wi[wi])
	if model != "":
		a.model = model
		a.sc = tf.scale_of(model)
	p += game.S.player
	a.leg = {"k": "free", "wi": wi, "p": p, "a": dir.angle(), "v": 0.0, "mode": "", "t": 0.0, "dur": 1.0}
	a.plan = [{"k": "fly", "wi": wi, "pts": [p, p + dir.normalized() * 9000.0], "spd": tf.CRUISE, "flash_out": true}, {"k": "jump", "from": wi, "to": wi, "dur": 400.0}]
	tf.next_leg(a)
	tf.load_cargo(a, "contraband" if role == "bandit" else "goods")
	a.task = "Hauling goods" if role == "hauler" else "On its way"
	return a

func _pirates():
	for p in [Vector2(170, -60), Vector2(60, 180)]:
		var s: Dictionary = game.combat.spawn_pirate(wi, "fighter", game.S.player + p)
		s.aggro = true
		game.combat.toughen(s, 1)
		s.sh = 0.0
		s.calm = 0.0
		keep.append(s)

func _captain(p: Vector2, dir: Vector2) -> Dictionary:
	var i := 5
	game.captains.rec(i).feel = 3
	var a := _ship("hauler", p, dir, game.captains.model(i))
	a["captain"] = i
	a["serial"] = 1
	a.call = game.captains.who(i).ship
	a["tag"] = "Captain %s" % game.captains.who(i).name
	return a

func _go(what: String):
	var g = game
	g.S = g.new_state(true)
	g.S.play_time = 5000.0
	g.rebuild_all()
	keep.clear()
	g.comms.clear()
	wi = g.db.capital_planet(1)
	if g.exchange.node != null:
		g.exchange._unmount()
	g.S.current = wi
	g.S.player = g.traffic.station_c(wi) + Vector2(-2600, 2900)
	g.S.velocity = Vector2.ZERO
	g.S.facing = 0.2
	g.rocks.ensure(wi)
	g.S.worlds[wi]["warships"] = []
	g.traffic.build()
	for a in g.traffic.agents.duplicate():
		g.traffic.agents.erase(a)
		g.traffic.by_id.erase(int(a.id))
	g.traffic.reactions.chase_t = 999.0
	g.traffic.reactions.hold_t = 999.0
	g.ui.visible = false
	match what:
		"way":
			_ship("hauler", Vector2(-1500, 20), Vector2.RIGHT, "vx_ship_packhorse")
			until = 2.95
		"greet":
			_ship("courier", Vector2(-700, -150), Vector2.RIGHT, "vx_ship_nomad")
			until = 1.0
		"beside":
			_captain(Vector2(-300, -200), Vector2.RIGHT)
			g.S.velocity = Vector2(90, 20)
			until = 5.0
		"flee":
			_ship("hauler", Vector2(-330, -190), Vector2(1, 0.2), "vx_ship_mule")
			_ship("courier", Vector2(330, 230), Vector2(1, 0.3), "vx_ship_swift")
			_pirates()
			until = 0.75
		"patrol":
			_ship("police", Vector2(500, -700), Vector2(0, 1))
			_pirates()
			until = 3.6
		"friend":
			_captain(Vector2(-600, 500), Vector2(1, 0))
			_pirates()
			until = 4.5
		"holdup", "real":
			var a := _ship("hauler", Vector2(1250 if what == "holdup" else 1250, -100), Vector2.LEFT, "vx_ship_packhorse")
			var b := _ship("bandit", Vector2(1700, 60), Vector2.LEFT)
			g.traffic.reactions.start_holdup(a, b)
			g.S.player += Vector2(0, 1050) if what == "holdup" else Vector2(700, 100)
			until = 2.0 if what == "holdup" else 3.0
		"chase":
			g.traffic.reactions.chase_t = 0.0
			_ship("bandit", Vector2(-700, -150), Vector2.RIGHT)
			_ship("police", Vector2(-1300, 40), Vector2.RIGHT)
			until = 1.7
