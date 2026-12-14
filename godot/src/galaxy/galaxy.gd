extends RefCounted
## The procedural galaxy at runtime (stage 6): fog of war, jump permits and
## routes along lanes, system ownership, strategic value, galaxy share,
## archetype effects and remote surveys.
##
## Generation itself is galaxy_gen.gd (pure and seeded); db.gd holds the
## generated systems. Everything that changes during play is in S.galaxy:
##   seed, size  galaxy the save was started with (kept forever)
##   known       {si: 1 charted | 2 surveyed}; absent = only a star on the map
##   owner       {si: faction key} for generated systems ("" = unclaimed)
##   strength    {si: garrison strength of the owner} (galaxy_sim.gd)
##   fleets      faction fleets moving along lanes (galaxy_sim.gd)
##   contested   {si: {...}} battles between factions (galaxy_sim.gd)
##   probes      remote surveys in flight [{to, eta}]
##   salvaged    {si: true} abandoned systems whose derelicts were stripped
## Older saves get the block on load (migrate fills missing keys), with the
## default seed, so they see the same galaxy every time.

var g

const SURVEY_BASE := 4000.0
const PROBE_SECONDS_PER_JUMP := 25.0

func _init(game):
	g = game

func state() -> Dictionary:
	if not g.S.has("galaxy") or not g.S.galaxy is Dictionary:
		g.S.galaxy = {}
	var s: Dictionary = g.S.galaxy
	for k in ["known", "owner", "strength", "contested", "salvaged"]:
		if not s.has(k):
			s[k] = {}
	for k in ["fleets", "probes"]:
		if not s.has(k):
			s[k] = []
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

func reveal(si: int, lvl: int):
	var s := state()
	if int(s.known.get(str(si), 0)) < lvl:
		s.known[str(si)] = lvl

func _chart_neighbours(s: Dictionary, si: int):
	for j in sys(si).lanes:
		if int(s.known.get(str(j), 0)) < 1:
			s.known[str(j)] = 1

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
	reveal(si, 2)
	_chart_neighbours(s, si)
	if str(sys(si).archetype) == "abandoned" and not s.salvaged.get(str(si), false):
		s.salvaged[str(si)] = true
		var got := salvage_value(si)
		g.earn(float(got.credits))
		for k in got.mats:
			g.S.stock[int(k)] = int(g.S.stock[int(k)]) + int(got.mats[k])
		g.S.rp = float(g.S.rp) + float(got.rp)
		g.notify("Derelict stations stripped: +%s CR, +%d RP and salvaged parts" % [g.fmt(float(got.credits)), int(got.rp)], Color("#ffce69"))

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
	return {"credits": roundf(800.0 * n * pow(rk + 1.0, 1.25)), "rp": roundf(20.0 * n + rk * 6.0), "mats": mats}

# --------------------------------------------------------------- planets

func planets_of(si: int) -> Array:
	var sy := sys(si)
	return range(int(sy.first), int(sy.first) + int(sy.count))

func system_of(pi: int) -> int:
	return g.db.system_of(pi)

# ---------------------------------------------------------- jump permits

## A generated system can be opened once it is charted and a lane leads to
## it from a system you have opened.
func reachable(si: int) -> bool:
	if g.db.is_home(si):
		return true
	for j in sys(si).lanes:
		if g.progress.system_open(int(j)):
			return true
	return false

## Permit price for a generated system: tier-scaled credits plus the
## manufactured goods of the matching home permit. Commercial capitals are
## open ports and junctions are busy and cheap; frontiers are remote.
func permit(si: int) -> Dictionary:
	if g.db.is_home(si):
		return g.db.PERMITS[si]
	var sy := sys(si)
	var r := float(sy.rank)
	var mult: float = {"commercial": 0.3, "junction": 0.8, "frontier": 1.2, "stronghold": 1.5}.get(str(sy.archetype), 1.0)
	if str(sy.archetype) == "commercial":
		# free ports: an open jump licence, credits only
		return {"credits": roundf(15000.0 * pow(1.12, maxf(0.0, r - 6.0)) / 1000.0) * 1000.0, "mats": {}}
	var credits := roundf(40000.0 * pow(1.16, maxf(0.0, r - 6.0)) * mult / 1000.0) * 1000.0
	var tier := clampi(int((r - 3.0) / 6.0) + 1, 1, 4)
	var mats := {}
	var base: Dictionary = g.db.PERMITS[tier].mats
	for k in base:
		mats[k] = maxi(1, roundi(float(base[k]) * mult))
	return {"credits": credits, "mats": mats}

func permit_lock(si: int) -> String:
	if g.progress.system_open(si):
		return "Already open"
	if g.db.is_home(si):
		if int(sys(si).first) > int(g.S.unlocked) - 1:
			return "Chart the previous system's last planet first"
		return ""
	if known(si) < 1:
		return "Not yet charted"
	if not reachable(si):
		return "No lane from a system you have opened"
	return ""

func buy_permit(si: int) -> bool:
	if permit_lock(si) != "":
		return false
	var p := permit(si)
	if not g.industry.pay(float(p.credits), p.mats):
		return false
	g.S.permits[str(si)] = true
	reveal(si, 1)
	g.notify("Jump permit granted: " + str(sys(si).name), Color("#ffd27a"))
	if g.goals:
		g.goals.add_xp(300.0 + float(p.credits) / 60.0)
	g.audio.play("clear", Vector2.ZERO)
	return true

# ---------------------------------------------------------------- routes

## Shortest lane route a -> b (inclusive). only_open: every system on the way
## must be open (a real jump route); otherwise any charted system will do.
func route(a: int, b: int, only_open := true) -> Array:
	if a == b:
		return [a]
	var prev := {a: -1}
	var q: Array = [a]
	var head := 0
	while head < q.size():
		var u: int = q[head]
		head += 1
		for v in sys(u).lanes:
			v = int(v)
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

func hops(a: int, b: int) -> int:
	var r := route(a, b, false)
	return r.size() - 1 if not r.is_empty() else -1

## First planet you may fly to in a system (-1 if none).
func entry_planet(si: int) -> int:
	for pi in planets_of(si):
		if g.progress.planet_open(pi):
			return pi
	return -1

## Jump to a system along open lanes. Plays the jump transition (when a scene
## layer exists) and lands at the system's first open planet.
func jump(si: int, pi := -1) -> bool:
	var here := system_of(int(g.S.current))
	if pi < 0:
		pi = entry_planet(si)
	if pi < 0 or route(here, si).is_empty():
		return false
	# the player's own trips burn drive fuel (universe.gd); tests drive the
	# tunnel directly
	if g.get("universe") != null and not g.smoke:
		return g.universe.go(pi)
	if g.scenes and g.scenes.has_method("jump"):
		return g.scenes.jump(pi)
	return g.travel(pi)

# ------------------------------------------------------------- ownership

## Who holds a system: "player", a faction key, or "" (unclaimed or neutral).
## Home systems are yours once opened; a generated system becomes yours when
## you hold at least half the ring sectors of its reached planets.
func owner(si: int) -> String:
	if g.db.is_home(si):
		# the rework opens the whole home cluster from the start, so being able
		# to fly there no longer means you hold it: Kepler Reach is yours, the
		# rest are yours once you hold half their sectors
		if si == 0:
			return "player"
		return "player" if g.progress.system_open(si) and player_sector_share(si) >= 0.5 else ""
	var s := state()
	var o := str(s.owner.get(str(si), ""))
	if o == "player" or o == "":
		var mine := player_sector_share(si)
		if mine >= 0.5:
			return "player"
	return o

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

## Value-weighted share of the galaxy a faction (or the player) holds. This
## is the long-term score (galaxy ownership percentage).
func share(who: String) -> float:
	var tot := 0.0
	var mine := 0.0
	for si in range(count()):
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

# --------------------------------------------------------------- surveys

func survey_cost(si: int) -> float:
	var d := maxi(1, hops(system_of(int(g.S.current)), si))
	return roundf(SURVEY_BASE * pow(1.0 + float(sys(si).rank) / 10.0, 1.3) * (1.0 + 0.25 * d) / 100.0) * 100.0

func survey_lock(si: int) -> String:
	if known(si) >= 2:
		return "Already surveyed"
	if known(si) < 1:
		return "Not yet charted"
	for p in state().probes:
		if int(p.to) == si:
			return "Probe on its way"
	return ""

## Launch a survey probe: it flies along the lanes and reveals the system's
## planets and resources when it arrives (sim time, so it also lands offline).
func survey(si: int) -> bool:
	if survey_lock(si) != "" or not g.industry.pay(survey_cost(si), {}):
		return false
	var from := system_of(int(g.S.current))
	var d := maxi(1, hops(from, si))
	state().probes.append({"from": from, "to": si, "eta": PROBE_SECONDS_PER_JUMP * d, "total": PROBE_SECONDS_PER_JUMP * d})
	g.notify("Survey probe launched to " + str(sys(si).name), Color("#9fe8ff"))
	return true

func step_probes(dt: float):
	var s := state()
	for p in s.probes.duplicate():
		p.eta = float(p.eta) - dt
		if float(p.eta) <= 0.0:
			s.probes.erase(p)
			reveal(int(p.to), 2)
			if g.get("goals") != null:
				g.goals.on_survey()
			g.notify("Survey complete: " + str(sys(int(p.to)).name), Color("#9fe8ff"))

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

## v0.63: the exchange is a great station (exchange_dock.BODY_R across the
## mouths of its docks), so it stands well off to the west of your hub, out
## over the planet, with its south traffic lane ending just clear of the
## belt's inner edge.
const EXCHANGE_X := -2900.0
const EXCHANGE_BELT_GAP := 260.0
var _xc_cache := {}

func exchange_centre(wi: int) -> Vector2:
	if _xc_cache.has(wi):
		return _xc_cache[wi]
	var rg: Dictionary = g.rocks.ring(wi)
	var c0: Vector2 = rg.c
	var lim := float(rg["in"]) - EXCHANGE_BELT_GAP
	var x := EXCHANGE_X
	var ey: float = c0.y + sqrt(maxf(lim * lim - (x - c0.x) * (x - c0.x), 0.0))
	var reach: float = g.exchange.RING_R + g.exchange.RING_OUT + 354.0 + g.exchange.LANE
	var p := Vector2(x, ey - reach).round()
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
	var o := owner(si)
	if CULTURES.has(o):
		return o
	var fh := str(sys(si).get("faction", sys(si).get("home_of", "")))
	if CULTURES.has(fh):
		return fh
	return "frontier"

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
		"rust":
			extras.append({"zone": "guns", "item": {"kind": "gun", "key": "shotgun"}})
		"concord":
			extras.append({"zone": "armour", "item": {"kind": "torso", "key": "heavy"}})
	c["extras"] = extras
	return c
