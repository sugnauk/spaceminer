extends "res://src/galaxy/deep/whaling.gd"
## The abandoned outlaw base the Squatter lives in (galaxy/deep/deep.gd), dug into an
## asteroid and seen from above with its roof off: a great dock with its rooms round
## it, in the look of the criminal bases (galaxy/dens.gd). At its far end is the cave
## the crab has broken into the hill, which it backs into and fights out of (squatter.gd
## `denned`): `over` draws the hill in front of it. You fly in over the rock (`slid`).
## The gas is the wreck field's (shaders/graves.gdshader) in dull red.
## PLAN is the base, a letter a square of PITCH. The crab walks on the deck, and the
## deck answers: it breaks under what it does (`broken`), and the power lines along the
## squares wake when it stamps (`live`). Lines are counted from the middle.
## Models: art/voxel/pipeline/dead_base.py.

const Squat := preload("res://src/galaxy/deep/squat_body.gd")
const N := "vx_dp_dead_"
const GAS := {"deep_a": Vector3(0.012, 0.010, 0.014), "deep_b": Vector3(0.050, 0.034, 0.032), "gas_a": Vector3(0.046, 0.028, 0.024), "gas_b": Vector3(0.105, 0.040, 0.040), "gas_c": Vector3(0.240, 0.090, 0.080),
	"glow": Vector3(0.95, 0.42, 0.18)}
const FLOOR := -150.0             # the deck, under your plane
const PITCH := 300.0
const WIDE_N := 5                 # squares to each side of the middle
const HIGH_N := 4
const ROWS_IN := 9                    # rows you fly over on your way in
const WAKE := Color(1.0, 0.72, 0.38)
const RED := Color(1.0, 0.20, 0.20)
## Row -5 (far) to 12: o d b the dock's deck, bare, holed, a bay; i l the way in, n its number; 1 to 4 quarters of its landing pad;
## c cabins, m market, t tanks, r rock. The four empty squares in rows -4 and -3 are under the hill (_hill).
const PLAN := [
	"  rrrrrr  ",
	" rrr  rrr ",
	"rtr    rcr",
	"rcoobooomr",
	"rmod12oocr",
	"rcoo43dotr",
	"rtnoiloomr",
	"rrdoilobcr",
	"rrcoiltrr ",
	" rtmilcr  ",
	" rrrilrr  ",
	"  rcilrr  ",
	"  rrilt   ",
	"   rilr   ",
	"          ",
	"          ",
	"          ",
	"          "]
const TILES := {"o": "floor_0", "d": "floor_1", "b": "floor_2", "i": "floor_3", "l": "floor_3", "n": "floor_4", "1": "pad", "2": "pad", "3": "pad", "4": "pad", "c": "cabins", "m": "market", "t": "tanks"}
const PAD := {"1": 1, "2": 2, "3": 3, "4": 0, "i": 0, "l": 2, "n": 0}      # how it turns, so that its middle is the pad's
const ROOMS := "cmt"
const SIDES := [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)]     # each a quarter turn on
const LYING := [["vx_ww_haul_bow_p0", Vector2(690, 470), 1.2, 2.5], ["vx_ww_old_p1", Vector2(-700, 60), 1.4, 0.8], ["vx_ww_war_mid_p1", Vector2(-1760, 380), 1.35, 3.9], ["vx_warhulk_0", Vector2(1780, -260), 1.25, 0.5]]
const ARMS := [[Vector2(-860, -500), 0.6], [Vector2(860, -500), 2.5], [Vector2(-860, 330), 0.0], [Vector2(860, 60), 3.1]]
const LANTERNS := [[Vector2(-840, -400), WAKE], [Vector2(860, -80), RED], [Vector2(-840, 240), RED], [Vector2(860, 560), WAKE], [Vector2(-420, -430), RED], [Vector2(420, -430), RED]]
## The cave: how far along y its front is, how high the hill over it, and where the end of a ship lies in it.
const FRONT := -480.0
const HILL := FLOOR + 156.0
const IN_IT := Vector2(0, -560)
const HALF := 290.0               # half as wide as its mouth
const SPIKES := [[Vector2(-1500, -420), 2.9], [Vector2(-1500, -120), 3.3], [Vector2(-1500, 420), 3.0], [Vector2(1500, -330), 0.2], [Vector2(1500, 120), -0.15], [Vector2(1500, 480), 0.3], [Vector2(-1190, 1180), 2.5], [Vector2(900, 1300), 0.5], [Vector2(-600, 2380), 2.6], [Vector2(600, 2420), 0.5]]

var over := false                 # the crab is in its cave, or on its way in or out: the hill hides what is under it
var sunk := 166.0                 # how much lower than your plane the deck shows on the screen, in its y
var slid := 0.0                   # how far the base has gone by on your way in
var broken := {}                  # Vector3i(axis, line, length): 0 along x, 1 along y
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

func nodes(name_: String) -> Dictionary:
	var out := super(name_)
	for k in GAS:
		made[0].material.set_shader_parameter(k, GAS[k])
	return out

func go(dt: float):
	super(dt)
	for b in big:
		b.roll = 0.0
	if far < 1.0:
		slid = minf(slid + 150.0 * dt, ROWS_IN * PITCH)
		for b in big:                             # (graves.gd has moved them on by 46 of it)
			b.p.y += 104.0 * dt
	elif slid < (ROWS_IN - 2) * PITCH:                # (not by the way in)
		slid = ROWS_IN * PITCH
	else:
		slid = move_toward(slid, ROWS_IN * PITCH, 140.0 * dt)

## You stay in front of the hill.
func clear(p: Vector2, r := EDGE) -> Array:
	var q: Array = super(p, r)
	if (q[0] as Vector2).y < FRONT + 50.0 and far >= 1.0:
		return [Vector2(q[0].x, FRONT + 50.0), Vector2(0, 1)]
	return q

## Whether p is under the hill.
static func under(p: Vector2) -> bool:
	return p.y < FRONT and absf(p.x) < 460.0

## What stands on a square: its letter in PLAN, " " for open space.
static func on(x: int, row: int) -> String:
	return PLAN[row + 5][x + WIDE_N] if x >= -WIDE_N and x < WIDE_N and row >= -5 and row < PLAN.size() - 5 else " "

## Breaks the deck near p. Returns where, or INF: nothing left to break there.
func snap_at(p: Vector2) -> Vector2:
	var i := roundf(p.x / PITCH)
	var j := roundf(p.y / PITCH)
	var up := absf(p.x - i * PITCH) < absf(p.y - j * PITCH)       # nearer to a line along y
	var k := Vector3i(1, int(i), int(floorf(p.y / PITCH))) if up else Vector3i(0, int(j), int(floorf(p.x / PITCH)))
	if broken.has(k) or on(int(floorf(p.x / PITCH)), int(floorf(p.y / PITCH))) == " ":
		return Vector2.INF
	broken[k] = true
	return _mid(k)

func _mid(k: Vector3i) -> Vector2:
	return Vector2(k.y * PITCH, (k.z + 0.5) * PITCH) if k.x == 1 else Vector2((k.z + 0.5) * PITCH, k.y * PITCH)

## The two ends of a line, where it crosses your ship as you see it.
func ends(axis: int, n: int) -> Array:
	var low := sunk + fposmod(slid, PITCH)
	return [Vector2(-1500, n * PITCH + low), Vector2(1500, n * PITCH + low)] if axis == 0 else [Vector2(n * PITCH, -1200), Vector2(n * PITCH, 1200)]

func draw_motes(v):
	sunk = -FLOOR * v.view_tan
	for b in belt:
		var a := float(b.turn)
		v.put_limb(["vx_wreck_chunk_0", "vx_wreck_chunk_1", Squat.N + "bit_2"][int(b.k) % 3], Vector3(b.p.x + at.x, b.p.y + at.y, float(b.z) - 90.0), Limbs.aim(Vector3(cos(a), sin(a), 0.4), Vector3(0.5 * sin(a * 1.3), 0.3, 1.0).normalized()), Vector3(0, 0, 3), float(b.s) * 1.5, 0.0, -1.0e6 + float(b.z))
	var off := slid - ROWS_IN * PITCH
	var first := int(floorf(-off / PITCH)) - HIGH_N - 1
	build(v, at + Vector2(0, off), first, first + HIGH_N * 2 + 2, over)
	for k in broken:
		v.put(N + "breach", _mid(k) + at + Vector2(0, off), 1.7 * (k.y + 2 * k.z), 1.0, Color(0, 0, 0, 1), FLOOR, -3.1e6 + k.z)
	for l in live:
		var u := float(l.t) / float(l.of)
		if u < 1.0 and fposmod(float(l.t) * lerpf(3.0, 9.0, u), 1.0) >= 0.35 + 0.65 * u:      # it flickers, and then it doesn't
			continue
		for i in range(-WIDE_N, WIDE_N) if int(l.axis) == 0 else range(-HIGH_N, HIGH_N):
			var k := Vector3i(int(l.axis), int(l.n), i)
			var q := Vector2i(i, k.y) if k.x == 0 else Vector2i(k.y, i)
			var by := q - (Vector2i(0, 1) if k.x == 0 else Vector2i(1, 0))
			if on(q.x, q.y) != " " or on(by.x, by.y) != " ":
				v.put(N + "duct", _mid(k) + at + Vector2(0, off), PI / 2 * k.x, 1.0, Color(0, 0, 0, 1), FLOOR, -3.0e6)
	for b in big:
		EaterBody.hulk(v, b, Vector3(b.p.x + at.x, b.p.y + at.y, float(b.z)), 0.0, -2.0e6 + float(b.p.y))
	for c in ARMS:
		var p: Vector2 = c[0] + Vector2(0, off)
		v.put_limb(Squat.N + "cradle", Vector3(p.x + at.x, p.y + at.y, FLOOR), Basis(Vector3(0, 0, 1), float(c[1])), Squat.pivot(v, "cradle"), 1.0, 0.0, -1.9e6 + p.y)
	for p in LANTERNS:
		v.add_light((p[0] as Vector2) + at + Vector2(0, off), FLOOR + 70.0, 320.0 if p[1] == WAKE else 460.0, p[1], 0.9 if p[1] == WAKE else 1.5)

## Rows `from` to `to` of the base round o; `hides`: without its hill, which draw_over() draws. (static: tools/giant_sheet.gd draws it from space with this)
static func build(v, o: Vector2, from: int, to: int, hides := false):
	for row in range(from, to + 1):
		for x in range(-WIDE_N, WIDE_N):
			var c := on(x, row)
			var hill := _is_hill(x, row)
			if c == " ":
				continue
			var p := Vector2(x + 0.5, row + 0.5) * PITCH
			var room := ROOMS.contains(c)
			var a: int = int(PAD[c]) if PAD.has(c) else posmod(x * 7 + row * 5, 4) if not room else 2 * posmod(x + row, 2)
			v.put(N + (str(TILES[c]) if c != "r" else "rock_%d" % posmod(x * 5 + row * 3, 2)), p + o, PI / 2 * a if c != "r" else 0.0, 1.0, Color(0, 0, 0, 1), FLOOR - 7.5, (-3.2e6 if room or c == "r" else -3.4e6) + p.y)
			for i in range(4):
				var s: Vector2i = SIDES[i]
				var n := on(x + s.x, row + s.y)
				var e := p + Vector2(s) * PITCH * 0.5
				var k := -3.2e6 + e.y + s.y
				if n == " ":
					if not hill and not _is_hill(x + s.x, row + s.y):
						_part(v, "crust", e + o, PI / 2 * i, k)
				elif (room or c == "r") and not ROOMS.contains(n) and n != "r":          # its edge over the dock: iron, or the rock itself
					_part(v, "ledge" if c == "r" else "bulk_%d" % posmod(x * 3 + row, 2), e + o, PI / 2 * i, k)
	for q in SPIKES:
		if q[0].y > from * PITCH and q[0].y < (to + 1) * PITCH:
			v.put_limb(N + "spike", Vector3(o.x + q[0].x, o.y + q[0].y, FLOOR - 6.0), Basis(Vector3(0, 0, 1), float(q[1])), Vector3(54, 0, 9), 1.0, 0.0, -3.1e6 + q[0].y)
	if from <= -2:
		_burrow(v, o)
		if not hides:
			_hill(v, o, -1.6e6)

## The hill once more, over what is in its cave: with the crab, not with the floor.
func draw_over(v):
	var o := at + Vector2(0, slid - ROWS_IN * PITCH)
	_hill(v, o, o.y + FRONT)

## A piece by its joint, which stands on the deck at p.
static func _part(v, part: String, p: Vector2, a: float, key: float):
	var s = v.sprite(N + part)
	if s != null:
		var j: Array = s.get("joint", [0, 0, 0])
		v.put_limb(N + part, Vector3(p.x, p.y, FLOOR), Basis(Vector3(0, 0, 1), a), Vector3(j[0], j[1], j[2]), 1.0, 0.0, key)

static func _is_hill(x: int, row: int) -> bool:
	return row in [-4, -3] and x >= -2 and x < 2

## The floor of the cave, and the rubble before it.
static func _burrow(v, o: Vector2):
	for x in [-150.0, 150.0]:
		for y in [-690.0, -990.0]:
			v.put(N + "burrow", o + Vector2(x, y), PI if x > 0.0 else 0.0, 1.0, Color(0, 0, 0, 1), FLOOR - 7.5, -3.3e6 + y)
	for sd in [-1.0, 1.0]:
		v.put(N + "spill", o + Vector2(540.0 * sd, FRONT + 225.0), 0.0, 0.85, Color(0, 0, 0, 1), FLOOR, -3.06e6 + sd)
	for x in [-210.0, 210.0, 0.0]:
		v.put(N + "spill", o + Vector2(x, FRONT + 110.0 + absf(x) * 0.12), 0.0, 1.0, Color(0, 0, 0, 1), FLOOR, -3.05e6 + x)

## The hill at the far end of the dock, with the cave in it. key: what is drawn before this is hidden by it.
static func _hill(v, o: Vector2, key: float):
	for i in range(4):                                # back to front
		for sd in [-1.0, 1.0]:
			_part(v, "flank", o + Vector2(525.0 * sd, FRONT - 525.0 + 150.0 * i), 0.0 if sd < 0.0 else PI, key - 9.0 + i)
	for sd in [-1.0, 1.0]:                            # the hill comes out a little on either side of its mouth
		_part(v, "flank", o + Vector2(540.0 * sd, FRONT + 70.0), 0.0 if sd < 0.0 else PI, key + 60.0)
	for y in [-1080.0, -780.0]:
		for x in [-300.0, 0.0, 300.0]:
			v.put(N + "rock_%d" % posmod(int(x / 300.0) + (1 if y < -900.0 else 0), 2), o + Vector2(x, y), 0.0, 1.0, Color(0, 0, 0, 1), HILL - 22.0 - 7.5, key - 5.0 + (y + 1080.0) / 600.0)
	for sd in [-1.0, 1.0]:
		_part(v, "pillar", o + Vector2(315.0 * sd, FRONT - 75.0), 0.0 if sd < 0.0 else PI, key - 1.0)
	for sd in [-1.0, 1.0]:
		_part(v, "lintel", o + Vector2(105.0 * sd, FRONT - 75.0), 0.0 if sd < 0.0 else PI, key - 0.5)

func light():
	for p in LANTERNS:
		lamp(Vector3(p[0].x, p[0].y, FLOOR + 40.0), 340.0 if p[1] == WAKE else 480.0, p[1], (0.42 if p[1] == WAKE else 0.6) + 0.06 * sin(t * 2.3 + p[0].x))
	super()
