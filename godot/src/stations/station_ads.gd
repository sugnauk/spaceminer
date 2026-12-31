extends RefCounted
## What only this station sells (keepsakes.gd), advertised, as room.ads: its
## board (art/banners.gd, KEEPS in art/voxel/pipeline/ad_signs.py) on the fronts
## of the houses you walk past, first the one nearest the lift you arrive by and
## the one nearest Habitat Works, and a brass strip at the foot of the thing
## itself in the shop.
##
## fronts() lists the house fronts with clear ground before them, for any other
## banner; append {pic, p (the wall's foot), up, wide, fl} to `hung` to have it
## drawn. station_deck.gd _house() notes the walls.

const Items := preload("res://src/stations/shop_items.gd")
const Keepsakes := preload("res://src/stations/keepsakes.gd")
const Banners := preload("res://src/art/banners.gd")
const Grid := preload("res://src/stations/deck_grid.gd")
const STOREY := 45.0             # station_deck.gd ROOF
const TALLEST := 165.0
const APART := 700.0             # world units between two of the same poster
const MOST := 2
const LOOK := "relief_keep_"      # and the name of its board
const GOLD := Color(1.0, 0.86, 0.66)

var room
var pic := ""                    # which of them is sold here
var hung: Array = []             # {pic, p, up, wide, fl}

func _init(r):
	room = r

func build():
	var key: String = room.items.keepsake()
	var z := Items.zone_index(Keepsakes.ZONE)
	if key == "" or not room.zone_open(z):
		return
	pic = key.trim_prefix(Keepsakes.PREFIX)
	if not Banners.board(LOOK + pic):
		return
	var walls := fronts()
	var full := walls.filter(func(w): return float(w.wide) >= 100.0)      # room for one at its full size
	var lift: Vector2 = room.lift_front(room.hangar_lift())
	var shop: Vector2 = room.shop_front(z)
	for to in [lift, shop]:
		_hang_near(to, full if not full.is_empty() else walls, APART * 0.6)
	# and round the rest of the station, a good walk apart
	walls.sort_custom(func(a, b): return int(full.has(a)) * 1e5 + a.up * 1000 + a.wide > int(full.has(b)) * 1e5 + b.up * 1000 + b.wide)
	for apart in [APART, APART * 0.4, APART * 0.15]:           # closer together where good walls are few (Ironwake)
		for w in walls:
			if hung.size() < MOST and not _close(w.p, apart):
				_hang(w)

## Every house front two storeys or more high that can be seen from open ground
## before it: {p: its foot's middle, up: storeys, wide}.
func fronts() -> Array:
	var out: Array = []
	for w in room.get("house_fronts") if room.get("house_fronts") != null else []:
		if int(w.up) < 2:
			continue
		var clear := true
		for x in [-0.4, 0.0, 0.4]:
			for y in [22.0, 60.0]:
				var q: Vector2 = w.p + Vector2(float(w.wide) * x, y)
				clear = clear and deck(q) and not room.blocked(q, 6.0)
		if clear:
			out.append(w)
	return out if out.size() > 1 else across(out)

## Where the houses stand in yards you can't walk into (Concord Prime): the
## fronts no other house hides, close enough to a deck to be read from it.
func across(out: Array) -> Array:
	for least in [3, 2]:                          # low houses only where the high ones are few
		if least == 3 or out.size() < MOST:
			_across(out, least)
	return out

func _across(out: Array, least: int):
	for w in room.get("house_fronts") if room.get("house_fronts") != null else []:
		if int(w.up) < least or out.has(w):
			continue
		var p: Vector2 = w.p
		var hid: bool = room.house_fronts.any(func(o): return o.p.y > p.y + 1.0 and absf(o.p.x - p.x) < (float(o.wide) + float(w.wide)) * 0.5 \
			and o.p.y - float(o.deep) - int(o.up) * STOREY * room.vox.view_tan < p.y)
		if not hid and [Vector2(0, 4), Vector2(0, 7), Vector2(-7, 2), Vector2(7, 2), Vector2(-5, 6), Vector2(5, 6)].any(func(d): return deck(p + d * float(room.T))):
			out.append(w)

func _hang_near(to: Vector2, walls: Array, apart: float):
	var best = null
	var least := INF
	for w in walls:
		var d := to.distance_to(w.p) - 380.0 * mini(int(w.up) - 2, 1)       # rather a big one a little further off
		if d < least and not _close(w.p, apart):
			least = d
			best = w
	if best != null:
		_hang(best)

func _close(p: Vector2, by: float) -> bool:
	return hung.any(func(b): return (b.p as Vector2).distance_to(p) < by)

func _hang(w: Dictionary):
	var tall := minf(int(w.up) * STOREY + 4.0, TALLEST)
	var wide := minf(minf(tall / Banners.height(LOOK + pic, 1.0), Banners.natural(LOOK + pic)), float(w.wide) - 6.0)
	hung.append({"pic": pic, "p": w.p, "up": clampf(int(w.up) * STOREY - 3.0 - Banners.height(LOOK + pic, wide), 4.0, STOREY), "wide": wide, "fl": 0})
	room.lamps[0].append(w.p + Vector2(0, 26))

## Is there a deck under q (not space, not under something tall)?
func deck(q: Vector2) -> bool:
	var gr = room.FLOORS[0].get("grid")
	if gr != null:
		var c := Vector2i(floori(q.x / room.T), floori((q.y - room.oy(0)) / room.T))
		if gr.at(c.x, c.y) == Grid.VOID or str(gr.place(c.x, c.y)) == "":
			return false
	return not room.hidden_at(q)

func draw(v):
	for b in hung:
		if int(b.fl) == room.fl and room.visible_at(b.p, float(b.wide), 140.0):
			Banners.hang(v, LOOK + b.pic, b.p, room.WALK_Z + float(b.up), b.wide, b.p.y + 0.5)
	if pic == "":
		return
	for d in room.displays:
		if int(d.fl) == room.fl and Keepsakes.special(d.item) and room.visible_at(d.p, 60.0, 30.0):
			v.put("vx_as_only", d.p + Vector2(0, 17), 0.0, 1.0, Banners.NONE, room.floor_z(d.p), d.p.y + 17.0)
