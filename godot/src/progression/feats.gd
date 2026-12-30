extends RefCounted
## Expanded achievements (v0.27, issue #109): about seventy achievements
## across every career and loop, tiered bronze / silver / gold.
##
## The definitions live in content.json (ACHIEVEMENTS, written from
## tools/content_codex.py): each new one names a metric and a goal. This file
## reads every metric from the counters the careers already keep in their
## stores (ladder, law, merc, merchant, salvage, explore, roles, crafting,
## travel events...) plus the few the codex counts itself from bus
## events (kills, warlords). Nothing here changes another system's state.
##
## check() runs once a second (codex.gd) and unlocks through
## progress.unlock_achievement, which gives the toast.
## Older saves keep every achievement they had (same keys in S.achievements);
## achievements their counters already earned are granted quietly on the
## first check after loading (silent), so nobody gets thirty toasts at once.

const Suits := preload("res://src/onfoot/suits.gd")
const TIER_COL := {"bronze": Color("#d9a58c"), "silver": Color("#c9d6e3"), "gold": Color("#ffcf4a")}
const TIER_NAMES := {"bronze": "Bronze", "silver": "Silver", "gold": "Gold"}
## Fallback category (since v0.79 every achievement names its own).
const OLD_CAT := "Corporation"
const CAT_ORDER := ["Combat", "Bounties & law", "Mining", "Trade & hauling", "Salvage & exploration", "Underworld",
	"Crew & rescue", "Bosses & giants", "Games & nights out", "Crafting & home", "Reputation", "Travel", "Ships", OLD_CAT]   # OLD_CAT: unused fallback

## Every metric metric() understands (plus ladder_<rung>).
const METRICS := ["warlords", "kills", "sites_cleared", "ground", "ground_illegal", "bounties", "escorts", "boarded", "hunters",
	"served", "escapes", "rocks", "mined", "surveyed", "plot_mined", "hauls", "profit", "salvaged", "satellites", "debris", "boxes", "charted", "signals",
	"data_sold", "codex", "codex_left", "smuggled", "rescued", "crew_missions", "revives", "crafted", "cooked", "blueprints",
	"base_modules", "base_kinds", "decor_placed", "companions", "rep_best", "rep_friends", "tev_rescues", "tev_won", "tev_escaped",
	"tev_derelicts", "tev_storms", "tev_kinds", "ships", "ship_large", "ship_capital", "makers",
	"bosses", "giants", "deep", "cards_won", "cups", "cups_captains", "casino_wins", "arcade", "festivals", "heists",
	"casino_heist", "hands", "captains", "captains_saved", "exhibits", "shelves", "full_sets"]

var g
var cache := {}        # metric -> value, rebuilt each check

func _init(game):
	g = game

static func cat_of(a: Dictionary) -> String:
	return str(a.get("cat", OLD_CAT))

static func tier_of(a: Dictionary) -> String:
	return str(a.get("tier", ""))

func all() -> Array:
	return g.db.data.ACHIEVEMENTS

func by_key(key: String) -> Dictionary:
	for a in all():
		if str(a.key) == key:
			return a
	return {}

func unlocked(key: String) -> bool:
	return bool(g.S.get("achievements", {}).get(key, false))

func count_unlocked() -> int:
	var n := 0
	for a in all():
		if unlocked(str(a.key)):
			n += 1
	return n

func categories() -> Array:
	var out: Array = []
	for c in CAT_ORDER:
		for a in all():
			if cat_of(a) == c:
				out.append(c)
				break
	return out

# ---------------------------------------------------------------- metrics

func _store(key: String) -> Dictionary:
	var s = g.S.get(key)
	return s if s is Dictionary else {}

func _n(d: Dictionary, k: String) -> float:
	var v = d.get(k, 0)
	if v is Dictionary or v is Array:
		return float(v.size())
	return float(v) if (v is int or v is float) else 0.0

func _stat(k: String) -> float:
	return _n(_store("stats"), k)

## The current value of a metric (achievement goals compare against this).
func metric(m: String) -> float:
	if cache.has(m):
		return float(cache[m])
	var v := _metric(m)
	cache[m] = v
	return v

func _metric(m: String) -> float:
	if m.begins_with("ladder_"):
		var d = _store("ladder").get("done", [])
		var r := int(m.substr(7))
		return float(d[r]) if d is Array and r < d.size() else 0.0
	var cx: Dictionary = _store("codex")
	match m:
		"warlords": return _n(cx, "warlords")
		"kills": return maxf(_n(cx, "kills"), _n(_store("pilot"), "kills"))
		"sites_cleared": return _n(_store("pilot"), "sites_cleared")
		"ground": return _n(_store("ground"), "done")
		"ground_illegal": return _n(_store("ground"), "done_illegal")
		"bounties": return _n(_store("merc"), "bounties")
		"escorts": return _n(_store("merc"), "escorts")
		"boarded": return _n(_store("merc"), "boarded")
		"hunters": return _n(_store("law"), "hunters_killed")
		"served": return _n(_store("law"), "served")
		"escapes": return _n(_store("law"), "escapes")
		"rocks": return _stat("rocks")
		"mined": return _stat("mined")
		"surveyed": return _n(_store("plots"), "surveyed")
		"plot_mined": return _n(_store("plots"), "mined")
		"hauls": return _n(_store("merchant"), "delivered")
		"profit": return _n(_store("merchant"), "profit")
		"salvaged": return maxf(_stat("salvaged"), _n(_store("salvage"), "stripped"))
		"satellites": return _n(_store("junk"), "sats")
		"debris": return _n(_store("junk"), "bits")
		"boxes": return _n(_store("salvage"), "boxes")
		"charted": return _n(_store("explore"), "charted")
		"signals": return _n(_store("explore"), "found")
		"data_sold": return _n(_store("explore"), "sold")
		"codex": return float(g.codex.count()) if g.get("codex") != null else 0.0
		"codex_left": return float(g.codex.total() - g.codex.count()) if g.get("codex") != null else 1.0
		"smuggled": return _n(_store("contraband"), "earned")
		"rescued": return _n(_store("roles"), "rescued")
		"crew_missions": return _n(_store("roles"), "missions")
		"revives": return _n(_store("roles"), "revives")
		"crafted": return _n(_store("crafting"), "made")
		"cooked": return _n(_store("crafting"), "cooked")
		"blueprints": return _n(_store("crafting"), "bps")
		"base_modules": return float(_base_cells().size() - _base_cells().filter(func(c): return str(c.get("key", "")) == "core").size())
		"base_kinds": return float(_base_kinds())
		"decor_placed": return _n(_store("decor"), "placed")
		"companions": return _n(_store("companions"), "list")
		"rep_best": return float(_rep_best())
		"rep_friends": return float(_rep_count(3))
		"tev_rescues": return _n(_store("travel_events"), "rescues")
		"tev_won": return _n(_store("travel_events"), "won")
		"tev_escaped": return _n(_store("travel_events"), "escaped")
		"tev_derelicts": return _n(_store("travel_events"), "derelicts")
		"tev_storms": return _n(_store("travel_events"), "storms")
		"tev_kinds": return float(_tev_kinds())
		"ships": return float(_owned().size())
		"ship_large": return float(_owned().filter(func(i): return str(g.db.hull(i).cls) == "L").size())
		"ship_capital": return float(_owned().filter(func(i): return str(g.db.hull(i).cls) in ["XL", "X"]).size())
		"makers": return float(_makers_owned().size())
		"bosses": return float(_dict(_store("bosses"), "wins").size())
		"giants":
			var got := {}
			for k in _dict(_store("giants"), "kills"):
				got[{"stone": "ray", "spotted": "ray"}.get(str(k), str(k))] = true
			return float(got.size())
		"deep": return float(_dict(_store("dhunts"), "kills").size())
		"cards_won":
			var n := 0
			for l in _dict(_store("broadside"), "tally").values():
				n += int(l[0])
			return float(n)
		"cups":
			var n := 0
			for v in _dict(_dict(_store("broadside"), "cup"), "won").values():
				n += int(v)
			return float(n)
		"cups_captains": return _n(_dict(_dict(_store("broadside"), "cup"), "won"), "captains")
		"casino_wins":      # tally: game -> [put on, given back, best single win]
			return float(_dict(_store("casino"), "tally").values().filter(func(l): return float(l[2]) > 0.0).size())
		"arcade": return _n(_store("arcade"), "tried")
		"festivals": return float(_dict(_store("festivals"), "best").values().filter(func(v): return int(v) > 0).size())
		"heists": return _n(_store("heists"), "done")
		"casino_heist": return _n(_store("casino_heist"), "done")
		"hands": return _n(_store("crew"), "list")
		"captains": return float(_dict(_store("captains"), "met").values().filter(func(r): return int(r.get("met", 0)) > 0).size())
		"captains_saved": return _n(_store("captains"), "saved")
		"exhibits": return _n(_store("museum"), "got")
		"shelves": return float(range(g.museum.shelves().size()).filter(func(i): return g.museum.mine("ships:%d" % i).size() == g.museum.ids("ships:%d" % i).size()).size())
		"full_sets":
			var owned := _dict(_store("personal"), "owned")
			return float(Suits.SETS.keys().filter(func(k): return Suits.SLOTS.all(func(s): return (owned.get(s, []) as Array).has(k))).size())
	return 0.0

func _dict(d: Dictionary, k: String) -> Dictionary:
	var v = d.get(k)
	return v if v is Dictionary else {}

func _owned() -> Array:
	var out: Array = []
	for h in g.S.get("hull_owned", []):
		if (h is int or h is float) and int(h) >= 0 and int(h) < g.db.data.HULLS.size() and not out.has(int(h)):
			out.append(int(h))
	return out

## Maker keys ("optimus", "wartech", ...) in a hull's brand: collaborations
## count for both makers.
static func makers_of(brand: String) -> Array:
	var out: Array = []
	for part in brand.split(" x "):
		var w := part.strip_edges().split(" ")[0].to_lower()
		if w != "" and not out.has(w):
			out.append(w)
	return out

func _makers_owned() -> Array:
	var out: Array = []
	for i in _owned():
		if g.db.hull(i).has("earned"):
			continue                 # no yard built it
		for m in makers_of(str(g.db.hull(i).brand)):
			if not out.has(m):
				out.append(m)
	return out

func _base_cells() -> Array:
	var h = _store("base").get("home", {})
	if h is Dictionary and h.get("cells") is Array:
		return h.cells
	return []

func _base_kinds() -> int:
	var seen := {}
	for c in _base_cells():
		if c is Dictionary:
			seen[str(c.get("key", ""))] = true
	return seen.size()

func _rep_best() -> int:
	if g.get("reputation") == null:
		return 0
	var best := 0
	for k in g.reputation.keys():
		best = maxi(best, int(g.reputation.raw_rank(str(k))))
	return best

func _rep_count(at_least: int) -> int:
	if g.get("reputation") == null:
		return 0
	var n := 0
	for k in g.reputation.keys():
		if int(g.reputation.raw_rank(str(k))) >= at_least:
			n += 1
	return n

func _tev_kinds() -> int:
	var bk = _store("travel_events").get("by_kind", {})
	var n := 0
	if bk is Dictionary:
		for k in ["distress", "ambush", "derelict", "storm"]:
			if int(bk.get(k, 0)) > 0:
				n += 1
	return n

## Progress toward an achievement: [value, goal] (goal 0 metrics count down).
func progress_of(a: Dictionary) -> Array:
	if not a.has("metric"):
		return []
	return [metric(str(a.metric)), float(a.goal)]

func met(a: Dictionary) -> bool:
	if not a.has("metric"):
		return false
	var v := metric(str(a.metric))
	var goal := float(a.goal)
	if goal <= 0.0:
		return v <= 0.0
	return v >= goal

# ------------------------------------------------------------------ check

## Unlock every new achievement whose goal is met. silent: mark them without
## toasts (the first check after loading an older save).
func check(silent := false) -> Array:
	cache.clear()
	var got: Array = []
	if g.S.is_empty() or not g.S.has("achievements"):
		return got
	for a in all():
		var key := str(a.key)
		if unlocked(key) or not met(a):
			continue
		got.append(key)
		if silent:
			g.S.achievements[key] = true
		else:
			g.progress.unlock_achievement(key)
	return got
