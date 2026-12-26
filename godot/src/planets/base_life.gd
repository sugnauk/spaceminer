extends "res://src/onfoot/foe_life.gd"
## A day at a walled base (base_assault.gd): who is up, who is asleep, who does
## the work and what happens when the alarm goes. The generic half is
## onfoot/foe_life.gd.
##
##   hour      "night" (half of them asleep, a few by the fire), "dawn" (soup
##             and the change of watch) or "dusk" (cards, a quarrel, repairs);
##             a storm drives the off-duty ones indoors, and out again at the siren
##   workers   people pressed into digging and hauling. They never fight and
##             can't be hurt. When it starts they run, hide or beg. Talk to one:
##             the first goes and cuts the siren, the second the lights (or lends
##             a hand at the turret), the rest get out through the wall
##   siren     whoever notices you first runs for it. While it sounds everyone is
##             up, the posts are locked and their lamps turn red. Cut it first, stop
##             the runner, or sit it out (WAIL)
##   lights    at night the breaker puts the whole yard in the dark, until one of
##             them walks over to see about it
##   herd      grazes by the road; frightened, it turns the lookouts' heads
##   held      the prisoners, behind their bars until you cut them out

const Folk := preload("res://src/onfoot/folk.gd")
const Blasts := preload("res://src/art/blasts.gd")
const Big := preload("res://src/planets/big_gen.gd")
const Daylight := preload("res://src/planets/daylight.gd")
const POOLS := {"night": 4.0, "dawn": 0.7, "dusk": 0.6}      # how much the lamps show on the ground
const WAIL := 32.0
const RUN_R := 620.0             # they run for the siren from this far
const CRANK := 1.2
const CUT_T := 2.4
const FIX_T := 3.0
const SCARE := 340.0             # a fight this near is a worker's business
const EXTRA := 3                 # off duty, over and above the garrison
const HERD := 6
const LOOK_T := 5.0
const RED := Color(1.0, 0.18, 0.12)
const PLEAS := ["Don't shoot! I only dig!", "Please, I'm not one of them!", "They make us work here!"]
const TEMPER := ["run", "hide", "beg", "hide", "run"]

var j                            # base_assault.gd
var h                            # the hub (field_jobs.gd)
var f: Dictionary
var hour := "dusk"
var things: Array = []           # standing about: [model, p, face, scale, lift, order]
var fire := Vector2.INF
var siren := {}                  # {p, cut, wail, runner, crank}
var breaker := {}                # {p, off, fixer, fix}
var workers: Array = []
var asked := 0
var lost := 0                    # got out
var indoors := 0                 # sitting out a storm
var doused: Array = []
var look_p := Vector2.INF
var look_t := 0.0
var herd: Array = []
var was_war := false
var beep := 0.0

func _init(job, seed_: int):
	super(job.s, seed_)
	j = job
	h = j.h
	f = j.f
	var c: Dictionary = h.m
	hour = "night" if bool(c.get("night", false)) else "dawn" if bool(c.get("dawn", false)) else "dusk"
	_lay_out(bool(c.get("storm", false)))
	_people(bool(c.get("storm", false)))
	_workers()
	_herd()
	_pools()

# ------------------------------------------------------------------- places

## Open ground for something this big, as near the wanted spot as there is any.
func _room(want: Vector2, half: Vector2, far := 300.0) -> Vector2:
	for i in range(260):
		var p := want + Vector2.from_angle(i * 2.4) * far * sqrt(i / 260.0)
		if not Big.within(s.map, p, 0.86) or _taken(p, half) or _shaded(p, half):
			continue
		var fine := true
		for y in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			for x in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				var q := p + Vector2(x, y) * half
				if not s.floor_at(q) or s.blocked(q, 7.0) or s.ground_lift(q) != s.ground_lift(p):
					fine = false
		if fine:
			return p
	return Vector2.INF

## Behind a building, out of your sight, or right on its doorstep.
func _shaded(p: Vector2, half: Vector2) -> bool:
	var r := Rect2(p - half, half * 2.0)
	for q: Rect2 in s.solids:
		if q.size.x > 50.0 and r.intersects(Rect2(q.position - Vector2(4, 44), q.size + Vector2(8, 70))):
			return true
	return false

func _taken(p: Vector2, half: Vector2) -> bool:
	var r := Rect2(p - half, half * 2.0).grow(8.0)
	for q in f.work.values() + f.nests + [f.door, f.desk, f.drag, f.tanks + Vector2(0, 26), f.mine[-1]]:
		if r.grow(20.0).has_point(q):
			return true
	return nooks.any(func(n): return r.intersects(Rect2(n.p - n.half, n.half * 2.0)))

func _nook(k: String, want: Vector2, half: Vector2, seats: Array) -> Dictionary:
	var p := _room(want, half)
	if p == Vector2.INF:
		return {}
	var n := nook(k, p, seats)
	n.half = half
	return n

func _put(model: String, p: Vector2, face := 0.0, solid := Vector2.ZERO, order := 0.0, k := 1.0):
	things.append([model, p, face, k, 0.0, order])
	if solid != Vector2.ZERO:
		h.block(Rect2(p - solid * 0.5, solid), true, 30.0)

func _lay_out(storm: bool):
	var c: Vector2 = f.c
	# cots out in the air behind a windbreak
	var n := _nook("cots", c + Vector2(-60, -90), Vector2(62, 46), [[Vector2(-30, -8), 0.0, "sleep", 4.6], [Vector2(-28, 26), 0.0, "sleep", 4.6], [Vector2(28, 6), 0.0, "sleep", 4.6]])
	if not n.is_empty():
		for q in n.seats:
			_put("vx_cl_cot", q.p, 0.0, Vector2.ZERO, -2.0)
		_put("vx_cl_screen", n.p + Vector2(-4, -38), 0.0, Vector2(76, 6))
	# the fire, logs round it
	n = _nook("fire", c + Vector2(-186, 26), Vector2(48, 42), [[Vector2(-33, 2), 0.0, "eat"], [Vector2(33, 2), PI, "eat"], [Vector2(-12, -30), PI * 0.5, "warm"], [Vector2(13, -30), PI * 0.5, "eat"]])
	if not n.is_empty():
		fire = n.p
		_put("vx_cl_fire", fire, 0.0, Vector2(22, 18))
		_put("vx_cl_log", fire + Vector2(-33, 2), 0.0, Vector2.ZERO, -3.0)
		_put("vx_cl_log", fire + Vector2(33, 2), 0.0, Vector2.ZERO, -3.0)
		_put("vx_cl_log", fire + Vector2(0, -31), PI * 0.5, Vector2.ZERO, -3.0)
		if not s.look.has("fires"):
			s.look.fires = []
		s.look.fires.append(fire)
	# a table and four stools
	n = _nook("cards", c + Vector2(150, -70), Vector2(34, 30), [[Vector2(-20, 0), 0.0, "cards"], [Vector2(20, 0), PI, "cards"], [Vector2(0, -19), PI * 0.5, "cards"], [Vector2(0, 19), -PI * 0.5, "cards"]])
	if not n.is_empty():
		_put("vx_pt_table", n.p, 0.0, Vector2(18, 16))
		for q in n.seats:
			_put("vx_pt_stool", q.p, 0.0, Vector2.ZERO, -0.3)
		s.map.lamps.append(n.p + Vector2(0, 10))
	# somebody's cart that won't go, and a corner to quarrel in
	n = _nook("mend", c + Vector2(300, 20), Vector2(44, 28), [[Vector2(-32, 6), 0.0, "work"]])
	if not n.is_empty():
		_put("vx_fo_cart", n.p + Vector2(4, 0), 0.0, Vector2(36, 18))
		_put("vx_pt_tools", n.p + Vector2(-32, 20))
	n = _nook("talk", (f.gate as Vector2) + Vector2(-20, -170), Vector2(26, 14), [[Vector2(-13, 0), 0.0, "talk"], [Vector2(13, 0), PI, "talk"]])
	for i in range(n.get("seats", []).size()):
		n.seats[i].nr = i
	# the dog's corner, the siren and the breaker
	var p := _room(c + Vector2(-262, 78), Vector2(34, 22))
	if p != Vector2.INF:
		_put("vx_cl_kennel", p, 0.0, Vector2(28, 24))
		_put("vx_cl_bowl", p + Vector2(27, 13))
		nooks.append({"k": "kennel", "p": p, "half": Vector2(34, 22), "seats": []})
	p = _room((f.door as Vector2) + Vector2(-150, 70), Vector2(14, 12))
	if p != Vector2.INF:
		siren = {"p": p, "cut": false, "wail": 0.0, "runner": null, "crank": 0.0}
		h.block(Rect2(p - Vector2(6, 5), Vector2(12, 10)), true, 30.0)
		nooks.append({"k": "siren", "p": p, "half": Vector2(14, 12), "seats": []})
	p = _room(c + Vector2(40, 120), Vector2(14, 14))
	if p != Vector2.INF:
		breaker = {"p": p, "off": false, "fixer": null, "fix": 0.0}
		h.block(Rect2(p - Vector2(5, 9), Vector2(10, 18)), true, 30.0)
		nooks.append({"k": "breaker", "p": p, "half": Vector2(14, 14), "seats": []})
	if storm:                       # nobody sleeps, eats or plays out in this
		nooks = nooks.filter(func(o): return not str(o.k) in ["cots", "cards"])

## The garrison is already at its posts; some of it has something better to do.
const PLAN := {"night": [["cots", 3], ["fire", 2], ["cards", 2]], "dawn": [["cots", 1], ["fire", 4], ["mend", 1], ["talk", 2]], "dusk": [["cards", 3], ["fire", 2], ["talk", 2], ["mend", 1]]}

func _people(storm: bool):
	var plan: Array = [["fire", 2], ["mend", 1]] if storm else PLAN[hour]
	var seats: Array = []
	for i in range(4):               # one at each place before the second
		for q in plan:
			var free := free_seats(str(q[0]))
			if i < int(q[1]) and i < free.size():
				seats.append(free[i])
	var posted: Array = s.enemies.filter(func(e): return int(e.room) in [0, 1, 2, 3] and str(e.role) != "turret")
	posted.sort_custom(func(a, b): return [0, 2, 1, 3].find(int(a.room)) < [0, 2, 1, 3].find(int(b.room)))
	var guards: Array = posted.filter(func(e): return fits(e))
	var extra := EXTRA if str(h.m.foe) in CREWS else 0
	if storm:
		indoors = extra
		extra = 0
	for i in range(seats.size()):
		var e = null
		if i % 2 == 0 and extra > 0:
			extra -= 1
			e = s.spawn_enemy(seats[i].p, 0, "")
			if not fits(e):
				e.dead = true
				s.enemies.erase(e)
				continue
		elif guards.size() > 3:           # the gate and somebody at each post stay
			e = guards.pop_front()
		if e != null:
			settle(e, seats[i])
	var by: Array = nooks.filter(func(n): return str(n.k) == "kennel")
	var of: Array = posted.filter(func(e): return not e.has("life") and int(e.room) != 3 and str(e.role) != "sniper")
	if by.is_empty():
		return
	if not of.is_empty():
		hound(of[0].p + Vector2(18, 8), of[0])
	if s.tier_n() >= 3 or of.is_empty():
		hound(by[0].p + Vector2(34, 0), null, by[0].p + Vector2(34, 0))

func _workers():
	var jobs := [["dig", f.mine[-1] + Vector2(-26, -6)], ["dig", f.mine[-1] + Vector2(18, -20)], ["haul", f.tanks + Vector2(-50, 22)], ["mend", f.guns + Vector2(-78, 44)]]
	if hour == "night":
		jobs.remove_at(1)
	for i in range(jobs.size()):
		var p: Vector2 = s.clear_spot(jobs[i][1])
		var a: Dictionary = h.person(p, Folk.make(["overalls", "dockhand", "overalls", "flannel"][i], int(h.m.seed) % 7919 + i * 53), {"job": jobs[i][0], "at": p, "temper": TEMPER[(i + int(h.m.seed)) % TEMPER.size()], "mood": "", "t": rng.randf() * 4.0, "leg": 0, "aloof": true})
		if str(a.job) == "haul":
			a.ends = [p, s.clear_spot(f.c + Vector2(206, -128))]
		workers.append(a)

func _herd():
	var kinds: Array = s.fauna.land.get("herds", []).map(func(q): return str(q[0]).trim_suffix("_v2")).filter(func(k): return k in ["antler", "loper", "woolback", "tapir"])
	if kinds.is_empty():
		return
	var at: Vector2 = h.nav.spot(Rect2(f.gate + Vector2(-330, 250), Vector2(300, 160)), rng, false)
	if at == Vector2.INF:
		return
	var n0: int = s.fauna.beasts.size()
	for i in range(HERD):
		s.fauna._add(str(kinds[0]), "", at, 60.0)
	for i in range(n0, s.fauna.beasts.size()):
		if s.fauna.hunt != null:
			s.fauna.hunt.arm(s.fauna.beasts[i])
		herd.append(s.fauna.beasts[i])

# ---------------------------------------------------------------- each frame

func step(dt: float):
	super(dt)
	if dt <= 0.0:
		return
	var war: bool = j.fighting()
	if war and not was_war:
		on = false
	was_war = war
	_siren(war, dt)
	_breaker(dt)
	_startled(dt)
	for a in workers:
		_worker(a, war, dt)

func first(e: Dictionary, dt: float) -> bool:
	if super(e, dt):
		return true
	if not siren.is_empty() and siren.runner != null and is_same(e, siren.runner) and str(e.state) == "fight" and float(e.get("stagger", 0.0)) <= 0.0:
		return _run_for_it(e, dt)
	return false

func idle(e: Dictionary, sp: float, dt: float) -> bool:
	if not breaker.is_empty() and breaker.fixer != null and is_same(e, breaker.fixer):
		return _see_about_it(e, sp, dt)
	if look_t > 0.0 and not e.has("life") and e.p.distance_to(look_p) < 420.0:
		e.moving = false             # what frightened them?
		e.face = s.turn(float(e.face), (look_p - e.p).angle(), dt, 5.0)
		return true
	return super(e, sp, dt)

## Something bolting past makes them look that way.
func _startled(dt: float):
	look_t = maxf(0.0, look_t - dt)
	for a in herd:
		if float(a.run) > 0.0 and look_t <= 0.0 and s.enemies.any(func(e): return not e.dead and str(e.state) == "patrol" and e.p.distance_to(a.p) < 330.0):
			look_p = a.p
			look_t = LOOK_T
			return

# ------------------------------------------------------------------- siren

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
	if siren.runner == null and war and not siren.has("done") and str(j.stage) == "in":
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

func wail():
	siren.wail = WAIL
	siren.done = true
	beep = 0.0
	on = false
	g.notify("The siren! They're all up, and the posts have locked down", Color("#ff6b4a"))
	var most: int = j._room(9)               # who comes for you; the rest go back to their posts
	var up: Array = s.enemies.filter(func(e): return not e.dead and str(e.state) == "patrol" and str(e.role) != "turret" and j.inside(e.p))
	up.sort_custom(func(a, b): return a.p.distance_to(s.player.p) < b.p.distance_to(s.player.p))
	for e in up:
		if most > 0:
			most -= 1
			e.state = "fight"
		elif e.has("life"):
			leave(e)
	for i in range(indoors):
		h.attacker(f.c + Vector2(-206 + 34 * i, -92), s.player.p, "")
	indoors = 0

func _cut():
	siren.cut = true
	siren.wail = 0.0
	siren.runner = null
	s.sparks.append({"p": siren.p, "t": 0.5, "col": Color(1.0, 0.85, 0.5)})
	g.audio.play("break", Vector2.ZERO, -6.0)
	g.notify("The siren is cut", h.GOOD)

func locked() -> bool:
	return wailing()

# ------------------------------------------------------------------- lights

func can_douse() -> bool:
	return hour == "night" and not breaker.is_empty() and not bool(breaker.off)

func douse(off: bool):
	if breaker.is_empty() or bool(breaker.off) == off:
		return
	breaker.off = off
	breaker.fix = 0.0
	if off:                          # what the guards see you by, and what shows on the ground
		doused = s.terrain.lamps.filter(func(l): return j.inside(l[0]) and l[0] != fire)
		s.terrain.lamps = s.terrain.lamps.filter(func(l): return not l in doused)
	else:
		s.terrain.lamps.append_array(doused)
		doused = []
	_pools()
	g.audio.play("clamp", Vector2.ZERO, -3.0)
	g.notify("Every lamp inside the wall is out" if off else "They have the lights back on", h.GOOD if off else h.WARN)

## The pools their lamps and the fire throw on the ground (daylight.gd).
func _pools():
	var img := Image.create(Daylight.Gen.W, Daylight.Gen.H, false, Image.FORMAT_RGB8)
	for l in s.map.lamps:
		if breaker.is_empty() or not bool(breaker.off) or not j.inside(l):
			Daylight._pour(s, img, l, 150.0, s.look.lamp)
	if fire != Vector2.INF and rain() < 0.6:
		Daylight._pour(s, img, fire, 190.0, Color(1.0, 0.55, 0.24))
	var m: ShaderMaterial = s.terrain.liquid
	m.set_shader_parameter("tone", Vector3(0.995, 0.995, 0.995))      # (the pools need one)
	m.set_shader_parameter("pools", ImageTexture.create_from_image(img))
	m.set_shader_parameter("pools_size", Vector2(Daylight.Gen.W, Daylight.Gen.H) * Daylight.T)
	m.set_shader_parameter("pools_k", float(POOLS[hour]))
	if hour == "night":              # enough of it reaches people to tell who they are
		s.vox.material.set_shader_parameter("amb_col", (s.look.amb_col as Color) * 1.9)
		s.vox.material.set_shader_parameter("fill_col", (s.look.fill_col as Color) * 1.5)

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
			if not e.dead and str(e.state) == "patrol" and str(e.role) == "" and not e.has("dog") and doing(e) != "sleep" and j.inside(e.p) and e.p.distance_to(breaker.p) < best:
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
			if not h.walk(a, a.hole, 96.0, dt):
				return
			a.kneel = true
			a.moving = false
			h.face_to(a, s.player.p, dt)
			_calm(a, war, dt)
		"beg":
			a.kneel = true
			h.face_to(a, s.player.p, dt)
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
	h.g.notify("One of the workers: \"%s\"" % PLEAS[workers.find(a) % PLEAS.size()], h.TEAL)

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

## Out by the hole in the wall, and away down the cliff.
func _flee(a: Dictionary, dt: float):
	a.kneel = false
	a.arms = ""
	if h.walk(a, f.cliff[0], 104.0, dt) or not s.visible_at(a.p, 60.0) and not j.inside(a.p):
		a.gone = true
		lost += 1
		h.drop(a)

func _toil(a: Dictionary, dt: float):
	a.t = float(a.t) + dt
	match str(a.job):
		"haul":
			var to: Vector2 = a.ends[int(a.leg)]
			a.arms = "carry" if int(a.leg) == 1 else ""
			if h.walk(a, to, 44.0, dt):
				a.arms = "reach%d" % (int(a.t * 1.4) % 2)
				if float(a.t) > 4.0:
					a.t = 0.0
					a.leg = 1 - int(a.leg)
			elif float(a.t) > 3.0:
				a.t = 0.0
			return
		"dig":
			h.face_to(a, f.dig[1] if workers.find(a) == 0 else f.mine[-1], dt)
			a.arms = "dig%d" % (int(a.t * 1.5) % 2) if fmod(a.t, 17.0) < 13.0 else "rub%d" % (int(a.t * 2.0) % 2)
		"mend":
			h.face_to(a, f.guns, dt)
			a.arms = "hammer%d" % (int(a.t * 2.2) % 2) if fmod(a.t, 11.0) < 8.0 else "fold"

func ask(a: Dictionary):
	a.kneel = false
	a.arms = ""
	a.case = false
	asked += 1
	var who := "A worker"
	if asked == 1 and not siren.is_empty() and not bool(siren.cut):
		a.mood = "siren"
		h.say(who, str(s.site.name), "You're not with them? Then listen. They crank a siren when there's trouble, and everything locks. I wired it. Give me a minute.")
	elif can_douse() and not workers.any(func(o): return str(o.mood) == "lights"):
		a.mood = "lights"
		h.say(who, str(s.site.name), "I can put the lights out. They'll send someone to look, so be quick.")
	elif not bool(j._work("drag").done) and not workers.any(func(o): return str(o.mood) == "gun"):
		a.mood = "gun"
		h.say(who, str(s.site.name), "There's a dead turret across the door to the guns. I'll shift it. Nobody looks twice at us.")
	else:
		a.mood = "run"
		h.say(who, str(s.site.name), "There's a hole in the west wall. Thank you. Don't let them follow us.")

func _help(a: Dictionary, dt: float):
	var to: Vector2 = {"siren": siren.get("p", a.p) + Vector2(0, 15), "lights": breaker.get("p", a.p) + Vector2(16, 0), "gun": (f.drag as Vector2) + Vector2(0, 26)}[str(a.mood)]
	if not h.walk(a, to, 70.0, dt) and (a.p as Vector2).distance_to(to) > 10.0:
		a.t = 0.0
		return
	a.moving = false
	h.face_to(a, to + (Vector2(-16, 0) if str(a.mood) == "lights" else Vector2(0, -16)), dt)
	a.t = float(a.t) + dt
	a.arms = "reach%d" % (int(a.t * 2.4) % 2)
	match str(a.mood):
		"siren":
			if float(a.t) > 2.5:
				if not bool(siren.cut):
					_cut()
				a.mood = "run"
		"lights":
			if float(a.t) > 2.0:
				douse(true)
				a.mood = "run"
		"gun":
			var w: Dictionary = j._work("drag")
			if not bool(w.done):
				h.work_on(w, dt / 9.0)
			if bool(w.done):
				a.mood = "run"

# --------------------------------------------------------- near, use, words

func near() -> Dictionary:
	var me: Vector2 = h.me()
	var k: String = h.key()
	if not siren.is_empty() and not bool(siren.cut) and me.distance_to(siren.p) < 32.0:
		return {"do": "siren", "at": siren.p, "text": "%s Cut the siren's wire" % k}
	if can_douse() and me.distance_to(breaker.p) < 32.0:
		return {"do": "lights", "at": breaker.p, "text": "%s Pull the breaker: every lamp in the yard" % k}
	for a in workers:
		if not a.has("gone") and str(a.mood) in ["", "hide", "beg"] and me.distance_to(a.p) < 34.0:
			return {"do": "worker", "at": a.p, "ref": a, "text": "%s Speak to the worker" % k}
	return {}

func use(what: String, ref) -> bool:
	match what:
		"siren":
			h.hold("siren", siren.p, CUT_T, "Cutting the wire", _cut, 46.0, "cut")
		"lights":
			douse(true)
		"worker":
			ask(ref)
		_:
			return false
	return true

func hud() -> Array:
	var out: Array = []
	if wailing():
		out.append(["The siren is sounding, the posts are locked: %d s, or cut it" % ceili(float(siren.wail)), h.BAD])
	elif not siren.is_empty() and siren.runner != null:
		out.append(["One of them is running for the siren", h.WARN])
	if not breaker.is_empty() and bool(breaker.off):
		out.append(["Their lights are out" + (", someone is coming to see" if breaker.fixer != null else ""), h.GOOD])
	return out

func over_hud():
	if not siren.is_empty() and not bool(siren.cut) and s.visible_at(siren.p, 40.0) and h.me().distance_to(siren.p) > 40.0:
		h.label(siren.p, "Siren", h.BAD if wailing() else h.WARN, 66.0)
	if can_douse() and s.visible_at(breaker.p, 40.0) and h.me().distance_to(breaker.p) > 40.0:
		h.label(breaker.p, "Lights", h.TEAL, 46.0)

# ------------------------------------------------------------------ drawing

## The siren's red sweeping the ground.
func fx():
	if not wailing():
		return
	var k := 0.5 + 0.5 * sin(s.t * 5.0)
	for q in [siren.p, f.work.shield, f.work.guns, f.work.radio]:
		if s.visible_at(q, 130.0):
			var c: Vector2 = q - Vector2(0, s.ground_lift(q) * s.vox.view_tan)
			for i in range(8):
				s.fx_node.draw_circle(c, 16.0 + 14.0 * i, Color(RED, 0.045 * k))

func draw_place(v):
	var t: float = s.t
	for q in things:
		if s.visible_at(q[1], 60.0):
			v.put(q[0], q[1], q[2], q[3], Color(0, 0, 0, 1), s.ground_lift(q[1]) + float(q[4]), (q[1] as Vector2).y + float(q[5]))
	if fire != Vector2.INF and s.visible_at(fire, 160.0) and rain() < 0.6:
		var z: float = s.ground_lift(fire)
		Blasts.flame(v, fire, t, 0.34, 0.0, z + 2.0, fire.y + 0.3)
		h.lamp(v, fire + Vector2(0, 6), 22.0, 130.0, Color(1.0, 0.56, 0.24), 1.3 + 0.18 * sin(t * 11.0) + 0.1 * sin(t * 23.0))
	if not siren.is_empty() and s.visible_at(siren.p, 60.0):
		v.put("vx_cl_siren", siren.p, 0.4, 1.0, Color(0, 0, 0, 1), s.ground_lift(siren.p), siren.p.y)
		if wailing():
			h.lamp(v, siren.p, 52.0, 190.0, RED, 1.9 * maxf(0.0, sin(t * 5.0)))
	if wailing():                    # the same red over the doors of the three posts
		for k in ["shield", "guns", "radio", "command"]:
			if s.visible_at(f[k], 90.0):
				h.lamp(v, (f[k] as Vector2) + Vector2(0, 46), 34.0, 120.0, RED, 1.5 * maxf(0.0, sin(t * 5.0 + 0.5)))
	if not breaker.is_empty() and s.visible_at(breaker.p, 40.0):
		v.put("vx_cl_breaker" + ("_off" if bool(breaker.off) else ""), breaker.p, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(breaker.p), breaker.p.y)
	draw_loose(v)
	if str(h.m.get("sv", "")) == "prisoners" and j.mates.is_empty() and s.visible_at(f.cells, 90.0):
		_held(v)

## Three of them, each behind bars of their own. They come up to them for you.
func _held(v):
	var z: float = s.ground_lift(f.cells)
	var d: float = (f.work.cells as Vector2).distance_to(s.player.p)
	for i in range(3):
		var p: Vector2 = (f.cells as Vector2) + Vector2(-28.5 + 28.5 * i, 14.0 if d < 210.0 else 6.0)
		var who := Folk.make(["overalls", "jacket", "dockhand"][i], int(h.m.seed) % 9000 + i * 31)
		var low: bool = wailing() or d > 210.0 and i == 1
		var arms: String = "reach%d" % (int(s.t * 1.3 + i) % 2) if d < 130.0 and i != 1 else ""
		Folk.draw(v, who, p, PI * 0.5, z, f.cells.y + 17.1 + i * 0.01, 0.0, false, arms if not low else "", "kneel" if low else "", Folk.toward(p, PI * 0.5, s.player.p) if d < 260.0 else 0.0)
	h.lamp(v, f.cells + Vector2(0, 34), 26.0, 90.0, Color(1.0, 0.76, 0.5), 0.8)
	v.put("vx_fo_bars", f.cells, 0.0, 1.0, Color(0, 0, 0, 1), z, f.cells.y + 17.3)
