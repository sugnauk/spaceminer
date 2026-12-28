extends RefCounted
## The small peaceful animals (fauna.quiet on wildlife.gd): who lives in which
## country, and the ways of theirs that a herd doesn't have (herd_life.gd):
##   curl    hedgehogs, pangolins, pill bugs and tortoises roll up or draw in
##           when you come close, and go on when you have left them alone
##   climb   squirrels and monkeys run up the nearest tree, and come down later
##   swim    otters, ducks with their young, capybaras: they stay in the water
##   wade    herons and flamingos, who fly off to another bank
##   perch   ibex and meerkats stand on boulders and look about
## The rest (meerkats running for their hole, ibex herds) is everybody's:
## homes.gd and herd_life.gd. In a city: raccoons at the bins, squirrels by the
## planting, ducks on the river. Every one can be shot where weapons are free
## (hunting.gd GAME).
##
## Own random numbers, so a place keeps the herds and loot it had. A new kind
## needs SPEC and SIZE (wildlife.gd), GAME (hunting.gd), FEET (tracks.gd), a row
## in LAND and its models (art/voxel/pipeline/small_animals.py).

const Gen := preload("res://src/planets/surface_gen.gd")
const Biomes := preload("res://src/planets/biomes.gd")
const HerdLife := preload("res://src/planets/herd_life.gd")
const Liquid := preload("res://src/art/liquid.gd")
const T := 24.0
## [animal, groups, heads in each]
const LAND := {
	"meadow": [["hedgehog", 2, 3], ["squirrel", 3, 1], ["otter", 2, 1], ["duck", 1, 5]], "woodland": [["squirrel", 5, 1], ["hedgehog", 2, 3], ["otter", 2, 1]],
	"savanna": [["meerkat", 2, 5], ["tortoise", 2, 1]], "desert": [["meerkat", 2, 5], ["tortoise", 3, 1]], "badlands": [["ibex", 1, 4], ["tortoise", 2, 1]],
	"marsh": [["capybara", 2, 3], ["heron", 3, 1], ["duck", 1, 5]], "jungle": [["monkey", 2, 3], ["capybara", 1, 4], ["heron", 2, 1]],
	"beach": [["turtle", 3, 2], ["flamingo", 1, 6]], "oasis": [["flamingo", 1, 6], ["tortoise", 2, 1], ["monkey", 1, 3]],
	"ironwood": [["pangolin", 3, 1], ["tortoise", 2, 1]], "ashland": [["pangolin", 3, 1]], "emberwood": [["pangolin", 2, 1], ["squirrel", 3, 1]],
	"fungal": [["salamander", 4, 2], ["hedgehog", 1, 3]], "mire": [["salamander", 4, 2]], "crystal": [["salamander", 2, 2], ["pillbug", 3, 3]], "glowwild": [["salamander", 4, 2], ["pangolin", 1, 1]],
	"crags": [["ibex", 2, 4], ["tortoise", 1, 1]], "snowfield": [["ibex", 2, 4]], "taiga": [["ibex", 1, 4], ["squirrel", 3, 1]], "tundra": [["ibex", 2, 4], ["hedgehog", 1, 2]],
	"barrens": [["pillbug", 4, 3]], "hollows": [["pillbug", 4, 3]]}
const WAY := {"hedgehog": "curl", "pangolin": "curl", "pillbug": "curl", "tortoise": "curl", "squirrel": "climb", "monkey": "climb",
	"otter": "swim", "duck": "swim", "capybara": "swim", "heron": "wade", "flamingo": "wade"}
const PERCHERS := ["ibex", "meerkat"]
const HEAD := {"squirrel": "_s", "monkey": "_s", "raccoon": "_s", "meerkat": "_s", "hedgehog": "", "pangolin": "", "pillbug": "", "salamander": "", "turtle": "", "otter": "", "duck": "", "capybara": ""}
const YOUNG := {"hedgehog": 0.8, "ibex": 0.8, "capybara": 0.8, "monkey": 0.8, "turtle": 0.8}      # the last of a group is a young one, this big
## Boulders with room on top: how high, and where from the middle (at scale 1).
const TOPS := {"vx_ter_boulder_0": [14.0, Vector2(-3, -2)], "vx_ter_boulder_1": [8.6, Vector2.ZERO], "vx_ter_rock_l0": [13.5, Vector2(-4, 0)], "vx_ter_rock_l1": [8.6, Vector2(-3, 0)]}
const WET := [Liquid.WATER, Liquid.RIVER, Liquid.MURK]
const CURLED := 2.6              # s it stays rolled up once you are gone
const TREE_R := 260.0            # it makes for a tree this near
const UP := 46.0                 # how high it is in the leaves
const CLIMB_V := 46.0
const PERCH_R := 240.0
const HOP := 0.4                 # s up on a boulder or down

var w                            # wildlife.gd
var sc
var rng := RandomNumberGenerator.new()
var pools: Array[Vector2i] = []  # tiles of open water
var wet := {}
var trees: Array = []            # [foot of the trunk, how far in front one climbs]
var rocks: Array = []            # {p, z, foot, by}

func _init(fauna):
	w = fauna
	sc = w.sc
	rng.seed = int(sc.site.get("seed", 1)) ^ 0x71d5
	_water()
	var keep: RandomNumberGenerator = w.rng      # the others go on as they would without these
	w.rng = rng
	if str(sc.map.kind) == "city":
		_city()
	elif not (sc.has_method("giant_job") and sc.giant_job()):
		_places()
		_country()
	w.rng = keep

# ------------------------------------------------------------- who, and where

func _water():
	var l = sc.get("water")
	if l == null or l.wet.is_empty() or not (int(l.kind) in WET or (str(sc.map.kind) == "city" and int(sc.map.get("liquid", -1)) in WET)):
		return
	for i in range(l.wet.size()):
		if l.wet[i] == 1 and not sc.map.get("span", {}).has(i):
			wet[Vector2i(i % Gen.W, i / Gen.W)] = true
	for q in wet:
		if w.WAYS.all(func(d): return wet.has(q + d)):
			pools.append(q)

func _places():
	for e in sc.map.get("flora", []):
		var p: Vector2 = e[1]
		for q in sc.flora.trunks.get(Gen.tile_of(p), []) if sc.get("flora") != null and sc.flora.trees.has(e[0]) else []:
			if (q[0] as Vector2).distance_to(p) < 1.0:
				trees.append([p, float(q[1])])
	for q in sc.map.props:
		var nm := str(q[0])
		for s in ["_snow", "_sand", "_ash"]:
			nm = nm.trim_suffix(s)
		if not TOPS.has(nm):
			continue
		var k := float(q[3])
		for d: Vector2 in [Vector2(0, 1), Vector2(1, 0.3), Vector2(-1, 0.3)]:
			var foot: Vector2 = q[1] + d * 26.0 * k
			if w._ok(foot, 8.0) and absf(Gen.elev(sc.map, foot) - Gen.elev(sc.map, q[1])) < 0.1:
				rocks.append({"p": q[1] + (TOPS[nm][1] as Vector2).rotated(float(q[2])) * k, "z": float(TOPS[nm][0]) * k, "foot": foot, "by": null})
				break

func _country():
	for row in LAND.get(Biomes.key_of(sc.site), []):
		var kind := str(row[0])
		var short := HerdLife.missing(sc, kind) if sc.g.get("sites") != null else 0      # since you hunted here
		for i in range(int(row[1])):
			var heads := maxi(0, int(row[2]) - short)
			short -= int(row[2]) - heads
			_group(kind, heads)

func _group(kind: String, heads: int):
	var way := str(WAY.get(kind, ""))
	if way in ["swim", "wade"] and not pools.is_empty():
		_afloat(kind, heads, _mid(pools[rng.randi() % pools.size()]))
		return
	if kind in ["otter", "duck"]:                 # the others do without open water
		return
	var home: Vector2 = w._spot(130.0)
	if way == "climb":                           # under a tree
		for k in range(20):
			var c := Vector2.ZERO if trees.is_empty() else (trees[rng.randi() % trees.size()][0] as Vector2) + Vector2(0, 30)
			if c != Vector2.ZERO and w._ok(c, 6.0) and c.distance_to(sc.ramp_p) > 110.0:
				home = c
				break
	elif kind == "turtle" and not pools.is_empty():      # up from the water
		for k in range(30):
			var c := _mid(pools[rng.randi() % pools.size()]) + Vector2.from_angle(rng.randf() * TAU) * 90.0
			if not wet.has(Gen.tile_of(c)) and w._ok(c, 12.0):
				home = c
				break
	if home == Vector2.ZERO:
		return
	for k in range(heads):
		_one(kind, "", home, 30.0, heads > 1 and k == heads - 1)

func _one(kind: String, skin: String, home: Vector2, spread: float, small := false) -> Dictionary:
	w._add(kind, skin, home, spread)
	var a: Dictionary = w.beasts[-1]
	if small and YOUNG.has(kind):
		a.k *= float(YOUNG[kind])
	if w.hunt != null:
		w.hunt.arm(a)
	return a

## Some of them on the water round p. Ducks: a mother with her young in a line
## behind her and the drake at her side.
func _afloat(kind: String, heads: int, p: Vector2):
	var first: Dictionary = {}
	for k in range(heads):
		var at := p
		for i in range(12):
			var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(8.0, 40.0)
			if _swims(q):
				at = q
				break
		var a := _one(kind, "_v2" if kind == "duck" and k == 0 else "", p, 0.0, k == heads - 1)
		a.p = at
		a.to = at
		a["float"] = true
		if k == 0:
			first = a
		elif kind == "duck":
			a["led"] = first
			a["nth"] = k - 1
			if k > 1:
				a.nm = "vx_an_duckling"

func _city():
	var bins: Array = sc.map.get("strays", []).filter(func(s): return w._ok(s[2], 6.0))
	for i in range(mini(6 if bool(sc.map.get("whole", false)) else 2, bins.size())):
		_one("raccoon", "", bins.pop_at(rng.randi() % bins.size())[2], 20.0)
	var beds: Array = sc.map.get("beds", [])
	for i in range(mini(10 if bool(sc.map.get("whole", false)) else 4, beds.size())):
		var p: Vector2 = beds[rng.randi() % beds.size()] + Vector2(0, 26)
		if w._ok(p, 6.0):
			_one("squirrel", "", p, 16.0)
	if not pools.is_empty():
		for i in range(clampi(pools.size() / 120, 1, 7)):
			_afloat("duck", rng.randi_range(4, 7), _mid(pools[rng.randi() % pools.size()]))

func _mid(q: Vector2i) -> Vector2:
	return (Vector2(q) + Vector2(0.5, 0.5)) * T

func _swims(p: Vector2, r := 9.0) -> bool:
	return [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)].all(func(d): return wet.has(Gen.tile_of(p + d)))

## Open water all the way?
func _clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 10.0)
	for i in range(1, n + 1):
		if not _swims(a.lerp(b, float(i) / n)):
			return false
	return true

# ------------------------------------------------------------------- moving

## What scares it off, or ZERO. Stand still and they let you come closer.
func _scare(a: Dictionary) -> Vector2:
	var reach := float(w.SPEC[a.kind][2])
	if w.life != null and w.life.still > HerdLife.STILL:
		reach *= HerdLife.BOLD
	return w._scare(a, reach)

## Moves one that has a way of its own. False: it does as the others do.
func step(a: Dictionary, dt: float) -> bool:
	if a.has("up") or a.kind in PERCHERS and _perch(a, dt):
		return _aloft(a, dt) if a.has("up") else true
	match str(WAY.get(a.kind, "")):
		"curl":
			a["curl"] = maxf(0.0, float(a.get("curl", 0.0)) - dt)
			if _scare(a) != Vector2.ZERO:
				a.curl = CURLED
			a.run = 0.0
			if a.curl > 0.0:
				a.going = false
				return true
			w._step(a, dt)
			return true
		"climb":
			_climb(a, dt)
			return true
		"swim":
			if a.has("float"):
				_swim(a, dt)
				return true
		"wade":
			_wade(a, dt)
			return true
	return false

func _climb(a: Dictionary, dt: float):
	var tree := []
	if a.has("tree"):
		tree = a.tree
	elif not trees.is_empty() and (_scare(a) != Vector2.ZERO or rng.randf() < dt * 0.012):
		var best := TREE_R
		for t in trees:
			var d: float = (t[0] as Vector2).distance_to(a.p)
			# not past whatever it is running from
			if d < best and not is_same(t, a.get("no_tree")) and (sc.player.p as Vector2).distance_to(t[0]) > d * 0.7:
				best = d
				tree = t
		if not tree.is_empty():
			a["tree"] = tree
			a["tree_t"] = 6.0
	if tree.is_empty():
		w._step(a, dt)
		return
	a.tree_t = float(a.tree_t) - dt
	var foot: Vector2 = tree[0] + Vector2(0, float(tree[1]) + 5.0)
	var d: Vector2 = foot - a.p
	if d.length() < 24.0:                        # one jump and it has hold of the trunk
		a.erase("tree")
		a.p = foot
		a.run = 0.0
		a["up"] = {"way": 1.0, "t": rng.randf_range(9.0, 20.0)}
		return
	var pace := float(w.SPEC[a.kind][1])
	var np: Vector2 = sc._move(a.p, d.normalized() * pace * dt, 3.0)
	var went := np.distance_to(a.p)
	a.going = went > 0.01
	a.head = false
	a.walk += went / float(w.SPEC[a.kind][3])
	a.face = rotate_toward(a.face, d.angle(), dt * 10.0)
	a.p = np
	if a.tree_t <= 0.0 or went < pace * dt * 0.3:      # no way there
		a["no_tree"] = tree
		a.erase("tree")
		a.run = 1.2
		a.dir = (a.p - (sc.player.p as Vector2)).normalized()

## Up a trunk, in the leaves (hid), or down again; or on a boulder.
func _aloft(a: Dictionary, dt: float) -> bool:
	var u: Dictionary = a.up
	if u.has("rock"):
		_on_rock(a, u, dt)
		return true
	a.face = -PI * 0.5
	if float(u.way) != 0.0:
		a.z = clampf(float(a.z) + float(u.way) * CLIMB_V * dt, 0.0, UP)
		a.going = true
		a.walk += CLIMB_V * dt / float(w.SPEC[a.kind][3])
		if a.z >= UP:
			u.way = 0.0
			a.merge({"hid": true, "deep": true, "going": false}, true)
		elif a.z <= 0.0:
			a.erase("up")
			a.merge({"going": false, "wait": 1.5, "to": a.p, "head": false, "face": PI * 0.5}, true)
		return true
	u.t = float(u.t) - dt
	if u.t <= 0.0:
		if a.p.distance_to(sc.player.p) < 110.0 or w._scare(a, 80.0) != Vector2.ZERO:
			u.t = 3.0
		else:
			u.way = -0.6
			a.merge({"hid": false, "deep": false}, true)
	return true

## Now and then one of a herd goes to a boulder and gets up on it.
func _perch(a: Dictionary, dt: float) -> bool:
	if a.has("climb_to"):
		var o: Dictionary = a.climb_to
		var d: Vector2 = o.foot - a.p
		a["climb_t"] = float(a.climb_t) - dt
		if _scare(a) != Vector2.ZERO or a.climb_t <= 0.0:
			a.erase("climb_to")
			o.by = null
			return false
		if d.length() < 9.0:
			a.erase("climb_to")
			a["up"] = {"rock": o, "t": rng.randf_range(12.0, 30.0), "u": 0.0, "way": 1.0, "from": a.p}
			return true
		w.hunt._go(a, d.normalized(), float(w.SPEC[a.kind][0]) * 1.2, dt)
		a.head = false
		return true
	if w.hunt == null or rocks.is_empty() or a.get("hid", false) or a.get("dive", false) or float(a.run) > 0.0 or str(a.get("act", "")) == "cover" or rng.randf() > dt * 0.05:
		return false
	for o in rocks:
		if o.by == null and (o.foot as Vector2).distance_to(a.p) < PERCH_R:
			o.by = a
			a["climb_to"] = o
			a["climb_t"] = 14.0
			return true
	return false

func _on_rock(a: Dictionary, u: Dictionary, dt: float):
	var o: Dictionary = u.rock
	a.going = false
	if float(u.way) != 0.0:
		u.u = clampf(float(u.u) + float(u.way) * dt / HOP, 0.0, 1.0)
		a.p = (u.from as Vector2).lerp(o.p, u.u)
		a.z = float(o.z) * smoothstep(0.0, 1.0, float(u.u)) + sin(PI * float(u.u)) * 7.0
		a.face = rotate_toward(a.face, (((o.p as Vector2) - u.from) * float(u.way)).angle(), dt * 14.0)
		if u.u >= 1.0:
			u.way = 0.0
			a.face = PI * rng.randf_range(0.15, 0.85)
		elif u.u <= 0.0 and float(u.way) < 0.0:
			a.z = 0.0
			a.erase("up")
			o.by = null
			a.merge({"to": a.p, "act": "", "at_t": 3.0}, true)
		return
	u.t = float(u.t) - dt
	a.head = false
	if u.t <= 0.0 or _scare(a) != Vector2.ZERO:
		u.way = -1.0

func _swim(a: Dictionary, dt: float):
	var sp: Array = w.SPEC[a.kind]
	var from := _scare(a)
	var pace := float(sp[0])
	a.run = maxf(0.0, float(a.run) - dt)
	a.wait -= dt
	if a.has("led") and w.beasts.any(func(b): return is_same(b, a.led)):          # in a line behind their mother
		var m: Dictionary = a.led
		var at: Vector2 = m.p - Vector2.from_angle(float(m.face) + 0.35 * sin(sc.t + float(a.nth))) * (9.0 + 9.0 * float(a.nth)) if int(a.nth) > 0 else m.p + Vector2.from_angle(float(m.face) + 1.9) * 20.0
		a.to = at if _swims(at, 3.0) else m.p - Vector2.from_angle(m.face) * 6.0
		pace = float(m.get("pace", pace)) * (1.6 if a.p.distance_to(a.to) > 14.0 else 1.0)
	elif from != Vector2.ZERO and a.run <= 0.0 or a.wait <= 0.0:
		var flee := from != Vector2.ZERO
		a.wait = rng.randf_range(3.0, 9.0) * (2.4 if a.kind == "capybara" else 1.0)
		for k in range(14):
			var q: Vector2 = a.p + (from.rotated(rng.randf_range(-1.2, 1.2)) if flee else Vector2.from_angle(rng.randf() * TAU)) * rng.randf_range(30.0, 130.0)
			if (flee or q.distance_to(a.den) < 260.0) and _clear(a.p, q):
				a.to = q
				if flee:
					a.run = 1.6
				break
	if a.run > 0.0:
		pace = float(sp[1])
	a["pace"] = pace
	var d: Vector2 = a.to - a.p
	a.going = d.length() > 2.0
	if a.going:
		a.p += d.normalized() * minf(d.length(), pace * dt)
		a.face = rotate_toward(a.face, d.angle(), dt * 5.0)

func _wade(a: Dictionary, dt: float):
	if a.fly > 0.0:
		w._fly(a, dt)
		return
	var from := _scare(a)
	if from != Vector2.ZERO:
		for b in w.beasts:                           # the whole flock goes up
			if b.kind == a.kind and b.fly <= 0.0 and b.p.distance_to(a.p) < 140.0:
				b.dir = from.rotated(rng.randf_range(-0.4, 0.4))
				b.fly = rng.randf_range(6.0, 9.0)
				if b.has("float"):
					b.perch = _bank(b.p)
				b.head = false
		return
	a.going = false
	a.wait -= dt
	if a.wait <= 0.0:
		a.wait = rng.randf_range(4.0, 12.0)
		a.head = rng.randf() < 0.5
		if not a.head:
			var q: Vector2 = a.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(14.0, 60.0)
			if _clear(a.p, q) if a.has("float") else range(1, 9).all(func(k): return w._ok((a.p as Vector2).lerp(q, k / 8.0), 4.0)):
				a.to = q
	var d: Vector2 = a.to - a.p
	if d.length() > 3.0 and not a.head:
		a.going = true
		var go := minf(d.length(), float(w.SPEC[a.kind][0]) * dt)
		a.p += d.normalized() * go
		a.walk += go / float(w.SPEC[a.kind][3])
		a.face = rotate_toward(a.face, d.angle(), dt * 4.0)

## Water to come down on, away from you.
func _bank(p: Vector2) -> Vector2:
	var out := _mid(pools[rng.randi() % pools.size()])
	for k in range(16):
		var q := _mid(pools[rng.randi() % pools.size()]) + Vector2(rng.randf_range(-9, 9), rng.randf_range(-9, 9))
		if q.distance_to(sc.player.p) > 260.0 and q.distance_to(p) < 900.0 and _swims(q, 4.0):
			return q
	return out

# ------------------------------------------------------------------ drawing

## Its pose when that isn't the usual one, or null.
func pose(a: Dictionary) -> Variant:
	if float(a.get("curl", 0.0)) > 0.0:
		return "_z"
	if a.has("float") and WAY.get(a.kind, "") == "swim":
		return "_swim"
	if a.kind == "capybara" and a.head and not a.going:
		return "_l"
	if a.going:
		return null
	if a.kind == "meerkat" and (a.head or a.has("up") or w.life != null and w.life.on_guard(a)):
		return "_s"
	return HEAD[a.kind] if a.head and HEAD.has(a.kind) else null
