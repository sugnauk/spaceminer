extends RefCounted
## The giant beasts (planets/giants/): the big hunt's contracts and rewards,
## the hunt from signs to trophy, and every move of each beast.
## dev: -- --smoke --group=giants. A bot plays whole hunts: giant_probe.gd

const Giants := preload("res://src/planets/giants/giants.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")
const Probe := preload("res://src/tests/giant_probe.gd")
const STEP := 1.0 / 60.0

var t
var g
var bot                          # giant_probe.gd: sets a hunt up, and plays it

func _init(tests):
	t = tests
	g = tests.g
	bot = Probe.new(g, tests)

func suites() -> Array:
	return [test_giant_table, test_giant_offers, test_giant_signs, test_worm_moves, test_worm_soft, test_worm_swallow, test_giant_tries, test_giant_end, test_worm_armour]

func ok(c: bool, what: String):
	t.ok(c, what)

## Off the ground with nothing left behind, for whoever tests next.
func _leave():
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.st().active = {}

func _model(n: String) -> bool:
	return FileAccess.file_exists("res://assets/voxel/%s.json" % n)

# --------------------------------------------------------------- contracts

func test_giant_table():
	var bad: Array = []
	for k in Giants.KINDS:
		var d: Dictionary = Giants.KINDS[k]
		for p in d.parts.values() + [d.always]:
			if not g.loadout.LOOT.has(p):
				bad.append(p)
		if (d.signs as Array).size() != 3 or (d.baits as Array).size() != 3 or (d.names as Array).size() < 4:
			bad.append(k)
	for m in ["head", "jaw", "jaw_x", "ring_a", "ring_b", "ring_x", "tail", "lip", "wake", "stone", "bait", "blot", "mount", "carcass", "slab_0", "slab_1_r", "slab_1_c", "cloud_0", "shard_0", "spine_0"]:
		if not _model("vx_gb_worm_" + m):
			bad.append(m)
	for n in ["far", "roar", "growl", "hurt", "death", "rumble", "burst", "sand", "bite", "spit", "stone", "inhale", "gulp", "slam", "crack"]:
		if not ResourceLoader.exists("res://assets/sfx/giant_%s.wav" % n):
			bad.append("giant_" + n)
	ok(bad.is_empty(), "every giant has its signs, baits, names, parts, models and sounds %s" % str(bad))

func test_giant_offers():
	var si := 0
	g.S.stats["alphas"] = Giants.NEED - 1
	ok(g.giants.offer(si).is_empty(), "no big hunts before you have beaten a few named animals")
	g.S.stats["alphas"] = Giants.NEED
	for x in range(g.db.systems.size()):
		if not g.giants.places("worm", x).is_empty():
			si = x
			break
	var m: Dictionary = g.giants.offer(si)
	ok(not m.is_empty() and Giants.on(m) and int(m.tier) == int(Giants.KINDS.worm.tier) and float(m.reward) > g.ground.surface_pay(int(m.tier), 1.0) and str(m.desc).contains(str(m.hunt.name)),
		"then one is on the board, at its own difficulty and better paid (%s)" % str(m.get("name", "")))
	var far := 0
	for x in range(0, g.db.systems.size(), 5):
		for s in g.giants.places("worm", x):
			far = maxi(far, g.legacy.jumps_to(x, g.db.system_of(g.sites.planet_of(s))))
			if not Giants.Biomes.key_of(s) in Giants.KINDS.worm.biomes:
				far = 99
	ok(far <= Giants.JUMPS, "in its own country, and close by (%d jumps at most)" % far)
	g.giants.on_kill(m, m.hunt)
	ok(g.giants.offer(si).is_empty(), "once killed, that kind is gone for a while")
	g.ground.st().done = int(g.ground.st().done) + Giants.REST + 1
	var again := {}
	for i in range(40):
		again = g.giants.offer(si)
		if not again.is_empty():
			break
	ok(int(again.get("tier", 0)) == int(m.tier) + 1 and str(again.hunt.name) != str(m.hunt.name), "the next is another one, a step harder")
	g.ground.st().active = m
	ok(g.giants.offer(si).is_empty(), "one big hunt at a time")
	g.ground.st().active = {}

# ---------------------------------------------------------------- the hunt

func _site(tier := 4) -> Array:
	t.fresh()
	g.settings[g.devmode.KEY] = false
	preload("res://src/onfoot/foot_bot.gd").dev_kit(g, "late")
	var m: Dictionary = bot.board(tier, 11)
	return [bot.sc, bot.h, bot.w, m]

## The fight, open sand, the beast under it and nothing decided yet.
func _fight(tier := 4) -> Array:
	var q := _site(tier)
	q[1].phase = "fight"
	q[1].bait_at = q[1].baits[0].p
	var at: Vector2 = q[1].sand_near(q[1].field.get_center() + Vector2(0, 130), 60.0)
	q[0].player.p = at
	q[2].p = at + Vector2(-260, 0)
	q[2].seen = true
	q[2]._to("hunt")
	return q

func _run(q: Array, secs: float, until := Callable()) -> Dictionary:
	var seen := {}
	for i in range(int(secs / STEP)):
		q[0].t += STEP
		q[1].step(STEP)
		seen[q[2].st] = true
		if until.is_valid() and until.call():
			break
	return seen

func _life() -> float:
	return float(bot.sc.player.hp) + float(bot.sc.player.shield)

func test_giant_signs():
	var q := _site()
	var sc = q[0]
	var h = q[1]
	ok(h != null and h.phase == "signs" and h.signs.size() == 3 and not sc.blocked(h.camp, 6.0), "you land by its tracks")
	var bad: Array = []
	for x in h.slabs:
		if not h.field.has_point(x.p) or h.rock(x.p).is_empty() or h.rise(x.p) <= 0.0:
			bad.append(x.p)
	ok(bad.is_empty() and h.rock(h.lair).is_empty(), "bare rock stands out of the sand, not over its lair")
	for s in h.signs:
		sc.player.p = s.p
		h.near()
		h.use(sc.near)
		_run(q, h.READ_T + 0.3)
	ok(h.phase == "bait" and (q[3].hunt.read as Array).size() == 3, "read all three and you may set the bait")
	sc.player.p = h.baits[1].p
	h.near()
	h.use(sc.near)
	_run(q, h.BAIT_T + 0.3)
	ok(h.phase == "wake" and q[2].st == "come", "set it, and it comes")
	sc.player.p = h.slabs[0].p
	var seen := _run(q, h.WAKE_T + 6.0, func(): return h.phase == "fight")
	_run(q, 0.1)
	ok(preload("res://src/core/score.gd").site_piece(sc) == "game" and float(sc.music_heat) == 2.0, "with the hunt's music")
	ok(h.phase == "fight" and seen.has("path") and q[2].ate(), "it takes the bait out of the sand and the hunt is on")
	_leave()

func test_worm_moves():
	# loud on the sand: up it comes under you
	var q := _fight()
	var sc = q[0]
	var w = q[2]
	var life := _life()
	w.hear(sc.player.p, 0.0, true)
	w._breach(sc.player.p)
	_run(q, w.warn() - 0.1)
	ok(w.st == "heave" and not w.marks().is_empty() and _life() == life, "the ground heaves first")
	sc.player.p += Vector2(40, 0)
	_run(q, 1.2, func(): return bool(w.hits.get("bite", false)))
	ok(w.st == "path" and _life() < life, "then its jaws")
	q = _fight()
	life = _life()
	q[2]._breach(q[0].player.p)
	_run(q, q[2].warn() * 0.9)
	q[0].player.p += Vector2(0, 130)
	_run(q, 1.2, func(): return bool(q[2].hits.get("bite", false)))
	ok(_life() == life, "step away and it bites sand")
	# a noise on the rock: it throws itself at you and lies there
	q = _fight()
	sc = q[0]
	w = q[2]
	var r: Dictionary = q[1].slabs[1]
	sc.player.p = r.p
	w.p = r.p + Vector2(200, 60)
	w.heard_t = -99.0
	_run(q, 3.0)
	ok(w.st != "crouch", "quiet on the rock, it does not know where you are")
	q = _fight()
	sc = q[0]
	w = q[2]
	r = q[1].slabs[1]
	sc.player.p = r.p
	w.p = r.p + Vector2(200, 60)
	w.cd = 0.0
	w.hear(r.p, 0.0, true)
	var seen := _run(q, 5.0, func(): return w.st == "stun")
	_run(q, 1.0)
	ok(seen.has("crouch") and w.st == "stun" and w.open() > 0.8 and int(r.state) == 1 and w.wary, "a shot on the rock, and it lies stunned across it with its skin showing")
	# it stands and spits
	q = _fight()
	w = q[2]
	life = _life()
	w._spit()
	seen = _run(q, 3.0, func(): return not w.stones.is_empty())
	ok(w.st == "stand" and w.gape > 0.4 and w.up > 60.0, "it stands up out of the sand and spits with its mouth open")
	_run(q, 2.0)
	ok(_life() < life, "the stones hurt")
	# the pit
	q = _fight()
	w = q[2]
	w._pit()
	_run(q, 1.5)
	var from: float = q[0].player.p.distance_to(w.ring.p)
	q[0].player.p = w.ring.p + Vector2(100, 0)
	_run(q, 1.0)
	ok(w.st == "pit" and not q[1].pit.is_empty() and q[0].player.p.distance_to(w.ring.p) < 95.0, "the sand slides down into its pit and takes you along (%d)" % int(from))
	_run(q, 8.0, func(): return w.st == "path")
	ok(w.st == "path", "and it comes up through the middle")
	# tail and coil
	q = _fight(5)
	w = q[2]
	life = _life()
	w._tail(q[0].player.p)
	_run(q, 2.4, func(): return bool(w.tail.get("done", false)))
	ok(_life() < life, "the tail comes down on you")
	q = _fight()
	w = q[2]
	w._coil()
	_run(q, 3.0)
	ok(w.st == "coil" and w.line.size() > 60, "its body closes round you")
	_run(q, 12.0, func(): return w.st == "hunt")
	ok(w.st == "hunt" and not q[0].dead, "and lets go again")
	_leave()

func test_worm_soft():
	var q := _fight()
	var w = q[2]
	var hp0: float = w.hp
	w._strike(12, 100.0)
	ok(hp0 - w.hp < 20.0, "whole shell turns nearly everything")
	w.stretch = 1.5
	hp0 = w.hp
	w._strike(12, 100.0)
	ok(is_equal_approx(hp0 - w.hp, 100.0), "stretched out, its skin does not")
	w.stretch = 1.0
	w.part.back = 5.0
	w._strike(12, 100.0)
	ok(w.broken_parts() == ["back"], "a length of shell breaks off")
	hp0 = w.hp
	w._strike(12, 100.0)
	ok(hp0 - w.hp > 50.0, "and stays soft")
	w._spit()
	_run(q, 3.0, func(): return w.gape > 0.9)
	hp0 = w.hp
	var jaws: float = w.part.jaws
	w.gulp = 0.01
	_run(q, 0.1)
	ok(hp0 - w.hp >= w.top * 0.05 - 1.0 and w.part.jaws < jaws and w.reel > 0.0, "a grenade down its throat: the best thing you can do")
	# hurt enough it changes, and then runs
	w._to("hunt")
	w.reel = 0.0
	w.hp = w.top * (w.TURN - 0.02)
	_run(q, 0.1)
	ok(w.changed and w.st == "coil", "hurt, it gets furious")
	w._to("hunt")
	w.hp = w.top * (w.FLEE - 0.02)
	q[0].player.p = q[1].lair + Vector2(0, 240)
	_run(q, 0.1)
	ok(w.st == "run" and q[1].phase == "run", "nearly beaten, it runs")
	_run(q, 60.0, func():
		q[0].player.p = w.p + Vector2(0, 240) if q[1].phase == "run" else q[0].player.p
		return q[1].phase == "last")
	ok(q[1].phase == "last" and w.st == "last" and not w.wounds.is_empty(), "leaving blood, back to its lair")
	_leave()

func test_worm_swallow():
	var q := _fight()
	var sc = q[0]
	var w = q[2]
	w.base = sc.player.p
	w._to("path")
	w.path = PackedVector3Array()
	w._rise_at(sc.player.p)
	w._swallow()
	ok(w.holds(), "you can be swallowed")
	sc.player.hp = 5.0
	for i in range(400):
		w._inside(STEP)
		if w.swallow.is_empty():
			break
	ok(w.swallow.is_empty() and not sc.dead and float(sc.player.hp) >= 1.0 and not sc.blocked(sc.player.p, 6.0), "but it never kills you by itself, and you land on open ground")
	# no blow takes a healthy hunter down in one
	var bad: Array = []
	for x in [[3, "mid"], [4, "late"], [5, "elite"]]:
		q = _site(int(x[0]))
		preload("res://src/onfoot/foot_bot.gd").dev_kit(g, str(x[1]))
		q[0].player.hp = g.personal.max_hp()
		q[0].player.shield = g.personal.max_shield()
		var all := _life()
		q[0].hurt_player(q[2].bite(), q[0].player.p + Vector2(20, 0), true)
		var n := all / maxf(1.0, all - _life())
		if q[0].dead or n < 2.0 or n > 5.0:
			bad.append([x, n])
	ok(bad.is_empty(), "its worst blow takes two to five to put you down, at every difficulty %s" % str(bad))
	_leave()

func test_giant_tries():
	var q := _fight()
	var m: Dictionary = q[3]
	q[2].part.belly = 0.0
	q[1].lost()
	ok(int(m.hunt.tries) == 1 and "belly" in m.hunt.broken and not bool(m.hunt.get("gone", false)), "going down is one try, and what you broke stays broken")
	g.scenes.exit({})
	g.sites.enter(str(m.site_key), 0, {})
	var h = g.sites.scene().giant
	ok(h.beast.broken("belly") and h.tries_left() == h.TRIES - 1 and h.phase == "bait" or h.phase == "signs", "you come back to the same one")
	m.hunt.tries = h.TRIES - 1
	h.phase = "fight"
	h.lost()
	ok(bool(m.hunt.gone), "after the third it leaves")
	g.scenes.exit({})
	if not g.ground.active().is_empty():
		g.sites.enter(str(m.site_key), 0, {})
		h = g.sites.scene().giant
		_run([g.sites.scene(), h, h.beast], 1.0)
		ok(h.phase == "gone" and h.beast.st in ["none", "dead"] and not h.awake(), "the place is quiet, open for you to fetch your gear")
		g.scenes.exit({})
	_leave()

func test_giant_end():
	var kills: int = g.giants.kills("worm")
	# a whole hunt, from bait to the last blow, by the bot
	var say: String = bot.one(4, "late", 11)
	ok(say.contains("KILLED IT"), "a careful hunter brings one down: " + say)
	var sc = bot.sc
	var h = bot.h
	var m: Dictionary = g.ground.active()
	ok(g.giants.kills("worm") == 1 and h.check() and int(g.S.stats.get("giants", 0)) == 1 and kills >= 0, "it counts")
	_run([sc, h, h.beast], 4.0)
	var l: Dictionary = h.beast.loot_at()
	ok(not l.is_empty() and not sc.blocked(l.p, 6.0), "it lies where you can reach it")
	var parts: Array = h.beast.loot()
	ok(parts.size() >= 1 + (m.hunt.broken as Array).size() and str(parts[0].k) == "gw_ember", "a part for every piece you broke (%d)" % parts.size())
	var heads: Array = g.giants.heads()
	ok(heads.size() == 1 and str(heads[0].name) == str(m.hunt.name) and g.giants.about(heads[0]).contains("Veteran"), "its head is yours: " + g.giants.about(heads[0]))
	ok(str(g.home.trophies()[0]).contains(str(m.hunt.name)), "first on the trophy wall")
	var done := int(g.ground.st().done)
	var cash: float = g.S.credits
	sc.leave()
	ok(g.ground.active().is_empty() and int(g.ground.st().done) == done + 1 and g.S.credits > cash, "and the contract pays")
	ok(g.ground.active().is_empty() and not JSON.stringify(g.stores.section(g.giants)).is_empty(), "all of it saved")
	_leave()

# ----------------------------------------------------------------- armour

## The set made from a Great worm's parts: at a bench, and nowhere else.
func test_worm_armour():
	var cr = g.crafting
	var lo = g.loadout
	var key := "greatworm"
	var drops: Array = Giants.KINDS.worm.parts.values() + [Giants.KINDS.worm.always]
	var used := {}
	lo.pack().clear()
	lo.locker().clear()
	cr.st().queue.clear()
	for sl in Suits.SLOTS:
		var bk := "hide_worm_" + str(sl)
		var b: Dictionary = cr.bp(bk)
		ok(cr.has(bk) and "Needs" in cr.lock(bk, "workshop") and cr.shop_price(b) == 0.0, "%s: everyone knows how, and it takes parts (%s)" % [sl, cr.lock(bk, "workshop")])
		for k in b.loot:
			if drops.has(k):
				used[k] = true
			lo.locker()[k] = int(lo.locker().get(k, 0)) + int(b.loot[k])
		ok(cr.craft(bk, "workshop"), "%s goes on the bench" % sl)
		cr.step(200.0)
		ok(g.personal.owns(sl, key) and cr.lock(bk, "workshop") == "You already own one", "%s is yours" % sl)
	ok(used.size() == drops.size(), "every part of the worm goes into it")
	ok(int(lo.locker().get("gw_fang", 0)) == 0, "the parts are used up")
	(g.personal.st().owned.torso as Array).erase(key)
	var cash: float = g.S.credits
	g.S.credits = 1.0e7
	ok(not g.personal.buy("torso", key) and not Bosses.sold_sets().has(key), "no shop sells it")
	g.S.credits = cash
	for sl in ["helmet", "legs"]:
		(g.personal.st().owned[sl] as Array).erase(key)
	var bad: Array = []
	for m in ["chr_helmet_%s", "chr_torso_%s", "chr_arms_%s_rifle", "chr_legs_%s_walk0", "act_arms_%s_heal", "act_legs_%s_kneel", "packed_chr_torso_%s", "strap_%s"]:
		if not _model("vx_" + m % key):
			bad.append(m)
	ok(bad.is_empty(), "every model is there %s" % str(bad))
