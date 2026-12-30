extends RefCounted
## Now and then two of your crew at the table get the cards out (crew_life.gd):
## a real match of Broadside with its little ships over the table (watch.gd),
## while the rest look on. Sit in for either of them whenever you like. How
## well somebody plays goes by their skill, and a card sharp plays better still.

const Look := preload("res://src/onfoot/crew_look.gd")
const Watch := preload("res://src/broadside/watch.gd")
const People := preload("res://src/broadside/people.gd")

const FIRST := [25.0, 60.0]      # s until the first game
const REST := [150.0, 320.0]     # and from one to the next
const LONGEST := 480.0
const COMING := 40.0             # to get to their seats
const ACROSS := 100.0            # how far apart two players may sit
const KIND := "cards"            # a place at a games table
const BOARDS := ["vx_bh_game", "vx_decor_cards"]     # tables with the felt on them (broadside/table.gd)
const MAT := "vx_mate_cards"
const TOP := 9.0                 # how high the table is
const HIGH := 44.0               # and the ships over it, behind the table so that you see who plays
const BACK := Vector2(0, -22)
const SIZE := 0.42
const REACH := 46.0
const SAY := ["Deal me in.", "Right. Who's shuffling?", "Loser washes up.", "Cards?"]

var life
var watch: Watch
var on: Array = []               # the two who play (crew_life.gd folk), [] for nobody
var live := false                # they have sat down and dealt
var board := false               # at a games table, which has its own felt
var hub := Vector2.ZERO
var wait := 0.0
var since := 0.0
var games := 0

func _init(l):
	life = l
	wait = life.rng.randf_range(FIRST[0], FIRST[1])

func _in(b: Dictionary) -> bool:
	return on.any(func(x): return is_same(x, b))

func plays(b: Dictionary) -> bool:
	return live and _in(b)

static func _sits(b: Dictionary) -> bool:
	return b.place != null and str(b.place.kind) in ["seat", KIND] and bool(b.sit) and b.next == null

## Games tables in here, each a pair of places: the one at home, those you set
## out yourself and the ones a few ships carry.
func own() -> Array:
	var out: Array = []
	var room = life.room
	var at: Array = []
	for e in (room.ship.props if life.ship_only else room.props):
		if str(e[0]) in BOARDS:
			at.append(e[1])
	for p in at:
		var two: Array = []
		for sd in [-1.0, 1.0]:
			var by: Vector2 = life.nearest_free(p + Vector2(sd * 36.0, 6.0))
			if by != Vector2.INF:
				two.append({"kind": KIND, "p": p + Vector2(sd * 17.0, 1.0), "face": 0.0 if sd < 0.0 else PI, "by": by, "seat": true})
		if two.size() == 2:
			out.append(two)
	return out

static func _looks(a: Dictionary, b: Dictionary) -> bool:
	var d: Vector2 = b.p - a.p
	return Vector2.from_angle(float(a.face)).dot(d) > 0.6 * d.length()

## Every two seats on either side of one table.
func pairs() -> Array:
	var l: Array = life.places.filter(func(q): return str(q.kind) == "seat" and q.seat)
	var out: Array = []
	for i in range(l.size()):
		for j in range(i):
			if (l[i].p as Vector2).distance_to(l[j].p) < ACROSS and _looks(l[i], l[j]) and _looks(l[j], l[i]):
				out.append([l[i], l[j]] if l[i].p.x <= l[j].p.x else [l[j], l[i]])
	return out

func _may(b: Dictionary) -> bool:
	return b.next == null and b.place != null and not Look.is_bot(b.c) and not Look.shell(b.c) and not b.c.has("model") and not life.g.bonds.wants(b.c)

## Who takes those two seats: whoever is in them, else the nearest who is free
## (a card sharp comes from further off). [] if it can't be done.
func _takers(two: Array) -> Array:
	var out: Array = []
	for q in two:
		var there: Array = life.folk.filter(func(b): return is_same(b.place, q) or is_same(b.next, q))
		if not there.is_empty():
			if _may(there[0]):
				out.append(there[0])
			elif there[0].next != null or life.g.bonds.wants(there[0].c):
				return []
	for i in range(2):
		if out.size() > i and is_same(out[i].place, two[i]):
			continue
		var best = null
		var bd := INF
		for b in life.folk:
			if not _may(b) or not b.chore.is_empty() or out.any(func(x): return is_same(x, b)):
				continue
			var d: float = (b.p as Vector2).distance_to(two[i].p) - (200.0 if (b.c.traits as Array).has("cards") else 0.0)
			if d < bd:
				bd = d
				best = b
		if best == null:
			return []
		out.insert(i, best)
	return out

## Two of them agree to a game and go and sit down for it.
func start() -> bool:
	for l in [own(), pairs()]:
		var best: Array = []
		var who: Array = []
		var bn := -1.0
		for two in l:
			var w := _takers(two)
			if w.is_empty():
				continue
			var n: float = life.rng.randf()
			for i in range(2):
				n += 3.0 if is_same(w[i].place, two[i]) else 0.0
			if n > bn:
				bn = n
				best = two
				who = w
		if best.is_empty():
			continue
		on = who
		live = false
		board = str(best[0].kind) == KIND
		since = life.t
		hub = ((best[0].p as Vector2) + best[1].p) * 0.5
		for b in life.folk:              # a robot makes room
			if best.any(func(q): return is_same(b.place, q)) and not _in(b):
				for k in ["side", "brew", "post"]:
					var to = life._choose(b, k)
					if to != null and b.next == null:
						life._go(b, to)
		for i in range(2):
			if not is_same(who[i].place, best[i]):
				life._go(who[i], best[i])
		life.chat.say(who[life.rng.randi() % 2], SAY[life.rng.randi() % SAY.size()])
		return true
	return false

func _deal():
	live = true
	since = life.t
	games += 1
	if watch == null:
		watch = Watch.new(life.room, true)
	watch.start(People.mate(on[0].c), People.mate(on[1].c), hash([on[0].c.id, on[1].c.id, games, int(life.g.S.get("play_time", 0.0))]) & 0x7fffffff)

func stop():
	on = []
	live = false
	wait = life.rng.randf_range(REST[0], REST[1])

func step(dt: float):
	if on.is_empty():
		wait -= dt
		if wait <= 0.0 and not life.alarm and life.room.modal == null and not start():
			wait = 8.0
		return
	if life.alarm or on.any(func(b): return not life.folk.any(func(x): return is_same(x, b)) or life.g.bonds.wants(b.c)):
		stop()
		return
	if not live:
		if on.all(_sits) and on.all(func(b): return (b.p as Vector2).distance_to(hub) < ACROSS * 0.6):
			_deal()
		elif life.t - since > COMING or on.any(func(b): return b.next == null and (b.p as Vector2).distance_to(hub) > ACROSS * 0.6):
			stop()                   # no way there
		return
	if watch.ended() or life.t - since > LONGEST or not on.all(_sits):
		stop()
		return
	for b in life.folk:              # nobody gets up from a good game
		if _sits(b) and (b.p as Vector2).distance_to(hub) < ACROSS:
			b.till = maxf(float(b.till), life.t + 4.0 + 3.0 * float(b.k))

## The arms of somebody who plays: a hand of cards, and one laid down now and then.
func arms(b: Dictionary, t: float) -> String:
	return "cards1" if fmod(t + float(b.k), 5.5) < 0.9 else "cards0"

func near(p: Vector2):
	if not live or p.distance_to(hub) > REACH:
		return null
	var ids: Array = on.map(func(b): return People.mate(b.c))
	return {"kind": "cards", "who": ids, "p": hub, "label": "Sit in: play %s or %s" % ids.map(func(k): return People.short(k))}

func draw(v):
	if not live or not life.room.visible_at(hub, 80.0):
		return
	var z: float = life.room.floor_z(hub)
	if not board:
		v.put(MAT, hub, 0.0, 1.0, Color(0, 0, 0, 1), z + TOP, hub.y + 7.0)
	watch.draw(v, hub + BACK, z + HIGH, SIZE)
