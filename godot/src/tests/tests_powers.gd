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
	return [test_sets, test_meter, test_fists, test_slam, test_charge, test_blink]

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
		ok(Suits.SETS.has(k) and Bosses.earned(k), "%s is never sold" % k)
		ok(not ArcPairs.PAIRS.has(k), "%s has one or the other" % k)
		var lk := {"helmet": k, "torso": k, "legs": k}
		ok(Powers.of(lk) == k, "all of %s wakes it" % k)
		for sl in Suits.SLOTS:
			var l2 := lk.duplicate()
			l2[sl] = "marine"
			ok(Powers.of(l2) == "", "not with another %s" % sl)
		ok(Suits.whole_text(k).length() > 20 and Suits.whole_title(k) != "", "the shop says so")
		var kit = Powers.KITS[k]
		ok(float(kit.COST) <= Powers.FULL and 100.0 / float(kit.REGROW) < 30.0, "%s: a full meter is enough" % k)
	for n in ["ring", "colossus_arm", "colossus_fore", "colossus_fist", "colossus_crack", "bull_arm", "bull_fore", "bull_head", "bull_print"]:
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
		ok(float(e.hp) < 1.0e5 and float(e.get("floored", 0.0)) > 0.0 and float(e.stagger) > 0.0, "they go down")
		ok(room.vox.has_sprite(str(room.acts.fallen_model(e)[0]) + "_down"), "with a model for it")
	_run(3.0)
	ok(float(es[0].floored) == 0.0, "and get up again")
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
	ok(1.0e5 - float(a.hp) > 150.0 and float(a.floored) > 0.0, "and they went into the wall (%.0f)" % (1.0e5 - float(a.hp)))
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
