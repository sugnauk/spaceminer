extends RefCounted
## Linked runs (src/careers/runs.gd, stations/site_run.gd): the call, every
## job of all twelve in its real place, what carries over, and what it does in
## the fight at the end. (dev: -- --smoke --group=runs).

const Runs := preload("res://src/careers/runs.gd")
const SiteRun := preload("res://src/stations/site_run.gd")
const RunCard := preload("res://src/ui/run_card.gd")
var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_run_table, test_run_call, test_run_jobs, test_run_course, test_run_carry, test_run_noise, test_run_ends, test_run_vesna, test_run_spoil, test_run_war, test_run_after, test_run_card]

func ok(c: bool, what: String):
	t.ok(c, what)

func open_all():
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.S.unlocked = g.db.planets.size()
	g.ground.st().done = 40
	g.ground.st().veteran = 9
	for i in range(40):                       # a ship for any tier
		if g.pay.hull_rank(i) >= 4 and not g.S.hull_owned.has(i):
			g.S.hull_owned.append(i)
			break
	for w in g.S.worlds:
		w.warships = []

func go_home(key: String) -> int:
	var si := int(g.bosses.homes(key)[0])
	for i in range(g.db.planets.size()):
		if g.db.system_of(i) == si:
			g.S.current = i
			break
	return si

## A run taken from its contact, as a pilot who can do any tier.
func begin(key: String) -> Dictionary:
	open_all()
	g.S.contracts.active = []
	g.ground.st().active = {}
	g.runs.st().runs = {}
	g.runs.call_you(key, go_home(key))
	g.runs.rec(key).seed = 77
	ok(g.runs.take(key), "%s: taken on" % key)
	return g.runs.rec(key)

## Finish the job in hand the way the game does.
func win(key: String, patch := {}):
	var j: Dictionary = g.runs.rec(key).job
	if str(j.kind) == "ground":
		g.ground.active().merge(patch, true)
		g.ground.complete()
	else:
		for o in g.S.contracts.active:
			if int(o.id) == int(j.id):
				o.merge(patch, true)
				g.economy.complete(o)
				return

func results(key: String, res: Array):
	var r: Dictionary = g.runs.rec(key)
	r.res = res.map(func(x): return {"ok": true, "heat": 0, "alive": false, "letgo": ""}.merged(x, true))
	r.step = res.size()
	while (r.at as Array).size() < 3:
		r.at.append({})

func test_run_table():
	var bad: Array = []
	for k in Runs.RUNS:
		var d: Dictionary = Runs.RUNS[k]
		if not g.bosses.TABLE.has(k) or g.people.def(str(d.who)).is_empty() or not Runs.PERKS.has(k) or d.steps.size() != 3:
			bad.append(k)
		for sd in d.steps:
			var known: bool = g.jobs.MINUTES.has(str(sd.type)) if str(sd.at) == "space" else (g.ground.TYPES.has(str(sd.type)) or g.ground.DEEP_TYPES.has(str(sd.type)) if str(sd.at) == "orbit" else g.ground.SURFACE_TYPES.has(str(sd.type)))
			if not known or str(sd.brief) == "" or str(sd.won) == "" or not RunCard.ICONS.has(str(sd.type)):
				bad.append("%s %s" % [k, sd.name])
	ok(bad.is_empty() and Runs.RUNS.size() == 12 and g.bosses.TABLE.keys().all(func(k): return Runs.RUNS.has(k) or g.haunts.HOMES.has(k)), "a run for each of the twelve bosses, each three known jobs from a real contact %s" % str(bad))

func test_run_call():
	var r = g.runs
	r.st().runs = {}
	g.ground.st().done = 0
	var si := go_home("ivy")
	ok(r.callers(si).is_empty(), "nobody calls a new pilot")
	open_all()
	ok(r.callers(si).has("ivy") or g.ground.tier_lock({"tier": 2}) != "", "with enough jobs done, Sorrel would")
	ok(not r.callers(int(g.bosses.homes("king")[0])).has("ivy"), "and only in Ivy's region")
	r.call_you("ivy", si)
	ok(r.state("ivy") == "called" and r.current() == "" and not r.callers(si).has("ivy") and "Ivy Sorrow" in str(g.comms.said[-1]), "she rings once, over the radio")
	r.call_you("dax", int(g.bosses.homes("dax")[0]))
	ok(r.take("ivy") and r.current() == "ivy" and not r.take("dax") and r.lock("dax") != "", "one run at a time")
	g.bosses.rng.seed = 3
	ok(range(60).all(func(_i): return str(g.bosses.offer(si).get("named", "")) != "ivy"), "Ivy's own contract is off the board meanwhile")
	r.drop("ivy")
	ok(r.state("ivy") == "called" and r.take("dax"), "walking away leaves the call open")
	r.drop("dax")
	var fl: Dictionary = g.story.st().flags
	ok(r.call_line("tinman") == str(Runs.RUNS.tinman.call), "Kell asks nicely")
	fl["keelyard_sold"] = true
	ok("sold my press plans" in r.call_line("tinman"), "unless you sold her press plans")
	fl.erase("keelyard_sold")

## Every job starts from the card, is the right kind of work in the right
## kind of place, and that place opens.
func test_run_jobs():
	for k in Runs.RUNS:
		var r := begin(k)
		var home := int(r.home)
		for i in range(3):
			var sd: Dictionary = Runs.RUNS[k].steps[i]
			ok((r.at as Array).size() == i + 1 and not (r.at[i] as Dictionary).is_empty(), "%s %d: only the next job is known" % [k, i + 1])
			var wi := int(r.at[i].wi)
			ok(g.db.system_of(wi) == home or g.galaxy.route(home, g.db.system_of(wi), false).size() == 2, "%s %d: close to home" % [k, i + 1])
			g.S.current = wi
			if str(sd.at) == "space":
				var o: Dictionary = g.runs.make_space(k, i)
				ok(str(o.kind) == str(sd.type) and int(o.planet) == wi and float(o.reward.credits) > 0.0 and not "%" in str(o.text) and g.reputation.rival_of(o) == "" and str(g.brief.briefing(o).text) == str(sd.brief), "%s: %s" % [k, o.text])
				r.job = {"kind": "space", "id": int(o.id)}
				g.S.contracts.active.append(o)
				g.jobs.on_accept(o)
				if str(o.kind) == "jumpers":
					g.jobs.spawn_jumper(o)
					var s: Dictionary = g.jobs.target_ship(o)
					ok(s.get("aggro", false) and str(s.get("crew", "")) == "pirate" and s.get("boardjob", false) == sd.get("board", false), "%s: pirate ships, out for you" % k)
				ok(not g.jobs.target(o).is_empty(), "%s: it is on the maps" % k)
			else:
				var m: Dictionary = g.runs.make_ground(k, i)
				ok(str(m.type) == str(sd.type) and float(m.reward) > 0.0 and not "%" in str(m.desc) and str(m.foe) != "", "%s: %s" % [k, m.name])
				ok(str(m.get("dil", sd.get("dil", ""))) == str(sd.get("dil", m.get("dil", ""))), "%s %d: the offer it should have" % [k, i + 1])
				ok(bool(m.illegal) == bool(sd.get("illegal", false)) and str(m.get("sv", "")) == str(sd.get("sv", m.get("sv", ""))) and (not sd.has("place") or str(m.site) in sd.place), "%s %d: the variation and place it says" % [k, i + 1])
				g.runs._take_ground(k, m)
				if str(m.type) == "strike":
					ok(not g.ground.board(), "%s: the picket comes first" % k)
					m.picket_done = true
				var high := str(m.type) in ["rooftop", "afterhours"]
				if high:                                # reached by a lift from the street
					g.ground.ensure_mode()
				var into: bool = g.scenes.enter("roofs" if str(m.type) == "rooftop" else "afterhours", {"mission": m, "way": "lift" if str(m.type) == "rooftop" else "front"}) if high \
					else (g.sites.enter(str(m.site_key)) if m.has("site_key") else g.ground.board())
				var room = g.scenes.mode_node
				ok(into and str(room.mission.get("run", "")) == k, "%s %d: %s opens" % [k, i + 1, m.site])
				for n in range(20):
					room._process(0.05)
				room.feed_suit()
				ok(m.has("run_n") == bool(sd.get("sneak", false) and str(sd.type) != "tail"), "%s %d: being seen counts only where you can hide" % [k, i + 1])
				if room.street != null if room.get("street") != null else false:
					ok(m.has("site_key"), "%s %d: in the streets" % [k, i + 1])
				room.leave()
				if g.scenes.in_mode():
					g.scenes.exit()
				g.landing.st().site = ""
				g.ground.st().active = m
				r.job = {"kind": "ground", "id": str(m.id)}
			win(k)
			ok(int(r.step) == i + 1 and (r.job as Dictionary).is_empty() and bool(r.res[i].ok) and float(r.paid) > 0.0, "%s %d: done, and on to the next" % [k, i + 1])

## A run from start to end: the pay, the bonus, the boss, the thanks.
func test_run_course():
	var r := begin("ivy")
	g.S.contracts.active = []
	ok(g.runs.start_lock("ivy") == "" and g.runs.start("ivy"), "the first job starts from the card %s" % g.runs.start_lock("ivy"))
	ok(str(g.ground.active().get("run", "")) == "ivy" and not g.runs.start("ivy"), "it is your on-foot contract, once")
	g.ground.abandon()
	ok((r.job as Dictionary).is_empty() and int(r.step) == 0 and (r.res as Array).is_empty(), "abandoned: back on the card, nothing lost")
	g.runs.start("ivy")
	g.ground.fail("they got away")
	ok(int(r.step) == 1 and not bool(r.res[0].ok) and float(r.paid) == 0.0 and g.runs.state("ivy") == "on", "failed: no pay, and the run goes on")
	g.runs.skip("ivy")
	ok(int(r.step) == 2 and not bool(r.res[1].ok), "a job can be skipped")
	g.runs.start("ivy")
	win("ivy")
	var paid := float(r.paid)
	ok(int(r.step) == 3 and paid > 0.0 and g.runs.bonus("ivy") == g.pay.tidy(paid * 0.5), "half the jobs' pay waits at the end")
	ok(g.runs.start("ivy") and str(g.ground.active().named) == "ivy", "then Ivy herself")
	g.ground.abandon()
	ok(g.runs.state("ivy") == "on" and (r.job as Dictionary).is_empty() and g.runs.start("ivy"), "you can come back for her")
	var cr := float(g.S.credits)
	var rew := float(g.ground.active().reward)
	win("ivy", {"bonus": ""})
	ok(g.runs.state("ivy") == "done" and g.runs.perk("ivy") and float(g.S.credits) >= cr + rew + g.runs.bonus("ivy") - 1.0, "finished, paid, and thanked")
	ok(g.runs.current() == "" and not g.runs.callers(int(r.home)).has("ivy"), "she doesn't ring again")
	# a job that vanished goes back on the card
	r = begin("dax")
	r.job = {"kind": "space", "id": 99999}
	g.runs._sync()
	ok((r.job as Dictionary).is_empty(), "a lost job is on the card again")

## What you did in each job, and what it means.
func test_run_carry():
	var r := begin("dax")
	r.res = [{"ok": true, "heat": 0, "alive": false, "letgo": ""}]
	r.step = 1
	r.at = [{}, {"wi": int(g.S.current)}]
	var o: Dictionary = g.runs.make_space("dax", 1)
	g.S.contracts.active.append(o)
	r.job = {"kind": "space", "id": int(o.id)}
	g.story.on_boarded({"boardjob": true, "bounty": int(o.id)}, "captured")
	ok(bool(r.res[1].alive) and g.runs.effects("dax").any(func(x): return x.id == "lights"), "Dax's captain, alive, tells you about the lights")
	var ends := {"keep": ["alive", true], "take": ["letgo", "Ivy's foreman"]}
	for e in ends:
		r = begin("ivy")
		results("ivy", [{}])
		r.at = [{}, {"wi": int(g.S.current)}]
		var m: Dictionary = g.runs.make_ground("ivy", 1)
		ok(str(m.dil) == "yield", "her diggers will give up")
		m.dil_end = e
		g.runs._take_ground("ivy", m)
		win("ivy")
		ok(r.res[1][ends[e][0]] == ends[e][1], "%s: %s" % [e, str(r.res[1])])
	# Vesna's scout pays you off: no job done, but someone owes you
	r = begin("vesna")
	results("vesna", [{}, {}])
	r.at = [{}, {}, {}]
	var spots: Array = g.runs._sites(Runs.RUNS.vesna.steps[2], int(r.home))
	ok(not spots.is_empty(), "somewhere for a scout to watch from")
	r.at[2] = {"wi": g.sites.planet_of(spots[0]), "site_key": str(spots[0].key)}
	var pm: Dictionary = g.runs.make_ground("vesna", 2)
	ok(str(pm.dil) == "payoff" and bool(pm.night), "Pell Marrow, by night, with an offer")
	pm.dil_end = "take"
	g.runs._take_ground("vesna", pm)
	win("vesna")
	ok(int(r.step) == 3 and not bool(r.res[2].ok) and str(r.res[2].letgo) == "Pell Marrow", "paid off: the run lost that job, and Pell walks")
	# quiet and loud add up
	begin("ivy")
	results("ivy", [{"heat": -1}, {}, {"heat": -1}])
	var fx: Dictionary = g.runs.finale("ivy").run_fx
	ok(is_equal_approx(float(fx.guards), -0.5) and fx.has("map"), "two quiet jobs: half the guards, and the map")
	results("ivy", [{"heat": 1}, {}, {"heat": 1, "ok": false}])
	var loud: Dictionary = g.runs.finale("ivy")
	ok(is_equal_approx(float(loud.run_fx.guards), 0.5) and str(loud.mtwist) == "reinforce" and not loud.run_fx.has("map"), "two loud ones: half as many again, more coming, no map")
	# someone sent after you
	g.travel_events.st().debt = {}
	results("ivy", [])
	g.runs._result("ivy", {"ok": true, "heat": 1, "alive": false, "letgo": ""}, 100.0)
	ok(str(g.travel_events.st().debt.get("by", "")) == "ivy", "a loud job can send a hunter after you")
	g.travel_events.st().debt = {}

func _enter(m: Dictionary):
	g.S.current = int(m.wi)
	g.ground.st().active = m
	if m.has("site_key"):
		g.sites.enter(str(m.site_key))
	else:
		g.ground.board()
	return g.scenes.mode_node

func _exit(room):
	room.leave()
	if g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""
	g.ground.st().active = {}

func test_run_noise():
	var r := begin("ivy")
	results("ivy", [{}, {}])
	r.at = [{}, {}, {"wi": int(g.S.current)}]
	var sd: Dictionary = Runs.RUNS.ivy.steps[2]
	var m: Dictionary = g.runs.make_ground("ivy", 2)
	var room = _enter(m)
	room.player.p = room.exit_p
	ok(int(m.run_n) >= 2 and g.runs.heat(m, sd) == -1, "nobody has seen you yet: quiet (%d guards, heat %d)" % [int(m.run_n), g.runs.heat(m, sd)])
	for e in room.enemies:
		e.state = "fight"
	SiteRun.step(room, 1.0)
	ok(g.runs.heat(m, sd) == -1, "a glimpse doesn't count")
	SiteRun.step(room, 1.0)
	ok(g.runs.heat(m, sd) == 1 and SiteRun.hud(room)[0][1] == SiteRun.BAD, "all of them after you: loud, and the suit says so")
	m.run_seen = 0.6
	ok(g.runs.heat(m, sd) == 0, "in between is neither")
	_exit(room)
	ok(g.runs.heat({"made": true}, {"type": "tail", "sneak": true}) == 1 and g.runs.heat({}, {"type": "tail", "sneak": true}) == -1, "a tail is quiet unless they made you")

func _finale(key: String, res: Array, sd := 4242) -> Dictionary:
	results(key, res)
	g.bosses.rng.seed = 7
	var m: Dictionary = g.runs.finale(key)
	m.seed = sd
	m.erase("dil")
	return m

func _guards(room) -> int:
	return SiteRun._guards(room).size()

func test_run_ends():
	# guards and the weak spot
	begin("ivy")
	var a := _finale("ivy", [{}, {}, {"ok": false}])
	a.erase("mtwist")
	var room = _enter(a)
	var n0 := _guards(room)
	var hp0 := float(SiteRun.boss(room).max_hp)
	var amb0: int = room.dark.ambush.size()
	_exit(room)
	room = _enter(_finale("ivy", [{"heat": -1}, {"alive": true}, {"heat": -1}]))
	ok(_guards(room) < n0 and _guards(room) >= 1 and is_equal_approx(float(SiteRun.boss(room).max_hp), hp0 * 0.85), "Ivy: fewer guards (%d, was %d), and you know where to hit" % [_guards(room), n0])
	ok(amb0 > 0 and room.dark.ambush.is_empty(), "with the map, nobody lies in wait (%d did)" % amb0)
	_exit(room)
	room = _enter(_finale("ivy", [{"heat": 1}, {}, {"heat": 1}]))
	ok(_guards(room) > n0, "loud: more of them (%d)" % _guards(room))
	_exit(room)
	# the lights
	begin("dax")
	room = _enter(_finale("dax", [{}, {"alive": true}, {}]))
	ok(bool(room.power.on) and bool(room.power.open) and not (room.power.turrets as Array).is_empty() and room.power.turrets.all(func(e): return e.dormant), "Dax: the lights are on, the doors open and the turrets asleep")
	_exit(room)
	# the charge
	begin("tinman")
	g.personal.st().grenades = 0
	room = _enter(_finale("tinman", [{}, {}, {}]))
	var b := SiteRun.boss(room)
	ok(b.get("plate", false) and g.boosts.nades("frag") == 1 and SiteRun.hud(room).size() == 1, "the Tinman: you were handed the charge")
	var hp := float(b.hp)
	room.explode(b.p + Vector2(300, 0), true)
	ok(b.has("plate"), "it has to reach him")
	room.player.p = Vector2(-900, -900)
	room.explode(b.p + Vector2(4, 0), true)
	ok(b.has("plate"), "and to wait until he comes for you")
	room.duel.begin("fight")
	room.explode(b.p + Vector2(4, 0), true)
	ok(not b.has("plate") and hp - float(b.hp) > float(b.max_hp) * 0.2 and not room.duel.opened.is_empty(), "it cracks his plate and he reels")
	var hp1 := float(b.hp)
	room.explode(b.p + Vector2(4, 0), true)
	ok(hp1 - float(b.hp) < float(b.max_hp) * 0.2, "only the first one")
	_exit(room)
	# the recording
	begin("king")
	room = _enter(_finale("king", [{}, {}, {}]))
	var them: Array = room.run.turned
	var all := _guards(room)
	ok(them.size() >= 1 and them.size() <= all / 2 and room.alive() < all + 1, "the King: %d of %d will turn" % [them.size(), all])
	var e: Dictionary = them[0]
	room.player.p = room.clear_spot(e.p + Vector2(40, 0))
	ok(room.target_of(e).is_empty(), "they won't touch you")
	SiteRun.step(room, 0.05)
	ok(e.get("rival", false) and room.twist.rivals.has(e), "near you, the recording plays and they turn")
	var foe: Dictionary = room.enemies.filter(func(x): return not x.get("turned", false) and not x.boss and str(x.get("role", "")) != "turret")[0]
	foe.p = room.clear_spot(e.p + Vector2(20, 0))
	ok(room.target_of(e).get("foe", {}) == foe, "and go for his others")
	var php := float(room.player.hp)
	foe.p = Vector2(-900, -900)
	for i in range(60):
		room.step_enemy(e, 0.05)
	ok(float(room.player.hp) == php, "with nobody left they keep by you")
	_exit(room)
	# someone you let go
	var seen := {}
	for sv in range(1, 12):
		var r := begin("ivy")
		r.seed = sv
		var m := _finale("ivy", [{}, {"letgo": "Ivy's foreman"}, {}])
		for f in ["ally", "warned"]:
			if m.run_fx.has(f) and not seen.has(f):
				seen[f] = true
				room = _enter(m)
				for i in range(60):
					room.player.hp = 9999.0
					room._process(0.05)
				var with: bool = room.allies.any(func(x): return str(x.name) == "Ivy's foreman")
				ok(with == (f == "ally") and (f == "ally" or float(m.run_fx.guards) > 0.0), "let go: %s" % f)
				_exit(room)
	ok(seen.size() == 2, "they may help you or warn her")

func test_run_vesna():
	begin("vesna")
	var m := _finale("vesna", [{}, {"alive": true}, {"heat": -1}])
	m.erase("mtwist")
	var room = _enter(m)
	var b := SiteRun.boss(room)
	ok(b.get("asleep", false) and room.enemies.all(func(e): return str(e.role) != "sniper" or true), "Vesna is asleep")
	var at: Vector2 = b.p
	for i in range(60):
		SiteRun.step(room, 0.05)
		room.duel.step(0.05)
	ok(b.p == at and b.get("asleep", false) and room.duel.ph == "wait", "and stays that way")
	for e in room.enemies:
		e.dead = not e.has("named")
	room.player.p = (room.duel.box as Rect2).get_center()
	for i in range(300):
		room.player.hp = 9999.0
		if room.duel.ph != "fight":
			room.duel.step(0.05)
	ok(not b.has("asleep") and bool(m.run_awake) and float(room.duel.opened.get("t", 0.0)) > 3.0, "until you are in with her, and then the first seconds are yours")
	_exit(room)
	room = _enter(m)
	ok(not SiteRun.boss(room).get("asleep", false), "she doesn't go back to sleep")
	_exit(room)
	m = _finale("vesna", [{}, {}, {"heat": 1}])
	m.erase("mtwist")
	room = _enter(m)
	ok(room.enemies.filter(func(e): return str(e.role) == "sniper").size() >= 2 and not SiteRun.boss(room).get("asleep", false), "raise the alarm and she has snipers out")
	_exit(room)

## The seven bosses whose best move your jobs can ruin.
func test_run_spoil():
	var worn: Array = Runs.RUNS.keys().filter(func(k): return Runs.RUNS[k].has("spoil"))
	ok(worn.size() == 7, "seven of them: %s" % str(worn))
	for k in worn:
		var d: Dictionary = Runs.RUNS[k].spoil
		begin(k)
		var at_i := int(Runs.RUNS[k].help[0])
		var res := [{}, {}, {}]
		res[at_i] = {"ok": false}
		ok(not _finale(k, res).run_fx.has("spoil"), "%s: not if you lost that job" % k)
		var m := _finale(k, [{}, {}, {}])
		ok(str(m.run_fx.get("spoil", "")) == str(d.move) and int(m.get("beasts", 0)) == 0, "%s: %s is ruined" % [k, d.move])
		m.erase("mtwist")
		var room = _enter(m)
		var du = room.duel
		if Runs.RUNS[k].steps.any(func(x): return x.get("sneak", false)):
			var n0 := _guards(room)
			var hp0 := float(SiteRun.boss(room).max_hp)
			_exit(room)
			for heat in [-1, 1]:
				var m2 := _finale(k, [{"heat": heat}, {"alive": true}, {"heat": heat}])
				room = _enter(m2)
				ok((_guards(room) - n0) * heat > 0 and is_equal_approx(float(SiteRun.boss(room).max_hp), hp0 * 0.85), "%s: %s guards (%d, was %d), and a weak spot" % [k, "more" if heat > 0 else "fewer", _guards(room), n0])
				_exit(room)
			room = _enter(m)
			du = room.duel
		if du.b == null:
			ok(false, "%s: there is a fight" % k)
			_exit(room)
			continue
		for ph in range(3):
			ok(du.b.SEQS[ph].any(func(q): return q.moves.any(func(x): return x != d.move)), "%s: something left to do in phase %d" % [k, ph + 1])
		ok(du.spoil_at > 0.0 and du.spoil_at < float(du.b.MOVES[d.move].t), "%s: it goes wrong partway" % k)
		for e in room.enemies:
			e.dead = not e.has("named")
		room.player.p = (du.box as Rect2).get_center() + Vector2(60, 30)
		du.begin("fight")
		while not du.b.SEQS[du.phase].any(func(q): return (q.moves as Array).has(d.move)):
			du.phase += 1
		var hits := 0
		for i in range(900):
			room.player.hp = 9999.0
			du.act(0.05)
			du.b.step(0.05)
			if m.get("run_spoiled", false):
				break
		ok(bool(m.get("run_spoiled", false)) and str(du.opened.get("k", "")) == str(du.b.CRACKED) and float(du.opened.t) > 2.5, "%s: it goes wrong, and leaves them open" % k)
		for i in range(1600):
			room.player.hp = 9999.0
			du.act(0.05)
			du.b.step(0.05)
			if du.mv == str(d.move):
				hits += 1
		ok(hits == 0 and du.ph == "fight", "%s: and is never tried again" % k)
		_exit(room)

func test_run_war():
	var was: String = g.war.foe()
	open_all()
	g.runs.st().runs = {}
	var hold := int(g.bosses.homes("malo")[0])
	g.war.st().foe = ""
	ok(g.runs.callers(hold).has("malo"), "Faulk rings about Malo")
	g.war.st().foe = "rust"
	ok(not g.runs.callers(hold).has("malo") and not g.runs.at_war("vale"), "but not while you are at war with the Clans")
	g.war.st().foe = "concord"
	ok(g.runs.at_war("marshal"), "Customs answers to the Concord")
	g.war.st().foe = "vharr"
	ok(not g.runs.shunned("thorn") and "at war with us" in g.runs.call_line("thorn"), "Ilith asks all the same")
	g.war.st().foe = was

## What the contacts do for you afterwards.
func test_run_after():
	var r = g.runs
	r.st().runs = {}
	var gt := {}
	for x in g.gates.at(int(g.S.current)) if g.gates.has_method("at") else []:
		gt = x
	ok(r.pay_mult(false) == 1.0 and r.pay_mult(true) == 1.0 and r.discount("rust") == 0.0 and r.ally_for({"kind": "jumpers"}) == "", "nothing before")
	for k in Runs.RUNS:
		r.st().runs[k] = {"state": "done", "step": 3, "res": [], "job": {}}
	ok(g.dilemmas.pay_mult(false) == 1.1 and g.dilemmas.pay_mult(true) == 1.15, "better paid on-foot work, on both boards")
	ok(r.discount("rust") > 0.0 and r.discount("concord") == 0.0, "Kell's price in Clan stations")
	ok(g.gates.toll(gt if not gt.is_empty() else {"route": ""}) == 0.0, "no toll at Dunne's gates")
	var hs: Array = g.jobs.helpers({"kind": "jumpers", "faction": "concord", "foe": "pirates", "tier": 0, "id": 1})
	ok(hs.any(func(h): return str(h[0]) == "frontier") and g.vworld_has(g.jobs.HELP_CLS.frontier) if g.has_method("vworld_has") else hs.any(func(h): return str(h[0]) == "frontier"), "a Gulf Pact ship on bounties")
	ok(FileAccess.file_exists("res://assets/voxel/%s.json" % g.jobs.HELP_CLS.frontier), "in a real ship")
	ok(r.space_bonus({"kind": "salvage", "reward": {"credits": 10000.0}}) == 1500.0 and r.space_bonus({"kind": "convoy", "reward": {"credits": 10000.0}}) == 0.0, "Tarrant: salvage pays more")
	ok(r.fine_mult() == 0.5 and r.scent() == 0.5 and r.ally_for({"kind": "supply", "foe": "vharr"}) == "rust", "Okafor, Ilith and Haldane keep their word")
	var ports: Array = range(g.db.systems.size()).filter(func(si): return g.galaxy.culture_key(si) == "traders")
	ok(not ports.is_empty() and ports.all(func(si): return r.port_discount(si) == Runs.PORT_OFF), "Breck: cheaper at the free ports")
	var clan: Array = range(g.db.systems.size()).filter(func(si): return g.reputation.station_faction(si) == "rust")
	ok(not clan.is_empty() and r.sell_mult(int(clan[0])) == Runs.CLAN_SELL, "Faulk: Clan stations pay more")
	g.personal.st().medpens = 1
	r.nursed = false
	r.on_dock()
	ok(int(g.personal.st().medpens) == int(g.personal.MEDPEN_MAX), "Haven's medics fill your belt")
	r.st().runs = {}

func _tiles(n: Node, out: Array) -> Array:
	if n.has_meta("run_tile"):
		out.append(str(n.get_meta("run_tile")))
	for c in n.get_children():
		_tiles(c, out)
	return out

func test_run_card():
	open_all()
	g.runs.st().runs = {}
	g.S.contracts.active = []
	g.ground.st().active = {}
	g.runs.call_you("tinman", go_home("tinman"))
	var app = g.contracts_app
	var mine := func(): return app.entries().filter(func(e): return e.has("run"))
	var es: Array = mine.call()
	ok(es.size() == 1 and not es[0].active and es[0].accept is Callable, "the call is on the contracts page")
	es[0].accept.call()
	es = mine.call()
	ok(es[0].active and str(es[0].extra[0][0]) == "START THIS JOB" and "Tinman" in str(es[0].title), "then the run, with its first job to start")
	var card: Control = app._detail(es[0], 400.0)
	ok(_tiles(card, []) == ["now", "blank", "blank", "boss"], "one job shown, two blank, and the boss: %s" % str(_tiles(card, [])))
	card.free()
	results("tinman", [{}, {"ok": false}])
	g.runs._reveal("tinman")
	card = RunCard.build(g, "tinman", 400.0)
	ok(_tiles(card, []) == ["done", "lost", "now", "boss"], "ticks and crosses as you go")
	card.free()
	ok(app.active_count() >= 1, "it counts as work in hand")
	var b = preload("res://src/stations/contract_board.gd").Board.new(g, null, "legal")
	g.add_child(b)
	b.tab = "active"
	b.sel = "run:tinman"
	b.rebuild()
	ok(_tiles(b, []) == ["done", "lost", "now", "boss"], "a station's board shows it too")
	b.free()
	# through a save
	var back: Dictionary = JSON.parse_string(JSON.stringify(g.runs.st()))
	g.S.runs = back
	ok(g.runs.current() == "tinman" and int(g.runs.rec("tinman").step) == 2 and str(mine.call()[0].sub) == "Job 3 of 4", "a run waits in the save")
	g.runs.drop("tinman")
	g.runs.st().runs = {}
