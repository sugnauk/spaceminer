extends "res://src/casino/table.gd"
## Meteors' table: two rocks tumble across the left of it, the bets lie on the
## right. The rules are meteors.gd.

const Meteors := preload("res://src/casino/meteors.gd")
const FLY := 1.5                 # s a throw is in the air
const PIPS := {1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]], 4: [[-1, -1], [1, -1], [-1, 1], [1, 1]],
	5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]], 6: [[-1, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [1, 1]]}
const WORDS := {"safe": ["SAFE LANDING", "7 or 11 at the launch, or the course before a 7: x2"], "hit": ["IT WON'T MAKE IT", "2 or 3 at the launch, or a 7 before the course: x2"],
	"dust": ["STARDUST", "This throw alone: 3, 4, 9, 10, 11: x2 · 2: x3 · 12: x4"]}

var m := Meteors.new()
var u := 1.0                     # how far the throw is
var dice := [3, 4]
var out_ := {}                   # what the throw brought, told when it lands
var put := 0.0
var pit := Rect2()               # where the rocks fly
var spin_ := [0.0, 0.0]
var rest := [Vector2(0.34, 0.60), Vector2(0.66, 0.52)]

func felt() -> Color:
	return Color("#1a2450")

func begin():
	m.load_(house.st().rocks)
	say("Your bets are as you left them" if not m.bets.is_empty() else "Bet on the landing, then throw")
	refresh()

func lay():
	pit = Rect2(area.position, Vector2(area.size.x * 0.32, area.size.y))
	var x := pit.end.x + 14.0
	var w := area.end.x - x
	var y := area.position.y + 32.0 * k
	var h := (area.size.y - 32.0 * k) / 4.0
	spots.clear()
	for i in range(6):
		spots[str(Meteors.NUMBERS[i])] = Rect2(x + i * w / 6.0, y, w / 6.0 - 5.0, h * 1.12 - 5.0)
	spots["safe"] = Rect2(x, y + h * 1.12, w - 5.0, h * 0.96 - 5.0)
	spots["hit"] = Rect2(x, y + h * 2.08, w - 5.0, h * 0.96 - 5.0)
	spots["dust"] = Rect2(x, y + h * 3.04, w - 5.0, h * 0.96 - 5.0)

func takes(s: String) -> bool:
	if u >= 1.0 and not m.open(s):
		say("That bet is closed until the round is over", DIM)
	return u >= 1.0 and m.open(s)

func refresh():
	if u < 1.0:
		buttons([])
		return
	var some: bool = not bets.is_empty() or m.bets.keys().any(func(b): return m.open(b))
	buttons([["Take back", clear, false, not some], ["Repeat", again, false, before.is_empty() or m.course != 0 or not m.bets.is_empty()], ["Throw", throw_, true, bets.is_empty() and m.bets.is_empty()]])

## Takes back what lies there too, as far as the rules let you.
func clear():
	for b in m.bets.keys():
		if m.open(b):
			house.back(id, float(m.bets[b]))
			m.bets.erase(b)
	house.st().rocks = m.save()
	super()

func throw_(a := 0, b := 0):
	if u < 1.0 or (bets.is_empty() and m.bets.is_empty()):
		return
	var n := put_down()
	if n > 0.0:
		if not house.take(id, n):
			return
		before = bets.duplicate()
		for s in bets:
			m.bets[s] = float(m.bets.get(s, 0.0)) + float(bets[s])
		bets = {}
	shown = m.bets.duplicate()
	was = m.course
	put = 0.0
	dice = [a if a > 0 else randi_range(1, 6), b if b > 0 else randi_range(1, 6)]
	out_ = m.roll(dice[0], dice[1])
	for s in out_.gave:
		put += float(shown[s]) if not m.bets.has(s) else 0.0
	for s in out_.lost:
		put += float(shown[s])
	house.pay(id, out_.paid)
	owed = out_.paid
	house.st().rocks = m.save()
	u = 0.0
	spin_ = [randf_range(9.0, 15.0), -randf_range(9.0, 15.0)]
	rest = [Vector2(randf_range(0.26, 0.38), randf_range(0.5, 0.74)), Vector2(randf_range(0.62, 0.74), randf_range(0.42, 0.66))]
	say("")
	g.audio.play("sw_missile", Vector2.ZERO, -8.0)
	refresh()

var shown := {}                  # the bets as they lay when you threw
var was := 0                     # and the course

func tapped(_p: Vector2):
	if u < 0.7:
		u = 0.7

func play(dt: float):
	if u >= 1.0:
		return
	var b := u
	u = minf(1.0, u + dt / FLY)
	for s in [0.42, 0.66, 0.84]:         # where they strike the table
		if b < s and u >= s:
			g.audio.play("rock_creak" if s > 0.5 else "slam", Vector2.ZERO, -8.0)
	if u >= 1.0:
		_tell()

func _tell():
	var n: int = out_.sum
	var what := ""
	if out_.over:
		what = "%d: a safe landing" % n if out_.safe else "%d: the ship is hit" % n
	elif was == 0:
		what = "%d is the course. Make it before a 7" % n
	else:
		what = "%d. The course is %d" % [n, m.course]
	result(what, put, out_.paid, pit.get_center() - Vector2(0, 40.0 * k))
	refresh()

func draw_back(ci: Control):
	ci.draw_style_box(Look.box(Color("#080b18"), Color(GOLD, 0.6), 2, 20), pit)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	for i in range(110):
		ci.draw_rect(Rect2(pit.position + Vector2(r.randf_range(4, pit.size.x - 6), r.randf_range(4, pit.size.y - 6)), Vector2.ONE * (2.0 if i % 9 == 0 else 1.0)), Color(0.8, 0.88, 1.0, r.randf_range(0.15, 0.7)))
	var big := pit.size.x * 1.1                  # the world they fall on
	var c := Vector2(pit.get_center().x, pit.end.y - 64.0 * k + big)
	for i in range(14):
		var half := asin((pit.size.x * 0.5 - 4.0) / (big + 14.0 - i * 4.0))
		var arc := PackedVector2Array([pit.end - Vector2(4, 4), Vector2(pit.position.x + 4.0, pit.end.y - 4.0)])
		for s in range(41):
			var q := c + Vector2.from_angle(PI * 1.5 - half + s * half / 20.0) * (big + 14.0 - i * 4.0)
			arc.append(Vector2(q.x, minf(q.y, pit.end.y - 6.0)))
		ci.draw_colored_polygon(arc, Color(0.35, 0.65, 1.0, 0.05) if i < 4 else Color("#12305c").lerp(Color("#0a1730"), (i - 4) / 10.0))
	for s in spots:
		var q: Rect2 = spots[s]
		if WORDS.has(s):
			box(ci, q, "", 14, {"safe": Color("#1f5a48", 0.75), "hit": Color("#6a2026", 0.75), "dust": Color("#3a2f66", 0.75)}[s])
			write(ci, q.position + Vector2(16, q.size.y * 0.36), WORDS[s][0], 21, PALE, HORIZONTAL_ALIGNMENT_LEFT)
			write(ci, q.position + Vector2(16, q.size.y * 0.72), WORDS[s][1], 13, DIM, HORIZONTAL_ALIGNMENT_LEFT, q.size.x - 84.0 * k)
		else:
			box(ci, q, "", 14, Color("#2a1c14", 0.7))
			write(ci, q.position + Vector2(q.size.x * 0.5, q.size.y * 0.24), s, 28, GOLD)
			var o: Array = Meteors.ODDS[int(s)]
			write(ci, q.position + Vector2(q.size.x * 0.5, q.end.y - q.position.y - 11.0 * k), "%d for %d" % o, 13, DIM)

func draw_live(ci: Control):
	var course := m.course if u >= 1.0 else was
	if course > 0:                      # the number to make is lit
		var q: Rect2 = spots[str(course)]
		ci.draw_rect(q.grow(1.5), Color(1.0, 0.82, 0.45, 0.7 + 0.3 * sin(t * 4.0)), false, 3.0)
	write(ci, pit.position + Vector2(pit.size.x * 0.5, 18.0 * k), "COURSE %d" % course if course > 0 else "THE LAUNCH", 17, GOLD if course > 0 else DIM)
	draw_words(ci, Vector2((pit.end.x + 14.0 + area.end.x) * 0.5, area.position.y + 14.0 * k))
	for d in [shown if u < 1.0 else m.bets, bets]:
		for s in d:
			var q: Rect2 = spots[s]
			var p := Vector2(q.end.x - 34.0 * k, q.get_center().y) if WORDS.has(s) else q.get_center() + Vector2(0, 8.0 * k)
			stack(ci, p + (Vector2(-30.0 * k, 0) if is_same(d, bets) and m.bets.has(s) else Vector2.ZERO), d[s], 15.0)
	for i in range(2):
		_rock(ci, i)
	if u >= 1.0 and not out_.is_empty():
		write(ci, Vector2(pit.get_center().x, pit.end.y - 28.0 * k), str(dice[0] + dice[1]), 38, PALE, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 6)

## One of them: comes in from the top in long bounces, glowing, and turns up its number.
func _rock(ci: CanvasItem, i: int):
	var e := 1.0 - pow(1.0 - u, 2.4)
	var goal: Vector2 = pit.position + rest[i] * pit.size
	var from := pit.position + Vector2(pit.size.x * (0.1 if i == 0 else 0.9), 14.0)
	var hop := absf(sin(u * PI * 3.0)) * pow(1.0 - u, 1.4) * 90.0 * k
	var p := from.lerp(goal, e)
	var a: float = spin_[i] * (1.0 - e) + (0.16 if i == 0 else -0.12)
	var s := minf(36.0 * k, pit.size.x * 0.13)
	ci.draw_circle(p + Vector2(4, 8 + hop * 0.6), s * 1.1, Color(0, 0, 0, 0.35), true, -1.0, true)
	p.y -= hop
	if u < 0.85:                        # fire behind it
		var back_ := (from - goal).normalized()
		for n in range(9):
			ci.draw_circle(p + back_ * n * 11.0 * k * (1.0 - u), s * (1.1 - n * 0.1), Color(1.0, 0.75 - n * 0.07, 0.3, 0.20 * (1.0 - u)), true, -1.0, true)
	var face: int = dice[i] if u > 0.86 or u >= 1.0 else 1 + int(u * 17.0 + i * 2) % 6
	ci.draw_set_transform(p, a)
	var pts := PackedVector2Array()
	for n in range(20):                 # square enough to read, rough enough for a rock
		var w := n * TAU / 20.0
		var d := s / pow(pow(absf(cos(w)), 5.0) + pow(absf(sin(w)), 5.0), 0.2)
		pts.append(Vector2.from_angle(w) * d * (0.97 + 0.06 * sin(n * 5.1 + i * 2.0)))
	var tint := Color("#8f7f74") if i == 0 else Color("#7c8494")
	var low := PackedVector2Array()
	for q in pts:
		low.append(q + Vector2(0, 5).rotated(-a))
	ci.draw_colored_polygon(low, tint.darkened(0.55))
	ci.draw_colored_polygon(pts, tint)
	var top_ := PackedVector2Array()
	for q in pts:
		top_.append(q * 0.86 + Vector2(-2, -2).rotated(-a))
	ci.draw_colored_polygon(top_, tint.lightened(0.14))
	for q in [[-0.62, 0.1, 0.13], [0.55, -0.62, 0.10], [0.1, 0.7, 0.15], [0.68, 0.45, 0.08], [-0.2, -0.7, 0.09]]:
		ci.draw_circle(Vector2(q[0], q[1]) * s, q[2] * s, tint.darkened(0.12), true, -1.0, true)
	for q in PIPS[face]:
		var at := Vector2(q[0], q[1]) * s * 0.48
		ci.draw_circle(at, s * 0.16, Color("#2a1208"), true, -1.0, true)
		ci.draw_circle(at, s * 0.125, Color("#ffb64a"), true, -1.0, true)
		ci.draw_circle(at, s * 0.06, Color("#fff0c4"), true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO)
