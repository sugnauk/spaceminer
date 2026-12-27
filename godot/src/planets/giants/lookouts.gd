extends RefCounted
## The small animals that live around a giant (giant_hunt.gd `lookouts`). They
## feel its blows coming and get out of the way, so that watching them tells
## you where not to stand, and when. They only show what the beast has already
## made up its mind to do: nothing here changes a fight, blocks a shot or can be
## hurt, and it has random numbers of its own.
##
##   worm    lizards run from where it swims under the sand
##   hill    lopers stop and stare as it squares up to you, and clear out of its lane
##   kraken  waddlers on the ice scatter from where an arm will come up
##   ray     jellies flare where lightning will fall, and hide behind a spire
##   crab    small crabs scuttle clear, and get behind a column before the lava
##   stag    moths over the flowers scatter out of its lane, and glow as they go
##   stilt   birds burst out of its crown, away from the side it strikes on
##
## A zone is a piece of ground about to be hit: {p, r}, {p, to, r} for a long
## one, {p, r, a0, a1} for one that comes round; with `gap` only the way out
## through it is safe, with `hide` only what stands behind something is.

const Lively := preload("res://src/art/lively.gd")
## model, how it lives, groups across and down the field, heads a group,
## walk and run (units a second), units a walk frame, shadow, hop, size
const KINDS := {
	"worm": {"nm": "vx_an_lizard", "way": "ground", "grid": [5, 3], "heads": 2, "pace": [18.0, 215.0], "step": 3.5, "shade": 6.0, "hop": 0.0, "k": 0.95, "say": "Watch the lizards: they run from where it will come up"},
	"hill": {"nm": "vx_an_loper", "way": "ground", "grid": [5, 2], "heads": 2, "pace": [24.0, 225.0], "step": 8.0, "shade": 14.0, "hop": 0.0, "k": 0.95, "say": "Watch the lopers: they stop and stare before it moves, and clear out of its way"},
	"crab": {"nm": "vx_an_crab", "way": "ground", "grid": [5, 2], "heads": 3, "pace": [16.0, 200.0], "step": 3.0, "shade": 6.0, "hop": 0.0, "k": 1.2, "say": "Watch the small crabs: they run from where it will strike"},
	"kraken": {"nm": "vx_an_waddler", "way": "ground", "grid": [4, 2], "heads": 4, "pace": [14.0, 205.0], "step": 3.0, "shade": 7.0, "hop": 0.0, "k": 0.95, "say": "Watch the waddlers: they scatter from where an arm will come up"},
	"ray": {"nm": "vx_an_jelly", "way": "drift", "grid": [5, 2], "heads": 2, "pace": [10.0, 170.0], "step": 1.0, "shade": 8.0, "hop": 0.0, "k": 0.85, "say": "Watch the jellies: they light up where its lightning will fall"},
	"stilt": {"nm": "vx_an_fly_bird", "way": "crown", "grid": [9, 1], "heads": 1, "pace": [95.0, 230.0], "step": 1.0, "shade": 4.0, "hop": 0.0, "k": 0.83, "say": "Watch the birds in its crown: they burst out before it strikes"},
	"stag": {"nm": "vx_an_moth", "way": "drift", "grid": [6, 2], "heads": 3, "pace": [12.0, 190.0], "step": 1.0, "shade": 5.0, "hop": 0.0, "k": 0.7, "say": "Watch the moths over the flowers: they scatter from where it is going to run"}}
const PAD := 84.0                 # they want to be this far outside it
const BY_YOU := 125.0             # the nearest two groups feed about this far from you
const HIDE_R := 340.0             # how far one looks for something to get behind
const CALM := 0.7                 # s after the last fright
const LAMPS := 3

var h                             # giant_hunt.gd
var sc
var kind := ""
var info: Dictionary
var rng := RandomNumberGenerator.new()
var all: Array = []               # {p, home, to, wait, dir, scare, late, face, walk, z, ph, near}
var zones: Array = []             # this step's
var up := 0.0                     # stilt: s the birds stay in the air yet

func _init(hunt):
	h = hunt
	sc = h.sc
	kind = str(h.terms.kind)
	info = KINDS.get(kind, {})
	if info.is_empty():
		return
	rng.seed = int(sc.contract.get("seed", 1)) ^ 0x10c4
	var nx := int(info.grid[0])
	var ny := int(info.grid[1])
	for y in range(ny):
		for x in range(nx):
			var c: Vector2 = h.field.position + h.field.size * Vector2((x + 0.5 + rng.randf_range(-0.28, 0.28)) / nx, 0.12 + 0.70 * (y + 0.5 + rng.randf_range(-0.28, 0.28)) / ny)
			for i in range(int(info.heads)):
				var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(12.0, 52.0)
				if info.way != "crown" and not _ok(p):
					continue
				all.append({"p": p, "home": p, "to": p, "wait": rng.randf() * 5.0, "dir": Vector2.ZERO, "scare": 0.0, "set": x + y * nx, "late": rng.randf_range(0.0, 0.10),
					"face": rng.randf() * TAU, "walk": 0.0, "z": 0.0, "ph": rng.randf() * TAU, "glow": 0.0, "going": false, "last": info.nm})

## Can one of them be there?
func _ok(p: Vector2) -> bool:
	if not (h.field as Rect2).grow(-14.0).has_point(p):
		return false
	match str(info.way):
		"drift":
			return true
	if kind == "kraken" and (h.lake == null or not h.lake.on(p) or h.lake.hole(p)):
		return false
	if kind == "crab" and h.lake != null and h.lake.deep(p) > -10.0:
		return false
	return not sc.blocked(p, 5.0)

func _move(p: Vector2, by: Vector2) -> Vector2:
	if str(info.way) == "ground":
		if kind == "kraken" and h.lake != null:         # on the ice, and round the holes in it
			for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8]:
				var on: Vector2 = p + by.rotated(turn)
				if h.lake.on(on) and (not h.lake.hole(on + by.rotated(turn).normalized() * 8.0) or h.lake.hole(p)):
					return on
			return p
		var q: Vector2 = sc._move(p, by, 5.0)
		return q if kind != "crab" or h.lake == null or h.lake.deep(q) < -10.0 or h.lake.deep(q) < h.lake.deep(p) else p
	for turn in [0.0, 0.7, -0.7, 1.4, -1.4]:
		if _ok(p + by.rotated(turn)):
			return p + by.rotated(turn)
	return p

# ------------------------------------------------------------ what is coming

func look() -> Array:
	var out: Array = []
	if not h.awake() or h.down > 0.0:
		return out
	var b = h.beast
	for m in b.marks():
		if m.has("ring") or m.has("wait") or m.has("orb"):
			continue
		if m.has("surge") or m.has("tide"):
			var d: Vector2 = m.d if m.has("d") else ((m.to as Vector2) - (m.p as Vector2)).normalized()
			out.append({"p": m.p, "to": (m.p as Vector2) + d * 1100.0, "r": float(m.r), "hide": d})
		elif kind == "ray" and m.has("nova"):
			out.append({"p": m.p, "r": float(m.r), "hide": Vector2.ZERO})
		else:
			out.append(m)
	match kind:
		"worm":                                      # it is under there, between two blows
			if b.st in ["hunt", "come"]:
				out.append({"p": b.p, "r": 120.0})
		"kraken":
			if b.st in ["deep", "swim", "close", "stir", "line"] and not b.shown:
				out.append({"p": b.p, "r": 105.0})
			if h.phase != "last" and not b.cues.is_empty() and b.move == "burst" and float(b.cues[0][0]) - float(b.t) < 0.45:
				out.append({"p": b._lead(0.35), "r": 78.0})      # where the next arm goes, before the ice shows it
		"hill", "crab", "stag":                      # nothing stays under its feet
			if not (kind == "crab" and b.st == "dive"):
				out.append({"p": b.p, "r": 130.0})
	return out

## The way out of a zone from q, ZERO if q is clear of it.
func _out(z: Dictionary, q: Vector2) -> Vector2:
	var r := float(z.r)
	if z.has("hide"):
		return _behind(z, q)
	if z.has("gap"):
		var out: Vector2 = (z.p as Vector2) + Vector2.from_angle(float(z.gap)) * (r + 70.0) - q
		return out.normalized() if q.distance_to(z.p) < r else Vector2.ZERO
	if z.has("to"):
		var c := Geometry2D.get_closest_point_to_segment(q, z.p, z.to)
		var side := ((z.to as Vector2) - (z.p as Vector2)).normalized().orthogonal()
		if q.distance_to(c) > r + PAD:
			return Vector2.ZERO
		return side * (1.0 if (q - c).dot(side) >= 0.0 else -1.0)
	var d := q - (z.p as Vector2)
	if d.length() > r + PAD or d.length() < float(z.get("in", 0.0)) - PAD:
		return Vector2.ZERO
	if z.has("a0"):
		var mid := (float(z.a0) + float(z.a1)) * 0.5
		var off := wrapf(d.angle() - mid, -PI, PI)
		var half := absf(float(z.a1) - float(z.a0)) * 0.5
		if absf(off) > half + 0.15:
			return Vector2.ZERO
		if half - absf(off) < 0.5:                 # round the edge of it is nearer
			return d.orthogonal().normalized() * (-1.0 if off > 0.0 else 1.0)
	return d.normalized() if d.length() > 1.0 else Vector2.RIGHT

## Behind the nearest thing that will take it instead: a way there, or away.
func _behind(z: Dictionary, q: Vector2) -> Vector2:
	var way: Vector2 = z.hide
	if way != Vector2.ZERO:
		var c := Geometry2D.get_closest_point_to_segment(q, z.p, z.to)
		if q.distance_to(c) > float(z.r) + PAD:
			return Vector2.ZERO
	var best := HIDE_R
	var at := Vector2.INF
	for s in h.slabs:
		if int(s.state) < 2:
			var d: Vector2 = way if way != Vector2.ZERO else ((s.p as Vector2) - (z.p as Vector2)).normalized()
			var c: Vector2 = (s.p as Vector2) + d * 74.0
			if c.distance_to(q) < best:
				best = c.distance_to(q)
				at = c
	if at != Vector2.INF:
		return (at - q).normalized() if best > 20.0 else Vector2(0.001, 0.0)     # there already: sit tight
	return way.orthogonal() if way != Vector2.ZERO else (q - (z.p as Vector2)).normalized()

# --------------------------------------------------------------- each step

func step(dt: float):
	if all.is_empty() or dt <= 0.0:
		return
	zones = look()
	if str(info.way) == "crown":
		_flock(dt)
		return
	var alert: bool = kind == "hill" and h.fighting() and h.beast.st in ["close", "paw"]
	_near_you(dt)
	for a in all:
		_one(a, dt, alert)

## Two groups always feed somewhere near you, or there would be nothing to see
## them run from. They stroll there; they don't follow you about.
func _near_you(dt: float):
	if not h.awake():
		return
	var you: Vector2 = sc.player.p
	var by := {}
	for a in all:
		by[a.set] = minf(float(by.get(a.set, INF)), (a.home as Vector2).distance_to(you))
	var sets: Array = by.keys()
	sets.sort_custom(func(m, n): return float(by[m]) < float(by[n]))
	for k in sets.slice(0, 2):
		if float(by[k]) > BY_YOU:
			for a in all:
				if a.set == k and float(a.scare) <= 0.0:
					var to: Vector2 = (a.home as Vector2).move_toward(you, 70.0 * dt)
					if _ok(to):
						a.home = to

func _one(a: Dictionary, dt: float, alert: bool):
	var go := Vector2.ZERO
	var sit := false
	for z in zones:
		var o := _out(z, a.p)
		if o == Vector2.ZERO:
			continue
		if o.length() < 0.1:
			sit = true
		go += o
	var pace: float = info.pace[0]
	if go.length() > 0.1:
		if float(a.scare) <= 0.0:
			a.scare = CALM + float(a.late)
			a.dir = go.normalized().rotated(rng.randf_range(-0.22, 0.22))
		a.scare = maxf(float(a.scare), CALM)
		a.dir = (a.dir as Vector2).lerp(go.normalized(), minf(1.0, dt * 6.0))
	elif sit:
		a.scare = CALM
		a.dir = Vector2.ZERO
	var was := float(a.scare)
	a.scare = maxf(0.0, was - dt)
	a.glow = move_toward(float(a.glow), 1.0 if go.length() > 0.1 or sit else 0.0, dt * (7.0 if go.length() > 0.1 else 1.4))
	var dir := Vector2.ZERO
	if was > 0.0 and was < CALM + 0.001:
		pace = info.pace[1]
		dir = a.dir
		a.wait = rng.randf_range(1.2, 3.0)
		a.to = a.p
	elif was <= 0.0:
		a.wait = float(a.wait) - dt
		if alert and (a.p as Vector2).distance_to(h.beast.p) < 620.0:
			a.to = a.p                             # stock still, looking at it
			a.face = rotate_toward(float(a.face), ((h.beast.p as Vector2) - (a.p as Vector2)).angle(), dt * 6.0)
		elif float(a.wait) <= 0.0 or (a.to as Vector2).distance_to(a.home) > 130.0:
			a.wait = rng.randf_range(2.0, 6.0)
			a.to = (a.home as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 60.0)
		if (a.to as Vector2).distance_to(a.p) > 5.0:
			dir = ((a.to as Vector2) - (a.p as Vector2)).normalized()
			if (a.home as Vector2).distance_to(a.p) > 90.0:
				pace *= 3.0
	a.going = false
	if dir.length() < 0.1:
		return
	var np := _move(a.p, dir.normalized() * pace * dt)
	var went := np.distance_to(a.p)
	if went < pace * dt * 0.3:                         # up against something: round it
		a.dir = dir.rotated(1.2 if float(a.ph) > PI else -1.2)
		a.to = a.p
	a.p = np
	a.going = went > 0.01
	a.walk = float(a.walk) + went / float(info.step)
	a.face = rotate_toward(float(a.face), dir.angle() + (PI * 0.5 if kind == "crab" else 0.0), dt * 9.0)

# --------------------------------------------- the birds in its crown (stilt)

## Where bird i sits: on the back of it, whichever way that stands and leans.
func perch(i: int) -> Vector3:
	var b = h.beast
	var u := i * 2.39996
	var r := 26.0 + 62.0 * sqrt((i + 0.5) / maxf(1.0, all.size()))
	var c: Vector2 = b.p + Vector2(cos(u) * r, sin(u) * r * 0.8)
	return Vector3(c.x, c.y, b.high() + TOP - r * 0.35)

const TOP := 104.0                # from the middle of it to the top of its leaves

func _flock(dt: float):
	var b = h.beast
	if h.awake() and sc.get("fauna") != null:         # no other birds in the air, to be taken for these
		sc.fauna.flock = {}
		sc.fauna.beasts = sc.fauna.beasts.filter(func(a): return str(a.kind) != "bird" or sc.visible_at(a.p, 60.0) and h.t < 6.0 and h.phase == "wake")
	var home: bool = b.st != "dead" and b.st != "dying" and h.phase != "gone"
	var from := Vector2.ZERO                        # where it is about to strike
	for z in zones:
		if not z.has("a0") and not z.has("tree"):
			from = ((z.to as Vector2) if z.has("to") else (z.p as Vector2)) - (b.p as Vector2)
	if not zones.is_empty():
		up = CALM
	elif home and b.st in ["wake", "break", "run"]:
		up = CALM
	up = maxf(0.0, up - dt)
	for i in range(all.size()):
		var a: Dictionary = all[i]
		var seat := perch(i)
		if up <= 0.0 and home and float(a.scare) <= 0.0 and not a.get("air", false):
			a.p = Vector2(seat.x, seat.y)
			a.z = seat.z
			continue
		if up > 0.0 and not a.get("air", false):
			a.scare = float(a.scare) + dt               # not all of them in the same instant
			if float(a.scare) < float(a.late):
				a.p = Vector2(seat.x, seat.y)
				a.z = seat.z
				continue
			a.air = true
			var away := -from.normalized() if from.length() > 30.0 else Vector2.from_angle(float(a.ph))
			a.dir = away.rotated(rng.randf_range(-0.9, 0.9))
			a.face = (a.dir as Vector2).angle()
		a.scare = 0.0
		a.walk = float(a.walk) + dt * (15.0 if up > 0.0 else 9.0)
		var c: Vector2 = b.p
		if up <= 0.0 and home:                      # down again: it is safe up there, and for you down here
			var d := Vector2(seat.x, seat.y) - (a.p as Vector2)
			a.p = (a.p as Vector2).move_toward(Vector2(seat.x, seat.y), 190.0 * dt)
			a.z = move_toward(float(a.z), seat.z, 120.0 * dt)
			if d.length() > 4.0:
				a.face = rotate_toward(float(a.face), d.angle(), dt * 6.0)
			elif absf(float(a.z) - seat.z) < 4.0:
				a.air = false
			continue
		var far: Vector2 = (a.p as Vector2) - c
		var turn := 1.0 if i % 2 == 0 else -1.0
		if far.length() > 170.0:                       # round and round it, wide
			var on := far.orthogonal().normalized() * turn - far.normalized() * clampf((far.length() - 230.0) / 90.0, -0.6, 1.0)
			a.dir = (a.dir as Vector2).lerp(on.normalized(), minf(1.0, dt * 4.0)).normalized()
		a.p = (a.p as Vector2) + (a.dir as Vector2) * float(info.pace[1]) * dt
		a.z = move_toward(float(a.z), b.high() + 24.0 + 26.0 * sin(float(a.ph) * 3.0), 130.0 * dt)
		a.face = rotate_toward(float(a.face), (a.dir as Vector2).angle(), dt * 8.0)

## How many of them have just been frightened.
func frightened() -> int:
	return all.filter(func(a): return a.get("air", false) or float(a.glow) > 0.5).size()

# --------------------------------------------------------------- drawing

func shown() -> bool:
	return str(info.get("way", "")) != "crown" or h.awake() or h.beast.st == "sleep"

func draw(v):
	if all.is_empty() or not shown():
		return
	var lit := 0
	var none := Color(0, 0, 0, 1)
	for a in all:
		var q: Vector2 = a.p
		if not sc.visible_at(q - Vector2(0, float(a.z) * v.view_tan), 50.0):
			continue
		match str(info.way):
			"ground":
				var gz: float = sc.ground_lift(q)
				var hop: float = absf(sin(float(a.walk) * PI * 0.5)) * float(info.hop) if a.going else 0.0
				_put(v, a, str(info.nm) + ("_w%d" % (int(a.walk) % 4) if a.going else "_e" if h.phase in ["signs", "bait", "dead"] and float(a.ph) > 3.6 else ""), q, gz + hop, q.y + 0.05)
			"drift":
				var z: float = sc.ground_lift(q) + 34.0 + 7.0 * sin(sc.t * 1.1 + float(a.ph)) - 14.0 * float(a.glow)
				_put(v, a, str(info.nm) + "_w%d" % (int(sc.t * (7.0 if a.going and float(a.glow) > 0.3 else 3.0) + float(a.ph)) % 4), q, z, q.y + 20.0, Color(0, 0, 0.55 * float(a.glow), 1))
				if lit < LAMPS and float(a.glow) > 0.15:
					lit += 1
					v.add_light(q, z, 60.0 + 70.0 * float(a.glow), Color(0.55, 0.75, 1.0), 0.9 * float(a.glow))
			"crown":
				if a.get("air", false):
					_put(v, a, str(info.nm) + "_w%d" % (int(a.walk) % 4), q, float(a.z), (h.beast.p as Vector2).y + 260.0)
				else:
					_put(v, a, "vx_an_bird" + ("_e" if fmod(sc.t * 0.4 + float(a.ph), 1.7) < 0.5 else ""), q, float(a.z), (h.beast.p as Vector2).y + 250.0, none)

func _put(v, a: Dictionary, nm: String, q: Vector2, z: float, order: float, tint := Color(0, 0, 0, 1)):
	if Lively.ready_now(v, nm):
		a.last = nm
	elif not v.sprites.has(str(a.last)):
		return
	v.put(str(a.last), q, float(a.face), float(info.k), tint, z, order)

func shade():
	if all.is_empty() or not shown() or float(info.shade) <= 0.0:
		return
	for a in all:
		if sc.visible_at(a.p, 30.0) and (str(info.way) != "crown" or a.get("air", false)):
			sc._shadow(a.p, float(info.shade), 0.7 if str(info.way) == "ground" else 0.3)
