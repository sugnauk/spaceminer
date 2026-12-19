extends RefCounted
## Route planner (galaxy redesign 4.4). Reached as g.planner.
##
## Plans the route you plotted on the galaxy map (galaxy.gd plan(): stops in
## order) with a cost profile, using only what you know: routes you know that
## are open and usable by your ship (routes.gd neighbours()), systems on your
## map, and what the map shows about them (security label, region, owner).
##
## Profiles (the edge weight for each route crossed):
##   fastest    fewest routes, slow passages count extra
##   cheapest   drive fuel at the local price plus tolls, in credits
##   safest     security label (6.2 replaces it with numbers), region hazard,
##              known battles, ambush passages
##   quiet      least monitored: core space, highways (customs) and patrolled
##              chokepoints cost most, sensor fog and passages least
## Any profile can also avoid one faction's space (stops still count).
##
## The planned path is then cut into jumps: a jump runs as far along the path
## as the drive fuel in the tank lasts (universe.drive_cost() is the same
## sum), ending at stops you set and at refuel stops (systems that sell drive
## fuel, fuel.gd sells()). A stop with no known route is reached by a direct
## jump drive jump when the drive reaches it, else it is skipped.
##
## galaxy.route() follows the planned path, so jumping along the plan flies
## the profile's route. The chosen profile and avoid faction are saved in the
## galaxy state (plan_mode, plan_avoid).

const ORDER := ["fastest", "cheapest", "safest", "quiet"]
const PROFILES := {
	"fastest": {"name": "Fastest", "short": "Fast", "col": "#ff8fd8", "tip": "Fewest jumps"},
	"cheapest": {"name": "Cheapest", "short": "Cheap", "col": "#ffd23f", "tip": "Least spent on drive fuel and tolls"},
	"safest": {"name": "Safest", "short": "Safe", "col": "#7fb8ff", "tip": "Away from lawless space, hazards and ambush passages"},
	"quiet": {"name": "Least monitored", "short": "Quiet", "col": "#c79bff", "tip": "Away from customs, highways and patrols"},
}
## Factions you can route around (galaxy state owner keys).
const AVOID := ["concord", "rust", "vharr"]
## Danger of entering a system by its security label (safest): the fallback
## where there are no security numbers; sec_risk() reads them (task 6.2).
const SEC_RISK := {"core": 0.1, "frontier": 0.5, "outer": 1.5}
## How watched a system is by its security label (least monitored); sec_watch().
const SEC_WATCH := {"core": 2.0, "frontier": 0.6, "outer": 0.2}
const HIGHWAY_WATCH := 1.0    # customs and toll booths on every highway
const CONTESTED_RISK := 2.0   # a battle you know of in the system
const AMBUSH_RISK := 5.0      # times the passage's ambush chance
const BASE := 0.2             # every route crossed adds a little, so shorter wins ties

var g
var _cache_sig := ""
var _cache := {}
var _cache_s = null

func _init(game):
	g = game

# ---------------------------------------------------------------- settings

func mode() -> String:
	var m := str(g.galaxy.state().get("plan_mode", "fastest"))
	return m if PROFILES.has(m) else "fastest"

func set_mode(m: String):
	if PROFILES.has(m):
		g.galaxy.state().plan_mode = m

func avoid() -> String:
	var f := str(g.galaxy.state().get("plan_avoid", ""))
	return f if AVOID.has(f) else ""

func set_avoid(f: String):
	g.galaxy.state().plan_avoid = f if AVOID.has(f) else ""

func profile_name(m: String) -> String:
	return str(PROFILES.get(m, PROFILES.fastest).name)

func profile_col(m: String) -> Color:
	return Color(str(PROFILES.get(m, PROFILES.fastest).col))

# ----------------------------------------------------------------- weights

func _sec(si: int) -> String:
	return str(g.universe.security(si)) if g.get("universe") != null else "frontier"

## Danger of entering a system from its security numbers: low where patrols
## that protect you cover it, higher with its crime. About 0.1 in a Concord
## capital, 0.4 in the start region, 1.2 to 1.5 in lawless space. Task 6.3:
## whether the patrols protect you is the danger to you (standing, record);
## Hostile space is worst of all.
func sec_risk(si: int) -> float:
	if g.get("authority") == null:
		return float(SEC_RISK.get(_sec(si), 0.5))
	var n: Dictionary = g.authority.numbers(si)
	var d: String = g.authority.danger_level(si)
	if d == "hostile":
		return 2.0
	var prot: float = 0.0 if d == "lawless" else float(n.coverage)
	if g.authority.DANGERS.find(d) > g.authority.DANGERS.find(str(n.level)):
		prot *= 0.6     # patrols look the other way
	return 0.1 + 1.4 * clampf(1.0 - prot / 80.0, 0.0, 1.0) * (0.5 + float(n.crime) / 200.0)

## How watched a system is: whoever patrols it, friendly to you or not.
## 0.2 under Frontier coverage, 2.0 from Secured coverage up.
func sec_watch(si: int) -> float:
	if g.get("authority") == null:
		return float(SEC_WATCH.get(_sec(si), 0.6))
	var c := clampf((float(g.authority.coverage(si)) - 15.0) / 55.0, 0.0, 1.0)
	return 0.2 + 1.8 * c * c

func _faction(si: int) -> String:
	var s: Dictionary = g.galaxy.state()
	return str(s.owner.get(str(si), g.db.systems[si].get("faction", "")))

func _region_mods(si: int) -> Dictionary:
	if g.get("regions") == null:
		return {}
	return g.regions.of_system(si)

## Danger of crossing route r into system b (safest profile).
func risk_of(r: Dictionary, b: int) -> float:
	var v := sec_risk(b)
	v += float(_region_mods(b).get("hazard", 0.0)) * 2.0
	if g.galaxy.state().contested.has(str(b)):
		v += CONTESTED_RISK
	v += float(r.get("ambush", 0.0)) * AMBUSH_RISK
	return v

## How watched crossing route r into system b is (least monitored profile).
func watch_of(r: Dictionary, b: int) -> float:
	var v := sec_watch(b) * float(_region_mods(b).get("detect", 1.0))
	if g.routes.cls(r) == "highway":
		v += HIGHWAY_WATCH
	if bool(r.get("hidden", false)):
		v *= 0.5
	return v

## Drive fuel of crossing route r from a to b on its own.
func fuel_of(r: Dictionary, a: int, b: int) -> float:
	return g.universe.DRIVE_JUMP * g.routes.fuel_mult(r) * g.rfx.jump_fuel(a, b)

## Credits of crossing route r: its fuel at the price where you set out
## (dearest frontier price where none is sold) and its toll.
func credits_of(r: Dictionary, a: int, b: int) -> float:
	var pm: float = g.fuel.price(a) if g.fuel.sells(a) else 1.4
	return fuel_of(r, a, b) * g.universe.DRIVE_PRICE * pm * g.pay.cost_mult() + g.routes.toll(r)

## Edge weight of crossing route r from a to b under a profile.
func weight(r: Dictionary, a: int, b: int, m: String) -> float:
	match m:
		"cheapest":
			return credits_of(r, a, b) + 1.0
		"safest":
			return risk_of(r, b) + BASE
		"quiet":
			return watch_of(r, b) + BASE
	return (1.0 + 0.25 * g.routes.fuel_mult(r)) * float(r.get("slow", 1.0))

# ----------------------------------------------------------------- search

## Cheapest path a -> b (inclusive) under a profile, along usable known
## routes through systems on your map. Systems of the avoided faction are
## skipped unless they are a or b. [] when there is none.
func path(a: int, b: int, m := "fastest", avoid_f := "") -> Array:
	if a == b:
		return [a]
	var n: int = g.db.systems.size()
	var dist := {a: 0.0}
	var prev := {a: -1}
	var done := {}
	while true:
		var u := -1
		var best := INF
		for k in dist:
			if not done.has(k) and float(dist[k]) < best:
				best = float(dist[k])
				u = int(k)
		if u < 0:
			return []
		if u == b:
			break
		done[u] = true
		for v in g.routes.neighbours(u):
			v = int(v)
			if done.has(v) or v < 0 or v >= n:
				continue
			if v != b and g.galaxy.known(v) < 1:
				continue
			if avoid_f != "" and v != b and _faction(v) == avoid_f:
				continue
			var w := best + weight(g.routes.between(u, v), u, v, m)
			if w < float(dist.get(v, INF)):
				dist[v] = w
				prev[v] = u
	var out: Array = [b]
	var c := int(prev[b])
	while c >= 0:
		out.push_front(c)
		c = int(prev[c])
	return out

# ------------------------------------------------------------------- plans

## Plan the plotted route from a system with a profile (defaults: the saved
## mode and avoid faction). Returns
##   path     every system in order, from `from`
##   drive    {index of a leg's start: true} legs flown as direct drive jumps
##   hops     where each jump ends, in order (stops and refuel stops)
##   refuel   systems where the plan tops up drive fuel (may include `from`)
##   skipped  stops with no known route and out of drive range
##   through  no way round the avoided faction's space, so it goes through
##   short    a jump needs more fuel than a full tank or no pump is on the way
##   fuel, toll, credits, risk, watch, legs, jumps
func plan(from: int, stops = null, m := "", avoid_f = null) -> Dictionary:
	if stops == null:
		stops = g.galaxy.plan()
	if m == "":
		m = mode()
	if avoid_f == null:
		avoid_f = avoid()
	var res := {"path": [from], "drive": {}, "hops": [], "refuel": [], "skipped": [], "short": false,
		"fuel": 0.0, "toll": 0.0, "credits": 0.0, "risk": 0.0, "watch": 0.0, "legs": 0, "jumps": 0, "mode": m, "stop_at": {}, "through": false}
	var at := from
	for stop in stops:
		stop = int(stop)
		if stop == at:
			continue
		var leg := path(at, stop, m, str(avoid_f))
		if leg.size() < 2 and str(avoid_f) != "":
			# no way round that faction's space: go through it and say so
			leg = path(at, stop, m, "")
			if leg.size() >= 2:
				res.through = true
		if leg.size() >= 2:
			res.path.append_array(leg.slice(1))
		elif g.routes.drive_lock(at, stop) == "":
			res.drive[res.path.size() - 1] = true
			res.path.append(stop)
		else:
			res.skipped.append(stop)
			continue
		res.stop_at[res.path.size() - 1] = true
		at = stop
	_totals(res)
	_cut(res)
	return res

func _totals(res: Dictionary):
	var p: Array = res.path
	for i in range(p.size() - 1):
		var a := int(p[i])
		var b := int(p[i + 1])
		res.legs += 1
		if res.drive.has(i):
			res.fuel += g.universe.DRIVE_JUMP * g.routes.drive_fuel(a, b) * g.rfx.jump_fuel(a, b)
			res.risk += sec_risk(b)
			res.watch += sec_watch(b) * 0.5
			continue
		var r: Dictionary = g.routes.between(a, b)
		res.fuel += fuel_of(r, a, b)
		res.toll += g.routes.toll(r)
		res.credits += credits_of(r, a, b)
		res.risk += risk_of(r, b)
		res.watch += watch_of(r, b)

## Drive fuel of one jump along the path from index s to e, the way
## universe.drive_cost() charges it (route fuel summed, region multiplier of
## the two ends).
func _jump_fuel(res: Dictionary, s: int, e: int) -> float:
	var p: Array = res.path
	if res.drive.has(s):
		return g.universe.DRIVE_JUMP * g.routes.drive_fuel(int(p[s]), int(p[e])) * g.rfx.jump_fuel(int(p[s]), int(p[e]))
	var m := 0.0
	for i in range(s, e):
		m += g.routes.fuel_mult(g.routes.between(int(p[i]), int(p[i + 1])))
	return g.universe.DRIVE_JUMP * m * g.rfx.jump_fuel(int(p[s]), int(p[e]))

## How far one jump from index s gets on this much fuel: stops and drive
## jumps end a jump; at least one route.
func _reach(res: Dictionary, s: int, fuel: float) -> int:
	var e := s + 1
	if res.drive.has(s):
		return e
	var last: int = res.path.size() - 1
	while e < last and not res.stop_at.has(e) and not res.drive.has(e) and _jump_fuel(res, s, e + 1) <= fuel + 0.001:
		e += 1
	return e

## Cut the path into jumps with the fuel you carry and refuel stops.
func _cut(res: Dictionary):
	var p: Array = res.path
	var last := p.size() - 1
	if last < 1:
		return
	var tank: float = g.universe.DRIVE_TANK
	var fuel: float = g.universe.drive()
	var s := 0
	while s < last:
		# run as far as the tank lasts; stops and drive jumps end a jump
		var e := _reach(res, s, fuel)
		# short of the next stop with a pump here: top up first, since a full
		# tank goes further
		if fuel < tank - 0.5 and g.fuel.sells(int(p[s])) and _reach(res, s, tank) > e:
			res.refuel.append(int(p[s]))
			fuel = tank
			continue
		var need := _jump_fuel(res, s, e)
		if need > fuel + 0.001:
			# can't make even the next route: top up here if fuel is sold
			if fuel < tank - 0.5 and g.fuel.sells(int(p[s])):
				res.refuel.append(int(p[s]))
				fuel = tank
				continue
			res.short = true
			fuel = need
		elif e < last and not res.stop_at.has(e) and not g.fuel.sells(int(p[e])) and fuel - need + 0.001 < _jump_fuel(res, e, e + 1):
			# stopped for fuel somewhere that sells none: stop at the last pump
			for j in range(e - 1, s, -1):
				if g.fuel.sells(int(p[j])):
					e = j
					need = _jump_fuel(res, s, e)
					break
		fuel -= need
		res.hops.append(int(p[e]))
		res.jumps += 1
		s = e

## The current plan from where you are, cached until something it depends
## on changes. m: another profile's plan of the same route.
func current(m := "") -> Dictionary:
	if m == "":
		m = mode()
	var here: int = g.db.system_of(int(g.S.current))
	var gs: Dictionary = g.galaxy.state()
	var sig := str([here, gs.get("plan", []), avoid(), gs.known.hash(), gs.get("passages", {}).hash(),
		gs.get("route_block", {}).hash(), gs.contested.hash(), int(float(g.S.get("play_time", 0.0)) / 30.0),
		roundi(g.universe.drive()), int(g.S.get("hull_id", 0)), g.routes.drive_tier(), g.routes.has_stabiliser()])
	if sig != _cache_sig or not is_same(_cache_s, g.S):
		_cache_sig = sig
		_cache_s = g.S
		_cache = {}
	if not _cache.has(m):
		_cache[m] = plan(here, null, m)
	return _cache[m]

## Every profile's plan of the plotted route from where you are, by key.
func compare() -> Dictionary:
	var out := {}
	for m in ORDER:
		out[m] = current(m)
	return out

## The planned path a -> b when both lie on it in that order and every leg
## is a known route (galaxy.route() follows it). [] otherwise.
func slice(a: int, b: int) -> Array:
	if g.galaxy.plan().is_empty():
		return []
	var res := current()
	var p: Array = res.path
	var i := p.find(a)
	var j := p.find(b, maxi(i, 0))
	if i < 0 or j <= i:
		return []
	for k in range(i, j):
		if res.drive.has(k):
			return []
	return p.slice(i, j + 1)

## Where the next jump of the plan ends (-1 with no plan).
func next_hop() -> int:
	var res := current()
	return int(res.hops[0]) if not res.hops.is_empty() else -1

# ------------------------------------------------------------------- text

static func risk_word(per_leg: float) -> String:
	if per_leg < 0.45:
		return "low"
	if per_leg < 1.2:
		return "medium"
	return "high"

static func watch_word(per_leg: float) -> String:
	if per_leg < 0.6:
		return "light"
	if per_leg < 1.6:
		return "moderate"
	return "heavy"

## One line for the map panel: jumps, fuel, credits, danger, patrols.
func summary(res: Dictionary) -> String:
	if int(res.legs) == 0:
		return "No known route"
	var n := maxi(1, int(res.legs))
	var t := "%d %s, %d fuel" % [int(res.jumps), "jump" if int(res.jumps) == 1 else "jumps", int(ceil(float(res.fuel)))]
	if float(res.toll) > 0.0:
		t += ", %s CR tolls" % g.fmt(float(res.toll))
	t += ", ~%s CR" % g.fmt(roundf(float(res.credits)))
	t += ", risk %s, patrols %s" % [risk_word(float(res.risk) / n), watch_word(float(res.watch) / n)]
	return t

## The refuel stops and warnings of a plan, for the panel ("" when none).
func notes(res: Dictionary) -> String:
	var out: Array = []
	var here: int = int(res.path[0]) if not res.path.is_empty() else -1
	var names: Array = []
	for si in res.refuel:
		names.append("here" if int(si) == here else str(g.db.systems[int(si)].name))
	if not names.is_empty():
		out.append("Refuel: " + ", ".join(names))
	if bool(res.short):
		out.append("Not enough drive fuel on the way: carry fuel cells or hydrogen")
	for si in res.skipped:
		out.append("No known route to " + str(g.db.systems[int(si)].name))
	if bool(res.through):
		out.append("No way round %s space" % _faction_name(avoid()))
	if not res.drive.is_empty():
		out.append("Uses a jump drive jump")
	return ". ".join(out)

func _faction_name(f: String) -> String:
	if f == "" or g.get("factions") == null:
		return f
	return str(g.factions.def(f).get("short", f.capitalize()))
