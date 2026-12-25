extends Control
## The Broadside table on the screen. Your ships are the near row, the other
## player's the far one, and each pair facing each other is one battle; between
## them stand both powers and who leads by how much. Tap a card (and others of
## its rank), then a ship; or drag. See table.gd for the save, rules.gd for the
## rules. Everything shown comes from the match; the only thing kept back is
## what a player may not see.

signal closed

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
const Setup := preload("res://src/broadside/setup.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")

const TINT := Color("#e0a24a")   # lamp light and brass
const MINE := Color("#7fe3b4")
const THEIRS := Color("#ff8a5c")
const SIDE_W := 132.0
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
var mode := ""                   # "", "call" or "dump"
var stage: Control               # the table, drawn k times as large as its own measures
var k := 1.0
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
var lesson = null                # lesson.gd while the tutorial runs
var labels := {}
var btns := {}
var sure := -1                   # the ship you were warned about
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
	theme = Kiosk.skin(g, TINT)
	add_to_group("pad_surface")
	add_to_group("full_panel")       # no Wristlink button on top of it (wristlink.gd FULL)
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
	_page(Setup.new(self))
	place(true)
	_words()

## Sit down to a match: `m` is set.
func _seat():
	_clear_ships()
	picks = []
	mode = ""
	show_i = -1
	ended = false
	fast = 1.0
	score = [0, 0]
	thinking = false
	bolts = []
	ShipArt.load_all(g, (m.fleets[0] + m.fleets[1]).map(func(s): return Ships.card(s.id)))
	for i in range(m.fleets[0].size()):
		_add_ships(i)
	shown = [m.fleets[0].map(func(s): return float(s.power())), m.fleets[1].map(func(s): return float(s.power()))]

func deal(who_: String, deck: String, stake: int, seed_ := -1):
	who = who_
	m = table.open(who, deck, stake, seed_ if seed_ >= 0 else randi() & 0x7fffffff)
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
	k = maxf(1.0, minf(floorf(seen.y / 430.0 * 2.0) * 0.5, seen.x / 700.0))
	stage.scale = Vector2(k, k)
	fits = seen / k
	stage.size = fits
	sh = clampf(floorf((hand_y() - 13.0 - STRIP - 4.0 - far_y()) * 0.5), 90.0, 150.0)
	labels.who.custom_minimum_size = Vector2(SIDE_W - 58.0, 40.0) * k
	labels.gap.custom_minimum_size.y = 102.0 * k
	_side_size()
	for n in [felt, ships, clash, hand_, fx]:
		n.size = fits
		n.queue_redraw()
	if over_ != null and is_instance_valid(over_):
		over_.size = seen
		if over_.has_method("layout"):
			over_.layout()

func _side_size():
	side.reset_size()                # it grows with the buttons there are, and not back
	side.position = Vector2(fits.x - SIDE_W - 2.0, 10.0) * k
	side.size = Vector2(SIDE_W - 8.0, fits.y - 20.0) * k

func pack_at() -> Vector2:
	return Vector2(fits.x - SIDE_W + 4.0, 54.0)

func lane_x(i: int, n: int) -> Vector2:
	var w := minf(196.0, (board_w() - 14.0) / n)
	return Vector2(10.0 + (board_w() - 14.0 - w * n) * 0.5 + w * i, w - 6.0)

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
		for p in range(2):
			for i in range(m.bin[p].size()):
				var c: int = m.bin[p][i]
				_put(order, c, pack_at() + Vector2(58.0 + (c * 7 % 5), 10.0 - i * 0.2 + (c * 3 % 4) - (6.0 if p == 1 else 0.0)), part, false)
		var n: int = views[0].size()
		for p in range(2):
			for i in range(n):
				var v = views[p][i]
				var x := lane_x(i, n)
				v.size = Vector2(x.y, sh)
				v.k = k
				v.to = Vector2(x.x, near_y() if p == 0 else far_y())
				if at_once:
					v.position = v.to
				v.queue_redraw()
				var s: Rules.Ship = m.fleets[p][i]
				var r: Array = v.row(s.count)
				var nth := 0
				for j in range(s.cards.size()):
					for c in s.cards[j]:
						_put(order, c, v.to + r[0] + Vector2(r[1] * nth, 0), full * 0.5, true, false, false, false, j == s.cards.size() - 1 and s.lock != 0 and show_i < 0)
						nth += 1
		for p in [1, 0]:
			var l := hand_order(p)
			var step := minf(full.x + 5.0, 340.0 / maxf(l.size(), 1)) if p == 0 else 40.0
			var x0 := (board_w() - step * (l.size() - 1) - full.x) * 0.5
			var mine: bool = my_move() and p == 0
			for i in range(l.size()):
				var c: int = l[i]
				var up: bool = picks.has(c)
				var y := hand_y() - (13.0 if up else 0.0) if p == 0 else -full.y + 15.0
				var ok: bool = mine and _useful(c)
				_put(order, c, Vector2(x0 + step * i, y), full, p == 0, mine, p == 0 and not ok, up)
	for i in range(order.size()):
		hand_.move_child(cards[order[i]], i)
	if at_once:
		for c in cards:
			c.snap()
	_moods()
	clash.queue_redraw()

func _put(order: Array, c: int, to: Vector2, big: Vector2, face: bool, can := false, dull := false, pick := false, bar := false):
	var n = cards[c]
	n.to = to.round()
	n.goal = big
	n.show_as(face, can, dull, pick, bar)
	order.append(c)

## Can this card do anything now?
func _useful(c: int) -> bool:
	if lesson != null and not lesson.may(c):
		return false
	if mode != "":
		return true
	if stuck():
		return true
	for s in m.fleets[0]:
		if s.takes([c]) or s.open():
			for q in Rules.sets(m.hands[0]):
				if q.has(c) and s.takes(q):
					return true
	return false

func my_move() -> bool:
	return m != null and not m.over and m.turn == 0 and wait <= 0.0 and show_i < 0 and over_ == null

## Nothing fits anywhere: a card has to go.
func stuck() -> bool:
	return m != null and not m.over and m.turn == 0 and m.plays(0).is_empty()

func _moods():
	if m == null:
		return
	for i in range(views[0].size()):
		var v = views[0][i]
		var s := ""
		if not picks.is_empty() and mode == "" and my_move():
			s = "can" if m.fleets[0][i].takes(picks) else "no"
		v.set_mood(s)

# ------------------------------------------------------------ choosing

func tap(c: int):
	if not my_move():
		return
	note_t = 0.0
	sure = -1
	if lesson != null and not lesson.may(c):
		return
	if picks.has(c):
		picks.erase(c)
	elif mode == "call":
		if picks.size() >= 2:
			picks.pop_front()
		picks.append(c)
	elif mode == "dump" or stuck():
		picks = [c]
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
	if v.foe or picks.is_empty() or mode != "" or not my_move():
		inspect(v)
		return
	play_on(v.lane)

func why_not(i: int) -> String:
	var s: Rules.Ship = m.fleets[0][i]
	if s.takes(picks):
		return ""
	match s.ab:
		"few":
			if s.plays >= s.n: return "%s has taken its %d plays." % [_nm(s), s.n]
		"single":
			if picks.size() > 1: return "%s takes one card at a time." % _nm(s)
		"proud":
			if picks[0] % 13 + 2 < s.n: return "%s wants cards worth %d or more." % [_nm(s), s.n]
	var l: Array = []
	for c in picks:
		if s.lock >> (c / 13) & 1:
			l.append(Rules.SUITS[c / 13])
	return "%s just took %s. Another suit first." % [_nm(s), " and ".join(l)]

static func _nm(s) -> String:
	return str(Ships.card(s.id).name)

func play_on(i: int):
	var no := why_not(i)
	if no != "":
		tell(no)
		g.audio.play("dry", Vector2.ZERO)
		return
	if picks.size() == 4 and sure != i:
		sure = i
		tell("All four suits: %s could never take another card. Tap it again if you mean it." % _nm(m.fleets[0][i]))
		return
	go({"k": "play", "cards": picks.duplicate(), "ship": i})

func tell(x: String):
	note = x
	note_t = 3.5
	_words()

func set_mode(md: String):
	if not my_move():
		return
	if mode == md:                   # pressed again: do it
		if picks.size() == (2 if md == "call" else 1):
			go({"k": md, "cards": picks.duplicate()})
		return
	mode = md
	picks = picks.slice(0, 2 if md == "call" else 1)
	g.audio.play("tick", Vector2.ZERO)
	place()
	_words()

func cancel():
	mode = ""
	picks = []
	sure = -1
	place()
	_words()

func _card_input(e: InputEvent, c: int):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			drag = {"card": c, "at": e.global_position, "on": false}
		elif drag.get("on", false):
			_drop(e.global_position)
	elif e is InputEventMouseMotion and not drag.is_empty() and drag.card == c:
		if not drag.on and e.global_position.distance_to(drag.at) > 9.0 and my_move() and mode == "" and lesson == null:
			drag.on = true
			if not picks.has(c):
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

func _drop(at: Vector2):
	for q in picks:
		cards[q].held = false
	var i := -1
	for v in views[0]:
		if v.get_global_rect().has_point(at):
			i = v.lane
		v.hot = false
		v.queue_redraw()
	if i >= 0:
		play_on(i)
	else:
		place()
	(func(): drag = {}).call_deferred()

# ------------------------------------------------------------ playing

func go(mv: Dictionary):
	if m == null or not m.legal(mv):
		return
	var p: int = m.turn
	var before: Array = m.leads()
	var pots := [m.fleets[0].map(func(s): return s.power()), m.fleets[1].map(func(s): return s.power())]
	var had: int = m.pack.size()
	if lesson != null and p == 0 and not lesson.right(mv):
		picks = []
		mode = ""
		place()
		tell("Not that yet: " + lesson.step().say[1])
		return
	if not m.play(mv):
		return
	picks = []
	mode = ""
	sure = -1
	note_t = 0.0
	thinking = false
	wait = 0.55 if p == 0 else 0.4
	if lesson == null:
		table.st().game = m.save()
	var n := 0
	for e in m.told:
		match str(e[0]):
			"ships":
				_add_ships(e[1])
				for q in range(2):
					shown[q].append(float(m.fleets[q][e[1]].power()))
				wait = 1.1
				g.audio.play("launch", Vector2.ZERO, -8.0)
				if p == 1:
					speak("call")
			"play":
				var v = views[p][e[2]]
				v.flash = 0.5
				g.audio.play("place" if e[3].size() == 1 else "slam", Vector2.ZERO, 0.0 if e[3].size() == 1 else -7.0)
				if e[3].size() >= 3 and p == 1:
					speak("big")
			"bin": g.audio.play("panel", Vector2.ZERO, -6.0)
			"draw":
				for c in e[2]:
					cards[c].wait = 0.3 + n * 0.12
					n += 1
			"final":
				pops.append({"p": Vector2(board_w() * 0.5, strip_y() + STRIP * 0.5), "text": "FINAL HAND", "sub": "No cards remain. Play out what you hold.", "col": TINT, "t": 0.0, "big": true})
				g.audio.play("alert", Vector2.ZERO, -4.0)
				wait = 2.2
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
	bolts = bolts.filter(func(e): return e.t < 0.3)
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
	if ai.step(5000 if g.touch else 8000) and thought >= (PAUSE if not m.dumped else 0.5):
		go(ai.best)

# ------------------------------------------------------------ the showdown

func _start_show():
	show_i = 0
	show_t = -0.9
	score = [0, 0]
	picks = []
	place()
	_words()
	pops.append({"p": Vector2(board_w() * 0.5, strip_y() + STRIP * 0.5), "text": "BROADSIDE", "sub": "", "col": TINT, "t": 0.6, "big": true})
	g.audio.play("hangar_klaxon", Vector2.ZERO, -6.0)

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
		pops.append({"p": mid, "text": "WON" if d > 0.0 else ("LOST" if d < 0.0 else "LEVEL"), "col": MINE if d > 0.0 else (THEIRS if d < 0.0 else Style.DIM), "t": -0.3})
		_words()
	if show_t >= BATTLE:
		show_i += 1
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

func done_page():
	_close_page()
	place()
	_words()

## A plain page: a frame in the middle with a column in it.
func sheet(w: float, h: float, veil := 0.62) -> Array:
	var p := Control.new()
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.draw.connect(func(): p.draw_rect(Rect2(Vector2.ZERO, p.size), Color(0.01, 0.015, 0.03, veil)))
	var f := PanelContainer.new()
	f.add_theme_stylebox_override("panel", Kiosk.frame(TINT))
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
	v.add_child(Kiosk.caps(g, ["VICTORY", "DEFEAT", "A DRAW"][winner], [MINE, THEIRS, TINT][winner], 16))
	if gave_up:
		v.add_child(g.ui.wrap_lbl("You resigned.", 8, g.ui.C_TEXT, s[2]))
	else:
		v.add_child(g.ui.wrap_lbl("Battles %d to %d, fleet power %d to %d.%s" % [r.score[0], r.score[1], r.power[0], r.power[1], " Level on battles, so fleet power decided it." if r.tie and winner >= 0 else ""], 8, g.ui.C_TEXT, s[2]))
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
	if lesson == null:
		v.add_child(Kiosk.action_bar(g, "Rematch", func():
			var stake := int(over_.get_meta("stake", 0))
			deal(who, m.deck, stake), TINT))
	v.add_child(Kiosk.action_bar(g, "Another opponent" if lesson == null else "Choose an opponent", func():
		lesson = null
		setup(), TINT, "", lesson != null))
	v.add_child(Kiosk.action_bar(g, "Leave the table", close, TINT, "", false))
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
	var got := s.power() - s.base
	right.add_child(g.ui.wrap_lbl("Power %d: %d of its own%s" % [s.power(), s.base, ", %d from cards and ability" % got if got != 0 else ""], 8, g.ui.C_TEXT, w))
	for i in range(s.cards.size()):
		right.add_child(g.ui.wrap_lbl("%d.  %s" % [i + 1, ", ".join(s.cards[i].map(func(c): return Rules.card_name(c)))], 8, g.ui.C_DIM if i < s.cards.size() - 1 else g.ui.C_TEXT, w))
	var bar: Array = range(4).filter(func(q): return s.lock >> q & 1 and not (s.ab == "free" and s.suit == q)).map(func(q): return Rules.SUITS[q])
	if not bar.is_empty():
		right.add_child(g.ui.wrap_lbl("Can't take %s next" % " or ".join(bar), 8, Style.BAD, w))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	box.add_child(Kiosk.action_bar(g, "Back to the table", done_page, TINT))
	_page(sh_[0])

const RULES := [["The aim", "Win more of the ship battles than the other player. Level on battles, the greater fleet power wins."],
	["Your turn", "Put a card on one of your ships, or several of the same rank together. Its power goes up by what they are worth: 2 to 10, jack 11, queen 12, king 13, ace 14. Then you draw back to five."],
	["Barred suits", "A ship can't take the suits of its last play twice running. Every suit of a combination counts, so all four together lock a ship for good."],
	["Reinforce", "Put any two cards face down: each side gets a new ship, up to seven. That is your whole turn, and brings each of you one more Jettison."],
	["Jettison", "Once a turn, put a card face down and draw another, then play. You start with three."],
	["Final hand", "The pack is never shuffled again. When it is empty, both hands are played out, with no more Jettisons or reinforcements."],
	["Nothing fits", "Only then do you put a card face down for nothing. Face-down cards stay secret to the end."]]

func rules_page():
	var s := sheet(560.0, 420.0)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	s[1].add_child(Kiosk.caps(g, "BROADSIDE", TINT, 16))
	s[1].add_child(sc)
	for r in RULES:
		v.add_child(Kiosk.caps(g, str(r[0]), TINT))
		v.add_child(g.ui.wrap_lbl(str(r[1]), 8, g.ui.C_TEXT, s[2] - 12.0))
	s[1].add_child(Kiosk.action_bar(g, "Back", done_page if m != null else setup, TINT))
	_page(s[0])

func leave_page():
	var s := sheet(320.0, 240.0)
	s[1].add_child(Kiosk.caps(g, "LEAVE THE TABLE?", TINT, 16))
	s[1].add_child(g.ui.wrap_lbl("The match waits for you at any table." if lesson == null else "You can take the lesson again any time.", 8, g.ui.C_TEXT, s[2]))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s[1].add_child(gap)
	s[1].add_child(Kiosk.action_bar(g, "Get up, keep the match" if lesson == null else "Get up", close, TINT))
	if lesson == null:
		s[1].add_child(Kiosk.action_bar(g, "Resign", resign, TINT, "", false))
	s[1].add_child(Kiosk.action_bar(g, "Play on", done_page, TINT, "", false))
	_page(s[0])

# ------------------------------------------------------------ the side

func _buttons():
	labels.who = g.ui.wrap_lbl("", 8, Color.WHITE, SIDE_W - 58.0)
	labels.who.custom_minimum_size.y = 40.0
	side.add_child(labels.who)
	var gap := Control.new()
	labels.gap = gap
	side.add_child(gap)
	for q in [["dump", "Jettison", func(): set_mode("dump")], ["call", "Reinforce", func(): set_mode("call")], ["cancel", "Cancel", cancel], ["drop", "Put it face down", func(): go({"k": "drop", "cards": picks.duplicate()})], ["skip", "Faster", skip]]:
		var b: Button = Kiosk.action_bar(g, q[1], q[2], TINT, "", q[0] != "cancel")
		btns[q[0]] = b
		side.add_child(b)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(fill)
	btns.rules = Kiosk.action_bar(g, "Rules", rules_page, TINT, "", false)
	btns.leave = Kiosk.action_bar(g, "Leave", func(): (leave_page() if m != null and not m.over else close()), TINT, "", false)
	side.add_child(btns.rules)
	side.add_child(btns.leave)

## Everything that is written, and which buttons there are.
func _words():
	side.visible = m != null
	if m == null:
		felt.queue_redraw()
		return
	var o: Dictionary = People.who(who)
	labels.who.text = "%s\n%s" % [o.name, AI.LEVELS[o.level].name if lesson == null else "Teaching you"]
	var mine := my_move()
	var none := mine and stuck()
	btns.skip.visible = show_i >= 0 and not ended
	btns.skip.text = "Faster" if fast == 1.0 else "Skip"
	btns.dump.visible = mine and mode in ["", "dump"] and m.can_dump(0) and (lesson == null or lesson.shows("dump"))
	btns.dump.text = "Jettison  %d" % m.dumps[0] if mode == "" else "Throw it"
	btns.dump.disabled = mode == "dump" and picks.size() != 1
	btns.call.visible = mine and mode in ["", "call"] and m.can_call(0) and (lesson == null or lesson.shows("call"))
	btns.call.text = "Reinforce" if mode == "" else "Call ships"
	btns.call.disabled = mode == "call" and picks.size() != 2
	btns.cancel.visible = mine and mode != ""
	btns.drop.visible = none and mode == ""
	btns.drop.disabled = picks.size() != 1
	_side_size()
	felt.queue_redraw()

## The line in the corner by your hand: [large, small].
func words() -> Array:
	if m == null:
		return ["", ""]
	if lesson != null and lesson.words().size() > 0:
		return lesson.words()
	if show_i >= 0:
		return ["Showdown", "Battles are fought from left to right."]
	if note_t > 0.0:
		return ["", note]
	if m.turn == 1 and not m.over:
		return ["%s's turn" % str(People.who(who).name).get_slice(" ", 0 if who != "halloran" else 1), "%d cards in hand" % m.hands[1].size()]
	if m.over:
		return ["Showdown", ""]
	if mode == "call":
		return ["Reinforce", "Pick two cards to put face down. Both sides get a new ship."]
	if mode == "dump":
		return ["Jettison", "Pick a card to throw away. You draw another, then play."]
	if stuck():
		return ["Nothing fits", "Jettison a card, or put one face down." if m.can_dump(0) else "Put a card face down."]
	if not picks.is_empty():
		var more: bool = m.hands[0].any(func(c): return not picks.has(c) and c % 13 == picks[0] % 13)
		return ["%s" % ("Worth %d" % picks.reduce(func(a, c): return a + c % 13 + 2, 0)), "Tap a ship." + (" Your other %s can go with it: tap that too." % ["2", "3", "4", "5", "6", "7", "8", "9", "10", "jack", "queen", "king", "ace"][picks[0] % 13] if more else "")]
	return ["Your turn", "Pick a card, then a ship." if not m.final() else "Last cards: play them well."]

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
	c.draw_rect(Rect2(Vector2.ZERO, fits), Color("#0a0c10"))
	# the metal rim, brushed, with a lit upper edge and bolts
	var rim := Rect2(3, 3, w + 2, fits.y - 6)
	c.draw_rect(rim, Color("#39414c"))
	for y in range(3, int(fits.y) - 3, 3):
		c.draw_rect(Rect2(3, y, w + 2, 1), Color(1, 1, 1, 0.012 + 0.03 * absf(sin(y * 12.9))))
	c.draw_rect(Rect2(3, 3, w + 2, 1), Color("#8794a3"))
	c.draw_rect(Rect2(3, fits.y - 4, w + 2, 1), Color("#12161c"))
	var bed := rim.grow(-5)
	c.draw_rect(bed.grow(1), Color("#0c1016"))
	var felt_: Array = Album.FELTS[table.album.chosen("felt")]
	var lamp := Color(felt_[4])
	c.draw_rect(bed, Color(felt_[2]))
	for y in range(int(bed.position.y), int(bed.end.y), 4):
		c.draw_rect(Rect2(bed.position.x, y, bed.size.x, 1), Color(0.6, 0.75, 1.0, 0.018))
	# a brass line let into it
	c.draw_rect(bed.grow(-3), Color(felt_[3]), false, 1.0)
	c.draw_rect(bed.grow(-2), Color(1.0, 0.85, 0.5, 0.16), false, 1.0)
	# lamp light from above, and a cold strip along the middle
	c.draw_texture_rect(glow_tex(), Rect2(w * 0.5 - 460, -200, 920, 620), false, Color(lamp, 0.3))
	c.draw_texture_rect(glow_tex(), Rect2(-160, fits.y - 260, 620, 470), false, Color(lamp, 0.2))
	for q in [rim.position + Vector2(2.5, 2.5), Vector2(rim.end.x - 2.5, 5.5), Vector2(5.5, rim.end.y - 2.5), rim.end - Vector2(2.5, 2.5)]:
		c.draw_circle(q, 1.5, Color("#9aa6b4"))
	# wear: rings of old cups, scratches
	c.draw_arc(Vector2(w * 0.09, fits.y * 0.82), 15.0, 0.3, 5.6, 28, Color(1, 0.85, 0.6, 0.05), 2.0)
	for i in range(14):
		var p := Vector2(fmod(i * 137.7, w - 40.0) + 12.0, fmod(i * 71.3, fits.y - 40.0) + 16.0)
		c.draw_line(p, p + Vector2(9 + i % 4 * 5, 3 - i % 7), Color(1, 1, 1, 0.045), 1.0)
	# the side
	var sx := fits.x - SIDE_W - 8.0
	c.draw_rect(Rect2(sx, 3, SIDE_W + 5, fits.y - 6), Color("#232a34"))
	c.draw_rect(Rect2(sx, 3, SIDE_W + 5, 1), Color("#6e7a88"))
	c.draw_rect(Rect2(sx + 3, 6, SIDE_W - 1, fits.y - 12), Color("#10151d"))
	if m == null:
		return
	var face := int(People.who(who).face)
	c.draw_texture_rect_region(Card.ART, Rect2(fits.x - 53.0, 8, 44, 45), Rect2((face % 13) * Card.W + 17, (face / 13) * (Card.H + Card.SIDE) + 30, 44, 45))
	c.draw_rect(Rect2(fits.x - 53.0, 8, 44, 45), Color(TINT, 0.7), false, 1.0)
	var n: int = maxi(views[0].size(), 1)
	for i in range(n):
		var x := lane_x(i, n)
		c.draw_rect(Rect2(x.x - 1, far_y() - 1, x.y + 2, sh + 5), Color(0, 0, 0, 0.28))
		c.draw_rect(Rect2(x.x - 1, near_y() - 1, x.y + 2, sh + 5), Color(0, 0, 0, 0.28))
	var f: Font = g.ui.ui_bold
	var pa := pack_at()
	for q in [[0.0, "Pack %d" % m.pack.size()], [58.0, "Out %d" % (m.bin[0].size() + m.bin[1].size())]]:
		var r := Rect2(pa + Vector2(q[0] - 1, 9), Vector2(50, 73))
		c.draw_rect(r, Color(0, 0, 0, 0.4))
		c.draw_rect(r, Color(TINT, 0.22), false, 1.0)
		Card.ink(c, f, pa + Vector2(q[0], 96), q[1], HORIZONTAL_ALIGNMENT_CENTER, 48, 8, (Style.BAD if q[0] == 0.0 and m.pack.size() <= 5 else (Style.WARN if q[0] == 0.0 and m.pack.size() <= 10 else Style.TEXT)), k)
	var l := words()
	var ww := (w - 350.0) * 0.5 - 14.0
	var y := hand_y() + 18.0
	Card.ink(c, f, Vector2(13, y), l[0], HORIZONTAL_ALIGNMENT_LEFT, ww, 16, Color.WHITE, k)
	Card.ink(c, f, Vector2(13, y + 14.0), l[1], HORIZONTAL_ALIGNMENT_LEFT, ww, 8, Style.WARN if note_t > 0.0 else Style.DIM, k)
	if show_i >= 0 and not ended:
		for q in [[-1.0, score[0], MINE, "You"], [1.0, score[1], THEIRS, str(People.who(who).name)]]:
			Card.ink(c, f, Vector2(w * 0.5 - 80.0 + q[0] * 70.0, y + 34.0), str(q[1]), HORIZONTAL_ALIGNMENT_CENTER, 160, 48, q[2], k)
			Card.ink(c, f, Vector2(w * 0.5 - 80.0 + q[0] * 70.0, y + 52.0), q[3], HORIZONTAL_ALIGNMENT_CENTER, 160, 8, Style.DIM, k)
	if show_i < 0 and lesson == null:
		var sc := _score(m.leads())
		var pw: Array = m.result().power
		var x1 := w - ww - 6.0
		Card.ink(c, f, Vector2(x1, y), "%d : %d" % [sc[0], sc[1]], HORIZONTAL_ALIGNMENT_RIGHT, ww, 16, MINE if sc[0] > sc[1] else (THEIRS if sc[1] > sc[0] else Style.TEXT), k)
		Card.ink(c, f, Vector2(x1, y + 14.0), "battles you lead, and they do", HORIZONTAL_ALIGNMENT_RIGHT, ww, 8, Style.DIM, k)
		Card.ink(c, f, Vector2(x1, y + 26.0), "fleet power %d : %d" % [pw[0], pw[1]], HORIZONTAL_ALIGNMENT_RIGHT, ww, 8, Style.DIM, k)
		if int(table.st().stake) > 0:
			Card.ink(c, f, Vector2(x1, y + 38.0), "%d cr each" % int(table.st().stake), HORIZONTAL_ALIGNMENT_RIGHT, ww, 8, Style.GOLD, k)

func _bubble(c: Control, f: Font):
	var tw := f.get_string_size(say, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 14.0
	var r := Rect2(board_w() - tw - 2.0, 8.0, tw, 17.0)
	c.draw_rect(Rect2(r.position + Vector2(1, 3), r.size), Color(0, 0, 0, 0.4))
	c.draw_rect(r, Color("#efe6d0"))
	c.draw_colored_polygon(PackedVector2Array([Vector2(r.end.x, 11), Vector2(r.end.x + 8, 17), Vector2(r.end.x, 21)]), Color("#efe6d0"))
	Card.ink(c, f, r.position + Vector2(7, 12), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("#2a2320"), k)

## Between the rows: both powers, and who leads by how much.
func _draw_clash():
	if m == null:
		return
	var f: Font = g.ui.ui_bold
	var n: int = views[0].size()
	for i in range(n):
		if i >= shown[0].size():
			break
		var x := lane_x(i, n)
		var mid := x.x + x.y * 0.5
		var y := strip_y() + 1.0
		var a: Rules.Ship = m.fleets[0][i]
		var b: Rules.Ship = m.fleets[1][i]
		var d := Rules.edge(a, b)
		var next := -1
		var nd := d
		if not picks.is_empty() and mode == "" and my_move() and a.takes(picks):
			var q := a.copy()
			q.lay(picks, b, m.final())
			next = q.power()
			nd = Rules.edge(q, b)
		if show_i == i:
			clash.draw_rect(Rect2(x.x, y, x.y, STRIP - 5.0), Color(TINT, 0.16 + 0.08 * sin(t * 14.0)))
		var lead: Color = MINE if nd > 0.0 else (THEIRS if nd < 0.0 else Style.DIM)
		clash.draw_rect(Rect2(x.x, y + 19.0, x.y, 2.0), Color(lead, 0.85 if nd != 0.0 else 0.3))
		for q in [[1, y, d < 0.0, THEIRS, roundi(shown[1][i])], [0, y + 22.0, d > 0.0, MINE, roundi(shown[0][i])]]:
			var r := Rect2(mid - 20.0, q[1], 40.0, 18.0)
			var win: bool = q[2]
			clash.draw_rect(r, Color(q[3]).darkened(0.72 if win else 0.86))
			clash.draw_rect(r, Color(q[3], 0.95 if win else 0.35), false, 1.0)
			Card.ink(clash, f, r.position + Vector2(0, 15), str(q[4]), HORIZONTAL_ALIGNMENT_CENTER, 40, 16, Color(q[3]).lightened(0.35) if win else Color("#9aa4ae"), k)
		if next >= 0:                # what your cards would make of it
			var tx := "> %d" % next
			Card.ink(clash, f, Vector2(mid + 24.0, y + 35.0), tx, HORIZONTAL_ALIGNMENT_LEFT, x.y * 0.5 - 24.0, 8, Style.WARN, k)
			if (d > 0.0) != (nd > 0.0):
				Card.ink(clash, f, Vector2(x.x, y + 35.0), "takes it" if x.y > 118.0 else "leads", HORIZONTAL_ALIGNMENT_RIGHT, x.y * 0.5 - 24.0, 8, MINE, k)
		elif d != 0.0:
			var p := Vector2(x.x + x.y * 0.5 - 30.0, y + (28.0 if d > 0.0 else 13.0))
			var u := -1.0 if d < 0.0 else 1.0
			clash.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 3 * u), p + Vector2(4, 3 * u), p + Vector2(0, -4 * u)]), lead)
			Card.ink(clash, f, Vector2(mid + 24.0, y + (35.0 if d > 0.0 else 13.0)), "+%d" % int(absf(d)) if absf(d) >= 1.0 else "tie", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, lead, k)

func _draw_fx():
	var f: Font = g.ui.ui_bold
	if say_t > 0.0 and say != "" and m != null and over_ == null:
		_bubble(fx, f)
	for e in bolts:
		var far: float = clampf(e.t / 0.16, 0.0, 1.0)
		var p: Vector2 = e.a.lerp(e.b, far)
		if far < 1.0:
			var dir: Vector2 = (e.b - e.a).normalized() * 22.0
			fx.draw_line(p - dir, p, Color(e.col, 0.55), 6.0)
			fx.draw_line(p - dir, p, Color.WHITE, 2.5)
		else:
			var q: float = (e.t - 0.16) / 0.14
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

func _unhandled_input(e: InputEvent):
	if is_queued_for_deletion():
		return
	if e.is_action_pressed("ui_cancel") or g.controls.hit(e, "menu"):
		get_viewport().set_input_as_handled()
		if mode != "" or not picks.is_empty():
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
		if picks.is_empty() or mode != "":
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
	closed.emit()
	queue_free()
