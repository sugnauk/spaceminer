extends RefCounted
## Bosses you kill once (src/careers/once.gd) and the mini bosses you can meet
## again (src/onfoot/ringleaders.gd). Group: once.

const Once := preload("res://src/careers/once.gd")
const Leaders := preload("res://src/onfoot/ringleaders.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")
const Suits := preload("res://src/onfoot/suits.gd")
const Tactics := preload("res://src/onfoot/foe_tactics.gd")
const STEP := 1.0 / 60.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_once_list, test_once_outlaw, test_once_giants, test_once_space, test_once_homes, test_once_trail, test_once_kept, test_leader_table, test_leader_tricks]

func ok(c: bool, what: String):
	t.ok(c, what)

func open_all():
	t.fresh()
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	g.S.unlocked = g.db.planets.size()
	g.ground.st().done = 40
	g.S.stats["alphas"] = 9
	g.bhunts.st().met = true

func test_once_list():
	open_all()
	var all: Array = Bosses.TABLE.keys() + g.dhunts.BEASTS.keys() + g.giants.FORMS.keys() + g.giants.KINDS.keys().filter(func(k): return not g.giants.KINDS[k].has("forms"))
	var a := all.duplicate()
	var b := Once.ORDER.duplicate()
	a.sort()
	b.sort()
	ok(a == b, "every outlaw and giant is on the list, once %s" % str(a.filter(func(k): return not k in b)))
	ok(Once.ORDER.all(func(k): return Once.CLUES.has(k) and g.once.name_of(k) != "" and not "%" in g.once.where(k)), "with a clue and somewhere to look")
	var short: Array = []
	for id in Once.MAKES:
		var p: Dictionary = g.once.parts(id)
		for b2 in g.crafting.bps():
			var q := str(b2.get("item", "")).split(":")
			if q.size() == 3 and q[2] == str(Once.MAKES[id]):
				for k in b2.loot:
					if p.has(k):
						p[k] = int(p[k]) - int(b2.loot[k])
					elif str(k).substr(2, 1) == "_":
						short.append(k)
		if p.is_empty() or p.values().any(func(n): return int(n) != 0):
			short.append(id)
	ok(short.is_empty(), "a giant gives just what its whole set takes %s" % str(short))

func test_once_outlaw():
	open_all()
	var si: int = g.bosses.homes("ivy")[0]
	ok(range(30).any(func(_i): return str(g.bosses.offer(si).get("named", "")) == "ivy"), "alive, she is wanted")
	var m: Dictionary = g.bosses.make("ivy", si)
	g.ground.st().offers.legal = [m.duplicate(true)]
	var e := {"named": "ivy"}
	g.bosses.spoils(e, {"tier": 2})
	ok(g.once.dead("ivy") and g.ground.st().offers.legal.is_empty(), "dead, her contract comes off the board")
	ok(range(60).all(func(_i): return str(g.bosses.offer(si).get("named", "")) != "ivy" and g.travel_events.amb.boss_for(si) != "ivy") and not g.runs.callers(si).has("ivy"), "and no board, ambush or caller brings her back")
	# you went down with the contract still open: nobody is there the second time
	m.spoils = []
	g.S.current = int(m.wi)
	g.ground.st().active = m
	g.ground.board()
	var room = g.scenes.mode_node
	ok(not room.enemies.any(func(x): return x.has("named")) and room.objective.done, "go back for your gear and the place is only guarded")
	room.leave()
	if g.scenes.in_mode():
		g.scenes.exit()

func test_once_giants():
	open_all()
	for id in ["hill", "stone"]:
		var kind := "ray" if id == "stone" else str(id)
		var m := {}
		for si in range(g.db.systems.size()):
			m = g.giants.make_id(id, si)
			if not m.is_empty():
				break
		ok(not m.is_empty() and g.once.giant(m.hunt) == id, "%s: a contract by its name" % id)
		var s: Dictionary = g.sites.site(str(m.site_key))
		g.bhunts.st().open = m
		g.giants.on_kill(m, m.hunt)
		g.ground.st().done = 200
		ok(g.once.dead(id) and g.bhunts.open().is_empty() and not kind in g.bhunts.kinds_at(s) and range(g.db.systems.size()).all(func(si): return g.giants.make_id(id, si).is_empty()), "%s: killed, there is no other anywhere" % id)
	ok(range(g.db.systems.size()).any(func(si): return not g.giants.make_id("spotted", si).is_empty()), "the Stone stingray's cousin is still about")
	var story := {"story_job": 1, "wi": 0, "tier": 3}
	g.giants.on_kill(story, {"kind": "kraken", "name": "x"})
	ok(not g.once.dead("kraken"), "a story's giant is another one")

func test_once_space():
	open_all()
	g.giants.st().kills["worm"] = 1
	var h = g.dhunts
	h.auto = false
	ok(not h.sends("ram") and g.once._open("moon") and not g.once._open("ram"), "nobody leads you to the Old Ram before you own a big ship")
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).cls) == "L" and not h.sends("ram"):
			g.S.hull_owned.append(i)
	var seen: Array = []
	for i in range(h.BEASTS.size()):
		ok(h.ring(), "she has another (%d)" % i)
		var b := str(h.st().open.beast)
		ok(not b in seen, "one you haven't killed: " + b)
		seen.append(b)
		h.take()
		h.came_out("won")
	ok(h.next_beast() == "" and not h.ring() and h.entries(null).is_empty(), "and when all are dead she has none")
	ok((g.once.st().owed as Array).any(func(it): return str(it.k) == "sr_vein"), "the Storm cloud ray gave its parts")

## The two that have a home of their own (careers/haunts.gd).
func test_once_homes():
	open_all()
	var h = g.haunts
	var si: int = g.db.system_of(h.planet("stilt"))
	ok(range(g.db.systems.size()).all(func(x): return g.giants.places("stilt", x).all(func(s): return str(s.key) == "old_stand")) and not g.giants.places("stilt", si).is_empty(), "a boss with a home is nowhere else")
	ok(g.once.where("stilt").contains(str(g.db.planets[h.planet("stilt")].name)), "a clue names its planet")
	h.beat("stilt")
	ok(h.beaten("stilt") and g.once.dead("stilt") and g.once.st().trail.size() == 1, "killed at home, it is dead for good, and leads you on")
	g.once.kill("moon")
	ok(h.beaten("moon") and h.found("moon"), "and the other way round: its place has changed")
	open_all()
	h.st().beaten["stilt"] = 1.0
	ok(g.once.dead("stilt"), "one beaten at home in an older save stays dead")

func test_once_trail():
	open_all()
	g.ground.st().done = 0
	g.once.kill("ivy")
	ok(g.once.led("malo") and g.once.st().trail.size() == 1, "one boss leads to the next, a little harder")
	var si: int = g.bosses.homes("malo")[0]
	ok(str(g.bosses.offer(si).get("named", "")) == "malo", "whose contract is up in their region, new pilot or not")
	ok(g.once.where("malo").contains(str(g.db.planets[g.haunts.planet("malo")].name)), "and you are told where: " + g.once.where("malo"))
	g.once.kill("malo")
	ok(not g.once.led("malo") and g.once.led("hill") and str(g.bhunts.st().tip) == "hill", "a clue to a giant goes to Hedda")
	g.once.kill("king")
	ok(g.once.dead("king") and not g.once.dead("dax"), "in any order")
	for id in Once.ORDER:
		g.once.kill(id)
	ok(g.once.st().trail.is_empty() and g.once.st().dead.size() == Once.ORDER.size(), "until nobody is left")

func test_once_kept():
	open_all()
	var o = g.once
	ok(o.rescue([{"k": "suit:torso:oni", "n": 1}]).is_empty(), "while she lives, what you lose of hers is lost")
	o.kill("ivy")
	o.kill("worm")
	var kept: Array = o.rescue([{"k": "suit:torso:oni", "n": 1}, {"k": "gun:leech:3", "n": 1}, {"k": "gw_ember", "n": 2}, {"k": "suit:torso:marine", "n": 1}, {"k": "gold", "n": 1}])
	ok(kept.size() == 3 and o.owes("suit:torso:oni") and g.bosses.has_gun("ivy"), "after, it is kept for you, and only that")
	var guns: int = g.home.guns().size()
	g.home.guns().clear()
	o.deliver()
	ok(g.personal.owns("torso", "oni") and not g.losses.aboard("torso", "oni") and g.home.guns().any(func(x): return str(x.key) == "leech") and int(g.losses.safe().get("gw_ember", 0)) == 2 and o.st().owed.is_empty(), "and turns up at your base (%d guns before)" % guns)
	# a body box that runs out
	g.loadout.pack_add("gw_fang", 1)
	g.loadout.pack_add("gold", 1)
	var bx: Dictionary = g.loadout.make_box("site:x", "X", 0, Vector2.ZERO)
	ok(o.st().owed.is_empty(), "nothing yet while it waits for you")
	g.losses.drop(bx)
	ok(o.st().owed.size() == 1 and str(o.st().owed[0].k) == "gw_fang", "gone, the fang is kept %s" % str(o.st().owed))
	o.st().owed = []
	g.loadout.pack_add("gw_fang", 1)
	g.losses.strip()
	ok(o.st().owed.size() == 1, "nor lost with a ship")

func test_leader_table():
	open_all()
	var bad: Array = []
	for nm in Leaders.ROSTER:
		var d: Dictionary = Leaders.ROSTER[nm]
		if not Suits.is_set(str(d.set)) or Bosses.earned(str(d.set)) or not Tactics.GUNS.has(str(d.gun)) or not d.trick in ["dark", "charge", "friends"]:
			bad.append(nm)
		for h in ["fall0", "fall1", "down"]:
			if not FileAccess.file_exists("res://assets/voxel/vx_act_set_%s_%s.json" % [d.set, h]):
				bad.append("%s %s" % [d.set, h])
		for q in d.loot:
			if g.loadout.item_name(str(q[0])) in ["", str(q[0])]:
				bad.append(str(q[0]))
	ok(bad.is_empty(), "every mini boss has ordinary armour, a gun, a trick and loot that exists %s" % str(bad))

func _meet(nm: String) -> Array:
	open_all()
	var m: Dictionary = g.ground.make_offer(false, "bounty")
	m.merge({"boss": nm, "foe": "bandit", "tier": 2, "theme": "bunker"}, true)
	m.erase("mtwist")
	g.S.current = int(m.wi)
	g.ground.st().active = m
	g.ground.board()
	var room = g.scenes.mode_node
	var e: Dictionary = room.enemies.filter(func(x): return x.has("leader"))[0]
	room.enemies = [e]
	e.state = "fight"
	room.player.hp = 9000.0
	return [room, e]

func _part(room):
	room.leave()
	if g.scenes.in_mode():
		g.scenes.exit()
	g.ground.abandon()

func test_leader_tricks():
	var q := _meet("Sister Lark")
	ok(str(q[1].name) == "Sister Lark" and str(q[1].outfit.torso) == "shinobi" and str(q[1].gun) == "smg", "she is there in her own gear")
	q[1].hp = float(q[1].max_hp) * 0.6
	q[0].step_enemy(q[1], STEP)
	ok(q[0].blackout > 0.0 and q[0].lamp_light(1, Vector2.ZERO).is_empty(), "hurt, she puts the lights out")
	for i in range(int(Leaders.DARK_T / STEP) + 2):
		g.leaders.step(q[0], STEP)
	ok(q[0].blackout == 0.0 and int(q[1].darks) == 1, "and they come back")
	q[0].hurt_enemy(q[1], 1.0e6, q[0].player.p)
	var body: Array = q[0].drops.filter(func(x): return str(x.kind) == "body")
	ok(body.size() == 1 and body[0].items.any(func(it): return str(it.k).begins_with("gun:smg")) and body[0].items.any(func(it): return str(it.k) == "chip"), "she carries what she is known for")
	ok(g.once.st().dead.is_empty(), "and you may meet her again")
	_part(q[0])
	q = _meet("Jory Sands")
	q[1].hp = float(q[1].max_hp) * 0.4
	for i in range(3):
		q[0].step_enemy(q[1], STEP)
	ok(q[0].enemies.size() == 3, "Jory Sands calls two in, once")
	_part(q[0])
	q = _meet("Hob Carrow")
	var room = q[0]
	var e: Dictionary = q[1]
	var spot := Vector2.INF
	for i in range(16):
		var p: Vector2 = e.p + Vector2.from_angle(i * TAU / 16.0) * 100.0
		# (a crate he clips stops him, as it should: a clear lane)
		if spot == Vector2.INF and room.los(e.p, p) and range(1, 13).all(func(k): return not room.blocked(e.p.lerp(p, k / 12.0), 18.0)):
			spot = p
	ok(spot != Vector2.INF, "with room to run at you")
	room.player.p = spot
	e.rush = 0.0
	var life := float(room.player.hp) + float(room.player.shield)
	var still := true
	var from: Vector2 = e.p
	for i in range(90):
		g.leaders.act(room, e, STEP)
		if i < int(Leaders.RUSH_WIND / STEP) - 2:
			still = still and e.p == from
	ok(still and (e.p as Vector2).distance_to(from) > 40.0, "Hob Carrow puts his head down first, then runs")
	ok(float(room.player.hp) + float(room.player.shield) < life, "and it hurts to stand there")
	_part(room)
