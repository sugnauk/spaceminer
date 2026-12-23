extends RefCounted
## Hidden routes and places found by play (galaxy redesign 7.2). Reached as
## g.finds.
##
## Routes: every hidden passage (and the Keth to Highbank corridor) carries
## its ways of being found as atlas data (`how`, tools/content_atlas.py
## _HOW). Any one of them reveals it through routes.discover(), which writes
## the intel record (careers/intel.gd) with where it came from. Until then a
## hidden route is invisible to the map, the system panel, the planner and
## every jump: they all ask intel.route_known().
##   scan      an explorer scanner ping in one of `at`, out past the belt
##             (explore.ping -> on_ping)
##   sweep     a jump drive's nav sweep from either end (routes.drive_sweep)
##   salvage   strip `n` hulks or claim `n` wrecks in `at`: survey logs
##             (salvage._stripped, discoveries.claim -> on_salvage)
##   contract  finish a contract of `kind` in one of `at` (bus "contract")
##   signal    scan a signal of one of `kinds` in one of `at`
##             (explore.resolve -> on_signal)
##   buy       buy the chart at `at`'s station for `price` CR: the CHARTS tab
##             of that station's contract board (charts_here / buy)
##   trust     a smuggler contact's trust reaches `min` (checked in step)
##   standing  a faction's rank reaches `rank` (checked in step)
##   drive     a jump drive of `tier` plots it (intel.route_known)
## The Keth to Highbank corridor is cleared for crossing at the same Concord
## rank that reveals it (CLEARANCE_RANK, routes.catch_lock).
##
## Places: the region-only points of interest (war wrecks, rich deposits,
## smuggler hideouts, void rifts; galaxy/discoveries.gd REGION_ONLY) stay off
## the minimap and the world view until found: a scanner ping in range, or
## flying within SIGHT_R of one. Each found place is a permanent intel record
## of kind "place" (key "wi:id"). Ordinary derelicts, caches and veins still
## show from the start.
##
## State: S.finds {logs: {system index: survey logs salvaged there}}.

const SIGHT_R := 600.0          # fly this close to a hidden place to see it
const CHECK_EVERY := 2.0        # seconds between standing and trust checks
const CLEARANCE_RANK := 4       # Concord rank that clears its restricted corridor
const COL := Color("#9fe8ff")

var g
var store_key := "finds"
var _t := 0.0

func _init(game):
	g = game

func connect_bus():
	g.bus.contract.connect(_on_contract)

func store_default() -> Dictionary:
	return {"logs": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.has("logs") or not s.logs is Dictionary:
		s.logs = {}
	return s

# ------------------------------------------------------------------ routes

## The ways a route is found ([] for an established route).
func ways(r: Dictionary) -> Array:
	return r.get("how", []) if bool(r.get("hidden", false)) else []

## Hidden routes not yet known.
func unknown() -> Array:
	return g.routes.all().filter(func(r): return bool(r.get("hidden", false)) and not g.intel.route_known(r))

func _at(w: Dictionary) -> Array:
	var at = w.get("at", [])
	var out: Array = []
	for k in ([at] if at is String else at):
		var si: int = g.db.system_by_key(str(k))
		if si >= 0:
			out.append(si)
	return out

## Reveal a hidden route: intel learns it, the far end shows on the map.
func reveal(r: Dictionary, src: String) -> bool:
	if not g.routes.discover(str(r.id), src):
		return false
	for e in [int(r.ia), int(r.ib)]:
		if g.galaxy.known(e) < 1:
			g.galaxy.reveal(e, 1, src)
	var what := "Restricted corridor" if g.routes.cls(r) == "corridor" else "Hidden passage"
	var line := "%s found (%s): %s" % [what, src, g.routes.route_name(r)]
	g.notify(line, COL)
	if g.get("news") != null:
		g.news.report("discovery", line, [int(r.ia), int(r.ib)], {"hist": true, "mine": true})
	return true

## Every unknown route with a way of this kind that `test` accepts.
func _try(by: String, src: String, test: Callable) -> Array:
	var out: Array = []
	for r in unknown():
		for w in ways(r):
			if str(w.get("by", "")) == by and test.call(w) and reveal(r, src):
				out.append(r)
				break
	return out

## An explorer scanner ping from pos at planet wi.
func on_ping(wi: int, pos: Vector2) -> Array:
	var si: int = g.db.system_of(wi)
	var rg: Dictionary = g.rocks.ring(wi)
	var edge: bool = pos.distance_to(rg.c) > float(rg.out)
	var got := _try("scan", "scanner ping", func(w): return edge and _at(w).has(si))
	reveal_places(wi, pos, g.explore.ping_range() if g.get("explore") != null else SIGHT_R, "scanner ping")
	g.dens.on_ping(wi, pos, g.explore.ping_range() if g.get("explore") != null else SIGHT_R)
	return got

## A hulk stripped or a wreck claimed at planet wi: a survey log.
func on_salvage(wi: int) -> Array:
	var si: int = g.db.system_of(wi)
	var k := str(si)
	st().logs[k] = int(st().logs.get(k, 0)) + 1
	var n := int(st().logs[k])
	return _try("salvage", "salvaged survey log", func(w): return _at(w).has(si) and n >= int(w.get("n", 1)))

## A signal of this kind scanned at planet wi.
func on_signal(kind: String, wi: int) -> Array:
	var si: int = g.db.system_of(wi)
	return _try("signal", "scanned signal", func(w): return _at(w).has(si) and (w.get("kinds", []) as Array).has(kind))

func _on_contract(info: Dictionary):
	if str(info.get("state", "")) != "done":
		return
	var wi := int(info.get("wi", g.S.current))
	var si: int = g.db.system_of(wi)
	var kind := str(info.get("kind", ""))
	_try("contract", "contract", func(w): return str(w.get("kind", "")) == kind and _at(w).has(si))

## Standing and trust ways: checked every few seconds.
func check_standing() -> Array:
	var got := _try("standing", "standing", func(w): return g.reputation.known(str(w.faction)) and g.reputation.rank(str(w.faction)) >= int(w.rank))
	if g.get("smuggling") != null:
		got += _try("trust", "smuggler contact", func(w): return g.smuggling.trust(str(w.contact)) >= int(w["min"]))
	return got

func step(dt: float):
	_t -= dt
	if _t > 0.0:
		return
	_t = CHECK_EVERY
	check_standing()

## Whether the Concord clears you through its restricted corridor.
func cleared() -> bool:
	return g.get("reputation") != null and g.reputation.rank("concord") >= CLEARANCE_RANK

# ------------------------------------------------------------------ charts

## Charts for sale at a system's station: [{id, price, via}] for hidden
## routes you don't know yet. The listing never names the route's ends.
func charts_at(si: int) -> Array:
	var out: Array = []
	for r in unknown():
		for w in ways(r):
			if str(w.get("by", "")) == "buy" and _at(w).has(si):
				out.append({"id": str(r.id), "price": float(w.get("price", 0.0)), "via": str(r.get("via", ""))})
	return out

func charts_here() -> Array:
	if g.get("fuel") != null and not g.fuel.at_station():
		return []
	return charts_at(g.db.system_of(int(g.S.current)))

## The listing's title: the region it runs through, never its ends.
func chart_title(c: Dictionary) -> String:
	var via := str(c.get("via", ""))
	var reg: String = g.regions.name_of(via) if via != "" and g.get("regions") != null else ""
	return "Unlisted passage chart" + (" through " + reg if reg != "" else "")

func buy(id: String) -> String:
	var c: Dictionary = {}
	for x in charts_here():
		if str(x.id) == id:
			c = x
	if c.is_empty():
		return "Not for sale here"
	if float(g.S.credits) < float(c.price):
		return "Not enough credits"
	g.S.credits = float(g.S.credits) - float(c.price)
	reveal(g.routes.of(id), "bought chart")
	return ""

# ------------------------------------------------------------------ places

static func place_key(wi: int, id: int) -> String:
	return "%d:%d" % [wi, id]

## Whether a point of interest is hidden until found (region-only kinds).
func hidden_kind(kind: String) -> bool:
	return g.discoveries.REGION_ONLY.has(kind)

func place_seen(wi: int, p: Dictionary) -> bool:
	return not hidden_kind(str(p.kind)) or g.intel.knows("place", place_key(wi, int(p.id)))

## Learn every hidden place within reach of pos at planet wi.
func reveal_places(wi: int, pos: Vector2, reach: float, src: String) -> int:
	var n := 0
	for p in g.discoveries.open(wi):
		if place_seen(wi, p) or pos.distance_to(p.p) > reach:
			continue
		g.intel.learn("place", place_key(wi, int(p.id)), g.db.system_of(wi), src, {"wi": wi, "id": int(p.id), "kind": str(p.kind)})
		n += 1
		if not g.smoke:
			g.notify("%s found: %s" % [str(g.discoveries.KINDS[p.kind].name), str(g.db.planets[wi].name)], Color(g.discoveries.KINDS[p.kind].col))
	return n
