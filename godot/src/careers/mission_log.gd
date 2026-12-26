extends RefCounted
## Mission record (v0.47): how every mission type is doing. Each board
## (space missions in jobs.gd, on-foot contracts in ground.gd, merc work in
## merc.gd, cargo contracts in merchant.gd) reports when a job is taken,
## finished, failed or abandoned. The Contracts app shows the record per
## type, and the automated mission suite (tests_missions.gd) checks every
## type can be played to the end. A type whose finish rate falls far below
## the others is the one to look at first.
##
## Store "mission_log": {types: {key: {taken, done, failed, abandoned}}}.

var g
var store_key := "mission_log"

const EVENTS := ["taken", "done", "failed", "abandoned"]
## Every mission type the record knows: key -> display name. Keys are
## "<board>:<kind>" so two boards can share a kind name.
const TYPES := {
	"space:extract": "Extraction", "space:jumpers": "Claim-jumper bounty", "space:salvage": "Salvage",
	"space:prospect": "Prospecting", "space:combat": "Combat ladder", "space:convoy": "Convoy escort",
	"space:blockade": "Blockade run", "space:deliver": "Ore order", "space:clear": "Clearance", "space:build": "Expansion",
	"foot:clear": "Clear the derelict", "foot:rescue": "Rescue the crew", "foot:bounty": "On-foot bounty",
	"foot:core": "Steal a data core", "foot:vault": "Crack the vault", "foot:raid": "Bunker raid",
	"foot:defend": "Defend the outpost", "foot:hostage": "Hostage rescue", "foot:assassin": "Assassination",
	"foot:hulk": "Prison ship", "foot:store": "Station robbery", "foot:refinery": "Refinery", "foot:nest": "Vharr nest", "foot:escort": "Escort on foot", "foot:strike": "Strike and board",
	"surface:clear": "Clear the camp", "surface:bounty": "Ground bounty", "surface:rescue": "Crash rescue", "surface:salvage": "Salvage the crash",
	"surface:tail": "Tail the mark", "surface:chase": "Run them down", "surface:witness": "Walk the witness",
	"surface:rooftop": "Rooftops", "surface:afterhours": "After hours",
	"surface:settle": "Hold the settlement", "surface:convoy": "Hit the convoy", "surface:ride": "Ride with the convoy",
	"surface:hunt": "Big hunt", "surface:survey": "Field survey", "foot:beam": "Beam relay",
	"surface:assault": "Break the base", "surface:icebreak": "Prison breakout", "surface:fallen": "The fallen ship",
	"merc:escort": "Freighter escort", "merc:bounty": "Outlaw bounty", "merc:runner": "Runner raid", "merc:heist": "Heist",
	"cargo:plain": "Cargo run", "cargo:rush": "Rush cargo", "cargo:fragile": "Fragile cargo", "cargo:ambush": "Cargo into an ambush",
	"cargo:hidden": "Hidden contraband", "cargo:blockade": "Blockade cargo", "cargo:smuggle": "Smuggling run", "cargo:drop": "Mid-space drop-off",
	"cargo:hot": "Unstable ore", "cargo:live": "Live animals", "cargo:core": "Reactor cores",
}

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"types": {}}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

## One type's tally: {taken, done, failed, abandoned}.
func tally(key: String) -> Dictionary:
	var t: Dictionary = st().types
	if not t.has(key):
		t[key] = {"taken": 0, "done": 0, "failed": 0, "abandoned": 0}
	return t[key]

## Note an event ("taken", "done", "failed", "abandoned") for a type.
func note(key: String, what: String):
	if not what in EVENTS or key == "":
		return
	var r := tally(key)
	r[what] = int(r.get(what, 0)) + 1

func count(key: String, what: String) -> int:
	return int(st().types.get(key, {}).get(what, 0))

## Share of finished jobs among the ones that ended (-1 with none ended).
func rate(key: String) -> float:
	var r: Dictionary = st().types.get(key, {})
	var ended := int(r.get("done", 0)) + int(r.get("failed", 0)) + int(r.get("abandoned", 0))
	if ended <= 0:
		return -1.0
	return float(r.get("done", 0)) / float(ended)

func type_name(key: String) -> String:
	return str(TYPES.get(key, key.get_slice(":", 1).capitalize()))

## Rows for the Contracts app: [name, taken, done, failed, abandoned, rate]
## for every type you have taken at least once, most taken first.
func rows() -> Array:
	var out: Array = []
	for k in st().types:
		var r: Dictionary = st().types[k]
		if int(r.get("taken", 0)) <= 0:
			continue
		out.append([type_name(k), int(r.taken), int(r.done), int(r.failed), int(r.abandoned), rate(k)])
	out.sort_custom(func(a, b): return int(a[1]) > int(b[1]))
	return out

## Totals over every type: {taken, done, failed, abandoned}.
func totals() -> Dictionary:
	var out := {"taken": 0, "done": 0, "failed": 0, "abandoned": 0}
	for k in st().types:
		for e in EVENTS:
			out[e] = int(out[e]) + int(st().types[k].get(e, 0))
	return out
