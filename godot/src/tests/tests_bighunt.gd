extends RefCounted
## The big hunt (careers/big_hunts.gd): Hedda Averill's calls and her contracts,
## what they say and don't, her bait, and giants met with no contract.
## dev: -- --smoke --group=bighunt. The beasts themselves: tests_giants.gd

const Giants := preload("res://src/planets/giants/giants.gd")
const Hunts := preload("res://src/careers/big_hunts.gd")
const HuntCard := preload("res://src/ui/hunt_card.gd")
const Cast := preload("res://src/onfoot/cast.gd")
const Board := preload("res://src/stations/contract_board.gd")
const STEP := 1.0 / 60.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_hedda_rings, test_hunt_card, test_hunt_camp, test_hunt_bait, test_stray_roll, test_stray_asleep, test_stray_shot, test_elite_head, test_deep_trophies]

func ok(c: bool, what: String):
	t.ok(c, what)

func _leave():
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.st().active = {}
	g.bhunts.st().merge(g.bhunts.store_default(), true)

func _model(n: String) -> bool:
	return FileAccess.file_exists("res://assets/voxel/%s.json" % n)

func _land_of(kind: String) -> Dictionary:
	return g.sites.all().filter(func(q): return bool(q.get("wild", false)) and not q.get("story", false) and Giants.Biomes.key_of(q) in Giants.KINDS[kind].biomes)[0]

func _run(sc, secs: float, until := Callable()):
	for i in range(int(secs / STEP)):
		sc.player.hp = maxf(float(sc.player.hp), 60.0)
		_tick(sc)
		if until.is_valid() and until.call():
			return

func _tick(sc):
	sc.t += STEP
	sc.giant.step(STEP)

## Your ships are good enough for any of them.
func _ready_for_all():
	g.S.stats["alphas"] = Giants.NEED
	g.ground.st().veteran = 9
	for i in range(g.db.data.HULLS.size()):
		if g.pay.hull_rank(i) >= 4:
			g.S.hull_owned.append(i)
			break

## Down where a giant lives: m her contract, or {} for a wild one.
func _site(kind: String, m := {}):
	t.fresh()
	g.settings[g.devmode.KEY] = false
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, "late")
	var s := _land_of(kind)
	if g.scenes.in_mode():
		g.scenes.exit({})
	if m.is_empty():
		g.bhunts.put_stray(s, kind)
	else:
		m.merge(g.giants.make(kind, g.db.system_of(g.sites.planet_of(s)), s), true)
		g.ground.st().active = m
	g.S.current = g.sites.planet_of(s)
	g.sites.enter(str(s.key), 0, {})
	var sc = g.sites.scene()
	sc.pfly = null
	return sc

func test_hedda_rings():
	t.fresh()
	var b = g.bhunts
	ok(g.people.def(Hunts.WHO).size() > 0 and Cast.key_of(g.people.name_of(Hunts.WHO)) == Hunts.WHO, "Hedda is one of the galaxy's people, with a look of her own")
	ok(_model("vx_folk_c_averill_idle") and _model("vx_folk_c_averill_a_fold") and _model("vx_folk_head_c_averill") and Cast.portrait(Hunts.WHO) != null, "with her models and her picture")
	g.S.stats["alphas"] = Giants.NEED - 1
	ok(not b.ring(), "she doesn't know you before you have beaten a few named animals")
	_ready_for_all()
	ok(b.ring() and bool(b.st().met) and g.people.met(Hunts.WHO) and b.open().is_empty(), "then she introduces herself")
	var tries := 0
	while b.open().is_empty() and tries < 40:
		b.ring()
		tries += 1
	var m: Dictionary = b.open()
	ok(Giants.on(m) and Hunts.hers(m) and not b.ring(), "and rings with a hunt, one at a time")
	var kind := str(m.hunt.kind)
	ok(not str(m.desc).to_lower().contains(str(Giants.KINDS[kind].name).to_lower()) and not str(m.name).to_lower().contains(str(Giants.KINDS[kind].name).to_lower()), "which doesn't say what lives there: " + str(m.desc))
	ok(b.take() and str(g.ground.active().id) == str(m.id) and b.open().is_empty(), "you take it from anywhere")
	m.hunt.tries = 1
	g.ground.abandon()
	ok(str(b.open().get("id", "")) == str(m.id) and int(b.open().hunt.tries) == 1, "drop it and she keeps it, tries and all")
	b.learn(kind)
	var m2: Dictionary = g.giants.make(kind, g.db.system_of(int(m.wi)))
	ok(m2.is_empty() or str(m2.desc).contains(str(Giants.KINDS[kind].name)), "once you have met its kind, the next says so")
	b.st().open = {}
	b.st().tip = "worm"
	var got := false
	for x in range(g.db.systems.size()):
		if not g.giants.places("worm", x).is_empty():
			g.S.current = g.db.capital_planet(x)
			got = b.ring() and str(b.open().hunt.kind) == "worm"
			if got:
				break
			b.st().open = {}
			b.st().tip = "worm"
	ok(got, "see one in the wild and the next she finds is of that kind")
	for x in b.CAMP.values() + b.KNOW.values():
		ok(not (x as Array).is_empty(), "she has something to say")
	for k in Giants.KINDS:
		ok(b.KNOW.has(k) and b.DONE.has(k) and Giants.KINDS[k].has("rumour") and Giants.KINDS[k].has("tip"), "words for a " + k)
	_leave()

func test_hunt_card():
	t.fresh()
	_ready_for_all()
	g.bhunts.st().met = true
	for i in range(60):
		g.bhunts.ring()
	var es: Array = g.contracts_app.entries().filter(func(e): return str(e.key).begins_with("hunt:"))
	ok(es.size() == 1 and es[0].accept is Callable and str(es[0].lock) == "" and int(es[0].tier) >= 2, "her hunt is a card in the Contracts app")
	ok(HuntCard.wants(g, es[0]), "with your record on it")
	var kind := str(es[0].gm.hunt.kind)
	var c: Control = HuntCard.build(g, es[0].gm, 300.0)
	var tiles := func(x: Control) -> Array: return x.find_children("*", "PanelContainer", true, false).filter(func(q): return q.has_meta("hunt_tile")).map(func(q): return str(q.get_meta("hunt_tile")))
	ok(tiles.call(c).size() == Giants.KINDS.size() and tiles.call(c).all(func(x): return x == "blank"), "a tile for each kind of giant, blank at first")
	c.free()
	g.bhunts.learn(kind)
	g.giants.st().kills["worm"] = 2
	g.giants.st().heads.append({"kind": "worm", "name": "Old Test", "t": 0.0, "tier": 5, "wi": 0})
	c = HuntCard.build(g, es[0].gm, 300.0)
	var l: Array = tiles.call(c)
	ok(l[0] == "killed" and (kind == "worm" or l.has("met")), "filled in as you meet and kill them")
	c.free()
	es[0].accept.call()
	es = g.contracts_app.entries().filter(func(e): return HuntCard.wants(g, e))
	ok(es.size() == 1 and es[0].active, "and still there once you have taken it (%s)" % str(es.map(func(e): return [e.key, e.active])))
	_leave()

func test_hunt_camp():
	var m := {"x": 1}
	var sc = _site("worm", m)
	var h = sc.giant
	ok(h.host != Vector2.INF and h.pots.size() == 2 and h.loose == null, "Hedda is at the camp, by her fire")
	var bad: Array = ([h.host] + h.pots.map(func(x): return x.p)).filter(func(p): return sc.blocked(p, 5.0))
	ok(bad.is_empty(), "with room to walk up to her")
	sc.player.p = h.camp
	h.near()
	ok(sc.near.has("camp"), "the crates still win in the middle of the camp")
	sc.player.p = h.host + Vector2(0, 14)
	ok(h.near() and sc.near.get("host", false), "stand by her and you can talk")
	h.use(sc.near)
	var first: String = h._host_line()
	ok(first != "" and first in h.Hunts.CAMP.signs, "about the signs, while you look for them")
	for s in h.signs:
		sc.player.p = s.p
		h.near()
		h.use(sc.near)
		_run(sc, h.READ_T + 0.3)
	ok(h.phase == "bait" and g.bhunts.knows("worm"), "the third sign tells you what it is")
	var said := {}
	for i in range(8):
		said[h._host_line()] = true
	ok(said.has(h.Hunts.KNOW.worm[0]), "and then she tells you how to fight it")
	_leave()

func test_hunt_bait():
	var m := {"x": 1}
	var sc = _site("worm", m)
	var h = sc.giant
	m.hunt.read = Giants.KINDS.worm.signs.map(func(x): return x.key)
	h.phase = "bait"
	sc.player.p = h.pots[0].p + Vector2(0, 8)
	h.near()
	ok(sc.near.get("pot", "") == "meat" and sc.prompt.contains("needs"), "fresh meat needs meat")
	h.use(sc.near)
	ok(str(m.hunt.get("mix", "")) == "", "and there is none without it")
	ok(g.loadout.pack_add("meat", 3) >= 0 and g.bhunts.can_make("meat"), "bring some")
	h.near()
	h.use(sc.near)
	ok(m.hunt.mix == "meat" and g.loadout.pack_count("meat") == 0, "and she makes it up")
	g.loadout.pack_add("gland", 2)
	sc.player.p = h.pots[1].p + Vector2(0, 8)
	h.near()
	h.use(sc.near)
	ok(m.hunt.mix == "bitter" and g.loadout.pack_count("meat") == 3 and g.loadout.pack_count("gland") == 0, "one bait to a hunt: change your mind and you get the first back")
	sc.player.p = h.baits[0].p
	h.near()
	ok(sc.prompt.contains("bitter bait"), "you set the one you chose: " + sc.prompt)
	h._baited(h.baits[0])
	sc.player.p = h.slabs[0].p
	_run(sc, h.WAKE_T + 6.0, func(): return h.phase == "fight")
	ok(h.phase == "fight" and h.beast.hp <= h.beast.top * Hunts.POISON + 1.0, "bitter bait costs it a tenth of its health")
	var always := str(Giants.KINDS.worm.always)
	ok(not g.giants.loot(m.hunt).any(func(x): return str(x.k) == always), "and spoils its rarest part")
	m.hunt.mix = "meat"
	ok(g.giants.loot(m.hunt).any(func(x): return str(x.k) == always), "which fresh meat doesn't")
	_leave()

func test_stray_roll():
	t.fresh()
	var b = g.bhunts
	var s := _land_of("ray")
	ok(b.stray_for(s).is_empty(), "nothing turns up by itself in tests")
	b.auto = true
	g.S.play_time = 5000.0
	var got := 0
	var twice := true
	for i in range(400):
		b.st().stray = {}
		b.st().last = -Hunts.APART * 9.0
		b.st().rolled = {}
		var m: Dictionary = b.stray_for(s)
		if not m.is_empty():
			got += 1
			twice = twice and str(b.stray_for(s).id) == str(m.id)
	ok(got > 15 and got < 80, "a wild landing in the right country now and then meets one (%d of 400)" % got)
	ok(twice, "the same one, if you come back to it")
	b.st().stray = {}
	b.st().rolled = {}
	b.st().last = 4900.0
	var none := true
	for i in range(100):
		b.st().rolled = {}
		none = none and b.stray_for(s).is_empty()
	ok(none, "never two close together")
	var city: Dictionary = g.sites.all().filter(func(q): return str(q.kind) == "city")[0]
	ok(b.kinds_at(city).is_empty(), "and never in a city")
	b.auto = false
	_leave()

func test_stray_asleep():
	for kind in Giants.KINDS:
		var sc = _site(kind)
		var h = sc.giant
		ok(h != null and h.loose != null and h.signs.is_empty() and h.baits.is_empty() and h.host == Vector2.INF, kind + ": no signs, no camp, only the beast")
		sc.player.p = h.camp
		var life := float(sc.player.hp) + float(sc.player.shield)
		var where := {}
		for i in range(int(40.0 / STEP)):
			_tick(sc)
			if h.met:
				where.met = true
				break
			if i % 30 == 0 and kind != "ray":
				sc.player.p = sc.player.p.move_toward(h.loose.at(), 60.0) if sc.player.p.distance_to(h.loose.at()) > 260.0 else sc.player.p
		ok(h.met, kind + ": it shows itself")
		_run(sc, 6.0)
		ok(not h.awake() and float(sc.player.hp) + float(sc.player.shield) >= life - 0.5, kind + ": and leaves you alone")
		ok(h.text().contains("Shoot it") and h.check() == false, kind + ": the choice is yours")
		var done := int(g.ground.st().done)
		var cash: float = g.S.credits
		sc.leave()
		ok(int(g.ground.st().done) == done and g.S.credits == cash and str(g.bhunts.st().tip) == kind and g.bhunts.knows(kind), kind + ": lift off, and Hedda will ring about it")
		_leave()

func test_stray_shot():
	for kind in Giants.KINDS:
		var sc = _site(kind)
		var h = sc.giant
		_run(sc, 60.0, func(): return h.loose.shown())
		var q: Vector2 = h.beast.p if kind == "hill" else h.loose.at()
		sc.player.p = h.inside(q + Vector2(0, 220), 60.0)
		h.shot({"p": q + Vector2(0, 700), "life": 1.0, "dmg": 10.0}, q + Vector2(0, 690))
		ok(not h.awake(), kind + ": a shot that misses changes nothing")
		h.shot({"p": q + Vector2(0, 60), "life": 1.0, "dmg": 10.0}, q)
		ok(h.awake() and h.roused and h.met, kind + ": hit it and it wakes")
		_run(sc, h.WAKE_T + 8.0, func(): return h.phase == "fight")
		ok(h.phase == "fight", kind + ": and the fight is on (%s)" % h.phase)
		if kind == "worm":
			var m: Dictionary = sc.contract
			var cash: float = g.S.credits
			g.bhunts.st().met = true
			h.beast.hp = 0.0
			h.killed()
			ok(g.giants.kills("worm") == 1 and g.giants.heads().size() == 1 and g.giants.loot(m.hunt).size() > 0, "it counts, with its parts and its head")
			sc.leave()
			ok(g.S.credits == cash and g.bhunts.st().stray.is_empty() and str(g.bhunts.st().tip) == "", "but nobody pays you for it")
		_leave()

func test_elite_head():
	ok(_model("vx_gb_bait_meat") and _model("vx_gb_bait_bitter"), "the baits have their models")
	var bare: Array = (["stand", "gold"] + Giants.KINDS.keys()).filter(func(k): return not _model("vx_gb_trophy_" + str(k)))
	ok(bare.is_empty(), "every giant has a figure for your armoury, and there are two stands for them: missing %s" % str(bare))
	var moving := ["snow", "sand", "ember", "leaf", "firefly", "bird0", "bird1", "bolt0", "bolt1", "smoke0", "smoke1", "smoke2", "mist0", "mist1", "mist2"].filter(func(k): return not _model("vx_gb_toy_" + k))
	ok(moving.is_empty(), "and what drifts through their scenes has its models: missing %s" % str(moving))
	ok(str(g.mlog.type_name("surface:hunt")) == "Big hunt" and g.mlog.TYPES.has("foot:beam") and g.mlog.TYPES.has("surface:survey"), "and your mission record knows hunts by name")
	ok(g.devmode.jump.list("wild").size() == Giants.KINDS.size() - 1 + Giants.FORMS.size(), "a dev jump to each of them, and their cousins, which have taken the Storm ray's places")

## Each giant of space you kill leaves its figure in the base's common room, and you can still get about in there.
func test_deep_trophies():
	var h = g.dhunts
	var bare: Array = h.BEASTS.keys().filter(func(k): return not _model("vx_gb_trophy_" + str(k)) or not h.NAMES.has(k))
	ok(bare.is_empty(), "every giant of space has its figure: missing %s" % str(bare))
	var was: Dictionary = h.st().duplicate(true)
	h.st().merge(h.store_default(), true)
	h.st().kills = {"moon": 2}
	ok(h.heads().size() == 1 and h.about_head(h.heads()[0]).begins_with("Killed for Hedda"), "one killed before they were kept count of has its figure too")
	h.st().open = h.make(-1, "ring")
	ok(h.take(), "a hunt is taken")
	h.came_out("won")
	var hd: Array = h.heads()
	ok(hd.size() == 2 and str(hd[0].kind) == "ring" and h.about_head(hd[0]).begins_with("Killed on ") and str(g.home.trophies()[0].name) in ["Ring eel", "Moon worm"], "a kill stands first, with its day and place: " + h.about_head(hd[0]))
	for k in h.BEASTS:
		h.st().kills[k] = 1
	var wi: int = g.base.base_wi()
	g.travel(wi)
	g.exchange._swap(g.exchange.BASE, {"wi": wi, "home": true, "label": "HOME BASE", "sub": ""})
	var node = g.exchange.node
	var r: Dictionary = node.first_room("common")
	ok(node.deep_spots.size() == h.BEASTS.size(), "all eight have a place")
	var clear: Array = []                                  # no figure in the way of an arch, wherever the base's shape puts them
	for ds in node.deep_spots:
		var q: Rect2 = Rect2((ds[0] - node.at(r, 0, 0)) / node.T, Vector2.ZERO).grow_individual(28 / node.T, 19 / node.T, 28 / node.T, 19 / node.T)
		for a in [Rect2(0, 2, 1, 4), Rect2(21, 2, 1, 4), Rect2(3, 7, 4, 1), Rect2(15, 7, 4, 1), Rect2(15, 0, 4, 1)]:
			if q.intersects(a):
				clear.append([ds[2].kind, q])
	ok(clear.is_empty(), "none of them stands in a doorway: %s" % str(clear))
	var todo: Array = [Vector2i(28, 8)]                    # half tiles, from in front of the fire
	var seen := {todo[0]: true}
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if n.x >= 0 and n.y >= 0 and n.x <= 44 and n.y <= 16 and not seen.has(n) and not node.blocked(node.at(r, n.x * 0.5, n.y * 0.5), 5.0):
				seen[n] = true
				todo.append(n)
	var lost: Array = node.stations.filter(func(s): return int(s.room) == int(r.id)).filter(func(s): return not seen.keys().any(func(c): return node.at(r, c.x * 0.5, c.y * 0.5).distance_to(s.p) < 26.0)).map(func(s): return str(s.label) if s.has("label") else str(s.kind))
	ok(lost.is_empty() and seen.has(Vector2i(2, 7)) and seen.has(Vector2i(42, 7)), "and you can walk up to each of them, and to both ends: %s" % str(lost))
	g.scenes.exit({})
	h.st().merge(was, true)
