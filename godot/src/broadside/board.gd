extends Control
## The Broadside table on the screen, seen from your seat: all there is lies on
## it. Your ships are the near row, the other player's the far one, and each
## pair facing each other is one battle; a ship's own two cards lie on it, and
## between the rows lie the three open cards all ships share. To the right the
## other player's name card, the pack, the lamps of the ships sunk and the rule
## book; beside your hand what you can do now, and under each ship of yours its
## bet while there is raising. Tap a card, then a ship; or drag
## it there. A ship tapped by itself shows its special move. See table.gd for the
## save, rules.gd for the rules. Everything shown comes from the match; the only
## thing kept back is what a player may not see.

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
const FLY := 0.26                # s a missile takes to cross
const AWAY := 0.92               # the size of the far side's ships, for yours
const STRIP := 74.0              # between the two rows
const BET := 24.0                # under your ships: raise, stay or fold
const OPEN := Vector2(44, 65)    # an open card there
const PAUSE := 0.7               # s the other player takes at least
const BATTLE := 1.45             # s a battle takes when the cards turn over, and more for each hit
const FX := {"gun": "Big gun", "devour": "Devour", "wide": "Broadside"}

var g
var room
var table                        # table.gd
var m: Rules                     # the match, or null before one
var ai := AI.new()
var who := "pip"
var host := ""                   # who sits here; nobody: you ask anyone to your own table
var hosts: Array = []            # everybody here you can play (group.gd)
var at_cup := false              # this is the table a cup is played at
var cup_match := false           # the match under way is one of the cup (cup.gd)
var felt: Control
var ships: Control
var strip: Control               # between the rows
var hand_: Control               # the cards
var fx: Control
var side: VBoxContainer
var over_: Control               # a page on top: setup, a ship, the rules, the end
var cards: Array = []            # a Card a card
var views: Array = [[], []]      # ShipView by player and lane
var picks: Array = []            # the cards you hold up: to discard, or the one to lay
var pend: Array = []             # by lane: the card you have put there this turn, or -1
var bets: Array = []             # the lanes you raise, or of those they raised the ones you fold
var aiming := -1                 # the ship of yours whose move wants a target
var orders: Control              # the tiles beside the hand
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
var news := ""                   # their last move, in words
var note := ""                   # why something can't be done
var note_t := 0.0
var drag := {}                   # {card, at, on}
var shows: Array = []            # the battles of this round, still to turn over
var open_: Array = []            # the lanes whose cards have turned over
var show_t := 0.0
var fast := 1.0
var ended := false
var paid := 0
var draft = null                 # draft.gd while the ships are picked
var lesson = null                # lesson.gd while the tutorial runs
var labels := {}
var btns := {}
var t := 0.0
var bolts: Array = []            # {a, b, t, col}
var pops: Array = []             # {p, text, col, t}

func _init(game, r, host_ := "", hosts_ := []):
	g = game
	room = r
	table = g.broadside
	host = host_
	hosts = hosts_ if not hosts_.is_empty() else [host_]
	ai.rng.randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Look.skin(g, TINT)
	add_to_group("pad_surface")
	add_to_group("full_panel")       # no Wristlink button on top of it (wristlink.gd FULL)
	cloth = ColorRect.new()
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
	strip = _layer(_draw_strip)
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
	_calm()
	pend = [-1, -1, -1, -1]
	shows = []
	open_ = []
	ended = false
	fast = 1.0
	news = ""
	thinking = false
	bolts = []
	cup_match = lesson == null and table.in_cup()
	ShipArt.load_all(g, (Ships.ids() if m.picking() else (m.fleets[0] + m.fleets[1]).map(func(s): return s.id)).map(func(id): return Ships.card(id)))
	if m.picking():
		draft = Draft.new(self)
		_lay_orders()
		return
	for p in range(2):
		for i in range(Rules.FLEET):
			var v := ShipView.new(g, m.fleets[p][i], p == 1, i)
			v.pressed.connect(func(): tap_ship(v))
			ships.add_child(v)
			views[p].append(v)
			v.position = Vector2(fits.x, 60.0 if p == 1 else size.y * 0.5)
	if m.phase == "done":            # you got up while the cards lay open
		open_ = m.on()

func deal(who_: String, stake: int, seed_ := -1, for_cup := 0):
	who = who_
	m = table.open(who, stake, seed_ if seed_ >= 0 else randi() & 0x7fffffff, for_cup)
	_close_page()
	_seat()
	layout()
	place()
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
	_dealt()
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

## The cards of a new round come from the pack one by one.
func _dealt():
	for i in range(3):
		cards[m.board[i]].wait = 0.15 + i * 0.12
	for p in range(2):
		for i in range(m.hands[p].size()):
			cards[m.hands[p][i]].wait = 0.45 + (i * 2 + p) * 0.05
	wait = 1.2

# ------------------------------------------------------------ the layout

func board_w() -> float:
	return fits.x - SIDE_W - 14.0

func hand_y() -> float:
	return fits.y - Card.FULL.y - 5.0

## Where the slip of paper and the tiles beside the hand begin: lower while there
## is no hand yet.
func desk_y() -> float:
	return hand_y() + (30.0 if draft != null else 0.0)

func far_y() -> float:
	return 18.0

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
	sh = clampf(floorf((hand_y() - 10.0 - BET - STRIP - 4.0 - far_y()) * 0.5), 88.0, 150.0)
	labels.gap.custom_minimum_size.y = 219.0 * k
	_side_size()
	_lay_orders()
	for n in [felt, ships, strip, hand_, fx]:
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

## The tiles for what you can do now: beside the hand, one over the other.
func tray() -> Rect2:
	var x := (board_w() + 340.0) * 0.5 + 11.0
	return Rect2(x, desk_y() + 2.0, minf(board_w() - x - 2.0, 190.0), 88.0)

func _lay_orders():
	var q := tray()
	btns.go.position = q.position * k
	btns.go.size = Vector2(q.size.x, 47.0) * k
	btns.alt.position = (q.position + Vector2(0, 50.0)) * k
	btns.alt.size = Vector2(q.size.x, 38.0) * k
	for i in range(Rules.FLEET):
		var x := lane_x(i, Rules.FLEET)
		btns["bet%d" % i].position = Vector2(x.x + 2.0, near_y() + sh + 5.0) * k
		btns["bet%d" % i].size = Vector2(x.y - 4.0, BET + 1.0) * k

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
	var l: Array = m.hands[p].filter(func(c): return p == 1 or not pend.has(c))
	if p == 0:
		l.sort_custom(func(a, b): return a % 13 * 4 + a / 13 < b % 13 * 4 + b / 13)
	return l

## The cards behind a ship as they lie: its two, yours of this turn too, and
## what it hatched.
func behind(p: int, lane: int) -> Array:
	var l: Array = m.laid[p][lane].duplicate()
	if p == 0 and pend[lane] >= 0:
		l.append(pend[lane])
	return l + m.fleets[p][lane].more

## Where the open cards lie.
func open_at(i: int) -> Vector2:
	return Vector2(board_w() * 0.5 + 3.0 + (i - 1) * (OPEN.x + 7.0) - OPEN.x * 0.5, strip_y() + 3.0)

## Do you see this card behind a ship of theirs?
func sees(lane: int, n: int) -> bool:
	return open_.has(lane) or n == 0 or m.spy[0] if m.phase == "done" else m.sees(0, lane, n)

## Every card to its place.
func place(at_once := false):
	var order: Array = []            # back to front
	var full := Card.FULL
	var part := (full * 0.75).round()
	if m == null or m.picking():
		for i in range(52):
			_put(order, i, pack_at() + Vector2(0, 10.0 - i * 0.2), part, false)
	else:
		for i in range(m.pack.size()):
			_put(order, m.pack[-1 - i], pack_at() + Vector2(0, 10.0 - i * 0.2), part, false)
		for p in range(2):
			for i in range(m.gone[p].size()):
				var c: int = m.gone[p][i]
				_put(order, c, pack_at() + Vector2(58.0 + (c * 7 % 5), 10.0 - i * 0.2 + (c * 3 % 4) - (6.0 if p == 1 else 0.0)), part, false)
		for c in m.lost:
			_put(order, c, pack_at() + Vector2(58.0 + (c * 7 % 5), 3.0), part, true)
		for i in range(3):
			_put(order, m.board[i], open_at(i), OPEN, true, my_move() and aim_at() == "board")
		for p in range(2):
			for i in range(Rules.FLEET):
				var v = views[p][i]
				var x := lane_x(i, Rules.FLEET, p)
				v.lane = i
				v.goal = Vector2(x.y, sh if p == 0 else roundf(sh * AWAY))
				v.k = k
				v.to = Vector2(x.x, near_y() if p == 0 else far_y() + sh - v.goal.y)
				if at_once:
					v.position = v.to
					v.size = v.goal
				if m.fleets[p][i].hull > 0 or m.phase == "done":
					var l := behind(p, i)
					for j in range(l.size()):
						var r: Rect2 = v.slot(j, l.size(), v.goal)
						var mine: bool = p == 0 and pend[i] == l[j]
						var face: bool = p == 0 or sees(i, j) or j >= m.laid[1][i].size()
						_put(order, l[j], v.to + r.position, r.size, face, mine and can_hold() and aiming < 0, m.folds.has(i))
		for p in [1, 0]:
			var l := hand_order(p)
			var step := minf(full.x + 5.0, (326.0 - full.x) / maxf(l.size() - 1, 1)) if p == 0 else 26.0
			var x0 := (board_w() - step * (l.size() - 1) - full.x) * 0.5
			var can: bool = can_hold() and p == 0 and aiming < 0
			for i in range(l.size()):
				var c: int = l[i]
				var up: bool = picks.has(c)
				var y := hand_y() - (13.0 if up else 0.0) if p == 0 else -full.y + 13.0
				var from_mid := i - (l.size() - 1) * 0.5
				var lean := from_mid * (0.018 if p == 0 else -0.02)
				y += from_mid * from_mid * (0.4 if p == 0 else -0.4)
				_put(order, c, Vector2(x0 + step * i, y), full, p == 0, can, p == 0 and not can and my_move() and not up, up)
				cards[c].lean = 0.0 if up else lean
	for i in range(order.size()):
		hand_.move_child(cards[order[i]], i)
	if at_once:
		for c in cards:
			c.snap()
	if draft != null:
		draft.place(at_once)
	_moods()
	strip.queue_redraw()

func _put(order: Array, c: int, to: Vector2, big: Vector2, face: bool, can := false, dull := false, pick := false):
	var n = cards[c]
	n.to = to.round()
	n.goal = big
	n.lean = 0.0
	n.show_as(face, can, dull, pick)
	order.append(c)

func my_move() -> bool:
	return m != null and not m.over and m.turn == 0 and wait <= 0.0 and shows.is_empty() and over_ == null

## What you are doing with your cards now: "change" (discarding), "lay", or "".
func doing() -> String:
	if m == null or not m.phase in ["first", "second"] or m.turn != 0:
		return ""
	return "lay" if m.changed or m.late else "change"

func can_hold() -> bool:
	return my_move() and doing() != ""

## Has every ship of yours its card for this turn?
func full() -> bool:
	return m.on().all(func(i): return pend[i] >= 0)

## The kind of target the move that is being aimed wants.
func aim_at() -> String:
	return str(Ships.CARDS[m.fleets[0][aiming].id].aim) if aiming >= 0 else ""

func _calm():
	picks = []
	bets = []
	aiming = -1

## What each ship card says and how it is lit.
func _moods():
	if m == null or m.picking() or views[0].is_empty():
		return
	var live: Array = m.live()
	var on_: Array = m.on()
	for p in range(2):
		for i in range(Rules.FLEET):
			var v = views[p][i]
			var s: Rules.Ship = m.fleets[p][i]
			var l := behind(p, i)
			var known: bool = l.size() >= 2 and (p == 0 or (sees(i, 0) and sees(i, 1)))
			v.kind = Rules.KINDS[Rules.kind_of(m.score_of(p, i, l.slice(0, 2)))] if known and (live.has(i) or m.phase == "done") else ""
			v.tag = "Folded" if m.folds.get(i, -1) == p else ("%d hits" % m.stake(i) if m.stake(i) > 1 and FX.get(s.fx, "") == "" and on_.has(i) else str(FX.get(s.fx, "")))
			v.ready_ = p == 0 and my_move() and m.can_move(0, i)
			if shows.is_empty():
				v.hull = s.hull
				v.dead = s.hull <= 0
			var mood := ""
			if my_move():
				if aiming >= 0:
					var on: bool = aim_at() == ("mine" if p == 0 else "foe") and m.aims(0, aiming).has(i)
					mood = "can" if on or (p == 0 and i == aiming) else "no"
				elif p == 0 and doing() == "lay" and picks.size() == 1:
					mood = "can" if on_.has(i) and pend[i] < 0 else "no"
				elif p == 0 and bets.has(i):
					mood = "can" if m.phase == "raise" else "no"
			v.set_mood(mood)
			v.queue_redraw()

# ------------------------------------------------------------ choosing

func tap(c: int):
	if not my_move():
		return
	note_t = 0.0
	if aiming >= 0:
		if aim_at() == "board" and m.board.has(c):
			special(aiming, m.board.find(c))
		return
	match doing():
		"change":
			if picks.has(c):
				picks.erase(c)
			elif picks.size() >= Rules.LIMIT:
				tell("%d at most. Tap one of them to keep it." % Rules.LIMIT)
				g.audio.play("dry", Vector2.ZERO)
				return
			else:
				picks.append(c)
		"lay":
			var i := pend.find(c)
			if i >= 0:                 # back to your hand, or for the one you hold
				pend[i] = picks[0] if picks.size() == 1 else -1
				picks = []
			else:
				picks = [] if picks.has(c) else [c]
		_: return
	g.audio.play("tick", Vector2.ZERO)
	place()
	_words()

func tap_ship(v):
	if m == null or not shows.is_empty():
		return
	if my_move() and aiming >= 0:
		if (aim_at() == ("foe" if v.foe else "mine")) and m.aims(0, aiming).has(v.lane):
			special(aiming, v.lane)
		else:
			cancel()
		return
	if not v.foe and doing() == "lay" and my_move() and picks.size() == 1:
		put(v.lane, picks[0])
		return
	inspect(v)

## Can you bet on this battle now: raise it, or stay or fold?
func can_bet(i: int) -> bool:
	return my_move() and aiming < 0 and (m.can_raise(i) or m.asked.has(i))

func bet(i: int):
	if not can_bet(i):
		return
	if bets.has(i): bets.erase(i)
	else: bets.append(i)
	g.audio.play("tick", Vector2.ZERO)
	place()
	_words()

## A card of yours goes behind a ship.
func put(i: int, c: int):
	if not m.on().has(i):
		tell(("%s's battle is folded." if m.folds.has(i) else "%s has nobody to fight.") % _nm(i))
		g.audio.play("dry", Vector2.ZERO)
		return
	var from := pend.find(c)
	if from >= 0:                    # from one ship to another: they trade
		pend[from] = pend[i]
	elif pend[i] >= 0:
		tell("%s has its card. Tap that card to take it back." % _nm(i))
		g.audio.play("dry", Vector2.ZERO)
		return
	pend[i] = c
	picks = []
	g.audio.play("place", Vector2.ZERO)
	place()
	_words()

func _nm(i: int, p := 0) -> String:
	return str(Ships.CARDS[m.fleets[p][i].id].name)

func who_name() -> String:
	return str(People.who(who).name).get_slice(" ", 0 if who != "halloran" else 1)

func tell(x: String):
	note = x
	note_t = 3.5
	_words()

## What the two tiles beside your hand say and do now: [[words, small, call], the same or nothing].
func acts() -> Array:
	if m == null or not my_move():
		return [[], []]
	if aiming >= 0:
		return [[], ["Never mind", "", cancel]]
	if m.picking():
		return [draft.act(), []]
	match doing():
		"change":
			return [["Keep them all", "", _change] if picks.is_empty() else ["Discard %d" % picks.size(), "and draw new ones", _change], []]
		"lay":
			return [["Done", "show them your cards" if m.phase == "first" else "face down", _lay] if full() else [], ["Fill for me", "", fill]]
	match m.phase:
		"raise":
			if bets.is_empty():
				return [["Don't raise", "or tap the ones you like", _bet], []]
			return [["Raise %d battle%s" % [bets.size(), "s" if bets.size() > 1 else ""], "one more hit for the loser", _bet], []]
		"answer":
			if bets.is_empty():
				return [["Stay in", "or tap one to fold it", _bet], []]
			return [["Fold %d" % bets.size(), ("one hit" if bets.size() == 1 else "one hit each") if bets.size() == m.asked.size() else "and stay in the rest", _bet], []]
		"done": return [["Next round", "", func(): go({"k": "deal"})], []]
	return [[], []]

func _change():
	go({"k": "change", "cards": picks.duplicate()})

func _bet():
	go({"k": "raise", "ships": bets.duplicate()} if m.phase == "raise" else {"k": "answer", "fold": bets.duplicate()})

func _lay():
	var l: Array = m.on().map(func(i): return pend[i])
	pend = [-1, -1, -1, -1]
	go({"k": "lay", "cards": l})

## The computer's idea of where your cards go.
func fill():
	var x := AI.new()
	x.rng.randomize()
	x.think(m.view(0), "veteran")
	x.step(10000000)
	var l: Array = m.on()
	pend = [-1, -1, -1, -1]
	for n in range(l.size()):
		pend[l[n]] = x.best.cards[n]
	picks = []
	g.audio.play("panel", Vector2.ZERO, -6.0)
	place()
	_words()

## The special move of a ship of yours: at once, or after you say at what.
func special(i: int, at := -1):
	if not my_move() or not m.can_move(0, i):
		return
	if m.aims(0, i).size() > 0 and at < 0:
		aiming = i
		picks = []
		place()
		_words()
		return
	aiming = -1
	go({"k": "move", "ship": i, "at": at})

func cancel():
	_let_go()
	_calm()
	place()
	_words()

func _card_input(e: InputEvent, c: int):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			drag = {"card": c, "at": e.global_position, "on": false}
		elif drag.get("on", false):
			_drop(e.global_position)
		else:
			drag = {}                # a click: moving on must not take the card along
	elif e is InputEventMouseMotion and not drag.is_empty() and drag.card == c:
		if not e.button_mask & MOUSE_BUTTON_MASK_LEFT:       # let go where we could not see it
			_let_go()
			place()
			return
		if not drag.on and e.global_position.distance_to(drag.at) > 9.0 * k and my_move() and aiming < 0 and doing() == "lay":
			drag.on = true
			picks = [c]
			place()
			_words()
		if drag.on:
			cards[c].held = true
			cards[c].move_to_front()
			cards[c].size = Card.FULL
			cards[c].position = stage.get_global_transform().affine_inverse() * e.global_position - Card.FULL * Vector2(0.5, 0.65)
			for v in views[0]:
				var h: bool = v.get_global_rect().has_point(e.global_position)
				if h != v.hot:
					v.hot = h
					v.queue_redraw()

## No card is on the pointer any more.
func _let_go():
	for c in cards:
		c.held = false
	drag = {}

func _drop(at: Vector2):
	var c: int = drag.card
	for x in cards:
		x.held = false
	picks = []
	var i := -1
	for v in views[0]:
		if v.get_global_rect().has_point(at):
			i = v.lane
		v.hot = false
		v.queue_redraw()
	if i >= 0:
		put(i, c)
	elif pend.has(c):                # off its ship: back to the hand
		pend[pend.find(c)] = -1
	place()
	_words()
	(func(): drag = {}).call_deferred()

# ------------------------------------------------------------ playing

func go(mv: Dictionary):
	if m == null or not m.play(mv):
		return
	var p := 0
	_calm()
	note_t = 0.0
	thinking = false
	wait = 0.25
	if lesson == null:
		table.st().game = m.save()
	var n := 0
	for e in m.told:
		p = int(e[1]) if e.size() > 1 and e[1] is int else 0
		match str(e[0]):
			"pick":
				wait = 0.5
				if p == 0:
					g.audio.play("slam", Vector2.ZERO, -7.0)
					if e[2] != "":
						draft.got()
						wait = 1.6
				elif e[2] != "":
					_heard("Throws one back")
			"round":
				if draft != null:
					draft.done()
					draft = null
					_seat()
					layout()
				_ranks()
				pend = [-1, -1, -1, -1]
				open_ = []
				news = ""
				_dealt()
				g.audio.play("panel", Vector2.ZERO, -4.0)
			"change":
				for c in e[3]:
					cards[c].wait = 0.25 + n * 0.1
					n += 1
				if p == 1 and not e[2].is_empty():
					_heard("Discards %d" % e[2].size())
				if not e[2].is_empty():
					g.audio.play("panel", Vector2.ZERO, -6.0)
			"lay":
				g.audio.play("slam", Vector2.ZERO, -7.0)
			"open":
				wait = 0.6
			"move": _moved(p, e[2], e[3], e[4], e[5])
			"raise":
				pops.append({"p": _mid(p, e[2]), "text": "Raise!", "col": MINE if p == 0 else THEIRS, "t": -0.1})
				g.audio.play("alert", Vector2.ZERO, -6.0)
				wait = 0.9
				if p == 1:
					speak("big")
			"stay", "fold":
				pops.append({"p": _mid(p, e[2]), "text": "Stays in" if e[0] == "stay" else "Folds", "col": MINE if p == 0 else THEIRS, "t": -0.1})
				g.audio.play("notify", Vector2.ZERO, -6.0)
				wait = 0.9
			"settle":
				shows.append(e[1])
				show_t = -0.5
	place()
	_words()
	if lesson != null:
		lesson.played()

func _mid(p: int, lane: int) -> Vector2:
	return views[p][lane].to + views[p][lane].goal * 0.5

## The ship cards in the order of the ships.
func _ranks():
	for p in range(2):
		var l: Array = []
		for s in m.fleets[p]:
			l.append(views[p].filter(func(v): return v.s.id == s.id)[0])
			l.back().s = s
		views[p] = l

## A special move is made: everybody sees it.
func _moved(p: int, lane: int, at: int, id: String, was: int):
	var from := _mid(p, lane)
	_ranks()
	var col := MINE if p == 0 else THEIRS
	var d: Dictionary = Ships.CARDS[id]
	pops.append({"p": from, "text": str(d.short) + "!", "col": col, "t": -0.1, "icon": str(d.icon)})
	views[p][lane].flash = 0.6
	wait = 0.8
	var card: String = Rules.RANKS[was % 13] if was >= 0 else ""
	match id:
		"flint", "worldbreaker":
			var to: Vector2 = _mid(1 - p, lane) if id == "flint" else open_at(at) + OPEN * 0.5
			for j in range(4):
				bolts.append({"a": from, "b": to + Vector2(j * 5 - 8, 0), "t": -j * 0.06, "col": col})
			g.audio.play("explode", Vector2.ZERO, -7.0)
			wait = 1.1
		_: g.audio.play("slam", Vector2.ZERO, -6.0)
	if p == 1:
		wait = 1.6
		var to := _nm(at, 0 if d.aim == "foe" else 1) if d.aim in ["foe", "mine"] else ""
		news = "Their %s %s." % [d.name, {"mistral": "slips away and trades places with %s" % to, "flint": "blows up your open card", "pirate.flenser": "steals your open card for its own",
			"pirate.grapnel": "drags your %s in front of it" % to, "hunter.headsman": "sees all your face-down cards", "aurelia": "trades its open card for the %s on the table" % card,
			"culverin": "loads the big gun. You can't fold against it", "pirate.gallowglass": "smuggles in another face-down card", "vharr.cradle": "hatches two more cards",
			"worldbreaker": "smashes the %s on the table" % card, "titan.vharr": "devours. Its hand counts one kind better", "claymore": "readies a broadside"}[id]]

## What the other player did that does not show by itself.
func _heard(x: String):
	pops.append({"p": Vector2(board_w() * 0.5, 34.0), "text": x, "col": THEIRS.lightened(0.3), "t": 0.0})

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
	shows = []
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
	if wait > 0.0:
		wait -= dt
		if wait <= 0.0:
			place()
			_words()
		return
	if not shows.is_empty():
		_show(dt)
		return
	if m.over:
		_finish()
		return
	if m.turn == 0 or (over_ != null and lesson == null and not over_.get("peek")):
		return
	if not thinking:
		thinking = true
		thought = 0.0
		var w: Dictionary = People.who(who)
		ai.think(m.view(1), str(w.level), str(w.way))
	thought += dt
	if ai.step(5000 if g.touch else 8000) and thought >= (PAUSE if not m.phase in ["ready", "pick"] else 0.1):
		go(ai.best)

# ------------------------------------------------------------ the cards turn over

## One battle after another: the cards, then the shots, then what is sunk.
func _show(dt: float):
	var was := show_t
	show_t += dt * fast
	var r: Dictionary = shows[0]
	var lane: int = r.lane
	var two := [views[0][lane], views[1][lane]]
	var at := func(x: float) -> bool: return was < x and show_t >= x
	if at.call(0.0):
		news = ""
		if r.folded < 0:
			open_.append(lane)
			g.audio.play("place", Vector2.ZERO)
		for v in two:
			v.glow = 1.0
		place()
		_words()
	if r.folded < 0 and r.who < 0 and at.call(0.8):
		pops.append({"p": Vector2(two[0].to.x + two[0].goal.x * 0.5, strip_y() + STRIP * 0.5), "text": "Level", "col": Style.DIM, "t": 0.0})
	for w in range(2):
		if r.hits[1 - w] == 0:
			continue
		var a = two[w]
		for s in range(r.hits[1 - w] * 3):
			if at.call(0.7 + s * 0.12):
				var x: float = [0.3, 0.6, 0.45][s % 3]
				bolts.append({"a": a.to + a.goal * Vector2(x, 0.45), "b": two[1 - w].to + two[1 - w].goal * Vector2(x, 0.45), "t": 0.0, "col": MINE if w == 0 else THEIRS})
				two[1 - w].hit = 0.8
				two[1 - w].flash = 0.3
				g.audio.play("hit_hull", Vector2.ZERO, -5.0)
		if at.call(0.8 + r.hits[1 - w] * 0.36):
			_struck(1 - w, lane, r.hits[1 - w])
			for i in r.beside:
				bolts.append({"a": a.to + a.goal * 0.45, "b": views[1 - w][i].to + views[1 - w][i].goal * 0.45, "t": 0.0, "col": MINE if w == 0 else THEIRS})
				_struck(1 - w, i, 1)
	if show_t >= BATTLE + 0.45 * maxi(r.hits[0], r.hits[1]):
		for v in two:
			v.glow = 0.0
		shows.pop_front()
		show_t = -0.15
		if shows.is_empty():
			wait = 0.3 if not m.over else 0.8
			if not m.over:
				speak("ahead" if m.sunk(1) > m.sunk(0) else ("behind" if m.sunk(0) > m.sunk(1) else ""))
		place()
		_words()

func _struck(p: int, lane: int, n: int):
	var v = views[p][lane]
	var had: int = v.hull
	v.hull = maxi(0, v.hull - n)
	v.hit = 1.2
	v.flash = 0.6
	var col := THEIRS if p == 0 else MINE
	if v.hull == 0 and had > 0:
		v.dead = true
		v.flash = 1.0
		pops.append({"p": _mid(p, lane), "text": "Sunk!", "col": col, "t": -0.15})
		g.audio.play("explode", Vector2.ZERO, -4.0)
		if p == 0:
			speak("sink")
	else:
		pops.append({"p": _mid(p, lane), "text": "Hit" if n == 1 else "%d hits" % n, "col": col, "t": -0.15})
	felt.queue_redraw()

## Your missiles are quicker, then all at once.
func skip():
	if shows.is_empty():
		return
	if fast == 1.0:
		fast = 2.5
		_words()
		return
	open_ = open_ + shows.filter(func(r): return r.folded < 0).map(func(r): return r.lane)
	shows = []
	for v in views[0] + views[1]:
		v.glow = 0.0
	wait = 0.2
	place()
	_words()

func _finish():
	if ended:
		return
	ended = true
	var w: int = m.winner()
	paid = table.count(w) if lesson == null else 0
	g.audio.play("achievement" if w == 0 else "notify", Vector2.ZERO)
	speak(["lost", "won", "even"][w])
	if lesson != null:
		lesson.finished()
	end_page(w)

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
		v.add_child(g.ui.wrap_lbl("You sank %d, they sank %d, in %d rounds.%s" % [r.sunk[0], r.sunk[1], r.rounds, " Level on ships, so the hull that was left decided it." if r.sunk[0] == r.sunk[1] and winner >= 0 else ""], 8, g.ui.C_TEXT, s[2]))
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
			deal(who, stake), TINT))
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

## One ship, large: its special move, and what you can do with it now.
func inspect(v):
	var s: Rules.Ship = v.s
	var d: Dictionary = v.d
	var mine: bool = not v.foe and not v.bare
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
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(44, 44)
	pic.draw.connect(func(): Look.icon(pic, str(d.icon), Rect2(0, 0, 44, 44), ShipView.TINTS[d.cls]))
	right.add_child(pic)
	right.add_child(g.ui.wrap_lbl("%s. %s" % [d.short, d.text], 8, Style.GOLD, w))
	var can: bool = mine and my_move() and m.can_move(0, v.lane)
	var raise: bool = mine and my_move() and can_bet(v.lane)
	var raise_: bool = raise and m.phase == "raise"
	if not v.bare:
		var why: String = m.why_not(0, v.lane) if mine else ("They have used it." if s.spent else ("It is sunk." if s.hull <= 0 else "They can still use it."))
		right.add_child(g.ui.wrap_lbl("You can use it now, once a match." if can else ("Not now." if why == "" else why), 8, g.ui.C_DIM, w))
		if s.hull > 0:
			right.add_child(g.ui.wrap_lbl("%d hit%s sink it." % [s.hull, "s" if s.hull > 1 else " would"] if s.hull > 1 else "One more hit sinks it.", 8, g.ui.C_DIM, w))
	if raise:
		right.add_child(g.ui.wrap_lbl("Raise: the loser of this battle takes %d hits. They can fold, and take one." % (m.stake(v.lane) + 1) if m.phase == "raise" else "They raised: the loser takes %d hits. Fold, and you take one." % m.stake(v.lane), 8, g.ui.C_TEXT, w))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	var acts_ := HBoxContainer.new()
	acts_.add_theme_constant_override("separation", 7)
	box.add_child(acts_)
	if raise:
		acts_.add_child(Look.action_bar(g, "Raise here" if raise_ and not bets.has(v.lane) else ("Don't raise" if raise_ else ("Fold here" if not bets.has(v.lane) else "Stay in")), func():
			done_page()
			bet(v.lane), TINT))

	if can:
		acts_.add_child(Look.action_bar(g, str(d.short), func():
			done_page()
			special(v.lane), TINT, "", not raise))
	acts_.add_child(Look.action_bar(g, "Back to the table", done_page, TINT, "", not raise and not can))
	for q in acts_.get_children():
		q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page(sh_[0])

const RULES := [["The aim", "Sink three of the four ships facing yours. Three hits sink a ship."],
	["Your ships", "You are dealt four of the twelve: a small, a medium, a large and a capital ship. You may throw one back for another of its size, unseen."],
	["A round", "Three cards lie open for everybody, and you hold eight. Once a round you may discard up to three for new ones."],
	["Turn one", "Put a card behind each of your ships, face up. Then you see theirs, and there is raising."],
	["Turn two", "Put a second card behind each, face down, and there is raising again. With the three open cards, those two make the ship's hand of poker."],
	["Raise", "Raise as many battles as you like. A battle is worth one hit, two when it was raised, three when it was raised in both turns. When they raise, stay in, or fold: a fold costs one hit, and the ship is out of that round. So raise a good hand, or a bad one to scare them off."],
	["Fire", "All cards turn over. The better hand hits the ship opposite. Level hands both miss. Then the ships that are left close ranks, and a new round is dealt from a full pack."],
	["Special moves", "Every ship has one, once a match, for when all cards are down. You may make one of them a round. Tap a ship to see it. Its picture lights up when it is ready."],
	["Hands, best first", "Straight flush, four of a kind, full house, flush, straight, three of a kind, two pairs, a pair, high card. The same kind goes to the higher cards."]]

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
	btns.skip = Look.action_bar(g, "Faster", skip, TINT)
	side.add_child(btns.skip)
	for q in ["go", "alt"]:
		var b := Button.new()
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func():
			var a: Array = acts()[0 if q == "go" else 1]
			if not a.is_empty():
				a[2].call())
		orders.add_child(b)
		btns[q] = b
		_thing(b, _draw_tile.bind(q))
	for i in range(Rules.FLEET):
		var b := Button.new()
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func(): bet(i))
		orders.add_child(b)
		btns["bet%d" % i] = b
		_thing(b, _draw_bet.bind(i))
	var fill_ := Control.new()
	fill_.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(fill_)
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

## A tile beside your hand: what it does, and what comes of it.
func _draw_tile(b: Control, z: Vector2, hot: bool, low: float, what: String):
	var a: Array = acts()[0 if what == "go" else 1]
	if a.is_empty():
		return
	var on := what == "go"
	_on(b, Vector2(0, low))
	var face := Look.col("go").lightened(0.15 if hot else 0.0) if on else (Color("#3b3240") if not hot else Color("#4c3f4c"))
	Look.slab(b, Rect2(0, 0, z.x, z.y - 5.0), face, 3.0 - low, 11, Look.col("go") if not on else Color(0, 0, 0, 0))
	var ink: Color = Look.col("go_ink") if on else Look.col("ink")
	var y := z.y * 0.5 + (2.0 if a[1] == "" else -2.0) + low
	_tag(b, a[0], Vector2(4.0, y), z.x - 8.0, Look.fit(Look.FACE, a[0], z.x - 12.0, 14.0), ink)
	_tag(b, a[1], Vector2(4.0, y + 11.0), z.x - 8.0, Look.fit(Look.FACE, a[1], z.x - 12.0, 8.5, 6.0), Color(ink, 0.85))

## Under a ship of yours: what its battle is worth if you raise, stay or fold.
func _draw_bet(b: Control, z: Vector2, hot: bool, low: float, i: int):
	if not can_bet(i):
		return
	var up: bool = bets.has(i)
	var raise: bool = m.phase == "raise"
	var lit := up == raise           # raised, or staying in
	_on(b, Vector2(0, low))
	Look.slab(b, Rect2(0, 0, z.x, z.y - 4.0), Look.col("go").lightened(0.15 if hot else 0.0) if lit else (Color("#3b3240") if not hot else Color("#4c3f4c")), 2.5 - low, 9, Color(0, 0, 0, 0) if lit else Look.col("go"))
	var words_ := ("Raised to %d" if up else "Raise to %d") % (m.stake(i) + 1) if raise else ("Fold, one hit" if up else "Stay for %d" % m.stake(i))
	_tag(b, words_, Vector2(4.0, z.y * 0.5 + 1.8 + low), z.x - 8.0, Look.fit(Look.FACE, words_, z.x - 12.0, 11.0), Look.col("go_ink") if lit else Look.col("ink"))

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
	btns.skip.visible = not shows.is_empty() and not ended
	btns.skip.text = "Faster" if fast == 1.0 else "Skip"
	var a := acts()
	btns.go.visible = not a[0].is_empty()
	btns.alt.visible = not a[1].is_empty()
	for i in range(Rules.FLEET):
		btns["bet%d" % i].visible = can_bet(i)
	for q in orders.get_children():
		q.queue_redraw()
	_side_size()
	felt.queue_redraw()
	strip.queue_redraw()

## The slip of paper by your hand: [large, small].
func words() -> Array:
	if m == null:
		return ["", ""]
	if draft != null:
		return draft.words()
	var head := "Round %d" % m.round_
	if m.phase in ["first", "second", "raise", "answer"]:
		head += ", turn %s" % ("two" if m.late else "one")
	if note_t > 0.0:
		return [head, note]
	if not shows.is_empty():
		return [head, "The cards turn over."]
	if aiming >= 0:
		return [str(Ships.CARDS[m.fleets[0][aiming].id].short), {"mine": "Trade places with which of your ships?", "foe": "Drag which of their ships here?", "board": "Which of the three open cards?"}[aim_at()]]
	if lesson != null and lesson.words() != "" and my_move():
		return [head, lesson.words()]
	if m.turn == 1 and not m.over:
		return [head, "%s is thinking." % who_name()]
	match doing():
		"change": return [head, "Tap up to three cards to discard, or keep them all."]
		"lay":
			if full(): return [head, "Tap a card to take it back, or you're done."]
			return [head, "Put a card behind each ship, face up. They will see it." if m.phase == "first" else "Put a second card behind each ship, face down."]
	match m.phase:
		"raise": return [head, "Raise again, or tap a ship that glows for its move." if m.late else "Their first cards are out. Raise any battle you like."]
		"answer":
			return [head, "They raise on %s. Stay in, or fold for one hit." % " and ".join(m.asked.map(func(i): return _nm(i)))]
		"done": return [head, "The ships that are left close ranks."]
	return [head, ""]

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
	if draft != null:
		draft.draw(c)
	for i in range(Rules.FLEET if draft == null else 0):               # where the ships lie
		var a := lane_x(i, Rules.FLEET, 1.0)
		var b := lane_x(i, Rules.FLEET)
		var top := far_y() + sh * (1.0 - AWAY) - 4.0
		var low := near_y() + sh + 5.0
		var pts := PackedVector2Array([Vector2(a.x - 4, top), Vector2(a.x + a.y + 4, top), Vector2(b.x + b.y + 4, low), Vector2(b.x - 4, low)])
		c.draw_colored_polygon(pts, Color(0, 0, 0, 0.17))
		pts.append(pts[0])
		c.draw_polyline(pts, Color(Color(Look.felt(table.album.chosen("felt"))[3]), 0.55), 1.1, true)
	if draft == null:
		Look.tray(c, Rect2(open_at(0) - Vector2(8, 3), Vector2(open_at(2).x - open_at(0).x + OPEN.x + 16.0, STRIP - 4.0)), 11)
	_draw_name(c, f)
	var pa := pack_at()
	Look.tray(c, Rect2(pa + Vector2(-5, 4), Vector2(116, 81)), 11)
	Card.ink(c, f, pa + Vector2(0, 96), "Pack", HORIZONTAL_ALIGNMENT_CENTER, 48, 8.5, Look.col("dim"), k)
	Card.ink(c, f, pa + Vector2(58, 96), "Out", HORIZONTAL_ALIGNMENT_CENTER, 48, 8.5, Look.col("dim"), k)
	_draw_lamps(c, f)
	var l := words()
	var ww := (w - 350.0) * 0.5 - 14.0
	var y := desk_y() + 14.0
	if l[0] != "" or l[1] != "":     # a slip of paper
		var h := 27.0 + (f.get_multiline_string_size(l[1], HORIZONTAL_ALIGNMENT_LEFT, (ww - 14.0) * k, roundi(8.5 * k)).y / k if l[1] != "" else -4.0)
		c.draw_set_transform(Vector2(11, y - 12.0), -0.02)
		Look.plate(c, Rect2(1, 3, ww + 2.0, h), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0, 5)
		Look.plate(c, Rect2(0, 0, ww + 2.0, h), Color("#efe3cb"), Color("#fff8e6"), 1, 5)
		c.draw_set_transform(Vector2.ZERO)
		Card.ink(c, f, Vector2(19, y + 3.0), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, Look.fit(f, l[0], ww - 14.0, 13.5), Color("#7a3d1c"), k)
		Card.ink(c, f, Vector2(19, y + 14.0), l[1], HORIZONTAL_ALIGNMENT_LEFT, ww - 14.0, 8.5, Color("#a3301c") if note_t > 0.0 else Color("#3d3022"), k)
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
func _draw_lamps(c: Control, f: Font):
	var x := fits.x - SIDE_W + 4.0
	var y := pack_at().y + 104.0
	Look.tray(c, Rect2(x, y, SIDE_W - 16.0, 50.0), 10)
	for p in [0, 1]:
		var yy := y + (15.0 if p == 1 else 35.0)
		var tint := Look.col("mine") if p == 0 else Look.col("theirs")
		var n: int = views[1 - p].filter(func(v): return v.hull <= 0).size()
		Card.ink(c, f, Vector2(x + 8.0, yy + 3.0), "You sank" if p == 0 else "They sank", HORIZONTAL_ALIGNMENT_LEFT, -1, 8.5, tint.lightened(0.25), k)
		for i in range(Rules.NEEDS):
			var at := Vector2(x + 70.0 + i * 16.0, yy)
			var on: bool = n > i
			if on:
				c.draw_texture_rect(glow_tex(), Rect2(at - Vector2(15, 15), Vector2(30, 30)), false, Color(tint, 0.55))
			c.draw_circle(at, 6.6, Color("#5a4a38"), true, -1.0, true)
			c.draw_circle(at, 5.2, tint if on else tint.darkened(0.78), true, -1.0, true)
			c.draw_circle(at + Vector2(-1.5, -1.8), 1.3, Color(1, 1, 1, 0.8 if on else 0.18), true, -1.0, true)

func _bubble(c: Control, f: Font):
	var tw := f.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 20.0
	var r := Rect2(board_w() - tw - 2.0, 12.0, tw, 20.0)
	Look.plate(c, Rect2(r.position + Vector2(0, 3), r.size), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0, 10)
	c.draw_colored_polygon(PackedVector2Array([Vector2(r.end.x - 3, 17), Vector2(r.end.x + 9, 24), Vector2(r.end.x - 3, 27)]), Color("#f1e6d2"))
	Look.plate(c, r, Color("#f1e6d2"), Color(0, 0, 0, 0), 0, 10)
	Card.ink(c, f, r.position + Vector2(10, 13.5), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#33291f"), k)

## Beside the open cards: what they are, and what the other side just did.
func _draw_strip():
	if m == null or draft != null:
		return
	var f: Font = Look.FACE
	var a := open_at(0).x - 20.0
	var b := open_at(2).x + OPEN.x + 20.0
	var y := strip_y() + STRIP * 0.5
	if news != "":
		var w := a - 22.0
		var h: float = f.get_multiline_string_size(news, HORIZONTAL_ALIGNMENT_LEFT, w * k, roundi(10.0 * k)).y / k
		Look.plate(strip, Rect2(10.0, y - h * 0.5 - 7.0, w + 14.0, h + 10.0), Color(Look.col("theirs"), 0.16), Color(Look.col("theirs"), 0.7), 1, 9)
		Card.ink(strip, f, Vector2(17.0, y - h * 0.5 + 7.0), news, HORIZONTAL_ALIGNMENT_LEFT, w, 10.0, Look.col("ink"), k)
	Card.ink(strip, f, Vector2(b, y - 2.0), "Shared by all ships.", HORIZONTAL_ALIGNMENT_LEFT, -1, 9.5, Look.col("head"), k)
	Card.ink(strip, f, Vector2(b, y + 10.0), "Each hand is these three and the ship's own two.", HORIZONTAL_ALIGNMENT_LEFT, board_w() - b - 6.0, 8.5, Color(1, 1, 1, 0.75), k)
	if aim_at() == "board" and my_move():
		for i in range(3):
			Look.plate(strip, Rect2(open_at(i), OPEN).grow(4.0 + sin(t * 5.0)), Color(Look.col("go"), 0.35), Look.col("go"), 2, 8)

func _draw_fx():
	var f: Font = Look.FACE
	if say_t > 0.0 and say != "" and m != null and over_ == null:
		_bubble(fx, f)
	if aim_at() == "board":
		strip.queue_redraw()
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
		var al: float = clampf((1.2 - e.t) * 3.0, 0.0, 1.0)
		var at: Vector2 = e.p - Vector2(50, 14.0 * (1.0 - pow(1.0 - minf(e.t, 1.0), 3.0)))
		if e.has("icon"):
			var z: float = 40.0 + 20.0 * minf(e.t * 3.0, 1.0)
			Look.icon(fx, e.icon, Rect2(at + Vector2(50.0 - z * 0.5, -14.0 - z), Vector2(z, z)), e.col, al)
		Card.ink(fx, f, at, e.text, HORIZONTAL_ALIGNMENT_CENTER, 100, 16, Color(e.col, al), k, Vector2.ZERO, 6)

func _exit_tree():
	Notch.ask(false)

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		get_viewport().set_input_as_handled()
		if aiming >= 0 or not picks.is_empty():
			cancel()
		elif over_ != null and m != null and not ended:
			done_page()
		elif m != null and not m.over:
			leave_page()
		else:
			close()
	elif e is InputEventKey and e.pressed and not e.echo and my_move() and draft == null and e.keycode >= KEY_0 and e.keycode <= KEY_9:
		var i: int = (e.keycode - KEY_1 + 10) % 10   # a card, or with one held up a ship
		get_viewport().set_input_as_handled()
		if aiming < 0 and doing() != "" and (doing() == "change" or picks.is_empty()):
			var l := hand_order(0)
			if i < l.size():
				tap(l[i])
		elif i < Rules.FLEET and can_bet(i):
			bet(i)
		elif i < Rules.FLEET:
			tap_ship(views[1 if aim_at() == "foe" else 0][i])

func close():
	if is_queued_for_deletion():
		return
	ai.stop()
	ShipArt.clear()
	Edition.clear()
	closed.emit()
	queue_free()

