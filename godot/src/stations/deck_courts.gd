extends RefCounted
## The round court each great station's landmark stands in (deck_wonders.gd): at
## a key spot of its deck, on an avenue where it leaves the tower hall or in the
## fork of two, with a walk right round it and paths to all that is near.
## Angus, December 2026: "build paths around them as if they were landmarks",
## "place them at fundamental locations".
##
## apply() is the plan of a station as it is built: its own layout
## (station_layouts.gd) with its court cut out of the free ground: housing in the way is
## shortened or taken down, shops, landmarks seen from space and trams stay.

const Wonders := preload("res://src/stations/deck_wonders.gd")
const Players := preload("res://src/broadside/people.gd")
const Layouts := preload("res://src/stations/station_layouts.gd")
const Watch := preload("res://src/broadside/watch.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const R := 9.0                  # tiles from the middle to the court's edge
const TILE := 24.0
const LANE := 2.1               # half the width of a path
const WALK := 3.0               # of the walk round the landmark and of a path's stone
const FAR := 27.0               # a path no longer than this
const KNEE := 62.0 / 5.5        # tiles from a dock to where its street turns (station_plans.py)
## System key: the plan the place was picked on and the middle of its court.
const COURTS := {
	"kepler": ["colony", Vector2(79, 87)],
	"haven": ["colony", Vector2(26, 113)],
	"eidolon": ["colony", Vector2(73, 65)],
	"farwatch": ["colony", Vector2(22, 57)],
	"abandoned_works": ["colony", Vector2(93, 76)],
	"crossroads": ["colony_b", Vector2(85, 108)],
	"pale_reach": ["colony_b", Vector2(27, 101)],
	"narrows": ["colony_b", Vector2(74, 115)],
	"ember": ["concord", Vector2(57, 109)],
	"glacier": ["concord", Vector2(60, 87)],
	"highbank": ["concord", Vector2(65, 71)],
	"aurora": ["concord", Vector2(136, 74)],
	"ironwake": ["clans", Vector2(113, 57)],
	"clan_hold": ["clans", Vector2(119, 84)],
	"anvil": ["clans", Vector2(104, 76)],
	"cinder": ["clans", Vector2(181, 93)],
	"foundry": ["clans", Vector2(84, 76)],
	"vharr_hive": ["swarm", Vector2(114, 61)],
	"keth": ["swarm", Vector2(126, 55)],
	"silith": ["swarm", Vector2(100, 99)],
	"broodfall": ["swarm", Vector2(143, 56)],
	"vharr_gate": ["swarm", Vector2(139, 126)],
	"free_port": ["free_port", Vector2(85, 93)],
}

static var _made := {}

## The middle of a station's court. One that changed hands and moved into
## another shape takes the place of a station that has that shape.
static func spot(shape: String, key: String) -> Vector2:
	if not COURTS.has(key):
		return Vector2.INF
	if COURTS[key][0] == shape:
		return COURTS[key][1]
	var there: Array = COURTS.values().filter(func(c): return c[0] == shape)
	return there[COURTS.keys().find(key) % there.size()][1] if not there.is_empty() else Vector2.INF

## The station's plan with its court and paths: "court": its middle, "paths":
## [[from, to], ...] in tiles. "@" is the raised round the landmark stands on.
static func apply(shape: String, key: String) -> Dictionary:
	var id := shape + ":" + key
	if _made.has(id):
		return _made[id]
	var pl: Dictionary = Layouts.plan(shape, key)
	var c := spot(shape, key)
	if c == Vector2.INF:
		return pl
	var out: Dictionary = pl.duplicate(true)
	var rows: Array = out.rows
	var tower := Vector2(pl.tower[0], pl.tower[1])
	var paths: Array = _paths(pl, c, tower)
	var cut := {}
	for y in range(rows.size()):
		for x in range((rows[y] as String).length()):
			var q := Vector2(x + 0.5, y + 0.5)
			var k: String = rows[y][x]
			if q.distance_to(c) > R + FAR or not (k in ["=", "B", "x", "q", "a", "b", "c", "d", "e"]) or _in_shop(pl, q, 0.0):
				continue
			if q.distance_to(c) < R or paths.any(func(l): return Geometry2D.get_closest_point_to_segment(q, l[0], l[1]).distance_to(q) < LANE):
				cut[Vector2i(x, y)] = true
	# the houses in the way: what is left of each beside the court, if that is still a house
	var ground := {}
	var blocks: Array = []
	for b in pl.blocks:
		var r := Rect2i(b[0], b[1], b[2], b[3])
		var left := _shorter(r, cut)
		if left.size.x > 0:
			blocks.append([left.position.x, left.position.y, left.size.x, left.size.y, b[4]])
		if left != r:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					if not left.has_point(Vector2i(x, y)):
						ground[Vector2i(x, y)] = true
	out.blocks = blocks
	out.squares = pl.squares.filter(func(s): return not cut.keys().any(func(t): return Rect2i(s[0], s[1], s[2], s[3]).has_point(t)))
	var near := _district(pl, c)
	for t: Vector2i in ground:
		rows[t.y] = _put(rows[t.y], t.x, near)
	for t: Vector2i in cut:
		if rows[t.y][t.x] != "-":
			rows[t.y] = _put(rows[t.y], t.x, "=")
	_tidy(rows, c)
	out["court"] = c
	out["paths"] = paths
	_made[id] = out
	return out

static func _put(row: String, x: int, k: String) -> String:
	return row.substr(0, x) + k + row.substr(x + 1)

## Corners of raised floor too small to stand on, left between the paths.
static func _tidy(rows: Array, c: Vector2):
	var seen := {}
	for y0 in range(maxi(1, int(c.y - R) - 8), mini(rows.size() - 1, int(c.y + R) + 9)):
		for x0 in range(maxi(1, int(c.x - R) - 8), mini((rows[y0] as String).length() - 1, int(c.x + R) + 9)):
			var bit: Array = [Vector2i(x0, y0)]
			var i := 0
			while i < bit.size() and bit.size() < 200:
				var t: Vector2i = bit[i]
				i += 1
				if seen.has(t) or not ((rows[t.y] as String)[t.x] in ["a", "b", "c", "d", "e", "q"]):
					bit.remove_at(i - 1)
					i -= 1
					continue
				seen[t] = true
				for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					bit.append(t + d)
			if bit.size() < 14:
				for t: Vector2i in bit:
					rows[t.y] = _put(rows[t.y], t.x, "=")

## The biggest part of house r clear of the cut tiles, off one of its ends.
static func _shorter(r: Rect2i, cut: Dictionary) -> Rect2i:
	var lo := r.end.x
	var hi := r.position.x - 1
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if cut.has(Vector2i(x, y)):
				lo = mini(lo, x)
				hi = maxi(hi, x)
	if hi < lo:
		return r
	var west := Rect2i(r.position, Vector2i(lo - r.position.x - 1, r.size.y))
	var east := Rect2i(hi + 2, r.position.y, r.end.x - hi - 2, r.size.y)
	var best := west if west.size.x >= east.size.x else east
	return best if best.size.x >= 4 else Rect2i()

static func _in_shop(pl: Dictionary, q: Vector2, more: float) -> bool:
	return pl.shops.values().any(func(s): return Rect2(s[0], s[1], 8, 5).grow(more).has_point(q))

## The district most of the open ground round c belongs to.
static func _district(pl: Dictionary, c: Vector2) -> String:
	var n := {}
	for y in range(maxi(0, int(c.y) - 16), mini(pl.rows.size(), int(c.y) + 17)):
		for x in range(maxi(0, int(c.x) - 16), mini((pl.rows[y] as String).length(), int(c.x) + 17)):
			var k: String = pl.rows[y][x]
			if k in ["a", "b", "c", "d", "e"]:
				n[k] = int(n.get(k, 0)) + 1
	var best := "a"
	for k in n:
		if n[k] > int(n.get(best, 0)):
			best = k
	return best

## Paths from the court to the tower hall, the streets and the nearest shop
## fronts: straight, over free ground, no two in nearly the same direction.
static func _paths(pl: Dictionary, c: Vector2, tower: Vector2) -> Array:
	var to: Array = [tower + (c - tower).normalized() * 19.0]
	for d in pl.docks:
		var dock := Vector2(d[0], d[1])
		var knee := dock - Vector2.from_angle(deg_to_rad(float(d[2]))) * KNEE
		to.append(Geometry2D.get_closest_point_to_segment(c, tower, knee))
	var fronts: Array = pl.shops.values().map(func(s): return Vector2(s[0] + 4.0, s[1] + (6.5 if s[2] == "n" else -1.5)))
	fronts.sort_custom(func(a, b): return a.distance_to(c) < b.distance_to(c))
	to.append_array(fronts)
	var out: Array = []
	for q: Vector2 in to:
		var way := q - c
		if way.length() < R or way.length() > FAR or out.size() >= 5:
			continue
		if out.any(func(l): return absf(way.angle_to(l[1] - c)) < 0.7):
			continue
		if _free(pl, c, q):
			out.append([c, q])
	return out

static func _free(pl: Dictionary, a: Vector2, b: Vector2) -> bool:
	var side := (b - a).normalized().orthogonal() * LANE
	for i in range(int(a.distance_to(b) * 2.0) + 1):
		for s in [-1.0, 0.0, 1.0]:
			var q: Vector2 = a.move_toward(b, i * 0.5) + side * s
			if q.y < 1.0 or q.y >= pl.rows.size() - 1 or q.x < 1.0 or q.x >= (pl.rows[int(q.y)] as String).length() - 1:
				return false
			if pl.rows[int(q.y)][int(q.x)] in [" ", "#", "M", "+"] or _in_shop(pl, q, 0.4):
				return false
	return true

# ------------------------------------------------- criminal bases and warships

## Their decks are drawn by hand and the piece stands where the main ways
## cross; here it only gets its walk, and a path each way there is room for.
static func walk(room_, gr, place: String):
	var q: Vector2 = Wonders.rows(room_, place)[0][1]
	var foot: Rect2 = Wonders.foot(room_, place)
	var mid := q + foot.get_center() / TILE
	var half := foot.size * 0.5 / TILE + Vector2(0.6, 0.6)
	var i0: int = int(q.y) * gr.w + int(q.x)
	var z: float = gr.za[i0]
	var open := func(x: int, y: int) -> bool:
		return gr.at(x, y) == gr.FLOOR and absf(gr.za[y * gr.w + x] - z) < 0.5
	var on := {}
	for y in range(int(mid.y - half.y) - 4, int(mid.y + half.y) + 5):
		for x in range(int(mid.x - half.x) - 4, int(mid.x + half.x) + 5):
			if ((Vector2(x + 0.5, y + 0.5) - mid) / (half + Vector2(2, 2))).length() < 1.0:
				on[Vector2i(x, y)] = true
	for d: Vector2i in gr.DIRS:
		var strip: Array = []
		var far := int(absf(half.x * d.x + half.y * d.y)) + 1
		for u in range(far, far + 12):
			var three: Array = [-1, 0, 1].map(func(s): return Vector2i(mid) + d * u + Vector2i(d.y, d.x) * s)
			if not three.all(func(t): return open.call(t.x, t.y)):
				break
			strip.append_array(three)
		if strip.size() >= 12:           # shorter is no path, only a tooth
			for t in strip:
				on[t] = true
	# the kerb's stone, or plain plating where the floor is that stone already
	var same := on.keys().filter(func(t): return open.call(t.x, t.y) and gr.model(t.x, t.y) == "vx_int_dp_isle").size()
	var stone := "vx_int_floor_walk" if same * 2 > on.size() else "vx_int_dp_isle"
	if room_.kit == "hive":
		stone = "vx_int_floor_walk_clan"
	for t in on:
		if open.call(t.x, t.y):
			gr.tile[t.y * gr.w + t.x] = stone

# ------------------------------------------------------------ on the deck

var room
var c := Vector2.INF

var cards_at := Vector2.INF      # the Broadside table
var host := ""                   # who plays at it
var guest := ""                  # and who sits on your side until you do
var watch: Watch                 # their match, and the ships over it
var yours := false               # it is your own that is up, which you got up from
var games := 0                   # started here
var seats: Array = []            # {p, face, who}: host, guest

func _init(r):
	room = r
	c = r.plan.get("court", Vector2.INF)

func has(p: Vector2, more := 0.0) -> bool:
	return c != Vector2.INF and room._tiles(p).distance_to(c) < R + more

## The landmark stands on a low round of the station's kerb stone, as big as
## the piece needs (foot, world units). A walk of the same stone runs right
## round it and on along every path, over the plain floor of the streets and the hall.
func lay(gr, foot: Rect2):
	if c == Vector2.INF:
		return
	var half: Vector2 = foot.size * 0.5 / room.T + Vector2(1.0, 1.0)
	var mid: Vector2 = c + foot.get_center() / room.T
	var stone := "vx_int_floor_walk_clan" if room.kit == "hive" else "vx_int_dp_isle"
	for y in range(gr.h):
		for x in range(gr.w):
			var q := Vector2(x + 0.5, y + 0.5)
			if q.distance_to(c) > FAR or gr.at(x, y) != gr.FLOOR or gr.za[y * gr.w + x] != 0.0 or not (room.ch(x, y) in ["=", "-", "O"]):
				continue
			var kind: String = "Tower hall" if room.ch(x, y) == "O" else "street"
			var off := ((q - mid) / half).length()
			if off < 1.08:
				gr.put(x, y, room.WALK_Z, "vx_int_dp_isle", kind)
			elif ((q - mid) / (half + Vector2(WALK, WALK))).length() < 1.0 or room.plan.paths.any(func(l): return Geometry2D.get_closest_point_to_segment(q, l[0], l[1]).distance_to(q) < WALK * 0.5):
				gr.put(x, y, 0.0, stone, kind)
			elif q.distance_to(c) < R:
				gr.put(x, y, 0.0, "vx_int_floor_walk", kind)

## Seats that face the landmark, green and light, between the ways in.
func furnish():
	if c == Vector2.INF:
		return
	_card_table()
	var n := 0
	for k in range(16):
		var d := Vector2.from_angle((k + 0.5) * TAU / 16.0)
		var q: Vector2 = c + d * (R - 1.1)
		var open := false
		for u in [1.6, 3.0]:             # a way in, or the street going by
			var o: Vector2 = c + d * (R + u)
			open = open or room.ch(floori(o.x), floori(o.y)) in ["=", "-", "O", "+"]
		var p: Vector2 = room.at(0, q.x, q.y)
		if open or room.blocked(p, 20.0) or room.on_track(p):
			continue
		n += 1
		room._thing(["bench", "planter", "bench", "tree"][n % 4] if d.y < 0.5 else ["bench", "planter"][n % 2], p)
		if n % 2 == 0:
			room.lamp(p + Vector2(0, 14))

## A games table by the walk, and whoever plays Broadside here beside it
## (broadside/people.gd host()). You step up to it from the south.
func _card_table():
	var who := Players.host(str(room.g.db.systems[room.g.db.system_of(int(room.opts.get("wi", room.g.S.current)))].key))
	if who == "":
		return
	var order := [4, 3, 5, 2, 6, 1, 7, 0, 8, 11, 12, 10, 13, 9, 14, 15]
	for i in range(order.size() * 4):    # south first, a little nearer the middle or on the rim if need be
		var d := Vector2.from_angle((order[i % 16] + 0.5) * TAU / 16.0)
		var q: Vector2 = c + d * (R - [2.7, 3.6, 1.8, 0.9][i / 16])
		var p: Vector2 = room.at(0, q.x, q.y)
		if room.on_track(p) or [Vector2.ZERO, Vector2(-22, 0), Vector2(22, 0), Vector2(0, -20), Vector2(0, 26), Vector2(0, 40)].any(func(o): return room.blocked(p + o, 9.0)):
			continue
		cards_at = p
		host = who
		room.add_prop("vx_decor_cards", p, 0, 0.0, Vector2(44, 18))
		room.lamp(p + Vector2(0, -10))
		room.glow(p, 70.0, Color(1.0, 0.72, 0.36, 0.2))
		room.doorways.append(Rect2(p - Vector2(56, 40), Vector2(112, 130)))     # nothing else goes there
		return

## Who plays the host until you sit down: one of the others you meet at a table,
## another every couple of station days.
func _guest() -> String:
	var l: Array = Players.LIST.keys().filter(func(k): return k != host)
	return str(l[posmod(hash([host, floori(float(room.g.S.get("play_time", 0.0)) / 2880.0)]), l.size())])

## The two of them sit down.
func sit():
	if cards_at == Vector2.INF:
		return
	watch = Watch.new(room, true)
	guest = _guest()
	for q in range(2):
		var id: String = [host, guest][q]
		seats.append({"p": cards_at + Vector2([-17.0, 17.0][q], 1.0), "face": [0.0, PI][q], "who": Folk.make(str(Players.who(id).folk), 7 + absi(id.hash()) % 50)})

## The match at the table and its ships, small (station_deck.gd draw_more). One
## you got up from waits there, your chair empty.
func draw(v):
	if watch == null or not room.visible_at(cards_at, 90.0):
		return
	var s: Dictionary = room.g.broadside.st()
	var mine: bool = bool(s.on) and str(s.who) == host and not room.g.broadside.in_cup()
	if mine != yours or watch.m == null or watch.ended() and not mine:
		yours = mine
		watch.flip = mine                # you sit on the right
		var m = room.g.broadside.Rules.new()
		if mine and m.load_(s.game) and not m.fleets[0].is_empty() and not m.fleets[1].is_empty():
			watch.still(m)
		else:
			games += 1
			watch.start(host, guest, hash([host, guest, int(room.g.S.get("play_time", 0.0)), games]) & 0x7fffffff)
			watch.flip = false
	var z: float = room.floor_z(cards_at)
	for q in range(1 if yours else 2):
		Folk.draw(v, seats[q].who, seats[q].p, seats[q].face + 0.05 * sin(room.t * 0.9 + q), z + 5.0, seats[q].p.y + 0.6, 0.0, false, "", "sit")
	watch.draw(v, cards_at + Vector2(0, -6), z + 44.0, 0.5)

## The table as a thing to use, if you stand at it (station_deck.gd near).
func table_near(p: Vector2):
	if cards_at == Vector2.INF or p.distance_to(cards_at + Vector2(0, 14)) > 34.0:
		return null
	return {"kind": "tram", "p": cards_at, "cards": true, "title": "BROADSIDE", "what": "Play cards against %s" % Players.who(host).name}
