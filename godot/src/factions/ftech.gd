extends RefCounted
## Foreign technology (factions stage 4).
##
## There are no skill trees or research. The player's own corporation buys
## its plans in shops (src/progression/plans.gd). Foreign technology comes
## from the other factions, and each faction's technology does something the
## others' cannot:
##
##  * Vharr: aggressive energy weapons, self-repairing armour, rapid expansion.
##  * Rustbanner: salvage, cheap repairs, mercenaries, unconventional weapons.
##  * Concord: shields, energy efficiency, precision weapons, exotic research.
##
## There are three ways to get a foreign technology:
##  * buy it from the faction (Rustbanner and Concord only, priced by standing);
##  * reverse-engineer it for credits plus that faction's goods (Vharr cores,
##    Rustbanner contraband, Concord relic shards), which come from trade
##    routes, salvage and, for the Vharr, from breaking rocks in their space;
##  * salvage it: wrecks give fragments, and four fragments rebuild the tech.
##
## Acquired technology must be integrated into the player's systems to work.
## Integration slots are the corporation's own trait (modular equipment): two
## to start, one more for every four plans the corporation owns (v0.66).
##
## State: S.ftech {owned, active, frag, src} and S.fgoods {faction: count},
## both created on first use, so older saves need no migration. Every
## technology has a stable key, so a future shop counter or showroom can show
## the same records as physical objects; remote purchase stays the default.

const FRAGMENTS := 4            # salvage fragments that rebuild one technology
const BASE_SLOTS := 2
const MAX_SLOTS := 8

const GOODS := {
	"vharr": {"name": "Vharr cores", "short": "cores", "one": "Vharr core", "col": Color("#ff5a5a")},
	"rust": {"name": "Rustbanner contraband", "short": "contraband", "one": "crate of contraband", "col": Color("#b8c65a")},
	"concord": {"name": "Concord relic shards", "short": "shards", "one": "relic shard", "col": Color("#7ff0e4")},
}

## Combat effects (energy_dmg, hull_regen, salvage, repair_cost, shield,
## range, kinetic_dmg) are read by the combat module; the rest act on the
## economy straight away. min = standing needed to buy it.
const DEFS := [
	# ---- Vharr: never sold, reverse-engineer from Vharr cores or salvage their wrecks
	{"key": "vharr_lance", "fac": "vharr", "name": "Vharr lance emitters", "min": 999.0, "price": 0.0, "re": 4000.0, "goods": 10,
		"mods": {"energy_dmg": 0.25, "mining_dmg": 0.15}, "combat": true,
		"desc": "Vharr energy emitters grafted onto your beams. +25% energy weapon damage in combat, +15% mining damage."},
	{"key": "vharr_regen", "fac": "vharr", "name": "Self-repairing armour", "min": 999.0, "price": 0.0, "re": 5000.0, "goods": 12,
		"mods": {"hull_regen": 0.01, "freighter_repair": 2.0}, "combat": true,
		"desc": "Living armour that knits itself shut. Warship hulls regenerate 1% a second out of combat; raided freighters are back in a third of the time."},
	{"key": "vharr_spawn", "fac": "vharr", "name": "Spawning pods", "min": 999.0, "price": 0.0, "re": 3000.0, "goods": 8,
		"mods": {"claim_cost": -0.3, "outpost_cost": -0.3},
		"desc": "Self-assembling hive pods for rapid expansion. Claim beacons and outposts cost 30% less."},
	{"key": "vharr_swarm", "fac": "vharr", "name": "Swarm coordination", "min": 999.0, "price": 0.0, "re": 3500.0, "goods": 8,
		"mods": {"drone_speed": 0.15},
		"desc": "Hive-mind flight routines. Your vehicles fly 15% faster."},
	# ---- Rustbanner: sold readily, contraband to reverse-engineer
	{"key": "rust_scrap", "fac": "rust", "name": "Salvaged plating", "min": -15.0, "price": 7500.0, "re": 2400.0, "goods": 8,
		"mods": {"repair_cost": -1.0, "repair_speed": 1.0, "rescue_fee": -0.4}, "combat": true,
		"desc": "Bolt-on armour from the scrapyards. Station repairs are free and twice as fast, and the rescue tug charges 40% less."},
	{"key": "rust_salvage", "fac": "rust", "name": "Scavenger rigs", "min": -15.0, "price": 7000.0, "re": 2200.0, "goods": 6,
		"mods": {"salvage": 0.5, "tractor": 0.25},
		"desc": "Clan harpoons and grapples. Wrecks give 50% more salvage, and your tractor beam pulls 25% faster."},
	{"key": "rust_jury", "fac": "rust", "name": "Scrap flingers", "min": 0.0, "price": 6000.0, "re": 2000.0, "goods": 6,
		"mods": {"kinetic_dmg": 0.15, "mining_dmg": 0.1}, "combat": true,
		"desc": "Unconventional mass drivers that hurl compacted scrap. +15% warship damage and +10% mining damage."},
	{"key": "rust_mercs", "fac": "rust", "name": "Mercenary charter", "min": 0.0, "price": 8000.0, "re": 2600.0, "goods": 8,
		"mods": {"merc_discount": 0.5},
		"desc": "A standing deal with Clan mercenaries. Halves the cost of mercenary escorts on trade routes, and lets you hire them whatever the Clans think of you."},
	# ---- Concord: sold at Friendly and above, relic shards to reverse-engineer
	{"key": "concord_shield", "fac": "concord", "name": "Concord shield lattice", "min": 15.0, "price": 18000.0, "re": 6000.0, "goods": 10,
		"mods": {"shield": 0.4, "route_risk": -0.3}, "combat": true,
		"desc": "Concord shield domes. +40% warship shields, and shielded freighters are raided 30% less often."},
	{"key": "concord_focus", "fac": "concord", "name": "Precision focusing", "min": 15.0, "price": 16000.0, "re": 5500.0, "goods": 10,
		"mods": {"range": 0.3, "formation_dmg": 0.5}, "combat": true,
		"desc": "Precision fire control. +30% weapon range in combat, and +50% damage to the armoured shells of formations."},
	{"key": "concord_harmonic", "fac": "concord", "name": "Harmonic reactors", "min": 30.0, "price": 22000.0, "re": 6500.0, "goods": 12,
		"mods": {"power": 0.2, "reactor": 0.15},
		"desc": "Energy efficiency from tuned resonance. Station grids supply 20% more power and your ship's reactor gives 15% more."},
	{"key": "concord_relic", "fac": "concord", "name": "Relic resonance", "min": 50.0, "price": 30000.0, "re": 8000.0, "goods": 14,
		"mods": {"lab": 0.25},
		"desc": "Exotic relic science, shared only with allies. Assay laboratories earn 25% more."},
]

var g
var by_key := {}

func _init(game):
	g = game
	for d in DEFS:
		by_key[d.key] = d

func st() -> Dictionary:
	if not g.S.has("ftech"):
		g.S.ftech = {"owned": {}, "active": {}, "frag": {}, "src": {}}
		_migrate_navy()
	return g.S.ftech

## Stage 3 kept salvaged tech in S.navy; carry it over once.
func _migrate_navy():
	var navy: Dictionary = g.S.get("navy", {})
	var s: Dictionary = g.S.ftech
	for k in navy.get("tech", {}):
		if by_key.has(k) and navy.tech[k]:
			s.owned[k] = true
			s.src[k] = "salvaged"
	for k in navy.get("frag", {}):
		if by_key.has(k):
			s.frag[k] = int(navy.frag[k])

func goods() -> Dictionary:
	if not g.S.has("fgoods"):
		g.S.fgoods = {"vharr": 0, "rust": 0, "concord": 0}
	return g.S.fgoods

func goods_of(fac: String) -> int:
	return int(goods().get(fac, 0))

func add_goods(fac: String, n: int):
	if n == 0 or not GOODS.has(fac):
		return
	goods()[fac] = maxi(0, goods_of(fac) + n)

func def(key: String) -> Dictionary:
	return by_key.get(key, {})

func of_faction(fac: String) -> Array:
	var out: Array = []
	for d in DEFS:
		if d.fac == fac:
			out.append(d)
	return out

func owned(key: String) -> bool:
	return st().owned.get(key, false)

func active(key: String) -> bool:
	return owned(key) and st().active.get(key, false)

func owned_count() -> int:
	return st().owned.size()

## Sum of one modifier over every integrated technology.
func mod(name: String) -> float:
	var v := 0.0
	var a: Dictionary = st().active
	for k in a:
		if a[k] and by_key.has(k):
			v += float(by_key[k].mods.get(name, 0.0))
	return v

# ---------------------------------------------------------- integration

## The corporation's modular trait: more integration slots as its own
## technology grows.
func slots() -> int:
	return mini(MAX_SLOTS, BASE_SLOTS + int(g.plans.owned_count() if g.get("plans") != null else 0) / 4)

func used_slots() -> int:
	var n := 0
	for k in st().active:
		if st().active[k]:
			n += 1
	return n

func integrate_lock(key: String) -> String:
	if not owned(key):
		return "Not acquired"
	if active(key):
		return ""
	if used_slots() >= slots():
		return "No free integration slot (buy more plans: schematics, retrofits, charters)"
	return ""

## Fit or remove an acquired technology.
func toggle(key: String) -> bool:
	if active(key):
		st().active.erase(key)
	else:
		if integrate_lock(key) != "":
			return false
		st().active[key] = true
		g.audio.play("equip", g.S.player)
	g.ship.compute()
	return true

# ------------------------------------------------------------ acquiring

func price(key: String) -> float:
	var d := def(key)
	var s: float = g.factions.standing(d.fac)
	var f := clampf(1.25 - s / 200.0, 0.7, 1.6)
	if g.diplomacy != null and g.diplomacy.has_treaty(d.fac, "trade"):
		f *= 0.9
	return float(g.price(float(d.price) * f, 1.0, 0))

func buy_lock(key: String) -> String:
	var d := def(key)
	if owned(key):
		return "Acquired"
	if d.fac == "vharr":
		return "The Vharr never sell technology"
	if g.factions.standing(d.fac) < float(d.min):
		return "Needs standing %+d with the %s" % [int(d.min), g.factions.def(d.fac).short]
	if float(g.S.credits) < price(key):
		return "Not enough credits"
	return ""

func buy(key: String) -> bool:
	if buy_lock(key) != "":
		return false
	var cost := price(key)
	g.S.credits = float(g.S.credits) - cost
	var d := def(key)
	var e: Dictionary = g.factions.econ(d.fac)
	e.credits = float(e.credits) + cost
	g.factions.change(d.fac, 2.0, "purchase")
	grant(key, "bought")
	return true

func reverse_lock(key: String) -> String:
	var d := def(key)
	if owned(key):
		return "Acquired"
	if goods_of(d.fac) < int(d.goods):
		return "Needs %d %s (have %d)" % [int(d.goods), GOODS[d.fac].name, goods_of(d.fac)]
	if float(g.S.credits) + 0.01 < float(d.re):
		return "Needs %s CR" % g.fmt(float(d.re))
	return ""

## Reverse-engineer it from that faction's goods: your engineers' time is
## paid in credits (v0.66: there are no research points any more).
func reverse_engineer(key: String) -> bool:
	if reverse_lock(key) != "":
		return false
	var d := def(key)
	g.S.credits = float(g.S.credits) - float(d.re)
	add_goods(d.fac, -int(d.goods))
	grant(key, "reversed")
	return true

func fragments(key: String) -> int:
	return int(st().frag.get(key, 0))

func add_fragment(key: String, n := 1):
	if not by_key.has(key) or owned(key) or n <= 0:
		return
	st().frag[key] = fragments(key) + n
	if fragments(key) >= FRAGMENTS:
		st().frag.erase(key)
		grant(key, "salvaged")

## Salvage from a wreck of this faction: its goods plus a fragment toward
## the unowned technology closest to being rebuilt (combat tech first).
func add_salvage(fac: String, n := 1):
	if not GOODS.has(fac) or n <= 0:
		return
	add_goods(fac, n)
	var best := ""
	var bs := -1.0
	for d in of_faction(fac):
		if owned(d.key):
			continue
		var score := fragments(d.key) + (0.5 if d.get("combat", false) else 0.0)
		if score > bs:
			bs = score
			best = d.key
	if best != "":
		add_fragment(best, n)

func grant(key: String, how: String):
	if owned(key):
		return
	var d := def(key)
	st().owned[key] = true
	st().src[key] = how
	var fitted := used_slots() < slots()
	if fitted:
		st().active[key] = true
	g.ship.compute()
	var verb: String = {"bought": "Bought", "reversed": "Reverse-engineered", "researched": "Reverse-engineered", "salvaged": "Rebuilt from salvage"}.get(how, "Acquired")
	g.notify("%s %s technology: %s%s" % [verb, g.factions.def(d.fac).short, d.name, "" if fitted else " (no free slot to integrate it)"], g.factions.color(d.fac))
	g.audio.play("research", Vector2.ZERO)     # the unlock chime

## Breaking rocks in Vharr space sometimes turns up a core (and costs
## standing, which factions.gd already handles).
func on_poach(fac: String):
	if fac == "vharr" and randf() < 0.35:
		add_goods("vharr", 1)
		g.notify("Recovered a Vharr core from the wreckage of their claim", GOODS.vharr.col)
