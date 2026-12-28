extends RefCounted
## The Ice kraken's body: arms strung along curves that are bent by angle, and
## a head with a long mantle behind it, every part turned live (art/limbs.gd).
## giants/kraken.gd says how each arm is held and what the head does; this only
## puts the parts there. Models: art/voxel/pipeline/giant_kraken.py.
##
## Positions are (x, y, height), world units.

const Limbs := preload("res://src/art/limbs.gd")
const Line := preload("res://src/planets/giants/worm_body.gd")
const N := "vx_gb_krak_"
const VOX := 1.5
const LINKS := 20                 # lengths of a whole arm, before its tip
const GAP := 13.0                 # voxels between two, at full size
const AR := 15.0                  # an arm's half thickness, in voxels
const AXIS := Vector3(0, 0, 19)
const TIP := Vector3(-38, 0, 15)
const HEAD := 1.5                 # how much bigger than its models the head is drawn
const EYE := Vector3(9, 24, 13)
const MID := Vector3(0, 0, 20)    # the skull's pivot

## How an arm is held: how steep it runs at six places from root to tip, in
## degrees off the ice towards the way it faces (90 straight up, more leans back).
const POSES := {
	"under": [90.0, 90.0, 90.0, 90.0, 90.0, 90.0],
	"up": [92.0, 98.0, 100.0, 84.0, 34.0, -30.0],
	"hook": [88.0, 84.0, 92.0, 120.0, 175.0, 235.0],
	"rear": [96.0, 112.0, 124.0, 116.0, 92.0, 60.0],
	"cock": [100.0, 124.0, 140.0, 134.0, 118.0, 96.0],
	"slam": [86.0, 62.0, 34.0, 14.0, 4.0, -2.0],
	"flat": [70.0, 8.0, -6.0, 0.0, 0.0, 0.0],
	"heave": [84.0, 60.0, 10.0, -42.0, -64.0, -30.0],
	"hold": [92.0, 104.0, 112.0, 96.0, 50.0, -40.0],
	"fling": [88.0, 74.0, 56.0, 40.0, 26.0, 20.0],
	"beat": [90.0, 66.0, 6.0, -48.0, -70.0, -20.0],
	"poke": [90.0, 90.0, 88.0, 90.0, 94.0, 88.0],
	"limp": [80.0, 60.0, 20.0, -30.0, -70.0, -80.0],
	"grip": [66.0, 20.0, -16.0, -4.0, 6.0, 2.0]}

static func pose(a: String, b := "", k := 0.0) -> Array:
	var p: Array = POSES[a]
	if b == "" or k <= 0.0:
		return p
	var q: Array = POSES[b]
	return range(6).map(func(i): return lerpf(p[i], q[i], k))

static func _knot(p: Array, u: float) -> float:
	var x := clampf(u, 0.0, 1.0) * (p.size() - 1)
	var i := mini(int(x), p.size() - 2)
	return lerpf(p[i], p[i + 1], smoothstep(0.0, 1.0, x - i) * 0.5 + (x - i) * 0.5)

static func size(u: float) -> float:
	return lerpf(1.06, 0.50, pow(clampf(u, 0.0, 1.0), 0.9))

## Runs an arm out from `base`. o: bear (the way it faces), pitch [6] (POSES),
## turn [n] (radians round, at places along it), wave (how much it sways), t,
## rest (0..1: how far it has settled on the ice), ground (Callable), from, to
## (which part of the arm, 0..1; a cut one ends early), big,
## jolt (seconds since it struck the ice, under 0 for none).
## Gives [[place, way, its back, size, how far along], ...]; the last is the tip's root.
static func arm(base: Vector3, o: Dictionary) -> Array:
	var out: Array = []
	var p := base
	var bear: float = o.get("bear", 0.0)
	var pitch: Array = o.pitch
	var turn: Array = o.get("turn", [0.0, 0.0])
	var wave: float = o.get("wave", 0.0)
	var t: float = o.get("t", 0.0)
	var rest: float = o.get("rest", 0.0)
	var big: float = o.get("big", 1.0)
	var jolt: float = o.get("jolt", -1.0)
	var ground: Callable = o.get("ground", Callable())
	var links: int = o.get("links", LINKS)
	var a0 := int(round(float(o.get("from", 0.0)) * links))
	var a1 := int(round(float(o.get("to", 1.0)) * links))
	for i in range(links + 1):
		var u := float(i) / links
		var s := size(u) * big
		var sw := wave * (0.25 + u)
		var th := deg_to_rad(_knot(pitch, u)) + sw * 0.34 * sin(t * 1.9 - u * 5.0)
		var yw := bear + _knot(turn, u) + sw * 0.55 * sin(t * 1.3 - u * 4.2 + 1.0)
		var f := Vector3(cos(yw), sin(yw), 0)
		var d := f * cos(th) + Vector3(0, 0, sin(th))
		var b := Vector3(0, 0, cos(th)) - f * sin(th)
		if i < a0:
			continue
		if i > a1:
			break
		var q := p
		if ground.is_valid():
			var low: float = float(ground.call(Vector2(p.x, p.y))) + AR * 0.86 * VOX * s
			var k := rest * smoothstep(0.10, 0.28, u) if a0 == 0 else rest
			q.z = maxf(lerpf(p.z, low, k), low if u > 0.2 else -INF)
		if jolt >= 0.0 and jolt < 0.75:                 # it came down: the blow runs out along it, and the tip whips
			var x := (u - jolt / 0.42 * 1.15 + 0.1) / 0.13
			q.z += (16.0 + 34.0 * u) * exp(-x * x) * (1.0 - jolt * 0.9) * smoothstep(0.12, 0.3, u)
		out.append([q, d, b, s, u])
		p += d * GAP * VOX * s
	return out

## Draws an arm. list from arm(). o: flash, ground (Callable: the height it is
## buried to), cut (its end is a stump), root_cut (the end nearer its root is),
## order (added to each).
static func draw_arm(v, list: Array, o: Dictionary):
	var ground: Callable = o.ground
	var parts: Array = []
	var n := list.size()
	for i in range(n):
		var q: Array = list[i]
		var p: Vector3 = q[0]
		var low: float = ground.call(Vector2(p.x, p.y))
		var w := Limbs.aim(q[1], q[2])
		if i == n - 1 and not bool(o.get("cut", false)):
			parts.append(["arm_tip", p, w, TIP, float(q[3]) * 1.16, low, 0.0])
			continue
		if p.z + AR * VOX * 1.5 < low:
			continue
		var j := int(round(float(q[4]) * LINKS))
		var what := "arm_c" if float(q[4]) > 0.74 else "arm_a" if j % 2 == 0 else "arm_b"
		if i == n - 1:
			what = "arm_x"
		elif i == 0 and bool(o.get("root_cut", false)):
			what = "arm_x"
			w = Basis(-w.x, -w.y, w.z)
		parts.append([what, p, w, AXIS, q[3], low, 1.15 * exp(-pow((float(q[4]) - 0.42) / 0.15, 2.0))])          # a light deep in the arm, fading both ways
	lay(v, parts, float(o.get("flash", 0.0)), float(o.get("order", 0.0)))

## Draws parts as they lie from the camera, among what stands on the ice: each
## in front of whatever stands no nearer than it, and of the parts behind it. One with a seventh
## entry glows that much of what the others do, to be shot at.
static func lay(v, parts: Array, flash: float, more := 0.0):
	parts.sort_custom(func(a, b): return v.near(a[1]) < v.near(b[1]))
	var last := -INF
	var gild: float = v.gild
	for a in parts:
		v.gild = gild * (float(a[6]) if a.size() > 6 else 1.0)
		last = maxf(last + 0.02, (a[1] as Vector3).y + more)
		v.put_limb(N + str(a[0]), a[1], a[2], a[3], a[4], flash, last, a[5])
	v.gild = gild

# ---------------------------------------------------------------- the head

static func skull_way(look: Vector3, roll := 0.0) -> Basis:
	var d := look.normalized()
	return Limbs.aim(d, Vector3(0, 0, 1) - Vector3(d.x, d.y, 0) * 0.3) * Basis(Vector3(1, 0, 0), roll)

## A point of the skull in the world, from its middle, in its voxels.
static func head_at(o: Dictionary, q: Vector3) -> Vector3:
	return (o.head as Vector3) + skull_way(o.look, float(o.get("roll", 0.0))) * q * VOX * HEAD * float(o.get("scale", 1.0))

## Draws head and body. o: head (Vector3, the skull's middle), look (Vector3),
## roll, open (beak 0..1), shut (lids 0..1), aim (Vector3: what the eyes look
## at), lost {"crown", "fins", "eye"}, body [Vector3]: its curve from the skull
## back, or left out; flap (radians), arms [list from arm()] round the beak,
## glow, flash, ground (Callable), order; gild {"crown", "fins", "eye": how
## strongly it glows gold}.
static func draw(v, o: Dictionary):
	var eye := Vector3(0, v.view_tan, 1).normalized()
	var look: Vector3 = (o.look as Vector3).normalized()
	var k := HEAD * float(o.get("scale", 1.0))
	var low: Callable = o.ground
	var fl: float = o.get("flash", 0.0)
	var n := [0]
	var gild: Dictionary = o.get("gild", {})
	var put := func(what: String, p: Vector3, b: Basis, pivot: Vector3, s := 1.0):
		n[0] += 1
		v.gild = float(gild.get("eye" if what in ["eye", "lid", "brow"] else "fins" if what.begins_with("fin") else "crown" if what.begins_with("mantle") else "", 0.0))
		v.put_limb(N + what, p, b, pivot, s, fl, float(o.order) + n[0] * 0.02, low.call(Vector2(p.x, p.y)))
	var toward := look.dot(eye) > -0.05
	var arms := func(side: float):
		for a in o.get("arms", []):
			if signf((a[0][0] as Vector3).y - (o.head as Vector3).y + 0.01) != side:
				continue
			for i in range(a.size()):
				var j: int = i if toward else a.size() - 1 - i
				var q: Array = a[j]
				var w := Limbs.aim(q[1], q[2])
				if j == a.size() - 1:
					put.call("arm_tip", q[0], w, TIP, float(q[3]) * 1.1)
				else:
					put.call("arm_c", q[0], w, AXIS, q[3])
	if toward:
		_mantle(put, o, k, true, eye)
		skull(put, o.head, skull_way(look, float(o.get("roll", 0.0))), o, eye, k)
		arms.call(-1.0)
		arms.call(1.0)
	else:
		arms.call(-1.0)
		arms.call(1.0)
		skull(put, o.head, skull_way(look, float(o.get("roll", 0.0))), o, eye, k)
		_mantle(put, o, k, false, eye)
	v.gild = 0.0
	var hot: float = o.get("glow", 0.5)
	if hot > 0.02:
		for s in [-1.0, 1.0]:
			if s > 0.0 and (o.get("lost", {}) as Dictionary).has("eye"):
				continue
			var p := head_at(o, EYE * Vector3(1.6, s * 1.3, 1))
			v.add_light(Vector2(p.x, p.y - p.z * v.view_tan), 14.0, 150.0 * k / HEAD, Color(0.33, 0.94, 1.0), 0.8 * hot)

## The skull with all that moves on it, for the hunt and for a wall.
static func skull(put: Callable, at: Vector3, w: Basis, o: Dictionary, eye: Vector3, k: float):
	var u := VOX * k
	var lost: Dictionary = o.get("lost", {})
	var open: float = o.get("open", 0.0)
	var shut: float = o.get("shut", 0.0)
	var face := w.x.dot(eye) > -0.1
	var beak := func():
		var p := at + w * Vector3(18, 0, -6.5) * u
		var lower := func(): put.call("beak_l", p, w * Basis(Vector3(0, 1, 0), 0.10 + open * 0.62), Vector3(-11, 0, 13), k * 0.95)
		var upper := func(): put.call("beak_u", p, w * Basis(Vector3(0, 1, 0), -0.08 - open * 0.52), Vector3(-11, 0, 13), k * 0.95)
		if w.z.dot(eye) > 0.0:
			lower.call()
			upper.call()
		else:
			upper.call()
			lower.call()
	if not face:
		beak.call()
	var far := -1.0 if w.y.dot(eye) > 0.0 else 1.0
	put.call("skull", at, w, MID, k)
	if face:
		beak.call()
	for s in [far, -far]:
		var c := at + w * (EYE * Vector3(1, s, 1)) * u
		var out := (w * Vector3(0.62, 0.46 * s, 0.62)).normalized()
		var d := out
		if o.has("aim"):                                            # each eye follows you as far as its socket lets it
			d = ((o.aim as Vector3) - c).normalized()
			var off := out.angle_to(d)
			if off > 0.5:
				d = out.slerp(d, 0.5 / off)
		var gone: bool = s > 0.0 and lost.has("eye")
		if out.dot(eye) > -0.55:
			var ew := Limbs.aim(d, w.z)
			var lw := Limbs.aim(out, w.z)
			var c2: float = 0.55 if gone else shut
			var lids: Array = [Basis(lw.x, lw.y, -lw.z) * Basis(Vector3(0, 1, 0), lerpf(-1.05, 0.62, c2)), lw * Basis(Vector3(0, 1, 0), lerpf(-1.05, 0.62, c2))]
			for over in [false, true]:                              # a lid drawn back lies behind the ball
				for q in lids:
					if (q.z.dot(eye) > 0.25) == over:
						put.call("lid", c, q, Vector3(0, 0, 13), k * 1.28)
				if not over:
					put.call("eye_x" if gone else "eye", c, ew, Vector3(0, 0, 12), k * 1.28)
		var bw := w * Basis(Vector3(0, 1, 0), 0.05 + float(o.get("frown", 0.3)) * 0.30) * Basis(Vector3(1, 0, 0), -s * 0.12)
		put.call("brow", at + w * Vector3(3, 15.0 * s, 18.5) * u, Basis(bw.x, bw.y * -s, bw.z), Vector3(5, 0, 13), k)

static func _mantle(put: Callable, o: Dictionary, k: float, back_first: bool, eye: Vector3):
	if not o.has("body"):
		return
	var look: Vector3 = (o.look as Vector3).normalized()
	var hd: Vector3 = o.head
	var pts: Array = [hd, hd - look * 40.0 * VOX * k]
	pts.append_array(o.body)
	var line := Line.curve(pts, 9)
	var row: Array = []
	for d in [36.0, 63.0, 90.0, 126.0]:
		var one := Line.places(line, d * k, 1000.0, 1)
		if not one.is_empty():
			row.append(one[0])
	var lost: Dictionary = o.get("lost", {})
	var up := skull_way(look).z
	var ways: Array = []
	for r in row:                                                   # its back carried along the curve, without a twist
		var w := Limbs.aim(r[1], up)
		up = w.z
		ways.append(w)
	for j in range(row.size()):
		var i := row.size() - 1 - j if back_first else j
		var w: Basis = ways[i]
		var fins := func(over: bool):
			if i != 3:
				return
			for s in [-1.0, 1.0]:
				if ((w.y * s).dot(eye) > 0.0) != over:
					continue
				var a: float = float(o.get("flap", 0.0))
				var fw := w * Basis(Vector3(1, 0, 0), -s * a)
				put.call("fin_x" if lost.has("fins") else "fin", (row[i][0] as Vector3) + w * Vector3(9, 11.0 * s, 1) * VOX * k, Basis(fw.x, fw.y * -s, fw.z), Vector3(0, 21, 5), k * 1.12)
		fins.call(false)
		put.call("mantle_%d" % i + ("_x" if lost.has("crown") else ""), row[i][0], w, Vector3(0, 0, 24), k)
		fins.call(true)

## Short arms round the beak. t: time; reach 0..1: how far they stretch out;
## low: Callable, the ice they feel about on.
static func feelers(o: Dictionary, t: float, reach := 0.5) -> Array:
	var w := skull_way(o.look, float(o.get("roll", 0.0)))
	var out: Array = []
	var k: float = o.get("scale", 1.0)
	for i in range(4):
		var s := -1.0 if i % 2 == 0 else 1.0
		var in_ := i / 2 == 0
		var at := (o.head as Vector3) + w * Vector3(17 if in_ else 12, (9.0 if in_ else 20.0) * s, -16.0) * VOX * HEAD * k
		var f := (w * Vector3(1.0, (0.35 if in_ else 1.1) * s, 0)).normalized()
		var p: Array = range(6).map(func(j): return lerpf([-35.0, -48.0, -30.0, 10.0, 55.0, 110.0][j], [-12.0, -18.0, -8.0, 0.0, 6.0, 14.0][j], reach))
		out.append(arm(at, {"bear": Vector2(f.x, f.y).angle(), "pitch": p, "turn": [0.0, 0.1 * s, 0.35 * s * sin(t * 0.9 + i)], "wave": 0.5, "t": t * 1.4 + i * 2.1,
			"big": (0.62 if in_ else 0.70) * k, "links": 7, "ground": o.ground}))
	return out
