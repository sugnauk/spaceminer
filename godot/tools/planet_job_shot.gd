extends SceneTree
## Dev tool (missions play item 7): lands on a planet surface job and saves
## a screenshot. Run under xvfb-run:
##   godot --path godot -s res://tools/planet_job_shot.gd -- out.png <job type> <spot> [night 0|1] [site kind]
## job type: clear, bounty, rescue, salvage, or a hunt: hunt-alpha,
## hunt-cull, hunt-hides (a sixth argument picks the biome). spot:
##   prey      the quarry a little way off, waiting
##   leap      a hunter crouched at you, one in the air, one dead
##   skin      at a dead one, the prompt up
##   loot      its loot screen
##   site      you beside your ship as you land
##   flare     a flare of yours burning ahead, guards in its light
##   theirs    a red flare of theirs over you
##   drop      a dropship coming down (the reinforce twist)
##   landed    the dropship down and its squad coming off
##   retreat   the bounty done, their dropship between you and your ship
##   spool     at the ramp, engines spooling, the squad coming at you
## God mode is on so nobody knocks you out before the shot.
var game: Node
var frame := 0
var out := "/tmp/planet_job.png"
var kind := "clear"
var biome := ""
var spot := "site"
var night := true
var site_kind := ""
var sc = null
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 3:
		out = args[0]
		kind = args[1]
		spot = args[2]
	if args.size() >= 4:
		night = args[3] != "0"
	if args.size() >= 5:
		site_kind = args[4] if args[4] != "-" else ""
	if args.size() >= 6:
		biome = args[5]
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
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		g.S.current = g.db.capital_planet(1)
		var m: Dictionary = {}
		for si in range(g.db.systems.size()):
			for wi in range(int(g.db.systems[si].first), int(g.db.systems[si].first) + int(g.db.systems[si].count)):
				g.S.current = wi
				for i in range(40):
					var o: Dictionary = g.ground.surface_offer()
					if not o.is_empty() and _is_kind(g, o) and (site_kind == "" or str(g.sites.site(str(o.site_key)).kind) == site_kind):
						m = o
						break
				if not m.is_empty():
					break
			if not m.is_empty():
				break
		m.tier = 3
		m.night = night
		m.erase("mtwist")
		if spot in ["drop", "landed"]:
			m.mtwist = "reinforce"
		g.S.current = int(m.wi)
		g.ground.st().active = m
		g.sites.enter(str(m.site_key), 0, {})
		sc = g.sites.scene()
		print("site ", m.site_key, " ", g.sites.site(str(m.site_key)).kind)
	if frame == 90:
		sc = g.sites.scene()      # the scene the landing mounted
		if sc != null:
			_set_up()
	if frame > 90 and frame < 200 and sc != null:
		_hold()
	if frame == 199 and sc != null:
		print("flares ", sc.night.get("list", []).size(), " player ", sc.player.p, " ", sc.night.get("list", []))
	if frame == 200:
		root.get_texture().get_image().save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false

func _is_kind(g, o: Dictionary) -> bool:
	if kind.begins_with("hunt-"):
		return str(o.type) == "hunt" and str(o.hunt.mode) == kind.substr(5) and (biome == "" or load("res://src/planets/biomes.gd").key_of(g.sites.site(str(o.site_key))) == biome)
	return str(o.type) == kind

## Your quarry (hunting.gd) gathered in front of you.
func _prey():
	var h = sc.fauna.hunt
	var q: Array = h.quarry()
	if str(h.terms.mode) == "alpha":
		q += sc.fauna.beasts.filter(func(a): return a.has("hp") and a.kind == h.terms.kind and not a.alpha)
	var c: Vector2 = sc.clear_spot(sc.map.focus + Vector2(0, 280))
	sc.player.p = c
	sc.aim = Vector2(1, -0.25).normalized()
	for i in range(mini(q.size(), 4)):
		var a: Dictionary = q[i]
		a.p = sc.clear_spot(c + [Vector2(120, -10), Vector2(80, -75), Vector2(95, 62), Vector2(190, -80)][i])
		a.face = (c - a.p).angle()
		a.wait = 99.0
		a.merge({"st": "calm", "head": i == 2, "last": a.nm}, true)
	if spot in ["leap", "skin", "loot"]:
		q[0].merge({"st": "leap", "z": 7.0, "going": true, "walk": 1.0, "hp": q[0].max * 0.6}, true)
		if q.size() > 1:
			q[1].merge({"st": "wind", "head": true}, true)
		for a in (q.slice(2, 4) if spot == "leap" else [q[0]]):
			h.shot({"p": a.p - Vector2(30, 0), "v": Vector2(900, 0), "dmg": 9999.0, "life": 1.0, "from": c}, a.p + Vector2(10, 0))
		if spot != "leap":
			sc.player.p = sc.drops[-1].p + Vector2(-16, 14)
			sc.aim = Vector2(1, -0.7).normalized()
			sc.cam = sc.player.p
	sc.calm = true

func _set_up():
	sc._dev_storm = 0.0           # clear weather for the shot
	sc.player.p = sc.ramp_p + Vector2(0, -40)
	sc.aim = Vector2(1, -0.4).normalized()
	match spot:
		"prey", "leap", "skin", "loot":
			_prey()
		"flare":
			var p: Vector2 = sc.clear_spot(sc.map.focus + Vector2(0, 200))
			sc.player.p = p
			sc.aim = Vector2(1, -0.3).normalized()
			var fp: Vector2 = sc.clear_spot(p + Vector2(170, -40))
			sc.NightOps._add(sc, p, fp, true)
			sc.night.list[0].t = sc.NightOps.FLY_T + 1.0
			var k := 0
			for e in sc.enemies:
				if not e.dead and k < 3:
					e.p = sc.clear_spot(fp + Vector2(-50.0 - 35.0 * k, 20.0 - 30.0 * k))
					e.face = PI
					k += 1
			sc.calm = true
		"theirs":
			var p2: Vector2 = sc.clear_spot(sc.map.focus + Vector2(0, 260))
			sc.player.p = p2
			sc.NightOps._add(sc, p2 + Vector2(300, 0), p2 + Vector2(30, 10), false)
			sc.night.list[0].t = sc.NightOps.FLY_T + 1.0
			sc.calm = true
		"drop", "landed":
			sc.t = float(sc.twist.get("at", 0.0)) + 0.1
			sc.calm = true
		"retreat", "spool":
			for e in sc.enemies:
				if e.boss:
					sc.hurt_enemy(e, 99999.0, e.p)
			sc.player.p = sc.clear_spot(sc.map.focus)
	sc.cam = sc.player.p

func _hold():
	sc.player.hp = 9999.0
	if spot in ["retreat", "spool"] and float(sc.xfil.get("qrf_t", -1.0)) > 0.05:
		sc.xfil.qrf_t = 0.05          # their dropship now, not in 3.5 s
	if spot == "loot" and frame == 130:
		sc.open_drop(sc.drops[-1])
	match spot:
		"drop":
			for d in sc.ships:
				if str(d.state) == "down":
					d.t = maxf(float(d.t), 1.6)
					sc.player.p = sc.clear_spot(d.p + Vector2(-50, 110))
					sc.aim = (d.p - sc.player.p).normalized()
		"landed":
			for d in sc.ships:
				if str(d.state) == "down" and frame > 110:
					d.t = 0.0
				if str(d.state) == "sit":
					d.t = maxf(float(d.t), 2.0)
					if frame < 150:
						sc.player.p = sc.clear_spot(d.p + Vector2(-30, 190))
						sc.aim = (d.p - sc.player.p).normalized()
		"retreat":
			for d in sc.ships:
				if str(d.state) == "down":
					d.t = maxf(float(d.t), 1.5)
					sc.player.p = sc.clear_spot(d.p + Vector2(40, -130))
					sc.aim = (d.p - sc.player.p).normalized()
		"spool":
			if frame == 120:
				for d in sc.ships:
					d.t = 0.0
			if frame == 140:
				sc.calm = true
				sc.player.p = sc.ramp_p
				for e in sc.xfil.squad:
					e.p = sc.clear_spot(sc.ramp_p + Vector2(220, -60))
				sc.near = {"kind": "sf_ship", "at": sc.ramp_p}
				sc.interact()
			if frame > 140:
				sc.player.p = sc.ramp_p
				sc.xfil.spool = maxf(float(sc.xfil.spool), 2.4)
