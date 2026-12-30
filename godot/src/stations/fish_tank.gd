extends RefCounted
## The fish tanks of eight stations (TANKS), each stocked with the fish of the
## worlds round it: no kind lives in two of them. They are decoration: they
## swim, school and turn, plants sway, air rises, they come to the glass when
## you stand there, and you can drop them some food. Nothing is saved.
##
## deck_room.gd seat_games() stands one by the bar with a wall at its back
## (seat()); `at` in a row of TANKS puts it somewhere else, in tiles of the deck.
## Models: art/voxel/pipeline/fish_tank.py, drawn as layers from the back wall
## to the water in front. Positions in here are in the tank's own fine voxels
## (UNIT world units): x east, y north, z up from the floor.

const T := 24.0
const UNIT := 0.75
const SIZE := Vector2(67, 22)      # floor the stand takes, world units
const BED := 25.0                  # fish_tank.py BED and TOP
const TOP := 65.0
const HALF := Vector2(38, 9)       # how far from the middle anything swims
const SLOT_WATER := 37             # livery slots of the deck's live layer nothing else uses (`livery_from` is lowered to them)
const SLOT_STAND := 38             # the stand, with the sand on its trim
const REACH := 34.0
const NEAREST := 26                # tiles from the bar it may stand

## swim: cruise, school, drift (jelly), hover (seahorse) or crawl; z: the
## depth it keeps to; beat: poses in order.
const FISH := {
	"guppy": {"name": "ember guppies", "swim": "school", "speed": 11.0, "z": [36, 60], "h": 12, "beat": [0, 1, 2, 1], "rate": 7.0, "scale": 0.72},
	"tetra": {"name": "neon tetras", "swim": "school", "speed": 14.0, "z": [42, 62], "h": 10, "beat": [0, 1, 2, 1], "rate": 10.0, "scale": 0.7},
	"angel": {"name": "angelfish", "swim": "cruise", "speed": 6.0, "z": [40, 57], "h": 16, "beat": [0, 1, 2, 1], "rate": 3.5},
	"koi": {"name": "harbour koi", "swim": "cruise", "speed": 8.0, "z": [36, 54], "h": 12, "beat": [0, 1, 2, 1], "rate": 4.0},
	"lantern": {"name": "lantern fish", "swim": "cruise", "speed": 5.0, "z": [32, 42], "h": 16, "beat": [0, 1, 2, 1], "rate": 3.0},
	"ray": {"name": "halo ray", "swim": "cruise", "speed": 7.0, "z": [44, 58], "h": 14, "beat": [0, 1, 2, 1], "rate": 2.6, "scale": 0.72},
	"jelly": {"name": "moon jellies", "swim": "drift", "speed": 3.0, "z": [38, 58], "h": 24, "beat": [0, 1, 2, 3], "rate": 2.6, "scale": 0.72},
	"seahorse": {"name": "seahorses", "swim": "hover", "speed": 3.0, "z": [32, 46], "h": 20, "beat": [0, 1], "rate": 8.0, "scale": 0.8},
	"crab": {"name": "red crabs", "swim": "crawl", "speed": 6.0, "z": [26, 26], "h": 0, "beat": [0, 1], "rate": 6.0, "scale": 0.75},
	"minnow": {"name": "ring minnows", "swim": "school", "speed": 13.0, "z": [40, 62], "h": 11, "beat": [0, 1, 2, 1], "rate": 9.0, "scale": 0.75},
	"eel": {"name": "cinder eels", "swim": "cruise", "speed": 7.0, "z": [31, 50], "h": 9, "beat": [0, 1, 2, 3], "rate": 5.0, "scale": 0.85},
	"glassfin": {"name": "glassfins", "swim": "school", "speed": 9.0, "z": [40, 61], "h": 13, "beat": [0, 1, 2, 1], "rate": 6.0, "scale": 0.8},
	"cod": {"name": "shelf cod", "swim": "cruise", "speed": 5.0, "z": [33, 50], "h": 15, "beat": [0, 1, 2, 1], "rate": 2.6, "scale": 0.95},
	"coin": {"name": "coinfish", "swim": "school", "speed": 10.0, "z": [38, 60], "h": 16, "beat": [0, 1, 2, 1], "rate": 6.0, "scale": 0.8},
	"rustback": {"name": "rustbacks", "swim": "cruise", "speed": 4.5, "z": [31, 44], "h": 14, "beat": [0, 1, 2, 1], "rate": 2.6},
	"fold": {"name": "foldfish", "swim": "cruise", "speed": 9.0, "z": [38, 60], "h": 14, "beat": [0, 1, 2, 1], "rate": 5.0},
	"bream": {"name": "hydro bream", "swim": "cruise", "speed": 6.0, "z": [36, 56], "h": 16, "beat": [0, 1, 2, 1], "rate": 3.6},
}
## System key -> its tank. stand: the model it stands on; at: a tile of its own
## in place of the one it would find.
const TANKS := {
	"kepler": {"at": Vector2(105.2, 99.0), "fish": {"koi": 2, "minnow": 6}, "plants": "meadow", "piece": "wreck", "back": "open", "air": "column", "water": "#2fb4dc", "sand": "#b89c6c", "stand": "tank", "colour": "#8a5a3a"},
	"ember": {"fish": {"guppy": 7, "eel": 2}, "plants": "coals", "piece": "vent", "back": "rocks", "air": "off", "water": "#2c5fc0", "sand": "#34343c", "stand": "tank_iron", "colour": "#7e2a2c"},
	"glacier": {"fish": {"glassfin": 6, "cod": 2}, "plants": "ice", "piece": "none", "back": "ice", "air": "curtain", "water": "#4fb8ea", "sand": "#d0d2d0", "stand": "tank_pale", "colour": "#1e3158"},
	"aurora": {"fish": {"jelly": 3, "tetra": 6, "ray": 1}, "plants": "lumen", "piece": "none", "back": "stars", "air": "column", "water": "#35d6a0", "sand": "#4c84c4", "stand": "tank_pale", "colour": "#d4d6d4"},
	"highbank": {"fish": {"coin": 6, "angel": 2}, "plants": "reef", "piece": "ruins", "back": "open", "air": "curtain", "water": "#1f62d8", "sand": "#34343c", "stand": "tank", "colour": "#2f5e44"},
	"foundry": {"fish": {"rustback": 3, "crab": 3}, "plants": "bare", "piece": "cog", "back": "open", "air": "column", "water": "#2fb4dc", "sand": "#6a6c74", "stand": "tank_iron", "colour": "#a8742c"},
	"eidolon": {"fish": {"fold": 3, "lantern": 2}, "plants": "lumen", "piece": "none", "back": "stars", "air": "off", "water": "#8a54f0", "sand": "#34343c", "stand": "tank_pale", "colour": "#26282e"},
	"haven": {"fish": {"bream": 3, "seahorse": 3}, "plants": "kelp", "piece": "helmet", "back": "open", "air": "column", "water": "#2fb4dc", "sand": "#b89c6c", "stand": "tank", "colour": "#d4d6d4"},
}

## What is planted: [model, x, y]; those in SWAY have five poses.
const SWAY := ["kelp", "fern", "grass", "lumen", "anemone"]
const PLANTING := {
	"reef": [["coral_fan", -34, 7], ["coral_tube", -25, 5], ["coral_brain", -35, -4], ["anemone", -24, -7], ["fern", 27, 8], ["coral_fan", 35, 6], ["anemone", 35, -5], ["grass", 4, 9]],
	"kelp": [["kelp", -35, 6], ["kelp", -27, 8], ["kelp", -18, 9], ["kelp", 22, 9], ["kelp", 31, 7], ["kelp", 37, 3], ["grass", -31, -4], ["grass", 27, -5], ["stones", -20, -3], ["fern", 14, 9]],
	"lumen": [["lumen", -34, 5], ["lumen", -23, 8], ["lumen", 24, 8], ["lumen", 35, 4], ["anemone", -31, -5], ["anemone", 28, -5], ["fern", -14, 9], ["lumen", 12, 9]],
	"meadow": [["grass", -34, 6], ["grass", -22, 8], ["grass", -8, 9], ["grass", 8, 9], ["grass", 22, 8], ["grass", 34, 5], ["grass", -31, -5], ["grass", 30, -5], ["fern", -28, 3], ["fern", 27, 3]],
	"coals": [["stones", -29, 4], ["fern", -17, 8], ["coral_tube", 25, 7], ["stones", 33, -2], ["fern", 14, 9], ["fern", -36, -4]],
	"ice": [["icicles", -33, 5], ["icicles", -17, 8], ["icicles", 12, 8], ["icicles", 34, 4], ["coral_tube", 24, 3], ["anemone", -25, -6]],
	"bare": [["stones", -28, 4], ["stones", 28, 5], ["coral_brain", 20, -5]],
}
const PIECE_AT := {"wreck": Vector2(0, 0), "ruins": Vector2(1, 3), "vent": Vector2(1, 1), "helmet": Vector2(3, -1), "cog": Vector2(-1, 1)}

var room                           # a deck_room.gd
var p: Vector2                     # the middle of the stand on the floor
var set_up: Dictionary             # its row of TANKS
var fish: Array = []               # {k, p, yaw, goal, speed, t, beat, off, full}
var bubbles: Array = []            # {p, v, t, s}
var flakes: Array = []             # {p, t}
var t := 0.0
var rng := RandomNumberGenerator.new()      # its own: nothing in the game depends on it
var air_t := 0.0
var piece_t := 0.0
var shoal := {}                    # school kind -> where it is off to

func _init(deck, key: String, at: Vector2):
	room = deck
	p = at
	rng.seed = hash([key, "tank"])
	set_up = TANKS[key]
	for k in set_up.fish:
		var sp: Dictionary = FISH[k]
		for i in range(int(set_up.fish[k])):
			var q := Vector3(rng.randf_range(-HALF.x, HALF.x), rng.randf_range(-HALF.y, HALF.y), rng.randf_range(sp.z[0], sp.z[1]))
			fish.append({"k": k, "p": q, "yaw": 0.0 if rng.randf() < 0.5 else PI, "goal": q, "speed": 0.0, "t": 0.0,
				"beat": rng.randf() * 4.0, "off": Vector3(rng.randf_range(-13, 13), rng.randf_range(-7, 7), rng.randf_range(-6, 6)), "full": 0.0})

## The tank of this station, stood as near `by` as there is room, or null.
## free: func(p, r) -> bool, nothing stands within r of p.
static func seat(deck, key: String, by: Vector2, free: Callable):
	if not TANKS.has(key):
		return null
	var at := Vector2.INF
	if TANKS[key].has("at"):
		var q: Vector2 = TANKS[key].at
		at = deck.at(0, q.x, q.y)
	else:
		var all: Array = []
		for y in range(-NEAREST, NEAREST + 1):
			for x in range(-NEAREST, NEAREST + 1):
				all.append(((by / T).floor() + Vector2(x + 0.5, y + 0.5)) * T)
		all.sort_custom(func(a, b): return a.distance_squared_to(by) < b.distance_squared_to(by))
		for wall in [true, false]:           # with a wall at its back; else free on the floor
			for q in all:
				if at == Vector2.INF and _fits(deck, q, free, wall):
					at = q
	if at == Vector2.INF:
		return null
	var o = new(deck, key, at)
	deck.solids.append(Rect2(at - SIZE * 0.5, SIZE))
	deck.vox.material.set_shader_parameter("livery_from", SLOT_WATER)
	for s in [-1.0, 1.0]:                    # people stop to look, and leave you the middle
		deck.spots[0].append({"kind": "watch", "p": at + Vector2(s * 27.0, 30.0), "face": -PI * 0.5, "lane": 0, "dx": at.x + s * 27.0, "via": [], "taken": null})
	return o

static func _fits(deck, q: Vector2, free: Callable, wall: bool) -> bool:
	if not free.call(q, 11.0) or (wall and [-28.0, 0.0, 28.0].any(func(x): return free.call(q + Vector2(x, -26), 5.0))):
		return false
	var look := q + Vector2(0, SIZE.y * 0.5 + 12.0)
	if (deck.games != null and not deck.games.near(look).is_empty()) or (deck.shelter != null and deck.shelter.near(look) != null):
		return false                         # something else to use there
	var z: float = deck.floor_z(q)
	for y in [0.0, 24.0, 46.0]:
		for x in [-46.0, -23.0, 0.0, 23.0, 46.0]:
			var a := q + Vector2(x, y)
			if absf(deck.floor_z(a) - z) > 0.5 or not free.call(a, 10.0):
				return false
	return true

## Where you stand to look in.
func front() -> Vector2:
	return p + Vector2(0, SIZE.y * 0.5 + 12.0)

## What the use key offers there, or null.
func near(at: Vector2):
	if at.distance_to(front()) > REACH:
		return null
	return {"kind": "tram", "p": p, "tank": true, "title": "FISH TANK", "what": "Feed the " + " and ".join(set_up.fish.keys().slice(0, 2).map(func(k): return FISH[k].name))}

func colour(part: String) -> Color:
	return Color(str(set_up[part]))

## A pinch of food over the middle of the tank.
func feed():
	for i in range(14):
		if flakes.size() < 40:
			flakes.append({"p": Vector3(rng.randfn(0.0, 12.0), rng.randf_range(-7, 5), TOP + rng.randf() * 1.5), "t": rng.randf() * 6.0})
	for f in fish:
		f.t = 0.0
		f.full = 0.0

# ---------------------------------------------------------------- moving

func step(dt: float):
	t += dt
	for q in flakes:
		q.t += dt
		if q.p.z > BED + 2.0:
			q.p += Vector3(sin(q.t * 2.3) * 2.5, 0.0, -4.5) * dt
	flakes = flakes.filter(func(q): return q.t < 24.0)
	for f in fish:
		_swim(f, dt)
	_air(dt)

## Where the player stands along the glass, or INF when they aren't there.
func _watcher() -> float:
	var d: Vector2 = room.player.p - p
	return clampf(d.x / UNIT, -HALF.x, HALF.x) if absf(d.x) < 46.0 and d.y > 0.0 and d.y < 44.0 else INF

func _goal(f: Dictionary, sp: Dictionary) -> Vector3:
	var g := Vector3(rng.randf_range(-HALF.x, HALF.x), rng.randf_range(-HALF.y, HALF.y), rng.randf_range(sp.z[0], sp.z[1]))
	var w := _watcher()
	if w != INF and rng.randf() < 0.3:
		g = Vector3(clampf(w + rng.randf_range(-10, 10), -HALF.x, HALF.x), -HALF.y, g.z)      # come to see who is there
	elif absf(g.x - f.p.x) < 18.0:
		g.x = clampf(-g.x, -HALF.x, HALF.x)      # a proper swim, not a fidget
	return g

func _swim(f: Dictionary, dt: float):
	var sp: Dictionary = FISH[f.k]
	var way := str(sp.swim)
	f.t -= dt
	f.full = maxf(0.0, float(f.full) - dt)
	var quick := 1.0
	# food: whoever is hungry goes for the nearest flake
	var bite = null
	if way != "drift" and f.full <= 0.0:
		var best := INF
		for q in flakes:
			if way == "crawl" and q.p.z > BED + 4.0:
				continue
			var d: float = (q.p as Vector3).distance_to(f.p)
			if d < best:
				best = d
				bite = q
		if bite != null:
			f.goal = bite.p
			quick = 2.2
			if best < 5.0:
				flakes.erase(bite)
				f.full = rng.randf_range(1.5, 5.0)
				f.t = 0.0
				bite = null
	if bite == null and (f.t <= 0.0 or (f.goal as Vector3).distance_to(f.p) < 3.0):
		if way == "school":
			var s: Dictionary = shoal.get(f.k, {})
			if s.is_empty() or float(s.until) < t:
				s = {"goal": _goal(f, sp), "until": t + rng.randf_range(3.0, 6.0)}
				shoal[f.k] = s
			f.goal = s.goal + f.off
			f.t = rng.randf_range(0.5, 1.2)
		else:
			f.goal = _goal(f, sp)
			f.t = rng.randf_range(5.0, 11.0)
	var to: Vector3 = f.goal - f.p
	var flat := Vector2(to.x, to.y)
	match way:
		"drift":
			# a push on each beat of the bell, then it sinks
			f.beat += dt * float(sp.rate)
			var push := maxf(0.0, sin(float(f.beat) * PI * 0.5 - 0.6))
			f.p += Vector3(clampf(to.x, -1, 1) * 1.6, clampf(to.y, -1, 1), (5.5 if to.z > 0.0 else 2.0) * push - 1.7) * dt
		"crawl", "hover":
			var still := fmod(t + float(f.off.x), 7.0) < 2.5 and bite == null
			var sd := Vector2.ZERO if still or flat.length() < 1.0 else flat.normalized() * float(sp.speed) * quick
			f.speed = lerpf(f.speed, sd.length(), minf(1.0, dt * 4.0))
			f.p += Vector3(sd.x, sd.y, 0.0) * dt
			if way == "hover":
				f.p.z += (clampf(to.z, -1, 1) * 2.0 + sin(t * 1.6 + float(f.off.y)) * 1.4) * dt
				f.beat += dt * float(sp.rate)
				if absf(sd.x) > 0.5:
					f.yaw = _turn(f.yaw, 0.0 if sd.x > 0.0 else PI, dt * 3.0)
			else:
				f.beat += dt * f.speed
		_:
			var want := flat.angle() if flat.length() > 1.0 else float(f.yaw)
			var off := absf(angle_difference(f.yaw, want))
			f.yaw = _turn(f.yaw, want, dt * (2.2 + quick))
			var go := float(sp.speed) * quick * (0.35 + 0.65 * maxf(0.0, cos(off))) * clampf(flat.length() / 8.0, 0.25, 1.0)
			f.speed = lerpf(f.speed, go, minf(1.0, dt * 3.0))
			var fwd := Vector2.from_angle(float(f.yaw)) * float(f.speed)
			f.p += Vector3(fwd.x, fwd.y, clampf(to.z, -1, 1) * float(sp.speed) * 0.35 * quick) * dt
			f.beat += dt * float(sp.rate) * (0.5 + f.speed / float(sp.speed) * 0.6)
	# nobody swims through anybody: each keeps a little water round it
	for q in fish:
		var gap: Vector3 = f.p - q.p
		var near := gap.length()
		if q != f and near < 8.0 and way != "crawl" and q.k != "crab":
			f.p += (gap / near if near > 0.1 else Vector3(0, 0, 1)) * (8.0 - near) * 1.6 * dt
	var lo := BED + 1.0 if way == "crawl" else BED + 4.0
	f.p = Vector3(clampf(f.p.x, -HALF.x, HALF.x), clampf(f.p.y, -HALF.y, HALF.y), lo if way == "crawl" else clampf(f.p.z, lo, TOP - 2.0))

static func _turn(a: float, b: float, most: float) -> float:
	return a + clampf(angle_difference(a, b), -most, most)

func _air(dt: float):
	air_t -= dt
	piece_t -= dt
	if air_t <= 0.0:
		match str(set_up.air):
			"column":
				air_t = rng.randf_range(0.12, 0.4)
				_bubble(Vector3(-13.0 + rng.randf() * 2.0, 7.0, BED + 2.0))
			"curtain":
				air_t = 0.07
				_bubble(Vector3(rng.randf_range(-HALF.x, HALF.x), 10.0, BED + 2.0))
			_:
				air_t = 1.0
	if piece_t <= 0.0:
		piece_t = 0.5
		var at: Vector2 = PIECE_AT.get(str(set_up.piece), Vector2.ZERO)
		match str(set_up.piece):
			"vent":
				piece_t = rng.randf_range(0.1, 0.3)
				_bubble(Vector3(at.x + rng.randf_range(-1, 1), at.y, BED + 14.0))
			"helmet":
				piece_t = rng.randf_range(0.2, 1.6)
				_bubble(Vector3(at.x, at.y - 6.0, BED + 11.0))
	for b in bubbles:
		b.t += dt
		b.p += Vector3(sin(b.t * 5.0 + b.s) * 3.0, 0.0, 13.0 + 5.0 * minf(b.t, 1.5)) * dt
	bubbles = bubbles.filter(func(b): return b.p.z < TOP)

func _bubble(at: Vector3):
	if bubbles.size() < 60:
		bubbles.append({"p": at, "t": 0.0, "s": rng.randf() * TAU})

# --------------------------------------------------------------- drawing

func tints(v):
	v.set_tint(SLOT_WATER, colour("water"))
	v.set_tint(SLOT_STAND, colour("colour"), colour("sand"))

## A layer at tank point a (its foot). Nearer the glass draws later.
func _put(v, nm: String, a: Vector3, ang := 0.0, sc := 1.0, tint := Color(0, 0, 0, 1)):
	v.put("vx_ft_" + nm, p + Vector2(a.x, -a.y) * UNIT, ang, sc, tint, base + a.z * UNIT, p.y + 0.2 - a.y * 0.008)

var base := 0.0                    # the floor's height here

func draw(v):
	if room.fl != 0 or not room.view_rect.grow(90.0).has_point(p):
		return
	base = room.floor_z(p)
	tints(v)
	v.put("vx_ft_" + str(set_up.stand), p, 0.0, 1.0, Color(SLOT_STAND / 255.0, 0, 0, 1), base, p.y)
	var back := str(set_up.back)
	_put(v, "back_" + back, Vector3(0, 11.0 if not back in ["rocks", "ice"] else 9.0, 22))
	var pl: Array = PLANTING[set_up.plants]
	for i in range(pl.size()):
		var nm := str(pl[i][0])
		if nm in SWAY:
			# the current passes from west to east; each plant has a lag of its own
			nm += "_%d" % clampi(roundi(2.0 + 2.3 * sin(t * 1.1 - float(pl[i][1]) * 0.05 + float(i) * 0.4)), 0, 4)
		_put(v, nm, Vector3(pl[i][1], pl[i][2], BED + 0.09 * (float(pl[i][2]) + 9.0)))
	var pc := str(set_up.piece)
	if pc != "none":
		var at: Vector2 = PIECE_AT[pc]
		_put(v, "c_" + pc, Vector3(at.x, at.y, BED + 0.8))
	for f in fish:
		var sp: Dictionary = FISH[f.k]
		var beat: Array = sp.beat
		var sc := float(sp.get("scale", 1.0))
		_put(v, "%s_%d" % [f.k, beat[int(f.beat) % beat.size()]], f.p - Vector3(0, 0, float(sp.h) * 0.5 * sc), -float(f.yaw) if sp.swim != "crawl" and sp.swim != "drift" else 0.0, sc)
	for b in bubbles:
		_put(v, "bubble_%d" % (0 if b.t < 0.5 else 1 if b.t < 1.3 else 2 if sin(b.s) > 0.4 else 1), b.p)
	for q in flakes:
		_put(v, "flake", q.p)
	v.put("vx_ft_glass", p, 0.0, 1.0, Color(SLOT_WATER / 255.0, 0, 0, 1), base, p.y + 0.5)
	var c := colour("water").lerp(Color.WHITE, 0.3)
	v.add_light(p + Vector2(0, 8), base + 60.0, 105.0, c, 0.6 + 0.1 * sin(t * 1.7) + 0.06 * sin(t * 4.1))
