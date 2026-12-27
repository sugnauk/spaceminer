extends RefCounted
## Things you dropped on the floor (UI overhaul stage 1): guns, suit pieces,
## loot, medpens, grenades and food lying where you put them down on foot,
## for you (or anyone) to pick up again with the interact key or from the
## inventory screen's Nearby panel.
##
## Where you can drop: the on-foot scenes that answer floor_area() (contract
## sites, planet surfaces, boarded ships and the prison through derelict.gd,
## your ship's deck in a hangar or aboard in space through hangar.gd, and your
## base through home_base.gd). Station concourses and the sales halls don't:
## security clears anything left lying about.
##
## How long they stay: areas named "base" or "ship:<hull id>" are kept in the
## save for good; every other area (a site, a station hangar's deck outside
## your ship) lasts only while you're there, and is cleared when that scene
## closes (left()).
##
## Items use loadout.gd's container keys ("gun:<key>:<r>", "suit:<slot>:<key>",
## LOOT keys, "medpen", "grenade", "boost:<key>", "food:<key>"); a gun keeps its whole record
## in "gd" (maker and all). An item: {k, n, gd?, p: [x, y], a: angle}.
##
## State: S.floor (store): {"keep": {area: [item]}}; transient areas live in
## `areas` only.

const GunMods := preload("res://src/onfoot/gun_mods.gd")
const Loadout := preload("res://src/onfoot/loadout.gd")
const Rarity := preload("res://src/onfoot/rarity.gd")

var g
var store_key := "floor"
var areas := {}           # transient area -> [item]

## How close you must stand to pick something up, and how far the Nearby
## panel looks.
const REACH := 26.0
const NEAR := 70.0
## Most items kept lying in one area (the oldest go first past this).
const MAX_AREA := 40

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"keep": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

static func kept(area: String) -> bool:
	return area == "base" or area.begins_with("ship:")

func list(area: String) -> Array:
	if area == "":
		return []
	if kept(area):
		var keep: Dictionary = st().keep
		if not keep.has(area) or not keep[area] is Array:
			keep[area] = []
		return keep[area]
	if not areas.has(area):
		areas[area] = []
	return areas[area]

## The on-foot scene you're in, if it has a floor to drop things on.
func host():
	var sc = g.get("scenes")
	if sc != null and sc.has_method("in_mode") and sc.in_mode() and sc.get("mode_node") != null and is_instance_valid(sc.mode_node) and sc.mode_node.has_method("floor_area"):
		return sc.mode_node
	var ex = g.get("exchange")
	if ex != null and ex.get("node") != null and is_instance_valid(ex.node) and ex.node.has_method("floor_area"):
		return ex.node
	return null

## The area where you stand (a scene can hold two: your ship's deck and
## the floor round it).
func here() -> String:
	var h = host()
	return str(h.floor_area()) if h != null else ""

func areas_here() -> Array:
	var h = host()
	if h == null:
		return []
	return h.floor_areas() if h.has_method("floor_areas") else [str(h.floor_area())]

func _holder(it: Dictionary) -> Array:
	for a in areas_here():
		var l := list(str(a))
		if l.has(it):
			return l
	return []

## Whether you can put something down where you are, and why not.
func drop_lock() -> String:
	if here() != "":
		return ""
	var ex = g.get("exchange")
	if ex != null and ex.get("node") != null:
		return "Station security clears anything left lying about here"
	return "Drop things on foot: on a site, aboard your ship or at your base"

func spot() -> Vector2:
	var h = host()
	if h == null:
		return Vector2.ZERO
	var pl: Dictionary = h.player
	# just in front of your feet, a little scattered so piles spread out
	var face := float(pl.get("face", 0.0))
	var n := list(here()).size()
	return (pl.p as Vector2) + Vector2.from_angle(face) * 12.0 + Vector2.from_angle(float(n) * 2.4) * float(n % 4) * 3.0

## Put an item down where you stand. Takes it off you first: from your
## pack (pack items), your ready or spare guns (gun items with "from":
## "ready"/"stowed" and "i"), your belt and pouch. Returns true when dropped.
func drop(k: String, n := 1, src := {}) -> bool:
	var area := here()
	if area == "" or n <= 0:
		return false
	var lo = g.loadout
	var p = g.personal
	var it := {"k": k, "n": n}
	match lo.kind_of(k):
		"gun":
			var arr: Array = lo.equipped() if str(src.get("from", "")) == "ready" else lo.stowed()
			var i := int(src.get("i", -1))
			if i < 0 or i >= arr.size():
				return false
			if str(src.get("from", "")) == "ready" and arr.size() <= 1:
				g.notify("Your last weapon stays on you", Color("#ff8a4a"))
				return false
			var gd: Dictionary = arr[i]
			arr.remove_at(i)
			p.st().gun = clampi(int(p.st().gun), 0, maxi(0, lo.equipped().size() - 1))
			it = {"k": GunMods.item_key(gd), "n": 1, "gd": gd.duplicate(true)}
		"medpen":
			n = mini(n, int(p.st().medpens))
			p.st().medpens = int(p.st().medpens) - n
			it.n = n
		"grenade":
			n = mini(n, int(p.st().get("grenades", 0)))
			p.st().grenades = int(p.st().get("grenades", 0)) - n
			it.n = n
		"boost":
			n = -g.boosts.add(k.split(":")[1], -n)
			it.n = n
		"food":
			var fk := k.split(":")[1] if k.split(":").size() > 1 else ""
			var pouch: Dictionary = g.gear.st().pouch
			n = mini(n, int(pouch.get(fk, 0)))
			if n > 0:
				pouch[fk] = int(pouch[fk]) - n
				if int(pouch[fk]) <= 0:
					pouch.erase(fk)
			it.n = n
		"cr", "cargo":
			return false
		_:
			n = lo.pack_take(k, n)
			it.n = n
	if int(it.n) <= 0:
		return false
	var at := spot()
	it["p"] = [at.x, at.y]
	it["a"] = randf_range(-0.6, 0.6)
	var l := list(area)
	l.append(it)
	while l.size() > MAX_AREA:
		l.pop_front()
	if g.get("audio") != null:
		g.audio.play("tick", Vector2.ZERO, -4.0)
	return true

## Drop the gun in your hands (the drop key).
func drop_drawn() -> bool:
	var lo = g.loadout
	var eq: Array = lo.equipped()
	if eq.size() <= 1:
		g.notify("Your last weapon stays on you", Color("#ff8a4a"))
		return false
	var i := clampi(int(g.personal.st().gun), 0, eq.size() - 1)
	var nm: String = g.personal.gun_name(eq[i])
	if drop("gun:x", 1, {"from": "ready", "i": i}):
		g.notify("Dropped the %s" % nm, Color("#ffcf4a"))
		return true
	return false

static func pos(it: Dictionary) -> Vector2:
	var a = it.get("p", [0, 0])
	return Vector2(float(a[0]), float(a[1])) if a is Array and a.size() >= 2 else Vector2.ZERO

## Items within r of a point, nearest first.
func near(area: String, p: Vector2, r := NEAR) -> Array:
	var out: Array = []
	for it in list(area):
		if pos(it).distance_to(p) <= r:
			out.append(it)
	out.sort_custom(func(a, b): return pos(a).distance_to(p) < pos(b).distance_to(p))
	return out

## Near you, in the scene you're in (every area it holds).
func around(r := NEAR) -> Array:
	var h = host()
	if h == null:
		return []
	var p: Vector2 = h.player.p
	var out: Array = []
	for a in areas_here():
		out.append_array(near(str(a), p, r))
	out.sort_custom(func(a, b): return pos(a).distance_to(p) < pos(b).distance_to(p))
	return out

## The one item in reach to pick up with the interact key.
func in_reach() -> Dictionary:
	var l := around(REACH)
	return l[0] if not l.is_empty() else {}

## Why you can't pick an item up ("" when you can).
func take_lock(it: Dictionary) -> String:
	return g.loadout.take_lock(str(it.k), 1)

## Pick an item up (all of it that fits). Returns units taken.
func take(it: Dictionary) -> int:
	var lo = g.loadout
	var got := 0
	if it.get("gd") is Dictionary:
		var gd: Dictionary = it.gd
		if lo.can_carry(lo.gun_key(gd)):
			lo.give_gun(gd.duplicate(true), false)
			got = 1
			it.n = 0
	else:
		got = lo.take(it)
	if got > 0:
		if int(it.n) <= 0:
			_holder(it).erase(it)
		if g.get("audio") != null:
			g.audio.play("collect", Vector2.ZERO, -6.0)
	else:
		g.notify(take_lock(it) if take_lock(it) != "" else "No room for it", Color("#ff8a4a"))
	return got

## The interact prompt for an item in reach.
func prompt(it: Dictionary) -> String:
	var why := take_lock(it)
	return ("%s Pick up %s" % [g.controls.prompt("interact"), name_of(it)]) if why == "" else "%s: %s" % [name_of(it), why]

func name_of(it: Dictionary) -> String:
	if it.get("gd") is Dictionary:
		return g.personal.gun_name(it.gd)
	var n := int(it.n)
	return g.loadout.item_name(str(it.k)) + (" x%d" % n if n > 1 else "")

## A transient area's things go when its scene closes.
func left(area: String):
	if area != "" and not kept(area):
		g.once.rescue(areas.get(area, []))
		areas.erase(area)

# ---------------------------------------------------------------- drawing

## The model an item shows as on the floor.
static func model_of(k: String) -> String:
	var parts := k.split(":")
	match parts[0]:
		"gun":
			var gd := GunMods.from_item(k)
			return "vx_gun_" + str(gd.key) + GunMods.tag(gd)
		"suit":
			if parts.size() > 2:
				match parts[1]:
					"helmet":
						return "vx_chr_helmet_" + parts[2]
					"pack":
						return "vx_chr_pack_" + parts[2]
		"boost":
			return "vx_boost_" + parts[1]
		"grenade":
			return "vx_boost_frag"
		"food":
			return "vx_int_food_" + parts[1]
		"mag", "medpen", "cr":
			return "vx_find_" + parts[0]
	if parts.size() == 1 and Loadout.LOOT.has(k):
		return "vx_find_" + k       # loot_finds.py; the pouch for what has no model
	return "vx_int_loot_drop"

## Draw an area's items into a scene's voxel layer. z: the floor height
## (a number, or a Callable(p) -> float); hl: the item to highlight.
func draw(v, area: String, z, hl = null, vis := Callable()):
	var t := float(Time.get_ticks_msec()) / 1000.0
	for it in list(area):
		var p := pos(it)
		if vis.is_valid() and not vis.call(p, 30.0):
			continue
		var fz: float = float(z.call(p)) if z is Callable else float(z)
		var mdl := model_of(str(it.k))
		if not v.has_sprite(mdl):
			mdl = "vx_int_loot_drop"
		var lit := 0.3 if hl is Dictionary and hl == it else 0.0
		v.put(mdl, p, float(it.get("a", 0.0)), 1.0, Color(0, 0, lit, 1), fz, p.y - 1.0)
		var tier := Rarity.of(str(it.k))
		if tier >= Rarity.EPIC:
			Rarity.light(v, p, fz + 12.0, tier, t)
			continue
		var col: Color = g.loadout.item_col(str(it.k))
		v.add_light(p, fz + 6.0, 26.0, col.lightened(0.3), 0.35 + 0.15 * sin(t * 3.0 + p.x))
