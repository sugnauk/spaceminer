extends CanvasLayer
## Voices over the radio: a card on the left under the job panel, clear of the
## fight, with who is talking, a signal trace that moves with the voice and the
## line typed out as they say it. Reached as g.comms; works in space and on foot, over the mode
## scenes (scenes.gd is layer 60). Lines queue and are said one at a time.
##   g.comms.say("Halvard Teague", "RED ANVIL", "Boarders?", col, true)
## `foe`: the other side is on your channel, so the card is broken up by static.

const Cast := preload("res://src/onfoot/cast.gd")
const Portrait := preload("res://src/ui/portrait.gd")
const PageKit := preload("res://src/ui/page_kit.gd")
const Style := preload("res://src/ui/ui_style.gd")
const CPS := 38.0              # letters a second
const HOLD := 2.4              # and how long a finished line stays
const W := 524.0               # the width of the job panel over it on foot
const H := 104.0
const LINES := 3
const MAX := 6                 # lines waiting
const ItemView := preload("res://src/ui/item_view.gd")

var g
var queue: Array = []
var cur: Dictionary = {}
var t := 0.0
var said: Array = []           # the last lines, for tests
var view: Control
var face = null                # a speaker shown as a voxel model instead of the bust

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

## Whoever is talking stops: a window has opened where the words were.
func hush():
	queue.clear()
	cur = {}
	view.visible = false

## Say a line. `now` cuts off whoever is talking; `model` is a voxel model
## to show as the speaker (Glim, the tutorial's guide), `person` somebody to
## picture (ui/portrait.gd).
func say(who: String, from: String, text: String, col: Color, foe := false, now := false, model := "", person := {}):
	if text == "":
		return
	said.append(text)
	while said.size() > 40:
		said.pop_front()
	if g.smoke:
		return
	var l := {"who": who, "from": from, "text": text, "col": col, "foe": foe, "model": model, "person": person}
	if now:
		queue.clear()
		_start(l)
		return
	if queue.size() < MAX:
		queue.append(l)

## Somebody else's radio, overheard while your own ship is silent
## (careers/lights_out.gd). It never gets in the way of anyone talking to you.
func whisper(text: String):
	said.append(text)
	if g.smoke or not cur.is_empty() or not queue.is_empty():
		return
	_start({"who": "Open channel", "from": "FAINT", "text": text, "col": Color("#7f93a8"), "foe": false, "model": "", "person": {}, "faint": true})

func _start(l: Dictionary):
	cur = l
	t = 0.0
	view.visible = true
	if face != null:
		face.queue_free()
		face = null
	if str(l.model) != "":
		face = ItemView.new(g, str(l.model), {}, Vector2(150, 150), false)
		var crop := Control.new()
		crop.clip_contents = true
		crop.size = Vector2(68, H - 20)
		view.add_child(crop)
		face.position = (crop.size - Vector2(150, 150)) * 0.5
		crop.add_child(face)
		face = crop
	else:
		_crew_face(str(l.who))
	l.pic = Portrait.of(l.person) if not (l.person as Dictionary).is_empty() else picture(str(l.who))
	if l.get("faint", false):
		g.audio.play("dark_whisper", Vector2.ZERO)
	else:
		g.audio.play("discover", Vector2.ZERO, -14.0)

## One of your own crew, or a captain (galaxy/captains.gd): themselves, head and shoulders.
func _crew_face(who: String):
	var c: Array = g.crew.list().filter(func(x): return str(x.name) == who)
	if c.is_empty():
		var i: int = g.captains.by_name(who)
		if i < 0:
			return
		c = [g.captains.who(i).who]
	face = Control.new()
	face.clip_contents = true
	face.size = Vector2(68, H - 20)
	view.add_child(face)
	var stage = load("res://src/ui/stage3d.gd").new(g)
	var pic := Control.new()
	pic.size = Vector2(150, 230)
	pic.position = Vector2(-41, -14)
	face.add_child(pic)
	face.add_child(stage)
	stage.size = face.size
	stage.begin()
	load("res://src/ui/crew_ui.gd").Card.figure(stage, "face", pic, c[0], false, {"room": 1.0, "clip": true})
	stage.finish()

## Their picture: the stories' own people, then the face anyone in People has
## there. null (the helmeted bust) for the rest.
func picture(who: String) -> Texture2D:
	var pic := Cast.portrait(Cast.key_of(who))
	if pic == null:
		pic = Portrait.of(Portrait.person(who))
	if pic == null and g.get("people") != null:
		for k in g.people.keys():
			if g.people.name_of(k) == who:
				var d: Dictionary = g.people.def(k)
				return PageKit.face_pic(who, str(d.get("role", "")), str(d.get("side", "")), 10)
	return pic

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
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _bust(c: Vector2, tear: float, ink: Color, col: Color, k: float, t: float):
		draw_circle(c + Vector2(tear, -8), 13.0, ink)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-26 - tear, 34), c + Vector2(-17, 10), c + Vector2(17, 10), c + Vector2(26 - tear, 34)]), ink)
		draw_rect(Rect2(c + Vector2(-10 + tear, -12), Vector2(20, 6)), Color(0.02, 0.035, 0.06, k))
		draw_rect(Rect2(c + Vector2(-8 + tear, -11), Vector2(16, 3)), Color(col, k * (0.6 + 0.4 * sin(t * 7.0))))

	func _draw():
		var l: Dictionary = hub.cur
		if l.is_empty():
			return
		var f: Font = hub.g.ui.ui_caps if hub.g.ui != null and hub.g.ui.get("ui_caps") != null else ThemeDB.fallback_font
		var t: float = hub.t
		var out: float = hub.length(l) - t
		var faint: bool = l.get("faint", false)
		var k := clampf(minf(t / 0.18, out / 0.25), 0.0, 1.0) * (0.62 if faint else 1.0)
		var vs := get_viewport_rect().size
		var sc := clampf(vs.y / 900.0, 0.8, 1.6)
		var foot: bool = hub.g.scenes != null and hub.g.scenes.mode != ""
		var w := minf(W, vs.x / sc - 24.0)
		var at := Vector2(16.0 - (1.0 - k) * 24.0, vs.y * (0.24 if foot else 0.18))
		var tut = hub.g.get("guided")
		if tut != null and tut.card != null and tut.card.visible:
			at.y = maxf(at.y, tut.card.get_global_rect().end.y + 8.0)      # clear of the tutorial's card
		draw_set_transform(at, 0.0, Vector2(sc, sc))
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
		if (bool(l.foe) or faint) and fposmod(t * 3.1, 1.0) < 0.18:
			tear = sin(t * 90.0) * 5.0
		if hub.face != null:
			hub.face.position = at + Vector2(14, 10) * sc
			hub.face.scale = Vector2(sc, sc)
			hub.face.modulate.a = k
		var ink := Color(col.lightened(0.35), 0.9 * k)
		var pic: Texture2D = l.get("pic")
		if pic != null and hub.face == null:
			var ps := pic.get_size()              # the middle of their picture fills the scope
			var cut := ps.y * 68.0 / (H - 20.0)
			for i in range(6 if tear != 0.0 else 1):      # static slides it about in strips
				var n := 6.0 if tear != 0.0 else 1.0
				var off := tear * (1.0 if i % 2 == 0 else -0.6)
				draw_texture_rect_region(pic, Rect2(14 + off, 10 + (H - 20) * i / n, 68, (H - 20) / n), Rect2((ps.x - cut) * 0.5, ps.y * i / n, cut, ps.y / n), Color(Color.WHITE.lerp(col.lightened(0.4), 0.3 if bool(l.foe) else 0.0), k))
		elif hub.face == null:
			_bust(c, tear, ink, col, k, t)
		for y in range(10, int(H) - 10, 4):
			draw_line(Vector2(14, y), Vector2(82, y), Color(0, 0, 0, 0.28 * k), 1.0)
		# who, and from where
		draw_string(f, Vector2(96, 26), str(l.who).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, w - 244.0, 17, Color(col.lightened(0.3), k))
		draw_string(f, Vector2(w - 192.0, 24), str(l.from).to_upper(), HORIZONTAL_ALIGNMENT_RIGHT, 180.0, 11, Color(Style.DIM, k))
		# the signal trace
		var pts := PackedVector2Array()
		for i in range(41):
			var u := i / 40.0
			var a := (sin(t * 23.0 + i * 1.7) * sin(t * 7.0 + i * 0.6)) * (5.0 if talk else 0.8) * sin(u * PI)
			pts.append(Vector2(w - 140.0 + u * 128.0, 36.0 + a))
		draw_polyline(pts, Color(col, 0.85 * k), 1.5)
		var n := mini(str(l.text).length(), int(t * CPS))
		draw_multiline_string(f, Vector2(96, 58), "\"" + str(l.text).left(n) + ("\"" if n >= str(l.text).length() else ""), HORIZONTAL_ALIGNMENT_LEFT, w - 112.0, 15, LINES, Color(Style.TEXT, k))
		draw_set_transform(Vector2.ZERO)
