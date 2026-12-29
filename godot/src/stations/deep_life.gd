extends "res://src/stations/site_life.gd"
## Life in the big places in space: what the prison ship (hulk_life.gd), the
## refinery (works_life.gd) and the Vharr nest (nest_life.gd) share. Each place's
## make_life() says which it gets; the hooks are site_life.gd's.
##
##   places    `wants()`: [kind, rooms by name, how many sit there]. Put down like
##             the rest of the furniture there: off its ways, controls and doors
##   people    the nearest of those on foot take the seats, and stay in their own
##             part of the place. EXTRA more are off duty
##   workers   {title, ask, ...} with `ends` (they carry between two spots) or `rock`
##             and `does` (at work on something). help(a) says what one does for
##             you; those who are `tied` have to be cut loose first
##
## Whoever is out of uniform (e.street) is drawn here too: draw_street().

const DeepSite := preload("res://src/stations/deep_site.gd")
const OFF := 44.0                # nobody's place is this near something you use
const LONG := 45.0               # s before they give up on a way that is shut
const FAR := 2400.0              # and the furthest they go to do something for you
const CALL_GAP := 12.0

var extra := EXTRA
var call_t := 3.0
var given := {}                  # what the workers have done for you

func _begin():
	theme = "deep"
	watch = str(s.mission.get("watch", ["late", "supper", "idle"][rng.randi() % 3]))
	roam = ROAM
	_place_all()
	_workers()
	_people()

## [kind, [room names, the best first], most seats]
func wants() -> Array:
	return []

func _place_all():
	for w in wants():
		var l: Array = w[1].filter(func(nm): return s.names.has(nm))
		l.sort_custom(func(a, b): return int(used.get(a, 0)) < int(used.get(b, 0)))
		for half: Vector2 in [_half(str(w[0]))] + ([TIGHT[w[0]]] if TIGHT.has(w[0]) else []):
			var hit := false
			for nm in l:
				var i: int = s.names.find(nm)
				var p := spot(i, half)
				if p == Vector2.INF:
					continue
				var had: int = s.covers.size()
				var n := _build(str(w[0]), p, half == TIGHT.get(w[0]))
				n.half = half
				n.room = i
				n.most = int(w[2])
				used[nm] = int(used.get(nm, 0)) + 1
				_mark(had)
				hit = true
				break
			if hit:
				break

func _half(k: String) -> Vector2:
	return HALF.get(k, Vector2(34, 32))

## Ways go round what has been put down since.
func _mark(had: int):
	for r in s.covers.slice(had):
		s.patch((r as Rect2).grow(12.0))

func _build(k: String, p: Vector2, small := false) -> Dictionary:
	if k != "supper":
		return super(k, p, small)
	_put("vx_pt_table", p, 0.0, Vector2(18, 16))
	var seats := [[Vector2(-20, 0), 0.0, "eat"], [Vector2(20, 0), PI, "eat"], [Vector2(0, -19), PI * 0.5, "eat"]]
	for q in seats:
		_put("vx_pt_stool", p + (q[0] as Vector2), 0.0, Vector2.ZERO, -0.3)
	lamps.append(p + Vector2(0, 4))
	s.lamps.append(p + Vector2(0, 4))
	return nook(k, p, seats)

# --------------------------------------------------------- where there is room

func bad(_p: Vector2) -> bool:
	return false

## Free floor in room i for something this big; near `want`, if there is one.
func spot(i: int, half: Vector2, want := Vector2.INF, far := 240.0) -> Vector2:
	for k in range(160):
		var p: Vector2 = s._in_place(i) + Vector2(rng.randf_range(-10, 10), rng.randf_range(-10, 10))
		if want != Vector2.INF and p.distance_to(want) > far:
			continue
		if clear(p, half, i):
			return p
	return Vector2.INF

func clear(p: Vector2, half: Vector2, i: int) -> bool:
	if not s.free_at(p, half * 2.0, str(s.names[i]), 6.0) or bad(p):
		return false
	var box := Rect2(p - half, half * 2.0)
	for u in s.uses:
		if box.grow(OFF).has_point(u.p):
			return false
	if box.grow(DOOR_R * 0.5).has_point(s.hatch) or s.crates.any(func(c): return box.grow(22.0).has_point(c.p)):
		return false
	for l in s.lanes:
		if box.grow(15.0).has_point(Geometry2D.get_closest_point_to_segment(p, l[0], l[1])):
			return false
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		if s.blocked(p + half * q, 6.0):
			return false
	return not nooks.any(func(n): return box.grow(14.0).intersects(Rect2(n.p - n.half, n.half * 2.0))) and walks(p)

## Can somebody walk from here to the way out?
func walks(p: Vector2) -> bool:
	return way(p, s.hatch) < INF

## How far it is on foot.
func way(p: Vector2, to: Vector2) -> float:
	var a: Vector2i = s.open_tile(p)
	var b: Vector2i = s.open_tile(to)
	var n: int = s.walk_astar.get_id_path(a, b).size() if a.x >= 0 and b.x >= 0 else 0
	return n * DeepSite.NAV if n > 0 else INF

## Of these, the one `a` gets to first; {} when they are all too far to be any help.
func handy(a: Dictionary, l: Array) -> Dictionary:
	var best := {}
	var bd := FAR
	for u in l:
		var d := way(a.p, u.p)
		if d < bd:
			bd = d
			best = u
	return best

# ------------------------------------------------------------------- people

## Whose seats are these to take?
func may(e: Dictionary, n: Dictionary) -> bool:
	return int(e.room) == int(n.room)

func dress(_e: Dictionary):
	pass

func _people():
	var all: Array = nooks.filter(func(n): return not (n.seats as Array).is_empty())
	var spare_n := extra
	for n in all:
		var free: Array = n.seats.slice(0, int(n.get("most", 2)))
		var guards: Array = s.enemies.filter(func(e): return _able(e) and not e.has("life") and may(e, n))
		if not guards.is_empty() and all.find(n) % 2 == 0:
			guards.pop_back()                    # somebody stays on their feet
		var who: Array = guards.slice(0, free.size())
		while who.size() < free.size() and spare_n > 0 and int(n.room) in _spare_rooms():
			var e: Dictionary = s.spawn_enemy(n.p, int(n.room), "")
			e.merge({"brood": "", "bot": "", "wr": "", "co": "", "notice": 0.0}, true)
			dress(e)
			who.append(e)
			spare_n -= 1
		if who.size() < mini(int(LEAST.get(str(n.k), 1)), free.size()):
			who = []                         # nobody plays or chats alone
		for i in range(who.size()):
			settle(who[i], free[i])
	# whoever was made for a seat and has none goes on their rounds from there
	for e in s.enemies:
		if not e.has("life") and s.blocked(e.p, 6.0) and str(e.role) != "drone" and not e.has("heart"):
			e.p = s.clear_spot(e.p)

## Where those off duty may be: not where a job counts heads.
func _spare_rooms() -> Array:
	return range(s.names.size())

## Up from a seat close in at a table, and clear of it.
func leave(e: Dictionary):
	var sat: bool = doing(e) != ""
	super(e)
	if sat and s.blocked(e.p, 6.0):
		e.p = s.clear_spot(e.p)

func dog(near_to: Array):
	var of: Array = s.enemies.filter(func(e): return _able(e) and not e.has("life") and str(s.names[int(e.room)]) in near_to and e.p.distance_to(s.hatch) > DOOR_R + 160.0)
	if of.is_empty() or s.tier_n() < 2 and rng.randf() < 0.5:
		return
	var e := hound(s.clear_spot(of[0].p + Vector2(18, 8)), of[0])
	e.notice = 0.0
	e.room = of[0].room

## They keep to their own part of the ship: a wing is counted by who is in it.
func idle(e: Dictionary, sp: float, dt: float) -> bool:
	if e.has("life") and bool(e.life.there) and str(e.life.seat.do) != "sleep" and float(e.life.t) <= dt:
		var to := free_seats().filter(func(o): return str(o.do) != "sleep" and str(o.nook) != str(e.life.seat.nook) and (o.p as Vector2).distance_to(e.p) < roam \
				and nooks.any(func(n): return o in n.seats and may(e, n)))
		e.life.t = rng.randf_range(STAY[0], STAY[1])
		if on and not to.is_empty():
			settle(e, to[rng.randi() % to.size()], false)
	return super(e, sp, dt)

# ------------------------------------------------------------------ workers

func hand(p: Vector2, job: String, title: String, more := {}) -> Dictionary:
	var n := workers.size()
	var sd := int(s.mission.get("seed", 7))
	var a := {"p": p, "at": p, "face": rng.randf() * TAU, "walk": 0.0, "moving": false, "arms": "", "folk": Folk.make(job, sd % 7919 + n * 53), "title": title, "ask": "Speak to them",
		"temper": TEMPER[(n + sd) % TEMPER.size()], "mood": "", "t": rng.randf() * 4.0, "leg": 0, "late": 0.0}
	a.merge(more, true)
	workers.append(a)
	return a

## One who carries things between two spots; {} when there is no room for it.
func hauler(rooms_: Array, job: String, title: String, pile := "vx_int_clut_sacks") -> Dictionary:
	var ends: Array = []
	for nm in rooms_:
		if s.names.has(nm) and ends.size() < 2:
			for k in range(4):
				var p := spot(s.names.find(nm), Vector2(17, 17))
				if p != Vector2.INF and (ends.is_empty() or p.distance_to(ends[0]) > 90.0):
					ends.append(p)
					nooks.append({"k": "pile", "p": p, "half": Vector2(17, 17), "seats": [], "room": s.names.find(nm)})
					break
	if ends.size() < 2:
		return {}
	for p in ends:
		_put(pile, p + Vector2(0, -15))
	return hand(ends[0], job, title, {"ends": ends})

func _toil(a: Dictionary, dt: float):
	a.t = float(a.t) + dt
	if a.has("tied"):
		return
	if a.has("ends"):
		var to: Vector2 = a.ends[int(a.leg)]
		if (a.p as Vector2).distance_to(to) > 14.0 and not a.get("there", false):
			a.arms = "carry" if int(a.leg) == 1 else ""
			s.walk_path(a, to, 42.0, dt)
			if float(a.t) < LONG:
				return
		if not a.get("there", false):
			a.there = true
			a.t = 0.0
		face_to(a, to + Vector2(0, -16), dt)
		a.arms = _hands(a, "reach", 1.4)
		if float(a.t) > 3.0:
			a.there = false
			a.t = 0.0
			a.leg = 1 - int(a.leg)
		return
	if (a.p as Vector2).distance_to(a.at) > 10.0:
		a.arms = ""
		s.walk_path(a, a.at, 42.0, dt)
		return
	face_to(a, a.get("rock", a.p + Vector2(0, -20)), dt)
	var on_it: bool = fmod(float(a.t) + float(a.folk.seed % 7), 15.0) < 11.0
	a.arms = _hands(a, str(a.get("does", "hammer")), 1.9) if on_it else _hands(a, "rub", 2.0)

## A pose with two beats, or the nearest these clothes have.
func _hands(a: Dictionary, k: String, pace: float) -> String:
	for q in [k, "type"]:
		if s.vox.has_sprite("vx_folk_%s_a_%s0" % [str(a.folk.job), q]):
			return "%s%d" % [q, int(float(a.t) * pace) % 2]
	return "fold"

func _worker(a: Dictionary, war: bool, dt: float):
	if a.has("tied"):
		a.moving = false
		a.kneel = true
		if (a.p as Vector2).distance_to(s.player.p) < 130.0:
			face_to(a, s.player.p, dt)
		return
	super(a, war, dt)

func _panic(a: Dictionary):
	super(a)
	a.late = 0.0
	a.there = false

func _flee(a: Dictionary, dt: float):
	a.late = float(a.late) + dt
	if float(a.late) > LONG:             # a gate has come down in the way
		a.mood = "beg"
		return
	a.kneel = false
	a.arms = ""
	if go(a, s.hatch, 104.0, dt) or (a.p as Vector2).distance_to(s.hatch) < 46.0:
		a.gone = true
		lost += 1

func _calm(a: Dictionary, war: bool, dt: float):
	if not a.has("stay"):
		super(a, war, dt)

## What this one does for you: "" for nothing more, and they leave.
func help(_a: Dictionary) -> String:
	return ""

func ask(a: Dictionary):
	a.kneel = false
	a.arms = ""
	a.t = 0.0
	a.late = 0.0
	a.erase("tied")
	a.erase("stay")
	asked += 1
	var what := help(a)
	if what == "":
		a.mood = "run"
	else:
		a.mood = "gun"                   # foe_life.gd's word for "off to help"
		a.job = what
		given[what] = true

## Walks to `to` and works there for a moment. True when it is done.
func does(a: Dictionary, to: Vector2, it: Vector2, dt: float) -> bool:
	a.late = float(a.late) + dt
	if float(a.late) > LONG:
		a.mood = "run"
		a.late = 0.0
		return false
	if (a.p as Vector2).distance_to(to) > 16.0:
		s.walk_path(a, to, 78.0, dt)
		a.arms = ""
		a.t = 0.0
		return false
	face_to(a, it, dt)
	a.t = float(a.t) + dt
	a.arms = _hands(a, "reach", 2.4)
	if float(a.t) < 2.0:
		return false
	a.mood = "run"
	a.late = 0.0
	return true

func says(a: Dictionary, line: String):
	g.comms.say(str(a.title), str(s.mission.get("site", "Inside")), line, TEAL, false, true)

# ---------------------------------------------------------------- each frame

func step(dt: float):
	super(dt)
	if dt <= 0.0 or s.dead:
		return
	call_t -= dt
	if call_t <= 0.0:
		call_t = 1.0
		if _calls():
			call_t = CALL_GAP

const HELP := ["Over here! Please!", "Is somebody there? Over here!", "Don't leave us here!"]

## Whoever waits to be freed hears you coming. True: somebody spoke up.
func _calls() -> bool:
	for u in s.uses:
		if str(u.k) == "free" and not bool(u.shut) and not called.has(u.name) and s.player.p.distance_to(u.p) < 190.0:
			called[u.name] = true
			g.notify("%s: \"%s\"" % [str(u.name), HELP[called.size() % HELP.size()]], TEAL)
			return true
	return false

func near() -> bool:
	var me: Vector2 = s.player.p
	for a in workers:
		var d: float = me.distance_to(a.p)
		if a.has("gone") or d > 34.0 or not (str(a.mood) in ["", "hide", "beg"]):
			continue
		if s.uses.any(func(u): return me.distance_to(u.p) < maxf(d, 30.0) and s.can_use(u)):
			continue                     # the controls first
		s.near = {"kind": "life", "do": "worker", "ref": a}
		s.prompt = g.controls.prompt("interact") + " " + ("Cut them loose" if a.has("tied") else str(a.ask))
		return true
	return false

func can_douse() -> bool:
	return false

# ------------------------------------------------------------------ drawing

const HANDS := {"cards": "slate0", "warm": "work0", "sit": "sit", "work": "type"}

## Somebody in ordinary clothes at whatever they are up to. False: not at anything.
func draw_street(v, e: Dictionary, z: float) -> bool:
	var what := doing(e)
	if what == "" or str(e.state) != "patrol" and float(e.life.up) <= 0.2:
		return false
	var who: Dictionary = e.street
	var fl := 0.6 * float(e.hit)
	if what == "sleep" and str(e.state) == "patrol":
		v.put("vx_folk_%s_down" % str(who.job), e.p, float(e.face), 1.0, Folk.Wardrobe.cloth(int(who.cloth), fl), z + float(e.life.seat.z), e.p.y + 1.0)
		return true
	var tt: float = s.t + float(e.life.ph)
	var arms := str(HANDS.get(what, ""))
	match what:
		"eat":
			arms = "eat%d" % (1 if fmod(tt, 3.1) < 0.9 else 0)
		"talk":
			arms = Folk.doing(who, "talk", tt)
	if str(e.state) != "patrol":
		arms = "sit"
	Folk.draw(v, who, e.p, float(e.face), z, e.p.y + 0.1, 0.0, false, arms, "sit" if LOW.get(what, "") == "sit" else "", 0.0, fl)
	return true

func _draw_worker(v, a: Dictionary):
	if not a.has("tied"):
		super(v, a)
		return
	Folk.draw(v, a.folk, a.p, float(a.face), s.ground_lift(a.p), a.p.y + 0.1, 0.0, false, "bound", "kneel", 0.0, 0.0, 1.0)
