extends "res://src/planets/field_life.gd"
## The people in the two camps at a fallen ship (crashed_ship.gd), who came to work
## and not to shoot. In each: a cook at the fire, a medic with somebody hurt on a
## cot, and one who carries what has been cut off the hull back to camp.
##
##   talk to them   while their crew has nothing against you: the cook has the
##                  others take you for one of theirs (they are slower to turn on
##                  you), the medic patches you up, the hurt one says what is in
##                  the dark, the carrier holds off the next cut
##   a fight        with their own crew they run, hide or beg; once
##                  you tell those to go they are off
##   the winners    with the other crew down, they sit down to eat, and see less
##
## The two crews themselves, and what they make of you, are crashed_ship.gd's.

const CAMP := {"pirates": {"cook": "barkeep", "hurt": "jacket", "haul": "flannel", "who": "the pirates'"}, "clan": {"cook": "chef", "hurt": "dockhand", "haul": "overalls", "who": "the Clan's"}}
const EASE := 0.45               # how fast they turn on you, once the cook has had a word
const HEAL := 0.5
const EXTRA_CUT := 60.0
const NOBODY := "Go, go. I only %s here."

var job                          # crashed_ship.gd
var won := ""                    # the crew that has the wreck to itself

func _begin():
	kind = "fallen"
	watch = "idle"
	job = s.street.job
	nav = s.street.nav
	if not s.map.has("reached"):
		s.map.reached = Gen.reach(s.map, Gen.tile_of(s.map.spawn))
	for k in CAMP:
		_camp(k, job.f[k])

func _camp(k: String, c: Vector2):
	c0 = c
	var w: Dictionary = CAMP[k]
	var p := _room(c + Vector2(8, 58), Vector2(46, 38), 190.0)
	if p != Vector2.INF:
		s.street.block(Rect2(p - Vector2(11, 9), Vector2(22, 18)), true)
		_put("vx_cl_fire", p)
		s.terrain.lamps.append([p, 20.0, 210.0, Color(1.0, 0.42, 0.12), 1.6])
		_round(p)
		if not nooks.is_empty() and nooks[-1].p == p:
			nooks[-1].camp = k
		_man(k, "cook", str(w.cook), p + Vector2(0, 27), {"rock": p, "does": "stir", "face": -PI * 0.5})
	p = _room(c + Vector2(90, 40), Vector2(34, 24), 210.0)
	if p != Vector2.INF:
		nooks.append({"k": "sick", "p": p, "half": Vector2(34, 24), "seats": []})
		_put("vx_cl_cot", p, 0.0, Vector2.ZERO, -2.0)
		_man(k, "hurt", str(w.hurt), p, {"lies": true, "face": 0.0})
		_man(k, "medic", "medic", p + Vector2(2, -19), {"rock": p, "does": "mix", "kneels": true, "face": PI * 0.5})
	p = _room(c + Vector2(-60, 20), Vector2(17, 17), 200.0)
	var hull: Vector2 = Vector2(clampf(c.x, (job.f.front as Rect2).position.x + 60.0, (job.f.front as Rect2).end.x - 60.0), (job.f.front as Rect2).end.y + 46.0)
	var q := _room(hull, Vector2(17, 17), 260.0)
	if p != Vector2.INF and q != Vector2.INF:
		for o in [p, q]:
			_put("vx_int_clut_sacks", o + Vector2(0, -16))
			nooks.append({"k": "pile", "p": o, "half": Vector2(17, 18), "seats": []})
		_man(k, "haul", str(w.haul), p, {"job": "haul", "ends": [p, q], "at": p})

func _man(k: String, part: String, folk: String, p: Vector2, more: Dictionary):
	var n := workers.size()
	var sd := int(s.contract.get("seed", 7))
	var a := {"p": p, "at": p, "walk": 0.0, "moving": false, "arms": "", "folk": Folk.make(folk, sd % 7919 + n * 53), "face": 0.0, "camp": k, "part": part, "job": part,
		"temper": TEMPER[(n + sd) % TEMPER.size()], "mood": "", "t": rng.randf() * 4.0, "leg": 0}
	a.merge(more, true)
	if _reached(p):
		workers.append(a)

# ------------------------------------------------------------------- people

func _toil(a: Dictionary, dt: float):
	if str(a.job) == "haul":
		super(a, dt)
		return
	a.t = float(a.t) + dt
	if a.has("lies"):
		return
	if (a.p as Vector2).distance_to(a.at) > 10.0:
		a.kneel = false
		a.arms = ""
		s.walk_path(a, a.at, 44.0, dt)
		return
	face_to(a, a.rock, dt)
	a.arms = "%s%d" % [str(a.does), int(float(a.t) * 1.6) % 2] if fmod(float(a.t), 14.0) < 10.0 else "hips" if str(a.part) == "cook" else "slate0"

## It is only their business when it is you their crew is after.
func _worker(a: Dictionary, war: bool, dt: float):
	if a.has("lies"):
		return
	super(a, war and bool(job.mad[a.camp]), dt)

## Not to your ship: home, the way they came.
func _flee(a: Dictionary, dt: float):
	a.kneel = false
	a.arms = ""
	a.gone_t = float(a.get("gone_t", 0.0)) + dt
	var out: Vector2 = Vector2(24.0 if str(a.camp) == "pirates" else float(Gen.W) * Gen.T - 24.0, (a.at as Vector2).y)
	if float(a.gone_t) > 14.0 and (a.p as Vector2).distance_to(s.player.p) > 420.0:
		a.gone = true
		lost += 1
	elif (a.p as Vector2).distance_to(s.player.p) < 520.0:
		s.walk_path(a, s.clear_spot((a.p as Vector2).lerp(out, 0.4)), 104.0, dt)

func open_to(a: Dictionary) -> bool:
	return not a.has("gone") and not (a.has("asked") and str(a.mood) == "") and str(a.mood) != "run" and not (a.has("lies") and bool(job.mad[a.camp]))

func ask(a: Dictionary):
	a.asked = true
	asked += 1
	if bool(job.mad[a.camp]):
		a.kneel = false
		a.mood = "run"
		_says_as(a, NOBODY % {"cook": "cook", "medic": "patch them up", "haul": "carry"}.get(a.part, "work"))
		return
	match str(a.part):
		"cook":
			job.ease[a.camp] = EASE
			job.noticed[a.camp] = 0.0
			_says_as(a, "New, are you? Sit, eat. I'll tell the others you're one of ours. Don't point that thing at anybody and they'll never look twice.")
			g.notify("%s take you for one of their own, for longer" % str(job.CREW_NAME[a.camp]), GOOD)
		"medic":
			s.player.hp = minf(g.personal.max_hp(), float(s.player.hp) + g.personal.max_hp() * HEAL)
			_says_as(a, "Hold still. I don't ask whose side anybody is on. There. Try not to bring me any more.")
			g.audio.play("discover", Vector2.ZERO, -6.0)
		"hurt":
			_says_as(a, {"recorder": "I got as far as the back wall. The recorder is bolted there. Something in the dark got my leg before I had a spanner on it.", "survivors": "There's knocking, right at the back. I'd have gone on, but something in there has teeth.",
				"reactor": "Three valves, all in the purple air. Count your breaths. I didn't."}.get(str(job.sv), "The good parts? Two of them are in the dark half. So is what did this to me."))
		"haul":
			job.cut_t = float(job.cut_t) + EXTRA_CUT
			_says_as(a, "A hand with this? No? Then I'm having a rest. They can cut the next one when I'm back." if str(job.sv) == "salvage" else "Mind the furrow. You can walk the length of it and nobody up here sees your head.")

func _says_as(a: Dictionary, line: String):
	var who: String = {"cook": "cook", "medic": "medic", "hurt": "wounded", "haul": "carrier"}[a.part]
	g.comms.say((str(CAMP[a.camp].who) + " " + who).left(1).to_upper() + (str(CAMP[a.camp].who) + " " + who).substr(1), str(s.site.name), line, TEAL, false, true)

# ---------------------------------------------------------------- each frame

func step(dt: float):
	if dt <= 0.0 or s.dead:
		return
	say_t -= dt
	if say_t <= 0.0:
		say_t = rng.randf_range(SAY_GAP[0], SAY_GAP[1])
		_chat()
	startled(s.fauna.beasts, dt)
	var war := fighting()
	for a in workers:
		_worker(a, war, dt)
	if won == "":
		_over()
	if not called and str(job.sv) == "survivors" and not job.freed and s.player.p.distance_to(job.f.cabin) < CALL_R * 1.4:
		called = true
		g.notify("Three knocks, and a voice: \"In here! We're under the bunks!\"", TEAL)

func fighting() -> bool:
	return s.enemies.any(func(e): return not e.dead and str(e.state) == "fight" and not e.get("surrendered", false) and not e.get("turned", false))

## One crew is left with the wreck: back to the fire, all but the captain.
func _over():
	for k in job.CREWS:
		var other: String = job.CREWS[1 - job.CREWS.find(k)]
		if job.standing(other) > 0 or job.standing(k) == 0 or bool(job.mad[k]) or job.side == k:
			continue
		won = k
		var free := free_seats("fire").filter(func(q): return nooks.any(func(n): return q in n.seats and str(n.get("camp", "")) == k))
		for e in job.crew[k]:
			if e.dead or e.get("surrendered", false) or e.get("chief", false) or free.is_empty() or not fits(e):
				continue
			e.state = "patrol"
			settle(e, free.pop_front(), false)
		return

## They are up again (crashed_ship.gd anger()).
func roused(k: String):
	for e in job.crew[k]:
		if str(e.state) == "patrol":
			e.state = "fight"

func near() -> bool:
	for a in workers:
		if open_to(a) and s.player.p.distance_to(a.p) < 34.0:
			s.near = {"kind": "life", "do": "worker", "ref": a, "at": a.p}
			s.prompt = "%s Talk to the %s" % [g.controls.prompt("interact"), {"cook": "cook", "medic": "medic", "hurt": "wounded one", "haul": "carrier"}[a.part]]
			return true
	return false

func draw_place(v):
	for a in workers:                    # those field_life.gd has no pose for
		a.erase("skip")
		if a.has("gone") or not s.visible_at(a.p, 40.0):
			continue
		var z: float = s.ground_lift(a.p)
		if a.has("lies"):
			v.put("vx_folk_%s_down" % str(a.folk.job), a.p, float(a.face), 1.0 + 0.01 * sin(s.t * 1.5), Folk.Wardrobe.cloth(int(a.folk.cloth)), z + 4.6, a.p.y + 1.0)
			a.skip = true
		elif a.has("kneels") and not a.moving and str(a.mood) == "":
			Folk.draw(v, a.folk, a.p, float(a.face), z, a.p.y + 0.1, 0.0, false, str(a.arms), "kneel")
			a.skip = true
	var all := workers
	workers = all.filter(func(a): return not a.has("skip"))
	super(v)
	workers = all
