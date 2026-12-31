extends RefCounted
## Sneaking on foot (onfoot/wits.gd, onfoot/lug.gd): being noticed takes a
## moment, a fight they lose you in turns into a search, bodies are found or
## hidden, missing people are asked for, and a can draws them off.
## dev: -- --smoke --group=sneak

const STEP := 1.0 / 60.0

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_sneak_notice, test_sneak_light, test_sneak_lose, test_sneak_body, test_sneak_radio, test_sneak_can, test_sneak_places]

func ok(c: bool, what: String):
	t.ok(c, what)

func _site(ty := "clear", foe := "rust", tier := 2, sd := 7):
	g.S.current = g.db.capital_planet(1)
	g.settings[g.devmode.KEY] = false
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.ground.ensure_mode()
	g.scenes.enter("derelict", {"mission": {"id": "gtest", "type": ty, "illegal": false, "foe": foe, "tier": tier, "seed": sd, "name": "Test", "site": "Test", "wi": int(g.S.current), "reward": 1000.0}})
	var r = g.scenes.mode_node
	r.t = 10.0
	return r

## The scene with n plain ones left, in the biggest room, you out of the way.
func _few(r, n: int) -> Array:
	var best := 0
	for i in range(r.rooms.size()):
		if r.rooms[i].get_area() > r.rooms[best].get_area():
			best = i
	var c: Vector2 = r.room_centre(best)
	var l: Array = r.enemies.filter(func(e): return str(e.role) == "" and not e.boss and not e.has("dog") and str(e.get("wr", "")) == "" and str(e.get("co", "")) == "").slice(0, n)
	while l.size() < n:
		var e: Dictionary = l[0].duplicate(true)
		e.n = 90 + l.size()
		l.append(e)
	r.enemies = l
	r.life = null
	r.sec = {}
	r.covers.clear()
	r.solids.clear()
	r.allies.clear()
	for i in range(n):
		var e: Dictionary = l[i]
		e.merge({"p": r.clear_spot(c + Vector2(0, 30.0 * i)), "state": "patrol", "wait": 999.0, "room": best, "hp": 60.0, "role": "", "face": 0.0}, true)
		e.to = e.p
		e.erase("life")
		r.company.kind(e)
		r.wreckers.kind(e)
	r.player.p = r.clear_spot(c + Vector2(110, 0))
	r.player.moving = false
	return l

func _run(r, secs: float, until := Callable()) -> float:
	var u := 0.0
	while u < secs:
		r.t += STEP
		for e in r.enemies:
			if not e.dead:
				r.step_enemy(e, STEP)
		r.step_nades(STEP)
		r.tactics.step(STEP)
		r.lug.step(STEP)
		r.wits.step(STEP)
		r.player.hp = 100.0
		u += STEP
		if until.is_valid() and until.call():
			return u
	return u

func test_sneak_notice():
	var r = _site()
	var e: Dictionary = _few(r, 1)[0]
	var c: Vector2 = e.p
	var full := _run(r, 6.0, func(): return str(e.state) == "fight")
	ok(full > 0.2 and full < 2.0, "in front of them it takes a moment to be sure of you (%.2f s)" % full)
	e = _few(r, 1)[0]
	e.face = PI
	r.player.p = c + Vector2(80, 0)
	_run(r, 3.0)
	ok(str(e.state) == "patrol" and float(e.notice) <= 0.0, "with their back to you they don't see you standing there")
	r.player.p = e.p + Vector2(30, 0)
	ok(r.lug.mark() != null and is_same(r.lug.mark(), e), "and you can take them down")
	ok(r.melee() and e.dead, "which the strike key does at once")
	ok(r.wits.bodies.size() == 1, "and there is a body to deal with")

func test_sneak_light():
	var r = _site()
	var e: Dictionary = _few(r, 1)[0]
	r.dark.on = false
	r.lmap = r.InteriorLight.Map.new(Rect2(-40, -60, 4000, 4000), 40.0)      # not a lamp anywhere
	r.SiteDark.step(r, STEP)
	ok(r.wits.in_dark(), "lights out, your own off: you are in the dark")
	ok(r.wits.torch(e) and r.wits.lights_up(e, e.p + Vector2(110, 0)), "their torch reaches you in front of them")
	ok(not r.wits.lights_up(e, e.p + Vector2(0, 110)) and not r.wits.lights_up(e, e.p - Vector2(110, 0)), "not beside or behind them")
	r.covers.append(Rect2(e.p + Vector2(60, -30), Vector2(20, 60)))
	ok(not r.wits.lights_up(e, e.p + Vector2(110, 0)), "nor behind a crate")
	r.covers.clear()
	var tg := {"p": e.p + Vector2(110, 0), "ally": null}
	var took := []
	for lit in [false, true]:
		r.wits.beam = lit
		e.notice = 0.0
		r.wits.sure(e, tg, 0.05)
		took.append(float(e.notice))
	ok(took[1] > took[0] * 5.0, "a torch on you gives you away far sooner than the dark does")
	r.SiteDark.step(r, STEP)
	ok(float(r.dark.sight) == 1.0, "and then all of them can see you from afar")

func test_sneak_lose():
	var r = _site()
	var l := _few(r, 3)
	var c: Vector2 = l[0].p
	for e in l:
		e.state = "fight"
	_run(r, 0.5)
	r.player.p = Vector2(-4000, -4000)
	var secs := _run(r, 20.0, func(): return l.all(func(e): return str(e.state) == "patrol"))
	ok(secs > 4.0 and secs < 14.0, "out of sight for a while, the fight ends (%.1f s)" % secs)
	ok(l.any(func(e): return e.has("search")), "and they search")
	ok(r.wits.last.distance_to(c) < 260.0, "round where they last saw you, not where you are")
	_run(r, 60.0)
	ok(l.all(func(e): return not e.has("search") and str(e.state) == "patrol"), "then they give up")
	ok(l.all(func(e): return e.get("wary", false)), "and stay wary")
	l = _few(r, 2)
	r.alarm = true
	_run(r, 0.2)
	r.player.p = Vector2(-4000, -4000)
	_run(r, 12.0)
	ok(l.all(func(e): return str(e.state) == "fight"), "with the alarm ringing nobody gives up")
	r.alarm = false

func test_sneak_body():
	var r = _site()
	var l := _few(r, 4)
	var c: Vector2 = l[0].p
	r.player.p = Vector2(-4000, -4000)
	r.hurt_enemy(l[1], 999.0, c, true)
	var b: Dictionary = r.wits.bodies[0]
	b.f.p = l[0].p + Vector2(60, 0)
	r.wits._look_for_bodies()
	ok(bool(b.found) and l[0].has("search"), "a body in plain sight is found")
	_run(r, 2.5)
	ok(l.filter(func(e): return not e.dead and e.has("search")).size() >= 3, "and that brings two more")
	r = _site()
	l = _few(r, 2)
	r.hurt_enemy(l[1], 999.0, c, true)
	r.drops.clear()
	b = r.wits.bodies[0]
	r.player.p = r.clear_spot(b.f.p + Vector2(18, 0))
	r.props.append(["vx_int_locker", r.player.p + Vector2(20, 0), 0.0, 0, 0.0, 0.0])
	l[0].p = r.player.p + Vector2(2000, 0)
	ok(r.lug.near() and str(r.near.do) == "take", "you can pick up a body")
	r.lug.use(r.near)
	ok(r.lug.on() and r.pace_mult() < 0.7 and r.player_pose() == "idle", "you go slowly with it, both hands busy")
	ok(r.lug.near() and str(r.near.do) == "hide", "beside a locker you can hide it")
	r.lug.use(r.near)
	ok(bool(b.hidden) and not r.lug.on() and r.acts.fallen.all(func(f): return not is_same(f, b.f)), "and then it is gone")
	l[0].p = b.f.p - Vector2(40, 0)
	r.wits._look_for_bodies()
	ok(not bool(b.found), "nobody finds it in there")

func test_sneak_radio():
	var r = _site()
	var l := _few(r, 4)
	r.player.p = Vector2(-4000, -4000)
	r.hurt_enemy(l[3], 999.0, l[3].p, true)
	var b: Dictionary = r.wits.bodies[0]
	b.heard = false
	b.hidden = true
	var secs := _run(r, 60.0, func(): return not r.wits.asking.is_empty())
	ok(secs > 25.0 and secs < 40.0, "somebody who doesn't answer is asked for (%.0f s)" % secs)
	_run(r, 6.0)
	ok(l.filter(func(e): return not e.dead and e.has("search")).size() == 2, "and two go to look at the post")

func test_sneak_can():
	var r = _site()
	var l := _few(r, 3)
	r.player.p = Vector2(-4000, -4000)
	ok(r.wits.sneaking() == false, "nobody near, nothing to lure")
	var at: Vector2 = r.clear_spot(l[0].p + Vector2(90, 0))
	r.throw_nade(l[0].p + Vector2(60, 0), at, true, "can")
	_run(r, 1.2)
	ok(l.filter(func(e): return e.has("look")).size() == 2, "a can that lands brings two of them")
	ok(l.all(func(e): return str(e.state) == "patrol" and float(e.hp) == 60.0) and r.blasts.is_empty(), "and nothing worse happens")
	_run(r, 30.0)
	ok(l.all(func(e): return not e.has("look")), "they find nothing and go back")
	ok(g.boosts.nades("can") > 0 and g.boosts.nade_name("can") == "Empty can", "there is always another one")

## They really can walk to where they look, in real places.
func test_sneak_places():
	for q in [["core", "guard", 3, 5], ["raid", "bandit", 2, 9], ["bounty", "bandit", 2, 4]]:
		var r = _site(q[0], q[1], q[2], q[3])
		if r.life != null:
			r.life.blind = true
		var l: Array = r.enemies.filter(func(e): return r.wits.can_lose(e))
		ok(not l.is_empty(), "%s has people who can lose you" % q[0])
		var p: Vector2 = l[0].p
		r.player.p = Vector2(-4000, -4000)
		for e in l:
			e.state = "fight"
		r.wits.gave_away(p)
		for e in l:
			e.wit = "fight"
		_run(r, 18.0)
		var still: Array = l.filter(func(e): return not e.dead and str(e.state) == "fight")
		ok(still.is_empty(), "%s: all of them let go (%d still at it)" % [q[0], still.size()])
		_run(r, 32.0)
		ok(l.all(func(e): return e.dead or not e.has("search")), "%s: and every search ends" % q[0])
		var off: Array = r.enemies.filter(func(e): return not e.dead and str(e.role) != "drone" and not r.floor_at(e.p))
		ok(off.is_empty(), "%s: nobody walked off the floor" % q[0])
