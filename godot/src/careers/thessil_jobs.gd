extends "res://src/careers/kith_jobs.gd"
## Work the Thessil ask for at their Envoy's desk (factions/kith.gd), and nobody
## else posts. Reached as g.tjobs; jobs.gd hands every call for these kinds over
## (mine()), the same way as oruun_jobs.gd.
##
##   sow    green a string of dead rocks. A seed only catches when you throw it at
##          speed, so fly the line close and fast. No stop on the way pays extra.
##          The first one makes you a Guest.
##   rounds a healer's rounds: ships with sick aboard, each with its own clock.
##          Hold beside one while the medicine goes over, and choose the order.
##          One you are too late for is taken off by the hospital tug. Crew
##          stories send you on these as well (crew_tales_own.gd), to other
##          ships (o.model).
##   herd   seed pods have wandered out of their nursery. They shy from your ship,
##          so get behind them and drive them in through the gap in the ring.
##   blight clots of blight drift in on a garden. Shoot them, or burn them off in
##          your own shields. Each that lands costs a bed.
##
## Job fields: spots [{p, t, st, ...}], got, need, wave, as in side_jobs.gd; sow:
## even (no stop yet), last (when a seed last flew); herd: spots carry v; blight:
## beds, clots [{p, v, hp, k}], left (still to come), next.
## State: S.tjobs = {green: {planet: [[x, y]]}}: rocks you greened, which stay.

var store_key := "tjobs"
var gone: Array = []                  # ships flying home: {wi, p, a, t}
var burst: Array = []                 # clots that just went: {p, t, k}

const KINDS := ["sow", "rounds", "herd", "blight"]
const NAMES := {"sow": "Sowing run", "rounds": "Healer's rounds", "herd": "Runaway seed pods", "blight": "Blight on the garden"}
const MINUTES := {"sow": 4.5, "rounds": 6.0, "herd": 6.0, "blight": 5.0}
const BOAT := "vx_thessil_boat"
const LEAF := Color("#8fcd6e")
const PINK := Color("#ff9ac0")
const ROT := Color("#b06ad0")
const NEAR := 1500.0                  # the work starts when you are this close

const ROCKS := [3, 4, 4, 5, 5]
const ROCK_GAP := 800.0
const SOW_R := 170.0
const SOW_V := 100.0
const STOP_V := 55.0                  # slower than this between two seeds is a stop
const FLY_T := 1.1
const ROOT_T := 2.5
const EVEN_K := 1.2
const GREEN_MAX := 6

const SICK := [3, 3, 4, 4, 5]
const SICK_NEED := [2, 2, 3, 3, 4]
const SLACK := [1.9, 1.6, 1.45, 1.35, 1.25]
const DOSE_R := 110.0
const DOSE_T := 6.0
const TOUR_V := 130.0                 # speed the clocks are reckoned at

const PODS := [3, 3, 4, 4, 5]
const FOLD_K := 1.6                   # how large the nursery is drawn
const FOLD_R := 128.0
const GAP := 0.55                     # half the opening, rad
const SHY_R := 240.0
const POD_V := 150.0
const LEASH := 2400.0

const CLOTS := [10, 14, 18, 22, 26]
const CLOT_T := [3.0, 2.6, 2.3, 2.0, 1.8]
const CLOT_V := Vector2(48.0, 80.0)
const CLOT_R := 24.0
const CLOT_FROM := 950.0
const BEDS := 5
const BED_R := 74.0
const BURN_R := 46.0
const BURN := 0.05                    # share of a shield face one clot costs

func store_default() -> Dictionary:
	return {"green": {}}

func clear():
	gone = []
	burst = []

func mine(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in KINDS

# ------------------------------------------------------------------ posting

func make(o: Dictionary, reward: Dictionary):
	var tier := clampi(int(o.tier), 0, 4)
	o.site = g.jobs.rim_pos(int(o.planet))
	o.foe = "pirates"
	o.got = 0
	o.wave = 0
	reward.credits = g.pay.job_pay(tier, float(MINUTES[o.kind]) * g.jobs.travel_mult(int(o.planet)))
	var at: String = g.jobs.place_name(int(o.planet))
	match str(o.kind):
		"sow":
			o.n = ROCKS[tier]
			o.need = o.n
			o.even = true
			o.text = "Seed %d dead rocks off %s, close by and at speed" % [int(o.n), at]
		"rounds":
			o.n = SICK[tier]
			o.need = SICK_NEED[tier]
			o.text = "Take medicine to %d ships with sick aboard off %s, and reach at least %d in time" % [int(o.n), at, int(o.need)]
		"herd":
			o.n = PODS[tier]
			o.need = o.n
			o.text = "Drive %d runaway seed pods back into their nursery off %s" % [int(o.n), at]
		"blight":
			o.n = CLOTS[tier]
			o.need = o.n
			o.beds = BEDS
			o.text = "Keep the blight off a Thessil garden near %s: %d clots are drifting in" % [at, int(o.n)]

# ------------------------------------------------------------------- set-up

func setup(o: Dictionary):
	var wi := int(o.planet)
	var r := _rng(o)
	var site: Vector2 = o.site
	var out: Vector2 = (site - (g.rocks.ring(wi).c as Vector2)).normalized()
	o.spots = []
	match str(o.kind):
		"sow":
			var way := out.orthogonal() * (1.0 if r.randf() < 0.5 else -1.0)
			var p := site
			for i in range(int(o.n)):
				if i > 0:
					p = g.jobs.near_site(wi, p, way.angle() + r.randf_range(-0.45, 0.45), ROCK_GAP)
				o.spots.append({"p": p.round(), "t": 0.0, "st": "wait", "a": r.randf() * TAU})
		"rounds":
			var a := r.randf() * TAU
			for i in range(int(o.n)):
				var p: Vector2 = g.jobs.near_site(wi, site, a + TAU * i / float(o.n) + r.randf_range(-0.3, 0.3), r.randf_range(550.0, 1250.0))
				var s := _ship(o, "concord", "frigate", p.round(), "")
				s.model = str(o.get("model", BOAT))
				s.scripted = true
				s.a = r.randf() * TAU
				o.spots.append({"p": p.round(), "t": 0.0, "st": "wait", "ship": int(s.id), "a": float(s.a), "left": 0.0})
			_clocks(o, r)
		"herd":
			o.gap = r.randf() * TAU
			for i in range(int(o.n)):
				var p: Vector2 = g.jobs.near_site(wi, site, float(o.gap) + r.randf_range(-1.3, 1.3), r.randf_range(520.0, 950.0))
				o.spots.append({"p": p, "v": Vector2.ZERO, "t": 0.0, "st": "wait", "a": r.randf() * TAU})
		"blight":
			o.clots = []
			o.left = int(o.n)
			o.next = 2.0
			o.from = r.randf() * TAU
			o.spots.append({"p": site, "t": 0.0, "st": "wait", "a": 0.0})
	o.spawned = true
	if not g.smoke:
		g.notify({"sow": "Dead rocks ahead. Pass close and don't slow down: the seeds need the speed to bite",
			"rounds": "The sick are waiting. Mind the clocks, and choose who comes first",
			"herd": "There they are. They are shy of your ship, so come at them from behind",
			"blight": "The blight is coming in. Shoot it, or let it burn on your shields"}[str(o.kind)], LEAF)

## How long each ship can wait: the time a steady round in some fair order
## takes to reach it, with slack to spare.
func _clocks(o: Dictionary, r: RandomNumberGenerator):
	var order: Array = range(o.spots.size())
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var x = order[i]
		order[i] = order[j]
		order[j] = x
	var at: Vector2 = o.site
	var t := 6.0
	for i in order:
		var sp: Dictionary = o.spots[i]
		t += at.distance_to(sp.p) / TOUR_V + DOSE_T + 3.0
		at = sp.p
		sp.left = roundf(t * float(SLACK[clampi(int(o.tier), 0, 4)]))
		sp.full = sp.left

# --------------------------------------------------------------------- step

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	if int(o.planet) != wi:
		return
	g.jobs.send_help(o)
	if not o.get("spawned", false):
		setup(o)
		return
	match str(o.kind):
		"sow":
			_sow(o, wi, pos, dt)
		"rounds":
			_rounds(o, wi, pos, dt)
		"herd":
			_herd(o, wi, pos, dt)
		"blight":
			_blight(o, wi, pos, dt)

## Pirates come once, when the first part of the work is done; the first job
## (tier 0) is left in peace.
func _trouble(o: Dictionary, at: Vector2, why: String, prey: Array = []):
	if int(o.tier) >= 1 and int(o.wave) == 0 and int(o.got) >= 1:
		o.wave = 1
		_raid(o, at, int(o.tier), why, prey)

func _pay(o: Dictionary, k: float):
	o.reward.credits = g.pay.tidy(float(o.reward.credits) * k)

func _sow(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var v: float = (g.S.velocity as Vector2).length()
	var busy := false
	for sp in o.spots:
		match str(sp.st):
			"wait":
				if pos.distance_to(sp.p) > SOW_R:
					continue
				if v < SOW_V or g.ship.cruising() or g.combat.flag_down():
					continue
				sp.st = "fly"
				sp.from = pos
				sp.t = 0.0
				o.got = int(o.got) + 1
				_sound("or_bell", pos, 0.7 + 0.1 * int(o.got), -8.0)
			"fly":
				busy = true
				sp.t = float(sp.t) + dt
				if float(sp.t) >= FLY_T:
					sp.st = "root"
					sp.t = 0.0
					_sound("rock_creak", sp.p, 1.4, -8.0)
			"root":
				busy = true
				sp.t = float(sp.t) + dt
				if float(sp.t) >= ROOT_T:
					sp.st = "done"
					_sound("or_ring", sp.p, 1.2, -8.0)
	var got := int(o.got)
	if got > 0 and got < int(o.need) and bool(o.even) and v < STOP_V and not busy:
		o.even = false
		_say("You stopped between two rocks. They'll still grow", Color(LEAF, 0.8))
	_trouble(o, pos, "Pirates have seen you flying in a straight line")
	if got >= int(o.need) and not busy:
		for sp in o.spots:
			_keep(wi, sp)
		if bool(o.even):
			_pay(o, EVEN_K)
		_say("All %d green, and never a stop. They'll pay you extra for that" % got if bool(o.even) else "All %d will be green by the time you're back" % got, LEAF)
		_done(o)

func _keep(wi: int, sp: Dictionary):
	var green: Dictionary = st().green
	var a: Array = green.get(str(wi), [])
	a.append([(sp.p as Vector2).x, (sp.p as Vector2).y])
	green[str(wi)] = a.slice(maxi(0, a.size() - GREEN_MAX))

func _rounds(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	if not bool(o.get("on", false)):
		o.on = pos.distance_to(o.site) < NEAR
		if not o.on:
			return
	var open := 0
	for sp in o.spots:
		if str(sp.st) != "wait":
			continue
		var s: Dictionary = g.combat.find(w, int(sp.ship))
		if s.is_empty() or s.get("disabled", false):
			sp.st = "gone"
			_say("One of the sick ships has been hit. The hospital tug is taking them off", HARD)
			continue
		sp.p = s.p
		var with: bool = pos.distance_to(sp.p) < DOSE_R and _slow(SLOW)
		sp.jam = with and _raider_near(wi, sp.p)
		if with and not sp.jam:
			sp.t = float(sp.t) + dt       # you are here: their clock stands still
			_beam(pos, sp.p, LEAF, dt)
			if float(sp.t) >= DOSE_T:
				sp.st = "done"
				o.got = int(o.got) + 1
				_leave(wi, w, s)
				_sound("or_ring", sp.p, 1.15)
				_say("They'll mend. %d of %d seen to" % [int(o.got), int(o.n)], LEAF)
				_trouble(o, pos, "Medicine sells well. Pirates are after what you have left", [])
				continue
		else:
			sp.left = float(sp.left) - dt
			if float(sp.left) <= 0.0:
				sp.st = "gone"
				_leave(wi, w, s)
				_say("Too late for that one. The hospital tug has taken them off", HARD)
				continue
		open += 1
	if open > 0:
		return
	if int(o.got) >= int(o.need):
		_pay(o, 0.6 + 0.4 * float(o.got) / float(o.n))
		_say("Everyone you reached is going home" if int(o.got) < int(o.n) else "Every one of them, in time", LEAF)
		_done(o)
	else:
		g.jobs.fail(o, "too many of the sick were left waiting")

func _leave(wi: int, w: Dictionary, s: Dictionary):
	w.warships.erase(s)
	if not g.smoke:
		gone.append({"wi": wi, "p": s.p, "a": float(s.a), "t": float(g.time), "model": str(s.model)})

func _herd(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var c: Vector2 = o.site
	var mouth := Vector2.from_angle(float(o.gap))
	var flock: Array = o.spots.filter(func(x): return str(x.st) == "wait")
	# where they all stood before anyone moved: judged one after another, two pods
	# side by side push each other unequally and race off together
	var stood: Array = flock.map(func(x): return x.p)
	for i in range(flock.size()):
		var sp: Dictionary = flock[i]
		var p: Vector2 = sp.p
		var push := Vector2.from_angle(float(sp.a) + float(g.time) * 0.3 + i * 2.0) * 7.0
		var d := pos.distance_to(p)
		if d < SHY_R:
			var k := 1.0 - d / SHY_R
			push += (p - pos) / maxf(d, 1.0) * (60.0 + 260.0 * k)
			if float(sp.t) <= 0.0:
				sp.t = 2.5
				_sound("or_bell", p, 1.5, -12.0)
		sp.t = maxf(0.0, float(sp.t) - dt)
		for j in range(stood.size()):  # they like to keep together
			var e: Vector2 = (stood[j] as Vector2) - p
			if j != i and e.length() < 200.0:
				push += e.normalized() * (12.0 if e.length() > 90.0 else -40.0)
		var off := p - c
		var at_gap := absf(wrapf(off.angle() - float(o.gap), -PI, PI)) < (GAP if off.length() < FOLD_R * 1.4 else 0.8)
		if at_gap and off.length() < FOLD_R * 2.7 and d < 900.0:     # they smell home, once something has stirred them
			push += (c + mouth * (FOLD_R * 0.9 if off.length() > FOLD_R * 1.5 else 0.0) - p).normalized() * 70.0
		if off.length() > LEASH:
			push -= off.normalized() * 90.0
		var v: Vector2 = ((sp.v as Vector2) + push * dt) * (1.0 - minf(1.0, 0.55 * dt))
		sp.v = v.limit_length(POD_V)
		p += (sp.v as Vector2) * dt
		off = p - c
		if off.length() < FOLD_R + 26.0 and not at_gap:      # the ring is solid
			p = c + off.normalized() * (FOLD_R + 26.0)
			sp.v = (sp.v as Vector2).slide(off.normalized())
		sp.p = p
		if off.length() < FOLD_R * 0.62:
			sp.st = "done"
			o.got = int(o.got) + 1
			_sound("or_ring", p, 1.0 + 0.1 * int(o.got), -6.0)
			_say("One home. %d still out" % (int(o.need) - int(o.got)) if int(o.got) < int(o.need) else "All home. Listen to them settle", LEAF)
			_trouble(o, pos, "Pirates have heard what a live seed pod sells for")
	if int(o.got) >= int(o.need):
		_done(o)

## Whether your guns may fire with no ship to shoot at (combat.gd).
func guns_free() -> bool:
	for o in g.S.contracts.active:
		if str(o.kind) == "blight" and int(o.planet) == int(g.S.current) and not (o.get("clots", []) as Array).is_empty():
			return (g.S.player as Vector2).distance_to(o.site) < NEAR
	return false

func _blight(o: Dictionary, _wi: int, pos: Vector2, dt: float):
	var c: Vector2 = o.site
	if not bool(o.get("on", false)):
		o.on = pos.distance_to(c) < CLOT_FROM
		return
	var clots: Array = o.clots
	var tier := clampi(int(o.tier), 0, 4)
	if int(o.left) > 0:
		o.next = float(o.next) - dt
		if float(o.next) <= 0.0:
			o.next = float(CLOT_T[tier]) * randf_range(0.7, 1.3)
			o.left = int(o.left) - 1
			if int(o.left) % 5 == 0:
				o.from = float(o.from) + randf_range(1.2, 2.6)      # it turns with the wind
			var from := Vector2.from_angle(float(o.from) + randf_range(-0.5, 0.5))
			clots.append({"p": c + from * CLOT_FROM, "v": -from * randf_range(CLOT_V.x, CLOT_V.y), "hp": 2, "k": randi() % 2})
	var df = g.dogfight
	var hit: Array = []
	for i in range(df.b_pos.size() - 1, -1, -1):      # only your rounds count
		if int(df.b_own[i]) != 0:
			continue
		for x in clots:
			if (df.b_pos[i] as Vector2).distance_to(x.p) < CLOT_R:
				x.hp = int(x.hp) - 1
				df._remove(i)
				if not g.smoke:
					g.fx_spark(x.p, ROT, 1.0)
				if int(x.hp) <= 0:
					hit.append(x)
				break
	for x in clots:
		if hit.has(x):
			continue
		x.p = (x.p as Vector2) + (x.v as Vector2) * dt
		var face: String = g.pilot.face_towards(x.p)
		var top: float = g.pilot.shield_max()
		if pos.distance_to(x.p) < BURN_R and g.pilot.shield(face) > top * BURN and not g.combat.flag_down():
			g.pilot.st()["sh_" + face] = g.pilot.shield(face) - top * BURN
			hit.append(x)
		elif c.distance_to(x.p) < BED_R:
			hit.append(x)
			o.beds = int(o.beds) - 1
			_sound("or_crack", c, 0.6)
			_say("It has taken a bed. %d left" % int(o.beds), HARD)
	for x in hit:
		if not clots.has(x):
			continue
		clots.erase(x)
		o.got = int(o.got) + 1
		if not g.smoke:
			burst.append({"p": x.p, "t": float(g.time), "k": int(x.k)})
			g.audio.play("crunch", x.p, -10.0, 1.3)
	if int(o.beds) <= 0:
		g.jobs.fail(o, "the blight took the whole garden")
		return
	if int(o.got) >= int(o.n) / 2:
		_trouble(o, c, "Somebody was waiting for the garden to be busy")
	if int(o.left) <= 0 and clots.is_empty():
		_pay(o, 0.6 + 0.4 * float(o.beds) / BEDS)
		_say("Not one bed lost" if int(o.beds) == BEDS else "%d of %d beds came through" % [int(o.beds), BEDS], LEAF)
		_done(o)

# --------------------------------------------------------- where, what, how

## The sick ship with the least time left, seen from how far it is.
func urgent(o: Dictionary) -> Dictionary:
	var best := {}
	var bd := INF
	for sp in o.get("spots", []):
		if str(sp.st) == "wait" and float(sp.left) < bd:
			bd = float(sp.left)
			best = sp
	return best

func target(o: Dictionary) -> Dictionary:
	var here: bool = int(o.planet) == int(g.S.current) and o.has("spots")
	var k := str(o.kind)
	var sp := {}
	if here:
		sp = urgent(o) if k == "rounds" else next(o)
	var p: Vector2 = sp.p if not sp.is_empty() else o.site
	return {"planet": int(o.planet), "p": p, "label": {"sow": "DEAD ROCK", "rounds": "SICK ABOARD", "herd": "SEED POD", "blight": "THE GARDEN"}[k]}

func progress(o: Dictionary) -> float:
	return clampf(float(o.got) / maxf(1.0, float(o.need)), 0.0, 1.0)

func steps(o: Dictionary, here: bool, go: String) -> Array:
	var got := int(o.get("got", 0))
	var on: bool = here or got > 0
	var all: bool = got >= int(o.need)
	match str(o.kind):
		"sow":
			return [[go, on], ["Pass each dead rock close and fast  %d/%d" % [got, int(o.need)], all], ["Don't stop on the way, for extra pay" if bool(o.get("even", true)) else "You stopped: the usual pay", false]]
		"rounds":
			return [[go, on], ["Hold beside each sick ship before its time is up  %d/%d" % [got, int(o.need)], all]]
		"herd":
			return [[go, on], ["Get behind the pods and drive them into the ring  %d/%d" % [got, int(o.need)], all]]
	return [[go, on], ["Shoot the blight or burn it on your shields  %d/%d" % [got, int(o.need)], all], ["Garden beds alive  %d/%d" % [int(o.get("beds", BEDS)), BEDS], false]]

# ------------------------------------------------------------------ drawing

func _rock(v, p: Vector2, stage: int, lit := 1.0):
	v.put("vx_th_rock%d" % stage, p, fmod(absf(p.x) * 0.013, TAU), 1.0, Color(0, 0, 0, 1), 0.0, p.y)
	if stage == 2:
		v.add_light(p, 18.0, 90.0, LEAF, 0.6 * lit)

func draw_voxel(v, wi: int):
	var d = g.drawer
	for e in st().green.get(str(wi), []):
		var p := Vector2(float(e[0]), float(e[1]))
		if d.visible(p, 90.0) and not d.behind(p):
			_rock(v, p, 2)
	for x in gone.duplicate():
		var u := (float(g.time) - float(x.t)) / 9.0
		if u >= 1.0 or int(x.wi) != wi:
			gone.erase(x)
			continue
		var p: Vector2 = (x.p as Vector2) + Vector2.from_angle(float(x.a)) * 1800.0 * u * u
		if d.visible(p, 120.0):
			v.put(str(x.get("model", BOAT)), p, float(x.a), 1.0, Color(0, 0, 0, 1), 0.0, p.y)
			v.add_light(p, 20.0, 120.0, LEAF, 0.8)
	for x in burst.duplicate():
		var u := (float(g.time) - float(x.t)) / 0.5
		if u >= 1.0:
			burst.erase(x)
			continue
		v.put("vx_th_blight%d" % int(x.k), x.p, u * 3.0, 1.0 + u * 0.7, Color(0, 0, 0, 1.0 - u))
		v.add_light(x.p, 20.0, 120.0, PINK, 1.4 * (1.0 - u))
	for o in g.S.contracts.active:
		if not mine(o) or int(o.planet) != wi or not o.get("spawned", false):
			continue
		match str(o.kind):
			"sow":
				for sp in o.spots:
					if not d.visible(sp.p, 160.0) or d.behind(sp.p):
						continue
					match str(sp.st):
						"wait":
							_rock(v, sp.p, 0)
						"fly":
							_rock(v, sp.p, 0)
							var u := clampf(float(sp.t) / FLY_T, 0.0, 1.0)
							var q: Vector2 = (sp.from as Vector2).lerp(sp.p, u)
							v.put("vx_th_seed", q, u * 14.0, 1.0, Color(0, 0, 0, 1), sin(u * PI) * 34.0)
							v.add_light(q, 14.0, 70.0, PINK, 1.0)
						"root":
							_rock(v, sp.p, 1)
							v.add_light(sp.p, 18.0, 110.0, PINK, 1.2 * (1.0 - float(sp.t) / ROOT_T))
						_:
							_rock(v, sp.p, 2)
			"herd":
				if d.visible(o.site, 260.0):
					v.put("vx_th_fold", o.site, float(o.gap), FOLD_K, Color(0, 0, 0, 1), 0.0, (o.site as Vector2).y - 200.0)
					v.add_light(o.site, 24.0, 240.0, LEAF, 0.8)
				for i in range(o.spots.size()):
					var sp: Dictionary = o.spots[i]
					var q: Vector2 = sp.p
					if str(sp.st) == "done":     # settled in a ring of their own
						q = (sp.p as Vector2).lerp((o.site as Vector2) + Vector2.from_angle(TAU * i / float(o.n)) * 52.0, 0.8)
					if not d.visible(q, 80.0) or d.behind(q):
						continue
					var f := int(float(g.time) * (5.0 if (sp.v as Vector2).length() > 45.0 else 1.6) + i) % 3
					v.put("vx_th_wander%d" % f, q, (sp.v as Vector2).angle() if (sp.v as Vector2).length() > 4.0 else float(sp.a), 1.0, Color(0, 0, 0, 1), 4.0 + 3.0 * sin(float(g.time) * 1.4 + i), q.y)
					v.add_light(q, 14.0, 80.0, PINK if str(sp.st) == "wait" else LEAF, 0.7)
			"blight":
				var c: Vector2 = o.site
				if d.visible(c, 260.0):
					v.put("vx_th_garden", c, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, c.y)
					v.put("vx_th_garden_top", c, 0.0, 1.0, Color(0, 0, 0, 1), 25.0, c.y + 0.1)
					v.add_light(c, 34.0, 260.0, LEAF, 0.25 + 0.17 * int(o.beds))
				for x in o.clots:
					if d.visible(x.p, 60.0) and not d.behind(x.p):
						v.put("vx_th_blight%d" % int(x.k), x.p, float(g.time) * 0.8 + (x.v as Vector2).x, 1.0 if int(x.hp) > 1 else 0.8)
						v.add_light(x.p, 12.0, 70.0, ROT, 0.8)

func _clock(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]

func draw(d, o: Dictionary, col: Color, k: float):
	var me: Vector2 = g.S.player
	var c: Vector2 = o.site
	match str(o.kind):
		"herd":
			if d.visible(c, 400.0):
				var a := float(o.gap)
				d.ci.draw_arc(c, FOLD_R + 14.0, a + GAP, a + TAU - GAP, 60, Color(col, 0.35), 1.5 * k)
				for i in range(3):            # the way in
					var u := fposmod(float(g.time) * 0.4 - i / 3.0, 1.0)
					var q := c + Vector2.from_angle(a) * lerpf(FOLD_R * 2.6, FOLD_R * 1.1, u)
					var e := Vector2.from_angle(a) * 12.0 + Vector2.from_angle(a + PI * 0.5) * 12.0
					var f := Vector2.from_angle(a) * 12.0 - Vector2.from_angle(a + PI * 0.5) * 12.0
					d.ci.draw_polyline(PackedVector2Array([q + e, q, q + f]), Color(LEAF, sin(u * PI)), 2.0 * k)
				d.label(c + Vector2(0, -FOLD_R - 34.0 * k), "NURSERY  %d OF %d HOME" % [int(o.got), int(o.need)], LEAF, 11)
			for sp in o.spots:
				if str(sp.st) == "wait" and d.visible(sp.p, 300.0) and me.distance_to(sp.p) < 700.0:
					d.ci.draw_arc(sp.p, 26.0, 0, TAU, 24, Color(PINK, 0.35 if float(sp.t) <= 0.0 else 0.8), 1.5 * k)
			return
		"blight":
			if d.visible(c, 400.0):
				d.label(c + Vector2(0, -118.0 - 10.0 * k), "%d OF %d BEDS" % [int(o.beds), BEDS] + ("" if bool(o.get("on", false)) else "  ·  COME CLOSER"), LEAF if int(o.beds) > 2 else HARD, 11)
				for i in range(BEDS):
					d.ci.draw_arc(c, 100.0, -PI / 2 + TAU * i / BEDS + 0.06, -PI / 2 + TAU * (i + 1) / BEDS - 0.06, 12, Color(LEAF, 0.7) if i < int(o.beds) else Color(HARD, 0.25), 2.5 * k)
			for x in o.get("clots", []):
				if d.visible(x.p, 60.0):
					d.ci.draw_arc(x.p, CLOT_R, 0, TAU, 20, Color(HARD, 0.7), 1.3 * k)
			return
	for sp in o.get("spots", []):
		if str(sp.st) != "wait" or not d.visible(sp.p, 300.0):
			continue
		var p: Vector2 = sp.p
		if str(o.kind) == "sow":
			var slow: bool = me.distance_to(p) < SOW_R and (g.S.velocity as Vector2).length() < SOW_V
			d.ci.draw_arc(p, SOW_R, 0, TAU, 56, Color(HARD if slow else LEAF, 0.55), 1.5 * k)
			d.label(p + Vector2(0, -SOW_R - 10.0 * k), "TOO SLOW: THE SEED WON'T BITE" if slow else "FLY THROUGH FAST", HARD if slow else LEAF, 11)
			continue
		var hot: bool = float(sp.left) < 20.0
		var u := float(sp.t) / DOSE_T
		d.ci.draw_arc(p, DOSE_R, 0, TAU, 48, Color(col, 0.4), 1.5 * k)
		d.ci.draw_arc(p, DOSE_R, -PI / 2, -PI / 2 + TAU * clampf(float(sp.left) / maxf(1.0, float(sp.get("full", sp.left))), 0.0, 1.0), 48, Color(HARD if hot else GOLD, 0.8), 2.0 * k)
		if u > 0.0:
			d.ci.draw_arc(p, DOSE_R - 8.0, -PI / 2, -PI / 2 + TAU * clampf(u, 0.0, 1.0), 48, LEAF, 4.0 * k)
		var tx := "RAIDERS TOO CLOSE" if sp.get("jam", false) else ("TREATING  %d%%" % int(100.0 * u) if me.distance_to(p) < DOSE_R and u > 0.0 else ("HOLD HERE   " if me.distance_to(p) < DOSE_R else "SICK ABOARD   ") + _clock(float(sp.left)))
		d.label(p + Vector2(0, -DOSE_R - 10.0 * k), tx, HARD if hot else GOLD, 11)
