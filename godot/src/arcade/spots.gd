extends RefCounted
## Where the old machines, the pool tables, the dartboards (darts_spot.gd), the shooting galleries (gallery_spot.gd) and the drone courses (race_spot.gd) stand: a few places in a few
## stations, cities and outposts (AT), one or two each, so that coming across one is a
## find; a pool table at each criminal base, and a corner of machines at the casino. They are put down once everything else is, off to one side: a machine
## with its back to a wall, a pool table where there is room to walk round it.
##
## Gallows Rock's row of four and those past a hangar's walkway stand where their
## own scenes say: put(). All are on the maps (on_map(), onfoot/area_map.gd).
##
## Used by exchange.gd, deck_room.gd (seat_games()), hangar.gd and planets/surface.gd: seat(), draw(), near(), open().

const Folk := preload("res://src/onfoot/folk.gd")
const Darts := preload("res://src/arcade/darts_spot.gd")
const DartsTable := preload("res://src/arcade/darts_table.gd")
const Gallery := preload("res://src/arcade/gallery_spot.gd")
const GalleryTable := preload("res://src/arcade/gallery_table.gd")
const Race := preload("res://src/arcade/race_spot.gd")
const RaceTable := preload("res://src/arcade/race_table.gd")
const T := 24.0
## [kind, where]: just there, in tiles from the corner of the station's bar (criminal bases and the casino: of its plan).
const AT := {
	"concord_prime": ["pool"], "kepler": [["rock", Vector2(8.5, 5.5)]], "crossroads": [["swarm", Vector2(8.5, 5.5)], "pool", ["darts", Vector2(5, 12.5)]], "free_port": ["pool", "haul"], "anvil": [["hull", Vector2(8.7, 3.4)]],
	"city_gibbet": ["swarm", "pool"], "city_terra": ["rock", ["race", Vector2(190.5, 124.6)]], "city_mercato": ["haul"], "city_keelhaven": ["hull"], "city_waymark": ["pool"],
	"haven": ["pool", "darts"], "ember": [["rock", Vector2(8.5, 5.5)], "darts"], "aurora": ["haul"], "foundry": ["pool", ["hull", Vector2(8.5, 5.5)]], "clan_hold": ["pool"], "narrows": [["swarm", Vector2(8.5, 5.5)], "darts"], "abandoned_works": [["rock", Vector2(8.6, 3.2)], "darts"],
	"eidolon": ["darts"], "cinder": [["darts", Vector2(6.5, 16.5)]], "pale_reach": ["darts"],
	"city_boreal": ["pool"], "city_lumen": ["swarm"], "city_sovereign": ["haul"], "city_tollgate": ["hull"], "city_lastshift": ["pool"],
	"outpost_cryos": ["rock"], "outpost_tradewind": ["haul"],
	"city_prime": ["stall"], "city_grindstone": ["stall"], "city_slagfall": ["stall"], "city_smeltmoor": ["stall"],
	"outpost_hoarfrost": ["cans"], "outpost_redmarch": ["cans"], "outpost_ashfall": ["cans"], "outpost_pithead": ["cans"], "outpost_wakefall": ["cans"],
	"lair:kitchens": [["pool", Vector2(75.9, 20.7)]], "lair:split": [["pool", Vector2(40.8, 24.4)]], "lair:liner": [["pool", Vector2(91.6, 19.6)]],
	"casino": [["swarm", Vector2(22.6, 30.1)], ["rock", Vector2(24.3, 30.1)], ["hull", Vector2(26.0, 30.1)]]}
const ROOMY := ["pool", "haul", "darts", "stall", "cans"]      # they go to the nearest room for them
const APART := 14.0              # tiles from one to the next, at least
const SOLID := {"pool": Vector2(56, 30), "haul": Vector2(26, 34), "darts": Vector2(44, 16), "": Vector2(17, 14)}
const GLOW := {"swarm": Color(0.62, 0.45, 1.0), "rock": Color(0.5, 0.68, 1.0), "hull": Color(1.0, 0.45, 0.36), "haul": Color(0.4, 0.95, 0.88)}

var g
var place := ""
var list: Array = []             # {kind, p, folk: [{who, p, face}]}
var t0 := 0.0
var level := Callable()          # func(p) -> how high the floor is: a table stands on one level
var clear := Callable()          # func(Rect2) -> no tree has its foot there (a gallery wants to be seen), if the scene knows
var dry := Callable()            # func(p) -> not in the water, nor on a road out there
var wet := Callable()            # func(p) -> there is water there (race_spot.gd: buoys)
var at_z := NAN                  # and on this one, if given

func _init(game, place_: String):
	g = game
	place = place_

## near: points people pass (lamps), the ones it is most at home by first.
## free: func(p, r) -> bool, nothing stands within r of p. Always the same
## spots in the same place. Returns what now stands in the way (Rect2s).
func seat(near: Array, free: Callable, bar := Vector2.ZERO) -> Array:
	var solids: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = hash([place, "arcade"])
	for e in AT.get(place, []):
		var k: String = e[0] if e is Array else e
		for i in range(4000):
			if near.is_empty():
				return solids
			var reach := 1 + i * near.size() / 1600                # from the first of them outwards
			var p: Vector2 = near[r.randi() % clampi(reach, 1, near.size())] + Vector2(r.randi_range(-8, 8), r.randi_range(-8, 8)) * T
			if e is Array:
				p = bar + e[1] * T
			elif k in ROOMY:      # the nearest room for it to where people sit
				p = _nearest(k, near[0], free)
				if p == Vector2.INF and not is_nan(at_z):      # no room on the bar's own floor: any that is level
					var z := at_z
					at_z = NAN
					p = _nearest(k, near[0], free)
					if p == Vector2.INF:                            # nor there: somewhere further along
						p = _nearest(k, near[0], free, 64)
					at_z = z
				if p == Vector2.INF:
					break
			if not e is Array:
				p = (p / T).floor() * T + Vector2(0.5, 0.5) * T
				if list.any(func(q): return p.distance_to(q.p) < APART * T) or not k in ROOMY and not _fits(k, p, free, i):
					continue
			var a := {"kind": k, "p": p, "folk": []}
			if k == "pool":
				for s in [-1.0, 1.0]:
					var q := p + Vector2(41.0 * s, 4.0 if s < 0.0 else -7.0)
					a.folk.append({"who": Folk.make(["dockhand", "jacket", "pilot", "engineer"][r.randi() % 4], r.randi() % 997), "p": q, "face": (p - q).angle()})
					solids.append(Rect2(q - Vector2(5, 4), Vector2(10, 8)))
				a.cues = p + Vector2(-50.0, -20.0)
				solids.append(Rect2(a.cues - Vector2(9, 5), Vector2(18, 10)))
			elif k == "darts":
				a = Darts.make(p, g.arcade.thrower(place), r)
				solids.append(Rect2(p + Vector2(-13, 0), Vector2(26, Darts.LINE.y + 6.0)))      # nobody walks through a throw
				solids.append(Rect2(p + Darts.LOOKS - Vector2(6, 5), Vector2(12, 10)))
			elif Gallery.is_one(k):
				a = Gallery.make(k, p, place, r)
				solids.append_array(Gallery.solids(a))
				list.append(a)
				break
			elif k == "race":
				solids.append_array(put_race(p, Race.Courses.river(), r))
				break
			var s: Vector2 = SOLID.get(k, SOLID[""])
			solids.append(Rect2(p - s * 0.5, s))
			list.append(a)
			break
	return solids

## One where the scene wants it, whatever stands about. Returns what is in the way.
func put(k: String, p: Vector2) -> Rect2:
	list.append({"kind": k, "p": p, "folk": []})
	var s: Vector2 = SOLID.get(k, SOLID[""])
	return Rect2(p - s * 0.5, s)

## Where a drone course is signed up for (race_spot.gd).
func put_race(p: Vector2, course: Dictionary, r: RandomNumberGenerator) -> Array:
	var a := Race.make(p, str(course.key), course, r)
	list.append(a)
	return Race.solids(a)

## Where you stand to play one.
static func stand(a: Dictionary) -> Vector2:
	if Gallery.is_one(a.kind):
		return a.p + Gallery.LINE
	if a.kind == "race":
		return a.p + Race.LINE
	return a.p + (Vector2(-22, 52) if a.kind == "darts" else Vector2(0, 26 if a.kind == "pool" else 18))

## As points on a map, those in `within`.
func on_map(within := Rect2()) -> Array:
	return list.filter(func(a): return not within.has_area() or within.has_point(a.p)).map(func(a):
		return {"p": stand(a), "kind": "game", "name": title(a) + (" table" if a.kind == "pool" else ""), "sub": "Drone racing, for money and parts" if a.kind == "race" else "For fun or for money" if a.kind == "darts" else "Free, with a list of the best" if Gallery.is_one(a.kind) else "Free to play" if a.kind == "pool" else "Arcade machine, free to play"})

func _nearest(k: String, c: Vector2, free: Callable, far := 30) -> Vector2:
	var best := Vector2.INF
	for y in range(-far, far + 1):
		for x in range(-far, far + 1):
			var p := ((c / T).floor() + Vector2(x + 0.5, y + 0.5)) * T
			if p.distance_to(c) < best.distance_to(c) and _fits(k, p, free, 0) and not list.any(func(q): return p.distance_to(q.p) < APART * T):
				best = p
	return best

func _fits(k: String, p: Vector2, free: Callable, i: int) -> bool:
	if Gallery.is_one(k):
		var h: float = level.call(p) if level.is_valid() else 0.0
		if clear.is_valid() and not clear.call(Rect2(p - Vector2(88, 40), Vector2(176, 165))):
			return false
		return Gallery.fits(p, free, func(q): return (not level.is_valid() or absf(level.call(q) - h) <= 0.5) and (not dry.is_valid() or dry.call(q)), k)
	if k == "darts":                     # from behind the board to behind the line, and as wide as those who wait
		var z: float = level.call(p) if level.is_valid() and is_nan(at_z) else at_z
		for x in range(-3, 4):
			for y in range(-1, 6):
				var q := p + Vector2(x * 18.0, y * 16.0)
				if not free.call(q, 9.0) or level.is_valid() and absf(level.call(q) - z) > 0.5:
					return false
		return true
	if level.is_valid() and k in ["pool", "haul"]:
		var z: float = level.call(p) if is_nan(at_z) else at_z
		for x in ([-60.0, -30.0, 0.0, 30.0, 60.0] if k == "pool" else [-16.0, 0.0, 16.0]):
			for y in [-52.0, -26.0, -12.0, 0.0, 14.0, 30.0]:
				if absf(level.call(p + Vector2(x, y)) - z) > 0.5:
					return false
	if k == "pool":
		for x in range(-3, 4):
			for y in range(-2, 6):               # nothing tall before it either
				if not free.call(p + Vector2(x * 22.0, y * 20.0), 11.0):
					return false
		return true
	if k == "haul":
		return range(-2, 3).all(func(y): return [-20.0, 0.0, 20.0].all(func(x): return free.call(p + Vector2(x, y * 20.0), 10.0)))
	if not (free.call(p, 11.0) and free.call(p + Vector2(-16, 0), 6.0) and free.call(p + Vector2(16, 0), 6.0)):
		return false
	if i < 3400 and [Vector2(-10, -28), Vector2(10, -28), Vector2(-6, -46), Vector2(6, -46)].any(func(o): return free.call(p + o, 5.0)):
		return false                 # a wall at its back, all the way across, and no mere bench
	return [1.2, 2.2, 3.2].all(func(y): return free.call(p + Vector2(0, y * T), 10.0))

func draw(v, view: Rect2, lift: Callable, t: float):
	for a in list:
		if a.kind == "race":         # its lane goes all over the place
			Race.draw(v, a, view, lift, t, wet)
			continue
		if not view.grow(90.0).has_point(a.p):
			continue
		var z: float = lift.call(a.p)
		if Gallery.is_one(a.kind):
			Gallery.draw(v, a, z, t)
			if a.play != null:
				a.play.draw_things(v, z)
			continue
		if a.kind == "darts":
			Darts.draw(v, a, z, t)
			if a.play != null:
				a.play.draw_things(v, z)
			continue
		if a.kind != "pool":
			v.put("vx_ar_" + a.kind, a.p, 0.0, 1.0, Color(0, 0, 0, 1), z, a.p.y)
			v.add_light(a.p + Vector2(0, 16), z + 26.0, 80.0, GLOW[a.kind], 0.55 + 0.08 * sin(t * 7.0) * sin(t * 2.3))
			continue
		v.put("vx_ar_pool", a.p, 0.0, 1.0, Color(0, 0, 0, 1), z, a.p.y)
		v.put("vx_ar_cues", a.cues, 0.0, 1.0, Color(0, 0, 0, 1), z, a.cues.y)
		v.add_light(a.p + Vector2(0, 4), z + 70.0, 110.0, Color(1.0, 0.82, 0.52), 0.8)
		for i in range(a.folk.size()):
			var o: Dictionary = a.folk[i]
			Folk.draw(v, o.who, o.p, o.face, z, o.p.y, 0.0, false, Folk.doing(o.who, "watch" if Folk.dice(o.who, int(t / 9.0)) < 0.6 else "talk", t), "", Folk.toward(o.p, o.face, a.p if int(t / 6.0 + i) % 2 == 0 else a.folk[1 - i].p))

## The machine or table you stand before, or {}.
func near(p: Vector2) -> Dictionary:
	for a in list:
		if p.distance_to(stand(a)) < (34.0 if a.kind in ROOMY and a.kind != "haul" else 24.0):
			return a
	return {}

## What your arms are doing at the dartboard or a shooting gallery, "" when nothing.
func pose() -> String:
	for a in list:
		if a.get("play") != null and a.kind != "race":
			return a.play.pose()
	return ""

## What you hold and wear there, {} when it is your own.
func look() -> Dictionary:
	for a in list:
		if a.get("play") != null and Gallery.is_one(a.kind):
			return a.play.look()
	return {}

## What it is called: a drone course has a name of its own.
func title(a: Dictionary) -> String:
	return str(Race.Courses.COURSES[a.key].name) if a.kind == "race" else g.arcade.title(a.kind)

## What you do there, for the prompt.
func ask(a: Dictionary) -> String:
	return ("Race: " if a.kind == "race" else "Shoot: " if g.arcade.GALLERY.has(a.kind) else "Play ") + title(a)

func open(room, a: Dictionary):
	if a.kind == "race":
		room.open_modal(RaceTable.new(g, room, a))
		return
	if Gallery.is_one(a.kind):
		room.open_modal(GalleryTable.new(g, room, a))
		return
	if a.kind == "darts":
		room.open_modal(DartsTable.new(g, room, a))
		return
	room.open_modal(g.arcade.screen(a.kind, place))
