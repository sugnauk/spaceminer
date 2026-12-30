extends RefCounted
## Galaxy news feed and history log (galaxy tasks 10.1 and 10.2). Reached
## as g.news; store S.news.
##
## Nothing here invents a story: the systems that make things happen call
## report() at the moment they happen (conflicts.gd blockades, raids and
## sieges; diplomacy.gd relation changes; colonies.gd faction colonies;
## galaxy_sim.gd conquests and law handovers; influence.gd flips you helped;
## finds.gd and galaxy.gd for your own discoveries; scan() for real market
## shortages). Each report carries its source (the outlet of whoever rules
## the place: Concord Newsnet, Banner Wire, Swarm intercepts...), who is
## behind it (people.gd names a leader, admiral or rival: who, who_name), whether it
## is confirmed, the time it happened and the time it reaches you: news
## travels, so a report from your own system arrives in seconds and one from
## the far side of the galaxy minutes later. A report about a place you have
## not found stays out of the feed until you find it, so the news never
## reveals the map.
##
## The history log keeps the big ones (wars and treaties, systems changing
## hands, colonies, crises, your discoveries and the flips you helped
## cause). It stays small: past HIST_MAX entries the oldest are folded into
## era lines that only count what happened.
##
## Time is the galaxy clock (conflicts.now()), so offline catch-up ages news
## like everything else in the sim.
##
## Store: {items: [report], hist: [report], eras: [{t0, t1, n: {kind: count}}],
## read: t, cool: {key: t}, scan: t}. A report is {t, due, kind, text, sis,
## src, conf}.

const KINDS := {
	"blockade": {"name": "Blockade", "col": "#ff8a4a"},
	"raid": {"name": "Raid", "col": "#ffb35a"},
	"siege": {"name": "Siege", "col": "#ff5a5a"},
	"liberation": {"name": "Liberation", "col": "#8fe07a"},
	"diplomacy": {"name": "Diplomacy", "col": "#ffd66a"},
	"territory": {"name": "Territory", "col": "#ff8a4a"},
	"colony": {"name": "Colony", "col": "#9fd8ff"},
	"economy": {"name": "Markets", "col": "#c8b6ff"},
	"discovery": {"name": "Discovery", "col": "#7fe7c4"},
	"you": {"name": "Your doing", "col": "#ffce69"},
	"people": {"name": "People", "col": "#e8b8ff"},
	"festival": {"name": "Festival", "col": "#ffcf7a"},
	"cup": {"name": "Broadside", "col": "#7fb4ff"},
	"casino": {"name": "The Perihelion", "col": "#ffcf4a"},
	"crime": {"name": "Crime", "col": "#c79bff"},
}
## What an era line counts each kind as.
const ERA_WORDS := {
	"diplomacy": ["change of relations", "changes of relations"], "territory": ["change of hands", "changes of hands"],
	"colony": ["colony milestone", "colony milestones"], "discovery": ["discovery", "discoveries"],
	"you": ["flip you helped", "flips you helped"], "siege": ["siege", "sieges"], "blockade": ["blockade", "blockades"],
	"raid": ["raid", "raids"], "liberation": ["liberation", "liberations"], "economy": ["shortage", "shortages"],
	"people": ["change of leaders", "changes of leaders"], "festival": ["festival", "festivals"], "cup": ["cup", "cups"],
	"casino": ["night at the Perihelion", "nights at the Perihelion"], "crime": ["robbery", "robberies"],
}
## News outlets by the authority of the place a story comes from.
const OUTLETS := {
	"concord": ["Concord Newsnet", true], "free_port": ["Free Lanes Bulletin", true],
	"colony": ["Colony Courier", true], "clans": ["Banner Wire", true],
	"swarm": ["Swarm intercepts", false], "syndicate": ["Lantern rumour mill", false],
	"none": ["Spacer talk", false],
}
const FAC_OUTLET := {"concord": "concord", "rust": "clans", "vharr": "swarm"}
const MINE := "Your log"
const BASE := 10.0          # s for a story to reach you from your own system
const PER_JUMP := 45.0      # plus this for each jump between you and it
const FAR_JUMPS := 8        # a place you can't plot a route to counts this far
const RUMOUR := 1.5         # unconfirmed talk travels slower
const ITEMS := 80
const HIST_MAX := 120
const FOLD := 40            # entries folded into one era line at a time
const ERAS := 12
const SCAN_T := 120.0       # s between market scans
const SHORT_COOL := 1800.0  # one shortage story per station and good this often
const SHORT_AT := 0.25      # a buyer below this share of its target is short
const SCAN_MAX := 2         # shortage stories per scan

var g
var store_key := "news"

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"items": [], "hist": [], "eras": [], "read": 0.0, "cool": {}, "scan": 0.0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	for k in ["items", "hist", "eras"]:
		if not s.get(k) is Array:
			s[k] = []
	if not s.get("cool") is Dictionary:
		s.cool = {}
	for k in ["read", "scan"]:
		if not s.has(k):
			s[k] = 0.0
	return s

func now() -> float:
	return g.conflicts.now() if g.get("conflicts") != null else float(g.S.get("play_time", 0.0))

# ----------------------------------------------------------------- report

## Record something that just happened. sis: the systems it names (the first
## is where it happened); opts: hist (also goes in the history log), mine
## (your own doing: no delay, from your log), fac (the faction whose outlet
## carries a story with no place, like a treaty), from (who lost a system),
## who (a named person's own story, people.gd).
func report(kind: String, text: String, sis: Array = [], opts := {}) -> Dictionary:
	var s := st()
	var t := now()
	var si := int(sis[0]) if not sis.is_empty() else -1
	var src := MINE
	var conf := true
	if not bool(opts.get("mine", false)):
		var o: Array = outlet(si, str(opts.get("fac", "")))
		src = str(o[0])
		conf = bool(o[1])
	var due := t if src == MINE else t + delay(si, conf)
	var e := {"t": t, "due": due, "kind": kind, "text": text, "sis": sis.duplicate(), "src": src, "conf": conf}
	if g.get("people") != null:
		g.people.on_report(e, opts)    # 10.3: who is behind it
	s.items.append(e)
	if s.items.size() > ITEMS:
		s.items = s.items.slice(s.items.size() - ITEMS)
	if bool(opts.get("hist", false)):
		s.hist.append(e.duplicate())
		if s.hist.size() > HIST_MAX:
			_fold()
	return e

## [outlet name, confirmed] for a story from system si (or, with no place,
## from faction f's own press).
func outlet(si: int, f := "") -> Array:
	var key := "none"
	if si >= 0 and g.get("authority") != null:
		key = g.authority.key_of(si)
	elif FAC_OUTLET.has(f):
		key = FAC_OUTLET[f]
	elif si < 0:
		key = "free_port"
	return OUTLETS.get(key, OUTLETS.none)

## Seconds a story from system si takes to reach you where you are now.
func delay(si: int, conf := true) -> float:
	var j := jumps(si)
	return (BASE + PER_JUMP * j) * (1.0 if conf else RUMOUR)

func jumps(si: int) -> int:
	if si < 0:
		return 2    # treaties are announced from the capitals
	var here: int = g.db.system_of(int(g.S.current))
	if si == here:
		return 0
	var p: Array = g.galaxy.route(here, si, false)
	return p.size() - 1 if p.size() > 1 else FAR_JUMPS

# ------------------------------------------------------------------- read

## Whether a report has reached you and names only places you know.
func visible(e: Dictionary, t := -1.0) -> bool:
	if float(e.due) > (now() if t < 0.0 else t):
		return false
	for si in e.get("sis", []):
		if int(si) >= 0 and g.galaxy.known(int(si)) < 1:
			return false
	return true

## The news you have, newest first (at most n).
func feed(n := ITEMS) -> Array:
	var out: Array = []
	var t := now()
	var it: Array = st().items
	for e in it:
		if visible(e, t):
			out.append(e)
	out.sort_custom(func(a, b): return float(a.due) > float(b.due))
	return out.slice(0, n)

## Reports that reached you since you last opened the news.
func unread() -> int:
	var r := float(st().read)
	return feed().filter(func(e): return float(e.due) > r).size()

func mark_read():
	st().read = now()

## The history log, newest first: what you know of it, then the era lines.
func history() -> Array:
	var out: Array = []
	var t := now()
	var h: Array = st().hist
	for i in range(h.size() - 1, -1, -1):
		if visible(h[i], t):
			out.append(h[i])
	return out

func eras() -> Array:
	var out: Array = (st().eras as Array).duplicate()
	out.reverse()
	return out

## "3 changes of hands, 1 war..." for an era line.
func era_text(er: Dictionary) -> String:
	var parts: Array = []
	for k in ERA_WORDS:
		var n := int(er.n.get(k, 0))
		if n > 0:
			parts.append("%d %s" % [n, ERA_WORDS[k][0 if n == 1 else 1]])
	return ", ".join(parts) if not parts.is_empty() else "Quiet"

## Fold the oldest FOLD history entries into one era line. Only what you
## had heard of counts; the rest named places you never found.
func _fold():
	var s := st()
	var old: Array = s.hist.slice(0, FOLD)
	s.hist = s.hist.slice(FOLD)
	var er := {"t0": float(old[0].t), "t1": float(old.back().t), "n": {}}
	for e in old:
		if visible(e):
			er.n[str(e.kind)] = int(er.n.get(str(e.kind), 0)) + 1
	s.eras.append(er)
	if s.eras.size() > ERAS:
		# the oldest two eras merge
		var a: Dictionary = s.eras[0]
		var b: Dictionary = s.eras[1]
		for k in b.n:
			a.n[k] = int(a.n.get(k, 0)) + int(b.n[k])
		a.t1 = b.t1
		s.eras.remove_at(1)

## How long ago, for the feed: "just now", "4 min ago", "2 h ago".
func ago(t: float) -> String:
	var d := maxf(0.0, now() - t)
	if d < 60.0:
		return "just now"
	if d < 3600.0:
		return "%d min ago" % int(d / 60.0)
	if d < 86400.0:
		return "%d h ago" % int(d / 3600.0)
	return "%d d ago" % int(d / 86400.0)

func color(kind: String) -> Color:
	return Color(str(KINDS.get(kind, {}).get("col", "#cfd8e0")))

func kind_name(kind: String) -> String:
	return str(KINDS.get(kind, {}).get("name", kind.capitalize()))

# ------------------------------------------------------------ market scan

## Real shortages become market news (stepped from galaxy_sim.strategy).
func scan(dt: float):
	var s := st()
	s.scan = float(s.scan) + dt
	if float(s.scan) < SCAN_T or g.get("market") == null:
		return
	s.scan = 0.0
	var t := now()
	var cool: Dictionary = s.cool
	for k in cool.keys():
		if t - float(cool[k]) > SHORT_COOL:
			cool.erase(k)
	var n := 0
	for si in range(g.db.systems.size()):
		for gk in g.merchant.GOODS:
			var k := str(gk)
			if n >= SCAN_MAX:
				return
			if g.market.role(si, k) != "buy":
				continue
			var tg: float = g.market.target(si, k)
			if tg <= 0.0 or g.market.stock(si, k) >= tg * SHORT_AT:
				continue
			var key := "%d:%s" % [si, k]
			if cool.has(key):
				continue
			var why: String = g.market.cause(si, k)
			if why == "":
				continue
			cool[key] = t
			n += 1
			var gname := str(g.merchant.GOODS[k].name).to_lower()
			report("economy", "%s runs short of %s: %s" % [str(g.db.systems[si].name), gname, why], [si])
