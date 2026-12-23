extends "res://src/planets/giants/giant_hunt.gd"
## "What the shaft woke" (the side story The White Ravager): a hunt whose signs
## and bait are a story. Halvorsen's crew hung three charges under a frozen
## lake and ran, and the firing clock they left still tests them, one knock
## after another. Each knock wakes the Ice kraken that sleeps there. Two ways
## to end that:
##   reach  land south of it. The White Ravager shows you what lives here, and
##          why it left. The kraken goes for whatever knocks and for steps on
##          thin ice; stand still and it swims by. On each knock an arm comes
##          up beside that charge and slams down across it (`reach_for`)
##   cut    push the plunger: every charge left goes off, that hurts it, and it
##          comes up for you. From there on it is the hunt as it is everywhere
##          (giant_hunt.gd): wake, fight, run, last, dead
##   over   or pull all three by hand: nothing knocks, and it goes back to sleep
## The terms (contract.hunt) keep it all over a landing: way ("" | "slain" |
## "quiet"), stage ("" | "cut"), down: [charges]. The lines said here are in the
## step's `says` (tools/content_side_stories.py). The beast is woken_kraken.gd,
## the models are lake_blast.py.

const Woken := preload("res://src/planets/giants/woken_kraken.gd")
const CHARGES := [[0.15, 0.40], [0.37, 0.21], [0.85, 0.42]]
const FLOES := [[0.5, 0.70], [0.15, 0.40], [0.37, 0.21], [0.85, 0.42], [0.65, 0.25], [0.31, 0.68], [0.69, 0.70]]     # the clock's first, then the charges'
const HOLD_T := 2.4              # s to pull a charge
const PUSH_T := 1.0              # ... or to push the plunger
const KNOCK := 15.0              # s from one test to the next
const HOT := 3.2                 # ... and a charge's lamp blinks this long before
const GRACE_K := 0.6             # its blows on you before the fight
const SCORCH := 0.07             # of its health, for each charge that goes off
const STRIDE := 34.0             # between two lengths of cable
const LAMP := Color(1.0, 0.25, 0.15)
const AMBER := Color(1.0, 0.72, 0.25)

var clock := Vector2.ZERO
var charges: Array = []          # {p, on, t (s since it was pulled or went off), blown, box}
var beat := KNOCK - 7.0          # s since the last knock
var turn := 0
var next := -1                   # the charge it will test
var den := Vector2.ZERO
var white := {}                  # the White Ravager, while it is here
var show := 0.0                  # s into the scene that shows you why it left
var shown := false
var back := false                # it has been to look at you, at the end
var told := {}
var look := 0.0                  # how much the camera looks its way, before the fight

func _init(scene, at: Node):
	super(scene, at)
	stores = "the blasting crew's"
	signs = []
	if bool(terms.get("done", false)):
		phase = "over" if str(terms.get("way", "")) == "quiet" else "dead"
	else:
		phase = "bait" if str(terms.get("stage", "")) == "cut" else "reach"
	if (terms.get("down", []) as Array).size() > 0 or phase != "reach":
		shown = true                                      # you have been here before
	sc.objective.p = _next()

func _make_beast():
	return Woken.new(self)

func _lay():
	terms.read = ["rig", "carcass", "dome"]            # the clock's log told you what it is like
	info = info.duplicate()
	info.slabs = FLOES
	info.signs = []
	info.baits = []
	info.bait_say = "The lake is coming up. Get clear of the middle"
	super()
	if bool(terms.get("done", false)):
		phase = "over" if str(terms.get("way", "")) == "quiet" else "dead"
	else:
		phase = "bait" if str(terms.get("stage", "")) == "cut" else "reach"      # before the kraken is made: it asks
	clock = slabs[0].p - Vector2(0, 6)
	den = Vector2(field.position.x + field.size.x * 0.56, field.position.y - 2.0)
	baits = [{"p": _at(0.5, 0.50), "label": "Stamp on the ice: it knows your step", "say": "", "key": "camp", "doing": "Stamping", "t": 0.0}]
	for i in range(CHARGES.size()):
		var q: Vector2 = slabs[i + 1].p + Vector2(0, -8)
		var x := {"p": q, "on": true, "t": 0.0, "blown": false, "box": Rect2(q - Vector2(15, 8), Vector2(30, 14))}
		sc.solids.append(x.box)
		charges.append(x)
		if (terms.get("down", []) as Array).has(i) or phase != "reach":
			x.on = false
			x.t = 99.0
			x.blown = not (terms.get("down", []) as Array).has(i)
	sc.solids.append(Rect2(clock - Vector2(26, 9), Vector2(50, 17)))
	sc.solids.append(Rect2(den - Vector2(76, 40), Vector2(152, 56)))

## Before the fight: only the clock has it.
func story() -> bool:
	return phase in ["reach", "over"]

func live() -> int:
	return charges.filter(func(x): return x.on).size()

func say(key: String):
	if told.has(key) or not (terms.get("says", {}) as Dictionary).has(key):
		return
	told[key] = true
	g.story.speak(terms.says[key])

## What the score plays here: something cold under you, then the hunt, or the
## lake's own music once it sleeps.
func piece() -> String:
	return "cold" if phase == "reach" else preload("res://src/core/score.gd").land_piece("snowfield") if phase == "over" else "game"

# ---------------------------------------------------------------- the camera

func _arm_up() -> bool:
	return beast.arms.any(func(a): return a.st not in ["under", "gone", "sink"] and sc.player.p.distance_to(a.p) < 520.0)

func _wide() -> float:
	if phase == "reach":
		return 0.86 if show > 0.0 else 0.72 if look > 0.05 else 0.42
	if phase == "over":
		return 0.62 if t < 14.0 else 0.2
	return super()

func focus(home: Vector2) -> Vector2:
	if not story():
		return super(home)
	if show > 0.0 and not white.is_empty():
		return home + ((white.p as Vector2) - home).limit_length(270.0) * smoothstep(0.0, 1.4, show) * (1.0 - smoothstep(8.6, 10.0, show))
	if phase == "over" and not white.is_empty():
		return home + ((white.p as Vector2) - home).limit_length(170.0) * smoothstep(0.0, 1.0, float(white.t)) * (1.0 - smoothstep(6.0, 7.2, float(white.t)))
	return home + (beast.look_at() - home).limit_length(190.0) * 0.7 * look

# ----------------------------------------------------------------- the clock

func _charge_near() -> int:
	var best := 520.0
	var at := -1
	for i in range(charges.size()):
		var d: float = sc.player.p.distance_to(charges[i].p)
		if charges[i].on and d < best:
			best = d
			at = i
	return at

## Which one it tests next: the one you are at, or each in its turn.
func _choose() -> int:
	var i := _charge_near()
	if i >= 0:
		return i
	for k in range(charges.size()):
		var j := (turn + k) % charges.size()
		if charges[j].on:
			turn = j + 1
			return j
	return -1

func _tick(dt: float):
	if live() == 0:
		return
	var was := beat
	beat += dt
	if beat >= KNOCK - HOT:
		if next < 0 or not charges[next].on:
			next = _choose()
		var k := int((beat - KNOCK + HOT) / 0.4)
		if k != int((was - KNOCK + HOT) / 0.4) and sc.player.p.distance_to(charges[next].p) < 460.0:
			sound("tick", -7.0)
	if beat < KNOCK:
		return
	beat = 0.0
	var q: Vector2 = charges[next].p
	next = -1
	lake.wave(q + Vector2(0, 96), -0.9)
	lake.wave(q - Vector2(0, 92), -0.9)
	quake(0.35, q, 700.0)
	sound("krak_slam", -5.0 - clampf(sc.player.p.distance_to(q) / 90.0, 0.0, 14.0))
	beast.reach_for(q, -1.0 if sc.player.p.x > q.x else 1.0)

func _pull(i: int):
	var x: Dictionary = charges[i]
	x.on = false
	x.t = 0.0
	if not terms.has("down"):
		terms.down = []
	terms.down.append(i)
	next = -1
	beat = minf(beat, KNOCK - HOT - 3.0)                 # it lets you get off that floe
	sound("machine_stop" if g.audio.streams.has("machine_stop") else "clamp", 0.0)
	sc.acts.chips(x.p, Vector2(0, 1), 6, 14.0, "vx_act_spark", 0.8)
	var left := live()
	if left > 0:
		g.notify("Charge pulled. %d still on the clock" % left, Color("#8fe07a"))
		if left == 1:
			say("one")
		return
	terms.way = "quiet"
	terms.done = true
	to("over")
	say("quiet")
	g.notify("Nothing knocks any more. %s is going back to sleep" % terms.name, Color("#ffcf4a"))

## Every charge that still hangs there, at once.
func _fire():
	var n := 0
	for x in charges:
		if not x.on:
			continue
		n += 1
		x.on = false
		x.blown = true
		x.t = 0.0
		for s in [-1.0, 1.0]:
			var q: Vector2 = x.p + Vector2(s * 158.0, rng.randf_range(-24, 24))
			if lake.on(q):
				lake.open(q, 46.0)
				lake.burst(q, 1.5)
				lake.splash(q, 1.2, true)
		lake.crack(x.p, 260.0, 0.9)
		sc.blasts.append({"p": x.p, "t": 0.45, "r": 110.0, "gun": ""})
		for i in range(5):
			sc.acts.smoke(x.p + Vector2.from_angle(rng.randf() * TAU) * 34.0, ground(x.p) + rng.randf_range(6.0, 40.0), rng.randf_range(1.2, 2.0))
		for i in range(16):
			sc.acts.bit("", x.p, ground(x.p) + 10.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 190.0), rng.randf_range(90.0, 260.0), 1.4, rng.randf_range(0.6, 1.5), "vx_gb_krak_shard_%d" % (i % 4))
	terms.stage = "cut"
	terms.hurt = SCORCH * n
	sound("explode", 2.0)
	sc.shake = maxf(sc.shake, 1.0)
	beast.scorch(SCORCH * n)
	say("fired")
	super._baited({"key": "clock", "p": baits[0].p})

func killed():
	terms.way = "slain"
	super()

func _baited(b: Dictionary):
	match str(b.get("key", "")):
		"clock":
			_fire()
		"pull":
			_pull(int(b.i))
		_:
			super(b.duplicate())                         # stamped: nothing hangs there

# -------------------------------------------------------- the White Ravager

func _white_at(p: Vector2, face: float) -> Dictionary:
	return {"kind": "ravager", "nm": "vx_an_ravager_v2", "p": p, "face": face, "walk": 0.0, "going": false, "head": false, "fly": 0.0, "z": 0.0, "k": 1.3, "t": 0.0, "to": p, "flash": 0.0, "hop": -1.0, "from": p}

func _white_go(to_: Vector2, pace: float, dt: float) -> bool:
	var d: Vector2 = to_ - white.p
	white.head = false
	white.going = d.length() > 5.0
	if white.going:
		white.p += d.normalized() * minf(d.length(), pace * dt)
		white.walk = float(white.walk) + pace * dt / 13.0
		white.face = rotate_toward(float(white.face), d.angle(), dt * 7.0)
	return not white.going

## It crosses its own lake, and the thing below reaches for it.
func _scene(dt: float):
	if show <= 0.0:
		if shown or sc.t < 2.5 or sc.player.p.y > field.end.y + 60.0:
			return
		shown = true
		show = 0.01
		white = _white_at(_spot(0.39, 0.38), 0.6)
		return
	show += dt
	white.t = show
	var stop := _spot(0.465, 0.56)
	if float(white.hop) >= 0.0:                         # thrown clear, or jumping clear
		white.hop = minf(1.0, float(white.hop) + dt / 0.5)
		white.p = (white.from as Vector2).lerp(white.to, float(white.hop))
		white.z = sin(PI * float(white.hop)) * 30.0
		if float(white.hop) >= 1.0:
			white.hop = -1.0
			white.z = 0.0
		return
	var a: Dictionary = {}
	for x in beast.arms:
		if x.st not in ["under", "gone"]:
			a = x
	if show < 9.9 and not white.has("ran"):
		if not white.has("struck"):
			_white_go(stop, 74.0, dt)
			if show > 1.5:
				white.struck = true
				beast.p = lake.inside(stop + Vector2(180, -110))
				beast.hear(stop)
				beast.strike(stop + Vector2(26, -30), stop)
		elif not white.has("leapt"):
			if not a.is_empty() and a.st == "mark" and a.t < -0.12:
				_white_go(stop, 74.0, dt)
			else:
				white.leapt = true
				_hop(Vector2(-96, 58))
				sound("beast_roar", -1.0)
		else:
			white.head = true
			white.going = false
			if not a.is_empty():
				white.face = rotate_toward(float(white.face), ((a.p as Vector2) - white.p).angle(), dt * 6.0)
				a.aim = white.p if a.st == "rear" and a.t < -0.5 else a.aim
			if a.is_empty() or a.st == "slam" or a.st == "rear" and a.t > -0.22:
				white.ran = true
				_hop(Vector2(-104, 84))
				sound("beast_hurt", -4.0)
				say("white")
		return
	_white_go(_spot(0.30, 1.22), 250.0, dt)
	if show > 10.0 or not white.going:
		show = 0.0
		white = {}
		beat = KNOCK - HOT - 4.0

func _hop(by: Vector2):
	white.from = white.p
	white.to = (white.p as Vector2) + by
	white.hop = 0.0
	white.going = true

## A place on the field with no dice in it.
func _spot(x: float, y: float) -> Vector2:
	return field.position + field.size * Vector2(x, y)

## Once the lake is quiet it comes down to the shore, and looks at you.
func _white_back(dt: float):
	if white.is_empty():
		if back or t < 11.5:
			return
		back = true
		var best := 470.0
		var at := Vector2.INF
		for k in range(24):
			var d := Vector2.from_angle(k * TAU / 24.0)
			var l := 120.0
			while l < best and lake.on(sc.player.p + d * l):
				l += 12.0
			var q: Vector2 = sc.player.p + d * (l + 26.0)
			if l < best and field.grow(20.0).has_point(q):
				best = l
				at = q
		if at == Vector2.INF:
			return
		white = _white_at(at + (at - sc.player.p).normalized() * 70.0, (sc.player.p - at).angle())
		white.to = at
		say("back")
		return
	white.t = float(white.t) + dt
	if float(white.t) < 6.0:
		if _white_go(white.to, 46.0, dt):
			white.head = float(white.t) > 3.0
			white.face = rotate_toward(float(white.face), (sc.player.p - white.p).angle(), dt * 3.0)
	else:
		_white_go(white.to + (white.to - sc.player.p).normalized() * 420.0, 90.0, dt)
		if float(white.t) > 9.5:
			white = {}

# --------------------------------------------------------------- every step

func step(dt: float):
	if phase == "reach":
		for s in slabs:
			s.state = mini(int(s.state), 1)
	super(dt)
	if dt <= 0.0:
		return
	for x in charges:
		if not x.on:
			x.t = float(x.t) + dt
	if sc.dead or sc.leaving or sc.pfly != null:
		return
	look = move_toward(look, 1.0 if story() and show <= 0.0 and _arm_up() else 0.0, dt * 1.2)
	if phase == "over":
		_white_back(dt)
		return
	if phase != "reach":
		if show > 0.0:                                   # the ravager is not staying for this
			white.ran = true
			_scene(dt)
		return
	_scene(dt)
	if show <= 0.0:
		if shown:
			_tick(dt)
		if sc.player.p.distance_to(clock) < 190.0:
			say("clock")
			told["clock"] = true
	sc.music_heat = 1.0 if beast.seeks() or _arm_up() else 0.0

func _next() -> Vector2:
	match phase:
		"reach":
			if not told.has("clock") and live() == 3:
				return clock
			var i := -1
			var best := INF
			for k in range(charges.size()):
				var d: float = sc.player.p.distance_to(charges[k].p)
				if charges[k].on and d < best:
					best = d
					i = k
			return charges[i].p if i >= 0 else clock
		"over":
			return sc.ramp_p
	return super()

func text() -> String:
	match phase:
		"reach":
			if beast.seeks() and beast.by_you and beast.p.distance_to(sc.player.p) < 300.0:
				return "It hears your steps. Stand still, or get onto the old thick ice"
			if not told.has("clock"):
				return "Cross the ice to the firing clock. Something under it is listening"
			return "Pull the charges by hand and let it sleep, or fire them all at the clock and fight it  ·  %d of 3 left" % live()
		"over":
			return "The lake is quiet. Walk back to your ship and take off"
		"wake":
			return "%s is coming up. Get clear, onto the thick ice" % terms.name
		"bait":
			return "Stamp on the ice to call %s up again  ·  %d %s left" % [terms.name, tries_left(), "try" if tries_left() == 1 else "tries"]
	return super()

func near() -> bool:
	if work.is_empty() and phase == "reach":
		var p: Vector2 = sc.player.p
		var key: String = g.controls.prompt("interact")
		if p.distance_to(clock) < NEAR:
			sc.near = {"kind": "giant", "at": clock, "need": PUSH_T, "ref": {"p": clock, "key": "clock", "doing": "Pushing the plunger"}}
			sc.prompt = key + " Fire the %s: it hurts what's down there, and brings it up" % ("last charge" if live() == 1 else "%d charges" % live())
			return true
		for i in range(charges.size()):
			if charges[i].on and p.distance_to(charges[i].p) < NEAR:
				sc.near = {"kind": "giant", "at": charges[i].p, "need": HOLD_T, "ref": {"p": charges[i].p, "key": "pull", "i": i, "doing": "Pulling the charge"}}
				sc.prompt = key + " Pull this charge off the clock"
				return true
	return super()

## Rounds stop on its arms, whether or not you mean to fight it.
func shot(b: Dictionary, q: Vector2):
	if story():
		beast.shot(b, q)
	else:
		super(b, q)

func on_line(p: Vector2, q: Vector2) -> bool:
	return beast.on_line(p, q) if story() else super(p, q)

# ----------------------------------------------------------------- drawing

func _blink(i: int) -> float:
	if not charges[i].on:
		return 0.0
	if i == next:
		return 1.0 if fmod(beat - KNOCK + HOT, 0.4) < 0.2 else 0.15
	return 0.5 + 0.3 * sin(sc.t * 2.0 + i)

func draw(v):
	super(v)
	var none := Color(0, 0, 0, 1)
	if sc.visible_at(den, 190.0):
		v.put("vx_lk_den", den, -PI * 0.5, 1.45, none, sc.site_lift(den + Vector2(0, 40)) - 2.0, den.y + 8.0)
	_draw_cables(v)
	if sc.visible_at(clock, 90.0):
		var gz: float = sc.ground_lift(clock)
		var fired: bool = live() == 0
		v.put("vx_lk_clock_x" if fired else "vx_lk_clock", clock, 0.0, 1.0, none, gz, clock.y + 4.0)
		if not fired:
			v.add_light(clock + Vector2(4, 14), gz + 50.0, 90.0, AMBER, 0.6 + 0.4 * sin(sc.t * 3.0))
	for i in range(charges.size()):
		var x: Dictionary = charges[i]
		if not sc.visible_at(x.p, 100.0):
			continue
		var gz: float = sc.ground_lift(x.p)
		if x.on:
			var k := _blink(i)
			v.put("vx_lk_charge", x.p, 0.0, 1.0, Color(0, 0, 0.10 * k, 1), gz, x.p.y + 2.0)
			v.add_light(x.p + Vector2(0, 10), gz + 52.0, 60.0 + 60.0 * k, LAMP, 0.3 + 1.1 * k)
		elif not x.blown:
			v.put("vx_lk_charge_x", x.p, 0.0, 1.0, none, gz, x.p.y + 2.0)
		else:                                              # what a charge leaves of its tripod
			v.put("vx_gb_krak_winch_x", x.p, 0.4 + i, 1.1, none, gz, x.p.y - 6.0)
			v.put("vx_gb_krak_blot", x.p, i * 1.3, 2.4, none, gz, x.p.y - 60.0)
	if not white.is_empty() and sc.visible_at(white.p, 70.0):
		var gz: float = sc.ground_lift(white.p)
		var hop: float = absf(sin(float(white.walk) * PI * 0.5)) * 2.0 if white.going else 0.0
		v.put(sc.fauna._ready(v, sc.fauna.frame(white), white), white.p, white.face, white.k, none, gz + hop + float(white.z), white.p.y + 0.05 + float(white.z))
		v.add_light(white.p, gz + 24.0, 80.0, Color(0.85, 0.93, 1.0), 0.5)

## The firing cable over the ice, as far as there is ice to lie on.
func _draw_cables(v):
	if phase == "dead" or phase == "bait" or awake():
		return
	for i in range(charges.size()):
		var a: Vector2 = clock + Vector2(20, 10)
		var b: Vector2 = charges[i].p + Vector2(2, 20)
		var d := b - a
		var side := d.normalized().orthogonal() * 46.0 * (1.0 if i == 1 else -1.0)
		var n := int(d.length() / STRIDE)
		for k in range(1, n):
			var u := (k + 0.5) / n
			var q := a + d * u + side * sin(u * PI)            # it lies in a long bow
			if sc.visible_at(q, 30.0) and not lake.hole(q):
				v.put("vx_lk_cable", q, (d + side * cos(u * PI) * PI).angle(), STRIDE / 30.0, Color(0, 0, 0, 1), sc.ground_lift(q), q.y - 90.0)

func shade():
	if sc.visible_at(clock, 90.0):
		sc._shadow(clock + Vector2(8, 6), 34.0, 0.6)
	for x in charges:
		if not x.blown and sc.visible_at(x.p, 90.0):
			sc._shadow(x.p + Vector2(8, 6), 26.0, 0.5)
	if not white.is_empty() and sc.visible_at(white.p, 60.0):
		sc._shadow(white.p, 26.0, 0.75 - 0.012 * float(white.z))
	super()

## A knock is something you see too: rings over the snow round the charge.
func fx(ci: CanvasItem, vt: float):
	super(ci, vt)
	if phase != "reach" or show > 0.0 or not shown:
		return
	if beat < 1.6:
		for x in charges:
			if x.on and x.p.distance_to(beast.heard) < 4.0 and sc.visible_at(x.p, 300.0):
				var q: Vector2 = x.p - Vector2(0, sc.ground_lift(x.p) * vt)
				for i in range(3):
					var u := beat / 1.6 - i * 0.14
					if u > 0.0:
						ci.draw_arc(q, 260.0 * u, 0.0, TAU, 60, Color(LAMP, 0.5 * (1.0 - u) * (1.0 - i * 0.25)), 2.4 - i * 0.5)
