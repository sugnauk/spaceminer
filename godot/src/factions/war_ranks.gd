extends RefCounted
## War ranks (war battles stage 6): what you are in each faction's war fleet.
## Fleet battles fought for a side earn merit with it (g.wranks.add: kills by
## the ship's weight, assists, objectives, the flagship, seeing it through) and
## merit makes rank, five of them, each with its own names per faction. Rank is
## never lost, and is apart from standing: a hero of the fleet can still be
## wanted by its police. Plan: https://claude.ai/artifact/65Ht6FDUDqWE84hHPzChog
## section 5.
##
## What it brings (unlocks()): more pay in that side's battles (pay_mult), its
## warships at the yards of the stations it runs (hulls(), purchases.gd) and a
## commission price on them (discount()), its war colours (refit.gd PAINTS with
## a `war` rank) and its heavy armour always on the shelf (shop_items.gd).
## Nothing that was on sale before needs a rank.
## State: S.war_ranks (store): merit, battles by faction.

const STEPS := [15.0, 60.0, 140.0, 280.0, 500.0]
const NAMES := {
	"concord": ["Volunteer", "Ensign", "Lieutenant", "Commander", "Captain", "Commodore"],
	"rust": ["Volunteer", "Banner Hand", "Outrider", "Shipbreaker", "War Captain", "Clan Marshal"],
	"vharr": ["Outsider", "Tolerated", "Talon", "Fang", "Broodguard", "Swarm Herald"],
}
const TOP := 5
const PAY_STEP := 0.05         # on bonds and objectives, a rank
const BONUS_RANK := 4          # and from here on the victory bonus
const BONUS_K := 1.25
## Warships a faction's yards sell you, and the rank each needs.
const HULLS := {
	"concord": {"kestrel": 1, "lancer": 3, "paragon": 4},
	"rust": {"hound": 1, "halberd": 3, "harrow": 4},
	"vharr": {"vesper": 1, "nightjar": 3, "harrow": 4},
}
const DISCOUNT := [0.0, 0.0, 0.05, 0.08, 0.12, 0.15]
const ARMOUR := {"concord": "aegis", "rust": "slagplate", "vharr": "carapace"}
const ARMOUR_RANK := 3
const WON := 10.0              # merit for a battle won with you in it
const LOST := 4.0              # and lost
const ORDER := 6.0             # and for an admiral's order carried out (mother_desk.gd)
const ASSIST_K := 0.4
const COL := Color("#ffd24a")

const Bosses := preload("res://src/onfoot/bosses.gd")

var g
var store_key := "war_ranks"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"merit": {}, "battles": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func merit(fac: String) -> float:
	return float(st().merit.get(fac, 0.0))

func rank(fac: String) -> int:
	var m := merit(fac)
	var r := 0
	for s in STEPS:
		if m >= float(s):
			r += 1
	return r

func name_of(fac: String, r := -1) -> String:
	var l: Array = NAMES.get(fac, NAMES.concord)
	return str(l[clampi(rank(fac) if r < 0 else r, 0, TOP)])

## 0..1 towards the next rank.
func progress(fac: String) -> float:
	var r := rank(fac)
	if r >= TOP:
		return 1.0
	var lo := 0.0 if r == 0 else float(STEPS[r - 1])
	return clampf((merit(fac) - lo) / (float(STEPS[r]) - lo), 0.0, 1.0)

func add(fac: String, v: float):
	if v <= 0.0 or not g.factions.is_ai(fac):
		return
	var was := rank(fac)
	st().merit[fac] = merit(fac) + v
	var r := rank(fac)
	_gift(fac, r)
	if r <= was:
		return
	var got := unlocks(fac, r)
	g.notify("Promoted to %s in the %s war fleet: %s" % [name_of(fac), g.battle.fac(fac), ", ".join(got)], COL)
	if not g.smoke:
		g.progress.show_banner(name_of(fac).to_upper(), "Promoted in the %s war fleet" % g.battle.fac(fac), g.factions.color(fac), 5)

## A battle you fought in is over (gevents.close).
func on_battle(fac: String, won: bool):
	st().battles[fac] = int(st().battles.get(fac, 0)) + 1
	add(fac, WON if won else LOST)

# ------------------------------------------------------------- what it brings

func pay_mult(fac: String) -> float:
	return 1.0 + PAY_STEP * rank(fac)

func bonus_mult(fac: String) -> float:
	return BONUS_K if rank(fac) >= BONUS_RANK else 1.0

## Whose fleet a system's docks serve: the Swarm in its own space (where the
## Clans run the freeports), else who runs the station.
func fleet_at(si: int) -> String:
	if g.reputation.aboard() != "" and si == g.reputation.here():
		return g.reputation.aboard()
	if not g.db.is_home(si) and str(g.galaxy.sovereign(si)) == "vharr":
		return "vharr"
	return g.reputation.station_faction(si)

## Warships this planet's station sells you for your rank (hull ids), the
## highest first.
func hulls(wi: int) -> Array:
	if wi < 0 or not g.universe.has_station(wi):
		return []
	var f := fleet_at(g.db.system_of(wi))
	var out: Array = []
	for k in HULLS.get(f, {}):
		if rank(f) >= int(HULLS[f][k]):
			out.push_front(g.purchases._hull_id(str(k)))
	return out

## Off a hull's price, docked at a station of a fleet that knows you.
func discount(i: int) -> float:
	if not g.reputation.docked():
		return 0.0
	var f := fleet_at(g.reputation.here())
	return float(DISCOUNT[rank(f)]) if (HULLS.get(f, {}) as Dictionary).has(str(g.db.hull(i).key)) else 0.0

## The armour set this station keeps in stock for you ("" for none).
func armour_here() -> String:
	var f := fleet_at(g.reputation.here())
	return str(ARMOUR.get(f, "")) if rank(f) >= ARMOUR_RANK and not given(f) else ""

## Is this fleet's armour given to its officers instead of sold? It is when a
## named outlaw wears it, because no shop may sell those (onfoot/bosses.gd).
static func given(fac: String) -> bool:
	return Bosses.earned(str(ARMOUR.get(fac, "")))

## An officer's armour, once, on your stand at home and aboard.
func _gift(fac: String, r: int):
	if r < ARMOUR_RANK or not ARMOUR.has(fac) or not given(fac) or st().get("gifts", {}).has(fac):
		return
	st().get_or_add("gifts", {})[fac] = true
	for sl in Bosses.Suits.SLOTS:
		g.personal.grant(sl, str(ARMOUR[fac]))
	g.notify("The %s armour is yours: an officer's gift. Put it on at your armour stand" % str(Bosses.Suits.SETS[ARMOUR[fac]].name), COL)

func unlocks(fac: String, r: int) -> Array:
	var out: Array = []
	if r < 1:
		return out
	out.append("+%d%% battle pay" % int(round(PAY_STEP * r * 100.0)))
	for k in HULLS.get(fac, {}):
		if int(HULLS[fac][k]) == r:
			var h: Dictionary = g.db.hull(g.purchases._hull_id(str(k)))
			out.append("the %s at its yards" % str(h.name))
	if float(DISCOUNT[r]) > float(DISCOUNT[r - 1]):
		out.append("%d%% off its warships" % int(round(float(DISCOUNT[r]) * 100.0)))
	for p in g.purchases.refit.PAINTS:
		if int(p.get("war", 0)) == r and str(p.get("faction", "")) == fac:
			out.append("the %s livery" % str(p.name))
	if r == ARMOUR_RANK and ARMOUR.has(fac):
		out.append(("the %s armour, a gift" if given(fac) else "%s armour always in stock") % str(Bosses.Suits.SETS[ARMOUR[fac]].name))
	if r == BONUS_RANK:
		out.append("+%d%% victory bonus" % int(round((BONUS_K - 1.0) * 100.0)))
	return out

func career_lines() -> Array:
	var out: Array = ["War ranks"]
	for d in g.factions.DEFS:
		var f := str(d.key)
		if merit(f) > 0.0:
			out.append("%s: %s  //  merit %d%s  //  battles %d" % [str(d.name), name_of(f), int(merit(f)), "" if rank(f) >= TOP else " of %d" % int(STEPS[rank(f)]), int(st().battles.get(f, 0))])
	return out if out.size() > 1 else []
