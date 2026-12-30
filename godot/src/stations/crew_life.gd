extends RefCounted
## Your crew (onfoot/crew.gd) living in a room: aboard your ship (hangar.gd,
## docked or in flight) and at your home base (home_base.gd).
##
##   mates = CrewLife.new(g, room, ship_only)      # after the room is built
##   mates.step(dt)   mates.draw(v)   mates.near(p)
##
## On a quiet day most of them sit round a table with something hot, one
## talking while the others sip, or two of them play cards (crew_game.gd). By
## turns they get up for a chore (crew_chores.gd), a fresh cup or a look in at
## their post. When there is trouble (an alarm,
## a fire, a hole in the hull) everybody drops it and runs to their station in
## armour, and comes back to the table when it is over.
##
## Somebody who wants a word with you (crew_bonds.gd wanting()) isn't at the
## table: they stand by the galley or a bunk with a small sign over them until
## you come. Those who have settled in have a locker with their own thing on it
## near the bunks (_set_lockers()).
##
## Where: spots() of a ship drawn by hand (ship_layout.gd), else worked out
## from the furniture: chairs, sofas and tables, the galley or drinks machine,
## the posts by the bridge, guns and engines. A ship with no table has them
## stand round together with their cups.

const Look := preload("res://src/onfoot/crew_look.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Crew := preload("res://src/onfoot/crew.gd")
const CrowdTalk := preload("res://src/stations/crowd_talk.gd")
const Style := preload("res://src/ui/ui_style.gd")
const Chores := preload("res://src/stations/crew_chores.gd")
const Game := preload("res://src/stations/crew_game.gd")

const T := 24.0
const C := 12.0                  # a step of the way finding
const R := 5.0
const WALK := 34.0
const RUN := 92.0
const MOST_CELLS := 5000
const POST := {"pilot": "helm", "navigator": "helm", "gunner": "gun", "engineer": "engine", "medic": "med", "cook": "brew", "trader": "hold"}
## Seats by piece: [offset from its middle, facing (null: toward the table)].
const SEATS := {
	"vx_at_chair_e": [[Vector2(1, 0), 0.0]], "vx_at_chair_w": [[Vector2(-1, 0), PI]], "vx_at_chair_n": [[Vector2(0, -1), -PI * 0.5]],
	"vx_at_sofa_n": [[Vector2(-20, -1), -PI * 0.5], [Vector2(0, -1), -PI * 0.5], [Vector2(20, -1), -PI * 0.5]],
	"vx_at_sofa_w": [[Vector2(-1, -18), PI], [Vector2(-1, 18), PI]],
}
## Round a ship's mess table (art/voxel/pipeline/ship_cabin.py table()).
const STOOLS := [[Vector2(-18, 11), -PI * 0.5], [Vector2(0, 11), -PI * 0.5], [Vector2(18, 11), -PI * 0.5], [Vector2(-11, -10), PI * 0.5], [Vector2(10, -10), PI * 0.5]]
const LOCKER := 0.85             # a locker beside people (vx_mate_*)
const LOCKER_FAR := 9            # cells from a bunk it may stand
const HELLO := ["Captain.", "Morning, captain. Or evening. Who knows.", "There's a cup going spare.", "Welcome back, captain."]
const SHOUT := ["Stations!", "Here we go again!", "Everybody up!"]
const WORD := ["Captain. Got a minute?", "There you are. Can we talk?", "Captain, a word?"]
const CALM := ["All clear. Kettle's still warm.", "Well, that was something."]

var g
var room
var ship_only := false
var places: Array = []           # {kind, p, face, by, z}
var folk: Array = []             # who is here: {c, p, face, walk, moving, path, place, till, cup, k}
var table := Vector2.INF        # the one set in here (_set_table())
var table_of = null
var lockers: Array = []          # {id, n, p, rect}
var lockers_of = null
var sign: Control
var sig := ""
var free := {}                   # cell -> can be stood on
var solid_n := -1
var alarm := false
var t := 0.0
var look_t := 0.0
var routed := false              # one way worked out a frame
var chat
var chores: Chores
var game: Game
var rng := RandomNumberGenerator.new()

## Over whoever wants a word.
class Sign extends PanelContainer:
	var life
	var words: Label

	func _init(l):
		life = l
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override("panel", Style.glass(Color(0.02, 0.10, 0.14, 0.8), Color(0.01, 0.05, 0.08, 0.9), life.g.bonds.COL, Color(0, 0, 0, 0), 0, 6.0, 2))
		words = life.g.ui.lbl("", 9, Color("#ffe3a6"))
		add_child(words)
		visible = false

	func _process(_dt: float):
		var b: Dictionary = life.caller()
		var r = life.room
		visible = not b.is_empty() and not life.alarm and r.modal == null and r.visible_at(b.p, 60.0) and life.chat.cur.is_empty()
		if visible:
			words.text = "%s wants a word" % str(b.c.name)
			reset_size()
			position = r.to_screen(b.p, r.floor_z(b.p) + 40.0) - Vector2(size.x * 0.5, size.y)

class Chat extends CrowdTalk:
	const NEAR_IN := 130.0
	var friends = null           # pet_crew.gd: your cat and dog come up too

	func step(dt: float, me: Vector2, people: Array, quiet := false):
		if quiet:
			_end()
			wait = maxf(wait, 1.5)
			return
		if not cur.is_empty():
			cur.t = float(cur.t) + dt
			if float(cur.t) >= float(cur.len) or (cur.who.p as Vector2).distance_to(me) > NEAR_IN * 1.6:
				_next()
			queue_redraw()
			return
		wait -= dt
		if wait > 0.0:
			return
		wait = 1.0
		var sat: Array = people.filter(func(n): return n.place != null and str(n.place.kind) in ["seat", "side"] and (n.p as Vector2).distance_to(me) < NEAR_IN)
		if sat.size() < 2:
			return
		var a: Dictionary = sat[g.crew.rng.randi() % sat.size()]
		var by: Array = sat.filter(func(n): return not is_same(n, a) and (n.p as Vector2).distance_to(a.p) < 90.0)
		if by.is_empty():
			return
		if g.crew.rng.randf() < 0.4:
			_say(a, g.crew.line(a.c), "any")
			return
		var l: Array = Crew.TABLE[g.crew.rng.randi() % Crew.TABLE.size()]
		if friends != null and g.crew.rng.randf() < 0.3:
			var of: Array = friends.table(g.crew.rng)
			l = of if not of.is_empty() else l
		_say(a, str(l[0]), "any", str(l[1]), by[g.crew.rng.randi() % by.size()])

	func say(n: Dictionary, line: String):
		_end()
		_say(n, line, "any")

func _init(game, r, on_ship := true):
	g = game
	room = r
	ship_only = on_ship
	rng.seed = hash("crew life")
	chat = Chat.new(g, 0, func(p): return room.to_screen(p, room.floor_z(p) + 34.0))
	chat.wait = 3.0
	room.add_child(chat)
	chores = Chores.new(self)
	self.game = Game.new(self)
	sign = Sign.new(self)
	room.add_child(sign)

# --------------------------------------------------------------- the places

func _add(kind: String, p: Vector2, face: float, by = null, seat := false):
	var b := nearest_free(by if by != null else p)
	if b == Vector2.INF:
		return
	places.append({"kind": kind, "p": p if seat or by != null else b, "face": face, "by": b, "seat": seat})

func lay_out():
	places = []
	free = {}
	solid_n = room.solids.size()
	var ship = room.ship
	var props: Array = []
	if ship_only:
		if ship == null:
			return
		var own: Array = ship.spots() if ship.has_method("spots") else []
		if not own.is_empty():
			for s in own:
				var n := places.size()
				_add(str(s.kind), s.p, float(s.face), s.by, str(s.kind) == "seat")
				if s.has("over") and places.size() > n:
					places[-1]["over"] = s.over
			return
		props = ship.props
		var b0: int = maxi(0, ship.hb)
		var nose := -PI * 0.5
		_add("helm", ship.tile(ship.hx + 1.6, b0 + 1.6), nose)
		_add("helm", ship.tile(ship.hx - 1.6, b0 + 1.6), nose)
		for i in range(4):
			_add("gun", g.damage.spot_pos(ship, "weapons") + Vector2((-1.0 if i % 2 == 0 else 1.0) * 22.0, 14.0 * float(i / 2)), PI if i % 2 == 0 else 0.0)
		_add("engine", g.damage.spot_pos(ship, "engines") + Vector2(0, 12), nose)
		_add("engine", g.damage.spot_pos(ship, "engines") + Vector2(16, 12), nose)
		_add("engine", g.damage.spot_pos(ship, "shields") + Vector2(0, 12), nose)
		_add("hold", ship.cargo_p + Vector2(18, 16), nose)
		_add("hold", ship.cargo_p + Vector2(0, 16), nose)
		for e in ship.storage:
			match str(e.kind):
				"fridge", "galley":
					_add("brew", e.use, nose)
				"meds", "med_bed":
					_add("med", e.use, nose)
				"bunk":
					_add("bunk", e.use, nose)
	else:
		props = room.props
		for s in room.stations:
			match str(s.kind):
				"galley", "kitchen", "cook":
					_add("brew", s.p, -PI * 0.5)
				"med", "medbay", "med_bed":
					_add("med", s.p, -PI * 0.5)
				"bench", "workshop":
					_add("engine", s.p, -PI * 0.5)
				"planner", "holo":
					_add("helm", s.p, -PI * 0.5)
				"cargo":
					_add("hold", s.p, -PI * 0.5)
	for e in props:
		var m := str(e[0])
		var at: Vector2 = e[1]
		if SEATS.has(m):
			for q in SEATS[m]:
				_add("seat", at + (q[0] as Vector2), float(q[1]), at + (q[0] as Vector2) + Vector2.from_angle(float(q[1])) * 20.0, true)
		elif m.begins_with("vx_sc_") and m.contains("_table"):
			_stools(at)
		elif m == "vx_at_dining":
			for sd in [-1.0, 1.0]:
				_add("seat", at + Vector2(sd * 15.0, 1.0), 0.0 if sd < 0.0 else PI, at + Vector2(sd * 34.0, 4.0), true)
		elif m == "vx_bh_drinks":
			_add("brew", at + Vector2(0, 18), -PI * 0.5)
	if places.filter(func(q): return q.seat).size() < 3 and not (ship_only and _set_table()):
		_ring()

## A ship whose plan has no mess: a table with its stools goes in where the
## crew deck has room for it, off the aisle and near the galley.
func _set_table() -> bool:
	var ship = room.ship
	if table != Vector2.INF and is_same(table_of, ship):
		_stools(table)
		return true
	table = Vector2.INF
	var from: Vector2 = ship.tile(ship.cc, ship.deck * 0.4)
	for q in places:
		if str(q.kind) in ["brew", "bunk"]:
			from = q.by
			break
	var best := Vector2.INF
	var bd := INF
	for r in range(ship.deck):
		var sp: Array = ship.row_span(r)
		if sp.is_empty() or str(ship.rows[r][2]) in ["bridge", "bay", "engine"]:
			continue
		for c in range(int(sp[0]) * 2 + 2, int(sp[1]) * 2 + 1):
			for half in [0.0, 0.5]:
				var p: Vector2 = ship.tile(c * 0.5, r + half)
				if absf(p.x - ship.tile(ship.cc, 0).x) < 40.0 or p.distance_to(from) >= bd or p.distance_to(room.player.p) < 40.0:
					continue
				var ok := true
				for y in range(-2, 3):
					for x in range(-3, 4):
						ok = ok and open(cell(p + Vector2(x * 10.0, y * 11.0)))
				if ok:
					best = p
					bd = p.distance_to(from)
	if best == Vector2.INF:
		return false
	table = best
	table_of = ship
	ship.solids.append(Rect2(best - Vector2(23, 13), Vector2(46, 26)))
	free = {}
	_stools(best)
	return true

func _stools(at: Vector2):
	for q in STOOLS:
		_add("seat", at + (q[0] as Vector2), float(q[1]), at + (q[0] as Vector2) * Vector2(1.0, 2.2), true)
	for sd in [-1.0, 1.0]:
		_add("side", at + Vector2(sd * 38.0, 2.0), 0.0 if sd < 0.0 else PI)

## No table to sit at: a circle on the free floor to stand round with a cup.
func _ring():
	var hub := Vector2.INF
	var best := 0
	var mid: Vector2 = room.ship.tile(room.ship.cc, room.ship.deck * 0.5) if ship_only else room.player.p
	var brew: Array = places.filter(func(q): return str(q.kind) in ["brew", "bunk"])
	if not brew.is_empty():
		mid = brew[0].by
	for i in range(80):
		var c: Vector2 = mid + Vector2.from_angle(i * 2.4) * (4.0 + 1.6 * i)
		var n := 0
		for a in range(6):
			n += 1 if open(cell(c + Vector2.from_angle(TAU * a / 6.0 + 0.3) * Vector2(24, 19))) else 0
		if n > best + (0 if i < 20 else 1):
			best = n
			hub = c
		if best == 6:
			break
	if hub == Vector2.INF:
		return
	for a in range(6):
		var p: Vector2 = hub + Vector2.from_angle(TAU * a / 6.0 + 0.3) * Vector2(24, 19)
		if open(cell(p)):
			places.append({"kind": "seat", "p": p, "face": (hub - p).angle(), "by": p, "seat": false})

## A locker by the bunks for everybody who has settled in, against a wall and
## where people can still walk round it. They stay put while the room stands.
func _set_lockers():
	var into: Array = room.ship.solids if ship_only else room.solids
	if not is_same(lockers_of, room.ship if ship_only else room):
		lockers = []
		lockers_of = room.ship if ship_only else room
	lockers = lockers.filter(func(l): return into.has(l.rect))      # the base was rebuilt under it
	var from: Array = []
	for kinds in [["bunk"], ["brew", "med"], ["seat", "side"]]:
		for q in places:
			if str(q.kind) in kinds and from.size() < 6:
				from.append(q.by)
		if not from.is_empty():
			break
	for c in here():
		if g.bonds.level(c) < 1 or lockers.any(func(l): return int(l.id) == int(c.id)) or not room.vox.has_sprite(g.bonds.thing(c)):
			continue
		var p := _locker_spot(from)
		if p == Vector2.INF:
			return
		var r := Rect2(p - Vector2(10, 5), Vector2(20, 10))
		lockers.append({"id": int(c.id), "n": g.bonds.thing(c), "p": p, "rect": r})
		into.append(r)
		free = {}
	solid_n = room.solids.size()

func _locker_spot(from: Array) -> Vector2:
	var best := Vector2.INF
	var bd := INF
	for f in from:
		var o := cell(f)
		var by: int = lockers.filter(func(l): return (l.p as Vector2).distance_to(f) < 60.0).size()      # one a bunk, where there's room
		for y in range(-LOCKER_FAR, LOCKER_FAR + 1):
			for x in range(-LOCKER_FAR, LOCKER_FAR + 1):
				var a := o + Vector2i(x, y)
				if not open(a) or not open(a + Vector2i(1, 0)):
					continue
				var p := mid_of(a) + Vector2(C * 0.5, 0.0)
				var n := [open(a + Vector2i(0, -1)), open(a + Vector2i(1, -1))]
				var wall: bool = not n[0] and not n[1]
				var d: float = p.distance_to(f) + (0.0 if wall else 70.0) + 45.0 * by
				if d >= bd or n[0] != n[1] or not _round(a, wall) or _in_use(p):
					continue
				bd = d
				best = p
	if best != Vector2.INF:                # up against what is behind it
		for i in range(12):
			if [-9.0, 0.0, 9.0].any(func(x): return room.blocked(best + Vector2(x, -7.0), 1.0)):
				break
			best.y -= 1.0
	return best

## Can you walk round a locker on this cell and the next? In front always, and
## by the side unless there is nothing there to get to.
func _round(a: Vector2i, wall: bool) -> bool:
	for x in range(-1, 3):
		if not open(a + Vector2i(x, 1)):
			return false
	for x in [-1, 2]:
		if not open(a + Vector2i(x, 0)) or (not wall and not open(a + Vector2i(x, -1))):
			return false
	return true

func _in_use(p: Vector2) -> bool:
	if p.distance_to(room.player.p) < 30.0:
		return true
	for l in lockers:                      # what stands on one would hide the next
		if absf(l.p.x - p.x) < 28.0 and absf(l.p.y - p.y) < 40.0:
			return true
	for q in places:
		if p.distance_to(q.by) < 24.0 or p.distance_to(q.p) < 24.0:
			return true
	if ship_only:
		if absf(p.x - room.ship.tile(room.ship.cc + 0.5, 0).x) < 26.0:
			return true                    # the way through the ship
		return room.ship.storage.any(func(e): return p.distance_to(e.use) < 24.0)
	return room.stations.any(func(s): return p.distance_to(s.p) < 34.0)

# -------------------------------------------------------------- finding a way

static func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / C), floori(p.y / C))

static func mid_of(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * C

func open(c: Vector2i) -> bool:
	if not free.has(c):
		var p := mid_of(c)
		var ok: bool = not room.blocked(p, R)
		if ok and ship_only:      # they stay aboard
			ok = room.ship.on_deck(p) and room.ship.floor_z(p) >= room.ship.DECK_Z - 0.1
		free[c] = ok
	return free[c]

func nearest_free(p: Vector2) -> Vector2:
	var c := cell(p)
	if open(c):
		return mid_of(c)
	var best := Vector2.INF
	for r in range(1, 5):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) == r and open(c + Vector2i(x, y)):
					var q := mid_of(c + Vector2i(x, y))
					if best == Vector2.INF or q.distance_to(p) < best.distance_to(p):
						best = q
		if best != Vector2.INF:
			return best
	return best

## The way round the furniture, [] when there is none.
func way(from: Vector2, to: Vector2) -> Array:
	var a := cell(nearest_free(from))
	var b := cell(to)
	if a == b:
		return [to]
	var heap := [[0.0, a]]
	var cost := {a: 0.0}
	var back := {}
	while not heap.is_empty() and cost.size() < MOST_CELLS:
		var top: Vector2i = _pop(heap)
		if top == b:
			var out: Array = [to]
			while back.has(top) and back[top] != a:
				top = back[top]
				out.push_front(mid_of(top))
			return out
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var n: Vector2i = top + d
			if not open(n) or (d.x != 0 and d.y != 0 and not (open(top + Vector2i(d.x, 0)) and open(top + Vector2i(0, d.y)))):
				continue
			var k: float = float(cost[top]) + (1.41 if d.x != 0 and d.y != 0 else 1.0)
			if k < float(cost.get(n, INF)):
				cost[n] = k
				back[n] = top
				_push(heap, [k + Vector2(n - b).length(), n])
	return []

func _push(h: Array, e: Array):
	h.append(e)
	var i := h.size() - 1
	while i > 0 and float(h[(i - 1) / 2][0]) > float(h[i][0]):
		var up: Array = h[(i - 1) / 2]
		h[(i - 1) / 2] = h[i]
		h[i] = up
		i = (i - 1) / 2

func _pop(h: Array) -> Vector2i:
	var out: Vector2i = h[0][1]
	var last: Array = h.pop_back()
	if h.is_empty():
		return out
	h[0] = last
	var i := 0
	while true:
		var m := i
		for j in [i * 2 + 1, i * 2 + 2]:
			if j < h.size() and float(h[j][0]) < float(h[m][0]):
				m = j
		if m == i:
			break
		var x: Array = h[m]
		h[m] = h[i]
		h[i] = x
		i = m
	return out

# -------------------------------------------------------------------- living

## Who should be in this room.
func here() -> Array:
	return g.crew.aboard() if ship_only else g.crew.list().filter(func(c): return (c.pod as Dictionary).is_empty())

func refresh():
	var who := here()
	var s := ",".join(who.map(func(c): return str(int(c.id)))) + ("|%s" % str(room.ship.hull) if room.ship != null else "")
	if solid_n != room.solids.size() or (s != sig and not who.is_empty()):
		lay_out()
		_set_lockers()
		folk = []
	if s == sig and not folk.is_empty():
		return
	sig = s
	var had: Array = folk
	folk = []
	for c in who:
		var old: Array = had.filter(func(b): return int(b.c.id) == int(c.id))
		if not old.is_empty():
			old[0].c = c
			folk.append(old[0])
			continue
		var b := {"c": c, "p": Vector2.ZERO, "face": 0.0, "walk": 0.0, "moving": false, "path": [], "place": null, "till": 0.0, "cup": true, "sit": false, "k": rng.randf() * 10.0, "next": null, "hi": false, "chore": {}}
		folk.append(b)
		var at = _choose(b, "seat")
		if at == null:
			at = _choose(b, "")
		if at == null:
			folk.pop_back()
			continue
		_arrive(b, at)
		b.p = _stand(b, at)
		b.till = t + rng.randf_range(20.0, 90.0)

func _taken(pl: Dictionary, me: Dictionary) -> bool:
	return folk.any(func(b): return not is_same(b, me) and (is_same(b.place, pl) or is_same(b.next, pl)))

## A free place of a kind ("" any). Seats fill up round the same table first.
func _choose(me: Dictionary, kind: String):
	if kind == "seat" and Look.is_bot(me.c):      # beside the table, not at it
		var by_it = _choose(me, "side")
		if by_it != null:
			return by_it
	var l: Array = places.filter(func(q): return (kind == "" or str(q.kind) == kind or (kind == "post" and not str(q.kind) in ["seat", "side", "bunk"])) and not _taken(q, me))
	if l.is_empty():
		return null
	if kind in ["seat", "side"]:
		var best = null
		var bk := -INF
		for q in l:
			var k := 0.0
			for o in places:
				if str(o.kind) in ["seat", "side"] and not is_same(o, q) and (o.p as Vector2).distance_to(q.p) < 70.0:
					k += 1.0 + (4.0 if _taken(o, me) else 0.0)
			k += rng.randf() * 0.8
			if k > bk:
				bk = k
				best = q
		return best
	return l[rng.randi() % l.size()]

func _go(b: Dictionary, place):
	if place == null:
		b.till = t + 5.0
		return
	b.next = place

func _arrive(b: Dictionary, place: Dictionary):
	b.place = place
	b.next = null
	b.path = []
	b.moving = false
	if not b.chore.is_empty():
		b.till = t + chores.stay(b)
	b.face = float(place.face)
	b.sit = bool(place.seat) and not Look.is_bot(b.c)
	if str(place.kind) == "brew":
		b.cup = true

## Is that where somebody sits, or squeezes past to?
func _seat_near(p: Vector2) -> bool:
	return places.any(func(q): return str(q.kind) in ["seat", "side"] and ((q.p as Vector2).distance_to(p) < 22.0 or (q.by as Vector2).distance_to(p) < 14.0))

## Robots don't sit: they stand by the chair.
func _stand(b: Dictionary, place: Dictionary) -> Vector2:
	return place.by if Look.is_bot(b.c) and bool(place.seat) else place.p

## What to do next on a quiet day.
func _idle(b: Dictionary):
	if not b.chore.is_empty() and chores.next(b):
		return
	var kind := str(b.place.kind) if b.place != null else ""
	if not kind in ["seat", "side"]:
		_go(b, _choose(b, "seat"))
		b.till = t + rng.randf_range(60.0, 150.0)
		return
	var up := folk.filter(func(x): return x.place == null or not str(x.place.kind) in ["seat", "side"]).size()
	if up > folk.size() / 2 - (1 if folk.size() > 3 else 0) and folk.size() > 2:
		b.till = t + 15.0
		return
	var r := rng.randf()
	if r < 0.65 and chores.give(b):
		return
	var want := "brew" if r < 0.85 else str(POST.get(str(b.c.job), "helm"))
	var pl = _choose(b, want)
	_go(b, pl if pl != null else _choose(b, "seat"))
	b.till = t + rng.randf_range(8.0, 22.0)

func trouble() -> bool:
	if not ship_only or room.get("aboard") != true:
		return false
	return bool(g.aboard.alarm) or g.aboard.threat() or not g.damage.fires().is_empty()

func step(dt: float):
	t += dt
	look_t -= dt
	if look_t <= 0.0:
		look_t = 0.5
		var own = room.get("pets")
		chores.friends = own.friends if own != null and own.get("friends") != null else null
		chat.friends = chores.friends
		refresh()
		_wait_for_you()
	if folk.is_empty():
		chat.step(dt, room.player.p, [], true)
		return
	var bad := trouble()
	if bad != alarm:
		alarm = bad
		for b in folk:
			b.chore = {}
			if bad:
				b.cup = false
				var pl = _choose(b, str(POST.get(str(b.c.job), "helm")))
				_go(b, pl if pl != null else _choose(b, "post"))
			else:
				b.cup = true
				_go(b, _choose(b, "seat"))
				b.till = t + rng.randf_range(60.0, 150.0)
		chat.say(folk[rng.randi() % folk.size()], str((SHOUT if bad else CALM)[rng.randi() % (SHOUT if bad else CALM).size()]))
	routed = false
	for b in folk:
		_step(b, dt)
	game.step(dt)
	var pp: Vector2 = room.player.p
	if not alarm and chat.cur.is_empty():
		for b in folk:
			if not bool(b.hi) and (b.p as Vector2).distance_to(pp) < 60.0:
				var word: bool = g.bonds.wants(b.c)
				for x in folk:
					x.hi = x.hi or not word
				b.hi = true
				var hi: Array = WORD if word else (HELLO if b.chore.is_empty() or not Chores.SAY.has(b.chore.kind) else Chores.SAY[b.chore.kind])
				chat.say(b, hi[rng.randi() % hi.size()])
				break
	chat.step(dt, pp, folk, room.modal != null or (alarm and chat.cur.is_empty()))

func _step(b: Dictionary, dt: float):
	if b.next != null and (b.path as Array).is_empty():
		if routed:
			return
		routed = true
		b.path = way(b.place.by if b.place != null else b.p, b.next.by)
		if (b.path as Array).is_empty():
			b.next = null                 # no way there: stay put
			if not chores.next(b):
				b.till = t + 20.0
			return
		b.sit = false
		b.place = null
	if b.next == null:
		if t >= float(b.till) and not alarm:
			_idle(b)
		return
	b.moving = true
	var left := (RUN * (1.25 if (b.c.traits as Array).has("brave") else 1.0) if alarm else WALK) * dt
	while left > 0.0 and not (b.path as Array).is_empty():
		var to: Vector2 = b.path[0]
		var d: Vector2 = to - b.p
		if d.length() <= left:
			b.p = to
			left -= d.length()
			b.path.pop_front()
			b.walk = float(b.walk) + d.length()
		else:
			b.p += d.normalized() * left
			b.walk = float(b.walk) + left
			left = 0.0
		if d.length() > 0.5:
			b.face = lerp_angle(float(b.face), d.angle(), minf(1.0, dt * 10.0))
	if (b.path as Array).is_empty():
		var pl: Dictionary = b.next
		b.p = _stand(b, pl)
		_arrive(b, pl)

## Who in here wants a word with you, {} for nobody.
func caller() -> Dictionary:
	for b in folk:
		if g.bonds.wants(b.c):
			return b
	return {}

## They go and stand off by themselves, and wait there.
func _wait_for_you():
	var b := caller()
	if b.is_empty() or alarm or b.next != null or b.place == null:
		return
	if str(b.place.kind) in ["seat", "side", "chore"]:
		b.chore = {}
		for k in ["brew", "bunk", "post"]:
			var pl = _choose(b, k)
			if pl != null:
				_go(b, pl)
				break
	b.till = t + 30.0

# --------------------------------------------------------------- you and them

func near(p: Vector2):
	if alarm:
		return null
	var play = game.near(p)
	var best = null
	var bd := 30.0
	for b in folk:
		var d: float = (b.p as Vector2).distance_to(p)
		if d < bd and not bool(b.moving):
			bd = d
			best = b
	if play != null and (best == null or game.plays(best)):
		return play
	return null if best == null else {"kind": "mate", "c": best.c, "b": best, "p": best.p, "label": ("Hear what %s has to say" if g.bonds.wants(best.c) else "Talk to %s") % str(best.c.name)}

func draw(v):
	if table != Vector2.INF and is_same(table_of, room.ship):
		v.put(room.ship.mk("table", "hab"), table, 0.0, 1.0, Color(0, 0, 0, 1), room.floor_z(table), table.y)
	for l in lockers:
		if room.visible_at(l.p, 40.0):
			v.put(str(l.n), l.p, 0.0, LOCKER, Color(0, 0, 0, 1), room.floor_z(l.p), (l.p as Vector2).y + 4.0)
	game.draw(v)
	for b in folk:
		if not room.visible_at(b.p, 40.0):
			continue
		var c: Dictionary = b.c
		var arms := ""
		var turn := 0.0
		var kneel := false
		var busy := false
		if not b.chore.is_empty():
			var how := chores.pose(b, t + float(b.k))
			arms = str(how.get("arms", ""))
			kneel = bool(how.get("kneel", false))
			busy = bool(how.get("work", false))
			chores.fx(v, b, t + float(b.k), room.floor_z(b.p))
		var close: bool = (room.player.p as Vector2).distance_to(b.p) < 46.0
		if not bool(b.moving):
			var says: bool = not chat.cur.is_empty() and is_same(chat.cur.who, b)
			var tt: float = t + float(b.k)
			if game.plays(b):
				arms = game.arms(b, t)
			elif arms != "" or busy:
				pass
			elif says:
				arms = "talk%d" % (int(tt * 2.5) % 2)
			elif bool(b.cup) and str(b.place.kind) != "brew":
				arms = "drink1" if fmod(tt, 7.0) < 1.2 else "drink0"
			if close:
				turn = Folk.toward(b.p, float(b.face), room.player.p)
			elif not says and not chat.cur.is_empty() and (chat.cur.who.p as Vector2).distance_to(b.p) < 90.0:
				turn = Folk.toward(b.p, float(b.face), chat.cur.who.p)
		var fz: float = room.floor_z(b.p)
		Look.draw(v, c, b.p, float(b.face), fz, float(b.place.get("over", b.p.y)) + 1.5 if bool(b.sit) and b.place != null else (b.p as Vector2).y + 0.1, {"walk": b.walk, "moving": b.moving, "sit": b.sit, "kneel": kneel, "arms": arms, "turn": turn,
			"gear": alarm, "helmet": false, "work": busy or alarm and not bool(b.moving), "t": t + float(b.k)})
