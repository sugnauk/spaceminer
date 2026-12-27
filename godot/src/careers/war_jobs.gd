extends RefCounted
## The war room's contracts (mother_desk.gd, the table on a command deck), also
## used by The Hunt (story.gd). Reached as g.wjobs; jobs.gd hands every call
## for these kinds over (mine()), so they track, abandon, pay and save like any
## board job.
##
##   supply   load shells from a barge far out along the harbour lane, then run
##            them in and dock while raiders jump you. The giant's guns help
##            once you are close. Losing your ship loses the shells.
##   scout    find their mothership: three systems to search, and the map stops
##            saying which. Rule out the cold trails, scan her from three
##            sides, then get out of her sky.
##   warbase  on foot inside an enemy war base (stations/warbase_raid.gd):
##            "sabotage" blows up its guns, "listen" copies what its nerves
##            say. You go in through a hatch in its tail, where no gun bears.
##
## The last war's own space mission, `muster`, is careers/muster.gd: calls for it
## are passed on from here.
##
## Job fields: mother (whose harbour, or the war base you go into), mname; foe;
## supply: loaded, t, wave; scout: quarry (her id), cands [{si, st}], phase
## ("search" | "scan" | "run"), spots [{p, t, done}]; warbase: work.
## Their ships carry wjob = the job's id.
## State: S.warjobs = {next: {"fac|kind": play time it is offered again},
## quiet: {war base id: play time its guns are mended}}.

var g
var store_key := "warjobs"

const Portrait := preload("res://src/ui/portrait.gd")
const KINDS := ["supply", "scout", "warbase"]
const NAMES := {"supply": "Mothership supply", "scout": "Find their mothership", "warbase": "War base sabotage"}
const MINUTES := {"supply": 6.0, "scout": 9.0, "warbase": 11.0}
const PAY := 1.2                      # over the same work from the board
const REST := 900.0                   # s of play before the same contract is offered again
const FOE := {"concord": "vharr", "rust": "vharr", "vharr": "concord"}
const FOOT_FOE := {"vharr": "husk", "concord": "guard", "rust": "rust"}
const GOOD := Color("#8fe07a")
const HARD := Color("#ff6a5a")
const COL := Color("#7fd3ff")

const BARGE := Vector2(3900.0, 620.0)  # from the harbour's mouth, out along the lane
const LOAD_R := 130.0
const LOAD_V := 80.0
const LOAD_T := 6.0
const WAVES := [2, 2, 3, 3, 4]
const WAVE_AT := [1.0, 0.68, 0.42, 0.22]    # share of the run still to go when each comes
const COVER_R := 2300.0                # her guns reach this far
const COVER_GAP := 1.5
const COVER_HIT := 0.34                # of a raider's hull and shields

const COLD_R := 1500.0                 # this close to an empty berth tells you she is not there
const SCAN_R := 230.0
const SCAN_T := 4.0
const AWAY := 3700.0                   # this far from her you have got away

const HATCH := Vector2(-1440.0, 0.0)   # from the middle of a war base
const BLIND := 0.93                    # cos of the half angle of the cone behind it no gun covers
const QUIET := 1500.0                  # s of play its guns stay broken
const QUIET_K := 0.9                   # its faction's fleets meanwhile

var cover_t := 0.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"next": {}, "quiet": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func mine(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in KINDS or muster(o)

func muster(o: Dictionary) -> bool:
	return str(o.get("kind", "")) == "muster"

func now() -> float:
	return float(g.S.get("play_time", 0.0))

# ------------------------------------------------------------------ posting

## Who fleet `fac` fights: the side you are at war with, if it is against it.
func foe_for(fac: String) -> String:
	var f: String = g.war.foe()
	return f if f != "" and g.war.ALLIES[f].has(fac) else str(FOE.get(fac, ""))

## The contracts on fac's war table now.
func offers(fac: String) -> Array:
	var out: Array = []
	for kind in KINDS:
		if now() < float(st().next.get(fac + "|" + kind, 0.0)):
			continue
		if g.S.contracts.active.any(func(a): return str(a.kind) == kind and str(a.faction) == fac and not a.has("story")):
			continue
		var o := make(fac, kind)
		if not o.is_empty():
			out.append(o)
	return out

func make(fac: String, kind: String) -> Dictionary:
	var foe := foe_for(fac)
	var c: Dictionary = g.S.contracts
	var tier: int = clampi(g.jobs.tier_open(fac), 0, g.jobs.TOP)
	if fac == "vharr":
		tier = mini(tier, 1)
	var o := {"id": int(c.get("next", 1)), "faction": fac, "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier,
		"foe": foe, "cname": str(NAMES[kind]), "min_ship": 1, "war": true}
	if kind == "supply":
		var m: Dictionary = g.mothers.by_id("ship:" + fac)
		if m.is_empty():
			m = g.mothers.by_id("base:" + fac)
		if m.is_empty():
			return {}
		_at(o, m)
		o.why = "She fires faster than the freighters can carry. %s's guns go quiet without this load." % str(m.name)
		o.text = "Load shells from the supply barge off %s and dock with %s under fire" % [g.jobs.place_name(int(o.planet)), str(m.name)]
	elif kind == "scout":
		var m: Dictionary = g.mothers.by_id("ship:" + foe)
		if m.is_empty():
			return {}
		var cands := places(m, int(o.id))
		if cands.size() < 2:
			return {}
		o.quarry = str(m.id)
		o.qname = str(m.name)
		o.cands = cands
		o.phase = "search"
		o.planet = int(g.universe.station_planet(int(cands[0].si)))
		o.why = "Nobody has seen %s for a day. A fleet that can't find her can't guard against her." % str(m.name)
		o.text = "Find %s. She is at %s" % [str(m.name), _or(cands.map(func(x): return str(g.db.systems[int(x.si)].name)))]
	else:
		var m: Dictionary = g.mothers.by_id("base:" + foe)
		if m.is_empty() or quiet(str(m.id)) or m.get("war", false):
			return {}
		_at(o, m)
		o.work = "sabotage"
		o.why = "%s shells every convoy that passes. It takes one person with charges and quiet boots." % str(m.name)
		o.text = "Slip into %s at %s on foot, plant charges on its guns and get out" % [str(m.name), g.jobs.place_name(int(o.planet))]
	c.next = int(o.id) + 1
	size(o)
	o.site = site(o)
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var reward := {"credits": g.pay.tidy(g.pay.job_pay(tier, float(MINUTES[kind]) * g.jobs.travel_mult(int(o.planet))) * PAY * g.war.pay(o)),
		"items": {}, "rep": (10.0 + top * 2.0) * (1.0 + 0.5 * tier)}
	g.jobs.maybe_blueprint(o, reward)
	o.reward = reward
	g.influence.apply_underdog(o)
	return o

func _at(o: Dictionary, m: Dictionary):
	o.mother = str(m.id)
	o.mname = str(m.name)
	o.planet = int(m.wi)

func _or(a: Array) -> String:
	return str(a[0]) if a.size() == 1 else "%s or %s" % [", ".join(a.slice(0, a.size() - 1)), a[-1]]

## Three systems a mothership might be at, hers among them, in no telling order.
func places(m: Dictionary, sd: int) -> Array:
	var si := int(m.si)
	var pool: Array = []
	var ring: Array = [si]
	var seen := {si: true}
	while pool.size() < 6 and not ring.is_empty():
		var next: Array = []
		for a in ring:
			for b in g.db.systems[int(a)].lanes:
				if seen.has(int(b)):
					continue
				seen[int(b)] = true
				next.append(int(b))
				if not g.db.is_home(int(b)) and int(g.universe.station_planet(int(b))) >= 0:
					pool.append(int(b))
		ring = next
	var r := RandomNumberGenerator.new()
	r.seed = sd * 911 + si
	var out: Array = [{"si": si, "st": "?"}]
	for i in range(mini(2, pool.size())):
		out.append({"si": pool.pop_at(r.randi() % mini(4, pool.size())), "st": "?"})
	for i in range(out.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var x = out[i]
		out[i] = out[j]
		out[j] = x
	return out

## What a job of tier needs (also story.gd's steps).
func size(o: Dictionary):
	match str(o.kind):
		"supply":
			o.wave = 0
			o.waves = WAVES[clampi(int(o.tier), 0, 4)]
			o.loaded = false
			o.t = 0.0
		"scout":
			o.spots = []
		"muster":
			g.muster.size(o)

# -------------------------------------------------------------------- where

## The barge, the empty berth or the hatch: what the job is about at its planet.
func site(o: Dictionary) -> Vector2:
	var wi := int(o.planet)
	match str(o.kind):
		"muster":
			return g.muster.site(o)
		"supply":
			var p := mouth(o) + BARGE
			var rg: Dictionary = g.rocks.ring(wi)
			var r: Vector2 = p - rg.c
			return ((rg.c as Vector2) + r.limit_length(float(rg.out) + g.ship.BORDER_MARGIN - 300.0)).round()
		"warbase":
			return g.mothers.pos(wi, "base") + HATCH
	return g.mothers.pos(wi, "ship")

func mouth(o: Dictionary) -> Vector2:
	var m: Dictionary = g.mothers.by_id(str(o.mother))
	if m.is_empty():
		return o.get("site", Vector2.ZERO)
	if str(m.kind) == "home":
		return g.fermata.port().entry
	m["p"] = g.mothers.pos(int(m.wi), str(m.kind))
	return g.mothers.port(m).entry

## Where a war base can be boarded from outside, and in the blind cone behind it?
func hatch(wi: int) -> Vector2:
	return g.mothers.pos(wi, "base") + HATCH

func blind(m: Dictionary, p: Vector2) -> bool:
	if str(m.kind) != "base":
		return false
	var d: Vector2 = p - (m.p as Vector2)
	return d.x < 0.0 and (d.normalized().dot(Vector2.LEFT) > BLIND or p.distance_to((m.p as Vector2) + HATCH) < 420.0)

## The job's mothership has gone somewhere else (story.follow).
func moved(o: Dictionary):
	o.site = site(o) if mine(o) else g.mothers.pos(int(o.planet), str(o.mother).get_slice(":", 0))
	if str(o.kind) == "supply":
		o.wave = 0
	if str(o.kind) == "warbase" and int(g.ground.active().get("story_job", -1)) == int(o.id):
		g.ground.active().wi = int(o.planet)

## Is a running search the only one who knows where she is? The map, the war
## table and the system window ask before they name her.
func hidden(id: String) -> bool:
	return g.S.contracts.active.any(func(o): return str(o.get("quarry", "")) == id and str(o.phase) == "search")

## She stays put while you look for her or run from her.
func hunted(id: String) -> bool:
	return g.S.contracts.active.any(func(o): return str(o.get("quarry", "")) == id or (str(o.get("kind", "")) == "warbase" and str(o.get("mother", "")) == id))

## Caught looking: she fires on you whatever she thinks of you.
func spying(id: String) -> bool:
	return g.S.contracts.active.any(func(o): return str(o.get("quarry", "")) == id and str(o.phase) == "run")

func quiet(id: String) -> bool:
	return now() < float(st().quiet.get(id, 0.0))

# ------------------------------------------------------------------ on foot

func lock(o: Dictionary) -> String:
	if str(o.get("kind", "")) == "warbase" and not g.ground.active().is_empty():
		return "Finish your on-foot contract first"
	return ""

func on_accept(o: Dictionary):
	if str(o.kind) == "warbase" and not o.has("story"):
		g.ground.st().active = contract(o, str(o.work), [])
		g.ground.armed = true

## The on-foot half of a warbase job (warbase_raid.gd plays it).
func contract(o: Dictionary, job: String, hears: Array) -> Dictionary:
	var fac := str(o.mother).get_slice(":", 1)
	return {"id": "w%d" % int(o.id), "story_job": int(o.id), "type": job, "illegal": false, "foe": str(FOOT_FOE[fac]), "tier": int(o.tier) + 1, "wi": int(o.planet),
		"reward": 0.0, "seed": int(o.id) * 97, "site": str(o.mname), "name": str(o.cname), "desc": str(o.text), "warbase": fac, "hears": hears}

# --------------------------------------------------------------- the jobs

func step(o: Dictionary, wi: int, pos: Vector2, dt: float):
	match str(o.kind):
		"muster":
			g.muster.step(o, wi, pos, dt)
		"supply":
			if int(o.planet) == wi:
				_supply(o, wi, pos, dt)
		"scout":
			_scout(o, wi, pos, dt)
		"warbase":
			if int(o.planet) == wi:
				g.jobs.send_help(o)
				o.spawned = true

func _slow(v: float) -> bool:
	return (g.S.velocity as Vector2).length() < v and not g.combat.flag_down()

func _say(text: String, col: Color):
	if not g.smoke:
		g.notify(text, col)

func _supply(o: Dictionary, wi: int, pos: Vector2, dt: float):
	g.jobs.send_help(o)
	if not o.get("spawned", false):
		o.spawned = true
		o.site = site(o)
		_say("The barge is out past the lane. Stop beside it and take the shells aboard", COL)
	if not bool(o.loaded):
		if pos.distance_to(o.site) < LOAD_R and _slow(LOAD_V):
			o.t = float(o.t) + dt
			if float(o.t) >= LOAD_T:
				o.loaded = true
				o.run = maxf(1.0, pos.distance_to(mouth(o)))
				if not g.smoke:
					g.audio.play("contract", Vector2.ZERO)
				_say("Shells aboard. Now run them in and dock with %s" % str(o.mname), GOOD)
		return
	var left: float = pos.distance_to(mouth(o)) / float(o.get("run", 1.0))
	if int(o.wave) < int(o.waves) and left <= float(WAVE_AT[mini(int(o.wave), WAVE_AT.size() - 1)]):
		_wave(o, wi, pos)
	_cover(o, wi, dt)

func _raider(o: Dictionary, wi: int, cls: String, p: Vector2) -> Dictionary:
	var fac := str(o.foe)
	var s: Dictionary = g.combat.toughen(g.combat.spawn(wi, fac, cls, p) if g.factions.is_ai(fac) else g.combat.spawn_pirate(wi, cls, p), int(o.tier), false)
	s.wjob = int(o.id)
	s.aggro = true
	s.licensed = true
	s.home = p
	return s

## Raiders jump in between you and the harbour.
func _wave(o: Dictionary, wi: int, pos: Vector2):
	g.story.beat(o, int(o.wave))
	o.wave = int(o.wave) + 1
	var to := (mouth(o) - pos).normalized()
	for i in range(2 + int(o.tier) + g.jobs.grudge(o)):
		var side := 1.0 if (i + int(o.wave)) % 2 == 0 else -1.0
		_raider(o, wi, ["fighter", "fighter", "gunship", "corvette"][i % 4], pos + to.rotated(side * (0.35 + 0.22 * i)) * 760.0)
	g.combat.alert("%s raiders want those shells (%d of %d)" % [g.conflicts.who(str(o.foe)), int(o.wave), int(o.waves)], HARD, true, "They want the shells")

## Close in, the giant's own guns pick raiders off you.
func _cover(o: Dictionary, wi: int, dt: float):
	cover_t -= dt
	var m: Dictionary = {}
	for x in g.mothers.here(wi):
		if str(x.id) == str(o.mother):
			m = x
	if cover_t > 0.0 or m.is_empty() or m.war:
		return
	for s in ships(o):
		if (s.p as Vector2).distance_to(m.p) < COVER_R:
			cover_t = COVER_GAP
			if not o.get("covered", false):
				o.covered = true
				g.comms.say(str(m.name), str(m.sub).to_upper(), "We see you, pilot. Keep coming. Our guns have the rest.", g.factions.color(str(m.fac)), false, false, "", Portrait.officer(str(m.fac), str(m.name)))
			g.mothers.shell(m, s.p + Vector2.from_angle(float(s.a)) * 40.0, int(s.id), COVER_HIT)
			return

func ships(o: Dictionary) -> Array:
	var out: Array = []
	for wi in ([int(o.get("planet", -1))] if str(o.kind) != "scout" else o.get("cands", []).map(func(x): return int(g.universe.station_planet(int(x.si))))):
		if g.jobs.world_ok(wi):
			out.append_array((g.S.worlds[wi].get("warships", []) as Array).filter(func(x): return int(x.get("wjob", -1)) == int(o.id)))
	return out

## You have docked with mothership or war base `id` (exchange_dock.gd).
func docked(id: String):
	for o in g.S.contracts.active.duplicate():
		if str(o.kind) == "supply" and str(o.mother) == id and bool(o.loaded):
			g.economy.complete(o)

# ----------------------------------------------------------- finding her

func _scout(o: Dictionary, wi: int, pos: Vector2, dt: float):
	var si: int = g.db.system_of(wi)
	var q: Dictionary = g.mothers.by_id(str(o.quarry))
	if q.is_empty():
		g.jobs.fail(o, "%s is gone" % str(o.qname))
		return
	if str(o.phase) == "run":
		if si != int(q.si) or wi != int(q.wi) or pos.distance_to(g.mothers.pos(int(q.wi), "ship")) > AWAY:
			g.economy.complete(o)
		return
	if str(o.phase) == "search":
		var next := {}
		for c in o.cands:
			if str(c.st) == "?" and (next.is_empty() or int(c.si) == si):
				next = c
		if next.is_empty():
			return
		o.planet = int(g.universe.station_planet(int(next.si)))
		o.site = g.mothers.pos(int(o.planet), "ship")
		if int(o.planet) != wi or pos.distance_to(o.site) > COLD_R + (1900.0 if int(next.si) == int(q.si) else 0.0):
			return
		if int(next.si) != int(q.si):
			next.st = "cold"
			_say("A cold trail. Her engines burned here, and she has gone. Try the next place", COL)
			for i in range(1 + int(o.tier)):
				_raider(o, wi, ["fighter", "gunship"][i % 2], (o.site as Vector2) + Vector2.from_angle(TAU * i / 3.0) * 700.0)
			return
		next.st = "found"
		o.phase = "scan"
		o.spots = sides(o.site, wi).map(func(p): return {"p": p, "t": 0.0, "done": false})
		o.spawned = true
		g.combat.alert("There she is: %s. Scan her from three sides" % str(o.qname), g.factions.color(str(o.foe)), true, "Found her")
		return
	if int(o.planet) != wi:
		return
	for sp in o.spots:
		if bool(sp.done) or pos.distance_to(sp.p) > SCAN_R or g.combat.flag_down():
			continue
		sp.t = float(sp.t) + dt
		if not g.smoke and randf() < dt * 20.0:
			g.add_beam(pos, (o.site as Vector2) + Vector2(randf_range(-900, 900), randf_range(-120, 120)), COL, 1.2, "unit")
		if float(sp.t) < SCAN_T:
			continue
		sp.done = true
		var n: int = o.spots.filter(func(x): return bool(x.done)).size()
		if n < o.spots.size():
			_say("Side %d of %d. She has noticed you" % [n, o.spots.size()], GOOD)
		else:
			o.phase = "run"
			g.combat.alert("You have her measure. Get out of her sky", HARD, true, "Now run")
		for i in range((1 if n < o.spots.size() else 2) + int(o.tier) / 2 + g.jobs.grudge(o)):
			_raider(o, wi, ["fighter", "gunship", "fighter"][i % 3], (o.site as Vector2).move_toward(pos, 700.0) + Vector2(0, 90.0 * i))

## Bow, flank and stern, on the side towards the planet.
func sides(c: Vector2, wi: int) -> Array:
	var inn := signf((g.rocks.ring(wi).c as Vector2).y - c.y)
	return [c + Vector2(1500.0, inn * 620.0), c + Vector2(0.0, inn * 780.0), c + Vector2(-1500.0, inn * 620.0)]

# ------------------------------------------------------------- the ending

## Your ship is gone: the shells with it, and she jumps once she has seen you.
func on_ship_lost():
	for o in g.S.contracts.active.duplicate():
		if str(o.kind) == "supply" and bool(o.loaded):
			g.jobs.fail(o, "the shells went up with your ship")
		elif str(o.kind) == "scout" and str(o.phase) != "search":
			g.jobs.fail(o, "nobody is left to say where she is")

func cleanup(o: Dictionary):
	for s in ships(o):
		for wi in [int(o.planet), int(g.S.current)]:
			(g.S.worlds[wi].get("warships", []) as Array).erase(s)

## Finished: what it did to the war (economy.complete).
func done(o: Dictionary):
	cleanup(o)
	if muster(o):
		return
	if not o.has("story"):
		st().next["%s|%s" % [o.faction, o.kind]] = now() + REST
	var who: String = g.conflicts.who(str(o.faction))
	var si: int = g.db.system_of(int(o.planet))
	match str(o.kind):
		"supply":
			g.news.report("war", "%s takes on shells under fire and every gun aboard is loaded again" % str(o.mname), [si], {"fac": str(o.faction), "mine": true})
		"scout":
			g.influence.weaken(str(o.foe), si, 6.0 + 2.0 * int(o.tier))
			g.news.report("war", "A freelancer finds %s at %s and gets away to tell the %s" % [str(o.qname), g.db.systems[si].name, who], [si], {"fac": str(o.foe), "mine": true})
		"warbase":
			if str(o.get("work", "")) == "sabotage":
				st().quiet[str(o.mother)] = now() + QUIET
				g.influence.weaken(str(o.foe), si, 10.0 + 3.0 * int(o.tier))
				g.news.report("war", "Explosions inside %s. Its guns have gone quiet, and nobody aboard can say who was there" % str(o.mname), [si], {"fac": str(o.foe), "mine": true})

# ------------------------------------------------------- what to do, where

func target(o: Dictionary) -> Dictionary:
	var wi := int(o.planet)
	match str(o.kind):
		"muster":
			return g.muster.target(o)
		"supply":
			if bool(o.loaded):
				return {"planet": wi, "p": mouth(o), "label": "DOCK WITH " + str(o.mname).to_upper()}
			return {"planet": wi, "p": site(o), "label": "SUPPLY BARGE"}
		"scout":
			var here := wi == int(g.S.current)
			if str(o.phase) == "scan" and here:
				var best := {}
				for sp in o.spots:
					if not bool(sp.done) and (best.is_empty() or (g.S.player as Vector2).distance_to(sp.p) < (g.S.player as Vector2).distance_to(best.p)):
						best = sp
				if not best.is_empty():
					return {"planet": wi, "p": best.p, "label": "SCAN HER FROM HERE"}
			if str(o.phase) == "run" and here:
				var c: Vector2 = o.site
				return {"planet": wi, "p": (g.rocks.ring(wi).c as Vector2) + Vector2(0, 300), "label": "GET AWAY  %d m" % int(maxf(0.0, AWAY - (g.S.player as Vector2).distance_to(c)) / 10.0)}
			return {"planet": wi, "p": o.get("site", site(o)), "label": "SEARCH FOR " + str(o.qname).to_upper()}
	return {"planet": wi, "p": hatch(wi), "label": "DRIVE GLANDS" if str(o.mother).ends_with("vharr") else "SERVICE HATCH"}

func progress(o: Dictionary) -> float:
	match str(o.kind):
		"muster":
			return g.muster.progress(o)
		"supply":
			if not bool(o.loaded):
				return 0.4 * float(o.t) / LOAD_T
			return 0.4 + 0.6 * clampf(1.0 - (g.S.player as Vector2).distance_to(mouth(o)) / float(o.get("run", 1.0)), 0.0, 1.0) if int(o.planet) == int(g.S.current) else 0.4
		"scout":
			if str(o.phase) == "run":
				return 0.9
			return 0.3 * o.cands.filter(func(c): return str(c.st) == "cold").size() / float(o.cands.size()) if str(o.phase) == "search" else 0.4 + 0.15 * o.spots.filter(func(s): return bool(s.done)).size()
	return 0.0

func steps(o: Dictionary, here: bool, go: String) -> Array:
	match str(o.kind):
		"muster":
			return g.muster.steps(o, here, go)
		"supply":
			var ld := bool(o.loaded)
			return [[go, here or ld], ["Stop beside the supply barge and load the shells", ld], ["Run them in and dock with %s" % str(o.mname), false]]
		"scout":
			var ph := str(o.phase)
			var cold: Array = o.cands.filter(func(c): return str(c.st) == "cold").map(func(c): return str(g.db.systems[int(c.si)].name))
			var n: int = o.spots.filter(func(s): return bool(s.done)).size()
			return [["Find %s: %s%s" % [str(o.qname), _or(o.cands.filter(func(c): return str(c.st) != "cold").map(func(c): return str(g.db.systems[int(c.si)].name))), ("  (not %s)" % " or ".join(cold)) if not cold.is_empty() else ""], ph != "search"],
				["Scan her from three sides  %d/3" % n, ph == "run"], ["Get out of her sky, or jump", false]]
	return [[go, here], ["Come at %s from behind and board at its tail" % str(o.mname), false],
		["Listen at three nerve knots and get out" if o.get("work", "listen") != "sabotage" else "Plant the charges and get out before they blow", false]]

# ----------------------------------------------------------------- drawing

func draw_voxel(v, wi: int):
	var d = g.drawer
	for o in g.S.contracts.active:
		if not mine(o):
			continue
		match str(o.kind):
			"muster":
				if int(o.planet) == wi:
					g.muster.draw_voxel(v, o)
			"supply":
				if int(o.planet) == wi and d.visible(site(o), 300.0):
					_barge(v, o, site(o))
			"scout":
				for c in o.cands:
					if str(c.st) != "found" and int(g.universe.station_planet(int(c.si))) == wi and int(c.si) != int(g.mothers.by_id(str(o.quarry)).get("si", -1)):
						_trail(v, o, g.mothers.pos(wi, "ship"))
			"warbase":
				if int(o.planet) == wi and d.visible(hatch(wi), 260.0):
					way_in(v, str(o.mother).get_slice(":", 1), hatch(wi))

## The barge, and crates swinging across to your hold.
func _barge(v, o: Dictionary, p: Vector2):
	v.put("vx_%s_hauler" % str(o.faction), p, 0.25, 1.5, Color(0, 0, 0, 1), 0.0, p.y)
	for i in range(3):
		v.put("vx_int_crate_2x2", p + Vector2(-34.0 + 30.0 * i, 26.0), 0.25, 0.9, Color(0, 0, 0, 1), 6.0, p.y + 40.0)
	v.add_light(p + Vector2(0, 30), 40.0, 170.0, Color(1.0, 0.75, 0.4), 0.8)
	if float(o.t) > 0.0 and not bool(o.loaded):
		var me: Vector2 = g.S.player
		for i in range(3):
			var f := fmod(float(o.t) * 0.7 + i / 3.0, 1.0)
			var q := (p + Vector2(0, 20)).lerp(me, f)
			v.put("vx_int_cargo_box", q, f * 2.0 + i, 0.8, Color(0, 0, 0, 1), 10.0 + sin(f * PI) * 40.0, q.y + 60.0)

## Where she was: burnt shells and a wake still glowing.
func _trail(v, o: Dictionary, c: Vector2):
	var glow: Color = g.combat_view.glow(str(o.foe))
	for i in range(9):
		var p := c + Vector2(-900.0 + i * 230.0, sin(i * 1.7) * 90.0)
		if not g.drawer.visible(p, 160.0):
			continue
		var k := 0.35 + 0.65 * i / 9.0
		v.add_light(p, 60.0, 260.0, glow, 0.5 * k * (0.7 + 0.3 * sin(g.time * 1.3 + i)))
		g.vworld._defer_fx("halo", [p, 90.0, glow, 0.16 * k])
		v.put(["vx_tpart_shell_" + str(o.foe), "vx_int_crates"][i % 2], p + Vector2(20, 14), g.time * (0.1 + 0.03 * i) + i, 1.0, Color(0, 0, 0, 1), 0.0, p.y)

## The way into a war base from outside: an open lock in its tail.
func way_in(v, fac: String, p: Vector2):
	var col: Color = g.factions.color(fac)
	v.put("vx_wb_hatch_" + fac, p + Vector2(95, 0), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
	v.add_light(p + Vector2(30, 0), 40.0, 200.0, col.lightened(0.3), 0.6 + 0.4 * sin(g.time * 3.0))

func draw(d, o: Dictionary, col: Color, k: float):
	match str(o.kind):
		"muster":
			g.muster.draw(d, o, k)
		"supply":
			if bool(o.loaded) or not d.visible(site(o), 300.0):
				return
			var p := site(o)
			d.ci.draw_arc(p, LOAD_R, 0, TAU, 48, Color(col, 0.4), 1.5 * k)
			if float(o.t) > 0.0:
				d.ci.draw_arc(p, LOAD_R, -PI / 2, -PI / 2 + TAU * clampf(float(o.t) / LOAD_T, 0.0, 1.0), 48, col, 3.5 * k)
			d.label(p + Vector2(0, -LOAD_R - 10.0 * k), "LOADING  %d%%" % int(100.0 * float(o.t) / LOAD_T) if float(o.t) > 0.0 else "STOP HERE FOR SHELLS", col, 11)
		"scout":
			if str(o.phase) != "scan":
				return
			for sp in o.spots:
				if bool(sp.done) or not d.visible(sp.p, 300.0):
					continue
				d.ci.draw_arc(sp.p, SCAN_R, 0, TAU, 48, Color(col, 0.35), 1.5 * k)
				d.ci.draw_arc(sp.p, SCAN_R, -PI / 2, -PI / 2 + TAU * clampf(float(sp.t) / SCAN_T, 0.0, 1.0), 48, col, 3.5 * k)
				d.label(sp.p + Vector2(0, -SCAN_R - 10.0 * k), "SCANNING  %d%%" % int(100.0 * float(sp.t) / SCAN_T) if float(sp.t) > 0.0 else "SCAN HER FROM HERE", col, 11)
		"warbase":
			blind_side(d.ci, int(o.planet), k)
			var c: Vector2 = g.mothers.pos(int(o.planet), "base")
			if d.visible(c + Vector2.LEFT * 2000.0, 300.0):
				d.label(c + Vector2.LEFT * 2050.0, "ITS GUNS CAN'T SEE THIS SIDE", GOOD, 11)

## The wedge behind a war base that no gun covers.
func blind_side(ci: CanvasItem, wi: int, k: float):
	var c: Vector2 = g.mothers.pos(wi, "base")
	var h := acos(BLIND)
	for sd in [-1.0, 1.0]:
		var dir := Vector2.LEFT.rotated(h * sd)
		for i in range(8):
			ci.draw_line(c + dir * (1500.0 + i * 130.0), c + dir * (1560.0 + i * 130.0), Color(GOOD, 0.4), 2.0 * k)
