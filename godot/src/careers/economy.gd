extends RefCounted
## Dynamic market (bounded prices, saturation and recovery, demand events)
## and contracts with faction reputation.
##
## Ore is regional (galaxy 8.4): on top of the global market, each system
## pays its own rate for mined ore, from what its station does with bulk
## ore (careers/market.gd). A refinery or foundry that buys ore pays a
## premium that climbs as its shelf runs short (a raided or blockaded
## supply line makes it dearer); a mining system that sells ore is glutted
## and pays less; a system that does neither pays the plain rate.

var g
const FLOOR := 0.6
const CEIL := 1.6

func _init(game):
	g = game

func mult(i: int) -> float:
	var m := float(g.S.market.mult[i])
	for e in g.S.market.events:
		if int(e.res) == i:
			m *= float(e.mult)
	return clampf(m, FLOOR, CEIL + 0.4)

const ORE_BUY := 0.85     # buyer's rate = ORE_BUY + ORE_SHORT * its bulk ore price factor
const ORE_SHORT := 0.35   # (1.2 at target, up to 1.48 when its shelf runs dry)
const ORE_GLUT := 0.75    # miner's rate = ORE_GLUT + ORE_SPARE * factor (0.85 at target)
const ORE_SPARE := 0.1

## A system's rate for mined ore (1 = the plain global price).
func region_si(si: int) -> float:
	if si < 0 or g.get("market") == null:
		return 1.0
	match g.market.role(si, "bulkore"):
		"buy":
			return ORE_BUY + ORE_SHORT * g.market.factor(si, "bulkore")
		"sell":
			return ORE_GLUT + ORE_SPARE * g.market.factor(si, "bulkore")
	return 1.0

## Galaxy 8.5: the system whose works most need ore: of the systems
## close by (galaxy.LOCAL), the ore buyer paying the highest rate (its yard the
## shortest). -1 when none is open.
func ore_client() -> int:
	if g.get("market") == null or g.get("progress") == null:
		return -1
	var best := -1
	var br := 0.0
	for si in g.galaxy.local():
		if not g.progress.system_open(si) or g.market.role(si, "bulkore") != "buy" or not g.galaxy.reachable(si):
			continue
		var r := region_si(si)
		if r > br:
			best = si
			br = r
	return best

## The ore rate at a planet's system.
func region(wi: int) -> float:
	if wi < 0 or wi >= g.db.planets.size():
		return 1.0
	return region_si(g.db.system_of(wi))

## One line on why this system pays what it does for ore.
func region_note(si: int) -> String:
	var r := region_si(si)
	var pct := int(roundf((r - 1.0) * 100.0))
	match g.market.role(si, "bulkore") if si >= 0 and g.get("market") != null else "":
		"buy":
			var why := "its works are short of ore" if g.market.factor(si, "bulkore") > 1.15 else "its works buy ore"
			return "Ore pays +%d%% here: %s." % [pct, why]
		"sell":
			return "Ore pays %d%% here: ore is mined locally, so the market is glutted." % pct
	return "Ore pays the plain rate here: nobody local buys or mines bulk ore."

## Ore pays up to 10% more with standing at the Concord's mining bodies
## (the old divisions, now organisations in orgs.gd).
func rep_bonus() -> float:
	var best := 0.0
	if g.get("orgs") != null:
		for k in g.reputation.DIVISIONS.values():
			best = maxf(best, g.orgs.value(str(k)))
	return minf(0.1, floorf(best / 100.0) * 0.02)

## Unit price at a planet, including every modifier. Never below 60% of base.
func price(i: int, wi: int, player := false) -> float:
	var base := float(g.db.res(i).value)
	var p := base * mult(i) * region(wi)
	var f: float = 1.0 + int(g.S.upgrades.refine) * g.ups.SALE_PER + rep_bonus()
	var w: Dictionary = g.S.worlds[wi]
	for b in w.structures:
		if b.key == "tradeport":
			f += 0.08
			break
	f += float(g.db.planets[wi].env.get("value", 1.0)) - 1.0
	if w.get("demand", []).has(i):
		f += 0.15
	if g.colonies.crowned(wi, "industrial_ring"):
		f += 0.25
	if player:
		f += float(g.ship.st.get("sale", 0.0)) + g.crew.sale() + g.bonds.deeds.sale()
		if g.ship.E("cargo").name == "Shielded hold" and g.db.rarity(i) >= 1:
			f += 0.1
	return maxf(base * FLOOR, p * f)

func volume(i: int) -> float:
	return 600.0 / sqrt(float(g.db.res(i).value))

## Sell n units: returns credits and applies market saturation.
func sell(i: int, n: int, wi: int, player := false) -> float:
	if n <= 0:
		return 0.0
	var v := price(i, wi, player) * n
	var m: Array = g.S.market.mult
	m[i] = maxf(FLOOR, float(m[i]) - n / volume(i) * 0.1)
	g.S.market.sold[i] = float(g.S.market.sold[i]) + n
	return v

## Offers on the board that are no longer close to you (galaxy.LOCAL) come
## down, so the board you read is always about where you are. Story steps stay.
func drop_far():
	var local: Dictionary = g.galaxy.local()
	for o in g.S.contracts.offers.duplicate():
		if o.has("story"):
			continue
		var si := int(o.get("client", -1))
		if si < 0 and int(o.get("planet", -1)) >= 0:
			si = g.db.system_of(int(o.planet))
		if si < 0 or local.has(si):
			continue
		g.S.contracts.offers.erase(o)
		if o.has("ckey") and g.get("cjobs") != null:
			g.cjobs.st().posted.erase(str(o.ckey))   # it may be posted again when you are back

var board_si := -1            # the system the board was last read for
var board_wait := 0.0         # seconds before trying to fill a short board again
func step(dt: float):
	var mk: Dictionary = g.S.market
	for i in range(mk.mult.size()):
		mk.mult[i] = float(mk.mult[i]) + (1.0 - float(mk.mult[i])) * 0.02 * dt
		mk.sold[i] = float(mk.sold[i]) * exp(-dt / 60.0)
	for e in mk.events.duplicate():
		e.time = float(e.time) - dt
		if float(e.time) <= 0:
			mk.events.erase(e)
	mk.t = float(mk.get("t", 60.0)) - dt
	if float(mk.t) <= 0:
		mk.t = randf_range(75.0, 130.0)
		if mk.events.size() < 3:
			new_event()
	var c: Dictionary = g.S.contracts
	c.refresh = float(c.get("refresh", 30.0)) - dt
	var limit := offer_limit()
	var here: int = g.db.system_of(int(g.S.current))
	if here != board_si:
		board_si = here
		drop_far()
	board_wait -= dt
	if float(c.refresh) <= 0 or (board_wait <= 0.0 and board_count() < limit):
		if float(c.refresh) <= 0:
			c.refresh = 150.0
			if board_count() >= limit:
				# the oldest ordinary offer makes way (ladder contracts stay)
				for o in c.offers:
					if str(o.get("kind", "")) != "combat" and not o.has("ckey") and not o.has("story"):
						c.offers.erase(o)
						break
		while board_count() < limit:
			var o := make_contract()
			if o.is_empty():
				board_wait = 1.0      # nothing to post just now: don't roll again every frame
				break
			c.offers.append(o)
	g.ladder.ensure_offers()
	# conflict contracts: live blockades, raids, sieges and colonies post work
	if g.get("cjobs") != null:
		g.cjobs.step(dt)
	# supply runs: front stockpiles you delivered are used up
	if g.get("sruns") != null:
		g.sruns.step(dt)
	# story chains: each open chain keeps its next step on the board
	if g.get("story") != null:
		g.story.step(dt)

func available_resources() -> Array:
	var out := {}
	for pi in range(mini(int(g.S.unlocked), g.db.planets.size())):
		for r in g.db.planets[pi].resources:
			out[int(r)] = true
	return out.keys()

func new_event():
	var res := available_resources()
	if res.is_empty():
		return
	var i := int(res[randi() % res.size()])
	var pi := randi() % mini(int(g.S.unlocked), g.db.planets.size())
	var pname: String = g.db.planets[pi].name
	var up := randf() < 0.7
	var m := randf_range(1.25, 1.6) if up else randf_range(0.75, 0.85)
	var text = (pname + " shortage: " if up else "Glut from " + pname + ": ") + g.db.res(i).name + " " + ("+" if up else "") + str(roundi((m - 1.0) * 100)) + "%"
	g.S.market.events.append({"res": i, "mult": m, "time": randf_range(150.0, 300.0), "text": text})
	g.notify("Market: " + text, Color("#ffe08a") if up else Color("#9fb3c8"))

# ----------------------------------------------------------------- contracts

## Ordinary offers on the board (the combat ladder's are extra).
func board_count() -> int:
	var n := 0
	for o in g.S.contracts.offers:
		if str(o.get("kind", "")) != "combat" and not o.has("ckey") and not o.has("story"):
			n += 1
	return n

func offer_limit() -> int:
	var n := 6
	for w in g.S.worlds:
		for b in w.structures:
			if b.key == "tradeport":
				return 10
	return n

func make_contract() -> Dictionary:
	var o := _make_contract()
	# mission influence: a faction losing ground pays more for help
	if not o.is_empty() and g.get("influence") != null:
		g.influence.apply_underdog(o)
	return o

## The Concord bodies (orgs.gd, the old divisions) that post each kind of
## board work in the Concord's name.
const BODIES := {
	"deliver": ["haulers", "halvorsen"], "extract": ["halvorsen", "kma"], "jumpers": ["kma", "haulers"],
	"salvage": ["halvorsen", "meridian"], "prospect": ["meridian", "kma"], "clear": ["kma", "halvorsen"],
	"build": ["kma", "halvorsen"], "convoy": ["haulers"], "freight": ["haulers"], "patrol": ["customs"], "repair": ["haulers", "meridian"], "rare": ["meridian", "halvorsen"],
}

func _make_contract() -> Dictionary:
	var c: Dictionary = g.S.contracts
	var fac: Dictionary = {"key": "concord"}
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var scale := 1.0 + top * 0.6
	var kinds := ["deliver", "deliver", "deliver", "extract", "extract", "extract", "jumpers", "jumpers", "salvage", "prospect", "clear", "build", "convoy", "convoy", "patrol", "repair", "freight", "freight"]
	var kind: String = kinds[randi() % kinds.size()]
	# the Rustbanner Clans and the Concord also post work in their territory
	var ai: String = g.factions.contract_faction() if randf() < 0.35 else ""
	if ai != "":
		fac = {"key": ai}
		kind = ["deliver", "extract", "jumpers", "convoy"][randi() % 4]
		# blockade runs come only from real blockades and sieges (conflict_jobs.gd)
	var tier: int = g.jobs.roll_tier()
	if ai == "vharr":
		# Swarm work: hauls, salvage and convoy cover against the Clans,
		# never past Standard (Vharr standing tops out at Unfriendly)
		kind = ["deliver", "salvage", "convoy"][randi() % 3]
		tier = mini(tier, 1)
	# v0.26 reputation: faction job lines, and no work from Hostile posters
	var rp = g.get("reputation")
	var line: Dictionary = rp.roll_line() if rp != null else {}
	if not line.is_empty():
		fac = {"key": str(line.fac)}
		kind = str(line.kind)
		tier = int(line.tier)
	elif rp != null and rp.refuses_work(str(fac.key)):
		return {}
	# Gallows Rock looks for crew once you have been there
	if ai == "" and line.is_empty() and g.sjobs.rock_hires() and randf() < 0.12:
		fac = {"key": "lantern"}
		kind = "plunder"
	var o := {"id": int(c.get("next", 1)), "faction": fac.key, "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
	c.next = int(o.id) + 1
	# work the AI factions don't post themselves comes from a Concord body
	if ai == "" and line.is_empty() and kind != "plunder":
		var bodies: Array = BODIES.get(kind, ["kma"])
		o.org = str(bodies[randi() % bodies.size()])
	var reward := {"credits": 0.0, "items": {}, "rep": (10.0 + top * 2.0) * (1.0 + 0.5 * tier)}
	# every other salvage job is a debris field to clear (orbit_junk.gd)
	if kind == "salvage" and int(o.id) % 2 == 0 and line.is_empty():
		o.sweep = 1
	if kind in g.jobs.FIELD_KINDS:
		if not g.jobs.make(o, reward, top):
			return {}
		g.jobs.maybe_blueprint(o, reward)
		o.reward = reward
		if rp != null:
			rp.apply_line(o, line)
		return o
	match kind:
		"deliver":
			var pool := available_resources()
			for r in g.db.data.RECIPES:
				if not r.has("plan") or g.has_plan(r.plan):
					for k in r.out:
						pool.append(int(k))
			var i := int(pool[randi() % pool.size()])
			var value := float(g.db.res(i).value)
			o.res = i
			o.n = maxi(3, roundi(60.0 * scale / sqrt(value / 6.0)))
			# the goods at a premium, plus the run to the client
			reward.credits = g.pay.tidy(value * o.n * 2.2 * float(g.jobs.TIER_MULT[tier]) + g.pay.job_pay(tier, 3.0))
			o.text = "Deliver " + str(o.n) + " " + g.db.res(i).name
			# galaxy 8.5: the order is for the works that most need ore
			# (the open system paying the most for it, 8.4), and pays its rate
			var client := ore_client()
			if client >= 0:
				o.client = client
				reward.credits = g.pay.tidy(float(reward.credits) * maxf(1.0, region_si(client)))
				o.text += " for the works at " + str(g.universe.station_name(client))
		"clear":
			var pi := -1
			var local: Dictionary = g.galaxy.local()
			for k in range(top, -1, -1):
				if local.has(g.db.system_of(k)) and not g.S.worlds[k].done and not g.S.worlds[k].rocks.is_empty() and g.galaxy.reach_open(k):
					pi = k
					break
			if pi < 0:
				return {}
			var counts := {}
			for r in g.S.worlds[pi].rocks:
				var s: int = g.sector_of(r.p)
				counts[s] = int(counts.get(s, 0)) + 1
			var sec := int(counts.keys()[randi() % counts.size()])
			o.planet = pi
			o.sector = sec
			reward.credits = g.pay.job_pay(tier, 4.0 + 0.3 * int(counts[sec]))
			o.text = "Clear sector " + str(sec + 1) + " of " + g.db.planets[pi].name + " (" + str(counts[sec]) + " rocks)"
		"rare":
			var pool: Array = []
			for i in available_resources():
				if g.db.rarity(int(i)) >= 2 and not g.db.is_money(int(i)):
					pool.append(int(i))
			if pool.is_empty():
				return {}
			var i := int(pool[randi() % pool.size()])
			o.res = i
			o.n = maxi(1, roundi(8.0 / (g.db.rarity(i) - 1)))
			reward.credits = round(float(g.db.res(i).value) * o.n * 3.0 * float(g.jobs.TIER_MULT[tier]))
			o.text = "Recover " + str(o.n) + " " + g.db.res(i).name + " (" + g.db.rarity_name(i) + ")"
		"build":
			var opts: Array = []
			for b in g.db.data.STRUCTURES:
				if g.industry.can_build(b.key):
					opts.append(b)
			var b: Dictionary = opts[randi() % opts.size()]
			# a charted planet you can fly to (your current one always is)
			var spots: Array = []
			var local: Dictionary = g.galaxy.local()
			for k in range(top + 1):
				if local.has(g.db.system_of(k)) and g.galaxy.reach_open(k):
					spots.append(k)
			var pi: int = int(spots[randi() % spots.size()]) if not spots.is_empty() else int(g.S.current)
			o.key = b.key
			o.planet = pi
			reward.credits = round(float(b.cost) * 0.8 * float(g.jobs.TIER_MULT[tier]))
			var comp := [32, 34, 36, 33, 37, 38]
			var item := int(comp[mini(comp.size() - 1, top / 3)])
			reward.items = {str(item): 4 + top}
			o.text = "Build %s %s at %s" % ["an" if str(b.name).left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a", b.name, g.db.planets[pi].name]
	g.jobs.maybe_blueprint(o, reward)
	o.reward = reward
	return o

## The pay tier a contract was priced at (payscale.gd), for its XP.
func contract_tier(o: Dictionary) -> int:
	if str(o.get("kind", "")) == "combat":
		return g.ladder.pay_tier(int(o.get("rung", 0)))
	return int(o.get("tier", 0))

func faction_name(key: String) -> String:
	if g.factions.is_ai(key):
		return str(g.factions.def(key).name)
	if g.get("orgs") != null and g.orgs.known(key):
		return g.orgs.name_of(key)
	return key

## Who posted a board offer: a Concord body by name with its faction
## ("Kepler Mining Authority (Concord)"), else the faction.
func poster_name(o: Dictionary) -> String:
	var org := str(o.get("org", ""))
	var fac := str(o.get("faction", ""))
	if fac == "" and str(o.get("who", "")) != "":
		return g.people.name_of(str(o.who))
	if org != "" and g.get("orgs") != null and g.orgs.known(org):
		return "%s (%s)" % [g.orgs.name_of(org), str(g.factions.def(fac).get("short", fac))] if g.factions.is_ai(fac) else g.orgs.name_of(org)
	return faction_name(fac)

func accept(id: int) -> bool:
	var c: Dictionary = g.S.contracts
	if c.active.size() >= g.jobs.MAX_ACTIVE:
		return false
	for o in c.offers:
		if int(o.id) == id:
			if g.jobs.locked(o):
				return false
			c.offers.erase(o)
			c.active.append(o)
			g.industry.refresh_needed()
			g.jobs.record(o, "taken")
			g.jobs.on_accept(o)
			if g.get("story") != null:
				g.story.on_accept(o)
			return true
	return false

func abandon(id: int):
	for o in g.S.contracts.active:
		if int(o.id) == id:
			g.jobs.on_abandon(o)
			g.jobs.record(o, "abandoned")
			g.S.contracts.active.erase(o)
			if o.has("run"):
				g.runs.put_back(o)
			if o.has("mate"):
				g.bonds.put_back(o)
			return

func progress_of(o: Dictionary) -> float:
	if g.jobs.is_field(o):
		return g.jobs.progress_of(o)
	match str(o.kind):
		"deliver", "rare":
			return clampf(float(g.S.stock[int(o.res)]) / maxf(1.0, int(o.n)), 0.0, 1.0)
		"clear":
			var n := 0
			for r in g.S.worlds[int(o.planet)].rocks:
				if g.sector_of(r.p) == int(o.sector):
					n += 1
			return 1.0 if n == 0 else 0.0
		"build":
			for b in g.S.worlds[int(o.planet)].structures:
				if b.key == o.key:
					return 1.0
	return 0.0

## Deliver contracts consume stock; others complete when the world matches.
func try_complete(o: Dictionary) -> bool:
	if g.jobs.is_field(o) or progress_of(o) < 1.0:
		return false
	if str(o.kind) in ["deliver", "rare"]:
		g.S.stock[int(o.res)] = int(g.S.stock[int(o.res)]) - int(o.n)
	complete(o)
	return true

func complete(o: Dictionary):
	var r: Dictionary = o.reward
	if g.S.contracts.active.has(o):
		g.jobs.record(o, "done")
	g.S.contracts.active.erase(o)
	g.jobs.dismiss_help(o)
	# missions pass 1: a met bonus objective pays extra; the debrief card
	var extra: float = g.brief.on_complete(o) if g.get("brief") != null else 0.0
	extra += g.runs.space_bonus(o)
	if g.get("twists") != null:
		g.twists.cleanup(o)       # a rival crew or reinforcements pull out
	if g.freight.mine(o):
		g.freight.cleanup(o)
	if g.sjobs.mine(o):
		g.sjobs.cleanup(o)
	if g.ojobs.mine(o):
		g.ojobs.cleanup(o)
	if g.tjobs.mine(o):
		g.tjobs.cleanup(o)
	if g.jjobs.mine(o):
		g.jjobs.cleanup(o)
	if g.kjobs.mine(o):
		g.kjobs.cleanup(o)
	if g.mjobs.mine(o):
		g.mjobs.cleanup(o)
	if g.fjobs.mine(o):
		g.fjobs.cleanup(o)
	if g.wjobs.mine(o):
		g.wjobs.done(o)
	g.earn(float(r.credits) + extra)
	g.casting.thank(o)
	for k in r.items:
		g.S.stock[int(k)] = int(g.S.stock[int(k)]) + int(r.items[k])
	if r.has("blueprint"):
		var gl = g.get("goals")
		if gl != null and gl.has_method("grant_blueprint"):
			gl.grant_blueprint(str(r.blueprint), "Mission for " + poster_name(o))
	if g.get("reputation") != null:
		g.reputation.board_gain(o)
	else:
		g.factions.change(str(o.faction), 6.0 * (1.0 + 0.5 * int(o.get("tier", 0))), "contract")
	g.kith.ring()
	g.ladder.on_complete(o)
	g.legacy.on_job(o)
	if g.get("reputation") != null:
		g.reputation.on_board_mission(o, true)
	g.S.contracts.done = int(g.S.contracts.get("done", 0)) + 1
	g.S.stats.contracts = int(g.S.contracts.done)
	g.notify("Mission complete for " + poster_name(o) + ": +" + g.fmt(float(r.credits) + extra) + " CR" + (" (bonus +%s)" % g.fmt(extra) if extra > 0.0 else ""), Color("#7be07b"))
	g.audio.play("contract", Vector2.ZERO)
	g.audio.score.job(true)
	if g.goals:
		var xp: float = roundf(g.pay.xp_for(float(r.credits), contract_tier(o)) + 40.0)
		g.goals.add_xp(xp)
		g.goals.toast("contract", "Mission complete", "+" + g.fmt(float(r.credits)) + " CR · +" + str(int(xp)) + " XP", Color("#7be07b"))
	if int(g.S.contracts.done) >= 10:
		g.progress.unlock_achievement("contracts10")
	if o.has("run"):
		g.runs.on_space(o, true, float(r.credits) + extra)
	g.bonds.job_done()
	if o.has("mate"):
		g.bonds.on_space(o, true)
