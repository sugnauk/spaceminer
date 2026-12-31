extends RefCounted
## The festivals (stations/festivals.gd): their calendar, the deck they are held
## on at every shape of station, the song, the pollen and the lantern, the
## stalls, the four jobs flown to the end and failed, and what helping brings.

const Fest := preload("res://src/stations/festivals.gd")
const Panel_ := preload("res://src/stations/festival_panel.gd")
const FS := preload("res://src/factions/faction_style.gd")

var t
var g

func _init(tests):
	t = tests
	g = tests.g

func suites() -> Array:
	return [test_calendar, test_ground, test_song, test_pollen, test_lantern_stalls, test_growing, test_fguests, test_ffetch, test_flights, test_farrive, test_story]

func ok(c: bool, what: String):
	t.ok(c, what)

func _setup():
	t.fresh()
	if g.get("scenes") != null and g.scenes.in_mode():
		g.scenes.exit({})
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	for h in [3, 6]:
		if not g.S.hull_owned.has(h):
			g.S.hull_owned.append(h)
	g.S.velocity = Vector2.ZERO
	for w in g.S.worlds:
		w.warships = []

## One is on at this system now, and you are there.
func _hold(kind: String, key := "crossroads") -> int:
	var si: int = g.db.system_by_key(key)
	g.festivals.plan(kind, si, 0.0)
	var wi: int = g.universe.station_planet(si)
	g.S.current = wi
	g.rocks.ensure(wi)
	return wi

func _tick(secs: float):
	g.S.play_time = float(g.S.play_time) + secs
	g.festivals.tick = 0.0
	g.festivals.step(0.1)

func _enter(wi: int):
	var ex = g.exchange
	if ex.node != null:
		ex._unmount()
	var o := {"wi": wi, "label": ex.label(wi).to_upper(), "region": FS.station_key(g, g.db.system_of(wi))}
	ex._swap(ex.hall_scene(o), o)
	return ex.node

## Where you come to that part of the deck: off your lift, or the train.
func _from(room, p: Vector2) -> Vector2:
	return room.stops[room.area_of(room._tiles(p))].p if room.has_method("ride_tube") and not room.stops.is_empty() else room.player.p

func _off():
	g.exchange._unmount()
	g.S.current = 0

func _said(what: String) -> bool:
	return g.comms.said.any(func(l): return str(l).contains(what))

# ----------------------------------------------------------------- calendar

func test_calendar():
	_setup()
	var f = g.festivals
	ok(f.phase() == "" and f.text(0) == "", "nothing is on when you start")
	_tick(0.0)
	g.S.play_time = Fest.FIRST - 10.0
	_tick(1.0)
	ok(f.cur().is_empty(), "nor for the first while")
	_tick(20.0)
	ok(f.phase() == "soon" and str(f.cur().kind) == "song", "then Song Night is announced")
	var si := int(f.cur().si)
	ok(f.fits(si) and f.reach(si) <= Fest.FAR, "at a station you can get to (%s)" % g.db.systems[si].key)
	_tick(1.0)
	ok(f.text(si).contains("Song Night, starts in"), "the map says when: %s" % f.text(si))
	ok(g.news.st().items.any(func(r): return str(r.kind) == "festival"), "and the news says so")
	ok(f.at(si) == "", "it isn't on yet")
	_tick(Fest.NOTICE)
	_tick(1.0)
	ok(f.phase() == "on" and f.at(si) == "song", "it starts when it said")
	_tick(Fest.LAST)
	ok(f.phase() == "" and f.cur().is_empty(), "and is over two station days later")
	_tick(Fest.GAP * 0.5)
	ok(f.cur().is_empty(), "then it is quiet for a while")
	var been := {si: true}
	var kinds: Array = []
	for i in range(3):
		_tick(Fest.GAP + 5.0)
		if f.cur().is_empty():
			break
		kinds.append(str(f.cur().kind))
		been[int(f.cur().si)] = true
		for k in range(3):
			_tick(Fest.NOTICE + Fest.LAST)
			if f.cur().is_empty():
				break
	ok(kinds == ["bloom", "song", "bloom"], "the two take turns (%s)" % str(kinds))
	ok(been.size() >= 2, "and so do the stations (%d of 4)" % been.size())
	ok(not f.fits(g.db.system_by_key("vharr_hive")) and not f.fits(g.db.system_by_key("concord_prime")), "the Swarm holds none, nor the tube station")
	# a place kept for a save
	_hold("bloom")
	var d: Dictionary = g.stores.section(f)
	ok(int(d.cur.si) == g.db.system_by_key("crossroads") and float(d.cur.t1) > float(d.cur.t0), "what is on is in the save")

# ------------------------------------------------------------------- the deck

func test_ground():
	_setup()
	for key in ["crossroads", "kepler", "haven", "free_port", "clan_hold"]:
		for kind in ["song", "bloom"]:
			var wi := _hold(kind, key)
			var room = _enter(wi)
			var f = room.fest
			ok(f != null and f.kind == kind and f.c != Vector2.INF, "%s: %s has its ground" % [key, kind])
			ok(f.stalls.size() >= 3 and f.play.keepers.size() >= 2, "%s: with stalls and people at them (%d, %d)" % [key, f.stalls.size(), f.play.keepers.size()])
			ok(not f.play.host.is_empty(), "%s: a host" % key)
			var p = f.play
			ok(p.near(p.host.p + Vector2(0, 14)) != null and str(p.near(p.host.p + Vector2(0, 14)).fest) == "host", "%s: you can talk to them" % key)
			var way := AStar2D.new()
			way = room.crowd.way(0)[0]
			var a: int = room.crowd.tile_at(0, _from(room, f.c))
			var stops: Array = [p.host.p + Vector2(0, 16), f.c + Vector2(0, 118)]
			for q in p.pads:
				ok(not room.blocked(q.p, 6.0), "%s: nothing stands on the steps" % key)
				stops.append(q.p)
			for q in stops:
				var b: int = room.crowd.tile_at(0, q)
				ok(a >= 0 and b >= 0 and not way.get_id_path(a, b).is_empty(), "%s: and you can walk there" % key)
			if kind == "song":
				ok(p.pads.size() == 5 and p.stand != Vector2.INF, "%s: five steps and a stand of lanterns" % key)
	_off()

func _play(room, secs: float, dt := 0.05):
	for i in range(int(secs / dt)):
		room.fest.play.step(dt)

func test_song():
	_setup()
	var room = _enter(_hold("song"))
	var p = room.fest.play
	var help: int = int(g.festivals.cur().help)
	room.player.p = room.fest.c + Vector2(0, 160)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.get("fest", "")) == "play", "stand by the steps to sing")
	room.interact()
	for n in range(3):
		ok(p.mode == "listen" and p.tune.size() == [3, 4, 5][n], "line %d is %d notes" % [n + 1, [3, 4, 5][n]])
		_play(room, 5.0)
		ok(p.mode == "you", "then it is your turn")
		for i in p.tune.duplicate():
			room.player.p = p.pads[i].p + Vector2(0, 40)
			_play(room, 0.1)
			room.player.p = p.pads[i].p
			_play(room, 0.5)
		ok(p.mode == "pause" and g.festivals.times("song") == n + 1, "walk it back and it counts")
		_play(room, 2.4)
	ok(p.mode == "" and int(g.festivals.cur().help) >= help + 3, "three lines and the song is sung")
	ok(g.orgs.value("oruun") > 0.0, "they think more of you for it")
	p.start()
	_play(room, 5.0)
	var wrong := (int(p.tune[0]) + 1) % 5
	for i in range(3):
		room.player.p = p.pads[wrong].p + Vector2(0, 40)
		_play(room, 0.1)
		room.player.p = p.pads[wrong].p
		_play(room, 0.5)
		if i < 2:
			ok(p.mode == "listen", "a wrong step, and they sing it again")
			_play(room, 5.0)
	ok(p.mode == "", "three and they let you off")
	p.start()
	_play(room, 5.0)
	var first: int = p.tune[0]
	var other := (first + 1) % 5
	room.player.p = p.pads[other].p + Vector2(0, 40)
	_play(room, 0.1)
	room.player.p = p.pads[other].p
	_play(room, 0.2)
	room.player.p = p.pads[other].p + Vector2(0, 40)
	_play(room, 0.2)
	ok(p.mode == "you" and p.i_note == 0, "walking across a step is no wrong note")
	room.player.p = room.fest.c + Vector2(900, 0)
	_play(room, 0.2)
	ok(p.mode == "", "walk off and it stops")
	_off()

func test_pollen():
	_setup()
	var room = _enter(_hold("bloom"))
	var p = room.fest.play
	room.player.p = room.fest.c + Vector2(0, 160)
	room.update_near()
	room.interact()
	for n in range(3):
		ok(p.mode == "bring" and p.motes.size() >= [4, 5, 6][n], "breath %d: %d motes" % [n + 1, p.motes.size()])
		ok(p.motes.all(func(m): return not room.blocked(m.to, 6.0)), "all where you can walk")
		_play(room, 3.5)
		for i in range(12):
			var free: Array = p.motes.filter(func(m): return not m.got)
			if free.is_empty() or p.mode != "bring":
				break
			room.player.p = free[0].p
			_play(room, 0.1)
		ok(p.held_motes() >= [4, 5, 6][n], "they follow you")
		room.player.p = room.fest.c + Vector2(0, 104)
		_play(room, 0.1)
		ok(g.festivals.times("bloom") == n + 1 and room.fest.opened == n + 1, "she opens a stage further")
		_play(room, 2.4)
	ok(p.mode == "", "three breaths")
	p.start()
	room.player.p = room.fest.c + Vector2(0, 330)
	_play(room, 100.0, 0.1)
	ok(p.mode == "", "left lying, it settles and she rests")
	_off()

func test_lantern_stalls():
	_setup()
	var room = _enter(_hold("song"))
	var f = g.festivals
	var p = room.fest.play
	ok(f.times("visit") == 1, "coming counts")
	g.S.credits = 100000.0
	p.use("lantern")
	ok(room.modal != null and room.modal.tab == "wish", "the stand asks what it is for")
	p.let_go(1)
	ok(f.times("lantern") == 1 and p.flown.size() == 7, "one goes up, and others after it")
	p.let_go(1)
	ok(f.times("lantern") == 1, "it counts once")
	for tab in ["work", "stall", "you"]:
		var m = Panel_.new(g, room, "song", tab)
		ok(m.box.get_child_count() > 2, "the %s page builds" % tab)
		m.free()
	var was := float(g.S.credits)
	ok(f.eat("bell_cakes") and str(g.personal.st().fed_key) == "bell_cakes" and float(g.S.credits) < was, "you eat at the stall")
	ok(not f.eat("petal_tart"), "but not what the other one cooks")
	ok(g.decor.buy_lock("fest_bells") == "" and g.decor.buy("fest_bells") and g.decor.owned("fest_bells") == 1, "you buy a rack of bells")
	ok(not g.decor.buy("fest_pot") and not g.decor.buy("fest_tree"), "not the other festival's things, nor what is only given")
	ok(g.decor.place("fest_bells", "test", 2, 2) >= 0, "and it stands in your base like anything else")
	for k in Fest.DECOR:
		ok(ResourceLoader.exists("res://assets/voxel/vx_%s.png" % k), "%s has a model" % k)
	for k in Fest.DISHES.song + Fest.DISHES.bloom:
		ok(ResourceLoader.exists("res://assets/voxel/vx_int_food_%s.png" % k), "%s has a model" % k)
	_off()
	f.cur().t1 = f.now() - 1.0
	ok(g.decor.buy_lock("fest_bells") != "", "when it is over the stalls are gone")
	ok(_enter(g.universe.station_planet(g.db.system_by_key("crossroads"))).fest == null, "and so is all of it")
	_off()

func test_growing():
	_setup()
	_hold("bloom")
	var f = g.festivals
	ok(f.level() == 0 and f.dish_price("petal_tart") > 0.0, "it starts small")
	f.did("visit")
	f.did("bloom")
	f.did("bloom")
	ok(f.level() == 1 and f.dish_price("petal_tart") == 0.0, "with a little help dishes are on the house")
	f.did("bloom")
	ok(f.did("bloom") == 0, "the same help only counts so often")
	f.did("job")
	f.did("job")
	ok(f.level() == 2 and f.piece_price("fest_pot") == Fest.DECOR.fest_pot.price * 0.5, "then the stalls sell at half price")
	ok(not f.prize_waits() and f.did("job", 99) == 0, "work for another year's doesn't count")
	f.did("job")
	f.did("job")
	ok(f.level() == 3 and f.prize_waits(), "and at its biggest they have something for you")
	ok(f.take_prize() and g.decor.owned("fest_bloom") == 1 and not f.take_prize(), "once")
	ok(f.gossip(int(f.cur().si)).size() > Fest.TALK.bloom.size(), "people talk about it, and about you")
	_hold("song")
	for i in range(6):
		f.did("job")
	f.cur().t1 = f.now()
	for i in range(3):
		_tick(1.0)
	ok(g.decor.owned("fest_tree") == 1, "left with the host, it is sent after you")

# --------------------------------------------------------------------- the work

func _take(kind: String, fest := "song") -> Dictionary:
	_hold(fest)
	g.fjobs.clear()
	var l: Array = g.fjobs.offers()
	ok(l.size() == 4 or g.S.contracts.active.size() > 0, "the host has work (%d)" % l.size())
	var o: Dictionary = l.filter(func(x): return str(x.kind) == kind)[0]
	ok(str(g.brief.briefing(o).text) != "" and not g.jobs.target(o).is_empty() and float(o.reward.credits) > 0.0, "%s: words, a place and pay" % kind)
	ok(g.fjobs.take(o) == "" and g.S.contracts.active.has(o), "%s: you can take it" % kind)
	ok(not g.fjobs.offers().any(func(x): return str(x.kind) == kind), "and then it is off the desk")
	g.S.player = (o.site as Vector2) + Vector2(2500, 0)
	_step(0.1)
	ok(o.get("spawned", false) and g.brief.objectives(o).size() >= 2, "%s: it is set up when you are there" % kind)
	return o

func _step(secs: float, dt := 0.1):
	for i in range(maxi(1, int(secs / dt))):
		g.time += dt
		g.jobs.step(int(g.S.current), g.S.player, dt)

func _on(o: Dictionary) -> bool:
	return g.S.contracts.active.has(o)

func _clear(o: Dictionary):
	for s in g.fjobs.ships(o):
		if str(s.fac) == "rust":
			g.S.worlds[int(o.planet)].warships.erase(s)

func test_fguests():
	_setup()
	var o := _take("fguests")
	for sp in o.spots:
		g.S.player = (sp.p as Vector2) + Vector2(60, 0)
		_step(1.0)
		_clear(o)
		_step(4.0)
		_clear(o)
		ok(str(sp.st) == "done", "they climb across")
	_step(0.1)
	ok(o.get("full", false) and str(g.jobs.target(o).label).contains("DOCK"), "then home with them")
	g.S.player = o.home
	_step(3.5)
	ok(not _on(o) and g.festivals.times("job") == 1, "and the festival has its singers")
	o = _take("fguests", "bloom")
	for sp in o.spots:
		g.S.player = sp.p
		_step(1.0)
		_clear(o)
		_step(4.0)
		_clear(o)
	_step(0.1)
	_enter(int(o.planet))
	ok(not _on(o), "docking with them aboard does as well")
	_off()

func test_ffetch():
	_setup()
	var o := _take("ffetch")
	var i := 0
	for sp in o.spots:
		g.S.velocity = Vector2(200, 0) if i == 0 else Vector2(40, 0)
		g.S.player = sp.p
		_step(0.1)
		_clear(o)
		i += 1
	g.S.velocity = Vector2.ZERO
	ok(int(o.got) == int(o.n) and int(o.left) == int(o.n) - 1, "a crate taken too fast is broken (%d of %d whole)" % [int(o.left), int(o.n)])
	var pay := float(o.reward.credits)
	g.S.player = o.home
	_step(3.5)
	ok(not _on(o) and float(o.reward.credits) < pay, "it pays by what is whole")
	o = _take("ffetch", "bloom")
	g.S.velocity = Vector2(300, 0)
	for sp in o.spots:
		g.S.player = sp.p
		_step(0.1)
		_clear(o)
	g.S.velocity = Vector2.ZERO
	ok(not _on(o) and g.festivals.times("job") == 0, "break them all and it is lost")

func test_flights():
	_setup()
	var o := _take("flights")
	g.S.player = o.spots[0].p
	_step(0.1)
	g.S.player = o.spots[1].p
	_step(0.1)
	ok(int(o.got) == 2, "a light at each mark")
	g.S.player = (o.spots[1].p as Vector2) + Vector2(400, 0)
	_step(17.0)
	ok(int(o.got) == 1 and str(o.spots[1].st) == "wait", "dawdle and the last goes out")
	for i in range(1, o.spots.size()):
		g.S.player = o.spots[i].p
		_step(0.1)
	ok(not _on(o) and (g.festivals.cur().bits as Array).size() == int(o.n), "all the way in, and they stay lit")
	var rg: Dictionary = g.rocks.ring(int(o.planet))
	ok(o.spots.all(func(sp): return (sp.p as Vector2).distance_to(rg.c) < float(rg.out) + g.ship.BORDER_MARGIN), "none of them past the border")

func test_farrive():
	_setup()
	var o := _take("farrive")
	ok(g.fjobs.ships(o).size() == int(o.n), "the ships are there")
	var waves := 0
	for i in range(2500):
		if not _on(o):
			break
		g.S.player = o.get("mid", o.site)
		_step(0.1)
		waves = maxi(waves, int(o.wave))
		_clear(o)
	ok(not _on(o) and int(o.got) == int(o.n) and waves == int(o.waves), "they all get in, past the pirates (%d of %d, %d waves)" % [int(o.got), int(o.n), waves])
	o = _take("farrive", "bloom")
	ok(g.fjobs.ships(o).all(func(s): return str(s.model) == "vx_thessil_boat"), "the growers come in their own")
	for s in g.fjobs.ships(o):
		g.S.worlds[int(o.planet)].warships.erase(s)
	_step(0.2)
	ok(not _on(o), "and it is lost with them")

func test_story():
	_setup()
	var f = g.festivals
	ok(f.story_line("song") == "" and not f.gold(), "before their stories the hosts say nothing of them")
	var seen := {}
	for k in Fest.STORY.song:
		g.story.st().flags[k] = true
		seen[f.story_line("song")] = true
		g.story.st().flags.erase(k)
	ok(seen.size() == 3 and not seen.has(""), "each last line you may have written has its own answer")
	g.story.st().flags["bloom_pink"] = true
	var pink: String = f.story_line("bloom")
	g.story.st().flags.erase("bloom_pink")
	g.story.st().flags["bloom_gold"] = true
	ok(f.story_line("bloom") != pink and f.gold(), "the shoot you brought home turns her gold")
	ok(_enter(_hold("bloom")).fest.gold, "on the deck too")
	_off()
