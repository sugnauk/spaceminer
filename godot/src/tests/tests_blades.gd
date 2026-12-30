extends RefCounted
## The energy blades and shields that come with a whole set of armour
## (onfoot/arc_pairs.gd). dev: -- --smoke --group=blades

const ArcPairs := preload("res://src/onfoot/arc_pairs.gd")
const Bosses := preload("res://src/onfoot/bosses.gd")
const Suits := preload("res://src/onfoot/suits.gd")

const STEP := 1.0 / 60.0

var t
var g
var room
var spot := Vector2.ZERO
var dir := Vector2.RIGHT

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_sets, test_drawn, test_run, test_block, test_cuts, test_plant, test_plates, test_throw, test_split, test_hurl, test_dome, test_arms, test_leap, test_erupt, test_roots, test_balance]

func ok(c: bool, what: String):
	t.ok(c, what)

func _wear(k: String):
	for sl in Suits.SLOTS:
		g.personal.st().look[sl] = k

func _open(k: String):
	t.fresh()
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.ensure_mode()
	g.scenes.enter("derelict", {"mission": {"id": "btest", "type": "clear", "illegal": true, "foe": "guard", "tier": 1, "seed": 7, "name": "Test", "site": "Test", "wi": int(g.S.current), "reward": 1000.0}})
	room = g.scenes.mode_node
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	room.swapped()
	room.enemies.clear()
	t.open_floor(room)
	spot = room.player.p
	# the longest clear line from the door
	var best := 0.0
	for i in range(16):
		var d := Vector2.from_angle(TAU * i / 16.0)
		var far := 0.0
		while far < 260.0 and room.floor_at(spot + d * (far + 8.0)) and room.los(spot, spot + d * (far + 8.0)):
			far += 8.0
		if far > best:
			best = far
			dir = d
	room.aim = dir
	_wear(k)
	room.t = 10.0
	room.pair.step(STEP)

func _shut():
	g.scenes.exit({})
	room = null

func _foe(far: float, side := 0.0, hp := 1.0e5) -> Dictionary:
	var at: Vector2 = spot + dir * far + dir.orthogonal() * side
	var e: Dictionary = room.spawn_enemy(at, room.start_room, "")
	e.p = at
	e.boss = false
	e.hp = hp
	e.max_hp = hp
	e.state = "fight"
	return e

func _run(s: float, fire := false):
	for i in range(int(s / STEP)):
		room.t += STEP
		room.player.cool = maxf(0.0, float(room.player.cool) - STEP)
		if fire:
			room.fire()
		room.step_bullets(STEP)
		room.pair.step(STEP)

func _full():
	room.player.hp = g.personal.max_hp()
	room.player.shield = 0.0
	room.pair.charge = ArcPairs.FULL
	room.pair.broken = false

## Shield up, long enough that nothing it stops is sent back.
func _raise(on := true):
	room.pair.held(on)
	room.pair.up_t = 1.0

func test_sets():
	for k in ArcPairs.PAIRS:
		ok(Suits.SETS.has(k) and (Bosses.earned(k) or Suits.SETS[k].get("made", false)), "%s is a set no shop sells" % k)
		var lk := {"helmet": k, "torso": k, "legs": k}
		ok(ArcPairs.of(lk) == k, "all of %s wakes its blade" % k)
		for sl in Suits.SLOTS:
			var l2 := lk.duplicate()
			l2[sl] = "marine"
			ok(ArcPairs.of(l2) == "", "not with another %s" % sl)
		ok(Suits.whole_text(k).contains(ArcPairs.arm(k)) and Suits.whole_text("marine") == "", "the shop says so")
		for n in ["blade", "hilt", "shield", "cast", "arm", "fore"] + ({"plates": ["plate_0", "plate_1"], "split": ["half"], "plant": ["wall", "foot"], "dome": ["dome", "foot"], "arms": ["seg"], "erupt": ["bomb", "pool"], "roots": ["root"]}.get(ArcPairs.PAIRS[k].special, [])):
			ok(ResourceLoader.exists("res://assets/voxel/vx_ap_%s_%s.png" % [k, n]), "%s has its %s" % [k, n])

func test_drawn():
	_open("marine")
	room.melee()
	ok(not room.pair.out and room.melee_cd > 0.0, "in other armour the key is still a strike")
	room.acts.cur = {}
	_wear("dread")
	room.pair.step(STEP)
	room.melee()
	ok(room.pair.out and room.pair.pose() != "" and room.player_pose().begins_with("act:pair"), "in all of Dread King it draws the pair")
	ok(room.ammo_text().contains("SHIELD") and room.hud_tiles().any(func(q): return q.name == "Blade"), "and the HUD shows it")
	g.personal.cycle_gun(1)
	room.swapped()
	ok(not room.pair.out and room.pair.pose() == "", "the next gun puts it away")
	room.melee()
	room.melee()
	ok(not room.pair.out, "and so does the key again")
	room.melee()
	_wear("marine")
	room.pair.step(STEP)
	ok(not room.pair.out and room.pair.key == "", "take a piece off and it is gone")
	_shut()

## Sprinting with them out you run as ever, and your arms stay where the blade is.
func test_run():
	_open("dread")
	room.pair.toggle()
	_run(0.3)
	room.player.sprint = true
	room.player.moving = true
	ok(room.rolls.runs() and room.pair.out, "the new run, blade in hand")
	var q := {}
	var apart := 0.0
	for i in range(30):
		room.player.p += dir * 2.5
		room.rolls.animate(STEP)
		q = room.acts.joints(room.player_pose())
		if q.has("fl"):
			apart = maxf(apart, absf((q.fl as Vector3).x - (q.fr as Vector3).x))
	var o: Dictionary = room.rolls.Motion.Rig.joints(q)
	ok(apart > 12.0 and room.player_bob(room.player_pose()) == 0.0, "legs of the run, and no bobbing")
	ok((o.chest[1] as Vector3).distance_to(o.chest[0]) < 0.1 and (o.chest[2] as Basis).is_equal_approx(Basis()), "chest upright, where the arms hang")
	room.pair.rush = {"t": 0.0, "k": room.pair.kit()}
	ok(not room.rolls.runs(), "a charge is a move of its own")
	room.pair.rush = {}
	room.player.sprint = false
	_shut()

func test_block():
	for k in ArcPairs.PAIRS:
		_open(k)
		room.melee()
		_full()
		_raise()
		var hp := float(room.player.hp)
		room.hurt_player(20.0, spot + dir * 200.0)
		ok(float(room.player.hp) == hp and room.pair.charge < ArcPairs.FULL, "%s: nothing gets through from the front, and it costs charge" % k)
		room.hurt_player(20.0, spot - dir * 200.0)
		ok(float(room.player.hp) < hp, "%s: from behind it does" % k)
		_full()
		room.hurt_player(20.0, spot + dir * 60.0, true)
		ok(float(room.player.hp) < g.personal.max_hp(), "%s: some of a blast gets round it" % k)
		_full()
		var n := 0
		while not room.pair.broken and n < 60:
			room.hurt_player(20.0, spot + dir * 200.0)
			n += 1
		ok(n >= 4 and n <= 14, "%s: it breaks after %d hard hits" % [k, n])
		_raise()
		ok(not room.pair.block, "%s: broken, it won't go up" % k)
		# your gun is what brings it back
		_raise(false)
		room.swapped()
		_foe(90.0)
		room.player.ammo = 30
		var took := 0.0
		while room.pair.broken and took < 12.0:
			_run(STEP, true)
			took += STEP
		ok(took < 4.0, "%s: gun hits bring it back in %.1f s" % [k, took])
		_shut()

func test_cuts():
	for k in ArcPairs.PAIRS:
		_open(k)
		room.melee()
		var a := _foe(24.0, -8.0)
		var b := _foe(24.0, 8.0)
		room.player.ammo = 3
		_run(0.3, true)
		ok(float(a.hp) < 1.0e5 and float(b.hp) < 1.0e5, "%s: a cut takes everyone in front" % k)
		ok(int(room.player.ammo) > 3, "%s: and loads your gun" % k)
		room.player.ammo = int(room.stats().mag)
		_run(1.5, true)
		ok(int(room.player.ammo) == int(room.stats().mag), "%s: never past a full magazine" % k)
		room.pair.cut = {}
		room.enemies.clear()
		room.player.p = spot
		var c := _foe(50.0)
		_raise()
		room.fire()
		_run(0.5)
		ok(float(c.hp) < 1.0e5 and room.player.p.distance_to(spot) > 15.0, "%s: fire with the shield up and you go at them" % k)
		ok(1.0e5 - float(c.hp) < 140.0, "%s: which hits once" % k)
		_shut()

func test_plant():
	_open("dread")
	room.melee()
	_full()
	room.reload()
	ok(not room.pair.planted.is_empty() and not room.pair.out, "the red shield stands on the floor, and your gun is in your hands")
	var b := {"p": spot + dir * 120.0, "v": -dir * 500.0, "dmg": 10.0, "player": false, "life": 1.0, "col": Color.RED, "shot": "tracer"}
	room.bullets.append(b)
	var hp := float(room.player.hp)
	_run(0.4)
	ok(float(room.player.hp) == hp and room.pair.charge < ArcPairs.FULL, "it stops their rounds")
	var e := _foe(110.0)
	room.shoot_at(e.p)                 # aimed: from the hip it could stray past them
	_run(0.4)
	ok(float(e.hp) < 1.0e5, "and lets yours through")
	room.melee()
	ok(room.pair.out and room.pair.planted.is_empty(), "the key calls it back")
	room.reload()
	room.pair.charge = 1.0
	room.bullets.append(b.duplicate())
	room.bullets[-1].p = spot + dir * 120.0
	room.bullets[-1].life = 1.0
	_run(0.4)
	ok(room.pair.planted.is_empty() and room.pair.broken, "out of charge it falls")
	_shut()

func test_plates():
	_open("mantis")
	room.melee()
	_full()
	room.reload()
	ok(room.pair.darts.is_empty(), "no plates lit, nothing to loose")
	_raise()
	for i in range(3):
		room.hurt_player(12.0, spot + dir * 200.0)
	var n: int = room.pair.lit()
	ok(n == 3, "blocked hits light its plates (%d)" % n)
	var a := _foe(100.0, -20.0)
	var b := _foe(100.0, 20.0)
	room.reload()
	ok(room.pair.darts.size() == n and room.pair.holes() > 0.0, "they fly, and leave holes")
	_run(0.8)
	ok(float(a.hp) < 1.0e5 and float(b.hp) < 1.0e5, "at whoever is near your aim")
	_run(4.0)
	ok(room.pair.holes() == 0.0, "and grow back")
	_shut()

func test_throw():
	_open("mirage")
	room.melee()
	_full()
	var es := [_foe(80.0, -10.0), _foe(110.0, 20.0), _foe(130.0, -25.0), _foe(150.0, 10.0)]
	room.reload()
	ok(room.pair.flying.size() == 1, "the shield leaves your arm")
	_raise()
	ok(not room.pair.block, "and can't block while it is away")
	_run(1.6)
	var n: int = es.filter(func(e): return float(e.hp) < 1.0e5).size()
	ok(n == 3, "it goes round three of them (%d)" % n)
	ok(room.pair.flying.is_empty(), "and comes back")
	_run(1.0)
	room.enemies.clear()
	room.reload()
	ok(room.pair.flying.size() == 1, "with nobody there it still flies")
	_run(2.0)
	ok(room.pair.flying.is_empty(), "out and back")
	_shut()

func test_split():
	_open("shade")
	room.melee()
	_full()
	_run(1.0)
	room.pair.held(true)
	var hp := float(room.player.hp)
	room.hurt_player(10.0, spot + dir * 150.0)
	ok(float(room.player.hp) == hp and room.pair.charge == ArcPairs.FULL, "a well-timed block costs nothing")
	ok(room.bullets.any(func(b): return b.player), "and sends the shot back")
	room.pair.held(true)
	_run(0.5)
	room.hurt_player(10.0, spot + dir * 150.0)
	ok(room.pair.charge < ArcPairs.FULL, "held up, it is a plain block")
	room.pair.held(false)
	_run(0.1)
	room.pair.held(true)
	_run(STEP)
	var c: float = room.pair.charge
	room.hurt_player(10.0, spot + dir * 150.0)
	ok(room.pair.charge < c, "and tapping it over and over turns nothing")
	room.pair.held(false)
	room.enemies.clear()
	var e := _foe(80.0, 40.0)
	room.reload()
	ok(room.pair.flying.size() == 2, "the blade comes apart into two")
	ok(not room.pair.attack(), "so there is nothing to cut with")
	_run(1.2)
	ok(room.pair.flying.is_empty() and float(e.hp) < 1.0e5, "they catch who stands wide, and come back")
	_shut()

func test_hurl():
	_open("strategos")
	room.melee()
	_full()
	var line := [_foe(60.0), _foe(95.0, 4.0), _foe(130.0, -4.0)]
	var wide := _foe(95.0, 50.0)
	room.reload()
	ok(room.pair.flying.size() == 1 and not room.pair.attack(), "the spear leaves your hand")
	_raise()
	ok(room.pair.block, "and the shield stays on your arm")
	_run(0.3)
	var once: Array = line.map(func(e): return _hurt(e))
	ok(once.all(func(h): return h > 0.0), "it goes through a whole line %s" % str(once))
	_run(1.4)
	ok(range(3).all(func(i): return _hurt(line[i]) > float(once[i])), "and hits them again coming back")
	ok(_hurt(wide) == 0.0, "nobody beside it")
	ok(room.pair.flying.is_empty(), "to your hand")
	# whichever way you throw it, it never goes through a wall and always comes home
	room.enemies.clear()
	for i in range(16):
		room.aim = Vector2.from_angle(TAU * i / 16.0)
		room.pair.throw_cd = 0.0
		room.reload()
		_run(1.6)
		if not room.pair.flying.is_empty():
			ok(false, "stuck at %d" % i)
	room.pair.broken = true
	room.pair.throw_cd = 0.0
	room.reload()
	ok(room.pair.flying.size() == 1, "with the shield out you still have the spear")
	_shut()

func _hurt(e: Dictionary) -> float:
	return 1.0e5 - float(e.hp)

## Ready for its trick, with nobody about.
func _ready_(k: String):
	_open(k)
	room.melee()
	_full()

func test_dome():
	_ready_("hillback")
	var in_ := _foe(30.0)
	room.reload()
	ok(not room.pair.planted.is_empty() and not room.pair.out, "the shield stands, and your gun is in your hands")
	ok(not room.pair.arts.inside(in_.p), "whoever stood too near is outside it")
	room.enemies.clear()
	for i in range(8):                                     # all the way round, not only in front
		var d := dir.rotated(TAU * i / 8.0)
		if not room.los(spot, spot + d * 80.0):
			continue
		_full()
		var hp := float(room.player.hp)
		room.bullets.append({"p": room.player.p + d * 75.0, "v": -d * 500.0, "dmg": 10.0, "player": false, "life": 1.0, "col": Color.RED, "shot": "tracer"})
		_run(0.3)
		ok(float(room.player.hp) == hp and room.pair.charge < ArcPairs.FULL, "a round from anywhere stops on it")
	var e := _foe(110.0)
	room.shoot_at(e.p)                 # aimed: from the hip it could stray past them
	_run(0.4)
	ok(_hurt(e) > 0.0, "yours go through")
	_full()
	var hp2 := float(room.player.hp)
	room.hurt_player(10.0, spot + dir * 100.0, true)
	ok(float(room.player.hp) < hp2, "some of a blast gets in")
	room.pair.charge = 3.0
	room.hurt_player(20.0, spot + dir * 100.0)
	ok(room.pair.planted.is_empty() and room.pair.broken, "out of charge it goes")
	_shut()

func test_arms():
	_ready_("kraken")
	var es := []
	for i in range(6):
		es.append(_foe(70.0 + 15.0 * i, -20.0 + 8.0 * i))
	var at: Array = es.map(func(e): return e.p)
	room.reload()
	ok(room.pair.arts.holds.size() == 4 and room.pair.charge < ArcPairs.FULL, "arms take four of them, and it costs charge")
	_run(1.0)
	var held: Array = es.filter(func(e): return float(e.stagger) > 0.0 and _hurt(e) > 0.0)
	ok(held.size() == 4, "they are held (%d)" % held.size())
	ok(range(6).all(func(i): return not held.has(es[i]) or es[i].p.distance_to(at[i]) < 20.0), "where they stood")
	room.reload()
	ok(room.pair.arts.holds.size() == 4, "not twice at once")
	_run(2.5)
	ok(room.pair.arts.holds.is_empty(), "then let go")
	ok(es.all(func(e): return _hurt(e) < 140.0), "worth a cut or two each")
	room.enemies.clear()
	_run(3.0)
	_full()
	room.reload()
	ok(room.pair.arts.holds.size() == 1, "with nobody there one comes up where you point")
	_run(3.0)
	_shut()

func test_leap():
	_ready_("stormray")
	var e := _foe(100.0)
	var f := _foe(180.0, 30.0)
	room.reload()
	ok(room.pair.arts.busy() and room.pace_mult() == 0.0, "off your feet")
	_run(0.2)
	ok(room.pair.lift() > 20.0, "well off them")
	var hp := float(room.player.hp)
	room.hurt_player(500.0, spot, true)
	ok(float(room.player.hp) == hp and not room.dead, "nothing reaches you up there")
	ok(not room.fire(), "and you can't cut")
	_run(0.5)
	ok(not room.pair.arts.busy() and room.player.p.distance_to(spot + dir * 100.0) < 45.0, "you land by the one you aimed at")
	ok(_hurt(e) > 40.0 and float(e.stagger) > 0.0 and _hurt(f) > 0.0, "lightning floors them and jumps on")
	# never through a wall or into one
	room.enemies.clear()
	for i in range(16):
		room.player.p = spot
		room.aim = Vector2.from_angle(TAU * i / 16.0)
		_full()
		room.pair.throw_cd = 0.0
		room.reload()
		_run(0.8)
		if room.pair.arts.busy() or room.blocked(room.player.p, 6.0) or not room.los(spot, room.player.p):
			ok(false, "stuck at %d" % i)
	_shut()

func test_erupt():
	_ready_("crab")
	var near := _foe(28.0)
	var back := _foe(-70.0) if room.los(spot, spot - dir * 70.0) and room.floor_at(spot - dir * 70.0) else _foe(70.0, 20.0)
	room.reload()
	ok(room.pair.arts.bombs.size() >= 8 and _hurt(near) > 0.0, "it goes up, and whoever is on you is thrown off")
	var hp := float(room.player.hp)
	_run(1.0)
	ok(_hurt(back) > 0.0, "bombs find them on any side")
	ok(float(room.player.hp) == hp, "and never hurt you")
	ok(not room.pair.arts.pools.is_empty(), "they leave lava")
	_run(3.0)
	ok(room.pair.arts.bombs.is_empty() and room.pair.arts.pools.is_empty(), "which goes out")
	ok(_hurt(near) < 260.0, "no more than a good fight's worth on one (%.0f)" % _hurt(near))
	_shut()

func test_roots():
	_ready_("stilt")
	var line := [_foe(60.0), _foe(100.0, 6.0), _foe(140.0, -6.0)]
	var wide := _foe(100.0, 60.0)
	room.reload()
	_run(0.6)
	ok(line.all(func(e): return _hurt(e) > 0.0 and float(e.stagger) > 1.0), "a whole line of them pinned")
	ok(_hurt(wide) == 0.0, "nobody beside it")
	_run(3.0)
	ok(room.pair.arts.roots.is_empty(), "the roots go back down")
	room.pair.broken = true
	room.reload()
	ok(room.pair.arts.runs.is_empty(), "nothing without a shield to draw on")
	_shut()

## Neither side may make the other pointless: up close a blade does about what
## a good rifle does, and it can't reach anyone further off.
func test_balance():
	_open("dread")
	var gs: Dictionary = g.personal.WEAPONS.rifle
	var gun: float = float(gs.dmg) * float(gs.mag) / (float(gs.mag) / float(gs.rate) + float(gs.reload))
	for k in ArcPairs.PAIRS:
		var dmg := 0.0
		var s := 0.0
		for c in ArcPairs.PAIRS[k].cuts:
			dmg += float(c[0])
			s += float(c[1])
			ok(float(c[2]) < 60.0, "%s only reaches people beside you" % k)
		ok(dmg / s > gun * 0.8 and dmg / s < gun * 1.3, "%s: %.0f a second against a rifle's %.0f" % [k, dmg / s, gun])
	_shut()
