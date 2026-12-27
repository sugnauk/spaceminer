extends RefCounted
## Where the wild animals live, and the hours they keep (fauna.homes on
## wildlife.gd). LIVES says what each kind has: a burrow, a clay mound, a nest
## or, for the hunters, a lair of rock with old bones before it. Models:
## art/voxel/pipeline/burrows.py. Their paths are worn into the ground from
## there (tracks.gd).
##
## The small ones run for their hole when something scares them, sit tight
## while you are about and look out before they come up again (not on a hunt:
## a client's quarry stays above ground). Foxes come out at dawn and at dusk,
## and bats go up then; half the hoppers and lizards go in when it isn't their
## time of day. Butterflies give way to glowing moths at night. The hour is the
## galaxy's clock, or on a contract the one its light is staged for
## (daylight.gd hour_at()).
##
## On the animal: hole (its home here), dive (it is running for it), hid (in it,
## `deep` with it, so nothing sees or hits it), peek (s it looks out).

const Gen := preload("res://src/planets/surface_gen.gd")
const Biomes := preload("res://src/planets/biomes.gd")
const Daylight := preload("res://src/planets/daylight.gd")
const Routines := preload("res://src/stations/routines.gd")
const Lively := preload("res://src/art/lively.gd")
const LIVES := {"meerkat": "burrow", "hopper": "burrow", "lizard": "burrow", "fox": "burrow", "beetle": "mound", "waddler": "nest", "stalker": "lair", "ravager": "lair", "rimeclaw": "lair"}
const STONE := {"sand": "_sand", "ash": "_ash", "snow": "_snow"}      # as nature.py names them
## Clear ground it needs, world units; [shadow radius, how dark]; how far south of its middle the way in is.
const PLACE := {"burrow": [24.0, 25.0, 0.55, 8.0], "mound": [18.0, 18.0, 0.8, 10.0], "nest": [14.0, 12.0, 0.4, 0.0], "lair": [50.0, 52.0, 0.9, 16.0]}
const DIVES := ["hopper", "lizard", "fox", "meerkat"]
const DIVE_R := 330.0            # it makes for its hole from this far
const SHY_R := 150.0             # ... and stays in it while you are this near
const HOURS := {"fox": [[4.5, 8.0], [17.5, 23.0]], "hopper": [[4.0, 10.5], [16.0, 22.5]], "lizard": [[7.0, 20.0]]}
## The fox of each country.
const FOXES := {"meadow": "", "woodland": "", "savanna": "_v3", "marsh": "", "oasis": "_v3", "desert": "_v3", "badlands": "_v3", "snowfield": "_v2", "taiga": "", "tundra": "_v2"}
const BATS := ["meadow", "woodland", "savanna", "marsh", "jungle", "oasis", "badlands", "desert", "emberwood", "fungal", "mire", "glowwild", "taiga", "ashland"]
const SWARM := 13

var w                            # wildlife.gd
var sc
var rng := RandomNumberGenerator.new()
var list: Array = []             # {kind, nm, p, mouth, who}
var roost := Vector2.INF         # what the bats fly round
var bats: Array = []             # [phase, how wide, how high, speed]
var can_dive := true
var at_h := 10.0
var low := 0.0
var sun := 1.0
var tick := 0.0

func _init(fauna):
	w = fauna
	sc = w.sc
	rng.seed = int(sc.site.get("seed", 1)) ^ 0x3d0e
	can_dive = str(sc.contract.get("type", "")) != "hunt"
	_hours()
	var keep: RandomNumberGenerator = w.rng          # the others go on as they would without all this
	w.rng = rng
	var land := Biomes.key_of(sc.site)
	if FOXES.has(land) and not sc.giant_job():
		var home: Vector2 = w._spot(190.0)
		if home != Vector2.ZERO:
			for i in range(2):
				w._add("fox", FOXES[land], home, 20.0)
				if w.hunt != null:
					w.hunt.arm(w.beasts[-1])
	w.rng = keep
	if sc.giant_job():
		return
	var dens := {}
	for a in w.beasts:
		if not LIVES.has(a.kind):
			continue
		var key := str(a.kind) + str(a.den)
		if not dens.has(key):
			dens[key] = _settle(a)
		if not (dens[key] as Dictionary).is_empty():
			a["hole"] = dens[key]
			dens[key].who += 1
	for a in w.beasts:
		if a.has("hole") and _in_now(a):
			_hide(a)
	_paths()
	if land in BATS and int(sc.map.biome) != 1:
		_roost()

func _hours():
	at_h = Daylight.hour_at(sc)
	low = Daylight.low_at(at_h)
	sun = Daylight.sun_at(at_h)

# ---------------------------------------------------------------- the places

## A home for this one's herd, near where it was put down.
func _settle(a: Dictionary) -> Dictionary:
	var kind: String = LIVES[a.kind]
	var room: float = PLACE[kind][0]
	for i in range(26):
		var p: Vector2 = a.den + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 26.0 + i * 5.0)
		if not _clear(p, room):
			continue
		var nm: String = "vx_bu_" + kind + (str(STONE.get(str(sc.map.get("style", "")), "")) if kind in ["burrow", "lair"] else "")
		var o := {"kind": kind, "nm": nm, "p": p, "mouth": p + Vector2(0, float(PLACE[kind][3])), "who": 0, "k": 0.8 if a.kind == "lizard" else 1.0}
		list.append(o)
		if sc.get("flora") != null:
			sc.flora.flatten(p, room)
		if kind == "lair":
			sc.solids.append(Rect2(p + Vector2(-33, -27), Vector2(66, 30)))
		return o
	return {}

func _clear(p: Vector2, r: float) -> bool:
	var c := Gen.tile_of(p)
	if c.x < 3 or c.y < Gen.RIDGE + 4 or c.x > Gen.W - 4 or c.y > Gen.H - 4 or p.distance_to(sc.ramp_p) < 130.0:
		return false
	for i in range(9):
		var q := p + (Vector2.from_angle(TAU * i / 8.0) * r if i < 8 else Vector2.ZERO)
		var t := Gen.tile_of(q)
		var j := Gen.idx(t.x, t.y)
		if not w._ok(q, 6.0) or absf(sc.ground_lift(q) - sc.ground_lift(p)) > 0.5 or int(sc.map.surf[j]) != Gen.SURF_GROUND:
			return false
	for o in list:
		if (o.p as Vector2).distance_to(p) < r + float(PLACE[o.kind][0]):
			return false
	if sc.get("flora") != null:
		for y in range(c.y - 2, c.y + 3):
			for x in range(c.x - 2, c.x + 3):
				for q in sc.flora.trunks.get(Vector2i(x, y), []):
					if (q[0] as Vector2).distance_to(p) < r + float(q[1]) + 6.0:
						return false
	return true

## Worn paths: from the hole to the water and to what they eat, and off the way
## the hunters go.
func _paths():
	if sc.get("tracks") == null:
		return
	var goals: Array = []
	if w.life != null:
		goals = w.life.banks.map(func(b): return b[0])
	var walkers := {}
	for a in w.beasts:
		if a.has("hole"):
			walkers[a.hole.mouth] = [a.hole.mouth, a.kind]
		elif a.kind in ["antler", "loper", "woolback", "tapir"]:
			walkers[a.den] = [a.den, a.kind]
	for q in walkers.values():
		if not sc.tracks.FEET.has(q[1]):
			continue
		for i in range(7):
			var to: Vector2 = q[0] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(110.0, 260.0)
			if i < 2 and not goals.is_empty():
				var g: Vector2 = goals[rng.randi() % goals.size()]
				if g.distance_to(q[0]) < 420.0:
					to = g
			if sc.tracks.trail(q[0], to, q[1], rng, w._ok):
				break

func _roost():
	for o in list:
		if o.kind == "lair":
			roost = o.p
	if roost == Vector2.INF:
		var best := INF
		for e in sc.map.get("flora", []):
			if sc.flora != null and sc.flora.trees.has(e[0]) and (e[1] as Vector2).distance_to(sc.map.focus) < best:
				best = (e[1] as Vector2).distance_to(sc.map.focus)
				roost = e[1]
	if roost == Vector2.INF:
		return
	for i in range(SWARM):
		bats.append([rng.randf() * TAU, rng.randf_range(60.0, 230.0), rng.randf_range(56.0, 100.0), rng.randf_range(0.55, 0.95) * (1.0 if rng.randf() < 0.7 else -1.0)])

# --------------------------------------------------------------- in and out

func tick_on(dt: float):
	tick -= dt
	if tick <= 0.0:
		tick = 1.0
		_hours()

## Is this its time of day? Foxes keep to it; of the others half do.
func _out_time(a: Dictionary) -> bool:
	if not HOURS.has(a.kind):
		return true
	if a.kind != "fox" and float(a.turn) > 0.0:
		return true
	return HOURS[a.kind].any(func(h): return Routines.within(at_h, h[0], h[1]))

func _in_now(a: Dictionary) -> bool:
	return can_dive and a.kind in DIVES and not _out_time(a)

func _hide(a: Dictionary):
	a.merge({"hid": true, "deep": true, "dive": false, "going": false, "run": 0.0, "act": "", "p": a.hole.mouth, "hid_t": rng.randf_range(5.0, 11.0), "face": PI * 0.5}, true)

## Moves one that is in its hole or on its way there. False: it is up and about.
func step(a: Dictionary, dt: float) -> bool:
	if not a.has("hole") or not can_dive or not a.kind in DIVES or bool(a.get("alpha", false)):
		return false
	if a.get("hid", false):
		a.hid_t -= dt
		if a.hid_t <= 0.0:
			if a.p.distance_to(sc.player.p) < SHY_R or w._scare(a, 90.0) != Vector2.ZERO or not _out_time(a):
				a.hid_t = 2.0
			else:
				a.merge({"hid": false, "deep": false, "peek": rng.randf_range(1.6, 3.2), "head": false, "run": 0.0, "act": "", "home": a.den, "to": a.p, "at_t": rng.randf_range(3.0, 6.0)}, true)
		return true
	var scared: bool = float(a.run) > 0.0 or str(a.get("act", "")) == "cover"
	if float(a.get("peek", 0.0)) > 0.0:
		a.peek -= dt
		a.going = false
		if w._scare(a, float(w.SPEC[a.kind][2])) != Vector2.ZERO:
			_hide(a)
		else:
			a.face = PI * 0.5 + sin(a.peek * 2.6) * 0.7
		return true
	a["no_dive"] = float(a.get("no_dive", 0.0)) - dt
	var mouth: Vector2 = a.hole.mouth
	if not a.get("dive", false):
		if a.no_dive > 0.0:
			return false
		if scared:
			# not past whatever it is running from
			var th: Vector2 = sc.player.p
			if a.p.distance_to(mouth) > DIVE_R or th.distance_to(mouth) < 40.0 or (th.distance_to(a.p) < 200.0 and (mouth - a.p).dot(th - a.p) > 0.55 * mouth.distance_to(a.p) * th.distance_to(a.p)):
				return false
		elif _out_time(a):
			return false
		a.dive = true
		a["stuck"] = 0.0
		a["rush"] = scared
		a.act = ""
	a.run = 0.0
	a.head = false
	var pace: float = w.SPEC[a.kind][1] if scared or a.get("rush", false) else w.SPEC[a.kind][0]
	var was: Vector2 = a.p
	var d: Vector2 = mouth - a.p
	if d.length() < maxf(7.0, pace * dt * 1.2):
		a["rush"] = false
		_hide(a)
		return true
	a.p = sc._move(a.p, d.normalized() * pace * dt, 3.0)
	var went: float = was.distance_to(a.p)
	a.going = went > 0.01
	a.walk += went / float(w.SPEC[a.kind][3])
	a.face = rotate_toward(a.face, d.angle(), dt * 10.0)
	a.stuck = float(a.stuck) + dt if went < pace * dt * 0.4 else 0.0
	if a.stuck > 0.4:                              # no way through
		a.dive = false
		a.no_dive = 8.0
		a.run = 1.2
		a.dir = (a.p - (sc.player.p as Vector2)).normalized()
	return true

# ------------------------------------------------------------------ drawing

func draw(v):
	for o in list:
		if sc.visible_at(o.p, 90.0) and Lively.ready_now(v, o.nm):
			v.put(o.nm, o.p, 0.0, o.k, Color(0, 0, 0, 1), sc.ground_lift(o.p), o.p.y + (2.0 if o.kind != "nest" else -8.0))

func shade():
	for o in list:
		if sc.visible_at(o.p, 60.0):
			sc._shadow(o.p - Vector2(0, 4), float(PLACE[o.kind][1]) * float(o.k), PLACE[o.kind][2])
	for i in range(_up()):
		var at := _bat(bats[i], sc.t)
		if sc.visible_at(at, 20.0):
			sc._shadow(at, 7.0, 0.5)

## How many bats are up: none by day, all of them when the sun is going.
func _up() -> int:
	return 0 if low < 0.12 or w._still() else int(bats.size() * minf(1.0, low * 1.8))

## The bats, while the sun is low.
func swarm(v):
	for i in range(_up()):
		var b: Array = bats[i]
		var at := _bat(b, sc.t)
		if not sc.visible_at(at - Vector2(0, float(b[2]) * v.view_tan), 40.0):
			continue
		var nm := "vx_an_bat_w%d" % (int(sc.t * 13.0 + float(b[0]) * 3.0) % 4)
		if Lively.ready_now(v, nm):
			v.put(nm, at, (_bat(b, sc.t + 0.1) - at).angle(), 0.62, Color(0, 0, 0, 1), sc.ground_lift(roost) + float(b[2]) + sin(sc.t * 2.1 + float(b[0]) * 5.0) * 9.0, at.y + float(b[2]) + 60.0)

func _bat(b: Array, t: float) -> Vector2:
	var u: float = t * float(b[3]) + float(b[0])
	return roost + Vector2(cos(u) + 0.34 * sin(u * 2.7), 0.72 * sin(u) + 0.3 * cos(u * 3.1 + float(b[0]))) * float(b[1])
