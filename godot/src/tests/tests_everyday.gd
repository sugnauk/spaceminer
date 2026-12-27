extends RefCounted
## Vending machines, food stalls and seats you use yourself (src/onfoot/everyday.gd).

const Everyday := preload("res://src/onfoot/everyday.gd")

var t
var g
var st                           # tests_station.gd: walks into a station

func _init(tests):
	t = tests
	g = tests.g
	st = preload("res://src/tests/tests_station.gd").new(tests)

func suites() -> Array:
	return [test_rows, test_station, test_city]

func ok(c: bool, what: String):
	t.ok(c, what)

func _model(n: String) -> bool:
	return ResourceLoader.exists("res://assets/voxel/%s.png" % n)

func test_rows():
	for m in Everyday.STALLS:
		ok(_model(m), "%s is a stall that stands somewhere" % m)
		for k in Everyday.STALLS[m]:
			ok(g.personal.FOODS.has(k) and float(g.personal.FOODS[k].price) > 0.0, "%s sells a dish there is" % m)
	for k in Everyday.DRINKS + Everyday.CUPS:
		ok(g.personal.is_drink(k), "%s is a drink" % k)
	for m in Everyday.SEATS.keys() + Everyday.VENDING:
		ok(_model(m), "%s has its model" % m)
	for k in ["can", "cup", "snack"]:
		for at in ["", "_low", "_lap"]:
			ok(_model("vx_act_%s%s" % [k, at]), "%s%s can be held" % [k, at])
	ok(_model("vx_act_body_heal_sit"), "you can drink sitting down")

## Buy at one of each kind and try a seat.
func _use(room, where: String, spots: Array, kinds: Array):
	var e = room.everyday
	e._look()
	for kind in kinds:
		var l: Array = e.things.filter(func(a): return a.what == kind)
		ok(not l.is_empty(), "%s has a %s" % [where, kind])
		if l.is_empty():
			continue
		var open: Array = l.filter(func(a): return not room.blocked(a.at, 5.0))
		ok(open.size() * 2 >= l.size(), "%s: you can stand at most of them (%s, %d of %d)" % [where, kind, open.size(), l.size()])
		room.player.p = open[0].at
		var a: Dictionary = e.near()
		ok(not a.is_empty() and a.what == kind, "%s: the %s is in reach" % [where, kind])
		var drink: bool = g.personal.is_drink(a.dish)
		g.needs.put("thirst" if drink else "hunger", 10.0)
		g.S.credits = 0.0
		ok(not e.use(a) and e.have == "", "%s: nothing without the money" % where)
		g.S.credits = 1000.0
		ok(e.use(a) and is_equal_approx(float(g.S.credits), 1000.0 - float(e.dish(a).price)), "%s: it costs what it says" % where)
		ok(g.needs.value("thirst" if drink else "hunger") > 25.0, "%s: and does you good" % where)
		ok(not e.use(a) and e.near().is_empty(), "%s: one at a time" % where)
		e.step(Everyday.DROP_T + Everyday.BEAT - 0.2 if kind == "vend" else Everyday.BEAT - 0.2)
		ok(e.pose("idle").begins_with("act:heal:idle:"), "%s: you lift it to your mouth" % where)
		ok(kind != "vend" or room.moves.sold.has(a.p), "%s: the machine lets it go" % where)
		room.player.p = a.at + Vector2(200, 0)
		e.step(Everyday.HAVE)
		ok(e.have == "" and e.pose("idle") == "" and room.moves.sold.is_empty(), "%s: then it is gone" % where)
	var seats: Array = e.benches + spots.filter(func(s): return s.kind == "sit" and s.taken == null)
	ok(not seats.is_empty(), "%s has a free seat" % where)
	var from: Vector2 = seats[0].p + Vector2(0, 18)
	room.player.p = from
	var s: Dictionary = e.near_seat(spots, [])
	ok(not s.is_empty(), "%s: it is in reach" % where)
	e.sit(s)
	ok(e.sat() and e.pose("idle") == "sit" and e.hold(Vector2.ZERO), "%s: you sit" % where)
	ok(s.get("spot") == null or s.spot.kind != "sit", "%s: and nobody takes your place" % where)
	ok(not e.hold(Vector2.RIGHT) and room.player.p == from, "%s: moving gets you up" % where)
	ok(s.get("spot") == null or s.spot.kind == "sit" and s.spot.taken == null, "%s: the seat is free again" % where)

func test_station():
	var room = st._enter("ember")
	_use(room, "ember", room.spots[0], ["vend", "stall"])

func test_city():
	if g.scenes.in_mode():
		g.scenes.exit({})
	ok(g.sites.enter("city_terra", 0, {}), "landed at a city")
	_use(g.sites.scene(), "city_terra", [], ["vend", "stall"])
	g.scenes.exit({})
