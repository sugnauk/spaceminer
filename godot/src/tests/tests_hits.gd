extends RefCounted
## What a shot can hit (core/hit_shape.gd): ships as long and wide as the hull
## that is drawn, robots, Vharr and animals as big as they look.
## dev: -- --smoke --group=hits

const Shape := preload("res://src/core/hit_shape.gd")
const AT := Vector2(-2600, 2200)

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_shape, test_ship_hits, test_own_hull, test_roll, test_roll_slide, test_cameras, test_hull_contact, test_foot_hits]

func ok(c: bool, what: String):
	t.ok(c, what)

func test_shape():
	var h := Vector2(60, 20)
	ok(Shape.crossed(Vector2.ZERO, 0.0, h, Vector2(55, -50), Vector2(55, 50)), "a shot through the nose of a long hull hits")
	ok(not Shape.crossed(Vector2.ZERO, 0.0, h, Vector2(-80, 24), Vector2(80, 24)), "one that passes beside it misses")
	ok(not Shape.crossed(Vector2.ZERO, PI * 0.5, h, Vector2(55, -50), Vector2(55, 50)), "turned side-on, the same shot misses")
	ok(Shape.crossed(Vector2.ZERO, PI * 0.5, h, Vector2(-80, 50), Vector2(80, 50)), "and the one ahead of it hits")
	ok(Shape.crossed(Vector2.ZERO, 0.0, h, Vector2(-200, 0), Vector2(200, 0)), "a shot faster than the hull is long can't skip it")
	ok(Shape.entry(Vector2.ZERO, 0.0, h, Vector2(200, 0), Vector2(-200, 0)).distance_to(Vector2(60, 0)) < 0.1, "it strikes the skin, not the middle")
	ok(absf(Shape.edge(PI * 0.5, h, Vector2.DOWN) - 60.0) < 0.01, "the edge follows the way it faces")

func _foe(cls: String, p: Vector2, fac := "rust") -> Dictionary:
	var s: Dictionary = g.combat.spawn(int(g.S.current), fac, cls, p)
	s.aggro = true
	s.a = 0.0
	return s

## The test game draws nothing, so it has no models until asked.
func _models(on: bool):
	if on:
		g.vworld = load("res://src/art/voxel_world.gd").new(g)
	elif g.vworld != null:
		g.vworld.layer.free()
		g.vworld.fx.free()
		g.vworld = null
	g.dogfight.now.clear()
	g.dogfight.halves.clear()

func test_ship_hits():
	_models(true)
	_ship_hits()
	_models(false)

func test_own_hull():
	_models(true)
	_own_hull()
	_models(false)

## Every class slides to the side it rolls to, flown by ship.fly() with nobody
## steering, and lets you go again after.
func test_roll_slide():
	var r = g.sroll
	var was = g.S.hull_id
	var done := {}
	for i in range(g.db.data.HULLS.size()):
		var c := str(g.db.hull(i).get("cls", "S"))
		if done.has(c):
			continue
		done[c] = true
		g.S.hull_id = i
		g.rebuild_all()
		for to in [-1.0, 1.0]:
			for face in [0.0, -PI * 0.5]:
				g.S.player = AT
				g.S.velocity = Vector2.ZERO
				g.S.facing = face
				g.S.fuel = 1e6
				g.S.worlds[int(g.S.current)]["warships"] = []
				g.S.worlds[int(g.S.current)].rocks.clear()
				g.rocks.rebuild(int(g.S.current))
				r.t0 = -99.0
				r.roll(to)
				var right := Vector2.from_angle(face + PI * 0.5)
				for k in range(int(r.kind.secs * 60.0) + 4):
					g.time += 1.0 / 60.0
					g.ship.fly(Vector2.ZERO, 1.0 / 60.0)
				var d: Vector2 = g.S.player - AT
				ok(absf(d.dot(right) * to - r.reach()) < 4.0 and absf(d.dot(right.orthogonal())) < 4.0, "%s rolls %s and slides %.0f that way (moved %s)" % [c, "right" if to > 0.0 else "left", d.dot(right) * to, d])
	g.S.hull_id = was
	g.rebuild_all()
	r.t0 = -99.0

## The ship's roll (flight/ship_roll.gd): shots go by a small one, a big one
## takes less, and it costs energy only in a fight.
func test_roll():
	var r = g.sroll
	var was = g.S.hull_id
	var by := {}
	for i in range(g.db.data.HULLS.size()):
		var c := str(g.db.hull(i).get("cls", "S"))
		if not by.has(c):
			by[c] = i
	ok(by.keys().all(func(c): return r.KINDS.has(c)), "every class of hull has a roll")
	g.S.hull_id = by.S
	g.rebuild_all()
	g.S.player = AT
	g.S.velocity = Vector2.ZERO
	g.S.facing = 0.0
	g.S.fuel = 1e6
	r.t0 = -99.0
	g.S.worlds[int(g.S.current)]["warships"] = []
	var full: float = g.ship.st.capacitor
	g.S.energy = full
	g.input_dir = Vector2.DOWN
	ok(r.press() and r.side == 1.0 and r.way.y > 0.0, "steering down with the nose to the right rolls to starboard")
	ok(is_equal_approx(float(g.S.energy), full), "out of a fight it is free")
	ok(not r.press(), "and not again straight away")
	var df = g.dogfight
	ok(df.crosses_me(AT + Vector2(0, -90), AT + Vector2(0, 90)), "it doesn't count at the very start")
	var foe := _foe("fighter", AT + Vector2(260, 0))
	foe.state = "engage"
	r.t0 = -99.0
	ok(df.in_fight() and r.press() and is_equal_approx(float(g.S.energy), full - r.KINDS.S.cost), "in a fight it costs energy")
	g.time += r.KINDS.S.secs * 0.5
	ok(not df.crosses_me(AT + Vector2(0, -90), AT + Vector2(0, 90)) and g.abilities.phased(), "half way over, a shot goes by")
	ok(is_equal_approx(float(g.S.energy), full - r.KINDS.S.cost * 0.5), "and half the energy comes back")
	g.time += r.KINDS.S.secs
	ok(not r.on() and r.angle() == 0.0 and df.crosses_me(AT + Vector2(0, -90), AT + Vector2(0, 90)), "then it is over")
	r.t0 = -99.0
	g.pilot.launch_missile(AT + Vector2(80, 0), Vector2.LEFT, -1, 1)
	g.pilot.launch_missile(AT + Vector2(600, 0), Vector2.LEFT, -1, 1)
	var at: int = g.pilot.m_tgt.size() - 2
	r.press()
	ok(g.pilot.m_tgt[at] == -2 and g.pilot.m_tgt[at + 1] == -1, "a missile about to hit loses you, one far off doesn't")
	g.pilot.clear_missiles()
	if by.has("XL"):
		g.S.hull_id = by.XL
		g.rebuild_all()
		r.t0 = -99.0
		g.S.energy = float(g.ship.st.capacitor)
		ok(r.press(), "a big ship rolls too")
		g.time += r.KINDS.XL.secs * 0.5
		ok(df.crosses_me(AT + Vector2(0, -90), AT + Vector2(0, 90)) and is_equal_approx(r.eased(), r.KINDS.XL.hurt), "but it is still hit, for less")
	g.S.worlds[int(g.S.current)]["warships"] = []
	g.S.hull_id = was
	g.rebuild_all()
	r.t0 = -99.0
	r.gone = 1.0
	g.input_dir = Vector2.ZERO
	df.now.clear()

## The camera comes down for its moments and stays out of ordinary fights.
func test_cameras():
	var c = g.cams
	var vx: bool = g.voxel
	g.voxel = true
	var was: Dictionary = g.settings.duplicate()
	g.settings.erase("motion")
	g.settings.space_cam = "moves"
	g.S.worlds[int(g.S.current)]["warships"] = []
	g.S.player = AT
	g.ship.cruise_k = 0.0
	c.won = 0.0
	c.fought = false
	ok(c.want(false) == 0.0, "the camera stands where it always did in open space")
	g.ship.cruise_k = 1.0
	ok(c.want(false) == c.CRUISE, "cruising brings it down")
	ok(c.want(true) == 0.0, "not in a fight")
	g.ship.cruise_k = 0.0
	c.fought = true
	c.downed = g.time
	c.step(1.0 / 60.0, 28.0)
	ok(c.won > 0.0 and c.want(false) == c.WON, "a won fight brings it down for a moment")
	c.won = 0.0
	g.S.player = (g.exchange.spots(int(g.S.current))[0] as Vector2) + Vector2(0, 500)
	ok(c.want(false) > c.CRUISE - 5.0, "so does coming up to a station")
	c.deg = 28.0
	for i in range(600):
		c.step(1.0 / 60.0, 28.0)
	ok(absf(c.deg - c.want(false)) < 0.5 and g.play_angle() >= c.deg, "and it gets there")
	g.settings.space_cam = "still"
	ok(c.want(false) == 0.0 and c.bank() == 0.0, "never when you ask it not to")
	g.settings.space_cam = "low"
	g.S.player = AT
	ok(c.want(true) == c.LOW, "or always, fights too")
	g.settings.space_cam = "moves"
	g.settings["motion"] = true
	ok(c.want(true) == 0.0 and c.mode() == "still", "reduced motion keeps it still")
	g.settings.clear()
	g.settings.merge(was)
	c.deg = 0.0
	g.voxel = vx

func test_hull_contact():
	_models(true)
	_hull_contact()
	_models(false)

func _ship_hits():
	var df = g.dogfight
	var wi := int(g.S.current)
	g.S.player = AT
	var worst := ""
	for fac in ["concord", "rust", "vharr"]:
		for cls in ["fighter", "gunship", "frigate", "destroyer", "cruiser", "battleship", "dreadnought"]:
			var s := _foe(cls, AT + Vector2(900, 0), fac)
			var m: Array = g.blasts._hull(s)
			var want: Vector2 = g.vworld.layer.size_of(str(m[0])) * float(m[1]) * 0.5
			var h: Vector2 = df.half(s)
			if h.distance_to(want) > 0.5 or h.x < h.y * 0.7:
				worst = "%s %s %s, drawn %s" % [fac, cls, h, want]
			g.S.worlds[wi].warships.erase(s)
	ok(worst == "", "every warship can be hit over the hull it is drawn with %s" % worst)
	# a real round, through the bow of a destroyer and past its bow
	for past in [false, true]:
		var s := _foe("destroyer", AT + Vector2(900, 0))
		df.clear()
		var had := float(s.sh) + float(s.hp)
		var x: float = df.half(s).x * (1.1 if past else 0.85)
		df.spawn(s.p + Vector2(x, -120), Vector2(0, 1100), 0.4, 5.0, 0, "you", 0)
		for i in range(20):
			df.step_bolts(wi, g.S.worlds[wi].warships, 1.0 / 60.0)
		var lost := had - float(s.sh) - float(s.hp)
		ok(lost <= 0.0 if past else lost > 0.0, "a round %s a destroyer (lost %.1f)" % ["past the bow misses" if past else "through the bow hits", lost])
		g.S.worlds[wi].warships.erase(s)
	var e := _foe("cruiser", AT + Vector2(900, 0))
	ok(df.engine_hit(e, df.skin(e, e.p + Vector2(-400, 0), e.p)) and not df.engine_hit(e, df.skin(e, e.p + Vector2(0, -400), e.p)), "from astern a round finds the engines, from the side it does not")
	g.S.worlds[wi].warships.erase(e)

func _own_hull():
	var df = g.dogfight
	var was := int(g.S.hull_id)
	var small := Vector2.ZERO
	var big := Vector2.ZERO
	for i in range(g.db.data.HULLS.size()):
		g.S.hull_id = i
		df.now.clear()
		var h: Vector2 = df.my_half()
		var drawn: Vector2 = g.vworld.layer.size_of(g.vworld.hull_name()) * g.vworld.hull_scale() * 0.5
		if h.x > drawn.x or h.y > maxf(13.0, drawn.y) or h.y < 13.0:
			ok(false, "%s: hit area %s, drawn %s" % [g.db.hull(i).name, h, drawn])
		if str(g.db.hull(i).key) == "skiff": small = h
		if str(g.db.hull(i).key) == "worldbreaker": big = h
	ok(small.x > 0.0 and big.x > small.x * 5.0, "a Worldbreaker is a far bigger target than a Skiff (%s, %s)" % [big, small])
	g.S.hull_id = was
	df.now.clear()

func _hull_contact():
	var df = g.dogfight
	g.S.player = AT
	g.S.velocity = Vector2.ZERO
	var s := _foe("destroyer", AT + Vector2(900, 0))
	var h: Vector2 = df.half(s)
	var own: float = g.ship.solid_r()
	var bow: Vector2 = s.p + Vector2(h.x - 4.0, 0)
	ok(g.ship.collide(bow).distance_to(s.p) >= h.x + own - 1.0, "you can't fly through a destroyer's bow")
	var side: Vector2 = s.p + Vector2(0, h.y + own + 2.0)
	ok(g.ship.collide(side) == side, "but you can pass close along its side")
	g.S.worlds[int(g.S.current)].warships.erase(s)
	ok(own >= g.ship.SHIP_R and own <= g.ship.SOLID_MAX, "your own hull keeps rocks off (%.0f)" % own)

func test_foot_hits():
	var plain := {"p": Vector2.ZERO, "face": 0.0}
	ok(Shape.on_line(Shape.foe(plain), Vector2(-40, 9), Vector2(40, 9)) and not Shape.on_line(Shape.foe(plain), Vector2(-40, 11), Vector2(40, 11)), "a person is hit as before")
	ok(is_equal_approx(Shape.girth(plain, Vector2(50, 0)), Shape.BODY), "and reached as before")
	ok(is_equal_approx(Shape.girth({"p": Vector2.ZERO, "face": 0.0, "bot": "breaker", "r": 26.0}, Vector2(50, 0)), 26.0), "a boss keeps the size its fight gives it")
	var bike := {"p": Vector2.ZERO, "face": 0.0, "wr": "bike"}
	ok(Shape.on_line(Shape.foe(bike), Vector2(30, -40), Vector2(30, 40)) and not Shape.on_line(Shape.foe(bike), Vector2(-60, 16), Vector2(60, 16)), "a raider bike is hit along its whole length, not beside it")
	var kinds := {}
	for sc in ["foe_robots", "foe_wreckers", "foe_company", "brood"]:
		kinds.merge(load("res://src/onfoot/%s.gd" % sc).KINDS)
	ok(Shape.FOOT.keys().all(func(k): return kinds.has(k)), "every shape belongs to an enemy")
	var spec: Dictionary = load("res://src/planets/wildlife.gd").SPEC
	ok(Shape.WILD.keys().all(func(k): return spec.has(k)), "and every animal's to an animal")
	# a real round at a Breaker's arm, where a person would not be
	if g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.ensure_mode()
	g.scenes.enter("derelict", {"mission": {"id": "gtest", "type": "clear", "illegal": false, "foe": "machine", "tier": 3, "seed": 11, "name": "Test", "site": "Test", "wi": int(g.S.current), "reward": 1000.0}})
	var room = g.scenes.mode_node
	var e: Dictionary = room.enemies[0]
	for arm in [false, true]:
		e.erase("bot")
		if arm:
			e.bot = "breaker"
		e.face = 0.0
		e.p = room.player.p + Vector2(30, 0)
		room.enemies = [e]
		var had := float(e.hp)
		room.bullets = [{"p": e.p + Vector2(-12, 22), "v": Vector2(600, 0), "dmg": 1.0, "player": true, "life": 0.5, "col": Color.WHITE}]
		room.step_bullets(1.0 / 30.0)
		ok((float(e.hp) < had) == arm, "a round 22 to one side %s" % ("hits a Breaker" if arm else "misses a person"))
	g.scenes.exit({})
