extends RefCounted
## Mission influence (galaxy plan step 1, after 9.5): the missions you pick
## shift faction power.
##
## Angus's rule (20 Dec 2026): every faction offers missions; the factions
## you work for most slowly gain power and territory, the ones you work
## against slowly weaken, and no faction is ever eliminated. Reputation
## moves with the same choice (reputation.gd calls in here).
##
## Every finished contract has a faction it helps (its poster, when that is
## one of the three AI factions) and a faction it hurts (its target:
## reputation.rival_of for board missions, the rival worked out for other
## careers). A push never flips a system. It feeds the levers the galaxy
## sim already runs (galaxy_sim.strategy):
##   help  credits into the poster's treasury, about MINUTES of its own
##         income, so it buys garrisons and plants colonies sooner
##   hurt  garrison strength off the target, in the mission's system when it
##         holds it, else spread over its systems; a garrison is never
##         pushed below FLOOR of its cap, and a faction already down to
##         FLOOR of its home baseline takes nothing more
## Each faction's pushes taper after TAPER pushes within TAPER_T seconds, so
## one player tips close fights but can't topple a faction alone. A faction
## that holds less of the galaxy than the average pays more on the board
## (pay_mult, up to UNDERDOG), which pulls play back towards balance.
##
## Plan step 5: every push, galaxy-event kill and loyalty job leaves a
## touch on its system. When a system changes hands (a battle, a law
## handover, a colony claim) soon after you touched it on the winning side,
## on_flip() records it, and the Factions window names it.
##
## State: S.influence = {log: [{t, why, help, hurt, si, cr, pts}], recent:
## {fac: [times]}, net: {fac: pushes, + for help, - for hurt}, touch: [{t,
## si, help, hurt, why}], flips: [{t, si, from, to, kind, how: [why]}]}.

const MINUTES := 3.0          # one Easy mission ~ this many minutes of the faction's income
const TIER_STEP := 0.25       # each tier above Easy adds this share
const TAPER := 5              # pushes per faction within TAPER_T at full weight
const TAPER_T := 3600.0
const FLOOR := 0.5            # share of a garrison's cap a mission push never goes below
const UNDERDOG := 0.3         # most extra board pay for the faction with the least galaxy
const HELP_STOCK := 0.1   # share of a full front stockpile (supply_runs.FULL) one Easy job adds (9.6)
const LOG := 20
const TOUCH_T := 1800.0       # a touch counts towards a battle or colony this long
const LAW_T := 3600.0         # and towards a law handover (an occupation's length) this long
const TOUCH_MAX := 60
const FLIPS := 10

var g
var store_key := "influence"

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"log": [], "recent": {}, "net": {}, "touch": [], "flips": []}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	for k in ["log", "touch", "flips"]:
		if not s.get(k) is Array:
			s[k] = []
	for k in ["recent", "net"]:
		if not s.get(k) is Dictionary:
			s[k] = {}
	return s

func _now() -> float:
	return float(g.S.get("play_time", 0.0))

func _ai(f: String) -> bool:
	return f != "" and g.factions.is_ai(f)

func short(f: String) -> String:
	return str(g.factions.def(f).get("short", f))

# ------------------------------------------------------------------ pushes

## Credits a faction's systems bring in per second (before upkeep).
func income_rate(f: String) -> float:
	var t := 0.0
	for si in g.gsim.systems_of(f):
		t += g.gsim.income(int(si))
	return t

## Weight 0..1 of the next push for this faction: full for the first TAPER
## within the hour, then less with each one.
func weight(f: String) -> float:
	var rc: Array = st().recent.get(f, [])
	var now := _now()
	var n := 0
	for t in rc:
		if now - float(t) < TAPER_T:
			n += 1
	return 1.0 if n < TAPER else float(TAPER) / float(n + 1)

func _note(f: String, d: int):
	var s := st()
	var now := _now()
	var rc: Array = []
	for t in s.recent.get(f, []):
		if now - float(t) < TAPER_T:
			rc.append(t)
	rc.append(now)
	s.recent[f] = rc
	s.net[f] = int(s.net.get(f, 0)) + d

## A finished contract: helps `help`, hurts `hurt` (either may be "" or a
## non-AI poster, which changes nothing), around system si. Returns what it
## did: {cr: credits to the helper, pts: garrison taken off the target}.
## With force, the hurt lands on hurt's fleet attacking si (a siege), when
## there is one, instead of its garrisons.
func push(help: String, hurt: String, si: int, tier := 0, why := "contract", force := false) -> Dictionary:
	var out := {"cr": 0.0, "pts": 0.0}
	if g.get("gsim") == null:
		return out
	if hurt == help:
		hurt = ""
	var tm := 1.0 + TIER_STEP * clampi(tier, 0, 4)
	var h := help if _ai(help) else ""
	var x := hurt if _ai(hurt) else ""
	if h == "" and x == "":
		return out
	if h != "":
		var w := weight(h)
		var cr := income_rate(h) * MINUTES * 60.0 * tm * w
		var e: Dictionary = g.factions.econ(h)
		e.credits = float(e.credits) + cr
		out.cr = cr
		# 9.6: a faction's garrisons are bound by supply, not money, so help
		# also lands as war stores at its worst-supplied front
		if g.get("sruns") != null:
			out.stock = g.sruns.help(h, si, HELP_STOCK * tm * w)
		_note(h, 1)
	if x != "":
		var pts: float = income_rate(x) * MINUTES * 60.0 * tm * weight(x) / g.gsim.STRENGTH_COST
		out.pts = hit_force(x, si, pts) if force else weaken(x, si, pts)
		_note(x, -1)
	touch(si, h, x, why)
	var lg: Array = st().log
	lg.append({"t": _now(), "why": why, "help": h, "hurt": x, "si": si, "cr": snappedf(float(out.cr), 0.1), "pts": snappedf(float(out.pts), 0.01)})
	if lg.size() > LOG:
		st().log = lg.slice(lg.size() - LOG)
	return out

## Take up to `pts` garrison strength off faction f, from system si if it
## holds it, else across its systems by strength. Never below FLOOR of a
## garrison's cap, nothing at all once f is down to FLOOR of its home
## baseline. Returns the strength taken.
func weaken(f: String, si: int, pts: float) -> float:
	var gs: Dictionary = g.gsim.gs()
	var base := float(g.gsim.baseline(f).get("cap", 0.0))
	var mine: Array = g.gsim.systems_of(f)
	var total := 0.0
	for m in mine:
		total += float(gs.strength.get(str(m), 0.0))
	if mine.is_empty() or total <= base * FLOOR:
		return 0.0
	pts = minf(pts, total - base * FLOOR)
	var order: Array = []
	if mine.has(si):
		order.append([si, pts])
	else:
		for m in mine:
			var s := float(gs.strength.get(str(m), 0.0))
			if s > 0.0:
				order.append([int(m), pts * s / total])
	var taken := 0.0
	for pr in order:
		var k := str(pr[0])
		var cur := float(gs.strength.get(k, 0.0))
		var room := maxf(0.0, cur - g.gsim.garrison_cap(int(pr[0])) * FLOOR)
		var d := minf(float(pr[1]), room)
		if d > 0.0:
			gs.strength[k] = cur - d
			taken += d
	return taken

## Take up to `pts` off faction f's fleet besieging si (at most FORCE_MAX of
## it per push); with no such fleet, off its garrisons (weaken). A fleet is
## not a home garrison, so this never touches a faction's floor.
const FORCE_MAX := 0.5
func hit_force(f: String, si: int, pts: float) -> float:
	var c: Dictionary = g.gsim.gs().contested.get(str(si), {})
	if c.is_empty() or str(c.get("att", "")) != f:
		return weaken(f, si, pts)
	var d := minf(pts, float(c.s) * FORCE_MAX)
	c.s = float(c.s) - d
	return d

## A board mission (economy.complete via reputation.on_board_mission).
func on_board(o: Dictionary, hurt: String):
	if o.has("ckey") and g.get("cjobs") != null:
		g.cjobs.settle(o, hurt)
		return
	if o.has("story") and g.get("story") != null:
		g.story.settle(o, hurt)
		return
	push(str(o.get("faction", "")), hurt, mission_si(o), int(o.get("tier", 0)), str(g.jobs.KIND_NAMES.get(str(o.get("kind", "")), "Mission")))

## The system a board mission happens in.
func mission_si(o: Dictionary) -> int:
	var wi := int(o.get("planet", -1))
	if wi >= 0 and wi < g.db.planets.size():
		return g.db.system_of(wi)
	if int(o.get("client", -1)) >= 0:
		return int(o.client)
	return g.db.system_of(int(g.S.current))

# ------------------------------------------------------------------ board

## Board pay multiplier for work from faction f: 1 for a faction holding at
## least the average share of the galaxy, up to 1 + UNDERDOG for one with
## nothing beyond its home.
func pay_mult(f: String) -> float:
	if not _ai(f) or g.get("galaxy") == null:
		return 1.0
	var tot := 0.0
	var n := 0
	for d in g.factions.DEFS:
		tot += g.galaxy.share(str(d.key))
		n += 1
	var avg := tot / maxf(1.0, float(n))
	if avg <= 0.0:
		return 1.0
	var sh: float = g.galaxy.share(f)
	return 1.0 + UNDERDOG * clampf((avg - sh) / avg, 0.0, 1.0)

## Raise a fresh board offer's pay for an underdog poster.
func apply_underdog(o: Dictionary):
	if o.is_empty() or not o.has("reward"):
		return
	var m := pay_mult(str(o.get("faction", "")))
	if m > 1.01:
		o.reward.credits = g.pay.tidy(float(o.reward.credits) * m)
		o.underdog = int(round((m - 1.0) * 100.0))

## "Helps Concord · Hurts Vharr" for a board mission ("" when it moves no
## faction).
func sway_text(o: Dictionary, hurt := "") -> String:
	var bits: Array = []
	var h := str(o.get("faction", ""))
	if _ai(h):
		bits.append("Helps " + short(h))
	if _ai(hurt) and hurt != h:
		bits.append("Hurts " + short(hurt))
	if bits.is_empty():
		return ""
	if str(o.get("sway_note", "")) != "":
		bits.append(str(o.sway_note))    # conflict_jobs: loyalty or tension it moves
	var t := " · ".join(bits)
	if int(o.get("underdog", 0)) > 0:
		t += "  (underdog pay +%d%%)" % int(o.underdog)
	return t

# ------------------------------------------------------------------ window

## "Last 20 missions: Concord +8, Clans +3, Vharr -5" ("" before any).
func summary() -> String:
	var lg: Array = st().log
	if lg.is_empty():
		return ""
	var tally := {}
	for e in lg:
		if str(e.help) != "":
			tally[e.help] = int(tally.get(e.help, 0)) + 1
		if str(e.hurt) != "":
			tally[e.hurt] = int(tally.get(e.hurt, 0)) - 1
	var parts: Array = []
	for d in g.factions.DEFS:
		if tally.has(d.key):
			parts.append("%s %+d" % [str(d.short), int(tally[d.key])])
	return "Last %d mission%s: %s" % [lg.size(), "" if lg.size() == 1 else "s", ", ".join(parts)]

## Newest first: "Convoy escort: Concord +1,240 CR, Clans -3.2 garrison".
func recent(n := 5) -> Array:
	var out: Array = []
	var lg: Array = st().log
	for i in range(lg.size() - 1, maxi(-1, lg.size() - 1 - n), -1):
		var e: Dictionary = lg[i]
		var bits: Array = []
		if str(e.help) != "":
			bits.append("%s +%s CR" % [short(str(e.help)), g.fmt(float(e.cr))])
		if str(e.hurt) != "":
			bits.append(("%s -%.1f garrison" % [short(str(e.hurt)), float(e.pts)]) if float(e.pts) > 0.0 else "%s held (can't fall further)" % short(str(e.hurt)))
		out.append("%s: %s" % [str(e.why), ", ".join(bits)])
	return out

# ------------------------------------------------- the why (plan step 5)

## Note that you worked for `help` and against `hurt` at system si (a push,
## a galaxy-event kill, a loyalty job). A repeat of the same work there
## within a minute only refreshes the old touch.
func touch(si: int, help: String, hurt: String, why: String):
	if si < 0 or (not _ai(help) and not _ai(hurt)):
		return
	var tl: Array = st().touch
	var now := _now()
	for e in tl:
		if int(e.si) == si and str(e.help) == help and str(e.hurt) == hurt and str(e.why) == why and now - float(e.t) < 60.0:
			e.t = now
			return
	tl.append({"t": now, "si": si, "help": help if _ai(help) else "", "hurt": hurt if _ai(hurt) else "", "why": why})
	if tl.size() > TOUCH_MAX:
		st().touch = tl.slice(tl.size() - TOUCH_MAX)

## Your recent work at si that helped `to` or hurt `from`, newest first.
func touches(si: int, from: String, to: String, window: float) -> Array:
	var out: Array = []
	var now := _now()
	var tl: Array = st().touch
	for i in range(tl.size() - 1, -1, -1):
		var e: Dictionary = tl[i]
		if now - float(e.t) > window:
			break
		if int(e.si) != si:
			continue
		if (to != "" and str(e.help) == to) or (from != "" and str(e.hurt) == from):
			out.append(e)
	return out

const FLIP_VERB := {"taken": "took", "liberated": "liberated", "law": "now rule", "colony": "claimed"}

## A system changed hands (galaxy_sim battles and sovereignty, colonies).
## When your recent work there was on the winning side, record it.
func on_flip(si: int, from: String, to: String, kind: String, offline := false):
	if not _ai(to):
		return
	var ts := touches(si, from, to, LAW_T if kind == "law" else TOUCH_T)
	if ts.is_empty():
		return
	var how: Array = []
	for e in ts:
		if not how.has(str(e.why)) and how.size() < 3:
			how.append(str(e.why))
	var fl: Array = st().flips
	fl.append({"t": _now(), "si": si, "from": from, "to": to, "kind": kind, "how": how})
	if fl.size() > FLIPS:
		st().flips = fl.slice(fl.size() - FLIPS)
	if g.get("news") != null:
		g.news.report("you", "Partly your doing: " + flip_text(fl.back()), [si], {"hist": true, "mine": true})
	if not offline and not g.smoke:
		g.notify("Partly your doing: " + flip_text(fl.back()), g.factions.color(to))

## "The Clans took Ironwake from the Vharr (your Convoy escort, Battle)".
func flip_text(e: Dictionary) -> String:
	var nm := str(g.db.systems[int(e.si)].name) if int(e.si) < g.db.systems.size() else "?"
	var to := short(str(e.to))
	var line: String
	match str(e.kind):
		"law":
			line = "%s law now rules %s" % [to, nm]
		"colony":
			line = "the %s claimed %s with a new outpost" % [to, nm]
		_:
			line = "the %s %s %s" % [to, FLIP_VERB.get(str(e.kind), "took"), nm]
			if _ai(str(e.from)):
				line += " from the " + short(str(e.from))
	line = line.substr(0, 1).to_upper() + line.substr(1)
	return "%s (your %s)" % [line, ", ".join(e.how)] if not (e.how as Array).is_empty() else line

## Newest first, for the Factions window.
func flips(n := 5) -> Array:
	var out: Array = []
	var fl: Array = st().flips
	for i in range(fl.size() - 1, maxi(-1, fl.size() - 1 - n), -1):
		out.append(flip_text(fl[i]))
	return out
