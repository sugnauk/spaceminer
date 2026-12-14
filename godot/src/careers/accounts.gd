extends RefCounted
## Station accounts (v0.47): income from gameplay, not from waiting.
##
## Colony taxes, belt royalties, unescorted trade-route sales and (v0.59)
## assay lab fees and research colonies' patent licences no longer
## land in your wallet on their own. They pile up in the account of your
## station at that planet, and you collect in person: fly to the station (or
## its ore drop zone) and the terminal pays out. Each source only holds
## HOLD_MINUTES of income, so leaving the game running or flying elsewhere
## for an hour earns no more than a short trip would. Nothing accrues
## offline (save.gd offline()).
##
## Trade routes keep their own cap: freighters wait at port once a route has
## trade.HOLD_TRIPS trips unclaimed (trade.gd).
##
## State: S.accounts {held: {"<wi>": {tax, royalty, trade}}, collected, capped}.

var g
var store_key := "accounts"

const HOLD_MINUTES := 10.0
const SOURCES := ["tax", "royalty", "trade", "assay"]
const NAMES := {"tax": "colony taxes", "royalty": "belt royalties", "trade": "trade sales", "assay": "assay fees"}

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"held": {}, "collected": 0.0, "capped": 0.0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

## The account of your station at planet wi: {tax, royalty, trade}.
func account(wi: int) -> Dictionary:
	var h: Dictionary = st().held
	if not h.has(str(wi)):
		h[str(wi)] = {"tax": 0.0, "royalty": 0.0, "trade": 0.0}
	return h[str(wi)]

func held(wi: int) -> float:
	var a: Dictionary = st().held.get(str(wi), {})
	var n := 0.0
	for k in a:
		n += float(a[k])
	return n

func held_total() -> float:
	var n := 0.0
	for k in st().held:
		n += held(int(k))
	return n

## Pay into a station account. `rate` is the source's income per second, so
## the account holds at most HOLD_MINUTES of it; trade passes its own cap.
## Returns what was actually held (the rest is lost).
func deposit(wi: int, src: String, amount: float, rate := 0.0, cap := -1.0) -> float:
	if amount <= 0.0:
		return 0.0
	var a := account(wi)
	if cap < 0.0:
		cap = maxf(0.0, rate) * HOLD_MINUTES * 60.0
	var room := maxf(0.0, cap - float(a.get(src, 0.0)))
	var put := minf(amount, room)
	a[src] = float(a.get(src, 0.0)) + put
	if amount > put:
		st().capped = float(st().capped) + amount - put
	return put

func full(wi: int, src: String, rate: float) -> bool:
	var a: Dictionary = st().held.get(str(wi), {})
	return float(a.get(src, 0.0)) >= maxf(0.0, rate) * HOLD_MINUTES * 60.0 - 0.01

## Collect a station's account into your wallet. Returns the credits paid.
func collect(wi: int, quiet := false) -> float:
	var a: Dictionary = st().held.get(str(wi), {})
	if a.is_empty():
		return 0.0
	var total := 0.0
	var parts: Array = []
	for k in SOURCES:
		var v := float(a.get(k, 0.0))
		if v >= 1.0:
			parts.append("%s %s" % [NAMES[k], g.fmt(v)])
		total += v
		a[k] = 0.0
	if total <= 0.0:
		return 0.0
	g.earn(total)
	st().collected = float(st().collected) + total
	if g.get("trade") != null:
		g.trade.on_collected(wi)
	if not quiet and total >= 1.0:
		g.notify("Station account collected: +%s CR (%s)" % [g.fmt(total), ", ".join(parts)], Color("#ffd27a"))
		if g.get("audio") != null:
			g.audio.play("deliver", Vector2.ZERO)
	return total

## Live play: belt royalties pay into each cleared planet's account, and
## docking at your station collects it.
func step(dt: float):
	for i in range(g.S.worlds.size()):
		if not g.S.worlds[i].done:
			continue
		var r: float = g.royalty_of(i)
		deposit(i, "royalty", r * dt, r)
	var wi := int(g.S.current)
	if held(wi) > 0.0 and g.fuel != null and g.fuel.at_station():
		collect(wi)
