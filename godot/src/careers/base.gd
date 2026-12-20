extends RefCounted
## Home base and remote mining crews (v0.23).
##
## You have one base, chosen at the start from a few options. It is where
## everything is: your hub and ore crusher, industry, hangar, fleet, storage
## and med bay. Other systems have trade stations (shops, fuel, contracts),
## not a base of yours, and most planets have nothing at all at the centre.
##
## Mining away from your base needs a hauler and crew to carry the ore home:
##  * A mining contract usually comes with one (supplied by the client).
##  * Otherwise rent one for a run (price by security level).
## The hauler parks by you. Press F (unload) close to it to tip your hold in.
## When it's full, or when you send it, it flies to the jump point and the
## ore reaches your base after a short trip. Away from Core space, and above
## all when you mine Cindrite or mine without rights, raiders come for the
## hauler: defend it, or lose the load.
##
## State: S.base (store). Haulers are warships (fac "you", scripted) that
## live in their world like any other ship.

var g
var store_key := "base"

## Base options: [system index, name, blurb]. The base sits at the system's
## capital planet (universe.station_planet). All three are in the starting
## region, Concord space at the centre of the atlas; the chooser shows each
## one's live security level beside the blurb, so the blurbs say what the
## place is like rather than how lawful it is.
const OPTIONS := [
	{"si": 0, "name": "Kepler Yard", "tag": "Concord heartland · balanced",
		"desc": "Where most careers start: the Ring Docks sign on new pilots, the belts are rich, prices fair, and Concord Prime and the Central Free Port are one jump away."},
	{"si": 2, "name": "Glacier Drift Exchange", "tag": "Concord core · safest",
		"desc": "Ice worlds that fuel the Concord: police everywhere, ambushes rare, fines cost more, and the cheapest drive fuel in charted space."},
	{"si": 1, "name": "Ember Cut Yard", "tag": "Concord border · rough",
		"desc": "Clan-settled mining country: hot metal belts, thin patrols and bandits on the lanes. The Rustbanner Clans' Anvil is one jump through the back door."},
	{"si": 20, "name": "Gallows Rock Hideout", "tag": "Beyond the Veil · lawless",
		"desc": "A rented berth in the shadow of the outlaw port: no police, no customs and nothing is illegal, but nobody comes when raiders do. The den buys anything and posts prize work on real freight; Haven and Crossroads are one jump away."},
]
const HAUL_CAP := 150
const HAUL_TIME := 75.0          # seconds from the jump point to your base
const RENT := {"core": 1500.0, "frontier": 1000.0, "outer": 700.0}
const RAID_EVERY := Vector2(70.0, 130.0)
const RAID_CHANCE := {"core": 0.05, "frontier": 0.35, "outer": 0.6}
const UNLOAD_R := 80.0

var rng := RandomNumberGenerator.new()
var raid_t := 60.0
var tick := 0.0

func _init(game):
	g = game
	rng.seed = 24601

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"wi": 0, "chosen": false, "legacy": [], "trips": [], "rented": 0, "delivered": 0, "lost": 0, "home": {}}

## Older saves keep their base at Terra, and every planet where they had
## vehicles or buildings keeps its hub, so nothing they built goes away.
func store_migrate(s: Dictionary, from_version: int):
	if from_version < 8:
		var b: Dictionary = s[store_key]
		b.chosen = true
		b.wi = 0
		var leg: Array = []
		for i in range(s.worlds.size()):
			var w: Dictionary = s.worlds[i]
			if i != 0 and not w.get("stub", false) and (not (w.get("units", []) as Array).is_empty() or not (w.get("structures", []) as Array).is_empty()):
				leg.append(i)
		b.legacy = leg
	if from_version < 9:
		# v0.23: vehicles stop mining on their own and fly home to park
		var b9: Dictionary = s[store_key]
		var home: int = int(b9.get("wi", 0))
		var parked_roles: Array = g.fleet.PARKED_ROLES
		for i in range(s.worlds.size()):
			if i == home:
				continue
			var w9: Dictionary = s.worlds[i]
			for u in (w9.get("units", []) as Array).duplicate():
				if u.get("companion", false) or not parked_roles.has(str(g.db.unit(int(u.kind)).role)):
					continue
				w9.units.erase(u)
				u.tid = -1
				u.state = "idle"
				u.p = Vector2.ZERO
				s.worlds[home].units.append(u)
	# v0.25: the walkable base's modules, ship storage and armoury (home.gd)
	preload("res://src/careers/home.gd").ensure(s[store_key])

func st() -> Dictionary:
	return g.stores.section(self)

func base_wi() -> int:
	return int(st().get("wi", 0))

func chosen() -> bool:
	return st().get("chosen", false)

## What sits at the centre of a planet: "hub" (your base, or an old outpost),
## "station" (a system trade station: shops and fuel, no ore drop) or "none".
func hub_kind(wi: int) -> String:
	if wi == base_wi() or (st().legacy as Array).has(wi):
		return "hub"
	# v0.77: a station you own is a hub: it docks you, takes ore and walks
	if g.get("colonies") != null and wi >= 0 and wi < g.S.worlds.size() and g.colonies.stage(wi) >= 1:
		return "hub"
	if g.universe.has_station(wi):
		return "station"
	return "none"

func has_hub(wi: int) -> bool:
	return hub_kind(wi) == "hub"

## Pick a base (new games). Moves you there and opens its ring.
func choose(i: int) -> bool:
	if i < 0 or i >= OPTIONS.size():
		return false
	var o: Dictionary = OPTIONS[i]
	var wi: int = g.universe.station_planet(int(o.si))
	st().wi = wi
	st().chosen = true
	g.progress.open_system(int(o.si))
	g.pilot.st().med_wi = wi
	if int(g.S.current) != wi:
		g.travel(wi)
	g.S.player = Vector2(0, 60)
	g.notify("Base established: %s" % str(o.name), Color("#8fe07a"))
	return true

func option_of_base() -> Dictionary:
	var si: int = g.db.system_of(base_wi())
	for o in OPTIONS:
		if int(o.si) == si:
			return o
	return {"name": str(g.db.planets[base_wi()].name) + " base", "tag": ""}

# ---------------------------------------------------------------- haulers

func hauler(wi := -1) -> Dictionary:
	if wi < 0:
		wi = int(g.S.current)
	for o in g.S.worlds[wi].get("warships", []):
		if o.get("hauler", false):
			return o
	return {}

func rent_cost(wi := -1) -> float:
	if wi < 0:
		wi = int(g.S.current)
	return float(RENT.get(g.universe.security_of_planet(wi), 1000.0))

func hauler_lock(wi := -1) -> String:
	if wi < 0:
		wi = int(g.S.current)
	if has_hub(wi):
		return "Your base is here: deliver straight to the hub"
	if not hauler(wi).is_empty():
		return "A hauler is already working here"
	return ""

## Bring in a hauler and crew. supplied = paid for by a contract.
func call_hauler(supplied := false) -> bool:
	var wi := int(g.S.current)
	if hauler_lock(wi) != "":
		return false
	if not supplied:
		var c := rent_cost(wi)
		if float(g.S.credits) < c:
			g.notify("Not enough credits to rent a hauler", Color("#ff8a4a"))
			return false
		g.S.credits = float(g.S.credits) - c
		st().rented = int(st().rented) + 1
	var h: Dictionary = g.combat.spawn(wi, "you", "frigate", (g.S.player as Vector2) + Vector2(-120, 80))
	h.hauler = true
	h.scripted = true
	h.hold = g.empty_cargo()
	h.supplied = supplied
	h.state = "work"
	raid_t = rng.randf_range(RAID_EVERY.x, RAID_EVERY.y) * 0.6
	g.notify("Hauler and crew on station%s: fly close and press F to unload" % (" (supplied by the contract)" if supplied else ""), Color("#8fe07a"))
	return true

func hold_n(h: Dictionary) -> int:
	return g.total(h.get("hold", []))

## Tip your ore hold into the hauler.
func unload_to(h: Dictionary) -> int:
	var room := HAUL_CAP - hold_n(h)
	var moved := 0
	for i in range(g.S.cargo.size()):
		var n := mini(int(g.S.cargo[i]), room - moved)
		if n <= 0:
			continue
		h.hold[i] = int(h.hold[i]) + n
		g.S.cargo[i] = int(g.S.cargo[i]) - n
		moved += n
	if moved > 0 and hold_n(h) >= HAUL_CAP:
		send_home(h)
	return moved

func send_home(h: Dictionary):
	if str(h.get("state", "")) == "leave":
		return
	h.state = "leave"
	var rg: Dictionary = g.rocks.ring(int(g.S.current))
	h.dest = rg.c + Vector2(0, float(rg.out) + 2600.0)
	g.notify("Hauler heading home with %d ore" % hold_n(h), Color("#7fd3ff"))

func _jumped(wi: int, h: Dictionary):
	g.S.worlds[wi].warships.erase(h)
	if hold_n(h) > 0:
		st().trips.append({"hold": h.hold.duplicate(), "eta": HAUL_TIME})

func _arrive(trip: Dictionary):
	var hold: Array = trip.hold
	var n: int = g.total(hold)
	g.industry.receive(base_wi(), hold, Vector2.ZERO, Vector2.ZERO, false, 0.0, true)
	st().delivered = int(st().delivered) + n
	g.notify("Hauler delivered %d ore to your base" % n, Color("#8fe07a"))

func risk(wi: int) -> float:
	var c: float = RAID_CHANCE.get(g.universe.security_of_planet(wi), 0.3)
	var k: int = g.claims.sector_at(wi, g.S.player)
	if g.get("plots") != null and (g.plots.illegal(wi, k) or g.plots.cindrite(wi, k)):
		c = minf(0.95, c + 0.35)
	return c

func raid(wi: int, h: Dictionary):
	var n := 2 + int(g.universe.security_of_planet(wi) == "outer")
	for i in range(n):
		var r: Dictionary = g.combat.spawn(wi, "rust", ["fighter", "gunship", "corvette"][i % 3], h.p + Vector2.from_angle(rng.randf() * TAU) * 650.0)
		r.aggro = true
		r.prey = int(h.id)
	g.combat.alert("Raiders going for your hauler!", Color("#ff6a5a"))

func step(dt: float, unload: bool):
	var wi := int(g.S.current)
	# trips in flight to the base
	for t in st().trips.duplicate():
		t.eta = float(t.eta) - dt
		if float(t.eta) <= 0.0:
			st().trips.erase(t)
			_arrive(t)
	var h := hauler(wi)
	if h.is_empty():
		# a mining contract here supplies a hauler and crew
		if not has_hub(wi):
			for j in g.plots.st().jobs:
				if int(j.wi) == wi and not j.get("hauled", false):
					j.hauled = true
					call_hauler(true)
					break
		return
	if float(h.hp) <= 0.0:
		return
	if str(h.get("state", "work")) == "leave":
		if g.combat.fly(h, h.dest, dt, 0.8):
			_jumped(wi, h)
		return
	# park near the player, a little behind
	var slot: Vector2 = (g.S.player as Vector2) + Vector2.from_angle(float(g.S.facing) + PI) * 110.0
	if h.p.distance_to(slot) > 60.0:
		g.combat.fly(h, slot, dt, 0.9)
	if unload and h.p.distance_to(g.S.player) < UNLOAD_R and g.total(g.S.cargo) > 0:
		unload_to(h)
	tick += dt
	if tick >= 1.0:
		raid_t -= tick
		tick = 0.0
		if raid_t <= 0.0:
			raid_t = rng.randf_range(RAID_EVERY.x, RAID_EVERY.y)
			if rng.randf() < risk(wi):
				raid(wi, h)

## combat.destroy calls this when a hauler is lost.
func on_lost(h: Dictionary):
	if not h.get("hauler", false):
		return
	st().lost = int(st().lost) + 1
	g.combat.alert("Your hauler was destroyed: %d ore lost" % hold_n(h), Color("#ff5a4a"))

func hud_text() -> String:
	var h := hauler()
	var parts: Array = []
	if not h.is_empty():
		parts.append("HAULER %d/%d" % [hold_n(h), HAUL_CAP])
	if not st().trips.is_empty():
		parts.append("%d IN TRANSIT" % st().trips.size())
	return "  ".join(parts)

func career_lines() -> Array:
	var s := st()
	return ["Base and haulers", "Base: %s at %s" % [str(option_of_base().name), str(g.db.planets[base_wi()].name)],
		"Hauler runs %d  //  ore delivered %d  //  haulers lost %d" % [int(s.rented), int(s.delivered), int(s.lost)]]
