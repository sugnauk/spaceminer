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
## Offer fields on top of a board job: story (chain key), sstep (step index,
## the finale is steps.size()), branch (finale only), who (the person),
## cname (card title with progress), brief (the person's line).
## State: S.story = {chains: {key: {step, branch, opened, closed}}, flags: {}}.

var g
var store_key := "story"

const SYNC_T := 5.0
const PAY := 1.3               # story steps pay over the same board job
const COL := Color("#ffce69")

var _t := 0.0

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"chains": {}, "flags": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	var s: Dictionary = g.stores.section(self)
	if not s.get("chains") is Dictionary:
		s.chains = {}
	if not s.get("flags") is Dictionary:
		s.flags = {}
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

func def(k: String) -> Dictionary:
	return data().get(k, {})

func steps(k: String) -> Array:
	return def(k).get("steps", [])

func finale_si(k: String) -> int:
	var s := steps(k)
	return _si(str(s[s.size() - 1].at)) if not s.is_empty() else -1

func _si(key: String) -> int:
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
	var side := str(d.side)
	if g.factions.standing(side) < float(d.need):
		return "Needs more standing with the %s" % str(g.factions.def(side).get("short", side))
	if g.get("people") != null and g.people.status(str(d.who)) == "exiled":
		return "%s is in exile" % g.people.name_of(str(d.who))
	return ""

func is_open(k: String) -> bool:
	var r := rec(k)
	return bool(r.opened) and not bool(r.closed)

func is_story(o: Dictionary) -> bool:
	return o.has("story")

# ------------------------------------------------------------------- step

func step(dt: float):
	_t -= dt
	if _t > 0.0:
		return
	_t = SYNC_T
	sync()

## Open chains whose gates are met and keep each open chain's step posted.
func sync():
	if not g.S.has("contracts"):
		return
	for k in keys():
		var r := rec(k)
		if bool(r.closed):
			continue
		if not bool(r.opened):
			if lock_text(k) != "":
				continue
			r.opened = true
			_opened(k)
		if not _on_board(k):
			for o in offers_for(k):
				g.S.contracts.offers.push_front(o)

func _opened(k: String):
	var d := def(k)
	var who: String = g.people.name_of(str(d.who)) if g.get("people") != null else str(d.who)
	if g.get("news") != null:
		g.news.report("you", "%s has work for you: %s" % [who, str(d.pitch)], [finale_si(k)], {"mine": true, "who": str(d.who)})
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
		var o := make(k, i, s[i], -1)
		return [] if o.is_empty() else [o]
	if def(k).has("flagship"):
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
	var si := _si(str(sd.get("at", ""))) if sd.has("at") else finale_si(k)
	if si < 0 or si >= g.db.systems.size():
		return {}
	var wi: int = g.universe.station_planet(si)
	if wi < 0 or not g.jobs.world_ok(wi):
		return {}
	var kind := str(sd.kind)
	var fac := str(sd.get("poster", d.side))
	var tier := clampi(int(sd.tier), 0, g.jobs.TOP)
	var c: Dictionary = g.S.contracts
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var o := {"id": int(c.get("next", 1)), "faction": fac, "kind": kind, "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": tier}
	var reward := {"credits": 0.0, "items": {}, "rep": (10.0 + top * 2.0) * (1.0 + 0.5 * tier)}
	if not g.jobs.make(o, reward, top):
		return {}
	c.next = int(o.id) + 1
	if fac == str(d.side) and str(d.get("org", "")) != "":
		o.org = str(d.org)
	o.tier = tier
	o.planet = wi
	o.site = g.jobs.rim_pos(wi)
	o.foe = str(sd.foe)
	o.story = k
	o.sstep = i
	o.who = str(d.who)
	o.brief = str(sd.brief)
	var n := steps(k).size() + 1
	o.cname = "%s %d/%d: %s" % [str(d.name), mini(i + 1, n), n, str(sd.name)]
	if branch >= 0:
		o.branch = branch
		o.cname = "%s finale: %s" % [str(d.name), str(sd.label)]
	var jb = g.jobs
	var pay: float = g.pay.job_pay(tier, float(jb.MINUTES[kind]) * jb.travel_mult(wi)) * PAY
	var place: String = jb.place_name(wi)
	match kind:
		"jumpers":
			o.cls = jb.JUMPER_CLASS[tier]
			o.escorts = jb.JUMPER_ESCORTS[tier]
			o.text = str(sd.text) % place
		"blockade":
			o.cordon = jb.CORDON_SIZE[tier]
			pay *= jb.BLOCKADE_RISK
			o.text = str(sd.text) % place
		"convoy":
			o.n = jb.CONVOY_SHIPS[tier]
			o.need = jb.CONVOY_NEED[tier]
			o.waves = jb.CONVOY_WAVES[tier]
			o.text = str(sd.text) % [int(o.n), place, int(o.need)]
	reward.credits = g.pay.tidy(pay)
	o.reward = reward
	return o

## The faction a story job hurts ("" for the pirates).
func rival(o: Dictionary) -> String:
	var f := str(o.get("foe", ""))
	return f if g.factions.is_ai(f) else ""

## The card line under the title: whose story and what they said.
func card_desc(o: Dictionary) -> String:
	var who: String = g.people.name_of(str(o.who)) if g.get("people") != null else str(o.who)
	return "%s  ·  %s: \"%s\"" % [str(o.get("cname", "Story")), who, str(o.get("brief", ""))]

# ------------------------------------------------------------------ flow

## economy.accept: taking one finale branch takes the other off the board.
func on_accept(o: Dictionary):
	if not is_story(o) or not o.has("branch"):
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
	r.step = int(r.step) + 1
	if not o.has("branch"):
		if not g.smoke:
			g.notify("%s: step %d done. %s" % [str(d.name), int(r.step), "Next one on the board." if int(r.step) < steps(k).size() or not d.has("flagship") else "The fleets are gathering: see Contracts"], COL)
		return out
	var b: Dictionary = d.finale[int(o.branch)]
	r.branch = int(o.branch)
	r.closed = true
	out = apply(k, b, o, hurt)
	return out

## Apply one finale branch's outcome. Returns what changed.
func apply(k: String, b: Dictionary, o: Dictionary, hurt: String) -> Dictionary:
	var d := def(k)
	var why := str(d.name)
	var si: int = g.influence.mission_si(o)
	var out := {"stand": {}, "trust": {}, "stock": []}
	for n in range(int(b.get("push", 0))):
		g.influence.push(str(o.get("faction", "")), hurt, si, int(o.get("tier", 0)), why)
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
	if g.get("news") != null:
		g.news.report("you", str(b.news), [si], {"mine": true, "who": str(d.who), "hist": d.has("flagship")})
	st().flags[str(b.flag)] = true
	if not g.smoke:
		g.notify("%s: %s" % [why, str(b.result)], COL)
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
			line = str(d.finale[int(r.branch)].result) if int(r.branch) >= 0 else "Closed"
		elif bool(r.opened):
			var n := steps(k).size()
			line = ("Step %d of %d on the board" % [int(r.step) + 1, n + 1]) if int(r.step) < n else ("Finale in Contracts: board the %s" % str(d.flagship.ship) if d.has("flagship") else "Finale on the board: choose a side")
		else:
			line = lock_text(k)
		out.append({"key": k, "name": str(d.name), "who": str(d.who), "open": is_open(k), "closed": bool(r.closed), "line": line, "pitch": str(d.pitch)})
	return out
