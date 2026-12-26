extends RefCounted
## Story chains (galaxy plan 9.5b, part a): short mission chains told by the
## named characters (galaxy/people.gd). Data: content.json STORIES from
## tools/content_story.py. Reached as g.story; economy.step calls step().
##
## A chain opens when your standing with its side reaches `need` (and any
## chain in `after` is closed). From then on it keeps exactly one step on
## the space mission board, posted at that step's system, until you finish
## it; then the next step posts. The finale posts two offers, one per
## branch: accepting one takes the other off the board, abandoning or
## failing it puts both back. The branch you finish applies its outcome
## once (standing, contact trust, station stock, credits, deeds on the
## people involved, a news story, a saved flag) and closes the chain.
##
## Steps are the board's own field missions (jobs.gd: jumpers, convoy,
## blockade) moved to the step's system, like conflict_jobs.gd does, with
## the step's foe flying the enemy ships (conflict_jobs.ship_fac). They go
## through mission influence like any board job (influence.on_board calls
## settle()), so the side you help gains and the foe loses, under the usual
## taper and floors. Story offers sit outside the board's offer limit (like
## the combat ladder) and only ask for the ship their tier needs: the chain
## itself is the reputation gate.
##
## A chain with a `flagship` has no board finale: it ends in a fleet battle and
## a boarding (galaxy/story_finale.gd), and its two branches are the outcomes.
##
## The main story's steps go further (tools/content_story.py "dead_air"):
##  * `land` holds a landing contract in ground.gd's one on-foot slot (m.story_job
##    is this job's id): finishing, failing or dropping either ends both;
##  * `talk` is done by meeting someone on foot (on_talk());
##  * a `board` bounty can't be destroyed: disable it, go aboard and beat the
##    captain (boarding.on_leave() calls on_boarded());
##  * `ask`: a decision after the step. It waits in rec.ask, holds the next step
##    back and shows on the card of ui/story_choice.gd; choose() applies it. A
##    chain with `ending` closes on its finale branches the same way.
##
## The side stories (police, pirates, the bounty hunter, hunting, satellites)
## add: a side that is one of the groups of orgs.gd; the gates `charted` and
## `did`; the kinds of side_jobs.gd; `aboard`, a contract inside a derelict in
## the same on-foot slot as `land`; a finale job on foot; and `ally`, someone a
## decision wins you for good (ally_for() says which jobs they fly on).
##
## Act 2 (tools/content_act2.py) adds: a step with `mother` happens at a
## mothership or a war base and follows it (place_wi(), follow()); `alt` swaps a
## step for another by a flag (step_at()); a `talk` with `stops` is a round of
## people on her decks (stops_aboard(), use_stop(), drawn by
## stations/story_stops.gd), whose questions can earn votes for a `moot`; the
## kinds of war_jobs.gd; and an ending with `war`, the choice of who to go to
## war with (war_side.gd).
##
## A final chapter (tools/content_act3.py) belongs to the war you chose: `war`
## opens it with one friend or more who will come, and a truce holds it, at no
## cost, until you declare that war again (held()). A chain with a `lastwar` ends in
## galaxy/war_finale.gd, which also asks its last question (asking()).
##
## Offer fields on top of a board job: story (chain key), sstep (step index,
## the finale is steps.size()), branch (finale only), who (the person),
## cname (card title with progress), brief (the person's line).
## State: S.story = {chains: {key: {step, branch, opened, closed, ask (the step
## whose decision is open, -1 none), help (faction that flies with you next)}},
## flags: {}, allies: {jobs.HELP_CLS key: true}}.

var g
var store_key := "story"

const SYNC_T := 5.0
const PAY := 1.3               # story steps pay over the same board job
const COL := Color("#ffce69")
const PLACES := ["land", "talk", "aboard", "warbase"]    # steps that happen somewhere on foot

var _t := 0.0

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"chains": {}, "flags": {}, "allies": {}}

## Missions put in the middle of a chain: [save version, chain, its place].
## 14: the desert relay in The Hunt. 15: the lake in The White Ravager.
const ADDED := [[14, "the_hunt", 3], [15, "white_ravager", 2]]

func store_migrate(s: Dictionary, from_version: int):
	for x in ADDED:
		if from_version < int(x[0]):
			_make_room(s, str(x[1]), int(x[2]))

## Whoever is past the mission that stood at place n, or in the middle of it,
## stays where they were.
func _make_room(s: Dictionary, k: String, n: int):
	var r = s.story.get("chains", {}).get(k)
	if not r is Dictionary:
		return
	var at := int(r.get("step", 0))
	var jobs: Dictionary = s.contracts if s.get("contracts") is Dictionary else {}
	for list in ["offers", "active"]:
		if not jobs.get(list) is Array:
			continue
		for o in jobs[list].duplicate():
			if str(o.get("story", "")) != k or int(o.get("sstep", 0)) < n:
				continue
			if list == "offers":
				jobs[list].erase(o)          # posted again with its new number
			else:
				o.sstep = int(o.sstep) + 1
				if at == n:
					r.step = n + 1
	if at > n:
		r.step = at + 1
	if int(r.get("ask", -1)) >= n:
		r.ask = int(r.ask) + 1

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.get("chains") is Dictionary:
		s.chains = {}
	if not s.get("flags") is Dictionary:
		s.flags = {}
	if not s.get("allies") is Dictionary:
		s.allies = {}
	return s

## A chain's saved state (made on first look).
func rec(k: String) -> Dictionary:
	var c: Dictionary = st().chains
	if not c.has(k):
		c[k] = {"step": 0, "branch": -1, "opened": false, "closed": false}
	return c[k]

func flag(f: String) -> bool:
	return bool(st().flags.get(f, false))

# ------------------------------------------------------------------- data

func data() -> Dictionary:
	return g.db.data.get("STORIES", {})

func keys() -> Array:
	return data().keys()

## Chain k, as it reads after what you have already done (`later`).
func def(k: String) -> Dictionary:
	var d: Dictionary = data().get(k, {})
	for m in d.get("later", []):
		if m["if"].any(func(f): return flag(str(f))):
			return m.chain
	return d

func steps(k: String) -> Array:
	return def(k).get("steps", [])

func finale_si(k: String) -> int:
	var s := steps(k)
	return step_si(s[s.size() - 1]) if not s.is_empty() else -1

## The system a step happens in (-1: its mothership is gone for now).
func step_si(sd: Dictionary) -> int:
	if sd.has("mother"):
		return int(g.mothers.by_id(str(sd.mother)).get("si", -1))
	return _si(str(sd.at))

## Step i of chain k as it stands: another one when a decision swapped it.
func step_at(k: String, i: int) -> Dictionary:
	var s := steps(k)
	if i < 0 or i >= s.size():
		return {}
	var sd: Dictionary = s[i]
	for f in sd.get("alt", {}):
		if flag(str(f)):
			return sd.merged(sd.alt[f], true)
	return sd

## "home": wherever your base is.
func _si(key: String) -> int:
	if key == "home":
		return g.line.home_si()
	return int(g.db.system_by_key(key))

# ------------------------------------------------------------------ gates

## Why a chain is not open yet ("" when it is open or closed).
func lock_text(k: String) -> String:
	var d := def(k)
	if d.is_empty():
		return "No such story"
	if bool(rec(k).opened):
		return ""
	for a in d.get("after", []):
		if not bool(rec(str(a)).closed):
			return "After %s" % str(def(str(a)).get("name", a))
	for u in d.get("unless", []):
		if bool(rec(str(u[0])).closed):
			return str(u[1])
	var race := str(d.get("kith", ""))
	if race != "":                  # only for a Partner of theirs
		if g.kith.trust(race) < 3:
			return "Become a Partner of %s" % str(g.kith.RACES[race].name).replace("The ", "the ")
		if g.kith.shut(race) != "":
			return g.kith.shut(race)
	var side := str(d.side)
	if g.get("guided") != null and g.guided.active():      # no contact rings during the tutorial
		return "After the guided start"
	if not g.opening.open_now("world"):
		return "After three jobs of your own"
	if str(d.get("charted", "")) != "" and not g.progress.system_open(_si(str(d.charted))):
		return "After you chart %s" % str(g.db.systems[_si(str(d.charted))].name)
	for w in d.get("did", []):
		if g.mlog.count(str(w[0]), "done") < int(w[1]):
			return str(w[2])
	if (g.factions.standing(side) if g.factions.is_ai(side) else g.orgs.value(side)) < float(d.need):
		return "Needs more standing with the %s" % side_name(side)
	var f := str(d.get("war", ""))
	if f != "":
		if not g.war.at_war(f):
			return "Only while you are at war with the %s" % side_name(f)
		if not g.war.friends(f).any(func(a): return bool(a[1])):
			return "Needs one friend who will fight the %s beside you" % side_name(f)
	if g.get("people") != null and g.people.status(str(d.who)) == "exiled":
		return "%s is in exile" % g.people.name_of(str(d.who))
	return ""

func side_name(k: String) -> String:
	return str(g.factions.def(k).get("short", k)) if g.factions.is_ai(k) else str(g.orgs.name_of(k))

## A final chapter waits while its war is off.
func held(k: String) -> bool:
	var f := str(def(k).get("war", ""))
	return f != "" and not g.war.at_war(f)

func is_open(k: String) -> bool:
	var r := rec(k)
	return bool(r.opened) and not bool(r.closed)

func is_story(o: Dictionary) -> bool:
	return o.has("story")

# ------------------------------------------------------------------- step

func step(dt: float):
	_beats()
	_t -= dt
	if _t > 0.0:
		return
	_t = SYNC_T
	sync()

## A line of a job's own as it goes on (`beats`), each said once.
func beat(o: Dictionary, n: int):
	var bs: Array = step_def(o).get("beats", []) if is_story(o) else []
	if n >= int(o.get("beat", 0)) and n < bs.size():
		o.beat = n + 1
		speak([bs[n]])

func _beats():
	for o in g.S.contracts.active:
		if str(o.get("kind", "")) != "jumpers" or not is_story(o) or g.jobs.target_ship(o).is_empty() or int(o.get("beat", 0)) > 1:
			continue
		beat(o, 0)
		var s: Dictionary = g.jobs.target_ship(o)
		if not s.is_empty() and float(s.hp) < g.combat.hp_cap(s) * 0.5:
			beat(o, 1)

## Open chains whose gates are met and keep each open chain's step posted.
func sync():
	if not g.S.has("contracts"):
		return
	follow()
	for k in keys():
		var r := rec(k)
		if bool(r.closed):
			continue
		if not bool(r.opened):
			if lock_text(k) != "":
				continue
			r.opened = true
			_opened(k)
		if held(k):
			_hold(k)
			continue
		if not _on_board(k) and pending(k).is_empty():
			for o in offers_for(k):
				g.S.contracts.offers.push_front(o)

## Jobs at a mothership or a war base go where it goes. One that is destroyed
## takes its job with it, at no cost to you: a story's comes back with the next
## ship, a contract's does not.
func follow():
	for list in [g.S.contracts.offers, g.S.contracts.active]:
		for o in list.duplicate():
			if not o.has("mother"):
				continue
			var m: Dictionary = g.mothers.by_id(str(o.mother))
			if m.is_empty():
				list.erase(o)
				if is_same(list, g.S.contracts.active):
					g.jobs.on_abandon(o)
					if not g.smoke:
						g.notify("%s: %s is gone.%s" % [str(o.get("cname", "Contract")), str(o.get("mname", "she")), " The story waits for the next ship" if is_story(o) else " The job is off"], COL)
			elif int(o.planet) != int(m.wi) and str(o.kind) != "scout":
				o.planet = int(m.wi)
				g.wjobs.moved(o)

## The war is off: its jobs come off the board and out of your hands.
func _hold(k: String):
	rec(k).erase("stop")
	for list in [g.S.contracts.offers, g.S.contracts.active]:
		for o in list.duplicate():
			if str(o.get("story", "")) == k:
				list.erase(o)
				if is_same(list, g.S.contracts.active):
					g.jobs.on_abandon(o)
	g.wfinale.call_off(k)

func _opened(k: String):
	var d := def(k)
	var who: String = g.people.name_of(str(d.who)) if g.get("people") != null else str(d.who)
	if g.get("news") != null:
		g.news.report("you", "%s has work for you: %s" % [who, str(d.pitch)], [maxi(0, finale_si(k))], {"mine": true, "who": str(d.who)})
	if not g.smoke:
		g.notify("%s has work for you: %s Contracts app" % [who, str(d.name)], COL)

## Whether chain k has a step on the board or under way.
func _on_board(k: String) -> bool:
	for list in [g.S.contracts.offers, g.S.contracts.active]:
		for o in list:
			if str(o.get("story", "")) == k:
				return true
	return false

## The board offers for chain k's current step: one, or two for the finale.
func offers_for(k: String) -> Array:
	var r := rec(k)
	var s := steps(k)
	var i := int(r.step)
	if i < s.size():
		var o := make(k, i, step_at(k, i), -1)
		return [] if o.is_empty() else [o]
	if def(k).has("flagship") or def(k).has("ending") or def(k).has("lastwar"):
		return []
	var out: Array = []
	var fin: Array = def(k).get("finale", [])
	for b in range(fin.size()):
		var o := make(k, i, fin[b], b)
		if not o.is_empty():
			out.append(o)
	return out

# -------------------------------------------------------------------- make

## A board offer for one step ({} when it can't be posted).
func make(k: String, i: int, sd: Dictionary, branch: int) -> Dictionary:
	var d := def(k)
	if sd.has("bring"):
		g.mothers.bring(str(sd.bring[0]), _si(str(sd.bring[1])))
	var si := step_si(sd) if sd.has("at") or sd.has("mother") else finale_si(k)
	if si < 0 or si >= g.db.systems.size():
		return {}
	var kind := str(sd.kind)
	var wi: int = g.universe.station_planet(si)
	if kind == "land":
		wi = g.sites.planet_of(g.sites.site(str(sd.site)))
	elif kind == "talk" and not sd.has("mother"):
		wi = g.db.capital_planet(si)
	elif str(sd.get("at", "")) == "home":
		wi = g.base.base_wi()
	if wi < 0 or not g.jobs.world_ok(wi):
		return {}
	var fac := str(sd.get("poster", d.side))
	var tier := clampi(int(sd.tier), 0, g.jobs.TOP)
	var c: Dictionary = g.S.contracts
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var o := {"id": int(c.get("next", 1)), "faction": fac, "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
	var reward := {"credits": 0.0, "items": {}, "rep": (10.0 + top * 2.0) * (1.0 + 0.5 * tier)}
	if kind == "salvage":
		o.sweep = 0
	if kind == "patrol":
		o.step_of = k        # its place is the story's, wherever you are
	if not kind in PLACES and not g.wjobs.mine(o) and not g.jobs.make(o, reward, top):
		return {}
	c.next = int(o.id) + 1
	if fac == str(d.side) and str(d.get("org", "")) != "":
		o.org = str(d.org)
	o.tier = tier
	o.planet = wi
	o.site = g.jobs.rim_pos(wi) if not kind in PLACES else Vector2.ZERO
	o.foe = str(sd.foe)
	o.story = k
	o.sstep = i
	o.who = str(d.who)
	if sd.has("mother"):
		o.mother = str(sd.mother)
		o.mname = str(g.mothers.by_id(o.mother).name)
	o.brief = str(sd.brief)
	if sd.has("crew"):
		o.crew = sd.crew             # whose ships they fly (jobs.job_crew)
	if g.sjobs.mine(o):
		g.sjobs.size(o)
	elif g.kjobs.mine(o):
		g.kjobs.size(o)
	elif g.wjobs.mine(o):
		g.wjobs.size(o)
		o.site = g.wjobs.site(o)
	var n := length(k)
	o.cname = "%s %d/%d: %s" % [str(d.name), mini(i + 1, n), n, str(sd.name)]
	if branch >= 0:
		o.branch = branch
		o.cname = "%s finale: %s" % [str(d.name), str(sd.label)]
	var jb = g.jobs
	var pay: float = g.pay.job_pay(tier, float(jb.MINUTES[kind]) * jb.travel_mult(wi)) * PAY
	var place: String = jb.place_name(wi)
	match kind:
		"jumpers":
			o.cls = str(sd.get("cls", jb.JUMPER_CLASS[tier]))
			o.escorts = int(sd.get("escorts", jb.JUMPER_ESCORTS[tier]))
			for f in sd.get("easier", {}):
				if flag(str(f)):
					o.escorts = mini(int(o.escorts), int(sd.easier[f]))
			if sd.has("target"):
				o.target = str(sd.target)
			o.text = str(sd.text) % place
			if sd.get("board", false):
				o.board = true
				o.target = str(sd.captain)
				o.bonus = ""
				o.erase("bonus")
		"salvage":
			o.sweep = g.junk.JOB_PIECES[tier]
			o.text = str(sd.text) % place
		"patrol", "plunder", "repair", "satheft", "supply", "muster", "attune", "vigil":
			o.text = str(sd.text) % place
		"warbase":
			o.text = str(sd.text) % place
			o.place = str(o.mname)
		"aboard":
			o.text = str(sd.text) % place
			o.place = str(sd.place)
		"land", "talk":
			o.text = str(sd.text)
			if kind == "land":
				o.site_key = str(sd.site)
			else:
				o.npc = str(sd.npc)
				o.npc_name = str(sd.npc_name)
		"blockade":
			o.cordon = jb.CORDON_SIZE[tier]
			pay *= jb.BLOCKADE_RISK
			o.text = str(sd.text) % place
		"convoy":
			o.n = jb.CONVOY_SHIPS[tier]
			o.need = jb.CONVOY_NEED[tier]
			o.waves = jb.CONVOY_WAVES[tier]
			if sd.get("train", false):          # the old freight line's, and yours in it
				o.train = g.line.train()
				o.n = o.train.size()
				o.need = g.line.TRAIN_NEED
			o.text = str(sd.text) % [int(o.n), place, int(o.need)]
	reward.credits = g.pay.tidy(pay)
	o.reward = reward
	if str(sd.get("help", "")) != "":
		o.help = str(sd.help)
	elif str(r_help(k)) != "" and kind in g.jobs.HELP_KINDS:
		o.help = r_help(k)      # whoever your last decision won over (jobs.gd send_help)
	return o

## Who a story won over for good, for job o ("" for nobody): Marr on bounties,
## the police on Concord work against pirates, the pirates against the Concord.
func ally_for(o: Dictionary) -> String:
	var a: Dictionary = st().allies
	var kind := str(o.get("kind", ""))
	var foe := str(o.get("foe", ""))
	if a.get("marr", false) and kind == "jumpers" and foe != "hunter":
		return "marr"
	if a.get("customs", false) and foe in ["pirates", "vharr", ""] and str(o.get("faction", "")) in ["concord", "customs"]:
		return "customs"
	if a.get("lantern", false) and (foe == "concord" or str(o.get("faction", "")) == "lantern"):
		return "lantern"
	if a.get("oruun", false) and foe == "vharr":
		return "oruun"
	if a.get("vharr", false) and foe in ["concord", "rust"]:
		return "vharr"
	return ""

func r_help(k: String) -> String:
	return str(rec(k).get("help", ""))

## Missions in a chain, its last one included.
func length(k: String) -> int:
	return steps(k).size() + (0 if def(k).has("ending") else 1)

## The faction a story job hurts ("" for the pirates).
func rival(o: Dictionary) -> String:
	var f := str(o.get("foe", ""))
	if renegade(o) != "":
		return ""
	return f if g.factions.is_ai(f) else ""

## The crew a job fights when they answer to no faction any more, although they
## fly one's ships ("" for anyone else): the chain's flagship captain's.
func renegade(o: Dictionary) -> String:
	var fs: Dictionary = def(str(o.get("story", ""))).get("flagship", {})
	return str(fs.get("renegade", "")) if str(o.get("foe", "")) == str(fs.get("foe", "-")) else ""

## The card line under the title: whose story and what they said.
func card_desc(o: Dictionary) -> String:
	var who: String = g.people.name_of(str(o.who)) if g.get("people") != null else str(o.who)
	var t := "%s  ·  %s: \"%s\"" % [str(o.get("cname", "Story")), who, str(o.get("brief", ""))]
	if o.has("branch"):
		# a finale is a choice too: what it moves, before you take it
		t += "  ·  " + effect_text(def(str(o.story)).finale[int(o.branch)])
	return t

# ------------------------------------------------------------------ flow

## economy.accept: taking one finale branch takes the other off the board.
func on_accept(o: Dictionary):
	if not is_story(o):
		return
	var sd := step_def(o)
	if str(o.kind) == "warbase":
		g.ground.st().active = g.wjobs.contract(o, str(sd.job), sd.get("hears", []))
	if str(o.kind) == "land":
		g.ground.st().active = land_contract(o, sd)
	elif str(o.kind) == "aboard":
		g.ground.st().active = aboard_contract(o, sd)
	speak(sd.get("start", []))
	if not o.has("branch"):
		return
	for x in g.S.contracts.offers.duplicate():
		if str(x.get("story", "")) == str(o.story):
			g.S.contracts.offers.erase(x)

## A finished story job (influence.on_board): push power like any board
## job, then move the chain on, closing it with the branch's outcome.
func settle(o: Dictionary, hurt: String) -> Dictionary:
	var k := str(o.get("story", ""))
	var d := def(k)
	var out := {}
	if d.is_empty():
		return out
	var si: int = g.influence.mission_si(o)
	var why := str(d.name)
	g.influence.push(str(o.get("faction", "")), hurt, si, int(o.get("tier", 0)), why)
	var r := rec(k)
	if bool(r.closed) or int(o.get("sstep", -1)) != int(r.step):
		return out    # an old copy: never move a chain twice for one step
	var sd: Dictionary = step_def(o) if not o.has("branch") else {}
	r.step = int(r.step) + 1
	if not o.has("branch"):
		if o.has("help"):
			r.erase("help")
		if sd.has("moot"):
			_moot(k, o, sd.moot, si)
		speak(sd.get("done", []))
		if sd.has("ways"):                     # how the scene ended (on_ground)
			var w: Dictionary = sd.ways[str(o.way) if sd.ways.has(str(o.get("way", ""))) else sd.ways.keys()[0]]
			outcome(k, w, si)
			speak(w.done)
			if not g.smoke:
				g.notify("%s: %s" % [str(d.name), effect_text(w)], COL)
		if sd.has("ask"):
			if str(sd.ask.get("when", "")) == "alive" and not o.get("alive", false):
				outcome(k, sd.ask.other, si)
			else:
				r.ask = int(o.sstep)
		if d.get("ending", {}).get("when", "") == "alive" and int(r.step) >= steps(k).size() and not o.get("alive", false):
			r.closed = true           # nobody left to decide about
			r.dead = true
			return apply(k, d.ending.other, o, hurt)
		if not pending(k).is_empty():
			return out
		if not g.smoke:
			g.notify("%s: step %d done. %s" % [str(d.name), int(r.step), "Next one on the board." if int(r.step) < steps(k).size() or not (d.has("flagship") or d.has("lastwar")) else "The fleets are gathering: see Contracts"], COL)
		return out
	var b: Dictionary = (g.wfinale.endings(k) if d.has("lastwar") else d.finale)[int(o.branch)]
	speak(b.get("done", []))
	r.branch = int(o.branch)
	r.closed = true
	if b.has("dead") and not o.get("alive", true):
		r.dead = true                 # the one you were sent after died aboard
		b = b.dead
	out = apply(k, b, o, hurt)
	return out

## The moot votes: what your answers earned, and what you brought with you.
func moot_votes(o: Dictionary, mt: Dictionary) -> int:
	var n := int(o.get("votes", 0))
	for f in mt.get("base", {}):
		if flag(str(f)):
			n += int(mt.base[f])
	return n

func _moot(k: String, o: Dictionary, mt: Dictionary, si: int):
	var b: Dictionary = mt.won if moot_votes(o, mt) >= int(mt.need) else mt.lost
	outcome(k, b, si)
	speak([b.say])
	if not g.smoke:
		g.notify("%s: %s" % [str(def(k).name), effect_text(b)], COL)

## Apply one finale branch's outcome. Returns what changed.
func apply(k: String, b: Dictionary, o: Dictionary, hurt: String) -> Dictionary:
	var d := def(k)
	var why := str(d.name)
	var si: int = g.influence.mission_si(o)
	var out := {"stand": {}, "trust": {}, "stock": []}
	for n in range(int(b.get("push", 0))):
		g.influence.push(str(o.get("faction", "")), hurt, si, int(o.get("tier", 0)), why)
	out.merge(outcome(k, b, si), true)
	if g.get("news") != null:
		g.news.report("you", str(b.news), [si], {"mine": true, "who": str(d.who), "hist": d.has("flagship") or d.has("ending") or d.has("lastwar")})
	if not g.smoke:
		g.notify("%s: %s" % [why, str(b.result)], COL)
	return out

## What a decision changes: standing, contact trust, station stock, credits,
## deeds and the saved flag. Finale branches and `ask` options share it.
func outcome(k: String, b: Dictionary, si: int) -> Dictionary:
	var why := str(def(k).name)
	var out := {"stand": {}, "trust": {}, "stock": []}
	var sd: Dictionary = b.get("stand", {})
	for f in sd:
		if g.factions.is_ai(str(f)):
			out.stand[f] = g.reputation.change(str(f), float(sd[f]), why) if g.get("reputation") != null else g.factions.change(str(f), float(sd[f]), why)
		elif g.get("orgs") != null:
			out.stand[f] = g.orgs.change(str(f), float(sd[f]), why)
	var td: Dictionary = b.get("trust", {})
	if g.get("smuggling") != null:
		var sm = g.smuggling
		for c in td:
			if int(td[c]) > 0 and not sm.met(str(c)):
				sm.st().met[str(c)] = true
				sm.st().trust[str(c)] = 0
			var before: int = sm.trust(str(c))
			sm._trust_add(str(c), int(td[c]))
			out.trust[c] = sm.trust(str(c)) - before
	if g.get("market") != null:
		for row in b.get("stock", []):
			var at := _si(str(row[0]))
			if at >= 0 and _add_stock(at, str(row[1]), float(row[2])) > 0.0:
				out.stock.append(row)
	var cr := float(b.get("credits", 0.0))
	if cr > 0.0:
		g.earn(cr)
	if g.get("people") != null:
		var dd: Dictionary = b.get("deeds", {})
		for p in dd:
			g.people.deed(str(p), str(dd[p]))
			g.people.rec(str(p)).met = true
		var gone: Dictionary = b.get("oust", {})
		for p in gone:
			g.people.oust(str(p), [si], str(gone[p]))
	if b.has("flag"):
		st().flags[str(b.flag)] = true
		g.legacy.on_story(str(b.flag), si)
	if b.has("war"):
		g.war.declare(str(b.war))
	speak(b.get("after", []))
	if str(b.get("help", "")) != "":
		rec(k).help = str(b.help)
	for a in b.get("ally", {}):
		if bool(b.ally[a]):
			st().allies[str(a)] = true
		else:
			st().allies.erase(str(a))
	return out

# -------------------------------------------------------------- decisions

const ASIDE := 100          # pending().step of a question put to you mid-step, plus the step

## The decision chain k waits on: {chain, title, who, from, line, options}, or {}.
func pending(k: String) -> Dictionary:
	var r := rec(k)
	if bool(r.closed) or not bool(r.opened):
		return {}
	if held(k):
		return {}
	var d := def(k)
	var a := int(r.get("ask", -1))
	var q: Dictionary = {}
	var opts: Array = []
	var stop := str(r.get("stop", ""))
	if stop != "":
		q = _stop_def(k, stop).get("ask", {})
		opts = q.get("options", [])
		a = ASIDE + int(r.step)
	elif a >= 0 and a < steps(k).size():
		q = step_at(k, a).get("ask", {})
		opts = q.get("options", [])
	elif d.has("ending") and int(r.step) >= steps(k).size():
		q = d.ending
		opts = d.finale
	elif g.wfinale.asking(k):
		q = d.lastwar.ask
		opts = g.wfinale.endings(k)
	if opts.is_empty():
		return {}
	return {"chain": k, "step": a, "stop": stop, "title": str(d.name), "who": speaker(str(q.who)), "key": str(q.who), "from": str(q.frm), "side": str(q.get("side", "")), "line": str(q.line), "options": opts, "note": _voices(k) if stop != "" else ""}

## How the moot is going, for its cards.
func _voices(k: String) -> String:
	for o in g.S.contracts.active:
		if str(o.get("story", "")) == k and step_def(o).has("moot"):
			var mt: Dictionary = step_def(o).moot
			return "Voices for you so far: %d. You need %d" % [maxi(0, moot_votes(o, mt)), int(mt.need)]
	return ""

## The first decision open in any chain, or {}.
func waiting() -> Dictionary:
	for k in keys():
		var q := pending(k)
		if not q.is_empty():
			return q
	return {}

## Take option i of chain k's open decision. False when there is none.
func choose(k: String, i: int) -> bool:
	var q := pending(k)
	if q.is_empty() or i < 0 or i >= (q.options as Array).size():
		return false
	var b: Dictionary = q.options[i]
	var r := rec(k)
	var si: int = g.db.system_of(int(g.S.current))
	if str(q.stop) != "":
		_answer(k, str(q.stop), str(q.who), str(q.from), b, si)
	elif int(q.step) >= 0:
		r.ask = -1
		outcome(k, b, si)
		if not g.smoke:
			g.notify("%s: %s" % [str(q.title), effect_text(b)], COL)
	elif def(k).has("lastwar"):
		g.wfinale.chosen(i)
		return true
	else:
		r.branch = i
		r.closed = true
		apply(k, b, {"faction": str(def(k).side), "tier": 0, "planet": int(g.S.current)}, "")
		g.kith.ring()
	sync()
	return true

## A closed chain's last decision is open again (war_side.gd truce).
func reopen(k: String, f: String):
	var r := rec(k)
	r.closed = false
	r.branch = -1
	st().flags.erase(f)

## [[name, points, colour]] a decision moves, for its card.
func effects(b: Dictionary) -> Array:
	var out: Array = []
	var sd: Dictionary = b.get("stand", {})
	for f in sd:
		var ai: bool = g.factions.is_ai(str(f))
		var nm: String = str(g.factions.def(str(f)).get("short", f)) if ai else str(g.orgs.name_of(str(f)))
		out.append([nm, float(sd[f]), Color("#7be07b") if float(sd[f]) > 0.0 else Color("#ff6b5a")])
	return out

func effect_text(b: Dictionary) -> String:
	var bits: Array = []
	for e in effects(b):
		bits.append("%s %+d" % [e[0], int(e[1])])
	if float(b.get("credits", 0.0)) > 0.0:
		bits.append("+%s CR" % g.fmt(float(b.credits)))
	bits.append_array(promises(b))
	return " · ".join(bits)

## Who a decision brings along, in words.
func promises(b: Dictionary) -> Array:
	var out: Array = []
	if str(b.get("help", "")) != "":
		var who: String = g.jobs.help_name(str(b.help))
		out.append("%s fl%s with you next" % [who, "ies" if g.factions.is_ai(str(b.help)) else "y"])
	out.append_array(crossings(b))
	if b.get("peace", false):
		out.append("The war is over, at no cost to you")
	if int(b.get("vote", 0)) > 0:
		out.append("Wins this voice in the moot")
	for a in b.get("ally", {}):
		if bool(b.ally[a]):
			out.append({"marr": "Marr flies with you on bounties from now on", "customs": "A police ship joins your Concord jobs from now on", "lantern": "A pirate ship joins your raids from now on", "oruun": "An Oruun ship flies with you against the Vharr from now on", "vharr": "A Vharr ship flies with you against the Concord and the Clans from now on"}[str(a)])
	return out

## What a decision's points turn into: the ranks it takes you over, and what
## they mean for the jobs that follow (jobs.gd helpers() and grudge()).
func crossings(b: Dictionary) -> Array:
	var out: Array = []
	if b.has("war"):
		return out
	var sd: Dictionary = b.get("stand", {})
	for f in sd:
		if not g.factions.is_ai(str(f)):
			continue
		var was: float = g.factions.standing(str(f))
		var now := clampf(was + float(sd[f]), -100.0, maxf(was, float(g.factions.def(str(f)).ceil)))
		var nm: String = side_name(str(f))
		for i in range(2):
			var at: float = g.jobs.HELP_AT[i]
			var n := "a second ship" if i == 1 else "a ship"
			if was < at and now >= at:
				out.append("%s will send %s on their harder jobs" % [nm, n])
			elif was >= at and now < at:
				out.append("%s stops sending you %s" % [nm, n])
		if f != "vharr" and was > g.jobs.GRUDGE_AT and now <= g.jobs.GRUDGE_AT:
			out.append("%s will hold a grudge: harder fights" % nm)
		elif f != "vharr" and was <= g.jobs.GRUDGE_AT and now > g.jobs.GRUDGE_AT:
			out.append("%s drops its grudge" % nm)
	return out

# ------------------------------------------------------ people on her decks

func _stop_def(k: String, key: String) -> Dictionary:
	for sp in step_at(k, int(rec(k).step)).get("stops", []):
		if str(sp.key) == key:
			return sp
	return {}

## The job that sends you round mothership or war base `id`, or {}.
func round_at(id: String) -> Dictionary:
	for o in g.S.contracts.active:
		if str(o.get("kind", "")) == "talk" and str(o.get("mother", "")) == id:
			return o
	return {}

## Everyone a round has you see. Some are only there while a friend is with you.
func stops_of(o: Dictionary) -> Array:
	return step_def(o).get("stops", []).filter(func(sp): return not sp.has("if_will") or g.muster.will(str(sp.if_will)))

## The people you still have to see aboard `id`, each with `open`: you may now.
func stops_aboard(id: String) -> Array:
	var o := round_at(id)
	var out: Array = []
	if o.is_empty():
		return out
	var seen: Array = o.get("seen", [])
	for sp in stops_of(o):
		if not seen.has(str(sp.key)):
			out.append(sp.merged({"name": _stop_name(sp), "open": seen.size() >= int(sp.get("after", 0))}, true))
	return out

## Whoever holds the post now: people in the galaxy's cast can be replaced.
func _stop_name(sp: Dictionary) -> String:
	var nm := speaker(str(sp.key))
	return str(sp.name) if nm == str(sp.key) else nm

## You are under their protection while a story brings you aboard.
func guest(id: String) -> bool:
	return not round_at(id).is_empty()

## You talk to one of them: what they say, then their question if they have
## one; the last one seen ends the job.
func use_stop(id: String, key: String):
	var o := round_at(id)
	var k := str(o.get("story", ""))
	var sp := _stop_def(k, key) if k != "" else {}
	if sp.is_empty() or not pending(k).is_empty():
		return
	var lines: Array = (sp.lines as Array).duplicate()
	for f in sp.get("lines_if", {}):
		if flag(str(f)):
			lines = sp.lines_if[f] + lines
	speak(lines.map(func(l): return [_stop_name(sp), str(sp.where), str(l)]))
	if sp.has("ask"):
		rec(k).stop = key
	else:
		_seen(k, key)

func _answer(k: String, key: String, who: String, frm: String, b: Dictionary, si: int):
	rec(k).erase("stop")
	outcome(k, b, si)
	speak([[who, frm, str(b.say)]])
	for o in g.S.contracts.active:
		if str(o.get("story", "")) == k:
			o.votes = int(o.get("votes", 0)) + int(b.get("vote", 0))
	_seen(k, key)

func _seen(k: String, key: String):
	for o in g.S.contracts.active.duplicate():
		if str(o.get("story", "")) != k or str(o.kind) != "talk":
			continue
		o.seen = o.get("seen", []) + [key]
		if stops_of(o).all(func(sp): return o.seen.has(str(sp.key))):
			g.economy.complete(o)
		elif not g.smoke:
			g.audio.play("tick", Vector2.ZERO)

# ------------------------------------------------------ places and people

func step_def(o: Dictionary) -> Dictionary:
	if o.has("branch"):
		return def(str(o.story)).finale[int(o.branch)]
	return step_at(str(o.get("story", "")), int(o.get("sstep", -1)))

func speaker(who: String) -> String:
	return g.people.name_of(who) if g.get("people") != null and not g.people.def(who).is_empty() else who

## Lines over the radio: [[who (a PEOPLE key or a name), where, text]].
func speak(lines: Array):
	if g.get("comms") == null:
		return
	for l in lines:
		var foe: bool = str(l[1]) == "Open channel"      # broken into your radio
		g.comms.say(speaker(str(l[0])), str(l[1]), str(l[2]), Color("#ff6b5a") if foe else COL, foe)

## Why a story offer can't be taken yet: a landing needs the on-foot slot.
func offer_lock(o: Dictionary) -> String:
	if str(o.get("kind", "")) in ["land", "aboard", "warbase"] and g.get("ground") != null and not g.ground.active().is_empty():
		return "Finish your on-foot contract first"
	return ""

## The landing contract of a `land` step (surface.gd plays it).
func land_contract(o: Dictionary, sd: Dictionary) -> Dictionary:
	var s: Dictionary = g.sites.site(str(sd.site))
	var beasts := int(sd.get("beasts", 0))
	for f in sd.get("easier", {}):
		if flag(str(f)):
			beasts = mini(beasts, int(sd.easier[f]))
	var m := {"id": "s%d" % int(o.id), "story_job": int(o.id), "type": str(sd.job), "illegal": false, "foe": str(s.foe), "tier": int(sd.tier) + 1,
		"wi": int(o.planet), "reward": 0.0, "seed": int(s.seed), "site": str(s.name), "site_key": str(s.key), "name": str(o.cname), "desc": str(sd.text),
		"beasts": beasts, "crew": int(sd.get("people", 0)), "crew_says": sd.get("crew_says", []), "box": str(sd.get("box", ""))}
	for f in ["boss", "night", "crew_who", "crew_as", "crew_model", "survey", "hunt", "wild", "quiet", "parts", "race"]:
		if sd.has(f):
			m[f] = sd[f].duplicate(true) if sd[f] is Dictionary else sd[f]
	if str(sd.job) == "rescue" and not (sd.get("done", []) as Array).is_empty():
		m.passenger = str(sd.done[0][0])      # who you bring out is who thanks you (surface.gd)
	if m.has("hunt"):
		for f in sd.get("weaker", {}):
			if flag(str(f)):
				m.hunt.weak = float(sd.weaker[f])
	return m

## The contract inside a derelict of an `aboard` step (derelict.gd plays it).
func aboard_contract(o: Dictionary, sd: Dictionary) -> Dictionary:
	var m := {"id": "s%d" % int(o.id), "story_job": int(o.id), "type": str(sd.job), "illegal": false, "foe": str(sd.get("held", "bandit")), "tier": int(sd.tier) + 1,
		"wi": int(o.planet), "reward": 0.0, "seed": int(o.id) * 97, "site": str(sd.place), "name": str(o.cname), "desc": str(o.text)}
	for f in ["wild", "wild_kind", "race", "names", "deck"]:
		if sd.has(f):
			m[f] = sd[f]
	if str(sd.job) == "beam":                 # a mirror chamber to walk (stations/site_beam.gd)
		m.chamber = preload("res://src/puzzles/beam_chambers.gd").pick(int(m.tier), int(m.seed))
	return m

func _job(id: int) -> Dictionary:
	for o in g.S.contracts.active:
		if int(o.id) == id:
			return o
	return {}

## ground.gd: the landing contract of a step ended.
func on_ground(m: Dictionary, done: bool):
	var o := _job(int(m.get("story_job", -1)))
	if o.is_empty():
		return
	if done:
		if m.get("hunt") is Dictionary and m.hunt.has("way"):
			o.way = str(m.hunt.way)
		g.economy.complete(o)
	else:
		g.economy.abandon(int(o.id))

## jobs.on_abandon: the board job went, so its landing contract does too.
func on_drop(o: Dictionary):
	if o.has("story"):
		rec(str(o.story)).erase("stop")
	if str(o.get("kind", "")) in ["land", "aboard", "warbase"] and int(g.ground.active().get("story_job", -1)) == int(o.id):
		g.ground.abandon()

## oruun_quarter.gd: you spoke to `npc`. True when a step was about that.
func on_talk(npc: String) -> bool:
	for o in g.S.contracts.active.duplicate():
		if str(o.get("kind", "")) == "talk" and str(o.get("npc", "")) == npc:
			g.economy.complete(o)
			return true
	return false

## boarding.gd: you left ship s with its captain in state cap.
func on_boarded(s: Dictionary, cap: String):
	if not s.get("boardjob", false) or not cap in ["captured", "surrendered", "dead"]:
		return
	var o := _job(int(s.get("bounty", -1)))
	s.erase("boardjob")
	s.erase("bounty")
	if not o.is_empty():
		o.alive = cap != "dead"
		g.economy.complete(o)

# ------------------------------------------------------------ Contracts app

## An open decision is listed with the work, so it can always be found again.
func entries(app) -> Array:
	var out: Array = []
	for k in keys():
		var q := pending(k)
		if q.is_empty():
			continue
		var e: Dictionary = app._e("choice:" + k, "salvage", "%s: a decision is waiting" % str(q.title), "Moves your standing", str(q.who), false)
		e.desc = "%s: \"%s\"" % [str(q.who), str(q.line)]
		e.accept = func(): g.choice.open(q)
		out.append(e)
	return out

## Put u units of good k into station si's store, whether it makes or uses
## the good, up to the store's cap. Returns units added.
func _add_stock(si: int, k: String, u: float) -> float:
	var mk = g.market
	if mk.role(si, k) == "":
		return 0.0
	var add := minf(u, maxf(0.0, float(mk.cap(si)) - mk.stock(si, k)))
	if add > 0.0:
		mk.inv(si)[k] = mk.stock(si, k) + add
	return add

# ------------------------------------------------------------------ views

## One row per chain for the People page and tests: name, who, state line.
func rows() -> Array:
	var out: Array = []
	for k in keys():
		var d := def(k)
		var r := rec(k)
		var line := ""
		if bool(r.closed):
			var b: Dictionary = d.finale[int(r.branch)] if int(r.branch) >= 0 else {}
			if r.get("dead", false):
				b = b.get("dead", d.get("ending", {}).get("other", {}))
			line = str(b.get("result", "Closed"))
		elif bool(r.opened):
			var n := steps(k).size()
			line = "Waits until you are at war with the %s again" % side_name(str(d.war)) if held(k) else "A decision is waiting: see Contracts" if not pending(k).is_empty() else ("Step %d of %d on the board" % [int(r.step) + 1, length(k)]) if int(r.step) < n else ("Finale in Contracts: board the %s" % str((d.flagship if d.has("flagship") else d.lastwar).ship) if d.has("flagship") or d.has("lastwar") else "Finale on the board: choose a side")
		else:
			line = lock_text(k)
		out.append({"key": k, "name": str(d.name), "who": str(d.who), "open": is_open(k), "closed": bool(r.closed), "line": line, "pitch": str(d.pitch)})
	return out
