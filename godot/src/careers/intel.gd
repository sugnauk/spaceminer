extends RefCounted
## Intel store (galaxy 7.1): one API for everything the player knows.
##
## Every piece of knowledge is a record:
##   {id, kind, key, si, src, t, ttl, conf, value, data}
##     kind   what it is (see KINDS)
##     key    what it is about (a system index, a route id, a signal id)
##     si     the system it belongs to (-1 for none)
##     src    where it came from ("visit", "nav beacon", "jump drive",
##            "charting", "scanner ping", "starting charts", a broker...)
##     t      play time it was learned (0 for what you started with)
##     ttl    seconds it stays good; 0 = permanent, never expires
##     conf   0..1 how far to trust it now (timed intel fades with age)
##     value  0 here; what a broker pays is careers/brokers.gd worth()
##     data   kind-specific detail
##
## Knowledge reuses the stores that already keep it (GALAXY_ARCHITECTURE
## 3.3): intel wraps them instead of copying them.
##   chart     S.galaxy.known {si: 1 charted | 2 surveyed}       permanent
##   passage   S.galaxy.passages (+ jump drive plotted passages)  permanent
##   sighting  S.galaxy.seen: when your own eyes last saw a system permanent
##   prices    merchant readings (merchant.known)                  timed: STALE
##   signal    explorer contacts (explore found/fix)              permanent
## Anything else (bought charts, tips, smuggling routes, later tasks) is a
## stored record in S.intel.recs, learned with learn(); a timed stored
## record is pruned once it expires.
##
## The map, its system panel, the territory borders and the route planner
## read knowledge only through here (level, route_known, seen_age, sig).
##
## State: S.intel (store): recs {id: record} and meta {id: {src, t}}, the
## source and time of wrapped knowledge as it was learned (older saves have
## none: their charts read as "starting charts" at time 0).

var g
var store_key := "intel"

const KINDS := ["chart", "passage", "sighting", "prices", "signal"]
const WRAPPED := {"chart": true, "passage": true, "sighting": true, "prices": true, "signal": true}
const START_SRC := "starting charts"
const FADE := 0.5            # timed intel keeps this much confidence at the end of its life
const STALE_CONF := 0.25     # and this much once past it (wrapped prices: shown as stale)

var ver := 0                 # bumps whenever stored intel changes (planner cache)

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"recs": {}, "meta": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	for k in ["recs", "meta"]:
		if not s.has(k) or not s[k] is Dictionary:
			s[k] = {}
	return s

func _now() -> float:
	return float(g.S.get("play_time", 0.0))

## Note where and when wrapped knowledge came from (galaxy.reveal,
## routes.discover). Only the first learning counts unless it rose a level.
func note(kind: String, key, src: String):
	var id := "%s:%s" % [kind, str(key)]
	st().meta[id] = {"src": src if src != "" else START_SRC, "t": _now()}
	ver += 1

# ------------------------------------------------------------- shortcuts

## How well a system is known: 0 a star only, 1 charted, 2 surveyed.
func level(si: int) -> int:
	if si < 0:
		return 0
	return g.galaxy.known(si)

func charted(si: int) -> bool:
	return level(si) >= 1

func surveyed(si: int) -> bool:
	return level(si) >= 2

## Whether you know a jump route: an established route the atlas marks
## charted, or one with a surveyed end; a hidden passage once found or
## plotted by a jump drive of its tier. routes.known() forwards here.
func route_known(r: Dictionary) -> bool:
	if r.is_empty():
		return false
	if bool(r.get("hidden", false)):
		if int(r.get("drive", 0)) > 0 and g.routes.drive_tier() >= int(r.drive):
			return true
		return g.galaxy.state().get("passages", {}).has(str(r.id))
	if bool(r.get("charted", true)):
		return true
	return surveyed(int(r.ia)) or surveyed(int(r.ib))

## Seconds since you last saw a system yourself, -1 if never.
func seen_age(si: int) -> float:
	return g.galaxy.seen_age(si)

## Last known prices at a station: {t, age, stale, prices} or {}.
func prices(si: int) -> Dictionary:
	if g.get("merchant") == null:
		return {}
	return g.merchant.known(si)

## A value that changes whenever what you know about the map changes:
## charts, passages, drive range and stored intel (the planner's cache key).
func sig() -> int:
	var gs: Dictionary = g.galaxy.state()
	return hash([gs.known.hash(), gs.get("passages", {}).hash(), g.routes.drive_tier(), st().recs.size(), ver])

# ---------------------------------------------------------------- records

func _rec(kind: String, key, si: int, src: String, t: float, ttl: float, conf: float, data := {}, value := 0.0) -> Dictionary:
	return {"id": "%s:%s" % [kind, str(key)], "kind": kind, "key": key, "si": si, "src": src, "t": t, "ttl": ttl,
		"conf": conf, "value": value, "data": data}

func _meta(kind: String, key) -> Dictionary:
	return st().meta.get("%s:%s" % [kind, str(key)], {"src": START_SRC, "t": 0.0})

## One record by kind and key ({} if you don't know it). Wrapped kinds are
## read live from their stores; anything else from S.intel.recs.
func rec(kind: String, key) -> Dictionary:
	match kind:
		"chart":
			var si := int(key)
			var lv := level(si)
			if lv <= 0:
				return {}
			var m := _meta("chart", si)
			return _rec("chart", si, si, str(m.src), float(m.t), 0.0, 1.0, {"level": lv})
		"passage":
			var r: Dictionary = g.routes.of(str(key))
			if r.is_empty() or not bool(r.get("hidden", false)) or not route_known(r):
				return {}
			var m := _meta("passage", key)
			var src := str(m.src)
			if not g.galaxy.state().get("passages", {}).has(str(key)):
				src = "jump drive"          # plotted by the drive, not found
			return _rec("passage", str(key), int(r.ia), src, float(m.t), 0.0, 1.0, {"ia": int(r.ia), "ib": int(r.ib)})
		"sighting":
			var si := int(key)
			var age := seen_age(si)
			if age < 0.0:
				return {}
			return _rec("sighting", si, si, "visit", _now() - age, 0.0, 1.0)
		"prices":
			var si := int(key)
			var p := prices(si)
			if p.is_empty():
				return {}
			var r := _rec("prices", si, si, str(p.get("src", "visit")), float(p.t), float(g.merchant.STALE), 1.0, {"prices": p.prices})
			r.conf = confidence(r)
			return r
		"signal":
			if g.get("explore") == null or not g.explore.found(str(key)):
				return {}
			var s: Dictionary = g.explore.signal_of(str(key))
			if s.is_empty():
				return {}
			var wi := int(s.wi)
			var dbt: float = g.explore.doubt(str(key))
			return _rec("signal", str(key), g.db.system_of(wi), "scanner ping", 0.0, 0.0,
				1.0 if dbt <= 0.0 else clampf(1.0 - dbt / 600.0, 0.2, 0.9),
				{"wi": wi, "kind": str(s.kind), "name": str(s.get("name", "")), "locked": dbt <= 0.0, "done": g.explore.done(str(key))})
	var out: Dictionary = st().recs.get("%s:%s" % [kind, str(key)], {})
	if out.is_empty() or expired(out):
		return {}
	out = out.duplicate()
	out.conf = confidence(out)
	return out

func knows(kind: String, key) -> bool:
	return not rec(kind, key).is_empty()

## Every record of a kind ("" for all), optionally only those about one
## system. Wrapped kinds are listed from their stores.
func records(kind := "", si := -1) -> Array:
	var out: Array = []
	var kinds: Array = [kind] if kind != "" else KINDS + _stored_kinds()
	for k in kinds:
		for key in _keys(str(k), si):
			var r := rec(str(k), key)
			if not r.is_empty() and (si < 0 or int(r.si) == si):
				out.append(r)
	return out

func _stored_kinds() -> Array:
	var ks := {}
	for id in st().recs:
		var k := str(st().recs[id].kind)
		if not WRAPPED.has(k):
			ks[k] = true
	return ks.keys()

func _keys(kind: String, si: int) -> Array:
	match kind:
		"chart", "sighting", "prices":
			if si >= 0:
				return [si]
			return range(g.db.systems.size())
		"passage":
			var out: Array = []
			for r in g.routes.all():
				if bool(r.get("hidden", false)):
					out.append(str(r.id))
			return out
		"signal":
			if g.get("explore") == null:
				return []
			return g.explore.st().found.keys()
	var out: Array = []
	for id in st().recs:
		var r: Dictionary = st().recs[id]
		if str(r.kind) == kind:
			out.append(r.key)
	return out

## Learn (or refresh) a stored record. A newer or better record replaces an
## older one; a weaker, older one is ignored. Returns the record kept.
func learn(kind: String, key, si: int, src: String, data := {}, ttl := 0.0, conf := 1.0, value := 0.0) -> Dictionary:
	var id := "%s:%s" % [kind, str(key)]
	var old: Dictionary = st().recs.get(id, {})
	var r := _rec(kind, key, si, src, _now(), maxf(0.0, ttl), clampf(conf, 0.0, 1.0), data, value)
	if not old.is_empty() and permanent(old) and (ttl > 0.0 or conf < float(old.conf)):
		return old              # never trade a permanent record for a weaker one
	prune()
	st().recs[id] = r
	ver += 1
	if g.bus:
		g.bus.emit_event("intel_learned", {"id": id, "kind": kind, "si": si, "src": src})
	return r

func forget(kind: String, key):
	if st().recs.erase("%s:%s" % [kind, str(key)]):
		ver += 1

# ---------------------------------------------------------------- age

func age(r: Dictionary) -> float:
	return maxf(0.0, _now() - float(r.get("t", 0.0)))

func permanent(r: Dictionary) -> bool:
	return float(r.get("ttl", 0.0)) <= 0.0

## Timed intel expires once its ttl has passed; permanent never does.
func expired(r: Dictionary) -> bool:
	return not permanent(r) and age(r) > float(r.ttl)

## Seconds of good life left (INF for permanent, 0 once expired).
func left(r: Dictionary) -> float:
	if permanent(r):
		return INF
	return maxf(0.0, float(r.ttl) - age(r))

## How far to trust a record now: permanent intel keeps its confidence;
## timed intel fades linearly to FADE of it over its life, then to
## STALE_CONF once past it.
func confidence(r: Dictionary) -> float:
	var c := float(r.get("conf", 1.0))
	if permanent(r):
		return c
	if expired(r):
		return c * STALE_CONF
	return c * lerpf(1.0, FADE, age(r) / float(r.ttl))

## Drop expired stored records (run on every learn, so the save stays
## small). Returns how many went.
func prune() -> int:
	var gone: Array = []
	for id in st().recs:
		if expired(st().recs[id]):
			gone.append(id)
	for id in gone:
		st().recs.erase(id)
	if not gone.is_empty():
		ver += 1
	return gone.size()

## "2 min ago" style age text for panels.
func age_text(r: Dictionary) -> String:
	var a := age(r)
	if a < 60.0:
		return "just now"
	if a < 3600.0:
		return "%d min ago" % int(a / 60.0)
	return "%d h ago" % int(a / 3600.0)
