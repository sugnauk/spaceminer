extends "res://src/planets/giants/giant_hunt.gd"
## "The desert that sings" (The Hunt, main story act 2): a hunt whose signs and
## bait are a story. The Vharr play the stolen song from a relay in the desert
## and a Great worm has come to it. Two ways to silence it:
##   reach  land south of it. The worm circles under the relay (its ridge shows
##          where) and takes whoever walks near it, a Vharr patrol first
##   cut    pull the breaker on the mast: the song stops, the Vharr run, and
##          the worm comes for you. From there on it is the hunt as it is
##          everywhere (giant_hunt.gd): wake, fight, run, last, dead
##   lead   or take the shard it is sung from: it follows the song now. Throw it down by the
##          three grown throats that pass the song on, and what comes up for it
##          takes them and their guards
##   over   all three gone: it gets its shard and leaves
## The terms (contract.hunt) keep it all over a landing: way ("" | "slain" |
## "led"), stage ("" | "cut" | "lead"), down: [throats]. The lines said here
## are in the step's `says` (tools/content_act2.py). The worm is
## singing_worm.gd, the models are singing_relay.py.

const Worm := preload("res://src/planets/giants/singing_worm.gd")
const THROATS := [[0.19, 0.36], [0.8, 0.42], [0.53, 0.62]]
const ROCKS := [[0.5, 0.16], [0.1, 0.64], [0.33, 0.17], [0.27, 0.82], [0.67, 0.2], [0.68, 0.74], [0.91, 0.66]]
const HOLD_T := 1.8              # s to pull the breaker or work the shard loose
const THROW := 250.0             # how far you can throw it
const FLIGHT := 0.7
const TAKES := 118.0             # a throat this close to where it comes up goes with it
const SHOW := 390.0              # the patrol goes once you are near enough to watch
const GRACE_K := 0.45            # its blows on you before the fight
const VERSE := 5.0               # s between two pulses of the song
const GOLD := Color("#ffce69")
const EVIL := Color(1.0, 0.2, 0.22)

var relay := Vector2.ZERO
var cradle := Vector2.ZERO       # where the shard sits
var breaker := Vector2.ZERO
var stash := Vector2.ZERO        # what the miners left at the mast: rounds and medpens, once
var stash_left := true
var throats: Array = []          # {p, on, t, box, a}
var shard := {}                  # {p, from, t}: lying there or in the air; {} while you hold it or it is gone
var held := false
var column: Array = []           # the patrol that shows you what not to do
var fed := false
var told := {}
var verse := 0.0
var said_near := false
var wreck_t := -1.0              # s since the mast came down
var look := 0.0                  # how much the camera looks its way, before the fight

func _init(scene, at: Node):
	super(scene, at)
	stores = "the miners'"
	terms.read = ["spines", "carcass", "rock"]          # Talbot told you what it is like
	signs = []
	if bool(terms.get("done", false)):
		phase = "over" if str(terms.get("way", "")) == "led" else "dead"
	elif str(terms.get("stage", "")) == "cut":
		phase = "bait"                                    # it is still down there: call it again
		wreck_t = 99.0
	elif str(terms.get("stage", "")) == "lead":
		phase = "lead"
		held = true
	else:
		phase = "reach"
	if phase in ["bait", "dead"] or phase == "over":
		for x in throats:
			_fold(x)
		wreck_t = 99.0
	else:
		sc.solids.append(Rect2(relay - Vector2(20, 14), Vector2(40, 26)))
	_people()
	sc.objective.p = _next()

func _make_beast():
	return Worm.new(self)

func _lay():
	info = info.duplicate()
	info.slabs = ROCKS
	info.lair = [0.38, 0.53]
	info.signs = []
	info.baits = []
	info.bait_say = "It heard you stop the song. Get clear of the relay"
	super()
	slabs[0].p = _at(0.5, 0.16)
	slabs[0].firm = true                                 # the relay's own rock cracks, but stands
	relay = slabs[0].p - Vector2(0, 26)
	cradle = relay + Vector2(46, 28)
	breaker = relay + Vector2(-26, 24)
	stash = relay + Vector2(-64, 46)
	baits = [{"p": sand_near(relay + Vector2(30, 140), 40.0), "label": "Sing a line of it into the ground: the worm comes", "say": "", "key": "camp", "doing": "Singing", "t": 0.0}]
	if str(terms.get("stage", "")) == "":
		phase = "reach"                                   # before the worm is made: it asks
	elif str(terms.stage) == "lead" and not bool(terms.get("done", false)):
		phase = "lead"
	for i in range(THROATS.size()):
		var q := _at(THROATS[i][0], THROATS[i][1])
		var x := {"p": q, "on": true, "t": 0.0, "a": [0.25, -0.3, 0.05][i], "box": Rect2(q - Vector2(12, 9), Vector2(24, 18))}
		throats.append(x)
		if (terms.get("down", []) as Array).has(i):
			_fold(x)
		else:
			sc.solids.append(x.box)

func home_p() -> Vector2:
	return relay + Vector2(0, 130)

## Before the fight: the song has it.
func story() -> bool:
	return phase in ["reach", "lead", "over"]

func on_field(p: Vector2) -> bool:
	return field.grow(10.0).has_point(p)

func singing() -> int:
	return throats.filter(func(x): return x.on).size()

func _wide() -> float:
	if story() and look > 0.05 and (phase != "over" or t < 12.0):
		return 0.92                                         # it is up: that is worth seeing whole
	match phase:
		"lead":
			return 0.62
		"reach":
			return 0.6 if meal() != Vector2.INF else lerpf(0.3, 0.72, _close())
		"over":
			return 0.45 if t < 7.0 else 0.0
	return super()

func focus(home: Vector2) -> Vector2:
	if not story():
		return super(home)
	if look > 0.0:
		return home + (beast.look_at() - home).limit_length(235.0) * 0.75 * look
	if meal() != Vector2.INF:
		return home + (meal() - home).limit_length(170.0) * smoothstep(0.3, 0.6, cam_k)
	if phase == "reach":                                  # the mast is taller than the view
		return home + ((relay - Vector2(0, 40)) - home).limit_length(110.0) * _close()
	return home

## 1 at the relay, 0 well away from it.
func _close() -> float:
	return smoothstep(330.0, 190.0, sc.player.p.distance_to(relay + Vector2(0, 40)))

func say(key: String):
	if told.has(key) or not (terms.get("says", {}) as Dictionary).has(key):
		return
	told[key] = true
	g.story.speak(terms.says[key])

## What the score plays here: the forty voices, then the Vharr's march over
## them, then the hunt.
func piece() -> String:
	return "song" if phase == "over" or phase == "reach" else "hunters" if phase == "lead" else "game"

# --------------------------------------------------------------- the Vharr

## More of them, over the edge of the sand furthest from you.
func _send(n: int):
	var x := 0.03 if sc.player.p.x > field.get_center().x else 0.97
	sc.rooms.append(Rect2i(Vector2i(_spot(0.3, 0.3) / T), Vector2i(36, 14)))
	for i in range(n):
		var e: Dictionary = sc.spawn_enemy(_spot(x, 0.35) + Vector2(0, 34 * i), sc.rooms.size() - 1, "")
		e.state = "fight"
	sound("brood_call", -3.0)

## A place on the field with no dice in it.
func _spot(x: float, y: float) -> Vector2:
	return field.position + field.size * Vector2(x, y)

func _people():
	if not phase in ["reach", "lead"] or sc.calm:
		return
	var posts: Array = [[relay + Vector2(0, 50), 4]] if phase == "reach" else []
	for x in throats:
		if x.on:
			posts.append([x.p, 4])
	for q in posts:
		var c := Vector2i((q[0] as Vector2) / T)
		sc.rooms.append(Rect2i(c - Vector2i(4, 2), Vector2i(8, 6)))
		for i in range(int(q[1])):
			var e: Dictionary = sc.spawn_enemy(q[0] + Vector2.from_angle(i * TAU / 4 + 0.6) * Vector2(74, 52), sc.rooms.size() - 1, "")
			e.to = e.p
	if phase == "reach":
		sc.rooms.append(Rect2i(Vector2i(_spot(0.42, 0.8) / T), Vector2i(12, 5)))
		var first: int = sc.enemies.size()
		for i in range(4):
			sc.brood.kind(sc.spawn_enemy(_spot(0.41, 0.9) + Vector2(-34 * (i / 2), 26 * (i % 2)), sc.rooms.size() - 1, ""))
		for e in sc.enemies.slice(first):                 # broodlings bring their litter along
			e.march = true
			column.append(e)

## Where the patrol walks: past your landing, in step, over open sand.
func _march(e: Dictionary, dt: float) -> bool:
	if not e.get("march", false):
		return false
	if fed or float(e.hp) < float(e.max_hp) or str(e.state) != "patrol" or e.p.distance_to(sc.player.p) < 120.0:
		e.march = false
		return false
	sc.brood.kind(e)
	e.hit = 0.0
	e.moving = false
	var i: int = column.find(e)
	var x := lerpf(0.41, 0.6, 0.5 - 0.5 * cos(sc.t * TAU / 24.0))           # up and down before your landing
	sc.walk_to(e, _spot(x, 0.9) + Vector2(-34 * (i / 2), 26 * (i % 2)), 52.0, dt)
	return true

## Where dinner is, while the patrol is still walking.
func meal() -> Vector2:
	if phase != "reach" or fed or column.is_empty() or sc.pfly != null:
		return Vector2.INF
	var c := Vector2.ZERO
	var n := 0
	for e in column:
		if not e.dead and e.get("march", false):
			c += e.p
			n += 1
	if n == 0:
		fed = true
		return Vector2.INF
	c /= n
	return c if sc.t > 4.0 and c.distance_to(sc.player.p) < SHOW else Vector2.INF

func drives(e: Dictionary, dt: float) -> bool:
	if e.get("bolt", false):
		e.hit = maxf(0.0, float(e.hit) - dt * 4.0)
		e.moving = false
		sc.brood.kind(e)
		var out := Vector2(field.position.x - 60.0 if e.p.x < field.get_center().x else field.end.x + 60.0, e.p.y)
		var was: Vector2 = e.p
		sc.walk_to(e, out, 118.0, dt)
		e.stuck = float(e.get("stuck", 0.0)) + dt if was.distance_to(e.p) < 0.2 else 0.0
		if absf(e.p.x - out.x) < 50.0 or float(e.stuck) > 1.5 or e.p.distance_to(sc.player.p) > 900.0:
			e.gone = true                                 # taken off the field by step(), not while it is walked through
		return true
	return _march(e, dt)

## The song is over: nobody stays on that sand.
func _bolt():
	for e in sc.enemies:
		if not e.dead:
			e.bolt = true
			e.state = "fight"
			e.erase("march")
	sound("brood_call", -4.0)

## A blow of the worm's, on everybody: you, your crew, and them.
func blow(p: Vector2, r: float, dmg: float) -> bool:
	var hit := super(p, r, dmg * (GRACE_K if story() else 1.0))
	var ate := 0
	for e in sc.enemies.duplicate():
		var d: float = e.p.distance_to(p)
		if e.dead or d > r + 26.0:
			continue
		if d < 46.0:
			ate += 1
			sc.enemies.erase(e)
			sc.acts.splash(e.p, rng.randf() * TAU, 20.0)
		else:
			sc.hurt_enemy(e, 400.0, p, true, false)
	if ate > 0:
		sound("brood_hiss", 0.0)
	if story():
		if not fed and column.any(func(e): return e.dead or not sc.enemies.has(e)):
			fed = true
			for e in column:
				e.march = false
			say("eaten")
		if phase == "lead":
			for i in range(throats.size()):
				if throats[i].on and (throats[i].p as Vector2).distance_to(p) < TAKES:
					_break_throat(i)
	return hit

# --------------------------------------------------------------- the relay

func _fold(x: Dictionary):
	x.on = false
	x.t = 99.0
	sc.solids.erase(x.box)

func _break_throat(i: int):
	var x: Dictionary = throats[i]
	_fold(x)
	x.t = 0.0
	if not terms.has("down"):
		terms.down = []
	terms.down.append(i)
	sound("giant_crack", 1.0)
	sound("brood_hiss", 1.0)
	quake(0.9, x.p)
	for n in range(14):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40.0, 170.0)
		sc.acts.bit("", x.p, ground(x.p) + rng.randf_range(20.0, 90.0), v, rng.randf_range(60.0, 220.0), 1.4, rng.randf_range(0.5, 1.1), "vx_act_chip")
	var left := singing()
	if left > 0:
		_send(3)
		g.notify("A throat is down. %d still %s" % [left, "sings" if left == 1 else "sing"], Color("#8fe07a"))
		if left == 1:
			say("throat")
	else:
		_led()

func _topple():
	if wreck_t >= 0.0:
		return
	wreck_t = 0.0
	sound("giant_crack", 0.0)
	quake(0.7, relay)
	for n in range(18):
		var v := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 150.0)
		sc.acts.bit("", relay, ground(relay) + rng.randf_range(30.0, 110.0), v, rng.randf_range(40.0, 160.0), 1.2, rng.randf_range(0.4, 0.9), "vx_act_spark" if n % 3 == 0 else "vx_act_chip")
	for s in sc.solids.duplicate():
		if s is Rect2 and s.has_point(relay):
			sc.solids.erase(s)

## Pulled: the song stops, and it knows who did it.
func _cut():
	terms.stage = "cut"
	sc.acts.chips(breaker, Vector2(0, 1), 8, 12.0, "vx_act_spark", 1.0)
	sound("giant_crack", -2.0)
	_topple()
	for x in throats:
		if x.on:
			_fold(x)
			x.t = 0.0
	_bolt()
	say("cut")
	_baited(baits[0])

func _take():
	terms.stage = "lead"
	held = true
	sound("collect", 0.0)
	_topple()
	to("lead")
	for e in sc.enemies:                                   # every one of them heard it stop
		e.erase("march")
		if not e.dead:
			e.state = "fight"
	_send(4)
	say("took")
	g.notify("You have the song. Throw the shard by one of the three throats and get clear", GOLD)

func _led():
	terms.way = "led"
	terms.done = true
	to("over")
	held = false
	if shard.is_empty():
		shard = {"p": sc.player.p, "from": sc.player.p, "t": 1.0}
	_bolt()
	say("led")
	g.notify("The relay is dead, and %s has its song" % terms.name, Color("#ffcf4a"))

func killed():
	terms.way = "slain"
	super()

func _baited(b: Dictionary):
	match str(b.get("key", "")):
		"cut":
			_cut()
		"take":
			_take()
		_:
			super(b)

# --------------------------------------------------------------- the shard

func song_p() -> Vector2:
	return sc.player.p if held else shard.p if not shard.is_empty() else relay

## It hears the shard through sand, not through rock or air.
func heard_song() -> bool:
	if not held and (shard.is_empty() or float(shard.t) < 1.0):
		return false
	return on_field(song_p()) and rock(song_p()).is_empty()

func throw_at() -> Vector2:
	var to_: Vector2 = sc.player.p + sc.aim * THROW
	for x in throats:                                     # near enough to one: beside it
		if x.on and (x.p as Vector2).distance_to(to_) < 130.0 and (x.p as Vector2).distance_to(sc.player.p) < THROW + 40.0:
			return x.p + ((sc.player.p - x.p) as Vector2).normalized() * 34.0
	return inside(to_, 20.0)

func _throw():
	held = false
	shard = {"p": throw_at(), "from": sc.player.p, "t": 0.0}
	sound("foot_throw" if g.audio.streams.has("foot_throw") else "clamp", -3.0)

func step(dt: float):
	super(dt)
	if dt <= 0.0:
		return
	sc.enemies = sc.enemies.filter(func(e): return not e.get("gone", false))
	for s in slabs:
		if s.get("firm", false):
			s.state = mini(int(s.state), 1)
	for x in throats:
		if not x.on:
			x.t = float(x.t) + dt
	if wreck_t >= 0.0:
		wreck_t += dt
	if not shard.is_empty() and float(shard.t) < 1.0:
		shard.t = minf(1.0, float(shard.t) + dt / FLIGHT)
		if float(shard.t) >= 1.0:
			sound("scan_done" if g.audio.streams.has("scan_done") else "collect", -4.0)
			burst(shard.p, 3, 0.4, 0.7)
			if phase == "lead" and not rock(shard.p).is_empty():
				g.notify("The rock drowns it out. It has to lie on sand", GOLD)
	var up: bool = story() and beast.st in ["heave", "path"] and sc.player.p.distance_to(beast.base if beast.st == "path" else beast.p) < 520.0
	look = move_toward(look, 1.0 if up else 0.0, dt * (1.6 if up else 0.8))
	if phase == "reach" and not said_near and sc.player.p.distance_to(relay) < 300.0:
		said_near = true
		say("relay")
	if phase == "lead":
		sc.music_heat = 2.0
	if phase == "over" and not shard.is_empty() and t > 1.2 and beast.st == "hunt" and t < 40.0:
		# one last time, gently, for the shard
		beast.p = sand_near(shard.p, 24.0)
		shard = {}
		beast._rise_at(beast.p, 0.8)
	if story() and phase != "over" and singing() > 0:
		verse += dt
		if verse >= VERSE:
			verse = 0.0
			if sc.player.p.distance_to(beast.p) < 700.0:
				sound("krak_sing", -9.0)                      # and the sand answers

# -------------------------------------------------------- what to do, where

func _next() -> Vector2:
	match phase:
		"reach":
			return cradle.lerp(breaker, 0.5)
		"lead":
			if not held and not shard.is_empty() and beast.st == "hunt" and beast.cd > 0.0:
				return shard.p
			var best := INF
			var at := relay
			for x in throats:
				var d: float = sc.player.p.distance_to(x.p)
				if x.on and d < best:
					best = d
					at = x.p
			return at
		"over":
			return sc.ramp_p
		"bait":
			return baits[0].p
	return super()

func text() -> String:
	match phase:
		"reach":
			if sc.player.p.distance_to(relay) < 150.0:
				return "Pull the breaker and fight what comes, or take the shard and lead the worm onto the Vharr"
			return "Reach the relay. Keep off the sand near the ridge: it hears footsteps"
		"lead":
			var n := "%d of 3 throats down" % (3 - singing())
			if held:
				return "It follows the shard. Throw it by a throat and get clear  ·  " + n
			return ("It's coming for the shard. Get clear" if heard_song() else "Pick the shard up again") + "  ·  " + n
		"over":
			return "The relay is silent. Walk back to your ship and take off"
		"wake":
			return "%s heard you. Get clear of the relay, onto another rock" % terms.name
		"bait":
			return "Sing %s up again at the broken relay  ·  %d %s left" % [terms.name, tries_left(), "try" if tries_left() == 1 else "tries"]
	return super()

func near() -> bool:
	var p: Vector2 = sc.player.p
	var key: String = g.controls.prompt("interact")
	if work.is_empty() and phase == "reach" and not (stash_left and p.distance_to(stash) < 24.0 and p.distance_to(stash) < p.distance_to(breaker)):
		var pull := p.distance_to(breaker) < p.distance_to(cradle)
		var at := breaker if pull else cradle
		if p.distance_to(at) < NEAR:
			sc.near = {"kind": "giant", "at": at, "need": HOLD_T, "ref": {"p": at, "key": "cut" if pull else "take", "doing": "Pulling the breaker" if pull else "Working the shard loose"}}
			sc.prompt = key + (" Pull the breaker: the song stops, and the worm comes for you" if pull else " Take the shard: the worm follows it, onto the Vharr")
			return true
	if phase == "lead" and not held and not shard.is_empty() and float(shard.t) >= 1.0 and p.distance_to(shard.p) < NEAR:
		sc.near = {"kind": "giant", "shard": true, "at": shard.p}
		sc.prompt = key + " Pick up the shard"
		return true
	if work.is_empty() and stash_left and p.distance_to(stash) < 24.0:
		sc.near = {"kind": "giant", "stash": true, "at": stash}
		sc.prompt = key + " Take the miners' ammunition and medpens"
		return true
	return super()

func near_last() -> bool:
	if phase == "lead" and held:
		sc.near = {"kind": "giant", "throw": true, "at": sc.player.p}
		var there := throats.any(func(x): return x.on and (x.p as Vector2).distance_to(throw_at()) < 40.0)
		sc.prompt = g.controls.prompt("interact") + (" Throw the shard by the throat" if there else " Throw the shard")
		return true
	return false

func use(n: Dictionary):
	if n.has("throw"):
		_throw()
	elif n.has("shard"):
		held = true
		shard = {}
		sound("collect", -3.0)
	elif n.has("stash"):
		stash_left = false
		_refill()
	else:
		super(n)

## Rounds stop on its shell, whether or not you mean to fight it.
func shot(b: Dictionary, q: Vector2):
	if story():
		beast.shot(b, q)
	else:
		super(b, q)

func on_line(p: Vector2, q: Vector2) -> bool:
	return beast.on_line(p, q) if story() else super(p, q)

# ----------------------------------------------------------------- drawing

func draw(v):
	super(v)
	var gz := 0.0
	var sings: float = 0.5 + 0.5 * cos(verse / VERSE * TAU)
	if sc.visible_at(relay, 220.0):
		gz = sc.ground_lift(relay)
		var standing := wreck_t < 0.0
		v.put("vx_rl_mast" if standing else "vx_rl_mast_x", relay, 0.0, 1.5, Color(0, 0, 0, 1), gz - 1.0, relay.y + 6.0)
		if standing:
			v.put("vx_rl_dish", relay, sin(sc.t * 0.23) * 0.7, 1.5, Color(0, 0, 0.12 * sings, 1), gz + 105.0, relay.y + 6.5)
			v.add_light(relay + Vector2(0, 30), gz + 130.0, 130.0, EVIL, 0.5 + 0.7 * sings)
		else:
			var fall := clampf(wreck_t / 0.8, 0.0, 1.0)
			var q := relay.lerp(relay + Vector2(84, 40), fall)
			v.put("vx_rl_dish_x", q, fall * 0.7, 1.5, Color(0, 0, 0, 1), lerpf(gz + 105.0, sc.ground_lift(q) - 2.0, fall * fall), q.y + 4.0)
		v.put("vx_rl_cradle", cradle, 0.0, 1.35, Color(0, 0, 0, 1), sc.ground_lift(cradle), cradle.y)
		if stash_left:
			v.put("vx_dec_crates", stash, 0.2, 1.0, Color(0, 0, 0.2, 1), sc.ground_lift(stash), stash.y)
			v.add_light(stash, sc.ground_lift(stash) + 12.0, 46.0, Color(1.0, 0.75, 0.3), 0.5)
		if phase == "reach":
			v.add_light(breaker + Vector2(0, 8), sc.ground_lift(breaker) + 14.0, 52.0, Color(1.0, 0.72, 0.2), 0.7 + 0.3 * sin(sc.t * 4.0))
			_draw_shard(v, cradle, sc.ground_lift(cradle) + 5.0, cradle.y + 0.5, sings)
	for x in throats:
		if not sc.visible_at(x.p, 200.0):
			continue
		gz = sc.ground_lift(x.p)
		if x.on:
			v.put("vx_rl_throat", x.p, x.a + 0.05 * sin(sc.t * 1.3 + x.p.x), 1.5 * (1.0 + 0.012 * sings), Color(0, 0, 0.1 * sings, 1), gz - 2.0, x.p.y + 4.0)
			v.add_light(x.p + Vector2(0, 34), gz + 92.0, 150.0, EVIL, 0.55 + 0.9 * sings)
		else:
			var fall := clampf(float(x.t) / 0.7, 0.0, 1.0)
			v.put("vx_rl_throat_x", x.p, x.a, 1.5, Color(0, 0, 0, 1), gz - 2.0, x.p.y)
			var q: Vector2 = x.p + Vector2(74, 26) * fall
			v.put("vx_rl_horn", q, 0.3 + x.a, 1.5, Color(0, 0, 0, 1), sc.ground_lift(q) + 66.0 * (1.0 - fall * fall) - 3.0, q.y)
	if held and not sc.dead:
		var q: Vector2 = sc.player.p + Vector2(0, -7)
		_draw_shard(v, q, sc.ground_lift(q) + 44.0 + 2.0 * sin(sc.t * 2.2), sc.player.p.y - 1.0, sings, 0.6)
	elif not shard.is_empty():
		var u := float(shard.t)
		var q: Vector2 = (shard.from as Vector2).lerp(shard.p, u)
		_draw_shard(v, q, sc.ground_lift(q) + sin(u * PI) * 80.0 + (0.0 if u >= 1.0 else 6.0), q.y + 2.0, sings, 0.9)

func _draw_shard(v, p: Vector2, z: float, order: float, sings: float, k := 1.0):
	v.put("vx_rl_shard", p, 0.2, 1.3 * k, Color(0, 0, 0.12 + 0.12 * sings, 1), z, order)
	v.add_light(p + Vector2(0, 10), z + 12.0, 95.0, Color(1.0, 0.8, 0.42), 0.8 + 0.6 * sings)

func shade():
	if sc.visible_at(relay, 220.0):
		sc._shadow(relay + Vector2(16, 12), 46.0, 0.6)
	for x in throats:
		if sc.visible_at(x.p, 120.0):
			sc._shadow(x.p + Vector2(10, 8), 40.0 if x.on else 28.0, 0.6)
	super()

## The song itself: slow rings over the sand, red from the throats, gold from
## the shard. They are how you see that something is listening.
func fx(ci: CanvasItem, vt: float):
	super(ci, vt)
	if not phase in ["reach", "lead"]:
		return
	for x in throats:
		if x.on:
			_ring(ci, vt, x.p, 210.0, EVIL, 0.0)
	if phase == "reach":
		_ring(ci, vt, cradle, 300.0, GOLD, 0.35)
	elif heard_song():
		_ring(ci, vt, song_p(), 190.0, GOLD, 0.35)
	if phase == "lead" and held and not sc.dead:
		var at := throw_at()
		var q := at - Vector2(0, sc.ground_lift(at) * vt)
		ci.draw_arc(q, 13.0, 0.0, TAU, 28, Color(GOLD, 0.75), 1.6)
		ci.draw_circle(q, 2.4, Color(GOLD, 0.75))

func _ring(ci: CanvasItem, vt: float, p: Vector2, r: float, col: Color, late: float):
	if not sc.visible_at(p, r):
		return
	var q := p - Vector2(0, sc.ground_lift(p) * vt)
	for i in range(3):
		var u := fposmod(verse / VERSE - late - i * 0.09, 1.0) * 1.9
		if u < 1.0:
			ci.draw_arc(q, r * u, 0.0, TAU, 60, Color(col, 0.42 * (1.0 - u) * (1.0 - i * 0.25)), 2.2 - i * 0.5)
