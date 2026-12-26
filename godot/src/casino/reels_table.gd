extends "res://src/casino/table.gd"
## Ore Reels up close: three reels of real ore behind glass, the pot in lights
## above them and what pays beside them. The rules are reels.gd.

const Reels := preload("res://src/casino/reels.gd")
const STOP := [0.95, 1.45, 2.1]          # s until each reel stands
const RUN := 26.0                        # places a reel runs in a second
const LINE_COLS := ["#ffd27a", "#5fd6c0", "#ff7a6a", "#8fb4ff", "#d58cff"]

var case_ := Rect2()             # the reels, behind glass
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
	glass = _layer(_draw_glass)
	glass.clip_contents = true
	move_child(glass, live.get_index())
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

func lay():
	var h := area.size.y - 88.0 * k
	cell = Vector2(minf(h / 3.0 * 1.32, area.size.x * 0.17), h / 3.0)
	case_ = Rect2(area.position.x + 20.0 * k, area.position.y + 48.0 * k, cell.x * 3.0, h)
	spots.clear()
	spots["bet"] = Rect2(case_.position.x, case_.position.y, case_.size.x, case_.size.y)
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
				result(what, put, out_.won, case_.get_center())
				refresh()

func draw_back(ci: Control):
	# the cabinet
	var f := case_.grow(12.0 * k)
	Look.slab(ci, Rect2(f.position - Vector2(6, 38) * k, f.size + Vector2(12, 44) * k), Color("#5b2413"), 6.0, 26)
	ci.draw_style_box(Look.box(Color("#1a0c12"), GOLD, 2, 20), f)
	ci.draw_style_box(Look.box(Color("#0b0810"), Color(GOLD, 0.6), 1, 10), Rect2(case_.position - Vector2(0, 44.0 * k), Vector2(case_.size.x, 28.0 * k)))
	# what pays
	var x := case_.end.x + 58.0 * k
	var w := area.end.x - x
	var y := area.position.y + 4.0
	box(ci, Rect2(x - 10.0, y, w + 10.0, area.size.y - 32.0 * k), "", 14, Color(0, 0, 0, 0.30))
	write(ci, Vector2(x + 4.0, y + 15.0 * k), "Three on a line pay, times a fifth of your bet", 13, DIM, HORIZONTAL_ALIGNMENT_LEFT, w - 14.0)
	var rows := 5
	var h := (area.size.y - 32.0 * k - 34.0 * k) / rows
	var list := [[Reels.HOLE, "THE POT", "on the middle line"], [Reels.STAR, "x%d" % Reels.PAY[6], "stands for any ore"]]
	for i in range(5, -1, -1):
		list.append([i, "x%d" % Reels.PAY[i], Reels.ORES[i]])
	list.append([Reels.HOLE, "x%d" % Reels.PAIR, "two of them"])
	for i in range(list.size()):
		var p := Vector2(x + (i % 2) * w * 0.5, y + 28.0 * k + (i / 2) * h)
		symbol(ci, list[i][0], p + Vector2(24.0 * k, h * 0.5), minf(h, 50.0 * k))
		write(ci, p + Vector2(54.0 * k, h * 0.5 - 9.0 * k), list[i][1], 19, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
		write(ci, p + Vector2(54.0 * k, h * 0.5 + 9.0 * k), list[i][2], 13, DIM, HORIZONTAL_ALIGNMENT_LEFT, w * 0.5 - 56.0 * k)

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
	var f := case_.grow(12.0 * k)
	write(ci, case_.position + Vector2(10.0 * k, -30.0 * k), "THE POT", 15, Color("#ff7a5a"), HORIZONTAL_ALIGNMENT_LEFT)
	write(ci, Vector2(case_.end.x - 10.0 * k, case_.position.y - 30.0 * k), House.full(pot), 22, Color("#ffd27a"), HORIZONTAL_ALIGNMENT_RIGHT)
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
	# the lever
	var a := 0.9 * sin(clampf(spun / 0.5, 0.0, 1.0) * PI)
	var hub := Vector2(f.end.x + 10.0 * k, case_.get_center().y + 20.0 * k)
	var knob := hub + Vector2(12.0 + 8.0 * a, -92.0 + 130.0 * a) * k
	ci.draw_line(hub, knob, Color("#2a1a16"), 9.0 * k, true)
	ci.draw_line(hub, knob, Color("#c9ced8"), 5.0 * k, true)
	ci.draw_circle(hub, 11.0 * k, Color("#8a5a2a"), true, -1.0, true)
	ci.draw_circle(knob, 12.0 * k, Color("#b8302a"), true, -1.0, true)
	ci.draw_circle(knob - Vector2(3, 4) * k, 4.0 * k, Color("#ff9a8a"), true, -1.0, true)
	var bet: float = put_down() if not bets.is_empty() else (0.0 if before.is_empty() else _sum(before))
	draw_words(ci, Vector2((case_.end.x + 58.0 * k + area.end.x) * 0.5, area.end.y - 12.0 * k))
	write(ci, Vector2(case_.get_center().x, area.end.y - 9.0 * k), "Your bet: %s cr, on all five lines" % House.full(bet) if bet > 0.0 else "Tap the reels to put a chip in", 14, PALE, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 4)

static func _sum(d: Dictionary) -> float:
	var n := 0.0
	for b in d:
		n += float(d[b])
	return n
