extends RefCounted
## A great field of flowers in the wind: the giant stag's ground. grow(), static, is called by
## flora.gd and says what stands where (m.meadow); one instance per scene draws it.
##
## There are thousands of them, so none is drawn by hand each frame. Every plant's picture is in
## the flora's sheet (flora.gd _paint), and the field is a few dozen MultiMeshes, a patch each,
## whose shader (meadow.gdshader) bends every flower with the wind. They lie under everybody; a
## second pass over everybody shows only those in front of someone's legs. The models:
## art/voxel/pipeline/stag_meadow.py.
##
## What grows on the ground of another giant (giants/den_floor.gd: dry grass, frost flowers, sedge,
## crystals) is laid out and drawn the same way: a row in FIELDS each, models in boss_plants.py. A
## kind in BRITTLE doesn't bend: it breaks where something goes through it, and stays broken.

const Gen := preload("res://src/planets/surface_gen.gd")
const Packed := preload("res://src/art/packed_tex.gd")
const LOOK := preload("res://shaders/meadow.gdshader")
const PETALS := preload("res://shaders/petals.gdshader")
const Pressed := preload("res://src/planets/pressed.gd")
const PRE := "vx_fl_st_"
const T := 24.0
const STEP := 10.5                # one plant to a square this wide
const PATCH := Vector2(384, 96)   # what is drawn or left out as one: low, so rows stay in order
const WIND := Vector2(0.93, 0.36)
const TRAIL := 1.7                # seconds until trodden flowers stand again
const FEET := 40
const LAMPS := 12
const MANY := 130                # petals in the air
const HUES := ["#f4eeff", "#ff9cc8", "#ffd3e4", "#f7f4ec", "#c6aef6"]
## How many shapes there are of each, and how easily they bend.
const KINDS := {"lily": [3, 0.8], "cup": [3, 0.9], "bells": [3, 0.85], "lavender": [3, 1.0], "daisy": [3, 0.8], "clock": [2, 0.9], "tuft": [4, 1.25]}

const DEN := "vx_fl_bp_"
## A giant's own ground: how close they stand, its kinds [shapes, bend], what is in the air, how much of that.
const FIELDS := {
	"worm": [13.0, {"dry": [4, 1.0], "scrub": [2, 0.45]}, ["#f0a765", "#e39a5c", "#c96a35"], 90],
	"kraken": [12.0, {"frost": [4, 0.0], "reed": [3, 0.8]}, ["#f4f9ff", "#d5e4f4"], 110],
	"stone": [13.0, {"sedge": [3, 0.9], "cushion": [2, 0.2]}, [], 0],
	"spotted": [10.5, {"cc": [3, 0.0], "ct": [3, 0.0], "cp": [3, 0.0], "cv": [3, 0.0], "ca": [2, 0.0]}, ["#d8d4ec", "#8fd8e8", "#e6a5d2"], 50]}
const BRITTLE := {"frost": 2, "cc": 1, "ct": 1, "cp": 1, "cv": 1, "ca": 1}      # how many ways it can look broken
const CHIPS := {"dry": "chip_g", "scrub": "chip_g", "reed": "chip_g", "sedge": "chip_m", "cushion": "chip_m", "frost": "chip_f"}

static func fits(m: Dictionary) -> bool:
	return str(m.kind) == "den" and (str(m.get("beast", "")) == "stag" or str(m.get("den_of", "")) != "")

static func _noise(sd: int, wide: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = sd
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.62 / wide
	n.fractal_octaves = 1
	return n

## Drifts of one flower after another with calm grass between them. `ground`: what
## flora.gd found free (2: nothing). [model, foot, cut, when the wind gets there, bend]
static func grow(m: Dictionary, ground: PackedByteArray, sd: int):
	if str(m.get("den_of", "")) != "":
		_grow_den(m, ground, sd)
		return
	m.land = (m.land as Dictionary).duplicate(true)      # dark earth under it, or every gap shows
	m.land.name = "Flower meadow"
	(m.land.pal as Dictionary).merge({"ter_rego1": "#1f2740", "ter_rego2": "#242f4a", "ter_rego3": "#251f42", "ter_basalt": "#171c2c", "ter_dust": "#3a4a66"}, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd ^ 0x57a6
	var f := Rect2(Vector2(m.field.position) * T, Vector2(m.field.size) * T)
	var out: Array = []
	var drifts := {"lily": _noise(sd + 1, 80.0), "cup": _noise(sd + 2, 72.0), "bells": _noise(sd + 3, 76.0), "lavender": _noise(sd + 4, 90.0)}
	var glade := _noise(sd + 5, 60.0)
	var edge := _noise(sd + 6, 60.0)
	var wave := _noise(sd + 7, 130.0)
	var reach := f.grow(200.0)
	var level: int = m.lv[Gen.idx(int(m.field.get_center().x), int(m.field.get_center().y))]
	for j in range(int(reach.size.y / STEP)):
		for i in range(int(reach.size.x / STEP)):
			var p := reach.position + Vector2(i + rng.randf(), j + rng.randf()) * STEP
			var u := rng.randf()
			var q := Gen.tile_of(p)
			if q.x < 1 or q.y < 1 or q.x >= Gen.W - 1 or q.y >= Gen.H - 1 or ground[q.y * Gen.W + q.x] == 2 or m.lv[Gen.idx(q.x, q.y)] != level:
				continue
			# it thins out towards the trees, along a ragged line
			var far := maxf(maxf(f.position.x - p.x, p.x - f.end.x), maxf(f.position.y - p.y, p.y - f.end.y))
			if far > 0.0 and rng.randf() < far / (120.0 + 90.0 * edge.get_noise_2dv(p)):
				continue
			var kind := "tuft"
			var top := -1.0
			var best := ""
			for k in drifts:
				var n: float = drifts[k].get_noise_2dv(p)
				if n > top:
					top = n
					best = k
			var calm := glade.get_noise_2dv(p)
			if calm > 0.22 and rng.randf() < minf(0.95, (calm - 0.12) * 5.0):
				if u > 0.62:
					continue
				kind = "tuft" if u > 0.09 else "daisy"
			elif top < 0.05:
				kind = "daisy" if u < 0.34 else "clock" if u < 0.41 else "tuft"
			elif u < 0.30:
				kind = "tuft" if u > 0.09 else "daisy" if u > 0.03 else "clock"
			else:
				kind = best if u < 0.94 else (["lily", "cup", "bells", "lavender"] as Array)[rng.randi() % 4]
			if kind != "tuft" and rng.randf() < 0.55:        # grass about its foot
				_one(out, rng, wave, "tuft", p + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 4)))
			_one(out, rng, wave, kind, p)
	m.meadow = out

## The same for another giant's ground, by what its picture shows there (den_floor.gd).
static func _grow_den(m: Dictionary, ground: PackedByteArray, sd: int):
	var Floor: GDScript = load("res://src/planets/giants/den_floor.gd")
	Floor.colour(m)
	var place := str(m.den_of)
	var chart: Dictionary = Floor.chart(place)
	var rng := RandomNumberGenerator.new()
	rng.seed = sd ^ 0x57a6
	var f := Rect2(Vector2(m.field.position) * T, Vector2(m.field.size) * T)
	var reach := f.grow(200.0)
	reach.position.y = f.position.y - 40.0
	reach.size.y = f.size.y + 80.0
	var step: float = FIELDS[place][0]
	var drift := _noise(sd + 1, 100.0)
	var fine := _noise(sd + 2, 34.0)
	var hue := _noise(sd + 3, 150.0)
	var hue2 := _noise(sd + 4, 120.0)
	var wave := _noise(sd + 7, 130.0)
	var level: int = m.lv[Gen.idx(int(m.field.get_center().x), int(m.field.get_center().y))]
	var out: Array = []
	for j in range(int(reach.size.y / step)):
		for i in range(int(reach.size.x / step)):
			var p := reach.position + Vector2(i + rng.randf(), j + rng.randf()) * step
			var u := rng.randf()
			var q := Gen.tile_of(p)
			if q.x < 1 or q.y < 1 or q.x >= Gen.W - 1 or q.y >= Gen.H - 1 or ground[q.y * Gen.W + q.x] == 2 or m.lv[Gen.idx(q.x, q.y)] != level:
				continue
			var here: Array = Floor.at(chart, m.field, p)        # [height, is it wet (or clear ice), its own]
			var n := drift.get_noise_2dv(p) * 0.75 + fine.get_noise_2dv(p) * 0.25
			var kind := ""
			match place:
				"worm":                       # in the hollows, where there is still some water
					if n > 0.06 and here[0] < 9.0 and u < minf(0.6, n * 2.4):
						kind = "dry" if u > 0.03 else "scrub"
					elif here[0] < 5.0 and u < 0.006:
						kind = "scrub"
				"kraken":                     # on the bare ice; the reeds stand along the shore
					if here[2] > 0.32 and here[2] < 0.56:
						if n > 0.02 and u < 0.30:
							kind = "reed"
					elif here[1] and n > -0.02 and u < minf(0.66, (n + 0.06) * 2.4):
						kind = "frost"
				"stone":
					if not here[1] and here[0] < 3.0 and n > 0.0 and u < 0.10 + n * 0.75:
						kind = "sedge" if u > 0.04 else "cushion"
				"spotted":                    # drifts of one colour after another, thickest along the pools
					var shore: bool = not here[1] and (Floor.at(chart, m.field, p + Vector2(20, 0))[1] or Floor.at(chart, m.field, p - Vector2(20, 0))[1] or Floor.at(chart, m.field, p + Vector2(0, 16))[1])
					if not here[1] and u < (0.46 if shore else clampf((n + 0.26) * 2.6, 0.0, 0.80)):
						var a := hue.get_noise_2dv(p) + rng.randf_range(-0.10, 0.10)
						var b := hue2.get_noise_2dv(p) + rng.randf_range(-0.10, 0.10)
						kind = "ca" if a > 0.42 else ("cp" if b > 0.0 else "cv") if a > 0.05 else ("ct" if b > 0.0 else "cc")
			if kind != "":
				var x: Array = FIELDS[place][1][kind]
				_put(out, rng, wave, DEN + kind, int(x[0]), float(x[1]), p, float(here[0]))
	if place == "kraken":
		_pines(m, chart, rng, f)
	m.meadow = out

## Snowed-under pines close round the Ice kraken's lake, down to the shore; none by the camp.
static func _pines(m: Dictionary, chart: Dictionary, rng: RandomNumberGenerator, f: Rect2):
	var Floor: GDScript = load("res://src/planets/giants/den_floor.gd")
	var Flora: GDScript = load("res://src/planets/flora.gd")
	var camp := f.position + f.size * Vector2(0.5, 0.94)
	var stood: Array = []
	for i in range(2600):
		var p := f.position + Vector2(-60, -20) + (f.size + Vector2(120, 40)) * Vector2(rng.randf(), rng.randf())
		if Floor.at(chart, m.field, p)[2] > 0.30 or absf(p.x - camp.x) < 215.0 and p.y > camp.y - 90.0:
			continue
		if stood.all(func(q): return ((p - q) / Vector2(1.0, 0.8)).length_squared() > 1300.0):
			stood.append(p)
			Flora._plant(m, rng, "vx_fl_snowpine" if rng.randf() < 0.5 else "vx_fl_snowpine_v2", p)

static func _put(out: Array, rng: RandomNumberGenerator, wave: FastNoiseLite, nm: String, shapes: int, bend: float, p: Vector2, z: float):
	var v: int = rng.randi() % shapes
	var when := p.dot(WIND) / 58.0 + wave.get_noise_2dv(p) * 3.4 + rng.randf_range(-0.12, 0.12)
	out.append([nm + ("_v%d" % (v + 1) if v > 0 else ""), p, rng.randi() % 3, when, bend * rng.randf_range(0.85, 1.15), z])

static func _one(out: Array, rng: RandomNumberGenerator, wave: FastNoiseLite, kind: String, p: Vector2):
	_put(out, rng, wave, PRE + kind, int(KINDS[kind][0]), float(KINDS[kind][1]), p, 0.0)

# ================================================================= the scene

var sc
var under := Node2D.new()
var over := Node2D.new()
var mats: Array = []              # [under, over]
var patches: Array = []           # [its ground, the two nodes]
var asked := -1
var painted := -1                 # the sheet they were laid out from (flora.turn)
var trail: Array = []             # [where, how wide, when]: where somebody has just been
var last := {}
var rows := 0
var pressed: Pressed            # what the stag, or a blast, has laid flat
var petals := MultiMeshInstance2D.new()
var place := ""                   # whose ground it is, when it isn't the stag's (FIELDS)
var brittle := {}                 # square of the ground -> [plant (a row of map.meadow), its MultiMesh, which, the patch's corner]
var numbers := {}                 # model -> its first cell
var broke_t := -9.0

func _init(scene, low: Node):
	sc = scene
	place = str(sc.map.get("den_of", ""))
	low.add_child(under)
	pressed = Pressed.new(Rect2(Vector2(sc.map.field.position) * T, Vector2(sc.map.field.size) * T).grow(200.0))
	over.draw.connect(func(): light(sc.vox.lights))
	for e in sc.map.meadow:
		sc.flora.kinds[e[0]] = true
	for k in (FIELDS[place][1] if place != "" else {}):
		for i in range(int(BRITTLE.get(k, 0))):
			sc.flora.kinds[DEN + k + "_x" + ("_v2" if i else "")] = true
	for i in range(2):
		var mt := ShaderMaterial.new()
		mt.shader = LOOK
		mt.set_shader_parameter("front", i == 1)
		mats.append(mt)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	var many: int = FIELDS[place][3] if place != "" else MANY
	var hues: Array = FIELDS[place][2] if place != "" else HUES
	mm.instance_count = many
	for i in range(many):
		mm.set_instance_transform_2d(i, Transform2D.IDENTITY)
		mm.set_instance_color(i, Color(str(hues[i % hues.size()])))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	mm.custom_aabb = AABB(Vector3(-1e5, -1e5, -1), Vector3(2e5, 2e5, 2))
	petals.multimesh = mm
	petals.material = ShaderMaterial.new()
	petals.material.shader = PETALS
	over.add_child(petals)

var cut := {}                     # model -> [[place in the sheet (px), offset, size (wu)] a cut], trimmed

## Pictures without the empty air round them: that is most of what drawing a field costs.
func _trim(img: Image):
	cut = {}
	for nm in sc.flora.kinds:
		if cut.has(nm) or not sc.flora.cells.has(nm) or not nm.begins_with(DEN if place != "" else PRE):
			continue
		cut[nm] = sc.flora.cells[nm].map(func(c):
			var used := img.get_region(Rect2i(c[0])).get_used_rect() if img != null else Rect2i()
			if used.size.x < 1 or used.size.y < 1:
				return c
			var k: Vector2 = (c[2] as Vector2) / (c[0] as Rect2).size
			return [Rect2(c[0].position + Vector2(used.position), used.size), (c[1] as Vector2) + Vector2(used.position) * k, Vector2(used.size) * k])

## Once the flora has its sheet: every flower is given its picture.
func _lay():
	if not is_instance_valid(sc) or not is_instance_valid(under) or sc.flora.sheet == null:
		return
	painted = sc.flora.turn

	var tex := _tex()
	_trim(tex.get_image())
	numbers = {}
	brittle = {}
	var places := PackedVector4Array()
	var boxes := PackedVector2Array()
	var size := tex.get_size()
	for nm in cut:
		numbers[nm] = places.size()
		for c in cut[nm]:
			boxes.append(Vector2(c[2].y, -c[1].y))
			places.append(Vector4(c[0].position.x / size.x, c[0].position.y / size.y, c[0].size.x / size.x, c[0].size.y / size.y))
	for mt in mats:
		mt.set_shader_parameter("cells", places)
		mt.set_shader_parameter("boxes", boxes)
	for x in patches:
		x[1].queue_free()
		x[2].queue_free()
	patches.clear()
	var by := {}
	var thin: bool = Packed.lean()           # a phone gets less grass, and every flower
	var n := 0
	for e in sc.map.meadow:
		n += 1
		if sc.giant != null and (place != "" or sc.giant.homely) and sc.giant.covered(e[1]):
			continue
		if thin and n % 5 < 2 and (str(e[0]).begins_with(PRE + "tuft") or place in ["worm", "stone"]):
			continue
		by.get_or_add(Vector2i((e[1] / PATCH).floor()), []).append(e)
	var order: Array = by.keys()
	order.sort_custom(func(a, b): return a.y < b.y or a.y == b.y and a.x < b.x)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	for q in order:
		var l: Array = by[q]
		l.sort_custom(func(a, b): return a[1].y < b[1].y)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_2D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = quad
		mm.instance_count = l.size()
		for i in range(l.size()):
			var foot: Vector2 = l[i][1]
			_show(mm, i, l[i], Vector2(q) * PATCH)
			mm.set_instance_color(i, Color(floorf(foot.x / 64.0), fposmod(foot.x, 64.0), floorf(foot.y / 64.0), fposmod(foot.y, 64.0)))
			if float(l[i][4]) == 0.0:
				brittle.get_or_add(Vector2i((foot / T).floor()), []).append([l[i], mm, i, Vector2(q) * PATCH])
		var row := [Rect2(Vector2(q) * PATCH, PATCH).grow(60.0), null, null]
		for i in range(2):
			var mi := MultiMeshInstance2D.new()
			mi.multimesh = mm
			mi.position = Vector2(q) * PATCH
			mi.material = mats[i]
			(under if i == 0 else over).add_child(mi)
			row[i + 1] = mi
		patches.append(row)

## Plant e's picture, as it stands now (or nothing, once the ice under it has gone: "").
func _show(mm: MultiMesh, i: int, e: Array, corner: Vector2):
	if e[0] == "":
		mm.set_instance_transform_2d(i, Transform2D(Vector2.ZERO, Vector2.ZERO, Vector2.ZERO))
		return
	var cell: Array = cut[e[0]][e[2]]
	var wide: Vector2 = cell[2]
	var foot: Vector2 = e[1]
	var mid: Vector2 = foot + cell[1] + wide * 0.5 - Vector2(0, (sc.site_lift(foot) + float(e[5])) * sc.vox.view_tan)
	mm.set_instance_transform_2d(i, Transform2D(Vector2(wide.x, 0), Vector2(0, wide.y), mid - corner))
	mm.set_instance_custom_data(i, Color(numbers[e[0]] + e[2], fposmod(e[3], TAU), e[4], fposmod(e[3] * 0.37, TAU)))

## Which kind a model of a den's plants is.
static func kind_of(nm: String) -> String:
	return nm.trim_prefix(DEN).get_slice("_", 0)

## Everything brittle within r of the line from a to b breaks, once, and its splinters fly along
## `way`. `gone`: nothing of it is left (the ice under it went). Gives back how many broke.
func shatter(a: Vector2, b: Vector2, r: float, way := Vector2.ZERO, gone := false) -> int:
	if brittle.is_empty():
		return 0
	var n := 0
	var lo := Vector2i(((a.min(b) - Vector2(r, r)) / T).floor())
	var hi := Vector2i(((a.max(b) + Vector2(r, r)) / T).floor())
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			for c in brittle.get(Vector2i(x, y), []):
				var e: Array = c[0]
				var broken: bool = e[0] == "" or "_x" in str(e[0])
				if e[0] == "" or broken and not gone or (e[1] as Vector2).distance_to(Geometry2D.get_closest_point_to_segment(e[1], a, b)) > r:
					continue
				var kind := kind_of(e[0])
				e[0] = "" if gone else DEN + kind + "_x" + ("_v2" if int(BRITTLE[kind]) > 1 and int(e[1].x) % 2 else "")
				_show(c[1], c[2], e, c[3])
				if broken:
					continue
				n += 1
				if n <= 14:
					_chip(kind, e[1], 3 if n < 6 else 2, 0.8, way)
	if n > 0 and sc.t - broke_t > 0.09 and sc.visible_at(a, 60.0):
		broke_t = sc.t
		sc.g.audio.play("glint", Vector2.ZERO, clampf(-9.0 + n, -8.0, 0.0), randf_range(0.9, 1.2))
	return n

func _chip(kind: String, p: Vector2, n: int, force: float, push: Vector2):
	var nm: String = CHIPS.get(kind, "chip_" + kind)
	for i in range(n):
		var v := Vector2.from_angle(randf() * TAU) * randf_range(20.0, 110.0) * force + push * randf_range(0.3, 1.0)
		sc.acts.bit("", p + v * 0.08, sc.ground_lift(p) + randf_range(4.0, 16.0), v, randf_range(70.0, 190.0) * force, randf_range(0.6, 1.1), randf_range(0.7, 1.4), DEN + nm + ("_v2" if i % 2 and nm in ["chip_f", "chip_g"] else ""))

## Something laid what grows flat along a line, and broke what doesn't bend.
func press(a: Vector2, b: Vector2, r: float, hard: float, way := Vector2.ZERO):
	pressed.press(sc.t, a, b, r, hard, way)
	if hard > 0.45:
		shatter(a, b, r * (0.6 + 0.4 * hard), way.normalized() * 90.0)

func _walk(key: Variant, p: Vector2, r: float, feet: PackedVector4Array, here := 2.0):
	if feet.size() < FEET:
		feet.append(Vector4(p.x, p.y, r, here))
	if not last.has(key) or (last[key] as Vector2).distance_to(p) > r * 0.5:
		last[key] = p
		trail.append([p, r, sc.t])
		if trail.size() > FEET:
			trail.pop_front()

## Who walks here leaves a faint trail, who runs or rolls a clear one, with petals off it.
func step():
	if not sc.dead and sc.pfly == null:
		_track("you", sc.player)
	var all := [sc.npcs, sc.enemies, sc.allies]
	for k in range(3):
		var l: Array = all[k]
		for i in range(l.size()):
			if not l[i].get("dead", false) and sc.visible_at(l[i].p, 30.0):
				_track("%d.%d" % [k, i], l[i])
	_shots()

var paces := {}                   # who -> [where they were, when]
func _track(key: Variant, who: Dictionary):
	var p: Vector2 = who.p
	var was: Array = paces.get(key, [p, sc.t])
	var on := p.distance_to(was[0])
	if on < 7.0:
		if not paces.has(key):
			paces[key] = was
		return
	paces[key] = [p, sc.t]
	if on > 80.0:                             # put there, not walked
		return
	var hurry: bool = float(who.get("roll", 0.0)) > 0.0
	var fast: bool = hurry or on / maxf(0.001, sc.t - float(was[1])) > 135.0
	if place != "":                           # a thin trail, and only what is right under them breaks
		shatter(was[0], p, 15.0 if hurry else 11.0 if fast else 7.0, (p - (was[0] as Vector2)).normalized() * (90.0 if fast else 25.0))
	pressed.press(sc.t, was[0], p, 38.0 if hurry else 32.0 if fast else 27.0, 0.95 if hurry else 0.85 if fast else 0.70, (p - (was[0] as Vector2)) if hurry else Vector2.ZERO)
	if fast and (hurry or randf() < 0.3):
		petals_up(p, 2 if hurry else 1, 0.5, (p - (was[0] as Vector2)).normalized() * 50.0)

func petals_up(p: Vector2, n: int, force := 1.0, push := Vector2.ZERO):
	if place != "":                           # only where some of it grows
		if soft_kind(p) != "":
			_chip(soft_kind(p), p, n, force, push)
		return
	for i in range(n):
		var v := Vector2.from_angle(randf() * TAU) * randf_range(20.0, 130.0) * force + push * randf_range(0.3, 1.0)
		sc.acts.bit("", p + v * 0.1, sc.ground_lift(p) + randf_range(6.0, 26.0), v, randf_range(90.0, 210.0) * force, randf_range(0.9, 1.6), randf_range(0.4, 0.8), "vx_gb_stag_chip_%d" % (2 + i % 2))

## What that gives way grows at p, if anything: the plants of a square, filed once.
var soft := {}
func soft_kind(p: Vector2) -> String:
	if soft.is_empty():
		soft[Vector2i(-1, -1)] = ""
		for e in sc.map.meadow:
			if float(e[4]) > 0.0:
				soft[Vector2i((e[1] / T).floor())] = kind_of(e[0])
	return soft.get(Vector2i((p / T).floor()), "")

## A shot goes through at the height of the flower heads: it clips them, and leaves a thin line.
func _shots():
	for b in sc.bullets:
		var to: Vector2 = b.p
		var from: Vector2 = b.get("mown", b.get("o", to))
		if to.distance_to(from) < 14.0:
			continue
		b.mown = to
		if sc.visible_at(to, 60.0):
			if place != "":
				shatter(to - (to - from).limit_length(60.0), to, 7.0, (to - from).normalized() * 110.0)
			pressed.press(sc.t, from if to.distance_to(from) < 160.0 else to - (to - from).limit_length(160.0), to, 11.0, 0.5, to - from)
			if randf() < 0.22:
				petals_up(from.lerp(to, randf()), 1, 0.45, (to - from).normalized() * 60.0)

## Something went off.
func struck(p: Vector2, r: float):
	press(p, p, r * 1.15, 0.95)
	pressed.gust(sc.t, p, r * 2.2, 0.7)
	petals_up(p, 10, 1.2)

## tread(key, where, how wide, far): feet the scene doesn't know of (the stag's). Nothing but what
## grows right before a foot stands in front of it; behind (far): not even that.
var others: Array = []
func tread(key: Variant, p: Vector2, r: float, far := false):
	others.append([key, p, r, far])

func draw(_v):
	over.queue_redraw()
	if sc.flora.cells.is_empty() or sc.flora.sheet == null:
		return
	if asked != sc.flora.turn:                # when the sheet has been drawn
		asked = sc.flora.turn
		if not RenderingServer.frame_post_draw.is_connected(_lay):
			RenderingServer.frame_post_draw.connect(_lay, CONNECT_ONE_SHOT)
	if painted < 0:
		return
	var feet := PackedVector4Array()
	if not sc.dead and sc.pfly == null:
		_walk("you", sc.player.p, 17.0, feet)
	for x in others:
		_walk(x[0], x[1], x[2], feet, 1.0 if x[3] else 3.0)
	others.clear()
	for l in [sc.npcs, sc.enemies, sc.allies]:
		for n in l:
			if not n.get("dead", false) and sc.visible_at(n.p, 30.0):
				_walk(n, n.p, 17.0, feet)
	trail = trail.filter(func(x): return sc.t - float(x[2]) < TRAIL)
	for x in trail:
		if feet.size() < FEET:
			feet.append(Vector4(x[0].x, x[0].y, x[1], pow(1.0 - (sc.t - float(x[2])) / TRAIL, 1.4)))
	var vr: Rect2 = sc.view_rect.grow(40.0)
	vr.size.y += 90.0
	petals.visible = not sc.g.settings.get("motion", false) and rows > 0
	petals.material.set_shader_parameter("t", sc.t)
	petals.material.set_shader_parameter("view", vr.position)
	petals.material.set_shader_parameter("room", vr.size)
	petals.material.set_shader_parameter("view_tan", sc.vox.view_tan)
	rows = 0
	for x in patches:
		var on: bool = vr.intersects(x[0])
		x[1].visible = on
		x[2].visible = on and _near(x[0], feet)
		rows += int(on)
	var tex := _tex()
	pressed.give(sc.t, mats)
	for mt in mats:
		mt.set_shader_parameter("sheet", tex)
		mt.set_shader_parameter("t", sc.t)
		mt.set_shader_parameter("sway", 0.0 if sc.g.settings.get("motion", false) else 1.0)
		mt.set_shader_parameter("feet_n", feet.size())
		mt.set_shader_parameter("feet", feet)

func _tex() -> Texture2D:
	return sc.flora.still if sc.flora.still != null else sc.flora.sheet.get_texture()

func _near(r: Rect2, feet: PackedVector4Array) -> bool:
	for f in feet:
		if f.w > 1.0 and r.has_point(Vector2(f.x, f.y)):
			return true
	return false

var shades: Array = []            # [where, how wide, how dark] this frame: what somebody big keeps the sky from

## The lamps of this frame, once everything has been drawn (voxel.gd lights).
func light(list: Array):
	var at := PackedVector4Array()
	var cols := PackedVector4Array()
	for s in shades:
		at.append(Vector4(s[0].x, s[0].y, s[1], -float(s[2])))
		cols.append(Vector4(1, 0.95, 0.8, 1))
	shades.clear()
	for l in list.slice(0, LAMPS - at.size()):
		var c: Color = l[3]
		at.append(Vector4(l[0].x, l[0].y, maxf(1.0, float(l[2])), float(l[4])))
		cols.append(Vector4(c.r, c.g, c.b, 1))
	for mt in mats:
		mt.set_shader_parameter("lamp_n", at.size())
		mt.set_shader_parameter("lamps", at)
		mt.set_shader_parameter("lamp_cols", cols)
