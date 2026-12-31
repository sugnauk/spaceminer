extends RefCounted
## Missions play item 4: facility stealth. Static helpers over the site
## scene `s` (derelict.gd), like site_power.gd, so the scene only carries
## hooks:
##
##   setup(s)            after site_power, before the loot: the keycard doors
##                       on the goal suite, the terminals, the cameras, the
##                       alarm panels and the officer who carries a card
##   step(s, dt)         every frame: cameras, guards running for a panel,
##                       bodies found, hacking, keycards and doors
##   run(s, e, dt)       step_enemy(): a guard running for an alarm panel
##                       (true = it runs this frame instead of fighting)
##   near(s) / use(s)    a terminal's prompt and starting the hack
##   hud(s)              extra Suit HUD objective lines
##   draw(s, v)          cameras, terminals, doors, panels, a dropped card
##   paint(s, lm)        paint_light(): screen glow at the terminals
##   quiet(s)            tests: doors open, cameras and panels off
##
## A corporate facility (site_layout.gd _facility: atrium, loop, offices)
## guards its goal suite with keycard doors that block movement, sight and
## shots. Two ways in: hack the access terminal in another office (stand at
## it for HACK_T s) to print a card, or take one off the security officer's
## body; with the lights out (site_shift.gd) the cameras are blind and the locks
## have no power. Wall cameras sweep the rooms; one that holds you in view for CAM_T s
## sounds the alarm. Shoot them out (the gunfire is still heard) or hack the
## security console to loop the feeds, which also takes the alarm panels
## offline. A guard who spots you, or finds a body, runs for the nearest
## panel instead of fighting: drop them first. With the panels offline they
## radio it in instead, which takes RADIO_T s. The alarm turns the lights
## red, sends every guard hunting for you and brings a response team in
## (derelict.gd raise_alarm). Your suit light off in the dark shortens the
## cameras' reach as it does the guards' (site_dark.gd sight). Unlocked
## doors stay open between visits (fc_open on the contract).

const SitePower := preload("res://src/stations/site_power.gd")
const T := 24.0                     # derelict.gd tile size
const GRACE := 3.0                  # derelict.gd: the airlock cycling
const CAM_R := 230.0                # how far a camera sees (wu)
const CAM_HALF := 0.36              # rad either side of where it points
const CAM_SWEEP := 0.8              # rad either side of its rest angle
const CAM_RATE := 0.5               # sweep speed
const CAM_TURN := 1.6               # rad/s a camera swings to follow you
const CAM_T := 1.1                  # s in view before it trips the alarm
const CAM_HIT := 11.0               # a bullet this close takes it out
const CAM_Z := 24.0                 # mount height (wu)
const HACK_T := 5.0                 # s at a terminal to hack it
const HACK_R := 34.0
const CARD_R := 24.0
const PANEL_R := 28.0               # a running guard this close hits the panel
const RUN_K := 1.15                 # a guard running for a panel goes this much faster
const RADIO_T := 6.0                # s to call it in by radio with the panels offline
const CALL_WAIT := 2.0              # s a guard fights before breaking off for a panel
const BODY_R := 240.0               # a patrolling guard sees a body this far off
const DOOR_R := 1.4 * T             # walking this close to a door with a card swipes it

static func applies(s) -> bool:
	return not s.ship_mode and not s.plan.is_empty() and not s.mission.has("after_of") and str(s.plan.get("theme", "")) in ["facility", "topfloor"]

static func alarmed(s) -> bool:
	return not s.sec.is_empty() and bool(s.sec.alarm)

# ------------------------------------------------------------- setup

static func setup(s):
	s.sec = {}
	if not applies(s):
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(s.mission.get("seed", 7)) ^ 0x5ec0
	var sc := {"open": bool(s.mission.get("fc_open", false)), "card": false, "told": false, "alarm": false,
		"looped": false, "locks": [], "terms": [], "cams": [], "panels": [], "cards": [], "hack": {},
		"caller": {}, "panel": -1, "radio": -1.0, "found": [], "dropped": false, "cone": null, "warned": false}
	s.sec = sc
	var tier: int = s.tier_n()
	# the goal suite's doors: keycard locks (only where sealing it can't
	# leak round or shut you in)
	var cut: Array = SitePower._seal_tiles(s, s.goal_room)
	if not cut.is_empty():
		var trial := {}
		for q in cut:
			trial[q] = true
		var seen: Dictionary = SitePower._reach(s, trial)
		if not seen.has(Vector2i(SitePower._c(s.rooms[s.goal_room]))):
			var rects: Array = []
			for q in cut:
				rects.append(Rect2(Vector2(q) * T, Vector2(T, T)))
			sc.locks.append({"room": s.goal_room, "tiles": cut, "rects": rects})
	if sc.locks.is_empty():
		sc.open = true
	if not bool(sc.open):
		for lk in sc.locks:
			for rc in lk.rects:
				s.solids.append(rc)
	s.build_nav()
	# rooms you can walk to with the doors shut
	var open_rooms: Array = []
	for i in range(s.rooms.size()):
		if i != s.start_room and i != s.goal_room and s.path_to(s.exit_p, s.room_centre(i)).size() > 1:
			open_rooms.append(i)
	var used: Array = []
	# the access terminal: a server room or an office well away from the lobby
	if not bool(sc.open) and not open_rooms.is_empty():
		var best := -1
		var bd := -1.0
		for i in open_rooms:
			var k := str(s.plan.rooms[i].kind)
			var d := float(s.plan.dist[i]) + (0.8 if k in ["server", "office"] else 0.0) + r.randf() * 1.2 - (2.0 if bool(s.plan.rooms[i].big) else 0.0)
			if d > bd:
				bd = d
				best = i
		_term(s, best, "access", r, used)
	# the security console: in the security office if there is one
	var sroom := -1
	for i in open_rooms:
		if str(s.plan.rooms[i].kind) == "security" and not _has_term(sc, i):
			sroom = i
			break
	if sroom < 0:
		var pool: Array = open_rooms.filter(func(i): return not _has_term(sc, i) and not bool(s.plan.rooms[i].big))
		if not pool.is_empty():
			sroom = pool[r.randi() % pool.size()]
	if sroom >= 0:
		_term(s, sroom, "security", r, used)
	# alarm panels: the atrium, the security office, the goal suite, one more
	var prooms: Array = []
	for i in range(s.rooms.size()):
		if bool(s.plan.rooms[i].big) and i != s.start_room:
			prooms.append(i)
	if sroom >= 0 and not prooms.has(sroom):
		prooms.append(sroom)
	if not prooms.has(s.goal_room):
		prooms.append(s.goal_room)
	var rest: Array = open_rooms.filter(func(i): return not prooms.has(i))
	for k in range(1 + (1 if tier >= 3 else 0)):
		if not rest.is_empty():
			prooms.append(rest.pop_at(r.randi() % rest.size()))
	for ri in prooms:
		var p := _spot(s, ri, r, used)
		if p != Vector2.INF:
			sc.panels.append({"p": p, "room": ri})
			s.solids.append(Rect2(p - Vector2(8, 5), Vector2(16, 10)))
	# cameras: over the atrium, then offices on the way, then the goal suite
	var croom: Array = []
	for i in range(s.rooms.size()):
		if bool(s.plan.rooms[i].big) and i != s.start_room:
			croom.append(i)
			croom.append(i)
	var pool2: Array = open_rooms.filter(func(i): return not bool(s.plan.rooms[i].big))
	pool2.shuffle()
	croom.append(s.goal_room)
	croom.append_array(pool2)
	var nc := mini(croom.size(), 2 + tier)
	for k in range(nc):
		var ri: int = croom[k]
		var p := _spot(s, ri, r, used)
		if p == Vector2.INF:
			continue
		var base := PI * 0.5
		sc.cams.append({"p": p, "room": ri, "base": base, "a": base, "ph": r.randf() * TAU, "sus": 0.0,
			"see": false, "dead": false})
	# the officer: carries a keycard (anyone but the boss, out of the suite)
	if not bool(sc.open):
		var cand: Array = []
		for e in s.enemies:
			if e.boss or e.get("vip", false) or str(e.get("role", "")) in ["turret", "drone"]:
				continue
			if int(e.room) == s.goal_room:
				continue
			cand.append(e)
		if not cand.is_empty():
			var pick: Dictionary = cand[r.randi() % cand.size()]
			for e in cand:
				if int(e.room) == sroom:
					pick = e
					break
			pick.officer = true
			pick.name = "Security officer"
	s.build_nav()          # the terminals and panels stand in the way

static func _has_term(sc: Dictionary, ri: int) -> bool:
	for tm in sc.terms:
		if int(tm.room) == ri:
			return true
	return false

static func _term(s, ri: int, kind: String, r: RandomNumberGenerator, used: Array):
	var p := _spot(s, ri, r, used)
	if p == Vector2.INF:
		p = SitePower._wall_spot(s, ri, r)
		used.append(p)
	s.sec.terms.append({"p": p, "room": ri, "kind": kind, "done": false})
	s.solids.append(Rect2(p - Vector2(12, 6), Vector2(24, 12)))

## A free spot against room ri's north wall (any stretch of it, the
## atrium's cut corners too), clear of doorways and the other fittings, with
## floor in front you can walk to.
static func _spot(s, ri: int, r: RandomNumberGenerator, used: Array) -> Vector2:
	var rect: Rect2i = s.rooms[ri]
	var cand: Array = _art_walls(s, ri) if s.art() != null else []
	for y in range(rect.position.y, rect.end.y - 2 if s.art() == null else rect.position.y):
		for x in range(rect.position.x + 1, rect.end.x - 1):
			var q := Vector2i(x, y)
			if not s.tiles.has(q) or s.tiles.has(q + Vector2i(0, -1)) or not s.tiles.has(q + Vector2i(0, 1)):
				continue
			if not s.tiles.has(q + Vector2i(-1, 0)) or not s.tiles.has(q + Vector2i(1, 0)):
				continue
			var near_door := false
			for dc in s.plan.doors:
				if Vector2(dc).distance_to(Vector2(q)) < 3.5:
					near_door = true
					break
			if not near_door:
				cand.append(q)
	while not cand.is_empty():
		var q: Vector2i = cand.pop_at(r.randi() % cand.size())
		var p := Vector2(q.x + 0.5, q.y + 0.55) * T
		var ok := true
		for u in used:
			if (u as Vector2).distance_to(p) < T * 2.5:
				ok = false
				break
		if ok and s.path_to(s.exit_p, _front(p)).size() <= 1 and ri != s.goal_room:
			ok = false
		if ok:
			used.append(p)
			return p
	return Vector2.INF

## The free north wall of a hand-drawn room (site_art.gd), whatever its shape;
## for one that is open ground, the nearest walls round it.
static func _art_walls(s, ri: int) -> Array:
	var body: Dictionary = s.art().body
	var c := Vector2(s.rooms[ri].get_center())
	var own: Array = []
	var near: Array = []
	for q: Vector2i in s.tiles:
		if s.tiles.has(q + Vector2i(0, -1)) or not (s.tiles.has(q + Vector2i(0, 1)) and s.tiles.has(q + Vector2i(-1, 0)) and s.tiles.has(q + Vector2i(1, 0))):
			continue
		var i := int(body.get(q, -1))
		if i != ri and (i >= 0 or Vector2(q).distance_to(c) > 18.0):
			continue
		if s.plan.doors.any(func(d): return Vector2(d).distance_to(Vector2(q)) < 2.5):
			continue
		var box := Rect2((Vector2(q) + Vector2(0.05, 0.2)) * T, Vector2(0.9, 0.7) * T)
		if (s.solids + s.covers).any(func(o): return (o as Rect2).intersects(box)):
			continue
		(own if i == ri else near).append(q)
	return near if own.is_empty() else own

# ------------------------------------------------------------- play

static func step(s, dt: float):
	var sc: Dictionary = s.sec
	if sc.is_empty() or s.dead:
		return
	if s.alarm and not bool(sc.alarm):
		_lockdown(s)       # the prize taken, or anything else that rang it
	_hack(s, dt)
	_cards(s)
	_doors(s)
	_shots(s, dt)
	_target(s)
	if not bool(sc.alarm):
		_cams(s, dt)
		_watch(s, dt)
	_cone(s)

## Cameras sweep; one holding you in view long enough sounds the alarm.
static func _cams(s, dt: float):
	var sc: Dictionary = s.sec
	var p: Vector2 = s.player.p
	var reach: float = CAM_R * float(s.dark.get("sight", 1.0))
	var any := false
	for c in sc.cams:
		if bool(c.dead) or bool(sc.looped) or bool(sc.get("cut", false)):
			c.sus = 0.0
			c.see = false
			continue
		var d: Vector2 = p - c.p
		var want: float = float(c.base) + sin(s.t * CAM_RATE + float(c.ph)) * CAM_SWEEP
		var see: bool = s.t > GRACE and not s.passes() and d.length() < reach and absf(angle_difference(float(c.a), d.angle())) < CAM_HALF and s.los(c.p, p) and not s.smoked(c.p, p)
		if see:
			want = d.angle()
			if not bool(c.see):
				s.g.audio.play("tick", Vector2.ZERO, -2.0)
			c.sus = float(c.sus) + dt / CAM_T
			any = true
		else:
			c.sus = maxf(0.0, float(c.sus) - dt * 0.6)
		c.see = see
		c.a = s.turn(float(c.a), want, dt, CAM_TURN)
		if float(c.sus) >= 1.0:
			alarm(s, "camera")
			return
	if any and not bool(sc.warned):
		sc.warned = true
		s.g.notify("A camera has eyes on you: get out of its view or it sounds the alarm", Color("#ff8a4a"))

## Guards who have seen you, or a body, run for an alarm panel.
static func _watch(s, dt: float):
	var sc: Dictionary = s.sec
	if s.t < GRACE:
		return
	# a patrolling guard who comes across a body
	for e in s.enemies:
		if e.dead or str(e.state) != "patrol" or str(e.get("role", "")) == "turret" or s.life != null and s.life.doing(e) != "":
			continue          # (busy with something, or asleep)
		for b in s.enemies:
			if not b.dead or b.get("escaped", false) or str(b.get("role", "")) == "turret" or (sc.found as Array).has(b) or s.wits.hidden(b):
				continue
			if e.p.distance_to(b.p) < BODY_R and s.los(e.p, b.p):
				sc.found.append(b)
				e.state = "fight"
				s.wits.gave_away(b.p)
				s.g.notify("A guard found a body", Color("#ff8a4a"))
				break
	# the guard calling it in
	var cl: Dictionary = sc.caller
	if not cl.is_empty() and (cl.dead or cl.get("surrendered", false)):
		cl.erase("caller")
		sc.caller = {}
		sc.panel = -1
		sc.radio = -1.0
		cl = {}
	if cl.is_empty():
		var best := {}
		var bd := 1e9
		for e in s.enemies:
			if e.dead or str(e.state) != "fight" or e.get("vip", false) or e.get("surrendered", false) \
					or str(e.get("role", "")) in ["turret", "drone"] or e.has("dog"):
				continue
			if float(e.get("seen_t", -1.0)) < 0.0:
				e.seen_t = s.t
			var d := _panel_d(s, e.p) + (1e5 if s.t - float(e.seen_t) < CALL_WAIT else 0.0)
			if d < bd:
				bd = d
				best = e
		if best.is_empty():
			return
		cl = best
		if float(cl.get("seen_t", -1.0)) < 0.0:
			cl.seen_t = s.t
		if s.t - float(cl.seen_t) < CALL_WAIT:
			return          # a moment's firefight first: your chance to drop them
		sc.caller = cl
		cl.caller = true
		sc.panel = -1
		sc.radio = -1.0
		if not bool(sc.looped):
			var pi := -1
			var pd := 1e9
			for i in range(sc.panels.size()):
				var fp := _front(sc.panels[i].p)
				var path: Array = s.path_to(cl.p, fp)
				var ln := 0.0
				if path.size() <= 1 and cl.p.distance_to(fp) > PANEL_R:
					continue
				var q: Vector2 = cl.p
				for w in path:
					ln += q.distance_to(w)
					q = w
				if ln < pd:
					pd = ln
					pi = i
			sc.panel = pi
		if int(sc.panel) < 0:
			sc.radio = RADIO_T
			s.g.notify("A guard is radioing for security: drop them in %d s" % int(RADIO_T), Color("#ff6b4a"))
		else:
			s.g.notify("A guard is running for an alarm panel: stop them", Color("#ff6b4a"))
		s.g.audio.play("alert", Vector2.ZERO, -6.0)
	if float(sc.radio) > 0.0:
		sc.radio = float(sc.radio) - dt
		if float(sc.radio) <= 0.0:
			alarm(s, "radio")
	elif int(sc.panel) >= 0 and cl.p.distance_to(_front(sc.panels[int(sc.panel)].p)) < PANEL_R:
		alarm(s, "panel")

static func _panel_d(s, p: Vector2) -> float:
	var best := 1e9
	for pn in s.sec.panels:
		best = minf(best, p.distance_to(pn.p))
	return best

static func _front(p: Vector2) -> Vector2:
	return p + Vector2(0, T * 0.7)

## step_enemy(): the caller runs for the panel and doesn't stop to shoot.
static func run(s, e: Dictionary, dt: float) -> bool:
	var sc: Dictionary = s.sec
	if sc.is_empty() or not bool(e.get("caller", false)) or bool(sc.alarm) or int(sc.panel) < 0:
		return false
	var to := _front(sc.panels[int(sc.panel)].p)
	s.chase(e, to, float(e.get("speed", s.foe.speed)) * RUN_K, dt)
	return true

## Sound the alarm: red lights, every guard hunting you, a response team.
static func alarm(s, why: String):
	var sc: Dictionary = s.sec
	if sc.is_empty() or bool(sc.alarm):
		return
	var say := {"camera": "A camera spotted you: ALARM", "panel": "A guard hit the alarm panel", "clerk": "Somebody on the staff hit the alarm panel", "radio": "A guard radioed it in: ALARM"}
	s.g.notify(str(say.get(why, "ALARM")), Color("#ff4a4a"))
	if not s.alarm:
		s.raise_alarm()
	_lockdown(s)

static func _lockdown(s):
	var sc: Dictionary = s.sec
	sc.alarm = true
	sc.radio = -1.0
	var cl: Dictionary = sc.caller
	if not cl.is_empty():
		cl.erase("caller")
	sc.caller = {}
	for e in s.enemies:
		if not e.dead and str(e.get("role", "")) != "turret" and not e.get("vip", false):
			e.state = "fight"
			e.hunt = true
	s.relight()
	s.baked_scale = Vector2.ZERO

## Player shots knock out cameras.
static func _shots(s, dt: float):
	var sc: Dictionary = s.sec
	for b in s.bullets:
		if not b.player or float(b.life) <= 0.0:
			continue
		var a: Vector2 = b.p - (b.v as Vector2) * dt
		for c in sc.cams:
			if bool(c.dead):
				continue
			if Geometry2D.get_closest_point_to_segment(c.p, a, b.p).distance_to(c.p) < CAM_HIT:
				c.dead = true
				c.sus = 0.0
				b.life = -1.0
				s.sparks.append({"p": c.p, "t": 0.5, "col": Color(1.0, 0.8, 0.4)})
				s.g.audio.play("break", Vector2.ZERO, -4.0)
				break

## Hacking: stand at the terminal until it is done.
static func _hack(s, dt: float):
	var sc: Dictionary = s.sec
	var hk: Dictionary = sc.hack
	if hk.is_empty():
		return
	var tm: Dictionary = hk.term
	if s.player.p.distance_to(_front(tm.p)) > HACK_R * 1.6:
		sc.hack = {}
		s.g.notify("Hack interrupted: you left the terminal", Color("#ffd27a"))
		return
	hk.t = float(hk.t) + dt
	if float(hk.t) < HACK_T:
		return
	sc.hack = {}
	finish(s, tm)

## A hacked terminal's effect (also for tests).
static func finish(s, tm: Dictionary):
	var sc: Dictionary = s.sec
	tm.done = true
	s.g.audio.play("pulse", Vector2.ZERO, -2.0)
	s.sparks.append({"p": tm.p, "t": 0.5, "col": Color(0.4, 1.0, 0.6)})
	if str(tm.kind) == "access":
		sc.card = true
		s.g.notify("Keycard printed: the security doors will open for you", Color("#8fe07a"))
	else:
		sc.looped = true
		var tell := "Camera feeds looped and the alarm panels are offline. Guards can still radio it in"
		if s.alarm and int(s.alarm_wave) > 0:
			s.alarm_wave = 0
			tell = "Camera feeds looped and the response team called off"
		s.g.notify(tell, Color("#8fe07a"))

## The officer's card: dropped where they fall, picked up as you pass.
static func _cards(s):
	var sc: Dictionary = s.sec
	if not bool(sc.dropped):
		for e in s.enemies:
			if e.dead and e.get("officer", false):
				sc.dropped = true
				if not bool(sc.card) and not bool(sc.open):
					sc.cards.append(s.clear_spot(e.p + Vector2(T * 0.4, T * 0.3)))
	if bool(sc.card):
		return
	for i in range(sc.cards.size()):
		if s.player.p.distance_to(sc.cards[i]) < CARD_R:
			sc.cards.remove_at(i)
			sc.card = true
			s.g.audio.play("tick", Vector2.ZERO)
			s.g.notify("Took the security officer's keycard", Color("#8fe07a"))
			return

## Walking up to the doors: a card opens them; without one, say what to do.
static func _doors(s):
	var sc: Dictionary = s.sec
	if bool(sc.open):
		return
	var p: Vector2 = s.player.p
	for lk in sc.locks:
		for rc in lk.rects:
			if (rc as Rect2).grow(DOOR_R).has_point(p):
				if bool(sc.get("cut", false)):
					open(s)
					s.g.notify("No power on the lock: the security doors push open", Color("#8fe07a"))
				elif bool(sc.card):
					open(s)
					s.g.notify("Keycard accepted: security doors open", Color("#8fe07a"))
				elif not bool(sc.told):
					sc.told = true
					s.g.notify("Security door locked: hack the access terminal, or take a keycard off the security officer", Color("#ffd27a"))
				return

## An assassination target with the alarm up lets themselves out to run.
static func _target(s):
	var sc: Dictionary = s.sec
	if bool(sc.open):
		return
	for e in s.enemies:
		if e.get("vip", false) and not e.dead and (s.alarm or str(e.state) == "fight"):
			open(s)
			s.g.notify("The target swiped out through the security doors: they're running for the escape pod", Color("#ff8a4a"))
			return

static func open(s):
	var sc: Dictionary = s.sec
	if sc.is_empty() or bool(sc.open):
		return
	sc.open = true
	var m: Dictionary = s.mission
	m.fc_open = true
	for lk in sc.locks:
		for rc in lk.rects:
			s.solids.erase(rc)
			s.sparks.append({"p": (rc as Rect2).get_center(), "t": 0.4, "col": Color(0.4, 1.0, 0.6)})
	s.g.audio.play("clamp", Vector2.ZERO)
	s.build_nav()

## Tests: the doors open, cameras looped and panels offline.
static func quiet(s):
	if s.sec.is_empty():
		return
	open(s)
	s.sec.looped = true

static func near(s) -> bool:
	var sc: Dictionary = s.sec
	if sc.is_empty():
		return false
	for tm in sc.terms:
		if bool(tm.done) or s.player.p.distance_to(_front(tm.p)) > HACK_R:
			continue
		s.near = {"kind": "hack", "term": tm}
		if not (sc.hack as Dictionary).is_empty():
			s.prompt = "Hacking... %d%%: stay at the terminal" % int(100.0 * float(sc.hack.t) / HACK_T)
		elif str(tm.kind) == "access":
			s.prompt = s.g.controls.prompt("interact") + " Hack the access terminal (print a keycard)"
		else:
			s.prompt = s.g.controls.prompt("interact") + " Hack the security console (loop the cameras)"
		return true
	return false

static func use(s, tm: Dictionary):
	var sc: Dictionary = s.sec
	if bool(tm.done) or not (sc.hack as Dictionary).is_empty():
		return
	sc.hack = {"term": tm, "t": 0.0}
	s.g.audio.play("tick", Vector2.ZERO, -4.0)

# ------------------------------------------------------------- show

static func hud(s) -> Array:
	var sc: Dictionary = s.sec
	var out: Array = []
	if sc.is_empty():
		return out
	if bool(sc.alarm):
		out.append(["ALARM: security is hunting you", Color("#ff4a4a")])
	elif not (sc.caller as Dictionary).is_empty():
		if float(sc.radio) > 0.0:
			out.append(["A guard is radioing it in: %d s" % ceili(float(sc.radio)), Color("#ff6b4a")])
		else:
			out.append(["A guard is running for an alarm panel", Color("#ff6b4a")])
	if not bool(sc.open):
		if bool(sc.card):
			out.append(["Keycard: open the security doors", Color("#8fe07a")])
		else:
			out.append(["Get a keycard: hack the access terminal or take the officer's", Color("#ffd27a")])
	if not (sc.hack as Dictionary).is_empty():
		out.append(["Hacking: %d%%" % int(100.0 * float(sc.hack.t) / HACK_T), Color("#7fd8ff")])
	if bool(sc.looped):
		out.append(["Cameras looped, alarm panels offline", Color("#a7e2d6")])
	return out

static func draw(s, v):
	var sc: Dictionary = s.sec
	if sc.is_empty():
		return
	var red := 0.5 + 0.5 * sin(s.t * 7.0)
	for tm in sc.terms:
		if s.visible_at(tm.p, 40.0):
			v.put("vx_fc_terminal_done" if bool(tm.done) else "vx_fc_terminal", tm.p, 0.0, 1.0, s.tint(s.SITE_SLOT), 0.0, tm.p.y)
			v.add_light(tm.p + Vector2(0, 4), 18.0, 40.0, Color(0.4, 1.0, 0.6) if bool(tm.done) else Color(0.35, 0.85, 1.0), 0.45)
	for pn in sc.panels:
		if s.visible_at(pn.p, 40.0):
			v.put("vx_fc_alarm", pn.p, 0.0, 1.0, s.tint(s.SITE_SLOT), 0.0, pn.p.y)
			if bool(sc.alarm):
				v.add_light(pn.p + Vector2(0, 6), 26.0, 90.0, Color(1.0, 0.15, 0.1), 0.4 + 0.6 * red)
	for c in sc.cams:
		if not s.visible_at(c.p, 40.0):
			continue
		v.put("vx_fc_cam_mount", c.p + Vector2(0, -T * 0.2), 0.0, 1.0, s.tint(s.SITE_SLOT), 0.0, c.p.y)
		var dead: bool = bool(c.dead) or bool(sc.looped) or bool(sc.get("cut", false))
		v.put("vx_fc_cam_dead" if dead else "vx_fc_cam_head", c.p, float(c.a), 1.0, Color(0, 0, 0, 1), CAM_Z, c.p.y + 0.1)
		if not dead:
			v.add_light(c.p + Vector2.from_angle(float(c.a)) * 6.0, CAM_Z, 22.0, Color(1.0, 0.2, 0.15), 0.4 + 0.6 * float(c.sus))
	if not bool(sc.open):
		for lk in sc.locks:
			var rect: Rect2i = s.rooms[int(lk.room)]
			for q in lk.tiles:
				var cc := (Vector2(q) + Vector2(0.5, 0.5)) * T
				if not s.visible_at(cc, 40.0):
					continue
				var row: bool = q.y < rect.position.y or q.y >= rect.end.y
				v.put("vx_fc_lock_ew" if row else "vx_fc_lock_ns", cc, 0.0, 1.0, s.tint(s.SITE_SLOT), 0.0, cc.y + 0.05)
	for cp in sc.cards:
		if s.visible_at(cp, 30.0):
			v.put("vx_fc_keycard", cp, s.t * 1.5, 1.0, Color(0, 0, 0, 1), 2.0 + sin(s.t * 3.0) * 1.5, cp.y)
			v.add_light(cp, 10.0, 30.0, Color(1.0, 0.8, 0.3), 0.6)

## The camera cones on the floor, drawn added over the scene (site_dark.gd
## _beam does the same for the suit light).
static func _cone(s):
	var sc: Dictionary = s.sec
	if sc.cone == null:
		if s.fx_node == null:
			return
		var n := Node2D.new()
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		n.material = mat
		n.draw.connect(func(): _draw_cones(s, n))
		s.world.add_child(n)
		s.world.move_child(n, s.fx_node.get_index())
		sc.cone = n
	(sc.cone as Node2D).queue_redraw()

static func _draw_cones(s, n: Node2D):
	var sc: Dictionary = s.sec
	if bool(sc.looped) or bool(sc.alarm) or s.dead:
		return
	var reach: float = CAM_R * float(s.dark.get("sight", 1.0))
	for c in sc.cams:
		if bool(c.dead) or not s.visible_at(c.p, reach):
			continue
		var o: Vector2 = c.p
		var pts := PackedVector2Array([o])
		var cols := PackedColorArray()
		var hot: float = float(c.sus)
		var col := Color(1.0, 0.75 - 0.55 * hot, 0.25 - 0.15 * hot)
		cols.append(Color(col.r, col.g, col.b, 0.16 + 0.2 * hot))
		var nr := 14
		for k in range(nr + 1):
			var a: float = float(c.a) - CAM_HALF + 2.0 * CAM_HALF * float(k) / nr
			var dir := Vector2.from_angle(a)
			var ln := 8.0
			while ln < reach and s.floor_at(o + dir * ln):
				ln += 8.0
			pts.append(o + dir * minf(ln, reach))
			cols.append(Color(col.r, col.g, col.b, (0.05 + 0.12 * hot) * (1.0 - minf(ln, reach) / reach * 0.6)))
		n.draw_polygon(pts, cols)

## paint_light(): soft screen glow round the terminals.
static func paint(s, lm):
	var sc: Dictionary = s.sec
	if sc.is_empty():
		return
	for tm in sc.terms:
		lm.pool(tm.p + Vector2(0, T * 0.5), T * 1.6, Color(0.35, 0.85, 1.0), 0.5)
