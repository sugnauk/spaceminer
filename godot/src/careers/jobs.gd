extends RefCounted
## Mission board: every mission is about mining.
##
## Contracts and field jobs share one board (Industry window, Missions tab,
## or Z). Generation lives in economy.make_contract; this file fills in the
## field missions and runs them:
##   extract   a prize rock of a rare ore sits in a ring; break it and bring
##             the ore home. Priority and Elite rocks are bigger and guarded
##             by Vharr claim-jumpers. Progress counts ore of that kind you
##             deliver after accepting (industry.deliver calls on_delivered).
##   jumpers   a named Vharr claim-jumper prowls your own sectors; drive it
##             off (any kill counts, yours or your fleet's)
##   salvage   a wreck has drifted into your sectors; hold your drone over it
##   prospect  chart a signal on a charted planet (a discovery point)
##   combat    the combat ladder (ladder.gd): a raider group camps on a rim;
##             done when the whole group is gone
## Old kinds (deliver, clear, build) stay as they were. Every mission has a
## tier (Standard, Priority, Elite) that scales pay and danger; higher tiers
## unlock with the poster's reputation. Nothing here takes hold space and
## accepting never takes over the flight controls: Track sets a waypoint.
## State lives on the contract dicts in S.contracts, so saves need nothing new.

var g

const FIELD_KINDS := ["extract", "jumpers", "salvage", "prospect", "haul", "bounty", "combat"]
const MAX_ACTIVE := 5
const SALVAGE_R := 95.0        # hold within this range to strip a wreck
const TIER_NAMES := ["Standard", "Priority", "Elite"]
const TIER_MULT := [1.0, 1.8, 3.0]
const TIER_COL := ["#9fd3ff", "#ffd27a", "#ff8a5c"]
const JUMPER_CLASS := ["fighter", "corvette", "destroyer"]
const JUMPER_ESCORTS := [0, 1, 2]
const PRIZE_SIZE := [34.0, 46.0, 58.0]
const PRIZE_UNITS := [24, 45, 80]
const SALVAGE_TIME := [12.0, 18.0, 25.0]
const RESPAWN := 45.0          # a lost prize rock or target returns after this
const KIND_NAMES := {"deliver": "Ore order", "rare": "Rare ore", "clear": "Clearance", "build": "Expansion",
	"extract": "Extraction", "jumpers": "Bounty", "salvage": "Salvage", "prospect": "Prospecting", "haul": "Hauling", "bounty": "Bounty", "combat": "Combat"}
const FILTERS := [["all", "All"], ["combat", "Combat ladder"], ["ore", "Ore orders"], ["extract", "Extraction"], ["jumpers", "Bounties"], ["field", "Salvage & prospecting"]]
## Minutes a player spends on each field mission before travel (payscale.gd
## turns tier x minutes into pay; travel_mult adds the trip).
const MINUTES := {"extract": 7.0, "jumpers": 5.0, "salvage": 4.0, "prospect": 4.0}
## Progression rank (payscale.gd) each board tier needs on top of reputation.
const TIER_RANK := [0, 1, 2]
const RAIDER_NAMES := ["Kesh-Talon", "Vor Nightcoil", "Ixa the Hollow", "Grex-Nine", "Sable Maw", "Thrask", "Ul-Venna", "Coil Seventeen", "Morrow Fang", "Zhet Ashwing"]

func _init(game):
	g = game

# ---------------------------------------------------------------- tiers

## Highest job tier (0-2) the poster will hand you.
func tier_unlocked(fac: String) -> int:
	var rp = g.get("reputation")
	if rp != null and rp.known(fac):
		var rk: int = rp.rank(fac)
		return 2 if rk >= 4 else (1 if rk >= 3 else 0)
	if g.factions.is_ai(fac):
		var st: float = g.factions.standing(fac)
		return 2 if st >= 50.0 else (1 if st >= 15.0 else 0)
	var r := float(g.S.rep.get(fac, 0.0))
	return 2 if r >= 300.0 else (1 if r >= 100.0 else 0)

## What the poster needs before it offers a tier, for locked offers.
func tier_need(fac: String, tier: int) -> String:
	if tier <= 0:
		return ""
	var rp = g.get("reputation")
	if rp != null and rp.known(fac):
		var why := " (crime stat)" if rp.capped(fac) else ""
		return "Needs %s rank%s" % ["Trusted" if tier >= 2 else "Friendly", why]
	if g.factions.is_ai(fac):
		return "Needs %s standing" % ("Trusted" if tier >= 2 else "Friendly")
	return "Needs %d rep" % (300 if tier >= 2 else 100)

## Highest board tier open to you: reputation and the ships you own.
func tier_open(fac: String) -> int:
	var t := tier_unlocked(fac)
	while t > 0 and g.pay.rank() < int(TIER_RANK[t]):
		t -= 1
	return t

## Why an offer is shut ("" when you can take it).
func lock_text(o: Dictionary) -> String:
	if str(o.get("kind", "")) == "combat":
		return g.ladder.lock_text(int(o.get("rung", 0)))
	var tier := int(o.get("tier", 0))
	if tier > tier_unlocked(str(o.faction)):
		return tier_need(str(o.faction), tier)
	if g.pay.rank() < int(TIER_RANK[clampi(tier, 0, 2)]):
		return "Needs a medium (M) hull or bigger" if tier >= 2 else "Needs a ship you bought"
	return ""

func locked(o: Dictionary) -> bool:
	return lock_text(o) != ""

func roll_tier() -> int:
	var r := randf()
	return 2 if r < 0.14 else (1 if r < 0.44 else 0)

func category(o: Dictionary) -> String:
	match str(o.kind):
		"deliver", "rare", "clear", "build":
			return "ore"
		"extract":
			return "extract"
		"jumpers", "bounty":
			return "jumpers"
		"combat":
			return "combat"
	return "field"

# ---------------------------------------------------------------- generation

## Planets a mission can send you to: every planet you can travel to, away
## from where you are. far=true prefers other star systems (bandit hunts).
## Falls back to your own planet only when nothing else is open yet.
func site_worlds(far := false) -> Array:
	var cur := int(g.S.current)
	var si: int = g.db.system_of(cur)
	var near: Array = []
	var away: Array = []
	for i in range(mini(g.S.worlds.size(), g.db.planets.size())):
		if i == cur or not g.progress.planet_open(i):
			continue
		# home planets past how far you have flown stay out of reach of the
		# old mission board (the station contract boards replace it)
		if i < g.db.home_planets and i >= int(g.S.unlocked):
			continue
		if g.db.system_of(i) == si:
			near.append(i)
		else:
			away.append(i)
	if far and not away.is_empty():
		return away
	var out: Array = near + away
	if out.is_empty():
		out.append(cur)
	return out

## Jumps between two planets' systems (0 inside one system).
func jumps(a: int, b: int) -> int:
	var sa: int = g.db.system_of(a)
	var sb: int = g.db.system_of(b)
	if sa == sb:
		return 0
	if g.get("galaxy") != null and g.galaxy.has_method("route"):
		var r = g.galaxy.route(sa, sb)
		if typeof(r) == TYPE_ARRAY and r.size() > 1:
			return r.size() - 1
	return 1

## Pay for the trip: +35% for another planet, +60% more per jump.
func travel_mult(wi: int) -> float:
	var cur := int(g.S.current)
	if wi == cur:
		return 1.0
	return 1.35 + 0.6 * jumps(cur, wi)

## Where a mission's planet is, for its text.
func place(wi: int) -> String:
	if wi == int(g.S.current):
		return "here"
	var pn: String = g.db.planets[wi].name
	if g.db.system_of(wi) != g.db.system_of(int(g.S.current)):
		return "%s (%s system)" % [pn, g.galaxy.sys(g.db.system_of(wi)).name] if g.get("galaxy") != null else pn
	return pn

## Open space just beyond a world's ring: the outer rim, where bandits camp.
func rim_pos(wi: int) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	var ang: float = g.rocks.base_angle() + randf_range(0.6, TAU - 0.6)
	var r := randf_range(float(rg.out) + 300.0, float(rg.out) + g.ship.BORDER_MARGIN - 350.0)
	return (rg.c + Vector2.from_angle(ang) * r).round()

## A spot on a world's ring: `spread` radians either side of the station's
## arc (your home sectors) or anywhere round the ring when spread >= PI.
func ring_pos(wi: int, spread: float) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	var ang: float = g.rocks.base_angle() + (randf_range(-spread, spread) if spread < PI else randf_range(0.4, TAU - 0.4))
	var r := randf_range(float(rg["in"]) + 40.0, float(rg.out) - 40.0)
	return (rg.c + Vector2.from_angle(ang) * r).round()

## Crafting ores for a reward: discovered, non-money, no rarer than the tier allows.
func craft_reward(tier: int, top: int) -> Dictionary:
	var pool: Array = []
	for i in g.economy.available_resources():
		var t := int(i)
		if not g.db.is_money(t) and g.db.rarity(t) <= tier + 2:
			pool.append(t)
	if pool.is_empty():
		return {}
	var t := int(pool[randi() % pool.size()])
	var n := roundi((6.0 + 5.0 * tier) * (1.0 + top * 0.15) / maxf(1.0, g.db.rarity(t)))
	return {str(t): maxi(2, n)}

func merge_items(a: Dictionary, b: Dictionary) -> Dictionary:
	for k in b:
		a[k] = int(a.get(k, 0)) + int(b[k])
	return a

## The rarest ores in reach, for a prize rock: the world's own rare ores first.
func prize_ore(wi: int, tier: int) -> int:
	var pool: Array = []
	for t in g.db.planets[wi].resources:
		if g.db.rarity(int(t)) >= 2:
			pool.append(int(t))
	if pool.is_empty() or tier >= 2:
		for t in g.economy.available_resources():
			if g.db.rarity(int(t)) >= 2 + mini(tier, 1) and not pool.has(int(t)):
				pool.append(int(t))
	if pool.is_empty():
		for t in g.db.planets[wi].resources:
			pool.append(int(t))
		pool.sort_custom(func(a, b): return g.db.rarity(a) > g.db.rarity(b))
		pool = pool.slice(0, 2)
	return int(pool[randi() % pool.size()])

## Fills a field mission into the offer `o` (economy.make_contract). Returns
## false when it can't be posted right now.
func make(o: Dictionary, reward: Dictionary, top: int) -> bool:
	var tier := int(o.tier)
	var tm: float = TIER_MULT[tier]
	var far := str(o.kind) == "jumpers" or tier >= 2
	var worlds := site_worlds(far)
	var wi := int(worlds[randi() % worlds.size()])
	var cur := int(g.S.current)
	var rk: float = g.db.rank(wi)
	var at: String = (" at " + place(wi)) if wi != cur else ""
	o.planet = wi
	match str(o.kind):
		"extract":
			var t := prize_ore(wi, tier)
			o.res = t
			o.n = PRIZE_UNITS[tier]
			o.got = 0
			o.site = ring_pos(wi, TAU)
			o.rock_id = -1
			o.wait = 0.0
			o.guards = tier
			reward.credits = g.pay.job_pay(tier, MINUTES.extract * travel_mult(wi))
			reward.rp = round(12.0 * (rk + 1.0) * tm)
			o.text = "Extract %d %s from a prize rock%s" % [int(o.n), g.db.res(t).name, at] + (" (claim-jumpers guard it)" if tier > 0 else "")
		"jumpers":
			var cls: String = JUMPER_CLASS[tier]
			o.cls = cls
			o.escorts = JUMPER_ESCORTS[tier]
			o.site = rim_pos(wi)
			o.target = RAIDER_NAMES[randi() % RAIDER_NAMES.size()]
			o.ship_id = -1
			o.wait = 0.0
			reward.credits = g.pay.job_pay(tier, MINUTES.jumpers * travel_mult(wi))
			reward.rp = round(10.0 * (rk + 1.0) * tm)
			var gang := (" + %d escort%s" % [int(o.escorts), "" if int(o.escorts) == 1 else "s"]) if int(o.escorts) > 0 else ""
			o.text = "Bounty: %s's claim-jumpers have set up on the outer rim of %s (%s%s)" % [o.target, place(wi), g.combat.cls(cls).name, gang]
		"salvage":
			o.site = ring_pos(wi, TAU) if randf() < 0.6 else rim_pos(wi)
			o.t = 0.0
			o.time = SALVAGE_TIME[tier]
			o.hull = ["survey skiff", "ore barge", "mining tender", "rock hauler", "drill rig"][randi() % 5]
			reward.credits = g.pay.job_pay(tier, MINUTES.salvage * travel_mult(wi))
			reward.rp = round(8.0 * (rk + 1.0) * tm)
			var comp := [32, 34, 33, 36, 37, 38]
			var part := int(comp[mini(comp.size() - 1, top / 3 + tier)])
			reward.items = merge_items(reward.items, {str(part): 2 + tier * 2 + top / 2})
			o.text = "Salvage a wrecked %s%s" % [o.hull, at]
		"prospect":
			var opts: Array = []
			for w2 in site_worlds():
				for p in g.discoveries.open(int(w2)):
					opts.append([int(w2), p])
			if opts.is_empty():
				return false
			var pick: Array = opts[randi() % opts.size()]
			wi = int(pick[0])
			o.planet = wi
			o.poi = int(pick[1].id)
			o.site = pick[1].p
			reward.credits = g.pay.job_pay(tier, MINUTES.prospect * travel_mult(wi))
			reward.rp = round(15.0 * (g.db.rank(wi) + 1.0) * tm)
			o.text = "Prospect a %s%s" % [str(g.discoveries.KINDS[pick[1].kind].name).to_lower(), (" at " + place(wi)) if wi != cur else ""]
		_:
			return false
	reward.items = merge_items(reward.items, craft_reward(tier, top))
	return true

## Blueprint rewards (crafting system): Elite missions always, Priority sometimes.
func maybe_blueprint(o: Dictionary, reward: Dictionary):
	var gl = g.get("goals")
	if gl == null or not gl.has_method("blueprint_pool"):
		return
	var tier := int(o.get("tier", 0))
	if tier == 2 or (tier == 1 and randf() < 0.3):
		var pool = gl.blueprint_pool(tier)
		if typeof(pool) == TYPE_ARRAY and not pool.is_empty():
			reward.blueprint = str(pool[randi() % pool.size()])

# ---------------------------------------------------------------- state

func is_field(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in FIELD_KINDS

func progress_of(o: Dictionary) -> float:
	match str(o.kind):
		"extract":
			return clampf(float(o.get("got", 0)) / maxf(1.0, float(o.n)), 0.0, 1.0)
		"salvage":
			return clampf(float(o.get("t", 0.0)) / maxf(1.0, float(o.get("time", 1.0))), 0.0, 1.0)
		"jumpers", "bounty":
			return 0.5 if not target_ship(o).is_empty() else 0.0
		"combat":
			var n := 1 + (o.get("escorts", []) as Array).size()
			if int(o.get("ship_id", -1)) < 0:
				return 0.0
			return clampf(1.0 - float(group(o).size()) / float(n), 0.0, 1.0)
	return 0.0

## Loose chunks of one ore kind drifting on a world (not yet scooped up).
func loose_ore(w: Dictionary, t: int) -> int:
	var n := 0
	for c in w.get("ore", []):
		if int(c.get("type", -1)) == t:
			n += int(c.n)
	return n

func world_ok(wi: int) -> bool:
	return wi >= 0 and wi < g.S.worlds.size()

func prize_rock(o: Dictionary) -> Dictionary:
	var wi := int(o.get("planet", -1))
	var id := int(o.get("rock_id", -1))
	if id < 0 or not world_ok(wi):
		return {}
	for r in g.S.worlds[wi].get("rocks", []):
		if int(r.id) == id:
			return r
	return {}

func target_ship(o: Dictionary) -> Dictionary:
	var id := int(o.get("ship_id", -1))
	var wi := int(o.get("planet", -1))
	if id < 0 or not world_ok(wi):
		return {}
	return g.combat.find(g.S.worlds[wi], id)

## Every ship still standing from a mission's raider group (leader and guards).
func group(o: Dictionary) -> Array:
	var out: Array = []
	var wi := int(o.get("planet", -1))
	if not world_ok(wi):
		return out
	for x in g.S.worlds[wi].get("warships", []):
		if int(x.get("bounty", -1)) == int(o.id) or int(x.get("guard", -1)) == int(o.id):
			out.append(x)
	return out

## Where the mission wants you next: {planet, p, label}, or {} if nowhere.
func target(o: Dictionary) -> Dictionary:
	var wi := int(o.get("planet", -1))
	match str(o.kind):
		"extract":
			var r := prize_rock(o)
			var nm := str(g.db.res(int(o.res)).name).to_upper()
			if not r.is_empty():
				return {"planet": wi, "p": r.p, "label": "PRIZE ROCK: " + nm}
			if int(o.get("rock_id", -1)) >= 0:
				return {"planet": wi, "p": Vector2.ZERO, "label": "BRING THE %s HOME" % nm}
			return {"planet": wi, "p": o.site, "label": "PRIZE ROCK: " + nm}
		"salvage":
			return {"planet": wi, "p": o.site, "label": "SALVAGE"}
		"prospect":
			return {"planet": wi, "p": o.site, "label": "PROSPECT"}
		"jumpers", "bounty":
			var s := target_ship(o)
			if not s.is_empty():
				return {"planet": wi, "p": s.p, "label": "WANTED: " + str(o.target).to_upper()}
			return {"planet": wi, "p": o.site, "label": "BANDIT CAMP: " + str(o.get("target", "")).to_upper()}
		"combat":
			var left := group(o)
			if not left.is_empty():
				var best: Dictionary = left[0]
				for x in left:
					if g.S.player.distance_to(x.p) < g.S.player.distance_to(best.p):
						best = x
				return {"planet": wi, "p": best.p, "label": "RAIDERS: %d LEFT" % left.size()}
			return {"planet": wi, "p": o.site, "label": "RAIDER CAMP: " + str(o.get("target", "")).to_upper()}
	return {}

## Short "where" text for the tracker and the board.
func where_text(o: Dictionary) -> String:
	if str(o.kind) == "extract" and int(o.get("rock_id", -1)) >= 0 and prize_rock(o).is_empty():
		return "%d/%d" % [int(o.got), int(o.n)]
	var t := target(o)
	if t.is_empty():
		return ""
	if int(t.planet) != int(g.S.current):
		return "at " + str(g.db.planets[int(t.planet)].name)
	var d: float = g.S.player.distance_to(t.p)
	return ("%.1f km" % (d / 1000.0)) if d >= 1000.0 else "%d m" % int(d)

# ---------------------------------------------------------------- actions

func on_accept(o: Dictionary):
	if not is_field(o):
		return
	if int(o.planet) == int(g.S.current):
		spawn(o)

## Point the waypoint at the mission's next stop when it is on this planet.
func track(o: Dictionary) -> bool:
	var t := target(o)
	if t.is_empty() or int(t.planet) != int(g.S.current):
		return false
	g.set_waypoint(t.p)
	return true

func on_abandon(o: Dictionary):
	var wi := int(o.get("planet", -1))
	if not world_ok(wi):
		return
	var s := target_ship(o)
	if not s.is_empty():
		g.S.worlds[wi].warships.erase(s)
	for x in g.S.worlds[wi].get("warships", []).duplicate():
		if int(x.get("guard", -1)) == int(o.id):
			g.S.worlds[wi].warships.erase(x)
	var r := prize_rock(o)
	if not r.is_empty():
		r.erase("prize")

## Put the mission's rock or raiders into the world (when you are there).
func spawn(o: Dictionary):
	match str(o.kind):
		"extract":
			if prize_rock(o).is_empty() and int(o.get("rock_id", -1)) < 0:
				spawn_prize(o)
		"jumpers", "bounty":
			if target_ship(o).is_empty():
				spawn_jumper(o)
		"combat":
			if int(o.get("ship_id", -1)) < 0:
				spawn_raiders(o)

func spawn_prize(o: Dictionary):
	var wi := int(o.planet)
	var w: Dictionary = g.S.worlds[wi]
	var tier := int(o.get("tier", 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o.id) * 7919 + int(o.get("got", 0))
	var left := maxi(4, int(o.n) - int(o.get("got", 0)))
	var r: Dictionary = g.rocks.add_rock(w, o.site, PRIZE_SIZE[tier], int(o.res), -1, roundi(left * 1.35), wi, rng, true)
	r.prize = int(o.id)
	o.rock_id = int(r.id)
	g.rocks.rebuild(wi)
	for k in range(int(o.get("guards", 0))):
		var cls := "fighter" if k == 0 or tier < 2 else "corvette"
		for j in range(2 if k == 0 else 1):
			var e: Dictionary = g.combat.spawn(wi, "vharr", cls, o.site + Vector2.from_angle(TAU * (k * 2 + j) / 4.0) * 90.0)
			e.home = o.site
			e.guard = int(o.id)
	if wi == int(g.S.current) and not g.smoke:
		g.notify("Prize rock of %s charted%s" % [g.db.res(int(o.res)).name, ": claim-jumpers are circling it" if tier > 0 else ""], Color(TIER_COL[tier]))

func spawn_jumper(o: Dictionary):
	var wi := int(o.planet)
	var site: Vector2 = o.site
	var s: Dictionary = g.combat.spawn(wi, "vharr", str(o.cls), site)
	s.home = site
	s.bounty = int(o.id)
	s.wanted = str(o.target)
	o.ship_id = int(s.id)
	for k in range(int(o.get("escorts", 0))):
		var e: Dictionary = g.combat.spawn(wi, "vharr", "fighter", site + Vector2.from_angle(TAU * k / 2.0) * 60.0)
		e.home = site
		e.guard = int(o.id)
	if wi == int(g.S.current) and not g.smoke:
		g.notify("%s's claim-jumpers are camped on the outer rim. Hunt them down." % str(o.target), Color("#ff8a5c"))

## A combat-ladder group: its leader and escorts camp on the rim, Rustbanner
## colours, out for you from the start.
func spawn_raiders(o: Dictionary):
	var wi := int(o.planet)
	var site: Vector2 = o.site
	var s: Dictionary = g.combat.spawn(wi, "rust", str(o.lead), site)
	s.home = site
	s.aggro = true
	s.bounty = int(o.id)
	s.wanted = str(o.get("target", ""))
	o.ship_id = int(s.id)
	var esc: Array = o.get("escorts", [])
	for k in range(esc.size()):
		var e: Dictionary = g.combat.spawn(wi, "rust", str(esc[k]), site + Vector2.from_angle(TAU * k / maxf(1.0, esc.size())) * 70.0)
		e.home = site
		e.aggro = true
		e.guard = int(o.id)
	if wi == int(g.S.current) and not g.smoke:
		g.notify("%s: raiders sighted on the rim. Clear them all." % str(o.get("target", "Contract")), Color("#ff8a5c"))

## combat.destroy calls this for every warship that dies.
func on_kill(s: Dictionary):
	if not s.has("bounty") and not s.has("guard"):
		return
	var id := int(s.get("bounty", s.get("guard", -1)))
	for o in g.S.contracts.active.duplicate():
		if int(o.id) != id:
			continue
		if str(o.kind) == "combat":
			if s.has("bounty"):
				o.lead_down = true
			var left := group(o)
			left.erase(s)
			if left.is_empty():
				g.economy.complete(o)
		elif s.has("bounty"):
			g.economy.complete(o)
		return

## industry.deliver calls this with every hold it pays out (before it empties).
func on_delivered(hold: Array):
	for o in g.S.contracts.active.duplicate():
		if str(o.kind) != "extract" or int(o.get("rock_id", -1)) < 0:
			continue
		var t := int(o.res)
		if t >= 0 and t < hold.size() and int(hold[t]) > 0:
			o.got = mini(int(o.n), int(o.get("got", 0)) + int(hold[t]))
			if int(o.got) >= int(o.n):
				g.economy.complete(o)

## combat.hit_player calls this when your drone is destroyed (nothing to lose now).
func on_drone_lost():
	pass

func fail(o: Dictionary, why: String):
	g.S.contracts.active.erase(o)
	var fac := str(o.faction)
	var rp = g.get("reputation")
	if rp != null and rp.known(fac):
		rp.change(fac, -2.0 if g.factions.is_ai(fac) else -5.0 / rp.DIV_SCALE, "mission failed")
	elif g.factions.is_ai(fac):
		g.factions.change(fac, -2.0, "mission failed")
	else:
		g.S.rep[fac] = maxf(0.0, float(g.S.rep.get(fac, 0.0)) - 5.0)
	g.S.contracts.failed = int(g.S.contracts.get("failed", 0)) + 1
	g.notify("Mission failed for %s: %s" % [g.economy.faction_name(fac), why], Color("#ff6b4a"))

## Every frame on the current planet, with the player's position.
func step(wi: int, pos: Vector2, dt: float):
	for o in g.S.contracts.active.duplicate():
		match str(o.kind):
			"haul":
				# crate hauling was retired: it fought the ore hold
				g.S.contracts.active.erase(o)
				g.notify("A hauling job was cancelled without penalty: missions are now about mining", Color("#9fb3c8"))
			"salvage":
				if int(o.planet) == wi and pos.distance_to(o.site) < SALVAGE_R and not g.combat.flag_down():
					o.t = float(o.get("t", 0.0)) + dt
					if not g.smoke and randf() < dt * 12.0:
						g.fx_spark(o.site + Vector2(randf_range(-14, 14), randf_range(-10, 10)), Color("#ffd27a"), 0.6)
						g.add_beam(pos, o.site, Color("#ffd27a"), 1.5, "unit")
					if float(o.t) >= float(o.time):
						g.economy.complete(o)
			"prospect":
				if g.discoveries.is_found(int(o.planet), int(o.poi)):
					g.economy.complete(o)
			"extract":
				if int(o.planet) != wi:
					continue
				if int(o.get("rock_id", -1)) < 0:
					spawn_prize(o)
				elif prize_rock(o).is_empty() and int(o.got) < int(o.n) and loose_ore(g.S.worlds[wi], int(o.res)) + int(g.S.cargo[int(o.res)]) == 0:
					# the rock is gone and its ore with it: a new one is charted
					o.wait = float(o.get("wait", 0.0)) + dt
					if float(o.wait) >= RESPAWN:
						o.wait = 0.0
						o.site = ring_pos(wi, TAU)
						spawn_prize(o)
			"combat":
				# the group spawns when you arrive; a beaten leader stays down
				if int(o.planet) == wi and int(o.get("ship_id", -1)) < 0:
					spawn_raiders(o)
				elif int(o.planet) == wi and group(o).is_empty() and not o.get("lead_down", false):
					o.wait = float(o.get("wait", 0.0)) + dt
					if float(o.wait) >= RESPAWN:
						o.wait = 0.0
						o.ship_id = -1
			"jumpers", "bounty":
				if int(o.planet) == wi and target_ship(o).is_empty():
					o.wait = float(o.get("wait", RESPAWN)) + dt
					if float(o.wait) >= RESPAWN or int(o.get("ship_id", -1)) < 0:
						o.wait = 0.0
						spawn_jumper(o)

# ---------------------------------------------------------------- drawing

## World view: mission sites on this planet.
func draw(d, wi: int):
	var ci = d.ci
	var k := 1.0 / maxf(0.3, g.zoom)
	for o in g.S.contracts.active:
		if not is_field(o):
			continue
		var t := target(o)
		if t.is_empty() or int(t.planet) != wi:
			continue
		if str(o.kind) == "extract" and prize_rock(o).is_empty() and int(o.get("rock_id", -1)) >= 0:
			continue      # ore already loose or in the hold: nothing to mark
		var p: Vector2 = t.p
		var col := Color(TIER_COL[int(o.get("tier", 0))])
		if not d.visible(p, 140):
			continue
		match str(o.kind):
			"extract":
				var r := prize_rock(o)
				var rad: float = (float(r.size) if not r.is_empty() else 30.0) + 14.0
				var pulse := 0.5 + 0.5 * sin(g.time * 3.0 + float(o.id))
				ci.draw_arc(p, rad + pulse * 4.0, 0, TAU, 40, Color(col, 0.75), 2.0 * k)
				for j in range(4):
					var a2: float = j * PI / 2 + PI / 4
					ci.draw_line(p + Vector2.from_angle(a2) * (rad + 4.0), p + Vector2.from_angle(a2) * (rad + 14.0 * k + 6.0), col, 2.0 * k)
				d.label(p + Vector2(0, -rad - 16.0 * k), str(t.label), col, 12)
				continue
			"salvage":
				var voxel: bool = g.vworld != null and g.vworld.layer.has_sprite(g.combat_view.salvage_model(o))
				var rng := RandomNumberGenerator.new()
				rng.seed = int(o.id) * 977
				for i in range(0 if voxel else 9):
					var a := rng.randf() * TAU
					var q: Vector2 = p + Vector2.from_angle(a) * rng.randf_range(4.0, 22.0)
					ci.draw_line(q, q + Vector2.from_angle(a + rng.randf_range(-1, 1)) * rng.randf_range(5.0, 12.0), Color(0.5, 0.48, 0.44), 3.0)
				var f := progress_of(o)
				if f > 0.0:
					ci.draw_arc(p, SALVAGE_R * 0.5, -PI / 2, -PI / 2 + TAU * f, 40, col, 3.0 * k)
				ci.draw_arc(p, SALVAGE_R, 0, TAU, 48, Color(col, 0.25), 1.5 * k)
			"jumpers", "bounty", "combat":
				if not target_ship(o).is_empty() or (str(o.kind) == "combat" and not group(o).is_empty()):
					var r2 := 26.0 * k + 26.0
					ci.draw_arc(p, r2, 0, TAU, 24, Color("#ff5a4a"), 2.0 * k)
					for j in range(4):
						var a3: float = j * PI / 2 + g.time
						ci.draw_line(p + Vector2.from_angle(a3) * (r2 - 6 * k), p + Vector2.from_angle(a3) * (r2 + 6 * k), Color("#ff5a4a"), 2.0 * k)
					d.label(p + Vector2(0, -r2 - 10 * k), str(t.label), Color("#ff8a5c"), 12)
					continue
		var s2 := (11.0 + sin(g.time * 3.0 + float(o.id)) * 2.0) * k
		ci.draw_rect(Rect2(p - Vector2(s2, s2), Vector2(s2, s2) * 2.0), col, false, 2.0 * k)
		ci.draw_circle(p, 2.5 * k, col)
		d.label(p + Vector2(0, -s2 - 9.0 * k), str(t.label), col, 12)

## Minimap pips for mission sites on this planet.
func map_sites(wi: int) -> Array:
	var out: Array = []
	for o in g.S.contracts.active:
		if not is_field(o):
			continue
		if str(o.kind) == "extract" and prize_rock(o).is_empty():
			continue
		var t := target(o)
		if not t.is_empty() and int(t.planet) == wi:
			out.append({"p": t.p, "col": Color("#ff5a4a") if str(o.kind) in ["jumpers", "bounty", "combat"] else Color(TIER_COL[int(o.get("tier", 0))])})
	return out

# ---------------------------------------------------------------- guided start

## The first basic combat contract (combat ladder rung 1, a lone pirate drone
## on the rim of the planet you are at): put on the mission board and, with
## accept (the default), taken at once. Returns the contract dict, or {} if
## it could not be taken (MAX_ACTIVE missions already running). Safe to call
## again: it hands back the one already running. The guided start calls it.
func offer_first_combat(accept := true) -> Dictionary:
	return g.ladder.offer_first(accept)

# ---------------------------------------------------------------- dev

## Dev flag --jobs: fills the board and takes an extraction, a claim-jumper
## and a salvage mission, parking the ship by the prize rock for renders.
func dev_demo():
	g.S.rep[str(g.db.data.FACTIONS[0].key)] = 140.0
	g.S.unlocked = maxi(int(g.S.unlocked), 2)
	var made := {}
	for i in range(120):
		var o: Dictionary = g.economy.make_contract()
		if o.is_empty():
			continue
		var want := int(o.tier) == 1 if str(o.kind) in ["extract", "jumpers"] else true
		if is_field(o) and not made.has(str(o.kind)) and not locked(o) and want and int(o.planet) == 1:
			made[str(o.kind)] = o
		elif g.S.contracts.offers.size() < 8:
			g.S.contracts.offers.append(o)
	for kk in ["extract", "jumpers", "salvage"]:
		if made.has(kk):
			var o: Dictionary = made[kk]
			g.S.contracts.offers.append(o)
			g.economy.accept(int(o.id))
	if "--jobs-here" in OS.get_cmdline_user_args():
		return
	g.travel(1)
	for o in g.S.contracts.active:
		spawn(o)
	if made.has("extract"):
		var r := prize_rock(made.extract)
		if not r.is_empty():
			g.S.player = r.p + Vector2(190, 120)
			g.camera.position = g.S.player
			g.waypoint = null
			g.ship.autopilot = false
