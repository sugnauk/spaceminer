extends RefCounted
## Contraband (rework milestone 4). Pirate gangs run drug labs in
## their hideouts and fly product through the frontier. Beat them, take the
## goods, and try to sell them where nobody asks questions.
##
##  * Goods: Starsalt (stimulant crystals), Driftmoss (narcotic spores),
##    Burnrush (combat stims) and Vharr spawnglass (alien biotech). Cindrite,
##    the restricted ore, belongs to plots (milestone 6) but sells here too.
##  * Sources: a cleared pirate hideout leaves its lab stash; a cleared
##    Vharr nest leaves spawnglass; pirate ships sometimes drop crates.
##    Fly over a stash or crate to load it.
##  * Holds: a smuggler's hold (open: scans see it) and a shielded
##    compartment you buy at a station (scans miss it, except a deep scan).
##    Smuggler hulls (the Ghostrunner, "hidden" in HULLS) also have a hidden
##    hold no scan ever sees, deep scans included. It fills first.
##  * Low-signature hulls ("stealth": Wraith, Eclipse, Ghostrunner) are only
##    scanned from closer in (pilot.signature()).
##  * Police scans: checkpoints and police ships scan you in lawful space;
##    customs cutters fly a beat at the gates (flight/watch.gd). Nothing is rolled: keep out of
##    their range. Only the Vharr search every ship. Found goods are confiscated and reported.
##    Flying off before a scan finishes is evading (a crime of its own).
##    Task 6.5: with anything banned aboard, the scan opens with a hail
##    (smuggling.gd): declare, bribe or stay quiet.
##  * Black markets: stations in the Outer Rim buy everything. Prices drop as
##    you sell into one market and recover over time. Each pays its own
##    price; crew bosses, city dealers and buying: black_trade.gd.
##
## State: S.contraband (store). Crates and stashes in space are runtime.
## S.contraband.ghost holds the goods in the hidden hold, {goods key: units}.
##
## Hidden hold API (for the cargo hold and ship screens):
##   hidden_hold_cap() -> int    cells in the current hull's hidden hold (0 = none)
##   hidden_hold_used() -> int   units stored there
##   hidden_hold_room() -> int   cells free
## Goods stay in the hidden hold when you change ships, but a hull without
## one can't hide them: scans then treat them as open cargo.

var g
var store_key := "contraband"

## Street prices for the starter (v0.26: raised about 40% so smuggling's
## risk pays at least as well as other careers); payscale.found_mult raises
## them with the ship you fly.
const GOODS := {
	"starsalt": {"name": "Starsalt", "price": 320.0, "col": Color("#e8f4ff"), "desc": "Stimulant crystals cooked in pirate labs."},
	"driftmoss": {"name": "Driftmoss", "price": 230.0, "col": Color("#8fe07a"), "desc": "Narcotic spores grown on hulls in the dark."},
	"burnrush": {"name": "Burnrush", "price": 480.0, "col": Color("#ff7a3a"), "desc": "Combat stims. Banned in every Concord system."},
	"spawnglass": {"name": "Vharr spawnglass", "price": 1250.0, "col": Color("#c08cff"), "desc": "Living alien glass. Researchers and cults pay well."},
	"cindrite": {"name": "Cindrite", "price": 650.0, "col": Color("#ff4a6a"), "desc": "Restricted ore: unstable, and illegal to mine or carry."},
}
const HOLD := 40                  # the least any ship can carry in the open, units
const COMPARTMENT := [0, 10, 25, 50]
const COMPARTMENT_PRICE := [0.0, 6000.0, 18000.0, 45000.0]
const SCAN_TIME := 3.0
const SCAN_RANGE := 380.0
const EVADE_RANGE := 750.0
const DEEP_SCAN := 0.15           # chance a core-space scan finds the compartment
const HEAVY := 20                 # units found that count as trafficking
const PICKUP := 60.0
const PRICE_FLOOR := 0.05        # what a flooded market still pays: past that, a crew's boss pays more (black_trade.gd)
const FULL := 60.0              # units of a good that flood a market

var rng := RandomNumberGenerator.new()
var crates: Array = []            # [{wi, p, goods {k: n}}]
var scan_t := -1.0                # running scan countdown
var scan_from := Vector2.ZERO
var scan_by := ""
var tick := 0.0
var dock_scanned := false

func _init(game):
	g = game
	rng.seed = 4321

func connect_bus():
	g.bus.contract.connect(_on_contract)
	g.bus.ship_destroyed.connect(_on_destroyed)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"hold": {}, "hidden": {}, "ghost": {}, "compartment": 0, "sold": {}, "earned": 0.0, "confiscated": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------------ holds

func count(where := "hold") -> int:
	var n := 0
	for k in st()[where]:
		n += int(st()[where][k])
	return n

func total() -> int:
	return count("hold") + count("hidden") + count("ghost")

## Hidden hold (smuggler hulls): see the API note at the top.
## Shares the hull's hidden cells with ore and goods hidden via g.hold.
func hidden_hold_cap() -> int:
	var cells := int(g.db.hull(int(g.S.hull_id)).get("hidden", 0))
	if g.get("hold") == null:
		return cells
	return maxi(0, cells * int(g.ship.CELL_UNITS) - g.hold.own_hidden_units())

func hidden_hold_used() -> int:
	return count("ghost")

func hidden_hold_room() -> int:
	return maxi(0, hidden_hold_cap() - hidden_hold_used())

## Units of open hold left for contraband: as much as the ship's hold takes, like
## ore and freight, so a hauler carries off what a fighter leaves.
func open_room() -> int:
	return maxi(0, maxi(HOLD, int(g.ship.st.get("cap", HOLD))) - count("hold"))

func compartment_cap() -> int:
	return int(COMPARTMENT[clampi(int(st().compartment), 0, COMPARTMENT.size() - 1)]) + (g.auctions.secret_hold() if g.get("auctions") != null else 0)

## Load goods: the hidden hold fills first, then the shielded compartment,
## the rest goes in the open hold. Returns what fitted.
func add(k: String, n: int) -> int:
	var s := st()
	var put := 0
	var gh := mini(n, hidden_hold_room())
	if gh > 0:
		s.ghost[k] = int(s.ghost.get(k, 0)) + gh
		put += gh
		n -= gh
	var room_h := compartment_cap() - count("hidden")
	var a := mini(n, maxi(0, room_h))
	if a > 0:
		s.hidden[k] = int(s.hidden.get(k, 0)) + a
		put += a
	var b := mini(n - a, open_room())
	if b > 0:
		s.hold[k] = int(s.hold.get(k, 0)) + b
		put += b
	return put

func buy_compartment() -> bool:
	var lvl := int(st().compartment) + 1
	if lvl >= COMPARTMENT.size():
		return false
	var price: float = COMPARTMENT_PRICE[lvl]
	if float(g.S.credits) < price:
		return false
	g.S.credits = float(g.S.credits) - price
	st().compartment = lvl
	g.notify("Shielded compartment fitted: %d units hidden from scans" % compartment_cap(), Color("#8fe07a"))
	return true

# ---------------------------------------------------------------- sources

func drop(wi: int, p: Vector2, goods: Dictionary):
	crates.append({"wi": wi, "p": p, "goods": goods})

func _on_contract(info: Dictionary):
	if str(info.get("kind", "")) != "site" or str(info.get("state", "")) != "done":
		return
	var site: Dictionary = g.universe.site(str(info.get("id", "")))
	if site.is_empty():
		return
	if str(site.kind) == "hideout":
		var k: String = ["starsalt", "driftmoss", "burnrush"][rng.randi() % 3]
		drop(int(site.wi), site.p, {k: rng.randi_range(20, 45)})
		g.notify("The lab's stash is unguarded: fly over it to load it", Color("#ffd27a"))
	elif str(site.kind) == "nest":
		drop(int(site.wi), site.p, {"spawnglass": rng.randi_range(2, 4)})
		g.notify("Spawnglass is growing in the dead nest", Color("#c08cff"))

func _on_destroyed(info: Dictionary):
	if str(info.get("crew", "")) != "pirate" or info.get("looted", false):
		return
	var cls := str(info.get("cls", ""))
	if cls == "pdturret" or rng.randf() > 0.35:
		return
	var k: String = ["starsalt", "driftmoss", "burnrush"][rng.randi() % 3]
	drop(int(info.get("wi", g.S.current)), info.get("p", Vector2.ZERO), {k: rng.randi_range(2, 10)})

func pickup(wi: int):
	for c in crates.duplicate():
		if int(c.wi) != wi or (g.S.player as Vector2).distance_to(c.p) > PICKUP:
			continue
		var got := 0
		var left := {}
		for k in c.goods:
			var n := int(c.goods[k])
			var a := add(k, n)
			got += a
			if a < n:
				left[k] = n - a
		if got > 0:
			g.notify("Loaded %d units of contraband" % got, Color("#ffd27a"))
		if left.is_empty():
			g.ffx.taken("vx_sf_case_" + str(c.goods.keys()[0]), c.p)
			crates.erase(c)
		else:
			c.goods = left
			if got == 0:
				g.notify("No room in your hold", Color("#ff8a4a"))

# ------------------------------------------------------------------ scans

func scanner_near() -> Dictionary:
	var wi := int(g.S.current)
	var si: int = g.db.system_of(wi)
	if not g.universe.lawful(si) or _free_port(wi):
		return {}
	var r := scan_range()
	for s in g.universe.sites(wi):
		if str(s.kind) == "checkpoint" and (g.S.player as Vector2).distance_to(s.p) < r:
			return {"p": s.p, "by": "checkpoint"}
	for o in g.S.worlds[wi].get("warships", []):
		if o.get("police", false) and not o.has("react") and o.p.distance_to(g.S.player) < r:      # (react: busy helping you)
			return {"p": o.p, "by": "police"}
	# patrols flying their route around the station (traffic.gd)
	if g.get("traffic") != null:
		var pt: Dictionary = g.traffic.police_near(g.S.player, r)
		if not pt.is_empty():
			return {"p": pt.p, "by": "police"}
	# customs cutters on their beat in front of the gates (flight/watch.gd)
	return g.watch.near(wi, g.S.player, r)

## How close a scanner must be: shorter for low-signature hulls.
func scan_range() -> float:
	var sig: float = g.pilot.signature() if g.get("pilot") != null else 1.0
	return SCAN_RANGE * sig * g.watch.load_mult() * (g.rfx.detect_mult() if g.get("rfx") != null else 1.0)

func start_scan(from: Vector2, by: String):
	scan_t = SCAN_TIME
	scan_from = from
	scan_by = by
	# task 6.5: carrying something banned here, they hail you first
	# (declare, bribe or stay quiet); the countdown waits for your answer
	if g.get("smuggling") != null and g.smuggling.open_hail(by, g.db.system_of(int(g.S.current)), "scan"):
		return

## smuggling.gd: how the hail before this scan was answered.
func hail_done(r: String):
	if scan_t < 0.0:
		return
	match r:
		"declared", "bribed":
			scan_t = -1.0
		"refused":
			resolve_scan()

## Run the scan now: what it finds is confiscated and reported.
func resolve_scan() -> Dictionary:
	scan_t = -1.0
	var s := st()
	var wi := int(g.S.current)
	var si: int = g.db.system_of(wi)
	var found := {}
	# galaxy 6.1: only goods this system's authority bans are taken
	_take_illegal(s.hold, found, si)
	# goods left in a hidden hold this hull doesn't have are in plain sight
	if hidden_hold_cap() <= 0:
		for k in s.ghost:
			s.hold[k] = int(s.hold.get(k, 0)) + int(s.ghost[k])
		s.ghost = {}
		_take_illegal(s.hold, found, si)
	var deep: bool = g.universe.security(si) == "core" and rng.randf() < DEEP_SCAN
	if deep:
		_take_illegal(s.hidden, found, si)
	var n := 0
	for k in found:
		n += int(found[k])
	g.bus.emit_event("scanned", {"by": scan_by, "wi": wi, "found": found})
	if n > 0:
		s.confiscated = int(s.confiscated) + n
		g.law.tell({"id": "seized", "icon": "scan", "col": Color("#ff5468"), "cap": "Scan complete", "title": "%d unit%s seized" % [n, "" if n == 1 else "s"],
			"body": "A deep scan found your hidden cargo." if deep else "They found banned cargo in your hold.", "goods": found, "alarm": true, "secs": 5.0})
		g.law.report("contraband_heavy" if n >= HEAVY else "contraband", wi, g.S.player, {"witnessed": true, "amount": n, "by": "the scan"})
	elif g.highs.in_blood() and g.authority.penalty("high", si) != []:
		g.law.report("high", wi, g.S.player, {"witnessed": true, "by": "the scan"})      # it reads you too
	else:
		var missed := illegal_total(si)
		g.law.tell({"id": "clear", "icon": "scan", "col": Color("#7fe3b4"), "cap": "Scan complete", "title": "All clear",
			"body": "They missed the %d unit%s you have hidden." % [missed, "" if missed == 1 else "s"] if missed > 0 else "Nothing banned aboard. You are free to go.", "secs": 3.0})
	return found

## Move the goods banned in system si out of a hold into found.
func _take_illegal(from: Dictionary, found: Dictionary, si: int):
	for k in from.keys():
		if illegal_here(k, si):
			found[k] = int(found.get(k, 0)) + int(from[k])
			from.erase(k)

## Is this good banned in system si (galaxy 6.1: by its authority)?
func illegal_here(k: String, si := -1) -> bool:
	if si < 0:
		si = g.db.system_of(int(g.S.current))
	if g.get("authority") == null:
		return true
	return g.authority.illegal_good(k, si)

## Units you carry that are banned in system si (any hold).
func illegal_total(si := -1) -> int:
	var n := 0
	for where in ["hold", "hidden", "ghost"]:
		for k in st()[where]:
			if illegal_here(k, si):
				n += int(st()[where][k])
	return n

func step_scan(dt: float, docked: bool):
	if scan_t >= 0.0:
		scan_t -= dt
		if (g.S.player as Vector2).distance_to(scan_from) > EVADE_RANGE and scan_by != "customs":
			scan_t = -1.0
			if illegal_total() > 0:
				g.law.report("evade_scan", -1, Vector2.INF, {"witnessed": true})
			return
		if g.get("smuggling") != null and g.smuggling.hailing("scan"):
			scan_t += dt      # the countdown waits for your answer
			return
		if scan_t <= 0.0:
			resolve_scan()
		return
	# only the Vharr go through every ship that docks. Elsewhere it is the
	# patrols and cutters outside that have to catch you
	var public := public_dock()
	if docked or public:
		if public and not dock_scanned:
			dock_scanned = true
			if g.authority.key_of(g.db.system_of(int(g.S.current))) == "swarm":
				start_scan(g.S.player, "customs")
	else:
		dock_scanned = false
		var sc := scanner_near()
		# you are only scanned once per approach
		if not sc.is_empty() and not g.law.in_prison():
			if rng.randf() < g.bonds.deeds.scan_k():      # else they wave you on
				start_scan(sc.p, str(sc.by))
			scan_cool = 60.0

var scan_cool := 0.0

## Docked at a public exchange (not your home base or its pads).
func public_dock() -> bool:
	var ex = g.get("exchange")
	return ex != null and ex.inside() and not bool(ex.last_home)

# ----------------------------------------------------------- black market

func black_market() -> bool:
	if g.dens.aboard() != "":
		return true      # a criminal base buys whatever you have
	# v0.26: a Hostile owner (reputation.gd) won't fence for you
	if g.get("reputation") != null and g.reputation.refusal() != "":
		return false
	if _free_port(int(g.S.current)) and g.fuel.at_station():
		return true      # your own lawless free port (colonies.gd)
	if g.db.system_of(int(g.S.current)) == g.universe.outlaw_si() and g.universe.has_station(int(g.S.current)) and g.fuel.at_station():
		return true      # Gallows Rock's system always has a fence
	return g.universe.security(g.db.system_of(int(g.S.current))) == "outer" and g.universe.has_station(int(g.S.current)) and g.fuel.at_station()

func _free_port(wi: int) -> bool:
	return g.get("colonies") != null and g.colonies.lawless(wi)

## What a unit fetches at the market you are at, after `more` others.
func price(k: String, more := 0) -> float:
	return price_in(int(g.db.system_of(int(g.S.current))), k, more, g.dens.price_k(k))

## The same at the market of system si.
func price_in(si: int, k: String, more := 0, den_k := 1.0) -> float:
	var sold := float(st().sold.get(str(si), {}).get(k, 0.0)) + more
	var om: float = g.orgs.sell_mult(si, "fence") if g.get("orgs") != null else 1.0
	return roundf(float(GOODS[k].price) * clampf(1.0 - sold / FULL, PRICE_FLOOR, 1.0) * g.pay.found_mult() * om * g.btrade.place_k(si, k) * den_k)

## n units went into the market you are at.
func flood(k: String, n: int):
	var m: Dictionary = st().sold.get_or_add(str(g.db.system_of(int(g.S.current))), {})
	m[k] = float(m.get(k, 0.0)) + n

func sale_value() -> float:
	var v := 0.0
	for k in GOODS:
		v += g.btrade.quote(k, sale_units_of(k))
	return v

## What "sell everything" takes of one kind: nothing you're keeping.
func sale_units_of(k: String) -> int:
	return 0 if g.loadout.kept("illicit:" + k) else g.btrade.spare(k)

func sale_units() -> int:
	var n := 0
	for k in GOODS:
		n += sale_units_of(k)
	return n

## Sell one kind of contraband from the open hold at a fence (the cargo
## screen's Sell tab, cargo_bay.gd sell()). Returns credits.
func sell_key(k: String) -> float:
	if not black_market():
		return 0.0
	var s := st()
	var n := int(s.hold.get(k, 0))
	if n <= 0:
		return 0.0
	var si := str(g.db.system_of(int(g.S.current)))
	if not s.sold.has(si):
		s.sold[si] = {}
	var got := 0.0
	for i in range(n):
		got += price(k)
		s.sold[si][k] = float(s.sold[si].get(k, 0.0)) + 1.0
	s.hold.erase(k)
	g.earn(got)
	s.earned = float(s.earned) + got
	g.bus.emit_event("cargo_sold", {"wi": int(g.S.current), "station": si, "res": k, "amount": n, "credits": got, "illegal": true})
	if not g.smoke:
		g.notify("Fenced %d %s: +₢%s" % [n, str(GOODS[k].name), g.fmt(got)], Color("#ffd27a"))
	return got

## Sell everything of yours at a black market (never a run's load).
func sell_all() -> float:
	var got := 0.0
	for k in GOODS:
		got += g.btrade.sell(k, sale_units_of(k))
	if got > 0.0:
		g.notify("Fenced the goods: +₢%s" % g.fmt(got), Color("#ffd27a"))
	return got

func step(dt: float, docked: bool):
	scan_cool = maxf(0.0, scan_cool - dt)
	tick += dt
	if tick >= 0.25:
		pickup(int(g.S.current))
		tick = 0.0
	if scan_t >= 0.0 or scan_cool <= 0.0 or docked:
		step_scan(dt, docked)
	# markets recover about one unit a minute
	for si in st().sold:
		for k in st().sold[si]:
			st().sold[si][k] = maxf(0.0, float(st().sold[si][k]) - dt / 60.0)

func draw(dr, wi: int):
	for c in crates:
		if int(c.wi) != wi or not dr.visible(c.p, 40):
			continue
		var k: String = c.goods.keys()[0]
		var col: Color = GOODS[k].col
		if g.ffx.near():
			continue
		dr.ci.draw_rect(Rect2(c.p - Vector2(6, 6), Vector2(12, 12)), Color(col, 0.85))
		dr.ci.draw_rect(Rect2(c.p - Vector2(9, 9), Vector2(18, 18)), Color(col, 0.4 + 0.3 * sin(g.time * 4.0)), false, 1.5)
	if scan_t >= 0.0 and not g.ffx.on():
		var r := lerpf(10.0, 60.0, 1.0 - scan_t / SCAN_TIME)
		dr.ci.draw_arc(g.S.player, r, 0, TAU, 24, Color(0.5, 0.85, 1.0, 0.7), 1.5 / maxf(0.25, g.zoom))

func hud_text() -> String:
	var t := total()
	if t <= 0:
		return ""
	return "CONTRABAND %d (%d hidden)" % [t, count("hidden") + count("ghost")]
