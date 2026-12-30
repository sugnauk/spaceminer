extends RefCounted
## Foreign ship parts, reached as g.ftech: one thing each faction does better
## than anybody, fitted to a ship of yours.
##
##  * Built at your own workshop bench (blueprints of kind "alien",
##    careers/crafting.gd) from materials and that faction's goods. The goods
##    come from their wrecks, Concord relic sites, and breaking rocks in Vharr
##    space.
##  * A finished part is yours to keep: it goes into a mod slot of a ship, one
##    foreign part to a ship, and comes off whole at any bench (fit, take_off).
##    It is lost with the ship (refit.gd strip).
##  * The ship you fly has its effect, and so does a ship of yours on guard or
##    out of your bay (combat.gd has_part).
##
## State: S.ftech {parts: {key: loose ones}, fit: {hull: key}} and S.fgoods
## {faction: count}, both made on first use. Saves from when foreign technology
## was bought and integrated are paid out in core/save.gd refund_tech().

const GOODS := {
	"vharr": {"name": "Vharr cores", "short": "cores", "one": "Vharr core", "col": Color("#ff5a5a")},
	"rust": {"name": "Rustbanner contraband", "short": "contraband", "one": "crate of contraband", "col": Color("#b8c65a")},
	"concord": {"name": "Concord relic shards", "short": "shards", "one": "relic shard", "col": Color("#7ff0e4")},
}
const TIME := 120.0
const TRADE_K := 0.8           # an open trade treaty: a fifth fewer of their goods

const LANCE := 1.15            # laser repeaters and distortion cannons
const FLING := 1.15            # cannons, scatterguns and railguns
const SHIELD := 1.25
const REACH := 1.2
const HEAL := 0.005            # of the hull a second, in a fight too
const SCAVENGE := 1.5
const ENERGY := ["laser", "distort"]

const DEFS := [
	{"key": "vharr_lance", "fac": "vharr", "name": "Vharr lance emitters", "goods": 10, "model": "vx_sh_sgun_laser",
		"mats": {"Superconductor": 2, "Electronics": 4, "Crystal": 10},
		"desc": "+15% damage from energy guns: laser repeaters and distortion cannons."},
	{"key": "vharr_regen", "fac": "vharr", "name": "Vharr living armour", "goods": 12, "model": "vx_sh_part_refine",
		"mats": {"Titanium alloy": 12, "Hull plating": 4, "Coolant": 10},
		"desc": "The hull slowly heals, even in a fight: 1% every 2 seconds."},
	{"key": "concord_shield", "fac": "concord", "name": "Concord shield lattice", "goods": 10, "model": "vx_sh_part_reactor",
		"mats": {"Superconductor": 3, "Electronics": 6, "Crystal": 10},
		"desc": "+25% shields."},
	{"key": "concord_focus", "fac": "concord", "name": "Concord precision focusing", "goods": 10, "model": "vx_sh_part_range",
		"mats": {"Electronics": 8, "Crystal": 15, "Titanium alloy": 6},
		"desc": "Your guns reach 20% further."},
	{"key": "rust_jury", "fac": "rust", "name": "Clan scrap flingers", "goods": 6, "model": "vx_sh_sgun_cannon",
		"mats": {"Steel": 12, "Machinery": 2, "Titanium alloy": 4},
		"desc": "+15% damage from ballistic guns: cannons, scatterguns and railguns."},
	{"key": "rust_salvage", "fac": "rust", "name": "Clan scavenger rigs", "goods": 6, "model": "vx_sh_part_tractor",
		"mats": {"Steel": 10, "Machinery": 3, "Copper wire": 10},
		"desc": "+50% credits and materials from the wrecks of warships."},
]

var g
var by_key := {}
var _bps: Array = []

func _init(game):
	g = game
	for d in DEFS:
		by_key[d.key] = d

func st() -> Dictionary:
	if not g.S.has("ftech"):
		g.S.ftech = {"parts": {}, "fit": {}}
	return g.S.ftech

# ----------------------------------------------------------------- goods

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

## Breaking rocks in Vharr space sometimes turns up a core (and costs
## standing, which factions.gd already handles).
func on_poach(fac: String):
	if fac == "vharr" and randf() < 0.35:
		add_goods("vharr", 1)
		g.notify("Recovered a Vharr core from the wreckage of their claim", GOODS.vharr.col)

func def(key: String) -> Dictionary:
	return by_key.get(key, {})

func of_faction(fac: String) -> Array:
	return DEFS.filter(func(d): return d.fac == fac)

## How many of their goods a part takes: fewer with an open trade treaty.
func need(key: String) -> int:
	var d := def(key)
	return int(ceil(int(d.goods) * (TRADE_K if g.diplomacy.has_treaty(str(d.fac), "trade") else 1.0) - 0.0001))

## "4 Vharr cores" still missing ("" when you have enough).
func short(key: String) -> String:
	var d := def(key)
	var miss := need(key) - goods_of(str(d.fac))
	return "%d more %s" % [miss, GOODS[d.fac].name] if miss > 0 else ""

## The parts as bench blueprints; everybody knows them, the goods are the gate.
func bps() -> Array:
	if _bps.is_empty():
		for d in DEFS:
			var m := {}
			for k in d.mats:
				m[g.crafting.res_index(str(k))] = int(d.mats[k])
			_bps.append({"key": d.key, "kind": "alien", "name": d.name, "desc": d.desc, "tier": 2, "known": true, "fac": d.fac, "model": d.model,
				"mats": m, "time": TIME, "price": 0, "sources": []})
	return _bps

# ----------------------------------------------------------------- parts

## Finished parts that are on no ship.
func loose(key: String) -> int:
	return int(st().parts.get(key, 0))

func add_part(key: String, n := 1):
	st().parts[key] = maxi(0, loose(key) + n)

## The foreign part on a hull of yours ("" with none).
func on(hid: int) -> String:
	return str(st().fit.get(str(hid), ""))

## Whether the ship you fly has it.
func flown(key: String) -> bool:
	return on(int(g.S.hull_id)) == key

func fit_lock(key: String, hid: int) -> String:
	if loose(key) <= 0:
		return "You have no loose one"
	if on(hid) == key:
		return "Already fitted"
	if not g.S.hull_owned.has(hid):
		return "You don't own this ship"
	if g.purchases.refit.rented(hid):
		return "Rented ships can't be modded"
	if on(hid) == "" and g.crafting.used_slots(hid) >= g.crafting.slots(hid):
		return "All %d craft slots are full: take a mod apart first" % g.crafting.slots(hid)
	return ""

## Put a loose part on a ship. The one it had comes off whole.
func fit(key: String, hid: int) -> bool:
	if fit_lock(key, hid) != "":
		return false
	if on(hid) != "":
		add_part(on(hid))
	add_part(key, -1)
	st().fit[str(hid)] = key
	g.audio.play("equip", g.S.player)
	return true

func take_off(hid: int):
	if on(hid) != "":
		add_part(on(hid))
		st().fit.erase(str(hid))

## Your ships that have this part.
func ships(key: String) -> Array:
	return st().fit.keys().filter(func(h): return st().fit[h] == key).map(func(h): return str(g.db.hull(int(h)).name))

# --------------------------------------------------------------- effects

## Damage of a gun type on the ship you fly.
func gun_k(k: String) -> float:
	if ENERGY.has(k):
		return LANCE if flown("vharr_lance") else 1.0
	return FLING if flown("rust_jury") else 1.0

func reach_k() -> float:
	return REACH if flown("concord_focus") else 1.0

func shield_k() -> float:
	return SHIELD if flown("concord_shield") else 1.0

func salvage_k() -> float:
	return SCAVENGE if flown("rust_salvage") else 1.0
