extends RefCounted
## Galaxy simulation service (stage 6): runs every world and the factions'
## galaxy-level strategy, at three levels of detail.
##
##   Level 0, active:  the planet you are at. Full physics and rendering,
##                     run by game.sim_step itself.
##   Level 1, nearby:  other planets of your system and of systems one lane
##                     away. The real simulation (rocks, fleets, faction
##                     miners) stepped at 4 Hz with nothing drawn.
##   Level 2, distant: everything else. No positions move and no ship,
##                     projectile or particle is simulated: each fleet's
##                     sustainable throughput (the offline model) removes ore
##                     from the belt and delivers it every few seconds.
##
## The service owns the off-screen clock, so it keeps the economy running
## whatever view is open (the top-down system, the galaxy map, and later
## docking or interiors). It has no drawing code.
##
## Faction strategy: each AI faction earns from the systems it holds, pays
## upkeep on its garrisons, buys strength up to what its systems can support,
## expands into free neighbouring systems and sends fleets against factions it
## is at war with. Fleets travel along lanes and fight battles that can change
## who owns a system, except in protected home regions. It never attacks the
## player (raids on the player belong to the combat stage) and offline it can
## never take territory from the player.
##
## Sovereignty vs control (task 9.1): a battle hands the winner control of a
## system (S.galaxy.owner: garrison, gates, rings, income) but not the law.
## The legal owner (S.galaxy.sov) and its laws, stations and culture stay
## until the occupier has held it long enough to wear the people's loyalty
## to them (S.galaxy.loyalty, 0..100) down to nothing: about SOV_HOLD seconds
## with a full garrison, longer with a thin one, and never while the
## sovereign is fighting to take it back. Then the occupier becomes the
## sovereign with little loyalty, which grows back over LOYAL_REGROW. While
## occupied a system pays its holder less (resistance) and the sovereign
## would rather retake it than attack anywhere else.
##
## Supply-limited militaries (task 9.2): garrisons are built and kept from
## the economy. A faction's war goods (WAR_GOODS: hull plating, machine
## parts, reactor coolant for fuel) come from the station works it controls,
## plus a smaller share bought from works in unclaimed space, that can reach
## its systems over open routes (market.hops) and are working (not
## disrupted, not short of an input; market.gd). Each connected group of a
## faction's systems pools what its works make against what its garrisons
## need into supply(si), 0..1: 1 when they make as much per point of garrison
## cap as the faction's home works do at full health (baseline()). A
## system supports garrison_cap * (SUPPLY_FLOOR .. 1) by its supply; a
## garrison above that wears down over about 1 / SUPPLY_WEAR seconds instead
## of vanishing. Blockade Foundry's routes and its parts and plating stop
## reaching the other Clan holds, then its own works starve of alloys, and
## Clan garrisons thin over the next hour; lift it and they rebuild.

var g
var near_acc := 0.0
var dist_acc := 0.0
var strat_acc := 0.0
var live_t := 0.0
var live: Array = []            # worlds that are not stubs (refreshed every second)
var last := {"near": 0, "distant": 0, "ms": 0.0}

const NEAR_DT := 0.25
const DIST_DT := 5.0
const STRAT_DT := 2.0

## Faction temperament: share of treasury spent on garrisons each step, on
## expansion, and how readily it attacks.
const PERSONA := {
	"vharr": {"mil": 0.55, "expand": 0.5, "aggr": 1.0},
	"rust": {"mil": 0.35, "expand": 0.3, "aggr": 0.25},
	"concord": {"mil": 0.45, "expand": 0.2, "aggr": 0.15},
}
## Who fights whom is faction diplomacy (task 9.3, factions/diplomacy.gd):
## at war, rivals (skirmish only with a big edge), or at peace. The Concord
## and the Clans never fight: both only fight the Vharr.
const STRENGTH_COST := 12.0                   # credits per point of garrison
const UPKEEP := 0.004                         # credits per point per second
const BATTLE_K := 0.05                        # losses per second per enemy point
const SOV_HOLD := 3600.0                      # s of full-garrison occupation to change the sovereign
const MIN_GRIP := 0.25                        # a thin garrison still wears loyalty, slowly
const LOYAL_REGROW := 1800.0                  # s for loyalty to grow from 0 to 100
const NEW_LOYALTY := 20.0                     # loyalty to a sovereign that has just taken over
const LAW_WARN := 300.0                       # plan step 5: warn this long before an occupied system's law changes
const RESIST := 0.5                           # income lost to resistance at full loyalty to the old rulers
const LIBERATE := 1.5                         # a sovereign's eagerness to retake its own systems
const WAR_GOODS := ["plating", "parts", "coolant"]   # hulls, fittings and fuel (9.2)
const SUPPLY_FLOOR := 0.35                    # share of its cap a cut-off garrison still holds (local stores, militia)
const SUPPLY_WEAR := 1.0 / 1800.0             # share of an unsupplied surplus lost each second
const COLONY_CAP := 160.0                   # most garrison a system outside the faction home regions supports (9.6)
const REBUILD_T := 900.0                     # s for shipyards to build a garrison from nothing to its cap (9.6)
const TRADE_SHARE := 0.25                     # works in unclaimed space sell this share to any faction

var _supply := {}                             # si -> 0..1, worked out each strategy step
var _base := {}                               # faction -> baseline()
var _base_db = null
var _works := {}                              # good -> [[si, capacity]] of its works
var _works_db = null
var diplo_changes: Array = []                 # relation changes since offline() last read them

func _init(game):
	g = game

func gs() -> Dictionary:
	return g.galaxy.state()

# ------------------------------------------------------------------ levels

## Simulation level of a world: 0 active, 1 nearby, 2 distant.
func level(wi: int) -> int:
	var cur := int(g.S.current)
	if wi == cur:
		return 0
	var si: int = g.db.system_of(wi)
	var here: int = g.db.system_of(cur)
	if si == here or g.db.systems[here].lanes.has(si):
		return 1
	# a world with warships in it (a garrison or a battle) keeps nearby detail
	# wherever it is, so fights resolve and persist instead of freezing
	if not g.S.worlds[wi].get("warships", []).is_empty():
		return 1
	return 2

func refresh_live():
	live.clear()
	for wi in range(mini(g.S.worlds.size(), g.db.planets.size())):
		var w: Dictionary = g.S.worlds[wi]
		if not w.get("stub", false) or not w.get("intake", []).is_empty():
			live.append(wi)

func step(dt: float):
	live_t -= dt
	# a different save or new game can bring a smaller galaxy: drop stale
	# worlds now so nothing indexes past its planets
	if live_t <= 0.0 or live.is_empty() or int(live.max()) >= mini(g.S.worlds.size(), g.db.planets.size()):
		live_t = 1.0
		refresh_live()
	near_acc += dt
	dist_acc += dt
	strat_acc += dt
	if near_acc >= NEAR_DT:
		var t0 := Time.get_ticks_usec()
		step_nearby(near_acc)
		near_acc = 0.0
		last.ms = (Time.get_ticks_usec() - t0) / 1000.0
	if dist_acc >= DIST_DT:
		step_distant(dist_acc)
		dist_acc = 0.0
	if strat_acc >= STRAT_DT:
		strategy(strat_acc)
		strat_acc = 0.0

## Level 1: the real per-world simulation, throttled, nothing drawn.
func step_nearby(sdt: float):
	var wi_cur := int(g.S.current)
	var n := 0
	for i in live:
		if i == wi_cur or level(i) != 1:
			continue
		var q: Dictionary = g.S.worlds[i]
		if not q.get("intake", []).is_empty():
			g.industry.flush_intake(i)
		regen(i, sdt, 10.0)
		hook("colonies", "step_expansion", [i, sdt])
		if q.units.is_empty() and q.rocks.is_empty():
			continue
		n += 1
		g.factions.step_world(i, sdt)
		hook("combat", "step_world", [i, sdt, false])
		g.rocks.orbit(q, sdt)
		if q.get("agg_dirty", false):
			q.erase("agg_dirty")
			g.rocks.rebuild(i)
			g.fleet.rebuild_claims(i)
		if not q.units.is_empty():
			g.rocks.rebuild(i, true)
			g.rocks.step_ore(q, sdt)
			g.fleet.step_world(i, sdt, false)
	last.near = n

## Belt regrowth runs at a rate per hour, but checking it means summing the
## whole belt; off-screen worlds batch it every `every` seconds.
func regen(wi: int, dt: float, every: float):
	var w: Dictionary = g.S.worlds[wi]
	var acc := float(w.get("regen_dt", 0.0)) + dt
	if acc < every:
		w["regen_dt"] = acc
		return
	w["regen_dt"] = 0.0
	g.rocks.regen(wi, acc)

## Per-world steps other stages add (combat, colonies), null-checked so the
## service runs with or without them.
func hook(mod: String, fn: String, args: Array):
	var m = g.get(mod)
	if m != null and m.has_method(fn):
		m.callv(fn, args)

## Level 2: aggregate economy. Ore leaves the belt at the fleet's sustainable
## rate (the same model as offline progress) and is delivered at once.
func step_distant(ddt: float):
	var n := 0
	for i in live:
		if level(i) != 2:
			continue
		var w: Dictionary = g.S.worlds[i]
		if not w.get("intake", []).is_empty():
			g.industry.flush_intake(i)
		regen(i, ddt, 60.0)
		hook("colonies", "step_expansion", [i, ddt])
		# raid planning is a timer, cheap enough everywhere; once raiders arrive
		# the world has warships and moves up to nearby detail
		hook("combat", "step_raids", [i, ddt])
		if w.units.is_empty() or w.done:
			continue
		n += 1
		aggregate(i, ddt)
	last.distant = n

## Remove and deliver one aggregate step of a world's production. Returns ore moved.
func aggregate(wi: int, dt: float) -> int:
	var w: Dictionary = g.S.worlds[wi]
	var key := "agg_acc"
	var amt: float = float(w.get(key, 0.0)) + float(g.saver.throughput(wi)) * dt * 0.7
	var whole := int(amt)
	w[key] = amt - whole
	if whole <= 0:
		return 0
	var hold: Array = g.empty_cargo()
	var got: int = extract_fast(w, whole, hold)
	if got > 0:
		g.industry.deliver(wi, hold, Vector2.ZERO, false)
		var f: Dictionary = g.industry.flow_of(wi)
		f.mined = float(f.mined) + got
	return got

## Take `amount` ore from loose chunks, then rocks from the end of the list
## (constant time per rock; which rock goes first doesn't matter when nothing
## is drawn). Same layer handling and counting as the offline extract.
func extract_fast(w: Dictionary, amount: int, hold: Array) -> int:
	var got := 0
	while got < amount and not w.ore.is_empty():
		var o: Dictionary = w.ore[w.ore.size() - 1]
		var k := mini(int(o.n), amount - got)
		hold[int(o.type)] = int(hold[int(o.type)]) + k
		o.n = int(o.n) - k
		got += k
		if int(o.n) <= 0:
			w.ore.pop_back()
	while got < amount and not w.rocks.is_empty():
		var r: Dictionary = w.rocks[w.rocks.size() - 1]
		var k := mini(int(r.amount), amount - got)
		hold[int(r.type)] = int(hold[int(r.type)]) + k
		r.amount = int(r.amount) - k
		got += k
		r.hp = float(r.max) * float(r.amount) / maxf(1.0, float(r.get("a0", 1)))
		if int(r.amount) <= 0:
			if r.has("layers") and not r.layers.is_empty():
				var nx: Dictionary = r.layers.pop_front()
				r.type = int(nx.type)
				r.amount = int(nx.amount)
				r.a0 = int(nx.amount)
				r.hp = float(nx.hp)
				r.max = float(nx.hp)
			else:
				w.rocks.pop_back()
				g.S.stats.rocks = int(g.S.stats.get("rocks", 0)) + 1
	if got > 0:
		w["agg_dirty"] = true
	return got

# ---------------------------------------------------------------- strategy

func persona(f: String) -> Dictionary:
	return PERSONA.get(f, {"mil": 0.4, "expand": 0.2, "aggr": 0.2})

func at_war(a: String, b: String) -> bool:
	return g.diplomacy.rel_state(a, b) == "war"

func rivals(a: String, b: String) -> bool:
	return g.diplomacy.rel_state(a, b) == "tension"

## Garrison a system can support: bigger for valuable systems and strongholds,
## never unlimited (home regions included).
func garrison_cap(si: int) -> float:
	var sy: Dictionary = g.db.systems[si]
	var c := 40.0 + float(sy.value) * 2.5
	if str(sy.archetype) == "stronghold":
		c *= 2.0
	# 9.6: a colony in independent space is no fortress world, however rich
	# (else the first to settle the Narrows holds it for good)
	if str(sy.get("faction", "")) == "":
		c = minf(c, COLONY_CAP)
	# 9.5: a faction outpost supports half, a settlement all of it
	if g.get("colonies") != null:
		c *= g.colonies.fmult(si)
	return c

## Credits a system yields its owner per second; an occupied one pays less
## while its people are still loyal to their old rulers.
func income(si: int) -> float:
	var inc := 2.0 + 0.35 * float(g.db.systems[si].value)
	if g.get("colonies") != null:
		inc *= g.colonies.fmult(si)
	if g.galaxy.occupied(si):
		inc *= 1.0 - RESIST * g.galaxy.loyalty(si) / 100.0
	# economy stage 4: your operations there pay its holder dues
	if g.get("presence") != null:
		inc += g.presence.dues(si)
	return inc

## Garrison strength a faction has in a system (0 if it does not hold it).
## The combat stage reads this to size raids.
func strength(f: String, si: int) -> float:
	if str(gs().owner.get(str(si), "")) != f:
		return 0.0
	return float(gs().strength.get(str(si), 0.0))

func total_strength(f: String) -> float:
	var s := gs()
	var t := 0.0
	for k in s.owner:
		if str(s.owner[k]) == f:
			t += float(s.strength.get(k, 0.0))
	for fl in s.fleets:
		if str(fl.fac) == f:
			t += float(fl.strength)
	return t

func systems_of(f: String) -> Array:
	var out: Array = []
	var s := gs()
	for k in s.owner:
		if str(s.owner[k]) == f:
			out.append(int(k))
	return out

## Galaxy share 0..1, value-weighted (the long-term score). "you" and
## "player" both mean the player; faction keys work too.
func share(who: String) -> float:
	return g.galaxy.share("player" if who == "you" else who)

## Hostile strength next to a system: what threatens it.
func threat(si: int) -> float:
	var t := 0.0
	var me: String = g.galaxy.owner(si)
	for j in g.db.systems[si].lanes:
		var o := str(gs().owner.get(str(j), ""))
		if o == "" or o == me:
			continue
		if me == "player":
			if g.factions.tier(o) in ["Hostile", "Unfriendly"]:
				t += float(gs().strength.get(str(j), 0.0))
		elif at_war(o, me) or me == "":
			t += float(gs().strength.get(str(j), 0.0)) * (1.0 if at_war(o, me) else 0.3)
	for fl in gs().fleets:
		if int(fl.to) == si:
			t += float(fl.strength)
	return t

func rng_for(tick: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(gs().seed) * 1000003 + tick * 7919
	return r

## One strategic step for every faction.
func strategy(dt: float, offline := false):
	var s := gs()
	s.tick = int(s.get("tick", 0)) + 1
	var rng := rng_for(int(s.tick))
	sovereignty(dt, offline)
	diplo_changes.append_array(g.diplomacy.relations_step(dt, offline))
	if diplo_changes.size() > 40:
		diplo_changes = diplo_changes.slice(diplo_changes.size() - 40)
	refresh_supply()
	for f in PERSONA:
		var e: Dictionary = g.factions.econ(f)
		var mine := systems_of(f)
		var inc := 0.0
		var upkeep := 0.0
		for si in mine:
			inc += income(si)
			upkeep += float(s.strength.get(str(si), 0.0)) * UPKEEP
		for fl in s.fleets:
			if str(fl.fac) == f:
				upkeep += float(fl.strength) * UPKEEP
		e.credits = float(e.credits) + (inc - upkeep) * dt
		var p := persona(f)
		# garrisons: strengthen threatened borders first, then the rest
		var budget := maxf(0.0, float(e.credits)) * float(p.mil)
		mine.sort_custom(func(a, b): return threat(a) > threat(b))
		for si in mine:
			if s.contested.get(str(si), {}).get("live", false):
				continue     # you are in its battle (fleet_battle.gd): no fresh garrison
			var cur := float(s.strength.get(str(si), 0.0))
			var room := supplied_cap(si) - cur
			if room <= 0.0 or budget < STRENGTH_COST:
				continue
			var buy := minf(room, budget / STRENGTH_COST)
			buy = minf(buy, garrison_cap(si) * dt / REBUILD_T * g.mothers.war_k(f))  # shipyards take time, and more while a mothership is on the slip
			s.strength[str(si)] = cur + buy
			budget -= buy * STRENGTH_COST
			e.credits = float(e.credits) - buy * STRENGTH_COST
		# garrisons above what a system supports (after a victory or a returning
		# fleet) shrink back towards it
		for si in mine:
			if s.contested.get(str(si), {}).get("live", false):
				continue
			var over := float(s.strength.get(str(si), 0.0)) - garrison_cap(si)
			if over > 0.0:
				s.strength[str(si)] = garrison_cap(si) + over * maxf(0.0, 1.0 - 0.05 * dt)
			# 9.2: what its supply cannot keep up wears away slowly
			var sc := supplied_cap(si)
			var short_s := minf(float(s.strength.get(str(si), 0.0)), garrison_cap(si)) - sc
			if short_s > 0.0 and not s.contested.has(str(si)):
				s.strength[str(si)] = float(s.strength[str(si)]) - short_s * minf(1.0, SUPPLY_WEAR * dt)
		# a broke faction's garrisons wither instead of the treasury going negative
		if float(e.credits) < 0.0:
			for si in mine:
				s.strength[str(si)] = float(s.strength.get(str(si), 0.0)) * 0.98
			e.credits = 0.0
		expand(f, p, rng, offline, dt)
		attack(f, p, rng, dt)
	# 9.5: faction colonies order the goods they need to grow
	if g.get("colonies") != null:
		g.colonies.faction_step(dt, offline)
	move_fleets(dt)
	# 9.6: long steps (offline catch-up, soaks) fight in STRAT_DT slices so a
	# battle comes out the same however coarse the step
	var left := dt
	while left > 0.0:
		var bdt := minf(left, STRAT_DT)
		battles(bdt, offline)
		left -= bdt
	# 9.4: blockades, raids, sieges and liberations from what just happened
	if g.get("conflicts") != null:
		g.conflicts.step(dt, rng, offline)
	if g.get("mothers") != null:
		g.mothers.strategy(offline)
	if g.get("news") != null:
		g.news.scan(dt)

# ------------------------------------------------------- supply (9.2)

## Share 0..1 of what a system's garrison needs that its faction's works can
## supply (1 for a system no faction holds, or before the first step).
## War goods you delivered there (supply runs, careers/supply_runs.gd) top
## it up while they last.
func supply(si: int) -> float:
	var s := float(_supply.get(si, 1.0))
	if s < 1.0 and g.get("sruns") != null:
		s = minf(1.0, s + g.sruns.bonus(si))
	# economy stage 4: your base, outposts and drones there help its holder
	if s < 1.0 and g.get("presence") != null:
		s = minf(1.0, s + g.presence.supply_bonus(si))
	return s

## The garrison a system's supply keeps up.
func supplied_cap(si: int) -> float:
	return garrison_cap(si) * (SUPPLY_FLOOR + (1.0 - SUPPLY_FLOOR) * supply(si))

## How much of a works' war good counts for a faction: its own in full,
## unclaimed space's in part, a rival's or yours not at all; nothing from
## works that are stopped or short of an input.
func works_share(f: String, m: int, k: String) -> float:
	var o := str(gs().owner.get(str(m), ""))
	var w := 1.0 if o == f else (TRADE_SHARE if o == "" or (o != "player" and g.diplomacy.allied(o, f)) else 0.0)
	if w <= 0.0 or g.market.is_down(m) or not g.market.short(m, k).is_empty():
		return 0.0
	return w

## What a faction's works make at full health: its own home systems' works
## in full and unclaimed atlas systems' in part, every route open and every
## works running. {good: capacity}, and "cap": the garrison cap of its home
## systems, which that output is sized for.
func baseline(f: String) -> Dictionary:
	if is_same(_base_db, g.db.systems) and _base.has(f):
		return _base[f]
	if not is_same(_base_db, g.db.systems):
		_base = {}
		_base_db = g.db.systems
	var out := {"cap": 0.0}
	for k in WAR_GOODS:
		out[k] = 0.0
	for m in range(g.db.systems.size()):
		var home := str(g.db.systems[m].get("faction", ""))
		if home == f:
			out.cap = float(out.cap) + garrison_cap(m)
		var w := 1.0 if home == f else (TRADE_SHARE if home == "" else 0.0)
		if w <= 0.0:
			continue
		for k in WAR_GOODS:
			if g.market.role(m, k) == "sell":
				out[k] = float(out[k]) + w * g.market.cap(m)
	_base[f] = out
	return out

## Supply of each war good to a group of a faction's systems: {good: share
## 0..1} of what their garrisons need, against the faction's full-health
## output sized for its home garrisons. A faction spread past its home
## systems with no new works stretches its supply thin.
func supply_of(f: String, group: Array, avail := {}) -> Dictionary:
	if avail.is_empty():
		avail = available(f)
	var base := baseline(f)
	var need := 0.0
	for si in group:
		need += garrison_cap(si)
	need /= maxf(1.0, float(base.cap))
	need *= overreach(f)
	var out := {}
	for k in WAR_GOODS:
		var have := 0.0
		for wk in avail[k]:
			if g.market.hops(int(wk[0]), int(group[0])) < INF:
				have += float(wk[1])
		out[k] = clampf(have / maxf(1.0, float(base[k]) * need), 0.0, 1.0)
	return out

## 9.6 anti-snowball (balance doc section 5: holding more costs more): each
## system a faction holds beyond its home region raises what all its
## garrisons need, the more so the more it holds, so a sprawling faction
## runs thinner everywhere and can be pushed back.
const OVERREACH := 0.08
func overreach(f: String) -> float:
	var extra := 0
	for si in systems_of(f):
		if str(g.db.systems[int(si)].get("faction", "")) != f:
			extra += 1
	return 1.0 + OVERREACH * extra * extra

## The works making each war good right now (not stopped, not short of an
## input): {good: [[si, capacity, holder]]}.
func working() -> Dictionary:
	var out := {}
	var wt := works_table()
	var o: Dictionary = gs().owner
	var down := {}
	for k in WAR_GOODS:
		out[k] = []
		for wk in wt[k]:
			var m := int(wk[0])
			if not down.has(m):
				down[m] = g.market.is_down(m)
			if down[m] or not g.market.short(m, k).is_empty():
				continue
			out[k].append([m, float(wk[1]), str(o.get(str(m), ""))])
	return out

## The works whose war goods a faction can use this step, wherever they
## are: {good: [[si, share * capacity]]} (see works_share()).
func available(f: String, live := {}) -> Dictionary:
	if live.is_empty():
		live = working()
	var out := {}
	for k in WAR_GOODS:
		out[k] = []
		for wk in live[k]:
			var w := 1.0 if wk[2] == f else (TRADE_SHARE if wk[2] == "" else 0.0)
			if w > 0.0:
				out[k].append([int(wk[0]), w * float(wk[1])])
	return out

## The works that make each war good: {good: [[si, capacity]]} (what a
## station makes never changes in a galaxy, so it is worked out once).
func works_table() -> Dictionary:
	if is_same(_works_db, g.db.systems) and not _works.is_empty():
		return _works
	_works_db = g.db.systems
	var out := {}
	for k in WAR_GOODS:
		out[k] = []
	for m in range(g.db.systems.size()):
		for k in WAR_GOODS:
			if g.market.role(m, k) == "sell":
				out[k].append([m, g.market.cap(m)])
	return out

## Every faction's systems, in groups that reach each other over open
## routes, each group pooling its works' war goods.
func refresh_supply():
	_supply = {}
	if g.get("market") == null:
		return
	var live := working()
	for f in PERSONA:
		var avail := available(f, live)
		var left := systems_of(f)
		while not left.is_empty():
			var group: Array = []
			var rest: Array = []
			for si in left:
				if group.is_empty() or g.market.hops(int(group[0]), si) < INF:
					group.append(si)
				else:
					rest.append(si)
			left = rest
			var sup := supply_of(f, group, avail)
			var r := 0.0
			for k in WAR_GOODS:
				r += float(sup[k]) / WAR_GOODS.size()
			for si in group:
				_supply[int(si)] = r

## Chance over a step of dt of something with chance p per STRAT_DT step,
## so offline catch-up and soak runs in long steps decide as often as play.
func chance(p: float, dt: float) -> float:
	return 1.0 - pow(1.0 - clampf(p, 0.0, 1.0), dt / STRAT_DT)

## Survey the best free neighbouring system the treasury can afford for a
## colony (9.5: factions/colonies.gd). The system becomes the faction's
## only once delivered goods have built an outpost there; a faction grows
## one colony at a time.
func expand(f: String, p: Dictionary, rng: RandomNumberGenerator, offline: bool, dt := STRAT_DT):
	var e: Dictionary = g.factions.econ(f)
	if rng.randf() > chance(float(p.expand) * 0.2 / lead_mult(f), dt):
		return
	var col = g.get("colonies")
	if col != null and col.growing(f) >= 0:
		return
	var best := -1
	var best_score := -1e9
	for si in systems_of(f):
		for j in g.db.systems[si].lanes:
			j = int(j)
			if not free_for_faction(j):
				continue
			var sc := float(g.db.systems[j].value) - expand_cost(j) / 100.0
			if f == "concord" and str(g.db.systems[j].archetype) == "relic":
				sc += 40.0
			if sc > best_score:
				best_score = sc
				best = j
	if best < 0 or float(e.credits) < expand_cost(best):
		return
	e.credits = float(e.credits) - expand_cost(best)
	if col != null:
		col.survey(f, best, offline)
		return
	var s := gs()
	s.owner[str(best)] = f
	s.strength[str(best)] = garrison_cap(best) * 0.15
	flip_sectors(best, "", f)

func expand_cost(si: int) -> float:
	return 300.0 + float(g.db.systems[si].value) * 30.0

## Systems a faction may settle peacefully: generated, unclaimed, not a free
## port, not the outlaw port (Gallows Rock stays lawless) and not the player's.
func free_for_faction(si: int) -> bool:
	if g.db.is_home(si) or str(g.db.systems[si].archetype) == "commercial":
		return false
	if bool(g.db.systems[si].get("outlaw_port", false)):
		return false
	if str(gs().owner.get(str(si), "")) != "":
		return false
	if g.get("colonies") != null and not g.colonies.fcol(si).is_empty():
		return false    # 9.5: someone is already surveying it
	return g.galaxy.player_sector_share(si) < 0.5

func at_war_or_rival_edge(f: String, o: String, mine: float, theirs: float) -> bool:
	var lead := lead_vs(f, o)
	if at_war(f, o):
		return mine > theirs * 1.15 * lead
	if rivals(f, o):
		return mine > theirs * 3.0 * lead
	return false

## 9.6 anti-snowball: how a faction's galaxy share compares with the fair
## share of the three: above 1 for the leader, below for the underdogs.
## A leader needs a bigger edge to attack and expands less often; an
## underdog fights back with less (clamped LEAD_MIN..LEAD_MAX).
const LEAD_MIN := 0.85
const LEAD_MAX := 2.0
func lead_mult(f: String) -> float:
	var tot := 0.0
	for o in PERSONA:
		tot += g.galaxy.share(o)
	if tot <= 0.0:
		return 1.0
	return clampf(g.galaxy.share(f) / (tot / PERSONA.size()), LEAD_MIN, LEAD_MAX)

const SEND := 0.6         # share of each border garrison an offensive takes
## The same between two factions at odds: the bigger needs the bigger edge.
func lead_vs(f: String, o: String) -> float:
	return clampf(g.galaxy.share(f) / maxf(0.01, g.galaxy.share(o)), LEAD_MIN, LEAD_MAX)

## Send a fleet against a weaker enemy system, gathered from every one of
## the faction's systems next to it (9.6: a combined offensive, so a big
## prize can be retaken by a faction with no single fortress beside it).
func attack(f: String, p: Dictionary, rng: RandomNumberGenerator, dt := STRAT_DT):
	var s := gs()
	if rng.randf() > chance(float(p.aggr) * 0.25, dt):
		return
	for fl in s.fleets:
		if str(fl.fac) == f:
			return   # one offensive at a time keeps fronts readable
	var near := {}           # enemy system -> [own systems next to it]
	for si in systems_of(f):
		for j in g.db.systems[si].lanes:
			j = int(j)
			var o := str(s.owner.get(str(j), ""))
			if o == "" or o == f or o == "player" or g.db.is_home(j):
				continue
			# 9.6: protected home regions never fall, so no fleet is wasted on them
			if g.galaxy.protected(j) or s.contested.has(str(j)):
				continue
			if not near.has(j):
				near[j] = []
			near[j].append(si)
	var best: Array = []
	var best_ratio := 0.0
	for j in near:
		var o := str(s.owner.get(str(j), ""))
		var mine := 0.0
		for si in near[j]:
			mine += float(s.strength.get(str(si), 0.0))
		var theirs: float = float(s.strength.get(str(j), 0.0)) * float(g.galaxy.defence_mult(j))
		# 9.6: judge the edge on the fleet it would send, not the garrisons
		# it leaves behind (Lanchester: it wins only if it outweighs theirs)
		if not at_war_or_rival_edge(f, o, mine * SEND, theirs):
			continue
		var ratio := mine / maxf(1.0, theirs)
		if str(s.sov.get(str(j), "")) == f:
			ratio *= LIBERATE     # its own people, under an occupier
		if ratio > best_ratio:
			best_ratio = ratio
			best = [j]
	if best.is_empty():
		return
	var to: int = best[0]
	var from: int = -1
	var send := 0.0
	for si in near[to]:
		var cur := float(s.strength.get(str(si), 0.0))
		if from < 0 or cur > float(s.strength.get(str(from), 0.0)):
			from = si
		send += cur * SEND
		s.strength[str(si)] = cur * (1.0 - SEND)
	var d: float = g.db.systems[from].pos.distance_to(g.db.systems[to].pos)
	var eta := 20.0 + d * 120.0
	s.fleets.append({"fac": f, "from": from, "to": to, "strength": send, "eta": eta, "total": eta})

func move_fleets(dt: float):
	var s := gs()
	for fl in s.fleets.duplicate():
		fl.eta = float(fl.eta) - dt
		if float(fl.eta) > 0.0:
			continue
		s.fleets.erase(fl)
		var to := int(fl.to)
		var o := str(s.owner.get(str(to), ""))
		if o == str(fl.fac):
			s.strength[str(to)] = float(s.strength.get(str(to), 0.0)) + float(fl.strength)
		elif o == "" or o == "player" or not (at_war(str(fl.fac), o) or rivals(str(fl.fac), o)):
			# target changed hands to someone they won't fight, or a
			# ceasefire or peace was agreed on the way: go home
			var back := int(fl.from)
			if str(s.owner.get(str(back), "")) == str(fl.fac):
				s.strength[str(back)] = float(s.strength.get(str(back), 0.0)) + float(fl.strength)
		else:
			var c: Dictionary = s.contested.get(str(to), {})
			if c.is_empty():
				s.contested[str(to)] = {"att": str(fl.fac), "def": o, "s": float(fl.strength), "from": int(fl.from), "t": 0.0}
				if g.galaxy.known(to) >= 1:
					g.notify("%s fleet attacks %s at %s" % [g.factions.def(str(fl.fac)).short, g.factions.def(o).short, g.db.systems[to].name], Color("#ff8a4a"))
			else:
				c.s = float(c.s) + float(fl.strength)

## Battles between factions: Lanchester-style attrition with the defender's
## terrain bonus. Protected home regions never fall: their garrison holds at a
## floor and the attack breaks off.
func battles(dt: float, offline: bool):
	var s := gs()
	for k in s.contested.keys():
		var si := int(k)
		var c: Dictionary = s.contested[k]
		# a battle that is a galaxy event (galaxy_events.gd) runs slowed down,
		# so it lasts long enough for you to join and swing it
		var bdt := dt * float(c.get("pace", 1.0))
		c.t = float(c.t) + bdt
		var att := float(c.s)
		var def_s := float(s.strength.get(k, 0.0))
		var dm: float = g.galaxy.defence_mult(si)
		var att0 := att
		var def0 := def_s
		att = maxf(0.0, att - BATTLE_K * def_s * dm * bdt)
		def_s = maxf(0.0, def_s - BATTLE_K * float(c.s) * bdt / dm)
		var floor_s := garrison_cap(si) * 0.15 if g.galaxy.protected(si) else 0.0
		def_s = maxf(def_s, floor_s)
		# 9.3: losses make both sides war-weary
		var od := str(s.owner.get(k, ""))
		if od != "" and od != "player":
			g.diplomacy.on_losses(str(c.att), od, (att0 - att) + maxf(0.0, def0 - def_s), si)
		c.s = att
		s.strength[k] = def_s
		if att <= 0.5 or (floor_s > 0.0 and c.t > 120.0):
			# attack broken (or a home region outlasted it): survivors go home
			s.contested.erase(k)
			var back := int(c.from)
			if att > 0.5 and str(s.owner.get(str(back), "")) == str(c.att):
				s.strength[str(back)] = float(s.strength.get(str(back), 0.0)) + att
			continue
		if def_s <= 0.5 and floor_s == 0.0:
			s.contested.erase(k)
			var old := str(s.owner.get(k, ""))
			if not s.sov.has(k):
				s.sov[k] = old
			var sv := str(s.sov.get(k, ""))
			# a neutral neighbour's system won back from its occupier is theirs
			# again: the winning fleet stands guard as its garrison
			var given: bool = sv != "" and g.diplomacy.neutral(sv, str(c.att))
			var to := sv if given else str(c.att)
			s.owner[k] = to
			s.strength[k] = att
			flip_sectors(si, old, to)
			if g.get("influence") != null:
				g.influence.on_flip(si, old, to, "liberated" if sv == to else "taken", offline)
			var line := ""
			if given:
				line = "%s drove the %s out of %s and gave it back to the %s" % [g.factions.def(str(c.att)).name, g.factions.def(old).short, g.db.systems[si].name, g.factions.def(sv).short]
			elif sv == str(c.att):
				line = "%s liberated %s from the %s" % [g.factions.def(sv).name, g.db.systems[si].name, g.factions.def(old).short]
			else:
				line = "%s took %s from the %s; %s law still applies" % [g.factions.def(str(c.att)).name, g.db.systems[si].name, g.factions.def(old).short, g.factions.def(sv).short if sv != "" else "the old"]
			if g.get("news") != null:
				g.news.report("territory", line, [si], {"hist": true, "fac": str(c.att), "from": old})
			if not offline and g.galaxy.known(si) >= 1:
				g.notify(line, Color("#ff8a4a"))

## Task 9.1: loyalty and the legal owner follow sustained control. Runs at
## the start of every strategy step, so every held system has its sovereign
## on record before a battle can change hands.
func sovereignty(dt: float, offline := false):
	var s := gs()
	for k in s.owner.keys():
		var ctl := str(s.owner[k])
		if not s.sov.has(k):
			s.sov[k] = ctl
		var sv := str(s.sov[k])
		var loy := float(s.loyalty.get(k, 100.0))
		if sv == "" or sv == "player" or ctl == "player" or ctl == "" or ctl == sv:
			# peaceful claims and your own space change hands at once; a
			# sovereign's own people grow loyal again over time
			if ctl != "":
				s.sov[k] = ctl
			s.loyalty[k] = minf(100.0, loy + 100.0 * dt / LOYAL_REGROW)
			_law_warned().erase(k)
			continue
		var si := int(k)
		var c: Dictionary = s.contested.get(k, {})
		if not c.is_empty() and str(c.att) == sv:
			continue    # the sovereign is fighting for it: nobody gives up yet
		var grip := clampf(float(s.strength.get(k, 0.0)) / maxf(1.0, garrison_cap(si)), MIN_GRIP, 1.0)
		loy -= 100.0 * dt / SOV_HOLD * grip
		if loy > 0.0:
			s.loyalty[k] = loy
			# plan step 5: the handover is an event, announced ahead
			var lw := _law_warned()
			if loy * SOV_HOLD / (100.0 * grip) <= LAW_WARN and not lw.has(k):
				lw[k] = true
				if not offline and g.galaxy.known(si) >= 1:
					g.notify("%s: %s law takes over in about %d min unless the %s retake it or win its people back" % [g.db.systems[si].name, g.factions.def(ctl).short, maxi(1, int(ceil(loy * SOV_HOLD / (100.0 * grip) / 60.0))), g.factions.def(sv).short], g.factions.color(ctl))
			continue
		_law_warned().erase(k)
		s.sov[k] = ctl
		s.loyalty[k] = NEW_LOYALTY
		if g.get("influence") != null:
			g.influence.on_flip(si, sv, ctl, "law", offline)
		if g.get("authority") != null:
			g.authority.refresh()
		var law := "%s is now %s space: %s law applies" % [g.db.systems[si].name, g.factions.def(ctl).short, g.factions.def(ctl).short]
		if g.get("news") != null:
			g.news.report("territory", law, [si], {"hist": true, "fac": ctl})
		if not offline and g.galaxy.known(si) >= 1:
			g.notify(law, g.factions.color(ctl))

## Plan step 5: seconds until an occupied system's law changes at today's
## grip: -1 when it is not under occupation, -2 while its legal owner is
## fighting for it (the clock stops).
func law_eta(si: int) -> float:
	var s := gs()
	var k := str(si)
	var ctl := str(s.owner.get(k, ""))
	var sv := str(s.sov.get(k, ctl))
	if sv == "" or sv == "player" or ctl == "player" or ctl == "" or ctl == sv:
		return -1.0
	var c: Dictionary = s.contested.get(k, {})
	if not c.is_empty() and str(c.att) == sv:
		return -2.0
	var grip := clampf(float(s.strength.get(k, 0.0)) / maxf(1.0, garrison_cap(si)), MIN_GRIP, 1.0)
	return float(s.loyalty.get(k, 100.0)) * SOV_HOLD / (100.0 * grip)

## Occupied systems already warned of their law change: {si: true}.
func _law_warned() -> Dictionary:
	var s := gs()
	if not s.get("law_warn") is Dictionary:
		s.law_warn = {}
	return s.law_warn

## Hand ring sectors of reached planets to a system's new owner.
func flip_sectors(si: int, from: String, to: String):
	for pi in g.galaxy.planets_of(si):
		var w: Dictionary = g.S.worlds[pi]
		if w.get("stub", false) or not w.has("sectors"):
			continue
		var changed := false
		for sec in w.sectors:
			if from != "" and str(sec.owner) == from:
				sec.owner = to
				changed = true
		if changed:
			w.erase("npcs")

# ----------------------------------------------------------------- offline

## Faction strategy while the player was away, in coarse steps. It never
## touches the player's ships or territory (rule: offline play can't take
## anything from you).
func offline(seconds: float) -> Dictionary:
	var steps := clampi(int(seconds / 60.0), 0, 480)
	var before := {}
	for k in gs().owner:
		before[k] = str(gs().owner[k])
	var dt := seconds / maxf(1.0, steps)
	diplo_changes.clear()
	var t0: float = g.conflicts.now() if g.get("conflicts") != null else 0.0
	for i in range(steps):
		strategy(dt, true)
	var changes: Array = []
	for k in gs().owner:
		var now := str(gs().owner[k])
		if str(before.get(k, "")) != now:
			changes.append("%s now held by the %s" % [g.db.systems[int(k)].name, g.factions.def(now).get("short", now)])
	for e in diplo_changes:
		changes.append("%s and %s: %s" % [g.factions.def(str(e.a)).get("short", e.a), g.factions.def(str(e.b)).get("short", e.b), e.why])
	diplo_changes.clear()
	if g.get("conflicts") != null:
		var cl: Array = g.conflicts.log_list().filter(func(e): return float(e.t) > t0)
		for e in cl.slice(maxi(0, cl.size() - 8)):
			changes.append(str(e.text))
	return {"changes": changes}
