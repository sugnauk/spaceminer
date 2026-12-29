extends Control
## You at a shooting gallery (gallery.gd), in the street itself: the camera only comes
## nearer. In a city a lent air rifle and forty seconds, at an outpost your own gun (no
## ammo spent) and twelve shots at cans. Free; the best scores of the place are kept
## (arcade.gd board()). Opened by spots.gd as the room's modal.
##
## Mouse: point and click. Stick or keys: move the ring, fire with the button or
## space. Touch: tap where to shoot, or drag to aim and tap with another finger.

signal closed

const Rules := preload("res://src/arcade/gallery.gd")
const Spot := preload("res://src/arcade/gallery_spot.gd")
const Walks := preload("res://src/arcade/darts_spot.gd")
const Blocks := preload("res://src/arcade/blocks.gd")
const Look := preload("res://src/broadside/look.gd")
const Notch := preload("res://src/broadside/notch.gd")
const TINT := Color("#f0c274")
const PALE := Color("#f7efe0")
const SEE := {"stall": [150.0, -23.0], "cans": [120.0, -6.0]}      # how much of the world you see, top to bottom, and round what
const BOX := {"stall": Rect2(-60, -14, 120, 112), "cans": Rect2(-66, -6, 132, 92)}      # where you can point
const KEYS := 62.0               # voxels a second with a stick or keys
const NEARLY := 0.35             # s before the end that your clicks stop starting a new game

var g
var room
var a: Dictionary
var id := ""
var game
var rng := RandomNumberGenerator.new()
var phase := "ask"               # ask, play, set (the cans go up again), over
var aim := Vector2(0, 40)
var out: Button
var go: Button
var load_b: Button
var hud: Control
var seen := Vector2.ZERO
var inset := Vector3.ZERO
var k := 1.0
var from := Vector2.ZERO
var t := 0.0
var ended := 0.0
var rank := 0
var recoil := 0.0
var trace := {}                  # the last shot: {p, t}
var pops: Array = []             # {q, text, col, t, big}
var marks: Array = []            # misses: {q, t}
var placed := 0                  # cans put up again so far
var drag := -1                   # the finger that aims
var last_s := 0

func _init(game_, room_, spot: Dictionary):
	g = game_
	room = room_
	a = spot
	id = str(a.kind)
	rng.randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Look.skin(g, TINT)
	add_to_group("pad_surface")
	add_to_group("full_panel")       # no Wristlink button on top of it
	hud = Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	add_child(hud)
	out = Look.leave(g, close)
	go = Look.action_bar(g, "Play", begin, TINT)
	load_b = Look.action_bar(g, "Reload", reload, TINT, "", false)
	for b in [go, load_b, out]:
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
	from = room.player.p
	a.play = self
	Spot.fresh(a)
	game = a.game
	room.player["path"] = []
	Walks.send(room.player, [a.p + Spot.LINE])
	room.gaze_see = SEE[id][0]

func _ready():
	Notch.ask(true)
	room.hud.visible = false
	_place()

func _exit_tree():
	Notch.ask(false)

func lean() -> float:
	return room.vox.view_tan

func begin():
	if not phase in ["ask", "over"] or phase == "over" and ended < NEARLY:
		return
	if id == "cans":
		game = Rules.Cans.new()
		if a.game.bare() or a.game.over:
			_put_up()
		else:
			game.set_up()
			phase = "play"
	else:
		game = Rules.Stall.new(rng.randi())
		phase = "play"
	a.game = game
	rank = 0
	pops = []
	marks = []
	last_s = 0
	g.audio.play("place", Vector2.ZERO)
	_buttons()

## Whoever looks after the fence walks along behind it and puts six more up.
func _put_up():
	phase = "set"
	placed = 0
	game.cans.clear()
	Walks.send(a.folk[0], [Spot.at(a, Vector3(-58, 10, 0)), Spot.at(a, Vector3(50, 10, 0))])
	_buttons()

func reload():
	if phase == "play" and id == "stall" and game.reload():
		g.audio.play("sg_load", Vector2.ZERO)

func _process(dt: float):
	if get_viewport_rect().size != seen:
		_place()
	advance(minf(dt, 0.05))
	hud.queue_redraw()

func advance(dt: float):
	t += dt
	recoil = maxf(0.0, recoil - dt * 6.0)
	if not trace.is_empty():
		trace.t += dt
	for q in pops + marks:
		q.t += dt
	pops = pops.filter(func(q): return q.t < 1.2)
	marks = marks.filter(func(q): return q.t < 3.0)
	var me: Dictionary = room.player
	if not Walks.walk(me, dt):
		var q: Vector2 = a.p + Vector2(aim.x, -20.0) * Spot.U
		me.face = lerp_angle(float(me.face), (q - (me.p as Vector2)).angle(), minf(1.0, dt * 14.0))
	var keep: Dictionary = a.folk[0]
	if not Walks.walk(keep, dt) and phase != "set":
		keep.face = lerp_angle(float(keep.face), PI * 0.35, minf(1.0, dt * 6.0))
	room.gaze = a.p + Vector2(0, float(SEE[id][1])) - Vector2(0, room.ground_lift(a.p) * lean())
	if phase == "set":
		while placed < Rules.Cans.ROW and keep.p.x >= a.p.x + (placed - (Rules.Cans.ROW - 1) * 0.5) * Rules.Cans.GAP * Spot.U and keep.p.y < a.p.y:
			game.add(placed)
			placed += 1
			g.audio.play("sg_can", Vector2.ZERO, -8.0)
		if placed >= Rules.Cans.ROW and not keep.moving:
			phase = "play"
			Walks.send(keep, [Spot.at(a, Vector3(74, 6, 0)), a.p + Vector2(62, -12)])
			_buttons()
	elif phase == "over":
		ended += dt
	if phase != "play" or me.moving:
		return
	if g.controls != null:
		var m: Vector2 = g.controls.move_vector()
		if m != Vector2.ZERO:
			point(aim + Vector2(m.x, -m.y) * KEYS * dt)
	if id == "stall":
		var was: float = game.load_t
		game.step(dt)
		if was > 0.0 and game.load_t <= 0.0:
			g.audio.play("sg_load", Vector2.ZERO)
		if ceili(game.left) != last_s and game.left <= Rules.Stall.RUSH and game.left > 0.0:
			g.audio.play("tick", Vector2.ZERO, -4.0)
		last_s = ceili(game.left)
	else:
		for i in range(game.step(dt)):
			g.audio.play("sg_can", Vector2.ZERO, -5.0)
		if game.bare():
			_put_up()
			return
	if game.over:
		phase = "over"
		ended = 0.0
		rank = g.arcade.played(id, _place_key(), game.score)
		g.audio.play("ar_best" if rank == 1 else "deliver", Vector2.ZERO)
		_buttons()

func _place_key() -> String:
	return str(room.games.place)

func point(p: Vector2):
	var b: Rect2 = BOX[id]
	aim = p.clamp(b.position, b.end)

func fire():
	if phase != "play" or room.player.moving or not game.can_fire():
		if phase == "play" and id == "stall" and game.load_t > 0.0 and game.gun.ready <= 0.0:
			g.audio.play("dry", Vector2.ZERO)
		return
	var s: Dictionary = game.shoot(aim, lean(), rng)
	trace = {"p": s.p, "t": 0.0}
	recoil = 1.0
	g.audio.play("sg_shot" if id == "stall" else _own_sound(), Vector2.ZERO)
	if s.kind == "":
		marks.append({"q": s.p, "t": 0.0})
		return
	g.audio.play("sg_can" if id == "cans" else "sg_tin", Vector2.ZERO)
	var big: bool = s.kind == "gold" or s.get("air", false)
	pops.append({"q": s.p, "text": ("+%d" if s.n >= 0 else "%d") % s.n, "col": Color("#ff8a6a") if s.n <= 0 else (TINT if big or id == "stall" and game.streak > Rules.Stall.EVERY else PALE), "t": 0.0, "big": big})
	if id == "stall" and game.load_t > 0.0:
		g.audio.play("clamp", Vector2.ZERO, -10.0)

# ---------------------------------------------------------- you and your gun

func _own() -> Dictionary:
	var l: Array = g.personal.st().guns
	if l.is_empty():
		return {"key": "pistol"}
	return l[clampi(int(g.personal.st().gun), 0, l.size() - 1)]

func _own_sound() -> String:
	var s := str(g.personal.WEAPONS.get(str(_own().get("key", "")), {}).get("sfx", "gun_light"))
	return s if g.audio.REAL.has(s) else "gun_light"

## What you look like meanwhile (surface.gd): the lent rifle in your hands, or your own gun.
func look() -> Dictionary:
	var lk: Dictionary = g.personal.look().duplicate()
	lk["guns"] = [{"key": "longbow"}] if id == "stall" else [_own()]
	lk["gun"] = 0
	return lk

func pose() -> String:
	return "" if room.player.moving else "aim"

func draw_things(v, z: float):
	if not trace.is_empty() and trace.t < 0.06:
		v.add_light(room.player.p + Vector2(0, -14), z + 24.0, 46.0, Color(1.0, 0.8, 0.5), 1.4)

# --------------------------------------------------------- camera and screen

func _place():
	seen = get_viewport_rect().size
	inset = Notch.inset(seen)
	k = clampf(minf(seen.y / 520.0, seen.x / 900.0), 0.8, 2.0)
	hud.size = seen
	Look.corner(out, seen, inset)
	_buttons()

func _buttons():
	go.visible = phase in ["ask", "over"]
	load_b.visible = phase == "play" and id == "stall"
	for b in [go, load_b]:
		b.add_theme_font_size_override("font_size", roundi(13.0 * k))
	go.text = "Play" if phase == "ask" else "Again"
	var r := _card()
	go.size = Vector2(150, 38) * k
	go.position = Vector2(r.get_center().x - go.size.x * 0.5, r.end.y - 48.0 * k)
	load_b.size = Vector2(96, 38) * k
	load_b.position = Vector2(seen.x - inset.y - 12.0 * k - load_b.size.x, seen.y - inset.z - 12.0 * k - load_b.size.y)

func _card() -> Rect2:
	var s := Vector2(400, 124) * k
	return Rect2(Vector2(inset.x + (seen.x - inset.x - inset.y - s.x) * 0.5, seen.y - inset.z - s.y - 12.0 * k), s)

func on_screen(q: Vector2) -> Vector2:
	return room.world.get_global_transform_with_canvas() * (a.p + Vector2(q.x, -q.y) * Spot.U - Vector2(0, room.ground_lift(a.p) * lean()))

func to_aim(p: Vector2) -> Vector2:
	var w: Vector2 = room.world.get_global_transform_with_canvas().affine_inverse() * p - (a.p as Vector2) + Vector2(0, room.ground_lift(a.p) * lean())
	return Vector2(w.x, -w.y) / Spot.U

# -------------------------------------------------------------------- hands

func _input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e is InputEventScreenTouch:
		if e.pressed and [out, go, load_b].any(func(b): return b.visible and b.get_global_rect().grow(6.0).has_point(e.position)):
			return
		get_viewport().set_input_as_handled()
		if e.pressed:
			if drag < 0:                   # a tap shoots there; stay down and you can move it
				drag = e.index
				point(to_aim(e.position))
			fire()
		elif e.index == drag:
			drag = -1
	elif e is InputEventScreenDrag and e.index == drag:
		point(aim + to_aim(e.position) - to_aim(e.position - e.relative))

func _gui_input(e: InputEvent):
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouse:
		point(to_aim(e.position))
	if e is InputEventMouseButton and e.pressed:
		accept_event()
		if e.button_index == MOUSE_BUTTON_LEFT:
			fire()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			reload()

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		get_viewport().set_input_as_handled()
		close()
	elif g.controls.hit(e, "reload"):
		get_viewport().set_input_as_handled()
		reload()
	elif g.controls.hit(e, "interact") or g.controls.hit(e, "fire") or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER]):
		get_viewport().set_input_as_handled()
		if phase in ["ask", "over"]:
			begin()
		else:
			fire()

func close():
	if is_queued_for_deletion():
		return
	a.play = null
	a.folk[0].path = []
	a.folk[0].moving = false
	a.folk[0].p = a.p + Spot.KEEP[id]
	Spot.fresh(a)
	room.player["path"] = []
	room.player.moving = false
	room.player.p = from
	room.gaze = null
	room.hud.visible = true
	Blocks.clear()
	closed.emit()
	queue_free()

# ------------------------------------------------------------------ drawing

func _words(p: Vector2, text: String, px: float, col := PALE, line := 0.0, align := 0):
	var fs := roundi(px * k)
	var w: float = Look.FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var q := p + Vector2(-w * 0.5 if align == 0 else (-w if align > 0 else 0.0), fs * 0.34)
	if line > 0.0:
		hud.draw_string_outline(Look.FACE, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, roundi(line * k), Color(0.03, 0.02, 0.04, 0.9 * col.a))
	hud.draw_string(Look.FACE, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_hud():
	if a.is_empty():
		return
	_board()
	if phase != "ask":
		_count()
	for q in marks:
		hud.draw_circle(on_screen(q.q), 2.2 * k, Color(0.05, 0.04, 0.05, 0.7 * (1.0 - q.t / 3.0)))
	if not trace.is_empty() and trace.t < 0.07:
		var hand: Vector2 = on_screen(Vector2(Spot.LINE.x / Spot.U + 4.0, -Spot.LINE.y / Spot.U + 34.0))
		hud.draw_line(hand, on_screen(trace.p), Color(1.0, 0.93, 0.7, 0.7 * (1.0 - trace.t / 0.07)), 1.6 * k, true)
	for q in pops:
		var f: float = q.t / 1.2
		_words(on_screen(q.q) - Vector2(0, (14.0 + 30.0 * (1.0 - pow(1.0 - f, 3.0))) * k), q.text, 28.0 if q.big else 21.0, Color(q.col, 1.0 - f * f), 5.0)
	if phase == "play" and not room.player.moving:
		_ring()
	if phase in ["ask", "over"]:
		_ask()

func _ring():
	var c := on_screen(aim)
	var r: float = on_screen(aim + Vector2(game.gun.wide() + 2.4, 0)).x - c.x
	var col := Color(1, 1, 1, 0.95) if game.can_fire() else Color(1, 1, 1, 0.45)
	for w in [[5.0, Color(0, 0, 0, 0.55)], [2.2, col]]:
		hud.draw_arc(c, r, 0, TAU, 40, w[1], w[0] * k, true)
		for i in range(4):
			var d := Vector2.from_angle(i * PI * 0.5)
			hud.draw_line(c + d * r, c + d * (r + 6.0 * k), w[1], w[0] * k, true)
	hud.draw_circle(c, 2.0 * k, col)
	if id == "stall" and game.load_t > 0.0:
		hud.draw_arc(c, r + 11.0 * k, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - game.load_t / Rules.Stall.LOAD), 40, TINT, 3.0 * k, true)

## Yours: score, time or shots left, what your streak is worth.
func _count():
	var x: float = inset.x + 12.0 * k
	var w := 142.0 * k
	Look.pane(hud, Rect2(x, 12.0 * k, w, 92.0 * k))
	var c := x + w * 0.5
	_words(Vector2(c, 40.0 * k), str(game.score), 36.0, TINT)
	if id == "stall":
		var rush: bool = game.left <= Rules.Stall.RUSH
		_words(Vector2(c, 72.0 * k), "%d s" % ceili(game.left) + ("  double" if rush and game.left > 0.0 else ""), 17.0, Color("#ff8a6a") if rush else PALE)
		if game.times() > 1:
			_words(Vector2(c, 92.0 * k), "x%d" % game.times(), 14.0, TINT)
		_rounds(Vector2(x, 112.0 * k), game.ammo if game.load_t <= 0.0 else 0, Rules.Stall.MAG)
	else:
		_words(Vector2(c, 72.0 * k), "%d shots left" % game.ammo if game.ammo != 1 else "Last shot", 16.0)
		_rounds(Vector2(x, 112.0 * k), game.ammo, Rules.Cans.SHOTS)

func _rounds(p: Vector2, n: int, of: int):
	var gap := 142.0 * k / of
	for i in range(of):
		var r := Rect2(p + Vector2(i * gap + gap * 0.2, 0), Vector2(gap * 0.6, 16.0 * k))
		hud.draw_rect(r.grow(1.5 * k), Color(0.03, 0.02, 0.04, 0.75))
		hud.draw_rect(r, Color("#e0b060") if i < n else Color(1, 1, 1, 0.1))

## The best of the place.
func _board():
	var l: Array = g.arcade.board(id, _place_key())
	var w := 150.0 * k
	var x: float = seen.x - inset.y - 12.0 * k - w
	var y: float = out.position.y + out.size.y + 10.0 * k
	Look.pane(hud, Rect2(x, y, w, (30.0 + l.size() * 19.0) * k))
	_words(Vector2(x + w * 0.5, y + 14.0 * k), "Best here", 14.0, Look.col("dim"))
	for i in range(l.size()):
		var col: Color = Look.Style.GOLD if l[i].you else PALE
		var ly := y + (35.0 + i * 19.0) * k
		_words(Vector2(x + 12.0 * k, ly), str(l[i].name).capitalize(), 15.0, col, 0.0, -1)
		_words(Vector2(x + w - 12.0 * k, ly), str(l[i].score), 15.0, col, 0.0, 1)

func _ask():
	var r := _card()
	Look.pane(hud, r)
	var c := r.get_center().x
	if phase == "over":
		_words(Vector2(c, r.position.y + 26.0 * k), "%d points" % game.score, 26.0, TINT)
		var worst: int = g.arcade.board(id, _place_key())[-1].score
		var line := "The best here!" if rank == 1 else ("Number %d on the list" % rank if rank > 0 else ("%d gets you on the list" % (worst + 1) if game.score < worst else "Your own best still stands"))
		if id == "stall" and game.shots > 0:
			line += ". You hit with %d%% of your shots" % roundi(100.0 * game.hits / game.shots)
		_words(Vector2(c, r.position.y + 56.0 * k), line, 14.0)
	elif id == "stall":
		_words(Vector2(c, r.position.y + 24.0 * k), g.arcade.title(id), 24.0, TINT)
		_words(Vector2(c, r.position.y + 54.0 * k), "Forty seconds. Hits in a row count more. Spare the white ships.", 14.0)
	else:
		_words(Vector2(c, r.position.y + 24.0 * k), g.arcade.title(id), 24.0, TINT)
		_words(Vector2(c, r.position.y + 54.0 * k), "Twelve shots. Hit a can again before it lands and it's worth more.", 14.0)
