extends RefCounted
## Colonies, hubs and influence (factions stage 5).
##
## Your station on a planet can be settled as a colony, then raised to a
## hub (a system capital). Each colony follows a template that sets its
## bonus and how its station looks, so every settled planet is different.
## Population grows from supplied goods and pays taxes, which keeps a
## planet earning after its belt is cleared. Influence widens where you
## can claim, and AI factions slowly spread into empty sectors.
##
## State: w.colony = {stage, template, seed, pop, policy, made} per world.
## Views read w.colony.template, w.colony.stage and w.colony.seed to pick
## a unique station look (see colony_look()).

var g

const STAGES := ["Outpost station", "Colony", "Hub"]

const TEMPLATES := {
	"foundry": {"name": "Foundry", "col": Color("#ff9a4a"),
		"desc": "Heavy industry. Workers turn Steel into Hull plating, and claims and outposts here cost 40% less."},
	"bazaar": {"name": "Bazaar", "col": Color("#ffd45e"),
		"desc": "A trade port. Taxes are 50% higher."},
	"spire": {"name": "Research spire", "col": Color("#7fd6ff"),
		"desc": "Scientists add research points from the population."},
	"bastion": {"name": "Bastion", "col": Color("#ff5d6c"),
		"desc": "A fortress. +4 command points and the shipyard here builds 30% faster."},
	"habitat": {"name": "Habitat", "col": Color("#7dffa8"),
		"desc": "Living space. Population can grow 80% larger and grows faster."},
}
const ORDER := ["foundry", "bazaar", "spire", "bastion", "habitat"]

## Colonies are always in space, never on a planet's surface: an orbital
## station, a ring habitat, or a colony dug into a large asteroid. The
## planet below can show city lights that grow with the population.
const FORMS := {"foundry": "asteroid", "bazaar": "orbital", "spire": "orbital", "bastion": "orbital", "habitat": "ring"}
const FORM_NAMES := {"orbital": "orbital station", "ring": "ring habitat", "asteroid": "asteroid colony"}

## Tax policy: credits per person per second, and the effect on growth.
const POLICY := {
	"low": {"name": "Low taxes", "tax": 0.012, "growth": 1.4},
	"normal": {"name": "Normal taxes", "tax": 0.02, "growth": 1.0},
	"high": {"name": "High taxes", "tax": 0.03, "growth": 0.5},
}

const COLONY_SECTORS := 4
const HUB_SECTORS := 7
const HUB_POP := 1500.0
const CAP := [0.0, 2500.0, 9000.0]
## Goods each 1000 people use per minute: Fuel cells for power, plus
## Electronics once the colony is a hub.
const DEMAND := {39: 1.0, 37: 0.5}
const EXPAND_TIME := {"vharr": 900.0, "rust": 1500.0, "concord": 2100.0}

func _init(game):
	g = game

func colony(wi: int) -> Dictionary:
	var w: Dictionary = g.S.worlds[wi]
	if not w.has("colony"):
		w.colony = {"stage": 0, "template": "", "seed": hash(str(g.db.planets[wi].name)) & 0xffff, "pop": 0.0, "policy": "normal", "made": 0.0}
	return w.colony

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

func colony_cost() -> float:
	return 60000.0 * pow(1.6, count(1))

func colony_mats() -> Dictionary:
	return {"33": 40, "37": 10, "39": 12}

func hub_cost() -> float:
	return 250000.0 * pow(1.5, count(2))

func hub_mats() -> Dictionary:
	return {"43": 30, "38": 10, "41": 4}

func found_lock(wi: int) -> String:
	if stage(wi) >= 1:
		return "Already settled"
	if g.claims.owned_count(wi) < COLONY_SECTORS:
		return "Hold %d sectors on this planet (%d now)" % [COLONY_SECTORS, g.claims.owned_count(wi)]
	return g.industry.missing_text(colony_cost(), colony_mats())

func found(wi: int, t: String) -> bool:
	if not TEMPLATES.has(t) or found_lock(wi) != "":
		return false
	if not g.industry.pay(colony_cost(), colony_mats()):
		return false
	var c := colony(wi)
	c.stage = 1
	c.template = t
	c.pop = 200.0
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
	return g.industry.missing_text(hub_cost(), hub_mats())

func raise_hub(wi: int) -> bool:
	if hub_lock(wi) != "":
		return false
	if not g.industry.pay(hub_cost(), hub_mats()):
		return false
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

## Regional administration: each hub supports two more colonies. Beyond
## that, every colony's taxes fall.
func admin_cap() -> int:
	return 2 + 2 * count(2)

func efficiency() -> float:
	var n := count(1)
	if n <= admin_cap():
		return 1.0
	return float(admin_cap()) / float(n)

func pop_cap(wi: int) -> float:
	var s := stage(wi)
	var cap: float = CAP[mini(s, 2)]
	if has_bonus(wi, "habitat"):
		cap *= 1.8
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
	var r: float = float(c.pop) * float(POLICY[str(c.policy)].tax) * efficiency()
	if has_bonus(wi, "bazaar"):
		r *= 1.5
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
	return 0.6 if has_bonus(wi, "foundry") else 1.0

func command_bonus() -> int:
	var n := 0
	for wi in range(g.S.worlds.size()):
		if has_bonus(wi, "bastion"):
			n += 4
		if stage(wi) >= 2:
			n += 4
	return n

func yard_speed(wi: int) -> float:
	return 1.3 if has_bonus(wi, "bastion") else 1.0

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
		var want: float = float(DEMAND[i]) * pop / 1000.0 * dt / 60.0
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
	var r: float = 0.004 * float(POLICY[str(c.policy)].growth) * (0.25 + 0.75 * met)
	if has_bonus(wi, "habitat"):
		r *= 1.3
	if pop < cap:
		pop += r * pop * (1.0 - pop / cap) * dt
	if met < 0.4 or pop > cap:
		pop -= pop * 0.001 * dt
	c.pop = clampf(pop, 50.0, maxf(cap, 50.0))
	# taxes
	var t := tax_rate(wi) * dt
	if t > 0.0:
		g.earn(t)
		c.made = float(c.made) + t
		g.S.stats["colony_tax"] = float(g.S.stats.get("colony_tax", 0.0)) + t
	# template work
	if has_bonus(wi, "spire"):
		g.S.rp = float(g.S.rp) + float(c.pop) * 0.0004 * dt
	if has_bonus(wi, "foundry"):
		c.forge = float(c.get("forge", 0.0)) + float(c.pop) / 1000.0 * dt / 30.0
		while float(c.forge) >= 1.0 and int(g.S.stock[33]) >= 3:
			c.forge = float(c.forge) - 1.0
			g.S.stock[33] = int(g.S.stock[33]) - 3
			g.S.stock[43] = int(g.S.stock[43]) + 1
		c.forge = minf(float(c.forge), 5.0)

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

func offline(t: float) -> float:
	var before := float(g.S.credits)
	var slices := maxi(1, int(ceil(t / 60.0)))
	for i in range(slices):
		step_all(t / slices)
	return float(g.S.credits) - before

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
