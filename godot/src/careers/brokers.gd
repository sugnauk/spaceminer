extends RefCounted
## Information brokers (galaxy 7.3): buy and sell charts, surveys, places,
## signals and market readings. Reached as g.brokers.
##
## A few stations keep a broker (BROKERS, by system key). Their desk is the
## INTEL tab of that station's contract board (stations/contract_board.gd).
##
## Selling: anything in the intel store (careers/intel.gd) of a kind in
## VALUE is worth
##   base by kind  x rarity of the system it is about (rank, uncharted
##   space, a region)  x age (intel.confidence: timed intel fades)
##   x exclusivity (SPREAD for every other broker you already sold it to)
##   x LOCAL when it is about the broker's own backyard (within one lane)
##   x payscale found_mult (like exploration data).
## A broker never pays twice for the same intel (sold, per broker), and
## pays nothing for common knowledge (starting charts, nav beacons) or for
## intel that came from a broker (they already trade it). So nothing can be
## resold forever: each piece pays at most once per broker, halving each time.
## A survey sold after its chart pays only the difference. Market readings
## count as new intel once per merchant.STALE.
##
## Buying: the broker's passage charts (galaxy/finds.gd `buy` ways), surveys
## of systems within HOPS lanes, region site charts (the hidden places of a
## region system within HOPS) and fresh market readings of nearby stations,
## at MARKUP over what the broker would pay you.
##
## State: S.brokers {sold: {broker: {sale key: true}}, spread: {sale key: n},
## earned, spent}.

const BROKERS := {
	"crossroads": "Four Lanes Data House",
	"outlaw_port": "Lantern Market whisper stall",
	"free_port": "Mercato Chart Room",
	"anvil": "Smeltgate tally-house",
	"vharr_gate": "Gatecomb echo chamber",
	"farwatch": "Earshot listening archive",
}
## What a broker pays for each kind before modifiers (credits).
const VALUE := {"chart": 120.0, "survey": 320.0, "passage": 1400.0, "place": 300.0, "signal": 220.0, "prices": 90.0}
const SELLS := ["chart", "passage", "place", "signal", "prices"]
const MARKUP := 2.5          # buying from a broker costs this much over its buying price
const SPREAD := 0.5          # each broker you already sold it to halves its worth
const LOCAL := 0.25          # intel about the broker's own backyard
const HOPS := 2              # how far around it a broker sells surveys and readings
const SRC := "broker"
const COMMON := ["starting charts", "nav beacon", "bought chart"]
const COL := Color("#9fe8ff")

var g
var store_key := "brokers"

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"sold": {}, "spread": {}, "earned": 0.0, "spent": 0.0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	for k in ["sold", "spread"]:
		if not s.has(k) or not s[k] is Dictionary:
			s[k] = {}
	return s

# ------------------------------------------------------------------ where

## The broker key of a system ("" if it has none).
func key_of(si: int) -> String:
	if si < 0 or si >= g.db.systems.size():
		return ""
	var k := str(g.db.systems[si].key)
	return k if BROKERS.has(k) else ""

func name_of(b: String) -> String:
	return str(BROKERS.get(b, ""))

func si_of(b: String) -> int:
	return g.db.system_by_key(b)

## The broker you are docked with ("" if none).
func here() -> String:
	if g.get("fuel") != null and not g.fuel.at_station():
		return ""
	return key_of(g.db.system_of(int(g.S.current)))

## Systems within n lanes of si: {si: hops}.
func around(si: int, n: int) -> Dictionary:
	var out := {si: 0}
	var edge: Array = [si]
	for h in range(1, n + 1):
		var nxt: Array = []
		for a in edge:
			for b in g.galaxy.sys(int(a)).lanes:
				if not out.has(int(b)):
					out[int(b)] = h
					nxt.append(int(b))
		edge = nxt
	return out

# ------------------------------------------------------------------ value

## How rare intel about a system is.
func rarity(si: int) -> float:
	if si < 0:
		return 1.0
	var s: Dictionary = g.galaxy.sys(si)
	var r := 1.0 + float(s.get("rank", 0.0)) / 24.0
	if str(s.get("territory", "")) == "uncharted":
		r *= 1.6
	if str(s.get("region", "")) != "":
		r *= 1.25
	return r

func _fm() -> float:
	return g.pay.found_mult() if g.get("pay") != null else 1.0

## Grade of a record: a chart's level; a market reading's period; else 1.
func grade(r: Dictionary) -> int:
	match str(r.kind):
		"chart":
			return int(r.data.get("level", 1))
		"prices":
			return int(float(r.t) / float(g.merchant.STALE))
	return 1

## The key a sale is remembered by.
func sale_key(r: Dictionary) -> String:
	return "%s#%d" % [str(r.id), grade(r)]

func sold_to(b: String, r: Dictionary) -> bool:
	return (st().sold.get(b, {}) as Dictionary).has(sale_key(r))

## Whether a record came from common knowledge or a broker.
func common(r: Dictionary) -> bool:
	var src := str(r.get("src", ""))
	return COMMON.has(src) or src.begins_with(SRC)

## Base worth of a record before rarity and age.
func base(r: Dictionary, b := "") -> float:
	var k := str(r.kind)
	if k == "chart":
		var v := float(VALUE.survey if grade(r) >= 2 else VALUE.chart)
		if grade(r) >= 2 and b != "" and (st().sold.get(b, {}) as Dictionary).has("%s#1" % str(r.id)):
			v -= float(VALUE.chart)
		return v
	if k == "signal" and not (bool(r.data.get("locked", false)) or bool(r.data.get("done", false))):
		return 0.0
	return float(VALUE.get(k, 0.0))

## What broker b pays for a record now (0 if nothing).
func worth(r: Dictionary, b: String) -> float:
	if r.is_empty() or not SELLS.has(str(r.kind)) or b == "" or common(r) or sold_to(b, r):
		return 0.0
	if g.intel.expired(r):
		return 0.0
	var si := int(r.si)
	var home := si_of(b)
	if str(r.kind) == "prices" and si == home:
		return 0.0                     # they can read their own board
	var v: float = base(r, b) * rarity(si) * float(g.intel.confidence(r))
	v *= pow(SPREAD, int(st().spread.get(sale_key(r), 0)))
	if si >= 0 and around(home, 1).has(si):
		v *= LOCAL
	if g.get("people") != null:
		v *= g.people.broker_mult(b)     # 10.3: rapport with the broker
	return roundf(v * _fm())

## A short name for a record in the broker's list.
func label(r: Dictionary) -> String:
	var si := int(r.si)
	var sn := str(g.db.systems[si].name) if si >= 0 else ""
	match str(r.kind):
		"chart":
			return ("Survey of " if grade(r) >= 2 else "Chart of ") + sn
		"passage":
			return "Hidden passage: " + g.routes.route_name(g.routes.of(str(r.key)))
		"place":
			var kd := str(r.data.get("kind", ""))
			var nm: String = str(g.discoveries.KINDS[kd].name) if g.discoveries.KINDS.has(kd) else "Site"
			return "%s at %s" % [nm, str(g.db.planets[int(r.data.wi)].name)]
		"signal":
			var n := str(r.data.get("name", ""))
			return "Signal fix: %s (%s)" % [n if n != "" else str(r.data.get("kind", "")), sn]
		"prices":
			return "Market prices at " + str(g.universe.station_name(si))
	return str(r.id)

# ------------------------------------------------------------------ selling

## What broker b would buy from you: [{rec, label, value}] best first.
func offers(b: String) -> Array:
	var out: Array = []
	if b == "":
		return out
	for k in SELLS:
		for r in g.intel.records(k):
			var v := worth(r, b)
			if v > 0.0:
				out.append({"rec": r, "label": label(r), "value": v})
	out.sort_custom(func(x, y): return float(x.value) > float(y.value))
	return out

## Sell a record to broker b. Returns the credits paid (0 if refused).
func sell(r: Dictionary, b: String) -> float:
	var v := worth(r, b)
	if v <= 0.0:
		return 0.0
	var key := sale_key(r)
	if not st().sold.has(b):
		st().sold[b] = {}
	st().sold[b][key] = true
	st().spread[key] = int(st().spread.get(key, 0)) + 1
	g.S.credits = float(g.S.credits) + v
	st().earned = float(st().get("earned", 0.0)) + v
	if g.get("people") != null:
		g.people.on_sale(b)
	if not g.smoke:
		g.notify("%s sold to %s: +%s CR" % [label(r), name_of(b), g.fmt(v)], Color("#ffd27a"))
	return v

func sell_all(b: String) -> float:
	var total := 0.0
	for o in offers(b):
		total += sell(o.rec, b)
	return total

# ------------------------------------------------------------------ buying

func _price(v: float) -> float:
	return maxf(10.0, roundf(v * MARKUP * _fm() / 10.0) * 10.0)

## What broker b sells: [{kind, id, title, price, si}]. Passage charts come
## from galaxy/finds.gd (listed by region, never their ends).
func stock(b: String) -> Array:
	var out: Array = []
	if b == "":
		return out
	var home := si_of(b)
	var near := around(home, HOPS)
	if g.get("finds") != null:
		for c in g.finds.charts_at(home):
			out.append({"kind": "passage", "id": str(c.id), "title": g.finds.chart_title(c), "price": float(c.price), "si": -1})
	for si in near:
		if int(si) == home:
			continue
		var s := int(si)
		var sn := str(g.db.systems[s].name)
		if g.intel.level(s) < 2:
			out.append({"kind": "survey", "id": str(s), "title": "Survey of " + sn, "price": _price(VALUE.survey * rarity(s)), "si": s})
		var hidden := places(s)
		if not hidden.is_empty() and g.intel.level(s) >= 1:
			var reg: String = g.regions.name_of(str(g.galaxy.sys(s).region)) if g.get("regions") != null else ""
			out.append({"kind": "places", "id": str(s), "title": "%s site chart: %s (%d sites)" % [reg, sn, hidden.size()],
				"price": _price(VALUE.place * 0.6 * hidden.size() * rarity(s)), "si": s})
		var p: Dictionary = g.intel.prices(s)
		if g.intel.level(s) >= 1 and (p.is_empty() or bool(p.stale)):
			out.append({"kind": "prices", "id": str(s), "title": "Market prices at " + str(g.universe.station_name(s)), "price": _price(VALUE.prices * rarity(s)), "si": s})
	return out

## Hidden region places in a system you have not found: [[wi, poi]].
func places(si: int) -> Array:
	var out: Array = []
	if g.get("finds") == null or str(g.galaxy.sys(si).get("region", "")) == "":
		return out
	var sy: Dictionary = g.db.systems[si]
	for wi in range(int(sy.first), int(sy.first) + int(sy.count)):
		for p in g.discoveries.open(wi):
			if g.finds.hidden_kind(str(p.kind)) and not g.finds.place_seen(wi, p):
				out.append([wi, p])
	return out

## Buy an item from broker b's stock. Returns "" or why not.
func buy(b: String, kind: String, id: String) -> String:
	var item: Dictionary = {}
	for x in stock(b):
		if str(x.kind) == kind and str(x.id) == id:
			item = x
	if item.is_empty():
		return "Not for sale here"
	if kind == "passage":
		var why: String = g.finds.buy(id)
		if why == "":
			st().spent = float(st().get("spent", 0.0)) + float(item.price)
		return why
	var price := float(item.price)
	if float(g.S.credits) < price:
		return "Not enough credits"
	g.S.credits = float(g.S.credits) - price
	st().spent = float(st().get("spent", 0.0)) + price
	var src := "%s: %s" % [SRC, name_of(b)]
	var si := int(item.si)
	match kind:
		"survey":
			g.galaxy.reveal(si, 2, src)
		"places":
			for pr in places(si):
				var wi := int(pr[0])
				var p: Dictionary = pr[1]
				g.intel.learn("place", g.finds.place_key(wi, int(p.id)), si, src, {"wi": wi, "id": int(p.id), "kind": str(p.kind)})
		"prices":
			g.merchant.observe(si, src)
			g.intel.ver += 1
	if not g.smoke:
		g.notify("Bought from %s: %s" % [name_of(b), str(item.title)], COL)
	return ""

func career_line() -> String:
	var s := st()
	if float(s.get("earned", 0.0)) <= 0.0 and float(s.get("spent", 0.0)) <= 0.0:
		return ""
	return "Intel sold to brokers %s CR  //  bought %s CR" % [g.fmt(float(s.earned)), g.fmt(float(s.spent))]
