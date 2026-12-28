extends RefCounted
## The shoal that lives beside a giant of the deep (deep.gd `shoal`): it feels
## what is coming and swims where that won't land, so following it is one way
## through a move you haven't learned yet. It only reads what the beast has
## already made up its mind to do: nothing here changes a fight or can be hit,
## and it has random numbers of its own.
##
##   moon    silkfin, round the crystal: off the hole it will come out of, off its line
##   nebula  bream, over the cloud: off the light that swells, into the gaps
##   hole    silkfin, well out from the hole: off the line of its arms, out of its rocks' and its fire's way, not over it when it comes up
##   sun     cinder carp, in the shade: off its line, out of its dust and its eyes' light
##   grave   rivet biters, among the wrecks: off what it swings, out from under it, away from its mouth
##   wound   kiln gurnards, over the cracked moon: off its cracks and what falls, in under its dome when it runs over
##   chain   silkfin, inside its ring: out of its threads and what it spits, off its great bell's line
##   ram     silkfin, among the wrecks: off its line, out from under its tail, through the gaps in its song
##   squat   rivet biters, over the deck: off its claw's line, out of its ship's reach, off the lines that spark
##   ring    sprats, ahead of you down the lane: through every row, hole and gap
##
## A few times a second the shoal looks at places near you (_spots), asks of each
## how bad it will be there (risk(), 0 is safe) and makes for the best; each
## fish keeps its own place in the shoal and its own time.

const Body := preload("res://src/galaxy/deep/chain_body.gd")
const FishBody := preload("res://src/art/fish_body.gd")
const KINDS := {
	"moon": {"nm": "silkfin", "n": 9, "k": 0.8, "wide": 80.0, "speed": 520.0, "col": Color(0.95, 0.6, 1.0),
		"say": "The silkfin feel it coming: they swim where it won't strike"},
	"nebula": {"nm": "bream", "n": 8, "k": 0.85, "wide": 94.0, "speed": 540.0, "col": Color(1.0, 0.82, 0.5),
		"say": "The bream feel it coming: they swim where it won't strike"},
	"ring": {"nm": "sprat", "n": 9, "k": 1.15, "wide": 72.0, "speed": 620.0, "col": Color(0.7, 0.9, 1.0),
		"say": "The sprats know the way: follow them through"},
	"storm": {"nm": "silkfin", "n": 9, "k": 0.8, "wide": 84.0, "speed": 560.0, "col": Color(0.7, 0.92, 1.0),
		"say": "The silkfin feel the storm: they swim where it won't strike"},
	"hole": {"nm": "silkfin", "n": 8, "k": 0.8, "wide": 80.0, "speed": 560.0, "col": Color(0.6, 0.9, 1.0),
		"say": "The silkfin feel it coming: they swim where it won't strike"},
	"sun": {"nm": "carp", "n": 8, "k": 0.9, "wide": 80.0, "speed": 620.0, "col": Color(1.0, 0.66, 0.4),
		"say": "The cinder carp know the shade: they swim where it won't strike"},
	"grave": {"nm": "biter", "n": 8, "k": 0.9, "wide": 80.0, "speed": 560.0, "col": Color(0.7, 0.85, 1.0),
		"say": "The rivet biters live off its leavings: they know where it won't strike"},
	"chain": {"nm": "silkfin", "n": 9, "k": 0.7, "wide": 78.0, "speed": 560.0, "col": Color(0.85, 0.65, 1.0),
		"say": "The silkfin live among its threads: they know where it won't sting"},
	"ram": {"nm": "silkfin", "n": 9, "k": 0.9, "wide": 96.0, "speed": 620.0, "col": Color(0.55, 1.0, 0.9),
		"say": "The silkfin feel it turn: they swim where it won't come"},
	"squat": {"nm": "biter", "n": 9, "k": 0.9, "wide": 92.0, "speed": 620.0, "col": Color(1.0, 0.72, 0.5),
		"say": "The rivet biters live on its ship: they know where it won't strike"},
	"wound": {"nm": "gurnard", "n": 7, "k": 0.6, "wide": 84.0, "speed": 580.0, "col": Color(1.0, 0.72, 0.42),
		"say": "The kiln gurnards came for the warmth: they feel the ground before it blows"}}
const THINK := 0.12
const ROOM := 90.0                # they want to be this far outside what will be hit
const KEEP := 90.0                # ... and this far from your ship

var d                             # deep.gd
var kind := ""
var info := {}
var rng := RandomNumberGenerator.new()
var fish: Array = []              # {p, v, off, ph, beat, face, lag}
var at := Vector2.ZERO            # the middle of it
var goal := Vector2.ZERO
var wait := 0.0
var fear := 0.0                   # 0 cruising .. 1 fleeing
var told := false

func _init(deep, what: String):
	d = deep
	kind = what
	info = KINDS.get(kind, {})
	if info.is_empty():
		return
	rng.seed = 5150
	for i in range(int(info.n)):
		var u := i * 2.39996
		var r := float(info.wide) * sqrt((i + 0.6) / float(info.n))
		fish.append({"p": Vector2.ZERO, "v": Vector2.ZERO, "off": Vector2(cos(u) * r, sin(u) * r * 0.62), "ph": rng.randf() * TAU, "beat": rng.randf() * 9.0,
			"face": 0.0, "lag": rng.randf_range(2.6, 4.2), "z": rng.randf_range(-6.0, 16.0)})

## Only once the fight is on, and not inside the leviathan.
func here() -> bool:
	return not fish.is_empty() and d.w != null and d.w.stage in ["fight", "dying"] and not (kind == "nebula" and d.w.inside) and not (kind == "hole" and d.w.inner != null)

# ------------------------------------------------------------ what is coming

static func _line(q: Vector2, a: Vector2, b: Vector2, r: float) -> float:
	return clampf((r + ROOM - Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q)) / ROOM, 0.0, 3.0)

static func _round(q: Vector2, c: Vector2, r: float) -> float:
	return clampf((r + ROOM - q.distance_to(c)) / ROOM, 0.0, 3.0)

## How bad it will be at q: 0 is safe, and it adds up.
func risk(q: Vector2) -> float:
	var w = d.w
	var k := 0.0
	if not w.lane.is_empty():
		k += _line(q, w.lane[0], w.lane[1], 70.0)
	for m in w.marks:
		k += _round(q, m.p, float(m.r))
	match kind:
		"moon":
			k += _moon(w, q)
		"nebula":
			k += _nebula(w, q)
		"ring":
			k += _ring(w, q)
		"storm":
			k += _storm(w, q)
		"hole":
			k += _hole(w, q)
		"sun":
			k += _sun(w, q)
		"grave":
			k += _grave(w, q)
		"wound":
			k += _wound(w, q)
		"chain":
			k += _chain(w, q)
		"ram":
			k += _ram(w, q)
		"squat":
			k += _squat(w, q)
	return k

func _chain(w, q: Vector2) -> float:
	var k := 0.0
	if w.move == "clap":                            # on the line between its two ends
		k += clampf((absf((q - (w.o.c as Vector2)).dot(Vector2.from_angle(float(w.o.fold_a)).orthogonal())) - 50.0) / 90.0, 0.0, 2.0)
	if w.move == "squeeze" and w.told.has("c"):
		k += clampf((q.distance_to(w.told.c) - 110.0) / 120.0, 0.0, 2.0)
	for b in w.far:
		if w.lash_near(int(b), q) < 90.0:
			k += 1.0
	for s in w.drops:
		if float(s.t) > -0.3:
			k += _line(q, s.p, (s.p as Vector2) + (s.v as Vector2) * 0.8, 24.0) * 0.6
	for s in w.mines:
		k += _round(q, s.p, 90.0)
	if w.move == "draw":
		k += _round(q, Vector2(w.hq.x, w.hq.y), 220.0)
	k += clampf((Body.sting(8, 1.0, 1.1) + 40.0 - float(w.near(q)[2])) / 90.0, 0.0, 1.0)
	return k if w.inside_ring(q) else k + 3.0

func _wound(w, q: Vector2) -> float:
	var hub: Vector2 = w.hub()
	var far := q.distance_to(hub)
	var k := clampf((q.y - 610.0) / 40.0, 0.0, 2.0) + clampf((absf(q.x) - 880.0) / 50.0, 0.0, 2.0) + _round(q, hub, 110.0) + clampf((-20.0 - q.y) / 60.0, 0.0, 1.0)
	for s in w.splits:
		k += _line(q, s.q.pts[0], s.q.pts[-1], 44.0)
	for s in w.vents:
		k += _round(q, s.p, 60.0)
	for s in w.globs:
		k += _round(q, s.b, 50.0)
	for s in w.rings:
		if not bool(s.wet) and far > float(s.r) - 40.0 and not w._gap(s, (q - hub).angle()):
			k += 1.2
	match w.move:
		"whirl":
			if int(w.ms) < 2:
				k += clampf((700.0 - far) / 70.0, 0.0, 2.0)
		"hose":
			if w.told.has("jet"):
				k += _line(q, w.told.jet[0], w.told.jet[1], 60.0)
		"flood":
			if int(w.ms) < 2:
				k += clampf((far - 240.0) / 40.0, 0.0, 3.0)
	return k

func _ram(w, q: Vector2) -> float:
	var k := clampf((absf(q.x) - 1080.0) / 60.0, 0.0, 2.0) + clampf((absf(q.y - 30.0) - 600.0) / 60.0, 0.0, 2.0)
	var on: Array = w.near(q, q)
	k += clampf((ROOM - float(on[0])) / ROOM, 0.0, 2.0)
	if w.move in ["ram", "gore"] and int(w.ms) in [1, 2]:
		var a: Vector2 = w.v2(w.head)
		k += _line(q, a, a + w.ahead() * 1700.0, 170.0)
	elif w.move == "slap" and w.told.has("hit") and int(w.ms) in [1, 2]:
		k += _round(q, w.told.hit, 200.0)
	elif w.move == "breach" and w.told.has("at") and int(w.ms) in [1, 2, 3]:
		k += _round(q, w.told.at, 240.0)
	for s in w.rings:
		var o: Vector2 = q - (s.c as Vector2)
		if o.length() > float(s.r) - 40.0 and o.length() < float(s.r) + 260.0 and not w._gap(s, o.angle()):
			k += 1.5
	for s in w.h.stones:
		k += _line(q, s.p, (s.p as Vector2) + (s.v as Vector2) * 1.2, float(s.r)) if s.has("id") else 0.6 * _round(q, s.p, float(s.r) * 0.7)
	return k

func _squat(w, q: Vector2) -> float:
	var k := clampf((absf(q.x) - 1080.0) / 60.0, 0.0, 2.0) + clampf((absf(q.y - 30.0) - 600.0) / 60.0, 0.0, 2.0)
	k += clampf((ROOM - float(w.near(q, q)[0])) / ROOM, 0.0, 2.0)
	if w.move == "snap" and int(w.ms) in [0, 1, 2]:
		k += _line(q, w.at, w.at + w.face() * 900.0, 80.0)
	elif w.move == "swing" and int(w.ms) in [1, 2]:
		k += clampf((w.SWING + 30.0 - q.distance_to(w.at)) / ROOM, 0.0, 2.0)
	elif w.move == "den" and int(w.ms) in [2, 3, 5]:
		k += _line(q, w.at, w.at + (w.told.get("aim", Vector2(0, 1)) as Vector2) * 950.0, 110.0)
	elif w.move == "clutch" and int(w.ms) in [0, 1, 2]:
		k += _line(q, w.at, w.at + w.face() * 900.0, 130.0)
	for l in w.h.live:
		var e: Array = w.h.ends(int(l.axis), int(l.n))
		k += _line(q, e[0], e[1], 45.0)
	for s in w.shells:
		k += 0.6 * _line(q, s.p, (s.p as Vector2) + (s.v as Vector2) * 0.9, 20.0)
	for s in w.h.stones:
		k += _line(q, s.p, (s.p as Vector2) + (s.v as Vector2) * 1.2, float(s.r)) if s.has("id") else 0.6 * _round(q, s.p, float(s.r) * 0.7)
	return k

func _grave(w, q: Vector2) -> float:
	var k := clampf((q.y - 580.0) / 60.0, 0.0, 2.0) + clampf((absf(q.x) - 860.0) / 60.0, 0.0, 2.0) + _round(q, w.middle(), 270.0)
	for s in w.h.stones:
		k += 0.6 * _round(q, s.p, float(s.r) * 0.7)
	for s in w.stings:
		k += 0.5 * _line(q, s.p, (s.p as Vector2) + (s.v as Vector2) * 0.5, 20.0)
	for s in w.thrown:
		k += _line(q, s.p, (s.p as Vector2) + (s.v as Vector2) * 1.2, float(s.r))
	match w.move:
		"swing":                                     # as far out as you are is where it comes by
			if w.told.has("r") and int(w.ms) < 2:
				k += clampf((130.0 + ROOM - absf(q.distance_to(w.v2(w.q)) - float(w.told.r))) / ROOM, 0.0, 2.0)
		"reach", "crush":
			if w.told.has("at") and int(w.ms) < 2:
				k += _round(q, w.told.at, 150.0)
		"drop":
			if w.told.has("at"):
				k += _round(q, w.told.at, 270.0)
		"gulp":
			k += clampf(1.6 - q.distance_to(w.mouth_at()) / 420.0, 0.0, 2.0)
	return k

func _sun(w, q: Vector2) -> float:
	var k: float = (1.0 - w.h.shade_at(q)) * (2.0 if w.move == "flare" else 0.5)
	k += clampf((q.y - 560.0) / 60.0, 0.0, 2.0) + clampf((absf(q.x) - 860.0) / 60.0, 0.0, 2.0) + clampf((-130.0 - q.y) / 60.0, 0.0, 2.0)
	if w.move != "flare":
		k += _round(q, w.q, 130.0)
	for c in w.clouds:
		k += _round(q, c.at, float(c.r))
	for b in w.beams:
		var from: Vector2 = w.eye_at(int(b.e))
		k += _line(q, from, from + (b.dir as Vector2) * 1400.0, 40.0)
	for s in w.scales:
		k += 0.5 * _line(q, s.p, (s.p as Vector2) + (s.v as Vector2) * 0.6, 20.0)
	if w.move == "clap" and int(w.ms) == 0:         # it is on its way: start leaving where it will stop
		k += 0.15 * _round(q, w.to, w.CLAP_R)
	if w.move == "dive" and int(w.ms) == 0 or w.move == "glare" and int(w.ms) == 2:      # it will fall at you
		k += _line(q, w.q, w.me() + (w.me() - w.q), 80.0)
	return k

func _hole(w, q: Vector2) -> float:
	var k := clampf((900.0 - q.length()) / 220.0, 0.0, 3.0) + clampf((q.length() - 1880.0) / 60.0, 0.0, 2.0)
	for s in w.h.stones:
		if str(s.id) != "food":
			k += _line(q, s.p, (s.p as Vector2) + (s.v as Vector2) * 0.9, float(s.r))
	for x in w.h.hands:
		var off := angle_difference(w.h.hand_at(x, q.length()), q.angle()) * float(x.dir) * q.length()
		k += clampf((420.0 - absf(off)) / 120.0, 0.0, 2.0)
	if w.move == "grab" and int(w.ms) == 0:         # it will strike at you: not along that line
		k += _line(q, w.mouth(), w.me(), 70.0)
	if w.move == "rise" and int(w.ms) < 4:          # it is under there, and on its way up
		k += clampf((160.0 - w.outside(q)) / 90.0, 0.0, 3.0)
	if w.move == "sweep" and int(w.ms) < 2:         # as far as its arms come, but not over its shell
		k += clampf((w.outside(q) - 40.0) / 80.0, 0.0, 2.0) * clampf((1650.0 - q.distance_to(w.q)) / 200.0, 0.0, 1.0)
	if w.move == "world" and int(w.ms) == 1:
		k += _round(q, w.held_at(), 420.0)
	return k

func _body(w, q: Vector2) -> float:
	var k := 0.0
	var n: int = w.body.line.size()
	for i in range(0, n, 3):
		var x: Vector3 = w.body.line[i]
		if absf(x.z) < 130.0:
			k = maxf(k, _round(q, Vector2(x.x, x.y), 74.0))
	return k

func _moon(w, q: Vector2) -> float:
	var k := _body(w, q)
	if w.move in ["lunge", "stuck", "bite", "inhale", "noose"] and int(w.ms) <= 2:
		k += _round(q, w.mouth(w.a), 230.0)          # it is on its way up there, and nothing shows yet
	if not w.spokes.is_empty() or not w.rings.is_empty():
		var gaps: Array = (w.rings[-1].gaps if w.spokes.is_empty() else w.spokes.map(func(s): return s[0]))
		var off: float = gaps.map(func(a): return absf(wrapf(q.angle() - float(a), -PI, PI))).min()
		k += clampf((off - 0.18) * 4.0, 0.0, 2.5)
	if w.move == "noose" and float(w.told.get("ring", 0.0)) > 0.0:
		k += _round(q, w.aim, 380.0)
	if w.move == "inhale" and int(w.ms) == 4:
		k += clampf((700.0 - q.distance_to(w.v2(w.body.tip))) / 350.0, 0.0, 2.0)
	return k + clampf((w.CORE + 60.0 - q.length()) / 40.0, 0.0, 3.0)

func _nebula(w, q: Vector2) -> float:
	var k := _body(w, q)
	if w.move in ["breach", "flop", "rake", "maw"] and int(w.ms) == 1:
		var c := Vector2(w.glow.x, w.glow.y)
		k += _round(q, c, 300.0 if w.move == "maw" else 200.0)
	if w.move == "breach" and int(w.ms) == 0:       # it has sunk, and it will come up under you
		k += _round(q, w.me(), 170.0)
	if w.move == "maw" and int(w.ms) == 2:
		k += _round(q, w.base, 420.0)
	for x in w.waves:
		var o := q - (x.o as Vector2)
		var side := o.dot((x.dir as Vector2).orthogonal())
		if o.dot(x.dir) > float(x.x) - 30.0:
			var off: float = x.gaps.map(func(s): return absf(side - float(s))).min()
			k += clampf((off - 24.0) / 40.0, 0.0, 2.0)
	for s in w.spokes:
		var dir := Vector2.from_angle(float(s[0]))
		k += _line(q, w.base, (w.base as Vector2) + dir * 1250.0, 60.0)
	return k

## Down the lane it is the row, the hole or the gap ahead that counts.
func _ring(w, q: Vector2) -> float:
	var k := 0.0
	var near := INF
	var row := {}
	for x in w.walls:
		if float(x.x) > q.x - 50.0 and float(x.x) < near:
			near = float(x.x)
			row = x
	if not row.is_empty():
		k += clampf((absf(q.y - float(row.gap)) - 20.0) / 50.0, 0.0, 3.0)
	for j in w.jets:
		var L: Array = w.jet(j)
		k += _line(q, L[0], L[1], 34.0)
	if w.beam.size() == 3:
		k += _line(q, w.beam[0], (w.beam[0] as Vector2) + Vector2.from_angle(float(w.beam[1])) * 2100.0, 44.0)
	if w.h.in_hill(q.x + 160.0):
		k += clampf((absf(q.y - w.h.hole(q.x + 60.0)) - 16.0) / 40.0, 0.0, 3.0)
	elif w.move == "burrow" and w.h.hill < 2600.0:
		k += clampf((absf(q.y - w.h.hole(w.h.hill + 90.0)) - 16.0) / 60.0, 0.0, 2.0)
	if w.move == "gap" and w.told.has("y") and int(w.ms) == 0:
		k += clampf((absf(q.y - float(w.told.y)) - 14.0) / 50.0, 0.0, 3.0)
	for s in w.h.stones:
		if (s.p as Vector2).x > q.x - 60.0 and str(s.id) != "wall":
			k += _line(q, s.p, (s.p as Vector2) - Vector2(620, 0), float(s.r))
	var o: Vector2 = q - w.q
	if w.move in ["pull", "burrow"] and o.x < 0.0:  # follow it: its wake is the way
		k += clampf((absf(q.y - w.been(q.x).y) - 60.0) / 90.0, 0.0, 1.0)
	elif o.x < 160.0:                               # beside its own body, or in the way of its head
		k += clampf((150.0 - absf(q.y - w.been(q.x).y)) / 60.0, 0.0, 2.0)
	if w.move == "slam" and int(w.ms) < 2:          # it is about to come across to there
		k += clampf(-signf(w.q.y) * q.y / 200.0, 0.0, 1.0)
	return k

## It is under you all the time, so its body is nothing to fear: its veil, its
## ribbons, its thunder and the place it comes up are.
func _storm(w, q: Vector2) -> float:
	var k := 0.0
	if w.move == "curtain" and int(w.ms) >= 1:
		for s in w._lit():
			var e: Array = w.hem(s)
			k += _line(q, e[0], (e[0] as Vector2) + (w.way as Vector2) * 900.0, 40.0) + _line(q, ((e[0] as Vector2) + e[1]) * 0.5, ((e[0] as Vector2) + e[1]) * 0.5 + (w.way as Vector2) * 900.0, 120.0)
	for l in w.lanes.slice(1):
		k += _line(q, l[0], l[1], 50.0)
	for x in w.rings:
		k += clampf(1.0 - absf(q.distance_to(x.o) - float(x.r) - 60.0) / 110.0, 0.0, 1.0)
	if w.move == "rise" and int(w.ms) in [1, 2]:
		k += _round(q, Vector2(w.glow.x, w.glow.y) if int(w.ms) == 1 else w.at, 210.0)
	for s in w.spokes:
		k += _line(q, w.at, (w.at as Vector2) + Vector2.from_angle(float(s[0])) * 1250.0, 60.0)
	return k

## Somewhere to be, near you: never on top of you, never in the rock.
func _spots() -> Array:
	var m: Vector2 = d.w.me()
	var out: Array = [goal]
	if kind == "ring":
		var x := clampf(m.x + 210.0, -560.0, 640.0)
		for i in range(21):
			out.append(Vector2(x, -300.0 + 30.0 * i))
		return out
	for r in [150.0, 260.0, 380.0, 540.0] if kind in ["sun", "squat"] else [150.0, 260.0, 380.0]:      # (the moth's wings come down on a lot of room, and so does the Squatter's ship)
		for i in range(14):
			out.append(m + Vector2.from_angle(i * TAU / 14.0 + r) * r)
	return out

func _choose():
	var best := INF
	var m: Vector2 = d.w.me()
	var was := goal
	var worst := risk(at)
	for q in _spots():
		if q != was and float(d.h.rock(q)) > -70.0:
			continue
		var far: float = q.distance_to(m)
		var c := risk(q) * 900.0 + at.distance_to(q) * 0.5 + far * 0.35 + maxf(0.0, far - 460.0) * 3.0 + maxf(0.0, KEEP + 30.0 - far) * 6.0
		if kind == "sun":                            # not straight through what is coming, to be safe behind it
			c += (risk(at.lerp(q, 0.35)) + risk(at.lerp(q, 0.7))) * 350.0
		c -= 60.0 if q == was else 0.0               # it doesn't dither
		if kind == "ring" and q == was:
			c += absf(q.x - m.x - 210.0) * 0.9
		if c < best:
			best = c
			goal = q
	fear = 1.0 if worst > 0.25 else fear

# --------------------------------------------------------------- each step

func step(dt: float):
	if not here():
		return
	if at == Vector2.ZERO:                          # in from the side, all together
		goal = d.w.me() + Vector2(240, 60)
		at = goal
		for f in fish:
			f.p = at + (f.off as Vector2) * 2.0
	if not told and d.w.stage == "fight" and d.w.move != "arrive" and d.hint_t <= 0.0:
		told = true
		d.hint(str(info.say), "shoal")
	wait -= dt
	if wait <= 0.0 and d.w.stage == "fight":
		wait = THINK
		_choose()
	fear = maxf(0.0, fear - dt * 1.3)
	at = at.move_toward(goal, float(info.speed) * (0.55 + 0.45 * fear) * dt)
	var m: Vector2 = d.w.me()
	for f in fish:
		var ph := float(f.ph)
		var to: Vector2 = at + (f.off as Vector2) * (1.0 + 0.35 * fear) + Vector2(sin(d.clock * 0.9 + ph), cos(d.clock * 0.7 + ph * 2.0)) * 14.0
		var off: Vector2 = (f.p as Vector2) - m
		if off.length() < KEEP:                     # out of your ship's way
			to += off.normalized() * (KEEP - off.length()) * 2.2 if off.length() > 1.0 else Vector2(0, KEEP)
		var was: Vector2 = f.p
		f.p = was.lerp(to, 1.0 - exp(-dt * float(f.lag)))
		var v: Vector2 = ((f.p as Vector2) - was) / maxf(dt, 0.001)
		f.v = (f.v as Vector2).lerp(v, minf(1.0, dt * 8.0))
		var pull: Vector2 = (f.v as Vector2) + (Vector2(330, 0) if kind == "ring" else Vector2.from_angle(sin(d.clock * 0.23 + ph * 0.2) * 1.4) * 26.0)
		f.face = rotate_toward(float(f.face), pull.angle(), dt * 7.0)
		f.beat = float(f.beat) + dt * (5.0 + (7.0 if kind == "ring" else 0.0) + 8.0 * fear)

func draw(v):
	if not here():
		return
	var tail: Vector2 = d.h.at
	for f in fish:
		var q: Vector2 = (f.p as Vector2) + tail
		FishBody.put(v, str(info.nm), q, float(f.face), {"beat": f.beat, "sway": 1.0 + 0.8 * fear, "scale": info.k, "lift": f.z, "order": q.y})
	# a little light of their own, or the dark swallows them
	v.add_light(at + tail, 40.0, 170.0, info.col, 0.55 + 0.35 * fear)
