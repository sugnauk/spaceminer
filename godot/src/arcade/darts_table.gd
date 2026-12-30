extends Control
## A match of darts (darts.gd) on the board you walked up to, in the bar itself:
## the camera only comes nearer. For fun or for money, as at Broadside: both put in
## the same, the winner takes it. Opened by spots.gd as the room's modal.
##
## Your throw (darts.gd Hand): move the ring (mouse, stick, arrows, or a finger
## dragged anywhere), hold (button, A, space, the finger itself) until it is
## still, let go. Letting go at once throws nothing.

signal closed

const Darts := preload("res://src/arcade/darts.gd")
const Spot := preload("res://src/arcade/darts_spot.gd")
const Blocks := preload("res://src/arcade/blocks.gd")
const Look := preload("res://src/broadside/look.gd")
const Notch := preload("res://src/broadside/notch.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const Stakes := preload("res://src/broadside/table.gd")
const TINT := Color("#f0c274")
const PALE := Color("#f7efe0")
const REACH := 23.0              # how far from the bull you can point
const KEYS := 17.0               # voxels a second with a stick or keys, and while you hold
const FINE := 7.0
const WIDE := {"ask": 118.0, "you": 92.0, "them": 104.0, "over": 118.0}      # how much of the room you see, top to bottom
const NEARER := 0.88             # leaning in while you steady it
const LINES := {"hello": ["You're up. Two-oh-one, down to nothing.", "Closest thing we have to a sport here.", "Mind the wall. Everybody else has."],
	"good": ["Now that was a throw.", "Who taught you that?", "Hm. Lucky."], "poor": ["The board's the round thing.", "Happens to all of us.", "It's the gravity."],
	"bust": ["Too many. Back you go.", "So close. Too close."], "mine": ["That'll do.", "Still got it.", "Did you see that?"],
	"won": ["Good match. Again?", "House rules: loser smiles."], "lost": ["You got me. Again?", "Well thrown. I mean it."]}

var g
var arcade
var room
var a: Dictionary                # the board's row in spots.gd
var game := Darts.new()
var hand := Darts.Hand.new()
var rng := RandomNumberGenerator.new()
var phase := "ask"               # you, them, swap, over
var stake := 0
var out: Button
var bet: Button
var go: Button
var hud: Control
var seen := Vector2.ZERO
var inset := Vector3.ZERO
var k := 1.0
var from := Vector2.ZERO         # where you stood
var level := 1.0
var grab := -2                   # the finger that holds, -1 the mouse, -3 a key, -2 none
var arm_t := 0.0                 # your arm still out after a throw
var wait := 0.0
var drawn := 0.0                 # their arm back
var say := ""
var say_t := 0.0
var pops: Array = []             # {q: on the board, text, col, t, big}
var t := 0.0

func _init(game_, room_, spot: Dictionary):
	g = game_
	room = room_
	a = spot
	arcade = g.arcade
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
	bet = Look.action_bar(g, "", change, TINT, "", false)
	go = Look.action_bar(g, "Play", begin, TINT)
	for b in [bet, go, out]:
		b.focus_mode = Control.FOCUS_NONE
		add_child(b)
	arcade.darts_back()
	from = room.player.p
	level = FootZoom.level
	a.play = self
	a.stuck = []
	a.fly = {}
	room.player["path"] = []
	Spot.send(room.player, [a.p + Spot.SIDE[0]])
	a.folk[0].arms = ""
	Spot.send(a.folk[0], [a.p + Spot.SIDE[1]])
	_say("hello")

func _ready():
	Notch.ask(true)
	if room.get("panel") != null:
		room.panel.visible = false
	_place()

func _exit_tree():
	Notch.ask(false)

func _say(key: String):
	say = LINES[key][rng.randi() % LINES[key].size()]
	say_t = 3.6

# -------------------------------------------------------------- the match

## What you can both put in: as much as they would, and you have.
func stakes() -> Array:
	return Stakes.STAKES.filter(func(x): return x == 0 or x <= int(a.who.most) and x <= float(g.S.credits))

func change():
	var l := stakes()
	stake = l[(l.find(stake) + 1) % l.size()]
	g.audio.play("tick", Vector2.ZERO)
	_buttons()

func begin():
	if not phase in ["ask", "over"]:
		return
	if not stakes().has(stake):
		stake = 0
	arcade.darts_bet(stake)
	game.start(0 if game.winner < 0 else game.winner)
	a.stuck = []
	hand.rest(Vector2.ZERO)
	g.audio.play("place", Vector2.ZERO)
	_up()

## Whose turn it is walks to the line, the other out of the way.
func _up():
	phase = "swap"
	var you := game.turn == 0
	var up: Dictionary = room.player if you else a.folk[0]
	var off: Dictionary = a.folk[0] if you else room.player
	if (up.p as Vector2).distance_to(a.p + Spot.LINE) > 1.0:
		Spot.send(up, [a.p + Spot.LINE])
	if not a.stuck.is_empty():           # whoever threw them takes them out
		Spot.send(off, [a.p + Spot.PULL, a.p + Spot.SIDE[1 if you else 0]])
	else:
		Spot.send(off, [a.p + Spot.SIDE[1 if you else 0]])
	_buttons()

func _process(dt: float):
	if get_viewport_rect().size != seen:
		_place()
	dt = minf(dt, 0.05)
	advance(dt)
	_look(dt)
	hud.queue_redraw()

func advance(dt: float):
	t += dt
	say_t -= dt
	arm_t = maxf(0.0, arm_t - dt)
	for q in pops:
		q.t += dt
	pops = pops.filter(func(q): return q.t < 1.5)
	if not a.stuck.is_empty() and phase == "swap" and [room.player, a.folk[0]].any(func(d): return (d.p as Vector2).distance_to(a.p + Spot.PULL) < 3.0):
		a.stuck = []
	var busy := false
	for d in [room.player, a.folk[0]]:
		busy = Spot.walk(d, dt) or busy
		if not d.moving:
			d.face = ((a.p + Vector2(0, 6)) - (d.p as Vector2)).angle()
	if Spot.step(a, dt):
		_landed()
	match phase:
		"swap":
			if not busy:
				a.stuck = []
				phase = "you" if game.turn == 0 else "them"
				wait = 0.0
				_buttons()
		"you":
			_yours(dt)
		"them":
			_theirs(dt)

func yours() -> bool:
	return phase == "you" and a.fly.is_empty() and arm_t <= 0.0 and not game.done()

func _yours(dt: float):
	if game.done():
		_after(dt)
		return
	if yours():
		if grab in [-2, -3]:
			var m: Vector2 = g.controls.move_vector()
			hand.aim = (hand.aim + Vector2(m.x, -m.y) * (KEYS if hand.held < 0.0 else FINE) * dt).limit_length(REACH)
		if grab == -3 and not (Input.is_key_pressed(KEY_SPACE) or Input.is_action_pressed("interact")):
			_release()
	hand.step(dt)

func _theirs(dt: float):
	if game.done():
		_after(dt)
		return
	if not a.fly.is_empty():
		return
	wait += dt
	var d: Dictionary = a.folk[0]
	if wait < 0.5:
		d.arms = "" if wait > 0.15 else d.arms
	elif wait < 1.3:
		d.arms = "swing0"
	else:
		d.arms = "swing1"
		wait = 0.0
		Spot.throw_(a, game.theirs(float(a.who.skill), rng), 1, d.p)
		g.audio.play("dt_fly", Vector2.ZERO)

## The turn is over: let it be seen, then swap.
func _after(dt: float):
	wait += dt
	if wait < 1.3:
		return
	wait = 0.0
	a.folk[0].arms = ""
	if game.winner >= 0:
		phase = "over"
		var pay: int = arcade.darts_done(game.winner == 0)
		if pay > 0:
			g.audio.play("deliver", Vector2.ZERO)
		_say("lost" if game.winner == 0 else "won")
		_buttons()
		return
	game.next()
	_up()

func _hold(by: int):
	if yours() and grab == -2:
		grab = by
		hand.held = 0.0

func _release():
	if grab == -2:
		return
	grab = -2
	if not yours() or hand.held < Darts.Hand.TAP:
		hand.held = -1.0
		return
	var p: Vector2 = hand.let_go(rng)
	hand.held = -1.0
	arm_t = 0.45
	wait = 0.0
	Spot.throw_(a, p, 0, room.player.p)
	g.audio.play("dt_fly", Vector2.ZERO)

func _landed():
	var who: int = game.turn
	var s: Dictionary = game.land(a.stuck.back().p)
	wait = 0.0
	var on: bool = (s.p as Vector2).length() < Darts.OUT
	g.audio.play("dt_hit" if on else "dt_off", Vector2.ZERO, 0.0 if s.by < 2 else 2.0)
	if (s.p as Vector2).length() > REACH + 3.0:      # past the cabinet: it doesn't stay up
		a.stuck.pop_back()
	pops.append({"q": s.p, "text": str(s.n) if s.n > 0 else "Miss", "col": TINT if s.by > 1 else PALE, "t": 0.0, "big": s.by > 1})
	var sum := 0
	for d in game.thrown:
		sum += int(d.n)
	if game.bust:
		_say("bust" if who == 0 else "poor")
		g.audio.play("dry", Vector2.ZERO)
	elif who == 0 and s.by > 1:
		_say("good")
	elif who == 1 and s.by > 1:
		_say("mine")
	elif who == 0 and not on:
		_say("poor")
	if who == 0 and sum == 180:
		g.audio.play("achievement", Vector2.ZERO)

## How the room draws you (exchange.gd).
func pose() -> String:
	if room.player.moving or phase != "you":
		return ""
	return "act:swing1:idle" if arm_t > 0.0 else ("act:swing0:idle" if hand.held >= 0.0 else "")

func draw_things(v, z: float):
	if phase == "you" and hand.held >= 0.0 and not room.player.moving:
		Spot.held(v, room.player.p, z, 0)

# --------------------------------------------------------- camera and screen

func _look(_dt: float):
	var low: float = room.floor_z(a.p)
	var see: float = WIDE.get(phase, 104.0)
	if phase == "you" and hand.held >= 0.0:
		see *= lerpf(1.0, NEARER, smoothstep(0.0, Darts.Hand.DRAW, hand.held))
	room.gaze = a.p + Vector2(0, -56.0 + see * 0.5) - Vector2(0, low * room.vox.view_tan)
	FootZoom.level = seen.y / see / room.ZOOM / cos(atan(room.vox.view_tan))

func _place():
	seen = get_viewport_rect().size
	inset = Notch.inset(seen)
	k = clampf(minf(seen.y / 520.0, seen.x / 900.0), 0.8, 2.0)
	hud.size = seen
	Look.corner(out, seen, inset)
	_buttons()

func _buttons():
	var ask: bool = phase in ["ask", "over"]
	bet.visible = ask
	go.visible = ask
	if not ask:
		return
	if not stakes().has(stake):
		stake = 0
	bet.text = "For fun" if stake == 0 else "For ₢%s each" % g.fmt(stake)
	bet.disabled = stakes().size() < 2
	go.text = "Play" if phase == "ask" else "Play again"
	var r := _card()
	for i in range(2):
		var b: Button = [bet, go][i]
		b.add_theme_font_size_override("font_size", roundi(13.0 * k))
		b.size = Vector2((r.size.x - 36.0 * k) * 0.5, 40.0 * k)
		b.position = Vector2(r.position.x + 12.0 * k + i * (b.size.x + 12.0 * k), r.end.y - 52.0 * k)

func _card() -> Rect2:
	var s := Vector2(400, 164) * k
	return Rect2(Vector2(inset.x + (seen.x - inset.x - inset.y - s.x) * 0.5, seen.y - inset.z - s.y - 12.0 * k), s)

## A place on the board on the screen, and the other way round.
func on_screen(q: Vector2) -> Vector2:
	var b := Spot.on_board(a, q)
	return room.world.get_global_transform_with_canvas() * (b[0] - Vector2(0, (room.floor_z(a.p) + float(b[1])) * room.vox.view_tan))

func on_board(p: Vector2) -> Vector2:
	return Spot.seen_at(a, room.world.get_global_transform_with_canvas().affine_inverse() * p, room.floor_z(a.p), room.vox.view_tan)

# -------------------------------------------------------------------- hands

func _input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e is InputEventScreenTouch:
		if e.pressed and [out, bet, go].any(func(b): return b.visible and b.get_global_rect().grow(6.0).has_point(e.position)):
			return
		get_viewport().set_input_as_handled()
		if e.pressed:
			_hold(e.index)
		elif e.index == grab:
			_release()
	elif e is InputEventScreenDrag:
		if e.index == grab:                # the ring goes as your finger does, wherever that is
			hand.aim = (hand.aim + on_board(e.position) - on_board(e.position - e.relative)).limit_length(REACH)

func _gui_input(e: InputEvent):
	if e.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if e.pressed:
			hand.aim = on_board(e.position).limit_length(REACH)
			_hold(-1)
		elif grab == -1:
			_release()
	elif e is InputEventMouseMotion and yours():
		hand.aim = on_board(e.position).limit_length(REACH)

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		get_viewport().set_input_as_handled()
		close()
	elif g.controls.hit(e, "interact") or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER]):
		get_viewport().set_input_as_handled()
		if phase in ["ask", "over"]:
			begin()
		elif not (e is InputEventKey and e.keycode == KEY_ENTER):
			_hold(-3)
	elif phase in ["ask", "over"] and (g.controls.hit(e, "move_left") or g.controls.hit(e, "move_right")):
		get_viewport().set_input_as_handled()
		change()

## Get up. In the middle of a match that is giving it up, unless nobody has thrown yet.
func close():
	if is_queued_for_deletion():
		return
	if not phase in ["ask", "over"]:
		if game.darts == [0, 0]:
			arcade.darts_back()
		else:
			arcade.darts_done(false)
	a.play = null
	room.player["path"] = []
	room.player.moving = false
	room.player.p = from
	room.gaze = null
	FootZoom.level = level
	if room.get("panel") != null:
		room.panel.visible = true
	Blocks.clear()
	closed.emit()
	queue_free()

# ------------------------------------------------------------------ drawing

func _words(p: Vector2, text: String, px: float, col := PALE, line := 0.0):
	var fs := roundi(px * k)
	var w: float = Look.FACE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var q := p + Vector2(-w * 0.5, fs * 0.34)
	if line > 0.0:
		hud.draw_string_outline(Look.FACE, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, roundi(line * k), Color(0.03, 0.02, 0.04, 0.9 * col.a))
	hud.draw_string(Look.FACE, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_hud():
	if a.is_empty():
		return
	for i in range(2):
		_score(i)
	var target: Array = Darts.aim_for(game.left[0]) if phase == "you" and not game.done() else []
	if phase in ["you", "them", "swap"]:
		for i in range(20):
			var hot: bool = not target.is_empty() and target[0] == Darts.NUMS[i]
			_words(on_screen(Vector2(sin(i * TAU / 20.0), cos(i * TAU / 20.0)) * 18.2), str(Darts.NUMS[i]), 17.0 if hot else 14.0, TINT if hot else Color("#f4ecd8"), 4.0)
	if not target.is_empty():
		_bed(target)
	if yours():
		_ring()
	for q in pops:
		var f: float = q.t / 1.5
		_words(on_screen(q.q) - Vector2(0, (16.0 + 34.0 * (1.0 - pow(1.0 - f, 3.0))) * k), q.text, 34.0 if q.big else 24.0, Color(q.col, 1.0 - f * f), 5.0)
	if phase in ["ask", "over"]:
		_ask()
	else:
		var line := ""
		if game.bust:
			line = "Too many: back to %d. %s" % [game.before, Darts.LINE]
		elif yours():
			line = ("Drag to move the ring, lift when it is still" if g.touch else "Move the ring, hold until it is still, let go") if game.darts[0] < 6 else "Go for " + Darts.called(target)
		if line != "":
			var w: float = Look.FACE.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(15.0 * k)).x + 30.0 * k
			var c := Vector2(inset.x + (seen.x - inset.x - inset.y) * 0.5, seen.y - inset.z - 22.0 * k)
			Look.pane(hud, Rect2(c - Vector2(w * 0.5, 14.0 * k), Vector2(w, 28.0 * k)))
			_words(c, line, 15.0)

func _score(i: int):
	var w := 124.0 * k
	var x: float = inset.x + 12.0 * k if i == 0 else seen.x - inset.y - 12.0 * k - w
	var y: float = 12.0 * k if i == 0 else out.position.y + out.size.y + 10.0 * k
	var on: bool = game.turn == i and phase in ["you", "them", "swap"]
	Look.pane(hud, Rect2(x, y, w, 74.0 * k))
	if on:
		hud.draw_rect(Rect2(x, y, w, 3.0 * k), Look.col("go"))
	var c := x + w * 0.5
	_words(Vector2(c, y + 17.0 * k), "You" if i == 0 else str(a.who.name), 16.0, Color.WHITE if on else Look.col("dim"))
	_words(Vector2(c, y + 48.0 * k), str(game.left[i]), 38.0, TINT if on else Color("#cfc7ba"))
	if on:                               # this turn's three
		for j in range(3):
			var r := Rect2(x + (j * 42.0 + 1.0) * k, y + 80.0 * k, 38.0 * k, 24.0 * k)
			Look.pane(hud, r, "normal")
			if j < game.thrown.size():
				_words(r.get_center(), str(game.thrown[j].n), 15.0, TINT if game.thrown[j].by > 1 else PALE)
			else:
				hud.draw_rect(Rect2(r.get_center() - Vector2(7, 1.5) * k, Vector2(14, 3) * k), Color("#5b9fe0") if i == 0 else Color("#c4453a"))
	if i == 1 and say_t > 0.0:
		hud.draw_multiline_string_outline(Look.FACE, Vector2(x, y + 126.0 * k), "\"%s\"" % say, HORIZONTAL_ALIGNMENT_CENTER, w, roundi(14.0 * k), 4, roundi(4.0 * k), Color(0.03, 0.02, 0.04, 0.9 * clampf(say_t * 2.0, 0.0, 1.0)))
		hud.draw_multiline_string(Look.FACE, Vector2(x, y + 126.0 * k), "\"%s\"" % say, HORIZONTAL_ALIGNMENT_CENTER, w, roundi(14.0 * k), 4, Color(PALE, clampf(say_t * 2.0, 0.0, 1.0)))

## A line round the bed that would do you most good.
func _bed(b: Array):
	var l := PackedVector2Array()
	if b[0] >= 25:
		for i in range(25):
			l.append(on_screen(Vector2.from_angle(i * TAU / 24.0) * (Darts.BULL if b[0] == 50 else Darts.RING)))
	else:
		var mid := Darts.NUMS.find(b[0]) * TAU / 20.0
		var r: Array = [[Darts.T1, Darts.D0], [Darts.D0, Darts.D1], [Darts.T0, Darts.T1]][b[1] - 1]
		for q in [[r[0], -1], [r[1], -1], [r[1], 0], [r[1], 1], [r[0], 1], [r[0], 0], [r[0], -1]]:
			var w: float = mid + q[1] * TAU / 40.0
			l.append(on_screen(Vector2(sin(w), cos(w)) * q[0]))
	hud.draw_polyline(l, Color(TINT, 0.55 + 0.25 * sin(t * 4.0)), 2.0 * k, true)

func _ring():
	var c := on_screen(hand.at())
	var rx: float = on_screen(hand.at() + Vector2(hand.wide(), 0)).x - c.x
	var ry: float = c.y - on_screen(hand.at() + Vector2(0, hand.wide())).y
	var col := Color(1, 1, 1, 0.75)
	if hand.steady():
		col = Color("#7dffb0")
	elif hand.tired() > 0.0:
		col = Color("#7dffb0").lerp(Color("#ff7a55"), minf(1.0, hand.tired() * 2.0))
	elif hand.held >= 0.0:
		col = Color("#ffe08a")
	hud.draw_set_transform(c, 0.0, Vector2(1.0, ry / maxf(1.0, rx)))
	hud.draw_arc(Vector2.ZERO, rx, 0, TAU, 48, Color(0, 0, 0, 0.6), 5.5 * k, true)
	hud.draw_arc(Vector2.ZERO, rx, 0, TAU, 48, col, 2.6 * k, true)
	hud.draw_set_transform(Vector2.ZERO)
	hud.draw_circle(c, 3.4 * k, Color(0, 0, 0, 0.6))
	hud.draw_circle(c, 2.2 * k, col)

func _ask():
	var r := _card()
	Look.pane(hud, r)
	var c := r.get_center().x
	var n: Array = arcade.st().get("darts", [0, 0])
	if phase == "over":
		var won := game.winner == 0
		_words(Vector2(c, r.position.y + 26.0 * k), "You win" + (" ₢%s" % g.fmt(stake) if stake > 0 else "") if won else "%s wins" % a.who.name + (" ₢%s" % g.fmt(stake) if stake > 0 else ""), 26.0, TINT if won else Color("#cfc7ba"))
		_words(Vector2(c, r.position.y + 58.0 * k), "%d darts. Won %d, lost %d in all" % [game.darts[0], n[0], n[1]], 15.0)
	else:
		_words(Vector2(c, r.position.y + 24.0 * k), "Darts with %s" % a.who.name, 24.0, TINT)
		_words(Vector2(c, r.position.y + 54.0 * k), "201 each, three darts a turn. First to exactly nothing wins.", 14.0)
	_words(Vector2(c, r.position.y + 82.0 * k), "You have ₢%s. %s plays for up to ₢%s" % [g.fmt(g.S.credits), a.who.name, g.fmt(a.who.most)], 13.0, Look.col("dim"))
