extends RefCounted
## Conflict contracts (galaxy plan step 2, after mission influence): every
## live blockade, raid and siege from galaxy/conflicts.gd, and every faction
## colony still growing (factions/colonies.gd 9.5), posts real work on the
## space mission board. Reached as g.cjobs; economy.step calls step().
##
##   blockade    break   the cut-off side pays you to hunt the blockade's
##                       flight leader off the system it stands on; doing it
##                       lifts the blockade at once
##               run     relief supplies past the blockader's cordon to the
##                       cut-off end of the route
##   raid        hunt    the raided side pays you to hunt the raiders where
##                       their freight lands; doing it ends the raid
##               escort  a freight convoy for the raided side past them
##   siege /     defend  the defender pays you to drive off the attackers'
##   liberation          vanguard; it hits the attacking force itself
##               relief  supplies through the siege lines (same hit)
##               attack  the attacker pays you to take out a picket; it
##                       weakens the defender's garrison there
##   colony      guard   the colony's faction pays you to escort a supply
##                       convoy past its enemies (or Gallows Rock pirates)
##
## The jobs are the board's own field missions (jobs.gd: jumpers, blockade,
## convoy) moved to the conflict's system, with the conflict's factions as
## poster and foe, so they play the way the board already does. Finishing
## one goes through mission influence (influence.gd) like any board job:
## the poster gains, the foe loses, under the same taper and floors, so no
## faction falls because of you. Offers come only for events near you or on
## your plotted route (conflicts.relevant), only from posters that will deal
## with you, and leave the board when their cause ends; a job you already
## took stays yours. This replaces the old invented blockade job and the
## random blockade twist on cargo runs.
##
## Plan step 4 adds two more causes, both still board jobs:
##   occupation  sabotage  the legal owner (galaxy.sovereign) pays for a
##                         strike on the occupier's picket
##               smuggle   supplies for the resistance past the occupier
##               patrol    the occupier pays you to hunt resistance fighters
##               aid       an aid convoy for the occupier to win the people
##               Resistance work raises the people's loyalty to their legal
##               owner (galaxy_sim 9.1), pacification wears it down, by
##               LOYAL_PUSH a job (about five minutes of occupation), so the
##               law changes later or sooner; at 0 the sim hands the system
##               to the occupier on its next step.
##   relations   envoy     the side losing a war or rivalry pays you to
##                         escort its envoy past hardliners: tension between
##                         the pair drops by ENVOY_T (and a war grows ENVOY_WEARY
##                         wearier, so a ceasefire comes sooner); hurts nobody
##               proof     the stronger side pays you to carry proof of a
##                         border clash past the other side's patrols:
##                         tension rises by ENVOY_T
##               Tension still drifts back towards its measured causes
##               (diplomacy.gd, about 30 min), so one job nudges, a run of
##               them tips a relation.
## Both scale with the job's tier and the poster's influence taper, and
## repost every REPOST_T while their cause lasts.
##
## Offer fields on top of a board job: ckey (cause key), cbase (the cause
## without its repost round), role, cname (board label), why (the cause,
## one line), foe, sway_note (the extra line on its card), and its cause:
## cid (conflict id), csi + cstage (colony), lsi + lsov + lctl
## (occupation) or ra + rb (relation). State: S.cjobs = {posted: {ckey:
## play time}}.

const MAX_OFFERS := 6          # conflict offers on the board at once (beyond the ordinary ones)
const SYNC_T := 10.0           # s between looks at the conflict list
const PAY := 1.25              # conflict work pays over the same job's base pay
const KEEP_T := 7200.0         # posted keys are forgotten after this
const REPOST_T := 900.0        # s before occupation and relation work posts again
const LOYAL_PUSH := 8.0        # loyalty one Easy occupation job moves (~5 min of occupation)
const ENVOY_T := 8.0           # tension one Easy envoy or proof job moves
const ENVOY_WEARY := 8.0       # war weariness one Easy envoy adds
const ROLES := {
	"break": {"kind": "jumpers", "name": "Break the blockade"},
	"run": {"kind": "blockade", "name": "Blockade run"},
	"hunt": {"kind": "jumpers", "name": "Hunt the raiders"},
	"escort": {"kind": "convoy", "name": "Freight escort"},
	"defend": {"kind": "jumpers", "name": "Defend the system"},
	"relief": {"kind": "blockade", "name": "Siege relief"},
	"attack": {"kind": "jumpers", "name": "Join the attack"},
	"guard": {"kind": "convoy", "name": "Colony escort"},
	"sabotage": {"kind": "jumpers", "name": "Resistance strike"},
	"smuggle": {"kind": "blockade", "name": "Resistance supplies"},
	"patrol": {"kind": "jumpers", "name": "Pacification patrol"},
	"aid": {"kind": "convoy", "name": "Occupation aid convoy"},
	"envoy": {"kind": "convoy", "name": "Envoy escort"},
	"proof": {"kind": "blockade", "name": "Proof of a clash"},   # DISPUTE's name between neutrals
}
## Occupation roles: +1 raises loyalty to the legal owner, -1 wears it down.
const LOYAL_ROLES := {"sabotage": 1, "smuggle": 1, "patrol": -1, "aid": -1}
## Relation roles and the states each can be posted in.
const REL_ROLES := {"envoy": ["war", "ceasefire", "tension", "neutral"], "proof": ["ceasefire", "tension", "peace", "neutral"]}
const DISPUTE := "Evidence in a trade dispute"
## Roles whose hurt lands on the attacking fleet, not the foe's garrisons.
const FORCE_ROLES := ["defend", "relief"]
## Roles that end their conflict when done.
const ENDS := {"break": "a hired captain broke it", "hunt": "a hired captain drove the raiders off"}

var g
var store_key := "cjobs"
var _t := 0.0

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"posted": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.get("posted") is Dictionary:
		s.posted = {}
	return s

func _now() -> float:
	return float(g.S.get("play_time", 0.0))

func is_conflict(o: Dictionary) -> bool:
	return o.has("ckey")

# ------------------------------------------------------------------- step

func step(dt: float):
	_t -= dt
	if _t > 0.0:
		return
	_t = SYNC_T
	sync()

## Drop offers whose cause has ended, post new ones for live causes.
func sync():
	if g.get("conflicts") == null or not g.S.has("contracts"):
		return
	var c: Dictionary = g.S.contracts
	var n := 0
	for o in c.offers.duplicate():
		if not is_conflict(o):
			continue
		if not live(o):
			c.offers.erase(o)
		else:
			n += 1
	var posted: Dictionary = st().posted
	for k in posted.keys():
		if _now() - float(posted[k]) > KEEP_T:
			posted.erase(k)
	var open := {}
	for o in c.offers + c.get("active", []):
		if o.has("cbase"):
			open[str(o.cbase)] = true
	for cand in candidates():
		if n >= MAX_OFFERS:
			break
		if posted.has(str(cand.key)) or open.has(str(cand.get("base", cand.key))):
			continue
		var o := make(cand)
		if o.is_empty():
			continue
		open[str(o.cbase)] = true
		c.offers.append(o)
		posted[str(cand.key)] = _now()
		n += 1

## Two sides stopped fighting for good (diplomacy._settle): offers against
## either go, and work you already took is against pirates instead.
func on_settled(a: String, b: String):
	if not g.S.has("contracts"):
		return
	var c: Dictionary = g.S.contracts
	c.offers = (c.offers as Array).filter(func(o): return not _between(o, a, b))
	for o in c.get("active", []):
		if not _between(o, a, b):
			continue
		var was: String = g.conflicts.who(str(o.foe))
		o.foe = g.conflicts.PIRATES
		o.text = str(o.get("text", "")).replace("the " + was, "the pirate").replace(was, "pirate").replace("Clan blockade", "pirate blockade")

func _between(o: Dictionary, a: String, b: String) -> bool:
	if o.has("story"):
		return false
	var f := str(o.get("foe", ""))
	if o.has("ckey"):
		return f in [a, b] and str(o.get("faction", "")) in [a, b]
	return f == "rust" and str(o.get("kind", "")) == "blockade"

## Whether an offer's cause is still on.
func live(o: Dictionary) -> bool:
	if o.has("cid"):
		var e: Dictionary = g.conflicts.get_event(int(o.cid))
		return not e.is_empty() and str(e.phase) != "over"
	if o.has("csi") and g.get("colonies") != null:
		var col: Dictionary = g.colonies.fcol(int(o.csi))
		return not col.is_empty() and str(col.fac) == str(o.faction) and int(col.stage) == int(o.cstage)
	if o.has("lsi"):
		var si := int(o.lsi)
		return g.galaxy.occupied(si) and g.galaxy.sovereign(si) == str(o.lsov) and g.galaxy.controller(si) == str(o.lctl)
	if o.has("ra") and g.get("diplomacy") != null:
		return g.diplomacy.rel_state(str(o.ra), str(o.rb)) in REL_ROLES.get(str(o.role), [])
	return false

# -------------------------------------------------------------- candidates

func _owner(si: int) -> String:
	return str(g.galaxy.state().owner.get(str(si), ""))

## Who is hurt by pirates on route r: [faction, the end to post at] for
## the holder of either end, else the faction with the most freight on it
## (["", -1] when nobody's goods cross it).
func _raid_victim(r: Dictionary) -> Array:
	for end in [int(r.ib), int(r.ia)]:
		if poster_ok(_owner(end)):
			return [_owner(end), end]
	var by := {}
	var at := {}
	for f in g.market.freight():
		if not (f.get("via", []) as Array).has(str(r.id)) or int(f.get("hauler", -1)) == g.market.PLAYER:
			continue
		var o: String = g.piracy.owner(f) if g.get("piracy") != null else ""
		if poster_ok(o):
			by[o] = float(by.get(o, 0.0)) + float(f.n)
			at[o] = int(f.to)
	var best := ""
	for o in by:
		if best == "" or float(by[o]) > float(by[best]):
			best = o
	if best == "":
		return ["", -1]
	var end := int(r.ia) if g.market.hops(int(at[best]), int(r.ia)) <= g.market.hops(int(at[best]), int(r.ib)) else int(r.ib)
	return [best, end]

## A faction that will post work for you.
func poster_ok(f: String) -> bool:
	if f == "" or not g.factions.is_ai(f):
		return false
	var rp = g.get("reputation")
	return rp == null or not rp.refuses_work(f)

## A faction or the pirates that can be the other side of a job.
func foe_ok(f: String) -> bool:
	return f == g.conflicts.PIRATES or (f != "" and g.factions.is_ai(f))

func _cand(key: String, role: String, fac: String, foe: String, si: int, why: String, extra := {}) -> Dictionary:
	var d := {"key": key, "role": role, "fac": fac, "foe": foe, "si": si, "why": why}
	d.merge(extra)
	return d

## The work every live cause would post, nearest first: [{key, role, fac,
## foe, si, why, cid | csi + cstage}].
func candidates() -> Array:
	var out: Array = []
	var cf = g.conflicts
	for e in cf.active():
		if not cf.relevant(e):
			continue
		var id := int(e.id)
		var by := str(e.by)
		var vs := str(e.vs)
		var why := str(e.why)
		var x := {"cid": id}
		match str(e.kind):
			"blockade":
				var r: Dictionary = g.routes.of(str(e.route))
				if r.is_empty():
					continue
				var cut: int = g.routes.other_end(r, int(e.si))
				if poster_ok(vs) and foe_ok(by):
					out.append(_cand("c%d:break" % id, "break", vs, by, int(e.si), why, x))
					out.append(_cand("c%d:run" % id, "run", vs, by, cut, why, x))
			"raid":
				var r: Dictionary = g.routes.of(str(e.route))
				if r.is_empty():
					continue
				var land: int = g.routes.other_end(r, int(e.si))
				var victim := vs if vs != "" else _owner(land)
				if vs == "" and not poster_ok(victim):
					# 10.5: pirates often raid a lane that does not touch their
					# port; whoever holds an end, else whoever's freight is on
					# it, wants them gone
					var pick := _raid_victim(r)
					victim = str(pick[0])
					if int(pick[1]) >= 0:
						land = int(pick[1])
				if poster_ok(victim) and foe_ok(by) and victim != by:
					out.append(_cand("c%d:hunt" % id, "hunt", victim, by, land, why, x))
					out.append(_cand("c%d:escort" % id, "escort", victim, by, land, why, x))
			"siege", "liberation":
				var si := int(e.si)
				if poster_ok(vs) and foe_ok(by):
					out.append(_cand("c%d:defend" % id, "defend", vs, by, si, why, x))
				if poster_ok(by) and foe_ok(vs):
					out.append(_cand("c%d:attack" % id, "attack", by, vs, si, why, x))
				if poster_ok(vs) and foe_ok(by) and str(e.phase) == "on":
					out.append(_cand("c%d:relief" % id, "relief", vs, by, si, why, x))
	if g.get("colonies") != null:
		var cols: Dictionary = g.colonies.fcols()
		for k in cols:
			var col: Dictionary = cols[k]
			var si := int(k)
			var fac := str(col.get("fac", ""))
			if int(col.get("stage", 0)) >= 3 or not poster_ok(fac) or not near(si):
				continue
			var foe := colony_foe(fac)
			var why := "The %s are growing a colony at %s and need its supply runs protected from %s." % [
				cf.who(fac), cf.sname(si), "the " + cf.who(foe) if foe != cf.PIRATES else cf.who(foe)]
			out.append(_cand("col%d:%d:%s" % [si, int(col.stage), fac], "guard", fac, foe, si, why, {"csi": si, "cstage": int(col.stage)}))
	out.append_array(occupation_cands())
	out.append_array(relation_cands())
	return out

## A cause that keeps posting while it lasts: its key changes every REPOST_T.
func _round(base: String) -> String:
	return "%s:%d" % [base, int(_now() / REPOST_T)]

## Resistance and pacification work for every occupied system near you
## (plan step 4): the legal owner posts resistance, the occupier pacification.
func occupation_cands() -> Array:
	var out: Array = []
	var cf = g.conflicts
	var s: Dictionary = g.galaxy.state()
	for k in s.owner.keys():
		var si := int(k)
		if not g.galaxy.occupied(si) or not near(si):
			continue
		var sv: String = g.galaxy.sovereign(si)
		var ctl: String = g.galaxy.controller(si)
		if not g.factions.is_ai(sv) or not g.factions.is_ai(ctl):
			continue
		var loy := int(round(g.galaxy.loyalty(si)))
		var x := {"lsi": si, "lsov": sv, "lctl": ctl}
		if poster_ok(sv):
			var why := "The %s occupy %s; its people are still %d%% loyal to the %s. Resistance keeps %s law from giving way." % [cf.who(ctl), cf.sname(si), loy, cf.who(sv), g.influence.short(sv)]
			for role in ["sabotage", "smuggle"]:
				var base := "loy%d:%s:%s:%s" % [si, sv, ctl, role]
				out.append(_cand(_round(base), role, sv, ctl, si, why, x.merged({"base": base})))
		if poster_ok(ctl):
			var why := "The %s hold %s, but its people are still %d%% loyal to the %s. Calm it and %s law comes sooner." % [cf.who(ctl), cf.sname(si), loy, cf.who(sv), g.influence.short(ctl)]
			for role in ["patrol", "aid"]:
				var base := "loy%d:%s:%s:%s" % [si, sv, ctl, role]
				out.append(_cand(_round(base), role, ctl, sv, si, why, x.merged({"base": base})))
	return out

## Envoy and proof work for every faction pair whose relation can move
## (plan step 4). The weaker side wants talks, the stronger a pretext. The
## job runs to the nearest system near you held by the other side (envoy)
## or by the poster's own border (proof). Neutral pairs (the Concord and the
## Clans) only argue over trade: pirates are who gets in the way of that work.
func relation_cands() -> Array:
	var out: Array = []
	var dp = g.get("diplomacy")
	if dp == null:
		return out
	var rels: Dictionary = dp.relations()
	for pk in rels.keys():
		var ab: PackedStringArray = str(pk).split("|")
		var a := ab[0]
		var b := ab[1]
		var st_key: String = dp.rel_state(a, b)
		var t := int(round(float(rels[pk].get("tension", 0.0))))
		var weak := a if g.gsim.total_strength(a) <= g.gsim.total_strength(b) else b
		var strong := b if weak == a else a
		var x := {"ra": a, "rb": b}
		var quarrel: bool = dp.neutral(a, b)
		var head := "%s and %s: %s, tension %d." % [g.influence.short(a), g.influence.short(b), dp.rel_name(st_key), t]
		if st_key in REL_ROLES.envoy and poster_ok(weak):
			var si := nearest_of(strong)
			if si >= 0:
				var why := head + " Talks would ease it" + (" and bring a ceasefire sooner." if st_key == "war" else ".")
				var base := "rel%s:envoy" % pk
				out.append(_cand(_round(base), "envoy", weak, g.conflicts.PIRATES if quarrel else strong, si, why, x.merged({"base": base})))
		if st_key in REL_ROLES.proof and poster_ok(strong):
			var si := nearest_of(strong)
			if si >= 0:
				var why := head + (" Evidence of smuggling would raise it and could stop trade between them." if quarrel else " Proof of a clash would raise it.")
				var base := "rel%s:proof" % pk
				out.append(_cand(_round(base), "proof", strong, g.conflicts.PIRATES if quarrel else weak, si, why, x.merged({"base": base})))
	return out

## The nearest known system near you that faction f holds (-1 if none).
func nearest_of(f: String) -> int:
	var here: int = g.db.system_of(int(g.S.current))
	var best := -1
	var bd := 999
	for si in g.gsim.systems_of(f):
		if not near(int(si)):
			continue
		var d: int = 0 if int(si) == here else g.galaxy.route(here, int(si), false).size() - 1
		if d < bd:
			bd = d
			best = int(si)
	return best

## A known system within warning range (conflicts.MAX_JUMPS) of you.
func near(si: int) -> bool:
	if g.galaxy.known(si) < 1:
		return false
	var here: int = g.db.system_of(int(g.S.current))
	if si == here:
		return true
	var p: Array = g.galaxy.route(here, si, false)
	return p.size() > 1 and p.size() - 1 <= g.conflicts.MAX_JUMPS

## Who preys on a faction's colony supply: a faction at war with it, else
## the Gallows Rock pirates.
func colony_foe(fac: String) -> String:
	for o in g.gsim.PERSONA:
		if o != fac and g.gsim.at_war(fac, o):
			return o
	return g.conflicts.PIRATES

# -------------------------------------------------------------------- make

## A board offer for one candidate ({} when it can't be posted).
func make(cand: Dictionary) -> Dictionary:
	var role: Dictionary = ROLES.get(str(cand.role), {})
	if role.is_empty():
		return {}
	var si := int(cand.si)
	if si < 0 or si >= g.db.systems.size():
		return {}
	var wi: int = g.universe.station_planet(si)
	if wi < 0 or not g.jobs.world_ok(wi):
		return {}
	var fac := str(cand.fac)
	var kind := str(role.kind)
	var tier: int = g.jobs.tier_open(fac)
	if fac == "vharr":
		tier = mini(tier, 1)    # Vharr work tops out at Standard (economy.gd)
	tier = clampi(tier, 0, g.jobs.TOP)
	var c: Dictionary = g.S.contracts
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var o := {"id": int(c.get("next", 1)), "faction": fac, "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
	var reward := {"credits": 0.0, "items": {}, "rep": (10.0 + top * 2.0) * (1.0 + 0.5 * tier)}
	if not g.jobs.make(o, reward, top):
		return {}
	c.next = int(o.id) + 1
	# move the board job to the conflict, at the poster's tier
	o.tier = tier
	o.planet = wi
	o.site = g.jobs.rim_pos(wi)
	o.foe = str(cand.foe)
	o.ckey = str(cand.key)
	o.role = str(cand.role)
	o.cname = DISPUTE if str(cand.role) == "proof" and str(cand.foe) == g.conflicts.PIRATES else str(role.name)
	o.why = str(cand.why)
	o.cbase = str(cand.get("base", cand.key))
	for k in ["cid", "csi", "cstage", "lsi"]:
		if cand.has(k):
			o[k] = int(cand[k])
	for k in ["lsov", "lctl", "ra", "rb"]:
		if cand.has(k):
			o[k] = str(cand[k])
	var jb = g.jobs
	# audit (Dec 2026): work two or more jumps out pays for the trip, so a
	# brand-new pilot saw 13-22K escorts beside a 2.6K drone sweep; it needs
	# a ship you bought, like Standard work (jobs.lock_text)
	if jb.jumps(int(g.S.current), wi) >= 2:
		o.min_ship = 1
	var pay: float = g.pay.job_pay(tier, float(jb.MINUTES[kind]) * jb.travel_mult(wi)) * PAY
	var who := str(g.conflicts.who(o.foe))
	var place: String = jb.place_name(wi)
	match kind:
		"jumpers":
			o.cls = jb.JUMPER_CLASS[tier]
			o.escorts = jb.JUMPER_ESCORTS[tier]
		"blockade":
			o.cordon = jb.CORDON_SIZE[tier]
			pay *= jb.BLOCKADE_RISK
		"convoy":
			o.n = jb.CONVOY_SHIPS[tier]
			o.need = jb.CONVOY_NEED[tier]
			o.waves = jb.CONVOY_WAVES[tier]
	reward.credits = g.pay.tidy(pay)
	o.text = job_text(o, who, place)
	o.sway_note = sway_note(o)
	jb.maybe_blueprint(o, reward)
	o.reward = reward
	if g.get("influence") != null:
		g.influence.apply_underdog(o)
	return o

func job_text(o: Dictionary, who: String, place: String) -> String:
	var cf = g.conflicts
	var e: Dictionary = cf.get_event(int(o.get("cid", -1))) if o.has("cid") else {}
	var r: Dictionary = g.routes.of(str(e.route)) if not e.is_empty() and str(e.route) != "" else {}
	var rn: String = cf.rname(r) if not r.is_empty() else ""
	var gang := (" + %d escort%s" % [int(o.escorts), "" if int(o.escorts) == 1 else "s"]) if int(o.get("escorts", 0)) > 0 else ""
	var cls := (str(g.combat.cls(str(o.cls)).name) + gang) if o.has("cls") else ""
	match str(o.role):
		"break":
			return "Break the %s blockade of the %s route: hunt its flight leader off %s (%s)" % [who, rn, place, cls]
		"run":
			return "Run the %s blockade of the %s route: relief supplies past their cordon to the outpost off %s" % [who, rn, place]
		"hunt":
			return "Hunt the %s raiding the %s route, camped off %s (%s)" % [who, rn, place, cls]
		"escort":
			return "Escort a %d-ship freight convoy past the %s raiders off %s (%d must get through)" % [int(o.n), who, place, int(o.need)]
		"defend":
			return "Defend %s: drive off the %s vanguard (%s)" % [cf.sname(int(e.si)), who, cls]
		"relief":
			return "Siege relief: run supplies through the %s lines to the outpost off %s" % [who, place]
		"attack":
			return "Join the %s attack on %s: take out the %s picket (%s)" % [cf.who(str(o.faction)), cf.sname(int(e.si)), who, cls]
		"guard":
			return "Guard the %s colony at %s: escort a %d-ship supply convoy past %s (%d must get through)" % [
				cf.who(str(o.faction)), cf.sname(int(o.csi)), int(o.n), ("the " + who) if str(o.foe) != cf.PIRATES else who, int(o.need)]
		"sabotage":
			return "Resistance strike at %s: hit the %s occupation picket for the %s (%s)" % [cf.sname(int(o.lsi)), who, cf.who(str(o.faction)), cls]
		"smuggle":
			return "Smuggle supplies to the %s resistance at %s, past the %s cordon off %s" % [cf.who(str(o.faction)), cf.sname(int(o.lsi)), who, place]
		"patrol":
			return "Pacification patrol at %s: hunt %s resistance fighters off %s (%s)" % [cf.sname(int(o.lsi)), who, place, cls]
		"aid":
			return "Escort a %d-ship %s aid convoy to %s to win over its people (%d must get through)" % [int(o.n), cf.who(str(o.faction)), cf.sname(int(o.lsi)), int(o.need)]
		"envoy":
			if str(o.foe) == cf.PIRATES:
				return "Escort a %s envoy's %d-ship party to %s for trade talks, past %s (%d must get through)" % [cf.who(str(o.faction)), int(o.n), place, who, int(o.need)]
			return "Escort a %s envoy's %d-ship party to %s for talks, past %s hardliners (%d must get through)" % [cf.who(str(o.faction)), int(o.n), place, who, int(o.need)]
		"proof":
			if str(o.foe) == cf.PIRATES:
				return "Carry the %s evidence in a trade dispute with the %s past %s to %s" % [cf.who(str(o.faction)), cf.who(str(o.rb) if str(o.ra) == str(o.faction) else str(o.ra)), who, place]
			return "Carry proof of a %s border clash past their patrols to %s" % [who, place]
	return str(o.get("text", ""))

## The extra line on a card for work that moves loyalty or tension.
func sway_note(o: Dictionary) -> String:
	var role := str(o.get("role", ""))
	if LOYAL_ROLES.has(role):
		var sv: String = g.influence.short(str(o.lsov))
		return ("%s loyalty up at %s" if int(LOYAL_ROLES[role]) > 0 else "%s loyalty down at %s") % [sv, g.conflicts.sname(int(o.lsi))]
	if REL_ROLES.has(role):
		return "%s-%s tension %s" % [g.influence.short(str(o.ra)), g.influence.short(str(o.rb)), "down" if role == "envoy" else "up"]
	return ""

# ------------------------------------------------------------------- jobs

## The warship faction a conflict job's enemies are spawned as. Pirates share
## the Clans' ship stats and carry crew "pirate" (combat.spawn_pirate).
func ship_fac(o: Dictionary, dflt: String) -> String:
	var f := str(o.get("foe", dflt))
	if f in ["", "hunter", g.conflicts.PIRATES]:
		return "rust"
	return f

## The faction a conflict job hurts, for reputation and influence ("" for
## the pirates, who have no standing or garrisons).
func rival(o: Dictionary) -> String:
	var f := str(o.get("foe", ""))
	if str(o.get("role", "")) == "envoy":
		return ""    # peace talks work against nobody; the hardliners are not their government
	return "" if f == g.conflicts.PIRATES else f

## A finished conflict job (influence.on_board): push power like any board
## job, the siege roles against the attacking fleet, then end the conflict
## for the roles that break it.
func settle(o: Dictionary, hurt: String) -> Dictionary:
	var role := str(o.get("role", ""))
	# loyalty and tension take the poster's taper before this push counts
	var amt: float = g.influence.weight(str(o.get("faction", ""))) * (1.0 + g.influence.TIER_STEP * clampi(int(o.get("tier", 0)), 0, 4))
	var out: Dictionary = g.influence.push(str(o.get("faction", "")), hurt, g.influence.mission_si(o), int(o.get("tier", 0)),
		str(o.get("cname", "Conflict job")), role in FORCE_ROLES)
	if o.get("order", false):
		g.wranks.add(str(o.faction), g.wranks.ORDER)
	if ENDS.has(role) and o.has("cid"):
		out.ended = g.conflicts.resolve(int(o.cid), str(ENDS[role]))
	if LOYAL_ROLES.has(role) and o.has("lsi") and live(o):
		g.influence.touch(int(o.lsi), str(o.get("faction", "")), hurt, str(o.get("cname", "Conflict job")))
		out.loyalty = sway_loyalty(int(o.lsi), float(LOYAL_ROLES[role]) * LOYAL_PUSH * amt, str(o.lsov))
	if REL_ROLES.has(role) and o.has("ra") and g.get("diplomacy") != null:
		out.tension = sway_tension(str(o.ra), str(o.rb), (-1.0 if role == "envoy" else 1.0) * ENVOY_T * amt, ENVOY_WEARY * amt if role == "envoy" else 0.0)
	return out

## Move an occupied system's loyalty to its legal owner by d points (0..100).
## Returns the change. At 0 galaxy_sim.sovereignty hands it over next step.
func sway_loyalty(si: int, d: float, sv: String) -> float:
	var s: Dictionary = g.galaxy.state()
	var k := str(si)
	var loy := float(s.loyalty.get(k, 100.0))
	var nl := clampf(loy + d, 0.0, 100.0)
	s.loyalty[k] = nl
	g.notify("%s: loyalty to the %s %d%% -> %d%%" % [g.conflicts.sname(si), g.conflicts.who(sv), int(round(loy)), int(round(nl))], g.factions.color(sv))
	return nl - loy

## Move a pair's tension by d (and war weariness by w while at war).
## Returns the tension change.
func sway_tension(a: String, b: String, d: float, w: float) -> float:
	var r: Dictionary = g.diplomacy.rel(a, b)
	if r.is_empty():
		return 0.0
	var t0 := float(r.tension)
	r.tension = clampf(t0 + d, 0.0, 100.0)
	if w > 0.0 and str(r.state) == "war":
		r.weary = minf(100.0, float(r.weary) + w)
	g.notify("%s and %s: tension %d -> %d" % [g.influence.short(a), g.influence.short(b), int(round(t0)), int(round(float(r.tension)))], Color("#ffb04a"))
	return float(r.tension) - t0
