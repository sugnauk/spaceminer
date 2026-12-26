extends "res://src/galaxy/deep/graves.gd"
## The violet cloud the Chain hangs in (galaxy/deep/deep.gd): the gas of the wreck
## field (shaders/graves.gdshader) in other colours, clear within its ring and
## heaped up outside it. No wrecks: only small stones adrift under you.

const LOOK := {"deep_a": Vector3(0.026, 0.018, 0.066), "deep_b": Vector3(0.096, 0.064, 0.225), "gas_a": Vector3(0.082, 0.050, 0.190), "gas_b": Vector3(0.200, 0.120, 0.420), "gas_c": Vector3(0.400, 0.260, 0.720),
	"glow": Vector3(0.80, 0.24, 0.95), "clear_r": 720.0}

func _init(name_: String, o: Vector2):
	super(name_, o)
	big = []
	view = Rect2(-1700, -1500, 3400, 3000)
	rect = view
	night = Color(0.022, 0.016, 0.052)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.80, 0.72, 1.0), "rim_col": Color(0.62, 0.42, 1.0), "amb_col": Color(0.20, 0.17, 0.34), "fill_col": Color(0.50, 0.42, 0.68)}

func nodes(name_: String) -> Dictionary:
	var out := super(name_)
	var m: ShaderMaterial = made[0].material
	for k in LOOK:
		m.set_shader_parameter(k, LOOK[k])
	return out

## Its own body is the wall (chain.gd), so here only the far edge is.
func clear(p: Vector2, _r := EDGE) -> Array:
	return [p.limit_length(1500.0), Vector2.ZERO]
