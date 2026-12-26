extends "res://src/casino/table.gd"
## Ore Reels, on the stool before a machine in the hall: its reels turn behind its
## own glass, with the pot in lights above them, and you pull its lever. What pays
## stands at the edge of the screen. The rules are reels.gd.

const Reels := preload("res://src/casino/reels.gd")
const STOP := [0.95, 1.45, 2.1]          # s until each reel stands
const RUN := 26.0                        # places a reel runs in a second
const LINE_COLS := ["#ffd27a", "#5fd6c0", "#ff7a6a", "#8fb4ff", "#d58cff"]

const HUB := Vector3(17, 1, 27)          # the lever's foot, from the machine's

var case_ := Rect2(-112, -150, 224, 300)     # the reels, behind glass (art/voxel/pipeline/casino.py reel)
var glass: Control
var cell := Vector2.ZERO
var stops := [6, 9, 12]
var spun := 9.0                  # s since the lever
var out_ := {}
var put := 0.0
var pot := 0.0                   # as the lights show it
var pics := {}

func felt() -> Color:
	return Color("#3a1230")

func begin():
	glass = _layer(_draw_glass, desk)
	glass.clip_contents = true
	desk.move_child(glass, live.get_index())
	lay()
	pot = float(house.st().pot)
	stops = [randi() % 23, randi() % 23, randi() % 23]
	if g.get("vworld") != null and g.vworld != null:
		for i in range(6):
			var r := _res(i)
			pics[i] = g.vworld.thumb(g.vworld.ore_name(r, 8), Vector2i(72, 72), -0.4, Color(r / 255.0, 0, 0, 1))
	say("Put your bet in and pull")
	refresh()

func _res(i: int) -> int:
	for r in range(g.db.data.RES.size()):
		if str(g.db.data.RES[r].name) == Reels.ORES[i]:
			return r
	return i

func lies() -> Vector2:
	return Vector2(0, 3)

func rise() -> float:
	return 40.5

func upright() -> bool:
	return true

func span() -> Vector2:
	return Vector2(480, 460)

func view() -> Vector3:
	return Vector3(116, 62, -21)

func lay():
	cell = case_.size / 3.0
	spots.clear()
	spots["bet"] = case_.grow(16.0)
	if glass != null:
		glass.position = case_.position
		glass.size = case_.size

func busy() -> bool:
	return spun < STOP[2]

func takes(_k: String) -> bool:
	return not busy()

func refresh():
	buttons([] if busy() else [["Clear", clear, false, bets.is_empty()], ["Pull", pull, true, bets.is_empty() and before.is_empty()]])

## Pull again without touching your chips: the same bet goes in.
func pull(where := []):
	if busy():
		return
	if bets.is_empty():
		again()
	if bets.is_empty():
		return
	put = put_down()
	var s: Array = where if not where.is_empty() else [randi() % 23, randi() % 23, randi() % 23]
	out_ = house.spin(put, s)
	if out_.is_empty():
		return
	stops = s
	owed = out_.won
	before = bets
	bets = {}
	spun = 0.0
	say("")
	g.audio.play("ar_coin", Vector2.ZERO)
	refresh()

func tapped(_p: Vector2):
	if busy() and spun > 0.3:
		spun = maxf(spun, STOP[2] - 0.05)

func play(dt: float):
	pot = move_toward(pot, float(house.st().pot), dt * maxf(20.0, absf(pot - float(house.st().pot)) * 3.0))
	var b := spun
	spun = minf(spun + dt, 99.0)
	for i in range(3):
		if b < STOP[i] and spun >= STOP[i]:
			g.audio.play("pl_ball", Vector2.ZERO)
			if i == 2:
				var what := "THE POT IS YOURS" if out_.pot else ("Nothing this time" if out_.won <= 0.0 else ("%d lines" % out_.lines.size() if out_.lines.size() > 1 else "A line of three" if out_.times != Reels.PAIR else "Two black holes"))
				result(what, put, out_.won, on_screen(Vector2.ZERO))
				refresh()

func draw_things(v):
	var a := 1.15 * sin(clampf(spun / 0.55, 0.0, 1.0) * PI)       # it comes towards you
	v.put_limb("vx_seat_lever", Vector3(place.x, place.y, room.floor_z(place)) + HUB, Basis(Vector3(1, 0, 0), -a), Vector3.ZERO, 0.8, 0.0, place.y + 6.0)
	var bet := _bet()
	if bet > 0.0:                        # your bet waits by the tray
		for i in range(clampi(int(log(bet) / log(10.0)) + 1, 1, 7)):
			v.put("vx_seat_chip_%d" % mini(4, int(log(bet) / log(10.0))), place + Vector2(-11.5, 6), i * 0.7, 0.8, Color(0, 0, 0, 1), room.floor_z(place) + 21.0 + i * 1.0, place.y + 7.0 + i * 0.01)

func _bet() -> float:
	return put_down() if not bets.is_empty() else (0.0 if before.is_empty() else _sum(before))

## What pays, at the right of the screen.
func draw_hud(ci: Control):
	var w := 236.0 * k
	var h := 36.0 * k
	var r := Rect2(seen.x - inset.y - 12.0 - w, 8.0 * k, w, h * 5.0 + 58.0 * k)
	_plate(r)
	write(ci, r.position + Vector2(12, 14) * k, "Three on a line pay, times a fifth of your bet", 10.5, DIM, HORIZONTAL_ALIGNMENT_LEFT)
	var list := [[Reels.HOLE, "THE POT", "middle line"], [Reels.STAR, "x%d" % Reels.PAY[6], "any ore"]]
	for i in range(5, -1, -1):
		list.append([i, "x%d" % Reels.PAY[i], Reels.ORES[i]])
	list.append([Reels.HOLE, "x%d" % Reels.PAIR, "two of them"])
	for i in range(list.size()):
		var p := r.position + Vector2((i % 2) * w * 0.5 + 4.0 * k, 26.0 * k + (i / 2) * h)
		symbol(ci, list[i][0], p + Vector2(20.0 * k, h * 0.5), 34.0 * k)
		write(ci, p + Vector2(42.0 * k, h * 0.5 - 7.0 * k), list[i][1], 15, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		write(ci, p + Vector2(42.0 * k, h * 0.5 + 8.0 * k), list[i][2], 11, PALE, HORIZONTAL_ALIGNMENT_LEFT, w * 0.5 - 46.0 * k)
	var bet := _bet()
	write(ci, Vector2(r.get_center().x, r.end.y - 14.0 * k), "Your bet: %s cr on five lines" % House.full(bet) if bet > 0.0 else "Tap the reels to put a chip in", 13, PALE)

func symbol(ci: CanvasItem, s: int, p: Vector2, n: float):
	if s < 6:
		if pics.get(s) != null:
			ci.draw_texture_rect(pics[s], Rect2(p - Vector2(n, n) * 0.62, Vector2(n, n) * 1.24), false)
		return
	if s == Reels.STAR:
		for i in range(5):
			ci.draw_circle(p, n * (0.52 - i * 0.05), Color(1.0, 0.6 + i * 0.05, 0.2 + i * 0.06, 0.14), true, -1.0, true)
		ci.draw_circle(p, n * 0.27, Color("#ffb347"), true, -1.0, true)
		ci.draw_circle(p, n * 0.21, Color("#fff0c0"), true, -1.0, true)
		return
	for i in range(6):
		ci.draw_arc(p, n * (0.46 - i * 0.03), 0.5 + i * 0.5, 0.5 + i * 0.5 + TAU * 0.72, 32, Color(1.0, 0.6 + i * 0.06, 0.25 + i * 0.1, 0.8 - i * 0.08), n * 0.032, true)
	ci.draw_circle(p, n * 0.27, Color.BLACK, true, -1.0, true)
	ci.draw_arc(p, n * 0.28, 0, TAU, 32, Color("#ffe6b8"), n * 0.03, true)

## Where reel i is, in places: it runs on and comes to rest with a small kick.
func _at(i: int) -> float:
	var d: float = STOP[i] - spun
	if d > 0.0:
		return stops[i] - d * RUN * minf(1.0, 0.35 + d) - 0.0
	return stops[i] + 0.10 * exp(d * 9.0) * sin(-d * 26.0)

func _draw_glass():
	var ci := glass
	ci.draw_rect(Rect2(Vector2.ZERO, case_.size), Color("#1a0c12"))
	for i in range(3):
		var r := Rect2(i * cell.x + 3.0, 0.0, cell.x - 6.0, case_.size.y)
		ci.draw_rect(r, Color("#e8dcc4"))
		var a := _at(i)
		var fast: bool = STOP[i] - spun > 0.25
		for row in range(-1, 4):
			var s := Reels.at(i, floori(a), row)
			var y := r.position.y + (row + 0.5 - (a - floorf(a))) * cell.y
			if y < r.position.y - cell.y * 0.5 or y > r.end.y + cell.y * 0.5:
				continue
			var p := Vector2(r.get_center().x, y)
			if fast:                     # too fast to read
				symbol(ci, s, p - Vector2(0, cell.y * 0.16), cell.y * 0.7)
				symbol(ci, s, p + Vector2(0, cell.y * 0.16), cell.y * 0.7)
			else:
				symbol(ci, s, p, cell.y * 0.78)
		for n in range(14):              # the reel is round: dark at the top and the foot
			var f := 1.0 - n / 14.0
			for y in [r.position.y + n * 4.0, r.end.y - (n + 1) * 4.0]:
				ci.draw_rect(Rect2(r.position.x, y, r.size.x, 4.0), Color(0.10, 0.03, 0.05, 0.75 * f * f))

func draw_live(ci: Control):
	glass.queue_redraw()
	write(ci, Vector2(0, case_.position.y - 57.0), House.full(pot), 40, Color("#ffd27a"))
	if not busy() and not out_.is_empty():
		for i in range(out_.lines.size()):
			var l: Array = Reels.LINES[out_.lines[i][0]]
			var pts := PackedVector2Array([Vector2(case_.position.x - 10.0, case_.position.y + (l[0] + 0.5) * cell.y)])
			for n in range(3):
				pts.append(case_.position + Vector2((n + 0.5) * cell.x, (l[n] + 0.5) * cell.y))
			pts.append(Vector2(case_.end.x + 10.0, case_.position.y + (l[2] + 0.5) * cell.y))
			var on := 0.55 + 0.45 * sin(words_t * 7.0 - i * 1.3)
			ci.draw_polyline(pts, Color(0.1, 0.02, 0.05, 0.7 * on), 8.0, true)
			ci.draw_polyline(pts, Color(Color(LINE_COLS[out_.lines[i][0]]), on), 4.0, true)

static func _sum(d: Dictionary) -> float:
	var n := 0.0
	for b in d:
		n += float(d[b])
	return n
