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
##               task 9.4, galaxy/conflicts.gd, raise these from the sim)
##   closed      an unstable route outside its open window (data: unstable =
##               [open hours, closed hours] of play time)
##
## Known: an established route is known when the atlas marks it charted, or
## once you have surveyed either end (the Eastern Gulf lanes). A hidden
## passage is known only once discovered (or plotted by a jump drive).
##
## Task 4.3: a known passage is usable, with its catch (atlas data, see
## tools/content_atlas.py _FX): max_cls hull limit, stabiliser, drive tier,
## and on crossing an ambush chance, hull wear and a slower recharge. A jump
## drive (an aux item: jump tier, jrange, spool) also jumps straight to any
## system within its range, no route needed (drive_jump()); it marks the
## systems in range on the map and pings passages flagged ping. Task 7.2
## (galaxy/finds.gd): the other ways to find a hidden route come from atlas
## data; the restricted corridor needs Concord clearance (Trusted rank).

## Per class: drive fuel multiplier on universe.DRIVE_JUMP and the toll (CR,
## scaled by hull size through payscale.cost_mult).
const CLASS := {
	"highway": {"name": "Highway", "fuel": 0.6, "toll": 60.0},
	"lane": {"name": "Lane", "fuel": 1.0, "toll": 0.0},
	"local": {"name": "Local route", "fuel": 0.8, "toll": 0.0},
	"passage": {"name": "Passage", "fuel": 1.5, "toll": 0.0},
	"corridor": {"name": "Restricted corridor", "fuel": 1.0, "toll": 0.0},
	"line": {"name": "Freight line", "fuel": 0.0, "toll": 0.0},      # yours: galaxy/old_line.gd
}
## Known hidden passages are jumpable (task 4.3). Corridors open with 6.1.
const HIDDEN_JUMPABLE := true
## A slow passage's catch: the drive recharge it leaves you with, times its
## "slow" (kept at the old two minutes when 4.6 cut the normal recharge).
const SLOW_RECHARGE := 120.0
## Drive fuel multiplier per galaxy unit of an off-lane drive jump (on top of
## the passage class's 1.5), with a lane's length (0.2) as the minimum.
const DRIVE_LANE := 0.2
## Hull classes, small to big, for max_cls and wear.
const HULL_ORDER := ["S", "M", "L", "XL", "X"]

var g
var _src_routes = null
var _src_lanes = null
var _recs: Array = []
var _by_id := {}
var _by_pair := {}
var _adj: Array = []
var _line := ""                # the lanes of the old line the index was made with

func _init(game):
	g = game

# ----------------------------------------------------------------- index

func _index():
	var line: String = g.line.key() if g.get("line") != null else ""
	if is_same(_src_routes, g.db.routes) and is_same(_src_lanes, g.db.lanes) and _adj.size() == g.db.systems.size() and line == _line:
		return
	_line = line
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
	if line != "":
		_add_line()

## The freight line's own lanes. Where a route is there already it stays as it
## is, only free for you. They are not in all(): nobody else flies, taxes, raids
## or blockades them.
func _add_line():
	for l in g.line.lanes():
		var a := int(l[0])
		var b := int(l[1])
		var was: Dictionary = _by_pair.get(_pair(a, b), {})
		var r := {"id": "line:%d-%d" % [mini(a, b), maxi(a, b)], "ia": a, "ib": b, "cls": "line", "hidden": false, "charted": true}
		if not was.is_empty() and not bool(was.get("hidden", false)):
			r = was.duplicate()
			r.merge({"fuel": 0.0, "toll": 0.0, "line": true}, true)
		if not was.is_empty():
			_adj[a].erase(was)
			_adj[b].erase(was)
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

## Whether you know a route: asks the intel store (careers/intel.gd),
## which owns every rule about what the player knows.
func known(r: Dictionary) -> bool:
	return g.intel.route_known(r)

## Learn a hidden passage (explorer ping, chart purchase, contract...).
## Returns true when it was new.
func discover(id: String, src := "found") -> bool:
	var r := of(id)
	if r.is_empty() or not bool(r.get("hidden", false)):
		return false
	var s := _gs()
	if s.passages.has(id):
		return false
	s.passages[id] = true
	if g.get("intel") != null:
		g.intel.note("passage", id, src)
	if g.bus:
		g.bus.emit_event("route_discovered", {"id": id, "src": src})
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
	var c := catch_lock(r)
	if c != "":
		return c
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

# ------------------------------------------------- passage catches (4.3)

func _hull_cls() -> String:
	return str(g.db.hull(int(g.S.get("hull_id", 0))).get("cls", "S"))

static func cls_rank(c: String) -> int:
	return maxi(0, HULL_ORDER.find(c))

## Why the ship can't take a route because of its catch ("" when it can).
func catch_lock(r: Dictionary) -> String:
	if cls(r) == "corridor" and not (g.get("finds") != null and g.finds.cleared()):
		return "Restricted corridor: needs Concord clearance (Trusted)"
	if r.has("max_cls") and cls_rank(_hull_cls()) > cls_rank(str(r.max_cls)):
		return "Too big for this passage (%s hulls or smaller)" % str(r.max_cls)
	if int(r.get("drive", 0)) > drive_tier():
		return "Needs a long-range jump drive" if int(r.drive) >= 2 else "Needs a jump drive"
	if (bool(r.get("stabiliser", false)) or maelstrom(int(r.ia)) or maelstrom(int(r.ib))) and not has_stabiliser():
		return "Gravity shear: needs a gravity stabiliser"
	return ""

## A crossing has just started along these legs: roll the catches. Returns
## the text of what happened ("" for nothing).
func cross(legs: Array, to_wi: int, roll := -1.0) -> String:
	var said: Array = []
	var slow := 1.0
	for r in legs:
		if r.is_empty() or not bool(r.get("hidden", false)):
			continue
		if float(r.get("wear", 0.0)) > 0.0 and cls_rank(_hull_cls()) >= cls_rank("L") and g.get("combat") != null:
			var mx: float = g.combat.flag_max()
			g.S.flag_hp = maxf(1.0, g.combat.flag_hp() - mx * float(r.wear))
			said.append("the passage strained the hull")
		slow = maxf(slow, float(r.get("slow", 1.0)))
		var amb := float(r.get("ambush", 0.0))
		if amb > 0.0 and g.get("travel_events") != null:
			var x: float = roll if roll >= 0.0 else g.travel_events.rng.randf()
			if x < amb and g.travel_events.lock() == "" and not g.travel_events.first_trip():
				g.travel_events.queue("ambush", to_wi)
				said.append("pirates were waiting on the far side")
	if slow > 1.0 and g.get("universe") != null:
		var st: Dictionary = g.universe.st()
		var left := maxf(0.0, float(st.get("ls_ready", 0.0)) - _now())
		st.ls_ready = _now() + maxf(left, SLOW_RECHARGE) * slow
		said.append("the slow passage drains the drive")
	return ", ".join(said)

# ----------------------------------------------------- jump drive (4.3)

## The fitted jump drive item ({} when none).
func drive_item() -> Dictionary:
	if g.get("ship") == null:
		return {}
	var e: Dictionary = g.ship.E("aux")
	return e if int(e.get("jump", 0)) > 0 else {}

func drive_tier() -> int:
	return int(drive_item().get("jump", 0))

func drive_range() -> float:
	return float(drive_item().get("jrange", 0.0))

func has_stabiliser() -> bool:
	return g.get("ship") != null and g.ship.E("aux").has("stabiliser")

func maelstrom(si: int) -> bool:
	return si >= 0 and si < g.db.systems.size() and str(g.db.systems[si].get("region", "")) == "maelstrom"

func dist(a: int, b: int) -> float:
	return Vector2(g.db.systems[a].pos).distance_to(Vector2(g.db.systems[b].pos))

## Why the fitted jump drive can't jump a -> b directly ("" when it can).
func drive_lock(a: int, b: int) -> String:
	if a == b:
		return "You are here"
	if drive_tier() <= 0:
		return "No jump drive fitted"
	var d := dist(a, b)
	if d > drive_range() + 0.0001:
		return "Out of jump drive range (%.2f of %.2f)" % [d, drive_range()]
	if (maelstrom(a) or maelstrom(b)) and not has_stabiliser():
		return "Gravity shear: needs a gravity stabiliser"
	return ""

## Drive fuel multiplier of a direct drive jump a -> b (times DRIVE_JUMP).
func drive_fuel(a: int, b: int) -> float:
	return float(CLASS.passage.fuel) * maxf(1.0, dist(a, b) / DRIVE_LANE)

func spool_time() -> float:
	return float(drive_item().get("spool", 0.0))

## Systems within jump drive range of a system (not counting itself).
func in_drive_range(si: int) -> Array:
	var out: Array = []
	var rg := drive_range()
	if rg <= 0.0:
		return out
	for j in range(g.db.systems.size()):
		if j != si and dist(si, j) <= rg + 0.0001:
			out.append(j)
	return out

## The jump drive's nav sweep from a system: mark the systems in range on the
## map, and find any ping passage that starts here. Returns passages found.
func drive_sweep(si: int) -> Array:
	var found: Array = []
	if drive_tier() <= 0 or si < 0:
		return found
	for j in in_drive_range(si):
		if g.galaxy.known(j) < 1:
			g.galaxy.reveal(j, 1, "jump drive")
	for r in touching(si):
		if bool(r.get("ping", false)) and discover(str(r.id), "nav sweep"):
			found.append(r)
			g.galaxy.reveal(other_end(r, si), 1, "jump drive")
	return found
