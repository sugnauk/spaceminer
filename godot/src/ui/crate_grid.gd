extends Control
## A crate grid you can see and touch (UI overhaul stage 2): one hold.gd
## pack() layout drawn as coloured crates on a deck of cells. Click a crate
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

func _init(game, s: String, layout: Dictionary, c := 30.0):
	g = game
	side = s
	lay = layout
	cell = c
	mouse_filter = Control.MOUSE_FILTER_STOP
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
	var pv := ColorRect.new()
	var c := _crate_of(id)
	pv.color = Color(c.get("col", Color.WHITE), 0.8)
	pv.size = Vector2(int(c.get("w", 1)), int(c.get("h", 1))) * cell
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
		var body := col.darkened(0.35) if not hv else col.darkened(0.15)
		draw_rect(r, body)
		draw_rect(Rect2(r.position, Vector2(r.size.x, maxf(3.0, r.size.y * 0.18))), col.lightened(0.15))
		draw_rect(Rect2(r.position + Vector2(0, r.size.y - 3.0), Vector2(r.size.x, 3.0)), col.darkened(0.6))
		# slats: a crate, not a tile
		var sl := Color(col.darkened(0.55), 0.6)
		if r.size.x > cell * 1.5:
			draw_line(r.position + Vector2(r.size.x * 0.5, r.size.y * 0.2), r.position + Vector2(r.size.x * 0.5, r.size.y - 3.0), sl, 1.0)
		draw_line(r.position + Vector2(3, r.size.y * 0.2), r.end - Vector2(3, 3), Color(sl, 0.35), 1.0)
		draw_rect(r, Color.WHITE if on else Color(col.lightened(0.3), 0.7), false, 2.0 if on else 1.0)
		if on:
			draw_rect(r.grow(2.0), Color(accent, 0.9), false, 1.5)
		# label: units, and a short name on bigger crates
		var fs := 9 if cell >= 26.0 else 8
		var units := str(int(c.units))
		draw_string(font, r.position + Vector2(3, r.size.y - 5.0), units, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 4.0, fs, Color(1, 1, 1, 0.95))
		if r.size.x >= cell * 1.5 or r.size.y >= cell * 1.5:
			draw_string(font, r.position + Vector2(3, fs + 4.0), str(c.name), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 6.0, fs, Color(1, 1, 1, 0.9))
	# stacked on top (more than the grid holds)
	var over: Array = lay.get("overflow", [])
	if not over.is_empty():
		var y0 := o.y + h * cell + 4.0
		draw_string(font, Vector2(o.x, y0 + 10.0), "+%d crates stacked on top" % over.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1.0, 0.75, 0.4))
