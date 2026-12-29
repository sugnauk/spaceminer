extends RefCounted
## The fallen ship (field_jobs.gd type "fallen"): a capital ship in two
## halves, laid out by big_gen.gd "fallen". Two crews were there first and are
## fighting over it: pirates in a camp to the west, Clan salvagers to the south.
##
##   the front half   lies on its side, its decks open to the sky. They fight there
##   the back half    no power and no light, and things have moved in. The way in is
##                    through the break, through a hatch in the north side (its
##                    wreckage comes away in the Burro's clamp, or most of a
##                    minute by hand), or a hole burnt in the south side
##   the leak         round the reactor, a suit holds AIR seconds of air
##   the furrow       it ploughed coming down is deep enough to creep along
##
## Neither crew minds you to begin with. Stay in their sight for NOTICE_T, or
## shoot one, and that crew is hostile. Talk to its captain first and you can
## side with them for CUT of your pay: the other crew is hostile from then on.
## Or keep out of sight and take on whoever wins. The people in their camps who
## don't shoot are fallen_life.gd's.
##
## m.sv is what the client wants:
##   "recorder"   the flight recorder, out of the back half
##   "survivors"  three people behind a jammed door in there; paid by how many live
##   "reactor"    three valves, all in the leak
##   "salvage"    five good parts, before the crews have cut them all free

const Big := preload("res://src/planets/big_gen.gd")
const Energy := preload("res://src/art/energy.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Dropships := preload("res://src/planets/dropships.gd")
const T := 24.0
const AIR := 30.0
const LEAK_R := 165.0
const LEAK_DMG := 9.0            # a second, once the air is gone
const HATCH := [40.0, 4.0]       # s by hand, s for the mech
const NOTICE_R := 235.0
const NOTICE_T := 6.0
const HIDE := 0.4                # in the furrow, or in the dark
const TALK_R := 46.0
const CUT := 0.25
const SOFT := 0.2                # what one crew's guns do to the other: they have been at it a while
const VALVE_T := 6.5
const PRY_T := 7.0
const DOOR_T := 5.0
const NEED := 5
const LEAST := 2
const CUT_T := 42.0              # s between parts the crews cut free
const MAN_HP := 60.0
const DOWN_T := 28.0
const HOME_R := 100.0
const CREWS := ["pirates", "clan"]
const CREW_NAME := {"pirates": "The pirates", "clan": "The Clan salvagers"}
const CHIEF := {"pirates": ["Captain Moll Ferris", "Red Tobias", "Captain Ansel Crake"], "clan": ["Foreman Ketta Brandt", "Old Ulf Rasmus", "Foreman Signe Holt"]}

var h
var s
var g
var rng: RandomNumberGenerator
var f: Dictionary                # the place (big_gen.gd m.fallen)
var sv := ""
var stage := "in"                # in, out
var crew := {"pirates": [], "clan": []}
var chief := {}
var mad := {"pirates": false, "clan": false}
var side := ""                   # whose side you took
var noticed := {"pirates": 0.0, "clan": 0.0}
var ease := {"pirates": 1.0, "clan": 1.0}      # how fast they do, once their cook has spoken for you
var works: Array = []
var air := AIR
var shut: Array = [false, false, false]
var got := false                 # the recorder
var folk: Array = []             # the survivors
var freed := false
var mine := 0                    # parts you cut free
var theirs := 0
var cut_t := CUT_T
var dim := 0.0                   # how far the dark has closed in on you
var told := {}
var paid_cut := false

func _init(hub):
	h = hub
	s = h.s
	g = h.g
	rng = h.rng

func start():
	f = s.map.fallen
	sv = str(h.m.get("sv", "recorder"))
	var r := Rect2((f.hatch as Vector2) - Vector2(30, 14), Vector2(60, 28))
	h.block(r, true, 900.0)
	works.append(h.heavy("hatch", (f.hatch as Vector2) + Vector2(0, -22), HATCH[0], HATCH[1], "Lift the wreckage off the hatch", "clamp", func():
		h.block(r, false)
		g.audio.play("break", Vector2.ZERO)
		g.notify("The hatch is clear: a way into the back half", h.GOOD), {"r": 60.0}))
	_crews(s.tier_n())
	for p in [s.ramp_p + Vector2(110, 30), f.gap + Vector2(-20, -150), f.hatch + Vector2(130, -90), f.nest + Vector2(40, 120)]:
		h.boxes.append({"p": s.clear_spot(p), "used": false})
	for q in s.salvage_pts:
		q.done = false
		q.t = 0.0
	if sv == "survivors":
		_survivors()
	_animals(s.tier_n())
	s.objective.p = f.gap
	var what: String = {"recorder": "The flight recorder is right at the back.", "survivors": "The knocking comes from the crew quarters, right at the back.", "reactor": "The reactor is halfway along the back half, on the south side.",
		"salvage": "Anything on it that still shines is worth having."}[sv]
	h.say("Quartermaster Bell", str(s.site.name), "She broke in two. The front half is open to the sky, the back half is dark. %s Two crews are shooting at each other over her. They don't know you, and you don't have to be their problem." % what)

# ------------------------------------------------------------- the two crews

func _crews(tier: int):
	var a: Rect2 = f.front
	var mid := a.get_center()
	var n := 4 + tier
	for k in CREWS:
		var east: bool = k == "clan"
		var camp: Vector2 = f[k]
		for i in range(n):
			var post: Vector2
			if i == 0:
				post = camp + Vector2(0, 22)
			elif i == 1 and tier >= 2:
				post = camp + Vector2(70, 50)
			elif i == n - 1 and east and not s.map.get("yards", []).is_empty():
				post = s.map.yards[0]["in"][0]      # minding what they have carried off
			else:
				# either side of the bulkhead, where they can see each other through it
				var x: float = a.end.x - 60.0 - 70.0 * ((i - 1) / 2) if east else a.position.x + 190.0 + 60.0 * ((i - 1) / 2)
				post = Vector2(x, mid.y + (-34.0 if i % 2 == 0 else 38.0))
			post = s.clear_spot(post + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12)))
			var e: Dictionary = s.spawn_enemy(post, 0, "")
			if east:
				_clan(e)
			e.merge({"turned": true, "goal": post, "post": true, "crew": k, "state": "fight"}, true)
			if i == 0:
				e.name = str(CHIEF[k][int(h.m.seed) % 3])
				e.chief = true
				e.hp = float(e.hp) * 1.8
				e.max_hp = e.hp
				chief[k] = e
			(crew[k] as Array).append(e)

func _clan(e: Dictionary):
	var rf: Dictionary = g.ground.FOES.rust
	var td: Dictionary = s.td()
	e.merge({"rival": true, "model": str(rf.model), "hp": float(rf.hp) * float(td.hp), "dmg": float(rf.dmg) * float(td.dmg), "speed": float(rf.speed), "rate": float(rf.rate), "range": float(rf.range) * s.OPEN_RANGE, "name": "Clan salvager"}, true)
	e.max_hp = e.hp

func standing(k: String) -> int:
	var n := 0
	for e in crew[k]:
		if not e.dead and not e.get("surrendered", false):
			n += 1
	return n

func anger(k: String, why := ""):
	if bool(mad[k]):
		return
	mad[k] = true
	if side == k:
		side = ""
	for e in crew[k]:
		e.turned = false
	if s.life != null:
		s.life.roused(k)
	if standing(k) == 0:
		return
	g.audio.play("alert", Vector2.ZERO)
	var who: Dictionary = chief[k]
	var line := why if why != "" else ("Who's that? This wreck is ours! Put them down!" if k == "pirates" else "Hands off our salvage! Send them home!")
	h.say(str(who.name) if not who.dead else CREW_NAME[k], str(s.site.name), line, h.BAD, true)

func _join(k: String):
	side = k
	var other: String = CREWS[1 - CREWS.find(k)]
	h.say(str(chief[k].name), str(s.site.name), "A quarter of whatever they're paying you, and nobody here points a gun your way. Now help us with that lot." if k == "pirates"
		else "A quarter of your pay goes to the crew, and you can walk where you like. Those pirates won't be so polite.", h.GOOD)
	anger(other, "They've thrown in with the other lot! Shoot them too!")

func _notice(dt: float):
	var me: Vector2 = h.me()
	for k in CREWS:
		if bool(mad[k]) or side == k:
			continue
		var seen := false
		for e in crew[k]:
			if not e.dead and e.p.distance_to(me) < NOTICE_R * hidden() and s.los(e.p, me) and (s.life == null or s.life.looks(e, me)):
				seen = true
				break
		if seen and _by_chief(k):
			seen = false                 # they hear you out
		elif seen and noticed[k] < NOTICE_T * 0.4 and noticed[k] + dt * float(ease[k]) >= NOTICE_T * 0.4:
			g.notify("%s have seen you. Get out of sight, or go and talk to %s" % [CREW_NAME[k], str(chief[k].name)] if not chief[k].dead else "%s have seen you" % CREW_NAME[k], h.WARN)
		noticed[k] = clampf(float(noticed[k]) + (dt * float(ease[k]) if seen else -dt * 0.6), 0.0, NOTICE_T)
		if float(noticed[k]) >= NOTICE_T:
			anger(k)

func _by_chief(k: String) -> bool:
	return not chief[k].dead and h.me().distance_to(chief[k].p) < 150.0

## How well you can be seen where you stand.
func hidden() -> float:
	var me: Vector2 = h.me()
	if inside(me):
		return HIDE
	return HIDE if int(s.map.nat[Big.Gen.idx(Big.Gen.tile_of(me).x, Big.Gen.tile_of(me).y)]) == Big.Gen.NAT_GULLY else (1.15 if s.driving() else 1.0)

# ---------------------------------------------------------- who is in there

func _survivors():
	for i in range(3):
		var p: Vector2 = s.clear_spot(f.cabin + Vector2(-30 + 34 * i, 12 - 8 * (i % 2)))
		var a: Dictionary = h.person(p, h.Folk.make(["engineer", "medic", "overalls"][i], (int(h.m.seed) + i * 611) % 90000), {"st": "wait", "stay": true, "kneel": true, "n": i, "t": 0.0})
		var th: Dictionary = h.thing("man", p, MAN_HP * float(s.td().dmg), {"r": 8.0, "man": a, "pull": 1.25, "off": true})
		a.th = th
		folk.append(a)

## What has moved into the dark: the hunters of this world, or stalkers.
func _animals(tier: int):
	var hunt = s.fauna.hunt
	var kind: Array = hunt._hunter()
	if str(kind[0]) in ["", "ravager", "razorwing"] or tier == 1:
		kind = ["stalker", ""]
	var n := 2 + tier / 2 if kind[0] == "stalker" else 1 + tier / 4
	var r: Rect2 = f.back
	for i in range(n):
		# one by the way in, one between you and what you came for
		var den: Vector2 = f.nest if i % 2 == 0 else Vector2(r.position.x + r.size.x * 0.66, r.position.y + 110.0)
		s.fauna._add(str(kind[0]), str(kind[1]), den + Vector2(18 * i, 14 * i), 30.0)
		hunt.arm(s.fauna.beasts[-1])

func inside(p: Vector2) -> bool:
	return (f.back as Rect2).has_point(p)

func in_leak(p: Vector2) -> bool:
	return not leak_shut() and inside(p) and p.distance_to(f.reactor) < LEAK_R

func leak_shut() -> bool:
	return shut.all(func(x): return x)

# -------------------------------------------------------------------- step

func step(dt: float):
	if s.twist.get("rivals", []).is_empty():     # derelict.gd _target_of(): these two sides fight each other
		s.twist = {"k": "", "at": 0.0, "start": 0, "rivals": crew.clan}
	_notice(dt)
	_air(dt)
	_folk(dt)
	_parts(dt)
	_dark(dt)
	var me: Vector2 = h.me()
	if not told.has("dark") and inside(me):
		told.dark = true
		g.notify("No power in here, and something has moved in", h.WARN)
	if not told.has("one") and (standing("pirates") == 0) != (standing("clan") == 0) and side == "" and not mad.values().any(func(x): return x):
		told.one = true
		h.say("Quartermaster Bell", str(s.site.name), "%s have won their fight. They'll be tired, but they'll keep what they fought for." % CREW_NAME["clan" if standing("pirates") == 0 else "pirates"])
	if stage == "in" and _have():
		stage = "out"
		s.objective.p = s.ramp_p
		g.audio.play("contract", Vector2.ZERO, -6.0)
		g.notify("That's what they wanted: get back to your ship", h.GOOD)
		_late(s.tier_n())
	if _failed():
		return
	if stage == "out" and me.distance_to(s.ramp_p) < HOME_R and not s.leaving:
		_won()

## Word has got out: another boatload, and they know what you are carrying.
func _late(tier: int):
	var p: Vector2 = Dropships.spot(s, (f.gap as Vector2).lerp(s.ramp_p, 0.5), 200.0)
	Dropships.call_in(s, str(h.m.foe), 2 + tier, p, "", func(e): e.state = "fight")
	h.say("Quartermaster Bell", str(s.site.name), "Another boat just came down between you and your ship. They're not here for the scrap. They're here for you.", h.WARN)

func _have() -> bool:
	match sv:
		"recorder":
			return got
		"survivors":
			return freed and folk.all(func(a): return str(a.st) in ["follow", "dead"])
		"reactor":
			return leak_shut()
	return mine >= NEED or mine >= LEAST and _left() == 0

func _failed() -> bool:
	if sv == "survivors" and folk.all(func(a): return str(a.st) == "dead"):
		h.fail("Nobody got out of %s" % str(s.site.name))
		return true
	if sv == "salvage" and _left() == 0 and mine < LEAST:
		h.fail("The other crews cut the best of %s free first" % str(s.site.name))
		return true
	return false

func _left() -> int:
	return s.salvage_pts.filter(func(q): return not bool(q.done)).size()

func _air(dt: float):
	if in_leak(h.me()):
		if not told.has("leak"):
			told.leak = true
			g.notify("Leaking reactor: %d seconds of air. Step back to breathe" % int(AIR), h.BAD)
		air = maxf(0.0, air - dt)
		if air <= 0.0:
			s.hurt_player(LEAK_DMG * dt, f.reactor, true)
	else:
		air = minf(AIR, air + dt * 4.0)

func _parts(dt: float):
	var n := 0
	for q in s.salvage_pts:
		if bool(q.done) and not q.has("whose"):
			q.whose = "you"
		if str(q.get("whose", "")) == "you":
			n += 1
	mine = n
	if sv != "salvage":
		return
	var busy := false
	for k in CREWS:
		busy = busy or standing(k) > 0 and side != k
	if not busy:
		return
	cut_t -= dt
	if cut_t > 0.0:
		return
	cut_t = CUT_T
	for q in s.salvage_pts:
		if not bool(q.done) and float(q.t) <= 0.0 and h.me().distance_to(q.p) > 180.0 and not inside(q.p):
			q.done = true
			q.whose = "them"
			theirs += 1
			g.notify("The other crews have cut a part free: %s" % str(q.label), h.WARN)
			return

func _folk(dt: float):
	var me: Vector2 = h.me()
	var place := 0
	for a in folk:
		a.th.p = a.p
		a.th.off = str(a.st) != "follow"
		match str(a.st):
			"follow":
				place += 1
				var gap := 30.0 + 22.0 * place
				if a.p.distance_to(me) > gap:
					h.walk(a, me, 112.0 if a.p.distance_to(me) > gap + 40.0 else 80.0, dt)
				else:
					a.moving = false
					a.goal = Vector2.INF
			"down":
				a.t = float(a.t) - dt
				if float(a.t) <= 0.0:
					a.st = "dead"
					g.notify("One of the survivors has died", h.BAD)

func lost(th: Dictionary, _from: Vector2):
	var a: Dictionary = th.man
	a.st = "down"
	a.down = true
	a.t = DOWN_T
	a.moving = false
	g.notify("A survivor is hurt: get to them", h.BAD)

func _won():
	var note := ""
	var share := 1.0
	match sv:
		"recorder":
			note = "the flight recorder is home"
		"survivors":
			var n := folk.filter(func(a): return str(a.st) == "follow").size()
			share = 0.4 + 0.6 * n / 3.0
			h.m.lived = n
			note = "%d of 3 survivors home" % n
		"reactor":
			note = "the reactor is safe"
		"salvage":
			share = 0.4 + 0.6 * minf(1.0, mine / float(NEED))
			note = "%d parts cut free" % mine
	if side != "" and standing(side) > 0:
		share *= 1.0 - CUT
		note += ", less %s's quarter" % str(chief[side].name)
	h.m.reward = g.pay.tidy(float(h.m.reward) * share)
	h.say("Quartermaster Bell", str(s.site.name), "You're back in one piece, which is more than she is. Well done.")
	h.finish(note)

# ------------------------------------------------------- what the hub asks

func guard(e: Dictionary, by_you: bool) -> float:
	if not e.has("crew"):
		return 1.0
	if by_you:
		anger(str(e.crew), "You picked the wrong wreck to shoot at us over!" if side != str(e.crew) else "Turncoat! Shoot them!")
		return 1.0
	return SOFT

## Once a crew is after you: the furrow and the dark hide you from it.
func sight() -> float:
	return hidden() if mad.values().any(func(x): return x) else 1.0

func rise(p: Vector2) -> float:
	return Big.rise(s.map, p)

func heavies() -> Array:
	return works

func shot(_b: Dictionary, _q: Vector2):
	pass

func blast(_p: Vector2, _r: float, _dmg: float):
	pass

func strike() -> bool:
	return false

func pace() -> float:
	return 0.88 if got and stage == "out" else 1.0

func lift() -> float:
	return 0.0

func lean() -> Vector2:
	return Vector2.ZERO

func _hunted() -> bool:
	for k in CREWS:
		if bool(mad[k]) and (crew[k] as Array).any(func(e): return not e.dead and e.p.distance_to(h.me()) < 560.0):
			return true
	return false

func heat() -> float:
	if _hunted() and not inside(h.me()):
		return 2.4
	return 0.0 if inside(h.me()) else 1.0

func leaving() -> String:
	return "" if stage == "in" and mine == 0 and not freed and not shut.has(true) else "You took off without what they sent you for"

# ---------------------------------------------------------- near, use, text

func near() -> Dictionary:
	var me: Vector2 = h.me()
	var k: String = h.key()
	for a in folk:
		if str(a.st) == "down" and me.distance_to(a.p) < 40.0:
			return {"do": "help", "at": a.p, "ref": a, "text": "%s Help them up  (%d s left)" % [k, int(a.t)]}
	var w: Dictionary = h.by_hand()
	if not w.is_empty() and not inside(me):
		return w
	w = h.box_near()
	if not w.is_empty():
		return w
	for q in CREWS:
		var c: Dictionary = chief[q]
		if side == "" and not bool(mad[q]) and not c.dead and me.distance_to(c.p) < TALK_R:
			return {"do": "side", "at": c.p, "ref": q, "text": "%s Side with %s for a quarter of your pay" % [k, "the pirates" if q == "pirates" else "the Clan salvagers"]}
	match sv:
		"recorder":
			if not got and me.distance_to(f.recorder) < 40.0:
				return {"do": "pry", "at": f.recorder, "text": "%s Unbolt the flight recorder" % k}
		"survivors":
			if not freed and me.distance_to(f.cabin) < 72.0:
				return {"do": "door", "at": f.cabin, "text": "%s Get them out from under the bunks" % k}
		"reactor":
			for i in range(3):
				if not bool(shut[i]) and me.distance_to(f.valves[i]) < 36.0:
					return {"do": "valve", "at": f.valves[i], "ref": i, "text": "%s Close the valve  (%d s)" % [k, int(VALVE_T)]}
	return {}

func use(what: String, ref):
	match what:
		"heavy":
			h.take_on(ref)
		"box":
			h.open_box(ref)
		"side":
			_join(str(ref))
		"pry":
			h.hold("pry", f.recorder, PRY_T, "Unbolting the recorder", func(): got = true, 46.0, "cut")
		"door":
			h.hold("door", h.me(), DOOR_T, "Freeing them", _free)
		"valve":
			h.hold("valve", f.valves[ref], VALVE_T, "Closing the valve", func():
				shut[ref] = true
				g.audio.play("clamp", Vector2.ZERO)
				g.notify("The reactor is shut down: the air is clearing" if leak_shut() else "Valve closed: %d to go" % shut.count(false), h.GOOD))
		"help":
			h.hold("help", ref.p, 2.2, "Helping them up", func():
				if str(ref.st) == "down":
					ref.st = "follow"
					ref.down = false
					ref.goal = Vector2.INF
					ref.th.hp = float(ref.th.max) * 0.5)

func _free():
	freed = true
	for a in folk:
		a.st = "follow"
		a.kneel = false
		a.goal = Vector2.INF
	h.say("Second officer Amari", str(s.site.name), "Three of us. The rest were up front. We can walk, just don't leave us in the dark.")

func text() -> String:
	if stage == "out":
		return "Get the survivors to your ship" if sv == "survivors" else "Get back to your ship"
	match sv:
		"recorder":
			return "Find the flight recorder, at the far end of the back half"
		"survivors":
			return "Find the survivors, at the far end of the back half"
		"reactor":
			return "Close the reactor's three valves: %d of 3" % shut.count(true)
	return "Cut five good parts free: %d of %d, %d left on her" % [mine, NEED, _left()]

func hud() -> Array:
	var out: Array = []
	if in_leak(h.me()) or air < AIR - 0.5:
		out.append(["Air %d s%s" % [ceili(air), "  ·  get out of the leak!" if air < 10.0 and in_leak(h.me()) else ""], h.BAD if air < 10.0 else h.WARN])
	if side != "":
		out.append(["With %s: %d standing" % ["the pirates" if side == "pirates" else "the Clan salvagers", standing(side)], h.GOOD])
	for k in CREWS:
		if standing(k) == 0:
			continue
		if bool(mad[k]):
			out.append(["%s are after you: %d" % [CREW_NAME[k], standing(k)], h.BAD])
		elif side != k and float(noticed[k]) > 0.3:
			out.append(["%s see you  %d%%" % [CREW_NAME[k], int(100.0 * float(noticed[k]) / NOTICE_T)], h.WARN])
	if sv == "survivors" and freed:
		var n := folk.filter(func(a): return str(a.st) != "dead").size()
		var hurt := folk.filter(func(a): return str(a.st) == "down").size()
		out.append(["Survivors: %d of 3%s" % [n, "  ·  %d hurt, help them up" % hurt if hurt > 0 else ""], h.GOOD if n == 3 and hurt == 0 else h.WARN])
	if sv == "salvage" and theirs > 0:
		out.append(["The other crews have cut %d free" % theirs, h.WARN])
	return out

# ------------------------------------------------------------ playtest bot

func bot_goal() -> Vector2:
	if not h.toil.is_empty():
		return h.me()
	if h.bot_box(420.0):
		return h.full_box()
	if stage == "out":
		return s.ramp_p
	for a in folk:
		if str(a.st) == "down":
			return a.p
	var me: Vector2 = h.me()
	if not inside(me) and not bool(works[0].done) and sv != "salvage":
		return works[0].p + Vector2(0, -20)
	match sv:
		"recorder":
			return f.recorder + Vector2(0, 26)
		"survivors":
			return f.cabin
		"reactor":
			if in_leak(me) and air < 8.0:
				told.breathe = true
			if told.has("breathe"):
				if air < AIR - 1.0:
					return (f.nest as Vector2) + Vector2(0, 60)
				told.erase("breathe")
			for i in range(3):
				if not bool(shut[i]):
					return f.valves[i] + Vector2(0, 16)
	var best: Vector2 = s.ramp_p
	var bd := INF
	for q in s.salvage_pts:
		if not bool(q.done) and me.distance_to(q.p) < bd:
			bd = me.distance_to(q.p)
			best = q.p
	return best

func bot_wants(what: String) -> bool:
	return what != "" and what != "side"

# ----------------------------------------------------------------- drawing

## The dark of the back half closes in as you step inside it.
func _dark(dt: float):
	var want := 1.0 if inside(h.me()) else 0.0
	if is_equal_approx(dim, want):
		return
	dim = move_toward(dim, want, dt * 2.2)
	var k := smoothstep(0.0, 1.0, dim)
	for m in [s.vox.material, s.terrain.live.material if s.terrain.get("live") != null else null]:
		if m == null:
			continue
		m.set_shader_parameter("room_lights", dim > 0.0)     # lamps shine where they stand (voxel.gdshader)
		m.set_shader_parameter("sun_power", lerpf(float(s.look.sun_power), 0.05, k))
		m.set_shader_parameter("amb_col", (s.look.amb_col as Color).lerp(Color(0.055, 0.06, 0.085), k))
		m.set_shader_parameter("fill_col", (s.look.fill_col as Color).lerp(Color(0.09, 0.1, 0.14), k))

func draw(v):
	var t: float = s.t
	var r: Rect2 = f.back
	var inn := inside(h.me()) or dim > 0.6
	if dim > 0.0:
		_suit_light(v)
	h.draw_boxes(v)
	# floors first: nothing stands under them
	for p in f.plates:
		if s.visible_at(p[0], 60.0):
			v.put("vx_dw_deck_%d" % int(p[1]), p[0], 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(p[0]) - 4.0, -500.0 + (p[0] as Vector2).y * 0.001)
	if inn:
		for p in f.floor:
			if s.visible_at(p[0], 60.0):
				v.put("vx_dw_deck_%d" % int(p[1]), p[0], 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(p[0]) - 4.0, -500.0 + (p[0] as Vector2).y * 0.001)
		for pr in f.inside:
			var p: Vector2 = pr[1]
			if s.visible_at(p, 90.0):
				v.put(str(pr[0]), p, float(pr[2]), 1.0, Color(0, 0, 0, 1), s.ground_lift(p), float(pr[3]) if pr.size() > 3 else p.y)
		_works(v, t)
	else:
		for pr in f.inside:                  # the foot of its side, dug into the ground
			var p: Vector2 = pr[1]
			if str(pr[0]).begins_with("vx_dw_low") and s.visible_at(p, 90.0):
				v.put(str(pr[0]), p + Vector2(0, 6), 0.0, 1.0, Color(0, 0, 0, 1), s.site_lift(p), p.y)
		for q in f.roof:
			if s.visible_at(q[1], 260.0):
				v.put("vx_dw_roof_%d" % int(q[0]), q[1], 0.0, 1.0, Color(0, 0, 0, 1), s.site_lift(q[1]), r.end.y + 14.0)
	var w: Dictionary = works[0]
	if s.visible_at(f.hatch, 100.0):
		var hp: Vector2 = (f.hatch as Vector2) + Vector2(0, -12)
		v.put("vx_dw_heap_%d" % (2 if bool(w.done) else (1 if float(w.k) > 0.45 else 0)), hp, 0.0, 1.0, Color(0, 0, 0, 1), s.site_lift(hp), hp.y)
		h.lamp(v, hp + Vector2(0, -20), 40.0, 80.0, Color(1.0, 0.7, 0.35), 0.6)
	if s.visible_at(f.vent, 90.0) and not leak_shut():
		h.lamp(v, f.vent, 26.0, 120.0, Color(0.85, 0.35, 1.0), 0.8 + 0.25 * sin(t * 6.0))
		if rng.randf() < 0.08:
			s.acts.smoke(f.vent, 12.0, 1.2)
	for q in s.salvage_pts:
		if not bool(q.done) and s.visible_at(q.p, 30.0) and (not inside(q.p) or inn):
			var z: float = s.ground_lift(q.p)
			v.put("vx_sh_part_cutter" if v.has_sprite("vx_sh_part_cutter") else "vx_dw_chunk_0", q.p, 0.4, 0.8, Color(0, 0, 0.12 + 0.1 * sin(t * 4.0), 1), z + 2.0, q.p.y)
	for k in CREWS:
		var c: Dictionary = chief[k]
		if side == "" and not bool(mad[k]) and not c.dead and s.visible_at(c.p, 30.0):
			h.mark(v, "vx_fx_spark", c.p, 52.0, 0.5)

## Your suit light in the dark: a pool round you and one ahead. A picture holds
## only a few lights (Voxel.MAX_LIGHTS), so those outside give up their places.
func _suit_light(v):
	var me: Vector2 = h.me()
	v.lights = v.lights.filter(func(l): return (l[0] as Vector2).distance_to(me) < 160.0)
	var fwd: Vector2 = s.aim.normalized() if s.aim.length() > 0.1 else Vector2.from_angle(float(s.player.face))
	for k in [[0.0, 120.0, 0.9], [70.0, 130.0, 1.0], [160.0, 150.0, 0.8]]:
		var q: Vector2 = me + (fwd * float(k[0]) if float(k[0]) > 0.0 else Vector2(0, 26))
		h.lamp(v, q, 34.0, float(k[1]), Color(0.92, 0.96, 1.0), float(k[2]) * dim)

func _works(v, t: float):
	var on := not leak_shut()
	var p: Vector2 = f.reactor
	var z: float = s.ground_lift(p)
	v.put("vx_dw_reactor" + ("" if on else "_off"), p, 0.0, 1.0, Color(0, 0, 0, 1), z, p.y + 24.0)
	if on:
		Energy.orb(v, p + Vector2(0, 4), 15.0 + 2.0 * sin(t * 5.0), v.energy(Color(0.85, 0.35, 1.0)), t, z + 46.0, p.y + 26.0)
		h.lamp(v, p, 40.0, 210.0, Color(0.8, 0.35, 1.0), 1.1 + 0.3 * sin(t * 7.0))
		if rng.randf() < 0.12:
			s.acts.smoke(p + Vector2(rng.randf_range(-60, 60), rng.randf_range(-40, 40)), 8.0, 1.4)
	for i in range(3):
		var q: Vector2 = f.valves[i]
		v.put("vx_dw_valve", q, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(q), q.y)
		h.lamp(v, q, 34.0, 46.0, Color(0.4, 1.0, 0.6) if bool(shut[i]) else Color(1.0, 0.35, 0.2), 0.8)
	if not got:
		v.put("vx_dw_recorder", f.recorder, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(f.recorder), f.recorder.y)
		h.lamp(v, f.recorder, 30.0, 70.0, Color(1.0, 0.5, 0.2), 1.1 if fmod(t, 1.4) < 0.4 else 0.2)
	if sv == "survivors" and not freed:
		h.lamp(v, f.cabin, 24.0, 60.0, Color(1.0, 0.8, 0.5), 0.7)

func fx():
	var w: Dictionary = works[0]
	if not bool(w.done) and float(w.k) > 0.0 and s.visible_at(w.p, 40.0):
		h.ring(w.p, float(w.k), h.TEAL, 18.0)
	for a in folk:
		if str(a.st) == "down" and s.visible_at(a.p, 30.0):
			h.ring(a.p, float(a.t) / DOWN_T, h.BAD)

func over_hud():
	h.label_boxes()
	if not inside(h.me()):
		if s.visible_at(f.hatch, 60.0) and not bool(works[0].done):
			h.label((f.hatch as Vector2) + Vector2(0, -20), "A hatch under the wreckage", h.TEAL, 56.0)
		for k in CREWS:
			var c: Dictionary = chief[k]
			if side == "" and not bool(mad[k]) and not c.dead and s.visible_at(c.p, 30.0):
				h.label(c.p, str(c.name), h.TEAL, 66.0)
