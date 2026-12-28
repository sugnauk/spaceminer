extends "res://src/galaxy/deep/whaling.gd"
## The derelict station the Squatter lives in (galaxy/deep/deep.gd), seen from above
## with its roof torn off: the great dock where the ships came in, and round it cabins,
## a market, tanks and gardens. You fly in over its outer wall (`slid`). The gas is the
## wreck field's (shaders/graves.gdshader) in rust and brown.
## PLAN is the station, a letter a square of PITCH. The crab walks on the deck
## (squatter.gd), and the deck answers: it breaks under what it does (`broken`), and
## the power lines along the squares wake when it stamps (`live`). Lines are counted
## from the middle. Models: art/voxel/pipeline/dead_station.py.

const Squat := preload("res://src/galaxy/deep/squat_body.gd")
const N := "vx_dp_dead_"
const GAS := {"deep_a": Vector3(0.012, 0.010, 0.014), "deep_b": Vector3(0.050, 0.034, 0.032), "gas_a": Vector3(0.046, 0.028, 0.024), "gas_b": Vector3(0.120, 0.072, 0.050), "gas_c": Vector3(0.270, 0.170, 0.115),
	"glow": Vector3(0.95, 0.42, 0.18)}
const FLOOR := -150.0             # the deck, under your plane
const PITCH := 300.0
const WIDE_N := 5                 # squares to each side of the middle
const HIGH_N := 4
const ROWS_IN := 9                    # rows you fly over on your way in
const WAKE := Color(1.0, 0.72, 0.38)
const SIGN := Color(0.35, 0.85, 0.78)
## Row -5 (far) to 12: o d b the dock's deck, bare, holed, a bay; i l the way in, n its number; 1 to 4 quarters of its landing pad; c cabins, m market, t tanks, g garden.
const PLAN := [
	"  gctcmcg ",
	" cmtgctmc ",
	"tgcoobdcmt",
	"cmoodoobgc",
	"mcdo12oocm",
	"gtoo43dotc",
	"cbnoiloobm",
	"tcdoiloocg",
	"cmgoilotmc",
	" ctgilcmt ",
	"  cmilgc  ",
	"  tcilmt  ",
	"   gilc   ",
	"   cilt   ",
	"          ",
	"          ",
	"          ",
	"          "]
const TILES := {"o": "floor_0", "d": "floor_1", "b": "floor_2", "i": "floor_3", "l": "floor_3", "n": "floor_4", "1": "pad", "2": "pad", "3": "pad", "4": "pad", "c": "cabins", "m": "market", "t": "tanks", "g": "garden"}
const PAD := {"1": 1, "2": 2, "3": 3, "4": 0, "i": 0, "l": 2, "n": 0}      # how it turns, so that its middle is the pad's
const ROOMS := "cmtg"
const SIDES := [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)]     # each a quarter turn on
const LYING := [["vx_ww_haul_bow_p0", Vector2(660, 470), 1.2, 2.5], ["vx_ww_old_p1", Vector2(-640, -450), 1.4, 0.8], ["vx_ww_war_mid_p1", Vector2(-1760, 380), 1.35, 3.9], ["vx_warhulk_0", Vector2(1780, -260), 1.25, 0.5]]
const ARMS := [[Vector2(-840, -540), 0.6], [Vector2(560, -840), 2.0], [Vector2(-860, 330), 0.0], [Vector2(860, 60), 3.1]]
const LANTERNS := [Vector2(-840, -470), Vector2(860, -80), Vector2(-840, 240), Vector2(860, 640), Vector2(60, -820)]

var sunk := 166.0                 # how much lower than your plane the deck shows on the screen, in its y
var slid := 0.0                   # how far the station has gone by on your way in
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
	build(v, at + Vector2(0, off), first, first + HIGH_N * 2 + 2)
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
		v.add_light(p + at + Vector2(0, off), FLOOR + 70.0, 300.0, WAKE, 0.9)

## Rows `from` to `to` of the station round o. (static: tools/giant_sheet.gd draws it from space with this)
static func build(v, o: Vector2, from: int, to: int):
	for row in range(from, to + 1):
		for x in range(-WIDE_N, WIDE_N):
			var c := on(x, row)
			if c == " ":
				continue
			var p := Vector2(x + 0.5, row + 0.5) * PITCH
			var room := ROOMS.contains(c)
			var a: int = int(PAD[c]) if PAD.has(c) else posmod(x * 7 + row * 5, 4) if not room else 2 * posmod(x + row, 2)
			v.put(N + str(TILES[c]), p + o, PI / 2 * a, 1.0, Color(0, 0, 0, 1), FLOOR - 7.5, (-3.2e6 if room else -3.4e6) + p.y)
			for i in range(4):
				var s: Vector2i = SIDES[i]
				var n := on(x + s.x, row + s.y)
				var e := p + Vector2(s) * PITCH * 0.5
				if n == " ":
					v.put(N + "skin", e + o, PI / 2 * i, 1.0, Color(0, 0, 0, 1), FLOOR - 45.0, -3.2e6 + e.y + s.y)
				elif room and not ROOMS.contains(n):          # the dock's wall, its doors to the dock
					v.put(N + "bulk_%d" % posmod(x * 3 + row, 2), e + o, PI / 2 * i, 1.0, Color(0, 0, 0, 1), FLOOR, -3.2e6 + e.y + s.y)
	if from <= -2:
		v.put_limb(N + "tower", Vector3(o.x - 330.0, o.y - 800.0, FLOOR + 6.0), Basis(Vector3(0, 0, 1), 0.22), Vector3(4, 0, 0), 1.7, 0.0, -3.0e6)

func light():
	for p in LANTERNS:
		lamp(Vector3(p.x, p.y, FLOOR + 40.0), 340.0, WAKE, 0.42 + 0.06 * sin(t * 2.3 + p.x))
	for q in [Vector2(-1420, -210), Vector2(1390, 400), Vector2(1040, -750)]:      # what still glows of the market's signs
		lamp(Vector3(q.x, q.y, FLOOR + 40.0), 260.0, SIGN, 0.35)
	super()
