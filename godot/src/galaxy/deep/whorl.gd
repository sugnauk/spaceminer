extends "res://src/galaxy/deep/hollow.gd"
## The inside of the Black hole nautilus's shell (galaxy/deep/deep.gd): one long
## hall that winds in to the room its heart hangs in, with a wall across it every
## so often and a gap in each. No picture and no map: walls are worked out here and in
## shaders/shell_inside.gdshader alike, so change both. A place in it is told by
## `turns()`: how many turns in from the outer wall, 0..1 the hall, over 1 the room.

const R := 1900.0                 # how far out the outer wall starts; half that a turn further in
const CAP := 0.20                 # turns: here the hall ends behind you
const START := 0.27
const SEPTA := [0.38, 0.52, 0.66, 0.80, 0.93]
const GAPS := [0.70, 0.30, 0.70, 0.30, 0.52]      # where across the hall each one's gap is, from the outer wall
const GAP := 112.0                # half as wide as a gap is
const THICK := 24.0
const CORE := 92.0                # its heart's own radius

var rings: Array = []             # radii of light on its way out through the room
var bands: Array = []             # ... and on, how far round the hall (turns)
var stones: Array = []            # broken plates: {p, v, r, a, k, id, t}
var beat := 0.0
var fall := Vector2.ZERO          # which way is down, as it tumbles

func _init(_name: String, o: Vector2):
	at = o
	d = {"tilt": 38.0}
	view = Rect2(-2000, -2000, 4000, 4000)
	rect = view
	night = Color(0.010, 0.008, 0.020)
	shine = {"room_lights": true, "sun_power": 1.0, "sun_col": Color(0.80, 0.84, 1.0), "rim_col": Color(1.0, 0.62, 0.40), "amb_col": Color(0.20, 0.20, 0.34), "fill_col": Color(0.46, 0.46, 0.62)}
	var a := START
	while a < 1.0:
		way.append(at_turn(a, mid_of(a)))
		a += 0.012
	way.append(Vector2.from_angle(0.12) * 640.0)

func along(p: Vector2) -> Array:
	return [0.0, p.distance_to(way[0])]

func nodes(_name: String) -> Dictionary:
	made = [_sheet(preload("res://shaders/shell_inside.gdshader"), func(q): q.draw_rect(Rect2(-2300, -2300, 4600, 4600), Color.WHITE))]
	made[0].material.set_shader_parameter("puff", preload("res://assets/deep/cloud_puff.webp"))
	return {"low": [made[0]], "mid": [], "top": []}

## How far round a place is, 0..1.
static func round_(p: Vector2) -> float:
	return fposmod(p.angle(), TAU) / TAU

static func turns(p: Vector2) -> float:
	return log(R / maxf(p.length(), 1.0)) / log(2.0) - round_(p)

## The outer wall of the hall at a part of a turn; the inner one is at half of it.
static func wall(a: float) -> float:
	return R * pow(2.0, -a)

static func at_turn(a: float, across: float) -> Vector2:
	return Vector2.from_angle(a * TAU) * wall(a) * (1.0 - 0.5 * across)

## Where the line through all the gaps runs across the hall there.
static func mid_of(a: float) -> float:
	var was := 0.5
	var from := START
	for i in range(SEPTA.size()):
		if a < float(SEPTA[i]):
			return lerpf(was, float(GAPS[i]), smoothstep(0.0, 1.0, (a - from) / (float(SEPTA[i]) - from)))
		was = GAPS[i]
		from = SEPTA[i]
	return lerpf(was, 0.5, clampf((a - from) / 0.07, 0.0, 1.0))

func rock(p: Vector2) -> float:
	var r := maxf(p.length(), 1.0)
	var a := round_(p)
	var s := turns(p)
	var out := wall(a)
	var k := maxf(CORE - r, THICK - absf(r - out * 0.5))
	if s >= 1.0:
		return k
	k = maxf(k, maxf(r - out, minf((CAP - a) * TAU * r, r - out * 0.5)))
	for i in range(SEPTA.size()):
		var x := clampf((1.0 - r / out) * 2.0, 0.0, 1.0)
		var there := float(SEPTA[i]) + 0.018 * sin(x * PI)
		var gap := absf(r - out * (1.0 - 0.5 * float(GAPS[i]))) - GAP
		k = maxf(k, minf(THICK - absf(a - there) * TAU * r, gap))
	return k

func go(dt: float):
	beat = maxf(0.0, beat - dt * 1.7)

func light():
	super()
	var m: ShaderMaterial = made[0].material
	var a := PackedFloat32Array(rings.slice(0, 3).map(func(x): return float(x.r)))
	a.resize(3)
	var b := PackedFloat32Array(bands.slice(0, 3).map(func(x): return float(x.a)))
	b.resize(3)
	m.set_shader_parameter("ring", a)
	m.set_shader_parameter("band", b)
	m.set_shader_parameter("beat", beat)
	m.set_shader_parameter("fall", fall)
