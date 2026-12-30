extends RefCounted
## What each personal gun does that you can see: its own muzzle blast, round
## and hit (frames of real voxel fire, like the ship explosions in
## art/blasts.gd), how it jumps in your hands and settles, and how it is
## reloaded. One per on-foot scene, as scene.gfx.
## Looks only: it never touches damage, aim or timing.
## The models (vx_gfx_<gun>_m*, _r*, _h*, _mag) and where each muzzle is
## (gun_fx.json) come from art/voxel/pipeline/gun_fx.py.
##
## MOVES, a row per gun:
##   blast, hit: seconds its muzzle blast and its hit last
##   back: how far it jumps back (world units), up: how far the muzzle climbs,
##   turn: how far it swings (radians), settle: how fast it comes back
##   after: what it does between shots (AFTER), load: how it is reloaded
##   (LOAD), light: the light of its blast

const Rig := preload("res://src/onfoot/rig.gd")
const GunMods := preload("res://src/onfoot/gun_mods.gd")
const PX := 0.75                 # a fine voxel in world units
const BACK := 10.0               # gun_fx.py: voxels behind the muzzle in a blast
const CLIMB := 80.0
const TOP := 120                 # hits at once
const NONE := Color(0, 0, 0, 1)

const MOVES := {
	# grown, not made: a Vharr gunner's (brood.gd)
	"vh_spine": {"blast": 0.12, "hit": 0.24, "back": 2.0, "up": 0.8, "turn": 0.0, "settle": 14.0, "load": "none", "light": "#ff5a3a"},
	# the named outlaws' own
	"lastrites": {"blast": 0.3, "hit": 0.36, "back": 5.0, "up": 3.6, "turn": 0.07, "settle": 8.0, "after": "lever", "load": "rounds", "light": "#60c0ff"},
	"turncoat": {"blast": 0.2, "hit": 0.26, "back": 4.4, "up": 1.0, "turn": 0.12, "settle": 7.0, "after": "whirr", "load": "disc", "light": "#ffc060"},
	"hushmoney": {"blast": 0.14, "hit": 0.22, "back": 1.4, "up": 0.6, "turn": 0.0, "settle": 13.0, "load": "mag", "light": "#ffcf70"},
	"clearday": {"blast": 0.3, "hit": 0.34, "back": 6.5, "up": 1.6, "turn": 0.0, "settle": 4.5, "after": "vent", "load": "cell", "light": "#60d0ff"},
	"firefly": {"blast": 0.1, "hit": 0.2, "back": 1.2, "up": 0.5, "turn": 0.04, "settle": 18.0, "after": "shiver", "load": "none", "light": "#ffb040"},
	"bitterroot": {"blast": 0.2, "hit": 0.4, "back": 2.8, "up": 1.4, "turn": 0.07, "settle": 8.0, "after": "gulp", "load": "none", "light": "#ffb030"},
	"lullaby": {"blast": 0.13, "hit": 0.24, "back": 2.4, "up": 0.9, "turn": 0.06, "settle": 14.0, "after": "shiver", "load": "none", "light": "#b070ff"},
	# Kessler
	"pistol": {"blast": 0.09, "hit": 0.16, "back": 2.6, "up": 1.6, "turn": 0.05, "settle": 13.0, "load": "mag", "light": "#ffc060"},
	"revolver": {"blast": 0.2, "hit": 0.28, "back": 5.2, "up": 4.4, "turn": 0.16, "settle": 6.5, "load": "ring", "light": "#ffb050"},
	"smg": {"blast": 0.06, "hit": 0.12, "back": 1.6, "up": 0.5, "turn": 0.03, "settle": 22.0, "after": "judder", "load": "mag", "light": "#ffd890"},
	"rifle": {"blast": 0.1, "hit": 0.2, "back": 2.8, "up": 1.0, "turn": 0.03, "settle": 15.0, "load": "mag", "light": "#ffae4a"},
	"gravedigger": {"blast": 0.3, "hit": 0.36, "back": 5.0, "up": 3.0, "turn": 0.07, "settle": 8.0, "after": "lever", "load": "rounds", "light": "#ff8a30"},
	# Atlas
	"oathkeeper": {"blast": 0.11, "hit": 0.2, "back": 3.8, "up": 2.2, "turn": 0.03, "settle": 11.0, "load": "mag", "light": "#ffdc90"},
	"rampart": {"blast": 0.11, "hit": 0.2, "back": 3.0, "up": 0.7, "turn": 0.0, "settle": 17.0, "load": "mag", "light": "#ffdc90"},
	"longbow": {"blast": 0.3, "hit": 0.34, "back": 6.5, "up": 1.2, "turn": 0.0, "settle": 4.5, "after": "vent", "load": "cell", "light": "#6affa0"},
	"avalanche": {"blast": 0.16, "hit": 0.18, "back": 4.4, "up": 1.4, "turn": 0.05, "settle": 14.0, "after": "judder", "load": "drum", "light": "#ffd080"},
	"goliath": {"blast": 0.55, "hit": 0.8, "back": 11.0, "up": 5.0, "turn": 0.08, "settle": 3.4, "load": "breech", "light": "#ffb050"},
	# Rustbanner
	"shotgun": {"blast": 0.28, "hit": 0.18, "back": 6.5, "up": 3.2, "turn": 0.06, "settle": 8.0, "after": "pump", "load": "rounds", "light": "#ff9a40"},
	"stubhorn": {"blast": 0.26, "hit": 0.18, "back": 6.0, "up": 5.4, "turn": 0.22, "settle": 6.0, "load": "break", "light": "#ff9a40"},
	"rivetdog": {"blast": 0.08, "hit": 0.18, "back": 2.2, "up": 0.0, "turn": 0.02, "settle": 20.0, "after": "judder", "load": "mag", "light": "#ffc070"},
	"cinderjaw": {"blast": 0.09, "hit": 0.24, "back": 0.8, "up": 0.2, "turn": 0.02, "settle": 9.0, "after": "shiver", "load": "tank", "light": "#ff8030"},
	"flywheel": {"blast": 0.2, "hit": 0.26, "back": 4.4, "up": 0.6, "turn": 0.12, "settle": 7.0, "after": "whirr", "load": "disc", "light": "#ffd080"},
	# Vharr: they flinch and swallow
	"spitter": {"blast": 0.2, "hit": 0.4, "back": 2.8, "up": 1.0, "turn": 0.07, "settle": 8.0, "after": "gulp", "load": "none", "light": "#60ff60"},
	"gazer": {"blast": 0.1, "hit": 0.2, "back": 1.2, "up": 0.3, "turn": 0.04, "settle": 18.0, "after": "shiver", "load": "none", "light": "#60ff60"},
	"ribcage": {"blast": 0.2, "hit": 0.42, "back": 5.4, "up": 2.0, "turn": 0.08, "settle": 7.0, "after": "gulp", "load": "none", "light": "#ff4030"},
	"brood": {"blast": 0.3, "hit": 0.6, "back": 4.2, "up": 2.6, "turn": 0.1, "settle": 5.0, "after": "gulp", "load": "none", "light": "#60ff60"},
	"maw": {"blast": 0.13, "hit": 0.24, "back": 2.4, "up": 0.6, "turn": 0.06, "settle": 14.0, "after": "shiver", "load": "none", "light": "#ff4030"},
	# Gilded Barrel: a little theatre
	"highroller": {"blast": 0.22, "hit": 0.34, "back": 4.6, "up": 4.0, "turn": 0.14, "settle": 6.5, "load": "twirl", "light": "#ffd050"},
	"sixkings": {"blast": 0.16, "hit": 0.22, "back": 3.6, "up": 2.8, "turn": 0.1, "settle": 11.0, "load": "twirl", "light": "#ffd050"},
	"jadefang": {"blast": 0.1, "hit": 0.22, "back": 2.2, "up": 0.7, "turn": 0.03, "settle": 17.0, "load": "mag", "light": "#50ffd8"},
	"longodds": {"blast": 0.3, "hit": 0.32, "back": 5.6, "up": 2.4, "turn": 0.03, "settle": 6.0, "after": "bolt", "load": "mag", "light": "#ffd050"},
	"dragonmouth": {"blast": 0.45, "hit": 0.36, "back": 8.5, "up": 4.6, "turn": 0.1, "settle": 4.5, "load": "breech", "light": "#ff7a20"},
	# Umbra: hardly anything moves
	"whisper": {"blast": 0.14, "hit": 0.22, "back": 1.4, "up": 0.6, "turn": 0.0, "settle": 13.0, "load": "mag", "light": "#7a50d0"},
	"shroud": {"blast": 0.07, "hit": 0.14, "back": 0.9, "up": 0.2, "turn": 0.01, "settle": 22.0, "load": "mag", "light": "#7a50d0"},
	"hex": {"blast": 0.18, "hit": 0.4, "back": 2.4, "up": 0.8, "turn": 0.0, "settle": 8.0, "after": "vent", "load": "cell", "light": "#b070ff"},
	"harrow": {"blast": 0.16, "hit": 0.34, "back": 1.8, "up": 0.0, "turn": 0.0, "settle": 6.0, "load": "string", "light": "#7a50d0"},
	"nightfall": {"blast": 0.24, "hit": 0.36, "back": 4.0, "up": 1.2, "turn": 0.02, "settle": 7.0, "after": "bolt", "load": "mag", "light": "#8a5aff"},
	# WarTech: everything shakes
	"lmg": {"blast": 0.08, "hit": 0.18, "back": 2.0, "up": 0.6, "turn": 0.04, "settle": 18.0, "after": "judder", "load": "belt", "light": "#ff8a4a"},
	"knuckle": {"blast": 0.24, "hit": 0.3, "back": 5.6, "up": 3.4, "turn": 0.1, "settle": 7.5, "load": "mag", "light": "#ff9a50"},
	"warhound": {"blast": 0.13, "hit": 0.26, "back": 3.8, "up": 1.6, "turn": 0.05, "settle": 12.0, "load": "mag", "light": "#ff9a50"},
	"ironclad": {"blast": 0.28, "hit": 0.2, "back": 6.0, "up": 1.6, "turn": 0.03, "settle": 7.0, "after": "pump", "load": "rounds", "light": "#ff9a50"},
	"cerberus": {"blast": 0.42, "hit": 0.75, "back": 6.5, "up": 3.0, "turn": 0.1, "settle": 4.0, "load": "breech", "light": "#ffa050"},
	# Optimus: tools
	"machpistol": {"blast": 0.07, "hit": 0.12, "back": 2.0, "up": 1.4, "turn": 0.06, "settle": 18.0, "load": "mag", "light": "#ffd860"},
	"launcher": {"blast": 0.3, "hit": 0.75, "back": 5.8, "up": 2.8, "turn": 0.06, "settle": 6.0, "load": "ring", "light": "#fff0d8"},
	"arcwelder": {"blast": 0.08, "hit": 0.14, "back": 0.5, "up": 0.0, "turn": 0.0, "settle": 10.0, "after": "shiver", "load": "tank", "light": "#80c8ff"},
	"piledriver": {"blast": 0.26, "hit": 0.36, "back": 8.5, "up": 0.4, "turn": 0.03, "settle": 6.0, "after": "ram", "load": "tank", "light": "#fff0d8"},
	"sapper": {"blast": 0.2, "hit": 0.75, "back": 3.0, "up": 1.6, "turn": 0.04, "settle": 9.0, "load": "disc", "light": "#fff0d8"},
	# Helix: no kick to speak of, coils that ring
	"volt": {"blast": 0.1, "hit": 0.2, "back": 1.4, "up": 0.8, "turn": 0.03, "settle": 16.0, "load": "cell", "light": "#70e8ff"},
	"echo": {"blast": 0.16, "hit": 0.3, "back": 1.8, "up": 0.2, "turn": 0.0, "settle": 14.0, "after": "ring", "load": "cell", "light": "#70e8ff"},
	"frostline": {"blast": 0.1, "hit": 0.3, "back": 0.4, "up": 0.0, "turn": 0.0, "settle": 10.0, "after": "shiver", "load": "tank", "light": "#c0e4ff"},
	"prism": {"blast": 0.24, "hit": 0.34, "back": 3.0, "up": 0.6, "turn": 0.0, "settle": 6.0, "after": "ring", "load": "cell", "light": "#fff0c0"},
	"coilstorm": {"blast": 0.1, "hit": 0.2, "back": 1.0, "up": 0.2, "turn": 0.04, "settle": 16.0, "after": "shiver", "load": "drum", "light": "#70e8ff"},
	# Corvane: one movement, no waste
	"dmr": {"blast": 0.26, "hit": 0.32, "back": 5.4, "up": 1.8, "turn": 0.02, "settle": 6.5, "after": "bolt", "load": "mag", "light": "#a0d8ff"},
	"magistrate": {"blast": 0.2, "hit": 0.3, "back": 3.8, "up": 5.0, "turn": 0.05, "settle": 5.0, "load": "ring", "light": "#ffe9b0"},
	"verdict": {"blast": 0.11, "hit": 0.24, "back": 2.4, "up": 0.8, "turn": 0.0, "settle": 18.0, "load": "mag", "light": "#ffe9b0"},
	"gavel": {"blast": 0.32, "hit": 0.4, "back": 7.5, "up": 2.4, "turn": 0.02, "settle": 6.0, "after": "pump", "load": "rounds", "light": "#ffe9b0"},
	"nightjar": {"blast": 0.12, "hit": 0.14, "back": 1.2, "up": 0.3, "turn": 0.0, "settle": 20.0, "load": "mag", "light": "#8aa0d0"},
	# never sold
	"energy": {"blast": 0.3, "hit": 0.55, "back": 4.4, "up": 1.4, "turn": 0.03, "settle": 6.0, "after": "ring", "load": "cell", "light": "#b070ff"},
	"caromel": {"blast": 0.12, "hit": 0.22, "back": 2.8, "up": 2.0, "turn": 0.08, "settle": 12.0, "load": "mag", "light": "#ffb36a"},
	"arc9": {"blast": 0.24, "hit": 0.32, "back": 4.0, "up": 1.0, "turn": 0.02, "settle": 7.0, "after": "vent", "load": "cell", "light": "#70e8ff"},
	"scatterhawk": {"blast": 0.2, "hit": 0.2, "back": 4.8, "up": 2.0, "turn": 0.06, "settle": 10.0, "load": "mag", "light": "#ff7a50"},
	"leech": {"blast": 0.08, "hit": 0.2, "back": 1.4, "up": 0.3, "turn": 0.03, "settle": 18.0, "after": "gulp", "load": "none", "light": "#ff3040"},
	"maul": {"blast": 0.32, "hit": 0.26, "back": 7.0, "up": 2.6, "turn": 0.1, "settle": 9.0, "after": "judder", "load": "drum", "light": "#ff8a40"},
	"reliquary": {"blast": 0.36, "hit": 0.42, "back": 5.0, "up": 1.0, "turn": 0.0, "settle": 5.0, "after": "ring", "load": "cell", "light": "#c9a0ff"},
}

## What the hands do between shots: [seconds after the shot, how long].
const AFTER := {"pump": [0.22, 0.3], "bolt": [0.24, 0.38], "lever": [0.14, 0.34], "vent": [0.12, 0.5], "gulp": [0.06, 0.32], "ram": [0.2, 0.42], "ring": [0.0, 0.4]}

static var tips := {}

var s                            # the scene
var g
var hits: Array = []             # {gun, p, z, a, t0, sc}
var side := 1.0                  # which way the next kick swings
var shot_t := -9.0               # when you last fired, and with what
var shot_gun := ""
var strong := 1.0
var was := 0.0                   # your reload last frame

func _init(scene):
	s = scene

## The muzzle of a gun, from the middle of whoever holds it: forward, to the
## right, up, in world units.
static func tip(gun: String) -> Vector3:
	if tips.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://assets/voxel/gun_fx.json"))
		tips = d if d is Dictionary else {"": []}
	var a: Array = tips.get(gun, [])
	return Vector3(float(a[0]), -float(a[1]), float(a[2])) * PX if a.size() == 3 else Vector3(20, 0, 14.5)

static func has(gun: String) -> bool:
	return MOVES.has(gun)

static func light(gun: String) -> Color:
	return Color(str(MOVES[gun].light))

## Load a gun's effects before it is first fired.
func want(gun: String):
	g = s.g
	if g == null or g.smoke or g.get("loader") == null or not MOVES.has(gun):
		return
	for n in g.loader.names_with(["vx_gfx_%s_" % gun]):
		s.acts.want(n)

# -------------------------------------------------------------------- events

## You fired: k is how much of a shot it was (a full charge is more).
func fired(gun: String, k := 1.0):
	shot_t = float(s.t)
	shot_gun = gun
	strong = k
	side = -side

## How long a muzzle blast shows.
static func blast_time(gun: String) -> float:
	return float(MOVES[gun].blast) if MOVES.has(gun) else 0.07

## A round struck at p, flying along a. False: no hit of its own.
func hit(gun: String, p: Vector2, a: float, z: float, sc := 1.0) -> bool:
	if not MOVES.has(gun):
		return false
	# a crowd of pellets in one place reads as one hit
	for h in hits:
		if h.gun == gun and float(s.t) - float(h.t0) < 0.03 and (h.p as Vector2).distance_to(p) < 5.0:
			return true
	if hits.size() >= TOP:
		hits.pop_front()
	hits.append({"gun": gun, "p": p, "z": z, "a": a, "t0": float(s.t), "sc": sc, "dur": float(MOVES[gun].hit)})
	return true

func step(_dt: float):
	hits = hits.filter(func(h): return float(s.t) - float(h.t0) < float(h.dur))
	_reload_bits()

## The empty one drops, the new one comes up from the belt.
func _reload_bits():
	g = s.g
	var left := float(s.player.reload)
	if left > 0.0 and g != null:
		var gun := str(g.personal.gun().get("key", ""))
		var full := maxf(0.05, float(s.stats().reload))
		var u := 1.0 - left / full
		var w := 1.0 - was / full if was > 0.0 else 0.0
		var how := str(MOVES.get(gun, {}).get("load", "none"))
		var d := Vector2.from_angle(float(s.player.face))
		var out := d.orthogonal()
		var at: Vector2 = (s.player.p as Vector2) + d * 9.0
		if how in ["ring", "twirl", "break"] and w < 0.16 and u >= 0.16:
			# spent brass tipped out by the handful
			for i in range(2 if how == "break" else 6):
				s.acts.bit("casing", at, 15.0, (-d if how == "break" else out).rotated(s.acts.rng.randf_range(-0.6, 0.6)) * s.acts.rng.randf_range(12.0, 42.0), s.acts.rng.randf_range(10.0, 60.0), 1.6, 1.0, "vx_act_shell" if how == "break" or gun == "launcher" else "vx_act_casing")
		elif how in ["mag", "drum", "belt", "cell", "tank"] and w < 0.14 and u >= 0.14:
			s.acts.bit("", at, 13.0, out * 16.0 + d * 4.0, 8.0, 2.6, 1.0, "vx_gfx_%s_mag" % gun)
			if how in ["cell", "tank"]:
				s.acts.smoke(at, 14.0, 0.4)
	was = left

# --------------------------------------------------------------- in the hands

static func bump(u: float) -> float:
	return sin(clampf(u, 0.0, 1.0) * PI)

## Where your gun is right now against where the arms hold it: {back, up,
## turn}: world units back towards you, up, and radians round the grip.
func pose(calm := false) -> Dictionary:
	var out := {"back": 0.0, "up": 0.0, "turn": 0.0}
	g = s.g
	if g == null:
		return out
	var gun := str(g.personal.gun().get("key", ""))
	if not MOVES.has(gun) or calm:
		return out
	var m: Dictionary = MOVES[gun]
	var age := float(s.t) - shot_t
	if gun == shot_gun and age < 1.4:
		var k := exp(-age * float(m.settle)) * strong
		out.back = float(m.back) * k
		out.up = float(m.up) * k * minf(1.0, age * 30.0)      # the muzzle climbs a moment after the push
		out.turn = float(m.turn) * k * side
		_after(str(m.get("after", "")), age, out)
	var left := float(s.player.reload)
	if left > 0.0:
		_loading(str(m.load), 1.0 - left / maxf(0.05, float(s.stats().reload)), out)
	return out

func _after(how: String, age: float, out: Dictionary):
	var now := float(s.t)
	match how:
		"judder":
			var k := exp(-age * 9.0)
			out.turn += 0.035 * sin(now * 95.0) * k
			out.up += 0.5 * sin(now * 71.0) * k
			return
		"shiver":
			var k := exp(-age * 7.0)
			out.back += 0.6 * sin(now * 120.0) * k
			out.turn += 0.02 * sin(now * 83.0) * k
			return
		"whirr":
			out.turn += 0.03 * sin(now * 60.0) * exp(-age * 3.0)
			return
	if not AFTER.has(how):
		return
	var u := (age - float(AFTER[how][0])) / float(AFTER[how][1])
	if u <= 0.0 or u >= 1.0:
		return
	match how:
		"pump":          # hauled back, shoved home
			out.back += 4.2 * bump(u * 2.0) if u < 0.5 else -2.4 * bump(u * 2.0 - 1.0)
			out.turn += 0.05 * bump(u)
		"bolt":          # rolled over, drawn, closed
			out.turn += 0.2 * bump(u)
			out.back += 2.4 * bump(u * 2.0 - 0.5)
		"lever":         # swung down and snapped shut
			out.turn += 0.42 * bump(u)
			out.up -= 2.2 * bump(u)
		"vent":          # held a hand's breadth low while it cools
			out.up -= 1.8 * bump(u)
			out.back += 0.8 * bump(u)
		"gulp":          # it swallows
			out.back += 1.8 * sin(u * TAU * 1.5) * (1.0 - u)
			out.up += 1.2 * sin(u * TAU) * (1.0 - u)
		"ram":           # the ram is dragged back into its barrel
			out.back -= 3.4 * bump(minf(1.0, u * 2.4))
			out.back += 2.6 * bump(u * 1.7 - 0.7)
		"ring":          # the coils ring on
			out.turn += 0.03 * sin(age * 70.0) * (1.0 - u)
			out.up += 0.5 * sin(age * 52.0) * (1.0 - u)

func _loading(how: String, u: float, out: Dictionary):
	match how:
		"mag", "cell":
			out.turn += 0.16 * bump((u - 0.05) / 0.6)
			out.up += 2.2 * bump((u - 0.52) / 0.14)             # slapped home from below
			out.back += 2.4 * bump((u - 0.72) / 0.16)           # the slide
		"drum", "belt", "tank":
			out.turn += 0.24 * bump((u - 0.05) / 0.7)
			out.up -= 2.4 * bump((u - 0.08) / 0.6)
			out.up += 2.6 * bump((u - 0.6) / 0.14)
			out.back += 3.0 * bump((u - 0.78) / 0.16)
		"rounds":        # thumbed in one at a time
			out.turn += 0.3 * bump((u - 0.04) / 0.9)
			if u > 0.12 and u < 0.82:
				out.up += 1.1 * absf(sin(u * PI * 7.0))
			out.back += 3.2 * bump((u - 0.84) / 0.14)
		"ring":
			out.turn -= 0.5 * bump((u - 0.04) / 0.62)
			out.up += 2.6 * bump((u - 0.1) / 0.14)
			out.turn += 0.22 * bump((u - 0.66) / 0.14)          # flicked shut
		"twirl":         # flicked shut, then once round the finger
			out.turn -= 0.5 * bump((u - 0.04) / 0.5)
			out.up += 2.6 * bump((u - 0.1) / 0.14)
			if u > 0.66:
				var q := clampf((u - 0.66) / 0.3, 0.0, 1.0)
				out.turn += TAU * q * q * (3.0 - 2.0 * q)
				out.up += 3.0 * bump(q)
		"break":
			out.turn += 0.55 * bump((u - 0.04) / 0.7)
			out.up -= 3.0 * bump((u - 0.06) / 0.6)
			out.up += 3.0 * bump((u - 0.72) / 0.14)
		"breech":        # stood on its end, one shell dropped in, slammed
			out.turn += 0.34 * bump((u - 0.04) / 0.8)
			out.up -= 3.4 * bump((u - 0.05) / 0.75)
			out.back += 4.4 * bump((u - 0.8) / 0.16)
		"string":        # foot in the stirrup, haul
			out.up -= 4.0 * bump(u / 0.62)
			out.back += 5.0 * bump((u - 0.2) / 0.34)
		"disc":
			out.turn -= 0.3 * bump((u - 0.05) / 0.7)
			out.turn += 0.16 * sin(u * 60.0) * bump((u - 0.7) / 0.28)

## pose() laid on a gun held at p, facing: [where to draw it, angle, lift].
## Guns swing round the hand on the grip, not round the wearer.
static func placed(k: Dictionary, gun: String, p: Vector2, face: float, sc := 1.0) -> Array:
	var turn := float(k.turn)
	var q := p - Vector2.from_angle(face) * float(k.back) * sc
	if turn != 0.0:
		var hand := Vector2(8.0, maxf(0.0, tip(gun).y)) * sc
		q += hand.rotated(face) - hand.rotated(face + turn)
	return [q, face + turn, float(k.up) * sc]

# ---------------------------------------------------------------------- draw

## A round of its own in flight. False: it has none.
func draw_round(v, b: Dictionary, lift: float) -> bool:
	var gun := str(b.get("gun", ""))
	if gun == "" or not v.has_sprite("vx_gfx_%s_r0" % gun):
		return false
	var three: bool = v.has_sprite("vx_gfx_%s_r1" % gun)
	var n := "vx_gfx_%s_r%d" % [gun, int(float(s.t) * 30.0) % 3 if three else 0]
	var sp: Dictionary = v.sprite(n)
	var dir: Vector2 = (b.v as Vector2).normalized()
	if not b.has("o"):
		b["o"] = b.p
	var at := tip(gun)
	var u := clampf((b.p as Vector2).distance_to(b.o) / CLIMB, 0.0, 1.0)
	var p: Vector2 = (b.p as Vector2) - dir * float(sp.w) * 0.5 * PX + Vector2(-dir.y, dir.x) * at.y * (1.0 - u)
	var sc := 0.75 if str(b.get("shot", "")) == "pellet" else 1.0
	v.put(n, p, dir.angle(), sc, NONE, lerpf(at.z, lift, u) + s.ground_lift(b.p) - float(sp.depth) * 0.5 * PX * sc, p.y + 8.0)
	return true

## What a shot too fast to see leaves in the air: its own round, end to end,
## coming apart as it fades. False: it has none.
func draw_trail(v, tr: Dictionary, lift: float) -> bool:
	var n := "vx_gfx_%s_r0" % str(tr.get("gun", ""))
	if not v.has_sprite(n):
		return false
	var sp: Dictionary = v.sprite(n)
	var ab: Vector2 = (tr.b as Vector2) - (tr.a as Vector2)
	var gap := float(sp.w) * PX * 0.92
	var k := float(tr.t) / 0.3
	var many := mini(18, int(ab.length() / gap))
	for i in range(many):
		var p: Vector2 = (tr.a as Vector2) + ab.normalized() * gap * (i + 0.5)
		if s.visible_at(p, 30.0):
			v.put(n, p, ab.angle(), 0.25 + 0.75 * k, NONE, lift + s.ground_lift(p) - float(sp.depth) * 0.5 * PX, p.y + 7.0)
	return true

## A muzzle blast. False: a bare muzzle, no gun of these.
func draw_blast(v, f: Dictionary) -> bool:
	var gun := str(f.get("gun", ""))
	var n := "vx_gfx_%s_m%d" % [gun, clampi(int((1.0 - float(f.t) / float(f.t0)) * 5.0), 0, 4)]
	if gun == "" or not v.has_sprite(n):
		return false
	var sp: Dictionary = v.sprite(n)
	var at := tip(gun)
	if f.has("who") and s.get("rolls") != null and s.rolls.motion.kind == "glide" and (f.who as Vector2).distance_to(s.player.p) < 1.0:
		at += s.rolls.glide.shift(str(s.stats().get("hold", "rifle")) == "rifle")      # yours, from the hip
	at.x += float(f.get("far", 0.0))           # a longer barrel or a silencer (gun_mods.gd)
	var d := Vector2.from_angle(float(f.a))
	var k := float(f.get("k", 1.0))
	var who: Vector2 = f.get("who", (f.p as Vector2) - d * at.x)
	var p := who + d * (at.x + (float(sp.w) * 0.5 - BACK) * PX * k) + Vector2(-d.y, d.x) * at.y
	v.put(n, p, float(f.a), k, NONE, at.z + s.ground_lift(f.p) - float(sp.depth) * 0.5 * PX * k, p.y + 8.5)
	return true

## Where the end of your barrel is on the screen (room space, lifted).
func muzzle_at() -> Vector2:
	var gun: Dictionary = s.g.personal.gun()
	var at := tip(str(gun.get("key", "")))
	at.x += float(GunMods.reach(gun))
	if s.get("rolls") != null and s.rolls.motion.kind == "glide":
		at += s.rolls.glide.shift(str(s.stats().get("hold", "rifle")) == "rifle")
	return s.player.p + Vector2(at.x, at.y).rotated(float(s.player.face)) - Vector2(0, (at.z + s.ground_lift(s.player.p) + s.floor_rise(s.player.p)) * s.vox.view_tan)

func draw(v):
	for h in hits:
		if not s.visible_at(h.p, 40.0):
			continue
		var u := (float(s.t) - float(h.t0)) / float(h.dur)
		var n := "vx_gfx_%s_h%d" % [h.gun, clampi(int(u * 5.0), 0, 4)]
		if not v.has_sprite(n):
			continue
		var sp: Dictionary = v.sprite(n)
		v.put(n, h.p, float(h.a), float(h.sc), NONE, s.ground_lift(h.p) + float(h.z) - float(sp.depth) * 0.5 * PX * float(h.sc), (h.p as Vector2).y + 9.0)
		v.add_light(h.p, float(h.z), float(sp.w) * 1.6 * float(h.sc), light(h.gun), 1.3 * (1.0 - u))
	_draw_load(v)

## Where a beam gun is burning, for as long as it is on.
func draw_end(v, p: Vector2, a: float, z: float):
	var n := "vx_gfx_%s_h%d" % [shot_gun, 1 + int(float(s.t) * 24.0) % 3]
	if v.has_sprite(n):
		v.put(n, p, a, 0.85 + 0.15 * sin(float(s.t) * 50.0), NONE, z - float(v.sprite(n).depth) * 0.5 * PX, p.y + 8.5)

## A gun's shot going off, r wide: ten frames of its own. False: use the
## common fireball.
func draw_boom(v, b: Dictionary, u: float) -> bool:
	var gun := str(b.get("gun", ""))
	if gun == "" or not v.has_sprite("vx_gfx_%s_h9" % gun):
		return false
	var n := "vx_gfx_%s_h%d" % [gun, clampi(int(pow(u, 0.8) * 10.0), 0, 9)]
	var sp: Dictionary = v.sprite(n)
	var sc := minf(2.0, float(b.r) * 1.75 / (float(sp.w) * PX))
	v.put(n, b.p, float(b.a), sc, NONE, s.ground_lift(b.p) + 1.0, (b.p as Vector2).y + float(b.r) * 0.4)
	v.add_light(b.p, s.ground_lift(b.p) + 20.0, float(b.r) * 3.0, light(gun), 2.2 * (1.0 - u))
	return true

## What goes into the gun, in your left hand on its way up from the belt.
func _draw_load(v):
	var left := float(s.player.reload)
	if left <= 0.0 or s.dead or g == null or g.personal == null:
		return
	var gun := str(g.personal.gun().get("key", ""))
	var how := str(MOVES.get(gun, {}).get("load", "none"))
	var n := "vx_gfx_%s_mag" % gun
	if how == "none" or not v.has_sprite(n):
		return
	var u := 1.0 - left / maxf(0.05, float(s.stats().reload))
	if s.get("rolls") != null and s.rolls.loads():      # in the hand your joints have it in
		if s.rolls.Glide.holding(u, how == "rounds"):
			var a := float(s.player.face)
			var h: Vector3 = Rig.left_hand(s.rolls.joints("aim"), a)
			var at: Vector2 = (s.player.p as Vector2) + Vector2(h.x, h.y)
			v.put(n, at, a, 1.0, NONE, s.ground_lift(s.player.p) + h.z - float(v.sprite(n).depth) * 0.25 * PX, s.player.p.y + (0.3 if h.y > -3.0 else -0.1))
		return
	var from := 0.24
	var to := 0.6
	if how == "rounds":      # again and again
		if u < 0.1 or u > 0.82:
			return
		u = from + (to - from) * fmod((u - 0.1) / 0.24, 1.0)
	if u < from or u > to:
		return
	var q := clampf((u - from) / (to - from), 0.0, 1.0)
	q = q * q * (3.0 - 2.0 * q)
	var face := float(s.player.face)
	var d := Vector2.from_angle(face)
	var belt := d * 2.0 + d.orthogonal() * 7.0        # your left
	var gate := d * 13.0 - d.orthogonal() * tip(gun).y * 0.6
	var p: Vector2 = (s.player.p as Vector2) + belt.lerp(gate, q)
	v.put(n, p, face, 1.0, NONE, s.ground_lift(p) + lerpf(7.0, 11.0 if how != "breech" else 14.0, q), p.y + 6.0)
