extends Button
## One command card on the table (table.gd). It glides to where it belongs. The
## faces come from tools/broadside_cards.py.

const ART := preload("res://assets/ui/broadside_cards.png")
const W := 64
const H := 92
const SIDE := 3                  # its edge, below the face
const FULL := Vector2(W, H + SIDE)
const TAB := Vector2(30, 21)     # tucked under a ship: its top edge, with rank and suit
const RANK := Rect2(1, 3, 15, 17)        # where the rank is on a face
const SIGNS := {9: 0, 13: 12, 23: 28}    # size of a suit's sign -> how far down the last row
const INKS := [Color("#ee7654"), Color("#f4be52"), Color("#5cc090"), Color("#7696e8")]     # a suit on a dark ground

const BACK_AT := [0, 3, 4, 5, 6, 7, 8]     # where the backs lie in the last row (album.gd BACKS)
static var back := 0             # the one you play with

var c := 0
var up := false                  # its face shows
var can := false                 # you may pick it now
var dull := false                # in your hand, but no use now
var picked := false
var barred := false              # the last play on its ship: these suits can't follow
var to := Vector2.ZERO           # where it belongs
var lean := 0.0                  # how it lies, in radians
var goal := FULL                 # and how big it is there
var wait := 0.0                  # s before it sets off
var held := false                # on the pointer

func _init(card: int):
	c = card
	size = FULL
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(s, StyleBoxEmpty.new())
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func show_as(face: bool, playable := false, faint := false, pick := false, bar := false):
	if face != up or playable != can or faint != dull or pick != picked or bar != barred:
		up = face
		can = playable
		dull = faint
		picked = pick
		barred = bar
		queue_redraw()
	disabled = not can
	focus_mode = Control.FOCUS_ALL if can else Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP if can else Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can else Control.CURSOR_ARROW

func glide(dt: float, pace := 13.0):
	if held:
		return
	if wait > 0.0:
		wait -= dt
		return
	var k := 1.0 - exp(-dt * pace)
	if position != to:
		position = to if position.distance_to(to) < 0.5 else position.lerp(to, k)
	if rotation != lean:
		rotation = lean if absf(rotation - lean) < 0.002 else lerpf(rotation, lean, k)
	pivot_offset = size * 0.5
	if size != goal:
		size = goal if absf(size.x - goal.x) < 0.5 else size.lerp(goal, k)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if size.x >= W else CanvasItem.TEXTURE_FILTER_LINEAR
		queue_redraw()

## A card held up can still be clicked where its foot was.
func _has_point(p: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size + Vector2(0, 14.0 if picked and not held else 0.0)).has_point(p)

func snap():
	wait = 0.0
	position = to
	size = goal
	rotation = lean
	pivot_offset = size * 0.5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if size.x >= W else CanvasItem.TEXTURE_FILTER_LINEAR
	queue_redraw()

## A suit's sign, n px (9, 13 or 23) at its own size, about p.
static func sign_(ci: CanvasItem, suit: int, p: Vector2, n := 13, k := 1.0, tint := Color.WHITE):
	var q := Vector2(n, n) * k
	ci.draw_texture_rect_region(ART, Rect2((p - q * 0.5).round(), q), Rect2(W + suit * 24, 4 * (H + SIDE) + SIGNS[n], n, n), tint)

## Words on a surface that is itself drawn k times as large, kept sharp: the
## letters are made at their real size. `base` is where that surface's own
## drawing is moved to.
static func ink(ci: CanvasItem, f: Font, at: Vector2, text: String, align: int, w: float, px: float, col: Color, k := 1.0, base := Vector2.ZERO, line := 0):
	ci.draw_set_transform(base + at, 0.0, Vector2.ONE / k)
	var ww := w * k if w > 0.0 else -1.0
	if line > 0:
		ci.draw_string_outline(f, Vector2.ZERO, text, align, ww, roundi(px * k), roundi(line * k), Color(0.04, 0.05, 0.08, 0.85 * col.a))
	ci.draw_multiline_string(f, Vector2.ZERO, text, align, ww, roundi(px * k), -1 if line == 0 else 1, col)
	ci.draw_set_transform(base)

static func back_rect(i: int) -> Rect2:
	return Rect2(BACK_AT[i] * W, 4 * (H + SIDE), W, H + SIDE)

## A box with round corners, as a line of points.
static func round_(r: Rect2, n: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for q in [[r.position + Vector2(n, n), 2], [Vector2(r.end.x - n, r.position.y + n), 3], [r.end - Vector2(n, n), 0], [Vector2(r.position.x + n, r.end.y - n), 1]]:
		for i in range(6):
			pts.append(q[0] + Vector2.from_angle((q[1] + i / 5.0) * PI * 0.5) * n)
	return pts

func _draw():
	var r := Rect2(Vector2.ZERO, size)
	var k := size.x / W
	var n := 2.0 * k
	if up and size.y < size.x:
		_tab(r, n)
		return
	draw_colored_polygon(round_(Rect2(Vector2(2, 3 + (4 if picked or held else 0)) * k, size - Vector2(1, 0)), n), Color(0, 0, 0, 0.32))
	var src := Rect2((c % 13) * W, (c / 13) * (H + SIDE), W, H + SIDE) if up else back_rect(back)
	var pts := round_(r, n)
	var uv := PackedVector2Array()
	for p in pts:
		uv.append((src.position + p / size * src.size) / ART.get_size())
	draw_colored_polygon(pts, Color(0.52, 0.55, 0.62) if dull else Color.WHITE, uv, ART)
	if picked or has_focus() or barred:
		var line := round_(r.grow(0.5), n)
		line.append(line[0])
		draw_polyline(line, Color("#ffc873") if picked else (Color.WHITE if has_focus() else Color("#f0787c")), 2.0 if picked or has_focus() else 1.0, true)

## Tucked under a ship, only what it is worth shows, as large as in your hand.
func _tab(r: Rect2, n: float):
	var shade := Color(0.52, 0.55, 0.62) if dull else Color.WHITE
	draw_colored_polygon(round_(r, n), Color("#a8997a") * shade)
	draw_colored_polygon(round_(Rect2(r.position, r.size - Vector2(0, 2)), n), Color("#e7dcc0") * shade)
	var k := size.x / TAB.x
	draw_texture_rect_region(ART, Rect2(Vector2(1.0, 1.0) * k, RANK.size * k), Rect2(Vector2((c % 13) * W, (c / 13) * (H + SIDE)) + RANK.position, RANK.size), shade)
	draw_texture_rect_region(ART, Rect2(Vector2(16.0, 3.0) * k, Vector2(13, 13) * k), Rect2(W + (c / 13) * 24, 4 * (H + SIDE) + SIGNS[13], 13, 13), shade)
