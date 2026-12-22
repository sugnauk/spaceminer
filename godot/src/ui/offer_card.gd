extends Control
## The card an offer in the middle of a job is answered on (site_offer.gd):
## who is talking and what they say, how long you have, and the two answers
## side by side with what each pays and costs. Hold the key (or hold the
## answer, by mouse or touch) and it fills. It sits by the person talking
## when you can see them, else low in the middle, and dims while there is
## shooting. It never takes the keys you move and fight with.

const Style := preload("res://src/ui/ui_style.gd")
const PageKit := preload("res://src/ui/page_kit.gd")
const W := 640.0
const HEAD := 92.0
const PAD := 12.0
const LINE := 17.0
const FS := 13

var s                            # the scene (derelict.gd or a planet surface)
var g
var k := ""
var ask := ""
var who := {}
var opts: Array = []             # [{label, terms: [[good, [lines]]], key}]
var body_h := 0.0
var pic: TextureRect
var held := -1                   # the answer a finger or the mouse holds
var show_k := 0.0
var closing := false
var picked := -1
var f: Font
var fb: Font

func _init(scene):
	s = scene
	g = s.g
	k = str(s.offer.k)
	var m: Dictionary = s.SiteOffer.live(s)
	who = g.dilemmas.speaker(k, m)
	ask = g.dilemmas.ask(k, m)
	f = g.ui.ui_font if g.ui.get("ui_font") != null else ThemeDB.fallback_font
	fb = g.ui.ui_bold if g.ui.get("ui_bold") != null else f
	var cw := (W - PAD * 3.0) * 0.5 - 40.0
	for end in ["keep", "take"]:
		var rows: Array = []
		var n := 0
		for tr in g.dilemmas.terms(k, end):
			var ls : Array = lines_of(str(tr[1]), cw)
			rows.append([bool(tr[0]), ls])
			n += ls.size()
		if end == "take" and str(s.offer.need) != "":
			rows.append([false, lines_of(str(s.offer.need), cw)])
			n += (rows.back()[1] as Array).size()
		opts.append({"label": str(g.dilemmas.TABLE[k][end].label), "rows": rows, "act": "offer_" + end})
		body_h = maxf(body_h, 44.0 + n * LINE + 12.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(W, HEAD + body_h + PAD)
	pic = PageKit.face(str(who.name), str(who.role), str(who.side), 6)
	pic.position = Vector2(12, 10)
	pic.size = Vector2(72, 72)
	add_child(pic)
	modulate.a = 0.0

func lines_of(t: String, w: float) -> Array:
	var out: Array = []
	var line := ""
	for word in t.split(" "):
		var q := word if line == "" else line + " " + word
		if line != "" and f.get_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x > w:
			out.append(line)
			line = word
		else:
			line = q
	out.append(line)
	return out

func close():
	closing = true
	var m: Dictionary = s.SiteOffer.live(s)
	picked = {"keep": 0, "take": 1}.get(str(m.get("dil_end", "")), -1)

func opt_rect(i: int) -> Rect2:
	var w := (W - PAD * 3.0) * 0.5
	return Rect2(PAD + i * (w + PAD), HEAD, w, body_h)

func _process(dt: float):
	show_k = move_toward(show_k, 0.0 if closing else 1.0, dt * (3.0 if closing else 6.0))
	if closing and show_k <= 0.0:
		queue_free()
		return
	var vs := get_viewport_rect().size
	var sc := clampf(vs.y / 900.0, 0.75, 1.6)
	sc = minf(sc, (vs.x - 24.0) / W)
	scale = Vector2(sc, sc)
	var sz := size * sc
	# low in the middle, clear of the health and gun panels; over the speaker
	# there, it goes to the side with more room
	var at := Vector2((vs.x - sz.x) * 0.5, vs.y * 0.8 - sz.y)
	var sp: Vector2 = s.SiteOffer.speaker_p(s) if not closing else Vector2.INF
	if closing:
		at = position
	elif sp != Vector2.INF:
		var q: Vector2 = s.world.position + (sp - Vector2(0, (20.0 + s.ground_lift(sp)) * s.vox.view_tan)) * s.world.scale
		if Rect2(Vector2.ZERO, vs).grow(-20.0).has_point(q):
			var right := q.x < vs.x * 0.5
			at = Vector2(q.x + 70.0 if right else q.x - 70.0 - sz.x, q.y - sz.y * 0.5)
	at = at.clamp(Vector2(12, 12), (vs - sz - Vector2(12, 12)).max(Vector2(12, 12)))
	# (and never over you)
	var me: Vector2 = s.world.position + (s.player.p - Vector2(0, (18.0 + s.ground_lift(s.player.p)) * s.vox.view_tan)) * s.world.scale
	if not closing and Rect2(at, sz).grow(16.0).has_point(me):
		at.y = me.y + 56.0 if me.y + 56.0 + sz.y < vs.y - 12.0 else maxf(12.0, me.y - 90.0 - sz.y)
	position = at.round() if show_k < 0.2 else position.lerp(at, minf(1.0, dt * 5.0))
	var dim := 1.0 if closing or bool(s.offer.calm) else 0.45
	modulate.a = move_toward(modulate.a, show_k * dim, dt * 6.0)
	if held >= 0 and (closing or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		held = -1
	queue_redraw()

## Holding an answer itself, by touch (a touch comes as the left button
## too). With a mouse the left button is your gun, so there it is the keys.
func _input(e: InputEvent):
	if closing or not g.touch or not (e is InputEventMouseButton or e is InputEventScreenTouch):
		return
	held = -1
	if e.pressed:
		for i in range(2):
			if opt_rect(i).has_point(get_global_transform().affine_inverse() * e.position):
				held = i
				get_viewport().set_input_as_handled()

func _draw():
	var o: Dictionary = s.offer
	draw_rect(Rect2(Vector2.ZERO, size), Style.GLASS_BOT)
	draw_rect(Rect2(0, 0, W, HEAD - 8.0), Style.GLASS_TOP)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Style.NEON, 0.55), false, 1.0)
	draw_rect(Rect2(12, 10, 72, 72), Color(0, 0, 0, 0.35))
	draw_string(fb, Vector2(98, 26), str(who.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 340.0, 13, Style.CYAN)
	if who.has("from"):
		draw_string(f, Vector2(W - 212.0, 26), str(who.from), HORIZONTAL_ALIGNMENT_RIGHT, 200.0, 11, Style.DIM)
	draw_multiline_string(f, Vector2(98, 46), ask, HORIZONTAL_ALIGNMENT_LEFT, W - 112.0, 14, 3, Style.TEXT)
	# the clock
	var u := clampf(float(o.left) / s.SiteOffer.TIME, 0.0, 1.0)
	draw_rect(Rect2(0, HEAD - 8.0, W, 3), Color(1, 1, 1, 0.1))
	draw_rect(Rect2(0, HEAD - 8.0, W * u, 3), Style.WARN if u < 0.3 else Style.NEON)
	for i in range(2):
		var r := opt_rect(i)
		var op: Dictionary = opts[i]
		var off: bool = i == 1 and str(o.need) != ""
		var on: bool = not closing and int(o.side) == i and float(o.hold) > 0.0
		var col: Color = Style.DIM if off or (closing and picked != i) else Style.ACCENT
		draw_rect(r, Color(0.05, 0.12, 0.17, 0.9))
		var fill := 1.0 if closing and picked == i else (clampf(float(o.hold) / s.SiteOffer.HOLD, 0.0, 1.0) if on else 0.0)
		if fill > 0.0:
			draw_rect(Rect2(r.position, Vector2(r.size.x * fill, r.size.y)), Color(Style.CYAN, 0.28))
		draw_rect(r, Color(col, 0.9 if on or (closing and picked == i) else 0.4), false, 1.0)
		var key: String = "HOLD" if g.touch else str(g.controls.label(str(op.act)))
		var kw := maxf(24.0, fb.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 12.0)
		var kr := Rect2(r.position + Vector2(10, 10), Vector2(kw, 22))
		draw_rect(kr, Color(col, 0.16))
		draw_rect(kr, Color(col, 0.8), false, 1.0)
		draw_string(fb, kr.position + Vector2(0, 16), key, HORIZONTAL_ALIGNMENT_CENTER, kw, 13, col)
		draw_string(fb, r.position + Vector2(18.0 + kw, 27), str(op.label), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - kw - 26.0, 15, Color(col, 0.7) if off else Style.WHITE)
		var y := r.position.y + 54.0
		for row in op.rows:
			var c: Color = Style.GOOD if row[0] else Style.WARN
			# a plus or a minus, so it reads without the colour
			var x := r.position.x + 15.0
			draw_rect(Rect2(x - 4.0, y - 6.0, 9, 2), c)
			if row[0]:
				draw_rect(Rect2(x - 0.5, y - 9.5, 2, 9), c)
			for l in row[1]:
				draw_string(f, Vector2(r.position.x + 28.0, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, FS, Color(Style.TEXT, 0.55 if off else 0.95))
				y += LINE
