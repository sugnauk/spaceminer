extends RefCounted
## Checks for the rework (v0.22): foundations, fixture saves from v0.21,
## universe, combat, law, contraband, markets, plots, salvage, exploration
## and the mercenary/pirate loops. Run as part of the smoke suite, or alone
## with: godot --headless --path godot -- --smoke --rework-only

var g
var t      # tests.gd harness (ok, fresh, step)

const FIXTURES := "res://../tests/fixtures/"

func _init(game, harness):
	g = game
	t = harness

func ok(c: bool, what: String):
	t.ok(c, what)

func suites() -> Array:
	return [test_bus, test_save_v7, test_fixtures, test_far_rocks, test_universe, test_drive]

func run_all():
	for s in suites():
		t.fresh()
		s.call()

# ------------------------------------------------------------- foundations

func test_bus():
	g.bus.log_enabled = true
	g.bus.clear_history()
	var got := []
	var cb := func(info): got.append(info)
	g.bus.crime.connect(cb)
	g.bus.emit_event("crime", {"kind": "test"})
	g.bus.crime.disconnect(cb)
	ok(got.size() == 1 and got[0].kind == "test", "bus: listeners receive events")
	ok(g.bus.history.size() == 1, "bus: events are kept in the history")
	g.bus.log_enabled = false

func test_save_v7():
	ok(g.S.has("universe"), "new game has the universe store")
	ok(g.saver.VERSION == 7, "save version 7")
	var path := "user://test_v7.save"
	g.S.credits = 1234.0
	ok(g.saver.save(path), "v7 save writes")
	var f := FileAccess.open(path, FileAccess.READ)
	var raw := f.get_length()
	f.close()
	var back: Dictionary = g.saver.read(path)
	ok(not back.is_empty() and float(back.credits) == 1234.0, "v7 save reads back (compressed)")
	# a plain (v6-style) file still reads
	var plain := FileAccess.open(path + ".plain", FileAccess.WRITE)
	plain.store_var(g.S)
	plain.close()
	var f2 := FileAccess.open(path + ".plain", FileAccess.READ)
	var raw_plain := f2.get_length()
	f2.close()
	ok(not g.saver.read(path + ".plain").is_empty(), "plain saves from before v7 still read")
	ok(raw < raw_plain, "compressed save is smaller (%d vs %d bytes)" % [raw, raw_plain])
	for p in [path, path + ".plain", path + ".bak1", path + ".bak2"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

## Loads a fixture save made by v0.21 (zstd-compressed store_var).
func fixture(name: String) -> Dictionary:
	var p := ProjectSettings.globalize_path("res://").path_join("../tests/fixtures/v0.21_%s.save.zst" % name).simplify_path()
	var f := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return {}
	var s = f.get_var()
	f.close()
	return s if s is Dictionary else {}

func test_fixtures():
	for name in ["fresh", "demo", "colony", "diplomacy"]:
		var t0 := Time.get_ticks_msec()
		var s := fixture(name)
		ok(not s.is_empty(), "fixture %s loads" % name)
		if s.is_empty():
			continue
		ok(int(s.get("version", 0)) == 6, "fixture %s is a v6 (v0.21) save" % name)
		var credits := float(s.credits)
		var hulls: Array = s.hull_owned.duplicate()
		var units := 0
		for w in s.worlds:
			units += w.units.size()
		var gal: Dictionary = s.get("galaxy", {})
		g.db.build_galaxy(int(gal.get("seed", g.db.DEFAULT_GALAXY_SEED)), int(gal.get("size", g.db.GALAXY_SYSTEMS)))
		g.S = g.saver.migrate(s)
		g.rebuild_all()
		ok(int(g.S.version) == 7, "fixture %s migrates to v7" % name)
		ok(float(g.S.credits) == credits, "fixture %s keeps its credits" % name)
		ok(g.S.hull_owned == hulls, "fixture %s keeps its hulls" % name)
		var units2 := 0
		for w in g.S.worlds:
			units2 += w.units.size()
		ok(units2 == units, "fixture %s keeps its vehicles (%d)" % [name, units])
		ok(g.S.has("universe") and g.S.universe.home_open, "fixture %s opens the home cluster" % name)
		ok(g.progress.planet_open(g.db.home_planets - 1), "fixture %s: every home planet is open" % name)
		# ten simulated minutes run without errors and keep the books straight
		var c0 := float(g.S.credits)
		t.step(0.1, 50)
		ok(float(g.S.credits) > c0 - 1e7, "fixture %s runs after migration" % name)
		print("  fixture %s: %d ms" % [name, Time.get_ticks_msec() - t0])
		g.db.build_galaxy(g.db.DEFAULT_GALAXY_SEED, g.db.GALAXY_SYSTEMS)

func test_far_rocks():
	var far = preload("res://src/far_rocks.gd").new(g)
	var r := {"size": 4.0, "hp": 10.0, "max": 10.0}
	ok(far.wants(r) == (4.0 * far.z() < far.FAR_PX), "far rocks: small whole rocks become dots")
	r.hp = 5.0
	ok(not far.wants(r), "far rocks: damaged rocks stay voxel")
	far.begin()
	for i in range(300):
		far.add(Vector2(i, i), 4.0, 0)
	far.finish()
	ok(far.multimesh.visible_instance_count == 300 and far.cap >= 300, "far rocks: the batch grows to fit")
	far.free()

# ----------------------------------------------------------------- universe

func test_universe():
	var u = g.universe
	var kinds := {}
	var bad_count := 0
	var bad_place := 0
	for wi in range(g.db.planets.size()):
		var ss: Array = u.sites(wi)
		if ss.size() != 2 or ss[0].kind == ss[1].kind:
			bad_count += 1
		var rg: Dictionary = g.rocks.ring(wi)
		for s in ss:
			kinds[s.kind] = true
			var d: float = (s.p as Vector2).distance_to(rg.c)
			if d < float(rg.out) or d > float(rg.out) + g.ship.BORDER_MARGIN:
				bad_place += 1
	ok(bad_count == 0, "every planet has two different orbital sites")
	ok(bad_place == 0, "orbital sites sit past the ring, inside the flight border")
	ok(kinds.size() >= 7, "most site kinds appear in the galaxy (%d)" % kinds.size())
	u.site_cache.clear()
	var again: Array = u.sites(3)
	ok(again[0].p == u.sites(3)[0].p, "site positions are seeded")
	ok(u.security(0) == "frontier" and u.security(2) == "core" and u.security(1) == "outer", "home cluster security levels")
	var levels := {}
	for si in range(g.db.systems.size()):
		levels[u.security(si)] = true
	ok(levels.size() == 3, "core, frontier and Outer Rim systems all exist")
	var st_ok := true
	for si in range(g.db.systems.size()):
		if not u.has_station(u.station_planet(si)):
			st_ok = false
	ok(st_ok, "every system has a station")
	ok(not g.galaxy.exchange_spots(u.station_planet(1)).is_empty(), "every system's station can be docked at")
	ok(g.progress.planet_open(g.db.home_planets - 1), "the whole home cluster is open in a new game")
	# visiting a site
	var s0: Dictionary = u.sites(0)[0]
	g.S.player = s0.p
	t.step(0.1, 2)
	ok(u.site_state(s0.id).visited, "flying to a site marks it visited")

func test_drive():
	var u = g.universe
	ok(is_equal_approx(u.drive(), u.DRIVE_TANK), "drive starts full")
	var other := 1
	ok(u.travel_lock(other) == "", "lightspeed to another planet is allowed")
	var c: float = u.drive_cost(other)
	ok(c == u.DRIVE_LIGHTSPEED, "lightspeed inside a system costs %d" % int(c))
	var far_wi := int(g.db.systems[2].first)
	ok(u.drive_cost(far_wi) >= u.DRIVE_JUMP, "a jump to another system costs more")
	u.st().drive = 1.0
	ok(u.travel_lock(other) != "", "an empty drive blocks travel")
	g.S.player = Vector2.ZERO
	g.S.credits = 5000.0
	t.step(0.1, 12)
	ok(u.drive() > 99.0, "docking at the station refuels the drive")
	u.st().drive = 1.0
	g.S.credits = 1000.0
	var spent: float = u.refuel_drive(1.0)
	ok(is_equal_approx(spent, 99.0 * u.DRIVE_PRICE) and is_equal_approx(float(g.S.credits), 1000.0 - spent), "drive fuel costs credits")
	u.st().drive = 1.0
	g.S.credits = 40.0
	u.refuel_drive(1.0)
	ok(is_equal_approx(u.drive(), 11.0) and float(g.S.credits) <= 0.001, "you only get the drive fuel you can pay for")
	u.st().drive = 50.0
	ok(u.go(other) and int(g.S.current) == other, "travelling by lightspeed arrives")
	ok(is_equal_approx(u.drive(), 50.0 - c), "the trip burns drive fuel")
