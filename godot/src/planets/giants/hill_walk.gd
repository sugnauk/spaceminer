extends "res://src/planets/giants/giant_hunt.gd"
## "The hill gets up" (the side story Higher Ground): a hunt whose signs and
## bait are a story. Settlers have built a village on a sleeping Hillback, and
## it is waking.
##   doors  three households round its foot won't leave. Knock on each door;
##          it shakes as it wakes, and stones roll off it
##   walk   it is up, with two people and three roofs on its back, and treads
##          on whatever is in its way. A herding horn brings it, and it lies
##          down there to listen: get a rope up to them. Then choose:
##   over   lead it home: switch the stock fence off, blow the long horn out
##          on the trail, and it lies down there and is a hill again
##   wake   or blow the hunters' horn by the rocks. From there on it is the
##          hunt as it is everywhere (giant_hunt.gd): wake, fight, run, last
## The terms (contract.hunt) keep it all over a landing: way ("" | "led" |
## "slain"), stage ("" | "up" | "cut"), out: [houses], flat: [houses], yard:
## [things trodden flat], freed, fence_off. The lines said here are in the
## step's `says` (tools/content_side_stories.py). The beast is walking_hill.gd,
## the models are hill_village.py and settlement.py.

const Walking := preload("res://src/planets/giants/walking_hill.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Cast := preload("res://src/onfoot/cast.gd")
const ROCKS := [[0.13, 0.14], [0.30, 0.14], [0.47, 0.63], [0.73, 0.20], [0.91, 0.50], [0.63, 0.92]]
const HILL := [0.56, 0.40]
const HOMES := [[0.40, 0.69, 0], [0.535, 0.79, 2], [0.70, 0.71, 1]]
const HORNS := [[0.35, 0.30], [0.29, 0.82], [0.80, 0.86]]
const LONG := [0.055, 0.44]      # the long horn, out on the trail
const TRAIL := [0.125, 0.52]     # ... and where it lies down
const HUNTERS := [0.82, 0.30]    # the horn that calls like a rival
const FENCE := 0.215
const SWITCH := [0.245, 0.60]
const STROLLS := [[0.47, 0.52], [0.66, 0.55], [0.74, 0.44], [0.54, 0.66], [0.40, 0.46]]
const YARD := [["vx_st_well", 0.462, 0.80, 0.0], ["vx_st_beds", 0.355, 0.80, 0.0], ["vx_st_line", 0.62, 0.73, 0.2], ["vx_st_logs", 0.755, 0.79, 0.3], ["vx_st_tank", 0.345, 0.64, 0.0], ["vx_st_cart", 0.60, 0.855, 0.4]]
const SPAN := 48.0               # between two posts of the fence
const RISE := 85.0               # s until it gets up, whoever is still at home
const SOON := 3.5                # ... and once they are all out
const SHAKE := 9.0               # s from one tremor to the next
const HEARS := 1250.0            # how far off it hears a horn
const DOOR_T := 1.0
const BLOW_T := 0.8
const ROPE_T := 1.8
const DOWN := 1.5                # s for one person to come down a rope
const AMBER := Color(1.0, 0.72, 0.25)
const BLUE := Color(0.45, 0.72, 1.0)

var homes: Array = []            # {p, v, door, out, flat, box, shake}
var horns: Array = []            # places
var long_horn := Vector2.ZERO
var hunters := Vector2.ZERO
var switch := Vector2.ZERO
var fence_x := 0.0
var fence_on := true
var posts: Array = []            # {p, down}
var folk: Array = []             # {who, p, z, face, walk, moving, st: home | run | wait | ride | climb, t, path, seat}
var freed := false               # nobody left on it
var climbing := false
var rise_t := RISE
var beat := 2.0                  # s since it last shook
var blown := {}                  # {p, t}: the horn you have just blown
var told := {}
var look := 0.0                  # how much the camera looks its way, before the fight

func _init(scene, at: Node):
	super(scene, at)
	stores = "the village's"
	signs = []
	phase = _phase()
	_people()
	sc.objective.p = _next()

func _phase() -> String:
	if bool(terms.get("done", false)):
		return "over" if str(terms.get("way", "")) == "led" else "dead"
	if bool(terms.get("gone", false)):
		return "gone"
	return {"": "doors", "up": "walk"}.get(str(terms.get("stage", "")), "bait")

func _make_beast():
	return Walking.new(self)

func _lay():
	terms.read = ["prints", "wreck", "scar"]           # you have stood in its footprint
	info = info.duplicate()
	info.slabs = ROCKS
	info.signs = []
	info.baits = []
	info.lair = HILL
	info.bait_say = "The hunters' horn is calling like a rival. Get clear of it"
	super()
	phase = _phase()                                    # before the beast is made: it asks
	freed = bool(terms.get("freed", false)) or not phase in ["doors", "walk"]
	fence_on = not bool(terms.get("fence_off", false))
	for i in range(HOMES.size()):
		var q := _spot(HOMES[i][0], HOMES[i][1])
		var x := {"p": q, "v": int(HOMES[i][2]), "door": q + Vector2(-7, 40), "out": _has("out", i) or phase != "doors", "flat": _has("flat", i), "shake": 0.0,
			"box": Rect2(q - Vector2(35, 18), Vector2(70, 36))}
		homes.append(x)
		if not x.flat:
			sc.solids.append(x.box)
	if phase == "doors" and g.story.flag("hill_told"):      # you had them warned: one household went that night
		homes[0].out = true
	for q in HORNS:
		horns.append(_spot(q[0], q[1]))
	long_horn = _spot(LONG[0], LONG[1])
	hunters = _spot(HUNTERS[0], HUNTERS[1])
	switch = _spot(SWITCH[0], SWITCH[1])
	fence_x = _spot(FENCE, 0.0).x
	for q in horns + [hunters, switch]:
		sc.solids.append(Rect2(q - Vector2(7, 5), Vector2(14, 10)))
	sc.solids.append(Rect2(long_horn - Vector2(34, 9), Vector2(68, 18)))
	var y := field.position.y + 14.0
	while y < field.end.y - 4.0:
		posts.append({"p": Vector2(fence_x, y), "down": not phase in ["doors", "walk"] and absf(y - _spot(0, 0.5).y) < 130.0})
		y += SPAN
	baits = [{"p": hunters + Vector2(0, 24), "label": "", "say": "", "key": "hunters", "doing": "Blowing the horn", "t": 0.0}]
	var keep: Array = horns + homes.map(func(x): return x.p) + [long_horn, hunters, switch] + YARD.map(func(q): return _spot(q[1], q[2]))
	for x in trees.duplicate():                         # no tree through a roof, nor in the fence
		if absf(x.p.x - fence_x) < 40.0 or keep.any(func(q): return (q as Vector2).distance_to(x.p) < 100.0):
			trees.erase(x)
			sc.solids.erase(x.box)

func _has(k: String, i: int) -> bool:
	return (terms.get(k, []) as Array).any(func(x): return int(x) == i)

func _keep(k: String, i: int):
	if not terms.has(k):
		terms[k] = []
	terms[k].append(i)

## A place on the field with no dice in it.
func _spot(x: float, y: float) -> Vector2:
	return field.position + field.size * Vector2(x, y)

func hill_p() -> Vector2:
	return _spot(HILL[0], HILL[1])

func trail_bed() -> Vector2:
	return _spot(TRAIL[0], TRAIL[1])

func stroll(i: int) -> Vector2:
	var q: Array = STROLLS[i % STROLLS.size()]
	return _spot(q[0], q[1])

## Before the fight: it means nobody any harm.
func story() -> bool:
	return phase in ["doors", "walk", "over"]

func say(key: String):
	if told.has(key) or not (terms.get("says", {}) as Dictionary).has(key):
		return
	told[key] = true
	g.story.speak(terms.says[key])

## What the score plays here: the plain's own music while it is a hill.
func piece() -> String:
	return preload("res://src/core/score.gd").land_piece("meadow") if phase in ["doors", "over"] else "game"

# -------------------------------------------------------------- the settlers

## By your ship, out of its way, the first in front.
func _wait_p(i: int) -> Vector2:
	return sc.ramp_p + Vector2(-96.0 - 25.0 * (i % 4) - 9.0 * (i / 4), 26.0 + 23.0 * (i / 4) + 6.0 * (i % 2))

func _settler(who: Dictionary, p: Vector2, st: String) -> Dictionary:
	var a := {"who": who, "p": p, "z": 0.0, "face": -PI * 0.5, "walk": 0.0, "moving": false, "st": st, "t": 0.0, "path": [], "i": folk.size()}
	folk.append(a)
	return a

func _people():
	_settler(Cast.person("quayle"), _wait_p(0), "wait")
	for i in range(homes.size()):
		for k in range(3):
			var who := Folk.make("town", 700 + i * 10 + k)
			if k == 2:
				who.size = 0.74                            # a child
			var a := _settler(who, homes[i].door, "home")
			a.home = i
			if homes[i].out:
				a.p = _wait_p(int(a.i))
				a.st = "wait"
	for i in range(2):
		var who: Dictionary = Cast.person("pip") if i == 0 else Folk.make("coat", 733)
		if i == 0:
			who.size = 0.72
		var a := _settler(who, _wait_p(folk.size()), "wait" if freed else "ride")
		a.seat = i

func _off(a: Dictionary, wait: float):
	a.st = "run"
	a.t = -wait
	a.path = [Vector2(a.p.x, maxf(a.p.y + 20.0, field.end.y - 40.0)), _wait_p(int(a.i))]

func _folk(dt: float):
	for a in folk:
		a.moving = false
		match str(a.st):
			"run":
				a.t = float(a.t) + dt
				if float(a.t) < 0.0:
					continue
				var to_: Vector2 = a.path[0]
				var d: Vector2 = to_ - a.p
				var l := minf(d.length(), 118.0 * dt)
				a.p += d.normalized() * l
				a.walk = float(a.walk) + l
				a.moving = true
				a.face = rotate_toward(float(a.face), d.angle(), dt * 9.0)
				if a.p.distance_to(to_) < 3.0:
					a.path.pop_front()
					if a.path.is_empty():
						a.st = "wait"
			"wait":
				a.face = rotate_toward(float(a.face), (beast.p - a.p).angle(), dt * 4.0)
			"ride":
				var q: Array = beast.rider(int(a.seat))
				a.p = q[0]
				a.z = q[1]
				a.face = PI * 0.5 + 0.5 * sin(sc.t * 0.7 + float(a.seat) * 2.0)
			"climb":
				a.t = float(a.t) + dt / DOWN
				var foot: Vector2 = beast.rope_p()
				var q: Array = beast.rider(int(a.seat))
				if float(a.t) < 0.0:
					a.p = q[0]
					a.z = q[1]
					continue
				var u := clampf(float(a.t), 0.0, 1.0)
				a.p = (q[0] as Vector2).lerp(foot, smoothstep(0.0, 0.45, u))
				a.z = lerpf(q[1], ground(foot), smoothstep(0.35, 1.0, u))
				a.face = -PI * 0.5
				if u >= 1.0:
					a.z = 0.0
					_off(a, 0.0)

func _knock(i: int):
	var x: Dictionary = homes[i]
	if x.out:
		return
	x.out = true
	_keep("out", i)
	sound("clamp", -6.0)
	var n := 0
	for a in folk:
		if int(a.get("home", -1)) == i and a.st == "home":
			_off(a, 0.35 * n)
			n += 1
	var left_ := at_home()
	if left_ > 0:
		g.notify("They're out. %d more %s to go" % [left_, "door" if left_ == 1 else "doors"], Color("#8fe07a"))
	elif phase == "doors":
		rise_t = minf(rise_t, SOON)
		say("all")

func at_home() -> int:
	return homes.filter(func(x): return not x.out).size()

# ------------------------------------------------------------------ the hill

## It turns in its sleep: roofs rattle, and a stone may roll your way.
func _tremor(k: float):
	beat = 0.0
	beast.tremble = k
	quake(0.35 + 0.25 * k, hill_p(), 1100.0)
	sound("hill_step", -3.0 + 3.0 * k)
	beast._shed(6)
	for x in homes:
		x.shake = k
		if not x.flat:
			dust(x.p + Vector2(rng.randf_range(-30, 30), 12), 22.0, 0.6, 4.0)
	if sc.player.p.distance_to(hill_p()) < 460.0 and rise_t > SOON + 1.0 and beast.left() > beast.KEEP:
		beast._throw(1)

func _rise():
	if at_home() > 0:
		say("late")
		for i in range(homes.size()):
			_knock(i)
	terms.stage = "up"
	bait_at = hill_p() + Vector2(-60, 260)
	to("walk")
	beast.bait = {}
	beast._to("stir")
	beast.t = 1.9

func _tread(dt: float):
	for x in homes:
		x.shake = maxf(0.0, float(x.shake) - dt * 0.7)
		var q: Vector2 = ((x.p as Vector2) - beast.p).rotated(-beast.yaw) / Vector2(165.0, 118.0)
		if not x.flat and beast.st != "sleep" and beast.speed > 14.0 and q.length() < 1.0:
			_flatten(x)
	for i in range(YARD.size()):
		var q := _spot(YARD[i][1], YARD[i][2])
		if not _has("yard", i) and beast.st != "sleep" and beast.speed > 14.0 and ((q - beast.p).rotated(-beast.yaw) / Vector2(150.0, 100.0)).length() < 1.0:
			_keep("yard", i)
			stones_fly(q, 8, beast.fwd() * 40.0)
			sound("hill_tree", -6.0)
	for x in posts:
		if not x.down and beast.st != "sleep" and beast.speed > 14.0 and beast.p.distance_to(x.p) < 104.0:
			x.down = true
			sc.acts.chips(x.p, Vector2(0, 1), 5, 14.0, "vx_act_chip", 0.8)
			sound("hill_tree", -9.0)

func _flatten(x: Dictionary):
	x.flat = true
	_keep("flat", homes.find(x))
	sc.solids.erase(x.box)
	stones_fly(x.p, 20, beast.fwd() * 60.0)
	quake(0.7, x.p, 700.0)
	sound("hill_crash", -3.0)

func standing() -> int:
	return homes.filter(func(x): return not x.flat).size()

func zap(q: Vector2):
	say("fence")
	sound("clamp", 0.0)
	for x in posts:
		if absf(x.p.y - q.y) < 130.0:
			sc.acts.chips(x.p, Vector2(1, 0), 9, 20.0, "vx_act_spark", 1.2)
	g.notify("The fence turned it back. Switch it off first", RED)

func _blow(q: Vector2, home := false):
	blown = {"p": q, "t": 0.0}
	sound("hill_horn", -3.0)
	if not beast.hear(q, home):
		g.notify("It isn't listening just now", AMBER)

func _rope():
	climbing = true
	sound("foot_throw" if g.audio.streams.has("foot_throw") else "clamp", -3.0)
	var n := 0
	for a in folk:
		if a.st == "ride":
			a.st = "climb"
			a.t = -0.5 - 1.1 * n
			n += 1

func _all_down():
	climbing = false
	freed = true
	terms.freed = true
	say("down")
	g.notify("They're both down. Lead it home with the long horn, or call it out with the hunters' horn", Color("#8fe07a"))

## You blew the hunters' horn, or shot at it once too often.
func _rival(at: Vector2):
	terms.stage = "cut"
	say("rival")
	super._baited({"key": "hunters", "p": at})
	baits[0].set = true
	t = WAKE_T - 9.0

func provoked():
	beast.early = true
	beast.bitten = true
	_rival(sc.player.p)
	g.notify("%s has had enough of you" % terms.name, RED)

func asleep():
	terms.way = "led"
	terms.done = true
	to("over")
	say("led")
	var n := standing()
	g.notify("%s is asleep, and %s" % [terms.name, "every house in the village still stands" if n == 3 else "%d of the 3 houses still %s" % [n, "stands" if n == 1 else "stand"] if n > 0 else "not one house in the village is left"], Color("#ffcf4a"))

func killed():
	terms.way = "slain"
	super()

func _baited(b: Dictionary):
	match str(b.get("key", "")):
		"door":
			_knock(int(b.i))
		"horn":
			_blow(b.p)
		"long":
			_blow(b.p, true)
		"rope":
			if beast.low():
				_rope()
			else:
				g.notify("It has got up again. Blow a horn", AMBER)
		"switch":
			fence_on = false
			terms.fence_off = true
			sound("machine_stop" if g.audio.streams.has("machine_stop") else "clamp", 0.0)
			g.notify("The fence is off", Color("#8fe07a"))
		_:
			if phase == "walk":
				_rival(hunters)
			else:
				super(b)

# --------------------------------------------------------------- every step

func step(dt: float):
	super(dt)
	if dt <= 0.0:
		return
	_folk(dt)
	if not blown.is_empty():
		blown.t = float(blown.t) + dt
		if float(blown.t) > 2.0:
			blown = {}
	if sc.dead or sc.leaving or sc.pfly != null:
		return
	_tread(dt)
	var near_: bool = story() and sc.player.p.distance_to(beast.p) < 760.0
	look = move_toward(look, 1.0 if near_ and phase != "doors" or beast.st == "stir" else 0.0, dt * 0.9)
	match phase:
		"doors":
			rise_t -= dt
			beat += dt
			if beat > SHAKE:
				_tremor(clampf(1.0 - 0.5 * rise_t / RISE, 0.4, 1.0))
			if rise_t <= 0.0:
				_rise()
		"walk":
			sc.music_heat = 1.0
			if beast.st == "roam":
				say("up")
			if climbing and not folk.any(func(a): return a.st == "climb"):
				_all_down()

func _next() -> Vector2:
	var me: Vector2 = sc.player.p
	var nearest := func(list: Array) -> Vector2:
		return list.reduce(func(a, b): return a if me.distance_to(a) < me.distance_to(b) else b)
	match phase:
		"doors":
			return nearest.call(homes.filter(func(x): return not x.out).map(func(x): return x.door)) if at_home() > 0 else sc.ramp_p
		"walk":
			if not freed:
				return beast.rope_p() if beast.st == "listen" else beast.p if beast.st in ["come", "stir"] else nearest.call(horns)
			return switch if fence_on else long_horn
		"over":
			return sc.ramp_p
	return super()

func text() -> String:
	match phase:
		"doors":
			if at_home() == 0:
				return "Get back from the hill"
			return "Knock on the doors and get everybody out before the hill wakes  ·  %d to go, %d s" % [at_home(), ceili(maxf(0.0, rise_t))]
		"walk":
			if beast.st == "stir":
				return "The hill is getting up. Get clear"
			if climbing:
				return "They're coming down. Stay close"
			if not freed:
				return "It's lying still: throw a rope up to them" if beast.st == "listen" else "It's coming to the horn. Mind its feet" if beast.st == "come" else "Two people are on its back. Blow a herding horn and it will stop to listen"
			if beast.st == "settle":
				return "Let it lie down"
			if beast.st == "come" and beast.far_call:
				return "It's going home. Stay out of its way"
			return ("Switch off the fence, then blow the long horn beyond it" if fence_on else "Blow the long horn out on the trail") + ", or blow the hunters' horn by the rocks and fight it"
		"over":
			return "It's a hill again. Walk back to your ship and take off"
		"wake":
			return "%s has turned on you. Get clear" % terms.name
		"bait":
			return "Blow the hunters' horn to call %s out again  ·  %d %s left" % [terms.name, tries_left(), "try" if tries_left() == 1 else "tries"]
	return super()

# --------------------------------------------------------------- your hands

func _offer(at: Vector2, key: String, need: float, doing: String, prompt: String, more := {}) -> bool:
	var ref := {"p": at, "key": key, "doing": doing}
	ref.merge(more)
	sc.near = {"kind": "giant", "at": at, "need": need, "ref": ref}
	sc.prompt = "%s %s" % [g.controls.prompt("interact"), prompt]
	return true

func near() -> bool:
	if work.is_empty() and phase in ["doors", "walk", "bait"]:
		var me: Vector2 = sc.player.p
		if phase == "bait":
			if me.distance_to(baits[0].p) < NEAR:
				return _offer(baits[0].p, "hunters", BLOW_T, "Blowing the horn", "Blow the hunters' horn: it comes for you")
			return super()
		if phase == "doors":
			for i in range(homes.size()):
				if not homes[i].out and me.distance_to(homes[i].door) < NEAR:
					return _offer(homes[i].door, "door", DOOR_T, "Knocking", "Knock, and tell them to get out", {"i": i})
		if fence_on and me.distance_to(switch) < NEAR:
			return _offer(switch, "switch", 0.6, "Switching it off", "Switch the stock fence off")
		if phase == "walk" and not climbing:
			if not freed and beast.low() and me.distance_to(beast.rope_p()) < NEAR + 14.0:
				return _offer(me, "rope", ROPE_T, "Throwing the rope", "Throw a rope up to them")
			if beast.st in ["roam", "come", "listen"]:
				for q in horns:
					if me.distance_to(q) < NEAR:
						return _far(q) or _offer(q, "horn", BLOW_T, "Blowing the horn", "Blow the herding horn: it comes and listens")
				if me.distance_to(long_horn) < NEAR + 22.0:
					return _first() or _offer(long_horn, "long", BLOW_T, "Blowing the horn", "Blow the long horn: it goes home")
				if me.distance_to(hunters) < NEAR:
					return _first() or _offer(hunters, "hunters", BLOW_T, "Blowing the horn", "Blow the hunters' horn: it takes you for a rival, and you fight it")
	return super()

func _far(q: Vector2) -> bool:
	if q.distance_to(beast.p) < HEARS:
		return false
	sc.prompt = "It's too far away to hear this one"
	return true

func _first() -> bool:
	if freed:
		return false
	sc.prompt = "Get those two off its back first"
	return true

## Rounds stop on it, whether or not you mean to fight it.
func shot(b: Dictionary, q: Vector2):
	if story():
		beast.shot(b, q)
	else:
		super(b, q)

func on_line(p: Vector2, q: Vector2) -> bool:
	return beast.up() and beast.on_line(p, q) if story() else super(p, q)

func swing(r: float, arc: float, dmg: float) -> bool:
	return beast.up() and beast.swing(r, arc, dmg) if story() else super(r, arc, dmg)

func blast(p: Vector2, r: float, dmg: float):
	if story():
		beast.blast(p, r, dmg)
	else:
		super(p, r, dmg)

# ---------------------------------------------------------------- the camera

func _wide() -> float:
	match phase:
		"doors":
			return 0.5
		"walk":
			return 1.0 if beast.st == "stir" else 0.78
		"over":
			return 0.8 if t < 14.0 else 0.2
	return super()

func focus(home: Vector2) -> Vector2:
	if not story():
		return super(home)
	if phase == "doors":
		return home + (hill_p() - home).limit_length(110.0) * 0.6 * smoothstep(0.0, 0.5, cam_k)
	return home + (beast.look_at() - home).limit_length(300.0) * (0.75 if beast.st == "stir" else 0.5) * look

# ----------------------------------------------------------------- drawing

func draw(v):
	super(v)
	var none := Color(0, 0, 0, 1)
	for x in homes:
		if not sc.visible_at(x.p, 110.0):
			continue
		var gz: float = sc.ground_lift(x.p)
		if x.flat:
			v.put("vx_st_rubble", x.p + Vector2(-16, 4), 0.3, 1.5, none, gz, x.p.y - 10.0)
			v.put("vx_st_rubble", x.p + Vector2(22, -5), 2.5, 1.3, none, gz, x.p.y - 14.0)
			continue
		var j: float = float(x.shake) * 1.6
		v.put("vx_st_home_%d" % int(x.v), x.p + Vector2(sin(sc.t * 57.0), cos(sc.t * 49.0) * 0.5) * j, 0.0, 1.0, none, gz, x.p.y + 6.0)
		if not x.out:
			v.add_light(x.door - Vector2(0, 12), gz + 12.0, 76.0, AMBER, 0.75 + 0.2 * sin(sc.t * 3.0 + x.p.x))
	for i in range(YARD.size()):
		var q: Array = YARD[i]
		var p := _spot(q[1], q[2])
		if not _has("yard", i) and sc.visible_at(p, 70.0):
			v.put(q[0], p, float(q[3]), 1.0, none, sc.ground_lift(p), p.y)
	var hot: bool = phase == "walk" and beast.st in ["roam", "come", "listen"]
	for q in horns:
		_horn(v, "vx_hv_horn", q, hot and not freed)
	_horn(v, "vx_hv_horn_long", long_horn, hot and freed and not fence_on)
	if phase in ["doors", "walk", "bait", "over"]:
		_horn(v, "vx_gb_hill_post", hunters, hot and freed or phase == "bait")
	if sc.visible_at(switch, 60.0):
		v.put("vx_hv_switch" if fence_on else "vx_hv_switch_x", switch, 0.0, 1.0, none, sc.ground_lift(switch), switch.y)
		v.add_light(switch + Vector2(4, 6), sc.ground_lift(switch) + 34.0, 56.0, Color(1.0, 0.3, 0.2) if fence_on else Color(0.4, 1.0, 0.5), 0.9)
	for i in range(posts.size()):
		var x: Dictionary = posts[i]
		if not sc.visible_at(x.p, 60.0):
			continue
		var gz: float = sc.ground_lift(x.p)
		v.put("vx_hv_fence_x" if x.down else "vx_hv_fence", x.p, i * 1.7 if x.down else 0.0, 1.0, none, gz, x.p.y - (12.0 if x.down else 0.0))
		if i > 0 and not x.down and not posts[i - 1].down:
			v.put("vx_hv_wire", x.p - Vector2(0, SPAN * 0.5), 0.0, 1.0, none, gz, x.p.y - 0.5)
		if fence_on and not x.down and i % 4 == int(sc.t * 3.0) % 4:
			v.add_light(x.p, gz + 27.0, 34.0, AMBER, 0.6)
	if climbing or not freed and beast.low():
		var q: Vector2 = beast.rope_p() - Vector2(0, 13)
		if climbing:
			for i in range(2):
				v.put("vx_hv_ladder", q, 0.0, 1.5, none, ground(q) + 82.0 * i, beast._order() + 3.0 + i * 0.1)
		else:
			v.add_light(q + Vector2(0, 14), ground(q) + 12.0, 80.0, BLUE, 0.7 + 0.3 * sin(sc.t * 4.0))
	for a in folk:
		if a.st == "home" or not sc.visible_at(a.p, 60.0):
			continue
		var high: bool = a.st in ["ride", "climb"]
		var arms := "" if a.moving else ("up" if a.st == "ride" and phase == "walk" and v.has_sprite("vx_folk_%s_a_up" % a.who.job) else Folk.doing(a.who, "watch", sc.t))
		v.begin_group()
		Folk.draw(v, a.who, a.p, float(a.face), float(a.z) if high else sc.ground_lift(a.p), beast._order() + 4.0 if high else a.p.y, float(a.walk), bool(a.moving), arms)
		v.end_group()

func _horn(v, nm: String, q: Vector2, lit: bool):
	if sc.visible_at(q, 80.0):
		var gz: float = sc.ground_lift(q)
		v.put(nm, q, 0.0, 1.0, Color(0, 0, 0.05 + 0.05 * sin(sc.t * 3.0) if lit else 0.0, 1), gz, q.y)
		if lit:
			v.add_light(q + Vector2(0, 10), gz + 20.0, 90.0, BLUE, 0.7 + 0.25 * sin(sc.t * 3.0))

func shade():
	super()
	for x in homes:
		if not x.flat and sc.visible_at(x.p, 90.0):
			sc._shadow(x.p + Vector2(-13, 4), 38.0, 0.7)
			sc._shadow(x.p + Vector2(18, 4), 34.0, 0.7)
	for a in folk:
		if a.st in ["run", "wait"]:
			sc._shadow(a.p, 11.0, 0.6)

## A horn is something you see too: rings going out over the grass.
func fx(ci: CanvasItem, vt: float):
	super(ci, vt)
	if blown.is_empty():
		return
	var q: Vector2 = blown.p - Vector2(0, sc.ground_lift(blown.p) * vt)
	for i in range(4):
		var u := float(blown.t) / 1.7 - i * 0.12
		if u > 0.0 and u < 1.0:
			ci.draw_arc(q, 460.0 * u, 0.0, TAU, 72, Color(BLUE, 0.45 * (1.0 - u) * (1.0 - i * 0.2)), 2.6 - i * 0.4)
