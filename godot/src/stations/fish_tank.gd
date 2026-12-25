extends RefCounted
## The living fish tank of your base (home_base.gd `tank`). Fish of nine
## kinds swim, school and turn, plants sway, air bubbles rise, light plays in
## the water, and the player stocks and dresses it at the tank itself (TankPanel):
## fish, planting, centrepiece, backdrop, water, sand, cabinet and air, and
## food to drop in. Everything is free: it is your tank.
##
## The choice is saved with the base's layout (home.lay().tank); what swims
## where is not. Models: art/voxel/pipeline/fish_tank.py, drawn as layers from
## the back wall to the water in front. Positions in here are in the tank's
## own fine voxels (UNIT world units): x east, y north, z up from the floor.

const CharPanels := preload("res://src/stations/char_panels.gd")
const Kiosk := preload("res://src/ui/kiosk.gd")
const Voxel := preload("res://src/art/voxel.gd")
const FootZoom := preload("res://src/onfoot/foot_zoom.gd")
const FishBody := preload("res://src/art/fish_body.gd")

const UNIT := 0.75
const SIZE := Vector2(67, 22)      # floor the cabinet takes, world units
const BED := 25.0                  # fish_tank.py BED and TOP
const TOP := 65.0
const HALF := Vector2(38, 9)       # how far from the middle anything swims
const SLOT_FROM := 44              # first livery slot of the base's live layer (home_base.gd)
const SLOT_WATER := 44
const SLOT_WOOD := 45              # the cabinet, with the sand on its trim
const ROOM := 14                   # how much fish fits

## room: how much of ROOM one takes; swim: cruise, school, drift (jelly),
## hover (seahorse) or crawl; z: the depth it keeps to; beat: poses in order.
const FISH := {
	"guppy": {"name": "Ember guppy", "room": 1, "swim": "school", "speed": 11.0, "z": [36, 60], "h": 12, "beat": [0, 1, 2, 1], "rate": 7.0, "scale": 0.72, "about": "Quick, cheerful and always hungry"},
	"tetra": {"name": "Neon tetra", "room": 1, "swim": "school", "speed": 14.0, "z": [42, 62], "h": 10, "beat": [0, 1, 2, 1], "rate": 10.0, "scale": 0.7, "about": "Glows, and never leaves its shoal"},
	"angel": {"name": "Angelfish", "room": 2, "swim": "cruise", "speed": 6.0, "z": [40, 57], "h": 16, "beat": [0, 1, 2, 1], "rate": 3.5, "about": "Tall, slow and a little vain"},
	"koi": {"name": "Harbour koi", "room": 3, "swim": "cruise", "speed": 8.0, "z": [36, 54], "h": 12, "beat": [0, 1, 2, 1], "rate": 4.0, "about": "Bred in harbour ponds, and knows your face"},
	"lantern": {"name": "Lantern fish", "room": 2, "swim": "cruise", "speed": 5.0, "z": [32, 42], "h": 16, "beat": [0, 1, 2, 1], "rate": 3.0, "about": "Carries its own lamp along the bottom"},
	"ray": {"name": "Halo ray", "room": 4, "swim": "cruise", "speed": 7.0, "z": [44, 58], "h": 14, "beat": [0, 1, 2, 1], "rate": 2.6, "scale": 0.72, "about": "Flies through the water on lit wings"},
	"jelly": {"name": "Moon jelly", "room": 2, "swim": "drift", "speed": 3.0, "z": [38, 58], "h": 24, "beat": [0, 1, 2, 3], "rate": 2.6, "scale": 0.72, "about": "Pulses up, sinks down, thinks nothing"},
	"seahorse": {"name": "Seahorse", "room": 1, "swim": "hover", "speed": 3.0, "z": [32, 46], "h": 20, "beat": [0, 1], "rate": 8.0, "scale": 0.8, "about": "Hangs about among the plants"},
	"crab": {"name": "Red crab", "room": 1, "swim": "crawl", "speed": 6.0, "z": [26, 26], "h": 0, "beat": [0, 1], "rate": 6.0, "scale": 0.75, "about": "Walks the sand and eats what sinks"},
	# wild: caught in space and brought home alive (careers/fishing.gd): you can
	# stock as many as you have caught
	"sprat": {"name": "Frost sprat", "room": 1, "swim": "school", "speed": 13.0, "z": [40, 60], "h": 8, "beat": [0], "rate": 9.0, "scale": 0.40, "wild": true, "about": "Turns all at once, even in a tank"},
	"char": {"name": "Glass char", "room": 3, "swim": "cruise", "speed": 8.0, "z": [38, 56], "h": 10, "beat": [0], "rate": 5.0, "scale": 0.36, "wild": true, "about": "You can see the tank through it"},
	"bream": {"name": "Cloud bream", "room": 2, "swim": "cruise", "speed": 7.0, "z": [38, 56], "h": 10, "beat": [0], "rate": 4.6, "scale": 0.36, "wild": true, "about": "Still faces into the wind it was born in"},
	"carp": {"name": "Cinder carp", "room": 3, "swim": "cruise", "speed": 6.0, "z": [34, 48], "h": 10, "beat": [0], "rate": 4.0, "scale": 0.36, "wild": true, "about": "Keeps the water warm for the others"},
	"silkfin": {"name": "Silkfin", "room": 2, "swim": "cruise", "speed": 5.0, "z": [40, 56], "h": 10, "beat": [0], "rate": 3.6, "scale": 0.36, "wild": true, "about": "Shows its fins to its own reflection"},
	"biter": {"name": "Rivet biter", "room": 2, "swim": "cruise", "speed": 9.0, "z": [32, 46], "h": 10, "beat": [0], "rate": 5.4, "scale": 0.38, "wild": true, "about": "Keep it away from the cabinet hinges"},
}
## What to choose for each part, in the order shown. Colours: water; sand;
## cabinet.
const PARTS := {
	"plants": {"reef": "Coral reef", "kelp": "Kelp forest", "lumen": "Glow garden", "meadow": "Sea meadow", "bare": "Stones only"},
	"piece": {"wreck": "Sunken freighter", "chest": "Treasure chest", "ruins": "Temple ruins", "vent": "Smoking vent", "helmet": "Old helmet", "none": "Nothing"},
	"back": {"open": "Open water", "rocks": "Rock wall", "stars": "Nebula"},
	"air": {"column": "One column", "curtain": "Bubble curtain", "off": "Off"},
	"water": {"lagoon": "Lagoon", "deep": "Deep blue", "mint": "Mint", "violet": "Violet", "rose": "Rose", "clear": "Clear"},
	"sand": {"pale": "Pale sand", "black": "Black sand", "coral": "Coral pink", "blue": "Blue gravel", "snow": "White"},
	"cabinet": {"wood": "Warm wood", "white": "White", "black": "Black", "navy": "Navy", "green": "Forest", "red": "Cherry"},
}
const PART_NAMES := {"plants": "Planting", "piece": "Centrepiece", "back": "Backdrop", "air": "Air", "water": "Water", "sand": "Sand", "cabinet": "Cabinet"}
const COLOURS := {
	"water": {"lagoon": "#2fb4dc", "deep": "#1f62d8", "mint": "#35d6a0", "violet": "#8a54f0", "rose": "#f0609c", "clear": "#b4dcec"},
	"sand": {"pale": "#b89c6c", "black": "#34343c", "coral": "#dc94a0", "blue": "#4c84c4", "snow": "#d0d2d0"},
	"cabinet": {"wood": "#8a5a3a", "white": "#d4d6d4", "black": "#26282e", "navy": "#1e3158", "green": "#2f5e44", "red": "#7e2a2c"},
}
const START := {"fish": {"tetra": 5, "guppy": 3, "angel": 1, "jelly": 1, "crab": 1}, "plants": "reef", "piece": "wreck", "back": "open", "air": "column", "water": "lagoon", "sand": "pale", "cabinet": "wood"}

## What is planted: [model, x, y]; those in SWAY have five poses.
const SWAY := ["kelp", "fern", "grass", "lumen", "anemone"]
const PLANTING := {
	"reef": [["coral_fan", -34, 7], ["coral_tube", -25, 5], ["coral_brain", -35, -4], ["anemone", -24, -7], ["fern", 27, 8], ["coral_fan", 35, 6], ["anemone", 35, -5], ["grass", 4, 9]],
	"kelp": [["kelp", -35, 6], ["kelp", -27, 8], ["kelp", -18, 9], ["kelp", 22, 9], ["kelp", 31, 7], ["kelp", 37, 3], ["grass", -31, -4], ["grass", 27, -5], ["stones", -20, -3], ["fern", 14, 9]],
	"lumen": [["lumen", -34, 5], ["lumen", -23, 8], ["lumen", 24, 8], ["lumen", 35, 4], ["anemone", -31, -5], ["anemone", 28, -5], ["fern", -14, 9], ["lumen", 12, 9]],
	"meadow": [["grass", -34, 6], ["grass", -22, 8], ["grass", -8, 9], ["grass", 8, 9], ["grass", 22, 8], ["grass", 34, 5], ["grass", -31, -5], ["grass", 30, -5], ["fern", -28, 3], ["fern", 27, 3]],
	"bare": [["stones", -28, 4], ["stones", 28, 5], ["coral_brain", 20, -5]],
}
const PIECE_AT := {"wreck": Vector2(0, 0), "chest": Vector2(-2, -1), "ruins": Vector2(1, 3), "vent": Vector2(1, 1), "helmet": Vector2(3, -1)}

var room                           # home_base.gd
var p: Vector2                     # the middle of the cabinet on the floor
var set_up: Dictionary             # what the player chose (saved)
var fish: Array = []               # {k, p, yaw, goal, speed, t, beat, off, full}
var bubbles: Array = []            # {p, v, t, s}
var flakes: Array = []             # {p, t}
var t := 0.0
var rng := RandomNumberGenerator.new()      # its own: nothing in the game depends on it
var air_t := 0.0
var piece_t := 0.0
var shoal := {}                    # school kind -> where it is off to

func _init(home_base, at: Vector2):
	room = home_base
	p = at
	rng.seed = 4207
	set_up = saved(room.g.home.lay())
	restock()

## The tank kept in a base's layout, made good: unknown choices go back to
## how the tank starts, and too many fish are thinned out.
static func saved(lay: Dictionary) -> Dictionary:
	if not lay.get("tank") is Dictionary:
		lay["tank"] = START.duplicate(true)
	var s: Dictionary = lay.tank
	for k in PARTS:
		if not PARTS[k].has(str(s.get(k, ""))):
			s[k] = START[k]
	if not s.get("fish") is Dictionary:
		s["fish"] = START.fish.duplicate()
	var left := ROOM
	for k in (s.fish as Dictionary).keys():
		var n := 0
		if FISH.has(str(k)) and (s.fish[k] is int or s.fish[k] is float):
			n = clampi(int(s.fish[k]), 0, left / int(FISH[k].room))
			left -= n * int(FISH[k].room)
		if n > 0:
			s.fish[k] = n
		else:
			s.fish.erase(k)
	return s

func used() -> int:
	var n := 0
	for k in set_up.fish:
		n += int(set_up.fish[k]) * int(FISH[k].room)
	return n

func count(k: String) -> int:
	return int(set_up.fish.get(k, 0))

func can_add(k: String) -> bool:
	return used() + int(FISH[k].room) <= ROOM and count(k) < alive(k)

## How many of a kind you could stock: the shop's as many as you like, wild
## ones what you have brought home.
func alive(k: String) -> int:
	return int(room.g.fishing.st().live.get(k, 0)) if FISH[k].has("wild") else ROOM

## One more (d 1) or one fewer (d -1) of a kind.
func stock(k: String, d: int) -> bool:
	if (d > 0 and not can_add(k)) or (d < 0 and count(k) < 1):
		return false
	set_up.fish[k] = count(k) + d
	if count(k) < 1:
		set_up.fish.erase(k)
	restock()
	return true

func choose(part: String, key: String) -> bool:
	if not PARTS.has(part) or not PARTS[part].has(key):
		return false
	set_up[part] = key
	bubbles = [] if part in ["piece", "air"] else bubbles
	return true

func colour(part: String) -> Color:
	return Color(str(COLOURS[part][set_up[part]]))

## Put in or take out fish until they match the choice; the rest swim on.
func restock():
	for k in FISH:
		var here: Array = fish.filter(func(f): return f.k == k)
		for i in range(count(k), here.size()):
			fish.erase(here[i])
		for i in range(here.size(), count(k)):
			var sp: Dictionary = FISH[k]
			var at := Vector3(rng.randf_range(-HALF.x, HALF.x), rng.randf_range(-HALF.y, HALF.y), rng.randf_range(sp.z[0], sp.z[1]))
			fish.append({"k": k, "p": at, "yaw": 0.0 if rng.randf() < 0.5 else PI, "goal": at, "speed": 0.0, "t": 0.0,
				"beat": rng.randf() * 4.0, "off": Vector3(rng.randf_range(-13, 13), rng.randf_range(-7, 7), rng.randf_range(-6, 6)), "full": 0.0})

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
	var side := 24.0 if sp.has("wild") else HALF.x      # longer than the shop's: nose and tail stay behind the glass
	f.p = Vector3(clampf(f.p.x, -side, side), clampf(f.p.y, -HALF.y, HALF.y), lo if way == "crawl" else clampf(f.p.z, lo, TOP - 2.0))

static func _turn(a: float, b: float, most: float) -> float:
	return a + clampf(angle_difference(a, b), -most, most)

func chest_open() -> bool:
	return fmod(t, 7.0) > 4.6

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
			"chest":
				piece_t = 0.09 if chest_open() else 0.4
				if chest_open():
					_bubble(Vector3(at.x + rng.randf_range(-5, 5), at.y + 1.0, BED + 9.0))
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
	v.set_tint(SLOT_WOOD, colour("cabinet"), colour("sand"))

## A layer at tank point a (its foot). Nearer the glass draws later.
func _put(v, nm: String, a: Vector3, ang := 0.0, sc := 1.0, tint := Color(0, 0, 0, 1)):
	v.put("vx_ft_" + nm, p + Vector2(a.x, -a.y) * UNIT, ang, sc, tint, base + a.z * UNIT, p.y + 0.2 - a.y * 0.008)

var base := 0.0                    # the floor's height here

## Everything but the cabinet, which is one of the room's props.
func draw(v):
	base = room.depth.rise(p) if room.depth != null else 0.0
	tints(v)
	var back := str(set_up.back)
	_put(v, "back_" + back, Vector3(0, 11.0 if back != "rocks" else 9.0, 22))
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
		_put(v, "c_" + pc + ("_1" if pc == "chest" and chest_open() else ""), Vector3(at.x, at.y, BED + 0.8))
	for f in fish:
		var sp: Dictionary = FISH[f.k]
		var beat: Array = sp.beat
		var sc := float(sp.get("scale", 1.0))
		if sp.has("wild"):
			FishBody.put(v, f.k, p + Vector2(f.p.x, -f.p.y) * UNIT, -float(f.yaw), {"beat": float(f.beat) * 1.2, "scale": sc, "lift": base + f.p.z * UNIT, "order": p.y + 0.2 - f.p.y * 0.008})
			continue
		_put(v, "%s_%d" % [f.k, beat[int(f.beat) % beat.size()]], f.p - Vector3(0, 0, float(sp.h) * 0.5 * sc), -float(f.yaw) if sp.swim != "crawl" and sp.swim != "drift" else 0.0, sc)
	for b in bubbles:
		_put(v, "bubble_%d" % (0 if b.t < 0.5 else 1 if b.t < 1.3 else 2 if sin(b.s) > 0.4 else 1), b.p)
	for q in flakes:
		_put(v, "flake", q.p)
	v.put("vx_ft_glass", p, 0.0, 1.0, Color(SLOT_WATER / 255.0, 0, 0, 1), base, p.y + 0.5)
	var c := colour("water").lerp(Color.WHITE, 0.3)
	v.add_light(p + Vector2(0, 8), 60.0, 105.0, c, 0.6 + 0.1 * sin(t * 1.7) + 0.06 * sin(t * 4.1))

# ----------------------------------------------------- the panel beside it

## A little window on one model, so you see what you are choosing.
class Pic extends Control:
	var vox
	var kind: String
	var t := 0.0

	func _init(k: String):
		kind = k
		custom_minimum_size = Vector2(58, 40)
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		vox = Voxel.new(null)
		vox.draw_fn = show_it
		vox.view_tan = tan(deg_to_rad(FootZoom.VIEW_DEG))
		vox.material.set_shader_parameter("amb_col", Color(0.62, 0.7, 0.8))
		add_child(vox)

	func _process(dt: float):
		t += dt
		if FISH[kind].has("wild"):
			var w := size.x * 0.52 / FishBody.length(vox, kind)
			vox.scale = Vector2(w, w * cos(deg_to_rad(FootZoom.VIEW_DEG)))
			vox.position = size * 0.5
			vox.queue_redraw()
			return
		var s = vox.sprite("vx_ft_%s_0" % kind)
		if s == null:
			return
		var z := minf(size.x * 0.8 / (float(s.w) * UNIT), size.y * 0.85 / (float(s.h) * 0.4 * UNIT + float(s.depth) * 0.55 * UNIT))
		vox.scale = Vector2(z, z * cos(deg_to_rad(FootZoom.VIEW_DEG)))
		vox.position = size * 0.5
		vox.queue_redraw()

	func show_it(v):
		var sp: Dictionary = FISH[kind]
		if sp.has("wild"):
			FishBody.put(v, kind, Vector2.ZERO, 0.0, {"beat": t * float(sp.rate)})
			return
		var s = v.sprite("vx_ft_%s_0" % kind)
		var beat: Array = sp.beat
		v.put("vx_ft_%s_%d" % [kind, beat[int(t * float(sp.rate) * 0.7) % beat.size()]], Vector2.ZERO, 0.0, 1.0, Color(0, 0, 0, 1), -float(s.depth) * 0.5 * UNIT)

class TankPanel extends CharPanels.Base:
	var tab := "fish"

	func _init(game, r):
		super(game, r)

	func accent() -> Color:
		return Color("#2fb4dc")

	func icon_name() -> String:
		return "drop"

	func kiosk_tabs() -> Array:
		return [["fish", "Fish"], ["scene", "Scene"], ["colours", "Colours"]]

	func kiosk_tab() -> String:
		return tab

	func pick_tab(id: String):
		tab = id
		rebuild()

	func rebuild():
		var tank = room.tank
		var keep := scroll.scroll_vertical
		clear()
		heading("FISH TANK", "Space used: %d of %d" % [tank.used(), ROOM])
		match tab:
			"fish":
				for k in FISH:
					if tank.alive(k) > 0:
						fish_row(tank, k)
				if not FISH.keys().any(func(k): return FISH[k].has("wild") and tank.alive(k) > 0):
					box.add_child(para("Fish you catch in space can live here too: land one and choose \"For the tank\".", g.ui.C_DIM))
			"scene":
				for part in ["plants", "piece", "back", "air"]:
					choices(tank, part)
			"colours":
				for part in ["water", "sand", "cabinet"]:
					choices(tank, part)
		action("Feed the fish", func():
			tank.feed()
			g.audio.play("tick", Vector2.ZERO), tank.fish.is_empty())
		(func(): scroll.scroll_vertical = keep).call_deferred()

	func fish_row(tank, k: String):
		var sp: Dictionary = FISH[k]
		var n: int = tank.count(k)
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_theme_constant_override("separation", 0)
		words.add_child(g.ui.lbl(str(sp.name), 8, g.ui.C_TEXT if n > 0 else g.ui.C_DIM))
		words.add_child(para("%s. Takes %d." % [sp.about, sp.room], g.ui.C_DIM))
		var less: Button = g.ui.btn("-", func(): change(tank, k, -1), n < 1)
		var more: Button = g.ui.btn("+", func(): change(tank, k, 1), not tank.can_add(k), "" if tank.can_add(k) else ("You have no more of them" if tank.count(k) >= tank.alive(k) else "The tank is full"))
		for b in [less, more]:
			b.custom_minimum_size = Vector2(44, 44) if g.touch else Vector2(28, 28)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var num: Label = g.ui.lbl(str(n), 8, accent().lightened(0.4) if n > 0 else g.ui.C_DIM)
		num.custom_minimum_size.x = 18
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row([Pic.new(k), words, less, num, more])

	func change(tank, k: String, d: int):
		if tank.stock(k, d):
			g.audio.play("tick", Vector2.ZERO)
			rebuild()

	func choices(tank, part: String):
		box.add_child(Kiosk.caps(g, str(PART_NAMES[part]), accent().lightened(0.35)))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 6)
		for key in PARTS[part]:
			var on := str(tank.set_up[part]) == str(key)
			var b: Button = g.ui.btn(str(PARTS[part][key]), func(): pick(tank, part, key))
			b.add_theme_stylebox_override("normal", Kiosk.bar("sel" if on else "off", accent()))
			if on:
				b.add_theme_color_override("font_color", Color.WHITE)
			if COLOURS.has(part):
				b.icon = swatch(Color(str(COLOURS[part][key])))
			if g.touch:
				b.custom_minimum_size.y = 44
			flow.add_child(b)
		box.add_child(flow)

	func pick(tank, part: String, key: String):
		if tank.choose(part, key):
			g.audio.play("tick", Vector2.ZERO)
			if part == "water":
				room.tank_lit()
			rebuild()

	static func swatch(c: Color) -> Texture2D:
		var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
		img.fill(c.lightened(0.35))
		img.fill_rect(Rect2i(1, 1, 12, 12), c)
		return ImageTexture.create_from_image(img)
