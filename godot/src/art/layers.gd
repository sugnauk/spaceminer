extends RefCounted
## A person is drawn as a stack of models (body, legs, chest, arms, pack, face,
## helmet), each laid over the last. On its own that shows things through each
## other: a helmet covers the shoulder pad in front of it, an arm the breastplate
## it is behind. Between voxel.gd begin_group() and end_group() every model
## is swapped for a copy that also holds all the models under it as an
## invisible stand-in, so only what is really in front shows, for any mix of
## armour, clothes and poses.
##
## Copies are made the first time a mix is seen and kept (MOST of them). A copy
## is the model's own volume atlas with STAND_IN voxels added; a column's
## alpha in the data map says how high those stand (shaders/voxel.gdshader), so
## the model's own shading stays as it was.

const Packed := preload("res://src/art/packed_tex.gd")
const VOXEL := 1.5
const STAND_IN := 238             # voxel.gdshader: hides what is behind it, throws no shade
const MOST := 320
const BUDGET := 800               # microseconds a frame for new copies (so mostly one); until its turn a model is drawn as it is
const NEVER := ["vx_chr_gun", "vx_strap"]      # these move about freely and bring their own (guns.py)

static var made := {}             # signature -> [texture, last frame used]
static var unions := {}           # signature of what is under -> its volume
static var images := {}           # model -> {im, w, h, d, base, fine, tall} or null
static var flats := {}
static var kinds := {}            # model -> [its voxel's size, its lowest slice], or null for one left out
static var frame := -1
static var spent := 0

## group: [[model, manifest, its entry in the voxel layer's queue]].
static func settle(group: Array, view_tan: float, unhurried: bool):
	if group.size() < 2 or DisplayServer.get_name() == "headless":
		return
	var now := Engine.get_process_frames()
	if now != frame:
		frame = now
		spent = 0
	for i in range(1, group.size()):            # nearly always in order as it comes
		if group[i][2][0] < group[i - 1][2][0]:
			group.sort_custom(func(a, b): return a[2][0] < b[2][0])
			break
	var under: Array = []               # [model, x, y, z] in cells from the first one's place
	var sig := 0
	var home: Array = []
	for e in group:
		var s: Dictionary = e[1]
		var q: Array = e[2]
		if not kinds.has(e[0]):
			var out: bool = not s.get("volume_atlas", false) or NEVER.any(func(n): return str(e[0]).begins_with(n))
			kinds[e[0]] = null if out else [float(s.get("fine", 1.0)), float(s.get("base", 0))]
		var kind = kinds[e[0]]
		if kind == null:
			continue
		var fine: float = kind[0]
		var base: float = kind[1]
		var u: float = VOXEL * float(q[4])                       # one of its voxels
		var ground: Vector2 = q[2] + Vector2(0, float(q[9]) * view_tan)
		var foot: float = float(q[9]) - base * u
		if home.is_empty():
			home = [ground, foot, float(q[3]), u / fine]
		var cell: float = home[3] * 0.5
		if absf(angle_difference(home[2], q[3])) > 0.001 or absf(u / fine - home[3]) > 0.001:
			continue
		var d: Vector2 = (ground - home[0]).rotated(-home[2]) / cell
		var at := Vector3i(roundi(d.x), roundi(d.y), roundi((foot - home[1]) / cell))
		var all := hash([sig, e[0], at])
		if not under.is_empty() and (fine == 0.5 or fine == 0.25):
			var had = made.get(all)
			if had != null:
				had[1] = now
				if had[0] != null:            # some mixes cannot be copied: drawn as it is
					q[1] = had[0]
			else:
				var tex = _copy(e[0], s, at, under, all, sig, now, unhurried)
				if tex != null:
					q[1] = tex
		if fine == 0.5:                                     # finer ones (faces, hair) stack among themselves already (heads.py)
			under.append([e[0], s, at])
			sig = all

static func _copy(model: String, s: Dictionary, at: Vector3i, under: Array, sig: int, usig: int, now: int, unhurried: bool):
	if spent > BUDGET and not unhurried:
		return null
	var t0 := Time.get_ticks_usec()
	var tex = _build(model, s, at, under, usig)
	if made.size() >= MOST:
		_forget(now)
	made[sig] = [tex, now]
	spent += Time.get_ticks_usec() - t0
	return tex

static func _forget(now: int):
	unions.clear()
	var ages: Array = made.values().map(func(m): return m[1])
	ages.sort()
	var cut: int = ages[ages.size() / 3]
	for k in made.keys():
		if made[k][1] <= cut and made[k][1] < now:
			made.erase(k)

static func _image(model: String, s: Dictionary):
	if images.has(model):
		return images[model]
	var im: Image = Packed.pixels(s.tex)
	var out = null
	if im != null and not im.is_empty():
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		im.clear_mipmaps()
		var w := int(s.w)
		var h := int(s.h)
		var top := im.get_region(Rect2i(0, 0, w, h)).get_data()
		var tall := PackedByteArray()
		tall.resize(w * h)
		var cols := PackedInt32Array()            # the columns with anything in them
		for i in range(w * h):
			if top[i * 4 + 3] > 127:
				tall[i] = top[i * 4]
				cols.append(i)
		out = {"im": im, "top": top, "cols": cols, "w": w, "h": h, "d": int(s.depth), "base": int(s.get("base", 0)), "tall": tall}
	images[model] = out
	return out

static func _flat(size: Vector2i) -> Image:
	if not flats.has(size):
		var im := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		im.fill(Color8(STAND_IN, 0, 0, 255))
		flats[size] = im
	return flats[size]

## Everything under a model as one volume of stand-ins, on the grid of the first.
static func _union(under: Array, usig: int):
	if unions.has(usig):
		return unions[usig]
	var a = _image(under[0][0], under[0][1])
	if a == null:
		return null
	var w: int = a.w
	var h: int = a.h
	var d: int = a.d
	var im := Image.create(w * (1 + d), h, false, Image.FORMAT_RGBA8)
	var tall := PackedByteArray()
	tall.resize(w * h)
	for e in under:
		var b = _image(e[0], e[1])
		if b == null:
			continue
		var at: Vector3i = e[2]
		var flat := _flat(b.im.get_size())
		var ox: int = (w - b.w) / 2 + at.x
		var oy: int = (h - b.h) / 2 + at.y
		var oz: int = b.base + at.z
		# its part inside the grid
		var r := Rect2i(ox, oy, b.w, b.h).intersection(Rect2i(0, 0, w, h))
		if not r.has_area():
			continue
		var from := r.position - Vector2i(ox, oy)
		if r.size == Vector2i(w, h) and b.w == w and oz == 0 and b.d == d:
			im.blit_rect_mask(flat, b.im, Rect2i(w, 0, w * d, h), Vector2i(w, 0))
		else:
			for z in range(maxi(0, -oz), mini(b.d, d - oz)):
				im.blit_rect_mask(flat, b.im, Rect2i(b.w * (1 + z) + from.x, from.y, r.size.x, r.size.y), Vector2i(w * (1 + z + oz) + r.position.x, r.position.y))
		if at == Vector3i.ZERO and b.base == 0 and r.size == Vector2i(w, h) and b.w == w and b.h == h:
			var bt: PackedByteArray = b.tall
			for i in b.cols:
				if bt[i] > tall[i]:
					tall[i] = bt[i]
			continue
		for y in range(r.size.y):
			for x in range(r.size.x):
				var t: int = b.tall[(from.y + y) * b.w + from.x + x]
				if t > 0:
					var i := (r.position.y + y) * w + r.position.x + x
					tall[i] = maxi(tall[i], clampi(t + oz, 0, d))
	var out := {"im": im, "w": w, "h": h, "d": d, "tall": tall}
	if unions.size() > 64:
		unions.clear()
	unions[usig] = out
	return out

static func _build(model: String, s: Dictionary, at: Vector3i, under: Array, usig: int):
	var a = _image(model, s)
	var un = _union(under, usig)
	if a == null or un == null:
		return null
	var w: int = a.w
	var h: int = a.h
	var d: int = a.d
	var tall := PackedByteArray()              # how high the stand-ins reach in each column, in its own voxels
	tall.resize(w * h)
	var im: Image
	var k := 2 if float(s.get("fine", 1.0)) < 0.3 else 1        # a face: two of its voxels to one of the body's
	var ox: int = w / 2 - un.w * k / 2 - at.x * k                 # the union's corner on this grid
	var oy: int = h / 2 - un.h * k / 2 - at.y * k
	var oz: int = -at.z * k - a.base
	if k == 1 and ox == 0 and oy == 0 and oz == 0 and un.w == w and un.h == h and un.d == d:
		im = un.im.duplicate()
		tall = un.tall
	else:
		im = Image.create(w * (1 + d), h, false, Image.FORMAT_RGBA8)
		var x0 := maxi(0, floori(-ox / float(k)))
		var y0 := maxi(0, floori(-oy / float(k)))
		var win := Rect2i(x0, y0, mini(un.w, ceili((w - ox) / float(k))) - x0, mini(un.h, ceili((h - oy) / float(k))) - y0)
		if not win.has_area():
			return null
		for uz in range(un.d):
			var z := uz * k + oz
			if z + k <= 0 or z >= d:
				continue
			var sl: Image = un.im.get_region(Rect2i(un.w * (1 + uz) + win.position.x, win.position.y, win.size.x, win.size.y))
			if k > 1:
				sl.resize(win.size.x * k, win.size.y * k, Image.INTERPOLATE_NEAREST)
			var to := Vector2i(win.position.x * k + ox, win.position.y * k + oy)
			var cut := Rect2i(to, sl.get_size()).intersection(Rect2i(0, 0, w, h))
			for zz in range(maxi(z, 0), mini(z + k, d)):
				im.blit_rect(sl, Rect2i(cut.position - to, cut.size), Vector2i(w * (1 + zz), 0) + cut.position)
		for y in range(h):
			var uy := floori((y - oy) / float(k))
			if uy < 0 or uy >= un.h:
				continue
			for x in range(w):
				var ux := floori((x - ox) / float(k))
				if ux >= 0 and ux < un.w:
					var t: int = un.tall[uy * un.w + ux]
					if t > 0:
						tall[y * w + x] = clampi(t * k + oz, 0, d)
	im.blit_rect_mask(a.im, a.im, Rect2i(w, 0, w * d, h), Vector2i(w, 0))
	var top: PackedByteArray = a.top.duplicate()
	for i in range(1, w * h):                 # texel 0 is the model's own flag (voxlib.py true_shade)
		var t := tall[i]
		if t > 0:
			top[i * 4 + 3] = (128 if top[i * 4 + 3] > 127 else 0) + mini(t, 126)
	im.blit_rect(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, top), Rect2i(0, 0, w, h), Vector2i.ZERO)
	return Packed.of(im, w, h, d)
