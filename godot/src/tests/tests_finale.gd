extends RefCounted
## Story finales aboard an enemy flagship (galaxy/story_finale.gd,
## stations/site_finale.gd): the battle that waits, the boarding pod, the
## fight on foot, both outcomes, the escape and what it changes.

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_finale_posting, test_finale_battle, test_finale_aboard, test_finale_outcomes, test_finale_retry, test_blast_models, test_blast_levels, test_strikes]

func ok(c: bool, what: String):
	t.ok(c, what)

const K := "warmaster"

## A fresh game with chain k at its finale, and (deep) its battle at the
## capital duel with the enemy pylons down.
func _at_finale(k := K, deep := true) -> Dictionary:
	t.fresh()
	g.S.unlocked = g.db.planets.size()
	while g.S.worlds.size() < g.db.planets.size():
		g.S.worlds.append(g.universe.make_world(g.S.worlds.size()) if g.universe.has_method("make_world") else {})
	g.S.hull_owned.append(5)
	g.S.standing["concord"] = 60.0
	g.S.standing["rust"] = 60.0
	for a in g.story.def(k).get("after", []):
		g.story.rec(str(a)).closed = true
	var r: Dictionary = g.story.rec(k)
	r.opened = true
	r.step = g.story.steps(k).size()
	if not deep:
		return {}
	var e: Dictionary = g.finale.begin(k)
	g.S.current = int(e.wi)
	g.S.player = g.battle.FIELD + Vector2(400, 0)
	g.S.velocity = Vector2.ZERO
	g.gevents.step(0.1)
	e.bt.ph = 2
	g.gevents.step(0.1)
	for s in g.bgoals.pylons(e, str(e.foe)).duplicate():
		s.by_player = true
		g.combat.destroy(int(e.wi), s)
	return e

func _aboard():
	return g.scenes.mode_node

func _run(room, secs: float):
	for i in range(int(secs * 30.0)):
		if room.dead or room.leaving:
			return
		room._process(1.0 / 30.0)

func test_finale_posting():
	_at_finale(K, false)
	for k in g.story.keys():
		var d: Dictionary = g.finale.def(k)
		if d.is_empty():
			continue
		ok(g.personal.WEAPONS.has(str(d.gun)) and g.personal.WEAPONS[str(d.gun)].get("unique", false), "%s: the target's gun is one of a kind" % k)
		ok(not g.purchases.refit.paint_def(str(d.paint)).is_empty() and g.purchases.refit.paint_lock(0, str(d.paint)) != "", "%s: the livery is locked until then" % k)
		ok(g.finale.world(k) >= 0, "%s: the battle has a place" % k)
		ok(ResourceLoader.exists("res://assets/voxel/vx_chr_gun_%s.png" % str(d.gun)), "%s: the gun has a model" % k)
	g.story.sync()
	ok(g.S.contracts.offers.all(func(o): return str(o.get("story", "")) != K), "the finale is not a board mission")
	var en: Array = g.contracts_app.entries().filter(func(x): return str(x.key) == "finale:" + K)
	ok(en.size() == 1 and en[0].accept is Callable, "it is posted in the Contracts app")
	en[0].accept.call()
	var e: Dictionary = g.finale.event(K)
	ok(not e.is_empty() and bool(e.joined) and str(e.foe) == "rust" and str(e.ally) == "concord", "taking it opens the battle on the chain's side")
	ok(g.gevents.name_of(e) == "Board the Red Anvil", "it goes by the flagship's name")
	ok(g.finale.begin(K).is_empty(), "it is only opened once")
	ok(g.contracts_app.entries().filter(func(x): return str(x.key) == "finale:" + K).is_empty(), "and is no longer on offer while it runs")

func test_finale_battle():
	_at_finale(K, false)
	var e: Dictionary = g.finale.begin(K)
	g.S.current = int(e.wi)
	g.S.player = g.battle.FIELD + Vector2(400, 0)
	g.gevents.step(0.1)
	var f: Dictionary = g.bgoals.flagship_of(e, "rust")
	ok(str(f.get("cls", "")) == "dreadnought", "their flagship is the biggest there is")
	ok(g.finale.prompt().is_empty(), "no pod while its pylons stand")
	g.combat.hit(int(e.wi), f, 1.0e9)
	ok(float(f.hp) > 0.0, "nobody can finish it off before you have been aboard")
	g.combat.disable(f)
	ok(not f.get("disabled", false), "or leave it drifting")
	g.battle.set_strength(e, "rust", 0.1)
	g.battle.check(e)
	ok(str(e.bt.over) == "" and int(e.bt.ph) == 2, "their line holds, and the flagships come forward")
	g.battle.set_strength(e, "concord", 0.1)
	g.battle.check(e)
	ok(str(e.bt.over) == "rust", "your side can still lose")
	g.battle.finish(e)
	ok(g.finale.event(K).is_empty() and g.finale.ready(K), "and then the finale is on offer again")

func test_finale_aboard():
	var e := _at_finale()
	ok(g.finale.window(e), "with the pylons down the flagship is open")
	ok(str(g.interact._find().get("kind", "")) == "boardpod", "the interact key fires the pod")
	ok(g.finale.launch() and g.combat.flag_down(), "you are away, and nothing can hit you")
	for i in range(200):
		if g.scenes.in_mode():
			break
		g.combat.step_player(int(e.wi), 0.05, false)
	var s = _aboard()
	ok(s != null and not s.fin.is_empty(), "the pod puts you aboard")
	if s == null:
		return
	ok(g.scenes.sim_held(), "the battle outside waits")
	ok(s.allies.filter(func(a): return a.get("marine", false)).size() == 3, "three marines come with you")
	var L = s.layout
	var rc: Rect2i = s.rooms[s.goal_room]
	ok(rc.size.x >= 13 and rc.size.y >= 8, "the bridge is a place to fight in (%s)" % str(rc.size))
	s.breach.cap_vent = false
	for d in s.breach.doors:
		s.SiteBreach.open_door(s, d, true)
	s.build_ship_nav()
	ok(s.foot_path(s.player.p, L.seat_p + Vector2(0, 90)).size() > 2, "there is a way from the breach to the bridge")
	# the way of it: shielded, then three phases, then beaten
	var F = s.SiteFinale
	var king: Dictionary = s.captain
	ok(str(king.name) == g.people.name_of("teague"), "the target is on the bridge")
	s.hurt_enemy(king, 100.0, s.player.p)
	ok(is_equal_approx(float(king.hp), float(king.max_hp)), "and can't be hurt from outside it")
	s.player.p = s.clear_spot(L.seat_p + Vector2(0, 130))
	g.settings[g.devmode.KEY] = true
	g.settings[g.devmode.GOD] = true
	s._process(0.03)
	ok(str(s.fin.phase) == "bridge", "stepping onto the bridge starts it")
	s.hurt_enemy(king, 100.0, s.player.p)
	ok(float(king.max_hp) - float(king.hp) < 20.0, "the bodyguards shield them")
	for gd in s.fin.guards:
		gd.dead = true
	s.hurt_enemy(king, 1.0e6, s.player.p)
	ok(int(s.fin.stage) == 2 and float(king.hp) > 0.0, "no hit skips a phase")
	s.hurt_enemy(king, 1.0e6, s.player.p)
	ok(int(s.fin.stage) == 2, "and there is a breath between them")
	_run(s, 7.0)
	ok(s.fin.said.has("late") == false and s.fin.spec <= F.SPEC[1], "they use their special")
	s.hurt_enemy(king, 1.0e6, s.player.p)
	ok(int(s.fin.stage) == 3 and F.SiteBreach.vacuum(s, L.seat_p + Vector2(0, 60)), "at the last third the windows blow out")
	_run(s, 5.0)
	s.fin.calm = 0.0
	s.hurt_enemy(king, 1.0e6, s.player.p)
	ok(str(s.fin.phase) == "kneel" and not king.dead, "beaten, they are yours to decide on")
	s.hurt_enemy(king, 50.0, s.player.p)
	ok(str(s.fin.phase) == "kneel", "a shot already in the air doesn't decide for you")
	g.settings[g.devmode.GOD] = false

func _to_kneel() -> Dictionary:
	var e := _at_finale()
	g.finale.launch()
	for i in range(200):
		if g.scenes.in_mode():
			break
		g.combat.step_player(int(e.wi), 0.05, false)
	var s = _aboard()
	s.fin.phase = "kneel"
	s.fin.grace = 0.0
	s.captain.surrendered = true
	return e

func test_finale_outcomes():
	for out in [0, 1]:
		var e := _to_kneel()
		var s = _aboard()
		var foe := "rust"
		var si: int = g.story.finale_si(K)
		var gs: Dictionary = g.galaxy.state()
		var total := 0.0
		for q in gs.owner:
			if str(gs.owner[q]) == foe:
				total += float(gs.strength.get(q, 0.0))
		var held: int = gs.owner.values().count(foe)
		var old: String = g.people.name_of("teague")
		var cr := float(g.S.credits)
		var clans: float = g.factions.standing("rust")
		if out == 0:
			s.player.p = s.captain.p
			s.update_near()
			ok(s.near is Dictionary and str(s.near.kind) == "fin_take", "you can take them prisoner")
			s.interact()
		else:
			s.hurt_enemy(s.captain, 5.0, s.player.p)
		ok(str(s.fin.phase) == "escape" and int(s.fin.outcome) == out, "outcome %d: then you run" % out)
		ok(s.breach.doors.all(func(d): return bool(d.open)), "every door is open on the way back")
		var y0: float = s.SiteFinale.fall_y(s)
		s.player.p = s.clear_spot(s.exit_p + Vector2(0, -30))
		for en in s.enemies:
			en.dead = true
		_run(s, 9.0)
		ok(s.SiteFinale.fall_y(s) > y0 + 60.0, "the decks go from the bow")
		s.update_near()
		s.interact()
		ok(not g.scenes.in_mode() and not g.battle.pod_on() and not g.combat.flag_down(), "the pod takes you home to your ship")
		ok(bool(g.story.rec(K).closed) and int(g.story.rec(K).branch) == out, "the chain closes on that branch")
		ok(g.story.flag("teague_captured" if out == 0 else "teague_killed"), "with its flag")
		ok(g.people.name_of("teague") != old, "a successor takes the seat (%s)" % g.people.name_of("teague"))
		ok(float(g.S.credits) > cr + 10000.0, "it pays")
		ok(g.finale.titles() == ["Anvilbreaker"] and not g.finale.career_lines().is_empty(), "you get the title")
		ok(g.purchases.refit.paint_lock(0, "war_anvil") == "" and is_zero_approx(g.purchases.refit.paint_price(0, "war_anvil")), "and the livery, free")
		var guns: Array = g.personal.st().guns + g.loadout.stowed() + g.gear.rack()
		ok(guns.filter(func(x): return str(x.key) == "maul").size() == 1, "and the gun, once")
		var now_t := 0.0
		for q in gs.owner:
			if str(gs.owner[q]) == foe:
				now_t += float(gs.strength.get(q, 0.0))
		ok(is_equal_approx(now_t, total) and gs.owner.values().count(foe) == held, "an outcast's fall costs the Clans nothing: same garrisons, same systems")
		ok(g.factions.standing("rust") >= clans, "and they don't hold it against you (%+d)" % int(g.factions.standing("rust") - clans))
		ok(g.people.name_of("haldane") == "Warmaster Bryn Haldane", "their own Warmaster stays in the seat")
		ok(str(e.bt.over) == "concord", "their fleet breaks")
		for i in range(300):
			g.gevents.step(0.1)
		ok(bool(e.get("done", false)) and bool(e.won), "and the battle is won")
		ok(g.finale.entries(g.contracts_app).is_empty() and si >= 0, "the finale is not offered again")

func test_finale_retry():
	var e := _to_kneel()
	var s = _aboard()
	s.fin.phase = "bridge"
	s.captain.surrendered = false
	s.player.p = s.exit_p
	s.update_near()
	s.interact()
	ok(not g.scenes.in_mode() and g.finale.window(e) and not bool(g.story.rec(K).closed), "fall back and the flagship is still open")
	ok(g.finale.launch(), "you can go again")
	for i in range(200):
		if g.scenes.in_mode():
			break
		g.combat.step_player(int(e.wi), 0.05, false)
	s = _aboard()
	s.die()
	ok(not g.scenes.in_mode() and not g.battle.pod_on() and not bool(e.get("done", false)), "go down aboard and the battle holds")
	g.S.current = int(e.wi)
	g.S.player = g.battle.FIELD + Vector2(400, 0)
	g.gevents.step(0.1)
	g.gevents.step(0.1)
	ok(g.finale.window(e), "fly back and it is still open")
	# the other target: not an admiral, and not the same special
	e = _at_finale("archivist")
	g.finale.launch()
	for i in range(200):
		if g.scenes.in_mode():
			break
		g.combat.step_player(int(e.wi), 0.05, false)
	s = _aboard()
	ok(s != null and str(s.captain.name) == g.people.name_of("sorrel") and str(s.mission.foe) == "guard", "the Archivist waits aboard the Reliquary")
	s.SiteFinale.special(s, s.captain)
	ok(str(s.fin.haz[0].kind) == "lance", "with a relic lance")
	s.fin.phase = "bridge"
	s.captain.stagger = 0.0
	var was: Vector2 = s.captain.p
	ok(s.SiteFinale.boss(s, s.captain, 0.1) and s.captain.p == was and is_equal_approx(float(s.captain.face), float(s.fin.face)), "they stand still behind it, turned to where it goes")
	s.captain.p = s.player.p + Vector2(60, 0)
	s.fin.haz.clear()
	s.SiteFinale.special(s, s.captain)
	for i in range(12):
		s.SiteFinale._hazards(s, 0.1)
	ok(s.fin.haz.is_empty() and s.fin.scars.marks.scars.size() > 0, "the mark on the floor comes after it")
	s.leave()

## Every frame of the 3D explosions is there, and each fleet's flagship has
## its three broken pieces, stern to bow (art/blasts.gd).
func test_blast_models():
	var B = g.blasts
	var dir := "res://assets/voxel/"
	var miss: Array = []
	var want: Array = ["vx_fx_spark", "vx_fx_spark_cold"]
	for q in [["vx_fx_blast_%d", B.FRAMES], ["vx_fx_flame_%d", B.FLAMES], ["vx_fx_plate_%d", B.PLATES], ["vx_fx_pop_%d", B.KINDS.pop[1]], ["vx_fx_nova_%d", B.KINDS.nova[1]], ["vx_fx_ring_%d", B.KINDS.ring[1]]]:
		for i in range(int(q[1])):
			want.append(str(q[0]) % i)
	for fac in ["you", "vharr", "rust", "concord"]:
		var off := -INF
		for k in range(3):
			var n: String = "%s_brk_%d" % [B.FStyle.ship(fac, "dreadnought"), k]
			want.append(n)
			var man = JSON.parse_string(FileAccess.get_file_as_string(dir + n + ".json"))
			ok(man is Dictionary and float(man.get("off", -INF)) > off, "%s sits ahead of the piece before it" % n)
			off = float(man.off) if man is Dictionary else off
	for n in want:
		if not ResourceLoader.exists(dir + str(n) + ".png"):
			miss.append(n)
	ok(miss.is_empty(), "every blast model is there %s" % [miss])
	ok(not B.add(Vector2.ZERO, 20.0) and B.live.is_empty(), "nothing is queued without a voxel layer")

## Weapon, mining and salvage effects (art/strikes.gd): the models are there,
## and without a voxel layer the flat drawing takes over.
func test_strikes():
	t.fresh()
	var K = g.strikes
	var want: Array = ["vx_fx_round", "vx_fx_rocket"]
	for q in K.ROUNDS.slice(1) + K.KINDS.values() + [["vx_fx_bite_%d", 6], ["vx_fx_grav_%d", 4], ["vx_fx_slag_%d", 3]]:
		for i in range(int(q[1])):
			want.append(str(q[0]) % i if "%d" in str(q[0]) else str(q[0]))
	var miss: Array = want.filter(func(n): return not ResourceLoader.exists("res://assets/voxel/%s.png" % n))
	ok(miss.is_empty(), "every weapon and mining model is there %s" % [miss])
	ok(K.ROUNDS.size() == g.dogfight.KINDS.size(), "every gun type has a round")
	ok(not K.spall(Vector2.ZERO, Vector2.RIGHT, 10.0) and not K.dust(Vector2.ZERO, 30.0) and K.live.is_empty(), "nothing is queued without a voxel layer")
	ok(not K.takes([Vector2.ZERO, Vector2(50, 0), Color.RED, 2.0, "unit", false]), "and beams stay flat")
	g.dogfight.spawn(Vector2.ZERO, Vector2(100, 0), 1.0, 1.0, 0, "you", 3)
	ok(K.g.dogfight.round_col(g.dogfight.b_pos.size() - 1) == g.sguns.t("rail").col, "your rounds take the gun's colour")
	g.dogfight.clear()

## Every size of ship has its own level of explosion, each bigger than the
## last, and any hull can be cut into pieces that add up to the whole.
func test_blast_levels():
	var B = g.blasts
	for c in g.combat.CLASSES:
		ok(B.LEVEL_OF.has(str(g.combat.SIZE.get(c, ""))), "%s has an explosion level" % c)
	for h in g.db.data.HULLS:
		ok(B.HULL_LEVEL.has(str(h.cls)), "your %s has one too" % h.key)
	for i in range(1, B.LEVELS.size()):
		var a: Dictionary = B.LEVELS[i - 1]
		var b: Dictionary = B.LEVELS[i]
		ok(float(b.hold) + float(b.drift) > float(a.hold) + float(a.drift) and float(b.shake) > float(a.shake) and int(b.scraps) > int(a.scraps), "level %d outdoes level %d" % [i, i - 1])
	ok(not B.kill({"cls": "fighter", "fac": "vharr", "p": Vector2.ZERO, "a": 0.0}), "no explosion without a voxel layer")
	# a solid 40 x 8 hull, 4 layers deep, in a volume atlas
	var w := 40
	var img := Image.create(w * 5, 8, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(0, 1, w * 5, 6), Color8(7, 7, 200, 255))
	for n in [2, 3]:
		var got: Array = B.slice(img, w, 8, 4, n, 11)
		var solid := 0
		var hot := 0
		for q in got:
			for y in range(8):
				for x in range(int(q.w), q.img.get_width()):
					var px: Color = q.img.get_pixel(x, y)
					if px.a > 0.5:
						solid += 1
						hot += 1 if px.r8 != 7 else 0
		ok(got.size() == n and solid == w * 6 * 4, "%d pieces hold every voxel of the hull once (%d)" % [n, solid])
		ok(hot > 0 and hot < solid / 2, "only the torn ends glow (%d)" % hot)
