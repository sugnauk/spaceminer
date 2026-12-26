extends SceneTree
## Dev tool: the settlement and convoy contracts (planets/field_jobs.gd),
## staged and saved as screenshots, several in one run. Run under xvfb-run:
##   godot --path godot --fixed-fps 20 -s res://tools/field_shot.gd -- out_dir spot [spot ...] [bench] [nohud] [seed N]
## Settlement:
##   chores    the settlers at work before the first wave   dog   barking at the road
##   square    landed, two minutes to go     carry     a turret in your arms
##   gate      a wave at the gate, turrets and the floodlight at work
##   drop      a dropship behind you         herd      the stampede
##   brute     the Vharr's last wave         mend      a settler out by a turret
##   evac      the shuttles, the village burning
## Convoy (corp in front for a company's: corp_stop):
##   ridge     up on the ledge as they come  narrows   the rocks, loosened
##   fall      on their way down             stop      the guards climbing out
##   ford      the charge goes off           take      crates, robots, the driver
##   cage      the lock cut                  burn      set alight
##   offer     the driver asks               wait      the escort, before it goes
##   deck      riding on one                 rocks     the escort under fire
## "bench" prints what a frame costs the game in each.
const HOLD := 46                   # frames a scene runs before its picture
const RIDE := ["wait", "deck", "rocks"]
const TOWN := ["chores", "dog", "square", "carry", "gate", "drop", "herd", "brute", "mend", "evac"]
var game: Node
var out := "/tmp"
var spots: Array = []
var bench := false
var nohud := false
var sd := 4242
var frame := 0
var at := -1
var since := 0
var leaving := false
var sc = null
var us := 0.0
var n := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	out = args[0]
	var i := 1
	while i < args.size():
		match args[i]:
			"bench":
				bench = true
			"nohud":
				nohud = true
			"seed":
				i += 1
				sd = int(args[i])
			_:
				spots.append(args[i])
		i += 1
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func _process(_dt: float) -> bool:
	var g = game
	if g.loading != null and is_instance_valid(g.loading):
		return false
	frame += 1
	RenderingServer.viewport_set_active(root.get_viewport_rid(), false)
	if frame < 10:
		return false
	if at < 0:
		return _next()
	if g.scenes.busy():
		return false
	if leaving:
		leaving = g.scenes.in_mode()
		if leaving:
			g.scenes.exit({})        # the game's own first scene can open late
		if not leaving:
			_enter()
		return false
	if g.sites.scene() == null:
		return false
	since += 1
	# only the last frames are drawn: software rendering is slow
	RenderingServer.viewport_set_active(root.get_viewport_rid(), since >= HOLD - 2)
	var spot: String = str(spots[at]).trim_prefix("corp_")
	if since == 1:
		sc = g.sites.scene()
		g.entrances.stop()
		sc.hud.visible = not nohud
		_set_up(spot, sc.street.job)
	sc.player.hp = 9999.0
	sc.player.since_hit = 9.0
	_hold(spot, sc.street.job)
	if bench and since > 12:
		us += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		n += 1
	if since < HOLD:
		return false
	if bench:
		print("%s: %.1f ms of game code a frame, %d quads, %d enemies" % [spots[at], us / n, sc.vox.drawn, sc.enemies.size()])
	root.get_texture().get_image().save_png("%s/%s.png" % [out, spots[at]])
	return _next()

func _next() -> bool:
	at += 1
	since = 0
	us = 0.0
	n = 0
	if at >= spots.size():
		OS.kill(OS.get_process_id())
		return true
	leaving = true
	if game.scenes.in_mode():
		game.scenes.exit({})
	return false

func _enter():
	var g = game
	g.ui.menu = false
	if g.ui.get("front") != null:
		g.ui.front.visible = false
	g.S = g.new_state(true)
	g.rebuild_all()
	var corp: bool = str(spots[at]).begins_with("corp_")
	var spot: String = str(spots[at]).trim_prefix("corp_")
	var m: Dictionary = {}
	for si in range(g.db.systems.size()):
		m = g.ground.field_offer(si, 1, "settle" if spot in TOWN else ("ride" if spot in RIDE else "convoy"), corp)
		if not m.is_empty():
			break
	m.merge({"tier": 2, "foe": "guard" if corp else ("husk" if spot in ["brute", "gate"] else "bandit"), "seed": sd}, true)
	for k in ["sv", "dil", "mtwist"]:
		m.erase(k)
	if spot == "evac":
		m.sv = "evac"
	if spot == "offer":
		g.dilemmas.auto = true
		m.dil = "medicine"
	g.S.current = int(m.wi)
	g.ground.st().active = m
	g.sites.enter(str(m.site_key), 0, {})

func _go(p: Vector2, look := Vector2.INF):
	sc.player.p = sc.clear_spot(p)
	sc.cam = sc.player.p
	if look != Vector2.INF:
		sc.aim = (look - sc.player.p).normalized()

func _put(j, what: String, p: Vector2, look: Vector2):
	_go(p, look)
	j.carry = what
	j._place()

func _defend(j, gate: String):
	var q: Vector2 = j.tn.gates[gate]
	var into: Vector2 = (j.tn.door - q).normalized()
	var side := into.orthogonal()
	for d in [["turret", 150.0, -70.0], ["turret", 170.0, 60.0], ["light", 120.0, 8.0], ["wall", 80.0, -46.0], ["wall", 84.0, 40.0]]:
		_put(j, d[0], q + into * d[1] + side * d[2], q - into * 200.0)

func _wave(j, gate: String, k: int):
	j.stage = "wave"
	j.wave = 1
	var pts: Array = j.tn.roads[gate]
	for i in range(k):
		var u := 1.0 - 0.12 * (i % 4)
		var e: Dictionary = sc.street.attacker(sc.clear_spot((pts[0] as Vector2).lerp(j.tn.gates[gate], u) + Vector2(-20.0 * (i % 3), 22.0 * (i % 5) - 44.0)), j.tn.door)
		e.hp = float(e.hp) * 6.0

func _convoy(j, at_: float):
	j.left = 0.0
	for i in range(3):
		j.cars[i].at = at_ - j.GAP * i
		j._put(j.cars[i])

func _set_up(spot: String, j):
	match spot:
		"chores":
			_go((j.tn.door as Vector2) + Vector2(30, 120), j.tn.door)
		"dog":
			j.left = j.Chores.DOG_T - 0.1
			j._folk(0.01)
			_go(((j.tn.door as Vector2).lerp(j.tn.gates[j.roads[1] if j.told != j.roads else j.roads[0]], 0.45)) + Vector2(30, 70), j.tn.door)
		"square":
			_go(j.tn.cart + Vector2(30, 60), j.tn.door)
		"carry":
			var gt: Vector2 = j.tn.gates.w
			_go(gt.lerp(j.tn.door, 0.3), gt)
			j.carry = "turret"
		"gate", "brute":
			_defend(j, "w")
			_go((j.tn.gates.w as Vector2).lerp(j.tn.door, 0.22), j.tn.gates.w)
			_wave(j, "w", 6)
			if spot == "brute":
				j._big(sc.street.attacker(j.tn.gates.w + Vector2(-30, 0), j.tn.door), "brute")
		"drop":
			_defend(j, "w")
			_go(j.tn.drop + Vector2(-150, 60), j.tn.drop)
			j.stage = "wave"
			j.wave = 1
			sc.Dropships.call_in(sc, "bandit", 4, j.tn.drop, "", func(e): sc.street.march(e, j.tn.door))
			sc.ships[0].t = 2.4
		"herd":
			j.roads = ["w", "e"]
			_defend(j, "w")
			j.heavy = "herd"
			j.stage = "wave"
			j.wave = j.waves
			j._heavy(3)
			for b in j.herd:
				b.wait = 0.1
				b.p = (j.tn.gates.w as Vector2) + Vector2(-60.0 - 24.0 * (j.herd.find(b) / 3), 22.0 * (j.herd.find(b) % 3) - 22.0)
			_go((j.tn.gates.w as Vector2) + Vector2(160, 90), j.tn.gates.w)
		"mend":
			_defend(j, "w")
			_wave(j, "w", 3)
			var a: Dictionary = j.folk[0]
			sc.street.hurt_thing(j.turrets[0], 9999.0, Vector2.ZERO)
			a.st = "mend"
			a.t = 9.0
			a.fix = j.turrets[0]
			a.p = (j.turrets[0].p as Vector2) + Vector2(0, 17)
			_go(a.p + Vector2(50, 20), j.tn.gates.w)
		"evac":
			_go(j.ships[0].p + Vector2(-60, 110), j.ships[1].p)
			j.left = 0.0
			j.ships[0].st = "load"
			j.ships[0].k = 0.7
			j.ships[1].st = "down"
			j.ships[1].t = 3.0
		"ridge":
			_go(j.gg.ridge.spot + Vector2(0, 26), j.gg.ridge.road)
			_convoy(j, j.ridge_at - 40.0)
		"narrows", "fall":
			j.rocks.st = "loose"
			_go(j.rocks.p + Vector2(-20, -34), j.rocks.to)
			_convoy(j, j.rocks.at - (95.0 if spot == "narrows" else 70.0))
		"stop", "take", "cage", "burn", "offer":
			j.rocks.st = "down"
			_go(j.rocks.to + Vector2(-150, 100), j.rocks.to)
			_convoy(j, j.rocks.at - 140.0)
			sc.street.job.aid = 99.0
			if spot != "stop":
				for c in j.cars:
					c.out = true
				j.stage = "fight"
				j.since = 9.0
				j.cars[0].gun = 0.0
				j.cars[2].tried = true
		"ford":
			j.charge = "buried"
			_convoy(j, j.ford_at - 100.0)
			_go(j.gg.ford.road + Vector2(-60, 120), j.gg.ford.road)
		"wait":
			_go(j.on(j.cars[0], Vector2(10, 60)), j.cars[1].p)
		"deck", "rocks":
			_convoy(j, j.rocks.at - (560.0 if spot == "deck" else 235.0))
			j.stage = "go"
			j.stops[0].st = "done"
			if spot == "deck":
				_go(j.cars[1].p)
				j._climb(j.cars[1])
			else:
				_go(j.on(j.cars[0], Vector2(20, 66)), j.rocks.to)

func _hold(spot: String, j):
	match spot:
		"gate", "brute", "drop", "stop", "rocks", "mend":
			var e = null
			for x in sc.enemies:
				if not x.dead and (e == null or x.p.distance_to(sc.player.p) < e.p.distance_to(sc.player.p)):
					e = x
			if e != null:
				sc.aim = (e.p - sc.player.p).normalized()
			if spot == "rocks" and since == 30:
				j.rocks.t = 0.5
		"fall":
			if since == HOLD - 10:
				j._let_go()
		"take":
			if since == 12:
				j._unload()
				for i in range(j.bots.size()):
					j.bots[i].p = (j.crates[i].p as Vector2) + Vector2(60 + 12 * i, 50)
			sc.cam = j.cars[1].p + Vector2(0, 40)
			if since == 12:
				_go(j.cars[1].p + Vector2(-100, 70), j.cars[1].p)
		"cage":
			if since == 24:
				_go(j.on(j.cars[2], Vector2(-60, 66)), j.cars[2].p)
				j._open()
		"burn":
			if since == 6:
				_go(j.on(j.cars[1], Vector2(20, 100)), j.cars[1].p)
				j._burn(j.cars[1])
				j._burn(j.cars[0])
		"offer":
			if not j.driver.is_empty() and not j.has_meta("went"):
				j.set_meta("went", true)
				_go(j.driver.p + Vector2(-46, 26), j.driver.p)
