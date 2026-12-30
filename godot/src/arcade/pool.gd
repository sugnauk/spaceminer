extends RefCounted
## A game of eight-ball without a screen (pool_table.gd shows it): the balls on
## the cloth, whose turn it is, and how somebody at the table plays it.
##
## Lengths are hundredths of the table's width: the cloth is 200 by 100. Balls
## 1 to 7 are plain, 9 to 15 striped, 8 is black, 0 is the one you hit. Who pots
## first gets that kind. Clear yours, then the black, and you have won; the black
## any sooner loses. Hitting nothing, or the wrong kind first, or potting the
## white is a foul: the other one puts the white where they like.

const L := 200.0
const W := 100.0
const R := 3.0
const STEP := 1.0 / 240.0
const ROLL := 26.0               # how quickly a ball slows, a second
const MOST := 390.0              # the hardest shot
const POCKETS := [Vector2(0, 0), Vector2(L * 0.5, -1.5), Vector2(L, 0), Vector2(0, W), Vector2(L * 0.5, W + 1.5), Vector2(L, W)]
const MOUTH := [5.4, 4.3, 5.4, 5.4, 4.3, 5.4]      # how near its middle a ball drops
const HEAD := 50.0               # where the white starts
const FOOT := 145.0

var rng := RandomNumberGenerator.new()
var balls: Array = []            # {p, v, on, q: how it lies (Basis)}
var turn := 0                    # 0 you, 1 them
var kind := [-1, -1]             # 0 plain, 1 striped, -1 not settled
var hand := false                # whose turn it is may place the white
var moving := false
var first := -1                  # the ball the white met first
var potted: Array = []           # this shot
var winner := -1
var said := ""                   # what the last shot came to, in words
var opening := true
var heard: Array = []            # [sound, how hard 0 to 1]
var left := 0.0

func start(seed_: int, who := 0):
	rng.seed = seed_
	turn = who
	balls.clear()
	for i in range(16):
		balls.append({"p": Vector2(HEAD, W * 0.5), "v": Vector2.ZERO, "on": true, "q": Basis(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0.3).normalized(), rng.randf() * TAU)})
	var ids := [1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12, 13, 14, 15]
	for i in range(ids.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x: int = ids[i]
		ids[i] = ids[j]
		ids[j] = x
	for r in range(5):
		for c in range(r + 1):
			var id: int = 8 if r == 2 and c == 1 else ids.pop_back()
			balls[id].p = Vector2(FOOT + r * (R * 1.74 + 0.05), W * 0.5 + (c - r * 0.5) * (R * 2.0 + 0.08))

static func kind_of(id: int) -> int:
	return -1 if id == 0 or id == 8 else (0 if id < 8 else 1)

func left_of(who: int) -> Array:
	return range(1, 16).filter(func(i): return balls[i].on and kind_of(i) == kind[who]) if kind[who] >= 0 else []

## What who may hit first.
func allowed(who: int) -> Array:
	if kind[who] < 0:
		return range(1, 16).filter(func(i): return balls[i].on and i != 8)
	var l := left_of(who)
	return l if not l.is_empty() else [8]

func fits(p: Vector2) -> bool:
	if p.x < R or p.y < R or p.x > L - R or p.y > W - R:
		return false
	for i in range(1, 16):
		if balls[i].on and balls[i].p.distance_to(p) < R * 2.05:
			return false
	return range(6).all(func(i): return p.distance_to(POCKETS[i]) > MOUTH[i] + 1.5)

func place(p: Vector2):
	if hand and not moving and fits(p):
		balls[0].p = p

## power 0 to 1.
func shoot(dir: Vector2, power: float):
	if moving or winner >= 0:
		return
	balls[0].v = dir.normalized() * MOST * clampf(power, 0.03, 1.0)
	moving = true
	hand = false
	first = -1
	potted.clear()
	said = ""
	left = 0.0
	heard.append(["cue", power])

func step(dt: float):
	if not moving:
		return
	left += minf(dt, 0.05)
	while left >= STEP and moving:
		left -= STEP
		_tick()

func _tick():
	var live: Array = balls.filter(func(b): return b.on)
	var any := false
	for b in live:
		var s: float = b.v.length()
		if s <= 0.0:
			continue
		any = true
		b.p += b.v * STEP
		b.q = Basis(Vector3(-b.v.y, b.v.x, 0.0) / s, s * STEP / R) * b.q      # it rolls
		b.v = b.v * (maxf(0.0, s - ROLL * STEP - s * 0.22 * STEP) / s)
	if not any:
		moving = false
		_judge()
		return
	for i in range(live.size()):
		var a: Dictionary = live[i]
		for j in range(i + 1, live.size()):
			var b: Dictionary = live[j]
			if a.v == Vector2.ZERO and b.v == Vector2.ZERO:
				continue
			var d: Vector2 = b.p - a.p
			var far := d.length_squared()
			if far >= R * R * 4.0 or far <= 0.0:
				continue
			far = sqrt(far)
			var n := d / far
			var push := n * (R * 2.0 - far) * 0.5
			a.p -= push
			b.p += push
			var k: float = (a.v - b.v).dot(n)
			if k > 0.0:
				a.v -= n * k * 0.97
				b.v += n * k * 0.97
				heard.append(["ball", clampf(k / 200.0, 0.0, 1.0)])
				if a == balls[0] and first < 0:
					first = balls.find(b)
	for i in range(16):
		var b: Dictionary = balls[i]
		if b.on and b.v != Vector2.ZERO:
			_edge(i, b)

func _edge(i: int, b: Dictionary):
	if b.p.x > 9.0 and b.p.x < L - 9.0 and b.p.y > 6.0 and b.p.y < W - 6.0:
		return
	for k in range(6):
		if b.p.distance_to(POCKETS[k]) < MOUTH[k]:
			b.on = false
			b.v = Vector2.ZERO
			b["hole"] = k
			potted.append(i)
			heard.append(["pot", 0.8])
			return
	var open: bool = absf(b.p.x - L * 0.5) < 4.0      # at the mouth of a middle pocket
	var was: Vector2 = b.v
	if b.p.x < R and b.v.x < 0.0 or b.p.x > L - R and b.v.x > 0.0:
		b.v.x *= -0.76
		b.p.x = clampf(b.p.x, R, L - R)
	if not open and (b.p.y < R and b.v.y < 0.0 or b.p.y > W - R and b.v.y > 0.0):
		b.v.y *= -0.76
		b.p.y = clampf(b.p.y, R, W - R)
	if open and (b.p.y < -2.0 or b.p.y > W + 2.0):    # nowhere to go but in
		b.v.y = -b.v.y * 0.5
		b.p.y = clampf(b.p.y, -2.0, W + 2.0)
	if b.v != was:
		heard.append(["rail", clampf((b.v - was).length() / 400.0, 0.0, 1.0)])

## All is still: what the shot came to.
func _judge():
	var ok: Array = allowed_before()
	var foul := ""
	if potted.has(0):
		foul = "the white went down"
	elif first < 0:
		foul = "nothing was hit"
	elif not ok.has(first):
		foul = "wrong ball first"
	if potted.has(8):
		if opening:                  # off the break it goes back on its spot
			balls[8].on = true
			balls[8].p = _spot(Vector2(FOOT, W * 0.5))
			potted.erase(8)
		else:
			winner = turn if foul == "" and ok == [8] else 1 - turn
			said = "%s the black" % (["You sank", "They sank"][turn]) + ("" if winner == turn else (" too soon" if ok != [8] else ", but " + foul))
			return
	var mine: Array = potted.filter(func(i): return i != 0)
	if kind[0] < 0 and foul == "" and not mine.is_empty() and not opening:
		kind[turn] = kind_of(mine[0])
		kind[1 - turn] = 1 - kind[turn]
		said = "%s the %s" % [["You have", "They have"][turn], ["plain ones", "stripes"][kind[turn]]]
	var again: bool = foul == "" and mine.any(func(i): return kind[turn] < 0 or kind_of(i) == kind[turn])
	opening = false
	if foul != "":
		said = "Foul: " + foul
		if potted.has(0):
			balls[0].on = true
			balls[0].p = _spot(Vector2(HEAD, W * 0.5))
	if not again:
		turn = 1 - turn
		hand = foul != ""

## What could rightly be hit when the shot was played: what is there now and what it took.
func allowed_before() -> Array:
	var there := func(i): return balls[i].on or potted.has(i)
	if kind[turn] < 0:
		return range(1, 16).filter(func(i): return i != 8 and there.call(i))
	var l := range(1, 16).filter(func(i): return kind_of(i) == kind[turn] and there.call(i))
	return l if not l.is_empty() else [8]

func _spot(p: Vector2) -> Vector2:
	for i in range(60):
		var q := p + Vector2(i * 0.5 * (1.0 if i % 2 else -1.0), 0)
		if range(16).all(func(k): return not balls[k].on or balls[k].p == q or balls[k].p.distance_to(q) > R * 2.05):
			return q
	return p

## The first ball in the way from a towards dir: [how far, which], or [to the cushion, -1].
func ray(a: Vector2, dir: Vector2) -> Array:
	var best := INF
	var id := -1
	for i in range(1, 16):
		if not balls[i].on:
			continue
		var d: Vector2 = balls[i].p - a
		var along := d.dot(dir)
		var off := absf(d.cross(dir))
		if along <= 0.0 or off >= R * 2.0:
			continue
		var at := along - sqrt(R * R * 4.0 - off * off)
		if at < best:
			best = at
			id = i
	if id < 0:
		best = minf(((L - R if dir.x > 0.0 else R) - a.x) / dir.x if absf(dir.x) > 0.0001 else INF, ((W - R if dir.y > 0.0 else R) - a.y) / dir.y if absf(dir.y) > 0.0001 else INF)
	return [maxf(best, 0.0), id]

func _clear(a: Vector2, b: Vector2, but: Array) -> bool:
	for i in range(1, 16):
		if balls[i].on and not but.has(i) and Geometry2D.get_closest_point_to_segment(balls[i].p, a, b).distance_to(balls[i].p) < R * 2.0:
			return false
	return true

## The best pot from where the white is, {dir, power, worth}; worth 0: none.
func pot(from: Vector2) -> Dictionary:
	var best := {"dir": Vector2.RIGHT, "power": 0.4, "worth": 0.0}
	for id in allowed(turn):
		var b: Vector2 = balls[id].p
		for k in range(6):
			var hole: Vector2 = POCKETS[k] + (Vector2(L, W) * 0.5 - POCKETS[k]).normalized() * 1.5
			var way := (hole - b).normalized()
			var ghost: Vector2 = b - way * R * 2.0
			var line := ghost - from
			var cut := line.normalized().dot(way)
			if cut < 0.25 or (k in [1, 4] and absf(way.y) < 0.5) or ghost.x < R or ghost.y < R or ghost.x > L - R or ghost.y > W - R:
				continue
			if not _clear(from, ghost, [id]) or not _clear(b, hole, [id]):
				continue
			var far := line.length() + b.distance_to(hole) / cut
			var worth := cut * cut / (60.0 + far)
			if worth > best.worth:
				best = {"dir": line.normalized(), "power": clampf((sqrt(2.0 * ROLL * far) * 1.5 + 35.0 / cut) / MOST, 0.14, 0.75), "worth": worth}
	return best

## Their turn: where they put the white (if they may), and the shot. skill 0 to 1.
func think(skill: float) -> Dictionary:
	var shot := pot(balls[0].p)
	if hand:
		for i in range(40):
			var q := Vector2(rng.randf_range(R, L - R), rng.randf_range(R, W - R))
			if fits(q):
				var s := pot(q)
				if s.worth > shot.worth:
					shot = s
					balls[0].p = q
	if opening:
		return {"dir": (balls[_front()].p - balls[0].p).normalized().rotated(rng.randf_range(-0.012, 0.012)), "power": 0.95}
	if shot.worth <= 0.0:            # nothing on: hit one of theirs, off a cushion if it must be
		var ok := allowed(turn)
		var dirs: Array = []
		for i in range(180):
			var d := Vector2.from_angle(i * TAU / 180.0)
			var hit := ray(balls[0].p, d)
			if ok.has(hit[1]):
				dirs.append(d)
			elif hit[1] < 0:
				var at: Vector2 = balls[0].p + d * hit[0]
				var back := Vector2(-d.x if at.x < R + 0.1 or at.x > L - R - 0.1 else d.x, -d.y if at.y < R + 0.1 or at.y > W - R - 0.1 else d.y)
				if dirs.is_empty() and ok.has(ray(at, back)[1]):
					shot.dir = d
		if not dirs.is_empty():
			shot.dir = dirs[rng.randi() % dirs.size()]
		shot.power = 0.42
	var slip := lerpf(0.034, 0.006, skill)
	return {"dir": (shot.dir as Vector2).rotated(rng.randfn(0.0, slip)), "power": clampf(shot.power * rng.randf_range(0.92, 1.12), 0.1, 1.0)}

func _front() -> int:
	var id := 1
	for i in range(1, 16):
		if balls[i].p.x < balls[id].p.x:
			id = i
	return id
