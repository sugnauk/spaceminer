extends SceneTree
## Dev tool: the city street jobs (planets/street_jobs.gd), staged and saved
## as screenshots, several in one run. Run under xvfb-run:
##   godot --path godot --fixed-fps 20 -s res://tools/street_shot.gd -- out_dir CITY spot [spot ...] [bench] [nohud]
## CITY is a capital's shape (city_form.gd): river, crater, dome, spire,
## island, fort, isles or moon. Spots:
##   look      picking the mark out of the market crowd
##   tail      following them, with them looking round
##   meet      recording the meeting
##   chase     on the courier's heels, stalls down between you
##   drop      at the edge of a terrace they are running round
##   ride      the ride out of town at the end of their way
##   witness   walking the witness through the market, a hand in a coat
##   calm      the back stairs and who waits there
##   fight     guns out, the crowd running for cover
##   police    a bystander hit, and what follows
##   lift      the lift up to the roofs, in its side street
##   front, service, roof   the three ways into the tower; clerk: whose pass it is
##   empty     the same place as "fight" with no job on (for bench)
## "bench" prints what a frame costs the game in each.
const FORM := preload("res://src/planets/city_form.gd")
const TYPE := {"look": "tail", "tail": "tail", "meet": "tail", "chase": "chase", "drop": "chase", "ride": "chase", "witness": "witness", "calm": "witness", "fight": "witness", "police": "witness", "empty": "witness",
	"lift": "rooftop", "clerk": "afterhours", "front": "afterhours", "service": "afterhours", "roof": "afterhours"}
const HOLD := 46                   # frames a scene runs before its picture
var game: Node
var out := "/tmp"
var form := "river"
var spots: Array = []
var bench := false
var nohud := false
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
	form = args[1]
	for a in args.slice(2):
		if a == "bench":
			bench = true
		elif a == "nohud":
			nohud = true
		else:
			spots.append(a)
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
	# only the last frames are drawn: software rendering is slow (the ground's
	# own viewports keep drawing, a piece a frame)
	RenderingServer.viewport_set_active(root.get_viewport_rid(), since >= HOLD - 2)
	if since == 1:
		sc = g.sites.scene()
		g.entrances.stop()           # no look over the city first
		g.stores.section(g.entrances).seen[str(sc.site.key)] = 1
		sc.hud.visible = not nohud
		_set_up(spots[at])
	sc.player.hp = 9999.0
	_hold(spots[at])
	if bench and since > 12:
		us += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		n += 1
	if since < HOLD:
		return false
	if bench:
		print("%s %s: %.1f ms of game code a frame, %d quads, %d people near, %d enemies" % [form, spots[at], us / n, sc.vox.drawn, sc.street.by.size() if sc.street != null else 0, sc.enemies.size()])
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, form, spots[at]])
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
	g.S.current = 0
	var si: Dictionary = {}
	for x in g.sites.all():
		if str(x.kind) == "city" and FORM.form_of(x) == form:
			si = x
			break
	var m: Dictionary = g.ground.street_offer(0, 1, TYPE[spots[at]])
	m.merge({"site_key": si.key, "site": si.name, "wi": g.sites.planet_of(si), "tier": 2, "foe": "bandit", "seed": 4242}, true)
	m.erase("sv")
	m.erase("dil")
	g.S.current = int(m.wi)
	if spots[at] != "empty":
		g.ground.st().active = m
	g.sites.enter(str(si.key), 0, {})

func _go(p: Vector2, look := Vector2.INF):
	sc.player.p = sc.clear_spot(p)
	sc.cam = sc.player.p
	if look != Vector2.INF:
		sc.aim = (look - sc.player.p).normalized()

func _set_up(spot: String):
	var hub = sc.street
	var j = hub.job if hub != null else null
	match spot:
		"look":
			_go(j.mark.p + Vector2(-36, 14), j.mark.p)
		"tail", "meet":
			_go(j.mark.p)
			for _k in range(40):
				sc.update_near()
				sc.interact()
				if j.stage != "find":
					break
			if spot == "meet":
				j.mark.p = hub.nav.at(hub.nav.near(j.place, 6))
				j.plan = [{"k": "meet"}]
			for k in range(16):
				var p: Vector2 = j.mark.p + Vector2.from_angle(PI + TAU * k / 16.0) * 170.0
				if hub.nav.is_open(p) and sc.los(p, j.mark.p):
					_go(p, j.mark.p)
					break
		"chase", "drop", "ride":
			_go(j.run.p + Vector2(-90, 0), j.run.p)
		"witness", "calm", "fight", "police":
			_go(j.vip.p + Vector2(0, 14))
			sc.update_near()
			sc.interact()
			var way: Array = j.calm if spot == "calm" else j.busy
			var to: Vector2 = Vector2.INF
			for a in j.hands:
				if a.way == ("calm" if spot == "calm" else "busy") and (to == Vector2.INF or spot != "calm" and hub.nav.at(hub.nav.near(a.p)).distance_to(sc.map.stops.market) < 1500.0):
					to = a.p
			_go(to + Vector2(-50, 90), to)
			j.vip.p = sc.clear_spot(sc.player.p + Vector2(-22, 12))
			if spot in ["fight", "police"]:
				# a stretch of open floor, and them across it
				var c: Vector2 = hub.nav.at(hub.nav.near(sc.map.stops.market + Vector2(120, 330), 8))
				_go(c)
				j.vip.p = sc.clear_spot(c + Vector2(-26, 14))
				var k := 0
				for i in range(24):
					var p: Vector2 = c + Vector2.from_angle(-0.9 + 0.25 * (i % 8)) * (150.0 + 40.0 * (i / 8))
					if k < 4 and hub.nav.is_open(p) and hub.nav.level(p) == hub.nav.level(c) and sc.los(c, p):
						j.hands[0].p = p
						j._draw_gun(j.hands[0])
						k += 1
		"lift", "front", "service", "roof":
			_go(j.way(spot).p + Vector2(0, 20), j.way(spot).p)
		"clerk":
			_go(j.clerk.p - Vector2.from_angle(float(j.clerk.face)) * 26.0, j.clerk.p)
			j.idle = 99.0
		"empty":
			_go(sc.map.stops.market + Vector2(120, 330))

func _hold(spot: String):
	var hub = sc.street
	var j = hub.job if hub != null else null
	match spot:
		"tail":
			if since == HOLD - 14 and j.stage == "follow":
				j.look_t = 1.5
				j.mark["back"] = (sc.player.p - j.mark.p).angle()
			j.wary = 0.45
			sc.cam = (sc.player.p + j.mark.p) * 0.5
		"meet":
			if since == 20:
				sc.update_near()
				j.use("record", null)
			sc.cam = (sc.player.p + j.mark.p) * 0.5
		"chase":
			if since > 2 and since < HOLD - 8:
				_go(j.run.p - Vector2.from_angle(float(j.run.face)) * 95.0, j.run.p)
				sc.player.moving = true
			if since == 24 or since == 36:
				j.spill_t = 0.0
		"drop":
			if since == 6 and not j.ledges.is_empty():
				_go(j.ledges[0].p, j.ledges[0].q)
		"ride":
			if since == 6:
				_go(j.end_p, j.end_at)
		"fight", "police":
			var e = null
			for x in sc.enemies:
				if not x.dead:
					e = x
					break
			if e != null:
				sc.aim = (e.p - sc.player.p).normalized()
				if since == 40:
					sc.hurt_enemy(e, 9999.0, sc.player.p)
			if spot == "police" and since == 8:
				for q in sc.npcs:
					if q.p.distance_to(sc.player.p) < 260.0:
						hub.stray(q, 999.0)
						break
				hub.police_t = 0.1
