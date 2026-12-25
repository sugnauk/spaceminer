extends Button
## A Broadside ship card of the collection (album.gd): the ship in its edition,
## its name, and the editions you have as pips; a dark outline when you lack it.

const Album := preload("res://src/broadside/album.gd")
const Look := preload("res://src/broadside/look.gd")
const Edition := preload("res://src/broadside/edition.gd")
const Card := preload("res://src/broadside/card.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Style := preload("res://src/ui/ui_style.gd")
const RARE := [Color("#a9b4c4"), Color("#7fe3b4"), Color("#6fb4ff"), Color("#c79bff"), Color("#f6c75a")]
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
	var art := Rect2(4, HEAD, size.x - 8, size.y - HEAD * 2.0)
	var level := Album.rarity(d)
	var tint: Color = Look.CLASS.get(d.cls, Look.CLASS.M)
	var foot := str(Album.RARITY[level]) if line_ == "" else line_
	var have := ed != ""
	var body: Color = Look.col("card").lerp(tint, 0.16) if have else Look.col("page").lightened(0.03)
	Look.plate(self, Rect2(1, 3, size.x, size.y), Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 0, 11)
	if is_hovered() or has_focus():
		Look.plate(self, r.grow(3), Color(Look.col("go"), 0.3), Color(0, 0, 0, 0), 0, 13)
	Look.plate(self, r, body, Edition.edge(ed, d, tint.lerp(body, 0.45)) if have else Color(Look.col("calm_edge"), 0.6), 1, 10)
	if not have:
		Edition.ship(self, g, art, d, "standard", Color(0.0, 0.0, 0.0, 0.5))
	else:
		if ed == "standard":
			draw_rect(art, Look.col("card").darkened(0.22))
			Look.light(self, art, art.get_center(), art.size * Vector2(1.3, 1.5), Color(tint, 0.42), Edition.soft())
		else:
			Edition.back(self, art, d, ed)
		Edition.ship(self, g, art, d, ed)
		Edition.over(self, g, art, d, ed, t)
		Look.corners(self, art, body, 7.0)
	var k := 2.0
	Card.ink(self, Look.FACE, Vector2(8, 11.5), str(d.name), HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 9.5, Look.col("ink") if have else Look.col("dim"), k)
	Card.ink(self, Look.FACE, Vector2(8, size.y - 5.0), foot, HORIZONTAL_ALIGNMENT_LEFT, size.x - 12, 8.5, RARE[level] if have else Color(RARE[level], 0.6), k)
	if pips and have and line_ == "":
		var n: int = g.broadside.album.owned(str(d.id)).size()
		for i in range(n if n > 1 else 0):
			draw_circle(Vector2(size.x - 9 - i * 6, size.y - 8), 1.8, Look.col("go"))
	if fresh:
		var tag := Rect2(size.x - 28.0, 3.0, 24.0, 11.0)
		Look.plate(self, tag, Look.col("go"), Color(0, 0, 0, 0), 0, 6)
		Card.ink(self, Look.FACE, tag.position + Vector2(0, 8.6), "New", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 8, Look.col("go_ink"), k)
