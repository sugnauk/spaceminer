extends RefCounted
## The ground four of the planet giants are fought on (scene.den_floor): one picture for the whole
## field, built block by block and lit beforehand (art/voxel/pipeline/boss_ground.py), so drawing it is
## drawing a picture. Its map says how high the ground stands (height(), under ground_lift), and what
## isn't firm (wet()): the pools and puddles, and the clear ice. What it does, den_floor.gdshader:
##   worm      steps, shots and the worm wipe the ripples off the sand; the wind puts them back
##   kraken    only the shore and the snow: ice_lake.gd draws the lake over it, out of the same picture
##   stone     rain in the puddles, rings and a splash where you tread; the lightning glass flickers
##   spotted   stars in the pools, and rings
## What grows there is meadow.gd (FIELDS has a row for each), the cover is giant_hunt.gd `slabs`
## (COVER), and SCENERY is what others left lying there. place_of() says which hunt is fought where.

const Gen := preload("res://src/planets/surface_gen.gd")
const LOOK := preload("res://shaders/den_floor.gdshader")
const T := 24.0
const ROWS := 48                  # of the map, from two above the field
const KINDS := ["worm", "kraken", "stone", "spotted"]
const RINGS := 14
const RING_T := 1.5               # s a ring on the water lasts
const LAMPS := 8
const STEP := 0.25                # game units to a step of the map's red
## The land round the picture in its colours (biomes.gd ROW).
const PAL := {
	"worm": {"ter_sand": "#dd8449", "ter_dirt": "#b45a2c", "ter_dirt2": "#7f3820", "ter_gravel": "#b0714c", "ter_path": "#c98a63"},
	"kraken": {"ter_dust": "#c9d9ee", "ter_rego1": "#a9bfd6", "ter_rego2": "#b9cbe2"},
	"stone": {"ter_dust": "#58565e", "ter_basalt": "#46454e", "ter_rego1": "#58565e", "ter_sand": "#58565e", "ter_dirt": "#46454e", "ter_dirt2": "#2b2a32", "ter_gravel": "#6d6a70", "ter_path": "#6d6a70"},
	"spotted": {"ter_rego1": "#33306a", "ter_rego2": "#3d3a78", "ter_rego3": "#282650", "ter_dust": "#4a4686"}}
## The models of its cover, by variant; one with a "_h" shows lightning in it.
const COVER := {"worm": ["shelf_0", "shelf_1"], "kraken": ["ridge_0", "ridge_1"], "stone": ["crag_0", "crag_1"], "spotted": ["geode_0", "geode_1", "geode_2", "geode_3"]}
## [model, where on the field, how it is turned, how big, half its foot or [] to walk over, a lamp on it]
const SCENERY := {
	"worm": [["vx_bp_ribs_0", 0.255, 0.46, 0.18, 1.0, [], null], ["vx_bp_ribs_1", 0.665, 0.13, -0.3, 1.0, [], null], ["vx_bp_ribs_1", 0.055, 0.74, 0.4, 1.0, [], null], ["vx_bp_ribs_0", 0.90, 0.36, -0.25, 1.0, [], null],
		["vx_bp_ribs_1", 0.435, 0.62, 0.15, 0.85, [], null], ["vx_bp_ribs_0", 0.515, 0.90, -0.1, 0.8, [], null], ["vx_bp_mast", 0.70, 0.53, 0.0, 1.0, [], null]],
	"stone": [["vx_bp_rig", 0.60, 0.57, 0.0, 1.0, [], Color(1.0, 0.36, 0.22)], ["vx_bp_rig", 0.12, 0.70, 0.5, 0.9, [], Color(1.0, 0.36, 0.22)]],
	"spotted": [["vx_bp_scope_0", 0.43, 0.70, 0.0, 1.0, [12, 8], Color(1.0, 0.71, 0.32)], ["vx_bp_scope_1", 0.255, 0.33, 0.0, 1.0, [12, 8], Color(1.0, 0.71, 0.32)], ["vx_bp_scope_0", 0.79, 0.77, 0.0, 1.0, [12, 8], Color(1.0, 0.71, 0.32)]]}

var sc
var place := ""
var node := ColorRect.new()
var mat := ShaderMaterial.new()
var origin := Vector2.ZERO        # the picture's corner, on the ground
var size := Vector2.ZERO
var pic: Texture2D
var pic_map: Texture2D
var data := PackedByteArray()     # the map, three bytes a texel; empty without a screen
var w := 0
var h := 0
var on := PackedByteArray()       # tile -> 1 where the picture lies
var rings: Array = []             # {p, t, k}
var wades := {}                   # who -> [where, when] they last made a ring
var flash := 0.0                  # how hard the glass is lit
var scenery: Array = []

## Which of these places a hunt (contract.hunt) is fought in, or "".
static func place_of(hunt: Dictionary) -> String:
	var k := str(hunt.get("form", hunt.get("kind", "")))
	return k if k in KINDS else ""

## flora.gd: the country round it in its colours, before the ground is made.
static func colour(m: Dictionary):
	m.land = (m.land as Dictionary).duplicate(true)
	m.land.name = "Den " + str(m.den_of)
	(m.land.pal as Dictionary).merge(PAL[str(m.den_of)], true)

## The map of a place, without a scene: {data, w, h}, empty when there is no picture to read.
static var charts := {}
static func chart(of: String) -> Dictionary:
	if not charts.has(of):
		charts[of] = {}
		var tx: Texture2D = load("res://assets/places/%s_map.png" % of)
		var img := tx.get_image() if tx != null else null
		if img != null and not img.is_empty():
			img = img.duplicate()
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGB8)
			charts[of] = {"data": img.get_data(), "w": img.get_width(), "h": img.get_height()}
	return charts[of]

## What a chart says about a place on the field: [height, wet (or clear ice), its own 0..1].
static func at(c: Dictionary, f: Rect2i, p: Vector2) -> Array:
	if c.is_empty():
		return [0.0, false, 1.0]
	var x := clampi(int(p.x / (Gen.W * T) * c.w), 0, c.w - 1)
	var y := clampi(int((p.y - (f.position.y - 2) * T) / (ROWS * T) * c.h), 0, c.h - 1)
	var i: int = (y * c.w + x) * 3
	return [(c.data[i] - 128.0) * STEP, c.data[i + 1] > 127, c.data[i + 2] / 255.0]

func _init(scene, low: Node):
	sc = scene
	place = str(sc.map.den_of)
	var f: Rect2i = sc.map.field
	origin = Vector2(0, f.position.y - 2) * T
	size = Vector2(Gen.W, ROWS) * T
	pic = load("res://assets/places/%s.webp" % place)
	pic_map = load("res://assets/places/%s_map.png" % place)
	var c := chart(place)
	if not c.is_empty():
		data = c.data
		w = c.w
		h = c.h
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size = size
	mat.shader = LOOK
	node.material = mat
	mat.set_shader_parameter("plate", pic)
	mat.set_shader_parameter("plate_map", pic_map)
	mat.set_shader_parameter("size", size)
	mat.set_shader_parameter("origin", origin)
	mat.set_shader_parameter("kind", KINDS.find(place))
	mat.set_shader_parameter("mask", ImageTexture.create_from_image(_where(f)))
	low.add_child(node)
	var box := Rect2(Vector2(f.position) * T, Vector2(f.size) * T)
	for r in SCENERY.get(place, []):
		var p := box.position + box.size * Vector2(r[1], r[2])
		scenery.append([r[0], p, r[3], r[4], r[6]])
		if not (r[5] as Array).is_empty():
			var half := Vector2(r[5][0], r[5][1])
			sc.solids.append(Rect2(p - half, half * 2.0))

## A texel a tile: level with the field and nothing else on it.
func _where(f: Rect2i) -> Image:
	var m: Dictionary = sc.map
	var img := Image.create(Gen.W, ROWS, false, Image.FORMAT_L8)
	on.resize(Gen.W * Gen.H)
	var level: int = m.lv[Gen.idx(f.get_center().x, f.get_center().y)]
	for y in range(ROWS):
		for x in range(Gen.W):
			var q := Vector2i(x, y + f.position.y - 2)
			if q.y >= Gen.H:
				continue
			var i := Gen.idx(q.x, q.y)
			if m.lv[i] == level and m.block[i] == 0 and m.ramp[i] == 0 and m.nat[i] == 0 and m.surf[i] == Gen.SURF_GROUND:
				on[i] = 1
				img.set_pixel(x, y, Color.WHITE)
	return img

func _texel(p: Vector2) -> int:
	if data.is_empty():
		return -1
	var q := (p - origin) / size
	if q.x < 0.0 or q.y < 0.0 or q.x >= 1.0 or q.y >= 1.0 or on[Gen.idx(int(p.x / T), int(p.y / T))] == 0:
		return -1
	return (int(q.y * h) * w + int(q.x * w)) * 3

func _tall(x: int, y: int) -> float:
	return (float(data[(clampi(y, 0, h - 1) * w + clampi(x, 0, w - 1)) * 3]) - 128.0) * STEP

## How far the ground at p stands over the level the site has there.
func height(p: Vector2) -> float:
	if _texel(p) < 0:
		return 0.0
	var up: float = 1.0 - sc.giant.table(p) if sc.giant != null else 1.0       # on the cover it is the cover that counts
	var q := (p - origin) / size * Vector2(w, h) - Vector2(0.5, 0.5)
	var a := q.floor()
	var f := q - a
	var x := int(a.x)
	var y := int(a.y)
	return up * lerpf(lerpf(_tall(x, y), _tall(x + 1, y), f.x), lerpf(_tall(x, y + 1), _tall(x + 1, y + 1), f.x), f.y)

## In a pool or a puddle (on the lake: on clear ice)? The picture shows it where the camera sees it.
func wet(p: Vector2) -> bool:
	var i := _texel(p - Vector2(0, height(p) * sc.vox.view_tan))
	return i >= 0 and data[i + 1] > 127

## The place's own share at p (boss_ground.py): for the lake, how far in from the shore.
func own(p: Vector2) -> float:
	var i := _texel(p)
	return data[i + 2] / 255.0 if i >= 0 else 0.0

func water() -> bool:
	return place in ["stone", "spotted"]

func ring(p: Vector2, k: float):
	rings.append({"p": p, "t": float(sc.t), "k": k})
	if rings.size() > RINGS:
		rings.pop_front()

## Whoever wades makes rings; whoever runs through it, a splash.
func _tread(key: Variant, who: Dictionary):
	var p: Vector2 = who.p
	var was: Array = wades.get(key, [p, -9.0])
	var on_t: float = sc.t - float(was[1])
	if on_t < 0.22 or p.distance_to(was[0]) < 11.0:
		if not wades.has(key):
			wades[key] = was
		return
	wades[key] = [p, sc.t]
	if not wet(p) or p.distance_to(was[0]) > 90.0:
		return
	var fast: bool = float(who.get("roll", 0.0)) > 0.0 or p.distance_to(was[0]) / maxf(on_t, 0.01) > 135.0
	ring(p, 1.0 if fast else 0.6)
	if fast:
		splash(p, 0.5)

## Water thrown up where something came down.
func splash(p: Vector2, k: float):
	var z: float = sc.ground_lift(p)
	for i in range(int(7 * k) + 2):
		var v := Vector2.from_angle(randf() * TAU) * randf_range(15.0, 80.0) * sqrt(k)
		sc.acts.bit("", p + v * 0.1, z + 2.0, v, randf_range(60.0, 170.0) * sqrt(k), randf_range(0.4, 0.8), randf_range(0.35, 0.8), "vx_fl_bp_chip_w")
	if k >= 1.0 and sc.visible_at(p, 60.0):
		sc.g.audio.play("krak_splash", Vector2.ZERO, -11.0)

func step():
	if not water():
		return
	if not sc.dead and sc.pfly == null:
		_tread("you", sc.player)
	var all := [sc.npcs, sc.enemies, sc.allies]
	for k in range(3):
		for i in range(all[k].size()):
			if not all[k][i].get("dead", false) and sc.visible_at(all[k][i].p, 30.0):
				_tread("%d.%d" % [k, i], all[k][i])

## Something went off, or something heavy came down.
func struck(p: Vector2, r: float):
	if water() and wet(p):
		ring(p, 2.2)
		ring(p + Vector2(randf_range(-14, 14), randf_range(-9, 9)), 1.4)
		splash(p, clampf(r / 45.0, 0.6, 3.0))
	flash = 1.0

func draw(v):
	for x in scenery:
		if sc.visible_at(x[1], 190.0):
			var z: float = sc.ground_lift(x[1])
			v.put(x[0], x[1], x[2], x[3], Color(0, 0, 0, 1), z - 1.0, x[1].y)
			if x[4] != null:
				v.add_light(x[1] + Vector2(24, 18), z + 24.0, 95.0, x[4], 0.75 + 0.05 * sin(sc.t * 7.0 + x[1].x))

func shade():
	for x in scenery:
		sc._shadow(x[1] + Vector2(6, 4), 60.0 if x[4] == null else 34.0, 0.5)

## The hour of the day over a picture made at noon (daylight.gd).
func tone() -> Vector3:
	var x: Variant = sc.vox.material.get_shader_parameter("picture_tone")
	return x if x is Vector3 else Vector3.ONE

## Once a frame, when everything has been drawn: `list` is the lights of the frame (voxel.gd).
func place_it(vt: float, dt: float, list: Array):
	node.position = origin - Vector2(0, sc.site_lift(origin + size * 0.5) * vt)
	node.modulate = sc.terrain.modulate
	flash = move_toward(flash, 0.0, dt * 1.6)
	rings = rings.filter(func(x): return sc.t - float(x.t) < RING_T)
	var at := PackedVector4Array()
	for x in rings:
		at.append(Vector4(x.p.x, x.p.y, (sc.t - float(x.t)) / RING_T, x.k))
	var lamps := PackedVector4Array()
	var cols := PackedVector4Array()
	for l in list.slice(0, LAMPS):
		var c: Color = l[3]
		lamps.append(Vector4(l[0].x, l[0].y, maxf(1.0, float(l[2])), float(l[4])))
		cols.append(Vector4(c.r, c.g, c.b, 1))
	for q in [["t", fmod(sc.t, 600.0)], ["view_tan", vt], ["rings_n", at.size()], ["rings", at], ["lamp_n", lamps.size()], ["lamps", lamps], ["lamp_cols", cols], ["flash", flash],
			["still", 1.0 if sc.g.settings.get("motion", false) else 0.0], ["tone", tone()]]:
		mat.set_shader_parameter(q[0], q[1])
	if sc.meadow != null and place == "worm":
		sc.meadow.pressed.give(sc.t, [mat])
