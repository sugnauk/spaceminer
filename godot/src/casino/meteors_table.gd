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
var rest := [Vector2(0.27, 0.55), Vector2(0.74, 0.42)]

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
	var y := area.position.y
	var h := area.size.y / 4.0
	spots.clear()
	for i in range(6):
		spots[str(Meteors.NUMBERS[i])] = Rect2(x + i * w / 6.0, y, w / 6.0 - 5.0, h * 1.44 - 5.0)
	spots["safe"] = Rect2(x, y + h * 1.44, w - 5.0, h * 0.94 - 5.0)
	spots["hit"] = Rect2(x, y + h * 2.38, w - 5.0, h * 0.86 - 5.0)
	spots["dust"] = Rect2(x, y + h * 3.24, w - 5.0, h * 0.76 - 5.0)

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
	rest = [Vector2(randf_range(0.20, 0.30), randf_range(0.42, 0.62)), Vector2(randf_range(0.70, 0.80), randf_range(0.30, 0.50))]
	say("")
	touch(in_room(pit.get_center()) + Vector3(0, 6, 6))
	dealer_does = "talk"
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
			write(ci, q.position + Vector2(16, q.size.y * 0.72), WORDS[s][1], 16, Color(PALE, 0.75), HORIZONTAL_ALIGNMENT_LEFT, q.size.x - 84.0 * k)
		else:
			box(ci, q, "", 14, Color("#2a1c14", 0.7))
			write(ci, q.position + Vector2(q.size.x * 0.5, q.size.y * 0.24), s, 36, GOLD)
			var o: Array = Meteors.ODDS[int(s)]
			write(ci, q.position + Vector2(q.size.x * 0.5, q.end.y - q.position.y - 16.0 * k), "%d for %d" % o, 19, DIM)

func draw_live(ci: Control):
	var course := m.course if u >= 1.0 else was
	if course > 0:                      # the number to make is lit
		var q: Rect2 = spots[str(course)]
		ci.draw_rect(q.grow(1.5), Color(1.0, 0.82, 0.45, 0.7 + 0.3 * sin(t * 4.0)), false, 3.0)
	write(ci, Vector2(pit.get_center().x, pit.end.y - 30.0 * k), "COURSE %d" % course if course > 0 else "THE LAUNCH", 27, GOLD if course > 0 else DIM)
	for d in [shown if u < 1.0 else m.bets, bets]:
		for s in d:
			var q: Rect2 = spots[s]
			var p := Vector2(q.end.x - (110.0 if s == "dust" else 60.0) * k, q.get_center().y) if WORDS.has(s) else q.get_center() + Vector2(0, 8.0 * k)
			stack(ci, p + (Vector2(-30.0 * k, 0) if is_same(d, bets) and m.bets.has(s) else Vector2.ZERO), d[s], 15.0)
	for i in range(2):
		_rock(ci, i)

## One of them: comes in over the far edge in long bounces, trailing fire, and
## comes to rest with its number up. Its shadow and its fire are drawn on the cloth.
func _way(i: int) -> Array:
	var e := 1.0 - pow(1.0 - u, 2.4)
	var goal: Vector2 = pit.position + rest[i] * pit.size
	var from := Vector2(pit.position.x + pit.size.x * (0.1 if i == 0 else 0.9), -40.0)
	return [from.lerp(goal, e), absf(sin(u * PI * 3.0)) * pow(1.0 - u, 1.4) * 17.0, e, (from - goal).normalized()]

func _rock(ci: CanvasItem, i: int):
	var w := _way(i)
	var s := minf(40.0 * k, pit.size.x * 0.13)
	for n in range(4):
		ci.draw_circle(w[0] + Vector2(3.0 + w[1], 4.0), s * (1.35 - n * 0.1) * (1.0 - w[1] * 0.02), Color(0, 0, 0, 0.16), true, -1.0, true)
	if u < 0.85:
		for n in range(12):
			ci.draw_circle(w[0] + w[3] * n * 15.0 * (1.0 - u), s * (1.3 - n * 0.09), Color(1.0, 0.7 - n * 0.05, 0.25, 0.22 * (1.0 - u)), true, -1.0, true)

## The six sides of a rock's model (casino_seat.py rock): which way each looks.
const SIDES := {6: Vector3(0, 0, 1), 1: Vector3(0, 0, -1), 4: Vector3(0, -1, 0), 3: Vector3(0, 1, 0), 5: Vector3(1, 0, 0), 2: Vector3(-1, 0, 0)}

func move_room(_dt: float):
	for i in range(2):
		var w := _way(i)
		var side: Vector3 = SIDES[dice[i]]
		var still := Basis(Vector3(0, 0, 1), 0.32 if i == 0 else -0.24) * _upright(side)
		var roll := Basis(Vector3(1, 0.35 * (1 if i == 0 else -1), 0).normalized(), -absf(spin_[i]) * (1.0 - w[2]))
		var way: Basis = roll * still
		# the model turns about its foot: put that where its middle stays over the spot
		var mid := in_room(w[0], 4.6 + w[1])
		near.put("rock%d" % i, "vx_seat_rock_%d" % i, mid - way * Vector3(0, 0, 4.875), {"way": way, "order": 88.0})

static func _upright(side: Vector3) -> Basis:
	if side.z > 0.5:
		return Basis.IDENTITY
	if side.z < -0.5:
		return Basis(Vector3(1, 0, 0), PI)
	return Basis(side.cross(Vector3(0, 0, 1)).normalized(), PI * 0.5)

func room():
	table_room([["bomber", 38, Vector3(-60, -36, 11), 0.35], ["coat", 63, Vector3(61, -36, 11), PI - 0.35]])
	dealer = Folk.make("blazer", 47, 9)
	fore.drop("glass")               # chips lie there
	dealer_at = Vector3(10, -65, 5)
