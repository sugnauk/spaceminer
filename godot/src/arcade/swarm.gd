extends RefCounted
## SWARM WATCH, the first of the old machines (arcade/machine.gd shows it). You
## slide a gun along the foot of a station's airlock. The swarm hangs in rows
## overhead, sways down a step at a time, and breaks off to dive at you: singly
## at first, in pairs from the third wave. The hull plates between you stop
## shots, theirs and yours, until they are chewed through. A brood mother
## crosses the top now and then.
##
## A game is this without any screen: step(), draw(), and what the machine
## reads: score, wave, lives, over, heard (sounds since it last looked).

const Blocks := preload("res://src/arcade/blocks.gd")
const NAME := "SWARM WATCH"
const HOW := "Slide along the airlock and shoot down the swarm before it lands"
const LAP := "WAVE"
const SIZE := Vector2(180, 132)  # the screen, in blocks
const COLS := 8
const STEP := Vector2(15, 11)    # from one to the next in the rows
const GUN_Y := 122.0
const LINE := 112.0              # where the rows land
const GUN_V := 88.0
const SHOT_V := 165.0
const PLATE := Vector2i(12, 5)
const PLATES := [27.0, 69.0, 111.0, 153.0]
const PLATE_Y := 100.0
const WORTH := {"mite": 10, "wasp": 20, "beetle": 30, "mother": 150}
const PICS := {
	"mite": [["..g...g..", "...ggg...", "g.gwGwg.g", ".gggGggg.", "g.ggGgg.g", ".g.gGg.g.", "g...g...g"], [".g.....g.", "...ggg...", "..gwGwg..", "ggggGgggg", "..ggGgg..", "gg.gGg.gg", "..g.g.g.."]],
	"wasp": [["c...v...c", "cc.vvv.cc", ".cvwvwvc.", "..vvvvv..", "...VvV...", "....V...."], ["....v....", "...vvv...", "ccvwvwvcc", "cc.vvv.cc", "...VvV...", "....V...."]],
	"beetle": [["pp.....pp", ".p.ppp.p.", "..pypyp..", "ppppPpppp", "..ppPpp..", ".pppPppp.", "P.......P"], ["p.......p", ".ppppppp.", "..pypyp..", ".pppPppp.", "p.ppPpp.p", "..ppPpp..", ".P.....P."]]}
const MOTHER := ["......rrrr......", "...rrrrrrrrrr...", "..ryrryrryrryr..", "rrrrrrrrrrrrrrrr", "..RR..RRRR..RR..", "...R...RR...R..."]
const GUN := [".....w.....", "....www....", ".cccwwwccc.", "ccwwwwwwwcc", "cWWWWWWWWWc"]
const BURST := [["y...y", ".y.y.", "..w..", ".y.y.", "y...y"], ["..y..", "y...y", ".....", "y...y", "..y.."]]

var rng := RandomNumberGenerator.new()
var score := 0
var wave := 0
var lives := 3
var over := false
var heard: Array = []
var gun := 90.0
var bugs: Array = []             # {k, at: Vector2 its place in the rows, p, dive: seconds into one or -1, from, to, side}
var off := Vector2.ZERO          # how far the rows have swayed and come down
var way := 1.0
var beat := 0.0                  # to the next sway
var foot := 0                    # which of the two pictures, and which note
var shots: Array = []            # yours
var theirs: Array = []           # {p, v}
var plates: Array = []           # by plate, a row of bools a line
var mother := {}                 # {p, v}
var next_mother := 14.0
var next_dive := 5.0
var next_shot := 1.5
var cool := 0.0
var safe := 0.0                  # just back: nothing hits you
var down := 0.0                  # just hit
var clear := 0.0                 # between waves
var bursts: Array = []           # {p, t, col}
var pops: Array = []             # {p, t, text}
var t := 0.0
var stars: Array = []

func start(seed_: int):
	rng.seed = seed_
	stars.clear()
	for i in range(34):
		stars.append([Vector2(rng.randf() * SIZE.x, rng.randf() * SIZE.y), rng.randf_range(0.25, 0.9)])
	plates.clear()
	for i in range(PLATES.size()):
		var rows: Array = []
		for y in range(PLATE.y):
			var row: Array = []
			for x in range(PLATE.x):
				row.append(not (y == 0 and (x == 0 or x == PLATE.x - 1)))
			rows.append(row)
		plates.append(rows)
	next_wave()

func next_wave():
	wave += 1
	bugs.clear()
	theirs.clear()
	shots.clear()
	off = Vector2(0, minf(wave - 1, 5) * 4.0)
	way = 1.0
	var rows: Array = ["beetle", "wasp", "wasp", "mite", "mite"] if wave > 1 else ["beetle", "wasp", "mite", "mite"]
	for r in range(rows.size()):
		for c in range(COLS):
			var at := Vector2(15.0 + c * STEP.x, 19.0 + r * STEP.y)
			bugs.append({"k": rows[r], "at": at, "p": at + off, "dive": -1.0, "from": Vector2.ZERO, "to": 0.0, "side": 1.0})
	next_dive = 5.0
	clear = 1.4

func step(dt: float, stick: Vector2, fire: bool):
	t += dt
	for e in bursts:
		e.t += dt
	bursts = bursts.filter(func(e): return e.t < 0.4)
	for e in pops:
		e.t += dt
	pops = pops.filter(func(e): return e.t < 0.9)
	if over:
		return
	if down > 0.0:                   # everything holds while your gun is gone
		down -= dt
		if down <= 0.0:
			if lives <= 0:
				over = true
				heard.append("over")
				return
			safe = 2.0
			gun = SIZE.x * 0.5
			theirs.clear()
			for b in bugs:
				if b.dive >= 0.0:
					b.dive = -1.0
		return
	safe = maxf(0.0, safe - dt)
	gun = clampf(gun + stick.x * GUN_V * dt, 7.0, SIZE.x - 7.0)
	cool -= dt
	if fire and cool <= 0.0 and shots.size() < 3:
		cool = 0.26
		shots.append(Vector2(gun, GUN_Y - 4.0))
		heard.append("shot")
	if clear > 0.0:
		clear -= dt
	else:
		_rows(dt)
		_dives(dt)
		_mother(dt)
	_shots(dt)
	if bugs.is_empty() and mother.is_empty():
		score += 100
		pops.append({"p": SIZE * 0.5, "t": 0.0, "text": "+100"})
		heard.append("wave")
		next_wave()

## The rows sway as one, a step a beat, quicker the fewer are left; at the edge they come down.
func _rows(dt: float):
	beat -= dt
	if beat <= 0.0 and not bugs.is_empty():
		beat = lerpf(0.09, 0.55, clampf(bugs.size() / 40.0, 0.0, 1.0)) * maxf(0.6, 1.0 - 0.05 * wave)
		foot = (foot + 1) % 4
		heard.append("step%d" % foot)
		var l := INF
		var r := -INF
		for b in bugs:
			l = minf(l, b.at.x)
			r = maxf(r, b.at.x)
		if (r + off.x + 2.0 > SIZE.x - 7.0 and way > 0.0) or (l + off.x - 2.0 < 7.0 and way < 0.0):
			way = -way
			off.y += 4.0
		else:
			off.x += way * 2.0
	for b in bugs:
		if b.dive < 0.0:
			b.p = (b.p as Vector2).move_toward(b.at + off, dt * 90.0)
			if b.p.y > LINE:         # they have landed: that is the end of it
				lives = 0
				_lost()
				return
	next_shot -= dt
	if next_shot <= 0.0 and not bugs.is_empty() and theirs.size() < 3 + wave / 2:
		next_shot = rng.randf_range(0.5, 1.4) * maxf(0.45, 1.0 - 0.07 * wave)
		var b: Dictionary = bugs[rng.randi() % bugs.size()]
		if b.p.y < PLATE_Y - 6.0:
			theirs.append({"p": b.p + Vector2(0, 4), "v": 44.0 + 4.0 * minf(wave, 8)})

func _dives(dt: float):
	next_dive -= dt
	if next_dive <= 0.0:
		next_dive = maxf(1.6, 5.0 - 0.4 * wave) * rng.randf_range(0.8, 1.3)
		for i in range(2 if wave > 2 else 1):
			var l: Array = bugs.filter(func(b): return b.dive < 0.0 and b.k != "mite")
			if not l.is_empty():
				var b: Dictionary = l[rng.randi() % l.size()]
				b.merge({"dive": 0.0, "from": b.p, "to": gun, "side": -1.0 if b.p.x > SIZE.x * 0.5 else 1.0}, true)
				heard.append("dive")
	for b in bugs:
		if b.dive < 0.0:
			continue
		b.dive += dt * (0.36 + 0.02 * minf(wave, 8))
		var q: float = b.dive
		b.p = (b.from as Vector2).lerp(Vector2(b.to, SIZE.y + 8.0), q * q * 0.6 + q * 0.4) + Vector2(sin(q * TAU) * 26.0 * b.side, 0)
		b.p.x = clampf(b.p.x, 5.0, SIZE.x - 5.0)
		if b.p.y > SIZE.y + 6.0:
			b.dive = -1.0            # round again, in from the top
			b.p = Vector2(b.at.x + off.x, -8.0)
		elif safe <= 0.0 and absf(b.p.x - gun) < 9.0 and absf(b.p.y - GUN_Y) < 5.0:
			_burst(b.p, b.k)
			bugs.erase(b)
			_lost()
			return

func _mother(dt: float):
	if mother.is_empty():
		next_mother -= dt
		if next_mother <= 0.0 and not bugs.is_empty():
			var s := 1.0 if rng.randf() < 0.5 else -1.0
			mother = {"p": Vector2(-9.0 if s > 0.0 else SIZE.x + 9.0, 9.0), "v": 26.0 * s}
			heard.append("mother")
		return
	mother.p.x += mother.v * dt
	if mother.p.x < -10.0 or mother.p.x > SIZE.x + 10.0:
		mother = {}
		next_mother = rng.randf_range(14.0, 24.0)

func _shots(dt: float):
	var keep: Array = []
	for s: Vector2 in shots:
		var gone := false
		for k in range(2):               # half a move at a time, so that nothing is jumped over
			s.y -= SHOT_V * dt * 0.5
			if s.y < 0.0 or _chew(s, -1) or _hit(s):
				gone = true
				break
		if not gone:
			keep.append(s)
	shots = keep
	var left: Array = []
	for s in theirs:
		s.p.y += s.v * dt
		if safe <= 0.0 and absf(s.p.x - gun) < 6.0 and absf(s.p.y - GUN_Y) < 3.5:
			_lost()
			return
		if s.p.y < SIZE.y and not _chew(s.p, 1):
			left.append(s)
	theirs = left

func _hit(s: Vector2) -> bool:
	for b in bugs:
		if absf(b.p.x - s.x) < 5.5 and absf(b.p.y - s.y) < 4.0:
			var n: int = WORTH[b.k] * (2 if b.dive >= 0.0 else 1)
			score += n
			if b.dive >= 0.0:
				pops.append({"p": b.p, "t": 0.0, "text": str(n)})
			_burst(b.p, b.k)
			bugs.erase(b)
			heard.append("pop")
			return true
	if not mother.is_empty() and absf(mother.p.x - s.x) < 8.5 and absf(mother.p.y - s.y) < 4.0:
		score += WORTH.mother
		pops.append({"p": mother.p + Vector2(0, 4), "t": 0.0, "text": str(WORTH.mother)})
		_burst(mother.p, "mother")
		mother = {}
		next_mother = rng.randf_range(16.0, 26.0)
		heard.append("big")
		return true
	return false

## A shot takes a bite out of a plate it meets.
func _chew(p: Vector2, dir: int) -> bool:
	for i in range(PLATES.size()):
		var x := floori(p.x - PLATES[i] + PLATE.x * 0.5)
		var y := floori(p.y - PLATE_Y)
		if x < 0 or y < 0 or x >= PLATE.x or y >= PLATE.y or not plates[i][y][x]:
			continue
		for q: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, dir)]:
			var c := Vector2i(x, y) + q
			if c.x >= 0 and c.y >= 0 and c.x < PLATE.x and c.y < PLATE.y:
				plates[i][c.y][c.x] = false
		heard.append("chip")
		return true
	return false

func _lost():
	lives = maxi(0, lives - 1)
	down = 1.3
	_burst(Vector2(gun, GUN_Y), "gun")
	heard.append("hit")

func _burst(p: Vector2, k: String):
	bursts.append({"p": p, "t": 0.0, "col": {"mite": Color("#5fe08a"), "wasp": Color("#a07cff"), "beetle": Color("#ff6fb5"), "mother": Color("#f2604f")}.get(k, Color("#6fe3f2")), "n": 14 if k in ["gun", "mother"] else 7})

## Plays by itself while nobody does.
func demo() -> Array:
	var to := SIZE.x * 0.5
	var near := INF
	for b in bugs:
		if absf(b.p.x - gun) < near:
			near = absf(b.p.x - gun)
			to = b.p.x + way * 5.0
	for s in theirs:
		if absf(s.p.x - gun) < 9.0 and s.p.y > 78.0:
			to = gun + (20.0 if gun < s.p.x and gun < SIZE.x - 20.0 or gun < 20.0 else -20.0) * (-1.0 if gun < s.p.x and gun > 20.0 else 1.0)
	return [Vector2(clampf((to - gun) / 4.0, -1.0, 1.0), 0), true]

## On a CanvasItem whose units are blocks.
func draw(ci: CanvasItem):
	for s in stars:
		ci.draw_rect(Rect2(s[0], Vector2(0.8, 0.8)), Color(0.75, 0.82, 1.0, s[1] * (0.55 + 0.25 * sin(t * 1.7 + s[0].x))))
	# the airlock's sill, that you slide along
	ci.draw_rect(Rect2(0, SIZE.y - 5.0, SIZE.x, 5.0), Color("#27304a"))
	ci.draw_rect(Rect2(0, SIZE.y - 5.0, SIZE.x, 0.8), Color("#6f86b8"))
	for i in range(18):
		ci.draw_rect(Rect2(i * 10.0 + 1.0, SIZE.y - 3.0, 5.0, 1.2), Color("#ffce5c", 0.55 if i % 2 == int(t * 2.0) % 2 else 0.2))
	for i in range(PLATES.size()):
		for y in range(PLATE.y):
			for x in range(PLATE.x):
				if plates[i][y][x]:
					var q := Vector2(PLATES[i] - PLATE.x * 0.5 + x, PLATE_Y + y)
					var open: bool = y == 0 or not plates[i][y - 1][x]
					ci.draw_rect(Rect2(q, Vector2.ONE), Color("#b8c6de") if open else Color("#6d7fa6") if (x + y) % 5 else Color("#8a9cc0"))
	for b in bugs:
		var pic: Array = PICS[b.k][foot % 2 if b.dive < 0.0 else int(t * 10.0) % 2]
		Blocks.put(ci, pic, b.p, 1.0)
	if not mother.is_empty():
		Blocks.put(ci, MOTHER, mother.p + Vector2(0, sin(t * 6.0) * 0.6), 1.0)
	for s: Vector2 in shots:
		ci.draw_rect(Rect2(s - Vector2(1.6, 3.0), Vector2(3.2, 6.0)), Color(0.45, 0.9, 1.0, 0.22))
		ci.draw_rect(Rect2(s - Vector2(0.6, 2.2), Vector2(1.2, 4.4)), Color("#d9fbff"))
	for s in theirs:
		var z := 0.8 if int(t * 12.0) % 2 == 0 else -0.8
		ci.draw_rect(Rect2(s.p - Vector2(2, 3), Vector2(4, 6)), Color(1.0, 0.35, 0.3, 0.2))
		ci.draw_rect(Rect2(s.p + Vector2(-0.6 + z, -2.2), Vector2(1.2, 2.2)), Color("#ff8a6a"))
		ci.draw_rect(Rect2(s.p + Vector2(-0.6 - z, 0), Vector2(1.2, 2.2)), Color("#ffd0a8"))
	if down <= 0.0 and not over and (safe <= 0.0 or int(t * 9.0) % 2 == 0):
		Blocks.put(ci, GUN, Vector2(gun, GUN_Y), 1.0)
	for e in bursts:
		var q: float = e.t / 0.4
		for i in range(e.n):
			var d := Vector2.from_angle(i * TAU / e.n + e.p.x) * (3.0 + 9.0 * q) * (0.6 + 0.4 * ((i * 7) % 3))
			ci.draw_rect(Rect2(e.p + d - Vector2(0.7, 0.7), Vector2(1.5, 1.5) * (1.0 - q * 0.5)), Color((e.col as Color).lightened(0.4 * (1.0 - q)), 1.0 - q))
	for e in pops:
		Blocks.text(ci, e.text, e.p - Vector2(0, 4.0 + 8.0 * e.t), 0.9, Color("#ffce5c"), 1, clampf((0.9 - e.t) * 3.0, 0.0, 1.0))
	if clear > 0.0 and wave > 0:
		Blocks.text(ci, "WAVE %d" % wave, Vector2(SIZE.x * 0.5, 78.0), 2.0, Color("#6fe3f2"), 1, clampf(clear * 2.0, 0.0, 1.0))
