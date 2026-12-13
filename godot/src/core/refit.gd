extends RefCounted
## Ship customisation (v0.24, ticket #78): paint schemes and small mods,
## bought per owned hull and stored per hull. Paint swaps a model's orange
## safety paint (materials orange/orange2) for a tint slot; mods are minor
## stat tweaks applied in ship.compute() and ship.gun_dps(). Both go with
## the ship when an uninsured hull is lost (purchases.lose_uninsured).
## Reached as g.purchases.refit.

## Tint slot the player's paint is written to, in the flight layer and the
## hangar. Free in both (flight: 60 beam, 62 exchange, 63 livery; hangar:
## 56 room, 57-61 suit).
const PAINT_SLOT := 54

## Named schemes. brand: the maker whose house colour it is ("" = any).
const PAINTS := [
	{"key": "hazard", "name": "Hazard Yellow", "col": "#f2c230", "brand": "Optimus Heavy Industries"},
	{"key": "warcrimson", "name": "WarTech Crimson", "col": "#c8323a", "brand": "WarTech Arms"},
	{"key": "glacier", "name": "Glacier Blue", "col": "#7fe6ff", "brand": "Helix Dynamics"},
	{"key": "fieldgreen", "name": "Field Green", "col": "#6fae5a", "brand": "Atlas Haulage"},
	{"key": "brass", "name": "Corvane Brass", "col": "#d8b25a", "brand": "Corvane Systems"},
	{"key": "nightshade", "name": "Nightshade", "col": "#8a5ae0", "brand": "Umbra Works"},
	{"key": "gunmetal", "name": "Gunmetal", "col": "#6a7480", "brand": ""},
	{"key": "arctic", "name": "Arctic White", "col": "#e4ebf0", "brand": ""},
	{"key": "midnight", "name": "Midnight", "col": "#26304a", "brand": ""},
	{"key": "teal", "name": "Reef Teal", "col": "#1fa89a", "brand": ""},
	{"key": "magenta", "name": "Neon Magenta", "col": "#d03a8a", "brand": ""},
]
## Paint price by hull class; a brand's own house colour costs half.
const PAINT_PRICE := {"S": 1500.0, "M": 4000.0, "L": 10000.0, "XL": 25000.0, "X": 50000.0}

## Small mods: one of each per ship. stat is read by ship.gd.
const MODS := [
	{"key": "thrusters", "name": "Tuned thrusters", "stat": "speed", "k": 0.04, "desc": "+4% top speed"},
	{"key": "capacitors", "name": "Gun capacitors", "stat": "guns", "k": 0.03, "desc": "+3% gun damage"},
	{"key": "gyros", "name": "Trimmed gyros", "stat": "turn", "k": 0.04, "desc": "+4% agility"},
	{"key": "focus", "name": "Focusing lenses", "stat": "mining", "k": 0.04, "desc": "+4% mining power"},
	{"key": "plating", "name": "Reinforced plating", "stat": "hull", "k": 0.05, "desc": "+5% hull"},
	{"key": "shieldtune", "name": "Shield tuning", "stat": "regen", "k": 0.04, "desc": "+4% shield regen"},
]
const MOD_PRICE := {"S": 3000.0, "M": 8000.0, "L": 20000.0, "XL": 45000.0, "X": 90000.0}

var g

func _init(game):
	g = game

static func paint_def(key: String) -> Dictionary:
	for p in PAINTS:
		if p.key == key:
			return p
	return {}

static func mod_def(key: String) -> Dictionary:
	for m in MODS:
		if m.key == key:
			return m
	return {}

## Paint key on a hull ("" = factory finish).
static func paint_of(S: Dictionary, i: int) -> String:
	return str(S.get("paint", {}).get(str(i), ""))

## Paint colour on a hull; alpha 0 = factory finish.
static func paint_color(S: Dictionary, i: int) -> Color:
	var p := paint_def(paint_of(S, i))
	return Color(str(p.col)) if not p.is_empty() else Color(0, 0, 0, 0)

static func mods_of(S: Dictionary, i: int) -> Array:
	return S.get("mods", {}).get(str(i), [])

## Crafted mod grades (v0.26, crafting.gd): Mk I/II/III bonus.
const CRAFT_GRADES := [0.0, 0.03, 0.04, 0.05]

## Bonus from the crafted mod on a stat of a hull (0 with none).
static func craft_k(S: Dictionary, i: int, stat: String) -> float:
	var f = S.get("crafting", {}).get("fitted", {}).get(str(i), {})
	if not f is Dictionary:
		return 0.0
	return float(CRAFT_GRADES[clampi(int(f.get(stat, 0)), 0, CRAFT_GRADES.size() - 1)])

## Stat multiplier from a hull's mods (1.0 with none). A bought mod and a
## crafted one on the same stat don't stack: the better one counts.
static func mult(S: Dictionary, i: int, stat: String) -> float:
	var k := 0.0
	for key in mods_of(S, i):
		var m := mod_def(str(key))
		if str(m.get("stat", "")) == stat:
			k += float(m.k)
	return 1.0 + maxf(k, craft_k(S, i, stat))

func paint_price(i: int, key: String) -> float:
	var h: Dictionary = g.db.hull(i)
	var c := float(PAINT_PRICE.get(str(h.get("cls", "S")), 1500.0))
	return c * 0.5 if house_paint(i, key) else c

## True when the scheme is the house colour of (one of) the hull's makers.
func house_paint(i: int, key: String) -> bool:
	var b := str(paint_def(key).get("brand", ""))
	return b != "" and str(g.db.hull(i).get("brand", "")).contains(b)

func mod_price(i: int) -> float:
	return float(MOD_PRICE.get(str(g.db.hull(i).get("cls", "S")), 3000.0))

## Schemes already bought for a hull: switching back to one is free.
func paints_owned(i: int) -> Array:
	return g.S.get("paints", {}).get(str(i), [])

## Buy (or re-apply an owned) scheme on an owned hull. "" = factory, free.
func apply_paint(i: int, key: String) -> bool:
	if not g.S.hull_owned.has(i) or rented(i) or (key != "" and paint_def(key).is_empty()):
		return false
	if not g.S.has("paint"):
		g.S.paint = {}
	if not g.S.has("paints"):
		g.S.paints = {}
	if key != "" and not paints_owned(i).has(key):
		var c := paint_price(i, key)
		if float(g.S.credits) < c:
			g.notify("Not enough credits for the paint job", Color("#ff8a4a"))
			return false
		g.S.credits = float(g.S.credits) - c
		if not g.S.paints.has(str(i)):
			g.S.paints[str(i)] = []
		g.S.paints[str(i)].append(key)
	if key == "":
		g.S.paint.erase(str(i))
	else:
		g.S.paint[str(i)] = key
	g.audio.play("equip", g.S.player)
	return true

## Rented hulls (rentals.gd) can't be customised.
func rented(i: int) -> bool:
	return g.get("purchases") != null and g.purchases.get("rentals") != null and g.purchases.rentals.is_rented(i)

func can_mod(i: int, key: String) -> bool:
	return g.S.hull_owned.has(i) and not rented(i) and not mod_def(key).is_empty() and not mods_of(g.S, i).has(key)

func buy_mod(i: int, key: String) -> bool:
	if not can_mod(i, key):
		return false
	var c := mod_price(i)
	if float(g.S.credits) < c:
		g.notify("Not enough credits for the mod", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - c
	if not g.S.has("mods"):
		g.S.mods = {}
	if not g.S.mods.has(str(i)):
		g.S.mods[str(i)] = []
	g.S.mods[str(i)].append(key)
	g.ship.compute()
	g.audio.play("upgrade", g.S.player)
	return true

## A lost hull takes its paint and mods with it.
func strip(i: int):
	for k in ["paint", "paints", "mods"]:
		if g.S.has(k):
			g.S[k].erase(str(i))
	if g.S.has("crafting") and g.S.crafting.has("fitted"):
		g.S.crafting.fitted.erase(str(i))

# ------------------------------------------------- hull sheet text
## Shared by the shipyard window and the exchange showroom cards.

## "2×L, 1×M" from a list of mount sizes, biggest first. mining: only the
## "m" mining mounts, else only the combat ones.
static func mounts_text(sizes: Array, mining: bool) -> String:
	var n := {}
	for sz in sizes:
		var s2 := str(sz)
		if s2.ends_with("m") != mining:
			continue
		s2 = s2.trim_suffix("m")
		n[s2] = int(n.get(s2, 0)) + 1
	var parts: Array = []
	for sz in ["XL", "L", "M", "S"]:
		if n.has(sz):
			parts.append("%d×%s" % [int(n[sz]), sz])
	return ", ".join(parts) if not parts.is_empty() else "none"

## Fixed guns, turrets and (separately) mining mounts.
static func loadout_text(h: Dictionary) -> String:
	var t := "Guns " + mounts_text(h.get("guns", []), false) + "  •  Turrets " + mounts_text(h.get("turrets", []), false)
	var m := mounts_text(h.get("guns", []) + h.get("turrets", []), true)
	return t + ("  •  Mining " + m if m != "none" else "")
