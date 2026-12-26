extends "res://src/casino/table.gd"
## Meteors, standing at its tub in the hall: you throw two rocks over the rim onto
## the moon at the left of it, the bets lie on the cloth at the right. The rules
## are meteors.gd.

const Meteors := preload("res://src/casino/meteors.gd")
const FLY := 1.5                 # s a throw is in the air
const WORDS := {"safe": ["SAFE LANDING", "x2", "Safe landing: 7 or 11 at the launch, or the course before a 7"],
	"hit": ["IT WON'T MAKE IT", "x2", "It won't make it: 2 or 3 at the launch, or a 7 before the course"],
	"dust": ["STARDUST", "x2 to x4", "Stardust, this throw alone: 3, 4, 9, 10, 11 pay x2, 2 pays x3, 12 pays x4"]}
## The six sides of a rock's model (art/voxel/pipeline/casino_bits.py rock): which way each looks.
const SIDES := {6: Vector3(0, 0, 1), 1: Vector3(0, 0, -1), 4: Vector3(0, -1, 0), 3: Vector3(0, 1, 0), 5: Vector3(1, 0, 0), 2: Vector3(-1, 0, 0)}
const HALF := 4.875              # half a rock, units
const HAND := Vector2(-20, 330)  # where they leave your hand
var m := Meteors.new()
var u := 1.0                     # how far the throw is
var dice := [3, 4]
var out_ := {}                   # what the throw brought, told when it lands
var put := 0.0
var pit := Rect2(-520, -170, 330, 340)       # where the rocks fly
var spin_ := [0.0, 0.0]
var rest := [Vector2(0.34, 0.60), Vector2(0.66, 0.52)]

func felt() -> Color:
	return Color("#1a2450")

func begin():
	m.load_(house.st().rocks)
	say("Your bets are as you left them" if not m.bets.is_empty() else "Bet on the landing, then throw")
	refresh()

func rise() -> float:
	return 24.0

func span() -> Vector2:
	return Vector2(1100, 440)

func view() -> Vector3:
	return Vector3(212, 97, 0)

func lay():
	spots.clear()
	for i in range(6):
		spots[str(Meteors.NUMBERS[i])] = Rect2(-170 + i * 106, -182, 98, 182)
	for i in range(3):
		spots[["safe", "hit", "dust"][i]] = Rect2(-170 + i * 212, 10, 204, 172)

func lay_chip(key: String):
	super(key)
	if bets.has(key) and WORDS.has(key):
		say(WORDS[key][2])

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
	result(what, put, out_.paid, on_screen(pit.get_center() - Vector2(0, 60)))
	refresh()

func draw_back(ci: Control):
	for s in spots:
		var q: Rect2 = spots[s]
		if WORDS.has(s):
			box(ci, q, "", 14, {"safe": Color("#1f5a48", 0.85), "hit": Color("#6a2026", 0.85), "dust": Color("#3a2f66", 0.85)}[s])
			write(ci, q.position + Vector2(q.size.x * 0.5, 36), WORDS[s][0], 23)
			write(ci, q.position + Vector2(q.size.x * 0.5, 74), WORDS[s][1], 28, GOLD)
		else:
			box(ci, q, "", 14, Color("#2a1c14", 0.8))
			write(ci, q.position + Vector2(q.size.x * 0.5, 44), s, 60, GOLD)
			write(ci, q.position + Vector2(q.size.x * 0.5, 92), "%d for %d" % Meteors.ODDS[int(s)], 23, PALE)

func draw_live(ci: Control):
	var course := m.course if u >= 1.0 else was
	if course > 0:                      # the number to make is lit
		ci.draw_rect((spots[str(course)] as Rect2).grow(2.0), Color(1.0, 0.82, 0.45, 0.7 + 0.3 * sin(t * 4.0)), false, 7.0)
	for d in [shown if u < 1.0 else m.bets, bets]:
		for s in d:
			var q: Rect2 = spots[s]
			var side := 0.0 if not (m.bets.has(s) and bets.has(s)) else (26.0 if is_same(d, bets) else -26.0)
			stack(ci, Vector2(q.get_center().x + side, q.end.y - 32.0), d[s], 30.0)
	if room != null:
		for i in range(2):
			_under(ci, i)
	if u >= 1.0 and not out_.is_empty():
		write(ci, Vector2(pit.get_center().x, pit.end.y - 16.0), str(dice[0] + dice[1]), 72, PALE, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 10)
	elif room == null:
		write(ci, pit.get_center(), "%d  %d" % dice, 60)

func draw_hud(ci: Control):
	var course := m.course if u >= 1.0 else was
	write(ci, Vector2(inset.x + out.size.x + 26.0 * k, out.position.y + out.size.y * 0.5), "Course %d" % course if course > 0 else "The launch", 17, GOLD if course > 0 else PALE, HORIZONTAL_ALIGNMENT_LEFT, 0.0, 4)

# ---------------------------------------------------------------- the rocks

## One of them leaves your hand, comes down in long bounces, trailing fire, and
## comes to rest with its number up: [where, how high, how far, where from].
func _way(i: int) -> Array:
	var e := 1.0 - pow(1.0 - u, 2.4)
	var goal: Vector2 = pit.position + rest[i] * pit.size
	var from := HAND + Vector2(60.0 * i, 0)
	return [from.lerp(goal, e), absf(sin(u * PI * 3.0)) * pow(1.0 - u, 1.4) * 17.0 + 10.0 * (1.0 - e), e, (from - goal).normalized()]

## Its shadow and its fire, on the ground.
func _under(ci: CanvasItem, i: int):
	var w := _way(i)
	if u < 0.85:
		for n in range(12):
			ci.draw_circle(w[0] + w[3] * n * 24.0 * (1.0 - u) - Vector2(0, w[1] * FINE * 0.9), 62.0 - n * 4.0, Color(1.0, 0.7 - n * 0.05, 0.25, 0.16 * (1.0 - u)), true, -1.0, true)

func draw_things(v):
	for i in range(2):
		var w := _way(i)
		var still := Basis(Vector3(0, 0, 1), 0.32 if i == 0 else -0.24) * _upright(SIDES[dice[i]])
		var roll := Basis(Vector3(1, 0.35 * (1 if i == 0 else -1), 0).normalized(), absf(spin_[i]) * (1.0 - w[2]))
		var p: Vector2 = place + w[0] / FINE
		v.put_limb("vx_seat_rock_%d" % i, Vector3(p.x, p.y, room.floor_z(place) + rise() + HALF + w[1]), roll * still, Vector3(0, 0, HALF / 1.5), 1.0, 0.0, place.y + 23.0 + i * 0.1 + maxf(0.0, w[0].y - 200.0))

static func _upright(side: Vector3) -> Basis:
	if side.z > 0.5:
		return Basis.IDENTITY
	if side.z < -0.5:
		return Basis(Vector3(1, 0, 0), PI)
	return Basis(side.cross(Vector3(0, 0, 1)).normalized(), PI * 0.5)
