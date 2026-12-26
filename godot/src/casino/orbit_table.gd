extends "res://src/casino/table.gd"
## Orbit's table: the wheel on the left, its star burning in the middle, the
## numbers on the right. The rules are orbit.gd.

const Orbit := preload("res://src/casino/orbit.gd")
const SPIN := 6.2                # s until the moon lies still
const TURNS := 7.0               # it makes, against the wheel

var c := Vector2.ZERO            # the wheel's middle
var r := 190.0
var wheel: Control
var turn := 0.0
var u := 1.0                     # how far the spin is, 1: at rest
var pocket := 0
var from := 0.0
var won := 0.0
var put := 0.0
var past: Array = []             # the last ones, newest first
var ticks := 0

func room():
	table_room([["coat", 31, Vector3(-60, -36, 11), 0.35], ["racer", 52, Vector3(61, -36, 11), PI - 0.35]])
	dealer = Folk.make("blazer", 34, 9)
	dealer_at = Vector3(15, -65, 5)

## What stands on the wheel: its rim and the star, which stay, and the ball.
func set_wheel():
	var mid := in_room(c)
	var o := {"k": r * CLOTH.size.x / seen.x / 29.0}
	fore.put("bowl", "vx_seat_bowl", mid, o)
	fore.put("star", "vx_seat_star", mid, {"k": o.k, "order": 60.0})
	fore.drop("glass")
	redo(fore)

func move_room(_dt: float):
	if put > 0.0:
		var m := moon()
		var hop := absf(sin(clampf((u - 0.72) / 0.28, 0.0, 1.0) * PI * 3.0)) * (1.0 - u) * 14.0
		near.put("moon", "vx_seat_moon", in_room(m, 0.6 * smoothstep(0.93, 0.55, u) + hop), {"order": 86.0 + (6.0 if m.y > c.y else -2.0), "yaw": t * 5.0})

func draw_hud(ci: Control):
	var p := near.at(in_room(c, 8.6))
	var s := near.scale_at(in_room(c)) * r / 290.0
	for i in range(8):
		ci.draw_circle(p, s * (20.0 + 0.6 * sin(t * 1.9) - i * 2.1), Color(1.0, 0.55 + i * 0.04, 0.2 + i * 0.05, 0.035), true, -1.0, true)
	for i in range(past.size()):         # the last ones, up beside the way out
		p = Vector2(inset.x + out.position.x + out.size.x + (20.0 + i * 26.0) * k, 25.0 * k)
		if p.x > scr.x * 0.5 - 60.0 * k:
			break
		ci.draw_circle(p, 11.0 * k, NIGHT if past[i] == 0 else (EMBER if Orbit.ember(past[i]) else ICE), true, -1.0, true)
		if past[i] == 0:
			_hole(ci, p, 9.0 * k)
		else:
			write(ci, p, str(past[i]), 13)

func begin():
	wheel = _layer(_draw_wheel)
	desk.move_child(wheel, live.get_index())
	_seat_wheel()
	pocket = Orbit.RING[randi() % Orbit.POCKETS]
	say("Put your chips down")
	refresh()

func lay():
	r = minf(area.size.y * 0.5 - 4.0, area.size.x * 0.215)
	c = Vector2(area.position.x + r + 4.0, area.get_center().y)
	var x0 := c.x + r + 22.0
	var w := area.end.x - x0
	var y0 := area.position.y
	var h := area.size.y / 3.78       # the rows further off are deeper, to look as deep
	var hole := 46.0 * k
	var third := 66.0 * k
	var cw := (w - hole - third - 4.0) / 8.0
	spots.clear()
	spots["n0"] = Rect2(x0, y0, hole - 4.0, h * 3.0 - 4.0)
	for n in range(24):
		spots["n%d" % (n + 1)] = Rect2(x0 + hole + (n % 8) * cw, y0 + (n / 8) * h, cw - 4.0, h - 4.0)
	for i in range(3):
		spots["t%d" % i] = Rect2(x0 + hole + 8.0 * cw + 4.0, y0 + i * h, third - 4.0, h - 4.0)
	for i in range(6):
		var hw := (w - hole - 58.0) / 6.0     # near you less of the cloth is in sight
		spots[Orbit.HALVES[i]] = Rect2(x0 + hole + i * hw, y0 + 4.0 + 3.0 * h, hw - 4.0, h * 0.78 - 4.0)
	_seat_wheel()

func _seat_wheel():
	set_wheel()
	if wheel != null:
		wheel.position = c
		wheel.queue_redraw()

func takes(_k: String) -> bool:
	return u >= 1.0

func refresh():
	buttons([] if u < 1.0 else [["Clear", clear, false, bets.is_empty()], ["Repeat", again, false, before.is_empty()], ["Spin", spin, true, bets.is_empty()]])

func spin(where := -1):
	if u < 1.0 or bets.is_empty():
		return
	put = put_down()
	if not house.take(id, put):
		say("Not enough credits", Color("#ff9a7a"))
		return
	pocket = where if where >= 0 else randi() % Orbit.POCKETS
	won = Orbit.pay(bets, pocket)
	house.pay(id, won)
	owed = won
	before = bets
	_played = bets
	bets = {}
	u = 0.0
	from = randf() * TAU
	ticks = 0
	say("The moon is away")
	dealer_does = "type"
	g.audio.play("pl_cue", Vector2.ZERO)
	refresh()

var _played := {}                # lie on the table until the moon is down

func tapped(_p: Vector2):
	if u < 0.8:
		u = 0.8                      # hurry it

func play(dt: float):
	turn = fposmod(turn + dt * (0.22 + 0.9 * sin(minf(u, 1.0) * PI)), TAU)
	if wheel != null:
		wheel.rotation = turn
	if u >= 1.0:
		return
	u = minf(1.0, u + dt / SPIN)
	# it rattles over the ribs as it comes down
	var n := int(_way() / (TAU / 25.0))
	if u > 0.62 and n != ticks:
		ticks = n
		g.audio.play("pl_ball", Vector2.ZERO, -8.0)
	if u >= 1.0:
		past.push_front(pocket)
		past = past.slice(0, 9)
		_played = {}
		g.audio.play("explode" if pocket == 0 else "pl_pot", Vector2.ZERO, -8.0 if pocket == 0 else 0.0)
		result(Orbit.words(pocket), put, won, c - Vector2(0, r * 0.2))
		refresh()

## How far the moon still has to go round, in radians.
func _way() -> float:
	return (TURNS * TAU + from) * pow(1.0 - u, 2.1)

func _slot(n: int) -> float:
	return Orbit.RING.find(n) * TAU / Orbit.POCKETS - PI * 0.5

func moon() -> Vector2:
	var a := turn + _slot(pocket) - _way()
	var fall := smoothstep(0.55, 0.93, u)
	var hop := absf(sin(clampf((u - 0.72) / 0.28, 0.0, 1.0) * PI * 3.0)) * (1.0 - u) * 0.35
	return c + Vector2.from_angle(a) * r * lerpf(0.905, 0.655, clampf(fall - hop, 0.0, 1.0))

static func ring(n: int, r0: float, r1: float, a0: float, a1: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(n + 1):
		pts.append(Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * r1)
	for i in range(n, -1, -1):
		pts.append(Vector2.from_angle(lerpf(a0, a1, float(i) / n)) * r0)
	return pts

func draw_back(ci: Control):
	# the bowl stands still, only the wheel in it turns
	ci.draw_circle(c + Vector2(2, 5), r + 2.0, Color(0, 0, 0, 0.35), true, -1.0, true)
	ci.draw_circle(c, r, Color("#4a2415"), true, -1.0, true)
	ci.draw_circle(c, r * 0.975, Color("#6b3820"), true, -1.0, true)
	for i in range(28):
		ci.draw_arc(c, r * (0.955 - i * 0.001), i * 0.9, i * 0.9 + 1.6, 24, Color(0.2, 0.09, 0.04, 0.25), 1.0, true)
	ci.draw_arc(c, r * 0.945, 0, TAU, 96, Color(GOLD, 0.9), 2.0, true)
	ci.draw_circle(c, r * 0.935, Color("#120c18"), true, -1.0, true)
	ci.draw_arc(c, r * 0.905, 0, TAU, 96, Color(1, 1, 1, 0.07), r * 0.05, true)
	for s in spots:
		var q: Rect2 = spots[s]
		if s == "n0":
			ci.draw_style_box(Look.box(Color("#07050c"), Color(GOLD, 0.7), 1, 9), q)
			_hole(ci, q.get_center() - Vector2(0, 12.0 * k), q.size.x * 0.40)
			write(ci, Vector2(q.get_center().x, q.end.y - 18.0 * k), "x24", 13, DIM)
		elif s.begins_with("n"):
			var n := int(s.substr(1))
			ci.draw_style_box(Look.box(EMBER.darkened(0.12) if Orbit.ember(n) else ICE.darkened(0.12), Color(GOLD, 0.45), 1, 9), q)
			write(ci, q.get_center(), str(n), 24)
		elif s.begins_with("t"):
			var i := int(s.substr(1))
			box(ci, q, "", 14)
			write(ci, q.get_center() - Vector2(0, 11.0 * k), "%d-%d" % [i * 8 + 1, i * 8 + 8], 20)
			write(ci, q.get_center() + Vector2(0, 13.0 * k), "x3", 18, DIM)
		else:
			var fill: Color = {"ember": EMBER.darkened(0.12), "ice": ICE.darkened(0.12)}.get(s, Color(0, 0, 0, 0.16))
			ci.draw_style_box(Look.box(fill, Color(GOLD, 0.55), 1, 9), q)
			write(ci, q.get_center() - Vector2(0, 9.0 * k), {"low": "1-12", "high": "13-24"}.get(s, s.capitalize()), 16)
			write(ci, q.get_center() + Vector2(0, 10.0 * k), "x2", 13, DIM)

func _hole(ci: CanvasItem, p: Vector2, n: float):
	for i in range(5):
		ci.draw_arc(p, n * (1.0 - i * 0.07), 0.6 + i * 0.5, 0.6 + i * 0.5 + TAU * 0.75, 30, Color(1.0, 0.62 + i * 0.07, 0.25 + i * 0.12, 0.75 - i * 0.1), 1.6, true)
	ci.draw_circle(p, n * 0.62, Color.BLACK, true, -1.0, true)
	ci.draw_arc(p, n * 0.64, 0, TAU, 30, Color("#ffe6b8"), 1.2, true)

func _draw_wheel():
	var w := wheel
	var step := TAU / Orbit.POCKETS
	for i in range(Orbit.POCKETS):
		var n: int = Orbit.RING[i]
		var a := i * step - PI * 0.5
		var col := Color("#07050c") if n == 0 else (EMBER if Orbit.ember(n) else ICE)
		w.draw_colored_polygon(ring(5, r * 0.735, r * 0.865, a - step * 0.5, a + step * 0.5), col)
		w.draw_colored_polygon(ring(5, r * 0.565, r * 0.735, a - step * 0.5, a + step * 0.5), col.darkened(0.45))
	for i in range(Orbit.POCKETS):
		var d := Vector2.from_angle((i + 0.5) * step - PI * 0.5)
		w.draw_line(d * r * 0.565, d * r * 0.865, GOLD, 1.6, true)
	for q in [[0.865, 2.6], [0.735, 1.4], [0.565, 2.6]]:
		w.draw_arc(Vector2.ZERO, r * q[0], 0, TAU, 96, GOLD, q[1], true)
	for i in range(Orbit.POCKETS):
		var n: int = Orbit.RING[i]
		var a := i * step - PI * 0.5
		w.draw_set_transform(Vector2.from_angle(a) * r * 0.80, a + PI * 0.5)
		if n == 0:
			_hole(w, Vector2.ZERO, r * 0.055)
		else:
			write(w, Vector2.ZERO, str(n), r * 0.095 / k, Color.WHITE)
	w.draw_set_transform(Vector2.ZERO)
	# the floor of it, sloping up to the star
	for i in range(12):
		w.draw_circle(Vector2.ZERO, r * (0.55 - i * 0.022), Color("#1a1024").lerp(Color("#6a3416"), i / 12.0), true, -1.0, true)
	for i in range(10):
		var d := Vector2.from_angle(i * TAU / 10.0)
		w.draw_line(d * r * 0.24, d * r * 0.55, Color(GOLD, 0.28), 1.0, true)

func draw_live(ci: Control):
	# the star, and two planets that go round it whatever the wheel does
	for i in range(7):
		ci.draw_circle(c, r * (0.40 - i * 0.035), Color(1.0, 0.55 + i * 0.05, 0.2 + i * 0.07, 0.07), true, -1.0, true)
	for q in [[0.27, 0.9, 0.022, Color("#5fbfae")], [0.40, -0.52, 0.034, Color("#d08a4e")]]:
		ci.draw_arc(c, r * q[0], 0, TAU, 60, Color(GOLD, 0.35), 1.0, true)
		var p: Vector2 = c + Vector2.from_angle(t * q[1]) * r * q[0]
		ci.draw_circle(p, r * q[2], q[3], true, -1.0, true)
		ci.draw_circle(p + (c - p).normalized() * r * q[2] * 0.3, r * q[2] * 0.6, (q[3] as Color).lightened(0.35), true, -1.0, true)
	if put > 0.0:
		var m := moon()
		if u < 0.7:                      # what it trails while it flies
			for i in range(14):
				var a := (m - c).angle() - i * 0.045 * (1.0 - u)
				ci.draw_circle(c + Vector2.from_angle(a) * (m - c).length(), r * 0.03 * (1.0 - i / 15.0), Color(0.8, 0.9, 1.0, 0.16), true, -1.0, true)
		ci.draw_circle(m + Vector2(1.5, 3), r * 0.036, Color(0, 0, 0, 0.45), true, -1.0, true)
	if u >= 1.0 and not past.is_empty() and words_t < 3.0 and spots.has("n%d" % past[0]):
		var q: Rect2 = spots["n%d" % past[0]]
		ci.draw_rect(q.grow(1.0), Color(1.0, 0.9, 0.6, 0.55 + 0.45 * sin(words_t * 9.0)), false, 3.0)
	for d in [bets, _played]:
		for b in d:
			var q: Rect2 = spots[b]
			stack(ci, Vector2(q.get_center().x, q.end.y - 15.0 * k), d[b])
