extends RefCounted
## Miner career (rework milestone 6): plots, rights and illegal mining.
##
## A plot is one of a ring's twelve sectors (claims.gd). This adds:
##  * Survey grades A to D (seeded per plot). Unknown until you fly through
##    the plot with the ship (a survey takes 6 seconds inside it). The grade
##    adds a share of extra ore to what your ship mines on plots you hold rights to.
##  * Contract plots: a station posts a job to mine N units from a given
##    plot. Rights come with the job; finishing pays.
##  * Illegal mining: your ship mining a plot that another faction holds,
##    without a contract, is unlicensed mining (a fine) wherever
##    there is law to see it.
##  * Cindrite: some plots on the Frontier and in the Outer Rim carry veins of
##    restricted ore. Part of what you mine there comes out as Cindrite, which
##    is contraband (it goes in the smuggler's hold), and mining it in lawful
##    space is a crime.
##
## Mining hooks in one place: the change in your ore hold each step, tagged
## with the plot you are in. State: S.plots (store).

var g
var store_key := "plots"

const GRADES := ["A", "B", "C", "D"]
const GRADE_BONUS := {"A": 0.3, "B": 0.15, "C": 0.05, "D": 0.0}
const GRADE_WEIGHT := [1, 3, 4, 3]
const SURVEY_TIME := 6.0
const CINDRITE_SHARE := 0.25
const CINDRITE_CHANCE := {"core": 0.0, "frontier": 0.08, "outer": 0.2}
const ILLEGAL_COOL := 120.0
const CONTRACTS := 3
## v0.60 difficulty tiers (tiers.gd, 0 Easy .. 4 Elite): harder contracts
## want bigger loads, pay more a unit, and from Standard up raiders come for
## the plot once you start cutting it. Locked by the ship you fly.
const Tiers := preload("res://src/careers/tiers.gd")
const PLOT_N := [Vector2i(40, 70), Vector2i(70, 110), Vector2i(110, 160), Vector2i(160, 230), Vector2i(230, 320)]
const PLOT_RAIDERS := [[], ["fighter"], ["fighter", "gunship"], ["gunship", "corvette", "fighter"], ["corvette", "frigate", "gunship", "fighter"]]

var rng := RandomNumberGenerator.new()
var last_cargo := -1
var survey_t := 0.0
var survey_k := -1
var illegal_t := 0.0
var bonus_acc := 0.0
var cind_acc := 0.0

func _init(game):
	g = game
	rng.seed = 1357

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"surveyed": {}, "jobs": [], "offers": {}, "next_id": 1, "cindrite": 0, "fines": 0, "mined": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func key(wi: int, k: int) -> String:
	return "%d:%d" % [wi, k]

# ------------------------------------------------------------------ grades

func _seed(wi: int, k: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = (wi * 131 + k) * 7919 + 17
	return r

## A plot's true grade (whether or not you have surveyed it).
func grade(wi: int, k: int) -> String:
	var r := _seed(wi, k)
	var roll := r.randi_range(1, 11)
	# rich regions (galaxy redesign 3.3: the Crucible) lean towards A
	if g.get("regions") != null:
		roll = maxi(1, roll - int(g.regions.content_of_planet(wi).get("grade", 0)))
	var acc := 0
	for i in range(GRADES.size()):
		acc += GRADE_WEIGHT[i]
		if roll <= acc:
			return GRADES[i]
	return "D"

func cindrite(wi: int, k: int) -> bool:
	# never round the home station, never in plots you start with
	if wi == 0 or g.claims.sectors(wi)[posmod(k, g.claims.SECTORS)].get("home", false):
		return false
	var r := _seed(wi, k)
	r.randi()
	var sec: String = g.universe.security_of_planet(wi)
	var extra: float = float(g.regions.content_of_planet(wi).get("cindrite", 0.0)) if g.get("regions") != null else 0.0
	return r.randf() < float(CINDRITE_CHANCE.get(sec, 0.0)) + extra

func surveyed(wi: int, k: int) -> bool:
	return st().surveyed.has(key(wi, k))

## What you know: the grade once surveyed, "?" before.
func known_grade(wi: int, k: int) -> String:
	return grade(wi, k) if surveyed(wi, k) else "?"

# ------------------------------------------------------------------ rights

func contract_on(wi: int, k: int) -> Dictionary:
	for j in st().jobs:
		if int(j.wi) == wi and int(j.k) == k:
			return j
	return {}

## Mining rights for drones and for your ship (home space or a contract).
## v0.77: plot leases are gone.
func has_rights(wi: int, k: int) -> bool:
	return g.claims.owned(wi, k) or not contract_on(wi, k).is_empty()

## Mining here breaks the law: a plot another faction holds, without rights.
func illegal(wi: int, k: int) -> bool:
	var own: String = g.claims.owner(wi, k)
	return own != "" and own != g.claims.PLAYER and not has_rights(wi, k)

# --------------------------------------------------------------- contracts

## v0.86: a mining contract is priced on the pay scale (payscale.gd) like
## every other contract: the minutes the tier's ship takes to cut the load
## (UNITS_PM, measured with the mission bot's mining run) plus the trip.
## It was n x 22 + 600 whatever the tier, so a Hard plot paid about a third
## of the Hard rate and an Elite one a sixth. You keep the ore as well.
const UNITS_PM := [36.0, 41.0, 54.0, 59.0, 58.0]
const TRIP_MIN := 1.5
func pay_for(n: int, tier: int, gr: String) -> float:
	var t := clampi(tier, 0, UNITS_PM.size() - 1)
	var mins := float(n) / float(UNITS_PM[t]) + TRIP_MIN
	return g.pay.tidy(g.pay.job_pay(t, mins) * (1.3 if gr == "D" else 1.0))

func offers(wi: int) -> Array:
	var o: Dictionary = st().offers
	if not o.has(str(wi)) or (o[str(wi)] as Array).is_empty():
		var list: Array = []
		for i in range(CONTRACTS):
			var k := rng.randi_range(0, g.claims.SECTORS - 1)
			if g.claims.owned(wi, k):
				continue
			# v0.60: the plot's system sets the tier (universe.mission_band)
			var tier: int = g.universe.fit_tier(Tiers.roll(g.pay.flying_rank(), rng.randf()), g.db.system_of(wi))
			var nn: Vector2i = PLOT_N[tier]
			var n := rng.randi_range(nn.x, nn.y)
			var gr := grade(wi, k)
			var id := int(st().next_id)
			st().next_id = id + 1
			list.append({"id": id, "wi": wi, "k": k, "n": n, "tier": tier,
				"pay": pay_for(n, tier, gr)})
		o[str(wi)] = list
	return o[str(wi)]

func accept(id: int) -> bool:
	var wi := int(g.S.current)
	for o in offers(wi):
		if int(o.id) == id:
			var why := lock_text(o)
			if why != "":
				g.notify(why, Color("#ff8a4a"))
				return false
			offers(wi).erase(o)
			var j: Dictionary = o.duplicate()
			j.got = 0
			st().jobs.append(j)
			g.bus.emit_event("contract", {"id": "plot:%d" % id, "kind": "plot", "state": "accepted"})
			g.notify("Mining contract: %d units from plot %d" % [int(j.n), int(j.k) + 1], Color("#8fe07a"))
			return true
	return false

# ------------------------------------------------------------------- step

## A contract's tier, 0-4 (old saves: Easy).
func tier_of(j: Dictionary) -> int:
	return Tiers.clamp_idx(int(j.get("tier", 0)))

## Why you can't take this contract yet ("" when you can).
func lock_text(j: Dictionary) -> String:
	return Tiers.ship_lock(tier_of(j), g.pay.flying_rank())

## Claim raiders come for a contract plot the first time you cut it.
func spawn_raiders(j: Dictionary):
	j.raided = true
	var cls: Array = PLOT_RAIDERS[tier_of(j)]
	if cls.is_empty() or int(j.wi) != int(g.S.current):
		return
	var a := randf() * TAU
	for i in range(cls.size()):
		var p: Vector2 = (g.S.player as Vector2) + Vector2.from_angle(a + i * 0.5) * 600.0
		var o: Dictionary = g.combat.spawn(int(j.wi), "rust", str(cls[i]), p)
		o.aggro = true
		o.home = p
	g.combat.alert("Claim raiders inbound: defend your contract plot", Color("#ff6a5a"))

func _mined(wi: int, k: int, n: int):
	st().mined = int(st().mined) + n
	var s := st()
	# survey grade bonus
	# (the three home plots by the station are ordinary ground: no grade bonus)
	# the grade pays off on plots you work by right (home or under
	# contract), surveyed, and not the three ordinary home plots by the station
	if surveyed(wi, k) and has_rights(wi, k) and not g.claims.sectors(wi)[posmod(k, g.claims.SECTORS)].get("home", false):
		bonus_acc += n * float(GRADE_BONUS[grade(wi, k)])
		var extra := int(bonus_acc)
		if extra > 0:
			bonus_acc -= extra
			var cap: int = int(g.ship.st.get("cap", 40)) - int(g.total(g.S.cargo))
			var put := mini(extra, maxi(0, cap))
			if put > 0:
				var best := 0
				for i in range(g.S.cargo.size()):
					if int(g.S.cargo[i]) > int(g.S.cargo[best]):
						best = i
				g.S.cargo[best] = int(g.S.cargo[best]) + put
	# contract progress
	var j := contract_on(wi, k)
	if not j.is_empty():
		if tier_of(j) > 0 and not j.get("raided", false):
			spawn_raiders(j)
		j.got = int(j.got) + n
		if int(j.got) >= int(j.n):
			g.earn(float(j.pay))
			s.jobs.erase(j)
			g.bus.emit_event("contract", {"id": "plot:%d" % int(j.id), "kind": "plot", "state": "done", "wi": wi})
			g.notify("Mining contract complete: +%s CR" % g.fmt(float(j.pay)), Color("#8fe07a"))
	# cindrite veins
	if cindrite(wi, k):
		cind_acc += n * CINDRITE_SHARE
		var c := int(cind_acc)
		if c > 0:
			cind_acc -= c
			var put2: int = g.contraband.add("cindrite", c)
			# the cindrite replaces ore it came out of
			var take := put2
			for i in range(g.S.cargo.size()):
				if take <= 0:
					break
				var a := mini(take, int(g.S.cargo[i]))
				g.S.cargo[i] = int(g.S.cargo[i]) - a
				take -= a
			if put2 > 0:
				s.cindrite = int(s.cindrite) + put2
				if g.universe.lawful(g.db.system_of(wi)) and illegal_t <= 0.0:
					illegal_t = ILLEGAL_COOL
					g.law.report("restricted_ore", wi, g.S.player)
	# unlicensed mining
	if illegal(wi, k) and illegal_t <= 0.0:
		illegal_t = ILLEGAL_COOL
		s.fines = int(s.fines) + 1
		g.law.report("illegal_mining", wi, g.S.player, {"amount": n * 5.0})

func step(dt: float):
	var wi := int(g.S.current)
	illegal_t = maxf(0.0, illegal_t - dt)
	var cargo: int = g.total(g.S.cargo)
	var rg: Dictionary = g.rocks.ring(wi)
	var d: float = (g.S.player as Vector2).distance_to(rg.c)
	var in_ring: bool = d > float(rg.r) - float(rg.w) * 0.7 and d < float(rg.r) + float(rg.w) * 0.7
	var k: int = g.claims.sector_at(wi, g.S.player)
	if last_cargo >= 0 and cargo > last_cargo and in_ring and not g.law.in_prison():
		_mined(wi, k, cargo - last_cargo)
	last_cargo = g.total(g.S.cargo)
	# surveying: stay inside an unsurveyed plot for a few seconds
	if in_ring and not surveyed(wi, k):
		if k != survey_k:
			survey_k = k
			survey_t = 0.0
		survey_t += dt
		if survey_t >= SURVEY_TIME:
			st().surveyed[key(wi, k)] = true
			survey_t = 0.0
			g.notify("Plot %d surveyed: grade %s%s" % [k + 1, grade(wi, k), ", Cindrite veins (restricted)" if cindrite(wi, k) else ""], Color("#7fd3ff"))
			g.bus.emit_event("scanned", {"by": "you", "wi": wi, "plot": k, "grade": grade(wi, k)})
	else:
		survey_t = 0.0

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Mining plots", "Plots surveyed %d  //  ore mined %d  //  Cindrite %d" % [s.surveyed.size(), int(s.mined), int(s.cindrite)]]
	for j in s.jobs:
		out.append("Contract: %s plot %d  %d/%d  (%s CR)" % [g.db.planets[int(j.wi)].name, int(j.k) + 1, int(j.got), int(j.n), g.fmt(float(j.pay))])
	return out
