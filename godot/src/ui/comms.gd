extends CanvasLayer
## Voices over the radio: a card on the left under the job panel, clear of the
## fight, with who is talking, a signal trace that moves with the voice and the
## line typed out as they say it. Reached as g.comms; works in space and on foot, over the mode
## scenes (scenes.gd is layer 60). Lines queue and are said one at a time.
##   g.comms.say("Warmaster Teague", "RED ANVIL", "Boarders?", col, true)
## `foe`: the other side is on your channel, so the card is broken up by static.

const Style := preload("res://src/ui/ui_style.gd")
const CPS := 38.0              # letters a second
const HOLD := 2.4              # and how long a finished line stays
const W := 524.0               # the width of the job panel over it on foot
const H := 104.0
const LINES := 3
const MAX := 4                 # lines waiting

var g
var queue: Array = []
var cur: Dictionary = {}
var t := 0.0
var said: Array = []           # the last lines, for tests
var view: Control

func _init(game):
	g = game
	layer = 70
	view = Card.new(self)
	add_child(view)

func clear():
	queue.clear()
	cur = {}
	said.clear()
	view.visible = false

## Say a line. `now` cuts off whoever is talking.
func say(who: String, from: String, text: String, col: Color, foe := false, now := false):
	if text == "":
		return
	said.append(text)
	while said.size() > 40:
		said.pop_front()
	if g.smoke:
		return
	var l := {"who": who, "from": from, "text": text, "col": col, "foe": foe}
	if now:
		queue.clear()
		_start(l)
		return
	if queue.size() < MAX:
		queue.append(l)

func _start(l: Dictionary):
	cur = l
	t = 0.0
	view.visible = true
	g.audio.play("discover", Vector2.ZERO, -14.0)

func length(l: Dictionary) -> float:
	return str(l.text).length() / CPS + HOLD

func _process(dt: float):
	if cur.is_empty():
		if queue.is_empty():
			return
		_start(queue.pop_front())
	t += dt
	if t > length(cur):
		cur = {}
		view.visible = false
		return
	view.queue_redraw()

class Card extends Control:
	var hub
	func _init(h):
		hub = h
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw():
		var l: Dictionary = hub.cur
		if l.is_empty():
			return
		var f: Font = hub.g.ui.ui_caps if hub.g.ui != null and hub.g.ui.get("ui_caps") != null else ThemeDB.fallback_font
		var t: float = hub.t
		var out: float = hub.length(l) - t
		var k := clampf(minf(t / 0.18, out / 0.25), 0.0, 1.0)
		var vs := get_viewport_rect().size
		var sc := clampf(vs.y / 900.0, 0.8, 1.6)
		var foot: bool = hub.g.scenes != null and hub.g.scenes.mode != ""
		var w := minf(W, vs.x / sc - 24.0)
		draw_set_transform(Vector2(16.0 - (1.0 - k) * 24.0, vs.y * (0.24 if foot else 0.18)), 0.0, Vector2(sc, sc))
		var col: Color = l.col
		var talk: bool = t < str(l.text).length() / CPS
		draw_rect(Rect2(0, 0, w, H), Color(0.02, 0.035, 0.06, 0.9 * k))
		draw_rect(Rect2(0, 0, 4, H), Color(col, k))
		draw_rect(Rect2(0, 0, w, 2), Color(col, 0.55 * k))
		draw_rect(Rect2(0, H - 1, w, 1), Color(col, 0.3 * k))
		# the speaker: a helmeted bust on a scope, torn up by static when they
		# have broken into your channel
		var c := Vector2(48, H * 0.5)
		draw_rect(Rect2(14, 10, 68, H - 20), Color(col, 0.12 * k))
		var tear := 0.0
		if bool(l.foe) and fposmod(t * 3.1, 1.0) < 0.18:
			tear = sin(t * 90.0) * 5.0
		var ink := Color(col.lightened(0.35), 0.9 * k)
		draw_circle(c + Vector2(tear, -8), 13.0, ink)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-26 - tear, 34), c + Vector2(-17, 10), c + Vector2(17, 10), c + Vector2(26 - tear, 34)]), ink)
		draw_rect(Rect2(c + Vector2(-10 + tear, -12), Vector2(20, 6)), Color(0.02, 0.035, 0.06, k))
		draw_rect(Rect2(c + Vector2(-8 + tear, -11), Vector2(16, 3)), Color(col, k * (0.6 + 0.4 * sin(t * 7.0))))
		for y in range(10, int(H) - 10, 4):
			draw_line(Vector2(14, y), Vector2(82, y), Color(0, 0, 0, 0.28 * k), 1.0)
		# who, and from where
		draw_string(f, Vector2(96, 26), str(l.who).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w - 240.0, 17, Color(col.lightened(0.3), k))
		draw_string(f, Vector2(w - 140.0, 24), str(l.from).to_upper(), HORIZONTAL_ALIGNMENT_RIGHT, 128.0, 11, Color(Style.DIM, k))
		# the signal trace
		var pts := PackedVector2Array()
		for i in range(41):
			var u := i / 40.0
			var a := (sin(t * 23.0 + i * 1.7) * sin(t * 7.0 + i * 0.6)) * (7.0 if talk else 0.8) * sin(u * PI)
			pts.append(Vector2(w - 140.0 + u * 128.0, 38.0 + a))
		draw_polyline(pts, Color(col, 0.85 * k), 1.5)
		var n := mini(str(l.text).length(), int(t * CPS))
		draw_multiline_string(f, Vector2(96, 52), "\"" + str(l.text).left(n) + ("\"" if n >= str(l.text).length() else ""), HORIZONTAL_ALIGNMENT_LEFT, w - 112.0, 15, LINES, Color(Style.TEXT, k))
		draw_set_transform(Vector2.ZERO)
