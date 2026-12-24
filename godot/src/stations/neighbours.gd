extends RefCounted
## One town of three peoples: who, human, Oruun or Thessil, does an ordinary job
## or lives in a street, by the shares of the place's crowd (faction_style.gd
## STATIONS crowd). For everyone drawn with folk.gd: the crowds of cities and
## outposts, dock hands, keepers and their customers. The stations' own crowd
## rolls its people itself (station_crowd.gd make_npc()).

const Folk := preload("res://src/onfoot/folk.gd")
const Oruun := preload("res://src/stations/oruun.gd")
const Thessil := preload("res://src/stations/thessil.gd")
## Outfit (folk.gd JOBS) -> their name for that work (JOBS in oruun.gd, thessil.gd).
const WORK := {"dockhand": "crew", "engineer": "fitter", "medic": "medic", "chef": "cook", "clerk": "clerk", "pilot": "pilot"}

## The shares at system si.
static func mix(g, si: int) -> Dictionary:
	var style = load("res://src/factions/faction_style.gd")
	return style.station(style.station_key(g, si)).crowd

## Someone in this outfit ("town": any street clothes); the same seed is always
## the same person. .race says whose, on everyone who isn't human.
static func make(crowd: Dictionary, job: String, seed_: int, cloth := -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(["neighbour", job, seed_])
	var r := rng.randf()
	var o := float(crowd.get("oruun", 0.0))
	var race := "oruun" if r < o else ("thessil" if r < o + float(crowd.get("thessil", 0.0)) else "")
	return of(race, job, seed_, cloth)

static func of(race: String, job: String, seed_: int, cloth := -1) -> Dictionary:
	var human := Folk.make(job, seed_, cloth)
	if race == "" or race == "human" or not (WORK.has(job) or job == "town" or job in Folk.TOWN):
		return human
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([race, job, seed_])
	var P = Oruun if race == "oruun" else Thessil
	var who: Dictionary
	if WORK.has(job):
		who = P.worker(WORK[job], rng)
	else:
		who = P.dressed(P._one(P.TORSOS, rng), P._one(P.FACES, rng), 0, 0, "", seed_)
	var f: Dictionary = who.folk
	f["race"] = race
	if cloth >= 0:
		f["cloth"] = cloth
	return f

static func people(folk: Dictionary) -> String:
	return str(folk.get("race", "human"))
