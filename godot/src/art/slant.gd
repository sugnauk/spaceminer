extends RefCounted
## Copies of a model made in play for walls that run at a slant
## (stations/deck_slants.gd), so no kit needs drawing twice. voxel.gd sprite()
## asks here for every name that starts with PRE:
##   vx_slant#lean:H#MODEL      each column moved back or forward as far as it lies
##                              along the wall: H half tiles a tile, minus is
##                              north to the east
##   vx_slant#lean:H:C:N#MODEL  only the N columns from C on
##   vx_slant#cut:A:B:S#MODEL   a floor tile cut along a line: A and B hundredths of a
##                              tile down its west and east edge; S 1 keeps the
##                              south of it, -1 the north

const Packed := preload("res://src/art/packed_tex.gd")
const PRE := "vx_slant#"
const LIP := 4.0                # world units of floor left under the wall

static var made := {}           # name -> model, shared by every layer

static func lean(host: String, slope: float, from := -1, n := 0) -> String:
	return PRE + "lean:%d%s#%s" % [roundi(slope * 2.0), "" if from < 0 else ":%d:%d" % [from, n], host]

static func cut(host: String, a: float, b: float, keep: int) -> String:
	return PRE + "cut:%d:%d:%d#%s" % [roundi(a * 100.0), roundi(b * 100.0), keep, host]

## The model a copy was made from; any other name as it is.
static func host(nm: String) -> String:
	return nm.substr(nm.find("#", PRE.length()) + 1) if nm.begins_with(PRE) else nm

## A strip off the side of a model: what the whole of it does to the air round it
## (art/room_life.gd) comes from its middle one.
static func part(nm: String) -> bool:
	return made.has(nm) and made[nm] != null and bool(made[nm].get("part", false))

static func model(v, nm: String):
	if made.has(nm):
		return made[nm]
	var s = v.sprite(host(nm))
	if s == null or not s.get("volume_atlas", false) or s.get("tex") == null:
		return s
	var how := nm.substr(PRE.length()).get_slice("#", 0).split(":")
	var im: Image = Packed.pixels(s.tex)
	var out: Dictionary = (s as Dictionary).duplicate(true) if im == null or im.is_empty() else {}
	if out.is_empty():
		if im.is_compressed():
			im.decompress()
		im.clear_mipmaps()
		im.convert(Image.FORMAT_RGBA8)
		out = _lean(s, im, int(how[1]) * 0.5, int(how[2]) if how.size() > 2 else 0, int(how[3]) if how.size() > 2 else int(s.w)) if how[0] == "lean" \
			else _cut(s, im, int(how[1]) * 0.01, int(how[2]) * 0.01, int(how[3]))
	out.name = nm
	made[nm] = out
	return out

static func _lean(s: Dictionary, im: Image, slope: float, from: int, n: int) -> Dictionary:
	var w := int(s.w)
	var h := int(s.h)
	var d := int(s.depth)
	var w2 := n if n == w else n + 2          # a strip gets an empty column either side
	var x0 := 0 if n == w else 1
	var room := ceili(absf(slope) * n * 0.5)
	var h2 := h + room * 2
	var to := Image.create_empty(w2 * (1 + d), h2, false, Image.FORMAT_RGBA8)
	var corner := im.get_pixel(0, 0)           # says what kind of atlas it is
	im.set_pixel(0, 0, Color(0, 0, 0, 0))
	for i in range(n):
		if from + i < 0 or from + i >= w:
			continue
		var y := room + roundi(slope * (i + 0.5 - n * 0.5))
		for z in range(1 + d):
			to.blit_rect(im, Rect2i(from + i + w * z, 0, 1, h), Vector2i(x0 + i + w2 * z, y))
	to.set_pixel(0, 0, corner)
	var out := s.duplicate(true)
	out.w = w2
	out.h = h2
	var lit: Array = []
	for l in (s.get("anchors", {}) as Dictionary).get("lights", []):
		var x := float(l[0]) + w * 0.5 - from - n * 0.5
		if absf(x) <= n * 0.5:
			lit.append([x, float(l[1]) + x * slope])
	if out.has("anchors") and out.anchors.has("lights"):
		out.anchors.lights = lit
	out["part"] = w / 2 < from or w / 2 >= from + n       # not the strip with the model's middle in it
	out.tex = Packed.of(to, w2, h2, d)
	return out

static func _cut(s: Dictionary, im: Image, a: float, b: float, keep: int) -> Dictionary:
	var w := int(s.w)
	var h := int(s.h)
	var pad := int(s.get("pad", 1))
	var lip := LIP / (1.5 * float(s.get("fine", 1.0)))
	var corner := im.get_pixel(0, 0)
	for x in range(w):
		var y := pad + lerpf(a, b, clampf((x + 0.5 - pad) / (w - pad * 2.0), 0.0, 1.0)) * (h - pad * 2.0)
		var y0 := 0 if keep > 0 else clampi(roundi(y + lip), 0, h)
		var y1 := clampi(roundi(y - lip), 0, h) if keep > 0 else h
		if y1 > y0:
			for z in range(1 + int(s.depth)):
				im.fill_rect(Rect2i(x + w * z, y0, 1, y1 - y0), Color(0, 0, 0, 0))
	im.set_pixel(0, 0, corner)
	var out := s.duplicate(true)
	out.tex = Packed.of(im, w, h, int(s.depth))
	return out
