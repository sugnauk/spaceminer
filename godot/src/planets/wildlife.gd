extends RefCounted
## Wildlife: living scenery for planet sites and capitals. Herds graze and
## wander near their home ground and bolt from you, from shots and from
## explosions; birds peck about, take off when you come close, circle and
## land again; moths, glow moths and jellies drift over the flowers; fish
## swim the streams; cats walk the capitals. Which animals live where is the
## biome's (biomes.gd: herds, birds, air, fish).
##
## Out in the wild they are game too: hunting.gd gives them health, a temper
## and a body to search. Nothing here blocks anyone's way or touches a save.
## Own random numbers. Only what is near the view moves, and reduced motion
## leaves out what flies and drifts.
##
## Where they live and the hours they keep: homes.gd.
##
## The small peaceful ones of each country and city: quiet_life.gd.
##
## Models: art/voxel/pipeline/fauna.py, small_animals.py: vx_an_<name> standing, _e head down, _r lying,
## _w0.._w3 walking or flapping, _g gliding, _d dead.

const Gen := preload("res://src/planets/surface_gen.gd")
const Lively := preload("res://src/art/lively.gd")
const Hunting := preload("res://src/planets/hunting.gd")
const HerdLife := preload("res://src/planets/herd_life.gd")
const Homes := preload("res://src/planets/homes.gd")
const Quiet := preload("res://src/planets/quiet_life.gd")
const T := 24.0
## walk and run speed (world units a second), how close you get before it
## bolts, world units a walk frame, shadow radius, hop height, body radius
const SPEC := {
	"antler": [20.0, 135.0, 135.0, 6.5, 13.0, 0.0, 8.0], "loper": [24.0, 150.0, 140.0, 8.0, 14.0, 0.0, 8.0], "woolback": [13.0, 70.0, 70.0, 5.0, 17.0, 0.0, 11.0],
	"tapir": [15.0, 95.0, 95.0, 5.0, 14.0, 0.0, 9.0], "hopper": [26.0, 125.0, 95.0, 5.0, 6.0, 6.0, 4.0], "lizard": [22.0, 115.0, 75.0, 3.5, 6.0, 0.0, 4.0],
	"crab": [16.0, 80.0, 70.0, 3.0, 6.0, 0.0, 4.0], "beetle": [12.0, 55.0, 55.0, 3.0, 8.0, 0.0, 5.0], "snail": [4.0, 6.0, 20.0, 2.0, 7.0, 0.0, 4.0],
	"frog": [20.0, 95.0, 65.0, 5.0, 5.0, 9.0, 3.0], "waddler": [11.0, 34.0, 50.0, 3.0, 7.0, 0.0, 4.0], "cat": [22.0, 110.0, 24.0, 4.0, 6.0, 0.0, 4.0],
	"fox": [26.0, 148.0, 125.0, 4.4, 9.0, 0.0, 5.0], "dog": [27.0, 125.0, 30.0, 5.0, 8.0, 0.0, 5.0], "rat": [30.0, 140.0, 62.0, 2.5, 4.0, 0.0, 3.0],
	"stalker": [26.0, 142.0, 0.0, 7.0, 13.0, 0.0, 8.0], "ravager": [18.0, 116.0, 0.0, 7.0, 20.0, 0.0, 13.0],
	"burrower": [16.0, 118.0, 0.0, 6.0, 17.0, 0.0, 12.0], "rimeclaw": [20.0, 120.0, 0.0, 8.0, 19.0, 0.0, 13.0], "mirejaw": [14.0, 106.0, 0.0, 7.0, 18.0, 0.0, 12.0],
	"razorwing": [60.0, 160.0, 0.0, 9.0, 24.0, 0.0, 12.0],
	"bird": [9.0, 9.0, 72.0, 2.5, 5.4, 0.0, 3.0],
	"raccoon": [19.0, 92.0, 52.0, 4.2, 7.0, 0.0, 4.0], "squirrel": [34.0, 130.0, 68.0, 3.6, 4.5, 3.0, 3.0], "hedgehog": [9.0, 14.0, 56.0, 1.8, 5.0, 0.0, 3.0],
	"meerkat": [24.0, 125.0, 105.0, 3.2, 4.5, 0.0, 3.0], "tortoise": [4.0, 4.0, 46.0, 2.2, 8.0, 0.0, 5.0], "ibex": [20.0, 135.0, 125.0, 6.0, 12.0, 0.0, 7.0],
	"monkey": [22.0, 118.0, 92.0, 4.6, 7.0, 0.0, 4.0], "turtle": [6.0, 11.0, 40.0, 4.0, 11.0, 0.0, 7.0], "pangolin": [11.0, 20.0, 66.0, 3.4, 9.0, 0.0, 5.0],
	"salamander": [13.0, 62.0, 52.0, 3.6, 7.0, 0.0, 4.0], "pillbug": [8.0, 12.0, 52.0, 1.6, 6.0, 0.0, 4.0], "capybara": [7.0, 32.0, 60.0, 4.0, 0.0, 0.0, 8.0],
	"otter": [22.0, 78.0, 80.0, 4.0, 0.0, 0.0, 4.0], "duck": [11.0, 46.0, 62.0, 2.0, 0.0, 0.0, 3.0], "heron": [10.0, 10.0, 105.0, 5.6, 7.0, 0.0, 4.0], "flamingo": [9.0, 9.0, 110.0, 5.6, 7.0, 0.0, 4.0],
	# kept by people (onfoot/pets.gd moves them)
	"terrier": [30.0, 100.0, 0.0, 2.8, 5.0, 0.0, 5.0], "ox": [21.0, 60.0, 0.0, 7.0, 17.0, 0.0, 12.0], "hen": [12.0, 62.0, 0.0, 1.6, 4.0, 0.0, 3.0],
	"goat": [20.0, 90.0, 0.0, 5.0, 11.0, 0.0, 7.0], "pig": [13.0, 58.0, 0.0, 4.0, 11.0, 0.0, 7.0], "piglet": [18.0, 70.0, 0.0, 2.4, 6.0, 0.0, 4.0]}
## Drawn this big (1 = as modelled).
const SIZE := {"beetle": 0.62, "frog": 0.6, "crab": 0.62, "waddler": 0.7, "lizard": 0.8, "snail": 0.7, "bird": 0.6, "hopper": 0.85, "moth": 0.7, "jelly": 0.85, "fish": 0.75,
	"raccoon": 0.72, "squirrel": 0.6, "hedgehog": 0.6, "meerkat": 0.7, "tortoise": 0.8, "ibex": 0.92, "monkey": 0.76, "turtle": 0.85, "pangolin": 0.8, "salamander": 0.7, "pillbug": 0.72,
	"capybara": 0.85, "otter": 0.74, "duck": 0.66, "heron": 0.8, "flamingo": 0.82}
const FLIERS := ["bird", "heron", "flamingo"]
const PLUMAGE := ["", "_v2", "_v3"]
const ROAM := 110.0              # how far a herd strays from home
const KEEP := 260.0              # simulated this far outside the view
const WAYS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const SHOAL_MOST := 40           # small fish in the water of a hand-drawn place
const CEILING := 120.0           # how high a startled bird goes
const NOISE := 210.0             # shots are heard this far

var sc
var land: Dictionary
var rng := RandomNumberGenerator.new()
var beasts: Array = []           # herds, cats and birds
var drift: Array = []            # moths and jellies: {nm, p, ph, z}
var fish: Array = []             # {run, u, v, ph}
var flock := {}                  # birds passing high overhead
var threats: Array = []          # this frame: [point, reach]
var shots := 0
var hunt = null                  # hunting.gd, null where weapons are locked
var life = null                  # herd_life.gd, with it
var homes = null                 # homes.gd, wherever there is open country
var quiet = null                 # quiet_life.gd: the small peaceful ones

## stocked = false: a den aboard a station brings its own (stations/site_beasts.gd).
func _init(scene, stocked := true):
	sc = scene
	if not stocked:
		return
	land = sc.map.land
	rng.seed = int(sc.site.get("seed", 1)) ^ 0x51f3
	if str(sc.map.kind) == "city":
		_city()
		quiet = Quiet.new(self)
	else:
		_country()
		if not sc.nofire:
			hunt = Hunting.new(self)
			life = HerdLife.new(self)
		quiet = Quiet.new(self)
		if sc.get("solids") != null:
			homes = Homes.new(self)

func _country():
	for h in land.herds:
		var short := HerdLife.missing(sc, str(h[0]).trim_suffix("_v2"))      # since you hunted here
		for i in range(int(h[1])):
			var home := _spot(150.0)
			if home != Vector2.ZERO:
				var heads := maxi(0, int(h[2]) - short)
				short -= int(h[2]) - heads
				for k in range(heads):
					_add(str(h[0]).trim_suffix("_v2"), "_v2" if str(h[0]).ends_with("_v2") else "", home, 46.0)
	for q in sc.map.get("pens", []):               # kept animals: [kind, middle, heads, how far apart] (towns/works.gd)
		for k in range(int(q[2])):
			_add(str(q[0]), "", q[1], float(q[3]))
	var b := int(land.birds)
	if b >= 0:
		for i in range(4):
			var home := _spot(110.0)
			if home != Vector2.ZERO:
				for k in range(rng.randi_range(4, 7)):
					_add("bird", PLUMAGE[b], home, 34.0)
		flock = {"nm": "vx_an_fly_bird" + PLUMAGE[b], "n": rng.randi_range(5, 8), "y": rng.randf_range(0.2, 0.8), "ph": rng.randf()}
	var over: Array = sc.map.get("flora", []).filter(func(e): return str(e[0]).begins_with("vx_fl_bloom"))
	if land.get("air", []).size() == 2:
		for i in range(int(land.air[1])):
			var at := Vector2(rng.randf_range(4, Gen.W - 4), rng.randf_range(Gen.RIDGE + 3, Gen.H - 4)) * T
			if not over.is_empty() and rng.randf() < 0.7:
				at = over[rng.randi() % over.size()][1]
			_float(str(land.air[0]), at)
	if land.get("fish", false):
		for r in sc.map.get("gullies", []):
			for k in range(clampi(r.size() / 5, 1, 6)):
				if r.size() > 4:
					fish.append({"run": r, "u": rng.randf(), "v": rng.randf_range(0.6, 1.3), "ph": rng.randf() * TAU})
		if sc.map.get("gullies", []).is_empty():
			_shoals()

## Small fish for the water of hand-drawn towns and sites, which list no
## streams: each keeps to a wandering run of tiles of its own.
func _shoals():
	var nat = sc.map.get("nat", sc.map.get("nat_pre"))
	if nat == null:
		return
	var own := RandomNumberGenerator.new()
	own.seed = rng.seed ^ 0x3f15
	var wet := func(q: Vector2i) -> bool: return q.x >= 0 and q.y >= 0 and q.x < Gen.W and q.y < Gen.H and int(nat[q.y * Gen.W + q.x]) == Gen.NAT_GULLY
	var level := func(q: Vector2i) -> int: return int(sc.map.lv[q.y * Gen.W + q.x])      # never up a waterfall
	var open: Array[Vector2i] = []             # clear of the banks
	for i in range(nat.size()):
		var q := Vector2i(i % Gen.W, i / Gen.W)
		if wet.call(q) and WAYS.all(func(d): return wet.call(q + d)):
			open.append(q)
	if open.is_empty():
		return
	var free := {}
	for q in open:
		free[q] = true
	for k in range(clampi(open.size() / 30, 1, SHOAL_MOST)):
		var run: Array[Vector2i] = [open[own.randi() % open.size()]]
		var d: Vector2i = WAYS[own.randi() % 4]
		while run.size() < 14:
			var on: Array = WAYS.filter(func(e): return e != -d and free.has(run[-1] + e) and not run.has(run[-1] + e) and level.call(run[-1] + e) == level.call(run[-1]))
			if on.is_empty():
				break
			if not d in on or own.randf() < 0.25:
				d = on[own.randi() % on.size()]
			run.append(run[-1] + d)
		if run.size() > 4:
			fish.append({"run": run, "u": own.randf(), "v": own.randf_range(0.6, 1.3), "ph": own.randf() * TAU, "k": own.randf_range(0.5, 0.62)})

func _city():
	for i in range(6 if not bool(sc.map.get("whole", false)) else 16):
		var home := _spot(70.0)
		if home != Vector2.ZERO:
			for k in range(rng.randi_range(3, 6)):
				_add("bird", "_v3", home, 30.0)
	for s in sc.map.get("strays", []):           # where the bins and the grills are (city_wear.gd)
		if _ok(s[2], 6.0):
			_add(s[0], s[1], s[2], 14.0)
	for i in range(5 if not bool(sc.map.get("whole", false)) else 6):
		var home := _spot(60.0)
		if home != Vector2.ZERO:
			_add("cat", "_v2" if rng.randf() < 0.5 else "", home, 4.0)
	for p in sc.map.get("beds", []):
		if rng.randf() < 0.5:
			_float("moth_v2" if rng.randf() < 0.6 else "moth", p)

func _add(kind: String, skin: String, home: Vector2, spread: float):
	var p := home
	for k in range(8):
		var q := home + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * spread
		if _ok(q, float(SPEC[kind][6])):
			p = q
			break
	beasts.append({"kind": kind, "nm": "vx_an_" + kind + skin, "home": home, "den": home, "p": p, "to": p, "face": rng.randf() * TAU, "walk": rng.randf() * 9.0,
		"wait": rng.randf_range(0.0, 5.0), "head": rng.randf() < 0.5, "run": 0.0, "going": false, "k": rng.randf_range(0.88, 1.1) * float(SIZE.get(kind, 1.0)), "turn": 1.0 if rng.randf() < 0.5 else -1.0, "z": 0.0, "fly": 0.0, "wing": rng.randf() * 4.0})

func _float(kind: String, p: Vector2):
	drift.append({"kind": kind.trim_suffix("_v2"), "nm": "vx_an_" + kind, "p": p, "ph": rng.randf() * 100.0, "z": rng.randf_range(34.0, 52.0) if kind == "jelly" else rng.randf_range(12.0, 26.0), "big": kind == "jelly"})

func _ok(p: Vector2, r: float) -> bool:
	var i := Gen.idx(Gen.tile_of(p).x, Gen.tile_of(p).y)
	for s in sc.map.get("stores", []):       # nothing wanders into a shop
		if (s.r as Rect2).grow(20.0).has_point(p):
			return false
	return p.y > (Gen.RIDGE + 2) * T and sc.map.ramp[i] == 0 and not sc.blocked(p, r) and sc.step_ok(p, p, r)

## Where a body comes to lie: here, or the nearest ground you can get to.
func shore(p: Vector2) -> Vector2:
	if _ok(p, 4.0):
		return p
	for k in range(1, 14):
		for i in range(10):
			var q := p + Vector2.from_angle(TAU * i / 10.0) * 14.0 * k
			if _ok(q, 6.0):
				return q
	return p

## Open ground this far from where you land.
func _spot(clear: float) -> Vector2:
	var y1 := 45.0 if str(sc.map.get("district", "")) == "port" and str(sc.map.kind) == "city" else Gen.H - 5.0
	for k in range(40):
		var p := Vector2(rng.randf_range(6, Gen.W - 6), rng.randf_range(Gen.RIDGE + 4, y1)) * T
		if p.distance_to(sc.ramp_p) > clear and _ok(p, 12.0):
			return p
	return Vector2.ZERO

# ------------------------------------------------------------------- moving

func step(dt: float):
	if dt <= 0.0 or sc.get("calm"):
		return
	threats.clear()
	if hunt == null and not sc.nofire and str(sc.map.kind) == "city":      # weapons are free in the street
		hunt = Hunting.new(self, false)
		for a in beasts:
			hunt.arm(a)
	if sc.get("pfly") != null:
		threats.append([sc.ship_pad.c, 150.0])
	elif not sc.dead:
		threats.append([sc.player.p, 0.0])
	for e in sc.enemies:
		if not e.dead and sc.visible_at(e.p, KEEP):
			threats.append([e.p, -45.0])
	if sc.bullets.size() > shots:                     # someone opened fire
		threats.append([sc.bullets[-1].p, NOISE])
	shots = sc.bullets.size()
	for b in sc.blasts:
		threats.append([b.p, NOISE * 1.6])
	var big = sc.get("giant")                          # parks have animals too, but no giants
	if big != null and big.awake():                    # everything clears out for one
		threats.append([big.beast.p, 640.0])
	if life != null:
		life.tick(dt)
	if homes != null:
		homes.tick_on(dt)
	for a in beasts:
		if sc.visible_at(a.p, KEEP) and (hunt == null or not hunt.step(a, minf(dt, 0.1))) and (homes == null or not homes.step(a, minf(dt, 0.1))) and (quiet == null or not quiet.step(a, minf(dt, 0.1))) and (life == null or not life.step(a, minf(dt, 0.1))):
			_step(a, minf(dt, 0.1))

func _scare(a: Dictionary, reach: float) -> Vector2:
	for th in threats:
		var d: Vector2 = a.p - th[0]
		var r: float = maxf(th[1], reach + minf(0.0, th[1]))
		if d.length_squared() < r * r:
			return d.normalized() if d != Vector2.ZERO else Vector2.RIGHT
	return Vector2.ZERO

func _step(a: Dictionary, dt: float):
	var sp: Array = SPEC[a.kind]
	if float(a.fly) > 0.0:
		_fly(a, dt)
		return
	var away := _scare(a, sp[2]) if a.get("temper", "") != "hunter" else Vector2.ZERO
	if away != Vector2.ZERO:
		if a.kind == "bird":
			a.fly = rng.randf_range(7.0, 13.0)
			a.dir = away.rotated(rng.randf_range(-0.7, 0.7))
			return
		if float(a.run) <= 0.0:
			a.dir = away.rotated(rng.randf_range(-0.5, 0.5))
		a.run = rng.randf_range(1.0, 1.9)
	var pace: float = sp[0]
	var dir := Vector2.ZERO
	if float(a.run) > 0.0:
		a.run -= dt
		pace = sp[1]
		dir = a.dir
		if a.run <= 0.0:                       # settles where it stopped
			a.to = a.p
			a.wait = rng.randf_range(1.0, 3.0)
			a.head = false
			if (a.home as Vector2).distance_to(a.p) > ROAM * 2.5:
				a.home = a.p
	else:
		a.wait -= dt
		if a.wait <= 0.0:
			a.wait = rng.randf_range(2.5, 8.0)
			a.head = not a.head and rng.randf() < 0.75
			if not a.head:
				a.to = a.home + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * ROAM
		var d: Vector2 = a.to - a.p
		if d.length() > 4.0 and not a.head:
			dir = d.normalized()
	a.going = false
	if dir == Vector2.ZERO:
		return
	var np: Vector2 = sc._move(a.p, dir * pace * dt, sp[6])
	var went := np.distance_to(a.p)
	if went < pace * dt * 0.35:                # up against something
		a.to = a.p
		if a.run > 0.0:
			a.dir = (a.dir as Vector2).rotated(1.3 * a.turn)
	a.going = went > 0.01
	a.walk += went / float(sp[3])
	a.face = rotate_toward(a.face, dir.angle() + (PI / 2 if a.kind == "crab" else 0.0), dt * 7.0)
	a.p = np

## Up and away, a wide turn, then down onto open ground again.
func _fly(a: Dictionary, dt: float):
	a.fly -= dt
	a.wing += dt * (11.0 if a.fly > 2.0 else 7.0)
	var down: bool = a.fly < 2.6
	if down and not a.get("land", false):
		a.land = true
		var q: Vector2 = a.perch if a.has("perch") else _near(a.p)
		a.erase("perch")
		if q == Vector2.ZERO:
			a.fly = 4.0               # nowhere here: once more round
			a.land = false
			down = false
		else:
			a.to = q
	var dir: Vector2 = a.dir
	if down:
		dir = (a.to - a.p) / maxf(0.05, a.fly) / 95.0
		a.z = lerpf(0.0, float(a.z), exp(-dt * 1.7)) if a.fly > 0.4 else move_toward(a.z, 0.0, dt * 90.0)
	else:
		a.dir = dir.rotated(dt * 0.42 * a.turn)
		a.z = move_toward(a.z, CEILING, dt * 62.0)
	a.p += dir * 95.0 * dt
	if dir.length() > 0.05:
		a.face = rotate_toward(a.face, dir.angle(), dt * 5.0)
	if a.fly <= 0.0:
		a.merge({"p": a.to, "home": a.to, "fly": 0.0, "z": 0.0, "land": false, "wait": rng.randf_range(1.0, 4.0)}, true)

func _near(p: Vector2) -> Vector2:
	for k in range(8):
		var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 210.0)
		if Rect2(3 * T, 0, (Gen.W - 6) * T, (Gen.H - 3) * T).has_point(q) and _ok(q, 3.0) and q.distance_to(sc.player.p) > 100.0:
			return q
	return Vector2.ZERO

# ------------------------------------------------------------------ drawing

func _still() -> bool:
	return sc.g.settings.get("motion", false)

func frame(a: Dictionary) -> String:
	if a.has("fr"):
		return a.nm + a.fr               # its own move (beasts.gd)
	var q = quiet.pose(a) if quiet != null and a.fly <= 0.0 else null
	if q != null:
		return a.nm + q
	if a.fly > 0.0:
		var lands: bool = a.fly < 2.6                    # up and down on the beat, wings out in between
		return "vx_an_fly_" + str(a.nm).trim_prefix("vx_an_") + _beat(a.wing, a.fly > 1.0 if lands else a.z > CEILING * 0.75 and fposmod(a.wing, 28.0) > 14.0)
	if a.going:
		return a.nm + "_w%d" % (int(a.walk) % 4)
	if a.get("lies", false) and str(a.get("act", "")) == "rest":
		return a.nm + "_r"
	return a.nm + "_e" if a.head else a.nm

func _beat(wing: float, glides: bool) -> String:
	return "_g" if glides else "_w%d" % (int(wing) % 4)

## Where a drifting thing is now: [point, height, heading].
func _at(d: Dictionary) -> Array:
	var u: float = sc.t * (0.16 if d.big else 0.7) + d.ph
	var p: Vector2 = d.p + Vector2(sin(u) * 30.0 + sin(u * 2.3) * 11.0, cos(u * 0.8) * 22.0 + sin(u * 1.9) * 9.0)
	return [p, d.z + sin(u * 2.7) * (4.0 if not d.big else 7.0), u * 0.6 if d.big else atan2(-sin(u * 0.8), cos(u))]

func _swim(f: Dictionary) -> Array:
	var n: int = f.run.size() - 1
	var u: float = pingpong(f.u * n + sc.t * 0.55 * f.v, n)
	var back := fposmod((f.u * n + sc.t * 0.55 * f.v) / n, 2.0) > 1.0
	var i := mini(int(u), n - 1)
	var a := Vector2(f.run[i])
	var b := Vector2(f.run[i + 1])
	var p := (a.lerp(b, u - i) + Vector2(0.5, 0.5)) * T + Vector2(0, sin(sc.t * 0.7 + f.ph) * 4.0)
	return [p, (b - a).angle() + (PI if back else 0.0) + sin(sc.t * 3.0 + f.ph) * 0.12]

func draw(v):
	if homes != null:
		homes.draw(v)
	for a in beasts:
		if not a.get("hid", false) and sc.visible_at(a.p, 40.0 + a.z):
			var hop: float = absf(sin(a.walk * PI * 0.5)) * SPEC[a.kind][5] if a.going else 0.0
			var gz: float = sc.ground_lift(a.p)
			v.put(_ready(v, frame(a), a), a.p, a.face, a.k, Color(0, 0, 0.45 * a.get("flash", 0.0), 1), gz + hop + a.z, a.p.y + 0.05 + a.z)
			if a.get("alpha", false):
				v.add_light(a.p, gz + 16.0, 60.0, Color(1.0, 0.7, 0.3), 0.45)
	for f in fish:
		var at := _swim(f)
		if sc.visible_at(at[0], 30.0):
			sc.water.sink("vx_an_fish_w%d" % (int(sc.t * 6.0 + f.ph) % 4), at[0], at[1], f.get("k", SIZE.fish), sc.ground_lift(at[0]) + 1.0)
	if _still():
		return
	if homes != null:
		homes.swarm(v)
	var dark: bool = homes != null and homes.sun < 0.35
	var lit := 0
	for d in drift:
		if sc.visible_at(d.p, 90.0):
			var at := _at(d)
			var gz: float = sc.ground_lift(at[0]) + at[1]
			v.put((d.nm if not dark or d.kind != "moth" else "vx_an_moth_v2") + "_w%d" % (int(sc.t * (3.0 if d.big else 12.0) + d.ph) % 4), at[0], at[2], SIZE[d.kind], Color(0, 0, 0, 1), gz, at[0].y + at[1])
			if d.big and lit < 2:
				lit += 1
				v.add_light(at[0], gz, 70.0, Color(0.6, 0.6, 1.0), 0.5)
	if not flock.is_empty():
		var wide: float = Gen.W * T + 900.0
		var x: float = fposmod(flock.ph * wide + sc.t * 60.0, wide) - 450.0
		for i in range(int(flock.n)):
			var side := (i + 1) / 2 * (1 if i % 2 == 0 else -1)
			var p := Vector2(x - absf(side) * 26.0, flock.y * Gen.H * T + side * 24.0 + sin(sc.t * 0.2) * 40.0)
			if sc.visible_at(p - Vector2(0, 190.0 * v.view_tan), 40.0):
				var beat: float = sc.t * 6.0 + i * 5.3
				v.put(flock.nm + _beat(beat, fposmod(beat, 20.0) > 12.0), p, 0.0, 0.64, Color(0, 0, 0, 1), 190.0 + sin(sc.t + i) * 5.0, p.y + 400.0)

## Moths, jellies, bats and fish have no health: whatever touches one kills it.
## p to q: a shot; r: how wide, or the reach of a blast at p.
func swat(p: Vector2, q: Vector2, r: float):
	var tan_v: float = sc.vox.view_tan
	var hit := func(at: Vector2, z: float) -> bool:
		var c := at - Vector2(0, maxf(0.0, z - sc.GUN_H) * tan_v)
		if Geometry2D.get_closest_point_to_segment(c, p, q).distance_squared_to(c) > r * r:
			return false
		sc.acts.smoke(at - Vector2(0, z * tan_v), 2.0, 0.4, true)
		return true
	if not _still():
		drift = drift.filter(func(d): return not (sc.visible_at(d.p, 90.0) and hit.call(_at(d)[0], float(_at(d)[1]))))
		if homes != null and homes._up() > 0:
			homes.bats = homes.bats.filter(func(b): return not hit.call(homes._bat(b, sc.t), float(b[2])))
	if p == q:                                       # only a blast reaches under water
		fish = fish.filter(func(f): return not hit.call(_swim(f)[0], 0.0))

## The pose asked for, or the one last seen while it loads.
func _ready(v, nm: String, a: Dictionary) -> String:
	if Lively.ready_now(v, nm):
		a.last = nm
	return a.get("last", a.nm)

func shade():
	if homes != null:
		homes.shade()
	for a in beasts:
		if not a.get("hid", false) and sc.visible_at(a.p, 20.0):
			sc._shadow(a.p, SPEC[a.kind][4] * a.k, 0.75 - 0.5 * minf(1.0, a.z / CEILING))
	if not _still():
		for d in drift:
			if d.big and sc.visible_at(d.p, 60.0):
				sc._shadow(_at(d)[0], 9.0, 0.35)
