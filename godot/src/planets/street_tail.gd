extends RefCounted
## Tail the mark (street_jobs.gd type "tail"). Three stages:
##
##   find     you know three things about them. Others in the market share
##            two of the three; look closely at someone to be sure. A wrong
##            guess makes the real one a little more careful.
##   follow   keep them in sight without being noticed. Too close, running,
##            or in plain view when they look round makes them wary; standing
##            still at a stall or among people hides you, and so does
##            ducking behind a planter (slide in behind it). They stop, look
##            back, take the stairs, and may take the train.
##   meet     they talk to someone in a quiet corner. Stay back, stand still
##            and record it.
##
## Fully wary, they run: the job turns into a chase for less pay.
## Variations (m.sv): "ambush" (they knew, and lead you into it), "split"
## (two of them part and only one has the case), "rival" (someone else is
## following them, badly).

const T := 24.0
const CLOTHS := {0: "red", 2: "amber", 4: "green", 5: "teal", 7: "blue", 9: "purple", 15: "cream", 19: "yellow"}
const COATS := {"coat": "long coat", "hoodie": "hooded top", "jacket": "jacket", "bomber": "bomber jacket", "puffer": "padded coat", "poncho": "poncho", "kaftan": "kaftan"}
const HATS := {"hardhat": "a hard hat", "stetson": "a wide-brimmed hat", "beanie": "a wool hat", "bandana": "a bandana", "goggle": "goggles", "headset": "a headset"}
const BOTS := {"vx_bot_glim": "a hovering bot at their heel", "vx_bot_tink": "a little walking bot at their heel", "vx_bot_rollo": "a rolling bot at their heel"}
const WALK := 62.0
const CLOSE := 105.0             # nearer than this and they feel you there
const FAR := 440.0               # further and you have lost sight of them
const HAZE_FAR := 330.0          # a furnace city's heat haze
const LOOK_R := 330.0
const LOSE_T := 15.0
const LOOK_T := 1.5
const REC_NEAR := 95.0
const REC_FAR := 330.0
const REC_T := 6.0
const MEET_T := 55.0
const PEER_R := 58.0
const SPOOK_PAY := 0.6
const AMBUSH_PAY := 1.15
const RIDE_T := 5.0
const RIDE_MAX := 45.0
const LINES := ["You're late.", "You weren't followed?", "Keep your voice down."]
const LOW_K := 0.4               # how much of you they notice over something low
const LOW_NEAR := 90.0           # and how close to you it has to be
const FRONTS := ["the noodle bar", "the armour shop", "the pharmacy", "the fountain"]

var h                            # street_jobs.gd
var s
var stage := "find"
var clues := {}                  # {cloth, coat, hat, bot}
var mark := {}
var others: Array = []           # people who share two of the three
var wary := 0.0
var lost_t := 0.0
var plan: Array = []             # what the mark does next: [{k, ...}]
var step_t := 0.0
var look_t := 0.0                # > 0: looking round
var next_look := 8.0
var where := Vector2.ZERO        # where they were last seen
var hood := Vector2.ZERO         # the part of the market to look in
var contact := {}
var place := Vector2.ZERO        # where they meet
var rec := 0.0
var recording := false
var meet_t := 0.0
var rival := {}
var twin := {}
var still := 0.0
var ambush := false
var split_done := false
var ride := {}

func _init(hub):
	h = hub
	s = h.s

func start():
	var r: RandomNumberGenerator = h.rng
	clues = {"cloth": CLOTHS.keys()[r.randi() % CLOTHS.size()], "coat": COATS.keys()[r.randi() % COATS.size()], "hat": HATS.keys()[r.randi() % HATS.size()], "bot": BOTS.keys()[r.randi() % BOTS.size()]}
	var mk: Rect2 = h.area("market")
	# two neighbouring crowds in the middle of the canyon
	var zones: Array = s.map.npc_zones.filter(func(z): return mk.has_point(z.get_center()) and z.size.x > 100.0 and z.get_center().y > mk.position.y + 26.0 * T and z.get_center().y < mk.position.y + 96.0 * T)
	if zones.is_empty():
		zones = [mk]
	var z0: Rect2 = zones[r.randi() % zones.size()]
	hood = z0.get_center()
	zones.sort_custom(func(a, b): return a.get_center().distance_to(hood) < b.get_center().distance_to(hood))
	var near: Array = zones.slice(0, 3)
	mark = _body(near[r.randi() % near.size()], true, true, true)
	mark["aloof"] = true
	var n: int = 4 + mini(4, s.tier_n())
	for k in range(n):
		var o := _body(near[k % near.size()], k % 3 != 0, k % 3 != 1, k % 3 != 2)
		others.append(o)
	s.objective = {"kind": "street", "p": hood, "done": false, "taken": false}

func _body(z: Rect2, a: bool, b: bool, c: bool) -> Dictionary:
	var r: RandomNumberGenerator = h.rng
	var p: Vector2 = h.nav.spot(z.grow(T), r)
	if p == Vector2.INF:
		p = h.nav.at(h.nav.near(z.get_center(), 12))
	var cloth: int = clues.cloth if a else _else(CLOTHS.keys(), clues.cloth)
	var coat: String = clues.coat if a or r.randf() < 0.3 else _else(COATS.keys(), clues.coat)
	var who: Dictionary = h.Folk.make(coat, r.randi() % 100000, cloth)
	var hat: String = clues.hat if b else _else(HATS.keys(), clues.hat)
	who.head = hat + str(r.randi() % int(h.Folk.HATTED[hat]))
	var out: Dictionary = h.person(p, who, {"zone": z, "wait": r.randf_range(0.0, 5.0), "clue": [a, b, c]})
	if c:
		out["bot"] = clues.bot
	elif r.randf() < 0.5:
		out["bot"] = _else(BOTS.keys(), clues.bot)
	return out

func _else(l: Array, not_this):
	var rest := l.filter(func(x): return x != not_this)
	return rest[h.rng.randi() % rest.size()]

func clue_text() -> String:
	return "a %s %s, %s, %s" % [str(CLOTHS[clues.cloth]), str(COATS[clues.coat]), str(HATS[clues.hat]), str(BOTS[clues.bot])]

func far() -> float:
	return HAZE_FAR if h.form == "crater" else FAR

func heat() -> float:
	return 1.0 if stage != "find" and wary < 0.6 else (2.0 if wary >= 0.6 else 0.0)

func pace() -> float:
	return 1.0

func shot(_b: Dictionary, _q: Vector2):
	pass

func strike() -> bool:
	return false

# -------------------------------------------------------------------- step

func step(dt: float):
	still = still + dt if not s.player.moving and s.player.roll <= 0.0 else 0.0
	for o in others:
		_mill(o, dt)
	match stage:
		"find":
			_mill(mark, dt)
			s.objective.p = hood
		"follow":
			_follow(dt)
		"meet":
			_meet(dt)
		"ambush":
			if h.foes() == 0 and s.alive() == 0:
				stage = "beaten"
				h.say("The mark", str(s.site.name), "All right! All right. Take the recorder. I never saw you.")
				s.objective.p = mark.p
		"told":
			_told()

## Shopping: from one place in their crowd to the next.
func _mill(o: Dictionary, dt: float):
	o.wait = float(o.wait) - dt
	o.moving = false
	if float(o.wait) > 0.0:
		return
	if not o.has("to"):
		var to: Vector2 = h.nav.spot((o.zone as Rect2).grow(T), h.rng)
		o["to"] = to if to != Vector2.INF else o.p
	if h.walk(o, o.to, 38.0, dt):
		o.erase("to")
		o.wait = h.rng.randf_range(3.0, 9.0)

## There is something to slide in behind and duck.
func sought() -> bool:
	return stage in ["follow", "meet"]

## Are you just another face? Standing still at a stall, or among people, or
## down behind something low where they can't see you at all.
func hidden() -> bool:
	if s.tuck.hides(mark.p):
		return true
	if still < 0.35:
		return false
	var p: Vector2 = h.me()
	var n := 0
	for b in h.by:
		if b.p.distance_squared_to(p) < 4096.0:
			n += 1
	for o in others:
		if o.p.distance_squared_to(p) < 4096.0:
			n += 1
	if n >= 2:
		return true
	return s.stands.any(func(st): return st.p.distance_to(p) < 54.0) or s.kiosks.any(func(k): return k.p.distance_to(p) < 54.0)

## Is there something low close in front of you, between you and them? They see
## over it, but not much of you.
func _behind() -> bool:
	var p: Vector2 = h.me()
	var to: Vector2 = p + (mark.p - p).limit_length(LOW_NEAR)
	return s.covers.any(func(r): return (r as Rect2).get_center().distance_squared_to(p) < 14400.0 and h.Rows.crosses(r, p, to))

func _follow(dt: float):
	if not ride.is_empty():
		_train(dt)
		return
	var d: float = mark.p.distance_to(h.me())
	var see: bool = d < far() and s.los(h.me(), mark.p) and s.ride.is_empty()
	var hid := hidden()
	if look_t > 0.0:
		look_t -= dt
		mark.moving = false
		mark["eyes"] = h.me()
		if look_t < LOOK_T - 0.45:          # the head goes round first
			h.face_to(mark, h.me() if d < LOOK_R + 80.0 else mark.p - Vector2.from_angle(float(mark.back)) * 50.0, dt)
			if see and d < LOOK_R and not hid:
				_worry(dt * (0.5 if s.player.moving else 0.29))
		if look_t <= 0.0:
			mark.erase("eyes")
	else:
		_go(dt)
		next_look -= dt
		if next_look <= 0.0 and mark.moving:
			next_look = h.rng.randf_range(7.0, 12.0) - minf(3.0, 0.6 * s.tier_n())
			look_t = LOOK_T
			mark["back"] = float(mark.face) + PI
	if see:
		where = mark.p
		lost_t = maxf(0.0, lost_t - dt * 3.0)
		if not hid and d < CLOSE:
			# standing there as they come past, you are nobody in particular
			_worry(dt * 0.45 * (1.15 - d / CLOSE) * (0.12 if still > 0.35 else 1.0))
		if bool(s.player.get("sprint", false)) and s.player.moving and d < 250.0:
			_worry(dt * 0.35)
	else:
		lost_t += dt
	if not see or hid or d > CLOSE:
		wary = maxf(0.0, wary - dt * (0.07 if hid else 0.03))
	_rival(dt)
	s.objective.p = where
	if wary >= 1.0:
		_bolt()
	elif lost_t > LOSE_T:
		h.fail("you lost them in the crowd")

func _worry(x: float):
	var was := wary
	wary = minf(1.0, wary + x * (LOW_K if _behind() else 1.0))
	if was < 0.6 and wary >= 0.6:
		h.g.audio.play("alert", Vector2.ZERO, -10.0)

## Made: now it's a foot race.
func _bolt():
	stage = "done"
	h.m.made = true               # for a run (careers/runs.gd)
	h.m.reward = h.g.pay.tidy(float(h.m.reward) * SPOOK_PAY)
	h.g.notify("They've seen you: they're running! Catch them for part of the pay", h.WARN)
	mark.erase("eyes")
	for o in others + [contact, rival, twin]:
		if not o.is_empty() and not o.has("leave"):
			h.send_off(o)
	var c = load(h.TYPES.chase).new(h)
	h.job = c
	c.start_from(mark)

# ---------------------------------------------------------- the mark's day

## Where they will go, made up when you find them: stairs, a stop at a
## stall, sometimes the train, then a quiet corner.
func _plan():
	var r: RandomNumberGenerator = h.rng
	var here: String = h.district(mark.p)
	var a: Rect2 = h.area(here)
	var up := _stop(a, mark.p, 420.0)
	plan = [{"k": "walk", "p": up}, {"k": "stall", "t": r.randf_range(4.0, 7.0)}]
	if str(h.m.get("sv", "")) == "split":
		plan.append({"k": "split"})
	var to := here
	if r.randf() < 0.55:
		var others_: Array = s.map.stops.keys().filter(func(d): return d != here)
		others_.sort_custom(func(x, y): return s.map.stops[x].distance_to(s.map.stops[here]) < s.map.stops[y].distance_to(s.map.stops[here]))
		to = str(others_[0])
		plan.append({"k": "walk", "p": s.map.stops[here]})
		plan.append({"k": "train", "to": to})
		var st := _stop(h.area(to), s.map.stops[to], 500.0)
		plan.append({"k": "walk", "p": st})
	else:
		plan.append({"k": "walk", "p": _stop(a, up, 520.0)})
	plan.append({"k": "stall", "t": r.randf_range(3.0, 6.0)})
	place = _corner(h.area(to), plan[plan.size() - 2].p)
	plan.append({"k": "walk", "p": place})
	plan.append({"k": "meet"})
	# something to watch from behind where they meet, and to fight round if it's a trap
	var ways: Array = []
	for k in range(6):
		var q: Vector2 = h.nav.at(h.nav.near(place + Vector2.from_angle(TAU * k / 6.0) * 330.0, 6))
		if h.nav.length(place, q) < 700.0:
			ways.append([place] + h.nav.route(place, q))
	h.Rows.lay(h, ways, 14, true)

## Somewhere busy a fair way off, on another level where there is one.
func _stop(a: Rect2, from: Vector2, gap: float) -> Vector2:
	var best := Vector2.INF
	for _k in range(12):
		var p: Vector2 = h.nav.spot(a, h.rng, true, from, gap)
		if p == Vector2.INF or p.distance_to(from) > gap * 3.2:
			continue
		best = p
		if h.nav.level(p) != h.nav.level(from):
			break
	return best if best != Vector2.INF else h.nav.at(h.nav.near(a.get_center(), 20))

## Out of the crowd's way, with open floor to watch it from.
func _corner(a: Rect2, from: Vector2) -> Vector2:
	var best := Vector2.INF
	var bs := -INF
	for _k in range(30):
		var p: Vector2 = h.nav.spot(a, h.rng, false, from, 380.0)
		if p == Vector2.INF or p.distance_to(from) > 1700.0:
			continue
		var n := 0
		for i in range(12):
			var q: Vector2 = p + Vector2.from_angle(TAU * i / 12.0) * 170.0
			if h.nav.is_open(q) and s.los(p, q):
				n += 1
		var v := float(n) - p.distance_to(from) * 0.002
		if v > bs:
			bs = v
			best = p
	return best if best != Vector2.INF else h.nav.at(h.nav.near(from, 20))

func _go(dt: float):
	if plan.is_empty():
		return
	var st: Dictionary = plan[0]
	match str(st.k):
		"walk":
			mark["doing"] = "idle"
			if h.walk(mark, st.p, WALK, dt):
				plan.pop_front()
				step_t = 0.0
		"stall":
			mark.moving = false
			mark["doing"] = "browse"
			step_t += dt
			if step_t >= float(st.t):
				plan.pop_front()
				step_t = 0.0
		"split":
			_split(dt)
		"train":
			plan.pop_front()
			mark["hidden"] = true
			ride = {"to": str(st.to), "t": 0.0, "out": false}
			lost_t = 0.0
			h.g.audio.play("launch", Vector2.ZERO, -4.0)
			h.g.notify("They've taken the train to the %s: take the next one" % str(s.CityGen.NAMES.get(st.to, "next stop")), h.WARN)
		"meet":
			plan.pop_front()
			_arrive()

## They ride; you follow on the next train. They wait for nobody, but the
## platform is busy: they step off as you come in.
func _train(dt: float):
	ride.t = float(ride.t) + dt
	where = s.map.stops[str(ride.to)]
	s.objective.p = where if h.district(h.me()) == str(ride.to) else s.map.stops[h.district(h.me())]
	var here: bool = s.ride.is_empty() and h.district(h.me()) == str(ride.to)
	if (here and float(ride.t) > RIDE_T) or float(ride.t) > RIDE_MAX:
		mark.p = h.nav.at(h.nav.near(where + Vector2(110.0 * (1.0 if h.me().x < where.x + 10.0 else -1.0), 30.0), 8))
		mark.erase("hidden")
		mark.goal = Vector2.INF
		ride = {}
		lost_t = 0.0 if here else LOSE_T * 0.4
		next_look = 6.0

## Two of them, dressed alike. One takes the case.
func _split(dt: float):
	mark.moving = false
	if twin.is_empty():
		var who: Dictionary = (mark.folk as Dictionary).duplicate()
		who.seed = int(who.seed) + 7
		who.skin = int(who.skin) + 4
		var p: Vector2 = h.nav.spot(Rect2(mark.p - Vector2(260, 180), Vector2(520, 360)), h.rng, true, mark.p, 120.0)
		twin = h.person(p if p != Vector2.INF else mark.p, who, {"case": true, "aloof": true})
		h.g.notify("Someone dressed just like them, with a case. Watch who leaves with it", h.WARN)
		step_t = 0.0
	mark["eyes"] = twin.p
	mark["doing"] = "talk"
	if step_t <= 0.0:
		if h.walk(twin, mark.p + Vector2(20, 4), 70.0, dt) or twin.p.distance_to(mark.p) < 26.0:
			twin.path = []
			twin.moving = false
			step_t = 0.01
		return
	step_t += dt
	twin["doing"] = "talk"
	h.face_to(twin, mark.p, dt)
	h.face_to(mark, twin.p, dt)
	if step_t < 3.5:
		return
	plan.pop_front()
	step_t = 0.0
	mark.erase("eyes")
	split_done = true
	twin.erase("doing")
	if h.rng.randf() < 0.5:
		# the case stays with the newcomer: they are the one to follow now
		var was := mark
		mark = twin
		twin = was
		mark["aloof"] = true
	else:
		twin.erase("case")
		mark["case"] = true
	mark.goal = Vector2.INF
	h.send_off(twin, 900.0)

## Somebody else who wants to know where they go, and is no good at it.
func _rival(dt: float):
	if str(h.m.get("sv", "")) != "rival" or rival.has("leave"):
		return
	if rival.is_empty():
		if lost_t > 0.0 or plan.size() < 2 or mark.p.distance_to(h.me()) > 380.0:
			return
		var p: Vector2 = h.nav.spot(Rect2(mark.p - Vector2(300, 220), Vector2(600, 440)), h.rng, true, mark.p, 170.0)
		if p == Vector2.INF:
			return
		rival = h.person(p, h.Folk.make("racer", int(h.m.seed) % 9999), {"aloof": true})
		h.g.notify("Someone else is following them, and they're clumsy. Have a quiet word before they're noticed", h.WARN)
		return
	var d: float = rival.p.distance_to(mark.p)
	rival["eyes"] = mark.p
	if d > 120.0 and h.ride_free():
		h.walk(rival, mark.p, WALK * 1.15, dt)
	else:
		rival.moving = false
	_worry(dt * 0.022)

# ------------------------------------------------------------- the meeting

func _arrive():
	if str(h.m.get("sv", "")) == "ambush":
		_ambush()
		return
	stage = "meet"
	meet_t = 0.0
	mark.moving = false
	mark["doing"] = "talk"
	contact = h.person(h.nav.at(h.nav.near(place + Vector2(24, 0), 2)), h.Folk.make("blazer", int(h.m.seed) % 7777), {"doing": "talk", "aloof": true})
	if contact.p.distance_to(mark.p) < 14.0:
		contact.p = mark.p + Vector2(20, 0)
	h.say("The mark", str(s.site.name), LINES[absi(int(h.m.seed)) % LINES.size()])
	h.g.notify("They're meeting someone. Keep your distance, stand still and record it", h.TEAL)

func can_record() -> String:
	var d: float = mark.p.distance_to(h.me())
	if d < REC_NEAR:
		return "Too close"
	if d > REC_FAR:
		return "Too far to hear them"
	if not s.los(h.me(), mark.p):
		return "Something's in the way"
	return ""

func _meet(dt: float):
	meet_t += dt
	h.face_to(mark, contact.p, dt)
	h.face_to(contact, mark.p, dt)
	s.objective.p = mark.p
	var d: float = mark.p.distance_to(h.me())
	var see: bool = d < REC_FAR and s.los(h.me(), mark.p)
	if recording and (s.player.moving or can_record() != ""):
		recording = false
	if recording:
		rec = minf(1.0, rec + dt / REC_T)
	# one of them glances about now and then
	look_t = fmod(meet_t, 9.0)
	var peek := look_t > 7.2
	if peek:
		contact["eyes"] = h.me()
	else:
		contact.erase("eyes")
	if see and not hidden():
		if d < REC_NEAR:
			_worry(dt * 0.6)
		elif peek and s.player.moving:
			_worry(dt * 0.3)
	else:
		wary = maxf(0.0, wary - dt * 0.05)
	if rec >= 1.0:
		_got_it()
	elif wary >= 1.0:
		_bolt()
	elif meet_t > MEET_T:
		h.fail("they finished talking before you had it recorded")

func _got_it():
	stage = "told"
	recording = false
	h.g.audio.play("discover", Vector2.ZERO)
	h.g.notify("Recorded", h.GOOD)

## The offer, when there is one (dilemmas.gd "contact"): wait for the answer.
func _told():
	if h.g.dilemmas.open_key(h.m) == "contact":
		return
	h.finish("the recording is with your client" if str(h.m.get("dil_end", "")) != "take" else "")

func _ambush():
	ambush = true
	stage = "ambush"
	h.m.reward = h.g.pay.tidy(float(h.m.reward) * AMBUSH_PAY)
	mark.moving = false
	mark["kneel"] = true             # and gets down out of the way
	h.face_to(mark, h.me(), 1.0)
	h.say("The mark", str(s.site.name), "You've been behind me since %s. Did you think I hadn't noticed?" % FRONTS[absi(int(h.m.seed)) % FRONTS.size()], h.BAD, true)
	for k in range(h.many(2)):
		var p: Vector2 = h.nav.spot(Rect2(h.me() - Vector2(330, 240), Vector2(660, 480)), h.rng, false, h.me(), 170.0)
		if p == Vector2.INF or not s.los(h.me(), p):
			p = h.nav.spot(Rect2(mark.p - Vector2(150, 110), Vector2(300, 220)), h.rng, false)
		if p == Vector2.INF:
			p = mark.p + Vector2(20.0 * k, 16.0)
		h.gunman(p, h.gang(k), 1.0 + 0.25 * k)
	s.objective.p = mark.p

# ---------------------------------------------------------- near, use, text

func near() -> Dictionary:
	var p: Vector2 = h.me()
	match stage:
		"find":
			var best := {}
			var bd := PEER_R
			for o in [mark] + others:
				var d: float = o.p.distance_to(p)
				if d < bd and not o.has("read"):
					bd = d
					best = o
			if not best.is_empty():
				return {"at": best.p, "do": "peer", "ref": best, "text": h.key() + " Look closer"}
		"follow":
			if not rival.is_empty() and not rival.has("leave") and rival.p.distance_to(p) < 40.0:
				return {"at": rival.p, "do": "word", "ref": rival, "text": h.key() + " Have a quiet word"}
		"meet":
			if recording:
				return {"at": p, "do": "stop", "text": "Recording... %d%%" % int(rec * 100.0)}
			var why := can_record()
			if mark.p.distance_to(p) < REC_FAR + 120.0:
				return {"at": p, "do": "record" if why == "" else "", "text": h.key() + " Record them (stand still)" if why == "" else why}
		"beaten":
			if mark.p.distance_to(p) < 40.0:
				return {"at": mark.p, "do": "take", "ref": mark, "text": h.key() + " Take their recorder"}
	return {}

func use(what: String, ref):
	match what:
		"peer":
			ref["read"] = s.t
			h.g.audio.play("tick", Vector2.ZERO)
			if is_same(ref, mark):
				stage = "follow"
				where = mark.p
				_plan()
				h.g.audio.play("discover", Vector2.ZERO)
				h.g.notify("That's them. Follow, and don't be seen", h.GOOD)
			else:
				wary = minf(0.5, wary + 0.08)
		"word":
			h.say("The other one", str(s.site.name), "Fine, fine. You were here first. I'm going.")
			h.send_off(rival)
		"record":
			recording = true
			h.g.audio.play("tick", Vector2.ZERO)
		"stop":
			recording = false
		"take":
			s.acts.play("cuff", ref.p)
			h.finish("their recorder says it all")

func text() -> String:
	match stage:
		"find":
			if h.district(h.me()) != "market":
				return "Take the train to the Market Plaza"
			return "Find them: " + clue_text()
		"follow":
			if not ride.is_empty():
				return "Take the train to the %s" % str(s.CityGen.NAMES.get(str(ride.to), "next stop"))
			return "Follow the one with the case" if split_done else "Follow them without being seen"
		"meet":
			return "Record the meeting: %d%%" % int(rec * 100.0)
		"ambush":
			return "It's a trap: fight your way out"
		"beaten":
			return "Take their recorder"
	return "You have it recorded"

func hud() -> Array:
	var out: Array = []
	if stage in ["follow", "meet"] and ride.is_empty():
		var col: Color = h.TEAL if wary < 0.35 else (h.WARN if wary < 0.7 else h.BAD)
		out.append(["%s  %s" % ["Calm" if wary < 0.1 else ("Uneasy" if wary < 0.6 else "About to run"), "▮".repeat(ceili(wary * 8.0)) + "▯".repeat(8 - ceili(wary * 8.0))], col])
		var d: float = mark.p.distance_to(h.me())
		if stage == "follow":
			if lost_t > 1.5:
				out.append(["You can't see them: %d s before you lose them" % ceili(LOSE_T - lost_t), h.BAD])
			elif hidden():
				out.append(["You blend in here", h.GOOD])
			elif d < CLOSE:
				out.append(["Too close", h.WARN])
			elif d > far() * 0.8:
				out.append(["Falling behind", h.WARN])
	return out

# ----------------------------------------------------------------- drawing

func draw(v):
	if stage in ["follow", "meet"] and ride.is_empty() and s.visible_at(mark.p, 40.0) and lost_t < 1.5:
		h.mark(v, "vx_sj_eye_%d" % (0 if wary < 0.35 else (1 if wary < 0.7 else 2)), mark.p, 50.0, 0.9 + (0.25 if look_t > 0.0 and stage == "follow" else 0.0))

func fx():
	if stage == "meet" and (recording or rec > 0.0):
		h.ring(h.me(), rec, h.TEAL, 16.0)

func over_hud():
	if stage != "find":
		return
	for o in [mark] + others:
		if o.has("read") and s.visible_at(o.p, 30.0) and o.p.distance_to(h.me()) < 260.0:
			var c: Array = o.clue
			h.label(o.p, "%d of 3" % c.count(true), h.GOOD if c.count(true) == 3 else h.WARN)
