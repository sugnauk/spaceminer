extends RefCounted
## A capital city's day, as you see it happen (scene.day, on surface.gd; hours
## in stations/routines.gd, the same clock the stations keep):
##   - Shopkeepers come up the street, stand behind their counter, and at
##     closing time turn the light off, leave the CLOSED board out and go. A
##     shut shop still sells. Shops that never shut change keepers.
##   - Dock hands carry crates in the cargo yard in three shifts, then drink.
##   - The bar and the food counters fill up in the evening.
##   - By day people look round the shops and leave with a bag.
##   - Cleaners push a broom along the streets, and security walks its beat in
##     pairs, with a torch at night.
##   - Townspeople sleep, so the streets thin out late at night; travellers you
##     have met elsewhere turn up, and anyone you keep meeting waves.
##   - By day there is some light over the towers. At night it is all neon.
##
## People with a routine are in the scene's own crowd (surface.gd npcs) while
## they are about, with n.rt; step_npcs() leaves those to person(). Nobody
## appears or goes while you are looking: they walk out of the picture first.
## A city with a job in its streets has no day (street_jobs.gd counts its crowd).

const Routines := preload("res://src/stations/routines.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Gait := preload("res://src/onfoot/gait.gd")
const Roster := preload("res://src/stations/roster.gd")
const Neighbours := preload("res://src/stations/neighbours.gd")
const Circle := preload("res://src/stations/circle.gd")
const T := 24.0
const SITES := 2
const GANG := 3
const CRATES := 9
const APART := 132.0
const STACK := [Vector2(-10.5, 1.5), Vector2(0, 1.5), Vector2(10.5, 1.5)]
const STAND := [Vector2(0, 21), Vector2(-25, 6), Vector2(25, 6)]
const BARS := ["bar", "grill", "noodles"]
## Where people stand with a drink, from the middle of the shop's front.
const PLACES := [Vector2(-66, -26), Vector2(-46, -26), Vector2(46, -30), Vector2(66, -30), Vector2(-30, -48), Vector2(30, -50),
	Vector2(-24, -30), Vector2(24, -28), Vector2(-84, -30), Vector2(84, -28)]
const BROWSE := [Vector2(-34, -30), Vector2(26, -34)]     # where they stand to look at a shop's things
const CLEANERS := 10
const PAIRS := 7                # of guards
const SPEED := 40.0
const GREET := 72.0
const DARK := Color(0.01, 0.01, 0.035, 0.62)
const DAYLIGHT := 0.8             # how much of the day gets down between the towers

var s                             # the scene
var g
var clock                         # g.routines
var shops: Array = []             # {z, id, k (keeper), r, door, street, way, staff, on, shut}
var sites: Array = []             # {a, b, n: [crates on each], from}
var hands: Array = []
var guests: Array = []            # the evening's regulars at the bars
var faces: Array = []
var staff: Array = []             # cleaners and guards
var indoors: Array = []           # townspeople asleep
var places: Array = []            # {p, face, shop, taken}
var seen := {}
var tick := 0.0
var sun := -1.0
var light                         # the light map people and shops are lit by; the ground keeps its own
var mix := {}                     # whose people live here (neighbours.gd)
var rng := RandomNumberGenerator.new()

func _init(scene):
	s = scene
	g = s.g
	clock = g.routines
	mix = Neighbours.mix(g, int(g.db.system_of(_wi())))
	rng.seed = int(s.site.get("seed", 1)) ^ 0x6d31
	for k in s.keepers:
		if k.has("zone"):
			_shop(k)
	for x in shops:
		var bar: bool = x.id in BARS
		for o: Vector2 in (PLACES if bar else BROWSE):
			var p: Vector2 = x.door + o
			if not s.blocked(p, 5.0) and (x.r as Rect2).grow(-6.0).has_point(p):
				places.append({"p": p, "face": (PI if o.x > 0.0 else 0.0) if bar else -PI * 0.5, "shop": x, "bar": bar, "taken": null})
	_yard()
	for i in range(sites.size() * GANG * Routines.GANGS.size()):
		var n := _person("d%d" % i, "dock", Neighbours.make(mix, "dockhand", _wi() * 131 + i * 17))
		n.rt.merge({"gang": i % 3, "site": i / (GANG * 3), "nr": (i / 3) % GANG})
		hands.append(n)
	for i in range(places.size()):
		var n := _person("g%d" % i, "guest", Neighbours.make(mix, "town", _wi() * 57 + i * 23))
		if places[i].bar:
			n.rt.merge({"bar": true, "from": 16.0 + rng.randf() * 4.0, "to": 0.5 + rng.randf() * 3.5} if i % 4 else {"bar": true, "from": 10.0, "to": 21.0})
		else:
			var from := 8.0 + rng.randf() * 10.0
			n.rt.merge({"bar": false, "from": from, "to": from + 2.0 + rng.randf() * 3.0})
		guests.append(n)
	for i in range(s.npcs.size()):
		s.npcs[i]["nr"] = i
		if str(s.npcs[i].model) == "folk" and str(s.npcs[i].folk.job) in Folk.TOWN and not s.npcs[i].folk.has("race") and i % 6 == 0:
			s.npcs[i]["bag"] = true
	_travellers()
	_staff()
	light = s.lmap.copy()
	light.apply(s.vox.material, 1.15)
	settle()

func _wi() -> int:
	return int(g.sites.planet_of(s.site))

func hour() -> float:
	return clock.hour()

func _person(id: String, kind: String, folk: Dictionary) -> Dictionary:
	return {"p": Vector2.ZERO, "to": Vector2.ZERO, "face": PI * 0.5, "walk": 0.0, "wait": 0.0, "moving": false, "model": "folk", "folk": folk,
		"rt": {"id": "c%d:%s" % [_wi(), id], "kind": kind, "at": "home", "path": [], "stuck": 0.0, "load": false, "t": 0.0}}

# ------------------------------------------------------------------ building

func _shop(k: Dictionary):
	var id := str(k.zone)
	if Routines.duty(id, 0.0) == -2:
		return
	var r := Rect2()
	for q in s.kiosks:
		if str(q.get("zone", "")) == id and q.has("room") and (q.room as Rect2).has_point(k.p):
			r = q.room
	if r == Rect2():
		return
	var door := Vector2(r.get_center().x, r.end.y)
	var x := {"id": id, "k": k, "r": r, "door": door, "street": _street(door), "staff": [], "on": -1, "shut": true, "way": _way(k.p, r)}
	shops.append(x)
	k["away"] = true
	var more := shops.filter(func(q): return str(q.id) == id).size() - 1       # a second shop of the kind has people of its own
	for i in range(2 if Routines.RELIEF.has(id) else 1):
		var n := _person("k%s:%d" % [id + ("" if more == 0 else "#%d" % more), i], "keeper", Neighbours.make(mix, Folk.keeper_job(id), int(k.p.x + k.p.y) + i * 501))
		n.rt.merge({"shop": x, "nr": i})
		x.staff.append(n)

## The stretch of street before a door: where its crowd walks.
func _street(door: Vector2) -> Rect2:
	var best := Rect2(door + Vector2(-90, 14), Vector2(180, 24))
	var bd := 60.0
	for z: Rect2 in s.map.npc_zones:
		var q := (door + Vector2(0, 20)).clamp(z.position, z.end)
		var d := q.distance_to(door + Vector2(0, 20))
		if d < bd and z.size.x > 120.0:
			bd = d
			best = z
	return best

## From behind the counter round its end, and out by the middle of the front.
func _way(kp: Vector2, r: Rect2) -> Array:
	for side in [-1.0, 1.0]:
		for off in range(24, 84, 6):
			var x: float = kp.x + side * off
			var ok := true
			for y in range(int(kp.y), int(kp.y) + 40, 8):
				if s.blocked(Vector2(x, y), 5.0):
					ok = false
					break
			if ok:
				return [Vector2(x, kp.y), Vector2(x, kp.y + 38.0), Vector2(r.get_center().x, r.end.y - 30.0), Vector2(r.get_center().x, r.end.y + 16.0)]
	return [Vector2(r.get_center().x, r.end.y + 16.0)]

## Room for two pallets in the cargo yard, twice, and once in each of a city's
## own working yards (m.haul: city_plan.gd).
func _yard():
	if s.map.has("cargo"):
		var c := Rect2(s.map.cargo)
		var mid := Vector2(s.ship_pad.c.x if s.ship_pad.has("c") else c.get_center().x * T, (c.position.y + 5.0) * T)
		for i in range(SITES):
			_pallets(c, mid)
	for r in s.map.get("haul", []):
		_pallets(Rect2(r), Rect2(r).get_center() * T)

## The free spot for two pallets that is nearest to mid.
func _pallets(c: Rect2, mid: Vector2):
	var best := {}
	var bd := INF
	for y in range(int(c.position.y) + 2, int(c.end.y) - 2):
		for x in range(int(c.position.x) + 3, int(c.end.x) - 9):
			var a := Vector2(x + 0.5, y + 0.5) * T
			var d := a.distance_to(mid)
			if d < bd and _clear(a) and sites.all(func(q): return (q.a as Vector2).distance_to(a) > 260.0):
				bd = d
				best = {"a": a, "b": a + Vector2(APART, 0)}
	if best.is_empty():
		return
	best.merge({"n": [CRATES, 0], "from": 0})
	sites.append(best)
	for p in [best.a, best.b]:
		s.solids.append(Rect2(p - Vector2(18, 13), Vector2(36, 26)))

func _clear(a: Vector2) -> bool:
	var l: float = s.ground_lift(a)
	for x in range(-36, int(APART) + 37, 12):
		for y in [-18, -6, 6, 18, 30]:
			var q := a + Vector2(x, y)
			if s.blocked(q, 7.0) or absf(s.ground_lift(q) - l) > 0.5:
				return false
	return true

## Travellers take the place of some of the crowd: they do what it does.
func _travellers():
	var near: Array = s.npcs.filter(func(n): return str(n.model) == "folk" and str(n.folk.job) != "officer")
	near.sort_custom(func(a, b): return (a.p as Vector2).distance_squared_to(s.player.p) < (b.p as Vector2).distance_squared_to(s.player.p))
	var l: Array = clock.faces_at(_wi())
	for j in range(mini(l.size(), near.size() / 9)):
		var n: Dictionary = near[j * 9 + 2]
		n.folk = Routines.traveller(int(l[j]))
		n["face_id"] = "t%d" % int(l[j])
		n["bot"] = str(Routines.FACES[int(l[j])][3])
		n["bot_p"] = n.p
		faces.append(n)

## Cleaners and guards, each in a street of their own.
func _staff():
	var streets: Array = s.map.npc_zones.filter(func(z): return z.size.x > 220.0)
	if streets.is_empty():
		return
	for i in range(CLEANERS + PAIRS):
		var z: Rect2 = streets[(i * 7 + 1) % streets.size()] if streets.size() > 14 else streets[i % streets.size()]
		var kind := "clean" if i < CLEANERS else "guard"
		var a := _worker(kind, i, z)
		if kind == "guard":
			var b := _worker(kind, i + 100, z)
			b.p = a.p + Vector2(14, 5) if not s.blocked(a.p + Vector2(14, 5), 6.0) else a.p
			b.to = b.p
			b.rt["lead"] = a
			staff.append(b)
		staff.append(a)

func _worker(kind: String, i: int, z: Rect2) -> Dictionary:
	var n := _person("w%d" % i, kind, Folk.make("cleaner" if kind == "clean" else "officer", _wi() * 91 + i * 37))
	n.rt["zone"] = z
	if kind == "clean":                 # the same one every visit, by day and by night
		n["stretch"] = str(n.rt.id)
		n["turn"] = Roster.shift(hour())
		n.folk = Roster.cleaner(str(n.stretch), int(n.turn))
	n.rt.at = "beat"
	n.rt.t = rng.randf() * 3.0
	n.p = z.get_center()
	n.p = _somewhere(z, n.p, false)
	n.to = n.p
	return n

## Clear floor in z, with nothing in the way there from `from`.
func _somewhere(z: Rect2, from: Vector2, straight := true) -> Vector2:
	for _i in range(16):
		var p := z.position + Vector2(rng.randf() * z.size.x, rng.randf() * z.size.y)
		if not s.blocked(p, 8.0) and (not straight or _straight(from, p)):
			return p
	return from

func _straight(a: Vector2, b: Vector2) -> bool:
	for i in range(1, int(a.distance_to(b) / 12.0) + 1):
		if s.blocked(a.move_toward(b, i * 12.0), 6.5):
			return false
	return true

# ------------------------------------------------------------------ the day

## Everyone where the hour has them, at once.
func settle():
	_brooms(true)
	for q in places:
		q.taken = null
	for x in sites:
		x.n = [CRATES, 0]
		x.from = 0
	for x in shops:
		x.on = -1
		x.k["away"] = true
		_shut(x, true)
		for n in x.staff:
			_hide(n)
		var d := Routines.duty(x.id, hour())
		if d >= 0:
			_serve(x.staff[d])
	for n in hands + guests:
		_hide(n)
		n.rt.load = false
		_place(n, _want(n))
	for n in staff:
		_show(n)
	for n in s.npcs.duplicate() + indoors.duplicate():
		if not n.has("rt"):
			_bed(n, true)
	_daylight()

func _want(n: Dictionary) -> String:
	if str(n.rt.kind) == "dock":
		return Routines.gang(int(n.rt.gang), hour())
	if n.rt.has("place") and bool(n.rt.place.shop.shut):
		return "home"
	return "bar" if Routines.within(hour(), n.rt.from, n.rt.to) else "home"

func step(dt: float):
	for n in faces + s.npcs.filter(func(q): return q.has("rt") and not q.has("post")):      # those with a post: roster.gd
		_greet(n, dt)
	for n in faces:
		if str(n.bot) != "":
			n.bot_p = (n.bot_p as Vector2).lerp(n.p - Vector2.from_angle(float(n.face)) * 13.0 + Vector2(0, 5), minf(1.0, dt * 3.0))
	tick -= dt
	if tick > 0.0:
		return
	tick = 0.25
	_daylight()
	_brooms(false)
	for x in shops:
		_shop_step(x)
	for n in hands + guests:
		var w := _want(n)
		var at := str(n.rt.at)
		if at == "off":
			if _unseen(n.p):
				_hide(n)
		elif at == "in":
			if n.rt.has("place") and _unseen(n.p) and _unseen(n.rt.place.p):
				n.p = n.rt.place.p
				n.rt.path = []
				n.rt.at = "bar"
		elif at == "home":
			if w != "home":
				_come(n, w)
		elif at != w and not bool(n.rt.load):
			_go_off(n)
	for n in s.npcs.duplicate():
		if not n.has("rt") and not n.has("face_id"):
			_bed(n, false)
	for n in indoors.duplicate():
		_bed(n, false)

func _shop_step(x: Dictionary):
	var d := Routines.duty(x.id, hour())
	for i in range(x.staff.size()):
		var n: Dictionary = x.staff[i]
		match str(n.rt.at):
			"home":
				if d == i:
					if _unseen(x.door):
						_serve(n)
					else:
						_come(n, "work")
			"work":
				# a keeper waits for the one who takes over
				if d == -1:
					if _unseen(x.door):
						_leave(x)
						_hide(n)
						_shut(x, true)
					else:
						_go_off(n)
			"off":
				if _unseen(n.p):
					_hide(n)
					if int(x.on) < 0 and d == -1:
						_shut(x, true)
			"in":
				if _unseen(n.p) and _unseen(x.door):
					_serve(n)

func _unseen(p: Vector2) -> bool:
	return not s.visible_at(p - Vector2(0, s.ground_lift(p) * s.vox.view_tan), 46.0)

func _show(n: Dictionary):
	if not s.npcs.any(func(q): return is_same(q, n)):
		s.npcs.append(n)

func _hide(n: Dictionary):
	n.rt.at = "home"
	n.rt.path = []
	n.erase("legs")
	n.erase("bag")
	_free(n)
	_drop(n)

func _drop(n: Dictionary):
	for i in range(s.npcs.size()):
		if is_same(s.npcs[i], n):
			s.npcs.remove_at(i)
			return

func _free(n: Dictionary):
	if n.rt.has("place"):
		n.rt.place.taken = null
		n.rt.erase("place")

## Behind the counter: from here the scene's keeper draws them.
func _serve(n: Dictionary):
	var x: Dictionary = n.rt.shop
	if int(x.on) >= 0 and int(x.on) != int(n.rt.nr):
		var m: Dictionary = x.staff[int(x.on)]
		if _unseen(x.door):
			_leave(x)
			_hide(m)
		else:
			_go_off(m)
	_drop(n)
	n.rt.at = "work"
	n.rt.path = []
	x.on = int(n.rt.nr)
	x.k["folk"] = n.folk
	x.k["post_id"] = n.rt.id
	x.k.erase("away")
	_shut(x, false)

func _leave(x: Dictionary):
	x.on = -1
	x.k["away"] = true

func _shut(x: Dictionary, on: bool):
	if bool(x.shut) == on and x.has("lit"):
		return
	x.shut = on
	if light != null and bool(x.get("lit", true)) == on:
		light.dim(x.r, 0.16 if on else 1.0 / 0.16)
		light.touch_up(x.r)
		x["lit"] = not on
	elif light == null:
		x["lit"] = true

## Straight there, for when nobody is looking.
func _place(n: Dictionary, w: String):
	match w:
		"work":
			var x: Dictionary = sites[int(n.rt.site)]
			n.p = x["a" if int(x.from) == 0 else "b"] + STAND[int(n.rt.nr)]
			n.rt.at = "work"
			n.rt.t = 0.2 + float(n.rt.nr) * 1.3
			_show(n)
		"bar":
			var q := _spot(n)
			if q.is_empty():
				return
			n.p = q.p
			n.face = float(q.face)
			n.rt.at = "bar"
			_show(n)

func _spot(n: Dictionary) -> Dictionary:
	# dock hands go to the bar, the others wherever there is room
	var dock := str(n.rt.kind) == "dock"
	var from := posmod(hash(n.rt.id), maxi(1, places.size()))
	for i in range(places.size()):
		var q: Dictionary = places[(i + from) % places.size()]
		if q.taken == null and not bool(q.shop.shut) and (q.shop.id == "bar" if dock else bool(q.bar) == bool(n.rt.bar)):
			q.taken = n
			n.rt["place"] = q
			return q
	return {}

## Into the picture on foot: from the far end of the street to the door.
func _come(n: Dictionary, w: String):
	if w == "work" and str(n.rt.kind) == "dock":
		if _unseen(sites[int(n.rt.site)].a) and _unseen(sites[int(n.rt.site)].b):
			_place(n, w)
		return                      # the next gang waits until you look away
	var x: Dictionary
	var inside: Array
	if w == "work":
		x = n.rt.shop
		inside = (x.way as Array).duplicate()
		inside.reverse()
		inside.append(x.k.p)
	else:
		var q := _spot(n)
		if q.is_empty():
			return
		x = q.shop
		if _unseen(x.door) and _unseen(q.p):
			n.p = q.p
			n.face = float(q.face)
			n.rt.at = "bar"
			_show(n)
			return
		inside = [x.door + Vector2(0, 16), x.door + Vector2(0, -30), q.p]
	var p := _out_of_sight(x)
	if p == Vector2.INF:
		_free(n)
		return                      # you can see the whole street: a little later
	n.p = p
	n.rt.path = inside
	n.rt.at = "in"
	n.rt["then"] = w
	_show(n)

func _out_of_sight(x: Dictionary) -> Vector2:
	var z: Rect2 = x.street
	var y := clampf(x.door.y + 26.0, z.position.y, z.end.y)
	for d in range(180, 900, 30):
		for side in [-1.0, 1.0]:
			var p := Vector2(x.door.x + side * d, y)
			if p.x > z.position.x and p.x < z.end.x and _unseen(p) and not s.blocked(p, 7.0) and _walkable(p, x.door + Vector2(0, 26)):
				return p
	return Vector2.INF

func _walkable(a: Vector2, b: Vector2) -> bool:
	var l: float = s.ground_lift(b)
	for i in range(int(a.distance_to(b) / 24.0) + 1):
		if absf(s.ground_lift(a.move_toward(b, i * 24.0)) - l) > 2.0:
			return false
	return true

## Out of the door and down the street, until you no longer see them.
func _go_off(n: Dictionary):
	var rt: Dictionary = n.rt
	rt.path = []
	if str(rt.kind) == "keeper":
		var x: Dictionary = rt.shop
		n.p = x.k.p
		if int(x.on) == int(rt.nr):
			_leave(x)
		rt.path = (x.way as Array).duplicate()
	elif rt.has("place"):
		var x: Dictionary = rt.place.shop
		n["bag"] = not bool(rt.place.bar) and str(n.folk.job) in Folk.TOWN and not n.folk.has("race")
		rt.path = [x.door + Vector2(0, -30), x.door + Vector2(0, 16)]
	_free(n)
	n.erase("legs")
	rt.at = "off"
	_show(n)

## A townsperson to bed or up again, when you aren't looking.
func _bed(n: Dictionary, now: bool):
	var asleep: bool = Routines.abed(int(n.get("nr", 0)), hour()) and not n.has("face_id")
	if asleep == bool(n.get("abed", false)) or not now and not _unseen(n.p):
		return
	n["abed"] = asleep
	if asleep:
		Circle.leave(n)
		_drop(n)
		indoors.append(n)
	else:
		indoors = indoors.filter(func(q): return not is_same(q, n))
		s.npcs.append(n)

# --------------------------------------------------------------- on their feet

## One step of somebody with a routine (surface.gd step_npcs()).
func person(n: Dictionary, dt: float):
	var rt: Dictionary = n.rt
	n.moving = false
	if str(rt.at) == "beat":
		_beat(n, dt)
		return
	if str(rt.at) == "work" and (rt.path as Array).is_empty():
		rt.t = float(rt.t) - dt
		if float(rt.t) <= 0.0:
			_shift(n)
		return
	if str(rt.at) == "bar":
		n.face = Gait.turn(float(n.face), float(rt.place.face), dt, 6.0)
		return
	if (rt.path as Array).is_empty():
		if str(rt.at) == "in":
			rt.at = "bar"
			return
		rt.path = [_onward(n)]
	var to: Vector2 = rt.path[0]
	var d := to - (n.p as Vector2)
	var stp := SPEED * dt
	if d.length() <= maxf(stp, 2.0):
		n.p = to
		rt.path.pop_front()
		if rt.path.is_empty():
			_arrived(n)
		elif str(rt.kind) == "keeper" and str(rt.at) == "in" and rt.path.size() == (rt.shop.way as Array).size():
			_shut(rt.shop, false)       # in at the door: the light goes on
		return
	# inside shops and between pallets the way is known to be clear
	var np: Vector2 = (n.p as Vector2) + d.normalized() * stp
	if str(rt.at) == "off" and rt.path.size() == 1 and rt.has("free"):
		np = s.move(n.p, d.normalized() * stp, 6.0)
		if np.distance_to(n.p) < stp * 0.3:
			rt.path = []
			rt.free = -float(rt.free)
			return
	n.moving = true
	n.walk = float(n.walk) + np.distance_to(n.p)
	n.face = Gait.turn(float(n.face), d.angle(), dt, 9.0)
	n.p = np

## A broom from one patch to the next, or a round of the street: the second
## guard of a pair keeps to the first one's side.
func _beat(n: Dictionary, dt: float):
	var rt: Dictionary = n.rt
	if rt.has("lead"):
		if rt.get("goal") != rt.lead.to and float(rt.lead.rt.t) <= 0.0:      # when the first one sets off
			rt["goal"] = rt.lead.to
			rt.path.append(rt.lead.to)      # the same corners, so the way is clear
		if not rt.path.is_empty():
			var side: Vector2 = rt.path[0] + Vector2(14, 5)
			n.to = side if rt.path.size() == 1 and not s.blocked(side, 6.0) and _straight(n.p, side) else rt.path[0]
	elif float(rt.t) > 0.0:
		rt.t = float(rt.t) - dt
		return
	var d: Vector2 = n.to - (n.p as Vector2)
	var sweep := str(rt.kind) == "clean"
	if d.length() > 4.0:
		var np: Vector2 = s.move(n.p, d.normalized() * (22.0 if sweep else 32.0) * dt, 6.0)
		var gone := np.distance_to(n.p)
		n.p = np
		n.walk = float(n.walk) + gone
		n.face = Gait.turn(float(n.face), d.angle(), dt, 8.0)
		n.moving = gone > 0.01
		if n.moving:
			return
	if rt.has("lead"):
		if not rt.path.is_empty() and (n.p as Vector2).distance_to(n.to) <= 4.0:
			rt.path.pop_front()
		return
	rt.t = rng.randf_range(1.5, 5.0) if sweep else rng.randf_range(4.0, 9.0)
	n.to = _somewhere((rt.zone as Rect2).intersection(Rect2(n.p - Vector2(110, 60), Vector2(220, 120))) if sweep else rt.zone, n.p)

func _arrived(n: Dictionary):
	var rt: Dictionary = n.rt
	if str(rt.at) == "work":
		_stoop(n)
	elif str(rt.at) == "in" and str(rt.kind) == "keeper":
		_serve(n)
	elif str(rt.at) == "off" and str(rt.kind) == "keeper" and int(rt.shop.on) < 0 and Routines.duty(rt.shop.id, hour()) == -1:
		_shut(rt.shop, true)

## Further along the way they are going.
func _onward(n: Dictionary) -> Vector2:
	if not n.rt.has("free"):
		n.rt["free"] = 1.0 if hash(n.rt.id) % 2 else -1.0
	return (n.p as Vector2) + Vector2(float(n.rt.free) * 200.0, 0)

func _stoop(n: Dictionary):
	var x: Dictionary = sites[int(n.rt.site)]
	var at: Vector2 = x.a if (n.p as Vector2).distance_to(x.a) < (n.p as Vector2).distance_to(x.b) else x.b
	n.rt.t = rng.randf_range(0.7, 1.2)
	n.face = (at - (n.p as Vector2)).angle()
	n["legs"] = "kneel"

## A crate up, a crate down; when all are over, back again: one ship unloaded,
## the next one loaded.
func _shift(n: Dictionary):
	var rt: Dictionary = n.rt
	var x: Dictionary = sites[int(rt.site)]
	n.erase("legs")
	var side := 0 if (n.p as Vector2).distance_to(x.a) < (n.p as Vector2).distance_to(x.b) else 1
	if bool(rt.load):
		rt.load = false
		x.n[side] += 1
		if x.n[side] >= CRATES:
			x.from = side
	elif side == int(x.from) and x.n[side] > 0:
		x.n[side] -= 1
		rt.load = true
	elif side == int(x.from):
		rt.t = 1.0                  # none left: wait for the last to land
		return
	var to := 1 - side if bool(rt.load) else int(x.from)
	if to == side:
		rt.t = 0.6
		return
	var lane: float = x.a.y + 30.0 + float(rt.nr) * 7.0
	var end: Vector2 = x["a" if to == 0 else "b"] + STAND[int(rt.nr)]
	rt.path = [Vector2((n.p as Vector2).x + signf(end.x - (n.p as Vector2).x) * 8.0, lane), Vector2(end.x - signf(end.x - (n.p as Vector2).x) * 8.0, lane), end]

# ------------------------------------------------------------------- greeting

## The day's cleaners and the night's change over where you don't see it.
func _brooms(now: bool):
	var nr := Roster.shift(hour())
	for n in staff:
		if n.has("stretch") and int(n.turn) != nr and s.get("roster") != null and (now or _unseen(n.p)):
			s.roster.hand_over(n, nr)

## Stops sweeping to say hello.
func pause(n: Dictionary, you: Vector2):
	n.rt.t = 3.2
	n.to = n.p
	n.face = (you - (n.p as Vector2)).angle()

func _met(id: String) -> bool:
	seen[id] = true
	return clock.meet(id) >= Routines.KNOWN

func _greet(n: Dictionary, dt: float):
	if n.has("hail"):
		n.hail = float(n.hail) - dt
		if float(n.hail) <= 0.0:
			n.erase("hail")
	var id := str(n.rt.id) if n.has("rt") else str(n.face_id)
	if not seen.has(id) and (n.p as Vector2).distance_to(s.player.p) < GREET and _met(id):
		n["hail"] = 2.0

## The arms of somebody of ours, or "-" for whatever the crowd would do.
func arms(n: Dictionary) -> String:
	if n.has("hail"):
		return "wave%d" % (int(float(n.hail) * 5.0) % 2)
	if n.get("child", false) and n.moving:       # a hand for the child (street_play.gd)
		return ""
	if n.get("bag", false):
		return "bag"
	if not n.has("rt"):
		return "-"
	if str(n.rt.kind) == "clean":
		return Folk.doing(n.folk, "sweep", s.t)
	if str(n.rt.kind) == "guard":
		return ("torch" if Routines.night(hour()) > 0.4 else "") if n.moving else Folk.doing(n.folk, "guard", s.t)
	if bool(n.rt.load):
		return "carry"
	if n.has("legs"):
		return "work%d" % (int(s.t * 3.0) % 2)
	if str(n.rt.at) == "bar":
		return Folk.doing(n.folk, "eat" if bool(n.rt.place.bar) else "browse", s.t)
	return "" if n.moving else "-"

# -------------------------------------------------------------------- drawing

## Some daylight over the towers from six to twenty.
func _daylight():
	var h := hour()
	var k := smoothstep(5.5, 8.0, h) * (1.0 - smoothstep(17.5, 20.0, h))
	if absf(k - sun) < 0.01 and k != sun and k > 0.0 and k < 1.0 or k == sun:
		return
	sun = k
	k *= DAYLIGHT
	var lk: Dictionary = s.look
	var m: ShaderMaterial = s.vox.material
	m.set_shader_parameter("sun_power", float(lk.sun_power) * (1.0 + 0.9 * k))
	m.set_shader_parameter("amb_col", (lk.amb_col as Color).lerp(Color(0.5, 0.52, 0.62), k * 0.55))
	m.set_shader_parameter("fill_col", (lk.fill_col as Color).lerp(Color(0.6, 0.62, 0.7), k * 0.4))
	s.terrain.modulate = Color(1.0 + 0.55 * k, 1.0 + 0.6 * k, 1.0 + 0.55 * k)
	var sky: ShaderMaterial = s.sky.material
	sky.set_shader_parameter("zenith", (lk.zenith as Color).lerp(Color(0.22, 0.27, 0.42), k))
	sky.set_shader_parameter("haze", (lk.haze as Color).lerp(Color(0.62, 0.55, 0.6), k))

func draw(v):
	if Routines.night(hour()) > 0.4:
		for n in staff:
			if str(n.rt.kind) == "guard" and n.moving and s.visible_at(n.p, 60.0):
				var at: Vector2 = n.p + Vector2.from_angle(float(n.face)) * 34.0
				v.add_light(at, s.ground_lift(at) + 14.0, 60.0, Color(0.95, 0.97, 1.0), 1.1)
	for x in sites:
		for i in range(2):
			var p: Vector2 = x.a if i == 0 else x.b
			if not s.visible_at(p, 70.0):
				continue
			var z: float = s.ground_lift(p)
			v.put("vx_ds_pallet", p, 0.0, 1.0, Color(0, 0, 0, 1), z, p.y)
			for c in range(int(x.n[i])):
				v.put("vx_ds_crate", p + STACK[c % 3], 0.0, 1.0, Color(0, 0, 0, 1), z + 3.75 + (c / 3) * 6.75, p.y + 2.0 + c * 0.05)
			v.add_light(p + Vector2(0, 14), z + 34.0, 110.0, Color(1.0, 0.78, 0.5), 0.8)
	for x in shops:
		if bool(x.shut) and s.visible_at(x.door, 70.0):
			var b := Vector2(x.r.position.x + 40.0, x.r.end.y - 5.0)
			v.put("vx_ds_closed", b, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(b), b.y + 0.2)
			v.add_light(b + Vector2(0, 10), s.ground_lift(b) + 12.0, 46.0, Color(1.0, 0.3, 0.2), 0.8)
	for n in faces:
		if str(n.bot) != "" and s.visible_at(n.bot_p, 20.0):
			var bp: Vector2 = n.bot_p
			v.put(g.machines.bot_pose(str(n.bot), "walk" if n.moving else "", float(g.time), float(n.walk)), bp, ((n.p as Vector2) - bp).angle(), 0.55, Color(0, 0, 0, 1),
				s.ground_lift(bp) + (5.0 if str(n.bot) == "vx_bot_glim" else 0.0), bp.y)

## The dark in a shut shop, over its floor.
func shade(ci: CanvasItem):
	for x in shops:
		if bool(x.shut) and s.visible_at(x.r.get_center(), 200.0):
			var r: Rect2 = x.r
			r.position.y -= s.ground_lift(r.get_center()) * s.vox.view_tan
			ci.draw_rect(r, DARK)
