extends RefCounted
## What gets advertised in a place, for the frames of adverts.gd. Everything
## comes from the game as it is now: the ships and guns sold here at today's
## price, this region's dishes, the real shops with the way to them, whoever
## rules (campaigns and notices), and the named outlaws who haunt these parts.
## One is made each time a place is built (city_adverts.gd, hall_adverts.gd),
## so a place shows a couple of dozen different sheets, not hundreds.

const Copy := preload("res://src/art/ad_copy.gd")
const Adverts := preload("res://src/art/adverts.gd")
const Items := preload("res://src/stations/shop_items.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")
const ShopSigns := preload("res://src/stations/shop_signs.gd")
const METRE := 16.0              # world units
const CLOSE := 170.0             # a shop this near needs no advert
const RULERS := {"none": "free_port", "independent": "free_port"}

var g
var rng := RandomNumberGenerator.new()
var items
var si := 0
var rule := "free_port"          # a Copy.CAMPAIGNS key
var goods: Array = []            # ships, dishes and guns, mixed
var votes: Array = []
var notices: Array = []
var bills: Array = []            # wanted
var shops: Array = []            # {zone, name, p}
var _turn := {}

## o: city, outpost, den: what kind of place; fac: the fleet whose ship it is;
## shops: [{zone, name, p}], those you can walk to from here.
func _init(game, sd: int, o := {}):
	g = game
	rng.seed = sd
	si = g.db.system_of(int(g.S.current))
	items = Items.new(g)
	items.city = bool(o.get("city", false))
	items.outpost = bool(o.get("outpost", false))
	shops = o.get("shops", [])
	rule = str(o.get("rule", "")) if str(o.get("rule", "")) != "" else str(g.authority.key_of(si))
	if not Copy.CAMPAIGNS.has(rule):
		rule = str(RULERS.get(rule, "free_port"))
	if bool(o.get("goods", true)):
		_goods()
	_politics()

func _goods():
	var ships: Array = []
	var here: Array = []
	if items.city:
		var mk: String = g.sites.capitals.maker(si)
		here = range(g.db.data.HULLS.size()).filter(func(i): return g.sites.capitals.maker_builds(mk, i) and int(g.db.hull(i).get("price", 0)) > 0 and not g.laurels.earned_only(i))
	else:
		here = (g.purchases.station_hulls(int(g.S.current)) as Array).duplicate()
	for i in _some(here, 6):
		var h: Dictionary = g.db.hull(int(i))
		var mk := str(h.get("brand", "Optimus")).get_slice(" ", 0)
		if not Copy.MAKERS.has(mk) or not Adverts.has("ship:" + str(h.key)):
			continue
		var cut: float = g.sites.capitals.hull_discount(int(i)) if items.city else 0.0
		ships.append({"t": "ship", "key": str(h.key), "name": str(h.name), "maker": mk, "line": Copy.SHIPS.get(str(h.key), _one(Copy.MAKER_LINES[mk])),
			"price": g.fmt(float(g.purchases.buy_cost(int(i))) * (1.0 - cut)), "where": "SHIP SHOWROOM" if items.city else "SHIP SALES"})
	var foods: Array = []
	for z in Items.STAPLE:
		for k in Items.menu(z, items.region()):
			if Adverts.has("food:" + str(k)):
				var d: Dictionary = items.info({"kind": "food", "key": k})
				foods.append({"t": "food", "key": k, "name": str(d.name), "zone": z, "line": Copy.FOODS.get(k, _one(Copy.FOOD_LINES[z])), "price": g.fmt(float(d.price))})
	var guns: Array = []
	var house: String = items.house()
	for k in _some(items.GunData.guns_of(house), 4):
		if Adverts.has("gun:" + str(k)):
			var w: Dictionary = g.personal.WEAPONS[k]
			guns.append({"t": "gun", "key": k, "name": str(w.name), "maker": str(items.GunData.HOUSES[house].name), "house": house, "line": _one(Copy.HOUSE_LINES.get(house, ["COME AND HOLD ONE"])),
				"price": g.fmt(float(items.info({"kind": "gun", "key": k}).price))})
	foods = _some(foods, 6)
	while not (ships.is_empty() and foods.is_empty() and guns.is_empty()):
		for l: Array in [ships, foods, guns]:
			if not l.is_empty():
				goods.append(l.pop_back())

func _politics():
	for c in Copy.CAMPAIGNS[rule]:
		if str(g.people.rec(c.who).get("status", "active")) != "active":
			continue
		votes.append({"t": "vote", "who": c.who, "name": str(g.people.name_of(c.who)), "line": c.line, "foot": c.foot, "col": c.col})
	for n in Copy.NOTICES[rule]:
		notices.append({"t": "notice", "line": n[0], "foot": n[1], "col": n[2]})
	if rule == "swarm" or rule == "syndicate":
		return
	for k in g.bosses.here(si):
		var b: Dictionary = Bosses.TABLE[k]
		if g.bosses.wins(k) == 0 and Adverts.has("bill:" + str(b.set)):
			bills.append({"t": "wanted", "pic": "bill:" + str(b.set), "name": str(b.name).get_slice("\"", 0).strip_edges() if str(b.name).count("\"") == 0 else str(b.name).replace("\"", ""), "pay": g.fmt(4000.0 * int(b.tier))})

# --------------------------------------------------------------- handing out

func _one(l: Array):
	return l[rng.randi() % l.size()]

func _some(l: Array, n: int) -> Array:
	var a := l.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a.slice(0, n)

## The next n of a list, round and round, so no two neighbours match.
func _next(what: String, l: Array, n: int) -> Array:
	var out: Array = []
	for i in range(mini(n, l.size())):
		_turn[what] = int(_turn.get(what, rng.randi() % l.size())) + 1
		out.append(l[int(_turn[what]) % l.size()])
	return out

## A shop near enough to walk to from p, with the way there; {} if none.
func shop_near(p: Vector2, most := 2600.0) -> Dictionary:
	var l: Array = shops.filter(func(s): return Copy.SHOPS.has(s.zone) and (s.p as Vector2).distance_to(p) > CLOSE and (s.p as Vector2).distance_to(p) < most)
	if l.is_empty():
		return {}
	l.sort_custom(func(a, b): return (a.p as Vector2).distance_squared_to(p) < (b.p as Vector2).distance_squared_to(p))
	var s: Dictionary = _next("shop", l.slice(0, 7), 1)[0]
	return shop_ad(s, p)

func shop_ad(s: Dictionary, p: Vector2) -> Dictionary:
	var d: Vector2 = s.p - p
	return {"t": "shop", "zone": s.zone, "name": str(s.name), "pic": "shop:" + ShopSigns.slug(str(s.name)), "line": _one(Copy.SHOPS[s.zone][1]), "dir": d.normalized().round() if d.length() > 1.0 else Vector2.ZERO,
		"far": str(s.get("far", "%d M" % (roundi(d.length() / METRE / 5.0) * 5)))}

## The model name for a frame at p. what: "goods", "shop", "vote", "notice",
## "wanted", "paper" (whatever gets pasted on a wall), "any" (paid adverts).
func frame(kind: String, p: Vector2, what := "any") -> String:
	var l: Array = []
	match what:
		"news": return Adverts.slot(kind, [], rng.randf() * 20.0)
		"tag": return tag(kind)
		"shop": l = [shop_near(p)]
		"vote": l = _next("vote", votes, 1)
		"notice": l = _next("notice", notices, 1)
		"wanted": l = _next("wanted", bills, 1)
		"paper":
			var pool := votes + votes + notices + bills
			l = _next("paper", _shuffled("paper", pool), 1)
		_:
			l = _next("goods", goods, 2)
			var s := shop_near(p)
			if not s.is_empty() and (kind in ["pillar", "wall"] or rng.randf() < 0.5):
				l.insert(rng.randi() % (l.size() + 1), s)
			elif not votes.is_empty() and rng.randf() < 0.35:
				l.append(_next("vote", votes, 1)[0])
	l = l.filter(func(s): return not (s as Dictionary).is_empty())
	if l.is_empty():
		l = _next("notice", notices, 1)
	return Adverts.slot(kind, l, float(rng.randi() % 5) * 2.0)

func _shuffled(what: String, pool: Array) -> Array:
	if not _turn.has(what + "!"):
		_turn[what + "!"] = _some(pool, pool.size())
	return _turn[what + "!"]

## Graffiti of the kind this place attracts.
func tag(kind := "tag", who := "") -> String:
	if who == "":
		who = str({"clans": "rust", "syndicate": "outlaw", "concord": "concord"}.get(rule, "any"))
		if rng.randf() < 0.6 and rule != "syndicate":
			who = "any"
	var l: Array = []
	while Adverts.has("tag:%s:%d" % [who, l.size()]):
		l.append("tag:%s:%d" % [who, l.size()])
	return Adverts.slot(kind, _next(who, _shuffled(who, l), 1).map(func(q): return {"t": "tag", "pic": q}))
