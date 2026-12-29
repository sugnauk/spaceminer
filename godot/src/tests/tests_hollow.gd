extends RefCounted
## Giants fought in your own ship (galaxy/deep/, careers/deep_hunts.gd): the
## contract, the lent ship, the way in, the moves of the Moon worm, the Nebula
## leviathan, the Ring eel and the Storm cloud ray, your tries and what is left behind. dev: -- --smoke --group=hollow. How the whole fight
## goes for a careful pilot: -- --smoke --moon-bot (moon_probe.gd)

const Worm := preload("res://src/galaxy/deep/moon_worm.gd")
const Levi := preload("res://src/galaxy/deep/leviathan.gd")
const Eel := preload("res://src/galaxy/deep/ring_eel.gd")
const Cloud := preload("res://src/galaxy/deep/cloud_ray.gd")
const Naut := preload("res://src/galaxy/deep/nautilus.gd")
const Moth := preload("res://src/galaxy/deep/sun_moth.gd")
const Eater := preload("res://src/galaxy/deep/ship_eater.gd")
const Drinker := preload("res://src/galaxy/deep/moon_drinker.gd")
const Chain := preload("res://src/galaxy/deep/chain.gd")
const Ram := preload("res://src/galaxy/deep/old_ram.gd")
const Squat := preload("res://src/galaxy/deep/squatter.gd")
const DT := 1.0 / 60.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_deep_contract, test_deep_pick, test_deep_loan, test_deep_way_in, test_worm_moves, test_worm_body_flow, test_worm_wounds, test_deep_tries, test_deep_leave,
		test_levi_way_in, test_levi_moves, test_levi_flow, test_levi_wounds, test_levi_inside, test_levi_hunt,
		test_eel_chase, test_eel_moves, test_eel_flow, test_eel_wounds, test_eel_hunt, test_shoal, test_goals,
		test_storm_way_in, test_storm_moves, test_storm_flow, test_storm_wounds, test_storm_hunt,
		test_naut_way_in, test_naut_moves, test_naut_wounds, test_naut_heart, test_naut_hunt,
		test_moth_way_in, test_moth_light, test_moth_moves, test_moth_wounds, test_moth_hunt, test_flutter, test_gentle, test_gentle_company, test_gentle_killed, test_gentle_gifts,
		test_eater_way_in, test_eater_moves, test_eater_wounds, test_eater_wrecks, test_eater_hunt,
		test_drinker_way_in, test_drinker_moves, test_drinker_wounds, test_drinker_fill, test_drinker_hunt,
		test_ram_way_in, test_ram_moves, test_ram_broadside, test_ram_wrecks, test_ram_wounds, test_ram_hunt,
		test_squat_way_in, test_squat_moves, test_squat_den, test_squat_limbs, test_squat_walk, test_squat_yard, test_squat_clutch, test_squat_wounds, test_squat_hunt,
		test_chain_met, test_chain_anger, test_chain_moves, test_chain_calm, test_chain_gap, test_chain_bells, test_chain_smooth]

func ok(c: bool, what: String):
	t.ok(c, what)

func _hull(key: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == key:
			return i
	return -1

func _fresh(hull := "sparrow"):
	t.fresh()
	g.deep.auto = false
	for si in range(g.db.systems.size()):        # each lives in one place (haunts.gd), and she sends you nowhere you can't go
		g.progress.open_system(si)
	g.input_dir = Vector2.ZERO                   # (a suite before this may have left you flying)
	g.S.hull_id = _hull(hull)
	g.rebuild_all()
	g.ship.compute()
	g.S.flag_hp = g.combat.flag_max()

## In the hollow with the worm awake, and no more than you ask of it.
func _fight(tier := 2) -> Worm:
	_fresh()
	g.deep.enter("moon", {"tier": tier})
	var w: Worm = g.deep.w
	w.rng.seed = 7
	g.S.player = g.deep.AT + Vector2(-330, 250)
	w.size_up(tier)
	w.begin()
	return w

func _safe():
	g.S.flag_hp = g.combat.flag_max()
	g.deep.safe_t = 1.0

func _run(sec: float, until := Callable()) -> float:
	var s := 0.0
	while s < sec and g.deep.inside():
		g.sim_step(DT)
		s += DT
		if until.is_valid() and until.call():
			break
	return s

func _deep_warships() -> int:
	var n := 0
	for w in g.S.worlds:
		n += (w.get("warships", []) as Array).filter(func(s): return s.has("deep")).size()
	return n

func test_deep_contract():
	_fresh()
	var h = g.dhunts
	ok(not h.unlocked() and not h.ring(), "no hunt in space before you have killed a giant on foot")
	g.bhunts.st().met = true
	g.giants.st().kills["worm"] = 1
	ok(h.ring() and h.st().met and not h.st().open.is_empty() and not h.ring(), "Hedda rings, and keeps one hunt")
	var o: Dictionary = h.st().open
	var es: Array = g.ui.app_contracts.entries().filter(func(e): return str(e.key).begins_with("deep:")) if g.ui.get("app_contracts") != null else h.entries(preload("res://src/ui/app_contracts.gd").new(g))
	ok(es.size() == 1 and es[0].accept != null and str(es[0].sub).contains("Hedda"), "her card can be taken")
	ok(int(o.tier) == 1 and float(o.reward.credits) > 0.0 and o.reward.has("blueprint"), "the first is Standard, and has a blueprint in it")
	es[0].accept.call()
	ok(h.active() == o and h.st().open.is_empty(), "taken")
	ok(g.economy.poster_name(o) == g.people.name_of("averill"), "it says who sent you")
	g.S.current = int(o.planet)
	var tg: Dictionary = g.jobs.target(o)
	ok(int(tg.planet) == int(o.planet) and tg.p == o.site and g.brief.objectives(o).size() >= 3, "the moon is marked, with what to do there")
	ok(not g.brief.brief(o).is_empty() if g.brief.has_method("brief") else true, "a briefing")
	g.economy.abandon(int(o.id))
	ok(h.active().is_empty() and h.st().open == o, "dropped: she keeps it")
	h.take()
	g.S.player = o.site + Vector2(900, 0)
	ok(h.prompt().is_empty(), "nothing to press far from the split")
	g.S.player = o.site + Vector2(60, 40)
	ok(str(h.prompt().get("kind", "")) == "deep", "over the split you can go in")
	var cr: float = g.S.credits
	h.go_in()
	ok(g.deep.inside() and g.deep.own.is_empty(), "in, in your own small ship")
	g.deep.w.size_up(2)
	g.deep.w.begin()
	g.deep._go_out("won")
	ok(h.active().is_empty() and int(h.st().done) == 1 and g.S.credits > cr, "killed: paid")
	ok(int(h.st().husk.wi) == int(g.S.current) and not h.ring() or h.st().open != {}, "its dead moon stays while you are there")
	ok(int(h.make().tier) == 2, "the next one is older")
	ok((h.st().other as Dictionary).is_empty(), "one hunt at a time at first")
	ok(str(o.beast) == "moon" and str(h.make().beast) == "nebula", "and it is the Nebula leviathan")
	ok(int(h.st().kills.moon) == 1, "each kind of kill is counted")
	h.st().kills["nebula"] = 1
	ok(str(h.make().beast) == "ring", "then the Ring eel")
	h.st().kills["ring"] = 1
	ok(str(h.make().beast) == "storm", "then the Storm cloud ray")
	h.st().kills["storm"] = 1
	ok(str(h.make().beast) == "hole", "then the Black hole nautilus")
	h.st().kills["hole"] = 1
	ok(str(h.make().beast) == "sun", "then the Sunwing")
	h.st().kills["sun"] = 1
	ok(str(h.make().beast) == "grave", "then the Ship eater")
	h.st().kills["grave"] = 1
	ok(str(h.make().beast) == "wound", "then the Moon drinker")
	h.st().kills["wound"] = 1
	ok(str(h.make().beast) == "nebula", "then turn about, but never the dead Moon worm")

## After a few she offers two, from both ends of her list, and you take one.
func test_deep_pick():
	_fresh()
	var h = g.dhunts
	g.bhunts.st().met = true
	g.giants.st().kills["worm"] = 1
	h.st().done = 2
	h.st().kills = {"moon": 1, "nebula": 1}
	ok(h.ring() and str(h.st().open.beast) == "ring" and str(h.st().other.beast) == "wound", "the next in her list, and the newest")
	ok(int(h.st().open.tier) == int(h.st().other.tier) and int(h.st().open.id) != int(h.st().other.id), "as hard as each other")
	var other: Dictionary = h.st().other
	var es: Array = h.entries(preload("res://src/ui/app_contracts.gd").new(g))
	ok(es.size() == 2, "two cards")
	es[1].accept.call()
	ok(is_same(h.active(), other) and h.st().open.is_empty() and h.st().other.is_empty(), "take one and the other is gone")
	g.economy.abandon(int(other.id))
	ok(is_same(h.st().open, other) and str(h.st().other.beast) == "grave", "dropped: she keeps it, next to another")
	ok(h.call_for("nebula") and str(h.st().open.beast) == "nebula" and not h.st().other.is_empty(), "ask for one by name and it is there")

func test_deep_loan():
	_fresh("dromedary" if _hull("dromedary") >= 0 else str(g.db.data.HULLS.filter(func(x): return str(x.cls) == "L")[0].key))
	var h = g.dhunts
	h.st().open = h.make(1)
	h.take()
	var o: Dictionary = h.active()
	g.S.current = int(o.planet)
	g.S.player = o.site
	var mine: int = g.S.hull_id
	g.S.flag_hp = g.combat.flag_max() * 0.6
	var hp: float = g.S.flag_hp
	ok(not h.fits(o) and str(h.prompt().text).contains(h.loan_name(o)), "too big: Hedda has one for you")
	h.go_in()
	ok(int(g.S.hull_id) == h.loan(o) and str(g.db.hull(int(g.S.hull_id)).cls) == g.deep.CLS, "you fly hers")
	ok(is_equal_approx(g.combat.flag_hp(), g.combat.flag_max()), "whole and charged")
	g.deep._go_out("beaten")
	ok(int(g.S.hull_id) == mine and is_equal_approx(float(g.S.flag_hp), hp) and not g.S.hull_owned.has(h.loan(o)), "and get your own back as you left it")
	ok(h.active() == o, "the job stays")

func test_deep_way_in():
	_fresh()
	g.deep.enter("moon", {"tier": 1})
	var h = g.deep.h
	var open := true
	for p in h.way:
		open = open and h.rock(p) < -40.0
	ok(open and h.way.size() > 60, "the way in is open all along, for a small ship")
	ok(h.holes.size() == 6, "six holes in the hollow")
	g.deep.auto = true
	var s := _run(60.0, func(): return g.deep.w.stage == "fight")
	ok(g.deep.inside() and g.deep.w.stage == "fight" and s > 15.0, "flown to the end of it in %.0f s" % s)
	ok(g.deep.fighting() and g.dogfight.in_fight(), "and the fight is on")
	g.deep.auto = false
	g.deep._go_out("left")

## Every move starts, tells you, and ends by itself.
func test_worm_moves():
	var w := _fight()
	_run(12.0, func(): _safe(); return w.move != "arrive")
	ok(w.move != "arrive", "it comes in")
	var stuck: Array = []
	var warned: Array = []
	for p in range(3):
		for q in Worm.SEQS[p]:
			for m in q:
				var k: String = m if m is String else m[0]
				if "%s/%d" % [k, p] in warned:
					continue
				warned.append("%s/%d" % [k, p])
				w.p = p
				w.hp = w.top * [1.0, 0.6, 0.3][p]
				w.start(k, 1.0)
				w.seq = ["dive"]
				w.si = 0
				var s := _run(30.0, func(): _safe(); return w.move != k)
				if s >= 29.9 or s < 0.8:
					stuck.append("%s/%d %.1f s" % [k, p, s] + " ms %d left %.0f of %.0f, hole %d" % [w.ms, w.body.left(), w.body.long(), w.a])
	ok(stuck.is_empty(), "%d moves begin and end in all three phases %s" % [warned.size(), stuck])
	g.deep._go_out("left")

## It is one body: nothing jumps from one frame to the next.
func test_worm_body_flow():
	var w := _fight(3)
	var worst := 0.0
	var at := ""
	var was: Array = []
	for i in range(int(70.0 / DT)):
		if i % 1500 == 1400:
			w.hp = minf(w.hp, w.top * (0.6 if w.p == 0 else 0.3))
		_safe()
		g.sim_step(DT)
		var now: Array = [w.body.place(0.0), w.body.place(200.0), w.body.place(600.0)]
		if not was.is_empty():
			for j in range(3):
				var d: float = (now[j] as Vector3).distance_to(was[j])
				if d > worst and g.deep.h.rock(Worm.v2(now[j])) < 0.0:      # where you can see it
					worst = d
					at = "%s/%d %.2f s, %d along" % [w.move, w.ms, w.mt, [0, 200, 600][j]]
		was = now
	ok(worst < Worm.SNAP * DT * 1.05, "its body flows (most in a frame %.1f: %s)" % [worst, at])
	g.deep._go_out("left")

func test_worm_wounds():
	var w := _fight()
	_safe()
	_run(2.0, func(): _safe(); return false)
	var n: int = w.left()
	var hp: float = w.hp
	ok(n == Worm.CLUSTERS.size() and w.targets.size() == n and w.throat != null, "nine bands to break, and its throat")
	w.wound(0, float(w.pools[0]) * 0.5)
	ok(w.left() == n and w.hp < hp, "half broken: hurt, still lit")
	w.wound(0, 1.0e6)
	ok(w.left() == n - 1 and w.hp < hp, "broken: it goes dark, and that costs it more")
	var b: float = w.bound()
	ok(w.hp <= b + 0.01, "no more health than its bands still hold")
	var before: float = w.hp
	w.edge = 0.0
	w.shot(int(Worm.CLUSTERS[8]), 10.0)
	ok(before - w.hp < 10.0, "its plates turn most of a shot")
	for i in range(1, n):
		w.wound(i, 1.0e6)
	ok(w.stage != "fight", "every band dark: it is dead")
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	_run(20.0)
	ok(end.how == "won" and not g.deep.inside() and _deep_warships() == 0, "and you are out again")

## Shoot out what glows in a stage and it goes down.
func test_goals():
	for put in [_fight, _sea, _lane]:
		var w = put.call()
		_safe()
		_run(2.0, func(): _safe(); return false)
		w.open_t = 0.0
		if w.get("heat") != null:
			w.heat = 1.0
		var set_: Array = w.goals.now()
		ok(set_ == w.SETS[0] and w.goals.gild().size() == set_.size() * 2, "%s: what glows first %s" % [w.NAME, str(set_)])
		ok(w.goals.worth(set_[0], 0.7) == 1.0 and w.goals.worth(w.CLUSTERS.size() - 1, 0.7) == 0.7, "they take a shot in full, the rest don't")
		for c in set_:
			w.wound(c, 1.0e6)
		ok(w.goals.owed and w.goals.now().is_empty(), "all of them out: it is about to go down")
		var s := _run(20.0, func(): _safe(); return w.goals.down)
		ok(w.goals.down and w.open_t > 4.5 and w.goals.worth(0, 0.05) == w.Goals.STAG_K, "down after %.1f s, for %.1f, and open all over" % [s, w.open_t])
		_run(9.0, func(): _safe(); return not w.goals.down)
		ok(not w.goals.down, "and up again")

func test_deep_tries():
	var w := _fight()
	_run(1.0, func(): _safe(); return false)
	w.wound(0, 1.0e6)
	var hp: float = w.hp
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	for i in range(2):
		g.deep.safe_t = 0.0
		g.deep.hurt(9.0, g.S.player + Vector2(50, 0))
		ok(g.deep.inside() and g.deep.tries == 2 - i and g.combat.flag_hp() > 1.0 and not g.combat.flag_down(), "down once more: you wake with %d left" % (2 - i))
	g.pilot.take_hit(1.0, g.S.player + Vector2(50, 0), "vharr")
	ok(not g.combat.flag_down() and int(g.pilot.st().deaths) == 0, "nothing in here can cost you your ship")
	ok(w.left() == Worm.CLUSTERS.size() - 1 and is_equal_approx(w.hp, hp), "it keeps its wounds")
	g.deep.hurt(9.0, g.S.player + Vector2(50, 0))
	ok(end.how == "beaten" and not g.deep.inside(), "the third time you are thrown out")
	ok(g.combat.flag_hp() > g.combat.flag_max() * 0.2 and not g.combat.flag_down(), "with your ship: nothing in here takes it")

	# a dash goes clean through a blow, once it is paid for
	w = _fight()
	g.S.energy = 40.0
	g.deep.safe_t = g.deep.DASH_SAFE
	g.deep.landed = {}
	var e: float = g.S.energy
	ok(not g.deep.blow(0.3, Vector2.ZERO, "x", Vector2.ZERO) and g.S.energy > e and w.edge > 0.0, "a clean dash gives energy back and sharpens your shots")
	g.deep.safe_t = 0.0
	ok(g.deep.blow(0.3, Vector2.ZERO, "y", Vector2.ZERO) and not g.deep.blow(0.3, Vector2.ZERO, "y", Vector2.ZERO), "one blow lands once")
	g.deep._go_out("left")

func test_deep_leave():
	_fresh()
	var at := Vector2(-2600, 2200)
	g.S.player = at
	g.deep.enter("moon", {"tier": 1})
	ok(_deep_warships() == Worm.CLUSTERS.size() + 1, "its weak places are targets")
	ok(g.S.player.distance_to(at) > 10000.0, "somewhere else altogether")
	g.do_action("autopilot")
	ok(not g.ship.autopilot and g.deep.inside(), "no autopilot, docking or jumping in there")
	g.deep.leave("left")
	ok(not g.deep.inside() and g.S.player == at and _deep_warships() == 0, "out where you went in, and nothing of it left behind")

# ------------------------------------------------------- the Nebula leviathan

## Over its sea with it awake.
func _sea(tier := 2) -> Levi:
	_fresh()
	g.deep.enter("nebula", {"tier": tier})
	var w: Levi = g.deep.w
	w.rng.seed = 7
	g.S.player = g.deep.AT + Vector2(-380, 200)
	w.size_up(tier)
	w.begin()
	return w

func test_levi_way_in():
	_fresh()
	g.deep.enter("nebula", {"tier": 1})
	var h = g.deep.h
	var open := true
	for p in h.way:
		open = open and h.rock(p) < -40.0
	ok(open and h.way.size() > 40, "there is a way through the bones, for a small ship")
	ok(g.deep.w.gates.size() == 4 and g.deep.w.eels.size() == 6, "with lightning across it, and eels asleep")
	g.deep.auto = true
	var s := _run(70.0, func(): return g.deep.w.stage == "fight")
	ok(g.deep.inside() and g.deep.w.stage == "fight" and s > 12.0, "flown to the end of it in %.0f s" % s)
	ok(g.deep.w.passed_by == 2, "the living one went by below, twice")
	g.deep.auto = false
	g.deep._go_out("left")

func test_levi_moves():
	var w := _sea()
	_run(20.0, func(): _safe(); return w.move != "arrive")
	ok(w.move != "arrive", "it comes in")
	var stuck: Array = []
	var seen: Array = []
	for p in range(3):
		if p == 2:
			w.hp = w.top * 0.34
			w._swallowed()
			w.stage = "fight"
			g.S.player = g.deep.AT + Vector2(-300, 120)
		for q in Levi.SEQS[p]:
			for m in q:
				var k: String = m if m is String else m[0]
				if "%s/%d" % [k, p] in seen:
					continue
				seen.append("%s/%d" % [k, p])
				w.p = p
				w.hp = w.top * [1.0, 0.6, 0.3][p]
				w.start(k, 1.0)
				w.seq = [["dive", 1.0]] if p < 2 else [["bare", 1.0]]
				w.si = 0
				var s := _run(30.0, func(): _safe(); return w.move != k)
				if s >= 29.9 or s < 0.7:
					stuck.append("%s/%d %.1f s, ms %d" % [k, p, s, w.ms])
	ok(stuck.is_empty(), "%d moves begin and end in all three phases %s" % [seen.size(), stuck])
	g.deep._go_out("left")

## Nothing of it you can see jumps from one frame to the next.
func test_levi_flow():
	var w := _sea(3)
	var worst := 0.0
	var at := ""
	var was: Array = []
	for i in range(int(80.0 / DT)):
		_safe()
		w.hp = w.top * (1.0 if i < 2400 else 0.6)
		g.sim_step(DT)
		var now: Array = [w.body.place(0.0), w.body.place(200.0), w.body.place(600.0)]
		if not was.is_empty():
			for j in range(3):
				var d: float = (now[j] as Vector3).distance_to(was[j])
				if d > worst and minf(now[j].z, was[j].z) > Levi.SEA - 60.0:
					worst = d
					at = "%s/%d %.2f s, %d along" % [w.move, w.ms, w.mt, [0, 200, 600][j]]
		was = now
	ok(worst < Levi.SNAP * DT * 1.05, "its body flows (most in a frame %.1f: %s)" % [worst, at])
	g.deep._go_out("left")

func test_levi_wounds():
	var w := _sea()
	_run(1.5, func(): _safe(); return false)
	var n := Levi.CLUSTERS.size()
	ok(w.left() == n and w.targets.size() == n + 4 and w.sparks() == 2, "nine pairs of lamps, two antlers, its throat and its heart")
	var hp: float = w.hp
	w.shot(25, 10.0)
	ok(hp - w.hp < 2.0, "its scales turn a shot")
	w.wound(0, 1.0e6)
	ok(w.left() == n - 1 and w.hp < hp and w.broken().size() == 2, "a pair goes dark")
	w.snap_horn(0, 1.0e6)
	ok(w.sparks() == 1 and not w.looks().antlers[0], "an antler breaks off")
	hp = w.hp
	w.shot(Levi.HEART, 100.0)
	ok(w.hp == hp, "its heart is out of reach out here")
	w._lose(1.0e9)
	ok(w.stage == "fight" and w.phase() == 2 and is_equal_approx(w.frac(), Levi.PHASES[2]), "nothing out here kills it")
	w.done(0.0)
	_run(12.0, func(): _safe(); return w.inside)
	ok(w.inside and w.stage == "gullet" and g.deep.h != null and g.deep.drag.length() < 60.0, "so it swallows you")
	g.deep._go_out("left")

func test_levi_inside():
	var w := _sea()
	w.hp = w.top * 0.34
	w._swallowed()
	var open := true
	for p in g.deep.h.way:
		open = open and g.deep.h.rock(p) < -40.0
	ok(open, "its throat is wide enough")
	g.deep.auto = true
	var s := _run(60.0, func(): _safe(); return w.stage == "fight")
	g.deep.auto = false
	ok(w.stage == "fight" and s > 5.0, "down its throat in %.0f s" % s)
	var hp: float = w.hp
	w.shut = 1.0
	w.shot(Levi.HEART, 100.0)
	var little := hp - w.hp
	w.shut = 0.0
	w.shot(Levi.HEART, 100.0)
	ok(little < 12.0 and hp - little - w.hp > 90.0, "the bones over its heart keep a shot out until they open")
	g.deep.hurt(9.0, g.S.player + Vector2(50, 0))
	ok(g.deep.inside() and w.inside and w.me().length() < 540.0, "down in there: you wake in there")
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	w._lose(1.0e9)
	ok(w.stage == "dying", "its heart gives out")
	_run(4.0)
	ok(g.deep.inside() and not w.inside, "you burst out through its side")
	_run(12.0)
	ok(end.how == "won" and not g.deep.inside() and _deep_warships() == 0, "it dies, and you are out")

func test_levi_hunt():
	_fresh("dromedary" if _hull("dromedary") >= 0 else str(g.db.data.HULLS.filter(func(x): return str(x.cls) == "L")[0].key))
	var h = g.dhunts
	h.st().done = 1
	h.st().open = h.make()
	h.take()
	var o: Dictionary = h.active()
	ok(str(o.beast) == "nebula" and o.reward.has("blueprint") and str(g.jobs.target(o).label) == str(h.about(o).label), "a pilot who had killed the Moon worm is sent after it, with a blueprint in it")
	g.S.current = int(o.planet)
	g.S.player = o.site
	ok(str(h.prompt().text).contains(h.loan_name(o)) and h.loan_name(o) != "Partisan", "she lends another ship for this one")
	h.go_in()
	ok(g.deep.kind == "nebula" and int(g.S.hull_id) == h.loan(o), "in you go, in hers")
	g.deep._go_out("won")
	ok(int(h.st().kills.get("nebula", 0)) == 1 and int(h.st().kills.moon) == 1 and h.active().is_empty(), "killed, paid and counted")

# --------------------------------------------------------------- the Ring eel

## In the lane with it caught and awake; in its last third it is behind you.
func _lane(tier := 2, last := false) -> Eel:
	_fresh("stiletto")
	g.deep.enter("ring", {"tier": tier})
	var w: Eel = g.deep.w
	w.rng.seed = 7
	w.size_up(tier)
	w.begin()
	_run(12.0, func(): _safe(); return w.move != "arrive")
	if last:
		w.hp = w.top * Eel.PHASES[2]
		w.done(0.0)
		_run(12.0, func(): _safe(); return w.p == 2 and w.move != "turn")
	return w

func test_eel_chase():
	_fresh("stiletto")
	g.deep.enter("ring", {"tier": 1})
	var w: Eel = g.deep.w
	ok(w.stage == "tunnel" and w.close < 0.1 and w.q.x > 2000.0, "it is far ahead of you")
	g.deep.auto = true
	var s := _run(70.0, func(): return w.stage == "fight")
	ok(g.deep.inside() and w.stage == "fight" and s > 12.0, "caught in its wake in %.0f s" % s)
	g.deep.auto = false
	g.deep._go_out("left")
	var end := {"how": ""}
	g.deep.enter("ring", {"tier": 1})
	w = g.deep.w
	g.deep.on_end = func(how): end.how = how
	g.S.player.y = g.deep.h.at.y + 330.0
	_run(70.0, func():
		if g.deep.inside():
			_safe()
			g.S.player.y = g.deep.h.at.y + (330.0 if w.been(w.me().x).y < 0.0 else -330.0)
		return false)
	ok(end.how == "left" and not g.deep.inside(), "out of its wake it leaves you behind, and the third time round you are out")

func test_eel_moves():
	var stuck: Array = []
	var seen: Array = []
	for p in range(3):
		var w := _lane(2, p == 2)
		ok(p < 2 or w.q.x < -500.0, "phase %d%s" % [p + 1, ": it is behind you" if p == 2 else ""])
		for q in Eel.SEQS[p]:
			for m in q:
				var k: String = m if m is String else m[0]
				if "%s/%d" % [k, p] in seen:
					continue
				seen.append("%s/%d" % [k, p])
				w.p = p
				w.hp = w.top * [1.0, 0.6, 0.3][p]
				w.start(k, 1.0)
				var s := _run(30.0, func(): _safe(); return w.move != k)
				if s >= 29.9 or s < 0.7 or w.stage != "fight":
					stuck.append("%s/%d %.1f s, ms %d" % [k, p, s, w.ms])
				w.done(0.0)
		g.deep._go_out("left")
	ok(stuck.is_empty(), "%d moves begin and end in all three phases %s" % [seen.size(), stuck])

## Nothing of it you can see jumps from one frame to the next.
func test_eel_flow():
	var worst := 0.0
	var at := ""
	for last in [false, true]:
		var w := _lane(3, last)
		var was: Array = []
		for i in range(int(40.0 / DT)):
			_safe()
			w.hp = w.top * (0.3 if last else 1.0 if i < 1200 else 0.6)
			g.sim_step(DT)
			var now: Array = [w.place(0.0), w.place(200.0), w.place(600.0)]
			if not was.is_empty():
				for j in range(3):
					var k: float = (now[j] as Vector3).distance_to(was[j])
					if k > worst and maxf(absf(now[j].x), absf(was[j].x)) < 1300.0:
						worst = k
						at = "%s/%d %.2f s, %d along" % [w.move, w.ms, w.mt, [0, 200, 600][j]]
			was = now
		g.deep._go_out("left")
	ok(worst < 3400.0 * DT * 1.05, "its body flows (most in a frame %.1f: %s)" % [worst, at])

func test_eel_wounds():
	var w := _lane()
	var n := Eel.CLUSTERS.size()
	ok(w.left() == n and w.targets.size() == n + 1, "eight pairs of vents, and its throat")
	w.open_t = 0.0
	w.heat = 0.0
	var hp: float = w.hp
	w.shot(int(Eel.CLUSTERS[2]), 10.0)
	var little := hp - w.hp
	w.heat = 1.0
	w.open_t = 1.0
	hp = w.hp
	w.shot(int(Eel.CLUSTERS[2]), 10.0)
	ok(little < 1.0 and hp - w.hp > 10.0, "shut in its ice it shrugs, hot and open it hurts (%.1f, %.1f)" % [little, hp - w.hp])
	w.wound(0, 1.0e6)
	ok(w.left() == n - 1 and w.broken().size() == 2, "a pair burns out")
	w._lose(1.0e9)
	ok(w.stage == "fight" and is_equal_approx(w.frac(), Eel.PHASES[2]), "nothing kills it while it runs ahead of you")
	w.done(0.0)
	_run(12.0, func(): _safe(); return w.p == 2 and w.move != "turn")
	ok(w.p == 2 and w.q.x < -500.0, "so it lets you by, and hunts you")
	w.start("gap", 1.0)
	var s := _run(20.0, func(): _safe(); g.S.player = g.deep.h.at + Vector2(200, float(w.told.get("y", 0.0))); return w.move == "gap" and w.ms == 2)
	ok(w.ms == 2 and w.open_t > 2.0 and not w.targets[-1].disabled, "it wedges in the gap you went through, %.1f s, with its throat open" % s)
	ok(g.deep.h.pace == 0.0, "and there it stands still")
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	w.shot(-1, 1.0e9)
	ok(w.stage == "dying", "shot down the throat")
	_run(25.0)
	ok(end.how == "won" and not g.deep.inside() and _deep_warships() == 0, "it burns out, and you are out")

func test_eel_hunt():
	_fresh("dromedary" if _hull("dromedary") >= 0 else str(g.db.data.HULLS.filter(func(x): return str(x.cls) == "L")[0].key))
	var h = g.dhunts
	h.st().kills["moon"] = 1
	h.st().kills["nebula"] = 1
	h.st().done = 2
	h.st().open = h.make()
	h.take()
	var o: Dictionary = h.active()
	ok(str(o.beast) == "ring" and o.reward.has("blueprint"), "a pilot who has killed the other two is sent after it, with a blueprint in it")
	ok(str(g.brief.briefing(o).text).contains("rings") or str(g.brief.briefing(o).text).contains("Rings"), "a briefing of its own")
	g.S.current = int(o.planet)
	g.S.player = o.site
	ok(str(h.prompt().text).contains("Stiletto") or h.loan_name(o) == "Stiletto", "she lends you something fast")
	h.go_in()
	ok(g.deep.kind == "ring" and int(g.S.hull_id) == h.loan(o), "in you go, in hers")
	g.deep._go_out("won")
	ok(int(h.st().kills.get("ring", 0)) == 1 and h.active().is_empty(), "killed, paid and counted")

## In the eye of the storm with it awake.
func _eye(tier := 2) -> Cloud:
	_fresh()
	g.deep.enter("storm", {"tier": tier})
	var w: Cloud = g.deep.w
	w.rng.seed = 7
	g.S.player = g.deep.AT + Vector2(-240, 200)
	w.size_up(tier)
	w.begin()
	return w

func test_storm_way_in():
	_fresh()
	g.deep.enter("storm", {"tier": 1})
	ok(g.deep.w.stage == "tunnel" and g.deep.w.gates.size() >= 3, "a way in through the wall, with lightning across it")
	g.deep.auto = true
	var s := _run(70.0, func(): return g.deep.w.stage == "fight")
	ok(g.deep.inside() and g.deep.w.stage == "fight" and s > 8.0, "flown to the eye in %.0f s" % s)
	g.deep.auto = false
	g.deep._go_out("left")

func test_storm_moves():
	var w := _eye()
	_run(12.0, func(): _safe(); return w.move != "arrive")
	ok(w.move != "arrive", "it comes in")
	var stuck: Array = []
	var seen: Array = []
	for p in range(3):
		for q in Cloud.SEQS[p]:
			for m in q:
				if "%s/%d" % [m, p] in seen:
					continue
				seen.append("%s/%d" % [m, p])
				w.p = p
				w.hp = w.top * [1.0, 0.6, 0.3][p]
				w.start(m, 1.0)
				w.seq = [["bolts", "bolts"]]
				w.si = 0
				var s := _run(30.0, func(): _safe(); return w.move != m)
				if s >= 29.9 or s < 0.7:
					stuck.append("%s/%d %.1f s, ms %d" % [m, p, s, w.ms])
	ok(stuck.is_empty(), "%d moves begin and end in all three phases %s" % [seen.size(), stuck])
	g.deep._go_out("left")

## Nothing of it you can see jumps from one frame to the next.
func test_storm_flow():
	var worst := 0.0
	var at := ""
	var w := _eye(3)
	var was: Array = []
	for i in range(int(60.0 / DT)):
		_safe()
		w.hp = w.top * (1.0 if i < 1200 else 0.6 if i < 2400 else 0.3)
		g.sim_step(DT)
		if w.o.is_empty():
			continue
		var now: Array = [w.o.p, (w.o.line[-1][0] as Vector3) if w.o.has("line") else w.o.p]
		if not was.is_empty() and w.height() > w.LOW + 40.0 and w.at.length() < 900.0 and (was[0] as Vector3).z > w.LOW + 40.0:
			for j in range(2):
				var k: float = (now[j] as Vector3).distance_to(was[j])
				if k > worst:
					worst = k
					at = "%s/%d %.2f s, %s" % [w.move, w.ms, w.mt, ["its middle", "its tail"][j]]
		was = now
	g.deep._go_out("left")
	ok(worst < 3400.0 * DT * 1.05, "its body flows (most in a frame %.1f: %s)" % [worst, at])

func test_storm_wounds():
	var w := _eye()
	_run(8.0, func(): _safe(); return w.move != "arrive")
	ok(w.goals.now() == [Cloud.LEFT, Cloud.RIGHT] and w.spots() == 4, "both wings glow first")
	var hp: float = w.hp
	w.shot(Cloud.LEFT, 1.0e6)
	ok(w.dead_wing(-1.0) and w._lit() == [1.0] and w.hp < hp, "a wing goes out, and its half of the veil with it")
	w.shot(Cloud.RIGHT, 1.0e6)
	ok(w.goals.owed, "with both out it is worn down")
	w.hp = w.top * 0.6
	_run(40.0, func(): _safe(); return w.p == 1)
	ok(w.goals.now() == [Cloud.TAIL], "then its ribbons")
	w._lose(1.0e9)
	ok(w.stage == "dying", "and it can be killed")
	_run(14.0, func(): return not g.deep.inside() or w.stage == "dead")
	ok(not g.deep.inside() or w.stage == "dead", "it falls into the cloud")
	if g.deep.inside():
		g.deep._go_out("left")

func test_storm_hunt():
	_fresh("dromedary" if _hull("dromedary") >= 0 else str(g.db.data.HULLS.filter(func(x): return str(x.cls) == "L")[0].key))
	var h = g.dhunts
	for k in ["moon", "nebula", "ring"]:
		h.st().kills[k] = 1
	h.st().done = 3
	h.st().open = h.make()
	h.take()
	var o: Dictionary = h.active()
	ok(str(o.beast) == "storm" and o.reward.has("blueprint"), "with the other three killed you are sent after it")
	ok(str(g.brief.briefing(o).text).to_lower().contains("lightning") or str(g.brief.briefing(o).text).contains("storm"), "a briefing of its own")
	g.S.current = int(o.planet)
	g.S.player = o.site
	ok(h.loan_name(o) == "Talon", "she lends you a Talon")
	h.go_in()
	ok(g.deep.kind == "storm" and int(g.S.hull_id) == h.loan(o), "in you go, in hers")
	g.deep._go_out("won")
	ok(int(h.st().kills.get("storm", 0)) == 1 and h.active().is_empty(), "killed, paid and counted")

# ------------------------------------------------- the Black hole nautilus

## At the hole with it awake, so many of its rooms broken.
func _verge(tier := 2, broken := 0) -> Naut:
	_fresh("sparrow")
	g.deep.enter("hole", {"tier": tier})
	var w: Naut = g.deep.w
	w.rng.seed = 7
	w.size_up(tier)
	w.begin()
	for c in range(broken):
		w.pools[c] = 0.0
	w.p = w.phase()
	_run(12.0, func(): _safe(); return w.move != "arrive")
	return w

func test_naut_way_in():
	_fresh("sparrow")
	g.deep.enter("hole", {"tier": 1})
	var w: Naut = g.deep.w
	ok(w.stage == "tunnel" and g.deep.h.far < 0.4, "the hole is far off")
	g.deep.auto = true
	var s := _run(60.0, func(): return w.stage == "fight")
	ok(g.deep.inside() and w.stage == "fight" and s > 12.0 and g.deep.h.far == 1.0, "you fall to it in %.0f s" % s)
	g.deep.auto = false
	g.input_dir = Vector2.ZERO
	w.breathe = 1.0e6
	w.move = ""
	g.S.player = g.deep.h.at + Vector2(0, 1400)
	g.S.velocity = Vector2.ZERO
	_run(1.5, func(): _safe(); return false)
	ok(w.me().length() < 1385.0, "the hole pulls you in, engines off (%.0f)" % w.me().length())
	var hurts: int = g.deep.tries
	g.S.player = g.deep.h.at + Vector2(0, 460)
	g.S.velocity = Vector2.ZERO
	_run(0.6)
	ok(w.me().length() > 520.0 and g.deep.tries == hurts, "and throws you out again if you touch it (%.0f)" % w.me().length())

func test_naut_moves():
	var stuck: Array = []
	var seen: Array = []
	for p in range(3):
		var w := _verge(2, p * 3)
		for q in Naut.SEQS[p]:
			for m in q:
				var k: String = m if m is String else m[0]
				if "%s/%d" % [k, p] in seen:
					continue
				seen.append("%s/%d" % [k, p])
				w.start(k, 1.0)
				var s := _run(30.0, func(): _safe(); return w.move != k)
				if s >= 29.9 or s < 0.7 or w.stage != "fight" or w.q.length() > 2100.0 or w.q.length() < 600.0:
					stuck.append("%s/%d %.1f s, ms %d" % [k, p, s, w.ms])
				w.done(0.0)
		g.deep._go_out("left")
	ok(stuck.is_empty(), "%d moves begin and end in all three phases %s" % [seen.size(), stuck])

func test_naut_wounds():
	var w := _verge()
	ok(w.left() == 9 and w.targets.filter(func(s): return not s.disabled).size() == 3, "nine lit rooms, three of them gold")
	w.move = ""
	w.breathe = 1.0e6
	var hp: float = w.hp
	w.shot(5, 20.0)
	var little := hp - w.hp
	hp = w.hp
	w.shot(1, 20.0)
	ok(little < 3.0 and hp - w.hp > 15.0, "a gold room takes a shot in full, another shrugs (%.1f, %.1f)" % [hp - w.hp, little])
	ok(w.struck(w.room_at(1)) == 1 and w.struck(w.q + Vector2(1900, 0)) == -2, "a round finds the room it hits")
	for c in range(3):
		w.wound(c, 1.0e6)
	ok(w.left() == 6 and w.goals.owed, "with the third gone it is owed a fall")
	w.breathe = 0.0
	var s := _run(8.0, func(): _safe(); return w.goals.down)
	ok(w.goals.down and w.move == "fill", "it lies over after %.1f s" % s)
	for i in range(40):
		w.shot(Naut.ROOMS, 1.0e6)
	ok(w.left() == 5, "where any shot counts, one room ahead at most (%d left)" % w.left())
	var far := w.float_r()
	_run(20.0, func(): _safe(); return w.p == 1 and w.move == "")
	ok(w.p == 1 and far < Naut.HIGH - 60.0, "and it floats lower")
	w.sunk = 1.0
	ok(w.struck(w.room_at(4)) == -2, "down in the gas nothing reaches it")

## Its last room dark, you fly in, and its heart is the end of it.
func test_naut_heart():
	var w := _verge()
	for c in range(9):
		w.pools[c] = 0.0 if c < 8 else 1.0
	w.p = 2
	w.goals.up()
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	w.wound(8, 1.0e6)
	ok(w.stage == "fight" and w.move == "broken" and w.hp > 0.0, "its last room goes dark, and its heart holds it up")
	g.S.player = g.deep.h.at + w.way_in() + Vector2(260, 0)
	var s := _run(12.0, func(): _safe(); return w.inner != null)
	ok(w.inner != null, "close by, it draws you in (%.1f s)" % s)
	var h = g.deep.h
	var shut := 0
	for i in range(1, h.way.size()):
		shut += 1 if h.rock(h.way[i]) > -Naut.Heart.Whorl.EDGE else 0
	ok(shut == 0 and h.rock(Vector2(2100, 40)) > 0.0 and h.rock(h.at_turn(0.531, 0.8)) > 0.0, "a hall with a way through every wall in it")
	_run(0.1, func(): _safe(); return false)
	ok(w.targets[9].disabled == false and w.targets.filter(func(x): return not x.disabled).size() == 1, "and only its heart to shoot at")
	g.deep.auto = true
	s = _run(60.0, func(): _safe(); return w.inner == null or w.inner.room)
	ok(w.inner != null and w.inner.room and s < 45.0, "you find the heart in %.0f s" % s)
	g.deep.auto = false
	g.input_dir = Vector2.ZERO
	g.deep.safe_t = 0.0
	g.S.player = h.at + Vector2(330, 0)
	w.inner._beat()
	_run(3.0, func(): return g.deep.landed.keys().any(func(k): return str(k).begins_with("beat")))
	ok(g.deep.hurts.any(func(x): return str(x[0]).begins_with("beat")), "its beat burns whoever doesn't dash")
	g.deep.tries = 2
	g.deep._up_again()
	ok(w.me().length() < 900.0 and h.rock(w.me()) < 0.0, "put down in there you start again in there")
	w.shot(9, 1.0e6)
	ok(w.inner == null and w.stage == "dying" and g.deep.h != h, "its heart stops, and you are out again")
	_run(25.0)
	ok(end.how == "won" and not g.deep.inside() and _deep_warships() == 0, "the hole takes it")

func test_naut_hunt():
	_fresh("sparrow")
	var h = g.dhunts
	for k in ["moon", "nebula", "ring", "storm"]:
		h.st().kills[k] = 1
	h.st().done = 3
	h.st().open = h.make()
	h.take()
	var o: Dictionary = h.active()
	ok(str(o.beast) == "hole" and o.reward.has("blueprint"), "a pilot who has killed the other five is sent after it")
	ok(str(g.brief.briefing(o).text).contains("black hole"), "a briefing of its own")
	g.S.current = int(o.planet)
	g.S.player = o.site
	h.go_in()
	ok(g.deep.kind == "hole", "in you go")
	g.deep._go_out("won")
	ok(int(h.st().kills.get("hole", 0)) == 1 and h.active().is_empty(), "killed, paid and counted")

# -------------------------------------------------------- the Sunwing

## At the star with it awake, so many of its eyes out.
func _light(tier := 2, broken := 0) -> Moth:
	_fresh("sparrow")
	g.deep.enter("sun", {"tier": tier})
	var w: Moth = g.deep.w
	w.rng.seed = 7
	w.size_up(tier)
	w.begin()
	for c in range(broken):
		w.pools[c] = 0.0
	w.p = w.phase()
	_run(12.0, func(): _safe(); return w.move != "arrive")
	return w

func test_moth_way_in():
	_fresh("sparrow")
	g.deep.enter("sun", {"tier": 1})
	var w: Moth = g.deep.w
	ok(w.stage == "tunnel" and g.deep.h.far < 0.4, "the star is far off")
	g.deep.auto = true
	var s := _run(60.0, func(): return w.stage == "fight")
	ok(g.deep.inside() and w.stage == "fight" and s > 12.0 and g.deep.h.far == 1.0, "you reach it in %.0f s" % s)
	ok(g.deep.tries == g.deep.TRIES, "alive, from shadow to shadow")
	g.deep.auto = false
	g.input_dir = Vector2.ZERO
	_run(5.0, func(): _safe(); return w.move != "arrive")

## The light burns, the shade cools, and a torn wing gives shade that stays.
func test_moth_light():
	var w := _light()
	w.move = ""
	w.breathe = 1.0e6
	w.h.stones = []
	var hold := func(at: Vector2): g.S.player = g.deep.h.at + at; g.S.velocity = Vector2.ZERO
	w.heat = 0.0
	var s := _run(30.0, func(): _safe(); hold.call(Vector2(900 if w.q.x < 0 else -900, 500)); return w.heat >= 1.0)
	ok(s > 6.0 and s < 16.0, "in the open you are burning after %.1f s" % s)
	s = _run(10.0, func(): _safe(); hold.call(w.q + Vector2(0, 330)); return w.heat <= 0.0)
	ok(s < 4.5, "and cool again in its shade after %.1f s" % s)
	var wide: float = w.h.casters.map(func(c): return float(c[1])).reduce(func(a, b): return a + b)
	w.wound(0, 1.0e6)
	_run(0.1)
	var now: float = w.h.casters.filter(func(c): return float(c[1]) != 74.0).map(func(c): return float(c[1])).reduce(func(a, b): return a + b)
	ok(now < wide - 20.0 and w.shreds.size() == 1, "an eye gone: less of it is in the light, and a piece drifts")
	_run(3.0, func(): _safe(); return false)
	var p: Vector2 = w.shreds[0].p
	ok(w.h.shade_at(p + (p - w.h.sun).normalized() * 90.0) > 0.7, "with shade of its own")

func test_moth_moves():
	var stuck: Array = []
	var seen: Array = []
	for p in range(3):
		var w := _light(2, p * 2)
		for q in Moth.SEQS[p]:
			for k in q:
				if "%s/%d" % [k, p] in seen:
					continue
				seen.append("%s/%d" % [k, p])
				w.start(k, 1.0)
				var s := _run(30.0, func(): _safe(); return w.move == "")
				if s >= 29.9 or s < 0.7 or w.stage != "fight" or w.q.length() > 1500.0:
					stuck.append("%s/%d %.1f s, ms %d" % [k, p, s, w.ms])
				w.done(0.0)
		g.deep._go_out("left")
	ok(stuck.is_empty(), "%d moves begin and end in all three phases %s" % [seen.size(), stuck])

func test_moth_wounds():
	var w := _light()
	ok(w.left() == 6 and w.targets.filter(func(s): return not s.disabled).size() == 2, "six eyes, two of them gold")
	w.move = ""
	w.breathe = 1.0e6
	var hp: float = w.hp
	w.shot(3, 20.0)
	var little := hp - w.hp
	hp = w.hp
	w.shot(1, 20.0)
	ok(little < 3.0 and hp - w.hp > 15.0, "a gold eye takes a shot in full, another shrugs (%.1f, %.1f)" % [hp - w.hp, little])
	ok(w.struck(w.eye_at(1)) == 1 and w.struck(w.q + Vector2(900, 0)) == -2, "a round finds the eye it hits")
	for c in range(2):
		w.wound(c, 1.0e6)
	ok(w.left() == 4 and w.goals.owed, "with the second gone it is owed a fall")
	w.breathe = 0.0
	var s := _run(8.0, func(): _safe(); return w.goals.down)
	ok(w.goals.down and w.move == "bask", "it lies open after %.1f s" % s)
	for i in range(40):
		w.shot(Moth.EYES, 1.0e6)
	ok(w.left() == 3, "where any shot counts, one eye ahead at most (%d left)" % w.left())
	_run(20.0, func(): _safe(); return w.p == 1 and w.move == "")
	ok(w.p == 1 and w.goals.now() == [3], "and the next stage begins")
	for c in range(6):
		w.pools[c] = 0.0 if c < 5 else 1.0
	w.p = 2
	w.goals.up()
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	w.wound(5, 1.0e6)
	ok(w.stage == "dying", "its last eye goes out")
	_run(25.0)
	ok(end.how == "won" and not g.deep.inside() and _deep_warships() == 0, "it flies into the light, and you are out")

func test_moth_hunt():
	_fresh("sparrow")
	var h = g.dhunts
	for k in ["moon", "nebula", "ring", "storm", "hole"]:
		h.st().kills[k] = 1
	h.st().done = 5
	h.st().open = h.make()
	h.take()
	var o: Dictionary = h.active()
	ok(str(o.beast) == "sun" and o.reward.has("blueprint"), "a pilot who has killed the other five is sent after it")
	ok(str(g.brief.briefing(o).text).contains("star"), "a briefing of its own")
	g.S.current = int(o.planet)
	g.S.player = o.site
	h.go_in()
	ok(g.deep.kind == "sun", "in you go")
	g.deep._go_out("won")
	ok(int(h.st().kills.get("sun", 0)) == 1 and h.active().is_empty(), "killed, paid and counted")
	g.S.player = h.st().husk.p + Vector2(300, 0)
	g.S.velocity = Vector2.ZERO
	g.flutter.step(1.0 / 60.0)
	ok(g.flutter.list.size() >= 4, "and the blue ones come to its star")

# -------------------------------------------------------- the Ship eater

## In its field with it awake, so many of its lights out.
func _graves(tier := 2, broken := 0) -> Eater:
	_fresh("sparrow")
	g.deep.enter("grave", {"tier": tier})
	var w: Eater = g.deep.w
	w.rng.seed = 7
	w.size_up(tier)
	w.begin()
	for c in range(broken):
		w.pools[c] = 0.0
	w.p = w.phase()
	_run(12.0, func(): _safe(); return w.move != "arrive")
	return w

func test_eater_way_in():
	_fresh("sparrow")
	g.deep.enter("grave", {"tier": 1})
	var w: Eater = g.deep.w
	g.deep.auto = true
	var s := _run(60.0, func(): return w.stage == "fight")
	ok(g.deep.inside() and w.stage == "fight" and s > 12.0, "through the wrecks in %.0f s" % s)
	ok(g.deep.tries == g.deep.TRIES, "alive")
	g.deep.auto = false
	g.input_dir = Vector2.ZERO
	_run(5.0, func(): _safe(); return w.move != "arrive")

func test_eater_moves():
	var stuck: Array = []
	var seen: Array = []
	for p in range(3):
		var w := _graves(2, p * 2)
		for q in Eater.SEQS[p]:
			for k in q:
				if "%s/%d" % [k, p] in seen:
					continue
				seen.append("%s/%d" % [k, p])
				w.start(k, 1.0)
				var s := _run(30.0, func(): _safe(); return w.move == "")
				if s >= 29.9 or s < 0.7 or w.stage != "fight" or w.q.length() > 1500.0:
					stuck.append("%s/%d %.1f s, ms %d" % [k, p, s, w.ms])
				w.done(0.0)
		g.deep._go_out("left")
	ok(stuck.is_empty(), "%d moves begin and end in all three phases %s" % [seen.size(), stuck])

func test_eater_wounds():
	var w := _graves()
	ok(w.left() == 6 and w.targets.filter(func(s): return not s.disabled).size() == 2, "six lights, two of them gold")
	w.move = ""
	w.breathe = 1.0e6
	var hp: float = w.hp
	w.shot(3, 20.0)
	var little := hp - w.hp
	hp = w.hp
	w.shot(1, 20.0)
	ok(little < 3.0 and hp - w.hp > 15.0, "a gold light takes a shot in full, another shrugs (%.1f, %.1f)" % [hp - w.hp, little])
	ok(w.struck(w.spot_at(1)) == 1 and w.struck(w.middle()) == Eater.SPOTS and w.struck(Vector2(0, 640)) == -2, "a round finds the light it hits")
	for c in range(2):
		w.wound(c, 1.0e6)
	ok(w.left() == 4 and w.goals.owed, "with the second gone it is owed a fall")
	w.breathe = 0.0
	var s := _run(8.0, func(): _safe(); return w.goals.down)
	ok(w.goals.down and w.move == "full", "it lies open after %.1f s" % s)
	for i in range(40):
		w.shot(Eater.SPOTS, 1.0e6)
	ok(w.left() == 3, "where any shot counts, one light ahead at most (%d left)" % w.left())
	_run(20.0, func(): _safe(); return w.p == 1 and w.move == "")
	ok(w.p == 1 and w.goals.now() == [3], "and the next stage begins")
	for c in range(6):
		w.pools[c] = 0.0 if c < 5 else 1.0
	w.p = 2
	w.goals.up()
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	w.wound(5, 1.0e6)
	ok(w.stage == "dying", "its stomach gives")
	_run(25.0)
	ok(end.how == "won" and not g.deep.inside() and _deep_warships() == 0, "it sinks, and you are out")

## What an arm drops is cover, and food.
func test_eater_wrecks():
	var w := _graves()
	w.move = ""
	w.breathe = 1.0e6
	w.h.stones = []
	w.wound(0, 1.0e6)
	ok(w.h.stones.size() == 1 and (w.arms[0].hulk as Dictionary).is_empty(), "a light out: it lets the wreck go")
	_run(3.0, func(): _safe(); return false)
	var at: Vector2 = w.h.stones[0].p
	ok(w.h.rock(at) > 0.0 and at.y > 0.0, "which stays where it is of use to you")
	var t: Dictionary = w.h.wreck(at + Vector2(0, -420), Vector2(0, 800))
	t.merge({"z": 0.0, "id": "x", "t": 0.0})
	w.thrown = [t]
	_run(0.7, func(): _safe(); return w.thrown.is_empty())
	ok(w.thrown.is_empty(), "and stops one that is thrown")
	w.h.stones[0].p = w.mouth_at() + Vector2(0, 200)
	w.start("gulp", 1.0)
	_run(8.0, func(): _safe(); return w.open_t > 0.0)
	ok(w.h.stones.is_empty() and w.open_t > 4.5, "swallowed, it keeps the beast down for longer (%.1f s)" % w.open_t)

func test_eater_hunt():
	_fresh("sparrow")
	var h = g.dhunts
	for k in ["moon", "nebula", "ring", "storm", "hole", "sun"]:
		h.st().kills[k] = 1
	h.st().done = 6
	h.st().open = h.make()
	h.take()
	var o: Dictionary = h.active()
	ok(str(o.beast) == "grave" and o.reward.has("blueprint"), "a pilot who has killed the other six is sent after it")
	ok(str(g.brief.briefing(o).text).contains("wrecks") or str(g.brief.briefing(o).text).contains("dead ships"), "a briefing of its own")
	g.S.current = int(o.planet)
	g.S.player = o.site
	h.go_in()
	ok(g.deep.kind == "grave", "in you go")
	g.deep._go_out("won")
	ok(int(h.st().kills.get("grave", 0)) == 1 and h.active().is_empty(), "killed, paid and counted")

# --------------------------------------------------------- the Old Ram

## On its ground with it awake, in a big ship, so many of its stages behind you.
func _whaling(tier := 3, stage := 0, hull := "warhammer") -> Ram:
	_fresh(hull)
	g.deep.enter("ram", {"tier": tier})
	var w: Ram = g.deep.w
	w.rng.seed = 7
	w.size_up(tier)
	w.begin()
	for i in range(stage):
		for c in Ram.SETS[i]:
			w.pools[c] = 0.0
	w.p = w.phase()
	_run(12.0, func(): _safe(); return w.move != "arrive")
	return w

func test_ram_way_in():
	_fresh("warhammer")
	g.deep.enter("ram", {"tier": 1})
	var w: Ram = g.deep.w
	g.deep.auto = true
	var s := _run(60.0, func(): return w.stage == "fight")
	ok(g.deep.inside() and w.stage == "fight" and s > 12.0, "through the broken whalers in %.0f s" % s)
	ok(g.deep.tries == g.deep.TRIES, "alive")
	g.deep.auto = false
	g.input_dir = Vector2.ZERO

func test_ram_moves():
	var stuck: Array = []
	var seen: Array = []
	for p in range(3):
		var w := _whaling(3, p)
		for q in Ram.SEQS[p]:
			for k in q:
				if "%s/%d" % [k, p] in seen:
					continue
				seen.append("%s/%d" % [k, p])
				w.start(k, 1.0)
				var s := _run(45.0, func(): _safe(); return w.move == "")
				if s >= 44.9 or s < 0.7 or w.stage != "fight" or w.v2(w.head).length() > 3200.0:
					stuck.append("%s/%d %.1f s, ms %d, %s" % [k, p, s, w.ms, w.head])
				w.done(0.0)
		g.deep._go_out("left")
	ok(stuck.is_empty(), "%d moves begin and end in all three stages %s" % [seen.size(), stuck])

## Fire held, she turns her side to it and all her guns go off.
func test_ram_broadside():
	for hull in ["warhammer", "margrave", "worldbreaker"]:
		var w := _whaling(3, 0, hull)
		w.move = "still"
		w.lay(Vector3(500, -330, 0), Vector3(1, 0, 0))
		w._shape(0.0)
		w._targets()
		g.S.player = g.deep.AT + Vector2(80, 90)
		g.S.velocity = Vector2.ZERO
		g.S.facing = -PI / 2                             # nose on
		w.charge = Ram.CHARGE
		w.fired = 0
		var hp: float = w.hp
		var most := 0
		var s := 0.0
		while s < 5.0 and w.fired == 0:
			w.move = ""
			w.breathe = 1.0e6
			w.lay(Vector3(500, -330, 0), Vector3(1, 0, 0))
			g.S.velocity = Vector2.ZERO
			g.combat.step_player(int(g.S.current), DT, true)
			g.dogfight.trigger_held = true
			g.ship.fly(Vector2.ZERO, DT)
			w._guns(DT)
			s += DT
		var off := absf(wrapf(float(g.S.facing), -PI, PI))
		ok(w.fired == 1 and minf(off, PI - off) < 0.9, "%s: her side is round to it after %.1f s" % [hull, s])
		ok(w.volley.size() + g.dogfight.b_pos.size() >= int(Ram.GUNS[w.cls()]) and is_equal_approx(float(w.volley[0].k), 2.0) if not w.volley.is_empty() else false, "rested guns, a full broadside")
		g.dogfight.trigger_held = false
		for i in range(90):
			w.lay(Vector3(500, -330, 0), Vector3(1, 0, 0))
			w._shape(0.0)
			most = maxi(most, g.dogfight.b_pos.size())
			w._guns(DT)
			g.dogfight.step(int(g.S.current), DT) if g.dogfight.has_method("step") else null
			g.deep._shots()
		ok(hp - w.hp > 1.0, "which it feels (%.0f of %.0f)" % [hp - w.hp, w.top])
		g.deep._go_out("left")

## A wreck in the way of its charge.
func test_ram_wrecks():
	var w := _whaling()
	w.lay(Vector3(-900, 0, 0), Vector3(1, 0, 0))
	w.h.stones = [w.h.wreck(Vector2(-150, 0), Vector2.ZERO, 0)]
	g.S.player = g.deep.AT + Vector2(260, 0)
	w.start("ram", 1.0)
	_run(12.0, func():
		_safe()
		g.S.player = g.deep.AT + Vector2(260, 0)
		return w.move == "dazed")
	ok(w.move == "dazed" and not w.h.stones.any(func(s): return (s.p as Vector2).distance_to(Vector2(-150, 0)) < 60.0), "it runs into the wreck you are behind")
	_run(1.0, func(): _safe(); return w.open_t > 0.0)
	ok(w.open_t > 3.0, "and lies open for %.1f s" % w.open_t)
	w = _whaling(3, 1)
	w.lay(Vector3(-700, 0, 0), Vector3(1, 0, 0))
	w.h.stones = []
	g.S.player = g.deep.AT + Vector2(200, 0)
	w.start("ram", 1.0)
	_run(10.0, func(): _safe(); return w.ms == 1)
	ok(w.struck(w.v2(w.line[1])) == Ram.HEAD and w.tender(Ram.HEAD), "its cracked brow is bare as it winds up")
	w.shot(Ram.HEAD, w.dps * 3.0)
	ok(w.move == "dazed", "and enough guns on it turn the charge")

func test_ram_wounds():
	var w := _whaling()
	w.move = ""
	w.breathe = 1.0e6
	var gold: Array = w.goals.now()
	ok(w.left() == 6 and gold == Ram.SETS[0] and int(gold[1]) - int(gold[0]) == 3, "six star clusters, two of them gold, one on each side")
	ok(w.targets.filter(func(s): return not s.disabled).size() <= 1, "and only the one on your side to aim at")
	var hp: float = w.hp
	w.shot(5, 20.0)
	var little := hp - w.hp
	hp = w.hp
	w.shot(int(gold[0]), 20.0)
	ok(little < 3.0 and hp - w.hp > 15.0, "a gold groove takes a shot in full, another shrugs (%.1f, %.1f)" % [hp - w.hp, little])
	w.lay(Vector3(300, 0, 0), Vector3(1, 0, 0))
	for i in range(30):
		w._shape(0.1)
	for c in gold:
		ok(w.struck(w.spot_at(c)) == c, "a round finds groove %d" % c)
	ok(w.struck(Vector2(0, 640)) == -2, "and misses past it")
	for c in gold:
		w.wound(c, 1.0e6)
	ok(w.left() == 4 and w.goals.owed, "with the second gone it is owed a fall")
	w.breathe = 0.0
	var s := _run(12.0, func(): _safe(); return w.goals.down)
	ok(w.goals.down and w.move == "spent", "it lies open after %.1f s" % s)
	for i in range(40):
		w.shot(Ram.SPOTS, 1.0e6)
	ok(w.left() == 3, "where any shot counts, one groove ahead at most (%d left)" % w.left())
	_run(20.0, func(): _safe(); return w.p == 1 and w.move == "")
	ok(w.p == 1 and w.goals.now().size() == 1, "and the next stage begins")
	for c in range(6):
		w.pools[c] = 0.0 if c < 5 else 1.0
	w.p = 2
	w.goals.up()
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	w.wound(5, 1.0e6)
	ok(w.stage == "dying", "its last light goes")
	_run(25.0)
	ok(end.how == "won" and not g.deep.inside() and _deep_warships() == 0, "it goes down, and you are out")

## It takes a big ship, and she lends none.
func test_ram_hunt():
	_fresh("sparrow")
	var h = g.dhunts
	g.S.hull_owned = [_hull("sparrow")]
	for k in h.BEASTS:
		h.st().kills[k] = 1 if k != "ram" else 0
	h.st().done = 8
	ok(h.next_beast() != "ram", "she doesn't send you after it while you own nothing big")
	g.S.hull_owned.append(_hull("warhammer"))
	ok(h.next_beast() == "ram", "and does once you do")
	h.st().open = h.make(-1, "moon")
	h._second()
	ok(str(h.st().other.beast) == "ram" and h._offer().contains("one for a big one"), "next to a small ship's hunt she says which is which")
	g.S.hull_owned = [_hull("sparrow")]
	h._second()
	ok(str(h.st().other.beast) != "ram", "and it is never the second one without a big ship")
	g.S.hull_owned.append(_hull("warhammer"))
	h.st().other = {}
	h.st().open = h.make()
	h.take()
	var o: Dictionary = h.active()
	ok(str(o.beast) == "ram" and str(g.brief.briefing(o).text).contains("whal"), "a briefing of its own")
	g.S.current = int(o.planet)
	g.S.player = o.site
	ok(not h.fits(o) and str(h.prompt().held) != "" and not h.go_in() and not g.deep.inside(), "a small ship is turned back at the edge")
	g.S.hull_id = _hull("warhammer")
	g.rebuild_all()
	g.ship.compute()
	ok(h.fits(o) and str(h.prompt().held) == "", "a big one is not")
	h.go_in()
	ok(g.deep.kind == "ram" and g.deep.own.is_empty(), "in you go, in your own ship")
	g.deep._go_out("won")
	ok(int(h.st().kills.get("ram", 0)) == 1 and h.active().is_empty(), "killed, paid and counted")

# ------------------------------------------------------- the Squatter

## In its yard with it awake, in a big ship, so many of its stages behind you.
func _yard(tier := 3, stage := 0) -> Squat:
	_fresh("warhammer")
	g.deep.enter("squat", {"tier": tier})
	var w: Squat = g.deep.w
	w.rng.seed = 7
	w.size_up(tier)
	w.begin()
	for i in range(stage):
		for c in Squat.SETS[i]:
			w.pools[c] = 0.0
	w.p = w.phase()
	_run(12.0, func(): _safe(); return w.move != "arrive")
	if stage == 2:
		w.start("reel")
		_run(6.0, func(): _safe(); return w.move == "")
	return w

func test_squat_way_in():
	_fresh("warhammer")
	g.deep.enter("squat", {"tier": 1})
	var w: Squat = g.deep.w
	g.deep.auto = true
	var s := _run(60.0, func(): return w.stage == "fight")
	ok(g.deep.inside() and w.stage == "fight" and s > 12.0, "over the old base in %.0f s" % s)
	ok(g.deep.tries == g.deep.TRIES and w.pull > 0.9, "alive, and it is in its cave")
	g.deep.auto = false
	g.input_dir = Vector2.ZERO
	_run(8.0, func(): _safe(); return w.move != "arrive")
	ok(w.pull < 0.1 and not w.denned and w.mouth.y > w.h.FRONT, "until it comes out, ship and all")

func test_squat_moves():
	var stuck: Array = []
	var seen: Array = []
	for p in range(3):
		var w := _yard(3, p)
		for q in Squat.SEQS[p] + [["stuck"]]:
			for k in q:
				if "%s/%d" % [k, p] in seen:
					continue
				seen.append("%s/%d" % [k, p])
				w.start(k, 1.0)
				var s := _run(45.0, func(): _safe(); return w.move == "")
				if s >= 44.9 or s < 0.7 or w.stage != "fight" or w.at.length() > 1400.0 or w.pull > 0.99:
					stuck.append("%s/%d %.1f s, ms %d, %s" % [k, p, s, w.ms, w.at])
				w.done(0.0)
				_run(0.6, func(): _safe(); return false)
		g.deep._go_out("left")
	ok(stuck.is_empty(), "%d moves begin and end in all three stages %s" % [seen.size(), stuck])

## Into its cave and out again: it can't be shot there, so it may not be for long.
func test_squat_den():
	for p in range(3):
		var w := _yard(3, p)
		w.put_down(Vector2(250, 0), 2.4, 0.0)
		w.start("den", 1.0)
		var shut := [0.0, 0.0]
		var seen := {}
		_run(30.0, func():
			_safe()
			seen[w.ms] = int(seen.get(w.ms, 0)) + 1
			var hid := range(w.SPOTS).filter(func(i): return w.alive(i) and w.shows(i)).all(func(i): return w.covered(i))
			shut[0] = float(shut[0]) + DT if hid else 0.0
			shut[1] = maxf(shut[1], shut[0])
			return w.move != "den")
		ok(w.move == "stuck" and float(shut[1]) > 1.0 and float(shut[1]) < 7.0, "stage %d: no hole to shoot at for %.1f s, then its claw sticks (%s)" % [p + 1, shut[1], w.move])
		ok(not w.denned and w.mouth.y > w.h.FRONT and seen.has(3), "it struck out of the cave, and all of it is outside again, its ship's mouth at %.0f" % w.mouth.y)
		g.deep._go_out("left")

## Its limbs in the world: [what, a, b, how thick].
func _squat_limbs(w: Squat) -> Array:
	var B := Squat.Body
	var at := w.v3(w.at, w.high)
	var x := w.axes()
	var out: Array = []
	for i in range(4):
		var q := B.leg(at, x, i, w.feet[i].p)
		for j in range(3):
			out.append(["leg%d" % i, q[j], q[j + 1], [19.0, 16.0, 11.0][j]])
	for i in range(2):
		var H: Dictionary = w.hands[i]
		var q := B.arm(at, x, i, w.out_of(H.p))
		var k: float = [1.0, 0.62][i]
		out.append(["arm%d" % i, q[0], q[1], 27.0 * k])
		out.append(["arm%d" % i, q[1], q[2], 36.0 * k])
		out.append(["arm%d" % i, q[2], q[2] + x * (H.way as Vector3) * 150.0 * k, 58.0 * k])
	return out

## No claw goes through a leg or the other claw, and no leg through another, whatever it does.
func test_squat_limbs():
	var worst := {}
	for p in range(3):
		var w := _yard(3, p)
		for k in ["snap", "stuck", "swing", "drum", "hide", "den"] if p < 2 else ["snap", "drum", "clutch", "den"]:
			w.start(k, 1.0)
			_run(14.0, func():
				_safe()
				if w.pull < 0.05 and not (w.move == "clutch" and w.ms == 3):
					var L := _squat_limbs(w)
					for i in range(L.size()):
						for j in range(i):
							if L[i][0] != L[j][0]:
								var n: Array = Geometry3D.get_closest_points_between_segments(L[i][1], L[i][2], L[j][1], L[j][2])
								var deep: float = float(L[i][3]) + float(L[j][3]) - (n[0] as Vector3).distance_to(n[1])
								var key := "%s/%d %d %s %s" % [k, p, w.ms, L[j][0], L[i][0]]
								if deep > float(worst.get(key, 6.0)):
									worst[key] = deep
				return w.move == "")
			w.done(0.0)
			_run(0.6, func(): _safe(); return false)
		g.deep._go_out("left")
	ok(worst.is_empty(), "its claws and legs keep clear of each other %s" % worst)

## Its feet stay where they are put, its ship trails behind it, and its hands stay on their arms.
func test_squat_walk():
	var w := _yard()
	w.move = ""
	w.breathe = 1.0e6
	w.put_down(Vector2(-300, -200), 0.0, 0.0)
	var slid := 0.0
	var steps := 0
	var turned := 0.0
	for i in range(600):
		var was: Array = w.feet.map(func(f): return [f.p, f.u])
		var a: float = w.way
		_safe()
		g.S.player = g.deep.AT + Vector2(500, 420)
		_run(DT * 0.5)
		for k in range(4):
			if float(was[k][1]) >= 1.0 and float(w.feet[k].u) >= 1.0:
				slid = maxf(slid, (w.feet[k].p as Vector3).distance_to(was[k][0]))
			elif float(was[k][1]) >= 1.0:
				steps += 1
		turned = maxf(turned, absf(wrapf(w.way - a, -PI, PI)))
	ok(slid < 0.01 and steps > 8, "it walks: %d steps, and no foot slides (%.2f)" % [steps, slid])
	ok(w.way > 0.15 and turned < 0.05, "its ship comes round behind it, slowly (%.2f)" % w.way)
	ok(w.mouth.distance_to(w.at - w.ahead() * w.gap()) < 1.0, "and stays on its back")
	var far := 0.0
	for i in range(2):
		var q: Dictionary = w.hands[i]
		var hand: Vector3 = w.out_of(q.p)
		var L: Array = Squat.Body.arm(w.v3(w.at, w.high), w.axes(), i, hand)
		far = maxf(far, (L[2] as Vector3).distance_to(hand))
	ok(far < 1.0, "both hands are within its arms' reach (%.1f off)" % far)

## What its fight does to the station, and the station to you.
func test_squat_yard():
	var w := _yard()
	w.put_down(Vector2(-200, -150), 0.6, 0.0)
	var n: int = w.h.broken.size()
	g.S.player = g.deep.AT + Vector2(250, 150)
	w.start("snap", 1.0)
	_run(10.0, func(): _safe(); return w.move == "stuck")
	ok(w.move == "stuck", "a claw that misses you sticks in the deck")
	_run(0.5, func(): _safe(); return false)
	ok(w.h.broken.size() >= n and w.open_t > 2.0, "and it lies open for %.1f s" % w.open_t)
	w.done(1.0e6)
	w.h.stones = []
	w.h.live = []
	var e: Array = w.h.ends(0, 1)
	for at in [[Vector2(0, (e[0] as Vector2).y), true], [Vector2(0, (e[0] as Vector2).y + 150.0), false]]:
		w.at = Vector2(-650, -400)
		w.mouth = Vector2(-1200, -400)
		g.deep.landed = {}
		g.deep.hurts = []
		g.deep.safe_t = 0.0
		g.S.player = g.deep.AT + (at[0] as Vector2)
		g.S.facing = 0.0
		g.S.velocity = Vector2.ZERO
		w.wake(0, 1, 0.05, "arc")
		w._lines(0.1)
		ok(g.deep.hurts.is_empty() != bool(at[1]), "a live line %s" % ("shocks a ship across it" if at[1] else "lets one between two of them be"))
	# its ship knocks wrecks about
	w.put_down(Vector2(0, -100), 0.0, 0.0)
	w.h.stones = [w.h.wreck(Vector2(-150, -420), Vector2.ZERO, 0)]
	g.S.player = g.deep.AT + Vector2(230, 260)
	w.start("swing", 1.0)
	_run(12.0, func(): _safe(); return w.h.stones.any(func(s): return s.has("id")) or w.move == "")
	ok(w.h.stones.any(func(s): return s.has("id")), "its ship swings round and throws a wreck")

## Your ship in its claws: broadsides or a dash make it let go.
func test_squat_clutch():
	for how in ["fire", "dash"]:
		var w := _yard(3, 2)
		ok(w.torn and w.mouth.distance_to(w.at - w.ahead() * w.gap()) < 1.0, "two more holes in its ship, and it is still in it")
		w.put_down(Vector2(0, -300), PI / 2, 0.0)
		g.S.player = g.deep.AT + Vector2(20, 220)
		g.S.velocity = Vector2.ZERO
		w.start("clutch", 1.0)
		_run(8.0, func(): g.deep.safe_t = 0.0; g.S.flag_hp = g.combat.flag_max(); return w.ms >= 3)
		ok(w.ms == 3, "it has hold of you")
		if how == "fire":
			g.dogfight.trigger_held = true
			_run(3.4, func(): g.deep.safe_t = 0.0; g.S.flag_hp = g.combat.flag_max(); w.battery(10.0, DT); return w.ms != 3)
			g.dogfight.trigger_held = false
		else:
			_run(0.7, func(): g.deep.safe_t = 0.0; return false)
			g.deep.safe_t = g.deep.DASH_SAFE
			_run(0.2, func(): return w.ms != 3)
		ok(w.ms == 5 and w.open_t > 2.0, "%s throws it off, and it lies open" % how)
		g.deep._go_out("left")

func test_squat_wounds():
	var w := _yard()
	w.move = ""
	w.breathe = 1.0e6
	w.put_down(Vector2(0, -100), 0.0, 0.0)
	var gold: Array = w.goals.now()
	ok(w.left() == 6 and gold == Squat.SETS[0] and Squat.Body.hole_side(gold[0]) != Squat.Body.hole_side(gold[1]), "six soft places, two of them its turn, one on each side")
	g.S.player = g.deep.AT + Vector2(-300, 300)
	w._targets()
	ok(w.targets.filter(func(s): return not s.disabled).size() == 1, "and only the one on your side to aim at")
	var hp: float = w.hp
	w.shot(1, 20.0)
	var little := hp - w.hp
	hp = w.hp
	w.shot(int(gold[0]), 20.0)
	ok(little < 3.0 and hp - w.hp > 11.0, "one that is lit takes a good part of a shot, another shrugs (%.1f, %.1f)" % [hp - w.hp, little])
	for c in range(4):
		var side: Vector2 = w.ahead().rotated(PI / 2) * Squat.Body.hole_side(c)
		ok(w.struck(w.mouth - w.ahead() * float(Squat.Body.HOLES[c][0]) * Squat.U + side * 100.0) == c, "a round from its side finds hole %d" % c)
	ok(w.struck(w.v2(w.tip())) == Squat.HAND and w.struck(Vector2(0, 640)) == -2, "its claw stops one, and one past it misses")
	for c in gold:
		w.wound(c, 1.0e6)
	ok(w.left() == 4 and w.goals.owed, "with the second gone it is owed a fall")
	w.breathe = 0.0
	var s := _run(12.0, func(): _safe(); return w.goals.down)
	ok(w.goals.down and w.move == "hide", "it lies open after %.1f s" % s)
	for i in range(40):
		w.shot(Squat.SPOTS, 1.0e6)
	ok(w.left() == 3, "where any shot counts, one ahead at most (%d left)" % w.left())
	_run(20.0, func(): _safe(); return w.p == 1 and w.move == "")
	ok(w.p == 1 and w.goals.now().size() == 1 and not w.torn, "and the next stage begins")
	w.start("hide", 1.0)
	_run(3.0, func(): _safe(); return not w.shells.is_empty())
	ok(not w.shells.is_empty(), "its ship's guns fire now")
	w.done(0.0)
	for c in w.goals.now():
		w.wound(c, 1.0e6)
	w.breathe = 0.0
	_run(30.0, func(): _safe(); return w.torn and w.move == "")
	ok(w.p == 2 and w.torn and w.goals.now() == Squat.SETS[2] and w.gap() > 0.0, "with four gone it bursts two more holes in the ship, and stays in it")
	w.goals.up()
	w.wound(4, 1.0e6)
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	w.wound(5, 1.0e6)
	ok(w.stage == "dying", "the last of them bursts")
	_run(25.0)
	ok(end.how == "won" and not g.deep.inside() and _deep_warships() == 0, "it dies with its door shut, and you are out")

## Another that takes a big ship, and of the two the one you have killed least comes first.
func test_squat_hunt():
	_fresh("warhammer")
	var h = g.dhunts
	g.S.hull_owned = [_hull("warhammer")]
	for k in h.BEASTS:
		h.st().kills[k] = 1 if k != "squat" else 0
	h.st().done = 9
	ok(h.next_beast() == "squat", "she sends you after it")
	h.st().open = h.make()
	h.take()
	var o: Dictionary = h.active()
	ok(str(o.beast) == "squat" and str(g.brief.briefing(o).text).contains("cave"), "a briefing of its own")
	g.S.current = int(o.planet)
	g.S.player = o.site
	ok(h.fits(o) and h.go_in() != false and g.deep.kind == "squat", "in you go, in your own ship")
	var had := float(g.S.credits)
	g.deep._go_out("won")
	ok(int(h.st().kills.get("squat", 0)) == 1 and h.active().is_empty() and float(g.S.credits) >= had + float(o.reward.credits) * 0.9, "killed, paid and counted")
	g.museum._sweep(false)
	ok(g.once.dead("squat") and g.museum.has("giants", "squat") and h.next_beast() != "squat", "dead for good, its figure and keepsake in the museum, and she never sends you after it again")

# -------------------------------------------------------- the Moon drinker

## On its moon with it awake, so many of its arms cut.
func _wound(tier := 2, broken := 0) -> Drinker:
	_fresh("sparrow")
	g.deep.enter("wound", {"tier": tier})
	var w: Drinker = g.deep.w
	w.rng.seed = 7
	w.size_up(tier)
	w.begin()
	for c in range(broken):
		w.pools[c] = 0.0
	w.p = w.phase()
	_run(12.0, func(): _safe(); return w.move != "arrive")
	return w

func test_drinker_way_in():
	_fresh("sparrow")
	g.deep.enter("wound", {"tier": 1})
	var w: Drinker = g.deep.w
	g.deep.auto = true
	var s := _run(60.0, func(): return w.stage == "fight")
	ok(g.deep.inside() and w.stage == "fight" and s > 12.0 and w.h.near == 1.0, "down to the moon in %.0f s" % s)
	ok(g.deep.tries == g.deep.TRIES, "alive")
	g.deep.auto = false
	g.input_dir = Vector2.ZERO
	_run(6.0, func(): _safe(); return w.move != "arrive")

func test_drinker_moves():
	var stuck: Array = []
	var seen: Array = []
	for p in range(3):
		var w := _wound(2, p * 2)
		for o in Drinker.SEQS[p] + [["flood"]]:
			for k in o:
				if "%s/%d" % [k, p] in seen:
					continue
				seen.append("%s/%d" % [k, p])
				w.fill = 0.3
				w.start(k, 1.0)
				var s := _run(30.0, func(): _safe(); return w.move == "")
				if s >= 29.9 or s < 0.7 or w.stage != "fight" or w.q.distance_to(Drinker.HOME) > 700.0:
					stuck.append("%s/%d %.1f s, ms %d" % [k, p, s, w.ms])
				w.done(0.0)
		g.deep._go_out("left")
	ok(stuck.is_empty(), "%d moves begin and end in all three phases %s" % [seen.size(), stuck])

func test_drinker_wounds():
	var w := _wound()
	ok(w.left() == 6 and w.targets.filter(func(s): return not s.disabled).size() == 2, "six arms, two of them gold")
	w.move = ""
	w.breathe = 1.0e6
	var hp: float = w.hp
	w.shot(3, 20.0)
	var little := hp - w.hp
	hp = w.hp
	w.shot(1, 20.0)
	ok(little < 3.0 and hp - w.hp > 15.0, "a gold arm takes a shot in full, another shrugs (%.1f, %.1f)" % [hp - w.hp, little])
	ok(w.struck(w.spot_at(1)) == 1 and w.struck(w.middle()) == Drinker.SPOTS and w.struck(Vector2(0, 640)) == -2, "a round finds the arm it hits")
	for c in range(2):
		w.wound(c, 1.0e6)
	ok(w.left() == 4 and w.goals.owed, "with the second cut it is owed a fall")
	w.breathe = 0.0
	var s := _run(8.0, func(): _safe(); return w.goals.down)
	ok(w.goals.down and w.move == "drink", "it sits down in its hole after %.1f s" % s)
	for i in range(40):
		w.shot(Drinker.SPOTS, 1.0e6)
	ok(w.left() == 3, "where any shot counts, one arm ahead at most (%d left)" % w.left())
	_run(20.0, func(): _safe(); return w.p == 1 and w.move == "")
	ok(w.p == 1 and w.goals.now() == [3] and w.h.open_to > 0.3, "and the next stage begins, the moon further apart")
	for c in range(6):
		w.pools[c] = 0.0 if c < 5 else 1.0
	w.p = 2
	w.goals.up()
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	w.wound(5, 1.0e6)
	ok(w.stage == "dying", "its last arm is through")
	_run(25.0)
	ok(end.how == "won" and not g.deep.inside() and _deep_warships() == 0, "it comes down, and you are out")

## It fills as it drinks, less with an arm cut, and runs over when it is full.
func test_drinker_fill():
	var w := _wound()
	w.fill = 0.3
	w.start("drink", 1.0)
	_run(12.0, func(): _safe(); return w.move == "")
	var two := w.fill - 0.3
	ok(two > 0.12, "drinking fills its dome (%.2f)" % two)
	w.pools[0] = 0.0
	w.fill = 0.3
	w.start("drink", 1.0)
	_run(12.0, func(): _safe(); return w.move == "")
	ok(w.fill - 0.3 < two * 0.7, "one arm fills it half as fast (%.2f)" % (w.fill - 0.3))
	var was := w.fill
	w.wound(1, w.pools[1] * 0.5)
	ok(w.fill < was, "a wound lets some out")
	w.move = ""
	w.fill = 1.0
	w.breathe = 0.0
	for r in [[Vector2(0, 170), false], [Vector2(0, 560), true]]:
		w.fill = 1.0
		w.done(0.0)
		w.move = ""
		g.deep.hurts = []
		_run(9.0, func():
			g.S.player = g.deep.AT + r[0]
			g.S.velocity = Vector2.ZERO
			g.S.flag_hp = g.combat.flag_max()
			g.deep.safe_t = 0.0
			return w.move == "flood" and w.ms == 2)
		ok(w.move == "flood" and g.deep.hurts.any(func(x): return x[0] == "flood") == r[1], "full, it runs over: %s" % ("out here it meets you" if r[1] else "right under it you are dry"))
	ok(w.fill < 0.3, "and then it is empty")

func test_drinker_hunt():
	_fresh("sparrow")
	var h = g.dhunts
	for k in ["moon", "nebula", "ring", "storm", "hole", "sun", "grave"]:
		h.st().kills[k] = 1
	h.st().done = 7
	h.st().open = h.make()
	h.take()
	var o: Dictionary = h.active()
	ok(str(o.beast) == "wound" and o.reward.has("blueprint"), "a pilot who has killed the other seven is sent after it")
	ok(str(g.brief.briefing(o).text).contains("moon"), "a briefing of its own")
	g.S.current = int(o.planet)
	g.S.player = o.site
	h.go_in()
	ok(g.deep.kind == "wound", "in you go")
	g.deep._go_out("won")
	ok(int(h.st().kills.get("wound", 0)) == 1 and h.active().is_empty(), "killed, paid and counted")

## In the ring of the Chain, with so many of its lights out.
func _ring(tier := 2, broken := 0) -> Chain:
	_fresh("sparrow")
	g.deep.enter("chain", {"tier": tier})
	var w: Chain = g.deep.w
	w.rng.seed = 7
	w.begin()
	for c in range(broken):
		w.pools[c] = 0.0
	w.p = w.phase()
	_run(12.0, func(): _safe(); w.quiet = 0.0; return w.move != "arrive")
	return w

## Beside it in open space.
func _drifter(hull := "sparrow"):
	_fresh(hull)
	g.odd.loose.clear()
	g.drifter.come("%d:test" % int(g.S.current), Vector2(2600, 300))
	g.S.velocity = Vector2.ZERO
	return g.drifter

func test_chain_met():
	_fresh()
	var some := 0
	for wi in range(g.db.planets.size()):
		some += 0 if g.drifter.where(wi).is_empty() else 1
	ok(some > 0 and some < g.db.planets.size() / 2, "it is by a few planets at a time (%d of %d)" % [some, g.db.planets.size()])
	var f = _drifter()
	ok(f.marks(int(g.S.current)).is_empty(), "not on the map until you have seen it")
	g.S.player = f._flat(f.line[60]) + Vector2(40, 0)
	g.S.energy = 1.0
	var hull: float = g.S.flag_hp
	for i in range(60 * 14):
		g.S.velocity = Vector2.ZERO
		f.step(DT)
	ok(f.marks(int(g.S.current)).size() == 1, "on the map once you have")
	ok(f.here() and not g.deep.inside() and g.S.flag_hp == hull, "it does you no harm")
	ok(float(g.S.energy) > float(g.ship.st.capacitor) * 0.5, "its light fills your energy")
	ok(g.odd.loose.filter(func(q): return q.k == "chainpearl").size() == 1, "one pearl for lying still by it, and no more")
	g.odd.loose.clear()

func test_chain_anger():
	var f = _drifter()
	var a: Vector2 = f._flat(f.line[60])
	ok(not f.struck(a + Vector2(900, 900), a + Vector2(910, 900), 1.0), "a shot past it is nothing to it")
	f.off = 200.0
	for i in range(f.ANGER - 1):
		f.struck(a - Vector2(20, 0), a + Vector2(20, 0), 1.0)
	ok(f.hits == f.ANGER - 1 and not g.deep.inside(), "it puts up with a few")
	for i in range(60 * 6):
		f.step(DT)
	ok(f.hits == 0, "and forgets them")
	f.off = 200.0
	a = f._flat(f.line[60])                      # (it has drifted on)
	for i in range(f.ANGER):
		f.struck(a - Vector2(20, 0), a + Vector2(20, 0), 1.0)
	ok(g.deep.inside() and g.deep.kind == "chain", "go on and it closes round you")
	g.deep._go_out("won")
	ok(int(f.st().won) == 1 and not f.here() and f.st().gone != "", "it is gone from there afterwards")
	ok(g.odd.loose.filter(func(q): return q.k == "chainpearl").size() == 3, "three pearls")
	g.odd.loose.clear()
	var big := -1
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).cls) == "L":
			big = i
			break
	f = _drifter(str(g.db.hull(big).key))
	f.off = 200.0
	a = f._flat(f.line[60])
	for i in range(f.ANGER):
		f.struck(a - Vector2(20, 0), a + Vector2(20, 0), 1.0)
	ok(f.sinking and not g.deep.inside(), "from a big ship it sinks away")
	g.S.player = f.c
	for i in range(60 * 6):
		f.step(DT)
	ok(not f.here(), "until it is gone")

func test_chain_moves():
	var stuck: Array = []
	var seen: Array = []
	for p in range(3):
		var w := _ring(2, p * 2)
		for o in Chain.SEQS[p]:
			for k in o:
				if "%s/%d" % [k, p] in seen:
					continue
				seen.append("%s/%d" % [k, p])
				w.start(k, 1.0)
				var s := _run(30.0, func(): _safe(); w.quiet = 0.0; g.S.player = g.deep.AT + w.me().limit_length(400.0); return w.move == "")
				if s >= 29.9 or s < 0.7 or w.stage != "fight" or w.v2(w.hq).length() > 1100.0:
					stuck.append("%s/%d %.1f s, ms %d, %s" % [k, p, s, w.ms, w.stage])
				w.done(0.0)
		g.deep._go_out("left")
	ok(stuck.is_empty(), "%d moves begin and end in all three phases %s" % [seen.size(), stuck])

## Stop shooting, and so does it.
func test_chain_calm():
	var w := _ring()
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	var s := _run(40.0, func(): _safe(); return w.stage == "calm")
	ok(w.stage == "calm" and s > 8.0 and s < 30.0, "it lets you go after %.0f s without a shot" % s)
	_run(20.0, func(): _safe())
	ok(end.how == "calm" and not g.deep.inside(), "and you are out (%s)" % end.how)

## Its body holds you in, but not where its threads are dead.
func test_chain_gap():
	var w := _ring(2, 1)
	w.move = ""
	w.breathe = 1.0e6
	for bell in [Chain.LIT[0], Chain.LIT[0] + 12]:
		var u: float = Chain.Body.bell_u(bell)
		g.S.player = g.deep.AT + w.v2(Chain.Body.at(w.line, u)) * 0.6
		for i in range(60 * 3):
			_safe()
			w.quiet = 0.0
			if not g.deep.inside():
				break
			g.S.velocity = w.v2(Chain.Body.at(w.line, u)).normalized() * 380.0
			g.sim_step(DT)
		var out: bool = not g.deep.inside() or w.me().length() > 1000.0
		ok(out == (bell == Chain.LIT[0]), "bell %d: %s" % [bell, "out through the gap" if out else "it holds"])
		if not g.deep.inside():
			w = _ring(2, 1)
			w.move = ""
			w.breathe = 1.0e6

func test_chain_bells():
	var w := _ring()
	ok(w.left() == 6 and w.targets.filter(func(s): return not s.disabled).size() == 2, "five bells and a heart, two of them gold")
	w.move = ""
	w.breathe = 1.0e6
	var hp: float = w.hp
	w.shot(3, 20.0)
	var little := hp - w.hp
	hp = w.hp
	w.shot(1, 20.0)
	ok(little < 3.0 and hp - w.hp > 15.0, "a gold bell takes a shot in full, another shrugs (%.1f, %.1f)" % [hp - w.hp, little])
	ok(w.struck(w.spot_at(1)) == 1 and w.struck(Vector2.ZERO) == -2, "a round finds the bell it hits")
	w.wound(0, 1.0e6)
	ok(w.dead().size() == 3, "with a bell out the threads either side are dead")
	w.wound(1, 1.0e6)
	ok(w.left() == 4 and w.goals.owed, "with the second out it is owed a fall")
	w.breathe = 0.0
	var s := _run(12.0, func(): _safe(); w.quiet = 0.0; return w.goals.down)
	ok(w.goals.down and w.move == "draw", "it hangs slack after %.1f s" % s)
	_run(30.0, func(): _safe(); w.quiet = 0.0; return w.p == 1 and w.move == "")
	ok(w.p == 1 and w.goals.now().size() == 2, "and the next stage begins")
	for c in range(6):
		w.pools[c] = 0.0 if c < 5 else 1.0
	w.p = 2
	w.goals.up()
	var end := {"how": ""}
	g.deep.on_end = func(how): end.how = how
	w.wound(5, 1.0e6)
	ok(w.stage == "dying", "its last light is out")
	_run(25.0)
	ok(end.how == "won" and not g.deep.inside() and _deep_warships() == 0, "it comes apart, and you are out")

## Stands in for the drawing: takes down where every part of it is put, and how much its way of
## moving changes from one frame to the next (a jump is a big change).
class Watcher:
	const Chain := preload("res://src/galaxy/deep/chain_body.gd")
	var glass := false
	var gild := 0.0
	var view_tan := 0.9
	var real
	var no := 0
	var parts := {}
	var was := {}
	var worst := {}                   # {part: [how much, what it was doing]}
	var doing := ""

	func near(p: Vector3) -> float:
		return p.y

	func sprite(what: String):
		return real.sprite(what)

	var starry := false
	func put_limb(what: String, at: Vector3, way: Basis, _pivot := Vector3.ZERO, scale := 1.0, _flash := 0.0, _order = null, _ground := -INF, _upto := INF, _livery := 0.0, _bent := [], _on := []):
		var part := what.trim_prefix(Chain.N).get_slice("_", 0)
		var tip := at + way.x * (Chain.STING * Chain.VOX * scale if part == "sting" else 60.0 if part in ["bell", "head"] else 0.0)
		if part == "sting" or part == "tuft":        # (a bell that is out has no skin, so count by its threads)
			no += 1
			parts = {}
		parts[part] = int(parts.get(part, 0)) + 1
		var key := "%s %d %d" % [part, no, parts[part]]
		var old: Array = was.get(key, [])
		if old.size() == 2:
			var much: float = (tip - (old[0] as Vector3) - (old[1] as Vector3)).length()
			if much > float(worst.get(part, [0.0])[0]):
				worst[part] = [much, doing]
		was[key] = [tip, tip - (old[0] as Vector3)] if old.size() > 0 else [tip]

	func frame(body: Dictionary, what: String):
		no = 0
		parts = {}
		doing = what
		Chain.draw(self, body)

## Nothing of it jumps, in open space or in the ring.
func test_chain_smooth():
	var v := Watcher.new()
	v.real = load("res://src/art/voxel.gd").new(null)
	var f = _drifter()
	for i in range(60 * 20):
		g.S.player = f.c + Vector2(500 - i * 0.5, 120)
		if i == 700:
			f._hit()
		f.step(DT)
		v.frame(f.look(), "%.1f s" % (i * DT))
	ok(v.worst.size() > 6 and v.worst.values().all(func(q): return q[0] < 3.0), "in open space no part of it jerks %s" % v.worst)
	for p in range(3):
		var w := _ring(2, p * 2)
		v.was = {}
		v.worst = {}
		g.deep.auto = true
		_run(22.0, func(): _safe(); w.quiet = 0.0; v.frame(w.look(), "%s/%d %.2f" % [w.move, w.ms, w.mt]); return false)
		g.deep.auto = false
		g.input_dir = Vector2.ZERO
		var far: Array = v.worst.keys().filter(func(k): return v.worst[k][0] > (70.0 if k == "sting" else 14.0))      # (the threads lash)
		if v.worst.get("sting", [0.0])[0] < 140.0 and w.dead().size() > p * 6:
			far.erase("sting")                           # (a bell went out: its threads fall limp at once)
		ok(far.is_empty(), "nor in the ring, stage %d %s" % [p + 1, v.worst])
		if g.deep.inside():
			g.deep._go_out("left")

## The giant butterflies: they keep together, leave a fast ship alone and come to one that lies still.
func test_flutter():
	_fresh("sparrow")
	var wi := -1
	for i in range(g.db.planets.size()):
		if not g.flutter.homes(i).is_empty():
			wi = i
			break
	ok(wi >= 0, "some planets have them")
	g.S.current = wi
	var f = g.flutter
	f.clear()
	var home: Vector2 = f.homes(wi)[0].p
	g.S.player = home + Vector2(500, 0)
	g.S.velocity = Vector2.ZERO
	for i in range(60 * 20):
		f.step(1.0 / 60.0)
	var far: float = f.list.map(func(b): return (b.p as Vector2).distance_to(f.middle(f.list))).max()
	ok(f.list.size() >= 4 and far < 700.0, "%d of them, together (%.0f)" % [f.list.size(), far])
	var near: float = f.list.map(func(b): return (b.p as Vector2).distance_to(g.S.player)).min()
	ok(near < 330.0, "one comes to look at a ship that lies still (%.0f)" % near)
	g.S.velocity = Vector2(400, 0)
	for i in range(60 * 2):
		f.step(1.0 / 60.0)
	ok(f.list.map(func(b): return (b.p as Vector2).distance_to(g.S.player)).min() > near + 60.0, "and leaves when it moves off fast")
	f.clear()

## The shoal beside each of them is out of the way of what lands.
func test_shoal():
	for x in [["moon", ["lunge", "scream", "fall"]], ["nebula", ["breach", "rake", "gale", "storm"]], ["ring", ["shed", "jets", "ram", "burrow"]], ["storm", ["curtain", "clap", "whip", "rise", "wheel"]], ["hole", ["rise", "grab", "sweep", "world"]], ["sun", ["dive", "dust", "clap"]], ["grave", ["hurl", "crush", "drop"]], ["wound", ["split", "vents", "stomp", "flood"]], ["chain", ["rain", "lunge", "squeeze", "clap"]], ["ram", ["ram", "slap", "song", "breach"]], ["squat", ["snap", "swing", "drum"]]]:
		for m in x[1]:
			var w = _fight() if x[0] == "moon" else _sea() if x[0] == "nebula" else _lane() if x[0] == "ring" else _verge() if x[0] == "hole" else _eye() if x[0] == "storm" else _graves() if x[0] == "grave" else _wound() if x[0] == "wound" else _ring() if x[0] == "chain" else _whaling() if x[0] == "ram" else _yard() if x[0] == "squat" else _light()
			w.done(0.0)
			if m == "swing" and x[0] == "squat":         # (to one side, or its swing covers the whole dock)
				w.put_down(Vector2(-60, -200), 0.5, 0.0)
			w.start(m, 1.0)
			var s = g.deep.shoal
			var c := [0, 0, 0]
			_run(14.0, func():
				_safe()
				if s.here() and w.move == m and w.stage == "fight":
					c[0] += 1
					c[1] += 1 if s.risk(s.at) > 1.0 else 0
					c[2] += 1 if s.risk(w.me()) > 1.0 else 0
				return w.move != m)
			ok(c[0] > 30 and s.kind == x[0] and s.fish.size() >= 6, "%s: a shoal swims beside it" % x[0])
			ok(c[1] * 5 < c[0], "%s, %s: it keeps out of what is coming (in it %d%% of the time, you %d%%)" % [x[0], m, 100 * c[1] / maxi(1, c[0]), 100 * c[2] / maxi(1, c[0])])
	g.deep._go_out("left")
	ok(g.deep.shoal == null, "and stays behind when you leave")

## Beside a group of them, in a place of the test's own.
func _gentle(k: String) -> Dictionary:
	_fresh("sparrow")
	var f = g.gentle
	f.clear()
	var wi := int(g.S.current)
	f.homes_of["%d:%d" % [int(g.db.galaxy_seed), wi]] = [{"id": "%d:%s" % [wi, k], "k": k, "p": Vector2(2300, 500)}]
	g.drifter.st().gone = str(g.drifter.where(wi).get("id", ""))       # the Chain is elsewhere
	g.S.player = f.now(f.homes(wi)[0]) + Vector2(260, 60)
	g.S.velocity = Vector2.ZERO
	f.step(DT)
	return f.groups.values()[0]

func test_gentle():
	_fresh()
	var f = g.gentle
	f.homes_of.clear()
	var n := {}
	var some := 0
	for wi in range(g.db.planets.size()):
		var hs: Array = f.homes(wi)
		some += 1 if not hs.is_empty() else 0
		for h in hs:
			n[h.k] = int(n.get(h.k, 0)) + 1
			if not f.PLACES[h.k].has(str(g.db.planets[wi].type)):
				ok(false, "%s where it does not belong" % h.k)
	ok(n.size() == 4 and some > g.db.planets.size() / 3, "all four live somewhere, and there are some by %d of %d planets: %s" % [some, g.db.planets.size(), str(n)])
	var q := _gentle("whale")
	ok(f.st().seen.size() == 1 and f.marks(int(g.S.current)).size() == 1, "seen, and then on the map")
	var b: Dictionary = q.list[0]
	var was: Vector2 = b.p
	for i in range(60 * 30):
		g.S.play_time = float(g.S.play_time) + DT
		f.step(DT)
	ok((b.p as Vector2).distance_to(was) > 400.0 and (b.p as Vector2).distance_to(f.now(q.h)) < 500.0, "whales travel (%.0f)" % (b.p as Vector2).distance_to(was))
	ok((q.list[1].p as Vector2).distance_to(b.p) < 330.0, "and the calf keeps up")
	ok(f.wake_mult() == 1.0, "no wake where you are")
	g.S.player = (b.p as Vector2) - Vector2.from_angle(b.a) * 160.0
	g.S.velocity = Vector2.from_angle(b.a) * 90.0
	f.step(DT)
	ok(f.wake_mult() > 1.3, "close behind one you go faster")
	f.wake = 0.0
	q = _gentle("cuttle")
	for i in range(60 * 25):
		f.step(DT)
	ok(q.list.any(func(c): return float(c.col) > 0.9 and (c.p as Vector2).distance_to(g.S.player) < 330.0), "cuttlefish come to a ship that lies still, and take on its paint")
	g.S.velocity = Vector2(600, 0)
	for i in range(60):
		f.step(DT)
	ok(q.list.any(func(c): return float(c.scare) > 0.0), "and shy away from a fast one")
	f.homes_of.clear()
	f.clear()

## With the wild animals that were there before (space_life.gd).
func test_gentle_company():
	var f = g.gentle
	var q := _gentle("whale")
	var b: Dictionary = q.list[0]
	var fish: Dictionary = g.life.make("sprat", (b.p as Vector2) + Vector2(200, 0))
	var herd := {"p": b.p, "list": [fish]}
	var by := false
	for i in range(60 * 40):
		g.S.play_time = float(g.S.play_time) + DT
		f.step(DT)
		herd.p = b.p
		g.life._live(herd, fish, Vector2(-9000, 0), false, DT)
		by = by or fish.has("friend") and (fish.p as Vector2).distance_to(f.beside(fish)) < 40.0
	ok(by, "a small fish swims along with a whale")
	ok(f.calm(b.p) and not f.calm((b.p as Vector2) + Vector2(900, 0)), "nothing hunts near a whale")
	q = _gentle("turtle")
	b = q.list[0]
	fish = g.life.make("sprat", (b.p as Vector2) + Vector2(60, 0))
	ok(f.shelter(fish, g.S.player) == Vector2.INF, "a stranger doesn't hide behind the turtle")
	for i in range(20):
		if f.join(fish, b.p):
			break
	var hole: Vector2 = f.shelter(fish, g.S.player)
	ok(fish.has("friend") and hole.distance_to(g.S.player) > (b.p as Vector2).distance_to(g.S.player), "one that cleans it does")
	fish = g.life.make("pike", g.S.player + Vector2(50, 0))
	fish.mad = 9.0
	g.life.herds["t"] = {"p": g.S.player, "list": [fish], "giant": "", "water": "ice"}
	q = _gentle("cuttle")
	g.life.herds["t"] = {"p": g.S.player, "list": [fish], "giant": "", "water": "ice"}
	fish.p = g.S.player + Vector2(50, 0)
	for i in range(60 * 6):
		f.step(DT)
	ok(float(fish.mad) == 0.0 and not g.life.hunted(), "cuttlefish hide you from a hunter too")
	g.life.clear()
	g.abilities.uncloak()
	f.homes_of.clear()
	f.clear()

## They are peaceful, and can be killed.
func test_gentle_killed():
	var f = g.gentle
	for k in f.LIVES:
		var q := _gentle(k)
		var b: Dictionary = q.list[0]
		var n: int = q.list.size()
		g.S.player = f.middle(b) + Vector2(200, 0)
		var a: Vector2 = f.middle(b)
		ok(not f.struck(a - Vector2(30, 0), a + Vector2(30, 0), 5.0) and float(b.hp) == float(b.max), "a stray shot doesn't hurt a %s" % k)
		q.crust = f.CRUST
		g.dogfight.trigger_held = true
		g.dogfight.face_at = a
		f.was_held = false
		f.step(DT)
		ok(f.hunting() and f.takes(), "pressed with it in your sights, your guns are on it")
		var off: float = g.S.player.distance_to(b.p)
		a = f.middle(b)
		ok(f.struck(a - Vector2(30, 0), a + Vector2(30, 0), 5.0) and float(b.hp) < float(b.max), "a shot hurts it")
		for i in range(60 * 4):
			f.step(DT)
		ok(g.S.player.distance_to(b.p) > off + 60.0, "it flees (%s, %.0f units)" % [k, g.S.player.distance_to(b.p) - off])
		ok(not f.ready_to_give(q.h.id), "and gives nothing for a while")
		f.quarry = b
		a = f.middle(b)
		f.struck(a - Vector2(30, 0), a + Vector2(30, 0), 99999.0)
		ok(q.list.size() == n - 1 and f.bodies.size() == 1 and f.dead(q.h.id) == 1, "and dies")
		g.dogfight.trigger_held = false
		g.dogfight.face_at = null
		var had: int = g.loadout.locker_used()
		g.S.player = f.bodies[0].p
		for i in range(60 * 3):
			g.S.play_time = float(g.S.play_time) + DT
			f.step(DT)
		ok(f.bodies.is_empty() and g.loadout.locker_used() > had, "fly over it and it is aboard")
		f.st().dead[q.h.id] = [float(g.S.play_time), 9]
		f.groups.clear()
		f.step(DT)
		ok(f.groups.is_empty(), "kill them all and none come")
		g.S.play_time = float(g.S.play_time) + f.BACK + 1.0
		ok(f.dead(q.h.id) == 0, "until others do")
	f.homes_of.clear()
	f.clear()

func test_gentle_gifts():
	var f = g.gentle
	var q := _gentle("turtle")
	var w: Dictionary = g.S.worlds[int(g.S.current)]
	var had: int = w.ore.size()
	g.S.player = (q.list[0].p as Vector2) + Vector2(180, 0)
	ok(not f.takes(), "nothing without your trigger")
	g.dogfight.trigger_held = true
	g.dogfight.face_at = q.list[0].p
	ok(f.takes(), "your laser is for its shell")
	for i in range(int(60 * (f.CRUST + 1) * f.SCRUB)):
		f.step(DT)
	ok(int(q.crust) == f.CRUST and w.ore.size() == had + f.CRUST, "the crust comes off as ore")
	ok(not f.takes() and not f.ready_to_give(q.h.id), "once, and then not for a while")
	g.dogfight.trigger_held = false
	g.dogfight.face_at = null
	q = _gentle("dragon")
	g.odd.loose.clear()
	for i in range(60 * 4):
		f.step(DT)
	ok(q.do == "lead", "a dragon comes out to a ship that lies still")
	for i in range(60 * 6):
		f.step(DT)
	ok(g.odd.loose.is_empty(), "it waits for you")
	for i in range(60 * 40):
		g.S.player = (q.list[0].p as Vector2) + Vector2(150, 0)
		f.step(DT)
	ok(g.odd.loose.size() == 1, "and leads you to one find")
	g.odd.loose.clear()
	f.still = 0.0
	q = _gentle("cuttle")
	f.inks.clear()
	g.abilities.hide_in_ink()
	ok(g.abilities.cloaked(), "ink hides you")
	g.abilities.uncloak()
	f.homes_of.clear()
	f.clear()
