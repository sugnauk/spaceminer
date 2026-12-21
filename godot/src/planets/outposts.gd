extends RefCounted
## Your planet outposts (v0.83). Reached as g.outposts.
##
## Buy a land claim on any landable world (not a gas giant) in a system
## you have charted, and the planet gets a new landing site: your claim, a
## flat plot with a few ore seams on it (surface_gen.gd "claim"). On the
## plot you build voxel modules on a snap grid of GW x GH cells, the same
## idea as the home base planner (careers/home.gd): a claim terminal, pads,
## ore drills on the seams, silos, a ground refinery, power, habs and life
## support, a vehicle garage, turrets and a comms uplink.
##
## The outpost runs while you're away. Drills fill the silo with the seam's
## ore; the ground refinery turns silo ore into refined goods. When you own
## the station above the planet (colonies.gd), or have built an uplink, the
## silo goes up to corporation stock by orbital lift (the uplink skims 15%
## off the top). Otherwise the silo waits for you: load it into your hold at
## the silo on the ground.
##
## Base revamp stage 8 (outside sites): drills (mines), the ground refinery
## and, for the criminal career, a drug lab fill the silo; the silo is the
## site's stockpile. Fly down and load it into your hold at the silo, then
## sell it at a station (ore almost anywhere, contraband only at a black
## market). Nothing sells itself: the orbital lift (your station above or
## an uplink) only carries the silo up to your corporation stock and your
## base's cargo bay. Leave the silo full too long (FULL_RAID) and raiders
## come for it wherever it is, lawful space too; a drug lab's product
## brings them twice as fast.
##
## Raids (Frontier and Outer Rim): raiders come for an outpost now and then.
## If you're at that planet you get RAID_WINDOW seconds to land and fight
## them off on foot (the surface scene spawns them; each turret takes one
## out before you arrive). Otherwise the turrets settle it: lose and the
## raiders take a share of the silo and knock a module offline until you
## pay to repair it. Nothing is destroyed outright.
##
## Store "outposts": {claims: {wi (String): claim}, next_id, made, raids_won,
## raids_lost}. claim = {cells: [{id, key, x, y, on}], silo: {res (String):
## units}, made, acc: {cell id: fraction}, raid: {} or {t, foe, n},
## raid_t, seed}.

const GW := 10
const GH := 6
## Tiles per grid cell on the ground (surface_gen.gd claim layout).
const CELL_T := 6

const MODULES := {
	"terminal": {"name": "Claim terminal", "size": [1, 1], "cost": 0, "power": 4, "life": 0, "col": "#3a8fd8", "unique": true,
		"desc": "The planner, a respawn point and the outpost's account. Comes with the claim."},
	"pad_m": {"name": "Landing pad M", "size": [3, 3], "cost": 8000, "power": 0, "life": 0, "col": "#e0823a",
		"desc": "A lit pad for S and M hulls with a fuel pump."},
	"pad_l": {"name": "Landing pad L", "size": [4, 4], "cost": 22000, "power": -1, "life": 0, "col": "#e0823a", "max": 1,
		"desc": "Land L hulls here. Ground vehicles dropped from an L hull park on it."},
	"drill": {"name": "Ore drill", "size": [1, 1], "cost": 12000, "power": -2, "life": 0, "col": "#b5653a", "max": 4, "seam": true,
		"desc": "Built on an ore seam. Mines that seam's ore into the silo, about a twelfth of what you earn mining by hand."},
	"silo": {"name": "Silo", "size": [1, 1], "cost": 5000, "power": -1, "life": 0, "col": "#d9a522",
		"desc": "Holds 200 more units. The claim terminal holds 100."},
	"refinery": {"name": "Ground refinery", "size": [2, 1], "cost": 18000, "power": -3, "life": 0, "col": "#ff9a4a", "max": 2,
		"desc": "Runs a refinery recipe on the silo's ore: refined goods for crafting and your stations."},
	"solar": {"name": "Solar array", "size": [1, 1], "cost": 4000, "power": 3, "life": 0, "col": "#ffcf4a",
		"desc": "+3 power: +5 on desert and temperate worlds, +1 on frozen and dark ones."},
	"geo": {"name": "Geothermal tap", "size": [1, 1], "cost": 9000, "power": 7, "life": 0, "col": "#ff6a3a", "worlds": ["volcanic", "magnetic"],
		"desc": "+7 power. Volcanic and magnetic worlds only."},
	"hab": {"name": "Hab", "size": [1, 1], "cost": 6000, "power": -1, "life": -2, "col": "#d03a8a",
		"desc": "Bunk, med kit and a locker: rest to heal. Needs life support where the air is bad."},
	"lifesup": {"name": "Life support", "size": [1, 1], "cost": 5000, "power": -1, "life": 6, "col": "#7fe6ff",
		"desc": "+6 life support for habs."},
	"garage": {"name": "Vehicle garage", "size": [2, 1], "cost": 15000, "power": -2, "life": 0, "col": "#8a96a6", "max": 1,
		"desc": "Repairs and refuels ground vehicles."},
	"turret": {"name": "Turret", "size": [1, 1], "cost": 10000, "power": -2, "life": 0, "col": "#c8303a", "max": 4,
		"desc": "Guards the claim. Each turret makes a raid likelier to fail and takes out a raider before you land."},
	"uplink": {"name": "Comms uplink", "size": [1, 1], "cost": 12000, "power": -2, "life": 0, "col": "#2ab8d0", "max": 1,
		"desc": "Lifts the silo to orbit without a station, 15% lost on the way: crafting materials to corporation stock, the rest to your base's cargo bay to sell. Contraband stays down."},
	"lab": {"name": "Drug lab", "size": [2, 1], "cost": 25000, "power": -3, "life": 0, "col": "#8a4ad0", "max": 1, "illicit": true,
		"desc": "Cooks contraband into the silo: Driftmoss on green worlds, Starsalt elsewhere. Needs a smuggler contact's trust and lawless or frontier space. Its product sells only at a black market and draws raiders fast."},
}
const SHOP_ORDER := ["pad_m", "pad_l", "drill", "silo", "refinery", "lab", "solar", "geo", "hab", "lifesup", "garage", "turret", "uplink"]

## Worlds whose air needs life support for a hab.
const GOOD_AIR := ["temperate", "ocean"]
const SOLAR := {"desert": 5, "temperate": 5, "frozen": 1, "crystalline": 1, "anomalous": 1, "rogue": 1}

const CLAIM_BASE := 20000.0
const CLAIM_STEP := 1.4          # each further claim costs this much more
const SELL_BACK := 0.5
const TERMINAL_CAP := 100
const SILO_CAP := 200
const DRILL_SHARE := 1.0 / 12.0  # a drill's value per minute as a share of your rank's pay rate
const REFINE_EVERY := 6.0        # seconds per refinery batch
const UPLINK_KEEP := 0.85
const SEAMS := 3
## The claim terminal stands at the front of the plot, by the landing patch.
const TERMINAL_AT := Vector2i(4, 5)
## Raids: seconds between them by security, the window to land, turrets.
const RAID_EVERY := {"frontier": Vector2(900.0, 1500.0), "outer": Vector2(600.0, 1000.0)}
const RAID_WINDOW := 180.0
const RAID_TAKE := 0.4
const REPAIR_SHARE := 0.25
const TURRET_WIN := 0.2          # chance per turret to beat a raid you don't answer
const BASE_WIN := 0.1
## Stage 8: a silo at FULL_AT of its cap or more for FULL_RAID seconds draws
## raiders anywhere (half that with contraband in it).
const FULL_AT := 0.9
const FULL_RAID := 600.0
## The drug lab: a smuggler contact's trust, the security it may stand in,
## and its output as a share of your rank's pay rate (a drill makes 1/12).
const LAB_TRUST := 2
const LAB_SEC := ["frontier", "outer"]
const LAB_SHARE := 1.0 / 8.0
const LAB_GREEN := ["temperate", "ocean", "jungle", "toxic"]

var g
var store_key := "outposts"
var rng := RandomNumberGenerator.new()
var rev := 0                      # bumps whenever claims change (sites.gd caches its list on it)

func _init(game):
	g = game
	rng.seed = 80801

func store_default() -> Dictionary:
	return {"claims": {}, "next_id": 1, "made": 0, "cooked": 0, "raids_won": 0, "raids_lost": 0}

func store_migrate(_s: Dictionary, _from: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func claims() -> Dictionary:
	return st().claims

func has_claim(wi: int) -> bool:
	return claims().has(str(wi))

func claim_of(wi: int) -> Dictionary:
	return claims().get(str(wi), {})

func count() -> int:
	return claims().size()

func ptype(wi: int) -> String:
	return str(g.db.planets[wi].get("type", ""))

static func size_of(key: String) -> Vector2i:
	var s: Array = MODULES[key].size
	return Vector2i(int(s[0]), int(s[1]))

# ------------------------------------------------------------------ claims

func claim_cost(wi := -1) -> float:
	if wi < 0:
		wi = int(g.S.current)
	var r := pow(1.0 + float(g.db.rank(wi)), 0.7)
	return roundf(CLAIM_BASE * pow(CLAIM_STEP, count()) * r / 100.0) * 100.0

func claim_lock(wi := -1) -> String:
	if wi < 0:
		wi = int(g.S.current)
	if wi < 0 or wi >= g.db.planets.size():
		return "No planet"
	if has_claim(wi):
		return "You have a claim here"
	if ptype(wi) == "gas":
		return "Gas giants have no ground to build on"
	if g.get("progress") != null and g.progress.has_method("system_open") and not g.progress.system_open(g.db.system_of(wi)):
		return "Chart this system first"
	if float(g.S.credits) + 0.01 < claim_cost(wi):
		return "Needs %s CR" % g.fmt(claim_cost(wi))
	return ""

func claim(wi := -1) -> bool:
	if wi < 0:
		wi = int(g.S.current)
	if claim_lock(wi) != "":
		return false
	var cost := claim_cost(wi)
	g.S.credits = float(g.S.credits) - cost
	var c := {"cells": [], "silo": {}, "made": 0, "acc": {}, "raid": {}, "seed": 4001 + wi * 7717, "refine_t": 0.0}
	c.raid_t = _next_raid(wi)
	claims()[str(wi)] = c
	_add_cell(c, "terminal", TERMINAL_AT.x, TERMINAL_AT.y)
	rev += 1
	g.S.stats["outposts"] = int(g.S.stats.get("outposts", 0)) + 1
	g.notify("Land claim on %s: fly down and build your outpost" % str(g.db.planets[wi].name), Color("#8fe07a"))
	if g.get("progress") != null and g.progress.has_method("show_banner"):
		g.progress.show_banner("LAND CLAIM", str(g.db.planets[wi].name), Color("#ffcf4a"), 4)
	return true

## The site key of a claim on this planet.
func site_key(wi: int) -> String:
	return "claim_" + str(g.db.planets[wi].name).to_lower().replace(" ", "_").replace("'", "")

## Claim sites for sites.gd: one landing site per claim.
func sites() -> Array:
	var out: Array = []
	for k in claims():
		var wi := int(k)
		if wi < 0 or wi >= g.db.planets.size():
			continue
		out.append(site_of(wi))
	return out

func site_of(wi: int) -> Dictionary:
	var p: Dictionary = g.db.planets[wi]
	var c: Dictionary = claim_of(wi)
	var pk := str(p.name).to_lower().replace(" ", "_").replace("'", "")
	var gr: Dictionary = g.sites.capitals.ground(str(p.type)) if g.get("sites") != null else {"biome": 0, "style": "meadow"}
	var si: int = g.db.system_of(wi)
	var res: Array = p.get("resources", [0])
	var pads := 1
	var big := false
	var mods: Array = []
	for cell in c.get("cells", []):
		mods.append({"key": str(cell.key), "x": int(cell.x), "y": int(cell.y), "on": bool(cell.get("on", true)), "id": int(cell.id)})
		if str(cell.key) in ["pad_m", "pad_l"]:
			pads += 1
			big = big or str(cell.key) == "pad_l"
	var raid: Dictionary = c.get("raid", {})
	return {"key": site_key(wi), "name": "%s claim" % str(p.name).split(" ")[0], "body": pk, "planet": pk, "kind": "claim",
		"seed": int(c.get("seed", 4001 + wi * 7717)), "pads": pads, "max_cls": "L" if big else "M", "law": "system",
		"biome": "lunar" if int(gr.get("biome", 0)) == 1 else "temperate", "ground": str(gr.get("style", "meadow")), "ptype": str(p.type),
		"ore": int(res[0]) if not res.is_empty() else 0, "foe": str(raid.get("foe", "")) if not raid.is_empty() else "",
		"faction": str(g.db.systems[si].get("faction", "")), "si": si, "claim_wi": wi, "modules": mods, "seams": seams(wi),
		"raiders": maxi(1, int(raid.get("n", 0)) - turret_kills(wi)) if not raid.is_empty() else 0,
		"desc": "Your land claim on %s: an outpost you build from modules." % str(p.name)}

# ------------------------------------------------------------------ grid

## Ore seams on the plot: [{x, y, res}], fixed per claim.
func seams(wi: int) -> Array:
	var c: Dictionary = claim_of(wi)
	var r := RandomNumberGenerator.new()
	r.seed = int(c.get("seed", 4001 + wi * 7717)) * 31 + 7
	var res: Array = g.db.planets[wi].get("resources", [1])
	if res.is_empty():
		res = [1]
	var out: Array = []
	var taken := {TERMINAL_AT: true}
	var tries := 0
	while out.size() < SEAMS and tries < 200:
		tries += 1
		var q := Vector2i(r.randi_range(0, GW - 1), r.randi_range(0, GH - 2))
		if taken.has(q):
			continue
		taken[q] = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			taken[q + d] = true
		out.append({"x": q.x, "y": q.y, "res": int(res[out.size() % res.size()])})
	return out

func seam_at(wi: int, x: int, y: int) -> Dictionary:
	for s in seams(wi):
		if int(s.x) == x and int(s.y) == y:
			return s
	return {}

func cells(wi: int) -> Array:
	return claim_of(wi).get("cells", [])

func cell(wi: int, id: int) -> Dictionary:
	for c in cells(wi):
		if int(c.id) == id:
			return c
	return {}

func cells_of(wi: int, key: String) -> Array:
	return cells(wi).filter(func(c): return str(c.key) == key)

func working(wi: int, key: String) -> int:
	return cells(wi).filter(func(c): return str(c.key) == key and bool(c.get("on", true))).size()

func occupancy(wi: int, skip := -1) -> Dictionary:
	var occ := {}
	for c in cells(wi):
		if int(c.id) == skip:
			continue
		var s := size_of(str(c.key))
		for dy in range(s.y):
			for dx in range(s.x):
				occ[Vector2i(int(c.x) + dx, int(c.y) + dy)] = int(c.id)
	return occ

func module_power(wi: int, key: String) -> int:
	var m: Dictionary = MODULES[key]
	if key == "solar":
		return int(SOLAR.get(ptype(wi), int(m.power)))
	return int(m.power)

func module_life(wi: int, key: String) -> int:
	if key == "hab" and ptype(wi) in GOOD_AIR:
		return 0
	return int(MODULES[key].life)

## Power and life support: {power: Vector2i(supply, draw), life: ...}.
## Modules knocked offline by a raid neither supply nor draw.
func utilities(wi: int, extra := "") -> Dictionary:
	var p := Vector2i.ZERO
	var l := Vector2i.ZERO
	var keys: Array = []
	for c in cells(wi):
		if bool(c.get("on", true)):
			keys.append(str(c.key))
	if extra != "":
		keys.append(extra)
	for k in keys:
		var pw := module_power(wi, k)
		var lf := module_life(wi, k)
		if pw > 0:
			p.x += pw
		else:
			p.y -= pw
		if lf > 0:
			l.x += lf
		else:
			l.y -= lf
	return {"power": p, "life": l}

func utilities_ok(u: Dictionary) -> bool:
	return (u.power as Vector2i).x >= (u.power as Vector2i).y and (u.life as Vector2i).x >= (u.life as Vector2i).y

## Is the outpost running (enough power)? Without power, drills and the
## refinery stop.
func powered(wi: int) -> bool:
	var u := utilities(wi)
	return (u.power as Vector2i).x >= (u.power as Vector2i).y

func place_lock(wi: int, key: String, x: int, y: int) -> String:
	if not has_claim(wi):
		return "No claim here"
	if not MODULES.has(key):
		return "Unknown module"
	var m: Dictionary = MODULES[key]
	if bool(m.get("unique", false)) and not cells_of(wi, key).is_empty():
		return "You already have one"
	if m.has("max") and cells_of(wi, key).size() >= int(m.max):
		return "Up to %d per outpost" % int(m.max)
	if m.has("worlds") and not ptype(wi) in m.worlds:
		return "Only on %s worlds" % " and ".join(m.worlds)
	if bool(m.get("illicit", false)):
		var ll := lab_lock(wi)
		if ll != "":
			return ll
	var s := size_of(key)
	if x < 0 or y < 0 or x + s.x > GW or y + s.y > GH:
		return "Keep it on the plot"
	var occ := occupancy(wi)
	for dy in range(s.y):
		for dx in range(s.x):
			if occ.has(Vector2i(x + dx, y + dy)):
				return "That space is taken"
			if not bool(m.get("seam", false)) and not seam_at(wi, x + dx, y + dy).is_empty():
				return "Keep the ore seams clear (only drills go there)"
	if bool(m.get("seam", false)) and seam_at(wi, x, y).is_empty():
		return "Drills go on an ore seam"
	var u := utilities(wi, key)
	if (u.power as Vector2i).y > (u.power as Vector2i).x:
		return "Not enough power: build solar first"
	if (u.life as Vector2i).y > (u.life as Vector2i).x:
		return "Not enough life support: build life support first"
	if float(g.S.credits) + 0.01 < float(m.cost):
		return "Needs %s CR" % g.fmt(float(m.cost))
	return ""

func free_spots(wi: int, key: String) -> Array:
	var out: Array = []
	for y in range(GH):
		for x in range(GW):
			if place_lock(wi, key, x, y) == "":
				out.append(Vector2i(x, y))
	return out

func _add_cell(c: Dictionary, key: String, x: int, y: int) -> int:
	var id := int(st().next_id)
	st().next_id = id + 1
	(c.cells as Array).append({"id": id, "key": key, "x": x, "y": y, "on": true})
	return id

func place(wi: int, key: String, x: int, y: int) -> int:
	if place_lock(wi, key, x, y) != "":
		return -1
	g.S.credits = float(g.S.credits) - float(MODULES[key].cost)
	var id := _add_cell(claim_of(wi), key, x, y)
	rev += 1
	g.S.stats["outpost_modules"] = int(g.S.stats.get("outpost_modules", 0)) + 1
	return id

func remove_lock(wi: int, id: int) -> String:
	var c := cell(wi, id)
	if c.is_empty():
		return "Nothing there"
	if str(c.key) == "terminal":
		return "The claim terminal stays"
	# selling a supplier must not leave the outpost short
	var cl: Dictionary = claim_of(wi)
	var keep: Array = (cl.cells as Array).duplicate()
	cl.cells = keep.filter(func(x): return int(x.id) != id)
	var u := utilities(wi)
	cl.cells = keep
	if bool(c.get("on", true)) and (module_power(wi, str(c.key)) > 0 or module_life(wi, str(c.key)) > 0) and not utilities_ok(u):
		return "Other modules need its power or life support"
	return ""

func remove(wi: int, id: int) -> bool:
	if remove_lock(wi, id) != "":
		return false
	var c := cell(wi, id)
	var cl: Dictionary = claim_of(wi)
	cl.cells = (cl.cells as Array).filter(func(x): return int(x.id) != id)
	(cl.acc as Dictionary).erase(str(id))
	g.earn(float(MODULES[str(c.key)].cost) * SELL_BACK)
	_trim_silo(wi)
	rev += 1
	return true

func repair_cost(wi: int, id: int) -> float:
	var c := cell(wi, id)
	if c.is_empty():
		return 0.0
	return roundf(float(MODULES[str(c.key)].cost) * REPAIR_SHARE)

func repair(wi: int, id: int) -> bool:
	var c := cell(wi, id)
	if c.is_empty() or bool(c.get("on", true)):
		return false
	var cost := repair_cost(wi, id)
	if float(g.S.credits) + 0.01 < cost:
		return false
	g.S.credits = float(g.S.credits) - cost
	c.on = true
	rev += 1
	return true

func offline_cells(wi: int) -> Array:
	return cells(wi).filter(func(c): return not bool(c.get("on", true)))

# ------------------------------------------------------------------ silo

func silo_cap(wi: int) -> int:
	return TERMINAL_CAP + SILO_CAP * working(wi, "silo")

func silo(wi: int) -> Dictionary:
	return claim_of(wi).get("silo", {})

func silo_units(wi: int) -> int:
	var n := 0
	var s := silo(wi)
	for k in s:
		n += int(s[k])
	return n

func silo_text(wi: int) -> String:
	var parts: Array = []
	var s := silo(wi)
	for k in s:
		if int(s[k]) > 0:
			parts.append("%d %s" % [int(s[k]), item_name(str(k))])
	return ", ".join(parts) if not parts.is_empty() else "empty"

## A silo key's name: ore and materials by res index, contraband as
## "illicit:<key>".
func item_name(k: String) -> String:
	if k.begins_with("illicit:"):
		var ck := k.substr(8)
		return str(g.contraband.GOODS[ck].name) if g.get("contraband") != null and g.contraband.GOODS.has(ck) else ck
	return str(g.db.res(int(k)).name)

## Silo fill 0..1.
func fill(wi: int) -> float:
	return float(silo_units(wi)) / float(maxi(1, silo_cap(wi)))

## Contraband in the silo.
func illicit_units(wi: int) -> int:
	var n := 0
	var s := silo(wi)
	for k in s:
		if str(k).begins_with("illicit:"):
			n += int(s[k])
	return n

func _silo_add(wi: int, res, n: int) -> int:
	var k := mini(n, maxi(0, silo_cap(wi) - silo_units(wi)))
	if k <= 0:
		return 0
	var s := silo(wi)
	s[str(res)] = int(s.get(str(res), 0)) + k
	return k

## A silo sold or knocked out: drop what no longer fits.
func _trim_silo(wi: int):
	var over := silo_units(wi) - silo_cap(wi)
	var s := silo(wi)
	for k in s.keys():
		if over <= 0:
			break
		var t := mini(int(s[k]), over)
		s[k] = int(s[k]) - t
		over -= t
		if int(s[k]) <= 0:
			s.erase(k)

## Load the silo into your ship's hold (as far as there's room).
func load_hold(wi: int) -> int:
	var moved := 0
	var s := silo(wi)
	for k in s.keys():
		var n := 0
		if str(k).begins_with("illicit:"):
			# contraband rides in the smuggler's hold and compartments
			n = g.contraband.add(str(k).substr(8), int(s[k])) if g.get("contraband") != null else 0
		else:
			var room: int = g.sites.hold_room() if g.get("sites") != null else 0
			n = mini(int(s[k]), room)
			if n > 0:
				g.S.cargo[int(k)] = int(g.S.cargo[int(k)]) + n
		if n <= 0:
			continue
		s[k] = int(s[k]) - n
		moved += n
		if int(s[k]) <= 0:
			s.erase(k)
	return moved

## Does the silo go up by orbital lift? Your station above the planet, or
## an uplink (UPLINK_KEEP of it).
func lifted(wi: int) -> bool:
	return has_station(wi) or working(wi, "uplink") > 0

func has_station(wi: int) -> bool:
	return g.get("colonies") != null and g.colonies.stage(wi) >= 1

## Stage 8: the lift carries the silo up but sells nothing. Crafting
## materials go to corporation stock while it has room, everything else
## (and the rest) to your base's cargo bay, as far as there's room; what
## doesn't fit stays in the silo. Contraband never goes up. Returns units
## lifted (counted after the uplink's loss).
func lift(wi: int) -> int:
	if not lifted(wi) or silo_units(wi) <= 0:
		return 0
	var keep := 1.0 if has_station(wi) else UPLINK_KEEP
	var n := 0
	var s := silo(wi)
	for k in s.keys():
		if str(k).begins_with("illicit:"):
			continue
		var i := int(k)
		var have := int(s[k])
		var u := int(floor(float(have) * keep))
		var put := 0
		if g.industry.keep(i):
			var room: int = maxi(0, g.industry.storage_cap() - g.industry.stock_total())
			put = mini(u, room)
			g.S.stock[i] = int(g.S.stock[i]) + put
		if u - put > 0 and g.get("cbay") != null:
			put += g.cbay.deposit("base", "ore:%d" % i, u - put)
		if put <= 0:
			continue
		# the units lost on the way go with what was lifted
		var gone := have if put >= u else int(ceil(float(put) / keep))
		gone = mini(have, maxi(put, gone))
		s[k] = have - gone
		if int(s[k]) <= 0:
			s.erase(k)
		n += put
		g.progress.discover(i, Vector2.ZERO)
	return n

# ------------------------------------------------------------------ sim

## Units a second one drill makes of an ore.
func drill_rate(wi: int, res: int) -> float:
	var value: float = maxf(1.0, float(g.db.res(res).value))
	var r: float = g.pay.rate(g.pay.rank()) * DRILL_SHARE / 60.0 / value
	if g.get("colonies") != null and g.colonies.stage(wi) >= 1 and g.colonies.template(wi) == "mining":
		r *= 1.25
	return r

## Why a drug lab can't stand on this claim ("" when it can).
func lab_lock(wi: int) -> String:
	var tr: int = g.smuggling.best_trust() if g.get("smuggling") != null else 0
	if tr < LAB_TRUST:
		return "Needs a smuggler contact's trust (%d)" % LAB_TRUST
	var sec: String = g.universe.security_of_planet(wi) if g.get("universe") != null else "core"
	if not sec in LAB_SEC:
		return "Too well policed: frontier or lawless space only"
	return ""

## What a drug lab cooks here (a contraband key).
func lab_product(wi: int) -> String:
	return "driftmoss" if ptype(wi) in LAB_GREEN else "starsalt"

## Units a second one lab makes.
func lab_rate(wi: int) -> float:
	var k := lab_product(wi)
	var price: float = float(g.contraband.GOODS[k].price) if g.get("contraband") != null else 300.0
	return g.pay.rate(g.pay.rank()) * LAB_SHARE / 60.0 / maxf(1.0, price)

func step(dt: float, raids := true):
	for k in claims():
		var wi := int(k)
		if wi < 0 or wi >= g.db.planets.size():
			continue
		_step_claim(wi, dt)
		if raids:
			_step_raid(wi, dt)

func _step_claim(wi: int, dt: float):
	var c: Dictionary = claim_of(wi)
	if not powered(wi):
		return
	var acc: Dictionary = c.acc
	for cl in cells(wi):
		if str(cl.key) != "drill" or not bool(cl.get("on", true)):
			continue
		var sm := seam_at(wi, int(cl.x), int(cl.y))
		if sm.is_empty():
			continue
		var a: float = float(acc.get(str(cl.id), 0.0)) + drill_rate(wi, int(sm.res)) * dt
		var n := int(floor(a))
		if n > 0:
			var put := _silo_add(wi, int(sm.res), n)
			c.made = int(c.made) + put
			st().made = int(st().made) + put
			a -= n
		acc[str(cl.id)] = minf(a, 5.0)
	for cl in cells(wi):
		if str(cl.key) != "lab" or not bool(cl.get("on", true)):
			continue
		var la: float = float(acc.get(str(cl.id), 0.0)) + lab_rate(wi) * dt
		var ln := int(floor(la))
		if ln > 0:
			var lput := _silo_add(wi, "illicit:" + lab_product(wi), ln)
			c.made = int(c.made) + lput
			st().cooked = int(st().get("cooked", 0)) + lput
			la -= ln
		acc[str(cl.id)] = minf(la, 5.0)
	var refs := working(wi, "refinery")
	if refs > 0:
		c.refine_t = float(c.get("refine_t", 0.0)) + dt * refs
		while float(c.refine_t) >= REFINE_EVERY:
			c.refine_t = float(c.refine_t) - REFINE_EVERY
			if not refine_once(wi):
				c.refine_t = 0.0
				break
	if lifted(wi):
		lift(wi)

## The refinery recipes the silo can run now, first that fits.
func recipe_for(wi: int) -> Dictionary:
	var s := silo(wi)
	for r in g.db.data.get("RECIPES", []):
		if str(r.get("building", "")) != "refinery":
			continue
		if r.has("plan") and not g.has_plan(str(r.plan)):
			continue
		var okk := true
		for i in r.inp:
			if int(s.get(str(i), 0)) < int(r.inp[i]):
				okk = false
				break
		if okk:
			return r
	return {}

## The refinery's recipe list for the planner: what it can make from these seams.
func recipes_here(wi: int) -> Array:
	var have := {}
	for sm in seams(wi):
		have[str(sm.res)] = true
	var out: Array = []
	for r in g.db.data.get("RECIPES", []):
		if str(r.get("building", "")) != "refinery":
			continue
		var okk := true
		for i in r.inp:
			if not have.has(str(i)):
				okk = false
		if okk:
			out.append(r)
	return out

func refine_once(wi: int) -> bool:
	var r := recipe_for(wi)
	if r.is_empty():
		return false
	var s := silo(wi)
	for i in r.inp:
		s[str(i)] = int(s[str(i)]) - int(r.inp[i])
		if int(s[str(i)]) <= 0:
			s.erase(str(i))
	for o in r.out:
		s[str(o)] = int(s.get(str(o), 0)) + int(r.out[o])
	return true

## Offline time (save.gd): the drills and refinery run, raids don't.
func offline(t: float):
	var steps := 60
	for i in range(steps):
		step(t / steps, false)

# ------------------------------------------------------------------ raids

func _next_raid(wi: int) -> float:
	var sec: String = g.universe.security_of_planet(wi) if g.get("universe") != null else "core"
	if not RAID_EVERY.has(sec):
		return -1.0
	var r: Vector2 = RAID_EVERY[sec]
	return rng.randf_range(r.x, r.y)

func raid(wi: int) -> Dictionary:
	return claim_of(wi).get("raid", {})

func raid_active(wi: int) -> bool:
	return not raid(wi).is_empty()

func raiders_for(wi: int) -> int:
	var sec: String = g.universe.security_of_planet(wi)
	return 4 + (2 if sec == "outer" else 0) + mini(3, g.pay.rank() / 2)

func _step_raid(wi: int, dt: float):
	var c: Dictionary = claim_of(wi)
	if raid_active(wi):
		var r: Dictionary = c.raid
		# you're fighting it off on the ground: the clock stops
		if g.get("landing") != null and g.landing.landed_site() == site_key(wi):
			return
		r.t = float(r.t) - dt
		if float(r.t) <= 0.0:
			settle(wi)
		return
	# stage 8: a full silo left too long draws raiders anywhere
	if fill(wi) >= FULL_AT:
		var ft := float(c.get("full_t", 0.0))
		if ft <= 0.0:
			_full_warn(wi)
		c.full_t = ft + dt
		if float(c.full_t) >= full_limit(wi):
			c.full_t = 0.0
			start_raid(wi)
			return
	else:
		c.full_t = 0.0
	if float(c.get("raid_t", -1.0)) < 0.0:
		return
	c.raid_t = float(c.raid_t) - dt
	if float(c.raid_t) <= 0.0:
		start_raid(wi)

## Seconds a full silo waits before raiders come for it.
func full_limit(wi: int) -> float:
	return FULL_RAID * (0.5 if illicit_units(wi) > 0 else 1.0)

## Seconds left before raiders come for a full silo (-1: not full).
func full_left(wi: int) -> float:
	if fill(wi) < FULL_AT:
		return -1.0
	return maxf(0.0, full_limit(wi) - float(claim_of(wi).get("full_t", 0.0)))

func _full_warn(wi: int):
	if g.smoke:
		return
	g.notify("Your outpost silo on %s is full: collect it within %d min before raiders notice" % [str(g.db.planets[wi].name), int(full_limit(wi) / 60.0)], Color("#ffcf4a"))

func start_raid(wi: int):
	var c: Dictionary = claim_of(wi)
	var sec: String = g.universe.security_of_planet(wi)
	var foe := "rust" if sec == "outer" else "bandit"
	c.raid = {"t": RAID_WINDOW, "foe": foe, "n": raiders_for(wi)}
	c.raid_t = _next_raid(wi)
	rev += 1
	var nm := str(g.db.planets[wi].name)
	if int(g.S.current) == wi:
		g.notify("RAID: raiders are hitting your outpost on %s! Land within %d s to fight them off" % [nm, int(RAID_WINDOW)], Color("#ff6a5a"))
		if g.get("combat") != null and g.combat.has_method("alert"):
			g.combat.alert("Raiders at your outpost on %s!" % nm, Color("#ff6a5a"))
	else:
		g.notify("Raiders are hitting your outpost on %s: your turrets are on their own" % nm, Color("#ff6a5a"))
		# away: the turrets settle it now
		settle(wi)

func win_chance(wi: int) -> float:
	return clampf(BASE_WIN + TURRET_WIN * working(wi, "turret"), 0.0, 0.9)

## The turrets settle a raid you didn't answer. Returns true when they held.
func settle(wi: int, roll := -1.0) -> bool:
	var c: Dictionary = claim_of(wi)
	if c.raid.is_empty():
		return true
	c.raid = {}
	rev += 1
	var nm := str(g.db.planets[wi].name)
	if roll < 0.0:
		roll = rng.randf()
	if roll < win_chance(wi):
		st().raids_won = int(st().raids_won) + 1
		g.notify("Your turrets drove the raiders off %s" % nm, Color("#8fe07a"))
		return true
	st().raids_lost = int(st().raids_lost) + 1
	var s := silo(wi)
	var took := 0
	for k in s.keys():
		var t := int(floor(float(s[k]) * RAID_TAKE))
		s[k] = int(s[k]) - t
		took += t
		if int(s[k]) <= 0:
			s.erase(k)
	var hit: Array = cells(wi).filter(func(x): return str(x.key) != "terminal" and bool(x.get("on", true)))
	var what := ""
	if not hit.is_empty():
		var cl: Dictionary = hit[rng.randi() % hit.size()]
		cl.on = false
		what = str(MODULES[str(cl.key)].name)
		_trim_silo(wi)
	g.notify("Raiders hit your outpost on %s: %d units taken%s" % [nm, took, (", the %s knocked offline" % what) if what != "" else ""], Color("#ff8a4a"))
	return false

## You fought them off on foot (surface.gd).
func repelled(wi: int):
	var c: Dictionary = claim_of(wi)
	if c.is_empty() or c.raid.is_empty():
		return
	c.raid = {}
	rev += 1
	st().raids_won = int(st().raids_won) + 1
	var pay: float = g.pay.job_pay(1 + mini(3, g.pay.rank() / 2), 3.0) if g.pay.has_method("job_pay") else 2000.0
	g.earn(pay)
	g.notify("Raid beaten off at your outpost: +%s CR in salvage and bounties" % g.fmt(pay), Color("#8fe07a"))

## Raiders the turrets take out before you land.
func turret_kills(wi: int) -> int:
	return working(wi, "turret")

# ------------------------------------------------------------------ text

func career_lines() -> Array:
	if claims().is_empty():
		return []
	var out: Array = ["Outposts"]
	for k in claims():
		var wi := int(k)
		out.append("%s: %d modules, silo %d/%d%s" % [str(g.db.planets[wi].name), cells(wi).size(), silo_units(wi), silo_cap(wi),
			"  ·  UNDER ATTACK" if raid_active(wi) else ("  ·  FULL: collect it" if full_left(wi) >= 0.0 else "")])
	out.append("Mined %d units%s  ·  raids won %d, lost %d" % [int(st().made), ("  ·  cooked %d" % int(st().get("cooked", 0))) if int(st().get("cooked", 0)) > 0 else "", int(st().raids_won), int(st().raids_lost)])
	return out

## Every module's ground footprint on the claim map, in tiles (surface_gen).
static func cell_rect_tiles(origin: Vector2i, x: int, y: int, s: Vector2i) -> Rect2i:
	return Rect2i(origin + Vector2i(x, y) * CELL_T, s * CELL_T)

## Dev (--outpost): claim this planet (or the first landable one in its
## system) and build a sample outpost on it. Returns the site key.
func dev_full(wi: int, with_raid := false) -> String:
	if ptype(wi) == "gas" or wi == g.db.capital_planet(g.db.system_of(wi)):
		var sy: Dictionary = g.db.systems[g.db.system_of(wi)]
		for w2 in range(int(sy.first), int(sy.first) + int(sy.count)):
			if ptype(w2) != "gas" and w2 != g.db.capital_planet(g.db.system_of(wi)):
				wi = w2
				break
	g.S.credits = maxf(float(g.S.credits), 2000000.0)
	if g.get("progress") != null and g.progress.has_method("open_system"):
		g.progress.open_system(g.db.system_of(wi))
	if not has_claim(wi):
		claims()[str(wi)] = {"cells": [], "silo": {}, "made": 0, "acc": {}, "raid": {}, "seed": 4001 + wi * 7717, "refine_t": 0.0, "raid_t": -1.0}
		_add_cell(claim_of(wi), "terminal", TERMINAL_AT.x, TERMINAL_AT.y)
	g.S.current = wi
	for sm in seams(wi):
		var sp := free_spots(wi, "solar")
		if not sp.is_empty():
			place(wi, "solar", sp[0].x, sp[0].y)
		place(wi, "drill", int(sm.x), int(sm.y))
	# the drug lab goes up where it may (a smuggler's trust, frontier or lawless)
	var keys: Array = ["pad_m", "silo", "refinery", "solar", "lab", "hab", "lifesup", "turret", "turret", "uplink", "garage"]
	if lab_lock(wi) != "":
		keys.erase("lab")
	for key in keys:
		var sp2 := free_spots(wi, key)
		if not sp2.is_empty():
			place(wi, key, sp2[0].x, sp2[0].y)
	if with_raid:
		claim_of(wi).raid = {"t": RAID_WINDOW, "foe": "bandit", "n": 6}
	rev += 1
	return site_key(wi)
