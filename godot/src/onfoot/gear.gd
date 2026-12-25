extends RefCounted
## Personal items on your body and in your ship's storage (v0.24).
##
## Body slots: a helmet and a torso layer (what personal.gd's look wears),
## v0.35: legs and a backpack too, and weapons by suit class (loadout.gd), a medpen belt (personal.MEDPEN_MAX) and a food
## pouch (POUCH_MAX).
## Ship storage, sized by the hull's role-fitted interior (ship_layout.gd):
##   * weapon wall: one gun per slot (GUNS_PER_WALL a wall; a fighter's tiny
##     locker takes one);
##   * fridge: food packs (ship_layout.gd per_fridge() each, more in a bigger ship), drawn on its shelves;
##   * med station: spare medpens;
##   * armour stands and lockers: armour, clothes and helmets you own but
##     aren't wearing (personal.gd's owned lists, so nothing is copied).
## Food bought when you've already eaten is packed to take away, and
## medpens bought with a full belt go to the med station.
##
## State: S.gear (store): {rack: [{key, r}], fridge: {food: n},
## pouch: {food: n}, medcab: n, pods: [suit key or ""] (which suit stands
## in which pod, stations/armoury_wall.gd)}. Guns on your body stay in S.char.guns.

const ShipLayout := preload("res://src/stations/ship_layout.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")

var g
var store_key := "gear"

const BODY_GUNS := 2
const POUCH_MAX := 3

var _cap_key := ""
var _cap := {}

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"rack": [], "fridge": {}, "pouch": {}, "medcab": 0, "pods": []}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func p():
	return g.personal

# --------------------------------------------------------------- capacity

## The current hull's fit-out (its ShipLayout, built without a scene).
func layout_for(hi: int):
	var h: Dictionary = g.db.hull(hi)
	var dims := Vector2(72, 40)
	var path := "res://assets/voxel/vx_ship_%s.json" % str(h.key)
	if FileAccess.file_exists(path):
		var j = JSON.parse_string(FileAccess.get_file_as_string(path))
		if j is Dictionary:
			dims = Vector2(float(j.get("w", 72)), float(j.get("h", 40))) * float(j.get("fine", 1.0))
	var lay = ShipLayout.new(str(h.key), Vector2.ZERO, dims, h)
	lay.build(null, 0.0)
	return lay

## Storage space aboard: {guns, food, meds, stands, lockers}.
func capacity() -> Dictionary:
	var k := str(g.S.hull_id)
	if k != _cap_key:
		_cap_key = k
		_cap = layout_for(int(g.S.hull_id)).capacity()
	return _cap

# ------------------------------------------------------------------- body

func body_guns() -> Array:
	return p().st().guns

func rack() -> Array:
	return st().rack

func count(d: Dictionary) -> int:
	var n := 0
	for k in d:
		n += int(d[k])
	return n

func _add(d: Dictionary, k: String, n: int):
	d[k] = int(d.get(k, 0)) + n
	if int(d[k]) <= 0:
		d.erase(k)

# ------------------------------------------------------------------- guns

## Hang a carried gun on the weapon wall. The last gun stays on you.
func gun_to_ship(i: int) -> bool:
	var gs: Array = body_guns()
	if i < 0 or i >= gs.size() or gs.size() <= 1 or rack().size() >= int(capacity().guns):
		return false
	var gd: Dictionary = gs[i]
	gs.remove_at(i)
	rack().append(gd)
	var ps: Dictionary = p().st()
	ps.gun = clampi(int(ps.gun) if int(ps.gun) < i else int(ps.gun) - 1, 0, gs.size() - 1)
	return true

func gun_to_body(i: int) -> bool:
	var rk: Array = rack()
	if i < 0 or i >= rk.size() or not g.loadout.can_carry(str(rk[i].get("key", "pistol"))):
		return false
	g.loadout.give_gun(rk[i], false)
	rk.remove_at(i)
	return true

# ----------------------------------------------------------- armour, clothes

func _stored(slot: String, clothes) -> Array:
	var out: Array = []
	var worn := str(p().look().get(slot, ""))
	for k in p().st().owned.get(slot, []):
		var key := str(k)
		if key == "" or key == worn:
			continue
		if clothes != null and bool(p().TORSO.get(key, {}).get("clothes", false)) != clothes:
			continue
		out.append(key)
	return out

## Armour on the stands (owned, not worn), clothes in the lockers, helmets.
func stored_armour() -> Array:
	return _stored("torso", false)

func stored_clothes() -> Array:
	return _stored("torso", true)

func stored_helmets() -> Array:
	return _stored("helmet", null)

## v0.35 suit legs and backpacks in storage.
func stored_legs() -> Array:
	return _stored("legs", null)

func stored_packs() -> Array:
	return _stored("pack", null)

## Everything wearable in storage: [[slot, key], ...] (armour, clothes,
## helmets, legs, packs).
func stored_pieces() -> Array:
	var out: Array = []
	for k in stored_armour() + stored_clothes():
		out.append(["torso", str(k)])
	for k in stored_helmets():
		out.append(["helmet", str(k)])
	for k in stored_legs():
		out.append(["legs", str(k)])
	for k in stored_packs():
		out.append(["pack", str(k)])
	return out

## "Marine core Mk II, Marine legs Mk II, Spacer's helmet".
func worn_text() -> String:
	var parts: Array = []
	var lk: Dictionary = p().look()
	for sl in ["helmet", "torso", "legs", "pack"]:
		var k := str(lk.get(sl, ""))
		if k != "" or sl == "torso":
			parts.append(str(p().info(sl, k).get("name", k)))
	return ", ".join(parts)

## Take off what's in a body slot ("torso" or "helmet") and store it.
func store_worn(slot: String) -> bool:
	if str(p().look().get(slot, "")) == "":
		return false
	return p().wear(slot, "")

## Put on a stored item (whatever was worn goes back into storage).
func wear_stored(slot: String, key: String) -> bool:
	return p().wear(slot, key)

# ------------------------------------------------------------- food, meds

func food_to_ship(k: String, n := 1) -> int:
	var m := mini(n, mini(int(st().pouch.get(k, 0)), int(capacity().food) - count(st().fridge)))
	if m <= 0:
		return 0
	_add(st().pouch, k, -m)
	_add(st().fridge, k, m)
	return m

func food_to_body(k: String, n := 1) -> int:
	var m := mini(n, mini(int(st().fridge.get(k, 0)), POUCH_MAX - count(st().pouch)))
	if m <= 0:
		return 0
	_add(st().fridge, k, -m)
	_add(st().pouch, k, m)
	return m

## Eat a stored pack (from the pouch first, then the fridge).
func eat(k: String) -> bool:
	var f: Dictionary = p().FOODS.get(k, {})
	if f.is_empty():
		return false
	if int(st().pouch.get(k, 0)) > 0:
		_add(st().pouch, k, -1)
	elif int(st().fridge.get(k, 0)) > 0:
		_add(st().fridge, k, -1)
	else:
		return false
	p().apply_food(k)
	g.notify("%s: %s on foot for %d minutes" % [str(f.name), p().food_text(f), int(f.mins)], Color("#8fe07a"))
	return true

## A food stall: eat now, or (not hungry) pack it to take away into the
## pouch, then the fridge.
func buy_food(k: String) -> bool:
	var f: Dictionary = p().FOODS.get(k, {})
	if f.is_empty():
		return false
	if p().wants(k):
		return p().eat(k)
	var where := ""
	if count(st().pouch) < POUCH_MAX:
		where = "pouch"
	elif count(st().fridge) < int(capacity().food):
		where = "fridge"
	else:
		g.notify("Pouch and fridge are full", Color("#ff8a4a"))
		return false
	if float(g.S.credits) < float(f.price):
		g.notify("Not enough credits", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - float(f.price)
	_add(st()[where], k, 1)
	g.notify("%s packed to take away (%s)" % [str(f.name), "pouch" if where == "pouch" else "ship's fridge"], Color("#8fe07a"))
	return true

func med_to_ship(n := 1) -> int:
	var ps: Dictionary = p().st()
	var m := mini(n, mini(int(ps.medpens), int(capacity().meds) - int(st().medcab)))
	if m <= 0:
		return 0
	ps.medpens = int(ps.medpens) - m
	st().medcab = int(st().medcab) + m
	return m

func med_to_body(n := 1) -> int:
	var ps: Dictionary = p().st()
	var m := mini(n, mini(int(st().medcab), int(p().MEDPEN_MAX) - int(ps.medpens)))
	if m <= 0:
		return 0
	st().medcab = int(st().medcab) - m
	ps.medpens = int(ps.medpens) + m
	return m

## Medpen shop: the belt first, then the med station.
func medpen_room() -> bool:
	return int(p().st().medpens) < int(p().MEDPEN_MAX) or int(st().medcab) < int(capacity().meds)

func buy_medpen() -> bool:
	if int(p().st().medpens) < int(p().MEDPEN_MAX):
		return p().buy_medpen()
	if int(st().medcab) >= int(capacity().meds) or float(g.S.credits) < float(p().MEDPEN_PRICE):
		return false
	g.S.credits = float(g.S.credits) - float(p().MEDPEN_PRICE)
	st().medcab = int(st().medcab) + 1
	g.notify("Belt full: the medpen goes in the ship's med station", Color("#8fe07a"))
	return true

# ---------------------------------------------------------------- display

## What the interior shows: guns for the weapon walls, armour and helmets
## for the stands, food units for the fridges.
func display() -> Dictionary:
	var guns: Array = []
	for gd in rack():
		guns.append(str(gd.get("key", "pistol")) + GunMods.tag(gd))
	var armour: Array = stored_armour()
	return {"guns": guns, "armour": armour, "helmets": stored_helmets(), "food": count(st().fridge)}
