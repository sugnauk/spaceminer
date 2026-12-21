extends RefCounted
## Your operations in the galaxy sim (one economy stage 4, built with base
## revamp stage 8). Reached as g.presence. Nothing is saved: presence is
## worked out from what you own.
##
## Your base, your planet outposts (planets/outposts.gd), your own stations
## (factions/colonies.gd) and the drones working a system's belts make you a
## presence there (score()). It counts in two places:
##   * supply: the faction that controls the system, unless it is hostile
##     to you, draws on your crews, fuel and spending for part of what its
##     garrison needs (supply_bonus(), added in galaxy_sim.supply());
##   * income: your operations pay it local dues (dues(), added in
##     galaxy_sim.income()), so the side you set up beside grows richer.
## What you mine and make only reaches station stores when you sell it
## there (careers/industry.gd sell_hold()); nothing ships itself.
## The galaxy map's system panel shows a "Your presence" row (text()).

var g

## Weight of each kind of operation in a system's score.
const W_BASE := 3.0
const W_OUTPOST := 1.5
const W_STATION := 2.5
const W_DRONE := 0.1
## Supply share of a garrison's need per point of score, and its cap.
const SUPPLY_PER := 0.025
const SUPPLY_MAX := 0.2
## Dues to the controlling faction, credits a second per point.
const DUES_PER := 0.4

func _init(game):
	g = game

## What you have in system si: {base, outposts, stations, drones}.
func of(si: int) -> Dictionary:
	var out := {"base": false, "outposts": 0, "stations": 0, "drones": 0}
	if si < 0 or si >= g.db.systems.size():
		return out
	if g.get("home") != null and g.get("base") != null and g.home.base_si() == si:
		out.base = true
	if g.get("outposts") != null:
		for k in g.outposts.claims():
			var wi := int(k)
			if wi >= 0 and wi < g.db.planets.size() and g.db.system_of(wi) == si:
				out.outposts = int(out.outposts) + 1
	var sy: Dictionary = g.db.systems[si]
	var first := int(sy.get("first", 0))
	for wi in range(first, first + int(sy.get("count", 0))):
		if wi >= g.S.worlds.size():
			break
		if g.get("colonies") != null and g.colonies.stage(wi) >= 1:
			out.stations = int(out.stations) + 1
		for u in g.S.worlds[wi].get("units", []):
			if not bool(u.get("companion", false)):
				out.drones = int(out.drones) + 1
	return out

## Presence score of a system (0: none).
func score(si: int) -> float:
	var p := of(si)
	return (W_BASE if bool(p.base) else 0.0) + W_OUTPOST * int(p.outposts) + W_STATION * int(p.stations) + W_DRONE * int(p.drones)

## The faction your presence helps in a system ("" when none: nobody holds
## it, or the holder is hostile to you).
func helps(si: int) -> String:
	var f: String = g.galaxy.owner(si) if g.get("galaxy") != null else ""
	if f == "":
		return ""
	if g.get("reputation") != null and g.reputation.is_ai(f) and g.reputation.hostile(f):
		return ""
	return f

## Share 0..SUPPLY_MAX of a garrison's need your presence supplies.
func supply_bonus(si: int) -> float:
	if helps(si) == "":
		return 0.0
	return minf(SUPPLY_MAX, SUPPLY_PER * score(si))

## Credits a second your operations pay the controlling faction.
func dues(si: int) -> float:
	if helps(si) == "":
		return 0.0
	return DUES_PER * score(si)

## The map panel's line ("" when you have nothing here).
func text(si: int) -> String:
	var p := of(si)
	var parts: Array = []
	if bool(p.base):
		parts.append("your base")
	if int(p.outposts) > 0:
		parts.append("%d outpost%s" % [int(p.outposts), "" if int(p.outposts) == 1 else "s"])
	if int(p.stations) > 0:
		parts.append("%d station%s" % [int(p.stations), "" if int(p.stations) == 1 else "s"])
	if int(p.drones) > 0:
		parts.append("%d drone%s" % [int(p.drones), "" if int(p.drones) == 1 else "s"])
	if parts.is_empty():
		return ""
	var line := ", ".join(parts)
	var f := helps(si)
	if f != "":
		line += ": supplies %d%% of the %s garrison, pays them %s CR a minute" % [int(roundf(supply_bonus(si) * 100.0)), g.reputation.name_of(f), g.fmt(dues(si) * 60.0)]
	return line
