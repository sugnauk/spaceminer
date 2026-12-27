extends SceneTree
## Dev tool: boards an on-foot contract site and saves a screenshot. Run
## under xvfb-run:
##   godot --path godot -s res://tools/site_shot.gd -- out.png <job type> <seed> <map|room index> [zoom] [tier]
## job type picks the theme (clear: derelict, raid: bunker, vault: facility,
## defend: outpost, bounty: cave); map is the whole site zoomed out (layout
## review; zoom 0.32 by default, smaller shows more). A deserted station
## (clear) also takes breaker, power (the breaker thrown), seal, turret. A
## facility (vault, core, assassin) takes camera (in a camera's view),
## terminal (hacking the access terminal), lock (the keycard doors), alarm
## (the alarm up, red light), card (the officer's dropped keycard). A
## bunker (raid, strike) takes nest (down the trench a gun nest covers),
## breach (a charge burning on the command bunker's door), blown (just
## after the breach, everyone inside stunned), relay, locker. A deserted
## station or a cave (clear, bounty) takes den (an animal den, site_beasts.gd;
## a seventh argument picks the animal, DEN_AT the frame it notices you).
## SITE_PLACE=works (work_plans.gd) in the environment asks for one drawn place,
## SITE_AT="x,y" stands you on that tile, SITE_ROOM=office in the first room of
## that kind (tram: the one with the ore carts).
const DEN_AT := 262
var game: Node
var frame := 0
var out := "/tmp/site.png"
var kind := "clear"
var seed_n := 4242
var spot := "map"
var zoom := 0.32
var tier := 3
var hushed := false
func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() >= 4:
		out = args[0]
		kind = args[1]
		seed_n = int(args[2])
		spot = args[3]
	if args.size() >= 5:
		zoom = float(args[4])
	if args.size() >= 6:
		tier = int(args[5])
	root.size = Vector2i(1600, 900)
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)
func _process(_dt: float) -> bool:
	frame += 1
	RenderingServer.render_loop_enabled = frame > 280      # nothing drawn while it waits: needs --fixed-fps 60
	var g = game
	if frame == 40:
		if g.ui.get("front") != null and g.ui.front != null:
			g.ui.front.visible = false
		g.ui.menu = false
		g.S = g.new_state(true)
		g.rebuild_all()
		# god mode (not saved) so the site's guards can't knock you out
		# before the shot
		g.settings[g.devmode.KEY] = true
		g.settings[g.devmode.GOD] = true
		var gr = g.ground
		var m: Dictionary = gr.make_offer(false)
		m.type = kind
		m.foe = "guard"
		m.tier = tier
		m.seed = seed_n
		m.wi = int(g.S.current)
		if spot == "den":
			m.foe = "bandit"
			m.wild = 2
			m.wild_kind = OS.get_cmdline_user_args()[6] if OS.get_cmdline_user_args().size() > 6 else "stalker"
			for k in ["run", "named", "mtwist"]:
				m.erase(k)
		if kind == "beam":
			# field engineering: seed is the chamber index (puzzles/beam_chambers.gd)
			m = gr.make_offer(false, "beam")
			m.chamber = seed_n
			m.wi = int(g.S.current)
		load("res://src/stations/work_plans.gd").only = OS.get_environment("SITE_PLACE")
		gr.st().active = m
		gr.board()
	if frame > 40 and frame < 200 and not hushed and spot in ["camera", "terminal", "lock"] and g.scenes.mode == "derelict" and g.scenes.mode_node != null:
		hushed = true
		for e in g.scenes.mode_node.enemies:
			e.dead = true           # a quiet facility for the shot
		g.scenes.mode_node.sec["found"] = g.scenes.mode_node.enemies.duplicate()
	if frame == 200:
		var room = g.scenes.mode_node
		if spot == "map":
			room.overview = zoom
		elif spot in ["breaker", "power"] and not room.power.is_empty():
			# a deserted station's breaker (site_power.gd): dark, or thrown
			room.player.p = room.power.breaker + Vector2(0, room.T * 2.2)
			if spot == "power":
				room.SitePower.restore(room, true)
		elif spot in ["seal", "turret"] and not room.power.is_empty():
			# the sealed goal module's blast doors, or a sentry turret
			if spot == "seal" and not room.power.seals.is_empty():
				room.player.p = room.clear_spot((room.power.seals[0].rects[0] as Rect2).get_center() + Vector2(0, room.T * 3.0))
			elif spot == "turret" and not room.power.turrets.is_empty():
				room.SitePower.restore(room, true)
				room.player.p = room.clear_spot(room.power.turrets[0].p + Vector2(0, room.T * 3.0))
		elif spot in ["start", "half", "solved"] and not room.beam_st.is_empty():
			_beam(room)
		elif spot in ["camera", "terminal", "lock", "alarm", "card"] and not room.sec.is_empty():
			_facility(room)
		elif spot in ["nest", "breach", "blown", "relay", "locker"] and not room.bunker.is_empty():
			_bunker(room)
		elif spot == "den" and room.fauna != null and not room.fauna.den.is_empty():
			var den: Vector2 = room.fauna.den.p
			for k in range(48):
				var q: Vector2 = den + Vector2.from_angle(PI * 0.35 + k * 0.7) * (92.0 - k)
				if not room.blocked(q, 8.0) and room.los(q, den):
					room.player.p = q
					break
			room.aim = (den - room.player.p).normalized()
			for a in room.fauna.beasts:
				a.cd = 9.0
		else:
			room.player.p = room.room_centre(int(spot))
		if OS.get_environment("SITE_AT") != "":
			var at := OS.get_environment("SITE_AT").split_floats(",")
			room.player.p = room.clear_spot(Vector2(at[0], at[1]) * room.T)
		if OS.get_environment("SITE_ROOM") != "":
			for i in range(room.rooms.size()):
				if room.site_kind(i) == OS.get_environment("SITE_ROOM") or (OS.get_environment("SITE_ROOM") == "tram" and i == load("res://src/stations/site_furnish.gd").tram_room(room)):
					room.player.p = room.clear_spot(room.room_centre(i) + Vector2(0, 30))
					break
			if OS.get_environment("SITE_ROOM") == "tram" and not room.rides.tracks.is_empty():
				var tr: Dictionary = room.rides.tracks[0]
				room.player.p = room.clear_spot(Vector2(tr.carts[1].x, float(tr.y) + 18.0))
	if frame > 200 and frame < 290 and spot == "terminal" and g.scenes.mode_node != null:
		var rm = g.scenes.mode_node
		if not rm.sec.is_empty() and not (rm.sec.hack as Dictionary).is_empty():
			rm.sec.hack.t = minf(float(rm.sec.hack.t), 3.2)      # keep it mid-hack for the shot
	if frame > 200 and frame < 290 and spot == "camera" and g.scenes.mode_node != null:
		for c in g.scenes.mode_node.sec.get("cams", []):
			c.sus = minf(float(c.sus), 0.6)          # eyes on you, not yet the alarm
	if frame > 200 and frame < DEN_AT and spot == "den" and g.scenes.mode_node != null:
		g.scenes.mode_node.fauna.beasts.map(func(a): a.st = "calm")
		g.scenes.mode_node.aim = (g.scenes.mode_node.fauna.den.p - g.scenes.mode_node.player.p).normalized()
	if frame > 200 and frame < 290 and spot == "breach" and g.scenes.mode_node != null:
		for c in g.scenes.mode_node.bunker.get("armed", []):
			c.t = maxf(float(c.t), 1.6)          # keep the charge burning for the shot
	if OS.get_environment("SITE_DO") != "" and g.scenes.mode_node != null:
		_moment(g.scenes.mode_node)
	if frame == 290:
		root.get_texture().get_image().save_png(out)
		OS.kill(OS.get_process_id())
		return true
	return false

## SITE_DO=vault: caught halfway over the low thing nearest you (SITE_ON, a part
## of its model's name, picks one). SITE_DO=shove: a cart just sent off.
func _moment(room):
	if OS.get_environment("SITE_DO") == "shove" and not room.rides.tracks.is_empty():
		var tr: Dictionary = room.rides.tracks[0]
		var c: Dictionary = tr.carts[1]
		if frame == 270:
			room.player.p = Vector2(float(c.x) + 26.0, float(tr.y) + 3.0)
			room.aim = Vector2.LEFT
			room.rides.shove(tr, c)
	elif OS.get_environment("SITE_DO") == "vault" and frame == 277:
		var best := Rect2()
		var bd := INF
		for r: Rect2 in room.covers:
			var on := OS.get_environment("SITE_ON")
			if on != "" and not room.props.any(func(q): return on in str(q[0]) and r.has_point(q[1])):
				continue
			var x := clampf(room.player.p.x, r.position.x + 9.0, r.end.x - 9.0)
			var from := Vector2(x, r.end.y + 9.0)
			var o: Dictionary = room.vaults.ahead(from, Vector2.UP, 30.0)
			if not o.is_empty() and from.distance_to(room.player.p) < bd:
				bd = from.distance_to(room.player.p)
				best = Rect2(from, r.size)
		if bd < INF:
			room.player.p = best.position
			room.cam = best.position
			room.aim = Vector2.UP
			room.vaults.no.clear()
			print("vault ", room.vaults.press(Vector2.UP))

## Facility stealth (site_stealth.gd) spots.
func _facility(room):
	var sc: Dictionary = room.sec
	var SS = room.SiteStealth
	match spot:
		"camera":
			for e in room.enemies:
				e.dead = true
			for c in sc.cams:
				var p: Vector2 = c.p + Vector2.from_angle(float(c.a)) * 110.0
				if room.floor_at(p) and room.los(c.p, p):
					room.player.p = p
					room.t = 10.0
					break
		"terminal":
			for e in room.enemies:
				e.dead = true
			for tm in sc.terms:
				if str(tm.kind) == "access":
					room.player.p = SS._front(tm.p)
					SS.use(room, tm)
					room.player.p += Vector2(room.T * 0.9, room.T * 0.3)     # beside it, so it shows
		"lock":
			for e in room.enemies:
				e.dead = true
			if not sc.locks.is_empty():
				var rc: Rect2 = sc.locks[0].rects[0]
				for d in [Vector2(0, 3), Vector2(0, -3), Vector2(3, 0), Vector2(-3, 0)]:
					var p: Vector2 = rc.get_center() + d * room.T
					if room.floor_at(p) and room.path_to(room.exit_p, p).size() > 1:
						room.player.p = p
						break
		"alarm":
			if not sc.panels.is_empty():
				room.player.p = room.clear_spot(SS._front(sc.panels[0].p) + Vector2(0, room.T * 1.5))
			SS.alarm(room, "panel")
		"card":
			for e in room.enemies:
				if e.get("officer", false):
					room.player.p = room.clear_spot(e.p + Vector2(0, room.T * 2.5))
					for o in room.enemies:
						o.dead = true
					break

## Bunker (site_bunker.gd) spots.
func _bunker(room):
	var bk: Dictionary = room.bunker
	var SB = room.SiteBunker
	match spot:
		"nest":
			if not bk.guns.is_empty():
				var e: Dictionary = bk.guns[bk.guns.size() - 1]
				for k in [2.6, 2.2, 1.8]:
					var p: Vector2 = e.p + Vector2(0, room.T * k)
					if room.floor_at(p) and room.los(e.p, p):
						room.player.p = p
						break
		"breach", "blown":
			if not bk.locks.is_empty():
				var rc: Rect2 = bk.locks[0].rects[0]
				for d in [Vector2(0, 2), Vector2(0, -2), Vector2(2, 0), Vector2(-2, 0)]:
					var p: Vector2 = rc.get_center() + d * room.T
					if room.floor_at(p) and room.path_to(room.exit_p, p).size() > 1:
						room.player.p = p
						break
				SB.plant(room, bk.locks[0], null)
				if spot == "blown":
					bk.armed[0].t = 0.01
					room.player.p += (room.player.p - rc.get_center()).normalized() * room.T * 2.0
		"relay":
			if not bk.relay.is_empty():
				room.player.p = SB._front(bk.relay.p) + Vector2(room.T * 1.2, room.T * 0.6)
		"locker":
			if not bk.locker.is_empty():
				room.player.p = SB._front(bk.locker.p) + Vector2(room.T * 2.2, room.T * 1.4)

## A Beam Relay chamber (stations/site_beam.gd): at the start, halfway
## through its stored solution, or solved and stood by the console.
func _beam(room):
	var b: Dictionary = room.beam_st
	var steps: Array = b.ch.solution
	var n := 0 if spot == "start" else (steps.size() / 2 if spot == "half" else steps.size())
	var Beam = room.SiteBeam.Beam
	var stand: Vector2i = b.c.start
	for i in range(n):
		var s: Array = steps[i]
		var q := Vector2i(int(s[1][0]), int(s[1][1]))
		var sv: Array = s[3] if str(s[0]) == "place" else s[2]
		stand = Vector2i(int(sv[0]), int(sv[1]))
		match str(s[0]):
			"pick": Beam.pick(b.st, q)
			"place": Beam.place(b.c, b.st, q, int(s[2]))
			"turn": Beam.turn(b.st, q)
	b.moves = n
	if spot == "solved":
		for d in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			var q2: Vector2i = b.c.console + d
			if Beam.walkable(b.c, b.st, q2, false):
				stand = q2
				break
	room.player.p = room.SiteBeam.at(stand) + Vector2(0, 6)
	room.overview = zoom
