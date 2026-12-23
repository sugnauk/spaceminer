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
	return [test_sets, test_drawn, test_block, test_cuts, test_plant, test_plates, test_throw, test_split, test_balance]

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
	room.covers.clear()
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
		ok(Suits.SETS.has(k) and Bosses.earned(k), "%s is a set only a boss drops" % k)
		var lk := {"helmet": k, "torso": k, "legs": k}
		ok(ArcPairs.of(lk) == k, "all of %s wakes its blade" % k)
		for sl in Suits.SLOTS:
			var l2 := lk.duplicate()
			l2[sl] = "marine"
			ok(ArcPairs.of(l2) == "", "not with another %s" % sl)
		ok(Suits.whole_text(k).contains("blade") and Suits.whole_text("marine") == "", "the shop says so")
		for n in ["blade", "hilt", "shield", "cast", "arm", "fore"] + ({"plates": ["plate_0", "plate_1"], "split": ["half"], "plant": ["wall", "foot"]}.get(ArcPairs.PAIRS[k].special, [])):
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
	room.fire()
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
