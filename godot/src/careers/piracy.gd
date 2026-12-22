extends RefCounted
## Piracy on real freight (galaxy plan, after step 4; Angus approved raiding
## real freight on 20 Dec 2026): a Gallows Rock career that preys on the
## freight lots the market really moves (8.3) and weakens the faction whose
## goods they are, through mission influence (factions/influence.gd) and its
## taper, so one pirate dents a faction but can't starve it.
##
##  * Every real lot has an owner (owner()): the faction a war or colony lot
##    is for, else the faction holding the works it left, else the one
##    holding its buyer. Interdicting a hauler that flies a lot (merc.raid ->
##    taken()) loses the lot to the economy, as before, and now also pushes
##    a hurt on its owner, why "Piracy", tapered like any contract.
##  * Prize contracts: the Lantern Syndicate's fixers at Gallows Rock post
##    one at a time on the Back Room board (merc.offers at the outlaw port).
##    Each names a faction and a system within MAX_HOPS jumps where that
##    faction's freight really moves now (flows()), and wants `need` of its
##    lots taken there. Haulers flying the faction's lots in that system are
##    marked. Interdict one (it bolts and fights as a cargo ship), then
##    disable or destroy it: its load is yours to loot and sell. Take enough,
##    then dock at Gallows Rock to collect: the pay, plus Lantern standing.
##  * A prize fails when its time runs out before you collect.
##
## Job fields on top of a merc job: kind "prize", si (target system), wi (its
## station planet), fac, need, got, ships (combat ship ids still to beat),
## until. State: S.piracy = {lots, units, by: {fac: lots}, log: [...]}.

const MAX_HOPS := 3           # how far from Gallows Rock the fixers look (galaxy.LOCAL is 2, but no faction holds a system that close)
const NEED := [1, 2, 2, 3, 3] # lots a prize wants, by tier
const PRIZE_MIN := 7.0        # contract minutes per lot (payscale)
const HOP_MIN := 1.5          # and per jump from Gallows Rock
const TIME := 2400.0          # seconds to take the lots and collect
const REFRESH := 900.0        # a prize offer this old is replaced
const ORG := "lantern"
const ORG_PTS := 25.0         # Lantern standing for a prize collected
const LOG := 12

var g
var store_key := "piracy"

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"lots": 0, "units": 0, "by": {}, "log": [], "prizes": 0}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.get("by") is Dictionary:
		s.by = {}
	if not s.get("log") is Array:
		s.log = []
	return s

func _now() -> float:
	return float(g.S.get("play_time", 0.0))

func _short(f: String) -> String:
	return str(g.factions.def(f).get("short", f))

func _ai(f: String) -> bool:
	return f != "" and g.factions.is_ai(f)

# ------------------------------------------------------------------ lots

## The faction a freight lot belongs to ("" when nobody's).
func owner(lot: Dictionary) -> String:
	if lot.is_empty():
		return ""
	if lot.has("war"):
		return str(lot.war)
	if lot.has("col"):
		var c: Dictionary = g.colonies.fcol(int(lot.col)) if g.get("colonies") != null else {}
		if not c.is_empty():
			return str(c.fac)
	var f: String = g.galaxy.owner(int(lot.from))
	if _ai(f):
		return f
	var b: String = g.galaxy.owner(int(lot.to))
	return b if _ai(b) else ""

## NPC lots now leaving or bound for system si, by owner: {fac: lots}.
func flows(si: int) -> Dictionary:
	var out := {}
	for f in g.market.freight():
		if int(f.get("hauler", -1)) == g.market.PLAYER:
			continue
		if int(f.from) != si and int(f.to) != si:
			continue
		var o := owner(f)
		if _ai(o):
			out[o] = int(out.get(o, 0)) + 1
	return out

## A traffic ship flies a lot of faction f (a.fid set by traffic.load_cargo).
func carries(a: Dictionary, f: String) -> bool:
	var fid := int(a.get("fid", -1))
	if fid < 0:
		return false
	return owner(g.market.lot(fid)) == f

## You interdicted a hauler flying a real lot (merc.raid, before the lot is
## lost): hurt its owner, and count it for any prize on that faction there.
## o is the combat ship the hauler became.
func taken(lot: Dictionary, wi: int, o: Dictionary) -> Dictionary:
	var f := owner(lot)
	if not _ai(f):
		return {}
	var si: int = g.db.system_of(wi)
	var s := st()
	s.lots = int(s.lots) + 1
	s.units = int(s.units) + int(float(lot.get("n", 0.0)))
	s.by[f] = int(s.by.get(f, 0)) + 1
	var gk := str(lot.get("k", ""))
	var gname := str(g.merchant.GOODS.get(gk, {}).get("name", gk)).to_lower() if g.get("merchant") != null else gk
	var out: Dictionary = {}
	if g.get("influence") != null:
		out = g.influence.push("", f, si, 0, "Piracy: %d %s" % [int(float(lot.get("n", 0.0))), gname])
	var lg: Array = s.log
	lg.append({"t": _now(), "fac": f, "si": si, "k": gk, "n": int(float(lot.get("n", 0.0))), "pts": snappedf(float(out.get("pts", 0.0)), 0.01)})
	if lg.size() > LOG:
		s.log = lg.slice(lg.size() - LOG)
	o.prize_fac = f
	for j in _jobs():
		if str(j.fac) == f and int(j.si) == si and int(j.got) + (j.ships as Array).size() < int(j.need):
			(j.ships as Array).append(int(o.id))
			o.job = int(j.id)
			break
	return out

# ------------------------------------------------------------------ prizes

func _jobs() -> Array:
	if g.get("merc") == null:
		return []
	return (g.merc.st().jobs as Array).filter(func(j): return str(j.get("kind", "")) == "prize")

## Systems where a prize can be posted from Gallows Rock: [[si, fac, lots]].
func targets() -> Array:
	var home: int = g.universe.outlaw_si()
	var out: Array = []
	for si in range(g.db.systems.size()):
		if si == home or g.galaxy.known(si) < 1 or not g.progress.system_open(si):
			continue
		var h: int = g.galaxy.hops(home, si)
		if h < 1 or h > MAX_HOPS or g.universe.station_planet(si) < 0:
			continue
		var fl := flows(si)
		var f: String = g.galaxy.owner(si)
		if _ai(f) and int(fl.get(f, 0)) > 0:
			out.append([si, f, int(fl[f])])
	return out

## A prize offer for the Back Room board at Gallows Rock ({} anywhere else,
## or when no faction's freight moves within reach). id from merc.
func offer(wi: int, id: int, tier: int, rng: RandomNumberGenerator) -> Dictionary:
	if g.get("universe") == null or wi != int(g.universe.outlaw_wi()):
		return {}
	var tl := targets()
	if tl.is_empty():
		return {}
	var pick: Array = tl[rng.randi() % tl.size()]
	var si := int(pick[0])
	var f := str(pick[1])
	tier = g.universe.fit_tier(tier, si)
	var need: int = NEED[clampi(tier, 0, NEED.size() - 1)]
	var h: int = g.galaxy.hops(g.universe.outlaw_si(), si)
	var o := {"id": id, "kind": "prize", "si": si, "wi": int(g.universe.station_planet(si)), "fac": f, "need": need,
		"station": str(g.universe.station_name(si)), "tier": tier,
		"pay": g.merc.tier_pay(tier, PRIZE_MIN * need + HOP_MIN * h)}
	return o

## Keep one live prize on the Gallows Rock board (merc.offers): a stale one
## (older than REFRESH, or its faction's freight stopped there) is replaced.
func top_up(wi: int, list: Array):
	if g.get("universe") == null or wi != int(g.universe.outlaw_wi()):
		return
	var now := _now()
	for o in list.duplicate():
		if str(o.get("kind", "")) == "prize" and (now - float(o.get("t", now)) > REFRESH or int(flows(int(o.si)).get(str(o.fac), 0)) == 0):
			list.erase(o)
	for o in list:
		if str(o.get("kind", "")) == "prize":
			return
	var po := offer(wi, int(g.merc.st().next_id), g.merc.roll_tier(), g.merc.rng)
	if not po.is_empty():
		g.merc.st().next_id = int(g.merc.st().next_id) + 1
		po.t = now
		list.append(po)

## merc.accept: a prize was taken.
func start(j: Dictionary):
	j.got = 0
	j.ships = []
	j.until = _now() + TIME

func describe(j: Dictionary) -> String:
	var n := int(j.need)
	if int(j.get("got", 0)) >= n and j.has("until"):
		return "collect your prize at Gallows Rock (%s CR)" % g.fmt(float(j.pay))
	return "take %d %s freight lot%s out of %s for the Lantern Syndicate (%s CR, piracy)" % [n, _short(str(j.fac)), "" if n == 1 else "s", str(j.station), g.fmt(float(j.pay))]

func blurb(j: Dictionary) -> String:
	var f := _short(str(j.fac))
	var fl := flows(int(j.si))
	return ("The Syndicate wants %s freight hit at %s: %d of its lots are moving there now. Haulers flying %s lots are marked once you're in the system. Interdict one, then disable or destroy it: whatever spills is yours to loot and sell. Take %d, then dock back at Gallows Rock to collect. " +
		"Every lot you take is gone from the %s economy and weakens its garrisons a little (Hurts %s). Piracy: the law hears about it.") % [f, str(j.station), int(fl.get(str(j.fac), 0)), f, int(j.need), f, f]

## merc.step: count beaten ships, mark prey, collect at the den, time out.
func step(j: Dictionary):
	if _now() > float(j.get("until", INF)) and int(j.got) < int(j.need):
		g.merc.finish(j, false, "the Syndicate gave the job to someone else")
		return
	var wi := int(j.wi)
	if wi == int(g.S.current):
		var w: Dictionary = g.S.worlds[wi]
		for sid in (j.ships as Array).duplicate():
			var o: Dictionary = g.combat.find(w, int(sid))
			if o.is_empty() or o.get("disabled", false):
				j.ships.erase(sid)
				j.got = int(j.got) + 1
				if int(j.got) >= int(j.need):
					g.notify("Prize taken: dock at Gallows Rock to collect %s CR" % g.fmt(float(j.pay)), Color("#ffb347"))
		if g.get("traffic") != null and int(j.got) < int(j.need):
			for a in g.traffic.agents:
				if int(a.get("leg", {}).get("wi", -1)) == wi and not a.has("mark") and carries(a, str(j.fac)):
					a.mark = int(j.id)
	if int(j.got) >= int(j.need) and g.get("contracts_app") != null and g.contracts_app.at_den():
		collect(j)

## Docked at Gallows Rock with the lots taken: pay out.
func collect(j: Dictionary):
	if int(j.got) < int(j.need):
		return
	st().prizes = int(st().get("prizes", 0)) + 1
	if g.get("orgs") != null:
		g.orgs.change(ORG, ORG_PTS, "Prize collected")
	g.merc.finish(j, true)

## The nearest marked prey for a prize in this system: [position, call] or [].
func prey(j: Dictionary) -> Array:
	if int(j.wi) != int(g.S.current) or g.get("traffic") == null:
		return []
	for sid in j.ships:
		var o: Dictionary = g.combat.find(g.S.worlds[int(j.wi)], int(sid))
		if not o.is_empty():
			return [o.p, str(o.get("call", ""))]
	var best := []
	var bd := INF
	for a in g.traffic.agents:
		if int(a.get("mark", -1)) != int(j.id):
			continue
		var w: Array = g.traffic.where(a)
		if w[0] == null:
			continue
		var d: float = (w[0] as Vector2).distance_to(g.S.player)
		if d < bd:
			bd = d
			best = [w[0], str(a.call)]
	return best

func hud(j: Dictionary) -> String:
	var f := _short(str(j.fac)).to_upper()
	if int(j.got) >= int(j.need):
		return "PRIZE %s: taken. Dock at Gallows Rock to collect" % f
	if int(j.wi) != int(g.S.current):
		return ""
	var p := prey(j)
	if p.is_empty():
		return "PRIZE %s %d / %d: waiting for a hauler with %s freight to launch" % [f, int(j.got), int(j.need), f]
	return "PRIZE %s %d / %d: %s  %d m" % [f, int(j.got), int(j.need), str(p[1]), int((p[0] as Vector2).distance_to(g.S.player) / 10.0)]

func career_line() -> String:
	var s := st()
	if int(s.lots) == 0:
		return ""
	var parts: Array = []
	for d in g.factions.DEFS:
		if int(s.by.get(d.key, 0)) > 0:
			parts.append("%s %d" % [str(d.short), int(s.by[d.key])])
	return "Real freight taken: %d lots, %d units (%s)  //  prizes collected %d" % [int(s.lots), int(s.units), ", ".join(parts), int(s.get("prizes", 0))]
