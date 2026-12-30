extends MultiMeshInstance2D
## Tracks: whoever walks on open ground leaves prints in it (scene.tracks on
## surface.gd): you, people, animals, the mech. How deep and how long they last
## is the ground's: a minute or two in sand and snow, a few seconds in grass, as
## good as for ever where there is no air. A storm fills them in.
##
## One draw call and a ring of MOST prints, so a long walk costs no more than a
## short one. The first TRAILS of them are the animals' own paths, made when you
## land, from their dens to where they feed and drink (homes.gd): follow one and
## you find who made it. Nothing is saved. Looks: shaders/tracks.gdshader.

const Gen := preload("res://src/planets/surface_gen.gd")
const Biomes := preload("res://src/planets/biomes.gd")
const SHADER := preload("res://shaders/tracks.gdshader")
const MOST := 640
const TRAILS := 200
const EVERY := 0.07               # s between two looks at who has moved
const LOST := 70.0                # further than this between two looks: not on foot
## Ground style -> [how much of it shows, how bright the rim, s they last]
const GROUND := {"meadow": [0.62, 0.14, 18.0], "sand": [0.6, 0.5, 80.0], "ash": [0.7, 0.3, 60.0], "snow": [0.68, 0.7, 130.0],
	"glass": [0.2, 0.15, 24.0], "regolith": [0.6, 0.35, 900.0]}
## ... and the colour of what is trodden flat: earth under grass, packed sand, blue snow.
const FLOOR := {"meadow": Color(0.11, 0.09, 0.04), "sand": Color(0.20, 0.12, 0.07), "ash": Color(0.04, 0.04, 0.05), "snow": Color(0.24, 0.35, 0.55), "tundra": Color(0.17, 0.13, 0.10), "regolith": Color(0.12, 0.12, 0.13)}
const PATH := [0.42, 0.2, 40.0]
const OLD := 900.0                # s an animals' path lasts
## Forward is to the right.
const SHAPES := {
	"boot": ["............", "............", "............", "............", "..###.#####.", "..###.######", "..###.######", "...##.####..", "............", "............", "............", "............"],
	"hoof": ["............", "............", "............", "....###.....", "...######...", "....######..", "............", "....######..", "...######...", "....###.....", "............", "............"],
	"paw": ["............", "............", ".......##...", "...##..##...", "..####...##.", "..#####..##.", "..#####..##.", "..####...##.", "...##..##...", ".......##...", "............", "............"],
	"claw": ["..........#.", ".......###..", "...##.###...", "..#####...##", "..#########.", "..#######...", "..#########.", "..#####...##", "...##.###...", ".......###..", "..........#.", "............"],
	"toes": ["............", "............", "........##..", "......##....", "....##......", ".##########.", "....##......", "......##....", "........##..", "............", "............", "............"],
	"hop": ["............", "............", ".######.....", ".######.....", "............", ".........##.", "............", ".######..##.", ".######.....", "............", "............", "............"],
	"dots": ["............", "............", "...#....#...", "............", "............", "............", "............", "............", "............", "...#....#...", "............", "............"],
	"plate": ["............", ".#########..", ".##########.", ".##.####.###", ".##.####.###", ".##.####....", ".##.####....", ".##.####.###", ".##.####.###", ".##########.", ".#########..", "............"]}
## What walks -> [shape, size, stride, how far apart its feet, how deep]
const FEET := {
	"person": ["boot", 1.2, 12.0, 4.6, 1.0], "mech": ["plate", 2.1, 34.0, 13.0, 1.25],
	"antler": ["hoof", 0.62, 10.0, 3.0, 0.9], "loper": ["hoof", 0.7, 14.0, 3.0, 0.9], "woolback": ["hoof", 1.15, 12.0, 6.0, 1.15], "tapir": ["paw", 0.75, 10.0, 4.0, 1.0],
	"hopper": ["hop", 0.85, 17.0, 0.0, 0.8], "lizard": ["dots", 0.8, 6.0, 0.0, 0.7], "crab": ["dots", 1.0, 5.0, 0.0, 0.6], "beetle": ["dots", 1.1, 5.0, 0.0, 0.8],
	"waddler": ["toes", 0.6, 7.0, 3.0, 0.9], "bird": ["toes", 0.42, 5.0, 1.4, 0.7], "cat": ["paw", 0.4, 7.0, 1.6, 0.7], "dog": ["paw", 0.5, 9.0, 2.0, 0.8], "fox": ["paw", 0.45, 9.0, 1.3, 0.8],
	"raccoon": ["paw", 0.42, 7.0, 2.0, 0.8], "squirrel": ["hop", 0.4, 9.0, 0.0, 0.6], "hedgehog": ["dots", 0.6, 4.0, 0.0, 0.6], "meerkat": ["paw", 0.34, 6.0, 1.3, 0.7], "tortoise": ["dots", 1.1, 5.0, 0.0, 0.9], "ibex": ["hoof", 0.6, 9.0, 2.8, 0.9],
	"monkey": ["paw", 0.45, 8.0, 2.4, 0.8], "turtle": ["dots", 1.6, 7.0, 0.0, 0.9], "pangolin": ["dots", 1.0, 6.0, 0.0, 0.8], "salamander": ["dots", 0.8, 6.0, 0.0, 0.6], "pillbug": ["dots", 0.6, 4.0, 0.0, 0.5],
	"stalker": ["paw", 0.9, 14.0, 3.6, 1.0], "ravager": ["claw", 1.5, 17.0, 8.0, 1.2], "burrower": ["claw", 1.3, 16.0, 7.0, 1.1], "rimeclaw": ["claw", 1.5, 18.0, 8.0, 1.2], "mirejaw": ["claw", 1.3, 15.0, 7.0, 1.1]}

const KEPT := {"ox": "woolback", "hen": "bird", "cat": "cat", "goat": "ibex", "pig": "tapir", "piglet": "cat"}      # whose prints a kept animal leaves (onfoot/pets.gd)

static var sheet: ImageTexture

var s                             # the scene
var next := TRAILS
var trails := 0
var tick := 0.0
var made := 0                     # so far (tests)
var deep: Array = GROUND.meadow

func _init(scene):
	s = scene
	deep = GROUND.get(str(s.map.get("style", "meadow")), GROUND.meadow)
	if sheet == null:
		var img := Image.create(12 * SHAPES.size(), 12, false, Image.FORMAT_R8)
		var n := 0
		for k in SHAPES:
			for y in range(12):
				for x in range(12):
					if SHAPES[k][y][x] == "#":
						img.set_pixel(n * 12 + x, y, Color.WHITE)
			n += 1
		sheet = ImageTexture.create_from_image(img)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	multimesh.mesh = q
	multimesh.instance_count = MOST
	for i in range(MOST):
		multimesh.set_instance_transform_2d(i, Transform2D(0.0, Vector2.ZERO, 0.0, Vector2.ZERO))
		multimesh.set_instance_color(i, Color(0, 0, 0, 0))
		multimesh.set_instance_custom_data(i, Color(0, 0, 0, 0))
	multimesh.custom_aabb = AABB(Vector3(-1e5, -1e5, -1), Vector3(2e5, 2e5, 2))
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("shapes", sheet)
	material.set_shader_parameter("flat_col", FLOOR.get("tundra" if Biomes.key_of(s.site) == "tundra" else str(s.map.get("style", "")), Color(0.06, 0.06, 0.08)))
	material.set_shader_parameter("shape_n", float(SHAPES.size()))

## [how dark, rim, seconds] of a print here, or [] where the ground takes none.
func ground(p: Vector2) -> Array:
	var c := Gen.tile_of(p)
	if c.x < 0 or c.y < 0 or c.x >= Gen.W or c.y >= Gen.H:
		return []
	var i := Gen.idx(c.x, c.y)
	if s.map.ramp[i] != 0 or s.map.has("nat") and int(s.map.nat[i]) > Gen.NAT_SHELF or s.map.get("span", {}).has(i):
		return []
	match int(s.map.surf[i]):
		Gen.SURF_GROUND, Gen.SURF_FIELD, Gen.SURF_SCORCH:
			return deep
		Gen.SURF_PATH:
			return PATH if not s.map.has("stone") and float(deep[2]) < 100.0 else ([] if s.map.has("stone") else deep)
	return []

func step(dt: float):
	material.set_shader_parameter("now", s.t)
	material.set_shader_parameter("view_tan", s.vox.view_tan)
	tick -= dt
	if tick > 0.0:
		return
	tick = EVERY
	if s.pfly == null and not s.dead and s.ride.is_empty():
		if s.driving():
			walk(suit, s.mech.p, "mech")
		else:
			walk(mine, s.player.p, "person")
	for n in s.npcs:
		if n.moving and s.visible_at(n.p, 40.0):
			walk(n, n.p, "person")
	for e in s.enemies + s.allies:
		if not e.get("dead", false) and not str(e.get("role", "")) in ["drone", "turret"] and s.visible_at(e.p, 40.0):
			walk(e, e.p, "person")
	for a in s.fauna.beasts:
		if a.going and a.fly <= 0.0 and float(a.z) < 1.0 and not a.get("deep", false) and FEET.has(a.kind) and s.visible_at(a.p, 60.0):
			walk(a, a.p, a.kind, a.k)
	if s.pets != null:
		for a in s.pets.list:
			if s.visible_at(a.p, 40.0):
				walk(a, a.p, KEPT.get(a.kind, "dog"), 0.8 if a.kind == "ox" else 1.0)

var mine := {}
var suit := {}

## Somebody is at p now: the prints between there and where they left the last.
## who keeps "tk": [the last one, left or right].
func walk(who: Dictionary, p: Vector2, feet: String, k := 1.0):
	var tk: Array = who.get("tk", [])
	if tk.is_empty() or (tk[0] as Vector2).distance_to(p) > LOST:
		who["tk"] = [p, 1.0]
		return
	var stride: float = FEET[feet][2] * k
	var d: Vector2 = p - tk[0]
	while d.length() >= stride:
		tk[0] = (tk[0] as Vector2) + d.normalized() * stride
		tk[1] = -float(tk[1])
		press(tk[0], d.angle(), feet, float(tk[1]), k)
		d = p - tk[0]

func press(p: Vector2, a: float, feet: String, side: float, k := 1.0):
	var gr := ground(p)
	if gr.is_empty():
		return
	var storm: float = float(s.wx.strength) if str(s.wx.kind) != "" else 0.0
	_put(next, p, a, feet, side, k, gr, s.t, float(gr[2]) * lerpf(1.0, 0.2, storm))
	next = TRAILS + (next + 1 - TRAILS) % (MOST - TRAILS)

func _put(i: int, p: Vector2, a: float, feet: String, side: float, k: float, gr: Array, t: float, life: float):
	var f: Array = FEET[feet]
	p += Vector2.from_angle(a + PI * 0.5) * side * float(f[3]) * k * 0.5
	var size := 13.5 * float(f[1]) * k + 1.5
	multimesh.set_instance_transform_2d(i, Transform2D(0.0, Vector2(size, size), 0.0, (p / 0.75).floor() * 0.75))
	multimesh.set_instance_custom_data(i, Color(t, a, SHAPES.keys().find(f[0]), float(f[1]) * k))
	multimesh.set_instance_color(i, Color(minf(0.8, float(gr[0]) * float(f[4])), float(gr[1]), life, s.ground_lift(p)))
	made += 1

## An animals' path from a to b, worn by going there every day. False: no room,
## or it can't be walked.
func trail(a: Vector2, b: Vector2, feet: String, rng: RandomNumberGenerator, ok: Callable) -> bool:
	var stride: float = FEET[feet][2]
	var n := int(a.distance_to(b) / stride)
	if n < 4 or trails + n > TRAILS:
		return false
	var bow := (b - a).orthogonal() * rng.randf_range(-0.22, 0.22)
	var pts: Array = []
	for i in range(n + 1):
		var u := float(i) / n
		var p := a.lerp(b, u) + bow * sin(u * PI) + (b - a).normalized().orthogonal() * sin(u * 19.0) * 3.0
		if not ok.call(p, 5.0):
			return false
		pts.append(p)
	for i in range(n):
		var gr := ground(pts[i])
		if gr.is_empty() or rng.randf() < 0.12:          # here and there one is gone
			continue
		var worn := [float(gr[0]) * 0.8, float(gr[1]) * 0.8]
		_put(trails, pts[i], (pts[i + 1] - pts[i]).angle(), feet, 1.0 if i % 2 else -1.0, 1.0, worn, 0.0, OLD)
		trails += 1
	return true
