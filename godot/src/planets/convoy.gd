extends RefCounted
## Three crawlers on a gorge road (field_jobs.gd types "convoy" and "ride").
##
## "convoy", you stop them:
##   set     ninety seconds. Rocks to loosen on the ledge over the narrows, a
##           charge to bury in the ford, or a place to shoot from on the ridge
##   come    they drive the road from the west. Whatever stops one stops those
##           behind it; those ahead of it are gone
##   fight   the guards climb out. From tier 2 the last crawler backs away
##   take    unload the cargo (loader robots come for it), cut the prisoners
##           out, or burn it. More of them land every minute or so
##   It pays by the crawlers you dealt with.
##
## "ride", you go with them: each of those three things has been done to the
## road before you get there. Hold them off, put it right and drive on. You can
## stand on a crawler's deck while it drives. It pays by how many arrive.

const Chores := preload("res://src/planets/job_chores.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Blasts := preload("res://src/art/blasts.gd")
const CargoFx := preload("res://src/art/cargo_fx.gd")
const Dropships := preload("res://src/planets/dropships.gd")
const PREP_T := 90.0
const RIDE_PREP := 60.0
const SPEED := 46.0
const RIDE_SPEED := 64.0
const BACK_SPEED := 26.0
const GAP := 206.0               # nose to nose
const LONG := 78.0               # half a crawler
const WIDE := 33.0
const KINDS := ["lead", "haul", "cage"]
const NAME := {"lead": "lead crawler", "haul": "cargo crawler", "cage": "prison crawler"}
const SHARE := {"lead": 0.25, "haul": 0.4, "cage": 0.35}
const DRIVE := Vector2(-60, 0)   # the housing to shoot out, from its middle
const GUN := Vector2(-13.5, 0)
const DRIVE_HP := 420.0
const GUN_HP := 150.0
const HIGH_K := 2.0              # from the ledge you see right into it
const BODY_HP := 820.0           # ride
const FALL_T := 0.9
const ROCK_R := 105.0            # along the road: this close and it is under them
const LOOSE_T := 4.0
const BURY_T := 3.0
const CUT_T := 4.0
const BURN_T := 2.4
const BACK_AFTER := 7.0          # s after they stop
const AID_T := 70.0
const BOTS := 4
const BOT_PACE := 104.0
const LOAD := [["goods:meds", "Medical supplies"], ["goods:parts", "Machine parts"], ["goods:cores", "Data cores"], ["goods:alloys", "Refined alloys"]]
const SPOTS := {"ridge": "The ridge: shoot out a drive from above", "narrows": "The narrows: loosen the rocks", "ford": "The ford: bury the charge"}
const RIDE_FIX := {"ridge": ["Patch the drive", 4.5], "narrows": ["Clear the rocks", 5.0], "ford": ["Dig out the charge", 4.0]}

var h
var s
var g
var rng: RandomNumberGenerator
var gg: Dictionary
var chores: Chores
var drivers: Array = []         # ride: out of their cabs until you say when
var ride := false
var look := "pir"
var stage := "set"
var left := PREP_T
var road: Array = []
var length := 0.0
var cars: Array = []             # see _car()
var rocks := {"st": "prop", "t": 0.0, "p": Vector2.ZERO, "to": Vector2.ZERO, "at": 0.0}
var charge := "none"             # none, buried, gone
var ford_at := 0.0
var ridge_at := 0.0
var queue: Array = []            # guards still climbing out, attackers on their way: {t, p, role}
var since := 0.0                 # s since they stopped
var aid := AID_T
var aids := 0
var driver := {}                 # with their hands up, once the shooting stops
var crates: Array = []           # {p, id, n, name, size, st}
var bots: Array = []
var freed := 0
var stops: Array = []            # ride: {k, at, st: "", "on", "done", fixed}
var cur := {}
var deck := {}                   # {c, off, p}: the crawler you stand on
var gate_t := 0.0

func _init(hub):
	h = hub
	s = h.s
	g = h.g
	rng = h.rng

func start():
	gg = s.map.gorge
	road = gg.road
	ride = str(h.m.type) == "ride"
	look = "corp" if ride or bool(h.m.get("illegal", false)) else "pir"
	for i in range(1, road.size()):
		length += (road[i] as Vector2).distance_to(road[i - 1])
	rocks.p = gg.narrows.rocks
	rocks.to = gg.narrows.road
	rocks.at = along(gg.narrows.road)
	ford_at = along(gg.ford.road)
	ridge_at = along(gg.ridge.road)
	for i in range(3):
		cars.append(_car(i, (150.0 + GAP * (2 - i)) if ride else -40.0 - GAP * i))
	if ride:
		left = RIDE_PREP
		stops = [{"k": "ridge", "at": ridge_at, "st": ""}, {"k": "narrows", "at": rocks.at - 130.0, "st": ""}, {"k": "ford", "at": ford_at - 90.0, "st": ""}]
		s.objective.p = cars[0].p
		_drivers()
		h.say("Driver Tamsin", str(s.site.name), "You're our escort? Good. Three crawlers, one road, and nobody's got through it this month. Say when.")
	else:
		s.objective.p = gg.narrows.road
		for i in range(BOTS):
			bots.append({"p": s.clear_spot(s.ramp_p + Vector2(-45.0 + 30.0 * i, 46.0)), "face": -PI * 0.5, "path": [], "carry": "", "wait": 0.0, "job": {}, "stage": "", "k": 0.0})
		h.say("Your spotter", str(s.site.name), "Three crawlers, a minute and a half out, coming from the west. One gun on the lead. Pick your spot: the ridge, the narrows or the ford.")

## Before they roll: the last crates go aboard, a drive gets a clout, two of them
## have a word about the road.
func _drivers():
	chores = Chores.new(h)
	var side := func(i: int, x: float, y: float) -> Vector2: return on(cars[i], Vector2(x, y))
	for i in range(6):
		drivers.append(h.person(cars[0].p, Folk.make(["dockhand", "engineer", "overalls", "jacket", "flannel", "engineer"][i], (int(h.m.seed) + i * 613) % 90000), {"stay": true, "car": [1, 0, 1, 0, 2, 2][i]}))
	chores.give(drivers[0], "haul", side.call(1, -20.0, 128.0), cars[1].p, side.call(1, -20.0, 54.0))
	chores.give(drivers[2], "haul", side.call(1, 26.0, 116.0), cars[1].p, side.call(1, 26.0, 54.0))
	chores.give(drivers[1], "fix", side.call(0, -50.0, 50.0), cars[0].p + Vector2(-50, 0).rotated(float(cars[0].a)))
	chores.give(drivers[3], "talk", side.call(0, 44.0, 66.0), side.call(0, 72.0, 66.0))
	chores.give(drivers[4], "talk", side.call(0, 72.0, 66.0), side.call(0, 44.0, 66.0))
	chores.give(drivers[5], "watch", side.call(2, -30.0, 62.0), gg.narrows.road)

## At their work, or on their way back into the cabs.
func _drivers_step(dt: float):
	for a in drivers.duplicate():
		if a.has("chore") and stage == "set":
			chores.step(a, dt)
			continue
		if a.has("chore"):
			chores.drop(a)
			a.goal = Vector2.INF
		var to := on(cars[int(a.car)], Vector2(30.0, 46.0))
		a.rush = float(a.get("rush", 0.0)) + dt
		if h.walk(a, to, 120.0, dt) or a.p.distance_to(to) < 24.0 or float(a.rush) > 4.0:
			h.drop(a)
			drivers.erase(a)

func _car(i: int, at: float) -> Dictionary:
	var c := {"i": i, "kind": KINDS[i], "at": at, "sp": 0.0, "st": "roll", "drive": DRIVE_HP * float(s.td().hp), "gun": GUN_HP * float(s.td().hp) if i == 0 else 0.0, "aim": 0.0, "cool": 1.0,
		"off": 0.0, "hit": 0.0, "roll": 0.0, "t": 0.0, "rects": [], "out": false, "empty": false, "open": false, "p": Vector2.ZERO, "a": 0.0, "patched": -1}
	if ride:
		c.th = h.thing("crawler", Vector2.ZERO, BODY_HP * float(s.td().dmg), {"r": 30.0, "pull": 1.1, "plate": 0.5, "car": c})
	_put(c)
	return c

# ----------------------------------------------------------------- the road

func pos(at: float) -> Vector2:
	if at <= 0.0:
		return (road[0] as Vector2) + Vector2(at, 0)
	var d := at
	for i in range(1, road.size()):
		var l: float = (road[i] as Vector2).distance_to(road[i - 1])
		if d <= l:
			return (road[i - 1] as Vector2).lerp(road[i], d / l)
		d -= l
	return (road[-1] as Vector2) + Vector2(d, 0)

func along(p: Vector2) -> float:
	var d := 0.0
	var best := 0.0
	var bd := INF
	for i in range(1, road.size()):
		var a: Vector2 = road[i - 1]
		var b: Vector2 = road[i]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		if q.distance_to(p) < bd:
			bd = q.distance_to(p)
			best = d + a.distance_to(q)
		d += a.distance_to(b)
	return best

func _put(c: Dictionary):
	var a := pos(float(c.at) - 46.0)
	var b := pos(float(c.at) + 46.0)
	c.a = (b - a).angle()
	c.p = (a + b) * 0.5 + Vector2(0, float(c.off))
	if c.has("th"):
		var d := Vector2.from_angle(float(c.a)) * 48.0
		c.th.p = c.p
		c.th.a = (c.p as Vector2) - d
		c.th.b = (c.p as Vector2) + d

## A place on a crawler, in the world.
func on(c: Dictionary, q: Vector2) -> Vector2:
	return (c.p as Vector2) + q.rotated(float(c.a))

func here(c: Dictionary) -> bool:
	return not str(c.st) in ["gone", "lost"] and float(c.at) > -30.0

func inside(c: Dictionary, p: Vector2, by := 0.0) -> bool:
	var q := (p - (c.p as Vector2)).rotated(-float(c.a))
	return absf(q.x) < LONG + by and absf(q.y) < WIDE + by

## It stands there now: something to hide behind and to walk round.
func _solid(c: Dictionary):
	if not (c.rects as Array).is_empty() or ride:
		return
	for k in [-52.0, -17.0, 18.0, 52.0]:
		var r := Rect2(on(c, Vector2(k, 0)) - Vector2(19, 27), Vector2(38, 54))
		c.rects.append(r)
		h.block(r, true)

func _free(c: Dictionary):
	for r in c.rects:
		h.block(r, false)
	c.rects = []

## Out of the way of something that heavy.
func _push(c: Dictionary):
	if not here(c) or not (c.rects as Array).is_empty():
		return
	for e in s.enemies:
		if not e.dead and inside(c, e.p, 6.0):
			e.p = _aside(c, e.p)
	if deck.is_empty() and inside(c, h.me(), 6.0):
		var hard := float(c.sp) > 20.0
		s.player.p = _aside(c, h.me())
		if hard and float(c.get("bump", 0.0)) <= 0.0 and not s.rolls.dodged():
			c.bump = 1.0
			s.hurt_player(16.0, c.p, true)

func _aside(c: Dictionary, p: Vector2) -> Vector2:
	var q := (p - (c.p as Vector2)).rotated(-float(c.a))
	q.y = (WIDE + 9.0) * (1.0 if q.y >= 0.0 else -1.0)
	return s.clear_spot(on(c, q))

# -------------------------------------------------------------------- step

func step(dt: float):
	_rocks(dt)
	_crew(dt)
	for c in cars:
		c.hit = maxf(0.0, float(c.hit) - dt * 4.0)
		c.bump = maxf(0.0, float(c.get("bump", 0.0)) - dt)
	if ride:
		_ride(dt)
	else:
		_hit(dt)
	for c in cars:
		_push(c)
	_bots(dt)

func _hit(dt: float):
	if stage == "set":
		left -= dt
		if left > 0.0:
			return
		stage = "come"
		h.say("Your spotter", str(s.site.name), "There they are. Three of them, nose to tail. Good luck.")
		g.notify("The convoy is on the road", h.WARN)
	_drive(dt)
	_gun(dt)
	if stage == "come":
		if cars.any(func(c): return str(c.st) == "stop"):
			_stopped()
		elif cars.all(func(c): return str(c.st) == "gone"):
			h.fail("The convoy got through")
		return
	if h.over:
		return
	since += dt
	_aid(dt)
	if h.standing() == 0 and queue.is_empty():
		_quiet()
	if cars.all(func(c): return settled(c)) and crates.all(func(k): return str(k.st) in ["up", "in", "left"]):
		_won()

## Nothing more to do about this one.
func settled(c: Dictionary) -> bool:
	return str(c.st) in ["gone", "burnt"] or bool(c.get("done", false))

func _drive(dt: float):
	var stop_at := INF               # behind the one in front
	var held := false                # and that one isn't going anywhere
	for c in cars:
		if str(c.st) == "gone":
			continue
		if not str(c.st) in ["roll", "back"]:
			stop_at = float(c.at) - GAP
			held = true
			continue
		if str(c.st) == "back":
			c.sp = move_toward(float(c.sp), BACK_SPEED, 20.0 * dt)
			c.at = float(c.at) - float(c.sp) * dt
			c.roll = float(c.roll) - float(c.sp) * dt
			_put(c)
			if float(c.at) < 0.0:
				c.st = "gone"
				g.notify("The %s got away" % NAME[str(c.kind)], h.WARN)
			continue
		var lim := stop_at
		if str(rocks.st) == "down" and float(c.at) < float(rocks.at):
			if float(rocks.at) - 128.0 < lim:
				lim = float(rocks.at) - 128.0
				held = true
		var want := SPEED if lim == INF else clampf((lim - float(c.at)) * 0.8 + (0.0 if held else SPEED), 0.0, SPEED)
		c.sp = move_toward(float(c.sp), want, 60.0 * dt)
		c.at = float(c.at) + float(c.sp) * dt
		c.roll = float(c.roll) + float(c.sp) * dt
		_put(c)
		if float(c.sp) > 1.0 and (c.p as Vector2).distance_to(c.get("trod", Vector2.INF)) > 24.0:      # what grew by the road
			c.trod = c.p
			s.flora.lay(on(c, Vector2(-40, 0)), on(c, Vector2(40, 0)), 40.0, 0.95, Vector2.from_angle(float(c.a)))
		if held and lim - float(c.at) < 8.0:
			_halt(c)
		elif charge == "buried" and float(c.at) > ford_at - 26.0 and float(c.at) < ford_at + 60.0:
			_boom(c)
		elif float(c.at) > length - 20.0:
			c.st = "gone"
			g.notify("The %s got through" % NAME[str(c.kind)], h.BAD)
		stop_at = float(c.at) - GAP
		held = str(c.st) == "stop"
		_dust(c, dt)

func _dust(c: Dictionary, dt: float):
	if float(c.sp) > 10.0 and rng.randf() < dt * 7.0 and s.visible_at(c.p, 110.0):
		s.acts.smoke(on(c, Vector2(-70.0, rng.randf_range(-30, 30))), 2.0, 1.1, true)

func _halt(c: Dictionary):
	c.st = "stop"
	c.sp = 0.0
	_solid(c)

## Its drive is gone.
func _wreck_drive(c: Dictionary):
	c.drive = 0.0
	if str(c.st) in ["roll", "back"]:
		_halt(c)
	s.explode(on(c, DRIVE), false, 60.0, 0.0)

func _boom(c: Dictionary):
	charge = "gone"
	s.explode(gg.ford.road, true, 120.0, 90.0)
	c.shaken = true
	_wreck_drive(c)

func _rocks(dt: float):
	if str(rocks.st) != "fall":
		return
	rocks.t = float(rocks.t) + dt
	if float(rocks.t) < FALL_T:
		return
	rocks.st = "down"
	s.shake = 1.3
	g.audio.play("break", Vector2.ZERO)
	for i in range(12):
		s.acts.smoke((rocks.to as Vector2) + Vector2(rng.randf_range(-60, 60), rng.randf_range(-40, 40)), 6.0, 1.5, true)
	if h.me().distance_to(rocks.to) < 58.0 and deck.is_empty():
		s.hurt_player(60.0, rocks.p, true)
		s.player.p = s.clear_spot(h.me() + Vector2(90, 0))
	for e in s.enemies:
		if not e.dead and e.p.distance_to(rocks.to) < 62.0:
			s.hurt_enemy(e, 200.0, rocks.p, true)
	for c in cars:
		if here(c) and not ride and absf(float(c.at) - float(rocks.at)) < ROCK_R:
			c.shaken = true
			_wreck_drive(c)

# ------------------------------------------------------------ the fight

func _stopped():
	stage = "fight"
	since = 0.0
	g.ground.crime(h.m)
	h.say("Convoy", "Open channel", "We're stopped! Everybody out, find them!" if look == "pir" else "Convoy security to all crews: this is a robbery. Dismount and engage.", h.WARN, true)
	g.audio.play("alert", Vector2.ZERO)

func _crew(dt: float):
	for i in range(queue.size() - 1, -1, -1):
		var q: Dictionary = queue[i]
		q.t = float(q.t) - dt
		if float(q.t) > 0.0:
			continue
		queue.remove_at(i)
		var e: Dictionary = h.attacker(s.clear_spot(q.p), h.me(), str(q.role))
		if not ride:
			e.goal = h.me()
	gate_t -= dt
	if gate_t <= 0.0:
		gate_t = 0.6
		for e in s.enemies:
			if not e.dead and e.has("march"):
				e.goal = _goal(e)
	if ride or stage != "fight" and stage != "take":
		return
	for c in cars:
		if str(c.st) == "stop" and not bool(c.out):
			c.out = true
			var tier: int = s.tier_n()
			var n: int = [2 + tier / 2, 2 + tier / 3, 1 + tier / 2][int(c.i)]
			if c.get("shaken", false):
				n = maxi(1, n - 2)       # the ones who were sitting over it
			for k in range(n):
				queue.append({"t": 0.9 + 0.7 * k, "p": on(c, Vector2(40.0 - 34.0 * k, 50.0 if k % 2 == 0 else -50.0)), "role": "heavy" if tier >= 2 and int(c.i) == 1 and k == 0 else ""})
		if str(c.st) == "stop" and str(c.kind) == "cage" and s.tier_n() >= 2 and since > BACK_AFTER and float(c.drive) > 0.0 and not bool(c.get("tried", false)) and not bool(c.open):
			c.tried = true
			c.st = "back"
			_free(c)
			g.notify("The prison crawler is backing away: shoot out its drive", h.BAD)

func _goal(e: Dictionary) -> Vector2:
	if not ride:
		return h.me()
	var best: Vector2 = h.me()
	var bd: float = e.p.distance_to(best) * 1.3
	for c in cars:
		if here(c) and e.p.distance_to(c.p) < bd:
			bd = e.p.distance_to(c.p)
			best = c.p
	return best

## The gun on the lead crawler's roof.
func _gun(dt: float):
	var c: Dictionary = cars[0]
	if float(c.gun) <= 0.0 or not here(c) or str(c.st) == "burnt":
		return
	var p := on(c, GUN)
	var d: Vector2 = h.me() - p
	c.cool = float(c.cool) - dt
	var on_you: bool = not s.dead and d.length() < 340.0 and s.los(p, h.me())
	c.aim = rotate_toward(float(c.aim), d.angle() if on_you else float(c.a), 1.7 * dt)
	if not on_you or float(c.cool) > 0.0 or absf(angle_difference(float(c.aim), d.angle())) > 0.2:
		return
	# four rounds and a breath
	c.shots = int(c.get("shots", 0)) + 1
	c.cool = 0.14 if int(c.shots) % 4 != 0 else 1.5
	var a: float = float(c.aim) + rng.randf_range(-0.09, 0.09)
	s.bullets.append({"p": p + Vector2.from_angle(a) * 30.0, "v": Vector2.from_angle(a) * s.BULLET_SPEED * 0.75, "dmg": 4.5 * float(s.td().dmg), "player": false,
		"life": 360.0 / (s.BULLET_SPEED * 0.75), "col": Color("#ffb06a")})
	s.feel.other_shot({"p": p}, a, "smg", Color("#ffb06a"))

func _aid(dt: float):
	aid -= dt
	if aid > 0.0 or aids >= 1 + s.tier_n() / 2:
		return
	aid = AID_T
	aids += 1
	var near_: Vector2 = h.me()
	var p: Vector2 = Dropships.spot(s, near_, 380.0)
	if p == Vector2.INF:
		return
	Dropships.call_in(s, str(h.m.foe), 2 + (s.tier_n() + 1) / 2, p, "", func(e): h.march(e, h.me()))
	g.notify("More of them are landing", h.BAD)

## The shooting has stopped: the driver comes out with their hands up.
func _quiet():
	if stage == "fight" and since > 5.0 and not cars.any(func(c): return str(c.st) in ["roll", "back"]):
		stage = "take"
		cars[0].gun = 0.0
		if str(cars[0].st) == "stop":
			cars[0].done = true
		var c: Dictionary = cars[1]
		if str(c.st) == "stop":
			var at: Vector2 = s.clear_spot(on(c, Vector2(70, 58)))
			driver = h.person(at, h.Folk.make("dockhand", absi(int(h.m.seed)) % 9000), {"arms": "up", "kneel": true, "stay": true, "face": PI * 0.5})
		g.notify("That's all of them. Be quick: more will come", h.TEAL)

## Is the driver there, with something to say (site_offer.gd "medicine")?
func begs() -> bool:
	return not driver.is_empty() and str(cars[1].st) == "stop" and (crates.is_empty() or crates.any(func(k): return bool(k.meds) and str(k.st) == "wait"))

## What you said to the driver.
func told(leave_it: bool):
	for k in crates:
		if bool(k.meds) and str(k.st) == "wait" and leave_it:
			k.st = "left"
	_driver_off()

func _driver_off():
	if not driver.is_empty():
		driver.kneel = false
		driver.arms = ""
		h.send_off(driver, 900.0)
		driver = {}

func _won():
	var k := 0.0
	var n := 0
	for c in cars:
		if str(c.st) != "gone":
			k += float(SHARE[str(c.kind)])
			n += 1
	h.m.reward = g.pay.tidy(float(h.m.reward) * k)
	h.m.gone = 3 - n
	h.m.freed = freed
	stage = "won"
	_driver_off()
	h.finish("%d of 3 crawlers%s" % [n, ", %d prisoners free" % freed if freed > 0 else ""])

# ------------------------------------------------------------- the cargo

func _unload():
	var c: Dictionary = cars[1]
	c.empty = true
	c.done = true
	var units: int = 3 + 2 * s.tier_n()
	for i in range(LOAD.size()):
		var meds := i == 0
		crates.append({"p": s.clear_spot(on(c, Vector2(-42.0 + 28.0 * i, 58.0))), "id": LOAD[i][0], "name": LOAD[i][1], "n": units, "size": "1x2", "meds": meds,
			"st": "left" if meds and str(h.m.get("dil", "")) == "medicine" and str(h.m.get("dil_end", "")) == "take" else "wait"})
	g.notify("The loader robots are on their way for it", h.TEAL)

func _bots(dt: float):
	for b in bots:
		b.k = float(b.k) + dt
		var going: bool = not (b.path as Array).is_empty() and float(b.wait) <= 0.0
		CargoFx.step_bot(b, dt, going)
		if float(b.wait) > 0.0:
			b.wait = float(b.wait) - dt
			continue
		if going:
			var d: Vector2 = (b.path[0] as Vector2) - b.p
			var l := BOT_PACE * dt
			if d.length() <= l:
				b.p = b.path.pop_front()
				if (b.path as Array).is_empty():
					_bot_there(b)
			else:
				b.p = (b.p as Vector2) + d.normalized() * l
				b.face = lerp_angle(float(b.face), d.angle(), minf(1.0, dt * 10.0))
			continue
		if (b.job as Dictionary).is_empty():
			for k in crates:
				# (the medicine last: someone may still ask for it)
				if str(k.st) == "wait" and not k.has("bot") and (not bool(k.meds) or not h.s.SiteOffer.is_open(s) and str(g.dilemmas.open_key(h.m)) != "medicine"):
					k.bot = true
					b.job = k
					b.stage = "fetch"
					b.path = h.nav.route(b.p, (k.p as Vector2) + Vector2(0, 16))
					if (b.path as Array).is_empty():
						b.path = [k.p]
					break

func _bot_there(b: Dictionary):
	var k: Dictionary = b.job
	if k.is_empty():
		return
	if str(b.stage) == "fetch":
		if str(k.st) == "left":
			b.job = {}
			return
		b.stage = "home"
		k.st = "up"
		CargoFx.bot_take(b, str(k.size), k.p)
		b.wait = 0.5
		b.path = h.nav.route(b.p, (s.ramp_p as Vector2) + Vector2(0, 20))
		g.audio.play("clamp", Vector2.ZERO, -8.0)
		if (b.path as Array).is_empty():
			_stow(b, k)
	else:
		_stow(b, k)

func _stow(b: Dictionary, k: Dictionary):
	k.st = "in"
	b.job = {}
	b.path = []
	b.wait = 0.4
	CargoFx.bot_put(b, (b.p as Vector2) + Vector2.from_angle(float(b.face)) * CargoFx.BOT_GRIP, float(b.face))
	var put: int = g.hold.load_units(str(k.id), int(k.n))
	if put > 0:
		g.notify("Loader robot stowed %d %s in your hold" % [put, str(k.name).to_lower()], Color("#56d8ff"))
	if put < int(k.n):
		g.notify("Hold full: %d %s left behind" % [int(k.n) - put, str(k.name).to_lower()], h.WARN)

func _open():
	var c: Dictionary = cars[2]
	c.open = true
	c.done = true
	var n: int = 3 + s.tier_n() / 2
	for i in range(n):
		var a: Dictionary = h.person(s.clear_spot(on(c, Vector2(-34.0 + 9.0 * i, 48.0 + 8.0 * (i % 2)))), h.Folk.make(["flannel", "overalls", "poncho", "medic", "jacket"][i % 5], absi(int(h.m.seed)) % 7000 + i * 31), {"face": PI * 0.5})
		h.send_off(a, 900.0)
		a.leave_t = 60.0
	freed += n
	g.audio.play("clamp", Vector2.ZERO)
	h.say("A prisoner", str(s.site.name), "It's open! Go, go! There's a farm down the valley that'll take us. Thank you, whoever you are.")

func _burn(c: Dictionary):
	c.st = "burnt"
	c.t = 0.0
	s.explode(on(c, Vector2(-20, 0)), false, 70.0, 0.0)
	if str(c.kind) == "haul":
		_driver_off()

# ------------------------------------------------------------- the escort

func front() -> Dictionary:
	for c in cars:
		if here(c):
			return c
	return {}

func _ride(dt: float):
	if stage == "won" or h.over:
		return
	_escort_gun(dt)
	_drivers_step(dt)
	var f := front()
	if f.is_empty():
		h.fail("Every crawler was lost")
		return
	if stage == "set":
		left -= dt
		if left <= 0.0:
			_go()
		return
	if stage == "go":
		for st in stops:
			if str(st.st) == "" and float(f.at) + LONG > float(st.at):
				_trap(st)
				break
	elif stage == "halt":
		since += dt
		var here_: int = h.standing()
		if not bool(cur.get("second", false)) and since > 13.0 and s.tier_n() >= 2:
			cur.second = true
			_raid(1 + s.tier_n() / 2, 0.0)
		if bool(cur.get("fixed", false)) and here_ <= 1 and queue.is_empty() and s.ships.is_empty():
			cur.st = "done"
			cur = {}
			stage = "go"
			h.say("Driver Tamsin", str(s.site.name), "That's got it. Rolling! Here, catch: magazines.")
			g.loadout.restock()
			for c in cars:
				if here(c):
					h.mend(c.th, 0.25)       # the crews do what they can
	# drive: nose to tail, round what is left of the ones they lost
	var ahead := INF
	var going := stage == "go"
	for c in cars:
		if not here(c):
			continue
		var lim := ahead - GAP
		var want := RIDE_SPEED if going else 0.0
		if ahead < INF:
			want = clampf((lim - float(c.at)) * 0.8, 0.0, RIDE_SPEED * 1.15) if going or lim - float(c.at) > 12.0 else 0.0
		c.sp = move_toward(float(c.sp), want, 50.0 * dt)
		c.at = float(c.at) + float(c.sp) * dt
		c.roll = float(c.roll) + float(c.sp) * dt
		var off := 0.0
		for w in cars:
			if str(w.st) == "lost" and absf(float(w.at) - float(c.at)) < 200.0:
				off = 84.0
		c.off = move_toward(float(c.off), off, 34.0 * dt * clampf(float(c.sp) / 30.0, 0.0, 1.0))
		_put(c)
		_dust(c, dt)
		ahead = float(c.at)
		if float(c.at) > length - 30.0:
			c.st = "gone"
			c.safe = true
			c.th.off = true
			if not deck.is_empty() and is_same(deck.c, c):
				_hop()
	_riding()
	if cars.all(func(c): return str(c.st) in ["gone", "lost"]):
		var n := cars.filter(func(c): return bool(c.get("safe", false))).size()
		if n == 0:
			h.fail("Every crawler was lost")
			return
		stage = "won"
		h.m.gone = 3 - n
		h.m.reward = g.pay.tidy(float(h.m.reward) * [0.0, 0.5, 0.75, 1.0][n])
		h.say("Driver Tamsin", str(s.site.name), "We're through. All of us! First round's on the crew." if n == 3 else "We're through. Not all of us. But we're through.")
		h.finish("%d of 3 crawlers got through" % n)

## The lead's roof gun is on your side here.
func _escort_gun(dt: float):
	var c: Dictionary = cars[0]
	if not here(c):
		return
	var p := on(c, GUN)
	c.cool = float(c.cool) - dt
	c.look = float(c.get("look", 0.0)) - dt
	if float(c.look) <= 0.0:
		c.look = 0.3
		c.on = {}
		var bd := 320.0
		for e in s.enemies:
			if not e.dead and not e.get("surrendered", false) and e.p.distance_to(p) < bd and s.los(p, e.p):
				bd = e.p.distance_to(p)
				c.on = e
	var e: Dictionary = c.get("on", {})
	var way := float(c.a) if e.is_empty() or e.dead else ((e.p as Vector2) - p).angle()
	c.aim = rotate_toward(float(c.aim), way, 2.4 * dt)
	if e.is_empty() or e.dead or float(c.cool) > 0.0 or absf(angle_difference(float(c.aim), way)) > 0.15:
		return
	c.shots = int(c.get("shots", 0)) + 1
	c.cool = 0.16 if int(c.shots) % 4 != 0 else 1.3
	h.friendly(p + Vector2.from_angle(float(c.aim)) * 14.0, float(c.aim) + rng.randf_range(-0.06, 0.06), 6.0 * float(s.td().hp), 360.0, "smg", Color("#9affc8"))

func _go():
	stage = "go"
	g.audio.play("contract", Vector2.ZERO, -4.0)
	h.say("Driver Tamsin", str(s.site.name), "All crews, we're moving. Climb on if you like the view.")

func _trap(st: Dictionary):
	st.st = "on"
	cur = st
	stage = "halt"
	since = 0.0
	match str(st.k):
		"ridge":
			s.explode(on(front(), DRIVE), false, 50.0, 0.0)
			h.say("Driver Tamsin", str(s.site.name), "They're up on the ridge! They've hit our drive. Somebody patch it, somebody shoot back!", h.WARN)
		"narrows":
			rocks.st = "fall"
			rocks.t = 0.0
			h.say("Driver Tamsin", str(s.site.name), "Rocks! The road's blocked. Clear it while we hold them off!", h.WARN)
		"ford":
			charge = "buried"
			h.say("Driver Tamsin", str(s.site.name), "Stop, stop! There's something buried in the ford. Dig it out, and mind your fingers.", h.WARN)
	_raid([2, 3, 1][stops.find(st)] + s.tier_n(), 0.6)
	if str(st.k) == "ford":
		var p: Vector2 = Dropships.spot(s, h.me(), 400.0)
		if p != Vector2.INF:
			Dropships.call_in(s, str(h.m.foe), 2 + s.tier_n() / 2, p, "", func(e): h.march(e, front().get("p", h.me())))
	g.audio.play("alert", Vector2.ZERO)

## They come at the convoy from wherever it can't see.
func _raid(n: int, wait: float):
	var c: Vector2 = front().p
	for i in range(n):
		var p := Vector2.INF
		if cur.get("k", "") == "ridge" and i % 2 == 0:
			p = (gg.ridge.spot as Vector2) + Vector2(rng.randf_range(-170, 170), rng.randf_range(-14, 20))
		else:
			for _k in range(6):
				p = h.nav.spot(Rect2(c - Vector2(620, 330), Vector2(1240, 660)), rng, true, c, 330.0)
				if p != Vector2.INF and s.map.reached[Gen_idx(p)] != 0:
					break
		if p != Vector2.INF:
			queue.append({"t": wait + 0.5 * i, "p": p, "role": "heavy" if s.tier_n() >= 2 and i == 3 and str(h.m.foe) != "husk" else ""})

func Gen_idx(p: Vector2) -> int:
	return h.Gen.idx(h.Gen.tile_of(p).x, h.Gen.tile_of(p).y)

func _side(c: Dictionary) -> float:
	return 1.0 if (h.me() - (c.p as Vector2)).rotated(-float(c.a)).y >= 0.0 else -1.0

func _fix_at() -> Vector2:
	match str(cur.get("k", "")):
		"ridge":
			return on(front(), Vector2(DRIVE.x, 52.0 * _side(front())))      # from whichever side you are on
		"narrows":
			return (rocks.to as Vector2) + Vector2(-58, 26)
		"ford":
			return gg.ford.road
	return Vector2.INF

func _fixed():
	cur.fixed = true
	match str(cur.get("k", "")):
		"narrows":
			rocks.st = "clear"
			for i in range(8):
				s.acts.smoke((rocks.to as Vector2) + Vector2(rng.randf_range(-50, 50), rng.randf_range(-30, 30)), 4.0, 1.3, true)
		"ford":
			charge = "gone"
	g.audio.play("contract", Vector2.ZERO, -8.0)
	g.notify("That's done: hold them off until it's clear", h.TEAL)

func lost(th: Dictionary, _from: Vector2):
	var c: Dictionary = th.car
	c.st = "lost"
	c.sp = 0.0
	if not deck.is_empty() and is_same(deck.c, c):
		_hop()
	s.explode(c.p, false, 90.0, 0.0)
	h.m.gone = int(h.m.get("gone", 0)) + 1
	g.notify("The %s is lost" % NAME[str(c.kind)], h.BAD)

## You stand on its deck and walk about on it; it carries you.
func _riding():
	if deck.is_empty():
		return
	var c: Dictionary = deck.c
	var off: Vector2 = (deck.off as Vector2) + (h.me() - (deck.p as Vector2)).rotated(-float(c.a))
	if absf(off.y) > 27.0 or absf(off.x) > 70.0:
		_hop()
		return
	deck.off = off
	deck.p = on(c, off)
	s.player.p = deck.p

func _climb(c: Dictionary):
	deck = {"c": c, "off": Vector2(-20.0 if str(c.kind) == "lead" else -4.0, 0)}
	deck.p = on(c, deck.off)
	s.player.p = deck.p
	g.audio.play("clamp", Vector2.ZERO, -6.0)

func _hop():
	var c: Dictionary = deck.c
	deck = {}
	s.player.p = _aside(c, h.me())
	g.audio.play("clamp", Vector2.ZERO, -8.0)

# ------------------------------------------------------- rounds and blasts

func shot(b: Dictionary, q: Vector2):
	if ride:
		return
	if str(rocks.st) == "loose" and Geometry2D.get_closest_point_to_segment(rocks.p, b.p, q).distance_to(rocks.p) < 34.0:
		b.life = -1.0
		_let_go()
		return
	for c in cars:
		if not here(c) or str(c.st) == "burnt" or (c.p as Vector2).distance_to(q) > 130.0:
			continue
		var dmg := float(b.dmg)
		var high: bool = s.elev(b.get("from", h.me())) > s.elev(c.p) + 0.9
		if float(c.drive) > 0.0 and Geometry2D.get_closest_point_to_segment(on(c, DRIVE), b.p, q).distance_to(on(c, DRIVE)) < 24.0:
			b.life = -1.0
			c.hit = 1.0
			s.acts.chips(q, -(b.v as Vector2).normalized(), 3, 20.0, "vx_act_spark")
			_hurt_drive(c, dmg * (HIGH_K if high else 1.0))
			return
		if float(c.gun) > 0.0 and Geometry2D.get_closest_point_to_segment(on(c, GUN), b.p, q).distance_to(on(c, GUN)) < 15.0:
			b.life = -1.0
			s.acts.chips(q, -(b.v as Vector2).normalized(), 3, 34.0, "vx_act_spark")
			_hurt_gun(c, dmg)
			return
		if inside(c, q, -8.0) and not high:
			b.life = -1.0
			s.acts.chips(q, -(b.v as Vector2).normalized(), 2, 18.0, "vx_act_spark", 0.7)
			return

func _hurt_drive(c: Dictionary, dmg: float):
	if float(c.drive) <= 0.0:
		return
	c.drive = float(c.drive) - dmg
	if float(c.drive) <= 0.0:
		_wreck_drive(c)
		g.notify("Its drive is gone", h.GOOD)

func _hurt_gun(c: Dictionary, dmg: float):
	c.gun = maxf(0.0, float(c.gun) - dmg)
	if float(c.gun) <= 0.0:
		s.explode(on(c, GUN), false, 30.0, 0.0)
		g.notify("The roof gun is out", h.GOOD)

func blast(p: Vector2, r: float, dmg: float):
	if ride:
		return
	for c in cars:
		if not here(c) or str(c.st) == "burnt":
			continue
		if on(c, DRIVE).distance_to(p) < r + 14.0:
			_hurt_drive(c, dmg * 1.6)
		if float(c.gun) > 0.0 and on(c, GUN).distance_to(p) < r:
			_hurt_gun(c, dmg)
	if str(rocks.st) == "loose" and (rocks.p as Vector2).distance_to(p) < r:
		_let_go()

func _let_go():
	rocks.st = "fall"
	rocks.t = 0.0
	g.audio.play("break", Vector2.ZERO, -6.0)

# ---------------------------------------------------------- near, use, text

func near() -> Dictionary:
	var me: Vector2 = h.me()
	var k: String = h.key()
	if ride:
		return _near_ride(me, k)
	if stage in ["set", "come", "fight"]:
		if str(rocks.st) in ["prop", "loose"] and me.distance_to(rocks.p) < 58.0:
			return {"do": "loosen" if str(rocks.st) == "prop" else "drop", "at": rocks.p, "text": "%s %s" % [k, "Loosen the rocks" if str(rocks.st) == "prop" else "Let the rocks go"]}
		if charge == "none" and me.distance_to(gg.ford.road) < 46.0:
			return {"do": "bury", "at": gg.ford.road, "text": "%s Bury the charge here" % k}
	if stage == "set" and me.distance_to(gg.ridge.spot) < 60.0 and left > 4.0:
		return {"do": "ready", "at": gg.ridge.spot, "text": "%s You are ready: wait here for them" % k}
	if stage != "take" or h.standing() > 0:
		return {}
	var by: Array = cars.filter(func(c): return str(c.st) == "stop")
	by.sort_custom(func(a, b): return me.distance_to(a.p) < me.distance_to(b.p))
	for c in by:
		if str(c.kind) == "haul" and not bool(c.empty) and me.distance_to(on(c, Vector2(0, 50.0 * _side(c)))) < 44.0:
			return {"do": "unload", "at": on(c, Vector2(0, 40.0 * _side(c))), "text": "%s Unload it: the robots will carry it to your ship" % k}
		if str(c.kind) == "cage" and not bool(c.open) and me.distance_to(on(c, Vector2(-32, 50))) < 40.0:
			return {"do": "cut", "at": on(c, Vector2(-32, 34)), "text": "%s Cut the lock" % k}
		if me.distance_to(on(c, Vector2(84, 0))) < 42.0 or me.distance_to(on(c, Vector2(-88, 0))) < 38.0:
			if str(c.kind) == "cage" and not bool(c.open):
				return {"do": "", "at": c.p, "text": "There are people in there: get them out first"}
			return {"do": "burn", "at": me, "ref": c, "text": "%s Set the %s alight" % [k, NAME[str(c.kind)]]}
	return {}

func _near_ride(me: Vector2, k: String) -> Dictionary:
	if stage == "set":
		var c: Dictionary = cars[0]
		if inside(c, me, 46.0):
			return {"do": "go", "at": c.p, "text": "%s Tell them to roll" % k}
	if stage == "halt" and not bool(cur.get("fixed", false)) and deck.is_empty() and str(rocks.st) != "fall" and me.distance_to(_fix_at()) < 50.0:
		return {"do": "mend", "at": _fix_at(), "text": "%s %s" % [k, RIDE_FIX[str(cur.k)][0]]}
	if not deck.is_empty():
		return {"do": "hop", "at": me + Vector2(0, 40), "text": "%s Jump down" % k}
	for c in cars:
		if here(c) and inside(c, me, 30.0):
			if stage == "halt" and float(c.th.hp) < float(c.th.max) * 0.7 and int(c.patched) != stops.find(cur):
				return {"do": "patch", "at": me, "ref": c, "text": "%s Patch the %s's hull" % [k, NAME[str(c.kind)]]}
			return {"do": "climb", "at": c.p, "ref": c, "text": "%s Climb on" % k}
	return {}

func use(what: String, ref):
	match what:
		"loosen":
			h.hold("rocks", rocks.p, LOOSE_T, "Loosening the rocks", func():
				rocks.st = "loose"
				g.notify("One push and they come down. Wait for the convoy", h.TEAL), 60.0)
		"drop":
			_let_go()
		"bury":
			h.hold("bury", gg.ford.road, BURY_T, "Burying the charge", func():
				charge = "buried"
				g.notify("It goes off under the first one to drive over it", h.TEAL), 50.0)
		"ready":
			left = 3.0
		"unload":
			_unload()
		"cut":
			h.hold("cut", on(cars[2], Vector2(-32, 34)), CUT_T / g.kith.cut_k(), "Cutting the lock", _open, 46.0, "cut")
		"burn":
			h.hold("burn", h.me(), BURN_T, "Setting it alight", func(): _burn(ref), 40.0)
		"go":
			_go()
		"mend":
			h.hold("mend", _fix_at(), float(RIDE_FIX[str(cur.k)][1]), str(RIDE_FIX[str(cur.k)][0]), _fixed, 52.0)
		"patch":
			h.hold("patch", h.me(), 3.0, "Patching the hull", func():
				ref.patched = stops.find(cur)
				h.mend(ref.th, 0.4), 30.0)
		"climb":
			_climb(ref)
		"hop":
			_hop()

func strike() -> bool:
	return false

func pace() -> float:
	return 1.0

func lift() -> float:
	return 24.0 if not deck.is_empty() else 0.0

## From the ledge the camera looks down at the road.
func lean() -> Vector2:
	if ride or not stage in ["set", "come", "fight"]:
		return Vector2.ZERO
	var r := pos(along(h.me()))
	return Vector2(0, 76) if r.y - h.me().y > 70.0 and r.y - h.me().y < 260.0 and s.elev(h.me()) > s.elev(r) + 0.9 else Vector2.ZERO

func heat() -> float:
	match stage:
		"set":
			return 0.7
		"come", "go":
			return 1.3
		"take":
			return 1.4
	return 2.6

func leaving() -> String:
	if stage == "set":
		return ""
	return "You took off and left the crawlers on the road" if ride else "You took off before the convoy was dealt with"

func text() -> String:
	if ride:
		match stage:
			"set":
				return "Talk to the driver of the lead crawler when you are ready"
			"go":
				return "Ride with the convoy"
			"halt":
				return str(RIDE_FIX[str(cur.k)][0]) if not bool(cur.get("fixed", false)) else "Hold them off until it's clear"
		return "The convoy is through"
	match stage:
		"set":
			return "Choose your spot: the convoy is here in %d:%02d" % [int(left) / 60, int(left) % 60]
		"come":
			return "Stop the convoy"
		"fight":
			return "Fight off the guards"
		"take":
			return "Take the cargo, free the prisoners, or burn it"
	return "The convoy is dealt with"

func hud() -> Array:
	var out: Array = []
	if ride:
		var n := cars.filter(func(c): return str(c.st) != "lost").size()
		out.append(["Crawlers: %d of 3" % n, h.GOOD if n == 3 else h.WARN])
	else:
		if stage in ["set", "come"]:
			if str(rocks.st) == "loose":
				out.append(["The rocks are loose: let them go as they pass", h.TEAL])
			if charge == "buried":
				out.append(["The charge is in the ford", h.TEAL])
		if stage == "take":
			if str(cars[1].st) == "stop" and not bool(cars[1].empty):
				out.append(["Unload the cargo crawler", h.TEAL])
			if str(cars[2].st) == "stop" and not bool(cars[2].open):
				out.append(["Free the prisoners in the last one", h.TEAL])
			var w := crates.filter(func(k): return str(k.st) == "wait").size()
			if w > 0:
				out.append(["Crates still to collect: %d" % w, h.TEAL])
		if stage in ["fight", "take"] and aids < 1 + s.tier_n() / 2 and aid < 25.0:
			out.append(["More of them in %d s" % ceili(aid), h.BAD])
	if h.standing() > 0:
		out.append(["%d still standing" % (h.standing() + queue.size()), h.WARN])
	return out

# ------------------------------------------------------------ playtest bot

## dev: where the playtest bot goes (foot_bot.gd): it buries the charge, then
## loosens the rocks and waits by them; riding, it stays with the lead.
func bot_goal() -> Vector2:
	if not h.toil.is_empty():
		return h.me()
	if ride:
		if stage == "halt" and not bool(cur.get("fixed", false)):
			return _fix_at()
		return on(front(), Vector2(0, 62.0 * _side(front()))) if not front().is_empty() else h.me()
	if stage == "set" and charge == "none":
		return gg.ford.road
	if stage in ["set", "come"]:
		return (rocks.p as Vector2) + Vector2(0, -20)
	if stage == "take":
		if str(cars[1].st) == "stop" and not bool(cars[1].empty):
			return _bot_way(on(cars[1], Vector2(0, 54.0 * _side(cars[1]))))
		if str(cars[2].st) == "stop" and not bool(cars[2].open):
			return _bot_way(on(cars[2], Vector2(-32, 54)))
		return h.me()
	for c in cars:
		if str(c.st) == "back":
			return on(c, Vector2(0, 80))
	return cars[1].p + Vector2(0, 70)

## (its own map was made before the crawlers stopped there)
func _bot_way(p: Vector2) -> Vector2:
	for q in h.nav.route(h.me(), p):
		if h.me().distance_to(q) > 20.0:
			return q
	return p

func bot_wants(what: String) -> bool:
	if what == "drop":
		return cars.any(func(c): return absf(float(c.at) - float(rocks.at)) < 40.0)
	return what in ["bury", "loosen", "unload", "cut", "go", "mend"]

# ----------------------------------------------------------------- drawing

func draw(v):
	_draw_rocks(v)
	if charge == "buried" and s.visible_at(gg.ford.road, 30.0):
		v.put("vx_cv_buried", gg.ford.road, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(gg.ford.road), (gg.ford.road as Vector2).y - 6.0)
	for c in cars:
		if here(c) or str(c.st) == "lost":
			_draw_car(v, c)
	for k in crates:
		if str(k.st) in ["wait", "left"] and s.visible_at(k.p, 30.0):
			if bool(k.meds):
				v.put("vx_cv_meds", k.p, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(k.p), k.p.y)
			else:
				v.put("vx_int_crate_" + str(k.size), k.p, 0.0, 1.0, CargoFx.tint(str(k.id)), s.ground_lift(k.p), k.p.y)
	for b in bots:
		if s.visible_at(b.p, 40.0):
			CargoFx.draw_bot(v, b, Color(float(s.SITE_SLOT) / 255.0, 0, 0, 1), CargoFx.tint(str(b.job.get("id", ""))) if not (b.job as Dictionary).is_empty() else Color(0, 0, 0, 1), s.ground_lift(b.p))

func _draw_rocks(v):
	var p: Vector2 = rocks.p
	var to: Vector2 = rocks.to
	match str(rocks.st):
		"prop", "loose":
			if s.visible_at(p, 90.0):
				var sh := Vector2(sin(s.t * 21.0) * 0.8, 0) if str(rocks.st) == "loose" else Vector2.ZERO
				v.put("vx_cv_fall_0", p + sh, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(p), p.y)
		"fall":
			var k: float = clampf(float(rocks.t) / FALL_T, 0.0, 1.0)
			var q: Vector2 = p.lerp(to, k)
			v.put("vx_cv_fall_1", q, k * 1.4, 1.0, Color(0, 0, 0, 1), lerpf(s.ground_lift(p), s.ground_lift(to), k * k) + 26.0 * sin(k * PI), q.y + 30.0)
			if rng.randf() < 0.5:
				s.acts.smoke(q, 6.0, 1.2, true)
		"down", "clear":
			if s.visible_at(to, 90.0):
				v.put("vx_cv_fall_%d" % (2 if str(rocks.st) == "down" else 3), to, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(to), to.y)

func _draw_car(v, c: Dictionary):
	if not s.visible_at(c.p, 120.0):
		return
	var a := float(c.a)
	var p: Vector2 = c.p
	var z: float = s.ground_lift(p)
	var o := p.y + 8.0
	if not deck.is_empty() and is_same(deck.c, c):
		o = minf(o, h.me().y - 3.0)      # you stand on it
	var col := Color(0, 0, 0.35 * float(c.th.hit) if c.has("th") else 0.0, 1)
	if str(c.st) in ["burnt", "lost"]:
		v.put("vx_cv_wreck_" + str(c.kind), p, a, 1.0, Color(0, 0, 0, 1), z, o)
		for i in range(3):
			var q := on(c, Vector2(-44.0 + 38.0 * i, -6.0 + 9.0 * (i % 2)))
			Blasts.flame(v, q, s.t + i * 0.9, 0.9 + 0.25 * i, 0.0, z + 16.0, o + 2.0 + i)
		v.add_light(p, z + 40.0, 170.0, Color(1.0, 0.55, 0.24), 1.1 + 0.25 * sin(s.t * 11.0))
		if rng.randf() < 0.08:
			s.acts.smoke(p, 40.0, 1.7)
		return
	var fr := posmod(int(float(c.roll) / 3.0), 4)
	v.put("vx_cv_tracks_%d" % fr, p, a, 1.0, col, z, o)
	var body := str(c.kind)
	if body == "haul" and bool(c.empty):
		body = "haul_empty"
	elif body == "cage" and bool(c.open):
		body = "cage_open"
	var bob: float = sin(s.t * 9.0 + float(c.i) * 2.0) * 0.5 * clampf(float(c.sp) / 30.0, 0.0, 1.0)
	v.put("vx_cv_%s_%s" % [look, body], p, a, 1.0, col, z + bob, o + 0.3)
	if str(c.kind) == "lead":
		var q := on(c, GUN)
		v.put("vx_cv_gun", q, float(c.aim), 1.0, col, z + bob + 42.0, o + 0.6)
		if not ride and float(c.gun) <= 0.0:
			Blasts.flame(v, q, s.t, 0.4, 0.0, z + 50.0, o + 0.9)
	if float(c.drive) <= 0.0 or ride and str(cur.get("k", "")) == "ridge" and not bool(cur.get("fixed", false)) and is_same(front(), c):
		var q := on(c, DRIVE)
		v.put("vx_cv_drive", q, a, 1.0, Color(0, 0, 0, 1), z + 22.0, o + 0.5)
		Blasts.flame(v, q, s.t + 0.4, 0.7, 0.0, z + 40.0, o + 1.0)
		if rng.randf() < 0.1:
			s.acts.smoke(q, 46.0, 1.4)
	var nose := on(c, Vector2(96, 0))
	v.add_light(nose, z + 26.0, 95.0, Color(1.0, 0.86, 0.62), 0.8)

func fx():
	for c in cars:
		if not here(c) or not s.visible_at(c.p, 110.0) or str(c.st) == "burnt":
			continue
		if ride:
			if float(c.th.hp) < float(c.th.max):
				h.bar(c.p, 74.0, float(c.th.hp) / float(c.th.max), Color(0.45, 0.95, 0.75), 60.0)
		elif stage != "take" and float(c.drive) > 0.0 and float(c.drive) < DRIVE_HP * float(s.td().hp):
			h.bar(on(c, DRIVE), 66.0, float(c.drive) / (DRIVE_HP * float(s.td().hp)), h.WARN, 40.0)
	if not ride and stage in ["set", "come"]:
		if str(rocks.st) == "loose" and s.visible_at(rocks.to, 80.0):
			h.ring(rocks.to, 1.0, h.TEAL, 46.0)

func over_hud():
	if ride:
		if stage == "halt" and not bool(cur.get("fixed", false)) and s.visible_at(_fix_at(), 40.0):
			h.label(_fix_at(), str(RIDE_FIX[str(cur.k)][0]), h.TEAL, 44.0)
		return
	if stage == "set":
		for k in SPOTS:
			var p: Vector2 = {"ridge": gg.ridge.spot, "narrows": rocks.p, "ford": gg.ford.road}[k]
			if s.visible_at(p, 40.0) and h.me().distance_to(p) > 60.0:
				h.label(p, SPOTS[k], h.TEAL, 60.0)
	for c in cars:
		if str(c.st) in ["roll", "back"] and here(c) and s.visible_at(on(c, DRIVE), 20.0) and float(c.drive) > 0.0:
			h.label(on(c, DRIVE), "Drive", h.WARN, 84.0)
