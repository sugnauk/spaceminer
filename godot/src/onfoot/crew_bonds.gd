extends RefCounted
## How at home your crew are, and the stories they tell you once they trust you.
## Reached as g.bonds. It keeps no store of its own: what it knows is on the
## person (onfoot/crew.gd list()).
##
## The bar has four steps (NAMES). Flying together, finishing jobs with them
## aboard and coming back for their pod fill it as far as Trusted; only their
## story makes them Family.
##   New aboard   the job they were hired for
##   Settled in   their locker stands by their bunk (stations/crew_life.gd)
##   Trusted      they want a word: a mission of their own (crew_tales.gd)
##   Family       a star more at their job than anyone can be hired with
##
## The story: wanting() is who wants a word (one at a time). They stand off by
## themselves, you walk up, and page() is what is on ui/crew_talk.gd: yes, tell
## me more, or not today. Yes (take()) makes an ordinary contract with `mate`
## (their id) and `mate_step` on it, as careers/runs.gd does with `run`: on foot
## through ground.gd's one slot, in space through jobs.gd. They come with you:
## along() is who walks beside you in a site, and they do what the step says
## (`works`: you guard them). ground.gd, economy.gd and jobs.gd say how it ended
## (on_ground(), on_space(), put_back()). Nothing is lost by failing or calling it
## off, and nobody ever leaves by themselves.
##
## On the person: bond (points), tale {state "" | "ask" | "on" | "end" | "done",
## step, seed, at (the place of the mission), job {kind, id}, rest (crew clock
## until they bring it up again), told (you have been told they want a word),
## tried, pick (how it ended: 0 or 1)}.
##
## The hand-made people have a story of their own instead of their trade's, three
## missions long with a choice at the end (crew_tales_own.gd; what the endings
## change: crew_deeds.gd). Some of its missions are somebody to talk to on a
## station (meeting(), stations/crew_meet.gd): a contract of kind "talk".

const Tales := preload("res://src/onfoot/crew_tales.gd")
const Own := preload("res://src/onfoot/crew_tales_own.gd")
const Deeds := preload("res://src/onfoot/crew_deeds.gd")
const Gen := preload("res://src/onfoot/crew_gen.gd")

const NAMES := ["New aboard", "Settled in", "Trusted", "Family"]
const SETTLED := 60.0
const TRUSTED := 200.0
const PER_MIN := 2.0             # points for a minute flown together
const PER_JOB := 12.0            # for a job finished with them aboard
const PER_POD := 45.0            # for coming back for them
const REST := 900.0              # s of play before they ask again after "not today"
const NEXT := 240.0              # and before the next part of a story
const REACH := 4                 # jumps away a mission may be, when nothing nearer fits
const TOP := 3                   # hardest tier a story asks for (1 to 5)
const COL := Color("#ffce69")

var g
var deeds                        # what the endings changed (crew_deeds.gd)

func _init(game):
	g = game
	deeds = Deeds.new(game)
	g.bus.contract.connect(_on_contract)

# ------------------------------------------------------------------ the bar

func level(c: Dictionary) -> int:
	if str(tale(c).state) == "done":
		return 3
	var b := float(c.get("bond", 0.0))
	return 2 if b >= TRUSTED else (1 if b >= SETTLED else 0)

func name_of(c: Dictionary) -> String:
	return NAMES[level(c)]

## How much of the step after this one is filled, 0..1. The last one is their
## story: a third for being asked, two for being on it.
func part(c: Dictionary) -> float:
	var b := float(c.get("bond", 0.0))
	match level(c):
		0:
			return b / SETTLED
		1:
			return (b - SETTLED) / (TRUSTED - SETTLED)
		2:
			var n := maxf(1.0, steps(c).size())
			return clampf((float(tale(c).step) + (0.5 if str(tale(c).state) == "on" else 0.0)) / (n + 0.25), 0.0, 1.0)
	return 0.0

func add(c: Dictionary, n: float):
	var was := level(c)
	c.bond = minf(TRUSTED, float(c.get("bond", 0.0)) + n)
	var now := level(c)
	if now > was and now == 1:
		g.notify("%s has settled in. There's a locker by their bunk now" % str(c.name), COL)
	elif now > was and now == 2:
		g.notify("%s trusts you" % str(c.name), COL)

## crew.gd step(): d seconds aboard with you, under way.
func flew(c: Dictionary, d: float):
	add(c, d * PER_MIN / 60.0 * deeds.homely())

func _on_contract(e: Dictionary):
	if str(e.get("state", "")) == "done":
		job_done()

## A job is finished, whatever kind it was (economy.gd calls it for the board's).
func job_done():
	for c in g.crew.aboard():
		add(c, PER_JOB)

## What they brought aboard, on a locker (art/voxel/pipeline/crew_things.py).
func thing(c: Dictionary) -> String:
	return "vx_mate_" + (str(c.special) if c.has("special") else str(c.job))

## Stars at their job: Family have one more than anybody can be hired with.
func stars(c: Dictionary) -> int:
	return int(c.skill) + (1 if level(c) == 3 else 0) + deeds.star(c)

# ---------------------------------------------------------------- the story

func tale(c: Dictionary) -> Dictionary:
	if not c.get("tale") is Dictionary:
		c.tale = {"state": "", "step": 0, "seed": hash("%s:%d" % [str(c.name), int(c.seed)]) & 0xffffff, "at": {}, "job": {}, "rest": 0.0, "told": false, "tried": false}
	return c.tale

## Their story, {} for someone who has none (yet).
func story(c: Dictionary) -> Dictionary:
	return Own.OWN.get(str(c.special), {}) if c.has("special") else Tales.TRADE.get(str(c.job), {})

func steps(c: Dictionary) -> Array:
	return story(c).get("steps", [])

func step_def(c: Dictionary) -> Dictionary:
	var i := int(tale(c).step)
	return steps(c)[i] if i >= 0 and i < steps(c).size() else {}

func _pick(c: Dictionary, l: Array, salt: String):
	return l[posmod(hash("%s:%d" % [salt, int(tale(c).seed)]), l.size())]

## The words of a story with this person's names in them.
func fill(c: Dictionary, text: String) -> String:
	var names: Dictionary = story(c).get("names", {})
	var t := tale(c)
	var at: Dictionary = t.at
	if at.has("wi"):
		var place := str(at.get("place", ""))
		text = text.replace("{place}", place if place != "" else _world(at)).replace("{world}", _world(at)).replace("{system}", str(g.db.systems[g.db.system_of(int(at.wi))].name))
	for i in range(2):                    # a name may hold another
		for k in names:
			text = text.replace("{%s}" % k, str(_pick(c, names[k], k)))
	if text.contains("{npc}"):
		text = text.replace("{npc}", str(Own.PEOPLE[npc_of(step_def(c))].name))
	return deeds.fill(text.replace("{me}", str(c.name))) if text.contains("{") else text

## Who waits for you in a step "meet": somebody else when they are dead.
func npc_of(sd: Dictionary) -> String:
	return str(sd.npc2) if sd.has("npc2") and g.story.flag(str(sd.npc) + "_dead") else str(sd.get("npc", "marr"))

func _world(at: Dictionary) -> String:
	if at.has("site_key"):
		return g.sites.body_name(g.sites.site(str(at.site_key)))
	return str(g.db.planets[int(at.wi)].name)

func _fill_all(c: Dictionary, l: Array) -> Array:
	return l.map(func(x): return fill(c, str(x)))

## Who is on a mission of their own with you, {} for nobody.
func current() -> Dictionary:
	for c in g.crew.list():
		if str(tale(c).state) == "on":
			return c
	return {}

## Has something to say to you, sooner or later.
func has_more(c: Dictionary) -> bool:
	return not story(c).is_empty() and level(c) == 2 and str(tale(c).state) in ["", "ask", "end"]

func able(c: Dictionary) -> bool:
	return (c.pod as Dictionary).is_empty() and float(c.hurt) <= 0.0 and not g.guards.has_pilot(int(c.id))

## Who wants a word: somebody with an ending first, then one of those who have
## something to ask, unless you are in the middle of somebody's story.
func wanting() -> Dictionary:
	var first := {}
	var busy := not current().is_empty()
	for c in g.crew.list():
		if not has_more(c) or not able(c):
			continue
		if str(tale(c).state) == "end":
			return c
		if first.is_empty() and not busy and float(tale(c).rest) <= float(g.crew.st().clock):
			first = c
	return first

func wants(c: Dictionary) -> bool:
	return is_same(wanting(), c)

## crew.gd step(), now and then: say once that somebody wants a word.
func step():
	_sync()
	deeds.step()
	var on := current()
	if not on.is_empty() and str(tale(on).job.get("kind", "")) == "space" and int(tale(on).at.wi) == int(g.S.current) and not tale(on).get("said", false) and not g.scenes.in_mode():
		tale(on).said = true
		say(on, str(step_def(on).brief))      # you are there
	var c := wanting()
	if not c.is_empty() and not bool(tale(c).told):
		tale(c).told = true
		g.notify("%s wants a word, when you have a minute%s" % [str(c.name), "" if is_aboard(c) else ". They're at your base"], COL)

func is_aboard(c: Dictionary) -> bool:
	return g.crew.aboard().any(func(x): return is_same(x, c))

## You ask them about it yourself, before they bring it up again.
func recall(c: Dictionary) -> bool:
	if not has_more(c) or not able(c) or not current().is_empty():
		return false
	for x in g.crew.list():                # one at a time: whoever else was next waits
		if not is_same(x, c) and str(tale(x).state) != "end" and has_more(x):
			tale(x).rest = maxf(float(tale(x).rest), float(g.crew.st().clock) + NEXT)
	tale(c).rest = 0.0
	return true

# ----------------------------------------------------------------- the talk

## What is on the talk: {title, lines, say [{text, act, off (why not)}]}. act:
## "more", "take", "later", "thanks", "close"; said: the page you came from.
func page(c: Dictionary, said := "") -> Dictionary:
	var t := tale(c)
	var s := story(c)
	var sd := step_def(c)
	match said:
		"take":
			return {"title": str(s.name), "lines": [fill(c, str(sd.yes))], "say": [{"text": "See you there", "act": "close"}]}
		"thanks", "pick0", "pick1":
			var gift := "%s: up a star, to %d%s. %s." % [str(Gen.JOBS[c.job].name), stars(c), ", more than anybody can be hired with" if stars(c) > 3 else "", g.crew.does(str(c.job), stars(c))]
			if said == "thanks":
				return {"title": NAMES[3], "lines": _fill_all(c, [str(s.home[0])]), "gift": gift, "say": [{"text": "Welcome home", "act": "close"}]}
			var e := ending(c)
			var bye: bool = e.get("leaves", false)
			return {"title": str(s.name) if bye else NAMES[3], "lines": _fill_all(c, e.after), "gift": "" if bye else gift, "say": [{"text": "Fly safe" if bye else "Welcome home", "act": "close"}]}
	if str(t.state) == "end" and s.has("choice"):
		return {"title": str(s.name), "lines": _fill_all(c, s.end), "say": range(2).map(func(i): return {"text": str(s.choice[i].say), "act": "pick%d" % i, "does": deeds.fill(str(s.choice[i].does)), "off": deeds.lock(str(c.special), i)})}
	if str(t.state) == "end":
		return {"title": str(s.name), "lines": _fill_all(c, s.end), "say": [{"text": str(s.thanks).replace("{dish}", fill(c, "{dish}")), "act": "thanks"}]}
	var lines: Array = sd.more if said == "more" else (sd.again if bool(t.tried) else _pick(c, sd.ask, "ask"))
	var say: Array = [{"text": str(sd.take), "act": "take", "off": lock(c)}]
	if said != "more" and not bool(t.tried):
		say.append({"text": "Tell me more", "act": "more"})
	say.append({"text": "Not today", "act": "later"})
	return {"title": "Wants a word", "lines": _fill_all(c, lines), "say": say}

## You answered: do it, and say which page comes next ("" closes the talk).
func answer(c: Dictionary, act: String) -> String:
	match act:
		"more":
			return "more"
		"take":
			return "take" if take(c) else ""
		"thanks":
			finish(c)
			return "thanks"
		"pick0", "pick1":
			var i := int(act.right(1))
			if str(tale(c).state) != "end" or deeds.lock(str(c.special), i) != "":
				return ""
			tale(c).pick = i
			finish(c)
			if deeds.pick(c, i):
				g.crew.dismiss(int(c.id))
			return act
		"later":
			tale(c).rest = float(g.crew.st().clock) + REST
	return ""

## Why you can't say yes now ("" when you can).
func lock(c: Dictionary) -> String:
	var sd := step_def(c)
	if not current().is_empty():
		return "You're helping %s first" % str(current().name)
	if sd.has("sys") and system_of(sd) < 0:
		return "Nobody will clear you for that system yet"
	if str(sd.get("way", "")) == "pit" and g.dens.hostile(g.pit.DEN):
		return "The Evening Set won't have you aboard the Last Call"
	if in_space(sd):
		if g.S.contracts.active.size() >= g.jobs.MAX_ACTIVE:
			return "You already have %d space missions" % g.jobs.MAX_ACTIVE
	elif not g.ground.active().is_empty():
		return "Finish your on-foot contract first"
	return ""

## Is this step one of jobs.gd's contracts, rather than ground.gd's?
func in_space(sd: Dictionary) -> bool:
	return str(sd.at) in ["space", "meet"]

## The star system a step is tied to, -1 while you can't go there.
func system_of(sd: Dictionary) -> int:
	for si in range(g.db.systems.size()):
		if str(g.db.systems[si].key) == str(sd.sys):
			return si if not _worlds(si).is_empty() else -1
	return -1

## How a story with a choice ended.
func ending(c: Dictionary) -> Dictionary:
	return story(c).choice[clampi(int(tale(c).get("pick", 0)), 0, 1)] if story(c).has("choice") else {}

func tier(c: Dictionary) -> int:
	var t := clampi(g.ground.top_tier(), 1, TOP)
	while t > 1 and g.ground.tier_lock({"tier": t}) != "":
		t -= 1
	return t

## You go together: find the place and make the contract.
func take(c: Dictionary) -> bool:
	if lock(c) != "" or step_def(c).is_empty():
		return false
	var t := tale(c)
	var sd := step_def(c)
	t.at = find_place(c, sd)
	if (t.at as Dictionary).is_empty():
		g.notify("There is nowhere near here to do that. Ask again somewhere else", COL)
		return false
	t.state = "on"
	t.said = false
	if in_space(sd):
		var o := make_space(c, sd)
		t.job = {"kind": "space", "id": int(o.id)}
		g.S.contracts.active.append(o)
		g.jobs.record(o, "taken")
		g.jobs.on_accept(o)
	else:
		var m := make_ground(c, sd)
		t.job = {"kind": "ground", "id": str(m.id)}
		g.ground.st().active = m
		g.ground.armed = true
		g.ground._log(m, "taken")
	g.notify("%s: it's in your contracts" % str(story(c).name), COL)
	return true

## Call it off. They are not hurt by it, and bring it up again in a while.
func drop(c: Dictionary):
	var j: Dictionary = tale(c).job
	if j.is_empty():
		_back(c)
	elif str(j.kind) == "ground":
		g.ground.abandon()
	else:
		g.economy.abandon(int(j.id))

func _back(c: Dictionary):
	var t := tale(c)
	t.merge({"state": "ask", "job": {}, "at": {}, "tried": true, "rest": float(g.crew.st().clock) + NEXT}, true)

# -------------------------------------------------------------- the mission

func _worlds(si: int) -> Array:
	return range(g.db.planets.size()).filter(func(i): return g.db.system_of(i) == si and g.jobs.world_ok(i) and g.progress.planet_open(i))

func _sites(sd: Dictionary, si: int) -> Array:
	var city := str(sd.at) == "city"
	var kinds: Array = ["city"] if city else sd.at
	var out: Array = []
	for x in g.sites.sites_in_system(si):
		if not kinds.has(str(x.kind)) or x.get("story", false) or not g.progress.planet_open(g.sites.planet_of(x)):
			continue
		if (city or str(x.get("foe", "")) != "") and (str(sd.type) != "hunt" or _beast(x) != ""):
			out.append(x)
	var there := out.filter(func(x): return str(x.body) == str(sd.get("body", "")))
	return out if there.is_empty() else there

func _beast(site: Dictionary) -> String:
	return str(g.ground.Hunting.HUNTERS.get(g.ground.Hunting.Biomes.key_of(site), [""])[0])

## Somewhere the mission fits, in this system or as few jumps away as can be.
func find_place(c: Dictionary, sd: Dictionary) -> Dictionary:
	var here: int = g.db.system_of(int(g.S.current))
	var by: Array = []
	if str(sd.at) == "meet":
		var wi: int = g.universe.station_planet(system_of(sd))
		return {"wi": wi, "place": station_name(wi)}
	if str(sd.get("way", "")) == "pit":
		return {"wi": int(g.dens.one(g.pit.DEN).wi)}
	for si in range(g.db.systems.size()):
		if sd.has("sys"):
			if si == system_of(sd):
				by = [[1, si]]
			continue
		var n := 0 if si == here else int(g.galaxy.route(here, si, false).size()) - 1
		if n >= 0 and (si == here or n > 0) and n <= REACH:
			by.append([n, si])
	by.sort()
	for near in [1, 2, 3, REACH]:
		var spots: Array = []
		for e in by:
			if int(e[0]) > near:
				continue
			if str(sd.at) in ["orbit", "space"]:
				var ws := _worlds(int(e[1]))
				var wet := ws.filter(func(wi): return g.life.water_of(wi) == str(sd.get("water", "")))
				for wi in ws if wet.is_empty() else wet:
					spots.append({"wi": wi})
			else:
				for x in _sites(sd, int(e[1])):
					spots.append({"wi": g.sites.planet_of(x), "site_key": str(x.key), "place": str(x.name)})
		if not spots.is_empty():
			var out: Dictionary = _pick(c, spots, "at")
			if sd.has("place"):
				out.place = ""
				out.place = fill(c, str(_pick(c, sd.place, "place")))
			return out
	return {}

func _title(c: Dictionary, sd: Dictionary) -> String:
	return "%s: %s" % [str(story(c).name), fill(c, str(sd.name))]

func make_ground(c: Dictionary, sd: Dictionary) -> Dictionary:
	var t := tale(c)
	var at: Dictionary = t.at
	var gr = g.ground
	var ty := str(sd.type)
	var ti := tier(c)
	gr.st().seq = int(gr.st().seq) + 1
	var m := {"id": "g%d" % int(gr.st().seq), "type": ty, "illegal": false, "foe": str(sd.foe), "tier": ti, "wi": int(at.wi), "site": str(at.place),
		"seed": hash("mate:%d:%d" % [int(t.seed), int(gr.st().seq)]) & 0x7fffffff, "mate": int(c.id), "mate_step": int(t.step), "name": _title(c, sd), "desc": fill(c, str(sd.text))}
	if at.has("site_key"):
		var s: Dictionary = g.sites.site(str(at.site_key))
		m.merge({"site_key": str(s.key), "reward": gr.surface_pay(ti, float(gr.SURFACE_TYPES[ty].pay))})
		if str(m.foe) == "":
			m.foe = str(s.foe)
		if ty == "hunt":
			m.hunt = {"mode": "alpha", "kind": _beast(s), "name": fill(c, str(sd.alpha))}
	else:
		m.reward = g.pay.tidy(minf(gr.MAX_PAY, gr.pay_for(ti) * float((gr.TYPES if gr.TYPES.has(ty) else gr.DEEP_TYPES)[ty].pay)))
	for f in ["boss", "who"]:
		if sd.has(f):
			m[f] = fill(c, str(sd[f]))
	for f in ["theme", "night", "sv", "wild", "scene", "item", "wake", "clock", "carry", "words", "with", "buyers"]:
		if sd.has(f):
			m[f] = sd[f]
	gr.extras(m)
	for f in ["dil", "mtwist"]:            # it has enough going on
		m.erase(f)
	return m

func make_space(c: Dictionary, sd: Dictionary) -> Dictionary:
	var t := tale(c)
	var jb = g.jobs
	var kind := str(sd.type)
	var ti: int = clampi(tier(c) - 1, 0, jb.TOP)
	var wi := int(t.at.wi)
	var cs: Dictionary = g.S.contracts
	var o := {"id": int(cs.get("next", 1)), "faction": "", "kind": kind, "res": -1, "n": 0, "planet": wi, "sector": -1, "key": "", "tier": ti}
	cs.next = int(o.id) + 1
	var top := mini(int(g.S.unlocked), g.db.planets.size()) - 1
	var reward := {"credits": 0.0, "items": {}, "rep": 0.0}
	if kind == "salvage" and sd.get("sweep", false):
		o.sweep = 0
	if kind != "talk":
		jb.make(o, reward, top)
	if kind == "rounds":
		o.model = str(sd.model)
	o.merge({"faction": "", "tier": ti, "planet": wi, "site": jb.rim_pos(wi) if kind != "talk" else Vector2.ZERO, "foe": g.conflicts.PIRATES, "mate": int(c.id), "mate_step": int(t.step), "who": str(c.name), "brief": fill(c, str(sd.brief)),
		"cname": _title(c, sd)}, true)
	reward.items = {}
	reward.rep = 0.0
	reward.erase("blueprint")
	reward.credits = g.pay.tidy(g.pay.job_pay(ti, float(jb.MINUTES[kind]) * jb.travel_mult(wi)))
	o.reward = reward
	o.text = fill(c, str(sd.text)) % (jb.place_name(wi) if kind != "talk" else station_name(wi))
	if sd.has("thing"):
		o.thing = str(sd.thing)
	if sd.has("label"):
		o.label = str(sd.label)
	if kind == "talk":
		o.npc = npc_of(sd)
		o.npc_name = str(Own.PEOPLE[o.npc].name)
		o.page = 0
	if sd.has("lone"):
		o.merge({"lone": sd.lone, "n": 1, "need": 1, "cargo": ""}, true)
		o.erase("bonus")
	if kind == "shadow":
		g.mjobs.size(o, sd)
	if str(sd.get("way", "")) == "pit":
		o.site = g.dens.pos(g.pit.DEN)
		g.dens.find(g.pit.DEN, "%s has given you a course to the Last Call" % str(c.name))
	if kind == "jumpers":
		o.cls = str(sd.get("cls", jb.JUMPER_CLASS[ti]))
		o.escorts = int(sd.get("escorts", jb.JUMPER_ESCORTS[ti]))
		o.target = fill(c, str(sd.target))
		if sd.get("board", false):
			o.board = true
			o.erase("bonus")
		if sd.has("model"):
			o.model = str(sd.model)
	elif g.sjobs.mine(o):
		g.sjobs.size(o)
	return o

func station_name(wi: int) -> String:
	return str(g.db.systems[g.db.system_of(wi)].name)

# ------------------------------------------------------ somebody to talk to

## The contract of a meeting at this planet's station, {} for none.
func meeting(wi: int) -> Dictionary:
	for o in g.S.contracts.active:
		if o.has("mate") and str(o.kind) == "talk" and int(o.planet) == wi and not _of(o).is_empty():
			return o
	return {}

## What they say, a page at a time, as page() has it.
func meet_page(o: Dictionary) -> Dictionary:
	var c := _of(o)
	var l := _pages(o)
	if l.is_empty():
		return {}
	var p: Dictionary = l[clampi(int(o.get("page", 0)), 0, l.size() - 1)]
	return {"title": str(o.get("npc_name", "")), "lines": p.lines if c.is_empty() else _fill_all(c, p.lines), "say": (p.say as Array).map(func(x): return {"text": str(x), "act": "on"})}

## You answered. "" when that was the last of it.
func meet_answer(o: Dictionary, act: String) -> String:
	if act != "on":
		return ""
	o.page = int(o.get("page", 0)) + 1
	if int(o.page) < _pages(o).size():
		return "on"
	if not o.has("pages"):
		g.economy.complete(o)
	return ""

## A scene can bring its own pages (stations/supper.gd): then nothing is done here
## when they are through.
func _pages(o: Dictionary) -> Array:
	return o.pages if o.has("pages") else step_def(_of(o)).get("talk", [])

## Are you asked to supper at this base? Then its guns leave you alone.
func guest(den: String) -> bool:
	return den == "kitchens" and str(g.ground.active().get("scene", "")) == "supper"

func _of(d: Dictionary) -> Dictionary:
	var c: Dictionary = g.crew.by_id(int(d.get("mate", -1)))
	return c if not c.is_empty() and str(tale(c).state) == "on" and int(tale(c).step) == int(d.get("mate_step", -1)) else {}

func say(c: Dictionary, text: String):
	g.comms.say(str(c.name), "At your side", fill(c, text), COL)

## A site has opened: who of your crew walks in with you. It is their mission.
func along(m: Dictionary) -> Array:
	var c := _of(m) if m.has("mate") else {}
	return [] if c.is_empty() or not (c.pod as Dictionary).is_empty() else [c]

## The same for a ship that somebody's story has you board (boarding.gd).
func ship_of(job: int) -> Dictionary:
	for o in g.S.contracts.active:
		if int(o.id) == job and o.has("mate"):
			return {"mate": int(o.mate), "mate_step": int(o.mate_step)}
	return {}

## What they carry, by the job they have aboard.
const GUNS := {"pilot": "smg", "gunner": "rifle", "engineer": "shotgun", "medic": "pistol", "cook": "shotgun", "navigator": "pistol", "trader": "smg"}

## Somebody of yours as a site keeps the people on your side (derelict.gd allies).
func ally(c: Dictionary, p: Vector2, slot: int) -> Dictionary:
	var hp := 90.0 + 30.0 * int(c.rank)
	return {"name": str(c.name), "mate": c, "p": p, "hp": hp, "max_hp": hp, "face": -PI * 0.5, "walk": 0.0, "moving": false, "cool": 0.6, "to": p, "down": false, "slot": slot,
		"join": true, "gun": str(GUNS.get(str(c.job), "rifle")), "hit": 1.0 + 0.2 * stars(c) + (0.4 if str(c.job) == "gunner" else 0.0)}

## You are through the door together (derelict.gd, surface.gd).
func arrived(m: Dictionary):
	var c := _of(m)
	if not c.is_empty() and not m.get("ship", false):
		say(c, str(step_def(c).brief))

func on_ground(m: Dictionary, done: bool):
	_ended(_of(m), done)

func on_space(o: Dictionary, done: bool):
	_ended(_of(o), done)

## Abandoned.
func put_back(d: Dictionary):
	var c := _of(d)
	if not c.is_empty():
		_back(c)

func _ended(c: Dictionary, done: bool):
	if c.is_empty():
		return
	var sd := step_def(c)
	say(c, str(sd.won if done else sd.lost))
	if not done:
		_back(c)
		return
	var t := tale(c)
	var n := int(t.step) + 1
	t.merge({"job": {}, "step": n, "told": false, "tried": false, "state": "end" if n >= steps(c).size() else "", "rest": float(g.crew.st().clock) + (0.0 if n >= steps(c).size() else NEXT)}, true)

## Their mission went some other way (an old save, a cleared slot).
func _sync():
	var c := current()
	if c.is_empty():
		return
	var j: Dictionary = tale(c).job
	if j.is_empty() or (str(j.kind) == "ground" and str(g.ground.active().get("id", "")) != str(j.id)) \
			or (str(j.kind) == "space" and not g.S.contracts.active.any(func(o): return int(o.id) == int(j.id))):
		_back(c)

func finish(c: Dictionary):
	tale(c).state = "done"
	g.notify("%s is family now" % str(c.name), COL)
	g.audio.play("discover", Vector2.ZERO)

## What Family say besides their usual lines (crew.gd line()).
func home_lines(c: Dictionary) -> Array:
	return _fill_all(c, ending(c).home if story(c).has("choice") else story(c).get("home", [])) if level(c) == 3 else []

## Where their own mission stands, for their card ("" with none).
func now_text(c: Dictionary) -> String:
	var t := tale(c)
	if str(t.state) != "on":
		return ""
	var sd := step_def(c)
	var x := fill(c, str(sd.text))
	return x % (station_name(int(t.at.wi)) if str(sd.at) == "meet" else str(g.jobs.place_name(int(t.at.wi)))) if in_space(sd) else x
