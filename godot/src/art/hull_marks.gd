extends RefCounted
## Holes, burns and patches on the hull you fly. Damage (flight/damage.gd)
## keeps the list of wounds; this cuts them into a copy of the hull's own
## voxels, so a hole is a real one: torn edges that glow and cool, soot round
## it, frames and wiring under the plating. Wounds mended in space wear a
## riveted plate over sealing foam.
##
## of(v, body) gives the name to draw a hull model by in a voxel layer: the
## hurt copy, or the model itself while there is nothing to show. Everyone
## who draws your own ship gets there through the "skin" in its parts' state
## (ship_parts.gd me and parked()). The cutting runs on a worker thread and
## all layers share the one texture it fills.
##
## A wound: x, y (-1..1 along the hull and across it), k its size 0..1, s the
## seed of its shape, t seconds since it was torn, p patched.

const DIR := "res://assets/voxel/"
const HOT_T := 25.0              # seconds a torn edge glows
const TAG := "~"                 # the hurt copy of a model is its name and this

# palette materials (art/voxel/pipeline/voxlib.py)
const SOOT := 101
const GRIME := 104
const DARK := 9
const RIB := 8
const GLOW := [30, 49, 101]      # furnace, ember, burnt
const COLD := [107, 104, 101]    # torn metal, dirt, burnt
const WIRES := [80, 75, 22]      # red, yellow, copper
const PLATES := [69, 76, 8]      # rust, iron, steel
const FOAM := 60
const WELD := 107

const Packed := preload("res://src/art/packed_tex.gd")
const Refit := preload("res://src/core/refit.gd")

var g
var src := {}                    # body -> {w, h, d, fine, px}: the whole hull's voxels
var made := {}                   # body -> {sig, tex}
var job := {}                    # {id, body, sig, px} while a hull is being cut

func _init(game):
	g = game

func wounds() -> Array:
	return g.damage.wounds()

## What the hull looks like now, as a number that changes when it must be cut again.
static func sig_of(list: Array) -> int:
	var a: Array = []
	for w in list:
		a.append([w.x, w.y, roundi(float(w.k) * 12.0), w.s, w.p, not w.p and float(w.t) < HOT_T])
	return hash(a)

func of(v, body: String) -> String:
	_take()
	var list := wounds()
	if list.is_empty() or not ready(body):
		return body
	var sig := sig_of(list)
	var m = made.get(body)
	if (m == null or int(m.sig) != sig) and job.is_empty():
		_start(body, sig, list)
	if m == null:
		return body
	var nm := body + TAG
	var s = v.sprites.get(nm)
	if s == null or s.tex != m.tex:
		s = (v.sprite(body) as Dictionary).duplicate()
		s.tex = m.tex
		v.sprites[nm] = s
	return nm

## Is the hurt hull on show (else damage.gd paints flat soot instead)?
func shown(body: String) -> bool:
	return made.has(body) and not wounds().is_empty()

## The hull's own voxels, read once.
func ready(body: String) -> bool:
	if src.has(body):
		return src[body] != null
	src[body] = null
	var f := FileAccess.open(DIR + body + ".json", FileAccess.READ)
	if f == null:
		return false
	var s = JSON.parse_string(f.get_as_text())
	if not (s is Dictionary) or not s.get("volume_atlas", false):
		return false
	var im: Image = Packed.source(DIR + body + ".png")
	if im == null or im.is_empty():
		return false
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	src[body] = {"w": int(s.w), "h": int(s.h), "d": int(s.depth), "fine": float(s.get("fine", 1.0)), "px": im.get_data()}
	return true

func _start(body: String, sig: int, list: Array):
	var out := {"px": PackedByteArray()}
	var mine: Array = list.duplicate(true)
	var from: Dictionary = src[body]
	job = {"body": body, "sig": sig, "out": out,
		"id": WorkerThreadPool.add_task(func(): out.px = carve(from, mine), false, "hull marks")}

## Take in a finished hull.
func _take():
	if not job.is_empty() and WorkerThreadPool.is_task_completed(int(job.id)):
		WorkerThreadPool.wait_for_task_completion(int(job.id))
		var q: Dictionary = src[job.body]
		var im := Image.create_from_data(int(q.w) * (1 + int(q.d)), int(q.h), false, Image.FORMAT_RGBA8, job.out.px)
		var m = made.get(job.body)
		if m == null or Packed.on:
			made[job.body] = {"sig": job.sig, "tex": Packed.of(im, int(q.w), int(q.h), int(q.d))}
		else:
			m.tex.update(im)
			m.sig = job.sig
		job = {}

## Once a frame in space: forget hulls you no longer fly.
func step():
	_take()
	if job.is_empty() and not src.is_empty():
		var key: String = Refit.model_of(g.S, int(g.S.hull_id), g.db)
		for b in src.keys():
			if str(b).trim_suffix("_bare") != key or wounds().is_empty():
				src.erase(b)
				made.erase(b)

## The game is closing or the state is thrown away: let the worker finish.
func stop():
	if not job.is_empty():
		WorkerThreadPool.wait_for_task_completion(int(job.id))
		job = {}

# ---------------------------------------------------------------- places

static func _at(q: Dictionary, x: int, y: int, z: int) -> int:
	return (y * int(q.w) * (1 + int(q.d)) + x + int(q.w) * (1 + z)) * 4

## The top of a column (0: nothing there).
static func top(q: Dictionary, x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= int(q.w) or y >= int(q.h):
		return 0
	var i := (y * int(q.w) * (1 + int(q.d)) + x) * 4
	return int(q.px[i]) if int(q.px[i + 3]) > 127 else 0

## Where a shot from this side first meets the hull: from is the way to the
## shooter in the hull's own frame (x ahead, y to starboard), side how far off
## the middle it comes in, -1..1, into how far across the plating it goes
## before it bites, 0..1. Returns a wound's x and y.
static func entry(q: Dictionary, from: Vector2, side: float, into := 0.4) -> Vector2:
	var half := Vector2(float(q.w), float(q.h)) * 0.5
	var d := from.normalized() if from.length() > 0.001 else Vector2.RIGHT
	var n := d.orthogonal()
	var wide: float = absf(n.x) * half.x + absf(n.y) * half.y
	for tries in range(4):
		var p := half + n * side * wide * 0.6 + d * half.length()
		for i in range(int(half.length() * 2.0)):
			if top(q, int(p.x), int(p.y)) > 0:
				p = p.lerp(half + n * side * wide * 0.4, into)      # in from the edge, onto the plating
				var c := land(q, int(p.x), int(p.y))
				return (Vector2(c) + Vector2(0.5, 0.5) - half) / half
			p -= d
		side *= 0.5                                       # it went by: nearer the middle
	return Vector2.ZERO

## The nearest place toward the middle that has hull.
static func land(q: Dictionary, x: int, y: int) -> Vector2i:
	var p := Vector2(x, y)
	var mid := Vector2(float(q.w), float(q.h)) * 0.5
	for i in range(int(mid.length())):
		if top(q, int(p.x), int(p.y)) > 0:
			return Vector2i(p)
		p = p.move_toward(mid, 1.0)
	return Vector2i(mid)

static func cells(q: Dictionary, w: Dictionary) -> Vector2i:
	return land(q, int((float(w.x) * 0.5 + 0.5) * int(q.w)), int((float(w.y) * 0.5 + 0.5) * int(q.h)))

## Radius of a wound in the hull's own voxels.
static func radius(q: Dictionary, k: float) -> float:
	return sqrt(float(q.w) * float(q.h)) * lerpf(0.06, 0.125, clampf(k, 0.0, 1.0))

## A wound's place on the hull: [x, y, z] in world px at scale 1, from its middle.
func spot(body: String, w: Dictionary) -> Vector3:
	var q = src.get(body)
	if q == null:
		var s: Vector2 = g.vworld.layer.size_of(body) * 0.5 if g.get("vworld") != null and g.vworld != null else Vector2(40, 24)
		return Vector3(float(w.x) * s.x, float(w.y) * s.y, 12.0)
	var c := cells(q, w)
	var u := 1.5 * float(q.fine)
	return Vector3((c.x + 0.5 - int(q.w) * 0.5) * u, (c.y + 0.5 - int(q.h) * 0.5) * u, top(q, c.x, c.y) * u)

## How wide a wound is, in world px at scale 1.
func width(body: String, w: Dictionary) -> float:
	var q = src.get(body)
	return radius(q, float(w.k)) * 3.0 * float(q.fine) if q != null else 14.0

# --------------------------------------------------------------- cutting

static func _put(px: PackedByteArray, i: int, m: int):
	px[i] = m
	px[i + 1] = 0
	px[i + 2] = 0
	px[i + 3] = 255

## The hull with its wounds cut into it. Runs on a worker: touches nothing else.
static func carve(q: Dictionary, list: Array) -> PackedByteArray:
	var px: PackedByteArray = q.px.duplicate()
	var got := {"w": q.w, "h": q.h, "d": q.d, "px": px}
	for w in list:
		var c := cells(q, w)
		hole(got, c, top(q, c.x, c.y) - 1, radius(q, float(w.k)), int(w.s), not w.p and float(w.t) < HOT_T)
	for w in list:
		if w.p:
			var c2 := cells(q, w)
			patch(got, q, c2, radius(q, float(w.k)), int(w.s))
	return got.px

## Tear a hole: c its middle, cz the height of the skin there. y0, y1: only
## these rows of it (columns don't look at each other, so it can go in parts).
static func hole(q: Dictionary, c: Vector2i, cz: int, r: float, sd: int, hot: bool, y0 := 0, y1 := 1 << 20):
	var px: PackedByteArray = q.px
	q.px = PackedByteArray()                    # the only holder, so writing doesn't copy it
	var W := int(q.w)
	var H := int(q.h)
	var D := int(q.d)
	var row := W * (1 + D) * 4
	var no := FastNoiseLite.new()
	no.seed = sd
	no.noise_type = FastNoiseLite.TYPE_VALUE
	no.fractal_octaves = 2
	no.frequency = 0.16
	var reach := int(r * 1.9) + 1
	var deep := r * 0.8                         # shallower than it is wide
	var floor_z := cz - deep * 0.62
	for y in range(maxi(maxi(0, y0), c.y - reach), mini(mini(H, y1), c.y + reach + 1)):
		for x in range(maxi(0, c.x - reach), mini(W, c.x + reach + 1)):
			var i0 := y * row + x * 4
			if px[i0 + 3] < 128:
				continue
			var h := int(px[i0])
			var flat := Vector2(x - c.x, y - c.y).length() / r
			var n := no.get_noise_2d(x, y)          # -1..1
			var wob := 1.0 + 0.42 * n
			var burnt := flat < 1.75 * (1.0 + 0.55 * n)
			if not burnt and flat > wob * 1.15:
				continue
			var hole_top := -1
			var low := D
			for z in range(mini(h, D) - 1, -1, -1):
				var i := i0 + W * (1 + z) * 4
				if px[i + 3] < 128:
					continue
				low = z
				var dz := float(z - cz) / deep
				var e := sqrt(flat * flat + dz * dz) / (wob + 0.12 * no.get_noise_3d(x * 2, y * 2, z * 2))
				if e > 1.0:
					if e < 1.11:
						var pick := clampi(int((no.get_noise_2d(x * 1.4 + 90, y * 1.4 + z) + 0.45) * 3.3), 0, 2)
						if hot:                        # brightest on the lip, dull behind it
							px[i] = GLOW[0] if e < 1.03 and pick == 0 else (GLOW[1] if e < 1.07 and pick < 2 else GLOW[2])
						else:
							px[i] = COLD[pick]
					elif burnt and z >= h - 3 and px[i] != SOOT:
						px[i] = SOOT if flat < 1.35 * (1.0 + 0.5 * n) else GRIME
					if float(z) < cz - deep:
						break
					continue
				if float(z) <= floor_z:
					px[i] = DARK
					hole_top = maxi(hole_top, z)
				elif (posmod(x, 11) < 2 or posmod(y, 13) < 2) and float(z) <= cz - deep * 0.36:
					px[i] = RIB
					hole_top = maxi(hole_top, z)
				else:
					var wire := -1
					for j in range(3):
						if absf(y - (c.y + (j - 1) * r * 0.42 + 2.0 * sin(x * 0.35 + j))) < 0.8 and absi(z - int(cz - deep * 0.45) - j % 2) < 1:
							wire = j
					if wire >= 0:
						px[i] = WIRES[wire]
						hole_top = maxi(hole_top, z)
					else:
						px[i] = 0
						px[i + 3] = 0
			_column(px, i0, W, h, D, flat < wob)
	q.px = px

## Bring a column's entry in the data map back in line with its voxels.
static func _column(px: PackedByteArray, i0: int, W: int, h: int, D: int, inside: bool):
	for z in range(mini(h, D) - 1, -1, -1):
		var i := i0 + W * (1 + z) * 4
		if px[i + 3] > 127 and px[i] > 0:
			px[i0] = z + 1
			px[i0 + 1] = px[i]
			if inside and z + 1 < h:
				px[i0 + 2] = int(px[i0 + 2] * 0.62)      # little light down there
			return
	px[i0] = 0
	px[i0 + 1] = 0
	px[i0 + 3] = 0

## A plate or two over a hole, on a bed of foam. whole: the hull before it was hit.
static func patch(q: Dictionary, whole: Dictionary, c: Vector2i, r: float, sd: int):
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var px: PackedByteArray = q.px
	q.px = PackedByteArray()
	var W := int(q.w)
	var D := int(q.d)
	var row := W * (1 + D) * 4
	var tops: Array = []
	for y in range(c.y - int(r * 0.6), c.y + int(r * 0.6) + 1, 2):
		for x in range(c.x - int(r * 0.6), c.x + int(r * 0.6) + 1, 2):
			var t := top(whole, x, y)
			if t > 0:
				tops.append(t)
	tops.sort()
	var z0 := clampi((int(tops[int(tops.size() * 0.6)]) if not tops.is_empty() else 4) - 1, 0, D - 4)
	var list: Array = []            # [centre, half, material, height]
	list.append([c, Vector2i(int(r * 0.95), int(r * 0.7)), PLATES[rng.randi() % 3], 0])
	if r > 9.0:
		list.append([c + Vector2i(int(r * rng.randf_range(-0.6, 0.6)), int(r * 0.55) * (1 if rng.randf() < 0.5 else -1)), Vector2i(int(r * 0.6), int(r * 0.45)), PLATES[rng.randi() % 3], 1])
	for it in list:
		var m: Vector2i = it[0]
		var hf: Vector2i = it[1]
		for y in range(m.y - hf.y - 2, m.y + hf.y + 3):
			for x in range(m.x - hf.x - 2, m.x + hf.x + 3):
				if x < 2 or y < 2 or x >= W - 2 or y >= int(q.h) - 2:
					continue
				var dx := hf.x - absi(x - m.x)
				var dy := hf.y - absi(y - m.y)
				var i0 := y * row + x * 4
				var over := dx < 0 or dy < 0
				if over and (rng.randf() < 0.35 or top(whole, x, y) == 0):
					continue
				var z := z0 + int(it[3]) + (0 if over else 1)
				var mat: int = FOAM
				if not over:
					mat = int(it[2])
					if dx == 0 or dy == 0:
						mat = WELD
					elif (dx == 2 and posmod(y - m.y, 5) == 0) or (dy == 2 and posmod(x - m.x, 5) == 0):
						mat = DARK
				for zz in range(maxi(0, z - 3), z + 1):
					_put(px, i0 + W * (1 + zz) * 4, mat)
				if px[i0 + 3] < 128 or int(px[i0]) <= z:
					px[i0] = z + 1
					px[i0 + 1] = mat
					px[i0 + 2] = 225
					px[i0 + 3] = 255
	q.px = px
