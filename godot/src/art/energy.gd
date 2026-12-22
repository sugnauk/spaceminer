extends RefCounted
## Energy effects as voxel models: lightning, beams, plasma, shields, black
## holes, engine flames, the things ships launch. Static helpers that only put
## models on a voxel layer v for this frame; whoever calls keeps the time.
## Models: art/voxel/pipeline/energy.py (vx_fx_*). They are painted with the
## fire ramp of the ship explosions and take any colour here (Voxel.energy).
## Used by flight/abilities.gd, foe_abilities.gd, ultimates.gd, galaxy/gates.gd
## and the jump tunnel (core/scenes.gd). Blasts, domes and rings of fire that
## run through a life are art/blasts.gd burn().

const VOXEL := 1.5
const NONE := Color(0, 0, 0, 1)            # no recolour: the model's own paint
## Loops: [frames, frames a second].
const LOOPS := {"beam": [4, 24.0], "jet": [6, 20.0], "orb": [8, 14.0], "hole": [8, 16.0], "shell": [6, 10.0], "spear": [4, 20.0],
	"vortex": [8, 12.0], "halo": [6, 14.0], "exhaust": [4, 22.0], "comet": [3, 14.0]}
## One-shots: frames.
const LIVES := {"impact": 6, "flash": 3, "puff": 5}
const BOLTS := 6
const BOLT_LEN := 60.0                     # world length of a piece of lightning at scale 1
const TILE := 48.0                         # and of a tile of beam or jet
const BEAM_R := 12.5                       # a beam's radius at scale 1 (its strands)
const ORB_R := 15.0
const SHELL_R := 38.0
const HOLE_R := 60.0                       # the edge of the burning disc
const IMPACT_R := 41.0                     # from the ship's middle to the struck shield
const HALO_R := 127.0
const VORTEX_R := 87.0

static func frame(kind: String, t: float) -> String:
	var L: Array = LOOPS[kind]
	return "vx_fx_%s_%d" % [kind, posmod(int(t * float(L[1])), int(L[0]))]

## A model with its middle h world units above the plane.
static func mid(v, name: String, p: Vector2, h: float, a: float, sc: float, tint := NONE, order = null):
	var s = v.sprite(name)
	if s == null or sc <= 0.0:
		return
	v.put(name, p, a, sc, tint, h - float(s.depth) * 0.5 * VOXEL * float(s.get("fine", 1.0)) * sc, order)

## A looping model (LOOPS), t seconds in.
static func loop(v, kind: String, p: Vector2, h: float, a: float, sc: float, t: float, tint := NONE, order = null):
	mid(v, frame(kind, t), p, h, a, sc, tint, order)

## A one-shot (LIVES) at u (0 to 1) of its life.
static func once(v, kind: String, p: Vector2, h: float, a: float, sc: float, u: float, tint := NONE, order = null):
	var n := int(LIVES[kind])
	mid(v, "vx_fx_%s_%d" % [kind, clampi(int(u * n), 0, n - 1)], p, h, a, sc, tint, order)

## Lightning from a to b, struck afresh whenever sd changes. h: height of its
## ends (h2 if b's differs), arch: how far its middle stands above them, w:
## thickness.
static func bolt(v, a: Vector2, b: Vector2, tint: Color, sd: int, w := 1.0, h := 8.0, arch := 0.0, order = null, h2 := INF):
	var d := a.distance_to(b)
	if d < 4.0:
		return
	var n := clampi(roundi(d / (BOLT_LEN * w)), 1, 14)
	# the pieces meet at knots thrown a little off the line
	var side := (b - a).orthogonal() / d
	var knots: Array = [a]
	for i in range(1, n):
		var k := float(i) / n
		knots.append(a.lerp(b, k) + side * (float(hash(sd * 31 + i) % 200) / 100.0 - 1.0) * minf(14.0 * w, d * 0.08))
	knots.append(b)
	for i in range(n):
		var p: Vector2 = knots[i]
		var q: Vector2 = knots[i + 1]
		var k := (i + 0.5) / n
		var up := lerpf(h, h2 if h2 != INF else h, k) + arch * sin(PI * k)
		mid(v, "vx_fx_bolt_%d" % (absi(hash(sd + i * 7)) % BOLTS), (p + q) * 0.5, up, (q - p).angle(), p.distance_to(q) / BOLT_LEN, tint, order)

## A beam ("beam") or a lance of fire ("jet") from a to b, r world units in
## radius, h above the plane.
static func beam(v, a: Vector2, b: Vector2, tint: Color, t: float, r := 12.5, h := 8.0, kind := "beam", order = null):
	var d := a.distance_to(b)
	var sc := r / BEAM_R
	if d < 4.0 or sc <= 0.05:
		return
	var n := clampi(roundi(d / (TILE * sc)), 1, 60)
	var step := d / n
	var ang := (b - a).angle()
	var nm := frame(kind, t)
	for i in range(n):
		# a little over its own length, so no seam shows between two tiles
		mid(v, nm, a.lerp(b, (i + 0.5) / n), h, ang, step / TILE * 1.02, tint, order)

## A ball of plasma r world units in radius.
static func orb(v, p: Vector2, r: float, tint: Color, t: float, h := 10.0, order = null):
	loop(v, "orb", p, h, t * 1.3, r / ORB_R, t, tint, order)

## A shield r world units in radius round p, turning.
static func shell(v, p: Vector2, r: float, tint: Color, t: float, h := 6.0, order = null):
	loop(v, "shell", p, h, t * 0.5, r / SHELL_R, t, tint, order)

## The patch of a shield (r in radius, round p) that was struck from bearing
## ang, at u (0 to 1) of its life.
static func impact(v, p: Vector2, r: float, ang: float, u: float, tint: Color, h := 6.0, order = null):
	var sc := r / IMPACT_R
	once(v, "impact", p + Vector2.from_angle(ang) * 28.5 * sc, h, ang, sc, u, tint, order)

## A muzzle flash at p, firing along ang.
static func flash(v, p: Vector2, ang: float, u: float, sc: float, tint := NONE, h := 6.0, order = null):
	once(v, "flash", p + Vector2.from_angle(ang) * 16.5 * sc, h, ang, sc, u, tint, order)

## An engine flame out of the tail of something small at p, heading ang.
static func exhaust(v, p: Vector2, ang: float, sc: float, t: float, tint := NONE, h := 8.0, order = null):
	loop(v, "exhaust", p - Vector2.from_angle(ang) * 13.5 * sc, h, ang, sc, t, tint, order)

## A puff of smoke at u (0 to 1) of its life.
static func puff(v, p: Vector2, u: float, sc: float, tint := NONE, h := 8.0, order = null):
	once(v, "puff", p, h, p.x, sc, u, tint, order)

## A chain from a to b (the grav hook), its links on edge and flat in turn.
static func chain(v, a: Vector2, b: Vector2, tint: Color, h := 8.0, sag := 0.0):
	var d := a.distance_to(b)
	var n := clampi(int(d / 13.0), 1, 40)
	for i in range(n):
		var k := (i + 0.5) / n
		mid(v, "vx_fx_link", a.lerp(b, k), h - sag * sin(PI * k), (b - a).angle(), 1.0 if i % 2 else 0.8, tint)
