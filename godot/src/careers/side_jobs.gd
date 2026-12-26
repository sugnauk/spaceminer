extends RefCounted
## Seven kinds of space job. The first four came with the side stories (content_story.py
## "deputy", "black_flag", "headhunter", "clean_skies") and also post on the
## mission board. Reached as g.sjobs. jobs.gd hands every call for these kinds
## over (mine()), so they track, abandon, pay and save like any board job.
##
##   patrol   ride along with the police: fly up to each suspect ship and hold
##            beside it while your scanner reads its hold. Honest ones fly on;
##            a smuggler bolts, with guns. Stop at least one before it jumps.
##   plunder  crew wanted: with two pirate ships, cripple enough freighters of
##            a guarded convoy before they reach their jump point. Freighters
##            can't be blown up, and each hulk keeps its load to board or crack.
##   repair   hold beside each dead satellite while your drone mends it. It
##            stops while scavengers are close. A mended one stays lit for good.
##   satheft  strip working satellites. The patrol circles them and comes for
##            you once it sees you; a low signature gets you closer.
##
##   rivallab burn another crew's drug lab for Slake's Kitchens (galaxy/dens.gd):
##            rigs that don't shoot, and the hired guns that circle them.
##   prize    cripple one named ship for the Shears of Splitrock before it jumps,
##            then keep its friends off their tug until the hook holds.
##   (a lift with o.pound: a ship customs has impounded, the Shears' last job on
##            crew_work.gd's ladder. More guards, more pay)
##   lift     steal a ship from a company mooring: cut its four clamps under a
##            patrol's nose, then the same with the tug. Both end in _tow()
##            (careers/chop.gd flies the tug).
##
## Job fields: spots [{p, k (model), t, st (state), ship, ...}], made on
## arrival (setup()); got, need. Their ships carry sjob = the job's id.
## State: S.sjobs = {lit: {planet: [[x, y, kind]]}}.

var g
var store_key := "sjobs"

const Loads := preload("res://src/careers/ship_loads.gd")
const KINDS := ["patrol", "plunder", "repair", "satheft", "rivallab", "prize", "lift"]
const NAMES := {"patrol": "Ride along", "plunder": "Crew wanted", "repair": "Satellite repair", "satheft": "Satellite theft", "rivallab": "Rival lab", "prize": "Whole ship", "lift": "Dock theft"}
const MINUTES := {"patrol": 6.0, "plunder": 6.5, "repair": 5.5, "satheft": 6.0, "rivallab": 6.5, "prize": 7.0, "lift": 7.0}
const STOPS := [3, 3, 4, 4, 5]        # suspects on a patrol, by tier
const FREIGHT := [3, 4, 5, 5, 6]      # freighters in a raided convoy
const TAKE := [1, 2, 3, 3, 4]         # ... and how many you must stop
const SATS := [1, 2, 3, 3, 4]         # satellites to mend or strip
const LABS := [2, 3, 3, 4, 5]          # rigs in a rival lab
## By tier: the class a prize fights as, and the sizes of hull it and a moored
## ship can be. Which hull is casting.gd's pick.
const PRIZE := ["corvette", "corvette", "frigate", "destroyer", "cruiser"]
const PRIZE_SIZE := [["M"], ["M"], ["L"], ["L"], ["XL", "X"]]
const PARKED_SIZE := [["S", "M"], ["S", "M"], ["M"], ["M", "L"], ["L"]]
const HULL_NAMES := ["Second Dividend", "Quiet Profit", "Amber Clause", "Patient Creditor", "Marguerite", "Long Weekend", "Sworn Testimony", "Third Mortgage", "Kind Regards", "Fair Copy"]
const TOW_T := [12.0, 14.0, 16.0, 18.0, 20.0]     # s the tug's hook needs, by tier
const CLAMPS := [Vector2(-96, -50), Vector2(96, -50), Vector2(96, 50), Vector2(-96, 50)]
const CLAMP_R := 60.0
const CLAMP_T := 3.5
const DOCK_K := 1.5                   # the mooring model's scale
const POUND_GUARDS := 2
const POUND_PAY := 1.7
const POUND_ROW := 330.0              # between the moorings of the pound
const SCAN_R := 230.0
const SCAN_T := 3.5
const SCAN_V := 190.0                 # slower than this beside a suspect
const LEAVE_T := 14.0                 # s an honest ship takes to fly off
const RUN_T := 50.0                   # s before a smuggler jumps out
const WORK_R := 95.0
const WORK_V := 70.0
const FIX_T := 11.0
const STRIP_T := 8.0
const JAM_R := 330.0                  # a raider this close stops the repair
const SPOT_R := 250.0                 # a patrol sees you this close (times your signature)
const ROUND_R := 330.0                # how wide the patrol circles
const START_R := 1500.0               # the convoy gets going when you are this close
const LANE := 5200.0
const LIT_MAX := 5
const SAT_KINDS := ["comms", "eye", "weather"]
const SUSPECT := ["S", "M", "M", "L"]     # sizes of the ships a patrol stops
const LAB := "vx_den_lab"
const FREIGHTER := "vx_concord_hauler"
const HARD := Color("#ff6a5a")
const GOOD := Color("#8fe07a")
const COL := Color("#7fd3ff")

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"lit": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func mine(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in KINDS

# ------------------------------------------------------------------ posting

## Do the pirates of Gallows Rock have work for you?
func rock_hires() -> bool:
	return g.progress.system_open(int(g.db.system_by_key("outlaw_port"))) and g.orgs.value("lantern") > g.jobs.ORG_GRUDGE_AT

## Can this kind be posted at planet wi? Police patrol Concord space only.
func fits(kind: String, wi: int) -> bool:
	return kind != "patrol" or g.galaxy.sovereign(g.db.system_of(wi)) == "concord"

## jobs.make(): the rest of an offer whose planet and tier are set.
func make(o: Dictionary, reward: Dictionary):
	var tier := int(o.tier)
	if o.get("pound", false):
		o.planet = g.crewwork.pound_wi()
	o.site = g.jobs.rim_pos(int(o.planet))
	reward.credits = g.pay.job_pay(tier, float(MINUTES[o.kind]) * g.jobs.travel_mult(int(o.planet)))
	size(o)
	var at: String = g.jobs.place_name(int(o.planet))
	match str(o.kind):
		"patrol":
			o.foe = "pirates"
			o.text = "Ride along with the police off %s and check %d suspect ships" % [at, int(o.n)]
		"plunder":
			o.foe = "concord"
			if str(o.get("faction", "")) == "cinder_hand":
				o.text = "Hit a company convoy off %s: stop %d of %d freighters for what the kitchens need" % [at, int(o.need), int(o.n)]
				return
			o.text = "Crew wanted: stop %d of %d freighters off %s and split the haul" % [int(o.need), int(o.n), at]
		"repair":
			o.foe = "pirates"
			o.text = "Mend %s off %s before the scavengers get to %s" % [_sats(int(o.n)), at, "it" if int(o.n) == 1 else "them"]
		"satheft":
			o.foe = "concord"
			o.text = "Strip %s off %s under the patrol's nose" % [_sats(int(o.n)), at]
		"rivallab":
			o.foe = "pirates"
			o.text = "Burn a rival crew's lab off %s: %d rigs and their guns" % [at, int(o.n)]
		"prize", "lift":
			o.foe = "concord"
			o.hull = g.casting.ship(str(o.kind), PRIZE_SIZE[tier] if str(o.kind) == "prize" else PARKED_SIZE[tier], int(o.id))
			o.ship = HULL_NAMES[int(o.id) % HULL_NAMES.size()]
			var what := str(g.boarding.hull_of(str(o.hull)).get("name", "ship"))
			o.text = ("Bring in the %s off %s, a %s, in one piece" if str(o.kind) == "prize" else "Steal the %s from its mooring off %s, a %s") % [o.ship, at, what]
			if o.get("pound", false):
				reward.credits = float(reward.credits) * POUND_PAY
				o.text = "Steal the %s out of the customs pound off %s, a %s" % [o.ship, at, what]

## What a repair job mends: satellites, unless the job says something else.
func thing(o: Dictionary) -> String:
	return str(o.get("thing", "satellite"))

func _sats(n: int) -> String:
	return "a satellite" if n == 1 else "%d satellites" % n

## How many of everything, by tier.
func size(o: Dictionary):
	var tier := clampi(int(o.get("tier", 0)), 0, 4)
	o.got = 0
	match str(o.kind):
		"patrol":
			o.n = STOPS[tier]
			o.need = 1
		"plunder":
			o.n = FREIGHT[tier]
			o.need = TAKE[tier]
		"rivallab":
			o.n = LABS[tier]
			o.need = o.n
		"prize", "lift":
			o.n = 1
			o.need = 1
		_:
			o.n = SATS[tier]
			o.need = o.n

# ------------------------------------------------------------------ set-up

func _rng(o: Dictionary) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(o.id) * 7717 + 31
	return r

## Everything the job needs at its planet, once, as you arrive.
func setup(o: Dictionary):
	var wi := int(o.planet)
	var r := _rng(o)
	var tier := int(o.get("tier", 0))
	var site: Vector2 = o.site
	o.spots = []
	match str(o.kind):
		"patrol":
			# one smuggler at the least, and never the first ship you stop
			var bad := maxi(1, int(o.n) / 2)
			for i in range(int(o.n)):
				var p: Vector2 = g.jobs.near_site(wi, site, TAU * i / float(o.n) + r.randf() * 0.7, r.randf_range(500.0, 850.0))
				var s := _ship(o, "concord", "corvette", p, "")
				s.model = g.casting.ship("suspect", [SUSPECT[r.randi() % SUSPECT.size()]], [int(o.id), i])
				s.scripted = true
				s.cripple = true
				s.convoy = true
				s.a = r.randf() * TAU
				o.spots.append({"p": p, "t": 0.0, "st": "wait", "ship": int(s.id), "bad": i >= int(o.n) - bad})
		"plunder":
			var out := (site - _middle(wi)).normalized()
			var lane := out.orthogonal() * (1.0 if r.randf() < 0.5 else -1.0)
			o.dest = site + lane * LANE
			for i in range(int(o.n)):
				var p := site + lane * (i * -95.0) + out * (28.0 * (i % 2))
				var s := _ship(o, "concord", "frigate", p, "")
				s.model = FREIGHTER
				if i % 3 != 2:
					g.casting.dress(s, g.casting.ship("freight", ["M", "L"], [int(o.id), i]))     # hired from the yards
				s.scripted = true
				s.cripple = true
				s.aggro = true                 # fair game for your guns: the crime is charged once, on the first one you stop
				s.a = lane.angle()
				s.items = Loads.roll(r, "L" if i == 0 and tier >= 2 else "M", "yard")
				o.spots.append({"p": p, "t": 0.0, "st": "wait", "ship": int(s.id)})
			for i in range(1 + tier + extra(o)):
				var s := _ship(o, "concord", ["fighter", "gunship", "corvette"][i % 3], site + lane * (120.0 - 170.0 * i) + out * (110.0 if i % 2 == 0 else -110.0), "police")
				s.home = s.p
				s.watch = true
				s.scripted = true
		"prize":
			var out := (site - _middle(wi)).normalized()
			var lane := out.orthogonal() * (1.0 if r.randf() < 0.5 else -1.0)
			o.dest = site + lane * LANE
			var s := _ship(o, "concord", str(PRIZE[tier]), site, "")
			s.model = str(o.hull)
			s.call = str(o.ship)
			s.scripted = true
			s.cripple = true
			s.aggro = true
			s.a = lane.angle()
			o.spots.append({"p": site, "t": 0.0, "st": "wait", "ship": int(s.id), "a": lane.angle()})
			for i in range(1 + tier + extra(o)):
				var e := _ship(o, "concord", ["fighter", "gunship", "corvette"][i % 3], site + lane * (90.0 - 150.0 * i) + out * (120.0 if i % 2 == 0 else -120.0), "police")
				e.home = e.p
				e.watch = true
				e.scripted = true
		"lift":
			for c in CLAMPS:
				o.spots.append({"p": (site + c).round(), "t": 0.0, "st": "wait"})
			o.spots.append({"p": site, "t": 0.0, "st": "held", "a": 0.0})
			for i in range(1 + tier + extra(o)):
				var a := TAU * r.randf()
				var s := _ship(o, "concord", ["fighter", "gunship", "fighter", "corvette"][i % 4], site + Vector2.from_angle(a) * ROUND_R, "police")
				s.home = site
				s.turn = a
				s.watch = true
				s.scripted = true
		"rivallab":
			for i in range(int(o.n)):
				# tied together in a loose ring
				var p := site + Vector2.from_angle(TAU * i / float(o.n) + 0.4) * (0.0 if i == 0 else r.randf_range(120.0, 170.0))
				var s := _ship(o, "rust", "corvette", p, "pirate")
				s.model = LAB
				s.scripted = true
				s.aggro = true
				s.sub = {"engines": 0.0, "weapons": 0.0, "shields": 1.0}
				s.a = r.randf() * TAU
				o.spots.append({"p": p.round(), "t": 0.0, "st": "wait", "ship": int(s.id)})
			for i in range(2 + tier + extra(o)):
				var a := TAU * i / float(2 + tier)
				var s := _ship(o, "rust", ["fighter", "gunship", "fighter", "corvette"][i % 4], site + Vector2.from_angle(a) * ROUND_R, "pirate")
				s.home = site
				s.turn = a
				s.watch = true
				s.scripted = true
		_:
			var steal := str(o.kind) == "satheft"
			for i in range(int(o.n)):
				var p: Vector2 = site if i == 0 else g.jobs.near_site(wi, site, TAU * i / float(o.n) + r.randf(), r.randf_range(620.0, 900.0))
				o.spots.append({"p": p.round(), "k": SAT_KINDS[(int(o.id) + i) % SAT_KINDS.size()], "t": 0.0, "st": "wait", "wave": false})
			if steal:
				for i in range(1 + tier + extra(o)):
					var c: Vector2 = o.spots[i % o.spots.size()].p
					var a := TAU * r.randf()
					var s := _ship(o, "concord" if str(o.get("foe", "")) == "concord" else "rust", ["fighter", "gunship", "fighter", "corvette"][i % 4], c + Vector2.from_angle(a) * ROUND_R,
						"police" if str(o.get("foe", "")) == "concord" else "pirate")
					s.home = c
					s.turn = a
					s.watch = true
					s.scripted = true
	o.spawned = true
	if not g.smoke:
		g.notify({"patrol": "The patrol is with you. Pull up beside each marked ship and let the scanner work",
			"plunder": "There's the convoy. Your crew moves when you do",
			"repair": "Dead %s ahead. Stop beside it and your repair drone gets to work" % thing(o) if str(o.get("starter", "")) != "haul" else "There's the container. Stop beside it and your winch pulls it in",
			"satheft": "Working satellites ahead, and a patrol. Wait for it to pass, then stop beside one",
			"rivallab": "There it is. Burn every rig. The hired guns haven't seen you yet",
			"prize": "That's the one. Cripple it: the Shears want it whole",
			"lift": "There she is, clamped down with a patrol round her. Stop at each clamp and cut it"}[str(o.kind)], COL)

func _middle(wi: int) -> Vector2:
	return g.rocks.ring(wi).c

## One more guard when the other side holds a grudge.
func extra(o: Dictionary) -> int:
	return int(g.jobs.grudge(o)) + (POUND_GUARDS if o.get("pound", false) else 0)

func _ship(o: Dictionary, fac: String, cls: String, p: Vector2, crew: String) -> Dictionary:
	var s: Dictionary = g.combat.toughen(g.combat.spawn(int(o.planet), fac, cls, p), int(o.get("tier", 0)), false)
	s.sjob = int(o.id)
	if crew != "":
		s.crew = crew
	return s

func ships(o: Dictionary) -> Array:
	var wi := int(o.get("planet", -1))
	if not g.jobs.world_ok(wi):
		return []
	return (g.S.worlds[wi].get("warships", []) as Array).filter(func(x): return int(x.get("sjob", -1)) == int(o.id))

## The job is over: its ships go, except hulks you may still want to board.
func cleanup(o: Dictionary):
	g.chop.drop(int(o.id))
	for s in ships(o):
		if s.get("disabled", false) and str(o.kind) in ["patrol", "plunder"] and g.S.contracts.active.has(o) == false:
			s.erase("sjob")
		else:
			g.S.worlds[int(o.planet)].warships.erase(s)

# -------------------------------------------------------------------- step

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	if int(o.planet) != wi:
		return
	if o.has("lost"):              # nobody knows where it is until you ping (guided_start.gd on_ping())
		return
	g.jobs.send_help(o)
	if not o.get("spawned", false):
		setup(o)
		return
	match str(o.kind):
		"patrol":
			_patrol(o, wi, pos, dt)
		"plunder":
			_plunder(o, wi, pos, dt)
		"repair":
			_repair(o, wi, pos, dt)
		"satheft":
			_steal(o, wi, pos, dt)
		"rivallab":
			_burn(o, wi, pos, dt)
		"prize":
			_prize(o, wi, pos, dt)
		"lift":
			_lift(o, wi, pos, dt)

func _slow(v: float) -> bool:
	return (g.S.velocity as Vector2).length() < v and not g.combat.flag_down()

func _patrol(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var scanning := false
	for sp in o.spots:
		if str(sp.st) in ["clean", "caught", "gone"]:
			if str(sp.st) == "clean" and float(sp.t) > 0.0:
				_wave_on(w, sp, dt)
			continue
		var s: Dictionary = g.combat.find(w, int(sp.ship))
		if s.is_empty() or s.get("disabled", false):
			# shot before anyone read its hold: an honest crew is no arrest
			sp.st = "caught" if bool(sp.bad) else "gone"
			if bool(sp.bad):
				o.got = int(o.got) + 1
				_say("Smuggler stopped. That one won't run again", GOOD)
			continue
		sp.p = s.p
		if str(sp.st) == "wait":
			if not scanning and pos.distance_to(s.p) < SCAN_R and _slow(SCAN_V):
				scanning = true
				sp.t = float(sp.t) + dt
				_beam(pos, s.p, COL, dt)
				if float(sp.t) >= SCAN_T:
					_read(o, wi, sp, s)
			continue
		# running for it
		sp.t = float(sp.t) - dt
		g.combat.fly(s, s.away, dt, 0.85)
		if float(sp.t) <= 0.0:
			w.warships.erase(s)
			sp.st = "gone"
			_say("The smuggler jumped out", HARD)
	if o.spots.all(func(sp): return str(sp.st) in ["clean", "caught", "gone"]):
		if int(o.got) >= int(o.need):
			g.economy.complete(o)
		else:
			g.jobs.fail(o, "every smuggler got away")

## An honest ship flies on its way and is gone.
func _wave_on(w: Dictionary, sp: Dictionary, dt: float):
	var s: Dictionary = g.combat.find(w, int(sp.ship))
	sp.t = float(sp.t) - dt
	if s.is_empty() or s.get("disabled", false):
		sp.t = 0.0
		return
	g.combat.fly(s, s.away, dt, 0.8)
	if float(sp.t) <= 0.0:
		w.warships.erase(s)

## The scanner has read a suspect's hold.
func _read(o: Dictionary, wi: int, sp: Dictionary, s: Dictionary):
	if not bool(sp.bad):
		sp.st = "clean"
		sp.t = LEAVE_T
		s.away = (s.p as Vector2) + ((s.p as Vector2) - _middle(wi)).normalized() * 20000.0
		_say("Papers in order. You wave them on", GOOD)
		return
	sp.st = "run"
	sp.t = RUN_T
	s.away = (s.p as Vector2) + ((s.p as Vector2) - (g.S.player as Vector2)).normalized() * 20000.0
	s.outlaw = true                       # a proven smuggler: nobody minds your guns now
	s.aggro = true
	var lr := RandomNumberGenerator.new()
	lr.seed = hash([int(o.id), "load"])
	s.drugs = Loads.drugs(lr)              # what the papers didn't say
	for i in range(1 + int(o.get("tier", 0)) / 2 + extra(o)):
		var e := _ship(o, "rust", "fighter", (s.p as Vector2) + Vector2.from_angle(TAU * i / 3.0) * 240.0, "pirate")
		e.aggro = true
		e.home = s.p
	g.combat.alert("Contraband! It's running: cripple it before it jumps", HARD, true, "Contraband!")

func _plunder(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var left := 0
	for sp in o.spots:
		if str(sp.st) in ["caught", "gone"]:
			continue
		var s: Dictionary = g.combat.find(w, int(sp.ship))
		if s.is_empty() or s.get("disabled", false):
			sp.st = "caught"
			o.got = int(o.got) + 1
			if not o.get("charged", false) and g.get("law") != null:
				o.charged = true
				g.law.report("piracy", wi, sp.p, {"victim": "concord"})
			_say("Freighter stopped: %d of %d" % [int(o.got), int(o.need)], GOOD)
			continue
		if not o.get("moving", false) and pos.distance_to(s.p) < START_R:
			o.moving = true
		if o.get("moving", false):
			g.combat.fly(s, o.dest, dt, 0.8)
		sp.p = s.p
		if (s.p as Vector2).distance_to(o.dest) < 90.0:
			w.warships.erase(s)
			sp.st = "gone"
			_say("A freighter jumped out", HARD)
			continue
		left += 1
	var lead: Array = o.spots.filter(func(sp): return str(sp.st) == "wait")
	for s in ships(o):
		if s.get("watch", false) and not s.get("disabled", false):
			if pos.distance_to(s.p) < 620.0 or float(s.hp) < g.combat.hp_cap(s) or int(o.got) > 0:
				_wake(o, "The escort has seen you")
			elif not lead.is_empty() and o.get("moving", false):
				g.combat.fly(s, (lead[int(s.id) % lead.size()].p as Vector2) + Vector2.from_angle(float(int(s.id) % 6)) * 130.0, dt, 0.9)
	if int(o.got) >= int(o.need):
		g.dens.paid_in_kind(o)
		g.economy.complete(o)
	elif left + int(o.got) < int(o.need):
		g.jobs.fail(o, "too many freighters got away")

## The guards stop circling and come for you.
func _wake(o: Dictionary, why: String):
	var any := false
	for s in ships(o):
		if s.get("watch", false):
			s.watch = false
			s.scripted = false
			s.aggro = true
			any = true
	if any:
		o.spotted = true
		g.combat.alert(why, HARD, true, "They've seen you")

func _repair(o: Dictionary, wi: int, pos: Vector2, dt: float):
	for sp in o.spots:
		if str(sp.st) == "done" or pos.distance_to(sp.p) > WORK_R:
			continue
		if not bool(sp.wave) and float(sp.t) > FIX_T * 0.3 and not o.has("starter"):
			sp.wave = true
			_scavengers(o, sp)
		o.jam = _raider_near(wi, sp.p)
		if o.jam or not _slow(WORK_V):
			continue
		sp.t = float(sp.t) + dt
		_beam(pos, sp.p, Color("#7fffd0"), dt)
		if float(sp.t) >= FIX_T:
			sp.st = "done"
			o.got = int(o.got) + 1
			if str(o.get("starter", "")) != "haul":
				_keep(wi, sp)
			if not g.smoke:
				g.audio.play("contract", Vector2.ZERO)
			_say("It's transmitting again: %d of %d" % [int(o.got), int(o.need)] if str(o.get("starter", "")) != "haul" else "The container is aboard", GOOD)
	if int(o.got) >= int(o.need):
		g.economy.complete(o)

func _raider_near(wi: int, p: Vector2) -> bool:
	for x in g.S.worlds[wi].get("warships", []):
		if g.combat.foe_of_player(x) and not x.get("disabled", false) and (x.p as Vector2).distance_to(p) < JAM_R:
			return true
	return false

func _scavengers(o: Dictionary, sp: Dictionary):
	var a := _rng(o).randf() * TAU + float(o.got)
	for i in range(1 + int(o.get("tier", 0)) + extra(o)):
		var s := _ship(o, "rust", ["fighter", "fighter", "gunship", "corvette"][i % 4], (sp.p as Vector2) + Vector2.from_angle(a + i * 0.35) * 760.0, "pirate")
		s.aggro = true
		s.home = sp.p
	g.combat.alert("Scavengers want that %s: keep them off it" % thing(o), HARD, true, "Scavengers")

func _steal(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var see: float = SPOT_R * (g.pilot.signature() if g.get("pilot") != null else 1.0)
	for s in ships(o):
		if not s.get("watch", false) or s.get("disabled", false):
			continue
		s.turn = float(s.turn) + dt * 0.22
		g.combat.fly(s, (s.home as Vector2) + Vector2.from_angle(float(s.turn)) * ROUND_R, dt, 0.9)
		if (s.p as Vector2).distance_to(pos) < see or float(s.hp) < g.combat.hp_cap(s):
			_wake(o, "The patrol has seen you")
	for sp in o.spots:
		if str(sp.st) == "done" or pos.distance_to(sp.p) > WORK_R or not _slow(WORK_V):
			continue
		sp.t = float(sp.t) + dt
		_beam(pos, sp.p, Color("#ffb35a"), dt)
		if float(sp.t) >= STRIP_T:
			sp.st = "done"
			o.got = int(o.got) + 1
			if not o.get("charged", false) and g.get("law") != null and str(o.get("foe", "")) == "concord":
				o.charged = true
				g.law.report("sat_theft", wi, sp.p, {"victim": "concord"})
			if not g.smoke:
				g.blasts.scraps(sp.p, 16.0, 10)
			_say("Stripped: %d of %d" % [int(o.got), int(o.need)], GOOD)
	if int(o.got) >= int(o.need):
		g.economy.complete(o)

## A rival's lab: the guards circle until they see you or a rig is hit.
func _burn(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var hurt := false
	for sp in o.spots:
		if str(sp.st) == "gone":
			continue
		var s: Dictionary = g.combat.find(w, int(sp.ship))
		if not s.is_empty() and not s.get("disabled", false):
			s.p = sp.p                    # tied where it is
			hurt = hurt or float(s.hp) < g.combat.hp_cap(s)
			continue
		if not s.is_empty():
			g.combat.destroy(wi, s)       # nothing aboard to take prisoner
		sp.st = "gone"
		o.got = int(o.got) + 1
		hurt = true
		# what was on the stove drifts out
		if g.get("contraband") != null:
			g.contraband.drop(wi, sp.p, {"burnrush": 1 + int(o.get("tier", 0)) / 2})
		_say("Rig burned: %d of %d" % [int(o.got), int(o.need)], GOOD)
	var see: float = SPOT_R * 1.6 * g.pilot.signature()
	for s in ships(o):
		if not s.get("watch", false) or s.get("disabled", false):
			continue
		s.turn = float(s.turn) + dt * 0.2
		g.combat.fly(s, (s.home as Vector2) + Vector2.from_angle(float(s.turn)) * ROUND_R, dt, 0.9)
		if hurt or (s.p as Vector2).distance_to(pos) < see or float(s.hp) < g.combat.hp_cap(s):
			_wake(o, "The lab's guns have seen you")
	if int(o.got) >= int(o.need):
		g.economy.complete(o)

## A ship to be stopped, not sunk: it runs for its jump once you are near.
func _prize(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var sp: Dictionary = o.spots[0]
	if str(sp.st) == "hook":
		_tow(o, wi, sp, dt)
		return
	var s: Dictionary = g.combat.find(w, int(sp.ship))
	if s.is_empty():
		g.jobs.fail(o, "the %s is scrap" % str(o.ship))
		return
	sp.p = s.p
	sp.a = s.a
	if s.get("disabled", false):
		w.warships.erase(s)                # the tug has it from here (chop.gd draws it)
		_hot(o, wi, sp, "piracy")
		return
	if pos.distance_to(s.p) < START_R:
		o.moving = true
	var hurt: bool = float(s.hp) < g.combat.hp_cap(s)
	if o.get("moving", false):
		g.combat.fly(s, o.dest, dt, 0.8)
	for e in ships(o):
		if not e.get("watch", false) or e.get("disabled", false):
			continue
		if hurt or pos.distance_to(e.p) < 620.0 or float(e.hp) < g.combat.hp_cap(e):
			_wake(o, "The escort has seen you")
		elif o.get("moving", false):
			g.combat.fly(e, (s.p as Vector2) + Vector2.from_angle(float(int(e.id) % 6)) * 130.0, dt, 0.9)
	if (s.p as Vector2).distance_to(o.dest) < 90.0:
		g.jobs.fail(o, "the %s jumped out" % str(o.ship))

## A ship at its mooring: four clamps, a patrol, and then everybody.
func _lift(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var hull: Dictionary = o.spots.back()
	if str(hull.st) == "hook":
		_tow(o, wi, hull, dt)
		return
	var see: float = SPOT_R * g.pilot.signature()
	for s in ships(o):
		if not s.get("watch", false) or s.get("disabled", false):
			continue
		s.turn = float(s.turn) + dt * 0.22
		g.combat.fly(s, (s.home as Vector2) + Vector2.from_angle(float(s.turn)) * ROUND_R, dt, 0.9)
		if (s.p as Vector2).distance_to(pos) < see or float(s.hp) < g.combat.hp_cap(s):
			_wake(o, "The patrol has seen you")
	var left := 0
	var busy := false
	for sp in o.spots:
		if str(sp.st) != "wait":
			continue
		left += 1
		if busy or pos.distance_to(sp.p) > CLAMP_R or not _slow(WORK_V):
			continue
		busy = true
		sp.t = float(sp.t) + dt
		_beam(pos, sp.p, Color("#ffb35a"), dt)
		if float(sp.t) >= CLAMP_T:
			sp.st = "done"
			left -= 1
			if not g.smoke:
				g.blasts.scraps(sp.p, 10.0, 6)
				g.audio.play("wash_clunk", sp.p, -2.0)
			_say("Clamp off: %d to go" % left if left > 0 else "She's loose", GOOD)
	if left == 0:
		_hot(o, wi, hull, "piracy")

## They know. The tug drops in, and so does everyone who wants the ship back.
func _hot(o: Dictionary, wi: int, sp: Dictionary, crime: String):
	sp.st = "hook"
	sp.t = 0.0
	if not o.get("charged", false):
		o.charged = true
		g.law.report(crime, wi, sp.p, {"victim": "concord"})
	_wake(o, "They know. Keep them off the tug")
	var a := _rng(o).randf() * TAU
	for i in range(1 + int(o.get("tier", 0)) + extra(o)):
		var s := _ship(o, "concord", ["fighter", "interceptor", "gunship", "corvette"][i % 4], (sp.p as Vector2) + Vector2.from_angle(a + i * 0.4) * 1050.0, "police")
		s.aggro = true
		s.home = sp.p
	g.combat.alert("The tug is coming. Keep them off it until the hook holds", HARD, true, "They want it back")

## The hook goes on while nobody hostile is close to it.
func _tow(o: Dictionary, wi: int, sp: Dictionary, dt: float):
	if g.chop.tug_of(int(o.id)).is_empty():
		g.chop.tug(wi, sp.p, float(sp.get("a", 0.0)), str(o.hull), 0.0, int(o.id), Vector2.RIGHT.rotated(float(sp.get("a", 0.0))) if str(o.kind) == "lift" else Vector2.ZERO)
	o.jam = _raider_near(wi, sp.p)
	if o.jam or g.combat.flag_down():
		return
	sp.t = float(sp.t) + dt
	if float(sp.t) >= tow_time(o):
		sp.st = "done"
		o.got = 1
		g.chop.let_go(int(o.id))
		_say("The tug has the %s. Now lose whoever is left" % str(o.ship), GOOD)
		g.economy.complete(o)

func tow_time(o: Dictionary) -> float:
	return float(TOW_T[clampi(int(o.get("tier", 0)), 0, 4)])

func _beam(a: Vector2, b: Vector2, col: Color, dt: float):
	if g.smoke or randf() > dt * 30.0:
		return
	g.add_beam(a, b, col, 1.5, "unit")
	g.fx_spark(b + Vector2(randf_range(-12, 12), randf_range(-9, 9)), col, 0.6)

func _say(text: String, col: Color):
	if not g.smoke:
		g.notify(text, col)

# --------------------------------------------------------- mended for good

func _keep(wi: int, sp: Dictionary):
	var lit: Dictionary = st().lit
	var a: Array = lit.get(str(wi), [])
	a.append([(sp.p as Vector2).x, (sp.p as Vector2).y, str(sp.k)])
	lit[str(wi)] = a.slice(maxi(0, a.size() - LIT_MAX))

# -------------------------------------------------------- where, what, how

## The spot that wants you next, or {}.
func next(o: Dictionary) -> Dictionary:
	var best := {}
	var bd := INF
	for sp in o.get("spots", []):
		if str(sp.st) in ["done", "clean", "caught", "gone", "held"]:
			continue
		var d: float = (g.S.player as Vector2).distance_to(sp.p) - (90000.0 if str(sp.st) == "run" else 0.0)
		if d < bd:
			bd = d
			best = sp
	return best

func target(o: Dictionary) -> Dictionary:
	var sp := next(o) if int(o.planet) == int(g.S.current) else {}
	var p: Vector2 = sp.p if not sp.is_empty() else o.site
	var lb := ""
	match str(o.kind):
		"patrol":
			lb = "SMUGGLER RUNNING" if str(sp.get("st", "")) == "run" else "SUSPECT SHIP"
		"plunder":
			lb = "CONVOY: %d OF %d STOPPED" % [int(o.got), int(o.need)]
		"repair":
			lb = "LAST SEEN HERE: PING YOUR SCANNER" if o.has("lost") else ("DEAD " + thing(o).to_upper() if str(o.get("starter", "")) != "haul" else "LOST CONTAINER")
		"satheft":
			lb = "WORKING SATELLITE"
		"rivallab":
			lb = "RIVAL LAB: %d OF %d BURNED" % [int(o.got), int(o.need)]
		"prize", "lift":
			lb = "GUARD THE TUG" if str(sp.get("st", "")) == "hook" else (str(o.ship).to_upper() if str(o.kind) == "prize" or sp.is_empty() else "MOORING CLAMP")
	return {"planet": int(o.planet), "p": p, "label": lb}

func progress(o: Dictionary) -> float:
	if str(o.kind) == "patrol":
		var done := 0
		for sp in o.get("spots", []):
			done += 1 if str(sp.st) in ["clean", "caught", "gone"] else 0
		return float(done) / maxf(1.0, float(o.n))
	if str(o.kind) in ["prize", "lift"]:
		var sum := 0.0
		var all := 0.0
		for sp in o.get("spots", []):
			var last: bool = sp.has("a")
			var k := 3.0 if last else 1.0
			all += k
			sum += k if str(sp.st) == "done" else (k * clampf(float(sp.t) / tow_time(o), 0.0, 1.0) if str(sp.st) == "hook" else 0.0)
		return sum / maxf(1.0, all)
	return clampf(float(o.get("got", 0)) / maxf(1.0, float(o.need)), 0.0, 1.0)

## briefing.objectives(): [text, done] in order.
func steps(o: Dictionary, here: bool, go: String) -> Array:
	var got := int(o.get("got", 0))
	var on: bool = here or got > 0
	match str(o.kind):
		"patrol":
			var done := roundi(progress(o) * int(o.n))
			return [[go, on], ["Hold beside each suspect ship  %d/%d" % [done, int(o.n)], done >= int(o.n)], ["Stop a smuggler before it jumps  %d caught" % got, got > 0]]
		"plunder":
			return [[go, on], ["Cripple %d freighters  %d/%d" % [int(o.need), got, int(o.need)], got >= int(o.need)]]
		"repair":
			if str(o.get("starter", "")) == "haul":
				return [[go, on], ["Stop beside the container and winch it aboard", got > 0]]
			if str(o.get("starter", "")) == "find":
				return [[go, on], ["Ping your scanner to find it", not o.has("lost")], ["Stop beside it and wait", got > 0]]
			return [[go, on], ["Stop beside each dead %s  %d/%d" % [thing(o), got, int(o.need)], got >= int(o.need)]]
		"prize", "lift":
			var sps: Array = o.get("spots", [])
			var off := sps.filter(func(sp): return str(sp.st) == "done" and not sp.has("a")).size()
			var loose: bool = not sps.is_empty() and str(sps.back().st) in ["hook", "done"]
			return [[go, on], ["Cripple the %s before it jumps" % str(o.ship) if str(o.kind) == "prize" else "Cut its mooring clamps  %d/4" % off, loose], ["Keep them off the Shears' tug", got > 0]]
		"rivallab":
			return [[go, on], ["Burn every rig of the lab  %d/%d" % [got, int(o.need)], got >= int(o.need)]]
	return [[go, on], ["Slip past the patrol and strip them  %d/%d" % [got, int(o.need)], got >= int(o.need)]]

# ----------------------------------------------------------------- drawing

func _put_sat(v, p: Vector2, k: String, live: bool, seedv: float):
	if not live:
		v.put("vx_junk_sat_" + k, p, seedv + g.time * 0.08, 1.0)
		return
	var on: bool = fmod(g.time + seedv, 2.0) < 0.25
	v.put("vx_junk_sat_%s_%s" % [k, "on" if on else "off"], p, seedv + g.time * 0.03, 1.0)
	if on:
		v.add_light(p, 24.0, 60.0, Color(1.0, 0.3, 0.25), 1.2)

func draw_voxel(v, wi: int):
	var d = g.drawer
	for e in st().lit.get(str(wi), []):
		var p := Vector2(float(e[0]), float(e[1]))
		if d.visible(p, 90.0) and not d.behind(p):
			_put_sat(v, p, str(e[2]), true, p.x * 0.01)
	for o in g.S.contracts.active:
		if str(o.kind) == "lift" and int(o.planet) == wi and o.get("spawned", false) and d.visible(o.site, 600.0 if o.get("pound", false) else 260.0) and not d.behind(o.site):
			if o.get("pound", false):          # what else they have towed in
				for i in [-1, 1]:
					var q: Vector2 = (o.site as Vector2) + Vector2(0, i * POUND_ROW)
					v.put("vx_den_mooring", q, 0.0, DOCK_K, Color(0, 0, 0, 1), 0.0, q.y - 200.0)
					v.put(g.casting.ship("lift", ["M"], [int(o.id), i]), q, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, q.y)
					v.add_light(q + Vector2(140, -120), 60.0, 220.0, Color("#8fc0ff"), 1.0)
			v.put("vx_den_mooring", o.site, 0.0, DOCK_K, Color(0, 0, 0, 1), 0.0, (o.site as Vector2).y - 200.0)
			v.add_light((o.site as Vector2) + Vector2(140, -120), 60.0, 220.0, Color("#ffe0b0"), 1.0)
			if g.chop.tug_of(int(o.id)).is_empty():
				v.put(str(o.hull), o.site, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, (o.site as Vector2).y)
		if not str(o.kind) in ["repair", "satheft"] or int(o.planet) != wi:
			continue
		for sp in o.get("spots", []):
			if (str(o.kind) == "repair" and str(sp.st) == "done") or not d.visible(sp.p, 90.0) or d.behind(sp.p):
				continue
			if str(o.get("starter", "")) == "haul":
				v.put("vx_int_crate_2x2", sp.p, g.time * 0.1, 2.0)
				v.add_light(sp.p, 30.0, 90.0, Color("#ffd98a"), 0.9)
				continue
			_put_sat(v, sp.p, str(sp.k), str(o.kind) == "satheft" and str(sp.st) != "done", (sp.p as Vector2).x * 0.01)

## The ring you work inside and how far along you are.
func draw(d, o: Dictionary, col: Color, k: float):
	for sp in o.get("spots", []):
		if str(sp.st) in ["done", "clean", "caught", "gone", "held"] or not d.visible(sp.p, 260.0):
			continue
		var r := SCAN_R * 0.45 if str(o.kind) == "patrol" else WORK_R
		var full := {"patrol": SCAN_T, "repair": FIX_T, "satheft": STRIP_T, "prize": tow_time(o), "lift": tow_time(o) if str(sp.st) == "hook" else CLAMP_T}.get(str(o.kind), 0.0) as float
		var run := str(sp.st) == "run"
		var shoot := str(o.kind) in ["plunder", "rivallab"] or (str(o.kind) == "prize" and str(sp.st) == "wait")
		var c := HARD if run or shoot else col
		if shoot:
			r = 46.0
		if str(o.kind) == "lift" and str(sp.st) == "wait":
			r = CLAMP_R * 0.5
		d.ci.draw_arc(sp.p, r, 0, TAU, 40, Color(c, 0.4), 1.5 * k)
		if full > 0.0 and not run and float(sp.t) > 0.0:
			d.ci.draw_arc(sp.p, r, -PI / 2, -PI / 2 + TAU * clampf(float(sp.t) / full, 0.0, 1.0), 40, c, 3.5 * k)
		var tx := ""
		match str(o.kind):
			"patrol":
				tx = "RUNNING  %d s" % int(ceil(float(sp.t))) if run else ("SCANNING  %d%%" % int(100.0 * float(sp.t) / SCAN_T) if float(sp.t) > 0.0 else "SUSPECT")
			"plunder":
				tx = "FREIGHTER"
			"rivallab":
				tx = "LAB RIG"
			"prize", "lift":
				if str(sp.st) == "hook":
					tx = "TOO CLOSE TO THE TUG" if o.get("jam", false) else "HOOKING UP  %d%%" % int(100.0 * float(sp.t) / tow_time(o))
				else:
					tx = str(o.ship).to_upper() if str(o.kind) == "prize" else ("CUTTING  %d%%" % int(100.0 * float(sp.t) / CLAMP_T) if float(sp.t) > 0.0 else "CLAMP")
			"repair":
				tx = "RAIDERS TOO CLOSE" if o.get("jam", false) and (g.S.player as Vector2).distance_to(sp.p) < WORK_R else ("LOADING" if str(o.get("starter", "")) == "haul" else "REPAIRING") + "  %d%%" % int(100.0 * float(sp.t) / FIX_T)
			"satheft":
				tx = "STRIPPING  %d%%" % int(100.0 * float(sp.t) / STRIP_T) if float(sp.t) > 0.0 else "IN SERVICE"
		d.label(sp.p + Vector2(0, -r - 10.0 * k), tx, c, 11)
