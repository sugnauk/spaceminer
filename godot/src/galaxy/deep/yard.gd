extends "res://src/galaxy/deep/whaling.gd"
## The breakers' yard the Squatter lives in (galaxy/deep/deep.gd): an old frame of
## girders under you, where ships were hung to be cut up, with hulls still lying in its
## cradles. The gas is the wreck field's (shaders/graves.gdshader) in rust and brown.
## It walks on the frame (squatter.gd), and the frame answers: girders break under what
## it does (`broken`), and the old power lines in them wake when it stamps (`live`).
## Lines run every PITCH, along x and along y, and are counted from the middle.

const Squat := preload("res://src/galaxy/deep/squat_body.gd")
const YARD := {"deep_a": Vector3(0.012, 0.010, 0.014), "deep_b": Vector3(0.050, 0.034, 0.032), "gas_a": Vector3(0.046, 0.028, 0.024), "gas_b": Vector3(0.120, 0.072, 0.050), "gas_c": Vector3(0.270, 0.170, 0.115),
	"glow": Vector3(0.95, 0.42, 0.18)}
const FLOOR := -150.0             # the top of the frame, under your plane
const PITCH := 300.0
const WIDE_N := 5                 # lines to each side of the middle
const HIGH_N := 4
const WAKE := Color(1.0, 0.72, 0.38)
const LYING := [["vx_warhulk_0", Vector2(-1010, -760), 1.25, 0.5], ["vx_ww_haul_bow_p0", Vector2(1060, 610), 1.35, 2.7], ["vx_ww_old_p1", Vector2(1130, -560), 1.6, 1.0], ["vx_ww_war_mid_p1", Vector2(-1120, 640), 1.35, 3.9], ["vx_ww_haul_stern_p0", Vector2(60, -980), 1.3, 0.1]]
const CRADLES := [[Vector2(-900, -600), 0.5], [Vector2(-1200, -900), 3.6], [Vector2(900, 600), 0.0], [Vector2(1200, 900), 3.1], [Vector2(900, -600), 1.2], [Vector2(-900, 600), 2.4], [Vector2(-300, -900), 0.4], [Vector2(300, -900), 2.7]]
const LANTERNS := [Vector2(-600, -600), Vector2(600, -300), Vector2(-900, 300), Vector2(600, 600), Vector2(0, -900)]

var sunk := 166.0                  # how much lower than your plane the frame shows on the screen, in its y
var slid := 0.0                   # how far the yard has gone by on your way in
var decks: Array = []             # [cell, which, quarter turns]: squares of the frame that still have a floor
var broken := {}                  # Vector3i(axis, line, length): 0 along x, 1 along y
var gone := {}                    # ... and those that were cut out long ago
var live: Array = []              # {axis, n, t, of, id}: a line with power in it, and when it bursts (t reaches of)

func _init(name_: String, o: Vector2):
	super(name_, o)
	night = Color(0.012, 0.010, 0.012)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(1.0, 0.90, 0.78), "rim_col": Color(0.56, 0.66, 0.92), "amb_col": Color(0.22, 0.21, 0.26), "fill_col": Color(0.52, 0.47, 0.47)}
	buoys = []
	big = []
	for b in LYING:
		big.append({"m": b[0], "p": b[1], "z": FLOOR + 34.0, "s": b[2], "turn": b[3], "roll": 0.0, "v": 0.0})
	belt.resize(22)
	for axis in range(2):
		for n in range(-HIGH_N if axis == 0 else -WIDE_N, (HIGH_N if axis == 0 else WIDE_N) + 1):
			for i in range(-WIDE_N if axis == 0 else -HIGH_N, WIDE_N if axis == 0 else HIGH_N):
				var u := r2.randf()
				if u < 0.24:
					gone[Vector3i(axis, n, i)] = true
				elif u < 0.35:
					broken[Vector3i(axis, n, i)] = true
	for b in [Vector2i(-4, -3), Vector2i(3, 1), Vector2i(-1, 1), Vector2i(1, -3), Vector2i(-4, 2)]:      # berths: a few squares round each
		for q in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 0), Vector2i(2, 1)]:
			var c: Vector2i = b + q
			if r2.randf() < 0.72 and c.x >= -WIDE_N and c.x < WIDE_N and c.y >= -HIGH_N and c.y < HIGH_N and not decks.any(func(d): return d[0] == c):
				decks.append([c, r2.randi() % 2, r2.randi() % 4])

func nodes(name_: String) -> Dictionary:
	var out := super(name_)
	for k in YARD:
		made[0].material.set_shader_parameter(k, YARD[k])
	return out

func go(dt: float):
	super(dt)
	for b in big:
		b.roll = 0.0
	if far < 1.0:
		slid += 150.0 * dt
		for b in big:                             # (graves.gd has moved them on by 46 of it)
			b.p.y += 104.0 * dt
	else:
		slid = move_toward(slid, ceilf(slid / PITCH) * PITCH, 140.0 * dt)

## Breaks the girder nearest to p. Returns where, or INF: nothing left to break there.
func snap_at(p: Vector2) -> Vector2:
	var i := roundf(p.x / PITCH)
	var j := roundf(p.y / PITCH)
	var up := absf(p.x - i * PITCH) < absf(p.y - j * PITCH)       # nearer to a line along y
	var k := Vector3i(1, int(i), int(floorf(p.y / PITCH))) if up else Vector3i(0, int(j), int(floorf(p.x / PITCH)))
	if broken.has(k) or gone.has(k):
		return Vector2.INF
	broken[k] = true
	return Vector2(i * PITCH, (k.z + 0.5) * PITCH) if up else Vector2((k.z + 0.5) * PITCH, j * PITCH)

## The two ends of a line, where it crosses your ship as you see it.
func ends(axis: int, n: int) -> Array:
	var low := sunk + fposmod(slid, PITCH)
	return [Vector2(-1500, n * PITCH + low), Vector2(1500, n * PITCH + low)] if axis == 0 else [Vector2(n * PITCH, -1200), Vector2(n * PITCH, 1200)]

func draw_motes(v):
	sunk = -FLOOR * v.view_tan
	for b in belt:
		var a := float(b.turn)
		v.put_limb(["vx_wreck_chunk_0", "vx_wreck_chunk_1", Squat.N + "bit_2"][int(b.k) % 3], Vector3(b.p.x + at.x, b.p.y + at.y, float(b.z) - 90.0), Limbs.aim(Vector3(cos(a), sin(a), 0.4), Vector3(0.5 * sin(a * 1.3), 0.3, 1.0).normalized()), Vector3(0, 0, 3), float(b.s) * 1.5, 0.0, -1.0e6 + float(b.z))
	var off := fposmod(slid, PITCH)
	var lit := {}
	for l in live:
		var u := float(l.t) / float(l.of)
		if u >= 1.0 or fposmod(float(l.t) * lerpf(3.0, 9.0, u), 1.0) < 0.35 + 0.65 * u:       # it flickers, and then it doesn't
			lit[Vector2i(int(l.axis), int(l.n))] = true
	for d in decks:
		var c: Vector2i = d[0]
		v.put(Squat.N + "deck_%d" % d[1], Vector2((c.x + 0.5) * PITCH, (c.y + 0.5) * PITCH + off) + at, PI / 2 * int(d[2]), 1.0, Color(0, 0, 0, 1), FLOOR - 24.0, -3.4e6 + c.y)
	for n in range(-HIGH_N, HIGH_N + 1):
		for i in range(-WIDE_N, WIDE_N):
			_girder(v, Vector2((i + 0.5) * PITCH, n * PITCH + off), 0.0, Vector3i(0, n, i), lit.has(Vector2i(0, n)))
	for n in range(-WIDE_N, WIDE_N + 1):
		for i in range(-HIGH_N, HIGH_N):
			_girder(v, Vector2(n * PITCH, (i + 0.5) * PITCH + off), PI / 2, Vector3i(1, n, i), lit.has(Vector2i(1, n)))
		for i in range(-HIGH_N, HIGH_N + 1):
			v.put(Squat.N + "node", Vector2(n * PITCH, i * PITCH + off) + at, 0.0, 1.0, Color(0, 0, 0, 1), FLOOR - 24.0, -2.5e6 + i)
	for b in big:
		EaterBody.hulk(v, b, Vector3(b.p.x + at.x, b.p.y + at.y, float(b.z)), 0.0, -2.0e6 + float(b.p.y))
	for c in CRADLES:
		var p: Vector2 = c[0] + Vector2(0, off if far < 1.0 else 0.0)
		v.put_limb(Squat.N + "cradle", Vector3(p.x + at.x, p.y + at.y, FLOOR), Basis(Vector3(0, 0, 1), float(c[1])), Squat.pivot(v, "cradle"), 1.0, 0.0, -1.9e6 + p.y)
	for p in LANTERNS:
		v.add_light(p + at + Vector2(0, off if far < 1.0 else 0.0), FLOOR + 70.0, 300.0, WAKE, 0.9)

func _girder(v, p: Vector2, a: float, k: Vector3i, lit: bool):
	if gone.has(k):
		return
	v.put(Squat.N + ("beam_x" if broken.has(k) else "beam_g" if lit else "beam"), p + at, a, 1.0, Color(0, 0, 0, 1), FLOOR - 22.0, -3.0e6 + p.y + (0.5 if k.x == 1 else 0.0))

func light():
	for p in LANTERNS:
		lamp(Vector3(p.x, p.y, FLOOR + 40.0), 340.0, WAKE, 0.42 + 0.06 * sin(t * 2.3 + p.x))
	super()
