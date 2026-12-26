extends RefCounted
## LOOSE ROCK (arcade/machine.gd shows it): a small ship adrift in a field that
## joins up at its edges. Push the stick where you want to go: she turns that way
## and burns; let go and she drifts on. A big rock breaks into two, those into two
## more. Some hold ore: what falls out is worth picking up. A claim jumper looks
## in from the third field on. The same calls as swarm.gd.

const Blocks := preload("res://src/arcade/blocks.gd")
const NAME := "LOOSE ROCK"
const HOW := "Push where you want to fly, hold fire, and mind what breaks off"
const LAP := "FIELD"
const SIZE := Vector2(180, 132)
const TURN := 7.5
const BURN := 95.0
const DRAG := 0.55
const TOPV := 78.0
const SHOT_V := 150.0
const SHOT_T := 0.72
const R := [14.0, 8.0, 4.4]
const WORTH := [20, 50, 100]
const GUN := ["....w....", "....w....", "...www...", "..cwwwc..", ".ccwwwcc.", "cc.WWW.cc"]
const SHIP := ["cc.......", ".cWw.....", "..Wwwww..", "..Wwwwwww", "..Wwwww..", ".cWw.....", "cc......."]
const JUMPER := ["....rrr....", "..rrrrrrr..", "rRyRRyRRyRr", ".rrrrrrrrr.", "...R...R..."]

var rng := RandomNumberGenerator.new()
var score := 0
var wave := 0
var lives := 3
var over := false
var heard: Array = []
var p := SIZE * 0.5
var v := Vector2.ZERO
var face := -PI * 0.5
var burn := false
var rocks: Array = []            # {p, v, k: size, a, w, ore, form}
var shots: Array = []            # {p, v, t, foe}
var ore: Array = []              # {p, v, t}
var foe := {}                    # {p, v, t}
var next_foe := 16.0
var cool := 0.0
var safe := 2.0
var down := 0.0
var clear := 0.0
var bits: Array = []             # {p, v, t, col}
var pops: Array = []
var t := 0.0

func start(seed_: int):
	rng.seed = seed_
	_field()

func _field():
	wave += 1
	clear = 1.4
	for i in range(mini(3 + wave, 8)):
		var a := rng.randf() * TAU
		_rock(p + Vector2.from_angle(a) * rng.randf_range(58.0, 80.0), 0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(8.0, 12.0 + 2.0 * wave))

## The outline of each is its own: how far out it reaches, corner by corner.
func _rock(at: Vector2, k: int, vel: Vector2):
	var form: Array = []
	for i in range(12):
		form.append(rng.randf_range(0.74, 1.12))
	rocks.append({"p": _wrap(at), "v": vel, "k": k, "a": rng.randf() * TAU, "w": rng.randf_range(-0.9, 0.9), "ore": rng.randf() < 0.28, "pic": _picture(R[k], form)})

## Built of blocks like everything on these screens, lit from the top left.
func _picture(r: float, form: Array) -> Array:
	var n := ceili(r * 1.15)
	var rows: Array = []
	var dents: Array = []
	for i in range([4, 2, 1][R.find(r)]):
		dents.append([Vector2.from_angle(i * 1.7 + form[0] * 20.0) * r * [0.55, 0.5, 0.2][R.find(r)] * form[i], r * [0.24, 0.17, 0.3, 0.14][i] if r > 5.0 else 1.6])
	for y in range(-n, n + 1):
		var row := ""
		for x in range(-n, n + 1):
			var q := Vector2(x, y)
			var a := fposmod(q.angle(), TAU) / TAU * 12.0
			var out: float = lerpf(form[int(a) % 12], form[(int(a) + 1) % 12], a - floorf(a)) * r
			var ch := "."
			if q.length() <= out:
				ch = "w" if q.length() > out - 1.6 and x + y < 0 else ("d" if q.length() > out - 2.2 and x + y > 0 else "W")
				for c in dents:
					var d := q.distance_to(c[0])
					if d < c[1]:         # a crater: its near lip in shade, the far one lit
						ch = "D" if d > c[1] - 1.2 and (q - c[0]).dot(Vector2.ONE) < 0.0 else ("w" if d > c[1] - 1.0 else "d")
			row += ch
		rows.append(row)
	return rows

func _wrap(q: Vector2) -> Vector2:
	return Vector2(fposmod(q.x, SIZE.x), fposmod(q.y, SIZE.y))

## From a to b the short way round.
func _to(a: Vector2, b: Vector2) -> Vector2:
	var d := b - a
	return Vector2(d.x - SIZE.x * roundf(d.x / SIZE.x), d.y - SIZE.y * roundf(d.y / SIZE.y))

func step(dt: float, stick: Vector2, fire: bool):
	t += dt
	for e in bits:
		e.t += dt
		e.p += e.v * dt
	for e in pops:
		e.t += dt
	bits = bits.filter(func(e): return e.t < 0.7)
	pops = pops.filter(func(e): return e.t < 0.9)
	if over:
		return
	clear = maxf(0.0, clear - dt)
	safe = maxf(0.0, safe - dt)
	cool -= dt
	burn = false
	if down > 0.0:
		down -= dt
		if down <= 0.0:
			if lives <= 0:
				over = true
				heard.append("over")
				return
			p = SIZE * 0.5
			v = Vector2.ZERO
			safe = 2.5
	else:
		if stick.length() > 0.3:
			face = rotate_toward(face, stick.angle(), TURN * dt)
			burn = stick.length() > 0.55 and absf(angle_difference(face, stick.angle())) < 0.7
			if burn:
				v = (v + Vector2.from_angle(face) * BURN * dt).limit_length(TOPV)
		v *= exp(-DRAG * dt)
		p = _wrap(p + v * dt)
		if fire and cool <= 0.0 and shots.filter(func(s): return not s.foe).size() < 5:
			cool = 0.2
			shots.append({"p": p + Vector2.from_angle(face) * 5.0, "v": Vector2.from_angle(face) * SHOT_V + v * 0.5, "t": SHOT_T, "foe": false})
			heard.append("shot")
	for q in rocks:
		q.p = _wrap(q.p + q.v * dt)
		q.a += q.w * dt
	_ore(dt)
	_foe(dt)
	_shots(dt)
	if down <= 0.0 and safe <= 0.0:
		for q in rocks:
			if _to(p, q.p).length() < R[q.k] * 0.9 + 3.0:
				_split(q, false)
				_lost()
				break
	if rocks.is_empty() and foe.is_empty() and down <= 0.0:
		score += 100
		heard.append("wave")
		safe = maxf(safe, 1.5)
		_field()

func _ore(dt: float):
	for q in ore:
		q.t -= dt
		var d := _to(q.p, p)
		if down <= 0.0 and d.length() < 26.0:        # she draws it in
			q.v = q.v.lerp(d.normalized() * 70.0, minf(1.0, 5.0 * dt))
		q.p = _wrap(q.p + q.v * dt)
		if down <= 0.0 and d.length() < 6.0:
			q.t = -9.0
			score += 60
			pops.append({"p": q.p, "t": 0.0, "text": "60"})
			heard.append("pick")
	ore = ore.filter(func(q): return q.t > 0.0)

func _foe(dt: float):
	if foe.is_empty():
		next_foe -= dt
		if wave >= 3 and next_foe <= 0.0:
			var s := 1.0 if rng.randf() < 0.5 else -1.0
			foe = {"p": Vector2(0.0 if s > 0.0 else SIZE.x, rng.randf_range(15.0, SIZE.y - 15.0)), "v": Vector2(24.0 * s, 0), "t": 1.6, "on": 9.0}
			heard.append("mother")
		return
	foe.on -= dt
	foe.v.y = sin(t * 1.7) * 16.0
	foe.p = _wrap(foe.p + foe.v * dt)
	foe.t -= dt
	if foe.t <= 0.0 and down <= 0.0:
		foe.t = 1.5
		shots.append({"p": foe.p, "v": _to(foe.p, p).normalized().rotated(rng.randf_range(-0.25, 0.25)) * 70.0, "t": 1.5, "foe": true})
	if down <= 0.0 and safe <= 0.0 and _to(p, foe.p).length() < 7.5:
		_lost()
	if foe.on <= 0.0:
		foe = {}
		next_foe = rng.randf_range(12.0, 20.0)

func _shots(dt: float):
	var keep: Array = []
	for s in shots:
		s.t -= dt
		var hit := false
		for half in range(2):
			s.p = _wrap(s.p + s.v * dt * 0.5)
			if s.foe:
				if down <= 0.0 and safe <= 0.0 and _to(s.p, p).length() < 4.0:
					_lost()
					hit = true
			else:
				for q in rocks:
					if _to(s.p, q.p).length() < R[q.k] + 1.0:
						_split(q, true)
						hit = true
						break
				if not hit and not foe.is_empty() and _to(s.p, foe.p).length() < 6.0:
					score += 200
					pops.append({"p": foe.p, "t": 0.0, "text": "200"})
					_bits(foe.p, 14, Color("#f2604f"))
					foe = {}
					next_foe = rng.randf_range(14.0, 22.0)
					heard.append("big")
					hit = true
			if hit:
				break
		if not hit and s.t > 0.0:
			keep.append(s)
	shots = keep

func _split(q: Dictionary, by_you: bool):
	rocks.erase(q)
	if by_you:
		score += WORTH[q.k]
	heard.append("pop" if q.k > 0 else "crack")
	_bits(q.p, 6 + 3 * (2 - q.k), Color("#c3cbdb"))
	if q.ore and by_you and q.k > 0:
		ore.append({"p": q.p, "v": q.v * 0.4, "t": 7.0})
	if q.k < 2:
		var a := rng.randf() * TAU
		for s in [0.0, PI]:
			_rock(q.p + Vector2.from_angle(a + s) * R[q.k + 1] * 0.8, q.k + 1, q.v * 0.6 + Vector2.from_angle(a + s + rng.randf_range(-0.5, 0.5)) * rng.randf_range(13.0, 20.0 + 2.0 * minf(wave, 8)))

func _lost():
	lives = maxi(0, lives - 1)
	down = 1.6
	_bits(p, 16, Color("#6fe3f2"))
	heard.append("hit")

func _bits(at: Vector2, n: int, col: Color):
	for i in range(n):
		bits.append({"p": at, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(8.0, 34.0), "t": rng.randf_range(0.0, 0.3), "col": col})

## Plays by itself: turns on the nearest rock, backs off when it is close.
func demo() -> Array:
	var near := Vector2(999, 0)
	var vel := Vector2.ZERO
	for q in rocks:
		var d := _to(p, q.p)
		if d.length() - R[q.k] < near.length():
			near = d
			vel = q.v
	if near.length() < 21.0:
		return [-near.normalized(), true]
	return [(near + (vel - v) * near.length() / SHOT_V).normalized() * 0.5, true]

## Whatever hangs over an edge shows at the other one too.
func _each(at: Vector2, r: float, f: Callable):
	for x in [0.0, SIZE.x, -SIZE.x]:
		for y in [0.0, SIZE.y, -SIZE.y]:
			var q := at + Vector2(x, y)
			if q.x > -r and q.y > -r and q.x < SIZE.x + r and q.y < SIZE.y + r:
				f.call(q)

func draw(ci: CanvasItem):
	for i in range(40):
		var q := Vector2(float((i * 73) % 180), float((i * 47) % 132))
		ci.draw_rect(Rect2(q, Vector2(0.7, 0.7)), Color(0.8, 0.86, 1.0, 0.25 + 0.2 * sin(t + i)))
	for q in ore:
		if q.t > 2.0 or int(q.t * 8.0) % 2 == 0:
			Blocks.put(ci, [".y.", "ywy", "yyY", ".Y."], q.p, 1.0)
	for q in rocks:
		_each(q.p, 17.0, func(at):
			ci.draw_set_transform(at, snappedf(q.a, PI / 16.0))
			Blocks.put(ci, q.pic, Vector2.ZERO, 1.0)
			if q.ore:
				for o in [Vector2(0.3, 0.2), Vector2(-0.4, 0.1), Vector2(0.1, -0.4)]:
					ci.draw_rect(Rect2(o * R[q.k] - Vector2(0.7, 0.7), Vector2(1.5, 1.5)), Color("#ffce5c"))
			ci.draw_set_transform(Vector2.ZERO))
	if not foe.is_empty():
		Blocks.put(ci, JUMPER, foe.p, 1.0)
	for s in shots:
		ci.draw_rect(Rect2(s.p - Vector2(1.8, 1.8), Vector2(3.6, 3.6)), Color(1.0, 0.4, 0.3, 0.25) if s.foe else Color(0.45, 0.9, 1.0, 0.25))
		ci.draw_rect(Rect2(s.p - Vector2(0.8, 0.8), Vector2(1.6, 1.6)), Color("#ffb08a") if s.foe else Color("#d9fbff"))
	if down <= 0.0 and not over and (safe <= 0.0 or int(t * 9.0) % 2 == 0):
		_each(p, 7.0, func(at):
			ci.draw_set_transform(at, face)
			if burn:
				var n := 3.0 + 2.5 * absf(sin(t * 40.0))
				ci.draw_rect(Rect2(-4.0 - n, -1.2, n, 2.4), Color("#ffce5c"))
				ci.draw_rect(Rect2(-4.0 - n * 0.6, -0.6, n * 0.6, 1.2), Color.WHITE)
			Blocks.put(ci, SHIP, Vector2.ZERO, 0.95)
			ci.draw_set_transform(Vector2.ZERO))
	for e in bits:
		ci.draw_rect(Rect2(e.p - Vector2(0.6, 0.6), Vector2(1.3, 1.3)), Color(e.col, clampf(1.0 - e.t / 0.7, 0.0, 1.0)))
	for e in pops:
		Blocks.text(ci, e.text, e.p - Vector2(0, 4.0 + 8.0 * e.t), 0.9, Color("#ffce5c"), 1, clampf((0.9 - e.t) * 3.0, 0.0, 1.0))
	if clear > 0.0:
		Blocks.text(ci, "FIELD %d" % wave, Vector2(SIZE.x * 0.5, 40.0), 2.0, Color("#6fe3f2"), 1, clampf(clear * 2.0, 0.0, 1.0))
