extends RefCounted
## What is in the crates you open on foot. derelict.gd crate_loot() calls
## roll() the first time a lid comes up; every place with crates goes through it.
##
## A crate has a little cash, now and then something to patch you up, and a few
## picks from TABLE. Each pick rolls a band first (ODDS, by the job's tier) and
## then a line in it, so an Easy job can hold a Relic gun and an Elite one holds
## them often. The bands are the guns' own rarities (personal.gd RARITY).
##
## Never in a crate: what a named boss carries and what is only made from a
## giant's parts (bosses.gd earned(), earned_gun()).

const Bosses := preload("res://src/onfoot/bosses.gd")
const Boosts := preload("res://src/onfoot/boosts.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Guns := preload("res://src/onfoot/gun_data.gd")
const Loadout := preload("res://src/onfoot/loadout.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")
const Suits := preload("res://src/onfoot/suits.gd")

## Chance (percent) of a pick being Rare, Epic and Relic, by tier: 1 Easy to
## 5 Elite. A vault crate rolls VAULT_UP rows further down.
const ODDS := [[], [22.0, 3.0, 0.2], [25.0, 4.5, 0.4], [28.0, 6.0, 0.7], [31.0, 8.0, 1.1], [34.0, 10.0, 1.6], [38.0, 15.0, 3.0], [40.0, 20.0, 5.0]]
const VAULT_UP := 2
const PICKS := [2, 4]            # fewest and most; one more from MORE_TIER up, two more in a vault crate
const MORE_TIER := 3

## band -> lines of [weight, what, fewest, most]. what: a loadout.gd item key,
## or one of the words _item() knows.
const TABLE := [
	[[14, "chip", 1, 3], [12, "cell", 1, 3], [12, "parts", 1, 3], [10, "meds", 1, 3], [8, "tags", 2, 6], [8, "dish", 1, 1], [8, "supply", 1, 1],
		[9, "gun", 1, 1], [9, "armour", 1, 1], [3, "pack", 1, 1]],
	[[12, "watch", 1, 1], [10, "gold", 1, 1], [8, "relic", 1, 1], [8, "chip", 3, 5], [10, "stim", 1, 1], [8, "local", 1, 1],
		[20, "gun", 1, 1], [18, "armour", 1, 1], [6, "pack", 1, 1]],
	[[12, "diamond", 1, 1], [10, "codes", 1, 1], [8, "core", 1, 1], [8, "gold", 2, 4], [6, "relic", 2, 3], [6, "cooked", 1, 2],
		[22, "gun", 1, 1], [16, "armour", 1, 1], [10, "regional", 1, 1], [5, "pack", 1, 1]],
	[[14, "jewel", 1, 1], [12, "deed", 1, 1], [12, "cash", 1, 1], [8, "diamond", 2, 3], [44, "gun", 1, 1], [10, "regional", 3, 3]],
]
## Whose guns turn up (percent): the crew you are robbing, the gun shop round
## here, and otherwise any house in the galaxy.
const GUN_CREW := 40
const GUN_SHOP := 30
const CASH_MINUTES := 3.0        # a strongbox: this many minutes of paid work at the job's tier

static func roll(room, c: Dictionary) -> Array:
	var rng: RandomNumberGenerator = room.rng
	var tier: int = room.tier_n()
	var vault := bool(c.get("rare", false))
	var its: Array = [{"k": "cr", "n": room.found_cr(rng.randi_range(80, 300) * tier)}]
	if rng.randf() < 0.4:
		its.append({"k": "medpen", "n": 1})
	if rng.randf() < 0.3:
		its.append({"k": "grenade", "n": 1})
	if rng.randf() < 0.35:
		its.append({"k": "mag:" + room.loot_mag_gun(), "n": rng.randi_range(1, 2)})
	var picks := rng.randi_range(PICKS[0], PICKS[1]) + (1 if tier >= MORE_TIER else 0) + (2 if vault else 0)
	for i in range(picks):
		its.append_array(pick(room, band(rng, tier + (VAULT_UP if vault else 0))))
	return its

## A band for one pick: 0 Common to 3 Relic.
static func band(rng: RandomNumberGenerator, row: int) -> int:
	var o: Array = ODDS[clampi(row, 1, ODDS.size() - 1)]
	var r := rng.randf() * 100.0
	for b in [3, 2, 1]:
		r -= float(o[b - 1])
		if r < 0.0:
			return b
	return 0

## One line of a band, as items.
static func pick(room, b: int) -> Array:
	var rng: RandomNumberGenerator = room.rng
	var total := 0
	for l in TABLE[b]:
		total += int(l[0])
	var r := rng.randi() % total
	for l in TABLE[b]:
		r -= int(l[0])
		if r < 0:
			return _item(room, b, str(l[1]), rng.randi_range(int(l[2]), int(l[3])))
	return []

static func _any(rng: RandomNumberGenerator, l: Array):
	return l[rng.randi() % l.size()]

static func _item(room, b: int, what: String, n: int) -> Array:
	var rng: RandomNumberGenerator = room.rng
	var g = room.g
	var si: int = g.db.system_of(int(room.mission.get("wi", g.S.current)))
	var reg: String = g.casting.region(si)
	var k := what
	match what:
		"cash":
			k = "cr"
			n = room.found_cr(int(g.pay.job_pay(room.tier_n() - 1, CASH_MINUTES)))
		"dish":
			k = "food:" + str(_any(rng, g.casting.dishes(reg) + ["ration"]))
		"supply":
			k = "boost:" + str(_any(rng, Boosts.SUPPLIES))
		"stim":
			k = "boost:" + str(_any(rng, Boosts.STIMS))
		"local":
			k = "boost:" + str(_any(rng, [Boosts.LOCAL[reg].stim, Boosts.LOCAL[reg].nade]))
		"cooked":
			k = "boost:" + str(_any(rng, Boosts.COOKED))
		"gun":
			k = GunMods.found("gun:%s:%d" % [gun(room, si), b], rng)      # the better ones may carry an attachment
		"armour":
			k = "suit:%s:%s" % [_any(rng, Suits.SLOTS), _any(rng, sets(b + 1))]
		"regional":
			# at the top it is the whole suit
			var s := Bosses.local_set(reg)
			if n >= Suits.SLOTS.size():
				return Suits.SLOTS.map(func(sl): return {"k": "suit:%s:%s" % [sl, s], "n": 1})
			k = "suit:%s:%s" % [_any(rng, Suits.SLOTS), s]
		"pack":
			k = "suit:pack:" + str(_any(rng, Suits.PACK_ORDER.filter(func(p): return int(Suits.PACKS[p].cls) == b)))
	return [{"k": k, "n": n}]

static func gun(room, si: int) -> String:
	var rng: RandomNumberGenerator = room.rng
	var r := rng.randi() % 100
	if r < GUN_CREW and room.LOOT_GUNS.has(str(room.mission.foe)):
		return str(_any(rng, room.LOOT_GUNS[str(room.mission.foe)]))
	if r < GUN_CREW + GUN_SHOP:
		return str(_any(rng, room.g.casting.house_guns(si)))
	return str(_any(rng, Guns.guns_of(str(_any(rng, Guns.HOUSES.keys())))))

## Sets of a tier that any shop may sell.
static func sets(tier: int) -> Array:
	return Bosses.sold_sets().filter(func(k): return int(Suits.SETS[k].tier) == tier)

# ------------------------------------------------------- how good a thing is

## The band of any item in a container, for its label and what goes on top.
static func band_of(k: String) -> int:
	return Rarity.of(k)

## Credits first, then the best of it.
static func sort(its: Array) -> Array:
	var rank := func(e): return 9 if str(e.k) == "cr" else band_of(str(e.k))
	var out: Array = []
	for b in [9, 3, 2, 1, 0]:
		out.append_array(its.filter(func(e): return rank.call(e) == b))
	return out

## The best thing in there: its key, or "" when it is all Common or Rare.
static func best(its: Array) -> String:
	var top := ""
	for e in its:
		if str(e.k) != "cr" and band_of(str(e.k)) >= 2 and (top == "" or band_of(str(e.k)) > band_of(top)):
			top = str(e.k)
	return top

## Cover everything in a crate just opened or on a body just down (people,
## robots, animals, giants), for the search to uncover one by
## one (ui/loot_reveal.gd): the credits, then up to the best of it last.
static func cover(its: Array) -> Array:
	var out: Array = sort(its)
	out.reverse()
	out = out.filter(func(e): return str(e.k) == "cr") + out.filter(func(e): return str(e.k) != "cr")
	for e in out:
		e["hid"] = 1
	return out

## The best tier among the things you've found and left in there.
static func glow_of(its: Array) -> int:
	var r := 0
	for e in its:
		if not e.has("hid"):
			r = maxi(r, band_of(str(e.k)))
	return r
