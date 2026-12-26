extends "res://src/casino/table.gd"
## Redline's table: the house's cards at the top, yours below, and between the
## two a reactor that shows how hot your hand is. The rules are redline.gd.

const Redline := preload("res://src/casino/redline.gd")
const Card := preload("res://src/broadside/card.gd")
const SAFE := Color("#5fd6a0")
const HOT := Color("#ff5a3c")
const SHOE := Vector3(40, -46, T)
const GAUGE := Vector3(-46, -44, T)

var m: Redline
var cards: Control
var got := {}                    # "h0:1" (hand, place in it) or "d:0" -> Card
var show_t := 0.0                # s until the hand is counted, once it is over
var counted := true
var deck := Vector2.ZERO         # where cards come from
var warm := 0.0                  # what the reactor shows, on its way to what it is

func room():
	super()
	fore.put("shoe", "vx_seat_shoe", SHOE, {"yaw": 0.45, "k": 0.72})
	fore.put("gauge", "vx_seat_gauge", GAUGE, {"k": 0.66})

func draw_hud(ci: Control):
	_draw_gauge(ci)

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
	var w := area.size.x
	deck = in_picture(SHOE + Vector3(-2, 6, 0))
	spots.clear()
	if m == null or m.over:
		spots["bet"] = Rect2(Vector2(area.position.x + w * 0.5 - 62.0 * k, area.end.y - 116.0 * k), Vector2(124, 112) * k)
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
	touch(Vector3(4, -14, T + 1.5))
	m.hit()
	_after(0.45)

func stand():
	touch(Vector3(-6, -10, T + 3.0))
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
	dealer_does = "type"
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
	result(what, put, m.paid, Vector2(seen.x * 0.5, area.get_center().y + 30.0))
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
			c.position = deck
			c.wait = (0.12 + n * 0.2 + (0.35 if o[0] == "d" and o[1] > 1 else 0.0)) if anew else 0.0
			n += 1
			got[key] = c
	_seat()

func _seat():
	if m == null or cards == null:
		return
	var mid := seen.x * 0.5
	var y0 := area.position.y + 8.0 * k
	var y1 := area.end.y - 122.0 * k
	for key in got:
		var c: Card = got[key]
		var who: String = key.get_slice(":", 0)
		var i := int(key.get_slice(":", 1))
		var d := who == "d"
		var hi := 0 if d else int(who.substr(1))
		var l: Array = m.house if d else m.hands[hi].cards
		var step := k * minf(76.0, (220.0 if m.hands.size() > 1 and not d else 400.0) / maxf(1.0, l.size()))
		var x := mid + (0.0 if d or m.hands.size() == 1 else (hi - 0.5) * 290.0 * k)
		c.goal = Card.FULL * k * (1.1 if d else 1.24)
		c.to = Vector2(x + (i - l.size() * 0.5) * step, y0 if d else y1)
		c.lean = 0.0
		c.show_as(not d or i != 1 or m.over)

# ------------------------------------------------------------------ drawing

func draw_back(ci: Control):
	write(ci, Vector2(seen.x * 0.5, area.get_center().y - 14.0 * k), "The house draws to 16 and stands on 17. A perfect burn pays 3 for 2.", 18, Color(GOLD, 0.75))
	ci.draw_arc(Vector2(seen.x * 0.5, area.get_center().y - 700.0 * k), 666.0 * k, PI * 0.5 - 0.36, PI * 0.5 + 0.36, 60, Color(GOLD, 0.4), 1.5, true)

func draw_live(ci: Control):
	if counted:
		var p: Vector2 = Vector2(seen.x * 0.5, area.end.y - 60.0 * k)
		if m == null:
			ci.draw_arc(p, 46.0 * k, 0, TAU, 60, GOLD, 2.0, true)
			ci.draw_arc(p, 40.0 * k, 0, TAU, 60, Color(GOLD, 0.4), 1.0, true)
			if bets.is_empty():
				write(ci, p, "YOUR BET", 14, GOLD)
	var mid := seen.x * 0.5
	if m != null:
		var hidden: bool = not m.over
		var it := Redline.worth(m.house[0]) if hidden else Redline.heat(m.house)
		_count_mark(ci, Vector2(mid - 220.0 * k, area.position.y + 54.0 * k), it, "House", false)
		for hi in range(m.hands.size()):
			var h: Dictionary = m.hands[hi]
			var x := mid + (0.0 if m.hands.size() == 1 else (hi - 0.5) * 290.0 * k)
			var on: bool = not m.over and hi == m.at
			var at := Vector2(mid - 220.0 * k, area.end.y - 66.0 * k) if m.hands.size() == 1 else Vector2(x + (hi - 0.5) * 300.0 * k, area.end.y - 66.0 * k)
			_count_mark(ci, at, Redline.heat(h.cards), "You" if m.hands.size() == 1 else "Hand %d" % (hi + 1), on)
			if not (counted and not bets.is_empty()):
				stack(ci, Vector2(x + (210.0 * k if m.hands.size() == 1 else 0.0), area.end.y - (60.0 if m.hands.size() == 1 else 8.0) * k), h.bet, 17.0)
	for b in bets:
		stack(ci, Vector2(mid + (210.0 * k if m != null else 0.0), area.end.y - 60.0 * k), bets[b], 18.0)

func _count_mark(ci: CanvasItem, p: Vector2, n: int, who: String, on: bool):
	var col := HOT if n > Redline.TOP else (GOLD if n == Redline.TOP else PALE)
	var f := 1.3 if who == "House" else 1.0      # it lies further off
	ci.draw_circle(p, 25.0 * f * k, Color(0.03, 0.05, 0.06, 0.85), true, -1.0, true)
	ci.draw_arc(p, 25.0 * f * k, 0, TAU, 40, GOLD if on else Color(GOLD, 0.35), 2.0, true)
	write(ci, p, str(n), 25.0 * f, col)
	write(ci, p + Vector2(0, 38.0 * f * k), who, 14.0 * f, PALE)

## The reactor's light, in its frame on the table: it climbs to the red line at 21.
func _draw_gauge(ci: CanvasItem):
	var f := clampf(warm / 24.0, 0.0, 1.0)
	var bar_ := func(z0: float, z1: float, w: float, col: Color):
		var p := GAUGE + Vector3(0, 1.7, 0)
		ci.draw_colored_polygon(PackedVector2Array([near.at(p + Vector3(-w, 0, z0)), near.at(p + Vector3(w, 0, z0)), near.at(p + Vector3(w, 0, z1)), near.at(p + Vector3(-w, 0, z1))]), col)
	bar_.call(2.3, 18.9, 1.6, Color("#06090c"))
	for i in range(24):
		var col := SAFE.lerp(Color("#ffc24a"), clampf(i / 15.0, 0.0, 1.0)).lerp(HOT, smoothstep(15.0, 21.0, float(i)))
		var lit := i / 24.0 < f - 0.01
		if lit:
			col *= Color(1, 1, 1) * (0.86 + 0.14 * sin(t * 6.0 + i * 0.8))
			col.a = 1.0
		bar_.call(2.4 + i * 0.68, 2.92 + i * 0.68, 1.45, col if lit else Color(col, 0.14))
	var c := near.at(GAUGE + Vector3(0, 1.7, 2.4 + maxf(1.0, f * 24.0) * 0.34))
	for i in range(4):
		ci.draw_circle(c, near.scale_at(GAUGE) * (9.0 - i * 1.8), Color(SAFE.lerp(HOT, smoothstep(0.5, 0.9, f)), 0.045), true, -1.0, true)
	bar_.call(2.4 + 21 * 0.68, 2.75 + 21 * 0.68, 2.6, HOT)
	write(ci, near.at(GAUGE + Vector3(4.6, 1.7, 2.6 + 21 * 0.68)), "21", 17, HOT, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 4)
