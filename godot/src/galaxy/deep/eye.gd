extends "res://src/galaxy/deep/sea.gd"
## The eye of the storm the Storm cloud ray lives in (galaxy/deep/deep.gd): the
## cloud of sea.gd in other colours, far lower under you and always going round,
## with a hole in the middle of it and walls of it all about. No picture: only
## maps (eye.json, from art/voxel/pipeline/storm_eye.py).

const LOW := -240.0               # its face, under the ships
const TURN := 0.040               # how fast it goes round, radians a second
const LOOK := {"deep": Color(0.016, 0.034, 0.052), "low": Color(0.036, 0.064, 0.090), "mid": Color(0.118, 0.172, 0.222), "crown": Color(0.47, 0.57, 0.64), "moon": Color(0.46, 0.58, 0.62)}

var turned := 0.0
var hole := 0.55                  # how open its middle is, 0..1

func _init(name: String, o: Vector2):
	super(name, o)
	night = Color(0.012, 0.024, 0.036)
	view = Rect2(-3950, -1300, 5550, 2700)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.72, 0.84, 0.92), "rim_col": Color(0.42, 0.62, 0.80), "amb_col": Color(0.16, 0.20, 0.27), "fill_col": Color(0.36, 0.44, 0.54)}

func nodes(name: String) -> Dictionary:
	var out := super(name)
	for n in cloud:
		n.material.set_shader_parameter("sea", LOW)
		for k in LOOK:
			n.material.set_shader_parameter(k, Vector3(LOOK[k].r, LOOK[k].g, LOOK[k].b))
	return out

func light():
	turned = fposmod(t * TURN, TAU)
	whirl = Vector4(0, 0, 420.0, hole)
	for n in cloud:
		n.material.set_shader_parameter("turned", turned)
	super()
