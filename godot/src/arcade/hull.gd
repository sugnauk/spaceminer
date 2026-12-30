extends RefCounted
## BULKHEAD (arcade/machine.gd shows it): breakers' work. A cutting charge
## bounces about a wreck's inner deck; keep it up with your tug and it takes the
## wall apart plate by plate. Steel plates want two hits. Now and then something
## falls out: a wider tug, or two more charges. A wall down, the next one is of
## another make (WALLS), and quicker. The same calls as swarm.gd.

const Blocks := preload("res://src/arcade/blocks.gd")
const NAME := "BULKHEAD"
const HOW := "Slide the tug and keep the charge in play. Fire lets it go"
const LAP := "WALL"
const SIZE := Vector2(180, 132)
const PLATE := Vector2(12, 5)
const LEFT := 6.0                # the wall's own left edge, and its top
const TOP := 14.0
const TUG_Y := 122.0
const TUG_V := 135.0
const RAD := 1.6
const GUN := [".wwwwwww.", "rcccccccr", ".Y.....Y."]
const WALLS := [
	["rrrrrrrrrrrrrr", "yyyyyyyyyyyyyy", "gggggggggggggg", "cccccccccccccc"],
	["..rrrr..rrrr..", ".ryyyr..ryyyr.", ".rygyr..rygyr.", ".ryyyr..ryyyr.", "..rrrr..rrrr..", "SSSSSS..SSSSSS"],
	["S.S.S.S.S.S.S.", "pppppppppppppp", ".v.v.v.v.v.v.v", "pppppppppppppp", "S.S.S.S.S.S.S.", "cccccccccccccc"],
	["......yy......", ".....yrry.....", "....yrggry....", "...yrgccgry...", "..yrgcSScgry..", ".yrgcS..Scgry."],
	["SSSSSSSSSSSSSS", "g.ggg.gg.ggg.g", "c.ccc.cc.ccc.c", "v.vvv.vv.vvv.v", "p.ppp.pp.ppp.p", "S.SSS.SS.SSS.S"]]
const WORTH := {"r": 30, "p": 30, "y": 20, "v": 20, "g": 15, "c": 10, "S": 40}

var rng := RandomNumberGenerator.new()
var score := 0
var wave := 0
var lives := 3
var over := false
var heard: Array = []
var tug := 90.0
var wide := 0.0                  # s the wider tug still lasts
var half := 11.0
var plates := {}                 # Vector2i -> {k, hp, lit}
var balls: Array = []            # {p, v, on: still on the tug}
var gifts: Array = []            # {p, k}
var held := false
var clear := 0.0
var bits: Array = []
var pops: Array = []
var shake := 0.0
var t := 0.0

func start(seed_: int):
	rng.seed = seed_
	_wall()

func _wall():
	wave += 1
	plates.clear()
	gifts.clear()
	var rows: Array = WALLS[(wave - 1) % WALLS.size()]
	for y in range(rows.size()):
		for x in range((rows[y] as String).length()):
			if rows[y][x] != ".":
				plates[Vector2i(x, y)] = {"k": rows[y][x], "hp": 2 if rows[y][x] == "S" else 1, "lit": 0.0}
	clear = 1.4
	_serve()

func _serve():
	balls = [{"p": Vector2(tug, TUG_Y - 3.4), "v": Vector2.ZERO, "on": true}]

func speed() -> float:
	return minf(84.0 + 7.0 * (wave - 1), 130.0)

func step(dt: float, stick: Vector2, fire: bool):
	t += dt
	shake = maxf(0.0, shake - dt * 5.0)
	for e in bits:
		e.t += dt
		e.v.y += 90.0 * dt
		e.p += e.v * dt
	for e in pops:
		e.t += dt
	bits = bits.filter(func(e): return e.t < 0.6)
	pops = pops.filter(func(e): return e.t < 0.9)
	if over:
		return
	clear = maxf(0.0, clear - dt)
	wide = maxf(0.0, wide - dt)
	half = move_toward(half, 17.0 if wide > 0.0 else 11.0, 30.0 * dt)
	tug = clampf(tug + stick.x * TUG_V * dt, half + 2.0, SIZE.x - half - 2.0)
	for q in plates.values():
		q.lit = maxf(0.0, q.lit - dt * 5.0)
	for b in balls.duplicate():
		if b.on:
			b.p = Vector2(tug, TUG_Y - 3.4)
			if fire and not held:
				b.on = false
				b.v = Vector2.from_angle(-PI * 0.5 + (0.45 if rng.randf() < 0.5 else -0.45)) * speed()
				heard.append("bat")
			continue
		var n := ceili(speed() * dt / 1.2)
		for i in range(n):
			_fly(b, dt / n)
		if b.p.y > SIZE.y + 4.0:
			balls.erase(b)
	held = fire
	_gifts(dt)
	if balls.is_empty():
		lives -= 1
		wide = 0.0
		if lives <= 0:
			over = true
			heard.append("over")
			return
		heard.append("hit")
		_serve()
	if plates.is_empty():
		score += 150
		heard.append("wave")
		_wall()

func _fly(b: Dictionary, dt: float):
	b.p.x += b.v.x * dt
	if b.p.x < 2.0 + RAD or b.p.x > SIZE.x - 2.0 - RAD:
		b.p.x = clampf(b.p.x, 2.0 + RAD, SIZE.x - 2.0 - RAD)
		b.v.x = -b.v.x
		heard.append("chip")
	elif _strike(b.p + Vector2(signf(b.v.x) * RAD, 0)):
		b.p.x -= b.v.x * dt
		b.v.x = -b.v.x
	b.p.y += b.v.y * dt
	if b.p.y < 2.0 + RAD:
		b.p.y = 2.0 + RAD
		b.v.y = absf(b.v.y)
		heard.append("chip")
	elif _strike(b.p + Vector2(0, signf(b.v.y) * RAD)):
		b.p.y -= b.v.y * dt
		b.v.y = -b.v.y
	if b.v.y > 0.0 and b.p.y > TUG_Y - 3.4 and b.p.y < TUG_Y + 2.0 and absf(b.p.x - tug) < half + RAD:
		var off := clampf((b.p.x - tug) / half, -1.0, 1.0)       # where on the tug decides the way it goes
		b.v = Vector2.from_angle(-PI * 0.5 + off * 1.05) * speed()
		b.p.y = TUG_Y - 3.4
		heard.append("bat")
	if absf(b.v.y) < speed() * 0.2:          # never back and forth for ever
		b.v = Vector2(b.v.x, speed() * 0.25 * (1.0 if b.v.y >= 0.0 else -1.0)).normalized() * speed()

func _strike(q: Vector2) -> bool:
	var c := Vector2i(floori((q.x - LEFT) / PLATE.x), floori((q.y - TOP) / PLATE.y))
	if not plates.has(c):
		return false
	var a: Dictionary = plates[c]
	a.hp -= 1
	a.lit = 1.0
	if a.hp > 0:
		heard.append("clank")
		return true
	plates.erase(c)
	var mid := Vector2(LEFT, TOP) + (Vector2(c) + Vector2(0.5, 0.5)) * PLATE
	score += WORTH[a.k]
	shake = 1.0
	heard.append("plate")
	var col: Color = Color("#a9b2c2") if a.k == "S" else Blocks.COLS[a.k]
	for i in range(6):
		bits.append({"p": mid + Vector2(rng.randf_range(-5, 5), 0), "v": Vector2(rng.randf_range(-26, 26), rng.randf_range(-30, 5)), "t": 0.0, "col": col})
	if rng.randf() < 0.09 and gifts.is_empty():
		gifts.append({"p": mid, "k": "wide" if rng.randf() < 0.5 else "more"})
	return true

func _gifts(dt: float):
	for q in gifts.duplicate():
		q.p.y += 30.0 * dt
		if absf(q.p.y - TUG_Y) < 4.0 and absf(q.p.x - tug) < half + 4.0:
			gifts.erase(q)
			score += 25
			heard.append("pick")
			pops.append({"p": Vector2(tug, TUG_Y - 8.0), "t": 0.0, "text": "WIDE" if q.k == "wide" else "X3"})
			if q.k == "wide":
				wide = 16.0
			else:
				var b: Dictionary = balls[0]
				for a in [-0.4, 0.4]:
					balls.append({"p": b.p, "v": (b.v as Vector2).rotated(a) if not b.on else Vector2.from_angle(-PI * 0.5 + a) * speed(), "on": false})
		elif q.p.y > SIZE.y + 5.0:
			gifts.erase(q)

func demo() -> Array:
	var to := SIZE.x * 0.5
	var low := -INF
	for b in balls:
		if b.p.y > low and (b.v.y > 0.0 or balls.size() == 1):
			low = b.p.y
			to = b.p.x + 6.0 * sin(t * 1.3)
	return [Vector2(clampf((to - tug) / 5.0, -1.0, 1.0), 0), fmod(t, 1.0) < 0.3]

func draw(ci: CanvasItem):
	for x in range(0, 180, 12):              # the deck's own ribs, far back
		ci.draw_rect(Rect2(x, 0, 0.6, SIZE.y), Color(0.6, 0.7, 0.95, 0.05))
	for r in [Rect2(0, 0, 2, SIZE.y), Rect2(SIZE.x - 2.0, 0, 2, SIZE.y), Rect2(0, 0, SIZE.x, 2)]:
		ci.draw_rect(r, Color("#5b6480"))
	var off := Vector2(sin(t * 90.0), cos(t * 70.0)) * 0.35 * shake
	for c in plates:
		var a: Dictionary = plates[c]
		var q := Vector2(LEFT, TOP) + Vector2(c) * PLATE + off
		var col: Color = (Color("#8d97ae") if a.hp > 1 else Color("#69728a")) if a.k == "S" else Blocks.COLS[a.k]
		col = col.lerp(Color.WHITE, a.lit * 0.8)
		var r := Rect2(q + Vector2(0.4, 0.4), PLATE - Vector2(0.8, 0.8))
		ci.draw_rect(r, col.darkened(0.42))
		ci.draw_rect(Rect2(r.position, r.size - Vector2(0.7, 0.8)), col)
		ci.draw_rect(Rect2(r.position, Vector2(r.size.x - 0.7, 0.7)), col.lightened(0.4))
		for x in [1.2, r.size.x - 2.6]:
			ci.draw_rect(Rect2(r.position + Vector2(x, 1.6), Vector2(0.8, 0.8)), col.darkened(0.3))
		if a.k == "S" and a.hp == 1:
			ci.draw_line(r.position + Vector2(3, 0.6), r.position + Vector2(6.5, 3.6), Color("#23283a"), 0.7)
	for q in gifts:
		ci.draw_rect(Rect2(q.p - Vector2(5, 5), Vector2(10, 10)), Color(1.0, 0.82, 0.4, 0.14 + 0.08 * sin(t * 9.0)))
		Blocks.put(ci, [".yyyyy.", "ywyyywy", "wwwwwww", "ywyyywy", ".yyyyy."] if q.k == "wide" else [".ggggg.", "ggwgwgg", "ggggggg", "gggwggg", ".ggggg."], q.p, 1.0)
	var z := half / 11.0
	var n := Vector2(half * 2.0, 4.0)
	ci.draw_rect(Rect2(Vector2(tug, TUG_Y) - n * 0.5, n), Color("#2f8fa8"))
	ci.draw_rect(Rect2(Vector2(tug, TUG_Y) - n * 0.5, Vector2(n.x, 1.2)), Color("#d9fbff"))
	ci.draw_rect(Rect2(Vector2(tug - half, TUG_Y - 0.8), Vector2(n.x, 1.6)), Color("#6fe3f2"))
	for x in [-half + 1.0, half - 4.0]:
		ci.draw_rect(Rect2(tug + x, TUG_Y - 2.0, 3.0, 4.0), Color("#f2604f"))
		ci.draw_rect(Rect2(tug + x + 0.6, TUG_Y + 2.0, 1.8, 1.4 + 0.9 * sin(t * 30.0) * z), Color("#ffce5c", 0.8))
	for b in balls:
		ci.draw_rect(Rect2(b.p - Vector2(3, 3), Vector2(6, 6)), Color(1.0, 0.85, 0.5, 0.18))
		Blocks.put(ci, [".www.", "wwwwy", "wwwyy", "wwyyY", ".yyY."], b.p, 0.72)
	for e in bits:
		ci.draw_rect(Rect2(e.p - Vector2(0.7, 0.7), Vector2(1.5, 1.5)), Color(e.col, 1.0 - e.t / 0.6))
	for e in pops:
		Blocks.text(ci, e.text, e.p - Vector2(0, 4.0 + 10.0 * e.t), 1.1, Color("#ffce5c"), 1, clampf((0.9 - e.t) * 3.0, 0.0, 1.0))
	if clear > 0.0:
		Blocks.text(ci, "WALL %d" % wave, Vector2(SIZE.x * 0.5, 74.0), 2.0, Color("#6fe3f2"), 1, clampf(clear * 2.0, 0.0, 1.0))
