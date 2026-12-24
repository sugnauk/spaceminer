extends RefCounted
## Supply runs (galaxy plan step 3, after conflict contracts): your cargo
## counts as real freight. Two kinds of cargo run join the trade terminal's
## contracts, posted by an AI faction rather than a station:
##
##   war     war goods (galaxy_sim.WAR_GOODS: plating, parts, coolant) to a
##           front: one of the poster's systems whose garrison runs short of
##           supply (9.2) or is under siege. What lands goes into a war
##           stockpile there that lifts the system's supply (bonus()) until
##           the garrison uses it up over STOCK_T.
##   colony  a good a growing faction colony (9.5) still needs for its next
##           stage. What lands counts toward the stage, like any colony lot.
##
## Accepting a run loads the units out of this station's real stock and
## puts them in transit as a freight lot you carry (market.carry(): it
## never arrives without you and no NPC hauler can claim it). The lot is
## tagged like an NPC one ("col" for a colony, "war" for a front), so the
## colony won't order those goods twice and the front's need shrinks while
## you fly. Docking at the drop lands the lot (market.deliver()); losing
## your ship or failing the run loses it (market.lose()). Finishing one is
## a cargo haul for the poster (reputation.gd), so it goes through mission
## influence (influence.gd) like any other contract.
##
## Offer fields on top of a cargo run (merchant.make_offer): sup ("war" or
## "col"), fac (poster), csi (colony system) and cstage. Job field: lot.
## State: S.sruns = {stock: {si: {fac, n}}}.

const WAR := "war"
const COL := "col"
const PER_STATION := 2        # supply runs a station posts at once
const FULL := 1.5             # war goods that lift a front from 0 to full supply, per point of garrison cap
const STOCK_T := 2400.0       # a full stockpile lasts this long
const SIEGE_NEED := 0.5       # a besieged system wants at least this share of a full stockpile
const MIN_LOAD := 6           # smallest run worth posting (units)
const PAY := 1.15             # supply work pays over the same cargo run

var g
var store_key := "sruns"

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"stock": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.get("stock") is Dictionary:
		s.stock = {}
	return s

func _short(f: String) -> String:
	return str(g.factions.def(f).get("short", f))

func _gname(k: String) -> String:
	return str(g.merchant.GOODS.get(k, {}).get("name", k)).to_lower()

# ----------------------------------------------------------- war stockpile

## War goods stockpiled at a front for its holder (0 when its holder
## changed since).
func stock(si: int) -> float:
	var s: Dictionary = st().stock.get(str(si), {})
	if s.is_empty() or str(s.fac) != g.galaxy.owner(si):
		return 0.0
	return float(s.n)

## Units that fill a front's stockpile from nothing to full supply.
func full(si: int) -> float:
	return FULL * g.gsim.garrison_cap(si)

## Extra supply 0..1 a front's stockpile gives (galaxy_sim.supply()).
func bonus(si: int) -> float:
	var n := stock(si)
	if n <= 0.0:
		return 0.0
	return clampf(n / maxf(1.0, full(si)), 0.0, 1.0)

## A war lot landed at its front (market.gd _land()). Returns the units used.
func receive(lot: Dictionary, n: float) -> float:
	var si := int(lot.to)
	var f := str(lot.war)
	var s: Dictionary = st().stock.get(str(si), {})
	if s.is_empty() or str(s.fac) != f:
		s = {"fac": f, "n": 0.0}
	var room := maxf(0.0, full(si) - float(s.n))
	var used := minf(n, room)
	s.n = float(s.n) + used
	st().stock[str(si)] = s
	return used

## Mission help (influence.push, 9.6): `share` of a full stockpile for
## faction f at si if it holds it and runs short, else at its worst-supplied
## system. Returns the units stored.
func help(f: String, si: int, share: float) -> float:
	var to := -1
	if g.galaxy.owner(si) == f and g.gsim.supply(si) < 1.0:
		to = si
	else:
		for m in g.gsim.systems_of(f):
			if g.gsim.supply(int(m)) < 1.0 and (to < 0 or g.gsim.supply(int(m)) < g.gsim.supply(to)):
				to = int(m)
	if to < 0 or share <= 0.0:
		return 0.0
	return receive({"to": to, "war": f}, share * full(to))

## The garrisons use their stockpiles up: a full one lasts STOCK_T.
func step(dt: float):
	var stk: Dictionary = st().stock
	for k in stk.keys():
		var s: Dictionary = stk[k]
		var si := int(k)
		if si < 0 or si >= g.db.systems.size() or str(s.fac) != g.galaxy.owner(si):
			stk.erase(k)    # captured or lost: the stores go with it
			continue
		s.n = float(s.n) - full(si) * dt / STOCK_T
		if float(s.n) <= 0.0:
			stk.erase(k)

# ------------------------------------------------------------------- needs

## War goods on their way to a front in your hold.
func inbound(si: int) -> float:
	var n := 0.0
	for f in g.market.freight():
		if f.has("war") and int(f.to) == si:
			n += float(f.n)
	return n

func _besieged(si: int, f: String) -> bool:
	var c: Dictionary = g.gsim.gs().contested.get(str(si), {})
	return not c.is_empty() and str(c.get("def", "")) == f

## War goods a front wants: enough to lift it to full supply (at least
## SIEGE_NEED of a full stockpile under siege), less what is on its way.
func war_need(si: int) -> float:
	var f: String = g.galaxy.owner(si)
	if f == "" or not g.factions.is_ai(f) or g.db.is_home(si):
		return 0.0    # the home cluster is no front

	var want: float = full(si) * (1.0 - g.gsim.supply(si))
	if _besieged(si, f):
		want = maxf(want, full(si) * SIEGE_NEED - stock(si))
	return maxf(0.0, want - inbound(si))

## Goods a faction colony still needs that are not yet on their way.
func col_need(si: int, k: String) -> float:
	var c = g.get("colonies")
	if c == null:
		return 0.0
	return maxf(0.0, c.fneed(si, k) - c.finbound(si, k))

func _poster_ok(f: String) -> bool:
	if f == "" or not g.factions.is_ai(f):
		return false
	var rp = g.get("reputation")
	return rp == null or not rp.refuses_work(f)

## A drop close to a (galaxy.LOCAL) over open routes, with a station.
func _reach(a: int, b: int) -> float:
	if b == a or not g.progress.system_open(b) or g.galaxy.known(b) < 1:
		return INF
	if g.universe.station_planet(b) < 0 or not g.galaxy.reachable(b, a):
		return INF
	var h: float = g.market.hops(a, b)
	return h if h <= g.galaxy.LOCAL else INF

## Every supply run station a can post, most urgent first: [{sup, fac,
## to, k, n, csi?, cstage?}].
func needs_from(a: int) -> Array:
	var out: Array = []
	if g.get("market") == null or g.get("gsim") == null:
		return out
	var mk = g.market
	var sells: Array = []
	for k in g.merchant.profile(a).produces:
		if mk.spare(a, k) >= MIN_LOAD:
			sells.append(k)
	if sells.is_empty():
		return out
	# fronts: a faction's systems short of war goods, worst first
	for k in g.gsim.WAR_GOODS:
		if not sells.has(k):
			continue
		for f in g.gsim.PERSONA:
			if not _poster_ok(f) or not g.colonies._usable(f, a):
				continue
			for si in g.gsim.systems_of(f):
				si = int(si)
				if _reach(a, si) == INF:
					continue
				var n: float = war_need(si)    # any war good serves
				if n >= MIN_LOAD:
					out.append({"sup": WAR, "fac": f, "to": si, "k": k, "n": floorf(minf(n, mk.spare(a, k))),
						"urg": 1.0 - g.gsim.supply(si) + (0.5 if _besieged(si, f) else 0.0)})
	# colonies: what each growing one still needs
	var c = g.get("colonies")
	if c != null:
		for key in c.fcols():
			var col: Dictionary = c.fcols()[key]
			var si := int(key)
			var f := str(col.fac)
			if int(col.stage) >= 3 or not _poster_ok(f) or not c._usable(f, a) or _reach(a, si) == INF:
				continue
			if int(col.stage) >= 2 and g.galaxy.owner(si) != f:
				continue
			for k in c.FNEEDS.get(int(col.stage), {}):
				if not sells.has(k):
					continue
				var n: float = col_need(si, k)
				if n >= MIN_LOAD:
					out.append({"sup": COL, "fac": f, "to": si, "k": k, "n": floorf(minf(n, mk.spare(a, k))),
						"csi": si, "cstage": int(col.stage), "urg": 0.8})
	out.sort_custom(func(x, y): return float(x.urg) > float(y.urg))
	return out

# ------------------------------------------------------------------ offers

## Supply runs for the trade terminal at station a (merchant.offers()).
func offers_from(a: int) -> Array:
	var out: Array = []
	var seen := {}
	for nd in needs_from(a):
		if out.size() >= PER_STATION:
			break
		var key := "%s:%d" % [str(nd.sup), int(nd.to)]
		if seen.has(key):
			continue
		var o: Dictionary = g.merchant.make_offer(a, int(nd.to), str(nd.k), int(nd.n))
		if o.is_empty():
			continue
		seen[key] = true
		# a faction's own supply run: no laced cargo, no fragile crates
		var tw := str(o.twist)
		if tw in ["hidden", "smuggle", "fragile", "hot", "live", "core"]:
			o.twist = ""
		var m: float = PAY * float(g.merchant.TWIST_PAY[str(o.twist)]) / float(g.merchant.TWIST_PAY[tw])
		if g.get("influence") != null:
			m *= g.influence.pay_mult(str(nd.fac))
		o.pay = g.pay.tidy(float(o.pay) * m)
		o.erase("econ")
		o.sup = str(nd.sup)
		o.fac = str(nd.fac)
		o.org = ""      # posted by the faction itself, not a station's organisation
		if nd.has("csi"):
			o.csi = int(nd.csi)
			o.cstage = int(nd.cstage)
		out.append(o)
	return out

func is_supply(o: Dictionary) -> bool:
	return o.has("sup")

## Whether a posted run's need is still there.
func live(o: Dictionary) -> bool:
	if str(o.get("sup", "")) == COL:
		var c = g.get("colonies")
		if c == null:
			return false
		var col: Dictionary = c.fcol(int(o.csi))
		return not col.is_empty() and str(col.fac) == str(o.fac) and int(col.stage) == int(o.cstage) and col_need(int(o.csi), str(o.res)) >= 1.0
	if str(o.get("sup", "")) == WAR:
		return g.galaxy.owner(int(o.to)) == str(o.fac) and war_need(int(o.to)) >= 1.0
	return false

## Load a run you accepted at station a: the units leave its store as a lot
## you carry. Returns the units loaded (0 when it has sold out).
func load_run(j: Dictionary, a: int) -> int:
	var tag := {COL: int(j.csi)} if str(j.sup) == COL else {WAR: str(j.fac)}
	var lot: Dictionary = g.market.carry(a, int(j.to), str(j.res), int(j.n), tag)
	if lot.is_empty():
		return 0
	j.lot = int(lot.id)
	return int(lot.n)

## You docked at the drop: the lot lands. Returns the units it put to use.
func deliver(j: Dictionary) -> float:
	if not j.has("lot"):
		return 0.0
	return g.market.deliver(int(j.lot))

## Your run failed or your ship was lost: so is the lot.
func lose(j: Dictionary):
	if j.has("lot"):
		g.market.lose(int(j.lot))

## One line on the cause, for the terminal and the Contracts app.
func text(o: Dictionary) -> String:
	var f := _short(str(o.get("fac", "")))
	var to := int(o.to)
	var sn: String = g.db.systems[to].name
	if str(o.get("sup", "")) == COL:
		var c = g.colonies
		var stage: String = "an outpost" if int(o.get("cstage", 1)) == 1 else "a settlement"
		return "Colony supply for the %s: their colony on %s in %s needs %d more %s to grow into %s. Helps %s." % [
			f, c.fplace(to), sn, ceili(c.fneed(to, str(o.res))), _gname(str(o.res)), stage, f]
	var why := "under siege" if _besieged(to, str(o.fac)) else "short of war goods"
	var mins := maxi(1, roundi(float(o.get("n", 0)) / maxf(1.0, full(to)) * STOCK_T / 60.0))
	return "War supply for the %s: the garrison at %s is %s (supply %d%%). This load keeps it supplied for about %d more minutes. Helps %s." % [
		f, sn, why, roundi(100.0 * g.gsim.supply(to)), mins, f]

## "War supply" / "Colony supply" for the job title, "" for a plain run.
func label(o: Dictionary) -> String:
	match str(o.get("sup", "")):
		WAR:
			return "War supply"
		COL:
			return "Colony supply"
	return ""
