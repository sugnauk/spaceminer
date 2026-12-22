extends RefCounted
## Diplomacy (factions stage 4): treaties and Vharr tribute truces.
##
## Treaties need a minimum standing to sign and lapse if standing falls well
## below it:
##  * border pact: freezes the border between you;
##  * open trade: no tariff on trade routes, 10% off their technology;
##  * non-aggression: they launch no raids on you or your freighters;
##  * alliance: shared defence (allied ships join your fights) and escorts that
##    halve raids on your routes.
## The Vharr sign nothing. Ore tribute buys a timed truce instead, during which
## they launch no raids. Each truce in a row costs more; the price relaxes
## again after an hour without one.
##
## v0.77: buying and leasing faction sectors is gone; the late game is your
## own stations (colonies.gd).
##
## State: S.diplo {treaties, truce, truces, calm}, created on first use.
##
## Faction relations (galaxy task 9.3): the three factions keep a relation
## with each other in S.galaxy.rel {"a|b": {state, since, tension, weary,
## embargo, why, ...}} and every change is logged with its reason in
## S.galaxy.dlog. Nothing here rolls dice: relations move only on measured
## causes, each stepped by galaxy_sim.strategy():
##  * tension (0..100) drifts towards a resting level: the pair's temper
##    (REST), plus each shared border lane, each of one side's systems the
##    other occupies, and any battle between them; minus a common enemy's
##    pressure (a strong faction both are at war with);
##  * war weariness (0..100) grows with the garrison each side loses
##    fighting the other, relative to their combined strength, and fades
##    over WEARY_T.
## States: war, ceasefire, tension (rivals: skirmish only with a big edge),
## peace, alliance. A state holds at least MIN_STATE (a war WAR_MIN, a
## ceasefire CEASEFIRE_MIN) before it can change again, and every threshold has a gap
## between in and out, so nothing flickers. War-weary sides agree a
## ceasefire; a ceasefire breaks back into war once they have rebuilt and
## tension is still high, or settles into peace; rivals go to war over
## occupations and clashes; rivals at peace facing a strong common enemy
## ally. Rivals under high tension embargo each other (no freight between
## their systems, market.gd), and so do sides at war. The Vharr sign
## nothing (the lore): with them it is war or a ceasefire, never peace or
## an embargo, and Vharr Gate keeps trading.
## The Concord and the Rustbanner Clans are different (NEUTRAL): the Clans are
## a third party who keep their own law and fight nobody but the Vharr and
## whoever comes for them. The pair holds an uneasy peace ("neutral") for
## good: tension still moves it into trade disputes (an embargo) and out
## again, but never to war, rivalry or an alliance, and neither takes the
## other's systems (galaxy_sim.gd hands back what the Clans or the Concord
## win from the Vharr there). A save from when they fought settles into it
## the first time its relations are read (_settle()).
## Effects: galaxy_sim.at_war()/rivals() read the state, so ceasefires and
## peace stop attacks and recall fleets; allies' works supply each other's
## garrisons at TRADE_SHARE (galaxy_sim.works_share).

const TREATIES := [
	{"key": "border", "name": "Border pact", "min": -15.0, "cost": 1500.0,
		"desc": "Freezes the border between you: neither side expands into the other's empty sectors."},
	{"key": "trade", "name": "Open trade", "min": 10.0, "cost": 2500.0,
		"desc": "No tariff on your trade routes to them, and 10% off their technology."},
	{"key": "nonaggression", "name": "Non-aggression pact", "min": 0.0, "cost": 3500.0,
		"desc": "They launch no raids on your stations or your freighters."},
	{"key": "alliance", "name": "Alliance", "min": 50.0, "cost": 12000.0,
		"desc": "Shared defence: their warships join your fights, and their escorts halve raids on your routes. Includes non-aggression."},
]
const LAPSE := 10.0             # a treaty lapses this far below its minimum
const TRUCE_TIME := 1800.0      # seconds of peace one tribute buys
const TRUCE_GROW := 1.35

var g
var tick := 0.0

func _init(game):
	g = game

func st() -> Dictionary:
	if not g.S.has("diplo"):
		g.S.diplo = {"treaties": {}, "truce": 0.0, "truces": 0, "calm": 0.0}
	return g.S.diplo

func treaty_def(key: String) -> Dictionary:
	for t in TREATIES:
		if t.key == key:
			return t
	return {}

# ------------------------------------------------------------- treaties

func has_treaty(fac: String, key: String) -> bool:
	var t: Dictionary = st().treaties.get(fac, {})
	if t.has(key):
		return true
	return key == "nonaggression" and t.has("alliance")

func treaty_cost(key: String) -> float:
	return float(g.price(float(treaty_def(key).cost) * pow(float(maxi(1, int(g.S.unlocked))), 1.3), 1.0, 0))

func treaty_lock(fac: String, key: String) -> String:
	if fac == "vharr":
		return "The Vharr sign no treaties"
	if st().treaties.get(fac, {}).has(key):
		return "In force"
	var d := treaty_def(key)
	if g.factions.standing(fac) < float(d.min):
		return "Needs standing %+d" % int(d.min)
	if float(g.S.credits) < treaty_cost(key):
		return "Not enough credits"
	return ""

func sign_treaty(fac: String, key: String) -> bool:
	if treaty_lock(fac, key) != "":
		return false
	var cost := treaty_cost(key)
	g.S.credits = float(g.S.credits) - cost
	var e: Dictionary = g.factions.econ(fac)
	e.credits = float(e.credits) + cost
	if not st().treaties.has(fac):
		st().treaties[fac] = {}
	st().treaties[fac][key] = float(g.S.play_time)
	g.factions.change(fac, 3.0, "treaty")
	if g.get("goals") != null:
		g.goals.on_treaty(fac)
	g.notify("%s signed with the %s" % [treaty_def(key).name, g.factions.def(fac).name], g.factions.color(fac))
	g.audio.play("upgrade", Vector2.ZERO)
	return true

func cancel(fac: String, key: String):
	var t: Dictionary = st().treaties.get(fac, {})
	if t.has(key):
		t.erase(key)
		g.factions.change(fac, -5.0, "treaty cancelled")
		g.notify("You cancelled the %s with the %s" % [treaty_def(key).name, g.factions.def(fac).name], g.factions.color(fac))

func treaties_of(fac: String) -> Array:
	return st().treaties.get(fac, {}).keys()

## Interfaces for combat (stage 3) and colonies (stage 5).
func raids_allowed(fac: String, _wi := -1) -> bool:
	if fac == "vharr":
		return float(st().truce) <= 0.0
	return not has_treaty(fac, "nonaggression")

func allies_defend(_wi := -1) -> Array:
	var out: Array = []
	for fac in st().treaties:
		if st().treaties[fac].has("alliance"):
			out.append(fac)
	return out

func border_frozen(fac: String) -> bool:
	return has_treaty(fac, "border")

func border_pact(fac: String) -> bool:
	return border_frozen(fac)

# ----------------------------------------------------------- Vharr truce

func truce_left() -> float:
	return float(st().truce)

## Value of ore the Vharr want for the next truce.
func truce_value() -> float:
	return 600.0 * pow(float(maxi(1, int(g.S.unlocked))), 1.4) * pow(TRUCE_GROW, int(st().truces))

## The raw ore taken from stock for the next truce: the commonest ores first.
func truce_ore() -> Dictionary:
	var want := truce_value()
	var order: Array = []
	for i in range(32):
		if int(g.S.stock[i]) > 0 and g.db.rarity(i) <= 2:
			order.append(i)
	order.sort_custom(func(a, b): return int(g.S.stock[a]) * float(g.db.res(a).value) > int(g.S.stock[b]) * float(g.db.res(b).value))
	var take := {}
	var got := 0.0
	for i in order:
		if got >= want:
			break
		var v := float(g.db.res(i).value)
		var n := mini(int(g.S.stock[i]), int(ceil((want - got) / v)))
		take[i] = n
		got += n * v
	return take if got >= want else {}

func truce_lock() -> String:
	if truce_ore().is_empty():
		return "Not enough raw ore in stock (%s CR worth)" % g.fmt(truce_value())
	return ""

func pay_truce() -> bool:
	var take := truce_ore()
	if take.is_empty():
		return false
	var value := 0.0
	for i in take:
		g.S.stock[i] = int(g.S.stock[i]) - int(take[i])
		value += int(take[i]) * float(g.db.res(i).value)
	var e: Dictionary = g.factions.econ("vharr")
	e.credits = float(e.credits) + value
	st().truce = float(st().truce) + TRUCE_TIME
	st().truces = int(st().truces) + 1
	st().calm = 0.0
	g.factions.change("vharr", 2.0, "tribute")
	g.notify("Ore tribute accepted: the Vharr hold off their raids for %d minutes" % int(truce_left() / 60.0), g.factions.color("vharr"))
	return true

# ---------------------------------------------------------------- clock

## Runs online every frame and once for the whole offline span.
func step(dt: float):
	var s := st()
	if float(s.truce) > 0.0:
		s.truce = maxf(0.0, float(s.truce) - dt)
		if float(s.truce) <= 0.0:
			g.notify("The Vharr truce has expired", g.factions.color("vharr"))
	else:
		s.calm = float(s.calm) + dt
		if float(s.calm) >= 3600.0 and int(s.truces) > 0:
			s.calm = 0.0
			s.truces = int(s.truces) - 1
	tick -= dt
	if tick > 0.0:
		return
	tick = 1.0
	# treaties lapse when standing collapses
	for fac in s.treaties:
		for key in s.treaties[fac].keys():
			if g.factions.standing(fac) < float(treaty_def(key).min) - LAPSE:
				s.treaties[fac].erase(key)
				g.notify("The %s let the %s lapse: standing too low" % [g.factions.def(fac).name, treaty_def(key).name], Color("#ff6b4a"))

# ------------------------------------------------ faction relations (9.3)

const REL_STATES := {
	"war": {"name": "At war", "col": "#ff5a4a"},
	"ceasefire": {"name": "Ceasefire", "col": "#ffb04a"},
	"tension": {"name": "Rivals", "col": "#e0d04a"},
	"peace": {"name": "At peace", "col": "#7fd4ff"},
	"neutral": {"name": "Uneasy peace", "col": "#a9c4c0"},
	"alliance": {"name": "Allied", "col": "#5ae08a"},
}
const NEUTRAL_WHY := "The Clans live by their own law and want no part of the Concord's. They argue over tolls and cargo, and leave it at that."
## Starting relations and each pair's temper: the resting tension with no
## borders, occupations or common enemy.
const REL_START := {
	"rust|vharr": {"state": "war", "tension": 85.0, "why": "The Swarm raids Clan space; the Clans have fought it for a generation."},
	"concord|vharr": {"state": "war", "tension": 85.0, "why": "The Swarm attacks Concord worlds and will sign nothing."},
	"concord|rust": {"state": "neutral", "tension": 30.0, "why": NEUTRAL_WHY},
}
const REST := {"rust|vharr": 80.0, "concord|vharr": 80.0, "concord|rust": 30.0}
const NEUTRAL := ["concord|rust"]    # pairs that never fight, whatever happens
const BORDER_T := 2.5            # tension per shared border lane
const OCC_T := 30.0              # tension per system one side occupies of the other's
const BATTLE_T := 20.0           # tension while they fight
const ENEMY_T := 25.0            # tension a common enemy at full pressure takes away
const TENSION_T := 1800.0        # s for tension to close most of the gap to its rest
const WEARY_GAIN := 80.0         # weariness per share of combined strength lost
const WEARY_T := 3600.0          # s for weariness to fade to a third
const MIN_STATE := 900.0         # s a relation holds before changing again
const WAR_MIN := 3600.0          # s a war lasts at the least
const CEASEFIRE_MIN := 2700.0    # s a ceasefire holds at the least
const TO_CEASEFIRE := 60.0       # weariness that ends a war
const BACK_TO_WAR := 70.0        # tension that breaks a ceasefire (weariness under REARMED)
const REARMED := 25.0
const TO_WAR := 90.0             # rivals' tension that starts a war
const TO_EMBARGO := 65.0         # rivals' tension that starts an embargo
const END_EMBARGO := 45.0
const TO_PEACE := 18.0           # tension under which rivals or a ceasefire make peace
const TO_RIVALS := 45.0          # tension at which peace sours into rivalry
const TO_ALLY := 12.0            # tension under which peace becomes an alliance
const ALLY_PRESSURE := 0.9       # common enemy pressure an alliance needs
const ALLY_END := 30.0           # tension that ends an alliance
const LOG_MAX := 40

func rel_pair(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a

## Every relation record, created on first use (older saves start here).
func relations() -> Dictionary:
	var s: Dictionary = g.galaxy.state()
	if not s.has("rel") or not s.rel is Dictionary:
		s.rel = {}
	if not s.has("dlog") or not s.dlog is Array:
		s.dlog = []
	for k in REL_START:
		if not s.rel.has(k):
			var d: Dictionary = REL_START[k]
			s.rel[k] = {"state": d.state, "since": float(s.get("rel_t", 0.0)), "tension": float(d.tension), "weary": 0.0,
				"embargo": false, "why": str(d.why), "lost": 0.0, "where": -1, "cause": ""}
	for k in NEUTRAL:
		if str(s.rel[k].state) != "neutral":
			_settle(k, s.rel[k])
	return s.rel

func neutral(a: String, b: String) -> bool:
	return rel_pair(a, b) in NEUTRAL

## A save from before the Clans were neutral: the pair stops fighting, their
## fleets go home, their battles break off and each gets back what the other
## occupied. Blockades, raids and sieges between them end by themselves once
## the war behind them is over (conflicts.gd).
func _settle(pk: String, r: Dictionary):
	var s: Dictionary = g.galaxy.state()
	var ab: PackedStringArray = pk.split("|")
	var a := ab[0]
	var b := ab[1]
	var fought := str(r.state) in ["war", "ceasefire"]
	r.state = "neutral"
	r.since = float(s.get("rel_t", 0.0))
	r.tension = minf(float(r.tension), float(REST[pk]))
	r.weary = 0.0
	r.lost = 0.0
	r.where = -1
	r.embargo = false
	r.why = NEUTRAL_WHY
	for fl in (s.get("fleets", []) as Array).duplicate():
		if neutral(str(fl.fac), str(s.owner.get(str(int(fl.to)), ""))):
			s.fleets.erase(fl)
			_go_home(str(fl.fac), int(fl.from), float(fl.strength))
	_stand_down(a, b, true)
	for k in s.owner.keys():
		var sv := str(s.get("sov", {}).get(k, ""))
		if sv != "" and neutral(str(s.owner[k]), sv):
			var was := str(s.owner[k])
			s.owner[k] = sv
			s.loyalty[k] = 100.0
			if s.contested.has(k):
				s.contested[k].def = sv    # a third side's siege goes on, against the new holder
			if g.get("gsim") != null:
				g.gsim.flip_sectors(int(k), was, sv)
	if g.get("cjobs") != null:
		g.cjobs.on_settled(a, b)
	if fought:
		_log(a, b, "neutral", "The fighting is over. The Clans want no part of the Concord's wars; every system goes back to its own people.", true)

## Survivors rejoin the garrison they came from, if it still stands.
func _go_home(f: String, si: int, n: float):
	var s: Dictionary = g.galaxy.state()
	if str(s.owner.get(str(si), "")) == f:
		s.strength[str(si)] = float(s.strength.get(str(si), 0.0)) + n

func rel(a: String, b: String) -> Dictionary:
	return relations().get(rel_pair(a, b), {})

func rel_state(a: String, b: String) -> String:
	if a == b:
		return "self"
	return str(rel(a, b).get("state", ""))

func rel_name(st_key: String) -> String:
	return str(REL_STATES.get(st_key, {}).get("name", st_key))

func rel_color(st_key: String) -> Color:
	return Color(str(REL_STATES.get(st_key, {}).get("col", "#cccccc")))

func factions_at_war(a: String, b: String) -> bool:
	return rel_state(a, b) == "war"

func embargo(a: String, b: String) -> bool:
	var r := rel(a, b)
	return not r.is_empty() and (bool(r.embargo) or str(r.state) == "war") and not (a == "vharr" or b == "vharr")

func allied(a: String, b: String) -> bool:
	return rel_state(a, b) == "alliance"

## True when freight may not run between two systems: their legal owners
## embargo each other (or are at war).
func trade_blocked(a: int, b: int) -> bool:
	if g.db.is_home(a) or g.db.is_home(b):
		return false    # the home cluster trades with everyone
	var fa: String = g.galaxy.sovereign(a)
	var fb: String = g.galaxy.sovereign(b)
	if fa == "" or fb == "" or fa == fb:
		return false
	return embargo(fa, fb)

## The reason log, newest last: {t, a, b, from, to, why}.
func rel_log() -> Array:
	relations()
	return g.galaxy.state().dlog

## A side lost garrison fighting the other (galaxy_sim.battles).
func on_losses(a: String, b: String, lost: float, si: int):
	var r := rel(a, b)
	if r.is_empty():
		return
	var tot: float = g.gsim.total_strength(a) + g.gsim.total_strength(b) + lost
	r.weary = minf(100.0, float(r.weary) + WEARY_GAIN * lost / maxf(50.0, tot))
	r.lost = float(r.get("lost", 0.0)) + lost
	r.where = si

func _fac_short(f: String) -> String:
	return str(g.factions.def(f).get("short", f))

## What pushes a pair's tension right now: {rest, borders, occ: [si], battle,
## enemy, pressure}.
func rel_causes(a: String, b: String) -> Dictionary:
	var s: Dictionary = g.galaxy.state()
	var pk := rel_pair(a, b)
	var out := {"rest": float(REST.get(pk, 30.0)), "borders": 0, "occ": [], "battle": -1, "enemy": "", "pressure": 0.0}
	for k in s.owner:
		var o := str(s.owner[k])
		if o != a:
			continue
		for j in g.db.systems[int(k)].lanes:
			if str(s.owner.get(str(j), "")) == b:
				out.borders += 1
	for k in s.owner:
		var o := str(s.owner[k])
		var sv := str(s.sov.get(k, o))
		if (o == a and sv == b) or (o == b and sv == a):
			out.occ.append(int(k))
	for k in s.contested:
		var c: Dictionary = s.contested[k]
		if (str(c.att) == a and str(c.def) == b) or (str(c.att) == b and str(c.def) == a):
			out.battle = int(k)
	for x in g.gsim.PERSONA:
		if x == a or x == b:
			continue
		if rel_state(a, x) == "war" and rel_state(b, x) == "war":
			var mine: float = 0.5 * (g.gsim.total_strength(a) + g.gsim.total_strength(b))
			var p := clampf(g.gsim.total_strength(x) / maxf(1.0, mine), 0.0, 1.5)
			if p > float(out.pressure):
				out.pressure = p
				out.enemy = x
	var rest: float = float(out.rest) + BORDER_T * int(out.borders) + OCC_T * out.occ.size() - ENEMY_T * minf(1.0, float(out.pressure))
	if int(out.battle) >= 0:
		rest += BATTLE_T
	out.target = clampf(rest, 0.0, 100.0)
	return out

## The main cause of a pair's tension, in words.
func _tension_why(a: String, b: String, c: Dictionary) -> String:
	if not c.occ.is_empty():
		var names: Array = []
		for si in c.occ:
			names.append(str(g.db.systems[int(si)].name))
		return "occupation of " + ", ".join(names)
	if int(c.battle) >= 0:
		return "fighting at " + str(g.db.systems[int(c.battle)].name)
	if int(c.borders) > 0:
		return "%d contested border lane%s" % [int(c.borders), "" if int(c.borders) == 1 else "s"]
	return "old grievances"

## One step of every relation. Deterministic: the same galaxy gives the
## same changes.
func relations_step(dt: float, offline := false) -> Array:
	var s: Dictionary = g.galaxy.state()
	var rels := relations()
	s.rel_t = float(s.get("rel_t", 0.0)) + dt
	var now := float(s.rel_t)
	var changes: Array = []
	for pk in rels.keys():
		var r: Dictionary = rels[pk]
		var ab: PackedStringArray = str(pk).split("|")
		var a := ab[0]
		var b := ab[1]
		var c := rel_causes(a, b)
		r.tension = clampf(float(r.tension) + (float(c.target) - float(r.tension)) * minf(1.0, dt / TENSION_T), 0.0, 100.0)
		r.weary = maxf(0.0, float(r.weary) - float(r.weary) * minf(1.0, dt / WEARY_T))
		r.cause = _tension_why(a, b, c)
		var vh := a == "vharr" or b == "vharr"
		var held := now - float(r.since)
		var t := float(r.tension)
		var to := ""
		var why := ""
		match str(r.state):
			"war":
				if float(r.weary) >= TO_CEASEFIRE and held >= WAR_MIN:
					to = "ceasefire"
					var wn := str(g.db.systems[int(r.where)].name) if int(r.where) >= 0 else "the front"
					why = "Both sides are exhausted: %d garrison lost, the last of it at %s." % [int(r.get("lost", 0.0)), wn]
			"ceasefire":
				if held >= CEASEFIRE_MIN:
					if t >= BACK_TO_WAR and float(r.weary) < REARMED:
						to = "war"
						why = "The ceasefire broke: both sides have rearmed and tension over %s is high." % r.cause
					elif not vh and t < TO_PEACE:
						to = "peace"
						why = "The ceasefire held and tension has eased; they make peace."
			"tension":
				if t >= TO_WAR and held >= MIN_STATE:
					to = "war"
					why = "Rivalry boiled over into war over %s." % r.cause
				elif t < TO_PEACE and held >= MIN_STATE:
					to = "peace"
					why = "Tension eased%s; the rivals make peace." % (" in the face of the " + _fac_short(str(c.enemy)) if str(c.enemy) != "" else "")
			"peace":
				if t >= TO_RIVALS and held >= MIN_STATE:
					to = "tension"
					why = "Peace soured over %s." % r.cause
				elif t < TO_ALLY and float(c.pressure) >= ALLY_PRESSURE and held >= MIN_STATE:
					to = "alliance"
					why = "Allied against the %s, whose fleets now rival theirs combined." % _fac_short(str(c.enemy))
			"alliance":
				if held >= MIN_STATE and t >= ALLY_END:
					to = "peace"
					why = ("The alliance ended over %s." % r.cause) if float(c.pressure) >= ALLY_PRESSURE else "With no common war to fight, old grievances return and the alliance lapses."
		if vh and to in ["peace", "alliance", "tension"]:
			to = ""
		if to != "":
			changes.append(_rel_change(a, b, r, to, why, offline))
		# embargo between rivals: on and off with a gap
		if not vh:
			var emb := bool(r.embargo)
			if not emb and str(r.state) in ["tension", "neutral"] and t >= TO_EMBARGO:
				r.embargo = true
				changes.append(_log(a, b, "embargo", "Embargo: no trade between their systems over %s." % r.cause, offline))
			elif emb and (t <= END_EMBARGO or str(r.state) in ["peace", "alliance"]):
				r.embargo = false
				changes.append(_log(a, b, "trade", "Embargo lifted: tension has eased.", offline))
	return changes

func _rel_change(a: String, b: String, r: Dictionary, to: String, why: String, offline: bool) -> Dictionary:
	var from := str(r.state)
	r.state = to
	r.since = float(g.galaxy.state().rel_t)
	r.why = why
	if from == "war":
		r.lost = 0.0
		r.where = -1
	if to != "war":
		_stand_down(a, b)
	return _log(a, b, to, why, offline, from)

func _log(a: String, b: String, to: String, why: String, offline: bool, from := "") -> Dictionary:
	var e := {"t": float(g.S.get("play_time", 0.0)), "a": a, "b": b, "from": from, "to": to, "why": why}
	var lg: Array = rel_log()
	lg.append(e)
	while lg.size() > LOG_MAX:
		lg.pop_front()
	var head := "%s and %s: %s" % [_fac_short(a), _fac_short(b), rel_name(to) if REL_STATES.has(to) else ("embargo" if to == "embargo" else "trade resumes")]
	if g.get("news") != null:
		g.news.report("diplomacy", head + ". " + why, [], {"hist": true, "fac": a if a != "vharr" else b})
	if not offline:
		g.notify(head + ". " + why, rel_color(to) if REL_STATES.has(to) else Color("#ffb04a"))
	return e

## A ceasefire or peace: battles between them break off and survivors go
## home (fleets on their way turn back when they arrive, galaxy_sim). `all`:
## the ones you could join too (galaxy_events.gd then closes the event).
func _stand_down(a: String, b: String, all := false):
	var s: Dictionary = g.galaxy.state()
	for k in s.contested.keys():
		var c: Dictionary = s.contested[k]
		if not ((str(c.att) == a and str(c.def) == b) or (str(c.att) == b and str(c.def) == a)):
			continue
		if c.has("ev") and not all:
			continue    # a galaxy battle event you can join plays out
		s.contested.erase(k)
		_go_home(str(c.att), int(c.from), float(c.s))

## A line for the panel: state, embargo and the reason.
func rel_text(a: String, b: String) -> String:
	var r := rel(a, b)
	var tx := rel_name(str(r.state))
	if embargo(a, b) and str(r.state) != "war":
		tx += ", embargo"
	return tx

# ------------------------------------------------------------------ dev

## --diplo-demo: a mid-game diplomatic position for renders. The player is at
## the second Kepler planet with freighters running to the Clans' port in the
## same ring, treaties and foreign tech.
func dev_demo():
	var wi := int(g.db.systems[0].first) + 1
	for key in ["trade", "diplo", "ftech", "fgoods"]:
		g.S.erase(key)       # start clean even over a save from an earlier demo
	for si in range(3):
		g.progress.open_system(si)
	g.S.unlocked = maxi(int(g.S.unlocked), int(g.db.systems[2].first) + 1)
	for i in range(int(g.S.unlocked)):
		g.rocks.ensure(i)
	g.S.credits = 400000.0
	g.S.standing["rust"] = 24.0
	g.S.standing["concord"] = 38.0
	g.travel(wi)
	for i in range(g.db.res_count):
		g.S.stock[i] = 600 if i < 32 else 60
	g.S.stock[32] = 200
	g.S.stock[34] = 200
	for i in range(5):
		g.trade.buy_freighter()
	var port := -1
	for k in range(g.claims.SECTORS):
		if g.claims.owner(wi, k) == "rust":
			port = k
	var r: Dictionary = g.trade.open_route(wi, wi, port)
	g.trade.set_freighters(int(r.id), 3)
	r.mercs = true
	var cp := int(g.db.systems[2].first)
	var cport := -1
	for k in range(g.claims.SECTORS):
		if g.claims.owner(cp, k) == "concord":
			cport = k
	var r2: Dictionary = g.trade.open_route(wi, cp, cport)
	g.trade.set_freighters(int(r2.id), 2)
	sign_treaty("rust", "border")
	sign_treaty("rust", "trade")
	sign_treaty("concord", "nonaggression")
	sign_treaty("concord", "trade")
	g.ftech.buy("rust_salvage")
	g.ftech.buy("concord_shield")
	g.ftech.add_salvage("vharr", 3)
	g.ftech.add_goods("rust", 5)
	for i in range(4):
		g.trade.trip(r)
	g.trade.trip(r2)
	g.S.stock[1] = 4000
	pay_truce()
	r.t = 9.0
	r2.t = 100.0
	g.trade.hold = true  # freighters hold their places for the capture
	g.S.player = g.trade.freighter_pos(r, wi, 0)[0] + Vector2(-60, 120)
	g.camera.position = g.S.player

