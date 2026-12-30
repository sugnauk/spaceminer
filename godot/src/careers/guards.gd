extends RefCounted
## Your own ships on guard, reached as g.guards. A ship you aren't flying and
## one of your crew to fly it keep watch at a station you own.
##
##  * Posted from Wristlink > Corp > Fleet (ui/win_guards.gd). Two to a station,
##    two more at a fortress station, one more at a Great station.
##  * The copy counts as away (ownership.gd at_hand) and so does the pilot
##    (onfoot/crew.gd ready, at_base), until you call them home.
##  * In the world it is a warship of yours in its own model, with its own
##    hull and mods and a better aim the better the pilot; flight/combat.gd
##    player_ship() flies it, and the station patches it up for nothing.
##  * Shot down, the ship is an insurance claim and the pilot is in a pod.
##
##  * Point-defence batteries (combat.gd pdturret) are bought for a planet,
##    BUILD_T seconds each, and stand by its station for good. Lost ones are
##    built again while a shipyard of yours and the parts allow (`auto`).
##
## State: S.guards (store) = {list: [{id, hull, crew, wi}], next,
## building: [{wi, t}], auto}.

const Flagship := preload("res://src/careers/flagship.gd")
const POSTS := 2
const FORTRESS := 2
const GREAT := 1
const PUNCH := [2.0, 0.25]     # what their guns do over the class's, and more per star
const BATTERIES := 12          # a planet holds, FORT_B more at a fortress, GREAT_B at a Great station
const FORT_B := 6
const GREAT_B := 4
const BUILD_T := 30.0
const COL := Color("#8fe07a")

var g
var store_key := "guards"
var tick := 1.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"list": [], "next": 1, "building": [], "auto": true}

func st() -> Dictionary:
	return g.stores.section(self)

func list() -> Array:
	return st().list

# ------------------------------------------------------------------ reads

## Copies of a hull on guard.
func count(hull: int) -> int:
	return list().filter(func(e): return int(e.hull) == hull).size()

func has_pilot(crew: int) -> bool:
	return list().any(func(e): return int(e.crew) == crew)

func at(wi: int) -> Array:
	return list().filter(func(e): return int(e.wi) == wi)

func place(wi: int) -> String:
	return str(g.db.planets[wi].name)

func where(hull: int) -> String:
	for e in list():
		if int(e.hull) == hull:
			return "On guard at %s" % place(int(e.wi))
	return ""

func post_text(crew: int) -> String:
	for e in list():
		if int(e.crew) == crew:
			return "On guard at %s in your %s" % [place(int(e.wi)), str(g.db.hull(int(e.hull)).name)]
	return ""

func slots(wi: int) -> int:
	return POSTS + (FORTRESS if g.colonies.has_bonus(wi, "fortress") else 0) + (GREAT if g.colonies.stage(wi) >= 2 else 0)

## Planets with a station of yours: your home base first, then the ones you opened.
func stations() -> Array:
	var home: int = g.base.base_wi()
	var out: Array = [] if g.S.worlds[home].get("stub", false) else [home]
	for wi in range(g.S.worlds.size()):
		if wi != home and g.colonies.stage(wi) > 0 and not g.S.worlds[wi].get("stub", false):
			out.append(wi)
	return out

## Hulls with a copy to spare, the dearest first.
func ships() -> Array:
	var out: Array = g.S.hull_owned.map(func(i): return int(i)).filter(func(i): return ship_lock(i) == "")
	out.sort_custom(func(a, b): return float(g.db.hull(a).price) > float(g.db.hull(b).price))
	return out

func ship_lock(i: int) -> String:
	if not g.S.hull_owned.has(i):
		return "You don't own it"
	if g.purchases.rentals.is_rented(i):
		return "It is hired"
	if g.ownership.is_starter(i):
		return "Your first ship stays ready for you"
	if g.flagship.is_parked() and int(g.flagship.parked().hull) == i:
		return "It is parked at a planet with your things aboard"
	if g.ownership.free_copies(i) <= 0:
		return "No copy to spare"
	return ""

func pilots() -> Array:
	return g.crew.list().filter(func(c): return pilot_lock(c) == "")

func pilot_lock(c: Dictionary) -> String:
	if has_pilot(int(c.id)):
		return "Already on guard"
	if not g.bonds.able(c):
		return "Not fit to fly"
	if str(g.bonds.tale(c).state) == "on":
		return "In the middle of something with you"
	return ""

func lock(wi: int) -> String:
	if not stations().has(wi):
		return "No station of yours"
	if at(wi).size() >= slots(wi):
		return "All %d places are taken" % slots(wi)
	return ""

# ------------------------------------------------------------------ orders

func post(hull: int, crew: int, wi: int) -> bool:
	var c: Dictionary = g.crew.by_id(crew)
	if lock(wi) != "" or ship_lock(hull) != "" or c.is_empty() or pilot_lock(c) != "":
		return false
	var e := {"id": int(st().next), "hull": hull, "crew": crew, "wi": wi}
	st().next = int(e.id) + 1
	list().append(e)
	c.ride = false
	_launch(e)
	g.notify("%s flies your %s to %s and stands guard" % [str(c.name), str(g.db.hull(hull).name), place(wi)], COL)
	return true

func recall(id: int, quiet := false):
	for e in list().duplicate():
		if int(e.id) != id:
			continue
		var s := ship_of(e)
		if not s.is_empty():
			g.S.worlds[int(e.wi)].warships.erase(s)
		list().erase(e)
		if not quiet:
			var c: Dictionary = g.crew.by_id(int(e.crew))
			g.notify("%s brings your %s home" % [str(c.get("name", "The pilot")), str(g.db.hull(int(e.hull)).name)], COL)

func ship_of(e: Dictionary) -> Dictionary:
	for s in g.S.worlds[int(e.wi)].get("warships", []):
		if int(s.get("guard", -1)) == int(e.id):
			return s
	return {}

## The class a hull fights as.
func cls_of(hull: int) -> String:
	return str({"L": "frigate", "XL": "cruiser", "X": "battleship"}.get(str(g.db.hull(hull).get("cls", "S")), g.flagship.wing_cls(hull)))

func _launch(e: Dictionary):
	var hull := int(e.hull)
	var k := cls_of(hull)
	var s: Dictionary = g.combat.spawn(int(e.wi), "you", k, Vector2.from_angle(float(e.id) * 2.4) * 140.0)
	s.guard = int(e.id)
	s.from = "guard"
	s.model = "vx_ship_" + str(g.db.hull(hull).key)
	s.sc = float(Flagship.FLIGHT_K.get(str(g.db.hull(hull).get("cls", "S")), 0.7))
	s.wing_name = str(g.db.hull(hull).name)
	_fit(e, s)
	s.hp = g.combat.hp_cap(s)
	s.sh = g.combat.sh_cap(s)

## Its hull as you fitted it out, and its pilot's aim.
func _fit(e: Dictionary, s: Dictionary):
	var c: Dictionary = g.crew.by_id(int(e.crew))
	s.tough = maxf(1.0, g.combat.flag_max(int(e.hull)) / g.combat.max_hp("you", str(s.cls)))
	s.own = int(e.hull)
	s.punch = float(PUNCH[0]) + float(PUNCH[1]) * int(g.bonds.stars(c))

# ----------------------------------------------------------------- batteries

func batteries(wi: int) -> int:
	return (g.S.worlds[wi].get("warships", []) as Array).filter(func(s): return str(s.fac) == "you" and str(s.cls) == "pdturret" and not s.has("from")).size()

func building(wi: int) -> int:
	return (st().building as Array).filter(func(b): return int(b.wi) == wi).size()

func battery_cap(wi: int) -> int:
	return BATTERIES + (FORT_B if g.colonies.has_bonus(wi, "fortress") else 0) + (GREAT_B if g.colonies.stage(wi) >= 2 else 0)

func battery_cost() -> float:
	return float(g.combat.CLASSES.pdturret.cost)

func battery_mats() -> Dictionary:
	var out := {}
	for r in g.combat.CLASSES.pdturret.mats:
		out[str(r)] = int(g.combat.CLASSES.pdturret.mats[r])
	return out

func battery_lock(wi: int) -> String:
	if batteries(wi) + building(wi) >= battery_cap(wi):
		return "No room: %d batteries here" % battery_cap(wi)
	return g.industry.missing_text(battery_cost(), battery_mats())

func build_battery(wi: int) -> bool:
	if battery_lock(wi) != "" or not g.industry.pay(battery_cost(), battery_mats()):
		return false
	st().building.append({"wi": wi, "t": BUILD_T})
	return true

func _step_batteries(dt: float):
	var busy := {}
	for b in (st().building as Array).duplicate():
		var wi := int(b.wi)
		if busy.has(wi):
			continue             # one at a time at each planet
		busy[wi] = true
		b.t = float(b.t) - dt
		if float(b.t) <= 0.0:
			st().building.erase(b)
			g.combat.spawn(wi, "you", "pdturret", g.combat.turret_spot(wi))
			if wi == int(g.S.current):
				g.notify("Point-defence battery ready", COL)

## combat.destroy: a battery of yours was shot to pieces.
func on_battery_lost(wi: int):
	if bool(st().auto) and range(g.S.worlds.size()).any(func(i): return not g.combat.shipyard(i).is_empty()):
		build_battery(wi)

# -------------------------------------------------------------------- events

## Once a second: everybody still there, and who can't stay comes home.
func step(dt: float):
	_step_batteries(dt)
	tick -= dt
	if tick > 0.0 or list().is_empty():
		return
	tick = 1.0
	var mine := stations()
	for e in list().duplicate():
		var c: Dictionary = g.crew.by_id(int(e.crew))
		if c.is_empty() or not (c.pod as Dictionary).is_empty() or not mine.has(int(e.wi)) or g.ownership.at_hand(int(e.hull)) < 0 or not g.S.hull_owned.has(int(e.hull)):
			recall(int(e.id))
			continue
		var s := ship_of(e)
		if s.is_empty():
			_launch(e)
		else:
			_fit(e, s)

## combat.destroy: one of them was shot down.
func on_lost(wi: int, s: Dictionary):
	for e in list().duplicate():
		if int(e.id) != int(s.guard):
			continue
		list().erase(e)
		var c: Dictionary = g.crew.by_id(int(e.crew))
		g.crew.shot_down(int(e.crew), wi, s.p)
		var cl: Dictionary = g.ownership.file(int(e.hull))
		var how: String = ("your ship is back in %s" % g.ownership.clock(float(cl.get("left", 0.0)))) if bool(cl.get("paid", false)) else "the insurance claim is unpaid"
		g.combat.alert("%s was shot down guarding %s in your %s. They are in an escape pod there, and %s" % [str(c.get("name", "Your pilot")), place(wi), str(g.db.hull(int(e.hull)).name), how], Color("#ff8a4a"))
