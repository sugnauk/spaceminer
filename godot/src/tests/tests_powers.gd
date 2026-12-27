extends RefCounted
## What whole sets of Relic armour can do besides the blades
## (onfoot/powers.gd). dev: -- --smoke --group=powers

const ArcPairs := preload("res://src/onfoot/arc_pairs.gd")
const Powers := preload("res://src/onfoot/powers.gd")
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
	return [test_sets, test_meter, test_fists, test_slam, test_charge, test_blink, test_hawk, test_hook, test_second_life, test_rage, test_spear, test_brood, test_burrow]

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
	g.scenes.enter("derelict", {"mission": {"id": "ptest", "type": "clear", "illegal": true, "foe": "guard", "tier": 1, "seed": 7, "name": "Test", "site": "Test", "wi": int(g.S.current), "reward": 1000.0}})
	room = g.scenes.mode_node
	g.personal.st().guns = [{"key": "rifle", "r": 0}, {"key": "pistol", "r": 0}]
	g.personal.st().gun = 0
	room.swapped()
	room.enemies.clear()
	room.covers.clear()
	room.doorways.list.clear()               # (a shut one stops a spear)
	spot = room.player.p
	# the longest clear line from the door
	var best := 0.0
	for i in range(16):
		var d := Vector2.from_angle(TAU * i / 16.0)
		var far := 0.0
		while far < 260.0 and not room.blocked(spot + d * (far + 8.0), 8.0) and room.los(spot, spot + d * (far + 8.0)):
			far += 8.0
		if far > best:
			best = far
			dir = d
	room.aim = dir
	_wear(k)
	room.t = 10.0
	room.might.step(STEP)

func _shut():
	g.scenes.exit({})
	room = null

func _foe(at: Vector2, hp := 1.0e5) -> Dictionary:
	var e: Dictionary = room.spawn_enemy(at, room.start_room, "")
	e.p = at
	e.boss = false
	e.hp = hp
	e.max_hp = hp
	e.state = "fight"
	return e

func _run(sec: float, fire := false):
	for i in range(int(ceilf(sec / STEP))):
		room.t += STEP
		room.player.cool = maxf(0.0, float(room.player.cool) - STEP)
		if fire:
			room.fire()
		room.step_bullets(STEP)
		room.thrown.step(STEP)
		room.pair.step(STEP)
		room.might.step(STEP)

func test_sets():
	for k in Powers.KITS:
		ok(Suits.SETS.has(k) and (Bosses.earned(k) or Suits.SETS[k].get("made", false)), "%s is never sold" % k)
		ok(not ArcPairs.PAIRS.has(k) or str(ArcPairs.PAIRS[k].special) == "burrow", "%s has one or the other" % k)
		var lk := {"helmet": k, "torso": k, "legs": k}
		ok(Powers.of(lk) == k, "all of %s wakes it" % k)
		for sl in Suits.SLOTS:
			var l2 := lk.duplicate()
			l2[sl] = "marine"
			ok(Powers.of(l2) == "", "not with another %s" % sl)
		ok(Suits.whole_text(k).length() > 20 and Suits.whole_title(k) != "", "the shop says so")
		var kit = Powers.KITS[k]
		ok(float(kit.COST) <= Powers.FULL and 100.0 / float(kit.REGROW) < 30.0, "%s: a full meter is enough" % k)
	for n in ["ring", "colossus_arm", "colossus_fore", "colossus_fist", "colossus_crack", "bull_arm", "bull_fore", "bull_head", "bull_print", "kestrel_body", "kestrel_wing", "kestrel_mark",
			"revenant_hook", "revenant_link", "revenant_skull", "oni_arm", "oni_fore", "oni_claw", "oni_mask", "oni_slash",
			"talon_spear", "carapace_bug_0", "carapace_bug_1", "greatworm_seg", "greatworm_maw"]:
		ok(ResourceLoader.exists("res://assets/voxel/vx_pw_%s.png" % n), "model %s" % n)
	ok(Suits.whole_text("marine") == "" and Suits.whole_title("marine") == "", "and nothing for the rest")
	ok(Suits.whole_title("mirage").contains("blade"), "the blades keep theirs")

func test_meter():
	_open("marine")
	room.melee()
	ok(room.might.kit == null and room.melee_cd > 0.0, "in other armour the key is still a strike")
	_wear("vector")
	room.might.step(STEP)
	ok(room.might.kit != null and room.hud_tiles().any(func(q): return q.name == "Blink"), "in all of Vector the HUD shows it")
	room.might.charge = 0.0
	var at: Vector2 = room.player.p
	room.melee()
	_run(0.3)
	ok(room.player.p.distance_to(at) < 1.0, "nothing happens on an empty meter")
	room.might.charge = 0.0
	_run(2.0)
	var slow: float = room.might.charge
	room.might.charge = 0.0
	_foe(spot + dir * 90.0)
	room.player.ammo = 30
	_run(2.0, true)
	ok(slow > 5.0 and room.might.charge > slow * 1.5, "gun hits fill it faster (%.0f against %.0f)" % [room.might.charge, slow])
	_wear("marine")
	room.might.step(STEP)
	ok(room.might.kit == null and room.might.col() == Color.WHITE, "take a piece off and it is gone")
	_shut()

func test_fists():
	_open("colossus")
	room.melee()
	ok(room.might.busy() and room.player_pose().begins_with("act:pair"), "the key puts the fists on")
	var a := _foe(spot + dir * 24.0)
	room.player.ammo = 3
	_run(0.35, true)
	ok(float(a.hp) < 1.0e5 and int(room.player.ammo) > 3, "a punch lands, and loads your gun")
	var gs: Dictionary = g.personal.WEAPONS.rifle
	var gun: float = float(gs.dmg) * float(gs.mag) / (float(gs.mag) / float(gs.rate) + float(gs.reload))
	var kit = Powers.KITS.colossus
	var dmg := 0.0
	var sec := 0.0
	for c in kit.HITS:
		dmg += float(c[0])
		sec += float(c[1])
	ok(dmg / sec > gun * 0.8 and dmg / sec < gun * 1.3, "%.0f a second against a rifle's %.0f" % [dmg / sec, gun])
	_run(1.0)
	room.enemies.clear()
	room.player.hp = g.personal.max_hp()
	room.player.shield = 0.0
	room.might.charge = 100.0
	room.might.held(true)
	var hp := float(room.player.hp)
	room.hurt_player(20.0, spot + dir * 200.0)
	ok(float(room.player.hp) == hp and room.might.charge < 100.0, "held up they stop a shot, for some of the meter")
	room.hurt_player(20.0, room.player.p - dir * 200.0)
	ok(float(room.player.hp) < hp, "not one from behind")
	room.swapped()
	ok(not room.might.busy(), "a gun in your hands takes them off")
	_shut()

func test_slam():
	_open("colossus")
	room.melee()
	var es := [_foe(spot + dir * 40.0), _foe(spot + dir * 75.0)]
	room.reload()
	ok(room.might.charge < 60.0 and room.might.lift() >= 0.0, "a slam takes half the meter")
	_run(0.2)
	ok(room.might.lift() > 10.0, "you leave the floor")
	_run(0.5)
	for e in es:
		ok(float(e.hp) < 1.0e5 and room.tackles.down(e) and float(e.stagger) > 0.0, "they go down")
		ok(room.vox.has_sprite(str(room.acts.fallen_model(e)[0]) + "_down"), "with a model for it")
	_run(3.0)
	ok(not room.tackles.down(es[0]), "and get up again")
	_shut()

func test_charge():
	_open("bull")
	# into the wall at the end of the longest clear line
	var wall := spot
	while not room.blocked(wall + dir * 4.0, 7.0):
		wall += dir * 4.0
	room.player.p = wall - dir * minf(200.0, wall.distance_to(spot))
	var from: Vector2 = room.player.p
	var a := _foe(from + dir * 70.0)
	room.melee()
	ok(room.might.busy() and room.might.charge < 50.0, "the key starts the charge")
	ok(not room.fire(), "no shooting while you run")
	var hp := float(room.player.hp)
	room.player.shield = 0.0
	room.hurt_player(10.0, from + dir * 200.0)
	ok(hp - float(room.player.hp) < 5.0, "the horns take most of a shot from the front")
	_run(0.4)
	ok(room.might.kit.run.get("on") != null, "the first one in the way is carried")
	_run(1.0)
	ok(not room.might.busy() and room.player.p.distance_to(from) > 60.0, "you end up over there")
	ok(1.0e5 - float(a.hp) > 150.0 and room.tackles.down(a), "and they went into the wall (%.0f)" % (1.0e5 - float(a.hp)))
	ok(not room.blocked(a.p, 5.0) and not room.blocked(room.player.p, 6.0), "neither of you is inside it")
	# nobody there: it still ends, and a roll stops it
	room.enemies.clear()
	room.player.p = from
	room.might.charge = 100.0
	room.melee()
	_run(0.3)
	room.player.roll = 0.2
	_run(STEP * 2.0)
	ok(not room.might.busy(), "a roll stops it")
	room.player.roll = 0.0
	# cover goes flat
	room.player.p = from
	room.might.charge = 100.0
	room.covers.append(Rect2(from + dir * 60.0 - Vector2(10, 10), Vector2(20, 20)))
	room.melee()
	_run(1.3)
	ok(room.covers.is_empty(), "cover in the way goes flat")
	_shut()

func test_blink():
	_open("vector")
	var e := _foe(spot + dir * 200.0)
	room.melee()
	ok(room.thrown.decoys.size() == 1, "it leaves a you behind")
	var hp := float(room.player.hp)
	room.hurt_player(50.0, spot - dir * 100.0)
	ok(float(room.player.hp) == hp, "nothing hits you on the way")
	_run(0.2)
	var far: float = room.player.p.distance_to(spot)
	ok(far > 40.0 and far < 140.0 and not room.blocked(room.player.p, 6.0), "and you are over there (%.0f)" % far)
	var tg: Dictionary = room.target_of(e)
	ok(tg.get("ally") != null and tg.ally.has("decoy"), "they go for the decoy")
	room.melee()
	ok(room.might.charge < 15.0, "twice, and the meter is empty")
	_run(0.2)
	e.p = spot + dir * 20.0
	_run(4.2)
	ok(room.thrown.decoys.is_empty() and float(e.hp) < 1.0e5, "it bursts on whoever stands by it")
	# never through a wall
	for i in range(16):
		room.player.p = spot
		room.aim = Vector2.from_angle(TAU * i / 16.0)
		room.might.charge = 100.0
		room.melee()
		_run(0.15)
		if not room.los(spot, room.player.p) or room.blocked(room.player.p, 6.0):
			ok(false, "blinked through a wall at %d" % i)
	room.melee()
	_wear("marine")
	room.might.step(STEP)
	ok(room.thrown.decoys.is_empty(), "take the suit off and the decoys go")
	_shut()

func test_hawk():
	_open("kestrel")
	var es := []
	for i in range(5):
		es.append(_foe(spot + dir * (30.0 + 22.0 * i)))
	_run(3.0)
	var seen: int = es.filter(func(e): return float(e.get("marked", 0.0)) > 0.0).size()
	ok(seen == 3, "it marks three of them by itself (%d)" % seen)
	ok(not room.might.busy(), "your gun stays yours")
	room.enemies = [es[1], es[2]]
	es[2].p = es[1].p + dir * 20.0
	room.might.charge = 100.0
	room.melee()
	ok(room.might.charge < 60.0, "sending it takes half the meter")
	_run(0.7)
	ok(1.0e5 - float(es[1].hp) > 100.0 and room.tackles.down(es[1]), "it knocks down the one you look at")
	ok(float(es[2].hp) < 1.0e5 and float(es[2].hp) > float(es[1].hp), "and hurts the one beside a little")
	var was: float = room.might.charge
	room.melee()
	ok(room.might.charge >= was, "it can't go again before it is back up")
	_run(2.0)
	var kit = room.might.kit
	ok(Vector2(kit.at.x, kit.at.y).distance_to(room.player.p) < 60.0 and kit.at.z > 40.0, "it comes back to you")
	room.enemies.clear()
	was = room.might.charge
	room.melee()
	ok(room.might.charge >= was, "with nobody to go for, nothing is spent")
	# one that dies while it is on its way
	var a := _foe(spot + dir * 50.0)
	room.might.charge = 100.0
	room.melee()
	a.dead = true
	_run(1.0)
	ok(kit.dive.is_empty(), "it comes back from one who is dead already")
	_shut()

func test_hook():
	_open("revenant")
	var far := 0.0
	while far < 150.0 and not room.blocked(spot + dir * (far + 10.0), 8.0):
		far += 10.0
	var a := _foe(spot + dir * far)
	var b := _foe(spot + dir * far + dir.orthogonal() * 200.0)
	room.melee()
	ok(room.might.charge < 65.0 and not room.might.busy(), "the throw takes some of the meter, not your gun")
	_run(1.2)
	ok(a.p.distance_to(room.player.p) < 40.0 and float(a.stagger) > 0.0, "it drags them to you (%.0f from %.0f)" % [a.p.distance_to(room.player.p), far])
	ok(float(a.hp) < 1.0e5 and float(b.hp) == 1.0e5, "only the one it caught")
	ok(not room.blocked(a.p, 5.0), "and not into anything")
	_run(1.0)
	ok(room.might.kit.hook.is_empty(), "the chain comes back")
	# too heavy: you go to them
	a.p = spot + dir * far
	a.role = "turret"
	room.player.p = spot
	room.might.charge = 100.0
	room.melee()
	_run(1.2)
	ok(a.p.distance_to(spot + dir * far) < 1.0 and room.player.p.distance_to(a.p) < 60.0, "a turret pulls you instead")
	# a miss
	room.enemies.clear()
	room.player.p = spot
	_run(0.6)
	room.might.charge = 100.0
	room.melee()
	_run(1.5)
	ok(room.might.kit.hook.is_empty() and room.player.p.distance_to(spot) < 1.0, "a miss only comes back")
	_shut()

func test_second_life():
	_open("revenant")
	var e := _foe(spot + dir * 40.0)
	room.player.shield = 0.0
	room.player.hp = 5.0
	room.hurt_player(500.0, spot + dir * 90.0)
	ok(not room.dead and float(room.player.hp) > 20.0, "you get up again")
	ok(room.tackles.down(e), "and they go down")
	var hp := float(room.player.hp)
	room.hurt_player(500.0, spot + dir * 90.0)
	ok(float(room.player.hp) == hp and not room.dead, "nothing hurts you for a moment")
	ok(room.might.tiles()[1].dim, "the HUD says it is spent")
	_wear("marine")
	room.might.step(STEP)
	_wear("revenant")
	room.might.step(STEP)
	ok(room.might.kit.spent() and not room.might.fall(), "changing clothes doesn't bring it back")
	_run(2.0)
	room.hurt_player(5000.0, spot + dir * 90.0)
	ok(room.dead, "once in a job")
	if g.scenes.in_mode():
		g.scenes.exit({})
	_open("revenant")
	ok(not room.might.kit.spent(), "the next job starts with one")
	ok(not room.might.fall(), "it does nothing for a ship that blows up with you on your feet")
	_shut()

func test_rage():
	_open("oni")
	var gs: Dictionary = g.personal.WEAPONS.rifle
	room.might.charge = 60.0
	room.melee()
	ok(not room.might.busy(), "not before the meter is full")
	var a := _foe(spot + dir * 60.0, 1.0)
	room.hurt_enemy(a, 50.0, spot)
	ok(a.dead and room.might.charge > 80.0, "a kill fills it")
	room.might.charge = 100.0
	room.melee()
	ok(room.might.busy() and room.might.pace() > 1.1, "then the claws come out, and you are faster")
	room.player.shield = 0.0
	var hp := float(room.player.hp)
	room.hurt_player(10.0, spot - dir * 90.0)
	ok(hp - float(room.player.hp) < 8.0, "you feel less of it")
	var b := _foe(room.player.p + dir * 24.0)
	_run(0.4, true)
	ok(float(b.hp) < 1.0e5 and float(b.get("burn", 0.0)) > 0.0, "whoever they hit burns")
	var kit = Powers.KITS.oni
	var gun: float = float(gs.dmg) * float(gs.mag) / (float(gs.mag) / float(gs.rate) + float(gs.reload))
	var dmg := 0.0
	var sec := 0.0
	for c in kit.HITS:
		dmg += float(c[0])
		sec += float(c[1])
	ok(dmg / sec > gun and dmg / sec < gun * 2.0, "%.0f a second for a while, against a rifle's %.0f" % [dmg / sec, gun])
	_run(1.0)
	var left: float = room.might.kit.rage
	b.hp = 1.0
	b.p = room.player.p + dir * 24.0
	_run(0.3, true)
	ok(b.dead and room.might.kit.rage > left, "a kill keeps it going")
	var from: Vector2 = room.player.p
	room.enemies.clear()
	_run(0.5)
	room.reload()
	_run(0.3)
	ok(room.player.p.distance_to(from) > 40.0, "reload is a leap")
	_run(9.0)
	ok(not room.might.busy() and room.might.charge < 20.0, "it burns out, and starts from nothing")
	_shut()

func _wall() -> Vector2:
	var w := spot
	while not room.blocked(w + dir * 4.0, 7.0):
		w += dir * 4.0
	return w

func test_spear():
	_open("talon")
	var w := _wall()
	room.player.p = w - dir * minf(180.0, w.distance_to(spot))
	var a := _foe(w - dir * 50.0)
	room.melee()
	ok(room.might.charge < 60.0 and not room.might.busy(), "the throw takes some of the meter, not your gun")
	_run(0.7)
	ok(1.0e5 - float(a.hp) > 120.0 and float(a.stagger) > 0.0, "it takes them to the wall (%.0f)" % (1.0e5 - float(a.hp)))
	ok(a.p.distance_to(w) < 25.0 and not room.blocked(a.p, 4.0), "and leaves them against it, not in it (%.0f)" % a.p.distance_to(w))
	var held: Vector2 = a.p
	a.p += dir.orthogonal() * 9.0
	_run(0.1)
	ok(a.p.distance_to(held) < 0.1, "nailed there")
	_run(4.5)
	ok(room.might.kit.pins.is_empty(), "for a few seconds")
	# too heavy
	a.role = "turret"
	a.p = w - dir * 60.0
	held = a.p
	var hp := float(a.hp)
	room.might.charge = 100.0
	room.melee()
	_run(0.7)
	ok(a.p == held and hp - float(a.hp) > 120.0, "a turret stays where it is and feels it more")
	# nobody there
	room.enemies.clear()
	room.might.charge = 100.0
	room.melee()
	_run(2.0)
	ok(room.might.kit.fly.is_empty() and room.might.kit.pins.is_empty(), "a miss comes to an end")
	_shut()

func test_brood():
	_open("carapace")
	var a := _foe(spot + dir * 60.0, 60.0)
	var b := _foe(spot + dir * 100.0)
	room.melee()
	ok(room.might.kit.brood.size() == 6 and not room.might.busy(), "six of them, and you keep your gun")
	_run(3.5)
	ok(a.dead and float(b.hp) < 1.0e5, "they bite one to death and go on to the next")
	_run(3.0)
	ok(room.might.kit.brood.all(func(q): return q.p.distance_to(b.p) < 24.0), "all of them")
	_run(3.5)
	var did := 1.0e5 - float(b.hp)
	ok(room.might.kit.brood.is_empty() and did > 120.0 and did < 600.0, "until their time is up (%.0f)" % did)
	room.enemies.clear()
	room.might.charge = 100.0
	room.melee()
	_run(2.0)
	ok(room.might.kit.brood.all(func(q): return q.p.distance_to(room.player.p) < 60.0 and room.floor_at(q.p)), "with nobody about they keep to your heels")
	_wear("marine")
	room.might.step(STEP)
	ok(room.might.kit == null, "and go with the suit")
	_shut()

## The Great worm's: its blade drawn, then the reload key.
func _dive():
	if not room.pair.out:
		room.melee()
	room.reload()

func test_burrow():
	_open("greatworm")
	var e := _foe(spot + dir * 110.0)
	ok(room.sees(e), "they can see you")
	room.pair.step(STEP)
	_dive()
	ok(not room.pair.out, "your hands are for swimming")
	_run(0.25)
	ok(room.might.under() and not room.sees(e), "not under the floor")
	var hp := float(room.player.hp)
	room.hurt_player(500.0, spot, true)
	ok(float(room.player.hp) == hp and not room.dead, "nothing hurts you there")
	ok(not room.fire(), "and you can't shoot")
	_run(0.6)
	ok(not room.might.under() and float(e.hp) < 1.0e5 and room.tackles.down(e), "you come up under them and down they go")
	ok(not room.blocked(room.player.p, 6.0) and room.pair.out, "on your feet, blade in hand")
	room.might.charge = 1.0
	room.reload()
	ok(not room.might.busy() and room.pair.out, "with too little on the meter you stay up")
	# up when you like
	room.enemies.clear()
	room.might.charge = 100.0
	room.player.p = spot
	_dive()
	_run(0.5)
	room.melee()
	ok(not room.might.busy(), "the key brings you up")
	_run(0.1)
	# past cover, never through a wall
	for i in range(16):
		room.player.p = spot
		room.aim = Vector2.from_angle(TAU * i / 16.0)
		room.covers = [Rect2(spot + room.aim * 40.0 - Vector2(10, 10), Vector2(20, 20))]
		room.might.charge = 100.0
		_dive()
		_run(2.2)
		if room.might.busy() or room.blocked(room.player.p, 6.0) or not room.floor_at(room.player.p):
			ok(false, "stuck at %d" % i)
	room.might.charge = 100.0
	_dive()
	_wear("marine")
	room.might.step(STEP)
	ok(room.might.kit == null and not room.might.under(), "take the suit off and you are up")
	_shut()
