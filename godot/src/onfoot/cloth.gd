extends RefCounted
## Cloth that moves on foot: capes, coat tails and scarf ends hang from
## whoever wears them and swing by themselves. Drawing only: nothing here
## touches the simulation or the save.
##
##   Cloth.wear(v, owner, "dread", p, face, 1.0, tint, lift, order, legs)
##
## owner is a dictionary that lives as long as the wearer (their cloth is kept
## on it as "_cloth"). "dread" names the pieces: vx_cloth_<name>_<kind>, taken
## off the models by art/voxel/pipeline/cloth.py, which also makes the models
## without them (vx_bare_*, see bare()).
##
## Each piece hangs on short chains of points, one down each side of a cape or
## coat, in world space: gravity, air that pushes back harder the faster you
## go, and the wearer's own back, legs and the floor in the way. So it trails
## as you run, swings through when you stop, and swings wide when you turn.
## A pack over it keeps it flat as far down as that reaches, and it swings
## between the guns behind the shoulders (hold).
##
## The chains are written to a small table, a few texels for every voxel row,
## and the voxel shader reads each row of the cape from where its cloth has
## swung to (voxel.gdshader cloth_vox). One quad a piece, whatever it does.

const DIR := "res://assets/voxel/"
const KINDS := ["cape", "tails", "scarf", "plume"]
const SEGS := {"cape": 4, "tails": 3, "scarf": 3, "plume": 1}
const FINE := 0.75                # world units a voxel of these models (voxel.gd VOXEL, fine 0.5)
const G := 420.0                  # world units a second squared (a person stands 30 tall)
const AIR := 0.9                  # air drag: this much of the speed ...
const AIR2 := 0.017               # ... and this much of its square
const DAMP := 3.2                 # how soon a swing dies down
const LIFT := 1.0                 # it never flies out flatter than this (back for every one down)
const STEP := 1.0 / 60.0
const JUMP := 70.0                # moved further than this in a frame: put there, not walked

const ROWS := 32                  # the most voxel rows a piece has
const WIDE := 2 + ROWS * 2
const SLOTS := 96                 # pieces on screen at once
static var rows: Array = []        # what each slot holds: WIDE texels
static var tex: ImageTexture
static var dirty := false
static var used := PackedInt64Array()      # the last frame each slot was drawn in
static var whose := PackedInt64Array()     # and the piece it was for
static var clock := -1.0          # seconds; tools and tests set it to step time themselves
static var known := {}            # name -> its pieces [{kind, model, ...}]

# ------------------------------------------------------------------ the table

static func table() -> ImageTexture:
	if tex == null:
		var none := PackedFloat32Array()
		none.resize(WIDE * 4)
		rows.resize(SLOTS)
		rows.fill(none)
		used.resize(SLOTS)
		used.fill(-9)
		whose.resize(SLOTS)
		tex = ImageTexture.create_from_image(_image())
	return tex

static func _image() -> Image:
	var all := PackedFloat32Array()
	for row in rows:
		all.append_array(row)
	return Image.create_from_data(WIDE, SLOTS, false, Image.FORMAT_RGBAF, all.to_byte_array())

## Send what changed (voxel.gd, once the frame's models are all put).
static func commit():
	if dirty:
		dirty = false
		tex.update(_image())

## Put a piece in the table: in the slot it had, or the one longest unused.
static func _keep(h: Hang) -> int:
	table()
	var me := h.get_instance_id()
	var at := h.slot
	if at < 0 or whose[at] != me:
		at = 0
		for i in range(SLOTS):
			if used[i] < used[at]:
				at = i
		whose[at] = me
		h.slot = at
	used[at] = Engine.get_process_frames()
	rows[at] = h.write()
	dirty = true
	return at

# ------------------------------------------------------------------ wearing

## The pieces of a set, garment or enemy look ([] if nothing on it hangs loose).
static func pieces(who: String) -> Array:
	if known.has(who):
		return known[who]
	var out: Array = []
	for k in KINDS:
		var m := "vx_cloth_%s_%s" % [who, k]
		if not ResourceLoader.exists(DIR + m + ".png"):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + m + ".json"))
		if d is Dictionary and d.has("cloth"):
			var c: Dictionary = d.cloth
			c.model = m
			c.w = float(d.w)
			c.h = float(d.h)
			c.base = float(d.get("base", 0))
			c.depth = float(d.depth)
			out.append(c)
	known[who] = out
	return out

## The model to draw under the pieces: without them, if it has any.
static func bare(v, model: String, who: String) -> String:
	if pieces(who).is_empty():
		return model
	var b := "vx_bare_" + model.trim_prefix("vx_")
	return b if v.has_sprite(b) else model

## What people carry does to their cloth: a pack or a slung gun holds it flat
## down to a height (voxels up from the floor, 99: nothing does). Then how far
## it may swing out left (as a minus) and right.
const FREE := Vector3(99, -6, 6)
const PACK_LOW := {"satchel": 13.0, "harness": 13.0, "sling": 14.0, "fieldpack": 13.0, "mule": 9.0, "s": 13.0, "m": 11.0, "l": 9.0}
const GUN_LOW := 15.0
static func held(pack: String, slung: int) -> Vector3:
	var low := float(PACK_LOW.get(pack, PACK_LOW.get(pack.get_slice("_", 1), 13.0))) if pack != "" else FREE.x
	return Vector3(minf(low, GUN_LOW) if slung != 0 else low, FREE.y, FREE.z)

## A torso piece on someone alive, with whatever hangs from it swinging
## (Suits.put_torso() draws the same standing still, for stands and pictures).
static func torso(v, owner: Dictionary, key: String, p: Vector2, face: float, tint: Color, lift: float, order: float, legs := "idle", hold := FREE, floor_z := INF, pack := false):
	var cut := "vx_packed_chr_torso_" + key       # without what a pack takes the place of (carry.py)
	v.put(cut if pack and v.has_sprite(cut) else bare(v, "vx_chr_torso_" + key, key), p, face, 1.0, tint, lift, order + 0.001)
	wear(v, owner, key, p, face, 1.0, tint, lift, order, legs, hold, floor_z)

## Move and draw everything loose on someone. legs: their leg pose; hold: see
## held(); floor_z: the height they stand at, when lift isn't it (seated). low: how
## far coat tails, sewn on at the waist, are from where p and lift have them.
static func wear(v, owner: Dictionary, who: String, p: Vector2, face: float, scale: float, tint: Color, lift: float, order: float, legs := "idle", hold := FREE, floor_z := INF, low := Vector3.ZERO):
	var ps := pieces(who)
	if ps.is_empty():
		return
	var all = owner.get("_cloth")
	if not (all is Dictionary) or str(all.who) != who:
		all = {"who": who, "hang": []}
		for c in ps:
			all.hang.append(Plume.new(c) if str(c.kind) == "plume" else Hang.new(c))
		owner["_cloth"] = all
	var now := clock if clock >= 0.0 else Time.get_ticks_usec() * 1e-6
	var toward := sin(face)                 # > 0: facing the camera
	for h in all.hang:
		if low != Vector3.ZERO and str(h.c.kind) == "tails":
			p += Vector2(low.x, low.y)
			lift += low.z
		h.move(now, p, face, FINE * scale, lift, legs, hold, lift if floor_z == INF else floor_z)
		var o := order
		match str(h.c.kind):
			"cape": o += 0.0014 if toward <= 0.15 else -0.0002
			"tails": o += 0.0011 if toward <= 0.15 else -0.00015
			"plume": o += 0.0034 if who.begins_with("foe_") else 0.00002
			"scarf": o += 0.00145 if toward <= 0.15 else -0.0001
		v.put_cloth(str(h.c.model), p, face, scale, tint, lift + float(h.c.get("base", 0)) * FINE * scale, o, _keep(h), h.box)


## A hat, helmet or pack, with the feathers or the flag on it swinging. who: its
## name in cloth.py PLUMES ("helm_aegis"); owner: as in wear().
static func topped(v, owner: Dictionary, model: String, who: String, p: Vector2, face: float, tint: Color, lift: float, order: float, sc := 1.0):
	if pieces(who).is_empty() or owner.is_empty():
		v.put(model, p, face, sc, tint, lift, order)
		return
	v.put(bare(v, model, who), p, face, sc, tint, lift, order)
	if not owner.has(who):
		owner[who] = {}
	wear(v, owner[who], who, p, face, sc, tint, lift, order)

## One piece of cloth on one person.
class Hang extends RefCounted:
	var c: Dictionary              # what cloth.py says about it
	var n := 0                     # links in a chain
	var two := false               # a chain down each side, or one in the middle
	var pos := PackedVector3Array()
	var was := PackedVector3Array()
	var root := PackedVector3Array()       # where each chain is sewn on
	var seg := 1.0
	var u := 1.0
	var t := -1.0
	var left := 0.0                # time not stepped yet
	var at := Vector2.ZERO
	var turn := 0.0
	var up := 0.0
	var speed := 0.0
	var wave := 0.0                # where the ripple running down it has got to
	var slot := -1
	var box := Rect2()             # what it covers now, in texels of its map

	func _init(piece: Dictionary):
		c = piece
		n = int(SEGS[c.kind])
		two = str(c.kind) in ["cape", "tails"]
		pos.resize((n + 1) * (2 if two else 1))
		was.resize(pos.size())
		root.resize(2 if two else 1)
		wave = float(get_instance_id() % 628) * 0.01

	func _side(k: int) -> float:
		return (float(c.y0) + float(c.y1)) * 0.5 if not two else (float(c.y0) + 1.0 if k == 0 else float(c.y1) - 1.0)

	## Hanging straight down, still.
	func _rest():
		for k in range(root.size()):
			for i in range(n + 1):
				pos[k * (n + 1) + i] = root[k] - Vector3(0, 0, seg * i)
		was = pos.duplicate()
		speed = 0.0
		left = 0.0

	func move(now: float, p: Vector2, face: float, unit: float, lift: float, legs: String, hold: Vector3, floor_z: float):
		var dt := now - t
		if dt <= 0.0005 and at == p and t >= 0.0:
			return                       # drawn twice in one frame
		var fresh: bool = t < 0.0 or dt > 0.4 or dt < 0.0 or p.distance_to(at) > JUMP or absf(unit - u) > 0.01 or absf(lift - up) > 24.0
		u = unit
		seg = (float(c.z1) - float(c.z0)) * u / n
		var from := at
		var from_a := turn
		var from_z := up
		at = p
		turn = face
		up = lift
		t = now
		if fresh:
			_sew(p, face, lift)
			_rest()
			return
		var v := (p - from) / maxf(dt, 0.001)
		speed = lerpf(speed, v.length(), minf(1.0, dt * 10.0))
		wave = fmod(wave + dt * (1.6 + speed * 0.085), TAU * 8.0)
		left += dt
		var steps := mini(int(left / STEP), 6)
		if steps <= 0:
			return
		left = fmod(left, STEP)
		for s in range(steps):
			var k := float(s + 1) / steps
			var old := root.duplicate()
			var a := lerp_angle(from_a, face, k)
			_sew(from.lerp(p, k), a, lerpf(from_z, lift, k))
			_step(old, a, from.lerp(p, k), lerpf(from_z, lift, k), legs, hold, floor_z)

	func _sew(p: Vector2, a: float, lift: float):
		var f := Vector2.from_angle(a)
		for k in range(root.size()):
			var q := p + f * float(c.x) * u + f.orthogonal() * -_side(k) * u
			root[k] = Vector3(q.x, q.y, lift + float(c.z1) * u)

	func _step(old: PackedVector3Array, a: float, p: Vector2, lift: float, legs: String, hold: Vector3, floor_z: float):
		var f := Vector3(cos(a), sin(a), 0.0)
		var r := Vector3(-f.y, f.x, 0.0)             # to the right (down the screen facing right)
		var mid := Vector3(p.x, p.y, lift)
		var kind := str(c.kind)
		var stride := float({"walk0": 1.0, "walk0h": 0.5, "walk1": -1.0, "walk1h": -0.5}.get(legs, 0.0))
		var gust := sin(wave * 1.7) * 0.22 + sin(wave * 0.63 + 1.0) * 0.16
		for k in range(root.size()):
			var o := k * (n + 1)
			var pull := (root[k] - old[k]) / STEP
			was[o] = pos[o]
			pos[o] = root[k]
			var air := -r * speed * gust * (1.0 if k == 0 else 0.7)
			for i in range(o + 1, o + n + 1):
				var v := (pos[i] - was[i]) / STEP
				var rel := v - air
				var acc := -rel * (AIR + AIR2 * rel.length()) + (pull - v) * DAMP
				acc.z -= G
				was[i] = pos[i]
				pos[i] += v * STEP + acc * STEP * STEP
			# as long as it is, no longer
			for pas in range(2):
				for i in range(o + 1, o + n + 1):
					var d := pos[i] - pos[i - 1]
					var l := maxf(d.length(), 0.001)
					var fix := d * ((l - seg) / l)
					if pas == 1 or i == o + 1:
						pos[i] -= fix
					else:
						pos[i] -= fix * 0.5
						pos[i - 1] += fix * 0.5
			# what is in the way, in the wearer's own voxels
			var side := -1.0 if _side(k) < 0.0 else 1.0     # -1: their left
			for i in range(o + 1, o + n + 1):
				var q := pos[i] - mid
				var x := q.dot(f) / u - float(c.x)
				var y := q.dot(r) / u - _side(k)
				var z := q.z / u
				var x2 := x
				var y2 := y
				# the leg on this side: how far it reaches back at this height
				var swing := -stride * side
				var leg := swing * clampf((14.0 - z) * 0.36, 0.0, 3.6)
				var most := 0.2
				if kind == "tails":
					most = minf(0.2, leg + 0.3 + (14.0 - z) * 0.12)
					y2 = clampf(y, -3.0 if side < 0.0 else -0.3, 0.3 if side < 0.0 else 3.0)
				else:
					y2 = clampf(y, hold.y, hold.z)
				if z > hold.x:                  # under a pack
					most = 0.0
					x2 = maxf(x, -0.4)
					y2 = clampf(y, -0.6, 0.6)
				x2 = clampf(x2, minf(-LIFT * (float(c.z1) - z), most), most)
				var low := maxf(0.0, floor_z + 0.4 - pos[i].z)
				if x2 != x or y2 != y or low > 0.0:
					var push := f * (x2 - x) * u + r * (y2 - y) * u + Vector3(0, 0, low)
					pos[i] += push
					was[i] += push * 0.85        # it lies against it, with a little bounce

	## The way it hangs now, as its row of the table, and the box round it.
	func write() -> PackedFloat32Array:
		var buf := PackedFloat32Array()
		buf.resize(WIDE * 4)
		var f := Vector2.from_angle(turn)
		var r := Vector2(-f.y, f.x)
		var m := n + 1
		var loc := PackedVector3Array()             # each point: back, across (voxels from rest), height
		loc.resize(m * 2)
		for k in range(2):
			var kk := k if two else 0
			for i in range(m):
				var q := pos[kk * m + i]
				var d := Vector2(q.x, q.y) - at
				loc[k * m + i] = Vector3(d.dot(f) / u - float(c.x), d.dot(r) / u - _side(kk), (q.z - up) / u)
		var z0 := int(c.z0)
		var z1 := int(c.z1)
		var cx := float(c.w) * 0.5
		var cy := float(c.h) * 0.5
		var split := str(c.kind) == "tails"
		var amp := (0.35 + clampf(speed / 110.0, 0.0, 1.0) * 0.95) if str(c.kind) == "cape" else (0.6 * clampf(speed / 110.0, 0.0, 1.0) if split else 0.0)
		buf[0] = z1
		buf[1] = float(c.y0) + cy
		buf[2] = float(c.y1) + cy
		buf[3] = 1.0 if split else 0.0
		buf[4] = wave
		buf[5] = 0.85
		buf[6] = sin(turn)
		buf[7] = cos(turn)
		var x_lo := 0.0
		var x_hi := 0.0
		var y_lo := 0.0
		var y_hi := 0.0
		var i := 0
		var last := -1
		for z in range(z1 - 1, -1, -1):
			var h := z + 0.5
			while i < n - 1 and (loc[i + 1].z + loc[m + i + 1].z) * 0.5 > h:
				i += 1
			var ha := (loc[i].z + loc[m + i].z) * 0.5
			var hb := (loc[i + 1].z + loc[m + i + 1].z) * 0.5
			var e := 8 + z * 8
			var k := (ha - h) / maxf(ha - hb, 0.05)
			if k > 1.0 and i == n - 1 and h < hb - 0.5:
				buf[e + 4] = -1.0               # below the hem
				continue
			k = clampf(k, 0.0, 1.0)
			var run := (i + k) / n                # how far down the cloth this row is
			var la := loc[i].lerp(loc[i + 1], k)
			var rb := loc[m + i].lerp(loc[m + i + 1], k)
			var w := amp * run
			la.x -= w
			rb.x -= w
			buf[e] = la.x
			buf[e + 1] = rb.x
			buf[e + 2] = la.y
			buf[e + 3] = rb.y
			buf[e + 4] = maxf(z1 - 0.5 - run * (z1 - z0), z0 + 0.5)
			buf[e + 5] = w
			buf[e + 6] = 0.0
			if last >= 0:                          # how far the row above has to reach to meet this one
				buf[8 + last * 8 + 6] = (la.x + rb.x - buf[8 + last * 8] - buf[9 + last * 8]) * 0.5
			last = z
			x_lo = minf(x_lo, minf(la.x, rb.x) - w)
			x_hi = maxf(x_hi, maxf(la.x, rb.x) + w)
			y_lo = minf(y_lo, minf(la.y, rb.y))
			y_hi = maxf(y_hi, maxf(la.y, rb.y))
		if last >= 0:
			buf[8 + last * 8 + 4] = z0 + 0.5       # the hem always shows
		var a0 := float(c.x1)
		var a1 := {"cape": 4.0, "tails": 2.0}.get(c.kind, float(c.x) + 3.0) as float      # a cape's top lies over the shoulders
		var lo := Vector2(floorf(a0 + x_lo) - 1.0 + cx, floorf(float(c.y0) + y_lo) - 1.0 + cy)
		var hi := Vector2(ceilf(a1 + x_hi) + 1.0 + cx, ceilf(float(c.y1) + y_hi) + 1.0 + cy)
		box = Rect2(lo, hi - lo)
		return buf


## A feather, a plume or a flag: a springy tip, held at the other end. It bends
## back as you go, whips when you turn or stop and bobs with your step.
class Plume extends Hang:
	const STIFF := 330.0               # about three swings a second
	const LOSS := 7.5                  # dying away in as many
	const DRAG := 10.0
	const FAR := 0.42                  # the most the tip bends, of its length
	var tip := Vector3.ZERO            # how far it has bent, world units
	var vel := Vector3.ZERO
	var held := Vector3.ZERO           # where its root was
	var going := Vector3.ZERO          # and how fast that went

	func _hold(p: Vector2, face: float, lift: float) -> Vector3:
		var q := p + Vector2(float(c.root[0]), float(c.root[1])).rotated(face) * u
		return Vector3(q.x, q.y, lift + (float(c.root[2]) + float(c.base)) * u)

	func move(now: float, p: Vector2, face: float, unit: float, lift: float, _legs: String, _hold_: Vector3, _floor_z: float):
		var dt := now - t
		if dt <= 0.0005 and at == p and t >= 0.0:
			return
		var fresh: bool = t < 0.0 or dt > 0.4 or dt < 0.0 or p.distance_to(at) > JUMP or absf(unit - u) > 0.01 or absf(lift - up) > 24.0
		u = unit
		at = p
		turn = face
		up = lift
		t = now
		var q := _hold(p, face, lift)
		if fresh:
			held = q
			tip = Vector3.ZERO
			vel = Vector3.ZERO
			going = Vector3.ZERO
			left = 0.0
			return
		left += dt
		var steps := mini(int(left / STEP), 6)
		if steps <= 0:
			return
		var over := steps * STEP
		left = fmod(left, STEP)
		var v := (q - held) / over
		held = q
		speed = lerpf(speed, Vector2(v.x, v.y).length(), minf(1.0, over * 10.0))
		wave = fmod(wave + over * (2.0 + speed * 0.14), TAU * 8.0)
		var most := float(c.len) * u * FAR
		for i in range(steps):
			var was_going := going
			going = going.lerp(v, 0.35)              # a jolt is felt over a few steps
			vel += (-tip * STIFF - vel * LOSS - going * DRAG) * STEP - (going - was_going) * 0.5
			tip += vel * STEP
			if tip.length() > most:
				tip = tip.normalized() * most
				vel *= 0.6

	func write() -> PackedFloat32Array:
		var buf := PackedFloat32Array()
		buf.resize(WIDE * 4)
		var f := Vector2.from_angle(turn)
		var b := Vector2(tip.x, tip.y) / u
		buf[0] = float(c.depth)
		buf[3] = 2.0
		buf[4] = wave
		buf[5] = (0.25 + 1.1 * clampf(speed / 110.0, 0.0, 1.0)) * (1.6 if c.flag else 1.0)
		buf[6] = sin(turn)
		buf[7] = cos(turn)
		buf[8] = float(c.root[0]) + float(c.w) * 0.5
		buf[9] = float(c.root[1]) + float(c.h) * 0.5
		buf[10] = float(c.root[2])
		buf[11] = 1.0 / maxf(1.0, float(c.len))
		buf[12] = b.dot(f)
		buf[13] = b.dot(Vector2(-f.y, f.x))
		buf[14] = tip.z / u
		buf[15] = 0.0 if c.flag else 1.0
		var far := ceilf(b.length()) + 2.0
		box = Rect2(-far, -far, float(c.w) + far * 2.0, float(c.h) + far * 2.0)
		return buf
