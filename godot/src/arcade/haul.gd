extends RefCounted
## LONG HAUL, the machine you sit at (arcade/machine.gd shows it). You drive a
## cargo train through a ring of drifting rock: every pod it picks up couples on
## as one more wagon. Drive through the dock whenever you like to unload: each
## wagon pays more than the one before, so a long train is worth the nerves.
## The edges of the screen join up. Rocks, and your own train, end the run.
## The same calls as swarm.gd.

const Blocks := preload("res://src/arcade/blocks.gd")
const NAME := "LONG HAUL"
const HOW := "Pick up pods, then unload the train at the dock. Don't hit it or the rocks"
const LAP := "RUN"
const SIZE := Vector2(180, 132)
const GRID := Vector2i(20, 14)
const CELL := 9.0
const TOP := 3.0                 # the grid's own edge above
const START := Vector2i(4, 7)
const GUN := ["..cccc..", ".cwwwwc.", "ccwwwwcc", "cccccccc", ".W.WW.W."]
const HEAD := ["CccccwC.", "ccccwwwC", "cCccwwww", "ccccwwwC", "CccccwC."]
const POD := [[".yyyyy.", "yYyyyYy", "yyyyyyy", "yYyyyYy", ".yyyyy."], [".ppppp.", "pPpppPp", "ppppppp", "pPpppPp", ".ppppp."], [".ggggg.", "gGgggGg", "ggggggg", "gGgggGg", ".ggggg."], [".bbbbb.", "bBbbbBb", "bbbbbbb", "bBbbbBb", ".bbbbb."]]
const ROCK := [["..WWW...", ".WWWkWW.", "WWkWWWWW", "WWWWWWkW", "WWWkWWWW", ".WWWWWW.", "..kWWk.."], [".WWWW...", "WWkWWWW.", "WWWWWkWW", "kWWWWWWW", ".WWkWWW.", "..WWWWk.", "...WW..."]]

var rng := RandomNumberGenerator.new()
var score := 0
var wave := 1                    # one more with every load brought in
var lives := 3
var over := false
var heard: Array = []
var train: Array = []            # cells, the engine first
var loads: Array = []            # each wagon's colour
var dir := Vector2i.RIGHT
var turns: Array = []            # asked for and not yet taken
var last := Vector2.ZERO         # the stick, a moment ago
var move := 0.0                  # how far into the next cell, 0 to 1
var gone := Vector2i.ZERO        # the cell the last wagon has just left
var pods: Array = []             # {c, k}
var rocks: Array = []            # {c, k}
var dock := Vector2i.ZERO
var down := 0.0
var bits: Array = []             # {p, t, col}
var pops: Array = []             # {p, t, text}
var t := 0.0

func start(seed_: int):
	rng.seed = seed_
	rocks.clear()
	_reset()
	_dock()
	for i in range(3):
		_rock()
	for i in range(2):
		_pod()

func _reset():
	train = [START, START - Vector2i(1, 0)]
	loads = [-1]                 # the tender: always there, worth nothing
	gone = START - Vector2i(2, 0)
	dir = Vector2i.RIGHT
	turns.clear()
	move = 0.0

func _wrap(c: Vector2i) -> Vector2i:
	return Vector2i(posmod(c.x, GRID.x), posmod(c.y, GRID.y))

func _taken(c: Vector2i) -> bool:
	return train.has(c) or c == dock or c == gone or pods.any(func(q): return q.c == c) or rocks.any(func(q): return q.c == c)

## A free cell, not right in front of the engine nor on the way in.
func _cell() -> Vector2i:
	for i in range(300):
		var c := Vector2i(rng.randi_range(1, GRID.x - 2), rng.randi_range(1, GRID.y - 2))
		if _taken(c) or c.y == START.y and c.x < START.x + 6:
			continue
		if range(5).any(func(k): return _wrap(train[0] + dir * k) == c):
			continue
		return c
	return Vector2i(-1, -1)

func _pod():
	var c := _cell()
	if c.x >= 0:
		pods.append({"c": c, "k": rng.randi() % POD.size()})

func _rock():
	var c := _cell()
	if c.x >= 0 and not rocks.any(func(q): return Vector2(q.c - c).length() < 2.5) and Vector2(dock - c).length() > 2.0:
		rocks.append({"c": c, "k": rng.randi() % ROCK.size()})

func _dock():
	dock = Vector2i(-9, -9)
	dock = _cell()
	if rocks.any(func(q): return Vector2(q.c - dock).length() < 2.0):
		rocks = rocks.filter(func(q): return Vector2(q.c - dock).length() >= 2.0)

func at(c: Vector2i) -> Vector2:
	return Vector2(c.x + 0.5, c.y + 0.5) * CELL + Vector2(0, TOP)

func speed() -> float:           # cells a second
	return minf(5.0 + 0.35 * (wave - 1) + 0.06 * loads.size(), 9.5)

func step(dt: float, stick: Vector2, _fire: bool):
	t += dt
	for l in [bits, pops]:
		for e in l:
			e.t += dt
	bits = bits.filter(func(e): return e.t < 0.5)
	pops = pops.filter(func(e): return e.t < 1.0)
	if over:
		return
	if down > 0.0:
		down -= dt
		if down <= 0.0:
			if lives <= 0:
				over = true
				heard.append("over")
			else:
				rocks = rocks.filter(func(q): return q.c.y != START.y or q.c.x > START.x + 6)
				_reset()
		return
	_steer(stick)
	move += dt * speed()
	while move >= 1.0 and down <= 0.0:
		move -= 1.0
		_roll()

## A push of the stick is one turn; two quick ones are both taken, a cell apart.
func _steer(s: Vector2):
	var want := Vector2i.ZERO
	if s.length() > 0.5:
		want = Vector2i(int(signf(s.x)), 0) if absf(s.x) > absf(s.y) else Vector2i(0, int(signf(s.y)))
	var was := Vector2i.ZERO
	if last.length() > 0.5:
		was = Vector2i(int(signf(last.x)), 0) if absf(last.x) > absf(last.y) else Vector2i(0, int(signf(last.y)))
	last = s
	if want == Vector2i.ZERO or want == was:
		return
	var from: Vector2i = turns[-1] if not turns.is_empty() else dir
	if want != from and want != -from and turns.size() < 2:
		turns.append(want)

func _roll():
	if not turns.is_empty():
		dir = turns.pop_front()
	var c := _wrap(train[0] + dir)
	if rocks.any(func(q): return q.c == c) or train.slice(0, -1).has(c):
		_crash()
		return
	gone = train[-1]
	train.push_front(c)
	train.pop_back()
	for q in pods:
		if q.c == c:
			pods.erase(q)
			train.append(gone)
			loads.append(q.k)
			score += 10
			heard.append("pick")
			_pod()
			break
	if c == dock and loads.size() > 1:
		var n := loads.size() - 1
		var pay := 10 * n * (n + 1)
		score += pay
		pops.append({"p": at(dock), "t": 0.0, "text": "+%d" % pay})
		for i in range(2, train.size()):
			bits.append({"p": at(train[i]), "t": 0.0, "col": Color("#ffce5c")})
		train = train.slice(0, 2)
		loads = [-1]
		wave += 1
		heard.append("unload")
		_dock()
		_rock()
		if pods.size() < 4 and wave % 2 == 0:
			_pod()

func _crash():
	lives -= 1
	down = 1.3
	heard.append("hit")
	for c in train:
		bits.append({"p": at(c), "t": 0.0, "col": Color("#6fe3f2")})

## Plays by itself: the nearest pod, or the dock with five on, round what is in the way.
func demo() -> Array:
	var goal: Vector2i = dock if loads.size() > 5 or pods.is_empty() else pods[0].c
	var best := dir
	var cost := INF
	for d in [dir, Vector2i(dir.y, -dir.x), Vector2i(-dir.y, dir.x)]:
		var c := _wrap(train[0] + d)
		if rocks.any(func(q): return q.c == c) or train.slice(0, -1).has(c):
			continue
		var o := Vector2i(absi(c.x - goal.x), absi(c.y - goal.y))
		var k := float(mini(o.x, GRID.x - o.x) + mini(o.y, GRID.y - o.y))
		if k < cost:
			cost = k
			best = d
	last = Vector2.ZERO
	return [Vector2(best), false]

func draw(ci: CanvasItem):
	for y in range(GRID.y):
		for x in range(GRID.x):
			ci.draw_rect(Rect2(at(Vector2i(x, y)) - Vector2(0.4, 0.4), Vector2(0.8, 0.8)), Color(0.55, 0.65, 0.9, 0.16))
	var d := at(dock)
	var lit := 0.5 + 0.5 * sin(t * 5.0) if loads.size() > 1 else 0.15
	ci.draw_rect(Rect2(d - Vector2(6, 6), Vector2(12, 12)), Color(0.37, 0.88, 0.54, 0.12 + 0.16 * lit))
	for q in [Vector2(-6, -6), Vector2(4, -6), Vector2(-6, 4), Vector2(4, 4)]:
		ci.draw_rect(Rect2(d + q, Vector2(2, 2)), Color("#5fe08a").lerp(Color.WHITE, 0.4 * lit))
	Blocks.put(ci, ["..g..", "..g..", "g.g.g", ".ggg.", "..g.."], d + Vector2(0, sin(t * 4.0) * 0.6), 1.0)
	for q in rocks:
		Blocks.put(ci, ROCK[q.k], at(q.c), 1.1)
	for q in pods:
		Blocks.put(ci, POD[q.k], at(q.c) + Vector2(0, sin(t * 3.0 + q.c.x) * 0.5), 1.0)
	if down <= 0.0 and not over:
		for i in range(train.size() - 1, -1, -1):
			var to: Vector2i = _wrap(train[0] + (turns[0] if not turns.is_empty() else dir)) if i == 0 else train[i - 1]
			var a := at(train[i])
			var b := at(to)
			if a.distance_to(b) > CELL * 1.5:       # over the edge: it slides out here
				b = a + (a - b).normalized() * CELL
			var p := a.lerp(b, move)
			var way := (b - a).angle()
			if i > 0:
				ci.draw_line(p, p + (b - a) * 0.6, Color("#8b95ad"), 1.4)
			ci.draw_set_transform(p, way if i > 0 or absf(way) < 3.0 else 0.0, Vector2(-1.0 if i == 0 and absf(way) >= 3.0 else 1.0, 1.0))
			if i == 0:
				Blocks.put(ci, HEAD, Vector2.ZERO, 1.05)
			elif loads[i - 1] < 0:
				Blocks.put(ci, ["CCCCCC.", "CccccC.", "CccccC.", "CccccC.", "CCCCCC."], Vector2.ZERO, 1.0)
			else:
				Blocks.put(ci, POD[loads[i - 1]], Vector2.ZERO, 1.0)
			ci.draw_set_transform(Vector2.ZERO)
	for e in bits:
		for i in range(5):
			ci.draw_rect(Rect2(e.p + Vector2.from_angle(i * 1.26 + e.p.x) * 14.0 * e.t - Vector2(0.6, 0.6), Vector2(1.3, 1.3)), Color(e.col, 1.0 - e.t * 2.0))
	for e in pops:
		Blocks.text(ci, e.text, e.p - Vector2(0, 7.0 + 8.0 * e.t), 1.2, Color("#ffce5c"), 1, clampf((1.0 - e.t) * 3.0, 0.0, 1.0))
