extends RefCounted
## Authorities and laws (galaxy redesign task 6.1): who rules each system and
## what is illegal there. The one place that answers "is this a crime here?"
## (GALAXY_ARCHITECTURE.md: one reader per concept).
##
##  * Data: content.json AUTHORITIES, written by tools/content_law.py. Each
##    authority has a law table (act -> [wanted levels, fine]; [0, 0] is
##    legal), a list of banned goods, and customs and corruption numbers for
##    tasks 6.2 and 6.5.
##  * Who rules a system: its identity's authority (content_identity.py),
##    unless a faction has taken it from its atlas territory (then that
##    faction's law applies), or nobody rules it and a faction holds it.
##    Seeded dev galaxies have no identities: faction holders bring their law,
##    other lawful space falls back to Concord law, the rest has none.
##  * law.gd asks penalty(kind, si) before it records a crime: a legal act is
##    not recorded at all. contraband.gd asks illegal_good(k, si) so a scan
##    only takes what is banned in that system.
##  * Who sees a crime (police, relays, coverage) is still law.gd witnessed();
##    the security numbers behind it come with task 6.2.
##  * Arriving in a system under a different authority shows a one-line
##    notice of whose law you are under and what it bans.

var g
var last_key := ""                 # authority of the last system you were in

## faction (galaxy owner / atlas territory) -> its authority
const FACTION_AUTH := {"concord": "concord", "rust": "clans", "vharr": "swarm"}
const ACT_NAMES := {"weapons": "Weapons and violence", "contraband": "Contraband", "mining": "Mining",
	"salvage": "Salvage", "trespass": "Trespass"}
const ACT_GROUPS := {
	"weapons": ["assault", "murder", "police_assault", "police_kill", "piracy", "hunter_kill", "reckless"],
	"contraband": ["contraband", "contraband_heavy", "evade_scan"],
	"mining": ["illegal_mining", "restricted_ore"],
	"salvage": ["salvage"],
	"trespass": ["trespass", "prison_escape"],
}

func _init(game):
	g = game

func connect_bus():
	g.bus.location_entered.connect(_on_enter)

func table() -> Dictionary:
	return g.db.data.get("AUTHORITIES", {})

func get_auth(key: String) -> Dictionary:
	return table().get(key, table().get("none", {}))

## The authority whose law applies in system si.
func key_of(si: int) -> String:
	if si < 0 or si >= g.db.systems.size():
		return "none"
	var o: String = g.galaxy.owner(si) if g.get("galaxy") != null else ""
	var terr := str(g.db.systems[si].get("territory", ""))
	# a faction that took the system from its atlas territory brings its law
	if FACTION_AUTH.has(o) and o != terr:
		return FACTION_AUTH[o]
	var a := str(g.galaxy.identity(si).get("authority", "")) if g.get("galaxy") != null else ""
	if a != "" and a != "none" and table().has(a):
		return a
	# nobody rules it: whoever holds it does
	if FACTION_AUTH.has(o):
		return FACTION_AUTH[o]
	if a == "none":
		return "none"
	# seeded dev galaxy (no identities)
	if FACTION_AUTH.has(terr):
		return FACTION_AUTH[terr]
	return "concord" if g.universe.lawful(si) else "none"

func of(si: int) -> Dictionary:
	return get_auth(key_of(si))

func name_of(si: int) -> String:
	return str(of(si).get("name", "No authority"))

## [wanted levels, fine] for an act in system si; [] when it is legal there
## (or not a crime anyone has a law about).
func penalty(kind: String, si: int) -> Array:
	var p: Array = of(si).get("laws", {}).get(kind, [])
	if p.size() < 2 or (int(p[0]) <= 0 and float(p[1]) <= 0.0):
		return []
	return [int(p[0]), float(p[1])]

func is_crime(kind: String, si: int) -> bool:
	return not penalty(kind, si).is_empty()

func illegal_good(k: String, si: int) -> bool:
	return k in of(si).get("illegal", [])

func illegal_goods(si: int) -> Array:
	return of(si).get("illegal", [])

## "Starsalt, Burnrush and Vharr spawnglass" (contraband.gd names).
func goods_text(si: int) -> String:
	var names: Array = []
	for k in illegal_goods(si):
		names.append(str(g.contraband.GOODS[k].name) if g.get("contraband") != null and g.contraband.GOODS.has(k) else str(k))
	if names.is_empty():
		return "nothing"
	if names.size() == 1:
		return names[0]
	return "%s and %s" % [", ".join(names.slice(0, names.size() - 1)), names[-1]]

## "Wanted 1", "Fine 300 CR" or "Legal".
func penalty_text(kind: String, si: int) -> String:
	var p := penalty(kind, si)
	if p.is_empty():
		return "Legal"
	if int(p[0]) > 0:
		return "Wanted %d" % int(p[0])
	return "Fine %s CR" % g.fmt(float(p[1]))

## The law page: [label, text] for each act the Security office lists.
func law_rows(si: int) -> Array:
	var out: Array = []
	var crime_names: Dictionary = g.law.CRIME_NAMES
	for grp in ACT_GROUPS:
		for kind in ACT_GROUPS[grp]:
			if kind in ["police_assault", "police_kill", "contraband_heavy", "prison_escape"]:
				continue    # follow from the rows above; kept off the short list
			var nm := str(crime_names.get(kind, kind))
			if kind == "salvage":
				nm = "Stripping a hulk"
			out.append([nm, penalty_text(kind, si)])
	return out

## One line for the map panel: "Concord law. Bans Starsalt, ..."
func summary(si: int) -> String:
	return "%s. Bans %s." % [name_of(si), goods_text(si)]

func _on_enter(info: Dictionary):
	var wi := int(info.get("wi", g.S.current))
	if wi < 0 or wi >= g.db.planets.size():
		return
	var si: int = g.db.system_of(wi)
	var k := key_of(si)
	if last_key != "" and k != last_key:
		var a := get_auth(k)
		g.notify("You are under %s here. Banned: %s." % [str(a.get("name", "")), goods_text(si)], Color("#7fd3ff"))
	last_key = k
