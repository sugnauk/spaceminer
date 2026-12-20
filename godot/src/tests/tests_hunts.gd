extends RefCounted
## v0.80 named outlaws (outlaws.gd) and galaxy events (galaxy_events.gd).
## Run with the headless suite in tests.gd (dev: -- --smoke --hunts-only).

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_roster, test_roam, test_encounter_and_flee, test_wingman_and_hideout, test_capture, test_trail_and_tips,
		test_event_from_battle, test_event_fight, test_event_pace, test_board_entries]

func ok(c: bool, what: String):
	t.ok(c, what)

func _space():
	g.S.current = 0
	g.S.player = Vector2(2600, 0)
	g.S.velocity = Vector2.ZERO
	g.S.worlds[0].warships = []

func _stubs() -> int:
	return g.S.worlds.filter(func(w): return w.get("stub", false)).size()

func _first() -> Dictionary:
	return g.outlaws.roster()[0]

## Put an outlaw right next to you, at your planet.
func _here(o: Dictionary):
	o.wi = 0
	o.p = (g.S.player as Vector2) + Vector2(120, 0)
	o.hunted = true

func _ships(o: Dictionary, key: String) -> Array:
	return g.S.worlds[0].warships.filter(func(s): return int(s.get(key, -1)) == int(o.id))

func test_roster():
	var r: Array = g.outlaws.roster()
	ok(r.size() == g.outlaws.ROSTER, "outlaws: the wanted list fills to %d (got %d)" % [g.outlaws.ROSTER, r.size()])
	var ids := {}
	for o in r:
		ids[int(o.id)] = true
		ok(int(o.tier) >= 1 and int(o.tier) <= 4, "outlaws: tier Standard to Elite")
		ok((o.wings as Array).size() == int(g.outlaws.WINGS[int(o.tier)]), "outlaws: wingmen by tier")
		ok(float(o.bounty) > 0.0 and int(o.hide) >= 0, "outlaws: a bounty and a hideout")
		ok(str(o.name) != "" and str(o.alias) != "", "outlaws: a name and an alias")
	ok(ids.size() == r.size(), "outlaws: ids are unique")
	# saves: the list lives in its own store section
	ok(g.S.has("outlaws") and (g.S.outlaws.list as Array).size() == r.size(), "outlaws: saved in S.outlaws")

func test_roam():
	var o := _first()
	var b0 := float(o.bounty)
	var moved := false
	var w0 := int(o.wi)
	for i in range(6):
		o.move_t = 0.0
		g.outlaws.step(1.1)
		if int(o.wi) != w0:
			moved = true
	ok(moved or g.outlaws.territory(int(o.tier)).size() <= 1, "outlaws: they move between planets")
	ok(float(o.bounty) > b0, "outlaws: the bounty grows as they roam")
	ok(float(o.bounty) <= float(o.base) * g.outlaws.GROWTH_CAP + 1.0, "outlaws: bounty growth is capped")

func test_encounter_and_flee():
	_space()
	var o := _first()
	_here(o)
	o.state = "roam"
	g.outlaws.step(0.05)
	var ace: Dictionary = g.outlaws.ace_ship(o)
	ok(not ace.is_empty(), "outlaws: the ace shows up inside tracking range")
	ok(_ships(o, "wing_of").size() == (o.wings as Array).size(), "outlaws: the wingmen fly with them")
	ok(g.outlaws.hud_text().begins_with("WANTED"), "outlaws: HUD tracks a hunted outlaw")
	# hurt below the flee line: they jump out for the hideout
	ace.hp = float(ace.max_hp) * 0.2
	g.outlaws.step(0.05)
	ok(g.outlaws.ace_ship(o).is_empty(), "outlaws: a badly hurt outlaw jumps out")
	ok(str(o.state) == "hide" and int(o.wi) == int(o.hide), "outlaws: and runs for the hideout")
	ok(float(o.hp) < 0.3, "outlaws: the damage is remembered")
	ok(not g.outlaws.get_outlaw(int(o.id)).is_empty(), "outlaws: still on the wanted list")

func test_wingman_and_hideout():
	_space()
	var o := _first()
	_here(o)
	o.hide = 0
	o.state = "hide"
	o.hide_known = false
	g.outlaws.step(0.05)
	ok(_ships(o, "guard_of").size() == int(g.outlaws.GUARDS[int(o.tier)]), "outlaws: point-defence batteries guard the hideout")
	var wings: Array = _ships(o, "wing_of")
	var n0: int = (o.wings as Array).size()
	var c0 := float(g.S.credits)
	if not wings.is_empty():
		var w: Dictionary = wings[0]
		w.by_player = true
		g.combat.destroy(0, w)
		ok((o.wings as Array).size() == n0 - 1, "outlaws: a downed wingman stays dead")
		ok(o.hide_known, "outlaws: their nav log gives up the hideout")
		ok(float(g.S.credits) > c0, "outlaws: a wingman pays a share of the bounty")
	# at the hideout they fight to the end: no fleeing
	var ace: Dictionary = g.outlaws.ace_ship(o)
	ace.hp = float(ace.max_hp) * 0.1
	g.outlaws.step(0.05)
	ok(not g.outlaws.ace_ship(o).is_empty(), "outlaws: no running from the hideout")
	var c1 := float(g.S.credits)
	var bounty := float(o.bounty)
	ace.by_player = true
	g.combat.destroy(0, ace)
	ok(g.outlaws.get_outlaw(int(o.id)).is_empty(), "outlaws: a destroyed outlaw leaves the list")
	ok(absf(float(g.S.credits) - c1 - roundf(bounty)) < 2.0, "outlaws: the warrant pays the bounty (%s)" % str(float(g.S.credits) - c1))
	ok(int(g.outlaws.st().killed) == 1, "outlaws: counted")
	# a new name takes their place
	g.outlaws.st().new_t = 0.0
	g.outlaws.step(1.1)
	ok((g.outlaws.st().list as Array).size() == g.outlaws.ROSTER, "outlaws: a new outlaw joins the list")

func test_capture():
	_space()
	var cell := -1
	for i in range(g.db.data.HULLS.size()):
		if int(g.db.data.HULLS[i].get("cells", 0)) > 0:
			cell = i
	ok(cell >= 0, "outlaws: some hull has a prisoner cell")
	if cell < 0:
		return
	g.S.hull_id = cell
	var o := _first()
	_here(o)
	g.outlaws.step(0.05)
	var ace: Dictionary = g.outlaws.ace_ship(o)
	ok(not ace.is_empty(), "outlaws: ace out for capture")
	var c0 := float(g.S.credits)
	var bounty := float(o.bounty)
	ace.disabled = true
	ok(g.merc.capture(0, ace), "outlaws: merc.capture takes an outlaw aboard")
	ok(absf(float(g.S.credits) - c0 - roundf(bounty * g.merc.CAPTURE_MULT)) < 2.0, "outlaws: alive pays the capture rate")
	ok(int(g.outlaws.st().caught) == 1, "outlaws: captures counted")

func test_trail_and_tips():
	_space()
	var o := _first()
	o.hunted = true
	# put them on another planet of your system with stale intel
	var si: int = g.db.system_of(0)
	var other := -1
	for w in g.galaxy.planets_of(si):
		if int(w) != 0 and int(w) < g.S.worlds.size():
			other = int(w)
	if other < 0:
		other = 0
	o.wi = other
	o.p = g.outlaws.park_pos(other)
	o.intel = {"wi": -1 if other != 0 else 1, "t": -999.0, "how": ""}
	o.intel.wi = 0 if other != 0 else 1
	g.bus.emit_event("location_entered", {"wi": 0, "site": "", "how": "jump"})
	ok(int(o.intel.wi) == int(o.wi), "outlaws: your scanner picks up the drive trail in their system")
	# tip-offs need a station
	g.S.player = Vector2(99999, 99999)
	ok(not g.outlaws.buy_tip(int(o.id)), "outlaws: no tip-offs out in space")
	g.S.player = g.fuel.pump().p
	g.S.credits = 1e7
	if g.fuel.at_station():
		var c0 := float(g.S.credits)
		ok(g.outlaws.buy_tip(int(o.id), true), "outlaws: buy a hideout tip at a station")
		ok(o.hide_known and float(g.S.credits) < c0, "outlaws: the hideout tip reveals it for a price")

# ------------------------------------------------------------------ events

## A non-home system near you, held by a faction and known.
func _near_system() -> int:
	var best := -1
	var bd := 99
	for si in range(g.db.systems.size()):
		if g.db.is_home(si):
			continue
		var r: Array = g.galaxy.route(g.db.system_of(0), si, false)
		if r.size() > 1 and r.size() - 1 < bd:
			bd = r.size() - 1
			best = si
	return best

func _event() -> Dictionary:
	var si := _near_system()
	var s: Dictionary = g.galaxy.state()
	s.owner[str(si)] = "concord"
	s.strength[str(si)] = 40.0
	s.known[str(si)] = 1
	s.contested[str(si)] = {"att": "vharr", "def": "concord", "s": 50.0, "from": si, "t": 0.0}
	g.gevents.scan()
	return g.gevents.event_at(g.gevents.battle_planet(si))

func test_event_from_battle():
	var e := _event()
	ok(not e.is_empty(), "events: a sim battle near you becomes a galaxy event")
	if e.is_empty():
		return
	ok(str(e.foe) == "vharr" and str(e.ally) == "concord", "events: you fight the Vharr")
	var c: Dictionary = g.galaxy.state().contested[str(e.si)]
	ok(float(c.get("pace", 1.0)) < 1.0 and int(c.ev) == int(e.id), "events: the battle is slowed while the event runs")
	ok(g.gevents.name_of(e).begins_with("Vharr incursion"), "events: named for the attacker")
	ok(g.gevents.left(e) > 0.0, "events: timed")
	# a quiet galaxy launches its own incursion
	g.gevents.st().list.clear()
	g.galaxy.state().contested.clear()
	var inc: Dictionary = g.gevents.incursion()
	ok(not inc.is_empty(), "events: a quiet galaxy launches an incursion near you")

func test_event_fight():
	var e := _event()
	if e.is_empty():
		ok(false, "events: event for the fight test")
		return
	ok(g.gevents.join(int(e.id)) and e.joined, "events: join from the board")
	var wi := int(e.wi)
	g.S.worlds[wi].warships = []
	g.gevents.reinforce(e, 30.0)
	var foes: Array = g.S.worlds[wi].warships.filter(func(s): return str(s.get("ev_side", "")) == "vharr")
	var allies: Array = g.S.worlds[wi].warships.filter(func(s): return str(s.get("ev_side", "")) == "concord")
	ok(foes.size() == int(g.gevents.FOES[int(e.tier)]) and allies.size() > 0, "events: both sides at the battle line")
	ok(g.combat._foes(foes[0], allies[0]), "events: the sides fight each other")
	var c: Dictionary = g.galaxy.state().contested[str(e.si)]
	var s0 := float(c.s)
	var c0 := float(g.S.credits)
	var f: Dictionary = foes[0]
	f.by_player = true
	g.combat.destroy(wi, f)
	ok(int(e.kills) == 1, "events: your kill counts")
	ok(float(g.S.credits) - c0 >= float(g.merc.BOND.small) * g.pay.found_mult() * 1.7, "events: bonds pay more than a normal combat bond")
	ok(float(c.s) < s0, "events: your kill weakens their side of the sim battle")
	# the attackers break: your side held
	c.s = 0.0
	g.galaxy.state().strength[str(e.si)] = 40.0
	var c1 := float(g.S.credits)
	e.until = float(g.S.play_time) - 1.0
	g.gevents.step(1.1)
	ok(e.get("done", false), "events: ends on its timer")
	ok(e.get("won", false) and float(g.S.credits) > c1, "events: a held system pays the victory bonus")
	ok(g.S.worlds[wi].warships.filter(func(s): return int(s.get("ev", -1)) == int(e.id)).is_empty(), "events: the battle line clears")

func test_event_pace():
	var si := _near_system()
	var s: Dictionary = g.galaxy.state()
	s.owner[str(si)] = "concord"
	s.strength[str(si)] = 40.0
	s.contested[str(si)] = {"att": "vharr", "def": "concord", "s": 50.0, "from": si, "t": 0.0, "pace": 0.1}
	g.gsim.battles(2.0, true)
	var slow := 50.0 - float(s.contested[str(si)].s)
	s.strength[str(si)] = 40.0
	s.contested[str(si)] = {"att": "vharr", "def": "concord", "s": 50.0, "from": si, "t": 0.0}
	g.gsim.battles(2.0, true)
	var fast := 50.0 - float(s.contested[str(si)].s)
	ok(slow > 0.0 and slow < fast * 0.2, "events: an event battle runs at a tenth of the pace (%.2f vs %.2f)" % [slow, fast])

func test_board_entries():
	var stubs := _stubs()
	_event()
	var keys: Array = g.contracts_app.entries().map(func(e): return str(e.key))
	# placing outlaws, events, bounties and rescues by a far planet's ring
	# must not generate that planet's whole belt (it bloated saves by MBs)
	ok(_stubs() == stubs, "board: posting work elsewhere generates no far belts (%d of %d planets still ungenerated)" % [_stubs(), stubs])
	ok(keys.any(func(k): return k.begins_with("outlaw:")), "board: outlaws on the Contracts app")
	ok(keys.any(func(k): return k.begins_with("event:")), "board: galaxy events on the Contracts app")
	var o := _first()
	o.hunted = true
	var e: Dictionary = g.gevents.live()[0]
	g.gevents.join(int(e.id))
	g.marks.invalidate()
	ok(not g.marks.by_key("outlaw:%d" % int(o.id)).is_empty(), "marks: a hunted outlaw is on the maps")
	ok(not g.marks.by_key("event:%d" % int(e.id)).is_empty(), "marks: a joined event is on the maps")
	ok(g.outlaws.career_lines().size() >= 2 and g.gevents.career_lines().size() >= 2, "career: wanted list and events lines")
