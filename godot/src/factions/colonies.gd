extends RefCounted
## Your stations (v0.71; colonies before). The late game is a network of
## stations you own across the galaxy, not territory on a map.
##
## The drop-off hub at a planet you work is an outpost station. With a
## station kit (credits and materials) it becomes a Station, and later a
## Great station. Each follows a speciality that sets its bonus and its look, so
## every station is different; a lawless Free port sells contraband and
## draws smugglers instead of police. Population grows from supplied goods
## and pays taxes into the station account there, collected when you dock
## (accounts.gd). Your stations see their own NPC traffic (traffic.gd), and
## a Great station is crowned with its speciality's megastructure, which
## brings that megastructure's effect (MEGA_OF, game.mega_done()).
##
## State: w.colony = {stage, template, seed, pop, policy, made, targets} per
## world (the old "colony" key, so older saves keep their stations).
## Views read colony_look() to pick a unique station look.

var g

const STAGES := ["Outpost station", "Station", "Great station"]

const TEMPLATES := {
	"mining": {"name": "Mining station", "col": Color("#c9a26b"),
		"desc": "Built into a large asteroid. Claims and outposts here cost 40% less."},
	"manufacturing": {"name": "Factory station", "col": Color("#ff9a4a"),
		"desc": "Factory decks. Workers fill production targets 2.5x faster."},
	"commercial": {"name": "Trade station", "col": Color("#ffd45e"),
		"desc": "A trade port. Taxes are 75% higher."},
	"research": {"name": "Research station", "col": Color("#7fd6ff"),
		"desc": "Laboratories. Scientists license patents: credits from the population."},
	"fortress": {"name": "Fortress station", "col": Color("#ff5d6c"),
		"desc": "+4 command points and the shipyard here builds 30% faster."},
	"logistics": {"name": "Logistics depot", "col": Color("#b18cff"),
		"desc": "Docks and depots. Every station needs 15% fewer goods (up to 45% with three)."},
	"balanced": {"name": "Habitat ring", "col": Color("#7dffa8"),
		"desc": "A ring habitat. Population can grow 50% larger and licenses a few patents."},
	"freeport": {"name": "Lawless free port", "col": Color("#e04bd0"),
		"desc": "No law: no customs or police scans in this planet's space, contraband sells here at black-market prices, and smugglers dock instead of patrols."},
}
const ORDER := ["mining", "manufacturing", "commercial", "research", "fortress", "logistics", "balanced", "freeport"]

## A Great station is crowned with its speciality's megastructure and gets
## its effect (game.mega_done()).
const MEGA_OF := {"fortress": "orbital_shipyard", "manufacturing": "refinery_complex", "mining": "refinery_complex",
	"logistics": "logistics_gate", "commercial": "industrial_ring"}

## Stations are always in space: an orbital station, a ring habitat, or a
## station dug into a large asteroid.
const FORMS := {"mining": "asteroid", "manufacturing": "orbital", "commercial": "orbital", "research": "orbital",
	"fortress": "orbital", "logistics": "orbital", "balanced": "ring", "freeport": "orbital"}
const FORM_NAMES := {"orbital": "orbital station", "ring": "ring habitat", "asteroid": "asteroid station"}

## Goods the colony workers can make toward production targets.
const TARGETABLE := [33, 37, 38, 39, 43, 44]

## Tax policy: credits per person per second, and the effect on growth.
const POLICY := {
	"low": {"name": "Low taxes", "tax": 0.004, "growth": 1.4},
	"normal": {"name": "Normal taxes", "tax": 0.006, "growth": 1.0},
	"high": {"name": "High taxes", "tax": 0.009, "growth": 0.5},
}

const HUB_POP := 1500.0
const CAP := [0.0, 2500.0, 9000.0]
## Goods each 1000 people use per minute: Fuel cells for power, plus
## Electronics once the colony is a hub.
const DEMAND := {39: 1.0, 37: 0.5}
## Base growth a second (logistic): a supplied colony on normal taxes
## reaches hub size in about 50 minutes and fills up in about 90.
const GROWTH := 0.001

func _init(game):
	g = game

func colony(wi: int) -> Dictionary:
	var w: Dictionary = g.S.worlds[wi]
	if not w.has("colony"):
		w.colony = {"stage": 0, "template": "", "seed": hash(str(g.db.planets[wi].name)) & 0xffff, "pop": 0.0, "policy": "normal", "made": 0.0}
	var c: Dictionary = w.colony
	if not c.has("targets"):
		c.targets = {}
	return c

func stage(wi: int) -> int:
	if wi >= g.S.worlds.size():
		return 0
	return int(g.S.worlds[wi].get("colony", {}).get("stage", 0))

func template(wi: int) -> String:
	return str(g.S.worlds[wi].get("colony", {}).get("template", ""))

func has_bonus(wi: int, t: String) -> bool:
	return stage(wi) > 0 and template(wi) == t

func count(min_stage := 1) -> int:
	var n := 0
	for wi in range(g.S.worlds.size()):
		if stage(wi) >= min_stage:
			n += 1
	return n

# ---------------------------------------------------------------- founding

## Settling costs more on later planets and for each colony you already run.
func colony_cost(wi := -1) -> float:
	return 90000.0 * pow(1.6, count(1)) * _rank_mult(wi)

func _rank_mult(wi: int) -> float:
	if wi < 0:
		wi = int(g.S.current)
	return pow(1.0 + g.db.rank(wi), 0.7)

func colony_mats() -> Dictionary:
	return {"33": 40, "37": 10, "39": 12}

func hub_cost(wi := -1) -> float:
	return 250000.0 * pow(1.5, count(2)) * _rank_mult(wi)

func hub_mats() -> Dictionary:
	return {"43": 30, "38": 10, "41": 4}

## v0.71: any planet in a system you have charted; no sectors needed.
func found_lock(wi: int) -> String:
	if stage(wi) >= 1:
		return "Already your station"
	if g.get("progress") != null and g.progress.has_method("system_open") and not g.progress.system_open(g.db.system_of(wi)):
		return "Chart this system first"
	return g.industry.missing_text(colony_cost(wi), colony_mats())

func found(wi: int, t: String) -> bool:
	if not TEMPLATES.has(t) or found_lock(wi) != "":
		return false
	var paid := colony_cost(wi)
	if not g.industry.pay(paid, colony_mats()):
		return false
	if g.get("goals") != null:
		g.goals.on_colony(paid, false)
	var c := colony(wi)
	c.stage = 1
	c.template = t
	c.pop = 200.0
	if t == "manufacturing":
		c.targets = {"43": 20, "39": 30}
	g.S.stats["colonies"] = int(g.S.stats.get("colonies", 0)) + 1
	g.notify("Your %s at %s is open" % [TEMPLATES[t].name, g.db.planets[wi].name], TEMPLATES[t].col)
	if g.progress != null and g.progress.has_method("show_banner"):
		g.progress.show_banner("STATION OPEN", "%s  •  %s" % [g.db.planets[wi].name, TEMPLATES[t].name], TEMPLATES[t].col, 4)
	_traffic_changed()
	return true

## Your stations see their own traffic: rebuild the NPC fleets.
func _traffic_changed():
	var tr = g.get("traffic")
	if tr != null and tr.has_method("build"):
		tr.build()

func hub_lock(wi: int) -> String:
	if stage(wi) < 1:
		return "Open a station here first"
	if stage(wi) >= 2:
		return "Already a Great station"
	if float(colony(wi).pop) < HUB_POP:
		return "Needs %d people (%d now)" % [int(HUB_POP), int(colony(wi).pop)]
	return g.industry.missing_text(hub_cost(wi), hub_mats())

func raise_hub(wi: int) -> bool:
	if hub_lock(wi) != "":
		return false
	var paid := hub_cost(wi)
	if not g.industry.pay(paid, hub_mats()):
		return false
	if g.get("goals") != null:
		g.goals.on_colony(paid, true)
	colony(wi).stage = 2
	# a hub always has a shipyard
	if g.combat != null and g.combat.shipyard(wi).is_empty():
		g.S.worlds[wi].structures.append({"key": "shipyard", "p": Vector2(-260, -120), "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0})
	var mk := str(MEGA_OF.get(template(wi), ""))
	g.notify("%s is now a Great station%s" % [g.db.planets[wi].name, (" crowned with the " + str(g.db.mega_by_key[mk].name)) if mk != "" and g.db.mega_by_key.has(mk) else ""], Color("#ffc457"))
	_traffic_changed()
	return true

## Is the station at wi a Great station crowned with this megastructure?
func crowned(wi: int, key: String) -> bool:
	return stage(wi) >= 2 and str(MEGA_OF.get(template(wi), "")) == key

## Does a Great station of yours carry this megastructure (MEGA_OF)?
func mega_station(key: String) -> int:
	for wi in range(g.S.worlds.size()):
		if stage(wi) >= 2 and str(MEGA_OF.get(template(wi), "")) == key:
			return wi
	return -1

## Lawless free port: no customs, police scans or patrols in its space, and
## its back room fences contraband (contraband.gd).
func lawless(wi: int) -> bool:
	return wi >= 0 and wi < g.S.worlds.size() and has_bonus(wi, "freeport")

func set_policy(wi: int, p: String):
	if POLICY.has(p):
		colony(wi).policy = p

func pop_cap(wi: int) -> float:
	var s := stage(wi)
	var cap: float = CAP[mini(s, 2)]
	if has_bonus(wi, "balanced"):
		cap *= 1.5
	# post-clear: once the belt is cleared, outposts are refitted as housing
	if g.S.worlds[wi].get("done", false):
		cap *= 1.0 + 0.1 * outposts(wi)
	return cap

func outposts(wi: int) -> int:
	var n := 0
	for k in range(g.claims.SECTORS):
		if g.claims.has_outpost(wi, k):
			n += 1
	return n

## Credits a second this colony pays now.
func tax_rate(wi: int) -> float:
	if stage(wi) < 1:
		return 0.0
	var c := colony(wi)
	# later planets are richer markets: taxes rise with planet rank
	var r: float = float(c.pop) * float(POLICY[str(c.policy)].tax) * (1.0 + 0.15 * g.db.rank(wi))
	if has_bonus(wi, "commercial"):
		r *= 1.75
	if g.S.worlds[wi].get("done", false):
		r *= 1.25  # a cleared belt becomes a services economy
	return r

## Influence: a colony lets you claim sectors two steps from your own,
## a hub lets you claim anywhere on the planet.
func in_reach(wi: int, k: int) -> bool:
	var s := stage(wi)
	if s >= 2:
		return true
	var n: int = g.claims.SECTORS
	var reach := 2 if s == 1 else 1
	for d in range(1, reach + 1):
		if g.claims.owned(wi, (k + d) % n) or g.claims.owned(wi, (k - d + n) % n):
			return true
	return false

func cost_mult(wi: int) -> float:
	return 0.6 if has_bonus(wi, "mining") else 1.0

func command_bonus() -> int:
	var n := 0
	for wi in range(g.S.worlds.size()):
		if has_bonus(wi, "fortress"):
			n += 4
		if stage(wi) >= 2:
			n += 4
	return n

func yard_speed(wi: int) -> float:
	return 1.3 if has_bonus(wi, "fortress") else 1.0

func demand_mult() -> float:
	var n := 0
	for wi in range(g.S.worlds.size()):
		if has_bonus(wi, "logistics"):
			n += 1
	return 1.0 - 0.15 * mini(n, 3)

# ---------------------------------------------------------------- simulation

func step_all(dt: float):
	for wi in range(g.S.worlds.size()):
		if stage(wi) >= 1:
			step(wi, dt)

func step(wi: int, dt: float):
	var c := colony(wi)
	var pop := float(c.pop)
	# goods: demand scales with population; shortages slow growth
	var met := 1.0
	var want_total := 0.0
	var got_total := 0.0
	for i in DEMAND:
		if i == 37 and stage(wi) < 2:
			continue
		var want: float = float(DEMAND[i]) * demand_mult() * pop / 1000.0 * dt / 60.0
		c["debt_%d" % i] = float(c.get("debt_%d" % i, 0.0)) + want
		var take := mini(int(c["debt_%d" % i]), int(g.S.stock[i]))
		g.S.stock[i] = int(g.S.stock[i]) - take
		c["debt_%d" % i] = float(c["debt_%d" % i]) - take
		# unpaid demand is forgotten after a minute's worth
		var cap1: float = float(DEMAND[i]) * pop / 1000.0 + 1.0
		var unmet := maxf(0.0, float(c["debt_%d" % i]) - 1.0)
		c["debt_%d" % i] = minf(float(c["debt_%d" % i]), cap1)
		want_total += 1.0
		got_total += 1.0 - clampf(unmet / cap1, 0.0, 1.0)
	if want_total > 0.0:
		met = got_total / want_total
	c.met = met
	var cap := pop_cap(wi)
	var r: float = GROWTH * float(POLICY[str(c.policy)].growth) * (0.25 + 0.75 * met)
	if has_bonus(wi, "balanced"):
		r *= 1.2
	if pop < cap:
		pop += r * pop * (1.0 - pop / cap) * dt
	if met < 0.4 or pop > cap:
		pop -= pop * 0.0002 * dt
	c.pop = clampf(pop, 50.0, maxf(cap, 50.0))
	# taxes wait in the station account until you dock there (accounts.gd)
	var rate := tax_rate(wi)
	var t := rate * dt
	if t > 0.0:
		var put: float = g.accounts.deposit(wi, "tax", t, rate)
		c.made = float(c.made) + put
		g.S.stats["colony_tax"] = float(g.S.stats.get("colony_tax", 0.0)) + put
	# v0.66: research is gone; research colonies license their patents.
	# Like taxes, the fees wait in the station account (accounts.gd).
	var pat := float(c.pop) * (0.002 if has_bonus(wi, "research") else (0.0005 if has_bonus(wi, "balanced") else 0.0))
	if pat > 0.0:
		var put_p: float = g.accounts.deposit(wi, "tax", pat * dt, rate + pat)
		c.made = float(c.made) + put_p
	produce(wi, dt)

## Production targets: workers run factory recipes for targeted goods
## while stock is below target, using real inputs from your stock.
func produce(wi: int, dt: float):
	var c := colony(wi)
	if (c.targets as Dictionary).is_empty():
		return
	var rate := float(c.pop) / 1000.0 * (2.5 if has_bonus(wi, "manufacturing") else 1.0)
	c.work = minf(float(c.get("work", 0.0)) + rate * dt, 200.0)
	for key in c.targets:
		var i := int(key)
		if int(g.S.stock[i]) >= int(c.targets[key]):
			continue
		var r := recipe_for(i)
		if r.is_empty():
			continue
		var cost := float(r.get("time", 6.0)) * 4.0
		while float(c.work) >= cost and int(g.S.stock[i]) < int(c.targets[key]) and g.industry.has_inputs(r):
			c.work = float(c.work) - cost
			for k in r.inp:
				g.S.stock[int(k)] = int(g.S.stock[int(k)]) - int(r.inp[k])
			for k in r.out:
				g.S.stock[int(k)] = int(g.S.stock[int(k)]) + int(r.out[k])
			g.S.stats["colony_made"] = int(g.S.stats.get("colony_made", 0)) + 1

func recipe_for(i: int) -> Dictionary:
	for r in g.db.data.RECIPES:
		if r.building == "factory" and (r.out as Dictionary).has(str(i)) and r.key != "relic_study":
			return r
	return {}

func set_target(wi: int, i: int, n: int):
	var c := colony(wi)
	if n <= 0:
		c.targets.erase(str(i))
	else:
		c.targets[str(i)] = n

# ---------------------------------------------------------------- look

## What the views need to draw a unique station for this planet.
func colony_look(wi: int) -> Dictionary:
	var c: Dictionary = g.S.worlds[wi].get("colony", {})
	var t := str(c.get("template", ""))
	var pop := float(c.get("pop", 0.0))
	# city lights on the planet below: 0..1 with population
	return {"stage": int(c.get("stage", 0)), "template": t, "form": str(FORMS.get(t, "orbital")), "seed": int(c.get("seed", 0)), "pop": pop, "lights": clampf(pop / 9000.0, 0.0, 1.0)}

func draw(d, wi: int):
	var s := stage(wi)
	if s < 1:
		return
	# the voxel world draws real per-template stations; this ring is the fallback
	if g.get("voxel") and g.vworld != null and g.vworld.has_method("has_station") and g.vworld.has_station():
		return
	var ci: CanvasItem = d.ci
	var c := colony(wi)
	var col: Color = TEMPLATES[str(c.template)].col
	var rad := 150.0 if s == 1 else 190.0
	var mods := clampi(int(float(c.pop) / 400.0) + 3, 3, 18)
	var seed_a := float(int(c.seed) % 360) * PI / 180.0
	ci.draw_arc(Vector2.ZERO, rad, 0.0, TAU, 64, Color(col, 0.35), 3.0)
	for i in range(mods):
		var a := seed_a + TAU * i / mods
		var p := Vector2.from_angle(a) * rad
		var sz := 9.0 + float((int(c.seed) >> (i % 8)) & 3) * 2.0
		ci.draw_rect(Rect2(p - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), Color(col, 0.85))
		ci.draw_line(p, p * 0.82, Color(col, 0.5), 2.0)
	if s >= 2:
		ci.draw_arc(Vector2.ZERO, rad + 18.0, 0.0, TAU, 64, Color(col, 0.25), 1.5)
