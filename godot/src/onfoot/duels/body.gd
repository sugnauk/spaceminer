extends RefCounted
## The body of a boss you have to learn (onfoot/duel.gd), strung together from
## loose parts (art/limbs.gd) by one pose, for bosses built like people. Each
## says how big they are and what they carry in a SPEC (duels/ivy.gd, dax.gd,
## keeper.gd); fighter.gd works out the pose, this puts the parts there. The
## Tinman has his own (tinman_body.gd). Models: art/voxel/pipeline/boss_*.py.
##
## A pose is a set of numbers in the models' voxels, in the boss's own space: x
## the front, y the right, z up from the floor.
##   z, fwd         how high and how far forward the hips are
##   lean, side, turn   the chest: bowed forward, tipped and twisted to the right
##   nod, look      the head, down and to the right, on top of that
##   rh, hd         where the right hand is, which way what it holds points
##   lh, gd         the same for the left
##   both           1: the left hand is on what the right one holds
##   open           whatever opens on them, 0..1
##   wide, step     how far apart the feet are, how far the left leads
##   air            the whole of them this far off the floor, or under it
##
## SPEC: n (models' prefix), hip, thigh, shin, ankle, waist, shoulder, arm,
## fore (elbow to the middle of the fist), neck, sock (hip joint over the hips
## model's foot), pad (the shoulder joint in the pad), thick {part: how far its
## axis is above its foot}, long {part: joint to joint in the model}, fork
## (where the left hand goes along a tool held in both), tall (added to the
## height of hips and hands: how poses drawn for one build fit another).

const Limbs := preload("res://src/art/limbs.gd")
const VOX := 1.5
const CHIN := 0.28               # they hold their face up, towards you and the camera

const REST := {"z": 14.0, "fwd": 0.0, "lean": 0.1, "side": 0.0, "turn": 0.0, "nod": 0.0, "look": 0.0,
	"rh": Vector3(6, 9, 15), "hd": Vector3(0.3, 0.3, 0.9), "lh": Vector3(8, -7, 16), "gd": Vector3(1, 0.1, -0.1),
	"both": 0.0, "open": 0.0, "wide": 4.6, "step": 2.0, "air": 0.0}

static func mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for q in REST:
		var x = a.get(q, REST[q])
		var y = b.get(q, REST[q])
		if q in ["hd", "gd"]:
			var u: Vector3 = (x as Vector3).normalized()
			var w: Vector3 = (y as Vector3).normalized()
			out[q] = u.slerp(w, k) if u.dot(w) > -0.999 else (w if k > 0.5 else u)
		else:
			out[q] = lerp(x, y, k)
	return out

## Where a joint bends between a and b, l0 and l1 the bones either side.
static func bend(a: Vector3, b: Vector3, l0: float, l1: float, out: Vector3) -> Array:
	var d := b - a
	var far := (l0 + l1) * 0.995
	if d.length() > far:
		b = a + d.normalized() * far
		d = b - a
	var l := maxf(d.length(), absf(l0 - l1) + 0.5)
	var x := d.normalized() if d.length() > 0.01 else Vector3(0, 0, -1)
	var u := (l0 * l0 - l1 * l1 + l * l) / (2.0 * l)
	var up := (out - x * out.dot(x)).normalized()
	return [a + x * u + up * sqrt(maxf(l0 * l0 - u * u, 0.0)), b]

## Every joint and axis of a pose, in the world. at: the floor under them;
## feet: [left, right], where each stands.
static func rig(sp: Dictionary, at: Vector3, yaw: float, q: Dictionary, feet: Array) -> Dictionary:
	var w := Basis(Vector3(0, 0, 1), yaw)
	var u := VOX
	var up := Vector3(0, 0, float(q.air) * u)
	at += up
	var o := {"at": at, "way": w, "q": q}
	var base := at + Vector3(0, 0, float(sp.get("tall", 0.0)) * clampf((float(q.z) - 3.0) / 9.0, 0.0, 1.0) * u)
	o.hip = base + w * Vector3(float(q.fwd), 0, float(q.z)) * u
	o.hway = w * Basis(Vector3(0, 0, 1), float(q.turn) * 0.35) * Basis(Vector3(0, 1, 0), float(q.lean) * 0.3) * Basis(Vector3(1, 0, 0), float(q.side) * 0.3)
	o.chest = w * Basis(Vector3(0, 0, 1), float(q.turn)) * Basis(Vector3(0, 1, 0), float(q.lean)) * Basis(Vector3(1, 0, 0), float(q.side))
	o.waist = (o.hip as Vector3) + (o.hway as Basis) * Vector3(0, 0, float(sp.waist)) * u
	o.neck = (o.waist as Vector3) + (o.chest as Basis) * (sp.neck as Vector3) * u
	o.hdway = w * Basis(Vector3(0, 0, 1), float(q.turn) * 0.45 + float(q.look)) * Basis(Vector3(0, 1, 0), float(q.lean) * 0.5 + float(q.nod) - CHIN)
	o.hd = w * (q.hd as Vector3).normalized()
	o.gd = w * (q.gd as Vector3).normalized()
	for s in [1, -1]:
		var k := "r" if s > 0 else "l"
		var sh: Vector3 = (o.waist as Vector3) + (o.chest as Basis) * ((sp.shoulder as Vector3) * Vector3(1, s, 1)) * u
		var hand: Vector3 = base + w * (q.rh if s > 0 else q.lh) * u
		if s < 0 and float(q.both) > 0.0:
			hand = hand.lerp((o.ha_r as Vector3) + (o.hd as Vector3) * float(sp.fork) * u, float(q.both))
		var b := bend(sh, hand, float(sp.arm) * u, float(sp.fore) * u, (o.chest as Basis) * Vector3(-0.35, s * 0.7, -0.8))
		o["sh_" + k] = sh
		o["el_" + k] = b[0]
		o["ha_" + k] = b[1]
		var hj: Vector3 = (o.hip as Vector3) + (o.hway as Basis) * Vector3(0, s * float(sp.hip), 0) * u
		var f: Vector3 = (feet[0 if s < 0 else 1] as Vector3) + up
		var lb := bend(hj, f + Vector3(0, 0, float(sp.ankle) * u), float(sp.thigh) * u, float(sp.shin) * u, w * Vector3(1, s * 0.25, 0.1))
		o["hj_" + k] = hj
		o["kn_" + k] = lb[0]
		o["an_" + k] = lb[1]
	return o

## A point of the chest's own, in the world.
static func on_chest(o: Dictionary, p: Vector3) -> Vector3:
	return (o.waist as Vector3) + (o.chest as Basis) * p * VOX

## Draws a rig. more: what else they carry, [model, at, way, pivot, bias] and
## maybe its middle and "_l" or "_r", for one of a pair.
## o besides: order, flash, ground, toes, torso and head (their models' names),
## pads, sleeves (what goes after "arm" and "pad": "_red").
static func draw(v, sp: Dictionary, o: Dictionary, more: Array):
	var n: String = sp.n
	var all: Array = []            # [near, model, at, way, pivot]
	var put := func(m: String, p: Vector3, b: Basis, pivot: Vector3, mid: Vector3, bias := 0.0):
		all.append([v.near(mid) + bias, m, p, b, pivot])
	var ch: Basis = o.chest
	var wa: Vector3 = o.waist
	var th: Dictionary = sp.thick
	var ln: Dictionary = sp.long
	put.call(n + "hips", o.hip, o.hway, Vector3(0, 0, float(sp.sock)), o.hip)
	put.call(n + str(o.get("torso", "torso")), wa, ch, Vector3.ZERO, wa + ch * Vector3(0, 0, 7) * VOX)
	put.call(n + str(o.get("head", "head")), o.neck, o.hdway, Vector3(0, 0, 0.6), (o.neck as Vector3) + (o.hdway as Basis) * Vector3(0, 0, 5) * VOX, 1.0)
	for s in [-1, 1]:
		var k := "r" if s > 0 else "l"
		var first := all.size()
		var sh: Vector3 = o["sh_" + k]
		var el: Vector3 = o["el_" + k]
		var ha: Vector3 = o["ha_" + k]
		put.call(n + "arm" + str(o.get("sleeves", "")), sh, Limbs.aim(el - sh, ch.z), Vector3(-float(ln.arm) * 0.5, 0, float(th.arm)), sh.lerp(el, 0.5))
		put.call(n + "fore", el, Limbs.aim(ha - el, ch.z), Vector3(-float(ln.fore) * 0.5, 0, float(th.fore)), el.lerp(ha, 0.5))
		if o.get("pads", true):
			var lift := clampf((el - sh).normalized().dot(ch.z) + 0.6, 0.0, 1.4)       # it swings out with the arm it covers
			var pw := ch * Basis(Vector3(1, 0, 0), s * -(0.18 + lift * 0.55))
			put.call(n + "pad" + str(o.get("sleeves", "")), sh, Basis(pw.x, pw.y * s, pw.z), sp.pad, sh + pw * Vector3(0, s * 1.5, 3) * VOX, 0.6)
		put.call(n + "fist", ha, Limbs.aim(ha - el, o.hd if s > 0 or float(o.q.both) > 0.5 else o.gd), Vector3(0, 0, 3), ha, 0.6)
		var hj: Vector3 = o["hj_" + k]
		var kn: Vector3 = o["kn_" + k]
		var an: Vector3 = o["an_" + k]
		var front: Vector3 = (o.way as Basis).x
		put.call(n + "thigh", hj, Limbs.aim(kn - hj, front), Vector3(-float(ln.thigh) * 0.5, 0, float(th.thigh)), hj.lerp(kn, 0.5))
		put.call(n + "shin", kn, Limbs.aim(an - kn, front), Vector3(-float(ln.shin) * 0.5, 0, float(th.shin)), kn.lerp(an, 0.5))
		put.call(n + "foot", an - Vector3(0, 0, float(sp.ankle) * VOX), Basis(Vector3(0, 0, 1), float(o.toes[0 if s < 0 else 1])), Vector3(-0.8, 0, 0), an)
		for x in all.slice(first):
			x.append("_" + k)
	for x in more:
		put.call(x[0], x[1], x[2], x[3], x[5] if x.size() > 5 else x[1], x[4])
		if x.size() > 6:              # which of a pair it is: "_l" or "_r"
			all[-1].append(x[6])
	all.sort_custom(func(a, b): return a[0] < b[0])
	var low: float = o.get("ground", -INF)
	var gold: Dictionary = o.get("gold", {})      # duel.gd glows()
	for i in range(all.size()):
		var a: Array = all[i]
		v.put_limb(a[1], a[2], a[3], a[4], 1.0, float(o.get("flash", 0.0)), float(o.order) + i * 0.02, low, INF, 0.0, [], [], Limbs.gold_of(gold, str(a[1]).trim_prefix(n) + (str(a[5]) if a.size() > 5 else "")))

## Where the feet belong, standing at `at` facing yaw: [left, right].
static func home(at: Vector2, yaw: float, q: Dictionary) -> Array:
	var f := Vector2.from_angle(yaw)
	var r := Vector2(-f.y, f.x)
	var a: Vector2 = at + (f * float(q.step) - r * float(q.wide)) * VOX
	var b: Vector2 = at + (f * -float(q.step) + r * float(q.wide)) * VOX
	return [Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0)]
