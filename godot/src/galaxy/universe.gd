extends RefCounted
## Universe (rework milestone 1): security levels, the two orbital sites at
## every planet, a station in every system, lightspeed travel and drive fuel.
##
## The galaxy, systems and planets already exist (galaxy_gen.gd, db.gd).
## This module adds what the career game needs on top of them:
##  * security(si): "core", "frontier" or "outer" (Outer Rim). Core space has
##    police and checkpoint scans, the Outer Rim has no law at all.
##  * sites(wi): exactly two small orbital sites per planet, seeded, each with
##    its own kind (relay, depot, derelict, hideout...), its own missions and
##    its own defenders. Positions sit in the open space round the ring.
##  * station_planet(si): every system has a station (an exchange you dock at
##    through the hangar) in orbit round its capital planet (v0.48, db.capital_planet).
##  * Lightspeed: inside a system you travel between planets with the drive;
##    between systems you jump. Both burn drive fuel, which is separate from
##    thruster fuel and refills at stations.
##
## State: S.universe (a store, see stores.gd).

var g
var store_key := "universe"

const DRIVE_TANK := 100.0          # drive fuel, every hull
const DRIVE_LIGHTSPEED := 6.0      # per trip to another planet in the system
const DRIVE_JUMP := 22.0           # per lane crossed to another system
const DRIVE_PRICE := 4.0           # credits per unit at a station
const SITE_RANGE := 260.0          # how close counts as "at" a site
## v0.71: Lightspeed is any trip by the drive (a hop inside a planet's
## space, to another planet, or a jump to another system), and every kind
## shares one recharge. Task 4.6 (travel time pass, docs/galaxy/GALAXY_BALANCE.md
## section 1): a trip to another planet now takes its time on the way, a
## spool in flight then a tunnel that grows with the orbits crossed, so the
## recharge is short and mostly runs out during the trip itself.
const LIGHTSPEED_COOLDOWN := 20.0
const TRIP_SPOOL := 6.0            # a trip to another planet winds up in flight first
const TRIP_TUNNEL := 14.0          # then the tunnel takes this...
const TRIP_PER_ORBIT := 10.0       # ...plus this per orbit crossed
const TRIP_MAX := 35.0           # v0.191: the longest trip (Angus: 50 s was too long)

## Orbital site kinds. weight: per security level [core, frontier, outer].
## fac: who holds it ("bandits" = pirate gangs, "vharr", "concord",
## "police", "" = nobody). hostile: its defenders attack on sight.
const SITES := {
	"relay": {"name": "Comms relay", "model": "vx_struct_terminal", "deco": "vx_dec_antenna", "w": [3, 2, 1], "fac": "police", "hostile": false,
		"desc": "Carries crime reports for the system. Knock it out and crimes here go unreported."},
	"survey": {"name": "Survey satellite", "model": "vx_struct_lab", "deco": "vx_dec_antenna", "w": [2, 2, 2], "fac": "", "hostile": false,
		"desc": "An old science platform with sensor logs worth recovering."},
	"depot": {"name": "Mining depot", "model": "vx_struct_depot", "deco": "vx_dec_tanks", "w": [2, 3, 1], "fac": "", "hostile": false,
		"desc": "Claim office and ore drop for the plots round this planet."},
	"derelict": {"name": "Derelict hulk", "model": "vx_wreck_large", "deco": "", "w": [1, 2, 3], "fac": "", "hostile": false,
		"desc": "An abandoned ship section. Salvage, black boxes and sometimes rare tech."},
	"hideout": {"name": "Pirate hideout", "model": "vx_rust_outpost", "deco": "vx_dec_crates", "w": [0, 2, 4], "fac": "bandits", "hostile": true,
		"desc": "A hollowed rock where a pirate gang runs a drug lab. Turrets and raiders guard it."},
	"research": {"name": "Research platform", "model": "vx_concord_outpost", "deco": "vx_dec_radiator", "w": [3, 1, 0], "fac": "concord", "hostile": false,
		"desc": "A Concord science post. Escorts, samples and relic leads."},
	"fuel": {"name": "Fuel stop", "model": "vx_struct_power", "deco": "vx_dec_tanks", "w": [2, 2, 2], "fac": "", "hostile": false,
		"desc": "Unmanned service platform: drive fuel and thruster fuel at a markup."},
	"nest": {"name": "Vharr nest", "model": "vx_vharr_outpost", "deco": "", "w": [0, 1, 2], "fac": "vharr", "hostile": true,
		"desc": "Alien growth seeded on a moonlet. The swarm defends it."},
	"checkpoint": {"name": "Customs checkpoint", "model": "vx_struct_beacon", "deco": "vx_dec_pdturret_base", "w": [3, 1, 0], "fac": "police", "hostile": false,
		"desc": "Faction scanner buoy. Ships passing close are scanned for contraband."},
}
const SEC_NAMES := {"core": "Secured", "frontier": "Patrolled", "outer": "Lawless"}
const SEC_COLORS := {"core": Color("#7fd3ff"), "frontier": Color("#ffd27a"), "outer": Color("#ff7a5a")}
## The home cluster's security (Kepler Reach, Ember Verge, Glacier Drift,
## Aurora Expanse, Eidolon Rift): you start on the Frontier, the Concord holds
## Glacier Drift, the Clans and the Vharr make the rest lawless.
const HOME_SECURITY := ["frontier", "outer", "core", "outer", "frontier"]

var site_cache := {}       # wi -> Array of site dictionaries (positions are seeded)

func _init(game):
	g = game
	trip_spool = not g.smoke

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"drive": DRIVE_TANK, "sites": {}, "trips": 0, "home_open": false}

## Older saves: the whole home cluster opens (the rework starts you with five
## systems), and the drive starts full.
func store_migrate(s: Dictionary, from_version: int):
	if from_version < 7:
		open_home(s)

func st() -> Dictionary:
	return g.stores.section(self)

## Every planet of the home cluster is open from the start: no clearance
## gate, no jump permits. (S.unlocked stays: it now records how far into the
## cluster you have flown, which older systems use to scale prices.)
func open_home(s: Dictionary):
	if not s.has("open_systems") or not s.open_systems is Dictionary:
		s.open_systems = {}
	for si in range(g.db.systems.size()):
		if g.db.is_home(si):
			s.open_systems[str(si)] = true
	if s.has(store_key):
		s[store_key].home_open = true

# --------------------------------------------------------------- security

## Task 6.2: security is worked out from local numbers (authority.gd
## numbers(): coverage, crime, customs) and this is the derived balance key
## every table reads: Secured is core, Patrolled and Frontier are frontier,
## Lawless (or an authority that does not protect outsiders) is outer.
func security(si: int) -> String:
	if g.get("authority") != null:
		return g.authority.sec_key(si)
	return _fallback_security(si)

## Before the authority module exists (early startup only).
func _fallback_security(si: int) -> String:
	if g.db.is_home(si):
		return HOME_SECURITY[si % HOME_SECURITY.size()]
	var arch: String = g.galaxy.archetype(si)
	var own: String = g.galaxy.owner(si)
	if own == "concord" or arch == "commercial":
		return "core"
	if own == "rust" or own == "rustbanner" or own == "vharr" or arch == "frontier":
		return "outer"
	return "frontier"

## v0.60 mission difficulty by place: the band of tiers (tiers.gd, 0 Easy ..
## 4 Elite) that missions in a system are posted at, from its security and
## how far it lies from the home cluster. With no jump permits this is what
## tells you where the safe and the dangerous space is: the home cluster
## posts Easy to Hard work, core space Easy and Standard, the Frontier
## Standard to Veteran, and the far Outer Rim and faction strongholds
## Veteran and Elite. x = easiest tier, y = hardest.
func mission_band(si: int) -> Vector2i:
	var sec := security(si)
	if g.db.is_home(si):
		return Vector2i(1, 2) if sec == "outer" else Vector2i(0, 1)
	var sy: Dictionary = g.db.systems[si]
	var far := int(sy.get("tier", 1)) >= 3
	var hi := 2
	match sec:
		"core":
			hi = 2 if int(sy.get("tier", 1)) >= 4 else 1
		"outer":
			hi = 4 if far or str(sy.get("archetype", "")) == "stronghold" or bool(sy.get("capital", false)) else 3
		_:
			hi = 3 if far else 2
	return Vector2i(hi - 1, hi)

func mission_band_of_planet(wi: int) -> Vector2i:
	return mission_band(g.db.system_of(wi))

## Fit a 0-based tier into a system's band.
func fit_tier(tier: int, si: int) -> int:
	var b := mission_band(si)
	return clampi(tier, b.x, b.y)

## "Easy to Standard" for maps and cards.
func band_text(si: int) -> String:
	var b := mission_band(si)
	var tn = preload("res://src/careers/tiers.gd")
	return tn.name_of(b.x) if b.x == b.y else "%s to %s" % [tn.name_of(b.x), tn.name_of(b.y)]

## The lowest-index system with that security, -1 if none (tests, dev).
func first_of_security(sec: String) -> int:
	for si in range(g.db.systems.size()):
		if security(si) == sec:
			return si
	return -1

func security_of_planet(wi: int) -> String:
	return security(g.db.system_of(wi))

## "Secured", "Patrolled", "Frontier" or "Lawless" (task 6.2 label).
func security_name(si: int) -> String:
	if g.get("authority") != null:
		return g.authority.level_name(si)
	return SEC_NAMES[security(si)]

func lawful(si: int) -> bool:
	return security(si) != "outer"

# ---------------------------------------------------------------- stations

## The planet that holds a system's station. Terra keeps the home station;
## free ports keep theirs; every other system's station is on its first
## planet.
func station_planet(si: int) -> int:
	return g.db.capital_planet(si)

## v0.48: stations moved to the capital planets; a base set up before that
## (beside a system's first planet) keeps its trading post.
func has_station(wi: int) -> bool:
	if wi == 0 or station_planet(g.db.system_of(wi)) == wi:
		return true
	return g.get("base") != null and g.base.st().get("chosen", false) and g.base.base_wi() == wi

## What kind of station it is, by security: a Core station has a full hangar,
## showroom and outfitter; a Frontier station a general store and refinery;
## an Outer Rim station a fence and a black market.
func station_kind(si: int) -> String:
	match security(si):
		"core": return "core"
		"outer": return "outer"
	return "frontier"

func station_name(si: int) -> String:
	var own := str(g.galaxy.showcase(si).get("station", "")) if g.get("galaxy") != null else ""
	if own != "":
		return own
	var base := str(g.db.systems[si].name).split(" ")[0]
	match station_kind(si):
		"core": return base + " Exchange"
		"outer": return base + " Freeport"
	return base + " Station"

# ------------------------------------------------------------ outlaw port

## v0.93 Gallows Rock: the one outlaw port, a hollowed rock past the belt of
## a lawless system's station planet, where the Back Room's illegal work is
## posted (main stations have no Back Room any more). The atlas tags its
## system (Outlaw Port, shown as Gallows Rock) with `outlaw_port: true`; a
## seeded dev galaxy falls back to Ember Verge.
const OUTLAW_NAME := "Gallows Rock"
const OUTLAW_HOME := 1            # home cluster index of Ember Verge

func outlaw_si() -> int:
	var now := Vector2i(g.db.galaxy_seed, g.db.systems.size())
	if _outlaw_of != now:
		_outlaw_of = now
		_outlaw = _find_outlaw()
	return _outlaw

func _find_outlaw() -> int:
	for si in range(g.db.systems.size()):
		if bool(g.db.systems[si].get("outlaw_port", false)):
			return si
	return OUTLAW_HOME if g.db.systems.size() > OUTLAW_HOME else 0

var _outlaw := 0
var _outlaw_of := Vector2i(-1, -1)      # the galaxy it was looked for in: reset it after moving the tag

## The planet whose space holds the outlaw port.
func outlaw_wi() -> int:
	return station_planet(outlaw_si())

## Where the outlaw port stands in that planet's space: out past the far
## side of the belt from the exchange, clear of the rocks.
func outlaw_pos(wi: int) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	return ((rg.c as Vector2) + Vector2.from_angle(-0.3) * (float(rg.out) + 900.0)).round()

## "Gallows Rock, Ember Verge": for cards and hints.
func outlaw_where() -> String:
	var sn := str(g.db.systems[outlaw_si()].name)
	return OUTLAW_NAME if sn == OUTLAW_NAME else "%s, %s" % [OUTLAW_NAME, sn]

# ------------------------------------------------------------------- sites

## The planet's two orbital sites: [{id, kind, name, p, fac, hostile}].
func sites(wi: int) -> Array:
	if site_cache.has(wi):
		return site_cache[wi]
	var si: int = g.db.system_of(wi)
	# picked from coverage before relays and checkpoints (they are sites)
	var sec: String = g.authority.base_key(si) if g.get("authority") != null else _fallback_security(si)
	var col: int = ["core", "frontier", "outer"].find(sec)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(g.db.planets[wi].get("seed", wi * 7919)) * 31 + 4049
	var kinds: Array = []
	# no fuel stops where no drive fuel is sold (the Eastern Gulf)
	var dry: bool = not g.fuel.sells(si)
	var taken: Array = ["fuel"] if dry else []
	while kinds.size() < 2:
		var k := _pick(rng, col, kinds + taken)
		kinds.append(k)
	# remote depots: the last pumps before a long haul (fuel.gd DEPOTS)
	if not dry and g.fuel.is_depot(si) and wi == station_planet(si) and not kinds.has("fuel"):
		kinds[1] = "fuel"
	var rg: Dictionary = g.rocks.ring(wi)
	var out: Array = []
	var a0 := rng.randf() * TAU
	for i in range(2):
		var k: String = kinds[i]
		# opposite sides of the planet, in the open space past the ring, never
		# on the station's side (the station sits by the ring's near edge)
		var a := a0 + PI * i + rng.randf_range(-0.5, 0.5)
		var rad := float(rg.out) + rng.randf_range(1200.0, 2600.0)   # 420..900 before v0.65
		var p: Vector2 = (rg.c + Vector2.from_angle(a) * rad).round()
		var d: Dictionary = SITES[k]
		var tag := "%s-%d" % [String.chr(65 + rng.randi() % 26), 1 + rng.randi() % 9]
		out.append({"id": "%d:%d" % [wi, i], "kind": k, "wi": wi, "name": str(d.name) + " " + tag, "p": p,
			"fac": str(d.fac), "hostile": bool(d.hostile)})
	site_cache[wi] = out
	return out

func _pick(rng: RandomNumberGenerator, col: int, taken: Array) -> String:
	var total := 0
	for k in SITES:
		if not taken.has(k):
			total += int(SITES[k].w[col])
	var r := rng.randi() % maxi(1, total)
	for k in SITES:
		if taken.has(k):
			continue
		r -= int(SITES[k].w[col])
		if r < 0:
			return k
	return "survey"

func site(id: String) -> Dictionary:
	var parts := id.split(":")
	if parts.size() != 2:
		return {}
	var wi := int(parts[0])
	if wi < 0 or wi >= g.db.planets.size():
		return {}
	for s in sites(wi):
		if s.id == id:
			return s
	return {}

## Saved state of a site: {visited, cleared_t, ...}.
func site_state(id: String) -> Dictionary:
	var all: Dictionary = st().sites
	if not all.has(id):
		all[id] = {"visited": false, "cleared_t": -1.0}
	return all[id]

## The site the player is at right now, or {}.
func site_here() -> Dictionary:
	for s in sites(int(g.S.current)):
		if (g.S.player as Vector2).distance_to(s.p) < SITE_RANGE:
			return s
	return {}

var pump_t := 0.0

## Called every sim step (cheap: two distance checks).
func step(dt: float):
	_step_spool(dt)
	g.gates.step(dt)
	g.landmarks.step(dt)
	g.mothers.step(dt)
	g.dens.step(dt)
	g.fermata.step(dt)
	g.yards.step(dt)
	g.casino.space.step(dt)
	g.entrances.step(dt)
	pump_t += dt
	if pump_t >= 1.0:
		pump_t = 0.0
		# a fitted jump drive sweeps the system you are in (routes.gd, 4.3)
		for r in g.routes.drive_sweep(g.db.system_of(int(g.S.current))):
			g.notify("Jump drive found a hidden passage: " + g.routes.route_name(r), Color("#c79bff"))
		var mk := near_pump()
		if mk > 0.0 and drive() < DRIVE_TANK - 0.5:
			var spent := refuel_drive(mk)
			if spent > 0.0 and drive() >= DRIVE_TANK - 0.5:
				g.notify("Drive fuel topped up (₢%s)" % g.fmt(spent), Color("#9fe8ff"))
	var s := site_here()
	if not s.is_empty():
		var ss := site_state(s.id)
		if not ss.visited:
			ss.visited = true
			g.notify("Arrived at " + str(s.name) + ": " + str(SITES[s.kind].desc), SEC_COLORS[security_of_planet(int(s.wi))])
			if g.bus:
				g.bus.emit_event("location_entered", {"wi": int(s.wi), "site": s.id, "how": "fly"})

# ------------------------------------------------------------ drive fuel

func drive() -> float:
	return float(st().drive)

func drive_cost(to_wi: int) -> float:
	var here: int = g.db.system_of(int(g.S.current))
	var there: int = g.db.system_of(to_wi)
	if here == there:
		return DRIVE_LIGHTSPEED
	# each route on the way burns its own share (routes.gd: highways less,
	# passages more)
	var path: Array = g.galaxy.route(here, there, false)
	if path.size() < 2:
		# no route: a direct jump drive jump (routes.gd, task 4.3)
		if g.routes.drive_lock(here, there) == "":
			return DRIVE_JUMP * g.routes.drive_fuel(here, there) * g.rfx.jump_fuel(here, there)
		return DRIVE_JUMP
	# a region's fuel multiplier (the Eastern Gulf, the Maelstrom) applies to
	# jumps into or out of it (region_fx.gd)
	return DRIVE_JUMP * float(g.routes.path_cost(path).fuel) * g.rfx.jump_fuel(here, there)

## Tolls (CR) on the routes of a jump to a planet's system (0 inside a system).
func toll_cost(to_wi: int) -> float:
	var here: int = g.db.system_of(int(g.S.current))
	var there: int = g.db.system_of(to_wi)
	if here == there:
		return 0.0
	return float(g.routes.path_cost(g.galaxy.route(here, there, false)).toll)

## Seconds until the lightspeed drive has recharged (0 = ready).
func cooldown() -> float:
	return maxf(0.0, float(st().get("ls_ready", 0.0)) - float(g.S.play_time))

func start_cooldown():
	st().ls_ready = float(g.S.play_time) + LIGHTSPEED_COOLDOWN

func cooldown_text() -> String:
	var s := int(ceil(cooldown()))
	return "Lightspeed recharging (%d:%02d)" % [s / 60, s % 60]

## Why a trip cannot start ("" when it can).
func travel_lock(to_wi: int) -> String:
	if to_wi == int(g.S.current):
		return "You are here"
	if cooldown() > 0.0 and (g.get("gates") == null or g.db.system_of(to_wi) == g.db.system_of(int(g.S.current)) or g.gates.first_gate(g.db.system_of(to_wi)).is_empty()):
		return cooldown_text()
	if g.get("law") != null and g.law.in_prison():
		return "You are serving time in %s" % str(g.law.house().name)
	if g.get("pilot") != null and g.pilot.claim_pending():
		return "Waiting on your insurance claim"
	if g.get("travel_events") != null and g.travel_events.amb.snared():
		return "A snare ship is holding your drive"
	# a gated first leg leaves from its jump gate (gates.gd, task 4.2): the
	# gate powers the jump, so only a hop to the gate needs the recharge
	if g.db.system_of(to_wi) != g.db.system_of(int(g.S.current)) and g.get("gates") != null:
		var gt: Dictionary = g.gates.first_gate(g.db.system_of(to_wi))
		if not gt.is_empty():
			return g.gates.trip_lock(gt)
	# no jump permits: any system on a known lane route can be reached
	if g.db.system_of(to_wi) != g.db.system_of(int(g.S.current)):
		var lock: String = g.galaxy.jump_lock(g.db.system_of(to_wi))
		if lock != "":
			return lock
	if drive() + 0.001 < drive_cost(to_wi):
		return "Not enough drive fuel (%d needed)" % int(ceil(drive_cost(to_wi)))
	var tl := toll_cost(to_wi)
	if tl > 0.0 and float(g.S.credits) + 0.001 < tl:
		return "Can't pay the highway toll (₢%s)" % g.fmt(tl)
	return ""

## Travel to a planet the way the player does: lightspeed inside the system,
## a jump through the tunnel to another system. Checks and burns drive fuel.
## A direct jump drive jump spools first (spool_left()), then goes.
func go(to_wi: int, spooled := false) -> bool:
	# jump gates (gates.gd, task 4.2): a gated first leg heads for its gate;
	# ungated legs that run on into a gate stop in the system before it
	if g.get("gates") != null and g.db.system_of(to_wi) != g.db.system_of(int(g.S.current)) and not spooled:
		var gt: Dictionary = g.gates.first_gate(g.db.system_of(to_wi))
		if not gt.is_empty():
			if travel_lock(to_wi) != "":
				g.notify(travel_lock(to_wi), Color("#ff8a4a"))
				return false
			return g.gates.begin_trip(to_wi, gt)
		var stop: int = g.gates.stop_before_gate(g.db.system_of(to_wi))
		if stop >= 0 and travel_lock(stop) == "":
			g.gates.trip = {"dest": to_wi, "s": g.S}
			to_wi = stop
	if travel_lock(to_wi) != "":
		g.notify(travel_lock(to_wi), Color("#ff8a4a"))
		return false
	var same: bool = g.db.system_of(to_wi) == g.db.system_of(int(g.S.current))
	var drive_j: bool = not same and g.galaxy.drive_jump(g.db.system_of(to_wi))
	if drive_j and not spooled and g.routes.spool_time() > 0.0:
		spool = {"wi": to_wi, "left": g.routes.spool_time(), "s": g.S, "what": "Jump drive"}
		g.notify("Jump drive spooling (%d s)" % int(ceil(g.routes.spool_time())), Color("#c79bff"))
		return true
	if same and not spooled and trip_spool:
		spool = {"wi": to_wi, "left": TRIP_SPOOL, "s": g.S, "what": "Lightspeed"}
		g.notify("Lightspeed spooling for %s (%d s), trip %d s" % [str(g.db.planets[to_wi].name), int(TRIP_SPOOL), int(trip_tunnel(to_wi))], Color("#9fe8ff"))
		return true
	var legs: Array = [] if same or drive_j else g.routes.path_cost(g.galaxy.route(g.db.system_of(int(g.S.current)), g.db.system_of(to_wi), false)).legs
	# an uncharted system next to one you know: jumping in charts it
	if not g.progress.planet_open(to_wi) and g.get("explore") != null:
		g.explore.chart(g.db.system_of(to_wi))
	var tl := toll_cost(to_wi)
	var fuel := drive_cost(to_wi)
	last_tunnel = trip_tunnel(to_wi) if same else 0.0
	var started: bool = g.scenes.jump(to_wi, last_tunnel) if g.scenes != null else g.travel(to_wi)
	if started:
		if tl > 0.0:
			g.S.credits = float(g.S.credits) - tl
			g.notify("Highway toll paid: ₢%s" % g.fmt(tl), Color("#9fe8ff"))
		burn(to_wi, fuel)
		start_cooldown()
		# passage catches: ambush, hull wear, slow recharge (routes.gd)
		var said: String = g.routes.cross(legs, to_wi)
		if said != "":
			g.notify(said[0].to_upper() + said.substr(1), Color("#ffb066"))
		if g.bus:
			g.bus.emit_event("location_entered", {"wi": to_wi, "site": "", "how": "lightspeed" if same else "jump"})
	return started

## A drive winding up: {wi, left, what} or {} (runtime only). A jump drive
## jump spools (routes.spool_time()), and so does a trip to another planet
## (TRIP_SPOOL) unless trip_spool is off (smoke tests travel at once).
var spool := {}
var trip_spool: bool
## Seconds the tunnel of the last trip to another planet lasts (0 for jumps).
var last_tunnel := 0.0

## How long the tunnel to another planet in this system lasts: longer the
## more orbits it crosses (planets are listed inner to outer).
func trip_tunnel(to_wi: int) -> float:
	var orbits := absi(to_wi - int(g.S.current))
	return minf(TRIP_MAX, TRIP_TUNNEL + TRIP_PER_ORBIT * float(maxi(1, orbits)))

## HUD line while the drive spools ("" otherwise).
func hud_text() -> String:
	if spool.is_empty() or not is_same(spool.s, g.S):
		return ""
	return "%s SPOOLING %d s" % [str(spool.get("what", "Drive")).to_upper(), int(ceil(float(spool.left)))]

func spool_left() -> float:
	return float(spool.get("left", 0.0))

func cancel_spool():
	spool = {}

func _step_spool(dt: float):
	if spool.is_empty():
		return
	if not is_same(spool.s, g.S):
		spool = {}        # a new or loaded game
		return
	# docking, landing or losing the ship winds the drive down
	if (g.get("exchange") != null and g.exchange.inside()) or (g.get("landing") != null and (g.landing.landed() or g.landing.busy())) or g.combat.flag_down():
		spool = {}
		g.notify("Lightspeed cancelled: drive spun down", Color("#ff8a4a"))
		return
	spool.left = float(spool.left) - dt
	if float(spool.left) > 0.0:
		return
	var to := int(spool.wi)
	spool = {}
	go(to, true)

## Burn drive fuel for a trip that has just started.
func burn(to_wi: int, amount := -1.0):
	var s := st()
	s.drive = maxf(0.0, float(s.drive) - (amount if amount >= 0.0 else drive_cost(to_wi)) * g.crew.fuel_k())
	s.trips = int(s.trips) + 1

## Fill the drive tank at a station or fuel stop. Returns credits spent.
func refuel_drive(markup := 1.0) -> float:
	var s := st()
	var need := DRIVE_TANK - float(s.drive)
	if need <= 0.01:
		return 0.0
	# bigger hulls burn dearer fuel (payscale.cost_mult); the price differs
	# by system and the Eastern Gulf sells none (fuel.gd, galaxy task 4.5)
	var si: int = g.db.system_of(int(g.S.current))
	if not g.fuel.sells(si):
		return 0.0
	var price: float = g.fuel.unit_price(si, markup)
	var afford := need
	if price > 0.0:
		afford = minf(need, maxf(0.0, float(g.S.credits)) / price)
	if afford <= 0.0:
		return 0.0
	s.drive = float(s.drive) + afford
	var cost := afford * price
	g.S.credits = float(g.S.credits) - cost
	return cost

## Near a station (or your home station) the drive tops up when you dock,
## and at a fuel stop when you hold position there.
func near_pump() -> float:
	if g.fuel.at_station() and (str(g.fuel.pump().key) == "hub" or str(g.fuel.pump().key) == "station"):
		return 1.0
	var s := site_here()
	if not s.is_empty() and s.kind == "fuel":
		return 1.5
	return 0.0

# ------------------------------------------------------------------ drawing

func draw_voxel(v, wi: int):
	g.gates.draw_voxel(v, wi)
	g.landmarks.draw_voxel(v, wi)
	g.mothers.draw_voxel(v, wi)
	g.dens.draw_voxel(v, wi)
	g.fermata.draw_voxel(v, wi)
	g.yards.draw_voxel(v, wi)
	g.casino.space.draw_voxel(v, wi)
	for s in sites(wi):
		if not g.drawer.visible(s.p, 220):
			continue
		var d: Dictionary = SITES[s.kind]
		if str(s.kind) == "derelict" and g.get("salvage") != null:
			# v0.81: the hulk wears away as you scrape it (salvage.gd)
			g.salvage.put_hulk(v, {"id": str(s.id), "p": s.p, "model": str(d.model), "name": str(s.name), "deep": false})
		else:
			v.put(str(d.model), s.p, 0.0, 1.0)
		if str(d.deco) != "":
			v.put(str(d.deco), s.p + Vector2(46, 22), 0.0, 0.8)

func draw(dr, wi: int):
	g.gates.draw(dr, wi)
	g.landmarks.draw(dr, wi)
	g.mothers.draw(dr, wi)
	g.dens.draw(dr, wi)
	g.fermata.draw(dr, wi)
	g.yards.draw(dr, wi)
	g.casino.space.draw(dr, wi)
	var near := 0.55
	for s in sites(wi):
		var col: Color = SEC_COLORS[security_of_planet(wi)] if not s.hostile else Color("#ff6a5a")
		var vis: bool = dr.visible(s.p, 400)
		if not vis:
			continue
		var r := 90.0
		dr.ci.draw_arc(s.p, r, 0, TAU, 40, Color(col, 0.35), 2.0 / maxf(0.2, g.zoom))
		if g.zoom < near or (g.S.player as Vector2).distance_to(s.p) < 500.0:
			dr.label(s.p + Vector2(0, -r - 10), str(s.name).to_upper(), col, 8 if g.zoom >= near else int(clampf(8.0 / g.zoom, 8, 60)))
