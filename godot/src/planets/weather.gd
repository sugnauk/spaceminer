extends RefCounted
## Surface weather (v0.84). Each world type has its own storm: sandstorms on
## desert and metal worlds, blizzards on frozen and rogue worlds, ash fall on
## volcanic ones. Airless sites (biome "lunar") and mild worlds stay clear.
##
## A site's weather runs on a cycle seeded from the site and the game clock
## (S.play_time), so the forecast on the Landing page and the sky you step
## out under always agree: CALM, the front building, the storm itself, then
## clearing. strength() goes 0..1 over that cycle.
##
## In a storm everyone sees less: the surface scene (src/planets/surface.gd)
## shrinks how far guards can spot you (see_mult) and draws a screen of
## blown sand, snow or ash that closes in round you (src/planets/surface.gd
## draws it with shaders/weather.gdshader). A blizzard also slows you on
## foot. The mech (src/planets/mech.gd) walks through all of it.

const CYCLE := 300.0             # s of play for one calm-storm-calm cycle
const BUILD := 25.0              # s for a front to roll in, or to clear
const KINDS := {
	"sandstorm": {"name": "Sandstorm", "see": 0.35, "slow": 0.0, "col": Color(0.86, 0.68, 0.42), "streak": Color(1.0, 0.86, 0.6),
		"wind": Vector2(1.0, 0.18), "speed": 520.0, "len": 1.0},
	"blizzard": {"name": "Blizzard", "see": 0.4, "slow": 0.15, "col": Color(0.86, 0.92, 1.0), "streak": Color(1.0, 1.0, 1.0),
		"wind": Vector2(-0.8, 0.55), "speed": 300.0, "len": 0.35},
	"ashfall": {"name": "Ash fall", "see": 0.5, "slow": 0.0, "col": Color(0.3, 0.24, 0.22), "streak": Color(0.62, 0.56, 0.52),
		"wind": Vector2(0.25, 1.0), "speed": 90.0, "len": 0.25, "ember": true},
	# only ever over a Storm ray's den (giants/storm_ray.gd says how hard)
	"thunder": {"name": "Thunderstorm", "see": 0.9, "slow": 0.0, "col": Color(0.16, 0.19, 0.27), "streak": Color(0.66, 0.78, 0.95),
		"wind": Vector2(0.22, 1.0), "speed": 760.0, "len": 0.8},
}
## Which storm each world type gets ("" = none).
const BY_TYPE := {"desert": "sandstorm", "metallic": "sandstorm", "magnetic": "sandstorm", "frozen": "blizzard", "rogue": "blizzard", "volcanic": "ashfall"}
## Share of each cycle a storm blows (seeded per site between these).
const STORM_MIN := 0.3
const STORM_MAX := 0.55

## The storm this site can get ("" when it never has weather).
static func kind_of(site: Dictionary) -> String:
	if bool(site.get("apart", false)):
		return ""                 # the run over the ice is hard enough (prison_run.gd)
	if str(site.get("biome", "")) == "lunar":
		return ""
	return str(BY_TYPE.get(str(site.get("ptype", "")), ""))

static func info(kind: String) -> Dictionary:
	return KINDS.get(kind, {})

static func _hash(n: int) -> float:
	var x := (n * 1103515245 + 12345) & 0x7fffffff
	x = (x ^ (x >> 13)) * 1274126177 & 0x7fffffff
	return float(x % 10000) / 10000.0

## Where in its cycle a site is at game time `now`: {phase, strength, left}.
## phase is "calm", "building", "storm" or "clearing"; left is the seconds
## until the phase changes.
static func state(site: Dictionary, now: float) -> Dictionary:
	var kind := kind_of(site)
	if kind == "":
		return {"kind": "", "phase": "calm", "strength": 0.0, "left": 0.0}
	var sd := int(site.get("seed", 1))
	var share := STORM_MIN + (STORM_MAX - STORM_MIN) * _hash(sd)
	var off := _hash(sd * 31 + 7) * CYCLE
	var u := fposmod(now + off, CYCLE)
	var storm_len := CYCLE * share
	# the cycle: storm [0, storm_len], clearing, calm, building, storm again
	var s := 0.0
	var phase := "calm"
	var left := 0.0
	if u < storm_len:
		phase = "storm"
		s = 1.0
		left = storm_len - u
	elif u < storm_len + BUILD:
		phase = "clearing"
		s = 1.0 - (u - storm_len) / BUILD
		left = storm_len + BUILD - u
	elif u < CYCLE - BUILD:
		phase = "calm"
		left = CYCLE - BUILD - u
	else:
		phase = "building"
		s = (u - (CYCLE - BUILD)) / BUILD
		left = CYCLE - u
	s = clampf(s, 0.0, 1.0)
	return {"kind": kind, "phase": phase, "strength": s * s * (3.0 - 2.0 * s), "left": left}

## How far guards (and you) can see, as a share of a clear day.
static func see_mult(kind: String, strength: float) -> float:
	if kind == "":
		return 1.0
	return lerpf(1.0, float(KINDS[kind].see), strength)

## Walking speed share in this weather (blizzards drag at your boots).
static func walk_mult(kind: String, strength: float) -> float:
	if kind == "":
		return 1.0
	return 1.0 - float(KINDS[kind].slow) * strength

## One line for the Landing page and the suit HUD.
static func forecast(site: Dictionary, now: float) -> String:
	var w := state(site, now)
	var kind := str(w.kind)
	if kind == "":
		return "Clear skies"
	var nm := str(KINDS[kind].name)
	var mins := maxi(1, int(ceil(float(w.left) / 60.0)))
	match str(w.phase):
		"storm":
			return "%s: visibility %d%%, easing in %d min" % [nm, int(round(100.0 * see_mult(kind, float(w.strength)))), mins]
		"building":
			return "%s rolling in" % nm
		"clearing":
			return "%s clearing" % nm
	return "Calm · %s due in %d min" % [nm.to_lower(), maxi(1, int(ceil((float(w.left) + BUILD) / 60.0)))]
