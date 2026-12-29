extends RefCounted
## Mercenary and pirate careers (rework milestone 9).
##
## Mercenary (legal):
##  * Escort contracts: a freighter leaves the station for one of the
##    planet's orbital sites; pirate raiders come for it on the way. It
##    must arrive with some hull left.
##  * Bounty contracts: a named outlaw ace waits at a planet in the cluster.
##    Your scanner picks the ace up at TRACK_RANGE times the hull's scan
##    stat (a Hound, scan 1.5, tracks from half as far again). A disabled
##    ace taken aboard a ship with a prisoner cell ("cells" in HULLS: the
##    Hound) is captured alive for CAPTURE_MULT times the bounty.
##  * Conflict zones: the Concord and the Vharr fight over a planet now and
##    then. Every Vharr ship you finish off there pays a combat bond.
##  * Wingmen: up to two captains you know (galaxy/captains.gd) and who like you
##    fly with you in their own ships: asked face to face (ui/captain_ui.gd),
##    they fight what you fight and jump with you, for a wage every minute.
##    Shot down, they are in a pod and don't come back by themselves.
## Pirate (a crime in lawful space):
##  * Traders cross lawful systems. Interdict one (key 9, close by) to pull it
##    out of its run, then disable it with weapons free and fly over to board:
##    its freight lands in your hold. Piracy is reported like any crime.
##  * Pirate smugglers carry drugs; raiding them is legal.
##
## Every ship here is an ordinary warship from combat.gd with extra flags:
## scripted (moved by this module), prey (who raiders go for), trader,
## convoy, cz (conflict zone side), wing (a captain who flies with you).
## State: S.merc (store). Ships live in the world like any warship.

var g
var store_key := "merc"

## v0.48 difficulty tiers (tiers.gd, index 0 Easy .. 4 Elite): what each
## tier sends against you.
const Loads := preload("res://src/careers/ship_loads.gd")
const KithShips := preload("res://src/factions/kith_ships.gd")
const Tiers := preload("res://src/careers/tiers.gd")
const ESCORT_RAIDERS := [2, 3, 4, 5, 6]
const ESCORT_CLS := [["fighter"], ["fighter", "gunship"], ["fighter", "gunship", "corvette"],
	["interceptor", "gunship", "corvette", "frigate"], ["interceptor", "corvette", "frigate", "destroyer"]]
const ACE_CLASS := ["gunship", "corvette", "frigate", "destroyer", "cruiser"]
const ACE_HP := [1.2, 1.5, 1.8, 2.2, 2.6]
const ACE_ESCORTS := [1, 2, 3, 4, 5]
const ACE_ESCORT_CLS := ["fighter", "fighter", "interceptor", "interceptor", "gunship"]

const OFFERS := 3
## Contract minutes (payscale.gd prices them by the rank of the ship you fly)
const ESCORT_MIN := 4.0
const BOUNTY_MIN := 5.0
const TRACK_RANGE := 1400.0      # times the hull's scan stat
const CAPTURE_MULT := 1.6        # bounty paid for a live capture
## Combat bonds before the found-goods scale (payscale.found_mult)
const BOND := {"small": 300.0, "light": 600.0, "medium": 1100.0, "heavy": 2200.0, "capital": 5000.0}
const CZ_EVERY := Vector2(420.0, 720.0)
const CZ_TIME := 600.0
const TRADER_EVERY := Vector2(90.0, 160.0)
const INTERDICT_RANGE := 600.0
const WING_MAX := 2
const WING_FEEL := 1               # captains.gd feel() from which they will
const WING_SPD := 330.0           # a slower ship keeps up with you as if it flew this fast
const WING_WAGE := 60.0          # per minute each
const WING_RANK := 1             # the rank that was set for (wing_wage())
## v0.38 raid contracts
const RUNNER_MIN := 4.0
const HEIST_MIN := 5.0
const RAID_RANGE := 650.0        # a marked ship bolts when you get this close
const RAID_TIME := 900.0         # seconds to finish a raid contract
const HEIST_SHARE := 0.5         # of the load your drones must haul aboard
const ROLE_NAME := {"bandit": "bandit runner", "miner": "mining team", "hauler": "hauler"}
const NAMES := ["Vess Kord", "Hale Rusk", "Mara Thane", "Ox Belden", "Juno Krell", "Silas Vey", "Rook Dannet", "Iva Sorn"]

var rng := RandomNumberGenerator.new()
var tick := 0.0

func _init(game):
	g = game
	rng.seed = 11235

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)
	g.bus.location_entered.connect(_on_enter)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"offers": {}, "jobs": [], "next_id": 1, "cz": {}, "cz_t": 300.0, "trader_t": 60.0, "wing": [], "bonds": 0.0,
		"escorts": 0, "bounties": 0, "boarded": 0, "raids": 0, "captured": 0, "runners": 0, "heists": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func _w(wi: int) -> Dictionary:
	return g.S.worlds[wi]

# ---------------------------------------------------------------- contracts

func offers(wi: int) -> Array:
	var o: Dictionary = st().offers
	g.jobs.keep_local(o.get(str(wi), []), wi)
	if not o.has(str(wi)) or (o[str(wi)] as Array).is_empty():
		var list: Array = []
		for i in range(OFFERS):
			var id := int(st().next_id)
			st().next_id = id + 1
			var esc := rng.randf() < 0.5
			var tier := roll_tier()
			if esc:
				# escorts run in this system: its danger sets the tier (v0.60)
				tier = g.universe.fit_tier(tier, g.db.system_of(wi))
				var sites: Array = g.universe.sites(wi)
				# two escorts to the same site read as one offer posted twice
				var free: Array = sites.filter(func(x): return not list.any(func(j): return str(j.kind) == "escort" and str(j.to_name) == str(x.name)))
				if not free.is_empty():
					sites = free
				var s: Dictionary = sites[rng.randi() % sites.size()]
				list.append({"id": id, "kind": "escort", "wi": wi, "to": s.p, "to_name": str(s.name), "tier": tier, "pay": tier_pay(tier, ESCORT_MIN * (1.0 + 0.04 * minf(10.0, g.db.rank(wi))))})
			else:
				var targets: Array = []
				var local: Dictionary = g.galaxy.local(g.db.system_of(wi))
				for w2 in range(g.db.home_planets):
					if local.has(g.db.system_of(w2)) and g.galaxy.reach_open(w2) and w2 != wi:
						targets.append(w2)
				# hunt where the tier's danger lives (universe.mission_band):
				# a charted planet in a system of that band, else the station
				# of an uncharted one you can jump to
				var fits: Array = []
				for w2 in range(mini(g.S.worlds.size(), g.db.planets.size())):
					if w2 != wi and local.has(g.db.system_of(w2)) and g.galaxy.reach_open(w2) and g.universe.fit_tier(tier, g.db.system_of(w2)) == tier:
						fits.append(w2)
				if fits.is_empty():
					fits = g.jobs.uncharted_sites(tier)
				if not fits.is_empty():
					targets = fits
				var tw: int = targets[rng.randi() % targets.size()] if not targets.is_empty() else wi
				tier = g.universe.fit_tier(tier, g.db.system_of(tw))
				var rg: Dictionary = g.rocks.ring(tw)
				var p: Vector2 = g.mothers.clear_spot(tw, (rg.c + Vector2.from_angle(rng.randf() * TAU) * (float(rg.out) + 1300.0)).round())
				list.append({"id": id, "kind": "bounty", "wi": tw, "p": p, "name": NAMES[rng.randi() % NAMES.size()],
					"tier": tier, "pay": tier_pay(tier, BOUNTY_MIN * (1.0 + 0.05 * minf(10.0, g.db.rank(tw))))})
		var ro := raid_offer(wi)
		if not ro.is_empty():
			list.append(ro)
		# the system's signature escort or bounty (galaxy/landmarks.gd, 5.2)
		if g.get("landmarks") != null:
			g.landmarks.sig_merc(wi, list)
		o[str(wi)] = list
	# the Lantern Syndicate's prize on real freight (piracy.gd), Gallows Rock
	# only: kept fresh apart from the rest of the board
	if g.get("piracy") != null:
		g.piracy.top_up(wi, o[str(wi)])
	return o[str(wi)]

## v0.38 raid contracts on the station's own traffic: the Concord's bounty
## on a bandit runner (legal, the contraband is yours to fence) or an outlaw
## fence's heist on a hauler or mining team (piracy: your drones must haul
## at least half its load aboard).
func raid_offer(wi: int) -> Dictionary:
	if g.get("traffic") == null:
		return {}
	var kinds: Array = []
	# a fence only offers heists once the Back Room deals with you
	var fence: bool = g.get("ground") == null or g.ground.hidden_lock() == ""
	for role in ["bandit", "miner", "hauler"]:
		if role != "bandit" and not fence:
			continue
		if not raid_pool(wi, role).is_empty():
			kinds.append(role)
	if kinds.is_empty():
		return {}
	var role: String = kinds[rng.randi() % kinds.size()]
	var id := int(st().next_id)
	st().next_id = id + 1
	var runner := role == "bandit"
	var mins := RUNNER_MIN if runner else HEIST_MIN
	var tier: int = g.universe.fit_tier(roll_tier(), g.db.system_of(wi))
	return {"id": id, "kind": "runner" if runner else "heist", "role": role, "wi": wi, "station": g.traffic.station_label(wi),
		"tier": tier, "pay": tier_pay(tier, mins * (1.0 + 0.04 * minf(10.0, g.db.rank(wi))))}

## A new offer's tier from the ships you fly (tiers.gd).
func roll_tier() -> int:
	return Tiers.roll(g.pay.flying_rank(), rng.randf())

## A contract's tier, 0-4 (old saves: your level).
func tier_of(j: Dictionary) -> int:
	return Tiers.clamp_idx(int(j.get("tier", Tiers.for_rank(g.pay.flying_rank()))))

## Pay for minutes of work at a tier: its pay rank, a little more work the
## harder it gets.
func tier_pay(tier: int, minutes: float) -> float:
	return g.pay.job_pay(int(Tiers.PAY_RANK[Tiers.clamp_idx(tier)]), minutes * (1.0 + 0.08 * tier))

## Why you can't take this contract yet ("" when you can).
func lock_text(j: Dictionary) -> String:
	if not j.has("tier"):
		return ""
	return Tiers.ship_lock(tier_of(j), g.pay.flying_rank())

## Traffic ships of a role working out of (or flying through) a system.
func raid_pool(wi: int, role: String) -> Array:
	var out: Array = []
	for a in g.traffic.agents:
		if a.has("lead") or a.get("raided", false) or str(a.role) != role or KithShips.has(str(a.model)):
			continue             # nobody posts contracts on the peaceful aliens
		if int(a.home) == wi or int(a.leg.get("wi", -1)) == wi:
			out.append(a)
	return out

## Pick the ship for a raid contract: one out in the system with a load if
## there is one, else the next one to leave the dock.
func raid_target(j: Dictionary) -> Dictionary:
	var wi := int(j.wi)
	var pool := raid_pool(wi, str(j.role))
	for a in pool:
		if g.traffic.raidable(a) and int(a.leg.get("wi", -1)) == wi:
			return a
	for a in pool:
		if int(a.home) == wi:
			return a
	return {}

func job(id: int) -> Dictionary:
	for j in st().jobs:
		if int(j.id) == id:
			return j
	return {}

func accept(id: int) -> bool:
	var wi := int(g.S.current)
	for o in offers(wi):
		if int(o.id) != id:
			continue
		var why := lock_text(o)
		if why != "":
			g.notify(why, Color("#ff8a4a"))
			return false
		offers(wi).erase(o)
		var j: Dictionary = o.duplicate()
		st().jobs.append(j)
		if str(j.kind) == "escort":
			start_escort(j)
		if str(j.kind) == "prize":
			g.piracy.start(j)
		if str(j.kind) in ["runner", "heist"]:
			var a := raid_target(j)
			if a.is_empty():
				st().jobs.erase(j)
				g.notify("No %s left to raid here" % ROLE_NAME.get(str(j.role), "ship"), Color("#ff8a4a"))
				return false
			j.target = int(a.id)
			j.call = str(a.call)
			j.until = float(g.S.play_time) + RAID_TIME
			j.got = 0
			a.mark = int(j.id)
		g.bus.emit_event("contract", {"id": "merc:%d" % id, "kind": str(j.kind), "state": "accepted"})
		if g.get("mlog") != null:
			g.mlog.note("merc:" + str(j.kind), "taken")
		g.notify("Contract accepted: %s" % describe(j), Color("#8fe07a"))
		return true
	return false

func describe(j: Dictionary) -> String:
	if str(j.kind) == "prize" and g.get("piracy") != null:
		return g.piracy.describe(j)
	if str(j.kind) == "runner":
		return "raid %s out of %s (₢%s bounty, the contraband is yours)" % [("the bandit runner " + str(j.call)) if j.has("call") else "a bandit runner", str(j.station), g.fmt(float(j.pay))]
	if str(j.kind) == "heist":
		var nm: String = ROLE_NAME.get(str(j.role), "ship")
		return "rob %s out of %s for a fence (₢%s, illegal)" % [("the %s %s" % [nm, str(j.call)]) if j.has("call") else ("a " + nm), str(j.station), g.fmt(float(j.pay))]
	if str(j.kind) == "escort" and j.has("route"):
		return "escort your convoy to the %s (about ₢%s)" % [str(j.to_name), g.fmt(float(j.pay))]
	if str(j.kind) == "escort":
		return "escort a freighter to %s (₢%s)" % [str(j.to_name), g.fmt(float(j.pay))]
	return "bounty on %s at %s (₢%s)" % [str(j.name), str(g.db.planets[int(j.wi)].name), g.fmt(float(j.pay))]

## Detail text for the Contracts app.
func blurb(j: Dictionary) -> String:
	match str(j.kind):
		"prize":
			return g.piracy.blurb(j)
		"runner":
			return "A bandit runner is moving contraband out of %s. Find it (it's marked once you take the job), disable or destroy it: the Concord pays the bounty. Then board it on foot (fight the crew, have your loader robots carry the contraband out of its hold, and take the captain alive for a second bounty), or just crack its hold for your loader drones. Legal." % str(j.station)
		"heist":
			return "A fence wants the load off a %s working out of %s. Interdict it, disable it, then board it on foot and have your loader robots carry the cargo out of its hold, or crack the hold for your loader drones: either way at least half the load must come aboard. Piracy: the law hears about it." % [ROLE_NAME.get(str(j.role), "ship"), str(j.station)]
	return "Escorts and bounties pay on completion."

func finish(j: Dictionary, ok: bool, why := ""):
	st().jobs.erase(j)
	g.bus.emit_event("contract", {"id": "merc:%d" % int(j.id), "kind": "convoy" if j.has("route") else str(j.kind), "state": "done" if ok else "failed", "grade": tier_of(j)})
	if g.get("mlog") != null:
		g.mlog.note("merc:" + str(j.kind), "done" if ok else "failed")
	if g.get("traffic") != null and j.has("target"):
		var a: Dictionary = g.traffic.agent(int(j.target))
		if not a.is_empty():
			a.erase("mark")
	if g.get("traffic") != null and str(j.kind) == "prize":
		for a in g.traffic.agents:
			if int(a.get("mark", -1)) == int(j.id):
				a.erase("mark")
	if j.has("route"):
		# your own trade convoy: the sale itself is the pay (trade.gd)
		var o: Dictionary = g.trade.convoy_done(int(j.route), ok)
		if ok:
			st().escorts = int(st().get("escorts", 0)) + 1
			g.notify("Convoy delivered: +₢%s" % g.fmt(float(o.get("credits", 0.0))), Color("#8fe07a"))
		else:
			g.notify("Convoy lost: %s" % why, Color("#ff8a4a"))
		return
	if ok:
		g.earn(float(j.pay))
		var stat: String = {"escort": "escorts", "runner": "runners", "heist": "heists", "prize": "prizes"}.get(str(j.kind), "bounties")
		st()[stat] = int(st().get(stat, 0)) + 1
		g.notify("Contract complete: +₢%s" % g.fmt(float(j.pay)), Color("#8fe07a"))
	else:
		g.notify("Contract failed: %s" % why, Color("#ff8a4a"))
		if str(j.kind) == "escort" and g.get("merchant") != null:
			g.merchant.raid_shortage(g.db.system_of(int(j.wi)))

# ------------------------------------------------------------------- escort

func start_escort(j: Dictionary):
	var wi := int(j.wi)
	var f: Dictionary = g.combat.spawn(wi, "concord", "frigate", Vector2(0, 160))
	f.scripted = true
	f.convoy = true
	f.job = int(j.id)
	f.dest = j.to
	j.ship = int(f.id)
	j.raided = false

## Escort your own trade convoy (trade.gd): a contract with no fee, paid
## by the sale when the freighter reaches the port or the jump point.
func start_convoy(r: Dictionary) -> bool:
	var id := int(st().next_id)
	st().next_id = id + 1
	var j := {"id": id, "kind": "escort", "wi": int(r.from), "route": int(r.id), "to": g.trade.convoy_dest(r),
		"to_name": g.trade.port_name(int(r.to), int(r.sec)), "pay": g.trade.convoy_value(r)}
	st().jobs.append(j)
	start_escort(j)
	g.bus.emit_event("contract", {"id": "merc:%d" % id, "kind": "convoy", "state": "accepted"})
	g.notify("Convoy launched: %s" % describe(j), Color("#8fe07a"))
	return true

func step_escort(j: Dictionary, dt: float):
	var wi := int(j.wi)
	if wi != int(g.S.current):
		return
	var w := _w(wi)
	var f: Dictionary = g.combat.find(w, int(j.get("ship", -1)))
	if f.is_empty():
		finish(j, false, "the freighter was destroyed")
		return
	var to: Vector2 = j.to
	var d: float = f.p.distance_to(to)
	# the freighter waits for you to stay close
	# v0.65: on the long open legs of the bigger planet space it runs at full
	# speed, slowing to convoy pace for the last stretch
	if (g.S.player as Vector2).distance_to(f.p) < 700.0:
		g.combat.fly(f, to, dt, 1.4 if d > 2000.0 else 0.35)
	if not j.raided and d < f.p.distance_to(Vector2.ZERO) + 50.0:
		j.raided = true
		var t := tier_of(j)
		var cls: Array = ESCORT_CLS[t]
		var n: int = int(ESCORT_RAIDERS[t]) if j.has("tier") else 2 + int(g.db.rank(wi) > 3)
		for i in range(n):
			var r: Dictionary = g.combat.spawn_pirate(wi, str(cls[i % cls.size()]), f.p + Vector2.from_angle(rng.randf() * TAU) * 600.0)
			r.aggro = true
			r.prey = int(f.id)
		g.combat.alert("Raiders closing on your convoy", Color("#ff6a5a"))
	if d < 60.0:
		w.warships.erase(f)
		finish(j, true)

# ------------------------------------------------------------------- bounty

## How far your scanner picks up a bounty target: the hull's scan stat.
func track_range() -> float:
	return TRACK_RANGE * float(g.db.hull(int(g.S.hull_id)).get("scan", 1.0))

## Prisoner cells on the current hull.
func cells() -> int:
	return int(g.db.hull(int(g.S.hull_id)).get("cells", 0))

## The live bounty target of a job on this planet, or {}.
func bounty_ship(j: Dictionary) -> Dictionary:
	for o in _w(int(g.S.current)).get("warships", []):
		if int(o.get("bounty", -1)) == int(j.id):
			return o
	return {}

## Taking a disabled bounty target aboard (pilot.loot asks first). Needs a
## prisoner cell; pays the bounty times CAPTURE_MULT.
func capture(wi: int, o: Dictionary) -> bool:
	if o.has("outlaw_id") and g.get("outlaws") != null:
		return g.outlaws.capture(wi, o)
	var id := int(o.get("bounty", -1))
	if id < 0 or cells() <= 0 or not o.get("disabled", false):
		return false
	var j := job(id)
	if j.is_empty():
		return false
	_w(wi).warships.erase(o)
	j.pay = roundf(float(j.pay) * CAPTURE_MULT)
	st().captured = int(st().get("captured", 0)) + 1
	g.combat.alert("%s is in your prisoner cell" % str(j.name), Color("#8fe07a"), false)
	finish(j, true)
	return true

func step_bounty(j: Dictionary):
	var wi := int(j.wi)
	if wi != int(g.S.current):
		return
	var w := _w(wi)
	if not j.get("spawned", false):
		if (g.S.player as Vector2).distance_to(j.p) < track_range():
			j.spawned = true
			var t := tier_of(j)
			var a: Dictionary = g.combat.spawn_pirate(wi, str(ACE_CLASS[t]), j.p)
			g.casting.dress(a, g.casting.ace(t, ["bounty", int(j.id)]))
			a.aggro = true
			a.bounty = int(j.id)
			a.home = j.p
			a.hp = float(a.hp) * float(ACE_HP[t])
			for i in range(int(ACE_ESCORTS[t])):
				var e: Dictionary = g.combat.spawn_pirate(wi, str(ACE_ESCORT_CLS[t]), j.p + Vector2.from_angle(TAU * i / float(ACE_ESCORTS[t])) * 70.0)
				e.aggro = true
				e.home = j.p
			g.combat.alert("%s spotted. Take them down" % str(j.name), Color("#ff6a5a"))
		return
	var alive := false
	for o in w.get("warships", []):
		if int(o.get("bounty", -1)) == int(j.id):
			alive = true
	if not alive:
		finish(j, true)

# ----------------------------------------------------------- conflict zones

func cz_here() -> bool:
	return int(st().cz.get("wi", -1)) == int(g.S.current) and float(st().cz.get("until", 0.0)) > float(g.S.play_time)

func start_cz(wi: int):
	var rg: Dictionary = g.rocks.ring(wi)
	var p: Vector2 = g.mothers.clear_spot(wi, (rg.c + Vector2.from_angle(rng.randf() * TAU) * (float(rg.out) + 1800.0)).round())
	st().cz = {"wi": wi, "p": p, "until": float(g.S.play_time) + CZ_TIME}
	if wi == int(g.S.current):
		spawn_cz()
	g.combat.alert("Conflict zone at %s: the Concord pays combat bonds for Vharr kills" % str(g.db.planets[wi].name), Color("#ffd27a"))

func spawn_cz():
	var cz: Dictionary = st().cz
	var wi := int(cz.wi)
	if cz.get("spawned", false):
		return
	cz.spawned = true
	for i in range(4):
		var c: Dictionary = g.combat.spawn(wi, "concord", ["interceptor", "frigate", "interceptor", "cruiser"][i], cz.p + Vector2(-220, -60 + 40 * i))
		c.cz = "concord"
		c.home = cz.p
		var v: Dictionary = g.combat.spawn(wi, "vharr", ["fighter", "corvette", "fighter", "destroyer"][i], cz.p + Vector2(220, -60 + 40 * i))
		v.cz = "vharr"
		v.home = cz.p

# ------------------------------------------------------------------ pirates

func spawn_trader(wi: int):
	var rg: Dictionary = g.rocks.ring(wi)
	var a := rng.randf() * TAU
	var from: Vector2 = rg.c + Vector2.from_angle(a) * (float(rg.out) + 2600.0)
	var to: Vector2 = rg.c + Vector2.from_angle(a + PI) * (float(rg.out) + 2600.0)
	var t: Dictionary = g.combat.spawn(wi, "concord", "corvette", from)
	t.scripted = true
	t.trader = true
	t.dest = to
	t.items = Loads.by_class(rng, "corvette")
	if g.universe.security_of_planet(wi) != "core" and rng.randf() < 0.3:
		# a pirate smuggling run: drugs, and fair game
		t.fac = "rust"
		t.crew = "pirate"
		t.convoy_rust = true
		t.outlaw = true
		t.items = {}
		t.drugs = Loads.drugs(rng)
		for i in range(2):
			var e: Dictionary = g.combat.spawn_pirate(wi, "fighter", from + Vector2(30 * (i * 2 - 1), 30))
			e.escort_of = int(t.id)
			e.home = from
			e.outlaw = true
			e.scripted = true

## Pull the nearest trader out of its run (piracy in lawful space).
func interdict() -> bool:
	var wi := int(g.S.current)
	var best: Dictionary = {}
	var bd := INTERDICT_RANGE
	for o in _w(wi).get("warships", []):
		if (o.get("trader", false)) and o.get("scripted", false):
			var d: float = o.p.distance_to(g.S.player)
			if d < bd:
				bd = d
				best = o
	# v0.38: haulers, mining teams and bandit runners from the station traffic
	if g.get("traffic") != null:
		var tl: Array = g.traffic.raid_targets(wi, g.S.player, bd)
		if not tl.is_empty():
			var ta: Dictionary = tl[0]
			var tw: Array = g.traffic.where(ta)
			if best.is_empty() or (tw[0] as Vector2).distance_to(g.S.player) < float(best.p.distance_to(g.S.player)):
				return raid(ta, wi)
	if best.is_empty():
		g.notify("No trader in interdiction range", Color("#ffd27a"))
		return false
	best.scripted = false
	best.interdicted = true
	best.tid = -1
	if not best.get("outlaw", false):
		g.law.report("piracy", wi, g.S.player, {"victim": "concord"})
	g.combat.alert("Interdicted a %s. Disable it and fly over to board" % ("smuggler" if best.get("outlaw", false) else "trader"), Color("#ffb347"))
	return true

## Pull a traffic ship out of its run (traffic.ambush). Robbing a hauler or
## a mining team is piracy; a bandit runner is fair game.
func raid(a: Dictionary, wi: int, job := -1) -> bool:
	var bandit := str(a.role) == "bandit"
	# a real freight lot (8.3) is lost when the hauler leaves the traffic
	var lot: Dictionary = {}
	if int(a.get("fid", -1)) >= 0 and g.get("market") != null:
		lot = (g.market.lot(int(a.fid)) as Dictionary).duplicate()
	var o: Dictionary = g.traffic.ambush(a, wi, job)
	if o.is_empty():
		return false
	if not lot.is_empty() and g.get("piracy") != null:
		g.piracy.taken(lot, wi, o)
	if not bandit:
		o.pirated = true
		g.law.report("piracy", wi, g.S.player, {"victim": "concord"})
	var what := {"hauler": "hauler %s", "miner": "mining team %s", "bandit": "bandit runner %s"}.get(str(a.role), "%s") as String
	if a.get("convoy", false):
		g.combat.alert("You stopped convoy %s. Break its guards, then take what you can before help comes" % str(a.call), Color("#ffb347"))
		return true
	g.combat.alert("Interdicted the %s. Disable it, then dock and board it or crack its hold" % (what % str(a.call)), Color("#ffb347"))
	return true

## Boarding a disabled cargo ship (pilot.loot calls this first). v0.38: the
## freight no longer jumps into your hold; the hold breaks open and the load
## floats free as crates for your loader drones (haul.gd).
func board(o: Dictionary) -> bool:
	if g.get("haul") == null:
		return false
	var items: Dictionary = g.haul.ship_items(o)
	if items.is_empty():
		return false
	var made: int = g.haul.spill(int(g.S.current), o.p, items, false, int(o.get("job", -1)))
	o.erase("items")
	o.erase("goods")
	o.erase("drugs")
	o.spilled = true
	if o.has("captain"):
		g.captains.robbed(int(o.captain))
	var kind := "raids" if str(o.fac) == "rust" else "boarded"
	st()[kind] = int(st()[kind]) + 1
	# boarding it first already logged the piracy (boarding.gd)
	if (g.get("boarding") == null or g.boarding.lawful(o)) and not o.get("pirated", false):
		o.pirated = true
		g.law.report("piracy", int(g.S.current), o.p, {"victim": str(o.fac)})
	g.notify(g.controls.fill("Hold cracked open: %d crate%s adrift. {use} sends your loader drones" % [made, "" if made == 1 else "s"]), Color("#ffb347"))
	return true

# ------------------------------------------------------------------ wingmen

func wing_wage() -> float:
	return g.pay.grown(WING_WAGE, WING_RANK)

func wing() -> Array:
	return st().wing

## Captain i flies with you?
func in_wing(i: int) -> bool:
	return wing().any(func(x): return int(x.get("captain", -1)) == i)

## Why captain i won't fly with you, in their words ("" when they will).
func wing_refusal(i: int) -> String:
	var cp = g.captains
	if cp.refusal(i) != "":
		return cp.refusal(i)
	if cp.feel(i) < WING_FEEL:
		return "I hardly know you. Buy me a drink some time, and then ask."
	if wing().size() >= WING_MAX:
		return "You've got %d ships on your wing already. Any more and we'd fly into each other." % WING_MAX
	return ""

## Captain i flies with you from now on, in their own ship.
func join_wing(i: int) -> bool:
	if wing_refusal(i) != "" or g.captains.out(i):
		return false
	wing().append({"captain": i, "name": str(g.captains.who(i).name)})
	g.captains.rec(i)
	_spawn_wing(int(g.S.current))
	g.notify("%s flies with you, in the %s" % [str(g.captains.who(i).name), str(g.captains.who(i).ship)], Color("#8fe07a"))
	return true

## They go back to their own round.
func leave_wing(i: int):
	if not in_wing(i):
		return
	wing_lost(i)
	for w in g.S.worlds:
		for o in (w.get("warships", []) as Array).duplicate():
			if o.get("wing", false) and int(o.get("captain", -1)) == i:
				w.warships.erase(o)
	g.captains.skip[i] = int(g.captains.at(i).serial)
	g.notify("%s goes back to their own route" % str(g.captains.who(i).name), Color("#8fd8ff"))

## captains.gd shot_down(): their ship is gone, so nobody comes back in its place.
func wing_lost(i: int):
	st().wing = wing().filter(func(x): return int(x.get("captain", -1)) != i)

## Nameless wingmen of an older save go: how many there were.
func drop_nameless() -> int:
	var n := wing().filter(func(x): return not x.has("captain")).size()
	if n > 0:
		st().wing = wing().filter(func(x): return x.has("captain"))
		for w in g.S.worlds:
			for o in (w.get("warships", []) as Array).duplicate():
				if o.get("wing", false) and not o.has("captain"):
					w.warships.erase(o)
	return n

## The warship class a captain's ship fights as.
func wing_cls(i: int) -> String:
	var hull := str(g.captains.who(i).hull)
	var h: Array = g.db.data.HULLS.filter(func(x): return str(x.key) == hull)
	return "interceptor" if h.is_empty() or str(h[0].get("cls", "S")) == "S" else "gunship"

func _spawn_wing(wi: int):
	var w := _w(wi)
	for n in range(wing().size()):
		var i := int(wing()[n].get("captain", -1))
		if i < 0 or (w.get("warships", []) as Array).any(func(o): return o.get("wing", false) and int(o.get("captain", -1)) == i):
			continue
		var s: Dictionary = g.combat.spawn(wi, "you", wing_cls(i), (g.S.player as Vector2) + Vector2(-40, 30 * (n * 2 - 1)))
		s.wing = true
		s.captain = i
		s.wing_name = str(wing()[n].name)
		s.model = g.captains.model(i)
		s.sc = g.traffic.scale_of(s.model)
		s.from = "wing"          # no shipyard builds another (combat.destroy)
		s.scripted = true

## Wingmen fly with you and shoot what threatens you.
func step_wing(w: Dictionary, dt: float):
	var i := 0
	for o in w.get("warships", []):
		if not o.get("wing", false) and not o.has("bay_wing") and not o.has("ally_job"):
			continue      # captains flying with you, and v0.196 your capital's bay ships (flagship.gd)
		var t: Dictionary = g.combat.find(w, int(o.tid))
		if t.is_empty() or t.get("disabled", false) or randf() < dt * 0.5:
			t = {}
			var bd := 700.0
			for e in w.warships:
				if g.combat.foe_of_player(e) and not e.get("disabled", false):
					var d: float = e.p.distance_to(g.S.player)
					if d < bd:
						bd = d
						t = e
			o.tid = int(t.get("id", -1))
		if not t.is_empty():
			if o.p.distance_to(t.p) > g.combat.reach(o) * 0.8:
				g.combat.fly(o, t.p, dt, 1.2)
		else:
			var mine: bool = o.get("wing", false)
			# off your quarter, clear of both hulls
			var off: float = maxf(60.0, g.dogfight.my_half().x + g.dogfight.half(o).x + 65.0) if mine else 60.0
			var slot: Vector2 = (g.S.player as Vector2) + Vector2.from_angle(float(g.S.facing) + PI + (1.0 if mine else 0.6) * (1.0 if i == 0 else -1.0)) * off
			var there: bool = g.combat.fly(o, slot, dt, 1.6 * maxf(1.0, WING_SPD / float(g.combat.cls(str(o.cls)).spd)) if mine else 1.6)
			if there and mine:
				o.a = lerp_angle(float(o.a), float(g.S.facing), minf(1.0, dt * 3.0))
		i += 1

# ------------------------------------------------------------ raid contracts

## The combat ship a raid contract turned its target into, or {}.
func raid_ship(j: Dictionary) -> Dictionary:
	for o in _w(int(j.wi)).get("warships", []):
		if int(o.get("job", -1)) == int(j.id):
			return o
	return {}

func step_raid(j: Dictionary):
	if float(g.S.play_time) > float(j.get("until", INF)):
		finish(j, false, "out of time")
		return
	var wi := int(j.wi)
	if wi != int(g.S.current):
		return
	if not j.get("sprung", false):
		var a: Dictionary = g.traffic.agent(int(j.get("target", -1)))
		if a.is_empty():
			finish(j, false, "the trail went cold")
			return
		if not g.traffic.raidable(a) or int(a.leg.get("wi", -1)) != wi:
			return
		var w: Array = g.traffic.where(a)
		if w[0] == null or (w[0] as Vector2).distance_to(g.S.player) > RAID_RANGE:
			return
		var total := 0
		for k in a.items:
			total += int(a.items[k])
		if raid(a, wi, int(j.id)):
			j.sprung = true
			j.need = maxi(1, int(ceil(float(total) * HEIST_SHARE * g.haul.SCATTER_KEEP))) if str(j.kind) == "heist" else 0
		return
	var o := raid_ship(j)
	if str(j.kind) == "runner":
		if o.is_empty() or o.get("disabled", false):
			finish(j, true)
		return
	# a heist pays once your drones have hauled enough of the load aboard
	if o.is_empty() and g.get("haul") != null:
		var left := false
		for c in g.haul.crates:
			if int(c.job) == int(j.id):
				left = true
		if not left:
			finish(j, false, "the load was lost")

## haul.gd: a drone loaded units from a contract's crate.
func on_hauled(id: int, n: int):
	var j := job(id)
	if j.is_empty() or str(j.kind) != "heist":
		return
	j.got = int(j.get("got", 0)) + n
	if int(j.got) >= int(j.get("need", 1)) and j.get("sprung", false):
		finish(j, true)

## HUD line for a raid contract in this system.
func raid_hud(j: Dictionary) -> String:
	if int(j.wi) != int(g.S.current):
		return ""
	var who := "%s %s" % [str(ROLE_NAME.get(str(j.role), "ship")).to_upper(), str(j.get("call", ""))]
	if not j.get("sprung", false):
		var a: Dictionary = g.traffic.agent(int(j.get("target", -1)))
		if a.is_empty():
			return ""
		var w: Array = g.traffic.where(a)
		if w[0] == null:
			return "RAID %s: docked at %s, waiting for it to launch" % [who, str(j.station)]
		return "RAID %s  %d m" % [who, int((w[0] as Vector2).distance_to(g.S.player) / 10.0)]
	if str(j.kind) == "heist":
		return "HEIST %s: drones hauled %d / %d units" % [who, int(j.get("got", 0)), int(j.get("need", 1))]
	return "RAID %s: disable or destroy it" % who

# --------------------------------------------------------------- bus hooks

func _on_destroyed(info: Dictionary):
	var cz: Dictionary = st().cz
	if str(info.get("by", "")) == "you" and str(info.get("who", "")) == "vharr" and int(cz.get("wi", -1)) == int(info.get("wi", -2)) and float(cz.get("until", 0.0)) > float(g.S.play_time):
		var size := str(g.combat.SIZE.get(str(info.get("cls", "")), "small"))
		var pay: float = roundf(float(BOND.get(size, 300.0)) * g.pay.found_mult())
		st().bonds = float(st().bonds) + pay
		g.earn(pay)
		g.notify("Combat bond: +₢%s" % g.fmt(pay), Color("#ffd27a"))

func _on_enter(info: Dictionary):
	if str(info.get("how", "")) in ["lightspeed", "jump"]:
		# wingmen jump with you
		for wi in range(g.S.worlds.size()):
			if wi == int(info.get("wi", -1)):
				continue
			var w := _w(wi)
			if w.get("stub", false) or not w.has("warships"):
				continue
			for o in w.warships.duplicate():
				if o.get("wing", false):
					w.warships.erase(o)

# --------------------------------------------------------------------- step

func step(dt: float):
	var wi := int(g.S.current)
	var w := _w(wi)
	var s := st()
	step_wing(w, dt)
	# scripted traders run their lane
	for o in w.get("warships", []).duplicate():
		if o.get("trader", false) and o.get("scripted", false):
			if g.combat.fly(o, o.dest, dt, 0.5):
				w.warships.erase(o)
				for e in w.warships.duplicate():
					if int(e.get("escort_of", -1)) == int(o.id):
						w.warships.erase(e)
		elif int(o.get("escort_of", -1)) >= 0:
			var lead: Dictionary = g.combat.find(w, int(o.escort_of))
			if not lead.is_empty() and not lead.get("interdicted", false):
				g.combat.fly(o, lead.p + Vector2(30, 30), dt, 0.6)
			else:
				o.erase("escort_of")
				o.aggro = true
				o.scripted = false
	for j in s.jobs.duplicate():
		if str(j.kind) == "escort":
			step_escort(j, dt)
		elif str(j.kind) in ["runner", "heist"]:
			step_raid(j)
		elif str(j.kind) == "prize":
			if g.get("piracy") != null:
				g.piracy.step(j)
		else:
			step_bounty(j)
	tick += dt
	if tick < 1.0:
		return
	var dt1 := tick
	tick = 0.0
	if not s.wing.is_empty():
		_spawn_wing(wi)
		var wage: float = wing_wage() * float(s.wing.size()) * dt1 / 60.0
		g.S.credits = float(g.S.credits) - wage
	# conflict zones come and go across the home cluster
	s.cz_t = float(s.cz_t) - dt1
	if float(s.cz_t) <= 0.0:
		s.cz_t = rng.randf_range(CZ_EVERY.x, CZ_EVERY.y)
		var open: Array = []
		for w2 in range(g.db.home_planets):
			if g.progress.planet_open(w2) and not g.S.worlds[w2].get("stub", false):
				open.append(w2)
		if not open.is_empty():
			start_cz(open[rng.randi() % open.size()])
	if cz_here():
		spawn_cz()
	# traders in lawful space (and Clan runners off the core)
	s.trader_t = float(s.trader_t) - dt1
	if float(s.trader_t) <= 0.0:
		s.trader_t = rng.randf_range(TRADER_EVERY.x, TRADER_EVERY.y)
		var traders := 0
		for o in w.get("warships", []):
			if o.get("trader", false):
				traders += 1
		if traders < 2 and not g.law.in_prison():
			spawn_trader(wi)

## HUD: the bounty you are hunting here, tracked or not.
func hud_text() -> String:
	for j in st().jobs:
		if str(j.kind) in ["runner", "heist"]:
			var t := raid_hud(j)
			if t != "":
				return t
		if str(j.kind) == "prize" and g.get("piracy") != null:
			var pt: String = g.piracy.hud(j)
			if pt != "":
				return pt
	for j in st().jobs:
		if str(j.kind) != "bounty" or int(j.wi) != int(g.S.current):
			continue
		var at: Vector2 = j.p
		var ace := bounty_ship(j)
		if not ace.is_empty():
			at = ace.p
		var d: float = (g.S.player as Vector2).distance_to(at)
		if d <= track_range():
			return "BOUNTY %s TRACKED %d m%s" % [str(j.name).to_upper(), int(d / 10.0), "  DISABLED" if ace.get("disabled", false) else ""]
		return "BOUNTY %s: search near the marked area" % str(j.name).to_upper()
	return ""

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Mercenary and pirate", "Escorts %d  //  bounties %d (%d taken alive)  //  combat bonds ₢%s  //  holds cracked %d  //  convoys raided %d  //  runners hit %d  //  heists %d" % [int(s.escorts), int(s.bounties), int(s.get("captured", 0)), g.fmt(float(s.bonds)), int(s.boarded), int(s.raids), int(s.get("runners", 0)), int(s.get("heists", 0))]]
	if g.get("haul") != null:
		out.append(g.haul.career_line())
	if g.get("piracy") != null and g.piracy.career_line() != "":
		out.append(g.piracy.career_line())
	if g.get("boarding") != null:
		out.append(g.boarding.career_line())
	for j in s.jobs:
		out.append("Contract: " + describe(j))
	for wm in s.wing:
		out.append("Wingman: %s (₢%s a minute)" % [str(wm.name), g.fmt(wing_wage())])
	if cz_here():
		out.append("Conflict zone here: Vharr kills pay combat bonds")
	return out
