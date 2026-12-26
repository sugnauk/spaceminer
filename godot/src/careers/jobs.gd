extends RefCounted
## Space mission board: mining jobs, the combat ladder, convoys and
## blockades. Its missions show in the Contracts app (J) alongside every
## other job; each one has a tier from tiers.gd. Generation lives in economy.make_contract; this file fills in the
## field missions and runs them:
##   extract   a prize rock of a rare ore sits in a ring; break it and bring
##             the ore home. Priority and Elite rocks are bigger and guarded
##             by Vharr claim-jumpers. Progress counts ore of that kind you
##             deliver after accepting (industry.deliver calls on_delivered).
##   jumpers   a named Vharr claim-jumper prowls your own sectors; drive it
##             off (any kill counts, yours or your fleet's)
##   salvage   a wreck has drifted into your sectors; hold your drone over it.
##             With `sweep` it is a debris field instead (orbit_junk.gd): cut
##             up every piece with the salvage beam
##   prospect  chart a signal on a charted planet (a discovery point)
##   combat    the combat ladder (ladder.gd): a raider group camps on a rim;
##             done when the whole group is gone
##   convoy    (v0.47) escort a line of freighters from the station to the
##             jump point on the rim. Raider waves come for them on the way;
##             enough of them must get through. They wait while you're away.
##   blockade  (v0.47) run relief supplies through a cordon of pirate or Vharr
##             ships ringing a besieged outpost. Ships that spot you turn on
##             you; dock at the outpost to finish. Losing your ship fails it.
##             Since conflict contracts (conflict_jobs.gd) these are posted
##             only by real blockades and sieges, never at random.
##   patrol, plunder, repair, satheft   side_jobs.gd (g.sjobs) runs these
##   bells, choir, hush, tune           oruun_jobs.gd (g.ojobs), the Oruun's own work
##   sow, rounds, herd, blight          thessil_jobs.gd (g.tjobs), the Thessil's own work
##   cradle, pitch, verse, iron, feed, proof   joint_jobs.gd (g.jjobs), the two joint projects
##   fguests, ffetch, flights, farrive   festival_jobs.gd (g.fjobs), work for a station's festival
##   attune, vigil   kin_jobs.gd (g.kjobs), story missions round the Fermata
##   supply, scout, warbase             war_jobs.gd (g.wjobs) runs these
##   land, talk, aboard   steps on foot of a story chain (story.gd)
## Mining under fire (v0.47): once you're past the starter ship (or on a
## Priority or Elite job), cutting a prize rock draws pirate waves. They
## jam your mining laser while they're close and go after your drones.
## Old kinds (deliver, clear, build) stay as they were. Every mission has a
## tier on the shared five-step scale (tiers.gd: Easy, Standard, Hard,
## Veteran, Elite; o.tier is 0-4) that scales pay and danger; higher tiers
## unlock with the poster's reputation and the ships you own. Nothing here takes hold space and
## accepting never takes over the flight controls: Track sets a waypoint.
## State lives on the contract dicts in S.contracts, so saves need nothing new.

var g

const FIELD_KINDS := ["extract", "jumpers", "salvage", "prospect", "haul", "bounty", "combat", "convoy", "blockade", "land", "talk", "patrol", "plunder", "repair", "satheft", "rivallab", "prize", "lift", "aboard", "supply", "scout", "warbase", "muster", "deep", "bells", "choir", "hush", "tune", "sow", "rounds", "herd", "blight", "freight", "cradle", "pitch", "verse", "iron", "feed", "proof", "attune", "vigil", "shadow", "fguests", "ffetch", "flights", "farrive"]
const MAX_ACTIVE := 5
const SALVAGE_R := 95.0        # hold within this range to strip a wreck
const Tiers := preload("res://src/careers/tiers.gd")
const TIER_NAMES := Tiers.NAMES
const TIER_MULT := Tiers.MULT
const TIER_COL := Tiers.COLS
const TOP := 4                 # highest tier index (Elite)
## Per tier (Easy .. Elite): what each mission brings
const JUMPER_CLASS := ["fighter", "corvette", "corvette", "destroyer", "cruiser"]
const JUMPER_ESCORTS := [0, 1, 2, 3, 4]
const Odd := preload("res://src/galaxy/odd_rocks.gd")
const PRIZE_SIZE := [30.0, 40.0, 50.0, 58.0, 66.0]
const PRIZE_UNITS := [20, 36, 55, 80, 110]
const SALVAGE_TIME := [10.0, 15.0, 20.0, 25.0, 32.0]
const CONVOY_SHIPS := [2, 3, 4, 4, 5]
const CONVOY_NEED := [1, 2, 2, 3, 3]
const CONVOY_WAVES := [1, 2, 3, 3, 4]
const CORDON_SIZE := [3, 5, 6, 8, 10]
const RESPAWN := 45.0          # a lost prize rock or target returns after this
const KIND_NAMES := {"deliver": "Ore order", "rare": "Rare ore", "clear": "Clearance", "build": "Expansion",
	"extract": "Extraction", "jumpers": "Bounty", "salvage": "Salvage", "prospect": "Prospecting", "haul": "Hauling", "bounty": "Bounty", "combat": "Combat",
	"convoy": "Convoy escort", "blockade": "Blockade run", "land": "Landing", "talk": "Meeting",
	"patrol": "Ride along", "plunder": "Crew wanted", "repair": "Satellite repair", "satheft": "Satellite theft", "rivallab": "Rival lab", "prize": "Whole ship", "lift": "Dock theft", "aboard": "Going aboard",
	"supply": "Mothership supply", "scout": "Find their mothership", "warbase": "War base sabotage", "muster": "Open the jump lanes",
	"deep": "Giant hunt, small ships",
	"bells": "Glass bells", "choir": "Singing escort", "hush": "A ship gone silent", "tune": "Lane chimes",
	"sow": "Sowing run", "rounds": "Healer's rounds", "herd": "Runaway seed pods", "blight": "Blight on the garden", "freight": "Freight charter",
	"cradle": "The heart", "pitch": "The tuning", "verse": "The first song", "iron": "Old iron", "feed": "Feeding it", "proof": "Sea trial",
	"shadow": "Shadowing", "attune": "Out of tune", "vigil": "The last line",
	"fguests": "Festival guests", "ffetch": "Festival cargo", "flights": "Festival lights", "farrive": "Festival arrivals"}
const FILTERS := [["all", "All"], ["combat", "Combat ladder"], ["escort", "Convoys & blockades"], ["ore", "Ore orders"], ["extract", "Extraction"], ["jumpers", "Bounties"], ["field", "Salvage & prospecting"]]
## Minutes a player spends on each field mission before travel (payscale.gd
## turns tier x minutes into pay; travel_mult adds the trip).
const MINUTES := {"extract": 7.0, "jumpers": 5.0, "salvage": 4.0, "prospect": 4.0, "convoy": 5.0, "blockade": 6.0, "land": 9.0, "talk": 3.0,
	"patrol": 6.0, "plunder": 6.5, "repair": 5.5, "satheft": 6.0, "rivallab": 6.5, "prize": 7.0, "lift": 7.0, "aboard": 8.0, "supply": 6.0, "scout": 9.0, "warbase": 11.0, "muster": 12.0, "deep": 14.0,
	"bells": 4.5, "choir": 6.0, "hush": 6.5, "tune": 6.0,
	"sow": 4.5, "rounds": 6.0, "herd": 6.0, "blight": 5.0, "freight": 6.0,
	"cradle": 6.0, "pitch": 6.0, "verse": 6.5, "iron": 6.5, "feed": 6.5, "proof": 6.0,
	"attune": 5.0, "vigil": 6.0, "shadow": 5.0,
	"fguests": 5.0, "ffetch": 5.0, "flights": 4.0, "farrive": 6.0}   # convoy 7 before v0.86 (faster convoys)
## v0.47 convoys and blockades
const CONVOY_START := Vector2(0, 220)   # the freighters form up off the station
const CONVOY_WAIT := 1400.0    # the convoy only moves with you this close (800 before v0.86)
## v0.86: the mission bot's escorts took over 10 minutes (paid as 7) and
## stopped dead whenever you turned to chase a raider, so the convoy moves
## at twice the speed under fire, makes way faster when the coast is clear
## and keeps going while you fight within 1.4 km.
const LONE_TOUGH := 2.2        # a ship on its own takes more than one of a string of freighters
const CONVOY_SPEED := 0.7      # times a frigate's speed (0.35 before v0.86)
const CONVOY_FAR := 1.6        # v0.68: clear of raiders and far from the site, the convoy makes way (1.0 before v0.86)
const CONVOY_FAR_D := 2000.0
const CORDON_CLS := [["fighter", "fighter", "corvette"], ["fighter", "corvette", "gunship"], ["corvette", "gunship", "destroyer"],
	["gunship", "destroyer", "destroyer"], ["destroyer", "cruiser", "gunship"]]
const CORDON_R := 520.0        # the cordon rings the outpost this far out
const CORDON_SEE := 430.0      # a cordon ship spots you this close (times your signature)
const DOCK_R := 130.0          # slow down this close to the outpost to dock
const BLOCKADE_RISK := 1.35    # blockade runs pay for the risk
## v0.47 mining under fire
const HARASS_AT := [5.0, 30.0, 55.0, 80.0, 105.0]   # seconds of cutting before each wave
const HARASS_JAM := 420.0      # a pirate this close jams your mining laser
const JAM_MULT := 0.55         # mining damage while jammed
const DRONE_KO := 20.0         # seconds a pirate knocks a drone out for
## Progression rank (payscale.gd) each board tier needs on top of reputation.
const TIER_RANK := Tiers.SHIP_RANK
const RAIDER_NAMES := ["Kesh-Talon", "Vor Nightcoil", "Ixa the Hollow", "Grex-Nine", "Sable Maw", "Thrask", "Ul-Venna", "Coil Seventeen", "Morrow Fang", "Zhet Ashwing"]

var drone_marks := {}           # harasser id -> the drone it's after (runtime)

func _init(game):
	g = game

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)

## Mission record key (mission_log.gd) for a board mission.
func log_key(o: Dictionary) -> String:
	return "space:" + str(o.get("kind", ""))

func record(o: Dictionary, what: String):
	if g.get("mlog") != null:
		g.mlog.note(log_key(o), what)
	if o.has("cw"):
		g.crewwork.on_job(o, what)

# ---------------------------------------------------------------- tiers

## Reputation each tier needs from the poster: Easy and Standard anyone,
## Hard Friendly, Veteran Trusted, Elite Honoured.
const REP_RANK := [0, 0, 3, 4, 5]
const REP_NAME := ["", "", "Friendly", "Trusted", "Honoured"]
const REP_STANDING := [-100.0, -100.0, 15.0, 50.0, 80.0]   # AI faction standing

## Highest job tier (0-4) the poster will hand you.
func tier_unlocked(fac: String) -> int:
	var rp = g.get("reputation")
	var t := TOP
	while t > 1:
		var ok := false
		if rp != null and rp.known(fac):
			ok = rp.rank(fac) >= int(REP_RANK[t])
		elif g.factions.is_ai(fac):
			ok = g.factions.standing(fac) >= float(REP_STANDING[t])
		if ok:
			break
		t -= 1
	return t

## What the poster needs before it offers a tier, for locked offers.
func tier_need(fac: String, tier: int) -> String:
	tier = clampi(tier, 0, TOP)
	if tier <= 1:
		return ""
	var rp = g.get("reputation")
	if rp != null and rp.known(fac):
		var why := " (crime stat)" if rp.capped(fac) else ""
		return "Needs %s rank%s" % [REP_NAME[tier], why]
	if g.factions.is_ai(fac):
		return "Needs %s standing" % REP_NAME[tier]
	return "Needs %s rank" % REP_NAME[tier]

## Highest board tier open to you: reputation and the ships you own.
func tier_open(fac: String) -> int:
	var t := tier_unlocked(fac)
	while t > 0 and g.pay.rank() < int(TIER_RANK[t]):
		t -= 1
	return t

## Why an offer is shut ("" when you can take it).
func lock_text(o: Dictionary) -> String:
	if g.first_ship.job_lock(o) != "":
		return g.first_ship.job_lock(o)
	if str(o.get("kind", "")) == "combat":
		return g.ladder.lock_text(int(o.get("rung", 0)))
	if o.has("story"):
		# story chains gate themselves by standing; a step only asks for its ship
		if g.get("story") != null and g.story.offer_lock(o) != "":
			return g.story.offer_lock(o)
		return Tiers.ship_lock(maxi(clampi(int(o.get("tier", 0)), 0, TOP), int(o.get("min_ship", 0))), g.pay.rank())
	if g.wjobs.lock(o) != "":
		return g.wjobs.lock(o)
	var tier := clampi(int(o.get("tier", 0)), 0, TOP)
	if tier > tier_unlocked(str(o.faction)):
		return tier_need(str(o.faction), tier)
	return Tiers.ship_lock(maxi(tier, int(o.get("min_ship", 0))), g.pay.rank())

func locked(o: Dictionary) -> bool:
	return lock_text(o) != ""

## A new offer's tier: mostly your level (the ships you own), sometimes
## easier, now and then one step up to aim for (tiers.gd).
func roll_tier() -> int:
	return Tiers.roll(g.pay.rank())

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
		"convoy", "blockade", "choir", "verse", "farrive":
			return "escort"
		"patrol", "plunder", "rivallab", "prize", "lift", "supply", "scout", "warbase", "muster", "deep":
			return "combat"
	return "field"

# ---------------------------------------------------------------- generation

## Planets a mission can send you to: every open planet at most galaxy.LOCAL
## jumps away, other than where you are. far=true prefers other star systems (bandit hunts).
## Falls back to your own planet only when nothing else is open yet.
func site_worlds(far := false) -> Array:
	var cur := int(g.S.current)
	var si: int = g.db.system_of(cur)
	var near: Array = []
	var away: Array = []
	var local: Dictionary = g.galaxy.local()
	for i in range(mini(g.S.worlds.size(), g.db.planets.size())):
		if i == cur or not local.has(g.db.system_of(i)) or not g.galaxy.reach_open(i):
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

## v0.60: a planet for a mission of this tier. Missions are posted where
## their difficulty lives (universe.mission_band): Easy work in safe space,
## Elite work out on the far Outer Rim. Only places close by count
## (galaxy.LOCAL), so hard work is posted once you are out near it. Charted
## planets first, then the station planet of an uncharted system, then the
## place whose band comes closest (the tier is fitted to it by fit_tier).
func site_for_tier(tier: int, far := false) -> int:
	var worlds := site_worlds(far)
	var fits: Array = worlds.filter(func(w): return band_has(int(w), tier))
	if fits.is_empty():
		fits = uncharted_sites(tier)
	if fits.is_empty():
		var best := 99
		for w in worlds:
			var b: Vector2i = g.universe.mission_band_of_planet(int(w))
			var d := maxi(b.x - tier, tier - b.y)
			if d < best:
				best = d
				fits = [int(w)]
			elif d == best:
				fits.append(int(w))
	var wi := int(fits[randi() % fits.size()])
	if g.S.worlds[wi].get("stub", false):
		g.rocks.ensure(wi)
	return wi

func band_has(wi: int, tier: int) -> bool:
	if g.get("universe") == null:
		return true
	var b: Vector2i = g.universe.mission_band_of_planet(wi)
	return tier >= b.x and tier <= b.y

## A tier fitted to the band of the planet's system.
func fit_tier(tier: int, wi: int) -> int:
	if g.get("universe") == null:
		return tier
	return g.universe.fit_tier(tier, g.db.system_of(wi))

## Station planets of nearby systems you have not charted yet but can jump to,
## whose band holds this tier: harder work pulls you out into new space.
func uncharted_sites(tier: int) -> Array:
	var out: Array = []
	if g.get("galaxy") == null or g.get("universe") == null:
		return out
	for si in g.galaxy.local():
		if g.progress.system_open(si) or g.galaxy.jump_lock(si) != "":
			continue
		var wi: int = g.universe.station_planet(si)
		if wi >= 0 and wi < g.S.worlds.size() and band_has(wi, tier):
			out.append(wi)
	return out

## Take the offers whose planet (wi) is not close to the station planet `from`
## off a station's board: old saves kept far ones.
func keep_local(list: Array, from: int):
	if list.is_empty():
		return
	var local: Dictionary = g.galaxy.local(g.db.system_of(from))
	for o in list.duplicate():
		if not local.has(g.db.system_of(int(o.wi))):
			list.erase(o)

## Jumps between two planets' systems (0 inside one system).
func jumps(a: int, b: int) -> int:
	var sa: int = g.db.system_of(a)
	var sb: int = g.db.system_of(b)
	if sa == sb:
		return 0
	if g.get("galaxy") != null and g.galaxy.has_method("route"):
		var r = g.galaxy.route(sa, sb, false)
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

## A planet's name for mission text: "the outer rim of Terra" reads better
## than "the outer rim of here".
func place_name(wi: int) -> String:
	return str(g.db.planets[wi].name) if wi == int(g.S.current) else place(wi)

## Open space just beyond a world's ring: the outer rim, where bandits camp.
func rim_pos(wi: int) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	var ang: float = g.rocks.base_angle() + randf_range(0.6, TAU - 0.6)
	var r := randf_range(float(rg.out) + 300.0, float(rg.out) + g.ship.BORDER_MARGIN - 350.0)
	return g.mothers.clear_spot(wi, (rg.c + Vector2.from_angle(ang) * r).round())

## A place d away from a job's site, at angle a or as near to it as keeps
## inside the border your ship can't cross (ship.gd).
func near_site(wi: int, site: Vector2, a: float, d: float) -> Vector2:
	var rg: Dictionary = g.rocks.ring(wi)
	var p := site
	for i in range(25):
		p = g.mothers.clear_spot(wi, site + Vector2.from_angle(a + 0.26 * ceilf(i / 2.0) * (1.0 if i % 2 == 0 else -1.0)) * d)
		if p.distance_to(rg.c) < float(rg.out) + g.ship.BORDER_MARGIN - 300.0:
			break
	return p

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
		# early on nothing rare is known yet: a prize rock is still worth the
		# name (it was Stone or Iron before), so it is the planet's best
		# uncommon ore, or an uncommon one from anywhere (cutting it charts it)
		for t in g.db.planets[wi].resources:
			if g.db.rarity(int(t)) >= 1 and not g.db.is_money(int(t)):
				pool.append(int(t))
		if pool.is_empty():
			for t in range(mini(32, g.db.res_count)):
				if g.db.rarity(t) == 1 and not g.db.is_money(t):
					pool.append(t)
	if pool.is_empty():
		for t in g.db.planets[wi].resources:
			pool.append(int(t))
		pool.sort_custom(func(a, b): return g.db.rarity(a) > g.db.rarity(b))
		pool = pool.slice(0, 2)
	return int(pool[randi() % pool.size()])

## Fills a field mission into the offer `o` (economy.make_contract). Returns
## false when it can't be posted right now.
func make(o: Dictionary, reward: Dictionary, top: int) -> bool:
	if g.freight.mine(o):
		return g.freight.make(o, reward)
	if g.fjobs.mine(o):
		return g.fjobs.make(o, reward)
	var tier := clampi(int(o.tier), 0, TOP)
	var far := str(o.kind) == "jumpers" or tier >= 3
	# v0.60: the mission goes where its difficulty lives (universe.mission_band)
	var wi := site_for_tier(tier, far)
	if not g.sjobs.fits(str(o.kind), wi):
		var fit: Array = (site_worlds() + [int(g.S.current)]).filter(func(w): return g.sjobs.fits(str(o.kind), int(w)))
		if fit.is_empty() and not o.has("step_of"):
			return false
		wi = int(fit[randi() % fit.size()]) if not fit.is_empty() else wi
	tier = fit_tier(tier, wi) if not o.has("cw") else tier     # a crew's ladder sets its own
	o.tier = tier
	var tm: float = TIER_MULT[tier]
	var cur := int(g.S.current)
	var rk: float = g.db.rank(wi)
	var at: String = (" at " + place(wi)) if wi != cur else ""
	o.planet = wi
	match str(o.kind):
		"patrol", "plunder", "repair", "satheft", "rivallab", "prize", "lift":
			g.sjobs.make(o, reward)
		"bells", "choir", "hush", "tune":
			g.ojobs.make(o, reward)
		"sow", "rounds", "herd", "blight":
			g.tjobs.make(o, reward)
		"cradle", "pitch", "verse", "iron", "feed", "proof":
			g.jjobs.make(o, reward)
		"attune", "vigil":
			g.kjobs.make(o, reward)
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
			o.text = "Extract %d %s from a prize rock%s" % [int(o.n), g.db.res(t).name, at] + (" (claim-jumpers guard it)" if tier > 0 else "")
			if tier > 0 and randf() < 0.6:
				# one with a danger or a find in it, yours to keep
				o.odd = [["gas", "geode"], ["gas", "storm", "geode"], ["storm", "molten", "wreck"], ["molten", "wreck", "heart"]][mini(tier, 4) - 1].pick_random()
				o.text = o.text.replace("a prize rock", "a %s" % str(Odd.KINDS[o.odd].name).to_lower())
		"jumpers":
			var cls: String = JUMPER_CLASS[tier]
			o.cls = cls
			o.escorts = JUMPER_ESCORTS[tier]
			o.site = rim_pos(wi)
			o.target = RAIDER_NAMES[randi() % RAIDER_NAMES.size()]
			o.ship_id = -1
			o.wait = 0.0
			reward.credits = g.pay.job_pay(tier, MINUTES.jumpers * travel_mult(wi))
			var gang := (" + %d escort%s" % [int(o.escorts), "" if int(o.escorts) == 1 else "s"]) if int(o.escorts) > 0 else ""
			o.text = "Bounty: %s's claim-jumpers have set up on the outer rim of %s (%s%s)" % [o.target, place_name(wi), g.combat.cls(cls).name, gang]
		"salvage":
			o.site = ring_pos(wi, TAU) if randf() < 0.6 else rim_pos(wi)
			o.t = 0.0
			o.time = SALVAGE_TIME[tier]
			randi()
			o.hull = g.casting.hull_name(g.casting.ship("wreck", ["S", "M"] if tier < 2 else ["M", "L"], int(o.id)))
			reward.credits = g.pay.job_pay(tier, MINUTES.salvage * travel_mult(wi))
			var comp := [32, 34, 33, 36, 37, 38]
			var part := int(comp[mini(comp.size() - 1, top / 3 + tier)])
			reward.items = merge_items(reward.items, {str(part): 2 + tier * 2 + top / 2})
			o.text = "Salvage a wrecked %s%s" % [o.hull, at]
			if o.has("sweep"):
				o.sweep = g.junk.JOB_PIECES[tier]
				o.site = rim_pos(wi)
				o.text = "Clear a debris field off the rim of %s: %d pieces to cut up (needs a ship with a hold)" % [place_name(wi), int(o.sweep)]
		"prospect":
			var opts: Array = []
			for w2 in site_worlds():
				for p in g.discoveries.open(int(w2)):
					opts.append([int(w2), p])
			if opts.is_empty():
				return false
			# prefer signals where this tier's work is posted
			var fit_opts: Array = opts.filter(func(x): return band_has(int(x[0]), tier))
			if not fit_opts.is_empty():
				opts = fit_opts
			var pick: Array = opts[randi() % opts.size()]
			wi = int(pick[0])
			tier = fit_tier(tier, wi)
			o.tier = tier
			tm = TIER_MULT[tier]
			o.planet = wi
			o.poi = int(pick[1].id)
			o.site = pick[1].p
			reward.credits = g.pay.job_pay(tier, MINUTES.prospect * travel_mult(wi))
			o.text = "Prospect a %s%s" % [str(g.discoveries.KINDS[pick[1].kind].name).to_lower(), (" at " + place(wi)) if wi != cur else ""]
		"convoy":
			var n: int = CONVOY_SHIPS[tier]
			o.n = n
			o.need = CONVOY_NEED[tier]
			o.site = rim_pos(wi)
			o.waves = CONVOY_WAVES[tier]
			o.wave = 0
			o.got = 0
			o.spawned = false
			randi()                      # (keeps the board's dice where they were)
			o.cargo = g.casting.freight(o, wi)
			reward.credits = g.pay.job_pay(tier, MINUTES.convoy * travel_mult(wi))
			o.text = "Escort a %d-ship convoy of %s out to the rim of %s (%d must get through)" % [n, o.cargo, place_name(wi), int(o.need)]
		"blockade":
			o.site = rim_pos(wi)
			o.foe = "vharr" if randf() < 0.5 else "pirates"
			o.cordon = CORDON_SIZE[tier]
			o.spawned = false
			o.spotted = false
			reward.credits = g.pay.tidy(g.pay.job_pay(tier, MINUTES.blockade * travel_mult(wi)) * BLOCKADE_RISK)
			o.text = "Run the %s blockade: relief supplies to the besieged outpost on the rim of %s" % ["Vharr" if str(o.foe) == "vharr" else "pirate", place_name(wi)]
		_:
			return false
	reward.items = merge_items(reward.items, craft_reward(tier, top))
	if g.get("brief") != null:
		g.brief.roll(o)        # one optional bonus objective (briefing.gd)
	return true

## Blueprint rewards (crafting system): Elite missions always, Priority sometimes.
func maybe_blueprint(o: Dictionary, reward: Dictionary):
	var gl = g.get("goals")
	if gl == null or not gl.has_method("blueprint_pool"):
		return
	var tier := int(o.get("tier", 0))
	if tier >= 3 or (tier == 2 and randf() < 0.3):
		var pool = gl.blueprint_pool(clampi(tier - 2, 0, 2))
		if typeof(pool) == TYPE_ARRAY and not pool.is_empty():
			reward.blueprint = str(pool[randi() % pool.size()])

# ---------------------------------------------------------------- state

func is_field(o: Dictionary) -> bool:
	return str(o.get("kind", "")) in FIELD_KINDS

func progress_of(o: Dictionary) -> float:
	match str(o.kind):
		"freight":
			return g.freight.progress(o)
		"patrol", "plunder", "repair", "satheft", "rivallab", "prize", "lift":
			return g.sjobs.progress(o)
		"bells", "choir", "hush", "tune":
			return g.ojobs.progress(o)
		"sow", "rounds", "herd", "blight":
			return g.tjobs.progress(o)
		"cradle", "pitch", "verse", "iron", "feed", "proof":
			return g.jjobs.progress(o)
		"attune", "vigil":
			return g.kjobs.progress(o)
		"shadow":
			return g.mjobs.progress(o)
		"fguests", "ffetch", "flights", "farrive":
			return g.fjobs.progress(o)
		"supply", "scout", "warbase", "muster":
			return g.wjobs.progress(o)
		"extract":
			return clampf(float(o.get("got", 0)) / maxf(1.0, float(o.n)), 0.0, 1.0)
		"salvage":
			if o.has("sweep"):
				return 1.0 - float(g.junk.job_left(o).size()) / float(o.sweep)
			return clampf(float(o.get("t", 0.0)) / maxf(1.0, float(o.get("time", 1.0))), 0.0, 1.0)
		"jumpers", "bounty":
			return 0.5 if not target_ship(o).is_empty() else 0.0
		"combat":
			var n := 1 + (o.get("escorts", []) as Array).size()
			if int(o.get("ship_id", -1)) < 0:
				return 0.0
			return clampf(1.0 - float(group(o).size()) / float(n), 0.0, 1.0)
		"convoy":
			if not o.get("spawned", false):
				return 0.0
			return clampf((float(o.got) + convoy_progress(o) * convoy(o).size()) / float(o.n), 0.0, 1.0)
		"blockade":
			if not o.get("spawned", false):
				return 0.0
			return clampf(1.0 - g.S.player.distance_to(o.site) / maxf(1.0, (o.site as Vector2).length()), 0.0, 0.95)
	return 0.0

## Loose chunks of one ore kind drifting on a world (not yet scooped up).
func loose_ore(w: Dictionary, t: int) -> int:
	var n := 0
	for c in w.get("ore", []):
		if int(c.get("type", -1)) == t:
			n += int(c.n)
	return n

## The nearest drifting chunk of one ore at a planet ({} when none).
func loose_chunk(wi: int, t: int) -> Dictionary:
	if not world_ok(wi):
		return {}
	var best := {}
	var bd := INF
	var from: Vector2 = g.S.player if wi == int(g.S.current) else Vector2.ZERO
	for c in g.S.worlds[wi].get("ore", []):
		if int(c.get("type", -1)) == t:
			var d: float = from.distance_to(c.p)
			if d < bd:
				bd = d
				best = c
	return best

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

## The station exchange(s) at a planet ([] when it has none).
func exchange_at(wi: int) -> Array:
	var ex = g.get("exchange")
	return ex.spots(wi) if ex != null else []

## v0.86: a station exchange takes extraction ore too (it used to count only
## at your own hub, so a job on another planet meant a round trip home).
## Fly within HANDIN_R of the exchange (or dock there) with the ore aboard.
const HANDIN_R := 600.0
func step_handin(o: Dictionary, wi: int, pos: Vector2):
	var t := int(o.res)
	var have := int(g.S.cargo[t]) if t >= 0 and t < g.S.cargo.size() else 0
	if have <= 0 or int(o.get("rock_id", -1)) < 0:
		return
	var near := false
	var ex = g.get("exchange")
	for c in exchange_at(wi):
		if pos.distance_to(c) < float(ex.BODY_R) + HANDIN_R:
			near = true
	if not near:
		return
	var take := mini(have, int(o.n) - int(o.get("got", 0)))
	if take <= 0:
		return
	g.S.cargo[t] = have - take
	o.got = int(o.get("got", 0)) + take
	if int(o.got) >= int(o.n):
		g.economy.complete(o)
	elif not g.smoke:
		g.notify("Handed in %d %s at the exchange: %d/%d" % [take, g.db.res(t).name, int(o.got), int(o.n)], Color("#ffd27a"))

## Where ore from a mission planet is handed in: the planet itself when you
## have a hub or a depot there, else your base.
func home_world(wi: int) -> int:
	if g.get("base") == null or g.base.has_hub(wi):
		return wi
	for b in g.S.worlds[wi].structures:
		if g.db.struct_by_key.get(b.key, {}).has("dropoff"):
			return wi
	var bw: int = g.base.base_wi()
	return bw if world_ok(bw) else wi

## True when a mission's raiders are all disabled (at least one left).
func out_of_fight(ships: Array) -> bool:
	if ships.is_empty():
		return false
	for x in ships:
		if not x.get("disabled", false):
			return false
	return true

## Where the mission wants you next: {planet, p, label}, or {} if nowhere.
func target(o: Dictionary) -> Dictionary:
	var wi := int(o.get("planet", -1))
	match str(o.kind):
		"freight":
			return g.freight.target(o)
		"patrol", "plunder", "repair", "satheft", "rivallab", "prize", "lift":
			return g.sjobs.target(o)
		"bells", "choir", "hush", "tune":
			return g.ojobs.target(o)
		"sow", "rounds", "herd", "blight":
			return g.tjobs.target(o)
		"cradle", "pitch", "verse", "iron", "feed", "proof":
			return g.jjobs.target(o)
		"attune", "vigil":
			return g.kjobs.target(o)
		"shadow":
			return g.mjobs.target(o)
		"fguests", "ffetch", "flights", "farrive":
			return g.fjobs.target(o)
		"supply", "scout", "warbase", "muster":
			return g.wjobs.target(o)
		"deep":
			return g.dhunts.target(o)
		"aboard":
			return {"planet": wi, "p": g.ground.site_pos({"wi": wi, "id": "s%d" % int(o.id), "seed": int(o.id) * 97}), "label": "GO ABOARD: " + str(o.place).to_upper()}
		"extract":
			var r := prize_rock(o)
			var nm := str(g.db.res(int(o.res)).name).to_upper()
			var enough := int(o.get("rock_id", -1)) >= 0 and int(g.S.cargo[int(o.res)]) > 0 \
					and int(g.S.cargo[int(o.res)]) >= int(o.n) - int(o.get("got", 0))
			if not r.is_empty() and not enough:
				return {"planet": wi, "p": r.p, "label": "PRIZE ROCK: " + nm}
			if int(o.get("rock_id", -1)) >= 0 and int(g.S.cargo[int(o.res)]) <= 0:
				# handed in what you had and still short: pick up what the rock
				# left drifting, else a new prize rock is charted at the site
				var chunk := loose_chunk(wi, int(o.res))
				if not chunk.is_empty():
					return {"planet": wi, "p": chunk.p, "label": "LOOSE " + nm}
				return {"planet": wi, "p": o.site, "label": "PRIZE ROCK: " + nm}
			if int(o.get("rock_id", -1)) >= 0 and int(g.S.cargo[int(o.res)]) < int(o.n) - int(o.get("got", 0)) \
					and int(g.ship.st.cap) - g.total(g.S.cargo) > 0:
				# still short and there's room: sweep up what's drifting first,
				# so one trip home carries it all
				var more := loose_chunk(wi, int(o.res))
				if not more.is_empty():
					return {"planet": wi, "p": more.p, "label": "LOOSE " + nm}
			if int(o.get("rock_id", -1)) >= 0 and not exchange_at(wi).is_empty() and (not g.base.has_hub(wi) or o.has("starter")):
				# v0.86: the station exchange on the mission planet takes it
				return {"planet": wi, "p": exchange_at(wi)[0], "label": "HAND IN THE %s AT THE EXCHANGE" % nm}
			if int(o.get("rock_id", -1)) >= 0:
				# ore is taken in at a hub you own (your base or a station you
				# run) or a station exchange: with neither on this planet, home
				# is your base, not the empty middle of this planet's space
				var hw := home_world(wi)
				return {"planet": hw, "p": g.fleet.dropoff(g.S.worlds[hw], g.S.player if hw == int(g.S.current) else Vector2.ZERO).p, "label": "BRING THE %s HOME" % nm}
			return {"planet": wi, "p": o.site, "label": "PRIZE ROCK: " + nm}
		"salvage":
			if o.has("sweep"):
				return {"planet": wi, "p": g.junk.job_next(o), "label": "%s: %d LEFT" % [str(o.get("label", "DEBRIS")), g.junk.job_left(o).size()]}
			return {"planet": wi, "p": o.site, "label": str(o.get("label", "SALVAGE"))}
		"prospect":
			return {"planet": wi, "p": o.site, "label": "PROSPECT"}
		"jumpers", "bounty":
			var s := target_ship(o)
			if not s.is_empty():
				return {"planet": wi, "p": s.p, "label": "WANTED: " + str(o.target).to_upper()}
			return {"planet": wi, "p": o.site, "label": "BANDIT CAMP: " + str(o.get("target", "")).to_upper()}
		"combat":
			var left := group(o).filter(func(x): return not x.get("disabled", false))
			if not left.is_empty():
				var best: Dictionary = left[0]
				for x in left:
					if g.S.player.distance_to(x.p) < g.S.player.distance_to(best.p):
						best = x
				return {"planet": wi, "p": best.p, "label": "RAIDERS: %d LEFT" % left.size()}
			return {"planet": wi, "p": o.site, "label": "RAIDER CAMP: " + str(o.get("target", "")).to_upper()}
		"convoy":
			var ships := convoy(o)
			if ships.is_empty():
				return {"planet": wi, "p": convoy_ends(o)[0], "label": str(o.lone.word) if o.has("lone") else "CONVOY: FORMING UP"}
			if o.has("lone"):
				return {"planet": wi, "p": ships[0].p, "label": str(o.lone.word)}
			return {"planet": wi, "p": convoy_centre(ships), "label": "CONVOY: %d/%d SHIPS" % [ships.size() + int(o.got), int(o.n)]}
		"blockade":
			return {"planet": wi, "p": o.site, "label": "BESIEGED OUTPOST"}
		"land":
			var ls: Dictionary = g.sites.site(str(o.site_key))
			return {"planet": wi, "p": g.landing.site_pos(str(o.site_key), wi), "label": "LAND: " + str(ls.get("name", "")).to_upper()}
		"talk" when o.has("mother"):
			var stop: Array = g.story.stops_aboard(str(o.mother)).filter(func(x): return bool(x.open))
			return {"planet": wi, "p": g.wjobs.mouth(o), "label": "%s: %s" % [str(o.mname).to_upper(), str(stop[0].name if not stop.is_empty() else o.npc_name).to_upper()]}
		"talk":
			var ex: Array = exchange_at(wi)
			return {"planet": wi, "p": ex[0] if not ex.is_empty() else Vector2.ZERO, "label": "MEET " + str(o.npc_name).to_upper()}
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
	if g.get("brief") != null:
		g.brief.on_accept(o)
	if g.get("twists") != null and is_field(o) and not o.get("board", false):
		g.twists.on_accept(o)      # one hidden twist (twists.gd)
	if g.wjobs.mine(o):
		g.wjobs.on_accept(o)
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
	if (o.has("story") or g.wjobs.mine(o)) and g.get("story") != null:
		g.story.on_drop(o)
	dismiss_help(o)
	var wi := int(o.get("planet", -1))
	if not world_ok(wi):
		return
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
		g.wjobs.cleanup(o)
	if g.dhunts.mine(o):
		g.dhunts.put_back(o)
	var s := target_ship(o)
	if not s.is_empty():
		g.S.worlds[wi].warships.erase(s)
	for x in g.S.worlds[wi].get("warships", []).duplicate():
		if int(x.get("guard", -1)) == int(o.id) or int(x.get("cjob", -1)) == int(o.id) or int(x.get("harass", -1)) == int(o.id):
			g.S.worlds[wi].warships.erase(x)
	var r := prize_rock(o)
	if not r.is_empty():
		r.erase("prize")
	if g.get("twists") != null:
		g.twists.cleanup(o)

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
		"convoy":
			if not o.get("spawned", false):
				spawn_convoy(o)
		"blockade":
			if not o.get("spawned", false):
				spawn_cordon(o)

func spawn_prize(o: Dictionary):
	var wi := int(o.planet)
	var w: Dictionary = g.S.worlds[wi]
	var tier := int(o.get("tier", 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o.id) * 7919 + int(o.get("got", 0))
	var left := maxi(4, int(o.n) - int(o.get("got", 0)))
	var r: Dictionary = g.rocks.add_rock(w, o.site, PRIZE_SIZE[tier], int(o.res), -1, roundi(left * 1.35), wi, rng, true)
	r.prize = int(o.id)
	r.odd = str(o.get("odd", ""))
	o.rock_id = int(r.id)
	g.rocks.rebuild(wi)
	for k in range(int(o.get("guards", 0))):
		var cls := "fighter" if k == 0 or tier < 2 else "corvette"
		for j in range(2 if k == 0 else 1):
			var e: Dictionary = g.combat.toughen(g.combat.spawn(wi, "vharr", cls, o.site + Vector2.from_angle(TAU * (k * 2 + j) / 4.0) * 90.0), int(o.get("tier", 0)), false)
			e.home = o.site
			e.guard = int(o.id)
	if wi == int(g.S.current) and not g.smoke:
		g.notify("Prize rock of %s charted%s" % [g.db.res(int(o.res)).name, ": claim-jumpers are circling it" if tier > 0 else ""], Color(TIER_COL[tier]))

func spawn_jumper(o: Dictionary):
	var wi := int(o.planet)
	var site: Vector2 = o.site
	# conflict contracts (conflict_jobs.gd) fight their foe, who is out for you
	var cj: bool = sided(o) and g.get("cjobs") != null
	var fac: String = g.cjobs.ship_fac(o, "vharr") if cj else "vharr"
	var s: Dictionary = g.combat.toughen(g.combat.spawn(wi, fac, str(o.cls), site), int(o.get("tier", 0)), false)
	s.home = site
	s.bounty = int(o.id)
	s.wanted = str(o.target)
	o.ship_id = int(s.id)
	_band(o, s)
	var crew := job_crew(o)
	if crew != "":
		s.crew = crew
	if o.get("board", false):
		s.boardjob = true            # crippled, never blown up (combat.hit)
		s.captain = str(o.target)
		s.goods = {"parts": 6}
		s.outlaw = true
	if o.has("model"):               # a ship of a known make (crew_tales_own.gd)
		s.model = str(o.model)
	if cj:
		s.aggro = true
		s.licensed = true
	for k in range(int(o.get("escorts", 0)) + grudge(o)):
		var e: Dictionary = g.combat.toughen(g.combat.spawn(wi, fac, "fighter", site + Vector2.from_angle(TAU * k / 2.0) * 60.0), int(o.get("tier", 0)), false)
		_band(o, e)
		if crew != "":
			e.crew = crew
		e.home = site
		e.guard = int(o.id)
		if cj:
			e.aggro = true
			e.licensed = true
	if wi == int(g.S.current) and not g.smoke:
		if cj:
			g.notify("%s: the %s are on the outer rim. Hunt them down." % [str(o.get("cname", "Contract")), str(s.get("band", g.conflicts.who(str(o.foe))))], Color("#ff8a5c"))
		else:
			g.notify("%s's claim-jumpers are camped on the outer rim. Hunt them down." % str(o.target), Color("#ff8a5c"))

## Work that names who you are up against: conflicts, stories and runs.
func sided(o: Dictionary) -> bool:
	return o.has("ckey") or o.has("story") or o.has("run") or o.has("mate")

## A renegade's ship says so (story.renegade): it isn't its old faction's.
func _band(o: Dictionary, s: Dictionary) -> Dictionary:
	var nm: String = g.story.renegade(o) if o.has("story") and g.get("story") != null else ""
	if nm != "":
		s.band = nm
	return s

## Whose ships a hunted target and its escorts fly ("" for the foe's own fleet).
func job_crew(o: Dictionary) -> String:
	return str(o.get("crew", {"pirates": "pirate", "hunter": "hunter"}.get(str(o.get("foe", "")), "")))

## One raider of a combat job: a pirate, or a Clan ship when the job is
## against the Clans themselves.
func _raider(o: Dictionary, wi: int, k: String, p: Vector2) -> Dictionary:
	if sided(o) and str(o.get("foe", "")) == "rust":
		return _band(o, g.combat.spawn(wi, "rust", k, p))
	return g.combat.spawn_pirate(wi, k, p)

## A combat-ladder group: its leader and escorts camp on the rim, out for you
## from the start.
func spawn_raiders(o: Dictionary):
	var wi := int(o.planet)
	var site: Vector2 = o.site
	var s: Dictionary = g.combat.toughen(_raider(o, wi, str(o.lead), site), int(o.get("tier", 0)))
	s.home = site
	s.aggro = true
	s.bounty = int(o.id)
	s.wanted = str(o.get("target", ""))
	o.ship_id = int(s.id)
	var esc: Array = o.get("escorts", [])
	for k in range(esc.size()):
		var e: Dictionary = g.combat.toughen(_raider(o, wi, str(esc[k]), site + Vector2.from_angle(TAU * k / maxf(1.0, esc.size())) * 70.0), int(o.get("tier", 0)))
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
	g.freight.on_ship_lost()

func fail(o: Dictionary, why: String):
	if not g.S.contracts.active.has(o):
		return
	record(o, "failed")
	on_abandon(o)
	g.S.contracts.active.erase(o)
	if str(o.kind) == "convoy" and g.get("merchant") != null:
		g.merchant.raid_shortage(g.db.system_of(int(o.planet)))   # the goods never arrived
	var fac := str(o.faction)
	var rp = g.get("reputation")
	if rp != null:
		rp.board_fail(o)
	else:
		g.factions.change(fac, -2.0, "mission failed")
	g.S.contracts.failed = int(g.S.contracts.get("failed", 0)) + 1
	if g.get("brief") != null:
		g.brief.on_fail(o, why)
	g.audio.score.job(false)
	g.notify("Mission failed for %s: %s" % [g.economy.poster_name(o), why], Color("#ff6b4a"))
	if o.has("run"):
		g.runs.on_space(o, false)
	if o.has("mate"):
		g.bonds.on_space(o, false)

## Every frame on the current planet, with the player's position.
func step(wi: int, pos: Vector2, dt: float):
	for o in g.S.contracts.active.duplicate():
		if int(o.get("planet", -1)) == wi and o.has("bonus") and g.get("brief") != null:
			g.brief.watch(o)
		if int(o.get("planet", -1)) == wi and o.has("mtwist") and g.get("twists") != null:
			g.twists.step(o, wi, pos, dt)
			if not g.S.contracts.active.has(o):
				continue      # the twist lost the job (the target jumped out)
		match str(o.kind):
			"freight":
				g.freight.step(o, wi, pos, dt)
			"patrol", "plunder", "repair", "satheft", "rivallab", "prize", "lift":
				g.sjobs.step(o, wi, pos, dt)
			"bells", "choir", "hush", "tune":
				g.ojobs.step(o, wi, pos, dt)
			"sow", "rounds", "herd", "blight":
				g.tjobs.step(o, wi, pos, dt)
			"cradle", "pitch", "verse", "iron", "feed", "proof":
				g.jjobs.step(o, wi, pos, dt)
			"attune", "vigil":
				g.kjobs.step(o, wi, pos, dt)
			"shadow":
				g.mjobs.step(o, wi, pos, dt)
			"fguests", "ffetch", "flights", "farrive":
				g.fjobs.step(o, wi, pos, dt)
			"supply", "scout", "warbase", "muster":
				g.wjobs.step(o, wi, pos, dt)
			"haul":
				# crate hauling was retired: it fought the ore hold
				g.S.contracts.active.erase(o)
				g.notify("A hauling job was cancelled without penalty: missions are now about mining", Color("#9fb3c8"))
			"salvage":
				if o.has("sweep"):
					if int(o.planet) == wi and g.junk.job_left(o).is_empty():
						g.economy.complete(o)
				elif int(o.planet) == wi and pos.distance_to(o.site) < SALVAGE_R and not g.combat.flag_down():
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
				elif int(o.planet) == wi and out_of_fight(group(o)):
					# the last raiders are disabled, drifting: your guns no
					# longer fire on them, so the job is done (strip or board
					# the hulks for extra pay). It used to wait forever for
					# you to find and fly over every one.
					g.economy.complete(o)
					g.notify("Raiders disabled: job done. Fly over the hulks to strip them for components", Color("#ffd27a"))
				elif int(o.planet) == wi and group(o).is_empty() and not o.get("lead_down", false):
					o.wait = float(o.get("wait", 0.0)) + dt
					if float(o.wait) >= RESPAWN:
						o.wait = 0.0
						o.ship_id = -1
			"jumpers", "bounty":
				if int(o.planet) == wi:
					send_help(o)
				if o.get("board", false) and not target_ship(o).is_empty():
					pass          # done when you have been aboard (story.on_boarded)
				elif int(o.planet) == wi and target_ship(o).get("disabled", false):
					g.economy.complete(o)
					g.notify("%s is disabled: bounty paid. Fly over the hulk to strip it" % str(o.get("target", "The target")), Color("#ffd27a"))
				elif int(o.planet) == wi and target_ship(o).is_empty():
					o.wait = float(o.get("wait", RESPAWN)) + dt
					if float(o.wait) >= RESPAWN or int(o.get("ship_id", -1)) < 0:
						o.wait = 0.0
						spawn_jumper(o)
			"convoy":
				if int(o.planet) == wi:
					step_convoy(o, wi, dt)
			"blockade":
				if int(o.planet) == wi:
					step_blockade(o, wi, pos)
		if str(o.kind) == "extract" and g.S.contracts.active.has(o):
			step_handin(o, wi, pos)
		if str(o.kind) == "extract" and int(o.planet) == wi and g.S.contracts.active.has(o):
			step_harass(o, wi, dt)
	if not drone_marks.is_empty() or harassing(wi):
		step_harassers(wi, dt)

# --------------------------------------------------- friends and grudges

## Your standing decides how hard a faction's work is. A poster who counts you
## a friend sends a ship with you on bounties and convoys, two once you are
## trusted; a story decision can win you one from someone else (o.help). A
## faction that dislikes you brings more ships when you come for it.
const HELP_AT := [15.0, 50.0]
const GRUDGE_AT := -15.0
## Groups count on their own scale (orgs.gd): Friendly and Trusted.
const ORG_HELP_AT := [100.0, 300.0]
const ORG_GRUDGE_AT := -100.0
const HELP_CLS := {"concord": "vx_concord_fighter", "rust": "vx_rust_fighter", "vharr": "vx_vharr_fighter",
	"customs": "vx_police_outrider", "oruun": "vx_oruun_skiff", "thessil": "vx_thessil_boat", "lantern": "vx_pirate_gaff", "cinder_hand": "vx_pirate_flenser", "shears": "vx_pirate_grapnel", "marr": "vx_hunter_headsman", "frontier": "vx_ship_kestrel", "line": "vx_ship_swift"}
const HELP_NAMES := {"customs": "The police", "oruun": "The Oruun", "thessil": "The Thessil", "lantern": "The pirates of Gallows Rock", "cinder_hand": "The Cinder Hand", "shears": "The Shears", "marr": "Ysolde Marr", "frontier": "The Gulf Pact", "line": "The Gatehouse crew"}
const HELP_KINDS := ["jumpers", "convoy", "patrol", "plunder", "repair", "supply", "prize", "choir", "tune", "rounds", "blight"]
const HELP_MAX := 3
## Who rides along on these whatever your standing.
const CREW_OF := {"patrol": ["customs", 2], "plunder": ["lantern", 2]}

func help_name(k: String) -> String:
	return str(HELP_NAMES[k]) if HELP_NAMES.has(k) else str(g.factions.def(k).get("short", k))

## [[who, ships]] that fly with you on job o: HELP_MAX ships at most.
func helpers(o: Dictionary) -> Array:
	var out: Array = []
	var kind := str(o.get("kind", ""))
	if not kind in HELP_KINDS:
		return out
	var f := str(o.get("faction", ""))
	var org := str(o.get("org", f if not g.factions.is_ai(f) else ""))
	if CREW_OF.has(kind):
		# a crew that posts its own raid flies it with its own ships
		out.append([f, int(CREW_OF[kind][1])] if f == "cinder_hand" else (CREW_OF[kind] as Array).duplicate())
	_send(out, str(o.get("help", "")), 2 if o.has("train") else 1)
	if g.get("story") != null:
		_send(out, g.story.ally_for(o), 1)
	_send(out, g.runs.ally_for(o), 1)
	for a in g.war.helpers(o):
		_send(out, str(a), 1)
	if int(o.get("tier", 0)) > 0:
		if g.factions.is_ai(f):
			_send(out, f, HELP_AT.filter(func(at): return g.factions.standing(f) >= float(at)).size())
		if HELP_CLS.has(org) and g.get("orgs") != null:
			_send(out, org, ORG_HELP_AT.filter(func(at): return g.orgs.value(org) >= float(at)).size())
	return out

## Add n ships from `who`, once per helper and never past HELP_MAX in all.
func _send(out: Array, who: String, n: int):
	var left := HELP_MAX
	for h in out:
		left -= int(h[1])
		if str(h[0]) == who:
			return
	n = mini(n, left)
	if who != "" and n > 0:
		out.append([who, n])

## Extra ships a faction that dislikes you sends against you. The police answer
## for the Concord and the Lantern Syndicate for the pirates.
func grudge(o: Dictionary) -> int:
	var f := str(o.get("foe", ""))
	if f == "vharr" and g.story.flag("song_lure"):
		return -1             # their fleet burned at Crossroads (tools/content_act3.py)
	if f != "vharr" and g.factions.is_ai(f) and g.factions.standing(f) <= GRUDGE_AT:
		return 1
	return 1 if grudge_org(f) != "" else 0

func grudge_org(foe: String) -> String:
	var org: String = {"concord": "customs", "pirates": "lantern"}.get(foe, "")
	return org if org != "" and g.get("orgs") != null and g.orgs.value(org) <= ORG_GRUDGE_AT else ""

## "Concord sends 1 ship with you" for the job's card ("" when nobody does).
func odds_text(o: Dictionary) -> String:
	var bits: Array = []
	for h in helpers(o):
		var n := int(h[1])
		bits.append("Ysolde Marr flies with you" if str(h[0]) == "marr" else "%s send%s %d ship%s with you" % [help_name(str(h[0])), "" if HELP_NAMES.has(str(h[0])) else "s", n, "" if n == 1 else "s"])
	if str(o.get("kind", "")) in ["jumpers", "convoy", "patrol", "plunder", "repair", "satheft", "prize", "lift", "supply", "scout", "muster", "choir", "hush", "tune", "sow", "rounds", "herd", "blight", "cradle", "pitch", "verse", "iron", "feed", "proof", "vigil", "farrive"] and grudge(o) > 0:
		var who := grudge_org(str(o.foe))
		bits.append("%s hold%s a grudge: expect more ships" % [help_name(who if who != "" else str(o.foe)), "" if who != "" else "s"])
	return " · ".join(bits)

func help_ships(o: Dictionary) -> Array:
	var wi := int(o.get("planet", -1))
	return (g.S.worlds[wi].get("warships", []) as Array).filter(func(x): return int(x.get("ally_job", -1)) == int(o.id)) if world_ok(wi) else []

## They come up beside you once, when you reach the job's planet; merc.gd
## step_wing() flies them.
func send_help(o: Dictionary):
	if o.get("helped", false):
		return
	o.helped = true
	var wi := int(o.planet)
	var k := 0
	for h in helpers(o):
		for i in range(int(h[1])):
			var s: Dictionary = g.combat.toughen(g.combat.spawn(wi, "you", "interceptor", (g.S.player as Vector2) + Vector2(-70 - 30 * k, 60 * (1 if k % 2 == 0 else -1))), int(o.get("tier", 0)), false)
			s.ally_job = int(o.id)
			s.scripted = true
			s.from = "ally"          # no shipyard replacement (combat.destroy)
			s.model = HELP_CLS[str(h[0])]
			g.auctions.wear(s, str(h[0]))
			k += 1
		if not g.smoke:
			g.notify("Ysolde Marr drops in beside you" if str(h[0]) == "marr" else "%s sent %s to fly with you" % [help_name(str(h[0])), "a ship" if int(h[1]) == 1 else "%d ships" % int(h[1])], Color("#8fe07a"))

func dismiss_help(o: Dictionary):
	for s in help_ships(o):
		g.S.worlds[int(o.planet)].warships.erase(s)

# ------------------------------------------------------- convoys (v0.47)

## Freighters of a convoy mission still under way.
func convoy(o: Dictionary) -> Array:
	var out: Array = []
	var wi := int(o.get("planet", -1))
	if not world_ok(wi):
		return out
	for x in g.S.worlds[wi].get("warships", []):
		if int(x.get("cjob", -1)) == int(o.id):
			out.append(x)
	return out

## Where a convoy sets off and where it is going: out from the station, but a ship
## somebody is bringing home, or a whole train of the freight line (o.train: the
## models in it, galaxy/old_line.gd), flies the other way.
func convoy_ends(o: Dictionary) -> Array:
	return [o.site, CONVOY_START] if o.has("lone") or o.has("train") else [CONVOY_START, o.site]

func convoy_centre(ships: Array) -> Vector2:
	var c := Vector2.ZERO
	for x in ships:
		c += x.p
	return c / maxf(1.0, ships.size())

## How far along the route the convoy's lead ship is (0-1).
func convoy_progress(o: Dictionary) -> float:
	var ships := convoy(o)
	var total: float = CONVOY_START.distance_to(o.site)
	var to: Vector2 = convoy_ends(o)[1]
	var best := 0.0
	for x in ships:
		best = maxf(best, 1.0 - x.p.distance_to(to) / maxf(1.0, total))
	return clampf(best, 0.0, 1.0)

func spawn_convoy(o: Dictionary):
	var wi := int(o.planet)
	var n := int(o.n)
	var ends := convoy_ends(o)
	var back: Vector2 = ((ends[0] as Vector2) - ends[1]).normalized()
	for k in range(n):
		var at := Vector2(k * 50.0 - (n - 1) * 25.0, 20.0 * (k % 2))
		if o.has("train"):           # two by two, nose to tail
			at = back * floorf(k * 0.5) * 150.0 + back.orthogonal() * (55.0 if k % 2 else -55.0)
		var x: Dictionary = g.combat.spawn(wi, "concord", "frigate", (ends[0] as Vector2) + at)
		x.scripted = true
		x.convoy = true
		x.cjob = int(o.id)
		x.dest = convoy_ends(o)[1]
		if o.has("lone"):            # one ship with a name of its own (crew_tales_own.gd)
			x.merge({"model": str(o.lone.model), "name": str(o.lone.name), "tough": LONE_TOUGH}, true)
			x.hp = g.combat.hp_cap(x)
		elif o.has("train"):
			g.casting.dress(x, str(o.train[k]))
		elif str(o.get("faction", "")) == "vharr":
			x.model = "vx_vharr_hauler"
		else:
			g.casting.dress(x, g.casting.ship("freight", ["M", "L"], [int(o.id), k]))
	o.spawned = true
	if wi == int(g.S.current) and not g.smoke:
		g.notify("The line is in, all of it. Stay close and it comes home" if o.has("train") else "Convoy formed up off the station: stay close and it moves" if not o.has("lone") else "%s is under way. Stay close and she keeps moving" % str(o.lone.name), Color("#8fe07a"))

func spawn_convoy_wave(o: Dictionary, ships: Array):
	var wi := int(o.planet)
	o.wave = int(o.wave) + 1
	var c := convoy_centre(ships)
	var ahead: Vector2 = ((convoy_ends(o)[1] as Vector2) - c).normalized()
	var tier := int(o.get("tier", 0))
	# pirates, unless a conflict or story says whose raiders they are
	var fac := "rust"
	if sided(o) and g.get("cjobs") != null and g.cjobs.ship_fac(o, "rust") in ["rust", "vharr"]:
		fac = g.cjobs.ship_fac(o, "rust")
	for k in range(2 + tier + grudge(o)):
		var cls: String = ["fighter", "gunship", "corvette", "fighter"][k % 4]
		var p: Vector2 = c + ahead.rotated(randf_range(-1.2, 1.2)) * randf_range(550.0, 750.0)
		var r: Dictionary = g.combat.toughen(_raider(o, wi, cls, p) if fac == "rust" else g.combat.spawn(wi, fac, cls, p), int(o.get("tier", 0)), false)
		r.aggro = true
		r.guard = int(o.id)
		r.home = p
		r.prey = int(ships[randi() % ships.size()].id)
	if wi == int(g.S.current):
		g.combat.alert(("Pirates closing on her (wave" if o.has("lone") else "Raiders closing on the convoy (wave") + " %d of %d)" % [int(o.wave), int(o.waves)], Color("#ff6a5a"))

func step_convoy(o: Dictionary, wi: int, dt: float):
	send_help(o)
	if not o.get("spawned", false):
		spawn_convoy(o)
		return
	var w: Dictionary = g.S.worlds[wi]
	var ships := convoy(o)
	var to: Vector2 = convoy_ends(o)[1]
	if not ships.is_empty():
		var cc := convoy_centre(ships)
		var with_you: bool = g.S.player.distance_to(cc) < CONVOY_WAIT
		var calm := true
		for r in w.warships:
			if str(r.get("fac", "")) == "rust" and not r.get("disabled", false) and (r.p as Vector2).distance_to(cc) < 1500.0:
				calm = false
				break
		var sp := CONVOY_FAR if calm and cc.distance_to(to) > CONVOY_FAR_D else CONVOY_SPEED
		for x in ships:
			if with_you and not x.get("disabled", false):
				g.combat.fly(x, to, dt, sp)
			if x.p.distance_to(to) < 60.0:
				w.warships.erase(x)
				o.got = int(o.got) + 1
		ships = convoy(o)
		if not ships.is_empty() and int(o.wave) < int(o.waves) and convoy_progress(o) >= float(int(o.wave) + 1) / float(int(o.waves) + 1):
			spawn_convoy_wave(o, ships)
	if convoy(o).is_empty():
		if int(o.got) >= int(o.need):
			g.economy.complete(o)
		else:
			fail(o, "only %d of %d freighters got through" % [int(o.got), int(o.n)] if int(o.got) > 0 else "the convoy was destroyed" if not o.has("lone") else "%s is crippled" % str(o.lone.name))

# ------------------------------------------------------ blockades (v0.47)

func cordon(o: Dictionary) -> Array:
	var out: Array = []
	var wi := int(o.get("planet", -1))
	if not world_ok(wi):
		return out
	for x in g.S.worlds[wi].get("warships", []):
		if int(x.get("guard", -1)) == int(o.id):
			out.append(x)
	return out

func spawn_cordon(o: Dictionary):
	var wi := int(o.planet)
	var n := int(o.cordon)
	var tier := clampi(int(o.get("tier", 0)), 0, TOP)
	var face: float = (o.site as Vector2).angle() + PI    # the side facing the station
	for k in range(n):
		var a := face + (float(k) / float(n) - 0.5) * PI * 1.6
		var p: Vector2 = o.site + Vector2.from_angle(a) * CORDON_R
		var x: Dictionary = g.combat.spawn(wi, g.cjobs.ship_fac(o, "rust") if sided(o) and g.get("cjobs") != null else ("rust" if str(o.foe) == "pirates" else str(o.foe)), CORDON_CLS[tier][k % 3], p)   # a run, not a fight: the cordon is not toughened
		_band(o, x)
		if str(o.foe) == g.conflicts.PIRATES:
			x.crew = "pirate"
		x.home = p
		x.guard = int(o.id)
		x.cordon = true
	o.spawned = true
	if wi == int(g.S.current) and not g.smoke:
		g.notify("The blockade is up round the outpost. Slip through or fight through", Color("#ffb347"))

func step_blockade(o: Dictionary, wi: int, pos: Vector2):
	if not o.get("spawned", false):
		spawn_cordon(o)
		return
	var see: float = CORDON_SEE * (g.pilot.signature() if g.get("pilot") != null else 1.0)
	for x in cordon(o):
		if not x.get("aggro", false) and x.p.distance_to(pos) < see:
			x.aggro = true
			if not o.get("spotted", false):
				o.spotted = true
				g.combat.alert("Spotted by the blockade: they're coming for you", Color("#ff6a5a"))
			for y in cordon(o):
				if y.p.distance_to(x.p) < 500.0:
					y.aggro = true
	if pos.distance_to(o.site) < DOCK_R and (g.S.velocity as Vector2).length() < 220.0 and not g.combat.flag_down():
		g.economy.complete(o)

## Losing your ship loses the relief cargo of a blockade run.
func _on_destroyed(info: Dictionary):
	if str(info.get("who", "")) != "player":
		return
	g.wjobs.on_ship_lost()
	for o in g.S.contracts.active.duplicate():
		if str(o.get("kind", "")) == "blockade" and o.get("spawned", false):
			fail(o, "the relief cargo went down with your ship")

# ---------------------------------------------- mining under fire (v0.47)

## Does cutting this prize rock draw pirates? Priority and Elite jobs
## always; Standard ones once you fly something past the starter.
func harass_on(o: Dictionary) -> bool:
	return int(o.get("tier", 0)) >= 1 or g.pay.rank() >= 1

func step_harass(o: Dictionary, wi: int, dt: float):
	if not harass_on(o):
		return
	var r := prize_rock(o)
	if r.is_empty() or not g.ship.firing or int(g.ship.target_id) != int(r.id):
		return
	o.cut = float(o.get("cut", 0.0)) + dt
	var waves := mini(HARASS_AT.size(), 1 + int(o.get("tier", 0)))
	if int(o.get("hwave", 0)) < waves and float(o.cut) >= float(HARASS_AT[int(o.get("hwave", 0))]):
		spawn_harass(o, wi, r)

func spawn_harass(o: Dictionary, wi: int, r: Dictionary):
	o.hwave = int(o.get("hwave", 0)) + 1
	var tier := int(o.get("tier", 0))
	var from: Vector2 = (r.p as Vector2) + Vector2.from_angle(randf() * TAU) * 750.0
	for k in range(1 + tier + (1 if g.pay.rank() >= 3 else 0)):
		var x: Dictionary = g.combat.toughen(g.combat.spawn_pirate(wi, ["fighter", "gunship", "fighter", "corvette"][k % 4], from + Vector2(40.0 * k, 25.0 * (k % 2))), int(o.get("tier", 0)), false)
		x.aggro = true
		x.harass = int(o.id)
		x.home = r.p
		x.hcd = 4.0 + 3.0 * k
	if wi == int(g.S.current):
		g.combat.alert("Pirates homing on your mining laser: they'll jam it and hit your drones", Color("#ff6a5a"))

func harassing(wi: int) -> bool:
	for x in g.S.worlds[wi].get("warships", []):
		if x.has("harass"):
			return true
	return false

## Harassers break off now and then to knock out a mining drone near the
## cut; the rest of the time they fight you like any raider.
func step_harassers(wi: int, dt: float):
	var w: Dictionary = g.S.worlds[wi]
	for x in w.get("warships", []):
		if not x.has("harass") or x.get("disabled", false):
			continue
		var id := int(x.id)
		if drone_marks.has(id):
			var u: Dictionary = drone_marks[id]
			if not w.get("units", []).has(u) or float(u.get("disabled", 0.0)) > 0.0:
				drone_marks.erase(id)
				x.scripted = false
				continue
			if g.combat.fly(x, u.p, dt, 1.1) or x.p.distance_to(u.p) < 50.0:
				u.disabled = DRONE_KO
				drone_marks.erase(id)
				x.scripted = false
				x.hcd = 12.0
				if wi == int(g.S.current):
					g.notify("Pirates knocked out one of your mining drones", Color("#ff8a4a"))
			continue
		x.hcd = float(x.get("hcd", 6.0)) - dt
		if float(x.hcd) > 0.0:
			continue
		x.hcd = 6.0
		var best: Dictionary = {}
		var bd := 900.0
		for u in w.get("units", []):
			if float(u.get("transit", 0.0)) > 0.0 or float(u.get("disabled", 0.0)) > 0.0:
				continue
			var d: float = u.p.distance_to(x.p)
			if d < bd:
				bd = d
				best = u
		if not best.is_empty():
			drone_marks[id] = best
			x.scripted = true
	for id in drone_marks.keys():
		if g.combat.find(w, int(id)).is_empty():
			drone_marks.erase(id)

## Your mining laser's damage multiplier: pirates close by jam it.
func laser_jam() -> float:
	var wi := int(g.S.current)
	if not world_ok(wi):
		return 1.0
	for x in g.S.worlds[wi].get("warships", []):
		if x.has("harass") and not x.get("disabled", false) and x.p.distance_to(g.S.player) < HARASS_JAM:
			return JAM_MULT
	return 1.0

# ---------------------------------------------------------------- drawing

## World view: mission sites on this planet.
func draw(d, wi: int):
	var ci = d.ci
	g.freight.draw_marks(ci, wi)
	var k := 1.0 / maxf(0.3, g.zoom)
	for o in g.S.contracts.active:
		if not is_field(o):
			continue
		if g.freight.mine(o):
			continue         # drawn as the yards and the train are (freight.draw_marks)
		if g.sjobs.mine(o) and o.get("spawned", false):
			if int(o.planet) == wi:
				g.sjobs.draw(d, o, Color(TIER_COL[int(o.get("tier", 0))]), k)
			continue
		if g.ojobs.mine(o) and o.get("spawned", false):
			if int(o.planet) == wi:
				g.ojobs.draw(d, o, Color(TIER_COL[int(o.get("tier", 0))]), k)
			continue
		if g.tjobs.mine(o) and o.get("spawned", false):
			if int(o.planet) == wi:
				g.tjobs.draw(d, o, Color(TIER_COL[int(o.get("tier", 0))]), k)
			continue
		if g.jjobs.mine(o) and o.get("spawned", false):
			if int(o.planet) == wi:
				g.jjobs.draw(d, o, Color(TIER_COL[int(o.get("tier", 0))]), k)
			continue
		if g.mjobs.mine(o) and o.get("spawned", false):
			g.mjobs.draw(d, o, Color(TIER_COL[int(o.get("tier", 0))]), k)
			continue
		if g.kjobs.mine(o) and o.get("spawned", false):
			if int(o.planet) == wi:
				g.kjobs.draw(d, o, Color(TIER_COL[int(o.get("tier", 0))]), k)
			continue
		if g.fjobs.mine(o) and o.get("spawned", false):
			if int(o.planet) == wi:
				g.fjobs.draw(d, o, Color(TIER_COL[int(o.get("tier", 0))]), k)
			continue
		if g.wjobs.mine(o) and int(o.planet) == wi:
			g.wjobs.draw(d, o, Color(TIER_COL[int(o.get("tier", 0))]), k)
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
			"blockade":
				var pulse2 := 0.5 + 0.5 * sin(g.time * 2.5)
				ci.draw_arc(p, DOCK_R, 0, TAU, 48, Color(col, 0.35 + 0.3 * pulse2), 2.0 * k)
				d.label(p + Vector2(0, -DOCK_R - 12.0 * k), str(t.label), col, 12)
				continue
			"salvage" when not o.has("sweep"):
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
	if g.get("twists") != null:
		g.twists.draw(d, wi)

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
			out.append({"p": t.p, "col": Color("#ff5a4a") if str(o.kind) in ["jumpers", "bounty", "combat", "plunder"] else Color(TIER_COL[int(o.get("tier", 0))])})
	return out

# ---------------------------------------------------------------- first combat

## The first basic combat contract (combat ladder rung 1, a lone pirate drone
## on the rim of the planet you are at): put on the mission board and, with
## accept (the default), taken at once. Returns the contract dict, or {} if
## it could not be taken (MAX_ACTIVE missions already running). Safe to call
## again: it hands back the one already running.
func offer_first_combat(accept := true) -> Dictionary:
	return g.ladder.offer_first(accept)

# ---------------------------------------------------------------- dev

## Dev flag --jobs: fills the board and takes an extraction, a claim-jumper
## and a salvage mission, parking the ship by the prize rock for renders.
func dev_demo():
	g.orgs.change("kma", 140.0)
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
