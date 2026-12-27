extends RefCounted
## Cats and dogs in their coats, coloured as they are needed. Their models
## (art/voxel/pipeline/own_pets.py, vx_own_*) hold codes for colours: which part
## of the animal a voxel is, and whether it lies in a stripe or a patch. A coat
## is a colour for each code (assets/voxel/pet_coats.json), so any breed can
## wear any coat without a model for each.
##
## A dressed model's name is its own, then what it wears:
##   vx_own_short_s@ginger.bell.navy     build, pose, coat, collar and its colour
##   vx_own_slim@points                  no collar
##   vx_own_bed_nest_a@rust              a bed and its cloth
## voxel.gd sprite() makes it here the first time it is asked for.

const Packed := preload("res://src/art/packed_tex.gd")
const PRE := "vx_own_"
const DIR := "res://assets/voxel/"
const OPEN := 215                # how open to the sky a collar's voxels are, of 255

static var table := {}

static func data() -> Dictionary:
	if table.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + "pet_coats.json"))
		table = d if d is Dictionary else {}
	return table

static func model(name: String):
	var base := name.get_slice("@", 0)
	var f := FileAccess.open(DIR + base + ".json", FileAccess.READ)
	if f == null or data().is_empty():
		return null
	var s: Dictionary = JSON.parse_string(f.get_as_text())
	var im := Packed.source(DIR + base + ".png")
	if im == null or im.is_empty():
		return null
	if im.is_compressed():
		im.decompress()
	im.clear_mipmaps()
	im.convert(Image.FORMAT_RGBA8)
	var px := im.get_data()
	var w := int(s.w)
	var h := int(s.h)
	var d := int(s.depth)
	var wear := name.get_slice("@", 1).split(".") if name.contains("@") else PackedStringArray()
	var lut := _coat(s, wear)
	if not lut.is_empty():
		_colour(px, lut, w, h, d)
	if bool(s.get("coded", false)) and wear.size() > 2:
		_collar(px, s, wear[1], wear[2], w, h, d)
	s.erase("collars")
	s.name = name
	s.tex = Packed.of(Image.create_from_data(w * (1 + d), h, false, Image.FORMAT_RGBA8, px), w, h, d)
	return s

## What every code turns into, or nothing where the model is as it should be.
static func _coat(s: Dictionary, wear: PackedStringArray) -> PackedByteArray:
	var look := wear[0] if wear.size() > 0 else ""
	if bool(s.get("coded", false)):
		var c: Dictionary = data().coats
		return Marshalls.base64_to_raw(str(c.get(look, c.ginger)))
	var to = data().bed_colours.get(look)
	if to == null:
		return PackedByteArray()
	var out := PackedByteArray()
	for i in range(256):
		out.append(i)
	for i in range(2):
		out[int(data().cloth[i])] = int(to[i])
	return out

static func _colour(px: PackedByteArray, lut: PackedByteArray, w: int, h: int, d: int):
	var row := w * (1 + d)
	for y in range(h):
		var at := y * row * 4
		for i in range(at + 4 if y == 0 else at, at + w * 4, 4):        # the corner is the model's own flags
			if px[i + 3] > 0:
				px[i + 1] = lut[px[i + 1]]
		for i in range(at + w * 4, at + row * 4, 4):
			if px[i + 3] > 0:
				px[i] = lut[px[i]]

static func _collar(px: PackedByteArray, s: Dictionary, style: String, colour: String, w: int, h: int, d: int):
	var cells := Marshalls.base64_to_raw(str(s.get("collars", {}).get(style, "")))
	if cells.is_empty():
		return
	var t := data()
	var of := [int(t.collar_colours.get(colour, t.collar_colours.red)), int(t.collars[style])]
	var row := w * (1 + d) * 4
	var pad := int(s.pad)
	for i in range(0, cells.size(), 4):
		var x := cells[i] + pad
		var at := (h - 1 - pad - cells[i + 1]) * row
		var z := cells[i + 2]
		var m: int = of[cells[i + 3]]
		var v := at + (w * (1 + z) + x) * 4
		px[v] = m
		px[v + 3] = 255
		var top := at + x * 4
		if px[top] <= z + 1:
			if px[top] < z + 1:
				px[top + 2] = OPEN
			px[top] = z + 1
			px[top + 1] = m
			px[top + 3] = 255
