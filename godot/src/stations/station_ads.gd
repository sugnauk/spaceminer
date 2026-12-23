extends RefCounted
## The boards that advertise what only this station sells (keepsakes.gd), as
## room.ads: a big lit one near the lift you arrive by and one by Habitat Works,
## each with the real special turning on its ledge, and a low ONLY SOLD HERE
## board at the foot of the special in the shop. Models: station_ads.py (vx_ad_*).
##
## place() finds a board clear floor near a point: it never stands in a way
## through, before a shop's door or its name in the floor, nor hides a shop, a
## lift or another board. Anything else that wants to advertise in a station hall
## can use it: boards.append() a row {nm, p, fl, item} and draw() does the rest.

const Items := preload("res://src/stations/shop_items.gd")
const Keepsakes := preload("res://src/stations/keepsakes.gd")
const Grid := preload("res://src/stations/deck_grid.gd")
const V := 1.5
const HALF := 74.0               # half a board's width, world units
const DEEP := 12.0               # half the floor it takes
const HIGH := 75.0               # how far north of its foot it hides, on the ground
const LEDGE_X := -49.0           # where the special stands, from the board's middle
const LEDGE_Z := 5.0
const FAR := 26                  # tiles from the point at most
const TRACK := 48.0             # kept clear either side of a tram line
const GOLD := Color(1.0, 0.75, 0.3)

var room
var gates: Array = []
var shops: Array = []            # [floor, its ground and a step round it]
var boards: Array = []           # {nm, p, fl, item (a model that stands on it, or "")}

func _init(r):
	room = r

func build():
	var key: String = room.items.keepsake()
	var z := Items.zone_index(Keepsakes.ZONE)
	if key == "" or not room.zone_open(z):
		return
	var sys := key.trim_prefix(Keepsakes.PREFIX)
	if room.has_method("dock_point"):         # the arches over the ways to the ships
		for i in range(room.plan.docks.size()):
			var d: Vector2 = room.dock_point(i, 3.0)
			gates.append(room.at(0, d.x, d.y))
	for i in range(Items.ZONES.size()):
		if room.zone_open(i):
			shops.append([room.zone_floor(i), (room.shop_rect(i) as Rect2).grow(26.0)])
	var lift: Vector2 = room.lift_front(room.hangar_lift())
	var p := place(room.shop_front(z), room.zone_floor(z))
	if p != Vector2.INF:
		add("vx_ad_" + sys, p, room.zone_floor(z), Keepsakes.MODEL + sys)
	# by the lift, or where a tram stops if a narrow dock has no room for it
	var spots: Array = [lift]
	if room.get("stops") != null:
		var far: Array = room.stops.map(func(s): return s.p)
		far.sort_custom(func(a, b): return a.distance_to(lift) < b.distance_to(lift))
		spots += far
	for to in spots:
		p = place(to, int(room.hangar_lift().fl))
		if p != Vector2.INF:
			add("vx_ad_" + sys, p, int(room.hangar_lift().fl), Keepsakes.MODEL + sys)
			break

func add(nm: String, p: Vector2, f: int, item := ""):
	boards.append({"nm": nm, "p": p, "fl": f, "item": item})
	room.solids.append(Rect2(p - Vector2(HALF, DEEP), Vector2(HALF, DEEP) * 2.0))

## The nearest place to `to` on floor f where a board can stand, or INF.
func place(to: Vector2, f: int) -> Vector2:
	var steps: Array = []
	for dy in range(-FAR, FAR + 1):
		for dx in range(-FAR, FAR + 1):
			var n := dx * dx + dy * dy                       # every tile near by, every other one further off
			if n < 36 or (n < FAR * FAR and dx % 2 == 0 and dy % 2 == 0):
				steps.append(Vector2(dx, dy))
	steps.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
	for d in steps:
		if fits(to + d * float(room.T), f):
			return to + d * float(room.T)
	return Vector2.INF

func fits(p: Vector2, f: int) -> bool:
	# the cheap checks first: most spots fall at once
	for x in [0.0, -HALF, HALF]:
		var q := p + Vector2(x, 0)
		if room.blocked(q, 8.0) or not deck(q, f):
			return false
	var foot := Rect2(p - Vector2(HALF, DEEP), Vector2(HALF, DEEP) * 2.0)
	var shade := Rect2(p.x - HALF, p.y - HIGH, HALF * 2.0, HIGH + DEEP)      # what it stands on and hides
	for b in boards:
		if int(b.fl) == f and (b.p as Vector2).distance_to(p) < HALF * 3.0:
			return false
	for l in room.lifts:
		if int(l.fl) == f and shade.grow(30.0).has_point(room.lift_front(l)):
			return false
	for s in shops:
		if s[0] == f and shade.intersects(s[1]):
			return false
	for d in gates:
		if absf(d.x - p.x) < HALF + 40.0 and absf(d.y - p.y) < 280.0:
			return false
	if f == 0 and room.get("trams") != null:            # off the tracks, and no platform behind it
		for x in [-HALF, -HALF * 0.5, 0.0, HALF * 0.5, HALF]:
			for y in [shade.position.y, p.y - HIGH * 0.5]:
				if room._on_platform(Vector2(p.x + x, y)):
					return false
			for y in [foot.position.y, foot.end.y]:
				var q := Vector2(p.x + x, y)
				if room._on_platform(q):
					return false
				for tr in room.trams:
					for i in range(tr.pts.size() - 1):
						if Geometry2D.get_closest_point_to_segment(q, tr.pts[i], tr.pts[i + 1]).distance_to(q) < TRACK:
							return false
	for d in room.displays:
		if int(d.fl) == f and shade.has_point(d.p):
			return false
	# level, clear floor under it and a walk's width before it and at its ends
	var z0: float = room.floor_z(p)
	for y in [foot.position.y, p.y, foot.end.y, foot.end.y + 28.0]:
		var x := foot.position.x - 20.0
		while x <= foot.end.x + 20.0:
			var q := Vector2(x, y)
			if not deck(q, f) or room.blocked(q, 8.0) or absf(room.floor_z(q) - z0) > 0.5:
				return false
			x += 14.0
	return true

## Is there a deck under q (not space, not under something tall)?
func deck(q: Vector2, f: int) -> bool:
	var gr = room.FLOORS[f].get("grid")
	if gr != null:
		var c := Vector2i(floori(q.x / room.T), floori((q.y - room.oy(f)) / room.T))
		if gr.at(c.x, c.y) == Grid.VOID or str(gr.place(c.x, c.y)) == "":
			return false
	return not room.hidden_at(q)

func draw(v, t: float):
	for b in boards:
		if int(b.fl) != room.fl or not room.visible_at(b.p, HALF + 20.0, 30.0):
			continue
		var p: Vector2 = b.p
		var z: float = room.floor_z(p)
		v.put(b.nm, p, 0.0, 1.0, Color(0, 0, 0, 1), z, p.y)
		if str(b.item) != "":
			var q := p + Vector2(LEDGE_X, DEEP + 2.0)
			var ang := sin(t * 0.5) * 0.5
			v.put(b.item, q, ang, 1.0, Color(0, 0, 0, 1), z + LEDGE_Z * V, q.y + 0.2)
			Keepsakes.put_part(v, b.item, q, ang, 1.0, Color(0, 0, 0, 1), z + LEDGE_Z * V, q.y + 0.2, t)
		if p.distance_to(room.player.p) < 260.0:
			v.add_light(p + Vector2(0, 30.0), z + 30.0, 130.0, GOLD, 0.7 + 0.15 * sin(t * 2.0))
