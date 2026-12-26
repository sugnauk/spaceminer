extends "res://src/galaxy/deep/hollow.gd"
## The edge of a black hole, where the Black hole nautilus floats
## (galaxy/deep/deep.gd). There is no rock you could hit and no picture: the hole and all
## that goes round it is live (shaders/black_hole.gdshader), with the hole in the
## middle of everything. On the way in it is small and ahead of you (`far` under
## 1, `mid`); nautilus.gd brings it nearer. `stones` are loose rocks you can hit,
## `belt` those that only go round and down.

const HOLE := 150.0               # its own radius: nothing comes back from there
const HOT := 222.0                # nearer than this it burns you
const OUT := 1080.0               # as far out as you can fly, once you are here
const ROCK_R := [62.0, 42.0, 27.0, 16.0]      # vx_dp_worm_rock_<n>, half as wide as it is

var far := 1.0
var mid := Vector2.ZERO
var flare := 0.0                  # it has just swallowed something
var surge := 0.0                  # it pulls harder than it did
var waves: Array = []             # {r, wide, k, id}: rings of fire on their way out
var stones: Array = []            # {p, v, r, k, turn, spin, share, id}
## What it has pulled in: model, how far out, where round it, height, size. All
## of it well under you.
const BIG := [["vx_dp_naut_world_0", 1240.0, 2.45, -330.0, 1.9], ["vx_dp_naut_world_1", 1010.0, 2.86, -250.0, 1.25], ["vx_dp_naut_world_2", 1430.0, 2.98, -300.0, 1.35], ["vx_dp_naut_world_1", 1490.0, 2.02, -290.0, 0.95],
	["vx_dp_naut_world_2", 860.0, 2.36, -210.0, 0.7], ["vx_ww_war_bow", 900.0, 0.75, -190.0, 1.0], ["vx_ww_war_stern_p0", 1130.0, 0.52, -230.0, 1.0], ["vx_ww_war_mid_p0", 1010.0, 1.05, -210.0, 0.9],
	["vx_dp_naut_world_0", 1180.0, -2.05, -340.0, 1.3], ["vx_dp_naut_world_2", 940.0, -1.75, -230.0, 0.8], ["vx_ww_haul_mid", 1290.0, -1.25, -220.0, 1.0]]

var deep_ := 0.0                  # something is down in the gas: it is drawn over that too
var parts: Array = []             # Vector4(x, y, radius, 0..1): where it stands out of it, once a frame
var big: Array = []
var belt: Array = []              # {r, a, z, k, s, turn}

func _init(_name: String, o: Vector2):
	at = o
	d = {"tilt": 38.0}
	view = Rect2(-1500, -1130, 3000, 2330)
	rect = view
	night = Color(0.006, 0.005, 0.014)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(1.0, 0.86, 0.74), "rim_col": Color(1.0, 0.50, 0.24), "amb_col": Color(0.19, 0.17, 0.30), "fill_col": Color(0.46, 0.40, 0.52)}
	way = PackedVector2Array([Vector2(0, 430)])
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for i in range(54):
		belt.append({"r": 300.0 + 1300.0 * sqrt(r.randf()), "a": r.randf() * TAU, "z": r.randf_range(-130.0, -50.0), "k": r.randi() % 4, "s": r.randf_range(0.4, 1.0), "turn": r.randf() * TAU})
	for i in range(BIG.size()):
		var b: Array = BIG[i]
		big.append({"m": b[0], "r": float(b[1]), "a": float(b[2]), "z": float(b[3]), "s": float(b[4]), "turn": r.randf_range(-0.5, 0.5), "roll": r.randf_range(-0.7, 0.7), "v": r.randf_range(-0.03, 0.03)})

func along(p: Vector2) -> Array:
	return [0.0, p.distance_to(way[0])]

func nodes(_name: String) -> Dictionary:
	made = [0, 1].map(func(k):
		var n := _sheet(preload("res://shaders/black_hole.gdshader"), func(q): q.draw_rect(Rect2(-4200, -3400, 8400, 6800), Color.WHITE))
		n.material.set_shader_parameter("mode", k)
		return n)
	for n in made:
		n.material.set_shader_parameter("puff", preload("res://assets/deep/cloud_puff.webp"))
		n.material.set_shader_parameter("sy", cos(deg_to_rad(float(d.tilt))))
	return {"low": [made[0]], "mid": [made[1]], "top": []}

## Only the loose stones are in your way.
func rock(p: Vector2) -> float:
	var k := -500.0
	for s in stones:
		k = maxf(k, float(s.r) * 0.92 - (s.p as Vector2).distance_to(p))
	return k

## Nothing stands out there: you just get no further from the hole than this.
func clear(p: Vector2, _r := EDGE) -> Array:
	return [p.limit_length(OUT) if far >= 1.0 else p.clamp(Vector2(-900, -520), Vector2(900, 1000)), Vector2.ZERO]

func go(dt: float):
	flare = maxf(0.0, flare - dt * 0.8)
	for b in belt:
		b.r = float(b.r) - dt * (9.0 + 9000.0 / float(b.r)) * (1.0 + 2.5 * surge)
		b.a = float(b.a) - dt * 0.55 * pow(300.0 / float(b.r), 1.5) * 1.6
		b.turn = float(b.turn) + dt * 0.4
		if float(b.r) < HOLE + 30.0:
			b.r = 1600.0
	for b in big:                             # too heavy to hurry
		b.a = float(b.a) - dt * 0.012 * (1.0 + 1.5 * surge)
		b.turn = float(b.turn) + dt * float(b.v)
		b.roll = float(b.roll) + dt * 0.02
	for i in range(waves.size() - 1, -1, -1):
		if float(waves[i].r) > OUT + 500.0:
			waves.remove_at(i)

## Something goes in.
func gulp(k := 1.0):
	flare = maxf(flare, k)

func draw_belt(v):
	for n in made:                          # however low the camera sits, the hole stays round
		n.material.set_shader_parameter("sy", cos(atan(v.view_tan)))
	for b in big:
		var o := Vector2.from_angle(float(b.a)) * float(b.r) * far + mid
		# its broken side towards the hole
		var way_ := Limbs.aim(Vector3(cos(float(b.a) + float(b.turn)), sin(float(b.a) + float(b.turn)), 0.25), Vector3(0.0, 0.35 * sin(float(b.roll)) + 0.3, 1.0))
		v.put_limb(str(b.m), Vector3(o.x + at.x, o.y + at.y, float(b.z) * far), way_, Vector3(0, 0, 30), float(b.s) * far, 0.0, -2.0e6 + float(b.z))
	for b in belt:
		var p := Vector2.from_angle(float(b.a)) * float(b.r)
		var s := float(b.s) * smoothstep(HOLE, 420.0, float(b.r))
		if far < 1.0:
			p = p * far + mid
			s *= far
		lump(v, int(b.k), Vector3(p.x + at.x, p.y + at.y, float(b.z)), ROCK_R[int(b.k)] * s, float(b.turn))

const Limbs := preload("res://src/art/limbs.gd")
static func lump(v, k: int, p: Vector3, r: float, turn: float):
	if r > 1.0:
		v.put_limb("vx_dp_worm_rock_%d" % k, p, Limbs.aim(Vector3(cos(turn), sin(turn), 0.35 * sin(turn * 0.7))), Vector3(0, 0, [22.0, 14.0, 9.0, 5.0][k]), r / ROCK_R[k])

func light():
	super()
	made[1].visible = deep_ > 0.01
	for n in made:
		_tell(n.material)
	parts.clear()

func _tell(m: ShaderMaterial):
	var a := PackedVector4Array(parts.slice(0, 8))
	m.set_shader_parameter("parts", a.size())
	a.resize(8)
	m.set_shader_parameter("part", a)
	m.set_shader_parameter("mid", mid)
	m.set_shader_parameter("far", far)
	m.set_shader_parameter("flare", flare)
	m.set_shader_parameter("surge", surge)
	var w := PackedVector4Array()
	for q in waves.slice(0, 4):
		w.append(Vector4(float(q.r), float(q.wide), float(q.k), 0.0))
	w.resize(4)
	m.set_shader_parameter("wave", w)
