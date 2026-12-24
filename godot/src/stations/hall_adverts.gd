extends RefCounted
## Adverts, posters, televisions and graffiti in the places under a roof: the
## stations, the great decks, the motherships and war bases, Gallows Rock and
## the criminal bases. An exchange.gd (and every deck_room.gd) builds one when
## all else stands, so it only uses what is left: bare back walls, house
## fronts, the odd clear spot of floor. What a sheet shows is ad_picks.gd's
## business: painted banners (art/banners.gd) for what is sold, real goods, the shops of this floor with the way to them, whoever
## rules here. Every old wall screen becomes a television with the news on.
##
## Aboard a fleet's own ship nobody sells anything on the walls: its campaigns,
## its orders and its news. Criminals get paint, warnings and stolen posters.

const Picks := preload("res://src/art/ad_picks.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Grid := preload("res://src/stations/deck_grid.gd")
const T := 24.0
const HALF := {"wall": 35.0, "banner": 19.0, "tag": 43.0, "poster": 15.0, "tv": 31.0, "art": 31.0}
const SCREEN := "vx_int_screen"
const BIG := 1.5                 # a television where a wall screen was
const FACE := 5.0                # from a back wall's middle to just before its face
const FLOOR := -8000.0
const WALL := 36.0               # a back wall's height
const STOREY := 45.0             # station_deck.gd ROOF
const APART := 300.0             # between two big banners on the houses
const NEAR := 110.0              # and in a small station, between those that must go up
const RULE := {"concord": "concord", "rust": "clans", "vharr": "swarm"}
## What hangs on the walls, by the kind of place: [frame, what].
const HANG := {
	"station": [["art", "any"], ["poster", "paper"], ["tv", "news"], ["wall", "shop"], ["art", "any"], ["poster", "wanted"], ["art", "vote"], ["tag", "tag"]],
	"fleet": [["art", "vote"], ["tv", "news"], ["poster", "notice"], ["art", "vote"], ["wall", "notice"]],
	"den": [["tag", "tag"], ["art", "goods"], ["tag", "tag"], ["wall", "notice"], ["tag", "tag"], ["art", "vote"], ["tv", "news"], ["art", "any"]]}

var room
var picks: Array = []            # one for each floor: the way to a shop is on that floor
var kind := "station"
var rng := RandomNumberGenerator.new()
var turn := 0
var deeds: Array = []            # murals still to hang in a criminal base
var gone := 0                   # the dead who have their candles
var track: Array = []            # points along the tube

func _init(r):
	room = r

func build():
	var g = room.g
	if g == null or g.get("S") == null or g.S.is_empty() or g.get("authority") == null or g.get("news") == null:
		return
	var o := {}
	var fac := str(room.get("fac")) if room.get("fac") != null else ""
	if RULE.has(fac):
		kind = "fleet"
		o = {"rule": RULE[fac], "goods": false}
	elif room.den or room.get("lair") != null:
		kind = "den"
		o = {"rule": "syndicate"}
	rng.seed = 6100 + int(room.opts.get("wi", 0)) + hash(fac)
	turn = rng.randi() % 8
	for f in range(room.FLOORS.size()):
		o["shops"] = _shops(f)
		picks.append(Picks.new(g, int(rng.randi()), o))
		picks[f].sprayed = picks[0].sprayed
		if kind == "den" and f == 0:
			deeds = picks[0].after.murals.slice(0, 4)      # on whichever deck has a wall for them
		_screens(f)
		if room.is_quarter(f):
			continue                      # the Oruun don't advertise
		if room.FLOORS[f].has("grid"):
			_walls(f)
			_floors(f)
		else:
			_hall(f)
	if kind == "station" and room.get("trams") != null:
		_transit()

const LINE := 7.0 * T            # along the tube, from one lit board to the next

## Public transport: the cars are wrapped in adverts, a hologram turns over
## every stop, and boards light the way along the tube.
func _transit():
	for i in range(6):
		room.car_ads.append(picks[0].wrap("tram", Vector2(i * 1000.0, -9000.0)))
	for i in range(room.trams.size()):
		if room.trams[i].get("car") != null:
			room.trams[i].car.ads = room.car_ads[i % 6]
	for s in room.stops:
		var f: Vector2 = s.f
		if f.x < 0.0:
			f = -f
		var p: Vector2 = s.p + (f * 96.0 if room.get("loop") != null else Vector2.ZERO)      # clear of the doors
		var h: String = picks[0].hologram(84.0, 104.0)
		if h != "":
			room.props[0].append([h, p, 0.0, room.HALL_SLOT, 2.0, p.y, 1.0])
	if room.get("loop") == null:
		return
	var n := int(float(room.loop) / LINE)
	for i in range(n):
		var at_s := (i + 0.5) * float(room.loop) / n
		for side in [-1.0, 1.0]:
			var q: Array = room.along(at_s + side * 30.0, side * 78.0)
			var a: float = q[1]
			var f := Vector2.from_angle(a)
			if range(room.AREAS.size()).any(func(k): return absf(wrapf(at_s - room.stop_at(k), -room.loop * 0.5, room.loop * 0.5)) < 330.0):
				continue
			if room.props[0].any(func(pr): return (pr[1] as Vector2).distance_to(q[0]) < 62.0):
				continue
			if absf(f.x) < 0.5:           # a board would stand edge on
				if (i + int(side)) % 3 == 0:
					room.props[0].append([picks[0].hologram(120.0, 116.0), q[0], 0.0, room.HALL_SLOT, 0.0, (q[0] as Vector2).y, 1.0])
				continue
			if (q[0] as Vector2).y < (room.along(at_s, 0.0)[0] as Vector2).y:      # on the far side: one before the line would hide you riding by
				_board(q[0], atan(f.y / f.x), "goods")

## A lit hoarding that stands beside the line, whichever way that runs.
func _board(p: Vector2, turn_: float, what: String):
	var n := Vector2.from_angle(turn_).orthogonal() * -1.0
	var b: Dictionary = picks[0].art(p, what, Vector2(112, 72))
	if b.is_empty():
		return
	room.props[0].append(["vx_ad_board", p, turn_, room.HALL_SLOT, 0.0, p.y, 1.0])
	room.props[0].append([b.name, p + n * 10.0, turn_, room.HALL_SLOT, 15.0 + (72.0 - float(b.tall)) * 0.5, p.y + 0.4, 1.0])
	room.glow(p + n * 40.0, 120.0, Color(b.get("tone", Color(0.4, 0.85, 1.0)), 0.3))

func _shops(f: int) -> Array:
	var out: Array = []
	for z in range(Items.ZONES.size()):
		if room.zone_open(z) and room.zone_floor(z) == f:
			out.append({"zone": str(Items.ZONES[z].id), "name": str(room.shop_sign(z)[0]), "p": room.shop_front(z)})
	return out

func _put(f: int, frame: String, what: String, p: Vector2, z: float, order = null, k := 1.0):
	room.props[f].append([picks[f].frame(frame, p, what), p, 0.0, room.HALL_SLOT, z, p.y if order == null else order, k])

## A painted banner in the `space` (wide, high) above z: art/banners.gd.
func _art(f: int, what: String, p: Vector2, z: float, space: Vector2):
	var b: Dictionary = picks[f].art(p, what, space)
	if b.is_empty():
		return
	z += (space.y - float(b.tall)) * 0.5
	room.props[f].append([b.name, p, 0.0, room.HALL_SLOT, z + float(b.low), p.y, 1.0])
	if b.has("plate"):
		room.props[f].append([b.plate, p, 0.0, room.HALL_SLOT, z, p.y, 1.0])

func _screens(f: int):
	for i in range(room.props[f].size()):
		var pr: Array = room.props[f][i]
		if str(pr[0]) == SCREEN:
			room.props[f][i] = [picks[f].frame("tv", pr[1], "news"), pr[1], 0.0, pr[3], pr[4], pr[5], BIG]

## Next thing for a stretch of wall w wide, or [] when nothing fits.
func _pick(w: float) -> Array:
	var l: Array = HANG[kind]
	for i in range(l.size()):
		var q: Array = l[(turn + i) % l.size()]
		if HALF[q[0]] * 2.0 <= w:
			turn += i + 1
			return q
	return []

## What already stands or hangs along a wall whose foot is at y: [from x, to x].
func _taken(f: int, x0: float, x1: float, y: float) -> Array:
	var out: Array = []
	for pr in room.props[f]:
		var p: Vector2 = pr[1]
		if p.x > x0 - 60.0 and p.x < x1 + 60.0 and p.y > y - 14.0 and p.y < y + 34.0 and not (str(pr[0]).contains("wall") or str(pr[0]).contains("rail") or str(pr[0]).contains("deck_front")):
			out.append(Vector2(p.x - 34.0, p.x + 34.0))
	if room.get("loop") != null:          # along the tube the hall is open: no wall to hang on
		if track.is_empty():
			for i in range(int(float(room.loop) / 30.0)):
				track.append(room.along(i * 30.0, 0.0)[0])
		for q: Vector2 in track:
			if q.x > x0 - 60.0 and q.x < x1 + 60.0 and absf(q.y - y) < 150.0:
				out.append(Vector2(q.x - 45.0, q.x + 45.0))
	for l in room.lifts:
		if int(l.fl) == f and absf(l.p.y - y) < 130.0:
			out.append(Vector2(l.p.x - 60.0, l.p.x + 60.0))
	for z in range(Items.ZONES.size()):
		if room.zone_open(z) and room.zone_floor(z) == f:
			var r: Rect2 = room.shop_rect(z)
			if y > r.position.y - 40.0 and y < r.end.y + 20.0:
				out.append(Vector2(r.position.x - 6.0, r.end.x + 6.0))
	return out

func _along(f: int, x0: float, x1: float, y: float, z: float, gap: float):
	var used := _taken(f, x0, x1, y)
	var x := x0 + rng.randf() * gap * 0.5
	while x < x1 - 30.0:
		var hit := used.filter(func(u): return u.x < x + 30.0 and u.y > x)
		if not hit.is_empty():
			x = float(hit[0].y) + 1.0
			continue
		var free := x1 - x
		for u in used:
			if u.x > x:
				free = minf(free, u.x - x)
		var q := _pick(free)
		if q.is_empty():
			x += 30.0
			continue
		var h: float = HALF[q[0]]
		var n := 2 if q[0] == "poster" and free > h * 4.0 else 1
		for i in range(n):
			var p := Vector2(x + h * (i * 2 + 1), y)
			if q[0] == "tag":
				for w in picks[f].graf_wall(Vector2(h * 2.0, WALL - 1.0)).get("parts", []):
					room.props[f].append([w.name, p + w.off, 0.0, room.HALL_SLOT, z + w.lift, p.y + w.off.y * 0.1, 1.0])
				continue
			if q[0] == "art" and kind == "den" and not deeds.is_empty():      # who fell, small, where their sort drinks
				var b: Dictionary = picks[f].fit(deeds.pop_front(), p, Vector2(h * 2.0 - 3.0, WALL - 1.0))
				room.props[f].append([b.name, p, 0.0, room.HALL_SLOT, z, p.y, 1.0])
				continue
			if q[0] == "art":
				_art(f, q[1], p, z + 1.0, Vector2(h * 2.0 - 3.0, WALL - 3.0))
				continue
			_put(f, q[0], q[1], p, z + (1.0 if q[0] in ["tag", "wall"] else 2.0))
			if q[0] in ["tv", "wall"] and kind != "den":
				room.lamps[f].append(p + Vector2(0, 20))
		x += h * 2.0 * n + rng.randf_range(gap * 0.6, gap * 1.4)

## The back walls of a deck of any shape, and the fronts of the houses on it.
func _walls(f: int):
	var runs := {}
	for e in room.floor_edges(f):
		if int(e[2]) == Grid.N and float(e[4]) == INF:
			runs[Vector2i(e[0], e[1])] = float(e[3])
	for c: Vector2i in runs:
		if runs.has(c + Vector2i(-1, 0)):
			continue
		var n := 1
		while runs.has(c + Vector2i(n, 0)):
			n += 1
		if n >= 2:
			var a: Vector2 = room.at(f, c.x, c.y)
			_along(f, a.x + 4.0, a.x + n * T - 4.0, a.y + FACE - 4.5, float(runs[c]), 70.0 if kind != "den" else 90.0)
	if f != 0 or room.get("house_fronts") == null:
		return
	var big: Array = room.ads.fronts() if room.ads != null else []
	var hung: Array = room.ads.hung.map(func(b): return b.p) if room.ads != null else []
	var tall_ones: Array = big.filter(func(h): return h.up >= 2 and float(h.wide) >= 70.0)      # murals of your deeds first, near the lifts
	var lift: Vector2 = room.lifts[0].p if not room.lifts.is_empty() else Vector2.ZERO
	tall_ones.sort_custom(func(a, b): return lift.distance_squared_to(a.p) < lift.distance_squared_to(b.p))
	var new_up: Array = picks[0].after.posters.slice(0, 1)
	var murals: Array = picks[0].after.murals.slice(0, 3 - new_up.size()) + new_up
	tall_ones = tall_ones.filter(func(h): return not hung.has(h.p))
	var far: Array = tall_ones.filter(func(h): return hung.all(func(q): return (q as Vector2).distance_to(h.p) >= APART))
	for h in far + tall_ones.filter(func(h): return not far.has(h)):      # nearer to the others where there is no better place
		if murals.is_empty():
			break
		if hung.any(func(q): return (q as Vector2).distance_to(h.p) < (APART if far.has(h) else NEAR)):
			continue
		hung.append(h.p)
		var b: Dictionary = picks[0].fit(murals.pop_front(), h.p, Vector2(minf(float(h.wide) - 6.0, 140.0), minf(float(h.up) * STOREY - 14.0, 156.0)))
		room.props[0].append([b.name, h.p + Vector2(0, 4), 0.0, room.HALL_SLOT, room.WALK_Z + 5.0, h.p.y + 4.0, 1.0])
		room.lamps[0].append(h.p + Vector2(0, 26))
	for h in room.house_fronts:          # {p: its foot's middle, up: storeys, wide}
		if hung.any(func(q): return (q as Vector2).distance_to(h.p) < 60.0):
			continue
		if big.has(h) and not hung.any(func(q): return (q as Vector2).distance_to(h.p) < APART):
			hung.append(h.p)
			var tall := minf(float(h.up) * STOREY - 12.0, 150.0)
			_art(0, "vote" if hung.size() % 5 == 2 else ("shop" if hung.size() % 3 == 0 else "any"), h.p + Vector2(0, 4), room.WALK_Z + float(h.up) * STOREY - 5.0 - tall, Vector2(minf(float(h.wide) - 8.0, 150.0), tall))
			room.lamps[0].append(h.p + Vector2(0, 26))
		elif rng.randf() < 0.8:
			_along(0, h.p.x - float(h.wide) * 0.5 + 6.0, h.p.x + float(h.wide) * 0.5 - 6.0, h.p.y + 5.0, room.WALK_Z + 4.0, 90.0)

## News walls, and easels with bills on them where there is room to walk round.
func _floors(f: int):
	if kind == "den":
		return
	var gr = room.FLOORS[f].grid
	var spots_: Array = []
	var dead: Array = picks[f].after.dead.duplicate() if f == 0 else []
	for i in range(700):
		var x := 2 + rng.randi() % maxi(1, gr.w - 4)
		var y := 3 + rng.randi() % maxi(1, gr.h - 5)
		var p: Vector2 = room.at(f, x + 0.5, y + 0.5)
		if gr.at(x, y) != Grid.FLOOR or not _clear(f, p, Vector2(30, 24)):
			continue
		if spots_.any(func(q): return (q as Vector2).distance_to(p) < 13.0 * T):
			continue
		var news: bool = spots_.size() % 4 == 0 and _clear(f, p, Vector2(66, 34))
		spots_.append(p)
		if not news and not dead.is_empty():
			var who: String = dead.pop_front()
			room.props[f].append([picks[f].shrine(who), p, 0.0, room.HALL_SLOT, room.base_z(p), p.y, 1.0])
			room.solids.append(Rect2(p - Vector2(25, 10), Vector2(50, 20)))
		elif news:
			_stand(f, "news", "news", p, Vector2(112, 30))
		else:
			_stand(f, "easel", "notice" if kind == "fleet" else "paper", p, Vector2(34, 12))
		if spots_.size() >= clampi(gr.w * gr.h / 700, 2, 9):
			return

func _stand(f: int, frame: String, what: String, p: Vector2, solid: Vector2):
	_put(f, frame, what, p, room.base_z(p))
	room.solids.append(Rect2(p - solid * 0.5, solid))
	room.lamps[f].append(p + Vector2(0, 18))

## Level floor, that far either way, off the streets, tracks and shop doors.
func _clear(f: int, p: Vector2, half: Vector2) -> bool:
	var gr = room.FLOORS[f].grid
	var z: float = room.base_z(p)
	for y in [-half.y - 20.0, 0.0, half.y + 20.0]:
		for x in [-half.x - 20.0, 0.0, half.x + 20.0]:
			var q: Vector2 = p + Vector2(x, y)
			var c: Vector2 = room._tiles(q)
			if gr.at(floori(c.x), floori(c.y)) != Grid.FLOOR or absf(room.base_z(q) - z) > 1.0 or gr.place(floori(c.x), floori(c.y)) == "street":
				return false
	if room.blocked(p, half.x + 16.0):
		return false
	for z_ in range(Items.ZONES.size()):
		if room.zone_open(z_) and room.zone_floor(z_) == f:
			var d: Vector2 = room.shop_front(z_)
			if absf(d.x - p.x) < 130.0 + half.x and p.y > d.y - 110.0 and p.y < d.y + 190.0:
				return false
	for l in room.lifts:
		if int(l.fl) == f and (l.p as Vector2).distance_to(p) < 110.0 + half.x:
			return false
	for s in room.spots[f]:
		if (s.p as Vector2).distance_to(p) < half.x + 10.0:
			return false
	return true

## Gallows Rock's old halls: the wall under the gallery.
func _hall(f: int):
	var y: float = room.at(f, 0, room.DECK_D).y + 9.0
	var x := 1
	var w: int = room.floor_w(f) - 1
	while x < w:
		var x1 := x
		while x1 < w and not room._is_stair_col(f, x1):
			x1 += 1
		if x1 - x >= 2:
			_along(f, x * T + 6.0, x1 * T - 6.0, y, 0.0, 60.0)
		x = x1 + 1
	if kind == "den":
		_units(f)

## The shut shops of Gallows Rock: who fell on the back wall, and candles for
## the dead before it.
func _units(f: int):
	var dead: Array = picks[f].after.dead.slice(gone)
	for z in range(Items.ZONES.size()):
		if room.zone_open(z) or room.zone_floor(z) != f or room.big_store(z):
			continue
		var r: Rect2 = room.shop_rect(z)
		if not deeds.is_empty():
			var p := Vector2(r.get_center().x, r.position.y + 5.0)
			var b: Dictionary = picks[f].fit(deeds.pop_front(), p, Vector2(minf(r.size.x - 30.0, 96.0), 104.0))
			room.props[f].append([b.name, p, 0.0, room.HALL_SLOT, 3.0, p.y, 1.0])
			room.lamps[f].append(p + Vector2(0, 26))
		if not dead.is_empty():
			var q := Vector2(r.position.x + 46.0, r.end.y - 58.0)
			room.props[f].append([picks[f].shrine(dead.pop_front()), q, 0.0, room.HALL_SLOT, 0.0, q.y, 1.0])
			gone += 1
