extends RefCounted
## Vaulting and snapping to cover (onfoot/vault.gd, onfoot/tuck.gd).

const Furnish := preload("res://src/stations/site_furnish.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_vault, test_no_way_round, test_tuck, test_low_sites, test_out_there, test_sorting_hall, test_tramway, test_trench_line, test_office_floor, test_big_places, test_ground_rows, test_yard_door, test_weights, test_ways_out, test_freight_decks]

func ok(c: bool, m: String):
	t.ok(c, m)

func _board(kind: String, seed_n: int):
	var gr = g.ground
	gr.st().active = {}
	var m: Dictionary = gr.make_offer(false)
	for k in ["run", "named", "mtwist"]:
		m.erase(k)
	m.merge({"type": kind, "foe": "guard", "tier": 2, "seed": seed_n, "wi": int(g.S.current)}, true)
	gr.st().active = m
	ok(gr.board(), "board a %s site" % kind)
	var room = g.scenes.mode_node
	for e in room.enemies:
		e.p = Vector2(-900, -900)
		e.stagger = 99.0
	return room

func _leave():
	g.scenes.exit()

## Bare floor all to itself: a square room far from everything.
func _bare(room) -> Vector2:
	var at := Vector2i(4, 4)
	room.solids.clear()
	room.covers.clear()
	room.props.clear()
	room.tiles.clear()
	for y in range(20):
		for x in range(20):
			room.tiles[at + Vector2i(x, y)] = 1
	return (Vector2(at) + Vector2(10, 10)) * room.T

func _put(room, model: String, p: Vector2, sz: Vector2):
	room.props.append([model, p, 0.0, room.RUST_SLOT, 0.0, p.y])
	room.covers.append(Rect2(p - sz * 0.5, sz))

## The first site of that kind, from seed_n on, that `has` what is looked for.
func _find(kind: String, seed_n: int, has: Callable):
	for k in range(6):
		var room = _board(kind, seed_n + k * 13)
		if has.call(room):
			return room
		_leave()
	ok(false, "no %s site has it" % kind)
	return null

func test_vault():
	var room = _board("vault", 77)
	var mid := _bare(room)
	var v = room.vaults
	_put(room, "vx_int_low_facility_0", mid, Vector2(36, 15))
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(1, 1).normalized()]:
		var from: Vector2 = mid - d * 40.0
		room.player.p = from
		v.no.clear()
		var o: Dictionary = v.ahead(from, d, 40.0)
		ok(not o.is_empty(), "over it going %s" % d)
		if o.is_empty():
			continue
		ok(not room.blocked(o.to, 7.0) and (o.to - mid).dot(d) > 0.0, "and down on the far side")
	# the slide key right in front of it, then what you can't do on the way
	room.player.p = mid + Vector2(0, 24)
	v.no.clear()
	ok(v.press(Vector2.UP) and v.going(), "the slide key takes you over")
	room.player.ammo = 5
	room.player.cool = 0.0
	ok(not room.fire(), "no shots with a hand on it")
	var hp: float = float(room.player.hp) + float(room.player.shield)
	room.hurt_player(10.0, mid - Vector2(0, 200))
	ok(float(room.player.hp) + float(room.player.shield) < hp, "and it is no dodge")
	var high := 0.0
	var over := true
	var n := 0
	while v.going() and n < 100:
		room.player.p = v.move(0.02)
		if v.going() and room.covers[0].grow(-4.0).has_point(room.player.p):
			var j: Dictionary = v.joints()
			var hips: float = v.lift() + float(j.hip.z) * 0.75
			over = over and hips > v.top and v.lift() + minf(j.fl.z, j.fr.z) * 0.75 > v.top - 3.0
			high = maxf(high, hips)
		n += 1
	ok(over and high < v.top + 5.0, "hips and boots just clear the top (hips %.1f over %.1f)" % [high, v.top])
	ok(n * 0.02 <= v.T_MAX + 0.03 and room.player.p.y < mid.y and not room.blocked(room.player.p, 7.0), "down in %.2f s" % (n * 0.02))
	# sprinting into it, and walking into it
	room.player.p = mid + Vector2(0, 14)
	room.player.sprint = false
	ok(not v.run(Vector2.UP), "a walk stops at it")
	room.player.sprint = true
	ok(v.run(Vector2.UP), "a sprint goes over")
	v.u = -1.0
	room.player.roll_cd = 0.0
	# what is too high, too deep, or has something behind it
	for c in [["vx_int_cover_cases", Vector2(26, 20), "a stack of cases is too high"], ["vx_int_low_facility_0", Vector2(36, 80), "too deep"], ["", Vector2(36, 15), "a gate is no crate"]]:
		room.covers.clear()
		room.props.clear()
		if c[0] == "":
			room.covers.append(Rect2(mid - c[1] * 0.5, c[1]))
		else:
			_put(room, c[0], mid, c[1])
		v.no.clear()
		ok(v.ahead(mid + Vector2(0, c[1].y * 0.5 + 8.0), Vector2.UP, 26.0).is_empty(), c[2])
	room.covers.clear()
	_put(room, "vx_int_low_facility_0", mid, Vector2(36, 15))
	room.solids.append(Rect2(mid + Vector2(-30, -24), Vector2(60, 12)))
	v.no.clear()
	ok(v.ahead(mid + Vector2(0, 16), Vector2.UP, 26.0).is_empty(), "no room to land")
	_leave()

## A vault never gets you anywhere you couldn't walk.
func test_no_way_round():
	var room = _board("vault", 77)
	var mid := _bare(room)
	var v = room.vaults
	var wall := Rect2(Vector2(room.T * 3, mid.y - 7.5), Vector2(room.T * 22, 15))
	_put(room, "vx_int_low_facility_0", wall.get_center(), wall.size)
	ok(v.ahead(mid + Vector2(0, 16), Vector2.UP, 26.0).is_empty(), "shut off by it: no vault")
	room.covers[0].size.x -= room.T * 4
	v.no.clear()
	room.props[0][1] = room.covers[0].get_center()
	ok(not v.ahead(mid + Vector2(0, 16), Vector2.UP, 26.0).is_empty(), "with a way round there is one")
	_leave()

## The ways out of the three prisons: something to vault on each, never a wall.
func test_ways_out():
	var probe = preload("res://src/tests/moves_probe.gd").new(g, t)
	for l in [["prison_shafts", 5], ["surface", 9], ["mine_drift", 8], ["mine_ride", 3], ["larder_gullet", 7], ["larder_split", 4]]:
		probe._escape(g, l[0])
		var sc = g.scenes.mode_node
		ok(g.scenes.mode == l[0], "out by the %s" % l[0])
		var n: int = probe.low_things(sc).size()
		ok(n >= int(l[1]), "%s: %d things to vault" % [l[0], n])
		if l[0] == "surface":
			# down behind a block, the tower's light can't find you
			var r: Rect2 = probe.low_things(sc)[0]
			var e: Dictionary = sc.street.job.eyes[0]
			var up: bool = float((e.p as Vector2).y) < r.position.y
			sc.player.p = r.get_center() + Vector2(0, r.size.y * 0.5 + 9.0) * (1.0 if up else -1.0)
			ok(sc.tuck.catch(sc.player.p, Vector2.UP if up else Vector2.DOWN) and sc.tuck.low, "a slide ends tucked in behind it")
			ok(sc.tuck.hides(sc.player.p + Vector2(20, -200.0 if up else 200.0)) and not sc.tuck.hides(sc.player.p + Vector2(0, 200.0 if up else -200.0)), "hidden from the far side, not from behind")
		if l[0] == "prison_shafts":
			sc.player.p = sc.hatch + Vector2(0, -20)
			sc.player.roll = 0.3
			sc.step_site(0.02)
			ok(g.scenes.mode == "surface", "a slide takes the grille with it")
		g.law.release(false)
		if g.scenes.in_mode():
			g.scenes.exit({})

## The old freight line's dead stations: doors to kick in, cover in every hall.
func test_freight_decks():
	var probe = preload("res://src/tests/moves_probe.gd").new(g, t)
	for k in ["line_works", "line_trade", "line_gate"]:
		g.devmode.jump.go({"cat": "story", "key": k + ":0", "tier": 2, "kit": "late"})
		var sc = g.scenes.mode_node
		ok(sc != null and sc.mission.has("deck"), "aboard %s" % k)
		if sc == null:
			continue
		var n: int = probe.low_things(sc).size()
		var open: int = sc.tiles.keys().filter(func(q): return not sc.solids.any(func(r): return (r as Rect2).has_point((Vector2(q) + Vector2(0.5, 0.5)) * sc.T))).size()
		ok(100.0 * n / open >= 1.0, "%s: %d low things on %d tiles clear of machines" % [k, n, open])
		ok(sc.doorways.list.size() >= 3, "%d doors to kick in" % sc.doorways.list.size())
		g.scenes.exit({})

func test_tuck():
	var room = _board("vault", 77)
	var mid := _bare(room)
	var k = room.tuck
	_put(room, "vx_int_low_facility_0", mid, Vector2(36, 15))
	room.player.since_hit = 0.0
	room.player.last_shot = -99.0
	room.player.aim = false
	room.player.p = mid + Vector2(0, 40)
	room.aim = Vector2.UP
	room.rolls.begin(Vector2.UP)
	var n := 0
	while not k.on and n < 60:
		room.player.roll_cd = maxf(0.0, float(room.player.roll_cd) - 0.02)
		room.player.p = room.rolls.move(room.player.p, 0.02)
		n += 1
	ok(k.on and k.low and k.n == Vector2.UP, "a slide into it tucks you in behind")
	ok(not room.rolls.busy(), "and is over")
	var shot := func(from: Vector2) -> Dictionary: return {"p": from, "v": (room.player.p - from).normalized() * 900.0, "player": false, "col": Color.WHITE, "dmg": 10.0}
	ok(k.stops(shot.call(room.player.p + Vector2(10, -20)), room.player.p), "it stops a shot from the far side")
	ok(not k.stops(shot.call(room.player.p + Vector2(20, 2)), room.player.p), "not one from the flank")
	room.player.aim = true
	for i in range(20):
		room.player.p = k.move(room.player.p, Vector2.ZERO, 0.02)
	ok(k.out == 1.0 and not k.stops(shot.call(room.player.p + Vector2(10, -20)), room.player.p), "up to shoot, you can be hit")
	room.player.aim = false
	for i in range(20):
		room.player.p = k.move(room.player.p, Vector2.ZERO, 0.02)
	ok(k.out == 0.0 and k.on, "and down again")
	for i in range(200):
		room.player.p = k.move(room.player.p, Vector2.RIGHT, 0.02)
	ok(k.on and room.player.p.x > mid.x + 8.0 and room.player.p.x < mid.x + 26.0, "along it, and no further than its end")
	for i in range(12):
		room.player.p = k.move(room.player.p, Vector2.DOWN, 0.02)
	ok(not k.on, "the stick away from it gets you up")
	# a wall, by its corner
	room.covers.clear()
	room.solids.append(Rect2(mid + Vector2(-80, -8), Vector2(100, 16)))
	room.player.p = room.move(mid + Vector2(10, 18), Vector2.ZERO, 7.0)
	ok(k.catch(room.player.p, Vector2.UP) and not k.low, "a wall")
	room.player.aim = true
	room.aim = Vector2(0.3, -1).normalized()
	var home: Vector2 = k.home
	for i in range(30):
		room.player.p = k.move(room.player.p, Vector2.ZERO, 0.02)
	ok(room.player.p.x > home.x + 8.0 and room.los(room.player.p, room.player.p + Vector2(0, -80)), "aiming steps you out round its corner")
	room.player.aim = false
	for i in range(30):
		room.player.p = k.move(room.player.p, Vector2.ZERO, 0.02)
	ok(room.player.p.distance_to(home) < 1.0, "and back")
	room.player.ammo = 0
	room.reload()
	room.player.reload = float(room.stats().reload) * 0.5
	ok(room.loader.shows() and room.acts.pose().begins_with("act:load") and not room.acts.joints(room.acts.pose()).is_empty(), "a magazine goes in while you are down (%s)" % room.acts.pose())
	room.player.reload = 0.0
	k.leave()
	for e in room.enemies:
		e.dead = true
	room.player.since_hit = 99.0
	ok(not k.catch(home, Vector2.UP), "nobody about: a slide is only a slide")
	_leave()

## The kinds of site with low things (site_furnish.gd LOW_IN) have enough in it, and every one can be gone over from
## some side and never cuts a room off.
func test_low_sites():
	for kind in ["raid", "vault", "bounty", "clear", "defend"]:
		var room = _board(kind, 4242)
		var lows: Array = room.covers.filter(func(r): return room.vaults.tall(r) >= 4.0 and room.vaults.tall(r) <= room.vaults.HIGH)
		lows = lows.filter(func(r): return not room.rides.tracks.any(func(t): return r.grow(20.0).intersects(Rect2(t.x0, t.y - 1.0, t.x1 - t.x0, 2.0))))   # carts and their stops: test_tramway
		var can := 0
		for q in lows:
			room.vaults.no.clear()
			for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				var o: Dictionary = room.vaults.ahead((q as Rect2).get_center() - d * 30.0, d, 34.0)
				if not o.is_empty():
					can += 1
					break
		ok(lows.size() >= 6, "%s: %d low things" % [kind, lows.size()])
		ok(can >= lows.size() * 0.8, "%s: %d of them to vault" % [kind, can])
		for i in range(room.rooms.size()):
			ok(not room.foot_path(room.exit_p, room.clear_spot(room.room_centre(i))).is_empty(), "%s: a way to room %d" % [kind, i])
		_leave()

## Light, medium and heavy (heft.gd) go over it and hide each their own way, in
## the same time and no higher.
func test_weights():
	var Heft = load("res://src/onfoot/heft.gd")
	var Rig = load("res://src/onfoot/rig.gd")
	var Tuck = load("res://src/onfoot/tuck.gd")
	var room = _board("vault", 4242)
	var x = room.vaults
	var hips := {}
	var tips := {}
	var jump := 0.0
	x.from = Vector2.ZERO
	x.to = Vector2(43, 0)
	x.dir = Vector2.RIGHT
	x.top = 11.0
	x.in_u = 0.2
	x.out_u = 0.85
	x.dur = 0.3
	x.before = {}
	for w in Heft.KINDS:
		room.rolls.motion.heft = Heft.KINDS[w]
		var was := {}
		for i in range(19):                      # as many frames as it lasts
			x.u = i / 18.0
			room.player.p = x.from.lerp(x.to, x.u)
			room.player.face = 0.0
			var q: Dictionary = x.joints()
			if i == 9:
				hips[w] = q.hip
				tips[w] = q.tip
			var j: Dictionary = Rig.joints(q)
			for k in j:
				if was.has(k):
					jump = maxf(jump, (j[k][1] as Vector3).distance_to(was[k][1]))
			was = j
	x.u = -1.0
	ok(hips.light == hips.medium and hips.heavy == hips.medium, "your hips clear it by the same in any armour")
	ok(tips.light > tips.medium and tips.medium > tips.heavy, "light lies out over it, heavy stays upright")
	ok(jump < 10.0, "without a jump (%.1f)" % jump)
	var l: Dictionary = Tuck.heavy(Tuck.DOWN.duplicate(), Heft.KINDS.light, true, 0.0, 0.0)
	var h: Dictionary = Tuck.heavy(Tuck.DOWN.duplicate(), Heft.KINDS.heavy, true, 0.0, 0.0)
	ok(h.fr.y - h.fl.y > l.fr.y - l.fl.y + 2.0 and h.clean < l.clean, "in cover heavy squats wide with a straight back")
	_leave()

# ------------------------------------------- rooms built round going over things

func test_sorting_hall():
	var plans = load("res://src/stations/work_plans.gd")
	plans.only = "works"
	var room = _board("vault", 88)
	plans.only = ""
	var r = room.rides
	ok(r.belts.size() >= 2, "two lines (%d belts)" % r.belts.size())
	var b: Dictionary = r.belts[0]
	var x0: float = b.riders[1].rect.position.x
	r.step(0.5)
	ok(b.riders[1].rect.position.x > x0 and room.solids.has(b.riders[1].rect), "what is on a belt moves, and is what stops a shot")
	r.use({"kind": "belts"})
	x0 = b.riders[1].rect.position.x
	r.step(0.5)
	ok(is_equal_approx(b.riders[1].rect.position.x, x0), "the console stops them")
	# over an empty stretch, between two of them
	var from := Vector2((b.riders[0].rect.get_center().x + b.riders[1].rect.get_center().x) * 0.5, float(b.y) + 34.0)
	room.solids = b.riders.map(func(q): return q.rect)
	room.covers = room.covers.filter(func(q): return r.tall(q) >= 0.0)
	room.props.clear()
	ok(not room.vaults.ahead(from, Vector2.UP, 40.0).is_empty(), "and you go over one")
	_leave()

func test_tramway():
	var room = _find("bounty", 77, func(s): return not s.rides.tracks.is_empty())
	if room == null:
		return
	var r = room.rides
	var tr: Dictionary = r.tracks[0]
	ok(tr.carts.size() >= 2 and tr.carts.all(func(c): return room.covers.has(c.rect)), "carts on the rails, and they are cover")
	ok(is_equal_approx(r.tall(tr.carts[0].rect), 18.8), "one is low enough to go over")
	var x0: float = tr.carts[0].x
	for k in range(120):
		r.step(1.0 / 30.0)
	ok(tr.carts[0].x != x0, "the first one rolls by itself")
	var on_it: Array = (room.solids + room.covers).filter(func(q): return q.intersects(Rect2(tr.x0, tr.y - 7.0, tr.x1 - tr.x0, 14.0)) and not tr.carts.any(func(c): return c.rect == q))
	ok(on_it.is_empty(), "nothing else stands on the rails (%s)" % [on_it])
	# shoved at somebody on the rails
	tr.carts = [tr.carts[1]]
	var c: Dictionary = tr.carts[0]
	c.auto = false
	c.v = 0.0
	c.x = tr.x0
	r._put(room.covers, c, r._at(tr, c.x))
	room.player.p = Vector2(tr.x0 - 30.0, tr.y)
	var e = room.enemies.filter(func(q): return not q.boss and not room.flies(q))[0]
	e.p = Vector2(float(tr.x0) + 70.0, tr.y)
	var hp: float = e.hp
	r.shove(tr, c)
	for k in range(30):
		r.step(1.0 / 30.0)
	ok(r.bowled == 1 and e.hp < hp, "it bowls him over, once")
	for k in range(200):
		r.step(1.0 / 30.0)
	ok(c.v == 0.0 and c.x <= tr.x1 and c.x >= tr.x0, "and stops on its track")
	# tucked in behind the one that rolls you go with it
	c.x = lerpf(tr.x0, tr.x1, 0.3)
	r._put(room.covers, c, r._at(tr, c.x))
	room.solids.clear()
	room.player.p = Vector2(c.x, float(tr.y) + 14.0)
	room.tuck.on = true
	c.v = 40.0
	var was: float = room.player.p.x
	r.step(0.1)
	ok(room.player.p.x > was, "you go along behind it")
	_leave()

func test_trench_line():
	var n := 0
	for k in range(4):
		var room = _board("raid", 40 + k * 17)
		for i in range(room.rooms.size()):
			if room.site_kind(i) != "field":
				continue
			n += 1
			var box := Rect2(Vector2(room.rooms[i].position) * room.T, Vector2(room.rooms[i].size) * room.T)
			var low: Array = room.covers.filter(func(c): return box.encloses(c) and c.size == Furnish.LOW[0])
			ok(low.size() >= 5, "rows of sandbags (%d)" % low.size())
			ok(room.bunker.guns.any(func(q): return is_equal_approx(q.rest, PI * 0.5) and q.name == "Gun nest" and int(q.room) == i), "with a gun at the far end")
			ok(room.path_to(room.exit_p, room.room_centre(room.goal_room)).size() > 1 or not room.bunker.locks.is_empty(), "and the way up is open")
		_leave()
	ok(n >= 3, "nearly every bunker has the ground for it (%d of 4)" % n)

func test_office_floor():
	var room = _find("vault", 77, func(s): return s.glass.panes.size() > 0)
	if room == null:
		return
	var q: Dictionary = room.glass.panes[0]
	var p: Vector2 = q.p
	var desk := Rect2(p - Furnish.DESK * 0.5, Furnish.DESK)
	ok(room.covers.has(desk), "it stands on a desk")
	ok(room.vaults.tall(desk) > room.vaults.HIGH, "nobody goes over glass (%s)" % room.vaults.tall(desk))
	ok(room.glass.stops({"p": p - Vector2(0, 20), "v": Vector2(0, 300)}, p + Vector2(0, 20)), "a pane stops one shot")
	ok(not room.glass.stops({"p": p - Vector2(0, 20), "v": Vector2(0, 300)}, p + Vector2(0, 20)), "and not the next")
	ok(room.vaults.tall(desk) <= room.vaults.HIGH, "then the desk is low enough")
	_leave()

## On a planet things are written down another way (planets/surface.gd props).
func test_out_there():
	g.S.worlds[0].warships = []
	var found := 0
	var can := 0
	for at in ["camp", "crash"]:
		var st = null
		for si in range(g.db.systems.size()):
			for q in g.sites.sites_in_system(si):
				if st == null and str(q.kind) == at and str(q.foe) in ["bandit", "rust", "wrecker"]:
					st = q
		if st == null:
			continue
		var wi: int = g.sites.planet_of(st)
		g.S.current = wi
		g.ground.st().active = {"id": "gv", "type": "clear", "illegal": false, "foe": str(st.foe), "tier": 2, "wi": wi, "reward": 1000, "seed": 900 + wi,
			"site": str(st.name), "site_key": str(st.key), "name": "A test", "desc": "", "boss": "Somebody"}
		g.sites.enter(str(st.key), 0, {})
		var room = g.sites.scene()
		room.set_process(false)
		var v = room.vaults
		found += room.covers.filter(func(c): return v.tall(c) > 0.0).size()
		for c: Rect2 in room.covers:
			v.no.clear()
			for d in [Vector2.RIGHT, Vector2.DOWN]:
				if v.tall(c) <= v.HIGH and not v.ahead(c.get_center() - d * ((c.size.x if d.x > 0.0 else c.size.y) * 0.5 + 12.0), d, 14.0).is_empty():
					can += 1
		# one put down where you stand
		var mid: Vector2 = room.player.p
		room.solids.clear()
		room.covers = [Rect2(mid - Vector2(18, 7.5), Vector2(36, 15))]
		room.props = [["vx_int_low_facility_0", mid, 0.0, 1.0, 0, Vector2(36, 15)]]
		room.player.p = mid + Vector2(0, 24)
		v.no.clear()
		ok(is_equal_approx(v.tall(room.covers[0]), 11.25), "%s: how high it is (%s)" % [at, v.tall(room.covers[0])])
		ok(v.press(Vector2.UP) or v.press(Vector2.DOWN), "%s: over a low crate" % at)
		g.ground.st().active = {}
		g.scenes.exit({})
	ok(found > 0, "cover out there has a height (%d, %d ways over)" % [found, can])

## The big places (stations/big_rows.gd): low things to go over in each, doors
## in the ones indoors, and nothing laid where people stand or work.
func test_big_places():
	var probe = load("res://src/tests/moves_probe.gd").new(g, t)
	for q in [["foot/deep:hulk/riot", 14, true], ["foot/land:rooftop", 16, false], ["place/druglab:works", 9, true], ["war/concord", 7, true], ["war/vharr", 8, false]]:
		t.fresh()
		g.settings[g.devmode.KEY] = true
		g.settings[g.saver.TEST] = true
		probe.enter(g, q[0], 3, 77)
		var s = g.scenes.mode_node
		ok(s != null and s.get("rows") != null, "%s: you're in" % q[0])
		if s == null:
			continue
		var low: Array = probe.low_things(s)
		ok(low.size() >= int(q[1]), "%s: %d low things to go over" % [q[0], low.size()])
		ok(s.doorways.list.is_empty() != bool(q[2]), "%s: %d doors" % [q[0], s.doorways.list.size()])
		var laid: Array = s.rows.map(func(w): return w[0])
		ok(not laid.any(func(w): return s.goals.any(func(o): return (w as Rect2).grow(20.0).has_point(o.p)) or s.enemies.any(func(e): return (w as Rect2).grow(5.0).has_point(e.p))), "%s: none of it in anybody's way" % q[0])
		g.scenes.exit({})
	g.settings[g.devmode.KEY] = false
	g.settings[g.saver.TEST] = false

# ----------------------------------------------- open ground (planets/ground_rows.gd)

const Gen := preload("res://src/planets/surface_gen.gd")
const Rows := preload("res://src/planets/ground_rows.gd")

func _wild(kind: String, plan: String, seed_n: int) -> Dictionary:
	return {"key": "x_" + kind, "kind": kind, "wild": true, "plan": plan, "seed": seed_n, "ore": 5, "body": "x", "planet": "x", "ground": "meadow", "ptype": "temperate", "biome": "temperate", "name": "x"}

## Every kind of place a ground contract is fought in has low things to run to, doors
## where it can, and nobody and nothing is walled in by them.
func test_ground_rows():
	var low := {}
	for k in Rows.LOW:
		for e in Rows.LOW[k]:
			low[e[0]] = true
			var s = g.vox.sprite(e[0]) if g.get("vox") != null else null
			ok(s == null or float(s.depth) * float(s.get("fine", 1.0)) * 1.5 <= 19.0, "%s is low enough to go over" % e[0])
	for q in [["camp", "haulers", 1], ["bunker", "depot", 1], ["cave", "warren", 1], ["ore", "rim", 1], ["crash", "ledge", 1], ["fortress", "", 1], ["fallen", "", 1], ["settlement", "", 0], ["gorge", "", 0]]:
		var m: Dictionary = Gen.generate(_wild(q[0], q[1], 50021))
		var n: int = m.props.filter(func(pr): return low.has(pr[0])).size()
		ok(n >= 8, "%s: %d low things" % [q[0], n])
		ok(m.yards.size() >= int(q[2]), "%s: %d yards" % [q[0], m.yards.size()])
		ok(Gen.wild_plans().lost(m).is_empty(), "%s: everybody can be walked to %s" % [q[0], Gen.wild_plans().lost(m)])
		m.reached = Gen.reach(m, Gen.tile_of(m.spawn))
		var nav = preload("res://src/planets/street_nav.gd").new(m, m.solids + m.covers, [])
		for y in m.yards:
			ok(not nav.route(m.spawn, y["in"][0]).is_empty(), "%s: they know the way in" % q[0])
			ok(not (m.solids + m.covers).any(func(r): return (r as Rect2).has_point(y.door.p)), "%s: nothing stands in the doorway" % q[0])

## A yard on a planet: its door hides who is in there, opens to a push, and a boot stuns them.
func test_yard_door():
	var st = null
	for q in g.sites.all():
		if st == null and str(q.kind) == "bunker" and str(q.get("foe", "")) == "bandit" and Gen.wild_plans().plan_of(q) == "depot":
			st = q
	if st == null:
		return
	var wi: int = g.sites.planet_of(st)
	g.S.worlds[0].warships = []
	g.S.current = wi
	g.ground.st().active = {"id": "gy", "type": "clear", "illegal": false, "foe": "bandit", "tier": 2, "wi": wi, "reward": 1000, "seed": 77,
		"site": str(st.name), "site_key": str(st.key), "name": "A test", "desc": "", "boss": "Somebody"}
	g.sites.enter(str(st.key), 0, {})
	var room = g.sites.scene()
	room.set_process(false)
	var dw = room.doorways
	ok(dw.list.size() >= 1 and dw.list.size() == room.map.yards.size(), "a door for each yard")
	var y: Dictionary = room.map.yards[0]
	var d: Dictionary = dw.list[0]
	var into: Vector2 = (d.n as Vector2) * signf(((y.p as Vector2) - d.p).dot(d.n))
	var out: Vector2 = d.p - into * 40.0
	var minding: Array = room.enemies.filter(func(e): return not e.dead and (y.r as Rect2).has_point(e.p))
	ok(minding.size() >= 1, "somebody minds it")
	ok(not room.los(out, d.p + into * 40.0), "shut, you can't see in")
	var way: Array = room.path_to(y["in"][0], out)
	ok(not way.is_empty() and way.any(func(p): return (p as Vector2).distance_to(d.p) < 40.0), "they come out by the door")
	var e: Dictionary = minding[0]
	for k in ["co", "bot", "wr", "brood", "dog", "life"]:
		e.erase(k)
	e.merge({"p": d.p + into * 50.0, "hp": 500.0, "stagger": 0.0}, true)
	room.player.p = d.p - into * 26.0
	room.aim = into
	room.melee_cd = 0.0
	room.melee()
	for i in range(6):
		dw.step(0.02)
	ok(float(d.burst) >= 0.0 and room.los(out, d.p + into * 40.0), "a boot bursts it")
	ok(float(e.stagger) > 0.5, "and stuns whoever is behind it")
	g.scenes.exit()
