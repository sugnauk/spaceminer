extends "res://src/careers/kith_jobs.gd"
## Work for a festival (stations/festivals.gd): its host hands it out on the
## station's deck, and all of it is flown round that station. Reached as
## g.fjobs; jobs.gd hands every call for these kinds over (mine()), as for
## oruun_jobs.gd.
##
##   fguests  singers (or guests) wait on small ships round the belt. Come
##            alongside each, take them aboard and bring them to your dock.
##   ffetch   a supply boat was hit and its bells (or seeds) are adrift. Catch
##            the crates slowly: too fast cracks them, and so does a hit on your
##            hull on the way home. Pays by what arrives whole.
##   flights  hang the lights along the way in: fly the line and one is lit at
##            each mark. Dawdle and the last one goes out. They stay up until the
##            festival is over.
##   farrive  ships full of guests come in from the rim and pirates come too. See
##            enough of them to the dock.
##
## Job fields: fkind (song or bloom), fest (which festival, festivals.gd n), home
## (where your dock's lane begins), spots, got, need, wave as in kith_jobs.gd;
## ffetch: left (whole crates aboard), hull; flights: at (the next mark), wait.
## You can also just dock with everyone aboard (docked()).
## Round the station itself: the lights on the way in, visiting boats (dress()).

const KINDS := ["fguests", "ffetch", "flights", "farrive"]
const MINUTES := {"fguests": 5.0, "ffetch": 5.0, "flights": 4.0, "farrive": 6.0}
const TITLES := {
	"song": {"fguests": "The missing singers", "ffetch": "Bells adrift", "flights": "Lanterns on the lane", "farrive": "The choir comes in"},
	"bloom": {"fguests": "Guests for the Bloom", "ffetch": "Seeds adrift", "flights": "Flowers on the lane", "farrive": "The growers come in"}}
const BOAT := {"song": "vx_oruun_skiff", "bloom": "vx_thessil_boat"}
const CRATE := {"song": "vx_or_bells", "bloom": "vx_th_seed"}
const COL := {"song": Color("#ffcf7a"), "bloom": Color("#ff9ac0")}
const WORK_T := 420.0                 # s before a job of the same kind comes up again

const BOATS := [3, 3, 4, 4, 5]
const BOARD_R := 110.0
const BOARD_T := 3.5
const HOME_R := 210.0
const HOME_T := 2.5
const CRATES := [5, 6, 6, 7, 7]
const CATCH_R := 46.0
const CATCH_V := 120.0
const CRACK := 0.07                   # hull share that costs one
const MARKS := [7, 7, 8, 8, 9]
const MARK_R := 78.0
const MARK_T := [16.0, 14.0, 12.5, 11.0, 10.0]
const LANE := 3600.0
const SHIPS := [3, 3, 4, 4, 5]
const SHIPS_NEED := [2, 2, 3, 3, 4]
const WAVES := [1, 2, 2, 3, 3]
const ROUTE := 4200.0
const NEAR_R := 1300.0
const BITS := 18
const ABOARD := {
	"song": ["Is this the right ship? You look like the right ship. We are the altos.", "Careful, that is not luggage, that is my grandfather.", "We have been practising in the airlock. The echo is terrible. We love it.",
		"He has forgotten his part. No, he has. Look at his face.", "Five of us, and one bell. Do not ask."],
	"bloom": ["Is there somewhere sunny I can sit? I'm holding a tray.", "We brought a cake. It's mostly soil. It's not for you.", "My mother saw the last one open. She's been telling me about it for forty years.",
		"Sorry, sorry, there are eleven of us, we said four.", "It's the small one's first Bloom. They haven't slept."]}

var slips := {}                       # {S, n, list, at: {kind: when it was last there}}
var gone: Array = []                  # boats flying off after a job: {wi, p, a, t, m}

func mine(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in KINDS

func clear():
	slips = {}
	gone = []

func title(o: Dictionary) -> String:
	return str(TITLES[o.fkind][o.kind])

# ------------------------------------------------------------------ the desk

func offers() -> Array:
	var f = g.festivals
	if f.phase() != "on" or g.kith.shut(str(f.RACE[f.cur().kind])) != "":
		return []
	if slips.is_empty() or not is_same(slips.S, g.S) or int(slips.n) != int(f.cur().n):
		slips = {"S": g.S, "n": int(f.cur().n), "list": [], "at": {}}
	for k in KINDS:
		if slips.list.any(func(o): return str(o.kind) == k) or g.S.contracts.active.any(func(o): return str(o.kind) == k) or f.now() < float(slips.at.get(k, -INF)) + WORK_T:
			continue
		slips.list.append(job(k))
	return slips.list

func job(kind: String) -> Dictionary:
	var c: Dictionary = g.festivals.cur()
	var race := str(g.festivals.RACE[c.kind])
	var org := str(g.kith.RACES[race].org)
	var n: Dictionary = g.S.contracts
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var wi: int = g.universe.station_planet(int(c.si))
	var tier: int = g.jobs.fit_tier(mini(int(g.jobs.roll_tier()), g.jobs.tier_open(org)), wi)
	var o := {"id": int(n.get("next", 1)), "faction": org, "kind": kind, "res": -1, "n": 0, "planet": wi, "sector": -1, "key": "", "tier": mini(tier, g.jobs.tier_open(org)), "kith": race,
		"fkind": str(c.kind), "fest": int(c.n)}
	n.next = int(o.id) + 1
	var reward := {"credits": 0.0, "items": {}, "rep": (14.0 + top) * (1.0 + 0.4 * int(o.tier))}
	g.jobs.make(o, reward, top)
	reward.credits = g.pay.tidy(float(reward.credits) * maxf(1.0, g.orgs.pay_mult(org)))
	o.reward = reward
	return o

func take(o: Dictionary) -> String:
	if g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
		return "You already have %d space missions" % g.jobs.MAX_ACTIVE
	var lock: String = g.jobs.lock_text(o)
	if lock != "":
		return lock
	g.S.contracts.offers.append(o)
	if not g.economy.accept(int(o.id)):
		g.S.contracts.offers.erase(o)
		return "Not now"
	slips.list.erase(o)
	slips.at[str(o.kind)] = g.festivals.now()
	return ""

func make(o: Dictionary, reward: Dictionary) -> bool:
	var wi := int(o.planet)
	if g.exchange.spots(wi).is_empty():
		return false
	g.rocks.ensure(wi)
	var tier := clampi(int(o.tier), 0, 4)
	var song := str(o.fkind) == "song"
	var at: String = g.festivals.where()
	o.foe = "pirates"
	o.got = 0
	o.home = port(wi).entry
	o.site = g.jobs.rim_pos(wi) if str(o.kind) == "farrive" else g.jobs.ring_pos(wi, TAU)
	reward.credits = g.pay.job_pay(tier, float(MINUTES[o.kind]) * g.jobs.travel_mult(wi))
	match str(o.kind):
		"fguests":
			o.n = BOATS[tier]
			o.need = o.n
			o.text = "Fetch the %s off %d small ships and bring them to %s" % ["singers" if song else "guests", int(o.n), at]
		"ffetch":
			o.n = CRATES[tier]
			o.need = 1
			o.left = 0
			o.text = "Catch %d racks of glass bells that are adrift, gently, and bring them to %s" % [int(o.n), at] if song else "Catch %d trays of seedlings that are adrift, gently, and bring them to %s" % [int(o.n), at]
		"flights":
			o.n = MARKS[tier]
			o.need = o.n
			o.site = far_end(wi)
			o.text = "Fly the way in to %s and light %d %s along it" % [at, int(o.n), "lanterns" if song else "flower lamps"]
		"farrive":
			o.n = SHIPS[tier]
			o.need = SHIPS_NEED[tier]
			o.waves = WAVES[tier]
			o.wave = 0
			o.site = far_end(wi, ROUTE, 0.0)
			o.text = "Meet %d ships full of %s off %s and see at least %d to the dock" % [int(o.n), "singers" if song else "growers", at, int(o.need)]
	reward.items = g.jobs.merge_items(reward.items, g.jobs.craft_reward(tier, mini(int(g.S.unlocked), g.db.planets.size()) - 1))
	g.brief.roll(o)
	return true

func port(wi: int) -> Dictionary:
	return g.exchange.dock_for(g.exchange.spots(wi)[0], g.exchange.my_class(), wi)

## Out along the lane from your dock, bending off it by `bend` radians, inside
## the border.
func far_end(wi: int, d := LANE, bend := 0.5) -> Vector2:
	var pt := port(wi)
	var rg: Dictionary = g.rocks.ring(wi)
	var most: float = float(rg.out) + g.ship.BORDER_MARGIN - 500.0
	var dir: Vector2 = pt.dir
	for i in range(9):
		var p: Vector2 = pt.entry + dir.rotated(bend + 0.3 * ceilf(i / 2.0) * (1.0 if i % 2 == 0 else -1.0)) * d
		if p.distance_to(rg.c) < most:
			return p.round()
	return (rg.c + (pt.entry + dir * d - rg.c).limit_length(most)).round()

# ------------------------------------------------------------------- set-up

func setup(o: Dictionary):
	var wi := int(o.planet)
	var r := _rng(o)
	var site: Vector2 = o.site
	var home: Vector2 = port(wi).entry
	o.home = home
	o.spots = []
	match str(o.kind):
		"fguests":
			for i in range(int(o.n)):
				var p: Vector2 = site if i == 0 else g.jobs.near_site(wi, site, TAU * i / float(o.n) + r.randf() * 0.7, r.randf_range(700.0, 1250.0))
				o.spots.append({"p": p.round(), "t": 0.0, "st": "wait", "a": r.randf() * TAU})
		"ffetch":
			for i in range(int(o.n)):
				var p := site + Vector2.from_angle(i * 2.4) * (110.0 + 95.0 * sqrt(i * 1.6))
				o.spots.append({"p": p.round(), "t": 0.0, "st": "wait", "v": Vector2.from_angle(r.randf() * TAU) * r.randf_range(5.0, 13.0)})
			o.hull = g.damage.hull_frac()
		"flights":
			var way := home - site
			for i in range(int(o.n)):
				var u := i / float(int(o.n) - 1)
				var p := site + way * u * 0.96 + way.orthogonal().normalized() * sin(u * TAU) * 300.0
				o.spots.append({"p": p.round(), "t": 0.0, "st": "wait"})
			o.at = 0
			o.wait = 0.0
		"farrive":
			var way := (home - site).normalized()
			for i in range(int(o.n)):
				var p := site - way * (i * 80.0) + way.orthogonal() * (54.0 if i % 2 == 0 else -54.0)
				var s := _ship(o, "concord", "frigate", p, "")
				s.model = BOAT[o.fkind]
				s.scripted = true
				s.convoy = true
				s.a = way.angle()
				o.spots.append({"p": p, "t": 0.0, "st": "wait", "ship": int(s.id)})
	o.spawned = true
	if not g.smoke:
		g.notify({"fguests": "They are waiting on the small ships. Come alongside and hold still, and they climb across",
			"ffetch": "There it is, spread over half the belt. Catch them slowly: they crack",
			"flights": "Fly the line and don't stop. One is lit at every mark",
			"farrive": "There they are, and they are early. Stay with them to the dock"}[str(o.kind)], COL[o.fkind])

# --------------------------------------------------------------------- step

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	if int(o.planet) != wi:
		return
	g.jobs.send_help(o)
	if not o.get("spawned", false):
		setup(o)
		return
	match str(o.kind):
		"fguests":
			_guests(o, wi, pos, dt)
		"ffetch":
			_fetch(o, wi, pos, dt)
		"flights":
			_lights(o, wi, pos, dt)
		"farrive":
			_arrive(o, wi, pos, dt)

func _guests(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var sp := next(o)
	if sp.is_empty():
		_home(o, wi, pos, dt)
		return
	o.jam = _raider_near(wi, sp.p)
	if pos.distance_to(sp.p) > BOARD_R or not _slow(SLOW) or o.jam:
		return
	sp.t = float(sp.t) + dt
	_beam(sp.p, pos, COL[o.fkind], dt)
	if float(sp.t) < BOARD_T:
		return
	sp.st = "done"
	o.got = int(o.got) + 1
	_away(wi, sp.p, float(sp.a), str(o.fkind))
	_sound("or_bell", sp.p, 0.85 + 0.1 * int(o.got))
	var l: Array = ABOARD[o.fkind]
	_say("\"%s\"" % l[(int(o.id) + int(o.got)) % l.size()], COL[o.fkind])
	if int(o.got) == int(o.n) - 1 and int(o.tier) > 0:
		_raid(o, pos, int(o.tier), "Pirates have noticed how slowly you are flying")
	if int(o.got) >= int(o.n):
		_say("That is everybody. Bring them in", COL[o.fkind])

func _fetch(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var h: float = g.damage.hull_frac()
	if h > float(o.hull):
		o.hull = h
	while float(o.hull) - h >= CRACK and int(o.left) > 0:
		o.hull = float(o.hull) - CRACK
		o.left = int(o.left) - 1
		_sound("or_crack", Vector2.ZERO)
		_say("Something broke back there. %d whole" % int(o.left), HARD)
	var v: float = (g.S.velocity as Vector2).length()
	for sp in o.spots:
		if str(sp.st) != "wait":
			continue
		sp.t = float(sp.t) + dt
		sp.p = (sp.p as Vector2) + (sp.v as Vector2) * dt * cos(float(sp.t) * 0.05)
		if pos.distance_to(sp.p) > CATCH_R or g.combat.flag_down():
			continue
		sp.st = "done"
		o.got = int(o.got) + 1
		if v > CATCH_V:
			_sound("or_crack", sp.p)
			_say("Too fast. That one is in pieces", HARD)
		else:
			o.left = int(o.left) + 1
			_sound("or_bell", sp.p, 0.85 + 0.07 * int(o.left))
		if int(o.got) == int(o.n) / 2 + 1:
			_raid(o, pos, 1 + int(o.tier), "Whoever hit the supply boat has come back for the rest")
	if int(o.got) < int(o.n):
		return
	if int(o.left) <= 0:
		g.jobs.fail(o, "nothing of it was left whole")
		return
	_home(o, wi, pos, dt)

func _lights(o: Dictionary, _wi: int, pos: Vector2, dt: float):
	var i := int(o.at)
	if i > 0:
		o.wait = float(o.wait) - dt
		if float(o.wait) <= 0.0:
			o.at = i - 1
			o.got = i - 1
			o.spots[i - 1].st = "wait"
			o.wait = MARK_T[clampi(int(o.tier), 0, 4)]
			_sound("or_crack", o.spots[i - 1].p, 0.7, -10.0)
			_say("The last one went out. They need company: don't dawdle", HARD)
			return
	if pos.distance_to(o.spots[int(o.at)].p) > MARK_R or g.combat.flag_down():
		return
	o.spots[i].st = "done"
	o.at = i + 1
	o.got = i + 1
	o.wait = MARK_T[clampi(int(o.tier), 0, 4)]
	_sound("or_bell", o.spots[i].p, 0.75 + 0.07 * i)
	if int(o.got) >= int(o.n):
		if int(g.festivals.cur().get("n", -1)) == int(o.fest):
			var bits: Array = g.festivals.cur().bits
			for sp in o.spots:
				bits.append([(sp.p as Vector2).x, (sp.p as Vector2).y])
			g.festivals.cur().bits = bits.slice(maxi(0, bits.size() - BITS))
		_say("Every one of them, all the way in. They will see it from the rim", COL[o.fkind])
		_done(o)

func _arrive(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	var live: Array = []
	var c := Vector2.ZERO
	for sp in o.spots:
		if str(sp.st) != "wait":
			continue
		var s: Dictionary = g.combat.find(w, int(sp.ship))
		if s.is_empty() or s.get("disabled", false):
			sp.st = "gone"
			_say("One of them has turned back, badly hit", HARD)
			continue
		sp.p = s.p
		live.append(s)
		c += s.p
	if not live.is_empty():
		c /= live.size()
		o.mid = c
		var calm: bool = not w.warships.any(func(x): return g.combat.foe_of_player(x) and not x.get("disabled", false) and (x.p as Vector2).distance_to(c) < 1500.0)
		for s in live:
			if pos.distance_to(c) < NEAR_R:
				g.combat.fly(s, o.home, dt, 1.5 if calm else 0.75)
			if (s.p as Vector2).distance_to(o.home) < 100.0:
				w.warships.erase(s)
				o.got = int(o.got) + 1
				_sound("or_bell", s.p, 0.9 + 0.08 * int(o.got))
				for sp in o.spots:
					if int(sp.ship) == int(s.id):
						sp.st = "done"
		var along := 1.0 - c.distance_to(o.home) / maxf(1.0, (o.site as Vector2).distance_to(o.home))
		if int(o.wave) < int(o.waves) and along >= float(int(o.wave) + 1) / (int(o.waves) + 1.6):
			o.wave = int(o.wave) + 1
			_raid(o, c, 2 + int(o.tier), "Pirates like a crowd (wave %d of %d)" % [int(o.wave), int(o.waves)], live)
		return
	if int(o.got) >= int(o.need):
		_done(o)
	else:
		g.jobs.fail(o, "too few of them got in")

## Everyone (or everything) aboard: hold at the lights by your dock, or dock.
func _home(o: Dictionary, wi: int, pos: Vector2, dt: float):
	o.full = true
	o.home = port(wi).entry
	if pos.distance_to(o.home) > HOME_R or not _slow(SLOW):
		o.unload = maxf(0.0, float(o.get("unload", 0.0)) - dt)
		return
	o.unload = float(o.get("unload", 0.0)) + dt
	_beam(pos, port(wi).door, COL[o.fkind], dt)
	if float(o.unload) >= HOME_T:
		_deliver(o)

func _deliver(o: Dictionary):
	if str(o.kind) == "ffetch":
		o.reward.credits = g.pay.tidy(float(o.reward.credits) * (0.5 + 0.5 * float(o.left) / float(o.n)))
		_say("%d of %d whole. They are carrying them up by hand" % [int(o.left), int(o.n)], COL[o.fkind])
	else:
		_say("They thanked you, all of them, at the same time", COL[o.fkind])
	_sound("or_ring", Vector2.ZERO)
	_done(o)

func docked(wi: int):
	for o in g.S.contracts.active.duplicate():
		if mine(o) and int(o.planet) == wi and o.get("full", false):
			_deliver(o)

func _done(o: Dictionary):
	g.festivals.did("job", int(o.fest))
	g.economy.complete(o)

func _away(wi: int, p: Vector2, a: float, k: String):
	if not g.smoke:
		gone.append({"wi": wi, "p": p, "a": a, "t": float(g.time), "m": BOAT[k]})

# --------------------------------------------------------- where, what, how

func target(o: Dictionary) -> Dictionary:
	var here: bool = int(o.planet) == int(g.S.current) and o.get("spawned", false)
	var p: Vector2 = o.site
	var label := title(o).to_upper()
	if here:
		var sp := next(o)
		match str(o.kind):
			"fguests", "ffetch":
				if sp.is_empty():
					p = o.home
					label = "BRING THEM TO THE DOCK" if str(o.kind) == "fguests" else "BRING IT TO THE DOCK"
				else:
					p = sp.p
			"flights":
				p = o.spots[mini(int(o.at), o.spots.size() - 1)].p
				label = "NEXT LIGHT  %d/%d" % [int(o.got), int(o.n)]
			"farrive":
				p = o.get("mid", o.site)
				label = "%s: %d OF %d IN" % ["SINGERS" if str(o.fkind) == "song" else "GROWERS", int(o.got), int(o.need)]
	return {"planet": int(o.planet), "p": p, "label": label}

func progress(o: Dictionary) -> float:
	if str(o.kind) == "farrive":
		return clampf(1.0 - (o.get("mid", o.site) as Vector2).distance_to(o.home) / maxf(1.0, (o.site as Vector2).distance_to(o.home)), 0.0, 1.0)
	return clampf(float(o.got) / maxf(1.0, float(o.n)) * (1.0 if str(o.kind) == "flights" else 0.85), 0.0, 1.0)

func steps(o: Dictionary, here: bool, go: String) -> Array:
	var got := int(o.get("got", 0))
	var on: bool = here or got > 0
	match str(o.kind):
		"fguests":
			return [[go, on], ["Hold beside each ship while they climb across  %d/%d" % [got, int(o.n)], got >= int(o.n)], ["Bring them to the dock", false]]
		"ffetch":
			return [[go, on], ["Catch the crates slowly  %d/%d, %d whole" % [got, int(o.n), int(o.left)], got >= int(o.n)], ["Bring them to the dock without a knock", false]]
		"flights":
			return [[go, on], ["Fly the line in and light each mark  %d/%d" % [got, int(o.n)], false]]
	return [[go, on], ["Stay with them to the dock  %d%%" % roundi(progress(o) * 100.0), false], ["Get %d of %d in  %d so far" % [int(o.need), int(o.n), got], got >= int(o.need)]]

# ------------------------------------------------------------------ drawing

func _lamp(v, p: Vector2, song: bool, k: float, i := 0):
	var t: float = g.time
	var q := p + Vector2(0, sin(t * 0.7 + p.x) * 2.5)
	if song:
		v.put("vx_fest_or_float%d" % (i % 3), q, 0.25 * sin(t * 0.4 + p.y), 2.1, Color(0, 0, 0, 1), 6.0)
	else:
		v.put("vx_fest_th_lamp", q, t * 0.12 + p.x, 1.6, Color(0, 0, 0, 1), 4.0)
	if k > 0.0:
		var c: Color = Color(1.0, 0.8, 0.45) if song else Color(1.0, 0.62, 0.75)
		v.add_halo(q, 26.0, 40.0 * k * (0.9 + 0.1 * sin(t * 2.1 + p.x)), Color(c, 0.55 * k), 0.0)

## What the festival puts up in space: a lane of lights out from the dock, those
## you hung, and the boats of people who have come, more as it grows.
func dress(v, wi: int):
	var f = g.festivals
	if f.at_world(wi) == "":
		return
	var d = g.drawer
	var song: bool = str(f.cur().kind) == "song"
	var pt := port(wi)
	var side: Vector2 = (pt.dir as Vector2).orthogonal()
	for i in range(6 + 2 * f.level()):
		for s in [-1.0, 1.0]:
			var p: Vector2 = pt.entry + pt.dir * (i * 95.0 - 40.0) + side * s * (float(pt.hw) + 54.0)
			if d.visible(p, 60.0):
				_lamp(v, p, song, 1.0, i + int(s))
	for b in f.cur().bits:
		var p := Vector2(float(b[0]), float(b[1]))
		if d.visible(p, 60.0):
			_lamp(v, p, song, 1.0, int(b[0]))
	for i in range(2 + 2 * f.level()):
		var p: Vector2 = pt.entry + pt.dir * (150.0 + 130.0 * (i / 2)) + side * (1.0 if i % 2 == 0 else -1.0) * (float(pt.hw) + 210.0 + 34.0 * (i % 3))
		if d.visible(p, 130.0) and not d.behind(p):
			v.put(BOAT[f.cur().kind], p + Vector2(0, 3.0 * sin(g.time * 0.5 + i)), pt.face + 0.25 * sin(i * 2.0), 1.0, Color(0, 0, 0, 1), 0.0, p.y)

func draw_voxel(v, wi: int):
	dress(v, wi)
	var d = g.drawer
	for x in gone.duplicate():
		var u := (float(g.time) - float(x.t)) / 9.0
		if u >= 1.0 or int(x.wi) != wi:
			gone.erase(x)
			continue
		var p: Vector2 = (x.p as Vector2) + Vector2.from_angle(float(x.a)) * 1800.0 * u * u
		if d.visible(p, 120.0):
			v.put(x.m, p, float(x.a), 1.0, Color(0, 0, 0, 1), 0.0, p.y)
	for o in g.S.contracts.active:
		if not mine(o) or int(o.planet) != wi or not o.get("spawned", false):
			continue
		var song := str(o.fkind) == "song"
		for i in range(o.spots.size()):
			var sp: Dictionary = o.spots[i]
			if not d.visible(sp.p, 160.0) or d.behind(sp.p):
				continue
			match str(o.kind):
				"fguests":
					if str(sp.st) == "wait":
						v.put(BOAT[o.fkind], sp.p, float(sp.a) + 0.08 * sin(g.time * 0.4 + i), 1.0, Color(0, 0, 0, 1), 0.0, sp.p.y)
						v.add_light(sp.p, 20.0, 120.0, COL[o.fkind], 0.9)
				"ffetch":
					if str(sp.st) == "wait":
						v.put(CRATE[o.fkind], sp.p, g.time * 0.25 + i, 1.0 if song else 1.6, Color(0, 0, 0, 1), 6.0)
						v.add_light(sp.p, 14.0, 70.0, COL[o.fkind], 0.7)
				"flights":
					_lamp(v, sp.p, song, 1.0 if str(sp.st) == "done" else 0.0, i)

func draw(d, o: Dictionary, col: Color, k: float):
	var me: Vector2 = g.S.player
	var gold: Color = COL[o.fkind]
	if str(o.kind) == "farrive":
		if o.has("mid") and me.distance_to(o.mid) > NEAR_R:
			d.label((o.mid as Vector2) + Vector2(0, -90.0 * k), "THEY ARE WAITING FOR YOU", gold, 11)
		return
	if o.get("full", false):
		var u := clampf(float(o.get("unload", 0.0)) / HOME_T, 0.0, 1.0)
		d.ci.draw_arc(o.home, HOME_R, 0, TAU, 64, Color(gold, 0.5), 1.5 * k)
		if u > 0.0:
			d.ci.draw_arc(o.home, HOME_R, -PI / 2, -PI / 2 + TAU * u, 64, gold, 3.5 * k)
		d.label((o.home as Vector2) + Vector2(0, -HOME_R - 10.0 * k), "HOLD HERE, OR DOCK", gold, 11)
		return
	for i in range(o.get("spots", []).size()):
		var sp: Dictionary = o.spots[i]
		if str(sp.st) != "wait" or not d.visible(sp.p, 300.0):
			continue
		match str(o.kind):
			"fguests":
				var u := float(sp.t) / BOARD_T
				d.ci.draw_arc(sp.p, BOARD_R, 0, TAU, 48, Color(col, 0.5), 1.5 * k)
				if u > 0.0:
					d.ci.draw_arc(sp.p, BOARD_R, -PI / 2, -PI / 2 + TAU * clampf(u, 0.0, 1.0), 48, gold, 3.5 * k)
				d.label((sp.p as Vector2) + Vector2(0, -BOARD_R - 10.0 * k), "RAIDERS TOO CLOSE" if o.get("jam", false) else ("CLIMBING ACROSS" if u > 0.0 else "COME ALONGSIDE"), gold, 11)
			"ffetch":
				var fast: bool = (g.S.velocity as Vector2).length() > CATCH_V
				d.ci.draw_arc(sp.p, CATCH_R, 0, TAU, 32, Color(HARD if fast and me.distance_to(sp.p) < 260.0 else gold, 0.6), 1.5 * k)
				if fast and me.distance_to(sp.p) < 260.0:
					d.label((sp.p as Vector2) + Vector2(0, -CATCH_R - 10.0 * k), "TOO FAST", HARD, 11)
			"flights":
				if i == int(o.at):
					d.ci.draw_arc(sp.p, MARK_R, 0, TAU, 48, Color(gold, 0.8), 2.0 * k)
					if i > 0:
						d.ci.draw_arc(sp.p, MARK_R + 7.0 * k, -PI / 2, -PI / 2 + TAU * clampf(float(o.wait) / MARK_T[clampi(int(o.tier), 0, 4)], 0.0, 1.0), 48, gold, 3.0 * k)
					d.label((sp.p as Vector2) + Vector2(0, -MARK_R - 14.0 * k), "%d OF %d" % [i + 1, int(o.n)], gold, 11)
				elif i == int(o.at) + 1:
					d.ci.draw_arc(sp.p, MARK_R, 0, TAU, 48, Color(gold, 0.25), 1.5 * k)
					d.ci.draw_dashed_line(o.spots[i - 1].p, sp.p, Color(gold, 0.22), 1.5 * k, 14.0 * k)
