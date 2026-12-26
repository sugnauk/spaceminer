extends "res://src/casino/table.gd"
## Orbit, at the great wheel in the middle of the hall: your chips go down on the
## cloth before you, and the camera looks up at the wheel while the moon runs.
## The rules are orbit.gd.

const Orbit := preload("res://src/casino/orbit.gd")
const SPIN := 6.2                # s until the moon lies still
const TURNS := 7.0               # it makes, against the wheel

const SQUASH := 0.76             # the wheel is wider than deep (art/voxel/pipeline/casino.py orbit)
const CELL := 1.5
const POCKET := 30.4             # from its middle to the numbers in the pockets, to where the moon lies
const REST := 26.4               # beside one, and to the track, cells
const TRACK := 37.0
const RIM := 12.0                # how high the pockets are
const CLOTH := Rect2(-660, -270, 1320, 540)

var wheel: Control               # the numbers in its pockets
var look := 0.0                  # 1: the camera is on the wheel
var t_moon := 0.0
var u := 1.0                     # how far the spin is, 1: at rest
var pocket := 0
var from := 0.0
var won := 0.0
var put := 0.0
var past: Array = []             # the last ones, newest first
var ticks := 0

func lies() -> Vector2:
	return Vector2(0, 104)

func span() -> Vector2:
	return CLOTH.size

func view() -> Vector3:
	return Vector3(lerpf(218.0, 244.0, look), lerpf(114.0, 126.0, look), lerpf(76.0, 14.0, look))

func begin():
	pocket = Orbit.RING[randi() % Orbit.POCKETS]
	say("Put your chips down")
	refresh()

func lay():
	if wheel == null:
		wheel = _layer(_draw_wheel, desk)
	wheel.visible = room != null
	wheel.position = (-lies() + Vector2(0, rise() - RIM) * _tan()) * FINE
	var p := CLOTH.position
	var hole := 110.0
	var third := 154.0
	var cw := (CLOTH.size.x - hole - third) / 8.0
	var h := CLOTH.size.y / 4.0
	spots.clear()
	spots["n0"] = Rect2(p, Vector2(hole, h * 3.0)).grow(-4.0)
	for n in range(24):
		spots["n%d" % (n + 1)] = Rect2(p + Vector2(hole + (n % 8) * cw, (n / 8) * h), Vector2(cw, h)).grow(-4.0)
	for i in range(3):
		spots["t%d" % i] = Rect2(p + Vector2(hole + 8.0 * cw, i * h), Vector2(third, h)).grow(-4.0)
	for i in range(6):
		var hw := CLOTH.size.x / 6.0
		spots[Orbit.HALVES[i]] = Rect2(p + Vector2(i * hw, 3.0 * h), Vector2(hw, h)).grow(-4.0)

func _tan() -> float:
	return room.vox.view_tan if room != null else 0.9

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
	g.audio.play("pl_cue", Vector2.ZERO)
	refresh()

var _played := {}                # lie on the table until the moon is down

func tapped(_p: Vector2):
	if u < 0.8:
		u = 0.8                      # hurry it

func play(dt: float):
	t_moon += dt
	look = move_toward(look, 1.0 if u < 1.0 or put > 0.0 and words_t < 1.6 and bets.is_empty() else 0.0, dt * 1.6)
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
		result(Orbit.words(pocket), put, won, on_screen(wheel.position - Vector2(0, 380)))
		refresh()

## How far the moon still has to go round, in radians.
func _way() -> float:
	return (TURNS * TAU + from) * pow(1.0 - u, 2.1)

## Where the middle of a pocket is, going round from the right against the clock.
func _slot(n: int) -> float:
	return (Orbit.RING.find(n) + 0.5) * TAU / Orbit.POCKETS

## A place on the wheel, from its middle, in units of the hall.
static func spot(a: float, d: float) -> Vector2:
	return Vector2(cos(a), -sin(a) * SQUASH) * d * CELL

func draw_things(v):
	var a := _slot(pocket) - _way()
	var fall := smoothstep(0.55, 0.93, u)
	var hop := absf(sin(clampf((u - 0.72) / 0.28, 0.0, 1.0) * PI * 3.0)) * (1.0 - u)
	if put <= 0.0 or _behind(a):
		return
	var q := place + spot(a, lerpf(TRACK, REST, fall))
	v.put("vx_seat_moon", q, t_moon * 5.0, 1.9, Color(0, 0, 0, 1), room.floor_z(place) + lerpf(15.0, RIM, fall) + hop * 14.0, place.y + 1.0)
	v.add_light(q, room.floor_z(place) + 22.0, 40.0, Color(0.8, 0.9, 1.0), 1.2)

## The star hangs before that side of the wheel.
func _behind(a: float) -> bool:
	return sin(a) > 0.0 and absf(cos(a)) < 0.40

func draw_back(ci: Control):
	for s in spots:
		var q: Rect2 = spots[s]
		if s == "n0":
			ci.draw_style_box(Look.box(Color("#07050c"), Color(GOLD, 0.7), 1, 9), q)
			_hole(ci, q.get_center() - Vector2(0, 40), 44.0)
			write(ci, Vector2(q.get_center().x, q.end.y - 110.0), "x24", 34, DIM)
		elif s.begins_with("n"):
			var n := int(s.substr(1))
			ci.draw_style_box(Look.box(EMBER.darkened(0.12) if Orbit.ember(n) else ICE.darkened(0.12), Color(GOLD, 0.45), 1, 9), q)
			write(ci, q.get_center(), str(n), 62)
		elif s.begins_with("t"):
			var i := int(s.substr(1))
			box(ci, q, "", 14)
			write(ci, q.get_center() - Vector2(0, 24), "%d-%d" % [i * 8 + 1, i * 8 + 8], 40)
			write(ci, q.get_center() + Vector2(0, 30), "x3", 32, DIM)
		else:
			var fill: Color = {"ember": EMBER.darkened(0.12), "ice": ICE.darkened(0.12)}.get(s, Color(0, 0, 0, 0.16))
			ci.draw_style_box(Look.box(fill, Color(GOLD, 0.55), 1, 9), q)
			write(ci, q.get_center() - Vector2(0, 24), {"low": "1-12", "high": "13-24"}.get(s, s.capitalize()), 44)
			write(ci, q.get_center() + Vector2(0, 30), "x2", 32, DIM)

func _hole(ci: CanvasItem, p: Vector2, n: float):
	for i in range(5):
		ci.draw_arc(p, n * (1.0 - i * 0.07), 0.6 + i * 0.5, 0.6 + i * 0.5 + TAU * 0.75, 30, Color(1.0, 0.62 + i * 0.07, 0.25 + i * 0.12, 0.75 - i * 0.1), 1.6, true)
	ci.draw_circle(p, n * 0.62, Color.BLACK, true, -1.0, true)
	ci.draw_arc(p, n * 0.64, 0, TAU, 30, Color("#ffe6b8"), 1.2, true)

func _draw_wheel():
	_flat(func():
		for n in Orbit.RING:
			var a := _slot(n)
			if n == 0:
				_hole(wheel, spot(a, 28.7) * FINE, 52.0)
			elif not _behind(a):
				write(wheel, spot(a, POCKET) * FINE, str(n), 52.0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 0.0, 8))

func draw_live(ci: Control):
	if u >= 1.0 and not past.is_empty() and words_t < 4.0 and put > 0.0:
		ci.draw_rect((spots["n%d" % past[0]] as Rect2).grow(3.0), Color(1.0, 0.9, 0.6, 0.55 + 0.45 * sin(words_t * 9.0)), false, 9.0)
		if not _behind(_slot(past[0])):
			var at := wheel.position + spot(_slot(past[0]), 28.7) * FINE
			ci.draw_arc(at, 62.0, 0, TAU, 40, Color(1.0, 0.9, 0.6, 0.55 + 0.45 * sin(words_t * 9.0)), 9.0, true)
	for d in [bets, _played]:
		for b in d:
			var q: Rect2 = spots[b]
			stack(ci, Vector2(q.end.x - 32.0, q.end.y - 34.0), d[b], 29.0)

## The last ones, beside the way out.
func draw_hud(ci: Control):
	for i in range(past.size()):
		var p := Vector2(inset.x + out.size.x + 32.0 * k + i * 27.0 * k, out.position.y + out.size.y * 0.5)
		if p.x > seen.x * 0.5 - 170.0 * k:
			break
		ci.draw_circle(p, 11.0 * k, NIGHT if past[i] == 0 else (EMBER if Orbit.ember(past[i]) else ICE), true, -1.0, true)
		if past[i] == 0:
			_hole(ci, p, 9.0 * k)
		else:
			write(ci, p, str(past[i]), 13)
