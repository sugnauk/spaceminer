extends RefCounted
## The look of the touch buttons, shared by flight and on foot (touch.gd):
## square glass tiles with two cut corners, a teal rim and a voxel icon, a
## count in the corner, a shade that drains while they recharge. A button is a Dictionary:
##   id, label, at (centre), r (half its height), hold (held, not tapped)
## and, when it needs them: icon (ui_style.gd) or tex (a picture), col, count,
## cd (0..1 still to wait) with secs, dim (nothing to use), lit (use me now),
## ring (0..1 gauge along its top), w (half its width, when it is a bar).

const Style := preload("res://src/ui/ui_style.gd")
const FILL := Color(0.035, 0.095, 0.14, 0.62)
const LINE := Color(0.45, 0.76, 0.83, 0.62)
const HELD := Color(0.87, 0.95, 0.98, 0.45)
const HOT := Color(0.92, 0.97, 1.0, 0.95)
const TEXT := Color(0.9, 0.95, 0.98, 0.95)
const SLOP := 9.0            # a finger may miss a button's rim by this much

## The button under a finger: the nearest one, its rim and SLOP included.
static func hit(list: Array, pos: Vector2) -> Dictionary:
	var best := {}
	var best_d := SLOP
	for b in list:
		var o := (pos - (b.at as Vector2)).abs()
		var d := maxf(o.x - float(b.get("w", b.r)), o.y - float(b.r))
		if d <= best_d:
			best_d = d
			best = b
	return best

static func outline(b: Dictionary, grow := 0.0) -> PackedVector2Array:
	var c: Vector2 = b.at
	var r := float(b.r) + grow
	var w := maxf(float(b.get("w", b.r)), float(b.r)) + grow
	var k := minf(r * 0.34, 14.0)
	return PackedVector2Array([c + Vector2(-w + k, -r), c + Vector2(w, -r), c + Vector2(w, r - k), c + Vector2(w - k, r), c + Vector2(-w, r), c + Vector2(-w, -r + k)])

static func draw(ci: CanvasItem, font: Font, b: Dictionary, held: bool, t: float):
	var c: Vector2 = b.at
	var r := float(b.r)
	var col: Color = b.get("col", Style.ACCENT)
	var dim: bool = b.get("dim", false)
	var lit: bool = b.get("lit", false)
	var cd := clampf(float(b.get("cd", 0.0)), 0.0, 1.0)
	var pts := outline(b)
	ci.draw_colored_polygon(outline(b, 2.0), Color(0, 0, 0, 0.16))
	ci.draw_colored_polygon(pts, HELD if held else FILL)
	if lit and not held:
		ci.draw_colored_polygon(pts, Color(col, 0.22 + 0.1 * sin(t * 4.0)))
	var fade := 0.38 if dim else (0.55 if cd > 0.0 else 1.0)
	var label := str(b.get("label", ""))
	var small := r < 20.0
	var wide := float(b.get("w", 0.0)) > r + 1.0
	var tex: Texture2D = b.get("tex")
	if tex == null and b.has("icon"):
		tex = Style.icon(str(b.icon), col, 4)
	if tex != null:
		var ts := tex.get_size()
		var box := r * (1.5 if b.has("tex") else (1.22 if small else 1.12))
		var s := ts * (box / maxf(ts.x, ts.y))
		var at := c + (Vector2(-float(b.get("w", 0.0)) + r, 0) if wide else Vector2(0, 0.0 if small else -r * 0.14))
		ci.draw_texture_rect(tex, Rect2(at - s * 0.5, s), false, Color(1, 1, 1, fade))
	if cd > 0.0:
		ci.draw_rect(Rect2(c + Vector2(-r, r - 2.0 * r * cd), Vector2(2.0 * r, 2.0 * r * cd)), Color(0.0, 0.02, 0.04, 0.55))
	var line := HOT if held else (Color(col, 0.95) if lit else Color(LINE, LINE.a * (0.5 if dim else 1.0)))
	var rim := pts.duplicate()
	rim.append(pts[0])
	ci.draw_polyline(rim, line, 2.0 if lit or r > 34.0 else 1.4, true)
	if b.has("ring"):
		var bar := Rect2(c + Vector2(-r, -r - 7.0), Vector2(r * 2.0, 3.0))
		ci.draw_rect(bar, Color(0, 0, 0, 0.5))
		ci.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(b.ring), 0.0, 1.0), 3.0)), col)
	if cd > 0.0 and int(b.get("secs", 0)) > 0:
		text(ci, font, c + Vector2(0, 6), str(b.secs), 16, TEXT)
	elif wide:
		text(ci, font, c + Vector2(r * 0.55, 5), label, 13, TEXT)
	elif not small:
		text(ci, font, c + Vector2(0, r * 0.74), label, 11 if r > 34.0 else 9, Color(TEXT, 0.45 if dim else 0.95))
	if b.has("count"):
		var q := c + Vector2(r - 5.0, -r + 5.0)
		var n := str(b.count)
		var hw := maxf(7.5, font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x * 0.5 + 4.0)
		var tag := {"at": q, "r": 7.5, "w": hw}
		ci.draw_colored_polygon(outline(tag), Color(0.03, 0.08, 0.12, 0.95))
		ci.draw_polyline(outline(tag), Color(LINE, 0.4 if dim else 0.9), 1.0, true)
		text(ci, font, q + Vector2(0, 3.5), n, 10, Color(TEXT, 0.5 if dim else 1.0))

## A stick: a quiet ring, lit on the side it is pushed towards.
static func stick(ci: CanvasItem, base: Vector2, vec: Vector2, r: float, live: bool, col := LINE):
	var a := 1.0 if live else 0.55
	ci.draw_circle(base, r, Color(FILL, FILL.a * a * 0.8))
	ci.draw_arc(base, r, 0, TAU, 56, Color(col, 0.5 * a), 1.5, true)
	var v := vec.limit_length(1.0)
	if v.length() > 0.14:
		var d := v.angle()
		ci.draw_arc(base, r, d - 0.6, d + 0.6, 20, Color(HOT, 0.4 + 0.6 * v.length()), 3.5, true)
	var k := base + v * (r - 8.0)
	ci.draw_circle(k, 23.0, Color(0.1, 0.24, 0.32, 0.85 * a))
	ci.draw_arc(k, 23.0, 0, TAU, 40, Color(HOT, 0.85 * a), 2.0, true)
	ci.draw_circle(k, 6.0, Color(HOT, 0.35 * a))

## The trigger dragged into an aim: an arrow off its rim.
static func aim(ci: CanvasItem, b: Dictionary, v: Vector2):
	var d := v.normalized()
	var c: Vector2 = b.at
	ci.draw_arc(c, (float(b.r) * 1.42), d.angle() - 0.5, d.angle() + 0.5, 20, HOT, 3.0, true)
	var tip := c + d * ((float(b.r) * 1.42) + 22.0 + 8.0 * v.length())
	ci.draw_colored_polygon(PackedVector2Array([tip + d * 9.0, tip + d.orthogonal() * 8.0, tip - d.orthogonal() * 8.0]), HOT)

static func text(ci: CanvasItem, font: Font, at: Vector2, s: String, fs: int, col: Color):
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	ci.draw_string_outline(font, at - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0.03, 0.06, 0.75 * col.a))
	ci.draw_string(font, at - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

const TRIGGER := 57.0        # half the trigger's side
const TILE := 27.0           # and half a tile's
const STEP := 60.0
const EDGE := Vector2(24, 22)      # the block's gap to the corner

## Put a button in its place: the trigger in the corner, the rest in columns
## of two to its left. 0 and 1 are the nearest, bottom one first. A place
## never moves, so the thumb learns it.
static func trigger(list: Array, b: Dictionary, size: Vector2):
	b["r"] = TRIGGER
	b["at"] = size - EDGE - Vector2(TRIGGER, TRIGGER)
	list.append(b)

static func place(list: Array, b: Dictionary, size: Vector2, i: int):
	b["r"] = TILE
	b["at"] = size - EDGE - Vector2(2.0 * TRIGGER + 6.0 + TILE + (i / 2) * STEP, TILE + (i % 2) * STEP)
	list.append(b)

## A wide button standing on the trigger: the interact key.
static func use_bar(size: Vector2, word: String) -> Dictionary:
	return {"id": "use", "label": word, "icon": "hand", "col": Style.GOLD, "lit": true, "r": 21.0, "w": TRIGGER,
		"at": size - EDGE - Vector2(TRIGGER, 2.0 * TRIGGER + 28.0)}

## Small buttons along the top, from the right: [[id, icon], ...].
static func top_row(ids: Array, right: float) -> Array:
	var out: Array = []
	for i in range(ids.size()):
		out.append({"id": ids[i][0], "label": "", "icon": ids[i][1], "r": 18.0, "at": Vector2(right - 18.0 - i * 44.0, 26.0)})
	return out
