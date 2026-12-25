extends RefCounted
## The Tinman's body: plate, furnace, boiler, sledge and Scatterhawk, every
## part turned live (art/limbs.gd) from one pose. duels/tinman.gd says what
## pose; this only puts the parts there. Models: art/voxel/pipeline/boss_tinman.py.
##
## A pose is a set of numbers in the models' voxels, in his own space: x his
## front, y his right, z up from the floor.
##   z, fwd         how high and how far forward he carries his hips
##   lean, side, turn   his chest: bowed forward, tipped to his right, twisted to his right
##   nod, look      his head, down and to his right, on top of that
##   rh, hd         where his right hand is, and which way the sledge points out of it
##   lh, gd         the same for his left hand and the gun
##   open           the furnace door, 0..1
##   wide, step     how far apart his feet are, and how far the left leads

const Limbs := preload("res://src/art/limbs.gd")
const N := "vx_tin_"
const VOX := 1.5
const HIP := 4.6                 # each hip out from the middle
const THIGH := 7.5
const SHIN := 7.5
const ANKLE := 2.0
const WAIST := 2.4               # chest above the hips
const SHOULDER := Vector3(0.2, 9.6, 14.6)
const ARM := 8.0
const FORE := 10.6               # elbow to the middle of the fist
const NECK := Vector3(0.8, 0, 17.6)
const HINGE := Vector3(8.0, -4.6, 4.0)
const DRUM := Vector3(-9.6, 0, 1.0)
const GRIP := 9.0                # his hand from the shaft's middle, towards its foot
const HEAD := 13.6               # the sledge's head from the shaft's middle

const REST := {"z": 16.4, "fwd": 0.0, "lean": 0.16, "side": 0.0, "turn": 0.0, "nod": 0.0, "look": 0.0,
	"rh": Vector3(6, 14, 15), "hd": Vector3(0.35, 0.30, 0.9), "lh": Vector3(12, -10, 19), "gd": Vector3(1, 0.1, -0.12), "open": 0.0, "wide": 6.6, "step": 2.0}

static func mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for q in REST:
		var x = a.get(q, REST[q])
		var y = b.get(q, REST[q])
		if REST[q] is Vector3 and q in ["hd", "gd"]:
			var u: Vector3 = (x as Vector3).normalized()
			var w: Vector3 = (y as Vector3).normalized()
			out[q] = u.slerp(w, k) if u.dot(w) > -0.999 else (w if k > 0.5 else u)
		else:
			out[q] = lerp(x, y, k)
	return out

## Where a joint bends between a and b (thigh and shin, arm and forearm).
static func bend(a: Vector3, b: Vector3, l0: float, l1: float, out: Vector3) -> Array:
	var d := b - a
	var far := (l0 + l1) * 0.995
	if d.length() > far:
		b = a + d.normalized() * far
		d = b - a
	var l := maxf(d.length(), absf(l0 - l1) + 0.5)
	var x := d.normalized()
	var u := (l0 * l0 - l1 * l1 + l * l) / (2.0 * l)
	var up := (out - x * out.dot(x)).normalized()
	return [a + x * u + up * sqrt(maxf(l0 * l0 - u * u, 0.0)), b]

## Works a pose out: every joint and axis, in the world. at: the floor under
## him; yaw; feet: [left, right] Vector3 where each stands, world.
static func rig(at: Vector3, yaw: float, q: Dictionary, feet: Array) -> Dictionary:
	var w := Basis(Vector3(0, 0, 1), yaw)
	var u := VOX
	var o := {"at": at, "way": w, "q": q}
	o.hip = at + w * Vector3(float(q.fwd), 0, float(q.z)) * u
	# his hips turn a little with his chest
	o.hway = w * Basis(Vector3(0, 0, 1), float(q.turn) * 0.35) * Basis(Vector3(0, 1, 0), float(q.lean) * 0.3) * Basis(Vector3(1, 0, 0), float(q.side) * 0.3)
	o.chest = w * Basis(Vector3(0, 0, 1), float(q.turn)) * Basis(Vector3(0, 1, 0), float(q.lean)) * Basis(Vector3(1, 0, 0), float(q.side))
	o.waist = (o.hip as Vector3) + (o.hway as Basis) * Vector3(0, 0, WAIST) * u
	o.neck = (o.waist as Vector3) + (o.chest as Basis) * NECK * u
	# he keeps his face up when he bows, as far as his neck goes
	o.hdway = w * Basis(Vector3(0, 0, 1), float(q.turn) * 0.6 + float(q.look)) * Basis(Vector3(0, 1, 0), float(q.lean) * 0.55 + float(q.nod))
	for s in [-1, 1]:
		var k := "r" if s > 0 else "l"
		var sh: Vector3 = (o.waist as Vector3) + (o.chest as Basis) * (SHOULDER * Vector3(1, s, 1)) * u
		var hand: Vector3 = at + w * (q.rh if s > 0 else q.lh) * u
		var out: Vector3 = (o.chest as Basis) * Vector3(-0.35, s * 0.8, -0.75)
		var b := bend(sh, hand, ARM * u, FORE * u, out)
		o["sh_" + k] = sh
		o["el_" + k] = b[0]
		o["ha_" + k] = b[1]
		var hj: Vector3 = (o.hip as Vector3) + (o.hway as Basis) * Vector3(0, s * HIP, 0) * u
		var f: Vector3 = feet[0 if s < 0 else 1]
		var lb := bend(hj, f + Vector3(0, 0, ANKLE * u), THIGH * u, SHIN * u, w * Vector3(1, s * 0.35, 0.1))
		o["hj_" + k] = hj
		o["kn_" + k] = lb[0]
		o["an_" + k] = lb[1]
	o.hd = w * (q.hd as Vector3).normalized()
	o.gd = w * (q.gd as Vector3).normalized()
	return o

## The middle of the sledge's head, the fire in his chest, the gun's mouth, the boiler.
static func sledge(o: Dictionary) -> Vector3:
	return (o.ha_r as Vector3) + (o.hd as Vector3) * (GRIP + HEAD) * VOX

static func fire(o: Dictionary) -> Vector3:
	return (o.waist as Vector3) + (o.chest as Basis) * Vector3(8.0, 0, 9.2) * VOX

static func muzzle(o: Dictionary) -> Vector3:
	return (o.ha_l as Vector3) + (o.gd as Vector3) * 15.0 * VOX

static func drum(o: Dictionary) -> Vector3:
	return (o.waist as Vector3) + (o.chest as Basis) * (DRUM + Vector3(0, 0, 8)) * VOX

static func stack(o: Dictionary, s: float) -> Vector3:
	return (o.waist as Vector3) + (o.chest as Basis) * (DRUM + Vector3(-3.4, 7.2 * s, 28)) * VOX

## Draws a rig. o besides: heat 0..2, lost {"pad": true, "gun": true, "sledge": true}, flash, order, ground,
## more: [[model, at, way, pivot, scale, middle]] for what else hangs on him.
static func draw(v, o: Dictionary):
	var fl: float = o.get("flash", 0.0)
	var heat: int = o.get("heat", 0)
	var lost: Dictionary = o.get("lost", {})
	var all: Array = []            # [near, model, at, way, pivot]
	var put := func(n: String, p: Vector3, b: Basis, pivot: Vector3, mid := Vector3.INF, bias := 0.0):
		all.append([v.near(p if mid == Vector3.INF else mid) + bias, n, p, b, pivot])
	var ch: Basis = o.chest
	var wa: Vector3 = o.waist
	put.call("hips", o.hip, o.hway, Vector3(0, 0, 3.6))
	put.call("torso_%d" % heat, wa, ch, Vector3.ZERO, wa + ch * Vector3(0, 0, 9) * VOX)
	put.call("boiler_%d" % heat, wa + ch * DRUM * VOX, ch, Vector3.ZERO, wa + ch * Vector3(-11, 0, 9) * VOX)
	var hinge := wa + ch * HINGE * VOX
	var dw := ch * Basis(Vector3(0, 0, 1), -2.3 * float(o.q.open))
	put.call("door", hinge, dw, Vector3(-0.6, -4.7, 0), hinge + dw * Vector3(0, 4.6, 5) * VOX, 2.0 if float(o.q.open) < 0.4 else 0.0)
	put.call("head", o.neck, o.hdway, Vector3(0, 0, 0.6), (o.neck as Vector3) + (o.hdway as Basis) * Vector3(0, 0, 5) * VOX)
	for s in [-1, 1]:
		var k := "r" if s > 0 else "l"
		var sh: Vector3 = o["sh_" + k]
		var el: Vector3 = o["el_" + k]
		var ha: Vector3 = o["ha_" + k]
		var up: Vector3 = ch.z
		var aw := Limbs.aim(el - sh, up)
		put.call("arm", sh, aw, Vector3(-4.0, 0, 5.0), sh.lerp(el, 0.5))
		var fw := Limbs.aim(ha - el, up)
		put.call("fore", el, fw, Vector3(-4.5, 0, 6.0), el.lerp(ha, 0.5))
		# a pauldron swings out with the arm it covers
		var lift := clampf((el - sh).normalized().dot(up) + 0.6, 0.0, 1.4)
		var pw := ch * Basis(Vector3(1, 0, 0), s * -(0.25 + lift * 0.55))
		var torn: bool = s > 0 and lost.has("pad")
		put.call("pad_x" if torn else "pad", sh, Basis(pw.x, pw.y * s, pw.z), Vector3(0, -1.6, -0.6), sh + pw * Vector3(0, s * 2.0, 5) * VOX)
		var tool: Vector3 = o.hd if s > 0 else o.gd
		put.call("fist", ha, Limbs.aim(ha - el, tool), Vector3(0, 0, 4), ha, 0.6)
		var hj: Vector3 = o["hj_" + k]
		var kn: Vector3 = o["kn_" + k]
		var an: Vector3 = o["an_" + k]
		var front: Vector3 = (o.way as Basis).x
		put.call("thigh", hj, Limbs.aim(kn - hj, front), Vector3(-3.75, 0, 5.4), hj.lerp(kn, 0.5))
		put.call("shin", kn, Limbs.aim(an - kn, front), Vector3(-3.75, 0, 5.7), kn.lerp(an, 0.5))
		var turn: float = o.get("toes", [0.0, 0.0])[0 if s < 0 else 1]
		put.call("foot", an - Vector3(0, 0, ANKLE * VOX), Basis(Vector3(0, 0, 1), turn) * Basis(Vector3(0, 1, 0), float(o.get("heel", [0.0, 0.0])[0 if s < 0 else 1])), Vector3(-1.5, 0, 0), an)
	if not lost.has("sledge"):
		var h: Vector3 = o.ha_r
		var d: Vector3 = o.hd
		var hw := Limbs.aim(d, (o.way as Basis).x if absf(d.z) > 0.7 else Vector3(0, 0, 1))
		put.call("hammer_%d" % heat, h, hw, Vector3(-GRIP, 0, 6), h + d * 14.0 * VOX)
	if not lost.has("gun"):
		put.call("gun", o.ha_l, Limbs.aim(o.gd), Vector3(-0.2, 0, 2.6), (o.ha_l as Vector3) + (o.gd as Vector3) * 5.0 * VOX)
	for x in o.get("more", []):
		all.append([v.near(x[5]), x[0], x[1], x[2], x[3], x[4], x[6] if x.size() > 6 else x[0]])
	all.sort_custom(func(a, b): return a[0] < b[0])
	var low: float = o.get("ground", -INF)
	var gold: Dictionary = o.get("gold", {})      # duel.gd glows()
	for i in range(all.size()):
		var a: Array = all[i]
		v.put_limb(N + a[1], a[2], a[3], a[4], a[5] if a.size() > 5 else 1.0, fl, float(o.order) + i * 0.02, low, INF, 0.0, [], [], Limbs.gold_of(gold, a[6] if a.size() > 6 else a[1]))
	# what burns in him
	var f := fire(o)
	var on: float = o.get("glow", 0.5)
	var out: Vector3 = (o.way as Basis).x * 26.0
	v.add_light(Vector2(f.x + out.x, f.y + out.y), f.z * 0.4, 60.0 + 50.0 * on, Color(1.0, 0.55, 0.2), 0.25 + 0.75 * on)

## Where his feet belong, standing at `at` facing yaw: [left, right].
static func home(at: Vector2, yaw: float, q: Dictionary, z: float) -> Array:
	var f := Vector2.from_angle(yaw)
	var r := Vector2(-f.y, f.x)
	var st: float = q.step
	var a: Vector2 = at + (f * st - r * float(q.wide)) * VOX
	var b: Vector2 = at + (f * -st + r * float(q.wide)) * VOX
	return [Vector3(a.x, a.y, z), Vector3(b.x, b.y, z)]
