extends RefCounted
## Choices during the job (dilemmas.gd, site_offer.gd): every offer comes up
## when it should, both answers do what the card says, and what they cost
## later arrives. Boards and walks the sites with the helpers of
## tests_missions.gd.

const SiteOffer := preload("res://src/stations/site_offer.gd")
const OfferCard := preload("res://src/ui/offer_card.gd")
var t
var g
var h

func _init(tests):
	t = tests
	g = tests.g
	h = preload("res://src/tests/tests_missions.gd").new(tests)

func suites() -> Array:
	return [test_roll, test_payoff, test_yield, test_hurt, test_radio, test_split, test_client, test_prisoners, test_friend, test_ammo, test_surface, test_word, test_card]

func ok(c: bool, what: String):
	t.ok(c, what)

func _go(k: String, ty: String, seed_v := 4242, patch := {}) -> Variant:
	g.S.current = 0
	g.S.worlds[0].warships = []
	var p := {"dil": k, "mtwist": null, "bonus": null, "reward": 1000.0}
	p.merge(patch, true)
	return h._board(ty, seed_v, p)

## A quiet moment long enough for them to speak up.
func _hear(room, secs := 4.0) -> bool:
	for i in range(int(secs / 0.05)):
		if SiteOffer.is_open(room):
			return true
		h._top_up(room)
		room.player.since_hit = 99.0
		room.enemies.map(func(e): if not e.dead and not e.get("surrendered", false): e.state = "patrol")
		room._process(0.05)
	return SiteOffer.is_open(room)

## Walk out and be paid. Returns the pay.
func _out(room) -> float:
	var cr := float(g.S.credits)
	h._walk(room, room.exit_p, false)      # (leaving alone whoever you let go)
	room.near = {"kind": "exit"}
	room.interact()
	return float(g.S.credits) - cr

func _boss(room) -> Dictionary:
	for e in room.enemies:
		if e.boss:
			return e
	return {}

func _down(room, but: Dictionary):
	for e in room.enemies:
		if not e.dead and not is_same(e, but):
			room.hurt_enemy(e, 99999.0, e.p)

func test_roll():
	var d = g.dilemmas
	d.auto = true
	var n := 0
	var seen := {}
	for i in range(600):
		var o: Dictionary = g.ground.make_offer(i % 2 == 1)
		if o.has("dil"):
			n += 1
			seen[o.dil] = true
			ok(str(o.type) in d.TABLE[o.dil].types and not str(o.foe) in d.TABLE[o.dil]["not"], "%s fits a %s job against %s" % [o.dil, o.type, o.foe]) if not str(o.type) in d.TABLE[o.dil].types else null
	ok(n > 130 and n < 260, "about one on-foot contract in three has an offer (%d of 600)" % n)
	ok(seen.size() == 9, "every station offer comes up (%s)" % str(seen.keys()))
	var m := {"type": "bounty", "foe": "bandit", "seed": 5, "named": "x"}
	for i in range(40):
		m.seed = i
		d.roll(m)
	ok(not m.has("dil"), "a named boss never makes one")
	d.auto = false
	for k in d.TABLE:
		var tb: Dictionary = d.TABLE[k]
		ok(not (tb.types as Array).is_empty() or not (tb.surface as Array).is_empty(), "%s belongs to a job" % k)
		for e in ["keep", "take"]:
			ok(str(tb[e].label).length() <= 24 and tb[e].terms.any(func(x): return x[0]), "%s, %s: a short name and something in it for you" % [k, e])

func test_payoff():
	for take in [false, true]:
		var room = _go("payoff", "bounty")
		if room == null:
			return
		var b := _boss(room)
		_down(room, b)
		room.hurt_enemy(b, 99999.0, b.p)
		ok(not b.dead and b.surrendered and SiteOffer.beaten(room), "a beaten boss gives up instead of dying")
		room.hurt_enemy(b, 99999.0, b.p)
		ok(not b.dead, "and the rest of the burst doesn't kill them")
		h._walk(room, b.p + Vector2(0, 30), false)
		ok(_hear(room), "they make an offer face to face")
		ok(not room.objective.done, "nothing is settled yet")
		SiteOffer.answer(room, take)
		if take:
			room.check_objective()
			ok(room.objective.done and str(b.pact) == "walk", "paid off: the job is over and they walk")
			var bad := int(g.dilemmas.st().broken)
			var got := _out(room)
			ok(absf(got - 1600.0) < 60.0, "1.6 times the pay, from them (%d)" % int(got))
			ok(int(g.dilemmas.st().broken) == bad + 1 and g.dilemmas.st().freed.size() == 1, "your word is broken and they are out there")
			ok(g.ground.active().is_empty(), "the contract is over")
			ok(g.ground.offers("legal").size() >= 1 and g.dilemmas.hub_text() != "", "the hub has something to say about it")
		else:
			room.player.p = b.p + Vector2(0, 14)
			room.update_near()
			ok(str(room.near.kind) == "offer_cuff", "taken in: cuff them")
			room.interact()
			room.check_objective()
			ok(room.objective.done and b.dead and b.cuffed, "cuffed, and the job is done")
			var got2 := _out(room)
			ok(absf(got2 - 1000.0) < 1.0, "full pay (%d)" % int(got2))

func test_yield():
	for take in [false, true]:
		var room = _go("yield", "clear", 4242, {"tier": 1})
		if room == null:
			return
		room.offer.start = 9
		var left: Array = room.enemies.filter(func(e): return str(e.role) != "drone").slice(0, 3)
		for e in room.enemies:
			if not left.any(func(x): return is_same(x, e)):
				room.hurt_enemy(e, 99999.0, e.p)
		left[0].state = "fight"
		room._process(0.05)
		ok(left.all(func(e): return e.surrendered) and room.alive() == 0, "the last three throw down their guns")
		ok(not room.objective.done, "and wait to hear")
		ok(_hear(room), "they ask")
		SiteOffer.answer(room, take)
		room._process(0.05)
		ok(room.objective.done, "the site is clear either way")
		var si: int = g.ground.system_here()
		var got := _out(room)
		ok(absf(got - (1000.0 if take else 1100.0)) < 1.0, "pays %d" % int(got))
		ok(g.dilemmas.truce(si) == take, "a truce only for letting them go")
		if take:
			ok(g.travel_events._spared("ambush", int(g.S.current)) == "" and g.travel_events._spared("storm", int(g.S.current)) == "storm", "no ambushes here while it lasts")
	# shoot one with their hands up
	var r2 = _go("yield", "clear", 99)
	r2.offer.start = 9
	var l2: Array = r2.enemies.filter(func(e): return str(e.role) != "drone").slice(0, 3)
	for e in r2.enemies:
		if not l2.any(func(x): return is_same(x, e)):
			r2.hurt_enemy(e, 99999.0, e.p)
	l2[0].state = "fight"
	r2._process(0.05)
	h._tick(r2, 2.0)                  # one of them may have to get up from their work first
	r2.hurt_enemy(l2[0], 99999.0, l2[0].p)
	ok(l2[0].dead and not l2[1].surrendered and str(l2[1].state) == "fight" and not r2.mission.has("dil"), "shoot one with their hands up and the others fight on")
	h._kill_all(r2)
	r2.check_objective()
	ok(r2.objective.done, "and it is the plain job again")
	_out(r2)

func test_hurt():
	for ty in ["rescue", "hostage"]:
		for take in [false, true]:
			var room = _go("hurt", ty, 101)
			if room == null:
				return
			h._kill_all(room)
			var ps: Dictionary = g.personal.st()
			ps.medpens = 1
			ps.guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
			ps.gun = 0
			room.swapped()
			var all: Array = room.hostages if ty == "hostage" else [room.crew]
			for w in all:
				h._walk(room, w.p + Vector2(0, 12))
				room.update_near()
				room.interact()
				h._tick(room, 1.5)
			ok(_hear(room), "%s: one of them can't walk" % ty)
			var who: Dictionary = room.offer.who
			ok(who.lame and not who.following, "%s: they stay where they are" % ty)
			h._walk(room, who.p + Vector2(0, 14))
			SiteOffer.answer(room, take)
			if take:
				ok(int(ps.medpens) == 0 and who.following and not SiteOffer.laden(room), "%s: a medpen and they are up" % ty)
			else:
				ok(SiteOffer.laden(room) and SiteOffer.pace(room) < 1.0, "%s: on your shoulders" % ty)
				ok(str(g.personal.gun().key) == "pistol", "the pistol comes out")
				ok(SiteOffer.grip(room, {"hold": "rifle"}) > 1.0 and SiteOffer.grip(room, {"hold": "pistol"}) == 1.0, "a rifle is hard work one-handed, a pistol isn't")
				room.player.roll_cd = 0.0
				room.roll()
				ok(float(room.player.roll) <= 0.0 and not room.want_sprint(Vector2.RIGHT), "no rolling or sprinting")
				SiteOffer.use(room, {"kind": "offer_down"})
				ok(not SiteOffer.laden(room), "set down")
				h._tick(room, 0.5)
				room.player.p = who.p
				room.update_near()
				ok(room.near is Dictionary and str(room.near.kind) == "offer_lift", "and there to pick up")
				room.interact()
				ok(SiteOffer.laden(room), "up again")
			h._walk(room, room.exit_p)
			h._wait_done(room, 12.0)
			ok(room.objective.done, "%s: everyone out" % ty)
			var got := _out(room)
			ok(absf(got - (1000.0 if take else 1150.0)) < 1.0, "%s: pays %d" % [ty, int(got)])
	var r3 = _go("hurt", "rescue", 101)
	g.personal.st().medpens = 0
	ok(SiteOffer._lock(r3, "hurt") != "", "no medpen to give, no choice")
	r3.leaving = true
	g.scenes.exit({})

func test_radio():
	for take in [false, true]:
		var room = _go("poison", "core")
		if room == null:
			return
		h._kill_all(room)
		h._walk(room, room.objective.p + Vector2(0, 20))
		room.update_near()
		room.interact()
		ok(_hear(room), "someone calls about the core")
		var col := float(g.orgs.value("colonies")) + float(g.orgs.value("frontier"))
		SiteOffer.answer(room, take)
		h._kill_all(room)
		var got := _out(room)
		ok(absf(got - (400.0 if take else 1000.0)) < 1.0, "the core pays %d" % int(got))
		if take:
			ok(float(g.orgs.value("colonies")) + float(g.orgs.value("frontier")) > col + 80.0, "the settlers remember")
			ok(g.ground.hidden_lock() != "", "the Back Room is shut")
			g.dilemmas.st().dark = 0.0

func test_split():
	for take in [false, true]:
		var room = _go("split", "vault")
		if room == null:
			return
		h._kill_all(room)
		h._walk(room, room.objective.p + Vector2(0, 40))
		ok(_hear(room), "a rival crew calls at the vault")
		var n: int = room.alive()
		SiteOffer.answer(room, take)
		if take:
			ok(room.allies.size() >= 3 and room.alive() == n, "they come in on your side")
			ok(room.downed(true) == 0, "and aren't counted as crew you hired")
		else:
			ok(room.alive() > n, "they come in shooting")
		room.objective.taken = true
		var its: Array = room.vault_loot()
		ok(its.any(func(i): return str(i.k) == "relic") != take, "the relics go to whoever you agreed")
		room.check_objective()
		h._kill_all(room)
		var got := _out(room)
		ok(absf(got - (500.0 if take else 1000.0)) < 1.0, "the vault pays %d" % int(got))

func test_client():
	for take in [false, true]:
		var room = _go("client", "assassin")
		if room == null:
			return
		var v := _boss(room)
		h._kill_all(room)
		room.player.p = room.clear_spot(v.p + Vector2(0, 40))
		room.hurt_enemy(v, 99999.0, v.p)
		ok(not v.dead and v.surrendered, "the fixer gives up")
		ok(_hear(room), "and talks")
		SiteOffer.answer(room, take)
		if not take:
			room._process(0.05)
			ok(not v.surrendered and str(v.state) == "fight", "they run for it")
			room.hurt_enemy(v, 99999.0, v.p)
			room.check_objective()
		ok(room.objective.done, "the job is done")
		ok(g.law.wanted(g.ground.system_here()) == (1 if take else 2), "a lighter record for a faked one")
		var got := _out(room)
		ok(absf(got - 1000.0) < 1.0, "full pay either way (%d)" % int(got))
	# the client finds out
	var d = g.dilemmas
	d.st().due = [{"t": 0.0, "name": "Test Fixer", "wi": 0, "back": 300.0}]
	g.S.credits = 5000.0
	d.step()
	ok(float(g.S.credits) == 4700.0 and d.dark_text() != "" and d.st().due.is_empty(), "a faked death can come out")
	d.st().dark = 0.0

func test_prisoners():
	for run in [["raid", false, false], ["raid", true, false], ["strike", true, true]]:
		var room = _go("prisoners", run[0])
		if room == null:
			return
		h._kill_all(room)
		ok(room.offer.cells.size() >= 2, "prisoners are locked in beside a charge")
		for c in room.offer.cells:
			ok(room.path_to(room.exit_p, c.p).size() > 1 and not room.blocked(c.p, 5.0), "and you can get to them")
		for c in room.objective.charges:
			room.plant(c)
		h._kill_all(room)
		room.alarm_wave = 0
		ok(_hear(room), "they shout when the charges are set")
		SiteOffer.answer(room, run[1])
		if run[1]:
			ok(float(room.offer.fuse) >= 45.0, "the fuse is lit (%d s)" % int(room.offer.fuse))
			if run[2]:
				room.offer.fuse = 0.1
				h._tick(room, 0.5)
				ok(room.offer.blown and room.hostages.is_empty() and float(room.player.hp) > 0.0, "too slow, and they are lost")
			else:
				for c in room.offer.cells:
					h._walk(room, c.p + Vector2(0, 12))
					room.update_near()
					room.interact()
				h._walk(room, room.exit_p)
				h._tick(room, 3.0)
				ok(room.offer.has("fuse"), "time enough to walk it")
		var got := _out(room)
		ok(absf(got - (1250.0 if run[1] and not run[2] else 1000.0)) < 1.0, "%s: pays %d" % [str(run), int(got)])

func test_friend():
	for take in [false, true]:
		for sd in [101, 2027]:
			var room = _go("friend", "escort", sd)
			if room == null:
				return
			h._kill_all(room)
			room.objective.stage = "return"
			room.player.p = room.clear_spot(room.objective.p + Vector2(0, 30))
			room.vip.p = room.player.p
			ok(_hear(room), "the engineer hears a friend on the radio")
			var n: int = room.alive()
			SiteOffer.answer(room, take)
			if take:
				ok(room.alive() >= n + 2 and room.offer.friend.p.distance_to(room.player.p) > 100.0, "a guarded room")
				h._kill_all(room)
				h._walk(room, room.offer.friend.p + Vector2(0, 12))
				room.update_near()
				room.interact()
				h._tick(room, 1.5)
				ok(room.offer.friend.following, "freed")
			h._walk(room, room.exit_p)
			h._wait_done(room, 15.0)
			h._tick(room, 3.0)
			var got := _out(room)
			ok(absf(got - (1250.0 if take else 1000.0)) < 1.0, "the escort pays %d" % int(got))

func test_ammo():
	for take in [false, true]:
		var room = _go("ammo", "defend")
		if room == null:
			return
		g.personal.st().guns = [{"key": "rifle", "r": 0}]
		g.personal.st().gun = 0
		g.loadout.restock(false)
		room.objective.wave = int(room.objective.waves) - 1
		room.objective.next = 1.0
		h._kill_all(room)
		var had: int = SiteOffer.spare(room)
		ok(_hear(room), "the crew ask before the last wave")
		ok(int(room.objective.wave) == int(room.objective.waves) - 1, "which waits for the answer")
		SiteOffer.answer(room, take)
		ok(SiteOffer.spare(room) == had - (2 if take else 0), "magazines handed over")
		ok(room.allies.size() == (2 if take else 0), "two of them stand with you")
		for i in range(400):
			h._kill_all(room)
			h._tick(room, 0.05)
			if room.objective.done:
				break
		ok(room.objective.done, "the last wave comes and goes")
		_out(room)

func test_surface():
	var by: Dictionary = h._surface_offers()
	for run in [["payoff", "bounty"], ["yield", "clear"], ["hurt", "rescue"], ["insurer", "salvage"], ["hush", "salvage"]]:
		if not by.has(run[1]):
			continue
		for take in [false, true]:
			var o: Dictionary = by[run[1]][0]
			var room = h._land(o, {"dil": run[0], "mtwist": null, "bonus": null, "reward": 1000.0, "foe": "bandit", "tier": 2})
			if room == null:
				continue
			g.personal.st().medpens = 2
			match run[0]:
				"payoff":
					var b := _boss(room)
					_down(room, b)
					room.player.p = room.clear_spot(b.p + Vector2(0, 40))
					room.hurt_enemy(b, 99999.0, b.p)
				"yield":
					room.offer.start = 9
					var left: Array = room.enemies.filter(func(e): return str(e.role) != "drone").slice(0, 2)
					for e in room.enemies:
						if not left.any(func(x): return is_same(x, e)):
							room.hurt_enemy(e, 99999.0, e.p)
					left[0].state = "fight"
					room._process(0.05)
				"hurt":
					h._kill_all(room)
					room.player.p = room.crew.p + Vector2(0, 12)
					room.update_near()
					room.interact()
				_:
					h._kill_all(room)
					for s in room.salvage_pts:
						room.finish_cut(s)
			ok(_hear(room, 6.0), "%s comes up on a planet" % run[0])
			SiteOffer.answer(room, take)
			if run[0] == "hurt":
				if not take and not SiteOffer.laden(room):
					SiteOffer._lift(room, room.offer.who)
				room.player.p = room.ramp_p
				if take:
					room.crew.p = room.ramp_p
				h._tick(room, 0.3)
			elif run[0] == "payoff" and not take:
				SiteOffer.use(room, {"kind": "offer_cuff", "e": _boss(room)})
			room._process(0.05)
			ok(room.objective.done, "%s: done" % run[0])
			var cr := float(g.S.credits)
			room.leave()
			var want: float = {"payoff:true": 1600.0, "yield:false": 1100.0, "hurt:false": 1150.0, "insurer:true": 1500.0, "hush:true": 1400.0}.get("%s:%s" % [run[0], str(take)], 1000.0)
			ok(absf(float(g.S.credits) - cr - want) < 60.0, "%s %s pays %d" % [run[0], str(take), int(float(g.S.credits) - cr)])
			g.scenes.exit({})

func test_word():
	var d = g.dilemmas
	var s: Dictionary = d.st()
	ok(not d.cold() and d.tier_for(false, 3) == 3 and d.pay_mult(true) == 1.0, "a clean name changes nothing")
	for i in range(3):
		d.break_word(4)
	ok(d.cold() and d.tier_for(false, 3) == 2 and d.tier_for(false, 1) == 1 and d.pay_mult(false) < 1.0 and d.pay_mult(true) > 1.0, "three times and lawful clients hold back, the Back Room doesn't")
	ok(d.tier_for(true, 1) <= maxi(1, g.ground.top_tier()), "but never past what you can take")
	for i in range(d.MEND):
		d.after({"type": "clear", "wi": 0, "seed": i, "illegal": false, "reward": 10.0, "foe": "bandit"})
	ok(not d.cold(), "kept jobs mend it")
	# someone you let go turns up again
	s.freed = [{"name": "Old Teague", "foe": "rust", "t": -9999.0}]
	d.auto = true
	var both := {}
	for i in range(60):
		var r: Dictionary = d.returning({"type": "clear", "seed": i, "wi": 0})
		if not r.is_empty() and not both.has(r.friend):
			both[r.friend] = i
	ok(both.size() == 2, "as a friend or an enemy")
	for fr in both:
		s.freed = [{"name": "Old Teague", "foe": "rust", "t": -9999.0}]
		var room = h._board("clear", both[fr], {"dil": null, "mtwist": null})
		h._tick(room, 20.0)
		if fr:
			ok(room.allies.any(func(a): return str(a.name) == "Old Teague"), "they come in to help")
		else:
			ok(room.enemies.any(func(e): return str(e.name) == "Old Teague" and not e.boss), "they come in after you")
		ok(s.freed.is_empty(), "once")
		room.leaving = true
		g.scenes.exit({})
	d.auto = false
	g.legacy.deed("choice", 0, "", "", 1, "payoff:take|Old Teague")
	ok(g.legacy.gossip(0).any(func(x): return str(x.line).contains("Old Teague")), "the crowds talk about it")

func test_card():
	var c = g.controls
	ok(c.conflicts("offer_keep", "kb").is_empty() and c.conflicts("offer_take", "pad").is_empty(), "the answer keys clash with nothing")
	for k in g.dilemmas.TABLE:
		var room = _go("poison", "core")
		if room == null:
			return
		room.offer = {"k": k, "stage": "open", "left": 9.0, "calm": true, "hold": 0.3, "side": 1, "need": "", "who": {"p": room.player.p}}
		room.mission.dil = k
		room.vip = {"p": room.player.p}
		var card = OfferCard.new(room)
		room.hud.add_child(card)
		card._process(0.2)
		ok(card.opts.size() == 2 and card.size.y < 330.0, "%s: the card fits (%d high)" % [k, int(card.size.y)])
		card.queue_free()
		room.leaving = true
		g.scenes.exit({})
