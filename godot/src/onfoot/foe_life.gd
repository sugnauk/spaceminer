extends RefCounted
## What the other side do with their time while nobody bothers them: a hand of
## cards, soup by the fire, a bunk, a quarrel, a leaking pipe, and dogs at
## their heels. Reached as scene.life (null on most jobs); a place subclasses
## it and lays out its own (planets/base_life.gd).
##
##   nook(kind, p, seats)   somewhere to be. A seat: {p, face, do, z}
##   settle(e, seat)        someone who starts there; roam() moves them on
##   hound(p, handler)      a guard dog
##
## Hooks in stations/derelict.gd: first() before an enemy thinks (dogs, whoever
## is still getting up), idle() instead of the patrol's wandering, looks() in
## sees(), helpless() in melee(), hurt() before a dog would die, draw() before
## foe_look.gd.
##
## Someone busy sees half as far and only what is in front of them. Asleep they
## see nothing: your steps wake them if you run, a shot always does. It takes
## them a moment to get to their feet. Dogs go by smell: walls and the dark are
## no help, distance and rain are.
##
## On an enemy: e.life = {seat, there, t, up}; e.dog = {of, nose, bark, ...}.
## Models: art/voxel/pipeline/camp_life.py, dogs from own_pets.py.

const FoeLook := preload("res://src/onfoot/foe_look.gd")
const Acts := preload("res://src/onfoot/acts.gd")
const CREWS := ["bandit", "rust", "wrecker", "guard"]      # who has models for it
const SEES := 0.55               # the share of their reach, busy
const FRONT := 1.15              # rad either side of where they face
const UP := {"sleep": 1.7, "sit": 0.55, "kneel": 0.4, "stand": 0.15}
const LOW := {"cards": "sit", "eat": "sit", "warm": "sit", "sit": "sit", "work": "kneel", "sleep": "sleep"}
const WAKE_R := 92.0             # a run wakes a sleeper this near
const STAY := [22.0, 55.0]       # s before they feel like something else
const SAY_GAP := [6.0, 11.0]
const SAY_R := 330.0
const NOSE := 150.0              # how far a dog smells you
const SNIFF := 1.7               # s from the first whiff to the bark
const BARK_R := 260.0
const DOG := {"hp": 46.0, "speed": 132.0, "bite": 8.0, "reach": 24.0, "cd": 1.2, "k": 0.78}
const STRIDE := 4.2
const WAIL := 32.0
const RUN_R := 620.0             # they run for the siren from this far
const CRANK := 1.2
const FIX_T := 3.0
const SCARE := 340.0             # a fight this near is a worker's business
const LOOK_T := 5.0
const PLEAS := ["Don't shoot! I only dig!", "Please, I'm not one of them!", "They make us work here!"]
const TEMPER := ["run", "hide", "beg", "hide", "run"]
const TEAL := Color("#a7e2d6")
const GOOD := Color("#8fe07a")

var s                            # the scene
var g
var rng := RandomNumberGenerator.new()
var nooks: Array = []            # {k, p, seats}
var loose: Array = []            # dogs out of the fight: {p, face, walk, to, by}
var say_t := 4.0
var blind := false               # dev: they never notice you (stills, tests)
var siren := {}                  # {p, cut, wail, runner, crank}
var breaker := {}                # {p, off, fixer, fix}
var workers: Array = []          # {p, face, mood, temper, ...}
var asked := 0
var lost := 0                    # got out
var beep := 0.0
var roam := INF                  # how far they go for something else to do
var look_p := Vector2.INF        # what just bolted past
var look_t := 0.0
var on := true                   # nobody goes back to their cards once the alarm has gone

func _init(scene, seed_: int):
	s = scene
	g = s.g
	rng.seed = seed_

# ------------------------------------------------------------------- places

func nook(k: String, p: Vector2, seats: Array) -> Dictionary:
	var n := {"k": k, "p": p, "seats": []}
	for q in seats:
		n.seats.append({"p": p + (q[0] as Vector2), "face": float(q[1]), "do": str(q[2]), "z": float(q[3]) if q.size() > 3 else 0.0, "nook": k, "who": null})
	nooks.append(n)
	return n

## Two behind the door of each walled yard (planets/ground_rows.gd), passing the time.
func yards():
	for y in s.map.get("yards", []):
		var by: Array = y["in"]
		var mid: Vector2 = (by[0] + by[1]) * 0.5
		var way: float = ((by[1] as Vector2) - by[0]).angle()
		var n := nook("yard", mid, [[by[0] - mid, way, "talk"], [by[1] - mid, way + PI, "talk"]])
		n.p = (y.r as Rect2).get_center()
		n.half = (y.r as Rect2).size * 0.5

## The two the map put in each yard are the ones who pass the time there. Nobody chats alone.
func mind_yards():
	for n in nooks.filter(func(q): return str(q.k) == "yard"):
		var there: Array = s.enemies.filter(func(e): return not e.dead and not e.has("life") and fits(e) and Rect2(n.p - n.half, n.half * 2.0).has_point(e.p))
		if there.size() >= n.seats.size():
			for i in range(n.seats.size()):
				settle(there[i], n.seats[i])

## Can this one take part? Heavies, snipers and the clever ones stay on guard.
func fits(e: Dictionary) -> bool:
	for k in [s.brood, s.robots, s.wreckers, s.company]:
		k.kind(e)                    # settles what they are
	return str(e.role) == "" and not e.boss and not e.has("dog") and FoeLook.crew_of(str(e.get("model", s.foe.model))) in CREWS and s.special(e) == ""

func settle(e: Dictionary, seat: Dictionary, there := true):
	leave(e)
	seat.who = e
	e.life = {"seat": seat, "there": there, "t": rng.randf_range(STAY[0], STAY[1]), "up": 0.0, "ph": rng.randf() * 20.0}
	if there:
		e.p = seat.p
		e.face = seat.face

func leave(e: Dictionary):
	if e.has("life"):
		e.life.seat.who = null
		e.erase("life")

func free_seats(k := "") -> Array:
	var out: Array = []
	for n in nooks:
		if k == "" or str(n.k) == k:
			out.append_array(n.seats.filter(func(q): return q.who == null))
	return out

func doing(e: Dictionary) -> String:
	return str(e.life.seat.do) if e.has("life") and bool(e.life.there) else ""

# ---------------------------------------------------------------- each frame

func step(dt: float):
	if dt <= 0.0 or s.dead:
		return
	say_t -= dt
	if say_t <= 0.0:
		say_t = rng.randf_range(SAY_GAP[0], SAY_GAP[1])
		_chat()
	for d in loose:
		_wander_off(d, dt)

## Before anything else an enemy does. True: that was their turn.
func first(e: Dictionary, dt: float) -> bool:
	if e.has("dog"):
		_dog(e, dt)
		return true
	if not e.has("life") or str(e.state) == "patrol":
		return is_same(e, siren.get("runner")) and str(e.state) == "fight" and float(e.get("stagger", 0.0)) <= 0.0 and _run_for_it(e, dt)
	var l: Dictionary = e.life
	if float(l.up) <= 0.0:                       # just found out
		l.up = float(UP[LOW.get(doing(e), "stand")]) * rng.randf_range(0.85, 1.2)
	l.up = float(l.up) - dt
	if float(l.up) <= 0.0:
		leave(e)
		return false
	e.moving = false
	return true

## In place of wandering about their room.
func idle(e: Dictionary, sp: float, dt: float) -> bool:
	if is_same(e, breaker.get("fixer")):
		return _see_about_it(e, sp, dt)
	if look_t > 0.0 and not e.has("life") and e.p.distance_to(look_p) < 420.0:
		e.moving = false             # what frightened them?
		e.face = s.turn(float(e.face), (look_p - e.p).angle(), dt, 5.0)
		return true
	if not e.has("life"):
		return false
	var l: Dictionary = e.life
	var q: Dictionary = l.seat
	if not bool(l.there):
		if e.p.distance_to(q.p) < 7.0:
			l.there = true
			l.t = rng.randf_range(STAY[0], STAY[1])
			e.v = Vector2.ZERO
		else:
			l.t = float(l.t) - dt
			if e.p.distance_to(q.p) < 26.0 or float(l.t) < -14.0 and e.p.distance_to(q.p) < 140.0:      # round a corner of the furniture
				e.p = e.p.move_toward(q.p, sp * 0.45 * dt)
				e.walk = float(e.walk) + sp * 0.45 * dt
				e.moving = true
				e.face = s.turn(float(e.face), (q.p - e.p).angle(), dt)
			else:
				s.walk_path(e, q.p, sp * 0.5, dt)
				if float(l.t) < -40.0:       # no way there after all
					leave(e)
			return true
	e.moving = false
	e.face = s.turn(float(e.face), float(q.face), dt, 6.0)
	if str(q.do) == "sleep":
		if bool(s.player.get("sprint", false)) and e.p.distance_to(s.player.p) < WAKE_R:
			e.state = "fight"
		return true
	l.t = float(l.t) - dt
	if float(l.t) <= 0.0:
		l.t = rng.randf_range(STAY[0], STAY[1])
		var to := free_seats().filter(func(o): return str(o.do) != "sleep" and str(o.nook) != str(q.nook) and (o.p as Vector2).distance_to(q.p) < roam)
		if on and not to.is_empty():
			settle(e, to[rng.randi() % to.size()], false)
	return true

## Animals bolting past make them look that way.
func startled(herd: Array, dt: float):
	look_t = maxf(0.0, look_t - dt)
	for a in herd:
		if look_t <= 0.0 and float(a.get("run", 0.0)) > 0.0 and s.enemies.any(func(e): return not e.dead and str(e.state) == "patrol" and e.p.distance_to(a.p) < 330.0):
			look_p = a.p
			look_t = LOOK_T
			return

## Could they see somebody at p at all, busy as they are?
func looks(e: Dictionary, p: Vector2) -> bool:
	if e.has("dog") or blind:
		return false
	var what := doing(e)
	if what == "":
		return true
	if what == "sleep":
		return false
	var d: Vector2 = p - e.p
	return d.length() < s.see_r() * SEES and absf(angle_difference(float(e.face), d.angle())) < FRONT

func helpless(e: Dictionary) -> bool:
	return doing(e) == "sleep" or e.has("life") and float(e.life.up) > 0.0 and str(e.life.seat.do) == "sleep"

# --------------------------------------------------------------------- talk

## What is said over cards and so on, near enough for you to hear.
const TALK := {
	"cards": ["Read them and weep.", "You owe me forty.", "Who dealt this?", "Show me your sleeves.", "Again? You're cheating."],
	"eat": ["Soup again.", "Is there any salt?", "I miss real bread.", "Leave some for the night shift."],
	"warm": ["My feet are frozen.", "Pass that over here.", "Four more months of this.", "Hear that? No? Never mind."],
	"sleep": ["Zzz...", "Mm... five more minutes...", "...not the soup..."],
	"work": ["Come on, you old thing.", "Who fixed this last?", "Nearly got it."],
	"talk": ["That was your watch, not mine!", "Say that again.", "I'm not telling the boss. You tell them.", "Every single night!"],
	"stalk": ["Quiet tonight.", "Movement? No. Rocks."]}

func _chat():
	var near_: Array = s.enemies.filter(func(e): return not e.dead and str(e.state) == "patrol" and doing(e) != "" and TALK.has(doing(e)) and e.p.distance_to(s.player.p) < SAY_R)
	if near_.is_empty():
		return
	var e: Dictionary = near_[rng.randi() % near_.size()]
	var l: Array = TALK[doing(e)]
	say(e, str(l[rng.randi() % l.size()]))

func say(e: Dictionary, line: String):
	s.tactics.calls = [{"e": e, "line": line, "t": s.t}]

# ------------------------------------------------- the siren and the lights

## Half of the alarm and the breaker: who runs for one and who goes to see
## about the other. What they do to a place is its own: wail(), douse().
func within(_p: Vector2) -> bool:
	return true

func can_run() -> bool:
	return true

func wail():
	pass

func douse(_off: bool):
	pass

func wailing() -> bool:
	return not siren.is_empty() and float(siren.wail) > 0.0

func _siren(war: bool, dt: float):
	if siren.is_empty() or bool(siren.cut):
		return
	if wailing():
		siren.wail = float(siren.wail) - dt
		beep -= dt
		if beep <= 0.0:
			beep = 2.4
			s.feel.sound("hangar_klaxon", s.feel.far_db(siren.p, -7.0))
		if float(siren.wail) <= 0.0:
			g.notify("The siren runs down. The posts are open again", Color("#a7e2d6"))
		return
	var r = siren.runner
	if r != null and (bool(r.dead) or str(r.state) != "fight"):
		siren.runner = null
		siren.crank = 0.0
	if siren.runner == null and war and not siren.has("done") and can_run():
		var best := RUN_R
		for e in s.enemies:
			if not e.dead and str(e.state) == "fight" and str(e.role) == "" and not e.has("dog") and not e.has("life") and not e.boss and e.p.distance_to(siren.p) < best:
				best = e.p.distance_to(siren.p)
				siren.runner = e
		if siren.runner != null and not siren.has("told"):
			siren.told = true
			say(siren.runner, "The siren! I'll get it!")
			g.notify("One of them is running for the siren: stop them", Color("#ff8a4a"))

func _run_for_it(e: Dictionary, dt: float) -> bool:
	e.moving = false
	if e.p.distance_to(siren.p) > 25.0:
		s.walk_path(e, siren.p + Vector2(0, 14), float(e.speed) * 1.15, dt)
		siren.stuck = float(siren.get("stuck", 0.0)) + (0.0 if e.moving else dt)
		if float(siren.stuck) > 3.0:
			siren.done = true
			siren.runner = null
		return true
	e.face = s.turn(float(e.face), (siren.p - e.p).angle(), dt)
	siren.crank = float(siren.crank) + dt
	if float(siren.crank) >= CRANK:
		siren.runner = null
		siren.done = true
		wail()
	return true

func _cut():
	siren.cut = true
	siren.wail = 0.0
	siren.runner = null
	s.sparks.append({"p": siren.p, "t": 0.5, "col": Color(1.0, 0.85, 0.5)})
	g.audio.play("break", Vector2.ZERO, -6.0)
	g.notify("The siren is cut", GOOD)

func _breaker(dt: float):
	if breaker.is_empty() or not bool(breaker.off):
		return
	var x = breaker.fixer
	if x != null and (bool(x.dead) or str(x.state) != "patrol"):
		breaker.fixer = null
		breaker.wait = 14.0
	breaker.wait = float(breaker.get("wait", 5.0)) - dt
	if breaker.fixer == null and float(breaker.wait) <= 0.0:
		breaker.wait = 6.0
		var best := INF
		for e in s.enemies:
			if not e.dead and str(e.state) == "patrol" and str(e.role) == "" and not e.has("dog") and doing(e) != "sleep" and within(e.p) and e.p.distance_to(breaker.p) < best:
				best = e.p.distance_to(breaker.p)
				breaker.fixer = e
		if breaker.fixer != null:
			leave(breaker.fixer)
			say(breaker.fixer, "The lights again? I'll go.")

func _see_about_it(e: Dictionary, sp: float, dt: float) -> bool:
	e.moving = false
	if e.p.distance_to(breaker.p) > 24.0:
		s.walk_path(e, breaker.p + Vector2(16, 0), sp * 0.6, dt)
		return true
	e.face = s.turn(float(e.face), (breaker.p - e.p).angle(), dt)
	breaker.fix = float(breaker.fix) + dt
	if float(breaker.fix) >= FIX_T:
		breaker.fixer = null
		breaker.wait = 5.0
		douse(false)
	return true

# ------------------------------------------------------------------ workers

## People who are made to work for them. A place says how they walk (go),
## where to (_flee) and what they do (_toil, _help).
func go(_a: Dictionary, _to: Vector2, _sp: float, _dt: float) -> bool:
	return true

func face_to(a: Dictionary, p: Vector2, dt: float):
	a.face = s.turn(float(a.face), (p - (a.p as Vector2)).angle(), dt)

func _toil(_a: Dictionary, _dt: float):
	pass

func _flee(_a: Dictionary, _dt: float):
	pass

func _help(_a: Dictionary, _dt: float):
	pass

func _worker(a: Dictionary, war: bool, dt: float):
	if a.has("gone"):
		return
	a.moving = false
	match str(a.mood):
		"":
			if war and (a.p as Vector2).distance_to(s.player.p) < SCARE:
				_panic(a)
			else:
				_toil(a, dt)
		"run":
			_flee(a, dt)
		"hide":
			if not go(a, a.hole, 96.0, dt):
				return
			a.kneel = true
			a.moving = false
			face_to(a, s.player.p, dt)
			_calm(a, war, dt)
		"beg":
			a.kneel = true
			face_to(a, s.player.p, dt)
			_calm(a, war, dt)
		"siren", "lights", "gun":
			_help(a, dt)

func _panic(a: Dictionary):
	a.arms = ""
	a.case = false
	a.mood = a.temper
	a.quiet = 0.0
	if str(a.mood) == "hide":
		a.hole = _behind(a.p)
	g.notify("One of the workers: \"%s\"" % PLEAS[workers.find(a) % PLEAS.size()], TEAL)

## The far side of something solid from you.
func _behind(p: Vector2) -> Vector2:
	var best := p
	var bd := 260.0
	for r: Rect2 in s.covers:
		var mid := r.get_center()
		if mid.distance_to(p) < bd and mid.distance_to(s.player.p) > 90.0:
			var q: Vector2 = mid + (mid - s.player.p).normalized() * (r.size.length() * 0.5 + 11.0)
			if s.floor_at(q) and not s.blocked(q, 7.0):
				bd = mid.distance_to(p)
				best = q
	return best

func _calm(a: Dictionary, war: bool, dt: float):
	a.quiet = 0.0 if war else float(a.get("quiet", 0.0)) + dt
	if float(a.quiet) > 9.0:
		a.kneel = false
		a.mood = ""

# --------------------------------------------------------------------- dogs

func hound(p: Vector2, of, rest := Vector2.INF) -> Dictionary:
	var e: Dictionary = s.spawn_enemy(p, 0, "")
	e.dog = {"of": of, "nose": 0.0, "bark": 0.0, "rest": rest if rest != Vector2.INF else e.p, "bite": 0.0, "still": rng.randf_range(0.0, 20.0)}
	e.merge({"hp": DOG.hp * float(s.td().hp), "rate": 0.0, "speed": DOG.speed, "range": 18.0, "bare": true, "brood": "", "bot": "", "wr": "", "co": ""}, true)
	e.max_hp = e.hp
	return e

func rain() -> float:
	var w = s.get("wx")
	return float(w.strength) if w is Dictionary else 0.0

func _dog(e: Dictionary, dt: float):
	var d: Dictionary = e.dog
	e.moving = false
	e.cool = float(e.cool) - dt
	if s.dead:
		return
	if float(e.get("stagger", 0.0)) > 0.0:
		e.stagger = float(e.stagger) - dt
		return
	var of = d.of
	if of != null and bool(of.dead):          # it stops, and goes to them
		_let_go(e, of.p)
		return
	var to: Vector2 = s.player.p - e.p
	d.bark = maxf(0.0, float(d.bark) - dt)
	if str(e.state) == "fight":
		if of != null and str(of.state) == "patrol":
			of.state = "fight"
		if float(d.bark) <= 0.0:
			d.bark = rng.randf_range(1.6, 2.6)
			bark(e, -9.0)
		if to.length() > DOG.reach:
			s.chase(e, s.player.p, float(e.speed), dt, s.los(e.p, s.player.p))
		else:
			e.face = s.turn(float(e.face), to.angle(), dt)
			if float(e.cool) <= 0.0:
				e.cool = DOG.cd
				s.hurt_player(DOG.bite * float(s.td().dmg), e.p)
		return
	var reach := NOSE * (1.0 - 0.55 * rain())
	if s.t > 3.0 and to.length() < reach:
		d.nose = float(d.nose) + dt / SNIFF * lerpf(1.6, 0.6, to.length() / reach)
		e.face = s.turn(float(e.face), to.angle(), dt, 6.0)
		d.still = 0.0
		if not d.get("told", false):
			d.told = true
			g.notify("A guard dog has caught your scent: get away from it", Color("#ffb347"))
		if float(d.nose) >= 1.0:
			e.state = "fight"
			bark(e, -4.0)
			s.alert_near(e.p, BARK_R)
			g.notify("The dog has given you away", Color("#ff8a4a"))
		return
	d.nose = maxf(0.0, float(d.nose) - dt * 0.5)
	if float(d.nose) <= 0.0:
		d.told = false
	var home: Vector2 = d.rest
	if of != null:
		var sits: bool = doing(of) != ""
		home = of.p + Vector2.from_angle(float(of.face) + (2.0 if not sits else 1.35)) * (17.0 if not sits else 24.0)
	if e.p.distance_to(home) > (9.0 if float(d.still) <= 0.0 else 24.0):
		d.still = 0.0
		var sp := clampf(e.p.distance_to(home) * 2.2, 26.0, 92.0)
		if e.p.distance_to(home) < 70.0:
			s.walk_to(e, home, sp, dt)
		else:
			s.walk_path(e, home, sp, dt)
	else:
		d.still = float(d.still) + dt

func bark(e: Dictionary, db: float):
	say(e, ["Rrrf!", "Wuff! Wuff!", "Grrr..."][rng.randi() % 3])
	s.feel.sound("thorn_hound", s.feel.far_db(e.p, db))

## Nobody has to kill a dog: beaten, it turns tail. True when that was it.
func hurt(e: Dictionary, dmg: float) -> bool:
	if not e.has("dog"):
		return false
	e.hit = 1.0
	e.hp = float(e.hp) - dmg
	e.state = "fight"
	if float(e.hp) <= 0.0:
		_let_go(e, Vector2.INF)
		g.notify("The dog has had enough and runs for it", Color("#a7e2d6"))
	return true

func _let_go(e: Dictionary, by: Vector2):
	e.dead = true
	var to: Vector2 = by + Vector2(16, 6) if by != Vector2.INF else e.p + (e.p - s.player.p).normalized() * 900.0
	loose.append({"p": e.p, "face": e.face, "walk": e.walk, "to": to, "by": by != Vector2.INF, "path": s.path_to(e.p, to) if by != Vector2.INF else [], "t": 0.0, "on": true})

func _wander_off(d: Dictionary, dt: float):
	if not bool(d.on):
		return
	d.t = float(d.t) + dt
	var to: Vector2 = d.path[0] if not (d.path as Array).is_empty() else d.to
	var q: Vector2 = s.move(d.p, (to - d.p).limit_length((74.0 if d.by else 150.0) * dt), 5.0)
	d.walk = float(d.walk) + q.distance_to(d.p)
	if q.distance_to(d.p) < 20.0 * dt:
		d.stuck = float(d.get("stuck", 0.0)) + dt
	d.face = s.turn(float(d.face), (to - d.p).angle(), dt)
	d.p = q
	if q.distance_to(to) < 8.0 and not (d.path as Array).is_empty():
		d.path.remove_at(0)
	if q.distance_to(d.to) < 10.0 or float(d.t) > 16.0 or float(d.get("stuck", 0.0)) > 1.0:
		d.on = false

# ------------------------------------------------------------------ drawing

## An enemy at whatever they are up to. False: they are only standing or walking.
func draw(v, e: Dictionary, tn: Color, z: float) -> bool:
	if e.has("dog"):
		var d: Dictionary = e.dog
		var ps := ""
		if bool(e.moving):
			ps = "_w%d" % posmod(int(float(e.walk) / STRIDE), 4)
		elif str(e.state) == "patrol" and float(d.nose) <= 0.0:
			ps = "_z" if float(d.still) > 40.0 else "_l" if float(d.still) > 9.0 else "_s" if float(d.still) > 1.2 else ""
		_put_dog(v, ps, e.p, float(e.face), tn, z)
		return true
	var what := doing(e)
	if what == "" or str(e.state) != "patrol" and float(e.life.up) <= 0.2:
		return false
	var crew := FoeLook.crew_of(str(e.get("model", s.foe.model)))
	var nm := "vx_off_%s%s_%s" % [crew, "_b" if FoeLook.look_of(e, crew) == "b" else "", _pose(e, what)]
	if not v.has_sprite(nm):
		return false
	v.put(nm, e.p, float(e.face), Acts.size_of(e) * (1.0 + 0.012 * sin(s.t * 1.6 + float(e.life.ph)) if what == "sleep" else 1.0), tn, z + float(e.life.seat.z), e.p.y + (1.0 if what == "sleep" else 0.1))
	return true

func _pose(e: Dictionary, what: String) -> String:
	if str(e.state) != "patrol":
		return "sit"                 # half up
	var tt: float = s.t + float(e.life.ph)
	var beat := int(tt * 1.7) + int(e.n)
	match what:
		"cards":
			return "cards%d" % (1 if fmod(tt, 4.3) < 0.8 else 0)
		"eat":
			return "eat%d" % (1 if fmod(tt, 3.1) < 0.9 else 0) if fmod(tt, 24.0) < 17.0 else "warm"
		"work":
			return "work%d" % (int(tt * 2.6) % 2)
		"talk":                      # turn and turn about
			if posmod(int(s.t / 2.6) + int(e.life.seat.get("nr", int(e.n))), 2) == 0:
				return "point" if beat % 5 == 0 else "talk%d" % (beat % 2)
			return "fold"
	return what

func _put_dog(v, ps: String, p: Vector2, face: float, tn: Color, z: float):
	v.put("vx_own_mast" + ps + "@brindle.studs.black", p, face, DOG.k, tn, z, p.y)

func draw_loose(v):
	for d in loose:
		if s.visible_at(d.p, 30.0) and (bool(d.on) or bool(d.by)):
			_put_dog(v, "_w%d" % posmod(int(float(d.walk) / STRIDE), 4) if bool(d.on) else "_l", d.p, float(d.face), Color(0, 0, 0, 1), s.ground_lift(d.p))
