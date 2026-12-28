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
const Stag := preload("res://src/planets/giants/stag_body.gd")
const Moon := preload("res://src/galaxy/deep/moon_body.gd")
const Levi := preload("res://src/galaxy/deep/levi_body.gd")
const Eel := preload("res://src/galaxy/deep/eel_body.gd")
const Naut := preload("res://src/galaxy/deep/naut_body.gd")
const Moth := preload("res://src/galaxy/deep/moth_body.gd")
const Eater := preload("res://src/galaxy/deep/eater_body.gd")
const Drinker := preload("res://src/galaxy/deep/drinker_body.gd")
const Ram := preload("res://src/galaxy/deep/ram_body.gd")
const Squat := preload("res://src/galaxy/deep/squat_body.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Bent := preload("res://src/art/bent.gd")
const DOWN := -100000.0

## Stands in for the layer everything is drawn on.
class Notes:
	const VOXEL := 1.5
	var view_tan := tan(deg_to_rad(42.0))
	var parts: Array = []
	var gild := 0.0
	var glass := false
	var starry := false
	var thick := 1.0                                       # bent models this much thicker: a wing is no thicker than a toy's cell
	var bends := false                                     # its bent models too (the ray cuts its own)
	var seen := {}
	func near(p: Vector3) -> float:
		return p.y + p.z
	func sprite(n: String):
		if not bends:
			return null
		if not seen.has(n):
			seen[n] = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % n))
		return seen[n]
	func add_light(_a, _b = 0, _c = 0, _d = 0, _e = 0, _f = 0):
		pass
	func put(_a, _b = 0, _c = 0, _d = 0, _e = 0, _f = 0, _g = 0, _h = 0):
		pass
	func put_limb(nm: String, at: Vector3, b: Basis, pivot: Vector3, k := 1.0, _flash := 0.0, _order = null, low := -INF, upto := INF, _x = 0, bent = [], _on = []):
		if not bent.is_empty():
			return slices(nm, at, b, pivot, k * VOXEL, int(bent[0]))
		note(nm, at, Basis(b.x * k * VOXEL, b.y * k * VOXEL, b.z * k * VOXEL), pivot, null, low, upto)
	## A bent model goes down in slices, each as straight as the one line of bent.gd's table it stands for.
	func slices(nm: String, at: Vector3, b: Basis, pivot: Vector3, k: float, row: int):
		var m: Dictionary = sprite(nm)
		var f := float(m.get("fine", 1.0))
		var e := row * Bent.WIDE * 4
		var a := Bent.data[e]
		var step := 1.0 / Bent.data[e + 1]
		var knot := func(i: int, j: int) -> float: return Bent.data[e + (Bent.HEAD + i) * 4 + j]
		for i in range(Bent.KNOTS - 1):
			var d: float = knot.call(i + 1, 0) - knot.call(i, 0)
			if d < 0.05:
				continue
			var mean := func(j: int) -> float: return (float(knot.call(i, j)) + float(knot.call(i + 1, j))) * 0.5
			var gain := func(j: int) -> float: return (float(knot.call(i + 1, j)) - float(knot.call(i, j))) / d
			var thin := clampf(1.0 / maxf(d / step, 1.0), 0.2, 1.0)
			var to := at + b * Vector3(mean.call(3), a - float(m.h) * 0.5 + step * (i + 0.5), mean.call(1)) * f * k
			var way := Basis((b.x + b.z * float(mean.call(2))) * k, (b.y * step / d + b.x * float(gain.call(3)) + b.z * float(gain.call(1))) * k, b.z / thin * k)
			var y := (float(mean.call(0)) - float(m.h) * 0.5) * f
			way.z *= thick
			note(nm, to, way, Vector3(pivot.x, y, pivot.z), [y - d * f * 0.65, y + d * f * 0.65])
	func note(nm: String, at: Vector3, b: Basis, pivot: Vector3, only = null, low := -INF, upto := INF):
		var l := func(q: Vector3): return [q.x, q.y, q.z]
		parts.append([nm, l.call(at), l.call(b.x), l.call(b.y), l.call(b.z), l.call(pivot), only, maxf(low, DOWN), minf(upto, -DOWN)])

func _initialize():
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[0])
	for kind in (a[1].split(",") if a.size() > 1 else PackedStringArray(["worm", "hill", "kraken", "ray", "spotted", "crab", "stilt", "stag", "moon", "nebula", "ring", "storm", "hole", "sun", "grave", "wound", "ram", "squat"])):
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

## Banking over its rocks, the stone one with its armed tail up. Its skin bends, so it goes down in slices.
func ray(v):
	var o := {"form": "stone", "yaw": deg_to_rad(52.0), "pitch": -0.10, "roll": -0.24, "ground": func(_p): return DOWN, "order": 0.0, "t": 1.0, "beat": 1.0, "veins": [[1, 1, 1], [1, 1, 1]], "grip": 0.42, "open": 0.12,
		"wings": [Ray.wing({"lift": 0.20, "curl": 0.62, "sweep": -14}), Ray.wing({"lift": 0.10, "curl": 0.50, "sweep": -14})], "tail": {"turn": 0.3, "lift": 0.8, "t": 1.0, "wave": 0.2, "aimed": 1.0, "aim": Vector3(-20, -30, 236)}, "p": Vector3(0, 0, 150)}
	skinned(v, o, 148.0)

## The spotted one gliding level over the crystals, a wing tip up, its long whip out behind.
func spotted(v):
	var o := {"form": "spotted", "yaw": deg_to_rad(118.0), "pitch": 0.10, "roll": 0.30, "ground": func(_p): return DOWN, "order": 0.0, "t": 2.0, "beat": 1.0, "veins": [[1, 1, 1], [1, 1, 1]], "grip": 0.0, "open": 0.05,
		"wings": [Ray.wing({"lift": 0.12, "curl": 0.55, "sweep": -10}), Ray.wing({"lift": 0.22, "curl": 0.70, "sweep": -10})], "tail": {"turn": -0.35, "lift": 0.35, "t": 2.0, "wave": 0.35}, "p": Vector3(0, 0, 150)}
	skinned(v, o, 158.0)

## The whole ray, its skin cut in slices as far out as it reaches.
func skinned(v, o: Dictionary, far: float):
	var form: Dictionary = Ray.form(o)
	Ray.settle(o)
	Ray.draw(v, o)
	v.parts = v.parts.filter(func(p): return not str(p[0]).ends_with("_skin"))
	var w := 2.0
	var y := -far
	while y < far:
		var m := y + w * 0.5
		var at: Vector3 = Ray.at(o, Vector3(0, m, 0))
		var x := (Ray.at(o, Vector3(20, m, 0)) - Ray.at(o, Vector3(-20, m, 0))) / 40.0
		var d := (Ray.at(o, Vector3(0, minf(m + 1.0, far), 0)) - Ray.at(o, Vector3(0, m - 1.0, 0))) / 2.0
		v.note(str(form.models) + "skin", at, Basis(x, d, x.cross(d).normalized() * Ray.VOX), Vector3(-float(form.fore), m, float(form.mid)), [m - w * 0.7, m + w * 0.7])
		y += w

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

## Standing in its flowers, head up and turned to you, a forefoot lifted.
func stag(v):
	var o := {"at": Vector3.ZERO, "yaw": deg_to_rad(14.0), "turn": 0.95, "rake": 0.55, "t": 0.3, "nod": -0.22, "tilt": 0.12}
	var way := Stag.axes(float(o.yaw))
	for x in Stag.pose(o).parts:
		var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/%s.json" % (Stag.N + str(x[0]))))
		var big := 1.25 if x[0] in ["cannon", "hock", "hoof"] else 1.0         # a toy's legs are no thinner than its cells
		v.put_limb(Stag.N + str(x[0]), Stag.world(o, x[1]), way * (x[2] as Basis), Vector3(m.root[0], m.root[1], m.root[2]), big)

# ------------------------------------------------- the eight giants of space

## Up out of its moon, over and round to look at you, its tail out behind it.
func moon(v):
	var pts := [Vector3(96, 150, 208), Vector3(66, 74, 284), Vector3(0, 0, 300), Vector3(-72, -40, 214), Vector3(-104, -50, 80), Vector3(-104, -50, -120)]
	Moon.draw(v, Worm.curve(pts), {"head": 1.15, "open": 1.0, "crown": 1.0, "look": Vector3(0.42, 0.90, -0.10).normalized(), "sore": {3: true, 6: true, 9: true}, "tail": false})
	var end := [Vector3(150, -90, -150), Vector3(158, -86, -10), Vector3(190, -70, 100), Vector3(250, -50, 170), Vector3(310, -20, 230)]
	Moon.draw(v, Worm.curve(end), {"mouth": false, "n": 9, "tail": true})

## Risen out of the cloud, its fins wide, its back breaking the cloud behind it.
func nebula(v):
	var pts := [Vector3(-60, 150, 196), Vector3(-72, 60, 250), Vector3(-58, -40, 214), Vector3(-10, -90, 110), Vector3(60, -100, -10), Vector3(130, -90, -70), Vector3(200, -60, -10), Vector3(236, 0, 70), Vector3(236, 80, 90), Vector3(200, 150, 20), Vector3(170, 190, -80)]
	Levi.draw(v, Worm.curve(pts), {"look": Vector3(0.16, 0.97, -0.16).normalized(), "open": 0.55, "spread": 1.0, "flap": 0.5, "t": 1.4, "sway": -0.5, "sore": {2: true, 6: true, 10: true, 14: true}, "tail": false})
	v.parts = v.parts.filter(func(p): return not (str(p[0]).ends_with("_feel") or str(p[0]).ends_with("_bead")) or absf(p[1][0] - 62.0) < 280.0)     # a toy's feelers are no longer than its stand

## In a coil through the ice of its ring, half its crust broken off.
func ring(v):
	var pts: Array = [Vector3(-150, 176, 176), Vector3(-60, 170, 200)]
	for i in range(5):
		var a := 1.0 - i * 0.62
		pts.append(Vector3(cos(a) * 205, sin(a) * 150, 206 - i * 6 + 62.0 * smoothstep(1.0, 3.5, i)))
	pts.append_array([Vector3(-84, -120, 220), Vector3(-132, -96, 212), Vector3(-164, -80, 232), Vector3(-178, -72, 268)])      # and a flick at the end
	var line: PackedVector3Array = Worm.curve(pts)
	var front := 8                                         # lengths as thick as in its fight; the rest thin out to the tail
	Eel.draw(v, line, {"look": Vector3(-0.80, 0.58, -0.12).normalized(), "open": 0.9, "flare": 0.8, "skin": PackedStringArray(["p", "p", "o", "p", "p", "o", "p", "p"]), "t": 0.6, "up": Vector3(0, -0.25, 1), "n": front})
	eel_end(v, line, front, Vector3(0, -0.25, 1))

## The rest of the eel, thinner with every length: whole, it is forty-six
## lengths long, and a stand has room for half of them.
func eel_end(v, line: PackedVector3Array, from: int, up: Vector3):
	var far := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		far.append(far[-1] + line[i - 1].distance_to(line[i]))
	var x := Eel.along(from)
	var start := x
	var i := from
	while x < far[-1]:
		var k := clampi(far.bsearch(x), 1, line.size() - 1)
		var p := line[k - 1].lerp(line[k], (x - far[k - 1]) / maxf(0.01, far[k] - far[k - 1]))
		var w := Limbs.aim((line[maxi(k - 2, 0)] - line[mini(k + 1, line.size() - 1)]).normalized(), up)
		var g := lerpf(Eel.girth(from), 0.22, pow((x - start) / (far[-1] - start), 0.72))
		var s := Eel.SIZE * g
		var ice := i in [11, 12, 13, 17, 18]
		x += Eel.GAP * g * 0.92
		if x >= far[-1]:
			v.put_limb(Eel.N + "tail_h", p, w, Vector3(38, 0, 35), Eel.SIZE * 0.75)
			break
		v.put_limb(Eel.N + "ring_%s%d" % ["c" if ice else "o" if i in [9, 15] else "p", i % 2], p, w, Vector3(0, 0, Eel.AXIS), s)
		for sd: float in [1.0, -1.0]:
			var b := w if sd > 0.0 else Basis(w.x, -w.y, -w.z)
			v.put_limb(Eel.N + "sail_%s%d" % ["c" if ice else "h", i % 2], p + b.z * 29.0 * Eel.VOX * s, b, Vector3(0, 0, 3), s * (1.1 if sd > 0.0 else 0.8))
		i += 1

## Banking over the eye of its storm.
func storm(v):
	var o := {"form": "cloud", "yaw": deg_to_rad(66.0), "pitch": -0.42, "roll": -0.12, "ground": func(_p): return DOWN, "order": 0.0, "t": 1.0, "beat": 1.0, "veins": [[1, 1, 1], [1, 1, 1]], "grip": 0.0, "open": 0.0,
		"wings": [Ray.wing({"lift": 0.14, "curl": 0.38, "sweep": -10}), Ray.wing({"lift": 0.16, "curl": 0.34, "sweep": -10})], "tail": {"turn": 0.35, "lift": 0.30, "t": 1.0, "wave": 0.4}, "p": Vector3(0, 0, 186)}
	skinned(v, o, 158.0)

## Its shell on edge, so you see down its rooms, its arms out over the hole.
func hole(v):
	v.bends = true
	var x := Vector3(-0.86, 0.50, -0.10).normalized()
	var z := Vector3(0.42, 0.72, 0.56)
	z = (z - x * z.dot(x)).normalized()
	var o := {"p": Vector3(30, -40, 214), "way": Basis(x, z.cross(x), z), "scale": 0.8, "tuck": 0.0, "flare": 0.75, "claw": 0.25, "live": 1.0, "t": 2.0, "lit": [1, 1, 1, 1, 1, 1, 1, 1, 1], "heart": 1.0}
	o.arms = range(Naut.ARMS).map(func(i): return Naut.arm_line(o, i, 2.0))
	o.longs = [Naut.long_line(o, 1.0, 2.0), Naut.long_line(o, -1.0, 2.0)]
	Naut.draw(v, o)

## Over the face of its star, all six eyes open.
func sun(v):
	v.bends = true
	v.thick = 2.2
	var way := Limbs.aim(Vector3(0.20, 0.90, -0.40).normalized(), Vector3(0, 0.40, 0.92))
	var o := {"p": Vector3(0, 0, 200), "way": way, "look": Limbs.aim(Vector3(0.14, 0.95, -0.22).normalized(), Vector3(0, 0.25, 1)), "scale": 1.0, "t": 0.7, "bend": Vector2(0.2, 0.1), "alert": 0.6, "grab": 0.1, "eyes": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0], "see": Vector3(60, 900, 100),
		"wings": {"fore": [Moth.wing({"lift": 0.42, "curl": -0.20, "fan": 0.10}), Moth.wing({"lift": 0.42, "curl": -0.20, "fan": 0.10})], "hind": [Moth.wing({"lift": 0.22, "curl": -0.24, "fan": -0.05}), Moth.wing({"lift": 0.22, "curl": -0.24, "fan": -0.05})]}}
	Moth.draw(v, o)

## Over its graveyard, a wreck in each of two arms and the last one in its stomach.
func grave(v):
	v.bends = true
	var o := {"p": Vector3(0, 0, 372), "way": Eater.frame(Vector3(0.16, -0.30, 0.94).normalized()), "scale": 0.8, "sq": 0.1, "t": 1.0, "ship": 0.0, "arms": [], "lobes": [{"on": true}, {"on": true}]}
	var tips := [Vector3(-190, 120, 150), Vector3(160, 160, 90), Vector3(-230, 10, 40), Vector3(240, 40, 180), Vector3(-120, -120, 30), Vector3(170, -110, 40)]
	for i in range(Eater.ARMS):
		o.arms.append({"line": Eater.arm(o, i, tips[i]), "hulk": {}})
	Eater.hang(o, Vector3.ZERO)
	Eater.draw(v, o)

## Sat on a moon it has cracked open, full to the brim.
func wound(v):
	v.bends = true
	var o := {"p": Vector3(0, 0, 300), "way": Eater.frame(Drinker.axis(0.05, 0.16)), "scale": 0.78, "sq": 0.0, "t": 1.0, "fill": 0.72, "glow": 0.3, "arms": [], "crown": []}
	for i in range(Drinker.PLATES):
		o.crown.append(0.18 + 0.12 * sin(i * 2.3))
	var feet := [Vector3(-120, 130, 0), Vector3(120, 140, 0), Vector3(-215, 20, 0), Vector3(215, 30, 0), Vector3(-130, -120, 0), Vector3(140, -110, 0)]
	for i in range(Drinker.ARMS):
		o.arms.append({"line": Drinker.arm(o, i, feet[i] + Vector3(0, 0, -30), 0.8), "gulps": [0.35 + 0.1 * i] if i < 4 else []})
	Drinker.draw(v, o)

## Over the wrecks in one long leap, its back and its stars to you, its brow to the front and its flukes round behind.
func ram(v):
	var c := Curve3D.new()
	c.bake_interval = 6.0
	var pts := [Vector3(345, 190, 165), Vector3(262, 100, 225), Vector3(115, 15, 285), Vector3(-60, -45, 280), Vector3(-210, -45, 190), Vector3(-305, -5, 150), Vector3(-355, 85, 125)]
	for i in range(pts.size()):
		var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - pts[maxi(i - 1, 0)]) / 6.0
		c.add_point(pts[i], -t, t)
	var line := PackedVector3Array()
	for i in range(80):
		line.append(c.sample_baked(minf(i * 20.0, c.get_baked_length() - 0.1)) + ((pts[-1] - pts[-2]) as Vector3).normalized() * maxf(i * 20.0 - c.get_baked_length(), 0.0))
	var f := Ram.frames(line, 20.0, Vector2(-0.30, -0.25))
	Ram.draw(v, f, {"jaw": 0.25, "veins": range(6).map(func(_i): return {"on": true}), "fins": [0.15, 0.15], "sweep": 0.35, "tail": 0.0, "lines": []})

## Up on its legs with the old ship reared behind it, the big claw held out.
func squat(v):
	var yaw := deg_to_rad(66.0)
	var w := Limbs.aim(Vector3(cos(yaw), sin(yaw), 0.12), Vector3(0, 0, 1))
	var at := Vector3(0, 0, 138)
	var d := Vector3(0.12, 0.36, -0.92).normalized()
	var hull := [at - d * Squat.NECK * Squat.U * 0.8 + Vector3(0, 0, 14), Limbs.aim(d, Vector3(0, 1, 0.3))]
	var feet: Array = range(4).map(func(i):
		var f := Vector2(at.x, at.y) + Vector2([90.0, -110.0][i % 2], 250.0 if i < 2 else -250.0).rotated(yaw)
		return Vector3(f.x, f.y, 0))
	var out := func(q: Vector3) -> Vector3: return at + w.x * q.x + w.y * q.y + w.z * q.z
	var claws := [[out.call(Vector3(214, 150, 20)), (w.x - w.y * 0.35 + w.z * 0.15).normalized(), w.z, 1.0], [out.call(Vector3(206, -150, 24)), (w.x + w.y * 0.3 + w.z * 0.15).normalized(), w.z, 1.0]]
	Squat.draw(v, {"at": at, "way": w, "hull": hull, "guns": [], "tail": [], "feet": feet, "claws": claws, "spots": [1, 1, 1, 1, 0, 0], "swell": 1.0, "hot": [0, 0, 0, 0, 0, 0], "feel": [], "eyes": Vector2.ZERO})
