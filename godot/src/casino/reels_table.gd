extends "res://src/casino/table.gd"
## Ore Reels from its stool: three reels of real ore behind glass, what pays at
## both sides of them, the pot in lights above, a desk with your chips on it and
## a lever to pull. The rules are reels.gd.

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
const GLASS := Rect2(-23, 34.6, 46, 25.6)        # x and z of the window
const DEPTH := -11.4                              # and how far away it is
const HUB := Vector3(31.5, -8, 33)               # the lever's foot

func picture() -> Vector2:
	return Vector2(1104, 614)

func room():
	far.eye = Vector3(0, 31, 50)
	far.pitch = 0.17
	far.wide = 0.80
	hand = Vector3(15, 5, 27)
	hall()
	for i in range(-1, 2):
		var x := i * 68.0
		var a := {"air": Vector3.ONE * (1.0 if i == 0 else 0.8)}
		far.put("lo%d" % i, "vx_seat_reel_lo", Vector3(x, -14, 0), a)
		far.put("hi%d" % i, "vx_seat_reel_hi", Vector3(x, -14, 33.5), a)
		if i != 0:
			far.put("lever%d" % i, "vx_seat_lever", Vector3(x, 0, 0) + HUB, a)
			far.plane("glass%d" % i, null, Vector3(x + GLASS.position.x, DEPTH - 0.4, GLASS.end.y), Vector3(GLASS.size.x, 0, 0), Vector3(0, 0, -GLASS.size.y), {"kind": 2, "order": 8.0})
	near.plane("cloth", pane.get_texture(), Vector3(GLASS.position.x, DEPTH, GLASS.end.y), Vector3(GLASS.size.x, 0, 0), Vector3(0, 0, -GLASS.size.y))

func margin() -> Rect2:
	return Rect2(Vector2.ZERO, seen)

func says() -> bool:
	return false

func named() -> bool:
	return false

func in_room(p: Vector2, z := 0.0) -> Vector3:
	return Vector3(GLASS.position.x + p.x / seen.x * GLASS.size.x, DEPTH + z, GLASS.end.y - p.y / seen.y * GLASS.size.y)

func chip_spot(i: int) -> Vector3:
	return Vector3(-22.0 + i * 5.0, -2.5, 28.6)

func reach_for(_key: String) -> Vector3:
	return Vector3(12, 2, 27)

func move_room(_dt: float):
	var a := 1.15 * sin(clampf(spun / 0.55, 0.0, 1.0) * PI)       # it comes towards you
	near.put("lever", "vx_seat_lever", HUB, {"way": Basis(Vector3(1, 0, 0), -a)})

func felt() -> Color:
	return Color("#3a1230")

func begin():
	glass = _layer(_draw_glass)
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

func lay():
	case_ = Rect2(seen.x * 0.17, 0.0, seen.x * 0.66, seen.y)
	cell = case_.size / 3.0
	spots.clear()
	spots["bet"] = Rect2(Vector2.ZERO, seen)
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
	touch(HUB + Vector3(-1, 3, 14))
	say("")
	g.audio.play("ar_coin", Vector2.ZERO)
	refresh()

## The red button on the desk and the lever do what the lit button does.
func at_button(p: Vector2) -> bool:
	return Rect2(near.at(Vector3(8, -9, 29)), Vector2.ZERO).expand(near.at(Vector3(23, -4, 27))).grow(8.0 * sk).has_point(p)

func at_lever(p: Vector2) -> bool:
	return p.distance_to(near.at(HUB + Vector3(0, 0, 22))) < 6.0 * near.scale_at(HUB)

func tapped(p: Vector2):
	if busy():
		if spun > 0.3:
			spun = maxf(spun, STOP[2] - 0.05)
	elif main.is_valid() and (at_button(p) or at_lever(p)):
		main.call()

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

## What pays, on lit glass at both sides of the reels.
func draw_back(ci: Control):
	ci.draw_rect(Rect2(Vector2.ZERO, seen), Color("#1c0812"))
	var w := case_.position.x
	var list := [[Reels.HOLE, "POT"], [Reels.STAR, "x%d" % Reels.PAY[6]], [5, "x%d" % Reels.PAY[5]], [4, "x%d" % Reels.PAY[4]], [Reels.HOLE, "x%d" % Reels.PAIR], [3, "x%d" % Reels.PAY[3]], [2, "x%d" % Reels.PAY[2]], [1, "x%d" % Reels.PAY[1]], [0, "x%d" % Reels.PAY[0]]]
	for side in range(2):
		var x := 0.0 if side == 0 else case_.end.x
		for i in range(8):               # the lamp behind it
			ci.draw_rect(Rect2(x + 6.0 + i * 3.0, 6.0 + i * 3.0, w - 12.0 - i * 6.0, seen.y - 12.0 - i * 6.0), Color(1.0, 0.42, 0.22, 0.05))
		var some: Array = list.slice(0, 4) if side == 0 else list.slice(4)
		var h := (seen.y - 12.0) / some.size()
		for i in range(some.size()):
			var y := 6.0 + (i + 0.5) * h
			var n := minf(h * 0.8, 84.0)
			symbol(ci, some[i][0], Vector2(x + w * 0.30, y), n)
			if side == 1 and i == 0:
				symbol(ci, some[i][0], Vector2(x + w * 0.30, y) + Vector2(16, 8), n * 0.8)
			write(ci, Vector2(x + w * 0.55, y), some[i][1], 28, Color("#ffd98a"), HORIZONTAL_ALIGNMENT_LEFT, 0.0, 4)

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
				symbol(ci, s, p - Vector2(0, cell.y * 0.16), minf(cell.x, cell.y) * 0.74)
				symbol(ci, s, p + Vector2(0, cell.y * 0.16), minf(cell.x, cell.y) * 0.74)
			else:
				symbol(ci, s, p, minf(cell.x, cell.y) * 0.80)
		for n in range(26):              # the reel is round: dark at the top and the foot
			var f := 1.0 - n / 26.0
			for y in [r.position.y + n * 5.0, r.end.y - (n + 1) * 5.0]:
				ci.draw_rect(Rect2(r.position.x, y, r.size.x, 5.0), Color(0.10, 0.03, 0.05, 0.75 * f * f))

func draw_live(ci: Control):
	glass.queue_redraw()
	if not busy() and not out_.is_empty():
		for i in range(out_.lines.size()):
			var l: Array = Reels.LINES[out_.lines[i][0]]
			var pts := PackedVector2Array([Vector2(case_.position.x - 4.0, case_.position.y + (l[0] + 0.5) * cell.y)])
			for n in range(3):
				pts.append(case_.position + Vector2((n + 0.5) * cell.x, (l[n] + 0.5) * cell.y))
			pts.append(Vector2(case_.end.x + 4.0, case_.position.y + (l[2] + 0.5) * cell.y))
			var on := 0.55 + 0.45 * sin(words_t * 7.0 - i * 1.3)
			ci.draw_polyline(pts, Color(0.1, 0.02, 0.05, 0.7 * on), 14.0, true)
			ci.draw_polyline(pts, Color(Color(LINE_COLS[out_.lines[i][0]]), on), 7.0, true)

func draw_hud(ci: Control):
	var p := near.at(Vector3(0, -11.2, 65.2))
	var u := near.scale_at(Vector3(0, -11.2, 65.2))
	write(ci, p - Vector2(17.0 * u, 0), "THE POT", 2.0 * u / sk, Color("#ff7a5a"), HORIZONTAL_ALIGNMENT_LEFT)
	write(ci, p + Vector2(18.0 * u, 0), House.full(pot), 3.2 * u / sk, Color("#ffd27a"), HORIZONTAL_ALIGNMENT_RIGHT)
	var bet: float = put_down() if not bets.is_empty() else (0.0 if before.is_empty() else _sum(before))
	p = near.at(Vector3(0, -11.2, 32.4))
	if words != "":
		draw_words(ci, p, 17)
	else:
		write(ci, p, "Your bet: %s cr, on all five lines" % House.full(bet) if bet > 0.0 else "Tap the reels to put a chip in", 15, PALE, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 4)

static func _sum(d: Dictionary) -> float:
	var n := 0.0
	for b in d:
		n += float(d[b])
	return n
