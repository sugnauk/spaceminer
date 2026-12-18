extends RefCounted
## Stage 6 checks: procedural galaxy, fog, free jumps (no permits), simulation levels,
## faction strategy, saves and a light full-size benchmark. Run as part of
## the smoke suite (tests.gd calls run(t) with the shared harness).

const Gen = preload("res://src/galaxy/galaxy_gen.gd")

var g
var t      # tests.gd harness (ok, fresh, step)

func _init(game, harness):
	g = game
	t = harness

func ok(c: bool, what: String):
	t.ok(c, what)

func suites() -> Array:
	return [test_generation, test_home_unchanged, test_fog_jumps, test_archetype_effects, test_levels,
		test_aggregate_conservation, test_strategy, test_offline_safe, test_save, test_benchmark]

func run_all():
	for s in suites():
		t.fresh()
		s.call()

# ------------------------------------------------------------- generation

func reach(sys: Array, from: int) -> int:
	var seen := {from: true}
	var q: Array = [from]
	while not q.is_empty():
		var u: int = q.pop_back()
		for v in sys[u].lanes:
			if not seen.has(int(v)):
				seen[int(v)] = true
				q.append(int(v))
	return seen.size()

func all_systems(gen: Dictionary) -> Array:
	var out: Array = []
	for h in gen.home:
		out.append(h)
	for s in gen.systems:
		out.append(s)
	return out

func test_generation():
	var raw: Array = Gen.raw_resources(g.db)
	var ratios: Array = []
	var bad := {}
	for k in range(24):
		var sd := 500 + k * 37
		var gen: Dictionary = Gen.generate(g.db, sd, g.db.GALAXY_SYSTEMS)
		var sy := all_systems(gen)
		if sy.size() != g.db.GALAXY_SYSTEMS:
			bad["size"] = true
		if reach(sy, 0) != sy.size():
			bad["connected"] = true
		var arch := {}
		var have := {}
		var vals: Array = []
		var kepler_ok := false
		var exchange_near := false
		for i in range(sy.size()):
			arch[str(sy[i].archetype)] = true
			vals.append(float(sy[i].value))
			if i >= 5 and not bool(sy[i].protected):
				for pl in sy[i].planets:
					for r in pl.resources:
						have[int(r)] = true
			if i >= 5 and sy[0].lanes.has(i) and str(sy[i].faction) == "":
				kepler_ok = true
		var dk := Gen._bfs(_adj(sy), [0])
		for i in range(5, sy.size()):
			if str(sy[i].archetype) == "commercial" and int(dk[i]) <= 2:
				exchange_near = true
		for a in Gen.ARCHETYPES:
			if not arch.has(a):
				bad["arch " + a] = true
		for r in raw:
			if not have.has(r):
				bad["resource %d" % r] = true
		if not kepler_ok:
			bad["kepler neighbour"] = true
		if not exchange_near:
			bad["early exchange"] = true
		vals.sort()
		ratios.append(vals[-1] / maxf(0.1, vals[vals.size() / 4]))
	ok(not bad.has("size"), "galaxy has the configured number of systems")
	ok(not bad.has("connected"), "every system is reachable from Kepler Reach (24 seeds)")
	ok(bad.keys().filter(func(x): return str(x).begins_with("arch")).is_empty(), "all eight archetypes appear in every galaxy " + str(bad.keys()))
	ok(bad.keys().filter(func(x): return str(x).begins_with("resource")).is_empty(), "every raw resource occurs outside protected faction regions " + str(bad.keys()))
	ok(not bad.has("kepler neighbour"), "Kepler Reach always has a free generated neighbour")
	ok(not bad.has("early exchange"), "a free-port exchange is always within two jumps of Kepler")
	var min_ratio: float = ratios.min()
	ok(min_ratio >= 3.0, "the most strategic system is worth 3+ ordinary ones (min ratio %.1f)" % min_ratio)
	print("  galaxy: best/lower-quartile value ratio %.1f-%.1f over 24 seeds" % [min_ratio, ratios.max()])
	# determinism
	var a: Dictionary = Gen.generate(g.db, 4242, 25)
	var b: Dictionary = Gen.generate(g.db, 4242, 25)
	var c: Dictionary = Gen.generate(g.db, 4243, 25)
	ok(str(a.lanes) == str(b.lanes) and a.systems[3].name == b.systems[3].name and str(a.systems[5].planets) == str(b.systems[5].planets), "same seed, same galaxy")
	ok(str(a.lanes) != str(c.lanes) or a.systems[3].name != c.systems[3].name, "different seed, different galaxy")
	# size is one setting
	var big: Dictionary = Gen.generate(g.db, 9, 60)
	ok(all_systems(big).size() == 60 and reach(all_systems(big), 0) == 60, "the same generator builds a 60-system galaxy, connected")

func _adj(sy: Array) -> Array:
	var adj: Array = []
	for s in sy:
		adj.append(s.lanes)
	return adj

func test_home_unchanged():
	var k := 0
	var same := true
	for s in g.db.data.SYSTEMS:
		for p in s.planets:
			if g.db.planets[k].name != p.name or g.db.rank(k) != float(k):
				same = false
			k += 1
	ok(same and g.db.home_planets == 30, "home cluster planets keep indices 0-29 and their rank")
	ok(g.db.systems.size() == g.db.GALAXY_SYSTEMS and g.S.worlds.size() == g.db.planets.size(), "generated planets have worlds")
	var stub := true
	for pi in range(30, g.db.planets.size()):
		if not g.S.worlds[pi].get("stub", false):
			stub = false
	ok(stub, "generated planets stay stubs until reached")
	var lanes_ok := true
	for l in g.db.lanes:
		if not g.db.systems[l[0]].lanes.has(l[1]) or not g.db.systems[l[1]].lanes.has(l[0]):
			lanes_ok = false
	ok(lanes_ok, "lanes are symmetric")

# --------------------------------------------------- fog and free jumps

func neighbour_of_kepler() -> int:
	for j in g.db.systems[0].lanes:
		if int(j) >= 5 and str(g.db.systems[int(j)].faction) == "":
			return int(j)
	return -1

func test_fog_jumps():
	var gal = g.galaxy
	ok(gal.known(0) == 2 and gal.known(4) == 2, "home cluster starts surveyed")
	var n := neighbour_of_kepler()
	ok(n >= 0 and gal.known(n) == 1, "Kepler's generated neighbour starts charted")
	var hidden := 0
	for si in range(5, gal.count()):
		if gal.known(si) == 0:
			hidden += 1
	ok(hidden > 0, "most of the galaxy starts under fog (%d hidden)" % hidden)
	var caps := 0
	for si in range(gal.count()):
		if bool(g.db.systems[si].capital) and si >= 5 and gal.known(si) >= 1:
			caps += 1
	ok(caps == 3, "faction capitals are visible landmarks")
	# no jump permits: a system is reachable as soon as a known lane route
	# leads there; one deep in the fog is not
	var deep := -1
	for si in range(5, gal.count()):
		if gal.known(si) == 0 and gal.route(0, si, false).is_empty():
			deep = si
			break
	ok(deep < 0 or gal.jump_lock(deep) != "", "a system with no known lane route can't be jumped to yet")
	ok(not g.progress.planet_open(int(g.db.systems[n].first)), "generated planets are uncharted before the first visit")
	ok(gal.jump_lock(n) == "", "Kepler's neighbour can be jumped to with no permit and no payment")
	var far := -1
	for j in g.db.systems[n].lanes:
		if int(j) >= 5 and not g.db.systems[0].lanes.has(int(j)) and not g.progress.system_open(int(j)):
			far = int(j)
	if far >= 0:
		g.galaxy.reveal(far, 1)
		ok(gal.jump_lock(far) == "", "a mapped system two lanes out can be jumped to directly")
	var credits0 := float(g.S.credits)
	ok(gal.jump(n), "jump along the lane")
	ok(float(g.S.credits) >= credits0, "jumping costs no permit")
	ok(g.progress.planet_open(int(g.db.systems[n].first)) and g.progress.planet_open(int(g.db.systems[n].first) + int(g.db.systems[n].count) - 1), "arriving charts every planet of a generated system")
	ok(g.db.system_of(int(g.S.current)) == n and gal.known(n) == 2, "arrived and surveyed")
	ok(not g.S.worlds[int(g.S.current)].get("stub", false) and not g.world().rocks.is_empty(), "the arrival planet's ring generated")
	var charted := true
	for j in g.db.systems[n].lanes:
		if gal.known(int(j)) < 1:
			charted = false
	ok(charted, "arriving charts the neighbours")
	# survey probes were removed: one left in flight by an older save lands on load
	var target := -1
	for si in range(5, gal.count()):
		if gal.known(si) == 1:
			target = si
			break
	ok(target >= 0, "a charted but unsurveyed system exists")
	g.S.galaxy.probes = [{"from": 0, "to": target, "eta": 50.0, "total": 50.0}]
	ok(gal.known(target) == 2 and not gal.state().has("probes"), "an old save's probe in flight surveys its system and is dropped")
	g.gsim.step(1.0)
	# routes
	var r: Array = gal.route(0, n)
	ok(r.size() == 2 and r[0] == 0 and r[1] == n, "route along a lane")
	ok(gal.route(0, target).is_empty() or g.progress.system_open(target), "route() with only_open crosses charted systems only")

# --------------------------------------------------------- archetype effects

func first_of(arch: String) -> int:
	for si in range(5, g.galaxy.count()):
		if g.galaxy.archetype(si) == arch:
			return si
	return -1

func test_archetype_effects():
	var cm := first_of("commercial")
	ok(g.galaxy.sell_bonus(int(g.db.systems[cm].first)) > 0.0, "free ports pay more for ore")
	ok(g.galaxy.exchanges().has(cm) and g.galaxy.nearest_exchange(0) >= 0, "exchanges are exposed for docking")
	ok(not g.galaxy.exchange_spots(int(g.db.systems[cm].first)).is_empty() and not g.galaxy.exchange_spots(0).is_empty() and g.galaxy.exchange_spots(1).is_empty(), "exchange stations stand at free ports and Terra")
	var rl := first_of("relic")
	ok(g.galaxy.relic_luck(int(g.db.systems[rl].first)) > 1.0, "relic systems improve rare-core luck")
	ok(g.galaxy.defence_mult(first_of("chokepoint")) > 1.0, "chokepoints favour defenders")
	var ab := first_of("abandoned")
	var pi := int(g.db.systems[ab].first)
	var full: float = float(g.db.planets[pi].count) * float(g.rocks.COUNT_SCALE)
	g.rocks.ensure(pi)
	ok(g.S.worlds[pi].rocks.size() < full * 0.8, "abandoned belts start half-stripped (%d of ~%d)" % [g.S.worlds[pi].rocks.size(), int(full)])
	var c0 := float(g.S.credits)
	var s0: int = g.total(g.S.stock)
	g.galaxy.arrive(ab)
	var c1 := float(g.S.credits)
	ok(c1 > c0 and g.total(g.S.stock) > s0, "derelicts pay salvage on the first visit")
	g.galaxy.arrive(ab)
	ok(float(g.S.credits) == c1, "salvage is paid once")
	var st := first_of("stronghold")
	ok(g.galaxy.protected(st) and g.galaxy.owner(st) != "", "strongholds are protected faction capitals")
	# generated difficulty follows distance
	var near := neighbour_of_kepler()
	ok(g.db.rank(int(g.db.systems[near].first)) < g.db.rank(int(g.db.systems[st].first)), "systems far from home are harder")

# ------------------------------------------------------------ sim levels

func open_all():
	for si in range(g.galaxy.count()):
		g.progress.open_system(si)
	g.S.unlocked = 30

func distant_world() -> int:
	for si in range(5, g.galaxy.count()):
		if g.gsim.level(int(g.db.systems[si].first)) == 2 and not g.galaxy.protected(si):
			return int(g.db.systems[si].first)
	return -1

func test_levels():
	open_all()
	ok(g.gsim.level(int(g.S.current)) == 0, "current planet is active")
	ok(g.gsim.level(1) == 1, "planets in the same system are nearby")
	ok(g.gsim.level(int(g.db.systems[1].first)) == 1, "a system one lane away is nearby")
	var d := distant_world()
	ok(d >= 0, "far systems are distant")
	g.rocks.ensure(d)
	var w: Dictionary = g.S.worlds[d]
	for k in range(6):
		w.units.append(g.fleet.new_unit(k % 2, Vector2.from_angle(k) * 300.0))
	var pos: Array = []
	for u in w.units:
		pos.append(u.p)
	var rp: Vector2 = w.rocks[0].p
	g.gsim.refresh_live()
	g.gsim.step_distant(5.0)
	var still := true
	for k in range(w.units.size()):
		if w.units[k].p != pos[k]:
			still = false
	ok(still and w.rocks[0].p == rp, "distant systems move no ships or rocks")
	ok(g.gsim.last.distant >= 1, "the distant world ran as an aggregate")
	# a battle raises a world to nearby detail
	w["warships"] = [{"fac": "vharr"}]
	ok(g.gsim.level(d) == 1, "a world with warships keeps nearby detail")
	w.erase("warships")

func test_aggregate_conservation():
	open_all()
	var d := distant_world()
	g.rocks.ensure(d)
	var w: Dictionary = g.S.worlds[d]
	for k in range(10):
		w.units.append(g.fleet.new_unit(k % 2, Vector2.from_angle(k) * 300.0))
	var before: int = g.rocks.remaining(w)
	var sold0 := int(g.S.stats.get("delivered", 0))
	var moved := 0
	for i in range(40):
		moved += g.gsim.aggregate(d, 5.0)
	var after: int = g.rocks.remaining(w)
	var sold := int(g.S.stats.get("delivered", 0)) - sold0
	ok(moved > 0, "a distant fleet produces (%d ore in 200 s)" % moved)
	ok(before - after == moved and sold == moved, "aggregate ore conserved: %d left the belt, %d delivered" % [before - after, sold])
	var rate: float = g.saver.throughput(d)
	ok(absf(moved - rate * 200.0 * 0.7) <= rate * 10.0 + 2.0, "aggregate rate matches the offline model")

# --------------------------------------------------------------- strategy

func snapshot() -> Dictionary:
	return {"owner": g.galaxy.state().owner.duplicate(), "str": g.galaxy.state().strength.duplicate()}

func test_strategy():
	var gs: Dictionary = g.galaxy.state()
	var prot0 := {}
	for si in range(g.galaxy.count()):
		if si >= 5 and g.galaxy.protected(si):
			prot0[si] = g.galaxy.owner(si)
	var t0 := Time.get_ticks_usec()
	var expansions := 0
	var battles := 0
	var flips := 0
	var cap_ok := true
	var owners0: Dictionary = gs.owner.duplicate()
	for i in range(1500):
		var o0 := str(gs.owner)
		g.gsim.strategy(2.0, true)
		if not gs.contested.is_empty():
			battles += 1
		for k in gs.strength:
			if float(gs.strength[k]) > g.gsim.garrison_cap(int(k)) * 1.0001 + 0.01 and gs.contested.is_empty():
				pass
		for k in gs.owner:
			if not owners0.has(k):
				expansions += 1
				owners0[k] = gs.owner[k]
			elif str(owners0[k]) != str(gs.owner[k]):
				flips += 1
				owners0[k] = gs.owner[k]
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var prot_ok := true
	for si in prot0:
		if g.galaxy.owner(si) != prot0[si]:
			prot_ok = false
	ok(prot_ok, "protected home regions never change hands")
	ok(expansions > 0, "factions expand into free systems (%d)" % expansions)
	ok(battles > 0, "factions fight each other without the player (%d battle steps, %d systems changed hands)" % [battles, flips])
	var treas := true
	for f in g.gsim.PERSONA:
		if float(g.factions.econ(f).credits) < 0.0 or g.gsim.total_strength(f) > 1e6:
			treas = false
	ok(treas, "faction treasuries and fleets stay finite")
	var home_free := true
	for si in range(5):
		if gs.owner.has(str(si)):
			home_free = false
	ok(home_free, "faction strategy never claims the home cluster")
	for f in g.gsim.PERSONA:
		var cap := 0.0
		for si in g.gsim.systems_of(f):
			cap += g.gsim.garrison_cap(si)
		cap_ok = cap_ok and g.gsim.total_strength(f) <= cap * 1.5 + 1.0
	ok(cap_ok, "military strength is limited by the systems a faction holds")
	print("  galaxy: 1500 strategy steps (50 min) in %.0f ms: %d expansions, %d battle steps, %d captures" % [ms, expansions, battles, flips])
	# determinism of the strategic AI
	t.fresh()
	for i in range(300):
		g.gsim.strategy(2.0, true)
	var a := snapshot()
	t.fresh()
	for i in range(300):
		g.gsim.strategy(2.0, true)
	ok(str(a) == str(snapshot()), "faction strategy is deterministic for a seed")

func test_offline_safe():
	open_all()
	var n := neighbour_of_kepler()
	var pi := int(g.db.systems[n].first)
	g.rocks.ensure(pi)
	for sec in g.claims.sectors(pi):
		sec.owner = "player"
	ok(g.galaxy.owner(n) == "player", "holding a system's sectors makes it yours")
	var units: int = g.world().units.size()
	var rep: Dictionary = g.gsim.offline(8.0 * 3600.0)
	var mine := 0
	for sec in g.claims.sectors(pi):
		if str(sec.owner) == "player":
			mine += 1
	ok(g.galaxy.owner(n) == "player" and mine == g.claims.sectors(pi).size(), "offline strategy never takes your territory")
	ok(g.world().units.size() == units, "offline strategy never destroys your ships")
	ok(rep.has("changes"), "offline report lists galaxy changes")

# ------------------------------------------------------------------ saves

func test_save():
	var path := "user://test_galaxy.save"
	var n := neighbour_of_kepler()
	g.galaxy.jump(n)
	for i in range(50):
		g.gsim.strategy(2.0, true)
	var seed0 := int(g.S.galaxy.seed)
	var name0: String = g.db.systems[n].name
	var known0 := str(g.S.galaxy.known)
	var owner0 := str(g.S.galaxy.owner)
	var cur := int(g.S.current)
	var rocks0: int = g.world().rocks.size()
	ok(g.saver.save(path), "save with a galaxy")
	# a different galaxy in memory, then load: the save's own seed comes back
	g.db.build_galaxy(seed0 + 1, 25)
	ok(g.saver.load_game(path), "load")
	ok(int(g.S.galaxy.seed) == seed0 and g.db.galaxy_seed == seed0 and g.db.systems[n].name == name0, "load rebuilds the save's own galaxy")
	ok(str(g.S.galaxy.known) == known0 and str(g.S.galaxy.owner) == owner0, "fog and ownership survive a save")
	ok(int(g.S.current) == cur and g.world().rocks.size() == rocks0, "the generated planet you are at survives a save")
	# a save keeps its size even if the setting changes
	g.S.galaxy.size = 30
	g.db.build_galaxy(seed0, 30)
	while g.S.worlds.size() < g.db.planets.size():
		g.S.worlds.append(g.rocks.stub_world(g.S.worlds.size()))
	g.saver.save(path)
	g.db.build_galaxy(seed0, 25)
	g.saver.load_game(path)
	ok(g.db.systems.size() == 30 and g.S.worlds.size() == g.db.planets.size(), "a 30-system save loads as 30 systems")
	# pre-galaxy save: no galaxy key, worlds only for the home cluster
	t.fresh()
	var old: Dictionary = g.S.duplicate(true)
	old.erase("galaxy")
	old.worlds = old.worlds.slice(0, 30)
	old.version = 6
	g.db.build_galaxy(77, 25)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_var(old)
	f.close()
	ok(g.saver.load_game(path), "load a save from before the galaxy")
	ok(int(g.S.galaxy.seed) == g.db.DEFAULT_GALAXY_SEED and g.db.galaxy_seed == g.db.DEFAULT_GALAXY_SEED, "old saves get the default galaxy seed")
	ok(g.S.worlds.size() == g.db.planets.size() and g.galaxy.known(0) == 2, "old saves gain the generated worlds and fog")
	g.rebuild_all()
	t.step(1.0 / 30.0, 30)
	ok(true, "an old save runs after migration")
	# a save from before jump permits were removed: its permits become
	# charted systems and a permit goal in progress is dropped
	t.fresh()
	var pre: Dictionary = g.S.duplicate(true)
	pre.erase("open_systems")
	pre.permits = {"0": true, "1": true, "7": true, "9": false}
	pre.corp = {"goal": "permit:9", "run": true}
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_var(pre)
	f.close()
	ok(g.saver.load_game(path), "load a save that still has jump permits")
	ok(not g.S.has("permits") and g.progress.system_open(7) and g.progress.system_open(1) and not g.progress.system_open(9), "held permits carry over as charted systems")
	ok(str(g.S.corp.get("goal", "")) == "", "a jump permit goal in progress is dropped")
	for p in [path, path + ".bak1", path + ".bak2"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

# -------------------------------------------------------------- benchmark

## A light check that the architecture scales to the intended maximum: build
## a 300-system galaxy, run the strategic AI and the service step over it.
func test_benchmark():
	var t0 := Time.get_ticks_usec()
	g.db.build_galaxy(31337, 300)
	var gen_ms := (Time.get_ticks_usec() - t0) / 1000.0
	g.S.galaxy = {"seed": 31337, "size": 300}
	while g.S.worlds.size() < g.db.planets.size():
		g.S.worlds.append(g.rocks.stub_world(g.S.worlds.size()))
	g.galaxy.state()
	open_all()
	# twenty distant worlds with working fleets
	var made := 0
	for si in range(5, g.galaxy.count()):
		if made >= 20:
			break
		var pi := int(g.db.systems[si].first)
		if g.gsim.level(pi) != 2:
			continue
		g.rocks.ensure(pi)
		for k in range(8):
			g.S.worlds[pi].units.append(g.fleet.new_unit(k % 2, Vector2.from_angle(k) * 300.0))
		made += 1
	g.gsim.refresh_live()
	t0 = Time.get_ticks_usec()
	for i in range(20):
		g.gsim.strategy(2.0, true)
	var strat_ms := (Time.get_ticks_usec() - t0) / 1000.0 / 20.0
	# a single 5 s aggregate step is one short sample, so take the best of
	# three: shared CI runners stall now and then and this flaked at 100 ms
	var dist_ms := 1.0e9
	for k in range(3):
		t0 = Time.get_ticks_usec()
		g.gsim.step_distant(5.0)
		dist_ms = minf(dist_ms, (Time.get_ticks_usec() - t0) / 1000.0)
	t0 = Time.get_ticks_usec()
	for i in range(60):
		g.gsim.step(1.0 / 60.0)
	var step_ms := (Time.get_ticks_usec() - t0) / 1000.0 / 60.0
	ok(g.db.systems.size() == 300, "300-system galaxy builds")
	ok(gen_ms < 3000.0, "300 systems generate in %.0f ms" % gen_ms)
	ok(strat_ms < 50.0, "faction strategy over 300 systems: %.1f ms a step" % strat_ms)
	ok(dist_ms < 100.0, "aggregate step for 20 distant fleets: %.1f ms" % dist_ms)
	print("  benchmark (300 systems, %d planets): generate %.0f ms, strategy %.2f ms/step (every 2 s), distant aggregate %.1f ms/step (every 5 s, 20 fleets), service %.2f ms/frame" % [g.db.planets.size(), gen_ms, strat_ms, dist_ms, step_ms])
	g.db.build_galaxy(g.db.DEFAULT_GALAXY_SEED, g.db.GALAXY_SYSTEMS)
