extends RefCounted
## The procedural galaxy at runtime (stage 6): fog of war, jump
## routes along lanes, system ownership, strategic value, galaxy share,
## and archetype effects.
##
## Generation itself is galaxy_gen.gd (pure and seeded); db.gd holds the
## generated systems. Everything that changes during play is in S.galaxy:
##   seed, size  galaxy the save was started with (kept forever)
##   known       {si: 1 charted | 2 surveyed}; absent = only a star on the map
##   owner       {si: faction key} for generated systems ("" = unclaimed)
##   strength    {si: garrison strength of the owner} (galaxy_sim.gd)
##   fleets      faction fleets moving along lanes (galaxy_sim.gd)
##   contested   {si: {...}} battles between factions (galaxy_sim.gd)
##   salvaged    {si: true} abandoned systems whose derelicts were stripped
##   sov         {si: faction key} legal owner (task 9.1); absent = the holder
##   loyalty     {si: 0..100} the people's loyalty to that sovereign
## Older saves get the block on load (migrate fills missing keys), with the
## default seed, so they see the same galaxy every time.

var g

func _init(game):
	g = game

func state() -> Dictionary:
	if not g.S.has("galaxy") or not g.S.galaxy is Dictionary:
		g.S.galaxy = {}
	var s: Dictionary = g.S.galaxy
	for k in ["known", "owner", "strength", "contested", "salvaged", "sov", "loyalty"]:
		if not s.has(k):
			s[k] = {}
	if not s.has("fleets"):
		s.fleets = []
	# survey probes were removed: any still in flight in an older save land
	# at once (they were already paid for), then the list goes away
	if s.has("probes"):
		for p in s.probes:
			var to := int(p.get("to", -1)) if p is Dictionary else -1
			if to >= 0 and int(s.known.get(str(to), 0)) < 2:
				s.known[str(to)] = 2
		s.erase("probes")
	if not s.has("seed"):
		s.seed = g.db.DEFAULT_GALAXY_SEED
	if not s.has("size"):
		s.size = g.db.GALAXY_SYSTEMS
	if not s.get("init", false):
		_init_state(s)
	return s

## First touch of a save's galaxy: faction home regions, the home cluster
## and its neighbours charted, faction capitals visible as landmarks.
func _init_state(s: Dictionary):
	s.init = true
	for si in range(g.db.systems.size()):
		var sy: Dictionary = g.db.systems[si]
		if g.db.is_home(si):
			s.known[str(si)] = 2
			continue
		if str(sy.faction) != "":
			s.owner[str(si)] = str(sy.faction)
			s.sov[str(si)] = str(sy.faction)
			s.strength[str(si)] = g.gsim.garrison_cap(si) * (0.8 if bool(sy.capital) else 0.5)
		if bool(sy.capital):
			s.known[str(si)] = maxi(1, int(s.known.get(str(si), 0)))
	for si in range(g.db.home_systems):
		if g.progress.system_open(si):
			_chart_neighbours(s, si)
	_chart_neighbours(s, 0)

func sys(si: int) -> Dictionary:
	return g.db.systems[si]

func count() -> int:
	return g.db.systems.size()

# ------------------------------------------------------------------- fog

func known(si: int) -> int:
	return int(state().known.get(str(si), 0))

func reveal(si: int, lvl: int, src := ""):
	var s := state()
	if int(s.known.get(str(si), 0)) < lvl:
		s.known[str(si)] = lvl
		_note(si, src)

## Tell the intel store where a chart came from (careers/intel.gd).
func _note(si: int, src: String):
	if g.get("intel") != null and g.S.has("intel"):
		g.intel.note("chart", si, src)

func _chart_neighbours(s: Dictionary, si: int):
	for j in sys(si).lanes:
		if int(s.known.get(str(j), 0)) < 1:
			s.known[str(j)] = 1
			if s.get("init", false):
				_note(int(j), "nav beacon")

## The player's ship arrived in a system: survey it, chart its neighbours,
## and strip any derelicts in an abandoned system.
func arrive(si: int):
	var s := state()
	if not s.has("visited"):
		s.visited = {}
	if not s.visited.has(str(si)):
		s.visited[str(si)] = true
		if si != 0 and g.get("goals") != null:
			g.goals.on_system()
		if si != 0 and g.get("news") != null:
			g.news.report("discovery", "First visit to %s" % str(sys(si).name), [si], {"hist": true, "mine": true})
	# when your own eyes last saw it (the map's "last update", task 2.5)
	if not s.has("seen"):
		s.seen = {}
	s.seen[str(si)] = float(g.S.get("play_time", 0.0))
	_plan_arrive(si)
	reveal(si, 2, "visit")
	_chart_neighbours(s, si)
	if g.get("routes") != null:
		g.routes.drive_sweep(si)
	if str(sys(si).archetype) == "abandoned" and not s.salvaged.get(str(si), false):
		s.salvaged[str(si)] = true
		var got := salvage_value(si)
		g.earn(float(got.credits))
		for k in got.mats:
			g.S.stock[int(k)] = int(g.S.stock[int(k)]) + int(got.mats[k])
		g.notify("Derelict stations stripped: +%s CR and salvaged parts" % g.fmt(float(got.credits)), Color("#ffce69"))

## What the derelicts of an abandoned system yield on the first visit.
func salvage_value(si: int) -> Dictionary:
	var n := 0
	var rk := 0.0
	for pi in planets_of(si):
		n += int(g.db.planets[pi].get("derelicts", 0))
		rk = maxf(rk, g.db.rank(pi))
	var mats := {}
	var made := [32, 33, 34, 37, 38, 43]       # refined iron, steel, copper wire, electronics, machinery, plating
	for j in range(mini(n, made.size())):
		var k: int = made[(j + si) % made.size()]
		if k < g.db.res_count:
			mats[k] = int(mats.get(k, 0)) + roundi(10 + rk)
	return {"credits": roundf(800.0 * n * pow(rk + 1.0, 1.25) + 100.0 * n + rk * 30.0), "mats": mats}

# --------------------------------------------------------------- planets

func planets_of(si: int) -> Array:
	var sy := sys(si)
	return range(int(sy.first), int(sy.first) + int(sy.count))

func system_of(pi: int) -> int:
	return g.db.system_of(pi)

# ----------------------------------------------------------------- jumps

## There are no jump permits: any system can be jumped to as long as a route
## to it runs through systems on your map, along routes you know that are
## open (routes.gd: blockades, unstable routes). The drive fuel and tolls
## each route costs (universe.gd) are what limit how far one jump goes.
## With no route, a fitted jump drive can jump straight there if it is in
## range (routes.drive_lock, task 4.3).
func jump_lock(si: int) -> String:
	var here := system_of(int(g.S.current))
	if si == here:
		return "You are here"
	if route(here, si, false).is_empty():
		if drive_jump(si):
			return ""
		var r: Dictionary = g.routes.between(here, si)
		if not r.is_empty() and g.routes.lock(r) != "" and g.routes.known(r):
			return g.routes.lock(r)
		if g.routes.drive_tier() > 0:
			return g.routes.drive_lock(here, si)
		return "No known open route: chart closer systems first"
	return ""

## You can get to system si from system `from` (default: where you are):
## along routes you know, or by a direct jump drive jump. Mission boards
## post work only where this holds, so every job's place can be flown to.
func reachable(si: int, from := -1) -> bool:
	if si < 0 or si >= g.db.systems.size():
		return false
	var here := system_of(int(g.S.current))
	if from < 0:
		from = here
	if si == from or route(from, si, false).size() >= 2:
		return true
	return from == here and drive_jump(si)

## A charted planet you can get to from system `from` (default: here).
func reach_open(wi: int, from := -1) -> bool:
	return g.progress.planet_open(wi) and reachable(system_of(wi), from)

## A jump to a system would be a direct jump drive jump: no known open route,
## and the fitted drive reaches it.
func drive_jump(si: int) -> bool:
	var here := system_of(int(g.S.current))
	return si != here and route(here, si, false).is_empty() and g.routes.drive_lock(here, si) == ""

## Contracts stay close to home: at most this many jumps from the board that
## posts them (about two minutes a jump). Story steps go wherever the story is
## (story.gd), and the war room's contracts to the ships they are about
## (war_jobs.gd).
const LOCAL := 2

## Every system at most n jumps from `from` (default: where you are), by the
## rules of route() but not your plotted path: {si: jumps}. A direct jump drive
## jump from where you are counts as one.
func local(from := -1, n := LOCAL) -> Dictionary:
	var here := system_of(int(g.S.current))
	if from < 0:
		from = here
	var out := {from: 0}
	var edge: Array = [from]
	for h in range(1, n + 1):
		var next: Array = []
		for u in edge:
			if int(u) != from and known(int(u)) < 1:
				continue               # nobody charts a way on from there
			for v in g.routes.neighbours(int(u)):
				if not out.has(int(v)):
					out[int(v)] = h
					next.append(int(v))
		edge = next
	if from == here and n > 0 and g.routes.drive_tier() > 0:
		for si in range(g.db.systems.size()):
			if not out.has(si) and drive_jump(si):
				out[si] = 1
	return out

# ---------------------------------------------------------------- routes

## Shortest route a -> b (inclusive) along routes you know that are open
## (routes.gd). only_open: every system on the way must be open (a real jump
## route); otherwise any charted system will do.
func route(a: int, b: int, only_open := true) -> Array:
	if a == b:
		return [a]
	# along your plotted route, jumps fly the planner's path (planner.gd)
	if not only_open and g.get("planner") != null:
		var sl: Array = g.planner.slice(a, b)
		if sl.size() >= 2:
			return sl
	var prev := {a: -1}
	var q: Array = [a]
	var head := 0
	while head < q.size():
		var u: int = q[head]
		head += 1
		for v in g.routes.neighbours(u):
			if prev.has(v):
				continue
			if only_open and not g.progress.system_open(v):
				continue
			if not only_open and known(v) < 1 and v != b:
				continue
			prev[v] = u
			if v == b:
				var out: Array = [b]
				var c := u
				while c >= 0:
					out.push_front(c)
					c = prev[c]
				return out
			q.append(v)
	return []

# ------------------------------------------------------- plotted route

## The route you plotted on the map (task 2.3): stops in order, the last one
## is the destination. Saved in the galaxy state. Reaching a stop drops it
## and every stop before it. The route planner (planner.gd, task 4.4) picks
## the path between stops by profile and adds refuel stops.
func plan() -> Array:
	var s := state()
	if not s.get("plan") is Array:
		s.plan = []
	return s.plan

func plan_dest(si: int):
	state().plan = [si]

## Add a stop at the end (the new destination); a stop already on the route
## moves to the end.
func plan_add(si: int):
	var p := plan()
	p.erase(si)
	p.append(si)

func plan_remove(si: int):
	plan().erase(si)

func plan_clear():
	state().plan = []

## Every system on the plotted route from a system, through each stop in
## turn, along routes you know, by the planner's profile. A stop with no
## known route is skipped (or reached by a jump drive jump in range).
func plan_path(from: int) -> Array:
	var p: Array = g.planner.plan(from).path
	return p if p.size() > 1 else []

## Where the next jump along the plotted route ends: the next stop, or a
## refuel stop on the way (-1 with no route plotted).
func plan_hop() -> int:
	var h: int = g.planner.next_hop()
	return h if h >= 0 else plan_next()

## The next stop to head for, -1 with no route plotted.
func plan_next() -> int:
	var p := plan()
	return int(p[0]) if not p.is_empty() else -1

func _plan_arrive(si: int):
	var p := plan()
	var k := p.find(si)
	if k >= 0:
		state().plan = p.slice(k + 1)

## Seconds of play since you last saw a system yourself, -1 if never.
func seen_age(si: int) -> float:
	var s := state()
	if not s.has("seen") or not s.seen.has(str(si)):
		return -1.0
	return maxf(0.0, float(g.S.get("play_time", 0.0)) - float(s.seen[str(si)]))

func hops(a: int, b: int) -> int:
	var r := route(a, b, false)
	return r.size() - 1 if not r.is_empty() else -1

## Planet a jump into a system lands at: the station planet of a system you
## have not charted yet, otherwise its first planet.
func entry_planet(si: int) -> int:
	if not g.progress.system_open(si) and g.get("universe") != null:
		return int(g.universe.station_planet(si))
	return int(sys(si).first)

## Jump to a system along known lanes. Plays the jump transition (when a scene
## layer exists) and lands at the system's entry planet. Arriving in a system
## you have not been to charts it.
func jump(si: int, pi := -1) -> bool:
	if pi < 0:
		pi = entry_planet(si)
	if pi < 0 or jump_lock(si) != "":
		return false
	# the player's own trips burn drive fuel (universe.gd); tests drive the
	# tunnel directly
	if g.get("universe") != null and not g.smoke:
		return g.universe.go(pi)
	if not g.progress.system_open(si):
		if g.get("explore") != null:
			g.explore.chart(si)
		else:
			g.progress.open_system(si)
	if g.scenes and g.scenes.has_method("jump"):
		return g.scenes.jump(pi)
	return g.travel(pi)

# ------------------------------------------------------------- ownership

## Who holds a system: a faction key, or "" (unclaimed or neutral). Players
## hold no territory: your plots, claims and base stay yours sector by sector
## (player_sector_share()), but the system around them is someone else's.
## The home cluster is Concord space, administered by Concord governors.
func owner(si: int) -> String:
	if g.db.is_home(si):
		var f := str(sys(si).get("faction", ""))
		return f if f != "" else "concord"
	var o := str(state().owner.get(str(si), ""))
	return "" if o == "player" else o

# ----------------------------------------------------------- sovereignty
## Task 9.1: who owns a system by law is not always who holds it. owner()
## above is practical control: the garrison, the gates, the rings and the
## income. sovereign() is the legal owner whose law, stations and culture the
## system keeps. A conquest changes control at once; the sovereign changes
## only once the occupier has held the system long enough to wear the
## people's loyalty to their old rulers down to nothing (galaxy_sim.gd
## sovereignty()). Peaceful claims and your own systems change both at once.

## The legal owner: a faction key, or "".
func sovereign(si: int) -> String:
	var o := owner(si)
	if g.db.is_home(si):
		return o
	var s := state()
	return str(s.sov.get(str(si), o))

## Practical control (the same as owner(), named for readers of 9.1).
func controller(si: int) -> String:
	return owner(si)

## The people's loyalty to their sovereign, 0..100.
func loyalty(si: int) -> float:
	return float(state().loyalty.get(str(si), 100.0))

## Held by a faction that is not its legal owner.
func occupied(si: int) -> bool:
	var c := owner(si)
	var sv := sovereign(si)
	return c != "" and sv != "" and c != sv

## Fraction of ring sectors you own across a system's reached planets.
func player_sector_share(si: int) -> float:
	var tot := 0
	var mine := 0
	for pi in planets_of(si):
		var w: Dictionary = g.S.worlds[pi]
		if w.get("stub", false) or not w.has("sectors"):
			continue
		for sec in w.sectors:
			tot += 1
			if str(sec.owner) == "player":
				mine += 1
	return float(mine) / tot if tot > 0 else 0.0

func protected(si: int) -> bool:
	return bool(sys(si).protected)

func value(si: int) -> float:
	return float(sys(si).value)

## Value-weighted share of the galaxy a faction holds. This is the long-term
## score (galaxy ownership percentage). The home cluster is left out: it is a
## safe Concord start region the war never touches, so it should not tip the
## sim's balance (lead_vs(), influence) towards the Concord.
func share(who: String) -> float:
	var tot := 0.0
	var mine := 0.0
	for si in range(count()):
		if g.db.is_home(si):
			continue
		var v := value(si)
		tot += v
		if owner(si) == who:
			mine += v
	return mine / tot if tot > 0.0 else 0.0

func archetype(si: int) -> String:
	return str(sys(si).archetype)

func archetype_label(si: int) -> String:
	return str(g.db.GalaxyGen.ARCH_INFO.get(archetype(si), {}).get("label", ""))

# ------------------------------------------------------- archetype effects

## Extra sale price at a planet: free ports and junctions pay more.
func sell_bonus(pi: int) -> float:
	match archetype(system_of(pi)):
		"commercial": return 0.10
		"junction": return 0.05
	return 0.0

## Rare-core luck: relic systems are seeded with ancient caches.
func relic_luck(pi: int) -> float:
	return 1.6 if archetype(system_of(pi)) == "relic" else 1.0

## Defender advantage in strategic battles.
func defence_mult(si: int) -> float:
	match archetype(si):
		"chokepoint": return 1.6
		"stronghold": return 2.0
	return 1.0

# ------------------------------------------------------------- exchanges

## Neutral commercial capitals: the centralised NPC exchanges where every
## kind of upgrade is sold. Docking scenes (walkable stations) enter these.
func exchanges() -> Array:
	var out: Array = []
	for si in range(count()):
		if archetype(si) == "commercial":
			out.append(si)
	return out

## Closest exchange by lane jumps from a system (-1 if none).
func nearest_exchange(si: int) -> int:
	var best := -1
	var bd := 1 << 30
	for e in exchanges():
		var d := hops(si, e)
		if d >= 0 and d < bd:
			bd = d
			best = e
	return best

## Where exchange stations stand at a planet (world positions), for docking:
## every planet of a free-port system has one beside its hub, and Terra keeps
## the home cluster's starting trading post so shops are open from minute one.
func exchange_spots(wi: int) -> Array:
	var u = g.get("universe")
	if (u != null and u.has_station(wi)) or wi == 0 or archetype(system_of(wi)) == "commercial":
		return [exchange_centre(wi)]
	return []

## v0.65: the exchange is a great station (exchange_dock.BODY_R across the
## mouths of its docks). It stands off the planet's left side, level with
## the planet's centre and inside the belt, so its south traffic lane ends
## well clear of the ring; your hub sits at the bottom, further out.
const EXCHANGE_SIDE := 0.72    # distance left of the planet / belt inner edge
const EXCHANGE_BELT_GAP := 260.0
var _xc_cache := {}

func exchange_centre(wi: int) -> Vector2:
	if _xc_cache.has(wi):
		return _xc_cache[wi]
	var rg: Dictionary = g.rocks.ring(wi)
	var c0: Vector2 = rg.c
	var lim := float(rg["in"]) - EXCHANGE_BELT_GAP
	var p := Vector2(c0.x - lim * EXCHANGE_SIDE, c0.y).round()
	_xc_cache[wi] = p
	return p

# --------------------------------------------------------------- cultures
## v0.23: every system has a culture, from who runs it. It shows in its
## stations' colours and themes, what its shops carry and charge, the local
## food, how strict the law is and which on-foot contracts are going.
## Capitals (faction capitals and free-port commercial capitals) have the
## capital shopping district: every shop fully stocked.
const CULTURES := {
	"concord": {"name": "Concord Core", "law": "strict", "markup": 1.15, "livery": "sky", "hall": "#d8e4f0",
		"food": "orbit_tea", "illegal": 0.6, "foes": ["guard"], "desc": "Clean white spires, strict law, pricey but safe."},
	"rust": {"name": "Rustbanner Holds", "law": "lax", "markup": 0.85, "livery": "ochre", "hall": "#8a5a32",
		"food": "scrap_stew", "illegal": 1.6, "foes": ["rust", "bandit"], "desc": "Welded-together rust towers. Cheap, loud and lawless."},
	"vharr": {"name": "Vharr Reach", "law": "none", "markup": 1.0, "livery": "violet", "hall": "#5a3a7a",
		"food": "hive_jelly", "illegal": 1.3, "foes": ["husk"], "desc": "Stations grown over with alien resin. Husks haunt the derelicts."},
	"traders": {"name": "Free Port", "law": "normal", "markup": 0.95, "livery": "gold", "hall": "#c9a24a",
		"food": "port_dumplings", "illegal": 1.0, "foes": ["bandit", "guard"], "desc": "Gilded neutral exchanges where everything is for sale."},
	"frontier": {"name": "Frontier", "law": "normal", "markup": 1.0, "livery": "orange", "hall": "#c9a24a",
		"food": "", "illegal": 1.0, "foes": ["bandit", "rust"], "desc": "Working stations at the edge of charted space."},
}

func culture_key(si: int) -> String:
	if si < 0 or si >= count():
		return "frontier"
	if si == 2:
		return "concord"
	if si == 1:
		return "rust"
	if archetype(si) == "commercial":
		return "traders"
	# an occupied system keeps its own culture; the home cluster is Concord
	# space but keeps its frontier settlers' culture and shops
	var o := "" if g.db.is_home(si) else sovereign(si)
	if CULTURES.has(o):
		return o
	var fh := str(sys(si).get("faction", sys(si).get("home_of", "")))
	if CULTURES.has(fh):
		return fh
	return "frontier"

# -------------------------------------------------------------- identity
## Task 5.1: each atlas system's character as data (tools/content_identity.py):
## government, authority, economy, exports, imports, population, landmark,
## flavour, traffic mix, music and ambience. Merchant stock (exports and
## imports), station traffic and the map panel read it. {} for a system
## without one (seeded dev galaxies), and callers fall back to their seeded
## defaults.
func identity(si: int) -> Dictionary:
	if si < 0 or si >= count():
		return {}
	return sys(si).get("identity", {})

## What makes a system recognisable (tasks 5.2-5.6, content_showcase.py):
## named worlds, station name, capital city and maker, landmark model and
## signature contracts. {} for systems not yet showcased and dev galaxies.
func showcase(si: int) -> Dictionary:
	if si < 0 or si >= count():
		return {}
	return sys(si).get("showcase", {})

## The economy line for a system's identity ("" when it has none).
func economy_label(si: int) -> String:
	var k := str(identity(si).get("economy", ""))
	return str(g.db.data.get("ATLAS", {}).get("economies", {}).get(k, ""))

## "4.2 billion", "310 million", "8,000": a population in words.
static func population_text(n: int) -> String:
	if n >= 1_000_000_000:
		return "%s billion" % _short(n / 1.0e9)
	if n >= 1_000_000:
		return "%s million" % _short(n / 1.0e6)
	if n >= 1000:
		return "%d,%03d" % [n / 1000, n % 1000]
	return str(n)

static func _short(v: float) -> String:
	return str(int(v)) if v >= 10.0 or is_equal_approx(v, roundf(v)) else "%.1f" % v

func is_capital(si: int) -> bool:
	if si < 0 or si >= count():
		return false
	# faction and free-port capitals, the Concord core, and your home system
	if g.get("base") != null and g.db.system_of(int(g.base.st().wi)) == si:
		return true
	return bool(sys(si).get("capital", false)) or archetype(si) == "commercial" or si == 2

func culture(si: int) -> Dictionary:
	var k := culture_key(si)
	var c: Dictionary = CULTURES[k].duplicate()
	c["key"] = k
	c["capital"] = is_capital(si)
	var extras: Array = []
	if str(c.food) != "":
		extras.append({"zone": "noodles", "item": {"kind": "food", "key": str(c.food)}})
	match k:
		"concord":
			extras.append({"zone": "armour", "item": {"kind": "torso", "key": "heavy"}})
	c["extras"] = extras
	return c
