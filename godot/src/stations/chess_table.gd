extends RefCounted
## Space chess (`g.chess`): a table you buy as decor (decor.gd "chess") and
## play at against the computer, in your base or aboard your ship. The rules
## and the computer are puzzles/chess.gd; this is the save, which tables there
## are, and the board on the screen (Board).
##
## Playable: the decor piece wherever you put it, the game table in the base's
## common room (home_base.gd) and the boards some ships carry (ABOARD).
## There is one game, and it waits for you: get up and it is at the next table.
##
## State: S.chess (store): {moves: [ints], level, side (1 ivory, -1 orange),
## on: a game is under way, tally: {level: [won, lost, drawn]}}.

const Chess := preload("res://src/puzzles/chess.gd")
const Decor := preload("res://src/stations/decor.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Stage3D := preload("res://src/ui/stage3d.gd")

const KEY := "chess"
const PIECES := ["chess", "chess_s"]     # decor.gd: with its seats, and small
const PROMPT := "Play space chess"
const TABLE := "vx_bh_game"      # the base's own game table
const ABOARD := {"flint": "chess", "monarch": "table"}     # hull -> the piece of its deck with a board on it
const REACH := 20.0              # from the table's edge
const MEN := ["", "pawn", "knight", "bishop", "rook", "queen", "king"]

var g
var store_key := "chess"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"moves": [], "level": "normal", "side": 1, "on": false, "tally": {}}

func st() -> Dictionary:
	return g.stores.section(self)

## The table you placed that you stand at, as a thing to use, or null.
func near(ui, p: Vector2):
	if ui == null or ui.active or not ui.here():
		return null
	for e in g.decor.st().placed:
		if not str(e.key) in PIECES or not ui.mine(e):
			continue
		var r := Decor.solid(e, ui.tiles_of(e))
		if r.grow(REACH).has_point(p):
			return {"kind": KEY, "p": r.get_center(), "label": PROMPT}
	return null

## The saved game set up again; a fresh one if it can't be read.
func load_game():
	var c = Chess.new()
	c.rng.randomize()
	for m in st().moves:
		if not c.play(int(m)):
			st().moves = []
			st().on = false
			c.reset()
			break
	return c

func tally(level: String) -> Array:
	var l: Array = st().tally.get(level, [0, 0, 0])
	return [int(l[0]), int(l[1]), int(l[2])]

## Count a finished game: 1 won, -1 lost, 0 drawn.
func count(how: int):
	var l := tally(str(st().level))
	l[{1: 0, -1: 1, 0: 2}[how]] += 1
	st().tally[str(st().level)] = l
	st().on = false

## The board on the screen: tap a man, then where it goes. A pad or the
## arrow keys walk the squares, which are plain buttons.
class Board extends Control:
	signal closed

	const TINT := Color("#3fbfa8")
	const DARK := Color("#14283f")
	const LIGHT := Color("#2f6f7c")
	const PITCH := 0.95              # how far you look down on the men
	const MAN_W := 0.92              # a man's box, in squares
	const MAN_H := 1.9
	const HEAD := 0.72               # room above the far row for its men, squares
	const SIDE_W := 290.0
	const SLIDE := 0.22              # s a man takes to its square
	const PAUSE := 0.45              # s the computer takes at least
	const NAMES := {1: "ivory", -1: "orange"}

	var g
	var room
	var table                        # chess_table.gd
	var c                            # the game (puzzles/chess.gd)
	var veil: ColorRect
	var plate: PanelContainer
	var under: Control               # the squares
	var stage                        # the men (stage3d.gd)
	var side: PanelContainer
	var box: VBoxContainer
	var says: Label                  # whose move it is, or how it ended
	var more: Label
	var cells: Array = []            # a button a square, by screen place
	var men: Array = []              # a holder a square, by board place
	var sq := 50.0
	var pick := -1                   # the square of the man you picked up
	var can: Array = []              # your moves
	var turning: Array = []          # the pawn moves waiting for you to choose a man
	var setting := false             # choosing level and side
	var level := "normal"
	var you := 1
	var slide := -1                  # the square a man is on its way to
	var slide_from := -1
	var slide_t := 0.0
	var wait := 0.0
	var thought := false             # the computer has begun on this move; till it is done the board in `c` is its own
	var fits := Vector2.ZERO         # the screen size it was laid out for
	var ended := ""

	func _init(game, r):
		g = game
		room = r
		table = g.chess
		level = str(table.st().level)
		you = int(table.st().side)
		setting = not bool(table.st().on)
		if setting:
			table.st().moves = []
		c = table.load_game()
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		theme = Kiosk.skin(g, TINT)
		add_to_group("pad_surface")
		add_to_group("full_panel")       # no Wristlink button on top of it (wristlink.gd FULL)
		veil = ColorRect.new()
		veil.color = Color(0.01, 0.02, 0.04, 0.86)
		veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(veil)
		plate = PanelContainer.new()
		plate.add_theme_stylebox_override("panel", Kiosk.frame(TINT, 8.0))
		add_child(plate)
		under = Control.new()
		under.mouse_filter = Control.MOUSE_FILTER_IGNORE
		under.draw.connect(_draw_squares)
		add_child(under)
		stage = Stage3D.new(g)
		stage.calm = true
		add_child(stage)
		for i in range(64):
			var h := Control.new()
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stage.add_child(h)
			men.append(h)
			var b := Button.new()
			for s in ["normal", "hover", "pressed", "disabled"]:
				b.add_theme_stylebox_override(s, StyleBoxEmpty.new())
			var f := StyleBoxFlat.new()
			f.bg_color = Color(0, 0, 0, 0)
			f.border_color = Style.WHITE
			f.set_border_width_all(2)
			b.add_theme_stylebox_override("focus", f)
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.pressed.connect(func(): tap(board_at(i)))
			under.add_child(b)
			cells.append(b)
		side = PanelContainer.new()
		side.add_theme_stylebox_override("panel", Kiosk.frame(TINT))
		add_child(side)
		box = VBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		side.add_child(box)
		refresh()

	func _ready():
		layout()

	# ------------------------------------------------------------ places

	## The board square shown at place i (0 top left), and back: you sit at
	## the near side.
	func board_at(i: int) -> int:
		var r := i / 8
		var f := i % 8
		return (7 - r) * 16 + f if you > 0 else r * 16 + 7 - f

	func place_of(s: int) -> Vector2:
		var r := s >> 4
		var f := s & 7
		return Vector2(f, 7 - r) if you > 0 else Vector2(7 - f, r)

	func layout():
		var vs := get_viewport_rect().size
		fits = vs
		veil.size = vs
		sq = floorf(minf((vs.y - 28.0) / (8.0 + HEAD), (vs.x - SIDE_W - 60.0) / 8.0))
		var b := Vector2(sq * 8.0, sq * (8.0 + HEAD))
		var at := ((vs - Vector2(b.x + SIDE_W + 30.0, b.y)) * 0.5).round()
		plate.position = at - Vector2(8, 8)
		plate.size = b + Vector2(16, 16)
		stage.position = at
		stage.size = b
		under.position = at + Vector2(0, sq * HEAD).round()
		under.size = Vector2.ONE * sq * 8.0
		for i in range(64):
			cells[i].position = Vector2(i % 8, i / 8) * sq
			cells[i].size = Vector2.ONE * sq
			men[i].size = Vector2(MAN_W, MAN_H) * sq
		side.position = Vector2(at.x + b.x + 22.0, plate.position.y)
		side.size = Vector2(SIDE_W, plate.size.y)
		_stand()
		under.queue_redraw()

	## Each man on its square, the one on its way between two.
	func _stand():
		for i in range(64):
			var p := place_of(i / 8 * 16 + i % 8)
			if i / 8 * 16 + i % 8 == slide:
				p = place_of(slide_from).lerp(p, smoothstep(0.0, 1.0, slide_t / SLIDE))
			men[i].position = Vector2(p.x + (1.0 - MAN_W) * 0.5, p.y + HEAD + 0.98 - MAN_H) * sq

	# --------------------------------------------------------- what shows

	func refresh():
		can = Array(c.legal()) if my_move() else []
		if ended == "":
			ended = c.over()
			if ended != "" and bool(table.st().on):
				var how: int = 0 if ended != "mate" else (1 if c.turn != you else -1)
				table.count(how)
				g.audio.play("achievement" if how > 0 else "notify", Vector2.ZERO)
		stage.begin()
		var order := range(64)
		order.sort_custom(func(x, y): return place_of(x / 8 * 16 + x % 8).y * 8 + place_of(x / 8 * 16 + x % 8).x < place_of(y / 8 * 16 + y % 8).y * 8 + place_of(y / 8 * 16 + y % 8).x)
		for i in order:
			var s: int = i / 8 * 16 + i % 8
			if c.b[s] != 0:
				stage.show_item("m%d" % s, men[i], "vx_cm_%s_%s" % [MEN[absi(c.b[s])], "w" if c.b[s] > 0 else "b"],
					{"lie": "up", "pitch": PITCH, "fit": true, "room": 1.0, "life": false})
		stage.finish()
		_side()
		under.queue_redraw()

	func my_move() -> bool:
		return not setting and ended == "" and c.turn == you and not c.busy

	func _side():
		for n in box.get_children():
			box.remove_child(n)
			n.queue_free()
		says = null
		box.add_child(Kiosk.caps(g, "SPACE CHESS", TINT.lightened(0.35), 16))
		var w := SIDE_W - 30.0
		if setting:
			box.add_child(g.ui.wrap_lbl("You against the computer, by the ordinary rules of chess.", 8, g.ui.C_DIM, w))
			box.add_child(Kiosk.caps(g, "COMPUTER", TINT.lightened(0.35)))
			box.add_child(_choices(Chess.LEVELS.keys(), level, func(k): return Chess.LEVELS[k].name, func(k): level = k))
			var t: Array = table.tally(level)
			box.add_child(g.ui.wrap_lbl("Won %d  ·  lost %d  ·  drawn %d" % t if t != [0, 0, 0] else "Not played yet at this level", 8, g.ui.C_DIM, w))
			box.add_child(Kiosk.caps(g, "YOU PLAY", TINT.lightened(0.35)))
			box.add_child(_choices([1, -1], you, func(k): return "Ivory, first" if k > 0 else "Orange", func(k):
				you = k
				layout()))
			_gap()
			box.add_child(Kiosk.action_bar(g, "Start", start, TINT))
			if bool(table.st().on):
				box.add_child(Kiosk.action_bar(g, "Back to the game", resume, TINT, "", false))
		elif not turning.is_empty():
			box.add_child(g.ui.wrap_lbl("Your pawn made it across. What does it become?", 8, g.ui.C_TEXT, w))
			for m in turning:
				box.add_child(Kiosk.action_bar(g, str(MEN[Chess.becomes(m)]).capitalize(), func(): go(m), TINT, "", Chess.becomes(m) == Chess.QUEEN))
			_gap()
			box.add_child(Kiosk.action_bar(g, "Not yet", func():
				turning = []
				pick = -1
				refresh(), TINT, "", false))
			return
		else:
			box.add_child(g.ui.lbl("%s  ·  you play %s" % [Chess.LEVELS[level].name, NAMES[you]], 8, g.ui.C_DIM))
			says = g.ui.wrap_lbl("", 16, Color.WHITE, w)
			box.add_child(says)
			more = g.ui.wrap_lbl("", 8, g.ui.C_DIM, w)
			box.add_child(more)
			_words()
			_gap()
			if ended == "":
				box.add_child(Kiosk.action_bar(g, "Take back", take_back, TINT, "", false, not can_take_back()))
			box.add_child(Kiosk.action_bar(g, "New game", again, TINT, "", ended != ""))
		box.add_child(Kiosk.action_bar(g, "Leave the table", close, TINT, "" if g.touch else str(g.controls.label("menu")), false))

	func _gap():
		var s := Control.new()
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(s)

	func _choices(keys: Array, now, word: Callable, on: Callable) -> HBoxContainer:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		for k in keys:
			var b: Button = g.ui.btn(str(word.call(k)), func():
				on.call(k)
				g.audio.play("tick", Vector2.ZERO)
				refresh())
			b.add_theme_stylebox_override("normal", Kiosk.bar("sel" if k == now else "off", TINT))
			b.custom_minimum_size.y = 44 if g.touch else 34
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(b)
		return h

	func _words():
		if says == null:
			return
		var check: bool = ended == "" and not c.busy and c.in_check()
		if ended == "mate":
			says.text = "Checkmate. You win." if c.turn != you else "Checkmate. The computer wins."
		elif ended != "":
			says.text = "A draw."
		elif c.turn == you:
			says.text = "Check. Your move." if check else "Your move."
		else:
			says.text = "The computer is thinking."
		var l: Array = []
		match ended:
			"stalemate": l.append("There is no move left to make.")
			"fifty": l.append("Fifty moves without a capture or a pawn moved.")
			"three": l.append("The same position came up three times.")
			"bare": l.append("Neither side has enough left to win.")
		if ended != "":
			var t: Array = table.tally(level)
			l.append("At this level: won %d, lost %d, drawn %d." % t)
		else:
			var up := lead()
			if up != 0:
				l.append("%s ahead by %d point%s." % ["You are" if up > 0 else "The computer is", absi(up), "" if absi(up) == 1 else "s"])
		more.text = "\n".join(l)

	## Your men against the computer's, a pawn being one point.
	func lead() -> int:
		var n := 0
		for s in range(128):
			if not s & 0x88:
				n += signi(c.b[s]) * [0, 1, 3, 3, 5, 9, 0][absi(c.b[s])]
		return n * you

	func _draw_squares():
		var last: int = c.played.back() if not c.played.is_empty() else -1
		var font: Font = g.ui.ui_bold
		var goals := {}
		if pick >= 0:
			for m in can:
				if Chess.from(m) == pick:
					goals[Chess.to(m)] = true
		var king: int = c.kings[c.turn] if not c.busy and c.in_check() else -1
		for i in range(64):
			var s := board_at(i)
			var r := Rect2(Vector2(i % 8, i / 8) * sq, Vector2.ONE * sq)
			var dark := ((s >> 4) + (s & 7)) % 2 == 0
			under.draw_rect(r, DARK if dark else LIGHT)
			if last >= 0 and (s == Chess.from(last) or s == Chess.to(last)):
				under.draw_rect(r, Color(1.0, 0.85, 0.45, 0.26))
			if s == king:
				under.draw_rect(r, Color(Style.BAD, 0.5))
			if s == pick:
				under.draw_rect(r, Color(0.5, 1.0, 0.8, 0.42))
			if goals.has(s):
				if c.b[s] != 0:
					under.draw_rect(r.grow(-2.0), Color(1.0, 0.55, 0.4, 0.95), false, 3.0)
				else:
					under.draw_circle(r.get_center(), sq * 0.15, Color(0.6, 1.0, 0.85, 0.85))
			var ink := Color(1, 1, 1, 0.38)
			if i % 8 == 0:
				under.draw_string(font, r.position + Vector2(3, 11), str((s >> 4) + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ink)
			if i / 8 == 7:
				under.draw_string(font, r.end - Vector2(9, 3), char(97 + (s & 7)), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, ink)

	# ------------------------------------------------------------ playing

	## The computer stops thinking and the board is the game's again.
	func halt():
		c.stop()
		thought = false
		wait = 0.0

	func start():
		halt()
		c.reset()
		setting = false
		ended = ""
		pick = -1
		turning = []
		slide = -1
		var s: Dictionary = table.st()
		s.merge({"moves": [], "level": level, "side": you, "on": true}, true)
		g.audio.play("place", Vector2.ZERO)
		layout()
		refresh()

	## Think better of a new game.
	func resume():
		level = str(table.st().level)
		you = int(table.st().side)
		setting = false
		layout()
		refresh()

	func again():
		halt()
		setting = true
		turning = []
		pick = -1
		refresh()

	## A square was tapped: pick up a man of yours, or send the one you hold.
	func tap(s: int):
		if not my_move() or not turning.is_empty():
			return
		var l: Array = can.filter(func(m): return Chess.from(m) == pick and Chess.to(m) == s)
		if l.size() == 1:
			go(l[0])
			return
		if l.size() > 1:
			turning = l
			refresh()
			return
		pick = s if c.b[s] * you > 0 and s != pick else -1
		g.audio.play("tick", Vector2.ZERO)
		under.queue_redraw()

	func go(m: int):
		if not c.play(m):
			return
		table.st().moves = c.played.duplicate()
		pick = -1
		turning = []
		slide = Chess.to(m)
		slide_from = Chess.from(m)
		slide_t = 0.0
		wait = 0.0
		g.audio.play("place", Vector2.ZERO)
		_stand()
		refresh()

	func can_take_back() -> bool:
		return c.played.size() >= (1 if you > 0 else 2)

	## Back to before your last move.
	func take_back():
		halt()
		if c.turn == you:
			c.take_back()
		c.take_back()
		table.st().moves = c.played.duplicate()
		pick = -1
		slide = -1
		g.audio.play("tick", Vector2.ZERO)
		_stand()
		refresh()

	func _process(dt: float):
		if get_viewport_rect().size != fits:
			layout()
		# hostiles close while you fly: up from the table, the game keeps
		if room != null and room.get("aboard") == true and g.get("aboard") != null and bool(g.aboard.alarm):
			g.notify(g.aboard.alert_text(), Style.WARN)
			close()
			return
		if slide >= 0:
			slide_t += dt
			if slide_t >= SLIDE:
				slide = -1
			_stand()
		if setting or ended != "" or (not c.busy and not thought and c.turn == you):
			return
		wait += dt
		if not c.busy and wait < SLIDE:
			return
		if not c.busy and not thought:
			c.think(level)
			thought = true
		if c.step(6000 if g.touch else 9000) and wait >= PAUSE:
			thought = false
			go(c.best)

	func _unhandled_input(e: InputEvent):
		if is_queued_for_deletion():
			return
		if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
			if pick >= 0 or not turning.is_empty():
				pick = -1
				turning = []
				refresh()
			else:
				close()
			get_viewport().set_input_as_handled()

	func close():
		if is_queued_for_deletion():
			return
		c.stop()
		closed.emit()
		queue_free()
