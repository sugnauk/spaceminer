extends RefCounted
## Wear and mess in the capital cities (planets/city_wear.gd): that it follows
## how well off a street is, keeps out of the way and off other people's walls.

const Wear := preload("res://src/planets/city_wear.gd")
const CityForm := preload("res://src/planets/city_form.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const T := 24.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func ok(c: bool, m: String):
	t.ok(c, m)

func suites() -> Array:
	return [test_city_wear]

func test_city_wear():
	var site := {"kind": "city", "seed": 77, "ptype": "temperate", "key": "city_terra"}
	var m: Dictionary = CityForm.generate(site)
	var mine: Array = m.props.filter(func(pr): return str(pr[0]).begins_with("vx_we_"))
	var n := {}
	var wrong: Array = []
	var lost: Array = []
	for pr in mine:
		var nm: String = str(pr[0]).trim_prefix("vx_we_")
		n[nm] = int(n.get(nm, 0)) + 1
		var tile := Gen.tile_of(pr[1])
		var w: float = Wear.wealth(m, tile)
		if (nm.begins_with("lit_poor") or nm in ["skip", "scrap", "drum"]) and w >= Wear.POOR or (nm.begins_with("lit_rich") or nm == "bar") and w < Wear.RICH:
			wrong.append([nm, w])
		if not FileAccess.file_exists("res://assets/voxel/%s.json" % pr[0]):
			lost.append(pr[0])
	print("    wear: %d of %d props, %d strays, %d sweepers, %s" % [mine.size(), m.props.size(), m.strays.size(), m.sweepers.size(), n])
	ok(lost.is_empty(), "every piece has its model %s" % str(lost))
	ok(wrong.is_empty(), "poor streets are littered, rich ones kept %s" % str(wrong))
	for want in ["leak", "vent", "spout", "drip", "wash_a", "bags", "skip", "drum", "wok", "bar", "bin", "lit_poor", "lit_mid", "lit_rich", "lit_dock"]:
		ok(n.has(want), "a city has its %s" % want)
	ok(not m.sweepers.is_empty() and m.strays.any(func(s): return s[0] == "rat") and m.strays.any(func(s): return s[0] == "dog"), "sweepers uptown, strays downtown")
	var keep: Array = Wear.keep_clear(m)
	var blocking := mine.filter(func(pr): return pr[5] != Vector2.ZERO and not str(pr[0]) in ["vx_we_leak", "vx_we_vent"] and (m.block[Gen.idx(Gen.tile_of(pr[1]).x, Gen.tile_of(pr[1]).y)] != 0 or keep.any(func(r): return (r as Rect2).has_point(pr[1]))))
	ok(blocking.is_empty(), "nothing stands before a counter, on a stair or on a pad (%d)" % blocking.size())
	var over := 0                    # nothing hangs over an advert or a mural
	for pr in mine:
		if str(pr[0]) in ["vx_we_spout", "vx_we_rail_a", "vx_we_rail_b"]:
			over += m.ads.filter(func(a): return a.kind in ["art", "tag", "poster"] and absf(a.p.y - pr[1].y) < 12.0 and absf(a.p.x - pr[1].x) < 9.0 + (a.room.x * 0.5 if a.has("room") else 15.0)).size()
	ok(over == 0, "and nothing on a wall that is taken (%d)" % over)
	var seen := Gen.reach(m, Gen.tile_of(m.spawn))
	var shut: Array = m.stops.values().filter(func(p): return seen[Gen.idx(Gen.tile_of(p).x, Gen.tile_of(p).y)] == 0)
	ok(shut.is_empty(), "you still get everywhere")
	ok(str(CityForm.generate(site).props) == str(m.props), "and it is the same each time you come")
