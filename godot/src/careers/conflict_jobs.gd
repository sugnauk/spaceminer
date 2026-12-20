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
## Offer fields on top of a board job: ckey (cause key), role, cname (board
## label), why (the cause, one line), foe, cid (conflict id) or csi + cstage
## (colony). State: S.cjobs = {posted: {ckey: play time}}.

const MAX_OFFERS := 4          # conflict offers on the board at once (beyond the ordinary ones)
const SYNC_T := 10.0           # s between looks at the conflict list
const PAY := 1.25              # conflict work pays over the same job's base pay
const KEEP_T := 7200.0         # posted keys are forgotten after this
const ROLES := {
	"break": {"kind": "jumpers", "name": "Break the blockade"},
	"run": {"kind": "blockade", "name": "Blockade run"},
	"hunt": {"kind": "jumpers", "name": "Hunt the raiders"},
	"escort": {"kind": "convoy", "name": "Freight escort"},
	"defend": {"kind": "jumpers", "name": "Defend the system"},
	"relief": {"kind": "blockade", "name": "Siege relief"},
	"attack": {"kind": "jumpers", "name": "Join the attack"},
	"guard": {"kind": "convoy", "name": "Colony escort"},
}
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
	for cand in candidates():
		if n >= MAX_OFFERS:
			break
		if posted.has(str(cand.key)):
			continue
		var o := make(cand)
		if o.is_empty():
			continue
		c.offers.append(o)
		posted[str(cand.key)] = _now()
		n += 1

## Whether an offer's cause is still on.
func live(o: Dictionary) -> bool:
	if o.has("cid"):
		var e: Dictionary = g.conflicts.get_event(int(o.cid))
		return not e.is_empty() and str(e.phase) != "over"
	if o.has("csi") and g.get("colonies") != null:
		var col: Dictionary = g.colonies.fcol(int(o.csi))
		return not col.is_empty() and str(col.fac) == str(o.faction) and int(col.stage) == int(o.cstage)
	return false

# -------------------------------------------------------------- candidates

func _owner(si: int) -> String:
	return str(g.galaxy.state().owner.get(str(si), ""))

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
	return out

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
	o.cname = str(role.name)
	o.why = str(cand.why)
	for k in ["cid", "csi", "cstage"]:
		if cand.has(k):
			o[k] = int(cand[k])
	var jb = g.jobs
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
	return str(o.get("text", ""))

# ------------------------------------------------------------------- jobs

## The warship faction a conflict job's enemies fly (the pirates fly Clan
## gang hulls, like every Gallows Rock raider).
func ship_fac(o: Dictionary, dflt: String) -> String:
	var f := str(o.get("foe", dflt))
	if f == "" or f == g.conflicts.PIRATES:
		return "rust"
	return f

## The faction a conflict job hurts, for reputation and influence ("" for
## the pirates, who have no standing or garrisons).
func rival(o: Dictionary) -> String:
	var f := str(o.get("foe", ""))
	return "" if f == g.conflicts.PIRATES else f

## A finished conflict job (influence.on_board): push power like any board
## job, the siege roles against the attacking fleet, then end the conflict
## for the roles that break it.
func settle(o: Dictionary, hurt: String) -> Dictionary:
	var role := str(o.get("role", ""))
	var out: Dictionary = g.influence.push(str(o.get("faction", "")), hurt, g.influence.mission_si(o), int(o.get("tier", 0)),
		str(o.get("cname", "Conflict job")), role in FORCE_ROLES)
	if ENDS.has(role) and o.has("cid"):
		out.ended = g.conflicts.resolve(int(o.cid), str(ENDS[role]))
	return out
