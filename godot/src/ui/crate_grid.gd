extends Control
## A crate grid you can see and touch (UI overhaul stage 2): one hold.gd
## pack() layout drawn as the same crates that stand in the bay (seen from
## above, pictures from art/voxel/pipeline/cargo.py icons) on a deck of cells. Click a crate
## to pick its lot (every crate of that lot lights up), drag it onto another
## grid to move it. The cargo screen (stations/cargo_panel.gd) puts your
## ship's hold and the place's storage side by side.
##
##   var cg := CrateGrid.new(g, "hold", lay, 30.0)
##   cg.picked.connect(func(side, id): ...)
##   cg.dropped.connect(func(from_side, id, to_side): ...)

signal picked(side: String, id: String)
signal dropped(from_side: String, id: String, to_side: String)

var g
var side := ""
var lay: Dictionary = {}
var cell := 30.0
var sel := ""
var hover := ""
var accent := Color("#ffb347")
var lock := ""                    # why nothing can be dropped here ("" when it can)

const GAP := 2.0
const CargoFx := preload("res://src/art/cargo_fx.gd")
static var _pics := {}            # kind_size -> [picture, the part in the goods' colour]

static func pics(id: String, size_: String) -> Array:
	var key := "%s_%s" % [CargoFx.kind(id), size_]
	if not _pics.has(key):
		var pair: Array = []
		for tag in ["", "_tint"]:
			var im: Image = (load("res://assets/ui/cargo/%s%s.png" % [key, tag]) as Texture2D).get_image()
			if im.is_compressed():
				im.decompress()
			im.generate_mipmaps()         # they are drawn at half size and less
			pair.append(ImageTexture.create_from_image(im))
		_pics[key] = pair
	return _pics[key]

## Crate c on a canvas, filling r.
static func draw_crate(ci: CanvasItem, c: Dictionary, r: Rect2, lit := 0.0, fade := 1.0):
	var turned: bool = str(c.size) == "1x2" and int(c.w) == 2
	var box := Vector2(r.size.y, r.size.x) if turned else r.size
	ci.draw_set_transform(r.get_center(), PI * 0.5 if turned else 0.0)
	var pair := pics(str(c.id), str(c.size))
	var at := Rect2(-box * 0.5, box)
	var w := 1.0 + lit
	ci.draw_texture_rect(pair[0], at, false, Color(w, w, w, fade))
	var col := (c.col as Color).lightened(0.12 + lit)
	ci.draw_texture_rect(pair[1], at, false, Color(col, fade))
	ci.draw_set_transform(Vector2.ZERO)

func _init(game, s: String, layout: Dictionary, c := 30.0):
	g = game
	side = s
	lay = layout
	cell = c
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(int(lay.get("w", 1)) * cell + 8.0, maxi(1, int(lay.get("h", 1))) * cell + 8.0 + (cell * 0.7 if not (lay.get("overflow", []) as Array).is_empty() else 0.0))
	mouse_exited.connect(func():
		hover = ""
		queue_redraw())

func _origin() -> Vector2:
	var gw := int(lay.get("w", 1)) * cell
	return Vector2(maxf(4.0, (size.x - gw) * 0.5), 4.0)

func _rect(c: Dictionary) -> Rect2:
	var o := _origin()
	return Rect2(o + Vector2(int(c.x), int(c.y)) * cell + Vector2(GAP, GAP) * 0.5, Vector2(int(c.w), int(c.h)) * cell - Vector2(GAP, GAP))

## The lot under a point ("" for none).
func id_at(at: Vector2) -> String:
	for c in lay.get("crates", []):
		if _rect(c).has_point(at):
			return str(c.id)
	return ""

func _gui_input(e: InputEvent):
	if e is InputEventMouseMotion:
		var h := id_at(e.position)
		if h != hover:
			hover = h
			tooltip_text = _tip(h)
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var id := id_at(e.position)
		if id != "":
			picked.emit(side, id)
			accept_event()

func _tip(id: String) -> String:
	if id == "":
		return ""
	var n := 0
	var nm := id
	for c in lay.get("crates", []) + lay.get("overflow", []):
		if str(c.id) == id:
			n += int(c.units)
			nm = str(c.name)
	return "%s  ·  %d units" % [nm, n]

func _get_drag_data(at: Vector2):
	var id := id_at(at)
	if id == "":
		return null
	var c := _crate_of(id)
	var pv := Control.new()
	pv.texture_filter = texture_filter
	pv.size = Vector2(int(c.get("w", 1)), int(c.get("h", 1))) * cell
	if not c.is_empty():
		pv.draw.connect(func(): draw_crate(pv, c, Rect2(Vector2.ZERO, pv.size), 0.1, 0.85))
	set_drag_preview(pv)
	return {"crate_from": side, "id": id}

func _can_drop_data(_at: Vector2, d) -> bool:
	return d is Dictionary and d.has("crate_from") and str(d.crate_from) != side and lock == ""

func _drop_data(_at: Vector2, d):
	dropped.emit(str(d.crate_from), str(d.id), side)

func _crate_of(id: String) -> Dictionary:
	for c in lay.get("crates", []):
		if str(c.id) == id:
			return c
	return {}

func _draw():
	var o := _origin()
	var w := int(lay.get("w", 1))
	var h := int(lay.get("h", 1))
	var n := int(lay.get("cells", w * h))
	var font := get_theme_default_font()
	# the deck: a plate per cell that exists
	draw_rect(Rect2(o - Vector2(3, 3), Vector2(w, h) * cell + Vector2(6, 6)), Color(0.02, 0.04, 0.07, 0.85))
	for y in range(h):
		for x in range(w):
			var r := Rect2(o + Vector2(x, y) * cell + Vector2(1, 1), Vector2(cell, cell) - Vector2(2, 2))
			if y * w + x < n:
				draw_rect(r, Color(0.16, 0.22, 0.3, 0.55))
				draw_rect(r, Color(0.35, 0.45, 0.58, 0.35), false, 1.0)
			else:
				draw_rect(r, Color(0.05, 0.06, 0.08, 0.6))
	# crates
	for c in lay.get("crates", []):
		var r := _rect(c)
		var col: Color = c.col
		var on := str(c.id) == sel
		var hv := str(c.id) == hover
		draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.45))       # its shadow on the deck
		draw_crate(self, c, r, 0.12 if hv or on else 0.0)
		if on or hv:
			draw_rect(r, Color.WHITE if on else Color(col.lightened(0.3), 0.8), false, 2.0 if on else 1.0)
		if on:
			draw_rect(r.grow(2.0), Color(accent, 0.9), false, 1.5)
		# label: units, and a short name on bigger crates
		var fs := 9 if cell >= 26.0 else 8
		_label(font, r.position + Vector2(3, r.size.y - 4.0), str(int(c.units)), r.size.x - 4.0, fs)
		if r.size.x >= cell * 1.5 or r.size.y >= cell * 1.5:
			_label(font, r.position + Vector2(3, fs + 3.0), str(c.name), r.size.x - 6.0, fs)
	# stacked on top (more than the grid holds)
	var over: Array = lay.get("overflow", [])
	if not over.is_empty():
		var y0 := o.y + h * cell + 4.0
		draw_string(font, Vector2(o.x, y0 + 10.0), "+%d crates stacked on top" % over.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.75, 0.4))

## Small text that reads on any crate: a dark outline under it.
func _label(font: Font, at: Vector2, txt: String, w: float, fs: int):
	draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, w, fs, 4, Color(0.02, 0.03, 0.05, 0.9))
	draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, w, fs, Color(1, 1, 1, 0.97))
