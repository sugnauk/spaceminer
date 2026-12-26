extends "res://src/casino/table.gd"
## Redline, on its table in the hall: the house's cards at the dealer's hand,
## yours before you, and the reactor beside them shows how hot your hand is. All
## places are in the table's measure, from its middle. The rules are redline.gd.

const Redline := preload("res://src/casino/redline.gd")
const Card := preload("res://src/broadside/card.gd")
const SAFE := Color("#5fd6a0")
const HOT := Color("#ff5a3c")
const DECK := Vector2(105, -150)                 # the shoe the cards come out of
const RING := Vector2(0, 150)                    # where your bet lies
const CARD := Vector2(94, 140)
const HOUSE_Y := -186.0
const MY_Y := -38.0
const APART := 230.0                             # two hands, from middle to middle
const GAUGE := [26.2, 4.6, -12.0, 16.0]          # its lamps in the hall: x, width, y, and the height of the first, cells

var m: Redline
var cards: Control
var got := {}                    # "h0:1" (hand, place in it) or "d:0" -> Card
var show_t := 0.0                # s until the hand is counted, once it is over
var counted := true
var warm := 0.0                  # what the reactor shows, on its way to what it is

func felt() -> Color:
	return Color("#123f3a")

func begin():
	cards = Control.new()
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk.add_child(cards)
	desk.move_child(cards, live.get_index())
	var old := Redline.new()
	if old.load_(house.st().hand) and not old.over:       # you got up in the middle of it
		m = old
		counted = false
		say("Your hand is as you left it")
		_deal_out(false)
	else:
		say("Put your bet on the ring")
	refresh()

func lay():
	spots.clear()
	if m == null or m.over:
		spots["bet"] = Rect2(-300, -40, 600, 250)       # anywhere on your side
	_seat()

func takes(_k: String) -> bool:
	return counted

func refresh():
	if counted:
		if spots.is_empty():
			lay()
		buttons([["Clear", clear, false, bets.is_empty()], ["Repeat", again, false, before.is_empty()], ["Deal", deal, true, bets.is_empty()]])
	elif m.over:
		buttons([])
	else:
		var b: float = float(m.hand().bet)
		var can: bool = house.purse() >= b
		var l: Array = [["Double", double_up, false, not (can and m.can_double())], ["Stand", stand], ["Hit", hit, true]]
		if m.can_split():
			l.push_front(["Split", split, false, not can])
		buttons(l)

func deal(seed_ := -1):
	if not counted or bets.is_empty():
		return
	var n := put_down()
	if not house.take(id, n):
		return
	before = bets
	bets = {}
	for c in got.values():
		c.queue_free()
	got.clear()
	m = Redline.new()
	m.start(n, seed_ if seed_ >= 0 else randi() & 0x7fffffff)
	counted = false
	spots.clear()
	say("")
	_after(0.9)

func hit():
	m.hit()
	_after(0.45)

func stand():
	m.stand()
	_after(0.2)

func double_up():
	if house.take(id, m.hand().bet):
		m.double_up()
		_after(0.5)

func split():
	if house.take(id, m.hand().bet):
		m.split()
		_after(0.5)

## A move is made: pay at once if it was the last, show it in its own time.
func _after(wait_: float):
	if m.over:
		house.pay(id, m.paid)
		owed = m.paid
		house.st().hand = {}
		show_t = wait_ + 0.6 + 0.42 * maxi(0, m.house.size() - 2)
	else:
		house.st().hand = m.save()
	_deal_out(true)
	refresh()

func close():
	if m != null and not m.over:
		house.st().hand = m.save()
	super()

func play(dt: float):
	for c: Card in got.values():
		if c.wait > 0.0 and c.wait <= dt:
			g.audio.play("panel", Vector2.ZERO, -7.0)
		c.glide(dt, 11.0)
	warm = lerpf(warm, float(Redline.heat(m.hand().cards)) if m != null else 0.0, 1.0 - exp(-dt * 5.0))
	if m != null and m.over and not counted:
		show_t -= dt
		if show_t <= 0.0:
			_count()

func _count():
	counted = true
	var put := 0.0
	for h in m.hands:
		put += float(h.bet)
	var h: Dictionary = m.hands[0]
	var me := Redline.heat(h.cards)
	var it := Redline.heat(m.house)
	var what := ""
	if m.hands.size() > 1:
		what = "Both hands are played"
	elif Redline.perfect(h.cards):
		what = "A perfect burn"
	elif me > Redline.TOP:
		what = "Meltdown at %d" % me
	elif Redline.perfect(m.house):
		what = "The house has a perfect burn"
	elif it > Redline.TOP:
		what = "The house melts down at %d" % it
	else:
		what = "%d against %d" % [me, it]
	if me > Redline.TOP and m.hands.size() == 1:
		g.audio.play("explode", Vector2.ZERO, -9.0)
	lay()
	result(what, put, m.paid, on_screen(Vector2(0, 40)))
	refresh()

func tapped(_p: Vector2):
	if m != null and m.over and not counted:
		show_t = 0.0

# ---------------------------------------------------------------- the cards

func _deal_out(anew: bool):
	var n := 0
	var order: Array = []
	for i in range(2):
		for hi in range(m.hands.size()):
			order.append(["h%d" % hi, i])
		order.append(["d", i])
	for hi in range(m.hands.size()):
		for i in range(2, m.hands[hi].cards.size()):
			order.append(["h%d" % hi, i])
	for i in range(2, m.house.size()):
		order.append(["d", i])
	for o in order:
		var l: Array = m.house if o[0] == "d" else m.hands[int(o[0].substr(1))].cards
		if o[1] >= l.size():
			continue
		var key := "%s:%d" % o
		var c: Card = got.get(key)
		if c != null and c.c != l[o[1]]:         # it went over to the other hand
			c.queue_free()
			c = null
		if c == null:
			c = Card.new(l[o[1]])
			cards.add_child(c)
			c.position = DECK
			c.size = CARD * 0.7
			c.wait = (0.12 + n * 0.2 + (0.35 if o[0] == "d" and o[1] > 1 else 0.0)) if anew else 0.0
			n += 1
			got[key] = c
	_seat()

func _seat():
	if m == null or cards == null:
		return
	for key in got:
		var c: Card = got[key]
		var who: String = key.get_slice(":", 0)
		var i := int(key.get_slice(":", 1))
		var d := who == "d"
		var hi := 0 if d else int(who.substr(1))
		var l: Array = m.house if d else m.hands[hi].cards
		var step := _step(l.size(), d)
		c.goal = CARD
		c.to = Vector2((0.0 if d else _mid(hi)) + (i - (l.size() - 1) * 0.5) * step - CARD.x * 0.5, HOUSE_Y if d else MY_Y)
		c.lean = 0.0
		c.show_as(not d or i != 1 or m.over)

## The middle of a hand, and from card to card in it.
func _mid(hi: int) -> float:
	return 0.0 if m.hands.size() == 1 else (hi - 0.5) * APART

func _step(n: int, house_: bool) -> float:
	return minf(100.0, (190.0 if house_ else (110.0 if m.hands.size() > 1 else 240.0)) / maxf(1.0, n - 1.0))

# ------------------------------------------------------------------ drawing

func draw_live(ci: Control):
	_draw_gauge(ci)
	if m != null:
		var it := Redline.heat(m.house) if m.over else Redline.worth(m.house[0])
		_count_mark(ci, Vector2(-(m.house.size() - 1) * 0.5 * _step(m.house.size(), true) - 76.0, HOUSE_Y + 70.0), it, false)
		for hi in range(m.hands.size()):
			var l: Array = m.hands[hi].cards
			var side := -1.0 if hi == 0 else 1.0
			_count_mark(ci, Vector2(_mid(hi) + side * ((l.size() - 1) * 0.5 * _step(l.size(), false) + 76.0), MY_Y + 70.0), Redline.heat(l), not m.over and hi == m.at)
			if not counted or bets.is_empty():
				stack(ci, RING + Vector2(_mid(hi) * 0.4, 0), m.hands[hi].bet, 28.0)
	for b in bets:
		stack(ci, RING, bets[b], 28.0)

func _count_mark(ci: CanvasItem, p: Vector2, n: int, on: bool):
	ci.draw_circle(p, 25.0, Color(0.03, 0.05, 0.06, 0.85), true, -1.0, true)
	ci.draw_arc(p, 25.0, 0, TAU, 40, GOLD if on else Color(GOLD, 0.35), 3.0, true)
	write(ci, p, str(n), 28, HOT if n > Redline.TOP else (GOLD if n == Redline.TOP else PALE))

## The reactor on the table lights up with your hand; its last lamp is over the red line.
func _draw_gauge(ci: CanvasItem):
	var tan_: float = room.vox.view_tan if room != null else 0.9
	for i in range(7):
		var f := clampf(warm / 21.0 * 6.0 - i, 0.0, 1.0) if i < 6 else (1.0 if warm > 21.2 else 0.0)
		var z: float = (GAUGE[3] + i * 2.0) * 1.5 - TOP
		var col := HOT if i == 6 else SAFE.lerp(Color("#ffc24a"), clampf(i / 3.0, 0.0, 1.0)).lerp(HOT, clampf((i - 3) / 3.0, 0.0, 1.0))
		ci.draw_rect(Rect2(Vector2(GAUGE[0], GAUGE[2] - (z + 2.2) * tan_) * FINE, Vector2(GAUGE[1], 2.2 * tan_) * FINE), Color(col, 0.12 + f * (0.8 + 0.08 * sin(t * 6.0 + i))))
