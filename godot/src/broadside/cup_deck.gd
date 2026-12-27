extends RefCounted
## A Broadside cup on a station's deck: the round it is played on, its tables,
## the board with the faces of those still in it, the trophy, the players and
## those who look on, and over the middle table, large enough for the whole deck,
## a match and its ships (watch.gd): the one you got up from, or else one that is
## being played at the next table. It stands on the deck's roomiest square, where
## a festival would (never both).
## Models: art/voxel/pipeline/cup.py. What is played: cup.gd.

const Fest := preload("res://src/stations/festival_deck.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const People := preload("res://src/broadside/people.gd")
const Watch := preload("res://src/broadside/watch.gd")
const Card := preload("res://src/broadside/card.gd")
const V := 1.5
const CELL := 1.5                # world units in one of the board's measures (cup.py)
const NONE := Color(0, 0, 0, 1)
const WARM := Color(1.0, 0.76, 0.42)
const LIGHT := {"amb": "#1e2a4c", "lamp": "#6f9be0", "hall": "#4a5f92", "pool": "#3c78ff28", "bg": "#04060d", "lamp_k": 0.6}
const HIGH := 58.0               # the ships, over the floor
const FACE_H := 8.0              # a face on the board, in its cells

var room
var cup                          # cup.gd
var c := Vector2.INF
var kept := Rect2()
var square := -1
var pieces: Array = []           # [model, p, lift, order]
var tables: Array = []           # {p, z}: the middle one first
var seats: Array = []            # {p, z, who, face}
var watch: Watch                 # the match and the ships over it
var pairs: Array = []            # [who, who, does it count] of those at the other tables
var faces: Array = []            # [who, cell x, cell z, size]: up on the board
var real := false                # the ships are those of your own match
var places: Array = []
var lights: Array = []
var known := []
var games := 0                   # started here
var look := 0.0

func _init(r):
	room = r
	cup = r.g.broadside.cup
	watch = Watch.new(r)

static func light(rs: Dictionary) -> Dictionary:
	var out := rs.duplicate()
	for w in LIGHT:
		out[w] = LIGHT[w] if w == "lamp_k" else "#" + Color(str(rs[w])).lerp(Color(str(LIGHT[w])), 0.85).to_html()
	return out

func claim(i: int):
	square = i
	if i < 0:
		return
	var s: Array = room.plan.squares[i]
	c = room.at(0, s[0] + s[2] * 0.5, s[1] + s[3] * 0.5)
	room.solids.append(Rect2(c - Vector2(84, 74), Vector2(168, 112)))
	kept = Rect2(c - Vector2(250, 180), Vector2(500, 340))
	room.doorways.append(kept)

## Is there deck there, with nothing on it?
func _free(p: Vector2, r: float) -> bool:
	var q: Vector2 = room._tiles(p)
	return room.FLOORS[0].grid.at(floori(q.x), floori(q.y)) != 0 and not room.blocked(p, r)

func _strips(nm: String, n: int, p: Vector2, lift: float, order: float):
	var s = room.vox.sprite(nm + "_0")
	if s == null:
		return
	var w: float = (float(s.w) - 2.0 * float(s.pad) - 2.0) * 0.5 * V
	for i in range(n):
		pieces.append(["%s_%d" % [nm, i], p + Vector2((i - (n - 1) * 0.5) * w, 0), lift, order])

func build():
	if c == Vector2.INF or cup.cur().is_empty():
		c = Vector2.INF
		return
	room.doorways.erase(kept)
	var z: float = room.floor_z(c)
	_strips("vx_cup_dais", 3, c, z, c.y - 110.0)
	_strips("vx_cup_board", 3, c + Vector2(0, -88), z, c.y - 88.0)
	pieces.append(["vx_cup_plinth", c + Vector2(0, -44), z + 6.0, c.y - 44.0])
	pieces.append([str(cup.kind().trophy), c + Vector2(0, -44), z + 6.0 + 19.0 * V, c.y - 43.8])
	_table(c + Vector2(0, 14), z + 6.0)
	for s in [-1.0, 1.0]:             # the round's other tables, where there is room
		for o in [Vector2(146, 10), Vector2(136, 44), Vector2(120, 78), Vector2(146, -30), Vector2(96, 104), Vector2(168, 60)]:
			var p := c + Vector2(o.x * s, o.y)
			if [Vector2(-36, 0), Vector2(36, 0), Vector2(0, -20), Vector2(0, 24), Vector2.ZERO].any(func(q): return not _free(p + q, 7.0)):
				continue
			_table(p, z)
			lights.append([p + Vector2(0, 14), 46.0, 100.0, WARM, 0.7])
			room.glow(p + Vector2(0, 6), 80.0, Color(WARM, 0.24))
			break
	for i in range(44):               # they stand round it and look on
		var a := (i + 0.5) * TAU / 44.0
		var p := c + Vector2(cos(a) * (112.0 + 15.0 * (i % 3)), sin(a) * (70.0 + 13.0 * (i % 3)))
		if sin(a) < -0.2 or absf(p.x - c.x) < 22.0:
			continue
		if _free(p, 6.0):
			places.append(p)
			room.add_spot("watch", p, (c - p).angle(), 0)
	for s in [-1.0, 1.0]:
		var a := c + Vector2(s * 42.0, 124.0)      # the way in, between two strings of cards
		var e := a + Vector2(s * 165.0, 0.0)
		if _free(a, 5.0) and _free(e, 5.0):
			pieces.append(["vx_cup_string", (a + e) * 0.5, z + 32.0, a.y])
			for p in [a, e]:
				pieces.append(["vx_cup_post", p, z, p.y + 0.1])
				room.solids.append(Rect2(p - Vector2(5, 4), Vector2(10, 8)))
		lights.append([c + Vector2(s * 64.0, -70), 60.0, 120.0, WARM, 0.7])
	lights.append([c + Vector2(0, -20), 74.0, 150.0, WARM, 0.5])
	room.glow(c + Vector2(0, 10), 170.0, Color(0.3, 0.6, 1.0, 0.16))
	refresh()

func _table(p: Vector2, z: float):
	pieces.append(["vx_decor_cards", p, z, p.y])
	room.solids.append(Rect2(p - Vector2(44, 10), Vector2(88, 20)))
	tables.append({"p": p, "z": z})

func gather(crowd):
	var n := 0
	for p in crowd.npcs:
		if n < places.size() and not p.has("day"):
			crowd.settle_in(p, places[(n * 7) % places.size()] if places.size() % 7 != 0 else places[n])
			n += 1

# ------------------------------------------------------------- how it stands

## Who sits where, who is on the board and which ships are up: again when a
## match has been played.
func refresh():
	var s: Dictionary = room.g.broadside.st()
	var now: Array = [cup.round_now(), cup.cur().get("in", false), room.g.broadside.in_cup(), s.game.hash() if bool(s.on) else 0]
	if now == known or cup.cur().is_empty():
		return
	known = now
	_seat()
	_faces()
	_match()

func _seat():
	seats = []
	pairs = []
	var over: bool = cup.winner() != ""
	var l: Array = cup.round_(cup.round_now() - (1 if over else 0))
	var mine: int = l.find("you") / 2 if l.has("you") else 0      # the match in the middle: yours
	var n := 1
	for i in range(l.size() / 2):
		var at := 0
		if i != mine:
			if n >= tables.size():
				continue
			at = n
			n += 1
			pairs.append([str(l[i * 2]), str(l[i * 2 + 1]), not over])
		for q in range(2):
			_sit(str(l[i * 2 + q]), at, q)
	if pairs.is_empty() and tables.size() > 1:      # nobody left to play it: two who are out play for fun
		var out: Array = cup.cur().field.filter(func(x): return x != "you" and not l.has(x))
		if out.size() > 1:
			var k: int = absi(int(cup.cur().seed)) % out.size()
			pairs.append([str(out[k]), str(out[(k + 1) % out.size()]), false])
			for q in range(2):
				_sit(pairs[0][q], 1, q)

func _sit(who: String, at: int, q: int):
	if who == "you":
		return                           # your chair is empty until you take it
	var tb: Dictionary = tables[at]
	seats.append({"p": tb.p + Vector2(-17.0 if q == 0 else 17.0, 1.0), "z": tb.z, "face": 0.0 if q == 0 else PI,
		"who": Folk.make(str(People.who(who).folk), 7 + absi(who.hash()) % 50)})

func _faces():
	faces = []
	var out := 4 if cup.cur().field.size() == 8 else 2
	for r in range(2):
		var l: Array = cup.round_(r)
		var outer: bool = r == 0 and out == 4
		if r == 1 and out == 2:
			break                        # four of them fill the inner plates; the middle shows who won
		for i in range(l.size()):
			if cup.round_now() > r and not cup.cur().rounds[r].has(l[i]):
				continue                 # out: the face comes down
			var half := l.size() / 2
			var j := i if i < half else i - half
			var s := -1.0 if i < half else 1.0
			faces.append([str(l[i]), s * (63.8 if outer else 28.8), (20.4 + (3 - j) * 9.4) if outer else (25.1 + (1 - j) * 18.8), FACE_H])
	if cup.winner() != "":
		faces.append([cup.winner(), 0.0, 33.0, 15.0])

## What is up over the middle: your own match while it is under way, else one of
## theirs, first those of this round nobody has watched yet.
func _match():
	real = false
	if room.g.broadside.in_cup():
		var m = room.g.broadside.Rules.new()
		if m.load_(room.g.broadside.st().game) and not m.fleets[0].is_empty() and not m.fleets[1].is_empty():
			real = true
			watch.flip = cup.round_(cup.round_now()).find("you") % 2 == 1      # yours on the side you sit
			watch.still(m)
			return
	watch.flip = false
	if pairs.is_empty():
		watch.m = null
		watch.up = [[], []]
		return
	var fresh := pairs.filter(func(q): return q[2] and cup.seen(q[0]) == "")
	var q: Array = fresh[0] if not fresh.is_empty() else pairs[games % pairs.size()]
	if watch.m != null and watch.who == [q[0], q[1]] and not watch.ended():
		return
	games += 1
	watch.start(q[0], q[1], hash([int(cup.cur().seed), cup.round_now(), q[0], games]) & 0x7fffffff)

## The rim of the round, before the middle table.
func near(p: Vector2):
	if c == Vector2.INF or cup.phase() == "" or absf(p.x - c.x) > 60.0 or p.y < c.y + 20.0 or p.y > c.y + 74.0:
		return null
	var what := "See who took it" if cup.winner() != "you" else "It is yours. See the board"
	if cup.winner() == "":
		what = "One seat is open: ₢%s" % cup.g.fmt(cup.stake("fee")) if not bool(cup.cur()["in"]) else "Play %s, %s" % [People.who(cup.foe()).name, cup.round_name(cup.round_now()).to_lower()]
	return {"kind": "tram", "p": c + Vector2(0, 14), "cup": true, "title": str(cup.kind().name).to_upper(), "what": what}

# ------------------------------------------------------------------ drawing

func draw(v):
	if c == Vector2.INF or not room.visible_at(c, 320.0, 220.0):
		return
	var t: float = room.t
	if absf(t - look) > 0.5:
		look = t
		refresh()
	for q in pieces:
		if q[0] == cup.kind().trophy and cup.winner() != "":
			continue                     # it has gone home with somebody
		v.put(q[0], q[1], 0.0, 1.0, NONE, q[2], q[3])
	var z: float = room.floor_z(c)
	var tan_ := float(v.view_tan)
	for q in faces:
		var n: int = 3 * 13 + 10 if q[0] == "you" else int(People.who(q[0]).face)
		var s := Vector2(q[3], q[3] * tan_) * CELL
		var p := c + Vector2(q[1] * CELL, -83.4)
		v.put_picture(Card.ART, Rect2(p - Vector2(s.x * 0.5, (z + (q[2] - q[3] * 0.5) * CELL) * tan_ + s.y), s), Rect2((n % 13) * Card.W + 17, (n / 13) * (Card.H + Card.SIDE) + 30, 42, 42), c.y - 87.0)
	for s in seats:
		Folk.draw(v, s.who, s.p, s.face + 0.05 * sin(t * 0.9 + s.p.x), float(s.z) + 5.0, s.p.y + 0.6, 0.0, false, "", "sit")
	for l in lights:
		if v.lights.size() < 11:
			v.add_light(l[0], l[1], l[2], l[3], l[4])
	if not real and watch.over != -2 and watch.m != null:
		if watch.over >= 0:
			cup.watched(watch.who[0], watch.who[1], watch.who[watch.over])
		if watch.ended():
			_match()
	watch.draw(v, c + Vector2(0, 24), room.floor_z(c) + HIGH)
