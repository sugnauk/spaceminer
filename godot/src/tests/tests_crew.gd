extends RefCounted
## Your crew (onfoot/crew.gd): who they are, haggling, where they live, what
## they do, pods and rescues, and them walking about (stations/crew_life.gd).
## Run with the headless suite in tests.gd.

const Oruun := preload("res://src/stations/oruun.gd")
const Thessil := preload("res://src/stations/thessil.gd")
const Gen := preload("res://src/onfoot/crew_gen.gd")
const Crew := preload("res://src/onfoot/crew.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")
const Look := preload("res://src/onfoot/crew_look.gd")
const People := preload("res://src/broadside/people.gd")
const CrewUI := preload("res://src/ui/crew_ui.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_crew_people, test_crew_haggle, test_crew_berths, test_crew_work, test_crew_pods, test_crew_rescue, test_crew_hurt, test_crew_loss, test_crew_station, test_crew_city, test_crew_page, test_crew_aboard, test_crew_home]

func ok(c: bool, what: String):
	t.ok(c, what)

func _fly(k: String):
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.data.HULLS[i].get("key", "")) == k:
			g.S.hull_id = i
	g.ship.compute()

func _take(key: String, job := "") -> Dictionary:
	var c := Gen.roll(key)
	if job != "":
		c.job = job
	return g.crew.hire(c, 0.0)

func _run(secs: float, docked := false):
	for i in range(int(secs)):
		g.crew.step(1.0, docked)

func test_crew_people():
	var names := {}
	var kinds := {}
	var earned := 0
	for i in range(300):
		var c := Gen.roll("test:%d" % i)
		names[c.name] = true
		kinds[c.kind] = true
		for s in ["helmet", "torso", "legs"]:
			earned += 1 if Bosses.earned(str((c.set as Dictionary).get(s, ""))) else 0
	ok(names.size() > 200, "crew: 300 people have many names (%d)" % names.size())
	ok(kinds.size() == 4, "crew: humans, Oruun, Thessil and robots")
	ok(str(Gen.roll("same")) == str(Gen.roll("same")), "crew: the same person every time")
	for k in Gen.SPECIAL:
		var c := Gen.special(k)
		ok(str(c.name) != "" and Gen.JOBS.has(c.job), "crew: %s is somebody" % k)
		earned += 1 if Bosses.earned(str((c.set as Dictionary).get("torso", ""))) else 0
	ok(earned == 0, "crew: nobody wears armour only bosses drop (%d)" % earned)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var odd := 0
	for i in range(120):      # robes, armour or a coat: whatever a neighbour has on, they can join
		var them = [Oruun, Thessil][i % 2]
		var look: Dictionary = them.passer(rng, [0], i % 3 == 0)
		var c := Gen.from_npc({"style": "oruun", "look": look}, "neighbour:%d" % i)
		var race := "thessil" if i % 2 == 1 else "oruun"
		odd += 0 if c.kind == race and str(c.folk.get("face", "")) == "vx_chr_%s_head_%s" % [race, look.head] and str(c.folk.get("race", "oruun")) == race else 1
	ok(odd == 0, "crew: Oruun and Thessil out of a crowd keep their own face (%d)" % odd)
	var m := _take("saved")
	var back = JSON.parse_string(JSON.stringify(m))
	ok(Gen.plain(back.folk) == m.folk, "crew: their clothes come back from a save")

	var out: Array = []
	for d in Gen.JOBS.values() + Gen.SPECIAL.values():
		for o in ([d.out] if d.get("out") is String else d.get("out", [])):
			for a in ["sweep0", "sweep1", "rub0", "rub1", "water", "carry", "cards0", "cards1", "work0", "work1"]:
				if not ResourceLoader.exists("res://assets/voxel/vx_folk_%s_a_%s.png" % [o, a]):
					out.append(o + " " + a)
	ok(out.is_empty(), "crew: whatever they wear has a pose for the chores and the cards %s" % [out])

func test_crew_haggle():
	var c := Gen.roll("deal")
	g.S.credits = 1000000.0
	var h: Dictionary = g.crew.haggle(c, "k1")
	ok(float(h.floor) < float(h.ask) and float(h.floor) > float(h.ask) * 0.5, "haggle: they would settle for less, not for nothing")
	ok(g.crew.offer(h, float(h.ask)) == "deal", "haggle: the asking price is always a deal")
	var h2: Dictionary = g.crew.haggle(c, "k2")
	var n := 0
	while str(h2.end) == "" and n < 9:
		g.crew.offer(h2, 100.0)
		n += 1
	ok(str(h2.end) == "walk" and n == 2, "haggle: two insults and they walk off (%d)" % n)
	ok(g.crew.hire_lock("k2") != "" and g.crew.hire_lock("k3") == "", "haggle: they won't talk again for a while")
	_run(Crew.SULK + 2.0)
	ok(g.crew.hire_lock("k2") == "", "haggle: and then they will")
	var h3: Dictionary = g.crew.haggle(c, "k3")
	var fl := float(h3.floor)
	ok(g.crew.drink(h3) and float(h3.floor) < fl and not g.crew.drink(h3), "haggle: one drink brings the price down")
	var ask := float(h3.ask)
	g.crew.offer(h3, float(h3.floor) * 0.8)
	ok(str(h3.end) == "" and float(h3.ask) < ask and float(h3.ask) >= float(h3.floor), "haggle: a low bid brings a counter-offer")
	g.S.credits = 10.0
	ok(g.crew.hire(c, 5000.0).is_empty(), "haggle: no money, no crew")
	g.S.credits = 6000.0
	ok(not g.crew.hire(c, 5000.0, "k4").is_empty() and is_equal_approx(float(g.S.credits), 1000.0) and g.crew.st().hired.has("k4"), "haggle: paid and hired")

func test_crew_berths():
	for i in range(8):
		_take("b%d" % i)
	_fly("sparrow")
	ok(g.crew.aboard().is_empty() and g.crew.at_base().size() == 8, "berths: a small fighter takes nobody")
	_fly("nomad")
	ok(g.crew.aboard().size() == 3, "berths: three on a medium ship")
	_fly("paragon")
	ok(g.crew.aboard().size() == 6 and g.crew.at_base().size() == 2, "berths: six on a large one")
	var last: Dictionary = g.crew.list()[7]
	g.crew.first(int(last.id))
	ok(is_same(g.crew.aboard()[0], last), "berths: you say who comes first")
	last.duty = false
	ok(not g.crew.aboard().any(func(c): return is_same(c, last)), "berths: who stays at the base stays there")
	for i in range(20):
		_take("full%d" % i)
	ok(g.crew.list().size() == Crew.MOST, "berths: no more than %d" % Crew.MOST)

func test_crew_work():
	_fly("paragon")
	ok(g.companions.on_job("engineer").is_empty(), "work: nobody at the engines")
	var fuel: float = g.crew.fuel_k()
	for j in ["pilot", "engineer", "gunner", "medic", "navigator", "trader"]:
		_take("w" + j, j)
	ok(str(g.companions.on_job("engineer").name) == str(g.crew.at("engineer").name), "work: the engineer mends")
	ok(not g.companions.on_job("copilot").is_empty(), "work: the co-pilot flies")
	ok(g.crew.fuel_k() < fuel and g.crew.sale() > 0.0 and g.crew.perk("heal") > 0.0, "work: navigator, quartermaster and medic")
	ok(g.crew.gunners().size() == 1, "work: one gunner")
	var slots: Array = g.pilot.turret_crew()
	ok(slots.is_empty() or slots.any(func(s): return s.has("name")), "work: the gunner takes a turret")
	g.S.hull_id = 0
	_fly("sparrow")
	ok(is_equal_approx(g.crew.fuel_k(), 1.0) and g.companions.on_job("engineer").is_empty(), "work: nobody works from the base")
	var c: Dictionary = g.crew.list()[0]
	c.skill = 1
	c.traits = []
	_fly("paragon")
	_run(Crew.LEARN + 4.0)
	ok(int(c.skill) == 2, "work: they get better with time aboard")

func test_crew_pods():
	_fly("nomad")
	for i in range(3):
		_take("p%d" % i).traits = []
	g.S.player = Vector2(4000, 0)
	g.S.velocity = Vector2.ZERO
	g.crew.wrecked(g.S.player)
	ok(g.crew.adrift().size() == 3 and g.crew.list().size() == 3, "pods: everybody gets out")
	ok(g.crew.marks().size() == 3 and g.crew.pods().size() == 3, "pods: three pods, marked")
	var c: Dictionary = g.crew.adrift()[0]
	ok((c.pod.p as Vector2).distance_to(g.S.player) > 200.0, "pods: near the wreck, not on it")
	g.S.current = int(c.pod.wi)
	g.S.player = Vector2(-90000, 0)
	_run(3000.0)
	ok(g.crew.list().size() == 3, "pods: they wait as long as it takes")
	g.S.player = c.pod.p
	g.S.velocity = Vector2(900, 0)
	_run(2.0)
	ok(not (c.pod as Dictionary).is_empty(), "pods: not at that speed")
	g.S.velocity = Vector2.ZERO
	_run(2.0)
	ok((c.pod as Dictionary).is_empty() and bool(c.ride) and float(c.hurt) > 0.0, "pods: picked up, hurt")
	_fly("sparrow")
	ok(g.crew.aboard().size() == 1, "pods: they ride along even on a small ship")
	_run(2.0, true)
	ok(g.crew.aboard().is_empty() and g.crew.at_base().size() == 1, "pods: and rest at your base once you dock")
	var back = JSON.parse_string(JSON.stringify(g.crew.adrift()[0].pod.id))
	ok(int(back) >= 900000, "pods: their numbers stay clear of other rescues")

func test_crew_rescue():
	_fly("nomad")
	var c := _take("r1")
	g.crew.wrecked(Vector2(4000, 0))
	g.S.player = Vector2(-90000, 0)
	g.S.credits = 10.0
	ok(not g.crew.book(int(c.id)), "rescue: not for free")
	g.S.credits = 100000.0
	ok(g.crew.book(int(c.id)) and float(g.S.credits) < 100000.0 and g.crew.marks().is_empty(), "rescue: booked and paid")
	ok(not g.crew.book(int(c.id)), "rescue: once is enough")
	_run(Crew.RESCUE_TIME + 4.0, true)
	ok((c.pod as Dictionary).is_empty() and float(c.hurt) > 0.0, "rescue: home, hurt")
	ok(g.crew.aboard().is_empty(), "rescue: and off duty until they are well")
	_run(Crew.HURT + 4.0, true)
	ok(float(c.hurt) <= 0.0 and g.crew.aboard().size() == 1, "rescue: well again and back aboard")

func test_crew_hurt():
	_fly("nomad")
	var a := _take("h1")
	var b := _take("h2")
	a.traits = []
	b.traits = ["lucky"]
	for c in [a, b]:
		c.hurt = Crew.HURT
		c.fly_hurt = true
	ok(g.crew.aboard().size() == 2, "hurt: you can take them along anyway")
	g.crew.wrecked(Vector2(4000, 0))
	g.S.player = Vector2(-90000, 0)
	ok(float(a.pod.air) > 0.0 and float(b.pod.air) <= 0.0, "hurt: their pod only holds so long, unless they are lucky")
	_run(Crew.HURT_AIR + 4.0)
	ok(g.crew.by_id(int(a.id)).is_empty() and not g.crew.by_id(int(b.id)).is_empty(), "hurt: nobody came, and they are gone")

## Losing the ship for real, by the usual way.
func test_crew_loss():
	_fly("nomad")
	for i in range(2):
		_take("l%d" % i)
	g.S.current = 0
	g.S.player = Vector2(5200, 900)
	g.pilot.die("a test")
	ok(g.crew.adrift().size() == 2, "loss: your crew are in their pods")
	ok(g.crew.pods().all(func(p): return int(p.wi) == 0 and (p.p as Vector2).distance_to(Vector2(5200, 900)) < 700.0), "loss: near where she went down")
	var said: Array = g.crew.list().map(func(c): return g.crew.where(c))
	ok(str(said[0]).contains("escape pod"), "loss: and you can read where they are")

func test_crew_city():
	var fh: int = g.db.capital_planet(1)
	for si in range(3):
		g.progress.open_system(si)
	g.S.unlocked = maxi(int(g.S.unlocked), fh + 1)
	g.S.credits = 5000.0     # the landing fee
	g.travel(fh)
	g.landing.choose("city_forgeheart")
	var sc = g.sites.scene()
	ok(sc != null, "city: landed")
	if sc == null:
		return
	var n: Dictionary = sc.npcs.filter(func(x): return str(x.model) in ["folk", "plate"])[0]
	n.moving = false
	sc.player.moving = false
	sc.player.p = n.p + Vector2(8, 8)
	var near = g.crew.beside(sc, sc.npcs)
	ok(near != null and str(near.kind) == "person", "city: anyone in the street can be asked")
	if near != null:
		var who: Dictionary = near.n
		var key: String = g.crew.key_of(sc, who)
		g.S.credits = 500000.0
		sc.near = near
		sc.interact()
		ok(sc.modal is CrewUI.Haggle, "city: and you talk about the price")
		if sc.modal is CrewUI.Haggle:
			var ui = sc.modal
			ui.offer(float(ui.h.ask))
			ui.close()
			ok(g.crew.list().size() == 1 and g.crew.st().hired.has(key) and not sc.npcs.has(who), "city: hired off the street")
	sc.leave()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit()
	g.landing.st().site = ""

## Your crew on the Wristlink: every button does something.
func test_crew_page():
	_fly("nomad")
	for i in range(4):
		_take("pg%d" % i)
	g.ui.open("crew")
	var l: Array = g.crew.list()
	var press := func(text: String):
		for b in g.ui.body.find_children("*", "Button", true, false):
			if b.text.to_lower() == text.to_lower() and not b.disabled and not b.is_queued_for_deletion():
				b.pressed.emit()
				return true
		return false
	var top: Dictionary = l[0]
	ok(press.call("Stay at base") and not bool(top.duty), "page: send somebody to the base")
	ok(press.call("First berth") and not is_same(l[0], top), "page: and somebody else to the front")
	g.ui.win.visible = false

func test_crew_station():
	g.exchange._swap(g.exchange.SCENE, {"wi": 0, "label": "STATION", "sub": ""})
	var room = g.exchange.node
	var seek: Array = room.crowd.npcs.filter(func(n): return n.has("mate"))
	ok(seek.size() >= 2, "station: people looking for a ship (%d)" % seek.size())
	ok(room.desk_p != Vector2.INF, "station: a rescue desk")
	g.S.credits = 500000.0
	var n: Dictionary = seek[0]
	var key: String = g.crew.key_of(room, n)
	var ui = CrewUI.Haggle.new(g, room, g.crew.person(room, n), key, n)
	room.open_modal(ui)
	ui.offer(float(ui.h.ask))
	ok(g.crew.list().size() == 1 and not room.crowd.npcs.has(n), "station: hired, and gone from the crowd")
	ui.close()
	var any: Dictionary = room.crowd.npcs.filter(func(x): return not x.has("mate") and str(x.style) != "oruun")[0]
	ok(str(g.crew.person(room, any).name) != "", "station: anyone in the crowd can be asked")
	var desk = CrewUI.Desk.new(g, room)
	room.open_modal(desk)
	desk.close()
	g.exchange._swap(g.exchange.SCENE, {"wi": 0, "label": "STATION", "sub": ""})
	ok(not g.exchange.node.crowd.npcs.any(func(x): return str(x.get("mate_key", "")) == key), "station: and not there next time")

func _lived_in(room, m, what: String):
	m.refresh()
	ok(m.folk.size() == m.here().size() and m.folk.size() > 0, "%s: everybody has a place" % what)
	ok(m.folk.filter(func(b): return b.place != null and str(b.place.kind) in ["seat", "side"]).size() >= mini(3, m.folk.size()), "%s: most of them round the table" % what)
	var bad := 0
	var far := 0.0
	var was: Array = m.folk.map(func(b): return b.p)
	for i in range(6000):
		m.step(0.05)
		for k in range(m.folk.size()):
			var b: Dictionary = m.folk[k]
			far = maxf(far, (b.p as Vector2).distance_to(was[k]))
			if bool(b.moving) and (b.path as Array).size() > 1 and i % 20 == 0 and (b.path as Array).size() < 40 and not m.open(m.cell(b.path[0])):
				bad += 1
	ok(far > 20.0, "%s: they get up now and then" % what)
	_busy(m, what)
	ok(bad == 0, "%s: and walk round the furniture (%d)" % [what, bad])
	ok(room != null, what)

## Chores and cards (crew_chores.gd, crew_game.gd).
func _busy(m, what: String):
	var done := {}
	for k in m.chores.KINDS:
		for i in range(900):
			for b in m.folk:
				b.till = INF
			if m.folk.any(func(b): return b.next != null):
				m.step(0.05)
		for b in m.folk:
			b.till = INF
			if m.chores.can(b, k) and b.next == null and b.chore.is_empty() and m.chores.give(b, k):
				for i in range(2400):
					m.step(0.05)
					var how: Dictionary = {} if b.chore.is_empty() else m.chores.pose(b, m.t)
					if how.has("arms"):
						ok(g.exchange.node.vox.has_sprite("vx_folk_%s_a_%s" % [Look.who(b.c).job, how.arms]), "%s: a pose for %s in %s" % [what, how.arms, Look.who(b.c).job]) if not done.has(k) else null
						done[k] = true
					if b.chore.is_empty():
						break
				break
	ok(done.size() >= 2, "%s: they do chores %s" % [what, done.keys()])
	for b in m.folk:
		b.chore = {}
		b.till = INF
	for i in range(900):
		m.step(0.05)
	m.game.stop()
	if m.folk.filter(func(b): return m.game._may(b)).size() < 2 or m.game.own().is_empty() and m.game.pairs().is_empty():
		return
	ok(m.game.start(), "%s: two of them agree to a game" % what)
	for i in range(900):
		if not m.game.live:
			m.step(0.05)
	ok(m.game.live and m.game.on.size() == 2, "%s: and sit down to it" % what)
	var n = m.game.near(m.game.hub)
	ok(n != null and n.who.size() == 2 and str(People.who(n.who[0]).name) == str(m.game.on[0].c.name), "%s: you can sit in for either" % what)
	m.game.stop()
	for b in m.folk:
		b.till = 0.0

func test_crew_aboard():
	for k in ["nomad", "forge", "paragon", "monarch"]:
		_fly(k)
		if g.crew.list().is_empty():
			for i in range(8):
				_take("a%d" % i)
		g.exchange._swap(g.exchange.HANGAR, {"wi": 0, "aboard": true, "label": "ABOARD", "sub": ""})
		var room = g.exchange.node
		room._process(0.01)
		var m = room.mates
		ok(m != null, "aboard %s: they are there" % k)
		if m == null:
			continue
		_lived_in(room, m, "aboard " + k)
		g.aboard.alarm = true
		for i in range(440):         # the Monarch is 64 rows long, and they sleep a long way from the engines
			m.step(0.05)
		ok(m.alarm and m.folk.all(func(b): return b.place != null and not bool(b.sit)), "aboard %s: everyone at their station in the alarm" % k)
		g.aboard.alarm = false
		for i in range(600):
			m.step(0.05)
		ok(m.folk.any(func(b): return b.place != null and str(b.place.kind) in ["seat", "side"]), "aboard %s: and back to the table" % k)

func test_crew_home():
	for i in range(5):
		_take("hm%d" % i)
	_fly("sparrow")
	g.home.take_new()
	g.home.cells()
	g.exchange._swap(g.exchange.BASE, {"wi": g.base.base_wi(), "home": true, "label": "HOME BASE", "sub": ""})
	var room = g.exchange.node
	room.arrive = -1.0
	room._process(0.01)
	ok(room.mates != null, "home: they are there")
	_lived_in(room, room.mates, "home")
	ok(not room.mates.game.own().is_empty(), "home: the games table is theirs too")
	var b: Dictionary = room.mates.folk[0]
	b.moving = false
	var near = room.mates.near(b.p)
	ok(near != null and str(near.kind) == "mate", "home: you can talk to them")
	room.open_modal(CrewUI.Mate.new(g, room, near.c))
	ok(room.modal != null, "home: their card opens")
	room.modal.close()
