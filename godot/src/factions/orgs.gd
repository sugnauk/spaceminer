extends RefCounted
## Reputation with organisations (galaxy redesign task 6.6): standing with
## groups below faction level, each its own score. Authorities (Concord
## Customs, the Free-port Charter Board, the Toll Line Wardens), guilds
## (Prospectors' Union, Wreckwrights), settlements (Free Colonies Compact,
## Gulf Settlers' Pact) and syndicates (Lantern Syndicate, Cinder Hand) are
## data: content.json ORGS from tools/content_law.py.
##
## Not a morality score: each organisation moves only on what it cares about
## (`earns`, `minds` in the data). Running Lantern Syndicate cargo raises the
## Lantern Syndicate and nobody else; the Concord thinks less of you only
## when its people witness a crime (law.gd -> reputation.on_crime ->
## on_crime here, and the faction loss in reputation.gd).
##
## Ranks are reputation.gd's six (Hostile .. Honoured) on a points scale of
## their own (STEPS). What a rank does, wherever the organisation works
## (its docks plus its reach):
##  * docking: Hostile, its docks refuse you clearance (interact.gd)
##  * prices: the trades in its `trade` list (shops, fuel, toll, sell,
##    fence) get BUY / SELL by rank
##  * contracts: work it posts (cargo hauls from its docks, its fixers'
##    smuggling runs) pays PAY by rank; Hostile, it posts none
##  * access: perks from the data at a rank (fast_lane: fewer customs scans,
##    queue_skip: front of its gate queues, inner_circle: harder runs)
##
## State: S.orgs (store): rep points per organisation and a change log.

var g
var store_key := "orgs"

const STEPS := [-300.0, -100.0, 100.0, 300.0, 600.0]
const RANGE := [-600.0, 900.0]
## Price multipliers by rank (Hostile .. Honoured): what you pay, what you get.
const BUY := [1.25, 1.10, 1.0, 0.95, 0.90, 0.85]
const SELL := [0.80, 0.90, 1.0, 1.05, 1.10, 1.15]
const PAY := [0.0, 0.90, 1.0, 1.05, 1.10, 1.15]
## Customs scan chance by fast_lane perk rank reached (Trusted, Honoured).
const FAST_LANE := {3: 0.75, 4: 0.5, 5: 0.5}
## Points each event is worth (see `earns` in content_law.py).
const GAIN := {"haul": 20.0, "run": 30.0, "fence": 2.0, "sell": 4.0, "bounty": 20.0, "rescue": 25.0,
	"salvage": 15.0, "plot": 15.0, "back_room": 25.0, "declare": 15.0, "fines": 10.0}
const FENCE_MAX := 30.0        # one fence sale counts at most this much
const SELL_MIN := 5            # units in a sale before a guild notices it
const FAIL_LOSS := 25.0        # failing work it posted
const CRIME_FINE := 15.0       # a witnessed fine-level crime where it works
const CRIME_LEVEL := 40.0      # per wanted level the crime adds
const RUN_LOST := 40.0         # losing a load its fixers gave you
const DECLARED := 60.0         # handing its load to customs

func _init(game):
	g = game

func connect_bus():
	g.bus.contract.connect(_on_contract)
	g.bus.cargo_sold.connect(_on_sold)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"rep": {}, "log": []}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------------- data

func defs() -> Dictionary:
	return g.db.data.get("ORGS", {})

func keys() -> Array:
	return defs().keys()

func def(k: String) -> Dictionary:
	return defs().get(k, {})

func known(k: String) -> bool:
	return defs().has(k)

func name_of(k: String) -> String:
	return str(def(k).get("name", k))

func kind_of(k: String) -> String:
	return str(def(k).get("kind", ""))

func _sis(list) -> Array:
	var out: Array = []
	for key in list:
		var si: int = g.db.system_by_key(str(key))
		if si >= 0:
			out.append(si)
	return out

## Systems where it runs the dock.
func docks(k: String) -> Array:
	return _sis(def(k).get("docks", []))

## Every system where it works (docks, then reach).
func systems(k: String) -> Array:
	return _sis(def(k).get("docks", [])) + _sis(def(k).get("reach", []))

## Organisations that work in system si (read-only: the list is kept, since the
## gates' customs cutters ask this several times a frame).
func present(si: int) -> Array:
	if not is_same(_at_defs, defs()) or _at_galaxy != Vector2i(g.db.galaxy_seed, g.db.systems.size()):
		_at_defs = defs()
		_at_galaxy = Vector2i(g.db.galaxy_seed, g.db.systems.size())
		_at = {}
		for k in keys():
			for s in systems(k):
				var l: Array = _at.get_or_add(s, [])
				if not k in l:
					l.append(k)
	return _at.get(si, [])

var _at := {}                  # system -> who works there
var _at_defs = null            # and what that was worked out from
var _at_galaxy := Vector2i(-1, -1)

## The organisation that runs the station dock in system si ("" for none).
func dock_org(si: int) -> String:
	for k in keys():
		if docks(k).has(si):
			return k
	return ""

func trades(k: String, what: String) -> bool:
	return (def(k).get("trade", []) as Array).has(what)

func earns(k: String, what: String) -> bool:
	return (def(k).get("earns", []) as Array).has(what)

func minds(k: String, what: String) -> bool:
	return (def(k).get("minds", []) as Array).has(what)

## The organisation a smuggler contact works for.
func org_of_contact(c: String) -> String:
	return str(g.db.data.get("CONTACTS", {}).get(c, {}).get("org", ""))

# ------------------------------------------------------------------ ranks

func value(k: String) -> float:
	return float(st().rep.get(k, 0.0))

func rank(k: String) -> int:
	var v := value(k)
	var r := 0
	for i in range(STEPS.size()):
		if v >= float(STEPS[i]) - 0.0001:
			r = i + 1
	return r

func rank_name(k: String) -> String:
	var kin: String = g.kith.race_of(k)
	return g.reputation.RANKS[rank(k)] if kin == "" else g.kith.rank_name(kin)

func hostile(k: String) -> bool:
	return known(k) and rank(k) == 0

func progress(k: String) -> float:
	var r := rank(k)
	var lo: float = float(RANGE[0]) if r == 0 else float(STEPS[r - 1])
	var hi: float = float(RANGE[1]) if r >= STEPS.size() else float(STEPS[r])
	return clampf((value(k) - lo) / maxf(1.0, hi - lo), 0.0, 1.0)

func next_text(k: String) -> String:
	if g.kith.race_of(k) != "":
		return g.kith.next_text(g.kith.race_of(k))
	var r := rank(k)
	if r >= STEPS.size():
		return "Top rank"
	return "%d to %s" % [ceili(float(STEPS[r]) - value(k)), g.reputation.RANKS[r + 1]]

## Move an organisation's standing by `pts`. Returns the points moved.
func change(k: String, pts: float, why := "") -> float:
	if not known(k) or pts == 0.0:
		return 0.0
	var before := rank(k)
	var v := value(k)
	var nv := clampf(v + pts, float(RANGE[0]), minf(float(RANGE[1]), g.kith.cap(k)))
	if nv == v:
		return 0.0
	st().rep[k] = nv
	if why != "":
		var lg: Array = st().log
		lg.append({"key": k, "d": roundf(nv - v), "why": why, "t": float(g.S.play_time)})
		if lg.size() > 20:
			lg.pop_front()
	var after := rank(k)
	if after != before and why != "" and not g.smoke:
		g.notify("%s: you are now %s (%s)" % [name_of(k), rank_name(k), why], Color("#c79bff") if after > before else Color("#ff8a4a"))
	return nv - v

## Everyone in system si who `earns` this event gains (once each).
func _earn(si: int, what: String, why: String, pts := -1.0, only := ""):
	for k in present(si):
		if only != "" and k != only:
			continue
		if earns(k, what):
			change(k, float(GAIN[what]) if pts < 0.0 else pts, why)

# ---------------------------------------------------------------- effects

## Why the dock in system si refuses you ("" when it clears you).
func dock_refusal(si: int) -> String:
	var k := dock_org(si)
	if k != "" and hostile(k):
		return "Docking refused: the %s won't clear you (Hostile)" % name_of(k)
	return ""

## What you pay for a trade in system si (1.0 when nobody there trades it).
func buy_mult(si: int, what: String) -> float:
	var m := 1.0
	for k in present(si):
		if trades(k, what):
			m *= float(BUY[rank(k)])
	return m

## What you are paid for a trade in system si.
func sell_mult(si: int, what: String) -> float:
	var m := 1.0
	for k in present(si):
		if trades(k, what):
			m *= float(SELL[rank(k)])
	return m

## Station shop discount from the organisations that trade there (0..1).
func shop_discount(si: int) -> float:
	return maxf(0.0, 1.0 - buy_mult(si, "shops"))

## Pay multiplier on work an organisation posts.
func pay_mult(k: String) -> float:
	return float(PAY[rank(k)]) if known(k) else 1.0

## Has the organisation opened this perk to you?
func perk(k: String, what: String) -> bool:
	return perk_rank(k, what) > 0

## The rank at which you hold a perk (0 = not held).
func perk_rank(k: String, what: String) -> int:
	var best := 0
	var r := rank(k)
	for a in def(k).get("access", []):
		if str(a[1]) == what and r >= int(a[0]):
			best = maxi(best, int(a[0]))
	return best

## Customs scan chance multiplier in system si (fast_lane).
func scan_mult(si: int) -> float:
	var m := 1.0
	for k in present(si):
		var pr := perk_rank(k, "fast_lane")
		if pr > 0:
			m = minf(m, float(FAST_LANE.get(pr, 1.0)))
	return m

## Waved past the freighter queue at gates in system si (queue_skip).
func queue_skip(si: int) -> bool:
	for k in present(si):
		if perk(k, "queue_skip"):
			return true
	return false

## Extra run tiers a smuggler contact offers (inner_circle).
func tier_bonus(contact: String) -> int:
	var k := org_of_contact(contact)
	return 1 if k != "" and perk(k, "inner_circle") else 0

## Who posts a cargo board offer: the contact's organisation for a run,
## else the organisation running the dock it is posted at.
func poster(o: Dictionary, si: int) -> String:
	if o.has("contact"):
		return org_of_contact(str(o.contact))
	var k := dock_org(si)
	return k if k != "" and earns(k, "haul") else ""

## merchant.offers: tag new offers with their organisation, scale their pay
## by its view of you, and drop work from organisations that are Hostile.
func tag_offers(list: Array, si: int):
	for o in list.duplicate():
		if o.has("org"):
			continue
		var k := poster(o, si)
		o.org = k
		if k == "":
			continue
		if hostile(k):
			list.erase(o)
			continue
		o.pay = roundf(float(o.pay) * pay_mult(k))

# ----------------------------------------------------------------- events

## Contract events (bus.contract).
func _on_contract(info: Dictionary):
	var state := str(info.get("state", ""))
	if state != "done" and state != "failed":
		return
	var si: int = g.db.system_of(int(info.wi)) if info.has("wi") else g.db.system_of(int(g.S.current))
	var kind := str(info.get("kind", ""))
	var org := str(info.get("org", ""))
	if kind == "haul" and org != "":
		var run := info.has("contact") and str(info.contact) != ""
		if state == "failed":
			change(org, -(RUN_LOST if run and minds(org, "betrayal") else FAIL_LOSS), "lost run" if run else "haul failed")
		elif earns(org, "run" if run else "haul"):
			change(org, float(GAIN["run" if run else "haul"]), "smuggling run" if run else "cargo haul")
		return
	if state != "done":
		return
	match kind:
		"escort", "bounty", "site":
			_earn(si, "bounty", kind if kind != "site" else "site cleared")
		"rescue":
			_earn(si, "rescue", "rescue")
		"plot":
			_earn(si, "plot", "plot contract")
		"ground":
			if bool(info.get("illegal", false)):
				_earn(si, "back_room", "back-room job")
			else:
				_earn(si, "bounty", "on-foot contract")

## A board mission done (reputation.on_board_mission).
func on_board(o: Dictionary, si: int):
	match str(o.get("kind", "")):
		"salvage":
			_earn(si, "salvage", "salvage contract")
		"jumpers", "bounty":
			_earn(si, "bounty", "bounty contract")
		"extract", "prospect":
			_earn(si, "plot", "mining contract")

## Cargo sold (bus.cargo_sold): guilds notice steady trade at their docks,
## syndicates notice what you fence.
func _on_sold(info: Dictionary):
	var si := int(str(info.get("station", "-1")))
	if si < 0:
		return
	var n := int(info.get("amount", 0))
	if bool(info.get("illegal", false)):
		_earn(si, "fence", "fenced goods", minf(FENCE_MAX, float(GAIN.fence) * n))
	elif n >= SELL_MIN:
		_earn(si, "sell", "trade")

## A crime witnessed in system si (reputation.on_crime): organisations
## working there that mind crime think less of you. Syndicates don't.
func on_crime(si: int, levels: int, label: String):
	var loss := CRIME_FINE if levels <= 0 else CRIME_LEVEL * levels
	for k in present(si):
		if minds(k, "crime"):
			change(k, -loss, label)

## You declared banned goods to customs in system si (smuggling.declare):
## the authorities there approve; a syndicate whose load it was does not.
func on_declare(si: int, found: Dictionary):
	if found.is_empty():
		return
	_earn(si, "declare", "declared at customs")
	var hurt := {}
	if g.get("merchant") != null:
		for j in g.merchant.st().jobs:
			if j.has("contact") and found.has(str(j.res)):
				var k := org_of_contact(str(j.contact))
				if k != "" and minds(k, "betrayal"):
					hurt[k] = true
	for k in hurt:
		change(k, -DECLARED, "handed its load to customs")

## You paid your record in these systems (law.pay_record).
func on_fines(sis: Array):
	var done := {}
	for si in sis:
		for k in present(int(si)):
			if earns(k, "fines") and not done.has(k):
				done[k] = true
				change(k, float(GAIN.fines), "settled your record")

# ------------------------------------------------------------------- text

const TRADE_TEXT := {"shops": "station shops", "fuel": "drive fuel", "toll": "gate tolls", "sell": "cargo sales", "fence": "black-market prices"}

## What a rank means with an organisation, for the Reputation page.
func unlocks(k: String, r: int) -> Array:
	var out: Array = []
	if r == 0:
		out.append(("Its docks refuse you" if not docks(k).is_empty() else "Posts you no work") + ", worse prices")
	var tr: Array = []
	for t in def(k).get("trade", []):
		tr.append(str(TRADE_TEXT.get(t, t)))
	if r == 1 and not tr.is_empty():
		out.append("10% worse " + ", ".join(tr))
	if r >= 3 and not tr.is_empty():
		out.append("%d%% better %s" % [roundi((1.0 - float(BUY[r])) * 100.0), ", ".join(tr)])
	if r >= 3:
		out.append("its work pays %d%% more" % roundi((float(PAY[r]) - 1.0) * 100.0))
	for a in def(k).get("access", []):
		if int(a[0]) == r:
			out.append(str(a[2]))
	return out

func where_text(k: String) -> String:
	var names: Array = []
	for si in systems(k):
		names.append(str(g.galaxy.sys(int(si)).name))
	return ", ".join(names)
