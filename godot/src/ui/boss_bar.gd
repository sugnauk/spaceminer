extends CanvasLayer
## The boss you are fighting in space (flight/space_boss.gd): name, hull with
## where its phases change, and a dot for each part it still has.

const FONT := preload("res://assets/fonts/Rajdhani-SemiBold.ttf")
const COL := Color("#d8604e")
const DARK := Color(0.02, 0.03, 0.08, 0.75)
const DOT := {"weapons": Color("#ffd27a"), "engines": Color("#7fe6ff"), "shields": Color("#a9bcff")}

var g
var c: Control
var id := -1
var shown := 1.0
var ghost := 1.0
var up := 0.0                     # fading in and out
var last := {}

func _init(game):
	g = game
	layer = 4
	c = Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(_paint)
	add_child(c)

func _process(dt: float):
	var s: Dictionary = {} if g.scenes.busy() or g.scenes.in_mode() or g.deep.inside() or g.ui.menu else g.sboss.now()
	if not s.is_empty():
		var share := clampf(float(s.hp) / maxf(1.0, g.combat.hp_cap(s)), 0.0, 1.0)
		if int(s.id) != id:
			id = int(s.id)
			shown = share
			ghost = share
		shown = lerpf(shown, share, minf(1.0, dt * 9.0))
		ghost = maxf(shown, ghost - dt * 0.12)
		last = s
	up = move_toward(up, 0.0 if s.is_empty() else 1.0, dt * 3.0)
	if up > 0.0 or c.visible:
		c.visible = up > 0.0
		c.queue_redraw()

func _paint():
	if up <= 0.0 or last.is_empty():
		return
	var vs := c.size
	# between your objectives and the radar; on a phone between credits and buttons
	var wide := minf(320.0, vs.x * 0.42)
	var mid := vs.x * (0.37 if g.touch else 0.5)
	var x := mid - wide * 0.5
	var y := top()
	c.modulate.a = up
	var nm: String = g.sboss.name_of(last).to_upper()
	var tw := FONT.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var at := Vector2(mid - tw * 0.5, y - 8.0)
	c.draw_string_outline(FONT, at, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0.0, 0.01, 0.04, 0.8))
	c.draw_string(FONT, at, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#e8eefc"))
	c.draw_rect(Rect2(x - 3, y - 3, wide + 6, 14), DARK)
	c.draw_rect(Rect2(x, y, wide * ghost, 8), Color(1.0, 0.85, 0.8, 0.45))
	c.draw_rect(Rect2(x, y, wide * shown, 8), COL)
	c.draw_rect(Rect2(x, y, wide * shown, 2), Color(1, 1, 1, 0.25))
	for q in g.sboss.END.slice(0, 2):
		c.draw_rect(Rect2(x + wide * float(q) - 1, y - 3, 2, 14), Color(0.02, 0.03, 0.08))
	if not last.has("bf") or not g.fparts.has(last):
		return
	var d: Array = g.fparts.defs(last)
	var b: Array = g.fparts.bits(last)
	var want: String = g.sboss.wants(last)
	for i in range(d.size()):
		var p := Vector2(mid + (i - (d.size() - 1) * 0.5) * 17.0, y + 21.0)
		c.draw_circle(p, 6.0, DARK)
		if float(b[i]) > 0.0:
			var col: Color = DOT[str(d[i].k)]
			c.draw_circle(p, 3.0 + (1.2 if str(d[i].k) == want else 0.0), Color(col, 1.0 if str(d[i].k) == want else 0.5))

func top() -> float:
	return 34.0 if not g.ui.w_hud.front.visible else float(g.ui.top_bar.position.y) + 36.0
