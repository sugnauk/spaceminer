extends Control
## Something left behind, close up, and what you see (stations/site_tale.gd):
## the thing itself on the left, swaying a little under a lamp, the words on
## the right. The game goes on behind it; walking off puts it away.

const Style := preload("res://src/ui/ui_style.gd")
const ItemView := preload("res://src/ui/item_view.gd")
const W := 720.0
const PIC := Vector2(250, 190)
const PAD := 16.0
const FS := 16
const LINE := 23.0

class CloseUp extends ItemView:
	var t := 0.0
	func _process(dt: float):
		t += dt
		if not dragging:
			turn = lerpf(turn, 0.16 * sin(t * 0.7) - 0.04, minf(1.0, dt * 4.0))
		vox.queue_redraw()

var g
var what := ""
var lines: Array = []
var read := 0
var of := 0
var story := ""                  # its title, once you have seen all of it
var show_k := 0.0
var closing := false
var f: Font
var fb: Font

func _init(game, nm: String, model: String, text: String, n: int, total: int, title := ""):
	g = game
	what = nm
	read = n
	of = total
	story = title
	f = g.ui.ui_font if g.ui.get("ui_font") != null else ThemeDB.fallback_font
	fb = g.ui.ui_bold if g.ui.get("ui_bold") != null else f
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ""
	var tw := W - PIC.x - PAD * 3.0
	for word in text.split(" "):
		var q := word if line == "" else line + " " + word
		if line != "" and f.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x > tw:
			lines.append(line)
			line = word
		else:
			line = q
	lines.append(line)
	size = Vector2(W, maxf(PIC.y + PAD * 2.0, 88.0 + lines.size() * LINE + 34.0))
	if not g.smoke:
		var pic := CloseUp.new(g, model, {}, PIC)
		pic.turn = 0.0
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.position = Vector2(PAD, (size.y - PIC.y) * 0.5)
		pic.size = PIC
		add_child(pic)
	modulate.a = 0.0

func close():
	closing = true

func _process(dt: float):
	show_k = move_toward(show_k, 0.0 if closing else 1.0, dt * 5.0)
	if closing and show_k <= 0.0:
		queue_free()
		return
	var vs := get_viewport_rect().size
	var k := minf(clampf(vs.y / 900.0, 0.75, 1.6), (vs.x - 24.0) / W)
	scale = Vector2(k, k)
	position = Vector2((vs.x - W * k) * 0.5, vs.y * 0.875 - size.y * k + (1.0 - show_k) * 14.0).round()
	modulate.a = show_k
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Style.GLASS_BOT)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Style.NEON, 0.55), false, 1.0)
	draw_rect(Rect2(PAD, (size.y - PIC.y) * 0.5, PIC.x, PIC.y), Color(0, 0, 0, 0.35))
	var x := PIC.x + PAD * 2.0
	draw_string(fb, Vector2(x, 42), what, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color.WHITE)
	for i in range(lines.size()):
		draw_string(f, Vector2(x, 76 + i * LINE), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FS, Color(0.86, 0.91, 0.95))
	var y := size.y - 24.0
	for i in range(of):
		draw_circle(Vector2(x + 5 + i * 16, y - 4), 4.0, Style.CYAN if i < read else Color(1, 1, 1, 0.18))
	if story != "":
		draw_string(fb, Vector2(x + of * 16 + 10, y + 1), "%s  ·  kept in your Records" % story, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Style.CYAN)
