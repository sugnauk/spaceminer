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
const WallPaint := preload("res://src/art/wall_paint.gd")
const Banners := preload("res://src/art/banners.gd")
const DISHES := ["noodles", "burger", "coffee", "skewers", "ribs", "fizz", "brew", "hotpot", "star_cake", "gold_rum", "banner_ale", "lantern_crab"]
## Hulls with a banner of their own, by maker.
const HULLS := {"Optimus": ["dreadminer", "prospector", "worldbreaker"], "WarTech": ["kestrel", "warhammer", "culverin", "hound"], "Helix": ["nomad", "albatross", "sparrow"],
	"Atlas": ["packhorse", "leviathan", "teamster"], "Corvane": ["monarch", "palatine"], "Umbra": ["nightjar", "strix"], "Tidewright": ["trawler"], "Halcyon": ["aurelia", "mistral"]}
const HOUSE_GUN := {"kessler": "revolver", "atlas": "rampart", "rust": "cinderjaw", "vharr": "maw", "gilded": "sixkings", "umbra": "nightfall", "wartech": "lmg", "optimus": "piledriver", "helix": "prism", "corvane": "verdict"}
const VOTE_LIKE := {"colony": ["concord_4", "free_port_0"]}      # who borrows whose campaign
const CASINO := [["THE PERIHELION", "EMBER VERGE. NO CLOCKS.", ["maroon", "black", "orange", "yellow"]], ["FEELING LUCKY, PILOT?", "THE PERIHELION, EMBER VERGE", ["teal", "navy", "white", "yellow"]]]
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
var arts: Array = []             # boards of what is sold (art/voxel/pipeline/ad_signs.py)
var vote_arts: Array = []        # and of who wants your vote
var after := {"murals": [], "posters": [], "spoiled": {}, "dead": []}      # what your deeds put up here (aftermath.gd)
var _turn := {}
var sprayed := {}                # how often each piece of graffiti hangs here; the floors of a hall share it
var spare := ""                 # a piece the last house had no room for
var _shown := {}                # how often each hangs here
var _near: Array = []            # banners handed out: [name, where]
const LIGHTS := [Color("#3ddcff"), Color("#ff4fc4"), Color("#8f7bff"), Color("#3dffb8")]      # what holograms are made of
const Giants := preload("res://src/art/ad_giants.gd")
const SAME := 620.0              # the same one never hangs nearer than this to itself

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
	if bool(o.get("goods", true)):          # not aboard a fleet's own ship: its walls are its own
		if g.get("aftermath") != null:
			after = g.aftermath.here(si)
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
				foods.append({"t": "food", "key": k, "name": str(d.name), "zone": z, "line": Copy.FOODS.get(k, _one(Copy.FOOD_LINES[z])), "price": g.fmt(float(d.price)), "shop": _shop_name(z)})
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

	_painted()

## Who sells food of this kind here.
func _shop_name(z: String) -> String:
	for s in shops:
		if str(s.zone) == z:
			return str(s.name)
	return str(Copy.FOOD_SHOPS[z])

## The way an advert looks here: in neon in a city, in blocks anywhere else
## (banners.gd), or a painting for what your deeds put up.
func look(n: String) -> String:
	return Banners.look(n, items.city and not items.outpost)

## The banners for a place: its own makers' ships twice as often as the rest,
## the gun shop's house, and dishes that are on the menu here.
func _painted():
	var own: Array = []
	var rest: Array = []
	var here: Array = goods.filter(func(o): return o.t == "ship").map(func(o): return o.maker)
	for mk in HULLS:
		for k in HULLS[mk]:
			(own if here.has(mk) else rest).append("ship_" + str(k))
	var eat: Array = []
	for z in Items.STAPLE:
		if _shop_name(z) != str(Copy.FOOD_SHOPS[z]):
			continue                 # these boards name the chain, and a local shop has its place here
		for k in Items.menu(z, items.region()):
			if DISHES.has(k):
				eat.append("food_" + str(k))
	own.append("gun_" + str(HOUSE_GUN.get(items.house(), "revolver")))
	arts = _some((own + after.posters + eat + _some(rest, 6)).filter(func(n): return look(n) != ""), 99)

func _politics():
	for n in VOTE_LIKE.get(rule, range((Copy.CAMPAIGNS[rule] as Array).size()).map(func(i): return "%s_%d" % [rule, i])):
		var c: Dictionary = Copy.CAMPAIGNS[str(n).rsplit("_", true, 1)[0]][int(str(n).rsplit("_", true, 1)[1])]
		if str(g.people.rec(c.who).get("status", "active")) == "active" and look("vote_" + str(n)) != "":
			vote_arts.append("vote_" + str(n))
	vote_arts = vote_arts.map(func(n): return after.spoiled.get(n, n))
	for c in Copy.CAMPAIGNS[rule]:
		if str(g.people.rec(c.who).get("status", "active")) != "active":
			continue
		votes.append({"t": "vote", "who": c.who, "name": str(g.people.name_of(c.who)), "line": c.line, "foot": c.foot, "col": c.col})
	for n in Copy.NOTICES[rule]:
		notices.append({"t": "notice", "line": n[0], "foot": n[1], "col": n[2]})
	if rule != "swarm":          # the casino buys space wherever people read
		for n in CASINO:
			notices.append({"t": "notice", "line": n[0], "foot": n[1], "col": n[2], "short": "NO CLOCKS"})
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
			var pool := notices + bills if not notices.is_empty() else votes      # campaigns are painted: art()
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

## An advert for a stretch of wall `room` wide and high: {name (a model name),
## n (what it is), wide, tall, tone (its light), board (or a painting)}, or {}
## if none fits. Of the next few in turn it takes the one that fills the wall
## best. what: as frame(). stand: on its own legs, not on a wall.
func art(p: Vector2, what: String, room: Vector2, stand := false) -> Dictionary:
	var pool: Array = vote_arts if what == "vote" or arts.is_empty() else arts
	var l: Array = _apart(_next("art " + ("vote" if pool == vote_arts else ""), pool, pool.size()), p).filter(func(n): return _wide(look(n), room) > 0.0)
	if not what in ["vote", "goods"] and rng.randf() < (0.9 if what == "shop" else 0.3):
		var near: Array = shops.filter(func(s): return _wide(look("shop_" + str(s.zone)), room) > 0.0 and (s.p as Vector2).distance_to(p) > CLOSE and (s.p as Vector2).distance_to(p) < 2600.0)
		near = near.filter(func(s): return not _is_near("shop_" + str(s.zone), p))
		if not near.is_empty():
			near.sort_custom(func(a, b): return (a.p as Vector2).distance_squared_to(p) < (b.p as Vector2).distance_squared_to(p))
			l = ["shop_" + str(_next("shop art", near.slice(0, 6), 1)[0].zone)]
	var few: int = l.map(func(n): return int(_shown.get(n, 0))).min() if not l.is_empty() else 0
	l = l.filter(func(n): return int(_shown.get(n, 0)) == few)      # every one once before any twice
	var best := ""
	var most := 0.0
	for n in l.slice(0, 4):
		var w := _wide(look(n), room)
		var size := w * Banners.height(look(n), w)
		if size > most * 1.25:
			best = n
			most = size
	return fit(best, p, room, stand) if best != "" else {}

const LEAST := 0.78              # a board is never shown smaller than this: its blocks are the game's
const LEAST_DEED := 0.24         # but a mural or poster of your deeds (aftermath.gd) goes on small walls too, in finer blocks

## How wide this hangs in the room, 0 if it doesn't fit.
func _wide(n: String, room: Vector2) -> float:
	var one := Banners.height(n, 1.0)
	if one <= 0.0:
		return 0.0
	var w := minf(room.x, room.y / one)
	var full := Banners.natural(n)
	var deed: bool = ["mural_", "you_", "after_"].any(func(k): return n.begins_with(k))
	return minf(w, full) if w >= full * (LEAST_DEED if deed else LEAST) else 0.0

## The memorial of somebody who died (aftermath.gd), as a model name.
func shrine(who: String) -> String:
	return g.aftermath.shrine(who)

## This one as big as the room allows, as art() gives it.
func fit(n: String, p: Vector2, room: Vector2, stand := false) -> Dictionary:
	var how := look(n)
	var w := _wide(how, room)
	if w <= 0.0:
		return {}
	_near.append([n, p])
	_shown[n] = int(_shown.get(n, 0)) + 1
	return {"name": Adverts.art(how, w, stand), "wide": w, "tall": Banners.height(how, w), "n": n, "tone": Banners.tube(how)}

func _is_near(n: String, p: Vector2) -> bool:
	return _near.any(func(q): return q[0] == n and (q[1] as Vector2).distance_to(p) < SAME)

## Those of a list with no twin hanging near p, or all of it if each has one.
func _apart(l: Array, p: Vector2) -> Array:
	var far := l.filter(func(n): return not _is_near(n, p))
	return far if not far.is_empty() else l

## A live hologram of something sold here (adverts.gd show()), "" if nothing.
func hologram(size: float, up: float, ship := false) -> String:
	var l: Array = arts.filter(func(n): return Adverts.model_of(n) != "" and (not ship or str(n).begins_with("ship_")))
	if l.is_empty():
		return ""
	var n: String = _next("holo%s" % ship, _shuffled("holo%s" % ship, l), 1)[0]
	return Adverts.show(Adverts.model_of(n), size, up, _next("ink", LIGHTS, 1)[0])

## What a giant advert (ad_giants.gd) shows: g with a banner or a hologram.
func giant(o: Dictionary) -> Dictionary:
	var how: Dictionary = Giants.SHOWS[o.kind]
	var out := o.duplicate()
	if how.has("holo"):
		var l: Array = goods.filter(func(s): return s.t == "ship" and s.maker == _home())
		if l.is_empty():
			l = goods.filter(func(s): return s.t == "ship")
		var s: Dictionary = _next("giant", l, 1)[0]
		out.merge({"model": "vx_ship_" + str(s.key), "name": s.name, "line": s.line, "col": _next("giant ink", [LIGHTS[0], LIGHTS[1], LIGHTS[3]], 1)[0]})
		return out
	var room: Vector2 = how.room
	out["pics"] = []
	for i in range(int(how.get("of", 1))):
		if not _turn.has("giant!"):          # the city's own maker first
			var fit: Array = (arts + vote_arts).filter(func(n): return _suits(n, how))
			var own: Array = fit.filter(func(n): return HULLS.get(_home(), []).has(str(n).trim_prefix("ship_")))
			_turn["giant!"] = _some(own, own.size()) + _some(fit.filter(func(n): return not own.has(n)), fit.size())
			_turn["giant"] = -1
		var l: Array = _apart(_turn["giant!"], o.p)
		if l.is_empty():
			l = how.else
		var n: String = _next("giant", l, 1)[0]
		_near.append([n, o.p])
		out.pics.append(look(n))
	out.merge({"pic": out.pics[0], "wide": minf(room.x, room.y / Banners.height(out.pics[0], 1.0))})
	return out

func _home() -> String:
	return str(g.sites.capitals.maker(si))

func _suits(n: String, how: Dictionary) -> bool:
	if how.has("only"):
		return how.only.has(n)
	if n.begins_with(how.get("not", "-")) or (Banners.height(look(n), 1.0) > 1.3) != (how.room.y > how.room.x):
		return false
	var h := Banners.tube(look(n)).h
	var hue: Array = how.get("hue", [0.0, 1.0])
	return (h >= hue[0] and h <= hue[1]) or h - 1.0 >= hue[0]

func _shuffled(what: String, pool: Array) -> Array:
	if not _turn.has(what + "!"):
		_turn[what + "!"] = _some(pool, pool.size())
	return _turn[what + "!"]

## Graffiti in the wall's own blocks (art/wall_paint.gd) for a room of this many
## cells: the piece that fills it best, less so each time it has been used
## here; "" if none fits.
func graf_cells(room: Vector2) -> String:
	var who := str({"clans": "rust", "syndicate": "outlaw", "concord": "concord"}.get(rule, "any"))
	if rng.randf() < 0.6 and (rule != "syndicate" or items.city):
		who = "any"
	var best := ""
	var most := 0.0
	for n in graffs(who, room) + (graffs("any", room) if who != "any" else []):
		var c := WallPaint.size(n)
		var worth: float = c.x * c.y * rng.randf_range(0.8, 1.2) / (1.0 + int(sprayed.get(n, 0))) * (1.0 if str(n).begins_with(who) else 0.45)
		if worth > most:
			best = n
			most = worth
	if best != "":
		sprayed[best] = int(sprayed.get(best, 0)) + 1
	return best

## The same for a wall `room` (world units): {pic (WallPaint.wall() paints it),
## wide, tall}, {} if none fits.
func graf_wall(room: Vector2) -> Dictionary:
	var u: float = WallPaint.FINE * 1.5
	var pic := graf_cells(room / u - Vector2(WallPaint.RIM))
	if pic == "":
		return {}
	var c := Vector2(WallPaint.size(pic) + WallPaint.RIM) * u
	return {"pic": pic, "wide": c.x, "tall": c.y}

## The graffiti of one kind (any, concord, rust, outlaw) this place has for a
## room: a few in a row of those that fit, other ones in the system next door
## and on its station, so no two places near each other look alike.
func graffs(who: String, room := WallPaint.FRONT) -> Array:
	var all: Array = WallPaint.of(who, room)
	if all.is_empty():
		return all
	var n := all.size() if all.size() < 5 else maxi(3, ceili(all.size() * 0.4))
	var from := si * n + (0 if items.city else all.size() / 2)
	return range(n).map(func(i): return all[(from + i) % all.size()])

## Graffiti of the kind this place attracts, in voxels.
func tag(kind := "tag", who := "") -> String:
	if who == "":
		who = str({"clans": "rust", "syndicate": "outlaw", "concord": "concord"}.get(rule, "any"))
		if rng.randf() < 0.6 and rule != "syndicate":
			who = "any"
	var l: Array = []
	while Adverts.has("tag:%s:%d" % [who, l.size()]):
		l.append("tag:%s:%d" % [who, l.size()])
	return Adverts.slot(kind, _next(who, _shuffled(who, l), 1).map(func(q): return {"t": "tag", "pic": q}))
