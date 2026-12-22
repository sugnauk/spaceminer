extends RefCounted
## Smuggling career (galaxy redesign task 6.5). Reached as g.smuggling.
##
## Builds on contraband.gd (goods, holds, scans, black markets), the law
## tables in content_law.py (what each authority bans, its customs and
## corruption) and the gates (4.2). Four things make it a career:
##
##  * Customs hail: when a scan is about to run (gate customs, station
##    customs, a checkpoint or a police ship) and you carry goods banned in
##    that system, the comms card asks first (HAIL_TIME to answer):
##      Declare     hand the banned goods over: they are gone, but nothing is
##                  recorded against you
##      Bribe       where the authority's corruption is BRIBE_MIN or more:
##                  pay and keep everything if the official takes it
##                  (odds(): corruption, less for a record); a refused bribe
##                  is a crime of its own and the scan runs at once
##      Stay quiet  the scan runs as before (hidden holds and shielded
##                  compartments may beat it); the default when time runs out
##    gates.gd holds its sequence in a "hail" phase while the card is up;
##    contraband.gd holds its scan countdown (flying off is still evading).
##  * Contacts: fixers in content_law.py CONTACTS, met by docking at their
##    station (merchant.gd calls meet() on docking). Each posts smuggling runs on that station's cargo board
##    (merchant.offers) carrying one of their goods to a station where it is
##    banned. Trust (0..TRUST_MAX) rises with each delivery and falls with a
##    lost load; a contact only offers runs up to tier trust + 1, so the
##    riskier, better-paid runs open as they trust you.
##  * Pay from risk and route: exposure() is the chance at least one customs
##    check scans you on the least monitored known route (planner "quiet"):
##    every gate where the load is banned (departure customs, and the
##    arrival gate on a border) and the drop station's own customs. Pay is
##    the haul pay times RUN_BASE + RUN_RISK x exposure, plus a little per
##    point of trust.
##  * Insurance limits: merchant.gd won't insure cargo while contraband is
##    aboard, a scan that finds contraband voids the policy, and smuggling
##    runs are never insured.
##  * Paperwork: where a warrant is about to spread across a faction's space
##    (law.gd spread) and the local officials are corrupt enough, a clerk at
##    the Security office will lose the report for a price (lose_paperwork).
##
## State: S.smuggling (store): met contacts, trust, cooldowns, tallies.
## The hail itself is runtime.

var g
var store_key := "smuggling"

const HAIL_TIME := 8.0
const BRIBE_MIN := 0.2            # corruption under this: no bribe offered
const BRIBE_BASE := 250.0
const BRIBE_SHARE := 0.3          # of the banned goods' street value
const BRIBE_WANTED := 0.15        # odds lost per wanted level here
const BRIBE_TRUST := 0.03         # odds gained per point of your best contact's trust
const RUN_BASE := 1.3
const RUN_RISK := 2.5
const RUN_TRUST := 0.05
const RUN_GOODS := 0.35           # share of the load's contract value added to the pay
const RUNS := 2                   # runs a contact posts at a time
const RUN_COOL := 300.0           # seconds before a contact posts again
const PAPER_MIN := 0.25           # corruption needed to lose the paperwork
const PAPER_FEE := 1500.0         # per level of the warrant that would spread

var rng := RandomNumberGenerator.new()
var hail := {}                    # {by, si, t, bribe, odds, ctx, s}

func _init(game):
	g = game
	rng.seed = 6565

func connect_bus():
	pass

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"met": {}, "trust": {}, "cool": {}, "runs": 0, "lost": 0, "bribes": 0, "refused": 0, "declared": 0, "paper": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# --------------------------------------------------------------- contacts

func contacts() -> Dictionary:
	return g.db.data.get("CONTACTS", {})

func trust_max() -> int:
	return int(g.db.data.get("TRUST_MAX", 4))

func contact(k: String) -> Dictionary:
	return contacts().get(k, {})

func contact_si(k: String) -> int:
	return int(g.db.system_by_key(str(contact(k).get("system", ""))))

## The contact who works out of system si ("" for none).
func contact_at(si: int) -> String:
	for k in contacts():
		if contact_si(k) == si:
			return k
	return ""

func met(k: String) -> bool:
	return bool(st().met.get(k, false))

func trust(k: String) -> int:
	return int(st().trust.get(k, 0))

func best_trust() -> int:
	var b := 0
	for k in st().trust:
		b = maxi(b, int(st().trust[k]))
	return b

## Meet the contact at system si (docking there). True when new.
func meet(si: int) -> bool:
	var k := contact_at(si)
	if k == "" or met(k):
		return false
	st().met[k] = true
	st().trust[k] = 0
	if not g.smoke:
		g.notify("%s has heard you fly quiet. Smuggling runs on this station's cargo board: %s" % [str(contact(k).name), str(contact(k).line)], Color("#c79bff"))
	return true

## The highest tier a contact offers you.
func tier_cap(k: String) -> int:
	var bonus: int = g.orgs.tier_bonus(k) if g.get("orgs") != null else 0
	return mini(4, trust(k) + 1 + bonus)

func _trust_add(k: String, d: int):
	if k == "" or not met(k):
		return
	var t := clampi(trust(k) + d, 0, trust_max())
	if t != trust(k):
		st().trust[k] = t
		var nm := str(contact(k).name)
		if d > 0:
			g.notify("%s trusts you more: runs up to %s" % [nm, g.merchant.Tiers.NAMES[tier_cap(k)]], Color("#c79bff"))
		else:
			g.notify("%s trusts you less after the lost load" % nm, Color("#ff8a4a"))

## merchant.gd: a contact's run was delivered or lost.
func on_run(j: Dictionary, done: bool):
	var k := str(j.get("contact", ""))
	if k == "":
		return
	if done:
		st().runs = int(st().runs) + 1
		_trust_add(k, 1)
		if g.get("contraband") != null:
			g.contraband.st().earned = float(g.contraband.st().earned) + float(j.get("pay", 0.0))
	else:
		st().lost = int(st().lost) + 1
		_trust_add(k, -1)

# -------------------------------------------------------------- the runs

## Chance that at least one customs check scans you carrying good k from
## system a to system b, on the least monitored route you know.
func exposure(a: int, b: int, k: String) -> float:
	return float(route_risk(a, b, k).risk)

## {path, checks, risk}: the route and its customs checks where k is banned.
func route_risk(a: int, b: int, k: String) -> Dictionary:
	var path: Array = []
	if g.get("planner") != null:
		path = g.planner.path(a, b, "quiet")
	if path.is_empty():
		path = [a, b]
	var clean := 1.0
	var checks := 0
	for i in range(path.size() - 1):
		var s0 := int(path[i])
		var s1 := int(path[i + 1])
		var gt: Dictionary = g.gates.toward(s0, s1) if g.get("gates") != null else {}
		if gt.is_empty():
			continue
		if g.authority.illegal_good(k, s0):
			var c: float = g.gates.customs_chance(gt)
			if c > 0.0:
				clean *= 1.0 - c
				checks += 1
		var t0: String = g.gates.territory(s0)
		var t1: String = g.gates.territory(s1)
		if t0 != t1 and g.authority.illegal_good(k, s1):
			var far: Dictionary = g.gates.toward(s1, s0)
			if not far.is_empty():
				var c2: float = g.gates.customs_chance(far, t1)
				if c2 > 0.0:
					clean *= 1.0 - c2
					checks += 1
	if g.authority.illegal_good(k, b):
		var cd := clampf(g.authority.customs(b) / 100.0, 0.0, 1.0)
		if cd > 0.0:
			clean *= 1.0 - cd
			checks += 1
	return {"path": path, "checks": checks, "risk": clampf(1.0 - clean, 0.0, 1.0)}

## Tier of a run by how exposed it is: 0 Easy .. 4 Elite.
func tier_of_risk(risk: float) -> int:
	return clampi(int(floor(risk * 5.0)), 0, 4)

## Pay for a run: the haul time at your ship's rank plus the load, times the
## risk multiplier and the contact's trust.
func run_pay(hops: int, k: String, n: int, risk: float, tr := 0) -> float:
	var m = g.merchant
	var run: float = g.pay.rate(g.pay.flying_rank()) * (m.HAUL_MIN + m.HAUL_HOP * maxi(1, hops))
	var unit: float = float(g.contraband.GOODS[k].price) * 0.25
	return g.pay.tidy((run + n * unit * RUN_GOODS) * (RUN_BASE + RUN_RISK * risk) * (1.0 + RUN_TRUST * tr))

## Where contact k could send good kk from si: open stations where it is
## banned, close by (galaxy.LOCAL), within the contact's tier.
func _drops(k: String, si: int, kk: String) -> Array:
	var out: Array = []
	for s2 in g.galaxy.local(si):
		if s2 == si or not g.progress.system_open(s2) or not g.authority.illegal_good(kk, s2):
			continue
		if not g.universe.has_station(g.universe.station_planet(s2)):
			continue
		var rr := route_risk(si, s2, kk)
		if tier_of_risk(float(rr.risk)) > tier_cap(k):
			continue
		out.append([s2, rr])
	return out

## A contact's fresh runs for the cargo board at si (merchant.offers adds
## them when the contact has none posted and is off cooldown).
func runs_for(si: int) -> Array:
	var k := contact_at(si)
	if k == "" or not met(k):
		return []
	if g.get("people") != null and g.people.contact_low(k):
		return []      # 10.3: lying low while their home is besieged or occupied
	if float(g.S.play_time) < float(st().cool.get(k, -1.0)):
		return []
	var out: Array = []
	var c := contact(k)
	for i in range(RUNS):
		var goods: Array = c.goods
		var kk: String = goods[rng.randi() % goods.size()]
		var drops := _drops(k, si, kk)
		if drops.is_empty():
			continue
		var pick: Array = drops[rng.randi() % drops.size()]
		out.append(make_run(k, si, int(pick[0]), kk, pick[1]))
	st().cool[k] = float(g.S.play_time) + RUN_COOL
	return out

func make_run(k: String, si: int, to: int, kk: String, rr := {}) -> Dictionary:
	if rr.is_empty():
		rr = route_risk(si, to, kk)
	var m = g.merchant
	var n := rng.randi_range(6, 12 + 4 * trust(k))
	var hops := maxi(1, (rr.path as Array).size() - 1)
	var risk := float(rr.risk)
	var id := int(m.st().next_id)
	m.st().next_id = id + 1
	return {"id": id, "from": si, "to": to, "res": kk, "n": n, "twist": "smuggle", "hops": hops,
		"pay": run_pay(hops, kk, n, risk, trust(k)), "tier": tier_of_risk(risk), "contact": k,
		"risk": snappedf(risk, 0.01), "checks": int(rr.checks)}

## "For Vesna Crowe. 2 customs checks on the quiet route, about 45% chance
## of a scan. Uninsurable."
func run_text(o: Dictionary) -> String:
	if str(o.get("twist", "")) != "smuggle":
		return ""
	var who := ""
	if o.has("contact"):
		who = "For %s. " % str(contact(str(o.contact)).get("name", "a contact"))
	var risk := float(o.get("risk", -1.0))
	if risk < 0.0:
		risk = exposure(int(o.get("from", 0)), int(o.to), str(o.res))
		o.risk = snappedf(risk, 0.01)
	var checks := int(o.get("checks", 0))
	var t := "%s%s on the least monitored route, about %d%% chance of a scan. Contraband is never insured." % [who,
		("%d customs check%s" % [checks, "" if checks == 1 else "s"]) if checks > 0 else "No customs", roundi(risk * 100.0)]
	return t

# ------------------------------------------------------------- the hail

func hailing(ctx := "") -> bool:
	return not hail.is_empty() and is_same(hail.s, g.S) and (ctx == "" or str(hail.ctx) == ctx)

## Banned goods aboard in system si: {good: units}, every hold.
func banned_aboard(si: int) -> Dictionary:
	var out := {}
	var cs: Dictionary = g.contraband.st()
	for where in ["hold", "hidden", "ghost"]:
		for k in cs[where]:
			if g.contraband.illegal_here(k, si) and int(cs[where][k]) > 0:
				out[k] = int(out.get(k, 0)) + int(cs[where][k])
	return out

func banned_value(si: int) -> float:
	var v := 0.0
	var b := banned_aboard(si)
	for k in b:
		v += float(g.contraband.GOODS[k].price) * g.pay.found_mult() * int(b[k])
	return v

## What a bribe costs here (0 when no bribe is on offer).
func bribe_price(si: int) -> float:
	if g.authority.corruption(si) < BRIBE_MIN:
		return 0.0
	var k: float = 0.5 + g.authority.customs(si) / 100.0
	return g.pay.tidy((BRIBE_BASE + BRIBE_SHARE * banned_value(si)) * k)

## Chance the official takes it.
func odds(si: int) -> float:
	var c: float = g.authority.corruption(si)
	if c < BRIBE_MIN:
		return 0.0
	return clampf(c - BRIBE_WANTED * g.law.wanted(si) + BRIBE_TRUST * best_trust(), 0.05, 0.95)

func odds_text(o: float) -> String:
	if o >= 0.6:
		return "they look open to it"
	if o >= 0.35:
		return "a gamble"
	return "a long shot"

## Open the hail before a scan in system si (ctx "gate" or "scan"). False
## when there is nothing banned aboard to ask about.
func open_hail(by: String, si: int, ctx: String) -> bool:
	if hailing() or g.get("contraband") == null or banned_aboard(si).is_empty():
		return false
	hail = {"by": by, "si": si, "t": HAIL_TIME, "bribe": bribe_price(si), "odds": odds(si), "ctx": ctx, "s": g.S}
	if g.get("audio") != null and not g.smoke:
		g.audio.play("tick", Vector2.ZERO)
	return true

func close_hail():
	hail = {}

## The comms card (ui/event_prompt.gd) while a hail is open.
func prompt() -> Dictionary:
	if not hailing():
		return {}
	var si := int(hail.si)
	var who := "%s customs" % str(g.authority.name_of(si)).replace(" law", "").replace("Free-port charter", "Free-port")
	if str(hail.by) == "police":
		who = g.law.responder_name(si)
	elif str(hail.by) == "checkpoint":
		who = "Customs checkpoint"
	var b := banned_aboard(si)
	var n := 0
	for k in b:
		n += int(b[k])
	var body := "Stand by for a cargo scan. You carry %d unit%s banned under %s." % [n, "" if n == 1 else "s", g.authority.name_of(si)]
	var out := {"title": who.to_upper() + " HAIL", "col": Color("#7fd3ff"), "yes": "Declare", "no": "Stay quiet",
		"left": float(hail.t), "src": "customs", "max": HAIL_TIME}
	if float(hail.bribe) > 0.0:
		out.alt = "Bribe %s CR" % g.fmt(float(hail.bribe))
	# what each answer leads to, one line each (event_prompt.gd draws them)
	var open := 0
	for k in b:
		open += int(g.contraband.st().hold.get(k, 0))
	var pen: Array = g.law.penalty("contraband_heavy" if open >= int(g.contraband.HEAVY) else "contraband", si)
	out.goods = b
	out.ways = [["crate", "Declare", "They take it all. Nothing on your record."],
		["scan", "Stay quiet", "It is shielded: most scans miss it." if open <= 0 else ("They will find it and put %d on your wanted level." % int(pen[0]) if not pen.is_empty() and int(pen[0]) > 0 else "They will find it and take it.")]]
	if out.has("alt"):
		out.ways.append(["coin", "Bribe", odds_text(float(hail.odds)).left(1).to_upper() + odds_text(float(hail.odds)).substr(1) + ". Refused, it is one more crime."])
	out.body = body
	return out

## yes: declare, no: stay quiet (the card's buttons).
func answer(yes: bool) -> bool:
	return choose("declare" if yes else "quiet") != ""

## Answer the hail: "declare", "bribe" or "quiet". Returns what happened:
## declared, bribed, refused, quiet ("" when no hail is open or the bribe
## can't be paid).
func choose(what: String) -> String:
	if not hailing():
		return ""
	var h := hail
	var si := int(h.si)
	var r := "quiet"
	match what:
		"declare":
			declare(si, str(h.by))
			r = "declared"
		"bribe":
			var price := float(h.bribe)
			if price <= 0.0:
				return ""
			if float(g.S.credits) < price:
				g.notify("You can't cover a %s CR bribe" % g.fmt(price), Color("#ff8a4a"))
				return ""
			if rng.randf() < float(h.odds):
				g.S.credits = float(g.S.credits) - price
				st().bribes = int(st().bribes) + 1
				g.law.tell({"id": "clear", "icon": "coin", "col": Color("#7fe3b4"), "cap": "Bribe taken", "title": "Waved through", "body": "The officer pockets %s CR and looks away." % g.fmt(price), "secs": 4.0})
				r = "bribed"
			else:
				st().refused = int(st().refused) + 1
				g.law.report("bribery", -1, Vector2.INF, {"witnessed": true, "by": "a customs officer"})
				r = "refused"
	hail = {}
	_done(str(h.ctx), r)
	return r

func _done(ctx: String, r: String):
	if ctx == "gate" and g.get("gates") != null:
		g.gates.hail_done(r)
	elif g.get("contraband") != null:
		g.contraband.hail_done(r)

## Hand every banned good over: gone, but no record.
func declare(si: int, by := "customs") -> Dictionary:
	var cs: Dictionary = g.contraband.st()
	var found := {}
	for where in ["hold", "hidden", "ghost"]:
		for k in cs[where].keys():
			if g.contraband.illegal_here(k, si):
				found[k] = int(found.get(k, 0)) + int(cs[where][k])
				cs[where].erase(k)
	var n := 0
	for k in found:
		n += int(found[k])
	st().declared = int(st().declared) + 1
	if g.get("orgs") != null:
		g.orgs.on_declare(si, found)
	g.bus.emit_event("scanned", {"by": by, "wi": int(g.S.current), "found": found, "declared": true})
	g.law.tell({"id": "seized", "icon": "crate", "col": Color("#6fb4ff"), "cap": "Declared", "title": "%d unit%s handed over" % [n, "" if n == 1 else "s"], "body": "Nothing goes on your record.", "goods": found, "secs": 4.0})
	return found

func step(dt: float):
	if hail.is_empty():
		return
	if not is_same(hail.s, g.S):
		hail = {}
		return
	# the scan or gate sequence it belongs to has ended (you flew off, it was cancelled)
	if str(hail.ctx) == "gate" and (g.get("gates") == null or g.gates.phase() != "hail"):
		hail = {}
		return
	if str(hail.ctx) == "scan" and float(g.contraband.scan_t) < 0.0:
		hail = {}
		return
	hail.t = float(hail.t) - dt
	if float(hail.t) <= 0.0:
		choose("quiet")

# ------------------------------------------------------------ paperwork

## What a clerk wants to lose the report that would spread your warrant
## from system si (0 when nobody here will).
func paper_price(si: int) -> float:
	if g.authority.corruption(si) < PAPER_MIN or g.law.spread_left(si) < 0.0:
		return 0.0
	var k: String = g.law.wide_key(si)
	var e: Dictionary = g.law.st().get("spread", {}).get(k, {})
	return g.pay.tidy(PAPER_FEE * maxi(1, int(e.get("lvl", 1))))

func lose_paperwork(si: int) -> bool:
	var p := paper_price(si)
	if p <= 0.0 or float(g.S.credits) < p:
		return false
	g.S.credits = float(g.S.credits) - p
	g.law.st().spread.erase(g.law.wide_key(si))
	st().paper = int(st().paper) + 1
	g.notify("A clerk loses the report: your warrant stays in %s" % str(g.galaxy.sys(si).name), Color("#c79bff"))
	return true
