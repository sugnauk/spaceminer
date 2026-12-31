extends RefCounted
## Local makes (v0.55): every outpost has a workshop whose range is sold
## nowhere else. Reached as g.sites.capitals.makes.
##
## A workshop's make has two traits (TRAITS) picked from its site key, so
## it is the same in every save of that galaxy and differs from outpost to
## outpost. Its range is GUNS personal weapons and SHIP ship weapons built
## to that make: the base item's stats with the traits applied, under the
## workshop's own name ("Vulcan-made Lancer rifle").
##
## Personal guns you buy carry the make in their weapon record
## ({key, r, make}); personal.gd applies it in gun_stats() and gun_name().
## A ship weapon you buy is the base equipment item fitted with the make
## recorded in the "surface" store (local_fit by slot, local_owned list);
## ship.gd E() returns the made version while it is fitted, and fitting
## anything else from a shop clears it (purchases.gd equip()).

## Traits: multipliers for personal guns (dmg, rate, mag, reload, range,
## spread) and for ship weapons (sdmg, srange, energy, heat).
const TRAITS := [
	{"id": "forged", "label": "hard-hitting", "dmg": 1.18, "rate": 0.93, "sdmg": 1.18, "heat": 1.1},
	{"id": "long", "label": "long-barrelled", "range": 1.3, "spread": 0.7, "srange": 1.25},
	{"id": "drum", "label": "drum-fed", "mag": 1.6, "reload": 1.15, "energy": 0.9},
	{"id": "hair", "label": "hair-trigger", "rate": 1.22, "dmg": 0.94, "sdmg": 1.08, "heat": 1.12},
	{"id": "quick", "label": "quick-loading", "reload": 0.7, "energy": 0.85},
	{"id": "cool", "label": "cool-running", "spread": 0.8, "heat": 0.65},
	{"id": "heavy", "label": "heavy-calibre", "dmg": 1.32, "rate": 0.78, "spread": 1.15, "sdmg": 1.3, "energy": 1.2},
	{"id": "lean", "label": "lightweight", "rate": 1.1, "reload": 0.85, "energy": 0.75, "sdmg": 0.95},
]
const GunTricks := preload("res://src/onfoot/gun_tricks.gd")
const GunData := preload("res://src/onfoot/gun_data.gd")
const GUN_BASES := ["pistol", "smg", "rifle", "shotgun"]
const GUNS := 3
const SHIP := 2
const PRICE_K := 1.6
const SHOP_FORMS := ["%s Gunworks", "%s Arms Co-op", "%s Ironworks", "%s Armoury", "%s Forge"]

var g

func _init(game):
	g = game

# --------------------------------------------------------------- the make

static func _h(make: String, salt: int) -> int:
	return absi(hash(make + ":" + str(salt)))

## The make's two traits.
static func traits(make: String) -> Array:
	var a := _h(make, 1) % TRAITS.size()
	var b := _h(make, 2) % (TRAITS.size() - 1)
	if b >= a:
		b += 1
	return [TRAITS[a], TRAITS[b]]

static func mult(make: String, field: String) -> float:
	var m := 1.0
	for t in traits(make):
		m *= float(t.get(field, 1.0))
	return m

static func trait_text(make: String) -> String:
	var tr := traits(make)
	return "%s, %s" % [str(tr[0].label), str(tr[1].label)]

## The planet name a make comes from ("Vulcan"), from its outpost.
func origin(make: String) -> String:
	var s: Dictionary = g.sites.site(make) if g.get("sites") != null else {}
	if s.is_empty():
		return "Local"
	return str(g.db.planets[g.sites.planet_of(s)].name).split(" ")[0]

func prefix(make: String) -> String:
	return origin(make) + "-made"

func shop_name(make: String) -> String:
	return SHOP_FORMS[_h(make, 3) % SHOP_FORMS.size()] % origin(make)

# -------------------------------------------------------------- the range

## Ship weapons a workshop can build on: bought items, not crafted ones.
func ship_bases() -> Array:
	var out: Array = []
	var wl: Array = g.db.data.EQUIPMENT.weapon
	for i in range(wl.size()):
		if float(wl[i].get("cost", 0)) > 0.0 and not wl[i].get("craft", 0):
			out.append(i)
	return out

## The guns a workshop builds on: the range sold at the station in its
## system (gun_data.gd), or the plain ones when nobody knows where it is.
func bases_of(make: String) -> Array:
	if g.get("sites") != null and g.get("galaxy") != null:
		for s in g.sites.capitals.sites():
			if str(s.get("key", "")) == make and s.has("si"):
				return GunData.guns_of(GunData.house_of(g.galaxy.culture_key(int(s.si)))).duplicate()
	return GUN_BASES.duplicate()

## What a workshop sells: [{kind: "localgun" | "localship", key, make}].
func range_of(make: String) -> Array:
	var out: Array = []
	var guns: Array = bases_of(make)
	var k := _h(make, 4)
	for i in range(GUNS):
		var gk: String = guns[(k + i * 3) % guns.size()]
		guns.erase(gk)
		out.append({"kind": "localgun", "key": gk, "make": make})
	var sb := ship_bases()
	var k2 := _h(make, 5)
	for i in range(mini(SHIP, sb.size())):
		var si2: int = sb[(k2 + i) % sb.size()]
		sb.erase(si2)
		out.append({"kind": "localship", "key": si2, "make": make})
	return out

# ------------------------------------------------------------ ship weapons

func st() -> Dictionary:
	var s: Dictionary = g.sites.st()
	if not s.has("local_owned"):
		s["local_owned"] = []
	if not s.has("local_fit"):
		s["local_fit"] = {}
	return s

static func ship_tag(slot: String, i: int, make: String) -> String:
	return "%s:%d:%s" % [slot, i, make]

func owns_ship(i: int, make: String) -> bool:
	return (st().local_owned as Array).has(ship_tag("weapon", i, make))

func fitted_make(slot: String) -> String:
	if g.get("sites") == null:
		return ""
	return str(st().local_fit.get(slot, ""))

func clear_fit(slot: String):
	if g.get("sites") != null and st().local_fit.has(slot):
		st().local_fit.erase(slot)

var _eq_cache := {}

## The made version of an equipment item (cached).
func made_eq(base: Dictionary, make: String) -> Dictionary:
	var ck := str(base.get("name", "")) + "|" + make
	if _eq_cache.has(ck):
		return _eq_cache[ck]
	var d: Dictionary = base.duplicate()
	d.name = prefix(make) + " " + str(base.name)
	d.dmg = float(base.dmg) * mult(make, "sdmg")
	d.range = float(base.range) * mult(make, "srange")
	d.energy = float(base.energy) * mult(make, "energy")
	d.heat = float(base.heat) * mult(make, "heat")
	d["make"] = make
	_eq_cache[ck] = d
	return d

## For ship.gd E(): the fitted item, made when a local make is fitted.
func fitted_eq(slot: String, base: Dictionary) -> Dictionary:
	var mk := fitted_make(slot)
	if mk == "":
		return base
	return made_eq(base, mk)

# ------------------------------------------------------------- shop rows

func price(item: Dictionary) -> float:
	if str(item.kind) == "localgun":
		return float(roundi(float(g.personal.WEAPONS[str(item.key)].price) * PRICE_K / 50.0) * 50)
	return float(roundi(maxf(1500.0, float(g.db.eq("weapon", int(item.key)).cost) * PRICE_K) / 50.0) * 50)

func owns_gun(key: String, make: String) -> bool:
	var p = g.personal
	var all: Array = (p.st().guns as Array).duplicate()
	all.append_array(p.st().get("stowed", []))
	if g.get("gear") != null and g.gear.has_method("rack"):
		all.append_array(g.gear.rack())
	for gd in all:
		if gd is Dictionary and str(gd.get("key", "")) == key and str(gd.get("make", "")) == make:
			return true
	return false

## Shop card info, in the shape shop_items.gd info() uses.
func info(item: Dictionary) -> Dictionary:
	var mk := str(item.make)
	var d := {"name": "", "desc": "", "price": price(item), "lock": "", "owned": false, "verb": "Buy"}
	if str(item.kind) == "localgun":
		var w: Dictionary = g.personal.WEAPONS[str(item.key)]
		var s: Dictionary = g.personal.gun_stats({"key": str(item.key), "r": 0, "make": mk})
		d.name = prefix(mk) + " " + str(w.name)
		d.desc = "Built only at %s (%s): %d damage, %.1f shots a second, %d rounds, %d range." % [shop_name(mk), trait_text(mk), int(round(float(s.dmg))), float(s.rate), int(s.mag), int(s.range)]
		d.trick = str(GunTricks.TRICKS.get(str(w.get("trick", "")), ""))
		d.owned = owns_gun(str(item.key), mk)
		if d.owned:
			d.lock = "You own one"
	else:
		var i := int(item.key)
		var e := made_eq(g.db.eq("weapon", i), mk)
		d.name = str(e.name)
		d.desc = "Ship weapon built only at %s (%s): damage x%.2f, range %d, energy %.1f, heat %.1f." % [shop_name(mk), trait_text(mk), float(e.dmg), int(e.range), float(e.energy), float(e.heat)]
		d.owned = owns_ship(i, mk)
		if d.owned:
			d.price = 0.0
			d.verb = "Fit"
			d.lock = "Fitted" if fitted_make("weapon") == mk and int(g.S.equipment.weapon) == i else ""
	if d.lock == "" and not d.owned and float(g.S.credits) < float(d.price):
		d["short"] = true
	return d

func buy(item: Dictionary) -> bool:
	var d := info(item)
	if str(d.lock) != "":
		return false
	var mk := str(item.make)
	if str(item.kind) == "localgun":
		if float(g.S.credits) < float(d.price):
			g.notify("Not enough credits", Color("#ff8a4a"))
			return false
		var lo = g.get("loadout")
		if lo != null and not lo.can_carry(str(item.key)) and not lo.ship_room_gun():
			g.notify("No room: your loadout, inventory and weapon wall are full", Color("#ff8a4a"))
			return false
		g.S.credits = float(g.S.credits) - float(d.price)
		g.logbook.how = "bought"
		g.personal.add_gun(str(item.key), 0, mk)
		return true
	var i := int(item.key)
	if not d.owned:
		if float(g.S.credits) < float(d.price):
			g.notify("Not enough credits", Color("#ff8a4a"))
			return false
		g.S.credits = float(g.S.credits) - float(d.price)
		st().local_owned.append(ship_tag("weapon", i, mk))
	var owned: Array = g.S.owned.weapon
	if not owned.has(i):
		owned.append(i)
	g.S.equipment.weapon = i
	st().local_fit["weapon"] = mk
	g.ship.compute()
	return true
