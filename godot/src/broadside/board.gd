extends Control
## The Broadside table on the screen, seen from your seat: all there is lies on
## it. Your ships are the near row, the other player's the far one, and each
## pair facing each other is one battle; between them lie both powers. To the
## right the other player's name card, the pack, the lamps of the ships sunk and
## the rule book; beside your hand the orders you can give. Tap a card (and
## others of its rank), then a ship or Discard; or drag. A ship that can fire has
## a button on it. See table.gd for the save, rules.gd for the
## rules. Everything shown comes from the match; the only thing kept back is
## what a player may not see.

signal closed

const Edition := preload("res://src/broadside/edition.gd")
const Rules := preload("res://src/broadside/rules.gd")
const Ships := preload("res://src/broadside/ships.gd")
const People := preload("res://src/broadside/people.gd")
const AI := preload("res://src/broadside/ai.gd")
const Card := preload("res://src/broadside/card.gd")
const ShipView := preload("res://src/broadside/ship_view.gd")
const Tile := preload("res://src/broadside/album_tile.gd")
const AlbumPage := preload("res://src/broadside/album_page.gd")
const Album := preload("res://src/broadside/album.gd")
const ShipArt := preload("res://src/broadside/ship_art.gd")
const Lesson := preload("res://src/broadside/lesson.gd")
const Draft := preload("res://src/broadside/draft.gd")
const Setup := preload("res://src/broadside/setup.gd")
const CupPage := preload("res://src/broadside/cup_page.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Look := preload("res://src/broadside/look.gd")
const Notch := preload("res://src/broadside/notch.gd")

const TINT := Color("#e0a24a")   # lamp light and brass
const MINE := Color("#7fe3b4")
const THEIRS := Color("#ff8a5c")
const SIDE_W := 132.0
const ORDER_ICONS := {"play": "boost", "dump": "roll", "fire": "missile", "swap": "dash"}      # ui_style.gd icon()
const FLY := 0.26                 # s a missile takes to cross
const AWAY := 0.9                # the size of the far side's ships, for yours
const STRIP := 46.0              # between the two rows
const PAUSE := 0.8               # s the other player takes at least
const BATTLE := 1.55             # s a battle takes in the showdown

var g
var room
var table                        # table.gd
var m: Rules                     # the match, or null before one
var ai := AI.new()
var who := "pip"
var host := ""                   # who sits here; nobody: you ask anyone to your own table
var at_cup := false              # this is the table a cup is played at
var cup_match := false           # the match under way is one of the cup (cup.gd)
var felt: Control
var ships: Control
var clash: Control
var hand_: Control               # the cards
var fx: Control
var side: VBoxContainer
var over_: Control               # a page on top: setup, a ship, the rules, the end
var cards: Array = []            # a Card a card
var views: Array = [[], []]      # ShipView by player and lane
var picks: Array = []            # the cards you hold up
var mode := ""                   # "" to play cards, "dump", "fire", "swap", or "hand" (the first one)
var aim := -1                    # the ship of yours that takes aim
var aim_c := -1                  # at this card of theirs
var pointer := Vector2.ZERO        # where the mouse or finger is, on the stage
var swap_a := -1                 # the ship that changes places
var orders: Control              # the order tiles
var guns: Array = []             # a Fire button a ship
var stage: Control               # the table, drawn k times as large as its own measures
var k := 1.0
var inset := Vector3.ZERO        # left, right, bottom: what a phone's notch and bar cover
var cloth: ColorRect             # the table itself, to the edges of the screen
var fits := Vector2.ZERO         # its size in those measures
var seen := Vector2.ZERO         # the screen it was laid out for
var sh := 114.0                  # a ship card's height
var wait := 0.0                  # s until the next thing may happen
var thinking := false
var thought := 0.0
var say := ""                    # what the other player says
var say_t := 0.0
var note := ""                   # why something can't be done
var note_t := 0.0
var shown: Array = [[], []]      # powers as they count up
var drag := {}                   # {card, at, on}
var show_i := -1                 # the battle being fought in the showdown
var show_t := 0.0
var fast := 1.0
var score := [0, 0]
var ended := false
var paid := 0
var draft = null                 # draft.gd while the ships are picked
var dealt: Array = []            # all ten of them, as they lie
var lesson = null                # lesson.gd while the tutorial runs
var labels := {}
var btns := {}
var t := 0.0
var bolts: Array = []            # {a, b, t, col}
var pops: Array = []             # {p, text, col, t}

func _init(game, r, host_ := ""):
	g = game
	room = r
	table = g.broadside
	host = host_
	ai.rng.randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Look.skin(g, TINT)
	add_to_group("pad_surface")
	add_to_group("full_panel")       # no Wristlink button on top of it (wristlink.gd FULL)
	cloth = ColorRect.new()
	cloth.set_anchors_preset(Control.PRESET_FULL_RECT)
	cloth.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cloth.material = ShaderMaterial.new()
	cloth.material.shader = preload("res://shaders/card_table.gdshader")
	add_child(cloth)
	stage = Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	felt = _layer(_draw_table)
	felt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ships = _layer(Callable())
	clash = _layer(_draw_clash)
	hand_ = _layer(Callable())
	side = VBoxContainer.new()
	side.add_theme_constant_override("separation", 5)
	add_child(side)
	orders = Control.new()
	orders.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(orders)
	fx = _layer(_draw_fx)
	for i in range(52):
		var c := Card.new(i)
		c.gui_input.connect(_card_input.bind(i))
		c.pressed.connect(func():
			if drag.get("on", false):
				return
			tap(i))
		hand_.add_child(c)
		cards.append(c)
	_buttons()

func _layer(draw: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if draw.is_valid():
		c.draw.connect(draw)
	stage.add_child(c)
	return c

func _ready():
	Notch.ask(true)
	dress()
	layout()
	var old = table.resume()
	if old != null:
		m = old
		who = str(table.st().who)
		_seat()
		say = "Still your seat."
		say_t = 3.0
	else:
		setup()
	layout()
	place(true)

func setup():
	m = null
	lesson = null
	_clear_ships()
	picks = []
	_page(CupPage.new(self) if at_cup and table.cup.phase() != "" else Setup.new(self))
	place(true)
	_words()

## Sit down to a match: `m` is set.
func _seat():
	_clear_ships()
	picks = []
	_calm()
	show_i = -1
	ended = false
	fast = 1.0
	score = [0, 0]
	thinking = false
	bolts = []
	cup_match = lesson == null and table.in_cup()
	dealt = m.table()
	ShipArt.load_all(g, (dealt if m.picking() else (m.fleets[0] + m.fleets[1]).map(func(s): return s.id)).map(func(id): return Ships.card(id)))
	if m.picking():
		draft = Draft.new(self)
		shown = [[], []]
		return
	for i in range(m.fleets[0].size()):
		_add_ships(i)
	shown = [m.fleets[0].map(func(s): return float(s.power())), m.fleets[1].map(func(s): return float(s.power()))]

func deal(who_: String, deck: String, stake: int, seed_ := -1, for_cup := 0):
	who = who_
	m = table.open(who, deck, stake, seed_ if seed_ >= 0 else randi() & 0x7fffffff, for_cup)
	_close_page()
	_seat()
	layout()
	place()
	for p in range(2):               # dealt one by one
		for i in range(m.hands[p].size()):
			cards[m.hands[p][i]].wait = 0.25 + (i * 2 + p) * 0.09
	wait = 1.3
	speak("hello")
	g.audio.play("place", Vector2.ZERO)
	_words()

## The first match, with somebody to teach you.
func teach():
	lesson = Lesson.new(self)
	who = "pip"
	m = Lesson.deal()
	_close_page()
	_seat()
	layout()
	place()
	wait = 1.0
	_words()

func _clear_ships():
	for p in range(2):
		for v in views[p]:
			v.queue_free()
	views = [[], []]
	if draft != null:
		draft.drop_all()
		draft = null
	ShipArt.clear()                  # the last match's ships leave the memory

func _add_ships(i: int):
	for p in range(2):
		var v := ShipView.new(g, m.fleets[p][i], p == 1, i)
		v.pressed.connect(func(): tap_ship(v))
		ships.add_child(v)
		views[p].append(v)
		v.position = Vector2(fits.x, 60.0 if p == 1 else size.y * 0.5)

# ------------------------------------------------------------ the layout

func board_w() -> float:
	return fits.x - SIDE_W - 14.0

func hand_y() -> float:
	return fits.y - Card.FULL.y - 5.0

func far_y() -> float:
	return 20.0

func strip_y() -> float:
	return far_y() + sh + 2.0

func near_y() -> float:
	return strip_y() + STRIP

func layout():
	seen = get_viewport_rect().size
	inset = Notch.inset(seen)
	var free := Vector2(seen.x - inset.x - inset.y, seen.y - inset.z)
	k = maxf(1.0, minf(floorf(free.y / 430.0 * 2.0) * 0.5, free.x / 700.0))
	stage.scale = Vector2(k, k)
	stage.position = Vector2(inset.x, 0)
	orders.position = stage.position
	fits = free / k
	_lay_cloth()
	stage.size = fits
	sh = clampf(floorf((hand_y() - 13.0 - STRIP - 4.0 - far_y()) * 0.5), 90.0, 150.0)
	labels.gap.custom_minimum_size.y = 219.0 * k
	_side_size()
	_lay_orders()
	for n in [felt, ships, clash, hand_, fx]:
		n.size = fits
		n.queue_redraw()
	if over_ != null and is_instance_valid(over_):
		over_.size = seen
		if over_.has_method("layout"):
			over_.layout()
			Look.dress(over_)

func _lay_cloth():
	cloth.size = seen
	var f: Array = Look.felt(table.album.chosen("felt"))
	var now := {"px": seen, "k": k, "kind": [0, 0, 1, 0, 2, 3][table.album.chosen("felt")], "fill": Color(f[2]), "thread": Color(f[3]), "lamp": Color(f[4]), "rail": 56.0 + inset.z / k}
	for e in now:
		cloth.material.set_shader_parameter(e, now[e])

func _side_size():
	side.reset_size()                # it grows with the buttons there are, and not back
	side.position = Vector2(inset.x, 0) + Vector2(fits.x - SIDE_W - 2.0, 10.0) * k
	side.size = Vector2(SIDE_W - 8.0, fits.y - 20.0) * k

## The order tiles: two by two, beside the hand.
func tray() -> Rect2:
	var x := (board_w() + 340.0) * 0.5 + 11.0
	return Rect2(x, hand_y() + 2.0, minf(board_w() - x - 2.0, 190.0), 88.0)

func _lay_orders():
	var q := tray()
	var w := (q.size.x - 6.0) * 0.5
	var i := 0
	for n in ["play", "dump", "fire", "swap"]:
		btns[n].position = (q.position + Vector2((i % 2) * (w + 6.0), (i / 2) * 45.0)) * k
		btns[n].size = Vector2(w, 43.0) * k
		i += 1
	btns.hand.position = q.position * k
	btns.hand.size = Vector2(q.size.x, 56.0) * k

func pack_at() -> Vector2:
	return Vector2(fits.x - SIDE_W + 9.0, 62.0)

## Where battle i lies: [left, width]. `far`: how far away, 0 to 1; what is on
## the other side of the table looks a little smaller.
func lane_x(i: int, n: int, far := 0.0) -> Vector2:
	var w := minf(196.0, (board_w() - 14.0) / n)
	var x := Vector2(10.0 + (board_w() - 14.0 - w * n) * 0.5 + w * i, w - 6.0)
	var s := lerpf(1.0, AWAY, far)
	return Vector2(board_w() * 0.5 + 3.0 + (x.x - board_w() * 0.5 - 3.0) * s, x.y * s)

func hand_order(p: int) -> Array:
	var l: Array = m.hands[p].duplicate()
	if p == 0:
		l.sort_custom(func(a, b): return a % 13 * 4 + a / 13 < b % 13 * 4 + b / 13)
	return l

## Every card to its place.
func place(at_once := false):
	var order: Array = []            # back to front
	var full := Card.FULL
	var part := (full * 0.75).round()
	if m == null:
		for i in range(52):
			_put(order, i, pack_at() - Vector2(0, i * 0.2), part, false)
	else:
		for i in range(m.pack.size()):
			_put(order, m.pack[i], pack_at() + Vector2(0, 10.0 - i * 0.2), part, false)
		for i in range(m.wreck.size()):
			_put(order, m.wreck[i], pack_at() + Vector2(58.0 + (m.wreck[i] * 7 % 5), 9.0 + (m.wreck[i] * 3 % 5)), part, true)
		for p in range(2):
			for i in range(m.bin[p].size()):
				var c: int = m.bin[p][i]
				_put(order, c, pack_at() + Vector2(58.0 + (c * 7 % 5), 10.0 - i * 0.2 + (c * 3 % 4) - (6.0 if p == 1 else 0.0)), part, false)
		var n: int = views[0].size()
		for p in range(2):
			for i in range(n):
				var v = views[p][i]
				var x := lane_x(i, n, p)
				v.goal = Vector2(x.y, sh if p == 0 else roundf(sh * AWAY))
				v.k = k
				v.to = Vector2(x.x, near_y() if p == 0 else far_y() + sh - v.goal.y)
				if at_once:
					v.position = v.to
					v.size = v.goal
				v.queue_redraw()
				var s: Rules.Ship = m.fleets[p][i]
				if p == 0:
					guns[i].position = (v.to + Vector2(v.goal.x * 0.5 - 36.0, v.goal.y * 0.4)) * k
					guns[i].size = Vector2(72.0, 30.0) * k
				v.dead = s.done < 0 and v.sunk_t < 0.0
				var nth := [0, 0, 0, 0]
				for e in s.held:
					var q: int = e[0] / 13
					_put(order, e[0], v.to + v.slot(q, v.goal).position + Vector2(0, -5.0 * nth[q]), Card.TAB, true, false, s.done < 0)
					nth[q] += 1
		for p in [1, 0]:
			var l := hand_order(p)
			var step := minf(full.x + 5.0, 340.0 / maxf(l.size(), 1)) if p == 0 else 40.0
			var x0 := (board_w() - step * (l.size() - 1) - full.x) * 0.5
			var mine: bool = my_move() and p == 0
			var can: bool = can_hold() and p == 0
			for i in range(l.size()):
				var c: int = l[i]
				var up: bool = picks.has(c)
				var y := hand_y() - (13.0 if up else 0.0) if p == 0 else -full.y + 15.0
				var ok: bool = mine and _useful(c) or draft != null
				var from_mid := i - (l.size() - 1) * 0.5
				var lean := from_mid * (0.018 if p == 0 else -0.03)
				y += from_mid * from_mid * (0.5 if p == 0 else -0.8)
				y -= 1.0 if p == 0 else 0.0
				_put(order, c, Vector2(x0 + step * i, y), full, p == 0, can, p == 0 and not ok and not up, up)
				cards[c].lean = 0.0 if up else lean
	for c in range(52):              # the lesson leaves some out
		cards[c].visible = order.has(c)
	for i in range(order.size()):
		hand_.move_child(cards[order[i]], i)
	if at_once:
		for c in cards:
			c.snap()
	if draft != null:
		draft.place(at_once)
	_moods()
	clash.queue_redraw()

func _put(order: Array, c: int, to: Vector2, big: Vector2, face: bool, can := false, dull := false, pick := false, bar := false):
	var n = cards[c]
	n.to = to.round()
	n.goal = big
	n.lean = 0.0
	n.show_as(face, can, dull, pick, bar)
	order.append(c)

## Can this card do anything now?
func _useful(c: int) -> bool:
	if lesson != null and not lesson.may(c):
		return false
	if draft != null or mode in ["dump", "hand"] or stuck():
		return true
	for s in m.fleets[0]:
		if s.takes([c]) or s.open():
			for q in Rules.sets(m.hands[0]):
				if q.has(c) and s.takes(q):
					return true
	return false

func my_move() -> bool:
	return m != null and not m.over and m.turn == 0 and wait <= 0.0 and show_i < 0 and over_ == null

## May you hold up a card? Also while the other player thinks: it is ready then.
func can_hold() -> bool:
	return m != null and not m.over and draft == null and show_i < 0 and over_ == null and (m.turn == 0 or lesson == null)

## No card of yours fits anywhere.
func stuck() -> bool:
	return m != null and draft == null and not m.over and m.turn == 0 and m.plays(0).is_empty()

## The ships of yours that can fire now.
func ready_() -> Array:
	var l: Array = []
	if my_move() and draft == null and mode != "hand" and (lesson == null or lesson.shows("fire")):
		for q in m.shots(0):
			if not l.has(q.ship):
				l.append(q.ship)
	return l

## Back to playing cards, or to the first hand while that is still to be settled.
func _calm():
	mode = "hand" if m != null and m.opening > 0 and m.turn == 0 and draft == null else ""
	aim = -1
	aim_c = -1
	swap_a = -1

func _moods():
	if m == null:
		return
	for i in range(views[0].size()):
		var v = views[0][i]
		var s := ""
		if not picks.is_empty() and mode == "" and my_move():
			s = "can" if m.fleets[0][i].takes(picks) else "no"
		elif mode == "swap" and my_move():
			s = "can" if m.fleets[0][i].done == 0 and i != swap_a else ("" if i == swap_a else "no")
			v.hot = i == swap_a
		v.set_mood(s)

# ------------------------------------------------------------ choosing

func tap(c: int):
	if not can_hold():
		return
	note_t = 0.0
	if lesson != null and not lesson.may(c):
		return
	if mode in ["fire", "swap"]:
		_calm()
	if picks.has(c):
		picks.erase(c)
	elif mode in ["dump", "hand"]:
		picks.append(c)
	elif not picks.is_empty() and picks[0] % 13 == c % 13:
		picks.append(c)
	else:
		picks = [c]
	g.audio.play("tick", Vector2.ZERO)
	place()
	_words()

func tap_ship(v):
	if m == null or show_i >= 0:
		return
	if aim >= 0 and v.foe and v.lane == aim and my_move():       # the card nearest to the pointer
		var x: float = pointer.x - v.to.x
		var d := INF
		for e in m.fleets[1][aim].held:
			var y := absf(v.slot(e[0] / 13, v.goal).get_center().x - x)
			if y < d:
				d = y
				aim_c = int(e[0])
		g.audio.play("tick", Vector2.ZERO)
		_words()
		return
	if mode == "swap" and not v.foe and my_move():
		_swap(v.lane)
		return
	if v.foe or picks.is_empty() or mode != "":
		inspect(v)
		return
	if not my_move():
		if m.turn == 1:
			tell("%s is still playing." % who_name())
		return
	play_on(v.lane)

func why_not(i: int) -> String:
	var s: Rules.Ship = m.fleets[0][i]
	if not picks.all(func(c): return c % 13 == picks[0] % 13):
		return "Only cards of one rank go on a ship together."
	if s.takes(picks):
		return ""
	match s.ab if s.done == 0 else "":
		"few":
			if s.plays >= s.n: return "%s has taken its %d plays." % [_nm(s), s.n]
		"single":
			if picks.size() > 1: return "%s takes one card at a time." % _nm(s)
		"proud":
			if picks[0] % 13 + 2 < s.n: return "%s wants cards worth %d or more." % [_nm(s), s.n]
	if s.done != 0:
		return "%s is sunk." % _nm(s) if s.done < 0 else "%s has won its battle." % _nm(s)
	var l: Array = picks.filter(func(c): return s.bars(c / 13)).map(func(c): return Rules.SUITS[c / 13])
	return "%s has its %s already." % [_nm(s), " and ".join(l).to_lower()]

func who_name() -> String:
	return str(People.who(who).name).get_slice(" ", 0 if who != "halloran" else 1)

static func _nm(s) -> String:
	return str(Ships.card(s.id).name)

func play_on(i: int):
	var no := why_not(i)
	if no != "":
		tell(no)
		g.audio.play("dry", Vector2.ZERO)
		return
	go({"k": "play", "cards": picks.duplicate(), "ship": i})

func tell(x: String):
	note = x
	note_t = 3.5
	_words()

## A tile beside the hand.
func order(what: String):
	if not my_move() or draft != null:
		return
	note_t = 0.0
	match what:
		"dump":
			if not picks.is_empty():
				go({"k": "dump", "cards": picks.duplicate()})
				return
			var on: bool = mode == "dump"
			_calm()
			mode = "" if on else "dump"
		"hand":
			go({"k": "hand", "cards": picks.duplicate()})
			return
		"fire":
			picks = []
			var l := ready_()
			var on: bool = mode == "fire"
			_calm()
			if l.size() == 1 and not on:
				shoot(l[0])
				return
			mode = "" if on else "fire"
		"swap":
			picks = []
			var on: bool = mode == "swap"
			_calm()
			mode = "" if on else "swap"
		_:
			_calm()
	g.audio.play("tick", Vector2.ZERO)
	place()
	_words()

## Fire on a ship: it sinks what is weaker at once; else you take aim, and fire
## with a second press.
func shoot(i: int):
	if not ready_().has(i):
		return
	var foe: Rules.Ship = m.fleets[1][i]
	if m.fleets[0][i].beats(foe):
		go({"k": "fire", "cards": [], "ship": i, "card": -1})
		return
	if aim == i:
		go({"k": "fire", "cards": [], "ship": i, "card": aim_c})
		return
	picks = []
	_calm()
	mode = "fire"
	aim = i
	var best := -INF
	for e in foe.held:
		if e[1] > best:
			best = e[1]
			aim_c = int(e[0])
	g.audio.play("tick", Vector2.ZERO)
	place()
	_words()

func _swap(i: int):
	if m.fleets[0][i].done != 0:
		return
	if swap_a < 0 or swap_a == i:
		swap_a = i if swap_a < 0 else -1
		g.audio.play("tick", Vector2.ZERO)
		place()
		_words()
		return
	go({"k": "swap", "cards": [], "ship": swap_a, "with": i})

func cancel():
	_let_go()
	_calm()
	picks = []
	place()
	_words()

func _card_input(e: InputEvent, c: int):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			drag = {"card": c, "at": e.global_position, "on": false, "had": picks.has(c)}
		elif drag.get("on", false):
			_drop(e.global_position)
		else:
			drag = {}                # a click: moving on must not take the card along
	elif e is InputEventMouseMotion and not drag.is_empty() and drag.card == c:
		if not e.button_mask & MOUSE_BUTTON_MASK_LEFT:       # let go where we could not see it
			_let_go()
			place()
			return
		if not drag.on and e.global_position.distance_to(drag.at) > 9.0 * k and my_move() and mode == "" and lesson == null and draft == null:
			drag.on = true
			if not picks.has(c):
				if not picks.is_empty() and picks[0] % 13 == c % 13:
					picks.append(c)
				else:
					picks = [c]
			place()
			_words()
		if drag.on:
			var i := 0
			for q in picks:
				cards[q].held = true
				cards[q].move_to_front()
				cards[q].position = stage.get_global_transform().affine_inverse() * e.global_position - Card.FULL * Vector2(0.5, 0.65) + Vector2(20.0 * i, 0)
				i += 1
			for v in views[0]:
				var h: bool = v.get_global_rect().has_point(e.global_position)
				if h != v.hot:
					v.hot = h
					v.queue_redraw()
			clash.queue_redraw()

## No card is on the pointer any more.
func _let_go():
	for c in cards:
		c.held = false
	drag = {}

func _drop(at: Vector2):
	for c in cards:
		c.held = false
	var i := -1
	for v in views[0]:
		if v.get_global_rect().has_point(at):
			i = v.lane
		v.hot = false
		v.queue_redraw()
	if i >= 0:
		play_on(i)
	elif btns.dump.visible and not btns.dump.disabled and btns.dump.get_global_rect().has_point(at):
		order("dump")
	elif bool(drag.had) and at.distance_to(drag.at) < 30.0 * k:      # an unsteady click: it goes down again
		picks.erase(drag.card)
	if i < 0 or not picks.is_empty():      # back to the hand, also from a ship that won't have it
		place()
		_words()
	(func(): drag = {}).call_deferred()

# ------------------------------------------------------------ playing

static func _worth(s) -> int:
	return s.power() if s != null else 0

func go(mv: Dictionary):
	if m == null or not m.legal(mv):
		return
	var p: int = m.turn
	var before: Array = m.leads()
	var pots := [m.fleets[0].map(_worth), m.fleets[1].map(_worth)]
	var had: int = m.pack.size()
	if lesson != null and p == 0 and not lesson.right(mv):
		picks = []
		_calm()
		place()
		tell("Not that yet: " + lesson.step().say[1])
		return
	if not m.play(mv):
		return
	if str(mv.k) == "pick":
		_picked(p, str(mv.id))
		return
	if p == 0:                       # what you hold up while they play stays up
		picks = []
	_calm()
	note_t = 0.0
	thinking = false
	wait = (0.3 if m.turn == 0 else 0.55) if p == 0 else 0.4
	if lesson == null:
		table.st().game = m.save()
	var n := 0
	for e in m.told:
		match str(e[0]):
			"play":
				var v = views[p][e[2]]
				v.flash = 0.5
				g.audio.play("place" if e[3].size() == 1 else "slam", Vector2.ZERO, 0.0 if e[3].size() == 1 else -7.0)
				if e[3].size() >= 3 and p == 1:
					speak("big")
			"fire": _broadside(e[1], e[2], e[3])
			"again":
				if not m.over and p == 0:
					pops.append({"p": Vector2(board_w() * 0.5, hand_y() - 18.0), "text": "No order spent", "col": TINT, "t": -0.9})
			"full":
				pops.append({"p": views[p][e[2]].to + views[p][e[2]].goal * 0.5, "text": "Ready to fire", "col": MINE if p == 0 else THEIRS, "t": -0.3})
				g.audio.play("notify", Vector2.ZERO, -6.0)
			"swap":
				for q in [views[p], shown[p]]:
					var x = q[e[2]]
					q[e[2]] = q[e[3]]
					q[e[3]] = x
				for j in [e[2], e[3]]:
					views[p][j].lane = j
					views[p][j].hot = false
				g.audio.play("slam", Vector2.ZERO, -8.0)
				if p == 1:
					_heard("Swaps two ships")
			"hand":
				g.audio.play("panel", Vector2.ZERO, -6.0)
				if p == 1:
					_heard("Changes %d" % e[2])
			"bin":
				g.audio.play("panel", Vector2.ZERO, -6.0)
				if p == 1:
					_heard("Discards %d" % e[2])
			"draw":
				for c in e[2]:
					cards[c].wait = 0.3 + n * 0.12
					n += 1
			"final":
				pops.append({"p": Vector2(board_w() * 0.5, strip_y() + STRIP * 0.5), "text": "Last cards", "sub": "The pack is empty. Play out what you hold.", "col": TINT, "t": 0.0, "big": true})
				g.audio.play("alert", Vector2.ZERO, -4.0)
				wait = maxf(wait, 2.2)
	for x in [10, 5, 1]:
		if had > x and m.pack.size() <= x and not m.pack.is_empty():
			pops.append({"p": pack_at() + Vector2(52, 96), "text": "%d left" % m.pack.size(), "col": TINT, "t": 0.0})
			g.audio.play("notify", Vector2.ZERO, -8.0)
			break
	for q in range(2):
		for i in range(m.fleets[q].size()):
			var was: int = pots[q][i] if i < pots[q].size() else m.fleets[q][i].power()
			var d: int = m.fleets[q][i].power() - was
			if d != 0:
				var x := lane_x(i, views[0].size())
				pops.append({"p": Vector2(x.x + x.y * 0.5, near_y() + 30.0 if q == 0 else far_y() + sh - 30.0), "text": "%+d" % d, "col": MINE if q == 0 else THEIRS, "t": -0.15})
	if p == 0 and before.size() == m.leads().size() and say_t <= 0.0:
		var a := _score(before)
		var b := _score(m.leads())
		if b[0] - b[1] > a[0] - a[1] and b[0] > b[1] and randf() < 0.4:
			speak("behind")
		elif b[1] > b[0] and randf() < 0.12:
			speak("ahead")
	place()
	_words()
	if m.over:
		wait = 1.2
	if lesson != null:
		lesson.played(p, mv)

## What the other player did that does not show by itself.
func _heard(x: String):
	pops.append({"p": Vector2(board_w() * 0.5, 34.0), "text": x, "col": THEIRS.lightened(0.3), "t": 0.0})

## A ship was taken; the last one starts the match.
func _picked(p: int, id: String):
	thinking = false
	wait = 0.45 if m.picking() else 1.1
	table.st().game = m.save()
	draft.took(p, id)
	if not m.picking():
		var d = draft
		draft = null
		views = d.done()
		picks = []
		_calm()
		shown = [m.fleets[0].map(func(s): return float(s.base)), m.fleets[1].map(func(s): return float(s.base))]
		for q in range(2):
			for i in range(m.fleets[q].size()):
				if m.fleets[q][i].hunt > 0:
					var x := lane_x(i, Rules.FLEET)
					pops.append({"p": Vector2(x.x + x.y * 0.5, near_y() + 34.0 if q == 0 else far_y() + sh - 26.0), "text": "Hunts it +%d" % Rules.HUNT, "col": MINE if q == 0 else THEIRS, "t": -0.7})
	place()
	_words()

## A full ship fires at the one opposite: -1 sinks it, a card is shot off.
func _broadside(p: int, i: int, what: int):
	var a = views[p][i]
	var b = views[1 - p][i]
	for j in range(9):
		var x: float = [0.18, 0.5, 0.82][j % 3]
		bolts.append({"a": a.to + a.size * Vector2(x, 0.45), "b": b.to + b.size * Vector2(x + 0.05 * (j % 2), 0.45), "t": -0.25 - j * 0.07, "col": MINE if p == 0 else THEIRS})
	b.hit = 1.4
	a.flash = 0.6
	wait = 1.7
	var mid: Vector2 = b.to + b.size * 0.5
	if what == -1:
		b.flash = 1.0
		b.sunk_t = 0.0
		pops.append({"p": mid, "text": "Sunk!", "col": MINE if p == 0 else THEIRS, "t": -0.6})
		g.audio.play("explode", Vector2.ZERO, -4.0)
		if p == 1:
			speak("sink")
	else:
		pops.append({"p": mid, "text": "%s shot off" % Rules.RANKS[what % 13] if what >= 0 else "Holds", "col": TINT, "t": -0.6})
		if what >= 0:
			cards[what].wait = 0.8
		g.audio.play("hit_hull", Vector2.ZERO, -3.0)

static func _score(l: Array) -> Array:
	return [l.count(0.0) * 0 + l.filter(func(d): return d > 0.0).size(), l.filter(func(d): return d < 0.0).size()]

func speak(on: String):
	var l: String = People.who(who).get(on, "")
	if l != "" and lesson == null:
		say = l
		say_t = 4.0
		_words()

func resign():
	if m == null or m.over:
		return
	paid = table.count(1)
	ended = true
	m.over = true
	show_i = 99
	end_page(1, true)

# ------------------------------------------------------------ every frame

func _process(dt: float):
	t += dt
	if get_viewport_rect().size != seen:
		layout()
		place(true)
	# hostiles close while you fly: up from the table, the match keeps
	if room != null and room.get("aboard") == true and g.get("aboard") != null and bool(g.aboard.alarm):
		g.notify(g.aboard.alert_text(), Style.WARN)
		close()
		return
	for c in cards:
		c.glide(dt)
	for p in range(2):
		for v in views[p]:
			v.glide(dt)
	if draft != null:
		for v in draft.views:
			v.glide(dt)
	for q in [["say_t", dt], ["note_t", dt]]:
		if get(q[0]) > 0.0:
			set(q[0], get(q[0]) - dt)
			if get(q[0]) <= 0.0:
				_words()
	for e in pops:
		e.t += dt
	pops = pops.filter(func(e): return e.t < (2.4 if e.has("big") else 1.2))
	for e in bolts:
		e.t += dt * fast
	bolts = bolts.filter(func(e): return e.t < FLY + 0.14)
	fx.queue_redraw()
	if m == null:
		return
	var moved := false
	for p in range(2):
		for i in range(shown[p].size()):
			var to := float(m.fleets[p][i].power())
			if shown[p][i] != to:
				shown[p][i] = move_toward(shown[p][i], to, maxf(12.0, absf(to - shown[p][i]) * 5.0) * dt)
				moved = true
	if guns.any(func(b): return b.visible):
		for b in guns:
			b.queue_redraw()
	if moved or show_i >= 0 or not picks.is_empty():
		clash.queue_redraw()
	if show_i >= 0:
		_showdown(dt)
		return
	if wait > 0.0:
		wait -= dt
		if wait <= 0.0:
			if m.over:
				_start_show()
			else:
				picks = []
				_calm()
				place()
				_words()
		return
	if m.over or m.turn == 0 or (over_ != null and lesson == null and not over_.get("peek")):
		return
	if not thinking:
		thinking = true
		thought = 0.0
		if lesson != null and lesson.reply().size() > 0:
			ai.best = lesson.reply()
			ai.busy = false
		else:
			var w: Dictionary = People.who(who)
			ai.think(m.view(1), str(w.level), str(w.way))
	thought += dt
	if ai.step(5000 if g.touch else 8000) and thought >= (PAUSE if m.orders == Rules.ORDERS and not m.dumped else 0.5):
		go(ai.best)

# ------------------------------------------------------------ the showdown

func _start_show():
	show_t = -0.9
	picks = []
	_calm()
	score = [m.sunk(0), m.sunk(1)]
	show_i = _open_lane(0)
	place()
	_words()
	var over: bool = maxi(score[0], score[1]) * 2 > m.fleets[0].size()
	if over or show_i >= m.fleets[0].size():     # it was settled with guns
		show_i = m.fleets[0].size()
		show_t = -0.7
		if over:
			pops.append({"p": Vector2(board_w() * 0.5, strip_y() + STRIP * 0.5), "text": "Three ships sunk", "sub": "", "col": MINE if score[0] > score[1] else THEIRS, "t": 0.6, "big": true})
		return
	pops.append({"p": Vector2(board_w() * 0.5, strip_y() + STRIP * 0.5), "text": "Showdown", "sub": "", "col": TINT, "t": 0.6, "big": true})
	g.audio.play("hangar_klaxon", Vector2.ZERO, -6.0)

## The next battle from lane i on in which nobody is sunk yet.
func _open_lane(i: int) -> int:
	while i < m.fleets[0].size() and m.fleets[0][i].done != 0:
		i += 1
	return i

func _showdown(dt: float):
	if ended:
		return
	var was := show_t
	show_t += dt * fast
	var l: Array = m.leads()
	if show_i >= l.size():
		if show_t > 0.5:
			_finish()
		return
	var a = views[0][show_i]
	var b = views[1][show_i]
	var d: float = l[show_i]
	for v in [a, b]:
		v.glow = clampf(show_t / 0.4, 0.0, 1.0)
		v.queue_redraw()
	for s in range(6):               # both sides fire; the winner goes on firing
		var at := 0.3 + s * 0.13
		if was < at and show_t >= at:
			for q in [[a, b, d >= 0.0, MINE], [b, a, d <= 0.0, THEIRS]]:
				if s < 3 or q[2]:
					var x: float = [0.3, 0.7, 0.5][s % 3]
					bolts.append({"a": q[0].position + q[0].size * Vector2(x, 0.35), "b": q[1].position + q[1].size * Vector2(x + 0.06 * (s % 2), 0.4), "t": 0.0, "col": q[3]})
					q[1].hit = 0.5 if s < 3 else 0.9
					q[1].flash = 0.3
			g.audio.play("hit_hull", Vector2.ZERO, -5.0)
	if was < 1.1 and show_t >= 1.1:
		var mid := Vector2(a.position.x + a.size.x * 0.5, strip_y() + STRIP * 0.5)
		if d != 0.0:
			score[0 if d > 0.0 else 1] += 1
			var lost = b if d > 0.0 else a
			lost.dead = true
			lost.flash = 1.0
			g.audio.play("explode", Vector2.ZERO, -5.0)
		if d != 0.0:
			mid.y += -STRIP * 0.5 - sh * 0.5 if d > 0.0 else STRIP * 0.5 + sh * 0.5
		pops.append({"p": mid, "text": "Won" if d > 0.0 else ("Lost" if d < 0.0 else "Level"), "col": MINE if d > 0.0 else (THEIRS if d < 0.0 else Style.DIM), "t": -0.3})
		_words()
	if show_t >= BATTLE:
		show_i = _open_lane(show_i + 1)
		show_t = 0.0
		for v in [a, b]:
			v.glow = 0.0
			v.queue_redraw()

func skip():
	if show_i < 0 or ended:
		return
	if fast == 1.0:
		fast = 2.5
		_words()
		return
	var l: Array = m.leads()
	score = _score(l)
	for i in range(l.size()):
		if l[i] != 0.0:
			views[1 if l[i] > 0.0 else 0][i].dead = true
		for p in range(2):
			views[p][i].queue_redraw()
	show_i = l.size()
	_finish()

func _finish():
	if ended:
		return
	ended = true
	var r: Dictionary = m.result()
	paid = table.count(r.winner) if lesson == null else 0
	g.audio.play("achievement" if r.winner == 0 else "notify", Vector2.ZERO)
	speak(["lost", "won", "even"][r.winner])
	if lesson != null:
		lesson.finished()
	end_page(r.winner)

# ------------------------------------------------------------ the pages on top

func _page(p: Control):
	_close_page()
	over_ = p
	add_child(p)
	p.size = seen
	if p.has_method("layout"):
		p.layout()
	Look.dress(p)

func _close_page():
	if over_ != null and is_instance_valid(over_):
		over_.queue_free()
	over_ = null

## The card backs you chose, on every card.
func dress():
	Card.back = table.album.chosen("back")
	for c in cards:
		c.queue_redraw()
	felt.queue_redraw()
	_lay_cloth()

func done_page():
	_close_page()
	place()
	_words()

## A plain page: a frame in the middle with a column in it.
func sheet(w: float, h: float, veil := 0.62) -> Array:
	var p := Control.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.draw.connect(func(): p.draw_rect(Rect2(Vector2.ZERO, p.size), Color(0.01, 0.015, 0.03, veil)))
	p.gui_input.connect(func(e: InputEvent):       # a click beside the page puts it away
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and over_ == p and m != null and not m.over and not ended:
			done_page())
	var f := PanelContainer.new()
	f.add_theme_stylebox_override("panel", Look.frame(TINT))
	p.add_child(f)
	var big := 1.0 if g.touch else 1.45
	f.size = Vector2(minf(w * big, seen.x - 20.0), minf(h * big, seen.y - 16.0))
	f.position = ((seen - f.size) * 0.5).round()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	f.add_child(v)
	return [p, v, f.size.x - 28.0]

func end_page(winner: int, gave_up := false):
	var r: Dictionary = m.result()
	var won: Array = table.prize if lesson == null and winner == 0 else []
	var s := sheet(360.0, 300.0 if won.is_empty() else 392.0, 0.35)
	var v: VBoxContainer = s[1]
	var o: Dictionary = People.who(who)
	v.add_child(Look.caps(g, ["VICTORY", "DEFEAT", "A DRAW"][winner], [MINE, THEIRS, TINT][winner], 16))
	if gave_up:
		v.add_child(g.ui.wrap_lbl("You resigned." + (" You are out of the cup." if cup_match else ""), 8, g.ui.C_TEXT, s[2]))
	else:
		v.add_child(g.ui.wrap_lbl("Battles %d to %d, fleet power %d to %d.%s" % [r.score[0], r.score[1], r.power[0], r.power[1], (" Level on battles, so %s decided it." % ("ships sunk" if r.sunk[0] != r.sunk[1] else "fleet power")) if r.tie and winner >= 0 else ""], 8, g.ui.C_TEXT, s[2]))
		v.add_child(g.ui.wrap_lbl("%s: \"%s\"" % [o.name, o[["lost", "won", "even"][winner]]], 8, g.ui.C_DIM, s[2]))
	if paid > 0:
		v.add_child(g.ui.wrap_lbl("%s cr paid to you" % g.ui.fmt(paid) if g.ui.has_method("fmt") else "%d cr paid to you" % paid, 8, Style.GOLD, s[2]))
	var ta: Array = table.tally(who)
	if not won.is_empty():
		v.add_child(Tile.row(g, won))
	if lesson == null:
		v.add_child(g.ui.lbl("Against %s: won %d, lost %d, drawn %d" % [o.name, ta[0], ta[1], ta[2]], 8, g.ui.C_DIM))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	if cup_match:
		v.add_child(Look.action_bar(g, "Play it again" if winner < 0 else "See the board", func(): _page(CupPage.new(self)), TINT))
	elif lesson == null:
		v.add_child(Look.action_bar(g, "Rematch", func():
			var stake := int(over_.get_meta("stake", 0))
			deal(who, m.deck, stake), TINT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	v.add_child(row)
	if not cup_match:
		row.add_child(Look.action_bar(g, "Another opponent" if lesson == null else "Choose an opponent", func():
			lesson = null
			setup(), TINT, "", lesson != null))
	row.add_child(Look.action_bar(g, "Leave the table", close, TINT, "", false))
	for q in row.get_children():
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page(s[0])
	_words()

func album_page():
	_page(AlbumPage.new(self))

## One ship, large, with all that is on it.
func inspect(v):
	var s: Rules.Ship = v.s
	var d: Dictionary = v.d
	var sh_ := sheet(470.0, 290.0)
	var box: VBoxContainer = sh_[1]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var left := VBoxContainer.new()
	row.add_child(left)
	left.add_child(Tile.new(g, d, v.ed, 210.0))
	left.add_child(g.ui.wrap_lbl(str(d.words), 8, g.ui.C_DIM, 210.0))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var w: float = sh_[2] - 226.0
	right.add_child(g.ui.wrap_lbl(str(d.name), 16, Color.WHITE, w))
	right.add_child(g.ui.wrap_lbl("%s  ·  %s  ·  %s" % [d.brand, Ships.SIZES[d.cls], d.role], 8, ShipView.TINTS[d.cls], w))
	right.add_child(g.ui.wrap_lbl("%s. %s" % [Ships.ABILITIES[s.ab].short, d.text], 8, Style.GOLD, w))
	if s.cls != "" and s.hunt == 0 and lesson == null:
		right.add_child(g.ui.wrap_lbl("Hunts %s: %d more when it faces one." % [Draft.PREY[s.cls], Rules.HUNT], 8, g.ui.C_DIM, w))
	elif s.hunt > 0:
		right.add_child(g.ui.wrap_lbl("It faces its prey: %d more." % s.hunt, 8, Style.GOLD, w))
	var got := s.power() - s.base - s.hunt
	right.add_child(g.ui.wrap_lbl("Power %d: %d of its own%s" % [s.power(), s.base, ", %d from cards and ability" % got if got != 0 else ""], 8, g.ui.C_TEXT, w))
	if not s.held.is_empty():
		right.add_child(g.ui.wrap_lbl("Holds %s." % ", ".join(s.held.map(func(e): return Rules.card_name(e[0]))), 8, g.ui.C_TEXT, w))
	if s.done != 0:
		right.add_child(g.ui.wrap_lbl("Sunk." if s.done < 0 else "It sank the ship opposite.", 8, Style.BAD if s.done < 0 else Style.GOLD, w))
	elif s.open():
		right.add_child(g.ui.wrap_lbl("It can fire once it also has %s." % " and ".join(range(4).filter(func(q): return not (s.seen >> q & 1)).map(func(q): return Rules.SUITS[q].to_lower())) if s.seen != 15 else "It has all four suits and can fire.", 8, Style.GOLD, w))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	box.add_child(Look.action_bar(g, "Back to the table", done_page, TINT))
	_page(sh_[0])

const RULES := [["Picking ships", "Ten ships lie on the table. You take turns to take one, for any battle you have free: face a ship of theirs, or open a new battle. Every size hunts another and is worth 8 more against it: small hunts capital, capital hunts large, large hunts medium, medium hunts small. You see your hand, so pick ships that suit it."],
	["The first hand", "Once the ships are picked, you may change any cards of your first hand."],
	["The aim", "Sink three of the four ships facing yours. If nobody does, whoever leads more battles at the end wins. Level on battles, whoever sank more; then the fleet with more power in all."],
	["Your turn", "You have two orders, any two of the ones below, also the same one twice. Whoever starts has one in the very first turn. After each you draw back to five cards."],
	["Play", "Put a card on one of your ships, or several of the same rank together. A ship has one place for each suit, and its power grows by what the cards are worth: 2 to 10, jack 11, queen 12, king 13, ace 14."],
	["Discard", "Throw away as many cards as you like and draw as many. The first discard of a turn is free, and its cards go under the pack. Another costs an order, and those cards are gone."],
	["Fire", "A ship with all four suits can fire at the ship opposite, once a turn. If yours is stronger it sinks that ship, and the order is not spent. If not, you choose a card of theirs there and shoot it off."],
	["Swap", "Two of your ships change places, with their cards. You can do this twice in a match."],
	["The end", "When the pack is empty you play out what you hold. When neither side can do any more, the battles still open are decided by power."]]

func rules_page():
	var s := sheet(560.0, 420.0)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	s[1].add_child(Look.caps(g, "BROADSIDE", TINT, 16))
	s[1].add_child(sc)
	for r in RULES:
		v.add_child(Look.caps(g, str(r[0]), TINT))
		v.add_child(g.ui.wrap_lbl(str(r[1]), 8, g.ui.C_TEXT, s[2] - 12.0))
	s[1].add_child(Look.action_bar(g, "Back", done_page if m != null else setup, TINT))
	_page(s[0])

func leave_page():
	var s := sheet(320.0, 240.0)
	s[1].add_child(Look.caps(g, "LEAVE THE TABLE?", TINT, 16))
	s[1].add_child(g.ui.wrap_lbl("The match waits for you at any table." if lesson == null else "You can take the lesson again any time.", 8, g.ui.C_TEXT, s[2]))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s[1].add_child(gap)
	s[1].add_child(Look.action_bar(g, "Get up, keep the match" if lesson == null else "Get up", close, TINT))
	if lesson == null:
		s[1].add_child(Look.action_bar(g, "Resign" if not cup_match else "Resign, and be out of the cup", resign, TINT, "", false))
	s[1].add_child(Look.action_bar(g, "Play on", done_page, TINT, "", false))
	_page(s[0])

# ------------------------------------------------------------ the side

func _buttons():
	var gap := Control.new()
	labels.gap = gap
	side.add_child(gap)
	for q in [["take", "Take it", func(): draft.take()], ["done", "End turn", func(): go({"k": "pass", "cards": []})], ["skip", "Faster", skip]]:
		var b: Button = Look.action_bar(g, q[1], q[2], TINT, "", q[0] != "done")
		btns[q[0]] = b
		side.add_child(b)
	for q in ["play", "dump", "fire", "swap", "hand"]:
		var b := Button.new()
		b.text = q
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func(): order(q))
		orders.add_child(b)
		btns[q] = b
		_thing(b, _draw_tile.bind(q))
	for i in range(Rules.FLEET):
		var b := Button.new()
		b.text = "Fire"
		b.visible = false
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func(): shoot(i))
		orders.add_child(b)
		guns.append(b)
		_thing(b, _draw_gun.bind(i))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(fill)
	btns.rules = Look.action_bar(g, "Rules", rules_page, TINT, "", false)
	btns.leave = Look.action_bar(g, "Leave", func(): (leave_page() if m != null and not m.over else close()), TINT, "", false)
	_thing(btns.rules, _draw_book)
	_thing(btns.leave, _draw_key)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	side.add_child(row)
	for b in [btns.rules, btns.leave]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)

## A button that is a thing on the table: it draws itself, in the table's own
## measures, and its words with it.
func _thing(b: Button, draw_: Callable):
	b.set_meta("words", b.text)
	b.text = ""
	for q in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(q, StyleBoxEmpty.new())
	b.draw.connect(func():
		var hot := b.is_hovered() or b.has_focus()
		draw_.call(b, b.size / k, hot, 1.5 if b.button_pressed else 0.0))
	b.button_down.connect(b.queue_redraw)
	b.button_up.connect(b.queue_redraw)

func _on(b: Control, at: Vector2, turn := 0.0):
	b.draw_set_transform(at * k, turn, Vector2(k, k))

func _tag(b: Control, text: String, at: Vector2, w: float, px: float, tint: Color, align := HORIZONTAL_ALIGNMENT_CENTER):
	b.draw_set_transform(Vector2.ZERO)
	b.draw_string(Look.FACE, at * k, text, align, w * k, roundi(px * k), tint)

## An order's tile: its name, and what it is about to do.
func _draw_tile(b: Control, z: Vector2, hot: bool, low: float, what: String):
	if m == null:
		return
	_on(b, Vector2(0, low))
	var on: bool = mode == {"play": ""}.get(what, what) and not b.disabled
	var n := picks.size()
	var t := ["Play", "cards on a ship"]
	match what:
		"dump":
			t = ["Discard" if n == 0 else "Discard %d" % n, "free" if not m.dumped else "costs an order"]
			on = on or (n > 0 and hot)
		"fire":
			var l := ready_().size()
			t = ["Fire", "%d ready" % l if l > 0 else "none ready"]
		"swap":
			t = ["Swap", "%d left" % int(m.swaps[0])]
		"hand":
			t = ["Keep them all" if n == 0 else "Change %d" % n, "start with this hand" if n == 0 else "and draw new ones"]
	var face := Look.col("go") if on else (Color("#3b3240") if not hot else Color("#4c3f4c"))
	Look.slab(b, Rect2(0, 0, z.x, z.y - 5.0), face if not b.disabled else Color("#262534"), 3.0 - low, 11, Color(Look.col("go"), 0.25 if b.disabled else 1.0) if not on else Color(0, 0, 0, 0))
	var ink: Color = Look.col("go_ink") if on else (Look.col("ink") if not b.disabled else Color(Look.col("dim"), 0.6))
	var y := z.y * 0.5 - 2.0 + low
	if z.x < 70.0 and what != "hand":  # a phone's: the picture over the words
		Look.icon(b, ORDER_ICONS[what], Rect2(z.x * 0.5 - 10.5, 0.5, 21.0, 21.0), Look.col("go") if not on else Color("#7a3d1c"), 0.4 if b.disabled else 1.0)
		_tag(b, t[0], Vector2(2, z.y - 14.0 + low), z.x - 4.0, Look.fit(Look.FACE, t[0], z.x - 6.0, 11.5), ink)
		_tag(b, t[1], Vector2(2, z.y - 7.0 + low), z.x - 4.0, Look.fit(Look.FACE, t[1], z.x - 6.0, 7.5, 5.5), Color(ink, 0.85 * ink.a))
		return
	var e := 27.0 if what != "hand" else 0.0
	if e > 0.0:
		Look.icon(b, ORDER_ICONS[what], Rect2(3.0, (z.y - 5.0 - e) * 0.5, e, e), Look.col("go") if not on else Color("#7a3d1c"), 0.4 if b.disabled else 1.0)
	var wide := z.x - e - 7.0
	_tag(b, t[0], Vector2(e + 4.0, y), wide, Look.fit(Look.FACE, t[0], wide - 2.0, 13.5), ink)
	_tag(b, t[1], Vector2(e + 4.0, y + 11.5), wide, Look.fit(Look.FACE, t[1], wide - 2.0, 8.5, 6.0), Color(ink, 0.85 * ink.a))

## The Fire button on a ship that can.
func _draw_gun(b: Control, z: Vector2, hot: bool, low: float, i: int):
	if m == null or i >= m.fleets[0].size() or m.fleets[0][i] == null:
		return
	_on(b, Vector2(0, low))
	var sinks: bool = m.fleets[0][i].beats(m.fleets[1][i])
	Look.plate(b, Rect2(-3, -3, z.x + 6, z.y + 3), Color(Look.col("go"), 0.22 + 0.12 * sin(t * 5.0)), Color(0, 0, 0, 0), 0, 13)
	Look.slab(b, Rect2(0, 0, z.x, z.y - 5.0), Look.col("go").lightened(0.2 if hot else 0.0), 3.0 - low, 11, Color("#fff0d0"))
	_tag(b, "Sink it" if sinks else ("Fire" if aim == i else "Take aim"), Vector2(0, z.y * 0.5 + 3.0 + low), z.x, 14, Look.col("go_ink"))

static func _oval(p: Vector2, a: float, c: float) -> PackedVector2Array:
	var l := PackedVector2Array()
	for i in range(25):
		l.append(p + Vector2(cos(i * TAU / 24.0) * a, sin(i * TAU / 24.0) * c))
	return l

## The rule book.
func _draw_book(b: Control, z: Vector2, hot: bool, low: float):
	_on(b, Vector2(0, low), -0.03)
	Look.slab(b, Rect2(3, 1, z.x - 6.0, z.y - 6.0), Color("#35507a").lightened(0.12 if hot else 0.0), 3.0 - low, 5)
	Look.plate(b, Rect2(3, 1, 7, z.y - 6.0), Color("#22365a"), Color(0, 0, 0, 0), 0, 4)
	b.draw_line(Vector2(14, z.y - 13.0), Vector2(z.x - 8.0, z.y - 13.0), Color(1, 0.85, 0.6, 0.5), 1.0)
	_tag(b, str(b.get_meta("words")), Vector2(10, z.y * 0.5 + 1.0 + low), z.x - 14.0, 11, Color("#ffe6bd"))

## Your cabin key: take it and go.
func _draw_key(b: Control, z: Vector2, hot: bool, low: float):
	_on(b, Vector2(0, low), 0.025)
	Look.slab(b, Rect2(2, 1, z.x - 5.0, z.y - 6.0), Color("#8d6a3e").lightened(0.12 if hot else 0.0), 3.0 - low, 13)
	b.draw_circle(Vector2(12, (z.y - 4.0) * 0.5), 3.4, Color("#141a28"))
	b.draw_arc(Vector2(12, (z.y - 4.0) * 0.5), 4.4, 0, TAU, 20, Color("#d9b47c"), 1.2, true)
	_tag(b, str(b.get_meta("words")), Vector2(17, z.y * 0.5 + 2.0 + low), z.x - 22.0, 11, Color("#fff0d6"))

## Everything that is written, and which buttons there are.
func _words():
	side.visible = m != null
	orders.visible = m != null and over_ == null
	if m == null:
		felt.queue_redraw()
		return
	var mine := my_move()
	var none := mine and stuck()
	btns.skip.visible = show_i >= 0 and not ended
	btns.skip.text = "Faster" if fast == 1.0 else "Skip"
	btns.take.visible = mine and draft != null and draft.chosen >= 0
	btns.done.visible = mine and mode != "hand" and lesson_done() and m.can_pass()
	var play: bool = m.opening == 0 and draft == null and not m.over and show_i < 0
	for q in ["play", "dump", "fire", "swap"]:
		btns[q].visible = play
	btns.hand.visible = mine and mode == "hand"
	btns.play.disabled = not mine or none
	btns.dump.disabled = not mine or m.hands[0].is_empty() or not (lesson == null or lesson.shows("dump"))
	btns.fire.disabled = ready_().is_empty()
	btns.swap.disabled = not mine or not lesson_done() or m.switches(0).is_empty()
	var l := ready_()
	for i in range(guns.size()):
		guns[i].visible = l.has(i)
	for q in orders.get_children():
		q.queue_redraw()
	_side_size()
	felt.queue_redraw()

func lesson_done() -> bool:
	return lesson == null or lesson.step().is_empty()

## The line in the corner by your hand: [large, small].
func words() -> Array:
	if m == null:
		return ["", ""]
	if lesson != null and lesson.words().size() > 0:
		return lesson.words()
	if draft != null and note_t <= 0.0:
		return draft.words()
	if show_i >= 0:
		return ["Showdown", "The battles still open are decided."]
	if note_t > 0.0:
		return ["", note]
	if m.turn == 1 and not m.over:
		if m.opening > 0:
			return ["First hands", "%s looks at theirs." % who_name()]
		return ["%s's turn" % who_name(), "%d cards in hand" % m.hands[1].size()]
	if m.over:
		return ["Showdown", ""]
	match mode:
		"hand": return ["Your first hand", "Tap the cards you want to change, or keep them all."]
		"dump": return ["Discard", "Tap the cards to throw away, then Discard." + ("" if not m.dumped else " This one costs an order.")]
		"swap": return ["Swap", "Tap one of your ships." if swap_a < 0 else "Now the ship it changes places with."]
		"fire": return ["Take aim", "Tap the card of theirs to shoot off, then Fire."] if aim >= 0 else ["Fire", "Tap Fire on the ship you want."]
	var head: String = "%d orders" % m.orders if m.orders > 1 else "One order left"
	if stuck() and picks.is_empty():
		return [head, "No card fits. %s" % ("Fire, or discard some." if not ready_().is_empty() else ("Discard some." if not m.hands[0].is_empty() else "End your turn."))]
	if not picks.is_empty():
		var more: bool = m.hands[0].any(func(c): return not picks.has(c) and c % 13 == picks[0] % 13)
		return ["%s" % ("Worth %d" % picks.reduce(func(a, c): return a + c % 13 + 2, 0)), "Tap a ship, or Discard." + (" Your other %s can go with it: tap that too." % ["2", "3", "4", "5", "6", "7", "8", "9", "10", "jack", "queen", "king", "ace"][picks[0] % 13] if more else "")]
	return [head, ("Pick a card, or another order." if m.can_go(1) else "They can do no more. Play on.") if not m.final() else "Last cards: play them well."]

# ------------------------------------------------------------ drawing

static var _glow: GradientTexture2D
static func glow_tex() -> GradientTexture2D:
	if _glow == null:
		_glow = GradientTexture2D.new()
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 64
		_glow.height = 64
		var gr := Gradient.new()
		gr.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		_glow.gradient = gr
	return _glow

func _draw_table():
	var c := felt
	var w := board_w()
	var f: Font = Look.FACE
	if m == null:
		return
	var n: int = maxi(views[0].size(), 1)
	if draft != null:
		draft.draw(c)
	for i in range(n if draft == null else 0):               # where the ships lie
		var a := lane_x(i, n, 1.0)
		var b := lane_x(i, n)
		var top := far_y() + sh * (1.0 - AWAY) - 4.0
		var low := near_y() + sh + 5.0
		var pts := PackedVector2Array([Vector2(a.x - 4, top), Vector2(a.x + a.y + 4, top), Vector2(b.x + b.y + 4, low), Vector2(b.x - 4, low)])
		c.draw_colored_polygon(pts, Color(0, 0, 0, 0.17))
		pts.append(pts[0])
		c.draw_polyline(pts, Color(Color(Look.felt(table.album.chosen("felt"))[3]), 0.55), 1.1, true)
	_draw_name(c, f)
	var pa := pack_at()
	Look.tray(c, Rect2(pa + Vector2(-5, 4), Vector2(116, 81)), 11)
	Card.ink(c, f, pa + Vector2(0, 96), "%d left" % m.pack.size(), HORIZONTAL_ALIGNMENT_CENTER, 48, 8.5, Style.BAD if m.pack.size() <= 5 else (Style.WARN if m.pack.size() <= 10 else Look.col("dim")), k)
	Card.ink(c, f, pa + Vector2(58, 96), "%d out" % (m.bin[0].size() + m.bin[1].size() + m.wreck.size()), HORIZONTAL_ALIGNMENT_CENTER, 48, 8.5, Look.col("dim"), k)
	_draw_lamps(c, f)
	var l := words()
	var ww := (w - 350.0) * 0.5 - 14.0
	var y := hand_y() + 14.0
	if l[0] != "" or l[1] != "":     # a slip of paper
		var h := 27.0 + (f.get_multiline_string_size(l[1], HORIZONTAL_ALIGNMENT_LEFT, (ww - 14.0) * k, roundi(8.5 * k)).y / k if l[1] != "" else -4.0)
		c.draw_set_transform(Vector2(11, y - 12.0), -0.02)
		Look.plate(c, Rect2(1, 3, ww + 2.0, h), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0, 5)
		Look.plate(c, Rect2(0, 0, ww + 2.0, h), Color("#efe3cb"), Color("#fff8e6"), 1, 5)
		c.draw_set_transform(Vector2.ZERO)
		var coins: bool = my_move() and draft == null and mode != "hand"
		if coins:                    # an order each
			for i in range(Rules.ORDERS):
				Look.chip(c, Vector2(ww + 3.0 - i * 15.0, y - 2.0), Color("#d9a441") if i < m.orders else Color("#8d8371"), 6.5)
		var px := Look.fit(f, l[0], ww - (14.0 if not coins else 44.0), 13.5)
		Card.ink(c, f, Vector2(19, y + 3.0), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#7a3d1c"), k)
		Card.ink(c, f, Vector2(19, y + 14.0), l[1], HORIZONTAL_ALIGNMENT_LEFT, ww - 14.0, 8.5, Color("#a3301c") if note_t > 0.0 else Color("#3d3022"), k)
	if show_i >= 0 and not ended:
		for q in [[-1.0, score[0], MINE, "You"], [1.0, score[1], THEIRS, str(People.who(who).name)]]:
			Look.shout(c, Vector2(w * 0.5 - 80.0 + q[0] * 70.0, y + 34.0), str(q[1]), HORIZONTAL_ALIGNMENT_CENTER, 160, 48, q[2], k, Vector2.ZERO, 8)
			Card.ink(c, f, Vector2(w * 0.5 - 80.0 + q[0] * 70.0, y + 52.0), q[3], HORIZONTAL_ALIGNMENT_CENTER, 160, 8, Color(1, 1, 1, 0.85), k)
	if cup_match and not ended and not table.cup.cur().is_empty():      # a brass plate in the table's edge
		var kind: Dictionary = table.cup.kind()
		var q := Rect2(fits.x - SIDE_W + 5.0, fits.y - 92.0, 116.0, 34.0)
		Look.slab(c, q, Color("#8a6430"), 1.5, 7, Color("#d9ac5c"))
		Card.ink(c, f, q.position + Vector2(0, 14), str(kind.name), HORIZONTAL_ALIGNMENT_CENTER, q.size.x, Look.fit(f, str(kind.name), q.size.x - 12.0, 11.0), Color("#fff0cf"), k)
		Card.ink(c, f, q.position + Vector2(0, 27), table.cup.round_name(table.cup.round_now()), HORIZONTAL_ALIGNMENT_CENTER, q.size.x, 9, Color("#f2d9a4"), k)
	var stake := int(table.st().stake)
	if stake > 0 and lesson == null:  # what is played for, in the middle of the table's edge
		var p := Vector2(fits.x - SIDE_W + 63.0, fits.y - 92.0)
		for e in [[-15.0, 4], [13.0, 3], [0.0, 6]]:
			for i in range(e[1]):
				Look.chip(c, p + Vector2(e[0], (8.0 if e[0] == 0.0 else 0.0) - i * 3.2), Color("#d9a441") if e[0] == 0.0 else Color("#4f8f86"), 11.0)
		Card.ink(c, f, p + Vector2(-45, 30), "%d cr each" % stake, HORIZONTAL_ALIGNMENT_CENTER, 90, 8.5, Look.col("head"), k)

## The other player's name card, stood on the far side.
func _draw_name(c: Control, f: Font):
	var o: Dictionary = People.who(who)
	var r := Rect2(fits.x - SIDE_W + 3.0, 10.0, SIDE_W - 14.0, 48.0)
	Look.slab(c, r, Color("#e9dcc3"), 2.5, 8)
	var face := int(o.face)
	var q := Rect2(r.position + Vector2(4, 4), Vector2(40, 40))
	c.draw_texture_rect_region(Card.ART, q, Rect2((face % 13) * Card.W + 17, (face / 13) * (Card.H + Card.SIDE) + 30, 42, 42))
	Look.corners(c, q, Color("#e9dcc3"), 7.0)
	var w := r.size.x - 54.0
	Card.ink(c, f, r.position + Vector2(49, 20), str(o.name), HORIZONTAL_ALIGNMENT_LEFT, -1, Look.fit(f, str(o.name), w, 10.5), Color("#3a2a1c"), k)
	Card.ink(c, f, r.position + Vector2(49, 33), AI.LEVELS[o.level].name if lesson == null else "Teaching you", HORIZONTAL_ALIGNMENT_LEFT, -1, 8.5, Color("#8a5a34"), k)

## Lamps let into the table: one lights for every ship you sink, three win.
## Beside them each fleet's power, which counts when battles are level.
func _draw_lamps(c: Control, f: Font):
	var pw: Array = m.result().power
	var x := fits.x - SIDE_W + 4.0
	var y := pack_at().y + 104.0
	Look.tray(c, Rect2(x, y, SIDE_W - 16.0, 50.0), 10)
	Card.ink(c, f, Vector2(x + 8.0, y + 10.5), "Sunk", HORIZONTAL_ALIGNMENT_LEFT, -1, 7.5, Look.col("dim"), k)
	Card.ink(c, f, Vector2(x + 58.0, y + 10.5), "Power", HORIZONTAL_ALIGNMENT_RIGHT, 50, 7.5, Look.col("dim"), k)
	for p in [1, 0]:
		var yy := y + (21.0 if p == 1 else 38.5)
		var tint := Look.col("mine") if p == 0 else Look.col("theirs")
		for i in range(3):
			var at := Vector2(x + 13.0 + i * 17.0, yy)
			var on: bool = m.sunk(p) > i
			if on:
				c.draw_texture_rect(glow_tex(), Rect2(at - Vector2(15, 15), Vector2(30, 30)), false, Color(tint, 0.55))
			c.draw_circle(at, 6.6, Color("#5a4a38"), true, -1.0, true)
			c.draw_circle(at, 5.2, tint if on else tint.darkened(0.78), true, -1.0, true)
			c.draw_circle(at + Vector2(-1.5, -1.8), 1.3, Color(1, 1, 1, 0.8 if on else 0.18), true, -1.0, true)
		Card.ink(c, f, Vector2(x + 58.0, yy + 4.0), "%d" % pw[p], HORIZONTAL_ALIGNMENT_RIGHT, 50, 12, tint.lightened(0.25), k)

func _bubble(c: Control, f: Font):
	var tw := f.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 20.0
	var r := Rect2(board_w() - tw - 2.0, 12.0, tw, 20.0)
	Look.plate(c, Rect2(r.position + Vector2(0, 3), r.size), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0, 10)
	c.draw_colored_polygon(PackedVector2Array([Vector2(r.end.x - 3, 17), Vector2(r.end.x + 9, 24), Vector2(r.end.x - 3, 27)]), Color("#f1e6d2"))
	Look.plate(c, r, Color("#f1e6d2"), Color(0, 0, 0, 0), 0, 10)
	Card.ink(c, f, r.position + Vector2(10, 13.5), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#33291f"), k)

## Between the rows: both powers, and who leads by how much.
func _draw_clash():
	if m == null:
		return
	var n: int = views[0].size()
	for i in range(n):
		if i >= shown[0].size():
			break
		var x := lane_x(i, n, 0.5)
		var mid := x.x + x.y * 0.5
		var y := strip_y() + 1.0
		var a: Rules.Ship = m.fleets[0][i]
		var b: Rules.Ship = m.fleets[1][i]
		var d := Rules.edge(a, b)
		var next := -1
		var nd := d
		var full := false
		if not picks.is_empty() and mode == "" and my_move() and picks.all(func(c): return c % 13 == picks[0] % 13) and a.takes(picks):
			var q := a.copy()
			full = q.lay(picks, b)
			next = q.power()
			nd = Rules.edge(q, b)
		var mine_ := Look.col("mine")
		var theirs_ := Look.col("theirs")
		if a.done != 0:
			continue
		if show_i == i:
			Look.plate(clash, Rect2(x.x, y, x.y, STRIP - 5.0), Color(Look.col("go"), 0.18 + 0.08 * sin(t * 14.0)), Color(0, 0, 0, 0), 0, 10)
		for q in [[d < 0.0, theirs_, roundi(shown[1][i]), -10.5], [d > 0.0, mine_, roundi(shown[0][i]), 10.5]]:
			if not q[0]:
				_token(Vector2(mid, y + 20.0 + q[3]), q[1], q[2], false, d == 0.0)
		for q in [[d < 0.0, theirs_, roundi(shown[1][i]), -10.5], [d > 0.0, mine_, roundi(shown[0][i]), 10.5]]:
			if q[0]:
				_token(Vector2(mid, y + 20.0 + q[3]), q[1], q[2], true, false)
		if next >= 0:                # what your cards would make of it
			Look.shout(clash, Vector2(mid + 30.0, y + 34.0), "%d?" % next, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Look.col("head"), k)
			if full:                 # it will fire: what comes of that
				Look.shout(clash, Vector2(x.x, y + 34.0), "can sink" if nd > 0.0 else "can fire", HORIZONTAL_ALIGNMENT_RIGHT, x.y * 0.5 - 27.0, 10, Look.col("go") if nd > 0.0 else Look.col("head"), k)
			elif (d > 0.0) != (nd > 0.0):
				Look.shout(clash, Vector2(x.x, y + 33.0), "takes it" if x.y > 118.0 else "leads", HORIZONTAL_ALIGNMENT_RIGHT, x.y * 0.5 - 30.0, 9.5, mine_.lightened(0.25), k)
		elif d != 0.0:
			Look.shout(clash, Vector2(mid + 30.0, y + (34.0 if d > 0.0 else 13.0)), "+%d" % int(absf(d)) if absf(d) >= 1.0 else "tie", HORIZONTAL_ALIGNMENT_LEFT, -1, 9.5, (mine_ if d > 0.0 else theirs_).lightened(0.3), k)

## A ship's power on a counter; the one that leads is lit.
func _token(p: Vector2, tint: Color, n: int, lead: bool, even: bool):
	var q := Vector2(46, 17)
	var r := Rect2(p - q * 0.5, q)
	if lead:
		Look.plate(clash, r.grow(3), Color(tint, 0.16), Color(0, 0, 0, 0), 0, 11)
	Look.slab(clash, r, Color("#1b2233").lerp(tint, 0.42 if lead else 0.1), 2.4, 8, Color(tint, 0.95 if lead else 0.35))
	Card.ink(clash, Look.FACE, Vector2(r.position.x, p.y + 5.5), str(n), HORIZONTAL_ALIGNMENT_CENTER, q.x, 15.5, tint.lightened(0.55) if lead else (Look.col("ink") if even else Look.col("dim")), k)

func _draw_fx():
	var f: Font = Look.FACE
	if say_t > 0.0 and say != "" and m != null and over_ == null:
		_bubble(fx, f)
	if aim >= 0 and my_move() and over_ == null:
		var v = views[1][aim]
		for e in m.fleets[1][aim].held:
			var p: Vector2 = v.to + v.slot(e[0] / 13, v.goal).get_center()
			var on: bool = int(e[0]) == aim_c
			fx.draw_arc(p, 17.0, 0, TAU, 40, Color(0, 0, 0, 0.55), 4.0, true)
			fx.draw_arc(p, 17.0, 0, TAU, 40, Color(Look.col("go"), 1.0 if on else 0.55), 2.2 if on else 1.2, true)
			if on:
				for i in range(4):
					var d := Vector2.from_angle(i * PI * 0.5)
					fx.draw_line(p + d * 13.0, p + d * 23.0, Look.col("go"), 2.0, true)
	for e in bolts:
		if e.t < 0.0:
			continue
		var far: float = clampf(e.t / FLY, 0.0, 1.0)
		var p: Vector2 = e.a.lerp(e.b, far)
		if far < 1.0:
			var dir: Vector2 = (e.b - e.a).normalized()
			fx.draw_line(p - dir * 46.0, p - dir * 8.0, Color(e.col, 0.35), 7.0)
			fx.draw_line(p - dir * 30.0, p - dir * 8.0, Color(1.0, 0.9, 0.7, 0.8), 2.5)
			fx.draw_set_transform(p, dir.angle() + 0.96)      # the picture points up and to the right
			Look.icon(fx, "missile", Rect2(-14, -14, 28, 28), e.col)
			fx.draw_set_transform(Vector2.ZERO)
		else:
			var q: float = (e.t - FLY) / 0.14
			fx.draw_texture_rect(glow_tex(), Rect2(p - Vector2(22, 22) * (0.6 + q), Vector2(44, 44) * (0.6 + q)), false, Color(1.0, 0.75, 0.4, 1.0 - q))
			for i in range(5):
				var o := Vector2.from_angle(i * 1.26 + e.a.x) * 20.0 * q
				fx.draw_rect(Rect2((p + o).round(), Vector2(2, 2)), Color(1, 0.9, 0.6, 1.0 - q))
	for e in pops:
		if e.t < 0.0:
			continue
		if e.has("big"):
			var a: float = clampf(e.t * 5.0, 0.0, 1.0) * clampf((2.4 - e.t) * 3.0, 0.0, 1.0)
			var h := 46.0
			fx.draw_rect(Rect2(4, e.p.y - h * 0.5, board_w(), h), Color(0.04, 0.05, 0.08, 0.92 * a))
			fx.draw_rect(Rect2(4, e.p.y - h * 0.5, board_w(), 1), Color(e.col, a))
			fx.draw_rect(Rect2(4, e.p.y + h * 0.5, board_w(), 1), Color(e.col, a))
			Card.ink(fx, f, Vector2(0, e.p.y + (2 if e.sub != "" else 11)), e.text, HORIZONTAL_ALIGNMENT_CENTER, board_w(), 24, Color(e.col, a), k)
			if e.sub != "":
				Card.ink(fx, f, Vector2(0, e.p.y + 16), e.sub, HORIZONTAL_ALIGNMENT_CENTER, board_w(), 8, Color(1, 1, 1, a), k)
			continue
		var al: float = clampf((1.2 - e.t) * 3.0, 0.0, 1.0)
		var at: Vector2 = e.p - Vector2(50, 14.0 * (1.0 - pow(1.0 - minf(e.t, 1.0), 3.0)))
		Card.ink(fx, f, at, e.text, HORIZONTAL_ALIGNMENT_CENTER, 100, 16, Color(e.col, al), k, Vector2.ZERO, 6)

func _exit_tree():
	Notch.ask(false)

func _input(e: InputEvent):
	if e is InputEventMouse:
		pointer = stage.make_input_local(e).position

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		get_viewport().set_input_as_handled()
		if not mode in ["", "hand"] or not picks.is_empty():
			cancel()
		elif over_ != null and m != null and not ended:
			done_page()
		elif m != null and not m.over:
			leave_page()
		else:
			close()
	elif e is InputEventKey and e.pressed and not e.echo and my_move() and e.keycode >= KEY_1 and e.keycode <= KEY_7:
		var i: int = e.keycode - KEY_1   # a card, or with cards held up a ship
		get_viewport().set_input_as_handled()
		if draft != null:
			return
		if picks.is_empty() or mode in ["dump", "hand"]:
			var l := hand_order(0)
			if i < l.size():
				tap(l[i])
		elif i < views[0].size():
			play_on(i)

func close():
	if is_queued_for_deletion():
		return
	ai.stop()
	ShipArt.clear()
	Edition.clear()
	closed.emit()
	queue_free()
