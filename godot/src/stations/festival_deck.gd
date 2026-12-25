extends RefCounted
## A festival on a station's deck: what goes up for it, where, and the light it
## is held in. Built with the deck (station_deck.gd furnish) and gone when the
## festival is over. Models: art/voxel/pipeline/festivals.py.
##
## Its ground is the great piece (the Bell Tree, the Great Bloom) on one of the
## deck's own squares (station_plans.gd), with stalls and people round it.
## Every street gets its strings and gates, and the stations' planters and
## columns are dressed for the days it lasts.

const Oruun := preload("res://src/stations/oruun.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const Voxel := preload("res://src/art/voxel.gd")
const Play := preload("res://src/stations/festival_play.gd")
const V := 1.5
const NONE := Color(0, 0, 0, 1)
const GUESTS := [22, 28, 34, 40]      # by how big it has grown (festivals.gd LEVELS)
const FLOATS := [30, 46, 62, 80]
const FOLK := 0.3                # share of the crowd that are the people whose festival it is
const GROUND := Vector2(292, 186)      # world units its round needs

## amb, lamp, hall, pool: the light it is held in; dim: how far the station's
## own light goes down (0 not at all).
const KINDS := {
	"song": {"folk": "oruun", "name": "Song Night", "amb": "#30275c", "lamp": "#8f78e6", "hall": "#6f60a8", "pool": "#6a48e02c", "bg": "#07050f", "lamp_k": 0.6,
		"string": "vx_fest_or_string", "arch": "vx_fest_or_arch", "stall": "vx_fest_or_stall", "base": "vx_fest_or_dais", "glow": Color(1.0, 0.76, 0.42)},
	"bloom": {"folk": "thessil", "name": "The Bloom", "amb": "#8a6272", "lamp": "#ffc8cc", "hall": "#d8b4a8", "pool": "#ff9ab832", "bg": "#0a0708", "lamp_k": 1.1,
		"string": "vx_fest_th_string", "arch": "vx_fest_th_arch", "stall": "vx_fest_th_stall", "base": "vx_fest_th_bowl", "glow": Color(1.0, 0.66, 0.78)}}

var room
var kind := ""
var row: Dictionary = {}
var c := Vector2.INF             # the middle of its ground
var kept := Rect2()              # held free for it while the deck is dressed
var square := -1                 # which of the plan's squares that is
var pieces: Array = []           # [strips, p, lift, order]
var singers: Array = []          # {p, who, face, t}
var places: Array = []           # where people stand and look on
var lights: Array = []           # [p, height, radius, colour, strength]
var stalls: Array = []           # where they stand
var opened := 0                  # how far you opened the Great Bloom yourself this visit
var gold := false                # the Great Bloom is, once you brought the last shoot home
var play                         # what you can do here (festival_play.gd)

func _init(r, k: String):
	room = r
	kind = k
	row = KINDS[k]
	play = Play.new(self)
	gold = room.g.get("festivals") != null and room.g.festivals.gold()

## How big it is, 0 to 3: as you helped it grow, all the way in a picture.
func level() -> int:
	var f = room.g.get("festivals")
	return f.level() if f != null and f.phase() == "on" and f.at(room.g.db.system_of(int(room.opts.get("wi", 0)))) == kind else int(room.opts.get("festival_level", 3))

## The light it is held in, before the deck is lit. dim: 0 the station's own
## light, 1 all the festival's.
static func light(rs: Dictionary, k: String, dim := 1.0) -> Dictionary:
	var out := rs.duplicate()
	for w in ["amb", "lamp", "hall", "pool", "bg"]:
		out[w] = "#" + Color(str(rs[w])).lerp(Color(str(KINDS[k][w])), dim).to_html()
	out.crowd = (rs.crowd as Dictionary).duplicate()
	out.crowd[KINDS[k].folk] = maxf(FOLK, float(rs.crowd.get(KINDS[k].folk, 0.0)))
	out.lamp_k = lerpf(float(rs.lamp_k), float(KINDS[k].lamp_k), dim)
	return out

## The square it is held on: the roomiest, and of those the nearest the tower.
static func pick(plan: Dictionary) -> int:
	var tower := Vector2(plan.tower[0], plan.tower[1])
	var best := -1
	var cost := INF
	for i in range(plan.squares.size()):
		var s: Array = plan.squares[i]
		if s[2] < 12 or s[3] < 8:
			continue
		var d := (Vector2(s[0], s[1]) + Vector2(s[2], s[3]) * 0.5).distance_to(tower)
		if d < cost:
			cost = d
			best = i
	return best

# ----------------------------------------------------------------- building

## Before the deck's own furniture finds its places.
func claim(i: int):
	square = i
	if i < 0:
		return
	var s: Array = room.plan.squares[i]
	c = room.at(0, s[0] + s[2] * 0.5, s[1] + s[3] * 0.5)
	for k in [[1.0, 0.4], [0.86, 0.72], [0.6, 0.94]]:
		var half := Vector2(k[0], k[1]) * GROUND * 0.47
		room.solids.append(Rect2(c - half, half * 2.0))
	kept = Rect2(c - GROUND * 0.5 - Vector2(110, 90), GROUND + Vector2(220, 220))
	room.doorways.append(kept)

## Once the deck is dressed.
func build():
	if c != Vector2.INF:
		room.doorways.erase(kept)
		_ground()
	_streets()
	_stalls()
	play.build()

func _strips(nm: String, n: int, p: Vector2, lift: float, order: float, fade := false):
	var s = room.vox.sprite(nm + "_0")
	if s == null:
		return
	var w: float = (float(s.w) - 2.0 * float(s.pad) - 2.0) * 0.5 * V
	for i in range(n):
		var q := p + Vector2((i - (n - 1) * 0.5) * w, 0)
		if fade:
			room.bigs.append(["%s_%d" % [nm, i], q, 0.0, lift, order, p.x - n * w * 0.5, p.x + n * w * 0.5, 90.0])
		else:
			pieces.append(["%s_%d" % [nm, i], q, lift, order])

func _ground():
	var z: float = room.floor_z(c)
	_strips(str(row.base), 3, c, z, c.y - 110.0)
	for i in range(36):               # people stand round it and look on
		var a := (i + 0.5) * TAU / 36.0
		var p := c + Vector2(cos(a) * (GROUND.x * 0.5 + 16.0 + 14.0 * (i % 2)), sin(a) * (GROUND.y * 0.5 + 14.0 + 12.0 * (i % 2)))
		if p.y > c.y + 60.0 and absf(p.x - c.x) < 160.0:
			p.y += 62.0                # clear of where you sing, or where the pollen falls
		if not room.blocked(p, 6.0):
			room.add_spot("watch", p, (c - p).angle(), 0)
			places.append(p)
	for i in range(8):
		var a := i * TAU / 8.0
		lights.append([c + Vector2(cos(a) * 120.0, sin(a) * 70.0), 46.0, 120.0, row.glow, 0.5])
	room.lamp(c + Vector2(0, GROUND.y * 0.5 + 20))
	room.lamp(c + Vector2(-GROUND.x * 0.5, 30))
	room.lamp(c + Vector2(GROUND.x * 0.5, 30))
	if kind == "song":
		_strips("vx_fest_or_tree", 4, c + Vector2(0, -8), z + 6.0 * V, c.y - 8.0)
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for i in range(7):
			var a := PI * 0.5 + (i - 3) * 0.42
			var p := c + Vector2(cos(a) * 96.0, sin(a) * 52.0)
			singers.append({"p": p, "who": Oruun.make("singer", r), "face": PI * 0.5 + (i - 3) * -0.16, "t": i * 0.37})
		room.glow(c, 190.0, Color(1.0, 0.72, 0.36, 0.22))
	else:
		room.glow(c, 190.0, Color(1.0, 0.6, 0.75, 0.16))

## Strings over the streets, gates at their mouths, the station's own columns
## and planters dressed.
func _streets():
	var n := 0
	var posts: Array = []
	for pr in room.props[0]:
		var nm := str(pr[0])
		if nm.begins_with("vx_int_dp_festoon"):
			pr[0] = row.string
			pr[3] = 0
			pr[4] = 42.0
		elif nm.begins_with("vx_int_dp_column"):
			n += 1
			if kind == "bloom":
				pieces.append(["vx_fest_th_vine", pr[1], pr[4], float(pr[5]) + 0.2])
			elif n % 2 == 0:
				pieces.append(["vx_or_banner", pr[1] + Vector2(0, 11), pr[4] - 2.0, float(pr[5]) + 0.4])
	for pr in room.props[0]:
		if str(pr[0]) == str(room.decor_model.get("planter", "")) and kind == "bloom":
			pr[0] = "vx_fest_th_bed" + ["", "_v2", "_v3"][Vary.cell_hash(int(pr[1].x), int(pr[1].y), 5) % 3]
			pr[3] = 0
			while pr.size() < 7:
				pr.append(0.62)
	var tower: Vector2 = room.tower
	for pts in room.plan.trams:
		var a := Vector2(pts[0][0], pts[0][1])
		var b := Vector2(pts[1][0], pts[1][1])
		var d := (b - a).normalized()
		if absf(d.y) < 0.86:           # a gate stands across a street that runs up or down the screen
			continue
		var q: Vector2 = tower + d * 19.6
		var p: Vector2 = room.at(0, q.x, q.y)
		_strips(str(row.arch), 3, p, 0.0, p.y + 2.0, true)
		for s in [-1.0, 1.0]:
			room.solids.append(Rect2(p + Vector2(s * 80.0 - 10.0, -8.0), Vector2(20, 16)))
			room.lamp(p + Vector2(s * 78.0, 16))
	# across the tower hall, where everyone passes: strings from post to post
	for q in [Vector2(-7.6, 13.6), Vector2(0, 15.0), Vector2(7.6, 13.6), Vector2(-11.6, 8.6), Vector2(11.6, 8.6)]:
		var p: Vector2 = room.at(0, tower.x + q.x, tower.y + q.y)
		pieces.append([row.string, p, 47.0, p.y + 1.0])
		for s in [-1.0, 1.0]:
			var e := p + Vector2(s * 84.0, 0)
			if posts.any(func(o): return o.distance_to(e) < 40.0) or room.blocked(e, 8.0):
				continue
			posts.append(e)
			room.add_prop("vx_or_lantern" if kind == "song" else "vx_int_dp_column", e, room.HALL_SLOT if kind == "bloom" else 0, 0.0, Vector2(16, 12))
			if kind == "bloom":
				pieces.append(["vx_fest_th_vine", e, room.floor_z(e), e.y + 0.2])
			lights.append([e + Vector2(0, 14), 44.0, 110.0, row.glow, 0.55])
			room.glow(e + Vector2(0, 8), 74.0, Color(row.glow, 0.2))
	if kind == "bloom":
		var gr = room.FLOORS[0].grid
		for y in range(1, gr.h - 1):
			for x in range(1, gr.w - 1):
				var h := Vary.cell_hash(x, y, 61)
				if gr.at(x, y) == gr.FLOOR and h % 100 < (13 if room.ch(x, y) in ["=", "O"] else 4):
					room.add_static("vx_fest_th_litter" + ["", "_v2", "_v3"][h % 3], room.at(0, x + 0.5, y + 0.5) + Vector2(h % 11 - 5, h % 7 - 3), 0, h % 4 * PI * 0.5, gr.za[y * gr.w + x], -7600.0 + y * room.T)

## The market: round its ground, and in the tower hall.
func _stalls():
	var at: Array = []
	if c != Vector2.INF:
		for s in [[-1.0, -0.9], [1.0, -0.9], [-1.0, 0.75], [1.0, 0.75], [-0.42, -1.5], [0.42, -1.5]]:
			at.append(c + Vector2(s[0], s[1]) * (GROUND * 0.5 + Vector2(70, 46)))
	for a in [0.4, 0.6, 1.02, 1.2, 1.8, 1.98]:
		var q: Vector2 = room.tower + Vector2.from_angle(a * PI) * 11.2
		at.append(room.at(0, q.x, q.y))
	for p0: Vector2 in at:
		var put := false
		for o in [Vector2.ZERO, Vector2(24, 0), Vector2(-24, 0), Vector2(0, 24), Vector2(0, -24), Vector2(36, 24), Vector2(-36, 24)]:
			var p: Vector2 = p0 + o
			if put or room.on_track(p) or room.place_at(p) in ["", "M", "dock"] or [Vector2(-50, -12), Vector2(50, -12), Vector2(-50, 14), Vector2(50, 14), Vector2(0, 40), Vector2.ZERO].any(func(k): return room.blocked(p + k, 6.0)):
				continue
			put = true
			stalls.append(p)
			room.add_prop(str(row.stall), p, 0, 0.0, Vector2(92, 34))
			room.lamp(p + Vector2(0, 26))
			for s in [-20.0, 4.0, 26.0]:
				room.add_spot("watch", p + Vector2(s, 32), -PI * 0.5, 0)
				places.append(p + Vector2(s, 32))
			room.glow(p + Vector2(0, 26), 96.0, Color(row.glow, 0.26))
			lights.append([p + Vector2(0, 34), 26.0, 84.0, row.glow, 0.4])

## Those who came for it: a share of the crowd, already round its ground.
func gather(crowd):
	if c == Vector2.INF:
		return
	var n := 0
	while places.size() % 7 == 0 and not places.is_empty():
		places.pop_back()               # so that steps of seven reach every place
	for p in crowd.npcs:
		if n < int(GUESTS[level()]) and not p.has("day"):
			if n < places.size():
				crowd.settle_in(p, places[(n * 7) % places.size()])
			n += 1

# ------------------------------------------------------------------ drawing

func draw(v):
	var t: float = room.t
	for q in pieces:
		if room.visible_at(q[1], 150.0, 80.0):
			v.put(q[0], q[1], 0.0, 1.0, NONE, q[2], q[3])
	if c != Vector2.INF and room.visible_at(c, 260.0, 120.0):
		var z: float = room.floor_z(c)
		if kind == "bloom":
			var k := clampi(maxi(level(), opened), 0, 3)
			var nm := "vx_fest_th_%s%d_" % ["gold" if gold else "bloom", k]
			var s = v.sprite(nm + "0")
			var w: float = (float(s.w) - 2.0 * float(s.pad) - 2.0) * 0.5 * V
			for i in range(3):
				v.put(nm + str(i), c + Vector2((i - 1) * w, 0), 0.0, 1.0, NONE, z + 9.0, c.y)
			v.add_light(c + Vector2(0, 20), z + 110.0, 210.0, Color(1.0, 0.62, 0.72), 0.9)
		else:
			v.add_light(c + Vector2(0, 30), z + 120.0, 220.0, Color(1.0, 0.78, 0.45), 0.9 + 0.08 * sin(t * 1.7))
		for s in singers:
			var u := sin(t * 1.6 + s.t)
			Oruun.put(v, s.who, "idle", s.p + Vector2(u * 0.8, 0), s.face + 0.06 * u, z + 6.0 * V, s.p.y, 0.0, "talk%d" % (int(t * 1.3 + s.t) % 2), 0.12 * u)
	for l in lights:
		if room.visible_at(l[0], 60.0) and v.lights.size() < 11:
			v.add_light(l[0], l[1], l[2], l[3], l[4])
	_air(v, t)
	play.draw(v)

## Lanterns rising from the ground of Song Night; petals coming down in The Bloom.
func _air(v, t: float):
	var vr: Rect2 = room.view_rect
	if kind == "song":
		var hall: Vector2 = room.at(0, room.tower.x, room.tower.y + 11.0)
		for i in range(int(FLOATS[level()])):
			var h := i * 0.6180339
			var u := fposmod(t * 0.021 + h, 1.0)
			var a := i * 2.4
			var far := 60.0 + 230.0 * sqrt(fposmod(i * 0.754, 1.0))
			var p := (c if i % 2 == 0 and c != Vector2.INF else hall) + Vector2(cos(a) * far + 14.0 * sin(t * 0.3 + i), sin(a) * far * 0.62)
			var up := 30.0 + 260.0 * u
			var k := smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.9, 1.0, u))
			if k > 0.05 and room.place_at(p) != "" and vr.grow(60.0).has_point(p - Vector2(0, up)):
				v.put("vx_fest_or_float%d" % (i % 3), p, 0.2 * sin(t * 0.5 + i), 0.9 * k, NONE, up, p.y + 60.0)
				v.add_halo(p, up + 14.0, 15.0 * k, [Color(1.0, 0.8, 0.45, 0.5), Color(0.85, 0.75, 1.0, 0.4), Color(1.0, 0.5, 0.9, 0.4)][i % 3], 0.0)
		return
	var cell := Vector2(74, 62)
	for y in range(floori(vr.position.y / cell.y), ceili(vr.end.y / cell.y) + 3):
		for x in range(floori(vr.position.x / cell.x) - 1, ceili(vr.end.x / cell.x) + 1):
			var h := Vary.cell_hash(x, y, 7)
			var u := fposmod(t * 0.06 + (h % 97) / 97.0, 1.0)
			var p := (Vector2(x, y) + Vector2(h % 13, h % 17) / 17.0) * cell + Vector2(u * 46.0 + 12.0 * sin(t * 1.1 + h), 0)
			var k := smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.94, 1.0, u))
			if room.place_at(p) == "":
				continue
			v.put("vx_fest_th_petal%d" % (h % 3), p, t * (0.8 + h % 5 * 0.2) + h, 1.15 * k, NONE, 150.0 * (1.0 - u), p.y + 30.0)
