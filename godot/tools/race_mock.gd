extends "res://tools/city_tour.gd"
## Dev tool: a drone race drawn over a real city, for a first look.
##   xvfb-run -a godot --path godot -s res://tools/race_mock.gd -- out_dir city_terra all:213:100 ... nohud
## The course is LAP, in tiles of the whole city.

const Folk := preload("res://src/onfoot/folk.gd")
const LAP := [[196, 160], [200, 132], [207, 112], [218, 90], [240, 69], [272, 55], [311, 50], [350, 55], [382, 69], [404, 90], [415, 112], [424, 136], [420, 160], [390, 167], [311, 168], [230, 167]]
const PAINT := [Color("#e0631c"), Color("#1fa7a0"), Color("#d8c13a"), Color("#c43a6a")]
const FRAMES := ["needle", "wasp", "ray", "needle"]
const FLY := 34.0
const GAP := 14

var path := PackedVector2Array()
var hooked = null

func _way():
	var n := LAP.size()
	for i in range(n):
		var q := []
		for k in range(-1, 3):
			var a: Array = LAP[posmod(i + k, n)]
			q.append(Vector2(a[0], a[1]) * 24.0)
		for s in range(40):
			path.append(q[1].cubic_interpolate(q[2], q[0], q[3], s / 40.0))

func _process(dt: float) -> bool:
	var sc = game.sites.scene() if game.get("sites") != null else null
	if sc != null and sc != hooked and sc.get("vox") != null:
		hooked = sc
		if path.is_empty():
			_way()
		for i in range(4):
			sc.vox.set_tint(56 + i, PAINT[i])
		var was: Callable = sc.vox.draw_fn
		sc.vox.draw_fn = func(v):
			var p: Vector2 = sc.player.p
			if at >= 0:
				sc.player.p = sc._free_spot(p + Vector2(-125, -60))      # you watch from the quay
			was.call(v)
			sc.player.p = p
			race(sc, v)
	var done := super._process(dt)
	if sc != null and at >= 0 and at < stops.size() and not path.is_empty():
		if since == 1:
			sc.player.p = look()
		sc.hud.visible = not nohud
		sc.cam = look()
	return done

## The middle of the pack: the gate nearest the stop.
func look() -> Vector2:
	return path[_gate()] + Vector2(0, -20)

func _gate() -> int:
	var want := Vector2(float(stops[at][1]), float(stops[at][2])) * 24.0
	var best := 0
	for i in range(0, path.size(), GAP):
		if path[i].distance_squared_to(want) < path[best].distance_squared_to(want):
			best = i
	return best

func race(sc, v):
	if at < 0 or at >= stops.size():
		return
	var here := _gate()
	var n := path.size()
	for i in range(n):
		var p := path[i]
		if p.distance_to(path[here]) > 900.0:
			continue
		var a := (path[(i + 1) % n] - p).angle()
		if i % GAP == 0:
			var next: bool = i == (here + GAP) % n
			for h in ["n", "s"]:
				var side := Vector2(0, -34.0 if h == "n" else 34.0).rotated(a)      # the half that stands south goes over the drones
				v.put("vx_rd_gate_%s%s" % [h, "_on" if next else ""], p, a, 1.0, Color(56.0 / 255.0, 0, 0, 1), sc.ground_lift(p) + 6.0, p.y + side.y)
			v.add_light(p, 40.0, 130.0, Color(1.0, 0.7, 0.25) if next else Color(0.25, 0.8, 1.0), 0.9)
		elif i % 4 == 2:
			for s in [-1.0, 1.0]:
				var b: Vector2 = p + Vector2(0, 84.0 * s).rotated(a)
				v.put("vx_rd_buoy", b, 0.0, 0.8, Color(56.0 / 255.0, 0, 0, 1), sc.ground_lift(b), b.y)
	for i in range(4):
		var k := posmod(here + [4, 0, -4, -7][i], n)
		var a := (path[(k + 1) % n] - path[k]).angle()
		var p: Vector2 = path[k] + Vector2(0, [-16, 2, 18, -20][i]).rotated(a)
		var z: float = sc.ground_lift(p) + FLY
		v.put("vx_rd_%s_%d" % [FRAMES[i], i % 2], p, a + [0.1, -0.05, -0.12, 0.08][i], 1.0, Color((56.0 + i) / 255.0, 0, 0, 1), z, p.y)
		v.add_light(p - Vector2(14, 0).rotated(a), z, 46.0, Color(0.35, 0.75, 1.0), 1.0)
