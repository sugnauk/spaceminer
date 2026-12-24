extends RefCounted
## Durak (`g.durak`): card tables you buy as decor (decor.gd PIECES) and play at
## against the computer, in your base or aboard your ship. The rules and the
## computer are puzzles/durak.gd; this is the save, which tables there are, the
## deck (Card) and the table on the screen (Board).
##
## Playable: the decor pieces wherever you put them, the game table in the
## base's common room (home_base.gd) and the ones some ships carry (ABOARD). There is one game, and it waits for you:
## get up and it is at the next table.
##
## The deck is our own: four suits, each the ships of one maker. A knave is its
## small ship, a queen its middle one, a king its largest (SHIPS, drawn into one
## picture by tools/deck_sheet.gd).
##
## State: S.durak (store): {game: durak.gd pack(), level, on: a game is under
## way, tally: {level: [won, lost, drawn]}}. You are player 0.

const Durak := preload("res://src/puzzles/durak.gd")
const Decor := preload("res://src/stations/decor.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const ART := preload("res://assets/ui/durak_ships.png")

const KEY := "cards"             # the kind of thing to use a table is
const PIECES := ["cards", "cards_s"]     # decor.gd: with its seats, and small
const PROMPT := "Play durak"
const TABLE := "vx_bh_game"      # the base's own game table
const ABOARD := {"ghostrunner": "cards", "lodestar": "game"}     # ships whose deck carries one (ship_decks.gd set)
const REACH := 20.0              # from the table's edge
const CELL := 160                # a ship's square in the picture
const SUITS := ["Suns", "Moons", "Planets", "Comets"]
const INKS := [Color("#b8352b"), Color("#5d3aa0"), Color("#14789c"), Color("#a86f0c")]     # as the ships of the suit
const SHIPS := [["kestrel", "halberd", "claymore"], ["merlin", "goshawk", "gyrfalcon"], ["sparrow", "nomad", "condor"], ["halyard", "consul", "monarch"]]

var g
var store_key := "durak"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"game": {}, "level": "normal", "on": false, "tally": {}}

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

func tally(level: String) -> Array:
	var l: Array = st().tally.get(level, [0, 0, 0])
	return [int(l[0]), int(l[1]), int(l[2])]

## Count a finished game: 0 you won, 1 the computer, 2 a draw.
func count(who: int):
	var l := tally(str(st().level))
	l[who] += 1
	st().tally[str(st().level)] = l
	st().on = false

## One card of the deck; it glides to where it belongs.
class Card extends Button:
	const FACE := Color("#efe6d0")
	const EDGE := Color("#b9ab8c")
	const BACK := Color("#16294a")
	const LINE := Color("#3fbfa8")
	## Where the signs of a number card stand, in shares of the card.
	const PIPS := {6: [[0, 0], [2, 0], [0, 3], [2, 3], [0, 6], [2, 6]], 7: [[0, 0], [2, 0], [0, 3], [2, 3], [0, 6], [2, 6], [1, 1.5]],
		8: [[0, 0], [2, 0], [0, 3], [2, 3], [0, 6], [2, 6], [1, 1.5], [1, 4.5]], 9: [[0, 0], [2, 0], [0, 2], [2, 2], [0, 4], [2, 4], [0, 6], [2, 6], [1, 3]],
		10: [[0, 0], [2, 0], [0, 2], [2, 2], [0, 4], [2, 4], [0, 6], [2, 6], [1, 1], [1, 5]]}

	var g
	var c := 0
	var up := false                  # its face shows
	var can := false                 # you may play it now
	var dull := false                # in your hand, but not now
	var to := Vector2.ZERO           # where it belongs
	var tilt := 0.0
	var under := false               # inside the pack: no shadow of its own

	## The sign of a suit, r from its middle to its edge.
	static func sign_of(ci: CanvasItem, suit: int, p: Vector2, r: float, col: Color):
		match suit:
			0:
				ci.draw_circle(p, r * 0.52, col, true, -1.0, true)
				for i in range(8):
					var a := Vector2.from_angle(i * TAU / 8.0)
					var n := a.orthogonal() * r * 0.17
					ci.draw_colored_polygon(PackedVector2Array([p + a * r * 0.62 + n, p + a * r, p + a * r * 0.62 - n]), col)
			1:
				# the outer edge from horn to horn, and back along a circle set to one side
				var pts := PackedVector2Array()
				var at := p + Vector2(r * 0.42, 0)
				var horn := Vector2.from_angle(0.75) * r * 0.95
				var by := horn - Vector2(r * 0.42, 0)
				for i in range(21):
					pts.append(p + Vector2.from_angle(lerpf(0.75, TAU - 0.75, i / 20.0)) * r * 0.95)
				for i in range(1, 16):
					pts.append(at + Vector2.from_angle(lerpf(TAU - by.angle(), by.angle(), i / 16.0)) * by.length())
				ci.draw_colored_polygon(pts, col)
			2:
				ci.draw_circle(p, r * 0.56, col, true, -1.0, true)
				var ring := PackedVector2Array()
				for i in range(25):
					ring.append(p + (Vector2.from_angle(i * TAU / 24.0) * Vector2(r, r * 0.3)).rotated(-0.42))
				ci.draw_polyline(ring, col, maxf(1.0, r * 0.17), true)
			3:
				var at := p + Vector2(-0.38, 0.38) * r
				ci.draw_circle(at, r * 0.42, col, true, -1.0, true)
				for q in [[0.0, 1.42, 0.26], [0.42, 1.0, 0.13], [-0.42, 1.0, 0.13]]:
					var a := Vector2(1, -1).normalized().rotated(q[0] * 0.55)
					var n: Vector2 = a.orthogonal() * r * q[2]
					var o: Vector2 = at + a.orthogonal() * r * q[0] * 0.75
					ci.draw_colored_polygon(PackedVector2Array([o + n, o + Vector2(1, -1).normalized() * r * q[1], o - n]), col)

	func _init(game, card: int):
		g = game
		c = card
		for s in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		clip_contents = false

	func show_as(face: bool, playable: bool, faint: bool):
		if face != up or playable != can or faint != dull:
			up = face
			can = playable
			dull = faint
			queue_redraw()
		disabled = not can
		focus_mode = Control.FOCUS_ALL if can else Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_STOP if can else Control.MOUSE_FILTER_IGNORE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can else Control.CURSOR_ARROW

	func glide(dt: float):
		if position != to:
			position = to if position.distance_to(to) < 0.6 else position.lerp(to, 1.0 - exp(-dt * 13.0))
		if rotation != tilt:
			rotation = tilt if absf(rotation - tilt) < 0.01 else lerpf(rotation, tilt, 1.0 - exp(-dt * 13.0))

	func plate(fill: Color, edge: Color, w := 1) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = fill
		s.border_color = edge
		s.set_border_width_all(w)
		s.set_corner_radius_all(int(size.x * 0.07))
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = 0 if under else 4
		s.shadow_offset = Vector2(0, 2)
		return s

	func _draw():
		var r := Rect2(Vector2.ZERO, size)
		var w := size.x
		if not up:
			draw_style_box(plate(BACK, LINE.darkened(0.55) if under else LINE, 2), r)
			draw_rect(r.grow(-w * 0.09), Color(LINE, 0.45), false, 1.0)
			var m := r.get_center()
			for i in range(3):       # a small sun and its worlds
				draw_arc(m, w * (0.14 + 0.09 * i), 0, TAU, 32, Color(LINE, 0.4), 1.0, true)
				draw_circle(m + Vector2.from_angle(0.7 + i * 2.2) * w * (0.14 + 0.09 * i), w * 0.028, Color("#f0c060"), true, -1.0, true)
			draw_circle(m, w * 0.06, Color("#f0c060"), true, -1.0, true)
			return
		var su := c / 9
		var rk := c % 9
		var ink: Color = INKS[su]
		draw_style_box(plate(FACE, LINE if can else EDGE, 3 if can else 1), r)
		var font: Font = g.ui.ui_bold
		var fs := int(w * (0.19 if rk == 4 else 0.23))
		var word: String = Durak.RANKS[rk]
		for k in range(2):           # the corner, and the other one upside down
			if k == 1:
				draw_set_transform(size, PI, Vector2.ONE)
			var tw := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(w * 0.15 - minf(tw * 0.5, w * 0.11), w * 0.25), word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
			sign_of(self, su, Vector2(w * 0.15, w * 0.37), w * 0.075, ink)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var mid := r.get_center()
		if rk < 5:
			for q in PIPS[rk + 6]:
				sign_of(self, su, Vector2(w * (0.36 + 0.14 * q[0]), size.y * (0.2 + 0.1 * q[1])), w * 0.09, ink)
		elif rk == 8:
			draw_circle(mid, w * 0.33, Color(ink, 0.12), true, -1.0, true)
			sign_of(self, su, mid, w * 0.27, ink)
		else:
			var a := w * 0.72
			draw_circle(mid, w * 0.34, Color(ink, 0.16), true, -1.0, true)
			draw_texture_rect_region(ART, Rect2(mid - Vector2(a, a) * 0.5, Vector2(a, a)), Rect2(su * CELL, (rk - 5) * CELL, CELL, CELL))
		if dull:
			draw_style_box(plate(Color(0.03, 0.07, 0.12, 0.34), Color(0, 0, 0, 0), 0), r)
		if has_focus():
			draw_rect(r.grow(3), Style.WHITE, false, 2.0)

## The table on the screen: your hand along the bottom, tap a card to play it.
class Board extends Control:
	signal closed

	const TINT := Color("#3fbfa8")
	const FELT := Color("#0f2a33")
	const SIDE_W := 270.0
	const PAUSE := 0.75              # s the computer takes at least
	const LINGER := 0.95             # s a finished round lies on the table

	var g
	var room
	var table                        # card_table.gd
	var d                            # the game (puzzles/durak.gd)
	var veil: ColorRect
	var plate: PanelContainer
	var under: Control               # the cloth, and what is written on it
	var cards: Array = []            # a Card a card
	var side: PanelContainer
	var box: VBoxContainer
	var level := "normal"
	var setting := false             # choosing a level
	var fits := Vector2.ZERO         # the screen size it was laid out for
	var cs := Vector2(100, 140)      # a card
	var wait := 0.0
	var hold := 0.0                  # time the finished round still lies there
	var thought := false

	func _init(game, r):
		g = game
		room = r
		table = g.durak
		level = str(table.st().level)
		d = Durak.new()
		d.rng.randomize()
		setting = not bool(table.st().on)
		if not setting and not d.unpack(table.st().game):
			table.st().on = false
			setting = true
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
		under.clip_contents = true
		under.draw.connect(_draw_cloth)
		add_child(under)
		for i in range(36):
			var k := Card.new(g, i)
			k.pressed.connect(func(): tap(i))
			under.add_child(k)
			cards.append(k)
		side = PanelContainer.new()
		side.add_theme_stylebox_override("panel", Kiosk.frame(TINT))
		add_child(side)
		box = VBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		side.add_child(box)

	func _ready():
		layout()
		refresh()
		for k in cards:
			k.position = k.to
			k.rotation = k.tilt

	func layout():
		var vs := get_viewport_rect().size
		fits = vs
		veil.size = vs
		var w := minf(vs.x - SIDE_W - 50.0, 900.0)
		var at := Vector2(roundf((vs.x - w - SIDE_W - 14.0) * 0.5), 14.0)
		under.position = at
		under.size = Vector2(w, vs.y - 28.0)
		plate.position = at - Vector2(6, 6)
		plate.size = under.size + Vector2(12, 12)
		side.position = Vector2(at.x + w + 14.0, plate.position.y)
		side.size = Vector2(SIDE_W, plate.size.y)
		cs.y = roundf(under.size.y * 0.285)
		cs.x = roundf(cs.y * 0.7)
		for k in cards:
			k.size = cs
			k.queue_redraw()
		under.queue_redraw()

	func pack_at() -> Vector2:
		return Vector2(18.0, under.size.y * 0.335)

	## Every card to its place, for a state of the game (durak.gd pack()).
	func lay(s: Dictionary):
		var order: Array = []            # back to front
		var w := under.size.x
		var h := under.size.y
		for i in range(s.gone.size()):
			_put(order, s.gone[i], Vector2(w + 30.0, h * 0.35), false)
		for i in range(36):
			var hid: bool = s.deck.find(i) > 0 and s.deck.back() != i
			if cards[i].under != hid:
				cards[i].under = hid
				cards[i].queue_redraw()
		for i in range(s.deck.size()):
			if i == 0:
				_put(order, s.deck[0], pack_at() + Vector2(cs.x * 0.42, 0), true)
			else:
				_put(order, s.deck[i], pack_at() - Vector2(0, minf(i, 30) * 0.4), false)
		var mine := my_move()
		var can: Array = d.moves() if mine else []
		for p in [1, 0]:
			var l: Array = s.hands[p].duplicate()
			if p == 0:                       # by suit, trumps last
				l.sort_custom(func(a, b): return _rank_of(a, s.trump) < _rank_of(b, s.trump))
			var full := cs.x * 0.55 if p == 1 else cs.x + 6.0
			var need := 0.0                  # a crowded hand keeps its room for what you can play
			for i in range(l.size() - 1):
				need += 1.0 if can.is_empty() or p == 1 or can.has(l[i]) else 0.4
			var step := minf(full, (w - 36.0 - cs.x) / maxf(l.size() - 1, 1))
			var tight: bool = step < cs.x * 0.45 and p == 0 and need > 0.0
			if tight:
				step = minf(full, (w - 36.0 - cs.x) / need)
			var x := (w - cs.x - step * (need if tight else float(l.size() - 1))) * 0.5
			for i in range(l.size()):
				var ok := can.has(l[i])
				var y := -cs.y * 0.52 if p == 1 else h - cs.y - (26.0 if ok else 10.0)
				_put(order, l[i], Vector2(x, y), p == 0, p == 0 and ok, p == 0 and mine and not ok)
				x += step * (0.4 if tight and not can.is_empty() and not ok else 1.0)
		var n: int = s.table.size()
		var x0 := pack_at().x + cs.x * 1.42 + 24.0
		var gap := minf(cs.x * 1.32, (w - x0 - cs.x * 1.2 - 12.0) / maxf(n - 1, 1))
		x0 = maxf(x0, x0 + (w - x0 - 12.0 - gap * (n - 1) - cs.x * 1.2) * 0.5)
		for i in range(n):
			var p := Vector2(x0 + gap * i, h * 0.24)
			_put(order, s.table[i][0], p, true)
			if s.table[i][1] != Durak.PASS:
				_put(order, s.table[i][1], p + Vector2(cs.x * 0.2, cs.y * 0.3), true)
		for i in range(order.size()):
			under.move_child(cards[order[i]], i)
		if not s.deck.is_empty():            # the trump lies under the pack
			under.move_child(cards[s.deck[0]], 0)
		under.queue_redraw()

	## Before a game: the pack, with the four kings laid out beside it.
	func lay_out():
		var order: Array = []
		var n := 0
		for i in range(36):
			if i % 9 != 7:
				_put(order, i, pack_at() - Vector2(0, n * 0.4), false)
				cards[i].under = n < 31
				n += 1
		var x0 := pack_at().x + cs.x + 24.0
		var step := minf(cs.x + 10.0, (under.size.x - 18.0 - cs.x - x0) / 3.0)
		x0 += (under.size.x - 18.0 - cs.x - step * 3.0 - x0) * 0.5
		for k in range(4):
			_put(order, k * 9 + 7, Vector2(x0 + step * k, pack_at().y), true)
			cards[k * 9 + 7].under = false
		for i in range(36):
			under.move_child(cards[order[i]], i)
			cards[i].queue_redraw()
		under.queue_redraw()

	func _put(order: Array, c: int, to: Vector2, face: bool, can := false, dull := false):
		cards[c].to = to.round()
		cards[c].show_as(face, can, dull)
		order.append(c)

	static func _rank_of(c: int, trump: int) -> int:
		return (100 if c / 9 == trump else 0) + c

	func _draw_cloth():
		under.draw_rect(Rect2(Vector2.ZERO, under.size), FELT)
		var m := Vector2(under.size.x * 0.5, under.size.y * 0.46)
		for i in range(4):
			under.draw_arc(m, under.size.y * (0.2 + 0.16 * i), 0, TAU, 96, Color(TINT, 0.09), 1.5, true)
		if setting:
			return
		var at := pack_at()
		var n: int = d.deck.size()
		if n == 0:
			Card.sign_of(under, d.trump, at + cs * 0.5, cs.x * 0.3, INKS[d.trump].lightened(0.3))
		under.draw_string(g.ui.ui_bold, at + Vector2(0, cs.y + 20.0), "%d left" % n if n > 0 else "Trumps", HORIZONTAL_ALIGNMENT_CENTER, cs.x, 13, Style.DIM)

	func my_move() -> bool:
		return not setting and hold <= 0.0 and d.result == Durak.PASS and d.turn() == 0

	func refresh():
		if setting:
			lay_out()
		elif hold <= 0.0:
			lay(d.pack())
		_side()

	func _side():
		for n in box.get_children():
			box.remove_child(n)
			n.queue_free()
		var w := SIDE_W - 30.0
		box.add_child(Kiosk.caps(g, "DURAK", TINT.lightened(0.35), 16))
		if setting:
			box.add_child(g.ui.wrap_lbl("Get rid of your cards. Whoever is left holding some is the durak, the fool.", 8, g.ui.C_TEXT, w))
			box.add_child(g.ui.wrap_lbl("Beat a card with a higher one of its suit, or with any trump.", 8, g.ui.C_DIM, w))
			box.add_child(Kiosk.caps(g, "COMPUTER", TINT.lightened(0.35)))
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			for k in Durak.LEVELS:
				var b: Button = g.ui.btn(str(Durak.LEVELS[k].name), func():
					level = k
					g.audio.play("tick", Vector2.ZERO)
					refresh())
				b.add_theme_stylebox_override("normal", Kiosk.bar("sel" if k == level else "off", TINT))
				b.custom_minimum_size.y = 44 if g.touch else 34
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(b)
			box.add_child(row)
			var t: Array = table.tally(level)
			box.add_child(g.ui.wrap_lbl("Won %d  ·  lost %d  ·  drawn %d" % t if t != [0, 0, 0] else "Not played yet at this level", 8, g.ui.C_DIM, w))
			_gap()
			box.add_child(Kiosk.action_bar(g, "Deal", start, TINT))
			if bool(table.st().on):
				box.add_child(Kiosk.action_bar(g, "Back to the game", resume, TINT, "", false))
		else:
			box.add_child(g.ui.lbl("%s  ·  trumps are %s" % [Durak.LEVELS[level].name, SUITS[d.trump]], 8, g.ui.C_DIM))
			var l := words()
			box.add_child(g.ui.wrap_lbl(l[0], 16, Color.WHITE, w))
			box.add_child(g.ui.wrap_lbl(l[1], 8, g.ui.C_DIM, w))
			_gap()
			if my_move() and d.moves().has(Durak.PASS):
				box.add_child(Kiosk.action_bar(g, "Done" if d.attacker == 0 else "Take the cards", func(): go(Durak.PASS), TINT))
			box.add_child(Kiosk.action_bar(g, "New game", again, TINT, "", d.result != Durak.PASS and hold <= 0.0))
		box.add_child(Kiosk.action_bar(g, "Leave the table", close, TINT, "" if g.touch else str(g.controls.label("menu")), false))

	func _gap():
		var s := Control.new()
		s.size_flags_vertical = Control.SIZE_EXPAND_FILL
		box.add_child(s)

	static func card_name(c: int) -> String:
		return "%s of %s" % [Durak.RANKS[Durak.rank(c)], SUITS[Durak.suit(c)]]

	## What to say: a line in large, and one in small.
	func words() -> Array:
		if hold > 0.0:
			return ["Beaten." if d.last == "beaten" else ("You take the cards." if d.attacker == 1 else "The computer takes the cards."), ""]
		if d.result != Durak.PASS:
			var t: Array = table.tally(level)
			return [["You win. The computer is the durak.", "You are the durak.", "A draw."][d.result], "At this level: won %d, lost %d, drawn %d." % t]
		if d.turn() == 1:
			return ["The computer is thinking.", ""]
		if d.attacker == 1:
			var c: int = d.table.back()[0]
			return ["Beat the %s." % card_name(c), "A higher card of %s%s. Or take what is on the table." % [SUITS[c / 9], "" if c / 9 == d.trump else ", or any of " + SUITS[d.trump]]]
		if d.table.is_empty():
			return ["Your attack.", "Play any card."]
		if d.taking:
			return ["The computer takes them.", "Throw it more cards of a rank on the table, or say done."]
		return ["Beaten. Go on?", "Add a card of a rank that is on the table, or say done." if d.moves().size() > 1 else "You have no card of a rank that is on the table."]

	# ------------------------------------------------------------ playing

	func start():
		setting = false
		thought = false
		hold = 0.0
		wait = 0.0
		d.deal()
		table.st().merge({"level": level, "on": true}, true)
		save()
		g.audio.play("place", Vector2.ZERO)
		refresh()

	func save():
		table.st().game = d.pack()

	func again():
		d.stop()
		thought = false
		hold = 0.0
		setting = true
		refresh()

	## Think better of a new game.
	func resume():
		level = str(table.st().level)
		setting = false
		wait = 0.0
		refresh()

	func tap(c: int):
		if my_move() and d.moves().has(c):
			go(c)

	func go(m: int):
		var me: int = d.turn()
		var was: Dictionary = d.pack()
		if not d.play(m):
			return
		wait = 0.0
		thought = false
		save()
		g.audio.play("place" if m != Durak.PASS else "tick", Vector2.ZERO)
		if d.table.is_empty():       # the round is over: let it lie a moment
			if m != Durak.PASS:
				was.hands[me].erase(m)
				if me == was.attacker:
					was.table.append([m, Durak.PASS])
				else:
					was.table.back()[1] = m
			hold = LINGER if m != Durak.PASS else LINGER * 0.6
			lay(was)
		if d.result != Durak.PASS and bool(table.st().on):
			table.count(d.result)
			g.audio.play("achievement" if d.result == 0 else "notify", Vector2.ZERO)
		refresh()

	func _process(dt: float):
		if get_viewport_rect().size != fits:
			layout()
			refresh()
		# hostiles close while you fly: up from the table, the game keeps
		if room != null and room.get("aboard") == true and g.get("aboard") != null and bool(g.aboard.alarm):
			g.notify(g.aboard.alert_text(), Style.WARN)
			close()
			return
		for k in cards:
			k.glide(dt)
		if hold > 0.0:
			hold -= dt
			if hold <= 0.0:
				refresh()
			return
		if setting or d.result != Durak.PASS or d.turn() == 0:
			return
		wait += dt
		if not thought:
			thought = true
			d.think(level)
		if d.step(6000 if g.touch else 9000) and wait >= PAUSE:
			go(d.best)

	func _unhandled_input(e: InputEvent):
		if is_queued_for_deletion():
			return
		if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
			close()
			get_viewport().set_input_as_handled()

	func close():
		if is_queued_for_deletion():
			return
		d.stop()
		closed.emit()
		queue_free()
