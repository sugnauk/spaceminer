extends Node2D
## Moons in space (v0.29 planet landings): each landable moon of the current
## planet, drawn as a voxel body by the same shader and sun as the ships,
## stations and asteroids (model from art/voxel/pipeline/moons.py). It sits a
## little below the ring plane: it drifts with the camera at PARALLAX, so it
## reads as further away than the rocks, and it draws behind them.
## Visual only; positions come from g.landing (moon_pos).

const Voxel = preload("res://src/art/voxel.gd")
const PARALLAX := 0.05
const MAX_TAN := 0.95        # the moon is tall (172 voxels): keep its rays inside the shader's march

var g
var vox

func _init(game):
	g = game
	name = "MoonView"
	show_behind_parent = true
	vox = Voxel.new(null)
	vox.draw_fn = draw_moons
	# regolith greys instead of the planet's rock tone, smooth light bands
	vox.material.set_shader_parameter("rock_tint", Color(0.93, 0.95, 1.0))
	vox.material.set_shader_parameter("bands", 28.0)
	vox.material.set_shader_parameter("grain", 0.07)
	vox.material.set_shader_parameter("rim_col", Color(0.75, 0.55, 0.4))
	add_child(vox)

func _process(_dt: float):
	if g.S.is_empty() or g.get("landing") == null:
		return
	var any := not moons_here().is_empty()
	visible = any
	if any:
		vox.view_tan = minf(tan(acos(clampf(g.tilt_sy(), 0.05, 1.0))), MAX_TAN)
		vox.queue_redraw()

func moons_here() -> Array:
	var wi := int(g.S.current)
	return g.landing.bodies(wi).filter(func(b): return b.kind == "moon")

## Where the moon appears: its position pulled toward the camera by its depth.
func shown_at(p: Vector2) -> Vector2:
	var cam: Vector2 = g.camera.position if g.camera else Vector2.ZERO
	var f: float = PARALLAX * (1.0 - float(g.tilt))
	return p * (1.0 - f) + cam * f

func draw_moons(v):
	var wi := int(g.S.current)
	for b in moons_here():
		var m: Dictionary = g.landing.moon(b.key)
		var p: Vector2 = shown_at(g.landing.moon_pos(m, wi))
		var r: float = g.landing.moon_radius(m)
		if not g.drawer.visible(p, r * 1.6):
			continue
		v.put(str(m.get("model", "vx_moon_" + str(m.key))), p, 0.0, float(m.get("scale", 3.2)), Color(0, 0, 0, 1), 0.0, -1.0e9)
