extends SceneTree
## Dev tool: poses each giant with the code that draws it in its fight, and
## writes down which part went where, for art/voxel/pipeline/trophies.py to
## make its toy figure from. Nothing is drawn, so it needs no screen:
##   godot --headless --path godot -s res://tools/trophy_pose.gd -- out_dir [kind,kind...]
## A file a kind: {"parts": [[model, place, x axis, y axis, z axis, pivot,
## [low y, high y] of the model or null, the height it is buried to, the last x of it drawn], ...]}.
## Axes are as long as the part is big. A new giant needs a func here with its name.

const Voxel := preload("res://src/art/voxel.gd")
const Worm := preload("res://src/planets/giants/worm_body.gd")
const Hill := preload("res://src/planets/giants/hill_body.gd")
const Kraken := preload("res://src/planets/giants/kraken_body.gd")
const Ray := preload("res://src/planets/giants/ray_body.gd")
const Crab := preload("res://src/planets/giants/crab_body.gd")
const Stilt := preload("res://src/planets/giants/stilt_body.gd")
const DOWN := -100000.0

## Stands in for the layer everything is drawn on.
class Notes:
	const VOXEL := 1.5
	var view_tan := tan(deg_to_rad(42.0))
	var parts: Array = []
	func near(p: Vector3) -> float:
		return p.y + p.z
	func sprite(_n: String):
		return null
	func add_light(_a, _b = 0, _c = 0, _d = 0, _e = 0, _f = 0):
		pass
	func put(_a, _b = 0, _c = 0, _d = 0, _e = 0, _f = 0, _g = 0, _h = 0):
		pass
	func put_limb(nm: String, at: Vector3, b: Basis, pivot: Vector3, k := 1.0, _flash := 0.0, _order := 0.0, low := -INF, upto := INF, _x = 0, _bent = []):
		note(nm, at, Basis(b.x * k * VOXEL, b.y * k * VOXEL, b.z * k * VOXEL), pivot, null, low, upto)
	func note(nm: String, at: Vector3, b: Basis, pivot: Vector3, only = null, low := -INF, upto := INF):
		var l := func(q: Vector3): return [q.x, q.y, q.z]
		parts.append([nm, l.call(at), l.call(b.x), l.call(b.y), l.call(b.z), l.call(pivot), only, maxf(low, DOWN), minf(upto, -DOWN)])

func _initialize():
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	for kind in (a[1].split(",") if a.size() > 1 else PackedStringArray(["worm", "hill", "kraken", "ray", "crab", "stilt"])):
		var v := Notes.new()
		call(kind, v)
		var f := FileAccess.open(a[0].path_join(kind + ".json"), FileAccess.WRITE)
		f.store_string(JSON.stringify({"parts": v.parts}))
		print(kind, " ", v.parts.size(), " parts")
	quit()

func flat(_p) -> float:
	return 0.0

## Reared up out of the sand, its tail breaking out behind it.
func worm(v):
	var pts := [Vector3(92, 78, 222), Vector3(48, 44, 252), Vector3(2, 4, 222), Vector3(-14, -20, 125), Vector3(-6, -20, 20), Vector3(5, -10, -90)]
	Worm.draw(v, Worm.curve(pts), {"ground": flat, "head": Vector2(0.6, 0.8), "n": 22, "open": 0.62, "crown": 0.85, "look": Vector3(0.62, 0.77, -0.06).normalized()})
	var end := [Vector3(-95, 48, -110), Vector3(-112, 50, 0), Vector3(-140, 40, 85), Vector3(-150, 10, 165), Vector3(-138, -20, 235)]
	Worm.draw(v, Worm.curve(end), {"ground": flat, "head": Vector2(0.8, -0.5), "n": 16, "mouth": false, "tail": true, "fan": 0.9, "scale": 0.72})

func hill(v):
	var yaw := deg_to_rad(38.0)
	var f := Vector3(cos(yaw), sin(yaw), 0)
	var side := Vector3(-f.y, f.x, 0)
	var q := {"at": Vector3.ZERO, "way": Hill.axes(yaw, 0.03), "lift": Hill.STAND, "ground": flat, "order": 0.0, "stones": [true, true, true, true, true], "trees": [true, true, true, true, true], "sway": 0.0}
	q.feet = range(4).map(func(k): return Hill.home(q, k, flat))
	q.feet[0] += f * 30.0
	q.feet[3] += f * 22.0
	q.feet[1] -= f * 22.0
	q.turn = [yaw + 0.12, yaw - 0.12, yaw + 0.2, yaw - 0.2]
	q.head = Hill.point(q, Vector3(122, 6, 60))
	q.look = f + side * 0.35 + Vector3(0, 0, -0.16)
	q.open = 0.45
	q.skull = 1.2                                      # a toy's head is a little big for it
	q.tail = Hill.hang(q, 0.5)
	Hill.draw(v, q)

func kraken(v):
	var f := Vector3(0.42, 0.90, 0).normalized()
	var side := Vector3(-f.y, f.x, 0)
	var hd := Vector3(0, 10, 120)
	var q := {"head": hd, "look": f + Vector3(0, 0, -0.22), "ground": flat, "order": 0.0, "aim": hd + f * 500.0 + Vector3(0, 0, 60), "flap": 0.35, "open": 0.35, "frown": 0.8, "shut": 0.3,
		"body": [hd - f * 70.0 + Vector3(0, 0, 60), hd - f * 95.0 + Vector3(0, 0, 160), hd - f * 80.0 + Vector3(0, 0, 330)]}
	Kraken.draw(v, q)
	for i in range(8):
		var a := (i - 3.5) * 0.72
		var way := f * cos(a) + side * sin(a)
		var big := 0.74 if absf(i - 3.5) > 1.0 else 0.62
		var up: bool = i in [1, 6]
		Kraken.draw_arm(v, Kraken.arm(Vector3(hd.x, hd.y, 62) + way * 26.0, {"bear": atan2(way.y, way.x), "pitch": [34.0, 40.0, 78.0, 96.0, 60.0, -40.0] if up else [-20.0, -34.0, -4.0, 2.0, 22.0, 80.0],
			"turn": [0.0, 0.1, 0.35 * signf(i - 3.5), 0.9 * signf(i - 3.5), 1.7 * signf(i - 3.5)], "wave": 0.5, "t": i * 1.3, "big": big, "links": 13, "ground": flat, "rest": 0.0}), {"ground": flat})

## Banking over its rocks. Its skin and scoops bend, so they go down in slices.
func ray(v):
	var o := {"yaw": deg_to_rad(52.0), "pitch": -0.10, "roll": -0.24, "ground": func(_p): return DOWN, "order": 0.0, "t": 1.0, "beat": 1.0, "veins": [[1, 1, 1], [1, 1, 1]], "grip": 0.42, "open": 0.12,
		"wings": [Ray.wing({"lift": 0.20, "curl": 0.62, "sweep": -14}), Ray.wing({"lift": 0.10, "curl": 0.50, "sweep": -14})], "tail": {"turn": 0.95, "late": 0.4, "lift": 0.55, "t": 1.0, "wave": 0.35}, "p": Vector3(0, 0, 150)}
	Ray.settle(o)
	Ray.draw(v, o)
	v.parts = v.parts.filter(func(p): return not str(p[0]).ends_with("_skin") and not str(p[0]).ends_with("_horn"))
	var w := 2.0
	var y := -164.0
	while y < 164.0:
		var m := y + w * 0.5
		var at: Vector3 = Ray.at(o, Vector3(0, m, 0))
		var x := (Ray.at(o, Vector3(20, m, 0)) - Ray.at(o, Vector3(-20, m, 0))) / 40.0
		var d := (Ray.at(o, Vector3(0, minf(m + 1.0, 164.0), 0)) - Ray.at(o, Vector3(0, m - 1.0, 0))) / 2.0
		v.note("vx_gb_ray_skin", at, Basis(x, d, x.cross(d).normalized() * Ray.VOX), Vector3(-Ray.FORMS.storm.fore, m, Ray.FORMS.storm.mid), [m - w * 0.7, m + w * 0.7])
		y += w
	for s in [-1.0, 1.0]:
		var l: Array = Ray.scoop(o.grip, s)[0]
		for i in range(Ray.SCOOP):
			for h in range(2):
				var u := (i + 0.25 + 0.5 * h) / Ray.SCOOP
				var p: Vector3 = (l[i] as Vector3).lerp(l[i + 1], 0.25 + 0.5 * h)
				var ahead := ((l[mini(i + 1 + h, Ray.SCOOP)] as Vector3) - (l[maxi(i - 1 + h, 0)] as Vector3)).normalized()
				var up := ahead.cross(Vector3(0, 0, 1).cross(ahead)).normalized()
				var b: Basis = (o.w as Basis) * Basis(ahead.cross(up), ahead, up)
				var c: Vector3 = Ray.at(o, Ray.HORN * Vector3(1, s, 1)) + (o.w as Basis) * p * Ray.VOX
				var my := -32.0 + 64.0 * u
				v.note("vx_gb_ray_horn", c, Basis(b.x * Ray.VOX, b.y * Ray.VOX, b.z * Ray.VOX), Vector3(0, my, Ray.SCOOP_MID), [my - 1.8, my + 1.8])

## Its back open and burning, legs planted wide, the crusher raised, the cutter low in front.
func crab(v):
	var yaw := deg_to_rad(74.0)
	var o := {"at": Vector3(0, 0, Crab.STAND * Crab.VOX), "way": Crab.axes(yaw, 0.06), "feet": [], "ground": flat, "order": 0.0, "mouth": 0.3, "petal": [0.85, 0.95, 1.0, 1.0, 0.95], "core": 1.0,
		"claw": [[Vector3(58, 128, 40), Vector3(-0.34, 0.34, 0.86), 0.35, 1.0], [Vector3(100, -98, 0), Vector3(0.42, 0.88, 0.0), 0.0, 0.7]], "eyes": [Vector2(0.1, 0.0), Vector2(-0.1, 0.1)]}
	for i in range(Crab.LEGS):
		var h := Crab.home(Vector2.ZERO, yaw, i, 1.04)
		o.feet.append(Vector3(h.x, h.y, 0))
	Crab.draw(v, o)
	for p in v.parts:                                  # a toy's eyes are a little big for it
		if str(p[0]).ends_with("_stalk"):
			for a in [2, 3, 4]:
				p[a] = p[a].map(func(q): return q * 1.6)

## Awake over a clearing, one front leg lifted to strike.
func stilt(v):
	var yaw := deg_to_rad(82.0)
	var f := Vector3(cos(yaw), sin(yaw), 0)
	var side := Vector3(-f.y, f.x, 0)
	var o := {"at": Vector3(0, 0, Stilt.STAND * Stilt.VOX * 1.18), "way": Stilt.axes(yaw, 0.04), "feet": [], "lean": [], "turn": [0, 0, 0, 0, 0, 0, 0, 0], "sunk": [0, 0, 0, 0, 0, 0, 0, 0], "ground": flat, "order": 0.0, "lost": {}, "bare": 0.3}
	for i in range(Stilt.LEGS):
		var h := Stilt.home(Vector2.ZERO, yaw, i, 1.0)
		o.feet.append(Vector3(h.x, h.y, 0))
		o.lean.append(Vector3.ZERO)
	o.feet[1] += f * 40.0 + side * 30.0 * signf((o.feet[1] as Vector3).dot(side)) + Vector3(0, 0, 150)
	o.lean[1] = f * 0.5 + Vector3(0, 0, 0.6)
	o.head = Stilt.point(o, Vector3(33, 0, 0))
	o.look = f + Vector3(0, 0, -0.25)
	Stilt.draw(v, o)
	for p in v.parts:                                  # a toy's face is a little big for it
		if str(p[0]).ends_with("_head"):
			for a in [2, 3, 4]:
				p[a] = p[a].map(func(q): return q * 1.4)
