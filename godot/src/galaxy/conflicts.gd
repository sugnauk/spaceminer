extends RefCounted
## Conflict events (galaxy task 9.4): raids, blockades, sieges and
## liberations that come out of the faction sim, with warnings to the
## player. Reached as g.conflicts; stepped by galaxy_sim.strategy() (so it
## runs in the light sim, the distant sim and offline alike).
##
##   blockade    a faction at war shuts a route into its enemy's space from a
##               system it holds (or an unclaimed one next to its own, like
##               the Narrows): routes.blockade(), so every jump, the planner
##               and NPC freight go round it. Announced BLOCK_WARN ahead with
##               the detour; lifts after BLOCK_T, or early when the blockader
##               loses its footing there or the war ends.
##   raid        a faction at war (or a rival under high tension) preys on
##               the freight on one of its enemy's routes, and Gallows Rock
##               pirates on the routes round their port: market.raid(), lots
##               crossing it lose a share, prices downstream rise.
##   siege       a fleet sent against a system: warned while it is on its
##               way (with its arrival time), then the battle; once it has
##               run SIEGE_AFTER the system's works stop (market.disrupt) so
##               its goods and its owner's supply (9.2) run short. Attacks on
##               protected home regions, which cannot fall and break off
##               within two minutes, are border clashes, not sieges.
##   liberation  the same, when the attacker is the system's legal owner
##               taking back an occupied system (9.1).
##
## Nothing rolls a flip: which route is cut or raided follows from the sim
## (who is at war, who holds what, how strong, how much freight crosses);
## the sim's seeded rng only spaces them out. Every event is logged with its
## reason (S.galaxy.conflicts.log) for the news feed and history (10.1-10.2).
##
## State (S.galaxy.conflicts): {t: own clock, next, list: [record],
## log: [{t, id, kind, text}], cool: {"<who>:<kind>": t}}. A record is
## {id, kind, by, vs, si, route, phase: warn|on|over, t0, at, until, why,
## end}. The clock runs on strategy dt, so offline catch-up ages events too.

const KINDS := {
	"blockade": {"name": "Blockade", "col": "#ff8a4a"},
	"raid": {"name": "Raid", "col": "#ffb35a"},
	"siege": {"name": "Siege", "col": "#ff5a5a"},
	"liberation": {"name": "Liberation", "col": "#8fe07a"},
}
const BLOCK_WARN := 120.0       # s between the warning and the route shutting
const BLOCK_T := 900.0          # s a blockade holds
const BLOCK_GAP := 1800.0       # s a faction waits between blockades (x0.75..1.5)
const BLOCK_MIN := 0.4          # share of its cap the system behind a blockade must hold
const BLOCK_HOLD := 0.2         # below this share the blockade breaks
const RAID_T := 600.0
const RAID_GAP := 1500.0
const RAID_TENSION := 60.0      # rivals raid each other's freight above this tension
const PIRATE_GAP := 2400.0
const SIEGE_AFTER := 60.0       # s of fighting before a besieged system's works stop
const MAX_JUMPS := 4            # warnings reach you this many jumps away (or on your plotted route)
const LOG_MAX := 60
const CLS_W := {"highway": 3.0, "lane": 1.0, "local": 1.0}
const PIRATES := "pirates"

var g

func _init(game):
	g = game

# ------------------------------------------------------------------ state

func st() -> Dictionary:
	var s: Dictionary = g.galaxy.state()
	if not s.has("conflicts") or not s.conflicts is Dictionary:
		s.conflicts = {}
	var c: Dictionary = s.conflicts
	for k in ["list", "log"]:
		if not c.get(k) is Array:
			c[k] = []
	if not c.get("cool") is Dictionary:
		c.cool = {}
	if not c.has("t"):
		c.t = 0.0
	if not c.has("next"):
		c.next = 1
	return c

func now() -> float:
	return float(st().t)

func active() -> Array:
	return (st().list as Array).filter(func(e): return str(e.phase) != "over")

func get_event(id: int) -> Dictionary:
	for e in st().list:
		if int(e.id) == id:
			return e
	return {}

## Live events touching a system (its own, or a route with an end there).
func at(si: int) -> Array:
	var out: Array = []
	for e in active():
		if int(e.si) == si:
			out.append(e)
		elif str(e.route) != "":
			var r: Dictionary = g.routes.of(str(e.route))
			if not r.is_empty() and (int(r.ia) == si or int(r.ib) == si):
				out.append(e)
	return out

## The live event on a route ({} if none).
func on_route(id: String) -> Dictionary:
	for e in active():
		if str(e.route) == id:
			return e
	return {}

func log_list() -> Array:
	return st().log

func who(f: String) -> String:
	if f == PIRATES:
		return "Gallows Rock pirates"
	return str(g.factions.def(f).get("short", f))

func sname(si: int) -> String:
	return str(g.db.systems[si].name) if si >= 0 and si < g.db.systems.size() else "?"

func kind_name(e: Dictionary) -> String:
	return str(KINDS.get(str(e.kind), {}).get("name", "Conflict"))

func col(e: Dictionary) -> Color:
	return Color(str(KINDS.get(str(e.kind), {}).get("col", "#ff8a4a")))

func left(e: Dictionary) -> float:
	return maxf(0.0, float(e.until) - now())

## A route's name to follow "the": "Narrows to Crossroads", not "The Narrows".
func rname(r: Dictionary) -> String:
	var n: String = g.routes.route_name(r)
	return n.substr(4) if n.begins_with("The ") else n

func clock(secs: float) -> String:
	var s := int(ceil(secs))
	return "%d:%02d" % [s / 60, s % 60]

func _owner(si: int) -> String:
	return str(g.galaxy.state().owner.get(str(si), ""))

func _str(si: int) -> float:
	return float(g.galaxy.state().strength.get(str(si), 0.0))

func _log(e: Dictionary, text: String, hist := false):
	var lg: Array = st().log
	lg.append({"t": now(), "id": int(e.id), "kind": str(e.kind), "text": text})
	if g.get("news") != null:
		g.news.report(str(e.kind), text, _systems(e), {"hist": hist, "fac": str(e.by)})
	if lg.size() > LOG_MAX:
		st().log = lg.slice(lg.size() - LOG_MAX)

func _new(kind: String, by: String, vs: String, si: int, route: String, why: String) -> Dictionary:
	var c := st()
	var e := {"id": int(c.next), "kind": kind, "by": by, "vs": vs, "si": si, "route": route, "phase": "warn",
		"t0": now(), "at": now(), "until": now(), "why": why, "end": ""}
	c.next = int(c.next) + 1
	c.list.append(e)
	return e

# -------------------------------------------------------------- one line

## One line for the player: what, where, how long.
func text(e: Dictionary) -> String:
	var r: Dictionary = g.routes.of(str(e.route)) if str(e.route) != "" else {}
	var place: String = rname(r) if not r.is_empty() else sname(int(e.si))
	match str(e.kind):
		"blockade":
			if str(e.phase) == "warn":
				return "%s blockade forming on the %s route: shuts in %s" % [who(str(e.by)), place, clock(float(e.at) - now())]
			return "%s blockade on the %s route: %s left" % [who(str(e.by)), place, clock(left(e))]
		"raid":
			return "%s raiding freight on the %s route: %s left" % [who(str(e.by)), place, clock(left(e))]
		"siege", "liberation":
			var verb := "liberate" if str(e.kind) == "liberation" else "besiege"
			if str(e.phase) == "warn":
				return "%s fleet on its way to %s %s: arrives in about %s" % [who(str(e.by)), verb, place, clock(float(e.at) - now())]
			return "%s %s %s, held by the %s" % [who(str(e.by)), "liberating" if verb == "liberate" else "besieging", place, who(str(e.vs))]
	return place

## Plan step 5: the short reason behind an event, for warnings and the
## map panel ("at war with the Concord over fighting at Ironwake").
func reason(e: Dictionary) -> String:
	var by := str(e.get("by", ""))
	var vs := str(e.get("vs", ""))
	if by == PIRATES:
		return "pirates prey on the busy routes round Gallows Rock"
	if str(e.get("kind", "")) == "liberation":
		return "%s is %s space by law; the %s want it back" % [sname(int(e.si)), who(by), who(by)]
	if vs == "" or vs == by or vs == PIRATES or g.get("gsim") == null:
		return ""
	var over := ""
	if g.get("diplomacy") != null:
		var c := str(g.diplomacy.rel(by, vs).get("cause", ""))
		if c != "" and c != "old grievances":
			over = " over " + c
	if g.gsim.at_war(by, vs):
		return "the %s are at war with the %s%s" % [who(by), who(vs), over]
	if g.gsim.rivals(by, vs):
		return "the %s and the %s are close to war%s" % [who(by), who(vs), over]
	return ""

# ------------------------------------------------------------------- step

## One strategy step (galaxy_sim.strategy, after battles).
func step(dt: float, rng: RandomNumberGenerator, offline := false):
	var c := st()
	c.t = float(c.t) + dt
	_track_fleets(offline)
	for e in active():
		match str(e.kind):
			"blockade":
				_run_blockade(e, offline)
			"raid":
				_run_raid(e, offline)
			_:
				_run_siege(e, offline)
	c.list = (c.list as Array).filter(func(e): return str(e.phase) != "over" or now() - float(e.until) < 600.0)
	for f in g.gsim.PERSONA:
		if _ready(f + ":blockade", rng, BLOCK_GAP) and not _has(f, "blockade"):
			plan_blockade(f, rng, offline)
		if _ready(f + ":raid", rng, RAID_GAP) and not _has(f, "raid"):
			plan_raid(f, rng, offline)
	if _ready(PIRATES + ":raid", rng, PIRATE_GAP) and not _has(PIRATES, "raid"):
		plan_pirates(rng, offline)

## A cooldown that has run out. The first look at a new galaxy starts it
## part way, so a new game does not open with every event at once.
func _ready(key: String, rng: RandomNumberGenerator, gap: float) -> bool:
	var cool: Dictionary = st().cool
	if not cool.has(key):
		cool[key] = now() + gap * rng.randf_range(0.15, 0.5)
	return now() >= float(cool[key])

func _rest(key: String, rng: RandomNumberGenerator, gap: float):
	st().cool[key] = now() + gap * rng.randf_range(0.75, 1.5)

func _has(by: String, kind: String) -> bool:
	for e in active():
		if str(e.by) == by and str(e.kind) == kind:
			return true
	return false

func _blocked(id: String) -> bool:
	return not on_route(id).is_empty() or g.routes.status(g.routes.of(id)) != "open"

# --------------------------------------------------------------- blockade

## Where faction f can hold a route against o: the end it stands on (one it
## holds, or an unclaimed system next to one of its own) and the system
## whose garrison backs it. [] when it can't.
func footing(f: String, a: int) -> Array:
	var o := _owner(a)
	if o == f:
		return [a, a]
	if o != "":
		return []
	var best := -1
	for j in g.db.systems[a].lanes:
		if _owner(int(j)) == f and (best < 0 or _str(int(j)) > _str(best)):
			best = int(j)
	return [a, best] if best >= 0 else []

func _backed(f: String, base: int, share: float) -> bool:
	return base >= 0 and _owner(base) == f and _str(base) >= g.gsim.garrison_cap(base) * share

## Routes faction f could blockade or raid against o, best first:
## [[score, route id, stand, base, enemy end]].
func targets(f: String, o: String, share := BLOCK_MIN) -> Array:
	var out: Array = []
	for r in g.routes.all():
		if not CLS_W.has(g.routes.cls(r)) or bool(r.get("hidden", false)):
			continue
		for side in [[int(r.ia), int(r.ib)], [int(r.ib), int(r.ia)]]:
			var e: int = side[1]
			if _owner(e) != o:
				continue
			var ft := footing(f, side[0])
			if ft.is_empty() or not _backed(f, int(ft[1]), share):
				continue
			var sc: float = float(CLS_W[g.routes.cls(r)]) * (1.0 + float(g.galaxy.value(e)) / 20.0)
			if str(g.db.systems[side[0]].archetype) in ["chokepoint", "junction"]:
				sc *= 1.5
			out.append([sc, str(r.id), side[0], int(ft[1]), e])
	out.sort_custom(func(x, y): return float(x[0]) > float(y[0]) or (float(x[0]) == float(y[0]) and str(x[1]) < str(y[1])))
	return out

func plan_blockade(f: String, rng: RandomNumberGenerator, offline := false) -> Dictionary:
	for o in g.gsim.PERSONA:
		if o == f or not g.gsim.at_war(f, o):
			continue
		for t in targets(f, o):
			if _blocked(str(t[1])):
				continue
			_rest(f + ":blockade", rng, BLOCK_GAP)
			return blockade(f, o, str(t[1]), int(t[2]), offline)
	return {}

## Announce a blockade of route id by f against o, standing on system stand.
func blockade(f: String, o: String, id: String, stand: int, offline := false) -> Dictionary:
	var r: Dictionary = g.routes.of(id)
	if r.is_empty():
		return {}
	var why := "The %s are at war with the %s and hold %s: they mean to cut the %s route into %s space." % [
		who(f), who(o), sname(stand), rname(r), who(o)]
	var e := _new("blockade", f, o, stand, id, why)
	e.at = now() + BLOCK_WARN
	e.until = float(e.at) + BLOCK_T
	_log(e, "%s blockade announced on the %s route" % [who(f), rname(r)])
	_warn(e, "⚠ %s. %s" % [text(e), detour_text(r)], offline)
	return e

func _run_blockade(e: Dictionary, offline: bool):
	var f := str(e.by)
	var stand := int(e.si)
	var ft := footing(f, stand)
	var end := ""
	if not g.gsim.at_war(f, str(e.vs)):
		end = "the war between the %s and the %s is over" % [who(f), who(str(e.vs))]
	elif ft.is_empty() or not _backed(f, int(ft[1]), BLOCK_HOLD):
		end = "the %s lost their hold on %s" % [who(f), sname(stand)]
	elif now() >= float(e.until):
		end = "it ran its course"
	if end != "":
		_finish(e, end, offline)
		return
	if str(e.phase) == "warn" and now() >= float(e.at):
		e.phase = "on"
		var r: Dictionary = g.routes.of(str(e.route))
		_log(e, "%s blockade shut the %s route" % [who(f), rname(r)], true)
		_warn(e, "⛔ %s. %s" % [text(e), detour_text(r, true)], offline)
	if str(e.phase) == "on":
		g.routes.blockade(str(e.route), left(e), f)
		g.galaxy.state().route_block[str(e.route)].cid = int(e.id)

## The way round a route, from one end to the other, along other usable
## known routes ([] when there is none).
func detour(r: Dictionary) -> Array:
	var a := int(r.ia)
	var b := int(r.ib)
	var prev := {a: -1}
	var q: Array = [a]
	var head := 0
	while head < q.size():
		var u: int = q[head]
		head += 1
		for rr in g.routes.touching(u):
			if str(rr.id) == str(r.id) or not g.routes.usable(rr) or not g.intel.route_known(rr):
				continue
			var v: int = g.routes.other_end(rr, u)
			if prev.has(v):
				continue
			prev[v] = u
			if v == b:
				var out: Array = [b]
				var c := u
				while c >= 0:
					out.push_front(c)
					c = prev[c]
				return out
			q.append(v)
	return []

func detour_text(r: Dictionary, shut := false) -> String:
	var d := detour(r)
	if d.size() < 3:
		return "No known way round it%s: a jump drive or a hidden passage may still get through." % ("" if shut else " yet")
	var via: Array = []
	for i in range(1, d.size() - 1):
		via.append(sname(int(d[i])))
	return "Way round: via %s (+%d jump%s)." % [", ".join(via), d.size() - 2, "" if d.size() == 3 else "s"]

# ------------------------------------------------------------------- raids

func plan_raid(f: String, rng: RandomNumberGenerator, offline := false) -> Dictionary:
	var best: Array = []
	var foe := ""
	for o in g.gsim.PERSONA:
		if o == f:
			continue
		var war: bool = g.gsim.at_war(f, o)
		if not war and not (g.gsim.rivals(f, o) and float(g.diplomacy.rel(f, o).get("tension", 0.0)) >= RAID_TENSION):
			continue
		for t in targets(f, o, BLOCK_HOLD):
			if _blocked(str(t[1])):
				continue
			var sc := float(t[0]) + freight_on(str(t[1])) / 20.0
			if best.is_empty() or sc > float(best[0]):
				best = [sc, str(t[1]), int(t[2])]
				foe = o
	if best.is_empty():
		return {}
	_rest(f + ":raid", rng, RAID_GAP)
	var why := "The %s %s the %s and strike at their freight on the %s route." % [
		who(f), "are at war with" if g.gsim.at_war(f, foe) else "are close to war with", who(foe), rname(g.routes.of(str(best[1])))]
	return raid(f, foe, str(best[1]), int(best[2]), why, offline)

## Gallows Rock pirates raid the busiest route round their port.
func plan_pirates(rng: RandomNumberGenerator, offline := false) -> Dictionary:
	var home: int = g.universe.outlaw_si()
	if home < 0 or home >= g.db.systems.size():
		return {}
	var near: Array = [home]
	for j in g.db.systems[home].lanes:
		near.append(int(j))
	var best: Array = []
	for r in g.routes.all():
		if not CLS_W.has(g.routes.cls(r)) or bool(r.get("hidden", false)) or _blocked(str(r.id)):
			continue
		if not (near.has(int(r.ia)) or near.has(int(r.ib))):
			continue
		var sc := freight_on(str(r.id)) + float(CLS_W[g.routes.cls(r)]) + rng.randf() * 0.5
		if best.is_empty() or sc > float(best[0]):
			best = [sc, str(r.id)]
	if best.is_empty():
		return {}
	_rest(PIRATES + ":raid", rng, PIRATE_GAP)
	var r: Dictionary = g.routes.of(str(best[1]))
	var why := "Pirates out of Gallows Rock hunt the freight on the %s route." % rname(r)
	return raid(PIRATES, "", str(best[1]), home, why, offline)

## Freight units on their way across a route.
func freight_on(id: String) -> float:
	var n := 0.0
	for f in g.market.freight():
		if (f.get("via", []) as Array).has(id):
			n += float(f.get("n", 0.0))
	return n

func raid(by: String, vs: String, id: String, si: int, why: String, offline := false) -> Dictionary:
	var r: Dictionary = g.routes.of(id)
	if r.is_empty():
		return {}
	var e := _new("raid", by, vs, si, id, why)
	e.phase = "on"
	e.until = now() + RAID_T
	g.market.raid(id, RAID_T)
	_log(e, "%s raiding freight on the %s route" % [who(by), rname(r)])
	_warn(e, "⚠ %s. Freight crossing it loses %d%% of its load; haulers on it are at risk." % [text(e), int(g.market.PIRACY_LOSS * 100.0)], offline)
	return e

func _run_raid(e: Dictionary, offline: bool):
	var end := ""
	if str(e.by) != PIRATES and not (g.gsim.at_war(str(e.by), str(e.vs)) or g.gsim.rivals(str(e.by), str(e.vs))):
		end = "the %s and the %s made peace" % [who(str(e.by)), who(str(e.vs))]
	elif now() >= float(e.until):
		end = "the raiders moved on"
	if end != "":
		g.market.end_raid(str(e.route))
		_finish(e, end, offline)
		return
	g.market.raid(str(e.route), left(e))

# ------------------------------------------------- sieges and liberations

## Fleets on their way become warnings; battles become sieges.
func _track_fleets(offline: bool):
	var s: Dictionary = g.galaxy.state()
	for fl in s.fleets:
		if fl.has("cid") or (g.galaxy.protected(int(fl.to)) and not fl.get("call", false)):
			continue
		var to := int(fl.to)
		var e := _siege(str(fl.fac), _owner(to), to)
		e.at = now() + maxf(0.0, float(fl.eta))
		e.until = float(e.at)
		fl.cid = int(e.id)
		_log(e, "%s fleet sent to %s %s" % [who(str(fl.fac)), "liberate" if str(e.kind) == "liberation" else "attack", sname(to)])
		# a battle call: you can take a side before the fleet is there
		# (galaxy_events.gd coming(), pledge())
		_warn(e, "⚠ %s. Battle expected: both sides are calling for pilots in Contracts." % text(e), offline, true, true)
	for k in s.contested:
		var c: Dictionary = s.contested[k]
		# a protected home only has a siege on record when an incursion's
		# battle call announced it (galaxy_events.gd)
		if g.galaxy.protected(int(k)) and not active().any(func(x): return str(x.kind) in ["siege", "liberation"] and int(x.si) == int(k) and str(x.by) == str(c.att)):
			continue
		var e := get_event(int(c.get("cid", -1)))
		if not e.is_empty() and str(e.phase) != "over":
			continue
		e = {}
		for x in active():
			if str(x.kind) in ["siege", "liberation"] and int(x.si) == int(k) and str(x.by) == str(c.att):
				e = x
				break
		if e.is_empty():
			e = _siege(str(c.att), str(c.get("def", _owner(int(k)))), int(k))
			_log(e, "%s %s %s" % [who(str(c.att)), "move to liberate" if str(e.kind) == "liberation" else "attack", sname(int(k))])
		c.cid = int(e.id)
		if str(e.phase) == "warn":
			e.phase = "on"
			e.at = now()
			_warn(e, "⚔ %s." % text(e), offline)

func _siege(by: String, vs: String, si: int) -> Dictionary:
	var lib := str(g.galaxy.state().sov.get(str(si), "")) == by and vs != by
	var why: String
	if lib:
		why = "%s is the %s's by law, occupied by the %s: they want it back." % [sname(si), who(by), who(vs)]
	else:
		why = "The %s %s the %s and see %s as weakly held." % [who(by), "are at war with" if g.gsim.at_war(by, vs) else "are rivals of", who(vs), sname(si)]
	return _new("liberation" if lib else "siege", by, vs, si, "", why)

func _run_siege(e: Dictionary, offline: bool):
	var s: Dictionary = g.galaxy.state()
	var k := str(e.si)
	var c: Dictionary = s.contested.get(k, {})
	var fleet := false
	for fl in s.fleets:
		if int(fl.get("cid", -1)) == int(e.id):
			fleet = true
	if str(e.phase) == "warn":
		if not fleet and (c.is_empty() or str(c.att) != str(e.by)):
			if _owner(int(e.si)) == str(e.by) and str(e.vs) != str(e.by):
				_finish(e, ("the %s liberated it" if str(e.kind) == "liberation" else "the %s took it") % who(str(e.by)), offline)
			else:
				_finish(e, "the fleet turned back", offline)
		return
	if not c.is_empty() and str(c.att) == str(e.by):
		e.until = now()
		if now() - float(e.at) >= SIEGE_AFTER and not g.galaxy.protected(int(e.si)):
			g.market.disrupt(int(e.si), 10.0)
			if not e.get("cut", false):
				e.cut = true
				_log(e, "%s's works stopped by the siege" % sname(int(e.si)), true)
		return
	var lib := str(e.kind) == "liberation"
	if _owner(int(e.si)) == str(e.by):
		_finish(e, ("the %s liberated it" if lib else "the %s took it") % who(str(e.by)), offline)
	else:
		_finish(e, "the %s held" % who(str(e.vs)), offline)

# ------------------------------------------------------------------ end

## End a live blockade or raid early because the player broke it (a
## conflict contract, careers/conflict_jobs.gd). Sieges are settled by
## their battle. Returns whether it ended.
func resolve(id: int, why: String) -> bool:
	var e := get_event(id)
	if e.is_empty() or str(e.phase) == "over" or not str(e.kind) in ["blockade", "raid"]:
		return false
	if str(e.kind) == "raid":
		g.market.end_raid(str(e.route))
	_finish(e, why, false)
	return true


func _finish(e: Dictionary, why: String, offline: bool):
	var was := str(e.phase)
	e.phase = "over"
	e.end = why
	e.until = now()
	var r: Dictionary = g.routes.of(str(e.route)) if str(e.route) != "" else {}
	if str(e.kind) == "blockade" and not r.is_empty():
		var b: Dictionary = g.galaxy.state().get("route_block", {}).get(str(e.route), {})
		if int(b.get("cid", -1)) == int(e.id):
			g.routes.lift(str(e.route))
	var place: String = rname(r) if not r.is_empty() else sname(int(e.si))
	var line := "%s %s at %s ended: %s" % [who(str(e.by)), kind_name(e).to_lower(), place, why]
	if str(e.kind) == "blockade":
		line = "%s blockade of the %s route %s: %s" % [who(str(e.by)), place, "lifted" if was == "on" else "called off", why]
	elif not r.is_empty():
		line = "%s %s on the %s route ended: %s" % [who(str(e.by)), kind_name(e).to_lower(), place, why]
	_log(e, line)
	_warn(e, "✓ " + line, offline, false)

# --------------------------------------------------------------- warnings

func _systems(e: Dictionary) -> Array:
	var r: Dictionary = g.routes.of(str(e.route)) if str(e.route) != "" else {}
	return [int(r.ia), int(r.ib)] if not r.is_empty() else [int(e.si)]

## Whether an event concerns you: it is in a system you know, and near you
## (MAX_JUMPS), or on the route you plotted.
func relevant(e: Dictionary) -> bool:
	var here: int = g.db.system_of(int(g.S.current))
	var sy := _systems(e)
	var known := false
	for si in sy:
		known = known or g.galaxy.known(si) >= 1
	if not known:
		return false
	if on_plan(e):
		return true
	for si in sy:
		if si == here:
			return true
		var p: Array = g.galaxy.route(here, si, false)
		if p.size() > 1 and p.size() - 1 <= MAX_JUMPS:
			return true
	return false

## Whether an event sits on the route you plotted on the map.
func on_plan(e: Dictionary) -> bool:
	if g.galaxy.plan().is_empty() or g.get("planner") == null:
		return false
	var here: int = g.db.system_of(int(g.S.current))
	var p: Array = g.planner.plan(here).path
	var sy := _systems(e)
	if sy.size() == 2:
		for i in range(p.size() - 1):
			if (int(p[i]) == sy[0] and int(p[i + 1]) == sy[1]) or (int(p[i]) == sy[1] and int(p[i + 1]) == sy[0]):
				return true
		return false
	return p.has(sy[0])

func _warn(e: Dictionary, msg: String, offline: bool, banner := true, call_up := false):
	if offline or g.smoke or not relevant(e):
		return
	var rs := reason(e)
	g.notify(msg + ((" Why: %s." % rs) if rs != "" and str(e.phase) != "over" else ""), col(e))
	if banner and g.get("progress") != null:
		var here: int = g.db.system_of(int(g.S.current))
		if call_up or on_plan(e) or _systems(e).has(here):
			g.progress.show_banner("BATTLE CALL" if call_up else kind_name(e).to_upper(), text(e) + ". Battle expected." if call_up else msg.substr(2), col(e), 5)

# ---------------------------------------------------------------------- UI

## Lines for the map panel of a system you know.
func panel_lines(si: int) -> Array:
	var out: Array = []
	for e in at(si):
		var rs := reason(e)
		out.append(text(e) + ((" (%s)" % rs) if rs != "" else ""))
	return out

## Recent log lines, newest first.
func recent(n := 6) -> Array:
	var lg: Array = log_list()
	var out: Array = []
	for i in range(lg.size() - 1, maxi(-1, lg.size() - 1 - n), -1):
		out.append(str(lg[i].text))
	return out
