extends Button
## A Broadside ship card of the collection (album.gd): the ship in its edition,
## its name, and the editions you have as pips; a dark outline when you lack it.

const Album := preload("res://src/broadside/album.gd")
const Edition := preload("res://src/broadside/edition.gd")
const Card := preload("res://src/broadside/card.gd")
const Ships := preload("res://src/broadside/ships.gd")
const Style := preload("res://src/ui/ui_style.gd")
const RARE := [Color("#93a2b0"), Color("#7fe3b4"), Color("#6fb4ff"), Color("#c79bff"), Color("#f6c75a")]
const HEAD := 13.0

var g
var d := {}
var ed := ""                     # "": you have no card of it
var fresh := false
var pips := true                 # the editions you have, along the foot
var line := ""                   # under the picture, instead of its rarity
var t := 0.0

func _init(game, card: Dictionary, edition: String, w: float, foot := "", can := false):
	g = game
	d = card
	ed = edition
	line = foot
	custom_minimum_size = Vector2(w, round(w * 0.6) + HEAD * 2.0)
	size = custom_minimum_size
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for k in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	if not can:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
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
	var f: Font = g.ui.ui_bold
	var r := Rect2(Vector2.ZERO, size)
	var art := Rect2(2, HEAD, size.x - 4, size.y - HEAD * 2.0)
	var rare: Color = RARE[Album.rarity(d)]
	draw_rect(Rect2(2, 3, size.x, size.y), Color(0, 0, 0, 0.35))
	draw_rect(r, Color("#1b2430") if ed != "" else Color("#1c2533"))
	if ed == "":
		Edition.ship(self, g, art, d, "standard", Color(0.0, 0.0, 0.0, 0.8))
		draw_rect(r, Color("#364152") if not is_hovered() else Color("#5a6778"), false, 1.0)
		Card.ink(self, f, Vector2(4, 10), str(d.name), HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, 8, Color("#6d7885"))
		Card.ink(self, f, Vector2(4, size.y - 3), Album.RARITY[Album.rarity(d)] if line == "" else line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, 8, Color(rare, 0.55))
		if has_focus():
			draw_rect(r.grow(2), Color.WHITE, false, 1.0)
		return
	Edition.back(self, art, d, ed)
	Edition.ship(self, g, art, d, ed)
	Edition.over(self, g, art, d, ed, t)
	draw_rect(r, Color.WHITE if is_hovered() else Edition.edge(ed, d, rare.darkened(0.35)), false, 1.0)
	Card.ink(self, f, Vector2(4, 10), str(d.name), HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, 8, Color.WHITE)
	Card.ink(self, f, Vector2(4, size.y - 3), Album.RARITY[Album.rarity(d)] if line == "" else line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 8, 8, rare)
	if pips and line == "":
		var have: int = g.broadside.album.owned(str(d.id)).size()
		for i in range(have if have > 1 else 0):
			draw_rect(Rect2(size.x - 6 - i * 5, size.y - 8, 3, 4), Style.GOLD)
	if fresh:
		var w := f.get_string_size("NEW", HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 6.0
		draw_rect(Rect2(size.x - w, 0, w, 11), Style.WARN)
		Card.ink(self, f, Vector2(size.x - w, 9), "NEW", HORIZONTAL_ALIGNMENT_CENTER, w, 8, Style.INK)
	if has_focus():
		draw_rect(r.grow(2), Color.WHITE, false, 1.0)
