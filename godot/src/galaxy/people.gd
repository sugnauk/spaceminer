extends RefCounted
## Named characters (galaxy task 10.3): about thirty persistent people who
## live in the save and act through the sim. Reached as g.people; store
## S.people. Data: content.json PEOPLE and SUCCESSORS (tools/content_people.py).
##
## Like the named outlaws (careers/outlaws.gd), a person keeps a name, a home
## and a record, and a seat outlives its holder. Nothing here scripts a
## story: each person is tied to a system that already runs.
##  * Leaders and admirals speak for their faction in the news: news.gd calls
##    on_report() for every story, which names who is behind it (the head of
##    state for a treaty or a law handover, the admiral for a blockade, raid,
##    siege or conquest, the Lamplighter for Gallows Rock pirates) and keeps
##    it on their record.
##  * Admirals answer for lost systems: OUST_LOSSES lost within OUST_WINDOW
##    costs them the command and a successor from SUCCESSORS takes the fleet.
##  * Leaders of independent seats (`seat`) go into exile when an outside
##    faction takes control of their home, and come back when it is free.
##  * Dealers are the smuggler contacts (careers/smuggling.gd): they lie low,
##    posting no runs, while their home is besieged or occupied.
##  * Brokers run the intel desks (careers/brokers.gd): every BROKER_STEP
##    sales to one raises your rapport with them a level, and each level adds
##    BROKER_BONUS to what they pay.
##  * Rivals compete with you. Ysolde Marr (hunter) goes after the outlaw
##    who has been free longest and takes them in after a warning, warrant or
##    not; beat her to it and the rivalry swings your way. Felix Haddon
##    (trader) ships a real freight lot (market.ship) to a shortage near you,
##    which fills the need before a cargo contract does.
## You meet people by docking at their home station (meet()); leaders,
## admirals and organisation heads are public figures; anyone else becomes
## known once a story about them reaches you. Home > People lists them.
##
## Store: {p: {key: rec}, hunt: {t, id, at}, trade_t, score: {you, marr}}.
## A rec is {name, status (active, exiled), met, deeds: [{t, text}], losses:
## [t], wins, gen, past: [names], sales, base, by}.

const HEADS := {"concord": "marchetti", "rust": "vosk", "vharr": "voice"}
const PUBLIC := ["leader", "admiral", "boss"]
const ROLE_NAMES := {"leader": "Leaders", "admiral": "Fleet commanders", "boss": "Organisation heads",
	"dealer": "Fixers", "broker": "Information brokers", "rival": "Rivals", "guide": "Hunters"}
const ROLE_ORDER := ["leader", "admiral", "boss", "dealer", "broker", "rival", "guide"]
const COMBAT_KINDS := ["bounty", "escort", "patrol", "defend", "attack", "break", "run", "hunt", "relief", "strike", "convoy", "sweep"]
const DEEDS := 6
const OUST_LOSSES := 3
const OUST_WINDOW := 3600.0      # galaxy-clock s
const SEAT_EVERY := 5.0
const HUNT_EVERY := Vector2(1500.0, 2400.0)   # play-time s between Marr's hunts
const HUNT_AGE := 1800.0         # an outlaw free this long draws her
const HUNT_WARN := Vector2(300.0, 1080.0)   # play-time s she needs after the warning (varies per hunt)
const TRADE_EVERY := Vector2(900.0, 1500.0)   # play-time s between Haddon runs
const TRADE_HOPS := 2
const TRADE_MAX := 40
const BROKER_STEP := 4
const BROKER_BONUS := 0.03
const LEVELS := 5
const COL := Color("#ffce69")

var g
var store_key := "people"
var rng := RandomNumberGenerator.new()
var _seat_acc := 0.0

func _init(game):
	g = game
	rng.seed = 1003

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"outcast": true, "p": {}, "hunt": {"t": HUNT_EVERY.x, "id": -1, "at": 0.0}, "trade_t": TRADE_EVERY.x, "score": {"you": 0, "marr": 0}}

## The Clans turned neutral: Teague, their Warmaster in older saves, is an
## outcast now. Whoever held his post (a successor, if he had lost it) is the
## Warmaster, and Teague is himself again, unless his story is over.
func store_migrate(s: Dictionary, _from_version: int):
	var me = s.get(store_key)
	if not me is Dictionary or me.get("outcast", false):
		return
	me.outcast = true
	var p = me.get("p")
	if not p is Dictionary or not p.get("teague") is Dictionary:
		return
	var r: Dictionary = p.teague
	var ch = s.get("story", {}).get("chains", {}).get("warmaster", {})
	var done: bool = ch is Dictionary and bool(ch.get("closed", false))
	if int(r.get("gen", 0)) > 0:
		p.haldane = r
	p.erase("teague")
	if done:
		rec_from(p, "teague", str(g.db.data.SUCCESSORS.teague[0]), 1)

## A fresh record under another name, for a seat that has already changed hands.
func rec_from(p: Dictionary, k: String, nm: String, gen: int):
	p[k] = {"name": nm, "status": "active", "met": false, "deeds": [], "losses": [], "wins": 0, "gen": gen, "past": [str(def(k).name)], "sales": 0}

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.get("p") is Dictionary:
		s.p = {}
	if not s.get("hunt") is Dictionary:
		s.hunt = {"t": HUNT_EVERY.x, "id": -1, "at": 0.0}
	if not s.get("score") is Dictionary:
		s.score = {"you": 0, "marr": 0}
	if not s.has("trade_t"):
		s.trade_t = TRADE_EVERY.x
	return s

## Galaxy clock (the news clock), so deeds and news line up.
func now() -> float:
	return g.news.now() if g.get("news") != null else float(g.S.get("play_time", 0.0))

func play() -> float:
	return float(g.S.get("play_time", 0.0))

# ------------------------------------------------------------------- data

func data() -> Dictionary:
	return g.db.data.get("PEOPLE", {})

func keys() -> Array:
	return data().keys()

func def(k: String) -> Dictionary:
	return data().get(k, {})

func role(k: String) -> String:
	return str(def(k).get("role", ""))

func rec(k: String) -> Dictionary:
	var p: Dictionary = st().p
	if not p.has(k):
		if def(k).is_empty():
			return {}
		p[k] = {"name": str(def(k).name), "status": "active", "met": false, "deeds": [], "losses": [], "wins": 0,
			"gen": 0, "past": [], "sales": 0}
	return p[k]

func name_of(k: String) -> String:
	var r := rec(k)
	if int(r.get("gen", 0)) == 0 and def(k).has("name"):
		return str(def(k).name)      # nobody has replaced them: a renamed person is renamed in old saves too
	return str(r.get("name", k))

func title_of(k: String) -> String:
	return str(def(k).get("title", ""))

func home_si(k: String) -> int:
	return int(g.db.system_by_key(str(def(k).get("home", ""))))

func head_of(fac: String) -> String:
	return str(HEADS.get(fac, ""))

func admiral_of(fac: String) -> String:
	for k in keys():
		if role(k) == "admiral" and str(def(k).side) == fac:
			return k
	return ""

func by_role(r: String) -> Array:
	return keys().filter(func(k): return role(k) == r)

## The person behind a smuggler contact or an intel desk ("" for none).
func of_contact(c: String) -> String:
	for k in keys():
		if str(def(k).get("contact", "")) == c:
			return k
	return ""

func of_broker(b: String) -> String:
	for k in keys():
		if str(def(k).get("broker", "")) == b:
			return k
	return ""

func of_rival(kind: String) -> String:
	for k in keys():
		if str(def(k).get("rival", "")) == kind:
			return k
	return ""

func deed(k: String, text: String):
	var r := rec(k)
	if r.is_empty():
		return
	r.deeds.append({"t": now(), "text": text})
	if (r.deeds as Array).size() > DEEDS:
		r.deeds = (r.deeds as Array).slice((r.deeds as Array).size() - DEEDS)

# ----------------------------------------------------------------- status

## active, exiled, or (for a dealer, computed) lying low.
func status(k: String) -> String:
	var s := str(rec(k).get("status", "active"))
	if s == "active" and role(k) == "dealer" and lying_low(k):
		return "lying low"
	return s

func status_text(k: String) -> String:
	match status(k):
		"exiled":
			return "In exile since the %s took %s" % [_fac_short(str(rec(k).get("by", ""))), _sname(home_si(k))]
		"lying low":
			return "Lying low: %s is %s" % [_sname(home_si(k)), "under siege" if _besieged(home_si(k)) else "occupied"]
	return "At %s" % _sname(home_si(k))

## A dealer keeps their head down while their home is besieged or occupied.
func lying_low(k: String) -> bool:
	var si := home_si(k)
	if si < 0:
		return false
	return _besieged(si) or _occupied(si)

func contact_low(c: String) -> bool:
	var k := of_contact(c)
	return k != "" and lying_low(k)

func _besieged(si: int) -> bool:
	if g.get("conflicts") == null:
		return false
	for e in g.conflicts.at(si):
		if str(e.kind) == "siege" and int(e.si) == si:
			return true
	return false

func _occupied(si: int) -> bool:
	if g.db.is_home(si):
		return false
	var o: String = g.galaxy.owner(si)
	var sv: String = g.galaxy.sovereign(si)
	return HEADS.has(o) and o != sv

# ---------------------------------------------------------------- rapport

## -5..5: how this person feels about you. Faction people follow your
## standing, organisation heads your rank with them, dealers their trust,
## brokers your sales, rivals the rivalry.
func rapport(k: String) -> int:
	var d := def(k)
	var side := str(d.get("side", ""))
	match role(k):
		"leader", "admiral":
			if HEADS.has(side):
				return clampi(int(roundf(g.factions.standing(side) / 20.0)), -LEVELS, LEVELS)
			return 0
		"boss":
			if HEADS.has(side):
				return clampi(int(roundf(g.factions.standing(side) / 20.0)), -LEVELS, LEVELS)
			if g.get("orgs") != null and side != "":
				return clampi(int(g.orgs.rank(side)) - 2, -LEVELS, LEVELS)
			return 0
		"dealer":
			return g.smuggling.trust(str(d.get("contact", ""))) if g.get("smuggling") != null else 0
		"broker":
			return mini(LEVELS, int(rec(k).get("sales", 0)) / BROKER_STEP)
		"rival":
			var sc: Dictionary = st().score
			return clampi(int(sc.get("you", 0)) - int(sc.get(k, 0)), -LEVELS, LEVELS)
	return 0

func rapport_text(k: String) -> String:
	var v := rapport(k)
	if role(k) == "rival":
		var sc: Dictionary = st().score
		return "Rivalry: you %d, %s %d" % [int(sc.get("you", 0)), name_of(k).split(" ")[0], int(sc.get(k, 0))]
	if v >= 4:
		return "Holds you in high regard"
	if v >= 2:
		return "Thinks well of you"
	if v >= 1:
		return "Knows your name"
	if v <= -3:
		return "Wants you gone"
	if v < 0:
		return "Wary of you"
	return "Neutral"

## What a broker pays on top for your rapport with them.
func broker_mult(b: String) -> float:
	var k := of_broker(b)
	return 1.0 + BROKER_BONUS * float(rapport(k)) if k != "" else 1.0

## brokers.gd: you sold broker b a piece of intel.
func on_sale(b: String):
	var k := of_broker(b)
	if k == "":
		return
	var r := rec(k)
	var before := rapport(k)
	r.sales = int(r.get("sales", 0)) + 1
	r.met = true
	if rapport(k) > before and not g.smoke:
		g.notify("%s pays you %d%% more now" % [name_of(k), int(roundf(BROKER_BONUS * 100.0 * rapport(k)))], COL)

# ------------------------------------------------------------------ known

func met(k: String) -> bool:
	return bool(rec(k).get("met", false))

## Public figures, people you met, and anyone a story you have read names.
func known(k: String, heard := {}) -> bool:
	if PUBLIC.has(role(k)) or met(k):
		return true
	return heard.has(k)

## Who the news that reached you names: {key: true}.
func heard() -> Dictionary:
	var out := {}
	if g.get("news") == null:
		return out
	for e in g.news.feed():
		if str(e.get("who", "")) != "":
			out[str(e.who)] = true
	return out

## Docking at system si: you meet whoever works from there. Returns who.
func meet(si: int) -> Array:
	var out: Array = []
	for k in keys():
		if home_si(k) == si and not met(k) and str(rec(k).status) == "active":
			rec(k).met = true
			out.append(k)
			for l in def(k).get("hello", []) if int(rec(k).gen) == 0 else []:
				g.comms.say(name_of(k), _sname(si), str(l), g.factions.color(str(def(k).side)))
	var new_names: Array = out.filter(func(k): return not PUBLIC.has(role(k))).map(func(k): return "%s (%s)" % [name_of(k), title_of(k)])
	if not new_names.is_empty() and not g.smoke:
		g.notify("You meet " + ", ".join(new_names) + ". Home > People", COL)
	return out

## Contract cards: who a faction job is posted for ("" for none).
func giver(o: Dictionary) -> String:
	if (o.has("story") or o.has("run") or o.has("mate")) and str(o.get("who", "")) != "":
		return name_of(str(o.who))    # story chains: the person telling it
	var f := str(o.get("faction", ""))
	if not HEADS.has(f):
		return ""
	var kind := str(o.get("kind", o.get("type", "")))
	var k := admiral_of(f) if COMBAT_KINDS.has(kind) else head_of(f)
	return name_of(k) if k != "" else ""

# ------------------------------------------------------------------- news

## news.gd report(): name who is behind a story and keep it on their
## record. opts: fac (who did it), from (who lost, for territory), who (a
## person's own story).
func on_report(e: Dictionary, opts: Dictionary):
	var k := str(opts.get("who", ""))
	var fac := str(opts.get("fac", ""))
	if k == "":
		match str(e.kind):
			"diplomacy", "colony":
				k = head_of(fac if fac != "" else _colony_fac(e))
			"blockade", "siege", "liberation":
				k = admiral_of(fac)
			"raid":
				k = "lamplighter" if fac == "pirates" else admiral_of(fac)
			"territory":
				if opts.has("from"):
					k = admiral_of(fac)
					if k != "":
						rec(k).wins = int(rec(k).get("wins", 0)) + 1
				else:
					k = head_of(fac)
	if k == "" or def(k).is_empty():
		return
	e.who = k
	e.who_name = name_of(k)
	deed(k, str(e.text))
	if str(e.kind) == "territory" and opts.has("from"):
		_lost(str(opts.from), e)

func _colony_fac(e: Dictionary) -> String:
	if g.get("colonies") == null or (e.sis as Array).is_empty():
		return ""
	return str(g.colonies.fcol(int(e.sis[0])).get("fac", ""))

## An admiral lost a system: too many in a row and the fleet changes hands.
func _lost(fac: String, e: Dictionary):
	var k := admiral_of(fac)
	if k == "":
		return
	var r := rec(k)
	var t := now()
	var ls: Array = (r.losses as Array).filter(func(x): return t - float(x) < OUST_WINDOW)
	ls.append(t)
	r.losses = ls
	deed(k, "Lost: " + str(e.text))
	if ls.size() >= OUST_LOSSES:
		oust(k, e.sis)

## Relieve an admiral of command; a successor takes the seat. `why`: what
## the news says happened, when it wasn't the lost systems (a story's finale,
## for anyone with SUCCESSORS).
func oust(k: String, sis: Array = [], why := "") -> String:
	var r := rec(k)
	var side := str(def(k).side)
	var succ: Dictionary = g.db.data.get("SUCCESSORS", {})
	var pool: Array = succ.get(k, succ.get(side, []))
	if pool.is_empty():
		return ""
	var old := name_of(k)
	var nm := str(pool[int(r.gen) % pool.size()])
	if int(r.gen) >= pool.size():
		nm += " the Younger"
	r.past.append(old)
	r.gen = int(r.gen) + 1
	r.name = nm
	r.losses = []
	r.wins = 0
	r.deeds = []
	r.met = false
	var text := "%s relieved of command after %d lost systems; %s takes the %s fleet" % [old, OUST_LOSSES, nm, _fac_short(side)]
	if why != "":
		text = "%s %s takes over as %s" % [why, nm, title_of(k)]
	if g.get("news") != null:
		g.news.report("people", text, sis, {"hist": true, "who": k, "fac": side})
	else:
		deed(k, text)
	return nm

# ------------------------------------------------------------------- step

func step(dt: float):
	_seat_acc += dt
	if _seat_acc >= SEAT_EVERY:
		_seat_acc = 0.0
		seats()
	_hunt(dt)
	_trade(dt)

## Independent seats: exile when an outside faction takes control of the
## leader's home, return when it is free again.
func seats():
	for k in keys():
		if not bool(def(k).get("seat", false)):
			continue
		var si := home_si(k)
		if si < 0:
			continue
		var r := rec(k)
		var ctl: String = g.galaxy.owner(si)
		if not r.has("base"):
			r.base = ctl if not HEADS.has(ctl) else ""
		var outside := HEADS.has(ctl) and ctl != str(r.base)
		if outside and str(r.status) == "active":
			r.status = "exiled"
			r.by = ctl
			_say(k, "%s fled %s as the %s took control" % [name_of(k), _sname(si), _fac_short(ctl)], [si], true)
		elif not outside and str(r.status) == "exiled":
			r.status = "active"
			_say(k, "%s is back in %s, free of the %s" % [name_of(k), _sname(si), _fac_short(str(r.get("by", "")))], [si], true)

func _say(k: String, text: String, sis: Array, hist := false):
	if g.get("news") != null:
		g.news.report("people", text, sis, {"hist": hist, "who": k})
	else:
		deed(k, text)

# --------------------------------------------------------- rival: hunter

func _hunt(dt: float):
	var k := of_rival("hunter")
	if k == "" or g.get("outlaws") == null:
		return
	if g.get("story") != null and (g.story.flag("marr_beaten") or g.story.flag("marr_partner") or g.story.flag("marr_dead")):
		return        # beaten, or on your side (story.gd "headhunter"): she leaves your warrants alone
	var h: Dictionary = st().hunt
	if int(h.id) >= 0:
		var o: Dictionary = g.outlaws.get_outlaw(int(h.id))
		if o.is_empty():
			h.id = -1        # gone some other way (outlaws.taken calls on_outlaw_taken)
		elif play() >= float(h.at) and not o.get("out", false):
			_claim(k, o)
		return
	h.t = float(h.t) - dt
	if float(h.t) > 0.0:
		return
	h.t = rng.randf_range(HUNT_EVERY.x, HUNT_EVERY.y)
	mark(k)

## Marr picks the outlaw who has been free longest. Returns its id or -1.
func mark(k := "") -> int:
	if k == "":
		k = of_rival("hunter")
	var best := {}
	for o in g.outlaws.roster():
		if play() - float(o.get("since", 0.0)) < HUNT_AGE or o.get("out", false):
			continue
		if best.is_empty() or float(o.since) < float(best.since):
			best = o
	if best.is_empty():
		return -1
	var h: Dictionary = st().hunt
	h.id = int(best.id)
	h.at = play() + rng.randf_range(HUNT_WARN.x, HUNT_WARN.y)
	deed(k, "Took up the hunt for %s" % g.outlaws.title(best))
	if best.get("hunted", false) and not g.smoke:
		g.notify("%s is after %s too: she could have them in as little as %d min, so get there first" % [name_of(k), g.outlaws.title(best), int(HUNT_WARN.x / 60.0)], Color("#ff8a4a"))
	return int(best.id)

func _claim(k: String, o: Dictionary):
	var yours := bool(o.get("hunted", false))
	var nm: String = g.outlaws.title(o)
	g.outlaws.claimed(o, name_of(k))
	st().hunt.id = -1
	if yours:
		st().score[k] = int(st().score.get(k, 0)) + 1
	rec(k).wins = int(rec(k).get("wins", 0)) + 1
	_say(k, "%s brought in %s for the bounty%s" % [name_of(k), nm, ", ahead of you" if yours else ""], [g.db.system_of(int(o.wi))])

## outlaws.gd taken(): you brought one in. If Marr was after them, you won.
func on_outlaw_taken(o: Dictionary):
	var h: Dictionary = st().hunt
	if int(h.id) != int(o.get("id", -2)):
		return
	h.id = -1
	var k := of_rival("hunter")
	st().score.you = int(st().score.get("you", 0)) + 1
	deed(k, "Lost %s to you" % g.outlaws.title(o))
	if not g.smoke:
		g.notify("You beat %s to %s" % [name_of(k), g.outlaws.title(o)], COL)

# --------------------------------------------------------- rival: trader

func _trade(dt: float):
	var s := st()
	s.trade_t = float(s.trade_t) - dt
	if float(s.trade_t) > 0.0:
		return
	s.trade_t = rng.randf_range(TRADE_EVERY.x, TRADE_EVERY.y)
	trade_run()

## Haddon Freight fills the best shortage near you with a real lot. Returns
## the lot or {}.
func trade_run() -> Dictionary:
	var k := of_rival("trader")
	var mk = g.get("market")
	if k == "" or mk == null:
		return {}
	var here: int = g.db.system_of(int(g.S.current))
	var near: Array = []
	for si in range(g.db.systems.size()):
		var hops: int = g.galaxy.route(here, si, false).size() - 1
		if si == here or (hops >= 1 and hops <= TRADE_HOPS):
			near.append(si)
	var best := {}
	var from := -1
	for a in near:
		var ns: Array = mk.needs_from(int(a), near)
		if not ns.is_empty() and (best.is_empty() or float(ns[0].factor) > float(best.factor)):
			best = ns[0]
			from = int(a)
	if best.is_empty():
		return {}
	var got: int = mk.take(from, str(best.k), mini(TRADE_MAX, int(best.n)))
	if got < 1:
		return {}
	var lot: Dictionary = mk.ship(from, int(best.to), str(best.k), float(got))
	lot.rival = k
	var gname: String = str(g.merchant.GOODS[str(best.k)].name).to_lower() if g.merchant.GOODS.has(str(best.k)) else str(best.k)
	_say(k, "Haddon Freight is running %d %s from %s to %s, where it is short" % [got, gname, _sname(from), _sname(int(best.to))], [int(best.to), from])
	return lot

# ------------------------------------------------------------------ helpers

func _sname(si: int) -> String:
	return str(g.db.systems[si].name) if si >= 0 and si < g.db.systems.size() else "?"

func _fac_short(f: String) -> String:
	return str(g.factions.def(f).short) if HEADS.has(f) else "outsiders"

## Known people by role, in page order: [[role, [keys]]].
func directory() -> Array:
	var hd := heard()
	var out: Array = []
	for r in ROLE_ORDER:
		var ks: Array = by_role(r).filter(func(k): return known(k, hd))
		if not ks.is_empty():
			out.append([r, ks])
	return out

func last_deed(k: String) -> Dictionary:
	var d: Array = rec(k).get("deeds", [])
	return d.back() if not d.is_empty() else {}
