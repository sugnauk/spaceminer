extends RefCounted
## Procedural wild sites (v0.57): landing and mission sites on every planet
## that isn't a gas giant, built from the galaxy by capitals.gd sites()
## next to the capital cities and outposts. Each world gets PER_WORLD of
## them, of different kinds:
##   camp    a raider camp behind scrap walls with a loot cache
##   crash   a downed ship to salvage, with survivors and scavengers
##   ore     an open ore field of the planet's own ore, claim jumpers about
##   cave    a rock basin under the cliffs: crystal seams and whatever
##           nests in the dark (surface_gen.gd _cave)
##   bunker  an old fortified post: walls, turret mounts, a guarded cache
##           (surface_gen.gd _bunker)
## Who holds a site follows the system's people (WHO), and every wild site
## has a foe, so ground contracts (src/onfoot/ground.gd) and the missions
## board can send you there. All of them take S and M hulls on bare ground.

const PER_WORLD := 2
const KINDS := ["camp", "crash", "ore", "cave", "bunker"]
## Kinds that suit each planet type best (picked first).
const LEAN := {
	"temperate": ["camp", "crash"], "ocean": ["crash", "camp"], "desert": ["bunker", "camp"], "volcanic": ["cave", "ore"],
	"toxic": ["bunker", "crash"], "metallic": ["ore", "bunker"], "frozen": ["cave", "crash"], "crystalline": ["cave", "ore"],
	"magnetic": ["bunker", "ore"], "rogue": ["cave", "bunker"], "anomalous": ["cave", "crash"],
}
const ADJ := ["Ash", "Iron", "Cold", "Black", "Hollow", "Grey", "Broken", "Silent", "Red", "Dust", "Pale", "Bitter", "Sunken", "Rook's", "Widow's", "Last"]
const NOUN := {
	"camp": ["Camp", "Hold", "Den", "Roost"], "crash": ["Wreck", "Fall", "Crash site", "Furrow"], "ore": ["Field", "Seam", "Flats", "Diggings"],
	"cave": ["Caves", "Hollow", "Grotto", "Deep"], "bunker": ["Bunker", "Redoubt", "Blockhouse", "Post"],
}
const DESC := {
	"camp": "Raiders have dug in behind scrap walls on %s. Turrets, cover and a loot cache.",
	"crash": "A ship came down hard on %s. Salvage waits in the wreck, and so do the scavengers.",
	"ore": "Rich outcrops on open ground on %s. Hand-mine them into your backpack; claim jumpers patrol.",
	"cave": "A rock basin under the cliffs of %s, crystal seams glowing in the dark. Something nests here.",
	"bunker": "An old fortified post on %s: walls, turret mounts and a guarded cache.",
}

## Who holds a wild site of this kind in system si.
static func who(g, si: int, kind: String, ptype: String) -> String:
	var fac := str(g.db.systems[si].get("faction", ""))
	if si == 1:
		fac = "rust"
	elif si == 2:
		fac = "concord"
	match kind:
		"cave":
			return "husk" if ptype in ["anomalous", "crystalline", "rogue"] or fac == "vharr" else "bandit"
		"bunker":
			return "guard" if fac == "concord" else "rust"
		"camp":
			return "rust" if fac in ["rust", "rustbanner"] else ("husk" if fac == "vharr" else "bandit")
	return "husk" if fac == "vharr" else "bandit"

## In place of bandits: a third of the abandoned workings still have their
## guards switched on (onfoot/foe_robots.gd), and the Wreckers hold two in
## five of the rest (onfoot/foe_wreckers.gd).
static func left_on(foe: String, kind: String, sd: int) -> String:
	if foe != "bandit":
		return foe
	if kind == "ore" and hash(sd) % 3 == 0:
		return "machine"
	return "wrecker" if hash(sd * 31 + 7) % 5 < 2 else foe

## The wild sites on planet wi of system si.
static func for_planet(g, si: int, wi: int, ground: Dictionary) -> Array:
	var p: Dictionary = g.db.planets[wi]
	var pk := str(p.name).to_lower().replace(" ", "_")
	var ptype := str(p.type)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40009 + wi * 104729
	var kinds: Array = (LEAN.get(ptype, ["camp", "crash"]) as Array).duplicate()
	var rest: Array = KINDS.filter(func(k): return not kinds.has(k))
	# one of the planet's favourites, then any other kind
	var pick: Array = [kinds[rng.randi() % kinds.size()]]
	while pick.size() < PER_WORLD:
		var k: String = rest[rng.randi() % rest.size()]
		if not pick.has(k):
			pick.append(k)
	var out: Array = []
	var res: Array = p.get("resources", [0])
	var lawless := str(g.db.systems[si].get("faction", "")) in ["rust", "rustbanner", "vharr"] or si == 1
	for i in range(pick.size()):
		var kind: String = pick[i]
		var nouns: Array = NOUN[kind]
		var nm := "%s %s" % [ADJ[rng.randi() % ADJ.size()], nouns[rng.randi() % nouns.size()]]
		var ore := int(res[rng.randi() % res.size()]) if not res.is_empty() else 0
		out.append({"key": "%s_%s_%d" % [kind, pk, i], "name": nm, "body": pk, "planet": pk, "kind": kind, "wild": true,
			"seed": 50021 + wi * 7727 + i * 131, "pads": 1, "max_cls": "M", "law": "lawless" if lawless or kind in ["camp", "bunker"] else "system",
			"biome": "lunar" if int(ground.biome) == 1 else "temperate", "ground": str(ground.style), "ptype": ptype, "ore": ore,
			"foe": left_on(who(g, si, kind, ptype), kind, 50021 + wi * 7727 + i * 131), "faction": "", "si": si, "desc": DESC[kind] % str(p.name)})
	return out
