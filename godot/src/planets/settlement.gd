extends RefCounted
## Hold the settlement (field_jobs.gd type "settle"): a walled village on a
## frontier world, two minutes before they come.
##
##   prep    a cart in the square holds three turrets, a floodlight and four
##           barricades. Take one, carry it, set it down facing where you
##           look. Ring the bell by the hall if you are ready early
##   wave    they come down two of the three roads. Scouts tell you which; on
##           the harder jobs a scout can be wrong. The later waves also land
##           a dropship behind you, by the hole in the wall
##   lull    twenty seconds to mend, move and carry
##   the last wave brings something heavy: a brood brute, a captain, or a
##   herd of woolbacks driven at the walls
##
## The cart also has magazines: one top-up a wave.
##
## The settlers are in the hall. When a turret goes down one or two run out to
## fix it. Stop one to send them back, or tell them all at the hall's door.
## Knocked down, they can be helped up for a while. The pay is by how many are
## alive at the end.
##
## m.sv "evac": the village is lost already. Nine people wait by your pad and
## three shuttles come for them, one after another; each loads only while
## nobody hostile stands near it.

const Chores := preload("res://src/planets/job_chores.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Blasts := preload("res://src/art/blasts.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Dropships := preload("res://src/planets/dropships.gd")
const T := 24.0
const HOME_T := 11.0             # s before the first wave they down tools and run in
const PREP_T := 120.0
const EVAC_PREP := 45.0
const LULL_T := 22.0
const WAVES := [3, 3, 4, 4, 5]
const SIZE := [4, 5, 6, 7, 8]
const GAP_T := 0.8               # s between two of them setting off
const NAMES := {"w": "west", "e": "east", "s": "south"}

const STOCK := {"turret": 3, "light": 1, "wall": 4}
const KIT := ["turret", "light", "wall"]
const KIT_NAME := {"turret": "turret", "light": "floodlight", "wall": "barricade"}
const CARRY_PACE := 0.8
const TURRET_HP := 230.0
const TURRET_R := 265.0          # how far one sees by itself ...
const TURRET_LIT := 430.0        # ... and into the floodlight
const TURRET_ARC := 1.25         # either side of where it was pointed
const TURRET_DMG := 4.5
const TURRET_RATE := 3.4
const WALL_HP := 240.0
const LIGHT_HP := 150.0
const LIGHT_R := 440.0
const LIGHT_ARC := 0.5
const HALL_HP := 520.0
const FIX_T := 3.6               # you
const MATE_T := 6.0              # one of them
const MANY := 9
const MAN_HP := 55.0
const DOWN_T := 25.0
const OUT_MAX := 2
const JOBS := ["overalls", "engineer", "flannel", "medic", "poncho", "dockhand", "puffer", "vendor", "jacket"]

const SHIP := "vx_ship_mule"
const SHIP_LEN := 118.0
const LOAD_T := 48.0
const LAND_T := 5.0
const NEAR_SHIP := 165.0         # a hostile this close stops the loading

const HERD_SP := 150.0
const HERD_HP := 70.0

var h
var s
var g
var rng: RandomNumberGenerator
var tn: Dictionary
var evac := false
var stage := "prep"
var left := PREP_T
var wave := 0
var waves := 3
var queue: Array = []            # still to set off: {t, road, role, big}
var heavy := ""                  # what the last wave brings
var roads: Array = []            # the two they use
var told: Array = []             # the ones you were told
var reports: Array = []          # {t, text, road}
var stock := {}
var carry := ""
var turrets: Array = []
var walls: Array = []
var lights: Array = []
var hall := {}
var folk: Array = []             # the settlers
var help := true
var rot := 0.0                   # hall's door is down: s until the next one is lost
var herd: Array = []
var ships: Array = []            # evac: the three shuttles
var kills := 0
var boss = null
var look_t := 0.0
var chores: Chores               # what they do until then
var fed := 0                     # top-ups of magazines you have had off the cart

func _init(hub):
	h = hub
	s = h.s
	g = h.g
	rng = h.rng

func start():
	tn = s.map.town
	evac = str(h.m.get("sv", "")) == "evac"
	var tier: int = s.tier_n()
	waves = int(WAVES[clampi(tier - 1, 0, 4)])
	stock = STOCK.duplicate()
	left = EVAC_PREP if evac else PREP_T
	roads = ["w", "e", "s"]
	roads.remove_at(rng.randi() % 3)
	told = roads.duplicate()
	heavy = "brute" if str(h.m.foe) == "husk" else ("herd" if rng.randf() < 0.45 else "captain")
	_scouts(tier)
	chores = Chores.new(h)
	for i in range(MANY):
		_settler(i)
	if not evac:
		_chores()
	if evac:
		for i in range(3):
			ships.append({"p": tn.shuttles[i], "st": "due", "t": left - 8.0 if i == 0 else 9.0, "k": 0.0, "z": 0.0, "solid": Rect2()})
	else:
		hall = h.thing("hall", tn.door + Vector2(0, -6), HALL_HP * float(s.td().dmg), {"r": 30.0, "pull": 1.15, "plate": 0.5})
	s.objective.p = tn.cart
	var who := "Elder Maren" if int(h.m.seed) % 2 == 0 else "Warden Osk"
	if evac:
		h.say(who, str(s.site.name), "The village is gone. Three shuttles are on the way for us. There are guns on the cart by the pad: please, set them up!")
	else:
		h.say(who, str(s.site.name), "You came. There's a cart in the square: three turrets, some barricades and a light. Put them where you'd want them. We've got two minutes.")

func _scouts(tier: int):
	var a: String = roads[0]
	var b: String = roads[1]
	var quiet: String = ["w", "e", "s"].filter(func(r): return not roads.has(r))[0]
	if evac:
		reports = [{"t": 14.0, "text": "They're coming back, from the %s and the %s. They'll go straight for the shuttles." % [NAMES[a], NAMES[b]]}]
		return
	# on a harder job one of the two reports can be a guess, and wrong
	var wrong: bool = tier >= 3 and rng.randf() < 0.5
	reports = [{"t": 22.0, "text": "Scout here. Dust on the %s road, a lot of it. They're coming that way." % NAMES[a], "road": a}]
	if wrong:
		told = [a, quiet]
		reports.append({"t": 44.0, "text": "I think there's more on the %s road. Hard to see from here. The %s looks quiet, unless they lie." % [NAMES[quiet], NAMES[b]], "road": quiet})
	else:
		reports.append({"t": 44.0, "text": "And a second lot on the %s road. The %s road is quiet today." % [NAMES[b], NAMES[quiet]], "road": b})

func _settler(i: int):
	var at: Vector2
	if evac:
		at = (tn.shuttles[i / 3] as Vector2) + Vector2(-34.0 + 34.0 * (i % 3), 96.0 + 9.0 * (i % 2))
	else:
		var a := PI * (0.08 + 0.84 * i / (MANY - 1.0))
		at = (tn.door as Vector2) + Vector2(cos(a) * rng.randf_range(60.0, 150.0), 24.0 + sin(a) * rng.randf_range(20.0, 60.0))
	at = s.clear_spot(at)
	var a := {"p": at, "home": at}
	var who: Dictionary = h.Folk.make(JOBS[i % JOBS.size()], (int(h.m.seed) + i * 977) % 90000)
	var m: Dictionary = h.person(at, who, {"st": "wait" if evac else "idle", "stay": true, "n": i, "t": 0.0, "kneel": evac, "ship": i / 3})
	m.face = rng.randf() * TAU
	var th: Dictionary = h.thing("man", at, MAN_HP * float(s.td().dmg), {"r": 8.0, "pull": 1.0 if not evac else 1.2, "man": m})
	m.th = th
	m.merge(a, true)
	folk.append(m)

## Two minutes to go: sacks into the hall, boards on its front, the beds hoed one
## last time, somebody on the lookout and somebody who has to talk about it.
func _chores():
	var d: Vector2 = tn.door
	var put := func(names: Array) -> Array:
		var l: Array = s.map.props.filter(func(q): return str(q[0]) in names and (q[1] as Vector2).distance_to(d) < 380.0).map(func(q): return q[1])
		l.sort_custom(func(a, b): return a.distance_to(d) < b.distance_to(d))
		return l
	var piles: Array = put.call(["vx_int_clut_sacks", "vx_int_crates", "vx_int_clut_barrels", "vx_st_logs"])
	var beds: Array = put.call(["vx_st_beds"])
	for i in range(3):
		var from: Vector2 = piles[i] + Vector2(0, 22) if i < piles.size() else d + Vector2(-150.0 + 150.0 * i, 110.0)
		chores.give(folk[i], "haul", from, d, d + Vector2(-26.0 + 26.0 * i, 16.0))
	for i in range(2):
		var at := d + Vector2(-66.0 + 104.0 * i, 6.0)
		chores.give(folk[3 + i], "fix", at, at + Vector2(0, -30))
	if beds.is_empty():
		chores.give(folk[5], "watch", d + Vector2(-40, 70), tn.gates.w)
	else:
		chores.give(folk[5], "dig", beds[0] + Vector2(0, 28), beds[0])
	chores.give(folk[6], "watch", _bell() + Vector2(24, 14), tn.gates.e)
	chores.give(folk[7], "talk", d + Vector2(-112, 48), d + Vector2(-86, 48))
	chores.give(folk[8], "talk", d + Vector2(-86, 48), d + Vector2(-112, 48))
	for a in folk:
		a.st = "chore"
		a.home = a.p
	chores.dog_at(d + Vector2(38, 34))

## Tools down and into the hall.
func _inside():
	for a in folk:
		if str(a.st) in ["idle", "chore"]:
			chores.drop(a)
			a.st = "back"

func living() -> int:
	return folk.reduce(func(n, a): return n + (0 if str(a.st) == "dead" else 1), 0)

# -------------------------------------------------------------------- step

func step(dt: float):
	left -= dt
	for r in reports:
		if not r.has("done"):
			r.t = float(r.t) - dt
			if float(r.t) <= 0.0:
				r.done = true
				h.say("Lookout", str(s.site.name), str(r.text))
	_send(dt)
	_turrets(dt)
	_folk(dt)
	chores.dog_step(dt)
	_herd(dt)
	if evac:
		_evac(dt)
	else:
		match stage:
			"prep", "lull":
				if stage == "prep" and left < Chores.DOG_T and str(chores.dog.st) == "lie":
					# a dog doesn't guess: when a scout got it wrong it barks at the road he missed
					var k: String = roads[1] if told != roads else roads[0]
					chores.dog_warn((tn.door as Vector2).lerp(tn.gates[k], 0.45), tn.gates[k])
					g.notify("The dog runs out and barks at the %s road" % NAMES[k], h.TEAL)
				if stage == "prep" and left < HOME_T:
					_inside()
				if left <= 0.0:
					_next()
			"wave":
				if queue.is_empty() and h.standing() == 0 and herd.is_empty() and s.ships.is_empty():
					if wave >= waves:
						_won()
					else:
						stage = "lull"
						left = LULL_T
						h.mend(hall, 0.35)
						g.notify("They're falling back. The next wave is on its way", h.TEAL)
		_hall(dt)
	if living() == 0:
		h.fail("Nobody in %s is left alive" % str(s.site.name))

func _next():
	wave += 1
	stage = "wave"
	left = 0.0
	var tier: int = s.tier_n()
	_inside()
	chores.dog_home()
	var n := int(SIZE[clampi(tier - 1, 0, 4)]) + wave - 1
	var last := wave >= waves
	if last:
		n = maxi(3, n - 2)
	# the later waves put a third of them down behind you
	var drop := wave >= waves - 1
	var by_air := ceili(n * 0.35) if drop else 0
	for i in range(n - by_air):
		queue.append({"t": 0.4 + GAP_T * i, "road": roads[i % 2], "role": "heavy" if tier >= 2 and i % 5 == 3 and str(h.m.foe) != "husk" else ""})
	if by_air > 0:
		Dropships.call_in(s, str(h.m.foe), by_air, tn.drop, "", func(e): h.march(e, tn.door))
		g.notify("A dropship is coming down behind you, by the hole in the wall" if str(h.m.foe) != "husk" else "The ground is heaving behind you, by the hole in the wall", h.BAD)
	else:
		g.notify("Here they come", h.BAD)
	if wave == 1 and told != roads:
		h.say("Lookout", str(s.site.name), "I was wrong! They're on the %s road! The %s!" % [NAMES[roads[1]], NAMES[roads[1]]])
	if last:
		_heavy(tier)
	g.audio.play("alert", Vector2.ZERO)

func _heavy(tier: int):
	match heavy:
		"brute", "captain":
			queue.append({"t": 5.0, "road": roads[0], "role": "", "big": heavy})
			h.say("Lookout", str(s.site.name), "There's something big with them. Something very big." if heavy == "brute" else "Their captain's come down in person. The one with the big gun!", h.WARN)
		"herd":
			for i in range(7 + 2 * tier):
				var pts: Array = tn.roads[roads[0]]
				herd.append({"p": (pts[0] as Vector2) + Vector2(rng.randf_range(-20, 20), rng.randf_range(-26, 26)), "wait": 3.0 + 0.32 * i, "hp": HERD_HP * float(s.td().hp), "face": 0.0, "walk": rng.randf() * 60.0,
					"path": [], "leg": 0, "hit": 0.0, "cool": 0.0, "side": rng.randf_range(-24.0, 24.0), "sc": rng.randf_range(0.9, 1.12), "down": -1.0})
			h.say("Lookout", str(s.site.name), "They've driven a whole herd at us! On the %s road! Get out of the way or shoot the front ones!" % NAMES[roads[0]], h.WARN)

func _send(dt: float):
	for i in range(queue.size() - 1, -1, -1):
		var q: Dictionary = queue[i]
		q.t = float(q.t) - dt
		if float(q.t) > 0.0:
			continue
		queue.remove_at(i)
		var from: Vector2 = tn.roads[str(q.road)][0]
		from += Vector2(rng.randf_range(-14, 14), rng.randf_range(-34, 34)) if str(q.road) != "s" else Vector2(rng.randf_range(-34, 34), rng.randf_range(-14, 14))
		var e: Dictionary = h.attacker(from, _goal(), str(q.role))
		if q.has("big"):
			_big(e, str(q.big))

## What they are here for.
func _goal() -> Vector2:
	if not evac:
		return tn.door
	for d in ships:
		if str(d.st) != "gone":
			return (d.p as Vector2) + Vector2(0, 84)
	return h.me()

func _big(e: Dictionary, what: String):
	boss = e
	if what == "brute":
		s.brood._become(e, "brute")
		e.hp = float(e.hp) * 2.2
		e.name = "The brute"
	else:
		e.hp = float(s.foe.hp) * 3.2 * float(s.td().hp) + 40.0 * s.tier_n()
		e.dmg = float(e.dmg) * 1.35
		e.name = "Their captain"
		e.boss = true
	e.max_hp = e.hp

func _won():
	var n := living()
	h.m.reward = g.pay.tidy(float(h.m.reward) * (0.4 + 0.6 * n / float(MANY)))
	h.m.lived = n
	stage = "won"
	for a in folk:
		if str(a.st) in ["in", "back"]:
			a.p = (tn.door as Vector2) + Vector2(rng.randf_range(-30, 30), rng.randf_range(4, 14))
			a.hidden = false
			a.st = "idle"
	h.say("Elder Maren" if int(h.m.seed) % 2 == 0 else "Warden Osk", str(s.site.name), "They're running. They're actually running! Everyone, come out!" if n >= MANY - 1 else "It's over. Come out, all of you. Let's see who's hurt.")
	h.finish("%d of %d settlers alive" % [n, MANY])

# ------------------------------------------------------------------ the hall

func _hall(dt: float):
	if h.alive(hall):
		return
	# the door is down: whoever stands in it drags someone out every few seconds
	var foe := false
	for e in s.enemies:
		if not e.dead and e.p.distance_to(tn.door) < 95.0:
			foe = true
			break
	if not foe:
		return
	rot -= dt
	if rot > 0.0:
		return
	rot = 8.0
	for a in folk:
		if str(a.st) == "in":
			a.p = (tn.door as Vector2) + Vector2(rng.randf_range(-24, 24), 10.0)
			_die(a)
			g.notify("They're inside the hall!", h.BAD)
			return

## Something of the settlement's has been shot to pieces.
func lost(th: Dictionary, _from: Vector2):
	match str(th.kind):
		"turret":
			g.notify("A turret is down", h.WARN)
			s.acts.smoke(th.p, 12.0, 1.2)
			g.audio.play("explode", Vector2.ZERO, -8.0)
		"light":
			g.notify("The floodlight is out", h.WARN)
			s.acts.chips(th.p, Vector2.DOWN, 8, 30.0, "vx_act_spark")
		"wall":
			_wall_solid(th, false)
			s.acts.smoke(th.p, 4.0, 1.0, true)
		"hall":
			g.notify("The hall's doors are down: clear them away from it!", h.BAD)
			rot = 4.0
		"man":
			var a: Dictionary = th.man
			a.st = "down"
			a.down = true
			a.kneel = false
			a.t = DOWN_T
			a.moving = false
			g.notify("A settler is hurt: get to them", h.BAD)

func _die(a: Dictionary):
	a.st = "dead"
	a.down = true
	a.hidden = false
	a.th.off = true
	h.m.gone = int(h.m.get("gone", 0)) + 1

# -------------------------------------------------------------- the settlers

func _folk(dt: float):
	look_t -= dt
	if look_t <= 0.0:
		look_t = 1.4
		if not evac:
			_assign()
	for a in folk:
		a.th.p = a.p
		a.th.off = str(a.st) in ["in", "dead", "down", "aboard"]
		match str(a.st):
			"idle":
				a.moving = false
			"chore":
				chores.step(a, dt)
			"back":
				if h.walk(a, tn.door, 96.0, dt):
					a.st = "in"
					a.hidden = true
					a.th.hp = maxf(float(a.th.hp), float(a.th.max) * 0.6)
			"out":
				if not help or h.alive(a.fix) and float(a.fix.hp) > float(a.fix.max) * 0.95:
					a.st = "back"
				elif h.walk(a, (a.fix.p as Vector2) + Vector2(0, 17), 112.0, dt) or a.p.distance_to(a.fix.p) < 26.0:
					a.st = "mend"
					a.t = MATE_T
			"mend":
				a.moving = false
				a.doing = "work"
				h.face_to(a, a.fix.p, dt)
				a.t = float(a.t) - dt
				if rng.randf() < dt * 9.0:
					s.acts.chips(a.fix.p, (a.p - a.fix.p).normalized(), 1, 9.0, "vx_act_spark", 0.7)
				if not help:
					a.st = "back"
				elif float(a.t) <= 0.0:
					_fixed(a.fix)
					a.st = "back"
			"down":
				a.t = float(a.t) - dt
				if float(a.t) <= 0.0:
					_die(a)
					g.notify("A settler has died", h.BAD)
			"board":
				if h.walk(a, a.to, 118.0, dt):
					a.st = "aboard"
					a.hidden = true

## Whoever can be spared runs out to what is broken.
func _assign():
	if not help or stage == "prep":
		return
	var out := 0
	for a in folk:
		if str(a.st) in ["out", "mend"]:
			out += 1
	for th in turrets + lights + walls:
		if out >= OUT_MAX:
			return
		if float(th.hp) > float(th.max) * 0.45 or folk.any(func(a): return str(a.st) in ["out", "mend"] and is_same(a.fix, th)):
			continue
		for a in folk:
			if str(a.st) == "in":
				a.st = "out"
				a.fix = th
				a.hidden = false
				a.p = (tn.door as Vector2) + Vector2(rng.randf_range(-12, 12), 8.0)
				a.goal = Vector2.INF
				out += 1
				break

func _fixed(th: Dictionary):
	var was: bool = float(th.hp) <= 0.0
	th.hp = th.max
	if str(th.kind) == "wall" and was:
		_wall_solid(th, true)

# ------------------------------------------------------------ your defences

## Where the thing you carry would stand, and which way it would point.
func _spot() -> Vector2:
	return h.me() + s.aim.normalized() * (34.0 if carry != "wall" else 38.0)

func _fits(p: Vector2) -> bool:
	if s.blocked(p, 11.0) or absf(s.elev(p) - s.elev(h.me())) > 0.3:
		return false
	return (turrets + lights).all(func(o): return (o.p as Vector2).distance_to(p) > 34.0)

func _place():
	var p := _spot()
	var a: float = s.aim.angle()
	match carry:
		"turret":
			turrets.append(h.thing("turret", p, TURRET_HP * float(s.td().dmg), {"r": 12.0, "pull": 0.85, "way": a, "aim": a, "cool": 0.0, "look": 0.0}))
			s.covers.append(Rect2(p - Vector2(9, 7), Vector2(18, 14)))
		"light":
			lights.append(h.thing("light", p, LIGHT_HP * float(s.td().dmg), {"r": 9.0, "pull": 1.3, "way": a}))
			s.covers.append(Rect2(p - Vector2(6, 5), Vector2(12, 10)))
		"wall":
			var d := Vector2.from_angle(a).orthogonal() * 26.0
			var th: Dictionary = h.thing("wall", p, WALL_HP * float(s.td().dmg), {"r": 8.0, "pull": 1.0, "a": p - d, "b": p + d, "way": a})
			walls.append(th)
			_wall_solid(th, true)
	carry = ""
	g.audio.play("clamp", Vector2.ZERO, -2.0)
	s.acts.smoke(p, 2.0, 0.6, true)

func _wall_rects(th: Dictionary) -> Array:
	var out: Array = []
	for k in [-0.8, 0.0, 0.8]:
		var c: Vector2 = (th.p as Vector2) + ((th.b as Vector2) - th.p) * k
		out.append(Rect2(c - Vector2(9, 7), Vector2(18, 14)))
	return out

func _wall_solid(th: Dictionary, on: bool):
	for r: Rect2 in _wall_rects(th):
		h.block(r, on)

func _take_up(th: Dictionary):
	carry = str(th.kind)
	h.unthing(th)
	var from: Array = turrets if carry == "turret" else (lights if carry == "light" else walls)
	for i in range(from.size()):
		if is_same(from[i], th):
			from.remove_at(i)
			break
	if carry == "wall":
		_wall_solid(th, false)
	else:
		for i in range(s.covers.size() - 1, -1, -1):
			if (s.covers[i] as Rect2).get_center().distance_to(th.p) < 1.0:
				s.covers.remove_at(i)
				break

## Is that spot in a floodlight?
func lit(p: Vector2) -> bool:
	for l in lights:
		if h.alive(l):
			var d: Vector2 = p - l.p
			if d.length() < LIGHT_R and absf(angle_difference(float(l.way), d.angle())) < LIGHT_ARC:
				return true
	return false

func _turrets(dt: float):
	for tu in turrets:
		if not h.alive(tu):
			continue
		tu.cool = float(tu.cool) - dt
		tu.look = float(tu.look) - dt
		if float(tu.look) <= 0.0:
			tu.look = 0.25
			tu.on = _sight(tu)
		var e: Dictionary = tu.get("on", {})
		var way := float(tu.way)
		if not e.is_empty() and not bool(e.get("dead", false)):
			way = ((e.p as Vector2) - tu.p).angle()
		tu.aim = float(tu.aim) + clampf(angle_difference(float(tu.aim), way), -4.5 * dt, 4.5 * dt)
		if e.is_empty() or float(tu.cool) > 0.0 or absf(angle_difference(float(tu.aim), way)) > 0.16:
			continue
		tu.cool = 1.0 / TURRET_RATE
		tu.kick = 1.0
		h.friendly(tu.p, float(tu.aim) + rng.randf_range(-0.05, 0.05), TURRET_DMG * float(s.td().hp), TURRET_LIT + 40.0, "smg", Color("#9affc8"))

func _sight(tu: Dictionary) -> Dictionary:
	var out := {}
	var bd := TURRET_LIT
	for e in s.enemies + herd:
		if e.get("dead", false) or e.get("surrendered", false) or float(e.get("wait", 0.0)) > 0.0 and e.has("leg"):
			continue
		var d: Vector2 = (e.p as Vector2) - tu.p
		var l := d.length()
		if l >= bd or l > TURRET_R and not lit(e.p) or absf(angle_difference(float(tu.way), d.angle())) > TURRET_ARC or not s.los(tu.p, e.p):
			continue
		bd = l
		out = e
	return out

# ------------------------------------------------------------- the stampede

func _herd(dt: float):
	if herd.is_empty():
		return
	for i in range(herd.size() - 1, -1, -1):
		var b: Dictionary = herd[i]
		b.hit = maxf(0.0, float(b.hit) - dt * 4.0)
		if float(b.wait) > 0.0:
			b.wait = float(b.wait) - dt
			continue
		if float(b.down) >= 0.0:
			b.down = float(b.down) + dt
			if float(b.down) > 9.0:
				herd.remove_at(i)
			continue
		if (b.path as Array).is_empty():
			var to := _run(b)
			if to == Vector2.INF:
				herd.remove_at(i)
				continue
			b.path = h.nav.route(b.p, to)
			b.leg = int(b.leg) + 1
			if (b.path as Array).is_empty():
				continue
		var d: Vector2 = (b.path[0] as Vector2) - b.p
		var sp := HERD_SP * dt
		if d.length() <= sp + 4.0:
			b.path.pop_front()
			continue
		var way := d.normalized()
		var np: Vector2 = s.move(b.p, way * sp, 9.0)
		if np.distance_to(b.p) < sp * 0.3:
			# caught on a corner: round it, and after a while over it
			b.jam = float(b.get("jam", 0.0)) + dt
			np = s.move(b.p, way.rotated(1.1 if int(float(b.jam) * 1.6) % 2 == 0 else -1.1) * sp, 9.0)
			if float(b.jam) > 1.6:
				np = b.p + way * sp
		else:
			b.jam = maxf(0.0, float(b.get("jam", 0.0)) - dt * 0.4)
		var went: float = np.distance_to(b.p)
		b.p = np
		b.walk = float(b.walk) + went
		b.face = lerp_angle(float(b.face), way.angle(), minf(1.0, dt * 9.0))
		b.cool = float(b.cool) - dt
		if float(b.get("jam", 0.0)) > 0.0:
			_ram(b)
		if float(b.cool) <= 0.0:
			_trample(b, way)
		if rng.randf() < dt * 3.0 and s.visible_at(b.p, 20.0):
			s.acts.smoke(b.p, 1.0, 0.7, true)

## In by one gate, past the hall and out by the other.
func _run(b: Dictionary) -> Vector2:
	var off := Vector2(0, float(b.side))
	var pts: Array = tn.roads[roads[0]]
	match int(b.leg):
		0:
			return pts[-1]
		1:
			return (tn.door as Vector2) + Vector2(0, 40) + off
		2:
			return tn.gates[roads[1]]
		3:
			return tn.roads[roads[1]][0]
	return Vector2.INF

func _ram(b: Dictionary):
	for th in walls + turrets + lights:
		if h.alive(th) and (th.p as Vector2).distance_to(b.p) < 46.0 and float(b.cool) <= 0.0:
			h.hurt_thing(th, float(th.max) * 0.3, b.p)
			b.cool = 0.7
			_gore(b, HERD_HP * 0.5)
			return

func _trample(b: Dictionary, way: Vector2):
	if h.me().distance_to(b.p) < 20.0 and not s.rolls.dodged():
		s.hurt_player(18.0 * float(s.td().dmg), b.p, true)
		s.player.p = s.move(h.me(), way.orthogonal() * 22.0, 7.0)
		b.cool = 0.9
		return
	for th in h.things:
		if h.alive(th) and str(th.kind) in ["man", "turret", "light"] and (th.p as Vector2).distance_to(b.p) < 20.0:
			h.hurt_thing(th, float(th.max) * (0.6 if str(th.kind) == "man" else 0.34), b.p)
			b.cool = 0.9
			return

func _gore(b: Dictionary, dmg: float):
	if float(b.down) >= 0.0:
		return
	b.hp = float(b.hp) - dmg
	b.hit = 1.0
	if float(b.hp) <= 0.0:
		b.down = 0.0
		b.dead = true
		s.acts.smoke(b.p, 2.0, 1.2, true)

func shot(b: Dictionary, q: Vector2):
	for a in herd:
		if float(a.wait) <= 0.0 and float(a.down) < 0.0 and Geometry2D.get_closest_point_to_segment(a.p, b.p, q).distance_to(a.p) < 13.0:
			b.life = -1.0
			s.acts.splash(a.p, (b.v as Vector2).angle(), s.GUN_H)
			_gore(a, float(b.dmg))
			return

func blast(p: Vector2, r: float, dmg: float):
	for a in herd:
		var d: float = (a.p as Vector2).distance_to(p)
		if d < r and float(a.wait) <= 0.0:
			_gore(a, dmg * (1.0 - 0.5 * d / r))

# ------------------------------------------------------------- the shuttles

func _evac(dt: float):
	if stage == "prep":
		if left > 0.0:
			_shuttles(dt)
			return
		stage = "wave"
		wave = 1
		left = 0.0
		g.audio.play("alert", Vector2.ZERO)
		g.notify("They're here: keep them off the shuttles", h.BAD)
	if left <= 0.0:
		_push()
	_shuttles(dt)

## They keep coming, a handful at a time.
func _push():
	var tier: int = s.tier_n()
	left = 27.0 - 2.0 * tier
	var n := 2 + tier / 2
	if h.standing() + queue.size() > 4 + tier:
		return
	var road: String = roads[wave % 2]
	wave += 1
	if wave % 4 == 0:
		var p: Vector2 = Dropships.spot(s, _goal(), 360.0)
		Dropships.call_in(s, str(h.m.foe), n, p, "", func(e): h.march(e, _goal()))
		g.notify("A dropship is coming in" if str(h.m.foe) != "husk" else "The ground is heaving", h.BAD)
		return
	for i in range(n):
		queue.append({"t": 0.3 + GAP_T * i, "road": road, "role": "heavy" if tier >= 2 and wave % 3 == 0 and i == 0 and str(h.m.foe) != "husk" else ""})

func _shuttles(dt: float):
	var before := true           # the ones ahead of it have gone
	for i in range(ships.size()):
		var d: Dictionary = ships[i]
		match str(d.st):
			"due":
				if before:
					d.t = float(d.t) - dt
					if float(d.t) <= 0.0:
						d.st = "down"
						d.t = LAND_T
						g.notify("Shuttle %d is coming in" % (i + 1), h.TEAL)
			"down":
				d.t = float(d.t) - dt
				d.z = Dropships.HIGH * pow(maxf(0.0, float(d.t)) / LAND_T, 2.0)
				if float(d.t) <= 0.0:
					d.st = "load"
					d.solid = Rect2((d.p as Vector2) - Vector2(SHIP_LEN * 0.2, SHIP_LEN * 0.42), Vector2(SHIP_LEN * 0.4, SHIP_LEN * 0.8))
					s.solids.append(d.solid)
					g.audio.play("clamp", Vector2.ZERO)
			"load":
				d.held = s.enemies.any(func(e): return not e.dead and e.p.distance_to(d.p) < NEAR_SHIP)
				if not bool(d.held):
					d.k = minf(1.0, float(d.k) + dt / LOAD_T)
				if float(d.k) > 0.72 and not d.has("called"):
					d.called = true
					for a in folk:
						if int(a.ship) == i and str(a.st) == "wait":
							a.st = "board"
							a.kneel = false
							a.to = (d.p as Vector2) + Vector2(0, SHIP_LEN * 0.5 + 10.0)
				if float(d.k) >= 1.0 and not folk.any(func(a): return int(a.ship) == i and str(a.st) in ["board", "wait"]):
					# whoever is lying hurt gets carried on with the last one
					d.st = "up"
					d.t = Dropships.UP_T
					s.solids.erase(d.solid)
					var n := folk.filter(func(a): return int(a.ship) == i and str(a.st) == "aboard").size()
					g.notify("Shuttle %d is away with %d aboard" % [i + 1, n], h.GOOD)
			"up":
				d.t = float(d.t) - dt
				d.z = Dropships.HIGH * pow(1.0 - maxf(0.0, float(d.t)) / Dropships.UP_T, 2.0)
				if float(d.t) <= 0.0:
					d.st = "gone"
		before = str(d.st) in ["up", "gone"]
	if ships.all(func(d): return str(d.st) in ["up", "gone"]):
		_won()

# ---------------------------------------------------------- near, use, text

func near() -> Dictionary:
	var me: Vector2 = h.me()
	var k: String = h.key()
	for a in folk:
		if str(a.st) == "down" and me.distance_to(a.p) < 40.0:
			return {"do": "help", "at": a.p, "ref": a, "text": "%s Help them up  (%d s left)" % [k, int(a.t)]}
	if me.distance_to(tn.cart) < 54.0:
		if carry != "":
			return {"do": "swap", "at": tn.cart, "text": "%s Put the %s back" % [k, KIT_NAME[carry]]}
		var nx := _offer()
		if nx != "":
			return {"do": "take", "at": tn.cart, "ref": nx, "text": "%s Take a %s (%d on the cart)" % [k, KIT_NAME[nx], int(stock[nx])]}
		if _rounds() and _short():
			return {"do": "rounds", "at": tn.cart, "text": "%s Take magazines" % k}
	if carry != "":
		var ok := _fits(_spot())
		return {"do": "place", "at": _spot(), "text": ("%s Set the %s down here" % [k, KIT_NAME[carry]]) if ok else "No room for the %s here" % KIT_NAME[carry]}
	for a in folk:
		if str(a.st) in ["out", "mend"] and me.distance_to(a.p) < 32.0:
			return {"do": "home", "at": a.p, "ref": a, "text": "%s Send them back inside" % k}
	for th in turrets + walls + lights:
		if me.distance_to(th.p) < 42.0:
			if float(th.hp) < float(th.max) * 0.7:
				return {"do": "fix", "at": th.p, "ref": th, "text": "%s Mend the %s" % [k, KIT_NAME[str(th.kind)]]}
			if stage in ["prep", "lull"]:
				return {"do": "lift", "at": th.p, "ref": th, "text": "%s Pick the %s up again" % [k, KIT_NAME[str(th.kind)]]}
	if not evac:
		if stage == "prep" and me.distance_to(_bell()) < 40.0:
			return {"do": "bell", "at": _bell(), "text": "%s Ring the bell: you are ready" % k}
		if me.distance_to(tn.door) < 46.0:
			return {"do": "door", "at": tn.door, "text": "%s Tell them %s" % [k, "to stay inside" if help else "they can come out and mend things"]}
	return {}

func _offer() -> String:
	for q in KIT:
		if int(stock[q]) > 0:
			return q
	return ""

## Is there a box of magazines you haven't had yet? One a wave, or a shuttle.
func _rounds() -> bool:
	return fed < (1 + ships.filter(func(d): return str(d.st) in ["up", "gone"]).size() if evac else maxi(1, wave))

func _short() -> bool:
	return g.loadout.mag_keys().any(func(q): return int(g.loadout.mags(q)) < int(g.personal.MAG_FREE) - 1)

func use(what: String, ref):
	match what:
		"rounds":
			fed += 1
			g.loadout.restock()
			g.audio.play("clamp", Vector2.ZERO, -6.0)
		"take":
			stock[ref] = int(stock[ref]) - 1
			carry = str(ref)
			g.audio.play("clamp", Vector2.ZERO, -6.0)
		"swap":
			stock[carry] = int(stock[carry]) + 1
			var i := KIT.find(carry)
			carry = ""
			# the next thing on it, so two presses change your mind
			for j in range(1, 3):
				var q: String = KIT[(i + j) % 3]
				if int(stock[q]) > 0:
					stock[q] = int(stock[q]) - 1
					carry = q
					break
			g.audio.play("clamp", Vector2.ZERO, -6.0)
		"place":
			if _fits(_spot()):
				_place()
		"lift":
			_take_up(ref)
		"fix":
			h.hold("fix", ref.p, FIX_T, "Mending the %s" % KIT_NAME[str(ref.kind)], func(): _fixed(ref))
		"help":
			h.hold("help", ref.p, 2.2, "Helping them up", func(): _up(ref))
		"home":
			ref.st = "back"
			ref.goal = Vector2.INF
		"bell":
			left = 0.0
			g.audio.play("contract", Vector2.ZERO, -4.0)
		"door":
			help = not help
			g.notify("The settlers will run out to mend things" if help else "The settlers will stay in the hall", h.TEAL)

func _up(a: Dictionary):
	if str(a.st) != "down":
		return
	a.down = false
	a.th.hp = float(a.th.max) * 0.5
	a.goal = Vector2.INF
	if not evac:
		a.st = "back"
		return
	# their shuttle, or the next one that has not gone yet
	for i in range(int(a.ship), ships.size()):
		if str(ships[i].st) in ["up", "gone"]:
			continue
		a.ship = i
		a.st = "wait"
		if ships[i].has("called"):
			a.st = "board"
			a.to = (ships[i].p as Vector2) + Vector2(0, SHIP_LEN * 0.5 + 10.0)
		return
	a.st = "wait"

func strike() -> bool:
	return false

func pace() -> float:
	return CARRY_PACE if carry != "" else 1.0

func lift() -> float:
	return 0.0

func lean() -> Vector2:
	return Vector2.ZERO

func heat() -> float:
	if stage == "prep":
		return 0.7
	if stage == "lull":
		return 1.2
	return 3.0 if wave >= waves and not evac else 2.2

## You took off: before it starts the job is still yours to come back to.
func leaving() -> String:
	return "" if stage == "prep" else "You took off and left %s to it" % str(s.site.name)

func text() -> String:
	if evac:
		for i in range(ships.size()):
			var d: Dictionary = ships[i]
			match str(d.st):
				"due", "down":
					return "Get ready: shuttle %d lands in %d s" % [i + 1, ceili(float(d.t)) + (0 if str(d.st) == "down" else int(LAND_T))]
				"load":
					return "Hold the pad: shuttle %d %s  %d%%" % [i + 1, "can't load with them so close" if bool(d.get("held", false)) else "is loading", int(100.0 * float(d.k))]
		return "The last shuttle is away"
	match stage:
		"prep":
			return "Set up the defences: they are here in %d:%02d" % [int(left) / 60, int(left) % 60]
		"lull":
			return "Mend and move what you can: wave %d of %d in %d s" % [wave + 1, waves, ceili(maxf(0.0, left))]
		"wave":
			return "Hold %s: wave %d of %d" % [str(s.site.name), wave, waves]
	return "%s is safe" % str(s.site.name)

func hud() -> Array:
	var out: Array = []
	var n := living()
	var hurt := folk.filter(func(a): return str(a.st) == "down").size()
	out.append(["Settlers: %d of %d alive%s" % [n, MANY, "  ·  %d hurt, help them up" % hurt if hurt > 0 else ""], h.GOOD if n >= MANY - 1 else h.WARN])
	if stage == "wave" and h.standing() > 0:
		out.append(["%d still standing" % (h.standing() + queue.size()), h.WARN])
	if stage == "prep" and int(stock.turret) + int(stock.light) + int(stock.wall) > 0:
		out.append(["On the cart: %d turrets, %d barricades%s" % [int(stock.turret), int(stock.wall), ", a floodlight" if int(stock.light) > 0 else ""], h.TEAL])
	var seen: Array = reports.filter(func(r): return r.has("done") and r.has("road")).map(func(r): return NAMES[str(r.road)])
	if not seen.is_empty() and stage in ["prep", "lull"]:
		if wave > 0:
			seen = roads.map(func(r): return NAMES[r])
		out.append(["They come by the %s road%s" % [" and the ".join(seen), "s" if seen.size() > 1 else ""], h.WARN])
	if not hall.is_empty() and float(hall.hp) < float(hall.max):
		out.append(["Hall doors %d%%" % int(100.0 * float(hall.hp) / float(hall.max)), h.BAD if float(hall.hp) < float(hall.max) * 0.4 else h.WARN])
	return out

# ------------------------------------------------------------ playtest bot

## dev: where the playtest bot goes (foot_bot.gd): it sets everything on the
## cart down by the gates it was told of, helps people up and mends.
func bot_goal() -> Vector2:
	if not h.toil.is_empty():
		return h.me()
	for a in folk:
		if str(a.st) == "down":
			return a.p
	if carry != "":
		return _bot_spot()
	if _offer() != "" or _rounds() and _short():
		return tn.cart
	for th in turrets:
		if float(th.hp) < float(th.max) * 0.5:
			return th.p
	if evac:
		return _goal() + Vector2(0, 40)
	return _bell() if stage == "prep" else (tn.door as Vector2) + Vector2(0, 70)

func _bot_spot() -> Vector2:
	var i: int = turrets.size() + walls.size() + lights.size()
	if evac:
		return (tn.shuttles[i % 3] as Vector2) + Vector2(60.0 - 40.0 * (i % 4), 150.0)
	var q: Vector2 = tn.gates[str(told[i % 2])]
	var into: Vector2 = ((tn.door as Vector2) - q).normalized()
	return q + into * (130.0 + 26.0 * (i / 2)) + into.orthogonal() * (44.0 if i % 4 < 2 else -44.0)

func bot_wants(what: String) -> bool:
	if what == "place":
		if h.me().distance_to(_bot_spot()) > 50.0:
			return false
		s.aim = Vector2.DOWN if evac else (h.me() - (tn.door as Vector2)).normalized()
		return true
	return what in ["take", "help", "fix", "bell", "rounds"]

# ----------------------------------------------------------------- drawing

func _bell() -> Vector2:
	return (tn.door as Vector2) + Vector2(62, 18)

func _tone(th: Dictionary) -> Color:
	return Color(0, 0, 0.5 * float(th.hit), 1)

func draw(v):
	var t: float = s.t
	if tn.has("turbine") and s.visible_at(tn.turbine, 60.0):
		var fr := int(t * 9.0) % 6 if not evac else 0
		v.put("vx_st_turbine_%d" % fr, tn.turbine, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(tn.turbine), tn.turbine.y)
	if not evac:
		v.put("vx_st_bell", _bell(), 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(_bell()), _bell().y)
	else:
		_burning(v, t)
	for tu in turrets:
		if not s.visible_at(tu.p, 40.0):
			continue
		var z: float = s.ground_lift(tu.p)
		if not h.alive(tu):
			v.put("vx_st_turret_wreck", tu.p, float(tu.way), 1.0, _tone(tu), z, tu.p.y)
			Blasts.flame(v, tu.p, t + tu.p.x, 0.5, 0.0, z + 6.0, tu.p.y + 1.0)
			continue
		tu.kick = maxf(0.0, float(tu.get("kick", 0.0)) - 0.2)
		v.put("vx_st_turret_base", tu.p, 0.0, 1.0, _tone(tu), z, tu.p.y)
		v.put("vx_st_turret_head", (tu.p as Vector2) - Vector2.from_angle(float(tu.aim)) * 2.5 * float(tu.kick), float(tu.aim), 1.0, _tone(tu), z + 11.0, tu.p.y + 0.3)
		v.add_light(tu.p, z + 24.0, 46.0, Color(0.5, 1.0, 0.75), 0.4)
	for w in walls:
		if s.visible_at(w.p, 50.0):
			var k := float(w.hp) / float(w.max)
			v.put("vx_st_barricade_%d" % (0 if k > 0.66 else (1 if k > 0.0 else 2)), w.p, float(w.way) + PI * 0.5, 1.0, _tone(w), s.ground_lift(w.p), w.p.y)
	for l in lights:
		_draw_light(v, l)
	for b in herd:
		if float(b.wait) <= 0.0 and s.visible_at(b.p, 60.0):
			var nm := "vx_an_woolback_d2" if float(b.down) >= 0.25 else ("vx_an_woolback_d" if float(b.down) >= 0.0 else "vx_an_woolback_w%d" % (int(float(b.walk) / 11.0) % 4))
			v.put(nm, b.p, float(b.face), float(b.sc), Color(0, 0, 0.6 * float(b.hit), 1), s.ground_lift(b.p) + (absf(sin(float(b.walk) * 0.1)) * 3.0 if float(b.down) < 0.0 else 0.0), b.p.y)
	for d in ships:
		_draw_ship(v, d)
	chores.dog_draw(v)
	if carry != "":
		_draw_carried(v)

func _draw_light(v, l: Dictionary):
	var z: float = s.ground_lift(l.p)
	v.put("vx_st_flood_base", l.p, 0.0, 1.0, _tone(l), z, l.p.y)
	v.put("vx_st_flood_head", l.p, float(l.way), 1.0, _tone(l), z + 30.0, l.p.y + 0.3)
	if h.alive(l):
		var d := Vector2.from_angle(float(l.way))
		for k in [[70.0, 90.0], [190.0, 150.0], [330.0, 190.0]]:
			var q: Vector2 = (l.p as Vector2) + d * float(k[0])
			v.add_light(q, s.ground_lift(q) + 46.0, float(k[1]), Color(0.9, 0.96, 1.0), 1.15)

func _draw_carried(v):
	var me: Vector2 = h.me()
	var d := Vector2.from_angle(float(s.player.face))
	var at := me + d * 11.0
	var z: float = s.ground_lift(me) + 13.0
	var nm: String = {"turret": "vx_st_turret_head", "light": "vx_st_flood_head", "wall": "vx_st_barricade_0"}[carry]
	v.put(nm, at, d.angle() + (PI * 0.5 if carry == "wall" else 0.0), 0.72, Color(0, 0, 0, 1), z, at.y + (0.4 if d.y > -0.3 else -0.6))
	# where it would go: the thing itself, faint, brighter where it fits
	var q := _spot()
	var ok := _fits(q)
	var tn_ := Color(0, 0, 0.55 if ok else 0.0, 1)
	var gz: float = s.ground_lift(q)
	if not ok:
		return
	var a: float = s.aim.angle()
	match carry:
		"turret":
			v.put("vx_st_turret_base", q, 0.0, 0.96, tn_, gz, q.y)
			v.put("vx_st_turret_head", q, a, 0.96, tn_, gz + 11.0, q.y + 0.3)
		"light":
			v.put("vx_st_flood_base", q, 0.0, 0.96, tn_, gz, q.y)
			v.put("vx_st_flood_head", q, a, 0.96, tn_, gz + 30.0, q.y + 0.3)
		"wall":
			v.put("vx_st_barricade_0", q, a + PI * 0.5, 0.96, tn_, gz, q.y)

func _burning(v, t: float):
	for i in range(tn.homes.size()):
		var p: Vector2 = tn.homes[i]
		if s.visible_at(p, 90.0):
			for k in range(2):
				var q := p + Vector2(-22.0 + 40.0 * k, -4.0 + 9.0 * k)
				Blasts.flame(v, q, t + i * 0.7 + k * 1.3, 0.8 + 0.3 * k, 0.0, s.ground_lift(p) + 20.0, p.y + 25.0)
			v.add_light(p, s.ground_lift(p) + 40.0, 150.0, Color(1.0, 0.5, 0.2), 1.0 + 0.25 * sin(t * 9.0 + i))
			if rng.randf() < 0.05:
				s.acts.smoke(p + Vector2(rng.randf_range(-30, 30), 0), 34.0, 1.6)

func _draw_ship(v, d: Dictionary):
	if str(d.st) in ["due", "gone"]:
		return
	var c: Vector2 = d.p
	if not s.visible_at(c, SHIP_LEN + 60.0) and float(d.z) < 1.0:
		return
	var spr = v.sprite(SHIP)
	var k: float = SHIP_LEN / maxf(1.0, float(v.dims(spr).x) * s.V) if spr != null else 1.0
	var gl: float = s.ground_lift(c)
	v.put(SHIP, c, -PI * 0.5, k, v.engines(Color(0, 0, 0, 1), v.ENGINES_IDLE), gl + 3.0 + float(d.z), c.y + SHIP_LEN * 0.45)
	Gear.fly_by(v, SHIP, c, -PI * 0.5, k, float(d.z), gl, c.y + SHIP_LEN * 0.45, str(d.st) != "load" and float(d.z) > 0.5, s.t)
	v.add_light(c + Vector2(0, SHIP_LEN * 0.5), gl + float(d.z) + 16.0, 120.0, Color(0.6, 1.0, 0.85), 0.9)

func fx():
	var vt: float = s.vox.view_tan
	var node: Node2D = s.fx_node
	for l in lights:
		if h.alive(l):
			var c: Vector2 = (l.p as Vector2) - Vector2(0, (s.ground_lift(l.p) + 36.0) * vt)
			var g0: Vector2 = (l.p as Vector2) - Vector2(0, s.ground_lift(l.p) * vt)
			var pts := PackedVector2Array([c])
			var cols := PackedColorArray([Color(0.92, 0.97, 1.0, 0.22)])
			for i in range(9):
				pts.append(g0 + Vector2.from_angle(float(l.way) - LIGHT_ARC + LIGHT_ARC * 2.0 * i / 8.0) * LIGHT_R)
				cols.append(Color(0.92, 0.97, 1.0, 0.0))
			node.draw_polygon(pts, cols)
	if carry == "turret" or carry == "light":
		var q := _spot()
		var c: Vector2 = q - Vector2(0, s.ground_lift(q) * vt)
		var arc := TURRET_ARC if carry == "turret" else LIGHT_ARC
		var r := TURRET_R if carry == "turret" else LIGHT_R
		var a: float = s.aim.angle()
		var col := Color(0.4, 0.95, 1.0, 0.45) if _fits(q) else Color(1.0, 0.3, 0.25, 0.45)
		node.draw_arc(c, r, a - arc, a + arc, 40, col, 1.6)
		for e in [-arc, arc]:
			node.draw_line(c + Vector2.from_angle(a + e) * 26.0, c + Vector2.from_angle(a + e) * r, Color(col, 0.22), 1.2)
	for th in h.things:
		if h.alive(th) and float(th.hp) < float(th.max) and str(th.kind) != "hall" and s.visible_at(th.p, 30.0):
			h.bar(th.p, 44.0, float(th.hp) / float(th.max), Color(0.45, 0.95, 0.75))
	for a in folk:
		if str(a.st) == "down" and s.visible_at(a.p, 30.0):
			h.ring(a.p, float(a.t) / DOWN_T, h.BAD)

func over_hud():
	if stage in ["prep", "lull"]:
		if not evac:
			for r in reports:
				if r.has("done") and r.has("road"):
					var k: String = str(r.road) if wave == 0 else ""
					if k != "" and s.visible_at(tn.gates[k], 60.0):
						h.label(tn.gates[k], "They come this way", h.WARN, 70.0)
			if wave > 0:
				for k in roads:
					if s.visible_at(tn.gates[k], 60.0):
						h.label(tn.gates[k], "They come this way", h.WARN, 70.0)
		if carry == "" and _offer() != "" and s.visible_at(tn.cart, 60.0) and h.me().distance_to(tn.cart) > 60.0:
			h.label(tn.cart, "Turrets and barricades", h.TEAL, 46.0)
