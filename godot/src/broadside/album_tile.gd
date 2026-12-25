extends Button
## A Broadside ship card of the collection (album.gd): the ship in its edition,
## its name, and the editions you have as pips; a dark outline when you lack it.

const Album := preload("res://src/broadside/album.gd")
const Look := preload("res://src/broadside/look.gd")
const Edition := preload("res://src/broadside/edition.gd")
const Card := preload("res://src/broadside/card.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Style := preload("res://src/ui/ui_style.gd")
const RARE := [Color("#ffffff"), Color("#7fe3b4"), Color("#6fb4ff"), Color("#c79bff"), Color("#f6c75a")]
const HEAD := 17.0

var g
var d := {}
var ed := ""                     # "": you have no card of it
var fresh := false
var pips := true                 # the editions you have, along the foot
var line_ := ""                  # under the picture, instead of its rarity
var t := 0.0

func _init(game, card: Dictionary, edition: String, w: float, foot := "", can := false):
	g = game
	d = card
	ed = edition
	line_ = foot
	custom_minimum_size = Vector2(w, round(w * 0.6) + HEAD * 2.0)
	size = custom_minimum_size
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for k in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	if not can:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	set_process(ed in Edition.SHINY)

## Cards you have just been given, side by side: what album.gd give() returned.
static func row(game, got: Array, w := 116.0) -> Control:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 10)
	for c in got:
		var foot: String = Album.EDITIONS[c.ed][0]
		if c.spare > 0:
			foot = "Had it: +%d cr" % c.spare
		var tile = new(game, Ships.card(c.id), c.ed, w, foot)
		tile.fresh = c.spare == 0
		h.add_child(tile)
	return h

func _process(dt: float):
	var was := int(t * 20.0)
	t += dt
	if int(t * 20.0) != was and is_visible_in_tree():
		queue_redraw()

func _draw():
	var r := Rect2(Vector2.ZERO, size)
	var art := Rect2(5, HEAD, size.x - 10, size.y - HEAD * 2.0)
	var level := Album.rarity(d)
	var line := Look.col("outline")
	var tint: Color = Look.CLASS.get(d.cls, Look.CLASS.M)
	Look.plate(self, Rect2(1, 4, size.x, size.y), Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 0, 10)
	if is_hovered() or has_focus():
		Look.plate(self, r.grow(3), Color.WHITE, line, 1, 12)
	var foot := str(Album.RARITY[level]) if line_ == "" else line_
	if ed == "":
		var grey := Look.col("page").darkened(0.16) if Look.wood() else Look.col("page").lightened(0.06)
		Look.plate(self, r, grey, Color(line, 0.45), 2, 10)
		Edition.ship(self, g, art, d, "standard", Color(0.0, 0.0, 0.0, 0.42))
		Look.shout(self, Vector2(0, size.y * 0.5 + 9.0), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, 26, Color(1, 1, 1, 0.85), 2.0, Vector2.ZERO, 6)
		Card.ink(self, Look.BIG, Vector2(8, 11.5), str(d.name), HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 10, Look.col("dim"))
		Card.ink(self, Look.TEXT, Vector2(8, size.y - 4), foot, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 9, Look.col("dim"))
		return
	Look.plate(self, r, tint, line, 2, 10)
	draw_rect(art.grow(1), line)
	if ed == "standard":
		draw_rect(art, tint.lerp(Look.col("card"), 0.62))
		Look.rays(self, art, art.get_center(), Color(1, 1, 1, 0.3), 11, 0.2)
	else:
		Edition.back(self, art, d, ed)
	Edition.ship(self, g, art, d, ed)
	Edition.over(self, g, art, d, ed, t)
	Look.shout(self, Vector2(8, 11.5), str(d.name), HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 10, Color.WHITE, 2.0, Vector2.ZERO, 4)
	Look.shout(self, Vector2(8, size.y - 4.5), foot, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 9, RARE[level] if line_ == "" else Color("#ffe9a8"), 2.0, Vector2.ZERO, 4)
	if pips and line_ == "":
		var have: int = g.broadside.album.owned(str(d.id)).size()
		for i in range(have if have > 1 else 0):
			draw_circle(Vector2(size.x - 10 - i * 7, size.y - 8), 3.0, line)
			draw_circle(Vector2(size.x - 10 - i * 7, size.y - 8), 2.0, Color("#ffd84a"))
	if fresh:
		var c := Vector2(size.x - 8, 6)
		var pts := PackedVector2Array()
		for i in range(20):
			pts.append(c + Vector2.from_angle(TAU * i / 20.0) * (17.0 if i % 2 else 13.0))
		draw_colored_polygon(pts, line)
		for i in range(20):
			pts[i] = c + (pts[i] - c) * 0.88
		draw_colored_polygon(pts, Look.col("red"))
		Look.shout(self, c + Vector2(-20, 3.5), "New!", HORIZONTAL_ALIGNMENT_CENTER, 40, 9, Color.WHITE, 2.0, Vector2.ZERO, 3)
