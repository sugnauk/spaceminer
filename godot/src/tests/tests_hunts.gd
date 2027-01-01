extends RefCounted
## v0.80 named outlaws (outlaws.gd) and galaxy events (galaxy_events.gd).
## Run with the headless suite in tests.gd (dev: -- --smoke --hunts-only).

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_roster, test_roam, test_encounter_and_flee, test_wingman_and_hideout, test_capture, test_trail_and_tips, test_laurels,
		test_event_from_battle, test_event_fight, test_battle_lost, test_battle_pay, test_battle_safe_line, test_battle_pod, test_battle_pod_home, test_battle_call, test_battle_goals, test_capital_duel, test_battlefields, test_battle_moves, test_titans, test_trench_run, test_wreck_field, test_war_ranks, test_war_charge, test_ultimates, test_commander_lance, test_ult_chord, test_event_pace, test_board_entries]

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
	if inc.is_empty():
		return
	g.conflicts._track_fleets(false)
	ok(g.gevents.coming().any(func(x): return int(x.si) == int(inc.to)), "battle: an incursion comes with a battle call, home regions too")
	g.gsim.move_fleets(g.gevents.CALL_T + 1.0)
	g.conflicts._track_fleets(false)
	g.gevents.scan()
	ok(not g.gevents.event_at(g.gevents.battle_planet(int(inc.to))).is_empty(), "battle: and the fleet that lands is a battle you can join")

## Fly to the event's battle line and let the fleets form up.
## `siege`: a full siege with titans, or a border clash (galaxy/titans.gd);
## null leaves it to the system it is in.
func _at_line(siege = null) -> Dictionary:
	var e := _event()
	if e.is_empty():
		return e
	if siege != null:
		e.siege = siege
		e.giants = false         # titans only: motherships have tests_msiege.gd
	# sized like a real border fleet
	g.galaxy.state().contested[str(e.si)].s = 200.0
	g.galaxy.state().strength[str(e.si)] = 130.0
	g.gevents.join(int(e.id))
	g.S.worlds[int(e.wi)].stub = false
	g.S.worlds[int(e.wi)].warships = []
	g.S.current = int(e.wi)
	g.S.player = e.p
	g.gevents.step(0.05)
	return e

func test_event_fight():
	var e := _at_line()
	if e.is_empty():
		ok(false, "events: event for the fight test")
		return
	ok(e.joined and not g.gevents.join(int(e.id)), "events: join from the board, once")
	var wi := int(e.wi)
	var b = g.battle
	ok(b.live(e), "battle: the fleets form up when you reach the line")
	var foes: Array = b.ships(e, "vharr")
	var allies: Array = b.ships(e, "concord")
	ok(foes.size() >= 15 and allies.size() >= 15 and foes.size() + allies.size() <= b.cap(), "battle: two fleets within the cap (%d + %d of %d)" % [foes.size(), allies.size(), b.cap()])
	ok(foes.size() > allies.size(), "battle: the stronger side flies more ships")
	ok(foes.filter(func(s): return s.get("cmdr", false)).size() == 1, "battle: one flagship a side")
	ok(b.waves(e, "vharr") > 0, "battle: more waves to come")
	ok(g.combat._foes(foes[0], allies[0]), "events: the sides fight each other")
	ok(g.combat.foe_of_player(foes[0]) and not g.combat.foe_of_player(allies[0]), "battle: your side is not a target")
	var c: Dictionary = g.galaxy.state().contested[str(e.si)]
	ok(float(c.pace) == 0.0 and c.get("live", false), "battle: the sim leaves it to you while you are there")
	var s0 := float(c.s)
	var c0 := float(g.S.credits)
	var f: Dictionary = foes.filter(func(s): return str(s.cls) == "fighter")[0]
	f.by_player = true
	g.combat.destroy(wi, f)
	ok(int(e.kills) == 1, "events: your kill counts")
	ok(float(g.S.credits) - c0 >= float(g.merc.BOND.small) * g.pay.found_mult() * 1.7, "events: bonds pay more than a normal combat bond")
	ok(float(c.s) < s0, "events: your kill weakens their side of the sim battle")
	# anyone's kill moves the sim, but only yours pays
	var s1 := float(c.s)
	g.combat.destroy(wi, b.ships(e, "vharr")[3])
	ok(float(c.s) < s1 and int(e.kills) == 1, "battle: your side's kills count for the siege, not for you")
	# losses come back in waves
	var n0: int = b.ships(e, "vharr").size()
	e.bt.wave = 0.0
	g.gevents.step(0.05)
	ok(b.ships(e, "vharr").size() == n0 + 2, "battle: a wave replaces the losses")
	# a save in the middle carries on
	ok(not b.front().is_empty() and b.front().sides.size() == 2 and b.front().sides[0].name == "CONCORD", "battle: the front bar shows your side on the left")
	# leaving hands it back to the sim
	g.S.player = e.p + Vector2(9000, 0)
	g.gevents.step(0.05)
	ok(not b.live(e) and b.ships(e).is_empty() and not c.has("live") and float(c.pace) > 0.0, "battle: leave and the sim takes over")
	g.S.player = e.p
	g.gevents.step(0.05)
	ok(b.live(e) and b.frac(e, "vharr") < 1.0, "battle: come back to it where it stands")
	# the attackers break: your side held
	var c1 := float(g.S.credits)
	var st1: float = g.factions.standing("concord")
	c.s = float(e.bt.s0.vharr) * 0.2
	b.check(e)
	ok(str(e.bt.over) == "concord", "battle: a side at a quarter strength routs")
	for i in range(220):
		g.combat.step_world(wi, 0.05, false)
		g.gevents.step(0.05)
	ok(e.get("done", false) and e.get("won", false) and float(g.S.credits) > c1, "events: a won battle pays the victory bonus")
	ok(g.factions.standing("concord") > st1, "battle: standing with the side you fought for")
	ok(not g.galaxy.state().contested.has(str(e.si)) and str(g.galaxy.state().owner[str(e.si)]) == "concord", "battle: the siege is over and the system held")
	ok(g.S.worlds[wi].warships.filter(func(s): return int(s.get("ev", -1)) == int(e.id)).is_empty(), "events: the battle line clears")

func test_battle_lost():
	var e := _at_line()
	if e.is_empty():
		ok(false, "battle: event for the lost battle")
		return
	g.galaxy.state().strength[str(e.si)] = float(e.bt.s0.concord) * 0.1
	g.battle.check(e)
	ok(str(e.bt.over) == "vharr", "battle: the defenders break")
	e.bt.end = 0.0
	g.gevents.step(0.05)
	var safe: bool = g.galaxy.protected(int(e.si))
	ok(e.get("done", false) and not e.get("won", true), "battle: your side lost")
	ok(str(g.galaxy.state().owner[str(e.si)]) == ("concord" if safe else "vharr"), "battle: the system falls, unless it is a protected home (%s)" % safe)
	ok(not g.galaxy.state().contested.has(str(e.si)), "battle: the siege is settled")

## Stage 4: assists, and the victory bonus by how you got through it.
func test_battle_pay():
	var e := _at_line()
	if e.is_empty():
		ok(false, "battle: event for the pay test")
		return
	var b = g.battle
	var f: Dictionary = b.ships(e, "vharr").filter(func(s): return str(s.cls) == "fighter")[0]
	g.combat.player_damage(int(e.wi), f, g.combat.hp_cap(f) * 0.3 + float(f.sh))
	var c0 := float(g.S.credits)
	f.by_player = false
	g.combat.destroy(int(e.wi), f)
	var got := float(g.S.credits) - c0
	ok(int(e.get("assists", 0)) == 1 and int(e.kills) == 0 and got > 0.0 and got < g.gevents.bond("fighter"), "battle: an assist pays part of the bond, at once")
	ok(is_equal_approx(float(e.bonds), got) and int(b.front().assists) == 1, "battle: and joins the banked total")
	c0 = float(g.S.credits)
	g.combat.destroy(int(e.wi), b.ships(e, "vharr")[4])
	ok(is_equal_approx(float(g.S.credits), c0), "battle: a kill you had no part in pays nothing")
	ok(is_equal_approx(b.bonus_share(e), 1.0), "battle: the whole victory bonus with no ship lost")
	e.losses = 1
	ok(b.bonus_share(e) < 1.0 and b.bonus_share(e) > 0.5, "battle: a lost ship takes a slice off it")
	e.losses = 9
	ok(is_equal_approx(b.bonus_share(e), b.BONUS_MIN), "battle: never all of it")
	e.losses = 0
	b.pause(e)
	ok(is_equal_approx(b.bonus_share(e), 0.0), "battle: leave in the opening clash and there is no bonus")
	g.gevents.step(0.05)
	ok(b.live(e) and is_equal_approx(b.bonus_share(e), 1.0), "battle: come back and there is")
	e.bt.ph = 2
	b.pause(e)
	ok(is_equal_approx(b.bonus_share(e), 1.0), "battle: leave in the capital clash and you keep it")

func test_battle_safe_line():
	var e := _at_line()
	if e.is_empty():
		ok(false, "battle: event for the safe line test")
		return
	var b = g.battle
	b.duels(e)
	var hunters := func(): return b.ships(e, "vharr").filter(func(s): return s.has("duel")).size()
	g.S.player = (b.ships(e, "vharr").filter(func(s): return int(s.row) == 0)[0].p as Vector2)
	b.duels(e)
	ok(hunters.call() > 0 and hunters.call() <= 2, "battle: two at most come for you (%d)" % hunters.call())
	g.S.flag_hp = g.combat.flag_max() * 0.3
	g.dogfight.trigger_held = false
	b.duels(e)
	ok(hunters.call() == 0, "battle: hurt and running, they let you go")
	# one missile for you at a time out of the whole line
	g.S.flag_hp = g.combat.flag_max()
	b.msl_t = 0.0
	b.msl_id = -1
	ok(b.ships(e, "vharr").filter(func(s): return b.may_missile(s)).size() == 1, "battle: one of them works on a missile for you")
	ok(b.missile_away(3) == 2 and b.ships(e, "vharr").filter(func(s): return b.may_missile(s)).is_empty(), "battle: then the line holds off")
	# behind the line
	g.S.player = b.safe_pos(e)
	ok(b.in_safe(e), "battle: the safe line is behind your heavies")
	for s in b.ships(e, "concord"):
		if int(s.row) == 2:
			ok(b.OUT.dot(s.p - b.safe_pos(e)) * b.sgn(e, "concord") < 0.0, "battle: with the heavy ships in front of it")
			break
	g.S.flag_hp = g.combat.flag_max() * 0.4
	g.damage.st().scar = 0.6
	g.pilot.st().sh_f = 0.0
	g.pilot.st().calm = 5.0
	for i in range(300):
		b.safe_step(e, 0.1)
	ok(g.combat.flag_hp() > g.combat.flag_max() * 0.8 and g.pilot.shield("f") > g.pilot.shield_max() * 0.9, "battle: your side patches you up there")
	ok(g.damage.scar() > 0.1, "battle: a dock has the last of the damage to mend")
	g.damage.st().scar = 0.0

## Shot down with no capital here: out, with your pay.
func test_battle_pod():
	var e := _at_line()
	if e.is_empty():
		ok(false, "battle: event for the pod test")
		return
	var b = g.battle
	g.flagship.st().parked = {}
	e.kills = 3
	e.bonds = 900.0
	g.abilities.st().charge = 8.0
	g.pilot.die("vharr")
	ok(b.pod_on() and g.combat.flag_down() and int(e.losses) == 1, "battle: shot down, you eject")
	ok(is_equal_approx(float(g.abilities.st().charge), 6.0), "battle: a quarter of the war charge is lost")
	ok(not g.pilot.take_hit(1.0e6, g.S.player, "vharr"), "battle: nothing touches the pod")
	for i in range(int(b.POD_OUT / 0.1) + 3):
		g.combat.step_player(int(g.S.current), 0.1, false)
	ok(not b.pod_on() and e.get("out", false), "battle: without a capital that is the end of your battle")
	ok(is_equal_approx(float(e.bonds), 900.0) and is_equal_approx(b.bonus_share(e), 0.0), "battle: the pay stays banked, the victory bonus is gone")
	ok((g.S.player as Vector2).distance_to(Vector2(0, 60)) < 1.0, "battle: you wake in the med bay")
	g.S.relaunch = 0.0
	g.abilities.st().charge = 0.0

## With your capital here the pod flies home and you go again.
func test_battle_pod_home():
	var e := _at_line()
	if e.is_empty():
		ok(false, "battle: event for the pod home test")
		return
	var b = g.battle
	var fs = g.flagship
	var cap := -1
	var sp := -1
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == "bastion":
			cap = i
		elif str(g.db.hull(i).key) == "sparrow":
			sp = i
	for h in [cap, sp]:
		if not g.S.hull_owned.has(h):
			g.S.hull_owned.append(h)
	g.ownership.st().claims.clear()
	g.ownership.st().spares[str(sp)] = 1
	fs.st().stowed = {str(cap): [sp, sp]}
	fs.st().parked = {}
	fs.st().spawn = false
	g.S.hull_id = cap
	g.ship.compute()
	g.S.player = b.safe_pos(e)
	g.S.velocity = Vector2.ZERO
	ok(fs.launch(sp), "battle: launch from the capital behind the line")
	var at: Vector2 = fs.carrier().p
	g.S.player = e.p
	g.pilot.die("vharr")
	ok(b.pod_on() and b.pod.home and not e.get("out", false), "battle: the pod heads for your capital")
	for i in range(int(b.POD_HOME / 0.1) + 3):
		g.combat.step_player(int(g.S.current), 0.1, false)
	ok(int(g.S.hull_id) == cap and (g.S.player as Vector2).distance_to(at) < 1.0 and not g.combat.flag_down(), "battle: you are back aboard it")
	ok(b.bonus_share(e) > 0.0 and b.live(e), "battle: and still in the fight")
	ok(fs.stowed_count(sp) == 1 and fs.launch_lock(sp).begins_with("Being readied"), "battle: the next bay ship takes a moment (%s)" % fs.launch_lock(sp))
	b.prep = 0.0
	ok(fs.launch(sp), "battle: then you launch again")
	# the capital in trouble
	b.cap_warned = false
	fs.carrier().hp = g.combat.hp_cap(fs.carrier()) * 0.2
	b.cap_watch()
	ok(b.cap_warned, "battle: a warning when the capital is down to a quarter")
	fs.recall_wing()
	g.S.worlds[int(e.wi)].warships.erase(fs.carrier())
	fs.st().parked = {}
	fs.st().stowed = {}
	g.ownership.st().claims.clear()
	g.aboard.force_exit()

func _goal_ships(e: Dictionary, k: String) -> Array:
	return g.bgoals.all(e).filter(func(s): return str(s.get("goal", "")) == k)

## Stage 6: torpedo bombers and the repair frigate.
func test_battle_goals():
	var e := _at_line()
	if e.is_empty():
		ok(false, "goals: event for the objectives test")
		return
	var q = g.bgoals
	var b = g.battle
	var wi := int(e.wi)
	g.S.player = b.safe_pos(e)
	q.step(e, 30.0)
	ok(not e.bt.has("goals") and b.front().goal.is_empty(), "goals: none in the screen clash")
	e.bt.ph = 1
	q.step(e, 0.1)
	q.step(e, q.FIRST + 1.0)
	var bs := _goal_ships(e, "bomb")
	ok(bs.size() == q.BOMBERS and str(b.front().goal.text).contains("BOMBERS"), "goals: torpedo bombers come once the line moves")
	ok(bs.all(func(s): return not b.may_missile(s) and str(s.ev_side) == str(e.foe)), "goals: they are after the flagship, not you")
	var d0: float = (bs[0].p as Vector2).distance_to(q.flagship_of(e, str(e.ally)).p)
	for i in range(20):
		q.ai(e, bs[0], 0.1)
	ok((bs[0].p as Vector2).distance_to(q.flagship_of(e, str(e.ally)).p) < d0 - 50.0, "goals: they close on it")
	var c0 := float(g.S.credits)
	g.abilities.st().charge = 0.0
	for s in bs:
		s.by_player = s == bs[0]
		g.combat.destroy(wi, s)
	var bonds: float = g.gevents.bond(q.BOMB_CLS)
	q.step(e, 0.1)
	ok(int(e.bt.goals.won) == 1 and (e.bt.goals.cur as Dictionary).is_empty(), "goals: all down, the objective is done")
	ok(float(e.bonds) > bonds * 1.3 and float(g.S.credits) - c0 >= float(e.bonds) - 1.0, "goals: it pays on top of the bond, into the banked total (%d, bond %d, credits %d)" % [int(e.bonds), int(bonds), int(float(g.S.credits) - c0)])
	ok(g.ults.charge() >= q.CHARGE.bombers, "goals: and fills the war charge")
	# the next one: the repair frigate
	e.bt.goals.t = 0.0
	q.step(e, 0.1)
	var t: Array = _goal_ships(e, "tender")
	ok(t.size() == 1, "goals: then a repair frigate")
	var hurt: Dictionary = b.ships(e, str(e.foe)).filter(func(s): return not s.has("goal"))[0]
	hurt.p = t[0].p + Vector2(50, 0)
	hurt.hp = g.combat.hp_cap(hurt) * 0.3
	q.step(e, 1.0)
	ok(float(hurt.hp) > g.combat.hp_cap(hurt) * 0.3, "goals: it patches up their line")
	b.set_strength(e, str(e.foe), float(e.bt.s0[str(e.foe)]) * 0.6)
	var s0: float = b.strength(e, str(e.foe))
	c0 = float(g.S.credits)
	e.bt.goals.cur.t = 0.05
	q.step(e, 0.1)
	ok(int(e.bt.goals.lost) == 1 and b.strength(e, str(e.foe)) > s0 and is_equal_approx(float(g.S.credits), c0), "goals: left alone, their side gets strength back and you get nothing")
	# bombers nobody stops
	e.bt.goals.t = 0.0
	q.step(e, 0.1)
	var mine: Dictionary = q.flagship_of(e, str(e.ally))
	var h0 := float(mine.hp) + float(mine.sh)
	for s in _goal_ships(e, "bomb"):
		s.p = (mine.p as Vector2) + Vector2(-100, 0)
	q.step(e, 0.1)
	ok(int(e.bt.goals.lost) == 2 and q.torps.size() == q.BOMBERS, "goals: bombers in range launch")
	q.step(e, q.TORP_T + 0.1)
	ok(float(mine.hp) + float(mine.sh) < h0 * 0.92 and float(mine.hp) > 0.0, "goals: their torpedoes hurt your flagship")
	# somebody else's work pays you nothing
	e.bt.goals.last = "tender"
	e.bt.goals.t = 0.0
	q.step(e, 0.1)
	c0 = float(g.S.credits)
	for s in _goal_ships(e, "bomb"):
		g.combat.destroy(wi, s)
	q.step(e, 0.1)
	ok(int(e.bt.goals.won) == 2 and is_equal_approx(float(g.S.credits), c0), "goals: stopped without you, no pay")
	# leave in the middle of one
	e.bt.goals.t = 0.0
	q.step(e, 0.1)
	b.pause(e)
	ok((e.bt.goals.cur as Dictionary).is_empty() and q.all(e).is_empty(), "goals: leave and it is dropped")
	g.abilities.st().charge = 0.0

## Stage 6: the flagships come forward behind their pylons.
func _wreck_part(e: Dictionary, side: String, goal: String):
	for p in g.titans.parts(e, side):
		if str(p.goal) == goal:
			p.by_player = true
			g.combat.destroy(int(e.wi), p)
			return

func test_titans():
	var e := _at_line(true)
	if e.is_empty():
		ok(false, "titans: event for the siege test")
		return
	var q = g.titans
	var b = g.battle
	var foe := str(e.foe)
	b.step(e, 0.05)
	ok(q.has(e) and q.alive(e, foe) and q.alive(e, str(e.ally)), "titans: one giant a side in a siege")
	ok(q.parts(e, foe).size() == 6 and q.parts(e, str(e.ally)).size() == 6, "titans: four batteries and two hangars each")
	ok(b.ships(e).all(func(s): return not str(s.get("goal", "")) in q.PARTS), "titans: parts are not ships of the line")
	ok(q.pos(e, foe).distance_to(q.pos(e, str(e.ally))) > 1500.0, "titans: they stand well apart")
	ok(str(b.front().goal.text).contains("TITAN"), "titans: the front bar says what to do")
	var p: Dictionary = q.parts(e, foe)[0]
	var at: Vector2 = q.on(e, foe, q.spot(foe, str(p.goal), int(p.slot)))
	ok((p.p as Vector2).distance_to(at) < 1.0, "titans: a part sits where the hull has its place")
	var s0: float = b.strength(e, foe)
	var c0 := float(e.bonds)
	var k0 := int(e.kills)
	_wreck_part(e, foe, "tgun")
	ok(q.left(e, foe, "g") == 3 and b.strength(e, foe) < s0, "titans: losing a battery weakens that side")
	ok(float(e.bonds) > c0 and int(e.kills) == k0, "titans: it pays, and is no ship kill")
	ok(is_equal_approx(q.air_k(e, foe), 1.0), "titans: all hangars up, all fighters up")
	_wreck_part(e, foe, "tbay")
	ok(q.air_k(e, foe) < 1.0, "titans: fewer fighters without a hangar")
	b.step(e, 0.05)
	ok(q.parts(e, foe).size() == 4, "titans: what is gone stays gone")
	# leave and come back: the flags are saved, the ships are put out again
	for s in q.parts(e, foe):
		g.S.worlds[int(e.wi)].warships.erase(s)
	b.step(e, 0.05)
	ok(q.parts(e, foe).size() == 4 and q.parts(e, foe).all(func(s): return int(q.st(e, foe)["g" if str(s.goal) == "tgun" else "b"][int(s.slot)]) == 1), "titans: the same parts are there when you come back")
	# a heavy round hurts where it lands, and only there
	g.S.flag_hp = g.combat.flag_max()
	var h0: float = g.combat.flag_hp() + float(g.S.get("flag_sh", 0.0))
	q.shots = [{"a": p.p, "b": g.S.player + Vector2(300, 0), "t": 0.0, "dur": 0.01, "side": foe, "at_you": true}]
	q._step_shots(e, 0.05)
	ok(q.shots.is_empty() and int(q.stats.hits) == 0, "titans: a round you flew out of misses")
	q.shots = [{"a": p.p, "b": g.S.player, "t": 0.0, "dur": 0.01, "side": foe, "at_you": true}]
	q._step_shots(e, 0.05)
	ok(int(q.stats.hits) == 1 and g.combat.flag_hp() + float(g.S.get("flag_sh", 0.0)) <= h0, "titans: one that lands hits you")
	q.stats.hits = 0

func test_trench_run():
	var e := _at_line(true)
	if e.is_empty():
		ok(false, "trench: event for the trench run test")
		return
	var q = g.titans
	var b = g.battle
	var foe := str(e.foe)
	b.step(e, 0.05)
	g.S.player = q.mouth(e, foe)
	q._step_run(e)
	ok(q.run.is_empty(), "trench: closed while a gun or hangar is up")
	for i in range(4):
		_wreck_part(e, foe, "tgun")
	for i in range(2):
		_wreck_part(e, foe, "tbay")
	ok(q.bare(e, foe) and str(e.bt.over) == "", "trench: the reactor is bare with all six gone")
	g.progress.banner = {}
	ok(str(b.front().goal.text).contains("REACTOR"), "trench: the front bar says so")
	var full: float = b.strength(e, foe)
	b.set_strength(e, foe, float(e.bt.s0[foe]) * 0.1)
	b.check(e)
	ok(str(e.bt.over) == "", "trench: a beaten fleet stands by its open titan for a while")
	b.set_strength(e, foe, full)
	var m: Dictionary = q.layout(foe)
	q._step_run(e)
	ok(not q.run.is_empty(), "trench: a run starts at the mouth")
	g.S.player = q.on(e, foe, Vector2(float(m.trench[0]) - 200.0, 200.0))
	q._step_run(e)
	ok(q.run.is_empty(), "trench: out of it over the edge")
	g.S.player = q.mouth(e, foe)
	q._step_run(e)
	var x := float(m.trench[0])
	while x > float(m.core[0]) + 100.0 and q.bomb.is_empty():
		x -= 12.0
		# past each gate in its dark half
		if int(q.run.gate) < m.arches.size():
			while q.gate_on(int(q.run.gate)):
				g.time += 0.1
		g.S.player = q.on(e, foe, Vector2(x, 0.0))
		q._step_run(e)
	ok(not q.bomb.is_empty() and int(q.stats.gates) == 0, "trench: the bomb goes at the end, no gate hit")
	var s0: float = b.strength(e, foe)
	var c0 := float(e.bonds)
	q._step_bomb(e, q.BOMB_T + 0.1)
	ok(not q.alive(e, foe) and str(e.get("flag", "")) == "titan", "trench: the titan is destroyed, and it was you")
	ok(b.strength(e, foe) < s0 and float(e.bonds) > c0, "trench: it guts their side, and pays")
	b.step(e, 0.05)
	ok(q.parts(e, foe).is_empty(), "trench: nothing comes back on a dead titan")

func test_wreck_field():
	var e := _at_line(false)
	if e.is_empty():
		ok(false, "wrecks: event for the wreck field test")
		return
	var q = g.titans
	g.battle.step(e, 0.05)
	ok(not q.has(e) and g.titans.hud(e).is_empty(), "wrecks: no titans in a border clash")
	e.land = ["storm"]
	ok(q.hulks(e).is_empty(), "wrecks: none in a plain storm")
	e.land = ["graves"]
	var hs: Array = q.hulks(e)
	ok(hs.size() == 4 and str(hs) == str(q.hulks(e)), "wrecks: a graveyard's dead hulls, always the same")
	g.S.player = hs[0].p
	ok(q.cover() and g.battle.hit_k() < g.battle.HIT_K[clampi(g.pay.flying_rank(), 0, g.battle.HIT_K.size() - 1)], "wrecks: cover over a hull halves hits")
	g.S.player = e.p + Vector2(1900, 0)
	ok(not q.cover(), "wrecks: none in the open")

func test_battlefields():
	t.fresh()
	var f = g.bfields
	# a place for every system's battles, clear of what is there
	var near := INF
	var tight: Array = []
	var few: Array = []
	for si in range(g.db.systems.size()):
		var wi: int = g.gevents.battle_planet(si)
		if wi < 0:
			continue
		var all: Array = []
		for n in range(8):
			if not f.spot(wi, n) in all:
				all.append(f.spot(wi, n))
		if all.size() < 3:
			few.append(str(g.db.systems[si].name))
		var rg: Dictionary = g.rocks.ring(wi)
		for p in all:
			near = minf(near, (p as Vector2).length())
			var d: float = p.distance_to(rg.c)
			if d > float(rg["in"]) - 1500.0 and d < float(rg.out) + 1500.0 or g.universe.sites(wi).any(func(x): return (x.p as Vector2).distance_to(p) < 2900.0):
				tight.append([str(g.db.systems[si].name), p])
	ok(near > 5400.0, "battlefields: far from the station (nearest %d)" % int(near))
	ok(tight.is_empty(), "battlefields: clear of belts and sites %s" % str(tight.slice(0, 3)))
	ok(few.is_empty(), "battlefields: a few in every system %s" % str(few))
	ok(f.land(0, 0) != f.land(0, 1) and f.spot(0, 0) != f.spot(0, 1), "battlefields: the next battle is somewhere else")
	# among asteroids
	var e := _at_line(false)
	var w: Dictionary = g.S.worlds[int(e.wi)]
	f.clear()
	e.land = ["rocks"]
	g.gevents.step(0.05)
	g.gevents.step(0.05)
	var rocks: Array = w.rocks.filter(func(r): return r.has("bf"))
	ok(rocks.size() > 15, "battlefields: rocks (%d)" % rocks.size())
	var r: Dictionary = rocks[0]
	var side := Vector2(float(r.size) + 60.0, 0.0)
	ok(f.stop(r.p - side, r.p + side) != Vector2.INF and f.stop(r.p + side, r.p + side * 1.05) == Vector2.INF, "battlefields: a rock stops shots")
	ok(f.round_rocks(r.p - side * 1.5, r.p + side * 2.0, 20.0) != r.p + side * 2.0, "battlefields: ships steer round")
	var was: Vector2 = r.p
	var inside := 0
	for i in range(300):
		g.sim_step(0.05, false)
		g.S.flag_hp = g.combat.flag_max()
		for s in g.battle.ships(e):
			if not s.has("goal") and not s.has("inb") and not s.has("duel"):
				for k in rocks:
					if (k.p as Vector2).distance_to(s.p) < float(k.size) * 0.7:
						inside += 1
	ok((r.p as Vector2).distance_to(was) < 1.0, "battlefields: the rocks stay put")
	ok(inside < 20, "battlefields: nobody flies through them (%d)" % inside)
	# the storm
	f.clear()
	ok(not w.rocks.any(func(x): return x.has("bf")), "battlefields: gone with the battle")
	e.land = ["storm"]
	g.S.player = e.p
	for i in range(1200):
		f.step(e, 0.05)
	ok(f.hits > 0, "battlefields: lightning strikes ships (%d in a minute)" % f.hits)
	ok(f.sight() < 1.0, "battlefields: locks are short in a storm")
	g.S.player = e.p + Vector2(9000, 0)
	f.step(e, 0.05)
	ok(f.cur.is_empty(), "battlefields: left behind when you fly off")

func test_battle_moves():
	var e := _at_line()
	if e.is_empty():
		ok(false, "moves: event for the ship movement test")
		return
	var b = g.battle
	var q = g.bmoves
	var w: Dictionary = g.S.worlds[int(e.wi)]
	w.wrecks = []
	g.cover.clear()
	b.step(e, 0.05)
	var us: Dictionary = b.ships(e, "concord").filter(func(s): return int(s.row) == 0)[0]
	var them: Dictionary = b.ships(e, "vharr").filter(func(s): return int(s.row) == 0)[0]
	us.p = e.p
	them.p = e.p + Vector2(200, 0)
	us.a = 0.0
	them.a = 0.0
	q.state(us).wing = false
	q.state(us).saw = -9.0
	g.gheat.clear()
	q.state(them).dodge = 0.0
	q._chase(us, q.state(us), them)
	q._fighter(w, us, q.state(us), us.p, 0.05)
	ok(int(q.state(them).by) == int(us.id), "moves: a fighter knows who is on its tail")
	q._fighter(w, them, q.state(them), them.p, 0.05)
	ok(str(q.state(them).m) == "break" and q.beam_k(them, us) == 0.0, "and shakes it off instead of shooting")
	var was: float = g.time
	var beat: float = q.BURST.x + q.BURST.y
	g.time = ceilf(was / beat + 1.0) * beat - fposmod(int(us.id) * 0.37, beat) + 0.1
	ok(q.beam_k(us, them) > 1.0, "a fighter's guns bear on what is ahead")
	g.time += q.BURST.x
	ok(q.beam_k(us, them) == 0.0, "in bursts")
	g.time -= q.BURST.x
	var h = g.gheat
	for i in range(70):
		q.fired(us, 0.05)
	ok(h.venting(us) and q.beam_k(us, them) == 0.0, "and overheat")
	q.state(them).by = int(us.id)
	q.state(them).by_t = g.time
	q._fighter(w, them, q.state(them), them.p, 0.05)
	ok(int(them.tid) == int(us.id), "the one it was after turns on it")
	q._fighter(w, us, q.state(us), us.p, 0.05)
	ok(str(q.state(us).m) == "break", "and it breaks off")
	h.clear()
	g.time = was
	us.a = PI
	ok(q.beam_k(us, them) == 0.0, "and not on what is behind")
	var gun: Dictionary = b.ships(e, "concord").filter(func(s): return int(s.row) == 1)[0]
	var far: Dictionary = b.ships(e, "vharr").filter(func(s): return int(s.row) == 1)[0]
	gun.p = e.p
	gun.a = 0.0
	far.p = e.p + Vector2(180, 0)
	gun.tid = int(far.id)
	q.state(gun).cd = 0.0
	q.shells.clear()
	q.volley(w, gun, 0.05)
	ok(q.shells.size() == 1 and q.beam_k(gun, far) == 0.0, "a big ship fires shells at another")
	if q.shells.is_empty():
		return
	var x: Dictionary = q.shells[0]
	var hp := float(far.hp) + float(far.sh)
	far.p = (x.b as Vector2) + Vector2(0, 400)
	q._shells(e, 5.0)
	ok(is_equal_approx(float(far.hp) + float(far.sh), hp) and q.shells.is_empty(), "which miss a ship that got away")
	q.state(gun).cd = 0.0
	far.p = e.p + Vector2(180, 0)
	q.volley(w, gun, 0.05)
	far.p = q.shells[0].b
	q._shells(e, 5.0)
	ok(float(far.hp) + float(far.sh) < hp, "and hurt one that didn't")
	for i in range(4):
		q.state(gun).cd = 0.0
		q.volley(w, gun, 0.05)
	ok(h.venting(gun), "its heavy guns overheat after a few salvos")
	q.shells.clear()
	q.state(gun).cd = 0.0
	q.volley(w, gun, 0.05)
	ok(q.shells.is_empty(), "and are silent until they have vented")
	# wrecks are cover
	w.wrecks = [{"p": e.p + Vector2(90, 60), "fac": "vharr", "cls": "battleship", "t": 0.0}]
	g.cover.clear()
	g.cover.step(1.0)
	ok(g.cover.some() and g.cover.stop(e.p + Vector2(0, 60), e.p + Vector2(300, 60)) != Vector2.INF, "a wreck in the line stops shots")
	g.time += 100.0
	ok(q._hide(gun, q.state(gun), far, gun.p, 0.05) and g.cover.behind(q.state(gun).rock, far.p, 10.0).x < e.p.x + 90.0, "hot guns: a frigate puts the wreck between")
	g.time = was
	w.wrecks = []
	g.cover.clear()
	h.clear()

func test_capital_duel():
	var e := _at_line()
	if e.is_empty():
		ok(false, "duel: event for the capital duel test")
		return
	var q = g.bgoals
	var b = g.battle
	var wi := int(e.wi)
	var foe := str(e.foe)
	var f: Dictionary = q.flagship_of(e, foe)
	var n0: int = b.ships(e).size()
	var r0: float = b.reserve(e, foe)
	ok(is_equal_approx(q.guard(f, true), 1.0), "duel: no pylons before the capital clash")
	e.bt.ph = 2
	q.step(e, 0.1)
	ok(q.pylons(e, foe).size() == 3 and q.pylons(e, str(e.ally)).size() == 3, "duel: three pylons round each flagship")
	ok(b.ships(e).size() == n0 and is_equal_approx(b.reserve(e, foe), r0), "duel: they are not ships of the line")
	ok(b.post(e, f).distance_to(e.p) < 400.0, "duel: the flagships come forward")
	ok(str(b.front().goal.text).contains("PYLONS"), "duel: the front bar says what to do")
	var hp := float(f.hp) + float(f.sh)
	g.combat.player_damage(wi, f, 1000.0)
	ok(hp - float(f.hp) - float(f.sh) < 100.0, "duel: hardly anything gets through the shield")
	var c0 := float(g.S.credits)
	var k0 := int(e.kills)
	var s0: float = b.strength(e, foe)
	for i in range(3):
		var p: Dictionary = q.pylons(e, foe)[0]
		p.by_player = i == 0
		g.combat.destroy(wi, p)
		q.step(e, 0.1)
	ok(q.open(e, foe) and q.pylons(e, foe).is_empty() and q.guard(f, true) > 1.0, "duel: all three down, it is open")
	ok(float(g.S.credits) > c0 and int(e.kills) == k0 and is_equal_approx(b.strength(e, foe), s0), "duel: a pylon pays, but is no kill and costs them no strength")
	# away and back: what is broken stays broken
	b.pause(e)
	g.gevents.step(0.05)
	g.gevents.step(0.05)
	ok(b.live(e) and q.pylons(e, foe).is_empty() and q.pylons(e, str(e.ally)).size() == 3, "duel: come back and it is as you left it")
	f = q.flagship_of(e, foe)
	# with them down it is a boss fight, from the guns on (space_boss.gd)
	var had: Vector2 = g.S.player
	g.S.player = f.p + Vector2(260, 0)
	g.sboss.step(wi, 0.05)
	ok(g.sboss.on(f) and g.sboss.phase(f) == g.sboss.GUNS and g.sboss.name_of(f) == b.commander(foe), "duel: its commander fights you in phases")
	g.foeab.cds[int(f.id)] = {"lance": 0.0}
	g.foeab.step(wi, 0.05)
	ok(g.sboss.busy(f) and str(g.foeab.winding[int(f.id)].k) == "lance", "duel: and aims its long gun at you from the line")
	g.foeab.winding.erase(int(f.id))
	g.S.player = had
	c0 = float(g.S.credits)
	f.by_player = true
	g.combat.destroy(wi, f)
	ok(float(g.S.credits) - c0 > g.gevents.bond(str(f.cls)) * 1.2 and str(e.get("flag", "")) == "blow", "duel: the last shot on the flagship is the big pay")
	ok(b.strength(e, foe) < s0 and b.front().goal.is_empty(), "duel: and a blow to their side")
	q.step(e, 0.1)
	b.rout(e, foe)
	ok(q.pylons(e, str(e.ally)).is_empty(), "duel: the pylons go when it is decided")

## Stage 6: rank in each war fleet and what it brings.
func test_war_ranks():
	var wr = g.wranks
	var rf = g.purchases.refit
	ok(wr.rank("concord") == 0 and is_equal_approx(wr.pay_mult("concord"), 1.0), "ranks: you start as a volunteer")
	var e := _at_line()
	if e.is_empty():
		ok(false, "ranks: event for the war rank test")
		return
	var f: Dictionary = g.battle.ships(e, "vharr").filter(func(s): return str(s.cls) == "fighter")[0]
	f.by_player = true
	g.combat.destroy(int(e.wi), f)
	ok(wr.merit("concord") > 0.0 and wr.merit("vharr") == 0.0, "ranks: a kill earns merit with your side")
	var m0: float = wr.merit("concord")
	g.gevents.close(e, "concord")
	ok(wr.merit("concord") >= m0 + wr.WON and int(wr.st().battles.concord) == 1, "ranks: a won battle more")
	var wi: int = g.universe.station_planet(0)
	g.S.current = wi
	var fac: String = wr.fleet_at(0)
	var items = load("res://src/stations/shop_items.gd").new(g)
	ok(fac != "" and wr.hulls(wi).is_empty(), "ranks: no warships for a stranger")
	wr.st().merit[fac] = float(wr.STEPS[3])
	ok(wr.rank(fac) == 4 and wr.name_of(fac) == str(wr.NAMES[fac][4]) and wr.pay_mult(fac) > 1.15 and wr.bonus_mult(fac) > 1.0, "ranks: more battle pay by rank")
	var hs: Array = wr.hulls(wi)
	ok(hs.size() == 3 and str(g.db.hull(int(hs[0])).cls) == "L", "ranks: its yards sell you its warships, up to a large one")
	var st: Array = items.stock("yard")
	ok(st.size() <= 6 and int(st[0].key) == int(hs[0]) and st.any(func(it): return str(it.kind) == "shipdir"), "ranks: they stand first in the yard")
	g.S.hull_owned.append(21)
	g.ownership.file(21)
	ok(items.stock("yard").any(func(it): return str(it.kind) == "insure"), "ranks: an open claim keeps its place there")
	g.ownership.st().claims.clear()
	var war2 := "war_" + fac
	ok(rf.paint_lock(0, war2) in ["", "Sold at %s stations" % g.reputation.name_of(fac)] and rf.paint_lock(0, war2 + "2").begins_with("Needs " + str(wr.NAMES[fac][5])), "ranks: war colours by rank")
	ok(items.stock("armour").has({"kind": "suitset", "key": str(wr.ARMOUR[fac])}), "ranks: its armour is in stock")
	for d in g.factions.DEFS:
		for r in range(1, wr.TOP + 1):
			ok(wr.unlocks(str(d.key), r).size() >= 2, "ranks: %s has something new at rank %d" % [d.short, r])
	wr.st().merit[fac] = 0.0

func _fly(key: String):
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == key:
			g.S.hull_id = i
	g.ship.compute()
	g.S.flag_hp = g.combat.flag_max()

## War charge (ultimates.gd): any kill of yours fills it by the size of the ship.
func test_war_charge():
	_space()
	var u = g.ults
	g.battle.cur = {}
	g.abilities.st().charge = 0.0
	var f: Dictionary = g.combat.spawn(0, "vharr", "fighter", g.S.player + Vector2(100, 0))
	g.combat.player_damage(0, f, 1.0e6)
	ok(is_equal_approx(u.charge(), u.GAIN.small), "ults: a fighter you kill fills the war charge, no battle needed")
	var c: Dictionary = g.combat.spawn(0, "vharr", "cruiser", g.S.player + Vector2(100, 0))
	g.combat.player_damage(0, c, 1.0e6)
	ok(u.charge() > u.GAIN.small * 2.5, "ults: a cruiser fills more")
	var o: Dictionary = g.combat.spawn(0, "vharr", "fighter", g.S.player + Vector2(100, 0))
	var c0: float = u.charge()
	g.combat.destroy(0, o)
	ok(is_equal_approx(u.charge(), c0), "ults: somebody else's kill does not")
	u._on_destroyed({"who": "vharr", "cls": "fighter", "by": "", "assist": true})
	ok(u.charge() > c0 and u.charge() < c0 + u.GAIN.small, "ults: an assist fills a little")
	c0 = u.charge()
	u._on_destroyed({"who": "vharr", "cls": "fighter", "by": "", "assist": true, "ulted": true})
	ok(is_equal_approx(u.charge(), c0), "ults: but not one the ultimate set up")
	var n := ceili(u.FULL / u.GAIN.small)
	ok(n >= 8 and n <= 12, "ults: 8 to 12 fighters fill it (%d)" % n)
	ok(not u.use() and u.blocked().begins_with("War charge"), "ults: nothing happens until it is full")
	u.add(500.0)
	ok(is_equal_approx(u.charge(), u.FULL) and u.ready() and u.hud().full, "ults: it tops out at full")
	ok(u.blocked() == "Nobody in reach" and not u.use() and u.ready(), "ults: a full bar is not wasted on empty space")
	g.abilities.st().charge = 0.0

## The four ultimates: who has which, what they do, and that they don't refill.
func test_ultimates():
	_space()
	var u = g.ults
	var ab = g.abilities
	var cb = g.combat
	g.battle.cur = {}
	var kinds := {}
	for i in range(g.db.data.HULLS.size()):
		kinds[str(g.db.hull(i).key)] = u.kind(i)
	ok(kinds.bastion == "lance" and kinds.worldbreaker == "lance" and kinds.monarch == "swarm" and kinds.dreadminer == "swarm" and kinds.leviathan == "broadside" \
		and kinds.paragon == "broadside" and kinds.kestrel == "surge" and kinds.skiff == "surge" and kinds.halberd == "surge", "ults: each hull class has its own")
	var w: Dictionary = g.S.worlds[0]
	# the Spinal Lance: everything in the line, nothing beside it
	_fly("bastion")
	g.S.facing = 0.0
	ab.st().charge = 100.0
	var me: Vector2 = g.S.player
	var inl: Array = []
	for k in [["fighter", 400.0], ["gunship", 900.0], ["frigate", 1500.0], ["fighter", 2400.0]]:
		inl.append(cb.spawn(0, "vharr", k[0], me + Vector2(float(k[1]), 10.0)))
	var big: Dictionary = cb.spawn(0, "vharr", "dreadnought", me + Vector2(1200, 0))
	var off: Dictionary = cb.spawn(0, "vharr", "fighter", me + Vector2(900, 260))
	var full: float = float(big.hp) + float(big.sh)
	var off0: float = float(off.hp) + float(off.sh)
	ok(u.use() and not u.wind.is_empty() and u.ready(), "ults: the lance winds up first, the charge goes when it fires")
	ok(ab.blocked(ab.slots()[0]) == "Ultimate charging", "ults: no other ability while it does")
	for i in range(80):
		g.S.player = me
		g.S.velocity = Vector2.ZERO
		ab.step(0, 0.05)
		u.step(0, 0.05)
	ok(inl.all(func(s): return cb.find(w, int(s.id)).is_empty()), "ults: the Spinal Lance breaks everything in its line")
	ok(float(big.hp) + float(big.sh) < full * 0.75 and float(big.hp) > 0.0, "ults: a dreadnought survives one, badly hurt")
	ok(is_equal_approx(float(off.hp) + float(off.sh), off0), "ults: a ship beside the line is untouched")
	ok(is_equal_approx(u.charge(), 0.0) and int(u.run.kills) == 4, "ults: its kills don't refill the charge")
	# the Full Broadside: three volleys to the busy side
	w.warships = []
	_fly("paragon")
	ab.clear()
	ab.st().charge = 100.0
	for i in range(5):
		cb.spawn(0, "vharr", "fighter", me + Vector2(-160.0 + 80.0 * i, 420.0))
	var port: Dictionary = cb.spawn(0, "vharr", "fighter", me + Vector2(0, -420))
	ok(u.use(), "ults: the Full Broadside")
	for i in range(100):
		g.S.player = me
		g.S.velocity = Vector2.ZERO
		ab.step(0, 0.05)
		u.step(0, 0.05)
	ok(w.warships.size() <= 3 and w.warships.has(port) and u.volley.is_empty(), "ults: it clears the side with the most hostiles (%d of 6 left)" % w.warships.size())
	ok(is_equal_approx(u.charge(), 0.0), "ults: no refill from a broadside")
	# the Swarm Launch: twelve drones, 20 s, spread over the targets
	w.warships = []
	_fly("monarch")
	ab.clear()
	ab.st().charge = 100.0
	for i in range(6):
		cb.spawn(0, "vharr", "fighter", me + Vector2.from_angle(i) * 600.0)
	ok(u.use(), "ults: the Swarm Launch")
	var most := 0
	for i in range(500):
		g.S.player = me
		g.S.velocity = Vector2.ZERO
		ab.step(0, 0.05)
		u.step(0, 0.05)
		most = maxi(most, ab.shots.filter(func(e): return e.has("ult")).size())
	ok(most == u.DRONES and ab.shots.is_empty(), "ults: twelve drones launch and are spent after 20 s")
	ok(w.warships.size() <= 1 and is_equal_approx(u.charge(), 0.0), "ults: they hunt down what is near (%d of 6 left)" % w.warships.size())
	# the Ace Surge
	w.warships = []
	_fly("kestrel")
	ab.clear()
	ab.st().charge = 100.0
	var t: Dictionary = cb.spawn(0, "vharr", "fighter", me + Vector2(500, 0))
	ok(u.use(), "ults: the Ace Surge")
	u.step(0, 0.5)
	ok(u.surging() and is_equal_approx(ab.fire_rate(), 2.0) and is_equal_approx(ab.heat_mult(), 0.0) and u.top_mult() > 1.0, "ults: double fire rate, no heat, more speed")
	cb.player_damage(0, t, 1.0e6)
	ok(is_equal_approx(u.charge(), 0.0), "ults: kills in the surge don't refill it")
	for i in range(18):
		u.step(0, 0.5)
	ok(not u.surging() and is_equal_approx(ab.fire_rate(), 1.0), "ults: it wears off after 8 s")
	# shot down while it winds up: the charge is kept
	ab.st().charge = 100.0
	cb.spawn(0, "vharr", "fighter", me + Vector2(500, 0))
	u.use()
	u._on_destroyed({"who": "player"})
	ok(u.wind.is_empty() and u.ready(), "ults: lose the ship mid wind-up and it does not fire")
	ab.st().charge = 0.0
	w.warships = []

## The enemy flagship's own Spinal Lance: a lane you can leave.
func test_commander_lance():
	var e := _at_line()
	if e.is_empty():
		ok(false, "ults: event for the commander test")
		return
	var u = g.ults
	var b = g.battle
	u.clear()
	var c: Dictionary = b.ships(e, str(e.foe)).filter(func(s): return s.get("cmdr", false))[0]
	u.step_cmd(e, 0.1)
	ok(u.cmd.is_empty(), "ults: flagships hold their lances through the screen clash")
	e.bt.ph = 1
	u.step_cmd(e, 0.1)
	ok(u.cmd.has(int(c.id)), "ults: and charge them once the line moves")
	var m: Dictionary = u.cmd[int(c.id)]
	var at_me := func():
		g.S.player = c.p + Vector2(500, 0)
		g.S.flag_hp = g.combat.flag_max()
		g.pilot.st().sh_f = g.pilot.shield_max()
		g.pilot.st().sh_r = g.pilot.shield_max()
		m.at = u.AT_YOU
		m.t = u.CMD_WIND
		m.aim = 0.0
	at_me.call()
	ok(u.cmd_winding(c) and u.dodge(g.S.player) != Vector2.ZERO, "ults: you are in its lane")
	while float(m.t) > u.CMD_LOCK:
		u.step_cmd(e, 0.1)
	var aim: float = m.aim
	g.S.player = c.p + Vector2(500, 200)
	u.step_cmd(e, 0.1)
	ok(is_equal_approx(float(m.aim), aim), "ults: it stops tracking before it fires")
	ok(u.dodge(g.S.player) == Vector2.ZERO, "ults: time enough to leave the lane")
	var h0: int = u.stats.cmd_hit
	while float(m.t) > 0.0:
		u.step_cmd(e, 0.1)
	ok(int(u.stats.cmd_hit) == h0 and is_equal_approx(g.combat.flag_hp(), g.combat.flag_max()), "ults: out of the lane it misses you")
	at_me.call()
	while float(m.t) > 0.0:
		u.step_cmd(e, 0.1)
	ok(int(u.stats.cmd_hit) == h0 + 1 and g.combat.flag_hp() < g.combat.flag_max() * 0.95 and not g.combat.flag_down(), "ults: stay in it and it hurts, but a sound ship lives (%.2f)" % (g.combat.flag_hp() / g.combat.flag_max()))
	at_me.call()
	g.foeab.emp_hit(c.p, 200.0)
	ok(not u.cmd_winding(c) and int(u.stats.broken) > 0, "ults: your EMP breaks the wind-up")
	# your own line's flagship answers, and never hits you
	var a: Dictionary = b.ships(e, str(e.ally)).filter(func(s): return s.get("cmdr", false))[0]
	var am: Dictionary = u.cmd[int(a.id)]
	am.cd = 0.0
	u.step_cmd(e, 0.1)
	ok(float(am.t) > 0.0 and int(am.at) != u.AT_YOU, "ults: your side's flagship fires on theirs")
	g.S.flag_hp = g.combat.flag_max()
	g.S.player = (a.p as Vector2) + Vector2.from_angle(float(am.aim)) * 300.0
	var hp: float = g.combat.flag_hp()
	while float(am.t) > 0.0:
		u.step_cmd(e, 0.1)
	ok(is_equal_approx(g.combat.flag_hp(), hp), "ults: and its beam does you no harm")
	u.clear()

## Both bumpers fire it, and neither one's own action goes with them.
func test_ult_chord():
	var c = g.controls
	c.reset("ult")
	ok(c.label("ult", "kb") == "V" and c.label("ult", "pad") == "LB+RB" and c.label("ping", "kb") == "C", "ults: V, both bumpers, and the scanner on C")
	var ev := func(b: int) -> InputEventJoypadButton:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = true
		return e
	var lb: InputEventJoypadButton = ev.call(JOY_BUTTON_LEFT_SHOULDER)
	var rb: InputEventJoypadButton = ev.call(JOY_BUTTON_RIGHT_SHOULDER)
	c.pad_down = {JOY_BUTTON_LEFT_SHOULDER: true}
	g.abilities.st().charge = 0.0
	ok(not c.hit(lb, "ult") and c.hit(lb, "missile") and not c.chord_wait(lb, "missile"), "ults: without a full charge a bumper acts at once")
	g.abilities.st().charge = 100.0
	ok(c.chord_wait(lb, "missile") and str(c.held_back.a) == "missile", "ults: with one it waits a moment for the other")
	c.pad_down[JOY_BUTTON_RIGHT_SHOULDER] = true
	ok(c.hit(rb, "ult") and c.held_back.is_empty(), "ults: the second bumper makes the chord, and no missile goes")
	c.pad_down = {}
	c.held_back = {}
	g.abilities.st().charge = 0.0

## Either side takes you; you can hail a commander at the line; and a fleet on
## its way can be answered before it lands.
func test_battle_call():
	var e := _event()
	if e.is_empty():
		ok(false, "battle: event for the sides test")
		return
	g.S.standing["vharr"] = 0.0
	g.S.standing["concord"] = 20.0
	var keys: Array = g.contracts_app.entries().map(func(x): return str(x.key))
	ok(keys.has("event:%d:concord" % int(e.id)) and keys.has("event:%d:vharr" % int(e.id)), "battle: both sides post a Join offer")
	g.S.worlds[int(e.wi)].stub = false
	g.S.worlds[int(e.wi)].warships = []
	g.S.current = int(e.wi)
	g.S.player = e.p
	g.gevents.step(0.05)
	var them: Dictionary = g.battle.ships(e, "vharr")[0]
	g.S.player = them.p
	var h: Dictionary = g.battle.hail()
	ok(str(h.get("kind", "")) == "enlist" and h.run.call(), "battle: hail the nearest fleet to enlist")
	ok(e.joined and str(e.ally) == "vharr" and str(e.foe) == "concord", "battle: you fight for the side you hailed")
	ok(not g.combat.foe_of_player(them) and g.combat.foe_of_player(g.battle.ships(e, "concord")[0]), "battle: a Vharr line you joined holds its fire")
	ok(g.gevents.join(int(e.id), "concord") and str(e.ally) == "concord", "battle: change sides before your first kill")
	g.gevents.close(e)
	# a fleet on its way
	var s: Dictionary = g.galaxy.state()
	s.contested.clear()
	g.gevents.st().list.clear()
	g.gevents.st().seen = {}
	g.S.current = 0
	g.conflicts.st().list.clear()
	var si := _open_system()
	if si < 0:
		return
	s.owner[str(si)] = "concord"
	s.strength[str(si)] = 60.0
	s.known[str(si)] = 1
	s.fleets = [{"fac": "vharr", "from": si, "to": si, "strength": 70.0, "eta": 120.0, "total": 120.0}]
	g.conflicts._track_fleets(false)
	var call_: Array = g.gevents.coming()
	ok(call_.size() == 1, "battle: a fleet on its way is a battle call")
	if call_.is_empty():
		return
	keys = g.contracts_app.entries().map(func(x): return str(x.key))
	var cid := int(call_[0].id)
	ok(keys.has("call:%d:concord" % cid) and keys.has("call:%d:vharr" % cid), "battle: the call is on the board for both sides")
	g.gevents.pledge(cid, "vharr")
	g.marks.invalidate()
	ok(not g.marks.by_key("call:%d:vharr" % cid).is_empty(), "marks: the battle you answered is on the maps")
	g.gsim.move_fleets(200.0)
	g.conflicts._track_fleets(false)
	g.gevents.scan()
	var ev: Dictionary = g.gevents.event_at(g.gevents.battle_planet(si))
	ok(not ev.is_empty() and ev.joined and str(ev.ally) == "vharr" and g.gevents.calls().is_empty(), "battle: the fleet lands and you are in, on the side you chose")
	ok(float(s.contested[str(si)].pace) == g.gevents.HOLD_PACE, "battle: it waits for you")

## A known system near home that is not a protected faction home.
func _open_system() -> int:
	var here: int = g.db.system_of(0)
	for si in range(g.db.systems.size()):
		if si == here or g.galaxy.protected(si) or g.db.is_home(si) or g.gevents.battle_planet(si) < 0:
			continue
		var r: Array = g.galaxy.route(here, si, false)
		if r.size() > 1 and r.size() - 1 <= 4:
			return si
	return -1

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

## Ships you earn (careers/laurels.gd): the police Outrider for law work, the
## pirates' Gaff for work outside the law. No yard sells or rents them.
func test_laurels():
	var la = g.laurels
	var old_cr := float(g.S.credits)
	g.S.credits = 9000000.0
	for key in ["outrider", "gaff"]:
		var i: int = g.purchases._hull_id(key)
		ok(la.earned_only(i) and not g.S.hull_owned.has(i), "laurels: the %s starts out unearned" % key)
		ok(not g.select_hull(i) and g.purchases.rentals.lock(i, 2) != "", "laurels: no yard sells or rents the %s" % key)
		ok(str(g.hull_lock(i)).contains("0 of %d" % la.NEED) and str(g.db.hull(i).earned).contains(str(la.NEED)), "laurels: the shop says how to earn the %s: %s" % [key, g.hull_lock(i)])
		var work: Array = la.AWARDS[key].work
		for w in work:
			ok(g.get(w[0]).store_default().has(w[1]) or w[1] == "prizes", "laurels: %s keeps count of %s" % w)
		var a: Dictionary = g.get(work[0][0]).st()
		var b: Dictionary = g.get(work[-1][0]).st()
		a[work[0][1]] = la.NEED - 1
		la.step(la.CHECK)
		ok(not g.S.hull_owned.has(i), "laurels: one job short is short")
		b[work[-1][1]] = 1
		la.step(la.CHECK)
		ok(g.S.hull_owned.has(i) and g.ownership.ready_copies(i) == 1, "laurels: the last job brings the %s, ready to fly" % key)
		ok(g.ownership.spare_lock(i) != "", "laurels: and only the one")
		la.step(la.CHECK)
		ok((g.S.hull_owned as Array).count(i) == 1, "laurels: handed over once")
		var was := int(g.S.hull_id)
		ok(g.select_hull(i) and int(g.S.hull_id) == i, "laurels: the %s flies" % key)
		g.select_hull(was)
		g.S.hull_owned.erase(i)
		a[work[0][1]] = 0
		b[work[-1][1]] = 0
	ok(la.st().given.size() == 2, "laurels: what was handed over is saved")
	la.st().given.clear()
	g.S.credits = old_cr
