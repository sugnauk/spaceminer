extends RefCounted
## The physical armoury: gun walls with a gun standing in each lit bay and
## suit pods with a whole suit standing in each, in your base's armoury
## (home_base.gd) and aboard every ship bigger than a fighter
## (ship_layout.gd). Walk up to a bay or a pod and press the interact key:
##   * a bay with a gun: take it; with no room for it, swap it for the gun
##     of its kind you carry, which goes up in its place;
##   * an empty bay: hang the gun in your hands (the last gun stays on you);
##   * a pod with a suit: suit up, and what you wore goes on that pod;
##   * an empty pod: step in and take your armour off.
## Guns stay in the base's list (home.gd guns()) or the ship's rack
## (gear.gd rack()); suits are the armour you own and aren't wearing,
## grouped by set, each kept on its own pod (S.gear.pods).
## Models: art/voxel/pipeline/armoury.py (vx_arm_*).

const Suits := preload("res://src/onfoot/suits.gd")
const Personal := preload("res://src/onfoot/personal.gd")

const V := 1.5
## Gun bays in a wall, voxels from its centre (vx_arm_wall).
const BAY_X := [-12, -4, 4, 12]
const BAYS := 4
## A pod's base is 2 voxels high: the suit stands on it.
const POD_LIFT := 3.0
const SLOTS := ["helmet", "torso", "legs"]
const CYAN := Color(0.35, 0.9, 1.0)
const LAYER := {"helmet": 60, "torso": 61, "legs": 61}

# ------------------------------------------------------------------- guns

## Where a bay's guns are kept: "base" (your base's armoury) or "ship".
static func store(g, where: String) -> Array:
	if where == "base":
		return g.home.guns()
	return g.gear.rack() if g.get("gear") != null else []

static func cap(g, where: String) -> int:
	if where == "base":
		return g.home.gun_cap()
	return int(g.gear.capacity().guns) if g.get("gear") != null else 0

static func gun_name(key: String) -> String:
	return str(Personal.WEAPONS.get(key, {}).get("name", key.capitalize()))

static func _key(gd: Dictionary) -> String:
	return str(gd.get("key", "pistol"))

## The ready gun a bay's gun would swap with: the one in your hands if it's
## the same kind, else the last of that kind. -1 if none.
static func swap_for(g, key: String) -> int:
	var eq: Array = g.loadout.equipped()
	var cls: String = g.personal.gun_cls(key)
	var drawn := clampi(int(g.personal.st().gun), 0, eq.size() - 1) if not eq.is_empty() else -1
	if drawn >= 0 and g.personal.gun_cls(_key(eq[drawn])) == cls:
		return drawn
	for j in range(eq.size() - 1, -1, -1):
		if g.personal.gun_cls(_key(eq[j])) == cls:
			return j
	return -1

## The prompt at bay i: "Take the DMR", "Swap your Rifle for the DMR",
## "Hang your Rifle here".
static func bay_prompt(g, where: String, i: int) -> String:
	var st := store(g, where)
	if i < st.size():
		var key := _key(st[i])
		if g.loadout.can_carry(key):
			return "Take the %s" % gun_name(key)
		var j := swap_for(g, key)
		if j >= 0:
			return "Swap your %s for the %s" % [gun_name(_key(g.loadout.equipped()[j])), gun_name(key)]
		return "%s  ·  no room to carry it" % gun_name(key)
	var eq: Array = g.loadout.equipped()
	if eq.size() <= 1:
		return "Empty bay  ·  your last gun stays with you"
	if st.size() >= cap(g, where):
		return "Gun wall full"
	return "Hang your %s here" % gun_name(_key(g.personal.gun()))

## Use bay i. Returns true when a gun moved. The armoury tops up your
## spare magazines for whatever you now carry (shops stage 2).
static func use_bay(g, where: String, i: int) -> bool:
	var moved := _use_bay(g, where, i)
	g.loadout.restock()
	return moved

static func _use_bay(g, where: String, i: int) -> bool:
	var st := store(g, where)
	var eq: Array = g.loadout.equipped()
	if i < st.size():
		var gd: Dictionary = st[i]
		var key := _key(gd)
		if g.loadout.can_carry(key):
			st.remove_at(i)
			var to: String = g.loadout.give_gun(gd, false)
			if to == "":
				st.insert(i, gd)
				return false
			if to == "loadout":
				g.personal.st().gun = maxi(0, eq.find(gd))
			g.notify("Took the %s%s" % [gun_name(key), " (into your pack)" if to == "stowed" else ""], CYAN)
			return true
		var j := swap_for(g, key)
		if j < 0:
			g.notify("No room to carry the %s" % gun_name(key), Color("#ff8a4a"))
			return false
		var old: Dictionary = eq[j]
		eq[j] = gd
		st[i] = old
		g.loadout.sort_ready()
		g.personal.st().gun = maxi(0, eq.find(gd))
		g.notify("Swapped your %s for the %s" % [gun_name(_key(old)), gun_name(key)], CYAN)
		return true
	if eq.size() <= 1:
		g.notify("Your last gun stays with you", Color("#ff8a4a"))
		return false
	var drawn := clampi(int(g.personal.st().gun), 0, eq.size() - 1)
	var name := gun_name(_key(eq[drawn]))
	var ok: bool = g.home.gun_to_base(drawn) if where == "base" else g.gear.gun_to_ship(drawn)
	if ok:
		g.notify("Hung your %s on the wall" % name, CYAN)
	else:
		g.notify("Gun wall full", Color("#ff8a4a"))
	return ok

# ------------------------------------------------------------------ suits

## Stored armour grouped into suits, one per pod: [{key, helmet, torso,
## legs}] ({} for an empty pod). A suit keeps its pod (S.gear.pods) until
## it's worn or sold; new ones take the first empty pod.
static func suits(g) -> Array:
	if g.get("gear") == null:
		return []
	var by := {}
	for sl in SLOTS:
		var keys: Array = g.gear.stored_armour() if sl == "torso" else (g.gear.stored_helmets() if sl == "helmet" else g.gear.stored_legs())
		for k in keys:
			var key := str(k)
			if not by.has(key):
				by[key] = {"key": key, "helmet": "", "torso": "", "legs": ""}
			by[key][sl] = key
	var gst: Dictionary = g.gear.st()
	if not gst.get("pods") is Array:
		gst["pods"] = []
	var pods: Array = gst.pods
	for i in range(pods.size()):
		if not by.has(str(pods[i])):
			pods[i] = ""
	var fresh: Array = []
	for k in Suits.SET_ORDER + by.keys():
		if by.has(k) and not pods.has(k) and not fresh.has(k):
			fresh.append(k)
	for k in fresh:
		var gap := pods.find("")
		if gap >= 0:
			pods[gap] = k
		else:
			pods.append(k)
	while not pods.is_empty() and str(pods.back()) == "":
		pods.pop_back()
	var out: Array = []
	for k in pods:
		out.append(by.get(str(k), {}))
	return out

static func suit_name(g, e: Dictionary) -> String:
	var k := str(e.get("key", ""))
	if Suits.SETS.has(k):
		return str(Suits.SETS[k].name)
	for sl in SLOTS:
		if str(e.get(sl, "")) != "":
			return str(g.personal.info(sl, str(e[sl])).get("name", k))
	return k

## Armour you have on (not clothes, the flight suit or a cosmetic helmet's
## absence): {slot: key}.
static func worn(g) -> Dictionary:
	var lk: Dictionary = g.personal.look()
	var out := {}
	for sl in SLOTS:
		var k := str(lk.get(sl, ""))
		if k == "":
			continue
		if sl == "torso" and bool(g.personal.TORSO.get(k, {}).get("clothes", false)):
			continue
		out[sl] = k
	return out

static func pod_prompt(g, i: int) -> String:
	var list := suits(g)
	var e: Dictionary = list[i] if i < list.size() else {}
	if e.is_empty():
		return "Step in: take your armour off" if not worn(g).is_empty() else "Empty suit pod"
	var parts: Array = []
	for sl in SLOTS:
		if str(e[sl]) != "":
			parts.append({"helmet": "helmet", "torso": "core", "legs": "legs"}[sl])
	return "Suit up: %s (%s)" % [suit_name(g, e), ", ".join(parts)]

## Use pod i: suit up from it, or store what you wear in it. Returns true
## when anything changed (the caller plays the suit-up flash).
static func use_pod(g, i: int) -> bool:
	var list := suits(g)
	var e: Dictionary = list[i] if i < list.size() else {}
	var had := worn(g)
	var pods: Array = g.gear.st().pods
	if e.is_empty():
		if had.is_empty():
			return false
		for sl in had:
			g.gear.store_worn(sl)
		_set_pod(pods, i, str(had.get("torso", had.values()[0])))
		g.notify("Armour off and into the pod", CYAN)
		return true
	var on: Array = []
	for sl in SLOTS:
		if str(e[sl]) != "" and g.gear.wear_stored(sl, str(e[sl])):
			on.append(sl)
	if on.is_empty():
		return false
	# what you wore goes up on this pod
	var off := ""
	for sl in ["torso", "legs", "helmet"]:
		if on.has(sl) and had.has(sl) and str(had[sl]) != str(e[sl]):
			off = str(had[sl])
			break
	_set_pod(pods, i, off)
	g.notify("Suited up: %s" % suit_name(g, e), CYAN)
	return true

static func _set_pod(pods: Array, i: int, key: String):
	var at := pods.find(key)
	if at >= 0 and at != i:
		pods[at] = ""
	while pods.size() <= i:
		pods.append("")
	pods[i] = key

# ---------------------------------------------------------------- drawing

## World position of bay k in a wall drawn at p.
static func bay_pos(p: Vector2, k: int) -> Vector2:
	return p + Vector2(float(BAY_X[k]) * V, 3.0)

## A gun wall at p (against a north wall) with guns[first..first+3] in its
## bays. lit: the bay you're at (0-3), -1 for none.
static func draw_wall(v, p: Vector2, guns: Array, first: int, tint: Color, lift: float, order: float, lit := -1):
	v.put("vx_arm_wall", p, 0.0, 1.0, tint, lift, order)
	for k in range(BAYS):
		var gi := first + k
		var bp := bay_pos(p, k)
		if gi < guns.size():
			v.put("vx_int_gun_" + str(guns[gi]), bp, 0.0, 1.0, tint, lift + 3.0, order + 1.0)
		if k == lit:
			v.add_light(bp + Vector2(0, 4), lift + 18.0, 34.0, CYAN, 1.1)
	v.add_light(p + Vector2(0, 8), lift + 30.0, 60.0, CYAN, 0.35)

## A suit pod at p with suit e standing in it ({} for empty).
static func draw_pod(v, p: Vector2, e: Dictionary, tint: Color, lift: float, order: float, lit := false):
	v.put("vx_arm_pod", p, 0.0, 1.0, tint, lift, order)
	var l := lift + POD_LIFT
	if not e.is_empty():
		var lg := str(e.get("legs", ""))
		if lg != "" and v.has_sprite("vx_chr_legs_%s_idle" % lg):
			v.put("vx_chr_legs_%s_idle" % lg, p, PI * 0.5, 1.0, Color(61.0 / 255.0, 0, 0, 1), l, order + 0.005)
		var tr := str(e.get("torso", ""))
		if tr != "":
			v.put("vx_chr_torso_" + tr, p, PI * 0.5, 1.0, Color(61.0 / 255.0, 0, 0, 1), l, order + 0.01)
			Personal.put_arms(v, tr, "idle", p, PI * 0.5, Color(61.0 / 255.0, 0, 0, 1), l, order + 0.012)
		var hl := str(e.get("helmet", ""))
		if hl != "":
			v.put("vx_chr_helmet_" + hl, p, PI * 0.5, 1.0, Color(60.0 / 255.0, 0, 0, 1), l, order + 0.02)
	v.add_light(p + Vector2(0, 2), lift + 26.0, 30.0 if not lit else 44.0, CYAN, 0.55 if not lit else 1.2)

## The suit-up flash: a ring of light rising through the pod (k 0..1).
static func draw_flash(v, p: Vector2, lift: float, k: float):
	v.add_light(p, lift + 6.0 + 30.0 * k, 50.0 * (1.0 - k) + 10.0, Color(0.7, 0.97, 1.0), 2.0 * (1.0 - k))
