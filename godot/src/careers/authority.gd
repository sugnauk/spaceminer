extends RefCounted
## Authorities and laws (galaxy redesign task 6.1): who rules each system and
## what is illegal there. The one place that answers "is this a crime here?"
## (GALAXY_ARCHITECTURE.md: one reader per concept).
##
##  * Data: content.json AUTHORITIES, written by tools/content_law.py. Each
##    authority has a law table (act -> [wanted levels, fine]; [0, 0] is
##    legal), a list of banned goods, and customs and corruption numbers for
##    tasks 6.2 and 6.5.
##  * Who rules a system: its identity's authority (content_identity.py),
##    unless a faction has become its legal sovereign in place of its atlas
##    territory (then that faction's law applies), or nobody rules it and a
##    faction holds it. Task 9.1: it follows the sovereign, not the military
##    holder, so an occupied system keeps its laws until the occupation has
##    lasted long enough to change the sovereign (galaxy_sim.gd).
##    Seeded dev galaxies have no identities: faction holders bring their law,
##    other lawful space falls back to Concord law, the rest has none.
##  * law.gd asks penalty(kind, si) before it records a crime: a legal act is
##    not recorded at all. contraband.gd asks illegal_good(k, si) so a scan
##    only takes what is banned in that system.
##  * Security numbers (task 6.2, GALAXY_BALANCE.md section 2): every system
##    has coverage, crime and customs on 0..100, worked out here from its
##    authority (content_law.py patrol, crime, customs), its infrastructure
##    (staffed station, comms relays, customs checkpoints, highway and lane
##    gates) and the faction sim (the ruling faction's garrison, threat from
##    hostile neighbours), shaded by its region. The label (Secured,
##    Patrolled, Frontier, Lawless) is derived from them, and
##    universe.security() turns it into the old core / frontier / outer key
##    every balance table reads. Inside a system coverage_at() thins with
##    distance from the station planet, the station and the gates.
##    law.gd witnessed() asks coverage_at(), so Clan and Swarm law now bite
##    in their own space. Authorities that do not protect outsiders (Clans,
##    Swarm, syndicate) keep the outer balance key.
##  * Danger to you (task 6.3): danger(si) reads the label through your
##    standing and record (see the section at the end). Map, HUD and the
##    tables that roll trouble for you use it.
##  * Corruption (task 6.5): corruption(si) is how easily its officials
##    take a bribe; careers/smuggling.gd offers one from BRIBE_MIN up.
##  * Arriving in a system under a different authority shows a one-line
##    notice of whose law you are under and what it bans.

var g
var last_key := ""                 # authority of the last system you were in

## faction (galaxy owner / atlas territory) -> its authority
const FACTION_AUTH := {"concord": "concord", "rust": "clans", "vharr": "swarm"}
const ACT_NAMES := {"weapons": "Weapons and violence", "contraband": "Contraband", "mining": "Mining",
	"salvage": "Salvage", "trespass": "Trespass"}
const ACT_GROUPS := {
	"weapons": ["assault", "murder", "police_assault", "police_kill", "piracy", "hunter_kill", "reckless"],
	"contraband": ["contraband", "contraband_heavy", "evade_scan", "bribery", "high"],
	"mining": ["illegal_mining", "restricted_ore"],
	"salvage": ["salvage", "sat_theft"],
	"trespass": ["trespass", "prison_escape"],
}

func _init(game):
	g = game

func connect_bus():
	g.bus.location_entered.connect(_on_enter)

func table() -> Dictionary:
	return g.db.data.get("AUTHORITIES", {})

func get_auth(key: String) -> Dictionary:
	return table().get(key, table().get("none", {}))

## The authority whose law applies in system si.
func key_of(si: int) -> String:
	if si < 0 or si >= g.db.systems.size():
		return "none"
	var o: String = g.galaxy.sovereign(si) if g.get("galaxy") != null else ""
	var terr := str(g.db.systems[si].get("territory", ""))
	# a faction that became sovereign in place of its atlas territory brings its law
	if FACTION_AUTH.has(o) and o != terr:
		return FACTION_AUTH[o]
	var a := str(g.galaxy.identity(si).get("authority", "")) if g.get("galaxy") != null else ""
	if a != "" and a != "none" and table().has(a):
		return a
	# nobody rules it: whoever holds it does
	if FACTION_AUTH.has(o):
		return FACTION_AUTH[o]
	if a == "none":
		return "none"
	# seeded dev galaxy (no identities)
	if FACTION_AUTH.has(terr):
		return FACTION_AUTH[terr]
	return "none" if str(g.db.systems[si].get("archetype", "")) == "frontier" else "concord"

func of(si: int) -> Dictionary:
	return get_auth(key_of(si))

func name_of(si: int) -> String:
	return str(of(si).get("name", "No authority"))

## [wanted levels, fine] for an act in system si; [] when it is legal there
## (or not a crime anyone has a law about).
func penalty(kind: String, si: int) -> Array:
	var p: Array = of(si).get("laws", {}).get(kind, [])
	if p.size() < 2 or (int(p[0]) <= 0 and float(p[1]) <= 0.0):
		return []
	return [int(p[0]), float(p[1])]

func is_crime(kind: String, si: int) -> bool:
	return not penalty(kind, si).is_empty()

func illegal_good(k: String, si: int) -> bool:
	return k in of(si).get("illegal", [])

func illegal_goods(si: int) -> Array:
	return of(si).get("illegal", [])

## "Starsalt, Burnrush and Vharr spawnglass" (contraband.gd names).
func goods_text(si: int) -> String:
	var names: Array = []
	for k in illegal_goods(si):
		names.append(str(g.contraband.GOODS[k].name) if g.get("contraband") != null and g.contraband.GOODS.has(k) else str(k))
	if names.is_empty():
		return "nothing"
	if names.size() == 1:
		return names[0]
	return "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names[-1]]

## "Wanted 1", "Fine 300 CR" or "Legal".
func penalty_text(kind: String, si: int) -> String:
	var p := penalty(kind, si)
	if p.is_empty():
		return "Legal"
	if int(p[0]) > 0:
		return "Wanted %d" % int(p[0])
	return "Fine %s CR" % g.fmt(float(p[1]))

## The law page: [label, text] for each act the Security office lists.
func law_rows(si: int) -> Array:
	var out: Array = []
	var crime_names: Dictionary = g.law.CRIME_NAMES
	for grp in ACT_GROUPS:
		for kind in ACT_GROUPS[grp]:
			if kind in ["police_assault", "police_kill", "contraband_heavy", "prison_escape"]:
				continue    # follow from the rows above; kept off the short list
			var nm := str(crime_names.get(kind, kind))
			if kind == "salvage":
				nm = "Stripping a hulk"
			out.append([nm, penalty_text(kind, si)])
	return out

## One line for the map panel: "Concord law. Bans Starsalt, ..."
func summary(si: int) -> String:
	return "%s. Bans %s." % [name_of(si), goods_text(si)]

func _on_enter(info: Dictionary):
	var wi := int(info.get("wi", g.S.current))
	if wi < 0 or wi >= g.db.planets.size():
		return
	var si: int = g.db.system_of(wi)
	var k := key_of(si)
	if last_key != "" and k != last_key:
		var a := get_auth(k)
		g.notify("You are under %s here. Banned: %s." % [str(a.get("name", "")), goods_text(si)], Color("#7fd3ff"))
	if k != last_key and danger_level(si) == "hostile":
		g.notify("Hostile space for you: %s." % str(danger(si).why), Color(DANGER_COLS.hostile))
	last_key = k

# ------------------------------------------------- security numbers (6.2)

## Label from coverage and crime (GALAXY_BALANCE.md section 2), first match.
const LEVELS := ["secured", "patrolled", "frontier", "lawless"]
const LEVEL_NAMES := {"secured": "Secured", "patrolled": "Patrolled", "frontier": "Frontier", "lawless": "Lawless"}
const LEVEL_KEY := {"secured": "core", "patrolled": "frontier", "frontier": "frontier", "lawless": "outer"}
const SECURED_COV := 70.0
const SECURED_CRIME := 30.0
const PATROLLED_COV := 45.0
const FRONTIER_COV := 15.0
## What adds coverage on top of the authority's patrol (only where it patrols).
const CAPITAL_COV := 15.0       # a faction's capital (stronghold)
const STATION_COV := 10.0       # the staffed main station
const RELAY_COV := 4.0          # each working comms relay in the system
const CHECKPOINT_COV := 3.0     # each customs checkpoint
const GATE_COV := {"highway": 3.0, "lane": 1.0}
const GARRISON_COV := 10.0      # the ruling faction's garrison at full strength
const THREAT_COV := 15.0        # lost when enemies next door match the garrison cap
## What adds crime.
const HIDEOUT_CRIME := 5.0      # each gang hideout or Vharr nest
const HAZARD_CRIME := 20.0      # region hazard 1.0
const THIN_CRIME := 0.25        # per point of coverage under 50
const THREAT_CRIME := 15.0
const OCCUPIED_CRIME := 20.0    # unrest under an occupier, at full loyalty to the old rulers
## Inside a system (coverage_at): other planets keep this share, and coverage
## falls off away from the station and the gates (the patrol lanes).
const OFF_PLANET := 0.7
const LANE_NEAR := 4000.0       # planet spaces are ~60 km across
const LANE_FAR := 12000.0
const OFF_LANE := 0.45

var _sec_cache := {}
var _sec_stamp := []

## Do the patrols here keep a lawful outsider safe? The authority's, or a
## post's own wardens where nobody rules (the Narrows' Toll Line).
func protects(si: int) -> bool:
	var p := post_of(si)
	if p.has("protects"):
		return bool(p.protects)
	return bool(of(si).get("protects", false))

## Drop cached numbers (a relay went down, a test changed the world).
func refresh():
	_sec_cache = {}

## {coverage, crime, customs, base, level, key, protects}: the system's
## security numbers. base is coverage before relays, checkpoints and gates
## (the orbital sites are picked from it, so no loop).
func numbers(si: int) -> Dictionary:
	if si < 0 or si >= g.db.systems.size():
		return {"coverage": 0.0, "crime": 50.0, "customs": 0.0, "base": 0.0, "level": "lawless", "key": "outer", "protects": false}
	var stamp := [Engine.get_process_frames(), float(g.S.get("play_time", 0.0)) if g.S is Dictionary else 0.0]
	if stamp != _sec_stamp:
		_sec_stamp = stamp
		_sec_cache = {}
	if _sec_cache.has(si):
		return _sec_cache[si]
	var b := base_numbers(si)
	var a := of(si)
	var cov: float = b.base
	var crime: float = b.crime
	if float(a.get("patrol", 0.0)) > 0.0 or not post_of(si).is_empty():
		for wi in _planets(si):
			for s in g.universe.sites(wi):
				match str(s.kind):
					"relay":
						if not g.law.relay_down(str(s.id)):
							cov += RELAY_COV
					"checkpoint":
						cov += CHECKPOINT_COV
		if g.get("routes") != null:
			for r in g.routes.touching(si):
				cov += float(GATE_COV.get(g.routes.cls(r), 0.0))
	for wi in _planets(si):
		for s in g.universe.sites(wi):
			if str(s.kind) in ["hideout", "nest"]:
				crime += HIDEOUT_CRIME
	cov = clampf(cov * float(b.region_k), 0.0, 100.0)
	crime = clampf(crime + maxf(0.0, 50.0 - cov) * THIN_CRIME, 0.0, 100.0)
	var out := {"coverage": roundf(cov), "crime": roundf(crime),
		"customs": roundf(float(a.get("customs", 0.0)) * cov),
		"base": roundf(float(b.base) * float(b.region_k)), "protects": protects(si)}
	out.level = level_of(out.coverage, out.crime)
	out.key = "outer" if not out.protects else LEVEL_KEY[out.level]
	_sec_cache[si] = out
	return out

## The fixed part: authority, posts, capital, station and region. Orbital
## sites are picked from this, so they stay the same as the sim moves.
func static_numbers(si: int) -> Dictionary:
	var a := of(si)
	var patrol := float(a.get("patrol", 0.0))
	var post := post_of(si)
	var cov := patrol + float(post.get("cov", 0.0))
	var crime := float(a.get("crime", 50.0)) + float(post.get("crime", 0.0))
	if patrol > 0.0:
		if str(g.db.systems[si].get("archetype", "")) == "stronghold":
			cov += CAPITAL_COV
		cov += STATION_COV
	var mods: Dictionary = g.regions.of_system(si) if g.get("regions") != null else {}
	crime += HAZARD_CRIME * float(mods.get("hazard", 0.0))
	# the Veil hides ships from the police; the Narrows' scanners see further
	var k_reg := lerpf(1.0, float(mods.get("detect", 1.0)), 0.5)
	return {"base": maxf(0.0, cov), "crime": crime, "region_k": k_reg}

## The fixed part plus the faction sim: the ruling faction's garrison, and
## enemies next door.
func base_numbers(si: int) -> Dictionary:
	var out := static_numbers(si)
	var a := of(si)
	var fac := str(a.get("faction", ""))
	var gs = g.get("gsim")
	# task 9.1: an occupied system's police are cut off from their garrison
	# (strength() below is 0 for them) and its people resist the occupier
	if g.get("galaxy") != null and g.galaxy.occupied(si):
		out.crime += OCCUPIED_CRIME * g.galaxy.loyalty(si) / 100.0
	if float(a.get("patrol", 0.0)) <= 0.0 or fac == "" or gs == null:
		return out
	var cap: float = gs.garrison_cap(si)
	var own: float = gs.strength(fac, si)
	if own > 0.0 and cap > 0.0:
		out.base += GARRISON_COV * clampf(own / cap, 0.0, 1.0)
	var th := threat(si, fac)
	if th > 0.0:
		var k := clampf(th / maxf(1.0, cap), 0.0, 1.0)
		out.base = maxf(0.0, float(out.base) - THREAT_COV * k)
		out.crime += THREAT_CRIME * k
	return out

## Hostile strength bearing on a system: garrisons next door and fleets on
## their way, of factions at war with the ruling one.
func threat(si: int, fac: String) -> float:
	var gs = g.gsim
	var st: Dictionary = g.galaxy.state()
	var t := 0.0
	for j in g.db.systems[si].lanes:
		var o := str(st.owner.get(str(j), ""))
		if o != "" and gs.at_war(o, fac):
			t += float(st.strength.get(str(j), 0.0))
	for fl in st.fleets:
		if int(fl.to) == si and gs.at_war(str(fl.fac), fac):
			t += float(fl.strength)
	return t

## A system's own police posts (content_law.py POSTS): {cov, crime, why}.
func post_of(si: int) -> Dictionary:
	return g.db.data.get("SEC_POSTS", {}).get(str(g.db.systems[si].get("key", "")), {})

func _planets(si: int) -> Array:
	return g.galaxy.planets_of(si) if g.get("galaxy") != null else []

static func level_of(cov: float, crime: float) -> String:
	if cov >= SECURED_COV and crime < SECURED_CRIME:
		return "secured"
	if cov >= PATROLLED_COV:
		return "patrolled"
	if cov >= FRONTIER_COV:
		return "frontier"
	return "lawless"

func coverage(si: int) -> float:
	return float(numbers(si).coverage)

func crime(si: int) -> float:
	return float(numbers(si).crime)

func customs(si: int) -> float:
	return float(numbers(si).customs)

## How easily system si's officials look away, 0..1 (content_law.py).
func corruption(si: int) -> float:
	return float(of(si).get("corruption", 0.0))

func level(si: int) -> String:
	return str(numbers(si).level)

func level_name(si: int) -> String:
	return str(LEVEL_NAMES[level(si)])

## The balance key (core / frontier / outer) the old tables read.
func sec_key(si: int) -> String:
	return str(numbers(si).key)

## The key orbital sites are picked by: from the fixed coverage, before the
## sim, relays, checkpoints and gates (those are sites themselves).
func base_key(si: int) -> String:
	var b := static_numbers(si)
	if not protects(si):
		return "outer"
	var cov := float(b.base) * float(b.region_k)
	return LEVEL_KEY[level_of(cov, float(b.crime) + maxf(0.0, 50.0 - cov) * THIN_CRIME)]

## Coverage at a point: full at the station planet's station and gates,
## thinning off the patrol lanes and on the system's other planets.
func coverage_at(wi: int, p: Vector2) -> float:
	var si: int = g.db.system_of(wi)
	var cov := coverage(si)
	if wi != g.universe.station_planet(si):
		cov *= OFF_PLANET
	var t := clampf((lane_dist(wi, p) - LANE_NEAR) / (LANE_FAR - LANE_NEAR), 0.0, 1.0)
	return cov * lerpf(1.0, OFF_LANE, t)

## How far p is from the patrol lanes at planet wi: the station (or the
## planet itself) and, at the station planet, the system's gates.
func lane_dist(wi: int, p: Vector2) -> float:
	var si: int = g.db.system_of(wi)
	var d := INF
	var sp: Array = g.exchange.spots(wi) if g.get("exchange") != null else []
	d = minf(d, p.distance_to(Vector2(sp[0]) if not sp.is_empty() else Vector2(g.rocks.ring(wi).c)))
	if wi == g.universe.station_planet(si) and g.get("gates") != null:
		for gt in g.gates.of_system(si):
			d = minf(d, p.distance_to(Vector2(gt.p)))
	return d

## "Patrolled: coverage 55, crime 40" for panels and the Security office.
func security_text(si: int) -> String:
	var n := numbers(si)
	var t := "%s: coverage %d, crime %d" % [LEVEL_NAMES[n.level], int(n.coverage), int(n.crime)]
	if not n.protects and float(n.coverage) >= FRONTIER_COV:
		t += ". Its patrols guard their own, not outsiders"
	return t

# ------------------------------------------------- danger to you (6.3)

## Security is the system's; danger is yours (GALAXY_DESIGN.md section 4).
## The same four labels, plus Hostile, read through your standing with the
## authority's faction and your record here:
##  * Hostile: you are wanted 2+ here (the police hunt you), or its faction
##    attacks you on sight (Hostile standing; the Swarm always).
##  * Lawless: its patrols do not guard you. Clans and Swarm guard only
##    their own, so their space reads Lawless until you are Friendly with
##    them; then you read their coverage like anyone else's.
##  * otherwise the system's own label, one step worse when its faction
##    is Unfriendly to you or you are wanted 1 (patrols look the other way).
## danger_key() turns it into core / frontier / outer for the tables that
## roll trouble for you (travel events, ambushes, freight interdiction,
## the planner's safest route). universe.security() stays the system's.
const DANGERS := ["secured", "patrolled", "frontier", "lawless", "hostile"]
const DANGER_NAMES := {"secured": "Secured", "patrolled": "Patrolled", "frontier": "Frontier", "lawless": "Lawless", "hostile": "Hostile"}
const DANGER_KEY := {"secured": "core", "patrolled": "frontier", "frontier": "frontier", "lawless": "outer", "hostile": "outer"}
const DANGER_COLS := {"secured": "#5fe0c0", "patrolled": "#6aa8ff", "frontier": "#ffd27a", "lawless": "#ff6a5a", "hostile": "#ff2a4a"}
const HUNTED_WANTED := 2         # the police come for you from this level (traffic.gd)
const GUARDED_RANK := 3          # Friendly: a faction's patrols guard you
const COLD_RANK := 1             # Unfriendly: they look the other way

## The faction behind system si's law ("" for charters, colonies, nobody).
func faction_of(si: int) -> String:
	return str(of(si).get("faction", ""))

## {level, why}: how dangerous system si is to you right now.
func danger(si: int) -> Dictionary:
	if si < 0 or si >= g.db.systems.size():
		return {"level": "lawless", "why": "Nobody is coming to help"}
	var n := numbers(si)
	var fac := faction_of(si)
	var rep = g.get("reputation")
	var fname := str(g.factions.def(fac).get("name", fac)) if fac != "" and g.get("factions") != null else ""
	var w: int = g.law.wanted(si) if g.get("law") != null else 0
	if w >= HUNTED_WANTED:
		return {"level": "hostile", "why": "Wanted %d here: the police hunt you" % w}
	if fac != "" and g.get("combat") != null and g.combat.hostile(fac, "you"):
		return {"level": "hostile", "why": "The %s attack you on sight" % fname}
	var r: int = rep.rank(fac) if fac != "" and rep != null else 2
	var guarded := protects(si) or (fac != "" and r >= GUARDED_RANK)
	if not guarded:
		if fac != "" and float(n.coverage) >= FRONTIER_COV:
			return {"level": "lawless", "why": "The %s guard only their own: be Friendly with them" % fname}
		return {"level": "lawless", "why": "Nobody patrols here"}
	var i := LEVELS.find(str(n.level))
	var why := "The %s guard you as a friend" % fname if not protects(si) else "Patrols cover you"
	if i >= LEVELS.size() - 1:
		why = "Too few patrols to help you"
	elif w == 1:
		i += 1
		why = "Wanted 1 here: patrols won't help you"
	elif fac != "" and r <= COLD_RANK:
		i += 1
		why = "%s are %s to you: patrols look away" % [fname, rep.rank_name(fac)]
	return {"level": LEVELS[mini(i, LEVELS.size() - 1)], "why": why}

func danger_level(si: int) -> String:
	return str(danger(si).level)

func danger_name(si: int) -> String:
	return str(DANGER_NAMES[danger_level(si)])

func danger_col(si: int) -> Color:
	return Color(DANGER_COLS[danger_level(si)])

## core / frontier / outer for the tables that roll trouble for you.
func danger_key(si: int) -> String:
	return str(DANGER_KEY[danger_level(si)])

func danger_key_of_planet(wi: int) -> String:
	return danger_key(g.db.system_of(wi))

## "Secured: Concord law patrols cover you" for panels.
func danger_text(si: int) -> String:
	var d := danger(si)
	return "%s: %s" % [DANGER_NAMES[d.level], d.why]
