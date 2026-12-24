extends CanvasLayer
## What a fight in the deep puts over the screen: its name, its health with
## the two places it changes, your tries, a line on what it is doing, and
## the dark on the way in and out (galaxy/deep/deep.gd).

const FONT := preload("res://assets/fonts/Rajdhani-SemiBold.ttf")

var d
var c: Control
var shown := 1.0                  # the bar, easing after the truth
var ghost := 1.0

func _init(deep):
	d = deep
	layer = 6
	c = Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_paint)
	add_child(c)

func _process(dt: float):
	if d.w != null and d.w.stage != "tunnel":
		shown = lerpf(shown, d.w.frac(), minf(1.0, dt * 9.0))
		ghost = maxf(shown, ghost - dt * 0.12)
	c.queue_redraw()

func _text(s: String, y: float, size: int, col: Color):
	var f: Font = FONT
	var wd := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2((c.size.x - wd) * 0.5, y)
	c.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.0, 0.01, 0.04, 0.75 * col.a))
	c.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _paint():
	if d.h != null:
		_fight()
	if d.fade > 0.0:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(0.008, 0.012, 0.03, smoothstep(0.0, 1.0, d.fade)))

func _fight():
	var w = d.w
	var vs := c.size
	if w.stage in ["fight", "dying"]:
		var wide := minf(620.0, vs.x * 0.5)
		var x := (vs.x - wide) * 0.5
		var y := 74.0
		_text(w.NAME, y - 10.0, 17, Color("#e8eefc"))
		c.draw_rect(Rect2(x - 3, y - 3, wide + 6, 15), Color(0.02, 0.03, 0.08, 0.72))
		c.draw_rect(Rect2(x, y, wide * ghost, 9), Color(1.0, 0.8, 0.88, 0.45))
		c.draw_rect(Rect2(x, y, wide * shown, 9), w.PINK.lerp(Color.WHITE, 0.25 if w.open_t > 0.0 else 0.0))
		c.draw_rect(Rect2(x, y, wide * shown, 3), Color(1, 1, 1, 0.25))
		for q in [w.PHASES[1], w.PHASES[2]]:
			c.draw_rect(Rect2(x + wide * q - 1, y - 3, 2, 15), Color(0.02, 0.03, 0.08))
		# its bands, lit or shot out
		var n: int = w.pools.size()
		for i in range(n):
			var at := Vector2(vs.x * 0.5 + (i - (n - 1) * 0.5) * 17.0, y + 22.0)
			var full: float = clampf(float(w.pools[i]) / maxf(1.0, w.top * w.BAND), 0.0, 1.0)
			c.draw_circle(at, 5.5, Color(0.02, 0.03, 0.08, 0.75))
			c.draw_circle(at, 1.4 + 2.8 * full, Color(w.PINK, 0.95) if full > 0.0 else Color(0.35, 0.28, 0.34))
		for i in range(d.TRIES):
			c.draw_circle(Vector2(x + wide + 20.0 + i * 15.0, y + 5.0), 4.5, Color("#a8dcff") if i < d.tries else Color(0.2, 0.26, 0.34, 0.8))
		if w.edge > 0.0:
			_text("YOUR SHOTS BITE", y + 48.0, 12, Color(0.66, 0.94, 1.0, minf(1.0, w.edge)))
	if d.hint_t > 0.0:
		_text(d.hint_q, vs.y - 176.0, 17, Color(0.86, 0.93, 1.0, minf(1.0, d.hint_t)))
	if d.name_t > 0.0:
		var k: float = minf(1.0, d.name_t) * minf(1.0, (6.0 - d.name_t) * 2.0)
		_text(d.name_s, vs.y * 0.33, 40, Color(0.95, 0.97, 1.0, k))
		if d.sub_s != "":
			_text(d.sub_s, vs.y * 0.33 + 32.0, 18, Color(1.0, 0.78, 0.86, k))
