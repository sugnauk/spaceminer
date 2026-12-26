extends RefCounted
## Taking what you smuggle (src/onfoot/highs.gd).

const Boosts := preload("res://src/onfoot/boosts.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_pocket, test_rush_and_crash, test_starsalt_slows, test_driftmoss_numbs, test_cindrite_gun, test_habit, test_guards, test_back_rooms]

func ok(c: bool, what: String):
	t.ok(c, what)

func _clean():
	g.boosts.st().clear()
	g.boosts.clear()
	g.highs.st().habit = {}
	g.highs.st().at = -99999.0
	g.highs.rate = 1.0
	g.highs.calm_t = 0.0
	g.highs.watched = 0.0
	g.contraband.st().hold = {}

func _site():
	var gr = g.ground
	var m: Dictionary = gr.make_offer(false)
	m.merge({"type": "clear", "foe": "bandit", "tier": 3, "seed": 4242, "wi": int(g.S.current)}, true)
	gr.st().active = m
	gr.board()
	return g.scenes.mode_node

func _leave():
	g.boosts.clear()
	g.scenes.exit({})

func test_pocket():
	_clean()
	ok(Boosts.DRUGS == g.contraband.GOODS.keys(), "every illegal good can be taken, or loaded")
	ok(g.highs.pocket_lock("starsalt") != "", "no dose without the goods aboard")
	g.contraband.st().hold = {"starsalt": 10}
	for i in range(Boosts.DOSE_MAX):
		ok(g.highs.pocket("starsalt"), "a dose goes in your pocket")
	ok(not g.highs.pocket("starsalt") and g.boosts.doses() == Boosts.DOSE_MAX and g.merchant.contra_have("starsalt") == 10 - Boosts.DOSE_MAX, "three and no more, each out of your hold")
	ok(g.boosts.stims() == 0 and g.boosts.room("rush") == Boosts.STIM_MAX, "they take no room from your stims")
	g.highs.put_back("starsalt")
	ok(g.boosts.doses() == 2 and g.merchant.contra_have("starsalt") == 8, "and one goes back")
	ok(g.highs.lock("starsalt") != "", "nothing to take in the pilot's seat")
	for k in Boosts.DRUGS:
		ok(g.boosts.text(k) != "" and g.boosts.card(k) != "", "%s says what it does" % k)
	_clean()

func test_rush_and_crash():
	_clean()
	var s = _site()
	g.boosts.add("burnrush", 1)
	g.personal.st()["stim"] = "burnrush"
	ok(s.stim() and g.highs.on("burnrush"), "the stim key takes it")
	ok(g.personal.dmg_mult() > 1.6 and g.boosts.free_sprint() and g.highs.in_blood(), "a rush")
	ok(not g.boosts.take("burnrush", s), "one at a time")
	g.boosts.step(31.0, s)
	ok(g.highs.off("burnrush") and g.boosts.buff("spd") < -0.3, "then you can hardly walk")
	g.boosts.step(60.0, s)
	ok(not g.highs.high() and g.boosts.buff("spd") == 0.0, "and it is over")
	_leave()
	_clean()

func test_starsalt_slows():
	_clean()
	var s = _site()
	g.boosts.add("starsalt", 1)
	ok(g.highs.take_now("starsalt"), "taken from the inventory")
	for i in range(60):
		g.highs.slow(1.0 / 60.0, s)
	var dt: float = g.highs.slow(0.1, s)
	ok(dt < 0.05 and absf(g.highs.own(dt) - 0.1) < 0.001, "everything slows but you")
	ok(g.highs.sway(Vector2.RIGHT, 1.0) == Vector2.RIGHT, "steady while it lasts")
	g.boosts.left = 0.0
	ok(g.highs.sway(Vector2.RIGHT, 1.0) != Vector2.RIGHT and g.boosts.buff("spread") < 0.0, "then your hands shake")
	_leave()
	_clean()

func test_driftmoss_numbs():
	_clean()
	var s = _site()
	g.boosts.add("driftmoss", 1)
	g.highs.take_now("driftmoss")
	s.player.shield = 0.0
	s.hurt_flash = 0.0
	var hp: float = s.player.hp
	s.hurt_player(10.0, s.player.p + Vector2(50, 0), true)
	ok(s.hurt_flash == 0.0 and float(s.player.hp) < hp and float(s.player.hp) > hp - 8.0, "a hit does less and you don't feel it")
	_leave()
	_clean()

func test_cindrite_gun():
	_clean()
	var s = _site()
	g.boosts.add("cindrite", 1)
	g.highs.take_now("cindrite")
	ok(not g.highs.high() and not g.highs.in_blood(), "it goes in the gun, not in you")
	var b := {"col": Color.WHITE}
	g.highs.arm(b)
	ok(b.get("cinder", false), "the shots burn")
	var hp: float = s.player.hp
	var n := 0
	while g.boosts.active() and n < 500:
		g.highs.fired(s)
		n += 1
	ok(n > 3 and n < 500 and float(s.player.hp) < hp and float(s.player.hp) >= 1.0 and int(s.player.ammo) == 0, "fired without a rest it cooks off (%d shots)" % n)
	_leave()
	_clean()

func test_habit():
	_clean()
	var s = _site()
	var first: float = g.highs.dose("burnrush", 25.0)
	var k1: float = g.highs.bite("burnrush")
	var second: float = g.highs.dose("burnrush", 25.0)
	ok(k1 == 1.0 and g.highs.bite("burnrush") < k1 and second > first, "the next one does less and costs more")
	var was: float = g.S.play_time
	g.S.play_time = was + g.highs.EASE * 3.0
	ok(g.highs.habit("burnrush") == 0.0 and not g.highs.in_blood(), "time off it puts that right")
	g.S.play_time = was
	ok(s != null, "on foot")
	_leave()
	_clean()

func test_guards():
	_clean()
	var n := {"p": Vector2(60, 0), "face": PI, "style": "guard"}
	ok(g.highs.eyes(n, Vector2.ZERO) and not g.highs.eyes(n.merged({"face": 0.0}, true), Vector2.ZERO) and not g.highs.eyes(n.merged({"style": "crew"}, true), Vector2.ZERO), "only a guard looking your way can tell")
	var si: int = range(g.db.systems.size()).filter(func(i): return g.contraband.illegal_here("starsalt", i) and g.contraband.illegal_here("burnrush", i))[0]
	var was := int(g.S.current)
	g.S.current = int(g.db.systems[si].worlds[0]) if g.db.systems[si].has("worlds") else was
	var here: int = g.db.system_of(int(g.S.current))
	ok(g.authority.penalty("high", here) != [], "being high there is against the law")
	g.boosts.add("starsalt", 2)
	g.highs.searched()
	ok(g.boosts.doses() == 0 and g.highs.calm_t > 0.0 and str(g.law.st().record.back().kind) == "contraband", "searched with doses on you: they go, and it's possession")
	g.highs.searched()
	ok(str(g.law.st().record.back().kind) == "high", "with none it is only a fine")
	g.law.st().record.clear()
	g.law.set_wanted(here, 0)
	g.S.current = was
	_clean()

## The back rooms: one to a base, somebody in each wants one, the house sells.
func test_back_rooms():
	_clean()
	var dens = preload("res://src/tests/tests_dens.gd").new(t)
	for id in g.dens.DENS:
		var room = dens._aboard(id)
		var b = room.back
		room.player.p = room.at(0, room.deck.back.at[0], room.deck.back.at[1])
		ok(b.inside() and b.users.list.size() >= 7 and not b.stacks.is_empty(), "%s has its back room, with people in it" % id)
		for u in b.users.list:
			var q: Vector2 = u.p
			ok(room.FLOORS[0].grid.at(int(q.x / room.T), int((q.y - room.oy(0)) / room.T)) != 0, "%s stands on the floor" % str(u.key))
		var want: Array = b.users.wanting()
		ok(not want.is_empty() and want.size() < b.users.list.size(), "some want one, some have had theirs")
		var u: Dictionary = want[0]
		g.contraband.st().hold = {}
		ok(not b.users.sell(u) and not b.users.is_high(u), "you can't sell what you haven't got")
		g.contraband.st().hold = {str(u.k): 2}
		var cr: float = g.S.credits
		ok(b.users.sell(u) and g.btrade.spare(str(u.k)) == 1 and is_equal_approx(float(g.S.credits), cr + g.btrade.user_price(str(u.k))), "one dose out of the hold, paid for")
		ok(b.users.is_high(u) and g.btrade.feed(str(u.key), str(u.k)) == 0.0, "it takes, and they don't want another yet")
		g.S.play_time = float(g.S.play_time) + g.btrade.FED + 1.0
		ok(not b.users.is_high(u), "later they do")
		b.step(0.1)
		dens._off()
	g.contraband.st().hold = {}
	g.boosts.clear()
	g.S.credits = 0.0
	ok(not g.btrade.house_buy("starsalt"), "the house gives nothing away")
	g.S.credits = 1.0e6
	ok(g.btrade.house_buy("starsalt") and g.boosts.count("starsalt") == 1 and g.S.credits < 1.0e6, "it sells you one")
	for i in range(5):
		g.btrade.house_buy("starsalt")
	ok(g.boosts.doses() == g.boosts.DOSE_MAX, "until your pocket is full")
	for k in g.boosts.DRUGS:
		ok(g.btrade.house_price(k) > g.btrade.user_price(k), "nobody lives off carrying %s across the room" % k)
	_clean()
