extends RefCounted
## The peaceful aliens' own ships in ordinary traffic (races: kith.gd). They
## carry freight and passengers like anyone else, mostly round Crossroads and
## in Concord space, seldom among the Clans and never where the Vharr rule.
## They fly no patrols, no war fleet and no raids.
##
## Everything that has to know one of their hulls asks here: traffic.gd (who
## flies what, guest()), the hangars and city pads (calls_at()), the flames
## behind it (flame()), its landing gear (bells()) and kith.gd harmed()
## (race_of()). Another ship is a row in SHIPS.

## race   its row in kith.gd RACES
## role   the job it does in traffic.gd (courier or hauler)
## code   what its call sign starts with
## glow   its engines' fire
## bell   the palette rows its engine bells glow in (voxlib.py V.M; a colour of
##        a book is found by number, as landing_gear.gd finds the blue ones)
const SHIPS := {
	"vx_ship_cantor": {"race": "oruun", "role": "courier", "code": "ORU", "glow": Color("#ffd873"), "bell": [154, 181, 182]},
	"vx_ship_chorale": {"race": "oruun", "role": "hauler", "code": "ORU", "glow": Color("#ffd873"), "bell": [154, 181, 182]},
	"vx_ship_samara": {"race": "thessil", "role": "courier", "code": "THS", "glow": Color("#ff7fae"), "bell": [204, 205, 206]},
	"vx_ship_arbour": {"race": "thessil", "role": "hauler", "code": "THS", "glow": Color("#ff7fae"), "bell": [204, 205, 206]},
}

## How many of the ships in their roles are theirs, by whose culture runs the
## system (galaxy.gd culture_key), and at the station where they live.
const SHARE := {"concord": 0.28, "traders": 0.3, "frontier": 0.16, "rust": 0.05, "vharr": 0.0}
const HOME := "crossroads"
const AT_HOME := 0.5

static func has(model: String) -> bool:
	return SHIPS.has(model)

## Whose ship it is, "" for anyone else's.
static func race_of(model: String) -> String:
	return str(SHIPS.get(model, {}).get("race", ""))

static func flame(model: String, other: Color) -> Color:
	return SHIPS[model].glow if SHIPS.has(model) else other

static func bells(model: String) -> Array:
	return SHIPS.get(model, {}).get("bell", [])

## Whether a ship would put in where this culture rules: anyone else's does.
static func calls_at(model: String, cul: String) -> bool:
	return not SHIPS.has(model) or float(SHARE.get(cul, SHARE.frontier)) > 0.0

static func share(cul: String, system: String) -> float:
	var s := float(SHARE.get(cul, SHARE.frontier))
	return AT_HOME if s > 0.0 and system == HOME else s

## One of theirs for a new traffic ship of this role, or "". It rolls dice of
## its own (rng), so what the human ships are stays as it was.
static func guest(role: String, cul: String, system: String, rng: RandomNumberGenerator) -> String:
	var pool: Array = SHIPS.keys().filter(func(m): return str(SHIPS[m].role) == role)
	if pool.is_empty() or rng.randf() >= share(cul, system):
		return ""
	return str(pool[rng.randi() % pool.size()])
