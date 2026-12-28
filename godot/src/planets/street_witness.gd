extends RefCounted
## Walk the witness (street_jobs.gd type "witness"). Someone in the housing
## by the south street has agreed to talk. Collect them and walk them to the
## mag-train. People hired to stop them are out in the crowd in ordinary
## clothes. There are two ways up, and you pick one by walking it:
##
##   the busy way    through the market: longer looking about, more cover,
##                   and they come at you one at a time out of the crowd
##   the quiet way   the back stairs: nobody in the way, but they wait there
##                   in groups and don't bother to hide
##
## Small signs give them away before they draw: an arm held inside the coat,
## and a straight line toward the two of you while everyone else wanders. Get
## a hand on one first (interact or strike) and nobody hears a thing.
## Slide into one and it is the same, only faster.
## Interact with the witness to make them wait, or come along.

const T := 24.0
const VIP_HP := 150.0
const GAP := 30.0
const NOTICE := 250.0            # how near you have to come before they move
const DRAW_R := 78.0
const DRAW_T := 0.9              # s with a hand in the coat before the gun is out
const STALK := 74.0
const HOLD_R := 40.0
const SLIDE_R := 26.0
const NAMES := ["Odile Farrow", "Benet Cray", "Ansa Lindqvist", "Tomas Reel", "Priya Dunmore"]
const LINES := ["You're the one they sent? Right. Stay close to me. Please.", "I haven't slept in three days. Let's just get to the train."]

var h
var s
var stage := "meet"
var vip := {}
var busy: Array = []             # the two ways, for the map and the text
var calm: Array = []
var hands: Array = []            # those waiting for you: {.., way, st, t}
var passers: Array = []          # people in a hurry who mean nothing by it
var stopped := 0
var told := false
var wait := false
var lap := {}

func _init(hub):
	h = hub
	s = h.s

func start():
	var mk: Rect2 = h.area("market")
	var stop: Vector2 = s.map.stops.market
	# the housing by the end of the south street nearer the back stairs
	var best := Vector2.INF
	var bd := INF
	var ends: Array = s.map.get("back_ends", [-0.10, 0.04, 0.96, 1.10].map(func(fx): return Vector2(mk.position.x + mk.size.x * fx, 132.0 * T)))
	for q: Vector2 in ends:
		var i: int = h.nav.near(q, 8)
		if i < 0:
			continue
		var p: Vector2 = h.nav.at(i)
		var a: Array = h.nav.route(p, stop)
		var b: Array = h.nav.route(p, stop, true)
		if a.is_empty() or b.is_empty():
			continue
		# two ways that really differ, about as long as each other
		var apart := _apart(a, b)
		if apart < 220.0 and s.map.has("run_spots"):      # a city whose crowds don't lie across the way
			b = h.nav.other(p, stop, a)
			if b.is_empty() or h.Nav.measure(b, p) > h.Nav.measure(a, p) * 1.35:
				continue
			apart = _apart(a, b)
		var v: float = h.Nav.measure(b, p) - 2.0 * apart
		if h.Nav.measure(a, p) < 2600.0 or apart < 220.0:       # too short a walk for a job, or no choice in it
			v += 1.0e5
		if v < bd:
			bd = v
			best = p
			busy = a
			calm = b
	if best == Vector2.INF:
		best = h.nav.at(h.nav.near(Vector2(mk.get_center().x, 132.0 * T), 30))
		busy = h.nav.route(best, stop)
		calm = busy
	var nm: String = str(h.m.get("who", NAMES[absi(int(h.m.seed)) % NAMES.size()]))
	var hp: float = VIP_HP * (1.0 if s.tier_n() <= 2 else 0.9)
	vip = {"p": best, "hp": hp, "max_hp": hp, "face": PI * 0.5, "walk": 0.0, "v": Vector2.ZERO, "moving": false, "dead": false, "who": nm,
		"name": nm, "folk": h.Folk.make("kaftan" if h.rng.randf() < 0.5 else "blazer", int(h.m.seed) % 88888)}
	s.objective = {"kind": "street", "p": best, "done": false, "taken": false}
	_place()
	h.Rows.lay(h, [[best] + busy, [best] + calm] if calm != busy else [[best] + busy])

func _apart(a: Array, b: Array) -> float:
	var d := 0.0
	for p: Vector2 in b:
		var n := INF
		for k in range(a.size() - 1):
			n = minf(n, Geometry2D.get_closest_point_to_segment(p, a[k], a[k + 1]).distance_to(p))
		d = maxf(d, n if n < INF else 0.0)
	return d

## A point that far along a way (0..1).
func _along(way: Array, k: float) -> Vector2:
	var left: float = h.Nav.measure(way, vip.p) * k
	var here: Vector2 = vip.p
	for p: Vector2 in way:
		var l := here.distance_to(p)
		if left <= l:
			return here.lerp(p, left / maxf(1.0, l))
		left -= l
		here = p
	return here

func _place():
	var n: int = h.many(3)
	for k in range(n):
		_hand(_along(busy, 0.22 + 0.62 * k / maxf(1.0, n - 1.0)), "busy", 60 + k, 90.0)
	if _apart(busy, calm) > 200.0:
		for grp in [0.38, 0.72]:
			var at := _along(calm, grp)
			for k in range(h.many(2)):
				_hand(at + Vector2(24.0 * k - 12.0, 10.0 * (k % 2)), "calm", 80 + int(grp * 100.0) + k, 30.0)
	for k in range(3):
		var p: Vector2 = h.nav.spot(Rect2(_along(busy, 0.3 + 0.2 * k) - Vector2(120, 80), Vector2(240, 160)), h.rng)
		if p != Vector2.INF:
			passers.append(h.person(p, h.Folk.make("town", k * 77 + int(h.m.seed) % 999), {"st": "lurk", "aloof": true, "pass": true}))

func _hand(p: Vector2, way: String, seed_: int, spread: float):
	var q: Vector2 = h.nav.spot(Rect2(p - Vector2(spread, spread * 0.7), Vector2(spread, spread * 0.7) * 2.0), h.rng, way == "busy")
	if q == Vector2.INF:
		q = h.nav.at(h.nav.near(p, 8))
	hands.append(h.person(q, h.gang(seed_), {"st": "lurk", "way": way, "t": 0.0, "aloof": true, "doing": "browse" if way == "busy" else "watch"}))

func heat() -> float:
	if stage != "walk":
		return 0.0
	return 2.0 if hands.any(func(a): return str(a.st) != "lurk") else 1.0

func pace() -> float:
	return 1.0

func shot(b: Dictionary, q: Vector2):
	# one of them, before the gun is out: it still counts as shooting first
	for a in hands:
		if Geometry2D.get_closest_point_to_segment(a.p, b.p, q).distance_to(a.p) < 9.0:
			b.life = -1.0
			var e := _draw_gun(a)
			s.hurt_enemy(e, float(b.dmg), h.me())
			return

# -------------------------------------------------------------------- step

func step(dt: float):
	if stage == "meet":
		s.objective.p = vip.p
		return
	if vip.dead:
		return                       # derelict.gd hurt_vip has ended the job
	if not wait:
		s.follow(vip, h.me(), GAP, dt)
	else:
		vip.moving = false
	var stop: Vector2 = s.map.stops.market
	s.objective.p = stop
	for a in hands.duplicate():
		_hunt(a, dt)
	for a in passers:
		if str(a.st) == "lurk":
			if a.p.distance_to(vip.p) < NOTICE:
				a.st = "go"
				a["to"] = _along(busy, h.rng.randf_range(0.0, 0.15))
		elif h.walk(a, a.to, 78.0, dt):
			a.st = "lurk"
	if vip.p.distance_to(stop) < 90.0 and h.me().distance_to(stop) < 190.0 and not h.hot:
		_aboard()

func _hunt(a: Dictionary, dt: float):
	var d: float = a.p.distance_to(vip.p)
	match str(a.st):
		"lurk":
			if d > NOTICE or not s.los(a.p, vip.p):
				return
			a.st = "stalk" if a.way == "busy" else "reach"
			a.t = 0.0 if a.way == "busy" else -0.7
			if a.way == "calm" and not told:
				told = true
				h.say("A stranger", str(s.site.name), "This is as far as they go. Walk away and nobody gets hurt.", h.BAD, true)
			elif not h.m.get("warned", false):
				h.m["warned"] = true
				h.say(str(vip.who), str(s.site.name), "That one there. One arm inside the coat, coming straight at us.", h.WARN)
		"stalk":
			a.arms = "fold"
			a["eyes"] = vip.p
			if d < DRAW_R and s.los(a.p, vip.p):
				a.st = "reach"
				a.t = 0.0
				a.moving = false
			else:
				h.walk(a, vip.p, STALK, dt)
		"reach":
			a.arms = "fold"
			a["eyes"] = vip.p
			a.moving = false
			h.face_to(a, vip.p, dt)
			a.t = float(a.t) + dt
			if float(a.t) >= DRAW_T:
				_draw_gun(a)
				# the others in sight stop pretending
				for b in hands.duplicate():
					if b.p.distance_to(a.p) < 150.0 and str(b.st) != "lurk":
						_draw_gun(b)

func _draw_gun(a: Dictionary) -> Dictionary:
	_forget(a)
	h.drop(a)
	h.scare(a.p, 200.0)
	return h.gunman(a.p, a.folk, 0.35)

func _forget(a: Dictionary):
	for i in range(hands.size()):
		if is_same(hands[i], a):
			hands.remove_at(i)
			return

func _aboard():
	stage = "done"
	s.vip = {}
	h.send_off(h.person(vip.p, vip.folk), 200.0)
	h.g.audio.play("launch", Vector2.ZERO, -4.0)
	h.say(str(vip.who), str(s.site.name), "I'll say what I saw. All of it. Thank you.")
	h.finish("%s is on the train%s" % [str(vip.who), "" if stopped == 0 else ", %d stopped quietly" % stopped])

## A hand on the arm, and they are on the floor in cuffs. {} when nobody.
func _reach() -> Dictionary:
	var best := {}
	var bd := HOLD_R
	for a in hands + passers:
		var d: float = a.p.distance_to(h.me())
		if str(a.st) != "lurk" and d < bd:
			bd = d
			best = a
	return best

func strike() -> bool:
	if stage != "walk":
		return false
	var a := _reach()
	if a.is_empty() or a.has("pass") and h.hot:
		return false
	_stop(a)
	return true

## A slide into one who is coming for you. Passers-by you only miss.
func slid():
	if stage != "walk":
		return
	for a in hands:
		if str(a.st) != "lurk" and a.p.distance_to(h.me()) < SLIDE_R:
			s.shake = maxf(s.shake, 0.4)
			_stop(a)
			return

func _stop(a: Dictionary):
	s.acts.play("cuff", a.p)
	h.g.audio.play("clamp", Vector2.ZERO)
	if a.has("pass"):
		passers.erase(a)
		h.say("A passer-by", str(s.site.name), "Hey! Get off me! I've a train to catch!")
		h.send_off(a)
		return
	stopped += 1
	_forget(a)
	a["tied"] = true
	a["stay"] = true
	a.moving = false
	a.erase("eyes")
	h.g.notify("Stopped before they could draw", h.GOOD)

# ---------------------------------------------------------- near, use, text

func near() -> Dictionary:
	if stage == "meet":
		if vip.p.distance_to(h.me()) < 40.0:
			return {"at": vip.p, "do": "go", "text": h.key() + " Come with me"}
		return {}
	if stage != "walk":
		return {}
	var a := _reach()
	if not a.is_empty() and not h.hot:
		return {"at": a.p, "do": "stop", "ref": a, "text": h.key() + " Stop them quietly"}
	if vip.p.distance_to(h.me()) < 34.0 and not s.player.moving:
		return {"at": vip.p, "do": "wait", "text": h.key() + (" Come along" if wait else " Wait here")}
	return {}

func use(what: String, ref):
	match what:
		"go":
			stage = "walk"
			s.vip = vip
			h.say(str(vip.who), str(s.site.name), LINES[absi(int(h.m.seed)) % LINES.size()])
			h.g.notify("Walk them to the mag-train. Through the market there's cover; the back stairs are quiet, for better or worse", h.TEAL)
		"stop":
			_stop(ref)
		"wait":
			wait = not wait
			h.g.audio.play("tick", Vector2.ZERO)

func text() -> String:
	if stage == "meet":
		return "Collect %s by the south street, below the Market Plaza" % str(vip.who)
	if stage == "walk":
		return "Walk %s to the mag-train" % str(vip.who)
	return "They made it"

func hud() -> Array:
	if stage != "walk":
		return []
	var k := float(vip.hp) / float(vip.max_hp)
	var out: Array = [["%s  %d%%" % [str(vip.who), int(k * 100.0)], h.GOOD if k > 0.6 else (h.WARN if k > 0.3 else h.BAD)]]
	if wait:
		out.append(["Waiting for you", h.WARN])
	elif vip.p.distance_to(h.me()) > 260.0:
		out.append(["You've left them behind", h.BAD])
	return out

# ----------------------------------------------------------------- drawing

func draw(v):
	if stage in ["meet", "walk"] and s.visible_at(vip.p, 40.0):
		s.acts.person(v, vip, s.ground_lift(vip.p), vip.p.y + 0.1)
		if stage == "meet":
			v.add_light(vip.p, s.ground_lift(vip.p) + 26.0, 70.0, Color(1.0, 0.86, 0.5), 0.6)
	# a crystal city's walls catch the light on whatever is under the coat
	if h.form == "spire":
		for a in hands:
			if str(a.st) != "lurk" and s.visible_at(a.p, 30.0) and sin(s.t * 7.0) > 0.4:
				v.add_light(a.p, s.ground_lift(a.p) + 22.0, 34.0, Color(0.8, 1.0, 1.0), 1.6)

func fx():
	if stage in ["meet", "walk"] and s.visible_at(vip.p, 30.0):
		h.ring(vip.p, float(vip.hp) / float(vip.max_hp), h.GOOD, 12.0)

func over_hud():
	pass
