extends RefCounted
## Asteroids: generation, orbital motion, spatial partitioning, damage,
## progressive destruction, fragmentation and loose ore physics.
##
## Resource conservation rules (tested in tests.gd):
##  * ore only moves between rock.amount, formation layers, loose chunks,
##    vehicle holds and the corporate stock; it is never created;
##  * the only source of new ore is regen(): belts slowly grow back toward
##    their original size (see the regeneration section at the end).

const CELL := 160.0
const FORMATION_NAMES := ["Colossus", "Monolith", "Leviathan Shoal", "Titan's Knuckle", "The Anvil", "Cathedral", "Old Grandfather", "Ironheart", "The Spire", "Hollow Crown"]

var g # main game node

## Ring geometry. The station (world origin) sits just inside the inner edge
## of a wide ring that circles the planet off to the side; the belt turns
## slowly past the station, so every arc of it comes round in time.
## v0.65: planet space is three times bigger to match the great exchange
## stations: the ring is three times further out and wider, and the clear
## space round your hub four times bigger.
const RING_SCALE := 9.0      # ring centre-line radius / planet "radius" from content (3.0 before v0.65)
const RING_WIDTH := 2.7      # band width / planet radius (0.9 before v0.65)
const BASE_GAP := 1200.0     # clear space between the station and the inner edge (300 before v0.65, 110 before v0.23)
const V8_RING_SCALE := 3.0
const V8_RING_WIDTH := 0.9
const V8_BASE_GAP := 300.0
const OLD_BASE_GAP := 110.0
const RING_DIR := -0.5 * PI  # direction from the station to the planet: straight up,
                              # so the station sits at the bottom of the ring, in front
                              # of the planet in the zoomed-out orbital view
const OLD_RING_DIR := 0.75 * PI  # v5 saves had the planet to the lower left
const ORBIT_REF := 10350.0   # orbit speed reference radius (1150 before v0.65: the bigger ring keeps a 20-60 min turn)
const COUNT_SCALE := 18.0    # rocks per planet relative to the content count (12 before v0.65)
const CLUSTER_ROCKS := 30    # about this many rocks per field (v0.65)
const CLUSTER_SHARE := 0.75  # share of rocks that sit in fields; the rest drift loose
var ring_cache := {}

func ring(pi: int) -> Dictionary:
	if not ring_cache.has(pi):
		var R := float(g.db.planets[pi].radius)
		var rr := R * RING_SCALE
		var w := R * RING_WIDTH
		var d := rr - w * 0.5 - BASE_GAP
		ring_cache[pi] = {"c": (Vector2.from_angle(RING_DIR) * d).round(), "r": rr, "w": w, "in": rr - w * 0.5, "out": rr + w * 0.5, "R": R}
	return ring_cache[pi]

## Angle (around the planet) of the ring arc right beside the station.
func base_angle() -> float:
	return RING_DIR + PI

## Field structures sit on the ring's centre line either side of the station,
## so the belt streams past them.
func field_spot(pi: int, k: int) -> Vector2:
	var rg := ring(pi)
	var off := (float(k / 2 + 1) * 0.07) * (1.0 if k % 2 == 0 else -1.0)
	return (rg.c + Vector2.from_angle(base_angle() + off) * float(rg["in"]) * 1.0 + Vector2.from_angle(base_angle() + off) * float(rg.w) * 0.3).round()

## A world that has not been generated yet (planets not yet reached).
func stub_world(pi: int) -> Dictionary:
	return {"rocks": [], "ore": [], "units": [], "structures": [], "done": false, "next_id": 0, "initial": 0, "planet": pi, "time": 0.0, "demand": [], "stub": true}

## Generate a reached planet's ring on demand.
func ensure(pi: int):
	var w: Dictionary = g.S.worlds[pi]
	if w.get("stub", false):
		var fresh := gen_world(pi)
		for k in fresh:
			w[k] = fresh[k]
		w.erase("stub")
		rebuild(pi)

func _init(game):
	g = game

func hardness(pi: int) -> float:
	var p: Dictionary = g.db.planets[pi]
	return float(p.hard) * (1.25 if p.env.has("hard") else 1.0)

func rock_hp(size: float, pi: int) -> float:
	return (32.0 + size * 2.7) * hardness(pi)

const ROLL := [1.0, 0.7, 0.45, 0.25, 0.08, 0.025]     # how often each rarity turns up

## Weighted resource roll: rarer minerals appear less often.
func roll_type(rng: RandomNumberGenerator, list: Array) -> int:
	return roll(rng, list, roll_weights(list))

## The weight of everything in a list, and their sum last (a new belt rolls
## thousands of times from one list).
func roll_weights(list: Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var total := 0.0
	for t in list:
		var k: float = ROLL[g.db.rarity(int(t))]
		out.append(k)
		total += k
	out.append(total)
	return out

func roll(rng: RandomNumberGenerator, list: Array, weights: PackedFloat64Array) -> int:
	var x := rng.randf() * weights[list.size()]
	for i in range(list.size()):
		x -= weights[i]
		if x <= 0:
			return int(list[i])
	return int(list[0])

## Belt type per planet (v0.23): how thick its asteroid belt is. About one
## planet in six has none at all; the starting worlds and the prison yard
## always have a normal belt or better.
const BELTS := {"none": 0.0, "sparse": 0.45, "normal": 1.0, "rich": 1.25, "dense": 1.7}
const BELT_NAMES := {"none": "No belt", "sparse": "Sparse belt", "normal": "Asteroid belt", "rich": "Rich belt", "dense": "Dense belt"}

func belt(pi: int) -> String:
	var p: Dictionary = g.db.planets[pi]
	var h := posmod(int(p.get("seed", pi)) * 7919 + pi * 104729, 100)
	var kind := "normal"
	if h < 16:
		kind = "none"
	elif h < 36:
		kind = "sparse"
	elif h < 74:
		kind = "normal"
	elif h < 90:
		kind = "rich"
	else:
		kind = "dense"
	if kind in ["none", "sparse"] and protected(pi):
		kind = "normal"
	return kind

## Worlds that must keep a belt: the first planet of each starting system,
## the prison yard, planets with formations or dense rings.
func protected(pi: int) -> bool:
	var p: Dictionary = g.db.planets[pi]
	if pi == 0 or p.env.has("dense") or int(p.env.get("formations", 0)) > 0:
		return true
	var si: int = g.db.system_of(pi)
	for o in g.base.OPTIONS:
		if int(o.si) == si:
			var first := -1
			for j in range(g.db.planets.size()):
				if g.db.system_of(j) == si:
					first = j
					break
			if first == pi:
				return true
	if g.get("law") != null and pi == g.universe.station_planet(g.law.PRISON_SYSTEM):
		return true
	return false

func belt_name(pi: int) -> String:
	return BELT_NAMES[belt(pi)]

func gen_world(pi: int) -> Dictionary:
	var p: Dictionary = g.db.planets[pi]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.seed)
	var w := {"rocks": [], "ore": [], "units": [], "structures": [], "done": false, "next_id": 0, "initial": 0, "planet": pi, "time": 0.0, "demand": []}
	var bk := belt(pi)
	var count := int(float(p.count) * COUNT_SCALE * float(BELTS[bk]))
	if g.get("regions") != null:
		count = int(count * float(g.regions.of_planet(pi).rocks))   # the Crucible packs its belts
	var dense: bool = p.env.has("dense")
	if bk == "none":
		w["no_belt"] = true
	var ring_g := ring(pi)
	var c: Vector2 = ring_g.c
	var rin: float = ring_g["in"]
	var rout: float = ring_g.out
	# v0.65: the band is wide, so most rocks bunch into fields with quiet
	# lanes of open space between them
	var fields: Array = []
	for f in range(maxi(1, count / CLUSTER_ROCKS)):
		var fr := lerpf(rin + (rout - rin) * 0.12, rout - (rout - rin) * 0.12, rng.randf())
		fields.append([c + Vector2.from_angle(rng.randf() * TAU) * fr, (rout - rin) * rng.randf_range(0.05, 0.11)])
	var weights := roll_weights(p.resources)
	for j in range(count):
		var pos: Vector2 = c + Vector2.from_angle(rng.randf() * TAU) * sqrt(lerpf(rin * rin, rout * rout, rng.randf()))
		if rng.randf() < CLUSTER_SHARE:
			var fd: Array = fields[rng.randi() % fields.size()]
			pos = (fd[0] as Vector2) + Vector2.from_angle(rng.randf() * TAU) * float(fd[1]) * sqrt(rng.randf())
			var rel := pos - c
			pos = c + rel.normalized() * clampf(rel.length(), rin, rout)
		var size := float(rng.randi_range(14, 40) + (24 if rng.randf() < 0.13 else 0))
		if dense:
			size = size * 0.75
			# gas giant belts gather into a bright ring band
			pos = c + Vector2.from_angle(rng.randf() * TAU) * float(ring_g.r) * rng.randf_range(0.9, 1.1)
		if p.type == "desert":
			size *= 1.15
		var t := roll(rng, p.resources, weights)
		var sec := -1
		if rng.randf() < 0.3:
			sec = roll(rng, p.resources, weights)
			if sec == t:
				sec = -1
		var amount := roundi(size / 3.0 + 4) * (2 if dense else 1)
		if p.env.has("hard"):
			amount = roundi(amount * 1.2)
		add_rock(w, pos, size, t, sec, amount, pi, rng, rng.randf() < (0.08 if bk == "rich" else 0.045))
	# abandoned industrial territory: a collapsed company stripped part of the belt
	var dep := float(p.get("depleted", 0.0))
	if dep > 0.0:
		for j in range(w.rocks.size() - 1, -1, -1):
			if rng.randf() < dep:
				w.rocks.remove_at(j)
	# unique formations: peaceful boss encounters
	var nform := 0 if bk == "none" else 1 + int(p.env.get("formations", 0))
	for f in range(nform):
		var ang := rng.randf() * TAU
		var fsize := 80.0 + minf(80.0, pi * 3.5) + rng.randf() * 20.0
		var types: Array = p.resources.duplicate()
		types.sort_custom(func(a, b): return g.db.rarity(int(a)) < g.db.rarity(int(b)))
		var layers: Array = []
		var nl := 3 + (1 if pi >= 4 else 0)
		for li in range(nl):
			var lt := int(types[mini(types.size() - 1, roundi(float(li) / (nl - 1) * (types.size() - 1)))])
			var lam := roundi(fsize * (1.4 - li * 0.15))
			layers.append({"type": lt, "amount": lam, "hp": rock_hp(fsize, pi) * (4.0 + li * 1.5)})
		var first: Dictionary = layers.pop_front()
		var r := add_rock(w, c + Vector2.from_angle(ang) * float(ring_g.r), fsize, int(first.type), -1, int(first.amount), pi, rng, true)
		r.hp = first.hp
		r.max = first.hp
		r["layers"] = layers
		r["name"] = FORMATION_NAMES[(pi + f * 3) % FORMATION_NAMES.size()]
		r["spin_w"] = 0.02
	w.initial = remaining(w)
	# planetary demand: two imports this planet pays more for
	for i in range(2):
		w.demand.append(int(p.resources[rng.randi_range(0, p.resources.size() - 1)]))
	return w

func add_rock(w: Dictionary, pos: Vector2, size: float, t: int, sec: int, amount: int, pi: int, rng: RandomNumberGenerator, rare: bool) -> Dictionary:
	var hp := rock_hp(size, pi)
	var id := int(w.next_id)
	w.next_id = id + 1
	var r := {"id": id, "p": pos, "size": size, "hp": hp, "max": hp, "type": t, "sec": sec, "amount": amount, "a0": amount, "chip": 0.0,
		"spin": rng.randf() * TAU, "spin_w": rng.randf_range(0.04, 0.5) * (1.0 if rng.randf() < 0.5 else -1.0) * (24.0 / maxf(14.0, size)),
		"speed": rng.randf_range(14, 23), "rare": rare, "shape": rng.randi_range(0, 7), "drift": Vector2.ZERO}
	w.rocks.append(r)
	ver += 1
	rock_ver += 1
	return r

## Total ore still on a world (rocks, formation layers, loose chunks).
func remaining(w: Dictionary) -> int:
	var n := 0
	for r in w.rocks:
		n += int(r.amount)
		for l in r.get("layers", []):
			n += int(l.amount)
	for o in w.ore:
		n += int(o.n)
	return n

## Is more than this much ore left? Asked of every open world once a second, and
## the first few dozen rocks nearly always settle it.
func more_than(w: Dictionary, much: float) -> bool:
	var n := 0
	for r in w.rocks:
		n += int(r.amount)
		for l in r.get("layers", []):
			n += int(l.amount)
		if n > much:
			return true
	for o in w.ore:
		n += int(o.n)
	return n > much

var clear_memo := {}

## How built-up a planet looks (0..1): a fixed default per planet, not tied
## to mining (v0.71). Capitals are busy worlds with city lights and
## traffic lanes; other planets get a seeded quieter look.
func development(wi: int) -> float:
	if wi < 0 or wi >= g.db.planets.size():
		return 0.0
	var si: int = g.db.system_of(wi)
	if g.db.capital_planet(si) == wi:
		return 0.85
	var h := int(g.db.planets[wi].get("seed", wi * 7919)) * 2654435761
	return 0.1 + float(posmod(h, 1000)) / 1000.0 * 0.45

func clearance(wi: int) -> float:
	var w: Dictionary = g.S.worlds[wi]
	if w.get("stub", false):
		return 0.0
	if w.done:
		return 1.0
	# the HUD, minimap, ring art and regrowth all ask every frame: count the
	# ore four times a second (re-counted at once if rocks or ore come or go).
	# Counting walks every rock, a third of a millisecond with a thousand;
	# mining between counts moves the figure by a fraction of a percent.
	# (by the clock, not the frame: on foot, space only steps 10 times a second)
	var key := Vector4i(Time.get_ticks_msec() >> 8, w.rocks.size(), w.ore.size(), ver)
	var m: Array = clear_memo.get(wi, [])
	if not g.smoke and not m.is_empty() and m[0] == key:
		return m[1]
	var init := maxf(1.0, float(w.get("initial", 1)))
	var c := clampf(1.0 - float(remaining(w)) / init, 0.0, 1.0)
	clear_memo[wi] = [key, c]
	return c

## Differential orbital motion. Inner rocks orbit faster (v ~ 1/sqrt(r)).
##
## A belt has a thousand rocks and more, and they crawl (14-23 units a second),
## so only those near you or on screen move every frame. The rest are split
## into STRIPES groups that take turns, each moved by all the time since its
## last turn. Turning is exact however long the step is, so they end up where
## they would have. The spatial grid is put together from the same turns
## (rebuild()). A belt you are not at has nothing near: each of its rocks moves
## every STRIPES steps of the galaxy (galaxy_sim.gd).
const STRIPES := 8
const NEAR_R := 1000.0       # rocks this close to you always move every frame

func orbit(w: Dictionary, dt: float):
	w.time = float(w.get("time", 0.0)) + dt
	var here: bool = is_same(w, g.S.worlds[int(g.S.current)])
	var o: Dictionary = w_orbits.get(int(w.planet), {})
	if o.is_empty() or not is_same(o.src, w.rocks):
		o = {"src": w.rocks, "here": here, "sets": [], "near": [], "lag": [], "turn": 0, "ver": -1, "n": 0, "next": {}}      # another save's belt, or the first time
		w_orbits[int(w.planet)] = o
	elif o.here != here or o.ver != rock_ver or o.n != w.rocks.size():
		# rocks came or went, or you did: everyone up to date, then new groups
		for k in range(o.sets.size()):
			_move(w, o.sets[k], o.lag[k])
		o.sets = []
		o.here = here
	if o.sets.is_empty():
		o.ver = rock_ver
		o.n = w.rocks.size()
		o.turn = 0
		o.next = {}
		o.near = []
		o.lag = []
		for k in range(STRIPES):
			o.sets.append([])
			o.near.append([])
			o.lag.append(0.0)
		for i in range(w.rocks.size()):
			o.sets[i * STRIPES / w.rocks.size()].append(w.rocks[i])
		if here:
			for k in range(STRIPES):
				_sort_near(o, k, o.sets[k])
	for k in range(STRIPES):
		o.lag[k] = float(o.lag[k]) + dt
		if not o.near[k].is_empty():
			_move(w, o.near[k], dt)
	_turn(w, o, here)
	if not here and not w.units.is_empty():
		_turn(w, o, false)            # a fleet works there: twice as often

func _turn(w: Dictionary, o: Dictionary, here: bool):
	var t := int(o.turn)
	_move(w, o.sets[t], o.lag[t])
	o.lag[t] = 0.0
	# this group's place in the next grid
	var next: Dictionary = o.next
	var all: Array = o.sets[t] + o.near[t]
	for r in all:
		var c := Vector2i(floori(r.p.x / CELL), floori(r.p.y / CELL))
		if next.has(c):
			next[c].append(r)
		else:
			next[c] = [r]
	if here:
		_sort_near(o, t, all)
	o.turn = (t + 1) % STRIPES
	if o.turn == 0:
		var c := rt(int(w.planet))
		if _fresh(c, w):
			c.grid = next
		o.next = {}

var w_orbits := {}            # planet -> how its rocks take turns (never saved)

## Splits a group's rocks into those near you or on screen and the rest.
func _sort_near(o: Dictionary, k: int, all: Array):
	var near: Array = []
	var far: Array = []
	var p: Vector2 = g.S.player
	var see := Rect2()
	if g.get("drawer") != null and not (g.get("scenes") != null and g.scenes.in_mode()):
		see = (g.drawer.view as Rect2).grow(250.0)
	for r in all:
		if see.has_point(r.p) or p.distance_squared_to(r.p) < NEAR_R * NEAR_R:
			near.append(r)
		else:
			far.append(r)
	o.near[k] = near
	o.sets[k] = far

func _move(w: Dictionary, list: Array, dt: float):
	if dt <= 0.0:
		return
	var anomalous: bool = g.db.planets[int(w.planet)].type == "anomalous"
	var c: Vector2 = ring(int(w.planet)).c
	for r in list:
		var q: Vector2 = r.p - c
		var dist := maxf(200.0, q.length())
		var v := float(r.speed) * sqrt(ORBIT_REF / dist)
		q = q.rotated(v * dt / dist)
		var drift: Vector2 = r.get("drift", Vector2.ZERO)
		if drift.length_squared() > 0.25:
			q += drift * dt
			r.drift = drift * exp(-1.1 * dt)
		if anomalous:
			q += q.normalized() * sin(float(w.time) * 0.3 + int(r.id)) * 3.0 * dt
		r.p = c + q
		r.spin = fposmod(float(r.spin) + float(r.get("spin_w", 0.1)) * dt, TAU)

func rt(wi: int) -> Dictionary:
	while g.rt.size() <= wi:
		g.rt.append({"grid": {}, "by_id": {}, "ore_grid": {}, "claims": {}, "ore_claims": {}})
	return g.rt[wi]

func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.y / CELL))

## Bumped whenever a rock or loose ore is added, so a lazy rebuild never
## misses one (removals change the array sizes).
var ver := 0
var rock_ver := 0             # the same for rocks alone

## Is every rock of the belt in this grid, and no other?
func _fresh(c: Dictionary, w: Dictionary) -> bool:
	return c.get("sig") == Vector2i(w.rocks.size(), rock_ver) and is_same(c.get("src"), w.rocks)

## Rebuilds the spatial grids. lazy (the per-step calls): when nothing was
## added or removed the rocks' grid is left to orbit(), which puts a new one
## together a group at a time, and at your own belt loose ore is sorted every
## other frame. Rocks drift a few pixels in between and queries re-check true
## distances, so a grid a little old finds the same rocks.
func rebuild(wi: int, lazy := false):
	var c := rt(wi)
	var w: Dictionary = g.S.worlds[wi]
	var same: bool = lazy and _fresh(c, w)
	var ore := Vector2i(w.ore.size(), ver)
	if same and c.get("ore_sig") == ore and wi == int(g.S.current) and Engine.get_process_frames() % 2 == 1:
		return
	c.ore_sig = ore
	var og := {}
	for o in w.ore:
		var k := cell(o.p)
		if og.has(k):
			og[k].append(o)
		else:
			og[k] = [o]
	c.ore_grid = og
	if same:
		return
	c.sig = Vector2i(w.rocks.size(), rock_ver)
	c.src = w.rocks
	var grid := {}
	var by_id := {}
	for r in w.rocks:
		var k := Vector2i(floori(r.p.x / CELL), floori(r.p.y / CELL))
		if grid.has(k):
			grid[k].append(r)
		else:
			grid[k] = [r]
		by_id[int(r.id)] = r
	c.grid = grid
	c.by_id = by_id

## The rocks whose cells touch a rectangle (a screenful), or null when that is
## so much of the belt that going through all of it is quicker.
func in_view(wi: int, view: Rect2):
	var c := rt(wi)
	if not _fresh(c, g.S.worlds[wi]):
		return null
	var a := cell(view.position - Vector2(EDGE, EDGE))
	var b := cell(view.end + Vector2(EDGE, EDGE))
	var grid: Dictionary = c.grid
	if (b.x - a.x + 1) * (b.y - a.y + 1) > mini(400, grid.size()):
		return null
	var out: Array = []
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var l = grid.get(Vector2i(x, y))
			if l != null:
				out.append_array(l)
	return out

const EDGE := 260.0           # the biggest rock at the edge of a view (1.3 of its size), and its drift

## Rocks whose centres lie within `radius` (+ their own size) of pos.
func query(wi: int, pos: Vector2, radius: float, ore := false) -> Array:
	var c := rt(wi)
	var grid: Dictionary = c.ore_grid if ore else c.grid
	var out: Array = []
	var reach := radius + (0.0 if ore else 200.0)
	var a := cell(pos - Vector2(reach, reach))
	var b := cell(pos + Vector2(reach, reach))
	var r2 := radius * radius
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			var k := Vector2i(x, y)
			if not grid.has(k):
				continue
			for r in grid[k]:
				var lim := radius if ore else radius + float(r.size)
				if pos.distance_squared_to(r.p) <= lim * lim:
					out.append(r)
	return out

func nearest(wi: int, pos: Vector2, radius: float, filter := Callable(), ore := false) -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	for r in query(wi, pos, radius, ore):
		if filter.is_valid() and not filter.call(r):
			continue
		var d := pos.distance_squared_to(r.p) - (0.0 if ore else float(r.size) * float(r.size))
		if d < bd:
			bd = d
			best = r
	return best

func by_id(wi: int, id: int) -> Dictionary:
	return rt(wi).by_id.get(id, {})

## Apply mining damage. flags: 1 = ignores hardness/formation armour,
## 2 = double damage against formations. src = who is mining (for effects).
## How much of a cut gets through: a formation shrugs off a light laser.
func toughness(r: Dictionary, flags: int) -> float:
	if not r.has("layers"):
		return 1.0
	var mult := 1.0 if flags & 1 else 0.3
	if flags & 2:
		mult *= 2.0
	if g.has_plan("resonance"):
		mult *= 2.0
	return mult * (1.0 + g.fmod("formation_dmg"))

func damage(wi: int, r: Dictionary, amt: float, from: Vector2, vis: bool, flags := 0, by_player := false):
	if float(r.hp) <= 0 or amt <= 0:
		return
	amt *= toughness(r, flags)
	if by_player:
		g.crack.worked(r, amt)
	r.hp = float(r.hp) - amt
	r["hit"] = 0.12
	var a0 := float(r.get("a0", r.amount))
	var ratio := 0.5 if g.has_plan("fracture") else 0.35
	r.chip = float(r.get("chip", 0.0)) + amt / maxf(1.0, float(r.max)) * a0 * ratio
	var batch := maxf(1.0, ceilf(a0 / 10.0))
	var w: Dictionary = g.S.worlds[wi]
	while float(r.chip) >= batch and int(r.amount) > batch:
		r.chip = float(r.chip) - batch
		var n := int(batch)
		r.amount = int(r.amount) - n
		var dir = (from - r.p).normalized() if from != r.p else Vector2.RIGHT
		dir = dir.rotated(randf_range(-0.9, 0.9))
		spawn_ore(w, r.p + dir * float(r.size) * 0.9, pick_type(r), n, dir * randf_range(25, 60))
		if vis:
			g.fx_debris(r.p + dir * float(r.size) * 0.8, dir, int(r.type), 2)
	# beam-hit dust; flag 4 = splash with no beam on this rock (an excavator's
	# neighbours), which shouldn't look like it is being lasered
	if vis and not (flags & 4) and randf() < 0.25:
		g.fx_debris(r.p + (from - r.p).normalized() * float(r.size) * 0.85, (from - r.p).normalized(), int(r.type), 1)
	if float(r.hp) <= 0:
		if r.has("layers") and not r.layers.is_empty():
			peel(wi, r, from, vis, by_player)
		else:
			shatter(wi, r, from, vis, by_player)

func pick_type(r: Dictionary) -> int:
	if int(r.get("sec", -1)) >= 0 and randf() < 0.25:
		return int(r.sec)
	return int(r.type)

## A formation loses its outer layer: ore bursts out, shell fragments break
## away and the next mineral layer is exposed.
func peel(wi: int, r: Dictionary, from: Vector2, vis: bool, by_player := false):
	var w: Dictionary = g.S.worlds[wi]
	var amount := int(r.amount)
	var clean: bool = by_player and g.crack.clean(r)
	if by_player:
		g.crack.ended(r, "clean" if clean else "rough")
	var frag_total := 0 if clean else int(amount * 0.6)
	var loose := amount - frag_total
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()  # from the global sequence, so seeded test runs repeat
	for i in range(3):
		var n := frag_total / 3 + (frag_total % 3 if i == 0 else 0)
		if n <= 0:
			continue
		var ang := rng.randf() * TAU
		var size := float(r.size) * 0.28
		var f := add_rock(w, r.p + Vector2.from_angle(ang) * float(r.size) * 0.9, size, int(r.type), -1, n, int(w.planet), rng, false)
		f.drift = Vector2.from_angle(ang) * rng.randf_range(30, 60)
	var from_n: int = w.ore.size()
	burst(w, r.p, int(r.type), loose, float(r.size))
	if clean:
		for i in range(from_n, w.ore.size()):
			w.ore[i]["c"] = int(w.ore[i].n)
	r.size = float(r.size) * 0.84
	var next: Dictionary = r.layers.pop_front()
	r.type = int(next.type)
	r.amount = int(next.amount)
	r.a0 = int(next.amount)
	r.hp = float(next.hp)
	r.max = float(next.hp)
	r.chip = 0.0
	if vis:
		g.fx_explosion(r.p, float(r.size) * 1.2, int(r.type), true)
		g.shake(9.0)
		g.audio.play("break_big", r.p)
		g.mfx.fracture(r.p, float(r.size), g.res_color(int(r.type)), false)
	g.notify(str(r.get("name", "Formation")) + ": layer breached, " + g.db.res(int(r.type)).name + " exposed", g.db.rarity_color(g.db.rarity(int(r.type))))
	g.progress.discover(int(r.type), r.p)

func burst(w: Dictionary, p: Vector2, t: int, amount: int, spread: float):
	var pieces := mini(8, maxi(1, amount))
	var left := amount
	for j in range(pieces):
		var n := ceili(float(left) / (pieces - j))
		left -= n
		if n > 0:
			var dir := Vector2.from_angle(j * TAU / pieces + randf() * 0.4)
			spawn_ore(w, p + dir * spread * 0.6, t, n, dir * randf_range(20, 55))

## Break a rock into fragments and loose ore, conserving its full amount
## (and a little more with the Oruun's cutter).
func shatter(wi: int, r: Dictionary, from: Vector2, vis: bool, by_player := false):
	var w: Dictionary = g.S.worlds[wi]
	w.rocks.erase(r)
	rt(wi).by_id.erase(int(r.id))
	g.S.stats.rocks = int(g.S.stats.get("rocks", 0)) + 1
	if by_player:
		g.factions.on_player_break(wi, r.p)
	if r.has("layers"):
		g.S.stats.formations = int(g.S.stats.get("formations", 0)) + 1
		g.notify(str(r.get("name", "Formation")) + " has been broken apart!", Color("#ffd27a"))
		g.progress.unlock_achievement("formation")
	var amount := int(r.amount)
	if by_player and not r.has("frag"):
		amount = g.kith.ore(amount)      # the resonance cutter: ore falls out whole
	var size := float(r.size)
	var nfrag := 0
	var clean: bool = by_player and g.crack.clean(r)
	var mine: bool = by_player and int(r.id) in [g.ship.target_id, g.crack.rid]
	if by_player and g.crack.big(r):
		g.crack.ended(r, "clean" if clean else "rough")
		g.odd.broke(r, "clean" if clean else "rough")
	if clean:
		cleave(w, r)
	elif size >= 20.0 and amount >= 6:
		nfrag = 2 + (1 if size >= 34.0 else 0)
		if g.db.planets[int(w.planet)].env.has("shatter"):
			nfrag += 1
		if by_player and g.has_plan("resonance"):
			nfrag += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()  # from the global sequence, so seeded test runs repeat
	if nfrag > 0:
		var frag_total := int(amount * 0.6)
		var loose := amount - frag_total
		var base_n := frag_total / nfrag
		for i in range(nfrag):
			var n := base_n + (frag_total - base_n * nfrag if i == 0 else 0)
			var ang = (from - r.p).angle() + PI + rng.randf_range(-1.6, 1.6) if from != r.p else rng.randf() * TAU
			var fsize := maxf(8.0, size * sqrt(0.7 / nfrag) * rng.randf_range(0.85, 1.15))
			var f := add_rock(w, r.p + Vector2.from_angle(ang) * size * 0.45, fsize, int(r.type), int(r.get("sec", -1)), n, int(w.planet), rng, false)
			f.drift = Vector2.from_angle(ang) * rng.randf_range(22, 50)
			f["frag"] = true
		burst(w, r.p, pick_type(r), loose, size)
	elif not clean:
		burst(w, r.p, pick_type(r), amount, size)
	if r.rare:
		g.progress.rare_core(w, r, vis)
	if vis:
		g.fx_explosion(r.p, size, int(r.type), true)
		g.shake(clampf(size / 14.0, 0.5, 10.0))
		g.audio.play("break_big" if size > 34 else "break", r.p)
		if mine:
			g.mfx.fracture(r.p, size, g.res_color(int(r.type)), true)
			if clean:
				g.mfx.split(r)
	if by_player:
		g.progress.mastery_xp(size * (0.5 if clean else 0.25))

## A clean break (flight/fracture.gd): the whole rock comes apart in big loose
## pieces, its second mineral by itself, and none of it needs cutting again.
func cleave(w: Dictionary, r: Dictionary):
	var amount := int(r.amount)
	var sec := int(r.get("sec", -1))
	var second := roundi(amount * 0.25) if sec >= 0 else 0
	var from: int = w.ore.size()
	burst(w, r.p, int(r.type), amount - second, float(r.size) * 0.7)
	if second > 0:
		burst(w, r.p, sec, second, float(r.size) * 0.35)
	for i in range(from, w.ore.size()):
		w.ore[i]["c"] = int(w.ore[i].n)      # clean ore: worth more by the unit (industry.gd clean_price)

## A rock that got too hot: a share of its ore (this layer's, in a formation) is
## destroyed and the rest thrown out. Returns what was lost.
func blow_up(wi: int, r: Dictionary, share: float) -> int:
	var lost := int(int(r.amount) * share)
	r.amount = int(r.amount) - lost
	r.a0 = r.amount
	g.crack.ended(r, "blown")
	g.odd.broke(r, "blown")
	var at: Vector2 = r.p
	var size := float(r.size)
	var col: Color = g.res_color(int(r.type))
	r.hp = 0.0
	if r.has("layers") and not r.layers.is_empty():
		peel(wi, r, g.S.player, true)
	else:
		r["frag"] = true              # nothing clean about it
		shatter(wi, r, g.S.player, true, true)
	g.mfx.blowout(at, size, col)
	return lost

func spawn_ore(w: Dictionary, p: Vector2, t: int, n: int, v: Vector2):
	if n <= 0:
		return
	w.ore.append({"p": p, "v": v, "type": t, "n": n})
	ver += 1
	var f: Dictionary = g.industry.flow_of(int(w.get("planet", 0)))
	f.mined = float(f.mined) + n

## Loose ore: drift with damping, merge when the field gets crowded.
func step_ore(w: Dictionary, dt: float):
	var damp := exp(-1.4 * dt)
	for o in w.ore:
		var v: Vector2 = o.get("v", Vector2.ZERO)
		if v.length_squared() > 0.01:
			o.p = o.p + v * dt
			o.v = v * damp
	if w.ore.size() > 700:
		merge_ore(w)

func merge_ore(w: Dictionary):
	var buckets := {}
	var kept: Array = []
	for o in w.ore:
		var k := Vector3i(floori(o.p.x / 40.0), floori(o.p.y / 40.0), int(o.type))
		if buckets.has(k):
			buckets[k].n = int(buckets[k].n) + int(o.n)
			if o.has("c"):
				buckets[k]["c"] = int(buckets[k].get("c", 0)) + int(o.c)
			o.n = 0
		else:
			buckets[k] = o
			kept.append(o)
	w.ore = kept

## ---- Station relocation ---------------------------------------------------
## Moving the station along the ring is done by turning the belt instead: the
## richest remaining arc is brought round to just upstream of the station.
## Ore is only moved, never created. Returns the angle turned (0 if none).
const RELOCATE_BINS := 48
func best_arc(wi: int) -> float:
	var w: Dictionary = g.S.worlds[wi]
	var c: Vector2 = ring(wi).c
	var bins: Array = []
	bins.resize(RELOCATE_BINS)
	bins.fill(0.0)
	for r in w.rocks:
		var a := fposmod((r.p - c).angle(), TAU)
		var n := float(r.amount)
		for l in r.get("layers", []):
			n += float(l.amount)
		bins[int(a / TAU * RELOCATE_BINS) % RELOCATE_BINS] += n
	var best := 0
	var bv := -1.0
	for i in range(RELOCATE_BINS):
		# score an arc with its neighbours so a single rock does not win
		var v: float = bins[i] + 0.5 * (bins[(i + 1) % RELOCATE_BINS] + bins[(i - 1 + RELOCATE_BINS) % RELOCATE_BINS])
		if v > bv:
			bv = v
			best = i
	return (best + 0.5) * TAU / RELOCATE_BINS

## Ore within `reach` of the station: what the operation can work right now.
func local_ore(wi: int, reach := 1800.0) -> int:
	var n := 0
	for r in g.S.worlds[wi].rocks:
		if r.p.length() < reach:
			n += int(r.amount)
	return n

func relocate(wi: int) -> float:
	var w: Dictionary = g.S.worlds[wi]
	var c: Vector2 = ring(wi).c
	var turn := wrapf(base_angle() - 0.12 - best_arc(wi), -PI, PI)
	if absf(turn) < 0.05:
		return 0.0
	for r in w.rocks:
		r.p = c + (r.p - c).rotated(turn)
	for o in w.ore:
		o.p = c + (o.p - c).rotated(turn)
	rebuild(wi)
	return turn

# ----------------------------------------------------------- regeneration

## Belts slowly grow back. Whatever took the ore (you, your drones, offline
## extraction, or NPC mining teams), the ring drifts back toward its original
## size: fresh asteroids wander in from the planet's wider debris field,
## favouring the emptiest arcs. Growth is proportional to what is missing, so
## a stripped arc refills fastest and a lightly mined one barely changes.
## Formations and rare cores never come back, so the first clearing stays the
## big payoff. Ore enters only here; every other path conserves it.
##
## Pace: half of the missing ore returns in REGEN_HALF_LIFE of game time
## (about 7% an hour, 40% over a full 8-hour away cap). A session's mining
## still shows the next day, but no orbit stays empty for good.
##
## NPC miners: remove ore any normal way (damage(), save.extract(), editing
## rock amounts); regen() measures remaining() against the original belt and
## refills whatever is missing. regrowth_per_hour() gives the current rate.
const REGEN_CAP := 0.9                   # grows back to this share of the original belt
const REGEN_HALF_LIFE := 10.0 * 3600.0   # seconds for half the missing ore to return
const REGEN_BINS := 24                   # arcs compared when placing new rocks
const REGEN_NOTE_AT := 0.5               # clearance before the "drifting back" note

func _regen_target(w: Dictionary) -> float:
	if w.get("stub", false) or w.get("no_belt", false):
		return 0.0
	return float(w.get("initial", 0)) * REGEN_CAP

## Ore per hour currently drifting back into a world's ring.
func regrowth_per_hour(wi: int) -> float:
	var w: Dictionary = g.S.worlds[wi]
	var miss := _regen_target(w) - float(remaining(w))
	if miss <= 0.0:
		return 0.0
	return miss * (1.0 - exp(-3600.0 * log(2.0) / REGEN_HALF_LIFE))

## Grow a world's belt back by dt seconds of game time (any dt: a frame, a
## batched off-screen step, or a whole away period). Returns ore added.
func regen(wi: int, dt: float) -> int:
	var w: Dictionary = g.S.worlds[wi]
	var target := _regen_target(w)
	if target <= 0.0 or dt <= 0.0:
		return 0
	var have := float(remaining(w))
	if have >= target:
		w.regen_acc = 0.0
		return 0
	w.regen_acc = float(w.get("regen_acc", 0.0)) + (target - have) * (1.0 - exp(-dt * log(2.0) / REGEN_HALF_LIFE))
	if float(w.regen_acc) < 6.0:
		return 0
	var rg: Dictionary = ring(wi)
	var p: Dictionary = g.db.planets[wi]
	var dense: bool = p.env.has("dense")
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()  # from the global sequence, so seeded test runs repeat
	# ore per arc, so new rocks go where the belt is thinnest
	var c: Vector2 = rg.c
	var bins: Array = []
	bins.resize(REGEN_BINS)
	bins.fill(0.0)
	for r in w.rocks:
		bins[int(fposmod((r.p - c).angle(), TAU) / TAU * REGEN_BINS) % REGEN_BINS] += float(r.amount)
	var here := wi == int(g.S.current)
	var added := 0
	while float(w.regen_acc) >= 6.0 and have < target:
		var size := float(rng.randi_range(14, 32))
		if dense:
			size *= 0.75
		if p.type == "desert":
			size *= 1.15
		var amount := roundi(size / 3.0 + 4) * (2 if dense else 1)
		if p.env.has("hard"):
			amount = roundi(amount * 1.2)
		var t := roll_type(rng, p.resources)
		var sec := -1
		if rng.randf() < 0.3:
			sec = roll_type(rng, p.resources)
			if sec == t:
				sec = -1
		var pos := Vector2.ZERO
		for attempt in range(4):
			# the thinnest of three random arcs
			var b := rng.randi() % REGEN_BINS
			for k in range(2):
				var o := rng.randi() % REGEN_BINS
				if float(bins[o]) < float(bins[b]):
					b = o
			var ang := (float(b) + rng.randf()) * TAU / REGEN_BINS
			var rad := sqrt(lerpf(float(rg["in"]) * float(rg["in"]), float(rg.out) * float(rg.out), rng.randf()))
			if dense:
				rad = float(rg.r) * rng.randf_range(0.9, 1.1)
			pos = c + Vector2.from_angle(ang) * rad
			# don't pop a rock into view right beside the player
			if not here or pos.distance_to(g.S.player) > 1400.0:
				bins[b] = float(bins[b]) + amount
				break
		add_rock(w, pos, size, t, sec, amount, wi, rng, false)
		w.regen_acc = float(w.regen_acc) - amount
		have += amount
		added += amount
	if added > 0:
		if here and not w.get("regen_noted", false) and clearance(wi) >= REGEN_NOTE_AT:
			w.regen_noted = true
			g.notify("Fresh asteroids are drifting back into %s's ring" % p.name, Color("#9fd0ff"))
		if g.rt.size() > wi:
			rebuild(wi)
	return added
