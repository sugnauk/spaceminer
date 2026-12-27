extends "res://src/galaxy/deep/sea.gd"
## The eye of the storm the Storm cloud ray lives in (galaxy/deep/deep.gd): the
## cloud of sea.gd in other colours, far lower under you and always going round,
## with a hole in the middle of it and walls of it all about. No picture: only
## maps (eye.json, from art/voxel/pipeline/storm_eye.py).

const LOW := -240.0               # its face, under the ships
const TURN := 0.040               # how fast it goes round, radians a second
const LOOK := {"deep": Color(0.016, 0.034, 0.052), "low": Color(0.036, 0.064, 0.090), "mid": Color(0.118, 0.172, 0.222), "crown": Color(0.47, 0.57, 0.64), "moon": Color(0.46, 0.58, 0.62)}

## What the storm caught and carries round with it.
const CAUGHT := [["vx_ww_haul_bow_p0", Vector2(-560, -330), LOW + 40.0, 1.0], ["vx_ww_haul_stern_p0", Vector2(-690, 210), LOW + 20.0, 1.0], ["vx_dp_worm_rock_1", Vector2(430, -480), LOW + 10.0, 2.2],
	["vx_dp_worm_rock_0", Vector2(640, 330), LOW, 1.7], ["vx_ww_war_mid_p0", Vector2(100, 600), LOW + 30.0, 1.0], ["vx_ww_barge_rack", Vector2(840, -210), LOW + 60.0, 1.0]]

var turned := 0.0
var hole := 0.55                  # how open its middle is, 0..1

func _init(name: String, o: Vector2):
	super(name, o)
	night = Color(0.012, 0.024, 0.036)
	view = Rect2(-3950, -1300, 5550, 2700)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.72, 0.84, 0.92), "rim_col": Color(0.42, 0.62, 0.80), "amb_col": Color(0.16, 0.20, 0.27), "fill_col": Color(0.36, 0.44, 0.54)}
	_strew(CAUGHT, Rect2(-1500, -1100, 3000, 2200), 110, Vector2(LOW + 20.0, -45.0))
	for q in loose:                    # nothing right over the hole
		if (q.p as Vector2).length() < 300.0:
			q.p = (q.p as Vector2).normalized() * 300.0 + (q.p as Vector2)

func nodes(name: String) -> Dictionary:
	var out := super(name)
	for n in cloud:
		n.material.set_shader_parameter("sea", LOW)
		for k in LOOK:
			n.material.set_shader_parameter(k, Vector3(LOOK[k].r, LOOK[k].g, LOOK[k].b))
	return out

## All of it goes round with the cloud.
func adrift(q: Dictionary) -> Vector3:
	var p := super(q)
	var o := Vector2(p.x, p.y).rotated(t * TURN)
	return Vector3(o.x, o.y, p.z)

func light():
	turned = fposmod(t * TURN, TAU)
	whirl = Vector4(0, 0, 420.0, hole)
	for n in cloud:
		n.material.set_shader_parameter("turned", turned)
	super()
