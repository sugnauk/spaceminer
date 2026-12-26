extends "res://src/galaxy/deep/hollow.gd"
## The edge of a black hole, where the Black hole nautilus floats
## (galaxy/deep/deep.gd). There is no rock here and no picture: the hole and all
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
	for i in range(34):
		belt.append({"r": r.randf_range(300.0, 1500.0), "a": r.randf() * TAU, "z": r.randf_range(-95.0, -45.0), "k": 1 + r.randi() % 3, "s": r.randf_range(0.5, 1.1), "turn": r.randf() * TAU})

func along(p: Vector2) -> Array:
	return [0.0, p.distance_to(way[0])]

func nodes(_name: String) -> Dictionary:
	made = [_sheet(preload("res://shaders/black_hole.gdshader"), func(q): q.draw_rect(Rect2(-2300, -1900, 4600, 3800), Color.WHITE))]
	made[0].material.set_shader_parameter("sy", cos(deg_to_rad(float(d.tilt))))
	return {"low": [made[0]], "mid": [], "top": []}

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
			b.r = 1500.0
	for i in range(waves.size() - 1, -1, -1):
		if float(waves[i].r) > OUT + 500.0:
			waves.remove_at(i)

## Something goes in.
func gulp(k := 1.0):
	flare = maxf(flare, k)

func draw_belt(v):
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
	var m: ShaderMaterial = made[0].material
	m.set_shader_parameter("mid", mid)
	m.set_shader_parameter("far", far)
	m.set_shader_parameter("flare", flare)
	m.set_shader_parameter("surge", surge)
	var w := PackedVector4Array()
	for q in waves.slice(0, 4):
		w.append(Vector4(float(q.r), float(q.wide), float(q.k), 0.0))
	w.resize(4)
	m.set_shader_parameter("wave", w)
