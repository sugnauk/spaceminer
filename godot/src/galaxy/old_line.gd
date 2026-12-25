extends RefCounted
## The old freight line (g.line): the stations a dead company left behind,
## which you take back one by one and open again (docs/galaxy/LATE_GAME.md).
##
##  * A station opens when its story chain closes (tools/content_old_line.py),
##    whichever of its two endings you pick; way() tells which.
##  * lanes(): an open station has a lane to your home base. It takes one jump
##    and no fuel or toll, and only you fly it (routes.gd _add_line()).
##  * Your haulers work the lanes while you are away. What they earn waits in
##    the account of your base like any other income (careers/accounts.gd), and
##    nothing out there is ever lost.
##  * The Works: mend() makes any ship of yours whole, wherever it lies, and
##    fit() gives it its next upgrade mark, the same ones every station sells
##    (core/upgrades.gd), whether you fly it or not.
##
##  * The Trade House: haul() sends a boat now and then for the ore you left at
##    a station (careers/cargo_bay.gd "<si>") and brings it to your base's cargo
##    bay for nothing. You still sell it yourself. hold() leaves a station out.
##
##  * The Gatehouse: its boats come when you are losing a fight and no faction
##    that owes you one is on its way (legacy.gd _rescue()). The first is a
##    rescue ship: while it is with you, tend() closes your hull. patch_up()
##    fills your medpens and gets your crew back on their feet. hark() passes on
##    where something rare lies: one hidden place at a time (finds.gd).
##
##  * The whole line: with all three open, a chain of its own (line_run) brings
##    every ship home in one convoy, yours among them: train(). Afterwards the
##    line carries more, for everybody or for you: run_way().
##
## Save (stores "line"): {earned: credits ever, hauled: units ever, next: when
## the next boat goes, hold: {"<si>": true}, heard: when the last word came,
## tip: {wi, id, kind} or {}, tips: words ever}. What is open is read from the
## story's flags, so there is nothing to get out of step.

## flags: the two endings, the one open to everybody first.
const STATIONS := {
	"works": {"name": "The Works", "system": "abandoned_works", "chain": "line_works", "flags": ["works_public", "works_private"],
		"runs": "Posy Lund", "does": "Mends and upgrades any ship"},
	"trade": {"name": "The Trade House", "system": "free_port", "chain": "line_trade", "flags": ["trade_public", "trade_private"],
		"runs": "Ida Penrose", "does": "Hauls your ore home from any station"},
	"gate": {"name": "The Gatehouse", "system": "narrows", "chain": "line_gate", "flags": ["gate_public", "gate_private"],
		"runs": "Dr. Winifred Sloane", "does": "Help in a fight, healing, word of rare finds"},
}
const COUNT := 3               # stations the line has in all, built or not (Angus, 2026-12-25)
const HAULERS := ["hauler", "freighter", "space train", "transport", "lifter"]     # roles that carry freight
const PER_SHIP := 4.0          # credits a second a hauler of yours earns on the lanes
const RUN_K := 2.0             # times what the side you picked carries, once the full run is in
const RUN := ["run_public", "run_private"]
const TRAIN := 8               # ships in the full run
const TRAIN_MINE := 4          # of them yours, if you have that many haulers
const TRAIN_NEED := 5
const LINE := 6.0              # and what the line's own robots carry, for each open station
const SHIPS_MAX := 8           # haulers that find work, for each open station
const BILLS := {"works": 8.0, "trade": 6.0, "gate": 4.0}     # credits a second from strangers, where they are let in
const HAUL_T := 120.0          # galaxy seconds between two ore boats
const HAUL := 6                # crates one brings home
const HAUL_OWN := 12           # with nobody else's ore in the way
const BOATS := ["vx_ship_kingfisher", "vx_ship_swift", "vx_ship_swift"]     # who comes: the rescue ship first
const BOATS_COOL := [1500.0, 750.0]     # s between two calls: open to all, yours alone
const TEND := 0.02             # share of your hull a second, with the rescue ship beside you
const TEND_TO := 0.8           # and how far it gets you
const HARK_T := [600.0, 1200.0]         # s between two words of a find: strangers bring more of them
const HARK_R := 6              # jumps from your base they come from
const PAY_T := 5.0
const MEND_K := 0.02           # of a ship's price, to make it whole from anywhere
const OWN_K := 0.5             # off an upgrade in a yard that is yours alone

var store_key := "line"
var g
var _t := 0.0

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"earned": 0.0, "hauled": 0, "next": 0.0, "hold": {}, "heard": 0.0, "tip": {}, "tips": 0}

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------ the stations

## Which ending opened it: 0 to everybody, 1 for you alone, -1 still shut.
func way(id: String) -> int:
	var fl: Array = STATIONS[id].flags
	for i in range(fl.size()):
		if g.story.flag(str(fl[i])):
			return i
	return -1

func open(id: String) -> bool:
	return way(id) >= 0

func opened() -> Array:
	return STATIONS.keys().filter(open)

func si_of(id: String) -> int:
	return int(g.db.system_by_key(str(STATIONS[id].system)))

func home_si() -> int:
	return int(g.db.system_of(g.base.base_wi()))

# --------------------------------------------------------------- the lanes

## [[system, system]]: every open station to your home base.
func lanes() -> Array:
	var out: Array = []
	var h := home_si()
	for id in opened():
		var si := si_of(id)
		if si >= 0 and h >= 0 and si != h and not out.has([si, h]):
			out.append([si, h])
	return out

## Changes whenever lanes() does.
func key() -> String:
	var l := lanes()
	return "" if l.is_empty() else str(l)

## Your ships that carry freight, but for the one you fly and those on hire.
func haulers() -> Array:
	return (g.S.hull_owned as Array).map(func(h): return int(h)).filter(func(h):
		var role := str(g.db.hull(h).get("role", "")).to_lower()
		return h != int(g.S.hull_id) and not g.purchases.rentals.is_rented(h) and HAULERS.any(func(w): return role.contains(w)))

## What the line does since its first full run: 0 carries for everybody, 1 for
## you, -1 it has not flown yet.
func run_way() -> int:
	for i in range(RUN.size()):
		if g.story.flag(RUN[i]):
			return i
	return -1

## The ships of the full run, front to back: the biggest haulers you own among
## the line's own freighters.
func train() -> Array:
	var mine := haulers()
	mine.sort_custom(func(a, b): return float(g.db.hull(a).get("price", 0.0)) > float(g.db.hull(b).get("price", 0.0)))
	var out: Array = mine.slice(0, TRAIN_MINE).map(func(h): return "vx_ship_" + str(g.db.hull(h).key))
	while out.size() < TRAIN:
		out.append("vx_unit_freighter")
	return out

## Credits a second the line earns.
func rate() -> float:
	var n := opened().size()
	if n == 0:
		return 0.0
	var w := run_way()
	var r := LINE * n * (RUN_K if w == 0 else 1.0) + PER_SHIP * mini(haulers().size(), SHIPS_MAX * n) * (RUN_K if w == 1 else 1.0)
	for id in BILLS:
		if way(id) == 0:
			r += float(BILLS[id])
	return r

func step(dt: float):
	_t += dt
	if _t < PAY_T:
		return
	var went := _t
	_t = 0.0
	haul()
	hark()
	var r := rate()
	if r > 0.0:
		st().earned = float(st().earned) + g.accounts.deposit(g.base.base_wi(), "line", r * went, r)

# --------------------------------------------------------------- The Works

func _yard_lock(i: int) -> String:
	if not open("works"):
		return "The Works is shut"
	if not (g.S.hull_owned as Array).any(func(h): return int(h) == i):
		return "Not yours"
	if g.purchases.rentals.is_rented(i):
		return "It goes back to the rental yard"
	return ""

func hurt(i: int) -> bool:
	return i != int(g.S.hull_id) and g.damage.st().others.has(str(i))

func mend_cost(i: int) -> float:
	return g.pay.tidy(maxf(200.0, float(g.db.hull(i).price) * MEND_K))

func mend_lock(i: int) -> String:
	var why := _yard_lock(i)
	if why != "":
		return why
	if not hurt(i):
		return "Nothing to mend"
	return "" if float(g.S.credits) >= mend_cost(i) else "Not enough credits"

## Any ship you are not flying, wherever it lies. (The one you fly is mended
## like at every dock.)
func mend(i: int) -> bool:
	if mend_lock(i) != "":
		return false
	g.S.credits = float(g.S.credits) - mend_cost(i)
	g.damage.st().others.erase(str(i))
	return true

## The upgrades a ship can take here: the same marks every station fits
## (core/upgrades.gd), only for any ship you own and not just the one you fly.
func fits(i: int) -> Array:
	return (g.db.data.UP as Array).map(func(u): return str(u.key)).filter(func(k): return g.ups.is_ship(k) and not (k in g.ups.MINING and not g.db.mines(i)))

func fit_cost(i: int, k: String) -> float:
	return roundf(float(g.ups.cost(k, i)) * (OWN_K if way("works") == 1 else 1.0))

func fit_lock(i: int, k: String) -> String:
	var why := _yard_lock(i)
	if why == "":
		why = g.ups.lock(k, i)
	if why != "" or g.industry.can_pay(fit_cost(i, k), g.ups.mats(k, i)):
		return why
	return g.industry.missing_text(fit_cost(i, k), g.ups.mats(k, i))

func fit(i: int, k: String) -> bool:
	if fit_lock(i, k) != "" or not g.industry.pay(fit_cost(i, k), g.ups.mats(k, i)):
		return false
	g.ups.set_level(k, g.ups.level(k, i) + 1, i)
	g.ship.compute()
	return true

# --------------------------------------------------------- The Trade House

## Stations that hold ore of yours: [{place, name, units}].
func ore_at() -> Array:
	var out: Array = []
	for p in g.cbay.places():
		if p == "base":
			continue
		var n := 0
		for l in g.cbay.lots(p):
			n += int(l.units) if str(l.id).begins_with("ore:") else 0
		if n > 0:
			out.append({"place": p, "name": str(g.universe.station_name(int(p))), "units": n})
	return out

func held(place: String) -> bool:
	return bool(st().get("hold", {}).get(place, false))

func hold(place: String, on: bool):
	if not st().has("hold"):
		st()["hold"] = {}
	if on:
		st().hold[place] = true
	else:
		st().hold.erase(place)

func load_cells() -> int:
	return HAUL_OWN if way("trade") == 1 else HAUL

## Ore on its way home with the line: units.
func on_way() -> int:
	var n := 0
	for s in g.cbay.inbound("base"):
		if s.get("line", false):
			for k in s.items:
				n += int(s.items[k])
	return n

## One boat, for the station with the most ore waiting. Returns units taken.
func haul() -> int:
	if not open("trade") or g.cbay.now() < float(st().get("next", 0.0)):
		return 0
	var all := ore_at().filter(func(o): return not held(o.place) and g.cbay.jumps(o.place, "base") >= 0)
	all.sort_custom(func(a, b): return a.units > b.units)
	for o in all:
		var n := 0
		var it: Dictionary = g.cbay.items(o.place)
		var free: int = load_cells()
		for k in it.keys():
			if not str(k).begins_with("ore:") or free <= 0:
				continue
			var m := mini(int(it[k]), mini(free * g.cbay.unit(), g.cbay.room("base", k)))
			if m <= 0:
				continue
			it[k] = int(it[k]) - m
			if int(it[k]) <= 0:
				it.erase(k)
			# at once, so the next lot sees the room it has taken
			(g.cbay.st().ship as Array).append({"from": o.place, "to": "base", "items": {k: m}, "eta": g.cbay.now() + g.cbay.eta(o.place, "base"), "line": true})
			free -= g.cbay.cells_for(m)
			n += m
		if n > 0:
			st()["next"] = g.cbay.now() + HAUL_T
			st()["hauled"] = int(st().get("hauled", 0)) + n
			return n
	return 0

# ---------------------------------------------------------- The Gatehouse

## How many of its boats come: two, or three when they are yours alone.
func boats() -> int:
	return 2 + maxi(0, way("gate"))

func boats_cool() -> float:
	return float(BOATS_COOL[maxi(0, way("gate"))])

func boats_ready() -> bool:
	return open("gate") and boats_wait() <= 0.0

## Seconds until they can come again.
func boats_wait() -> float:
	return maxf(0.0, float(g.legacy.st().aid.get("line", -INF)) + boats_cool() - g.legacy.now())

## The rescue ship is with you: it closes your hull, as far as a yard is not needed.
func tend(dt: float):
	if g.combat.flag_down() or g.damage.spread.crit() > 0.0:
		return
	var top: float = minf(g.damage.hull_cap(), g.combat.flag_max() * TEND_TO)
	var hp: float = g.combat.flag_hp()
	if hp >= top:
		return
	g.S.flag_hp = minf(top, hp + g.combat.flag_max() * TEND * dt)
	if not g.smoke:
		for k in range(3):
			var a := randf() * TAU
			g.abfx.spark((g.S.player as Vector2) + Vector2.from_angle(a) * randf_range(6.0, 20.0), Vector2.from_angle(a) * 14.0, 0.6, Color("#8fe07a"))

## People of yours who are still hurt.
func hurt_crew() -> Array:
	return g.crew.list().filter(func(c): return float(c.hurt) > 0.0 and (c.pod as Dictionary).is_empty())

func patch_lock() -> String:
	if not open("gate"):
		return "The Gatehouse is shut"
	if int(g.personal.st().medpens) >= int(g.personal.MEDPEN_MAX) and hurt_crew().is_empty():
		return "Nobody needs it"
	return ""

## At the hospital: free, as often as you like.
func patch_up() -> bool:
	if patch_lock() != "":
		return false
	g.personal.st().medpens = maxi(int(g.personal.st().medpens), int(g.personal.MEDPEN_MAX))
	for c in hurt_crew():
		c.hurt = 0.0
	return true

## The find they told you of, while it is still there: {wi, id, kind, p} or {}.
func tip() -> Dictionary:
	var q: Dictionary = st().get("tip", {})
	if q.is_empty():
		return {}
	for p in g.discoveries.open(int(q.wi)):
		if int(p.id) == int(q.id):
			return q.merged({"p": p.p})
	return {}

func hark_wait() -> float:
	return maxf(0.0, float(st().get("heard", 0.0)) + float(HARK_T[maxi(0, way("gate"))]) - g.legacy.now())

## Hidden places nobody has shown you yet, nearest to your base: [{wi, id, kind, far}].
func unheard() -> Array:
	var out: Array = []
	var h := home_si()
	for si in range(g.db.systems.size()):
		if not g.progress.system_open(si):
			continue
		var far: int = 0 if si == h else g.galaxy.hops(h, si)
		if far < 0 or far > HARK_R:
			continue
		for wi in g.galaxy.planets_of(si):
			if int(wi) >= g.S.worlds.size():
				continue
			for p in g.discoveries.open(int(wi)):
				if not g.finds.place_seen(int(wi), p):
					out.append({"wi": int(wi), "id": int(p.id), "kind": str(p.kind), "far": far})
	out.sort_custom(func(a, b): return a.far < b.far)
	return out

## One word at a time: the next comes when that one is fetched and its time is up.
func hark() -> bool:
	if not open("gate") or not tip().is_empty() or hark_wait() > 0.0:
		return false
	st()["heard"] = g.legacy.now()
	var all := unheard()
	if all.is_empty():
		return false
	var q: Dictionary = all[0]
	g.intel.learn("place", g.finds.place_key(int(q.wi), int(q.id)), g.db.system_of(int(q.wi)), "the Gatehouse", {"wi": q.wi, "id": q.id, "kind": q.kind})
	st()["tip"] = {"wi": q.wi, "id": q.id, "kind": q.kind}
	st()["tips"] = int(st().get("tips", 0)) + 1
	g.comms.say(str(STATIONS.gate.runs), "THE GATEHOUSE", "Somebody on my table talks in their sleep. %s off %s. It's on your chart. Go before they remember telling me." % [tip_name(q), str(g.db.planets[int(q.wi)].name)], g.yards.COL)
	return true

func tip_name(q: Dictionary) -> String:
	return str(g.discoveries.KINDS[str(q.kind)].name)
