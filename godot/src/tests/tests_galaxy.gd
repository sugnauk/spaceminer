extends RefCounted
## Stage 6 checks: procedural galaxy, fog, free jumps (no permits), simulation levels,
## faction strategy, saves and a light full-size benchmark. Run as part of
## the smoke suite (tests.gd calls run(t) with the shared harness).

const Gen = preload("res://src/galaxy/galaxy_gen.gd")
const Atlas = preload("res://src/galaxy/atlas.gd")
const Borders = preload("res://src/galaxy/borders.gd")

var g
var t      # tests.gd harness (ok, fresh, step)

func _init(game, harness):
	g = game
	t = harness

func ok(c: bool, what: String):
	t.ok(c, what)

func suites() -> Array:
	return [test_atlas, test_generation, test_home_unchanged, test_fog_jumps, test_routes, test_gates, test_travel_times, test_jump_drive, test_fuel_economy, test_route_planner, test_regions, test_region_fx, test_region_counters, test_region_content, test_identity, test_authority, test_security, test_danger, test_records, test_smuggling, test_orgs, test_intel, test_finds, test_brokers, test_map_notes, test_inventories, test_production, test_freight, test_ore_regions, test_contract_sources, test_concessions, test_showcase, test_archetype_effects, test_levels,
		test_aggregate_conservation, test_strategy, test_sovereignty, test_supply, test_diplomacy, test_neutral_clans, test_conflicts, test_colonies, test_influence, test_conflict_jobs, test_supply_runs, test_loyalty_jobs, test_show_why, test_news, test_people, test_purpose_traffic, test_soak, test_offline_safe, test_devtools, test_save, test_borders, test_map_controls, test_map_panel, test_motherships, test_entrances, test_benchmark]

func run_all():
	for s in suites():
		t.fresh()
		s.call()

# ------------------------------------------------------- travel times (4.6)

## Task 4.6: a trip to another planet spools, then plays a tunnel by
## distance; the recharge runs out during the trip, so nothing waits on it.
## The short journeys of GALAXY_BALANCE.md section 1 are flown through the
## sim (tests/travel_probe.gd; `--travel` also flies the long ones).
func test_travel_times():
	var u = g.universe
	var here := int(g.S.current)
	var si: int = g.db.system_of(here)
	var to := here + 1
	ok(g.db.system_of(to) == si, "the start planet has a neighbour in its system")
	u.trip_spool = true
	u.st().ls_ready = 0.0
	ok(u.go(to) and int(g.S.current) == here and is_equal_approx(u.spool_left(), u.TRIP_SPOOL), "a trip to another planet spools first")
	ok(u.hud_text().begins_with("LIGHTSPEED SPOOLING"), "and the HUD counts the spool down")
	u._step_spool(u.TRIP_SPOOL + 0.1)
	ok(int(g.S.current) == to and is_equal_approx(u.last_tunnel, u.TRIP_TUNNEL + u.TRIP_PER_ORBIT), "then it goes, with a tunnel by distance (%.0f s)" % u.last_tunnel)
	ok(u.trip_tunnel(here + 3) > u.trip_tunnel(here + 2) and u.trip_tunnel(here + 9) <= u.TRIP_MAX, "farther orbits take longer, up to a cap")
	ok(u.LIGHTSPEED_COOLDOWN <= u.TRIP_SPOOL + u.trip_tunnel(here + 1), "the recharge is shorter than a trip, so it is never dead time")
	ok(g.routes.SLOW_RECHARGE > u.LIGHTSPEED_COOLDOWN, "a slow passage still costs a long recharge")
	u.trip_spool = false
	# the flights draw on module RNGs; put them back after, so later suites
	# (test_autoplay in core) run on the same random sequence as before
	var rngs := _module_rngs()
	var saved: Array = rngs.map(func(r): return r.state)
	var r: Dictionary = preload("res://src/tests/travel_probe.gd").new(g, t).measure(["moon", "planet", "outer", "gate"])
	for i in range(rngs.size()):
		rngs[i].state = saved[i]
	var P = preload("res://src/tests/travel_probe.gd")
	for k in r:
		var tg: Array = P.TARGETS[k]
		var sec := float(r[k].s)
		ok(sec >= float(tg[1]) * 0.75 and sec <= float(tg[2]) * 1.25, "%s takes %.0f s (target %d-%d s, within 25%%)" % [tg[0], sec, int(tg[1]), int(tg[2])])
	t.fresh()

## Every RandomNumberGenerator a module keeps (g.<name>.<var>).
func _module_rngs() -> Array:
	var out: Array = []
	for p in g.get_property_list():
		var m = g.get(str(p.name))
		if not (m is RefCounted) or m is RandomNumberGenerator:
			continue
		for q in m.get_property_list():
			var v = m.get(str(q.name))
			if is_instance_valid(v) and v is RandomNumberGenerator and not out.has(v):
				out.append(v)
	return out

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

## Galactic Atlas (galaxy redesign 1.1, 1.3, 1.5): the fixed 25-system map.
func test_atlas():
	var db = g.db
	var at: Dictionary = db.data.ATLAS
	ok(db.is_atlas() and db.systems.size() == 25, "a new game is on the 25-system atlas")
	var est := 0
	var hid := 0
	var pairs := {}
	for r in at.routes:
		if bool(r.hidden):
			hid += 1
		else:
			est += 1
		pairs["%s|%s" % ([r.a, r.b] if str(r.a) < str(r.b) else [r.b, r.a])] = true
	ok(est == 41 and hid == 10 and pairs.size() == 51, "41 established routes and 10 hidden passages, no duplicates")
	var pos_ok := true
	for i in range(25):
		var row: Dictionary = at.systems[i]
		var sy: Dictionary = db.systems[i]
		if str(sy.key) != str(row.key) or str(sy.name) != str(row.name) or not sy.pos.is_equal_approx(Atlas.to_galaxy(float(row.x), float(row.y), float(at.aspect))):
			pos_ok = false
	ok(pos_ok, "every system sits where the atlas data puts it")
	ok(db.lanes.size() == 41, "lanes are the established routes")
	var keys: Array = ["kepler", "ember", "glacier", "aurora", "eidolon"]
	var same := true
	for i in range(5):
		if str(db.systems[i].key) != keys[i] or str(db.systems[i].name) != str(db.data.SYSTEMS[i].name) or int(db.systems[i].count) != db.data.SYSTEMS[i].planets.size():
			same = false
	ok(same and db.planets[29].system == 4, "the hand-built systems keep indices 0-4 and planets 0-29")
	ok(db.system_by_key("kepler") == 0 and bool(db.systems[0].start) and db.is_home(0) and not db.is_home(4), "Kepler Reach is the start; Eidolon Rift left the starting region")
	ok(int(g.S.current) == 0, "a fresh game starts at Kepler Reach")
	# settled space is one network; the Eastern Gulf hangs off it only by hidden passages
	var gulf := ["eidolon", "pale_reach", "farwatch"]
	var seen := {0: true}
	var q: Array = [0]
	while not q.is_empty():
		var u: int = q.pop_back()
		for v in db.systems[u].lanes:
			if not seen.has(int(v)):
				seen[int(v)] = true
				q.append(int(v))
	var gulf_cut := true
	for k in gulf:
		if seen.has(db.system_by_key(k)):
			gulf_cut = false
	ok(seen.size() == 22 and gulf_cut, "established routes connect all 22 settled systems and never reach the Eastern Gulf")
	var into_gulf := 0
	for r in db.routes:
		if bool(r.hidden) and (gulf.has(str(r.a)) != gulf.has(str(r.b))):
			into_gulf += 1
	ok(into_gulf >= 2, "hidden passages lead into the Eastern Gulf (%d)" % into_gulf)
	ok(str(db.systems[db.system_by_key("narrows")].archetype) == "chokepoint", "the Narrows is the chokepoint")
	ok(g.universe.outlaw_si() == db.system_by_key("outlaw_port"), "Gallows Rock stands in the Outlaw Port system")
	for fk in ["concord", "rust", "vharr"]:
		var caps := 0
		for sy in db.systems:
			if bool(sy.capital) and str(sy.territory) == fk and not bool(sy.get("start", false)):
				caps += 1
		ok(caps == 1, "%s has one capital" % fk)
	# every field the game reads is filled in from data
	var missing: Array = []
	for sy in db.systems:
		for k in ["pos", "lanes", "archetype", "faction", "protected", "capital", "tier", "rank", "value", "betweenness", "territory"]:
			if not sy.has(k):
				missing.append("%s.%s" % [sy.key, k])
	ok(missing.is_empty(), "no system falls back to a default %s" % str(missing))
	# resources: every raw one outside the protected faction regions
	var have := {}
	for si in range(db.systems.size()):
		if bool(db.systems[si].protected):
			continue
		for pi in g.galaxy.planets_of(si):
			for r in db.planets[pi].resources:
				have[int(r)] = true
	var lost: Array = Gen.raw_resources(db).filter(func(r): return not have.has(r))
	ok(lost.is_empty(), "every raw resource is obtainable outside protected space %s" % str(lost))
	# determinism and per-system seed isolation
	var a: Dictionary = Atlas.build(db)
	var b: Dictionary = Atlas.build(db)
	ok(str(a.systems) == str(b.systems), "the atlas builds the same every time")
	var row: Dictionary = db.data.ATLAS.systems[13]
	var keep_seed := int(row.seed)
	row.seed = keep_seed + 1
	var c: Dictionary = Atlas.build(db)
	row.seed = keep_seed
	var changed: Array = []
	for i in range(a.systems.size()):
		if str(a.systems[i].planets) != str(c.systems[i].planets):
			changed.append(str(a.systems[i].key))
	ok(changed == [str(row.key)], "changing one system's seed changes only its planets %s" % str(changed))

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
	ok(gal.known(0) == 2 and gal.known(3) == 2, "the starting region starts surveyed")
	ok(gal.known(g.db.system_by_key("eidolon")) == 0, "Eidolon Rift, beyond the Eastern Gulf, starts unknown")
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

# ------------------------------------------------------ jump gates (task 4.2)

func _gate_steps(secs: float):
	var n := int(secs / 0.1)
	for _i in range(n):
		g.S.play_time = float(g.S.play_time) + 0.1
		g.gates.step(0.1)
		# task 6.5: a customs hail times out to "stay quiet", then the scan runs
		g.smuggling.step(0.1)
		if g.contraband.scan_t >= 0.0:
			g.contraband.step_scan(0.1, false)

func test_gates():
	var G = g.gates
	var R = g.routes
	var u = g.universe
	var k := func(key): return g.db.system_by_key(key)
	# every highway and lane end has a gate, out by its station planet's border
	var n := 0
	var want := 0
	for r in R.all():
		if G.gated(r):
			want += 2
	var inside := true
	var apart := true
	for si in range(g.db.systems.size()):
		var gs: Array = G.of_system(si)
		n += gs.size()
		var wi: int = u.station_planet(si)
		var rg: Dictionary = g.rocks.ring(wi)
		for i in range(gs.size()):
			var gt: Dictionary = gs[i]
			if Vector2(gt.p).distance_to(rg.c) > float(rg.out) + 2800.0 or int(gt.wi) != wi:
				inside = false
			for j in range(i + 1, gs.size()):
				if Vector2(gt.p).distance_to(gs[j].p) < 600.0:
					apart = false
	ok(n == want and n > 0, "a gate at each end of every highway and lane (%d)" % n)
	ok(inside and apart, "gates sit inside the flight border, apart from each other")
	ok(G.toward(k.call("farwatch"), k.call("pale_reach")).is_empty() and G.toward(k.call("ember"), k.call("outlaw_port")).is_empty(), "local routes and hidden passages have no gate")
	# the map's jump on a gated route plots a course to the gate
	var fp: int = k.call("free_port")
	var ch: int = k.call("clan_hold")
	u.st().drive = u.DRIVE_TANK
	g.S.credits = 10000.0
	g.S.current = g.db.capital_planet(fp)
	g.S.player = Vector2.ZERO
	var clan: int = g.db.capital_planet(ch)
	g.explore.chart(ch)
	var gt: Dictionary = G.first_gate(ch)
	ok(not gt.is_empty() and int(gt.to) == ch and int(gt.wi) == int(g.S.current), "Free Port's Clan Hold Gate is the departure gate")
	ok(u.go(clan) and int(g.S.current) != clan and g.waypoint != null and Vector2(g.waypoint).distance_to(gt.p) < 1.0, "Jump here sets a course to the gate instead of jumping")
	# leaving the ring cancels with nothing paid
	g.S.player = Vector2(gt.p)
	var cr := float(g.S.credits)
	ok(G.start(gt) and G.busy(), "flying into the ring starts the gate sequence")
	g.S.player = Vector2(gt.p) + Vector2(2000, 0)
	_gate_steps(0.2)
	ok(not G.busy() and float(g.S.credits) == cr and int(g.S.current) != clan, "leaving the gate cancels, no toll taken")
	# the full gate jump: queue, customs, spool, tunnel; the gate ignores the lightspeed recharge
	u.st().ls_ready = float(g.S.play_time) + 100.0
	g.S.player = Vector2(gt.p)
	var fuel0: float = u.drive()
	var cost: float = G.fuel_cost(gt)
	var tl: float = G.toll(gt)
	var jumps := []
	var jcb := func(i): jumps.append(i)
	g.bus.gate_jump.connect(jcb)
	_gate_steps(0.2)
	ok(G.busy(), "the plotted trip starts on its own in the ring, recharge or not")
	_gate_steps(30.0)
	ok(int(g.S.current) == clan, "the gate jumps you to Clan Hold")
	g.bus.gate_jump.disconnect(jcb)
	ok(jumps.size() == 1 and is_equal_approx(float(jumps[0].toll), tl) and tl > 0.0, "one gate jump, the highway toll charged once (%s CR)" % str(tl))
	ok(is_equal_approx(u.drive(), fuel0 - cost), "the jump burns the highway's drive fuel")
	var back: Dictionary = G.toward(ch, fp)
	ok(Vector2(g.S.player).distance_to(back.p) < G.EXIT + 5.0, "you come out of the matching gate at Clan Hold")
	# scan rules
	ok(G.customs_chance(G.toward(k.call("vharr_gate"), k.call("narrows"))) == 1.0, "Vharr customs scan every ship at their gates")
	ok(G.customs_chance(G.toward(ch, k.call("anvil"))) == 0.0, "Clan lanes have no customs")
	ok(G.customs_chance(G.toward(k.call("outlaw_port"), k.call("haven"))) == 0.0, "Gallows Rock runs no customs")
	ok(G.customs_chance(G.toward(fp, ch)) > G.customs_chance(G.toward(fp, k.call("ember"))), "Concord highways scan more than lanes")
	# contraband through lawless Clan space is kept
	g.contraband.add("starsalt", 5)
	var held: int = g.contraband.count("hold")
	G.start(G.toward(ch, k.call("anvil")))
	g.S.player = Vector2(G.toward(ch, k.call("anvil")).p)
	_gate_steps(30.0)
	ok(int(g.S.current) == g.db.capital_planet(k.call("anvil")) and g.contraband.count("hold") == held and held > 0, "no customs on a Clan lane: the goods stay")
	# crossing into Vharr space is a border: their customs find it
	var nar: int = k.call("narrows")
	var vg: int = k.call("vharr_gate")
	g.contraband.add("spawnglass", 2)
	g.S.current = g.db.capital_planet(nar)
	var crossed := []
	var cb := func(i): crossed.append(i)
	g.bus.border_crossed.connect(cb)
	var vgt: Dictionary = G.toward(nar, vg)
	g.S.player = Vector2(vgt.p)
	ok(G.start(vgt), "the Narrows has a gate to Vharr Gate")
	_gate_steps(30.0)
	ok(int(g.S.current) == g.db.capital_planet(vg), "through the Vharr Gate highway")
	ok(crossed.size() == 1 and str(crossed[0].to) == "vharr", "entering Vharr space is a border crossing")
	g.bus.border_crossed.disconnect(cb)
	ok(int(g.contraband.st().hold.get("spawnglass", 0)) == 0 and int(g.contraband.st().hold.get("starsalt", 0)) == held, "Vharr customs confiscate their glass and let human drugs through (Swarm law, 6.1)")
	# a trip of several systems hands you on to the next gate
	g.S.current = g.db.capital_planet(fp)
	var anvil: int = g.db.capital_planet(k.call("anvil"))
	var path: Array = g.galaxy.route(fp, k.call("anvil"), false)
	ok(path.size() == 3, "Anvil is two jumps from Free Port (%s)" % str(path))
	var g1: Dictionary = G.first_gate(k.call("anvil"))
	g.S.player = Vector2(g1.p)
	u.go(anvil)
	_gate_steps(30.0)
	var g2: Dictionary = G.first_gate(k.call("anvil"))
	ok(int(g.S.current) == g.db.capital_planet(int(path[1])) and not g2.is_empty() and g.waypoint != null and Vector2(g.waypoint).distance_to(g2.p) < 1.0, "after the first gate a waypoint leads to the next one")

# ------------------------------------------------- smuggling career (task 6.5)

# ------------------------------------------------------- intel store (7.1)

## Task 7.2: hidden routes are found by play, each by its own ways from
## atlas data, and stay invisible to the map, panel, planner and jumps until
## then; region places stay off the minimap until a ping or a close pass.
func test_finds():
	var F = g.finds
	var R = g.routes
	var P = g.planner
	var k := func(key: String) -> int: return g.db.system_by_key(key)
	var hid: Array = R.all().filter(func(r): return bool(r.get("hidden", false)))
	ok(hid.size() == 10 and hid.all(func(r): return not F.ways(r).is_empty()), "every hidden route has a way to be found")
	# for every system, open the map fully and check no unknown route leaks
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 2, "test")
	var leak := []
	var GM = preload("res://src/galaxy/galaxy_map.gd")
	var gm = GM.new(g)
	var wg = g.ui.w_galaxy if g.get("ui") != null and g.ui.get("w_galaxy") != null else null
	for r in F.unknown():
		if str(r.id) == "farwatch-vharr_gate":
			continue
		var a := int(r.ia)
		var b := int(r.ib)
		if gm.passage_known(r):
			leak.append("map " + str(r.id))
		if R.neighbours(a).has(b) or R.usable(r):
			leak.append("jumps " + str(r.id))
		for m in P.ORDER:
			var pth: Array = P.path(a, b, m)
			for i in range(pth.size() - 1):
				if R.between(int(pth[i]), int(pth[i + 1])) == r:
					leak.append("planner %s %s" % [m, str(r.id)])
		if wg != null:
			var other := str(g.db.systems[b].name)
			if wg.hazards_text(a).contains("passage to " + other) or wg.hazards_text(a).contains("route to " + other):
				leak.append("panel " + str(r.id))
	gm.free()
	ok(leak.is_empty(), "no unknown route leaks through map, jumps, planner or panel %s" % str(leak))
	ok(F.unknown().size() == 10, "with no jump drive, no hidden route is known yet")
	# a chart listing names the region, never the ends
	var cr: int = k.call("crossroads")
	var sale: Array = F.charts_at(cr)
	ok(sale.size() == 1 and str(sale[0].id) == "aurora-crossroads", "Crossroads sells one chart")
	var title: String = F.chart_title(sale[0])
	ok(not title.contains("Aurora") and not title.contains("Crossroads") and title.contains("Veil"), "listed by its region only: " + title)
	# scan: a ping past Glacier's belt finds the passage to Haven; inside it does not
	var gw: int = g.universe.station_planet(k.call("glacier"))
	var rg: Dictionary = g.rocks.ring(gw)
	F.on_ping(gw, rg.c)
	ok(not R.known(R.of("glacier-haven")), "a ping inside the belt finds nothing")
	F.on_ping(gw, rg.c + Vector2(float(rg.out) + 300.0, 0.0))
	ok(R.known(R.of("glacier-haven")) and str(g.intel.rec("passage", "glacier-haven").src) == "scanner ping", "a ping past the belt finds the Haven passage")
	# salvage: two survey logs at Foundry
	var fw: int = g.universe.station_planet(k.call("foundry"))
	F.on_salvage(fw)
	ok(not R.known(R.of("foundry-haven")), "one log is not enough")
	F.on_salvage(fw)
	ok(R.known(R.of("foundry-haven")), "the second log gives the Bank passage away")
	# contract: a mining contract finished at Ironwake
	g.bus.emit_event("contract", {"id": "plot:1", "kind": "haul", "state": "done", "wi": g.universe.station_planet(k.call("ironwake"))})
	ok(not R.known(R.of("ironwake-aurora")), "the wrong kind of contract finds nothing")
	g.bus.emit_event("contract", {"id": "plot:1", "kind": "plot", "state": "done", "wi": g.universe.station_planet(k.call("ironwake"))})
	ok(R.known(R.of("ironwake-aurora")), "a mining contract at Ironwake finds the Crucible passage")
	# signal: a relic scanned at Broodfall
	F.on_signal("probe", g.universe.station_planet(k.call("broodfall")))
	ok(not R.known(R.of("broodfall-eidolon")), "a lost probe tells you nothing")
	F.on_signal("relic", g.universe.station_planet(k.call("broodfall")))
	ok(R.known(R.of("broodfall-eidolon")), "a relic beacon at Broodfall points to Eidolon")
	# trust and standing
	g.smuggling.st().trust["crowe"] = 3
	F.check_standing()
	ok(R.known(R.of("outlaw_port-farwatch")), "Vesna Crowe's trust shows the long jump to Farwatch")
	var cor: Dictionary = R.of("keth-highbank")
	ok(not R.known(cor), "the corridor stays hidden")
	g.factions.change("concord", 90.0, "test")
	F.check_standing()
	ok(R.known(cor) and F.cleared() and R.catch_lock(cor) == "", "Trusted Concord rank reveals the corridor and clears you through it")
	# buy: at Crossroads station, the chart costs credits and reveals the passage
	g.S.current = g.universe.station_planet(cr)
	g.S.player = g.fuel.pump().p
	g.S.credits = 100.0
	ok(F.buy("aurora-crossroads") == "Not enough credits" and not R.known(R.of("aurora-crossroads")), "no chart without the credits")
	g.S.credits = 5000.0
	ok(F.buy("aurora-crossroads") == "" and is_equal_approx(float(g.S.credits), 2000.0) and R.known(R.of("aurora-crossroads")), "bought: on the map, credits spent")
	ok(F.charts_at(cr).is_empty(), "and it is off the shelf")
	# places: region kinds hide until found
	var aw: int = g.universe.station_planet(k.call("abandoned_works"))
	var hide: Array = g.discoveries.open(aw).filter(func(p): return F.hidden_kind(str(p.kind)))
	ok(not hide.is_empty(), "the Graveyard has hidden places")
	var p0: Dictionary = hide[0]
	ok(not g.discoveries.shown(aw).has(p0), "hidden from the minimap and world view")
	ok(g.discoveries.shown(aw).all(func(p): return not F.hidden_kind(str(p.kind))), "ordinary points still show")
	var stub = g.S.worlds[aw].get("stub", null)
	g.S.worlds[aw].erase("stub")
	g.discoveries.step(aw, p0.p + Vector2(F.SIGHT_R + 50.0, 0.0))
	ok(not g.discoveries.shown(aw).has(p0), "out of sight it stays hidden")
	g.discoveries.step(aw, p0.p + Vector2(F.SIGHT_R - 50.0, 0.0))
	ok(g.discoveries.shown(aw).has(p0) and g.intel.knows("place", F.place_key(aw, int(p0.id))), "a close pass finds it, as a place record")
	if stub != null:
		g.S.worlds[aw].stub = stub
	if hide.size() > 1:
		var p1: Dictionary = hide[1]
		F.reveal_places(aw, p1.p, 10.0, "scanner ping")
		ok(g.discoveries.shown(aw).has(p1) and str(g.intel.rec("place", F.place_key(aw, int(p1.id))).src) == "scanner ping", "a ping in range finds one too")

func test_brokers():
	var B = g.brokers
	var I = g.intel
	var R = g.routes
	var k := func(key: String) -> int: return g.db.system_by_key(key)
	var cr: int = k.call("crossroads")
	var fp: int = k.call("free_port")
	var far: int = k.call("farwatch")
	g.S.play_time = 1000.0
	ok(B.BROKERS.size() >= 5 and B.BROKERS.keys().all(func(b): return k.call(str(b)) >= 0), "every broker sits in a real system")
	# done when: a broker at Crossroads sells a Veil chart
	g.S.current = g.universe.station_planet(cr)
	g.S.player = g.fuel.pump().p
	ok(B.here() == "crossroads", "docked with the Crossroads broker")
	var stock: Array = B.stock("crossroads")
	var veil: Array = stock.filter(func(x): return str(x.kind) == "passage" and str(x.title).contains("Veil"))
	ok(veil.size() == 1 and not str(veil[0].title).contains("Aurora"), "the Crossroads broker sells a Veil chart, named by its region")
	g.S.credits = 50000.0
	ok(B.buy("crossroads", "passage", "aurora-crossroads") == "" and R.known(R.of("aurora-crossroads")), "bought: the Veil passage is on the map")
	ok(is_equal_approx(float(B.st().spent), 3000.0), "and the broker counts what you spent")
	# what the broker pays nothing for: starting charts, nav beacons, its own stock
	var home_c: Dictionary = I.rec("chart", g.db.system_of(0))
	ok(B.worth(home_c, "crossroads") == 0.0, "starting charts are common knowledge")
	ok(B.worth(I.rec("passage", "aurora-crossroads"), "free_port") == 0.0, "a bought chart sells for nothing anywhere")
	# a found passage and a survey are worth something, rarer is worth more
	R.discover("glacier-haven", "scanner ping")
	var pas: Dictionary = I.rec("passage", "glacier-haven")
	var v1: float = B.worth(pas, "free_port")
	ok(v1 > 0.0, "a found passage sells (%d CR)" % int(v1))
	g.galaxy.reveal(far, 2, "charting")
	g.galaxy.reveal(k.call("highbank"), 2, "charting")
	var vf: float = B.worth(I.rec("chart", far), "crossroads")
	var vh: float = B.worth(I.rec("chart", k.call("highbank")), "crossroads")
	ok(vf > vh and vh > 0.0, "a Farwatch survey is worth more than a Highbank one (%d > %d)" % [int(vf), int(vh)])
	# no infinite resale: once per broker, halving across brokers
	ok(is_equal_approx(B.sell(pas, "free_port"), v1), "sold once for its worth")
	ok(B.worth(pas, "free_port") == 0.0 and B.sell(pas, "free_port") == 0.0, "the same broker never pays twice")
	var v2: float = B.worth(pas, "crossroads")
	ok(v2 > 0.0 and v2 <= v1 * B.SPREAD + 1.0, "the next broker pays half (%d)" % int(v2))
	var c0 := float(g.S.credits)
	for i in range(5):
		for b in B.BROKERS:
			B.sell_all(str(b))
	var gained := float(g.S.credits) - c0
	var c1 := float(g.S.credits)
	for i in range(3):
		for b in B.BROKERS:
			B.sell_all(str(b))
	ok(is_equal_approx(float(g.S.credits), c1) and gained > 0.0, "selling round every broker again pays nothing more")
	ok(B.offers("crossroads").is_empty(), "nothing left the Crossroads broker would buy")
	# a survey sold after its chart pays only the difference
	var aw: int = k.call("abandoned_works")
	g.galaxy.reveal(aw, 1, "charting")
	var ch1: Dictionary = I.rec("chart", aw)
	var p1: float = B.sell(ch1, "vharr_gate")
	g.galaxy.reveal(aw, 2, "charting")
	var p2: float = B.worth(I.rec("chart", aw), "vharr_gate")
	var fresh2: float = B.worth(I.rec("chart", aw), "anvil")
	ok(p1 > 0.0 and p2 > 0.0 and p2 < fresh2, "the survey after its chart pays the difference")
	# surveys, site charts and market readings bought from a broker
	g.S.current = g.universe.station_planet(cr)
	stock = B.stock("crossroads")
	var sv: Array = stock.filter(func(x): return str(x.kind) == "survey")
	ok(not sv.is_empty(), "the broker sells surveys of nearby systems")
	var tsi := int(sv[0].si)
	ok(B.buy("crossroads", "survey", str(tsi)) == "" and I.surveyed(tsi) and str(I.rec("chart", tsi).src).begins_with("broker"), "a bought survey shows on the map, from the broker")
	ok(B.worth(I.rec("chart", tsi), "free_port") == 0.0, "and is worth nothing to sell on")
	var pz: Array = stock.filter(func(x): return str(x.kind) == "prices")
	if not pz.is_empty():
		var psi := int(pz[0].si)
		ok(B.buy("crossroads", "prices", str(psi)) == "" and not I.prices(psi).is_empty() and str(I.rec("prices", psi).src).begins_with("broker"), "bought market prices are a reading from the broker")
	var ps: Array = []
	for b in B.BROKERS:
		for x in B.stock(str(b)):
			if str(x.kind) == "places":
				ps.append([str(b), x])
	ok(not ps.is_empty(), "some broker sells a region site chart")
	if not ps.is_empty():
		var bb: String = ps[0][0]
		var it: Dictionary = ps[0][1]
		g.S.credits = 1.0e6
		var n: int = B.places(int(it.si)).size()
		ok(B.buy(bb, "places", str(it.id)) == "" and B.places(int(it.si)).is_empty() and n > 0, "a site chart reveals the region's hidden places")
	# market readings age: a fresh one sells, a stale one does not
	var gla: int = k.call("ember")
	g.merchant.observe(gla)
	var pr: Dictionary = I.rec("prices", gla)
	var pv: float = B.worth(pr, "farwatch")
	ok(pv > 0.0, "fresh market prices sell to a far broker")
	ok(B.worth(pr, "farwatch") > B.worth(pr, "free_port") and B.worth(pr, "free_port") > 0.0, "less to the broker next door")
	g.S.play_time += float(g.merchant.STALE) * 0.5
	ok(B.worth(I.rec("prices", gla), "farwatch") < pv, "and less as they age")
	g.S.play_time += float(g.merchant.STALE)
	ok(B.worth(I.rec("prices", gla), "farwatch") == 0.0, "stale prices are worth nothing")
	# the sales survive a save
	var path := "user://test_brokers.save"
	ok(g.saver.save(path), "save with broker sales")
	g.S = g.new_state(true)
	ok(g.saver.load_game(path) and B.sold_to("free_port", pas), "what you sold each broker survives a save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for b in [".bak1", ".bak2"]:
		if FileAccess.file_exists(path + b):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + b))
	# the broker's desk: an INTEL tab on the Crossroads contract board
	g.S.current = g.universe.station_planet(cr)
	g.S.player = g.fuel.pump().p
	g.galaxy.reveal(k.call("narrows"), 2, "charting")
	var CB = preload("res://src/stations/contract_board.gd")
	var bd = CB.Board.new(g, null, "legal")
	g.add_child(bd)
	bd.layout()
	ok(bd.kiosk_tabs().any(func(t): return str(t[0]) == "intel"), "the Crossroads board has an INTEL tab")
	bd.pick_tab("intel")
	var bars: Array = bd.actions.find_children("*", "Button", true, false).filter(func(x): return not x.is_queued_for_deletion())
	ok(bars.size() >= 2 and bars.any(func(x): return (x as Button).text.begins_with("Sell")), "it lists what is for sale and what the broker would buy (%d bars)" % bars.size())
	bd.free()
	g.S.current = g.universe.station_planet(k.call("kepler"))
	ok(B.here() == "" and fp >= 0, "no broker at Kepler")

func test_intel():
	var I = g.intel
	var R = g.routes
	var k := func(key: String) -> int: return g.db.system_by_key(key)
	var gla: int = k.call("glacier")
	var hav: int = k.call("haven")
	var far: int = k.call("farwatch")
	g.S.play_time = 1000.0
	# charts are wrapped, not copied: level reads S.galaxy.known
	ok(I.level(far) == g.galaxy.known(far) and I.level(far) == 0 and I.rec("chart", far).is_empty(), "an unknown system has no chart record")
	g.galaxy.reveal(far, 1, "test broker")
	var c: Dictionary = I.rec("chart", far)
	ok(I.charted(far) and not I.surveyed(far) and int(c.data.level) == 1, "a chart is learned through the galaxy fog")
	ok(str(c.src) == "test broker" and float(c.t) == 1000.0 and I.permanent(c), "with its source and time, permanent")
	var home_c: Dictionary = I.rec("chart", g.db.system_of(int(g.S.current)))
	ok(str(home_c.src) == I.START_SRC and float(home_c.t) == 0.0, "starting charts read as such")
	# passages: hidden until found, then permanent with their source
	var pas: Dictionary = R.of("glacier-haven")
	ok(not I.route_known(pas) and I.rec("passage", "glacier-haven").is_empty(), "a hidden passage is unknown to intel")
	R.discover("glacier-haven", "survey contract")
	var pr: Dictionary = I.rec("passage", "glacier-haven")
	ok(I.route_known(pas) and R.known(pas) and str(pr.src) == "survey contract", "found: known to routes and intel, with its source")
	ok(I.records("passage").size() == 1 and I.records("chart").size() == I.records("chart").filter(func(r): return I.charted(int(r.si))).size(), "records lists what you know")
	# permanent discoveries never expire
	g.S.play_time = 1.0e7
	ok(I.charted(far) and I.route_known(pas) and is_equal_approx(I.confidence(I.rec("chart", far)), 1.0), "permanent discoveries never expire or fade")
	g.S.play_time = 1000.0
	# timed intel: confidence fades, then it expires and is pruned
	var tip: Dictionary = I.learn("tip", "convoy-1", hav, "bar rumour", {"note": "a convoy"}, 600.0, 0.8)
	ok(I.knows("tip", "convoy-1") and is_equal_approx(I.confidence(tip), 0.8), "a timed tip is learned at full confidence")
	g.S.play_time = 1300.0
	var half: float = I.confidence(I.rec("tip", "convoy-1"))
	ok(half < 0.8 and half > 0.8 * I.FADE, "and fades with age (%.2f)" % half)
	ok(I.records("", hav).any(func(r): return str(r.kind) == "tip"), "listed with the system it is about")
	g.S.play_time = 1700.0
	ok(not I.knows("tip", "convoy-1") and I.records("tip").is_empty(), "past its life it expires")
	ok(I.st().recs.has("tip:convoy-1") and I.prune() == 1 and not I.st().recs.has("tip:convoy-1"), "and is pruned from the save")
	# a permanent record is not replaced by a weaker timed one
	I.learn("cache", "gla-1", gla, "explorer log", {}, 0.0, 1.0)
	I.learn("cache", "gla-1", gla, "rumour", {}, 300.0, 0.5)
	ok(str(I.rec("cache", "gla-1").src) == "explorer log" and I.permanent(I.rec("cache", "gla-1")), "a rumour never downgrades a permanent find")
	# merchant readings are timed intel: stale after merchant.STALE
	g.merchant.observe(gla)
	var p: Dictionary = I.rec("prices", gla)
	ok(not p.is_empty() and str(p.src) == "visit" and is_equal_approx(float(p.ttl), float(g.merchant.STALE)) and is_equal_approx(float(p.conf), 1.0), "price readings are timed records")
	g.S.play_time = 1700.0 + float(g.merchant.STALE) + 1.0
	p = I.rec("prices", gla)
	ok(I.expired(p) and bool(I.prices(gla).stale) and is_equal_approx(float(p.conf), I.STALE_CONF), "stale prices read as expired, low confidence")
	# the planner's cache key moves when knowledge changes
	var s0: int = I.sig()
	g.galaxy.reveal(k.call("pale_reach"), 1, "test")
	ok(I.sig() != s0, "learning a chart changes the planner's knowledge key")
	# persistence across save and load
	I.learn("tip", "raid-2", hav, "fixer", {"n": 3}, 900.0, 0.9)
	var path := "user://test_intel.save"
	ok(g.saver.save(path), "save with intel")
	g.S = g.new_state(true)
	ok(g.saver.load_game(path), "load")
	var back: Dictionary = I.rec("tip", "raid-2")
	ok(not back.is_empty() and str(back.src) == "fixer" and int(back.data.n) == 3, "timed intel survives a save")
	ok(I.charted(far) and str(I.rec("chart", far).src) == "test broker" and I.route_known(R.of("glacier-haven")) and str(I.rec("passage", "glacier-haven").src) == "survey contract", "charts, passages and their sources survive a save")
	ok(not I.rec("prices", gla).is_empty(), "price readings survive a save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for b in [".bak1", ".bak2"]:
		if FileAccess.file_exists(path + b):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + b))
	# done when: the map and planner read knowledge only through intel
	for f in ["galaxy/galaxy_map.gd", "galaxy/planner.gd", "ui/win_galaxy.gd", "galaxy/borders.gd"]:
		var src := FileAccess.get_file_as_string("res://src/" + f)
		ok(src != "" and not src.contains("galaxy.known(") and not src.contains("routes.known(") and not src.contains("galaxy.seen_age(") and not src.contains("merchant.known("), "%s reads knowledge only through intel" % f)
	# old saves: no intel section, still everything known reads fine
	g.S.erase("intel")
	ok(I.charted(far) and str(I.rec("chart", far).src) == I.START_SRC, "an older save without intel reads its charts as starting charts")

func test_orgs():
	var og = g.orgs
	var rp = g.reputation
	var law = g.law
	var cb = g.contraband
	var uv = g.universe
	g.authority.refresh()
	var k := func(key: String) -> int: return g.db.system_by_key(key)
	var prime: int = k.call("concord_prime")
	var fp: int = k.call("free_port")
	var gal: int = k.call("outlaw_port")
	var nar: int = k.call("narrows")
	var hav: int = k.call("haven")
	var set_rank := func(key: String, r: int):
		og.st().rep[key] = -450.0 if r == 0 else float(og.STEPS[r - 1]) + 1.0
	# organisations are data, below faction level
	ok(og.keys().size() >= 8, "organisations are data (%d)" % og.keys().size())
	var kinds := {}
	for key in og.keys():
		kinds[og.kind_of(key)] = true
	ok(kinds.has("authority") and kinds.has("guild") and kinds.has("syndicate") and kinds.has("settlement"), "authorities, guilds, syndicates and settlements")
	ok(og.dock_org(gal) == "lantern" and og.org_of_contact("crowe") == "lantern" and og.org_of_contact("harrow") == "cinder_hand", "the Lantern Syndicate runs Gallows Rock and Vesna Crowe works for it")
	ok(og.present(prime).has("customs") and og.rank("customs") == 2, "Concord Customs works Concord Prime; everyone starts Neutral")
	# done when: helping the syndicate costs Concord standing only through crimes the law sees
	var conc: float = g.factions.standing("concord")
	var cust: float = og.value("customs")
	for i in range(4):
		g.bus.emit_event("contract", {"id": "haul:%d" % (900 + i), "kind": "haul", "state": "done", "org": "lantern", "contact": "crowe", "wi": uv.station_planet(prime)})
	g.bus.emit_event("cargo_sold", {"wi": uv.station_planet(gal), "station": gal, "res": "starsalt", "amount": 12, "credits": 3000.0, "illegal": true})
	ok(og.rank("lantern") >= 3, "four Lantern runs and a fence sale: the syndicate is %s" % og.rank_name("lantern"))
	ok(g.factions.standing("concord") == conc and og.value("customs") == cust, "and the Concord and its customs think no less of you: nobody saw anything")
	var lan: float = og.value("lantern")
	g.S.current = uv.station_planet(prime)
	law.report("contraband", -1, Vector2.INF, {"witnessed": true})
	ok(g.factions.standing("concord") < conc and og.value("customs") < cust, "a contraband crime the Concord sees costs Concord standing and Customs standing")
	ok(og.value("lantern") == lan, "a crime is no business of the syndicate")
	law.st().wanted = {}
	law.st().fines = {}
	law.st().spread = {}
	law.st().wide = {}
	# docking: a Hostile dock organisation refuses clearance
	for r in range(6):
		set_rank.call("lantern", r)
		ok((og.dock_refusal(gal) != "") == (r == 0), "Gallows Rock docking at %s: %s" % [rp.RANKS[r], "refused" if r == 0 else "cleared"])
	g.S.current = uv.station_planet(gal)
	set_rank.call("lantern", 0)
	ok(rp.refusal(gal) != "", "and its shops and fence refuse you too")
	# prices: fence by the syndicate's rank
	cb.st().sold = {}
	var base_p := 0.0
	for r in [2, 0, 1, 3, 4, 5]:
		set_rank.call("lantern", r)
		var p: float = cb.price("starsalt")
		if r == 2:
			base_p = p
		else:
			ok(is_equal_approx(p, roundf(base_p * float(og.SELL[r]))) or absf(p - base_p * float(og.SELL[r])) <= 1.0, "Lantern %s: fence pays %d%% (%s vs %s CR)" % [rp.RANKS[r], roundi(float(og.SELL[r]) * 100.0), g.fmt(p), g.fmt(base_p)])
	# prices: fuel at a colony dock, tolls at the Narrows, shops at the free port
	set_rank.call("colonies", 2)
	var f0: float = g.fuel.unit_price(hav)
	set_rank.call("colonies", 4)
	ok(g.fuel.unit_price(hav) < f0, "Trusted by the Colonies Compact: Haven fuel is cheaper")
	set_rank.call("colonies", 1)
	ok(g.fuel.unit_price(hav) > f0, "Unfriendly: dearer")
	set_rank.call("charter", 2)
	var d0: float = rp.discount(fp)
	set_rank.call("charter", 5)
	ok(rp.discount(fp) >= 0.15 and rp.discount(fp) > d0, "Honoured by the Charter Board: %d%% off free-port shops" % roundi(rp.discount(fp) * 100.0))
	# contracts: work it posts pays by rank; Hostile posts none
	for r in range(6):
		set_rank.call("lantern", r)
		var offs: Array = [{"id": 1, "pay": 1000.0, "contact": "crowe"}, {"id": 2, "pay": 1000.0}]
		og.tag_offers(offs, gal)
		if r == 0:
			ok(offs.size() == 1 and int(offs[0].id) == 2, "Hostile: the syndicate posts you no work (an open-board haul stays)")
		else:
			ok(offs.size() == 2 and str(offs[0].org) == "lantern" and is_equal_approx(float(offs[0].pay), roundf(1000.0 * float(og.PAY[r]))), "Lantern %s: its runs pay %d%%" % [rp.RANKS[r], roundi(float(og.PAY[r]) * 100.0)])
	# access: inner circle, fast lane, queue skip
	set_rank.call("lantern", 2)
	var cap0: int = g.smuggling.tier_cap("crowe")
	set_rank.call("lantern", 3)
	ok(g.smuggling.tier_cap("crowe") == mini(4, cap0 + 1), "Friendly with the syndicate: its fixers offer runs a tier harder")
	for r in range(6):
		set_rank.call("customs", r)
		var want: float = 0.5 if r >= 4 else (0.75 if r == 3 else 1.0)
		ok(is_equal_approx(og.scan_mult(prime), want), "Customs %s: scan chance x%s in Concord space" % [rp.RANKS[r], str(want)])
	set_rank.call("customs", 2)
	set_rank.call("toll_line", 2)
	ok(not og.queue_skip(nar), "Neutral with the Toll Line Wardens: you queue like everyone")
	set_rank.call("toll_line", 3)
	ok(og.queue_skip(nar) and not og.queue_skip(prime), "Friendly: waved to the front of the Narrows gates, and only there")
	# betrayal: declaring a fixer's load
	set_rank.call("lantern", 3)
	lan = og.value("lantern")
	cust = og.value("customs")
	g.merchant.st().jobs = [{"id": 77, "contact": "crowe", "res": "starsalt", "n": 5, "org": "lantern"}]
	g.S.current = uv.station_planet(prime)
	cb.st().hold = {"starsalt": 5}
	g.smuggling.declare(prime)
	ok(og.value("lantern") < lan and og.value("customs") > cust, "declaring Crowe's load: Customs approve, the syndicate remembers")
	g.merchant.st().jobs = []
	# the Reputation page lists them
	if g.ui != null:
		var page := VBoxContainer.new()
		preload("res://src/ui/win_reputation.gd").new(g.ui).build_orgs(page)
		var txt := ""
		for c in page.get_children():
			for l in c.find_children("*", "Label", true, false) + ([c] if c is Label else []):
				txt += (l as Label).text + "\n"
		page.free()
		ok(txt.contains("Lantern Syndicate") and txt.contains("Gulf Settlers' Pact"), "the Reputation page lists the organisations")

func test_smuggling():
	var sm = g.smuggling
	var cb = g.contraband
	var m = g.merchant
	var law = g.law
	var G = g.gates
	var uv = g.universe
	g.authority.refresh()
	var k := func(key: String) -> int: return g.db.system_by_key(key)
	var prime: int = k.call("concord_prime")
	var fp: int = k.call("free_port")
	var ch: int = k.call("clan_hold")
	var gal: int = k.call("outlaw_port")
	var keth: int = k.call("keth")
	var clear := func():
		cb.st().hold = {}
		cb.st().hidden = {}
		cb.st().ghost = {}
		cb.scan_t = -1.0
		sm.hail = {}
		law.st().wanted = {}
		law.st().fines = {}
		law.st().spread = {}
		law.st().wide = {}
	g.S.credits = 100000.0
	# contacts are data, met by docking at their station
	ok(sm.contacts().size() >= 5 and sm.contact_at(gal) == "crowe" and sm.contact_at(ch) == "harrow", "smuggler contacts work out of Gallows Rock, Clan Hold and more")
	for c in sm.contacts():
		var csi: int = sm.contact_si(c)
		var legal := true
		for gd in sm.contact(c).goods:
			if g.authority.illegal_good(str(gd), csi):
				legal = false
		ok(legal, "%s deals only goods that are legal on their own dock" % str(sm.contact(c).name))
	ok(not sm.met("crowe") and sm.runs_for(gal).is_empty(), "a contact you have not met posts nothing")
	ok(sm.meet(gal) and sm.met("crowe") and sm.trust("crowe") == 0 and not sm.meet(gal), "docking at Gallows Rock meets Vesna Crowe, once")
	for key in ["concord_prime", "highbank", "kepler", "ember", "glacier", "aurora", "free_port", "haven", "crossroads"]:
		g.progress.open_system(k.call(key))
	# route risk: customs checks where the load is banned, on the quiet route
	ok(sm.exposure(ch, k.call("anvil"), "starsalt") == 0.0, "Starsalt from Clan Hold to Anvil is legal all the way: no risk")
	var rp: float = sm.exposure(fp, prime, "starsalt")
	ok(rp > 0.3, "Starsalt into Concord Prime passes customs patrols (risk %d%%)" % roundi(rp * 100.0))
	ok(sm.exposure(fp, prime, "burnrush") >= rp, "Burnrush, banned at the free port too, is at least as exposed")
	# pay reflects risk, route and trust
	ok(sm.run_pay(2, "starsalt", 10, 0.6) > sm.run_pay(2, "starsalt", 10, 0.1), "a riskier run pays more")
	ok(sm.run_pay(4, "starsalt", 10, 0.3) > sm.run_pay(1, "starsalt", 10, 0.3), "a longer route pays more")
	ok(sm.run_pay(2, "starsalt", 10, 0.3, 4) > sm.run_pay(2, "starsalt", 10, 0.3, 0), "a contact who trusts you pays more")
	var legal_pay: float = g.pay.tidy((g.pay.rate(g.pay.flying_rank()) * (m.HAUL_MIN + m.HAUL_HOP * 2) + 10 * float(m.GOODS.parts.price) * 0.35))
	ok(sm.run_pay(2, "starsalt", 10, 0.4) > legal_pay * 1.8, "a smuggling run pays far more than legal freight on the same route (%s vs %s)" % [g.fmt(sm.run_pay(2, "starsalt", 10, 0.4)), g.fmt(legal_pay)])
	# runs: banned at the drop, within the contact's trust
	var runs: Array = sm.runs_for(gal)
	ok(not runs.is_empty(), "Crowe posts smuggling runs (%d)" % runs.size())
	var good := true
	for r in runs:
		if str(r.twist) != "smuggle" or str(r.contact) != "crowe" or not g.authority.illegal_good(str(r.res), int(r.to)) or int(r.tier) > sm.tier_cap("crowe") or float(r.pay) <= 0.0:
			good = false
	ok(good, "every run carries a good banned at its drop, at a tier Crowe trusts you with")
	ok(sm.runs_for(gal).is_empty(), "then she waits before posting more")
	if g.ui != null and g.ui.get("apps") != null:
		var page := VBoxContainer.new()
		g.ui.apps.build_law(page)
		var txt := ""
		for c in page.get_children():
			if c is Label:
				txt += (c as Label).text + "\n"
		page.free()
		ok(txt.contains("Vesna Crowe"), "the Wristlink law page lists the contacts you have met")
	ok(sm.run_text(runs[0]).contains("Vesna Crowe") and sm.run_text(runs[0]).contains("never insured"), "the board says who it is for, the customs on the way and no insurance")
	# the open board no longer posts smuggling runs
	var any_smuggle := false
	for i in range(60):
		if str(m.make_offer(fp, prime).twist) == "smuggle":
			any_smuggle = true
	ok(not any_smuggle, "smuggling runs come from contacts, not the open cargo board")
	# trust grows with deliveries and opens riskier runs
	var cap0: int = sm.tier_cap("crowe")
	sm.on_run({"contact": "crowe", "pay": 1000.0}, true)
	sm.on_run({"contact": "crowe", "pay": 1000.0}, true)
	ok(sm.trust("crowe") == 2 and sm.tier_cap("crowe") == cap0 + 2, "two deliveries: trust 2, runs two tiers harder")
	sm.on_run({"contact": "crowe"}, false)
	ok(sm.trust("crowe") == 1 and int(sm.st().lost) == 1, "a lost load costs trust")
	# insurance refuses contraband
	clear.call()
	m.st().hold = {"parts": 5}
	cb.st().hold = {"starsalt": 3}
	ok(not m.insure() and m.insure_lock() != "", "underwriters won't cover a hold with contraband aboard")
	cb.st().hold = {}
	ok(m.insure() and float(m.st().insured) > 0.0, "legal freight alone can be insured")
	g.bus.emit_event("scanned", {"by": "police", "wi": int(g.S.current), "found": {"starsalt": 1}})
	ok(float(m.st().insured) == 0.0, "a scan that finds contraband voids the policy")
	m.st().hold = {}
	# the hail: declare in Concord space (no bribes there)
	clear.call()
	g.S.current = uv.station_planet(prime)
	cb.st().hold = {"starsalt": 6}
	cb.start_scan(g.S.player, "police")
	var pr: Dictionary = sm.prompt()
	ok(sm.hailing("scan") and str(pr.get("yes", "")) == "Declare" and not pr.has("alt"), "carrying Starsalt in Concord space, police hail you first; Concord officers take no bribes")
	cb.step_scan(5.0, false)
	ok(cb.scan_t > 0.0 and cb.count("hold") == 6, "the scan waits for your answer")
	ok(sm.choose("declare") == "declared" and cb.count("hold") == 0 and law.wanted(prime) == 0 and law.fines(prime) == 0.0 and cb.scan_t < 0.0, "declaring hands the goods over with nothing on your record")
	# no hail when nothing aboard is banned here
	clear.call()
	g.S.current = uv.station_planet(fp)
	cb.st().hold = {"starsalt": 4}
	cb.start_scan(g.S.player, "customs")
	ok(not sm.hailing(), "Starsalt is legal at the free port: no hail")
	# bribes in Clan space
	clear.call()
	g.S.current = uv.station_planet(ch)
	cb.st().hold = {"spawnglass": 2, "starsalt": 5}
	cb.start_scan(g.S.player, "customs")
	pr = sm.prompt()
	var price: float = float(sm.hail.get("bribe", 0.0))
	ok(pr.has("alt") and price > 0.0 and sm.odds(ch) >= 0.5, "Clan officials take bribes (%s CR, odds %d%%)" % [g.fmt(price), roundi(sm.odds(ch) * 100.0)])
	sm.hail.odds = 1.0
	var cr := float(g.S.credits)
	ok(sm.choose("bribe") == "bribed" and is_equal_approx(float(g.S.credits), cr - price) and cb.count("hold") == 7 and cb.scan_t < 0.0 and law.fines(ch) == 0.0, "a bribe taken: paid, waved through, every unit kept")
	cb.start_scan(g.S.player, "customs")
	sm.hail.odds = 0.0
	cr = float(g.S.credits)
	ok(sm.choose("bribe") == "refused" and float(g.S.credits) == cr and law.fines(ch) > 0.0 and int(cb.st().hold.get("spawnglass", 0)) == 0 and int(cb.st().hold.get("starsalt", 0)) == 5, "a bribe refused: reported (a fine under Clan law) and the scan takes the glass at once")
	# odds drop with your record
	law.set_wanted(ch, 2)
	ok(sm.odds(ch) < g.authority.corruption(ch), "a wanted pilot's bribe is a bigger gamble")
	# staying quiet: the scan runs when the hail times out
	clear.call()
	cb.st().hold = {"spawnglass": 1}
	cb.start_scan(g.S.player, "customs")
	sm.step(sm.HAIL_TIME + 0.1)
	ok(not sm.hailing() and cb.scan_t > 0.0, "no answer is staying quiet: the scan starts")
	for i in range(40):
		cb.step_scan(0.1, false)
	ok(cb.count("hold") == 0, "and finds what is in the open hold")
	# the Swarm takes no bribes
	clear.call()
	g.S.current = uv.station_planet(keth)
	cb.st().hold = {"spawnglass": 1}
	cb.start_scan(g.S.player, "customs")
	ok(sm.hailing() and not sm.prompt().has("alt"), "Swarm wardens take no bribes")
	# the hail at a gate: declare, then the gate spools
	clear.call()
	var vgate: int = k.call("vharr_gate")
	g.S.current = g.db.capital_planet(vgate)
	uv.st().drive = uv.DRIVE_TANK
	var gt: Dictionary = G.toward(vgate, k.call("narrows"))
	g.S.player = Vector2(gt.p)
	cb.st().hold = {"spawnglass": 3}
	G.seq = {}
	ok(G.start(gt), "into the Vharr Gate with glass aboard")
	for i in range(30):
		if G.phase() == "hail":
			break
		G.seq.phase = "queue"
		G.seq.ahead = 0
		G.seq.t = 0.0
		G.step(0.01)
	ok(G.phase() == "hail" and sm.hailing("gate") and G.hud_text() == "CUSTOMS HAIL", "Vharr customs hail you at the gate")
	sm.choose("declare")
	ok(G.phase() == "spool" and cb.count("hold") == 0, "declared: the glass is seized and the gate spools")
	G.seq = {}
	# paperwork: a Clan clerk loses the report before your warrant spreads
	clear.call()
	var cwi: int = uv.station_planet(ch)
	law.on_crime({"kind": "murder", "wi": cwi, "p": Vector2.ZERO, "witnessed": true})
	ok(law.st().spread.has("clans") and sm.paper_price(ch) > 0.0, "a Clan warrant about to spread can be bought off here (%s CR)" % g.fmt(sm.paper_price(ch)))
	ok(sm.lose_paperwork(ch) and not law.st().spread.has("clans") and law.local_wanted(ch) == 2, "the report is lost: the warrant stays in Clan Hold")
	law.on_crime({"kind": "murder", "wi": uv.station_planet(prime), "p": Vector2.ZERO, "witnessed": true})
	ok(law.st().spread.has("concord") and sm.paper_price(prime) == 0.0, "Concord clerks can't be bought")
	clear.call()
	g.S.current = 0
	g.S.player = Vector2(0, 60)

# ------------------------------------------------- route records (task 4.1)

func test_routes():
	var R = g.routes
	var gal = g.galaxy
	var k := func(key): return g.db.system_by_key(key)
	ok(R.all().size() == g.db.routes.size() and R.all().size() == 51, "every atlas route has a record (%d)" % R.all().size())
	var hw: Dictionary = R.between(k.call("free_port"), k.call("clan_hold"))
	ok(not hw.is_empty() and R.cls(hw) == "highway" and R.toll(hw) > 0.0, "Free Port to Clan Hold is a toll highway")
	var ln: Dictionary = R.between(k.call("kepler"), k.call("ember"))
	ok(R.cls(ln) == "lane" and R.toll(ln) == 0.0 and R.fuel_mult(ln) == 1.0, "Kepler to Ember is a free lane")
	ok(R.fuel_mult(R.of("glacier-haven")) == 1.5 and R.of("anvil-abandoned_works").has("unstable"), "route mechanics come from the atlas data")
	# a jump uses each route's fuel and toll
	var u = g.universe
	u.st().drive = u.DRIVE_TANK
	g.S.current = g.db.capital_planet(k.call("free_port"))
	var clan: int = g.db.capital_planet(k.call("clan_hold"))
	ok(gal.route(k.call("free_port"), k.call("clan_hold"), false).size() == 2, "Clan Hold is one highway from Free Port")
	ok(is_equal_approx(u.drive_cost(clan), u.DRIVE_JUMP * 0.6), "a highway burns less drive fuel (%.1f)" % u.drive_cost(clan))
	ok(u.toll_cost(clan) == R.toll(hw) and u.toll_cost(int(g.S.current)) == 0.0, "the highway charges its toll")
	var ember: int = g.db.capital_planet(k.call("ember"))
	ok(is_equal_approx(u.drive_cost(ember), u.DRIVE_JUMP) and u.toll_cost(ember) == 0.0, "a lane burns the standard fuel, no toll")
	g.S.credits = 0.0
	ok("toll" in u.travel_lock(clan), "no credits, no highway: " + u.travel_lock(clan))
	ok(u.travel_lock(ember) == "", "a free lane still works with no credits")
	g.S.credits = 10000.0
	ok(u.travel_lock(clan) == "", "with credits the highway is open")
	# a blockade closes a route; the path goes round it, or there is none
	g.S.current = g.db.capital_planet(k.call("kepler"))
	ok(gal.route(k.call("kepler"), k.call("ember"), false).size() == 2, "Kepler to Ember direct")
	R.blockade("kepler-ember", 600.0, "rust")
	ok(R.status(ln) == "blockaded" and not R.usable(ln), "a blockaded route can't be used")
	var detour: Array = gal.route(k.call("kepler"), k.call("ember"), false)
	ok(detour.size() == 3, "the route goes round the blockade (%s)" % str(detour))
	ok(u.drive_cost(ember) > u.DRIVE_JUMP * 1.5, "going round costs more fuel")
	for r in R.touching(k.call("ember")):
		R.blockade(str(r.id), 600.0)
	ok(gal.route(k.call("kepler"), k.call("ember"), false).is_empty() and gal.jump_lock(k.call("ember")) != "", "a system cut off by blockades can't be jumped to: " + gal.jump_lock(k.call("ember")))
	g.S.play_time = float(g.S.play_time) + 601.0
	ok(R.status(ln) == "open" and gal.jump_lock(k.call("ember")) == "", "blockades end on time")
	R.blockade("kepler-ember", 600.0)
	R.lift("kepler-ember")
	ok(R.usable(ln), "a lifted blockade reopens the route")
	# unknown routes are unusable
	var gulf: Dictionary = R.of("farwatch-pale_reach")
	ok(not R.known(gulf) and not R.usable(gulf), "the Eastern Gulf lane starts unknown")
	gal.reveal(k.call("farwatch"), 2)
	ok(R.known(gulf), "surveying Farwatch makes its lane known")
	var pas: Dictionary = R.of("glacier-haven")
	ok(not R.known(pas) and not R.neighbours(k.call("glacier")).has(k.call("haven")), "a hidden passage starts unknown")
	ok(R.discover("glacier-haven") and R.known(pas) and not R.discover("glacier-haven"), "discovering a passage records it once")
	ok(R.usable(pas) and R.neighbours(k.call("glacier")).has(k.call("haven")), "a known passage can be jumped (task 4.3)")
	ok(not R.discover("kepler-ember"), "established routes are not discovered")
	# unstable routes open and close on their cycle
	var un: Dictionary = R.of("anvil-abandoned_works")
	var seen := {}
	for h in range(0, 10):
		seen[R.unstable_open(un, h * 1800.0)] = true
	ok(seen.size() == 2, "an unstable route opens and closes over its cycle")
	ok(R.unstable_flip_in(un, 0.0) > 0.0 and R.unstable_open(ln, 12345.0), "stable routes are always open")
	# blockades are saved with the galaxy
	R.blockade("aurora-glacier", 300.0, "vharr")
	ok(g.S.galaxy.route_block.has("aurora-glacier"), "blockades live in the saved galaxy state")

func aux_of(key: String) -> int:
	for i in range(g.db.data.EQUIPMENT.aux.size()):
		if g.db.data.EQUIPMENT.aux[i].has(key):
			return i
	return 0

func hull_of(c: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).get("cls", "")) == c:
			return i
	return -1

## Task 4.3: the jump drive (range, spool, fuel) and passage catches.
func test_jump_drive():
	var R = g.routes
	var gal = g.galaxy
	var u = g.universe
	var k := func(key): return g.db.system_by_key(key)
	var lr := -1
	var sd := -1
	for i in range(g.db.data.EQUIPMENT.aux.size()):
		var e: Dictionary = g.db.data.EQUIPMENT.aux[i]
		if int(e.get("jump", 0)) == 1: sd = i
		if int(e.get("jump", 0)) == 2: lr = i
	ok(sd > 0 and lr > 0 and aux_of("stabiliser") > 0, "jump drives and the stabiliser are aux equipment")
	u.st().drive = u.DRIVE_TANK
	g.S.credits = 100000.0
	var far: int = k.call("farwatch")
	var vg: int = k.call("vharr_gate")
	# no drive: the Eastern Gulf is cut off
	g.S.current = g.db.capital_planet(vg)
	g.S.equipment.aux = 0
	ok(gal.jump_lock(far) != "" and not R.known(R.of("farwatch-vharr_gate")), "without a drive the Gulf can't be reached: " + gal.jump_lock(far))
	# a standard drive is range limited
	g.S.equipment.aux = sd
	ok(R.drive_tier() == 1 and "range" in R.drive_lock(vg, far), "the jump drive can't reach Farwatch: " + R.drive_lock(vg, far))
	ok(gal.jump_lock(far) != "", "so the Gulf is still out of reach")
	# the long-range drive plots the Farwatch passage and reaches the Gulf
	g.S.equipment.aux = lr
	var fv: Dictionary = R.of("farwatch-vharr_gate")
	ok(R.known(fv) and R.usable(fv) and gal.jump_lock(far) == "", "a long-range drive reaches the Eastern Gulf")
	ok(is_equal_approx(u.drive_cost(g.db.capital_planet(far)), u.DRIVE_JUMP * 2.0 * 1.5), "the Farwatch passage burns double fuel, half again for the Gulf")
	g.S.equipment.aux = sd
	ok(not R.usable(fv) and "long-range" in R.catch_lock(fv), "the Farwatch passage needs the long-range drive")
	# a found passage needs knowledge
	g.S.equipment.aux = 0
	var op: int = k.call("outlaw_port")
	g.S.current = g.db.capital_planet(op)
	var of_: Dictionary = R.of("outlaw_port-farwatch")
	ok(not R.usable(of_) and gal.jump_lock(far) != "", "the smugglers' passage is unusable until known")
	R.discover("outlaw_port-farwatch")
	ok(R.usable(of_) and gal.jump_lock(far) == "", "once found, it reaches the Gulf with no drive")
	# Maelstrom gravity shear needs a stabiliser
	R.discover("broodfall-eidolon")
	var bf: int = k.call("broodfall")
	var ei: int = k.call("eidolon")
	g.S.current = g.db.capital_planet(bf)
	ok("stabiliser" in gal.jump_lock(ei), "the Maelstrom needs a stabiliser: " + gal.jump_lock(ei))
	g.S.equipment.aux = sd
	ok("stabiliser" in R.drive_lock(bf, ei), "a drive jump into the Maelstrom needs it too")
	g.S.equipment.aux = aux_of("stabiliser")
	ok(gal.jump_lock(ei) == "", "with a stabiliser the passage to Eidolon opens")
	# hull limits
	R.discover("ironwake-aurora")
	var iw: Dictionary = R.of("ironwake-aurora")
	var big := hull_of("L")
	var hid := int(g.S.hull_id)
	if big >= 0:
		g.S.hull_id = big
		ok("Too big" in R.lock(iw), "L hulls don't fit the Crucible passage")
	g.S.hull_id = hull_of("S")
	ok(R.usable(iw), "small hulls do")
	ok("clearance" in R.catch_lock(R.of("keth-highbank")), "the military corridor waits for clearance (6.1)")
	# a drive jumps round a blockade, after its spool
	g.S.equipment.aux = sd
	var kp: int = k.call("kepler")
	var em: int = k.call("ember")
	g.S.current = g.db.capital_planet(kp)
	for r in R.touching(em):
		R.blockade(str(r.id), 600.0)
	ok(gal.route(kp, em, false).is_empty() and gal.drive_jump(em) and gal.jump_lock(em) == "", "the drive jumps straight to a cut-off system")
	var to: int = g.db.capital_planet(em)
	var cost: float = u.drive_cost(to)
	ok(is_equal_approx(cost, u.DRIVE_JUMP * R.drive_fuel(kp, em)) and cost >= u.DRIVE_JUMP * 1.5, "an off-lane jump costs passage fuel (%.1f)" % cost)
	u.st().ls_ready = 0.0
	ok(u.go(to) and int(g.S.current) != to and u.spool_left() > 0.0, "the drive spools before it jumps")
	# just the spool (a full step would also let the station pump refill the tank)
	u._step_spool(R.spool_time() + 0.5)
	ok(int(g.S.current) == to and is_equal_approx(u.drive(), u.DRIVE_TANK - cost), "after the spool it jumps and burns the fuel (%.1f left)" % u.drive())
	for r in R.touching(em):
		R.lift(str(r.id))
	# ping passages and catches on crossing
	g.S.current = g.db.capital_planet(em)
	ok(R.known(R.of("ember-outlaw_port")) and R.drive_sweep(em).is_empty(), "arriving at Ember, the drive pings the Veil passage once")
	g.S.hull_id = big if big >= 0 else hid
	var hp: float = g.combat.flag_max()
	g.S.flag_hp = hp
	var said: String = R.cross([R.of("foundry-haven")], g.db.capital_planet(k.call("haven")))
	ok((big < 0 or g.combat.flag_hp() < hp) and "slow" in said, "the Dust Bank passage wears big hulls and slows the drive: " + said)
	g.S.hull_id = hid
	g.S.play_time = 100000.0
	g.travel_events.ev = {}
	g.travel_events.st().last = -99999.0
	g.travel_events.st().since = 99
	R.cross([R.of("aurora-crossroads")], g.db.capital_planet(k.call("crossroads")), 0.0)
	ok(str(g.travel_events.ev.get("kind", "")) == "ambush", "pirates can wait at the end of a lawless passage")
	g.travel_events.ev = {}
	g.S.equipment.aux = 0

# ------------------------------------------------------- fuel economy (4.5)

func test_fuel_economy():
	var F = g.fuel
	var u = g.universe
	var k := func(key): return g.db.system_by_key(key)
	var gl: int = k.call("glacier")
	var kp: int = k.call("kepler")
	var far: int = k.call("farwatch")
	var pr: int = k.call("pale_reach")
	var op: int = k.call("outlaw_port")
	ok(F.price(gl) < F.price(kp) and F.price(kp) < F.price(op), "Glacier Drift is cheap, Gallows Rock dear")
	ok(not F.sells(far) and not F.sells(pr) and "None" in F.price_text(far), "the Eastern Gulf sells no drive fuel")
	# station refuel charges the local price
	g.S.credits = 10000.0
	g.S.current = g.db.capital_planet(gl)
	u.st().drive = 50.0
	var c_gl: float = u.refuel_drive(1.0)
	g.S.current = g.db.capital_planet(op)
	u.st().drive = 50.0
	var c_op: float = u.refuel_drive(1.0)
	ok(c_gl > 0.0 and c_op > c_gl * 2.0, "the same top-up costs more at Gallows Rock (%d vs %d CR)" % [int(c_op), int(c_gl)])
	g.S.current = g.db.capital_planet(far)
	u.st().drive = 50.0
	ok(u.refuel_drive(1.0) == 0.0 and is_equal_approx(u.drive(), 50.0), "a Gulf station pumps no drive fuel")
	# remote depots and no fuel stops in the Gulf
	var has_fuel := func(wi: int) -> bool:
		for st in u.sites(wi):
			if str(st.kind) == "fuel":
				return true
		return false
	ok(has_fuel.call(g.db.capital_planet(op)) and has_fuel.call(g.db.capital_planet(k.call("vharr_gate"))), "remote depots keep a fuel stop")
	var gulf_stop := false
	for si in [far, pr]:
		for wi in range(g.db.planets.size()):
			if g.db.system_of(wi) == si and has_fuel.call(wi):
				gulf_stop = true
	ok(not gulf_stop, "no fuel stops in the Gulf")
	# stranded in the Gulf: a plain warning first, then hold fuel or a courier
	g.routes.discover("outlaw_port-farwatch")
	g.explore.chart(far)
	g.explore.chart(pr)
	ok(F.exit_cost(far) < INF, "a known route leads out of Farwatch (%.1f)" % F.exit_cost(far))
	g.S.current = g.db.capital_planet(far)
	g.S.fuel = F.cap()
	F.rescue = {}
	F.courier = {}
	u.st().drive = 3.0
	ok(F.exit_cost(far) > 3.0 and F.drive_stranded(), "too little drive fuel in the Gulf is stranded")
	var cargo: Array = g.S.cargo
	cargo[39] = 2.0
	ok(F.harvest_value() >= 40.0, "fuel cells in the hold count as drive fuel")
	var got: float = F.harvest()
	ok(got >= 40.0 and is_equal_approx(float(cargo[39]), 0.0) and not F.drive_stranded(), "burning them gets you out (+%d, %.1f to leave)" % [int(got), F.exit_cost(far)])
	# stranding always recovers: broke, no cargo, nowhere to buy
	for sys in [far, pr, kp]:
		g.S.current = g.db.capital_planet(sys) if sys != kp else g.galaxy.entry_planet(kp)
		g.S.credits = -500.0
		cargo[39] = 0.0
		cargo[10] = 0.0
		u.st().drive = 0.0
		F.courier = {}
		var stuck: bool = F.drive_stranded()
		if not stuck:
			ok(F.can_buy_here() or u.drive() >= F.exit_cost(sys), "%s: not stranded" % str(g.db.systems[sys].name))
			continue
		F.call_courier()
		ok(not F.courier.is_empty() and float(g.S.credits) < -500.0, "%s: the courier comes on credit" % str(g.db.systems[sys].name))
		F.step_courier(F.COURIER_T * 2.0 + 1.0)
		ok(F.courier.is_empty() and u.drive() >= F.exit_cost(sys) and not F.drive_stranded(), "%s: after the courier you can jump out" % str(g.db.systems[sys].name))
	# the map warns before a one-way trip
	g.S.current = g.db.capital_planet(op)
	g.S.credits = 10000.0
	g.routes.discover("outlaw_port-farwatch")
	u.st().drive = u.DRIVE_TANK * 0.7
	var wg = g.ui.w_galaxy if g.ui.get("w_galaxy") != null else null
	if wg != null:
		ok("not enough to leave" in wg.fuel_text(far, op), "the map warns that Farwatch would strand you: " + wg.fuel_text(far, op))
	u.st().drive = u.DRIVE_TANK
	g.S.cargo[39] = 0.0

# --------------------------------------------------------- archetype effects

func first_of(arch: String) -> int:
	for si in range(5, g.galaxy.count()):
		if g.galaxy.archetype(si) == arch:
			return si
	return -1

## Environmental regions (galaxy redesign 3.1): one lookup for "what
## environment is here", by system, planet or map point.
# ------------------------------------------------- system identities (5.1)

# ------------------------------------------------- Concord batch (5.2)

const CONCORD := ["kepler", "ember", "glacier", "aurora", "concord_prime", "free_port", "highbank"]
## Task 5.3: the Rustbanner Clans' five systems.
const RUSTBANNER := ["clan_hold", "anvil", "cinder", "ironwake", "foundry"]
## Task 5.4: the Vharr Swarm's five systems.
const VHARR := ["vharr_hive", "keth", "silith", "broodfall", "vharr_gate"]
## Task 5.5: independent and contested space.
const FREE := ["haven", "crossroads", "outlaw_port", "narrows", "abandoned_works"]
## Task 5.6: uncharted space past the Eastern Gulf.
const UNCHARTED := ["eidolon", "pale_reach", "farwatch"]

## Task 5.2: the Concord's seven systems each have named worlds, a capital
## city and maker, a landmark in orbit, signature contracts and their own
## music mood and ambience bed.
func test_showcase():
	var gx = g.galaxy
	for k in CONCORD + RUSTBANNER + VHARR + FREE + UNCHARTED:
		var si: int = g.db.system_by_key(k)
		var sc: Dictionary = gx.showcase(si)
		var nm := str(gx.sys(si).name)
		ok(not sc.is_empty(), "%s is showcased" % nm)
		if sc.is_empty():
			continue
		# capital city and maker HQ come from the data
		var city: Dictionary = g.sites.capitals.city_site(si)
		ok(str(city.get("name", "")) == str(sc.city[0]) and g.sites.capitals.maker(si) == str(sc.city[1]) and str(city.get("desc", "")) == str(sc.city[2]),
			"%s's capital is %s, %s's home showroom" % [nm, sc.city[0], sc.city[1]])
		# the landmark stands in orbit, clear of the gates and the orbital sites
		var lm: Dictionary = g.landmarks.of_system(si)
		ok(not lm.is_empty() and str(lm.name) == str(gx.identity(si).landmark[0]) and int(lm.wi) == g.universe.station_planet(si), "%s's landmark %s orbits the station planet" % [nm, lm.get("name", "?")])
		if not lm.is_empty():
			var clear := true
			for gt in g.gates.of_system(si):
				clear = clear and Vector2(gt.p).distance_to(lm.p) > 900.0
			for st in g.universe.sites(int(lm.wi)):
				clear = clear and Vector2(st.p).distance_to(lm.p) > 600.0
			ok(clear, "%s's landmark keeps clear of its gates and sites" % nm)
			ok(ResourceLoader.exists("res://assets/voxel/%s.json" % str(lm.model)), "%s's landmark model exists" % nm)
		ok((sc.contracts as Array).size() >= 2, "%s has signature contracts" % nm)
	# the new systems' worlds are named, their capital first
	var prime: int = g.db.system_by_key("concord_prime")
	var fp: int = g.db.system_by_key("free_port")
	var p0: Dictionary = g.db.planets[g.db.capital_planet(prime)]
	ok(str(p0.name) == "Prime" and str(p0.type) == "temperate" and g.db.capital_planet(prime) == int(g.db.systems[prime].first), "Concord Prime's capital world is Prime (%s)" % p0.name)
	ok(str(g.db.planets[int(g.db.systems[fp].first) + 1].name) == "Tradewind", "the Free Port's worlds are named")
	var ch: int = g.db.system_by_key("clan_hold")
	var p1: Dictionary = g.db.planets[g.db.capital_planet(ch)]
	ok(str(p1.name) == "Warhall" and str(p1.type) == "metallic", "Clan Hold's capital world is Warhall (%s)" % p1.name)
	ok(g.sites.capitals.city_name(ch) == "Bannerhold" and g.sites.capitals.maker(g.db.system_by_key("anvil")) == "Atlas", "Clan Hold's city is Bannerhold, Atlas builds at Anvil")
	var vh: int = g.db.system_by_key("vharr_hive")
	var vg: int = g.db.system_by_key("vharr_gate")
	ok(str(g.db.planets[g.db.capital_planet(vh)].name) == "Crownmother" and g.sites.capitals.city_name(vh) == "Thousandvoice", "the Vharr Hive's capital is Thousandvoice on Crownmother")
	ok(g.universe.station_name(vg) == "Customs Maw" and g.universe.station_name(vh) == "Crown Spire", "Vharr stations have their own names (%s, %s)" % [g.universe.station_name(vg), g.universe.station_name(vh)])
	ok(g.sites.capitals.maker(g.db.system_by_key("silith")) == "Helix", "Helix studies the Glass Gardens at Silith")
	var nw: int = g.db.system_by_key("narrows")
	var gr: int = g.db.system_by_key("outlaw_port")
	ok(g.universe.station_name(nw) == "Toll Line Station" and g.sites.capitals.city_name(nw) == "Tollmarket", "the Narrows has the Toll Line Station and Tollmarket")
	ok(g.sites.capitals.city_name(gr) == "Lowtown" and g.sites.capitals.maker(gr) == "Umbra", "Umbra sells stealth hulls in Lowtown under Gallows Rock")
	var glm: Dictionary = g.landmarks.of_system(gr)
	var gwi: int = g.universe.station_planet(gr)
	ok(str(glm.name) == "The Lantern Market" and (glm.p as Vector2).distance_to(g.universe.outlaw_pos(gwi)) > 1500.0, "the Lantern Market hangs clear of the rock itself")
	ok(g.universe.station_name(g.db.system_by_key("farwatch")) == "Listening Post" and g.sites.capitals.city_name(g.db.system_by_key("farwatch")) == "Earshot", "Farwatch has the Listening Post and Earshot")
	ok(g.sites.capitals.city_name(g.db.system_by_key("eidolon")) == "Last Light" and g.universe.station_name(g.db.system_by_key("eidolon")) == "Rift Watch", "Eidolon Rift keeps Last Light and watches from Rift Watch")
	for si in range(gx.count()):
		ok(not gx.showcase(si).is_empty(), "%s is showcased (all 25 systems after 5.6)" % gx.sys(si).name)
	ok(g.universe.station_name(fp) == "Free Port Exchange" and g.universe.station_name(prime) == "Concord Exchange", "station names (%s, %s)" % [g.universe.station_name(fp), g.universe.station_name(prime)])
	ok(g.sites.capitals.city_name(prime) == "Concordia", "Concord Prime's capital city is Concordia")
	# visiting the landmark logs it once
	var lmp: Dictionary = g.landmarks.of_system(prime)
	var cur := int(g.S.current)
	var pos: Vector2 = g.S.player
	g.S.current = int(lmp.wi)
	g.S.player = Vector2(lmp.p) + Vector2(200, 0)
	ok(not g.landmarks.here().is_empty() and not g.landmarks.seen(prime), "the Senate Spires are in the space you fly")
	g.landmarks.step(0.1)
	ok(g.landmarks.seen(prime), "flying up to a landmark logs it")
	g.S.current = cur
	g.S.player = pos
	# signature hauls: the station's board posts one, with the data's goods and drop
	for k in CONCORD + ["clan_hold", "narrows", "crossroads"]:
		g.progress.open_system(g.db.system_by_key(k))
	var m = g.merchant
	var hb: int = g.db.system_by_key("highbank")
	for round_ in range(2):
		m.st().offers.erase(str(hb))
		var sigs: Array = m.offers(hb).filter(func(o): return o.has("sig"))
		ok(sigs.size() == 1, "Highbank's cargo board posts one signature run (%d)" % sigs.size())
		if sigs.size() == 1:
			var o: Dictionary = sigs[0]
			var want: Array = (gx.showcase(hb).contracts as Array).filter(func(c): return str(c.kind) == "haul" and str(c.title) == str(o.sig.title))
			ok(want.size() == 1 and str(o.res) == str(want[0].goods) and int(o.to) == g.db.system_by_key(str(want[0].to)) and str(o.twist) == str(want[0].twist) and float(o.pay) > 0.0,
				"%s carries %s to %s" % [o.sig.title, o.res, g.universe.station_name(int(o.to))])
	ok(int(g.landmarks.st().turn.get("%d:haul" % hb, 0)) == 2, "signature runs take turns")
	# a closed drop is skipped
	var only := int(g.landmarks.st().turn.get("%d:haul" % fp, 0))
	g.S.open_systems.erase(str(g.db.system_by_key("clan_hold")))
	g.S.open_systems.erase(str(g.db.system_by_key("crossroads")))
	m.st().offers.erase(str(fp))
	ok(m.offers(fp).filter(func(o): return o.has("sig")).is_empty() and int(g.landmarks.st().turn.get("%d:haul" % fp, 0)) == only, "no signature run to a system you can't reach")
	# signature escorts and bounties take over one of the mercenary board's own offers
	var mc = g.merc
	var hits := 0
	for k in CONCORD:
		var si: int = g.db.system_by_key(k)
		var wi: int = g.universe.station_planet(si)
		mc.st().offers.erase(str(wi))
		var list: Array = mc.offers(wi)
		var s2: Array = list.filter(func(o): return o.has("sig"))
		var kinds: Array = (gx.showcase(si).contracts as Array).filter(func(c): return str(c.kind) != "haul").map(func(c): return str(c.kind))
		var could: bool = list.any(func(o): return str(o.kind) in kinds)
		ok(s2.size() == (1 if could else 0), "%s's mercenary board: %d signature job(s)" % [k, s2.size()])
		hits += s2.size()
	ok(hits >= 3, "signature escorts and bounties turn up on the Concord's boards (%d)" % hits)
	# the Contracts app shows them by their own title
	var e := {"title": "Haul 10 data cores to Concord Exchange", "desc": "Cargo contract."}
	g.contracts_app._sig(e, {"sig": {"title": "Vault transfer", "text": "Bonded cores."}})
	ok(str(e.title) == "Vault transfer" and str(e.desc).contains("Bonded cores.") and str(e.desc).contains("Haul 10") and bool(e.sig), "the Contracts app titles a signature job by its story")
	# music moods and ambience beds
	var au = g.audio
	for si in range(gx.count()):
		var idn: Dictionary = gx.identity(si)
		ok(au.MOODS.has(str(idn.music)) and au.SYS_BEDS.has(str(idn.ambience)), "%s's music and ambience keys are known" % gx.sys(si).name)
	for k in ["busy", "quiet", "forge", "storm", "hive", "wreck", "void"]:
		ok(ResourceLoader.exists("res://assets/ambience/%s.ogg" % str(au.SYS_BEDS[k][0])), "the %s system bed is recorded" % k)
	g.S.current = g.universe.station_planet(prime)
	ok(au.sys_moods().music == "bright" and au.sys_moods().ambience == "busy", "Concord Prime plays bright over busy lanes")
	au.step_sys_bed(0.5, "space")
	ok(au.sys_bed == "busy", "its bed plays while you fly there")
	au.step_sys_bed(0.5, "concourse")
	ok(au.sys_bed == "", "and not inside the station")
	g.S.current = g.universe.station_planet(g.db.system_by_key("ironwake"))
	au.step_sys_bed(0.5, "space")
	ok(au.sys_moods().music == "industrial" and au.sys_bed == "storm", "Ironwake plays industrial over a rock storm")
	g.S.current = g.universe.station_planet(vh)
	au.step_sys_bed(0.5, "space")
	ok(au.sys_moods().music == "alien" and au.sys_bed == "hive", "the Vharr Hive plays alien over the hive hum")
	g.S.current = g.universe.station_planet(g.db.system_by_key("abandoned_works"))
	au.step_sys_bed(0.5, "space")
	ok(au.sys_moods().music == "sparse" and au.sys_bed == "wreck", "Abandoned Works plays sparse over creaking wrecks")
	g.S.current = g.universe.station_planet(g.db.system_by_key("pale_reach"))
	au.step_sys_bed(0.5, "space")
	ok(au.sys_moods().music == "sparse" and au.sys_bed == "void", "Pale Reach plays sparse over the void")
	g.S.current = cur

const ID_FIELDS := ["government", "authority", "economy", "exports", "imports", "population", "landmark", "flavour", "traffic", "music", "ambience"]

## Task 5.1: every system has every identity field, and the data changes what
## its station sells and who flies there.
## Task 6.1: each system has an authority with its own laws, and the same act
## is legal in one place and a crime in another.
func test_authority():
	var au = g.authority
	var law = g.law
	var gx = g.galaxy
	var cb = g.contraband
	var tab: Dictionary = g.db.data.AUTHORITIES
	# the law table per authority
	var acts: Array = []
	for grp in au.ACT_GROUPS:
		acts.append_array(au.ACT_GROUPS[grp])
	for k in tab:
		var a: Dictionary = tab[k]
		var miss: Array = acts.filter(func(x): return not (a.laws as Dictionary).has(x))
		ok(miss.is_empty(), "%s lists every act %s" % [a.name, miss])
		ok((a.illegal as Array).all(func(x): return cb.GOODS.has(str(x))), "%s bans only real goods" % a.name)
	ok(acts.all(func(x): return law.CRIMES.has(x)), "every act in the law tables is a crime kind law.gd knows")
	for si in range(gx.count()):
		ok(tab.has(au.key_of(si)), "%s has an authority" % gx.sys(si).name)
	var kep: int = g.db.system_by_key("kepler")
	var prime: int = g.db.system_by_key("concord_prime")
	var fp: int = g.db.system_by_key("free_port")
	var haven: int = g.db.system_by_key("haven")
	var clan: int = g.db.system_by_key("clan_hold")
	var hive: int = g.db.system_by_key("vharr_hive")
	var gallows: int = g.db.system_by_key("outlaw_port")
	var hb: int = g.db.system_by_key("highbank")
	ok(au.key_of(kep) == "concord" and au.key_of(prime) == "concord", "Concord systems are under Concord law (Kepler Reach too, though it is yours)")
	ok(au.key_of(fp) == "free_port" and au.key_of(haven) == "colony" and au.key_of(clan) == "clans" and au.key_of(hive) == "swarm" and au.key_of(gallows) == "syndicate", "each system's identity names its authority")
	ok(au.key_of(g.db.system_by_key("eidolon")) == "none", "nobody rules the Eidolon Rift")
	# the same act, legal in one place and a crime in another
	ok(au.is_crime("restricted_ore", prime) and not au.is_crime("restricted_ore", clan), "cutting cindrite is a crime under Concord law and legal in Clan space")
	ok(au.is_crime("illegal_mining", prime) and not au.is_crime("illegal_mining", haven) and au.penalty("illegal_mining", hive)[0] >= 1, "unlicensed mining: a Concord fine, legal for colonists, theft from the Swarm")
	ok(not au.is_crime("salvage", prime) and au.is_crime("salvage", hive), "stripping a hulk is legal in the Concord and a crime in Swarm space")
	ok(au.illegal_good("starsalt", prime) and not au.illegal_good("starsalt", fp) and not au.illegal_good("starsalt", clan), "Starsalt is banned by the Concord, legal at the free port and in Clan space")
	ok(au.illegal_good("spawnglass", hive) and not au.illegal_good("burnrush", hive), "the Swarm bans its own glass, not human drugs")
	ok(au.illegal_goods(gallows).is_empty() and not au.is_crime("murder", gallows), "anything goes at Gallows Rock")
	ok(au.penalty("contraband", fp)[0] == 0 and au.penalty("contraband", prime)[0] == 1, "smuggling is a fine at the free port, a warrant in the Concord")
	# law.gd asks the authority: a legal act is never recorded
	var fp_wi := int(g.db.systems[fp].first)
	var prime_wi := int(g.db.systems[prime].first)
	law.on_crime({"kind": "illegal_mining", "wi": prime_wi, "p": Vector2.ZERO, "witnessed": true, "amount": 0.0})
	ok(law.fines(prime) == 300.0, "unlicensed mining at Concord Prime is a 300 CR fine")
	var haven_wi := int(g.db.systems[haven].first)
	law.on_crime({"kind": "illegal_mining", "wi": haven_wi, "p": Vector2.ZERO, "witnessed": true})
	ok(law.fines(haven) == 0.0 and law.wanted(haven) == 0, "the same mining in Haven is legal: nothing recorded")
	law.on_crime({"kind": "contraband", "wi": fp_wi, "p": Vector2.ZERO, "witnessed": true, "amount": 5.0})
	ok(law.wanted(fp) == 0 and law.fines(fp) == 805.0, "contraband at the free port is a fine")
	law.st().fines = {}
	# a scan only takes what the local authority bans
	g.S.current = fp_wi
	cb.st().hold = {"starsalt": 4, "spawnglass": 2}
	cb.st().hidden = {}
	cb.st().ghost = {}
	cb.scan_by = "police"
	var found: Dictionary = cb.resolve_scan()
	ok(found.size() == 1 and int(found.get("spawnglass", 0)) == 2 and int(cb.st().hold.get("starsalt", 0)) == 4, "a free-port scan takes the Vharr glass and leaves the legal Starsalt")
	ok(cb.illegal_total() == 0, "nothing left on board is illegal here")
	law.st().wanted = {}
	law.st().fines = {}
	cb.st().hold = {}
	g.S.current = 0
	# a faction that becomes a system's sovereign brings its law (9.1: holding
	# it is not enough, see test_sovereignty)
	var held = gx.state().owner.get(str(hb), null)
	var sov_was = gx.state().sov.get(str(hb), null)
	gx.state().owner[str(hb)] = "vharr"
	ok(au.key_of(hb) == "concord", "Highbank held by a Vharr army keeps Concord law")
	gx.state().sov[str(hb)] = "vharr"
	ok(au.key_of(hb) == "swarm", "Highbank ruled by the Vharr falls under Swarm law")
	if held == null:
		gx.state().owner.erase(str(hb))
	else:
		gx.state().owner[str(hb)] = held
	if sov_was == null:
		gx.state().sov.erase(str(hb))
	else:
		gx.state().sov[str(hb)] = sov_was
	ok(au.key_of(hb) == "concord", "and back under Concord law when it is returned")
	# what the player reads
	ok(au.summary(prime).begins_with("Concord law. Bans Starsalt"), "the map panel names the law and its banned goods")
	ok(au.law_rows(clan).any(func(r): return r[0] == "Mining restricted ore" and r[1] == "Legal"), "the Security office lists each act and what it costs here")
	au.last_key = "concord"
	au._on_enter({"wi": int(g.db.systems[clan].first), "how": "jump"})
	ok(au.last_key == "clans", "arriving under a new authority is noticed")
	au.last_key = ""

## Task 6.2: security comes from local numbers (coverage, crime, customs),
## not from data or distance; the label is derived from them.
func test_security():
	var au = g.authority
	var gx = g.galaxy
	var uv = g.universe
	au.refresh()
	# the label each system read before 6.2 (atlas data), kept as the
	# balance key; Abandoned Works drops to Lawless as GALAXY_BALANCE.md asks
	var before := {"kepler": "frontier", "ember": "frontier", "glacier": "core", "aurora": "frontier", "eidolon": "outer",
		"concord_prime": "core", "free_port": "core", "highbank": "core", "clan_hold": "outer", "anvil": "outer",
		"cinder": "outer", "ironwake": "outer", "foundry": "outer", "vharr_hive": "outer", "keth": "outer", "silith": "outer",
		"broodfall": "outer", "vharr_gate": "outer", "haven": "frontier", "crossroads": "frontier", "outlaw_port": "outer",
		"narrows": "frontier", "abandoned_works": "outer", "pale_reach": "outer", "farwatch": "outer"}
	for si in range(gx.count()):
		var sy: Dictionary = gx.sys(si)
		var n: Dictionary = au.numbers(si)
		ok(not sy.has("security"), "%s carries no security in its data" % sy.name)
		ok(float(n.coverage) >= 0.0 and float(n.coverage) <= 100.0 and float(n.crime) >= 0.0 and float(n.crime) <= 100.0 and float(n.customs) >= 0.0 and float(n.customs) <= 100.0, "%s numbers are on 0..100" % sy.name)
		ok(str(n.level) == au.level_of(float(n.coverage), float(n.crime)), "%s label is derived from its numbers" % sy.name)
		ok(uv.security(si) == str(before.get(str(sy.key), "?")), "%s keeps its balance key (%s, numbers say %s)" % [sy.name, before.get(str(sy.key), "?"), uv.security(si)])
	var k := func(key: String) -> int: return g.db.system_by_key(key)
	ok(au.level(k.call("concord_prime")) == "secured" and au.level(k.call("kepler")) == "patrolled", "Concord Prime is Secured, Kepler Reach Patrolled")
	ok(au.level(k.call("outlaw_port")) == "lawless" and au.level(k.call("eidolon")) == "lawless" and au.level(k.call("abandoned_works")) == "lawless", "Gallows Rock, the Eidolon Rift and Abandoned Works are Lawless")
	var clan: int = k.call("clan_hold")
	var gate: int = k.call("vharr_gate")
	ok(au.coverage(clan) >= au.PATROLLED_COV and uv.security(clan) == "outer", "Clan Hold is patrolled by the Clans but still outer space to a traveller")
	ok(au.coverage(gate) >= au.SECURED_COV and uv.security(gate) == "outer", "the Swarm watches Vharr Gate closely, and it is no safer for that")
	ok(au.customs(gate) > au.customs(k.call("concord_prime")) and au.customs(k.call("concord_prime")) > au.customs(clan), "customs: Swarm strictest, Concord next, Clans barely look")
	ok(uv.security_name(k.call("concord_prime")) == "Secured", "the readout is the label")
	# a relay knocked out lowers coverage, and at Crossroads the label with it
	var cr: int = k.call("crossroads")
	var relays: Array = []
	for wi in gx.planets_of(cr):
		for st in uv.sites(wi):
			if str(st.kind) == "relay":
				relays.append(st)
	ok(not relays.is_empty(), "Crossroads has a comms relay")
	var cov0: float = au.coverage(cr)
	var lvl0: String = au.level(cr)
	if not relays.is_empty():
		uv.site_state(str(relays[0].id)).down_until = float(g.S.play_time) + 300.0
		au.refresh()
		ok(au.coverage(cr) < cov0, "a relay down lowers coverage (%d to %d)" % [int(cov0), int(au.coverage(cr))])
		ok(lvl0 == "patrolled" and au.level(cr) == "frontier", "Crossroads drops from Patrolled to Frontier with its relay down")
		uv.site_state(str(relays[0].id)).down_until = -1.0
		au.refresh()
		ok(au.level(cr) == lvl0, "and is Patrolled again when the relay is back")
	# the faction sim: a garrison adds coverage, enemies next door take it away
	var prime: int = k.call("concord_prime")
	var gs: Dictionary = gx.state()
	var held := float(gs.strength.get(str(prime), 0.0))
	var c_full: float = au.coverage(prime)
	gs.strength[str(prime)] = 0.0
	au.refresh()
	var c_none: float = au.base_numbers(prime).base
	gs.strength[str(prime)] = held
	au.refresh()
	ok(float(au.base_numbers(prime).base) > c_none, "Concord Prime's garrison adds coverage")
	var hb: int = k.call("highbank")
	var b0: float = au.base_numbers(hb).base
	var nb: int = int(gx.sys(hb).lanes[0])
	var o_was = gs.owner.get(str(nb), null)
	var s_was = gs.strength.get(str(nb), null)
	gs.owner[str(nb)] = "vharr"
	gs.strength[str(nb)] = 400.0
	au.refresh()
	ok(float(au.base_numbers(hb).base) < b0 and float(au.base_numbers(hb).crime) > float(au.static_numbers(hb).crime), "a Vharr fleet next door thins Highbank's patrols and raises crime")
	if o_was == null: gs.owner.erase(str(nb))
	else: gs.owner[str(nb)] = o_was
	if s_was == null: gs.strength.erase(str(nb))
	else: gs.strength[str(nb)] = s_was
	au.refresh()
	ok(is_equal_approx(au.coverage(prime), c_full), "numbers come back when the sim does")
	# inside a system: full on the patrol lanes, thin off them
	var nar: int = k.call("narrows")
	var nwi: int = uv.station_planet(nar)
	var sp: Array = g.exchange.spots(nwi)
	var at_st: float = au.coverage_at(nwi, Vector2(sp[0]) if not sp.is_empty() else Vector2(g.rocks.ring(nwi).c))
	var rg: Dictionary = g.rocks.ring(nwi)
	var far := 100.0
	for i in range(24):
		far = minf(far, au.coverage_at(nwi, Vector2(rg.c) + Vector2.from_angle(TAU * i / 24.0) * float(rg.r)))
	ok(at_st >= 55.0 and far <= 35.0, "the Narrows: about 60 on its lanes, 25 off them (%d, %d)" % [int(at_st), int(far)])
	# Clan law now has eyes in Clan space
	var cwi: int = uv.station_planet(clan)
	var csp: Array = g.exchange.spots(cwi)
	var seen := 0
	for i in range(40):
		if g.law.witnessed(cwi, Vector2(csp[0]) if not csp.is_empty() else Vector2(g.rocks.ring(cwi).c)):
			seen += 1
	ok(seen > 10, "crimes by a Clan station are seen by Clan patrols (%d of 40)" % seen)
	var gwi: int = uv.station_planet(k.call("outlaw_port"))
	ok(not g.law.witnessed(gwi, Vector2(g.rocks.ring(gwi).c)), "nobody at all watches Gallows Rock")
	# routes: the safest profile reads the numbers
	var pl = g.planner
	ok(pl.sec_risk(prime) < pl.sec_risk(k.call("kepler")) and pl.sec_risk(k.call("kepler")) < pl.sec_risk(k.call("outlaw_port")), "route risk follows security: Concord Prime, Kepler Reach, Gallows Rock")
	ok(pl.sec_watch(gate) > pl.sec_watch(k.call("outlaw_port")), "the least-monitored route counts Swarm patrols as watchers")

## Task 6.4: records and response. Who sees a crime is someone real near
## it; warrants spread through a faction's space after a delay; the local
## force arrives after a time set by coverage and distance, with a warning.
func test_records():
	var au = g.authority
	var uv = g.universe
	var law = g.law
	au.refresh()
	var k := func(key: String) -> int: return g.db.system_by_key(key)
	var prime: int = k.call("concord_prime")
	var pwi: int = uv.station_planet(prime)
	var sp: Array = g.exchange.spots(pwi)
	var at_st: Vector2 = Vector2(sp[0])
	g.S.worlds[pwi].warships = []
	# the far side of the belt: as far from station, gates and relays as it gets
	var rg: Dictionary = g.rocks.ring(pwi)
	var far := Vector2.ZERO
	var best := -1.0
	for i in range(36):
		var q: Vector2 = Vector2(rg.c) + Vector2.from_angle(TAU * i / 36.0) * float(rg.r)
		var d: float = au.lane_dist(pwi, q)
		for s in uv.sites(pwi):
			d = minf(d, q.distance_to(Vector2(s.p)))
		if d > best:
			best = d
			far = q
	ok(best > au.LANE_FAR, "Concord Prime's belt reaches past its patrol lanes (%d)" % int(best))
	var seen_st := 0
	var seen_far := 0
	for i in range(40):
		if law.witnessed(pwi, at_st): seen_st += 1
		if law.witnessed(pwi, far): seen_far += 1
	ok(seen_st == 40 and law.witness(pwi, at_st) == "station sensors", "a crime by the station is always seen, by its sensors")
	ok(seen_far == 0, "a crime in a remote asteroid field goes unseen (%d of 40)" % seen_far)
	# a patrol close by sees it anywhere
	var cop: Dictionary = g.combat.spawn(pwi, "concord", "interceptor", far + Vector2(300, 0))
	cop.police = true
	ok(law.witness(pwi, far) == "a patrol", "a police ship close by sees it even out there")
	g.S.worlds[pwi].warships = []
	# a working relay watches its neighbourhood, not the whole planet
	for s in uv.sites(pwi):
		if str(s.kind) == "relay":
			ok(law.witness(pwi, Vector2(s.p) + Vector2(500, 0)) == "a comms relay", "a comms relay reports what happens next to it")
	# unseen crimes leave no record; seen ones say who reported them
	law.on_crime({"kind": "assault", "wi": pwi, "p": far})
	ok(law.local_wanted(prime) == 0 and law.st().record.is_empty(), "the unseen assault is not on your record")
	law.on_crime({"kind": "murder", "wi": pwi, "p": at_st})
	var rec: Dictionary = law.st().record.back() if not law.st().record.is_empty() else {}
	ok(law.local_wanted(prime) == 2 and str(rec.get("by", "")) == "station sensors" and str(rec.get("auth", "")) == "concord", "the murder by the station is: wanted 2, reported by station sensors, under Concord law")
	# faction-wide records: the warrant reaches the rest of Concord space
	var hb: int = k.call("highbank")
	ok(law.wanted(hb) == 0 and law.st().spread.has("concord"), "Highbank has not heard yet; the report is on its way")
	ok(law.spread_left(prime) > 0.0 and law.spread_left(prime) <= law.SPREAD_TIME * law.SPREAD_SLOW, "and it takes a while (%.0f s)" % law.spread_left(prime))
	g.S.play_time = float(g.S.play_time) + law.SPREAD_TIME * law.SPREAD_SLOW + 1.0
	law.step_spread(1.0)
	ok(law.wanted(hb) == 1 and law.wanted(prime) == 2 and law.local_wanted(hb) == 0, "then Highbank has you at wanted 1, Concord Prime keeps 2")
	ok(law.wanted(k.call("clan_hold")) == 0 and law.wanted(k.call("free_port")) == 0, "Clan Hold and the Central Free Port keep their own records")
	ok(law.max_wanted() == 2 and law.wide_lines().size() == 1, "the record pages list the Concord-wide warrant")
	# settling where it was issued clears the copies, for the one fee
	g.S.credits = 10000.0
	ok(is_equal_approx(law.record_total(), law.settle_fee() * 2.0), "settling costs the home warrant only (%.0f)" % law.record_total())
	ok(law.pay_record(prime) and law.wanted(hb) == 0 and law.st().wide.is_empty(), "paying at Concord Prime clears the Concord-wide record")
	# who spreads: only laws that belong to a faction
	ok(law.wide_key(k.call("clan_hold")) == "clans" and law.wide_key(k.call("keth")) == "swarm", "Clan and Swarm law keep faction-wide records")
	ok(law.wide_key(k.call("free_port")) == "" and law.wide_key(k.call("outlaw_port")) == "", "a free port and Gallows Rock do not")
	law.st().record.clear()
	law.on_crime({"kind": "assault", "wi": uv.station_planet(k.call("haven")), "p": Vector2(g.exchange.spots(uv.station_planet(k.call("haven")))[0]), "witnessed": true})
	law.on_crime({"kind": "murder", "wi": uv.station_planet(k.call("haven")), "p": Vector2.ZERO, "witnessed": true})
	ok(law.st().spread.is_empty(), "a colony's warrant stays in its own system")
	law.st().wanted.clear()
	# response: faster with more coverage and closer to the station
	var eta_st: float = law.response_eta(pwi, at_st, 2)
	var eta_far: float = law.response_eta(pwi, far, 2)
	var kwi: int = uv.station_planet(k.call("kepler"))
	var eta_low: float = law.response_eta(kwi, Vector2(g.exchange.spots(kwi)[0]), 2)
	ok(eta_st < eta_far, "police reach the station sooner than the far belt (%.0f s, %.0f s)" % [eta_st, eta_far])
	ok(eta_st < eta_low, "and sooner in Secured Concord Prime than Patrolled Kepler Reach (%.0f s, %.0f s)" % [eta_st, eta_low])
	ok(law.response_eta(pwi, at_st, 4) < eta_st, "a worse warrant brings them faster")
	ok(eta_st >= law.RESP_MIN and eta_far <= law.RESP_MAX, "always between %d s and %d s" % [int(law.RESP_MIN), int(law.RESP_MAX)])
	# dispatch, warning, arrival
	var w: Dictionary = g.S.worlds[pwi]
	w.warships = []
	var keep: Vector2 = g.S.player
	g.S.player = at_st
	law.set_wanted(prime, 2)
	law.resp = {}
	law.step_response(1.0, pwi, prime, w)
	ok(not law.resp.is_empty() and law.police_here(w) == 0, "wanted 2: the police are dispatched, not there yet")
	ok(law.hud_text().find("POLICE") >= 0, "the HUD counts their arrival down")
	law.resp.t = law.RESP_WARN + 0.5
	law.step_response(1.0, pwi, prime, w)
	ok(law.resp.get("warned", false) and law.police_here(w) == 0, "a warning just before they arrive")
	law.step_response(law.RESP_WARN, pwi, prime, w)
	ok(law.police_here(w) >= 1 and law.resp.is_empty(), "then they arrive")
	law.set_wanted(prime, 0)
	law.step_response(1.0, pwi, prime, w)
	ok(law.police_here(w) == 0, "and stand down when the warrant is gone")
	# Clan enforcers answer Clan law; nobody answers at Gallows Rock
	var clan: int = k.call("clan_hold")
	ok(law.responds(clan) and law.responder_fac(clan) == "rust", "Clan enforcers answer Clan law in Clan space")
	ok(law.responds(k.call("keth")) and law.responder_fac(k.call("keth")) == "vharr", "Swarm wardens answer Swarm law")
	ok(not law.responds(k.call("outlaw_port")), "nobody answers at Gallows Rock")
	g.S.player = keep
	w.warships = []
	law.st().wanted.clear()

## Task 6.3: danger to you is the security label read through your standing
## and your record.
func test_danger():
	var au = g.authority
	var gx = g.galaxy
	var uv = g.universe
	var fx = g.factions
	au.refresh()
	var k := func(key: String) -> int: return g.db.system_by_key(key)
	var st0: Dictionary = (g.S.get("standing", {}) as Dictionary).duplicate()
	var set_st := func(f: String, v: float):
		if not g.S.has("standing"):
			g.S.standing = {}
		g.S.standing[f] = v
	# a fresh pilot meets the same balance as before 6.3 everywhere
	for si in range(gx.count()):
		ok(au.danger_key(si) == uv.security(si), "%s: danger to a new pilot keeps the balance key (%s vs %s)" % [gx.sys(si).name, au.danger_key(si), uv.security(si)])
	var prime: int = k.call("concord_prime")
	ok(fx.standing("concord") >= 15.0 and au.danger_level(prime) == "secured", "Concord Prime is Secured to a citizen in good standing")
	g.law.set_wanted(prime, 1)
	ok(au.danger_level(prime) == "patrolled", "wanted 1: the patrols look away, one step worse (%s)" % au.danger_level(prime))
	g.law.set_wanted(prime, 3)
	ok(au.danger_level(prime) == "hostile" and au.danger_key(prime) == "outer", "wanted 3: Concord Prime is Hostile")
	ok(au.danger_text(prime).contains("Wanted 3"), "the panel says why: " + au.danger_text(prime))
	ok(g.planner.sec_risk(prime) > g.planner.sec_risk(k.call("kepler")), "the safest route now steers round Concord Prime")
	g.law.set_wanted(prime, 0)
	ok(au.danger_level(prime) == "secured", "a clean record makes it Secured again")
	set_st.call("concord", -30.0)
	ok(au.danger_level(prime) == "patrolled", "Unfriendly with the Concord: one step worse")
	set_st.call("concord", -70.0)
	ok(au.danger_level(prime) == "hostile", "Hostile with the Concord: Hostile")
	set_st.call("concord", float(st0.get("concord", fx.def("concord").get("start", 20.0))))
	# Clan space: Lawless until the Clans are your friends
	var clan: int = k.call("clan_hold")
	set_st.call("rust", 0.0)
	ok(au.danger_level(clan) == "lawless" and au.danger_key(clan) == "outer", "Clan Hold is Lawless to a stranger")
	var r0: float = g.planner.sec_risk(clan)
	set_st.call("rust", 30.0)
	ok(au.danger_level(clan) == au.level(clan) and au.danger_key(clan) != "outer", "Friendly with the Clans: Clan Hold reads its own %s" % au.level_name(clan))
	ok(g.planner.sec_risk(clan) < r0, "and the safest route trusts it more")
	ok(g.travel_events._danger(uv.station_planet(clan)) == au.danger_key(clan) and g.pilot._danger(uv.station_planet(clan)) != "outer", "travel events and ambushes roll by the danger to you")
	set_st.call("rust", -70.0)
	ok(au.danger_level(clan) == "hostile", "Hostile with the Clans: Hostile")
	ok(au.danger_level(k.call("vharr_gate")) == "hostile", "the Swarm attacks on sight: Vharr Gate is Hostile")
	ok(au.danger_level(k.call("outlaw_port")) == "lawless", "Gallows Rock is Lawless: nobody comes to help")
	g.S.standing = st0
	ok(g.ui.w_galaxy.system_facts(prime).any(func(f): return str(f[0]) == "Danger to you"), "the map panel shows the danger to you")

func test_identity():
	var gx = g.galaxy
	var m = g.merchant
	ok(gx.count() == 25, "the atlas galaxy is loaded")
	for si in range(gx.count()):
		var idn: Dictionary = gx.identity(si)
		var nm := str(gx.sys(si).name)
		var miss: Array = ID_FIELDS.filter(func(f): return not idn.has(f))
		ok(miss.is_empty(), "%s has every identity field %s" % [nm, miss])
		if not miss.is_empty():
			continue
		ok(gx.economy_label(si) != "", "%s's economy has a label" % nm)
		var bad: Array = (idn.exports + idn.imports).filter(func(k): return not m.GOODS.has(str(k)))
		ok(bad.is_empty() and idn.exports.size() == 3 and idn.imports.size() == 3, "%s trades three real goods each way" % nm)
		var roles: Array = (idn.traffic as Dictionary).keys()
		ok(roles.all(func(r): return r in g.traffic.ROLES), "%s's traffic mix uses real roles" % nm)
		# shops: the station's market is the identity's exports and imports
		var pr: Dictionary = m.profile(si)
		ok(pr.produces.slice(0, 3) == idn.exports and pr.consumes.slice(0, 3) == idn.imports, "%s's station sells its exports and buys its imports" % nm)
		ok(m.buy_price(si, str(idn.exports[0])) > 0.0 and m.sell_price(si, str(idn.imports[0])) > 0.0, "%s prices its trade goods" % nm)
	ok(gx.population_text(4_200_000_000) == "4.2 billion" and gx.population_text(310_000_000) == "310 million" and gx.population_text(8000) == "8,000", "populations read in words")
	# changing the data changes the market
	var kep: int = g.db.system_by_key("kepler")
	var saved: Dictionary = gx.identity(kep).duplicate(true)
	gx.sys(kep).identity.exports = ["textiles", "meds", "cores"]
	gx.sys(kep).identity.imports = ["food", "water", "parts"]
	m.market_cache.erase(kep)
	ok(m.buy_price(kep, "textiles") > 0.0 and m.buy_price(kep, "food") == 0.0 and m.sell_price(kep, "food") > 0.0, "editing a system's exports changes what its station sells")
	gx.sys(kep).identity = saved
	m.market_cache.erase(kep)
	# traffic: the mix decides who flies there
	var tf = g.traffic
	var prime: int = g.db.system_by_key("concord_prime")
	var gallows: int = g.db.system_by_key("outlaw_port")
	var mix_p: Array = tf.identity_roles(gx.identity(prime).traffic, true, true)
	var mix_g: Array = tf.identity_roles(gx.identity(gallows).traffic, false, true)
	ok(mix_p.count("police") >= 3 and not mix_p.has("bandit"), "Concord Prime's lanes are full of patrols (%s)" % [mix_p])
	ok(mix_g.count("bandit") >= 4 and not mix_g.has("police"), "Gallows Rock's are full of unregistered ships (%s)" % [mix_g])
	ok(not tf.identity_roles({"police": 3, "hauler": 1}, false, true).has("police"), "no police fly out of lawless space")
	ok(not tf.identity_roles({"police": 3, "hauler": 1}, true, false).has("police"), "police fly only from a system's main station")
	var st := {"wi": g.universe.station_planet(prime), "si": prime, "kind": "core", "cul": "concord", "main": true}
	ok(tf.roles_for(st) == mix_p, "a station's fleet follows its system's traffic mix")
	# haulers carry what their system exports (8.3: as real lots of freight)
	var hauler := {"id": 99901, "role": "hauler", "home": g.universe.station_planet(prime), "sc": 1.0, "cargo": {}, "items": {}, "value": 0}
	var ex_k: String = str(gx.identity(prime).exports[0])
	var lot: Dictionary = g.market.ship(prime, g.db.system_by_key("highbank"), ex_k, 30.0)
	tf.load_cargo(hauler, "freight", -1, lot)
	var keys: Array = (hauler.items as Dictionary).keys()
	ok(not keys.is_empty() and keys.all(func(k): return str(k).begins_with("goods:") and gx.identity(prime).exports.has(str(k).trim_prefix("goods:"))), "a Concord Prime freighter carries Concord Prime's exports (%s)" % [keys])
	ok(int(hauler.value) > 0, "and its load has a value")
	g.market.lose(int(lot.id))
	var plain := {"id": 99903, "role": "hauler", "home": g.universe.station_planet(prime), "sc": 1.0, "cargo": {}, "items": {}, "value": 0}
	tf.load_cargo(plain, "goods")
	ok(str((plain.items as Dictionary).keys()[0]).begins_with("ore:"), "a hauler with no freight carries ore, never market goods from nowhere")
	var miner := {"id": 99902, "role": "miner", "home": g.universe.station_planet(prime), "sc": 1.0, "cargo": {}, "items": {}, "value": 0}
	tf.load_cargo(miner, "goods")
	ok(str((miner.items as Dictionary).keys()[0]).begins_with("ore:"), "mining teams still bring back ore")
	# the map panel shows it
	var wg = g.ui.w_galaxy if g.ui.get("w_galaxy") != null else null
	if wg != null:
		gx.reveal(prime, 2)
		var d := {}
		for f in wg.system_facts(prime):
			d[str(f[0])] = str(f[1])
		ok(d.get("Government", "") == "The Concord Senate" and d.get("Population", "") == "4.2 billion" and str(d.get("Landmark", "")).begins_with("The Senate Spires"), "the map panel shows Concord Prime's identity")
		ok(str(d.get("Imports, exports", "")).contains("data cores"), "and its trade (%s)" % d.get("Imports, exports", ""))

func test_regions():
	var Rg = g.regions
	var k := func(key): return g.db.system_by_key(key)
	var at: Dictionary = g.db.data.ATLAS
	# data: every atlas region has a modifier entry and every set has every key
	ok(Rg.keys().size() == at.regions.size() and Rg.keys().size() == 8, "every atlas region is indexed (%d)" % Rg.keys().size())
	for key in Rg.keys():
		ok(Rg.MODS.has(key) and Rg.warning(key) != "" and Rg.counter(key) != "", "%s has modifiers, a warning and a counter" % key)
		var m: Dictionary = Rg.mods(key)
		for nk in Rg.NEUTRAL:
			ok(m.has(nk), "%s carries %s" % [key, nk])
		ok(m != Rg.NEUTRAL and not Rg.effect_lines(m).is_empty(), "%s changes something" % key)
		ok(float(m.hazard) > 0.0 and float(m.hazard) <= 1.0 and float(m.scan) > 0.0 and float(m.speed) > 0.0, "%s values are in range" % key)
	for key in Rg.MODS:
		ok(key in Rg.keys(), "modifiers for a known region: %s" % key)
	# systems and planets
	ok(Rg.key_of_system(k.call("kepler")) == "" and Rg.of_system(k.call("kepler")) == Rg.NEUTRAL, "Kepler Reach is open space")
	ok(Rg.key_of_system(k.call("ironwake")) == "crucible" and float(Rg.of_system(k.call("ironwake")).wear) > 0.0, "Ironwake is in the Crucible and wears hulls")
	ok(float(Rg.of_system(k.call("outlaw_port")).scan) < 1.0, "the Veil cuts scanner range at Gallows Rock")
	ok(not bool(Rg.of_system(k.call("farwatch")).rescue), "no rescue in the Eastern Gulf")
	ok(Rg.key_of_system(k.call("eidolon")) == "maelstrom", "Eidolon Rift is in the Maelstrom")
	var wi: int = g.db.capital_planet(k.call("cinder"))
	ok(Rg.key_of_planet(wi) == "crucible", "a planet shares its system's region")
	g.S.current = wi
	ok(Rg.here_key() == "crucible" and Rg.here() == Rg.mods("crucible"), "here() is the current planet's region")
	ok(Rg.key_of_system(-1) == "" and Rg.key_of_planet(99999) == "", "out-of-range lookups are neutral")
	var sum := 0
	for key in Rg.keys():
		for si in Rg.systems_in(key):
			ok(Rg.key_of_system(si) == key, "systems_in agrees with key_of_system")
			sum += 1
	var tagged := 0
	for sy in g.db.systems:
		if str(sy.get("region", "")) != "":
			tagged += 1
	ok(sum == tagged, "every tagged system is in its region (%d)" % sum)
	# map points: blob centres are inside, far corners are not
	for r in at.regions:
		for b in r.blobs:
			ok(Rg.key_at_atlas(Vector2(float(b[0]), float(b[1]))) != "", "blob centre of %s is in a region" % r.key)
		var b0: Array = r.blobs[0]
		ok(Rg.key_at_atlas(Vector2(float(b0[0]), float(b0[1]))) == str(r.key) or r.blobs.size() > 1, "%s owns its first blob" % r.key)
	ok(Rg.key_at_atlas(Vector2(37, 47)) == "", "Kepler's spot on the map is open space")
	ok(Rg.key_at_atlas(Vector2(-5, 50)) == "" and Rg.key_at_atlas(Vector2(150, 50)) == "", "off-map points are neutral")
	ok(Rg.at_atlas(Vector2(91, 31)) == Rg.mods("maelstrom"), "the Maelstrom's centre returns its modifiers")
	# a seeded dev galaxy has no regions and stays neutral
	ok(Rg.effect_lines(Rg.NEUTRAL).is_empty(), "neutral space lists no effects")

## Region content (galaxy redesign 3.3): each region is recognisable by what
## you find there, and region kinds appear only in their region.
func test_region_content():
	var Rg = g.regions
	var D = g.discoveries
	for key in Rg.keys():
		ok(Rg.CONTENT.has(key) and Rg.finds(key) != "", "%s says what you find there" % key)
	for key in Rg.CONTENT:
		for kind in Rg.content(key).get("pois", {}):
			ok(D.KINDS.has(kind), "%s finds a known kind: %s" % [key, kind])
		for kind in Rg.content(key).get("signals", []):
			ok(g.explore.SIGNALS.has(kind), "%s signals a known kind: %s" % [key, kind])
	# which region kinds show up where, across every planet
	var seen := {}     # region key -> {kind: count}
	var stray := 0
	var anom := {"gulf": 0, "": 0}
	var sigs := {"gulf": 0, "": 0}
	var plan := {"gulf": 0, "": 0}
	var own := {"graveyard": "warwreck", "crucible": "deposit", "veil": "hideout", "gulf": "rift"}
	for wi in range(g.db.planets.size()):
		var rk: String = Rg.key_of_planet(wi)
		var allowed: Dictionary = Rg.content(rk).get("pois", {})
		if not seen.has(rk):
			seen[rk] = {}
		for p in D.pois(wi):
			seen[rk][p.kind] = int(seen[rk].get(p.kind, 0)) + 1
			if str(p.kind) in D.REGION_ONLY and not allowed.has(str(p.kind)):
				stray += 1
		if rk == "gulf" or rk == "":
			plan[rk] += 1
			for sg in g.explore.signals(wi):
				sigs[rk] += 1
				if str(sg.kind) == "anomaly":
					anom[rk] += 1
	ok(stray == 0, "region-only finds never appear outside their region (%d strays)" % stray)
	for rk in own:
		ok(int(seen.get(rk, {}).get(own[rk], 0)) >= plan.get(rk, 1), "%s holds its own finds (%s: %d)" % [rk, own[rk], int(seen.get(rk, {}).get(own[rk], 0))])
	ok(float(anom.gulf) / maxf(1, sigs.gulf) > float(anom[""]) / maxf(1, sigs[""]), "the Gulf's scanner signals lean to anomalies")
	ok(float(sigs.gulf) / maxf(1, plan.gulf) > float(sigs[""]) / maxf(1, plan[""]), "the Gulf has more signals per planet than open space")
	# Crucible plots grade richer than open space
	var score := func(gr: String) -> int: return {"A": 3, "B": 2, "C": 1}.get(gr, 0)
	var cru := [0, 0]
	var open := [0, 0]
	for wi in range(1, g.db.planets.size()):
		var rk: String = Rg.key_of_planet(wi)
		if rk != "crucible" and rk != "":
			continue
		var acc: Array = cru if rk == "crucible" else open
		for k in range(g.claims.SECTORS):
			acc[0] += score.call(g.plots.grade(wi, k))
			acc[1] += 1
	ok(float(cru[0]) / maxf(1, cru[1]) > float(open[0]) / maxf(1, open[1]), "Crucible plots grade richer (%.2f vs %.2f)" % [float(cru[0]) / maxf(1, cru[1]), float(open[0]) / maxf(1, open[1])])
	# claiming each region kind pays out
	var gy: int = g.db.capital_planet(g.db.system_by_key("abandoned_works"))
	g.S.current = gy
	var c0 := float(g.S.credits)
	D.claim(gy, {"id": 99, "kind": "warwreck", "p": Vector2(100, 100)})
	ok(float(g.S.credits) > c0, "a war wreck pays out")
	var cw: int = g.db.capital_planet(g.db.system_by_key("ironwake"))
	g.S.current = cw
	var n0: int = g.S.worlds[cw].rocks.size() if g.S.worlds[cw].has("rocks") else 0
	D.claim(cw, {"id": 98, "kind": "deposit", "p": Vector2(100, 100)})
	ok((g.S.worlds[cw].rocks.size() if g.S.worlds[cw].has("rocks") else 0) > n0, "a deposit adds rocks")
	var vw: int = g.db.capital_planet(g.db.system_by_key("outlaw_port"))
	g.S.current = vw
	c0 = float(g.S.credits)
	D.claim(vw, {"id": 97, "kind": "hideout", "p": Vector2(100, 100)})
	ok(float(g.S.credits) > c0, "a smuggler hideout pays out")
	var d0 := float(g.explore.st().data)
	D.claim(vw, {"id": 96, "kind": "rift", "p": Vector2(100, 100)})
	ok(float(g.explore.st().data) > d0, "a void rift logs scanner data")
	ok(Rg.content("") == {} and Rg.finds("") == "", "open space has no region content")

## Region effects in play (galaxy redesign 3.2): a warning first, then each
## modifier changes the stat it should.
func test_region_fx():
	var F = g.rfx
	var k := func(key): return g.db.system_by_key(key)
	var settle := func(key: String):
		g.S.current = g.db.capital_planet(k.call(key))
		F.step(0.01, false)
		F.step(F.WARN_T + F.RAMP + 0.1, false)
	# open space: nothing changes
	g.S.current = g.db.capital_planet(k.call("kepler"))
	F.step(0.1, false)
	ok(F.key == "" and F.speed_mult() == 1.0 and F.scan_mult() == 1.0 and F.alert_line() == "", "Kepler Reach has no region effects")
	# warnings first: entering the Crucible warns, and nothing changes yet
	g.S.hull_id = hull_of("X")
	g.S.current = g.db.capital_planet(k.call("ironwake"))
	var scar0: float = g.damage.scar()
	F.step(0.1, false)
	ok(F.key == "crucible" and F.k() == 0.0 and F.warning_left() > 0.0, "entering the Crucible starts a warning")
	ok("EFFECTS IN" in F.alert_line() and str(g.progress.banner.get("sub", "")) == g.regions.warning("crucible"), "the warning banner and alert card show first")
	ok(F.speed_mult() == 1.0 and g.damage.scar() == scar0, "no speed loss or wear during the warning")
	F.step(F.WARN_T, false)
	F.step(F.RAMP + 1.0, false)
	ok(F.k() == 1.0 and "IN EFFECT" in F.alert_line(), "effects are on after the warning")
	var big: float = F.speed_mult()
	ok(big < 1.0 and g.damage.scar() > scar0 and F.hud_text() != "", "the Crucible slows and wears a capital hull (%.2f)" % big)
	ok(g.combat.flag_hp() <= g.damage.hull_cap() + 0.001, "wear lowers the hull's repair cap")
	g.S.hull_id = hull_of("S")
	ok(F.speed_mult() > big and F.wear_rate() < float(g.regions.mods("crucible").wear) / 60.0, "small hulls slip through dense rock")
	# The Veil halves scanner and customs range; the Narrows extends it
	var ping0: float = g.explore.PING_RANGE
	settle.call("outlaw_port")
	ok(g.explore.ping_range() < ping0 * 0.6 and g.contraband.scan_range() < g.contraband.SCAN_RANGE * 0.6, "the Veil fogs scanners and customs")
	settle.call("narrows")
	ok(F.detect_mult() > 1.0 and g.contraband.scan_range() > g.contraband.SCAN_RANGE, "the Narrows chokepoint scans you from further out")
	# The Eastern Gulf: dearer fuel and no local tug
	g.S.current = g.db.capital_planet(k.call("kepler"))
	F.step(0.1, false)
	var fee0: int = g.fuel.rescue_fee()
	settle.call("farwatch")
	ok(F.fuel_mult() > 1.0 and not F.rescue_ok() and g.fuel.rescue_fee() > fee0 * 2, "the Gulf burns more fuel and the tug is long-haul")
	ok(F.jump_fuel(k.call("vharr_gate"), k.call("farwatch")) == 1.5 and F.jump_fuel(k.call("kepler"), k.call("ember")) == 1.0, "jumps into the Gulf cost half again")
	# The Maelstrom shears the ship sideways; a stabiliser holds it
	settle.call("eidolon")
	g.S.equipment.aux = 0
	var p0: Vector2 = g.S.player
	F.step(1.0, false)
	ok(F.shear_on() and (g.S.player as Vector2).distance_to(p0) > 10.0, "gravity shear drifts the ship")
	g.S.equipment.aux = aux_of("stabiliser")
	p0 = g.S.player
	F.step(1.0, false)
	ok(not F.shear_on() and (g.S.player as Vector2) == p0, "a gravity stabiliser cancels the shear")
	# docked, nothing wears
	settle.call("ironwake")
	var s1: float = g.damage.scar()
	F.step(5.0, true)
	ok(g.damage.scar() == s1, "no wear while docked")
	# the Crucible packs its belts
	var wi: int = g.db.capital_planet(k.call("ironwake"))
	ok(float(g.regions.of_planet(wi).rocks) > 1.0, "Crucible belts are denser")

## Hull and gear counters (galaxy redesign 3.4): each counter reduces the
## modifier it answers, and only that one.
func test_region_counters():
	var F = g.rfx
	var k := func(key): return g.db.system_by_key(key)
	var settle := func(key: String):
		g.S.current = g.db.capital_planet(k.call("kepler"))
		F.step(0.01, false)
		g.S.current = g.db.capital_planet(k.call(key))
		F.step(0.01, false)
		F.step(F.WARN_T + F.RAMP + 0.1, false)
	var hull_where := func(pred: Callable) -> int:
		for i in range(g.db.data.HULLS.size()):
			if pred.call(g.db.hull(i)):
				return i
		return -1
	var plain: int = hull_where.call(func(h): return str(h.cls) == "L" and not h.get("stealth", false) and float(h.get("scan", 1.0)) <= 1.0)
	var sc0 := int(g.S.equipment.get("scanner", 0))
	var booster := -1
	for i in range(g.db.data.EQUIPMENT.scanner.size()):
		if g.db.data.EQUIPMENT.scanner[i].has("fog"):
			booster = i
	ok(booster >= 0 and aux_of("shielding") > 0, "the sensor booster and hull shielding are in the shops' data")
	g.S.hull_id = plain
	g.S.equipment.aux = 0
	g.S.equipment.scanner = 0
	# hull shielding: less wear and less drag in the Crucible
	settle.call("ironwake")
	var wear0: float = F.wear_rate()
	var spd0: float = F.speed_mult()
	ok(F.fit_line() == "Your fit: no counter", "an unfitted ship is told it has no counter")
	g.S.equipment.aux = aux_of("shielding")
	ok(F.wear_rate() < wear0 * 0.5 and F.speed_mult() > spd0 and F.speed_mult() < 1.0, "hull shielding cuts wear (%.5f -> %.5f) and some drag" % [wear0, F.wear_rate()])
	ok("hull shielding" in F.fit_line() and "hull shielding" in F.alert_line(), "the alert card names the counter you fitted")
	ok(F.scan_mult() == 1.0 and F.detect_mult() == 1.0, "shielding changes nothing the Crucible doesn't do")
	g.S.equipment.aux = 0
	# sensor booster: most of the Veil's scanner loss back, customs fog stays
	settle.call("outlaw_port")
	var scan0: float = F.scan_mult()
	var det0: float = F.detect_mult()
	g.S.equipment.scanner = booster
	ok(F.scan_mult() > scan0 and F.scan_mult() < 1.0 and F.scan_mult() >= 1.0 - (1.0 - scan0) * 0.26, "a sensor booster cancels most of the fog (%.2f -> %.2f)" % [scan0, F.scan_mult()])
	ok(F.detect_mult() == det0, "the fog still hides you with a booster fitted")
	g.S.equipment.scanner = 0
	# explorer hulls lose less scanner range on their own
	var scout: int = hull_where.call(func(h): return float(h.get("scan", 1.0)) > 1.2)
	g.S.hull_id = scout
	ok(F.scan_mult() > scan0, "an explorer hull keeps more scanner range in fog")
	# stealth hulls ignore the chokepoint's raised detection
	g.S.hull_id = plain
	settle.call("narrows")
	ok(F.detect_mult() > 1.0 and "no counter" in F.fit_line(), "a plain hull is scanned from further in the Narrows")
	g.S.hull_id = hull_where.call(func(h): return bool(h.get("stealth", false)))
	ok(F.detect_mult() == 1.0 and "low signature" in F.fit_line(), "a low-signature hull slips the chokepoint")
	# the stabiliser shows as the Maelstrom's counter
	g.S.hull_id = plain
	settle.call("eidolon")
	g.S.equipment.aux = aux_of("stabiliser")
	ok("stabiliser" in F.fit_line() and not F.shear_on(), "the stabiliser answers the Maelstrom")
	g.S.equipment.aux = 0
	g.S.equipment.scanner = sc0
	g.S.current = g.db.capital_planet(k.call("kepler"))
	F.step(0.1, false)
	ok(F.fit_line() == "", "open space needs no counter")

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
	var dep := float(g.db.planets[pi].get("depleted", 0.0))
	g.db.planets[pi].depleted = 0.0
	var full: float = float(g.rocks.gen_world(pi).rocks.size())
	g.db.planets[pi].depleted = dep
	g.rocks.ensure(pi)
	ok(dep > 0.0 and g.S.worlds[pi].rocks.size() < full * 0.8, "abandoned belts start half-stripped (%d of %d)" % [g.S.worlds[pi].rocks.size(), int(full)])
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
		# 9.5: colonies grow only with delivered goods, so the economy runs too
		g.S.play_time = float(g.S.play_time) + 2.0
		if i % 15 == 0:
			g.market.sim(30.0)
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

func _sov_settle(si: int):
	var s: Dictionary = g.galaxy.state()
	var k := str(si)
	s.owner[k] = "concord"
	s.sov[k] = "concord"
	s.loyalty[k] = 100.0
	s.strength[k] = g.gsim.garrison_cap(si)

## Run the economy and faction strategy together for secs.
func _sup_run(secs: float, dt := 60.0):
	var t := 0.0
	while t < secs:
		g.S.play_time = float(g.S.play_time) + dt
		g.market.sim(dt)
		g.gsim.strategy(dt, true)
		t += dt

func _sup_str(keys: Array) -> float:
	var n := 0.0
	for key in keys:
		n += float(g.galaxy.state().strength.get(str(g.db.system_by_key(key)), 0.0))
	return n

## Task 9.2: garrisons are kept from the economy's war goods (plating, parts,
## coolant). Blockading Foundry cuts its works off from the other Clan holds
## and its own garrison off from fuel, and Clan strength falls over time
## against the same galaxy left alone; works stopped everywhere thin every
## garrison towards its floor, and they rebuild when supply returns.
func test_supply():
	var sim = g.gsim
	var clans := ["clan_hold", "anvil", "cinder", "ironwake", "foundry"]
	var fd: int = g.db.system_by_key("foundry")
	var ch: int = g.db.system_by_key("clan_hold")
	# control: the same galaxy, left alone
	t.fresh()
	sim.refresh_supply()
	var full := true
	for f in sim.PERSONA:
		for si in sim.systems_of(f):
			full = full and is_equal_approx(sim.supply(si), 1.0)
	ok(full, "every faction starts fully supplied by its own works")
	ok(sim.works_share("rust", fd, "parts") == 1.0 and sim.works_share("concord", fd, "parts") == 0.0, "Foundry's works supply the Clans, not the Concord")
	_sup_run(3600)
	var ctl_sup: float = sim.supply(ch)
	_sup_run(7200)
	var ctl: float = _sup_str(clans)
	var ctl_fd: float = _sup_str(["foundry"])
	# blockade Foundry after the same first hour
	t.fresh()
	_sup_run(3600)
	var cut: Array = []
	for r in g.routes.touching(fd):
		cut.append(str(r.id))
		g.routes.blockade(str(r.id), 1.0e6)
	_sup_run(1800)
	ok(sim.supply(fd) < 0.8, "blockaded, Foundry's garrison gets no fuel (supply %d%%)" % int(sim.supply(fd) * 100.0))
	ok(sim.supply(ch) < ctl_sup - 0.02, "and Foundry's parts and plating stop reaching Clan Hold (%d%% vs %d%%)" % [int(sim.supply(ch) * 100.0), int(ctl_sup * 100.0)])
	_sup_run(5400)
	var blk: float = _sup_str(clans)
	ok(blk < ctl - 15.0, "blockading Foundry weakens the Clan garrisons over time (%d vs %d left alone)" % [int(blk), int(ctl)])
	ok(_sup_str(["foundry"]) < ctl_fd * 0.9, "Foundry's own garrison most of all (%d vs %d)" % [int(_sup_str(["foundry"])), int(ctl_fd)])
	ok(_sup_str(["foundry"]) > sim.garrison_cap(fd) * sim.SUPPLY_FLOOR * 0.9, "but it thins, it does not vanish")
	for id in cut:
		g.routes.lift(id)
	_sup_run(600)
	ok(sim.supply(fd) > 0.8 and sim.supply(ch) >= ctl_sup - 0.05, "lift the blockade and supply returns (%d%%, %d%%)" % [int(sim.supply(fd) * 100.0), int(sim.supply(ch) * 100.0)])
	# strength follows supply: every Clan works stopped
	t.fresh()
	var s: Dictionary = g.galaxy.state()
	for key in clans:
		s.strength[str(g.db.system_by_key(key))] = sim.garrison_cap(g.db.system_by_key(key))
		g.market.disrupt(g.db.system_by_key(key), 1.0e6)
	sim.refresh_supply()
	ok(sim.supply(ch) < 0.3, "with every Clan works down the Clans have only what they buy in unclaimed space (%d%%)" % int(sim.supply(ch) * 100.0))
	for i in range(90):
		sim.strategy(60.0, true)
	var lo: float = float(s.strength[str(ch)]) / sim.garrison_cap(ch)
	ok(lo < 0.6 and lo > sim.SUPPLY_FLOOR * 0.9, "an unsupplied garrison wears towards its floor (%d%% of its cap)" % int(lo * 100.0))
	for key in clans:
		g.market.restore(g.db.system_by_key(key))
	for i in range(90):
		sim.strategy(60.0, true)
	ok(float(s.strength[str(ch)]) / sim.garrison_cap(ch) > lo + 0.1, "and rebuilds once the works run again")
	# spread thin: a faction holding more than its works can keep
	t.fresh()
	s = g.galaxy.state()
	for key in ["haven", "crossroads", "narrows", "kepler", "ember"]:
		s.owner[str(g.db.system_by_key(key))] = "concord"
	sim.refresh_supply()
	ok(sim.supply(g.db.system_by_key("concord_prime")) < 1.0, "holding more than its works can supply stretches a faction thin (%d%%)" % int(sim.supply(g.db.system_by_key("concord_prime")) * 100.0))

## Task 9.5: faction colonies. A survey gives a faction nothing until real
## goods reach it: its lots leave the makers' stock, fly as freight and only
## what lands counts. Enough delivered builds an outpost (control and law
## at once, half the garrison cap and income), more a settlement. Cut every
## route in and nothing arrives: the survey stalls and is abandoned.
func test_colonies():
	var co = g.colonies
	t.fresh()
	var s: Dictionary = g.galaxy.state()
	var nar: int = g.db.system_by_key("narrows")
	ok(g.gsim.free_for_faction(nar), "the Narrows is free to settle")
	var c: Dictionary = co.survey("concord", nar, true)
	ok(not c.is_empty() and co.fstage(nar) == 1 and g.galaxy.owner(nar) == "" and co.fmult(nar) == 0.0, "a survey claims nothing yet (owner \"%s\")" % g.galaxy.owner(nar))
	ok(not g.gsim.free_for_faction(nar) and co.survey("rust", nar, true).is_empty(), "nobody else can survey it")
	ok(co.survey("concord", g.db.system_by_key("haven"), true).is_empty(), "and a faction grows one colony at a time")
	# lots are ordered from real stock but nothing lands without the economy
	for si in range(g.db.systems.size()):
		g.market.inv(si)
	var pl0: float = g.market.total("plating")
	for i in range(30):
		g.S.play_time = float(g.S.play_time) + 2.0
		g.gsim.strategy(2.0, false)
	var lots: Array = g.market.freight().filter(func(f): return int(f.get("col", -1)) == nar)
	ok(not lots.is_empty() and g.market.total("plating") < pl0, "the survey orders lots out of the makers' stock (%d lots)" % lots.size())
	ok(g.market.inbound(nar, "plating") == 0.0 and co.finbound(nar, "plating") > 0.0, "they count for the colony, not the Narrows station")
	ok(co.fstage(nar) == 1, "goods on the way are not goods delivered")
	# a partial delivery is not a stage
	co.receive({"col": nar, "k": "plating"}, 40.0)
	ok(co.fstage(nar) == 1 and co.fneed(nar, "plating") == 0.0 and co.fneed(nar, "parts") > 0.0, "one good delivered in full is not enough: %s" % co.ftext(nar))
	# run the economy: the lots land and the colony grows
	var t0 := float(g.S.play_time)
	var outpost_t := -1.0
	var settle_t := -1.0
	while float(g.S.play_time) - t0 < 7200.0 and settle_t < 0.0:
		_sup_run(10.0, 10.0)     # look every step: a fresh outpost can be attacked soon after (9.6)
		if outpost_t < 0.0 and co.fstage(nar) >= 2:
			outpost_t = float(g.S.play_time) - t0
			ok(g.galaxy.owner(nar) == "concord" and g.galaxy.sovereign(nar) == "concord" and not g.galaxy.occupied(nar), "delivered goods build an outpost: the Narrows is Concord space, law and all (%s, %s)" % [g.galaxy.owner(nar), g.galaxy.sovereign(nar)])
			ok(absf(co.fmult(nar) - 0.5) < 0.01, "an outpost supports half a system's garrison and income")
		if co.fstage(nar) >= 3:
			settle_t = float(g.S.play_time) - t0
	ok(outpost_t > 0.0 and settle_t > outpost_t, "then a settlement (outpost after %d min, settlement after %d min)" % [int(outpost_t / 60.0), int(settle_t / 60.0)])
	print("  galaxy: a Concord colony at the Narrows: outpost after %d min, settlement after %d min" % [int(outpost_t / 60.0), int(settle_t / 60.0)])
	ok(co.fmult(nar) == 1.0 and co.ftext(nar).begins_with("Concord settlement"), "a settlement gives the full amount: %s" % co.ftext(nar))
	var logged := 0
	for l in s.fcol_log:
		if int(l.si) == nar:
			logged += 1
	ok(logged >= 3, "every stage is logged (%d)" % logged)
	# cut every route in: nothing arrives, the survey stalls and is dropped
	t.fresh()
	s = g.galaxy.state()
	for r in g.routes.touching(nar):
		g.routes.blockade(str(r.id), 1.0e6, "test")
	g.market._hops = []
	co.survey("concord", nar, true)
	_sup_run(1200.0, 10.0)
	ok(co.fstage(nar) == 1 and float(co.fcol(nar).got.get("plating", 0.0)) == 0.0, "with every route into the Narrows shut, only what the Narrows makes itself reaches the survey, and no plating (%s)" % co.ftext(nar))
	_sup_run(co.FABANDON_T, 10.0)
	var dropped := false
	for l in s.fcol_log:
		dropped = dropped or (int(l.si) == nar and "abandoned" in str(l.text))
	ok(dropped and g.galaxy.owner(nar) == "", "so it stalls and is abandoned")
	# raided lots lose their share on the way
	t.fresh()
	co.survey("concord", nar, true)
	var lot: Dictionary = g.market.ship(g.db.system_by_key("highbank"), nar, "plating", 20.0, 1.0)
	lot.col = nar
	lot.via = [str(g.routes.between(g.db.system_by_key("highbank"), nar).id)]
	g.market.raid(str(lot.via[0]), 600.0)
	g.market.deliver(int(lot.id))
	ok(absf(float(co.fcol(nar).got.get("plating", 0.0)) - 20.0 * (1.0 - g.market.PIRACY_LOSS)) < 0.01, "pirates on the route take their share of a colony lot (%.0f of 20 landed)" % float(co.fcol(nar).got.get("plating", 0.0)))

## Task 9.4: conflict events come out of the sim with warnings. A Concord
## blockade of the Narrows is announced, then shuts the highway to Vharr
## Gate: jumps and freight take the way round, and the route reopens when
## it ends (or at once when the war stops). Raids put pirates on a route;
## a fleet on its way is a warning, then a siege that stops the works; an
## owner taking back its own system is a liberation. Same galaxy, same events.
func _cf_run(secs: float, dt := 2.0):
	var t := 0.0
	while t < secs:
		g.S.play_time = float(g.S.play_time) + dt
		g.gsim.strategy(dt, true)
		t += dt

func test_conflicts():
	var cf = g.conflicts
	var dp = g.diplomacy
	t.fresh()
	var s: Dictionary = g.galaxy.state()
	var nar: int = g.db.system_by_key("narrows")
	var vg: int = g.db.system_by_key("vharr_gate")
	var hb: int = g.db.system_by_key("highbank")
	var nv: Dictionary = g.routes.between(nar, vg)
	var tg: Array = cf.targets("concord", "vharr")
	ok(not tg.is_empty() and str(tg[0][1]) == str(nv.id) and int(tg[0][2]) == nar and int(tg[0][3]) == hb,
		"at war with the Swarm, the Concord's best blockade is the Narrows highway to Vharr Gate, held from Highbank (%s)" % (str(tg[0]) if not tg.is_empty() else "none"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var e: Dictionary = cf.plan_blockade("concord", rng)
	ok(not e.is_empty() and str(e.route) == str(nv.id) and str(e.phase) == "warn" and "war" in str(e.why), "the blockade is announced first, with its reason: \"%s\"" % str(e.get("why", "")))
	ok(g.routes.status(nv) == "open" and "Keth" in cf.detour_text(nv), "the route stays open through the warning, which names the way round (%s)" % cf.detour_text(nv))
	_cf_run(cf.BLOCK_WARN + 4.0)
	ok(str(e.phase) == "on" and g.routes.status(nv) == "blockaded" and "blockade" in g.routes.lock(nv), "then the highway shuts: \"%s\"" % g.routes.lock(nv))
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
	var p: Array = g.galaxy.route(hb, vg, false)
	var through := false
	for i in range(p.size() - 1):
		through = through or (int(p[i]) == nar and int(p[i + 1]) == vg)
	ok(p.size() >= 3 and not through, "jumps from Highbank to Vharr Gate go round it (%s)" % " > ".join(p.map(func(x): return str(g.db.systems[int(x)].name))))
	g.market._hops = []
	ok(g.market.hops(nar, vg) >= 2.0, "and so does freight (%d hops)" % int(g.market.hops(nar, vg)))
	ok(not cf.panel_lines(nar).is_empty() and "blockade" in str(cf.panel_lines(nar)[0]), "the map panel shows it: %s" % str(cf.panel_lines(nar)))
	_cf_run(cf.BLOCK_T + 4.0)
	ok(str(e.phase) == "over" and g.routes.status(nv) == "open", "after %d min the blockade lifts and the route reopens (%s)" % [int(cf.BLOCK_T / 60.0), str(e.end)])
	var logged := false
	for l in cf.log_list():
		logged = logged or ("lifted" in str(l.text) and int(l.id) == int(e.id))
	ok(logged, "every step is logged")
	# the war ends: the blockade lifts at once
	t.fresh()
	e = cf.blockade("concord", "vharr", str(nv.id), nar)
	_cf_run(cf.BLOCK_WARN + 4.0)
	ok(g.routes.status(nv) == "blockaded", "a second blockade shuts the route")
	var r: Dictionary = dp.rel("concord", "vharr")
	r.state = "ceasefire"
	_cf_run(4.0)
	ok(str(e.phase) == "over" and g.routes.status(nv) == "open" and "war" in str(e.end), "a ceasefire lifts it at once (%s)" % str(e.end))
	# raids: pirates on a route take freight until they move on
	t.fresh()
	var fr: Dictionary = cf.plan_raid("vharr", rng)
	ok(not fr.is_empty() and str(fr.vs) in ["concord", "rust"] and g.market.raided(str(fr.route)), "the Swarm raids an enemy's freight: \"%s\"" % str(fr.get("why", "none")))
	var pe: Dictionary = cf.plan_pirates(rng)
	var home: int = g.universe.outlaw_si()
	var pr: Dictionary = g.routes.of(str(pe.get("route", "")))
	ok(not pr.is_empty() and (int(pr.ia) == home or int(pr.ib) == home or g.db.systems[home].lanes.has(int(pr.ia)) or g.db.systems[home].lanes.has(int(pr.ib))), "Gallows Rock pirates raid a route round their port (%s)" % (g.routes.route_name(pr) if not pr.is_empty() else "none"))
	ok(g.market.raided(str(pe.get("route", ""))), "and the market loses freight on it")
	_cf_run(cf.RAID_T + 4.0)
	ok(str(pe.phase) == "over" and not g.market.raided(str(pe.route)), "until they move on")
	# sieges: a fleet on its way is a warning, then the works stop
	t.fresh()
	s = g.galaxy.state()
	s.owner[str(nar)] = "vharr"
	s.sov[str(nar)] = "vharr"
	s.strength[str(nar)] = 15.0
	s.strength[str(hb)] = 300.0
	s.fleets.append({"fac": "concord", "from": hb, "to": nar, "strength": 200.0, "eta": 30.0, "total": 30.0})
	_cf_run(2.0)
	var sg: Dictionary = cf.get_event(int(s.fleets[0].get("cid", -1))) if not s.fleets.is_empty() else {}
	ok(str(sg.get("kind", "")) == "siege" and str(sg.phase) == "warn" and "arrives" in cf.text(sg), "a Concord fleet heading for the Narrows is a warning first: %s" % cf.text(sg))
	for i in range(15):
		s.strength[str(nar)] = maxf(150.0, float(s.strength[str(nar)]))    # 9.6: shipyards rebuild slowly, so hold it
		_cf_run(2.0)
	for i in range(int(cf.SIEGE_AFTER / 2.0) + 2):
		s.strength[str(nar)] = 400.0
		if s.contested.has(str(nar)):
			s.contested[str(nar)].s = 400.0
		_cf_run(2.0)
	ok(str(sg.phase) == "on" and g.market.is_down(nar), "then a siege that stops the Narrows' works")
	s.strength[str(nar)] = 0.0
	s.contested[str(nar)].s = 5000.0
	_cf_run(4.0)
	ok(str(sg.phase) == "over" and "took" in str(sg.end), "and ends when the battle does (%s)" % str(sg.end))
	# liberation: the Vharr come back for the system they lost
	_cf_run(4.0)
	s.strength[str(nar)] = 200.0
	s.contested[str(nar)] = {"att": "vharr", "def": "concord", "s": 200.0, "from": vg, "t": 0.0}
	_cf_run(2.0)
	var lb: Dictionary = cf.active().back() if not cf.active().is_empty() else {}
	ok(str(lb.get("kind", "")) == "liberation" and "back" in str(lb.why), "the Vharr retaking it is a liberation: \"%s\"" % str(lb.get("why", "")))
	# out of the sim: the same galaxy gives the same events
	t.fresh()
	_sup_run(10800, 60.0)
	var kinds := {}
	for l in cf.log_list():
		kinds[str(l.kind)] = true
	var log1 := str(cf.log_list())
	ok(kinds.has("blockade") and kinds.has("raid"), "three hours of the live sim raise blockades and raids by themselves (%s)" % ", ".join(kinds.keys()))
	t.fresh()
	_sup_run(10800, 60.0)
	ok(str(cf.log_list()) == log1, "and the same galaxy run again raises exactly the same ones")

## A battle the attacker wins outright, then a full garrison.
## Task 9.3: faction relations change only on measured causes, each change
## logged with its reason: war-weary sides agree a ceasefire and break it
## once rearmed; occupations push rivals to an embargo, then war; rivals at
## peace facing a strong common enemy ally; the Vharr sign nothing.
func test_diplomacy():
	var dp = g.diplomacy
	var sim = g.gsim
	t.fresh()
	var s: Dictionary = g.galaxy.state()
	ok(sim.at_war("rust", "vharr") and sim.at_war("vharr", "concord") and dp.rel_state("concord", "rust") == "neutral" and not sim.rivals("concord", "rust") and not sim.at_war("concord", "rust"), "the factions start as the lore has them: the Swarm at war with both, the Concord and Clans at an uneasy peace")
	ok(dp.rel_log().is_empty(), "with nothing logged yet")
	# no random flips: a galaxy held still settles once and never flickers
	for i in range(360):
		dp.relations_step(60.0, true)
	var pairs := {}
	for e in dp.rel_log():
		pairs[str(e.a) + str(e.b) + str(e.to)] = int(pairs.get(str(e.a) + str(e.b) + str(e.to), 0)) + 1
	var once := true
	for k in pairs:
		once = once and int(pairs[k]) == 1
	ok(once and dp.rel_log().size() <= 3 and sim.at_war("rust", "vharr"), "six hours of a galaxy held still: %d change%s, none undone (%s)" % [dp.rel_log().size(), "" if dp.rel_log().size() == 1 else "s", ", ".join(pairs.keys())])
	# the whole sim is deterministic, and every change has its reason
	t.fresh()
	_sup_run(10800, 60.0)
	var log1 := str(dp.rel_log()) + str(g.galaxy.state().owner) + str(g.galaxy.state().strength)
	var why := true
	for e in dp.rel_log():
		why = why and str(e.why).length() > 12
	ok(why, "three hours of the live sim log %d changes, each with its reason" % dp.rel_log().size())
	t.fresh()
	_sup_run(10800, 60.0)
	ok(str(dp.rel_log()) + str(g.galaxy.state().owner) + str(g.galaxy.state().strength) == log1, "the same galaxy run again makes exactly the same changes")
	# war weariness: losses end a war in a ceasefire, but not before it has run an hour
	t.fresh()
	s = g.galaxy.state()
	var r: Dictionary = dp.rel("rust", "vharr")
	var foundry: int = g.db.system_by_key("foundry")
	dp.on_losses("rust", "vharr", 5000.0, foundry)
	ok(float(r.weary) >= dp.TO_CEASEFIRE, "heavy losses make both sides war-weary (%d)" % int(r.weary))
	dp.relations_step(600.0, true)
	ok(str(r.state) == "war", "a war runs its first hour whatever the losses")
	var tgt := -1
	for j in g.db.systems[foundry].lanes:
		if str(s.owner.get(str(j), "")) == "vharr" or tgt < 0:
			tgt = int(j)
	s.contested[str(foundry)] = {"att": "vharr", "def": "rust", "s": 30.0, "from": tgt, "t": 0.0}
	s.owner[str(tgt)] = "vharr"
	var back0 := float(s.strength.get(str(tgt), 0.0))
	r.weary = 90.0
	r.since = -1.0e6
	dp.relations_step(60.0, true)
	ok(str(r.state) == "ceasefire" and "exhausted" in str(r.why) and "Foundry" in str(r.why), "then the exhausted sides agree a ceasefire: \"%s\"" % str(r.why))
	ok(not sim.at_war("rust", "vharr") and not sim.rivals("rust", "vharr"), "and stop fighting")
	ok(not s.contested.has(str(foundry)) and float(s.strength.get(str(tgt), 0.0)) > back0 + 29.0, "the battle at Foundry breaks off and the attackers go home")
	s.fleets.append({"fac": "vharr", "from": tgt, "to": foundry, "strength": 20.0, "eta": 1.0, "total": 1.0})
	sim.move_fleets(2.0)
	ok(not s.contested.has(str(foundry)), "a fleet already on its way turns back")
	var e_last: Dictionary = dp.rel_log().back()
	ok(str(e_last.from) == "war" and str(e_last.to) == "ceasefire" and str(e_last.why) == str(r.why), "the change is logged with its reason")
	r.tension = 95.0
	r.weary = 0.0
	dp.relations_step(60.0, true)
	ok(str(r.state) == "ceasefire", "a ceasefire holds its minimum time however high tension runs")
	var mins := 0
	while str(r.state) == "ceasefire" and mins < 300:
		dp.relations_step(60.0, true)
		mins += 1
	ok(str(r.state) == "war" and "rearmed" in str(r.why), "rearmed, with tension still high, it breaks back into war after %d more min" % mins)
	# the Vharr sign nothing: a ceasefire with them never becomes peace
	var cv: Dictionary = dp.rel("concord", "vharr")
	cv.state = "ceasefire"
	cv.since = -1.0e6
	cv.tension = 0.0
	cv.weary = 50.0
	dp.relations_step(60.0, true)
	ok(str(cv.state) == "ceasefire" and not dp.embargo("concord", "vharr"), "the Swarm never makes peace or embargoes: Vharr Gate keeps trading")
	# the neutral pair: a dispute shuts their trade, never more
	t.fresh()
	s = g.galaxy.state()
	var cr: Dictionary = dp.rel("concord", "rust")
	cr.tension = 95.0
	dp.relations_step(60.0, true)
	ok(bool(cr.embargo) and str(cr.state) == "neutral" and not sim.at_war("concord", "rust") and not sim.rivals("concord", "rust"), "a bad quarrel between the Concord and the Clans brings an embargo, not a war")
	var csys := -1
	var rsys := -1
	for k in s.sov:
		if str(s.sov[k]) == "concord" and csys < 0:
			csys = int(k)
		if str(s.sov[k]) == "rust" and rsys < 0:
			rsys = int(k)
	ok(dp.trade_blocked(csys, rsys) and not dp.trade_blocked(csys, csys), "freight between Concord and Clan systems is blocked")
	mins = 0
	while bool(cr.embargo) and mins < 600:
		dp.relations_step(60.0, true)
		mins += 1
	ok(not bool(cr.embargo) and str(cr.state) == "neutral" and not dp.trade_blocked(csys, rsys), "it blows over by itself (%d min) and trade starts again" % mins)
	# the Factions window shows how they stand and why
	var dui = preload("res://src/ui/ui_diplomacy.gd").new(g.ui)
	var box := VBoxContainer.new()
	dui.build_relations(box)
	var txt := ""
	for c in box.find_children("*", "Label", true, false):
		txt += str(c.text) + "\n"
	box.free()
	ok("BETWEEN THE FACTIONS" in txt and "Uneasy peace" in txt and "their own law" in txt, "the Factions window lists each relation with its reason and the latest changes")
	# an older save has no relations: they start from the lore
	s.erase("rel")
	s.erase("dlog")
	ok(dp.rel_state("concord", "rust") == "neutral" and dp.rel_log().is_empty(), "an older save starts its relations fresh")

## The Clans are a neutral third party: they and the Concord never fight or
## hold each other's systems, a save from when they did settles, pirates are
## not Clan ships, and only you can still make an enemy of the Clans.
func test_neutral_clans():
	var dp = g.diplomacy
	var sim = g.gsim
	t.fresh()
	var s: Dictionary = g.galaxy.state()
	var bad := 0
	for i in range(540):    # nine hours of the live galaxy
		_sup_run(60, 60.0)
		for k in s.contested:
			bad += int(dp.neutral(str(s.contested[k].att), str(s.contested[k].def)))
		for k in s.owner:
			bad += int(dp.neutral(str(s.owner[k]), str(s.sov.get(k, ""))))
	ok(bad == 0 and dp.rel_state("concord", "rust") == "neutral", "nine hours of the live galaxy: no battle or occupation between the Concord and the Clans (%d)" % bad)
	# the Clans free a Concord system from the Swarm: it goes back to the Concord
	t.fresh()
	s = g.galaxy.state()
	var cr: int = g.db.system_by_key("crossroads")
	var k := str(cr)
	_sov_settle(cr)
	_sov_conquer(cr, "vharr")
	ok(g.galaxy.owner(cr) == "vharr", "the Swarm holds Crossroads")
	_sov_conquer(cr, "rust")
	ok(g.galaxy.owner(cr) == "concord" and not g.galaxy.occupied(cr), "the Clans drive it out and hand Crossroads back")
	# an old save, mid-war: occupied systems, a battle, a fleet and a siege by the Swarm
	t.fresh()
	s = g.galaxy.state()
	var rs := ""
	var cs: Array = []
	for q in s.owner:
		if str(s.owner[q]) == "concord" and str(s.sov.get(q, "")) == "concord":
			cs.append(q)
		elif str(s.owner[q]) == "rust" and rs == "":
			rs = q
	for q in g.db.systems.size():    # a bigger Concord, as in a long game
		if cs.size() < 3 and str(s.owner.get(str(q), "")) == "":
			s.owner[str(q)] = "concord"
			s.sov[str(q)] = "concord"
			cs.append(str(q))
	ok(cs.size() >= 3 and rs != "", "both have systems to fight over")
	s.owner[cs[0]] = "rust"
	s.contested[cs[0]] = {"att": "vharr", "def": "rust", "s": 5.0, "from": 0, "t": 0.0}
	s.contested[cs[1]] = {"att": "rust", "def": "concord", "s": 40.0, "from": int(rs), "t": 0.0, "ev": 1}
	s.fleets = [{"fac": "concord", "from": int(cs[2]), "to": int(rs), "strength": 25.0, "eta": 30.0, "total": 60.0}]
	var r: Dictionary = dp.rel("concord", "rust")
	r.state = "war"
	r.tension = 90.0
	r.embargo = true
	var home_r := float(s.strength.get(rs, 0.0))
	var home_c := float(s.strength.get(cs[2], 0.0))
	var c: Dictionary = g.S.contracts
	c.offers.append({"id": 9001, "kind": "jumpers", "ckey": "x", "faction": "concord", "foe": "rust", "text": ""})
	c.active.append({"id": 9002, "kind": "blockade", "faction": "concord", "foe": "rust", "planet": 0, "text": "Break the Clan blockade."})
	ok(dp.rel_state("concord", "rust") == "neutral" and not dp.embargo("concord", "rust"), "an old save's Concord and Clan war ends on loading")
	ok(str(s.owner[cs[0]]) == "concord" and str(s.contested[cs[0]].def) == "concord", "the occupied system goes back, still under the Swarm's siege")
	ok(not s.contested.has(cs[1]) and s.fleets.is_empty() and is_equal_approx(float(s.strength[rs]), home_r + 40.0) and is_equal_approx(float(s.strength[cs[2]]), home_c + 25.0), "battles between them break off and the fleets go home")
	ok(str(dp.rel_log().back().to) == "neutral", "the log says why")
	ok(c.offers.filter(func(o): return int(o.id) == 9001).is_empty(), "a war job against the Clans leaves the board")
	var act: Dictionary = c.active.filter(func(o): return int(o.id) == 9002)[0]
	ok(str(act.foe) == "pirates" and not "Clan" in str(act.text), "one you already took is against pirates now: %s" % str(act.text))
	# the people: Teague's seat goes to Haldane, and he is an outcast
	t.fresh()
	var old := {"people": {"p": {"teague": {"name": "Warmaster Orsa Grieve", "gen": 1}}}, "story": {"chains": {}}}
	g.people.store_migrate({}, 0)
	var sv := {}
	sv[g.people.store_key] = old.people
	sv.story = old.story
	g.people.store_migrate(sv, 0)
	ok(str(old.people.p.haldane.name) == "Warmaster Orsa Grieve" and not old.people.p.has("teague"), "an old save keeps the Warmaster it had, and Teague is his own man")
	sv = {"story": {"chains": {"warmaster": {"closed": true}}}}
	sv[g.people.store_key] = {"p": {"teague": {"name": "Warmaster Orsa Grieve", "gen": 1}}}
	g.people.store_migrate(sv, 0)
	ok(str(sv[g.people.store_key].p.teague.name) == str(g.db.data.SUCCESSORS.teague[0]), "if you already beat him, his outcasts have a new captain")
	# pirates are nobody's: shooting them costs no Clan standing
	t.fresh()
	var p: Dictionary = g.combat.spawn_pirate(0, "fighter", g.S.player + Vector2(300, 0))
	var clan: Dictionary = g.combat.spawn(0, "rust", "fighter", g.S.player + Vector2(-300, 0))
	ok(g.combat.is_pirate(p) and not g.combat.is_pirate(clan) and not g.boarding.lawful(p) and g.boarding.lawful(clan), "pirates are fair game; a Clan ship is not")
	ok(not g.combat.hostile("rust", "you"), "the Clans leave you alone")
	var hu: Dictionary = g.law.spawn_hunters(0, [["fighter", "rust", false]])[0]
	ok(g.combat.independent(hu) and g.combat.foe_of_player(hu) and not g.boarding.lawful(hu) and g.combat.whose(hu) == "Bounty hunter", "a freelance bounty hunter is nobody's ship either")
	var cb = g.contraband
	cb.crates.clear()
	for i in range(60):
		cb._on_destroyed({"who": "rust", "crew": "", "cls": "fighter", "wi": 0})
		cb._on_destroyed({"who": "rust", "crew": "hunter", "cls": "fighter", "wi": 0})
	ok(cb.crates.is_empty(), "Clan ships and hunters drop no drugs")
	for i in range(60):
		cb._on_destroyed({"who": "rust", "crew": "pirate", "cls": "fighter", "wi": 0})
	ok(not cb.crates.is_empty(), "pirates do")
	cb.crates.clear()
	g.S.standing["rust"] = -80.0
	ok(g.combat.hostile("rust", "you") and not g.boarding.lawful(clan), "unless you make war on them: then they come for you")
	g.S.standing["rust"] = 0.0

func _sov_conquer(si: int, by: String):
	var s: Dictionary = g.galaxy.state()
	var k := str(si)
	var cap: float = g.gsim.garrison_cap(si)
	s.strength[k] = 0.0
	s.contested[k] = {"att": by, "def": str(s.owner.get(k, "")), "s": cap, "from": int(g.galaxy.sys(si).lanes[0]), "t": 0.0}
	g.gsim.battles(2.0, true)
	s.strength[k] = cap

## Task 9.1: a Concord-ruled Crossroads taken by a Clan army stays Concord by
## law until the Clans have held it for about an hour; a thin garrison takes
## longer, a counter-attack stops the clock, and liberation brings it back.
## (Faction home regions are protected and never change hands at all.)
func test_sovereignty():
	t.fresh()
	var gx = g.galaxy
	var sim = g.gsim
	var au = g.authority
	var s: Dictionary = gx.state()
	var hb: int = g.db.system_by_key("crossroads")
	var k := str(hb)
	var cap: float = sim.garrison_cap(hb)
	_sov_settle(hb)
	ok(gx.sovereign(hb) == "concord" and not gx.occupied(hb) and is_equal_approx(gx.loyalty(hb), 100.0), "Crossroads starts as Concord space, loyal")
	var crime0: float = au.base_numbers(hb).crime
	var inc0: float = sim.income(hb)
	_sov_conquer(hb, "vharr")
	au.refresh()
	ok(gx.owner(hb) == "vharr" and gx.sovereign(hb) == "concord" and gx.occupied(hb), "a Vharr victory takes control, not sovereignty")
	ok(au.key_of(hb) == "concord", "the occupied system keeps Concord law")
	ok(not g.galaxy.occupied(g.db.system_by_key("highbank")), "nothing else is occupied")
	ok(float(au.base_numbers(hb).crime) > crime0, "occupation brings unrest")
	ok(sim.income(hb) < inc0, "a loyal people pay their occupier less")
	for i in range(30):
		sim.sovereignty(60.0, true)
	ok(gx.sovereign(hb) == "concord" and gx.loyalty(hb) > 0.0 and gx.loyalty(hb) < 100.0, "half an hour later: still Concord by law, loyalty %d%%" % int(gx.loyalty(hb)))
	# the Concord fighting to take it back stops the clock
	var l0: float = gx.loyalty(hb)
	s.contested[k] = {"att": "concord", "def": "vharr", "s": 10.0, "from": 0, "t": 0.0}
	for i in range(30):
		sim.sovereignty(60.0, true)
	ok(is_equal_approx(gx.loyalty(hb), l0), "loyalty holds while the sovereign fights for it")
	s.contested.erase(k)
	var mins := 30
	while gx.sovereign(hb) == "concord" and mins < 120:
		sim.sovereignty(60.0, true)
		mins += 1
	au.refresh()
	ok(mins >= 55 and mins <= 65, "the law changes after about an hour of sustained control (%d min)" % mins)
	ok(gx.sovereign(hb) == "vharr" and au.key_of(hb) == "swarm" and not gx.occupied(hb), "after an hour of sustained control it is Vharr space under their law")
	ok(gx.loyalty(hb) < 30.0, "a new sovereign starts with little loyalty")
	# liberation: the Concord retakes it and its new loyalty wears fast
	_sov_conquer(hb, "concord")
	ok(gx.owner(hb) == "concord" and gx.sovereign(hb) == "vharr" and au.key_of(hb) == "swarm", "retaken by the Concord: the Swarm's law until its hold fades")
	for i in range(15):
		sim.sovereignty(60.0, true)
	au.refresh()
	ok(gx.sovereign(hb) == "concord" and au.key_of(hb) == "concord", "a shallow new loyalty is gone in a quarter hour")
	# a thin garrison wears loyalty slower
	t.fresh()
	s = gx.state()
	_sov_settle(hb)
	_sov_conquer(hb, "vharr")
	s.strength[k] = cap * 0.1
	for i in range(65):
		sim.sovereignty(60.0, true)
	ok(gx.sovereign(hb) == "concord", "a thin garrison has not changed the law in an hour")
	# saves
	var path := "user://test_sov.save"
	var loy: float = gx.loyalty(hb)
	ok(g.saver.save(path) and g.saver.load_game(path), "save and load")
	ok(gx.sovereign(hb) == "concord" and gx.owner(hb) == "vharr" and absf(gx.loyalty(hb) - loy) < 0.01, "sovereignty, control and loyalty survive a save")
	# peaceful claims and older saves: no record means the holder rules it
	s = gx.state()
	s.sov.erase(k)
	ok(gx.sovereign(hb) == gx.owner(hb), "a system with no sovereign on record is ruled by its holder")
	t.fresh()

## Mission influence (galaxy plan step 1): missions for a faction feed its
## treasury, missions against one wear its garrisons, both taper, neither
## can wipe a faction out, and the board says who a job helps and hurts.
func test_influence():
	var inf = g.influence
	var sim = g.gsim
	var vh: Array = sim.systems_of("vharr")
	ok(not vh.is_empty() and not sim.systems_of("concord").is_empty(), "the factions hold systems to start")
	# help: credits into the poster's treasury
	var c0 := float(g.factions.econ("concord").credits)
	var r: Dictionary = inf.push("concord", "", int(sim.systems_of("concord")[0]), 0, "Test")
	var want: float = inf.income_rate("concord") * inf.MINUTES * 60.0
	ok(float(r.cr) > 0.0 and absf(float(g.factions.econ("concord").credits) - c0 - want) < 0.5, "a mission for the Concord pays %d CR into its treasury" % int(r.cr))
	ok(inf.push("haulers", "", 0).cr == 0.0, "an organisation key alone moves no faction")
	var cc := float(g.factions.econ("concord").credits)
	inf.on_board({"faction": "concord", "org": "kma", "kind": "salvage", "tier": 0, "planet": -1}, "")
	ok(float(g.factions.econ("concord").credits) > cc, "a Concord body's board work (the old divisions) builds Concord power")
	var bodies := 0
	for i in range(80):
		var bo: Dictionary = g.economy.make_contract()
		if not bo.is_empty() and str(bo.get("org", "")) != "":
			ok(str(bo.faction) == "concord" and g.orgs.known(str(bo.org)), "board work from a Concord body is posted as Concord work")
			bodies += 1
			break
	ok(bodies == 1, "the Concord bodies still post board work")
	# hurt: garrison off the target, in the mission's system
	var s: Dictionary = g.galaxy.state()
	for si in vh:
		s.strength[str(si)] = sim.garrison_cap(int(si))
	var tgt := int(vh[vh.size() - 1])
	var s0 := float(s.strength[str(tgt)])
	r = inf.push("", "vharr", tgt, 0, "Test")
	ok(float(r.pts) > 0.0 and float(s.strength[str(tgt)]) < s0, "a mission against the Vharr takes %.1f garrison off them there" % float(r.pts))
	# taper and floor
	ok(inf.weight("vharr") < 1.0 or inf.st().recent.vharr.size() < inf.TAPER, "weight follows recent pushes")
	for k in range(60):
		inf.push("", "vharr", tgt, 4, "Test")
	ok(inf.weight("vharr") < 0.2, "sixty missions in an hour: each one counts for little (%.2f)" % inf.weight("vharr"))
	ok(float(s.strength[str(tgt)]) >= sim.garrison_cap(tgt) * inf.FLOOR - 0.01, "a garrison never goes below half its cap from missions (%d of %d)" % [int(s.strength[str(tgt)]), int(sim.garrison_cap(tgt))])
	ok(not sim.systems_of("vharr").is_empty(), "the Vharr are never wiped out")
	ok(inf.summary().begins_with("Last 20 missions") and inf.summary().contains("Vharr -"), "the Factions window line: %s" % inf.summary())
	# a sim run: working for the Concord makes it stronger than the same galaxy left alone
	t.fresh()
	_sup_run(1800)
	var cp := _power("concord")
	var vp := _power("vharr")
	t.fresh()
	var csi := int(sim.systems_of("concord")[0])
	for k in range(6):
		_sup_run(300)
		g.influence.push("concord", "vharr", csi, 2, "Test")
	ok(_power("concord") > cp * 1.02, "six Concord missions in 30 min leave the Concord stronger (%d vs %d)" % [int(_power("concord")), int(cp)])
	ok(_power("vharr") < vp and _power("vharr") > vp * 0.5, "and the Vharr a little weaker, not broken (%d vs %d)" % [int(_power("vharr")), int(vp)])
	# board missions: helps the poster, hurts the target, moves standing too
	t.fresh()
	var wi := int(g.db.systems[csi].first)
	var o := {"id": 9999, "faction": "concord", "kind": "jumpers", "tier": 1, "planet": wi, "reward": {"credits": 100.0, "items": {}, "rep": 10.0}}
	ok(inf.sway_text(o, g.reputation.rival_of(o)) == "Helps Concord · Hurts Vharr", "the card says who it helps and hurts (%s)" % inf.sway_text(o, g.reputation.rival_of(o)))
	g.economy.complete(o)
	var last: Dictionary = inf.st().log.back() if not inf.st().log.is_empty() else {}
	ok(str(last.get("help", "")) == "concord" and str(last.get("hurt", "")) == "vharr", "completing it logs a push for the Concord against the Vharr")
	# the Vharr post work once you are no longer Hostile to them
	g.S.standing["vharr"] = -60.0
	var seen := false
	for k in range(200):
		seen = seen or g.factions.contract_faction() == "vharr"
	ok(not seen, "Hostile Vharr post nothing")
	g.S.standing["vharr"] = -30.0
	for k in range(200):
		seen = seen or g.factions.contract_faction() == "vharr"
	ok(seen, "Unfriendly Vharr post work")
	var vo := {}
	for k in range(600):
		var oo: Dictionary = g.economy.make_contract()
		if str(oo.get("faction", "")) == "vharr":
			vo = oo
			break
	ok(not vo.is_empty() and str(vo.kind) in ["deliver", "salvage", "convoy"] and int(vo.tier) <= 1, "a Vharr job is a haul, salvage or convoy, Standard at most (%s)" % str(vo.get("kind", "none")))
	# the underdog pays more
	var lo := "vharr"
	var hi := "vharr"
	for d in g.factions.DEFS:
		if g.galaxy.share(d.key) < g.galaxy.share(lo):
			lo = d.key
		if g.galaxy.share(d.key) > g.galaxy.share(hi):
			hi = d.key
	ok(inf.pay_mult(lo) >= inf.pay_mult(hi) and inf.pay_mult(lo) <= 1.0 + inf.UNDERDOG + 0.001 and inf.pay_mult("haulers") == 1.0, "the faction with least galaxy pays most (x%.2f vs x%.2f)" % [inf.pay_mult(lo), inf.pay_mult(hi)])

## Conflict contracts (plan step 2): live blockades, raids, sieges and
## growing colonies post real board work; doing it moves power and can end
## the conflict.
## Plan step 3: player cargo counts as freight. A growing faction colony and
## a front short of war goods post supply runs at stations that make what
## they need. The load is a real lot you carry: it leaves the maker's stock,
## counts as on its way (so nobody orders it twice), never lands without
## you, and lands in the colony's stage or the front's stockpile when you
## dock. The stockpile lifts the front's supply until it is used up.
func _sr_maker(k: String, f: String, to: int) -> int:
	var mk = g.market
	for m in range(g.db.systems.size()):
		if m != to and mk.role(m, k) == "sell" and g.colonies._usable(f, m) and mk.hops(m, to) <= g.galaxy.LOCAL:
			return m
	return -1

func _sr_dock(si: int):
	g.travel(g.universe.station_planet(si))
	g.S.player = Vector2(0, 60)

func test_supply_runs():
	var mk = g.market
	var m = g.merchant
	var co = g.colonies
	var sr = g.sruns
	t.fresh()
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
		g.progress.open_system(si)
		mk.inv(si)
	mk._game = null
	mk._hops = []
	g.ship.st.cap = 400
	m.st().hold = {}
	m.st().jobs = []
	# a colony supply run
	var nar: int = g.db.system_by_key("narrows")
	co.survey("concord", nar, true)
	var a := _sr_maker("plating", "concord", nar)
	ok(a >= 0, "a works the Concord can use makes plating within reach of the Narrows (%s)" % g.universe.station_name(maxi(a, 0)))
	mk.inv(a).plating = mk.cap(a)
	_sr_dock(a)
	ok(m.docked() and m.here_si() == a, "docked at the maker")
	m.st().offers = {}
	var runs: Array = m.offers(a).filter(func(o): return str(o.get("sup", "")) == "col" and int(o.to) == nar)
	ok(not runs.is_empty(), "the maker posts a colony supply run to the Narrows")
	if runs.is_empty():
		return
	var run: Dictionary = runs[0]
	ok(str(run.fac) == "concord" and str(run.res) == "plating" and not m.is_econ(run) and str(run.org) == "", "posted by the Concord for plating, not by a station")
	ok("Colony supply" in m.need_text(run) and "Helps Concord" in m.need_text(run), "it names its cause: %s" % m.need_text(run))
	run.twist = ""
	run.tier = 0
	var s0: float = mk.stock(a, "plating")
	var fin0: float = co.finbound(nar, "plating")
	ok(m.accept(int(run.id)), "the run is accepted")
	var j: Dictionary = m.st().jobs[0]
	var lot: Dictionary = mk.lot(int(j.get("lot", -1)))
	ok(not lot.is_empty() and int(lot.hauler) == mk.PLAYER and int(lot.col) == nar, "the load is a freight lot in your hold, tagged for the colony")
	ok(is_equal_approx(mk.stock(a, "plating"), s0 - int(j.n)), "it leaves the maker's real stock (%.0f to %.0f)" % [s0, mk.stock(a, "plating")])
	ok(is_equal_approx(co.finbound(nar, "plating"), fin0 + int(j.n)) and mk.inbound(nar, "plating") == 0.0, "it counts as on its way to the colony, not the Narrows station")
	ok(sr.col_need(nar, "plating") < co.fneed(nar, "plating"), "so the colony orders less and the run is not posted twice")
	mk.unbind_all()
	ok(mk.claim(a, 999).get("id", -1) != int(lot.id) and int(lot.hauler) == mk.PLAYER, "no NPC hauler can claim it, even after traffic is rebuilt")
	_mk_run(3600)
	ok(not mk.lot(int(lot.id)).is_empty(), "and it never lands without you")
	var col: Dictionary = co.fcol(nar)
	var got0 := float(col.got.get("plating", 0.0))
	var want := minf(float(j.n), co.fneed(nar, "plating"))
	var cr0 := float(g.factions.econ("concord").credits)
	_sr_dock(nar)
	m.step_jobs()
	ok(m.st().jobs.is_empty() and mk.lot(int(lot.id)).is_empty(), "docking at the Narrows delivers the run")
	ok(absf(float(co.fcol(nar).got.get("plating", 0.0)) - got0 - want) < 0.01, "the plating counts toward the colony's stage (%.0f to %.0f)" % [got0, float(co.fcol(nar).got.get("plating", 0.0))])
	var lg: Array = g.influence.st().log
	ok(float(g.factions.econ("concord").credits) > cr0 and not lg.is_empty() and str(lg[-1].why) == "Colony supply" and str(lg[-1].help) == "concord", "and it helps the Concord like any contract")
	# a war supply run
	t.fresh()
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
		g.progress.open_system(si)
		mk.inv(si)
	mk._game = null
	mk._hops = []
	g.ship.st.cap = 400
	m.st().hold = {}
	m.st().jobs = []
	var front := -1
	a = -1
	for si in g.gsim.systems_of("concord"):
		a = _sr_maker("plating", "concord", int(si))
		if a >= 0:
			front = int(si)
			break
	ok(front >= 0, "a Concord system a plating works can reach (%s)" % g.db.systems[maxi(front, 0)].name)
	if front < 0:
		return
	g.gsim._supply[front] = 0.4
	ok(sr.war_need(front) > 0.0 and is_equal_approx(g.gsim.supply(front), 0.4), "a front at 40%% supply wants war goods (%.0f)" % sr.war_need(front))
	mk.inv(a).plating = mk.cap(a)
	_sr_dock(a)
	m.st().offers = {}
	runs = m.offers(a).filter(func(o): return str(o.get("sup", "")) == "war" and int(o.to) == front)
	ok(not runs.is_empty(), "the works posts a war supply run to it")
	if runs.is_empty():
		return
	run = runs[0]
	ok("War supply" in m.need_text(run) and "40%" in m.need_text(run), "it names its cause: %s" % m.need_text(run))
	run.twist = ""
	run.tier = 0
	var need0: float = sr.war_need(front)
	ok(m.accept(int(run.id)), "the run is accepted")
	j = m.st().jobs[0]
	ok(absf(sr.war_need(front) - (need0 - int(j.n))) < 0.01 or sr.war_need(front) == 0.0, "the front's need shrinks while you fly")
	_sr_dock(front)
	m.step_jobs()
	# 9.6: finishing it is help for the Concord too, which stores a little more
	var bump: float = sr.stock(front) / sr.full(front)
	ok(bump >= float(j.n) / sr.full(front) - 0.001, "the whole load goes into the front's stockpile")
	ok(m.st().jobs.is_empty() and absf(g.gsim.supply(front) - minf(1.0, 0.4 + bump)) < 0.01, "delivered, the stockpile lifts the front's supply (40%% to %d%%)" % roundi(100.0 * g.gsim.supply(front)))
	ok(g.gsim.supplied_cap(front) > g.gsim.garrison_cap(front) * (g.gsim.SUPPLY_FLOOR + (1.0 - g.gsim.SUPPLY_FLOOR) * 0.4), "so its supplied garrison cap rises")
	sr.step(sr.STOCK_T * minf(bump, 1.0) * 0.5)
	ok(sr.stock(front) > 0.0 and g.gsim.supply(front) < minf(1.0, 0.4 + bump), "the garrison uses the stockpile up")
	sr.step(sr.STOCK_T)
	ok(sr.stock(front) == 0.0 and is_equal_approx(g.gsim.supply(front), 0.4), "until it is gone")
	sr.receive({"to": front, "war": "concord"}, 20.0)
	g.galaxy.state().owner[str(front)] = "vharr"
	ok(sr.stock(front) == 0.0, "a stockpile is no use to a new holder")
	g.galaxy.state().owner[str(front)] = "concord"
	# a run lost with your ship loses its lot
	g.gsim._supply[front] = 0.4
	sr.st().stock = {}
	_sr_dock(a)
	m.st().offers = {}
	runs = m.offers(a).filter(func(o): return str(o.get("sup", "")) == "war")
	if not runs.is_empty():
		runs[0].twist = ""
		runs[0].tier = 0
		m.accept(int(runs[0].id))
		var lid := int(m.st().jobs[0].lot)
		var lost0 := float(mk.st().lost.get("plating", 0.0))
		g.bus.emit_event("ship_destroyed", {"who": "player"})
		ok(m.st().jobs.is_empty() and mk.lot(lid).is_empty() and float(mk.st().lost.get("plating", 0.0)) > lost0, "a load lost with your ship is lost to the economy")

func test_conflict_jobs():
	var cf = g.conflicts
	var cj = g.cjobs
	t.fresh()
	var s: Dictionary = g.galaxy.state()
	var nar: int = g.db.system_by_key("narrows")
	var vg: int = g.db.system_by_key("vharr_gate")
	var hb: int = g.db.system_by_key("highbank")
	var nv: Dictionary = g.routes.between(nar, vg)
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
	g.S.current = g.universe.station_planet(nar)    # conflict work is posted close by (galaxy.LOCAL)
	g.S.standing["vharr"] = -30.0      # Unfriendly: the Swarm deals with you
	var c: Dictionary = g.S.contracts
	c.offers = []
	cj.sync()
	ok(c.offers.filter(func(o): return o.has("cid") or o.has("csi")).is_empty(), "no conflicts, no conflict contracts")
	# a blockade posts a break and a run for the side it cuts off
	var e: Dictionary = cf.blockade("concord", "vharr", str(nv.id), nar)
	_cf_run(cf.BLOCK_WARN + 4.0)
	cj.sync()
	var mine: Array = c.offers.filter(func(o): return int(o.get("cid", -1)) == int(e.id))
	var roles := {}
	for o in mine:
		roles[str(o.role)] = o
	ok(roles.has("break") and roles.has("run"), "a Concord blockade posts a break and a blockade run (%s)" % ", ".join(roles.keys()))
	var br: Dictionary = roles.get("break", {})
	ok(str(br.get("faction", "")) == "vharr" and str(br.get("foe", "")) == "concord" and int(br.get("tier", 9)) <= 1, "posted by the cut-off Vharr against the Concord, Standard at most")
	ok(g.db.system_of(int(br.get("planet", -1))) == nar and str(roles.get("run", {}).get("kind", "")) == "blockade" and g.db.system_of(int(roles.get("run", {}).get("planet", -1))) == vg,
		"the break is fought where the blockade stands, the run lands on the cut-off end")
	ok(g.economy.board_count() == 0 and "war" in str(br.get("why", "")) and str(br.get("cname", "")) == "Break the blockade", "it rides on top of the ordinary board and names its cause: %s" % str(br.get("why", "")))
	ok(g.reputation.rival_of(br) == "concord" and g.influence.sway_text(br, g.reputation.rival_of(br)).begins_with("Helps Vharr · Hurts Concord"), "its card: %s" % g.influence.sway_text(br, g.reputation.rival_of(br)))
	var n0: int = c.offers.size()
	cj.sync()
	ok(c.offers.size() == n0, "each job is posted once")
	ok(g.economy.accept(int(br.id)), "the break can be taken")
	g.economy.complete(br)
	ok(str(e.phase) == "over" and g.routes.status(nv) == "open" and "hired" in str(e.end), "doing it lifts the blockade at once (%s)" % str(e.end))
	var last: Dictionary = g.influence.st().log.back() if not g.influence.st().log.is_empty() else {}
	ok(str(last.get("help", "")) == "vharr" and str(last.get("hurt", "")) == "concord", "and pushes power for the Vharr against the Concord")
	cj.sync()
	ok(c.offers.filter(func(o): return int(o.get("cid", -1)) == int(e.id)).is_empty(), "the run leaves the board once its blockade is over")
	# a pirate raid posts a hunt for the raided side; doing it ends the raid
	c.offers = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var pe: Dictionary = cf.plan_pirates(rng)
	var pr: Dictionary = g.routes.of(str(pe.get("route", "")))
	if not pr.is_empty():
		s.owner[str(g.routes.other_end(pr, int(pe.si)))] = "concord"    # the freight lands in Concord space
	cj.sync()
	var hunt := {}
	for o in c.offers:
		if int(o.get("cid", -1)) == int(pe.get("id", -2)) and str(o.role) == "hunt":
			hunt = o
	if cf.relevant(pe):
		ok(not hunt.is_empty() and g.reputation.rival_of(hunt) == "" and g.cjobs.ship_fac(hunt, "vharr") == "rust", "Gallows Rock pirates raiding nearby post a hunt (%s)" % str(hunt.get("text", "none")))
		if not hunt.is_empty():
			g.economy.accept(int(hunt.id))
			g.economy.complete(hunt)
			ok(str(pe.phase) == "over" and not g.market.raided(str(pe.route)), "hunting them ends the raid")
	# a siege posts defend and attack work; defending hits the attacking fleet
	c.offers = []
	s.owner[str(nar)] = "vharr"
	s.sov[str(nar)] = "vharr"
	s.strength[str(nar)] = 200.0
	s.contested[str(nar)] = {"att": "concord", "def": "vharr", "s": 300.0, "from": hb, "t": 0.0}
	_cf_run(2.0)
	s.contested[str(nar)].s = 300.0
	cj.sync()
	roles = {}
	for o in c.offers:
		if o.has("cid"):
			roles[str(o.role)] = o
	ok(roles.has("defend") and roles.has("attack"), "a siege of the Narrows posts defend and attack work (%s)" % ", ".join(roles.keys()))
	ok(str(roles.get("attack", {}).get("faction", "")) == "concord" and str(roles.get("defend", {}).get("faction", "")) == "vharr", "each side posts its own")
	var df: Dictionary = roles.get("defend", {})
	if not df.is_empty():
		g.economy.accept(int(df.id))
		var a0 := float(s.contested[str(nar)].s)
		var g0: float = g.gsim.total_strength("concord")
		g.economy.complete(df)
		ok(float(s.contested[str(nar)].s) < a0 and float(s.contested[str(nar)].s) >= a0 * 0.5 and absf(g.gsim.total_strength("concord") - g0) < 0.01,
			"defending takes %.1f off the attacking fleet, not the Concord's garrisons" % (a0 - float(s.contested[str(nar)].s)))
	# a growing colony posts a guarded supply convoy
	c.offers = []
	s.contested.erase(str(nar))
	var free := -1
	for si in range(g.db.systems.size()):
		if str(s.owner.get(str(si), "")) == "" and cj.near(si) and not g.galaxy.protected(si):
			free = si
			break
	if free >= 0:
		g.galaxy.state().erase("fcol")
		var col: Dictionary = g.colonies.survey("concord", free, true)
		cj.sync()
		var gd: Array = c.offers.filter(func(o): return str(o.get("role", "")) == "guard")
		ok(not col.is_empty() and not gd.is_empty() and str(gd[0].kind) == "convoy" and int(gd[0].csi) == free, "a Concord survey at %s posts a colony escort" % cf.sname(free))
	# cargo runs: the blockade twist needs a real blockade or siege
	ok(not g.merchant.real_blockade(hb), "no invented blockades on cargo runs")
	var tw := 0
	for k in range(200):
		if str(g.merchant.make_offer(hb, vg).get("twist", "")) == "blockade":
			tw += 1
	ok(tw == 0, "a run to a quiet system never gets the blockade twist")

## Loyalty and envoy jobs (plan step 4): an occupied system posts
## resistance and pacification work that moves its loyalty; faction pairs
## post envoy and proof work that moves their tension.
## Plan step 5 "show the why": systems that changed hands partly because of
## you, a countdown before an occupied system's law changes, the reason on
## every conflict warning, and why a station is short of a good.
func test_show_why():
	t.fresh()
	var inf = g.influence
	var sim = g.gsim
	var s: Dictionary = g.galaxy.state()
	var cr: int = g.db.system_by_key("crossroads")
	var k := str(cr)
	_sov_settle(cr)
	# a battle you did nothing in is not your doing
	_sov_conquer(cr, "vharr")
	ok(inf.st().flips.is_empty(), "a system taken without you is not on your list")
	_sov_conquer(cr, "concord")
	_sov_settle(cr)
	# work against its holder there, then it falls: partly your doing
	inf.touch(cr, "vharr", "concord", "Sabotage run")
	_sov_conquer(cr, "vharr")
	ok(inf.st().flips.size() == 1 and str(inf.st().flips[0].kind) == "taken", "a system taken after your work there is recorded")
	var line: String = inf.flips(5)[0] if not inf.flips(5).is_empty() else ""
	ok("Crossroads" in line and "Sabotage run" in line and "Vharr" in line, "the Factions window names it and how: %s" % line)
	# the law countdown
	var eta: float = sim.law_eta(cr)
	ok(eta > 3000.0 and eta <= sim.SOV_HOLD + 1.0, "under occupation the law changes in about an hour (%d min)" % int(eta / 60.0))
	ok("law in about" in g.ui.w_galaxy.sovereign_text(cr), "the map panel says when: %s" % g.ui.w_galaxy.sovereign_text(cr))
	s.contested[k] = {"att": "concord", "def": "vharr", "s": 10.0, "from": 0, "t": 0.0}
	ok(sim.law_eta(cr) == -2.0 and "clock stopped" in g.ui.w_galaxy.sovereign_text(cr), "the clock stops while the legal owner fights for it")
	s.contested.erase(k)
	ok(sim.law_eta(g.db.system_by_key("highbank")) == -1.0, "an unoccupied system has no law clock")
	inf.touch(cr, "vharr", "concord", "Patrol")
	var mins := 0
	var warned_at := -1.0
	while g.galaxy.sovereign(cr) == "concord" and mins < 120:
		sim.sovereignty(60.0, true)
		if warned_at < 0.0 and sim._law_warned().has(k):
			warned_at = sim.law_eta(cr)
		mins += 1
	ok(warned_at >= 0.0 and warned_at <= sim.LAW_WARN, "the handover is announced about %d min ahead (%.0f s)" % [int(sim.LAW_WARN / 60.0), warned_at])
	ok(g.galaxy.sovereign(cr) == "vharr" and not sim._law_warned().has(k), "then the law changes and the warning clears")
	ok(str(inf.st().flips.back().kind) == "law" and "Patrol" in inf.flips(1)[0], "a law handover after your pacification work is yours too: %s" % inf.flips(1)[0])
	# conflict warnings say why
	t.fresh()
	var cf = g.conflicts
	g.diplomacy.rel("concord", "vharr").state = "war"
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var e: Dictionary = cf.plan_blockade("concord", rng)
	ok(not e.is_empty() and "at war" in cf.reason(e), "a blockade gives its reason: %s" % (cf.reason(e) if not e.is_empty() else "none"))
	var pl: Array = cf.panel_lines(g.db.system_by_key("narrows"))
	ok(not pl.is_empty() and "at war" in str(pl[0]), "and so does the map panel: %s" % str(pl))
	# why a station is short
	t.fresh()
	var mk = g.market
	var buyer := -1
	var good := ""
	for si in range(g.db.systems.size()):
		for gk in g.merchant.GOODS:
			if mk.role(si, str(gk)) == "buy" and buyer < 0:
				buyer = si
				good = str(gk)
	ok(buyer >= 0, "some station buys a good")
	if buyer >= 0:
		ok(mk.cause(buyer, good) == "", "a stocked station needs no reason")
		mk.inv(buyer)[good] = 0.0
		var shut: Array = []
		for r in g.routes.all():
			if int(r.ia) == buyer or int(r.ib) == buyer:
				g.routes.blockade(str(r.id), 600.0, "vharr")
				shut.append(str(r.id))
		var why: String = mk.cause(buyer, good)
		ok("blockade" in why, "an empty store behind a blockade says so: %s" % why)
		ok("Why:" in mk.need_text(buyer, good), "and so does a cargo run to it: %s" % mk.need_text(buyer, good))
		for id in shut:
			g.routes.lift(id)
	var maker := -1
	var mg := ""
	for si in range(g.db.systems.size()):
		for gk in g.merchant.GOODS:
			if mk.role(si, str(gk)) == "sell" and maker < 0:
				maker = si
				mg = str(gk)
	if maker >= 0:
		mk.disrupt(maker, 60.0)
		ok("works stopped" in mk.cause(maker, mg), "a maker whose works are down says so: %s" % mk.cause(maker, mg))
		mk.restore(maker)

## Tasks 10.1 and 10.2: news built from what the sim really did, reaching
## you after a delay that grows with distance, never naming a place you have
## not found; the big events also go into a history log that stays small.
func _news_wait(secs: float):
	var c: Dictionary = g.conflicts.st()
	c.t = float(c.t) + secs

func test_news():
	t.fresh()
	var nw = g.news
	var here: int = g.db.system_of(int(g.S.current))
	ok(nw.feed().is_empty() and nw.history().is_empty(), "a new game has no news yet")
	# delay grows with distance
	var e: Dictionary = nw.report("economy", "Test story here", [here])
	ok(not nw.visible(e), "a story from your own system is not here at once")
	_news_wait(nw.BASE + 1.0)
	ok(nw.visible(e), "it arrives in about %d s" % int(nw.BASE))
	var far := -1
	var unknown := -1
	for si in range(g.db.systems.size()):
		if g.galaxy.known(si) >= 1 and nw.jumps(si) >= 3 and far < 0:
			far = si
		if g.galaxy.known(si) == 0 and unknown < 0:
			unknown = si
	ok(far >= 0 and unknown >= 0, "the start has far known systems and unknown ones")
	var ef: Dictionary = nw.report("economy", "Far story", [far])
	ok(float(ef.due) - float(ef.t) >= nw.BASE + 3.0 * nw.PER_JUMP, "a story %d jumps away takes %d s" % [nw.jumps(far), int(float(ef.due) - float(ef.t))])
	# never reveals unknown places
	var eu: Dictionary = nw.report("economy", "Secret story", [unknown])
	_news_wait(3600.0)
	ok(nw.visible(ef) and not nw.visible(eu), "a story from a place you have not found stays out of the feed")
	g.galaxy.reveal(unknown, 1, "test")
	ok(nw.visible(eu), "and turns up once you find it")
	# outlets
	var vh: int = g.db.system_by_key("vharr_hive")
	if vh >= 0:
		ok(nw.outlet(vh)[0] == "Swarm intercepts" and not bool(nw.outlet(vh)[1]), "Swarm news comes from intercepts, unconfirmed")
	ok(bool(nw.outlet(g.db.system_by_key("concord_prime"))[1]), "Concord news is confirmed: %s" % nw.outlet(g.db.system_by_key("concord_prime"))[0])
	ok(nw.unread() >= 2, "new stories are counted unread (%d)" % nw.unread())
	nw.mark_read()
	ok(nw.unread() == 0, "opening the news reads them")
	# real events: diplomacy, a blockade, a conquest
	t.fresh()
	nw = g.news
	g.galaxy.state().rel_t = float(g.galaxy.state().get("rel_t", 0.0))
	g.diplomacy._rel_change("concord", "vharr", g.diplomacy.rel("concord", "vharr"), "ceasefire", "Test truce.", true)
	g.diplomacy._rel_change("concord", "vharr", g.diplomacy.rel("concord", "vharr"), "war", "Test war.", true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	g.conflicts.plan_blockade("concord", rng, true)
	var cr: int = g.db.system_by_key("crossroads")
	_sov_settle(cr)
	_sov_conquer(cr, "vharr")
	_news_wait(3600.0)
	for x in nw.st().items:
		for si in x.sis:
			g.galaxy.reveal(int(si), 1, "test")
	var kinds := {}
	for x in nw.feed():
		kinds[str(x.kind)] = true
	ok(kinds.has("diplomacy") and kinds.has("blockade") and kinds.has("territory"), "a war, a blockade and a conquest are all in the news: %s" % str(kinds.keys()))
	var hk := {}
	for x in nw.history():
		hk[str(x.kind)] = true
	ok(hk.has("diplomacy") and hk.has("territory") and not hk.has("blockade"), "the war and the conquest go into history, the announcement does not: %s" % str(hk.keys()))
	# your own discoveries are instant
	var first := -1
	for si in range(1, g.db.systems.size()):
		if not g.galaxy.state().get("visited", {}).has(str(si)):
			first = si
			break
	g.galaxy.arrive(first)
	ok(not nw.history().is_empty() and str(nw.history()[0].kind) == "discovery" and str(nw.history()[0].src) == nw.MINE, "a first visit is in your history at once: %s" % str(nw.history()[0].text))
	# history stays small
	for i in range(nw.HIST_MAX + 5):
		nw.report("territory", "Filler %d" % i, [], {"hist": true, "mine": true})
	ok(nw.st().hist.size() <= nw.HIST_MAX and nw.eras().size() == 1, "past %d entries the oldest fold into an era line" % nw.HIST_MAX)
	ok("changes of hands" in nw.era_text(nw.eras()[0]), "an era line counts what happened: %s" % nw.era_text(nw.eras()[0]))
	# real shortages make market news
	t.fresh()
	nw = g.news
	var mk = g.market
	var buyer := -1
	var good := ""
	for si in range(g.db.systems.size()):
		for gk in g.merchant.GOODS:
			if mk.role(si, str(gk)) == "buy" and buyer < 0:
				buyer = si
				good = str(gk)
	mk.inv(buyer)[good] = 0.0
	var shut: Array = []
	for r in g.routes.all():
		if int(r.ia) == buyer or int(r.ib) == buyer:
			g.routes.blockade(str(r.id), 600.0, "vharr")
			shut.append(str(r.id))
	nw.scan(nw.SCAN_T)
	var shorts: Array = (nw.st().items as Array).filter(func(x): return str(x.kind) == "economy" and str(g.db.systems[buyer].name) in str(x.text))
	ok(shorts.size() == 1, "an empty store behind a blockade is market news: %s" % (str(shorts[0].text) if not shorts.is_empty() else "none"))
	nw.scan(nw.SCAN_T)
	ok((nw.st().items as Array).filter(func(x): return str(x.kind) == "economy" and str(g.db.systems[buyer].name) in str(x.text)).size() == 1, "and is not repeated every scan")
	for id in shut:
		g.routes.lift(id)
	# the page builds
	var body := VBoxContainer.new()
	g.ui.apps.build_news(body)
	ok(body.get_child_count() > 3, "the News page builds")
	body.free()

## Task 10.3: named characters live in the save and act through the sim:
## leaders and admirals stand behind the news, an admiral who loses too many
## systems is replaced, independent leaders go into exile, fixers lie low,
## brokers pay regulars more, and two rivals compete with you for real.
## Task 10.4: the sim's own events call up traffic with a purpose: war
## patrols where a faction fights or holds, refugees leaving a battle or a
## resented occupation for a safe station, salvagers on a battle's wrecks
## afterwards, and every one goes home when its reason ends.
func test_purpose_traffic():
	t.fresh()
	var tf = g.traffic
	tf.build()
	var pu = tf.purpose
	var s: Dictionary = g.gsim.gs()
	# a lawful, unprotected system with a station, taken and held by the Clans
	var si: int = g.db.system_by_key("crossroads")
	s.owner[str(si)] = "rust"
	ok(si >= 0, "a held frontier system with a station to test in")
	if si < 0:
		return
	var own: String = g.galaxy.owner(si)
	var foe: String = "vharr" if own != "vharr" else "concord"
	ok(pu.wants(si).is_empty(), "a quiet system calls up no extra traffic")
	s.contested[str(si)] = {"att": foe, "def": own, "s": 50.0, "from": -1, "t": 0.0}
	var w: Dictionary = pu.wants(si)
	ok(w.has("patrol") and str(w.patrol.fac) == own, "a battle calls up the holder's war patrols (%s)" % str(w.get("patrol", {})))
	ok(w.has("refugee") and int(w.refugee.n) == 2, "and sends refugees running")
	ok(not w.has("salvager"), "no salvagers while the shooting lasts")
	pu.track_battles()
	pu.sync()
	var by_role := func(r: String) -> Array:
		return tf.agents.filter(func(a): return not a.has("lead") and str(a.get("ev", "")) == "%d:%s" % [si, r] and not a.get("retire", false))
	var pats: Array = by_role.call("patrol")
	ok(pats.size() == int(w.patrol.n) and pats.all(func(a): return not (a.wings as Array).is_empty()), "the patrols fly in pairs (%d)" % pats.size())
	ok(pats.all(func(a): return str(a.model).begins_with("vx_" + own) or str(a.model) in tf.POOL.patrol), "in %s hulls" % own)
	var refs: Array = by_role.call("refugee")
	ok(refs.size() == 2, "two refugee ships leave")
	# a refugee flies one way to a safe station and settles there
	var r: Dictionary = refs[0]
	tf.plan(r)
	var to := -1
	for lg in r.plan:
		if str(lg.k) == "jump":
			to = int(lg.to)
	var last: Dictionary = r.plan[r.plan.size() - 1]
	ok(to >= 0 and g.db.system_of(to) != si and pu.safe(g.db.system_of(to)), "refugees head for a safe station (%s)" % tf.station_label(to))
	ok(bool(last.get("settle", false)) and int(r.cargo.get("Refugees", 0)) > 0, "one way, with people aboard")
	ok(str(r.task).contains("Fleeing"), "and say why: %s" % str(r.task))
	ok(pu.summary(si).contains("war patrol"), "the map panel lists the traffic: %s" % pu.summary(si))
	# the battle ends: salvagers come for the wrecks, refugees stop
	s.contested.erase(str(si))
	pu.track_battles()
	w = pu.wants(si)
	ok(w.has("salvager") and not w.has("refugee") and not w.has("patrol"), "after the battle, salvagers work the wrecks (%s)" % str(w.keys()))
	pu.sync()
	ok(by_role.call("patrol").is_empty() and by_role.call("salvager").size() == int(w.salvager.n), "patrols stand down and salvage crews fly")
	var sv: Dictionary = by_role.call("salvager")[0]
	tf.load_cargo(sv, "salvage")
	ok(not (sv.items as Dictionary).is_empty() and tf.RAID_ROLES.has("salvager"), "salvage crews carry what they strip, and can be raided")
	# run it on: refugees settle, crews go home, nothing is left over
	var dsi: int = g.db.system_of(to)
	for _i in range(3200):
		tf.step(0.5)
		g.time += 0.5
	ok(int(pu.hosted.get(dsi, 0)) > 0, "refugees settled at %s (%d)" % [tf.station_label(to), int(pu.hosted.get(dsi, 0))])
	ok(tf.agents.filter(func(a): return a.has("ev") and not a.has("lead")).is_empty(), "once the wrecks are stripped every purpose ship has gone home")
	# a resented occupation: occupier patrols, a trickle of refugees
	s.sov[str(si)] = foe
	s.loyalty[str(si)] = 30.0
	w = pu.wants(si)
	ok(g.galaxy.occupied(si) and w.has("patrol") and str(w.patrol.why).contains("occupation") and int(w.get("refugee", {}).get("n", 0)) == 1, "an occupation the people resent: patrols and a trickle of refugees")
	s.loyalty[str(si)] = 90.0
	ok(not pu.wants(si).has("refugee"), "a content people stay put")
	s.sov.erase(str(si))
	s.loyalty.erase(str(si))
	# protected home regions shrug off border clashes
	for i in range(g.db.systems.size()):
		if g.galaxy.protected(i) and tf.station_in(i) >= 0:
			s.contested[str(i)] = {"att": "vharr", "def": g.galaxy.owner(i), "s": 50.0, "from": -1, "t": 0.0}
			ok(not pu.wants(i).has("refugee"), "nobody flees a border clash at a protected home")
			s.contested.erase(str(i))
			break

func test_people():
	t.fresh()
	var pp = g.people
	var nw = g.news
	ok(pp.keys().size() >= 25 and pp.keys().size() <= 40, "about thirty named people (%d)" % pp.keys().size())
	for c in g.db.data.CONTACTS:
		ok(pp.of_contact(str(c)) != "", "smuggler contact %s is a person" % c)
	for b in g.brokers.BROKERS:
		ok(pp.of_broker(str(b)) != "", "the %s desk has a broker" % g.brokers.name_of(str(b)))
	for f in pp.HEADS:
		ok(pp.head_of(f) != "" and pp.admiral_of(f) != "", "%s has a leader and an admiral" % f)
	# leaders stand behind the news
	var e: Dictionary = nw.report("diplomacy", "Concord and Rustbanner: war. Test.", [], {"hist": true, "fac": "concord"})
	ok(str(e.get("who", "")) == "marchetti" and str(pp.last_deed("marchetti").text) == str(e.text), "a treaty story names the Chancellor and goes on her record")
	var pr: Dictionary = nw.report("raid", "Pirates raid a route", [], {"fac": "pirates"})
	ok(str(pr.get("who", "")) == "lamplighter", "pirate raids are the Lamplighter's doing")
	# an admiral who loses three systems in an hour is replaced
	var cr: int = g.db.system_by_key("crossroads")
	var holt: String = pp.name_of("holt")
	for i in range(pp.OUST_LOSSES):
		_sov_settle(cr)
		_sov_conquer(cr, "vharr")
	var terr: Array = (nw.st().items as Array).filter(func(x): return str(x.kind) == "territory" and x.has("who"))
	ok(not terr.is_empty() and str(terr[0].who) == g.people.admiral_of("vharr"), "a conquest names the winning admiral: %s" % (str(terr[0].get("who_name", "")) if not terr.is_empty() else "none"))
	ok(pp.name_of("holt") != holt and (pp.rec("holt").past as Array).has(holt), "after %d lost systems %s is replaced by %s" % [pp.OUST_LOSSES, holt, pp.name_of("holt")])
	var ousted: Array = (nw.st().hist as Array).filter(func(x): return str(x.kind) == "people" and holt in str(x.text))
	ok(ousted.size() == 1, "the change of command is in the history log: %s" % (str(ousted[0].text) if not ousted.is_empty() else "none"))
	# fixers lie low while their home is occupied
	var morrow: String = pp.of_contact("morrow")
	ok(pp.status(morrow) == "lying low" and g.smuggling.runs_for(cr).is_empty(), "with Crossroads occupied, %s posts no runs" % pp.name_of(morrow))
	_sov_settle(cr)
	ok(pp.status(morrow) == "active", "and is back once it is free")
	# independent leaders go into exile
	var hv: int = g.db.system_by_key("haven")
	var s: Dictionary = g.galaxy.state()
	var was := str(s.owner.get(str(hv), ""))
	pp.seats()
	s.owner[str(hv)] = "vharr"
	pp.seats()
	ok(pp.status("abara") == "exiled" and "In exile" in pp.status_text("abara"), "the Speaker flees Haven when the Vharr take it: %s" % pp.status_text("abara"))
	s.owner[str(hv)] = was
	pp.seats()
	ok(pp.status("abara") == "active", "and comes back when it is free")
	# you meet people by docking at their station
	ok(not pp.met("ash") and not pp.known("ash", {}) and pp.known("marchetti", {}), "a broker is unknown until met; the Chancellor is a public figure")
	var met: Array = pp.meet(cr)
	ok(met.has("ash") and met.has("marr") and pp.known("ash", {}), "docking at Crossroads you meet %s" % ", ".join(met.map(func(k): return pp.name_of(k))))
	g.comms.said.clear()
	ok(pp.meet(pp.home_si("ilith")).has("ilith") and g.comms.said.size() >= pp.def("ilith").hello.size() and "six billion mouths" in str(g.comms.said), "a Vharr trader speaks to you the first time you dock")
	pp.rec("ash").name = "An old name"
	ok(pp.name_of("ash") == str(pp.def("ash").name), "an old save shows today's name for somebody who still holds the seat")
	pp.rec("ash").name = str(pp.def("ash").name)
	# brokers pay regulars more
	ok(is_equal_approx(pp.broker_mult("crossroads"), 1.0), "a new face gets the plain price")
	for i in range(pp.BROKER_STEP):
		pp.on_sale("crossroads")
	ok(is_equal_approx(pp.broker_mult("crossroads"), 1.0 + pp.BROKER_BONUS), "after %d sales the broker pays %d%% more" % [pp.BROKER_STEP, int(pp.BROKER_BONUS * 100.0)])
	# the rival hunter takes an outlaw you left too long
	var ros: Array = g.outlaws.roster()
	ok(ros.size() >= 2, "there are outlaws to hunt")
	var o: Dictionary = ros[0]
	o.since = float(g.S.play_time) - pp.HUNT_AGE - 10.0
	o.hunted = true
	ok(pp.mark() == int(o.id), "Ysolde Marr goes after the outlaw free longest")
	var lead: float = float(pp.st().hunt.at) - float(g.S.play_time)
	ok(lead >= pp.HUNT_WARN.x and lead <= pp.HUNT_WARN.y, "her lead time falls in the varied range")
	g.S.play_time = float(g.S.play_time) + pp.HUNT_WARN.y + 1.0
	pp._hunt(0.0)
	ok(g.outlaws.get_outlaw(int(o.id)).is_empty() and int(pp.st().score.marr) == 1, "after the warning she brings them in, ahead of you")
	ok(str((g.outlaws.st().taken as Array).back().get("by", "")) == pp.name_of("marr"), "the wanted list says who took them")
	var o2: Dictionary = g.outlaws.roster()[0]
	o2.since = float(g.S.play_time) - pp.HUNT_AGE - 10.0
	ok(pp.mark() == int(o2.id), "she marks the next one")
	g.outlaws.taken(o2, false)
	ok(int(pp.st().score.you) == 1 and int(pp.st().hunt.id) == -1, "bring one in first and the rivalry swings your way: %s" % pp.rapport_text("marr"))
	# the rival trader fills a real shortage with a real lot
	var lot: Dictionary = pp.trade_run()
	if lot.is_empty():
		var here: int = g.db.system_of(int(g.S.current))
		for si in range(g.db.systems.size()):
			for gk in g.merchant.GOODS:
				if g.market.role(si, str(gk)) == "buy" and g.galaxy.route(here, si, false).size() in [2, 3]:
					g.market.inv(si)[str(gk)] = 0.0
		lot = pp.trade_run()
	ok(not lot.is_empty() and str(lot.get("rival", "")) == "haddon" and g.market.inbound(int(lot.to), str(lot.k)) >= float(lot.n), "Haddon Freight ships %s units to a shortage as a real lot" % (str(lot.get("n", 0))))
	# cards say who a faction job is for
	ok(pp.giver({"faction": "concord", "kind": "defend"}) == pp.name_of("holt") and pp.giver({"faction": "rust", "kind": "deliver"}) == pp.name_of("vosk"), "faction work names who it is for")
	ok(pp.giver({"faction": "", "kind": "deliver"}) == "", "and nobody for independent work")
	# the page builds
	var body := VBoxContainer.new()
	g.ui.apps.build_people(body)
	ok(body.get_child_count() > 6, "the People page builds")
	body.free()

func test_loyalty_jobs():
	var cj = g.cjobs
	t.fresh()
	var s: Dictionary = g.galaxy.state()
	var nar: int = g.db.system_by_key("narrows")
	var hb: int = g.db.system_by_key("highbank")
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
	g.S.current = g.universe.station_planet(hb)
	g.S.standing["vharr"] = -30.0
	var c: Dictionary = g.S.contracts
	c.offers = []
	# the Vharr hold the Narrows, Concord by law
	s.owner[str(nar)] = "vharr"
	s.sov[str(nar)] = "concord"
	s.loyalty[str(nar)] = 50.0
	s.strength[str(nar)] = 100.0
	s.contested.erase(str(nar))
	ok(g.galaxy.occupied(nar), "the Narrows is occupied")
	cj.sync()
	var roles := {}
	for o in c.offers:
		if int(o.get("lsi", -1)) == nar:
			roles[str(o.role)] = o
	ok(roles.has("sabotage") and roles.has("smuggle") and roles.has("patrol") and roles.has("aid"), "an occupation posts resistance and pacification work (%s)" % ", ".join(roles.keys()))
	var sb: Dictionary = roles.get("sabotage", {})
	var pt: Dictionary = roles.get("patrol", {})
	ok(str(sb.get("faction", "")) == "concord" and str(sb.get("foe", "")) == "vharr" and str(pt.get("faction", "")) == "vharr" and str(pt.get("foe", "")) == "concord", "resistance from the legal owner, pacification from the occupier")
	var card: String = g.influence.sway_text(sb, g.reputation.rival_of(sb))
	ok("loyalty up" in card and "50%" in str(sb.get("why", "")), "the card says what it moves: %s / %s" % [card, str(sb.get("why", ""))])
	var n0: int = c.offers.size()
	cj.sync()
	ok(c.offers.size() == n0, "each is posted once while it stands")
	if not sb.is_empty():
		g.economy.accept(int(sb.id))
		g.economy.complete(sb)
		ok(g.galaxy.loyalty(nar) > 50.0 and g.galaxy.loyalty(nar) <= 50.0 + cj.LOYAL_PUSH * 2.0, "resistance raises loyalty to the Concord (%.1f)" % g.galaxy.loyalty(nar))
	var l1: float = g.galaxy.loyalty(nar)
	if not pt.is_empty():
		g.economy.accept(int(pt.id))
		g.economy.complete(pt)
		ok(g.galaxy.loyalty(nar) < l1, "pacification wears it down (%.1f)" % g.galaxy.loyalty(nar))
	# pacification at the end of loyalty hands the system over on the next sim step
	s.loyalty[str(nar)] = 2.0
	cj.sync()
	var aid := {}
	for o in c.offers:
		if str(o.get("role", "")) == "aid" and int(o.get("lsi", -1)) == nar:
			aid = o
	if not aid.is_empty():
		g.economy.accept(int(aid.id))
		g.economy.complete(aid)
		g.gsim.sovereignty(1.0)
		ok(g.galaxy.sovereign(nar) == "vharr", "pacified to nothing, the Narrows becomes Vharr space")
		cj.sync()
		ok(c.offers.filter(func(o): return int(o.get("lsi", -1)) == nar).is_empty(), "occupation work leaves the board once the law changes")
	# relations: envoy work lowers tension, proof raises it
	g.S.current = g.universe.station_planet(g.db.system_by_key("concord_prime"))   # two jumps from Clan Hold
	c.offers = []
	cj.st().posted = {}
	var r: Dictionary = g.diplomacy.rel("concord", "rust")
	r.tension = 50.0
	cj.sync()
	var env := {}
	var prf := {}
	for o in c.offers:
		if str(o.get("ra", "")) + str(o.get("rb", "")) == "concordrust":
			if str(o.role) == "envoy":
				env = o
			elif str(o.role) == "proof":
				prf = o
	ok(not env.is_empty() and not prf.is_empty(), "the uneasy peace posts an envoy and a proof job")
	if not env.is_empty():
		ok(g.reputation.rival_of(env) == "" and "tension down" in g.influence.sway_text(env, ""), "the envoy hurts nobody: %s" % g.influence.sway_text(env, ""))
		g.economy.accept(int(env.id))
		g.economy.complete(env)
		ok(float(r.tension) < 50.0, "escorting the envoy lowers tension (%.1f)" % float(r.tension))
	var t1 := float(r.tension)
	if not prf.is_empty():
		g.economy.accept(int(prf.id))
		g.economy.complete(prf)
		ok(float(r.tension) > t1 and str(prf.get("foe", "")) == g.conflicts.PIRATES, "carrying proof raises it (%.1f), with pirates after you, not the other side" % float(r.tension))
	# a war: an envoy adds weariness too
	c.offers = []
	cj.st().posted = {}
	var rv: Dictionary = g.diplomacy.rel("concord", "vharr")
	rv.state = "war"
	rv.weary = 10.0
	cj.sync()
	var we: Array = c.offers.filter(func(o): return str(o.get("role", "")) == "envoy" and str(o.get("ra", "")) == "concord" and str(o.get("rb", "")) == "vharr")
	ok(not we.is_empty(), "a war posts an envoy (%d offers)" % c.offers.size())
	if not we.is_empty():
		g.economy.accept(int(we[0].id))
		g.economy.complete(we[0])
		ok(float(rv.weary) > 10.0, "a war envoy brings a ceasefire nearer (weariness %.1f)" % float(rv.weary))
	ok(c.offers.filter(func(o): return str(o.get("role", "")) == "proof" and str(o.get("rb", "")) == "vharr").is_empty(), "no proof jobs for a war already on")

## Garrison plus what its treasury could buy.
# ------------------------------------------------ anti-snowball soak (9.6)

const SOAK_H := 50.0
const SOAK_DT := 20.0         # strategy step (s); the economy steps every minute
const SOAK_ACT := 360.0       # the loyalist finishes a job every 6 min (10 an hour, past the taper)

## The rival a loyalist works against: whoever f is at war with, else the
## strongest other faction.
func _soak_rival(f: String) -> String:
	var best := ""
	var bp := -1.0
	for o in g.gsim.PERSONA:
		if o == f:
			continue
		var p := _power(o) + (1e6 if g.gsim.at_war(f, o) else 0.0)
		if p > bp:
			bp = p
			best = o
	return best

## A conflict job for f: go to each live conflict f is part of (and its
## growing colony) and do the first job f posts there.
func _soak_conflict(f: String) -> bool:
	var places: Array = []
	for e in g.conflicts.active():
		if str(e.phase) != "over" and (str(e.by) == f or str(e.vs) == f or str(e.kind) == "raid"):
			places.append(int(e.si))
	var gc: int = g.colonies.growing(f)
	if gc >= 0:
		places.append(gc)
	# loyalty work in occupied systems, envoy and proof work on its borders
	for si in range(g.galaxy.count()):
		if g.galaxy.occupied(si) and f in [g.galaxy.owner(si), g.galaxy.sovereign(si)]:
			places.append(si)
	var fr := _soak_front(f)
	if fr[1] >= 0:
		places.append(int(fr[1]))
	var here := int(g.S.current)
	for si in places:
		var wi: int = g.universe.station_planet(si)
		if wi < 0:
			continue
		g.S.current = wi
		var cs: Array = g.cjobs.candidates()
		for c in cs:
			if str(c.fac) != f:
				continue
			var o: Dictionary = g.cjobs.make(c)
			if o.is_empty():
				continue
			g.cjobs.settle(o, g.cjobs.rival(o))
			g.S.current = here
			return true
	g.S.current = here
	return false

## A supply run for f: war goods to its worst-supplied front, else what its
## colony needs, loaded out of a real maker's stock and landed.
func _soak_supply(f: String) -> bool:
	var mk = g.market
	var want: Array = []     # [si, good, units, tag]
	var worst := -1
	var fr := _soak_front(f)
	if fr[1] >= 0 and g.sruns.war_need(int(fr[1])) >= g.sruns.MIN_LOAD:
		worst = int(fr[1])
	for si in ([] if worst >= 0 else g.gsim.systems_of(f)):
		if g.sruns.war_need(int(si)) >= g.sruns.MIN_LOAD and (worst < 0 or g.gsim.supply(int(si)) < g.gsim.supply(worst)):
			worst = int(si)
	if worst >= 0:
		for k in g.gsim.WAR_GOODS:
			want.append([worst, k, g.sruns.war_need(worst), {g.sruns.WAR: f}])
	var gc: int = g.colonies.growing(f)
	if gc >= 0:
		for k in g.colonies.FNEEDS.get(int(g.colonies.fcol(gc).stage), {}):
			want.append([gc, k, g.sruns.col_need(gc, k), {g.sruns.COL: gc}])
	for w in want:
		if float(w[2]) < g.sruns.MIN_LOAD:
			continue
		for a in range(g.db.systems.size()):
			if mk.role(a, str(w[1])) != "sell" or mk.spare(a, str(w[1])) < g.sruns.MIN_LOAD or not g.colonies._usable(f, a) or mk.hops(a, int(w[0])) == INF:
				continue
			var lot: Dictionary = mk.carry(a, int(w[0]), str(w[1]), int(minf(float(w[2]), minf(60.0, mk.spare(a, str(w[1]))))), w[3])
			if lot.is_empty():
				continue
			mk.deliver(int(lot.id))
			g.influence.push(f, "", int(w[0]), 1, "Supply run")
			return true
	return false

## Interdict one of a rival's freight lots (piracy.taken, then the lot is lost).
func _soak_piracy(f: String) -> bool:
	var foe := _soak_rival(f)
	for lot in g.market.freight():
		if int(lot.get("hauler", -1)) == g.market.PLAYER or g.piracy.owner(lot) != foe:
			continue
		g.piracy.taken(lot, int(g.db.systems[int(lot.from)].first), {"id": -1})
		g.market.lose(int(lot.id))
		return true
	return false

## The front a loyalist pushes: the weakest rival-held system next to f
## that can change hands, and f's strongest system beside it ([-1, -1]
## when f borders nothing it can take).
func _soak_front(f: String) -> Array:
	var gs: Dictionary = g.galaxy.state()
	var best := [-1, -1]
	var lo := INF
	for si in g.gsim.systems_of(f):
		for j in g.db.systems[int(si)].lanes:
			j = int(j)
			var o: String = g.galaxy.owner(j)
			if o == "" or o == f or o == "player" or g.galaxy.protected(j) or g.db.is_home(j):
				continue
			var sj := float(gs.strength.get(str(j), 0.0))
			if sj < lo or (j == best[0] and float(gs.strength.get(str(si), 0.0)) > float(gs.strength.get(str(best[1]), 0.0))):
				lo = sj
				best = [j, int(si)]
	return best

## One finished job for f, rotating through the kinds of work it posts,
## all aimed at the same front (the worst case for the other factions).
func _soak_act(f: String, k: int) -> String:
	var fr := _soak_front(f)
	for i in range(4):
		match (k + i) % 4:
			0:
				if _soak_conflict(f):
					return "conflict"
			1:
				if _soak_supply(f):
					return "supply"
			2:
				if _soak_piracy(f):
					return "piracy"
			3:
				if fr[0] >= 0:
					g.influence.push(f, g.galaxy.owner(int(fr[0])), int(fr[0]), 2, "Contract")
				else:
					var mine: Array = g.gsim.systems_of(f)
					g.influence.push(f, _soak_rival(f), int(mine[k % mine.size()]), 2, "Contract")
				return "contract"
	return ""

## 50 accelerated hours of the whole galaxy (economy, freight, colonies,
## sovereignty, supply, diplomacy, conflicts, mission influence), with an
## optional loyalist who only ever works for one faction. Returns what was
## measured.
func _soak(loyal: String) -> Dictionary:
	t.fresh()
	open_all()
	if loyal != "":
		g.S.standing[loyal] = 60.0     # a loyalist has earned the faction's trust
	var gs: Dictionary = g.galaxy.state()
	var fs: Array = g.gsim.PERSONA.keys()
	var out := {"min": {}, "max": {}, "share_max": {}, "flips": 0, "acts": {}, "end": {}, "share": {}, "power": {}, "wars": 0, "cols": 0, "cfl": 0, "atk": {}, "avg": {}}
	for f in fs:
		out.min[f] = 99
		out.max[f] = 0
		out.share_max[f] = 0.0
	var prev: Dictionary = gs.owner.duplicate()
	var tm := 0.0
	var act_t := 0.0
	var mk_t := 0.0
	var k := 0
	var steps := int(SOAK_H * 3600.0 / SOAK_DT)
	out.start = {}
	for f in fs:
		out.start[f] = g.gsim.systems_of(f).size()
	for i in range(steps):
		g.S.play_time = float(g.S.play_time) + SOAK_DT
		mk_t += SOAK_DT
		if mk_t >= 60.0:
			g.market.sim(mk_t)
			g.sruns.step(mk_t)
			mk_t = 0.0
		var c0: Dictionary = gs.contested.duplicate()
		g.gsim.strategy(SOAK_DT, true)
		for kk in gs.contested:
			if not c0.has(kk):
				var key := "%s>%s" % [gs.contested[kk].att, g.db.systems[int(kk)].key]
				out.atk[key] = int(out.atk.get(key, 0)) + 1
		if loyal != "":
			act_t += SOAK_DT
			if act_t >= SOAK_ACT:
				act_t = 0.0
				var a := _soak_act(loyal, k)
				k += 1
				out.acts[a] = int(out.acts.get(a, 0)) + 1
		tm += SOAK_DT
		if tm >= 600.0:
			tm = 0.0
			for kk in gs.owner:
				if str(prev.get(kk, "")) != str(gs.owner[kk]):
					out.flips += 1
			prev = gs.owner.duplicate()
			for f in fs:
				var n: int = g.gsim.systems_of(f).size()
				out.min[f] = mini(out.min[f], n)
				out.max[f] = maxi(out.max[f], n)
				out.share_max[f] = maxf(out.share_max[f], g.galaxy.share(f))
				out.avg[f] = float(out.avg.get(f, 0.0)) + g.galaxy.share(f) * 600.0 / (SOAK_H * 3600.0)
	for f in fs:
		out.end[f] = g.gsim.systems_of(f).size()
		out.share[f] = snappedf(g.galaxy.share(f), 0.001)
		out.power[f] = int(_power(f))
	out.cfl = g.conflicts.log_list().size()
	out.cols = (gs.get("fcol_log", []) as Array).size()
	out.wars = (gs.get("dlog", []) as Array).size()
	# everything the sim keeps (not the generated planet rings, which are
	# whatever worlds jobs touched, saved compressed like any visited world)
	var keep: Dictionary = g.S.duplicate()
	keep.erase("worlds")
	out.save = JSON.stringify(keep).length()
	out.homes = true
	for si in range(g.galaxy.count()):
		var hf := str(g.db.systems[si].get("faction", ""))
		if g.galaxy.protected(si) and hf != "" and g.galaxy.owner(si) != hf:
			out.homes = false
	out.finite = true
	for f in fs:
		out.finite = out.finite and float(g.factions.econ(f).credits) >= 0.0 and g.gsim.total_strength(f) < 1e6
	return out

func _soak_line(name: String, r: Dictionary) -> String:
	var parts: Array = []
	for f in g.gsim.PERSONA:
		parts.append("%s %d-%d (end %d, %.0f%%, avg %.0f%%)" % [f, int(r.min[f]), int(r.max[f]), int(r.end[f]), 100.0 * float(r.share[f]), 100.0 * float(r.avg[f])])
	return "  soak %s: %s; %d border changes, %d conflict log, %d colony log, %d diplomacy log, sim state %d KB, jobs %s" % [
		name, ", ".join(parts), int(r.flips), int(r.cfl), int(r.cols), int(r.wars), int(r.save) / 1024, str(r.acts)]

## Task 9.6: no faction snowballs. 50 simulated hours of everything from
## 9.1 to 9.5 and the mission plan keep all three factions alive (at least 3
## systems each, balance doc section 6) with borders that move; a loyalist
## who only ever works for one faction nudges the galaxy its way but cannot
## flip it alone.
func test_soak():
	var t0 := Time.get_ticks_msec()
	var runs := {"": _soak("")}
	print(_soak_line("alone", runs[""]))
	# the loyalist works for the faction that does worst alone and has a
	# front to push (the Clans are boxed in by the free port and the home
	# cluster, so a Clan loyalist could move nothing)
	var pick := ""
	for f in g.gsim.PERSONA:
		if _soak_front(f)[0] >= 0 and (pick == "" or float(runs[""].avg[f]) < float(runs[""].avg[pick])):
			pick = f
	ok(pick != "", "some faction has a front a player can push (%s)" % pick)
	if pick == "":
		return
	runs[pick] = _soak(pick)
	print(_soak_line("for " + pick, runs[pick]))
	print("  soak: %d runs of %d h in %.1f s" % [runs.size(), int(SOAK_H), (Time.get_ticks_msec() - t0) / 1000.0])
	for f in runs:
		var r: Dictionary = runs[f]
		var who: String = "alone" if str(f) == "" else "for the " + str(f)
		var alive := true
		var top := 0.0
		for x in g.gsim.PERSONA:
			alive = alive and int(r.min[x]) >= int(r.start[x])
			top = maxf(top, float(r.share_max[x]))
		ok(r.homes and alive, "soak %s: every faction keeps its home region and never drops below the systems it started with %s" % [who, str(r.min)])
		ok(int(r.flips) >= 1, "soak %s: borders change (%d times)" % [who, int(r.flips)])
		ok(top < 0.5, "soak %s: no faction ever holds half the galaxy (most %d%%)" % [who, int(top * 100.0)])
		ok(r.finite and int(r.save) < 2 * 1024 * 1024, "soak %s: treasuries and fleets stay finite, sim state %d KB (under 2 MB)" % [who, int(r.save) / 1024])
	var c: Dictionary = runs[""]
	ok(int(c.end.concord) >= 3 and int(c.end.vharr) >= 3 and int(c.end.rust) >= 3, "left alone, all three hold at least 3 systems after 50 h %s" % str(c.end))
	# one player nudges the galaxy, never flips it alone (no majority above)
	var gain: float = float(runs[pick].avg[pick]) - float(c.avg[pick])
	ok(gain >= 0.05, "working only for the %s wins them ground (%d%% of the galaxy on average vs %d%% alone)" % [pick, int(100.0 * float(runs[pick].avg[pick])), int(100.0 * float(c.avg[pick]))])
	ok(int(runs[pick].flips) > int(c.flips), "and keeps the front moving (%d border changes vs %d alone)" % [int(runs[pick].flips), int(c.flips)])

func _power(f: String) -> float:
	return g.gsim.total_strength(f) + float(g.factions.econ(f).credits) / g.gsim.STRENGTH_COST

func test_offline_safe():
	open_all()
	var n := neighbour_of_kepler()
	var pi := int(g.db.systems[n].first)
	g.rocks.ensure(pi)
	for sec in g.claims.sectors(pi):
		sec.owner = "player"
	ok(g.galaxy.owner(n) != "player", "holding a system's sectors keeps your plots, not the system (players hold no territory)")
	ok(g.galaxy.owner(0) == "concord" and g.galaxy.sovereign(0) == "concord" and g.galaxy.owner(n) != "player", "Kepler Reach and the home cluster are Concord space")
	var units: int = g.world().units.size()
	var rep: Dictionary = g.gsim.offline(8.0 * 3600.0)
	var mine := 0
	for sec in g.claims.sectors(pi):
		if str(sec.owner) == "player":
			mine += 1
	ok(mine == g.claims.sectors(pi).size(), "offline strategy never takes your plots")
	ok(g.world().units.size() == units, "offline strategy never destroys your ships")
	ok(rep.has("changes"), "offline report lists galaxy changes")

# -------------------------------------------------------------- dev tools

## Galaxy dev tools (board, cross-cutting): only made with --devtools; the
## graph, economy and faction inspectors read the sim; time acceleration and
## skips move the galaxy clock, strategy and the economy together.
func test_devtools():
	var DT = preload("res://src/core/devtools.gd")
	ok(g.devtools == null and not DT.wanted(PackedStringArray([])) and DT.wanted(PackedStringArray(["--devtools"])), "the dev tools exist only with the --devtools flag")
	var d = DT.new(g)
	var gd: Dictionary = d.graph_data()
	ok(gd.nodes.size() == g.db.systems.size() and gd.edges.size() == g.routes.all().size(), "the graph view has every system (%d) and route (%d)" % [gd.nodes.size(), gd.edges.size()])
	var r0: Dictionary = g.routes.all()[0]
	g.routes.blockade(str(r0.id), 600.0, "vharr")
	gd = d.graph_data()
	ok(gd.edges.any(func(e): return str(e.status) == "blockaded"), "a blockaded route shows as blockaded")
	var si := 0
	for i in range(g.db.systems.size()):
		if d.economy_rows(i).size() >= 3:
			si = i
			break
	var rows: Array = d.economy_rows(si)
	ok(rows.size() >= 3 and rows.all(func(r): return r.role in ["sell", "buy"] and float(r.price) > 0.0), "the economy inspector lists %d goods at %s with stock and price" % [rows.size(), g.db.systems[si].name])
	var fr: Array = d.faction_rows()
	ok(fr.size() == g.gsim.PERSONA.size() and fr.all(func(r): return int(r.systems) >= 1 and float(r.strength) >= 0.0), "the faction inspector has a row for every faction")
	var t0 := float(g.S.play_time)
	var tick0 := int(g.galaxy.state().get("tick", 0))
	d.advance(10.0)
	ok(is_equal_approx(float(g.S.play_time), t0 + 10.0) and int(g.galaxy.state().tick) == tick0 + 5, "acceleration moves the galaxy clock and runs strategy steps for the extra time")
	var lots0: int = g.market.freight().size()
	var ms: int = d.skip(3600.0)
	ok(float(g.S.play_time) >= t0 + 3610.0 - 0.01, "a skip moves the clock an hour (%d ms)" % ms)
	ok(g.routes.status(r0) == "open", "and the blockade it outlasted has lifted")
	ok(g.market.freight().size() != lots0 or lots0 > 0, "the economy ran too (%d lots in transit)" % g.market.freight().size())
	d.free()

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
	# a different galaxy in memory, then load: the atlas comes back
	g.db.build_galaxy(seed0 + 1, 25)
	ok(g.saver.load_game(path), "load")
	ok(g.db.is_atlas() and g.db.systems[n].name == name0, "load rebuilds the atlas")
	ok(str(g.S.galaxy.known) == known0 and str(g.S.galaxy.owner) == owner0, "fog and ownership survive a save")
	ok(int(g.S.current) == cur and g.world().rocks.size() == rocks0, "the generated planet you are at survives a save")
	# a dev galaxy (--galaxy-size) keeps its own seed and size
	g.S.galaxy.size = 30
	g.S.galaxy.seed = 77
	g.db.build_galaxy(77, 30)
	while g.S.worlds.size() < g.db.planets.size():
		g.S.worlds.append(g.rocks.stub_world(g.S.worlds.size()))
	g.saver.save(path)
	g.db.build_galaxy(seed0, 25)
	g.saver.load_game(path)
	ok(g.db.systems.size() == 30 and g.S.worlds.size() == g.db.planets.size(), "a 30-system dev save loads as 30 systems")
	g.db.build_galaxy(g.db.ATLAS_SEED, 25)
	# a save from before the atlas is not migrated: it is kept as a
	# .pre-atlas backup and the game starts fresh (design decision 4)
	t.fresh()
	var old: Dictionary = g.S.duplicate(true)
	old.version = 11
	old.credits = 123456.0
	for p in [path, path + ".bak1", path + ".bak2", path + g.saver.PRE_ATLAS]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_var(old)
	f.close()
	ok(not g.saver.load_game(path) and g.saver.pre_atlas, "a pre-atlas save is not loaded")
	ok(FileAccess.file_exists(path + g.saver.PRE_ATLAS) and FileAccess.file_exists(path), "it is kept as a .pre-atlas backup and nothing is deleted")
	ok(float(g.S.credits) != 123456.0 and g.db.is_atlas(), "the game stays on a fresh atlas game")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + g.saver.PRE_ATLAS))
	# a save from before jump permits were removed: its permits become
	# charted systems and a permit goal in progress is dropped
	t.fresh()
	var pre: Dictionary = g.S.duplicate(true)
	pre.erase("open_systems")
	pre.permits = {"0": true, "1": true, "7": true, "9": false}
	pre.corp = {"goal": "permit:9", "run": true}
	pre.version = g.saver.VERSION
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

## Organic territory borders (galaxy redesign 2.2, borders.gd): fields follow
## who holds each system, the bake is fast and reruns only when a system
## changes hands.
func test_borders():
	for si in range(g.db.systems.size()):
		g.galaxy.reveal(si, 1)
	var b = Borders.new(g)
	var vh: int = b.factions.find("vharr")
	var co: int = b.factions.find("concord")
	var ru: int = b.factions.find("rust")
	ok(b.ensure() and b.tex != null and b.bakes == 1, "the territory field bakes on first use")
	ok(not b.ensure() and b.bakes == 1, "nothing changed: no rebake")
	var hb: int = g.db.system_by_key("highbank")
	var hp: Vector2 = g.db.systems[hb].pos
	ok(b.holder(g.db.systems[g.db.system_by_key("vharr_hive")].pos) == vh and b.holder(g.db.systems[g.db.system_by_key("clan_hold")].pos) == ru, "Vharr and Rustbanner hold their capitals")
	ok(b.holder(hp) == co and b.holder(g.db.systems[0].pos) == co, "Highbank and the starting system read as Concord space")
	ok(b.holder(g.db.systems[g.db.system_by_key("pale_reach")].pos) == -1, "the uncharted Eastern Gulf belongs to nobody")
	var named := {}
	for n in b.names:
		named[str(n[0])] = true
	ok(named.size() == 3, "every faction gets a spot for its name")
	g.galaxy.state().owner[str(hb)] = "vharr"
	ok(b.ensure() and b.bakes == 2 and b.holder(hp) == vh, "Highbank falls to the Vharr: the border rebakes around it")
	ok(not b.ensure(), "and stays baked until the next change")
	# best of three, so a stalled runner does not fail it
	var best := 1e9
	for k in range(3):
		b.bake()
		best = minf(best, b.bake_ms)
	ok(best < 30.0, "a border bake takes under 30 ms (%.1f ms)" % best)
	b.free()


func _glide(m):
	for k in range(80):
		m._glide(0.05)

func _key(m, key: int):
	var e := InputEventKey.new()
	e.physical_keycode = key
	e.keycode = key
	e.pressed = true
	m._unhandled_input(e)

func _mouse(m, pos: Vector2, pressed: bool, dbl := false):
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = pos
	e.pressed = pressed
	e.double_click = dbl
	m._gui_input(e)

## Galaxy task 4.4: the route planner's profiles, refuel stops, avoid and
## unreachable stops (planner.gd).
func test_route_planner():
	var P = g.planner
	var gx = g.galaxy
	var k := func(key): return g.db.system_by_key(key)
	var names := func(p: Array) -> String:
		var o: Array = []
		for si in p:
			o.append(str(g.db.systems[int(si)].key))
		return ",".join(o)
	for si in range(g.db.systems.size()):
		gx.reveal(si, 2)
	g.S.credits = 100000.0
	var u = g.universe
	var kp: int = k.call("kepler")
	var nar: int = k.call("narrows")
	var cr: int = k.call("crossroads")
	g.S.current = g.db.capital_planet(kp)
	u.st().drive = u.DRIVE_TANK
	# each profile picks its own route on the atlas
	var fast: Dictionary = P.plan(kp, [nar], "fastest")
	var quiet: Dictionary = P.plan(kp, [nar], "quiet")
	ok(names.call(fast.path) == "kepler,highbank,narrows", "fastest takes the Highbank highway (%s)" % names.call(fast.path))
	ok(not quiet.path.has(k.call("highbank")) and quiet.path.has(k.call("abandoned_works")) and float(quiet.watch) < float(fast.watch),
		"least monitored takes the Graveyard bypass round the highway (%s)" % names.call(quiet.path))
	var cheap: Dictionary = P.plan(kp, [k.call("keth")], "cheapest")
	var fk: Dictionary = P.plan(kp, [k.call("keth")], "fastest")
	ok(float(cheap.toll) == 0.0 and float(fk.toll) > 0.0 and float(cheap.credits) < float(fk.credits), "cheapest skips the toll highway (%s)" % names.call(cheap.path))
	g.routes.discover("aurora-crossroads")
	var fc: Dictionary = P.plan(kp, [cr], "fastest")
	var sc: Dictionary = P.plan(kp, [cr], "safest")
	ok(names.call(fc.path) == "kepler,aurora,crossroads", "fastest takes the known pirate passage (%s)" % names.call(fc.path))
	ok(not sc.path.has(k.call("aurora")) and float(sc.risk) < float(fc.risk), "safest stays off the ambush passage (%s)" % names.call(sc.path))
	ok(P.summary(fc) != "" and "risk" in P.summary(fc), "each profile has a cost line: " + P.summary(fc))
	# avoid a faction's space, or go through it when there's no way round
	var av: Dictionary = P.plan(kp, [nar], "fastest", "concord")
	ok(not av.path.has(k.call("highbank")) and not av.path.has(k.call("concord_prime")) and not bool(av.through), "avoiding the Concord goes round their space (%s)" % names.call(av.path))
	var rf: Dictionary = P.plan(kp, [k.call("foundry")], "fastest", "rust")
	ok(bool(rf.through) and rf.path[-1] == k.call("foundry") and "No way round" in P.notes(rf), "no way round Rustbanner space goes through and says so")
	# the map's plan flies the chosen profile: jumps follow it
	gx.plan_clear()
	gx.plan_dest(nar)
	P.set_mode("quiet")
	quiet = P.plan(kp, [nar], "quiet")
	fast = P.plan(kp, [nar], "fastest")
	ok(gx.route(kp, nar, false) == quiet.path and gx.plan_path(kp) == quiet.path, "jumps along the plan follow its profile")
	ok(is_equal_approx(u.drive_cost(g.db.capital_planet(nar)), float(quiet.fuel)), "the plan's fuel is what the jump burns (%.1f)" % float(quiet.fuel))
	ok(gx.route(kp, k.call("ember"), false).size() == 2 and gx.route(nar, kp, false).size() >= 2, "routes off the plan still work")
	P.set_mode("fastest")
	ok(gx.route(kp, nar, false) == fast.path, "switching profile reroutes the plan")
	# refuel stops: a low tank tops up before leaving, a long haul stops at
	# the last pump before the dry Gulf
	var vh: int = k.call("vharr_hive")
	u.st().drive = 40.0
	var lo: Dictionary = P.plan(kp, [vh], "fastest")
	ok(lo.refuel == [kp] and lo.hops == [vh] and "Refuel: here" in P.notes(lo), "a low tank tops up before leaving: " + P.notes(lo))
	g.routes.discover("outlaw_port-farwatch")
	var op: int = k.call("outlaw_port")
	g.S.current = g.db.capital_planet(cr)
	u.st().drive = u.DRIVE_TANK
	var gulf: Dictionary = P.plan(cr, [k.call("pale_reach")], "fastest")
	ok(gulf.hops.size() == 2 and gulf.hops[0] == op and gulf.refuel == [op] and not bool(gulf.short),
		"a long haul refuels at Gallows Rock before the Gulf (%s, refuel %s)" % [names.call(gulf.hops), names.call(gulf.refuel)])
	ok("Refuel: " + str(g.db.systems[op].name) in P.notes(gulf), "the panel names the refuel stop: " + P.notes(gulf))
	g.S.current = g.db.capital_planet(kp)
	u.st().drive = u.DRIVE_TANK
	var full: Dictionary = P.plan(kp, [vh], "fastest")
	ok(full.hops == [vh] and full.refuel.is_empty(), "a full tank makes it in one jump")
	# stuck in the Gulf with no pump: the plan says so
	var far: int = k.call("farwatch")
	g.S.current = g.db.capital_planet(far)
	u.st().drive = 10.0
	var dry: Dictionary = P.plan(far, [k.call("pale_reach")], "fastest")
	ok(bool(dry.short) and "fuel cells" in P.notes(dry), "a dry system with too little fuel is flagged")
	# unreachable stops are skipped and named
	g.S.current = g.db.capital_planet(kp)
	u.st().drive = u.DRIVE_TANK
	var none: Dictionary = P.plan(kp, [k.call("eidolon")], "fastest")
	ok(none.path == [kp] and none.skipped == [k.call("eidolon")] and "No known route" in P.notes(none) and P.summary(none) == "No known route", "an unreachable stop is skipped and named")
	# multi-stop: every stop ends a jump, in order
	var ms: Dictionary = P.plan(kp, [k.call("clan_hold"), nar], "fastest")
	ok(ms.hops.size() == 2 and ms.hops[0] == k.call("clan_hold") and ms.hops[1] == nar, "each stop ends a jump (%s)" % names.call(ms.hops))
	# the galaxy window lists every profile
	gx.plan_dest(nar)
	g.ui.open("galaxy")
	ok(P.compare().size() == 4 and gx.plan_hop() == nar, "the window plans every profile; the next jump is the destination")
	g.ui.close()
	gx.plan_clear()

## Galaxy tasks 2.3 and 2.4: plotted routes, map controls on every device,
## search and overlay fog.
func test_map_controls():
	var gx = g.galaxy
	var here: int = g.db.system_of(int(g.S.current))
	var hb: int = g.db.system_by_key("highbank")
	var fp: int = g.db.system_by_key("free_port")
	gx.plan_clear()
	gx.plan_dest(hb)
	ok(gx.plan() == [hb] and gx.plan_next() == hb, "a destination is the whole route")
	gx.plan_add(fp)
	ok(gx.plan() == [hb, fp], "a stop goes on the end")
	var path: Array = gx.plan_path(here)
	ok(path[0] == here and path.has(hb) and path[-1] == fp and path.find(hb) < path.find(fp), "the plotted path runs through each stop in order (%s)" % str(path))
	gx.arrive(hb)
	ok(gx.plan() == [fp], "reaching a stop drops it")
	ok(gx.seen_age(hb) == 0.0 and gx.seen_age(g.db.system_by_key("pale_reach")) < 0.0, "a visit stamps when you last saw a system")
	gx.plan_clear()
	g.ui.open("galaxy")
	var m = g.ui.galaxy_ctrl
	ok(m != null and m.is_inside_tree(), "the galaxy window builds its map")
	m.size = Vector2(900, 560)
	m.st.gz = 1.0
	m.st.pan = Vector2(120, -80)
	_key(m, KEY_H)
	_glide(m)
	ok(m.sys_sel == here and m.centred(here), "H glides to where you are")
	m.select_system(hb)
	_key(m, KEY_F)
	_glide(m)
	ok(m.centred(hb) and float(m.st.gz) >= m.FOCUS_GZ - 0.01, "F focuses the selected system")
	m.focus_selected()
	ok(m.zoom_target > 0.5, "focusing a centred system opens it")
	m.close_system()
	m.zoom = 0.0
	# mouse: a click selects, a drag pans without selecting, a double-click glides
	m.st.gz = 1.0
	m.st.pan = Vector2.ZERO
	var fpp: Vector2 = m.sys_screen(fp)
	_mouse(m, fpp, true)
	_mouse(m, fpp, false)
	ok(m.sys_sel == fp, "a click selects a system")
	var pan0: Vector2 = m.st.pan
	_mouse(m, fpp, true)
	var mv := InputEventMouseMotion.new()
	mv.position = fpp + Vector2(60, 20)
	mv.relative = Vector2(60, 20)
	mv.button_mask = MOUSE_BUTTON_MASK_LEFT
	m._gui_input(mv)
	_mouse(m, mv.position, false)
	ok((m.st.pan as Vector2).distance_to(pan0 + Vector2(60, 20)) < 0.1 and m.sys_sel == fp, "a left-drag pans and selects nothing")
	var hbp: Vector2 = m.sys_screen(hb)
	_mouse(m, hbp, true)
	_mouse(m, hbp, false)
	_mouse(m, hbp, true, true)
	_glide(m)
	ok(m.sys_sel == hb and m.centred(hb), "a double-click glides to a system")
	# touch: a two-finger pinch zooms
	var gz0 := float(m.st.gz)
	for k in range(2):
		var tch := InputEventScreenTouch.new()
		tch.index = k
		tch.pressed = true
		tch.position = Vector2(400 + k * 100, 280)
		m._gui_input(tch)
	for step in range(1, 4):
		var d := InputEventScreenDrag.new()
		d.index = 1
		d.position = Vector2(500 + step * 30, 280)
		m._gui_input(d)
	ok(float(m.st.gz) > gz0 * 1.3, "pinching out zooms in (%.2f to %.2f)" % [gz0, float(m.st.gz)])
	m.touches.clear()
	# pad: X is where you are
	var pb := InputEventJoypadButton.new()
	pb.button_index = JOY_BUTTON_X
	pb.pressed = true
	m._unhandled_input(pb)
	ok(m.sys_sel == here, "the pad's X button shows where you are")
	# keys plot the route
	m.select_system(hb)
	_key(m, KEY_T)
	m.select_system(fp)
	_key(m, KEY_G)
	ok(gx.plan() == [hb, fp], "T sets the destination, G adds a stop")
	gx.plan_clear()
	# search finds only systems you know
	var unk := -1
	for si in range(g.db.systems.size()):
		if gx.known(si) < 1:
			unk = si
			break
	ok(m.search("high").size() >= 1 and int(m.search("high")[0]) == hb, "search finds Highbank")
	ok(unk >= 0 and m.search(str(g.db.systems[unk].name)).is_empty(), "search never finds a system you know nothing of")
	m.go_to(fp)
	_glide(m)
	ok(m.sys_sel == fp and m.centred(fp), "a search result glides into view")
	# overlay fog (2.4)
	var leak := []
	for ov in m.OVERLAYS:
		if m.ov_shows(ov, unk):
			leak.append(ov)
	ok(leak.is_empty(), "no overlay shows anything for an unknown system (%s)" % str(leak))
	ok(m.ov_shows("territory", here) and m.ov_shows("discoveries", here) and m.OVERLAYS.has("geography"), "political, geography and discoveries overlays are there")
	# adaptive labels: fewer names zoomed out
	m.st.gz = m.GZ_MIN
	var few: int = m.label_budget(25)
	m.st.gz = 1.2
	ok(few < 25 and m.label_budget(25) == 25, "zoomed out the map shows only the main names (%d)" % few)
	g.ui.close()

## Galaxy task 7.4: your own marks, notes, saved routes, journeys and a
## history of finds; done when marks survive a save and show on the map.
func test_map_notes():
	var N = g.mapnotes
	var gx = g.galaxy
	var k := func(key: String) -> int: return g.db.system_by_key(key)
	var here: int = g.db.system_of(int(g.S.current))
	var hb: int = k.call("highbank")
	var fp: int = k.call("free_port")
	var far: int = k.call("farwatch")
	g.S.play_time = 500.0
	ok(N != null and N.marks().is_empty() and N.routes().is_empty() and N.trips().is_empty(), "a new game has no marks, routes or journeys")
	# marks and notes
	ok(N.mark(hb, "trade", "Sells cheap fuel\nask at the dock"), "mark a known system")
	ok(str(N.mark_of(hb).icon) == "trade" and str(N.mark_of(hb).note) == "Sells cheap fuel ask at the dock", "the mark keeps its kind and a one-line note")
	ok(N.mark(hb, "danger") and str(N.mark_of(hb).note) == "Sells cheap fuel ask at the dock", "changing the pin keeps the note")
	ok(N.set_note(fp, "x".repeat(200)) and str(N.mark_of(fp).icon) == "pin" and str(N.mark_of(fp).note).length() == N.NOTE_LEN, "a note alone makes a plain pin, trimmed to %d characters" % N.NOTE_LEN)
	ok(gx.known(far) == 0 and not N.mark(far, "pin") and not N.marked(far), "a system you know nothing of can't be marked")
	ok(not N.mark(hb, "nonsense"), "only the listed kinds of pin")
	N.unmark(fp)
	ok(not N.marked(fp) and N.marks().size() == 1, "a mark comes off")
	# saved routes
	gx.plan_clear()
	ok(N.save_route() == -1, "nothing to save with no route plotted")
	gx.plan_dest(hb)
	gx.plan_add(fp)
	g.planner.set_mode("safest")
	var ri: int = N.save_route()
	ok(ri == 0 and N.routes()[0].stops == [hb, fp] and str(N.routes()[0].mode) == "safest", "save the plotted route with its profile (%s)" % str(N.routes()[0].name))
	ok(N.save_route("Fuel run") == 0 and N.routes().size() == 1 and str(N.routes()[0].name) == "Fuel run", "the same stops saved again replace the old entry")
	gx.plan_clear()
	g.planner.set_mode("fastest")
	ok(N.load_route(0) and gx.plan() == [hb, fp] and g.planner.mode() == "safest", "a saved route plots again with its profile")
	gx.plan_clear()
	# journeys: a jump to another system is logged, a hop inside one is not
	var hb_wi: int = int(g.db.systems[hb].first)
	g.bus.emit_event("location_entered", {"wi": int(g.S.current), "site": "", "how": "launch"})
	g.bus.emit_event("location_entered", {"wi": hb_wi, "site": "", "how": "jump"})
	g.bus.emit_event("location_entered", {"wi": hb_wi + 1, "site": "", "how": "lightspeed"})
	g.bus.emit_event("location_entered", {"wi": hb_wi, "site": "", "how": "gate"})
	var tr: Array = N.trips()
	ok(tr.size() == 1 and int(tr[0].from) == here and int(tr[0].to) == hb, "a jump to another system is a journey; hops inside one are not (%s)" % str(tr))
	for i in range(N.MAX_TRIPS + 5):
		g.bus.emit_event("location_entered", {"wi": int(g.db.systems[here if i % 2 == 0 else hb].first), "site": "", "how": "jump"})
	ok(N.trips().size() == N.MAX_TRIPS, "only the last %d journeys are kept" % N.MAX_TRIPS)
	# discovery history from intel
	g.S.play_time = 900.0
	g.galaxy.reveal(far, 1, "test survey")
	g.routes.discover("glacier-haven", "scanner ping")
	var hist: Array = N.history()
	ok(hist.size() >= 2 and hist.any(func(h): return int(h.si) == far and str(h.src) == "test survey"), "found charts show in your history with their source")
	ok(hist.any(func(h): return str(h.kind) == "passage") and not hist.any(func(h): return str(h.src) == g.intel.START_SRC), "and passages, never your starting charts")
	ok(float(hist[0].t) >= float(hist[-1].t), "newest first")
	# done when: marks survive a save and load ...
	N.mark(fp, "mining", "Grade A plots")
	N.save_route()
	var path := "user://test_mapnotes.save"
	ok(g.saver.save(path), "save with map notes")
	g.S = g.new_state(true)
	ok(N.marks().is_empty(), "a fresh state has none")
	ok(g.saver.load_game(path), "load")
	ok(str(N.mark_of(hb).icon) == "danger" and str(N.mark_of(fp).note) == "Grade A plots", "marks and notes survive a save")
	ok(N.routes().size() >= 1 and str(N.routes()[0].name) == "Fuel run" and N.trips().size() == N.MAX_TRIPS, "saved routes and journeys survive a save")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for b in [".bak1", ".bak2"]:
		if FileAccess.file_exists(path + b):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + b))
	# ... and show on the map
	g.ui.open("galaxy")
	var m = g.ui.galaxy_ctrl
	m.set_overlay("notes")
	ok(m != null and m.OVERLAYS.has("notes") and m.legend_items("notes").size() == N.ICON_ORDER.size() + 1, "the map has a Your notes overlay with its key")
	m.size = Vector2(900, 560)
	m.select_system(hb)
	var side_txt := ""
	for c in g.ui.body.find_children("*", "", true, false):
		if c is Button or c is Label:
			side_txt += (c as Control).get("text") + "|"
		elif c is LineEdit:
			side_txt += "edit:" + (c as LineEdit).text + "|"
	ok(side_txt.contains("YOUR NOTES") and side_txt.contains("edit:Sells cheap fuel"), "the side panel edits the selected system's note")
	ok(side_txt.contains("SAVED ROUTES") and side_txt.contains("Fuel run") and side_txt.contains("RECENT JOURNEYS") and side_txt.contains("FOUND LATELY"), "and lists saved routes, journeys and finds")
	m.set_overlay("territory")
	g.ui.close()
	# old saves have no map notes section
	g.S.erase("mapnotes")
	ok(N.marks().is_empty() and N.routes().is_empty(), "an old save reads as no notes")

## Galaxy task 2.5: the side panel shows what you know and marks the rest.
func test_map_panel():
	var gx = g.galaxy
	var wg = g.ui.w_galaxy if g.ui.get("w_galaxy") != null else null
	ok(wg != null, "the galaxy window module is reachable")
	if wg == null:
		return
	var here: int = g.db.system_of(int(g.S.current))
	var charted := -1
	var unk := -1
	for si in range(g.db.systems.size()):
		if gx.known(si) == 1 and charted < 0:
			charted = si
		if gx.known(si) == 0 and unk < 0:
			unk = si
	var facts := func(si: int) -> Dictionary:
		var d := {}
		for f in wg.system_facts(si):
			d[str(f[0])] = str(f[1])
		return d
	var fh: Dictionary = facts.call(here)
	ok(fh["Last update"].begins_with("Live") and fh["Jumps"] == "You are here" and fh["Services"] != wg.UNKNOWN, "your own system: live, every field known")
	var fc: Dictionary = facts.call(charted)
	ok(fc["Territory"] != wg.UNKNOWN and fc["Security"] != wg.UNKNOWN and fc["Economy"] == wg.UNKNOWN and fc["Services"] == wg.UNKNOWN, "a charted system shows its territory and security, not its economy or services")
	ok(fc["Last update"].contains("never visited"), "and says it was never visited (%s)" % fc["Last update"])
	var fu: Dictionary = facts.call(unk)
	var named := 0
	for k in ["Territory", "Held by", "Security", "Economy", "Services", "Imports, exports", "Hazards", "Contracts", "Last update"]:
		if fu[k] == wg.UNKNOWN:
			named += 1
	ok(named == 9, "an unknown system shows every field as unknown")
	ok(fh["Imports, exports"].begins_with("Exports ") and fh.has("Government") and fh.has("Landmark"), "your own system's panel shows its identity: government, landmark, trade (%s)" % fh["Imports, exports"])
	ok(fc.get("Government", "") != wg.UNKNOWN and fc["Imports, exports"] == wg.UNKNOWN, "a charted system shows who runs it, not its trade")

# ------------------------------------------------ station inventories (8.1)

## Task 8.1: twelve commodities, real stock at every station, prices from
## stock bounded by a floor and a ceiling, no negative stock, conservation.
func test_inventories():
	var m = g.merchant
	var mk = g.market
	ok(m.ORDER.size() == 12 and m.GOODS.has("bulkore") and m.GOODS.has("alloys"), "twelve commodities come from content.json")
	for c in ["raw", "processed", "manufactured"]:
		ok(m.ORDER.filter(func(k): return str(m.GOODS[k].cat) == c).size() == 4, "four %s goods" % c)
	# every new good is traded somewhere
	for k in m.ORDER:
		var sold := false
		var bought := false
		for si in range(g.db.systems.size()):
			sold = sold or mk.role(si, k) == "sell"
			bought = bought or mk.role(si, k) == "buy"
		ok(sold and bought, "%s is sold somewhere and bought somewhere" % m.GOODS[k].name)
	var iw: int = g.db.system_by_key("ironwake")
	var ci: int = g.db.system_by_key("cinder")
	ok(mk.role(iw, "bulkore") == "sell" and mk.role(ci, "bulkore") == "buy" and mk.role(ci, "alloys") == "sell", "Ironwake sells bulk ore, Cinder buys it and sells alloys")
	# liquidity: a capital holds more than a listening post
	var prime: int = g.db.system_by_key("concord_prime")
	var fw: int = g.db.system_by_key("farwatch")
	ok(mk.cap(prime) > mk.cap(fw) and mk.cap(fw) >= mk.CAP_MIN, "a busy capital holds more stock than a listening post (%d vs %d)" % [mk.cap(prime), mk.cap(fw)])
	# buy a station out: dock at Ironwake
	g.S.current = g.universe.station_planet(iw)
	g.S.player = g.fuel.pump().p
	ok(m.docked() and m.here_si() == iw, "docked at Ironwake")
	g.S.credits = 1.0e7
	g.ship.st.cap = 5000
	m.st().hold = {}
	var stock0: float = mk.stock(iw, "bulkore")
	var p0: float = m.buy_price(iw, "bulkore")
	var tot0: float = mk.total("bulkore")
	var got: int = m.buy("bulkore", 100)
	ok(got == 100 and is_equal_approx(mk.stock(iw, "bulkore"), stock0 - 100.0), "buying takes units out of the station's stock")
	ok(is_equal_approx(mk.total("bulkore") + float(m.st().hold.bulkore), tot0), "units are conserved between the station and your hold")
	ok(m.buy_price(iw, "bulkore") > p0, "buying raises the price")
	got += m.buy("bulkore", 5000)
	ok(mk.stock(iw, "bulkore") == 0.0 and got == int(stock0), "buying a station out empties its stock (%d units)" % got)
	ok(m.buy("bulkore", 10) == 0 and mk.stock(iw, "bulkore") >= 0.0, "an empty station sells no more, and stock never goes negative")
	var base_p: float = float(m.GOODS.bulkore.price) * 0.75 * float(m.profile(iw).noise.bulkore)
	ok(m.buy_price(iw, "bulkore") <= roundf(base_p * mk.CEIL * 10.0) / 10.0 + 0.1 and m.buy_price(iw, "bulkore") >= base_p * 1.7, "the price tops out at the ceiling")
	# sell into Cinder until its store is full
	g.S.current = g.universe.station_planet(ci)
	g.S.player = g.fuel.pump().p
	var s0: float = m.sell_price(ci, "bulkore")
	var room0: int = mk.room(ci, "bulkore")
	var have: int = int(m.st().hold.bulkore)
	var tot1: float = mk.total("bulkore") + have
	m.sell("bulkore", 20)
	ok(m.sell_price(ci, "bulkore") < s0, "selling fills the buyer's store and lowers its price")
	m.sell("bulkore", have)
	var sold_n: int = have - int(m.st().hold.get("bulkore", 0))
	ok(sold_n == mini(have, room0), "a buyer takes no more than its store holds (%d of %d)" % [sold_n, have])
	ok(is_equal_approx(mk.total("bulkore") + int(m.st().hold.get("bulkore", 0)), tot1), "selling conserves units too")
	ok(mk.factor(ci, "bulkore") >= mk.FLOOR and m.sell_price(ci, "bulkore") > 0.0, "the price never drops under the floor (%.2f)" % mk.factor(ci, "bulkore"))
	# 8.2: the mine refills its shelf, the buyer works through the surplus
	# 8.3: freight arrives in lots, so the buyer's stock is read as a mean
	var ci_mean := 0.0
	for i in range(int(mk.RECOVER) * 2):
		mk.step(1.0)
		if i >= int(mk.RECOVER) * 2 - 300:
			ci_mean += mk.stock(ci, "bulkore") / 300.0
	ok(mk.stock(iw, "bulkore") > mk.target(iw, "bulkore") * 0.97 and ci_mean < mk.target(ci, "bulkore") * 1.5, "stock returns to its target over time (%d, %d)" % [mk.stock(iw, "bulkore"), ci_mean])
	ok(absf(m.buy_price(iw, "bulkore") - base_p) < base_p * 0.03, "and the price with it")
	# saves keep stock
	var mk_save: Dictionary = g.S.inventory.duplicate(true)
	ok(mk_save.stock.has(str(iw)), "stock is saved in the inventory store")
	g.ship.st.cap = 40
	m.st().hold = {}
	g.S.current = 0

# --------------------------------------------- production and consumption (8.2)

func _mk_run(secs: float, dt := 60.0):
	var t := 0.0
	while t < secs:
		g.S.play_time = float(g.S.play_time) + dt
		g.market.sim(dt)
		t += dt

## Run secs and return the mean price factor of each [si, good] over it
## (8.3: freight arrives in lots, so stock swings around its level).
func _mk_mean(pairs: Array, secs: float) -> Array:
	var sums: Array = []
	for p in pairs:
		sums.append(0.0)
	var n := 0
	var t := 0.0
	while t < secs:
		_mk_run(60.0)
		for i in range(pairs.size()):
			sums[i] += g.market.factor(int(pairs[i][0]), str(pairs[i][1]))
		n += 1
		t += 60.0
	return sums.map(func(x): return x / maxf(1.0, n))

## Task 8.2: makers make from real inputs, buyers use goods up, supply
## flows over open routes; cutting supply starves the next link, which
## recovers when it opens; a 50-hour soak stays inside the balance doc.
func test_production():
	var mk = g.market
	var db = g.db
	var iw: int = db.system_by_key("ironwake")
	var ci: int = db.system_by_key("cinder")
	var em: int = db.system_by_key("ember")
	var hv: int = db.system_by_key("haven")
	var ab: int = db.system_by_key("abandoned_works")
	ok(mk.recipe(iw, "bulkore").is_empty() and mk.recipe(ci, "alloys") == ["bulkore"], "raw ore is mined from nothing; Cinder makes alloys from bulk ore")
	ok(mk.recipe(ci, "plating").has("alloys") and mk.recipe(ab, "alloys").is_empty(), "plating needs alloys; the salvage yard strips wrecks")
	# every maker of a made good uses at least one input (except salvage)
	var bare := []
	for si in range(db.systems.size()):
		if si == ab:
			continue
		for k in g.merchant.profile(si).produces:
			if str(g.merchant.GOODS[k].cat) != "raw" and mk.recipe(si, k).is_empty():
				bare.append("%s %s" % [db.systems[si].key, k])
	ok(bare.is_empty(), "every made good is made from something (%s)" % [bare])
	# making uses inputs: Cinder cut off, alloys shelf empty
	var cut: Array = []
	for r in g.routes.touching(ci):
		cut.append(str(r.id))
		g.routes.blockade(str(r.id), 1.0e6)
	var d: Dictionary = mk.inv(ci)
	d.alloys = 0.0
	d.bulkore = mk.target(ci, "bulkore") * 2.0
	var ore0: float = d.bulkore
	var pl0: float = d.plating
	mk.sim(60.0)
	ok(d.alloys > 0.0 and d.bulkore < ore0, "making alloys uses up bulk ore")
	ok(d.alloys + 2.0 * maxf(0.0, d.plating - pl0) <= ore0 - d.bulkore + 0.01, "never more made than its inputs allow")
	# cut the supply line: Cinder's ore runs out, its alloy works stop
	_mk_run(3 * 3600)
	ok(not mk.short(ci, "alloys").is_empty() and mk.short(ci, "alloys")[0] == "bulkore", "cut off, Cinder's alloy works stop for want of ore")
	ok(mk.stock_text(ci, "alloys").contains("no bulk ore"), "the trade terminal says so (%s)" % mk.stock_text(ci, "alloys"))
	ok(mk.factor(ci, "bulkore") > 1.3, "and ore is dear there (%.2f)" % mk.factor(ci, "bulkore"))
	for id in cut:
		g.routes.lift(id)
	_mk_run(2400)
	var rec: Array = _mk_mean([[ci, "bulkore"]], 1200)
	ok(mk.short(ci, "alloys").is_empty() and rec[0] < 1.15, "open the routes and it recovers (%.2f)" % rec[0])
	ok(mk.source(ci, "bulkore") == iw or mk.factor(ci, "bulkore") <= 1.0, "ore comes from Ironwake next door")
	# Ironwake's mines down for 2 h: ore dearer at Cinder within 30 min
	var f0: float = mk.factor(ci, "bulkore")
	mk.disrupt(iw, 7200.0)
	ok(mk.is_down(iw) and mk.stock_text(iw, "bulkore").contains("works down"), "a disrupted system's works stop")
	_mk_run(1800)
	ok(mk.factor(ci, "bulkore") > f0 + 0.15, "with Ironwake down, ore at Cinder rises within 30 min (%.2f to %.2f)" % [f0, mk.factor(ci, "bulkore")])
	ok(mk.source(ci, "bulkore") != iw, "and comes from further off")
	_mk_run(5400 + 2400)
	rec = _mk_mean([[ci, "bulkore"]], 1200)
	ok(not mk.is_down(iw) and rec[0] < maxf(f0, 1.0) + 0.1, "back within an hour of the mines reopening (%.2f)" % rec[0])
	# every ore mine down: the chain starves link by link
	for s2 in [iw, em, hv]:
		mk.disrupt(s2, 1.0e6)
	var a0: float = mk.factor(ci, "alloys")
	_mk_run(2 * 3600)
	ok(mk.factor(ci, "bulkore") > 1.5 and mk.factor(ci, "alloys") > a0 + 0.3, "no ore anywhere: ore and then alloys run short (%.2f, %.2f)" % [mk.factor(ci, "bulkore"), mk.factor(ci, "alloys")])
	ok(g.S.inventory.down.has(str(iw)), "disruptions are saved")
	for s2 in [iw, em, hv]:
		mk.restore(s2)
	_mk_run(3 * 3600 - 1200)
	rec = _mk_mean([[ci, "bulkore"], [ci, "alloys"]], 1200)
	# 8.3: with lots in transit an industrial buyer runs a little under target
	ok(rec[0] < 1.15 and rec[1] < 1.15, "and the chain recovers (%.2f, %.2f)" % [rec[0], rec[1]])
	# soak: 50 accelerated hours (balance doc section 6)
	var neg := false
	var streak := {}
	var worst := 0.0
	var dt := 600.0
	for i in range(int(50.0 * 3600.0 / dt)):
		_mk_run(dt, 120.0)
		for si in range(db.systems.size()):
			for k in mk.inv(si):
				var st_k: float = mk.inv(si)[k]
				neg = neg or st_k < 0.0
				var f: float = mk.factor(si, k)
				var key := "%d:%s" % [si, k]
				if f <= mk.FLOOR + 0.001 or f >= mk.CEIL - 0.001:
					streak[key] = float(streak.get(key, 0.0)) + dt
					worst = maxf(worst, streak[key])
				else:
					streak[key] = 0.0
	var fs: Array = []
	for si in range(db.systems.size()):
		for k in mk.inv(si):
			fs.append(mk.factor(si, k))
	fs.sort()
	var med: float = fs[fs.size() / 2]
	ok(not neg, "soak: no stock ever goes negative")
	ok(med >= 0.8 and med <= 1.25, "soak: median price within 0.8-1.25x (%.2f)" % med)
	ok(worst <= 5.0 * 3600.0, "soak: nothing stuck at the floor or ceiling for over 5 h (%.1f h)" % (worst / 3600.0))


# ------------------------------------------- freight flows and traffic (8.3)

## Task 8.3: goods move between systems as lots in transit, chosen by
## price gaps; a hauler carries its lot and losing the hauler loses the lot;
## each lot lands once whichever sim level moves it; piracy on a route
## raises prices downstream; blockades cause shortages.
func test_freight():
	var mk = g.market
	var tf = g.traffic
	var db = g.db
	var iw: int = db.system_by_key("ironwake")
	var ci: int = db.system_by_key("cinder")
	var em: int = db.system_by_key("ember")
	_mk_run(1800)
	ok(not mk.freight().is_empty(), "goods are in transit between systems (%d lots)" % mk.freight().size())
	var bad := 0
	for f in mk.freight():
		if mk.role(int(f.from), str(f.k)) != "sell" or mk.role(int(f.to), str(f.k)) != "buy" or float(f.n) < 1.0:
			bad += 1
	ok(bad == 0, "every lot runs from a maker to a buyer")
	# price gaps: Ironwake next door is dear, Ember two jumps off is cheap
	mk.st().freight = []
	mk._next = {}
	mk.inv(ci).bulkore = 0.0
	mk.inv(iw).bulkore = mk.target(iw, "bulkore") * 0.3
	mk.inv(em).bulkore = mk.target(em, "bulkore")
	mk.sim(1.0)
	ok(mk.source(ci, "bulkore") == em and mk.inbound(ci, "bulkore") > 0.0, "a buyer orders where the price gap is best (Ember over a drained Ironwake)")
	var lot0: Dictionary = mk.freight().filter(func(f): return int(f.to) == ci)[0]
	ok(float(lot0.eta) - float(lot0.t0) > mk.transit(1.0), "two jumps take longer than one (%.0f s)" % (float(lot0.eta) - float(lot0.t0)))
	ok(not (lot0.via as Array).is_empty(), "a lot knows the routes it crosses (%s)" % [lot0.via])
	# a lot lands once, whoever moves it
	mk.st().freight = []
	var s0: float = mk.stock(ci, "bulkore")
	var f1: Dictionary = mk.ship(iw, ci, "bulkore", 20.0)
	ok(mk.in_transit("bulkore") == 20.0, "a shipped lot is in transit, in no store")
	var got: float = mk.deliver(int(f1.id))
	ok(is_equal_approx(got, 20.0) and is_equal_approx(mk.stock(ci, "bulkore"), s0 + 20.0), "delivered, it lands in the buyer's store")
	ok(mk.deliver(int(f1.id)) == 0.0 and mk.lose(int(f1.id)) == 0.0, "and never lands or is lost twice")
	# a hauler carries its lot
	tf.step(0.0)
	var home: int = tf.station_in(iw)
	var dest: int = tf.station_in(ci)
	var a: Dictionary = {}
	for x in tf.agents:
		if str(x.role) == "hauler" and not x.has("lead") and not x.get("raided", false):
			a = x
			break
	ok(home >= 0 and dest >= 0 and not a.is_empty(), "Ironwake and Cinder have stations, and there is a hauler")
	if a.is_empty() or home < 0 or dest < 0:
		return
	a.home = home
	var f2: Dictionary = mk.ship(iw, ci, "bulkore", 30.0)
	g.S.play_time = float(g.S.play_time) + 1.0
	tf.plan(a)
	ok(int(a.get("fid", -1)) == int(f2.id) and int(f2.hauler) == int(a.id) and int(a.dest) == dest, "a docked hauler at Ironwake takes the lot to Cinder")
	ok(int(a.items.get("goods:bulkore", 0)) == 30 and str(a.task).contains("Bulk ore".to_lower()), "its hold is the lot (%s)" % a.task)
	# the abstract sim does not land a carried lot on time; the hauler does
	var s1: float = mk.stock(ci, "bulkore")
	g.S.play_time = float(f2.eta) + 1.0
	mk.sim(1.0)
	ok(not mk.lot(int(f2.id)).is_empty(), "a carried lot waits for its hauler")
	var s2: float = mk.stock(ci, "bulkore")
	a.plan = []
	a.leg = {"k": "dock", "wi": dest, "t": 100.0, "dur": 1.0, "swap": true}
	tf.tick(a, 1.0, -1)
	ok(mk.lot(int(f2.id)).is_empty() and mk.stock(ci, "bulkore") >= s2 + 29.0, "docked at Cinder, the hauler hands the lot over (%.0f to %.0f)" % [s2, mk.stock(ci, "bulkore")])
	ok(not (a.items as Dictionary).has("goods:bulkore"), "and carries none of it home")
	# a lost hauler loses its lot
	mk.st().freight = []
	var f3: Dictionary = mk.ship(iw, ci, "bulkore", 25.0)
	var lost0: float = float(mk.st().lost.get("bulkore", 0.0))
	a.leg = {"k": "dock", "wi": home, "t": 0.0, "dur": 60.0}
	a.plan = []
	tf.plan(a)
	ok(int(a.get("fid", -1)) == int(f3.id), "another hauler run")
	tf.remove(a)
	ok(mk.lot(int(f3.id)).is_empty() and is_equal_approx(float(mk.st().lost.bulkore) - lost0, 25.0), "destroying the hauler destroys its cargo")
	g.S.play_time = float(g.S.play_time) + 1.0e4
	var s3: float = mk.stock(ci, "bulkore")
	mk._arrive([])
	ok(is_equal_approx(mk.stock(ci, "bulkore"), s3), "and it never arrives")
	# a rebuilt fleet (a load) leaves every lot to the abstract sim
	var f4: Dictionary = mk.ship(iw, ci, "bulkore", 10.0)
	f4.hauler = 12345
	tf.build()
	ok(int(f4.hauler) == -1, "traffic rebuilt on load carries no lot twice")
	ok(g.S.inventory.freight.has(f4), "lots in transit are saved")
	mk.st().freight = []
	# piracy on Ironwake-Cinder raises ore prices at Cinder
	var rid := str(g.routes.between(iw, ci).id)
	var snap: Dictionary = g.S.inventory.duplicate(true)
	var t0: float = float(g.S.play_time)
	mk._game = null
	_mk_run(1800)
	var calm: Array = _mk_mean([[ci, "bulkore"]], 3600)
	g.S.inventory = snap.duplicate(true)
	g.S.play_time = t0
	mk._game = null
	mk.raid(rid, 1.0e6)
	ok(mk.raided(rid), "pirates on the Ironwake-Cinder route")
	_mk_run(1800)
	var hit: Array = _mk_mean([[ci, "bulkore"]], 3600)
	ok(hit[0] > calm[0] + 0.1, "piracy on the route raises ore prices downstream at Cinder (%.2f to %.2f)" % [calm[0], hit[0]])
	ok(float(mk.st().lost.get("bulkore", 0.0)) > 0.0, "the pirates took ore")
	mk.end_raid(rid)
	# a blockade: no lot crosses it
	g.routes.blockade(rid, 1.0e6)
	mk.st().freight = []
	_mk_run(1800)
	var through: int = mk.freight().filter(func(f): return (f.via as Array).has(rid)).size()
	ok(through == 0, "no lot crosses a blockaded route")
	g.routes.lift(rid)

## Galaxy 8.4: ore is priced by region on top of the global market.
## Galaxy 8.6: faction plots are concessions you licence; deposits wear as
## they are mined and recover, and never below the floor.
func test_concessions():
	var pp = g.plots
	var cl = g.claims
	var wi := -1
	var k := -1
	var vw := -1
	var vk := -1
	var un0 := int(g.S.unlocked)
	var open0 = g.S.open_systems.duplicate(true)
	for key in ["anvil", "vharr_hive"]:
		var si: int = g.db.system_by_key(key)
		var w := int(g.db.systems[si].first)
		g.S.unlocked = maxi(int(g.S.unlocked), w + 1)
		g.progress.open_system(si)
		g.rocks.ensure(w)
		for s in range(cl.SECTORS):
			var o: String = cl.owner(w, s)
			if o == "rust" and wi < 0:
				wi = w
				k = s
			elif o == "vharr" and vw < 0:
				vw = w
				vk = s
	ok(wi >= 0, "a Rustbanner concession to test with")
	var cr0: float = float(g.S.credits)
	var st0: float = g.factions.standing("rust")
	var t0: float = float(g.S.play_time)
	g.S.standing["rust"] = 0.0
	g.S.credits = 1e7
	pp.st().dep = {}
	pp.st().lic = {}
	ok(pp.concession(wi, k) and pp.illegal(wi, k) and not cl.can_mine(wi, cl.centre(wi, k)), "a Clan plot is a concession: mining it unlicensed is illegal")
	var fee0: float = pp.licence_fee(wi, k)
	ok(fee0 > 0.0 and pp.licence_lock(wi, k) == "", "a Neutral pilot can buy its licence (%d CR)" % fee0)
	ok(pp.buy_licence(wi, k) and pp.licensed(wi, k), "licence bought")
	ok(is_equal_approx(float(g.S.credits), 1e7 - fee0), "the fee is paid")
	ok(pp.has_rights(wi, k) and not pp.illegal(wi, k) and cl.can_mine(wi, cl.centre(wi, k)), "a licence gives rights: legal mining and drones may work it")
	g.S.play_time = t0 + pp.LIC_TIME + 1.0
	ok(not pp.licensed(wi, k) and pp.illegal(wi, k), "the licence runs out")
	g.S.play_time = t0
	pp.st().lic = {}
	g.S.standing["rust"] = -30.0
	ok(pp.licence_lock(wi, k) != "", "an Unfriendly Clan won't licence you")
	g.S.standing["rust"] = 60.0
	ok(pp.licence_fee(wi, k) < fee0, "a Friendly one charges less")
	g.S.standing["rust"] = 0.0
	if vw >= 0:
		ok(pp.licence_lock(vw, vk).contains("never"), "the Swarm never sells mining rights")
	ok(not pp.concession(0, 0), "home plots are not concessions")
	# depletion and its floor
	ok(is_equal_approx(pp.richness(wi, k), 1.0), "a fresh deposit is at full richness")
	pp.deplete(wi, k, 100.0)
	var w1: float = pp.wear(wi, k)
	ok(w1 > 0.0 and pp.richness(wi, k) < 1.0, "mining wears the deposit (%.0f%%)" % (pp.richness(wi, k) * 100.0))
	ok(pp.licence_fee(wi, k) < fee0, "a worn concession licenses for less")
	pp.deplete(wi, k, 1e6)
	ok(is_equal_approx(pp.richness(wi, k), pp.RICH_FLOOR), "however hard it is mined, the deposit stops at the floor (%.0f%%)" % (pp.richness(wi, k) * 100.0))
	g.S.play_time = t0 + pp.DEP_HALF
	ok(absf(pp.wear(wi, k) - 0.5) < 0.01, "half the wear recovers in %d h" % int(pp.DEP_HALF / 3600.0))
	g.S.play_time = t0 + pp.DEP_HALF * 10.0
	pp._tidy()
	ok(pp.richness(wi, k) > 0.99 and pp.st().dep.is_empty(), "left alone it recovers fully and drops out of the save")
	g.S.play_time = t0
	# the economy: a worked-out mining system still puts ore on the market
	var mk = g.market
	var iw: int = g.db.system_by_key("ironwake")
	ok(mk.role(iw, "bulkore") == "sell", "Ironwake mines bulk ore")
	var keep: Dictionary = mk.st().stock.duplicate(true)
	mk.inv(iw).bulkore = 0.0
	mk.sim(300.0)
	var fresh: float = mk.stock(iw, "bulkore")
	mk.st().stock = keep.duplicate(true)
	for w in range(mini(g.S.worlds.size(), g.db.planets.size())):
		if g.db.system_of(w) == iw:
			for s in range(cl.SECTORS):
				pp.deplete(w, s, 1e6)
	ok(is_equal_approx(pp.yield_si(iw), pp.RICH_FLOOR), "every Ironwake plot worked out: its mines run at the floor (%.2f)" % pp.yield_si(iw))
	mk.inv(iw).bulkore = 0.0
	mk.sim(300.0)
	var worn: float = mk.stock(iw, "bulkore")
	ok(worn > 0.0 and worn < fresh, "worked-out mines still put ore on the market, only slower (%.0f vs %.0f)" % [worn, fresh])
	g.S.play_time = t0 + pp.DEP_HALF * 12.0
	ok(pp.yield_si(iw) > 0.99, "and recover to full output (%.2f)" % pp.yield_si(iw))
	mk.st().stock = keep
	pp.st().dep = {}
	pp.st().lic = {}
	pp.st().fees = 0.0
	g.S.play_time = t0
	g.S.credits = cr0
	g.S.standing["rust"] = st0
	g.S.unlocked = un0
	g.S.open_systems = open0

func test_ore_regions():
	var e = g.economy
	var mk = g.market
	var ci: int = g.db.system_by_key("cinder")
	var prime: int = g.db.system_by_key("concord_prime")
	var iw: int = g.db.system_by_key("ironwake")
	var wc: int = g.universe.station_planet(ci)
	var wp: int = g.universe.station_planet(prime)
	var wi: int = g.universe.station_planet(iw)
	var ore := -1
	for i in range(g.db.res_count):
		if g.db.is_money(i):
			ore = i
			break
	ok(ore >= 0, "a money ore to test with")
	# same world modifiers everywhere so only the region differs
	for w in [wc, wp, wi]:
		g.S.worlds[w].structures = []
		g.S.worlds[w].demand = []
	ok(e.region(wc) > 1.1 and is_equal_approx(e.region(wp), 1.0) and e.region(wi) < 0.95, "Cinder's foundries pay a premium for ore, Concord Prime the plain rate, Ironwake's miners less (%.2f, %.2f, %.2f)" % [e.region(wc), e.region(wp), e.region(wi)])
	ok(e.price(ore, wc) > e.price(ore, wp), "Cinder pays more for raw ore than Concord Prime (%d vs %d CR)" % [e.price(ore, wc), e.price(ore, wp)])
	# a foundry short of ore pays more; a flooded one less
	var d: Dictionary = mk.inv(ci)
	var keep: float = float(d.bulkore)
	var r0: float = e.region(wc)
	d.bulkore = 1.0
	ok(e.region(wc) > r0 + 0.1, "a foundry starved of ore pays more (%.2f vs %.2f)" % [e.region(wc), r0])
	d.bulkore = mk.cap(ci)
	ok(e.region(wc) < r0 and e.region(wc) >= 1.0, "a full ore yard pays less, never below the plain rate (%.2f)" % e.region(wc))
	d.bulkore = keep
	# selling still saturates the global market on top of the region
	var p0: float = e.price(ore, wc)
	e.sell(ore, 2000, wc)
	ok(e.price(ore, wc) < p0, "selling a lot still lowers the price")
	ok(e.region_note(ci).begins_with("Ore pays +") and e.region_note(iw).find("glutted") >= 0 and e.region_note(prime).find("plain") >= 0, "the market tab says why")
	ok(g.ui.w_galaxy.ore_text(ci).begins_with("Pays more") if g.ui.get("w_galaxy") != null else true, "the map panel shows the ore rate")

## Galaxy 8.5: every cargo contract points at a real need, and its load is
## real stock that leaves the maker and fills the buyer.
func test_contract_sources():
	var m = g.merchant
	var mk = g.market
	var iw: int = g.db.system_by_key("ironwake")
	var ci: int = g.db.system_by_key("cinder")
	var open0: Dictionary = g.S.open_systems.duplicate()
	for si in range(g.db.systems.size()):
		g.progress.open_system(si)
	mk._game = null
	_mk_run(1800)
	g.travel(g.universe.station_planet(iw))
	g.S.player = Vector2(0, 60)
	ok(m.docked() and m.here_si() == iw, "docked at Ironwake")
	g.ship.st.cap = 400
	m.st().hold = {}
	m.st().jobs = []
	m.st().offers = {}
	var list: Array = m.offers(iw)
	var plain: Array = list.filter(func(o): return not o.has("sig") and not o.has("contact") and not o.has("sup"))
	ok(not plain.is_empty(), "Ironwake posts cargo contracts (%d)" % plain.size())
	var bad := 0
	for o in plain:
		var k := str(o.res)
		if not m.is_econ(o) or mk.role(iw, k) != "sell" or mk.role(int(o.to), k) != "buy" or m.need_text(o) == "":
			bad += 1
	ok(bad == 0, "every run carries a good Ironwake makes to a station that buys it, and says why it is needed")
	for o in list.filter(func(o): return o.has("sig") and m.is_econ(o)):
		ok(mk.role(iw, str(o.res)) == "sell" and mk.role(int(o.to), str(o.res)) == "buy", "a signature run of real freight runs maker to buyer")
	# the most urgent need comes first: Cinder's foundry with an empty ore yard
	mk.st().freight = mk.freight().filter(func(f): return int(f.to) != ci)
	mk.inv(ci).bulkore = 0.0
	var needs: Array = m.needs_from(iw)
	ok(not needs.is_empty() and int(needs[0].to) == ci and str(needs[0].k) == "bulkore", "a starved buyer tops the list (%s)" % [needs.slice(0, 1)])
	ok(mk.need_text(ci, "bulkore").find("no supply is coming") >= 0, "the board says its supply is cut")
	# urgency pays: the same run to a starved yard pays more than to a full one
	var rs = m.rng.state
	var hot: Dictionary = m.make_offer(iw, ci, "bulkore", 30)
	m.rng.state = rs
	mk.inv(ci).bulkore = mk.target(ci, "bulkore")
	var calm: Dictionary = m.make_offer(iw, ci, "bulkore", 30)
	ok(float(hot.pay) > float(calm.pay), "a starved buyer pays more for the run (%d vs %d CR)" % [int(hot.pay), int(calm.pay)])
	# a full buyer posts nothing, and its posted run is withdrawn
	mk.inv(ci).bulkore = mk.cap(ci)
	ok(mk.need(ci, "bulkore") == 0.0 and m.needs_from(iw).filter(func(x): return int(x.to) == ci and str(x.k) == "bulkore").is_empty(), "a full store needs nothing")
	m.st().offers[str(iw)] = [hot]
	m.offers(iw)
	ok(not m.st().offers[str(iw)].has(hot), "a run whose buyer has filled up is withdrawn from the board")
	# accepting loads real stock out of Ironwake; delivering fills Cinder
	mk.inv(ci).bulkore = 0.0
	mk.st().freight = mk.freight().filter(func(f): return int(f.to) != ci)
	m.st().offers = {}
	m.rng.state = rs
	var run: Dictionary = m.make_offer(iw, ci, "bulkore", 30)
	run.twist = ""
	run.tier = 0
	m.st().offers[str(iw)] = [run]
	var s0: float = mk.stock(iw, "bulkore")
	ok(m.accept(int(run.id)), "the run is accepted")
	ok(is_equal_approx(mk.stock(iw, "bulkore"), s0 - int(run.n)), "the load leaves Ironwake's store (%.0f to %.0f)" % [s0, mk.stock(iw, "bulkore")])
	ok(mk.contracted(ci, "bulkore") == float(run.n), "the load counts toward Cinder's need")
	var want0: float = mk.need(ci, "bulkore")
	m.st().jobs[0].n = 0
	var want_no: float = mk.need(ci, "bulkore")
	m.st().jobs[0].n = int(run.n)
	ok(want_no - want0 >= float(run.n) - 0.5, "so nobody posts or orders it twice")
	g.travel(g.universe.station_planet(ci))
	g.S.player = Vector2(0, 60)
	var c0: float = mk.stock(ci, "bulkore")
	m.step_jobs()
	ok(m.st().jobs.is_empty() and is_equal_approx(mk.stock(ci, "bulkore"), c0 + int(run.n)), "delivered, the load fills Cinder's store (%.0f to %.0f)" % [c0, mk.stock(ci, "bulkore")])
	# a lost load is lost to the economy
	g.travel(g.universe.station_planet(iw))
	g.S.player = Vector2(0, 60)
	m.rng.state = rs
	var run2: Dictionary = m.make_offer(iw, ci, "bulkore", 20)
	run2.twist = ""
	run2.tier = 0
	m.st().offers[str(iw)] = [run2]
	m.accept(int(run2.id))
	var lost0: float = float(mk.st().lost.get("bulkore", 0.0))
	g.bus.emit_event("ship_destroyed", {"who": "player"})
	ok(m.st().jobs.is_empty() and is_equal_approx(float(mk.st().lost.get("bulkore", 0.0)) - lost0, float(run2.n)), "a load lost with your ship is lost to the economy")
	# a sold-out maker can't load
	m.rng.state = rs
	var run3: Dictionary = m.make_offer(iw, ci, "bulkore", 20)
	run3.twist = ""
	run3.tier = 0
	m.st().offers[str(iw)] = [run3]
	var keep: float = mk.stock(iw, "bulkore")
	mk.inv(iw).bulkore = 2.0
	ok(not m.accept(int(run3.id)) and m.st().jobs.is_empty(), "a sold-out maker can't load the run")
	mk.inv(iw).bulkore = keep
	# ore orders name the works that most need ore
	mk.inv(ci).bulkore = 0.0
	var cl: int = g.economy.ore_client()
	ok(cl >= 0 and g.economy.region_si(cl) >= g.economy.region_si(ci) - 0.001, "ore orders go to the works shortest of ore (%s)" % g.universe.station_name(maxi(cl, 0)))
	g.S.open_systems = open0
	m.st().offers = {}
	m.st().jobs = []
	g.ship.st.cap = 40
	g.travel(0)
	g.S.player = Vector2(0, 60)

# --------------------------------------------------- big entrances

func test_entrances():
	var en = g.entrances
	var m: Dictionary = g.mothers.by_id("ship:concord")
	g.S.current = int(m.wi)
	var p: Vector2 = g.mothers.pos(int(m.wi), "ship")
	g.S.player = p + Vector2(0, 9000)
	ok(en.due().is_empty(), "nothing makes an entrance from far away")
	g.S.player = p + Vector2(0, 1500)
	ok(str(en.due().get("id", "")) == "ship:concord", "a mothership you never saw is due an entrance")
	en.step(0.1)
	ok(not en.seen("ship:concord"), "not the moment you arrive")
	for i in range(30):
		en.step(0.1)
	ok(en.seen("ship:concord") and en.due().is_empty(), "then once, and never again")
	# while one plays: the camera is its own, the world slow, nothing hurts
	en.cur = {"id": "x", "still": false, "room": null, "at": func(): return p, "r": 1700.0, "col": Color.WHITE}
	en.t = 3.0
	ok(en.on() and en.leads() and en.time_scale() < 0.5, "it slows the world down")
	ok(not g.pilot.take_hit(50.0, p, "vharr"), "and you can't be hit")
	ok(en.zoom(1.0) < float(g.zoom_target), "the camera pulls back")
	var half: Vector2 = g.view_world() * 0.5
	var off: Vector2 = (en.focus(g.S.player) - (g.S.player as Vector2)).abs()
	ok(off.x < half.x and off.y < half.y, "with you still in the picture")
	en.t = en.LAST + en.BACK_T
	ok(not en.on() and is_equal_approx(en.time_scale(), 1.0) and en.focus(g.S.player) == g.S.player, "then you have it all back")
	en.cur["still"] = true
	en.t = 3.0
	ok(not en.on() and not en.leads() and en.time_scale() == 1.0, "reduced motion leaves the camera and the clock alone")
	en.clear()
	# the Vharr fleet, the first time you meet it
	t.fresh()
	var si: int = g.db.system_of(int(g.S.current))
	var gs: Dictionary = g.galaxy.state()
	gs.contested[str(si)] = {"att": "vharr", "def": str(g.galaxy.owner(si)), "s": 130.0, "from": si, "t": 0.0}
	gs.strength[str(si)] = 125.0
	var e: Dictionary = g.gevents.open(si)
	e["giants"] = false            # a mothership in it would come first
	g.S.player = e.p + Vector2(1100, 0)
	g.battle.step(e, 0.1)
	var d: Dictionary = en.due()
	ok(str(d.get("id", "")) == "fleet:vharr" and str(d.get("line", "")) != "", "the Vharr fleet makes an entrance, with a voice on the radio")
	en.start(d)
	ok(str(en.due().get("id", "")) != "fleet:vharr", "once")
	# great stations: not where you begin, each other one the first time
	t.fresh()
	en.clear()
	en.step(0.1)
	var home := "station:" + str(g.db.systems[g.db.system_of(int(g.S.current))].key)
	ok(en.seen(home), "the station you begin at is no surprise")
	for i in range(g.db.systems.size()):
		if str(g.db.systems[i].key) == "concord_prime":
			g.S.current = g.universe.station_planet(i)
	g.S.player = (g.exchange.spots(int(g.S.current))[0] as Vector2) + Vector2(0, 1400)
	d = en._station(int(g.S.current))
	ok(str(d.get("id", "")) == "station:concord_prime" and str(d.name) != "" and str(d.snd) == "concord", "a great station makes an entrance (%s)" % str(d.get("name", "none")))
	en.start(d)
	ok(en._station(int(g.S.current)).is_empty(), "once as well")

# --------------------------------------------------- motherships, war bases

func test_motherships():
	var m = g.mothers
	var ex = g.exchange
	var list: Array = m.all()
	ok(list.size() == 6, "each war faction has a mothership and a war base")
	for x in list:
		ok(g.galaxy.owner(int(x.si)) == str(x.fac), "%s starts in its faction's space" % x.name)
		var wi := int(x.wi)
		var rg: Dictionary = g.rocks.ring(wi)
		var p: Vector2 = m.pos(wi, str(x.kind))
		x["p"] = p
		var pt: Dictionary = m.port(x)
		var lim: float = float(rg.out) + g.ship.BORDER_MARGIN - 200.0
		ok((pt.entry as Vector2).distance_to(rg.c) < lim and p.distance_to(rg.c) > float(rg.out) + 1000.0, "%s stands clear of the belt, its lane inside the border" % x.name)
		ok(g.gates.of_system(int(x.si)).all(func(gt): return absf(gt.p.y - p.y) > 420.0 or absf(gt.p.x - p.x) > 1480.0), "and clear of the jump gates")
		var hw: float = float(m.layout(str(x.model)).harbour.half)
		var blocked := false
		for f in range(11):
			var q: Vector2 = (pt.entry as Vector2).lerp(pt.bay, f / 10.0)
			for b in m.layout(str(x.model)).solid:
				blocked = blocked or q.distance_to(p + Vector2(b[0], b[1])) < float(b[2]) + 20.0
		ok(not blocked and hw > 100.0, "the way into its harbour is open")
		for k in range(8):
			ok(ResourceLoader.exists("res://assets/voxel/%s_%d.png" % [x.model, k]), "its model is there")
	# docking: in by the lane, through its hangar and halls, out by its mouth
	var rust: Dictionary = m.by_id("ship:rust")
	g.S.current = int(rust.wi)
	var pt: Dictionary = m.ports(int(rust.wi)).filter(func(q): return str(q.mother) == "ship:rust")[0]
	g.S.player = pt.entry
	ok(str(ex.port_here().get("mother", "")) == "ship:rust", "at its beacon you can dock")
	ok(ex.dock(ex.port_here()) and ex.in_hangar() and str(ex.node.opts.region) == "clans", "you land in a Clan hangar")
	ok(ex.to_concourse() and str(ex.node.opts.label) == "OLD THUNDER", "and its lift goes up into the ship")
	ex.undock()
	if ex.in_hangar():
		ex.node.start_launch()
		ex.launch_done()
	ok(not ex.inside() and (g.S.player as Vector2).distance_to(pt.door) < 200.0, "you launch from its own mouth")
	# following the front
	g.S.current = 0
	var s: Dictionary = g.gsim.gs()
	var mine: Array = g.gsim.systems_of("rust").filter(func(q): return int(q) != int(rust.si))
	var to := int(mine[0])
	s.contested[str(to)] = {"att": "vharr", "def": "rust", "s": 90.0, "from": 0, "t": 0.0}
	m.st().ship.rust.at = g.news.now() - 5000.0
	var base0 := int(m.st().base.rust)
	m.strategy()
	ok(int(m.by_id("ship:rust").si) == to, "a mothership jumps to the system under attack")
	ok(int(m.st().base.rust) == base0, "a war base never moves")
	s.contested.erase(str(to))
	m.strategy()
	ok(int(m.by_id("ship:rust").si) == to, "and it stays put for a while after a jump")
	m.st().ship.rust.at = g.news.now() - 5000.0
	g.S.current = int(m.by_id("ship:rust").wi)
	s.owner[str(to)] = "vharr"
	m.strategy()
	ok(int(m.by_id("ship:rust").si) == to, "it never leaves while you share its sky")
	g.S.current = 0
	m.strategy()
	ok(int(m.by_id("ship:rust").si) != to, "it leaves a system its faction has lost")
	# a hostile one
	var vh: Dictionary = m.by_id("ship:vharr")
	g.S.current = int(vh.wi)
	g.reputation.change("vharr", -200.0)
	ok(m.refusal(vh) != "", "a hostile faction refuses you")
	pt = m.ports(int(vh.wi)).filter(func(q): return str(q.mother) == "ship:vharr")[0]
	g.S.player = pt.entry
	ok(not ex.dock(pt) and not ex.inside(), "so you can't dock")
	for i in range(100):
		m.step(0.1)
	ok(not m.shots.is_empty(), "and its guns open up if you stay")
	g.S.player = pt.entry + Vector2(9000, 0)
	for i in range(100):
		m.step(0.1)
	ok(m.shots.is_empty() and m.warm < 1.0, "until you leave")
	g.S.current = 0
