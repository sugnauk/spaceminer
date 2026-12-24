extends RefCounted
## The houses a capital is filled with (models: art/voxel/pipeline/city_houses.py):
## which designs there are for each look, how they are dealt out so that no two
## alike stand near each other and a feature building (rare, low_rare) stands
## alone among ordinary housing (tall, low), and the colours a city paints them in.
##
##   var deal := Houses.deal("neon", seed)
##   var h := deal.next(tile, rows, low)      # [model, livery slot]
##   Houses.paint(vox, "neon", seed)          # the layer that draws them, once
##
## A design's own colours are in its model; "orange" and "orange2" on it are
## paint, one of the city's PAINTS picked per house. A new design needs a name
## in DESIGNS here and a function there. A look without a row still uses the
## older blocks (vx_cb_*).

const DESIGNS := {
	"neon": {
		"tall": ["tenement", "steps", "home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "home9", "home10", "home11", "home12"],
		"low": ["gables", "garage", "home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8"],
		"rare": ["gate", "pods", "glass", "bath", "data", "court", "stack", "dome", "drums"],
		"low_rare": ["saw", "terrace", "vaults", "shrine", "laundry", "cistern", "bowl", "ramp", "nursery", "arcade"]},
	"hive": {  # a brood city: grown, not built (city_hive.py)
		"tall": ["home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "home9", "home10", "home11", "home12", "tenement", "steps"],
		"low": ["home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "gables", "garage"],
		"rare": ["spires", "comb", "ribs", "clutch", "shell", "kiln", "beetle", "horns", "shelves", "sponge"],
		"low_rare": ["blisters", "comb", "tents", "racks", "baths", "burrow", "maw", "barnacles"]},
	"rust": {  # a furnace city (city_rust.py)
		"tall": ["home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "home9", "home10", "home11", "home12", "tenement", "steps"],
		"low": ["home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "gables", "garage"],
		"rare": ["furnace", "coolers", "headframe", "foundry", "skips", "gasholder", "row", "boilers", "crane", "hull", "clock"],
		"low_rare": ["smithy", "wagons", "hoppers", "anvil", "canteen", "slag", "pipes", "coal", "bunks", "market"]},
	"ice": {  # an ice city (city_ice.py)
		"tall": ["home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "home9", "home10", "home11", "home12", "tenement", "steps"],
		"low": ["home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "gables"],
		"rare": ["lodge", "stilts", "dish", "sphere", "iceblock", "windmills", "palmhouse", "grand", "light", "dug"],
		"low_rare": ["igloos", "cabins", "sauna", "drift", "depot", "kennels", "domes", "hothouse", "garage", "school"]},
	"sand": {  # a walled desert city (city_sand.py)
		"tall": ["home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "home9", "home10", "home11", "home12", "tenement", "steps"],
		"low": ["home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "gables", "garage"],
		"rare": ["windtower", "mudtowers", "mound", "hull", "terraces", "domes", "sunflower", "cliff", "waterjars", "dyers"],
		"low_rare": ["beehives", "souk", "tannery", "tents", "garden", "buggies", "bakery", "bones", "sundial", "stepwell"]},
	"glass": {  # a crystal city (city_glass.py)
		"tall": ["home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "home9", "home10", "home11", "home12", "tenement", "steps"],
		"low": ["home1", "home2", "home3", "home4", "home5", "home6", "home7", "home8", "gables", "garage"],
		"rare": ["geode", "cluster", "organ", "stained", "lens", "brilliant", "blowers", "columns", "spiral", "bottles", "cubes", "nautilus"],
		"low_rare": ["pyramids", "bells", "mosaic", "cutters", "hexes", "chimes", "aviary", "bottle", "mirrors", "prisms"]},
}
## Livery slots the paint goes in: minerals nobody meets in a city.
const SLOTS := [36, 37, 38, 39, 40, 41]
## What a city may paint its houses: a set of six each, wall and trim.
const PAINTS := {
	"neon": [
		["#a5517f", "#3f86a0", "#c58a3e", "#5f6fb8", "#7f9a58", "#8a5fae"],
		["#c0634a", "#4a9c94", "#8e95b4", "#b04a74", "#3f5f9e", "#d2a24c"],
		["#4c7fc0", "#8c4f9e", "#c7718f", "#4b9d78", "#a79a86", "#b5533f"],
		["#58a07a", "#c9984a", "#6a5aa8", "#b85a62", "#4c8fb0", "#99829c"]],
	"hive": [
		["#7a2f45", "#3d6a5e", "#a8662c", "#5a4684", "#8b8a4a", "#a5475a"],
		["#8c3a2c", "#40607c", "#6f7a3a", "#7a3f78", "#b07a3c", "#3f7468"]],
	"rust": [
		["#a8472e", "#3f6b86", "#b98a34", "#5d7d58", "#8a4a62", "#7c8088"],
		["#c0702e", "#466a62", "#8e3b34", "#50628c", "#b8a077", "#6f7a3c"],
		["#4c7494", "#b5532f", "#7a5a80", "#c29a42", "#4f8a78", "#90564a"],
		["#8f3f30", "#a79468", "#3e7d80", "#bd7a34", "#5f5c86", "#6c8050"]],
	"ice": [
		["#a8453c", "#3f7f98", "#c89a44", "#5a6aa8", "#4f8a6a", "#a86a86"],
		["#3a6fa0", "#b8603c", "#7a5a96", "#d0a850", "#3f8a86", "#8a4a56"]],
	"sand": [
		["#2f8f96", "#b0482f", "#d89a36", "#3f62a0", "#7a4a72", "#5f8a52"],
		["#c0603a", "#3a8a7a", "#5a5a9a", "#d8b04a", "#a03f52", "#3f86a8"]],
	"glass": [
		["#7a52b0", "#3f9a9c", "#c0628e", "#4f74b8", "#c08a44", "#5a9468"],
		["#4a6cc0", "#b0528a", "#3f8f7c", "#8a5fc0", "#c07a50", "#54a0b8"]],
}
const ALONE := 20.0                     # tiles from one feature building to the next
const ONCE := 100.0                     # and to another of the same design
const FEW := 5                          # tall ones a city has, and low ones
const ROW := 24.0                       # one row of tiles

static var _reach := {}

static func has(look: String) -> bool:
	return DESIGNS.has(look)

static func model(look: String, name_: String, low := false) -> String:
	return "vx_ho_" + look + ("_low_" if low else "_") + name_

static func models(look: String, low := false, rare := false) -> Array:
	return DESIGNS[look][("low" if low else "tall") if not rare else ("low_rare" if low else "rare")].map(func(n): return model(look, n, low))

## How far behind itself a house hides the ground, in rows of tiles.
static func reach(nm: String) -> float:
	if not _reach.has(nm):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/" + nm + ".json"))
		_reach[nm] = float(d.get("reach", 0)) / ROW if d is Dictionary else 0.0
	return _reach[nm]

static func paint(vox, look: String, seed_: int):
	if not PAINTS.has(look):
		return
	var sets: Array = PAINTS[look]
	var cols: Array = sets[absi(hash(seed_)) % sets.size()]
	for i in range(SLOTS.size()):
		var c := Color(cols[i])
		vox.set_tint(SLOTS[i], c, c.darkened(0.34))

static func deal(look: String, seed_: int) -> Deal:
	var with := func(n): return [n, reach(n)]
	var d := Deal.new(models(look).map(with), models(look, true).map(with), seed_)
	d.rare = d.some(models(look, false, true).map(with))
	d.low_rare = d.some(models(look, true, true).map(with))
	return d

## Deals houses out over a city: each time one of the designs that has not
## been seen for longest round there, in a colour its neighbours don't have.
class Deal extends RefCounted:
	var rng := RandomNumberGenerator.new()
	var placed := {}                    # model -> where it stands
	var inked := {}                     # slot -> where it is used

	var tall: Array = []                # [model, reach]
	var low: Array = []
	var rare: Array = []                # the feature buildings, the same way
	var low_rare: Array = []
	var shown: Array = []               # where one stands

	func _init(tall_: Array, low_: Array, seed_: int):
		tall = tall_
		low = low_
		rng.seed = seed_ ^ 0x40e5

	## The few feature buildings this one city has, of all its look has.
	func some(all: Array) -> Array:
		var left := all.duplicate()
		while left.size() > FEW:
			left.remove_at(rng.randi() % left.size())
		return left

	## A house at `at` (tiles) with `rows` free behind it.
	func next(at: Vector2, rows: float, small: bool) -> Array:
		if not shown.any(func(p): return _off(p, at) < ALONE):
			var some := (low_rare if small else rare).filter(func(q):
				return (small or q[1] <= rows) and not placed.get(q[0], []).any(func(p): return _off(p, at) < ONCE))
			if not some.is_empty():
				shown.append(at)
				return [_far(placed, some.map(func(q): return q[0]), at, 3), int(_far(inked, SLOTS, at, 2))]
		var can: Array = (low if small else tall).filter(func(q): return small or q[1] <= rows).map(func(q): return q[0])
		if can.is_empty():
			return []
		var nm: String = _far(placed, can, at, 3)
		return [nm, int(_far(inked, SLOTS, at, 2))]

	func _off(a: Vector2, b: Vector2) -> float:
		return ((a - b) * Vector2(1.0, 1.3)).length()

	## One of the `n` whose nearest like is furthest away.
	func _far(book: Dictionary, can: Array, at: Vector2, n: int):
		var by: Array = []
		for c in can:
			var d := 400.0 + rng.randf() * 50.0
			for p: Vector2 in book.get(c, []):
				d = minf(d, _off(p, at))
			by.append([d, c])
		by.sort_custom(func(a, b): return a[0] > b[0])
		var top := by.slice(0, n).filter(func(q): return q[0] >= minf(by[0][0], maxf(by[0][0] * 0.7, 16.0)))
		var c = top[rng.randi() % top.size()][1]
		book.get_or_add(c, []).append(at)
		return c
