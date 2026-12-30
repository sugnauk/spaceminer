extends RefCounted
## A capital as it really stands, for the last stretch of the flight down to it
## (planet_fly.gd): the map you are about to walk (city_form.gd), its terraces,
## stairs and streets, and on them the city's own houses, towers, trees, rails
## and stalls, each from a small copy of its model (assets/fly, made by
## art/voxel/pipeline/fly_kit.py), with the light of every street lamp. Out in
## the country round it the plan of the globe goes on (ground_places.gd).
##
##   var c := FlyCity.new(plan_on_the_globe, map, site)
##   while c.work(): pass         # some rows, or some houses, at a time
##   c.plan                       # a Plan with its tiles

const Tiles := preload("res://src/planets/fly_tiles.gd")
const Houses := preload("res://src/art/houses.gd")
const Form := preload("res://src/planets/city_form.gd")
const Air := preload("res://src/planets/city_air.gd")
const Gen := preload("res://src/planets/surface_gen.gd")
const T := 24.0
const RISE := 12                    # small blocks from one terrace to the next
const TERRACE := 200                # in the plan's light: a wall of one, not of a house
## The street lamps' colours, dealt as on foot (surface.gd city_light()).
const POOL := 7.0                   # tiles a lamp reaches

var plan
var map: Dictionary
var site: Dictionary
var ins: PackedByteArray
var m := 0                          # country round the city, tiles
var paint: Array = []               # the houses' colours, by livery slot
var liq: Color
var y := 0
var i := 0
var stage := 0
var glow := PackedFloat32Array()    # the lamps' light, a texel to 2 x 2 tiles
var gw := 0
var gh := 0
var pools: Array

func _init(base, map_: Dictionary, site_: Dictionary, colours: Array):
	map = map_
	site = site_
	pools = colours
	m = (base.w - int(map.w)) / 2
	plan = base.twin()
	ins = base.ins
	var form: Dictionary = Form.of(site)
	liq = Air.LIQ.get(int(form.liquid), Air.LIQ[0])
	var sets: Array = Houses.PAINTS.get(str(form.look), Houses.PAINTS.neon)
	paint = (sets[absi(hash(int(site.get("seed", 1)))) % sets.size()] as Array).map(func(c): return Color(c))
	plan.parts = []
	for p in map.pads:
		var n := int(p.size)
		var at := Vector2(p.c) / T + Vector2(m, m)
		var k := int(p.n) - 1
		plan.parts.append(["pad", at, n, Tiles.SHIPS[k / 3 % 3] if k % 3 != 0 else "", _level(int(at.x) - m, int(at.y) - m)])
	plan.pads = plan.parts.map(func(p): return p[1])
	plan.tiles = Tiles.new(plan)
	plan.tiles.kits(["common", str(form.look)])
	gw = ceili(plan.w / 2.0)
	gh = ceili(plan.h / 2.0)
	glow.resize(gw * gh * 3)

func _level(x: int, yy: int) -> int:
	return int(map.lv[clampi(yy, 0, int(map.h) - 1) * int(map.w) + clampi(x, 0, int(map.w) - 1)]) * RISE

## A bit more of it; false once it is all there.
func work() -> bool:
	match stage:
		0:
			for k in 6:
				if y < int(map.h):
					_row(y)
				y += 1
			if y >= int(map.h):
				stage = 1
		1:
			if plan.tiles.work(plan, 6):
				stage = 2
		2:
			var t0 := Time.get_ticks_usec()
			while i < map.props.size() and Time.get_ticks_usec() - t0 < 4000:
				_stand(map.props[i])
				i += 1
			if i >= map.props.size():
				i = 0
				stage = 3
		3:
			for k in 60:
				if i < map.lamps.size():
					_lamp(map.lamps[i], i)
				i += 1
			if i >= map.lamps.size():
				plan.light = _light()
				stage = 4
	return stage < 4

func _row(yy: int):
	var w: int = map.w
	for x in w:
		var j := yy * w + x
		if ins[j] == 0:
			continue
		var l: int = map.lv[j]
		var c: int = (yy + m) * plan.w + x + m
		var q := c * 4
		var col := Color("#77747f")
		var kind := Tiles.APRON
		match int(map.surf[j]):
			1:
				col = Color("#8d8a92")
				kind = Tiles.ROAD
			2, 3: col = Color("#858390")
			7:
				col = Color(liq * 1.15, 1)
				kind = Tiles.WATER
			9: col = Color("#8f8c98")
			10:
				continue
		if map.ramp[j] != 0:
			kind = Tiles.STAIR + clampi(int(map.ramp[j]) - 1, 0, 3)
			col = Color("#a09ca6")
		var up := 1 + (l * RISE + 4) / 8
		plan.col[q] = col.r8
		plan.col[q + 1] = col.g8
		plan.col[q + 2] = col.b8
		plan.col[q + 3] = mini(up, 42) * 6
		var hot: bool = kind == Tiles.WATER and liq.r > 0.35
		plan.lit[q] = liq.r8 if hot else 0
		plan.lit[q + 1] = liq.g8 if hot else 0
		plan.lit[q + 2] = liq.b8 if hot else 0
		plan.lit[q + 3] = TERRACE
		plan.kind[c] = kind
		plan.raise[c] = 1 + l * RISE

func _stand(p: Array):
	var nm := str(p[0])
	if nm == "vx_city_shop_shell":       # their roofs differ
		nm += ["", "_v2", "_v3"][absi(int(p[1].x / T) + int(p[1].y / T) / 3) % 3]
	var part: Array = plan.tiles.kit(nm)
	if part.is_empty():
		return
	var at: Vector2 = p[1] / T
	var o := Vector2i(roundi(at.x - part[2] * 0.5), roundi(at.y - part[3] * 0.5))
	var t := Vector2i(clampi(int(at.x), 0, int(map.w) - 1), clampi(int(at.y), 0, int(map.h) - 1))
	var slot := int(p[4]) - int(Houses.SLOTS[0])
	plan.tiles.stand(plan, part, o + Vector2i(m, m), int(map.lv[t.y * int(map.w) + t.x]) * RISE, paint[slot] if slot >= 0 and slot < paint.size() else Color.BLACK)

func _lamp(p: Vector2, k: int):
	var shop: bool = map.get("shop_lamps", []).has(p)
	var c: Color = Color(1.0, 0.76, 0.46) * 1.6 if shop else pools[(absi(int(p.x * 7.0 + p.y * 13.0) / 24) + k) % pools.size()]
	var at := (p / T + Vector2(m, m)) * 0.5
	var r := POOL * 0.5
	for yy in range(maxi(0, int(at.y - r)), mini(gh, int(at.y + r) + 2)):
		for x in range(maxi(0, int(at.x - r)), mini(gw, int(at.x + r) + 2)):
			var d := Vector2(x + 0.5, yy + 0.5).distance_to(at) / r
			if d < 1.0:
				var f := (1.0 - d * d) * (1.0 - d * d) * 0.8
				var q := (yy * gw + x) * 3
				glow[q] += c.r * f
				glow[q + 1] += c.g * f
				glow[q + 2] += c.b * f

func _light() -> Image:
	var out := PackedByteArray()
	out.resize(glow.size())
	for k in glow.size():
		out[k] = int(minf(glow[k], 1.0) * 255.0)
	return Image.create_from_data(gw, gh, false, Image.FORMAT_RGB8, out)
