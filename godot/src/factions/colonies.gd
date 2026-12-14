extends RefCounted
## Colonies, hubs and influence (factions stage 5).
##
## Your station on a planet can be settled as a colony, then raised to a
## hub (a system capital). Each colony follows a template that sets its
## bonus and how its station looks, so every settled planet is different.
## Population grows from supplied goods and pays taxes into your station
## account there, collected when you dock (accounts.gd), which keeps a
## planet worth visiting after its belt is cleared. Influence widens where you
## can claim, and AI factions slowly spread into empty sectors.
##
## State: w.colony = {stage, template, seed, pop, policy, made} per world.
## Views read w.colony.template, w.colony.stage and w.colony.seed to pick
## a unique station look (see colony_look()).

var g

const STAGES := ["Outpost station", "Colony", "Hub"]

const TEMPLATES := {
	"mining": {"name": "Mining colony", "col": Color("#c9a26b"),
		"desc": "Built into a large asteroid. Claims and outposts here cost 40% less, and its budget claims and builds first."},
	"manufacturing": {"name": "Manufacturing colony", "col": Color("#ff9a4a"),
		"desc": "Factory decks. Workers fill production targets 2.5x faster."},
	"commercial": {"name": "Commercial colony", "col": Color("#ffd45e"),
		"desc": "A trade port. Taxes are 75% higher."},
	"research": {"name": "Research colony", "col": Color("#7fd6ff"),
		"desc": "Laboratories. Scientists license patents: credits from the population."},
	"fortress": {"name": "Military fortress", "col": Color("#ff5d6c"),
		"desc": "+4 command points, the shipyard here builds 30% faster and its budget keeps defences manned."},
	"logistics": {"name": "Logistics hub", "col": Color("#b18cff"),
		"desc": "Docks and depots. Every colony needs 15% fewer goods (up to 45% with three)."},
	"balanced": {"name": "Balanced colony", "col": Color("#7dffa8"),
		"desc": "A ring habitat. Population can grow 50% larger and licenses a few patents."},
}
const ORDER := ["mining", "manufacturing", "commercial", "research", "fortress", "logistics", "balanced"]

## Colonies are always in space, never on a planet's surface: an orbital
## station, a ring habitat, or a colony dug into a large asteroid. The
## planet below can show city lights that grow with the population.
const FORMS := {"mining": "asteroid", "manufacturing": "orbital", "commercial": "orbital", "research": "orbital",
	"fortress": "orbital", "logistics": "orbital", "balanced": "ring"}
const FORM_NAMES := {"orbital": "orbital station", "ring": "ring habitat", "asteroid": "asteroid colony"}

## Automatic build priorities, spent from the colony's own budget.
const JOBS := {"claims": "Claim sectors in reach", "outposts": "Build outposts", "defence": "Keep point defence manned",
	"fleet": "Keep the fleet requirement", "targets": "Fill production targets"}
const DEFAULT_JOBS := {
	"mining": ["claims", "outposts", "defence", "fleet"],
	"manufacturing": ["targets", "defence", "outposts", "claims"],
	"commercial": ["outposts", "claims", "defence", "fleet"],
	"research": ["defence", "claims", "outposts", "fleet"],
	"fortress": ["defence", "fleet", "claims", "outposts"],
	"logistics": ["outposts", "claims", "defence", "fleet"],
	"balanced": ["claims", "outposts", "defence", "fleet"],
}
const BUDGET_SHARES := [0.0, 0.1, 0.25, 0.5]
## Goods the colony workers can make toward production targets.
const TARGETABLE := [33, 37, 38, 39, 43, 44]

## Tax policy: credits per person per second, and the effect on growth.
const POLICY := {
	"low": {"name": "Low taxes", "tax": 0.004, "growth": 1.4},
	"normal": {"name": "Normal taxes", "tax": 0.006, "growth": 1.0},
	"high": {"name": "High taxes", "tax": 0.009, "growth": 0.5},
}

const COLONY_SECTORS := 4
const HUB_SECTORS := 7
const HUB_POP := 1500.0
const CAP := [0.0, 2500.0, 9000.0]
## Goods each 1000 people use per minute: Fuel cells for power, plus
## Electronics once the colony is a hub.
const DEMAND := {39: 1.0, 37: 0.5}
const EXPAND_TIME := {"vharr": 2400.0, "rust": 3600.0, "concord": 4800.0}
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
	if not c.has("budget"):
		c.budget = 0.25   # share of taxes the colony keeps for its own projects
		c.funds = 0.0
		c.jobs = (DEFAULT_JOBS.get(str(c.template), DEFAULT_JOBS.balanced) as Array).duplicate()
		c.turrets = 2
		c.fleet_req = {}
		c.targets = {}
		c.tick = 0.0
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

func found_lock(wi: int) -> String:
	if stage(wi) >= 1:
		return "Already settled"
	if g.claims.owned_count(wi) < COLONY_SECTORS:
		return "Hold %d sectors on this planet (%d now)" % [COLONY_SECTORS, g.claims.owned_count(wi)]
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
	c.jobs = (DEFAULT_JOBS[t] as Array).duplicate()
	if t == "manufacturing":
		c.targets = {"43": 20, "39": 30}
	g.S.stats["colonies"] = int(g.S.stats.get("colonies", 0)) + 1
	g.notify("%s founded as a %s colony" % [g.db.planets[wi].name, TEMPLATES[t].name], TEMPLATES[t].col)
	if g.progress != null and g.progress.has_method("show_banner"):
		g.progress.show_banner("COLONY FOUNDED", "%s  •  %s" % [g.db.planets[wi].name, TEMPLATES[t].name], TEMPLATES[t].col, 4)
	return true

func hub_lock(wi: int) -> String:
	if stage(wi) < 1:
		return "Found a colony first"
	if stage(wi) >= 2:
		return "Already a hub"
	if float(colony(wi).pop) < HUB_POP:
		return "Needs %d people (%d now)" % [int(HUB_POP), int(colony(wi).pop)]
	if g.claims.owned_count(wi) < HUB_SECTORS:
		return "Hold %d sectors on this planet (%d now)" % [HUB_SECTORS, g.claims.owned_count(wi)]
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
	g.notify("%s is now a system hub" % g.db.planets[wi].name, Color("#ffc457"))
	return true

func set_policy(wi: int, p: String):
	if POLICY.has(p):
		colony(wi).policy = p

# ---------------------------------------------------------------- admin

## Regional administration: colonies are grouped by star system. Each
## system supports two colonies plus two per hub in it; beyond that, taxes
## in that system fall. Settings can be applied to a whole region at once.
func region(wi: int) -> int:
	return int(g.db.system_of(wi))

func region_worlds(r: int) -> Array:
	var out: Array = []
	for wi in range(g.S.worlds.size()):
		if region(wi) == r and stage(wi) >= 1:
			out.append(wi)
	return out

func admin_cap(r := -1) -> int:
	if r < 0:
		r = region(int(g.S.current))
	var hubs := 0
	for wi in region_worlds(r):
		if stage(wi) >= 2:
			hubs += 1
	return 2 + 2 * hubs

func efficiency(r := -1) -> float:
	if r < 0:
		r = region(int(g.S.current))
	var n := region_worlds(r).size()
	if n <= admin_cap(r):
		return 1.0
	return float(admin_cap(r)) / float(n)

## Copy one colony's policy, budget, priorities, defence, fleet
## requirement and targets to every colony in its system.
func apply_region(wi: int) -> int:
	var src := colony(wi)
	var n := 0
	for k in region_worlds(region(wi)):
		if k == wi:
			continue
		var c := colony(k)
		for key in ["policy", "budget", "turrets"]:
			c[key] = src[key]
		for key in ["jobs", "fleet_req", "targets"]:
			c[key] = src[key].duplicate(true)
		n += 1
	return n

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
	var r: float = float(c.pop) * float(POLICY[str(c.policy)].tax) * efficiency(region(wi)) * (1.0 + 0.15 * g.db.rank(wi))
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
	# taxes: the colony keeps its budget share for its own projects; your
	# share waits in the station account until you dock there (accounts.gd)
	var rate := tax_rate(wi)
	var t := rate * dt
	if t > 0.0:
		var keep := t * float(c.budget)
		c.funds = minf(float(c.funds) + keep, 2.0e6)
		var put: float = g.accounts.deposit(wi, "tax", t - keep, rate * (1.0 - float(c.budget)))
		c.made = float(c.made) + keep + put
		g.S.stats["colony_tax"] = float(g.S.stats.get("colony_tax", 0.0)) + keep + put
	# v0.65: research is gone; research colonies license their patents.
	# Like taxes, the fees wait in the station account (accounts.gd).
	var pat := float(c.pop) * (0.002 if has_bonus(wi, "research") else (0.0005 if has_bonus(wi, "balanced") else 0.0))
	if pat > 0.0:
		var put_p: float = g.accounts.deposit(wi, "tax", pat * dt, rate * (1.0 - float(c.budget)) + pat)
		c.made = float(c.made) + put_p
	produce(wi, dt)
	c.tick = float(c.tick) + dt
	if float(c.tick) >= 5.0:
		c.tick = 0.0
		automate(wi)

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

## Spend the colony's own funds on its build priorities, top first.
func automate(wi: int):
	var c := colony(wi)
	for job in c.jobs:
		if job_step(wi, str(job)):
			return

func _spend(c: Dictionary, cost: float, act: Callable) -> bool:
	if float(c.funds) < cost:
		return false
	g.S.credits = float(g.S.credits) + cost
	c.funds = float(c.funds) - cost
	var before := float(g.S.credits)
	var done: bool = act.call()
	if not done:
		g.S.credits = float(g.S.credits) - cost
		c.funds = float(c.funds) + cost
	else:
		# refund any part of the float the action did not use
		var left := float(g.S.credits) - (before - cost)
		if left > 0.0:
			g.S.credits = float(g.S.credits) - left
			c.funds = float(c.funds) + left
	return done

func job_step(wi: int, job: String) -> bool:
	var c := colony(wi)
	var n: int = g.claims.SECTORS
	match job:
		"claims":
			for k in range(n):
				if g.claims.owner(wi, k) == "" and in_reach(wi, k):
					return _spend(c, g.claims.claim_cost(wi), func(): return g.claims.claim(wi, k))
		"outposts":
			for k in range(n):
				if g.claims.outpost_lock(wi, k) in ["", "Not enough credits"]:
					return _spend(c, g.claims.outpost_cost(wi), func(): return g.claims.build_outpost(wi, k))
		"defence":
			if g.combat != null and count_ships(wi, "pdturret") < int(c.turrets):
				return _spend(c, float(g.combat.cls("pdturret").cost), func(): return g.combat.order("pdturret", wi))
		"fleet":
			if g.combat != null:
				for k in c.fleet_req:
					if count_ships(wi, str(k)) < int(c.fleet_req[k]):
						return _spend(c, float(g.combat.cls(str(k)).cost), func(): return g.combat.order(str(k), wi))
	return false

func count_ships(wi: int, cls: String) -> int:
	var n := 0
	for s in g.S.worlds[wi].get("warships", []):
		if str(s.fac) == "you" and str(s.cls) == cls:
			n += 1
	for q in g.combat.navy().queue:
		if int(q.wi) == wi and str(q.cls) == cls:
			n += 1
	return n

func set_fleet_req(wi: int, cls: String, n: int):
	var c := colony(wi)
	if n <= 0:
		c.fleet_req.erase(cls)
	else:
		c.fleet_req[cls] = n

func move_job(wi: int, job: String, dir: int):
	var j: Array = colony(wi).jobs
	var i := j.find(job)
	if i < 0:
		j.append(job)
		return
	var k := clampi(i + dir, 0, j.size() - 1)
	j.remove_at(i)
	j.insert(k, job)

func toggle_job(wi: int, job: String):
	var j: Array = colony(wi).jobs
	if j.has(job):
		j.erase(job)
	else:
		j.append(job)

# ---------------------------------------------------------------- faction spread

## Factions slowly spread into empty sectors beside theirs. The Vharr
## spread fastest. A border pact (stage 4) or your hub stops it.
func step_expansion(wi: int, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	if w.get("stub", false) or stage(wi) >= 2:
		return
	var secs: Array = g.claims.sectors(wi)
	var n := secs.size()
	var t: Dictionary = w.get("spread", {})
	w.spread = t
	for fac in EXPAND_TIME:
		var has := false
		for s in secs:
			if str(s.owner) == fac:
				has = true
				break
		if not has:
			continue
		var d = g.get("diplomacy")
		if d != null and d.has_method("border_pact") and d.border_pact(fac):
			continue
		t[fac] = float(t.get(fac, 0.0)) + dt
		if float(t[fac]) < float(EXPAND_TIME[fac]):
			continue
		t[fac] = 0.0
		for k in range(n):
			if str(secs[k].owner) != "" or secs[k].get("home", false):
				continue
			if str(secs[(k + 1) % n].owner) == fac or str(secs[(k - 1 + n) % n].owner) == fac:
				secs[k].owner = fac
				secs[k].stage = 2
				if w.has("npcs"):
					w.npcs.append({"fac": fac, "home": k, "p": g.claims.centre(wi, k), "a": 0.0, "tid": -1, "load": 0.0, "state": "seek"})
				if wi == int(g.S.current) or stage(wi) >= 1:
					g.notify("The %s moved into sector %d at %s" % [g.factions.def(fac).name, k + 1, g.db.planets[wi].name], g.factions.color(fac))
				break

# ---------------------------------------------------------------- offline

## v0.47: colonies pay nothing while you are away. Taxes are collected in
## person (accounts.gd), so offline time leaves colonies as they were.
func offline(_t: float) -> float:
	return 0.0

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
