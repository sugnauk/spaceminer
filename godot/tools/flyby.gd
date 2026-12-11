extends SceneTree
## Dev tool: a scripted camera flyby for judging the backdrop in motion.
## godot --path . -s tools/flyby.gd --write-movie out.avi --fixed-fps 30
## Pans along the ring toward the planet while zooming out to the orbital
## view and back in, so parallax and the planet's voxel relief are visible.

var game: Node
var t := 0.0
const LEN := 20.0

func _initialize():
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	game = main if main.get("S") != null else main.get_child(0)

func key_zoom(x: float) -> float:
	# (time, zoom) keys, eased between
	var keys := [[0.0, 0.7], [3.0, 0.55], [7.0, 0.25], [11.0, 0.12], [13.5, 0.09], [16.0, 0.2], [20.0, 0.35]]
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if x <= b[0]:
			var f := (x - float(a[0])) / (float(b[0]) - float(a[0]))
			f = f * f * (3.0 - 2.0 * f)
			return lerpf(a[1], b[1], f)
	return keys[-1][1]

func _process(dt: float) -> bool:
	t += dt
	if game == null or game.get("S") == null:
		return false
	var S = game.S
	var c: Vector2 = game.rocks.ring(int(S.current)).c
	# sweep along the ring from lower left, then up toward the planet
	var ang := lerpf(PI * 0.72, PI * 0.28, clampf(t / LEN, 0.0, 1.0))
	var rad := lerpf(1.0, 0.82, clampf(t / 8.0, 0.0, 1.0))
	var ring_r: float = game.rocks.ring(int(S.current)).r
	var p := c + Vector2.from_angle(ang) * ring_r * rad
	S.velocity = (p - S.player) / maxf(dt, 0.001)
	S.player = p
	S.fuel = 999.0
	game.save_t = 0.0   # never autosave a scripted run
	game.zoom_target = key_zoom(t)
	return t > LEN
