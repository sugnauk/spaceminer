extends RefCounted
## Jump routes as records (galaxy redesign 4.1): every route between two
## systems has a class, a drive fuel cost, a toll, a status and a known state,
## and jumps go through it. Reached as g.routes.
##
## Static data is db.routes (the atlas: tools/content_atlas.py); a seeded dev
## galaxy has only db.lanes, which become plain "lane" records here. Runtime
## state lives in the galaxy state (S.galaxy):
##   passages      {route id: true} hidden passages the player knows
##   route_block   {route id: {until, by}} blockades (until is play time)
##
## Status is one of:
##   open        usable
##   blockaded   shut by someone until a time (blockade(); conflict events,
##               task 9.4, will raise these)
##   closed      an unstable route outside its open window (data: unstable =
##               [open hours, closed hours] of play time)
##
## Known: an established route is known when the atlas marks it charted, or
## once you have surveyed either end (the Eastern Gulf lanes). A hidden
## passage is known only once discovered. Hidden passages are not jumpable
## yet: the jump drive and passage catches come with task 4.3.

## Per class: drive fuel multiplier on universe.DRIVE_JUMP and the toll (CR,
## scaled by hull size through payscale.cost_mult).
const CLASS := {
	"highway": {"name": "Highway", "fuel": 0.6, "toll": 60.0},
	"lane": {"name": "Lane", "fuel": 1.0, "toll": 0.0},
	"local": {"name": "Local route", "fuel": 0.8, "toll": 0.0},
	"passage": {"name": "Passage", "fuel": 1.5, "toll": 0.0},
	"corridor": {"name": "Restricted corridor", "fuel": 1.0, "toll": 0.0},
}
## Jumpable route classes. Passages and corridors open with tasks 4.3 and 6.1.
const HIDDEN_JUMPABLE := false

var g
var _src_routes = null
var _src_lanes = null
var _recs: Array = []
var _by_id := {}
var _by_pair := {}
var _adj: Array = []

func _init(game):
	g = game

# ----------------------------------------------------------------- index

func _index():
	if is_same(_src_routes, g.db.routes) and is_same(_src_lanes, g.db.lanes) and _adj.size() == g.db.systems.size():
		return
	_src_routes = g.db.routes
	_src_lanes = g.db.lanes
	_recs = []
	_by_id = {}
	_by_pair = {}
	_adj = []
	for i in range(g.db.systems.size()):
		_adj.append([])
	var src: Array = g.db.routes
	if src.is_empty():
		src = []
		for l in g.db.lanes:
			var a := int(l[0])
			var b := int(l[1])
			src.append({"id": "%d-%d" % [mini(a, b), maxi(a, b)], "ia": a, "ib": b, "cls": "lane", "hidden": false, "charted": true})
	for r in src:
		var a := int(r.ia)
		var b := int(r.ib)
		if a < 0 or b < 0 or a >= _adj.size() or b >= _adj.size():
			continue
		_recs.append(r)
		_by_id[str(r.id)] = r
		_by_pair[_pair(a, b)] = r
		_adj[a].append(r)
		_adj[b].append(r)

static func _pair(a: int, b: int) -> String:
	return "%d:%d" % [mini(a, b), maxi(a, b)]

func all() -> Array:
	_index()
	return _recs

func of(id: String) -> Dictionary:
	_index()
	return _by_id.get(id, {})

## The route record joining two systems ({} if none).
func between(a: int, b: int) -> Dictionary:
	_index()
	return _by_pair.get(_pair(a, b), {})

## Every route record touching a system.
func touching(si: int) -> Array:
	_index()
	return _adj[si] if si >= 0 and si < _adj.size() else []

static func other_end(r: Dictionary, si: int) -> int:
	return int(r.ib) if int(r.ia) == si else int(r.ia)

func _gs() -> Dictionary:
	var s: Dictionary = g.galaxy.state()
	if not s.has("passages") or not s.passages is Dictionary:
		s.passages = {}
	if not s.has("route_block") or not s.route_block is Dictionary:
		s.route_block = {}
	return s

func _now() -> float:
	return float(g.S.get("play_time", 0.0))

# ------------------------------------------------------------- properties

func cls(r: Dictionary) -> String:
	var c := str(r.get("cls", "lane"))
	return c if CLASS.has(c) else "lane"

func class_name_of(r: Dictionary) -> String:
	return str(CLASS[cls(r)].name)

## Drive fuel multiplier for crossing this route (data overrides the class).
func fuel_mult(r: Dictionary) -> float:
	return float(r.get("fuel", CLASS[cls(r)].fuel))

## Toll in credits for crossing this route with your current ship.
func toll(r: Dictionary) -> float:
	var base := float(r.get("toll", CLASS[cls(r)].toll))
	if base <= 0.0:
		return 0.0
	var m := 1.0
	if g.get("pay") != null:
		m = float(g.pay.cost_mult())
	return roundf(base * m)

# ------------------------------------------------------------- knowledge

func known(r: Dictionary) -> bool:
	if r.is_empty():
		return false
	if bool(r.get("hidden", false)):
		return _gs().passages.has(str(r.id))
	if bool(r.get("charted", true)):
		return true
	return g.galaxy.known(int(r.ia)) >= 2 or g.galaxy.known(int(r.ib)) >= 2

## Learn a hidden passage (explorer ping, chart purchase, contract...).
## Returns true when it was new.
func discover(id: String) -> bool:
	var r := of(id)
	if r.is_empty() or not bool(r.get("hidden", false)):
		return false
	var s := _gs()
	if s.passages.has(id):
		return false
	s.passages[id] = true
	if g.bus:
		g.bus.emit_event("route_discovered", {"id": id})
	return true

# ---------------------------------------------------------------- status

func status(r: Dictionary) -> String:
	if r.is_empty():
		return "closed"
	var b: Dictionary = _gs().route_block.get(str(r.id), {})
	if not b.is_empty():
		if float(b.get("until", 0.0)) > _now():
			return "blockaded"
		_gs().route_block.erase(str(r.id))
	if r.has("unstable") and not unstable_open(r, _now()):
		return "closed"
	return "open"

## Whether an unstable route is in its open window at a play time (seconds).
## The cycle's phase comes from the route id, so routes don't all flip at once.
func unstable_open(r: Dictionary, t: float) -> bool:
	var w: Array = r.get("unstable", [])
	if w.size() < 2:
		return true
	var op := float(w[0]) * 3600.0
	var cl := float(w[1]) * 3600.0
	if op + cl <= 0.0:
		return true
	var phase := float(hash(str(r.id)) % 1000) / 1000.0 * (op + cl)
	return fposmod(t + phase, op + cl) < op

## Seconds until an unstable route next changes state (0 if it is not unstable).
func unstable_flip_in(r: Dictionary, t: float) -> float:
	var w: Array = r.get("unstable", [])
	if w.size() < 2:
		return 0.0
	var op := float(w[0]) * 3600.0
	var cl := float(w[1]) * 3600.0
	var phase := float(hash(str(r.id)) % 1000) / 1000.0 * (op + cl)
	var u := fposmod(t + phase, op + cl)
	return op - u if u < op else op + cl - u

## Shut a route for a number of seconds of play time.
func blockade(id: String, secs: float, by := ""):
	if of(id).is_empty():
		return
	_gs().route_block[id] = {"until": _now() + secs, "by": by}

func lift(id: String):
	_gs().route_block.erase(id)

## Why a single route can't be crossed ("" when it can).
func lock(r: Dictionary) -> String:
	if r.is_empty():
		return "No route"
	if not known(r):
		return "Route not known"
	if bool(r.get("hidden", false)) and not HIDDEN_JUMPABLE:
		return "Needs a jump drive"
	match status(r):
		"blockaded":
			var b: Dictionary = _gs().route_block.get(str(r.id), {})
			var by := str(b.get("by", ""))
			var who := ""
			if by != "" and g.get("factions") != null:
				who = str(g.factions.def(by).get("short", by)) + " "
			return "%sblockade on the %s route" % [who, route_name(r)]
		"closed":
			return "The %s route is closed for now" % route_name(r)
	return ""

func usable(r: Dictionary) -> bool:
	return lock(r) == ""

## Systems one usable route away.
func neighbours(si: int) -> Array:
	var out: Array = []
	for r in touching(si):
		if usable(r):
			out.append(other_end(r, si))
	return out

func route_name(r: Dictionary) -> String:
	return "%s to %s" % [str(g.db.systems[int(r.ia)].name), str(g.db.systems[int(r.ib)].name)]

func status_text(r: Dictionary) -> String:
	match status(r):
		"blockaded":
			var s := int(ceil(float(_gs().route_block[str(r.id)].until) - _now()))
			return "Blockaded (%d:%02d left)" % [s / 60, s % 60]
		"closed":
			return "Closed, opens in %d min" % int(ceil(unstable_flip_in(r, _now()) / 60.0))
	return "Open"

# ----------------------------------------------------------------- paths

## Drive fuel multiplier total and tolls along a system path [a, ..., b].
## {fuel: sum of multipliers (one per route), toll: CR, legs: route records}
func path_cost(path: Array) -> Dictionary:
	var fuel := 0.0
	var tl := 0.0
	var legs: Array = []
	for i in range(path.size() - 1):
		var r := between(int(path[i]), int(path[i + 1]))
		legs.append(r)
		fuel += fuel_mult(r) if not r.is_empty() else 1.0
		tl += toll(r) if not r.is_empty() else 0.0
	return {"fuel": fuel, "toll": tl, "legs": legs}
