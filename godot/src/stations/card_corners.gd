extends RefCounted
## The games tables of a station beside the one in its court (deck_courts.gd):
## one by the bar, one by another place to eat, or on a square, each with its few
## people (broadside/group.gd). None among the Vharr.

const Group := preload("res://src/broadside/group.gd")
const People := preload("res://src/broadside/people.gd")
const MOST := 2
const APART := 20.0              # tiles from one to the next
const FAR := 14                  # and from the place it belongs to
const BY := ["bar", "cafe", "grill", "noodles", "food2"]

var groups: Array = []

func _init(room, court):
	if court.group == null:
		return
	groups.append(court.group)
	var free: Array = People.LIST.keys().filter(func(k): return not k in court.group.who and k != "mother" and not (room.cup != null and room.g.broadside.cup.cur().field.has(k)))
	var r := RandomNumberGenerator.new()
	r.seed = hash([court.group.who, court.day()])
	for i in range(free.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var x = free[i]
		free[i] = free[j]
		free[j] = x
	var spots: Array = []
	for k in BY:
		if room.plan.shops.has(k):
			spots.append(room.shop_centre(room.Items.zone_index(k)) / room.T + Vector2(0, 7.5))
	for s in room.plan.squares:
		spots.append(Vector2(s[0] + s[2] * 0.5, s[1] + s[3] * 0.5))
	for c in spots:
		if groups.size() > MOST or free.size() < 2:
			return
		if groups.any(func(q): return room._tiles(q.at).distance_to(c) < APART):
			continue
		var p := _ground(room, c)
		if p != Vector2.INF:
			groups.append(Group.new(room, p, free.pop_back(), free.pop_back()))

## The nearest clear ground to c, off the street.
func _ground(room, c: Vector2) -> Vector2:
	var best := Vector2.INF
	var cost := INF
	for y in range(-FAR, FAR + 1):
		for x in range(-FAR, FAR + 1):
			var q := (c + Vector2(x, y)).floor() + Vector2(0.5, 0.5)
			var d := Vector2(x, y).length()
			if d >= cost or not _open(room, q):
				continue
			var p: Vector2 = room.at(0, q.x, q.y)
			if Group.fits(room, p):
				cost = d
				best = p
	return best

## Plain deck all round, and behind it, where the ships fly and the cards hang: not
## over a shop, its sign or a street, nor behind the sign of a shop in front.
func _open(room, q: Vector2) -> bool:
	for y in range(-5, 3):
		for x in range(-3, 4):
			if not room.DISTRICTS.has(room.ch(floori(q.x) + x, floori(q.y) + y)):
				return false
	var clear := Rect2(q - Vector2(3.0, 5.0), Vector2(6.0, 11.0))
	for id in room.plan.shops:
		if Rect2(Vector2(room.plan.shops[id][0], room.plan.shops[id][1]), Vector2(room.shop_size(room.Items.zone_index(id)))).intersects(clear):
			return false
	return [Vector2(0, -48), Vector2(-40, -48), Vector2(40, -48), Vector2(0, -90)].all(func(o): return not room.blocked(room.at(0, q.x, q.y) + o, 8.0))

func draw(v):
	for q in groups:
		q.draw(v)

func near(p: Vector2):
	for q in groups:
		var x = q.near(p)
		if x != null:
			return x
	return null
