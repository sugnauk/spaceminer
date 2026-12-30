extends RefCounted
## You as a set of joints: hips, chest, head, two legs and two arms that go
## where a pose puts them, in any suit, with no art of its own. personal.gd
## draw() puts your layers as you stand; joint() then takes them apart (a box of
## each model a joint: art/limbs.gd `part`) and puts every joint where the pose
## has it.
##
## A pose is a dictionary of numbers in fine voxels (0.75 world units) and
## radians, in your own space: x ahead, y to your right, z up from the floor.
## What it leaves out is as in REST.
##   hip          where the middle of your hips is (you stand at z 14)
##   turn, lean, tip   the hips: round to the right, bowed forward, tipped right
##   cturn, clean, ctip   the chest, on its own
##   nod, look    the head, down and to the right, on its own too
##   fl, fr       where the soles of your feet are (left, right)
##   pl, pr       the feet: toes down
##   tl, tr       and turned out to the right, on their own
##   kl, kr       how far out to the side each knee points
##   hl, hr       your hands, from the middle of your chest standing upright; only
##                with nothing in them: a gun is held as its arms are drawn
##   air          all of you this far off the floor
##   gun          a gun in both hands, {"at", "pitch", "yaw", "roll", "from", "left",
##                "grab"}: where its grip is with you upright, muzzle down, round to the
##                right and tipped right of straight ahead; from: where the grip is in
##                its model; left: your left hand from the grip, along the gun; grab: 0 it
##                keeps to your aim whatever your chest does, 1 it goes with your chest.
##                Your hands go to it; "reach" 0..1 takes the left one to "belt" instead,
##                from the middle of your chest standing upright. See glide.gd hold().
## Moves: what gives a pose for a moment of a run or a slide is moves.gd.

const Limbs := preload("res://src/art/limbs.gd")
const Packed := preload("res://src/art/packed_tex.gd")
const PX := 0.75
const REST := {"hip": Vector3(0, 0, 14), "turn": 0.0, "lean": 0.0, "tip": 0.0, "cturn": 0.0, "clean": 0.0, "ctip": 0.0, "nod": 0.0, "look": 0.0,
	"fl": Vector3(0, -3.5, 0), "fr": Vector3(0, 3.5, 0), "pl": 0.0, "pr": 0.0, "tl": 0.0, "tr": 0.0, "kl": 0.12, "kr": 0.12,
	"hl": Vector3(1, -7.5, 11.5), "hr": Vector3(1, 7.5, 11.5), "air": 0.0}

const HIP := 14.0                 # heights of the joints of somebody standing
const KNEE := 8.5
const ANKLE := 3.5
const WAIST := 17.0
const NECK := 27.5
const SHOULDER := 25.0
const ELBOW := 18.5
const HAND := 11.5
const LEG_Y := 3.5
const ARM_Y := 7.5
const SLING := Vector3(-7.0, 0.0, 21.0)       # the middle of a gun on your back
const SLING_TURN := -1.0
const BIG := 40.0
const SIDE := 6.5                 # no leg is wider than this, or thicker ahead
const AHEAD := 5.0
const LONG_ARM := 1.42            # and to the far hand on a long gun
const LONG_LEG := 1.5              # a leg in full stride
const STRETCH := 1.32             # how much longer a leg or an arm may get to reach: the joints overlap that far

## Halfway (k) from one pose to another.
static func mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for q in REST:
		out[q] = lerp(a.get(q, REST[q]), b.get(q, REST[q]), k)
	return out

## Where a joint is between a and b, l0 and l1 the bones either side, bending
## towards out; and b, brought within reach.
static func bend(a: Vector3, b: Vector3, l0: float, l1: float, out: Vector3, most := STRETCH) -> Array:
	var d := b - a
	var far := (l0 + l1) * 0.998
	var give := clampf(d.length() / far, 1.0, most)
	l0 *= give
	l1 *= give
	far *= give
	if d.length() > far:
		b = a + d.normalized() * far
		d = b - a
	var l := maxf(d.length(), 0.6)
	var x := d / l if d.length() > 0.01 else Vector3(0, 0, -1)
	var u := (l0 * l0 - l1 * l1 + l * l) / (2.0 * l)
	var side := (out - x * out.dot(x)).normalized()
	return [a + x * u + side * sqrt(maxf(l0 * l0 - u * u, 0.0)), b]

static func euler(turn: float, lean: float, tip: float) -> Basis:
	return Basis(Vector3(0, 0, 1), turn) * Basis(Vector3(0, 1, 0), lean) * Basis(Vector3(1, 0, 0), -tip)

## A bone that hung straight down, now pointing along d; front: where its front was.
static func along(d: Vector3, front: Vector3) -> Basis:
	var z := -d.normalized()
	var y := z.cross(front)
	y = y.normalized() if y.length_squared() > 1e-5 else Vector3(0, 1, 0)
	return Basis(y.cross(z), y, z)

## Every joint of a pose: {name: [the point of a standing body it turns about,
## where that is now, its turn]}.
static func joints(q: Dictionary) -> Dictionary:
	var g := func(k: String): return q.get(k, REST[k])
	var up := Vector3(0, 0, float(g.call("air")))
	var hip: Vector3 = (g.call("hip") as Vector3) + up
	var hb := euler(g.call("turn"), g.call("lean"), g.call("tip"))
	var cb := euler(g.call("cturn"), g.call("clean"), g.call("ctip"))
	var waist := hip + hb * Vector3(0, 0, WAIST - HIP)
	var neck := waist + cb * Vector3(0, 0, NECK - WAIST)
	var o := {"hips": [Vector3(0, 0, HIP), hip, hb], "chest": [Vector3(0, 0, WAIST), waist, cb],
		"head": [Vector3(0, 0, NECK), neck, euler(g.call("look"), g.call("nod"), 0.0)]}
	# a long gun on your back swings flat across it as you lie back, or its
	# barrel would go through the floor
	var flat := smoothstep(0.05, 0.45, -float(g.call("clean")))
	o.sling = [SLING, waist + cb * (SLING + Vector3(2.5, 0, 5) * flat - Vector3(0, 0, WAIST)), cb * Basis(Vector3(1, 0, 0), SLING_TURN * flat)]
	var arm := {}
	if q.has("gun"):
		var u: Dictionary = q.gun
		var way := euler(float(u.yaw), float(u.pitch), float(u.roll))
		var own := hip + (u.at as Vector3) - Vector3(0, 0, HIP)
		var worn := waist + cb * ((u.at as Vector3) - Vector3(0, 0, WAIST))
		var gb := Basis(way.get_rotation_quaternion().slerp((cb * way).get_rotation_quaternion(), float(u.grab)))
		var gp := own.lerp(worn, float(u.grab))
		o.gun = [u.from, gp, gb]
		arm = {"r": gp + gb * Vector3(-1.0, 0.3, -1.0), "l": (gp + gb * (u.left as Vector3)).lerp(waist + cb * ((u.get("belt", Vector3.ZERO) as Vector3) - Vector3(0, 0, WAIST)), float(u.get("reach", 0.0)))}
	for s in [-1, 1]:
		var k := "r" if s > 0 else "l"
		var pitch: float = g.call("p" + k)
		var sole: Vector3 = (g.call("f" + k) as Vector3) + up
		var fb := euler(float(g.call("turn")) * 0.6 + float(g.call("t" + k)), pitch, 0.0)
		var an := sole + fb * Vector3(0, 0, ANKLE)
		var hj := hip + hb * Vector3(0, LEG_Y * s, 0)
		var out := hb * Vector3(1.0, s * float(g.call("k" + k)), 0.25)
		var b := bend(hj, an, HIP - KNEE, KNEE - ANKLE, out, LONG_LEG)
		o["thigh" + k] = [Vector3(0, LEG_Y * s, HIP), hj, along(b[0] - hj, out)]
		o["shin" + k] = [Vector3(0, LEG_Y * s, KNEE), b[0], along((b[1] as Vector3) - b[0], out)]
		o["foot" + k] = [Vector3(0, LEG_Y * s, ANKLE), b[1], fb]
		var sh := waist + cb * Vector3(0, ARM_Y * s, SHOULDER - WAIST)
		var hand := waist + cb * ((g.call("h" + k) as Vector3) - Vector3(0, 0, WAIST))
		hand = arm.get(k, hand)
		var back := cb * Vector3(-0.8, s * 0.5, -0.4)
		var e := bend(sh, hand, SHOULDER - ELBOW, ELBOW - HAND, back, STRETCH if arm.is_empty() else LONG_ARM)
		o["arm" + k] = [Vector3(0, ARM_Y * s, SHOULDER), sh, along((e[0] as Vector3) - sh, cb.x)]
		o["fore" + k] = [Vector3(0, ARM_Y * s, ELBOW), e[0], along((e[1] as Vector3) - e[0], cb.x)]
	return o

## Where your left hand is, world units from your feet, z up.
static func left_hand(q: Dictionary, face: float) -> Vector3:
	var j: Array = joints(q).forel
	var at: Vector3 = (j[1] as Vector3) + (j[2] as Basis) * Vector3(0, 0, HAND - ELBOW)
	var out := Vector2(at.x, at.y).rotated(face) * PX
	return Vector3(out.x, out.y, at.z * PX)

## How far your shoulders are from where they are standing, world units: for a cape.
## seat: how far the back of your belt is, for coat tails.
static func shoulders(q: Dictionary, face: float, seat := false) -> Vector3:
	var j: Array = joints(q)["hips" if seat else "chest"]
	var up := 0.0 if seat else 9.0
	var at: Vector3 = (j[1] as Vector3) + (j[2] as Basis) * Vector3(-4, 0, up) - Vector3(-4, 0, (j[0] as Vector3).z + up)
	var out := Vector2(at.x, at.y).rotated(face) * PX
	return Vector3(out.x, out.y, at.z * PX)

## The boxes of a standing figure each joint takes: [joint, low, high].
static func cuts(what: String) -> Array:
	var out: Array = []
	var legs := what in ["legs", "body", "bodyup"]
	if legs:
		out.append(["hips", Vector3(-BIG, -BIG, 13), Vector3(BIG, BIG, 60 if what == "legs" else 17)])
		for s in [-1, 1]:
			var k := "r" if s > 0 else "l"
			for b in [["thigh", 8.0, 14.0], ["shin", 3.0, 10.0], ["foot", 0.0, 4.0]]:
				out.append([b[0] + k, Vector3(-BIG, 0.0 if s > 0 else -BIG, b[1]), Vector3(BIG, BIG if s > 0 else 0.0, b[2])])
	if what == "bodyup":              # arms and all: a gun is in them
		out.append(["chest", Vector3(-BIG, -BIG, 15), Vector3(BIG, BIG, 60)])
		# (hands on a lowered gun hang beside the legs and before them)
		for c in out:
			if c[0] != "chest":
				c[1] = (c[1] as Vector3).max(Vector3(-BIG, -SIDE, 0))
				c[2] = (c[2] as Vector3).min(Vector3(AHEAD if c[1].z > 2.5 else BIG, SIDE, 60))
		out.append(["chest", Vector3(-BIG, SIDE, 5), Vector3(BIG, BIG, 15)])
		out.append(["chest", Vector3(-BIG, -BIG, 5), Vector3(BIG, -SIDE, 15)])
		out.append(["chest", Vector3(AHEAD, -SIDE, 5), Vector3(BIG, SIDE, 15)])
	if what == "body":
		out.append(["chest", Vector3(-BIG, -6, 15), Vector3(BIG, 6, 60)])
	if what in ["body", "arms", "sleeves"]:
		# (an arm's model also holds the chest as an invisible stand-in: keep clear of it)
		for s in [-1, 1]:
			var k := "r" if s > 0 else "l"
			for b in [["arm", 17.0, 27.5 if what == "sleeves" else 60.0, 6.0 if what == "body" else 5.0], ["fore", 9.0, 20.0, 6.0]]:
				out.append([b[0] + k, Vector3(-BIG, b[3] if s > 0 else -BIG, b[1]), Vector3(BIG, BIG if s > 0 else -b[3], b[2])])
			if what == "sleeves":           # arms up: what stands on your shoulders stays there
				out.append(["chest", Vector3(-BIG, 5.0 if s > 0 else -BIG, 26.5), Vector3(BIG, BIG if s > 0 else -5.0, 60)])
	return out

## Everything put since `from` was you, standing at p facing face at height z.
## marks: {index in the queue: "body", "bodyup", "legs", "arms", "sleeves" (arms holding a gun up) or "head"}; the
## rest is on your chest. It is all put again as the pose has you. Cloth is left
## alone (whoever put it knows where the shoulders are: shoulders()).
static func joint(v, from: int, marks: Dictionary, p: Vector2, face: float, z: float, order: float, q: Dictionary):
	var f := Vector3(cos(face), sin(face), 0.0)
	var world := Basis(f, Vector3(-f.y, f.x, 0.0), Vector3(0, 0, 1))
	var floor_z: float = z + v.up + (float(v.rise.call(p)) if v.rise.is_valid() else 0.0)
	var o := joints(q)
	var parts: Array = []            # [near, layer, joint, queue entry, box]
	var near := {}
	for k in o:
		var at: Vector3 = o[k][1]
		var mid := at
		if k == "chest":
			mid = at + (o[k][2] as Basis) * Vector3(0, 0, 5)
		elif k == "head":
			mid = at + (o[k][2] as Basis) * Vector3(0, 0, 5)
		elif k.begins_with("arm"):       # (a shoulder plate stands above it)
			mid = at + (o[k][2] as Basis).z * 3.0
		elif k != "hips":
			mid = at - (o[k][2] as Basis).z * 3.0
		near[k] = v.near(world * mid)
	near.sling = near.chest
	# the holster is at your hip, over the leg when that side faces you
	o.holster = o.hips
	near.holster = maxf(near.hips, near.thighr) + 0.01 if f.x > -0.2 else minf(near.hips, near.thighr) - 0.01
	if o.has("gun"):                  # over your chest and in your hands, or behind you if you face away
		near.gun = maxf(near.chest, maxf(near.forel, near.forer)) + 0.02 if f.y > -0.3 else minf(near.chest, minf(near.armr, near.arml)) - 0.02
	near.head = maxf(near.head, near.chest + 0.01) if near.head > near.chest - 6.0 else near.head
	var keep: Array = v.queue.slice(from)
	v.queue.resize(from)
	var cloth: Array = []
	for i in range(keep.size()):
		var e: Array = keep[i]
		if e.size() > 10 and e[10] is Rect2:
			cloth.append(e)
			continue
		var what := str(marks.get(from + i, "chest"))
		if o.has(what):               # all of it one joint's
			parts.append([near[what], e[0], what, e, []])
		else:
			for c in cuts(what):
				parts.append([near[c[0]], e[0], c[0], e, [c[1], c[2]]])
	parts.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	for i in range(parts.size()):
		var a: Array = parts[i]
		var e: Array = a[3]
		var jt: Array = o[a[2]]
		var u: float = v.VOXEL * float(e[4])
		# the model's own middle and foot, in the standing body's voxels
		var foot := Vector3(e[2].x, e[2].y + float(e[9]) * v.view_tan, e[9])
		var own := world.inverse() * (foot - Vector3(p.x, p.y, floor_z)) / PX
		var spun := world.inverse() * Basis(Vector3(0, 0, 1), float(e[3]))
		var way: Basis = world * (jt[2] as Basis) * spun
		# the picture turns with the joint and only what is left is done voxel by
		# voxel, so one that stands straight is as crisp as the model it came from
		var yaw := Vector2(way.x.x + way.y.y, way.x.y - way.y.x).angle()
		way = Basis(Vector3(0, 0, 1), -yaw) * way
		var pivot := spun.inverse() * ((jt[0] as Vector3) - own) * (PX / u)
		var size := Vector3(e[7], Packed.height(e[1]), e[6])
		var box: Array = [Vector3(-size.x * 0.5, -size.y * 0.5, 0.0), Vector3(size.x * 0.5, size.y * 0.5, size.z)]      # (always one: the shader knows a joint by it)
		if not a[4].is_empty():
			var lo: Vector3 = a[4][0] - own
			var hi: Vector3 = a[4][1] - own
			var half := Vector3(size.x * 0.5, size.y * 0.5, 0.0)
			box = [lo.max(-half), hi.min(Vector3(half.x, half.y, size.z))]
		var row := Limbs.keep(size, way, pivot, -INF, INF, [], [], box)
		if row.is_empty():
			continue
		var at := Vector3(p.x, p.y, floor_z) + world * (jt[1] as Vector3) * PX
		var r: Rect2 = row[1]
		r.position += Vector2(size.x, size.y) * 0.5
		var tint: Color = e[5]
		v.queue.append([order + 0.004 * float(i) / parts.size(), e[1], Vector2(at.x, at.y - (at.z - float(row[2]) * u) * v.view_tan), yaw, e[4], Color(tint.r, v.LIMB_G, tint.b, 1), float(row[3]), size.x, null, row[0], r])
	v.queue.append_array(cloth)
