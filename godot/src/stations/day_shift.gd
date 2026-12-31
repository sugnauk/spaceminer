extends RefCounted
## A station's day, as you see it happen (room.day, on station_deck.gd and
## tube_deck.gd; hours in stations/routines.gd):
##   - Shopkeepers walk in, stand behind their counter, and at closing time turn
##     the light off, leave the CLOSED board in the doorway and go for a drink
##     or home. A shut shop still sells: its displays and terminal work. Shops
##     that never shut change keepers, who pass in the doorway.
##   - Dock hands carry crates from one pallet to the other in three shifts,
##     then go to the bar together, then home.
##   - Cleaners push a broom from patch to patch and security walks its rounds in
##     pairs, day and night, with a torch when the light is down (n.duty).
##   - People eat and drink at the seats by the food counters, and leave a shop
##     with a bag.
##   - Townspeople sleep, so the streets thin out and the light sinks at night.
##   - Travellers you have seen elsewhere turn up; anyone you keep meeting waves.
##
## Everyone with a routine is one of the crowd's own people (n.rt): the crowd
## moves and draws them, and asks here where to go next (next(), arrived()).
## n.rt: {kind, id, home, want, at, leg, due, ...}. Out of your sight they are
## put where they should be instead of walking.

const Routines := preload("res://src/stations/routines.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Neighbours := preload("res://src/stations/neighbours.gd")
const Roster := preload("res://src/stations/roster.gd")
const SITES := 2                # places where dock hands work
const GANG := 3                 # hands on a shift at each
const CRATES := 9               # they move from one pallet to the other, and back
const STACK := [Vector2(-10.5, 1.5), Vector2(0, 1.5), Vector2(10.5, 1.5)]
const STAND := [Vector2(0, 21), Vector2(-25, 6), Vector2(25, 6)]
const SEATS := 30               # seats nearest the bar that count as at the bar
const FAR := 430.0              # this far off and out of the picture nobody sees you appear
const LATE := 100.0             # seconds until someone who hasn't arrived is put there
const GREET := 72.0
const LOCALS := 0.4             # this many more people than the deck has anyway, who come to eat, drink and shop
const CLEANERS := 4             # where the station is one deck; half as many in each area of a tube
const PAIRS := 2                # of guards, likewise
const PATCH := 110.0            # how far a cleaner goes for the next stretch
const STRETCH := 420.0          # and how far from the middle of their own part of the deck
const ROUND := 1300.0           # and guards for the next corner
const FOOD := ["bar", "grill", "noodles", "cafe", "food2"]
const CELL := 6.0               # the grid a keeper finds the way round the counter on
const NIGHT := Color(0.8, 0.76, 0.8)
const DARK := Color(0.01, 0.015, 0.04, 0.58)

var room
var g
var crowd
var clock                       # g.routines
var sites: Array = []           # {a, b: pallets, n: [crates on each], from: 0 or 1}
var shops: Array = []           # {z, id, k (keeper), staff: [person], who: [looks], on, shut, door, way (counter to door)}
var hands: Array = []           # dock hands
var faces: Array = []           # travellers
var staff: Array = []           # cleaners and guards
var doors: Array = []           # where people live
var seats: Array = []
var seen := {}                  # met this visit
var tick := 0.0
var dusk: ColorRect             # the evening, over the deck and under the screens (the voxel layer keeps data in its colours, so it can't be tinted)

func _init(r):
	room = r
	g = r.g
	clock = g.routines

# ------------------------------------------- what an outlaw port changes (den_day.gd)

func hour() -> float:
	return clock.hour()

## The floor p is on.
func _fl(_p: Vector2) -> int:
	return 0

## The crowd's people who live here.
func _town() -> Array:
	return crowd.floors[0]

## Someone stepped out of the lift on another floor.
func _moved(_n: Dictionary):
	pass

func _find_doors():
	for h in room.house_fronts:
		var p: Vector2 = h.p + Vector2(-float(h.wide) * 0.5 + 1.5 * room.T, 13.0)
		if not room.blocked(p, 5.0) and crowd.tile_at(0, p) >= 0:
			doors.append(p)

# ------------------------------------------------------------------ building

## Pallets for the dock hands, before the deck's props are sorted.
func build():
	for c in room.dock_sites():
		if sites.size() >= SITES:
			break
		var s := _site(c)
		if s.is_empty():
			continue
		s["n"] = [CRATES, 0]
		s["from"] = 0
		sites.append(s)
		for p in [s.b] if s.has("lift") else [s.a, s.b]:
			room.add_prop("vx_ds_pallet", p, room.HALL_SLOT, 0.0, Vector2(36, 26))
		room.lamp(((s.a as Vector2) + s.b) * 0.5 + Vector2(0, 20))

## Room for two pallets and the way between them, as near c as there is.
## At a dock with a cargo lift (dock_lift.gd) that is one of the two.
func _site(c: Vector2) -> Dictionary:
	var bay = room.bay_near(c) if room.has_method("bay_near") else null
	if bay != null:
		var s := _by_lift(bay)
		if not s.is_empty():
			bay.site = s
			return s
	var best := {}
	var bd := INF
	for y in range(-11, 12):
		for x in range(-14, 15):
			var a := c + Vector2(x, y) * 24.0
			for d in [Vector2(132, 0), Vector2(-132, 0), Vector2(0, 120)]:
				var b: Vector2 = a + d
				var far := ((a + b) * 0.5).distance_to(c)
				if far < bd and _roomy(a) and _roomy(b) and _roomy((a + b) * 0.5):
					bd = far
					best = {"a": a, "b": b}
	return best

func _by_lift(bay) -> Dictionary:
	var a: Vector2 = bay.front()
	var best := {}
	var bd := 420.0
	for y in range(-14, 15):
		for x in range(-14, 15):
			var b := a + Vector2(x, y) * 24.0
			var d := b.distance_to(a)
			if d > 92.0 and d < bd and _roomy(b):
				bd = d
				best = {"a": a, "b": b, "lift": bay, "n": [CRATES, 0], "from": 0}
	return best

## Where hand nr stands at pallet side (0 a, 1 b).
func _stand(s: Dictionary, side: int, nr: int) -> Vector2:
	return s.a + s.lift.STAND[nr] if side == 0 and s.has("lift") else s["a" if side == 0 else "b"] + STAND[nr]

func _roomy(p: Vector2) -> bool:
	for o in [Vector2.ZERO, Vector2(-26, 0), Vector2(26, 0), Vector2(0, 22), Vector2(0, -18)]:
		var q: Vector2 = p + o
		if room.blocked(q, 11.0) or room.base_z(q) != room.base_z(p) or room.on_stairs(q) or room.on_track(q):
			return false
	for s in room.spots[0]:
		if (s.p as Vector2).distance_squared_to(p) < 1600.0:
			return false
	for z in range(Items.ZONES.size()):
		if room.zone_open(z) and room.shop_rect(z).grow(44.0).has_point(p):
			return false
	return sites.all(func(s): return (s.a as Vector2).distance_to(p) > 90.0 and (s.b as Vector2).distance_to(p) > 90.0)

## The people, once the crowd is there; each where the hour has them.
func people(c):
	crowd = c
	_find_doors()
	_find_seats()
	dusk = ColorRect.new()
	dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dusk.material = CanvasItemMaterial.new()
	dusk.material.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	room.add_child(dusk)
	room.move_child(dusk, room.world.get_index() + 1)
	var h: float = hour()
	_beds()
	var by := {}
	for k in room.keepers:
		if int(k.zone) < 0:          # nobody's shop: a card player (deck_courts.gd)
			continue
		by.get_or_add(int(k.zone), []).append(k)
	for z in by:
		var id := str(Items.ZONES[z].id)
		if by[z].size() == 1 and Routines.duty(id, h) != -2 and not room.big_store(z):
			_shop(z, id, by[z][0])
	for i in range(sites.size() * GANG * Routines.GANGS.size()):
		var n := _person("d%d:%d" % [_wi(), i], "dock", Neighbours.make(crowd.mix, "dockhand", _wi() * 131 + i * 17))
		n.rt.merge({"gang": i % 3, "site": i / (GANG * 3), "nr": (i / 3) % GANG, "load": false})
		n.style = "crew"
		hands.append(n)
		_put(n, Routines.gang(int(n.rt.gang), h))
	_travellers()
	_locals()
	for n in _town():
		if str(n.style) == "human" and not n.has("rt") and Folk.dice(n.folk, 9) < 0.18:
			n["bag"] = true
	_staff()

func _beds():
	for n in _town():
		if sleeps(n) and str(n.state) != "gone":
			crowd._leave(n)
			n.state = "gone"
			n.home = Vector2.INF
			n.t = crowd.or_rng.randf_range(2.0, 20.0)

## Everyone where the hour has them, at once (after the clock jumped).
func settle():
	var h: float = hour()
	_brooms(true)
	_beds()
	for n in _town():
		if str(n.state) == "gone" and not n.has("rt") and not sleeps(n):
			crowd._start(n)
	for n in hands:
		n.rt.load = false
		_put(n, Routines.gang(int(n.rt.gang), h))
	for s in sites:
		s.n = [CRATES, 0]
		s.from = 0
		if s.has("lift"):
			s.lift.reset()
	for s in shops:
		var d := Routines.duty(str(s.id), h)
		for i in range(s.staff.size()):
			_put(s.staff[i], _keeper_want(s, i, d))

func _wi() -> int:
	return int(room.opts.get("wi", 0))

func _person(id: String, kind: String, folk: Dictionary, fl := 0) -> Dictionary:
	var n: Dictionary = crowd.make_npc(fl)
	n.style = "human"
	n.folk = folk
	n.look.helmet = ""
	n.bot = ""
	n["rt"] = {"id": id, "kind": kind, "want": "", "at": "", "leg": "", "due": INF, "home": Vector2.INF}
	crowd.npcs.append(n)
	crowd.floors[fl].append(n)
	return n

# ------------------------------------------------------ cleaners and guards

## People who live here and are out for something: a meal, a drink, the shops.
func _locals():
	for i in range(roundi(_town().size() * LOCALS)):
		var n: Dictionary = crowd.make_npc(0)
		if str(n.style) in ["guard", "crew"]:
			n.style = "human"
			n.folk = Folk.make("town", int(n.id) * 53 + _wi())
		n["local"] = true
		crowd.npcs.append(n)
		crowd.floors[0].append(n)
		crowd._start(n)
		if sleeps(n):
			crowd._leave(n)
			n.state = "gone"
			n.home = Vector2.INF

func _staff():
	var many: int = room.areas.size() if room.has_method("area_of") else 1
	for a in range(many):
		for i in range(CLEANERS if many == 1 else CLEANERS / 2):
			_worker("clean", 0, a, i)
		for i in range(PAIRS if many == 1 else maxi(1, PAIRS / 2)):
			_pair_up(0, a, i)

func _pair_up(fl: int, area: int, i: int):
	var a := _worker("guard", fl, area, 40 + i * 2)
	var b := _worker("guard", fl, area, 41 + i * 2)
	b.p = a.p
	b.speed = a.speed
	a.duty["mate"] = b
	b.duty["led"] = true

func _worker(kind: String, fl: int, area: int, i: int) -> Dictionary:
	if crowd.get("now") != null:
		crowd.now = area                # the part of the station they belong to
		crowd._ready_lists(fl)
	var n: Dictionary = crowd.make_npc(fl)
	n.style = "human"
	n.look.helmet = ""
	n.bot = ""
	n.folk = _outfit(kind, _wi() * 77 + fl * 1009 + area * 211 + i * 13)
	n.speed = 24.0 if kind == "clean" else 34.0
	var dice: RandomNumberGenerator = crowd.rng
	if kind == "clean":                 # the same stretch every visit
		n["stretch"] = "w%d:%d:%d:%d" % [_wi(), fl, area, i]
		n["turn"] = Roster.shift(hour())
		n.folk = Roster.cleaner(str(n.stretch), int(n.turn))
		crowd.rng = RandomNumberGenerator.new()
		crowd.rng.seed = hash(n.stretch)
	n.p = crowd._anywhere(fl)
	crowd.rng = dice
	n.bot_p = n.p
	n["duty"] = {"kind": kind, "mid": n.p, "own": n.p, "left": 5}
	n.t = crowd.or_rng.randf_range(0.0, 3.0)
	crowd.npcs.append(n)
	crowd.floors[fl].append(n)
	staff.append(n)
	return n

func _outfit(kind: String, seed_: int) -> Dictionary:
	return Folk.make("cleaner" if kind == "clean" else "officer", seed_)

## Where someone on duty goes next (the crowd's choose()).
func beat(n: Dictionary):
	var d: Dictionary = n.duty
	var f: int = n.fl
	n.t = 2.0
	if d.has("led"):
		return                          # the other one leads
	if str(d.kind) == "clean":
		d.left = int(d.left) - 1
		if int(d.left) <= 0:
			d.left = 4 + crowd.or_rng.randi() % 5
			d.mid = _corner(f, d.own, STRETCH)
		for _i in range(6):
			var p: Vector2 = d.mid + Vector2(crowd.or_rng.randf_range(-PATCH, PATCH), crowd.or_rng.randf_range(-PATCH, PATCH) * 0.5)
			if not room.blocked(p, 9.0) and crowd._go(n, p):
				return
		return
	var to := _corner(f, n.p, ROUND)
	if crowd._go(n, to) and d.has("mate"):
		crowd._go(d.mate, to, [to + Vector2(13, 4)] if not room.blocked(to + Vector2(13, 4), 6.0) else [])

func _corner(f: int, from: Vector2, far: float) -> Vector2:
	var to: Vector2 = from
	for _i in range(12):
		to = crowd._anywhere(f)
		var d := to.distance_to(from)
		if d > 160.0 and d < far:
			return to
	return to

## How long they stand where they got to.
func rest(n: Dictionary) -> float:
	return crowd.or_rng.randf_range(1.5, 5.0) if str(n.duty.kind) == "clean" else crowd.or_rng.randf_range(4.0, 9.0)

## The day's cleaners and the night's change over where you don't see it.
func _brooms(now: bool):
	var nr := Roster.shift(hour())
	for n in staff:
		if n.has("stretch") and int(n.turn) != nr and room.get("roster") != null and (now or _unseen(n.p)):
			room.roster.hand_over(n, nr)

## Stops sweeping to say hello.
func pause(n: Dictionary, you: Vector2):
	n.path = []
	n.v = Vector2.ZERO
	n.moving = false
	n.state = "idle"
	n.t = 3.2
	n.gaze = 4.0
	n.home = n.p
	n["look_a"] = (you - (n.p as Vector2)).angle()

func _torch(n: Dictionary) -> bool:
	return str(n.folk.job) == "officer" and Routines.night(hour()) > 0.4

func _shop(z: int, id: String, k: Dictionary):
	var s := {"z": z, "id": id, "k": k, "staff": [], "who": [], "on": -1, "shut": true, "door": room.shop_entry(z), "way": []}
	s.way = _way_out(s)
	shops.append(s)
	var first: Dictionary = room.keeper_who(k)
	k["away"] = true                # until somebody comes on
	for i in range(2 if Routines.RELIEF.has(id) else 1):
		var folk: Dictionary = first if i == 0 else Neighbours.make(crowd.mix, Folk.keeper_job(id), int(first.seed) + 501, int(first.cloth))
		var n := _person("k%d:%s:%d" % [_wi(), id, i], "keeper", folk, int(k.fl))
		if i == 0 and k.has("oruun"):
			n.style = "oruun"
			n.look = k.oruun
		n.rt["shop"] = s
		n.rt["nr"] = i
		s.staff.append(n)
	var d := Routines.duty(id, hour())
	for i in range(s.staff.size()):
		_put(s.staff[i], _keeper_want(s, i, d))

## Travellers take the place of some of the crowd: they do what it does.
func _travellers():
	var pick: Array = _town().filter(func(n): return not n.has("rt") and str(n.style) == "human")
	var l: Array = clock.faces_at(_wi())
	for j in range(mini(l.size(), pick.size())):
		var n: Dictionary = pick[(j * 11 + 5) % pick.size()]
		var i := int(l[j])
		n.folk = Routines.traveller(i)
		n.look.helmet = ""
		n.bot = str(Routines.FACES[i][3])
		n["face_id"] = "t%d" % i
		if str(n.state) == "gone":
			n.t = 0.1
		faces.append(n)

func _find_seats():
	for id in FOOD:
		var z := Items.zone_index(id)
		if z >= 0 and room.zone_open(z):
			var e: Vector2 = room.shop_entry(z)
			for s in room.spots[_fl(e)]:
				if str(s.kind) == "sit" and (s.p as Vector2).distance_to(e) < 330.0:
					s["food"] = true
	var at := Vector2.INF
	for id in ["bar", "grill", "noodles", "cafe"]:
		var z := Items.zone_index(id)
		if room.zone_open(z):
			at = room.shop_entry(z)
			break
	if at == Vector2.INF:
		return
	seats = room.spots[_fl(at)].filter(func(s): return str(s.kind) == "sit" and _area(s.p) == _area(at))
	seats.sort_custom(func(a, b): return (a.p as Vector2).distance_squared_to(at) < (b.p as Vector2).distance_squared_to(at))
	seats = seats.slice(0, SEATS)

## From behind the counter to the doorway, round whatever stands there. Where
## the counter closes the shop off, through the gap beside it.
func _way_out(s: Dictionary) -> Array:
	var r: Rect2 = room.shop_rect(int(s.z))
	var kp: Vector2 = s.k.p
	var a := AStarGrid2D.new()
	var from := (r.position / CELL).floor()
	a.region = Rect2i(Vector2i(from), Vector2i((r.size / CELL).ceil()))
	a.cell_size = Vector2(CELL, CELL)
	a.offset = Vector2(CELL, CELL) * 0.5
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.update()
	var things := {}                # middles of what can be seen there
	for p in room.props[0]:
		if r.grow(20.0).has_point(p[1]):
			things[(p[1] as Vector2).round()] = true
	for d in room.displays:
		if r.grow(20.0).has_point(d.p):
			things[(d.p as Vector2).round()] = true
	for b: Rect2 in room.solids:
		if not b.intersects(r) or b.has_point(kp) and not things.has(b.get_center().round()):
			continue
		var w := 40.0 if things.has(b.get_center().round()) else 5.0
		var q := b.grow_individual(5.0, 3.0, 5.0, 3.0)
		for y in range(floori(q.position.y / CELL), ceili(q.end.y / CELL)):
			for x in range(floori(q.position.x / CELL), ceili(q.end.x / CELL)):
				var c := Vector2i(x, y)
				if a.is_in_boundsv(c) and q.has_point((Vector2(c) + Vector2(0.5, 0.5)) * CELL):
					a.set_point_weight_scale(c, maxf(a.get_point_weight_scale(c), w))
	var lim := Rect2(Vector2(a.region.position), Vector2(a.region.size) - Vector2.ONE)
	var i := Vector2i((kp / CELL).floor().clamp(lim.position, lim.end))
	var j := Vector2i(((s.door as Vector2) / CELL).floor().clamp(lim.position, lim.end))
	var pts := a.get_point_path(i, j)
	var out: Array = []             # the corners only
	for m in range(1, pts.size() - 1):
		if (pts[m] - pts[m - 1]).normalized().dot((pts[m + 1] - pts[m]).normalized()) < 0.99:
			out.append(pts[m])
	return out + [s.door]

# ------------------------------------------------------------------ the day

## A townsperson of the crowd who should be in bed.
func sleeps(n: Dictionary) -> bool:
	return not n.has("rt") and not n.has("duty") and not n.has("face_id") and str(n.style) != "guard" and Routines.abed(int(n.id), hour())

func _keeper_want(s: Dictionary, i: int, d: int) -> String:
	if d == i:
		return "work"
	# a drink after closing, for most
	var h: float = hour()
	var hrs: Array = Routines.HOURS.get(s.id, Routines.RELIEF.get(s.id, []))
	var end := float(hrs[1 - i])
	return "bar" if hash([_wi(), s.id, i]) % 3 != 0 and Routines.within(h, end, fposmod(end + 1.5, 24.0)) else "home"

func step(dt: float):
	dusk.color = Color.WHITE.lerp(NIGHT, Routines.night(hour()))
	dusk.visible = dusk.color != Color.WHITE
	dusk.size = room.get_viewport_rect().size
	for n in faces + hands:
		_greet(n, dt)
	tick -= dt
	if tick > 0.0:
		return
	tick = 0.25
	var h: float = hour()
	_brooms(false)
	for n in hands:
		_want(n, Routines.gang(int(n.rt.gang), h))
	for s in shops:
		var d := Routines.duty(str(s.id), h)
		for i in range(s.staff.size()):
			var w := _keeper_want(s, i, d)
			# a keeper waits for the one who takes over
			if w != "work" and int(s.on) == i and d >= 0:
				var m: Dictionary = s.staff[d]
				if str(m.rt.leg) != "in":
					continue
			_want(s.staff[i], w)

func _want(n: Dictionary, w: String):
	var rt: Dictionary = n.rt
	if str(rt.want) != w:
		if bool(rt.get("load", false)) and str(rt.at) == "work":
			return                  # puts the crate down first
		rt.want = w
		if _unseen(n.p) and _unseen(_target(n, w)):
			_put(n, w)
		else:
			_set_off(n)
		return
	if str(rt.at) == "" and float(room.t) > float(rt.due):
		if _unseen(n.p) and _unseen(_target(n, w)):
			_put(n, w)
		else:
			_set_off(n)

func _unseen(p: Vector2) -> bool:
	return p == Vector2.INF or ((room.player.p as Vector2).distance_to(p) > FAR and not room.visible_at(p, 60.0, 0.0))

func _target(n: Dictionary, w: String) -> Vector2:
	match w:
		"work":
			return n.rt.shop.door if str(n.rt.kind) == "keeper" else sites[int(n.rt.site)].a
		"bar":
			return seats[0].p if not seats.is_empty() else _home(n)
	return _home(n)

## The door someone lives behind: always the same one. Where no house can be
## reached they come and go by lift, or by the tube.
func _home(n: Dictionary) -> Vector2:
	var rt: Dictionary = n.rt
	if rt.home != Vector2.INF:
		return rt.home
	var from: Vector2 = rt.shop.door if str(rt.kind) == "keeper" else sites[int(rt.site)].a + STAND[0]
	var l: Array = doors.filter(func(p): return _area(p) == _area(from) and (p as Vector2).distance_to(from) < 1300.0)
	for k in range(mini(4, l.size())):
		var p: Vector2 = l[posmod(hash([rt.id, k]), l.size())]
		if not crowd.path(_fl(from), from, p).is_empty():
			rt.home = p
			return p
	rt.home = _hub(from)
	if rt.home == Vector2.INF:
		var bd := INF
		for s in room.spots[_fl(from)]:
			if str(s.kind) == "lift" and (s.p as Vector2).distance_to(from) < bd:
				bd = (s.p as Vector2).distance_to(from)
				rt.home = s.p
	return rt.home

func _area(p: Vector2) -> int:
	return room.area_of(p / room.T) if room.has_method("area_of") else 0

## Where the tube stops in p's area.
func _hub(p: Vector2) -> Vector2:
	return room.stops[_area(p)].p if room.has_method("area_of") and not room.stops.is_empty() and _area(p) >= 0 else Vector2.INF

# ----------------------------------------------------------- moving somebody

## Give up what they are at: seat, counter, crates.
func _quit(n: Dictionary):
	var rt: Dictionary = n.rt
	if not n.spot.is_empty():
		if is_same(n.spot.taken, n):
			n.spot.taken = null
		n.spot = {}
	if str(rt.kind) == "keeper":
		var s: Dictionary = rt.shop
		if int(s.on) == int(rt.nr):
			s.on = -1
			s.k["away"] = true
			n.p = s.k.p
			n.face = s.k.face
			n.bot_p = n.p
	rt.at = ""
	n.erase("legs")
	n.path = []
	n.v = Vector2.ZERO

## Straight there, for when nobody is looking.
func _put(n: Dictionary, w: String):
	_quit(n)
	var rt: Dictionary = n.rt
	rt.want = w
	rt.at = w
	rt.leg = ""
	rt.due = INF
	n.state = "gone"
	n.t = INF
	match w:
		"work":
			if str(rt.kind) == "keeper":
				_on_duty(n)
				_moved(n)
				return
			var s: Dictionary = sites[int(rt.site)]
			n.p = _stand(s, int(s.from), int(rt.nr))
			n.state = "idle"
			n.t = 0.2 + float(rt.nr) * 1.3
			n.home = n.p
		"bar":
			var s := _seat()
			if s.is_empty():
				rt.at = "home"
				n.p = _home(n)
			else:
				_sit(n, s)
		"home":
			n.p = _home(n)
			if str(rt.kind) == "keeper":
				_shut(rt.shop)
	_moved(n)

func _shut(s: Dictionary):
	if Routines.duty(str(s.id), hour()) == -1 and int(s.on) < 0 and not bool(s.shut):
		s.shut = true
		room.pools.queue_redraw()

func _on_duty(n: Dictionary):
	var s: Dictionary = n.rt.shop
	var k: Dictionary = s.k
	n.state = "gone"
	n.t = INF
	n.rt.at = "work"
	n.rt.leg = ""
	n.rt.due = INF
	s.on = int(n.rt.nr)
	k["folk"] = n.folk
	k["post_id"] = n.rt.id
	if str(n.style) == "oruun":
		k["oruun"] = n.look
	else:
		k.erase("oruun")
	k.erase("away")
	n.p = k.p
	if bool(s.shut):
		s.shut = false
		if room.pools != null:
			room.pools.queue_redraw()

func _seat() -> Dictionary:
	for s in seats:
		if s.taken == null:
			return s
	return {}

func _sit(n: Dictionary, s: Dictionary):
	s.taken = n
	n.spot = s
	n.p = s.p
	n.home = s.p
	n.face = float(s.face)
	n["fa"] = float(s.face)
	n.moving = false
	n.state = "act"
	n.t = INF
	n.rt.at = "bar"
	n.rt.leg = ""
	n.rt.due = INF

## On foot, from where they are to where the hour wants them.
func _set_off(n: Dictionary):
	var rt: Dictionary = n.rt
	var in_shop := str(rt.kind) == "keeper" and (int(rt.shop.on) == int(rt.nr) or str(rt.leg) in ["in", "out"])
	if str(rt.at) == "home":
		n.p = _home(n)
		n.face = PI * 0.5
	_quit(n)
	rt.due = float(room.t) + LATE
	n.home = Vector2.INF
	if in_shop:
		rt.leg = "out"
		n.path = (rt.shop.way as Array).duplicate()
		n.state = "walk"
		return
	_leg(n)

## The next stretch: straight there, or by the tube from another area.
func _leg(n: Dictionary):
	var rt: Dictionary = n.rt
	var to := _target(n, str(rt.want))
	var s := {}
	rt.leg = str(rt.want)
	if str(rt.want) == "bar":
		s = _seat()
		if s.is_empty():
			to = _home(n)
			rt.leg = "home"
		else:
			to = s.p
	elif str(rt.want) == "work" and str(rt.kind) == "dock":
		var st: Dictionary = sites[int(rt.site)]
		to = _stand(st, int(st.from), int(rt.nr))
	if _area(n.p) != _area(to) and _hub(n.p) != Vector2.INF and _hub(to) != Vector2.INF:
		if (n.p as Vector2).distance_to(_hub(n.p)) < 90.0:
			_ride(n)
			return
		rt.leg = "train"
		to = _hub(n.p)
		s = {}
	if not crowd._go(n, to, (s.get("via", []) as Array) + [to]):
		_put(n, str(rt.want))       # nowhere to walk
		return
	if not s.is_empty():
		s.taken = n
		n.spot = s

## Aboard the tube: gone for the ride, then on the platform at the other end.
func _ride(n: Dictionary):
	n.rt.leg = "ride"
	n.rt.due = float(room.t) + LATE
	n.state = "gone"
	n.t = 8.0 + float(n.rt.nr) * 0.6

## They got to the end of their path (station_crowd.gd _arrive()).
func arrived(n: Dictionary):
	var rt: Dictionary = n.rt
	match str(rt.leg):
		"out":
			_shut(rt.shop)
			_leg(n)
		"train":
			_ride(n)
		"home":
			rt.at = "home"
			rt.due = INF
			n.state = "gone"
			n.t = INF
		"bar":
			_sit(n, n.spot)
		"work":
			if str(rt.kind) == "keeper":
				# in at the door: the light goes on, whoever was here can go
				rt.leg = "in"
				if bool(rt.shop.shut):
					rt.shop.shut = false
					room.pools.queue_redraw()
				var back: Array = (rt.shop.way as Array).duplicate()
				back.reverse()
				n.path = back.slice(1) + [rt.shop.k.p]
				n.state = "walk"
				return
			rt.at = "work"
			rt.due = INF
			_stoop(n)
		"in":
			if int(rt.shop.on) >= 0 and int(rt.shop.on) != int(rt.nr):
				_quit_post(rt.shop)
			_on_duty(n)
		"fetch", "haul":
			_stoop(n)

## The one still at the counter makes way.
func _quit_post(s: Dictionary):
	var m: Dictionary = s.staff[int(s.on)]
	m.rt.want = _keeper_want(s, int(m.rt.nr), Routines.duty(str(s.id), hour()))
	_set_off(m)

## What to do now (station_crowd.gd choose() and _reappear()).
func next(n: Dictionary):
	var rt: Dictionary = n.rt
	if str(rt.leg) == "ride":
		n.p = _hub(_target(n, str(rt.want)))
		_moved(n)
		_leg(n)
		return
	if str(rt.kind) == "dock" and str(rt.at) == "work":
		_shift(n)
		return
	n.t = 1.0

## Bent over a pallet for a moment.
func _stoop(n: Dictionary):
	var s: Dictionary = sites[int(n.rt.site)]
	var at: Vector2 = s.a if (n.p as Vector2).distance_to(s.a) < (n.p as Vector2).distance_to(s.b) else s.b
	n.moving = false
	n.v = Vector2.ZERO
	n.state = "idle"
	n.t = crowd.or_rng.randf_range(0.7, 1.2)
	n.home = n.p
	n.gaze = INF
	n["look_a"] = (at - (n.p as Vector2)).angle()
	n["legs"] = "kneel"

## A crate up, a crate down. When the pallet is empty and the last one is over,
## they start on the way back: one ship unloaded, the next one loaded.
func _shift(n: Dictionary):
	var rt: Dictionary = n.rt
	var s: Dictionary = sites[int(rt.site)]
	n.erase("legs")
	var side := 0 if (n.p as Vector2).distance_to(s.a) < (n.p as Vector2).distance_to(s.b) else 1
	var bay = s.lift if side == 0 and s.has("lift") else null
	if bay != null and not (bay.can_put() if bool(rt.load) else int(s.from) != 0 or bay.can_take()):
		n.t = 0.6                   # the lift is away, or full
		n.gaze = 0.0
		return
	if bool(rt.load):
		rt.load = false
		if bool(rt.get("yours", false)):
			rt.yours = false        # one of your crates: into the station's store
		else:
			s.n[side] += 1
			if s.n[side] >= CRATES:
				s.from = side
			if bay != null:
				bay.put()
	elif side == int(s.from) and s.n[side] > 0:
		if bay != null:
			rt["yours"] = not bay.goods.is_empty()
			s.n[side] -= 0 if bool(rt.yours) else 1
			bay.take()
		else:
			s.n[side] -= 1
		rt.load = true
	elif side == int(s.from):
		n.t = 1.0                   # none left: wait for the last to land
		n.gaze = 0.0
		return
	var to := 1 - side if bool(rt.load) else int(s.from)
	if to == side:
		n.t = 0.6
		return
	rt.leg = "haul" if bool(rt.load) else "fetch"
	var p := _stand(s, to, int(rt.nr))
	if not crowd._go(n, p, [p]):
		n.path = [p]
		n.state = "walk"

# ------------------------------------------------------------------- greeting

## Someone you have come across often enough raises a hand as you pass.
func _greet(n: Dictionary, dt: float):
	if n.has("hail"):
		n.hail = float(n.hail) - dt
		if float(n.hail) <= 0.0:
			n.erase("hail")
	var id := str(n.rt.id) if n.has("rt") else str(n.face_id)
	if seen.has(id):
		return
	var p: Vector2 = n.p
	if str(n.state) == "gone":
		return
	elif not n.vis or p.distance_to(room.player.p) > GREET:
		return
	seen[id] = true
	if clock.meet(id) >= Routines.KNOWN:
		n["hail"] = 2.0

## The arms of somebody of ours, or "-" for whatever the crowd would do.
func arms(n: Dictionary, mv: bool) -> String:
	if n.has("duty"):
		if str(n.duty.kind) == "clean" and n.has("hail"):
			return "wave%d" % (int(float(n.hail) * 5.0) % 2)
		if str(n.duty.kind) == "clean":
			return Folk.doing(n.folk, "sweep", room.t)
		return ("torch" if _torch(n) else "") if mv or n.folk.has("gun") else "-"
	if n.has("rt") and bool(n.rt.get("load", false)):
		return "carry"
	if n.has("legs"):
		return "work%d" % (int(room.t * 3.0) % 2)
	if n.has("hail"):
		var w := "wave%d" % (int(float(n.hail) * 5.0) % 2)
		if room.vox.has_sprite("vx_folk_%s_a_%s" % [n.folk.job, w]):
			return w
		return "drink1" if str(n.state) == "act" else "-"
	return "" if mv and n.has("rt") else "-"

# -------------------------------------------------------------------- drawing

## Where the shops that are shut stand, for asking about many lamps.
func dark_shops() -> Array:
	return shops.filter(func(s): return bool(s.shut)).map(func(s): return room.shop_rect(int(s.z)))

## Is a lamp in a shop that is shut?
func unlit(p: Vector2) -> bool:
	for s in shops:
		if bool(s.shut) and room.shop_rect(int(s.z)).has_point(p):
			return true
	return false

func shut(z: int) -> bool:
	return shops.any(func(s): return int(s.z) == z and bool(s.shut))

func draw(v):
	for n in staff:
		if n.vis and str(n.duty.kind) == "guard" and str(n.state) == "walk" and _torch(n):
			var at: Vector2 = n.p + Vector2.from_angle(float(n.face)) * 34.0
			v.add_light(at, room.floor_z(at) + 14.0, 60.0, Color(0.95, 0.97, 1.0), 1.1)
	for s in sites:
		for i in range(2):
			var p: Vector2 = s.a if i == 0 else s.b
			if i == 0 and s.has("lift"):
				continue                # on the lift, or down in the hangar
			if not room.visible_at(p, 60.0):
				continue
			var z: float = room.floor_z(p) + 3.75
			for c in range(int(s.n[i])):
				var q: Vector2 = p + STACK[c % 3]
				v.put("vx_ds_crate", q, 0.0, 1.0, Color(0, 0, 0, 1), z + (c / 3) * 6.75, p.y + 2.0 + c * 0.05)
	for s in shops:
		if bool(s.shut) and room.visible_at(s.door, 60.0):
			var b := board(s)
			v.put("vx_ds_closed", b, 0.0, 1.0, Color(0, 0, 0, 1), room.floor_z(b), b.y + 0.2)
			v.add_light(b + Vector2(0, 10), room.floor_z(b) + 12.0, 46.0, Color(1.0, 0.3, 0.2), 0.8)

## The board stands to one side of the doorway, so you can still walk in.
func board(s: Dictionary) -> Vector2:
	var r: Rect2 = room.shop_rect(int(s.z))
	var north := str(Items.ZONES[int(s.z)].row) == "n"
	return Vector2(r.position.x + 40.0, r.end.y - 5.0 if north else r.position.y + 15.0)

## The dark in a shut shop, over its floor.
func draw_dark(ci: CanvasItem):
	for s in shops:
		if bool(s.shut):
			var r: Rect2 = room.shop_rect(int(s.z))
			if room.view_rect.grow(60.0).intersects(r):
				r.position.y -= room.floor_z(r.get_center()) * room.vox.view_tan
				ci.draw_rect(r, DARK)
