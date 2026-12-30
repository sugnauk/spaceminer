extends RefCounted
## Dust, scorch and cracks where a blow of something huge went, over just the
## ground that hurt, for a second after it. Nothing shows before a blow: how
## it winds up is the warning, and this is how you learn how far it reached.
##
## step() takes the blows that are on their way each frame (a giant's marks():
## see planets/giants/giant_hunt.gd) and lays a scar when one of them lands,
## and behind one that runs on over the ground, as it runs. draw() goes under
## the voxels. Each scar is one mesh, made once.

const LIFE := 1.25                # s until it is gone
const MOST := 9
const SPREAD := 0.13              # s it takes to be thrown out as far as it goes
const DARK := Color(0.03, 0.02, 0.02)

var tone := Color(0.80, 0.70, 0.54)
var thin := false                 # out in space: dust, and no ground to crack
var drift := Vector2.ZERO         # what carries it off, units a second
var scars: Array = []             # {mesh, c, t}
var near := Callable()            # is this place on the screen, give or take this much
var lift := Callable()            # how far up the screen the ground is drawn there
var rng := RandomNumberGenerator.new()
var seen: Array = []              # the blows of the last step: {m, from, ran}

func _init(col: Color, up := Callable()):
	tone = col
	lift = up
	rng.seed = 91

## Whatever was on its way isn't coming.
func drop():
	seen = []

func step(marks: Array, dt: float):
	for x in scars:
		x.t = float(x.t) + dt
		x.c = (x.c as Vector2) + drift * dt
	scars = scars.filter(func(x): return float(x.t) < LIFE)
	var now: Array = []
	for m in marks:
		if _passes(m):
			continue
		var was := _same(m)
		var n := {"m": m, "from": _front(m), "ran": false}
		if not was.is_empty() and float(m.k) >= 1.0 and float(was.m.k) >= 1.0:
			n.from = was.from
			n.ran = was.ran
			_run(n)
		now.append(n)
	for x in seen:
		if float(x.m.k) >= 0.9:
			_landed(x)
	seen = now

## Not something that leaves a print: a wave shows itself as it runs, a beam
## and a surge do too, and a blow over the whole field has no edge to learn.
func _passes(m: Dictionary) -> bool:
	for k in ["ring", "wait", "orb", "surge", "tide", "beam"]:
		if m.has(k):
			return true
	return m.has("nova") and not (m.has("band") or m.has("spin"))

func _kind(m: Dictionary) -> String:
	return "gap" if m.has("gap") else "to" if m.has("to") else "a0" if m.has("a0") else "band" if m.has("band") else "disc"

## How far a blow that runs on has come.
func _front(m: Dictionary):
	return float(m.get("at", m.a0)) if m.has("a0") else m.p

func _same(m: Dictionary) -> Dictionary:
	var kind := _kind(m)
	for i in range(seen.size()):
		var o: Dictionary = seen[i].m
		if _kind(o) != kind or str(o.get("id", "")) != str(m.get("id", "")) or float(m.k) < float(o.k) - 0.5:
			continue
		var fits := true
		if not m.has("id"):
			match kind:
				"to":
					fits = (o.to as Vector2).distance_to(m.to) < 90.0
				"a0":
					fits = (o.p as Vector2).distance_to(m.p) < 130.0 and absf(float(o.a1) - float(m.a1)) < 0.8
				"disc":
					fits = (o.p as Vector2).distance_to(m.p) < 80.0 and absf(float(o.r) - float(m.r)) < 14.0
		if fits:
			return seen.pop_at(i)
	return {}

func _run(n: Dictionary):
	var m: Dictionary = n.m
	if m.has("to"):
		var on: Vector2 = m.p - n.from
		if on.length() > 60.0 and on.dot(m.to - n.from) > 0.0:
			line(n.from, m.p, float(m.r), not n.ran)
			n.from = m.p
			n.ran = true
	elif m.has("a0"):
		var a: float = _front(m)
		if absf(a - float(n.from)) > 0.35:
			fan(m.p, float(m.get("in", 0.0)), float(m.r), n.from, a)
			n.from = a
			n.ran = true

func _landed(x: Dictionary):
	var m: Dictionary = x.m
	var lo := float(m.get("in", 0.0))
	match _kind(m):
		"to":
			if not x.ran:
				line(m.p, m.to, float(m.r))
			elif (m.p as Vector2).distance_to(x.from) > 14.0:
				line(x.from, m.p, float(m.r), false)
		"a0":
			if not x.ran:
				fan(m.p, lo, float(m.r), m.a0, m.a1)
			elif absf(float(m.a1) - float(x.from)) > 0.05:
				fan(m.p, lo, float(m.r), x.from, m.a1)
		"gap":
			fan(m.p, 0.0, float(m.r), float(m.gap) + float(m.w), float(m.gap) - float(m.w) + TAU)
		_:
			fan(m.p, lo if not m.has("spin") else float(m.r) * 0.35, float(m.r), 0.0, TAU)

# --------------------------------------------------------------- the shapes

func disc(c: Vector2, r: float):
	fan(c, 0.0, r, 0.0, TAU)

## Round c from a0 to a1, from lo out to hi.
func fan(c: Vector2, lo: float, hi: float, a0: float, a1: float):
	if near.is_valid() and not near.call(c, hi):
		return
	var n := clampi(int(absf(a1 - a0) * hi / 22.0), 6, 40)
	var rails: Array = []
	for i in range(n + 1):
		var d := Vector2.from_angle(lerpf(a0, a1, float(i) / n))
		rails.append([c + d * lo, c + d * hi])
	var cracks: Array = []
	var m := clampi(int(absf(a1 - a0) * 2.2), 2, 13)
	for i in range(m):
		var a := lerpf(a0, a1, (i + rng.randf_range(0.2, 0.8)) / m)
		var l: Array = []
		var from := lerpf(lo, hi, rng.randf_range(0.02, 0.22))
		var to := lerpf(from, hi, rng.randf_range(0.55, 1.0))
		for j in range(5):
			l.append(c + Vector2.from_angle(a + rng.randf_range(-0.09, 0.09) * j * 0.5) * lerpf(from, to, j / 4.0))
		cracks.append(l)
	_lay(rails, c, cracks, lo > 1.0, absf(a1 - a0) < TAU - 0.01)

## A long blow from a to b, r to either side. head: its near end shows too.
func line(a: Vector2, b: Vector2, r: float, head := true):
	var l := a.distance_to(b)
	if l < 4.0 or near.is_valid() and not near.call(a.lerp(b, 0.5), l * 0.5 + r):
		return
	var side := (b - a).normalized().orthogonal() * r
	var n := clampi(int(l / 40.0), 1, 16)
	var rails: Array = []
	var crack: Array = []
	var cracks: Array = [crack]
	for i in range(n + 1):
		var p := a.lerp(b, float(i) / n)
		rails.append([p - side, p + side])
		crack.append(p + side * rng.randf_range(-0.35, 0.35))
		if i > 0 and rng.randf() < 0.6:
			var s := -1.0 if rng.randf() < 0.5 else 1.0
			cracks.append([crack[i], crack[i] + side * s * 0.4 + (b - a) / n * 0.2, p + side * s * rng.randf_range(0.6, 0.95) + (b - a) / n * 0.4])
	_lay(rails, a.lerp(b, 0.5), cracks, true, head)

## The ground between two rails: dark, cracked, with dust thick along its edge.
## inner: that rail is an edge as well. ends: so are the first and last rungs.
func _lay(rails: Array, c: Vector2, cracks: Array, inner: bool, ends: bool):
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var up := Vector2(0, float(lift.call(c))) if lift.is_valid() else Vector2.ZERO
	var at := func(p: Vector2) -> Vector2:
		return p - c - (Vector2(0, float(lift.call(p))) - up if lift.is_valid() else Vector2.ZERO)
	var quad := func(a: Vector2, b: Vector2, d: Vector2, e: Vector2, ca: Color, cb: Color):
		pts.append_array([a, b, d, a, d, e])
		cols.append_array([ca, cb, cb, ca, cb, ca])
	var grey := tone.lerp(DARK, 0.80)
	var in_ := Color(grey, 0.34)
	var out_ := Color(grey, 0.52)
	var lo: Array = []
	var hi: Array = []
	for r in rails:
		lo.append(at.call(r[0]))
		hi.append(at.call(r[1]))
	for i in range(0 if thin else rails.size() - 1):
		quad.call(lo[i], hi[i], hi[i + 1], lo[i + 1], in_ if not inner else out_, out_)
	for l in cracks if not thin else []:
		for i in range(l.size() - 1):
			var a: Vector2 = at.call(l[i])
			var b: Vector2 = at.call(l[i + 1])
			var w := (b - a).normalized().orthogonal() * lerpf(2.4, 0.7, float(i) / l.size())
			quad.call(a - w, a + w, b + w * 0.7, b - w * 0.7, Color(DARK, 0.85), Color(DARK, 0.75))
	var edges: Array = [hi]
	if inner:
		edges.append(lo)
	if ends:
		edges.append([lo[0], hi[0]])
		edges.append([lo[-1], hi[-1]])
	var long := 0.0
	for e in edges:
		for i in range(e.size() - 1):
			long += (e[i] as Vector2).distance_to(e[i + 1])
	var gap := maxf(4.0, long / 260.0)
	for e in edges:
		for i in range(e.size() - 1):
			var a: Vector2 = e[i]
			var b: Vector2 = e[i + 1]
			for j in range(int(a.distance_to(b) / gap) + 1):
				var p := a.lerp(b, rng.randf())
				var deep := rng.randf()
				p = p.lerp(Vector2.ZERO, minf(0.5, 26.0 * deep * deep / maxf(20.0, p.length())))
				var z := rng.randf_range(2.2, 6.2) * (1.0 - 0.4 * deep)
				var k := Color(tone.darkened(rng.randf() * 0.3), 0.92 - 0.55 * deep)
				quad.call(p + Vector2(-z, -z) * 0.5, p + Vector2(z, -z) * 0.5, p + Vector2(z, z) * 0.5, p + Vector2(-z, z) * 0.5, k, k)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	scars.append({"mesh": mesh, "c": c - up, "t": 0.0})
	if scars.size() > MOST:
		scars.pop_front()

func draw(ci: CanvasItem):
	for x in scars:
		var t: float = x.t
		var go := 1.0 - pow(1.0 - clampf(t / SPREAD, 0.0, 1.0), 2.0)
		ci.draw_mesh(x.mesh, null, Transform2D(0.0, Vector2.ONE * lerpf(0.72, 1.0, go), 0.0, x.c), Color(1, 1, 1, minf(1.0, (1.0 - t / LIFE) * 1.8) * go))

## A wave as it runs out over the ground, l from c: dust it carries along.
## k: how strong it still is.
func wave(ci: CanvasItem, c: Vector2, l: float, k: float):
	ci.draw_arc(c, maxf(4.0, l - 7.0), 0.0, TAU, 72, Color(tone, 0.20 * k), 14.0)
	var n := clampi(int(l * TAU / 9.0), 12, 150)
	for i in range(n):
		var h := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var p := c + Vector2.from_angle(TAU * (i + h) / n) * (l - 12.0 * h * h)
		var z := 2.5 + 4.5 * h
		ci.draw_rect(Rect2(p - Vector2(z, z) * 0.5, Vector2(z, z)), Color(tone.darkened(0.25 * h), (0.85 - 0.5 * h) * minf(1.0, k + 0.25)))
