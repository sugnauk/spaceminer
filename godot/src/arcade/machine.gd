extends Control
## An old machine up close: its cabinet round the edges of the screen, the
## game in the middle (GAMES in arcade.gd). Opened as a modal by the place you
## stand in. Until you press start it plays itself and shows who has the best
## scores here. Costs nothing, pays nothing.
##
## Keys: move left and right, fire with space or interact, menu to leave. On a
## phone the left side is the stick (put a thumb down and slide), the right
## side fires for as long as it is held.

signal closed

const Blocks := preload("res://src/arcade/blocks.gd")
const Look := preload("res://src/broadside/look.gd")
const Notch := preload("res://src/broadside/notch.gd")
const TINT := Color("#8fd8ff")
const HEAD := 46.0               # the lit sign over the screen
const EDGE := 12.0               # the frame round the glass
const PANEL := 142.0             # least width of a side: thumbs need room
const THROW := 34.0              # a thumb this far from where it went down is full speed
const BALL := ["..xxx..", ".xxxxx.", "xxxxxxx", "xxxxxxx", "xxxxxxx", ".xxxxx.", "..xxx.."]

var g
var arcade                       # arcade.gd
var id := "swarm"
var place := ""                  # whose list of best scores
var row: Dictionary              # its row in GAMES
var game                         # what is being played
var live := false                # you are playing, not the machine
var ended := 0.0                 # s since your game was over
var rank := 0                    # the place it got you on the list, from 1
var cab: Control
var glass: Control
var top: Control
var out: Button
var seen := Vector2.ZERO
var inset := Vector3.ZERO
var field := Rect2()             # the glass
var u := 3.0                     # a block of the game, in the screen's units
var thumbs := {}                 # finger -> [side, where it went down, where it is]
var stick := Vector2.ZERO
var fire := false
var t := 0.0

func _init(game_, id_: String, place_: String):
	g = game_
	arcade = g.arcade
	id = id_
	place = place_
	row = arcade.GAMES[id]
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Look.skin(g, TINT)
	add_to_group("pad_surface")
	add_to_group("full_panel")       # no Wristlink button on top of it (wristlink.gd FULL)
	cab = _layer(_draw_cab)
	glass = _layer(_draw_glass)
	top = _layer(_draw_top)
	out = Look.leave(g, close)
	add_child(out)
	_new(false)

func _layer(draw: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(draw)
	add_child(c)
	return c

func _ready():
	Notch.ask(true)
	_place()

func _exit_tree():
	Notch.ask(false)

func _new(yours: bool):
	game = row.script.new()
	game.start(randi())
	live = yours
	ended = 0.0
	rank = 0

func _place():
	seen = get_viewport_rect().size
	inset = Notch.inset(seen)
	var free := Vector2(seen.x - inset.x - inset.y - 2.0 * (PANEL + EDGE), seen.y - inset.z - HEAD - EDGE * 2.0)
	u = minf(free.x / game.SIZE.x, free.y / game.SIZE.y)
	var s: Vector2 = game.SIZE * u
	field = Rect2(Vector2(inset.x + (seen.x - inset.x - inset.y - s.x) * 0.5, HEAD + EDGE * 0.5 + (free.y - s.y) * 0.5), s)
	for c in [cab, top]:
		c.size = seen
		c.queue_redraw()
	glass.position = field.position
	glass.scale = Vector2(u, u)
	glass.size = game.SIZE
	glass.clip_contents = true
	Look.corner(out, seen, inset)

func _process(dt: float):
	if get_viewport_rect().size != seen:
		_place()
	dt = minf(dt, 0.05)
	t += dt
	var a: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var f: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_action_pressed("interact")
	for k in thumbs:
		var q: Array = thumbs[k]
		if q[0] == 0:
			a = ((q[2] - q[1]) / THROW).limit_length(1.0)
		else:
			f = true
	stick = a
	fire = f
	if live:
		game.step(dt, stick, fire)
		if game.over:
			if ended == 0.0:
				rank = arcade.played(id, place, game.score)
				if rank == 1:
					g.audio.play("ar_best", Vector2.ZERO, 0.0, 1.0)
			ended += dt
			if ended > 8.0:
				_new(false)
	else:
		var m: Array = game.demo()
		game.step(dt, m[0], m[1])
		if game.over:
			_new(false)
	for h in game.heard:
		if live:
			g.audio.play("ar_" + h, Vector2.ZERO, 0.0, 1.0)
	game.heard.clear()
	glass.queue_redraw()
	top.queue_redraw()

## Start, or once it is over once more.
func go() -> bool:
	if live and (not game.over or ended < 0.8):
		return false
	_new(true)
	g.audio.play("ar_coin", Vector2.ZERO, 0.0, 1.0)
	return true

func _input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e is InputEventScreenTouch:
		if not e.pressed:
			thumbs.erase(e.index)
		elif not out.get_global_rect().grow(6.0).has_point(e.position):
			get_viewport().set_input_as_handled()
			if not go():
				thumbs[e.index] = [0 if e.position.x < seen.x * 0.5 else 1, e.position, e.position]
	elif e is InputEventScreenDrag and thumbs.has(e.index):
		get_viewport().set_input_as_handled()
		var q: Array = thumbs[e.index]
		q[2] = e.position
		q[1] = q[2] + (q[1] - q[2]).limit_length(THROW)      # so turning back answers at once

func _gui_input(e: InputEvent):
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		accept_event()
		go()

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		get_viewport().set_input_as_handled()
		close()
	elif g.controls.hit(e, "interact") or (e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_SPACE, KEY_ENTER]):
		get_viewport().set_input_as_handled()
		go()

func close():
	if is_queued_for_deletion():
		return
	Blocks.clear()
	closed.emit()
	queue_free()

# ------------------------------------------------------------------ drawing

## The cabinet: painted sides with the machine's own creatures climbing them,
## the lit sign, the frame round the glass. Drawn once.
func _draw_cab():
	var body: Color = row.body
	var trim: Color = row.trim
	cab.draw_rect(Rect2(Vector2.ZERO, seen), body.darkened(0.55))
	var l := field.position.x - EDGE
	var r := field.end.x + EDGE
	for side in [[0.0, l], [r, seen.x]]:
		var w: float = side[1] - side[0]
		cab.draw_polygon(PackedVector2Array([Vector2(side[0], 0), Vector2(side[1], 0), Vector2(side[1], seen.y), Vector2(side[0], seen.y)]),
			PackedColorArray([body, body.lightened(0.05), body.darkened(0.45), body.darkened(0.5)]))
		var out_: float = side[0] if side[0] == 0.0 else side[1]
		var way := 1.0 if side[0] == 0.0 else -1.0
		for k in range(3):               # stripes that sweep up from the outer edge to the sign
			var x0 := out_ + way * (w * 0.10 + k * 17.0)
			var pts := PackedVector2Array([Vector2(x0, seen.y), Vector2(x0 + way * 10.0, seen.y), Vector2(x0 + way * (w * 0.42 + 10.0), 0), Vector2(x0 + way * w * 0.42, 0)])
			cab.draw_colored_polygon(pts, Color([trim, trim.lerp(row.other, 0.5), row.other][k], 0.42))
	for side in [[inset.x + 8.0, l - 6.0, 162.0], [r + 6.0, seen.x - inset.y - 8.0, 200.0]]:      # what the numbers stand on
		Look.pane(cab, Rect2(side[0], 58.0, side[1] - side[0], side[2] - 58.0))
	# the sign
	var s := Rect2(l, 0, r - l, HEAD)
	cab.draw_rect(s.grow_individual(4, 0, 4, 4), body.darkened(0.75))
	cab.draw_polygon(PackedVector2Array([s.position, Vector2(s.end.x, 0), s.end, Vector2(s.position.x, s.end.y)]), PackedColorArray([trim.darkened(0.55), trim.darkened(0.55), trim.darkened(0.2), trim.darkened(0.2)]))
	cab.draw_rect(Rect2(s.position.x, s.end.y - 2.0, s.size.x, 2.0), trim.lightened(0.4))
	var n := minf(5.2, (s.size.x - 150.0) / Blocks.width(game.NAME, 1.0))
	Blocks.text(cab, game.NAME, Vector2(s.get_center().x + 2.0, 12.0), n, body.darkened(0.7), 1)
	Blocks.text(cab, game.NAME, Vector2(s.get_center().x, 10.0), n, Color("#fff6dc"), 1)
	for x in [s.position.x + 38.0, s.end.x - 38.0]:
		Blocks.put(cab, row.badge, Vector2(x, 22.0), 3.6)
	# the frame, its corners screwed down
	var f := field.grow(EDGE)
	cab.draw_rect(Rect2(f.position.x, HEAD + 2.0, f.size.x, seen.y - HEAD), Color("#11131c"))
	cab.draw_rect(field.grow(5.0), Color("#262b3c"))
	cab.draw_rect(field.grow(3.0), Color("#05060b"))
	cab.draw_rect(field, row.dark)

func _draw_glass():
	game.draw(glass)

## What is over it: the tube's sheen, the numbers, the stick and the button.
func _draw_top():
	for i in range(int(field.size.y / 4.0)):
		top.draw_rect(Rect2(field.position.x, field.position.y + i * 4.0, field.size.x, 1.0), Color(0, 0, 0, 0.13))
	top.draw_polygon(PackedVector2Array([field.position, field.position + Vector2(field.size.x * 0.34, 0), field.position + Vector2(field.size.x * 0.12, field.size.y), field.position + Vector2(0, field.size.y)]),
		PackedColorArray([Color(1, 1, 1, 0.05), Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.015)]))
	var l := inset.x + 16.0
	var r := field.end.x + EDGE + 14.0
	var list: Array = arcade.board(id, place)
	_word("SCORE", Vector2(l, 78), 12, Look.col("head"), g.ui.ui_caps)
	_word(str(game.score if live else 0), Vector2(l, 107), 28, Color.WHITE)
	_word("%s %d" % [game.LAP, game.wave], Vector2(l, 128), 12, Look.col("head"), g.ui.ui_caps)
	for i in range(maxi(0, game.lives)):
		Blocks.put(top, game.GUN, Vector2(l + 13.0 + i * 32.0, 146), 2.4)
	_word("BEST HERE", Vector2(r, 78), 12, Look.col("head"), g.ui.ui_caps)
	var w: float = minf(seen.x - inset.y - 16.0 - r, 190.0)
	for i in range(list.size()):
		var c := Look.Style.GOLD if list[i].you else Look.col("ink")
		_word(str(list[i].name), Vector2(r, 101 + i * 18), 15, c)
		_word(str(list[i].score), Vector2(r, 101 + i * 18), 15, c, null, w)
	# the stick leans, the button goes in
	var a := Vector2(inset.x + (field.position.x - EDGE - inset.x) * 0.5, seen.y - inset.z - 92.0)
	var b := Vector2((field.end.x + EDGE + seen.x - inset.y) * 0.5, a.y)
	var lean: Vector2 = stick if live else Vector2.ZERO
	Blocks.put(top, BALL, a + Vector2(0, 6), 13.0, Color("#0d0f18"))
	Blocks.put(top, BALL, a, 12.0, Color("#3a4058"))
	top.draw_line(a, a + lean * Vector2(26, 18) + Vector2(0, -10), Color("#c9d2e4"), 11.0)
	Blocks.put(top, BALL, a + lean * Vector2(30, 20) + Vector2(0, -14), 7.0, row.trim)
	Blocks.put(top, BALL, b + Vector2(0, 6), 13.0, Color("#0d0f18"))
	Blocks.put(top, BALL, b, 12.0, Color("#3a4058"))
	Blocks.put(top, BALL, b + Vector2(0, 0.0 if live and fire else -7.0), 9.0, Color("#f2604f"))
	var mid := field.get_center()
	if live and game.over:
		_plate(mid, 176.0)
		Blocks.text(top, "GAME OVER", mid - Vector2(0, 62), 6.0, Color("#f2604f"), 1)
		Blocks.text(top, str(game.score), mid - Vector2(0, 18), 5.0, Color.WHITE, 1)
		Blocks.text(top, "THE BEST HERE!" if rank == 1 else ("%d. ON THE LIST" % rank if rank > 0 else "%d TO GET ON THE LIST" % list[-1].score), mid + Vector2(0, 22), 2.8, Color("#ffce5c"), 1)
		if ended > 0.8:
			_ask(mid + Vector2(0, 54), "PLAY AGAIN")
	elif not live:
		_plate(mid, 96.0)
		_ask(mid - Vector2(0, 24), "START")
		top.draw_string(Look.FACE, mid + Vector2(-field.size.x * 0.5, 27), game.HOW, HORIZONTAL_ALIGNMENT_CENTER, field.size.x, 15, Color("#dfe7f6"))

## Lettering on the glass panes at the sides. w: set to the right of so wide a column.
func _word(s: String, p: Vector2, px: int, c: Color, f: Font = null, w := 0.0):
	top.draw_string(f if f != null else Look.FACE, p, s, HORIZONTAL_ALIGNMENT_RIGHT if w > 0.0 else HORIZONTAL_ALIGNMENT_LEFT, w if w > 0.0 else -1.0, px, c)

func _plate(mid: Vector2, h: float):
	top.draw_rect(Rect2(field.position.x, mid.y - h * 0.5, field.size.x, h), Color(0.02, 0.025, 0.05, 0.82))

func _ask(p: Vector2, words: String):
	if fmod(t, 1.0) < 0.72:
		Blocks.text(top, ("TAP TO " if g.touch else "SPACE TO ") + words, p, 4.0, Color("#6fe3f2"), 1)
