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
	return [test_bus, test_save_v7, test_fixtures, test_far_rocks, test_universe, test_drive, test_pilot, test_sites_combat, test_dogfight, test_law, test_law_cards, test_contraband, test_merchant, test_plots, test_salvage, test_orbit_junk, test_explore, test_merc, test_pirate, test_career_ui, test_base, test_personal, test_ground, test_ground_tactics, test_site_layouts, test_cultures_belts, test_ships_v24, test_role_salvage, test_role_smuggler, test_role_crew, test_role_rescue, test_role_bounty, test_role_no_perks, test_showroom_v24, test_inventory, test_damage_model, test_hull_wounds, test_save_migration, test_companions, test_lift_car, test_hangar_scale, test_ship_kits, test_ship_decks, test_gangways, test_ship_ways, test_departures, test_ship_moves, test_room_moves, test_station_floors, test_oruun_quarter, test_crowds, test_sales_hall, test_ship_hall, test_ore_sales, test_home_base, test_station_walk, test_base_custom, test_base_doorways, test_base_shapes, test_base_outside, test_base_armoury, test_base_workshop, test_base_reach, test_base_quarters, test_base_looks, test_base_styles, test_base_relocate, test_base_cargo, test_cargo_sales, test_wristlink, test_decor, test_score, test_score_late, test_audio_mix, test_sound_effects, test_combat_ladder, test_economy_v26, test_starter_mining, test_guided_start, test_guided_table, test_guided_loss, test_reputation_v26, test_bounty_hunters, test_crafting_v26, test_travel_events, test_travel_people, test_controls_v26, test_perf_v026, test_photo_mode, test_codex_v27, test_collisions_v28, test_field_cruise, test_traffic_v28, test_traffic_police_v28, test_no_home_customs, test_ui_kit, test_hub_reachability, test_hub_apps, test_hud_v028, test_kiosk_v28, test_touch_foot_v28, test_touch_flight, test_stage_lifts, test_landings, test_foot_zoom, test_interact_v058, test_lightspeed_v068, test_zoom_out_focus, test_interior_light, test_fish_tank, test_telescope]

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
	ok(g.saver.VERSION == 15 and g.saver.ATLAS_VERSION == 12, "save version 15 (13: packed belts, 14 and 15: new missions in The Hunt and The White Ravager), atlas saves from 12")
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

## Loads a fixture save made by an older release (zstd-compressed
## store_var): v0.21 (save v6) or v0.23.1 (save v9, the release before v0.24).
func fixture(name: String, release := "v0.21") -> Dictionary:
	var p := ProjectSettings.globalize_path("res://").path_join("../tests/fixtures/%s_%s.save.zst" % [release, name]).simplify_path()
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
		ok(int(g.S.version) == g.saver.VERSION, "fixture %s migrates to v%d" % [name, g.saver.VERSION])
		ok(g.base.chosen() and g.base.base_wi() == 0 and g.base.has_hub(0), "fixture %s keeps its base at Terra" % name)
		ok(float(g.S.credits) == credits + float(g.S.get("plans_refund", 0.0)) + float(g.S.ship_ups.refund) + float(g.S.get("route_cr", 0.0)) + float(g.S.get("company_cr", 0.0)), "fixture %s keeps its credits (plus the research and upgrade refunds)" % name)
		ok(g.S.hull_owned == hulls + ([] if hulls.has(g.db.starter) else [g.db.starter]), "fixture %s keeps its hulls (plus the Cruiser, the starter)" % name)
		var units2 := 0
		for w in g.S.worlds:
			units2 += w.units.size()
		ok(units2 == units, "fixture %s keeps its vehicles (%d)" % [name, units])
		ok(g.S.has("universe") and g.S.universe.home_open, "fixture %s opens the home cluster" % name)
		ok(g.progress.planet_open(g.db.home_planets - 1), "fixture %s: every home planet is open" % name)
		ok(g.S.salvage.bps.size() == g.salvage.gear_recipes().size(), "fixture %s keeps every gear recipe (no blueprint gate)" % name)
		ok(g.S.has("pilot") and g.S.has("law") and g.S.has("merchant") and g.S.has("plots"), "fixture %s gains the career stores" % name)
		# ten simulated minutes run without errors and keep the books straight
		var c0 := float(g.S.credits)
		t.step(0.1, 50)
		ok(float(g.S.credits) > c0 - 1e7, "fixture %s runs after migration" % name)
		print("  fixture %s: %d ms" % [name, Time.get_ticks_msec() - t0])
		g.db.build_galaxy(g.db.DEFAULT_GALAXY_SEED, g.db.GALAXY_SYSTEMS)

func test_far_rocks():
	var far = preload("res://src/galaxy/far_rocks.gd").new(g)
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
	ok(u.security(0) == "frontier" and u.security(2) == "core" and u.security(u.outlaw_si()) == "outer", "atlas security levels")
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
	ok(g.progress.planet_open(int(g.db.systems[3].first) + int(g.db.systems[3].count) - 1), "the whole starting region is open in a new game")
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
	var up: float = g.fuel.unit_price(g.db.system_of(int(g.S.current)))
	ok(is_equal_approx(spent, 99.0 * up) and is_equal_approx(float(g.S.credits), 1000.0 - spent), "drive fuel costs credits")
	u.st().drive = 1.0
	g.S.credits = 40.0
	u.refuel_drive(1.0)
	ok(is_equal_approx(u.drive(), 1.0 + 40.0 / up) and float(g.S.credits) <= 0.001, "you only get the drive fuel you can pay for")
	u.st().drive = 50.0
	ok(u.go(other) and int(g.S.current) == other, "travelling by lightspeed arrives")
	ok(is_equal_approx(u.drive(), 50.0 - c), "the trip burns drive fuel")
	ok(u.cooldown() > 0.0 and u.travel_lock(0).begins_with("Lightspeed recharging"), "lightspeed recharges after a trip")
	g.S.play_time = float(g.S.play_time) + u.LIGHTSPEED_COOLDOWN + 1.0
	ok(u.cooldown() == 0.0 and u.travel_lock(0) == "", "and is ready again after the recharge")

# ---------------------------------------------------------- piloted combat

func test_pilot():
	var pl = g.pilot
	var cb = g.combat
	g.S.player = Vector2(2000, 0)
	g.S.facing = 0.0
	ok(is_equal_approx(pl.weapon_mult(), 1.0) and is_equal_approx(pl.engine_mult(), 1.0) and not pl.has_method("add_pip"), "power is even on every system and can't be moved (v0.192)")
	var hull: float = cb.flag_hp()
	var full: float = pl.shield_max()
	pl.take_hit(10.0, Vector2(2100, 0), "rust")
	ok(is_equal_approx(pl.shield("f"), full - 10.0 * pl.evade()) and is_equal_approx(pl.shield("r"), full) and cb.flag_hp() == hull, "a hit from ahead lands on the front shield")
	pl.take_hit(10.0, Vector2(1900, 0), "rust")
	ok(is_equal_approx(pl.shield("r"), full - 10.0 * pl.evade()), "a hit from behind lands on the rear shield")
	pl.take_hit(full + 30.0, Vector2(2100, 0), "rust")
	ok(cb.flag_hp() < hull and cb.flag_hp() > 0.0, "damage past the shield reaches the hull")
	g.S.worlds[int(g.S.current)].warships = []
	for k in pl.SUBSYSTEMS:
		pl.st().sub[k] = 1.0
	pl.st().sh_r = full - 10.0
	for i in range(50):
		pl.step(0.1, false)
	ok(pl.shield("r") > full - 10.0, "shields recharge after a quiet spell (%.0f of %.0f)" % [pl.shield("r"), full])
	# missiles: lock, fire, hit
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	g.S.flag_hp = cb.flag_max()
	var foe: Dictionary = cb.spawn(wi, "rust", "corvette", Vector2(2400, 0))
	foe.aggro = true
	ok(cb.foe_of_player(foe), "an aggressive Rustbanner ship is your enemy")
	ok(pl.engaged() == false, "a ship 400 away does not take over your guns yet")
	for i in range(20):
		pl.update_lock(0.1)
	ok(pl.locked(), "a missile lock builds on the ship ahead")
	var n0: int = int(pl.st().missiles)
	var hp0: float = float(foe.hp) + float(foe.sh)
	ok(pl.fire_missile() and int(pl.st().missiles) == n0 - 1, "firing uses a missile")
	foe.p = Vector2(2400, 0)
	for i in range(40):
		pl.step_missiles(0.05)
		foe.p = Vector2(2400, 0)
	ok(float(foe.hp) + float(foe.sh) < hp0 or not w.warships.has(foe), "the missile hits its target")
	# flares spoof incoming missiles
	pl.clear_missiles()
	for i in range(8):
		pl.launch_missile(Vector2(2600, 0), Vector2.ZERO, -1, 1)
	pl.flare_cd = 0.0
	ok(pl.drop_flares(), "flares drop")
	var spoofed := 0
	for i in range(pl.m_tgt.size()):
		if pl.m_tgt[i] == -2:
			spoofed += 1
	ok(spoofed >= 3, "flares spoof most incoming missiles (%d of 8)" % spoofed)
	pl.clear_missiles()
	# disabled ships can be stripped
	w.warships = []
	var d: Dictionary = cb.spawn(wi, "rust", "gunship", g.S.player + Vector2(20, 0))
	d.aggro = true
	d.disabled = true
	var cr := float(g.S.credits)
	pl.step(0.1, false)
	ok(not w.warships.has(d) and float(g.S.credits) > cr, "flying over a disabled ship strips it for credits")
	# close hostiles take over the trigger from the mining laser
	var e: Dictionary = cb.spawn(wi, "rust", "fighter", g.S.player + Vector2(100, 0))
	e.aggro = true
	ok(pl.engaged(), "a hostile in gun range takes over your weapons")
	w.warships = []
	# ambush
	pl.spring_ambush(wi)
	var amb := 0
	for o in w.warships:
		if o.get("ambush", false):
			amb += 1
	ok(amb >= 2, "an ambush drops raiders near you")
	w.warships = []
	# rearm and repair at a station
	pl.st().missiles = 0
	pl.st().sub.engines = 0.5
	g.S.credits = 10000.0
	pl.docked_rearm = false
	pl.step(0.1, true)
	ok(int(pl.st().missiles) == pl.missiles_max() and pl.sub("engines") == 0.5 and float(g.S.credits) < 10000.0, "docking rearms for credits and leaves repairs to you (v0.24)")
	ok(pl.repair_all() and pl.sub("engines") == 1.0, "the full station repair fixes everything")
	ok(pl.st().med_wi == wi, "docking sets your med bay")
	ok(pl.hud_line().begins_with("SHD"), "the HUD shows shields, power and ordnance")

func test_sites_combat():
	var pl = g.pilot
	var u = g.universe
	var cb = g.combat
	# find a hostile site in the home cluster
	var site: Dictionary = {}
	for wi in range(g.db.home_planets):
		for s in u.sites(wi):
			if s.hostile:
				site = s
				break
		if not site.is_empty():
			break
	ok(not site.is_empty(), "the home cluster has a hostile site")
	if site.is_empty():
		return
	var wi := int(site.wi)
	g.travel(wi)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	g.S.player = site.p + Vector2(600, 0)
	pl.step_sites(wi)
	var n: int = pl.defenders(w, str(site.id))
	ok(n >= 3, "coming close to %s launches its defenders (%d)" % [str(site.name), n])
	var cr := float(g.S.credits)
	for o in w.warships.duplicate():
		if str(o.get("site", "")) == str(site.id):
			cb.destroy(wi, o)
	pl.step_sites(wi)
	ok(pl.site_cleared(str(site.id)) and float(g.S.credits) > cr, "clearing every defender pays a bounty")
	pl.step_sites(wi)
	ok(pl.defenders(w, str(site.id)) == 0, "a cleared site stays quiet")
	g.S.play_time = float(g.S.play_time) + pl.SITE_RESPAWN + 1.0
	ok(not pl.site_cleared(str(site.id)), "defenders return after 20 minutes")
	w.warships = []
	g.travel(0)

# ------------------------------------------------- dogfighting (v0.71)

func test_dogfight():
	var df = g.dogfight
	var cb = g.combat
	var pl = g.pilot
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	df.clear()
	g.S.relaunch = 0.0
	g.S.flag_hp = cb.flag_max()
	g.S.player = Vector2(2000, 0)
	g.S.velocity = Vector2.ZERO
	g.S.facing = 0.0
	for k in pl.SUBSYSTEMS:
		pl.st().sub[k] = 1.0
	# the pip leads a moving target
	var lp: Vector2 = df.lead(Vector2.ZERO, Vector2(300, 0), Vector2(0, 100), df.BOLT_SPEED)
	ok(lp.y > 10.0 and lp.x > 290.0, "the lead marker sits ahead of a crossing ship")
	# your guns fire real shots along the nose
	var foe: Dictionary = cb.spawn(wi, "rust", "corvette", Vector2(2200, 0))
	foe.aggro = true
	var hp0: float = float(foe.hp) + float(foe.sh)
	cb.step_player(wi, 0.05, true)
	ok(df.b_pos.size() > 0, "the trigger fires bolts")
	for i in range(10):
		cb.step_player(wi, 0.05, false)
	ok(float(foe.hp) + float(foe.sh) < hp0, "bolts along the nose hit the ship ahead")
	# ...and miss a ship off to the side
	df.clear()
	foe.p = Vector2(2000, 250)
	hp0 = float(foe.hp) + float(foe.sh)
	for i in range(10):
		cb.step_player(wi, 0.05, i < 3)
		foe.p = Vector2(2000, 250)
	ok(is_equal_approx(float(foe.hp) + float(foe.sh), hp0), "bolts miss a ship you aren't facing")
	w.warships = []
	df.clear()
	# a fighter makes an attack run: turns its nose on you and fires
	var f: Dictionary = cb.spawn(wi, "rust", "fighter", Vector2(2300, 0))
	f.aggro = true
	f.a = PI / 2
	var shots := false
	for i in range(60):
		cb.ai_ship(wi, w, f, 0.05)
		if df.b_own.has(1):
			shots = true
	ok(str(f.state) == "engage" and shots, "an enemy fighter turns in and opens fire")
	# its bolts land on your shields
	df.clear()
	var sh0: float = pl.shield("f") + pl.shield("r")
	df.spawn(Vector2(2100, 0), Vector2(-df.ENEMY_BOLT_SPEED, 0), 1.0, 10.0, 1, "rust")
	for i in range(10):
		df.step(wi, 0.05)
	ok(pl.shield("f") + pl.shield("r") < sh0 or cb.flag_hp() < cb.flag_max(), "enemy bolts hit you")
	# dash: a tap of the afterburner throws the ship sideways
	g.S.energy = 100.0
	df.dash_cd = 0.0
	var kick: Vector2 = df.try_dash(Vector2.UP, 200.0)
	ok(kick.y < -100.0 and float(g.S.energy) < 100.0 and df.try_dash(Vector2.UP, 200.0) == Vector2.ZERO, "a dash kicks the ship sideways and then cools down")
	# stage 2: turret arcs leave blind spots; engines are the weak point
	w.warships = []
	df.clear()
	var cr: Dictionary = cb.spawn(wi, "vharr", "cruiser", Vector2(2000, 600))
	cr.a = 0.0
	var behind: Vector2 = cr.p + Vector2(-200, 0)
	var abeam: Vector2 = cr.p + Vector2(0, 200)
	var bears_behind := false
	var bears_abeam := false
	for hp in df.hardpoints(cr):
		bears_behind = bears_behind or df.in_arc(cr, hp, behind)
		bears_abeam = bears_abeam or df.in_arc(cr, hp, abeam)
	ok(bears_abeam and not bears_behind, "a cruiser's turrets cover its beam but not its stern")
	ok(df.engine_hit(cr, cr.p + Vector2(-df.half(cr).x * 0.9, 0)) and not df.engine_hit(cr, cr.p + Vector2(25, 0)), "hits from astern land on a cruiser's engines")
	cr.sh = 0.0
	var hp1: float = float(cr.hp)
	df.player_hit(wi, cr, 50.0, cr.p + Vector2(-df.half(cr).x * 0.9, 0))
	var eng_loss: float = hp1 - float(cr.hp)
	ok(cb.esub(cr, "engines") < 1.0, "an engine hit wears the engines without aiming at them")
	var hp2: float = float(cr.hp)
	df.player_hit(wi, cr, 50.0, cr.p + Vector2(25, 0))
	ok(eng_loss > hp2 - float(cr.hp), "engine hits do more damage than hits on the bow")
	w.warships = []
	df.clear()
	test_combat_feedback()

## Space combat overhaul stage 1 (combat_fx.gd): hit markers, incoming-hit
## markers and the low-hull warning.
func test_combat_feedback():
	var df = g.dogfight
	var cb = g.combat
	var fx = g.cfx
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	df.clear()
	g.S.relaunch = 0.0
	g.S.flag_hp = cb.flag_max()
	# a shield hit marks blue, a hull hit white, a kill red
	var foe: Dictionary = cb.spawn(wi, "rust", "gunship", g.S.player + Vector2(200, 0))
	df.player_hit(wi, foe, 1.0, foe.p)
	ok(fx.marks.size() == 1 and int(fx.marks[0].k) == 0, "a hit on a shield shows a shield hit marker")
	foe.sh = 0.0
	df.player_hit(wi, foe, 5.0, foe.p)
	ok(fx.marks.size() == 1 and int(fx.marks[0].k) == 1, "a hull hit replaces it with a hull marker")
	df.player_hit(wi, foe, 1e6, foe.p)
	ok(cb.find(w, int(foe.id)).is_empty() and fx.marks.size() == 1 and int(fx.marks[0].k) == 2, "a kill shows the kill marker")
	for i in range(20):
		fx.step(0.05)
	ok(fx.marks.is_empty(), "hit markers fade")
	# your ship hit: a marker points back at the gun
	g.pilot.st().sh_f = 0.0
	g.pilot.st().sh_r = 0.0
	cb.hit_player(5.0, "rust", g.S.player + Vector2(0, -300))
	ok(fx.hurts.size() == 1 and not fx.hurts[0].shield and absf(wrapf(float(fx.hurts[0].ang) + PI / 2, -PI, PI)) < 0.05, "a hull hit marks the side it came from")
	# under 30% hull in a fight: the warning tone
	g.S.flag_hp = cb.flag_max() * 0.2
	var f: Dictionary = cb.spawn(wi, "vharr", "fighter", g.S.player + Vector2(150, 0))
	f.state = "engage"
	var a0 := int(fx.stats.alarms)
	fx.alarm_t = 0.0
	fx.step(0.05)
	ok(fx.low_hull() and int(fx.stats.alarms) == a0 + 1, "low hull in a fight sounds the warning")
	g.S.flag_hp = cb.flag_max()
	w.warships = []
	df.clear()
	test_ship_guns()
	test_enemy_tactics()
	test_ship_abilities()
	test_attack_abilities()
	test_support_abilities()
	test_foe_abilities()
	test_foe_wounds()
	test_foe_parts()
	test_space_boss()
	test_foe_pilots()
	test_gun_heat()
	test_cover()

## Space combat overhaul stage 3 (tactics.gd): wings, breaks, running, aces.
func test_enemy_tactics():
	var df = g.dogfight
	var cb = g.combat
	var tc = g.tactics
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	df.clear()
	g.S.relaunch = 0.0
	g.S.flag_hp = cb.flag_max()
	g.S.player = Vector2(2000, 0)
	g.S.velocity = Vector2.ZERO
	g.S.facing = 0.0
	# a wing: the lowest id leads, the next one flanks
	var a: Dictionary = cb.spawn(wi, "vharr", "fighter", Vector2(2400, 0))
	var b: Dictionary = cb.spawn(wi, "vharr", "fighter", Vector2(2400, 60))
	for s in [a, b]:
		s.aggro = true
		s.state = "engage"
		s.ace_rolled = true
	ok(tc.role(w, a) == "lead" and tc.role(w, b) == "flank", "a wing has a leader and a flanker")
	# the flanker heads for your weaker shield face first
	g.pilot.st().sh_f = -1.0
	g.pilot.st().sh_r = 0.0
	var st := {"t": 0.0, "side": 1.0}
	var fp: Vector2 = tc.run_point(wi, b, st)
	ok(fp != Vector2.INF and fp.x < g.S.player.x, "the flanker swings round to your weak rear shield")
	ok(tc.run_point(wi, a, {"t": 0.0, "side": 1.0}) == Vector2.INF, "the leader comes straight at you")
	g.pilot.st().sh_r = -1.0
	# on its tail with guns firing: it breaks
	df.trigger_held = true
	a.p = g.S.player + Vector2(200, 0)
	ok(tc.threatened(a), "a fighter in your sights while you fire is threatened")
	df.ai.erase(int(a.id))
	var e0 := int(tc.stats.evade)
	for i in range(3):
		df.attack_run(wi, a, 0.05)
	ok(int(tc.stats.evade) > e0 and str(df.ai[int(a.id)].phase) == "evade", "a threatened fighter breaks hard")
	df.trigger_held = false
	# outnumbered: only two of four fighters make runs at you at once
	w.warships = []
	df.clear()
	var pack := []
	for i in range(4):
		var f: Dictionary = cb.spawn(wi, "vharr", "fighter", g.S.player + Vector2.from_angle(i * 1.6) * 600.0)
		f.aggro = true
		f.state = "engage"
		f.ace_rolled = true
		pack.append(f)
	var most := 0
	var waited := 0
	for k in range(200):
		for f in pack:
			df.attack_run(wi, f, 0.05)
		var on := 0
		for f in pack:
			var ph := str(df.ai[int(f.id)].phase)
			on += 1 if ph == "run" or ph == "evade" else 0
			waited += 1 if ph == "hold" else 0
		most = maxi(most, on)
	ok(most <= tc.ATTACKERS and waited > 0, "outnumbered: only %d of 4 attack at once, the rest wait their turn (most %d)" % [tc.ATTACKERS, most])
	var ran := {}
	for k in range(600):
		for f in pack:
			df.attack_run(wi, f, 0.05)
			if str(df.ai[int(f.id)].phase) == "run":
				ran[int(f.id)] = true
	ok(ran.size() == 4, "every fighter in the pack gets its turn")
	# under a quarter hull a ship may run; it spools and jumps out
	w.warships = []
	df.clear()
	var r: Dictionary = cb.spawn(wi, "vharr", "corvette", Vector2(2300, 0))
	tc.run(r, "RUNNING")
	for i in range(int(tc.SPOOL / 0.1) + 5):
		cb.ai_ship(wi, w, r, 0.1)
	ok(cb.find(w, int(r.id)).is_empty() and int(tc.stats.jumped) > 0, "a running ship spools and jumps out")
	# engines under half stop the spool; a mission target never jumps out
	var r2: Dictionary = cb.spawn(wi, "vharr", "corvette", Vector2(2300, 0))
	r2.sub = {"engines": 0.3, "weapons": 1.0, "shields": 1.0}
	tc.run(r2, "RUNNING")
	for i in range(100):
		cb.ai_ship(wi, w, r2, 0.1)
	ok(not cb.find(w, int(r2.id)).is_empty() and tc.spool_frac(r2) == 0.0, "a ship with wrecked engines can't spool its jump")
	var r3: Dictionary = cb.spawn(wi, "vharr", "corvette", Vector2(2300, 0))
	r3.bounty = 3
	tc.run(r3, "RUNNING")
	for i in range(100):
		cb.ai_ship(wi, w, r3, 0.1)
	ok(not cb.find(w, int(r3.id)).is_empty(), "a bounty target runs but can't jump away")
	# morale: a quarter hull triggers the check once
	w.warships = []
	var m: Dictionary = cb.spawn(wi, "vharr", "corvette", Vector2(2300, 0))
	m.hp = cb.hp_cap(m) * 0.2
	tc.check_morale(m)
	ok(m.get("morale_done", false), "a badly hurt ship decides whether to run")
	# aces: tougher, and they turn faster
	var f: Dictionary = cb.spawn(wi, "vharr", "fighter", Vector2(2300, 0))
	var hp_plain: float = cb.hp_cap(f)
	tc.make_ace(f)
	ok(f.has("ace") and cb.hp_cap(f) > hp_plain * 1.5 and tc.turn_k(f) > 1.0, "an ace is tougher and turns faster")
	# heavies fire missile volleys; their point defence downs missiles
	var bs: Dictionary = cb.spawn(wi, "vharr", "battleship", Vector2(2300, 0))
	ok(tc.volley(bs) >= 3 and tc.volley(f) == 1, "heavy ships fire missile volleys")
	var downed := false
	for i in range(200):
		if tc.intercept(w, bs.p + Vector2(50, 0), 0.1):
			downed = true
			break
	ok(downed, "a heavy ship's point defence shoots down missiles")
	w.warships = []
	df.clear()

## Ship special abilities (abilities.gd, v0.192 stage 1): every hull has its
## own, keys 1-3, cooldowns and energy, the six built ones and their hooks.
func test_ship_abilities():
	var ab = g.abilities
	var df = g.dogfight
	var cb = g.combat
	var pl = g.pilot
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	df.clear()
	ab.cds.clear()
	g.S.relaunch = 0.0
	g.S.flag_hp = cb.flag_max()
	g.S.player = Vector2(2000, 0)
	g.S.velocity = Vector2.ZERO
	g.S.facing = 0.0
	# every hull in the game has a list, and every listed ability exists
	var missing: Array = []
	for i in range(g.db.data.HULLS.size()):
		var ks: Array = ab.listed(i)
		var big: bool = str(g.db.hull(i).cls) in ["L", "XL", "X"]
		if ks.is_empty() or ks.size() > 3 or (big and ks.size() != 3):
			missing.append(str(g.db.hull(i).key))
		for k in ks:
			if not ab.DEFS.has(k):
				missing.append(k)
	ok(missing.is_empty(), "every hull has its own abilities, 3 on large ships %s" % str(missing))
	var built: Array = []
	for k in ab.DEFS:
		if ab.DEFS[k].built:
			built.append(k)
	ok(built.size() == ab.DEFS.size(), "stages 1 to 3 build every ability in the plan")
	# keys 1-3 in flight, no clash with anything else in flight
	ok(g.controls.defaults("ability_1", "kb") == g.controls.norm([KEY_1], false) and g.controls.defaults("ability_3", "kb") == g.controls.norm([KEY_3], false), "abilities sit on keys 1, 2 and 3")
	ok(not g.controls.by_id.has("pip_wep"), "power routing keys are gone")
	# the Skiff: Swarm Rockets on key 1
	var skiff := -1
	var talon := -1
	var seeker := -1
	var swift := -1
	var lifeline := -1
	for i in range(g.db.data.HULLS.size()):
		match str(g.db.hull(i).key):
			"skiff": skiff = i
			"talon": talon = i
			"seeker": seeker = i
			"swift": swift = i
			"lifeline": lifeline = i
	g.S.hull_id = skiff
	g.ship.compute()
	g.S.energy = float(g.ship.st.capacitor)
	ok(ab.slots() == ["swarm_rockets"], "the Skiff carries Swarm Rockets")
	var foe: Dictionary = cb.spawn(wi, "vharr", "fighter", g.S.player + Vector2(160, 0))
	var hp0: float = float(foe.hp) + float(foe.sh)
	ok(ab.use(0) and ab.rockets.size() == ab.ROCKETS and float(g.S.energy) < float(g.ship.st.capacitor), "key 1 fires the rockets and spends energy")
	ok(not ab.use(0) and ab.blocked("swarm_rockets").contains("ready in"), "then it cools down")
	for i in range(40):
		ab.step(wi, 0.03)
	var left: Dictionary = cb.find(w, int(foe.id))
	ok(left.is_empty() or float(left.hp) + float(left.sh) < hp0, "rockets home in and hit")
	ok(not ab.use(2), "a slot the ship doesn't have does nothing")
	for i in range(60):
		if ab.cooldown("swarm_rockets") <= 0.0:
			break
		ab.step(wi, 0.5)
	ok(ab.cooldown("swarm_rockets") == 0.0 and ab.ready_pulse.has("swarm_rockets"), "it comes ready again with a pulse")
	# Swift: Vector Dash (shots pass through) and Arc Wave
	w.warships = []
	df.clear()
	g.S.hull_id = swift
	g.ship.compute()
	g.S.energy = float(g.ship.st.capacitor)
	g.S.velocity = Vector2.ZERO
	ok(ab.use(0) and (g.S.velocity as Vector2).length() > float(g.ship.st.top) and ab.phased(), "Vector Dash throws the ship and phases it")
	var sh_f: float = pl.shield("f")
	pl.take_hit(30.0, g.S.player + Vector2(100, 0), "vharr")
	ok(is_equal_approx(pl.shield("f"), sh_f), "shots pass through mid-dash")
	ab.step(wi, 0.5)
	g.S.velocity = Vector2.ZERO
	var near: Dictionary = cb.spawn(wi, "vharr", "gunship", g.S.player + Vector2(120, 0))
	var far: Dictionary = cb.spawn(wi, "vharr", "fighter", g.S.player + Vector2(120, 140))
	near.hp = 1e5
	near.sh = 100.0
	ok(ab.use(1) and not ab.charging.is_empty(), "Arc Wave winds up first")
	for i in range(12):
		ab.step(wi, 0.05)
	ok(float(near.sh) <= 0.0 and float(near.hp) < 1e5 and ab.stunned(near), "the arc hits a ship in the ring, shields first, and shocks it")
	ok(cb.find(w, int(far.id)).is_empty() or float(far.hp) < cb.hp_cap(far), "and jumps on to one just outside")
	var p0: Vector2 = near.p
	ok(ab.held(near, 0.1) and near.p != p0 and absf(ab.wobble(near)) >= 0.0, "a stunned ship drifts and rocks")
	ok(ab.lift(near) > 5.0, "and is knocked up off the plane (combat_view draws it raised)")
	for i in range(20):
		ab.step(wi, 0.1)
	ok(not ab.stunned(near) and ab.lift(near) == 0.0, "and comes out of it, back down on the plane")
	ab.vt = 0.5
	ok(ab._pj(Vector2(10, 20), Vector3(1, 2, 10)) == Vector2(11, 17), "effects above the plane rise on screen with the camera's tilt")
	# Seeker: EMP Burst
	w.warships = []
	df.clear()
	g.S.hull_id = seeker
	g.ship.compute()
	g.S.energy = float(g.ship.st.capacitor)
	ab.cds.clear()
	var e: Dictionary = cb.spawn(wi, "vharr", "frigate", g.S.player + Vector2(150, 0))
	e.sh = 80.0
	pl.launch_missile(g.S.player + Vector2(100, 0), Vector2(-50, 0), -1, 1)
	pl.st().sh_f = pl.shield_max()
	ok(ab.slots() == ["target_painter", "emp_burst"], "the Seeker carries Target Painter and EMP")
	ab.use(1)
	for i in range(10):
		ab.step(wi, 0.05)
	ok(float(e.sh) == 0.0 and ab.emp_locked(e) and ab.stunned(e), "EMP knocks shields out and stuns")
	var em := 0
	for i in range(pl.m_own.size()):
		if pl.m_own[i] == 1:
			em += 1
	ok(em == 0, "enemy missiles in the pulse fizzle")
	ok(ab.guns_jammed() and pl.shield("f") < pl.shield_max() * 0.6, "your own shields halve and guns jam for a moment")
	e.calm = 10.0
	cb.step_world(wi, 0.1, false)
	ok(float(e.sh) == 0.0, "EMP'd shields can't recharge")
	# Talon: Lance Shot through a line of ships
	w.warships = []
	df.clear()
	g.S.hull_id = talon
	g.ship.compute()
	g.S.energy = float(g.ship.st.capacitor)
	g.S.facing = 0.0
	var a1: Dictionary = cb.spawn(wi, "vharr", "gunship", g.S.player + Vector2(200, 0))
	var a2: Dictionary = cb.spawn(wi, "vharr", "gunship", g.S.player + Vector2(400, 4))
	var off: Dictionary = cb.spawn(wi, "vharr", "gunship", g.S.player + Vector2(300, 200))
	a1.hp = 1e5; a2.hp = 1e5; off.hp = 1e5
	ab.use(1)
	for i in range(30):
		ab.step(wi, 0.05)
	ok(float(a1.hp) < 1e5 and float(a2.hp) < 1e5 and float(off.hp) == 1e5, "Lance Shot pierces every ship in its line, only them")
	# Culverin: Siege Shot winds up, then goes through the whole line and kicks
	a1.hp = 1e5; a2.hp = 1e5; off.hp = 1e5
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == "culverin":
			g.S.hull_id = i
	g.ship.compute()
	g.S.energy = float(g.ship.st.capacitor)
	g.S.velocity = Vector2.ZERO
	ab.clear()
	ab.cds.clear()
	ok(ab.use(0) and str(ab.charging.k) == "siege_shot" and float(a1.hp) == 1e5, "Siege Shot winds up its coils first")
	for i in range(45):
		ab.step(wi, 0.05)
	ok(float(a1.hp) < 1e5 and float(a2.hp) < 1e5 and float(off.hp) == 1e5, "then its shell goes through every ship in line, only them")
	ok((g.S.velocity as Vector2).x < -50.0, "and it shoves the Culverin backwards")
	# Lifeline: Shield Overcharge doubles shields for a while
	w.warships = []
	df.clear()
	g.S.hull_id = lifeline
	g.ship.compute()
	g.S.energy = float(g.ship.st.capacitor)
	var sm: float = pl.shield_max()
	ab.use(1)
	ok(is_equal_approx(pl.shield_max(), sm * 2.0) and is_equal_approx(pl.shield("f"), sm * 2.0), "Shield Overcharge doubles and fills both faces")
	for i in range(12):
		ab.step(wi, 0.5)
	ok(is_equal_approx(pl.shield_max(), sm) and pl.shield("f") <= sm, "and fades after 5 s")
	# multi-kills call out; kills fill the charge for later ultimates
	ab.kill_t.clear()
	var c0: float = float(ab.st().charge)
	var k1: Dictionary = cb.spawn(wi, "vharr", "fighter", g.S.player + Vector2(50, 0))
	var k2: Dictionary = cb.spawn(wi, "vharr", "fighter", g.S.player + Vector2(-50, 0))
	ab._hit(k1, 1e6, k1.p, Color.WHITE)
	ab._hit(k2, 1e6, k2.p, Color.WHITE)
	ok(str(ab.callout.get("txt", "")) == "DOUBLE KILL", "two ability kills in a row call DOUBLE KILL")
	ok(float(ab.st().charge) >= c0 + 2.0, "kills fill the war charge")
	ok(ab.time_scale(0.01) == 1.0, "no slow motion for a double")
	# low energy and cruise say no
	ab.cds.clear()
	g.S.energy = 0.0
	ok(not ab.use(1) and ab.blocked("shield_overcharge") == "Low energy", "no energy, no ability")
	w.warships = []
	df.clear()
	g.S.hull_id = g.db.starter
	g.ship.compute()

## Ship abilities stage 2, the attack pack (abilities.gd) and the combo meter.
func test_attack_abilities():
	var ab = g.abilities
	var df = g.dogfight
	var cb = g.combat
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var hull := {}
	for i in range(g.db.data.HULLS.size()):
		hull[str(g.db.hull(i).key)] = i
	var fit := func(key: String):
		w.warships = []
		df.clear()
		ab.clear()
		ab.cds.clear()
		g.S.hull_id = int(hull[key])
		g.ship.compute()
		g.S.energy = float(g.ship.st.capacitor)
		g.S.player = Vector2(2000, 0)
		g.S.velocity = Vector2.ZERO
		g.S.facing = 0.0
		g.S.relaunch = 0.0
		g.S.flag_hp = cb.flag_max()
	var run := func(secs: float):
		for i in range(int(secs / 0.05)):
			ab.step(wi, 0.05)
	var tough := func(cls: String, at: Vector2) -> Dictionary:
		var s: Dictionary = cb.spawn(wi, "vharr", cls, at)
		s.hp = 1e5
		s.sh = 0.0
		return s
	# Halberd: Plasma Torpedo hits big ships hardest
	fit.call("halberd")
	ok(ab.slots() == ["overdrive", "plasma_torpedo"], "the Halberd carries Overdrive and the Plasma Torpedo")
	var big: Dictionary = tough.call("destroyer", g.S.player + Vector2(420, 30))
	ab.use(1)
	run.call(5.0)
	var torp_big: float = 1e5 - float(big.hp)
	ok(torp_big > 0.0 and ab.shots.is_empty(), "the torpedo curves on to its target and lands")
	fit.call("halberd")
	var small: Dictionary = tough.call("fighter", g.S.player + Vector2(420, 30))
	ab.use(1)
	run.call(5.0)
	ok(1e5 - float(small.hp) < torp_big, "and hits heavy ships harder than fighters")
	# Overdrive: faster guns, hotter
	ok(ab.fire_rate() == 1.0 and ab.heat_mult() == 1.0, "no Overdrive, normal fire rate and heat")
	ab.use(0)
	ok(ab.fire_rate() > 1.5 and ab.heat_mult() == ab.OD_HEAT, "Overdrive: guns cycle 60% faster, heat builds twice as fast")
	run.call(5.5)
	ok(ab.fire_rate() == 1.0, "and wears off after 5 s")
	# Lodestar: Gravity Well drags ships into a knot, then implodes
	fit.call("lodestar")
	var g1: Dictionary = tough.call("fighter", g.S.player + Vector2(300 + 150, 0))
	var g2: Dictionary = tough.call("fighter", g.S.player + Vector2(300, 160))
	var d0: float = (g1.p as Vector2).distance_to(g2.p)
	ab.use(1)
	run.call(1.3)
	ok(ab.wells.size() == 1, "the bomb flies out and opens a well")
	for i in range(20):
		ab.held(g1, 0.05)
		ab.held(g2, 0.05)
		ab.step(wi, 0.05)
	ok((g1.p as Vector2).distance_to(g2.p) < d0 * 0.6 and ab.lift(g1) > 0.0, "ships in the well are pulled into a knot")
	run.call(2.5)
	ok(ab.wells.is_empty() and float(g1.hp) < 1e5 and float(g2.hp) < 1e5, "then it implodes on them")
	# Forge: Thermal Lance burns, Overdrive is half as hot, Nova Burst costs you
	fit.call("forge")
	var t1: Dictionary = tough.call("gunship", g.S.player + Vector2(250, 0))
	ab.use(0)
	run.call(1.0)
	ok(ab.burning(t1) and float(t1.hp) < 1e5, "Thermal Lance burns what it touches")
	var hp1: float = float(t1.hp)
	t1.p = g.S.player + Vector2(0, 600)
	run.call(2.6)
	ok(ab.therm_t <= 0.0 and ab.burning(t1) and float(t1.hp) < hp1, "out of the beam it keeps burning")
	run.call(5.5)
	ok(not ab.burning(t1), "until the fire goes out")
	ab.cds.clear()
	g.S.energy = float(g.ship.st.capacitor)
	ab.use(1)
	ok(ab.heat_mult() < ab.OD_HEAT and ab.heat_mult() > 1.0, "the Forge takes half Overdrive's extra heat")
	ab.clear()
	ab.cds.clear()
	g.S.energy = float(g.ship.st.capacitor)
	var n1: Dictionary = tough.call("fighter", g.S.player + Vector2(200, 0))
	var n2: Dictionary = tough.call("corvette", g.S.player + Vector2(-150, 150))
	var hull0: float = cb.flag_hp()
	ok(ab.use(2) and not ab.charging.is_empty(), "Nova Burst winds up")
	run.call(1.4)
	ok(float(n1.hp) < 1e5 and float(n2.hp) < 1e5, "then hits everything round you")
	ok(cb.flag_hp() < hull0 and float(g.S.energy) < 1.0, "and costs you hull and every bit of energy")
	# Sparrow: Ion Net stalls one ship's engines, it still turns
	fit.call("sparrow")
	var io: Dictionary = tough.call("fighter", g.S.player + Vector2(300, 0))
	df.target_id = int(io.id)
	ab.use(1)
	run.call(0.6)
	ok(ab.stalled(io), "Ion Net stalls the target's engines")
	io.state = "engage"
	var ip: Vector2 = io.p
	cb.step_world(wi, 0.2, false)
	ok((io.p as Vector2).distance_to(ip) < 0.01, "a stalled ship can't move")
	run.call(3.2)
	ok(not ab.stalled(io), "and it wears off")
	# Gemini: Shield Ram knocks ships aside by your mass
	fit.call("gemini")
	var rm: Dictionary = tough.call("fighter", g.S.player + Vector2(60, 0))
	ab.use(1)
	for i in range(14):
		g.S.player = (g.S.player as Vector2) + (g.S.velocity as Vector2) * 0.05
		ab.step(wi, 0.05)
	ok(float(rm.hp) < 1e5 and ab.stunned(rm), "Shield Ram hits and sends the ship spinning")
	# Pilgrim: Hunter Drones seek out different hostiles
	fit.call("pilgrim")
	var h1: Dictionary = tough.call("fighter", g.S.player + Vector2(300, 100))
	var h2: Dictionary = tough.call("fighter", g.S.player + Vector2(-300, -100))
	ab.use(0)
	var tids := {}
	for e in ab.shots:
		tids[int(e.tid)] = true
	ok(ab.shots.size() == ab.DRONES and tids.size() == 2, "three drones launch and split between the hostiles")
	run.call(4.0)
	ok(float(h1.hp) < 1e5 and float(h2.hp) < 1e5, "and dive on them")
	# Mule: Mine Trail behind you
	fit.call("mule")
	ab.use(0)
	run.call(1.5)
	ok(ab.shots.size() == ab.MINES, "four mines drop behind you")
	var mn: Dictionary = tough.call("fighter", ab.shots[0].p + Vector2(20, 0))
	run.call(0.2)
	ok(float(mn.hp) < 1e5 and ab.shots.size() < ab.MINES, "a ship that comes close sets one off")
	# Bastion: Broadside to the side with the hostiles
	fit.call("bastion")
	ok(ab.slots()[0] == "broadside", "the Bastion carries the Broadside")
	var bs: Dictionary = tough.call("cruiser", g.S.player + Vector2(0, 260))
	ab.use(0)
	run.call(1.6)
	ok(float(bs.hp) < 1e5, "Broadside fires a volley into the side with the hostiles")
	# Prospector: Seismic Pulse knocks ships back and cracks rocks
	fit.call("prospector")
	var sp: Dictionary = tough.call("fighter", g.S.player + Vector2(120, 0))
	ab.use(0)
	run.call(0.4)
	var x0: float = (sp.p as Vector2).x
	for i in range(30):
		ab.held(sp, 0.05)
	ok(ab.stunned(sp) or (sp.p as Vector2).x > x0, "Seismic Pulse throws ships back")
	ok((sp.p as Vector2).x - 2000.0 > 200.0, "about 200 m back")
	# the combo meter: five links refund half of every cooldown
	fit.call("prospector")
	ab.cds["swarm_rockets"] = 10.0
	for i in range(ab.COMBO_MAX - 1):
		ab._combo_add()
	ok(ab.combo == ab.COMBO_MAX - 1 and ab.hud_combo().n == ab.combo, "abilities and kills build the combo")
	ab._combo_add()
	ok(ab.combo == 0 and is_equal_approx(float(ab.cds.swarm_rockets), 5.0) and str(ab.callout.get("txt", "")).begins_with("COMBO"), "a full combo halves every cooldown")
	ab._combo_add()
	run.call(ab.COMBO_GAP + 0.2)
	ok(ab.combo == 0, "the chain breaks after a few quiet seconds")
	w.warships = []
	df.clear()
	ab.clear()
	ab.cds.clear()
	g.S.hull_id = g.db.starter
	g.ship.compute()


## Ship abilities stage 3: defence and utility, and the ability cards.
func test_support_abilities():
	var ab = g.abilities
	var df = g.dogfight
	var cb = g.combat
	var pl = g.pilot
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var hull := {}
	for i in range(g.db.data.HULLS.size()):
		hull[str(g.db.hull(i).key)] = i
	var fit := func(key: String):
		w.warships = []
		df.clear()
		pl.clear_missiles()
		ab.clear()
		ab.cds.clear()
		df.trigger_held = false
		g.S.hull_id = int(hull[key])
		g.ship.compute()
		g.S.energy = float(g.ship.st.capacitor)
		g.S.player = Vector2(2000, 0)
		g.S.velocity = Vector2.ZERO
		g.S.facing = 0.0
		g.S.relaunch = 0.0
		g.S.flag_hp = cb.flag_max()
	var run := func(secs: float):
		for i in range(int(secs / 0.05)):
			ab.step(wi, 0.05)
	var tough := func(cls: String, at: Vector2) -> Dictionary:
		var s: Dictionary = cb.spawn(wi, "vharr", cls, at)
		s.hp = 1e5
		s.sh = 0.0
		return s
	# Lifeline: Repair Drones weld the hull back, and stop if you fire
	fit.call("lifeline")
	g.S.flag_hp = cb.flag_max() * 0.5
	ab.use(0)
	run.call(8.2)
	ok(absf(cb.flag_hp() - cb.flag_max() * 0.7) < cb.flag_max() * 0.02, "Repair Drones restore 20% hull over 8 s")
	ab.cds.clear()
	g.S.flag_hp = cb.flag_max() * 0.5
	ab.use(0)
	run.call(1.0)
	df.trigger_held = true
	var h1: float = cb.flag_hp()
	run.call(1.0)
	df.trigger_held = false
	ok(not ab.repairing() and cb.flag_hp() == h1, "and stop when you fire")
	# Packhorse: Flak Screen pops missiles and chips fighters
	fit.call("packhorse")
	var fk: Dictionary = tough.call("fighter", g.S.player + Vector2(150, 0))
	ab.use(1)
	run.call(0.3)
	pl.launch_missile(g.S.player + Vector2(150, 50), Vector2(-50, 0), -1, 1)
	run.call(1.0)
	var em := 0
	for i in range(pl.m_own.size()):
		if pl.m_own[i] == 1:
			em += 1
	ok(em == 0 and float(fk.hp) < 1e5, "Flak Screen shoots down missiles and chips nearby fighters")
	# Vesper: Cloak, hostiles lose you, firing breaks it
	fit.call("vesper")
	var ck: Dictionary = cb.spawn(wi, "vharr", "fighter", g.S.player + Vector2(300, 0))
	ck.state = "engage"
	ab.use(0)
	run.call(0.4)
	ok(ab.cloaked(), "Cloak hides you")
	cb.ai_ship(wi, w, ck, 0.05)
	ok(str(ck.state) != "engage", "hostiles lose you")
	pl.launch_missile(g.S.player + Vector2(200, 0), Vector2.ZERO, -1, 1)
	var m0: Vector2 = pl.m_vel[pl.m_vel.size() - 1]
	pl.step_missiles(0.1)
	ok((pl.m_vel[pl.m_vel.size() - 1] as Vector2).distance_to(m0) < 1.0, "their missiles lose the lock")
	pl.clear_missiles()
	df.trigger_held = true
	run.call(0.1)
	df.trigger_held = false
	ok(not ab.cloaked(), "firing breaks the cloak")
	# Nomad: Decoy Holo, hostiles chase the copy
	fit.call("nomad")
	ok(ab.slots() == ["decoy_holo", "repair_drones"], "the Nomad carries Decoy Holo and Repair Drones")
	g.S.velocity = Vector2(200, 0)
	ab.use(0)
	run.call(1.0)
	ok(ab.decoy_on() and (ab.lure() as Vector2).distance_to(g.S.player) > 100.0, "the decoy flies off on its own")
	var dm: Dictionary = cb.spawn(wi, "vharr", "gunship", ab.lure() + Vector2(0, 500))
	dm.state = "engage"
	var d0: float = (dm.p as Vector2).distance_to(ab.lure())
	for i in range(10):
		cb.step_world(wi, 0.05, false)
	ok((dm.p as Vector2).distance_to(ab.lure()) < d0 and g.S.player == Vector2(2000, 0), "hostiles fly at the decoy, you stay put")
	run.call(5.5)
	ok(not ab.decoy_on(), "it fizzles after 6 s")
	# Scrapjaw: Grav Hook reels in a small ship, breaks its jump, and pulls ore
	fit.call("scrapjaw")
	var hk: Dictionary = tough.call("fighter", g.S.player + Vector2(220, 0))
	hk.flee = true
	hk.spool = 5.0
	w.ore.append({"p": g.S.player + Vector2(-150, 0), "v": Vector2.ZERO, "type": 0, "n": 1})
	ab.use(0)
	ok(float(hk.spool) == 0.0 and ab.stunned(hk) and int(ab.stats.get("hooked_ore", 0)) >= 1, "Grav Hook breaks the jump spool and reels in ore")
	var hd: float = (hk.p as Vector2).distance_to(g.S.player)
	for i in range(20):
		ab.held(hk, 0.05)
	ok((hk.p as Vector2).distance_to(g.S.player) < hd - 60.0, "and drags the ship in")
	w.ore.pop_back()
	# Tender: Drone Wing, four drones on a large ship, fighting
	fit.call("tender")
	var dw: Dictionary = tough.call("fighter", g.S.player + Vector2(250, 0))
	ab.use(0)
	run.call(0.4)
	var wings: Array = ab.shots.filter(func(e): return str(e.kind) == "wing")
	ok(wings.size() == 4, "a large ship launches four drones")
	run.call(4.0)
	ok(float(dw.hp) < 1e5, "they fly in and fight")
	run.call(17.0)
	ok(ab.shots.filter(func(e): return str(e.kind) == "wing").is_empty(), "and leave after 20 s")
	# Hound: Target Painter, +30% damage and an instant missile lock
	fit.call("hound")
	var pt: Dictionary = tough.call("gunship", g.S.player + Vector2(300, 0))
	var other: Dictionary = tough.call("gunship", g.S.player + Vector2(300, 300))
	ok(ab.use(1) and ab.painted_id() == int(pt.id), "Target Painter marks the target ahead")
	cb.player_damage(wi, pt, 100.0)
	cb.player_damage(wi, other, 100.0)
	ok(1e5 - float(pt.hp) > (1e5 - float(other.hp)) * 1.25, "a painted ship takes 30% more")
	pl.update_lock(0.01)
	ok(pl.locked() and pl.lock_id == int(pt.id), "and missiles lock on at once")
	w.warships = []
	ab.cds.clear()
	ok(not ab.use(1) and ab.blocked("target_painter") == "No target in range", "no target, no paint")
	# shop and shipyard cards list each hull's abilities
	var box: Control = preload("res://src/ui/kiosk.gd").ability_box(g, int(hull["forge"]), 300.0)
	ok(box != null and box.get_child_count() == 7, "ability cards: a header and a row per ability, then the ultimate")
	ok(preload("res://src/stations/sales_ui.gd").Sheet.ability_names(g, int(hull["forge"])) == "Thermal Lance, Overdrive, Nova Burst", "the sales hall lists them by name")
	box.free()
	w.warships = []
	df.clear()
	ab.clear()
	ab.cds.clear()
	g.S.hull_id = g.db.starter
	g.ship.compute()


## Ship abilities stage 4 (foe_abilities.gd): enemies, aces and bosses.
## What your shots do to a hull: holes in stages, the torn copy, and gone with the ship.
func test_foe_wounds():
	var fw = g.fwounds
	g.dogfight.clear()
	var w: Dictionary = g.S.worlds[int(g.S.current)]
	var s: Dictionary = g.combat.spawn_pirate(int(g.S.current), "gunship", g.S.player + Vector2(300, 0))
	s.hp = g.combat.hp_cap(s)
	fw.touch(s)
	fw.at(s, s.p + Vector2(8, 4))
	fw.step(0.03)
	ok(fw.ships.has(int(s.id)) and fw.ships[int(s.id)].list.is_empty(), "a scratch leaves no hole")
	s.hp = g.combat.hp_cap(s) * 0.3
	fw.step(0.03)
	var n: int = fw.ships[int(s.id)].list.size()
	ok(n >= 2, "a badly hurt ship has holes (%d)" % n)
	fw.step(0.03)
	ok(fw.ships[int(s.id)].list.size() == n, "and no more until it is hurt more")
	w.warships.erase(s)
	for i in range(6):
		fw.step(1.0)
	ok(fw.ships.is_empty(), "nothing is kept of a ship that is gone")
	# cut whole or in rows, the hull comes out the same
	var q: Dictionary = {"w": 40, "h": 30, "d": 12, "px": PackedByteArray()}
	q.px.resize(40 * 13 * 30 * 4)
	q.px.fill(255)
	for y in range(30):
		for x in range(40):
			q.px[(y * 40 * 13 + x) * 4] = 12
	var list := [{"x": 0.2, "y": -0.1, "r": 0.2, "s": 5}, {"x": -0.5, "y": 0.3, "r": 0.15, "s": 6}]
	var whole: PackedByteArray = fw.carve(q, list)
	fw.marks.src["_test"] = q
	fw.job = {"id": -1, "ship": -1, "body": "_test", "n": 2, "list": list, "i": 0, "y": -1,
		"out": {"w": 40, "h": 30, "d": 12, "px": q.px.duplicate()}}
	var turns := 0
	while not fw._part() and turns < 99:
		turns += 1
	ok(turns > 2 and whole != q.px and fw.job.out.px == whole, "a hull cut a few rows at a time is the same hull")
	fw.clear()
	# a beaten job ship crawls once its drive has burnt out
	var f: Dictionary = g.combat.spawn_pirate(int(g.S.current), "fighter", g.S.player + Vector2(200, 0))
	f["job"] = 1
	f["flee"] = true
	f["spool"] = 7.0
	g.tactics.step_flee(int(g.S.current), w, f, 0.05)
	ok(f.get("burnt", false) and w.warships.has(f), "a beaten job ship burns its drive out instead of jumping")
	w.warships.erase(f)

## Big ships come apart part by part (foe_parts.gd).
func test_foe_parts():
	var fp = g.fparts
	var df = g.dogfight
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	df.clear()
	df.target_id = -1
	df.face_at = null
	g.pilot.aim_sub = ""
	for fac in ["concord", "rust", "vharr"]:
		for c in ["frigate", "destroyer", "cruiser", "battleship", "carrier", "dreadnought"]:
			var x: Dictionary = g.combat.spawn(wi, fac, c, Vector2(9000, 0))
			var d: Array = fp.defs(x)
			var n := {"weapons": 0, "engines": 0, "shields": 0}
			for p in d:
				n[p.k] += 1
				if absf(float(p.x)) > 1.0 or absf(float(p.y)) > 1.0:
					ok(false, "%s %s has a part off its hull" % [fac, c])
			ok(n.weapons >= 1 and n.weapons <= fp.MAX_GUNS and n.engines >= 1 and n.shields == 1, "%s %s: %s" % [fac, c, n])
	w.warships = []
	ok(not fp.has(g.combat.spawn(wi, "rust", "fighter", Vector2(9000, 0))), "a fighter is too small to take apart")
	w.warships = []
	g.S.player = Vector2(2000, 0)
	g.S.velocity = Vector2.ZERO
	var s: Dictionary = g.combat.spawn(wi, "concord", "cruiser", Vector2(2000, 300))
	s.aggro = true
	s.a = 0.0
	s.sh = 0.0
	s.hp = 100000.0
	df.now.clear()
	var d: Array = fp.defs(s)
	var guns := range(d.size()).filter(func(i): return d[i].k == "weapons")
	df.target_id = int(s.id)
	fp.step(0.05)
	ok(int(fp.picked.get("i", -1)) in guns and df.pip(s) != s.p, "left alone, your guns lead to one of hers")
	var i := int(fp.picked.i)
	var q: Vector2 = fp.pos(s, d[i])
	var was: float = s.hp
	var hits := 0
	while float(s.bits[i]) > 0.0 and hits < 400:
		df.player_hit(wi, s, g.combat.hp_cap(s) * 0.01, df.skin(s, g.S.player, q + (q - g.S.player)), "laser")
		hits += 1
	ok(float(s.bits[i]) <= 0.0 and hits > 2 and hits < 30, "a gun comes off (%d hits)" % hits)
	ok(fp.on.is_empty() and is_equal_approx(g.combat.esub(s, "weapons"), fp.share(s, "weapons")) and g.combat.esub(s, "weapons") < 1.0, "and her firepower goes with it")
	ok(float(s.hp) <= was - (hits - 1) * g.combat.hp_cap(s) * 0.01 * minf(1.0, float(g.sguns.t("laser").hull)), "at no cost to the hull damage you do")
	ok(int(d[i].works) < 0 or fp.gone(s).works == [int(d[i].works)], "she is drawn without it")
	fp.step(0.05)
	ok(int(fp.picked.get("i", -1)) != i, "your guns go on to the next one")
	# mended, a part that is off stays off
	s.sub.weapons = 1.0
	fp.step(0.05)
	ok(float(s.bits[i]) <= 0.0 and g.combat.esub(s, "weapons") < 1.0, "what is off stays off")
	# with no guns on a side, that side doesn't fire and she turns the other
	var hps: Array = df.hardpoints(s)
	for j in range(d.size()):
		if d[j].k == "weapons" and float(d[j].y) < 0.1:
			s.bits[j] = 0.0
	var port := range(hps.size()).filter(func(n): return float(hps[n][1]) < -0.2)
	ok(fp.guns_of(s, hps, port[0]).is_empty() and fp.side(s) == 1, "her port side is silent and she shows you the other")
	# engines: all off and she is adrift
	for j in range(d.size()):
		if d[j].k == "engines":
			s.bits[j] = 0.01
	s.sub.engines = fp.share(s, "engines")
	for k in range(d.size()):
		if not s.get("disabled", false):
			df.player_hit(wi, s, g.combat.hp_cap(s) * 0.01, s.p + Vector2(-df.half(s).x, 0), "laser")
	ok(s.get("disabled", false), "her last engine off, she is adrift")
	w.warships = []
	df.clear()
	df.target_id = -1

## Bounty captains and flagships fight in three phases (space_boss.gd).
func test_space_boss():
	var sb = g.sboss
	var df = g.dogfight
	var fp = g.fparts
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	df.clear()
	df.target_id = -1
	df.face_at = null
	g.pilot.aim_sub = ""
	g.S.player = Vector2(2000, 0)
	g.S.velocity = Vector2.ZERO
	var plain: Dictionary = g.combat.spawn_pirate(wi, "cruiser", Vector2(2000, 300))
	ok(not sb.is_boss(plain), "an ordinary raider is no boss")
	w.warships = []
	var s: Dictionary = g.combat.spawn_pirate(wi, "cruiser", Vector2(2000, 300))
	s.aggro = true
	s.a = 0.0
	s.outlaw_id = 99999
	s.state = "engage"
	sb.step(wi, 0.05)
	var cap: float = g.combat.hp_cap(s)
	ok(sb.on(s) and sb.phase(s) == sb.SHIELD and is_equal_approx(float(s.hp), cap) and float(s.sh) > 0.0, "a wanted captain is one: shield up, whole")
	# shield: only the emitter counts, and nothing gets past the end of the phase
	df.now.clear()
	df.target_id = int(s.id)
	fp.step(0.05)
	ok(str(fp.defs(s)[int(fp.picked.i)].k) == "shields", "your guns lead to her emitter")
	var one: float = cap * 0.02
	var b0: float = float(fp.bits(s)[sb.emitter(s)])
	sb.struck(s, one, "")
	var bare: float = b0 - float(s.bits[sb.emitter(s)])
	var b1: float = float(s.bits[sb.emitter(s)])
	sb.struck(s, one, "shields")
	ok(b1 - float(s.bits[sb.emitter(s)]) > bare * 2.0, "a shot on the emitter does far more than one on the shield")
	g.combat.player_damage(wi, s, cap * 50.0)
	ok(sb.phase(s) == sb.GUNS and float(s.sh) <= 0.0 and float(s.hp) >= cap * sb.END[0] - 1.0, "her shield goes, and one great hit costs her no more than that")
	ok(g.gheat.venting(s), "she is staggered")
	# guns: engines can't go yet
	sb._sub(s).weapons = 1.0
	g.combat.aimed_hit(s, 1.0, "weapons")
	df.player_hit(wi, s, cap * 0.05, s.p + Vector2(-df.half(s).x, 0), "laser")
	ok(g.combat.esub(s, "engines") >= 1.0, "her engines can't be shot out before their time")
	for i in range(fp.defs(s).size()):
		if str(fp.defs(s)[i].k) == "weapons":
			s.bits[i] = 0.0
	s.sub.weapons = 0.0
	sb.step(wi, 0.05)
	ok(sb.phase(s) == sb.ENGINES and float(s.hp) <= cap * sb.END[1] + 1.0, "with her guns gone she is in her last phase")
	ok(sb.force(s) > 0.0 and is_equal_approx(g.combat.esub(s, "weapons"), 0.0), "and still has a ram that hurts")
	# her attacks: one big one a phase, and one of them never takes too much of you
	var seen := {}
	for ph in range(3):
		s.bf.ph = ph
		seen[sb.big(s)] = true
		ok(sb.big(s) in sb.moves(s, g.foeab.kit(s)) and not "hook" in sb.moves(s, g.foeab.kit(s)), "phase %d has its big attack" % ph)
	ok(seen.size() == 3, "a different one each phase")
	ok(g.foeab._dmg(s, 999.0) <= (g.combat.flag_max() + g.pilot.shield_max()) * sb.CAP + 0.1, "no attack takes more than its share of your ship")
	# her bow turns no faster than it can, then stands still before the shot
	s.bf.ph = sb.GUNS
	s.a = 0.0
	s.state = "engage"
	g.foeab._start(s, "lance")
	var e: Dictionary = g.foeab.winding[int(s.id)]
	ok(float(e.max) > float(g.foeab.def("lance").wind), "a longer wind-up than anybody else's")
	g.foeab._wind(s, e, 0.1)
	ok(absf(float(s.a)) <= sb.SWING.heavy * 0.1 + 0.001 and is_equal_approx(float(e.aim), float(s.a)), "the shot goes where her bow points")
	e.t = sb.LOCK * 0.9
	var a0: float = s.a
	g.foeab._wind(s, e, 0.1)
	ok(is_equal_approx(a0, float(s.a)), "and her aim stands still before it")
	g.foeab.winding.clear()
	# time runs out: she jumps
	s.bf = {"ph": sb.ENGINES, "t": sb.RUN_T + 1.0}
	ok(sb.away(s), "left alone too long she gets away")
	# one that got away hurt goes on where it was
	s.erase("bf")
	s.hp = g.combat.hp_cap(s) * 0.3
	sb.begin(s)
	ok(sb.phase(s) == sb.ENGINES and float(s.hp) <= g.combat.hp_cap(s) * 0.31, "met again, she is as hurt as you left her")
	# a gunship has nothing to shoot off: the same three phases by its hull
	w.warships = []
	df.clear()
	var c: Dictionary = g.combat.spawn_pirate(wi, "gunship", Vector2(2000, 200))
	c.aggro = true
	c.bounty = 1
	c.state = "engage"
	sb.step(wi, 0.05)
	var turns := 0
	while turns < 3 and c in w.warships and not c.get("disabled", false):
		g.combat.player_damage(wi, c, 100000.0)
		sb.step(wi, 0.05)
		turns += 1
	ok(turns == 3 and (not c in w.warships or c.get("disabled", false)), "a small captain has three phases too, no hit skips one")
	w.warships = []
	df.clear()
	df.target_id = -1

## How they fly (foe_pilots.gd): on your tail, off yours, and never parked.
func test_foe_pilots():
	var fp = g.fpilots
	var df = g.dogfight
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	df.clear()
	df.trigger_held = false
	g.S.player = Vector2(2000, 0)
	g.S.velocity = Vector2(150, 0)
	g.S.facing = 0.0
	var f: Dictionary = g.combat.spawn(wi, "vharr", "fighter", Vector2(2300, 0))
	f.aggro = true
	f.ace_rolled = true
	f.a = PI
	df.attack_run(wi, f, 0.05)
	fp.start_tail(df.ai[int(f.id)])
	df.ai[int(f.id)].dur = 20.0
	var behind := 0
	for i in range(200):
		g.S.player += g.S.velocity * 0.05
		df.attack_run(wi, f, 0.05)
		behind += 1 if fp.on_tail(f) else 0
	ok(behind > 60 and f.p.x < g.S.player.x, "a fighter gets on your tail and stays there (%d of 200)" % behind)
	# your guns on it: it tries something, then something else
	g.S.facing = PI
	df.trigger_held = true
	f.p = g.S.player - Vector2(200, 0)
	g.gheat.clear()          # cool guns: a venting ship breaks off instead
	df.ai[int(f.id)].phase = "run"
	df.ai[int(f.id)].ecd = 0.0
	df.attack_run(wi, f, 0.05)
	var st: Dictionary = df.ai[int(f.id)]
	ok(str(st.phase) == "evade" and str(st.how) in fp.TRICKS, "with you on it, it tries to lose you")
	for i in range(fp.MAX_TRICKS + 1):
		f.p = g.S.player - Vector2(200, 0)
		if str(st.phase) == "evade":
			fp.after(f, st)
	ok(str(st.phase) != "evade", "and gives up tricks after a few")
	df.trigger_held = false
	# a gunship circles you: it never stops, and keeps its range
	w.warships = []
	df.clear()
	g.S.velocity = Vector2.ZERO
	var c: Dictionary = g.combat.spawn(wi, "vharr", "gunship", g.S.player + Vector2(400, 0))
	var slow := 0
	for i in range(240):
		var p0: Vector2 = c.p
		fp.circle(c, 0.05)
		if i > 60 and c.p.distance_to(p0) < 1.0:
			slow += 1
	var d: float = c.p.distance_to(g.S.player)
	ok(slow == 0 and d > 60.0 and d < g.combat.reach(c) * 1.2, "a gunship keeps moving round you at its range (%d)" % int(d))
	w.warships = []
	df.clear()

## Guns run hot (gun_heat.gd), yours and theirs.
func test_gun_heat():
	var gh = g.gheat
	g.dogfight.clear()
	g.S.velocity = Vector2.ZERO
	g.sguns.cds.clear()
	var t := 0.0
	while not gh.locked and t < 20.0:
		g.sguns.fire({}, 10.0, 0.05)
		gh.step(0.05)
		t += 0.05
	ok(gh.locked and t > 5.0 and t < 12.0, "held down, your guns overheat (%.1f s)" % t)
	ok(not g.sguns.fire({}, 10.0, 0.05) and gh.frac() > 0.9, "and don't fire while they are too hot")
	t = 0.0
	while gh.locked and t < 20.0:
		gh.step(0.05)
		t += 0.05
	ok(t > 0.5 and t < 3.0, "they fire again soon (%.1f s)" % t)
	g.dogfight.clear()
	for i in range(8):
		for k in range(40):                    # two seconds on, one off
			g.sguns.fire({}, 10.0, 0.05)
			gh.step(0.05)
		for k in range(24):
			gh.step(0.05)
	ok(not gh.locked, "in bursts they never overheat")
	# an enemy that has fired a while vents: no shots, and it takes more
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	g.dogfight.clear()
	var s: Dictionary = g.combat.spawn(wi, "vharr", "fighter", g.S.player + Vector2(300, 0))
	var n := 0
	while gh.foe_shot(s, 0.2) and n < 99:
		n += 1
	ok(gh.venting(s) and n > 4 and n < 40 and gh.hurt(s) > 1.0, "an enemy's guns overheat too, and that is your opening")
	gh.step(4.0)
	ok(not gh.venting(s) and gh.foe_shot(s, 0.2), "then it shoots again")
	w.warships = []
	g.dogfight.clear()

## Asteroids and wrecks in a fight (cover.gd): they stop shots and hide you.
func test_cover():
	var cv = g.cover
	var df = g.dogfight
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	df.clear()
	g.S.velocity = Vector2.ZERO
	g.S.player = Vector2(2000, 0)
	var me: Vector2 = g.S.player
	var f: Dictionary = g.combat.spawn(wi, "vharr", "fighter", me + Vector2(300, 0))
	f.state = "engage"
	f.aggro = true
	ok(cv.sees(f) and cv.stop(me, f.p) == Vector2.INF, "in the open it sees you")
	cv._put(me + Vector2(150, 0), 40.0)
	var at: Vector2 = cv.stop(me, f.p)
	ok(at.distance_to(me + Vector2(110, 0)) < 1.0, "a shot stops at the face of the rock")
	ok(cv.stop(me + Vector2(150, 5), f.p) == Vector2.INF, "a gun built on the rock can fire")
	df.spawn(me + Vector2(20, 0), Vector2(1100, 0), 1.0, 5.0, 0, "you")
	var hp: float = f.hp
	for i in range(20):
		df.step_bolts(wi, w.warships, 0.02)
	ok(float(f.hp) == hp and df.b_pos.is_empty(), "the rock takes your shot")
	cv.eyes.clear()
	var was: float = g.time
	for i in range(20):
		g.time += 0.1
		cv.sees(f)
	ok(cv.lost(f), "behind it long enough, it has lost you")
	g.S.player = me + Vector2(0, 10)
	ok(cv.aim_at(f) != g.S.player, "and goes by where it last saw you")
	g.S.player = me + Vector2(150, 200)
	g.time += 0.5
	ok(cv.sees(f) and cv.aim_at(f) == g.S.player, "out in the open it has you again")
	var to: Vector2 = cv.way(me, f.p, 10.0)
	ok(to.y != 0.0 and cv.keep_out(me + Vector2(150, 1), 10.0).distance_to(me + Vector2(150, 0)) > 49.0, "enemies steer round it")
	g.time = was
	g.S.player = me
	w.warships = []
	df.clear()

func test_foe_abilities():
	var fe = g.foeab
	var ab = g.abilities
	var df = g.dogfight
	var cb = g.combat
	var pl = g.pilot
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var reset := func():
		w.warships = []
		df.clear()
		pl.clear_missiles()
		ab.cds.clear()
		df.trigger_held = false
		g.S.hull_id = g.db.starter
		g.ship.compute()
		g.S.player = Vector2(2000, 0)
		g.S.velocity = Vector2.ZERO
		g.S.facing = 0.0
		g.S.relaunch = 0.0
		g.S.flag_hp = 1e6       # tough enough to take every hit and stay put
		pl.st().sh_f = pl.shield_max()
		pl.st().sh_r = pl.shield_max()
	var foe := func(cls: String, fac: String, at: Vector2) -> Dictionary:
		var s: Dictionary = cb.spawn(wi, fac, cls, at)
		s.state = "engage"
		return s
	var run := func(secs: float):
		for i in range(int(secs / 0.05)):
			fe.step(wi, 0.05)
	# kits by class and faction
	reset.call()
	var cr: Dictionary = foe.call("cruiser", "vharr", g.S.player + Vector2(150, 0))
	ok(fe.kit(cr) == ["arc", "lance"], "cruisers carry Arc Wave and Lance Shot")
	var ic: Dictionary = foe.call("interceptor", "vharr", g.S.player + Vector2(300, 0))
	ok(fe.kit(ic).is_empty(), "an ordinary interceptor has no Ion Net or Dash")
	var ace: Dictionary = foe.call("interceptor", "rust", g.S.player + Vector2(300, 100))
	ace.ace = "Kade Voss"
	fe.kits.erase(int(ace.id))
	ok(fe.kit(ace) == ["ion", "dash"], "an ace interceptor does")
	var gs: Dictionary = foe.call("gunship", "rust", g.S.player + Vector2(300, -100))
	gs.ace = "Mira Sorn"
	fe.kits.erase(int(gs.id))
	ok(fe.kit(gs) == ["overdrive", "hook"], "an ace adds its faction's style")
	var bs: Dictionary = foe.call("corvette", "outlaw", g.S.player + Vector2(-300, 0))
	bs.outlaw_id = 3
	fe.kits.erase(int(bs.id))
	ok(fe.kit(bs).size() >= 3 and fe.kit(bs).has("cloak") and fe.kit(bs).has("mines"), "an outlaw captain cloaks and mines")
	# a cast shows its wind-up first, and only two wind up at once
	reset.call()
	cr = foe.call("cruiser", "vharr", g.S.player + Vector2(150, 0))
	var cr2: Dictionary = foe.call("cruiser", "vharr", g.S.player + Vector2(-150, 0))
	var cr3: Dictionary = foe.call("cruiser", "vharr", g.S.player + Vector2(0, 150))
	for s in [cr, cr2, cr3]:
		fe.cds[int(s.id)] = {"arc": 0.0, "lance": 99.0}
	fe.gap = 0.0
	fe.step(wi, 0.05)
	ok(fe.winding.size() == 1 and fe.winding.has(int(cr.id)), "an enemy winds up before it fires")
	fe.gap = 0.0
	fe.step(wi, 0.05)
	fe.gap = 0.0
	fe.step(wi, 0.05)
	ok(fe.winding.size() == fe.MAX_WINDING, "never more than two wind up at once")
	var hp0: float = cb.flag_hp() + pl.shield("f") + pl.shield("r")
	run.call(1.0)
	ok(cb.flag_hp() + pl.shield("f") + pl.shield("r") < hp0, "then the arc wave lands on you")
	# every wind-up has a sound of its own
	var mute := []
	for k in fe.DEFS:
		if float(fe.def(k).wind) > 0.0 and not g.audio.streams.has(fe.Tells.SOUND % k):
			mute.append(k)
	ok(mute.is_empty(), "every wind-up can be heard %s" % str(mute))
	# your EMP breaks a wind-up
	reset.call()
	cr = foe.call("cruiser", "vharr", g.S.player + Vector2(150, 0))
	fe.cds[int(cr.id)] = {"arc": 0.0, "lance": 99.0}
	fe.gap = 0.0
	fe.step(wi, 0.05)
	fe.emp_hit(g.S.player, 220.0)
	ok(fe.winding.is_empty() and int(fe.stats.fizzled) >= 1, "your EMP breaks their wind-up")
	# their lance: dodge it by moving off the line
	reset.call()
	var ln: Dictionary = foe.call("cruiser", "vharr", g.S.player + Vector2(400, 0))
	fe.cds[int(ln.id)] = {"arc": 99.0, "lance": 0.0}
	fe.gap = 0.0
	fe.step(wi, 0.05)
	ok(str(fe.winding.get(int(ln.id), {}).get("k", "")) == "lance", "a cruiser charges its lance")
	run.call(1.4)
	g.S.player = Vector2(2000, 120)      # step off the line after it locks
	var h1: float = cb.flag_hp() + pl.shield("f") + pl.shield("r")
	run.call(0.4)
	ok(is_equal_approx(cb.flag_hp() + pl.shield("f") + pl.shield("r"), h1), "a locked lance misses if you move")
	# their EMP strips your Shield Overcharge
	reset.call()
	var em: Dictionary = foe.call("destroyer", "vharr", g.S.player + Vector2(150, 0))
	ab.overcharge_t = 5.0
	fe._fire(em, "emp", PI)
	ok(ab.overcharge_t == 0.0 and pl.shield("f") == 0.0 and ab.guns_jammed(), "their EMP beats your Shield Overcharge")
	# torpedoes: your Flak Screen eats them, otherwise they hit hard
	reset.call()
	var dt_: Dictionary = foe.call("destroyer", "vharr", g.S.player + Vector2(400, 0))
	fe._fire(dt_, "torpedo", PI)
	ab.flak_t = 3.0
	run.call(4.0)
	ok(fe.shots.is_empty() and cb.flag_hp() == 1e6, "your Flak Screen shoots down their torpedo")
	ab.flak_t = 0.0
	g.S.relaunch = 0.0
	fe._fire(dt_, "torpedo", PI)
	var h2: float = cb.flag_hp() + pl.shield("f") + pl.shield("r")
	run.call(5.0)
	ok(cb.flag_hp() + pl.shield("f") + pl.shield("r") < h2, "unanswered, the torpedo hits")
	# Overdrive speeds their guns; Ion Net stalls your engines
	reset.call()
	var od: Dictionary = foe.call("gunship", "rust", g.S.player + Vector2(300, 0))
	fe._fire(od, "overdrive", PI)
	ok(fe.rate(od) > 1.5, "an overdriven gunship fires faster")
	var io: Dictionary = foe.call("interceptor", "rust", g.S.player + Vector2(200, 0))
	fe._fire(io, "ion", PI)
	run.call(0.5)
	ok(fe.player_stalled(), "their Ion Net stalls your engines")
	g.S.velocity = Vector2(300, 0)
	run.call(0.5)
	ok((g.S.velocity as Vector2).length() < 100.0, "your ship bleeds speed while stalled")
	# a cloaked outlaw: hidden and untargetable, until close, painted or caught in a blast
	reset.call()
	var ck: Dictionary = foe.call("corvette", "outlaw", g.S.player + Vector2(500, 0))
	fe._fire(ck, "cloak", PI)
	ok(fe.hidden(ck) and not pl.targetable(ck), "a cloaked ship can't be seen or targeted")
	ok(not ab._paint_target().is_empty(), "Target Painter's scan finds it")
	ab.painted[int(ck.id)] = 5.0
	ok(not fe.hidden(ck), "and painted, it shows")
	ab.painted.clear()
	fe.reveal_near(ck.p, 50.0)
	ok(not fe.hidden(ck), "an ability blast knocks the cloak off")
	# bosses change tactics at half hull
	reset.call()
	var b: Dictionary = foe.call("cruiser", "vharr", g.S.player + Vector2(600, 0))
	b.boss = true
	fe.kits.erase(int(b.id))
	fe.step(wi, 0.05)
	b.hp = cb.hp_cap(b) * 0.4
	fe.step(wi, 0.05)
	ok(fe.enraged.has(int(b.id)) and int(fe.stats.enraged) >= 1, "a boss changes tactics at half hull")
	reset.call()
	fe.clear()


## Space combat overhaul stage 2 (ship_guns.gd): gun types per hardpoint.
func test_ship_guns():
	var df = g.dogfight
	var cb = g.combat
	var sg = g.sguns
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	df.clear()
	sg.st().fit.clear()
	sg.st().ammo.clear()
	var n: int = sg.hardpoints().size()
	ok(n > 0 and sg.fit().all(func(k): return k == "laser"), "every hardpoint starts with a laser repeater")
	# buy a cannon: it fits the first hardpoint, costs credits and loads ammo
	g.S.credits = 100000.0
	var c0 := float(g.S.credits)
	ok(sg.buy("cannon") and sg.kind(0) == "cannon" and float(g.S.credits) < c0 and int(sg.ammo_list()[0]) == sg.ammo_max(0), "buying a cannon fits it and loads it")
	# firing spends rounds, rearming refills them
	var foe: Dictionary = cb.spawn(wi, "vharr", "corvette", g.S.player + Vector2(200, 0))
	g.S.facing = 0.0
	for i in range(10):
		sg.fire(foe, 50.0, 0.1)
	ok(int(sg.ammo_list()[0]) < sg.ammo_max(0), "cannon fire spends rounds")
	ok(sg.rearm_cost() > 0.0 and g.pilot.rearm() > 0.0 and int(sg.ammo_list()[0]) == sg.ammo_max(0), "rearming refills the cannon")
	# a dry cannon stays silent
	var a: Array = sg.ammo_list()
	a[0] = 0
	sg.st().ammo[str(int(g.S.hull_id))] = a
	df.clear()
	sg.cds.clear()
	for i in range(5):
		sg.fire(foe, 50.0, 0.1)
	ok(not df.b_kind.has(1), "a dry cannon doesn't fire")
	# profiles: cannon rounds reach the hull through a shield, lasers don't
	foe.sh = 500.0
	var hp0 := float(foe.hp)
	sg.apply(wi, foe, 20.0, "laser")
	ok(is_equal_approx(float(foe.hp), hp0), "a laser hit on a strong shield leaves the hull alone")
	sg.apply(wi, foe, 20.0, "cannon")
	ok(float(foe.hp) < hp0, "a cannon round gets part of its hit through the shield")
	# distortion never kills: shields drain, parts wear, then it's disabled
	foe.sh = 0.0
	hp0 = float(foe.hp)
	for i in range(200):
		sg.apply(wi, foe, 30.0, "distort")
	ok(is_equal_approx(float(foe.hp), hp0) and foe.get("disabled", false) and not cb.find(w, int(foe.id)).is_empty(), "distortion disables a ship without killing it")
	# a scattergun throws a spread of pellets; a railgun waits for its charge
	df.clear()
	sg.set_kind(0, "scatter")
	sg.cds.clear()
	sg.fire({}, 50.0, 0.05)
	ok(df.b_kind.count(2) == int(sg.t("scatter").pellets), "a scattergun fires a spread of pellets")
	df.clear()
	sg.set_kind(0, "rail")
	sg.cds.clear()
	sg.charge = 0.0
	sg.fire({}, 50.0, 0.1)
	var early: int = df.b_kind.count(3)
	for i in range(10):
		sg.fire({}, 50.0, 0.1)
	ok(early == 0 and df.b_kind.count(3) == 1, "a railgun fires once it has charged")
	# enemy guns by faction: Rustbanner cannon rounds pierce your shield
	ok(sg.enemy_kind("vharr", "small") == "laser" and sg.enemy_kind("rust", "small") == "cannon" and sg.enemy_kind("concord", "capital") == "rail", "each faction flies its own gun")
	g.S.flag_hp = cb.flag_max()
	g.pilot.st().sh_f = -1.0
	g.pilot.st().sh_r = -1.0
	cb.hit_player(10.0, "rust", g.S.player + Vector2(100, 0), sg.enemy_pierce("cannon"))
	ok(cb.flag_hp() < cb.flag_max(), "an enemy cannon round reaches your hull through a full shield")
	# every type has a model in every size, with barrels to fire from
	var HF = preload("res://src/art/hull_fit.gd")
	var bare := []
	for k in sg.ORDER:
		for sz in ["S", "M", "L", "XL"]:
			for c in ([0.0, 0.3, 0.6, 1.0] if k == "rail" else [0.0]):
				var path := "res://assets/voxel/%s.json" % HF.gun_model(k, sz, c)
				var man = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
				if man == null or man.anchors.get("tip", []).is_empty():
					bare.append(path)
	ok(bare.is_empty(), "every ship gun has a model with barrel mouths: %s" % str(bare))
	# the Ordnance Depot sells them
	var shop = preload("res://src/stations/shop_items.gd").new(g)
	var st: Array = shop.stock("ordnance")
	ok(st.any(func(it): return str(it.kind) == "shipgun" and str(it.key) == "laser") and st.filter(func(it): return str(it.kind) == "shipgun").size() == 3, "the Ordnance Depot sells three ship gun types")
	sg.st().fit.clear()
	sg.st().ammo.clear()
	g.S.flag_hp = cb.flag_max()
	w.warships = []
	df.clear()

# -------------------------------------------------------------------- law

func _law_step(docked := false):
	g.law.tick = 1.0
	g.law.step(0.01, docked)

func test_law():
	var law = g.law
	var u = g.universe
	var outer_si: int = u.first_of_security("outer")
	var outer_wi := int(g.db.systems[outer_si].first)
	law.on_crime({"kind": "murder", "wi": outer_wi, "p": Vector2.ZERO})
	ok(law.wanted(outer_si) == 0, "the Outer Rim has no law: crimes there go unreported")
	law.on_crime({"kind": "assault", "wi": 0, "p": Vector2.ZERO, "witnessed": true})
	ok(law.wanted(0) == 1, "a witnessed assault is wanted level 1")
	law.on_crime({"kind": "assault", "wi": 0, "p": Vector2.ZERO, "witnessed": true})
	ok(law.wanted(0) == 1, "more assaults don't stack: the crime stat is not touchy")
	law.on_crime({"kind": "murder", "wi": 0, "p": Vector2.ZERO, "witnessed": true})
	ok(law.wanted(0) == 3 and law.bounty_on_you() > 0.0, "murder raises it to 3 and posts a bounty on you")
	ok(law.wanted(2) == 0, "wanted levels are per jurisdiction")
	ok(law.hud_text().contains("WANTED 3"), "the HUD shows your wanted level")
	law.set_wanted(0, 0)
	law.on_crime({"kind": "trespass", "wi": 0, "p": Vector2.ZERO, "witnessed": true})
	ok(law.fines(0) == 500.0 and law.wanted(0) == 0, "trespass is a fine, not a warrant")
	g.S.credits = 5000.0
	law.on_dock()
	ok(law.fines(0) == 500.0 and float(g.S.credits) == 5000.0, "docking no longer takes fines on its own (v0.26)")
	ok(law.pay_record(0) and law.fines(0) == 0.0 and float(g.S.credits) == 4500.0, "fines are paid at a Security office")
	law.set_wanted(0, 1)
	ok(law.pay_record(0) and law.wanted(0) == 0 and float(g.S.credits) == 4500.0 - law.settle_fee(), "wanted level 1 can be settled at the station")
	# unpaid fines become a warrant
	law.on_crime({"kind": "illegal_mining", "wi": 0, "p": Vector2.ZERO, "witnessed": true})
	law.st().fines["0"].since = float(g.S.play_time) - law.FINE_GRACE - 1.0
	_law_step()
	ok(law.wanted(0) == 1, "fines left unpaid for 30 minutes turn into wanted level 1")
	# police respond at wanted 2+
	var w: Dictionary = g.S.worlds[0]
	w.warships = []
	g.S.player = Vector2(1500, 0)
	law.set_wanted(0, 2)
	_law_step()
	ok(not law.resp.is_empty() and law.response_left() >= law.RESP_MIN, "police are dispatched with an arrival time (%.0f s)" % law.response_left())
	ok(law.police_here(w) == 0, "and are not there yet")
	law.resp.t = 0.0
	_law_step()
	ok(law.police_here(w) > 0, "police launch at wanted level 2")
	var cop: Dictionary = {}
	for o in w.warships:
		if o.get("police", false):
			cop = o
	ok(not cop.is_empty() and g.combat.foe_of_player(cop), "police attack a wanted pilot")
	law.set_wanted(0, 0)
	_law_step()
	ok(law.police_here(w) == 0, "police stand down once you are no longer wanted")
	# shooting a police ship is a serious crime (it witnesses itself)
	var c2: Dictionary = g.combat.spawn(0, "concord", "interceptor", g.S.player + Vector2(100, 0))
	c2.police = true
	g.combat.player_damage(0, c2, 5.0)
	ok(law.wanted(0) == 2, "assaulting an officer is wanted level 2")
	law.set_wanted(0, 0)
	w.warships = []
	# a lawful ship needs weapons free to be targeted at all
	var trader: Dictionary = g.combat.spawn(0, "concord", "frigate", g.S.player + Vector2(120, 0))
	ok(not g.pilot.targetable(trader), "lawful ships are safe from your guns by default")
	g.pilot.weapons_free = true
	ok(g.pilot.targetable(trader), "weapons free lets you fire on anyone")
	g.pilot.weapons_free = false
	w.warships = []
	# wipe a level at a comms relay
	var relay: Dictionary = {}
	for wi in range(g.db.home_planets):
		if not u.lawful(g.db.system_of(wi)):
			continue
		for st in u.sites(wi):
			if str(st.kind) == "relay":
				relay = st
		if not relay.is_empty():
			break
	if not relay.is_empty():
		g.travel(int(relay.wi))
		var si: int = g.db.system_of(int(relay.wi))
		law.set_wanted(si, 3)
		g.S.player = relay.p
		for i in range(21):
			_law_step()
		ok(law.wanted(si) == 2 and law.relay_down(str(relay.id)), "hacking a comms relay wipes one level and knocks it out")
		law.set_wanted(si, 0)
		g.S.worlds[int(relay.wi)].warships = []
		g.travel(0)

## The law's notices (ui/law_card.gd) and pages (ui/law_kit.gd).
func test_law_cards():
	var lw = g.law
	var lc = g.law_card
	var si: int = lw.here()
	var keep: Dictionary = lw.st().duplicate(true)
	var hold: Dictionary = g.contraband.st().hold.duplicate()
	for k in ["wanted", "fines", "wide", "spread"]:
		lw.st()[k] = {}
	lc.clear()
	var ids := func(): return lc.queue.map(func(d): return str(d.id))
	lw.report("trespass", -1, g.S.player, {"witnessed": true, "by": "gate cameras"})
	ok(ids.call() == ["fine"] and str(lc.queue[0].body).contains("gate cameras"), "a fine puts up a card that says who saw it")
	lc.clear()
	lw.report("piracy", -1, g.S.player, {"witnessed": true, "victim": "concord"})
	var w: Array = lc.queue.filter(func(d): return str(d.id) == "wanted")
	ok(w.size() == 1 and int(w[0].from) == 0 and int(w[0].to) == 2 and ids.call()[0] == "wanted", "a crime lights up the wanted badges, before any other news")
	lc.push({"id": "wanted", "icon": "law", "col": Color.WHITE, "title": "again"})
	ok(ids.call().count("wanted") == 1, "a newer card replaces the one waiting")
	lc.clear()
	g.contraband.st().hold = {"starsalt": 3}
	g.contraband.resolve_scan()
	ok(ids.call()[0] == "seized" and int(lc.queue[0].goods.get("starsalt", 0)) == 3, "a scan shows what it took, then the charge")
	g.contraband.st().hold = {"starsalt": 3}
	g.smuggling.open_hail("police", si, "scan")
	ok(g.smuggling.prompt().ways.size() >= 2, "a customs hail says what each answer leads to")
	g.smuggling.hail = {}
	var Kit2 = preload("res://src/ui/law_kit.gd")
	for lvl in [0, 1, 2, 4]:
		lw.set_wanted(si, lvl)
		var box := VBoxContainer.new()
		g.ui.apps.build_law(box)
		ok(box.get_child_count() > 4 and int(Kit2.status(g).n) == lvl, "the Law page builds at wanted %d" % lvl)
		box.free()
	lc.clear()
	for k in keep:
		lw.st()[k] = keep[k]
	g.contraband.st().hold = hold

# ------------------------------------------------------------- contraband

func test_contraband():
	var cb = g.contraband
	var u = g.universe
	ok(cb.add("starsalt", 10) == 10 and cb.count("hold") == 10 and cb.count("hidden") == 0, "goods go in the open hold without a compartment")
	ok(cb.add("driftmoss", 900) == maxi(cb.HOLD, int(g.ship.st.cap)) - 10, "the smuggler's hold has a limit")
	cb.st().hold = {}
	g.S.credits = 100000.0
	ok(cb.buy_compartment() and cb.compartment_cap() == 10, "a shielded compartment can be fitted")
	cb.add("burnrush", 15)
	ok(cb.count("hidden") == 10 and cb.count("hold") == 5, "the compartment fills first")
	# a cleared hideout leaves its stash
	var hide: Dictionary = {}
	for wi in range(g.db.home_planets):
		for st in u.sites(wi):
			if str(st.kind) == "hideout":
				hide = st
		if not hide.is_empty():
			break
	cb.crates.clear()
	if not hide.is_empty():
		g.bus.emit_event("contract", {"id": hide.id, "kind": "site", "state": "done", "wi": hide.wi})
		ok(cb.crates.size() == 1 and int(cb.crates[0].wi) == int(hide.wi), "a cleared Rustbanner hideout leaves its lab stash")
		g.travel(int(hide.wi))
		var before: int = cb.total()
		g.S.player = hide.p
		cb.pickup(int(hide.wi))
		ok(cb.total() > before, "flying over the stash loads it")
		g.travel(0)
	# scans: the open hold is found, the compartment is not (frontier: no deep scan)
	g.S.current = 0
	cb.st().hold = {"starsalt": 5}
	cb.st().hidden = {"burnrush": 10}
	var w0 := law_w()
	cb.scan_by = "police"
	var found: Dictionary = cb.resolve_scan()
	ok(int(found.get("starsalt", 0)) == 5 and cb.count("hold") == 0 and cb.count("hidden") == 10, "a scan finds the open hold but not the shielded compartment")
	ok(g.law.wanted(0) == w0 + 1, "contraband found is a crime")
	g.law.set_wanted(0, 0)
	# evading a scan
	cb.st().hold = {"starsalt": 2}
	cb.start_scan(g.S.player, "police")
	g.S.player = g.S.player + Vector2(cb.EVADE_RANGE + 50.0, 0)
	cb.step_scan(0.1, false)
	ok(g.law.wanted(0) == 1 and cb.count("hold") == 2, "flying off before a scan finishes is evading")
	g.law.set_wanted(0, 0)
	# checkpoints scan you in lawful space
	var cp: Dictionary = {}
	for wi in range(g.db.home_planets):
		if not u.lawful(g.db.system_of(wi)):
			continue
		for st in u.sites(wi):
			if str(st.kind) == "checkpoint":
				cp = st
		if not cp.is_empty():
			break
	if not cp.is_empty():
		g.travel(int(cp.wi))
		g.S.player = cp.p + Vector2(100, 0)
		cb.scan_cool = 0.0
		cb.scan_t = -1.0
		cb.step_scan(0.1, false)
		ok(cb.scan_t > 0.0, "passing a customs checkpoint starts a scan")
		cb.scan_t = -1.0
		g.travel(0)
	# black market in the Outer Rim
	ok(not cb.black_market(), "lawful stations have no black market")
	var outer_si: int = u.first_of_security("outer")
	var owi: int = u.station_planet(outer_si)
	g.progress.open_system(outer_si)     # outer systems lie beyond the starting region
	g.travel(owi)
	g.S.player = Vector2(0, 60)
	ok(cb.black_market(), "Outer Rim stations run a black market")
	cb.st().hold = {"burnrush": 10}
	cb.st().hidden = {}
	var p0: float = cb.price("burnrush")
	var cr := float(g.S.credits)
	var got: float = cb.sell_all()
	ok(got > 0.0 and is_equal_approx(float(g.S.credits), cr + got) and cb.total() == 0, "fencing pays credits")
	var p1: float = cb.price("burnrush")
	ok(p1 < p0, "selling into a market lowers its price")
	cb.step(600.0, false)
	ok(cb.price("burnrush") > p1, "prices recover over time")
	g.travel(0)

func law_w() -> int:
	return g.law.wanted(0)

# --------------------------------------------------------------- merchant

func test_merchant():
	var m = g.merchant
	g.S.current = 0
	g.S.player = Vector2(0, 60)
	ok(m.docked(), "the home station hub counts as docked")
	var pr: Dictionary = m.profile(0)
	ok(pr.produces.size() >= 3 and pr.consumes.size() >= 3, "a station produces three or more goods and consumes three or more")
	var other: Dictionary = m.profile(1)
	ok(pr.produces != other.produces or pr.consumes != other.consumes, "stations differ")
	var k: String = pr.produces[0]
	var c: String = pr.consumes[0]
	ok(m.buy_price(0, k) > 0.0 and m.sell_price(0, k) == 0.0, "a producer sells but does not buy its goods")
	g.S.credits = 100000.0
	var p0: float = m.buy_price(0, k)
	var got: int = m.buy(k, 20)
	ok(got == mini(20, m.hold_cap()) and int(m.st().hold[k]) == got, "buying fills the freight hold")
	ok(m.buy_price(0, k) > p0, "buying drains stock and raises the price")
	ok(m.used() <= m.hold_cap(), "the freight hold has a cap")
	ok(not m.known(0).is_empty() and float(m.known(0).age) < 5.0, "docking records the station's prices")
	# sell where it is consumed: find a system that buys k
	var dest := -1
	for si in range(1, g.db.home_systems):
		if m.profile(si).consumes.has(k):
			dest = si
			break
	if dest >= 0:
		g.travel(g.universe.station_planet(dest))
		g.S.player = Vector2(0, 60)
		var sp0: float = m.sell_price(dest, k)
		var cr := float(g.S.credits)
		var earned: float = m.sell(k, 5)
		ok(earned > 0.0 and float(g.S.credits) > cr, "selling where a good is consumed pays")
		ok(m.sell_price(dest, k) < sp0, "selling floods demand and lowers the price")
		m.step(1.0)
		m.tick = 1.0
		g.market.inv(dest)[k] = g.market.target(dest, k)
		ok(is_equal_approx(m.sell_price(dest, k), sp0) or m.sell_price(dest, k) >= sp0 * 0.98, "prices recover")
		g.travel(0)
		g.S.player = Vector2(0, 60)
	# price data ages
	g.S.play_time = float(g.S.play_time) + m.STALE + 10.0
	ok(m.known(0).stale, "old price data is marked stale")
	m.observe(0)
	m.st().hold = {k: 4}
	# insurance
	ok(m.insure() and float(m.st().insured) > 0.0, "cargo can be insured")
	var cr2 := float(g.S.credits)
	g.bus.emit_event("ship_destroyed", {"who": "player"})
	ok(m.st().hold.is_empty() and float(g.S.credits) > cr2, "insured cargo pays out when your ship is lost")
	# contracts
	var offers: Array = m.offers(0)
	# plus the system's signature run when its drop is open (galaxy 5.2)
	var plain: Array = offers.filter(func(x): return not x.has("sig"))
	ok(plain.size() == m.OFFERS and offers.size() - plain.size() <= 1, "the station posts cargo contracts")
	var o: Dictionary = offers[0]
	o.twist = "rush"
	o.tier = 0
	ok(m.accept(int(o.id)) and m.st().jobs.size() == 1 and m.used() >= int(o.n), "accepting loads the contract cargo")
	var j: Dictionary = m.st().jobs[0]
	ok(m.time_left(j) <= m.RUSH_TIME, "rush contracts have a timer")
	j.t0 = float(g.S.play_time) - m.RUSH_TIME - 1.0
	m.step_jobs()
	ok(m.st().jobs.is_empty(), "a rush contract fails when time runs out")
	var o2: Dictionary = m.offers(0)[0]
	o2.twist = "fragile"
	o2.tier = 0
	m.accept(int(o2.id))
	var j2: Dictionary = m.st().jobs[0]
	j2.dmg = g.combat.flag_max() * 0.3
	ok(m.payout(j2) < float(j2.pay), "fragile loads pay less after hull damage")
	j2.dmg = 0.0
	var to_wi: int = g.universe.station_planet(int(j2.to))
	g.travel(to_wi)
	g.S.player = Vector2(0, 60)
	var cr3 := float(g.S.credits)
	m.step_jobs()
	ok(m.st().jobs.is_empty() and float(g.S.credits) > cr3 and int(m.st().delivered) == 1, "docking at the destination delivers the contract")
	g.travel(0)
	ok(m.hud_text() == "" or m.hud_text().begins_with("FREIGHT"), "the HUD shows freight")

func test_career_ui():
	# v0.218: the pages are picture cards; every named character has a portrait
	for tb in ["home", "people", "ships", "craft", "crew", "base", "insurance", "law", "factions", "fleet"]:
		g.ui.open(tb)
		ok(g.ui.body.find_children("*", "PanelContainer", true, false).size() >= 2, "the %s page shows cards" % tb)
	var Page = preload("res://src/ui/page_kit.gd")
	var pic = Page.face("Quill", "dealer", "cinder_hand")
	ok(pic.texture != null and pic.texture.get_width() > 0, "a portrait draws")
	pic.free()
	for tb in ["trade", "career"]:
		g.ui.open(tb)
		ok(g.ui.body.find_children("*", "Label", true, false).size() > 3, "the %s window builds" % tb)
	g.ui.close()

# ------------------------------------------------------------------ plots

func _ring_point(wi: int, k: int) -> Vector2:
	return g.claims.centre(wi, k)

func test_plots():
	var pp = g.plots
	var wi := 0
	g.S.current = 0
	var counts := {}
	for k in range(12):
		counts[pp.grade(wi, k)] = int(counts.get(pp.grade(wi, k), 0)) + 1
	ok(pp.grade(wi, 3) == pp.grade(wi, 3) and counts.size() >= 2, "plots have seeded survey grades")
	var k := 5
	ok(pp.known_grade(wi, k) == "?", "a plot's grade is unknown until surveyed")
	g.S.player = _ring_point(wi, k)
	for i in range(70):
		pp.step(0.1)
	ok(pp.surveyed(wi, k) and pp.known_grade(wi, k) != "?", "staying in a plot surveys it")
	# v0.77: no leases; drones work any open plot
	ok(not pp.has_method("lease"), "no plot leases")
	for kk in range(12):
		if g.claims.owner(wi, kk) == "":
			ok(g.claims.can_mine(wi, _ring_point(wi, kk)), "drones may work an open plot")
			break
	# contract plots
	var o: Dictionary = pp.offers(wi)[0]
	o.n = 10
	o.tier = 0      # Easy: no claim raiders
	ok(pp.accept(int(o.id)) and pp.has_rights(wi, int(o.k)), "a mining contract grants rights to its plot")
	var cr := float(g.S.credits)
	g.S.player = _ring_point(wi, int(o.k))
	pp.last_cargo = g.total(g.S.cargo)
	g.S.cargo[0] = int(g.S.cargo[0]) + 12
	pp.step(0.01)
	ok(pp.st().jobs.is_empty() and float(g.S.credits) > cr, "mining the plot completes the contract")
	# grade bonus
	var gk := -1
	for kk in range(12):
		if pp.grade(wi, kk) == "A" and not g.claims.sectors(wi)[kk].get("home", false):
			gk = kk
	if gk >= 0:
		pp.st().surveyed[pp.key(wi, gk)] = true
		g.S.cargo = g.empty_cargo()
		g.S.player = _ring_point(wi, gk)
		pp.last_cargo = 0
		pp.bonus_acc = 0.0
		g.S.cargo[0] = 10
		pp.step(0.01)
		ok(g.total(g.S.cargo) == 10 or pp.has_rights(wi, gk), "no grade bonus without rights to the plot")
		g.S.credits = 100000.0
		if not pp.has_rights(wi, gk):
			pp.st().jobs.append({"id": 998, "wi": wi, "k": gk, "n": 100000, "got": 0, "pay": 10.0, "tier": 0})
		g.S.cargo = g.empty_cargo()
		g.S.player = _ring_point(wi, gk)
		pp.last_cargo = 0
		pp.bonus_acc = 0.0
		g.S.cargo[0] = 10
		pp.step(0.01)
		ok(g.total(g.S.cargo) > 10, "a grade A plot yields extra ore")
		pp.st().jobs = pp.st().jobs.filter(func(j): return int(j.id) != 998)
	# illegal mining: a plot another faction holds
	var fk := -1
	for kk in range(12):
		if g.claims.owner(0, kk) == "" and not pp.has_rights(0, kk):
			fk = kk
			break
	ok(fk >= 0, "a free plot exists to test unlicensed mining")
	if fk >= 0:
		g.claims.sectors(0)[fk].owner = "concord"
		ok(pp.illegal(0, fk), "mining a faction's plot without rights is illegal")
		var hits := []
		var cb := func(info): hits.append(info)
		g.bus.crime.connect(cb)
		g.S.player = _ring_point(0, fk)
		pp.illegal_t = 0.0
		pp.last_cargo = g.total(g.S.cargo)
		g.S.cargo[0] = int(g.S.cargo[0]) + 3
		pp.step(0.01)
		g.bus.crime.disconnect(cb)
		var kinds: Array = hits.map(func(h): return str(h.kind))
		ok(kinds.has("illegal_mining"), "your ship mining there reports unlicensed mining")
		g.claims.sectors(0)[fk].owner = ""
	# cindrite veins exist somewhere off the core
	var veins := 0
	for w3 in range(g.db.home_planets):
		for kk in range(12):
			if pp.cindrite(w3, kk):
				veins += 1
	ok(veins > 0, "restricted Cindrite veins exist (%d plots)" % veins)
	ok(pp.career_lines().size() >= 2, "the pilot record lists plots")

# ---------------------------------------------------------------- salvage

func test_salvage():
	var sv = g.salvage
	var u = g.universe
	ok(sv.st().bps.size() == sv.STARTER_BPS, "new pilots start with %d gear blueprints" % sv.STARTER_BPS)
	var locked: Dictionary = {}
	for c in sv.gear_recipes():
		if not sv.has_bp(str(c.key)) and not g.S.owned[str(c.eq[0])].has(int(c.eq[1])):
			locked = c
			break
	if not locked.is_empty():
		ok(g.goals.craft_lock(locked).begins_with("Blueprint"), "gear without its blueprint can't be crafted")
		sv.st().bps[str(locked.key)] = true
		ok(not g.goals.craft_lock(locked).begins_with("Blueprint"), "a found blueprint unlocks the recipe")
	var before: int = sv.st().bps.size()
	var k: String = sv.grant_bp()
	ok(k != "" and sv.st().bps.size() == before + 1, "salvage can grant a new blueprint")
	var hulk: Dictionary = {}
	for wi in range(g.db.home_planets):
		for st in u.sites(wi):
			if str(st.kind) == "derelict":
				hulk = st
		if not hulk.is_empty():
			break
	ok(not hulk.is_empty(), "the home cluster has a derelict hulk")
	if hulk.is_empty():
		return
	g.travel(int(hulk.wi))
	var hid := str(hulk.id)
	var h: Dictionary = sv.hulk(hid)
	var bl: Dictionary = sv.blocks(str(h.model))
	ok(bl.img != null and bl.list.size() >= 20, "a hulk is made of voxel blocks you can scrape (%d)" % bl.list.size())
	# park at the hulk's east end: the beam takes the nearest block first
	g.S.player = hulk.p + Vector2(float(bl.w) * 0.75 * float(bl.fine) + 60.0, 0)
	ok(sv.target_hulk().get("id", "") == hid, "a hulk in beam range is the salvage target")
	var first: int = sv.nearest_block(h, g.S.player)
	ok(sv.block_pos(h, first).x > hulk.p.x, "the beam bites the side you're on")
	var steel: int = g.crafting.res_index("Steel")
	g.S.cargo[steel] = 0
	g.S.facing = PI
	var cargo0: int = g.total(g.S.cargo)
	for i in range(100):
		sv.step(0.25, true, false)
	var hs: Dictionary = sv.hulk_state(hid)
	ok(hs.cut.size() >= 2, "holding the beam scrapes blocks off one by one (%d)" % hs.cut.size())
	ok(sv.hull_left(hid) < 1.0 and sv.hulk_tex(h) != null, "the hull wears away where it's scraped")
	ok(g.total(g.S.cargo) > cargo0, "scraped blocks become reclaimed material in the hold")
	var n0: int = hs.cut.size()
	sv.step(0.5, false, false)
	ok(sv.hulk_state(hid).cut.size() == n0 and not sv.beam_on, "letting go stops the beam")
	_wash(sv, h, hulk)
	n0 = sv.hulk_state(hid).cut.size()
	# a full hold stops the scraper
	var cap: int = int(g.ship.st.get("cap", 0))
	g.S.cargo[steel] = int(g.S.cargo[steel]) + maxi(0, cap - g.total(g.S.cargo))
	for i in range(20):
		sv.step(0.25, true, false)
	ok(sv.hulk_state(hid).cut.size() == n0, "a full hold stops the scraper")
	for ci in range(g.S.cargo.size()):
		g.S.cargo[ci] = 0
	sv.strip_all(h)
	ok(sv.components_left(hid) == 0 and sv.st().rack.size() > 0, "components come loose as the hull comes apart")
	ok(sv.stripped(hid) and sv.target_hulk().is_empty(), "a stripped hulk can't be salvaged again")
	g.S.play_time = float(g.S.play_time) + sv.RESPAWN + 1.0
	ok(sv.components_left(hid) == sv.COMPONENTS and sv.hull_left(hid) == 1.0, "a fresh hulk drifts in later")
	var v: float = sv.rack_value()
	var cr := float(g.S.credits)
	sv.step(0.1, false, true)
	ok(v > 0.0 and is_equal_approx(float(g.S.credits), cr + v) and sv.rack_value() == 0.0, "docking sells the salvage rack")
	ok(sv.career_lines().size() >= 2, "the pilot record lists salvage")
	g.travel(0)

## The salvage laser (salvage_beam.gd): a steady beam from the nose that turns
## slowly, goes where you point and leaves a clean path.
func _wash(sv, h: Dictionary, hulk: Dictionary):
	var J = sv.jet
	var hid := str(h.id)
	var bl: Dictionary = sv.blocks(str(h.model))
	var dt := 1.0 / 60.0
	ok(g.audio.loops.has("wash_loop"), "wash_loop is there")
	for k in ["wash_tick", "wash_clunk", "wash_done"]:
		ok(g.audio.streams.has(k), "%s is there" % k)
	g.S.cargo.fill(0)
	sv.strip_reset(hid)
	g.S.player = hulk.p + Vector2(0, float(bl.h) * 0.75 * float(bl.fine) + 80.0)
	g.S.facing = -PI / 2.0
	# by itself: no jumps, no snapping round
	var jump := 0.0
	var spin := 0.0
	var was = null
	for i in range(60 * 12):
		sv.step(dt, true, false)
		if sv.beam_on and was != null:
			jump = maxf(jump, (was[0] as Vector2).distance_to(sv.beam_to))
			spin = maxf(spin, absf(wrapf(J.ang - was[1], -PI, PI)) / dt)
		was = [sv.beam_to, J.ang] if sv.beam_on else null
	ok(jump > 0.0 and jump < 2.0, "the spot never jumps (%.2f a frame at most)" % jump)
	ok(spin <= J.TURN_ON + 0.01, "the burning beam turns slowly (%.2f rad/s)" % spin)
	ok(J.emitter().distance_to(g.S.player + Vector2(0, -40)) < 40.0, "it leaves the ship at the nose")
	ok(sv.hulk_state(hid).cut.size() >= 2, "sweeping by itself it clears patches (%d)" % sv.hulk_state(hid).cut.size())
	# by hand: along a line, back and forth, and only that path is clean
	sv.step(dt, false, false)
	sv.strip_reset(hid)
	for i in range(60 * 20):
		var x := pingpong(float(i) * 0.4, 60.0) - 30.0
		sv.step(dt, true, false, hulk.p + Vector2(x, 10.0))
	var off := 0.0
	for i in sv.hulk_state(hid).cut:
		off = maxf(off, absf(sv.block_pos(h, int(i)).y - hulk.p.y - 10.0))
	ok(sv.hulk_state(hid).cut.size() >= 3 and off <= J.brush() + 6.0, "pointing washes a path where you sweep (%d patches, %.0f off the line)" % [sv.hulk_state(hid).cut.size(), off])
	ok(J.left(h) < sv.hull_left(hid) and sv.hulk_tex(h) != null, "half worn patches show and count")
	# the hit: the metal glows where the beam is and cools behind it, each patch
	# jolts the hulk, and the cut is drawn at the height the metal has now
	ok(J.heat.has(hid) and not J.heat[hid].is_empty(), "the metal glows under the beam")
	ok(J.kick_id == hid and J.shove(hid).length() <= J.JOLT and J.shove("other") == Vector2.ZERO, "a patch going jolts its own hulk")
	var gone := int(sv.hulk_state(hid).cut[0])
	var still: int = J.blocks_left(h).filter(func(i): return not J.wear[hid].has(i) and float(bl.list[i].vol) > float(bl.total) / bl.list.size())[0]      # a solid one
	ok(sv.height_at(h, sv.block_pos(h, still)) > 0.0 and sv.height_at(h, sv.block_pos(h, gone)) < float(bl.depth) * 1.5 * float(bl.fine), "the metal has a height to hit")
	ok(sv.height_at(h, h.p + Vector2(2000, 0)) == 0.0, "and none off the hulk")
	# pointing behind you, the head takes its time
	var a0: float = J.ang
	for i in range(30):
		sv.step(dt, true, false, g.S.player + Vector2(10, 100))
	ok(absf(wrapf(J.ang - a0, -PI, PI)) < 0.5, "it can't whip round")
	for i in range(int(J.COOL * 60.0) + 5):
		sv.step(dt, false, false)
	ok(J.heat.is_empty() and J.shove(hid) == Vector2.ZERO, "and it all cools and settles once the beam is off")
	g.S.player = hulk.p + Vector2(float(bl.w) * 0.75 * float(bl.fine) + 60.0, 0)
	g.S.facing = PI

## The ship's nose follows the salvage laser, as ship.gd turns it in flight.
func _swing_ship(dt: float):
	var jet = g.salvage.jet
	var face = jet.face()
	if face != null:
		var rate: float = jet.turn_rate(INF) * dt
		g.S.facing = float(g.S.facing) + clampf(wrapf(float(face) - float(g.S.facing), -PI, PI), -rate, rate)

## Satellites and orbital debris (orbit_junk.gd): every planet has fields, a
## piece is cut up like a small hulk, and a clearance job counts them.
func test_orbit_junk():
	var J = g.junk
	var sv = g.salvage
	g.travel(0)
	var kinds := {}
	var clear := true
	for wi in range(g.db.home_planets):
		ok(J.fields(wi).size() >= 2, "planet %d has debris fields (%d)" % [wi, J.fields(wi).size()])
		for f in J.fields(wi):
			for s in g.universe.sites(wi):
				clear = clear and (f.p as Vector2).distance_to(s.p) > 500.0
			for h in f.pieces:
				kinds[str(h.kind)] = true
	ok(clear, "fields keep clear of the orbital sites")
	ok(kinds.size() == J.KINDS.size(), "every kind of piece turns up in the home cluster (%d of %d)" % [kinds.size(), J.KINDS.size()])
	for k in J.KINDS:
		ok(sv.blocks("vx_junk_" + k).img != null and sv.blocks("vx_junk_" + k).list.size() >= 8, "%s has a model to cut" % k)
	for k in J.LIVE:
		ok(ResourceLoader.exists("res://assets/voxel/vx_junk_sat_%s_on.png" % k), "%s flies in service too" % k)
	var f0: Dictionary = J.fields(0)[0]
	ok((f0.p as Vector2).length() < 3200.0, "one field is a short flight from the station (%d)" % int((f0.p as Vector2).length()))
	# charting
	J.st().seen.clear()
	g.S.player = f0.p + Vector2(J.SEE_R + 1500.0, 0)
	ok(J.marks(0).is_empty(), "a field is not on the map until it is charted")
	g.explore.ping_cd = 0.0
	g.explore.ping()
	ok(J.marks(0).has(f0), "a scanner ping charts it")
	# cut the satellite up with the beam
	var h: Dictionary = f0.pieces[0]
	var id := str(h.id)
	ok(J.KINDS[h.kind].has("sat") and J.piece(id) == h, "a dead satellite sits in the middle")
	for i in range(g.S.cargo.size()):
		g.S.cargo[i] = 0
	sv.st().rack = {}
	g.S.player = h.p + Vector2(0, 60)
	g.S.facing = -PI / 2.0
	ok(str(sv.target_hulk().get("id", "")) == id, "the piece nearest you is the target")
	var sats: int = int(J.st().sats)
	var t := 0.0
	while not sv.stripped(id) and t < 60.0:
		sv.step(1.0 / 30.0, true, false)
		_swing_ship(1.0 / 30.0)
		t += 1.0 / 30.0
	ok(sv.stripped(id) and t > 3.0 and t < 50.0, "holding the beam cuts it up in %.1f s" % t)
	ok(g.total(g.S.cargo) >= 1, "its metal is in the hold (%d)" % g.total(g.S.cargo))
	ok(sv.st().rack.size() >= 1 and sv.rack_value() > 0.0, "its parts are on the salvage rack")
	ok(int(J.st().sats) == sats + 1 and (sv.hulk_state(id).cut as Array).is_empty(), "it is counted, and the save keeps no list of blocks")
	ok(sv.hulk(id).is_empty() and J.left(f0) == f0.pieces.size() - 1, "it is gone from the field")
	# the rest, then they drift back
	for p in f0.pieces:
		sv.strip_all(p)
	ok(J.left(f0) == 0 and not J.marks(0).has(f0), "a cleared field leaves the map")
	g.S.play_time = float(g.S.play_time) + J.RESPAWN + 1.0
	J.prune()
	ok(J.left(f0) == f0.pieces.size(), "debris drifts back in later")
	# a working satellite: held off at first, then theft
	var up: Array = J.live(0)
	ok(not up.is_empty() and J.in_service(up[0]), "a working satellite flies near the station")
	var sid := str(up[0].id)
	g.S.player = up[0].p + Vector2(0, 50)
	g.S.facing = -PI / 2.0
	g.S.velocity = Vector2(300, 0)
	for i in range(120):
		sv.step(1.0 / 30.0, true, false)
	ok(J.in_service(up[0]), "firing as you fly past does nothing to it")
	g.S.velocity = Vector2.ZERO
	sv.step(0.0, false, false)
	for i in range(int((J.GRACE - 0.5) * 30.0)):
		sv.step(1.0 / 30.0, true, false)
	ok(J.in_service(up[0]), "the beam holds off with a warning first")
	var crimes: Array = []
	var hear := func(c): crimes.append(str(c.kind))
	g.bus.crime.connect(hear)
	sv.st().rack = {}
	for i in range(1500):
		if not sv.stripped(sid):
			sv.step(1.0 / 30.0, true, false)
			_swing_ship(1.0 / 30.0)
	g.bus.crime.disconnect(hear)
	ok(sv.stripped(sid) and crimes == ["sat_theft"], "holding on steals it, one crime (%s)" % str(crimes))
	ok(sv.st().rack.size() == 2, "it holds two good parts")
	ok(int(g.authority.penalty("sat_theft", 0)[0]) == 1 and g.authority.penalty("sat_theft", g.universe.outlaw_si()).is_empty(), "wanted 1 under Concord law, legal at Gallows Rock")
	g.law.set_wanted(0, 0)
	# close in, whichever way it has turned, the sweep never gets stuck
	var clock := float(g.time)
	var slow := 0.0
	for i in range(6):
		g.time = 100.0 + i * 17.0
		var s: Dictionary = up[i % up.size()]
		sv.strip_reset(str(s.id))
		g.S.cargo.fill(0)
		g.S.player = s.p + Vector2(0, 50)
		sv.step(0.0, false, false)
		var took := 0.0
		while not sv.stripped(str(s.id)) and took < 60.0:
			sv.step(1.0 / 30.0, true, false)
			_swing_ship(1.0 / 30.0)
			took += 1.0 / 30.0
		slow = maxf(slow, took)
	g.time = clock
	g.law.set_wanted(0, 0)
	ok(slow < 45.0, "a satellite comes apart however it has turned (%.0f s at most)" % slow)
	# the clearance job
	var o := {"id": 9950, "faction": "concord", "kind": "salvage", "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": 0, "sweep": 1}
	var rw := {"credits": 0.0, "items": {}, "rep": 1.0}
	ok(g.jobs.make(o, rw, 0) and int(o.sweep) == J.JOB_PIECES[int(o.tier)], "a clearance job can be made: %s" % str(o.get("text", "")))
	o.reward = rw
	g.S.contracts.offers.append(o)
	var b: Dictionary = g.brief.briefing(o)
	ok(str(b.text) != "" and not "{" in str(b.text), "it has a briefing: %s" % str(b.text).left(50))
	ok(g.economy.accept(9950), "and can be taken")
	g.travel(int(o.planet))
	o.erase("mtwist")
	var tg: Dictionary = g.jobs.target(o)
	ok(J.job_left(o).size() == int(o.sweep) and tg.p in J.job_left(o).map(func(x): return x.p), "its marker is on a piece still to cut")
	for p in J.job_left(o):
		ok(not sv.hulk(str(p.id)).is_empty(), "%s is there to cut" % p.name)
		sv.strip_all(p)
		g.jobs.step(int(o.planet), g.S.player, 0.1)
	ok(not g.S.contracts.active.has(o), "cutting up every piece finishes it")
	J.prune()
	ok(sv.st().hulks.keys().filter(func(k): return str(k).begins_with("junk:j")).is_empty(), "the job's pieces leave nothing in the save")
	g.travel(0)

# ---------------------------------------------------------------- explore

func test_explore():
	var ex = g.explore
	var u = g.universe
	var gen := -1
	for si in range(g.db.home_systems, g.db.systems.size()):
		if g.progress.system_open(si):
			continue
		for j in g.galaxy.sys(si).lanes:
			if g.progress.system_open(int(j)):
				gen = si
		if gen >= 0:
			break
	ok(gen >= 0, "an uncharted system sits on a lane from the home cluster")
	if gen < 0:
		return
	var wi: int = u.station_planet(gen)
	g.galaxy.reveal(gen, 1)
	# jump from the open neighbour (long routes take several jumps of fuel)
	for j in g.galaxy.sys(gen).lanes:
		if g.progress.system_open(int(j)):
			g.travel(int(g.db.systems[int(j)].first))
			break
	u.st().drive = u.DRIVE_TANK
	ok(ex.chart_lock(wi) == "" and u.travel_lock(wi) == "", "a mapped neighbour can be jumped to with no permit")
	u.st().drive = u.DRIVE_TANK
	# lanes leave from jump gates (gates.gd): Jump here heads for the gate, the gate jumps
	ok(u.go(wi), "Jump here sets off for the jump gate")
	var gt: Dictionary = g.gates.first_gate(gen)
	if not gt.is_empty():
		g.S.player = Vector2(gt.p)
		for _i in range(400):
			g.gates.step(0.1)
			if int(g.S.current) == wi:
				break
	ok(int(g.S.current) == wi and g.progress.system_open(gen), "jumping in charts the system and opens it")
	ok(ex.data_value() >= ex.CHART_VALUE, "charting logs exploration data")
	# signals at a wild planet
	var sig_wi := -1
	for w2 in range(g.db.home_planets):
		if ex.signals(w2).size() > 0:
			sig_wi = w2
			break
	ok(sig_wi >= 0, "planets carry scanner signals")
	if sig_wi < 0:
		return
	g.travel(sig_wi)
	var s0: Dictionary = ex.signals(sig_wi)[0]
	ok(not ex.found(str(s0.id)), "signals are hidden until you ping")
	# out of range: nothing
	g.S.player = s0.p + Vector2(ex.PING_RANGE + 400.0, 0)
	ex.ping_cd = 0.0
	ex.ping()
	ok(not ex.found(str(s0.id)), "a signal beyond the ping's reach stays hidden")
	ok(ex.ping() == -1, "the scanner has a cooldown")
	ok(ex.st().ratings.has(str(sig_wi)), "a ping learns the planet's colony rating")
	# near the edge: a faint contact
	g.S.player = s0.p + Vector2(ex.PING_RANGE - 200.0, 0)
	ex.ping_cd = 0.0
	ok(ex.ping() >= 1 and ex.found(str(s0.id)) and not ex.locked(str(s0.id)), "a far signal comes back as a faint contact")
	var d_far: float = ex.doubt(str(s0.id))
	g.S.player = s0.p + Vector2(ex.LOCK_R + 600.0, 0)
	ex.ping_cd = 0.0
	ex.ping()
	ok(ex.doubt(str(s0.id)) < d_far and ex.doubt(str(s0.id)) > 0.0, "pinging from closer shrinks the circle of doubt")
	g.S.player = s0.p + Vector2(ex.LOCK_R - 100.0, 0)
	ex.ping_cd = 0.0
	ex.ping()
	ok(ex.locked(str(s0.id)), "close in, the contact locks")
	var d0: float = ex.data_value()
	if str(s0.kind) == "derelict":
		var dh: Dictionary = g.salvage.hulk("deep:" + str(s0.id))
		ok(not dh.is_empty(), "a locked derelict is a hulk you can scrape")
		g.salvage.strip_all(dh)
		ok(ex.done(str(s0.id)) and ex.data_value() > d0 and ex.derelicts(sig_wi).is_empty(), "stripping a deep-space derelict logs it and it's gone")
	else:
		g.S.player = s0.p + Vector2(ex.RESOLVE_R * 3.0, 0)
		ex.step(0.1, false)
		ok(not ex.done(str(s0.id)), "a locked signal waits for you to fly through it")
		g.S.player = s0.p
		ex.step(0.1, false)
		ok(ex.done(str(s0.id)) and ex.data_value() > d0, "flying through a locked signal scans it")
	# every kind turns up somewhere
	var kinds := {}
	for w3 in range(g.db.planets.size()):
		for sg in ex.signals(w3):
			kinds[str(sg.kind)] = true
	ok(kinds.has("anomaly") and kinds.has("derelict"), "anomalies and deep-space derelicts are among the signals (%s)" % str(kinds.keys()))
	# hidden caves
	var cave: Dictionary = {}
	for w4 in range(g.db.planets.size()):
		var cs: Array = ex.caves(w4)
		if not cs.is_empty():
			cave = cs[0]
			break
	ok(not cave.is_empty(), "some planets have cave sites")
	if not cave.is_empty():
		var cwi: int = g.landing.body_wi(str(cave.body))
		g.travel(cwi)
		ok(g.landing.lock(str(cave.key)).begins_with("Hidden"), "a cave stays hidden until you ping its planet (%s)" % g.landing.lock(str(cave.key)))
		g.S.player = g.landing.corridor(str(cave.body), cwi)
		ex.ping_cd = 0.0
		var dc: float = ex.data_value()
		ex.ping()
		ok(ex.cave_known(cave) and not g.landing.lock(str(cave.key)).begins_with("Hidden") and ex.data_value() > dc, "a ping near the planet finds its caves and logs survey data")
	var cr := float(g.S.credits)
	var v: float = ex.data_value()
	ex.step(0.1, true)
	ok(is_equal_approx(float(g.S.credits), cr + v) and ex.data_value() == 0.0, "docking sells exploration data")
	ok(ex.career_lines().size() >= 2, "the pilot record lists exploration")
	g.travel(0)

# ------------------------------------------------------- mercenary/pirate

func test_merc():
	var mc = g.merc
	var cb = g.combat
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	mc.st().cz_t = 9999.0
	mc.st().trader_t = 9999.0
	# escort
	var esc: Dictionary = {}
	for i in range(6):
		for o in mc.offers(wi):
			if str(o.kind) == "escort":
				esc = o
		if not esc.is_empty():
			break
		mc.st().offers.erase(str(wi))
	ok(not esc.is_empty(), "the board posts escort contracts")
	if not esc.is_empty():
		esc.tier = 0      # Easy: the starter ship can take it
		ok(mc.accept(int(esc.id)), "an escort contract can be taken")
		var j: Dictionary = mc.job(int(esc.id))
		var f: Dictionary = cb.find(w, int(j.ship))
		ok(not f.is_empty() and f.get("convoy", false), "the freighter launches from the station")
		var cr := float(g.S.credits)
		var raided := false
		for i in range(2000):
			g.S.player = f.p + Vector2(0, 80)
			mc.step(0.1)
			if j.get("raided", false) and not raided:
				raided = true
				# clear the raiders for the test
				for o in w.warships.duplicate():
					if o.has("prey"):
						w.warships.erase(o)
			if mc.job(int(esc.id)).is_empty():
				break
		ok(raided, "raiders come for the convoy on the way")
		ok(mc.job(int(esc.id)).is_empty() and float(g.S.credits) > cr, "the freighter arrives and the escort pays")
	# raiders go for their prey
	w.warships = []
	var f2: Dictionary = cb.spawn(wi, "concord", "frigate", Vector2(2000, 0))
	var r: Dictionary = cb.spawn(wi, "rust", "gunship", Vector2(2100, 0))
	r.aggro = true
	r.prey = int(f2.id)
	cb.ai_ship(wi, w, r, 0.1)
	ok(int(r.tid) == int(f2.id), "raiders target the convoy they were sent for")
	w.warships = []
	# bounty
	var bo: Dictionary = {}
	for i in range(8):
		for o in mc.offers(wi):
			if str(o.kind) == "bounty":
				bo = o
		if not bo.is_empty():
			break
		mc.st().offers.erase(str(wi))
	ok(not bo.is_empty(), "the board posts bounty contracts")
	if not bo.is_empty():
		bo.tier = 0
		mc.accept(int(bo.id))
		var bj: Dictionary = mc.job(int(bo.id))
		g.travel(int(bj.wi))
		var bw: Dictionary = g.S.worlds[int(bj.wi)]
		bw.warships = []
		g.S.player = bj.p + Vector2(300, 0)
		mc.step(0.1)
		var ace: Dictionary = {}
		for o in bw.warships:
			if int(o.get("bounty", -1)) == int(bo.id):
				ace = o
		ok(not ace.is_empty(), "the outlaw ace waits at the target")
		var cr2 := float(g.S.credits)
		cb.destroy(int(bj.wi), ace)
		mc.step(0.1)
		ok(mc.job(int(bo.id)).is_empty() and float(g.S.credits) > cr2, "killing the ace pays the bounty")
		bw.warships = []
		g.travel(0)
		wi = 0
		w = g.S.worlds[0]
	# conflict zone bonds
	mc.start_cz(wi)
	var vh: Dictionary = {}
	var n_c := 0
	for o in w.warships:
		if str(o.get("cz", "")) == "vharr":
			vh = o
		elif str(o.get("cz", "")) == "concord":
			n_c += 1
	ok(not vh.is_empty() and n_c > 0, "a conflict zone pits the Concord against the Vharr")
	var cr3 := float(g.S.credits)
	cb.player_damage(wi, vh, 1e6)
	ok(float(g.S.credits) > cr3 and float(mc.st().bonds) > 0.0, "a Vharr kill in the zone pays a combat bond")
	w.warships = []
	mc.st().cz = {}
	# wingmen
	g.S.credits = 100000.0
	var cp = g.captains
	cp._make()
	var ci := 3
	cp.rec(ci).feel = 0
	ok(not mc.join_wing(ci) and mc.wing_refusal(ci) != "", "a captain who hardly knows you won't fly with you")
	cp.rec(ci).feel = 1
	ok(mc.join_wing(ci) and cp.out(ci) and cp.whereabouts(ci) == "Flying with you", "one who likes you will, and is off their route")
	var wing: Dictionary = {}
	for o in w.warships:
		if o.get("wing", false):
			wing = o
	ok(not wing.is_empty() and str(wing.fac) == "you" and str(wing.model) == cp.model(ci), "the wingman flies with you in their own ship")
	g.S.player = Vector2(1500, 0)
	wing.p = Vector2(1400, 300)
	var e: Dictionary = cb.spawn(wi, "rust", "fighter", Vector2(1700, 0))
	e.aggro = true
	mc.step_wing(w, 0.1)
	ok(int(wing.tid) == int(e.id), "the wingman engages what threatens you")
	w.warships.erase(e)
	var cr4 := float(g.S.credits)
	mc.tick = 1.0
	mc.step(0.01)
	ok(float(g.S.credits) < cr4, "wingmen draw a wage")
	mc.leave_wing(ci)
	ok(mc.wing().is_empty() and not cp.out(ci) and not w.warships.any(func(o): return o.get("wing", false)), "let go, they are back on their route")
	mc.join_wing(ci)
	for o in w.warships.filter(func(x): return x.get("wing", false)):
		cb.destroy(wi, o)
	mc.tick = 1.0
	mc.step(0.01)
	ok(mc.wing().is_empty() and not cp.pod_of(ci).is_empty() and not w.warships.any(func(o): return o.get("wing", false)), "shot down, they are in a pod and no other ship comes")
	cp.pods().clear()
	cp.rec(ci).out = 0.0
	# an old save's hired help is paid back
	mc.wing().append({"name": "Pike", "cls": "interceptor"})
	g.roles.st().squad = [{"name": "Ayo"}, {"name": "Quill"}]
	g.pilot.st().erase("crew")
	cr4 = float(g.S.credits)
	g.roles._settle_old()
	g.roles._settle_old()
	ok(mc.wing().is_empty() and not g.roles.st().has("squad") and is_equal_approx(float(g.S.credits) - cr4, g.pay.grown(2500.0, 1) + 2.0 * g.pay.grown(450.0, 2)), "nameless hired help is paid back, once")
	w.warships = []
	ok(mc.career_lines().size() >= 2, "the pilot record lists mercenary work")

func test_pirate():
	var mc = g.merc
	var cb = g.combat
	var wi := 0
	var w: Dictionary = g.S.worlds[0]
	w.warships = []
	mc.st().cz_t = 9999.0
	mc.spawn_trader(wi)
	var tr: Dictionary = {}
	for o in w.warships:
		if o.get("trader", false):
			tr = o
	ok(not tr.is_empty() and tr.get("scripted", false), "traders run lanes through lawful space")
	var p0: Vector2 = tr.p
	mc.step(1.0)
	ok(tr.p != p0, "a trader moves along its lane")
	g.S.player = tr.p + Vector2(200, 0)
	var lawful: bool = str(tr.fac) != "rust"
	var w0: int = g.law.wanted(0)
	var hits := []
	var cbk := func(info): hits.append(str(info.kind))
	g.bus.crime.connect(cbk)
	ok(mc.interdict() and not tr.get("scripted", true), "interdiction pulls a trader out of its run")
	if lawful:
		ok(hits.has("piracy"), "interdicting a lawful trader is piracy")
	tr.disabled = true
	var freight0: int = g.merchant.used() + g.contraband.total()
	g.S.player = tr.p
	g.pilot.loot(wi, tr)
	g.bus.crime.disconnect(cbk)
	# v0.38: the hold cracks open and loader drones haul the crates aboard
	g.haul.tag_near()
	for i in range(2400):
		g.haul.step(0.05, false)
		if g.haul.tagged_left() == 0 and g.haul.busy() == 0:
			break
	ok(g.merchant.used() + g.contraband.total() > freight0 and not w.warships.has(tr), "boarding a disabled trader takes its cargo")
	g.haul.clear()
	g.law.set_wanted(0, 0)
	# Clan runners are fair game
	var runner: Dictionary = cb.spawn(wi, "rust", "corvette", Vector2(2000, 0))
	runner.outlaw = true
	ok(cb.foe_of_player(runner) and g.pilot.targetable(runner), "Rustbanner runners can be attacked without weapons free")
	w.warships = []
	g.merchant.st().hold = {}
	g.contraband.st().hold = {}
	g.contraband.st().hidden = {}

# ------------------------------------------------------- v0.173 ore sales

## Mined ore no longer sells at your drop-off: it stores materials and the
## money ores stay aboard until a station market buys them.
func test_ore_sales():
	var ind = g.industry
	var home: Dictionary = g.fleet.dropoff(g.S.worlds[0], Vector2(0, 40))
	g.S.player = Vector2(0, 40)
	ok(ind.in_drop_zone(home, g.S.player), "your hub's drop zone is here")
	g.S.cargo[18] = 20     # gold (money ore)
	g.S.cargo[1] = 30      # iron (crafting material)
	g.progress.discover(18, g.S.player)   # catalogued already: no bounty muddles the sums
	g.progress.discover(1, g.S.player)
	var cr0 := float(g.S.credits)
	var iron0 := int(g.S.stock[1])
	ind.step_dropoff(0, home)
	ok(int(g.S.cargo[18]) == 20 and float(g.S.credits) == cr0, "gold stays in the hold: nothing sells at the drop-off")
	ok(int(g.S.cargo[1]) == 0 and int(g.S.stock[1]) == iron0 + 30, "iron goes into your stores")
	ok(g.universe.has_station(0) or ind.hold_lock(18) != "", "no market to sell on where there's no station")
	var sp: int = g.universe.station_planet(1)
	g.travel(sp)
	ok(g.universe.has_station(sp) and ind.hold_lock(18) == "", "a station market takes gold")
	var offer: Dictionary = ind.hold_offer()
	ok(int(offer.n) == 20 and float(offer.cr) > 0.0, "the hold's offer counts the gold")
	var cr1 := float(g.S.credits)
	var paid: float = ind.sell_hold()
	ok(paid > 0.0 and float(g.S.credits) >= cr1 + paid and int(g.S.cargo[18]) == 0, "selling at the station pays and empties the hold")
	ok(ind.sell_hold() == 0.0, "nothing left to sell")
	g.travel(0)

# ------------------------------------------------------------- v0.23 base

func test_base():
	var bs = g.base
	ok(not bs.chosen() and bs.base_wi() == 0, "a new game has no base chosen yet (Terra by default)")
	ok(bs.hub_kind(0) == "hub", "your base has your hub")
	ok(bs.hub_kind(1) == "none", "another planet of your home system has open space at the centre")
	var sp: int = g.universe.station_planet(1)
	ok(bs.hub_kind(sp) == "station", "another system's capital has a trade station, not a base")
	g.rocks.ensure(1)
	var d: Dictionary = g.fleet.dropoff(g.S.worlds[1], Vector2(0, 40))
	ok(str(d.key) == "none" and not g.industry.in_drop_zone(d, Vector2(0, 40)), "no ore drop where you have no base")
	# remote hauling
	g.travel(1)
	g.S.credits = 50000.0
	ok(bs.hauler_lock() == "", "a hauler can be rented away from your base")
	ok(bs.call_hauler(false) and not bs.hauler().is_empty(), "renting brings a hauler and crew")
	ok(float(g.S.credits) == 50000.0 - bs.rent_cost(), "renting costs credits")
	var h: Dictionary = bs.hauler()
	g.S.cargo[1] = 40
	h.p = g.S.player + Vector2(30, 0)
	bs.step(0.1, true)
	ok(bs.hold_n(h) == 40 and g.total(g.S.cargo) == 0, "pressing F by the hauler tips your hold into it")
	bs.send_home(h)
	for i in range(400):
		bs.step(0.25, false)
		if bs.hauler().is_empty():
			break
	ok(bs.hauler().is_empty() and bs.st().trips.size() == 1, "the hauler jumps out with the load")
	var before: int = int(bs.st().delivered)
	for i in range(100):
		bs.step(1.0, false)
	ok(int(bs.st().delivered) == before + 40 and bs.st().trips.is_empty(), "the ore reaches your base")
	# a contract supplies one
	g.plots.st().jobs.append({"id": 999, "wi": 1, "k": 0, "n": 50, "pay": 100.0, "got": 0})
	var cr := float(g.S.credits)
	bs.step(0.1, false)
	ok(not bs.hauler().is_empty() and bs.hauler().supplied and float(g.S.credits) == cr, "a mining contract supplies a hauler for free")
	# losing it
	var lost0: int = int(bs.st().lost)
	g.combat.destroy(1, bs.hauler())
	ok(int(bs.st().lost) == lost0 + 1, "a destroyed hauler loses its load")
	# choosing another base
	ok(bs.choose(1), "a base can be set up in another system")
	var gw: int = g.universe.station_planet(2)
	ok(bs.base_wi() == gw and int(g.S.current) == gw and bs.chosen(), "choosing a base moves you there (%d %d %d)" % [bs.base_wi(), int(g.S.current), gw])
	ok(bs.has_hub(gw) and not bs.has_hub(0), "the new base has your hub; Terra no longer does")
	ok(int(g.pilot.st().med_wi) == gw, "the med bay is at your base")

## Character customisation: buy and wear styles, colours cycle, armour and
## helmets change your on-foot stats, guns and health shots.
func test_personal():
	var p = g.personal
	g.S.credits = 100000.0
	ok(p.owns("hair", "crop") and not p.owns("hair", "mohawk"), "you start with a few hair styles")
	# v0.28: the original spacer's helmet is the starting look, and comes off
	ok(str(p.look().helmet) == "classic" and p.owns("helmet", "classic"), "you start in the original spacer's helmet")
	ok(g.gear.store_worn("helmet") and str(p.look().helmet) == "" and g.gear.stored_helmets().has("classic"), "the helmet comes off (and waits on the shelf)")
	ok(g.gear.wear_stored("helmet", "classic") and str(p.look().helmet) == "classic", "and goes back on")
	var oldc := {"char": {"look": {"head": "round", "skin": 1, "hair": "crop", "hair_col": 1, "suit_col": 0, "helmet": "", "helmet_col": 9, "torso": "", "torso_col": 9},
		"owned": {"hair": ["", "crop"], "helmet": ["", "dome"], "torso": [""]}}}
	p.store_migrate(oldc, 20)
	ok(str(oldc.char.look.helmet) == "classic" and (oldc.char.owned.helmet as Array).has("classic"), "older saves put the spacer's helmet on")
	oldc.char.look.helmet = ""
	p.store_migrate(oldc, 20)
	ok(str(oldc.char.look.helmet) == "", "taking it off sticks after the next load")
	ok(p.buy("hair", "mohawk") and p.owns("hair", "mohawk"), "the barber sells new styles")
	var hp0: float = p.max_hp()
	ok(p.buy("torso", "medium") and p.wear("torso", "medium") and p.max_hp() > hp0 and p.damage_cut() > 0.0, "armour adds health and cuts damage")
	ok(p.buy("helmet", "combat") and p.wear("helmet", "combat") and p.max_shield() > 0.0, "a helmet gives a shield")
	var c0 := int(p.look().suit_col)
	p.cycle("suit_col", 1)
	ok(int(p.look().suit_col) != c0, "suit colour cycles at the mirror")
	ok(p.buy_gun("smg") and p.st().guns.size() >= 2, "guns can be bought")
	p.add_gun("energy", 3)
	ok((p.st().guns + g.loadout.stowed() + g.gear.rack()).any(func(gd): return p.gun_name(gd).to_lower().contains("relic")), "loot guns carry a rarity")

## On-foot contracts: offers, the back room lock, boarding a derelict,
## Stamina on foot is for rolls and sprinting, and comes back by itself.
## Hunger and thirst run down as you play and slow that and your healing;
## food from the pouch fills them, not the stamina.
func test_stamina(room):
	var p = g.personal
	var gr = g.gear
	var nd = g.needs
	var was := {}
	for k in ["fed", "sip", "hunger", "thirst"]:
		was[k] = p.st().get(k)
	var pouch0: Dictionary = gr.st().pouch.duplicate()
	p.st().fed = 0.0
	p.st().sip = 0.0
	nd.put("hunger", 100.0)
	nd.put("thirst", 100.0)
	var cap: float = p.stamina_cap()
	var regen: float = p.stamina_regen()
	var heal: float = p.medpen_heal()
	room.player.stam = cap
	room.player.roll_cd = 0.0
	room.player.roll = 0.0
	room.roll()
	ok(absf(float(room.player.stam) - (cap - p.ROLL_STAMINA)) < 0.01, "a slide in a fight spends stamina")
	room.give_dodge(500.0)
	ok(is_equal_approx(float(room.player.stam), cap), "stamina given back stops at the top")
	room.player.roll = 0.0
	room.player.roll_cd = 0.0
	room.player.stam = 5.0
	room.roll()
	ok(float(room.player.roll) <= 0.0, "too winded to roll")
	room.player.stam_t = room.t - 5.0
	room.step_stamina(1.0)
	ok(absf(float(room.player.stam) - (5.0 + regen)) < 0.01, "stamina comes back on its own")
	# hunger and thirst
	nd.put("hunger", nd.EASY)
	ok(is_equal_approx(p.stamina_regen(), regen) and is_equal_approx(p.medpen_heal(), heal), "half full, you feel nothing")
	for k in nd.NEEDS:
		nd.put("hunger", 100.0)
		nd.put("thirst", 100.0)
		nd.put(k, 20.0)
		ok(p.stamina_regen() < regen and p.medpen_heal() < heal and p.stamina_cap() == cap, "%s slows stamina and healing" % k)
		nd.put(k, 0.0)
		ok(is_equal_approx(p.stamina_regen(), regen * nd.WORST), "and at worst leaves some of it")
	nd.put("hunger", 100.0)
	nd.put("thirst", 100.0)
	p.step(600.0)
	ok(nd.value("thirst") < nd.value("hunger") and nd.value("hunger") < 95.0 and nd.value("thirst") > 80.0, "both run down as you play, thirst faster")
	p.step(1.0e6)
	ok(nd.value("hunger") == 0.0 and nd.value("thirst") == 0.0 and p.stamina_regen() > 0.0, "an empty bar never kills you")
	gr.st().pouch = {}
	ok(not room.eat_food(), "an empty pouch has nothing to eat")
	room.player.stam = 5.0
	nd.put("thirst", 100.0)
	gr.st().pouch = {"tea": 1, "ration": 1}
	ok(room.eat_food() and int(gr.st().pouch.get("ration", 0)) == 0 and nd.value("hunger") == float(p.FOODS.ration.food) and float(room.player.stam) == 5.0, "hungry, you eat the most filling dish, and it leaves stamina alone")
	nd.put("hunger", 100.0)
	nd.put("thirst", 10.0)
	gr.st().pouch = {"tea": 1, "ration": 1}
	ok(room.eat_food() and int(gr.st().pouch.get("tea", 0)) == 0 and nd.value("thirst") > 60.0, "thirsty, you drink")
	ok(p.food_buff("cut") > float(p.FOODS.ration.cut), "a meal and a drink both count")
	ok(not p.food_text(p.FOODS.ration).contains("stamina") and p.food_text(p.FOODS.ration).contains("food"), "food says what it fills")
	ok(p.FOODS.values().all(func(f): return float(f.get("food", 0.0)) + float(f.get("water", 0.0)) > 0.0 and not f.has("stam")), "every dish fills something")
	for k in ["hunger", "thirst"]:
		p.st().erase(k)
	ok(nd.value("hunger") == 100.0 and nd.value("thirst") == 100.0, "an older save starts full")
	for k in was:
		if was[k] == null:
			p.st().erase(k)
		else:
			p.st()[k] = was[k]
	gr.st().pouch = pouch0

## fighting, loot, finishing; illegal jobs give a crimestat and dying with
## one wakes you in prison.
func test_ground():
	var gr = g.ground
	gr.st().done = 0
	g.S.erase("bmarket")
	gr.abandon()
	ok(gr.offers("legal").size() >= 3, "the contract hub has offers")
	ok(gr.hidden_lock() != "", "the Black Market wants a known face first")
	var m: Dictionary = t.wreck_job()
	m.tier = 1      # Easy: the starter ship can take it
	m.type = "clear"
	m.tier = 1      # offers can roll a tier above yours (locked): take one you can
	m.wi = int(g.S.current)
	ok(gr.accept(str(m.id)) and not gr.active().is_empty(), "accepting a contract makes it active")
	g.S.player = gr.site_pos(gr.active())
	g.S.velocity = Vector2.ZERO
	gr.armed = true
	gr.step(0.1)
	var room = g.scenes.mode_node
	ok(g.scenes.mode == "derelict" and room != null and room.has_method("shoot_at"), "flying to the site boards it on foot")
	if room == null:
		return
	ok(room.enemies.size() >= 3 and room.covers.size() >= 4 and room.rooms.size() >= 5, "the site has rooms, cover and guards (%d guards, %d cover, %d rooms)" % [room.enemies.size(), room.covers.size(), room.rooms.size()])
	ok(room.cover_mult(Vector2(0, 0), Vector2(0, 0)) == 1.0, "no cover, full damage")
	if not room.covers.is_empty():
		var c: Rect2 = room.covers[0]
		var p := c.get_center() + Vector2(0, c.size.y * 0.5 + 8.0)
		ok(room.cover_mult(p, p + Vector2(0, -200)) == 0.5, "cover halves damage from the far side")
	room.player.ammo = 5
	var e: Dictionary = room.enemies[0]
	e.role = ""
	# stand 40 wu off the guard, on open floor with a clear shot
	room.player.p = e.p + Vector2(40, 0)
	for k in range(8):
		var sp: Vector2 = e.p + Vector2.from_angle(TAU * k / 8.0) * 40.0
		if not room.blocked(sp, 7.0) and room.los(sp, e.p):
			room.player.p = sp
			break
	var shots := 0
	while not e.dead and shots < 60:
		room.player.reload = 0.0
		room.player.ammo = 5
		room.shoot_at(e.p)
		for k in range(6):
			room.step_bullets(1.0 / 60.0)
		shots += 1
	ok(e.dead, "shooting a guard takes them down")
	test_stamina(room)
	# shops stage 2: a reload takes a spare magazine; with none the gun runs dry
	var gk := str(g.personal.gun().key)
	g.loadout.pack_take("mag:" + gk, 99)
	room.player.ammo = 0
	room.player.reload = 0.0
	room.reload()
	ok(float(room.player.reload) <= 0.0, "with no spare magazines the gun stays dry")
	g.loadout.pack_add("mag:" + gk, 2)
	g.loadout.st().erase("loose")
	room.reload()
	ok(float(room.player.reload) > 0.0, "with a spare magazine the reload starts")
	room.finish_reload()
	var mg := int(room.stats().mag)
	ok(int(room.player.ammo) == mg and g.loadout.mags(gk) == 1, "the reload loads a spare magazine from your pack")
	room.player.ammo = mg - 3
	room.reload()
	room.finish_reload()
	ok(int(room.player.ammo) == mg and g.loadout.mags(gk) == 0 and g.loadout.loose(gk) == mg - 3, "a top-up keeps the rest of the opened magazine")
	room.player.reload = 0.0
	room.player.ammo = 5
	var hp: float = room.player.hp
	room.hurt_player(10.0, room.player.p + Vector2(100, 0))
	ok(float(room.player.hp) <= hp, "you take damage (shield first)")
	if not room.crates.is_empty():
		var cr0 := float(g.S.credits)
		room.open_crate(room.crates[0])
		g.loadout.take_all(room.crates[0].items)
		ok(float(g.S.credits) > cr0, "loot crates hold credits and gear")
		room.close_loot()
	for en in room.enemies:
		en.dead = true
	room.check_objective()
	ok(room.objective.done, "clearing every guard completes the job")
	var before := float(g.S.credits)
	room.player.p = room.exit_p
	room.update_near()
	room.interact()
	ok(g.scenes.mode == "" and gr.active().is_empty() and float(g.S.credits) > before, "leaving by the airlock pays the contract")
	ok(g.bmarket.left() == 2, "a finished job is one of the three that open the Black Market")
	gr.st().done = 3
	ok(gr.hidden_lock() == "", "three open it")
	# an illegal job: steal a core, get a crimestat, die, prison
	var im: Dictionary = t.wreck_job("illegal")
	im.tier = 1      # Easy: the starter ship can take it
	im.type = "core"
	im.tier = 1
	im.wi = int(g.S.current)
	im.tier = 1          # v0.60 bands: an outer system posts Standard work and up
	ok(bool(im.illegal) and float(im.reward) > 0.0 and gr.accept(str(im.id)), "the Black Market offers illegal jobs")
	ok(gr.board(), "boarding a guarded facility")
	room = g.scenes.mode_node
	if room == null:
		return
	room.player.p = room.objective.p
	room.objective.taken = true
	g.ground.crime(im)
	room.raise_alarm()
	ok(g.law.max_wanted() >= 1, "taking the core gives you a crimestat")
	room.die()
	ok(not g.law.in_prison() and g.scenes.mode == "", "dying with a small crimestat wakes you in the med bay")
	g.law.set_wanted(g.law.here(), 0)
	gr.abandon()

## v0.47 ground tactics: the new enemy types (shield heavies, snipers,
## drones), grenades and melee, and the playtest fixes (no spawns inside
## props, rescued crew follow your footsteps).
## v0.56 planned on-foot sites: every theme and tier gives a walkable map
## with the goal far from the start, and Easy sites are smaller than Elite.
func test_site_layouts():
	var L = preload("res://src/stations/site_layout.gd")
	var bad := []
	var sizes := {}
	for theme in L.THEMES:
		for tier in [1, 3, 5]:
			# about 1 site in 100 used to lose rooms (a caved-in corner sealed a
			# door), so sample widely; 192229787 is one that did
			for sd in range(41):
				var rng := RandomNumberGenerator.new()
				rng.seed = 100 + sd if sd < 40 else 192229787
				var p: Dictionary = L.plan(theme, tier, rng)
				sizes[tier] = maxi(int(sizes.get(tier, 0)), int(p.w) * int(p.h))
				for i in range(p.rooms.size()):
					var c := Vector2i(L._c(p.rooms[i].r))
					if not p.tiles.has(c):
						bad.append("%s t%d s%d room %d centre walled" % [theme, tier, sd, i])
				if int(p.goal) == int(p.start) or int(p.dist[p.goal]) < 2:
					bad.append("%s t%d s%d goal next to start" % [theme, tier, sd])
				for dc in p.doors:
					if not p.tiles.has(dc):
						bad.append("%s t%d s%d door %s walled" % [theme, tier, sd, str(dc)])
				if theme == "derelict" and (p.breaches as Array).is_empty():
					bad.append("derelict t%d s%d has no hull breach" % [tier, sd])
	ok(bad.is_empty(), "sites: every room of every planned site is reachable and the goal is a walk away (%s)" % str(bad.slice(0, 3)))
	ok(int(sizes[1]) < int(sizes[3]) and int(sizes[3]) <= int(sizes[5]), "sites: Easy sites are smaller than Elite ones (%s)" % str(sizes))
	ok(L.theme_of("vault") == "facility" and L.theme_of("raid") == "bunker" and L.theme_of("clear") == "derelict", "sites: each job has its own kind of site")
	# each theme has its own shape: a cave's floor is mostly cavern and
	# tunnel outside the room rects, a facility's mostly inside its rooms
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 77
	# (the layouts drawn by dice: the hand-drawn ones have test_work_places)
	var WP = preload("res://src/stations/work_plans.gd")
	WP.only = "dice"
	var share := {}
	for theme in ["cave", "facility", "derelict", "bunker", "outpost"]:
		var p: Dictionary = L.plan(theme, 3, rng2)
		var inside := 0
		for t in p.tiles:
			for rm in p.rooms:
				if (rm.r as Rect2i).has_point(t):
					inside += 1
					break
		share[theme] = float(inside) / float(p.tiles.size())
	WP.only = ""
	ok(float(share.cave) < 0.5 and float(share.outpost) < 0.5 and float(share.facility) > 0.6, "sites: caves and outposts are open ground round their rooms, facilities are rooms (%s)" % str(share))

func test_ground_tactics():
	var gr = g.ground
	gr.abandon()
	var m: Dictionary = gr.make_offer(false)
	m.type = "clear"
	m.foe = "guard"
	m.tier = 3
	m.seed = 4242
	m.wi = int(g.S.current)
	gr.st().active = m
	ok(gr.board(), "board a guarded site for the tactics checks")
	var room = g.scenes.mode_node
	if room == null:
		return
	var stuck := 0
	for en in room.enemies:
		# (a deserted station's sentry turrets stand in their own pedestal)
		if room.blocked(en.p, 6.0) and not room.flies(en) and str(en.get("role", "")) != "turret":
			stuck += 1
	ok(stuck == 0, "no guard spawns inside a crate or barricade (%d stuck)" % stuck)
	# a shield heavy: shots from the front spark off, from behind they hurt
	var h: Dictionary = room.spawn_enemy(room.room_centre(4), 4, "heavy")
	h.face = 0.0
	var hp0: float = h.hp
	room.hurt_enemy(h, 20.0, h.p + Vector2(100, 0))
	var front: float = hp0 - float(h.hp)
	hp0 = h.hp
	room.hurt_enemy(h, 20.0, h.p + Vector2(-100, 0))
	var back: float = hp0 - float(h.hp)
	ok(front <= 20.0 * room.SHIELD_PASS + 0.01 and back >= 9.9, "a riot shield blocks shots from the front (%.1f) but not from behind (%.1f)" % [front, back])
	# a grenade knocks the shield aside and staggers
	room.explode(h.p + Vector2(20, 0), true)
	ok(float(h.stagger) > 0.0 and float(h.shield_down) > 0.0 and not room.shielded(h, h.p + Vector2(100, 0)), "a grenade staggers a heavy and knocks its shield aside")
	# five tiers: Easy foes are softer and hit lighter than Elite ones
	var t1: Dictionary = room.TIERS[1]
	var t5: Dictionary = room.TIERS[5]
	ok(room.TIERS.size() == 6 and float(t1.hp) < 1.0 and float(t5.hp) > float(t1.hp) and float(t5.dmg) > float(t1.dmg), "on foot: five tiers, Easy foes softer than Elite (%.2f vs %.2f hp)" % [float(t1.hp), float(t5.hp)])
	ok((t1.nades as Array).is_empty() and int(t5.extra) > int(t1.extra) and int(t5.alarm) > int(t1.alarm), "on foot: Easy foes throw no grenades; Elite sites are crowded and call bigger alarms")
	room.mission.tier = 9
	ok(room.tier_n() == 5, "on foot: an out-of-range tier reads as Elite")
	room.mission.tier = 3
	# grenades: thrown from your belt, they land short of walls and go off
	g.personal.st().grenades = 2
	room.player.p = room.room_centre(4)
	room.aim = Vector2.RIGHT
	ok(room.grenade() and room.grenades() == 1 and room.nades.size() == 1, "throwing a grenade uses one from your belt")
	var nd: Dictionary = room.nades[0]
	ok(room.los(room.player.p, nd.p1), "the grenade lands where you can see it, not through a wall")
	for k in range(80):
		room.step_nades(1.0 / 60.0)
	ok(room.nades.is_empty() and not room.blasts.is_empty(), "the grenade goes off after its fuse")
	g.personal.st().grenades = 0
	ok(not room.grenade(), "no grenade without one on your belt")
	# melee: a takedown on an unaware guard, a stagger on an alert one
	var u: Dictionary = room.spawn_enemy(room.room_centre(4) + Vector2(24, 0), 4, "")
	u.state = "patrol"
	u.face = 0.0                       # facing away from you (you're to its left)
	room.player.p = u.p - Vector2(24, 0)
	room.aim = Vector2.RIGHT
	room.melee_cd = 0.0
	room.player.roll = 0.0
	ok(room.melee() and u.dead, "a melee strike from behind on an unaware guard is a takedown")
	var a2: Dictionary = room.spawn_enemy(room.room_centre(4) + Vector2(24, 0), 4, "")
	a2.state = "fight"
	a2.face = PI
	room.melee_cd = 0.0
	var hp1: float = a2.hp
	room.melee()
	ok(float(a2.hp) < hp1 and float(a2.stagger) > 0.0 and not a2.dead, "a strike on an alert guard hurts and staggers it")
	# drones fly over cover; snipers paint you before they fire
	var dr: Dictionary = room.spawn_enemy(room.room_centre(4), 4, "drone")
	ok(room.flies(dr) and float(dr.hp) < float(hp1), "drones fly and are fragile")
	if not room.covers.is_empty():
		var c: Rect2 = room.covers[0]
		ok(room.fly(c.get_center() - Vector2(30, 0), Vector2(60, 0)).x > c.get_center().x, "a drone flies straight over cover")
	var sn: Dictionary = room.spawn_enemy(room.room_centre(4), 4, "sniper")
	ok(float(sn.range) >= room.SNIPER_R, "snipers reach further than anyone")
	# cover doesn't help against air fire
	if not room.covers.is_empty():
		var c2: Rect2 = room.covers[0]
		room.player.p = c2.get_center() + Vector2(0, c2.size.y * 0.5 + 8.0)
		room.player.roll = 0.0
		room.player.shield = 0.0
		room.player.hp = 100.0
		room.hurt_player(10.0, room.player.p + Vector2(0, -200), true)
		var air: float = 100.0 - float(room.player.hp)
		room.player.hp = 100.0
		room.hurt_player(10.0, room.player.p + Vector2(0, -200))
		var ground: float = 100.0 - float(room.player.hp)
		ok(air > ground, "drone fire ignores your cover (%.1f vs %.1f)" % [air, ground])
	room.player.hp = g.personal.max_hp()
	g.personal.st().grenades = 2
	gr.abandon()
	g.scenes.exit({})
	# the rescued crew follow your footsteps round corners
	var rm: Dictionary = gr.make_offer(false)
	rm.type = "rescue"
	rm.foe = "bandit"
	rm.tier = 1
	rm.seed = 99
	rm.wi = int(g.S.current)
	gr.st().active = rm
	ok(gr.board(), "board a rescue site")
	room = g.scenes.mode_node
	if room == null:
		return
	for en in room.enemies:
		en.dead = true
	if not room.power.is_empty():
		room.SitePower.restore(room, true)     # the goal module's blast doors open
	room.crew.following = true
	room.crew.p = room.room_centre(room.goal_room)
	var path: Array = room.path_to(room.crew.p, room.exit_p)
	room.player.p = room.crew.p
	for wp in path:
		var to: Vector2 = wp
		for k in range(240):
			var d: Vector2 = to - room.player.p
			if d.length() < 3.0:
				break
			room.player.p = room.move(room.player.p, d.normalized() * minf(d.length(), room.SPEED / 60.0), 7.0)
			room.step_crew(1.0 / 60.0)
	for k in range(240):
		room.step_crew(1.0 / 60.0)
	room.check_objective()
	ok(room.objective.done, "the rescued crew follow you all the way to the airlock (crew %d from it, you %d, path %d, at %s, end %s)" % [int(room.crew.p.distance_to(room.exit_p)), int(room.player.p.distance_to(room.exit_p)), path.size(), str(room.player.p.round()), str(path.back() if not path.is_empty() else Vector2.ZERO)])
	gr.abandon()
	g.scenes.exit({})

## Systems differ: cultures (station colours, prices, local food and gear,
## capital districts) and belts (some planets have none).
func test_cultures_belts():
	var gx = g.galaxy
	var keys := {}
	for si in range(gx.count()):
		keys[gx.culture_key(si)] = true
	ok(keys.size() >= 3, "several cultures across the galaxy (%d)" % keys.size())
	ok(gx.culture(2).key == "concord" and gx.culture(1).key == "rust", "the Core is Concord, the Outer Rim Rustbanner")
	ok(float(gx.culture(1).markup) < float(gx.culture(2).markup), "Rustbanner is cheaper than the Concord")
	ok(gx.is_capital(g.db.system_of(int(g.base.st().wi))), "your home system has a capital shopping district")
	var kinds := {}
	var none := 0
	for pi in range(g.db.planets.size()):
		var b: String = g.rocks.belt(pi)
		kinds[b] = true
		if b == "none":
			none += 1
	ok(kinds.size() >= 3 and none > 0, "belts differ between planets and some have none (%d none)" % none)
	ok(g.rocks.belt(0) != "none" and g.rocks.belt(0) != "sparse", "the home planet keeps a full belt")
	for pi in range(g.db.planets.size()):
		if g.rocks.belt(pi) == "none":
			var w: Dictionary = g.rocks.gen_world(pi)
			ok(w.rocks.is_empty() and w.get("no_belt", false), "a beltless planet has no rocks")
			break

## v0.24 ship rework: 26 branded hulls, credits only, gun sizes, insurance.
func test_ships_v24():
	var keys := []
	var cheapest := INF
	var dearest := 0.0
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		keys.append(str(h.key))
		ok(FileAccess.file_exists("res://assets/voxel/vx_ship_%s.json" % h.key), "%s has a voxel model" % h.name)
		if i != g.db.starter and not g.purchases.retired(i):
			cheapest = minf(cheapest, float(h.price))
			dearest = maxf(dearest, float(h.price))
		ok(g.purchases.retired(i) or (g.hull_lock(i) == "") != h.has("earned"), "%s is for sale for credits alone, or only earned" % h.name)
	ok(keys.size() == 104 and keys.has("scythe") and keys.has("sirocco") and keys.has("katar") and keys.has("glaive") and keys.has("margrave") and keys.has("turbot") and keys.has("blackcap") and keys.has("merlin") and keys.has("claymore") and keys.has("cormorant") and keys.has("skiff") and keys.has("nightjar") and keys.has("halberd") and keys.has("lifeline") and keys.has("ghostrunner"), "103 hulls including the new ones, the Oruun's and the Thessil's two each, the fighters and the Skiff starter")
	ok(cheapest >= 10000.0 and dearest >= 3000000.0, "ships cost from 10k up to millions")
	var old_hull := int(g.S.hull_id)
	var old_cr := float(g.S.credits)
	var old_owned: Array = g.S.hull_owned.duplicate()
	# gun sizes: an L gun beats an S gun on a cruiser, but loses most of its edge on a fighter
	var sh = g.ship
	ok(sh.gun_dps(["L"], "cruiser") > sh.gun_dps(["S"], "cruiser") * 2.5, "an L gun hits a cruiser far harder than an S gun")
	ok(sh.gun_dps(["L"], "fighter") / sh.gun_dps(["L"], "cruiser") < 0.6, "an L gun can't track a fighter well")
	ok(sh.gun_dps(["S"], "fighter") == sh.gun_dps(["S"], "cruiser"), "an S gun tracks anything")
	# agility: a Sparrow slips more fire than a Worldbreaker
	var sparrow := keys.find("sparrow")
	var wb := keys.find("worldbreaker")
	g.S.hull_id = sparrow
	var ev_small: float = g.pilot.evade()
	var shield_small: float = g.pilot.shield_max()
	g.S.hull_id = wb
	ok(ev_small < g.pilot.evade(), "small agile ships take less of the incoming fire")
	ok(g.pilot.shield_max() > shield_small * 8.0, "big ships carry far stronger shields")
	ok(g.combat.flag_size() == "capital", "the Worldbreaker counts as a capital hull")
	# credits-only purchase, insurance, loss
	var hal := keys.find("halberd")
	g.S.hull_id = 0
	g.ship.compute()
	g.S.credits = 1000000.0
	ok(g.select_hull(hal) and int(g.S.hull_id) == hal, "a Halberd can be bought with credits alone")
	ok(g.purchases.insured(hal), "v0.196: every ship you own is insured")
	var fee: float = g.purchases.insure_fee(hal)
	ok(is_equal_approx(fee, roundf(float(g.db.hull(hal).price) * 0.1 / 10.0) * 10.0), "a claim costs a tenth of the price")
	ok(g.purchases.lose_uninsured() == "Halberd" and g.S.hull_owned.has(hal) and int(g.S.hull_id) != hal and g.ownership.ready_copies(hal) == 0, "a lost ship goes into a claim and stays yours")
	g.ownership.st().claims.clear()
	g.S.credits = 1000000.0
	ok(g.select_hull(hal), "back from its claim, fly it again")
	ok(g.ship.guns(true) == ["M"], "the Halberd has an M turret")
	g.S.hull_id = old_hull
	g.S.credits = old_cr
	g.S.hull_owned = old_owned
	g.ship.compute()

# --------------------------------------------------------- v0.24 role loops

func _hull(key: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == key:
			return i
	return 0

## Scrapjaw (#82): salvage rating scales wreck yields and hulk cutting.
func test_role_salvage():
	var sv = g.salvage
	var cb = g.combat
	g.S.hull_id = 0
	ok(is_equal_approx(sv.rating(), sv.BASIC_RATING), "an ordinary hull salvages at half rate")
	g.S.hull_id = _hull("scrapjaw")
	ok(sv.rating() >= 2.0 and sv.strip_time() < sv.STRIP_TIME * 0.6, "the Scrapjaw salvages far better and scrapes hulks faster")
	g.S.hull_id = _hull("sparrow")
	ok(not sv.can_salvage(), "a scout with no hold can't salvage")
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	w.wrecks = []
	var gain := func(key: String) -> float:
		g.S.hull_id = _hull(key)
		var x := {"p": Vector2(900, 0), "fac": "rust", "cls": "corvette", "t": 0.0}
		w.wrecks.append(x)
		var c0 := float(g.S.credits)
		cb.salvage(wi, x)
		return float(g.S.credits) - c0
	var g_pro: float = gain.call("prospector")
	var g_sj: float = gain.call("scrapjaw")
	ok(g_pro > 0.0 and g_sj >= g_pro * 3.5, "a Scrapjaw strips about four times as much from a wreck (%d vs %d)" % [int(g_sj), int(g_pro)])
	g.S.hull_id = _hull("sparrow")
	var x2 := {"p": Vector2(900, 0), "fac": "rust", "cls": "corvette", "t": 0.0}
	w.wrecks = [x2]
	g.S.player = Vector2(900, 0)
	cb.step_wrecks(wi, 0.1)
	ok(w.wrecks.has(x2), "a scout flying over a wreck leaves it alone")
	w.wrecks = []
	g.S.hull_id = 0

## Ghostrunner (#83): the hidden hold no scan sees, and low signature.
func test_role_smuggler():
	var cb = g.contraband
	var u = g.universe
	g.S.hull_id = 0
	ok(cb.hidden_hold_cap() == 0, "ordinary hulls have no hidden hold")
	g.S.hull_id = _hull("ghostrunner")
	ok(cb.hidden_hold_cap() == 48 and cb.hidden_hold_room() == 48, "the Ghostrunner has a 16-cell hidden hold")
	ok(cb.add("starsalt", 52) == 52 and cb.hidden_hold_used() == 48 and cb.count("hold") == 4, "the hidden hold fills first, the rest goes in the open hold")
	# core space: deep scans find shielded compartments, never the hidden hold
	var core_wi: int = u.station_planet(u.first_of_security("core"))
	g.travel(core_wi)
	cb.scan_by = "police"
	var found_any := 0
	for i in range(30):
		var f: Dictionary = cb.resolve_scan()
		found_any += int(f.get("starsalt", 0))
	ok(found_any == 4 and cb.hidden_hold_used() == 48, "police scans (deep ones too) never see the hidden hold")
	g.law.st().wanted = {}
	g.S.hull_id = 0
	var f2: Dictionary = cb.resolve_scan()
	ok(int(f2.get("starsalt", 0)) == 48 and cb.hidden_hold_used() == 0, "goods left in a hidden hold the ship doesn't have are found")
	g.law.st().wanted = {}
	g.travel(0)
	# signature
	ok(g.pilot.signature() == 1.0, "ordinary hulls have a full signature")
	for k in ["wraith", "eclipse", "ghostrunner"]:
		g.S.hull_id = _hull(k)
		ok(g.pilot.signature() < 0.7, "the %s has a low signature" % k)
	g.S.hull_id = 0
	var r_full: float = cb.scan_range()
	g.S.hull_id = _hull("ghostrunner")
	ok(cb.scan_range() < r_full * 0.7, "police scan a stealth hull from closer in")
	# pirates see a stealth hull later
	var w: Dictionary = g.S.worlds[0]
	w.warships = []
	g.S.current = 0
	g.S.relaunch = 0.0
	g.S.player = Vector2(1500, 0)
	var seen := func(key: String) -> bool:
		g.S.hull_id = _hull(key)
		w.warships = []
		var e: Dictionary = g.combat.spawn(0, "rust", "fighter", Vector2(1500, 400))
		e.outlaw = true
		e.state = "idle"
		g.combat.ai_ship(0, w, e, 0.05)
		return str(e.state) == "engage"
	ok(seen.call("prospector"), "a pirate 400 m off spots an ordinary ship")
	ok(not seen.call("ghostrunner"), "the same pirate misses a Ghostrunner")
	# police scan range
	var lawful: bool = u.lawful(g.db.system_of(0))
	if lawful:
		w.warships = []
		var cop: Dictionary = g.combat.spawn(0, "concord", "interceptor", g.S.player + Vector2(300, 0))
		cop.police = true
		g.S.hull_id = 0
		var near_full: bool = not cb.scanner_near().is_empty()
		g.S.hull_id = _hull("ghostrunner")
		ok(near_full and cb.scanner_near().is_empty(), "a police ship 300 m off scans an ordinary ship but not a Ghostrunner")
	w.warships = []
	cb.st().hold = {}
	cb.st().ghost = {}
	g.S.hull_id = 0

## Harrow (#81): your own crew board with you, fight, go down, get revived.
func test_role_crew():
	var rl = g.roles
	var gr = g.ground
	gr.abandon()
	g.S.current = 0
	g.S.player = Vector2(0, 60)
	g.S.velocity = Vector2.ZERO
	g.S.credits = 50000.0
	g.S.hull_id = 0
	var Gen = load("res://src/onfoot/crew_gen.gd")
	var had: Array = g.crew.list().duplicate()
	g.crew.list().clear()
	for i in range(6):
		g.crew.hire(Gen.roll("land%d" % i, 1, ["human"]), 0.0)
	ok(rl.seats() == 0 and rl.squad().is_empty(), "nobody lands with you from a ship without a crew bay")
	g.S.hull_id = _hull("harrow")
	ok(rl.seats() == 4 and rl.squad().size() == 4, "the Harrow lands four of your crew")
	var c0: Dictionary = g.crew.list()[0]
	rl.keep_aboard(c0, true)
	ok(not rl.squad().any(func(c): return is_same(c, c0)) and rl.squad().size() == 4, "one you keep on the ship leaves the seat to the next")
	rl.keep_aboard(c0, false)
	var m: Dictionary = t.wreck_job()
	m.tier = 1      # Easy: the starter ship can take it
	m.type = "clear"
	m.tier = 1
	m.wi = int(g.S.current)
	gr.accept(str(m.id))
	ok(gr.board(), "boarding with crew aboard")
	var room = g.scenes.mode_node
	if room == null or not room.has_method("step_allies"):
		ok(false, "the derelict scene is up")
		return
	ok(room.allies.size() == 4, "all four crew board the derelict with you")
	var a: Dictionary = room.allies[0]
	# a guard in sight: the crew shoot it
	var e: Dictionary = room.enemies[0]
	# stand the crewman in the open with a clear line to the guard; the
	# derelict layout varies with the mission seed, so try a ring of spots
	a.p = e.p + Vector2(60, 0)
	for r in [60.0, 45.0, 80.0, 30.0]:
		var placed := false
		for k in range(16):
			var q: Vector2 = e.p + Vector2.from_angle(k * TAU / 16.0) * r
			if not room.blocked(q, 6.0) and room.los(q, e.p):
				a.p = q
				placed = true
				break
		if placed:
			break
	a.cool = 0.0
	room.bullets.clear()
	room.step_allies(0.016)
	var shot := false
	for b in room.bullets:
		if b.get("from", null) != null:
			shot = true
	ok(shot, "crew shoot the guards they can see (at %s, guard %s, %d enemies)" % [str(a.p), str(e.p), room.enemies.size()])
	# guards go for the crew too
	room.player.p = room.exit_p
	room.bullets.clear()
	var tg: Dictionary = room.target_of(e)
	ok(not tg.is_empty() and tg.ally == a, "guards target your crew when they're closer")
	# down and revive
	room.hurt_ally(a, 1000.0, e.p)
	ok(a.down and room.downed() == 1, "crew go down when hurt badly")
	room.player.p = a.p + Vector2(10, 0)
	room.update_near()
	ok(room.near != null and str(room.near.kind) == "revive", "standing over downed crew offers a revive")
	room.interact()
	ok(not a.down and float(a.hp) > 0.0 and int(rl.st().revives) == 1, "a revive gets them back on their feet")
	# follow
	for al in room.allies:
		al.p = room.exit_p
	room.player.p = room.exit_p + Vector2(0, 0)
	for en in room.enemies:
		en.dead = true
	room.player.p = room.room_centre(room.start_room)
	for k in range(120):
		room.step_allies(1.0 / 30.0)
	ok(room.allies[1].p.distance_to(room.player.p) < 120.0, "crew follow you")
	# leave early with one down
	room.hurt_ally(room.allies[2], 1000.0, room.player.p)
	room.player.hp = g.personal.max_hp() - 30.0
	var cr := float(g.S.credits)
	for en in room.enemies:
		en.dead = false
	room.objective.done = false
	room.player.p = room.exit_p
	room.leave()
	ok(g.scenes.mode == "" and float(g.crew.list()[2].hurt) > 0.0 and is_equal_approx(float(g.S.credits), cr) and rl.squad().size() == 4 and not rl.squad().any(func(c): return is_same(c, g.crew.list()[2])), "whoever is left down is hurt and rests, and the next takes the seat")
	ok(rl.injury() > 20.0, "your injuries carry over from the site")
	rl.step(0.1, false)
	ok(rl.injury() > 20.0, "injuries stay without a med bay")
	# finish the job
	ok(gr.board(), "boarding again")
	room = g.scenes.mode_node
	if room == null:
		return
	ok(room.allies.size() == 4, "four come back in")
	ok(float(room.player.hp) < g.personal.max_hp(), "you board still hurt")
	for en in room.enemies:
		en.dead = true
	room.check_objective()
	room.player.p = room.exit_p
	room.update_near()
	room.interact()
	ok(g.scenes.mode == "" and rl.squad().size() == 4 and int(rl.st().missions) == 1, "a finished mission counts, and the crew are still yours")
	g.crew.st().list = had
	rl.set_injury(0.0)
	g.S.hull_id = 0

## Lifeline (#84): rescue calls pay more in a med-bay ship; the med bay heals.
func test_role_rescue():
	var rl = g.roles
	g.S.current = 0
	g.S.player = Vector2(0, 60)
	var offs: Array = rl.offers(0)
	ok(offs.size() == rl.RESCUE_OFFERS, "the station posts rescue calls")
	var run := func(key: String) -> float:
		var o: Dictionary = rl.offers(0)[0]
		o.tier = 0
		rl.accept(int(o.id))
		var r: Dictionary = rl.rescue(int(o.id))
		r.wi = 0
		r.p = Vector2(2200, 0)
		g.S.hull_id = _hull(key)
		g.S.player = r.p + Vector2(20, 0)
		g.S.velocity = Vector2.ZERO
		rl.tick = 1.0
		rl.step(0.1, false)
		var aboard: bool = r.aboard
		g.S.player = Vector2(0, 60)
		var c0 := float(g.S.credits)
		rl.tick = 1.0
		rl.step(0.1, true)
		ok(aboard and rl.rescue(int(o.id)).is_empty(), "%s: survivors picked up and delivered" % key)
		return (float(g.S.credits) - c0) / float(o.pay)
	var k_plain: float = run.call("prospector")
	var k_life: float = run.call("lifeline")
	ok(is_equal_approx(k_plain, 1.0) and is_equal_approx(k_life, rl.LIFELINE_BONUS), "rescues pay %d%% more flown in the Lifeline" % int((rl.LIFELINE_BONUS - 1.0) * 100.0))
	# losing the ship loses the survivors
	var o2: Dictionary = rl.offers(0)[0]
	o2.tier = 0
	rl.accept(int(o2.id))
	rl.rescue(int(o2.id)).aboard = true
	g.bus.emit_event("ship_destroyed", {"who": "player", "cls": "", "p": Vector2.ZERO, "wi": 0, "by": ""})
	ok(rl.rescue(int(o2.id)).is_empty(), "survivors aboard are lost with your ship")
	# med bay
	g.S.hull_id = 0
	rl.set_injury(40.0)
	g.S.player = Vector2(3000, 0)
	rl.step(0.1, false)
	ok(rl.injury() == 40.0, "injuries last in an ordinary ship")
	g.S.hull_id = _hull("lifeline")
	rl.step(0.1, false)
	ok(rl.injury() == 0.0, "the Lifeline's med bay heals you to full on board")
	g.S.hull_id = 0
	rl.set_injury(25.0)
	rl.step(0.1, true)
	ok(rl.injury() == 0.0, "a station's med bay heals you when you dock")
	ok(rl.career_lines().size() >= 2, "the pilot record lists rescues")

## Hound: tracks bounty targets from further out and takes them alive.
func test_role_bounty():
	var mc = g.merc
	var cb = g.combat
	g.S.hull_id = 0
	var base_r: float = mc.track_range()
	g.S.hull_id = _hull("hound")
	ok(mc.track_range() >= base_r * 1.45 and mc.cells() == 1, "the Hound tracks from 1.5x as far and has a prisoner cell")
	mc.st().cz_t = 9999.0
	mc.st().trader_t = 9999.0
	var bo: Dictionary = {}
	for i in range(10):
		for o in mc.offers(0):
			if str(o.kind) == "bounty":
				bo = o
		if not bo.is_empty():
			break
		mc.st().offers.erase("0")
	ok(not bo.is_empty(), "a bounty contract is on the board")
	if bo.is_empty():
		return
	bo.tier = 0
	mc.accept(int(bo.id))
	var j: Dictionary = mc.job(int(bo.id))
	g.progress.open_system(g.db.system_of(int(j.wi)))   # the target can sit in another system
	g.travel(int(j.wi))
	ok(int(g.S.current) == int(j.wi), "flown to the bounty's planet")
	var w: Dictionary = g.S.worlds[int(j.wi)]
	w.warships = []
	g.S.player = (j.p as Vector2) + Vector2(1800, 0)
	g.S.hull_id = 0
	mc.step_bounty(j)
	ok(not j.get("spawned", false), "an ordinary scanner can't find the target from 1800 m")
	g.S.hull_id = _hull("hound")
	mc.step_bounty(j)
	ok(j.get("spawned", false), "the Hound picks the target up from 1800 m")
	ok(mc.hud_text().begins_with("BOUNTY"), "the HUD tracks the bounty")
	var ace: Dictionary = mc.bounty_ship(j)
	ok(not ace.is_empty(), "the named target is out there")
	if ace.is_empty():
		return
	ace.sh = 0.0
	cb.player_damage(int(j.wi), ace, 1e6)
	ok(w.warships.has(ace) and ace.get("disabled", false), "a ship with a prisoner cell disables the target instead of killing it")
	var pay := float(j.pay)
	var c0 := float(g.S.credits)
	g.S.player = ace.p
	g.pilot.loot(int(j.wi), ace)
	ok(mc.job(int(bo.id)).is_empty() and is_equal_approx(float(g.S.credits) - c0, roundf(pay * mc.CAPTURE_MULT)) and int(mc.st().captured) == 1, "taken alive: the bounty pays %.1fx" % mc.CAPTURE_MULT)
	ok(not w.warships.has(ace), "the prisoner leaves with you")
	w.warships = []
	g.travel(0)
	g.S.hull_id = 0

## Strengths live in the stats: no hidden per-ship perks besides the hub.
func test_role_no_perks():
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		if h.has("special"):
			ok(str(h.special) == "hub", "%s has no hidden perk besides the hub" % h.name)
	g.S.current = 0
	g.S.hull_id = 0
	var m0: float = g.fleet.damage_mult(0)
	g.S.hull_id = _hull("tender")
	ok(is_equal_approx(g.fleet.damage_mult(0), m0), "the fleet-command hull has no hidden drone damage bonus")
	g.S.hull_id = 0

## v0.24 showroom: hull sheet text, brand/class browsing, paint and mods.
func test_showroom_v24():
	var rf = g.purchases.refit
	var ws = g.ui.w_ship
	var solids: Array = rf.PAINTS.filter(func(pp): return str(pp.get("kind", "basic")) == "basic" and not pp.has("col2"))
	ok(solids.size() >= 8 and solids.size() <= 14, "8 to 14 solid paint colours")
	var sig_makers := {}
	var facs := {}
	for pp in rf.PAINTS:
		if str(pp.get("kind", "")) == "maker":
			sig_makers[str(pp.brand)] = true
		if str(pp.get("kind", "")) == "faction":
			facs[str(pp.faction)] = true
	ok(sig_makers.size() == 8 and facs.size() >= 2, "a signature livery for each of the eight makers (%d) and liveries for the factions you can befriend (%d)" % [sig_makers.size(), facs.size()])
	for m in rf.MODS:
		ok(float(m.k) >= 0.03 and float(m.k) <= 0.05, "%s is a minor tweak (3-5%%)" % m.name)
	# every hull lands in exactly one class group and one brand group
	var by_cls := 0
	var by_brand := 0
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		if ws.CLASSES.has(str(h.cls)):
			by_cls += 1
		if (ws.EARNED_BRANDS if h.has("earned") else ws.BRANDS).has(ws.main_brand(h)):
			by_brand += 1
	ok(by_cls == g.db.data.HULLS.size() and by_brand == g.db.data.HULLS.size(), "every hull appear when browsing by class and by brand")
	ok(ws.brand_match(g.db.hull(15), "WarTech Arms") and ws.brand_match(g.db.hull(15), "Optimus Heavy Industries"), "a collaboration shows under both makers")
	ok(ws.brand_match(g.db.hull(23), "Optimus Heavy Industries") and ws.main_brand(g.db.hull(23)) == "Optimus Heavy Industries", "Scrapjaw files under Optimus")
	ok(ws.mounts_text(["Lm", "Lm", "M", "M"], false) == "2×M" and ws.mounts_text(["Lm", "Lm", "M", "M"], true) == "2×L", "mining mounts are listed apart from guns")
	ok(ws.loadout_text(g.db.hull(18)) == "Guns 2×XL  •  Turrets 2×L", "the Paragon's sheet lists guns and turrets by size")
	ok(ws.hull_stats(19)["Hull"] > ws.hull_stats(6)["Hull"], "stat sheet: a Worldbreaker out-hulls a Sparrow")
	# exchange cards
	var items = preload("res://src/stations/shop_items.gd").new(g)
	var stock: Array = items.stock("yard")
	# v0.77: a Frontier or Outer Rim station lists its fighters for sale
	# first; v0.85: and no hull it would refuse to sell
	var fs: Array = g.purchases.station_hulls(int(g.S.current)).filter(func(i): return not g.S.hull_owned.has(i))
	var lead: Array = stock.slice(0, fs.size()).map(func(it): return int(it.key))
	var only_fs: bool = stock.all(func(it): return str(it.kind) != "hull" or fs.has(int(it.key)))
	ok(lead == fs and only_fs and stock.any(func(it): return str(it.kind) == "shipdir"), "the yard sells only the station's small ships and says where bigger ones are sold")
	var card: Dictionary = items.info({"kind": "hull", "key": 21})
	ok(str(card.desc).contains("Class M") and str(card.desc).contains("Insured") and not str(card.desc).contains("tier"), "hull cards show class and insurance, not tiers")
	# paint and mods
	var old_hull := int(g.S.hull_id)
	var old_cr := float(g.S.credits)
	var old_owned: Array = g.S.hull_owned.duplicate()
	var hal := 21
	g.S.credits = 2000000.0
	ok(not rf.apply_paint(hal, "glacier"), "an unowned ship can't be painted")
	g.select_hull(hal)
	var cr := float(g.S.credits)
	ok(rf.apply_paint(hal, "glacier") and is_equal_approx(float(g.S.credits), cr - 4000.0), "an M-class paint job costs 4,000")
	ok(rf.paint_color(g.S, hal) == Color("#7fe6ff"), "the paint is stored on the hull")
	ok(rf.paint_price(hal, "warcrimson") == 2000.0, "a maker's house colour is half price")
	rf.apply_paint(hal, "")
	cr = float(g.S.credits)
	ok(rf.apply_paint(hal, "glacier") and float(g.S.credits) == cr, "re-applying an owned scheme is free")
	# v0.80 liveries: two-tone trim, maker signatures, faction liveries, the paint shop
	ok(rf.paint_accent(g.S, hal) == Color(Color("#7fe6ff").r * 0.74, Color("#7fe6ff").g * 0.74, Color("#7fe6ff").b * 0.74, 1.0), "a solid colour keeps its darker trim")
	var hb := str(g.db.hull(hal).get("brand", ""))
	var own_sig := ""
	var other_sig := ""
	for pp in rf.PAINTS:
		if str(pp.get("kind", "")) == "maker":
			if hb.contains(str(pp.brand)) and own_sig == "":
				own_sig = str(pp.key)
			elif not hb.contains(str(pp.brand)) and other_sig == "":
				other_sig = str(pp.key)
	ok(own_sig != "" and rf.paint_lock(hal, own_sig) == rf.ONLY and rf.paint_lock(hal, other_sig).begins_with("Only on"), "a maker's signature livery fits only that maker's hulls, and only the auctions still have it")
	ok(not rf.paints_for(hal).any(func(pp): return str(pp.key) == other_sig), "other makers' signatures aren't listed for a hull")
	rf.give(hal, own_sig)
	ok(rf.paint_accent(g.S, hal) == Color(str(rf.paint_def(own_sig).col2)) and rf.paints_for(hal).any(func(pp): return str(pp.key) == own_sig), "a signature livery you own is listed and paints its own trim colour")
	ok(not rf.apply_paint(hal, other_sig), "another maker's signature can't be bought")
	if not g.S.has("standing"):
		g.S.standing = {}
	var old_st = g.S.standing.get("rust", 0.0)
	g.S.standing["rust"] = 0.0
	ok(rf.paint_lock(hal, "fac_rust").begins_with("Needs Friendly"), "a faction livery needs Friendly standing")
	g.S.standing["rust"] = 60.0
	var rust_here: bool = g.reputation.station_faction(g.reputation.here()) == "rust"
	ok(rf.paint_lock(hal, "fac_rust") == ("" if rust_here else "Sold at %s stations" % g.reputation.name_of("rust")), "a faction livery is sold at that faction's stations")
	g.S.standing["rust"] = old_st
	var vx = preload("res://src/art/voxel.gd").new(g)
	vx.set_tint(54, Color("#ffffff"), Color("#ff0000"))
	var vx_ok: bool = vx.tints_img.get_pixel(54, 1).r > 0.9 and vx.tints_img.get_pixel(54, 1).g < 0.1
	vx.set_tint(55, Color("#ffffff"))
	vx_ok = vx_ok and absf(vx.tints_img.get_pixel(55, 1).r - 0.74) < 0.02
	rf.paint_into(vx, 54, g.S, hal)
	var coat_ok: bool = 254 - vx.tints_img.get_pixel(54, 0).a8 == hal
	vx.set_tint(54, Color("#ffffff"))
	coat_ok = coat_ok and vx.tints_img.get_pixel(54, 0).a8 == 255
	ok(vx_ok, "voxel tint slots carry a trim colour (a darker shade by default)")
	ok(coat_ok, "a ship's paint names its hull in the slot, and any other tint names none")
	# the table of what paint covers, a row a hull (art/voxel/pipeline/coats.py)
	var coats: Image = load("res://assets/voxel/coats.png").get_image()
	var nh: int = g.db.data.HULLS.size()
	ok(coats.get_height() == nh and nh < 200, "every hull has a row in coats.png (run coats.py after adding one)")
	var thin: Array = []
	for hi2 in range(nh):
		var hs: Dictionary = vx.sprite("vx_ship_" + str(g.db.hull(hi2).key))
		var him: Image = hs.tex.get_image()
		var seen := 0
		var under := 0
		for hx in range(0, int(hs.w), 3):
			for hy in range(0, int(hs.h), 3):
				var hc := him.get_pixel(hx, hy)
				if hc.a > 0.5:
					seen += 1
					under += int(coats.get_pixel(hc.g8, mini(hi2, coats.get_height() - 1)).r8 > 0)
		if under * 100 < seen * 30:
			thin.append("%s %d%%" % [str(g.db.hull(hi2).key), under * 100 / maxi(seen, 1)])
	ok(thin.is_empty(), "paint covers the plating of every hull: " + ", ".join(thin))
	vx.free()
	var pstock: Array = items.stock("paint")
	ok(not pstock.is_empty() and str(pstock[0].kind) == "paintshop" and pstock.slice(1).all(func(it): return str(it.kind) == "paint"), "CHROMA WORKS sells paint: its catalogue counter, then featured liveries")
	ok(pstock.any(func(it): return str(it.key) == own_sig) and items.info({"kind": "paint", "key": own_sig}).lock == "Applied", "the paint shop features your maker's signature and knows it's applied")
	var pcard: Dictionary = items.info({"kind": "paint", "key": "arctic"})
	ok(pcard.has("swatch") and (pcard.swatch as Array).size() == 2 and float(pcard.price) > 0.0 and float(pcard.price) <= 5000.0, "paint cards show main and trim colours and the price for your hull")
	rf.apply_paint(hal, "glacier")
	if g.vworld != null:
		ok(g.vworld.paint_tint().r * 255.0 > 53.5, "the flight view draws the hull in the paint slot")
	g.ship.compute()
	var top0 := float(g.ship.st.top)
	var dps0: float = g.ship.gun_dps(["M"], "frigate")
	# the old shop mods are no longer sold, but the ones a ship has still work
	g.S.mods = {str(hal): ["thrusters", "capacitors"]}
	g.ship.compute()
	ok(is_equal_approx(float(g.ship.st.top), top0 * 1.04), "tuned thrusters add 4% top speed")
	ok(is_equal_approx(g.ship.gun_dps(["M"], "frigate"), dps0 * 1.03), "gun capacitors add 3% gun damage")
	g.select_hull(0)
	g.ship.compute()
	ok(is_equal_approx(g.ship.gun_dps(["M"], "frigate"), dps0), "mods stay on their own ship")
	g.select_hull(hal)
	ok(g.purchases.lose_uninsured() == "Halberd" and rf.paint_of(g.S, hal) != "" and not rf.mods_of(g.S, hal).is_empty(), "v0.196: a lost ship keeps its paint and mods through the claim")
	g.ownership.st().claims.clear()
	g.S.hull_id = old_hull
	g.S.credits = old_cr
	g.S.hull_owned = old_owned
	g.ship.compute()

## v0.24 physical inventory: crates on a 1x1 hold grid derived from the
## cargo counts, the hidden hold, loader-robot moves, role-fitted interiors
## and personal items between your body and the ship's storage.
func test_inventory():
	var ho = g.hold
	var gr = g.gear
	ok(g.S.has("hold") and g.S.has("gear"), "new games have the hold and gear stores")
	var old := {"credits": 1.0}
	g.stores.migrate(old, 9)
	ok(old.has("hold") and old.has("gear") and (old.gear.rack as Array).is_empty(), "older saves gain empty hold and gear sections")
	# crates
	ok(ho.crates_for(1) == ["1x1"] and ho.crates_for(6) == ["1x2"] and ho.crates_for(12) == ["2x2"], "crates come in 1x1, 1x2 and 2x2")
	ok(ho.crates_for(17) == ["2x2", "1x2"] and ho.crates_for(9) == ["1x2", "1x1"], "a load takes as few crates as fit its cells")
	var keys := []
	for i in range(g.db.data.HULLS.size()):
		keys.append(str(g.db.hull(i).key))
	g.S.hull_id = keys.find("mule")
	g.ship.compute()
	ok(ho.cells() == 40, "the Mule's hold has 40 cells")
	g.S.cargo = g.empty_cargo()
	g.S.cargo[1] = 17
	g.S.cargo[5] = 4
	g.merchant.st().hold["food"] = 12
	g.contraband.st().hold["starsalt"] = 2
	var lay: Dictionary = ho.layout()
	var units := 0
	for c in lay.crates + lay.overflow:
		units += int(c.units)
	ok(units == 17 + 4 + 12 + 2, "the crates hold exactly what the cargo counts say")
	ok(int(lay.used) == 6 + 2 + 4 + 1 and lay.overflow.is_empty(), "crates take one cell per %d units" % ho.cell_units())
	var overlap := false
	var seen_cells := {}
	for c in lay.crates:
		for yy in range(int(c.y), int(c.y) + int(c.h)):
			for xx in range(int(c.x), int(c.x) + int(c.w)):
				var key := "%d,%d" % [xx, yy]
				if seen_cells.has(key) or yy * int(lay.w) + xx >= int(lay.cells):
					overlap = true
				seen_cells[key] = true
	ok(not overlap, "crates never overlap or sit outside the hold")
	# a packed-full hold overflows onto a stack instead of losing goods
	var tiny: Dictionary = ho.pack([{"id": "ore:1", "units": 30}], 4)
	var tu := 0
	for c in tiny.crates + tiny.overflow:
		tu += int(c.units)
	ok(tu == 30 and not tiny.overflow.is_empty(), "crates that don't fit are stacked, never lost")
	# hidden hold
	ok(ho.hidden_cap() == 0 and ho.to_hidden("illicit:starsalt", 2) == 0, "ordinary hulls have no hidden hold")
	g.S.hull_id = keys.find("ghostrunner")
	g.ship.compute()
	ok(ho.hidden_cells() == 16 and ho.hidden_cap() == 16 * ho.cell_units(), "the Ghostrunner hides 16 cells")
	ok(ho.to_hidden("illicit:starsalt", 5) == 2 and int(g.contraband.st().hold.get("starsalt", 0)) == 0 and ho.hidden_units() == 2, "contraband moves into the hidden hold, out of the scanned one")
	ok(ho.to_hidden("ore:1", 100) == 17 and int(g.S.cargo[1]) == 0, "ore can be hidden too")
	ok(ho.from_hidden("ore:1", 6) == 6 and int(g.S.cargo[1]) == 6 and ho.hidden_units() == 13, "hidden goods come back out")
	ok(ho.hidden_layout().crates.size() > 0, "the hidden hold has its own crate grid")
	g.S.hull_id = keys.find("mule")
	g.ship.compute()
	ho.settle()
	ok(ho.hidden_units() == 0 and int(g.S.cargo[1]) == 17 and int(g.contraband.st().hold.get("starsalt", 0)) == 2, "changing hulls returns hidden goods to the open hold")
	# loader robots: crate changes become moves
	ho.seen = {}
	ok(ho.take_moves().off.is_empty(), "the first look at the hold moves nothing")
	g.merchant.st().hold.erase("food")
	var mv: Dictionary = ho.take_moves()
	ok(mv.off == ["2x2"] and mv.on.is_empty(), "selling a crate's worth sends a robot to carry it off")
	g.S.cargo[9] = 3
	ok(ho.take_moves().on == ["1x1"], "buying or loading brings a crate aboard")
	# interiors fitted to role and size
	var lays := {}
	var all_ok := true
	for k in keys:
		var lo = gr.layout_for(keys.find(k))
		lays[k] = lo
		if lo.storage.is_empty() or int(lo.capacity().guns) <= 0:
			all_ok = false
	ok(all_ok, "every hull has somewhere to stow a weapon")
	ok(lays.sparrow.plan == "fighter" and lays.sparrow.count("tiny_locker") == 1 and lays.sparrow.first_row("hab") < 0, "small fighters get a cockpit and a tiny locker")
	ok(lays.kestrel.plan == "fighter" and lays.kestrel.count("bunk") == 0, "the Kestrel has no quarters")
	ok(lays.hound.count("cell") == 1, "the Hound carries a prisoner cell")
	ok(lays.lifeline.count("med_bed") >= 2 and lays.lifeline.count("med_station") >= 1, "the Lifeline has a proper med bay")
	ok(lays.harrow.count("bunk") >= 6 and lays.harrow.count("stand") >= 4, "the Harrow's crew bay sleeps and arms a boarding party")
	ok(lays.wraith.plan == "stealth" and lays.wraith.count("stand") <= 1 and lays.wraith.count("galley") == 0, "stealth hulls keep a small, low-key fit")
	var rows_of := func(lo, kind):
		var n := 0
		for r in lo.rows:
			if str(r[2]) == kind:
				n += 1
		return n
	ok(lays.dreadminer.plan == "industrial" and rows_of.call(lays.dreadminer, "cargo") + rows_of.call(lays.dreadminer, "workdeck") > rows_of.call(lays.dreadminer, "hab") + rows_of.call(lays.dreadminer, "crew"), "mining ships are more hold and workshop than quarters")
	var nm = lays.nomad
	ok(nm.count("wall") >= 1 and nm.count("galley") == 1 and nm.count("fridge") >= 1 and nm.count("stand") >= 1 and nm.count("bunk") >= 1 and nm.count("med_station") >= 1 and nm.has_bench, "a standard ship has a weapon wall, galley, fridge, armour stand, bunk, med station and bench")
	ok(lays.paragon.capacity().stands > lays.prospector.capacity().stands or lays.paragon.capacity().guns > lays.prospector.capacity().guns, "bigger ships carry more storage")
	# crates on the cargo bay floor
	var bay = gr.layout_for(keys.find("mule"))
	bay.refresh_crates(ho)
	ok(not bay.crate_props.is_empty() and not bay.crate_solids.is_empty(), "the cargo bay shows the hold's crates")
	# personal items
	g.S.hull_id = keys.find("nomad")
	g.ship.compute()
	var p = g.personal
	g.S.credits = 100000.0
	p.grant("torso", "medium")
	p.wear("torso", "medium")
	p.buy_gun("smg")                  # a big gun beside the sidearm
	var smg_i := -1
	for i in range(p.st().guns.size()):
		if str(p.st().guns[i].key) == "smg":
			smg_i = i
	ok(p.st().guns.size() == 2 and gr.gun_to_ship(smg_i) and gr.rack().size() == 1 and p.st().guns.size() == 1, "a weapon can be hung on the weapon wall")
	ok(not gr.gun_to_ship(0), "your last weapon stays on you")
	ok(gr.display().guns == ["smg"], "the weapon wall shows each stored weapon")
	ok(gr.gun_to_body(0) and gr.rack().is_empty(), "and taken down again")
	p.add_gun("rifle", 1)
	ok(not gr.gun_to_body(0) or p.st().guns.size() <= gr.BODY_GUNS, "you carry a limited number of weapons")
	p.buy("torso", "medium")
	ok(gr.store_worn("torso") and gr.stored_armour().has("medium") and gr.display().armour == ["medium"], "armour you take off goes on an armour stand")
	ok(gr.wear_stored("torso", "medium") and str(p.look().torso) == "medium" and gr.stored_armour().is_empty(), "and back on")
	p.st().fed = 0.0
	ok(gr.buy_food("noodles") and float(p.st().fed) > 0.0 and gr.count(gr.st().pouch) == 0, "hungry, you eat food at the stall")
	p.st().sip = 0.0
	for i in range(5):               # the first is drunk there
		gr.buy_food("tea")
	ok(gr.count(gr.st().pouch) == gr.POUCH_MAX and gr.count(gr.st().fridge) == 1, "fed, food is packed to take away: pouch first, then the fridge")
	var f0: int = gr.display().food
	ok(gr.food_to_ship("tea", 2) == 2 and gr.display().food == f0 + 2, "the fridge fills as you store food")
	ok(gr.eat("tea") and gr.food_to_body("tea", 1) == 1, "stored food can be eaten or taken")
	p.st().medpens = p.MEDPEN_MAX
	var mc := int(gr.st().medcab)
	ok(gr.buy_medpen() and int(gr.st().medcab) == mc + 1, "medpens bought with a full belt go to the med station")
	ok(gr.med_to_ship(2) == 2 and gr.med_to_body(1) == 1, "medpens move between your belt and the med station")
	# the inventory window builds
	var box := VBoxContainer.new()
	g.ui.w_inventory.build(box, "hold")
	ok(box.get_child_count() > 8, "the inventory window lists body, storage and the hold")
	box.free()

# ------------------------------------------------- v0.24 ship damage model

func test_damage_model():
	var dm = g.damage
	var pl = g.pilot
	var cb = g.combat
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	w.warships = []
	g.S.player = Vector2(2000, 0)
	g.S.facing = 0.0
	g.S.fuel = 50.0
	ok(g.S.has("damage") and dm.scar() == 0.0 and dm.spots().is_empty(), "damage: a new ship has nothing to repair")
	for k in pl.SUBSYSTEMS:
		pl.st().sub[k] = 1.0
	ok(dm.failures().is_empty() and dm.boost_ok() and not dm.guns_offline(), "damage: a healthy ship has no failures")
	# engines: weak while damaged, limp mode once failed
	var em: float = pl.engine_mult()
	g.S.velocity = Vector2.ZERO
	g.ship.fly(Vector2.RIGHT, 0.05)
	var v_full: float = (g.S.velocity as Vector2).length()
	pl.st().sub.engines = 0.02
	ok(not dm.failed("engines") and pl.engine_mult() > em * 0.4, "damage: a badly hit engine still works")
	pl.st().sub.engines = 0.0
	ok(dm.failed("engines") and is_equal_approx(pl.engine_mult(), em * dm.LIMP) and not dm.boost_ok(), "damage: engines at 0 fail into limp mode (35% thrust, no boost)")
	g.S.velocity = Vector2.ZERO
	g.S.player = Vector2(2000, 0)
	g.ship.fly(Vector2.RIGHT, 0.05)
	var v_limp: float = (g.S.velocity as Vector2).length()
	ok(v_limp < v_full * 0.4 and v_limp > v_full * 0.3, "damage: a limping ship accelerates at about 35%% (%.1f vs %.1f)" % [v_limp, v_full])
	ok(dm.sputter() <= dm.LIMP, "damage: a failed engine visibly sputters (plume x%.2f)" % dm.sputter())
	ok(str(dm.failures()).contains("ENGINES FAILED"), "damage: the HUD warns about failed engines")
	pl.st().sub.engines = 1.0
	# weapons: fixed guns go offline
	g.S.player = Vector2(2000, 0)
	var foe: Dictionary = cb.spawn(wi, "rust", "corvette", Vector2(2100, 0))
	foe.aggro = true
	pl.st().sub.weapons = 0.0
	var hp0: float = float(foe.hp) + float(foe.sh)
	cb.step_player(wi, 0.5, true)
	ok(is_equal_approx(float(foe.hp) + float(foe.sh), hp0) and dm.guns_offline(), "damage: weapons at 0 take the fixed guns offline")
	pl.st().sub.weapons = 1.0
	cb.step_player(wi, 0.5, true)
	ok(float(foe.hp) + float(foe.sh) < hp0, "damage: repaired guns fire again")
	w.warships = []
	# shields: no recharge
	pl.st().sub.shields = 0.0
	pl.st().sh_f = 1.0
	pl.st().calm = 99.0
	for i in range(5):
		pl.step(0.5, false)
	ok(pl.shield("f") <= 1.001, "damage: shields at 0 don't recharge")
	pl.st().sub.shields = 1.0
	for i in range(5):
		pl.step(0.5, false)
	ok(pl.shield("f") > 1.5, "damage: repaired shields recharge")
	# power: brownouts cut everything in bursts
	pl.st().sub.power = 0.0
	var t0: float = g.time
	g.time = 0.3
	ok(dm.power_cut() and dm.guns_offline() and dm.engines_limp() and dm.shields_offline(), "damage: a failed power core browns the ship out")
	g.time = 1.3
	ok(not dm.power_cut() and not dm.guns_offline() and dm.boost_ok(), "damage: ...and the systems flicker back on between cuts")
	var cuts := 0
	for i in range(340):
		g.time = i * 0.01
		cuts += 1 if dm.power_cut() else 0
	ok(cuts > 60 and cuts < 160, "damage: brownouts take about a third of the time (%d of 340)" % cuts)
	g.time = t0
	ok(dm.failures().size() == 1 and str(dm.failures()[0]).begins_with("POWER"), "damage: the HUD warns about failing power")
	pl.st().sub.power = 1.0
	# structural damage: the hull's self-repair stops short of it
	g.S.flag_hp = cb.flag_max()
	pl.st().sh_f = 0.0
	pl.st().sh_r = 0.0
	pl.st().calm = 0.0
	pl.take_hit(cb.flag_max() * 0.5, Vector2(2100, 0), "rust")
	ok(dm.scar() > 0.0 and dm.hull_cap() < cb.flag_max(), "damage: part of every hull hit is structural (%.2f)" % dm.scar())
	for k in pl.SUBSYSTEMS:
		pl.st().sub[k] = 1.0
	for i in range(400):
		cb.step_player(wi, 0.1, false)
	ok(is_equal_approx(cb.flag_hp(), dm.hull_cap()), "damage: the hull patches itself only up to its structural damage")
	g.S.flag_hp = cb.flag_max() * 0.3
	ok(dm.wear() > 0.6, "damage: a hull at 30%% looks battered (wear %.2f)" % dm.wear())
	g.S.flag_hp = cb.flag_max()
	ok(dm.wear() == 0.0, "damage: a whole hull looks clean")
	# repair spots: one per damaged subsystem, one per hole
	pl.st().sub.engines = 0.5
	pl.st().sub.weapons = 0.0
	dm.wounds().clear()
	for side in [-1.0, 1.0]:
		dm.tear(0.075, g.S.player + Vector2(0, 300.0 * side))
	for hw in dm.wounds():
		hw.f = 0.0
	dm.st().scar = 0.15
	var sp: Array = dm.spots()
	var kinds := {}
	var share := 0.0
	for s in sp:
		kinds[str(s.id).get_slice(":", 0)] = str(s.kind)
		share += float(s.share)
	var nh: int = dm.open_wounds().size()
	ok(nh >= 2 and sp.size() == 2 + nh and kinds.get("engines") == "fuse" and kinds.get("weapons") == "fuse" and kinds.get("hole") == "hole", "damage: each damaged system and each hole is a repair spot")
	ok(absf(share + dm.plate_cost() - pl.repair_cost()) <= 1.0, "damage: the spots add up to the station repair bill (%.0f vs %.0f)" % [share, pl.repair_cost()])
	g.S.credits = 10000.0
	ok(dm.fix("engines") and pl.sub("engines") == 1.0 and is_equal_approx(float(g.S.credits), 10000.0 - 120.0), "damage: fixing a spot yourself costs 60% of its share (120 of 200 CR)")
	dm.fix("weapons")
	var hole: Dictionary = dm.open_wounds()[0]
	var part: float = hole.c
	dm.fix("hole:%d" % int(hole.s))
	ok(absf(dm.scar() - (0.15 - part)) < 0.002 and dm.open_wounds().size() == nh - 1, "damage: mending one hole takes its share of the structural damage")
	for rest in dm.open_wounds().duplicate():
		dm.fix("hole:%d" % int(rest.s))
	ok(dm.scar() == 0.0 and dm.spots().is_empty(), "damage: mending the last hole makes the hull whole")
	dm.st().scar = 0.2
	pl.st().sub.shields = 0.3
	g.S.credits = 1.0
	ok(not dm.fix("shields") and dm.fix_lock(dm.spot_by_id("shields")) != "", "damage: no repair without the credits for the parts")
	g.S.credits = 10000.0
	ok(pl.repair_all() and dm.scar() == 0.0 and pl.sub("shields") == 1.0, "damage: the full station repair also clears hull damage")
	# repair spots sit on the walkable deck of every hull's interior
	pl.st().sub.engines = 0.2
	pl.st().sub.weapons = 0.2
	pl.st().sub.shields = 0.2
	pl.st().sub.power = 0.2
	dm.st().scar = 0.4
	var bad: Array = []
	for h in g.db.data.HULLS:
		var key := str(h.key)
		var dims := Vector2(72, 40)
		var jf := FileAccess.open("res://assets/voxel/vx_ship_%s.json" % key, FileAccess.READ)
		if jf != null:
			var jd = JSON.parse_string(jf.get_as_text())
			jf.close()
			if jd is Dictionary:
				dims = Vector2(float(jd.get("w", 72)), float(jd.get("h", 40))) * float(jd.get("fine", 1.0))
		var lay = preload("res://src/stations/ship_layout.gd").new(key, Vector2(600, 300), dims, h)
		lay.build(null)
		for id in dm.SPOT_NAMES:
			var p: Vector2 = dm.spot_pos(lay, id)
			if not lay.on_deck(p) or lay.blocked(Rect2(p - Vector2(5, 3), Vector2(10, 6)), p):
				bad.append("%s %s" % [key, id])
	ok(bad.is_empty(), "damage: every hull's fuse boxes stand on its walkable deck %s" % str(bad.slice(0, 6)))
	for k in pl.SUBSYSTEMS:
		pl.st().sub[k] = 1.0
	dm.st().scar = 0.0
	# dying resets the damage with the replacement ship
	dm.st().scar = 0.5
	g.bus.emit_event("ship_destroyed", {"who": "player", "cls": "", "p": Vector2.ZERO, "wi": wi, "by": "rust"})
	ok(dm.scar() == 0.0, "damage: a replacement ship comes without the old one's damage")

# --------------------------------------------- v0.24 save migration (#100)

func test_save_migration():
	for name in ["fresh", "demo"]:
		var s := fixture(name, "v0.23.1")
		ok(not s.is_empty(), "v0.23.1 fixture %s loads" % name)
		if s.is_empty():
			continue
		ok(int(s.get("version", 0)) == 9 and not s.has("hold") and not s.has("gear") and not s.has("paint"), "v0.23.1 fixture %s is a v9 save from before the v0.24 stores" % name)
		var credits := float(s.credits)
		var hulls: Array = s.hull_owned.duplicate()
		var hid := int(s.hull_id)
		var gal: Dictionary = s.get("galaxy", {})
		g.db.build_galaxy(int(gal.get("seed", g.db.DEFAULT_GALAXY_SEED)), int(gal.get("size", g.db.GALAXY_SYSTEMS)))
		g.S = g.saver.migrate(s)
		g.rebuild_all()
		g.ship.compute()
		ok(int(g.S.version) == g.saver.VERSION, "v0.23.1 fixture %s migrates to v%d" % [name, g.saver.VERSION])
		ok(float(g.S.credits) == credits + float(g.S.get("plans_refund", 0.0)) + float(g.S.ship_ups.refund) + float(g.S.get("route_cr", 0.0)) + float(g.S.get("company_cr", 0.0)) and g.S.hull_owned == hulls + ([] if hulls.has(g.db.starter) else [g.db.starter]) and int(g.S.hull_id) == hid, "v0.23.1 fixture %s keeps its credits and hulls" % name)
		ok(g.S.hold is Dictionary and g.S.hold.hidden is Dictionary and g.S.gear.rack is Array and g.S.roles.rescues is Array and g.S.has("damage"), "v0.23.1 fixture %s gains the hold, gear, roles and damage stores" % name)
		ok(g.S.paint == {} and g.S.paints == {} and g.S.mods == {} and g.S.insured == [], "v0.23.1 fixture %s starts with factory paint, no mods and no extra insurance" % name)
		ok(g.purchases.insured(g.db.starter) and g.ship.Refit.mult(g.S, hid, "hull") == 1.0, "v0.23.1 fixture %s: the starter is insured and no mod applies" % name)
		ok(g.combat.flag_hp() > 0.0 and g.combat.flag_hp() <= g.combat.flag_max() + 0.01 and g.damage.spots().is_empty(), "v0.23.1 fixture %s flies with a sound hull" % name)
		ok(g.hold.lots() is Array and g.gear.display() is Dictionary and g.hold.cells() > 0, "v0.23.1 fixture %s: the hold and ship storage work" % name)
		var c0 := float(g.S.credits)
		t.step(0.1, 50)
		ok(float(g.S.credits) > c0 - 1e7 and g.saver.save("user://test_v0231.save"), "v0.23.1 fixture %s runs and saves after migration" % name)
		for e in ["", ".bak1", ".bak2"]:
			if FileAccess.file_exists("user://test_v0231.save" + e):
				DirAccess.remove_absolute("user://test_v0231.save" + e)
		g.db.build_galaxy(g.db.DEFAULT_GALAXY_SEED, g.db.GALAXY_SYSTEMS)
	# a save with broken ship fields (hand-edited, or from a newer build)
	var b := fixture("fresh", "v0.23.1")
	if not b.is_empty():
		b.hull_owned = [0, 9, 999, -3, "x", 9]
		b.hull_id = 999
		b.insured = "yes"
		b.paint = {"9": "hazard", "0": "nope", "999": "hazard"}
		b.paints = {"9": ["hazard", "hazard", "bogus"], "x": ["teal"]}
		b.mods = 5
		b.hold = {"hidden": []}
		b.pilot = {"sub": {"engines": "broken", "power": 4.0}, "pips": {"wep": "x"}}
		b.flag_hp = NAN
		b.loadouts = [{"name": "old", "hull": 999, "equipment": {}}, {}, 7, {}]
		var m: Dictionary = g.saver.migrate(b)
		ok(m.hull_owned == [0, 9, g.db.starter] and int(m.hull_id) == g.db.starter, "a broken save keeps only real, owned hulls and flies the starter")
		ok(m.insured == [] and m.mods == {} and m.paint == {"9": "hazard"} and m.paints == {"9": ["hazard"]}, "a broken save's refits and insurance are cleaned up")
		ok(m.hold.hidden is Dictionary and float(m.pilot.sub.engines) == 1.0 and float(m.pilot.sub.power) == 1.0 and not m.pilot.has("pips"), "a broken save's stores get safe defaults (old power pips dropped)")
		ok(not m.has("flag_hp") and m.loadouts[0] == {} and m.loadouts[2] == {}, "a broken save's hull points and stale loadouts reset")
	# start fresh keeps a backup of the save beside it
	var path := "user://test_fresh.save"
	g.S.credits = 4321.0
	ok(g.saver.save(path), "start fresh: a save to back up")
	var bak: String = g.saver.backup_current(path)
	ok(bak != "" and FileAccess.file_exists(bak) and float(g.saver.read(bak).credits) == 4321.0, "start fresh: the current save is backed up first")
	ok(g.saver.backup_current("user://no_such.save") == "", "start fresh: nothing to back up without a save")
	for p in [path, path + ".bak1", path + ".bak2", bak]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)

## Companion bots (v0.24): buying at the high street, default names, the
## four-bot cap, free turret crew with their own aim and chips, rental only
## for the turrets without a bot, the follower on foot, and bots surviving
## the ship.
func test_companions():
	var cm = g.companions
	ok(g.S.has("companions") and cm.owned().is_empty() and int(cm.st().active) == -1, "new games have an empty companions store")
	var old := {"credits": 1.0}
	g.stores.migrate(old, 9)
	ok(old.has("companions") and (old.companions.list as Array).is_empty(), "older saves gain an empty companions section")
	var old_hull := int(g.S.hull_id)
	var old_cr := float(g.S.credits)
	var old_owned: Array = g.S.hull_owned.duplicate()
	# the shop
	var Items = load("res://src/stations/shop_items.gd")
	var items = Items.new(g)
	var zi: int = Items.zone_index("bots")
	ok(zi >= 0 and str(Items.ZONES[zi].floor) == "ship", "the Companion bots shop is on the shipworks floor")
	var stock: Array = items.stock("bots")
	var kinds: Array = []
	for it in stock:
		if str(it.kind) == "bot":
			kinds.append(str(it.key))
	ok(kinds == ["tink", "rollo", "glim"], "the shop sells Tink, Rollo and Glim")
	g.S.standing["concord"] = 0.0    # Neutral: list prices at a Concord station
	var inf: Dictionary = items.info({"kind": "bot", "key": "glim"})
	ok(float(inf.price) == 60000.0 and str(inf.model) == "vx_bot_glim" and str(inf.lock) == "", "Glim costs 60,000 CR")
	ok(float(cm.KINDS.tink.price) == 25000.0 and float(cm.KINDS.rollo.price) == 40000.0, "Tink 25,000 and Rollo 40,000 CR")
	g.S.credits = 1000000.0
	ok(items.buy({"kind": "bot", "key": "tink"}) and is_equal_approx(float(g.S.credits), 1000000.0 - 25000.0), "buying a Tink at the shop charges 25,000")
	var t1: Dictionary = cm.owned()[0]
	ok(str(t1.name) == "Tink" and int(cm.st().active) == int(t1.id), "your first bot is named Tink and follows you")
	ok(cm.buy("tink") and str(cm.owned()[1].name) == "Tink 2", "a second Tink is Tink 2")
	ok(cm.buy("rollo") and cm.buy("glim") and cm.owned().size() == 4, "you can own four bots")
	var cr := float(g.S.credits)
	ok(not cm.buy("rollo") and float(g.S.credits) == cr and cm.owned().size() == 4, "a fifth bot is refused")
	ok(str(items.info({"kind": "bot", "key": "rollo"}).lock) != "", "the shop shows the bot cap")
	g.S.credits = 1000.0
	cm.st().list.pop_back()
	ok(not cm.buy("glim") and cm.owned().size() == 3, "bots cost credits")
	g.S.credits = 1000000.0
	cm.buy("glim")
	var bots: Array = cm.owned()
	# turrets: the Leviathan has four S turrets
	g.S.hull_id = _hull("leviathan")
	g.ship.compute()
	ok(g.ship.guns(true).size() == 4 and not g.pilot.crewed(), "four idle turrets with no crew")
	ok(cm.assign(int(bots[0].id)) and cm.assign(int(bots[3].id)), "two bots take turrets")
	ok(cm.turret_map() == [int(bots[0].id), int(bots[3].id), -1, -1], "each bot crews its own turret")
	ok(g.pilot.crewed(), "bots crew turrets")
	var s_dps: float = g.ship.gun_dps(["S"], "frigate")
	ok(is_equal_approx(g.combat.turret_dps("frigate"), s_dps * 0.75 * 2.0), "bot-crewed turrets fire at 0.75 aim; idle turrets don't fire")
	var had: Array = g.crew.list().duplicate()
	g.crew.list().clear()
	var Gen = load("res://src/onfoot/crew_gen.gd")
	for j in ["cook", "gunner", "engineer"]:
		var p: Dictionary = Gen.roll("turret" + j, 1, ["human"])
		p.job = j
		g.crew.hire(p, 0.0)
	var crew: Array = g.pilot.turret_crew()
	ok(str(crew[0].by) == "bot" and str(crew[2].name) == str(g.crew.list()[1].name) and str(crew[3].name) == str(g.crew.list()[0].name) and float(crew[2].aim) > float(crew[3].aim), "the gunner takes the first turret without a bot, the cook the next, with worse aim")
	var by_crew: float = float(crew[2].aim) + float(crew[3].aim)
	ok(is_equal_approx(g.combat.turret_dps("frigate"), s_dps * (0.75 * 2.0 + by_crew)), "turret damage sums each turret's damage times its aim")
	# chips
	cr = float(g.S.credits)
	ok(cm.buy_chip(int(bots[0].id)) and is_equal_approx(float(g.S.credits), cr - 10000.0) and is_equal_approx(cm.aim(bots[0]), 0.85), "the first aim chip costs 10,000 and adds 0.10")
	ok(cm.buy_chip(int(bots[0].id)) and is_equal_approx(float(g.S.credits), cr - 35000.0) and is_equal_approx(cm.aim(bots[0]), 0.95), "the second costs 25,000: aim 0.95")
	ok(not cm.buy_chip(int(bots[0].id)) and is_equal_approx(cm.aim(bots[0]), 0.95), "aim tops out at 0.95")
	ok(is_equal_approx(g.combat.turret_dps("frigate"), s_dps * (0.95 + 0.75 + by_crew)), "a chipped bot hits harder")
	# reassigning and other hulls
	ok(cm.assign(int(bots[1].id), 0) and cm.turret_map()[0] == int(bots[1].id) and cm.crewing(bots[0]) == -1, "putting a bot on a taken turret moves the old one off")
	cm.unassign(int(bots[1].id))
	ok(cm.turret_map()[0] == -1, "a bot can leave its turret")
	g.S.hull_id = _hull("halberd")
	g.ship.compute()
	ok(cm.crewing(bots[3]) == -1 and cm.free_turrets() == ["M"], "bots crew only the hull they were assigned on")
	g.S.hull_id = _hull("leviathan")
	g.ship.compute()
	ok(cm.crewing(bots[3]) == 1, "back on the Leviathan its bot is still at turret 2")
	g.crew.st().list = had
	g.pilot.docked_rearm = false
	g.pilot.step(0.016, true)
	ok(cm.crewing(bots[3]) == 1 and g.pilot.crewed(), "bots stay at their turrets when you dock")
	# the ship goes down: bots wake up with you
	var n_bots: int = cm.owned().size()
	g.pilot.die("rust")
	ok(cm.owned().size() == n_bots, "bots are not lost with the ship")
	g.S.relaunch = 0.0
	g.S.flag_hp = g.combat.flag_max()
	# v0.71 crew jobs: engineer and co-pilot
	ok(cm.assign_job(int(bots[1].id), "engineer") and cm.job_of(bots[1]) == "engineer" and str(cm.engineer().name) == str(bots[1].name), "a bot can be your engineer")
	ok(cm.assign_job(int(bots[2].id), "copilot") and str(cm.copilot().name) == str(bots[2].name), "and another your co-pilot")
	ok(cm.assign_job(int(bots[0].id), "engineer") and cm.job_of(bots[1]) == "" and cm.job_of(bots[0]) == "engineer" and cm.crewing(bots[0]) == -1, "one engineer per ship: a new one moves the old one off (and off its turret)")
	var subs: Dictionary = g.pilot.st().sub
	subs.engines = 0.0
	subs.shields = 0.5
	ok(cm.repair_target() == "engines", "the engineer works on failed systems first")
	for i in range(400):
		cm.step_crew(0.1)
	ok(is_equal_approx(float(subs.engines), cm.FIELD_CAP) and is_equal_approx(float(subs.shields), cm.FIELD_CAP), "engineers patch systems back up to the field cap")
	ok(cm.repair_target() == "", "and leave the rest for the hangar")
	g.pilot.st().flares = 3
	g.pilot.flare_cd = 0.0
	var fl0: int = cm.flares_out
	g.pilot.launch_missile(g.S.player + Vector2(120, 0), Vector2.ZERO, -1, 1)
	for i in range(30):
		cm.step_crew(0.05)
	ok(cm.flares_out == fl0 + 1 and int(g.pilot.st().flares) == 2, "the co-pilot drops flares against a missile locked on to you")
	g.pilot.clear_missiles()
	ok(g.aboard.crewed(), "a co-pilot counts as crew to leave the seat")
	g.S.hull_id = _hull("halberd")
	g.ship.compute()
	ok(cm.copilot().is_empty() and cm.job_of(bots[2]) == "", "crew jobs belong to the hull they were given on")
	g.S.hull_id = _hull("leviathan")
	g.ship.compute()
	cm.unassign(int(bots[0].id))
	cm.unassign(int(bots[2].id))
	for k in g.pilot.SUBSYSTEMS:
		subs[k] = 1.0
	# follower
	cm.set_active(int(bots[2].id))
	ok(str(cm.active().kind) == "rollo", "any bot can be your follower")
	var ui_box := VBoxContainer.new()
	g.career_ui.build_companions(ui_box)
	ok(ui_box.get_child_count() >= 1 + bots.size(), "the Pilot record lists your companions")
	ui_box.free()
	cm.set_active(-1)
	ok(cm.active().is_empty(), "you can go without a follower")
	cm.set_active(int(bots[0].id))
	g.travel(0)
	var ex = g.exchange
	if ex.dock():
		var hg = ex.node
		ok(hg.buddy != null and hg.buddy.active() and hg.buddy.model == "vx_bot_tink", "your follower comes along in the hangar")
		hg.player.seated = false
		hg.player.p = hg.LIFT_P * hg.T + Vector2(40, 0)
		hg.buddy.place_near()
		hg.player.p += Vector2(60, 0)
		for i in range(90):
			hg.buddy.step(1.0 / 30.0)
		ok(hg.buddy.p.distance_to(hg.player.p) < 40.0, "the follower keeps up with you")
		for i in range(300):
			hg.buddy.step(1.0 / 30.0)
		ok(hg.buddy.p.distance_to(hg.player.p) < 40.0 and not hg.buddy.moving, "and idles beside you when you stop")
		if ex.to_concourse():
			var room = ex.node
			ok(room.buddy != null and room.buddy.active(), "and on the high street")
			ok(room.displays.filter(func(d): return str(d.item.kind) == "bot").size() == 3, "the Companion bots shop has its three bots on display")
		ex.undock()
		if ex.in_hangar():
			ex.node.start_launch()
			ex.launch_done()
	cm.st().list = []
	cm.st().active = -1
	g.S.hull_id = old_hull
	g.S.credits = old_cr
	g.S.hull_owned = old_owned
	g.ship.compute()

# ------------------------------------------------------ sound pass (#103)

## Every hull is fitted out from its maker's kit, and there is still a way
## through it from the pilot's seat to the ramp.
func test_ship_kits():
	var SL = preload("res://src/stations/ship_layout.gd")
	ok(SL.kits("WarTech Arms x Corvane Systems") == ["war", "crv"] and SL.kits("Helix Dynamics") == ["hlx", "hlx"] and SL.kits("nobody") == ["war", "war"], "ship kits: a joint ship takes its bridge from one maker and its quarters from the other")
	var missing := {}
	var shut: Array = []
	var makers := {}
	for h in g.db.data.HULLS:
		var key := str(h.key)
		var dims: Vector2 = SL.shuttle_dims("vx_ship_" + key)
		var lay = SL.new(key, Vector2(600, 300), dims, h)
		lay.build(null)
		lay.posts()
		makers[lay.maker] = true
		var names: Array = []
		for e in lay.props + lay.statics:
			names.append(str(e[0]))
		for e in lay.storage:
			if str(e.kind) != "stand":       # drawn as the suit on it
				names.append(str(e.get("model", "")))
		for nm in names:
			if nm != "" and not ResourceLoader.exists("res://assets/voxel/%s.png" % nm):
				missing[nm] = key
		if not _ship_way(lay):
			shut.append(key)
	ok(makers.size() == SL.LAMPS.size(), "ship kits: every maker has a ship in their own style %s" % str(makers.keys()))
	ok(missing.is_empty(), "ship kits: every fitting has its model %s" % str(missing))
	ok(shut.is_empty(), "ship kits: you can walk from the seat to the ramp in every ship %s" % str(shut))

## Decks drawn by hand (ship_decks.gd): they hold as much of your gear as the
## worked out plan did, you can walk to all of it, and the crew have a table, a
## bunk each and stations they can reach.
## Stern doors, ramps, stairs and inner doors (art/gangway.gd).
func test_gangways():
	var SL = preload("res://src/stations/ship_layout.gd")
	var Way = preload("res://src/art/gangway.gd")
	var seen := {}
	for m in SL.MAKERS.values():
		var bad: Array = []
		for q in (Way.Parts.KITS[m].parts as Array) + (Way.Parts.IN[m] as Array):
			if q.has("m") and not ResourceLoader.exists("res://assets/voxel/vx_gw_%s_%s.png" % [m, q.m]):
				bad.append(q.m)
			var last := -1.0
			for key in q.get("keys", []):
				if float(key[0]) <= last and last > 0.0 or float(key[0]) > 1.0:
					bad.append("keys of %s" % q.get("m", "joint"))
				last = float(key[0])
		ok(bad.is_empty(), "%s: every part of its way in is there %s" % [m, bad])
	for h in g.db.data.HULLS:
		if not SL.has_interior(str(h.key)) or seen.has(SL.kits(str(h.get("brand", h.key)))[0]):
			continue
		var lay = SL.new(str(h.key), Vector2(600, 600), SL.shuttle_dims("vx_ship_" + str(h.key)), h)
		seen[lay.maker] = true
		lay.build(null)
		var way = lay.way
		var foot: Vector2 = lay.ramp_foot()
		var body := Rect2(way.sill() + Vector2(-6, 2), Vector2(12, 6))
		ok(not way.blocks(body), "%s: open until somebody minds it" % h.key)
		var far: Vector2 = foot + Vector2(0, 400)
		way.step(0.1, [far], [far])
		ok(way.k == 0.0 and way.blocks(body), "%s: shut with nobody near" % h.key)
		var n := 0
		while way.k < Way.WALK_K and n < 100:
			way.step(0.05, [foot + Vector2(0, 50)], [far])
			n += 1
		ok(n * 0.05 < 2.0 and not way.blocks(body), "%s: opens as you come up to it (%.2f s)" % [h.key, n * 0.05])
		for i in range(80):
			way.step(0.05, [far], [far])
		ok(way.k == 0.0 and not way.busy(), "%s: and shuts behind you" % h.key)
		for i in range(80):
			way.step(0.05, [foot], [foot], false)
		ok(way.k == 0.0, "%s: never opens in space" % h.key)
		for d in way.doors:
			way.step(0.05, [far], [far])
			for i in range(20):
				way.step(0.05, [far], [far])
			var mid := Rect2(d.p - Vector2(4, 2), Vector2(8, 4))
			var shut: bool = way.blocks(mid)
			for i in range(20):
				way.step(0.05, [far], [d.p + Vector2(0, 30)])
			ok(shut and not way.blocks(mid), "%s: the door between rooms opens for you" % h.key)
	ok(seen.size() == Way.Parts.KITS.size(), "every maker's was tried %s" % [seen.keys()])

## Every door between rooms, in every ship: walk at it down the middle and well
## off it, from both sides; nobody may be stopped (Gangway.lead, WAYS).
func test_ship_ways():
	var SL = preload("res://src/stations/ship_layout.gd")
	var Way = preload("res://src/art/gangway.gd")
	for kind in Way.Parts.WAYS:
		var bad: Array = []
		for q in Way.Parts.WAYS[kind].parts:
			if not ResourceLoader.exists("res://assets/voxel/vx_gw_%s_%s.png" % [kind.get_slice("_", 0), q.m]):
				bad.append(q.m)
			for n in range(1, q.keys.size()):
				if float(q.keys[n][0]) <= float(q.keys[n - 1][0]) or float(q.keys[n][0]) > 1.0:
					bad.append("keys of %s" % q.m)
		ok(bad.is_empty(), "%s: every part of the door is there %s" % [kind, bad])
	var narrow: Array = []
	var stuck: Array = []
	var slow: Array = []
	var n_doors := 0
	for h in g.db.data.HULLS:
		var lay = SL.new(str(h.key), Vector2(600, 300), SL.shuttle_dims("vx_ship_" + str(h.key)), h)
		lay.build(null)
		var way = lay.way
		way.hold = 1.0                           # (the ramp is not what is tried here)
		for d in way.doors:
			n_doors += 1
			if d.kind == "":
				narrow.append("%s %d" % [h.key, d.r])
				continue
			for side in [1.0, -1.0]:
				for x in [-12.0, 0.0, 12.0]:
					var at := func(y: float) -> bool: return lay.blocked(Rect2(d.p + Vector2(x - 6.0, side * y - 3.6), Vector2(12, 7.2)), d.p + Vector2(x, side * y))
					var y := 10.0
					while y < 84.0 and not at.call(y + 3.0):
						y += 3.0
					if y < 16.0:
						continue                 # something stands right there
					var p: Vector2 = d.p + Vector2(x, side * y)
					var far := p + Vector2(0, 9999)
					for i in range(20):
						way.step(0.1, [far], [far])
					for i in range(20):              # (you came from somewhere)
						way.step(1.0 / 60.0, [far], [p])
					var held := 0
					var frames := 0
					while (p.y - d.p.y) * side > -12.0 and frames < 120:
						var was := p
						var by: Vector2 = way.lead(p, Vector2(0, -side * 104.0 / 60.0), 6.0)
						for c in [Vector2(by.x, 0), Vector2(0, by.y)]:
							var box := Rect2(p + c - Vector2(6, 3.6), Vector2(12, 7.2))
							if not lay.blocked(box, p + c) and not way.blocks(box):
								p += c
						held += 1 if absf(p.y - was.y) < 0.1 else 0
						frames += 1
						way.step(1.0 / 60.0, [far], [p])
					if frames >= 120:
						stuck.append("%s %d from %s, %d off" % [h.key, d.r, "aft" if side > 0.0 else "ahead", x])
					elif held > 24:
						slow.append("%s %d %d" % [h.key, d.r, held])
		if not way.doors.is_empty():             # sealed against a leak: shut, whoever stands there
			var d: Dictionary = way.doors[0]
			d.locked = true
			for i in range(30):
				way.step(0.1, [d.p], [d.p + Vector2(0, 20)])
			if d.k > 0.0 or not way.blocks(Rect2(d.p - Vector2(6, 3), Vector2(12, 6))):
				stuck.append("%s will not seal" % h.key)
	ok(n_doors > 200 and narrow.is_empty(), "every ship has the wide doors %d %s" % [n_doors, narrow])
	ok(stuck.is_empty(), "nobody is stopped at a door between rooms %s" % [stuck.slice(0, 8)])
	ok(slow.is_empty(), "nor kept waiting half a second %s" % [slow.slice(0, 8)])

func test_ship_moves():
	var SL = preload("res://src/stations/ship_layout.gd")
	var Moves = preload("res://src/stations/ship_moves.gd")
	var bad: Array = []
	var rows: Dictionary = Moves.table()
	for model in rows:
		if rows[model].bare and not ResourceLoader.exists("res://assets/voxel/%s_bare.png" % model):
			bad.append(model + "_bare")
		var parts: Array = rows[model].parts
		for i in range(parts.size()):
			var r: Dictionary = parts[i]
			if not ResourceLoader.exists("res://assets/voxel/%s.png" % r.m):
				bad.append(r.m)
			if not str(r.drive) in ["near", "away", "loop", "work"] or r.has("on") and int(r.on) >= i or r.has("snd") and not Moves.SOUNDS.has(r.snd):
				bad.append("row of %s" % r.m)
			var last := -1.0
			for key in r.get("keys", []):
				if float(key[0]) <= last or float(key[0]) > 1.0:
					bad.append("keys of %s" % r.m)
				last = float(key[0])
	ok(rows.size() > 300 and bad.is_empty(), "what moves inside the ships is all there %s" % [bad.slice(0, 6)])
	var few: Array = []
	var stuck: Array = []
	var makers := {}
	for h in g.db.data.HULLS:
		if not SL.has_interior(str(h.key)):
			continue
		var lay = SL.new(str(h.key), Vector2(600, 600), SL.shuttle_dims("vx_ship_" + str(h.key)), h)
		lay.build(null)
		var mv = lay.moves
		if mv.pieces.filter(func(q): return q.model != "").size() < 4:
			few.append(h.key)
		if makers.has(lay.maker):
			continue
		makers[lay.maker] = true
		for q in mv.pieces:                      # up to each piece in turn, and away
			for i in range(q.parts.size()):
				var r: Dictionary = q.parts[i]
				if str(r.drive) != "near" or r.has("but"):
					continue
				var at: Vector2 = q.p + Vector2(r.reach[0] + r.reach[2], r.reach[1] + r.reach[3]) * 0.5 * Moves.U
				for n in range(60):
					mv.step(0.05, [at])
				var open: float = q.k[i]
				for n in range(60):
					mv.step(0.05, [at + Vector2(0, 450)])
				if open != 1.0 or q.k[i] != 0.0:
					stuck.append(r.m)
		var seat: Array = mv.pieces.filter(func(q): return str(q.model).ends_with("_seat") and q.parts[0].has("but"))
		if not seat.is_empty():
			mv.step(0.0, [seat[0].p + Vector2(0, -3)], false, true)
			ok(seat[0].k[0] == 0.0, "%s: the seat faces the desk with its pilot in it" % h.key)
		mv.still = true
		var was: Array = mv.pieces.map(func(q): return q.k.duplicate())
		for q in mv.pieces:
			q.speed.fill(0.0)
		var far: Vector2 = mv.pieces[0].p + Vector2(0, 450)
		mv.step(0.5, [far], true, true)
		var moved := 0
		for n in range(was.size()):
			for i in range(was[n].size()):
				if str(mv.pieces[n].parts[i].drive) == "loop" and mv.pieces[n].k[i] != was[n][i]:
					moved += 1
		ok(moved == 0, "%s: nothing runs by itself with reduced motion" % h.key)
	ok(few.is_empty(), "something moves in every ship %s" % [few])
	ok(stuck.is_empty(), "everything opens for you and shuts behind you %s" % [stuck.slice(0, 6)])

## Furniture and machines that move in rooms and streets (room_moves.gd).
func test_room_moves():
	var Moves = preload("res://src/stations/room_moves.gd")
	Moves.rows_of("")
	var rows: Dictionary = Moves.ours
	var bad: Array = []
	for model in rows:
		if rows[model].bare and not ResourceLoader.exists("res://assets/voxel/%s_bare.png" % model):
			bad.append(model + "_bare")
		for r in rows[model].parts:
			if not ResourceLoader.exists("res://assets/voxel/%s.png" % r.m) or not str(r.drive) in ["near", "away", "loop", "work", "once"] or r.has("snd") and not Moves.SOUNDS.has(r.snd):
				bad.append(r.m)
			var last := -1.0
			for key in r.get("keys", []):
				if float(key[0]) <= last or float(key[0]) > 1.0:
					bad.append("keys of %s" % r.m)
				last = float(key[0])
	ok(rows.size() > 25 and bad.is_empty(), "what moves in rooms is all there %s" % [bad.slice(0, 6)])
	var stuck: Array = []
	for model in rows:
		for ang in [0.0, PI * 0.5]:
			var mv = Moves.new()
			var p := Vector2(500, 500)
			mv.skin_at(model, p, ang)
			var q: Dictionary = mv.drawn.values()[0]
			for i in range(q.parts.size()):
				var r: Dictionary = q.parts[i]
				if not r.has("reach"):
					continue
				var at: Vector2 = p + (Vector2(r.reach[0] + r.reach[2], r.reach[1] + r.reach[3]) * 0.5 * Moves.U * 2.0 * float(q.fine)).rotated(ang)
				for n in range(80):
					mv.skin_at(model, p, ang)
					mv.step_all(0.05, at, [], false)
				var there: float = q.k[i]
				for n in range(80):
					mv.skin_at(model, p, ang)
					mv.step_all(0.05, at + Vector2(0, 450), [], false)
				if str(r.drive) in ["near", "once"] and (there != 1.0 or q.k[i] != 0.0) or str(r.drive) == "work" and q.speed[i] != 0.0:
					stuck.append(r.m)
			ok(mv.known.size() == 1, "%s is one piece however often it is drawn" % model)
	ok(stuck.is_empty(), "everything in a room answers to you and settles behind you %s" % [stuck])

func test_ship_decks():
	var SL = preload("res://src/stations/ship_layout.gd")
	var Decks = preload("res://src/stations/ship_decks.gd")
	for key in Decks.all():
		var h: Dictionary = g.db.data.HULLS.filter(func(q): return str(q.key) == key)[0]
		var dims: Vector2 = SL.shuttle_dims("vx_ship_" + key)
		var lay = SL.new(key, Vector2(600, 300), dims, h)
		lay.build(null)
		ok(not lay.drawn.is_empty(), "%s: its drawn deck is the size of its hull" % key)
		if lay.drawn.is_empty():
			continue
		var plain := h.duplicate()
		plain.key = "plain"
		var was = SL.new("plain", Vector2(600, 300), dims, plain)
		was.build(null)
		var a: Dictionary = lay.capacity()
		var b: Dictionary = was.capacity()
		ok(b.keys().all(func(k): return float(a.get(k, 0)) >= float(b[k])), "%s: room for as much gear as before %s %s" % [key, a, b])
		var far: Array = []
		for e in lay.storage:
			if lay.clear_near(e.use).distance_to(e.use) > 30.0:
				far.append(e.kind)
		var rooms := {}
		for p in lay.walk():
			rooms[str(lay.rows[int((p.y - lay.o.y) / lay.T)][2])] = true
		for r in lay.drawn.rooms:
			if str(r[0]) != "nose" and not rooms.has(str(r[0])):
				far.append(r[0])
		ok(far.is_empty(), "%s: you can walk to every room and fitting %s" % [key, far])
		if lay.drawn.has("gap"):         # rooms in two prongs: right up into the point of each
			for x in [float(lay.drawn.gap[0]) - 0.5, float(lay.drawn.gap[2]) + 0.5]:
				var tip: Vector2 = lay.tile(x, 0.8)
				ok(lay.clear_near(tip).distance_to(tip) < 9.0, "%s: you can walk to the point of the prong at %.1f" % [key, x])
			ok(not lay.on_deck(lay.tile(lay.cc, 1.0)), "%s: and there is no floor between them" % key)
		# a full hold: every crate is there to see, and you can still get by
		var had: Array = g.S.cargo.duplicate()
		g.S.cargo.fill(0)
		for i in range(3):
			g.S.cargo[i] = int(h.cargo) * int(g.ship.CELL_UNITS) / 3
		lay.refresh_crates(g.hold)
		ok(not lay.crate_props.is_empty() and lay.crate_over == 0, "%s: a full load all fits in her hold (%d left out)" % [key, lay.crate_over])
		ok(lay.leaves_way(lay.crate_solids), "%s: with a way left through it" % key)
		g.S.cargo = had
		# her first real doorway: a hall runs into its neighbours without one,
		# and a ship joined up by halls alone has none
		if lay.first_row("hab") >= 0 and not lay.hatches.is_empty():
			var hatch: int = lay.hatches[0]
			var door: Vector2 = lay.tile(lay.door_x(hatch), hatch + 1)
			ok(lay.leaves_way([]) and not lay.leaves_way([Rect2(door - Vector2(14, 12), Vector2(28, 24))]), "%s: furniture may not shut a doorway" % key)
		if str(h.cls) == "S":
			continue                     # no crew aboard a small ship
		var n := {}
		far.clear()
		for s in lay.spots():
			n[s.kind] = int(n.get(s.kind, 0)) + 1
			var reach := 36.0 if s.kind in ["seat", "bunk", "gun"] else 9.0   # a double bed is wide
			if s.p.distance_to(s.by) > reach:
				far.append([s.kind, snappedf(s.p.distance_to(s.by), 0.1)])
		ok(int(n.get("seat", 0)) >= 4 and int(n.get("bunk", 0)) >= 2 and ["brew", "helm", "gun", "engine", "med", "hold"].all(func(k): return n.has(k)), "%s: a table, bunks and stations for a crew %s" % [key, n])
		ok(far.is_empty(), "%s: the crew can walk to all of them %s" % [key, far])

func _ship_way(lay) -> bool:
	var st := 6.0
	var goal: Vector2 = lay.ramp_foot()
	var from: Vector2 = lay.seat_p + Vector2(0, 20)
	var seen := {Vector2i.ZERO: true}
	var todo: Array = [Vector2i.ZERO]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var p := from + Vector2(c) * st
		if p.distance_to(goal) < 40.0:
			return true
		for d in [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN]:
			var n: Vector2i = c + d
			if seen.has(n):
				continue
			seen[n] = true
			var q := from + Vector2(n) * st
			if lay.on_deck(q) and not lay.blocked(Rect2(q - Vector2(5, 3), Vector2(10, 6)), q):
				todo.append(n)
	return false

## A lift ride: the doors open, you walk in, turn and they shut on you; and
## the way out again.
func test_lift_car():
	var l = preload("res://src/stations/lift_car.gd").new(Vector2(200, 100), "white")
	var pl := {"p": Vector2(250, 170), "face": 0.0, "walk": 0.0, "moving": false, "seated": false}
	for i in range(30):
		l.step(0.05, pl)
	ok(l.k == 0.0, "lift: its doors stay shut while nobody is near")
	pl.p = l.front() + Vector2(12, 8)
	for i in range(20):
		l.step(0.05, pl)
	ok(l.k == 1.0, "lift: its doors open as you come up to it")
	var rode := [0]
	l.ride(func(): rode[0] += 1)
	for i in range(100):
		l.step(0.05, pl)
	ok(rode[0] == 1 and l.k == 0.0 and pl.p.distance_to(l.p + l.CAR) < 2.0, "lift: you walk in and it leaves once its doors have shut")
	l.arrive(pl)
	for i in range(100):
		l.step(0.05, pl)
	ok(not l.busy() and pl.p.y > l.front().y and not pl.moving, "lift: arriving, the doors open and you walk clear")
	# the ride: nothing shows at either end, the old and new rooms swap in the dark
	var Ride = preload("res://src/stations/lift_ride.gd")
	ok(Ride.speed(0.0) == 0.0 and Ride.speed(1.0) == 0.0 and Ride.speed(0.5) > 0.95, "a ride sets off from rest, runs through the change of floor and stops")
	ok(Ride.dark(0.5) == 1.0 and Ride.dark(1.0) == 0.0 and Ride.shown(0.5) == 1.0 and Ride.shown(0.93) == 0.0, "and hides the room until its doors open")
	var bank = preload("res://src/stations/lift_bank.gd").new(g, "yard")
	bank.add(Vector2(0, 0))
	var far = bank.add(Vector2(400, 0))
	var who := {"p": far.front(), "face": 0.0, "walk": 0.0, "moving": false}
	ok(bank.nearest(who.p) == far, "a room knows the lift you stand at")
	var went := [0]
	g.smoke = false
	bank.go(who, far, func(): went[0] += 1)
	ok(bank.busy() and went[0] == 0, "you walk in before it goes")
	for i in range(400):
		far.step(1.0 / 60.0, who, [])
		if went[0] > 0:
			break
	ok(went[0] == 1 and far.k <= 0.0, "it leaves once, with its doors shut")
	bank.arrive(who, bank.cars[0])
	for i in range(400):
		bank.cars[0].step(1.0 / 60.0, who, [])
	g.smoke = true
	ok(not bank.busy() and who.p.y > bank.cars[0].p.y, "and you walk out of the one that arrives")

func test_hangar_scale():
	var SL = preload("res://src/stations/ship_layout.gd")
	var HS = preload("res://src/stations/hangar_sizes.gd")
	var HG = preload("res://src/stations/hangar.gd")
	# true scale: draw scale follows each class's metres per voxel
	ok(is_equal_approx(SL.hull_k("S"), SL.SHIP_K), "hangar scale: a small ship is drawn at SHIP_K, as before")
	var ratios_ok := true
	for c in SL.M_PER_VOX:
		var want: float = float(SL.M_PER_VOX[c]) / float(SL.M_PER_VOX["S"])
		if absf(SL.hull_k(c) / SL.hull_k("S") - want) > 0.001:
			ratios_ok = false
	ok(ratios_ok and is_equal_approx(SL.hull_k("XL"), 4.0 * SL.SHIP_K) and is_equal_approx(SL.hull_k("M"), 1.5 * SL.SHIP_K), "hangar scale: every class is drawn at its true size (M 1.5x, XL 4x a small ship)")
	# hangar size per class, and every hull fits a bay of its hangar
	ok(HS.size_for_class("S") == "S_pad" and HS.size_for_class("M") == "M" and HS.size_for_class("L") == "L" and HS.size_for_class("XL") == "XL" and HS.size_for_class("X") == "external", "hangar scale: S ships share a pad deck, M/L/XL get their own hangars, X docks outside")
	var wrong: Array = []
	var nofit: Array = []
	var by_cls := {}
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.data.HULLS[i]
		var c := str(h.cls)
		if not by_cls.has(c):
			by_cls[c] = i
		var sz: String = HG.hangar_size_for(i, g.db)
		if sz != HS.size_for_class(c) or HS.hangar_size_for(i) != sz:
			wrong.append(str(h.key))
		if sz == "external":
			continue
		var sp: Dictionary = HS.spec(sz)
		var dims := _hull_dims(str(h.key))
		var fits := false
		for b in sp.bays:
			if str(b.cls) == c and HS.fits(b, int(sp.bay_d), dims, c, str(h.key)):
				fits = true
		if not fits:
			nofit.append(str(h.key))
	ok(wrong.is_empty(), "hangar scale: hangar_size_for() picks the hangar for each hull's class %s" % str(wrong))
	ok(nofit.is_empty(), "hangar scale: every hull fits a bay of its hangar at true scale %s" % str(nofit))
	var wb := -1
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.data.HULLS[i].key) == "worldbreaker":
			wb = i
	ok(wb >= 0 and HG.hangar_size_for(wb, g.db) == "external", "hangar scale: the Worldbreaker docks externally")
	var grow := true
	var last := Vector2.ZERO
	for sz in ["S_pad", "M", "L", "XL"]:
		var f: Vector2 = HS.floor_wu(sz)
		if f.x * f.y <= last.x * last.y:
			grow = false
		last = f
	ok(grow, "hangar scale: each hangar size has a bigger floor than the last")
	# one hull per class: dock, check the hangar, walk out to the lift
	var old_hull := int(g.S.hull_id)
	var old_owned: Array = g.S.hull_owned.duplicate()
	var deck_rows := {}
	for c in ["S", "M", "L", "XL", "X"]:
		if not by_cls.has(c):
			continue
		var hi: int = by_cls[c]
		g.S.hull_id = hi
		if not hi in g.S.hull_owned:
			g.S.hull_owned.append(hi)
		g.ship.compute()
		g.travel(0)
		var ex = g.exchange
		if not ex.dock():
			ok(false, "hangar scale: docking with a class %s hull" % c)
			continue
		var hg = ex.node
		var key := str(g.db.hull(hi).key)
		ok(hg.size == HS.size_for_class(c) and hg.ship != null, "hangar scale: the %s lands in the %s hangar" % [key, hg.size])
		ok(is_equal_approx(hg.fit_scale("vx_ship_" + key), SL.hull_k(c, key)), "hangar scale: the %s is drawn at %.1fx" % [key, SL.hull_k(c)])
		deck_rows[c] = int(hg.ship.deck) * int(hg.ship.cols)
		ok(_reach(hg, hg.ship.seat_p + Vector2(0, 14), hg.LIFT_P * hg.T, 20.0), "hangar scale: from the %s's pilot seat you can walk to the lift" % key)
		ok(hg.lifts.size() == 2 and hg.lifts[0].p.x < hg.bay_centre(hg.bay).x and hg.lifts[1].p.x > hg.bay_centre(hg.bay).x \
			and hg.lifts.all(func(l): return _reach(hg, hg.board_p(), l.front(), 20.0)), "hangar scale: a lift stands at each end of the %s hangar, both in reach" % hg.size)
		ok(not hg.ship.has_bench or _reach(hg, hg.ship.seat_p + Vector2(0, 14), hg.ship.bench_p + Vector2(0, 14), 20.0), "hangar scale: the %s's crafting bench can be reached on foot" % key)
		var bad := 0
		for id in g.damage.SPOT_NAMES:
			var at: Vector2 = g.damage.spot_pos(hg.ship, id)
			if not hg.ship.on_deck(at) or hg.blocked(at, 5.0):
				bad += 1
		ok(bad == 0, "hangar scale: repair spots stand on the %s's walkable deck" % key)
		if c == "X":
			ok(hg.external and not hg.exterior, "hangar scale: aboard a moored Worldbreaker you see its deck")
			ok(not hg.walkable_out(Vector2(hg.T * 2.0, (hg.lobby_y - 2) * hg.T)), "hangar scale: open space beside the docking arm can't be walked on")
			hg.player.seated = false
			hg.player.p = hg.LIFT_P * hg.T + Vector2(0, 14)
			hg._process(0.0)
			ok(hg.exterior, "hangar scale: from the lobby the whole Worldbreaker is seen outside the windows")
		else:
			var tr_ok: bool = hg.traffic.size() == hg.BAYS - 1
			ok(tr_ok, "hangar scale: the %s hangar has traffic in its other bays" % hg.size)
			# v0.191 whole until you walk up to it, cut open to its deck close by
			hg.player.seated = false
			hg.player.p = hg.LIFT_P * hg.T + Vector2(0, 14)
			hg._process(0.0)
			var far_whole: bool = hg.cut != null and hg.cut.whole() and hg.ship_whole()
			hg.player.p = hg.ship.ramp_foot() + Vector2(0, hg.T)
			hg._process(0.0)
			var near_open: bool = not hg.cut.whole() and not hg.ship_whole() and not hg.ship.hull_walls
			hg.player.p = hg.ship.seat_p + Vector2(0, 14)
			hg._process(0.0)
			ok(far_whole and near_open and not hg.cut.whole() and hg.cut.hole.z > hg.cut.hole.x, "hangar scale: the %s stands whole from the lift and opens to its deck as you reach the ramp" % key)
		hg.start_launch()
		ex.launch_done()
	ok(deck_rows.get("S", 0) < deck_rows.get("M", 0) and deck_rows.get("M", 0) < deck_rows.get("L", 0) and deck_rows.get("L", 0) < deck_rows.get("XL", 0), "hangar scale: bigger classes get bigger walkable interiors %s" % str(deck_rows))
	g.S.hull_id = old_hull
	g.S.hull_owned = old_owned
	g.ship.compute()

func _hull_dims(key: String) -> Vector2:
	var jf := FileAccess.open("res://assets/voxel/vx_ship_%s.json" % key, FileAccess.READ)
	if jf == null:
		return Vector2(72, 40)
	var jd = JSON.parse_string(jf.get_as_text())
	jf.close()
	return Vector2(float(jd.get("w", 72)), float(jd.get("h", 40))) * float(jd.get("fine", 1.0)) if jd is Dictionary else Vector2(72, 40)

## Best-first walk on an 8 wu grid (big hangars are too big to flood).
func _reach(hg, from: Vector2, to: Vector2, r: float) -> bool:
	var step := 8.0
	var buckets := {}
	var seen := {}
	var lo := int(from.distance_to(to) / step)
	buckets[lo] = [from]
	seen[Vector2i(from / step)] = true
	var n := 0
	while n < 40000:
		while lo < 100000 and (not buckets.has(lo) or (buckets[lo] as Array).is_empty()):
			lo += 1
		if lo >= 100000:
			return false
		var p: Vector2 = buckets[lo].pop_back()
		n += 1
		if p.distance_to(to) < r:
			return true
		for d in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var np: Vector2 = p + d
			var key := Vector2i(np / step)
			if seen.has(key) or hg.blocked(np, 6.0):
				continue
			seen[key] = true
			var k := int(np.distance_to(to) / step)
			if not buckets.has(k):
				buckets[k] = []
			buckets[k].append(np)
			lo = mini(lo, k)
	return false

## Dock at the home exchange and ride the hangar lift up: the station room.
func _station_room():
	g.travel(0)
	var ex = g.exchange
	if ex.inside():
		ex.undock()
		if ex.in_hangar():
			ex.node.start_launch()
			ex.launch_done()
	if not ex.dock() or not ex.to_concourse():
		return null
	return ex.node

## Gallows Rock's kind of hall (exchange.gd): four floors joined by lifts.
func _hall():
	if _station_room() == null:
		return null
	var o: Dictionary = g.exchange.node.opts.duplicate()
	g.exchange._swap(g.exchange.DEN, o)
	return g.exchange.node

func _leave_station():
	var ex = g.exchange
	ex.undock()
	if ex.in_hangar():
		ex.node.start_launch()
		ex.launch_done()

## Flood-fill a floor on foot from a start point; returns the cells reached.
func _walk_floor(room, start: Vector2) -> Dictionary:
	var step := 8.0
	var seen := {}
	var q: Array = [start]
	seen[Vector2i(start / step)] = true
	while not q.is_empty() and seen.size() < 60000:
		var p: Vector2 = q.pop_front()
		for d in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var np: Vector2 = p + d
			var key := Vector2i(np / step)
			if seen.has(key) or room.blocked(np, 7.0):
				continue
			seen[key] = true
			q.append(np)
	return seen

func _reached(seen: Dictionary, p: Vector2) -> bool:
	var c := Vector2i(p / 8.0)
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			if seen.has(c + Vector2i(dx, dy)):
				return true
	return false

## Dock at a system's capital station and ride up; null when that fails.
func _station_at(sys_key: String):
	var ex = g.exchange
	var wi: int = g.db.capital_planet(g.db.system_by_key(sys_key))
	g.S.current = wi
	for q in ex.ports(wi):
		if str(q.kind) == "exchange":
			g.S.player = q.entry
			return ex.node if ex.dock(q) and ex.to_concourse() else null
	return null

## The Oruun: a deck up the tower at Crossroads where they live, and their people
## in the crowds of friendly stations (oruun_quarter.gd, oruun.gd).
func test_oruun_quarter():
	var Q = preload("res://src/stations/oruun_quarter.gd")
	var O = preload("res://src/stations/oruun.gd")
	var was: int = int(g.S.current)
	var missing: Array = []
	var people: Array = []
	for role in O.ROLES:
		for h in O.HEADS[role]:
			people.append({"role": role, "head": h})
	for job in O.JOBS:
		for h in O.JOBS[job].heads:
			people.append(O.dressed(O.JOBS[job].torso, h))
	for i in range(O.TORSOS.size()):
		people.append(O.dressed(O.TORSOS[i], O.FACES[i % O.FACES.size()]))
	for k in O.ARMOUR:
		people.append(O.dressed(k, "warden"))
	for who in people:
		for m in O.models(who):
			if not FileAccess.file_exists("res://assets/voxel/%s.json" % m) and not missing.has(m):
				missing.append(m)
	ok(missing.is_empty(), "the Oruun have a model for every pose, in robes, work clothes, shop clothes and armour %s" % str(missing.slice(0, 3)))
	ok(O.TORSOS.all(func(k): return k in O.Folk.TOWN) and O.ARMOUR.all(func(k): return O.Suits.SETS.has(k)), "and they dress like the humans round them")
	var still: Array = []
	for pose in ["talk0", "talk1", "fold", "hips", "drink0", "slate0", "lean", "clasp", "wave0", "point", "type0"]:
		for m in O.ROLES.map(func(r): return "vx_chr_oruun_%s_%s" % [r, pose]) + O.TONES.values().map(func(t): return "vx_chr_oruun_hands_%s_%s" % [t, pose]):
			if not FileAccess.file_exists("res://assets/voxel/%s.json" % m) and not still.has(m):
				still.append(m)
	ok(still.is_empty(), "and talk with their hands as humans do %s" % str(still.slice(0, 3)))
	var room = _station_at("crossroads")
	ok(room != null and room.homes, "Crossroads station has Oruun homes up its tower")
	if room == null or not room.homes:
		return
	var hall: Color = room.lamp_col
	var below := 0
	for n in room.crowd.npcs:
		below += 1 if str(n.style) == "oruun" else 0
	room.player.p = room.tower_door()
	room.update_near()
	ok(room.near is Dictionary and str(room.near.get("title", "")) == "TOWER LIFT", "the tower's lift goes up there")
	room.interact()
	room = g.exchange.node
	ok(room.quarter != null and g.area_map.current().floors[int(g.area_map.current().fl)].id == "quarter", "you step out in the quarter, and the map follows")
	if room.quarter == null:
		return
	var f: int = room.quarter.f
	var bare: Array = []
	for pr in room.props[f] + room.statics[f]:
		if not room.vox.has_sprite(str(pr[0])) and not bare.has(pr[0]):
			bare.append(pr[0])
	ok(bare.is_empty(), "everything in the quarter has a model %s" % str(bare))
	ok(room.lamp_col != hall, "it has its own light")
	ok(g.codex.is_unlocked("fac_oruun"), "and the codex learns of the Oruun")
	# every venue, seat and counter can be walked to
	var seen: Dictionary = _walk_floor(room, room.player.p)
	var cut: Array = []
	for d in room.displays:
		if int(d.fl) == f and not _reached(seen, d.ap):
			cut.append(str(d.item.key))
	for k in Q.PLACES:
		if not _reached(seen, room.at(f, float(Q.PLACES[k].entry[0]), float(Q.PLACES[k].entry[1]))):
			cut.append(k)
	for s in room.spots[f]:
		if not _reached(seen, s.p):
			cut.append("%s %s" % [s.kind, str(((s.p as Vector2) - Vector2(0, room.oy(f))) / room.T)])
	ok(cut.is_empty(), "every counter, room and seat can be reached on foot %s" % str(cut.slice(0, 5)))
	ok(not _reached(seen, room.at(f, 28.0, 19.3)), "but nobody wades into the pool")
	# who lives here
	var kinds := {}
	for n in room.crowd.floors[f]:
		kinds[room.crowd.people(n)] = int(kinds.get(room.crowd.people(n), 0)) + 1
	ok(kinds.size() == 3 and int(kinds.oruun) > int(kinds.human) and below > 0, "Oruun, Thessil and humans all live in the quarter, and some are down on the main deck (%s here, %d below)" % [str(kinds), below])
	var inside := true
	for _i in range(600):
		room.crowd.step(0.1, f)
	for n in room.crowd.floors[f]:
		if str(n.state) == "walk" and room.quarter.at(28.0, 19.3).distance_to(n.p) < 2.5 * room.T:
			inside = false
	ok(inside, "a minute later nobody is walking on the water")
	# they stop to talk to each other, and to the humans
	var talks := 0
	var mixed := 0
	var apart := 0
	for _i in range(300):
		room.crowd.step(0.2, f)
		for n in room.crowd.floors[f]:
			if str(n.state) == "talk" and n.talk != null and str(n.talk.state) == "talk":
				talks += 1
				mixed += 1 if str(n.style) != str(n.talk.style) else 0
				apart += 1 if (n.p as Vector2).distance_to(n.talk.p) > 24.0 else 0
	ok(talks > 0 and mixed > 0 and apart == 0, "people stand and talk, Oruun with humans too, close enough to hear (%d, %d mixed, %d too far)" % [talks, mixed, apart])
	# the kitchen sells, the envoy has work, the rest talk
	var by_key := {}
	for d in room.displays:
		if int(d.fl) == f:
			by_key[str(d.item.key)] = d
	g.S.credits = 1000.0
	g.personal.st().fed = 0.0
	room.items.set("dest", "you")
	for k in Q.DISHES:
		var inf: Dictionary = room.items.info(by_key[k].item)
		ok(float(inf.price) > 0.0 and str(inf.lock) == "" and room.vox.has_sprite(str(inf.model)), "%s is on the counter for %d CR" % [inf.name, int(inf.price)])
	room.near = by_key.lownote_broth
	room.interact()
	ok(float(g.S.credits) < 1000.0, "you can buy a bowl of broth")
	room.near = by_key.oruun
	room.interact()
	ok(room.modal != null and "race" in room.modal and room.modal.tab == "work", "the envoy's desk opens on their work")
	if room.modal != null:
		room.modal.queue_free()
		room.modal = null
	var cr := float(g.S.credits)
	var told := str(room.items.info(by_key.story.item).desc)
	room.near = by_key.story
	room.interact()
	ok(str(room.items.info(by_key.story.item).desc) != told, "the singer has more than one story")
	for k in ["glimmer", "cutter", "chorus"]:
		room.near = by_key[k]
		room.interact()
		var inf2: Dictionary = room.items.info(by_key[k].item)
		ok(bool(inf2.get("info_only", false)) and float(inf2.price) == 0.0 and room.vox.has_sprite(str(inf2.model)), "the %s is on show, not for sale" % str(inf2.name))
	ok(float(g.S.credits) == cr, "looking costs nothing")
	room.near = by_key.chime
	room.interact()
	ok(is_equal_approx(room.quarter.rung, room.t), "anyone may ring the Great Chime")
	room.player.p = room.lift_front(room.hangar_lift())
	room.leave()
	ok(g.exchange.node.has_method("tower_door") and g.exchange.node.player.p.distance_to(g.exchange.node.tower_door()) < 1.0, "the lift takes you back down to the tower's foot")
	_leave_station()
	# elsewhere: friends of the Concord, no quarter, none among the Swarm
	for q in [["concord_prime", true], ["vharr_hive", false]]:
		var other = _station_at(q[0])
		var n2 := 0
		if other != null:
			for n in other.crowd.npcs:
				n2 += 1 if str(n.style) == "oruun" else 0
			var kept := 0
			for k in other.keepers:
				kept += 1 if k.has("oruun") else 0
			var jobs := {}
			for n in other.crowd.npcs:
				if str(n.style) == "oruun":
					jobs[str(n.look.get("job", "")) if n.look.has("wear") else str(n.look.role)] = true
			ok(jobs.has("guard") == bool(q[1]) or jobs.has("crew") == bool(q[1]), "%s: Oruun at work and at leisure %s" % [q[0], str(jobs.keys())])
			ok(not other.homes and other.quarter == null and (n2 > 0) == bool(q[1]) and (kept > 0) == bool(q[1]), "%s: no quarter, %d Oruun about, %d behind a counter" % [q[0], n2, kept])
			_leave_station()
		else:
			ok(false, "dock at " + str(q[0]))
	# and in the hangars, on the deck crew and flying ships
	var hg = preload("res://src/stations/hangar.gd").new()
	hg.g = g
	for q in [["concord_prime", true], ["vharr_hive", false]]:
		g.S.current = g.db.capital_planet(g.db.system_by_key(q[0]))
		hg.npcs = []
		for i in range(60):
			hg.npcs.append({"model": "crew" if i % 3 else "pilot"})
		hg._oruun_hands()
		var hands: Array = hg.npcs.filter(func(n): return n.has("oruun"))
		ok((hands.size() > 0) == bool(q[1]) and hands.size() < 30, "%s: %d of 60 hangar hands are Oruun" % [q[0], hands.size()])
	hg.free()
	g.S.current = was

func test_station_floors():
	var room = _hall()
	ok(room != null and room.has_method("ride"), "the hangar lift takes you up into the station")
	if room == null:
		return
	var I = room.Items
	var ids: Array = []
	for f in room.FLOORS:
		ids.append(str(f.id))
	ok(ids == ["lobby", "food", "gear", "ship"], "four floors: concourse, consumables, outfitters, shipworks")
	ok(room.fl == 0 and room.player.p.distance_to(room.lift_front(room.hangar_lift())) < 1.0, "you arrive on the concourse at the hangar lift")
	var linked := true
	for f in range(room.FLOORS.size()):
		for k in range(room.FLOORS.size()):
			if k != f and room.lift_to(f, k).is_empty():
				linked = false
	ok(linked and room.lifts.size() == room.FLOORS.size(), "one lift on every floor goes to every other floor")
	ok(not room.lift_to(0, -1).is_empty() and room.lift_to(1, -1).is_empty(), "only the concourse has the hangar lift")
	# shops sit inside their floor, on the floor the brief puts them
	var inside := true
	var where := {}
	for z in range(I.ZONES.size()):
		var f: int = room.zone_floor(z)
		var r: Rect2 = room.shop_rect(z)
		if r.position.x < 0.0 or r.end.x > room.floor_w(f) * room.T or room.floor_of(r.get_center()) != f:
			inside = false
		where[str(I.ZONES[z].id)] = str(room.FLOORS[f].id)
	ok(inside, "every shop sits inside its floor")
	ok(where.noodles == "food" and where.grill == "food" and where.cafe == "food" and where.bar == "food" and where.rations == "food", "food, stims and field supplies share a floor")
	ok(where.armour == "gear" and where.threads == "gear" and where.helmets == "gear" and where.guns == "gear" and where.pharmacy == "gear", "clothes, armour, helmets, guns and health shots share a floor")
	ok(where.outfit == "ship" and where.gear == "ship" and where.fleet == "ship" and where.modules == "ship" and where.haulers == "ship" and where.bots == "ship", "upgrades, mining gear, drones, base kits, haulers and BOLT & BEEP are on the shipworks floor")
	ok(where.contracts == "lobby", "the contract hub is on the concourse")
	var food_only := true
	for z in range(I.ZONES.size()):
		if where[str(I.ZONES[z].id)] == "food":
			for it in room.items.stock(str(I.ZONES[z].id)):
				if not str(it.kind) in ["food", "boost", "grenade"]:
					food_only = false
	ok(food_only, "that floor sells only things you use up")
	var board := false
	for d in room.displays:
		if int(d.fl) == 0 and str(d.item.kind) == "missions" and str(d.base) == "none":
			board = true
	ok(board, "the concourse atrium has a contract board")
	# everything on a floor can be walked to from its lifts
	var all_ok := true
	var missing := ""
	for f in range(room.FLOORS.size()):
		var seen := _walk_floor(room, room.lift_front(room.lift_on(f)))
		var goals: Array = []
		for z in range(I.ZONES.size()):
			if room.zone_floor(z) == f:
				goals.append([str(I.ZONES[z].id), room.shop_entry(z)])
		for l in room.lifts:
			if int(l.fl) == f:
				goals.append(["lift " + str(l.label), room.lift_front(l)])
		for gl in goals:
			if not _reached(seen, gl[1]):
				all_ok = false
				missing += " %s(%d)" % [gl[0], f]
	ok(all_ok, "every shop and lift can be walked to" + missing)
	# riding the lifts
	ok(room.ride(1) and room.fl == 1 and room.floor_of(room.player.p) == 1 and room.player.p.distance_to(room.lift_front(room.lift_to(1, 0))) < 1.0, "a lift takes you to another floor, out of the lift back")
	ok(room.ride(3) and room.fl == 3 and room.baked_floor == 3, "the new floor is baked when you arrive")
	room.player.p = room.lift_front(room.lift_to(3, 0)) + Vector2(0, -0.2 * room.T)
	room.update_near()
	ok(room.near is Dictionary and str(room.near.get("kind", "")) == "lift" and int(room.near.to) == room.LIFT_ANY, "stand at a lift to use it")
	room.interact()
	var pick = room.modal
	ok(pick != null and pick.has_method("floors"), "the lift asks which floor")
	var labels: Array = []
	for d in room.lift_dests():
		labels.append(str(d.label) + ("*" if d.here else ""))
	ok(labels.size() == room.FLOORS.size() and str(labels[3]).ends_with("*") and not labels.any(func(s): return s.begins_with("HANGAR")), "every floor is on the list, this one marked (%s)" % ", ".join(labels))
	if pick != null:
		pick.ride(range(pick.rows.size()).filter(func(k): return pick.rows[k].num == "1")[0])
	ok(room.fl == 0 and room.modal == null, "and it rides back to the concourse")
	ok(room.lift_dests()[0].to == -1, "from the concourse the lift also goes down to the hangar")
	room.player.p = room.gate_point()
	room.update_near()
	ok(not (room.near is Dictionary and int(room.near.get("to", 0)) == -2), "no sales hall doors on a station: ships are sold in capital cities")
	ok(not g.purchases.hull_sold_here() and not room.items.buy({"kind": "hull", "key": 8}) and not g.S.hull_owned.has(8), "the concourse yard does not sell medium hulls")
	# shops and the crowd keep to their own floor
	var keepers_ok := true
	for k in room.keepers:
		if room.floor_of(k.p) != int(k.fl):
			keepers_ok = false
	ok(keepers_ok, "shopkeepers stand on their own floor")
	# decor spots for the furniture pass
	var kinds := {}
	for dsp in room.DECOR_SPOTS:
		kinds[str(dsp.floor) + ":" + str(dsp.kind)] = true
	var decor_ok := true
	for f in room.FLOORS:
		if not (kinds.has(str(f.id) + ":bench") or kinds.has(str(f.id) + ":table")) or not (kinds.has(str(f.id) + ":plant") or kinds.has(str(f.id) + ":planter")):
			decor_ok = false
	ok(decor_ok and room.DECOR_SPOTS.size() > 40, "every floor lists its seating and plant spots (%d)" % room.DECOR_SPOTS.size())
	# food buffs you on foot and patches injuries
	var p = g.personal
	g.S.credits = 5000.0
	p.st().fed = 0.0
	var sp0: float = p.speed_mult()
	g.roles.set_injury(40.0)
	ok(g.gear.buy_food("coffee") and p.speed_mult() > sp0 * 1.05 and g.roles.injury() < 40.0, "coffee speeds you up on foot and patches injuries")
	p.st().fed = 0.0
	p.st().sip = 0.0
	var dmg0: float = float(p.gun_stats(p.gun()).dmg)
	ok(g.gear.buy_food("burger") and float(p.gun_stats(p.gun()).dmg) > dmg0, "a burger adds gun damage")
	p.st().fed = 0.0
	var cut0: float = p.damage_cut()
	ok(g.gear.buy_food("ration") and p.damage_cut() > cut0, "a ration box cuts damage taken")
	p.st().fed = 0.0
	ok(p.food_buff("dmg") == 0.0 and p.speed_mult() == sp0, "buffs end when the meal wears off")
	var card: Dictionary = room.items.info({"kind": "food", "key": "brew"})
	ok(str(card.desc).contains("gun damage") and str(card.model).begins_with("vx_int_food"), "food cards list the buff and show the dish")
	g.roles.set_injury(0.0)
	_leave_station()

func test_crowds():
	var room = _hall()
	if room == null:
		ok(false, "station room for the crowd")
		return
	var cr = room.crowd
	var sizes_ok := true
	for f in range(room.FLOORS.size()):
		var n: int = cr.floors[f].size()
		if n < 20 or n > 40:
			sizes_ok = false
	ok(sizes_ok and cr.npcs.size() == room.npcs.size(), "every floor has 20 to 40 people")
	var busy := 0
	for n in cr.floors[1]:
		if str(n.state) == "act":
			busy += 1
	ok(busy >= cr.floors[1].size() / 3, "the consumables floor starts busy (%d of %d at a table, counter or display)" % [busy, cr.floors[1].size()])
	var looks := {}
	for n in cr.floors[1]:
		looks[str(n.look)] = true
	ok(looks.size() >= cr.floors[1].size() * 0.7, "people look different from one another")
	# simulate the consumables floor for a minute
	room.ride(1)
	var before0: Array = []
	for n in cr.floors[0]:
		before0.append(n.p)
	var start1: Array = []
	for n in cr.floors[1]:
		start1.append(n.p)
	var seen := {}
	var queue_ok := true
	for i in range(600):
		cr.step(0.1, 1)
		for n in cr.floors[1]:
			var k := str(n.state)
			if k == "act" and not n.spot.is_empty():
				k = str(n.spot.kind)
			elif k == "act" and not n.q.is_empty():
				k = "queue"
			seen[k] = true
		if i % 50 == 0:
			for q in room.queues[1]:
				var occ := {}
				for j in range(q.occ.size()):
					var o = q.occ[j]
					if o != null:
						if occ.has(int(o.id)) or not is_same(o.q, q) or int(o.qi) != j:
							queue_ok = false
						occ[int(o.id)] = true
	var moved := 0
	for i in range(cr.floors[1].size()):
		if (cr.floors[1][i].p as Vector2).distance_to(start1[i]) > 4.0:
			moved += 1
	ok(moved >= cr.floors[1].size() / 2, "people walk about (%d of %d moved)" % [moved, cr.floors[1].size()])
	ok(seen.has("sit") and seen.has("queue") and (seen.has("browse") or seen.has("lean")) and seen.has("walk"), "they sit and eat, queue at counters, browse and lean on railings: %s" % str(seen.keys()))
	ok(queue_ok, "queues keep one person per place, in order")
	var still := true
	for i in range(cr.floors[0].size()):
		if (cr.floors[0][i].p as Vector2) != before0[i]:
			still = false
	ok(still, "only the floor you are on is simulated")
	var bounds_ok := true
	for n in cr.floors[1]:
		var ly: float = room.local_y(n.p)
		if room.floor_of(n.p) != 1 or n.p.x < 0.0 or n.p.x > room.floor_w(1) * room.T or ly < 0.0 or ly > room.H * room.T:
			bounds_ok = false
	ok(bounds_ok, "people stay on their floor")
	# lifts: people step into a lift and come out later
	var rode: bool = seen.has("gone")
	if not rode:
		room.player.p = room.at(1, 30.0, 19.5)
		var n0: Dictionary = cr.floors[1][0]
		cr._leave(n0)
		for s in room.spots[1]:
			if str(s.kind) == "lift":
				n0.spot = s
				n0.path = [s.p]
				n0.state = "walk"
				break
		for i in range(900):
			cr.step(0.1, 1)
			if str(n0.state) == "gone":
				rode = true
				break
	ok(rode, "people ride the lifts")
	# only what is on screen is drawn and animated
	room.view_rect = Rect2(room.player.p - Vector2(120, 80), Vector2(240, 160))
	cr.step(0.016, 1)
	var vis := 0
	for n in cr.floors[1]:
		if n.vis:
			vis += 1
	cr.draw(room.vox, 1)
	ok(cr.drawn == vis and cr.drawn < cr.floors[1].size() and cr.stepped < cr.floors[1].size(), "only people on screen are drawn (%d) and fully stepped (%d of %d)" % [cr.drawn, cr.stepped, cr.floors[1].size()])
	# people steer round you, and you push through a crowd
	var w: Dictionary = {}
	for n in cr.floors[1]:
		if str(n.state) == "walk" and not n.path.is_empty() and (n.path[0] as Vector2).distance_to(n.p) > 40.0:
			# in the open, so a display or wall doesn't pin them against you
			var ahead: Vector2 = (n.p as Vector2) + ((n.path[0] as Vector2) - (n.p as Vector2)).normalized() * 24.0
			if room.blocked(n.p, 24.0) or room.blocked(ahead, 24.0):
				continue
			w = n
			break
	if not w.is_empty():
		room.player.p = (w.p as Vector2) + ((w.path[0] as Vector2) - (w.p as Vector2)).normalized() * 24.0
		var p0: Vector2 = w.p
		var closest := INF
		for i in range(40):
			cr.step_npc(w, 0.05)
			closest = minf(closest, (w.p as Vector2).distance_to(room.player.p))
		ok(closest >= cr.RADIUS + cr.PLAYER_R - 0.5, "people don't walk through you (closest %.1f)" % closest)
		ok((w.p as Vector2).distance_to(p0) > 20.0, "they swerve round you and carry on")
	var st: Dictionary = {}
	for n in cr.floors[1]:
		if str(n.state) == "act" and n.q.is_empty() and not cr._sitting(n) and (n.home as Vector2) != Vector2.INF:
			st = n
			break
	if not st.is_empty():
		var h: Vector2 = st.home
		st.t = 10.0     # still busy at their place for the whole check
		room.player.p = h + Vector2(3, 0)
		cr.step_npc(st, 0.05)
		var pushed: float = (st.p as Vector2).distance_to(h)
		room.player.p = h + Vector2(200, 0)
		for i in range(40):
			cr.step_npc(st, 0.05)
		ok(pushed > 2.0 and (st.p as Vector2).distance_to(h) < 1.0, "you push people aside (%.1f) and they step back to their place" % pushed)
	# walking feels like people: nobody overlaps, routes cut across at angles
	room.player.p = room.at(1, 2.0, 30.0)
	room.view_rect = Rect2(-100000, -100000, 200000, 200000)
	var overlaps := 0
	var angled := 0
	var turns := 0
	for i in range(300):
		var fa: Array = []
		for n in cr.floors[1]:
			fa.append(float(n.face))
		cr.step(0.05, 1)
		var l: Array = cr.floors[1]
		for a in range(l.size()):
			var na: Dictionary = l[a]
			if na.vis and str(na.state) == "walk" and (na.v as Vector2).length() > 10.0:
				var ang: float = absf(fmod((na.v as Vector2).angle() + TAU, PI * 0.5))
				if ang > 0.2 and ang < PI * 0.5 - 0.2:
					angled += 1
			if na.vis and absf(angle_difference(fa[a], float(na.face))) > 1.0:
				turns += 1
			for b in range(a + 1, l.size()):
				var nb: Dictionary = l[b]
				if cr._pushable(na) > 0.0 and cr._pushable(nb) > 0.0 and (na.p as Vector2).distance_to(nb.p) < cr.RADIUS * 2.0 - 1.0:
					overlaps += 1
	ok(overlaps < 20, "walkers keep out of each other (%d overlaps in 300 frames)" % overlaps)
	ok(angled > 100, "people walk at free angles, not just along the grid (%d)" % angled)
	ok(turns == 0, "and turn smoothly, never snapping round (%d snaps)" % turns)
	_leave_station()

## v0.25 Ship Sales Hall (#57): every hull on show at true scale, and the
## deal panel's buy and insure paths; rentals (rentals.gd): fee, rules,
## expiry when docked and in flight, losing a rented ship.
## The grand ship hall (ship_hall.gd): every ship on sale at full size, by
## type, open to walk into.
func test_ship_hall():
	var ex = g.exchange
	var keep_wi := int(g.S.current)
	var old_cr := float(g.S.credits)
	var old_hull := int(g.S.hull_id)
	var old_owned: Array = g.S.hull_owned.duplicate()
	g.S.credits = 5000000.0
	var Hall = load("res://src/stations/sales_hall.gd")
	ok(Hall.scene_for(g) == Hall.GRAND and Hall.scene_for(g, {"from_city": {}}) == Hall.GRAND, "stations and cities all lead to the grand hall")
	ok(g.sales_hall_enter(), "into the grand hall")
	var room = ex.node if ex.node != null and ex.node.has_method("guide_to") else g.scenes.mode_node
	ok(room != null and room.has_method("guide_to"), "it is the grand one")
	if room == null or not room.has_method("guide_to"):
		return
	var seen := {}
	var scale_ok := true
	var deck_ok := true
	for d in room.displays:
		seen[int(d.hull)] = int(d.area)
		scale_ok = scale_ok and is_equal_approx(float(d.sc), room.ShipLayout.hull_k(str(g.db.hull(int(d.hull)).cls), str(g.db.hull(int(d.hull)).key)))
		deck_ok = deck_ok and (d.deck as Rect2).size.x > 0.0
	var sold: int = range(g.db.data.HULLS.size()).filter(func(i): return not g.laurels.earned_only(i) and g.purchases.listed(i)).size()
	ok(seen.size() == sold and scale_ok and deck_ok, "every ship on sale is there at its real size with a deck (%d of %d)" % [seen.size(), sold])
	for a in range(room.AREAS.size()):
		ok(seen.values().has(a), "%s have an area" % room.AREAS[a].name)
	var outside: Array = room.displays.filter(func(d): return int(d.area) < 0)
	ok(outside.size() == room.tubes.size() and outside.all(func(d): return room.capital(g.db.hull(int(d.hull)))), "the capital ships are docked outside, a gangway each (%d)" % outside.size())
	var lap := 0
	for i in range(room.ships.size()):
		for j in range(i + 1, room.ships.size()):
			var a: Dictionary = room.ships[i]
			var b: Dictionary = room.ships[j]
			if Rect2(a.p - Vector2(a.rx, a.ry), Vector2(a.beam, a.len)).intersects(Rect2(b.p - Vector2(b.rx, b.ry), Vector2(b.beam, b.len))):
				lap += 1
	ok(lap == 0, "no two ships overlap (%d)" % lap)
	var gone := {}
	for pr in room.props:
		if room.vox.sprite(pr[0]) == null:
			gone[pr[0]] = true
	ok(gone.is_empty(), "every piece of the hall has a model %s" % [gone.keys()])
	# you can walk from the doors to every ship, and up its ramp onto its deck
	var shut: Array = []
	var no_way: Array = []
	for d in room.displays:
		if room.blocked(room.stand_spot(d), 7.0) or not room.guide_to(d):
			no_way.append(d.key)
		var p: Vector2 = d.foot + Vector2(0, 30)
		var up := false
		for _k in range(100):        # a grown hull's stern runs on past the ramp's foot (`aft`)
			if room.blocked(p - Vector2(0, 4), 7.0):
				break
			p.y -= 4.0
			if d.ship.on_deck(p) and room.floor_z(p) >= room.ShipLayout.DECK_Z - 0.1:
				up = true
				break
		if not up:
			shut.append(d.key)
	ok(no_way.is_empty(), "the trail of lights finds a way to every ship %s" % [no_way])
	ok(shut.is_empty(), "every ramp leads aboard %s" % [shut])
	room.guide_d = null
	# walk up to one: it opens, nobody's freight aboard, and closes behind you
	var s: Dictionary = room.display_of(int(g.db.hull_index("seeker")) if g.db.has_method("hull_index") else int(room.displays[0].hull))
	room.player.p = s.foot + Vector2(0, 20)
	room._process(0.0)
	ok(is_same(room.open_d, s) and room.cut.k >= 1.0 and s.get("built", false), "a ship opens when you come to its ramp")
	room.player.p = s.ship.tile(s.ship.cc, s.ship.deck * 0.6)
	room._process(0.0)
	ok(room.cut.k >= 1.0 and room.floor_z(room.player.p) > 0.0, "and stays open while you are aboard")
	room.player.p = room.DESK_P * room.T + Vector2(0, 60)
	room._process(0.0)
	ok(room.cut.k <= 0.0, "and closes when you leave")
	var groups: Array = room.desk_groups()
	var listed := 0
	for gr in groups:
		listed += gr.hulls.size()
	ok(listed == sold and groups.size() == room.areas.size() + 1, "the desk lists them all by type")
	# buying is the same deal as everywhere
	room.player.p = room.stand_spot(s)
	room.update_near()
	ok(is_same(room.near, s), "its terminal is by the ramp")
	room.interact()
	ok(room.modal != null and _press(room.modal, "Buy ·") and g.S.hull_owned.has(int(s.hull)), "and sells you the ship")
	if room.modal != null:
		room.modal.close()
	ok(g.area_map.available() and (g.area_map.current().floors[0].rooms as Array).size() == room.areas.size(), "the map shows the areas")
	room.leave()
	g.S.current = keep_wi
	g.S.credits = old_cr
	g.S.hull_id = old_hull
	g.S.hull_owned = old_owned

func test_sales_hall():
	var ex = g.exchange
	var rent = g.purchases.rentals
	var old_hull := int(g.S.hull_id)
	var old_cr := float(g.S.credits)
	var old_owned: Array = g.S.hull_owned.duplicate()
	g.S.credits = 3000000.0
	ok(rent.fee(9, 3) == roundf(g.hull_cost(9) * 0.06), "a rental costs 2% of the price per in-game hour")
	ok(rent.lock(9, 0) != "" and rent.lock(9, 25) != "" and rent.lock(g.db.starter, 2) != "", "rentals run 1 to 24 hours, and not for a ship you own")
	# from a docked station the hall replaces the hangar
	ok(ex.dock() and ex.in_hangar(), "dock first")
	ok(g.has_method("sales_hall_enter") and g.sales_hall_enter(), "game.sales_hall_enter() opens the sales hall")
	var room = ex.node
	ok(room != null and room.has_method("display_of") and ex.inside() and not ex.in_hangar(), "the hall is mounted in the station")
	if room != null and room.get("npcs") != null:
		# shoppers stroll like people: no overlaps, no snapping round
		var pp0: Vector2 = room.player.p
		room.player.p = Vector2(-500, -500)
		var lap := 0
		var snaps := 0
		var moved := 0
		var p0: Array = []
		for n in room.npcs:
			p0.append(n.p)
		for i in range(200):
			var fa: Array = []
			for n in room.npcs:
				fa.append(float(n.face))
			room.step_npcs(0.05)
			for a in range(room.npcs.size()):
				var na: Dictionary = room.npcs[a]
				if absf(angle_difference(fa[a], float(na.face))) > 1.0:
					snaps += 1
				for b in range(a + 1, room.npcs.size()):
					if (na.p as Vector2).distance_to(room.npcs[b].p) < 9.0:
						lap += 1
		for i in range(room.npcs.size()):
			if (room.npcs[i].p as Vector2).distance_to(p0[i]) > 20.0:
				moved += 1
		ok(moved > room.npcs.size() / 2 and snaps == 0 and lap < 100, "showroom shoppers stroll (%d moved), turn smoothly (%d snaps) and keep apart (%d overlaps)" % [moved, snaps, lap])
		room.player.p = pp0
	var seen := {}
	for d in room.displays:
		seen[int(d.hull)] = true
	var sold: int = range(g.db.data.HULLS.size()).filter(func(i): return not g.db.hull(i).has("earned") and g.purchases.listed(i)).size()
	ok(seen.size() == sold, "every hull for sale is on show, and no other (%d of %d)" % [seen.size(), sold])
	var shut := 0
	for d in room.displays:
		if room.blocked(room.stand_spot(d), 7.0):
			shut += 1
	ok(shut == 0, "you can walk up to every ship and hologram (%d shut in)" % shut)
	var spots: Array = room.depth.ring_spots(200.0, 100.0, 24.0)
	var even := true
	for k in range(spots.size()):
		var gap: float = (spots[k][0] as Vector2).distance_to(spots[(k + 1) % spots.size()][0])
		even = even and gap > 18.0 and gap < 26.0
	ok(even, "a stand's blocks are laid evenly round it (%d)" % spots.size())
	# walk-up deal panel: buy and insure
	var mule: Dictionary = room.display_of(1)
	ok(not mule.is_empty(), "the Mule has a display")
	room.player.p = room.stand_spot(mule)
	room.update_near()
	ok(room.near == mule, "standing at a display selects it")
	room.interact()
	var m = room.modal
	ok(m != null and m.has_method("build_buy"), "E opens the deal panel")
	var cr := float(g.S.credits)
	var all_in: float = g.purchases.buy_cost(1)
	ok(g.purchases.bay_fee(1) > 0.0 and all_in > g.hull_cost(1), "the price includes a bay in your base's hangar")
	ok(_press(m, "Buy ·") and g.S.hull_owned.has(1) and int(g.S.hull_id) == 1 and is_equal_approx(float(g.S.credits), cr - all_in), "Buy purchases the hull and its bay (purchases.select_hull)")
	ok(g.home.bay_of(1) >= 0, "the new ship has its bay in the gallery")
	m.tab = "insure"
	m.rebuild()
	cr = float(g.S.credits)
	ok(not _press(m, "Insure ·") and g.purchases.insured(1) and is_equal_approx(float(g.S.credits), cr), "v0.196: a bought ship is insured at once, no fee")
	m.tab = "custom"
	m.rebuild()
	cr = float(g.S.credits)
	ok(_press(m, "Hazard Yellow") and g.purchases.refit.paint_of(g.S, 1) == "hazard" and float(g.S.credits) < cr, "Customise paints an owned hull")
	m.close()
	# rent
	var hal := 21
	cr = float(g.S.credits)
	ok(rent.rent(hal, 2) and int(g.S.hull_id) == hal and rent.is_rented(hal) and is_equal_approx(float(g.S.credits), cr - rent.fee(hal, 2)), "renting puts you in the ship for the fee")
	ok(int(rent.active().prev) == 1 and g.S.hull_owned.has(hal), "the rental remembers your previous ship")
	ok(not g.purchases.insure(hal) and not g.purchases.refit.apply_paint(hal, "glacier") and g.ups.lock("laser") != "", "a rented ship can't be insured or customised")
	ok(rent.lock(9, 1) != "", "one rental at a time")
	var until := float(rent.active().until)
	ok(rent.rent(hal, 1) and is_equal_approx(float(rent.active().until), until + rent.HOUR_S), "renting it again extends the rental")
	# expiry while docked: back at once
	g.S.play_time = float(g.S.play_time) + 3.0 * rent.HOUR_S + 1.0
	rent.tick()
	ok(not rent.has_active() and int(g.S.hull_id) == 1 and not g.S.hull_owned.has(hal), "an expired rental goes back at once when you're docked")
	# expiry in flight: a warning and a grace period until you dock
	room.leave()
	ok(ex.inside() and room != ex.node, "the lift takes you back to the concourse")
	ex.undock()
	if ex.in_hangar():
		ex.node.start_launch()
		ex.launch_done()
	ok(not ex.inside(), "back in space")
	rent.rent(hal, 1)
	g.S.play_time = float(g.S.play_time) + 2.0 * rent.HOUR_S
	rent.tick()
	ok(rent.has_active() and bool(rent.active().warned) and int(g.S.hull_id) == hal, "in flight you're warned and keep the ship until you dock")
	ex.dock()
	rent.tick()
	ok(not rent.has_active() and int(g.S.hull_id) == 1, "docking hands the overdue rental back")
	ex.node.start_launch()
	ex.launch_done()
	# losing a rented ship costs half its price
	rent.rent(hal, 4)
	g.S.credits = 1000000.0
	var lost: String = g.purchases.lose_uninsured()
	ok(lost == "Halberd" and is_equal_approx(float(g.S.credits), 1000000.0 - roundf(g.hull_cost(hal) * 0.5)) and int(g.S.hull_id) == 1 and not rent.has_active(), "losing a rented ship costs a 50% penalty and gives your ship back")
	# away from a station it opens as a scene mode
	ok(g.sales_hall_enter() and g.scenes.in_mode() and g.scenes.mode == "sales_hall", "from space the hall opens as the sales_hall mode")
	var r2 = g.scenes.mode_node
	ok(r2 != null and r2.displays.size() > 20, "and it has its displays")
	r2.leave()
	ok(not g.scenes.in_mode(), "its lift leaves the mode")
	g.S.hull_id = old_hull
	g.S.credits = old_cr
	g.S.hull_owned = old_owned
	g.S.erase("rentals")
	g.ship.compute()

## Press the first button in a panel whose text starts with `prefix`.
func _press(panel: Node, prefix: String) -> bool:
	for b in panel.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with(prefix) or (b as Button).text.contains(prefix):
			if (b as Button).disabled:
				return false
			(b as Button).pressed.emit()
			return true
	return false

## Dock at your own base and take the hangar lift up into it.
func enter_home_base():
	var ex = g.exchange
	var pt: Dictionary = {}
	for q in ex.ports(g.base.base_wi()):
		if str(q.kind) == "base":
			pt = q
	g.travel(g.base.base_wi())
	ex.dock(pt)
	if ex.in_hangar():
		ex.to_concourse()     # your ship has no bay: the pad's lift goes up
	return ex.node

func leave_home_base():
	var ex = g.exchange
	if ex.node != null and ex.node.has_method("room_at"):
		ex.undock()
		if ex.node != null and ex.node.has_method("room_at") and float(ex.node.launch) >= 0.0:
			ex.launch_done()          # v0.179 lifted out of its gallery bay
	if ex.in_hangar():
		ex.node.start_launch()
		ex.launch_done()

## v0.77: a station you own is walkable, built from the base modules with
## its own layout.
func test_station_walk():
	var bw: int = g.base.base_wi()
	var wi: int = bw + 1
	g.S.unlocked = maxi(int(g.S.unlocked), wi + 1)
	g.rocks.ensure(wi)
	g.colonies.colony(wi).stage = 1
	g.colonies.colony(wi).template = "fortress"
	var ex = g.exchange
	var pt: Dictionary = {}
	for q in ex.ports(wi):
		if str(q.kind) == "base":
			pt = q
	ok(not pt.is_empty(), "your station has landing pads")
	g.travel(wi)
	ex.dock(pt)
	if ex.in_hangar():
		ex.to_concourse()
	var room = ex.node
	ok(room != null and room.has_method("room_at") and g.home.site == wi, "you walk up into your own station")
	ok(room != null and room.rooms.size() == g.home.station_layout(wi).cells.size() and g.home.has_module("range") and g.home.has_module("armoury"), "a fortress station has its own rooms: armoury and firing range")
	ok(str(ex.node.opts.get("label", "")).begins_with("YOUR STATION"), "the docking card names your station")
	leave_home_base()
	ok(g.home.site == -1 and g.home.cells().size() == g.home.st().cells.size(), "leaving puts the planner back on your home base")
	g.travel(bw)

## Base things answer from every side, can be walked to with a click and are
## all in the base menu (stations/base_reach.gd, base_menu.gd, armour_bench.gd).
func test_base_reach():
	g.S.hull_owned = [0]
	g.S.hull_id = 0
	g.home.dev_full()
	var room = enter_home_base()
	room.player.seated = false
	var rc = room.reach
	# from each side of its furniture with floor to stand on, whichever way in
	var bad := []
	var one_side := []
	for s in room.stations:
		var b = rc.box(s)
		if b == null:
			continue
		var r: Rect2 = b
		var open := 0
		for d in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0)]:
			var p: Vector2 = r.get_center() + d * (r.size * 0.5 + Vector2(12, 12))
			if room.blocked(p, 7.0) or int(room.room_at(p).get("id", -2)) != int(s.room):
				continue
			open += 1
			var n = rc.nearest(p, (-d as Vector2).angle())
			if n == null or rc.box(n) != b:
				bad.append("%s %s" % [s.kind, d])
		if open < 2:
			one_side.append(s.kind)
	ok(bad.is_empty(), "furniture answers from every open side %s" % str(bad))
	print("  open on one side only: ", one_side)
	var ed = room.stations.filter(func(s): return str(s.kind) == "workshop")[0]
	var tb: Rect2 = rc.box(ed)
	var north := Vector2(tb.get_center().x, tb.position.y - 8.0)
	room.player.p = north
	room.player.face = PI * 0.5
	room.update_near()
	ok(room.near != null and str(room.near.kind) == "workshop", "the ship workshop opens from behind its table")
	ok(rc.nearest(north - Vector2(0, 200), PI * 0.5) != ed, "but not from across the room")
	ok(rc.under(tb.get_center()) == ed, "the pointer finds it")
	# every station can be walked to from the hub
	var lost := []
	var hub_p: Vector2 = room.at(room.first_room("core"), 5.0, 6.6)
	var t0 := Time.get_ticks_msec()
	for s in room.stations:
		if rc.way(hub_p, s).is_empty() and rc.far(s, hub_p) >= 0.9:
			lost.append(s.kind)
	print("  %d ways found in %d ms" % [room.stations.size(), Time.get_ticks_msec() - t0])
	ok(lost.is_empty(), "there is a way from the hub to every station %s" % str(lost))
	# a click walks over and uses it
	var bench = room.stations.filter(func(s): return str(s.kind) == "suitbench")[0]
	room.player.p = hub_p
	ok(rc.go(bench) and rc.goal != null, "a click on something far sets off towards it")
	var steps := 0
	while room.modal == null and rc.goal != null and steps < 3000:
		room.walk(1.0 / 60.0)
		steps += 1
	ok(room.modal != null and room.modal.get("page") != null, "and opens it on arrival (%d frames)" % steps)
	var ab = room.modal
	# the armour bench: pieces you don't wear too, one Mk, the top, or the lot
	var p = g.personal
	var Suits := preload("res://src/onfoot/suits.gd")
	var low: Array = Suits.SET_ORDER.filter(func(k): return int(Suits.SETS[k].tier) == 1)
	if ab != null:
		for sl in Suits.SLOTS:
			for k in low.slice(0, 2):
				if not p.owns(sl, k):
					p.st().owned[sl].append(k)
			p.st().get_or_add("mk", {}).erase(sl + ":" + low[0])
			p.st().mk.erase(sl + ":" + low[1])
			p.wear(sl, low[0])
		g.S.credits = 1.0e6
		ab.pick_tab("all")
		var o: Array = ab.pieces().filter(func(q): return q.slot == "torso" and q.key == low[1])
		ok(o.size() == 1, "armour you own but don't wear is on the bench")
		ab.pick(o[0])
		ok(str(p.look().torso) == low[0] and ab.try_on.get("torso", "") == low[1], "picking it shows it on you without changing clothes")
		var c1: float = p.upgrade_price("torso", low[1])
		ok(ab.raise([["torso", low[1]]], 2) and p.mk_of("torso", low[1]) == 2 and is_equal_approx(g.S.credits, 1.0e6 - c1), "one Mk up costs the difference")
		ab.pick_tab("worn")
		var list: Array = Suits.SLOTS.map(func(sl): return [sl, low[0]])
		var whole := 0.0
		for e in list:
			whole += ab.price_to(e[0], e[1], 3)
		g.S.credits = whole - 1.0
		ok(not ab.raise(list, 3) and p.mk_of("torso", low[0]) == 1, "too poor: nothing is half done")
		g.S.credits = whole
		ok(ab.raise(list, 3) and is_zero_approx(g.S.credits) and Suits.SLOTS.all(func(sl): return p.mk_of(sl, low[0]) == 3), "the whole suit goes to Mk III in one press")
		ab.close()
		room.modal = null
	# the base menu: every service, opened from where you stand
	ok(room.open_terminal() and room.modal != null, "the base menu opens anywhere in the base")
	var rows := {}
	for b in room.modal.find_children("*", "Button", true, false):
		if b.has_meta("service"):
			rows[b.get_meta("service")] = true
	var want := {}
	for s in room.stations:
		if not str(s.kind) in ["gun_bay", "pod", "trophy", "exhibit", "bay", "lift", "board", "utility"]:
			want[str(s.kind)] = true
	ok(want.keys().all(func(k): return rows.has(k)), "it lists every service the base has %s" % str(want.keys().filter(func(k): return not rows.has(k))))
	room.modal.use("workshop")
	ok(room.modal != null and room.modal.get("plan") != null, "and opens one from across the base")
	if room.modal != null:
		room.modal.close()
		room.modal = null
	leave_home_base()

## #88 #93: the walkable base, its rooms and how you get in and out.
func test_home_base():
	var hm = g.home
	ok(g.S.base.has("home") and hm.cells().size() == hm.HUB_STARTER.size() + g.S.hull_owned.size() + 1 and hm.has_module("core") and hm.has_module("cargo") and hm.is_hub(), "a new base starts as a hub with a bay per ship, a cargo bay, armoury, workshop and quarters")
	ok(str(hm.st().theme) == "atelier", "in white atelier panels")
	# older saves: no home section, a damaged one, a bad theme
	var old := {"credits": 1.0, "worlds": g.S.worlds, "base": {"wi": 0, "chosen": true}}
	g.stores.migrate(old, 9)
	var oh: Dictionary = old.base.home
	ok(oh.cells.size() == hm.HUB_STARTER.size() and str(oh.layout) == "hub", "an older save with no base gains the starter hub")
	var bad := {"home": {"cells": [{"id": 1, "key": "nonsense", "x": 0, "y": 0}], "theme": "plaid", "guns": "oops"}}
	hm.ensure(bad)
	ok(bad.home.cells.size() == hm.HUB_STARTER.size() and str(bad.home.theme) == "atelier" and bad.home.guns is Array, "a damaged base section is repaired")
	# v0.278 a hub from before the common room gets one, and decor moves out of the new doorway
	var v3: Dictionary = hm.default_home()
	v3.v = 3
	v3.cells = v3.cells.filter(func(c): return str(c.key) != "common")
	var qid: int = int(v3.cells.filter(func(c): return str(c.key) == "quarters")[0].id)
	v3.decor = [{"room": qid, "x": 0, "y": 4, "key": "vx_int_plant"}]
	hm.ensure({"home": v3})
	ok(v3.cells.filter(func(c): return str(c.key) == "common").size() == 1 and v3.cells.size() == hm.HUB_STARTER.size() and hm.HUB_QUARTERS_DECOR.has(Vector2i(v3.decor[0].x, v3.decor[0].y)), "an older hub base gains the common room")
	var v4: Dictionary = hm.default_home()
	v4.v = 4
	v4.cells = v4.cells.filter(func(c): return str(c.key) != "range")
	hm.ensure({"home": v4})
	hm.ensure({"home": v4})
	ok(v4.cells.filter(func(c): return str(c.key) == "range").size() == 1, "and the firing range, once")
	# v0.175 an old grid base becomes a hub: rooms join their wings, the rest is refunded
	var grid := {"home": {"cells": [{"id": 1, "key": "core", "x": 0, "y": 0}, {"id": 2, "key": "hangar_m", "x": 1, "y": 0},
		{"id": 3, "key": "storage", "x": -1, "y": 0}, {"id": 4, "key": "corridor", "x": 0, "y": 1}, {"id": 5, "key": "hydro", "x": 0, "y": 2},
		{"id": 6, "key": "reactor", "x": 1, "y": 1}, {"id": 7, "key": "ops", "x": -1, "y": 1}], "next_id": 8, "theme": "steel",
		"decor": [{"room": 7, "x": 0, "y": 1, "key": "vx_int_plant"}, {"room": 5, "x": 0, "y": 1, "key": "vx_int_plant"}]}}
	hm.ensure(grid)
	ok(str(grid.home.layout) == "grid", "an old base loads as a grid")
	var refund: float = hm.to_hub(grid.home)
	var gk := {}
	for c in grid.home.cells:
		gk[str(c.key)] = str(c.get("wing", "hub"))
	ok(str(grid.home.layout) == "hub" and gk.get("hangar_m") == "north" and gk.get("storage") == "east" and gk.get("hydro") == "south", "its rooms join their wings")
	ok(gk.has("armoury") and gk.has("workshop") and gk.has("quarters"), "every wing gets its first room")
	ok(not gk.has("corridor") and not gk.has("reactor") and not gk.has("ops"), "corridors, reactors and mission ops go")
	ok(is_equal_approx(refund, float(hm.MODULES.corridor.cost + hm.MODULES.reactor.cost + hm.MODULES.ops.cost)), "and are refunded in full (%d CR)" % int(refund))
	ok(grid.home.decor.size() == 1 and (grid.home.items as Array).any(func(it): return str(it.get("key", "")) == "vx_int_plant"), "decor from a refunded room goes back to storage")
	ok(str(grid.home.theme) == "atelier", "the default steel becomes white atelier")
	# hangar bay classes
	var keys := []
	for i in range(g.db.data.HULLS.size()):
		keys.append(str(g.db.hull(i).key))
	ok(hm.bay_class_for(keys.find("sparrow")) == "S" and hm.bay_class_for(keys.find("nomad")) == "M" and hm.bay_class_for(keys.find("forge")) == "L", "hulls berth by class: S, M, L")
	ok(hm.bay_class_for(keys.find("leviathan")) == "XL" and hm.bay_class_for(keys.find("worldbreaker")) == "XL", "capital hulls (XL and X) take an XL bay")
	# in through the home hangar's lift
	var room = enter_home_base()
	ok(room != null and room.has_method("room_at") and g.exchange.inside(), "coming home you land in your base itself")
	ok(room.rooms.size() == hm.cells().size(), "every module is a room")
	ok(not room.room_at(room.player.p).is_empty() and str(room.room_at(room.player.p).key).begins_with("hangar"), "you set down in your ship's gallery bay")
	# v0.179 your ship stands in its bay as a walkable deck, nose north
	ok(room.can_launch() and room.ship != null and bool(room.player.seated) and room.player.p.distance_to(room.ship.seat_p) < 1.0, "you land at the helm, aboard")
	ok(not bool(room.flown_bay().below) and bool(room.flown_bay().deck) and is_equal_approx(float(room.flown_bay().ang), -PI * 0.5), "the ship you fly stands nose north in its gallery bay, as its deck")
	ok(room.bays.all(func(b): return is_equal_approx(float(b.ang), -PI * 0.5)), "every gallery ship stands nose north")
	# v0.225 raised floors and trenches
	var dk = room.depth
	var isle: Rect2 = dk.isles[0]
	ok(is_equal_approx(dk.rise(dk.dais), dk.ISLE_Z) and is_equal_approx(room.floor_z(isle.get_center()), dk.ISLE_Z) and is_zero_approx(dk.rise(isle.position - Vector2(40, 40))), "the command dais and the rooms' terraces stand a step up")
	ok(dk.isles.all(func(r): return not room.room_at((r as Rect2).get_center()).is_empty()), "every terrace is inside a room (%d)" % dk.isles.size())
	room.interact()
	ok(not bool(room.player.seated) and room.ship.floor_z(room.player.p) > 0.0, "up out of the pilot seat, on the deck")
	room.player.p = room.ship.seat_p + Vector2(0, 12)
	room.update_near()
	ok(room.near != null and str(room.near.kind) == "seat" and bool(room.near.get("aboard", false)), "the pilot seat is there to use")
	ok(room.station_label(room.near) == "Take the pilot seat", "and says so")
	room.interact()
	ok(bool(room.player.seated), "back in the seat")
	room.player.p = room.ship.ramp_foot() + Vector2(0, 0.6 * room.T)
	room.player.seated = false
	ok(room.ship.floor_z(room.player.p) == 0.0 and not room.blocked(room.player.p, 7.0), "down the ramp onto the bay floor")
	ok(not room.stations.any(func(s): return str(s.kind) == "lift") and room.stations.any(func(s): return str(s.kind) == "planner"), "no hub lift while your ship has a bay; the hub keeps the base planner")
	# v0.178 the cosy quarters: furniture, a kitchen, a bed you sleep in
	var pnames: Array = room.props.map(func(pr): return str(pr[0]))
	ok(pnames.has("vx_at_holo_table") and pnames.has("vx_at_kitchen") and pnames.has("vx_at_bed") and pnames.has("vx_at_sofa_n") and pnames.has("vx_at_media"), "the hub and quarters are furnished from the atelier kit")
	ok(room.stations.any(func(s): return str(s.kind) == "galley" and str(room.rooms[room.rooms.map(func(r): return int(r.id)).find(int(s.room))].key) == "quarters"), "the quarters' kitchen is a galley")
	g.roles.set_injury(0.6)
	room.sleep_t = 0.0
	room.step_sleep(room.SLEEP_T * 0.3)
	room.update_near()
	ok(room.asleep() and room.near == null, "into bed: you're asleep")
	room.step_sleep(room.SLEEP_T * 0.3)
	ok(g.roles.injury() == 0.0 and room.sleep_t > 0.0, "a night's sleep heals you")
	room.step_sleep(room.SLEEP_T)
	ok(room.sleep_t < 0.0 and room.player.p.distance_to(room.bed[1]) < 1.0 and not room.asleep(), "you get up beside the bed")
	ok(not room.stations.any(func(s): return str(s.kind) == "board"), "no lift down to a separate hangar: you walk aboard")
	ok(g.exchange.undock() and room.launch >= 0.0 and bool(room.player.seated) and g.exchange.node == room, "launching takes you to the helm and lifts the ship out through the roof")
	g.exchange.launch_done()
	ok(g.exchange.node == null and not g.exchange.inside(), "and out to space")
	# v0.62 the space door's sequence (bay_door.gd)
	var dr = preload("res://src/stations/bay_door.gd").new()
	dr.request(true)
	dr.step(0.5)
	ok(dr.alarm() and dr.k == 0.0 and dr.events.has("klaxon"), "a door asked to open sounds the klaxon and waits before moving")
	for i in range(60):
		dr.step(0.1)
	ok(dr.open() and not dr.alarm() and dr.events.has("door") and dr.events.has("seal") and dr.shield() > 0.99, "then its slats lift, it seals open and the atmosphere shield is up")
	dr.k = 0.4
	ok(dr.slat_rise(3) > dr.slat_rise(2) and dr.slat_rise(2) > dr.slat_rise(1) and dr.slat_rise(1) >= dr.slat_rise(0), "the slats lift top first, one after another")
	dr.k = 1.0
	dr.request(false)
	for i in range(40):
		dr.step(0.1)
	ok(dr.shut() and not dr.alarm(), "and closes again when asked")
	ok(dr.lock >= 1.0, "its lock pins home again")
	# a ship too big for every bay you've built waits on the pad below, by the lift
	var keys0 := []
	for i in range(g.db.data.HULLS.size()):
		keys0.append(str(g.db.hull(i).key))
	var big := keys0.find("leviathan")
	var was_owned: Array = (g.S.hull_owned as Array).duplicate()
	var was_id := int(g.S.hull_id)
	if big >= 0 and hm.bay_of(big) < 0:
		(g.S.hull_owned as Array).append(big)
		g.S.hull_id = big
		if hm.bay_of(big) < 0:
			room = enter_home_base()
			ok(room != null and room.has_method("room_at") and not room.can_launch() and room.stations.any(func(s): return str(s.kind) == "lift"), "a hull with no bay: the hub's lift goes down to the pad")
			ok(g.exchange.undock() and g.exchange.in_hangar(), "and the lift takes you down to it")
			leave_home_base()
		g.S.hull_owned = was_owned
		g.S.hull_id = was_id
	leave_home_base()
	# every kind of room
	g.S.hull_owned = [0]
	g.S.hull_id = 0
	hm.dev_full()
	var kinds := {}
	for c in hm.cells():
		kinds[str(c.key)] = true
	ok(kinds.size() == hm.WING_OF.size() + 1, "the dev base has every kind of room a hub holds (%d)" % kinds.size())
	ok(hm.utilities_ok(hm.utilities()), "a hub base has no power or life support to balance")
	room = enter_home_base()
	var want := {"hangar_s": "bay", "hangar_m": "bay", "hangar_l": "bay", "hangar_xl": "bay", "ore": "ore", "storage": "storage",
		"armoury": "armoury", "workshop": "workshop", "trophy": "trophy", "ops": "ops", "range": "range", "hire": "hire",
		"hydro": "hydro", "quarters": "bunk", "reactor": "utility", "lifesup": "utility", "core": "planner"}
	var missing := []
	for r in room.rooms:
		var k := str(r.key)
		if want.has(k) and not room.stations.any(func(s): return int(s.room) == int(r.id) and str(s.kind) == want[k]):
			missing.append(k)
	ok(missing.is_empty(), "every room has its use spot %s" % str(missing))
	# every room's floor joins up with the command hub
	var start := Vector2i(floori(room.player.p.x / room.T), floori(room.player.p.y / room.T))
	var seen := {start: true}
	var todo := [start]
	while not todo.is_empty():
		var q: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if room.tiles.has(q + d) and not seen.has(q + d):
				seen[q + d] = true
				todo.append(q + d)
	ok(seen.size() == room.tiles.size(), "you can walk from the hub to every room (%d / %d tiles)" % [seen.size(), room.tiles.size()])
	# use spots can be reached: none inside furniture
	var stuck := []
	for s in room.stations:
		if room.blocked(s.p, 5.0):
			stuck.append(str(s.kind))
	ok(stuck.is_empty(), "every use spot stands on clear floor %s" % str(stuck))
	# hulls in their bays
	var bays: Dictionary = hm.berths()
	var xl: Dictionary = hm.cells_of("hangar_xl")[0]
	ok(bays.has(int(xl.id)) and hm.bay_class_for(int(bays[int(xl.id)])) == "XL", "a capital hull takes the XL bay")
	ok(room.bays.size() == bays.size() and room.bays.size() >= 4, "the bays show your hulls")
	# decor hook: free spots in every room are floor, clear of furniture
	var bad_spots := []
	for c in hm.cells():
		var rr: Rect2i = hm.room_rect_tiles(c)
		for sp in hm.decor_spots(int(c.id)):
			var p: Vector2 = (Vector2(rr.position + sp) + Vector2(0.5, 0.5)) * room.T
			if not room.floor_at(p) or room.solids.any(func(so): return so.grow(-2.0).has_point(p)):
				bad_spots.append("%s %s" % [str(c.key), str(sp)])
	ok(bad_spots.is_empty(), "decor spots are free floor %s" % str(bad_spots))
	var arm: Dictionary = hm.cells_of("armoury")[0]
	var spot: Vector2i = hm.decor_spots(int(arm.id))[0]
	ok(hm.place_decor(int(arm.id), spot, "vx_int_plant") and not hm.place_decor(int(arm.id), spot, "vx_int_plant"), "decor goes on a free spot, once")
	ok(not hm.place_decor(int(arm.id), Vector2i(5, 3), "vx_int_plant"), "but not in the middle of the room")
	ok(hm.remove_decor(int(arm.id), spot), "and can be taken away")
	# armoury: guns between you and the walls
	g.personal.st().guns = [{"key": "pistol", "r": 0}, {"key": "rifle", "r": 1}]
	var n0: int = hm.guns().size()
	ok(hm.gun_to_base(1) and hm.guns().size() == n0 + 1 and g.personal.st().guns.size() == 1, "hang a gun in the armoury")
	ok(not hm.gun_to_base(0), "the last gun stays on you")
	ok(hm.gun_from_base(hm.guns().size() - 1) and g.personal.st().guns.size() + g.loadout.stowed().size() == 2, "and take it back")
	ok(hm.armoury_display().guns.size() == hm.guns().size() and not hm.armoury_display().armour.is_empty(), "the walls and stands show what you own")
	# hydroponics grows food packs; picking them fills your pouch
	hm.st().pantry = 0
	hm.st().hydro = 0.0
	hm.step(hm.HYDRO_GROW + 1.0)
	ok(int(hm.st().pantry) == 1, "the garden grows a food pack")
	g.gear.st().pouch = {}
	ok(hm.harvest() == 1 and int(g.gear.st().pouch.get("greens", 0)) == 1, "picking it puts it in your pouch")
	ok(g.gear.eat("greens"), "and you can eat it")
	# rooms' panels open
	for k in ["planner", "bay", "armoury", "storage", "workshop", "trophy", "hire", "range", "ore"]:
		var st: Dictionary = {}
		for s in room.stations:
			if str(s.kind) == k:
				st = s
				break
		room.near = st
		room.player.seated = false
		room.interact()
		ok(room.modal != null and is_instance_valid(room.modal), "the %s opens its panel" % k)
		room.modal.close()
		room.modal = null
	# v0.28: the mission terminal is the Wristlink's Contracts app
	for s in room.stations:
		if str(s.kind) == "ops":
			room.near = s
	room.interact()
	ok(g.ui.win.is_visible_in_tree() and g.ui.tab == "c_all", "the mission terminal opens the Contracts app")
	g.ui.close()
	# rest in your bunk
	g.roles.set_injury(30.0)
	hm.rest()
	ok(g.roles.injury() == 0.0 and int(g.pilot.st().med_wi) == g.base.base_wi(), "resting heals you and makes the base your med bay")
	leave_home_base()
	ok(not g.exchange.inside() and g.visible, "back out to space")

## v0.180 base revamp stage 4: the west wing's armoury starts with one gun
## wall and one suit pod; more are fitted for credits, from the planner or
## the armoury console.
func test_base_armoury():
	var hm = g.home
	ok(hm.arm_count("wall") == 1 and hm.arm_count("pod") == 1 and hm.gun_cap() == hm.WALL_BAYS, "a new base's armoury has one gun wall (4 bays) and one suit pod")
	var old := {"home": {"layout": "hub", "cells": hm.default_home().cells, "theme": "atelier"}}
	hm.ensure(old)
	ok(int(old.home.arm.wall) == 4 and int(old.home.arm.pod) == 4, "a base from before keeps its full armoury")
	g.S.credits = 1000.0
	ok(hm.fit_lock("wall") == "Not enough credits" and not hm.buy_fit("wall"), "a gun wall needs the credits")
	g.S.credits = 100000.0
	ok(hm.buy_fit("wall") and hm.arm_count("wall") == 2 and hm.gun_cap() == 2 * hm.WALL_BAYS and float(g.S.credits) == 100000.0 - float(hm.ARM_FIT.wall.cost), "a second wall costs %d and holds four more guns" % int(hm.ARM_FIT.wall.cost))
	hm.buy_fit("wall")
	hm.buy_fit("wall")
	ok(hm.arm_count("wall") == 4 and hm.fit_lock("wall").contains("4") and not hm.buy_fit("wall"), "up to four walls")
	# in the room: only what you own; the board waits for a boss's gun, a painting hangs in its place
	hm.guns().clear()
	var room = enter_home_base()
	ok(room != null and room.hub and room.arm_walls.size() == 4 and room.arm_boards.is_empty() and room.arm_art != null, "the armoury shows four walls, and no empty board between them")
	ok(not room.stations.any(func(s): return str(s.kind) == "fit"), "and nothing marks a place where something is missing")
	var desk = load("res://src/stations/base_panels.gd").Armoury.new(g, room)
	room.add_child(desk)
	desk.rebuild()
	var more: Array = desk.find_children("*", "Button", true, false).filter(func(b): return str(b.text).begins_with("Add a suit pod"))
	ok(more.size() == 1 and not desk.find_children("*", "Button", true, false).any(func(b): return str(b.text).begins_with("Add a gun wall")), "the console sells another pod, and no fifth wall")
	desk.queue_free()
	ok(hm.buy_fit("pod") and hm.arm_count("pod") == 2, "a second pod fits")
	leave_home_base()

## v0.181 base revamp stage 5: the east wing. The workshop's upgrade bay
## repairs and fits; paint and hull mods need the paint and mods bay;
## racks and the refinery have their hub prices.
func test_base_workshop():
	var hm = g.home
	ok(not hm.can_paint() and hm.cells_of("paint").is_empty(), "a new base has no paint bay")
	g.S.credits = 100000.0
	var pid: int = hm.buy("paint")
	var ws: Dictionary = hm.cells_of("workshop")[0]
	ok(pid > 0 and float(g.S.credits) == 90000.0 and str(hm.cell(pid).wing) == "east" and int(hm.cell(pid).x) > int(ws.x), "the paint and mods bay costs 10,000 and joins the east wing past the workshop")
	ok(hm.can_paint(), "and you can paint at home")
	ok(hm.cost_of("storage") == 4000.0 and hm.cost_of("ore") == 18000.0, "racks 4,000, the refinery 18,000")
	var cr := float(g.S.credits)
	hm.buy("storage")
	ok(float(g.S.credits) == cr - 4000.0, "a rack is charged at its hub price")
	# a base from before keeps paint and mods: its bay comes free
	var old := {"home": {"v": 2, "layout": "hub", "cells": [{"id": 1, "key": "core", "x": 0, "y": 0}, {"id": 2, "key": "workshop", "wing": "east", "x": 1, "y": 0}], "next_id": 3, "theme": "atelier"}}
	hm.ensure(old)
	ok(old.home.cells.any(func(c): return str(c.key) == "paint") and int(old.home.v) == 5, "an older base gets its paint bay free")
	var bad := {"home": {"cells": [{"id": 1, "key": "nonsense", "x": 0, "y": 0}]}}
	hm.ensure(bad)
	ok(not bad.home.cells.any(func(c): return str(c.key) == "paint"), "a repaired base doesn't")
	# in the base: the upgrade bay and the paint bay open their panels
	var room = enter_home_base()
	var kinds := {}
	for s in room.stations:
		kinds[str(s.kind)] = s
	ok(kinds.has("workshop") and kinds.has("paint") and kinds.has("craft") and not room.paint_spot.is_empty(), "the workshop has its upgrade bay and bench, the paint bay its booth")
	for k in ["workshop", "paint"]:
		room.near = kinds[k]
		room.player.seated = false
		room.interact()
		ok(room.modal != null and str(room.modal.mode) == k, "the %s opens its panel" % k)
		if k == "workshop":
			editor_checks(room.modal)
		room.modal.close()
		room.modal = null
	hologram_checks()
	leave_home_base()

## The workshop's hologram: each ship is laid down, shows three fitted parts
## and makes way for the next one you own; the editor holds it on its ship.
func hologram_checks():
	var other: int = (int(g.S.hull_id) + 1) % g.db.data.HULLS.size()
	g.S.hull_owned.append(other)
	var h = load("res://src/stations/holo_ship.gd").Hologram.new(g)
	g.add_child(h)
	var seen := {}
	var parts := {}
	for i in range(int((h.stay() + h.FADE) * 2.0 / 0.1) + 4):
		h.step(0.1, Vector2.ZERO, 30.0)
		seen[h.hull] = true
		if h.part != "":
			parts[h.part] = true
	ok(seen.size() == 2 and seen.has(other), "the hologram goes through the ships you own (%d)" % seen.size())
	ok(parts.size() == h.SHOWN * 2, "and lifts other parts out each time (%d)" % parts.size())
	for i in range(60):
		h.step(0.1, Vector2.ZERO, 30.0, other, "reactor")
	ok(h.hull == other and h.part == "reactor" and h.out > 0.99, "it follows the ship editor")
	h.queue_free()
	g.S.hull_owned.erase(other)

## The ship editor: every ship you own has a page, a part you own goes on
## from its slot, and each of its tags opens.
func editor_checks(ed):
	var other: int = (int(g.S.hull_id) + 1) % g.db.data.HULLS.size()
	g.S.hull_owned.append(other)
	ok(ed.kiosk_tabs().size() == ed.Holo.Kit.ships(g).size() and ed.hull == int(g.S.hull_id), "the ship editor opens on the ship you fly")
	ed.turn(1)
	ok(ed.hull != int(g.S.hull_id) and ed.head_title.text == "SHIP EDITOR", "and turns to the next one you own")
	for m in ed.marks():
		ed.choose(m[0])
		ed.plan.size = ed.plan.custom_minimum_size
		ed.plan.place()
		var at: Vector2 = ed.plan.mark(m[0])
		ok(Rect2(ed.plan.pic.position, ed.plan.pic.size).has_point(at), "its mark is on the picture (%s)" % m[0])
	var spots: Array = ed.marks().map(func(m): return ed.plan.mark(m[0]))
	ok(range(spots.size()).all(func(i): return ed.plan.mark_at(spots[i]) == ed.marks()[i][0]), "and a click on a mark finds its system")
	ed.choose("mods")
	g.S.owned.engine.append(1)
	ed.choose("engine")
	var fit: Array = ed.box.find_children("*", "Button", true, false).filter(func(b): return b.text == "Fit it")
	ok(fit.size() == 1, "a spare engine you own can be fitted (%d)" % fit.size())
	fit[0].pressed.emit()
	ok(int(g.S.equipment.engine) == 1, "one press fits it")
	g.S.hull_owned.erase(other)

## v0.182 base revamp stage 6: the quarters' expansions south of your
## quarters: galley and garden, lounge and trophies, crew deck and the
## observation deck with its glass floor.
func test_base_quarters():
	var hm = g.home
	g.S.credits = 100000.0
	var want := {"hydro": 8000.0, "trophy": 10000.0, "hire": 12000.0, "obs": 20000.0}
	for k in want:
		ok(hm.cost_of(k) == float(want[k]), "%s costs %d" % [hm.name_of(k), int(want[k])])
	ok(hm.name_of("hydro") == "Galley and garden" and hm.name_of("trophy") == "Lounge and trophies" and hm.name_of("hire") == "Crew deck", "the quarters' rooms have their hub names")
	var cr := float(g.S.credits)
	var ids := []
	for k in ["hydro", "trophy", "hire", "obs"]:
		ids.append(hm.buy(k))
	ok(ids.all(func(i): return int(i) > 0) and float(g.S.credits) == cr - 50000.0, "all four bought at their prices")
	var q: Dictionary = hm.cells_of("quarters")[0]
	ok(ids.all(func(i): return str(hm.cell(int(i)).wing) == "south" and int(hm.cell(int(i)).y) > int(q.y)), "each joins the south wing past your quarters")
	ok(hm.place_lock("obs", 9, 9) != "", "the observation deck is for your home base only")
	var room = enter_home_base()
	var kinds := {}
	for s in room.stations:
		kinds[str(s.kind)] = int(kinds.get(str(s.kind), 0)) + 1
	ok(int(kinds.get("hydro", 0)) == 4 and int(kinds.get("trophy", 0)) == 4 and int(kinds.get("hire", 0)) == 1, "the garden's beds, the lounge's trophies and the crew deck's hire desk")
	ok(room.obs_views.size() == 1, "the observation deck has its glass floor")
	var glass: Rect2 = room.obs_views[0]
	ok(room.floor_at(glass.get_center()) and not room.blocked(glass.get_center(), 6.0), "and you can walk out over it")
	# v0.184 the warm pass: the south wing in wood, the rest in white panels
	ok(room.wood_room(room.first_room("trophy")) and room.wood_room(room.first_room("quarters")) and not room.wood_room(room.first_room("core")) and not room.wood_room(room.first_room("armoury")),
		"the quarters' wing is natural wood, the hub and armoury keep white panels")
	ok(not room.wwalls.is_empty() and room.wwalls.all(func(w): return str(w[0]).begins_with("vx_at_wall_wood")), "with wooden walls round it")
	var deco := {}
	for pr in room.props:
		deco[str(pr[0])] = true
	ok(["vx_at_hearth", "vx_at_bookshelf", "vx_rp_deck_0", "vx_at_telescope", "vx_at_planter"].all(func(k): return deco.has(k)), "a hearth, books, music, a telescope and planters to live with")
	for k in deco:
		ok(ResourceLoader.exists("res://assets/voxel/%s.png" % k) or not str(k).begins_with("vx_at_"), "the %s model is built" % k)
	leave_home_base()

## The fish tanks of eight stations: each its own kinds, everything stays in the
## water, food is eaten, and you can walk up to it.
func test_fish_tank():
	var Tank := preload("res://src/stations/fish_tank.gd")
	var want := ["glass", "flake", "bubble_0", "bubble_1", "bubble_2"]
	var kinds: Array = []
	for key in Tank.TANKS:
		var row: Dictionary = Tank.TANKS[key]
		ok(g.db.systems.any(func(s): return str(s.key) == key), "%s is a place" % key)
		for k in row.fish:
			ok(not k in kinds, "%s live in one station only" % Tank.FISH[k].name)
			kinds.append(k)
			for b in Tank.FISH[k].beat:
				want.append("%s_%d" % [k, b])
		for q in Tank.PLANTING[row.plants]:
			want.append_array(range(5).map(func(i): return "%s_%d" % [q[0], i]) if q[0] in Tank.SWAY else [q[0]])
		want.append_array([row.stand, "back_" + row.back] + ([] if row.piece == "none" else ["c_" + row.piece]))
	ok(kinds.size() == Tank.FISH.size(), "every kind has a home")
	var lost: Array = want.filter(func(n): return not ResourceLoader.exists("res://assets/voxel/vx_ft_%s.png" % n))
	ok(lost.is_empty(), "every fish, plant and piece has its model %s" % str(lost))
	for key in Tank.TANKS:
		var wi: int = g.db.capital_planet(g.db.system_by_key(key))
		g.S.current = wi
		var o := {"wi": wi, "label": "x", "region": g.exchange.FStyle.station_key(g, g.galaxy.system_of(wi))}
		g.exchange._swap(g.exchange.hall_scene(o), o)
		var room = g.exchange.node
		var tk = room.tank
		ok(tk != null, "%s has its fish tank" % key)
		if tk == null:
			g.exchange._unmount()
			continue
		room.player.p = tk.front()
		var starts: Array = [room.lift_front(room.hangar_lift())]
		if room.get("areas") is Array:       # a tube deck: its areas join by train only, so from any platform
			starts.append_array(room.stops.map(func(s): return s.p))
		ok(not room.blocked(room.player.p, 7.0) and starts.any(func(s): return room.crowd.path(0, s, room.player.p).size() > 0), "%s: you can walk up to it" % key)
		room.update_near()
		ok(room.near is Dictionary and room.near.has("tank"), "%s: it is what you use there (%s)" % [key, str(room.near).left(160)])
		room.interact()
		var fed: int = tk.flakes.size()
		var from: Array = tk.fish.map(func(f): return f.p)
		var inside := true
		for i in range(500):
			tk.step(0.05)
			for f in tk.fish:
				inside = inside and absf(f.p.x) <= Tank.HALF.x and absf(f.p.y) <= Tank.HALF.y and f.p.z >= Tank.BED and f.p.z <= Tank.TOP
		ok(inside and range(from.size()).all(func(i): return (from[i] as Vector3).distance_to(tk.fish[i].p) > 0.3), "%s: every fish swims, and none leaves the water" % key)
		ok(fed > 0 and tk.flakes.is_empty(), "%s: the food is gone" % key)
		g.exchange._unmount()
	# at home there is none any more, and a save that has one still loads
	g.home.lay()["tank"] = {"fish": {"koi": 2}, "water": "rose"}
	var base = enter_home_base()
	ok(not base.stations.any(func(q): return str(q.kind) == "tank") and base.stations.any(func(q): return str(q.kind) == "armoury"), "no tank in the armoury")
	leave_home_base()
	g.home.lay().erase("tank")

## The telescope on the observation deck: every other world of your star, and the star.
func test_telescope():
	g.S.credits = 1e6
	g.home.buy("obs")
	var room = enter_home_base()
	var s: Array = room.stations.filter(func(q): return str(q.kind) == "telescope")
	ok(s.size() == 1 and room.floor_at(s[0].p) and not room.blocked(s[0].p, 6.0), "you can walk up to the telescope")
	if s.is_empty():
		leave_home_base()
		return
	room.player.seated = false
	room.player.p = s[0].p
	room.update_near()
	room.interact()
	var m = room.modal
	var sys: Dictionary = g.db.systems[g.db.system_of(g.base.base_wi())]
	ok(m != null and m.has_method("turn") and m.list.size() == int(sys.count), "it opens on the other worlds of your star, and the star")
	ok(m.list.all(func(q): return int(q.pi) != g.base.base_wi() and str(q.name) != ""), "not on the one under you")
	var names := {}
	for k in range(m.list.size()):
		names[m.title.text] = true
		m.turn(1)
		m._process(0.05)
	ok(names.size() == m.list.size() and m.i == 0, "each has its turn, and round again")
	m.turn(-1)
	for k in range(80):
		m._process(0.05)
	ok(m.at.distance_to(m.list[-1].at) < 0.01 and int(m.list[-1].pi) == -1 and not m.globe.visible, "back from the first is the star")
	m.close()
	ok(room.modal == null, "and you step away")
	leave_home_base()

## Each base location has its own walls and pieces, and no hub mirrors
## itself: nothing on its west side has the same piece opposite.
func test_base_looks():
	var Ads := preload("res://src/art/adverts.gd")
	var Look := preload("res://src/stations/base_look.gd")
	var was: int = g.base.st().wi
	var seen := {}
	for o in g.base.OPTIONS:
		var wi: int = g.universe.station_planet(int(o.si))
		var look := Look.key_for(g, wi)
		seen[look] = true
		g.base.st().wi = wi
		g.travel(wi)
		var room = preload("res://src/stations/home_base.gd").new()
		g.add_child(room)
		room.setup(g, {"wi": wi, "home": true})
		ok(room.look == look, "%s is built as the %s" % [str(o.name), look])
		var bw: Array = room.walls.map(func(w): return str(w[0])).filter(func(n): return n.begins_with("vx_bw_") and not n.begins_with("vx_bw_flank"))
		ok(not bw.is_empty() and bw.all(func(n): return ResourceLoader.exists("res://assets/voxel/%s.png" % n)), "its wall pieces are built")
		ok(look == "yard" or bw.all(func(n): return n.begins_with("vx_bw_%s_" % look)), "and all in its own style")
		for pr in room.props:
			var nm := str(pr[0])
			# an advert is put together in play, on a frame that is a file
			ok(room.vox.has_sprite(nm) if Ads.is_ad(nm) else ResourceLoader.exists("res://assets/voxel/%s.png" % nm), "the %s model is built" % nm)
		var hub: Rect2 = Rect2((room.first_room("core").rect as Rect2i))
		var mid: Vector2 = hub.get_center() * float(room.T)
		for q in Look.pieces(look, "core"):
			var p: Vector2 = room.at(room.first_room("core"), float(q[1]), float(q[2]))
			var twin := Vector2(2.0 * mid.x - p.x, p.y)
			ok(not room.props.any(func(pr): return str(pr[0]) == str(q[0]) and (pr[1] as Vector2).distance_to(twin) < room.T), "the hub's %s has no twin opposite" % str(q[0]))
		var sides := {}                      # nor do the rooms either side of it show each other's pieces
		for key in ["armoury", "workshop"]:
			for q in Look.pieces(look, key):
				if str(q[0]).begins_with("vx_bh_") or str(q[0]) == "vx_at_tree":
					ok(not sides.has(str(q[0])), "the armoury and workshop don't share a %s" % str(q[0]))
					sides[str(q[0])] = true
		var tables: Array = room.props.filter(func(pr): return str(pr[0]) in ["vx_at_side", "vx_at_coffee"])
		for pr in room.props:                # no seat stands on its own
			if str(pr[0]).begins_with("vx_at_sofa") or str(pr[0]).begins_with("vx_at_chair"):
				ok(tables.any(func(tb): return (tb[1] as Vector2).distance_to(pr[1]) < room.T * 2.2), "the %s has a table by it" % str(pr[0]))
		for s in room.stations:
			ok(range(16).any(func(k): return not room.blocked(s.p + Vector2.from_angle(TAU * k / 16.0) * 10.0, 6.0) and room.floor_at(s.p + Vector2.from_angle(TAU * k / 16.0) * 10.0)), "you can stand at the %s" % str(s.kind))
		room.free()
	ok(seen.size() == g.base.OPTIONS.size(), "every base location looks different")
	for look in Look.ROOMS:
		for key in Look.ROOMS[look]:
			for q in Look.ROOMS[look][key]:
				ok(ResourceLoader.exists("res://assets/voxel/%s.png" % (str(q) if key == "beds" else str(q[0]))), "the %s %s piece %s is built" % [look, key, str(q)])
	g.base.st().wi = was
	g.travel(g.base.base_wi())

## v0.183 base revamp stage 7: moving the whole base late in a career.
func test_base_relocate():
	var hm = g.home
	g.S.credits = 2000000.0
	g.S.earned = 1000.0
	ok(not hm.can_see_relocate() and hm.relocate_lock(3).begins_with("Earn"), "relocation stays hidden until you've earned 250,000")
	g.S.earned = 300000.0
	ok(hm.can_see_relocate(), "then the planner offers it")
	var opts: Array = hm.relocate_options()
	var pick: Dictionary = {}
	for o in opts:
		if str(o.lock) == "":
			pick = o
			break
	ok(not opts.is_empty() and not pick.is_empty(), "some stations would lease you a berth (%d listed)" % opts.size())
	ok(hm.relocate_lock(hm.base_si()) == "Your base is here", "not where it already is")
	hm.buy("trophy")
	var spend: float = hm.base_spend()
	var fee: float = hm.relocate_fee(int(pick.si))
	ok(is_equal_approx(fee, roundf(hm.RELOCATE_FEE + 0.1 * spend + hm.RELOCATE_JUMP * float(pick.j))), "the fee: 25,000 + 10%% of the base (%d) + 5,000 a jump (%d)" % [int(spend), int(pick.j)])
	var old_wi: int = g.base.base_wi()
	var rooms_n: int = hm.cells().size()
	var cr := float(g.S.credits)
	ok(hm.relocate(int(pick.si)), "the base moves to " + str(pick.name))
	ok(g.base.base_wi() != old_wi and g.db.system_of(g.base.base_wi()) == int(pick.si) and int(g.pilot.st().med_wi) == g.base.base_wi(), "to that system's station, with your med bay")
	ok(hm.cells().size() == rooms_n and is_equal_approx(float(g.S.credits), cr - fee), "every room comes with it, for the fee")
	var back: int = g.db.system_of(old_wi)
	ok(hm.relocate_lock(back).begins_with("The movers"), "and it can't move again straight away")
	var room = enter_home_base()
	ok(room != null and room.hub and int(g.S.current) == g.base.base_wi(), "you dock at your base in its new home")
	for st in room.stations:
		if str(st.kind) == "planner":
			room.near = st
	room.player.seated = false
	room.interact()
	ok(room.modal != null and room.modal.has_method("relocate_rows"), "the planner lists where you could move next")
	room.modal.move_to = back
	room.modal.rebuild()
	room.modal.close()
	room.modal = null
	leave_home_base()

## v0.191 the cargo bay by the hangar, station storage, freight crews.
func test_base_cargo():
	var hm = g.home
	var cb = g.cbay
	g.S.credits = 1000000.0
	var bays: Array = hm.wing_cells("north").filter(func(cc): return str(cc.key) != "cargo")
	var cargo: Array = hm.cells_of("cargo")
	ok(cargo.size() == 1 and str(cargo[0].wing) == "north", "every hub base has one cargo bay in the hangar wing")
	ok(int(cargo[0].x) + hm.cell_size(cargo[0]).x == int(bays[0].x) and int(cargo[0].y) + hm.cell_size(cargo[0]).y == 0, "at the west end of the hangar row")
	ok(hm.links().any(func(l): return int(l.a) == int(cargo[0].id) or int(l.b) == int(cargo[0].id)), "and it opens onto the bays")
	ok(hm.remove_lock(int(cargo[0].id)) == "The cargo bay stays", "it can't be sold")
	# ship <-> base
	var u: int = cb.unit()
	g.S.cargo[0] = 30
	ok(cb.store("base", "ore:0", 30) == 30 and int(g.S.cargo[0]) == 0 and int(cb.items("base")["ore:0"]) == 30, "ore goes from the hold into the bay")
	ok(cb.used("base") == 30 / u and cb.cells("base") == cb.BAY_W * cb.ROWS0, "it takes whole cells of the grid (%d of %d)" % [cb.used("base"), cb.cells("base")])
	ok(cb.take("base", "ore:0", 9) == 9 and int(g.S.cargo[0]) == 9 and int(cb.items("base")["ore:0"]) == 21, "and comes back aboard")
	ok(cb.store_lock("base", "job:3") != "", "contract loads stay aboard")
	ok(cb.store_lock(cb.sta(0), "illicit:spice") != "" and cb.store_lock("base", "illicit:spice") == "", "contraband stores at your base, not at a lawful station")
	ok(cb.store_lock(cb.sta(g.universe.outlaw_si()), "illicit:spice") == "", "or at Gallows Rock")
	# the grid fills
	var room: int = cb.room("base", "ore:1")
	g.S.cargo[1] = room + 50
	ok(cb.store("base", "ore:1", room + 50) == room and int(g.S.cargo[1]) == 50, "a full bay takes no more than its cells hold")
	ok(cb.room("base", "ore:2") == 0, "then there's no room for anything")
	var rows0: int = cb.rows()
	var cr := float(g.S.credits)
	ok(cb.buy_rows() and cb.rows() == rows0 + cb.ROW_STEP and is_equal_approx(float(g.S.credits), cr - float(cb.ROW_PRICE[0])), "more floor: %d more rows for %d CR" % [cb.ROW_STEP, int(cb.ROW_PRICE[0])])
	ok(cb.room("base", "ore:2") == cb.ROW_STEP * cb.BAY_W * u, "and room again")
	g.S.cargo[1] = 0
	# station storage and freight crews
	var here: String = cb.here_station()
	g.S.cargo[3] = 12
	ok(cb.store(here, "ore:3", 12) == 12 and cb.cells(here) == cb.STATION_CELLS, "a station keeps a small storage lot for you")
	var fee: float = cb.fee(here, "base", 12)
	cr = float(g.S.credits)
	cb.st().base.erase("ore:1")
	ok(cb.send(here, "base", "ore:3", 12) and is_equal_approx(float(g.S.credits), cr - fee) and not cb.items(here).has("ore:3"), "a freight crew ships it to your base for %d CR" % int(fee))
	ok(cb.inbound("base").size() == 1 and not cb.items("base").has("ore:3") and cb.used("base") >= 4, "it's on its way, its room kept")
	cb.st().ship[0].eta = cb.now() - 1.0
	ok(int(cb.items("base").get("ore:3", 0)) == 12 and cb.inbound("base").is_empty(), "and lands in the bay when it arrives")
	# auto rules on landing
	g.S.cargo = g.empty_cargo()
	g.S.cargo[5] = 6
	ok(cb.auto_unload() == 0 and int(g.S.cargo[5]) == 6, "no auto rules: the hold stays as it is")
	cb.set_auto("ore", true)
	ok(cb.auto_unload() == 6 and int(g.S.cargo[5]) == 0, "unload ore on landing")
	cb.set_auto("ore", false)
	# the bay on foot
	var rm = enter_home_base()
	ok(rm != null and rm.cargo != null, "the base scene has the cargo bay")
	if rm == null or rm.cargo == null:
		return
	var lay: Dictionary = cb.layout("base")
	ok(rm.cargo.crates.size() == (lay.crates as Array).size() and rm.cargo.crates.all(func(c): return bool(c.shown)), "its crates stand on the grid (%d)" % rm.cargo.crates.size())
	var c0: Dictionary = rm.cargo.crates[0]
	var away: Vector2 = rm.at(rm.first_room("cargo"), 18.6, 15.0)
	rm.player.p = away
	ok(rm.blocked(c0.p, 7.0), "crates block your way")
	rm.player.p = c0.p
	ok(not rm.cargo.blocked(Rect2(c0.p - Vector2(7, 4), Vector2(14, 8)), c0.p), "but never pin you where you stand")
	g.S.cargo[6] = 24
	cb.store("base", "ore:6", 24)
	rm.cargo.step(0.5)
	ok(rm.cargo.busy() and rm.cargo.crates.any(func(c): return not bool(c.shown)), "new crates wait for the drones")
	var crowd := false
	for i in range(200):
		rm.cargo.step(0.1)
		crowd = crowd or rm.cargo.drones.filter(func(d): return bool(d.ramp)).size() > 1
	ok(not crowd, "one drone at a time works the ramp")
	ok(not rm.cargo.busy() and rm.cargo.crates.all(func(c): return bool(c.shown)), "the drones carry them into place")
	rm.player.p = away
	for st in rm.stations:
		if str(st.kind) == "cargo":
			rm.near = st
	rm.player.seated = false
	rm.interact()
	ok(rm.modal != null and rm.modal.get("place") == "base", "the console opens cargo control")
	if rm.modal != null:
		for tb in ["away", "rules", "here"]:
			rm.modal.pick_tab(tb)
		rm.modal.close()
		rm.modal = null
	leave_home_base()

## UI overhaul stage 2: the deck crew's unloading fee, the cargo screen's
## Sell tab (ore anywhere, goods where used, contraband only at a fence).
func test_cargo_sales():
	var cb = g.cbay
	g.S.credits = 100000.0
	var sp: int = g.universe.station_planet(1)
	g.travel(sp)
	var here: String = cb.here_station()
	ok(cb.market_here() and here != "base", "a station has a market and a storage lot")
	ok(cb.unload_fee("base", 500) == 0.0, "your base's robots unload for free")
	ok(cb.unload_fee(here, 10) == cb.UNLOAD_MIN and cb.unload_fee(here, 60) == 60.0 * cb.UNLOAD_UNIT, "public storage: 1 CR a unit, at least 25 CR")
	g.S.cargo = g.empty_cargo()
	g.S.cargo[18] = 10
	g.S.cargo[1] = 30
	g.progress.discover(18, g.S.player)
	g.progress.discover(1, g.S.player)
	var cr := float(g.S.credits)
	ok(cb.store(here, "ore:18", 10) == 10 and is_equal_approx(float(g.S.credits), cr - cb.UNLOAD_MIN), "unloading at a station pays the deck crew")
	cr = float(g.S.credits)
	var n_all: int = cb.store_all_units(here)
	ok(n_all == 30 and cb.store_all(here) == 30 and is_equal_approx(float(g.S.credits), cr - cb.unload_fee(here, 30)), "unload all pays one fee for the lot")
	ok(int(g.S.cargo[1]) == 0 and int(cb.items(here).get("ore:1", 0)) == 30, "and the hold is empty")
	# selling from storage
	ok(cb.sell_lock("ore:18", 10) == "" and cb.sell_price("ore:18") > 0.0, "this market buys gold")
	var offer: float = cb.sell_offer(here, "ore:18")
	cr = float(g.S.credits)
	var got: float = cb.sell(here, "ore:18")
	ok(got > 0.0 and absf(got - offer) <= 1.0 and not cb.items(here).has("ore:18") and int(g.S.cargo[18]) == 0, "a stored lot sells for its offer (%d CR)" % int(got))
	# selling from the hold: the deck crew's fee comes off
	g.S.cargo[18] = 10
	var gross := roundf(cb.sell_price("ore:18") * 10)
	got = cb.sell("hold", "ore:18")
	ok(got > 0.0 and absf(got - (gross - cb.UNLOAD_MIN)) <= 2.0 and int(g.S.cargo[18]) == 0, "selling from the hold pays less the unloading fee")
	ok(cb.sell("hold", "ore:18") == 0.0, "nothing left to sell")
	# goods nobody here uses, contraband away from a fence
	var si: int = g.industry.exchange_si()
	var unused := ""
	for k in g.merchant.ORDER:
		if g.merchant.sell_price(si, k) <= 0.0:
			unused = str(k)
			break
	if unused != "":
		ok(cb.sell_lock("goods:" + unused, 5) != "", "a station doesn't buy goods it doesn't use")
	if not cb.fence_here():
		var f: Dictionary = cb.nearest_fence()
		ok(cb.sell_lock("illicit:spice", 3).begins_with("Fence only") == not f.is_empty(), "contraband only sells at a fence, and the screen names the nearest")
	ok(cb.is_fence(g.universe.outlaw_si()), "Gallows Rock fences")
	# the screen builds on every tab
	var pnl = load("res://src/stations/cargo_panel.gd").new(g, null, here, "sell")
	g.add_child(pnl)
	ok(pnl.kiosk_tabs().any(func(t): return str(t[0]) == "sell"), "a station's cargo screen has a Sell tab")
	pnl.sel_side = "here"
	pnl.sel_id = "ore:1"
	for tb in ["here", "away", "sell"]:
		pnl.pick_tab(tb)
	ok(pnl.box.get_child_count() > 2, "the cargo screen lists what you have")
	pnl.queue_free()
	var base_p = load("res://src/stations/cargo_panel.gd").new(g, null, "base")
	ok(not base_p.kiosk_tabs().any(func(t): return str(t[0]) == "sell"), "your base's bay has no Sell tab")
	base_p.free()
	cb.st().sta.erase(here)
	g.travel(0)

## The base from space is built from the rooms inside it: same squares, it
## grows as you buy, a landing door over your own ship, buildings in the yard.
func test_base_outside():
	var bh_vox = load("res://src/art/voxel.gd").new(null)
	var hm = g.home
	var bh = g.base_hull
	g.travel(g.base.base_wi())
	g.S.credits = 1.0e7
	var w: Dictionary = g.S.worlds[g.base.base_wi()]
	var pl: Dictionary = bh.plan()
	var start: int = pl.sq.size()
	ok(pl.rooms.size() == hm.cells().size() and start == hm.occupancy().size(), "a roof for every room, square for square (%d)" % start)
	ok(start <= 18 and pl.box.size.x < 800.0 and pl.box.size.y < 500.0, "a new base is small (%s)" % pl.box.size)
	hm.buy("hydro")
	hm.buy("storage")
	ok(bh.plan().sq.size() > start, "buying rooms makes it bigger")
	var keep: Array = (g.S.hull_owned as Array).duplicate()
	var flown := int(g.S.hull_id)
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).cls) in ["L", "XL"] and g.S.hull_owned.size() < 4:
			g.S.hull_owned.append(i)
	for hi in g.S.hull_owned.duplicate():
		g.S.hull_id = hi
		var pt: Dictionary = g.exchange.ports(g.base.base_wi()).back()
		var bay: Dictionary = hm.cell(hm.bay_of(hi))
		var s: Vector2i = hm.cell_size(bay)
		var r := Rect2((Vector2(int(bay.x), int(bay.y)) - Vector2(0.5, 0.5)) * bh.CELL, Vector2(s) * bh.CELL)
		ok(str(pt.kind) == "base" and r.has_point(pt.door) and float(pt.r) < r.size.x, "you land through the roof of your own bay (%s)" % str(bay.key))
		ok((pt.door as Vector2).length() > bh.CORE_R + g.ship.SHIP_R, "...clear of the solid tower")
		var half: Vector2 = pt.half
		var leaf: Vector2 = bh_vox.size_of(bh.model("door_%s0" % str(bay.key).trim_prefix("hangar_")))
		ok(half.y > half.x and Rect2(bh.door().at - half, half * 2.0).intersection(r).size.is_equal_approx(half * 2.0), "...its door is a rectangle inside its roof (%s)" % half)
		ok((leaf - half * 2.0).abs().x < 8.0 and (leaf - half * 2.0).abs().y < 8.0, "...the size its model is drawn (%s)" % leaf)
	g.S.hull_id = flown
	# the works yard: buildings and the crusher join the body, clear of the rooms
	var had: Array = w.structures
	w.structures = []
	for k in ["dronefab", "factory", "tradeport", "shipyard", "depot"]:
		var d: Dictionary = g.db.struct_by_key[k]
		w.structures.append({"key": k, "p": g.industry.place(w, d, g.base.base_wi()), "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0})
	var placed: Array = w.structures.map(func(b): return b.p)
	pl = bh.plan()
	ok(placed == w.structures.map(func(b): return b.p), "new buildings go straight to their plots")
	w.structures[0].p = Vector2(300, 0)
	pl = bh.plan()
	ok(w.structures[0].p == placed[0], "a building an older save left on the old ring moves to the yard")
	for b in w.structures:
		if b.key != "depot":
			ok(bh.ground(b.p) == 0.0, "the %s stands on the yard, not on a room" % b.key)
	ok(bh.ground(g.industry.crusher_pos(Vector2.ZERO)) == 0.0, "so does the crusher")
	ok(bh.ground(Vector2(3000, 0)) < 0.0 and bh.ground(Vector2(0, -60)) > 0.0, "it knows what is under your ship")
	# one body: every half square can be reached from the hub
	var seen := {Vector2i.ZERO: true}
	var todo: Array = [Vector2i.ZERO]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d in bh.DIRS:
			if pl.on.has(c + d) and not seen.has(c + d):
				seen[c + d] = true
				todo.append(c + d)
	ok(seen.size() == pl.on.size(), "one solid body, no loose parts")
	bh_vox.free()
	w.structures = had
	g.S.hull_owned = keep
	hm.sync_bays()

## #71, v0.175: buying and selling rooms in a hub base's wings, themes.
func test_base_custom():
	var hm = g.home
	g.S.credits = 1000000.0
	ok(hm.place_lock("core", 0, 2) != "" and hm.buy_lock("ops") != "", "the hub and its holo table come built in")
	ok(hm.buy_lock("armoury") == "You already have one", "one armoury")
	ok(hm.buy_lock("reactor") != "" and hm.buy_lock("corridor") != "", "no reactors or corridors in a hub base")
	ok(hm.buy_lock("range") == "You already have one", "the firing range comes with the base")
	var c: Dictionary = hm.cells_of("range")[0]
	var rg := int(c.id)
	var arm: Dictionary = hm.cells_of("armoury")[0]
	var com: Dictionary = hm.cells_of("common")[0]
	ok(str(c.wing) == "west" and int(c.x) == int(com.x) and int(c.y) == int(com.y) + 1, "it goes below the common room")
	ok(hm.links().filter(func(l): return (int(l.a) == rg or int(l.b) == rg)).map(func(l): return int(l.a)) == [int(com.id)], "and opens into it through one door")
	var st1: int = hm.buy("storage")
	var st2: int = hm.buy("storage")
	ok(hm.cell(st2).x > hm.cell(st1).x and int(hm.cell(st1).y) == 1 and hm.links().any(func(l): return int(l.b) == st1 and str(hm.cell(int(l.a)).key) == "workshop"), "racks line up below the workshop, with a way down to them")
	hm.buy("storage")
	ok(hm.buy_lock("storage").contains("3"), "the workshop wing holds three racks")
	ok(hm.item_cap() == hm.HUB_RACKS + 3 * hm.ITEMS_PER_STORAGE, "each rack adds storage")
	var gy: int = hm.buy("hydro")
	ok(str(hm.cell(gy).wing) == "south" and int(hm.cell(gy).y) > int(hm.cells_of("quarters")[0].y), "the garden goes south of your quarters")
	ok(hm.buy_lock("hangar_s") != "", "bays aren't bought in the planner: each ship brings its own")
	# v0.177 the gallery: a bay per ship, in your order, the row centred on the hub
	var was_owned: Array = (g.S.hull_owned as Array).duplicate()
	var keys := []
	for i in range(g.db.data.HULLS.size()):
		keys.append(str(g.db.hull(i).key))
	var nomad: int = keys.find("nomad")
	var forge: int = keys.find("forge")
	g.S.hull_owned = [int(g.S.hull_id), nomad, forge]
	var row: Array = hm.wing_cells("north").filter(func(cc): return str(cc.key) != "cargo")
	ok(row.size() == 3 and row.all(func(cc): return int(cc.y) + hm.cell_size(cc).y == 0), "three ships, three bays along the hub's north side")
	ok(row.all(func(cc): return hm.cell_size(cc).y > hm.cell_size(cc).x), "each bay is deep: its ship stands nose north")
	ok(hm.cell(hm.bay_of(forge)).key == "hangar_l" and hm.cell(hm.bay_of(nomad)).key == "hangar_m", "each bay is sized to its ship")
	var lo: int = int(row[0].x)
	var hi_x: int = int(row[row.size() - 1].x) + hm.cell_size(row[row.size() - 1]).x
	var over: Dictionary = row.filter(func(cc): return int(cc.x) == 0)[0]
	var hold: Dictionary = hm.cells_of("cargo")[0]
	ok(lo == -3 and hi_x == 5 and int(over.y) + hm.cell_size(over).y == 0 and int(hold.x) == -2, "the row stays balanced round the hub's bay and the cargo bay")
	ok(hm.gallery() == [int(g.S.hull_id), nomad, forge], "in the order you got them")
	ok(hm.move_ship(forge, -1) and hm.gallery() == [int(g.S.hull_id), forge, nomad], "the terminal moves a ship along the row")
	ok(int(hm.cell(hm.bay_of(forge)).x) < int(hm.cell(hm.bay_of(nomad)).x), "and its bay moves with it")
	ok(not hm.move_ship(int(g.S.hull_id), -1), "not past the end")
	ok(hm.hide_lock(int(g.S.hull_id)) != "", "the ship you fly can't be hidden")
	ok(hm.hide_ship(nomad) and hm.bay_of(nomad) < 0 and hm.hidden_ships() == [nomad] and hm.wing_cells("north").size() == 3, "hiding a ship lowers it into the vault and closes the row")
	ok(hm.show_ship(nomad) and hm.bay_of(nomad) >= 0, "and it comes back up")
	ok(hm.take_new().has(forge) and hm.take_new().is_empty(), "new ships queue their bay's build once")
	ok(hm.bay_fee(nomad) == 0.0 and hm.bay_fee(keys.find("dreadminer")) == hm.BAY_FEE.L, "you pay for a bay only when you buy a ship")
	g.S.hull_owned = was_owned
	# every two rooms that touch have a way through; the range only from behind its firing line
	ok(shut_pairs(hm).all(func(p): return "range" in p or "museum" in p), "rooms that touch open into each other %s" % str(shut_pairs(hm)))
	ok(hm.links().any(func(l): return str(hm.cell(int(l.a)).key) == "cargo" and int(l.b) == int(arm.id)) and hm.links().any(func(l): return int(l.a) == int(arm.id) and int(l.b) == int(com.id)), "the armoury opens onto the cargo bay and the common room")
	ok(hm.remove_lock(int(com.id)) != "", "the common room stays")
	ok(hm.remove_lock(rg) != "", "and so does the free firing range")
	# one solid block: every room touches the rest, none stand on each other
	var occ: Dictionary = hm.occupancy()
	var area := 0
	for cc in hm.cells():
		area += hm.cell_size(cc).x * hm.cell_size(cc).y
	ok(occ.size() == area, "no two rooms share a square")
	# selling
	ok(hm.remove_lock(hm.cells_of("core")[0].id) != "", "the hub can't be sold")
	ok(hm.remove_lock(int(arm.id)) != "", "nor a wing's first room")
	var cr := float(g.S.credits)
	ok(hm.remove(gy) and is_equal_approx(float(g.S.credits), cr + hm.cost_of("hydro") * hm.SELL_BACK), "selling refunds half")
	ok(hm.remove(st1) and int(hm.cell(st2).x) == 2, "the wing closes up behind a sold room")
	# themes
	cr = float(g.S.credits)
	ok(hm.set_theme("ember") and str(hm.st().theme) == "ember" and float(g.S.credits) == cr - hm.THEME_PRICE, "repainting the base costs %d" % int(hm.THEME_PRICE))
	ok(not hm.set_theme("plaid") and not hm.set_theme("ember"), "only real themes, and not the one you have")
	var pal: ImageTexture = preload("res://src/stations/home_base.gd").themed_palette(Color("#a86a48"), 0.7)
	ok(pal.get_width() == 256, "themes tint the palette the walls and floors use")
	var wpal: ImageTexture = preload("res://src/stations/home_base.gd").themed_palette(Color("#f2f6f9"), 0.7, 0.75)
	ok(wpal.get_image().get_pixel(10, 0).get_luminance() > 0.5, "the atelier theme lifts the plating to white panels")
	# persistence
	var path := "user://test_base_custom.save"
	var n: int = hm.cells().size()
	g.saver.save(path)
	g.S = g.new_state(true)
	g.saver.load_game(path)
	ok(hm.cells().size() == n and str(hm.st().theme) == "ember" and hm.is_hub(), "the base and its theme survive a save")
	for e in ["", ".bak1", ".bak2"]:
		if FileAccess.file_exists(path + e):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + e))
	# the planner builds in place
	var room = enter_home_base()
	room.open_modal(preload("res://src/stations/base_panels.gd").Planner.new(g, room))
	var pl = room.modal
	var before: int = hm.cells().size()
	ok(pl.buy_room("trophy") and hm.cells().size() == before + 1 and pl.dirty, "the planner builds a room in its wing")
	pl.close()
	room.relayout()
	var nr = g.exchange.node
	ok(nr != null and nr.has_method("room_at") and nr.rooms.size() == before + 1, "the base rebuilds round the new module")
	leave_home_base()

## Pairs of touching rooms with no way through, by their keys.
func shut_pairs(hm) -> Array:
	var open := {}
	for l in hm.links():
		open[Vector2i(mini(l.a, l.b), maxi(l.a, l.b))] = true
	var occ: Dictionary = hm.occupancy()
	var out := {}
	for q in occ:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			if occ.has(q + d) and int(occ[q + d]) != int(occ[q]):
				var pr := Vector2i(mini(occ[q], occ[q + d]), maxi(occ[q], occ[q + d]))
				if not open.has(pr):
					out[pr] = [str(hm.cell(pr.x).key), str(hm.cell(pr.y).key)]
	return out.values()

## Every doorway of a hub base can be walked straight through, whatever stands
## in the rooms either side and in whichever order you bought them, in every
## shape a base takes (home.gd SHAPES).
func test_base_doorways():
	var hm = g.home
	g.S.hull_id = 0
	var south := ["hydro", "trophy", "hire", "obs"]
	for turn in range(7):
		var look: String = ["yard", "yard", "yard", "yard", "ice", "forge", "den"][turn]
		base_to(look)
		var museum := turn > 3
		g.S.hull_owned = [[0], [0, 3, 4], [3, 0, 14], [0, 1, 2, 3]][turn % 4]
		hm.dev_full()
		if museum:
			hm.lay().cells.append({"id": 800, "key": "museum", "wing": "south", "x": 0, "y": 0, "step": turn - 3 if turn != 5 else 0})      # as bought, and with some of its expansions
		hm.lay().hall = museum and turn != 5
		for k in south:
			hm.lay().cells = hm.cells().filter(func(c): return str(c.key) != k)
		if turn % 2 == 1:
			hm.lay().cells = hm.cells().filter(func(c): return str(c.key) != "paint")      # the refinery next to the workshop
		var id := 900
		for k in south.slice(turn % 4) + south.slice(0, turn % 4) + ["storage", "storage"] + (["paint"] if turn % 2 == 1 else []):
			hm.lay().cells.append({"id": id, "key": k, "wing": str(hm.WING_OF[k]), "x": 0, "y": 0})
			id += 1
		hm.relayout(hm.lay())
		ok(shut_pairs(hm).all(func(p): return "range" in p or "museum" in p), "rooms that touch open into each other (%s %d) %s" % [look, turn, str(shut_pairs(hm))])
		var room = enter_home_base()
		room.player.seated = false
		var bad := []
		for l in hm.links():
			var q: Vector2i = l.q
			var ew := (l.d as Vector2i).x == 1
			var c := Vector2((q.x + 1) * room.CW, q.y * room.CH + room.CH / 2) if ew else Vector2(q.x * room.CW + room.CW / 2, (q.y + 1) * room.CH)
			var side := Vector2(0, 1) if ew else Vector2(1, 0)
			var free := false
			for o in range(-6, 7):
				var clear := true
				for k in range(-10, 11):
					clear = clear and not room.blocked((c + side * o * 0.25 + Vector2(l.d) * k * 0.25) * room.T, 7.0)
				free = free or clear
			if not free:
				bad.append("%s-%s" % [room.room_by_id[int(l.a)].key, room.room_by_id[int(l.b)].key])
		ok(bad.is_empty(), "nothing stands in a doorway (%s %d) %s" % [look, turn, str(bad)])
		leave_home_base()
	hm.lay().hall = false
	base_to("yard")

## Move the home base, free of charge, to the location with this look.
func base_to(look: String):
	var Look := preload("res://src/stations/base_look.gd")
	g.base.st().wi = g.universe.station_planet(int(Look.BY_SYSTEM.find_key(look)))
	g.S.current = g.base.base_wi()
	ok(str(g.home.st().shape) == look, "a base there takes the %s shape" % look)

## The looks of the other locations are styles you buy at the planner. One you
## own is free to go back to, and a bought one moves with the base.
func test_base_styles():
	var hm = g.home
	var room = enter_home_base()
	ok(room.look == "yard" and str(hm.st().shape) == "yard" and g.base_hull.kit() == "yard", "a new base is in Kepler's style")
	g.S.credits = 100.0
	ok(not hm.set_style("ice") and str(hm.st().shape) == "yard" and float(g.S.credits) == 100.0, "a style has to be paid for")
	g.S.credits = 100000.0
	var rooms: int = hm.cells().size()
	for st in room.stations:
		if str(st.kind) == "planner":
			room.near = st
	room.player.seated = false
	room.interact()
	var card := func(k: String) -> Button: return room.modal.box.find_children("*", "Button", true, false).filter(func(b): return str(b.get_meta("style", "")) == k)[0]
	ok(card.call("yard").disabled and not card.call("den").disabled, "the planner sells the styles you don't have")
	card.call("ice").pressed.emit()
	ok(str(hm.st().shape) == "ice" and is_equal_approx(float(g.S.credits), 100000.0 - hm.STYLE_PRICE), "buying one puts the base in it")
	room.modal.close()
	leave_home_base()
	room = enter_home_base()
	ok(room.look == "ice" and g.base_hull.kit() == "frost" and hm.cells().size() == rooms, "inside and from space, with every room you had")
	leave_home_base()
	ok(hm.set_style("yard") and hm.set_style("ice") and is_equal_approx(float(g.S.credits), 100000.0 - hm.STYLE_PRICE), "changing between styles you own is free")
	g.base.st().wi = g.universe.station_planet(1)
	ok(str(hm.st().shape) == "ice" and hm.owns_style("forge") and not hm.owns_style("den"), "a style you chose moves with the base, and the place's own comes free")
	ok(hm.set_style("forge"), "the base can go with the place again")
	g.base.st().wi = g.universe.station_planet(20)
	ok(str(hm.st().shape) == "den", "and then takes the look of wherever it moves")
	var old := {"base": {"wi": 0, "home": hm.st().duplicate(true)}}
	for k in ["style", "styles", "local"]:
		old.base.home.erase(k)
	var h: Dictionary = hm.ensure(old.base)
	ok(str(h.style) == "" and str(h.shape) == "den", "a base from before styles keeps the look it has")
	g.base.st().wi = 0
	hm.st()
	g.travel(0)

## Away from Kepler the rooms stand in another shape: whatever you buy first,
## each can be walked to from the hub, none stand on each other, and from
## space the works yard keeps clear of them.
func test_base_shapes():
	var hm = g.home
	var plans := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var start: Array = hm.st().cells.duplicate(true)
	for look in ["yard", "ice", "forge", "den"]:
		var lost := 0
		var piled := 0
		for turn in range(6):
			hm.st().cells = start.duplicate(true)
			hm.st().hall = false
			base_to(look)
			var buy: Array = ["paint", "storage", "storage", "storage", "ore", "hydro", "trophy", "hire", "obs", "museum"]
			for i in range(buy.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var k = buy[i]
				buy[i] = buy[j]
				buy[j] = k
			var id := 900
			for k in [""] + buy:
				if k != "":
					hm.st().cells.append({"id": id, "key": k, "wing": str(hm.WING_OF[k]), "x": 0, "y": 0})
					if k == "museum":
						hm.st().cells[-1].step = turn % 4
						hm.st().hall = turn % 4 > 0
					id += 1
				hm.relayout(hm.st())
				var area := 0
				for c in hm.cells():
					area += hm.cell_size(c).x * hm.cell_size(c).y
				piled += int(area != hm.occupancy().size())
				var seen := {int(hm.cells_of("core")[0].id): true}
				var links: Array = hm.links()
				var more := true
				while more:
					more = false
					for l in links:
						if seen.has(int(l.a)) != seen.has(int(l.b)):
							seen[int(l.a)] = true
							seen[int(l.b)] = true
							more = true
				lost += int(seen.size() != hm.cells().size())
		ok(lost == 0 and piled == 0, "%s: every room can be walked to and none stand on each other (%d, %d)" % [look, lost, piled])
		var sq := {}
		for c in hm.cells():
			if str(c.get("wing", "")) != "north":
				sq["%s%d,%d" % [c.key, c.x, c.y]] = true
		ok(not plans.values().has(sq), "%s: a plan of its own" % look)
		plans[look] = sq
		# from space
		var w: Dictionary = g.S.worlds[g.base.base_wi()]
		var had: Array = w.structures
		w.structures = []
		for k in ["dronefab", "factory", "tradeport", "shipyard", "depot"]:
			w.structures.append({"key": k, "p": Vector2.ZERO, "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": 0.0})
		var pl: Dictionary = g.base_hull.plan()
		var clear := true
		for q in pl.sq:
			var r := Rect2((Vector2(q) - Vector2(0.5, 0.5)) * g.base_hull.CELL, g.base_hull.CELL)
			for p in pl.plots:
				clear = clear and not r.grow(20.0).has_point(p)
			clear = clear and not r.has_point(g.base_hull.crusher())
		ok(clear, "%s: the works yard and the crusher stand clear of the rooms" % look)
		w.structures = had
	# what stands in a room goes with it, and moving back brings the old plan back
	base_to("ice")
	ok(str(hm.st().shape) == "ice" and hm.cells_of("quarters")[0].y == 2, "the quarters stand down the tower on the ice")
	base_to("yard")
	ok(hm.cells_of("quarters")[0].y == 1 and hm.cells_of("quarters")[0].x == 0, "and beside the common room at Kepler")
	hm.st().cells = start
	hm.st().hall = false

## #94: the mission board from anywhere.
func test_wristlink():
	var wl = g.wristlink
	ok(wl != null and InputMap.has_action("wristlink"), "the Wristlink has its own key")
	var tab := false
	for e in InputMap.action_get_events("wristlink"):
		if e is InputEventKey and e.physical_keycode == KEY_TAB:
			tab = true
	ok(tab, "Tab opens it")
	# deep space, far from any station
	g.S.player = Vector2(9000, -7000)
	ok(not g.fuel.at_station() and not wl.on_foot(), "out in deep space")
	ok(wl.open("legal") and wl.is_open() and g.ui.tab == "c_onfoot", "the ship console opens the on-foot contracts")
	ok(g.ui.body.get_child_count() > 1, "it lists the contracts")
	var offers: Array = g.ground.offers("legal")
	if not offers.is_empty():
		offers[0].tier = 1      # offers can roll a tier above yours (locked)
	ok(not offers.is_empty() and g.ground.accept(str(offers[0].id)), "and you can take one from deep space")
	g.ground.st().done = maxi(3, int(g.ground.st().done))
	wl.open("illegal")
	ok(g.ui.tab == "c_backroom" and g.ui.body.get_child_count() > 1, "the Black Market tab")
	wl.open("inventory")
	ok(g.ui.tab == "inventory" and g.ui.body.get_child_count() > 0, "the inventory tab")
	wl.toggle()
	ok(not wl.is_open(), "Tab again closes it")
	g.ground.abandon()
	# on foot it's on your wrist, on a layer above the scene
	var room = enter_home_base()
	ok(wl.on_foot(), "inside your base you're on foot")
	ok(wl.open("legal") and g.ui.win.is_visible_in_tree() and g.ui.body.get_child_count() > 1, "the Wristlink opens on foot too")
	wl.open_map()
	ok(g.ui.win.is_visible_in_tree() and g.ui.tab == "area", "M opens the area map (your base's floor plan) on foot")
	wl.close()
	leave_home_base()

## Decor (#90, #97): buy at GREEN THUMB, place, rotate, move and remove in
## your ship, placed_in() for base rooms, saves, and the Decorate mode.
func test_decor():
	var d = g.decor
	ok(g.S.has("decor") and d.inventory().is_empty() and (d.st().placed as Array).is_empty(), "new games have an empty decor store")
	var old := {"credits": 1.0}
	g.stores.migrate(old, 9)
	ok(old.has("decor") and (old.decor.placed as Array).is_empty(), "older saves gain an empty decor section")
	var lo := 1e9
	var hi := 0.0
	for k in d.CATALOGUE:
		if str(d.CATALOGUE[k].cat) == "find" or d.CATALOGUE[k].get("prize", false):      # from inside big rocks, or a festival's thanks: never sold
			ok(d.buy_lock(k) != "", "%s cannot be bought" % k)
		else:
			lo = minf(lo, d.price(k))
			hi = maxf(hi, d.price(k))
		ok(ResourceLoader.exists("res://assets/voxel/" + str(d.CATALOGUE[k].model) + ".png"), "decor model %s exists" % k)
	ok(d.CATALOGUE.size() >= 30 and lo >= 200.0 and hi <= 15000.0, "%d decor pieces priced 200 to 15,000 CR" % d.CATALOGUE.size())
	ok(d.keys_in("plant").size() >= 12, "at least a dozen plants")
	# the shop
	var Items = load("res://src/stations/shop_items.gd")
	var items = Items.new(g)
	var zi: int = Items.zone_index("decor")
	ok(zi >= 0 and str(Items.ZONES[zi].front) == "garden", "GREEN THUMB, the Decor & Plants shop, is on the high street")
	var stock: Array = items.stock("decor")
	ok(stock.size() >= 4 and str(stock[0].kind) == "decor_cat", "it shows the catalogue stand and featured pieces")
	g.S.credits = 100000.0
	g.S.standing["concord"] = 0.0    # Neutral: list prices at a Concord station
	ok(items.buy({"kind": "decor", "key": "fern"}) and is_equal_approx(float(g.S.credits), 100000.0 - 450.0) and d.owned("fern") == 1, "buying a fern at the shop charges 450 and adds it to your decor")
	ok(d.buy("sofa") and d.buy("rug") and d.buy("poster_belt") and d.buy("fern"), "more decor bought")
	ok(str(items.info({"kind": "decor", "key": "fern"}).desc).contains("own 2"), "the shop shows how many you own")
	g.S.credits = 100.0
	ok(not d.buy("tree_big") and d.owned("tree_big") == 0 and float(g.S.credits) == 100.0, "decor costs credits")
	g.S.credits = 100000.0
	# placing
	var sp: String = d.ship_space("kestrel")
	var f1: int = d.place("fern", sp, 0, 5, 0)
	ok(f1 >= 0 and d.owned("fern") == 1, "placing takes a piece from your inventory")
	ok(d.place("fern", sp, 0, 5, 0) < 0 and d.owned("fern") == 1, "two pieces can't share a tile")
	var s1: int = d.place("sofa", sp, -1, 5, 0)
	ok(s1 < 0, "a two-tile sofa can't overlap the fern")
	s1 = d.place("sofa", sp, 1, 6, 0)
	ok(s1 >= 0 and d.tiles("sofa", 1, 6, 0) == [Vector2i(1, 6), Vector2i(2, 6)], "the sofa covers two tiles")
	var r1: int = d.place("rug", sp, 0, 5, 0)
	ok(r1 >= 0, "a rug lies under furniture (its own layer)")
	var p1: int = d.place("poster_belt", sp, 0, 5, 2)
	ok(p1 >= 0 and int(d.entry(p1).rot) == 0, "wall pieces hang on the same tile and never turn")
	ok(int(d.at(sp, 0, 5).id) == p1 and int(d.at(sp, 0, 5, "main").id) == f1, "at() finds the top piece or one layer's")
	# rotating
	ok(d.rotate(s1) and int(d.entry(s1).rot) == 1 and d.footprint("sofa", 1) == Vector2i(1, 2), "the sofa turns a quarter: now one wide, two deep")
	ok(int(d.at(sp, 1, 7, "main").id) == s1 and d.at(sp, 2, 6, "main").is_empty(), "its tiles follow the turn")
	ok(not d.rotate(p1), "posters don't turn")
	var blocker := func(tl: Vector2i, _ly: String) -> bool: return tl.x < 3
	ok(not d.move(s1, 3, 6, 1, blocker) and int(d.entry(s1).x) == 1, "a room can refuse tiles (moving off the deck fails)")
	ok(d.move(s1, 2, 6, 1, blocker) and int(d.entry(s1).x) == 2, "moving within the room works")
	# placed_in
	var here: Array = d.placed_in(sp)
	ok(here.size() == 4 and d.placed_in(d.base_space("hab1")).is_empty(), "placed_in() lists a space's decor only")
	here[0].x = 99
	ok(int(d.entry(int(here[0].id)).x) != 99, "placed_in() returns copies")
	ok(d.place("fern", d.base_space("hab1"), 2, 2, 3) >= 0 and d.placed_in("base:hab1").size() == 1, "base rooms take decor too")
	# removing
	ok(d.remove(f1) and d.owned("fern") == 1 and d.entry(f1).is_empty(), "removing puts the piece back in your inventory")
	ok(not d.remove(f1), "it can't be removed twice")
	ok(d.total("fern") == 2 and d.total("sofa") == 1, "total() counts placed and unplaced")
	# save round trip
	var path := "user://test_decor.save"
	ok(g.saver.save(path), "decor saves")
	var back: Dictionary = g.saver.read(path)
	ok(back.has("decor") and int(back.decor.inv.get("fern", 0)) == 1 and (back.decor.placed as Array).size() == 4, "decor reads back from the save")
	var bs: Dictionary = {}
	for e in back.decor.placed:
		if int(e.id) == s1:
			bs = e
	ok(not bs.is_empty() and int(bs.rot) == 1 and int(bs.x) == 2 and str(bs.space) == sp, "placed pieces keep their space, tile and turn")
	# the Decorate mode in your hangar
	d.st().placed = []
	d.st().inv = {}
	g.travel(0)
	var ex = g.exchange
	if ex.dock():
		var hg = ex.node
		var dm = hg.decor_ui
		ok(dm != null, "the hangar has the Decorate mode")
		if dm != null and hg.ship != null:
			hg.player.seated = false
			hg.player.p = hg.ship.tile(float(hg.ship.cc), float(hg.ship.deck) - 1.5)
			ok(dm.can_decorate(), "walking aboard offers Decorate")
			d.grant("fern")
			d.grant("rug")
			dm.enter()
			ok(dm.active, "Decorate mode opens")
			var spot := Vector2i(-1, -1)
			for r in range(int(hg.ship.deck)):
				for c in range(int(hg.ship.cols)):
					if spot.x < 0 and dm.ok_tile(Vector2i(c, r), "main"):
						spot = Vector2i(c, r)
			ok(spot.x >= 0, "the ship has a free side tile for decor")
			ok(not dm.ok_tile(Vector2i(int(hg.ship.cc), spot.y), "main"), "the centre aisle stays clear")
			dm.pick("fern")
			dm.hover = spot
			dm.click()
			var placed: Array = d.placed_in(dm.space())
			ok(placed.size() == 1 and int(placed[0].x) == spot.x and int(placed[0].y) == spot.y and dm.sel_key == "", "clicking a tile places the fern there")
			var c: Vector2 = hg.ship.tile(spot.x + 0.5, spot.y + 0.5)
			ok(hg.blocked(c, 6.0), "placed furniture blocks walking")
			dm.hover = spot
			dm.click()
			ok(dm.carry == int(placed[0].id), "clicking a placed piece picks it up")
			dm.turn()
			dm.take_back()
			ok(d.placed_in(dm.space()).is_empty() and d.owned("fern") == 1 and not hg.blocked(c, 6.0), "X takes it back into your inventory")
			dm.leave()
			ok(not dm.active, "Done leaves the mode")
		if ex.to_concourse():
			var room = ex.node
			ok(room.displays.filter(func(dd): return str(dd.item.kind) == "decor_cat").size() == 1, "GREEN THUMB has its catalogue stand")
			var n_green := 0
			for fl in room.props:
				for pr in fl:
					if str(pr[0]).begins_with("vx_decor_"):
						n_green += 1
			ok(n_green >= 8, "the high street has new plants and seating (%d)" % n_green)
			var cats: Array = room.displays.filter(func(dd): return str(dd.item.kind) == "decor_cat")
			if not cats.is_empty():
				room.near = cats[0]
				room.interact()
				ok(room.modal != null, "the catalogue stand opens the full catalogue")
				if room.modal != null:
					var cr0 := float(g.S.credits)
					room.modal.buy("cactus")
					ok(d.owned("cactus") == 1 and is_equal_approx(float(g.S.credits), cr0 - 600.0), "buying from the catalogue adds to your decor")
					room.modal.close()
		ex.undock()
		if ex.in_hangar():
			ex.node.start_launch()
			ex.launch_done()
	d.st().placed = []
	d.st().inv = {}

## The web build comes without the score and fetches it (core/music_files.gd):
## a piece that isn't here yet starts late, and the beds play until then.
func test_score_late():
	var sc = g.audio.score
	var f = sc.files
	ok(not f.away, "here the music is in the game")
	var all: Array = sc.all_files()
	for n in all:
		if not FileAccess.file_exists(sc.DIR + n + ".ogg.import"):
			ok(false, "file: %s" % n)
	for n in DirAccess.get_files_at(sc.DIR):
		if n.ends_with(".ogg.import") and not n.trim_suffix(".ogg.import") in all:
			ok(false, "%s would never be fetched" % n)
	var had: Dictionary = sc.players
	var said: Dictionary = sc.calls
	sc.reset()
	sc.players = {}
	sc.calls = {}
	f.away = true
	f.queue = all.duplicate()
	sc.stage("breakaway", 0, 10.0)
	for i in range(20):
		sc.step(0.1)
	ok(sc.players.is_empty() and sc.lead() == 0.0 and f.queue[0] == "breakaway", "a scene's music that hasn't come is asked for first, and nothing else goes quiet for it")
	f.arrived("breakaway", FileAccess.get_file_as_bytes(sc.DIR + "breakaway.ogg"))
	sc.step(0.1)
	ok(sc.players.has("breakaway") and float(sc.mix.breakaway) > 0.0, "it starts when it comes")
	ok(is_equal_approx(sc.stage_at, 12.0), "and where it should be by then (%.1f s)" % sc.stage_at)
	sc.reset()
	sc.last_call = ""
	sc.sting("done")
	ok(sc.late == "done" and sc.last_call != "done", "a call waits for its file")
	f.arrived("sting_done", FileAccess.get_file_as_bytes(sc.DIR + "sting_done.ogg"))
	sc.step(0.1)
	ok(sc.last_call == "done" and sc.late == "", "and sounds when it comes")
	sc.sting("lost")
	for i in range(40):
		sc.step(0.1)
	ok(sc.late == "", "too late for it: it is dropped")
	sc.reset()
	for k in sc.players:
		sc.players[k].queue_free()
	sc.players = had
	sc.calls = said
	sc.last_call = ""
	f.away = false
	f.queue = []
	f.bytes = {}
	f.streams = {}

## The clans' themes (core/score.gd): locked loops, whose theme plays, how it
## swells with a fight and rests in peace, and the calls over it.
func test_score():
	var au = g.audio
	var sc = au.score
	var size := 0
	for k in sc.THEMES:
		var st: AudioStreamSynchronized = sc.theme_player(k).stream
		var ln: Array = []
		for i in range(3):
			var o = st.get_sync_stream(i)
			ln.append(o.get_length())
			ok(o.loop, "%s %s loops" % [k, sc.PARTS[i]])
			size += FileAccess.get_file_as_bytes(o.resource_path).size()
		ok(is_equal_approx(ln[0], ln[1]) and is_equal_approx(ln[1], ln[2]) and ln[0] > 60.0, "%s's three loops are the same length (%.1f s)" % [k, ln[0]])
		ok(sc.theme_player(k).playback_type == AudioServer.PLAYBACK_TYPE_STREAM, "and are streamed")
	for k in sc.STINGS:
		ok(sc.calls.has(k), "the %s call is loaded" % k)
		size += FileAccess.get_file_as_bytes(sc.calls[k].resource_path).size()
	ok(size < 12500000, "the clans' themes stay under 12 MB (%d KB)" % (size / 1024))
	ok(sc.parts(0.0) == [1.0, 0.0, 0.0] and sc.parts(3.0)[2] == 1.0 and sc.parts(2.0)[1] == 1.0 and sc.parts(2.0)[2] == 0.0, "calm, then war, then the full force")
	# whose music
	ok(sc.theme_of({"fac": "vharr"}) == "vharr" and sc.theme_of({"fac": "rust", "crew": "pirate"}) == "outlaw" and sc.theme_of({"fac": "rust", "police": true}) == "concord", "each crew brings its own theme")
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var old_ws: Array = w.get("warships", [])
	w.warships = []
	sc.reset()
	sc.step(0.1)
	ok(sc.theme == "you" and sc.heat <= 0.0, "alone in space your own theme plays")
	var foe: Dictionary = g.combat.spawn(wi, "vharr", "corvette", g.S.player + Vector2(1200, 0))
	ok(sc.read() == {"heat": 1.0, "foe": "vharr"}, "a hostile in sight is trouble, not a fight yet (%s)" % str(sc.read()))
	foe.p = g.S.player + Vector2(200, 0)
	for i in range(30):
		foe.p = g.S.player + Vector2(200, 0)
		sc.step(0.1)
	ok(sc.theme == "vharr" and is_equal_approx(sc.heat, 2.0) and float(sc.mix.vharr) >= 1.0 and float(sc.mix.you) <= 0.0, "a fight plays your enemy's battle music")
	w.warships = []
	for i in range(40):
		sc.step(0.1)
	ok(sc.heat >= 1.9 and sc.theme == "vharr", "it holds through a lull")
	for i in range(150):
		sc.step(0.1)
	ok(sc.heat <= 0.0 and sc.theme == "you", "then your own theme comes back")
	# peace: twice through, then a rest with the beds
	var t := 0.0
	while sc.rest <= 0.0 and t < 400.0:
		sc.step(0.5)
		t += 0.5
	ok(t > sc.length("you") and t <= sc.length("you") * sc.PLAYS + 1.0, "in peace a theme rests after playing twice (%.0f s)" % t)
	for i in range(10):
		sc.step(0.5)
	ok(sc.lead() <= 0.0, "and the older score has the room to itself")
	sc.look({"heat": 0.0, "foe": ""}, "concord")
	sc.poll = 9.0
	sc.step(0.1)
	ok(sc.theme == "concord" and sc.rest <= 0.0, "a new place starts its owner's theme at once")
	# a call over the top
	sc.sting("victory")
	for i in range(10):
		sc.poll = 9.0
		sc.step(0.1)
	ok(sc.call_t > 5.0 and sc.duck < 0.3, "everything stands back for a call")
	# a scene takes the music
	sc.stage("lanes")
	for i in range(20):
		sc.step(0.1)
	ok(sc.theme == "lanes" and float(sc.mix.lanes) >= 1.0 and float(sc.mix.concord) <= 0.0, "a scene can stage a piece")
	sc.stage("lanes", 2)
	for i in range(40):
		sc.step(0.1)
	ok(is_equal_approx(sc.stage_n, 2.0) and sc.layers("lanes", 2.0, 4) == [1.0, 1.0, 1.0, 0.0], "its layers come in one by one")
	ok(sc.layers("crown", 1.0, 2) == [0.0, 1.0], "or one part gives way to the next")
	ok(absf(sc.length("breakaway") - 90.0) < 0.1 and not sc.theme_player("breakaway").stream.get_sync_stream(0).loop, "the last escape plays once and lasts 90 seconds")
	g.S.current = (wi + 1) % g.S.worlds.size()
	sc.step(0.1)
	ok(sc.on_stage == "", "leaving gives the music back")
	g.S.current = wi
	# on foot
	var room = load("res://src/stations/derelict.gd").new()
	room.player = {"p": Vector2.ZERO}
	room.enemies = [{"dead": false, "state": "ambush", "p": Vector2(40, 0)}]
	ok(float(sc.on_foot(room).heat) == 0.0, "music never gives an ambush away")
	room.enemies.append({"dead": false, "state": "patrol", "p": Vector2(300, 0)})
	ok(float(sc.on_foot(room).heat) == 1.0, "a guard who has not seen you is trouble")
	room.enemies[1].state = "fight"
	room.mission = {"foe": "guard"}
	ok(sc.on_foot(room) == {"heat": 2.0, "foe": "concord"}, "a gunfight is a fight")
	_place_music(sc, room)
	room.free()
	w.warships = old_ws
	sc.reset()

## The music of missions, planets and cities (tools/score_places.py).
func _place_music(sc, room):
	var Bosses := preload("res://src/onfoot/bosses.gd")
	ok(sc.BOSSES.size() == Bosses.TABLE.size() and Bosses.TABLE.keys().all(func(k): return k in sc.BOSSES), "every named boss has an instrument")
	ok(sc.Biomes.LANDS.keys().all(func(k): return sc.land_piece(k) != ""), "every biome has music")
	var size := 0
	var seen := {}
	for k in sc.mix:
		if k in sc.THEMES or sc.STORY.has(k):
			continue
		var st: AudioStreamSynchronized = sc.theme_player(k).stream
		for i in range(st.stream_count):
			var o = st.get_sync_stream(i)
			ok(o.loop and o.get_length() > 50.0 and is_equal_approx(o.get_length(), st.get_length()), "%s: part %d loops with the rest" % [k, i + 1])
			if not seen.has(o.resource_path):
				seen[o.resource_path] = true
				size += FileAccess.get_file_as_bytes(o.resource_path).size()
	ok(seen.size() == 7 * 3 + 3 + 13 + 6 + 8 + sc.BEDS.size(), "%d loops in all" % seen.size())
	ok(size < 25000000, "the music of missions, planets and cities stays under 25 MB (%d KB)" % (size / 1024))
	# which piece a job gets, and when it swells
	room.plan = {"theme": "facility"}
	room.enemies = []
	ok(sc.site_piece(room) == "pressure" and float(sc.on_foot(room).heat) == 0.0, "a machine beat in a facility")
	room.sec = {"alarm": true}
	ok(sc.on_foot(room) == {"heat": 2.0, "foe": "pressure"}, "it tightens with the alarm")
	room.sec = {}
	room.enemies = [{"dead": false, "state": "patrol", "p": Vector2(300, 0)}]
	ok(sc.on_foot(room) == {"heat": 1.0, "foe": "pressure"}, "a guard near by stirs the job's own music")
	room.enemies[0].state = "fight"
	ok(str(sc.on_foot(room).foe) == "concord", "their theme takes over when clan soldiers fight")
	room.mission = {"foe": "bandit", "type": "clear"}
	room.plan = {"theme": "derelict"}
	ok(sc.on_foot(room) == {"heat": 3.0, "foe": "cold"}, "bandits in a derelict wake its own drums")
	room.enemies = [{"dead": false, "state": "fight", "p": Vector2(300, 0), "named": "ivy", "hp": 100.0, "max_hp": 100.0}]
	ok(sc.on_foot(room) == {"heat": 2.0, "foe": "named_ivy"}, "a named boss brings their own")
	room.enemies[0].hp = 20.0
	ok(float(sc.on_foot(room).heat) == 3.0, "at full force when they are nearly down")
	sc.reset()
	sc.look({"heat": 2.0, "foe": "outlaw"}, "cold")
	sc.look({"heat": 2.0, "foe": "named_ivy"}, "cold")
	ok(sc.foe == "named_ivy" and sc.last_call == "boss" and sc.call_t > 0.0, "with a call as the boss walks in, over any other fight")
	room.enemies = [{"dead": false, "state": "patrol", "p": Vector2(3000, 0)}]
	room.mission = {"foe": "rust", "type": "defend"}
	room.objective = {"kind": "defend", "wave": 1, "waves": 3, "done": false}
	ok(sc.site_piece(room) == "line" and float(sc.on_foot(room).heat) == 0.0, "a horn before the wave")
	room.objective.wave = 3
	ok(sc.on_foot(room) == {"heat": 3.0, "foe": "line"}, "and a choir on the last")
	room.objective = {}
	room.mission = {"foe": "bandit", "type": "clear", "music": "followed"}
	room.enemies = []
	room.music_heat = 1.0
	ok(sc.on_foot(room) == {"heat": 1.0, "foe": "followed"}, "a contract can name its music and the scene raise it")
	room.ship_mode = true
	ok(sc.site_piece(room) == "", "a boarded ship has none")
	# the calls
	sc.reset()
	g.bus.emit_event("contract", {"id": "x:1", "kind": "x", "state": "accepted"})
	ok(sc.call_t <= 0.0, "taking a job is quiet")
	g.bus.emit_event("contract", {"id": "x:1", "kind": "x", "state": "failed"})
	ok(sc.last_call == "lost" and sc.call_t > 0.0, "losing one is not")
	sc.reset()
	g.audio.score.job(true)
	ok(sc.last_call == "done", "nor is doing one")

## Every sound the code plays by name has audio, and repeats still play while
## game time is held (a boarding fight in a story finale).
func test_sound_effects():
	var au = g.audio
	var re := RegEx.create_from_string("audio\\.play\\(\"([a-z0-9_]+)\"\\s*[,)]")
	var named := 0
	var silent: Array = []
	var dirs: Array = ["res://src"]
	var files: Array = ["res://game.gd"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for d in DirAccess.get_directories_at(dir):
			dirs.append(dir + "/" + d)
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				files.append(dir + "/" + f)
	for f in files:
		for m in re.search_all(FileAccess.get_file_as_string(f)):
			named += 1
			if not au.streams.has(m.get_string(1)):
				silent.append("%s in %s" % [m.get_string(1), str(f).get_file()])
	ok(named > 200 and silent.is_empty(), "every sound played by name has audio (%d) %s" % [named, str(silent)])
	var gap := float(au.LIMITS.gun_light[1])
	au.last.erase("gun_light")
	au.playing.gun_light = 0
	var held := float(g.time)
	au.play("gun_light", Vector2.ZERO)
	ok(int(au.playing.gun_light) == 1, "a shot is heard")
	au.play("gun_light", Vector2.ZERO)
	ok(int(au.playing.gun_light) == 1, "a second in the same instant is not")
	OS.delay_msec(int(gap * 1000.0) + 5)
	au.play("gun_light", Vector2.ZERO)
	ok(int(au.playing.gun_light) == 2 and float(g.time) == held, "the next one is, though game time stands still")

func test_audio_mix():
	var au = g.audio
	# ambience zones
	ok(au.zone() == "space", "out in space you hear the deep-space bed")
	for z in ["concourse", "hangar", "ship", "space"]:
		ok(au.ZONES.has(z) and float(au.ZONES[z].db) <= -18.0, "the %s ambience is mixed low (%.0f dB)" % [z, float(au.ZONES.get(z, {"db": 0}).db)])
		ok(au.amb_beds.has(z), "the %s bed is loaded" % z)
	g.travel(0)
	var ex = g.exchange
	if ex.dock():
		var hg = ex.node
		ok(au.zone() == "ship", "landing in the hangar you are still aboard")
		hg.arrive = -1.0
		hg.player.seated = true
		ok(au.zone() == "ship", "seated at the helm: ship interior")
		hg.player.seated = false
		if hg.ship != null:
			hg.player.p = hg.ship.tile(hg.ship.cc, 2.0)
			ok(au.zone() == "ship", "walking the deck: ship interior")
		hg.player.p = hg.LIFT_P * hg.T + Vector2(40, 0)
		ok(au.zone() == "hangar", "on the hangar floor: hangar machinery")
		for i in range(20):
			au.step_ambience(0.2)
		ok(float(au.amb_mix.hangar) > 0.9 and float(au.amb_mix.space) < 0.1, "the beds crossfade to the hangar")
		ok(au.amb_beds.space.playing == false, "a faded-out bed stops playing")
		if ex.to_concourse():
			ok(au.zone() == "concourse", "on the high street: the concourse murmur")
			au.step_ambience(1.0)
			ok(float(au.amb_mix.concourse) > 0.0 and float(au.amb_mix.concourse) < 1.0 and float(au.amb_mix.hangar) > 0.0, "the change is a crossfade, not a cut")
			for i in range(20):
				au.step_ambience(0.2)
			ok(float(au.amb_mix.concourse) > 0.99 and float(au.amb_mix.hangar) <= 0.0, "and settles on the concourse")
			ok(au.music_place() == "station", "the high street plays the station theme")
			ok(au.amb_next.has("amb_chime") and au.amb_next.has("amb_steps"), "chimes and footsteps are scheduled on the concourse")
		ex.undock()
		if ex.in_hangar():
			ex.node.start_launch()
			ex.launch_done()
	ok(au.zone() == "space" and not ex.inside(), "back in space after launching")
	# engines by maker, thruster and size (core/ship_sound.gd)
	var snd = au.ship
	var used := {}
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		used[snd.drive_of(au.engine_brand_of(h))] = true
		ok(snd.SIZES.has(str(h.get("cls", "M")).to_upper()), "%s has a size to sound like" % h.name)
	for d in snd.DRIVES.values():
		ok(used.has(d), "somebody flies the %s drive" % d)
		for l in ["idle", "thrust", "boost", "start", "kick", "stop"]:
			ok(ResourceLoader.exists("res://assets/sfx/real/eng_%s_%s.ogg" % [d, l]), "the %s drive has its %s" % [d, l])
		ok(au.streams.has("eng_%s_start" % d) and (d == "ghost" or au.streams.has("eng_%s_push" % d)), "the %s drive can be started and pushed" % d)
	ok(au.engine_brand_of({"brand": "WarTech Arms x Corvane Systems"}) == "wartech", "a collaboration uses the first maker's engine")
	ok(float(snd.SIZES.XL[0]) < float(snd.SIZES.S[0]) and float(snd.SIZES.XL[1]) > float(snd.SIZES.S[1]), "bigger classes sound lower and answer later")
	g.S.hull_id = 0
	snd.stop()
	for i in range(60):
		snd.fly(0.1)
		snd.step(0.05)
	ok(snd.drive == snd.drive_of(snd.brand()) and snd.lit >= 1.0, "your hull's own drive is running")
	var idle: Dictionary = snd.mix()
	for i in range(60):
		snd.fly(1.0, true, 1.0)
		snd.step(0.05)
	var full: Dictionary = snd.mix()
	ok(float(full.thrust[0]) > float(idle.thrust[0]) and float(full.boost[0]) > 0.9 and float(full.idle[1]) > float(idle.idle[1]), "loudness and pitch follow the throttle")
	for i in range(60):
		snd.step(0.05)
	ok(snd.players.values().all(func(p): return not p.playing), "nobody at the stick: it dies away")
	for part in ["gear", "ramp", "wings"]:
		for k in ["heavy", "sharp", "soft"]:
			ok(au.streams.has("part_%s_%s" % [part, k]), "a %s %s can be heard" % [k, part])
	# combat music (the rest of it is test_score)
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var old_ws: Array = w.get("warships", [])
	w.warships = []
	ok(not au.combat_now(), "no hostiles: no combat music")
	var foe: Dictionary = g.combat.spawn(wi, "rust", "corvette", g.S.player + Vector2(200, 0))
	foe.aggro = true
	ok(au.combat_now(), "a hostile closing in starts the combat music")
	foe.p = g.S.player + Vector2(3000, 0)
	ok(not au.combat_now(), "a hostile far off does not")
	w.warships = old_ws
	# interface keys
	for k in ["purchase", "panel", "place"]:
		ok(au.streams.has(k), "interface sound '%s' can be played" % k)
	# ambience volume setting
	ok(g.settings.has("ambience") and AudioServer.get_bus_index("Ambience") >= 0, "the Ambience volume setting and bus exist")
	var old_amb := float(g.settings.ambience)
	g.settings.ambience = 0.25
	g.apply_settings()
	ok(absf(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambience")) - linear_to_db(0.25)) < 0.01, "the Ambience slider sets the bus level")
	g.saver.save_settings()
	ok(absf(float(g.saver.load_settings().ambience) - 0.25) < 0.001, "the Ambience volume persists")
	g.settings.ambience = old_amb
	g.apply_settings()
	g.saver.save_settings()
	# web budget for the v0.25 sound pass
	var total := 0
	# (the music moved to the v0.80 score, with its own budget below)
	var files: Array = ["sfx/purchase.wav", "sfx/panel.wav", "sfx/place.wav"]
	for z in au.ZONES:
		files.append("ambience/%s.ogg" % str(au.ZONES[z].bed))
		for a in au.ZONES[z].accents:
			files.append("ambience/%s.ogg" % str(a[0]))
	for f in files:
		var fa := FileAccess.open("res://assets/" + f, FileAccess.READ)
		if fa != null:
			total += fa.get_length()
			fa.close()
	ok(total > 0 and total < 1500000, "the new audio stays under 1.5 MB (%d KB)" % (total / 1024))
	var real := 0
	for f in DirAccess.get_files_at("res://assets/sfx/real"):
		if f.ends_with(".ogg"):
			real += FileAccess.get_file_as_bytes("res://assets/sfx/real/" + f).size()
	ok(real > 0 and real < 19000000, "the recorded sounds stay under 19 MB (%d KB)" % (real / 1024))
	# v0.80 score: long composed tracks, themes by place, a web budget
	var mus := 0
	var long_ok := true
	for n in ["pad", "arp", "bass", "drums", "explore", "theme_station", "theme_planet"]:
		var path := "res://assets/music/%s.ogg" % n
		var fa2 := FileAccess.open(path, FileAccess.READ)
		if fa2 != null:
			mus += fa2.get_length()
			fa2.close()
		var st = load(path)
		if st == null or st.get_length() < 110.0:
			long_ok = false
	ok(long_ok, "every music track runs at least 110 seconds before it loops")
	ok(mus > 0 and mus < 5000000, "the whole score stays under 5 MB (%d KB)" % (mus / 1024))
	var ln: Array = []
	for n in ["pad", "arp", "bass", "drums", "explore"]:
		ln.append(snappedf(au.stems[n].stream.get_length(), 0.1) if au.stems.has(n) else -1.0)
	ok(ln.all(func(x): return is_equal_approx(x, ln[0])), "the space layers are the same length, so they stay locked together")
	ok(au.theme_players.has("station") and au.theme_players.has("planet"), "the station and planet themes are loaded")
	ok(au.music_place() == "space", "in space the layered soundtrack plays")
	for k in au.place_mix:
		au.place_mix[k] = 1.0 if k == "space" else 0.0
	au.score.reset()
	au.step_place(1.0, "station")
	ok(float(au.place_mix.station) > 0.0 and float(au.place_mix.station) < 1.0 and float(au.place_mix.space) > 0.0, "arriving at a station crossfades to its theme")
	for i in range(10):
		au.step_place(0.5, "station")
	ok(float(au.place_mix.station) >= 1.0 and float(au.place_mix.space) <= 0.0, "and settles on the station theme")
	for i in range(10):
		au.step_place(0.5, "space")
	ok(float(au.place_mix.space) >= 1.0 and not au.theme_players.station.playing, "leaving fades it out and pauses it")


# ------------------------------------------------------- travel events (v0.26)

## Combat ladder (issue #91): the board points a new pilot at rung 1, and
## the upper rungs want better ships (v0.71: no contract count gates a rung).
func test_combat_ladder():
	var L = g.ladder
	var J = g.jobs
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	g.economy.step(0.1)
	var first: Dictionary = g.S.contracts.offers[0] if not g.S.contracts.offers.is_empty() else {}
	ok(str(first.get("kind", "")) == "combat" and int(first.get("rung", -1)) == 0, "ladder: the board leads with a Drone sweep for a new pilot")
	ok(L.start_hint() != "", "ladder: the board tells a new pilot to start there")
	var cr: float = float(first.get("reward", {}).get("credits", 0.0))
	ok(cr >= 2000.0 and cr <= 4000.0, "ladder: a basic combat contract pays 2-4k (%d)" % int(cr))
	ok(L.unlocked(1), "ladder: Wing patrol is open from the start (rungs are gated by ship only)")
	# the guided start's entry point
	var o: Dictionary = J.offer_first_combat()
	ok(not o.is_empty() and g.S.contracts.active.has(o) and int(o.planet) == int(g.S.current), "ladder: offer_first_combat takes a rung-1 contract here")
	ok(J.offer_first_combat() == o, "ladder: calling it again hands back the same contract")
	var grp: Array = J.group(o)
	ok(grp.size() == 1 and str(grp[0].cls) == "fighter" and grp[0].get("aggro", false), "ladder: one hostile pirate drone waits on the rim")
	var rg: Dictionary = g.rocks.ring(int(o.planet))
	ok((o.site as Vector2).distance_to(rg.c) > float(rg.out), "ladder: the drone camps past the ring")
	var c0 := float(g.S.credits)
	g.combat.destroy(int(o.planet), grp[0])
	ok(not g.S.contracts.active.has(o) and float(g.S.credits) - c0 >= cr - 1.0, "ladder: killing the drone pays the contract")
	ok(L.done(0) == 1 and L.start_hint() == "", "ladder: the finished contract counts on its rung")
	# two more open rung 2
	for i in range(2):
		var o2: Dictionary = L.make_offer(0, int(g.S.current))
		g.S.contracts.offers.append(o2)
		g.economy.accept(int(o2.id))
		for x in J.group(o2):
			g.combat.destroy(int(o2.planet), x)
	ok(L.done(0) == 3, "ladder: every finished Drone sweep counts on its rung")
	# a group contract needs the whole group gone
	var w2: Dictionary = L.make_offer(1, int(g.S.current))
	g.S.contracts.offers.append(w2)
	ok(g.economy.accept(int(w2.id)), "ladder: Wing patrol can be taken")
	var g2: Array = J.group(w2)
	ok(g2.size() == 2, "ladder: a wing patrol is a pair of raiders")
	g.combat.destroy(int(w2.planet), g2[0])
	ok(g.S.contracts.active.has(w2), "ladder: one raider down is not the job done")
	g.combat.destroy(int(w2.planet), J.group(w2)[0])
	ok(not g.S.contracts.active.has(w2) and L.done(1) == 1, "ladder: the last raider down completes it")
	# upper rungs: contracts and ships
	ok(not L.unlocked(2) and L.lock_text(2).contains("bought"), "ladder: Gunship escort needs a ship you bought")
	var hounds := -1
	var mid := -1
	var large := -1
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.data.HULLS[i]
		if str(h.key) == "hound":
			hounds = i
		elif str(h.key) == "lancer":
			mid = i
		elif str(h.key) == "harrow":
			large = i
	g.S.hull_owned.append(hounds)
	ok(L.unlocked(2) and L.top() == 2, "ladder: a bought fighter opens Gunship escort")
	ok(not L.unlocked(3), "ladder: Corvette strike needs a medium hull")
	g.S.hull_owned.append(mid)
	ok(L.unlocked(3) and not L.unlocked(4), "ladder: a medium hull opens Corvette strike; the Warlord hunt needs a large hull")
	var strike: Dictionary = L.make_offer(3)
	var sp := float(strike.reward.credits)
	ok(sp >= 20000.0 and sp <= 80000.0, "ladder: a corvette strike pays mid-game money (%s)" % g.fmt(sp))
	g.S.hull_owned.append(large)
	ok(L.unlocked(4), "ladder: a large hull opens the Warlord hunt")
	for i in range(6):
		var wl: Dictionary = L.make_offer(4)
		var p := float(wl.reward.credits)
		# v0.86: priced on the minutes the hunt takes (ladder.gd RUNGS), not 28
		ok(p >= 80000.0 and p <= 250000.0, "ladder: a warlord hunt pays the late-game band (%s)" % g.fmt(p))
	var wl2: Dictionary = L.make_offer(4, int(g.S.current))
	ok(str(wl2.lead) == "destroyer" and (wl2.escorts as Array).size() >= 4, "ladder: the warlord brings a destroyer battle group")
	# the board keeps the open rungs on it
	g.S.contracts.offers.clear()
	g.S.contracts.active.clear()
	L.ensure_offers()
	ok(L.on_board(4), "ladder: the board posts the highest open rung")
	var n0: int = g.S.contracts.offers.size()
	L.ensure_offers()
	ok(g.S.contracts.offers.size() == n0, "ladder: rungs are not posted twice")

## Mining with the starter: viable, but slower than the combat ladder. Runs
## before the other suites (FIRST in tests.gd): what they leave in the modules
## (timers above all) moved the result anywhere from 287 to 546.
func test_starter_mining():
	var P = g.pay
	var probe = preload("res://src/tests/balance_probe.gd").new(g, t)
	t.fresh()
	var mine: float = probe.mining_rate(0, 300.0)
	t.fresh()                   # one run swings from 300 to 700 with the rocks it meets: the mean of two
	mine = (mine + float(probe.mining_rate(0, 300.0))) * 0.5
	var wing: float = g.ladder.rung_pay(g.ladder.pay_tier(1), float(g.ladder.RUNGS[1].minutes) * 1.35) / (float(g.ladder.RUNGS[1].minutes) * 1.35)
	ok(mine >= 0.4 * P.rate(0) and mine <= 1.4 * P.rate(0), "parity: starter mining is viable (%d CR/min of ore)" % int(mine))
	ok(mine < wing, "parity: mining is not the fastest start (%d vs %d CR/min on Wing patrols)" % [int(mine), int(wing)])

## v0.26 economy: board tiers gate on ships, reward bands, career parity,
## costs that follow the hull, and the hours a ladder pilot takes.
func test_economy_v26():
	var P = g.pay
	var J = g.jobs
	var fac: String = "concord"
	ok(P.rank() == 0 and P.cost_mult() == 1.0, "pay: a new pilot is rank 0 and pays starter prices")
	# board tiers: reputation and ships
	g.S.standing[fac] = 20.0
	var pri := {"id": 9901, "faction": fac, "kind": "salvage", "tier": 1}
	ok(J.locked(pri) and J.lock_text(pri).contains("bought"), "board: Standard missions need a ship you bought")
	g.S.hull_owned.append(1)
	ok(not J.locked(pri) and J.tier_open(fac) == 1, "board: a bought ship and 100 rep open Standard")
	# reward bands at mid game (a medium hull, Allied-level rep)
	g.S.hull_owned.append(3)
	g.S.standing[fac] = 55.0
	g.S.unlocked = maxi(3, int(g.S.unlocked))
	var elite_sum := 0.0
	var elite_n := 0
	for i in range(30):
		var o := {"id": 9910 + i, "faction": fac, "kind": ["extract", "jumpers", "salvage"][i % 3], "res": -1, "n": 0, "planet": -1, "sector": -1, "key": "", "tier": 2}
		var r := {"credits": 0.0, "rp": 0.0, "bp": 0, "items": {}, "rep": 10.0}
		if J.make(o, r, 2):
			elite_sum += float(r.credits)
			elite_n += 1
	var avg := elite_sum / maxf(1.0, elite_n)
	ok(avg >= 20000.0 and avg <= 80000.0, "board: Hard missions pay mid-game money (average %s)" % g.fmt(avg))
	# on-foot: the hardest ground work waits for a large hull
	var G = g.ground
	var open4 := false
	for i in range(30):
		var m4: Dictionary = G.make_offer(false)
		open4 = open4 or (int(m4.tier) >= 4 and G.tier_lock(m4) == "")
	ok(not open4, "ground: no Veteran or Elite sites you can take before a large hull")
	g.S.hull_owned.append(10)     # Forge, a large hull
	G.st().veteran = G.ELITE_NEED
	var top_pay := 0.0
	# v0.60: Elite ground work is only posted where Elite danger lives
	var cur0 := int(g.S.current)
	for si in range(g.db.systems.size()):
		if g.universe.mission_band(si).y == 4:
			g.S.current = int(g.universe.station_planet(si))
			break
	for i in range(60):
		var m: Dictionary = G.make_offer(i % 2 == 0)
		if int(m.tier) == 5:
			top_pay = maxf(top_pay, float(m.reward))
	g.S.current = cur0
	ok(top_pay >= 120000.0 and top_pay <= 400000.0, "ground: Elite sites pay the late-game band (best %s)" % g.fmt(top_pay))
	# costs follow the hull's old value; a claim is a tenth of the price
	var wb := -1
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.data.HULLS[i].key) == "worldbreaker":
			wb = i
	ok(P.cost_mult(wb) > 15.0 and P.cost_mult(0) == 1.0, "costs: repairs and drive fuel scale with the hull (x%.1f for the Worldbreaker)" % P.cost_mult(wb))
	ok(is_equal_approx(g.purchases.insure_fee(wb), roundf(float(g.db.hull(wb).price) * 0.1 / 10.0) * 10.0), "costs: an insurance claim is a tenth of the price")
	# career parity: every career within 40% of the rank's rate
	var probe = preload("res://src/tests/balance_probe.gd").new(g, t)
	for rank in range(5):
		var rates: Dictionary = probe.career_rates(rank)
		for k in rates:
			if k == "board" and rank > 2:
				continue     # the board's Elite tier is mid-game work
			var f: float = float(rates[k]) / P.rate(rank)
			ok(f >= 0.6 and f <= 1.4, "parity: %s pays %.2f x the rank-%d rate" % [k, f, rank])
	t.fresh()
	# pacing targets from #91, for a pilot on paid work 60% of the time
	var m6: Dictionary = probe.career_path(0.6)
	print("  economy: ladder path at 60%% paid time %s" % str(m6))
	ok(float(m6.get("earned_50k", 99.0)) >= 0.5 and float(m6.get("earned_50k", 99.0)) <= 1.5, "pacing: a 50k ship is affordable in about an hour (%.2f h)" % float(m6.get("earned_50k", 99.0)))
	# v0.196 (fleet battles stage 1, approved by Angus): each ship costs hours
	# of play at the rank you buy it from: small 1-2 h, medium 3-5, large
	# 8-12, an XL capital 20-30, the Worldbreaker 40 or more
	var step := func(a: String, b: String) -> float: return float(m6.get(b, 999.0)) - float(m6.get(a, 0.0))
	ok(float(m6.get("first_ship", 99.0)) <= 2.0, "pacing: the first small ship within 2 hours (%.2f h)" % float(m6.get("first_ship", 99.0)))
	ok(step.call("first_ship", "mid") >= 2.5 and step.call("first_ship", "mid") <= 6.0, "pacing: a medium ship takes 3-5 more hours (%.2f h)" % step.call("first_ship", "mid"))
	ok(step.call("mid", "large") >= 7.0 and step.call("mid", "large") <= 13.0, "pacing: a large ship takes 8-12 more hours (%.2f h)" % step.call("mid", "large"))
	ok(step.call("large", "capital_xl") >= 18.0 and step.call("large", "capital_xl") <= 32.0, "pacing: a capital takes 20-30 more hours (%.2f h)" % step.call("large", "capital_xl"))
	ok(step.call("capital_xl", "capital") >= 38.0 and step.call("capital_xl", "capital") <= 50.0, "pacing: the Worldbreaker takes 40 or more hours after that (%.2f h)" % step.call("capital_xl", "capital"))
	var m5: Dictionary = probe.career_path(0.5)
	ok(float(m5.get("capital", 999.0)) <= 110.0, "pacing: a slower pilot still reaches the Worldbreaker (%.2f h)" % float(m5.get("capital", 999.0)))

## #99, rebuilt in v0.283: the guided start. A tour of your base, an easy
## first job picked at the holo table, then the shops of the nearest station.
## Steps advance on the real actions, it can be skipped at any time, and
## saves from before it never enter it.
func test_guided_start():
	const FirstJob := preload("res://src/progression/first_job.gd")
	var gs = g.guided
	var ex = g.exchange
	ok(not gs.active() and gs.step() == "done", "guided: a plain state (and so any older save) starts with it done")
	var old := {"credits": 1.0, "worlds": g.S.worlds, "base": {"wi": 0, "chosen": true}}
	g.stores.migrate(old, 9)
	ok(str(old.guided.step) == "done", "guided: a save without it migrates as done")
	var fx := fixture("demo")
	if not fx.is_empty():
		var gal: Dictionary = fx.get("galaxy", {})
		g.db.build_galaxy(int(gal.get("seed", g.db.DEFAULT_GALAXY_SEED)), int(gal.get("size", g.db.GALAXY_SYSTEMS)))
		g.S = g.saver.migrate(fx)
		g.rebuild_all()
		gs.on_begin(true)
		ok(not gs.active() and not g.ui.modal.visible, "guided: loading an older save never forces the tutorial")
		t.fresh()
	# saves that stopped in the older tutorial carry on at the nearest step
	for pair in [["kill", "pick"], ["land", "station"], ["ground", "station"], ["dock", "station"], ["contract", "pick"], ["debrief", "careers"], ["lift", "board"], ["tour", "tour"]]:
		var mid := {"credits": 1.0, "worlds": g.S.worlds, "guided": {"step": pair[0]}}
		g.stores.migrate(mid, 10)
		ok(str(mid.guided.step) == pair[1] and mid.guided.has("shops"), "guided: a save stopped at %s carries on at %s (%s)" % [pair[0], pair[1], str(mid.guided.step)])
	# a new game (Start fresh reloads into one) begins with the home base card,
	# which has one place to start and no others
	gs.on_begin(false)
	ok(gs.step() == "base" and g.ui.modal.visible, "guided: a new game opens the home base card")
	var card_text := "\n".join(g.ui.modal.find_children("*", "Label", true, false).filter(func(l): return not l.is_queued_for_deletion()).map(func(l): return str(l.text)))
	for i in range(g.base.OPTIONS.size()):
		ok(card_text.contains(str(g.base.OPTIONS[i].name)) == (i == gs.START_BASE), "guided: the card offers one place to start (%s)" % str(g.base.OPTIONS[i].name))
	g.ui.modal.hide()
	gs.skip()
	ok(not gs.active() and bool(gs.st().skipped), "guided: Skip tutorial ends it")
	ok(g.travel_events.first_trip(), "guided: and the way to your first job is safe from ambushes")
	var kepler := int(g.db.systems[int(g.base.OPTIONS[gs.START_BASE].si)].first)
	ok(g.base.chosen() and g.base.base_wi() == kepler, "guided: skipping still sets up your base")
	ok(gs.card != null and not gs.shown(), "guided: no objective card once it is done")
	# the whole flow, all five jobs
	_guided_run(gs.START_BASE, "repair")
	# skipped or launched early
	t.fresh()
	gs.on_begin(false)
	g.ui.modal.hide()
	gs.pick(1)
	gs.check(0.1)
	ex.node.leave()
	if ex.node != null and "launch" in ex.node and float(ex.node.launch) >= 0.0:
		ex.launch_done()
	gs.check(0.1)
	ok(gs.step() == "fly", "guided: launching in the middle of the tour carries on in space")
	_guided_fly(gs)
	ok(gs.step() == "pick" and gs.act_text("pick") == "See the jobs", "guided: with no job yet you pick one from the card (%s)" % gs.step())
	gs._act()
	ok(gs.picker != null, "guided: the card's button opens the five jobs in space")
	if gs.picker != null:
		gs.picker.choose("mine")
	ok(gs.step() == "job" and gs.picker == null, "guided: and picking one starts it (%s)" % gs.step())
	g.economy.abandon(int(gs.st().contract))
	gs.check(0.1)
	ok(gs.step() == "pick", "guided: dropping the job goes back to picking one")
	gs.skip()
	ok(not gs.active() and g.base.base_wi() == g.universe.station_planet(int(g.base.OPTIONS[1].si)), "guided: skipping mid-way keeps your base")
	leave_home_base()

## The holo table and the pilot seat never cut the base tour short.
func test_guided_table():
	var gs = g.guided
	for early in ["walk", "tour"]:
		for take in [false, true]:
			var tag := "guided: the holo table in the %s step, %s: " % [early, "a job taken" if take else "closed again"]
			t.fresh()
			gs.on_begin(false)
			g.ui.modal.hide()
			gs.pick(1)
			var room = g.exchange.node
			if early == "tour":
				room.player.walk = gs.WALK_D + 1.0
				gs.check(0.1)
				gs.st().stop = 2
			for s in room.stations:
				if str(s.kind) == "ops":
					room.near = s
			room.interact()
			ok(gs.picker != null and gs.step() == early, tag + "it opens and you stay on the step (%s)" % gs.step())
			if gs.picker == null:
				continue
			if take:
				gs.picker.choose("repair")
			else:
				gs.picker.close()
			gs.check(0.1)
			ok(gs.picker == null and gs.step() == early and gs.job().is_empty() != take, tag + "the step carries on (%s)" % gs.step())
			room.player.walk = gs.WALK_D + 1.0
			gs.check(0.1)
			ok(gs.step() == "tour" and int(gs.st().stop) == (2 if early == "tour" else 0), tag + "from the same stop (%d)" % int(gs.st().stop))
			# the pilot seat and up again, also through a save
			room.player.seated = true
			gs.check(0.1)
			ok(gs.step() == "launch", tag + "the pilot seat offers the launch")
			room.player.seated = false
			gs.check(0.1)
			ok(gs.step() == "tour", tag + "getting up goes back to the tour (%s)" % gs.step())
			for i in range(12):
				if gs.step() != "tour":
					break
				room.player.p = gs.stop_station().p
				gs.check(0.1)
				gs.check(0.1)
			ok(gs.step() == ("board" if take else "pick"), tag + "after the last stop comes %s (%s)" % ["your ship" if take else "the holo table", gs.step()])
			room.player.seated = true
			gs.check(0.1)
			room.player.seated = false
			gs.check(0.1)
			ok(gs.step() == ("board" if take else "pick"), tag + "and the seat no longer leads back to the tour (%s)" % gs.step())
			leave_home_base()

## Dying in the tutorial: the next ship is there at once, on the same step.
func test_guided_loss():
	var gs = g.guided
	for jk in ["repair", "find", "mine", "dock", "haul"]:
		for at in ["fly", "pick", "job", "station", "careers"]:
			var tag := "guided loss (%s, %s): " % [jk, at]
			t.fresh()
			gs.on_begin(false)
			g.ui.modal.hide()
			gs.pick(1)
			leave_home_base()
			gs.st().ranged = true
			if at == "job" or at == "fly":
				gs.take_job(jk)
			gs.set_step(at)
			gs.check(1.0)
			var cr := float(g.S.credits)
			g.S.player = (g.S.player as Vector2) + Vector2(2000, 0)
			g.pilot.die("pirates")
			ok(not g.combat.flag_down() and is_equal_approx(float(g.S.credits), cr), tag + "no wait and no cost")
			ok(int(g.S.current) == g.base.base_wi() and (g.S.player as Vector2).length() < 100.0 and g.combat.flag_hp() == g.combat.flag_max(), tag + "a whole ship at your base")
			gs.check(1.0)
			ok(gs.step() == at, tag + "still on the same step (%s)" % gs.step())
			if at == "fly":
				_guided_fly(gs)
				ok(gs.step() == "job", tag + "the flight lesson can still be finished (%s)" % gs.step())
				gs.check(1.0)
			if at in ["fly", "job"]:
				var o: Dictionary = gs.job()
				ok(not o.is_empty() and g.ship.autopilot and g.waypoint != null and (g.waypoint as Vector2).distance_to(g.jobs.target(o).p) < 60.0, tag + "the autopilot heads for the job again")
				_guided_job(gs, o, jk)
				ok(gs.step() == "station", tag + "the job can still be done (%s)" % gs.step())
			elif at == "station":
				ok(g.waypoint != null and (g.waypoint as Vector2).distance_to(gs.station_port().p) < 1.0, tag + "the autopilot heads for the station again")
	# ore lost on the way to the station: back to the rock for more
	t.fresh()
	gs.on_begin(false)
	g.ui.modal.hide()
	gs.pick(1)
	leave_home_base()
	gs.take_job("mine")
	gs.set_step("job")
	g.jobs.step(int(g.S.current), g.S.player, 0.1)
	var m: Dictionary = gs.job()
	g.S.cargo[int(m.res)] = int(m.n)
	gs.check(1.0)
	ok(gs.hauling(), "guided loss: hauling the ore")
	g.pilot.die("pirates")
	gs.check(1.0)
	g.jobs.step(int(g.S.current), g.S.player, 0.1)
	ok(gs.step() == "job" and not gs.hauling() and (g.waypoint as Vector2).distance_to(m.site) < 400.0, "guided loss: with the ore gone it takes you back to the rock")
	_guided_job(gs, m, "mine")
	ok(gs.step() == "station", "guided loss: and the ore can be brought in after all (%s)" % gs.step())
	# no way round the wait in the wider game
	ok(float(g.pilot.st().heat) == 0.0, "guided loss: tutorial losses don't lengthen a later wait")
	var away := -1
	for i in range(g.db.planets.size()):
		if g.db.system_of(i) != g.db.system_of(g.base.base_wi()):
			away = i
			break
	var home := int(g.S.current)
	g.S.current = away
	ok(not gs.free_ship(), "guided loss: another system has the normal wait")
	g.S.current = home
	gs.skip()
	ok(not gs.free_ship(), "guided loss: so does a skipped tutorial")
	g.pilot.die("pirates")
	ok(g.combat.flag_down() and is_equal_approx(float(g.S.relaunch), g.pilot.CLAIM_TIME + g.pilot.CLAIM_REPEAT), "guided loss: after the tutorial the wait is back, as it was")
	g.S.relaunch = 0.0

## Finish the first job as the game would.
func _guided_job(gs, o: Dictionary, jk: String):
	if jk == "mine":
		g.jobs.step(int(g.S.current), g.S.player, 0.1)
		g.S.cargo[int(o.res)] = int(o.n)
		g.S.player = gs.station_port().p
	elif jk == "dock":
		_guided_dock(o)
	else:
		if o.has("lost"):
			g.first_ship.set_stage(maxi(1, g.first_ship.stage()))
			g.S.player = o.site
			g.explore.ping_cd = 0.0
			g.explore.ping()
			ok(not o.has("lost"), "guided: a ping near where it was last seen finds the lost satellite")
		g.S.player = (g.jobs.target(o).p as Vector2) + Vector2(60, 0)
	g.S.velocity = Vector2.ZERO
	for i in range(200):
		if gs.job().is_empty():
			break
		g.jobs.step(int(g.S.current), g.S.player, 0.1)
	gs.check(0.1)

## The loading dock job up to its on-foot half, and that done: the lookout, the
## way in, then what leaving with the dockhand calls (derelict.gd).
func _guided_dock(o: Dictionary):
	var m: Dictionary = g.ground.active()
	ok(int(m.get("story_job", -1)) == int(o.id) and str(m.scene) == "loaddock" and g.ground.site_pos(m) == o.site, "guided: the loading dock waits at the job's marker")
	g.S.player = (o.site as Vector2) + Vector2(400, 0)
	g.ground.step(0.1)
	ok(g.ground.picket(m).size() == 1 and g.ground.board_lock(m) != "", "guided: one lookout, and no way in before it is gone")
	for x in g.ground.picket(m):
		g.combat.destroy(int(o.planet), x)
	g.ground.step(0.1)
	ok(g.ground.board_lock(m) == "", "guided: then you can go aboard")
	g.ground.complete()

## Thrust, turn, boost and cruise, as the flight lesson asks.
func _guided_fly(gs):
	gs.check(0.1)
	for i in range(5):
		g.S.player = (g.S.player as Vector2) + Vector2(150, 0)
		g.S.facing = float(g.S.facing) + 1.0
		gs.check(0.1)
	g.ship.boost = true
	g.ship.cruise_k = 1.0
	for i in range(12):
		gs.check(0.1)
	g.ship.boost = false
	g.ship.cruise_k = 0.0

## One playthrough from base option bi with first job jk.
func _guided_run(bi: int, jk: String):
	const Items := preload("res://src/stations/shop_items.gd")
	var gs = g.guided
	var ex = g.exchange
	var tag := "guided (%s, %s): " % [str(g.base.OPTIONS[bi].get("name", bi)), jk]
	t.fresh()
	gs.on_begin(false)
	g.ui.modal.hide()
	gs.pick(bi)
	var room = ex.node
	ok(gs.step() == "walk" and room != null and room.has_method("relayout"), tag + "you wake up on foot in your base")
	if room == null:
		return
	ok(gs.objective()[1].contains(gs.move_keys()), tag + "the walk prompt names the movement keys")
	gs.check(0.1)
	ok(gs.step() == "walk", tag + "standing still does not move it on")
	room.player.walk = gs.WALK_D + 1.0
	gs.check(0.1)
	ok(gs.step() == "tour", tag + "walking starts the tour")
	# the tour: every stop marked, reachable on foot, and seen by standing at it
	var seen: Array = []
	var from: Vector2 = room.player.p
	for i in range(12):
		if gs.step() != "tour":
			break
		var mt: Array = gs.marker_target()
		var stop = gs.stop_station()
		if mt.is_empty() or stop == null:
			break
		seen.append(str(mt[1]))
		gs.check(0.1)
		ok(gs.talk_t < 0.0 or from.distance_to(stop.p) < gs.TOUR_R, tag + "the %s stop waits until you are there" % str(mt[1]))
		var stand := _guided_reach(room, from, stop.p, gs.TOUR_R - 4.0)
		ok(stand != Vector2.INF, tag + "you can walk to the %s" % str(mt[1]))
		if stand == Vector2.INF:
			stand = stop.p
		room.player.p = stand
		from = stand
		gs.check(0.1)
		gs.check(0.1)
	ok(seen.size() == gs.TOUR.size() and gs.step() == "pick", tag + "the tour shows all %d rooms, then the holo table (%s, now %s)" % [gs.TOUR.size(), str(seen), gs.step()])
	ok(gs.marker_target().size() == 2 and str(gs.marker_target()[1]) == "HOLO TABLE", tag + "the holo table is marked")
	ok(gs.open_picker() and gs.picker != null, tag + "the holo table opens the five opening jobs")
	if gs.picker != null:
		gs.picker.choose(jk)
	var o: Dictionary = gs.job()
	ok(gs.step() == "board" and str(o.get("starter", "")) == jk and gs.picker == null, tag + "picking a job moves on to boarding (%s)" % gs.step())
	ok(int(g.jobs.target(o).get("planet", -1)) == int(g.S.current), tag + "the job is at your own planet")
	ok(not gs.open_picker(), tag + "with a job taken the holo table is the Contracts app again")
	ok(gs.marker_target().size() == 2 and str(gs.marker_target()[1]) == "PILOT SEAT", tag + "the pilot seat is marked")
	room.player.seated = true
	gs.check(0.1)
	ok(gs.step() == "launch" and gs.objective()[1].contains(gs.launch_key()), tag + "in the seat, the launch key")
	room.launch = 0.5
	ex.launch_done()
	gs.check(0.1)
	ok(gs.step() == "fly" and ex.node == null, tag + "launching moves on to flying")
	_guided_fly(gs)
	ok(gs.step() == "job", tag + "flying and turning moves on to the job (%s)" % gs.step())
	gs.check(1.0)
	var at: Dictionary = g.jobs.target(o)
	ok(g.waypoint != null and (g.waypoint as Vector2).distance_to(at.p) < 60.0, tag + "the waypoint points at the job")
	ok((g.S.player as Vector2).distance_to(at.p) < 60000.0, tag + "the job is close by (%d)" % int((g.S.player as Vector2).distance_to(at.p)))
	var c0 := float(g.S.credits)
	if jk == "mine":
		g.S.cargo[int(o.res)] = int(o.n)
		gs.check(1.0)
		var port: Dictionary = gs.station_port()
		ok(gs.hauling() and (g.waypoint as Vector2).distance_to(port.p) < 1.0, tag + "with the ore aboard the waypoint turns to the station")
		g.S.player = port.p
		g.S.velocity = Vector2.ZERO
		for i in range(40):
			g.jobs.step(int(g.S.current), g.S.player, 0.1)
	else:
		g.S.player = at.p + Vector2(60, 0)
		g.S.velocity = Vector2.ZERO
		for i in range(200):
			g.jobs.step(int(g.S.current), g.S.player, 0.1)
			if gs.job().is_empty():
				break
	gs.check(0.1)
	ok(gs.step() == "station" and float(g.S.credits) >= c0 + float(gs.st().pay) * 0.9, tag + "doing the job pays (%d) and moves on to the station (%s)" % [int(float(g.S.credits) - c0), gs.step()])
	gs.check(0.1)
	var sp: Dictionary = gs.station_port()
	ok(not sp.is_empty() and int(sp.planet) == int(g.S.current) and g.waypoint != null and (g.waypoint as Vector2).distance_to(sp.p) < 1.0, tag + "the waypoint points at the nearest station")
	if sp.is_empty():
		return
	g.S.player = sp.p
	g.S.velocity = Vector2.ZERO
	ok(str(g.interact.current().get("kind", "")) == "dock", tag + "at the waypoint the use key docks")
	g.interact.use()
	gs.check(0.1)
	if ex.in_hangar():
		ok(gs.step() == "fit" and g.first_ship.stage() == 0, tag + "docking brings you to the part you earned (%s)" % gs.step())
		ex.node.player.seated = false
		if "arrive" in ex.node:
			ex.node.arrive = -1.0
		gs.check(0.1)
		gs.check(0.1)
		ok(gs.step() == "deck" and g.first_ship.stage() == 1 and g.first_ship.has("scan") and not g.first_ship.has("mine"), tag + "the scanner goes on, then the lift (%s)" % gs.step())
		ok(gs.marker_target().size() == 2, tag + "the lift is marked")
		ex.go_up() if ex.has_method("go_up") else ex._swap(ex.SCENE, ex.dock_opts if "dock_opts" in ex else {"wi": int(g.S.current), "bay": 1, "label": "STATION", "sub": "", "region": ex.FStyle.station_key(g, g.galaxy.system_of(int(g.S.current)))})
		gs.check(0.1)
	var deck = ex.node
	ok(gs.step() == "shop" and gs.on_deck(), tag + "the main deck starts the shopping (%s)" % gs.step())
	if not gs.on_deck():
		return
	ok(gs.shop_list().size() >= 2, tag + "the station has shops to show (%d)" % gs.shop_list().size())
	gs.check(0.1)
	for z in gs.shop_list():
		ok(gs.marker_target().size() == 2, tag + "the way to the next shop is marked")
		if deck.zone_floor(z) != deck.fl:
			deck.fl = deck.zone_floor(z)
		deck.player.p = deck.shop_rect(z).get_center()
		gs.check(0.1)
		gs.check(0.1)
	ok(gs.shops_left().is_empty() and gs.step() == "shop", tag + "looking round the shops is not enough: buy something")
	g.S.credits = float(g.S.credits) - 120.0
	gs.check(0.1)
	ok(bool(gs.st().bought) and gs.step() == "next" and gs.act_text("next") == "Take the job", tag + "buying one thing ends the shopping with the next job (%s)" % gs.step())
	if bi != 0:
		gs.skip()
		ok(g.first_ship.complete(), tag + "skipping the rest hands you the finished ship")
		ex._unmount()
		return
	for i in range(1, 5):
		_guided_part(i, tag)
	ok(gs.step() == "careers", tag + "with the last part on comes what to do next (%s)" % gs.step())
	ok(gs.career_row.visible and gs.career_row.get_child_count() == gs.CAREERS.size() and gs.act_text("careers") == "Open contracts", tag + "one button per career, plus Open contracts")
	gs.pick_career("trade")
	ok(not gs.active() and not bool(gs.st().skipped) and g.ui.win.visible and str(g.ui.tab) == "trade", tag + "picking a career finishes it and opens its app")
	g.ui.close()
	if ex.node != null:
		ex._unmount()

## One of the later opening jobs, from the station's hangar and back to it.
func _guided_part(i: int, tag: String):
	var gs = g.guided
	var ex = g.exchange
	var jk := str(gs.next_job().key)
	tag += "job %d (%s): " % [i + 1, jk]
	if jk == "dock":
		ok(gs.step() == "range" and not gs.take_job("dock") and gs.job().is_empty(), tag + "no fight before the lesson (%s)" % gs.step())
		ex.node.player.seated = false
		ok(gs.act_text("range") == "Skip the lesson" and gs.marker_target().size() == 2, tag + "the way home is marked, and it can be skipped")
		gs._act()
		ok(gs.step() == "next", tag + "after it the job is there (%s)" % gs.step())
	gs._act()
	ok(gs.step() in ["board", "launch"] and str(gs.job().get("starter", "")) == jk and gs.earns().contains(str(g.first_ship.PARTS[i][1]).to_lower()), tag + "the card's button takes it (%s)" % gs.step())
	if ex.node != null and gs.on_deck():
		ok(gs.marker_target().size() == 2, tag + "the way back to the ship is marked")
		ex._swap(ex.HANGAR, ex.node.opts)
	ex.node.arrive = -1.0
	ex.node.player.seated = false
	gs.check(0.1)
	ok(str(gs.marker_target()[1]) == "PILOT SEAT", tag + "the pilot seat is marked in the station's hangar")
	ex.node.player.seated = true
	gs.check(0.1)
	ok(gs.step() == "launch", tag + "the seat offers the launch (%s)" % gs.step())
	ex._unmount()
	gs.check(0.1)
	ok(gs.step() == "job", tag + "out in space the job is on, without the flight lesson (%s)" % gs.step())
	gs.check(1.0)
	_guided_job(gs, gs.job(), jk)
	ok(gs.step() == "station" and gs.jobs_done() == i + 1 and g.first_ship.stage() == i, tag + "it is done and its part is waiting (%s)" % gs.step())
	g.S.player = gs.station_port().p
	g.S.velocity = Vector2.ZERO
	g.interact.use()
	gs.check(0.1)
	if ex.node != null and "arrive" in ex.node:
		ex.node.arrive = -1.0
	gs.check(0.1)
	gs.check(0.1)
	ok(g.first_ship.stage() == i + 1 and gs.step() == ("careers" if i == 4 else "range" if i == 2 else "next"), tag + "docking fits it (%s, %d parts)" % [gs.step(), g.first_ship.stage()])

## The first spot within r of `to` that can be walked to from `from`
## (Vector2.INF when there is none).
func _guided_reach(room, from: Vector2, to: Vector2, r: float) -> Vector2:
	const STEP := 12.0
	var rid = room.room_at(to).get("id", -1)
	var open := [Vector2i.ZERO]
	var seen := {Vector2i.ZERO: true}
	var i := 0
	while i < open.size() and i < 60000:
		var c: Vector2i = open[i]
		i += 1
		var p := from + Vector2(c) * STEP
		if p.distance_to(to) < r and room.room_at(p).get("id", -1) == rid:
			return p
		for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var q: Vector2i = c + d
			if not seen.has(q):
				seen[q] = true
				if not room.blocked(from + Vector2(q) * STEP, 6.0):
					open.append(q)
	return Vector2.INF

func _board_job(fac: String, kind: String, tier := 0, rep := 20.0) -> Dictionary:
	var o := {"id": 90000 + g.S.contracts.active.size(), "faction": fac, "kind": kind, "tier": tier, "res": -1, "n": 0, "planet": -1,
		"text": "test job", "reward": {"credits": 0.0, "rp": 0.0, "bp": 0, "items": {}, "rep": rep}}
	g.S.contracts.active.append(o)
	return o

func test_reputation_v26():
	var rp = g.reputation
	var law = g.law
	ok(rp.keys().size() == 3 and rp.keys().has("concord") and not rp.keys().has("gov"), "one ladder: only the factions have a reputation (the divisions are Concord bodies)")
	# named ranks on both scales
	g.S.standing["concord"] = 20.0
	ok(rp.rank_name("concord") == "Friendly", "standing 20 is Friendly")
	g.S.standing["concord"] = 55.0
	ok(rp.rank_name("concord") == "Trusted", "standing 55 is Trusted")
	g.S.standing["concord"] = 85.0
	ok(rp.rank_name("concord") == "Honoured" and g.factions.tier("concord") == "Honoured", "standing 85 is Honoured")
	g.S.standing["rust"] = -60.0
	ok(rp.rank_name("rust") == "Hostile" and g.combat.hostile("rust", "you"), "Hostile factions attack on sight")
	g.S.standing["rust"] = 0.0
	g.S.standing["concord"] = 55.0
	ok(g.jobs.tier_unlocked("concord") == 3, "Trusted Concord standing opens Veteran Concord work")
	g.S.standing["concord"] = 85.0
	ok(rp.progress("concord") >= 0.0 and rp.progress("concord") <= 1.0 and rp.next_text("concord") == "Top rank", "progress toward the next rank")
	# missions award the issuer and cost the faction they hurt
	g.S.standing["concord"] = 0.0
	g.S.standing["vharr"] = -40.0
	var o := _board_job("concord", "jumpers")
	g.economy.complete(o)
	ok(is_equal_approx(g.factions.standing("concord"), 6.0), "a board mission raises the issuer's standing")
	ok(g.factions.standing("vharr") < -40.0, "a bounty on Vharr raiders costs Vharr standing")
	var c0: float = g.factions.standing("concord")
	g.orgs.st().rep["kma"] = 0.0
	var o2 := _board_job("concord", "deliver", 0, 18.0)
	o2.org = "kma"
	g.economy.complete(o2)
	ok(is_equal_approx(g.orgs.value("kma"), 18.0) and is_equal_approx(g.factions.standing("concord"), c0 + 3.0), "a Concord body's mission pays its own score and Concord standing")
	var gov0: float = g.factions.standing("concord")
	var rust0: float = g.factions.standing("rust")
	g.bus.emit_event("contract", {"id": "merc:1", "kind": "escort", "state": "done", "wi": 0})
	ok(g.factions.standing("concord") > gov0 and g.factions.standing("rust") == rust0, "an escort raises the station owner's rep; the pirates it beats are not Clan ships")
	gov0 = g.factions.standing("concord")
	g.bus.emit_event("contract", {"id": "merc:2", "kind": "escort", "state": "failed", "wi": 0})
	ok(g.factions.standing("concord") < gov0, "a failed contract costs rep")
	rust0 = g.factions.standing("rust")
	gov0 = g.factions.standing("concord")
	g.bus.emit_event("contract", {"id": "haul:1", "kind": "haul", "state": "done", "wi": 0, "hidden": true})
	ok(g.factions.standing("rust") > rust0 and g.factions.standing("concord") == gov0, "a smuggling run earns Clan rep; the law minds only what it catches (6.6)")
	rust0 = g.factions.standing("rust")
	g.bus.emit_event("contract", {"id": "ground:g1", "kind": "ground", "state": "done", "wi": 0, "illegal": false, "foe": "rust"})
	ok(g.factions.standing("rust") == rust0, "an on-foot job against Clan outcasts costs no Clan rep")
	ok(not rp.st().log.is_empty(), "rep changes are logged for the Reputation panel")
	# job lines and tier unlocks
	g.S.standing["concord"] = 20.0
	var ids: Array = []
	for ln in rp.open_lines():
		ids.append(str(ln.id))
	ok(ids.has("concord_relic") and not ids.has("concord_purge"), "Friendly opens a faction's first job line")
	g.S.standing["concord"] = 55.0
	ids.clear()
	for ln in rp.open_lines():
		ids.append(str(ln.id))
	ok(ids.has("concord_purge") and not ids.has("concord_vanguard"), "Trusted opens the second")
	g.S.standing["concord"] = 85.0
	var lined: Dictionary = {}
	for i in range(300):
		var oo: Dictionary = g.economy.make_contract()
		if not oo.is_empty() and str(oo.get("line", "")) != "":
			lined = oo
			break
	ok(not lined.is_empty() and str(lined.text).contains(":") and rp.line_def(str(lined.line)).fac == str(lined.faction), "the board posts faction job lines")
	if not lined.is_empty():
		var before: float = rp.value(str(lined.faction))
		g.S.contracts.active.append(lined)
		g.economy.complete(lined)
		ok(rp.value(str(lined.faction)) > before and int(rp.st().lines_done) == 1, "a job line pays extra rep")
	# station discounts through the purchase path
	ok(rp.station_faction(0) == "concord" and rp.station_faction(2) == "concord" and rp.law_faction(0) == "concord", "stations have owners and space has a law")
	g.orgs.st().rep["halvorsen"] = 0.0
	g.S.standing["concord"] = 20.0
	ok(is_equal_approx(rp.discount(0), 0.03), "Friendly: 3% off at their stations")
	g.S.standing["concord"] = 55.0
	ok(is_equal_approx(rp.discount(0), 0.06), "Trusted: 6% off")
	g.S.standing["concord"] = 85.0
	ok(is_equal_approx(rp.discount(0), 0.10), "Honoured: 10% off")
	g.travel(0)
	var items = preload("res://src/stations/shop_items.gd").new(g)
	var missile := {"kind": "missile", "key": ""}
	ok(is_equal_approx(float(items.info(missile).price), roundf(items.MISSILE_PRICE * 0.9)), "shop prices show the discount")
	g.S.credits = 1000.0
	var m0 := int(g.pilot.st().missiles)
	ok(items.buy(missile) and is_equal_approx(float(g.S.credits), 1000.0 - items.MISSILE_PRICE * 0.9) and int(g.pilot.st().missiles) == m0 + 1, "buying charges the discounted price")
	g.S.credits = items.MISSILE_PRICE * 0.9 + 1.0
	ok(items.buy(missile), "the discounted price is all you need to afford it")
	g.S.player = Vector2(9000, 0)
	var far: float = g.hull_cost(1)
	g.S.player = Vector2(0, 60)
	ok(g.fuel.at_station() and absf(g.hull_cost(1) - far * 0.9) <= 2.0, "ships are discounted when you are docked (%d vs %d)" % [int(g.hull_cost(1)), int(far)])
	# Hostile: refused service and no work
	g.S.standing["concord"] = -60.0
	g.S.credits = 1000.0
	ok(rp.refusal() != "" and str(items.info(missile).lock) != "" and not items.buy(missile) and float(g.S.credits) == 1000.0, "a Hostile owner refuses service")
	ok(str(items.info({"kind": "missions", "key": "legal"}).lock) != "", "and its contract board is closed to you")
	var gov_jobs := 0
	for i in range(60):
		var oo2: Dictionary = g.economy.make_contract()
		if not oo2.is_empty() and str(oo2.faction) == "concord":
			gov_jobs += 1
	ok(gov_jobs == 0, "Hostile factions post you no missions")
	# crimes cost rep, and a high crime stat caps lawful rep
	g.S.standing["concord"] = 55.0
	g.S.standing["rust"] = 0.0
	law.on_crime({"kind": "assault", "wi": 0, "p": Vector2.ZERO, "witnessed": true, "victim": "rust"})
	ok(g.factions.standing("concord") < 55.0 and g.factions.standing("rust") < 0.0, "a crime costs rep with the law and with the victim")
	law.set_wanted(0, 0)
	g.S.standing["concord"] = 85.0
	law.set_wanted(0, 3)
	ok(rp.rank("concord") == 2 and rp.capped("concord") and g.jobs.tier_unlocked("concord") == 1, "wanted 3 caps lawful rep at Neutral")
	ok(not rp.capped("rust"), "the Clans don't care about your record")
	law.set_wanted(0, 2)
	ok(rp.rank("concord") == 3, "wanted 2 caps it at Friendly")
	law.set_wanted(0, 0)
	ok(rp.rank("concord") == 5, "a clean record lifts the cap")
	# old saves
	var old := {"rep": {"gov": 99999.0, "corp": 120.0, "sci": -50.0}, "standing": {"concord": 10.0},
		"contracts": {"offers": [{"id": 1, "faction": "sci", "kind": "salvage"}], "active": [{"id": 2, "faction": "rust", "kind": "deliver"}]},
		"reputation": {"log": [{"key": "guild", "d": 12.0, "why": "mission"}]}}
	rp.store_migrate(old, 12)
	ok(not old.has("rep") and float(old.orgs.rep.kma) == 900.0 and float(old.orgs.rep.halvorsen) == 120.0 and float(old.orgs.rep.meridian) == -50.0, "old division rep becomes each Concord body's own score")
	ok(float(old.standing.concord) >= 80.0, "the best division rank carries to Concord standing (Honoured)")
	ok(str(old.contracts.offers[0].faction) == "concord" and str(old.contracts.offers[0].org) == "meridian" and str(old.contracts.active[0].faction) == "rust", "division offers become Concord work for its body")
	ok(str(old.reputation.log[0].key) == "concord" and is_equal_approx(float(old.reputation.log[0].d), 2.0), "and the change log follows")
	var old2 := {"rep": {"gov": 40.0}, "standing": {"concord": 30.0}}
	rp.store_migrate(old2, 12)
	ok(float(old2.standing.concord) == 30.0, "a low division rank never lowers Concord standing")
	g.S.standing["concord"] = 60.0
	ok(g.factions.tier("concord") == "Trusted", "an old Allied standing reads as Trusted")
	# the UI pages build
	var box := VBoxContainer.new()
	preload("res://src/ui/win_reputation.gd").new(g.ui).build(box)
	ok(box.find_children("*", "PanelContainer", true, false).size() > 10, "the Reputation panel lists factions, ranks and unlocks")
	box.free()
	var CP = preload("res://src/stations/char_panels.gd")
	var desk = CP.LawDesk.new(g, null)
	ok(desk.box.get_child_count() >= 1, "the Security office panel builds")
	desk.pick_tab("standing")
	ok(desk.box.get_child_count() > 3, "its Standing tab lists every faction")
	desk.free()
	ok(I_zone("law") >= 0, "the concourse has a Security office")
	g.orgs.st().rep.clear()
	g.S.standing["concord"] = 20.0
	g.S.contracts.active.clear()

func I_zone(id: String) -> int:
	return preload("res://src/stations/shop_items.gd").zone_index(id)

func test_bounty_hunters():
	var law = g.law
	g.travel(0)
	var w: Dictionary = g.S.worlds[0]
	w.warships = []
	# packs scale with the crime stat
	ok(law.hunter_party(1).is_empty(), "crime stat 1: no hunters")
	ok(law.hunter_party(2).size() == 1 and str(law.hunter_party(2)[0][0]) == "fighter", "crime stat 2: a lone fighter")
	ok(law.hunter_party(3).size() == 2, "crime stat 3: a pair")
	var p4: Array = law.hunter_party(4)
	ok(p4.size() == 3 and str(p4[0][0]) == "corvette" and bool(p4[0][2]), "crime stat 4: a licensed pack led by a corvette")
	var p5: Array = law.hunter_party(5)
	ok(p5.size() == 4 and str(p5[0][0]) == "gunship", "crime stat 5: a hunter wing with a gunship")
	ok(law.HUNTER_CHANCE[2] < law.HUNTER_CHANCE[5] and law.HUNTER_EVERY[2].x > law.HUNTER_EVERY[5].x, "higher crime stats bring hunters more often")
	g.S.player = Vector2(1500, 0)
	law.set_wanted(0, 1)
	law.hunter_t = 0.0
	_law_step()
	ok(law.hunters_here(w) == 0, "no hunters at crime stat 1")
	law.set_wanted(0, 5)
	law.hunter_t = 0.0
	_law_step()
	ok(law.hunters_here(w) == 4, "a full hunter wing launches at crime stat 5")
	var foe := false
	for o in w.warships:
		if o.get("hunter", false):
			foe = g.combat.foe_of_player(o)
	ok(foe and law.bounty_on_you() == 5.0 * law.BOUNTY_PER_LEVEL, "hunters attack you for the bounty")
	# they follow you across a jump, after a delay, for a few hops
	g.travel(1)
	g.bus.emit_event("location_entered", {"wi": 1, "site": "", "how": "jump"})
	ok(law.pursuit_pending() and law.hunters_here(w) == 0 and law.hud_text().contains("HUNTERS"), "hunters alive when you jump track you")
	var w1: Dictionary = g.S.worlds[1]
	w1.warships = []
	_law_step()
	ok(law.hunters_here(w1) == 0, "they are not there at once")
	law.st().pursuit.at = float(g.S.play_time) - 1.0
	_law_step()
	ok(law.hunters_here(w1) == 4 and not law.pursuit_pending(), "they arrive after the pursuit delay")
	for o in w1.warships:
		o.hops = law.PURSUIT_HOPS
	g.travel(0)
	g.bus.emit_event("location_entered", {"wi": 0, "site": "", "how": "jump"})
	ok(not law.pursuit_pending() and law.hunters_here(w1) == 0, "after a few jumps they lose the trail")
	w1.warships = []
	# killing a hunter: a crime only when the hunter was licensed, in lawful space
	w.warships = []
	law.set_wanted(0, 3)
	var free_h: Array = law.spawn_hunters(0, [["fighter", "rust", false]])
	free_h[0].by_player = true
	g.combat.destroy(0, free_h[0])
	ok(law.wanted(0) == 3 and int(law.st().hunters_killed) >= 1, "shooting down a freelance hunter is no crime")
	var lic: Array = law.spawn_hunters(0, [["interceptor", "concord", true]])
	lic[0].by_player = true
	g.combat.destroy(0, lic[0])
	ok(law.wanted(0) == 4, "killing a licensed hunter in lawful space raises your crime stat")
	var outer_si: int = g.universe.first_of_security("outer")
	var owi := int(g.db.systems[outer_si].first)
	g.bus.emit_event("ship_destroyed", {"who": "concord", "cls": "interceptor", "p": Vector2.ZERO, "wi": owi, "by": "you", "hunter": true, "licensed": true})
	ok(law.wanted(outer_si) == 0, "in the Outer Rim nobody reports it")
	# hunters stand down when the bounty is gone
	law.spawn_hunters(0, [["fighter", "rust", false]])
	law.set_wanted(0, 0)
	_law_step()
	ok(law.hunters_here(w) == 0 and law.bounty_on_you() == 0.0, "hunters stand down once your record is clear")
	w.warships = []
	# fines below prison level are paid off at a station
	law.on_crime({"kind": "reckless", "wi": 0, "p": Vector2.ZERO, "witnessed": true})
	law.set_wanted(0, 2)
	var cost: float = law.record_cost(0)
	ok(is_equal_approx(cost, 150.0 + 2.0 * law.settle_fee()), "the record costs its fines plus a settlement per wanted level")
	g.S.credits = 100.0
	ok(not law.pay_record() and law.pay_lock() != "", "you need the credits to pay")
	g.S.credits = 10000.0
	ok(law.pay_record() and law.wanted(0) == 0 and law.fines(0) == 0.0 and is_equal_approx(float(g.S.credits), 10000.0 - cost), "paying fines clears your record")
	law.set_wanted(0, 3)
	ok(not law.pay_record(0) and law.wanted(0) == 3, "prison-level warrants can't be paid off")
	law.set_wanted(0, 0)
	law.on_crime({"kind": "trespass", "wi": 0, "p": Vector2.ZERO, "witnessed": true})
	for i in range(3):
		law.st().fines["0"].since = float(g.S.play_time) - law.FINE_GRACE - 1.0
		_law_step()
	ok(law.wanted(0) == law.MAX_FINE_WANTED and law.fines(0) > 0.0, "unpaid fines grow into a warrant (up to level 2)")
	law.pay_record()
	# caught at a station: arrest
	law.set_wanted(0, 3)
	g.S.player = Vector2(0, 60)
	ok(g.fuel.at_station(), "parked at the station")
	law.on_dock()
	ok(law.in_prison() and is_equal_approx(law.sentence(), float(law.SENTENCE[3])), "docking with a prison-level warrant gets you arrested")
	# serving time: resting runs the clock faster
	var left: float = law.sentence()
	law.set_rest(true)
	law.step(10.0, false)
	ok(is_equal_approx(law.sentence(), left - 10.0 * law.REST_SPEED), "resting in your cell runs the sentence faster")
	law.set_rest(false)
	# a break that runs out of time: recaptured, longer sentence
	ok(law.foot_escape() and law.breaking() and g.ship.border() > law.YARD_RADIUS, "the break opens the yard")
	var guards := 0
	for o in g.world().warships:
		if o.get("prison_guard", false):
			guards += 1
	ok(guards == law.BREAK_GUARDS, "guards launch after you")
	left = law.sentence()
	law.st().prison.brk.t = 0.05
	law.step(0.1, false)
	ok(law.in_prison() and not law.breaking() and is_equal_approx(law.sentence(), left * law.RECAPTURE_MULT), "run out of time and you are recaptured with a longer sentence")
	var guards2 := 0
	for o in g.world().warships:
		if o.get("prison_guard", false):
			guards2 += 1
	ok(guards2 == 0 and g.ship.border() == law.YARD_RADIUS, "the guards stand down and the yard closes")
	# shot down mid-break: recaptured too
	law.foot_escape()
	g.pilot.die("concord")
	ok(law.in_prison() and not law.breaking() and not g.pilot.claim_pending(), "shot down during a break: back in the yard")
	# serving the sentence out
	law.st().prison.left = 0.5
	law.step(1.0, false)
	ok(not law.in_prison() and law.max_wanted() == 0, "serving the sentence frees you")
	g.travel(0)
	# surrender: a shorter sentence
	law.set_wanted(0, 4)
	ok(law.surrender() and law.in_prison() and is_equal_approx(law.sentence(), float(law.SENTENCE[4]) * law.SURRENDER_CUT), "surrendering cuts the sentence by a quarter")
	law.st().prison.left = 0.1
	law.step(1.0, false)
	ok(not law.in_prison(), "free again")
	g.travel(0)
	g.S.worlds[0].warships = []

## v0.26 (#63): crafting. Blueprints drop and unlock, the bench uses
## materials and bench time, mods apply and are capped, munitions fire,
## meals buff, and making things costs 60-90% of buying them.
func craft_fill(cr, b: Dictionary):
	var m: Dictionary = cr.mats_for(b)
	for r in m:
		g.S.stock[int(r)] = int(m[r])

func test_crafting_v26():
	var cr = g.crafting
	var Refit = g.ship.Refit
	ok(cr != null and cr.bps().size() >= 30, "crafting: blueprints load from content (%d)" % cr.bps().size())
	var kinds := {}
	for b in cr.bps():
		kinds[str(b.kind)] = int(kinds.get(str(b.kind), 0)) + 1
	ok(int(kinds.get("mod", 0)) >= 18 and int(kinds.get("weapon", 0)) >= 3 and int(kinds.get("munition", 0)) >= 4 and int(kinds.get("meal", 0)) >= 4, "mods in three grades, unique weapons, munitions and meals %s" % str(kinds))
	var starters_ok := true
	for k in cr.data().starter:
		starters_ok = starters_ok and cr.has(str(k))
	ok(starters_ok and not cr.has("gun_arc9") and not cr.has("mod_rate_3"), "a new pilot starts with a few basic blueprints only")
	# an older save gains the store with the starters
	var old := {"credits": 1.0, "worlds": g.S.worlds}
	g.stores.migrate(old, 9)
	ok(old.has("crafting") and (old.crafting.bps as Dictionary).has("mun_missile") and (old.crafting.queue as Array).is_empty(), "older saves gain the crafting store")
	# ---- blueprint drops
	var k: String = cr.roll("vault", 3, 1.0)
	ok(k != "" and cr.has(k) and (cr.bp(k).sources as Array).has("vault"), "a vault drops a blueprint it can carry (%s)" % k)
	ok(not cr.pool("vault", 3).has(k), "an owned blueprint leaves the drop pool")
	ok(cr.roll("boss", 3, 0.0) == "", "a failed roll drops nothing")
	ok(cr.pool("derelict", 1).all(func(x): return int(cr.bp(x).tier) <= 1) and not cr.pool("derelict", 1).is_empty(), "low-tier sources give low-tier blueprints")
	ok(cr.pool("vault", 3).all(func(x): return str(cr.bp(x).kind) != "weapon") and cr.of_kind("weapon").is_empty(), "the unique guns are won from named bosses, not built from vault blueprints (bosses.gd)")
	var mp: Array = g.goals.blueprint_pool(2)
	ok(not mp.is_empty() and g.goals.grant_blueprint(str(mp[0]), "test") and cr.has(str(mp[0])), "Elite missions carry crafting blueprints and grant them")
	var o := {"tier": 2}
	var rw := {}
	g.jobs.maybe_blueprint(o, rw)
	ok(rw.has("blueprint") and not cr.bp(str(rw.blueprint)).is_empty(), "the mission board puts a crafting blueprint in Elite rewards")
	var parts0 := 0
	for i in range(g.S.stock.size()):
		parts0 += int(g.S.stock[i])
	cr.salvage_parts(4, 1.0)
	var parts1 := 0
	for i in range(g.S.stock.size()):
		parts1 += int(g.S.stock[i])
	ok(parts1 > parts0, "hulks and wrecks give parts for the bench")
	# selling: basic blueprints only, at station fabricators
	for n in [1, 2, 3]:
		cr.st().bps.erase("mod_rate_%d" % n)
	g.S.credits = 1000000.0
	ok(cr.buy_lock("mod_rate_1", "workshop") != "", "blueprints are sold at station fabricators only")
	ok(cr.buy("mod_rate_1", "station") and cr.has("mod_rate_1") and float(g.S.credits) < 1000000.0, "buy a basic blueprint at a fabricator")
	ok(not cr.buy("gun_arc9", "station") and not cr.buy("mod_speed_3", "station"), "unique and high-grade blueprints are never sold")
	var shop = load("res://src/stations/shop_items.gd").new(g)
	ok(shop.stock("ordnance").any(func(it): return str(it.kind) == "fabricator") and str(shop.info({"kind": "fabricator", "key": ""}).verb) == "Use", "the Ordnance Depot has a fabricator bench")
	# ---- ship mods
	var hid := int(g.S.hull_id)
	cr.st().fitted = {}
	cr.st().queue = []
	g.S.mods = {}
	g.ship.compute()
	var top0 := float(g.ship.st.top)
	# the bench starts at Mk I, and a Mk II goes onto the Mk I that is fitted
	cr.st().bench = 1
	for n in [1, 2, 3]:
		cr.st().bps.erase("mod_speed_%d" % n)
	cr.unlock("mod_speed_2")
	ok(cr.has("mod_speed_1") and not cr.has("mod_speed_3"), "a Mk II blueprint teaches the Mk I it is built on")
	craft_fill(cr, cr.bp("mod_speed_1"))
	ok(cr.craft("mod_speed_1", "ship"), "a ship's bench makes a Mk I")
	cr.step(1000.0)
	var b2: Dictionary = cr.bp("mod_speed_2")
	craft_fill(cr, b2)
	ok(cr.mk_cap("ship") == 1 and cr.mk_cap("station") == 2 and cr.lock("mod_speed_2", "ship") != "" and cr.lock("mod_speed_2", "station") == "" and cr.lock("mod_speed_2", "workshop").contains("arm"), "a ship's bench stops at Mk I, a fabricator at Mk II, your bench needs a second arm")
	var arm: Dictionary = cr.bench_next()
	for r in arm.mats:
		g.S.stock[int(r)] = int(arm.mats[r])
	g.S.credits = float(arm.cost)
	ok(cr.bench_upgrade() and cr.bench_level() == 2 and float(g.S.credits) == 0.0 and int(g.S.stock[int(arm.mats.keys()[0])]) == 0, "a second arm costs credits and materials")
	ok(not cr.bench_upgrade(), "no third arm without paying for it")
	craft_fill(cr, b2)
	ok(cr.lock("mod_speed_2", "galley") != "", "mods aren't made at a galley")
	ok(cr.craft("mod_speed_2", "workshop"), "craft a speed mod at the workshop")
	var used := true
	for r in cr.mats_for(b2):
		used = used and int(g.S.stock[int(r)]) == 0
	ok(used, "crafting uses the materials")
	ok(cr.mod_mk(hid, "speed") == 1 and not cr.current_job().is_empty(), "it takes bench time")
	cr.step(cr.craft_time(b2) + 0.5)
	ok(cr.mod_mk(hid, "speed") == 2 and cr.current_job().is_empty(), "the mod is fitted when the job is done")
	ok(absf(float(g.ship.st.top) / top0 - 1.08) < 0.001, "Mk II adds 8%% top speed (%.3f)" % (float(g.ship.st.top) / top0))
	ok(cr.lock("mod_speed_1", "workshop").contains("already"), "a lower grade can't replace a better one")
	cr.unlock("mod_speed_3")
	craft_fill(cr, cr.bp("mod_speed_3"))
	ok(not cr.craft("mod_speed_3", "station") and not cr.craft("mod_speed_3", "workshop"), "Mk III needs a bench with three arms")
	cr.st().bench = 3
	ok(cr.craft("mod_speed_3", "workshop"), "build it up to Mk III at home")
	cr.step(1000.0)
	ok(absf(Refit.mult(g.S, hid, "speed") - 1.12) < 0.0001, "Mk III is the best: +12%")
	g.S.mods = {str(hid): ["thrusters"]}
	ok(absf(Refit.mult(g.S, hid, "speed") - 1.12) < 0.0001, "a bought refit mod and a crafted one don't stack")
	g.S.mods = {}
	# the finish: a metal of your choice, and a second one for the metal alone
	ok(cr.mod_fin(hid, "speed") == "titanium" and absf(Refit.mult(g.S, hid, "hull") - 1.04) < 0.0001, "titanium adds 4% hull to a Mk III")
	ok(cr.lock("mod_speed_3", "workshop").contains("already"), "the same finish twice does nothing")
	cr.pick_fin("cobalt")
	var fm: Dictionary = cr.mats_for(cr.bp("mod_speed_3"))
	ok(fm.size() == 1 and fm.has(cr.res_index("Cobalt")), "a new finish takes only its metal")
	craft_fill(cr, cr.bp("mod_speed_3"))
	ok(cr.craft("mod_speed_3", "workshop") and cr.remove_lock(hid, "speed") != "", "a mod on the bench can't be taken apart")
	cr.step(1000.0)
	ok(Refit.mult(g.S, hid, "hull") == 1.0 and absf(Refit.mult(g.S, hid, "turn") - 1.04) < 0.0001 and absf(Refit.mult(g.S, hid, "speed") - 1.12) < 0.0001, "cobalt swaps the hull for agility")
	cr.pick_fin("titanium")
	# slots: class S has two
	craft_fill(cr, cr.bp("mod_mining_1"))
	ok(cr.craft("mod_mining_1", "workshop"), "a second mod on another stat")
	cr.step(1000.0)
	craft_fill(cr, cr.bp("mod_rate_1"))
	ok(cr.slots(hid) == 2 and cr.lock("mod_rate_1", "workshop").contains("slots"), "slots are limited: no third mod on a small hull")
	var steel0 := int(g.S.stock[cr.res_index("Steel")])
	ok(cr.remove_mod(hid, "mining") and cr.lock("mod_rate_1", "workshop") == "", "taking a mod apart frees its slot")
	ok(int(g.S.stock[cr.res_index("Steel")]) == steel0 + 2, "and gives back half of what it took")
	var dps0: float = g.ship.gun_dps(g.ship.guns(), "fighter")
	var cap0 := int(g.ship.st.cap)
	ok(cr.craft("mod_rate_1", "workshop"), "craft a fire-control tune")
	cr.step(1000.0)
	ok(absf(g.ship.gun_dps(g.ship.guns(), "fighter") / maxf(0.001, dps0) - 1.05) < 0.001, "Mk I fire rate: +5% gun output")
	ok(int(g.ship.st.cap) == cap0, "a stat you didn't mod stays put")
	var capped := true
	for stat in ["rate", "speed", "turn", "regen", "cargo", "mining", "hull", "guns"]:
		capped = capped and Refit.mult(g.S, hid, stat) <= 1.1601
	ok(capped, "no stat goes past +12% from a mod and what finishes add")
	ok(["speed", "cargo", "guns", "rate", "mining"].all(func(s): return Refit.finish_k(g.S, hid, s) == 0.0), "finishes only touch hull, agility and shields: the rest multiplies with ship upgrades")
	var big := -1
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).get("cls", "")) == "L":
			big = i
	ok(big >= 0 and cr.slots(big) == 3 and int(cr.mats_for(cr.bp("mod_rate_1"), big).values()[0]) > int(cr.mats_for(cr.bp("mod_rate_1"), hid).values()[0]), "bigger hulls get more slots and their mods take more material")
	g.purchases.refit.strip(hid)
	ok(cr.fitted(hid).is_empty(), "a lost hull takes its crafted mods with it")
	# ---- balance: crafting vs buying
	var by_cls := {}
	for i in range(g.db.data.HULLS.size()):
		by_cls[str(g.db.hull(i).get("cls", "S"))] = i
	var bad := []
	var n_checks := 0
	for b in cr.bps():
		for c in by_cls:
			var sp: float = cr.shop_price(b)
			if sp <= 0.0:
				continue
			n_checks += 1
			var r: float = cr.cost_ratio(b, int(by_cls[c]))
			if r < 0.6 or r > 0.9:
				bad.append("%s %s %.2f" % [str(b.key), c, r])
	ok(n_checks >= 50 and bad.is_empty(), "making costs 60-90%% of buying (%d checks) %s" % [n_checks, str(bad)])
	ok(cr.shop_price(cr.bp("mod_speed_2")) == 0.0 and cr.shop_price(cr.bp("mun_missile")) == 2.0 * g.pilot.MISSILE_PRICE, "nobody sells mods; missiles compare with the shop's price")
	ok(cr.of_kind("weapon").all(func(b): return cr.shop_price(b) == 0.0 and g.personal.WEAPONS[str(b.gun)].get("rare", false)), "unique weapons are craft-only")
	# an older save: mods without a finish keep their grade, and the bench theirs
	var olds := {"credits": 1.0, "worlds": g.S.worlds, "crafting": {"bps": {}, "fitted": {"0": {"speed": 3}}, "queue": []}}
	g.stores.migrate(olds, 9)
	ok(int(olds.crafting.bench) == 3 and int(olds.crafting.fitted["0"].speed) == 3, "an older save with a Mk III keeps a bench that makes them")
	# ---- taking gear apart
	g.gear.rack().clear()
	g.gear.rack().append_array([{"key": "rifle", "r": 2}, {"key": "arc9", "r": 0}])
	g.personal.grant("legs", "marine")
	g.personal.grant("helmet", "ram")
	var ids: Array = cr.apart.items("ship").map(func(q): return str(q.id))
	ok(ids.has("gun:ship:0") and not ids.has("gun:ship:1") and ids.has("suit:legs:marine"), "spare guns and armour can go in, a boss's gun can't")
	var worth_bad := []
	for q in cr.apart.items("ship"):
		var v := 0.0
		for r in q.back:
			v += float(g.db.res(int(r)).value) * int(q.back[r])
		if not q.suit.is_empty() and v > maxf(60.0, 0.31 * float(g.personal.catalogue(str(q.suit.keys()[0]))[q.suit.values()[0]].price)):
			worth_bad.append(q.id)
	ok(worth_bad.is_empty(), "armour never gives back more than a share of its price %s" % str(worth_bad))
	var mach := int(g.S.stock[cr.res_index("Machinery")])
	ok(cr.apart.take("gun:ship:0", "ship") and g.gear.rack().size() == 1 and int(g.S.stock[cr.res_index("Machinery")]) > mach, "taking a gun apart uses it up and gives materials")
	var horns: int = cr.loot_have("horn")
	ok(cr.apart.take("suit:helmet:ram", "ship") and not g.personal.owns("helmet", "ram") and cr.loot_have("horn") == horns + 3, "hide armour gives half its hides back")
	g.gear.rack().clear()
	# ---- unique weapons
	cr.unlock("gun_caromel")
	craft_fill(cr, cr.bp("gun_caromel"))
	ok(cr.lock("gun_caromel", "galley") != "" and cr.craft("gun_caromel", "ship"), "craft a ricochet pistol at your ship's bench")
	cr.step(1000.0)
	ok(cr.owns_gun("caromel") and cr.lock("gun_caromel", "ship").contains("already"), "you get the gun, one of each")
	ok(not g.personal.buy_gun("caromel") and not shop.stock("guns").any(func(it): return str(it.kind) == "gun" and str(it.key) == "caromel"), "unique guns aren't sold")
	# behaviours, on foot in a site
	var gr = g.ground
	gr.abandon()
	var m: Dictionary = t.wreck_job()
	m.tier = 1      # Easy: the starter ship can take it
	m.type = "clear"
	m.wi = int(g.S.current)
	gr.accept(str(m.id))
	gr.board()
	var room = g.scenes.mode_node
	ok(room != null and room.has_method("shoot_at"), "board a site to try the guns")
	if room != null:
		var e: Dictionary = room.enemies[0]
		for en in room.enemies:
			en.hp = 9999.0
		g.personal.st().guns = [{"key": "arc9", "r": 0}]
		g.personal.st().gun = 0
		g.personal.st().fed = 0.0
		room.player.p = e.p + Vector2(40, 0)
		room.player.reload = 0.0
		room.player.ammo = 8
		room.bullets = []
		room.player.last_shot = room.t - 5.0
		room.shoot_at(e.p)
		var full := float(room.bullets[0].dmg) if not room.bullets.is_empty() else 0.0
		room.bullets = []
		room.shoot_at(e.p)
		var cold := float(room.bullets[0].dmg) if not room.bullets.is_empty() else 0.0
		ok(full > 60.0 and absf(cold - 30.0) < 0.01 and int(room.bullets[0].get("pierce", 0)) == 2, "Arc-9: a charged shot hits 2.2x and slugs pierce (%.0f / %.0f)" % [full, cold])
		for en in room.enemies:
			en.dead = true
		# ricochet: a round fired at a wall comes back
		var p0: Vector2 = room.player.p
		var dirs := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
		var bounced := false
		for d in dirs:
			room.bullets = [{"p": p0, "v": d * room.BULLET_SPEED, "dmg": 1.0, "player": true, "life": 5.0, "col": Color.WHITE, "bounce": 2}]
			for i in range(240):
				room.step_bullets(1.0 / 60.0)
				if room.bullets.is_empty() or int(room.bullets[0].bounce) < 2:
					break
			if not room.bullets.is_empty() and int(room.bullets[0].bounce) < 2 and (room.bullets[0].v as Vector2).dot(d) < 0.0:
				bounced = true
				break
		ok(bounced, "Caromel: rounds ricochet off walls")
		room.bullets = [{"p": p0, "v": Vector2.RIGHT * 10.0, "dmg": 9.0, "player": true, "life": 1.0, "col": Color.WHITE, "burst": 0.001, "frags": 6}]
		room.step_bullets(1.0 / 60.0)
		ok(room.bullets.size() == 6, "Scatterhawk: the slug bursts into six fragments")
		var e2: Dictionary = room.enemies[0]
		e2.dead = false
		e2.hp = 9999.0
		room.player.hp = 50.0
		room.bullets = [{"p": e2.p - Vector2(20, 0), "v": Vector2.RIGHT * room.BULLET_SPEED, "dmg": 20.0, "player": true, "life": 1.0, "col": Color.WHITE, "leech": 0.15}]
		for i in range(6):
			room.step_bullets(1.0 / 60.0)
		ok(float(room.player.hp) > 50.0, "Leech: hits heal you (e2 %s blocked %s los %s)" % [str(e2.p), str(room.blocked(e2.p - Vector2(20, 0), 2.0)), str(room.los(e2.p - Vector2(20, 0), e2.p))])
		var found0 := int(cr.st().found)
		for i in range(12):
			room.vault_loot()
		ok(int(cr.st().found) > found0, "vault loot includes crafting blueprints")
		e2.boss = true
		e2.hp = 1.0
		room.mission.tier = 4      # a top-tier boss, so the vault rolls above can't have emptied its pool
		var found1 := int(cr.st().found)
		var tries := 0
		while int(cr.st().found) == found1 and tries < 12:
			e2.dead = false
			e2.hp = 1.0
			room.hurt_enemy(e2, 10.0, e2.p)
			tries += 1
		ok(int(cr.st().found) > found1, "bosses drop crafting blueprints")
		room.leave()
	gr.abandon()
	# ---- munitions
	var pl = g.pilot
	pl.st().missiles = 0
	craft_fill(cr, cr.bp("mun_missile"))
	ok(cr.craft("mun_missile", "station"), "craft a missile pair")
	cr.step(1000.0)
	ok(int(pl.st().missiles) == 2, "the missiles go in your racks")
	cr.unlock("mun_emp")
	craft_fill(cr, cr.bp("mun_emp"))
	cr.craft("mun_emp", "station")
	cr.step(1000.0)
	ok(cr.mun("emp") == 2, "craft EMP missiles")
	cr.select_missile("emp")
	var wi := int(g.S.current)
	var w: Dictionary = g.S.worlds[wi]
	var old_ws: Array = w.get("warships", [])
	w.warships = []
	var foe: Dictionary = g.combat.spawn(wi, "rust", "corvette", g.S.player + Vector2(200, 0))
	foe.sh = 80.0
	foe.hp = 5000.0
	g.S.facing = 0.0
	pl.clear_missiles()
	pl.lock_id = int(foe.id)
	pl.lock_t = 5.0
	ok(pl.fire_missile() and cr.mun("emp") == 1 and int(pl.st().missiles) == 2 and pl.m_kind[0] == 1, "an EMP missile fires instead of a standard one while selected")
	for i in range(120):
		pl.step_missiles(1.0 / 30.0)
		if pl.m_pos.is_empty():
			break
	ok(float(foe.sh) <= 0.0 and float(foe.hp) < 5000.0, "the EMP knocks the shields out")
	ok(pl.hud_line().contains("EMP"), "the HUD shows the special missile")
	var foe2: Dictionary = g.combat.spawn(wi, "rust", "corvette", foe.p + Vector2(60, 0))
	foe2.aggro = true
	var bystander: Dictionary = g.combat.spawn(wi, "rust", "corvette", foe.p + Vector2(0, 60))
	bystander.hp = 5000.0
	foe.hp = 5000.0
	foe2.hp = 5000.0
	foe.sh = 0.0
	foe2.sh = 0.0
	cr.missile_hit(wi, foe, 2)
	ok(float(foe.hp) < 5000.0 and float(foe2.hp) < 5000.0, "a cluster missile hits every hostile near the target")
	ok(g.combat.foe_of_player(bystander) or float(bystander.hp) == 5000.0, "but spares ships you may not fire on")
	cr.st().mun["ap"] = 10
	cr.select_ammo("ap")
	foe.sh = 0.0
	ok(absf(cr.round_damage(wi, foe, 100.0, 1.0) - 125.0) < 0.01 and cr.mun("ap") == 9, "AP rounds hit 25% harder on bare hulls and run down")
	foe.sh = 20.0
	ok(absf(cr.round_damage(wi, foe, 100.0, 1.0) - 100.0) < 0.01, "but not through shields")
	cr.st().mun["incendiary"] = 5
	cr.select_ammo("incendiary")
	foe.sh = 0.0
	cr.round_damage(wi, foe, 10.0, 0.1)
	var hp_b := float(foe.hp)
	cr.step(1.0)
	ok(float(foe.hp) < hp_b - 10.0, "incendiary rounds set the hull burning")
	w.warships = old_ws
	# ---- cooking
	var gs: Dictionary = g.gear.st()
	gs.pouch = {"greens": 2, "noodles": 1}
	gs.fridge = {}
	ok(cr.lock("meal_stirfry", "workshop") != "", "cooking needs a galley")
	ok(cr.craft("meal_stirfry", "galley"), "cook a garden stir-fry at the galley")
	ok(cr.food_have("greens") == 0 and cr.food_have("noodles") == 0, "it uses the greens and noodles")
	ok(cr.lock("meal_stirfry", "galley").contains("Needs"), "no more greens, no more stir-fry")
	cr.step(1000.0)
	ok(int(gs.pouch.get("stirfry", 0)) == 1, "the meal goes in your pouch")
	var hp0: float = g.personal.max_hp()
	ok(g.gear.eat("stirfry") and absf(g.personal.food_buff("cut") - 0.06) < 0.0001 and g.personal.max_hp() == hp0, "eating it gives its buff (health stays with medpens)")
	var F: Dictionary = g.personal.FOODS
	var best := {"dmg": 0.0, "spd": 0.0, "cut": 0.0, "mins": 0.0}
	for fk in F:
		if not F[fk].get("meal", false) and float(F[fk].get("price", 0)) > 0.0:
			for st in best:
				best[st] = maxf(float(best[st]), float(F[fk].get(st, 0.0)))
	ok(float(F.brawler.dmg) > float(best.dmg) and float(F.navbreakfast.spd) > float(best.spd) and float(F.habstew.cut) > float(best.cut), "meals buff more than anything bought")
	ok(cr.of_kind("meal").all(func(b): return float(F[str(b.food)].mins) >= float(best.mins)), "and last at least as long")
	# ---- the bench window and where it is
	for i in range(g.db.res_count):
		g.S.discovered[str(i)] = true
	var bench = load("res://src/ui/win_crafting.gd").Bench.new(g, null, "station")
	var tabs_ok := true
	for tb in bench.kiosk_tabs():
		bench.pick_tab(str(tb[0]))
		if str(tb[0]) == "apart":
			g.gear.rack().append({"key": "smg", "r": 0})
			bench.rebuild()
		var shown: Array = bench.box.find_children("*", "Button", true, false).filter(func(q): return q.has_meta("bp"))
		tabs_ok = tabs_ok and not shown.is_empty() and bench.view != null and bench.pick != ""
	ok(tabs_ok and bench.kiosk_tabs().size() >= 4, "every page of the bench shows cards and the piece in the middle")
	bench.pick_tab("mods")
	ok(bench.cards().size() == cr.MOD_MODEL.size() + g.ftech.DEFS.size(), "mods are one card each, not one per grade, and the foreign parts")
	bench.free()
	# ---- ship parts are built on the bench too
	var part: Dictionary = cr.parts().filter(func(q): return not g.S.owned[str(q.slot)].has(int(q.eq)))[0]
	g.salvage.st().bps[str(part.key)] = true
	for r in part.mats:
		g.S.stock[int(r)] = int(part.mats[r])
	cr.st().queue = []
	cr.pin(str(part.key))
	ok(not cr.pin_line().is_empty() and str(cr.pin_line().value_text) == "READY", "a followed piece shows on the tracker")
	ok(cr.craft(str(part.key), "workshop") and g.S.stock[int(part.mats.keys()[0])] == 0, "a ship part goes on the bench and takes its materials")
	ok(cr.pinned() == "" and cr.lock(str(part.key), "workshop") != "", "it is followed no more, and can't be queued twice")
	cr.step(9999.0)
	ok(g.S.owned[str(part.slot)].has(int(part.eq)) and str(cr.tray()[0]) == str(part.key), "it is yours when it's done, and lies on the tray")
	ok((cr.bps() + cr.parts()).all(func(q): return cr.suit_of(q).size() == 1 or str(q.kind) == "gunmod" or FileAccess.file_exists("res://assets/voxel/%s.json" % cr.model(q))), "everything the bench makes has a model")
	g.S.hull_owned = [0]
	g.S.hull_id = 0
	g.home.dev_full()
	var hb = enter_home_base()
	var spots := {}
	if hb != null:
		for sk in ["craft", "galley"]:
			for s2 in hb.stations:
				if str(s2.kind) == sk:
					hb.near = s2
					hb.player.seated = false      # v0.179 you land at the helm
					hb.interact()
					spots[sk] = hb.modal != null and str(hb.modal.get("ctx")) == ("workshop" if sk == "craft" else "galley")
					if hb.modal != null:
						hb.modal.close()
						hb.modal = null
					break
	ok(spots.get("craft", false) and spots.get("galley", false), "the home workshop has the bench and the garden a galley")
	leave_home_base()

## Run the event director for `secs` seconds of flight.
func _tev_run(secs: float, dt := 0.25):
	var n := int(secs / dt)
	for i in range(n):
		g.travel_events.step(dt)

## Queue an event at the current planet and fly clear of the station so it
## starts. Returns the event.
func _tev_start(kind: String) -> Dictionary:
	var te = g.travel_events
	te.ev = {}
	g.S.player = Vector2(2000, 0)
	g.S.velocity = Vector2.ZERO
	te.queue(kind, int(g.S.current))
	_tev_run(te.START_DELAY + 0.5)
	return te.ev

## A distress call of one kind (flight/calls.gd).
func _tev_call(call: String) -> Dictionary:
	var te = g.travel_events
	te.ev = {}
	g.S.player = Vector2(2000, 0)
	g.S.velocity = Vector2.ZERO
	te.queue("distress", int(g.S.current))
	te.ev.call = call
	_tev_run(te.START_DELAY + 0.25)
	return te.ev

func _tev_kill(te):
	var w: Dictionary = g.world()
	for o in te.pirates_left():
		g.combat.destroy(int(g.S.current), o)
	ok(te.pirates_left().is_empty() and not w.is_empty(), "the raiders are down")

func test_travel_events():
	var te = g.travel_events
	var u = g.universe
	# --- the table by security level
	for sec in ["core", "frontier", "outer"]:
		var sum := 0.0
		for k in te.KINDS:
			sum += te.share(sec, k)
		ok(absf(sum - 1.0) < 0.001, "%s event weights add up" % sec)
	ok(te.share("core", "distress") + te.share("core", "derelict") >= 0.75, "Core space mostly rolls distress calls and derelicts")
	ok(te.share("core", "ambush") < te.share("frontier", "ambush") and te.share("frontier", "ambush") < te.share("outer", "ambush"), "ambushes get more common away from the Core")
	ok(te.share("outer", "ambush") + te.share("outer", "storm") >= 0.5 and te.share("outer", "storm") > te.share("core", "storm"), "the Outer Rim brings ambushes and meteor storms")
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var counts := {}
	for i in range(4000):
		var k: String = te.pick("outer", r.randf())
		counts[k] = int(counts.get(k, 0)) + 1
	var close := true
	for k in te.KINDS:
		if absf(float(counts.get(k, 0)) / 4000.0 - te.share("outer", k)) > 0.03:
			close = false
	ok(close, "rolls follow the table (%s)" % str(counts))
	# --- rate limits over many trips
	g.S.play_time = 5000.0
	g.guided.st().step = "done"
	g.S[te.store_key] = te.store_default()
	te.ev = {}
	var fired := 0
	var last_i := -100
	var min_gap := 1000
	for i in range(1000):
		if te.roll_trip("outer", "jump") != "":
			fired += 1
			min_gap = mini(min_gap, i - last_i)
			last_i = i
	ok(fired > 20 and float(fired) / 1000.0 <= 0.3, "events fire on a small share of Outer Rim jumps (%d of 1000)" % fired)
	ok(min_gap >= te.MIN_TRIPS and min_gap * te.TRIP_CREDIT.jump >= te.COOLDOWN, "events never come closer than the cooldown (%d trips apart)" % min_gap)
	g.S[te.store_key] = te.store_default()
	var core_fired := 0
	for i in range(1000):
		if te.roll_trip("core", "lightspeed") != "":
			core_fired += 1
	ok(core_fired > 0 and core_fired < fired, "short Core hops roll fewer events (%d)" % core_fired)
	g.S[te.store_key] = te.store_default()
	te.queue("distress", int(g.S.current))
	var blocked := 0
	for i in range(200):
		if te.roll_trip("outer", "jump") != "":
			blocked += 1
	ok(blocked == 0 and te.lock() == "event in progress", "only one event at a time")
	te.ev = {}
	g.S[te.store_key] = te.store_default()
	g.S.play_time = 100.0
	var early := 0
	for i in range(200):
		if te.roll_trip("outer", "jump") != "":
			early += 1
	g.S.play_time = 1000.0
	g.guided.st().step = "fly"
	for i in range(200):
		if te.roll_trip("outer", "jump") != "":
			early += 1
	ok(early == 0, "no events in a new game's first minutes or during the tutorial")
	g.S.play_time = 5000.0
	g.guided.st().step = "done"
	# --- nobody ambushes you on the way to your first job after it
	g.S[te.store_key] = te.store_default()
	te.start_safe()
	var kinds := {}
	for i in range(400):
		te.st().safe.until = INF          # the trips below fly past its time limit
		var k: String = te.roll_trip("outer", "jump")
		kinds[k] = int(kinds.get(k, 0)) + 1
	ok(not kinds.has("ambush") and int(kinds.get("distress", 0)) > 0, "after the tutorial trips bring calls but no ambush (%s)" % str(kinds))
	te.st().clock = 99999.0
	te.st().last = 0.0
	te.st().since = te.MIN_TRIPS
	ok(te.lock() == "" and not te.freight_ambush(), "nor do pirates come for your freight")
	g.bus.emit_event("contract", {"id": "haul:1", "kind": "haul", "state": "failed"})
	ok(te.first_trip(), "a failed job doesn't end it")
	g.bus.emit_event("contract", {"id": "haul:1", "kind": "haul", "state": "done"})
	ok(not te.first_trip(), "a finished one does")
	te.start_safe()
	g.S.contracts.done = int(g.S.contracts.get("done", 0)) + 1
	ok(not te.first_trip(), "and so does one from the contract board")
	te.start_safe()
	te.st().clock = float(te.st().clock) + te.FIRST_SAFE + 1.0
	ok(not te.first_trip(), "it runs out if you never finish one")
	kinds = {}
	for i in range(400):
		var k: String = te.roll_trip("outer", "jump")
		kinds[k] = int(kinds.get(k, 0)) + 1
	ok(int(kinds.get("ambush", 0)) > 0, "and ambushes are back")
	# --- never while docked
	g.S[te.store_key] = te.store_default()
	var wi := int(g.S.current)
	var w: Dictionary = g.world()
	w.warships = []
	g.S.player = Vector2.ZERO
	g.S.velocity = Vector2.ZERO
	ok(g.fuel.at_station(), "the test ship sits in the dock zone")
	te.queue("ambush", wi)
	var clock0 := float(te.st().clock)
	_tev_run(60.0, 0.5)
	ok(not te.active() and w.warships.is_empty(), "a rolled event waits while you are docked")
	ok(float(te.st().clock) == clock0, "docked time doesn't count towards the cooldown")
	g.S.player = Vector2(2000, 0)
	_tev_run(te.START_DELAY + 0.5)
	ok(te.active() and te.pirates_left().size() == te.group_size(te.ev.sec), "the interdiction starts once you are clear of the station")
	g.S.player = Vector2.ZERO
	te.step(0.1)
	ok(not te.active() and te.last_result.outcome == "docked" and w.warships.is_empty(), "docking ends the event and clears its raiders")
	# --- pirate ambush: fight for the bounty
	g.S.hull_id = 0
	g.S.flag_hp = g.combat.flag_max()
	g.S.credits = 50000.0
	var ev: Dictionary = _tev_start("ambush")
	var sec: String = ev.sec
	var amb = te.amb
	var L = g.lightspeed
	ok(te.prompt().yes == "Fight" and str(te.prompt().no).begins_with("Pay") and float(te.prompt().left) > 0.0, "the captain asks: fight or pay (%s)" % str(te.prompt().no))
	ok(float(ev.toll) > 0.0 and float(ev.toll) <= float(g.S.credits) * amb.PURSE, "the toll never takes more than a share of your credits")
	# they circle and hold their fire while you decide
	g.S.flag_hp = g.combat.flag_max()
	var hp0: float = g.combat.flag_hp()
	for i in range(40):
		g.combat.step_world(wi, 0.1, false)
		te.step(0.1)
	var close_in: bool = te.pirates_left().all(func(o): return (o.p as Vector2).distance_to(g.S.player) < 700.0)
	ok(g.combat.flag_hp() >= hp0 and close_in and not te.pirates_left().any(func(o): return g.combat.foe_of_player(o)), "the crew flies in and holds its fire while you talk")
	ok(amb.snared() and L.block(L.targets()[-1]).contains("snare") and u.travel_lock((wi + 1) % g.S.worlds.size()).contains("snare"), "the snare ship holds the drive")
	var pn = g.get_node_or_null("EventPrompt")
	ok(pn != null, "the HUD has a travel event card")
	if pn != null:
		pn._process(0.0)
		ok(pn.card.visible and pn.row.visible and str(pn.yes_btn.text).begins_with("Fight") and str(pn.title.text).begins_with("SNARED"), "the card shows the demand with its choices")
		pn._answer(true)
		pn._process(0.0)
		ok(pn.card.visible and not pn.row.visible and str(pn.body.text).contains("left"), "once answered the card tracks the fight")
	else:
		te.answer(true)
	ok(te.pirates_left().all(func(o): return g.combat.foe_of_player(o)), "refusing means a fight")
	# the snare ship down frees the drive
	g.combat.destroy(wi, amb.snare())
	te.step(0.1)
	ok(not amb.snared() and amb.drive_free() and u.cooldown() == 0.0, "breaking the snare frees the drive")
	_tev_kill(te)
	ev.cap.hp = 0.0
	var c0 := float(g.S.credits)
	te.step(0.1)
	var bounty: float = roundf(g.pilot.site_bounty(sec) * te.BOUNTY_SHARE)
	ok(te.last_result.outcome == "won" and is_equal_approx(float(g.S.credits) - c0, bounty), "clearing the ambush pays the bounty (%s CR)" % g.fmt(bounty))
	ok((te.st().grudge as Dictionary).is_empty(), "a beaten captain holds no grudge")
	if pn != null:
		pn._process(0.0)
		ok(not pn.card.visible, "the card closes when the event ends")
	# pay the toll: they leave, and remember an easy mark
	ev = _tev_start("ambush")
	c0 = float(g.S.credits)
	var toll := float(ev.toll)
	ok(te.answer(false) and te.last_result.outcome == "paid" and is_equal_approx(c0 - float(g.S.credits), toll), "paying the toll ends it (%s CR)" % g.fmt(toll))
	_tev_run(8.0)
	ok(w.warships.is_empty() and str(te.st().grudge.how) == "paid", "paid off, they jump out")
	# shooting first is a fight, not a crime
	ev = _tev_start("ambush")
	var wanted0: int = g.law.wanted()
	var first: Dictionary = te.pirates_left()[0]
	ok(g.pilot.targetable(first), "you may shoot while they talk")
	g.combat.player_damage(wi, first, 1.0)
	te.step(0.1)
	ok(str(te.ev.stage) == "active" and g.law.wanted() == wanted0, "firing on them starts the fight and breaks no law")
	# a hop out: escaped, and the captain is sore about it
	g.combat.destroy(wi, amb.snare())
	te.step(0.1)
	L.phase = "jump"
	te.step(0.1)
	L.phase = ""
	ok(te.last_result.outcome == "escaped" and str(te.st().grudge.how) == "ran", "jumping away with the snare down escapes")
	_tev_run(8.0)
	ok(w.warships.is_empty(), "they don't stay behind")
	# dump cargo: they go for the crates
	var cargo0: Array = g.S.cargo.duplicate()
	for i in range(g.S.cargo.size()):
		g.S.cargo[i] = 0
	ev = _tev_start("ambush")
	ok(not te.prompt().has("alt") and not te.answer_alt(), "an empty hold has nothing to dump")
	g.S.cargo[0] = 40
	ok(te.prompt().has("alt") and te.answer_alt() and int(g.S.cargo[0]) == 40 - ceili(40 * amb.BAIT), "dumping throws out a share of the hold")
	ok(str(te.ev.stage) == "bait" and not amb.snared() and not (te.ev.crates as Array).is_empty(), "the snare lets go while they fetch it")
	var ids: Array = te.ev.crates
	_tev_run(amb.BAIT_T + 0.5)
	ok(te.last_result.outcome == "dumped" and g.haul.crates.all(func(c): return not int(c.id) in ids), "they leave with the cargo")
	_tev_run(8.0)
	# boarders steal a crate once your shields are down
	ev = _tev_start("ambush")
	ev.crew = "boarders"
	te.answer(true)
	var thief: Dictionary = {}
	if (ev.ships as Array).size() < 3:
		thief = g.combat.spawn_pirate(wi, "fighter", g.S.player)
		thief.tev = true
		ev.ships.append(int(thief.id))
	else:
		thief = amb.ship(int(ev.ships[2]))
	var in_hold := int(g.S.cargo[0])
	g.pilot.st().sh_f = 0.0
	g.pilot.st().sh_r = 0.0
	for i in range(16):
		thief.p = (g.S.player as Vector2) + Vector2(60, 0)
		amb.step(0.25)
	ok(ev.get("stolen", false) and int(g.S.cargo[0]) < in_hold and thief.get("flee", false) and not g.haul.ship_items(thief).is_empty(), "a boarder cuts a crate loose and runs with it")
	# a captain who gets away comes back harder; one you cripple can be boarded
	w.warships.erase(ev.cap)
	amb.step(0.1)
	ok(str(te.st().grudge.how) == "fled" and str(te.st().grudge.who) == str(ev.who), "a captain who gets away remembers you")
	var mad: Dictionary = te.st().grudge.duplicate()
	te.finish("left", 0.0, "test")
	w.warships = []
	var back := false
	for i in range(12):
		te.st().grudge = mad.duplicate()
		ev = _tev_start("ambush")
		if str(ev.who) == str(mad.who):
			back = (ev.ships as Array).size() == te.group_size(ev.sec) + 1
			break
		te.finish("left", 0.0, "test")
		w.warships = []
	ok(back, "and comes back with a ship more")
	te.answer(true)
	ev.cap.cls = "corvette"
	ev.cap.cripple = true
	ev.cap.sh = 0.0
	g.combat.player_damage(wi, ev.cap, 1.0e6)
	te.step(0.1)
	ok(ev.cap.get("disabled", false) and g.boarding.boardable(ev.cap) and (te.st().grudge as Dictionary).is_empty(), "a crippled captain's ship can be boarded")
	ok(str(g.boarding.mission_for(ev.cap).captain) == str(ev.who), "with that captain aboard")
	te.finish("left", 0.0, "test")
	ok(w.warships.size() == 1, "an abandoned ambush takes its raiders with it, not the ship you crippled")
	w.warships = []
	g.S.cargo = cargo0
	# pirates after freight share the same gap
	te.st().last = te.st().clock
	ok(not te.freight_ambush(), "freight pirates wait out the gap too")
	te.st().last = -99999.0
	te.st().since = 99
	ok(te.freight_ambush() and te.ev.freight, "then come for the freight")
	te.ev = {}
	# group size
	ok(te.group_size("core") < te.group_size("outer"), "ambush groups grow away from the Core")
	g.S.hull_id = _hull("worldbreaker")
	var big: int = te.group_size("outer")
	g.S.hull_id = 0
	ok(big > te.group_size("outer"), "a higher-rank ship draws a bigger group (%d)" % big)
	# --- a signal is one quiet line, and never in the way
	var C = te.calls
	g.S.flag_hp = g.combat.flag_max()
	w.wrecks = []
	g.waypoint = Vector2(5000, 0)
	g.ship.autopilot = false
	ev = _tev_call("air")
	var pr: Dictionary = te.prompt()
	ok(pr.quiet and pr.offer and float(pr.clock) > 80.0 and str(pr.body).contains("suit air"), "a call comes in as one line with a clock (%s)" % str(pr.body))
	if pn != null:
		pn._process(0.0)
		ok(pn.strip.visible and pn.strip_keys.visible and not pn.card.visible, "no card opens for it")
	_tev_run(te.OFFER_T, 0.5)
	if pn != null:
		pn._process(0.0)
		ok(pn.strip.visible and not pn.strip_keys.visible and not pn.strip_body.visible and not te.answer(true), "unanswered, it shrinks to a name and a clock and gives the keys back")
	var notes: int = g.comms.said.size()
	_tev_run(C.LIMIT.air, 0.5)
	ok(not te.active() and te.last_result.outcome == "lost" and te.last_result.text == "" and g.waypoint == Vector2(5000, 0) and g.comms.said.size() == notes, "a call you leave alone fades out without a word")
	_tev_call("fake")
	ok(te.answer(false) and te.last_result.outcome == "ignored" and w.warships.is_empty(), "or you can wave it away")
	# busy: it waits, and lapses if you stay busy
	te.ev = {}
	g.S.player = Vector2(2000, 0)
	var near: Dictionary = g.combat.spawn_pirate(wi, "fighter", Vector2(2100, 0))
	near.aggro = true
	te.queue("distress", wi)
	_tev_run(20.0, 0.5)
	ok(not te.active() and not te.ev.is_empty(), "nothing starts in the middle of a fight")
	_tev_run(te.PENDING_MAX, 0.5)
	ok(te.ev.is_empty(), "and it lapses if the fight goes on")
	w.warships = []
	var jobs0: Array = g.S.contracts.active
	g.S.contracts.active = [{"kind": "aboard", "id": 4, "planet": wi, "place": "test"}]
	g.S.player = (g.jobs.target(g.S.contracts.active[0]).p as Vector2) + Vector2(900, 0)
	ok(te.on_job(wi) and te._spared("ambush", wi) == "", "no ambush lands on you at a job")
	te.queue("distress", wi)
	_tev_run(20.0, 0.5)
	ok(not te.active(), "and a call waits until you are done there")
	te.ev = {}
	g.S.contracts.active = jobs0
	# --- a pilot running out of air: sooner pays more, and your course comes back
	g.S.player = Vector2(2000, 0)
	ev = _tev_call("air")
	ok(te.answer(true) and g.waypoint == ev.p and g.ship.autopilot, "answering sets a course")
	var conc0: float = g.factions.standing("concord")
	g.S.player = ev.p
	te.step(0.1)
	var calls: Array = g.roles.rescues()
	ok(te.last_result.outcome == "rescue" and calls.size() == 1 and g.factions.standing("concord") > conc0, "reaching them is a rescue and earns Concord standing")
	ok(g.waypoint == Vector2(5000, 0) and not g.ship.autopilot, "and your old course is back")
	if calls.size() == 1:
		var rc: Dictionary = calls[0]
		ok(float(rc.pay) > g.roles.rescue_pay(wi, 1) * 1.2, "quick work pays more")
		g.S.player = rc.p
		g.S.velocity = Vector2.ZERO
		g.roles.tick = 1.0
		g.roles.step(0.1, false)
		g.S.player = Vector2(0, 60)
		c0 = float(g.S.credits)
		g.roles.tick = 1.0
		g.roles.step(0.1, true)
		ok(rc.aboard and is_equal_approx(float(g.S.credits) - c0, float(rc.pay)), "delivering the pilot pays it")
	# --- a failing reactor: hold alongside, then get clear
	ev = _tev_call("core")
	te.answer(true)
	g.S.player = (ev.p as Vector2) + Vector2(90, 0)
	_tev_run(C.CROSS_T + 0.5)
	ok(str(te.ev.get("stage", "")) == "blow" and g.roles.rescues().size() == 1 and g.roles.rescues()[0].aboard, "hold alongside and the crew comes across")
	g.S.player = (ev.p as Vector2) + Vector2(C.BLOW_R + 100.0, 0)
	hp0 = g.combat.flag_hp()
	_tev_run(C.BLOW_T + 0.5)
	ok(te.last_result.outcome == "rescue" and g.combat.flag_hp() == hp0 and w.warships.is_empty(), "get clear and the blast misses you")
	g.roles.rescues().clear()
	ev = _tev_call("core")
	g.pilot.st().sh_f = 0.0
	g.pilot.st().sh_r = 0.0
	g.S.player = (ev.p as Vector2) + Vector2(250, 0)
	_tev_run(float(C.LIMIT.core) + 0.5)
	ok(g.combat.flag_hp() < hp0 and g.combat.flag_hp() > 0.0 and te.last_result.outcome == "lost", "too slow and too close, it hurts but never kills")
	# --- a trader under attack: its hull is the clock
	g.S.flag_hp = g.combat.flag_max()
	w.wrecks = []
	ev = _tev_call("raid")
	var tr: Dictionary = C.ship()
	ok(not te.pirates_left().is_empty() and te.pirates_left().all(func(o): return int(o.prey) == int(tr.id)) and not g.pilot.targetable(tr), "the raiders are after the trader, who is no enemy of yours")
	var th0 := float(tr.hp)
	_tev_run(20.0)
	ok(float(tr.hp) < th0 and float(tr.hp) > 0.0, "its hull runs down")
	te.answer(true)
	g.S.player = (ev.p as Vector2) + Vector2(300, 0)
	te.step(0.1)
	ok(te.pirates_left().any(func(o): return not o.has("prey")), "they turn on you when you get close")
	_tev_kill(te)
	c0 = float(g.S.credits)
	var crates0: int = g.haul.crates.size()
	te.step(0.1)
	ok(te.last_result.outcome == "won" and float(g.S.credits) > c0 and g.haul.crates.size() > crates0, "saving it pays, and the crew leaves you cargo")
	_tev_run(8.0)
	ok(w.warships.is_empty(), "then the trader jumps out")
	_tev_call("raid")
	_tev_run(float(C.LIMIT.raid) + 0.5)
	ok(te.last_result.outcome == "lost" and w.warships.is_empty(), "left alone, it is lost and the raiders go")
	# --- bait
	ev = _tev_call("fake")
	ok(str(te.prompt().body).contains("no registry"), "a fake call has no registry on it")
	te.answer(true)
	g.S.player = ev.p
	te.step(0.1)
	ok(str(te.ev.get("stage", "")) == "fight" and not te.pirates_left().is_empty(), "a fake call springs raiders on you")
	_tev_kill(te)
	c0 = float(g.S.credits)
	te.step(0.1)
	ok(te.last_result.outcome == "won" and float(g.S.credits) > c0, "beating the trap still pays the bounty")
	# --- a dead ship: strip it, or dock and find out what happened
	w.wrecks = []
	ev = _tev_start("derelict")
	ev.gun = false
	var hulk: Dictionary = C.ship()
	g.S.player = (ev.p as Vector2) + Vector2(20, 0)
	_tev_run(1.0)
	ok(str(te.ev.stage) == "there" and g.boarding.boardable(hulk) and not g.boarding.lawful(hulk), "a dead ship can be boarded, and it isn't piracy")
	g.pilot.step(0.1, false)
	ok(w.warships.has(hulk), "flying over it doesn't scrap it")
	c0 = float(g.S.credits)
	ok(str(g.boarding.prompt().no) == "Strip it" and g.boarding.answer(false), "you can strip it from outside")
	te.step(0.1)
	ok(te.last_result.outcome == "salvaged" and float(g.S.credits) > c0 and w.warships.is_empty(), "that pays a little and ends it")
	for story in C.DeadShip.STORIES:
		w.warships = []
		ev = _tev_start("derelict")
		ev.gun = false
		hulk = C.ship()
		hulk.ghost.story = story
		g.S.player = (ev.p as Vector2) + Vector2(20, 0)
		_tev_run(1.0)
		var m: Dictionary = g.boarding.mission_for(hulk)
		var room = preload("res://src/stations/derelict.gd").new()
		g.add_child(room)
		room.setup(g, {"mission": m})
		g.boarding.aboard = {"id": int(hulk.id), "wi": wi}
		var foes: int = room.enemies.size()
		ok(room.objective.logs.size() == 3 and room.captain.is_empty() and (foes == 0) == (str(C.DeadShip.STORIES[story].foe) == ""), "%s: three logs, nobody in command, %d aboard" % [story, foes])
		var open_way: bool = room.objective.logs.all(func(q): return C.DeadShip.reach(room, q))
		ok(open_way, "%s: you can walk to every log" % story)
		_tev_run(400.0, 1.0)
		ok(te.active(), "%s: the event waits while you are aboard" % story)
		if story == "leak":
			for q in room.objective.logs:
				room.player.p = q + Vector2(0, 20)
				room.update_near()
				ok(str(room.near.kind) == "dead_log", "a log can be played")
				C.DeadShip.use(room, int(room.near.i))
			c0 = float(g.S.credits)
			room.finish_ship(false)
			ok(room.objective.done and te.last_result.outcome == "salvaged" and float(g.S.credits) > c0 and w.warships.is_empty(), "the whole story pays, and the hull goes behind you")
		elif story == "crates":
			C.DeadShip.step(room, C.DeadShip.TIME - 5.0)
			ok(str(C.DeadShip.hud(room)[0][0]).contains("0:05"), "the hull's clock shows")
			c0 = float(g.S.credits)
			room.finish_ship(true)
			ok(float(g.S.credits) == c0 and not te.active(), "going down with it pays nothing")
		else:
			room.finish_ship(false)
		ok(g.boarding.aboard.is_empty() and te.ev.is_empty(), "%s: back in your cockpit" % story)
		room.free()
	w.wrecks = []
	g.S.hull_id = 0
	# --- meteor storm: over a belt field you are neither at nor bound for
	g.S.flag_hp = g.combat.flag_max()
	g.waypoint = null
	var rocks0: int = w.rocks.size()
	ev = _tev_start("storm")
	ok(ev.get("stage", "") == "call" and g.lightspeed.fields(wi).has(ev.p) and (ev.p as Vector2).distance_to(g.S.player) >= te.STORM_CLEAR, "a storm is forecast over a belt field away from you")
	ok(te.prompt().quiet and float(te.prompt().clock) > 90.0 and not te.scan_blocked(), "with time to get there or keep away")
	g.S.player = ev.p
	ok(not te.scan_blocked(), "nothing falls before its time")
	_tev_run(te.FORECAST, 0.5)
	ok(te.scan_blocked() and g.explore.ping() == -1, "the storm blocks the scanner ping")
	te.ev.sec = "outer"
	var hits := 0
	for i in range(int(te.EVENT_MAX.storm / 0.25) + 8):
		g.S.flag_hp = g.combat.flag_max()
		g.S.relaunch = 0.0
		te.step(0.25)
		if te.ev.is_empty():
			break
		hits = int(te.ev.get("hits", 0))
	var rich := 0
	for rk in w.rocks:
		if rk.get("tev_ore", false) and rk.rare:
			rich += 1
	ok(hits > 0, "the storm hits ships inside it (%d strikes)" % hits)
	ok(te.last_result.outcome == "passed" and rich >= 4 and w.rocks.size() == rocks0 + rich and int(te.st().storms) > 0, "rich ore comes down with it (%d rocks)" % rich)
	ok(not te.scan_blocked(), "the scanner works again once the storm passes")
	# --- save-safe
	_tev_start("ambush")
	ok(not w.warships.is_empty(), "an ambush is in progress")
	var saved: Dictionary = g.S.duplicate(true)
	te.store_migrate(saved, 10)
	var left := 0
	for o in saved.worlds[wi].get("warships", []):
		if o.get("tev", false):
			left += 1
	ok(left == 0, "loading a save clears an event's raiders")
	var st_saved: Dictionary = saved[te.store_key]
	ok(st_saved.has("clock") and st_saved.has("last") and st_saved.has("since"), "the director's cooldown is saved")
	var live: Dictionary = g.S
	g.S = saved
	ok(not te.active(), "a loaded game has no half-run event")
	g.S = live
	te.ev = {}
	w.warships = []
	# the old arrival ambush is now the director's job
	g.pilot.ambush_t = -1.0
	for i in range(30):
		g.bus.emit_event("location_entered", {"wi": wi, "site": "", "how": "jump"})
	ok(g.pilot.ambush_t < 0.0, "arrival ambushes come only from the event director")
	ok(te.career_lines().size() == 2, "the pilot record lists travel events")

## A bounty hunter you have earned, a named boss leading an ambush, and a
## trader parked by the station (flight/ambush.gd, trader.gd).
func test_travel_people():
	var te = g.travel_events
	var amb = te.amb
	var wi := int(g.S.current)
	var w: Dictionary = g.world()
	g.S.play_time = 5000.0
	g.guided.st().step = "done"
	g.S[te.store_key] = te.store_default()
	g.S.credits = 50000.0
	g.S.hull_id = 0
	w.warships = []
	# --- nobody hunts an honest pilot
	te.st().clock = 9999.0
	ok(not amb.hunted(), "with a clean slate nobody is after you")
	g.bus.emit_event("crime", {"kind": "contraband", "wi": wi, "p": Vector2.ZERO})
	ok(te.st().debt.is_empty(), "a crime with no victim sends nobody")
	g.bus.emit_event("crime", {"kind": "piracy", "wi": wi, "p": Vector2.ZERO, "victim": "concord", "witnessed": false})
	ok(float(te.st().debt.sum) > 0.0 and not amb.hunted(), "rob a ship and somebody starts asking around")
	te.st().clock = float(te.st().clock) + amb.HUNT_WAIT
	g.law.wipe() if g.law.has_method("wipe") else null
	ok(amb.hunted(), "then a hunter is on your trail")
	g.S.flag_hp = g.combat.flag_max()
	var ev: Dictionary = _tev_start("ambush")
	ok(ev.crew == "hunter" and te.pirates_left().size() == int(amb.HUNT_N[ev.sec]) and str(te.prompt().body).contains("robbed"), "they say who sent them (%s)" % str(te.prompt().body))
	ok(not te.prompt().has("alt"), "your cargo won't buy them off")
	g.combat.destroy(wi, amb.snare())
	te.step(0.1)
	te.answer(true)
	g.lightspeed.phase = "jump"
	te.step(0.1)
	g.lightspeed.phase = ""
	ok(not te.st().debt.is_empty() and not amb.hunted() and te.st().grudge.is_empty(), "run, and they try again later")
	_tev_run(8.0)
	w.warships = []
	te.st().clock = float(te.st().clock) + amb.HUNT_WAIT + 1.0
	ev = _tev_start("ambush")
	var c0 := float(g.S.credits)
	ok(ev.crew == "hunter" and te.answer(false) and float(g.S.credits) < c0 and te.st().debt.is_empty(), "settling it ends it for good")
	_tev_run(8.0)
	g.bus.emit_event("crime", {"kind": "murder", "wi": wi, "p": Vector2.ZERO, "victim": "concord", "witnessed": false})
	te.st().clock = float(te.st().clock) + amb.HUNT_WAIT + 1.0
	w.warships = []
	ev = _tev_start("ambush")
	te.answer(true)
	_tev_kill(te)
	ev.cap.hp = 0.0
	te.step(0.1)
	ok(te.last_result.outcome == "won" and te.st().debt.is_empty(), "so does beating them")
	w.warships = []
	# --- a named boss
	var shut := true
	for i in range(30):
		te.ev = {"kind": "ambush", "wi": wi, "sec": "core", "stage": "pending", "t": 0.0, "p": Vector2.ZERO}
		te.start()
		shut = shut and not te.ev.has("boss")
		w.warships = []
	ok(shut, "no boss leads an ambush in safe space")
	te.ev = {"kind": "ambush", "wi": wi, "sec": "outer", "stage": "pending", "t": 0.0, "p": Vector2.ZERO, "boss": "dax"}
	te.start()
	ev = te.ev
	ok(str(ev.who) == "Dax Hollow" and ev.cap.cripple and str(te.prompt().title).contains("DAX HOLLOW"), "a named boss can lead one, in a ship you can board")
	te.answer(true)
	ev.cap.sh = 0.0
	g.combat.player_damage(wi, ev.cap, 1.0e7)
	te.step(0.1)
	ok(ev.cap.get("disabled", false) and g.boarding.boardable(ev.cap), "crippled, not destroyed")
	var m: Dictionary = g.boarding.mission_for(ev.cap)
	var room = preload("res://src/stations/derelict.gd").new()
	g.add_child(room)
	room.setup(g, {"mission": m})
	var b: Dictionary = room.captain
	ok(not b.has("named") and not str(b.name).contains("Dax"), "one of his captains holds the bridge, not him (%s)" % str(b.name))
	room.free()
	te.finish("left", 0.0, "")
	w.warships = []
	# --- a parked trader
	var tr = te.trader
	var seen := 0
	var same := true
	for slot in range(1, 40):
		g.S.play_time = slot * tr.SLOT + 10.0
		for si in range(g.db.systems.size()):
			var a: Dictionary = tr.at(si)
			if a.is_empty():
				continue
			seen += 1
			same = same and str(tr.at(si)) == str(a) and g.universe.has_station(int(a.wi))
		if seen > 40:
			break
	ok(seen > 5 and same, "traders come and go by the clock, always by a station (%d seen)" % seen)
	g.S.play_time = tr.SLOT * 5.0 + tr.STAY + 5.0
	ok(range(g.db.systems.size()).all(func(si): return tr.at(si).is_empty()), "and never stay long")
	var stall := {}
	for slot in range(6, 400):
		g.S.play_time = slot * tr.SLOT + 10.0
		stall = tr.at(g.db.system_of(wi))
		if not stall.is_empty() and int(stall.wi) == wi:
			break
		stall = {}
	ok(not stall.is_empty(), "one parks here sooner or later")
	if stall.is_empty():
		return
	g.S.player = Vector2(2000, 0)
	tr.step(0.1)
	ok(w.warships.size() == 1 and not g.pilot.targetable(w.warships[0]) and tr.prompt().is_empty(), "it waits, and says nothing until you come over")
	ok((stall.p as Vector2).distance_to(g.ship.border_centre()) < g.ship.border(), "inside your flight border")
	g.S.player = stall.p
	g.S.velocity = Vector2.ZERO
	var bought := 0
	var kinds := {}
	for i in range(12):
		var p: Dictionary = tr.prompt()
		if str(p.get("yes", "")) == "":
			break
		var d: Dictionary = tr.now.deals[tr._cur()]
		if tr.lock(d) != "":
			tr.answer(false)
			continue
		c0 = float(g.S.credits)
		var cost: float = tr.price(d)
		if tr.answer(true):
			bought += 1
			kinds[d.kind] = is_equal_approx(c0 - float(g.S.credits), cost)
	ok(bought >= 2 and kinds.values().all(func(x): return x) and kinds.has("crate"), "each deal can be bought once (%s)" % str(kinds))
	g.S.player = Vector2(6000, 0)
	g.S.play_time = float(stall.until) + 1.0
	tr.step(0.1)
	_tev_run(6.0)
	ok(w.warships.is_empty() and tr.now.is_empty(), "time is up and it jumps out")

## Controller support and rebinding (v0.26, #104): every action has keyboard
## and pad defaults, the keyboard defaults are the keys from before v0.26,
## rebinding persists in the settings and clashes are caught, prompts follow
## the device in use, and simulated pad input flies the ship, walks the
## character and drives a menu.
func test_controls_v26():
	var c = g.controls
	ok(c != null and c.defs.size() >= 60, "g.controls lists every action (%d)" % c.defs.size())
	var saved: Dictionary = g.settings.duplicate(true)
	if g.wristlink.is_open():
		g.wristlink.close()
	c.reset_all()
	c.set_device("kb")
	# every action: a key and a pad binding, or a named stand-in on that device
	var bad: Array = []
	for d in c.defs:
		for dev in ["kb", "pad"]:
			var via := str(d.via.get(dev, ""))
			var covered: bool = not (d[dev] as Array).is_empty() or via in ["pointer", "quick", "aim", "stick", "move"] or c.by_id.has(via)
			if not covered:
				bad.append("%s/%s" % [d.id, dev])
	ok(bad.is_empty(), "every action has a keyboard/mouse and a pad default %s" % str(bad))
	var core := ["move_up", "move_down", "move_left", "move_right", "aim_up", "aim_down", "aim_left", "aim_right", "mine", "boost", "missile", "flares", "ping", "unload", "use",
		"interact", "wristlink", "fire", "ads", "reload", "roll", "launch", "menu", "win_map", "quick_menu", "decor_place", "decor_done"]
	var nopad: Array = []
	for a in core:
		if c.defaults(a, "pad").is_empty() or InputMap.action_get_events(a).filter(func(e): return e is InputEventJoypadButton or e is InputEventJoypadMotion).is_empty():
			nopad.append(a)
	ok(nopad.is_empty(), "flying, fighting, walking and menus all have pad buttons %s" % str(nopad))
	# the keys from before v0.26 (game.gd ACTIONS and the scenes' own keys)
	var old := {"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN], "move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"mine": [KEY_SPACE], "boost": [KEY_SHIFT], "return": [KEY_R], "unload": [KEY_F], "use": [KEY_E],
		"autopilot": [], "assist": [], "overlay": [], "pause": [KEY_P], "menu": [KEY_ESCAPE],
		"win_inventory": [KEY_I], "win_map": [KEY_M], "win_contracts": [KEY_J], "land": [], "wristlink": [KEY_TAB],
		"ability_1": [KEY_1], "ability_2": [KEY_2], "ability_3": [KEY_3], "missile": [KEY_Q], "flares": [KEY_G], "weapons_free": [], "ping": [KEY_C], "ult": [KEY_V], "interdict": [],
		"haul": [], "leave_seat": [], "missile_cycle": [], "win_codex": [], "quick_menu": [KEY_QUOTELEFT, "m3"],
		"interact": [KEY_E, KEY_ENTER], "interact_alt": [], "launch": [], "roll": [KEY_SPACE], "reload": [KEY_R], "medpen": [KEY_C], "grenade": [KEY_Q], "fire": ["m1"],
		"gun_1": [KEY_1], "gun_5": [KEY_5], "decor_turn": [KEY_R], "decor_remove": [KEY_X, KEY_DELETE],
		"fire_pointer": ["m1"], "waypoint": ["m2"], "zoom_in": ["m4"], "zoom_out": ["m5"], "ads": ["m2"], "gun_prev": [KEY_Z], "gun_next": [KEY_X], "decor_place": ["m1"], "decor_cancel": ["m2"]}
	var diff: Array = []
	for a in old:
		if c.defaults(a, "kb") != c.norm(old[a], false):
			diff.append(a)
		for k in old[a]:
			if k is int:
				var found := false
				for e in InputMap.action_get_events(a):
					if e is InputEventKey and e.physical_keycode == k:
						found = true
				if not found:
					diff.append(a + " (InputMap)")
	ok(diff.is_empty(), "keyboard defaults are the controls-audit scheme (one interact key, hold thrust to launch, Q grenade, C health shot) %s" % str(diff))
	ok(c.all_conflicts("kb").is_empty() and c.all_conflicts("pad").is_empty(), "the defaults never clash %s %s" % [str(c.all_conflicts("kb")), str(c.all_conflicts("pad"))])
	# controls audit: Space no longer launches, the seat launches on held thrust
	ok(not c.bindings("mine", "kb").is_empty() and c.bindings("launch", "kb").is_empty() and c.label("launch", "kb") == "W", "the seat launches on held thrust (W), Space only fires in flight")
	ok(c.defaults("nav", "pad") == ["b%d" % JOY_BUTTON_Y] and c.defaults("cruise", "pad") == ["b%d" % JOY_BUTTON_LEFT_STICK], "a pad has course (Y) and cruise (LS) buttons")
	var mu := InputEventAction.new()
	mu.action = "move_up"
	mu.pressed = true
	mu.strength = 1.0
	Input.parse_input_event(mu)
	Input.flush_buffered_events()
	ok(not c.seat_launch(0.1, false) and not c.seat_launch(1.0, true), "thrust already held when you sit down doesn't launch")
	var mr := InputEventAction.new()
	mr.action = "move_up"
	mr.pressed = false
	Input.parse_input_event(mr)
	Input.flush_buffered_events()
	c.seat_launch(0.1, true)
	Input.parse_input_event(mu)
	Input.flush_buffered_events()
	var went: bool = c.seat_launch(0.2, true)
	ok(not went and c.seat_launch(0.2, true) and not c.seat_launch(0.5, true), "a fresh hold launches once, after a moment")
	Input.parse_input_event(mr)
	Input.flush_buffered_events()
	c.seat_launch(0.1, false)
	# rebinding, clashes and persistence
	ok(c.set_binding("ping", "kb", [KEY_F12]).is_empty() and c.bindings("ping", "kb") == ["k%d" % KEY_F12], "a key rebinds")
	var has_f12 := false
	for e in InputMap.action_get_events("ping"):
		if e is InputEventKey and e.physical_keycode == KEY_F12:
			has_f12 = true
	ok(has_f12, "the InputMap follows the new key")
	ok("mine" in c.set_binding("ping", "kb", [KEY_SPACE]), "binding Space to the scanner warns it clashes with mining")
	ok(not c.conflicts("roll", "kb").has("ping"), "but not with the on-foot roll (never live at the same time)")
	ok("interact" in c.set_binding("wristlink", "pad", [JOY_BUTTON_A]), "pad clashes are caught too")
	c.set_binding("wristlink", "pad", [JOY_BUTTON_BACK])
	c.set_binding("ping", "kb", [KEY_F12])
	c.set_binding("boost", "pad", ["a5+"])
	var path := "user://test_controls.cfg"
	g.saver.save_settings(path)
	var back: Dictionary = g.saver.load_settings(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	ok(c.norm(back.binds.get("ping", []), false) == ["k%d" % KEY_F12] and c.norm(back.pad_binds.get("boost", []), true) == ["a5+"], "bindings save to the settings file and load back")
	var live: Dictionary = g.settings
	g.settings = back
	c.reset_all()
	g.settings = g.saver.load_settings("user://none.cfg")
	g.settings.binds = {"ping": [KEY_F12]}
	g.settings.pad_binds = {"boost": ["a5+"]}
	c.apply()
	ok(c.bindings("ping", "kb") == ["k%d" % KEY_F12] and c.label("boost", "pad") == "RT", "loaded at start-up they apply again")
	g.settings.binds = {"boost": KEY_CTRL}
	ok(c.bindings("boost", "kb") == ["k%d" % KEY_CTRL], "pre-v0.26 single-key binds still load")
	g.settings = live
	c.reset_all()
	ok(not c.customised("ping", "kb") and not c.customised("boost", "pad"), "reset puts every default back")
	# rebinding through the capture flow (Settings > Controls)
	c.begin_capture("ping", "pad")
	c.capture_t -= 1.0
	var yb := InputEventJoypadButton.new()
	yb.button_index = JOY_BUTTON_RIGHT_STICK
	yb.pressed = true
	c._capture(yb)
	ok(str(g.ui.capture) == "" and c.bindings("ping", "pad") == ["b%d" % JOY_BUTTON_RIGHT_STICK], "pressing a pad button while capturing binds it")
	c.reset("ping")
	# prompts follow the device
	c.set_device("kb")
	ok(c.prompt("interact") == "[E]" and c.prompt("mine") == "[Space]" and c.label("move") == "WASD", "keyboard prompts: [E], [Space], WASD")
	c.set_device("pad")
	ok(c.prompt("interact") == "[A]" and c.prompt("mine") == "[RT]" and c.prompt("missile") == "[LB]" and c.label("move") == "LS", "pad prompts: [A], [RT], [LB], LS")
	ok(c.fill("{interact} Take the pilot seat") == "[A] Take the pilot seat" and c.hotkey("assist") == "", "fill() writes prompts into hints")
	g.settings.prompts = "kb"
	ok(c.prompt("interact") == "[E]", "Settings can pin keyboard prompts")
	g.settings.prompts = "auto"
	c.set_binding("interact", "kb", [KEY_F])
	ok(c.prompt("interact", "kb") == "[F]", "prompts follow a rebind")
	c.reset("interact")
	# pad events: axis edges and contexts
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 1.0
	c._input(rt)
	ok(c.hit(rt, "mine"), "pulling RT fires once as it crosses the deadzone")
	var rt2 := InputEventJoypadMotion.new()
	rt2.axis = JOY_AXIS_TRIGGER_RIGHT
	rt2.axis_value = 0.9
	c._input(rt2)
	ok(not c.hit(rt2, "mine"), "and not again while held")
	var rt0 := InputEventJoypadMotion.new()
	rt0.axis = JOY_AXIS_TRIGGER_RIGHT
	rt0.axis_value = 0.0
	c._input(rt0)
	var yy := InputEventJoypadButton.new()
	yy.button_index = JOY_BUTTON_Y
	yy.pressed = true
	ok(c.hit(yy, "nav") and not c.hit(yy, "win_map"), "in flight Y sets a course to the mission; the Map's Y is for on foot")
	# the left stick flies the ship
	g.travel(0)
	g.S.velocity = Vector2.ZERO
	var ls := InputEventJoypadMotion.new()
	ls.axis = JOY_AXIS_LEFT_X
	ls.axis_value = 1.0
	Input.parse_input_event(ls)
	Input.flush_buffered_events()
	ok(c.device == "pad" and c.move_vector().x > 0.9, "the left stick reads as movement (%s)" % str(c.move_vector()))
	for i in range(10):
		g.input_dir = c.move_vector()
		g.sim_step(0.05)
	ok(float(g.S.velocity.x) > 5.0, "a pushed stick thrusts the ship (vx %.1f)" % float(g.S.velocity.x))
	var cp: Array = g.ui.w_hud.context_prompts()
	ok(not cp.is_empty() and cp.all(func(x): return str(x[0]) != "" and str(x[1]) != ""), "the flight prompt line names the keys for what you are doing %s" % str(cp.map(func(x): return x[1])))
	g.settings.deadzone = 0.95
	c.apply()
	var half := InputEventJoypadMotion.new()
	half.axis = JOY_AXIS_LEFT_X
	half.axis_value = 0.6
	Input.parse_input_event(half)
	Input.flush_buffered_events()
	ok(c.move_vector().length() < 0.01, "the deadzone setting swallows a small push")
	g.settings.deadzone = 0.2
	g.settings.pad_sens = 2.0
	c.apply()
	Input.parse_input_event(half)
	Input.flush_buffered_events()
	ok(c.move_vector().x > 0.95, "high sensitivity gives full thrust from half a push")
	g.settings.pad_sens = 1.0
	var rs := InputEventJoypadMotion.new()
	rs.axis = JOY_AXIS_RIGHT_Y
	rs.axis_value = -1.0
	Input.parse_input_event(rs)
	Input.flush_buffered_events()
	var ap = c.flight_aim_point()
	ok(ap != null and (ap as Vector2).y < float(g.S.player.y) - 100.0, "the right stick aims ahead of the ship")
	rs.axis_value = 0.0
	Input.parse_input_event(rs)
	# a menu: focus, d-pad steps, bumpers and B
	g.ui.settings_page = "controls"
	g.ui.open("settings")
	ok(c.active_surface() == g.ui.win and c.ui_captures(yy), "with a window open the pad drives the menu")
	ok(c.move_vector() == Vector2.ZERO, "and the stick stops flying the ship")
	c._process(0.016)
	var fo: Control = g.ui.get_viewport().gui_get_focus_owner()
	ok(fo != null and g.ui.win.is_ancestor_of(fo), "a button in the window takes focus")
	var first := fo
	c._nav(Vector2i(0, 1))
	c._nav(Vector2i(0, 1))
	fo = g.ui.get_viewport().gui_get_focus_owner()
	ok(fo != null and fo != first and g.ui.win.is_ancestor_of(fo), "the d-pad moves the focus to another button")
	ok(c.focusables(g.ui.win).size() > 40, "every binding on the Controls page can be reached (%d)" % c.focusables(g.ui.win).size())
	c.cycle_tab(1)
	ok(g.ui.settings_page == "game", "RB flips to the next settings page")
	var bb := InputEventJoypadButton.new()
	bb.button_index = JOY_BUTTON_B
	bb.pressed = true
	c._pad_menu_button(bb)
	ok(not g.ui.win.visible, "B closes the window")
	c.open_quick()
	c._process(0.016)
	fo = g.ui.get_viewport().gui_get_focus_owner()
	ok(g.ui.modal.visible and fo != null and g.ui.modal.is_ancestor_of(fo) and c.quick_entries().size() > 15, "the quick menu opens with focus on its first command")
	c._pad_menu_button(bb)
	ok(not g.ui.modal.visible, "B closes it")
	# on foot: the stick walks the character
	ls.axis_value = 0.0
	Input.parse_input_event(ls)
	Input.flush_buffered_events()
	var room = enter_home_base()
	var p0: Vector2 = room.player.p
	var up := InputEventJoypadMotion.new()
	up.axis = JOY_AXIS_LEFT_Y
	up.axis_value = 1.0
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	for i in range(10):
		room.walk(0.05)
	ok((room.player.p as Vector2).distance_to(p0) > 5.0, "on foot the left stick walks you (%.1f px)" % (room.player.p as Vector2).distance_to(p0))
	var aa := InputEventJoypadButton.new()
	aa.button_index = JOY_BUTTON_A
	aa.pressed = true
	ok(c.hit(aa, "interact") and not c.hit(aa, "use"), "on foot A interacts (the flight interact key stays in flight)")
	up.axis_value = 0.0
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	leave_home_base()
	c.set_device("kb")
	g.settings = saved
	c.apply()

# ------------------------------------------------------- performance pass (v0.26.1)

## Guards for the v0.26.1 performance pass (#92): start-up compiles only what
## the title and space need, voxel quads shade only where columns can show,
## warship effects wait for the fx pass instead of failing mid-draw, and a
## battle stays a modest step up from an empty sky (relative budgets, so a
## slow machine does not fail them).
func test_perf_v026():
	# start-up: scripts reachable through preload() from game.gd compile when
	# the game starts; the suites and the walkable scenes must not be among them
	var reach := {}
	var todo: Array = ["res://game.gd"]
	var rx := RegEx.create_from_string('preload\\("(res://[^"]+\\.gd)"\\)')
	while not todo.is_empty():
		var p: String = todo.pop_back()
		if reach.has(p):
			continue
		reach[p] = true
		for m in rx.search_all(FileAccess.get_file_as_string(p)):
			todo.append(m.get_string(1))
	var heavy: Array = []
	for p in reach:
		if str(p).begins_with("res://src/tests/") or str(p).get_file() in ["sales_hall.gd", "hangar.gd", "exchange.gd", "home_base.gd", "derelict.gd"]:
			heavy.append(p)
	ok(heavy.is_empty(), "start-up does not compile the test suites or walkable scenes %s" % str(heavy))
	ok(reach.size() > 60, "the start-up preload walk found the game's systems (%d scripts)" % reach.size())
	# voxel quads: the region reaches toward screen-up only, by zmax * view_tan
	var V = load("res://src/art/voxel.gd")
	var ts := Vector2(16, 14)
	var r0: Rect2 = V.region(ts, 48.0, 0.0)
	ok(r0.has_point(Vector2(0, -47.5)) and r0.has_point(ts - Vector2(0.5, 0.5)) and r0.position.x >= -1.0 and r0.end.y <= ts.y + 1.0,
		"an upright sprite's quad covers its footprint and the 48 texels above it, nothing sideways or below")
	var old_area := (ts.x + 98.0) * (ts.y + 98.0)
	ok(r0.get_area() < old_area * 0.12, "a person shades under an eighth of the old square quad (%d vs %d texels)" % [r0.get_area(), old_area])
	var r90: Rect2 = V.region(ts, 48.0, PI * 0.5)
	ok(r90.has_point(Vector2(-47.5, 0.5)) and r90.position.y >= -1.0, "a sprite turned a quarter reaches along its own -x (screen up)")
	ok(V.region(ts, 0.0, 1.0) == Rect2(-1, -1, ts.x + 2, ts.y + 2), "seen from straight down a quad is its footprint plus a texel")
	# warship effects asked for outside the fx draw are queued for it
	var VW = load("res://src/art/voxel_world.gd")
	var vw = VW.new(g)
	vw.ship_plumes("vharr", "vx_vharr_fighter", Vector2.ZERO, 0.0, 1.0)
	vw.faction_beam("vharr", Vector2.ZERO, Vector2(50, 0))
	ok(vw.fx_q.size() == 2, "plumes and beams from the voxel pass wait for the fx pass")
	vw.halo(Vector2.ZERO, 5.0, Color.WHITE, 0.5)
	ok(vw._halo_r.size() == 1, "halos are batched for the end of the fx pass")
	vw.layer.free()
	vw.fx.free()
	vw.over.free()
	# a battle costs a modest step over an empty sky (same rocks, same frame)
	var wi := int(g.S.current)
	var w: Dictionary = g.world()
	g.rocks.rebuild(wi)
	var step := func(n: int) -> float:
		var t0 := Time.get_ticks_usec()
		for i in range(n):
			g.sim_step(1.0 / 60.0)
		return (Time.get_ticks_usec() - t0) / 1000.0 / n
	step.call(5)
	var calm: float = step.call(30)
	for k in range(10):
		g.combat.spawn(wi, "you", ["fighter", "gunship", "frigate", "corvette", "destroyer"][k % 5], g.S.player + Vector2(-160 + k * 40, -60))
		var e: Dictionary = g.combat.spawn(wi, "vharr", ["fighter", "corvette", "frigate", "gunship", "cruiser"][k % 5], g.S.player + Vector2(-140 + k * 45, 90))
		e.raid = true
	var fight: float = step.call(30)
	print("  perf: sim step %.2f ms calm, %.2f ms with 20 warships (%d rocks)" % [calm, fight, w.rocks.size()])
	ok(fight < calm * 4.0 + 3.0, "20 warships cost a modest step over an empty sky (%.2f vs %.2f ms)" % [fight, calm])
	# the profiler's frame statistics
	var st: Dictionary = load("res://src/core/perf.gd").stats(PackedFloat32Array([10.0, 10.0, 10.0, 40.0]))
	ok(st.frames == 4 and is_equal_approx(float(st.avg), 17.5) and st.over33 == 1, "profiler frame statistics")

## #108: photo mode. Free camera with the HUD hidden, filters, frames,
## screenshots; in space and on foot; leaving puts everything back.
func test_photo_mode():
	var p = g.photo
	var c = g.controls
	ok(p != null and c.by_id.has("photo") and c.defaults("photo", "kb") == ["k%d" % KEY_BACKSLASH] and c.label("photo", "kb") == "\\", "photo mode is an action on the backslash key")
	if p == null:
		return
	if p.active:
		p.exit()
	var quick := false
	for q in c.quick_entries():
		if str(q[2]) == "photo":
			quick = true
	ok(quick, "pads open photo mode from the quick menu")
	ok(c.all_conflicts("kb").is_empty() and c.all_conflicts("pad").is_empty(), "photo mode's keys and buttons clash with nothing")
	# ---- space
	_leave_station()
	g.paused = false
	g.ui.visible = true
	var cam0: Vector2 = g.camera.position
	var z0: float = g.zoom
	var zt0: float = g.zoom_target
	var pl0: Vector2 = g.S.player
	var rv: bool = g.rewards.visible
	g.ui.modal.show()
	ok(p.why_not() != "" and not p.enter(), "not while a menu is open")
	g.ui.modal.hide()
	ok(p.enter() and p.active and p.where == "space", "photo mode opens in space")
	ok(g.paused and not g.ui.visible and not g.rewards.visible and not g.wristlink.visible, "the sim pauses and the HUD, notices and cards hide")
	ok(p.panel != null and p.panel.visible and p.fx != null, "the photo panel shows")
	p.move_camera(Vector2(400, -120), 1.6)
	ok(g.camera.position.distance_to(cam0) > 50.0 and g.zoom > z0 * 1.4 and g.S.player == pl0, "the camera pans and zooms; the ship stays put")
	for i in range(40):
		p.move_camera(Vector2(5000, 0), 2.0)
	ok(p.pan.length() <= p.reach() + 0.1 and p.reach() >= p.SPACE_REACH and g.zoom <= z0 * p.SPACE_ZOOM.y + 0.001, "the camera keeps within reach of the ship")
	# ---- camera angles (v0.46): tilt, roll, the sun and presets
	var sy0: float = g.tilt_sy()
	ok(is_equal_approx(p.pitch, rad_to_deg(acos(sy0))), "photo mode starts at the game's own camera tilt")
	p.turn_camera(15.0, 10.0)
	ok(is_equal_approx(g.tilt_sy(), cos(deg_to_rad(p.pitch))) and g.tilt_sy() < sy0 and is_equal_approx(g.scale.y, g.tilt_sy()), "tilting squashes the world the way the game's camera does (every shader reads g.tilt_sy())")
	ok(is_equal_approx(p.roll, 10.0) and not g.camera.ignore_rotation and absf(g.camera.global_rotation - deg_to_rad(10.0)) < 0.001 and p.rolled(), "rolling turns the camera by exactly the roll")
	var vw: Vector2 = g.view_world()
	ok(vw.x > g.get_viewport_rect().size.x / g.zoom * 1.05, "a rolled camera culls a wider view, so the corners stay filled")
	p.turn_camera(500.0, -500.0)
	ok(p.pitch == p.PITCH.y and p.roll == -p.ROLL_MAX, "tilt and roll stop at their limits")
	var mats: Array = p._planet_mats()
	ok(not mats.is_empty(), "photo mode finds the planet materials")
	p.apply_preset(1)
	ok(str(p.PRESETS[p.preset][0]) == "eclipse" and p.sun_on and p.sun_dir().z < -0.5, "the eclipse preset puts the sun behind the planet")
	mats = p._planet_mats()
	var lit := not mats.is_empty()
	for pm in mats:
		var ld = (pm as ShaderMaterial).get_shader_parameter("light_dir")
		lit = lit and ld is Vector3 and (ld as Vector3).is_equal_approx(p.sun_dir())
	ok(lit, "and the planet, moon and giant are lit from there")
	ok(((g.camera.position as Vector2) - g.planet_view.ring_c).length() < 1.0 and absf(g.zoom * g.planet_view.radius - 0.3 * g.get_viewport_rect().size.y) < 1.0, "it frames the planet under the belt")
	p.set_sun(0.0, 1.0)
	ok(p.sun_dir().z > 0.9 and p.sun_dir().x > 0.0, "the sun can go in front of the planet too")
	p.apply_preset(4)
	ok(p.pitch == 0.0 and p.roll == 0.0 and not p.sun_on and is_equal_approx(g.tilt_sy(), 1.0), "the top-down preset looks straight down with the game's sun")
	p.turn_camera(30.0, 20.0)
	p.reset_camera()
	ok(is_equal_approx(p.pitch, rad_to_deg(acos(sy0))) and p.roll == 0.0 and p.pan == Vector2.ZERO, "reset puts the camera angle back too")
	p.set_sun(-60.0, -0.8)
	p.turn_camera(20.0, 15.0)
	p.toggle_hide()
	ok(p.hiding_self(), "your ship can be hidden")
	var old_f := [p.filter, p.frame, p.vignette, p.bloom, p.tilt]
	p.set_filter(0)
	p.set_frame(0)
	for k in ["vignette", "bloom", "tilt"]:
		p.set_strength(k, 0.0)
	ok(not p.fx.visible, "no filter, no effect: the filter layer is off")
	p.set_filter(3)
	var m: ShaderMaterial = p.fx.material
	ok(p.fx.visible and int(m.get_shader_parameter("mode")) == 3 and str(p.FILTERS[p.filter][0]) == "noir", "a filter (noir) turns the filter layer on")
	p.set_filter(p.FILTERS.size() + 1)
	ok(p.filter == 1, "filters cycle round")
	p.set_strength("vignette", 0.7)
	p.set_strength("bloom", 2.0)
	ok(is_equal_approx(float(m.get_shader_parameter("vignette")), 0.7) and is_equal_approx(float(m.get_shader_parameter("bloom")), 1.0), "vignette and bloom reach the shader, clamped")
	var fr: Rect2 = p.frame_rect(Vector2(1920, 1080), 1.0)
	ok(is_equal_approx(fr.size.x, 0.5625) and is_equal_approx(fr.position.x, 0.21875) and fr.size.y == 1.0, "a square frame bars the sides of a wide screen")
	fr = p.frame_rect(Vector2(1280, 1024), 2.39)
	ok(fr.size.x == 1.0 and absf(fr.size.y - 1.25 / 2.39) < 0.001, "a cinematic frame bars top and bottom")
	# the photo key leaves again (a real key event through the action map)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_BACKSLASH
	ev.pressed = true
	p._unhandled_input(ev)
	ok(not p.active and not p.hiding_self(), "the photo key leaves photo mode")
	ok(not g.paused and g.ui.visible and g.rewards.visible == rv and g.camera.position == cam0 and is_equal_approx(g.zoom, z0) and is_equal_approx(g.zoom_target, zt0), "leaving restores the camera, zoom, HUD and pause state exactly")
	ok(p.sy_override == 0.0 and is_equal_approx(g.tilt_sy(), sy0) and g.camera.rotation == 0.0 and g.camera.ignore_rotation and not p.rolled(), "and the game's own camera tilt and an unturned camera")
	var unlit := true
	for pm in p._planet_mats():
		unlit = unlit and (pm as ShaderMaterial).get_shader_parameter("light_dir") == null
	ok(unlit, "and the game's own sun on the planets")
	g.paused = true
	p.enter()
	p.exit()
	ok(g.paused, "a game paused before photo mode stays paused after it")
	g.paused = false
	# ---- on foot: the station concourse (mounted by the exchange)
	var room = _station_room()
	ok(room != null and p.foot_scene() == room, "on foot, photo mode finds the walkable scene")
	if room != null:
		room._process(0.0)
		var wpos: Vector2 = room.world.position
		var wsc: Vector2 = room.world.scale
		var vr: Rect2 = room.view_rect
		var pp: Vector2 = room.player.p
		var proc: int = room.process_mode
		var pv: bool = room.panel.visible
		var gp: bool = g.paused
		ok(p.enter() and p.where == "foot", "photo mode opens on foot")
		ok(room.process_mode == Node.PROCESS_MODE_DISABLED and g.paused and not room.panel.visible, "the scene freezes and its own panel hides")
		p.move_camera(Vector2(-300, 200), 1.5)
		ok(room.world.position != wpos and room.view_rect != vr and room.player.p == pp, "the free camera moves the view, not you")
		ok(is_equal_approx(room.world.scale.y / room.world.scale.x, wsc.y / wsc.x), "zooming keeps the on-foot camera angle")
		var vr1: Rect2 = room.view_rect
		p.turn_camera(20.0, 12.0)
		ok(is_equal_approx(room.world.rotation, -deg_to_rad(12.0)) and is_equal_approx(room.world.scale.y / room.world.scale.x, wsc.y / wsc.x) and p.sy_override == 0.0, "on foot the camera rolls but keeps its fixed tilt")
		ok(room.view_rect.size.x > vr1.size.x and room.view_rect.size.y > vr1.size.y, "the scene culls the turned view's whole box")
		p.toggle_hide()
		ok(p.hiding_self() and str(p.w.hide.text).begins_with("Show yourself"), "you can hide your character")
		p._rebake(room, room.world.scale)
		p.rebaked = true
		ok(p.exit(), "and leave again")
		ok(room.world.position == wpos and room.world.scale == wsc and room.world.rotation == 0.0 and room.view_rect == vr and room.process_mode == proc and room.panel.visible == pv and g.paused == gp,
			"leaving restores the scene's camera, panel, process and pause state")
		_leave_station()
	# ---- on foot: a scene mode (derelict boarding)
	g.ground.ensure_mode()
	if g.scenes.enter("derelict", {}):
		var dr = g.scenes.mode_node
		ok(dr != null and p.foot_scene() == dr and p.enter(), "photo mode works in a scene mode too (derelict)")
		var hp := dr.hud as Control
		ok(hp != null and not hp.visible, "the scene's HUD hides")
		p.move_camera(Vector2(100, 0), 0.8)
		p.exit()
		ok(hp.visible and dr.process_mode != Node.PROCESS_MODE_DISABLED, "and comes back")
		g.scenes.exit()
	# ---- screenshots
	var d := {"year": 2026, "month": 3, "day": 4, "hour": 5, "minute": 6, "second": 7}
	ok(p.file_name(d) == "contractor_20260304_050607.png" and p.shot_path(d) == "user://screenshots/contractor_20260304_050607.png", "screenshots are named user://screenshots/contractor_YYYYMMDD_HHMMSS.png")
	var dir := "user://test_photo_mode/"
	var img := Image.create(64, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.5, 0.9))
	p.set_frame(0)
	var path1: String = p.save_image(img, dir, d)
	ok(path1 == dir.path_join("contractor_20260304_050607.png") and FileAccess.file_exists(path1), "a save writes the PNG")
	var back := Image.load_from_file(ProjectSettings.globalize_path(path1)) if path1 != "" else null
	ok(back != null and back.get_width() == 64 and back.get_height() == 36, "the PNG holds the picture")
	p.set_frame(4)
	var path2: String = p.save_image(img, dir, d)
	var sq := Image.load_from_file(ProjectSettings.globalize_path(path2)) if path2 != "" else null
	ok(path2.ends_with("_2.png") and sq != null and sq.get_width() == 36 and sq.get_height() == 36, "a second shot in the same second gets its own name, cropped to the frame")
	ok(p.save_image(null, dir, d) == "", "no picture, no file")
	if DisplayServer.get_name() == "headless":
		ok(p.grab() == null, "headless: no screen to grab (capture is tested through save_image)")
	for f in [path1, path2]:
		if f != "":
			DirAccess.remove_absolute(f)
	DirAccess.remove_absolute(dir)
	p.set_filter(old_f[0])
	p.set_frame(old_f[1])
	for i in range(3):
		p.set_strength(["vignette", "bloom", "tilt"][i], float(old_f[2 + i]))
	if p.active:
		p.exit()

## v0.27 (issue #109): expanded achievements and the codex.
func test_codex_v27():
	var cx = g.codex
	var fe = cx.feats
	# --- data: every entry has text and a category, keys are unique
	var cats := {}
	for c in cx.cats():
		cats[str(c.key)] = true
	var seen := {}
	var dup := ""
	var bad := ""
	for e in cx.entries():
		if seen.has(str(e.key)):
			dup = str(e.key)
		seen[str(e.key)] = true
		if str(e.get("title", "")) == "" or str(e.get("text", "")).length() < 40 or str(e.get("hint", "")) == "" or not cats.has(str(e.get("cat", ""))):
			bad = str(e.key)
	ok(cx.total() >= 80 and cats.size() == 7, "the codex has %d entries in %d categories" % [cx.total(), cats.size()])
	ok(dup == "", "codex keys are unique %s" % dup)
	ok(bad == "", "every codex entry has a title, text, a hint and a known category %s" % bad)
	var empty_cat := ""
	for c in cats:
		if cx.in_cat(c).is_empty():
			empty_cat = c
	ok(empty_cat == "", "every codex category has entries %s" % empty_cat)
	var missing: Array = []
	for i in range(g.db.data.HULLS.size()):
		var h: Dictionary = g.db.hull(i)
		if cx.entry("ship_" + str(h.key)).is_empty():
			missing.append("ship_" + str(h.key))
		for m in ([] if h.has("earned") else fe.makers_of(str(h.brand))):
			if cx.entry("maker_" + m).is_empty():
				missing.append("maker_" + m)
	for p in g.db.planets:
		if cx.entry("world_" + str(p.get("type", ""))).is_empty():
			missing.append("world_" + str(p.get("type", "")))
	for k in g.universe.SITES:
		if cx.entry("site_" + k).is_empty():
			missing.append("site_" + k)
	for i in range(g.ladder.WARLORDS.size()):
		if cx.entry("thr_warlord_%d" % i).is_empty():
			missing.append("thr_warlord_%d" % i)
	for f in g.ground.FOES:
		if cx.entry("thr_foe_" + f).is_empty():
			missing.append("thr_foe_" + f)
	ok(missing.is_empty(), "every hull, maker, planet type, site kind, warlord and on-foot foe has a codex entry %s" % str(missing))
	for k in g.bosses.TABLE:
		if cx.entry("thr_boss_" + k).is_empty():
			missing.append("thr_boss_" + k)
	for k in g.dhunts.BEASTS:
		if cx.entry("thr_deep_" + k).is_empty() or not g.dhunts.NEWS_NAMES.has(k):
			missing.append("thr_deep_" + k)
	for k in preload("res://src/planets/giants/giants.gd").KINDS:
		if cx.entry("thr_giant_" + k).is_empty():
			missing.append("thr_giant_" + k)
	ok(missing.is_empty(), "so does every boss, giant beast and giant of space %s" % str(missing))
	var akeys := {}
	var adup := ""
	var tiered := 0
	var unknown := ""
	var cats_seen := {}
	for a in fe.all():
		if akeys.has(str(a.key)):
			adup = str(a.key)
		akeys[str(a.key)] = true
		if a.has("metric"):
			tiered += 1
			cats_seen[str(a.cat)] = true
			var m := str(a.metric)
			if not (m in fe.METRICS or m.begins_with("ladder_")) or not str(a.tier) in ["bronze", "silver", "gold"]:
				unknown = str(a.key)
	ok(adup == "", "achievement keys are unique %s" % adup)
	ok(tiered >= 50 and cats_seen.size() >= 11, "%d new tiered achievements across %d careers and loops" % [tiered, cats_seen.size()])
	ok(unknown == "", "every new achievement has a tier and a metric the checker knows %s" % unknown)
	# --- a new game: the first scan is silent and logs home
	g.S[cx.store_key] = cx.store_default()
	g.S.achievements = {}
	cx.scan()
	ok(cx.is_unlocked("sys_kepler") and cx.is_unlocked("world_temperate") and cx.is_unlocked("ship_cruiser") and cx.is_unlocked("maker_helix") and cx.is_unlocked("lore_charter") and cx.is_unlocked("guide_records"), "a new game's codex starts with home, its planet and the starter ship")
	ok(bool(cx.st().primed) and cx.unread() == 0, "the first scan is silent")
	ok(not cx.is_unlocked("sys_ember") and not cx.is_unlocked("thr_rust_gunship"), "undiscovered entries stay locked")
	# --- discovery from events
	var ember: int = int(g.db.systems[1].first)
	g.bus.emit_event("location_entered", {"wi": ember, "site": "", "how": "jump"})
	ok(cx.is_unlocked("sys_ember") and cx.is_new("sys_ember") and cx.is_unlocked("world_" + str(g.db.planets[ember].type)), "jumping to Ember Verge logs the system and its planet type")
	var last: String = str(g.ui.note_items[-1][0].get_meta("text", "")) if not g.ui.note_items.is_empty() else ""
	ok(last.begins_with("Codex entry added"), "a new entry shows a notice (%s)" % last)
	var site: Dictionary = g.universe.sites(0)[0]
	g.bus.emit_event("location_entered", {"wi": 0, "site": str(site.id), "how": "fly"})
	ok(cx.is_unlocked("site_" + str(site.kind)), "arriving at a %s logs it" % str(site.kind))
	g.bus.emit_event("ship_destroyed", {"who": "rust", "cls": "gunship", "p": Vector2.ZERO, "wi": 0, "by": "you"})
	g.bus.emit_event("ship_destroyed", {"who": "vharr", "cls": "frigate", "p": Vector2.ZERO, "wi": 0, "by": "you"})
	g.bus.emit_event("ship_destroyed", {"who": "rust", "cls": "corvette", "p": Vector2.ZERO, "wi": 0, "by": ""})
	ok(cx.is_unlocked("thr_rust_gunship") and cx.is_unlocked("fac_rust") and cx.is_unlocked("thr_vharr_heavy") and cx.is_unlocked("fac_vharr"), "destroying enemies logs them and their faction")
	ok(not cx.is_unlocked("thr_rust_corvette") and int(cx.st().kills) == 2, "only your own kills count")
	g.bus.emit_event("contract", {"id": "ground:1", "kind": "ground", "state": "done", "wi": 0, "illegal": false, "type": "clear", "foe": "husk"})
	ok(cx.is_unlocked("thr_foe_husk") and cx.is_unlocked("place_derelict_inside"), "an on-foot contract logs the derelict and its foes")
	cx.see_ship(_hull("ghostrunner"))
	ok(cx.is_unlocked("ship_ghostrunner") and cx.is_unlocked("maker_umbra") and not cx.is_unlocked("ship_nightjar"), "inspecting a hull at the Sales Hall logs it and its maker")
	cx.on_hazard("reactor")
	ok(cx.is_unlocked("thr_reactor"), "a derelict's reactor breach is logged")
	g.salvage.st().boxes = 3
	cx.scan()
	ok(cx.is_unlocked("lore_box_3") and not cx.is_unlocked("lore_box_4") and fe.unlocked("box1"), "each black box unlocks the next log (and Last words)")
	# --- the Vharr, a piece at a time
	var had: Dictionary = g.story.st().chains.duplicate(true)
	ok(not cx.is_unlocked("lore_makers") and not cx.is_unlocked("lore_vats") and not cx.is_unlocked("lore_sixth"), "a new pilot knows nothing of the Vharr's makers")
	for k in ["gunner", "brute", "leaper"]:
		cx.discover("thr_vh_" + k)
	g.S.stats.relics = 3
	g.contraband.st().hold["spawnglass"] = 1
	g.story.rec("dead_air").closed = true
	cx.scan()
	ok(cx.is_unlocked("lore_vats") and cx.is_unlocked("lore_sixth") and cx.is_unlocked("lore_lights") and not cx.is_unlocked("lore_makers"), "three kinds of soldier, three relics and the lost singers each explain something")
	g.story.rec("the_hunt").closed = true
	for i in range(g.db.planets.size()):
		if g.db.system_of(i) == int(g.db.system_by_key("concord_prime")):
			cx.visit_planet(i)
			break
	g.war.st().ended = 1
	cx.scan()
	cx.scan()
	ok(cx.is_unlocked("lore_people") and cx.is_unlocked("lore_first_hands") and cx.is_unlocked("guide_war"), "Concord Prime, the hunt and a war explain where people came from, the Clans' claim and the truce")
	g.war.st().ended = 0
	ok(cx.is_unlocked("thr_vh_sketh"), "and what a marshal is")
	ok(cx.is_unlocked("lore_makers") and cx.is_unlocked("lore_glass_memory"), "the Hollow Brood tells you who the makers are, and what the glass is")
	g.story.st().chains = had
	g.contraband.st().hold.erase("spawnglass")
	g.S.stats.relics = 0
	cx.mark_read("sys_ember")
	ok(not cx.is_new("sys_ember"), "reading an entry clears its NEW mark")
	# --- achievements from real career events
	g.ladder.on_complete(g.ladder.make_offer(0))
	var wo: Dictionary = g.ladder.make_offer(4)
	g.ladder.on_complete(wo)
	cx.scan()
	ok(fe.unlocked("ladder_drone") and fe.unlocked("warlord1"), "combat ladder contracts unlock their rung achievements")
	ok(cx.is_unlocked("thr_warlord_%d" % g.ladder.WARLORDS.find(str(wo.target))) and cx.st().warlords.size() == 1 and not fe.unlocked("warlord_all"), "the warlord you sank is logged by name")
	for i in range(23):
		g.bus.emit_event("ship_destroyed", {"who": "rust", "cls": "fighter", "p": Vector2.ZERO, "wi": 0, "by": "you"})
	cx.scan()
	ok(fe.unlocked("kills25") and cx.is_unlocked("thr_rust_fighter"), "25 kills unlock Gun for hire")
	# rescue
	var rl = g.roles
	g.S.current = 0
	g.S.player = Vector2(0, 60)
	var o: Dictionary = rl.offers(0)[0]
	o.tier = 0
	rl.accept(int(o.id))
	var r: Dictionary = rl.rescue(int(o.id))
	r.wi = 0
	r.p = Vector2(2200, 0)
	g.S.player = r.p + Vector2(20, 0)
	g.S.velocity = Vector2.ZERO
	rl.tick = 1.0
	rl.step(0.1, false)
	g.S.player = Vector2(0, 60)
	rl.tick = 1.0
	rl.step(0.1, true)
	cx.scan()
	ok(fe.unlocked("rescue1"), "delivering a rescue unlocks Lifeline")
	# a meteor storm, ridden out
	var te = g.travel_events
	g.S.play_time = 5000.0
	g.guided.st().step = "done"
	g.S[te.store_key] = te.store_default()
	var ev: Dictionary = _tev_start("storm")
	g.S.player = ev.p
	_tev_run(te.FORECAST, 0.5)
	for i in range(int(te.EVENT_MAX.storm / 0.25) + 8):
		g.S.flag_hp = g.combat.flag_max()
		g.S.relaunch = 0.0
		te.step(0.25)
		if te.ev.is_empty():
			break
	cx.scan()
	ok(fe.unlocked("tev_storm") and cx.is_unlocked("thr_storm") and cx.is_unlocked("guide_travel"), "riding out a meteor storm unlocks its achievement and codex entries")
	# owning ships by maker and class
	g.S.hull_owned = [0, _hull("kestrel"), _hull("forge")]
	cx.scan()
	ok(fe.unlocked("own3") and fe.unlocked("own_large") and not fe.unlocked("makers6") and cx.is_unlocked("maker_wartech"), "owning ships unlocks the ship achievements and logs their makers")
	ok(fe.metric("makers") == 2.0, "makers count collaborations once each")
	# --- old saves keep their achievements
	var s := fixture("demo")
	if not s.is_empty():
		var old: Dictionary = s.get("achievements", {}).duplicate()
		var gal: Dictionary = s.get("galaxy", {})
		g.db.build_galaxy(int(gal.get("seed", g.db.DEFAULT_GALAXY_SEED)), int(gal.get("size", g.db.GALAXY_SYSTEMS)))
		g.S = g.saver.migrate(s)
		g.rebuild_all()
		var kept := true
		for k in old:
			kept = kept and bool(g.S.achievements.get(k, false)) == bool(old[k])
		ok(not old.is_empty() and kept, "a v0.21 save keeps its %d achievements" % old.size())
		ok(g.S.has("codex") and g.S.codex.seen is Dictionary and not bool(g.S.codex.primed), "an older save gains the codex store")
		var last0 = g.ui.note_items[-1][0] if not g.ui.note_items.is_empty() else null
		cx.scan()
		var last1 = g.ui.note_items[-1][0] if not g.ui.note_items.is_empty() else null
		ok(cx.count() > 0 and cx.unread() == 0 and last1 == last0, "an older save catches its codex up quietly")
		kept = true
		for k in old:
			kept = kept and bool(g.S.achievements.get(k, false)) == bool(old[k])
		ok(kept, "the catch-up keeps every old achievement")
		g.db.build_galaxy(g.db.DEFAULT_GALAXY_SEED, g.db.GALAXY_SYSTEMS)
		t.fresh()
		cx.scan()
	# --- the window
	ok(g.ui.hub_of("codex") == "records" and g.ui.hub_of("achievements") == "records", "codex and achievements share the Records app")
	ok(g.controls.by_id.has("win_codex") and g.controls.bindings("win_codex", "kb").is_empty() and g.controls.label("win_codex", "kb") == g.controls.label("wristlink", "kb"), "the records window is a rebindable action, reached through the Wristlink by default")
	var conflicts: Array = g.controls.conflicts("win_codex", "kb") if g.controls.has_method("conflicts") else []
	ok(conflicts.is_empty(), "its key clashes with nothing %s" % str(conflicts))
	var quick := false
	for q in g.controls.quick_entries():
		if str(q[2]) == "win_codex":
			quick = true
	ok(quick, "the pad quick menu lists the records window")
	cx.ui_cat = "ships"
	cx.ui_entry = "ship_nightjar"
	g.ui.open("codex")
	var texts := _texts(g.ui.body)
	ok(g.ui.tab == "codex" and g.ui.win.visible and texts.has("???") and texts.has("Not yet discovered.  Hint: Own or inspect the Nightjar."), "the codex shows a locked entry as ??? with its hint")
	cx.ui_entry = "ship_cruiser"
	g.ui.refresh()
	texts = _texts(g.ui.body)
	ok(texts.has(str(cx.entry("ship_cruiser").text)), "an unlocked entry shows its text")
	g.ui.open("achievements")
	var cards := 0
	for n in g.ui.body.find_children("*", "PanelContainer", true, false):
		if n.has_meta("key"):
			cards += 1
	ok(cards == fe.all().size(), "the achievements page shows every achievement (%d)" % cards)
	cx.ui_ach_cat = "Ships"
	g.ui.refresh()
	cards = 0
	for n in g.ui.body.find_children("*", "PanelContainer", true, false):
		if n.has_meta("key"):
			cards += 1
	var n_ships: int = fe.all().filter(func(a): return fe.cat_of(a) == "Ships").size()
	ok(cards == n_ships and cards < fe.all().size(), "the category filter narrows the list (%d ships)" % cards)
	cx.ui_ach_cat = ""
	g.ui.close()
	g.wristlink.open_records("achievements")
	ok(g.ui.win.visible and g.ui.tab == "achievements", "the Wristlink's Records app opens on the achievements")
	g.ui.close()

## Every Label's text under a node.
func _texts(n: Node) -> Array:
	var out: Array = []
	for c in n.find_children("*", "Label", true, false):
		out.append(str(c.text))
	return out

# ------------------------------------------------------ v0.28 collisions

## Crash the ship into the hub (a solid station at the planet's centre) at a
## closing speed; returns hull + shields lost.
func _crash_hub(speed: float) -> float:
	var pl = g.pilot
	var cb = g.combat
	for k in pl.SUBSYSTEMS:
		pl.st().sub[k] = 1.0
	g.S.relaunch = 0.0
	g.S.flag_hp = cb.flag_max()
	pl.st().sh_f = -1.0
	pl.st().sh_r = -1.0
	g.damage.st().scar = 0.0
	g.ship.bump_t = 0.0
	g.S.facing = -PI / 2
	var before: float = cb.flag_hp() + pl.shield("f") + pl.shield("r")
	g.S.velocity = Vector2(0, -speed)
	g.S.player = g.ship.collide(Vector2(0, float(g.ship.bodies(int(g.S.current))[0][1]) + g.ship.SHIP_R - 4.0), 0.016)
	if cb.flag_down() or g.damage.spread.crit() > 0.0:
		return INF
	return before - (cb.flag_hp() + pl.shield("f") + pl.shield("r"))

## v0.191 field cruise: rocks near no longer block cruise; it runs slower
## (FIELD_MULT) with a deflector that slides you off rocks unharmed.
func test_field_cruise():
	var sh = g.ship
	var wi := int(g.S.current)
	g.S.worlds[wi].warships = []
	var rock = null
	for r in g.S.worlds[wi].rocks:
		var ok_spot := true
		for b in sh.bodies(wi):
			if Vector2(r.p).distance_to(b[0]) < float(b[1]) + sh.CRUISE_CLEAR + 900.0:
				ok_spot = false
		if ok_spot and float(r.size) > 10.0:
			rock = r
			break
	ok(rock != null, "field cruise: a rock away from the station to test with")
	if rock == null:
		return
	g.S.fuel = 100.0
	g.S.player = Vector2(rock.p) + Vector2(0, float(rock.size) * sh.ROCK_SOLID + sh.SHIP_R + 120.0)
	g.S.velocity = Vector2.ZERO
	ok(sh.cruise_block(Vector2.ZERO) == "rocks near", "field cruise: lightspeed's check still sees the rocks")
	ok(sh.cruise_block(Vector2.ZERO, true) == "", "field cruise: cruise itself is clear among rocks")
	sh.cruise_toggle = true
	for _i in range(200):
		sh.fly(Vector2(1, 0), 1.0 / 60.0)
		g.S.player = Vector2(rock.p) + Vector2(0, float(rock.size) * sh.ROCK_SOLID + sh.SHIP_R + 120.0)
	var top := float(sh.st.top)
	ok(sh.cruising() and sh.cruise_field, "field cruise: engages inside the field")
	var spd: float = (g.S.velocity as Vector2).length()
	ok(spd > top * 2.5 and spd < top * sh.CRUISE_MULT * 0.9, "field cruise: faster than flight, slower than open cruise (%.0f vs top %.0f)" % [spd, top])
	# a rock in the way at field cruise speed: glance off, no damage
	g.S.flag_hp = g.combat.flag_max()
	var hp0: float = g.combat.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r")
	sh.bump_t = 0.0
	var rr: float = float(rock.size) * sh.ROCK_SOLID + sh.SHIP_R
	g.S.velocity = Vector2(0, -spd)
	g.S.player = sh.collide(Vector2(rock.p) + Vector2(3, rr - 4.0), 0.016)
	var hp1: float = g.combat.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r")
	ok(is_equal_approx(hp0, hp1), "field cruise: the deflector takes a rock with no damage")
	ok(Vector2(g.S.player).distance_to(rock.p) >= rr - 0.1, "field cruise: the rock still pushes the ship out")
	sh.cruise_toggle = false
	for _i in range(120):
		sh.fly(Vector2.ZERO, 1.0 / 60.0)
	ok(not sh.cruising() and not sh.cruise_field, "field cruise: drops out when released")

## Holes where the shots land (damage.gd wounds, art/hull_marks.gd).
func test_hull_wounds():
	var dm = g.damage
	var HM = dm.HullMarks
	g.S.player = Vector2(2000, 0)
	g.S.facing = 0.0
	dm.repaired()
	ok(dm.wounds().is_empty() and dm.plate_cost() == 0.0, "wounds: a whole hull has none")
	# side matters: shots from astern land astern
	var mx: float = g.combat.flag_max()
	dm.on_hull_hit(mx * 0.01, g.S.player + Vector2(-300, 0))
	ok(dm.wounds().is_empty(), "wounds: a graze doesn't tear the hull")
	dm.on_hull_hit(mx * 0.12, g.S.player + Vector2(-300, 0))
	ok(dm.wounds().size() == 1 and float(dm.wounds()[0].x) < 0.0, "wounds: a hit from astern opens a hole astern")
	g.S.facing = PI
	dm.on_hull_hit(mx * 0.12, g.S.player + Vector2(-300, 0))
	ok(dm.wounds().size() == 2 and float(dm.wounds()[1].x) > 0.0, "wounds: ...and in the nose once you turn it to them")
	g.S.facing = 0.0
	var share := func(): return dm.wounds().reduce(func(a, w): return a + float(w.c), 0.0)
	ok(absf(share.call() + dm.pend - dm.scar()) < 0.002, "wounds: they hold the structural damage between them")
	for i in range(40):
		dm.on_hull_hit(mx * 0.04, g.S.player + Vector2.from_angle(i * 2.4) * 300.0)
	ok(dm.wounds().size() <= dm.MAX_WOUNDS and dm.wounds().size() >= 4, "wounds: many hits, never more than %d holes (%d)" % [dm.MAX_WOUNDS, dm.wounds().size()])
	ok(dm.wounds().all(func(w): return absf(float(w.x)) <= 1.0 and absf(float(w.y)) <= 1.0 and float(w.k) <= 1.0), "wounds: all of them on the hull")
	# mended in space: plates, which a yard swaps for a fee
	dm.st().scar = 0.1
	dm.sync()
	var plates: int = dm.wounds().size() - dm.open_wounds().size()
	ok(plates > 0 and absf(share.call() - (0.1 - dm.pend)) < 0.002, "wounds: repairs in space leave plates over them (%d)" % plates)
	ok(dm.plate_cost() > 0.0 and g.pilot.repair_cost() >= dm.plate_cost(), "wounds: a yard asks a little to replace the plates")
	var box := {"damage": JSON.parse_string(JSON.stringify(g.S.damage))}
	dm.store_migrate(box, 1)
	ok(box.damage.wounds.size() == dm.wounds().size() and box.damage.wounds[0].s is int, "wounds: they survive a save")
	box.damage.wounds = [{"x": 1}, 4]
	dm.store_migrate(box, 1)
	ok(box.damage.wounds.is_empty(), "wounds: a broken entry is dropped")
	dm.repaired()
	ok(dm.wounds().is_empty() and dm.scar() == 0.0, "wounds: the yard makes the hull like new")
	dm.st().scar = 0.2
	dm.sync()
	ok(absf(share.call() - 0.2) < 0.002, "wounds: an old save's hull damage turns into holes")
	dm.repaired()
	# the cutting itself, on a plain block of hull
	var w := 60
	var h := 40
	var d := 24
	var px := PackedByteArray()
	px.resize(w * (1 + d) * h * 4)
	var q := {"w": w, "h": h, "d": d, "fine": 0.5}
	for y in range(5, 35):
		for x in range(5, 55):
			for z in range(20):
				var i: int = (y * w * (1 + d) + (1 + z) * w + x) * 4
				px[i] = 8
				px[i + 3] = 255
			var c: int = (y * w * (1 + d) + x) * 4
			px[c] = 20
			px[c + 1] = 8
			px[c + 2] = 255
			px[c + 3] = 255
	q.px = px
	var e: Vector2 = HM.entry(q, Vector2(-1, 0), 0.0, 0.2)
	ok(e.x < -0.4 and absf(e.y) < 0.2, "wounds: a shot is followed to where it meets the hull (%s)" % e)
	var wound := {"x": 0.0, "y": 0.0, "k": 1.0, "s": 5, "t": 0.0, "c": 0.075, "p": false}
	var cut := func() -> Dictionary: return {"w": w, "h": h, "d": d, "px": HM.carve(q, [wound])}
	var glow := func(o: Dictionary) -> int:
		var n := 0
		for i in range(0, o.px.size(), 4):
			n += 1 if o.px[i + 3] > 127 and o.px[i] == 30 else 0
		return n
	var hot: Dictionary = cut.call()
	ok(HM.top(hot, 30, 20) < 17 and HM.top(q, 30, 20) == 20, "wounds: the hole is cut into a copy (depth %d)" % HM.top(hot, 30, 20))
	ok(HM.top(hot, 6, 6) == 20, "wounds: the rest of the hull is untouched")
	var bad := 0
	for y in range(h):
		for x in range(w):
			var t: int = HM.top(hot, x, y)
			if t > 0 and hot.px[(y * w * (1 + d) + t * w + x) * 4 + 3] < 128:
				bad += 1
	ok(bad == 0, "wounds: the hull's map agrees with its voxels (%d off)" % bad)
	wound.t = 100.0
	ok(glow.call(hot) > 0 and glow.call(cut.call()) == 0, "wounds: torn edges glow, then cool")
	wound.p = true
	ok(HM.top(cut.call(), 30, 20) >= 20, "wounds: a plate closes the hole")
	ok(HM.sig_of([wound]) != HM.sig_of([]), "wounds: a change means a new cut")

func test_collisions_v28():
	var dm = g.damage
	var cb = g.combat
	var wi := int(g.S.current)
	g.S.worlds[wi].warships = []
	ok(g.base.hub_kind(wi) != "none", "collisions: the start has a solid hub to test against")
	var top: float = float(g.ship.st.top)
	ok(_crash_hub(40.0) == 0.0, "collisions: a docking nudge (40) does nothing")
	ok(g.S.player.distance_to(Vector2.ZERO) >= float(g.ship.bodies(int(g.S.current))[0][1]) + g.ship.SHIP_R - 0.1, "collisions: the station still pushes the ship out")
	var slow := _crash_hub(110.0)
	var cruise := _crash_hub(top)
	var fast := _crash_hub(top * 1.6)
	ok(slow > 0.0 and slow < cb.flag_max() * 0.03, "collisions: a slow scrape (110) barely scratches (%.1f)" % slow)
	ok(cruise > slow * 4.0, "collisions: a cruise-speed hit (%.0f) hurts far more (%.1f)" % [top, cruise])
	ok(fast > cruise * 2.5, "collisions: a boosted crash is serious (%.1f)" % fast)
	ok(dm.crash_frac(top, top) < 0.3, "collisions: a cruise hit costs under 30%% of a hull (%.2f)" % dm.crash_frac(top, top))
	# cruise-speed hits never kill, even on a shattered hull
	_crash_hub(0.0)
	g.S.flag_hp = 2.0
	g.pilot.st().sh_f = 0.0
	g.ship.bump_t = 0.0
	g.S.velocity = Vector2(0, -top)
	g.S.player = g.ship.collide(Vector2(0, float(g.ship.bodies(int(g.S.current))[0][1]) + g.ship.SHIP_R - 4.0), 0.016)
	ok(not cb.flag_down() and cb.flag_hp() >= 1.0, "collisions: a cruise-speed crash always leaves 1 hull")
	# ship on ship: relative speed counts, and the other ship is hurt too
	_crash_hub(0.0)
	g.S.player = Vector2(2000, 0)
	g.S.velocity = Vector2.ZERO
	var foe: Dictionary = cb.spawn(wi, "rust", "corvette", Vector2(2040, 0))
	foe.aggro = true
	g.ship.ship_seen = {}
	g.ship.collide(Vector2(1990, 0), 0.016)          # sees where it is
	foe.p = Vector2(2040 - 1.6, 0)                    # it closes at 100 per second
	g.ship.bump_t = 0.0
	g.S.velocity = Vector2(top * 0.4, 0)
	var hp0: float = cb.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r")
	var fhp0: float = float(foe.hp) + float(foe.sh)
	foe.a = 0.0
	var gap: float = g.dogfight.half(foe).x + g.ship.solid_r()
	g.S.player = g.ship.collide(foe.p - Vector2(gap - 6.0, 0), 0.016)
	ok(not cb.flag_down() and cb.flag_hp() + g.pilot.shield("f") + g.pilot.shield("r") < hp0, "collisions: ramming a ship hurts you")
	ok(float(foe.hp) + float(foe.sh) < fhp0 or not (foe in g.S.worlds[wi].warships), "collisions: ...and the ship you rammed")
	ok(g.S.player.distance_to(foe.p) >= gap - 0.1 and (g.S.velocity as Vector2).x < 0.0, "collisions: ships push each other apart")
	ok(dm.crash_frac(top * 0.4 + 100.0, top) > dm.crash_frac(top * 0.4, top), "collisions: closing speeds add up head-on")
	g.S.worlds[wi].warships = []
	# your own fleet and disabled hulks are not solid
	var mine: Dictionary = cb.spawn(wi, "you", "fighter", Vector2(2000, 0))
	var hulk: Dictionary = cb.spawn(wi, "rust", "fighter", Vector2(2000, 0))
	hulk.disabled = true
	ok(not g.ship.solid_ship(mine) and not g.ship.solid_ship(hulk), "collisions: your own escorts and disabled hulks don't block you")
	g.S.worlds[wi].warships = []
	# autopilot parks off the hub's hull rather than flying into it
	ok(g.ship.standoff(Vector2.ZERO) > float(g.ship.bodies(int(g.S.current))[0][1]), "collisions: the autopilot stops short of the station")
	ok(g.ship.standoff(Vector2(5000, 5000)) == 0.0, "collisions: ...and flies right to an open-space waypoint")
	# the great exchange's body is solid; the docking approach flies
	# you through a dock's mouth onto a bay inside it
	var exs: Array = g.exchange.spots(wi)
	if not exs.is_empty():
		var hull: Vector2 = (exs[0] as Vector2) + Vector2(g.exchange.RING_R * 0.6, 0)
		g.S.velocity = Vector2.ZERO
		g.S.player = hull
		g.ship.fly(Vector2.ZERO, 0.016)
		ok(Vector2(g.S.player).distance_to(hull) > 2.0, "collisions: the exchange's body is solid outside a docking approach")
		var bay: Vector2 = g.exchange.dock_for(exs[0], "XL").bay
		g.exchange.appr = {"t": 0.0, "path": [bay], "face": PI, "home": false, "opts": {}, "k": 0.0}
		g.S.player = bay
		g.ship.fly(Vector2.ZERO, 0.016)
		ok(Vector2(g.S.player).distance_to(bay) < 0.5, "collisions: the docking approach flies you in onto a bay")
		g.S.player = bay
		g.S.velocity = Vector2.ZERO
		g.ship.fly(Vector2.RIGHT, 0.05)
		ok(Vector2(g.S.player).distance_to(bay) < 0.01, "collisions: ...and thrust doesn't push you off it")
		# art still in the loader's queue holds a landing at home only a moment
		var ex = g.exchange
		var queue: Array = g.loader.jobs
		g.loader.jobs = [func(): pass]
		ex.appr = {"t": ex.APPROACH_T, "path": [], "face": 0.0, "home": true, "opts": {}, "k": 1.0, "scene": ex.HANGAR}
		ex.step_approach(0.1)
		ok(not ex.appr.is_empty(), "landing at home: a moment for the art to load")
		ex.step_approach(ex.ART_WAIT)
		ok(ex.appr.is_empty() and str(ex.tr.get("scene", "")) == ex.HANGAR, "landing at home: then you land, however much is still loading")
		ResourceLoader.load_threaded_get(ex.HANGAR)
		ex.tr = {}
		g.loader.jobs = queue
		g.exchange.appr = {}
		g.S.player = Vector2(0, 400)
	# last, since dying moves you to the med bay
	ok(_crash_hub(top * 2.6) == INF, "collisions: a full-boost head-on crash can cost you the ship")
	g.damage.repaired()
	g.S.relaunch = 0.0
	g.S.flag_hp = cb.flag_max()

# ------------------------------------------------------------ v0.28 traffic

## NPC traffic: every station has a home fleet sized by its kind, ships have
## real jobs and cargo, use the lanes one at a time, and really travel between
## stations.
func test_traffic_v28():
	var tf = g.traffic
	tf.build()
	ok(tf.stations.size() > 0 and tf.agents.size() > tf.stations.size(), "traffic: every station gets a home fleet (%d ships, %d stations)" % [tf.agents.size(), tf.stations.size()])
	var big := 0
	var small := 99
	for st in tf.stations:
		big = maxi(big, int(st.cap))
		small = mini(small, int(st.cap))
	ok(big > small, "traffic: fleet size follows the station's size and type")
	var roles := {}
	for a in tf.agents:
		roles[str(a.role)] = true
	ok(roles.has("hauler") and roles.has("miner") and roles.has("courier") and roles.has("police") and roles.has("bandit"), "traffic: haulers, couriers, miners, police and bandits all fly (%s)" % str(roles.keys()))
	# a hauler's trip goes to another real station and back
	var h: Dictionary = {}
	for a in tf.agents:
		if str(a.role) == "hauler" and not a.has("lead"):
			h = a
			break
	h.plan = []
	tf.plan(h)
	var to := -1
	for lg in h.plan:
		if str(lg.k) == "jump":
			to = int(lg.to)
			break
	ok(to < 0 or (to != int(h.home) and tf.st_by_wi.has(to)), "traffic: haulers fly to another station")
	ok(to < 0 or (not h.cargo.is_empty() and int(h.value) > 0), "traffic: haulers carry real cargo with a value")
	# run the sim a while: the lanes never hold two ships one way, and ships come and go
	var wi := int(g.S.current)
	var seen_jump := false
	var seen_dock := false
	var lanes_ok := true
	for _i in range(1500):
		tf.step(0.2)
		g.time += 0.2
		var inbound := 0
		for a in tf.agents:
			var lg: Dictionary = a.leg
			if str(lg.k) == "jump":
				seen_jump = true
			if str(lg.k) == "dock" and int(lg.wi) != int(a.home):
				seen_dock = true
			if str(lg.k) == "fly" and str(lg.get("lane", "")) == "in" and int(lg.wi) == wi:
				inbound += 1
		if inbound > 1:
			lanes_ok = false
	ok(lanes_ok, "traffic: one ship at a time in the inbound lane")
	ok(seen_jump and seen_dock, "traffic: ships jump out and dock at other stations")
	ok(tf.count_in(wi) <= 16, "traffic: volume around a station stays sensible (%d)" % tf.count_in(wi))
	for a in tf.agents_in(wi):
		var w: Array = tf.where(a)
		ok(w[0] != null, "traffic: a flying ship has a position")
		break

## A ship that leaves the hangar while you are in it is outside when you
## launch, waits for its clearance and jumps; the one still boarding follows
## you out through the same dock.
func test_departures():
	var tf = g.traffic
	var dep = tf.departures
	tf.build()
	var wi := -1
	for st in tf.stations:
		if bool(st.main) and not bool(st.get("own", false)):
			wi = int(st.wi)
			break
	var was := int(g.S.current)
	g.S.current = wi
	var pt: Dictionary = g.exchange.dock_for(g.exchange.spots(wi)[0], "S", wi)
	# (ships an event called up, purpose.gd, come and go on their own)
	var fleet: Array = tf.agents.filter(func(a): return str(a.role) in tf.ROLES).map(func(a): return int(a.id))
	var visitors := func(): return tf.agents.filter(func(a): return str(a.role) == "visitor" and not a.has("berth"))
	dep.arrive()
	for age in [400.0, 20.0, 4.0]:
		dep.gone({"model": "vx_ship_mule"}, "Mule")
		dep.left[-1].at -= age
	dep.emerge(null, pt)
	var out: Array = visitors.call()
	ok(out.size() == 2, "departures: ships that left moments ago are outside, one from long ago has jumped (%d)" % out.size())
	var near := out.all(func(a): return tf.where(a)[0] != null and (tf.where(a)[0] as Vector2).distance_to(pt.door) < 900.0)
	ok(near and str(out[0].model) == "vx_ship_mule" and str(out[0].tag) == "Mule", "departures: they are near the dock, the same hulls you saw")
	ok((tf.where(out[0])[0] as Vector2).distance_to(tf.where(out[1])[0]) > 60.0, "departures: each has a place of its own")
	var solid: Array = g.exchange.bodies(wi)
	ok([0, 1, 2, 3, 4].all(func(n): return not solid.any(func(q): return dep.wait_at(pt, n).distance_to(q[0]) < float(q[1]))), "departures: nobody waits inside the station's hull")
	ok(out.all(func(a): return not tf.raidable(a)), "departures: no contract picks a passing visitor")
	# the next one follows you out through the gate
	var fo: Dictionary = dep.follow({"model": "vx_ship_sparrow", "name": "Sparrow"}, pt, 2, 4.0)
	ok((tf.where(fo)[0] as Vector2).distance_to(pt.bay) < 1.0 and dep.at_gate(pt) and dep.took(pt, pt.bay), "departures: a ship still loading waits in its bay and has the gate held open")
	for _i in range(900):
		tf.step(0.2)
		g.time += 0.2
	ok(visitors.call().is_empty() and not dep.at_gate(pt), "departures: they all jump out in the end")
	ok(fleet.all(func(id): return not tf.agent(id).is_empty()), "departures: the station's own fleet is untouched")
	dep.arrive()
	g.S.current = was
	tf.build()

## Patrols scan ships that pass close, and turn into an intercepting police
## wing when you are wanted (level 2+) in a lawful system.
func test_traffic_police_v28():
	var tf = g.traffic
	tf.build()
	var wi := int(g.S.current)
	var si: int = g.db.system_of(wi)
	var cop: Dictionary = {}
	for a in tf.agents:
		if str(a.role) == "police" and not a.has("lead"):
			cop = a
			break
	ok(not cop.is_empty(), "police: lawful stations fly patrols")
	if cop.is_empty():
		return
	# put the patrol on a route in this system, right beside you
	var p: Vector2 = g.S.player
	cop.plan = []
	cop.leg = {"k": "work", "wi": wi, "c": p + Vector2(60, 0), "dur": 999.0, "t": 0.0, "face": 0.0}
	ok(not tf.police_near(p, 200.0).is_empty(), "police: a patrol beside you is found as a scanner")
	if g.universe.lawful(si):
		ok(str(g.contraband.scanner_near().get("by", "")) == "police", "police: patrols scan you in lawful space")
		var before: int = g.law.police_here(g.S.worlds[wi])
		g.law.set_wanted(si, 2)
		tf.step_police(wi)
		ok(str(cop.leg.k) == "engaged", "police: a patrol breaks off to intercept a wanted pilot")
		ok(g.law.police_here(g.S.worlds[wi]) > before, "police: the patrol joins the fight as police warships")
		ok(tf.where(cop)[0] == null, "police: the patrol's route ship is replaced by the combat ship")
		for _i in range(int(tf.ENGAGED_T / 0.25) + 4):
			tf.tick(cop, 0.25, wi)
		ok(str(cop.leg.k) != "engaged", "police: the patrol goes back to its station after the chase")
		g.law.set_wanted(si, 0)
	else:
		g.law.set_wanted(si, 2)
		tf.step_police(wi)
		ok(str(cop.leg.k) != "engaged", "police: no interceptions outside the law")
		g.law.set_wanted(si, 0)

## Customs only scan at public stations in lawful space: landing at your own
## base never gets you scanned.
func test_no_home_customs():
	var cb = g.contraband
	cb.scan_t = -1.0
	var started := false
	for _i in range(40):
		cb.dock_scanned = false
		cb.step_scan(0.1, true)
		if cb.scan_t >= 0.0:
			started = true
			cb.scan_t = -1.0
	ok(not cb.public_dock(), "customs: your own base isn't a public station")
	ok(not started, "customs: no docking scans at your own base")

## #98: the UI kit. One palette (ui_style.gd tokens, aliased by ui.gd), the
## Sheet frame, type roles, the prompt chip, notifications, cards and the
## icon set for every app and contract type.
func test_ui_kit():
	var Kit = preload("res://src/ui/ui_kit.gd")
	var Style = preload("res://src/ui/ui_style.gd")
	var ui = g.ui
	var pal := {ui.C_TEXT: Style.TEXT, ui.C_DIM: Style.DIM, ui.C_ACC: Style.ACCENT, ui.C_GOLD: Style.GOLD, ui.C_BAD: Style.BAD,
		ui.C_CYAN: Style.CYAN, ui.C_GOOD: Style.GOOD, ui.C_STEEL: Style.STEEL, ui.C_GUN: Style.GUN, ui.C_STEEL_LIGHT: Style.STEEL_LIGHT}
	var same := true
	for k in pal:
		same = same and k == pal[k]
	ok(same and Kit.PALETTE.ice == Style.ACCENT and Kit.PALETTE.danger == Style.BAD, "palette lock: ui.gd's colours are ui_style.gd's tokens")
	var s1: StyleBox = Kit.sheet(true)
	ok(s1 == Kit.sheet(true) and s1 != Kit.sheet(false) and Kit.sheet(false, Style.EXCHANGE) != Kit.sheet(false), "the Sheet frame is cached, with a focused and a brand-tinted look")
	var head: Label = Kit.text(ui, "heading", "cargo", Style.ACCENT)
	var body: Label = Kit.text(ui, "body", "Some text")
	var big: Label = Kit.text(ui, "display", "240K CR", Style.GOLD)
	ok(head.text == "CARGO" and head.get_theme_font("font") == ui.ui_caps and body.get_theme_font("font") == ui.ui_font and big.get_theme_font("font") == ui.ui_title, "type roles: tracked caps headings, body text, Exo 2 display numbers")
	g.controls.set_device("kb")
	var chip: HBoxContainer = Kit.prompt_chip(g, "wristlink", "Wristlink")
	ok((chip.get_child(0) as Label).text == g.controls.label("wristlink") and (chip.get_child(1) as Label).text == "Wristlink", "the prompt chip shows the live key")
	var n: PanelContainer = Kit.notice(ui, "Hello", Style.GOOD)
	ok(n.get_theme_stylebox("panel") == Kit.notice_box(Style.GOOD) and ui._toast_box(Style.GOOD) == Kit.notice_box(Style.GOOD), "toasts and the Home log share one notification card")
	var cd: VBoxContainer = Kit.card(ui, "danger", "Ship destroyed", ["Line"], [["OK", func(): pass]])
	ok(str(cd.get_meta("card")) == "danger" and cd.get_child_count() == 3, "one card frame with variants")
	var icons_ok := true
	for k in ["home", "jobs", "map", "inventory", "ship", "corp", "factions", "exchange", "craft", "records", "combat", "onfoot", "salvage", "backroom", "rescue", "race"]:
		icons_ok = icons_ok and Style.has_icon(k)
	ok(icons_ok, "voxel icons for every app and contract type")
	for x in [head, body, big, chip, n, cd]:
		x.free()

## #98: nothing is orphaned. Every feature from the UI audit, every old
## window id, every hotkey and every kiosk kind has a route into the
## Wristlink, and every app and page is reachable on keyboard, pad and touch.
func test_hub_reachability():
	var Routes = preload("res://src/ui/routes.gd")
	var ui = g.ui
	var c = g.controls
	var hub = ui.hub
	# the table itself: 10 apps, each page in exactly one app
	var seen := {}
	var dup: Array = []
	for a in Routes.APPS:
		for s in a[3]:
			if seen.has(s[0]):
				dup.append(s[0])
			seen[s[0]] = true
	ok(Routes.APPS.size() == 7 and dup.is_empty(), "seven apps, each page in one app %s" % str(dup))
	# every page builds
	var empty: Array = []
	for p in Routes.pages():
		ui.open(p)
		if ui.tab != p or not ui.win.visible or ui.body.get_child_count() == 0 or Routes.app_of(p) != hub.app:
			empty.append(p)
	ok(empty.is_empty(), "every page of every app opens and builds %s" % str(empty))
	# every feature in the audit (audit.md sections 2-6) has a route
	var audit := ["upgrades", "shipyard", "refit", "career", "inventory", "fleet", "military", "industry", "sectors", "bottleneck",
		"jobs", "combat_ladder", "research", "foreign_tech", "factions", "reputation", "criminal_record", "colonies", "goals",
		"galaxy", "system_map", "local_map", "buyers_guide", "ore_prices", "trade_terminal", "cargo_contracts",
		"cargo_insurance", "codex", "achievements", "settings", "controls", "contracts_onfoot", "back_room",
		"law", "fines", "prison", "contraband", "companions", "crew", "haulers", "rentals", "mining_wing", "wingmen",
		"dropship_crew", "rescue_calls", "merc_board", "mining_contracts", "crafting", "crafting_grid", "craft_goals", "craft_queue",
		"nearest_bench", "insurance", "insurance_claim", "notifications", "away_report", "alerts", "base_plan",
		"hire", "trophies", "ore_line", "ships", "base_storage", "active_contracts", "plots", "logistics_overlay"]
	var lost: Array = []
	for f in audit:
		if not Routes.FEATURES.has(f) or not Routes.routed(f):
			lost.append(f)
	for f in Routes.FEATURES:
		if not Routes.routed(f):
			lost.append(f)
	ok(lost.is_empty(), "every audit feature has a route %s" % str(lost))
	# the old command-window ids still work (saved shortcuts, dev flags)
	var old_ids := ["upgrades", "shipyard", "fleet", "industry", "research", "guide", "market", "galaxy", "factions", "military", "colonies",
		"goals", "jobs", "trade", "career", "inventory", "codex", "achievements", "settings", "command", "menu"]
	var old_lost: Array = []
	for o in old_ids:
		if not Routes.routed(o):
			old_lost.append(o)
	ok(old_lost.is_empty(), "every old window id has a route %s" % str(old_lost))
	# every hotkey: in the table, and reachable on both devices
	var no_route: Array = []
	var no_key: Array = []
	for d in c.defs:
		if str(d.cat) != "Menus and windows":
			continue
		if not Routes.ACTIONS.has(d.id) or not Routes.routed(d.id):
			no_route.append(d.id)
		for dev in ["kb", "pad"]:
			var via := str(d.via.get(dev, ""))
			if c.bindings(d.id, dev).is_empty() and via != "wristlink" and via != "quick":
				no_key.append("%s/%s" % [d.id, dev])
	for a in Routes.ACTIONS:
		if not c.by_id.has(a):
			no_route.append("stale:" + str(a))
	ok(no_route.is_empty(), "every window hotkey has a route %s" % str(no_route))
	ok(no_key.is_empty() and not c.bindings("wristlink", "kb").is_empty() and not c.bindings("wristlink", "pad").is_empty(), "every hotkey is a key, or reached through the Wristlink on that device %s" % str(no_key))
	ok(c.defaults("wristlink", "kb") == ["k%d" % KEY_TAB] and c.defaults("win_map", "kb") == ["k%d" % KEY_M] and c.defaults("win_inventory", "kb") == ["k%d" % KEY_I]
		and c.defaults("win_contracts", "kb") == ["k%d" % KEY_J] and c.defaults("wristlink", "pad") == ["b%d" % JOY_BUTTON_BACK] and c.defaults("win_map", "pad") == ["b%d" % JOY_BUTTON_Y],
		"Tab / View Wristlink, M (pad Y on foot) Map, I Inventory, J Contracts")
	# every kiosk kind the scenes dispatch on has a route
	var kinds := {}
	for f in ["res://src/stations/exchange.gd", "res://src/stations/home_base.gd", "res://src/stations/sales_hall.gd", "res://src/stations/hangar.gd"]:
		var src := FileAccess.get_file_as_string(f)
		var at := src.find("\nfunc interact(")
		var end := src.find("\nfunc ", at + 10)
		var body := src.substr(at, end - at)
		var rx := RegEx.new()
		rx.compile("(?m)^\\t\\t\"(\\w+)\":|kind == \"(\\w+)\"")
		for m in rx.search_all(body):
			var k: String = m.get_string(1) if m.get_string(1) != "" else m.get_string(2)
			kinds[k] = f.get_file()
	var orphan: Array = []
	for k in kinds:
		if not Routes.KIOSKS.has(k) or not Routes.routed(k):
			orphan.append("%s (%s)" % [k, kinds[k]])
	ok(kinds.size() > 25 and orphan.is_empty(), "every kiosk kind (%d) has a route %s" % [kinds.size(), str(orphan)])
	ui.close()
	# keyboard: Tab opens it, 1-0 jump to each app, Q / E walk every page
	c.set_device("kb")
	var tab_k := InputEventKey.new()
	tab_k.physical_keycode = KEY_TAB
	tab_k.pressed = true
	g.wristlink._input(tab_k)
	ok(ui.win.visible, "Tab opens the Wristlink")
	var apps_ok := true
	for i in range(Routes.APPS.size()):
		var dk := InputEventKey.new()
		dk.physical_keycode = hub.DIGITS[i]
		dk.pressed = true
		hub._input(dk)
		apps_ok = apps_ok and hub.app == Routes.APPS[i][0]
	ok(apps_ok, "number keys jump to each app")
	ui.open("home")
	var walked := {}
	for i in range(Routes.pages().size()):
		walked[ui.tab] = true
		var ek := InputEventKey.new()
		ek.physical_keycode = KEY_E
		ek.pressed = true
		hub._input(ek)
	ok(walked.size() == Routes.pages().size() and ui.tab == "home", "E steps through every page of every app and wraps (%d)" % walked.size())
	var qk := InputEventKey.new()
	qk.physical_keycode = KEY_Q
	qk.pressed = true
	hub._input(qk)
	ok(ui.tab == Routes.APPS[-1][3][-1][0], "Q steps back into the previous app")
	g.wristlink._input(tab_k)
	ok(not ui.win.visible, "Tab again closes it")
	var mk := InputEventKey.new()
	mk.physical_keycode = KEY_M
	mk.pressed = true
	g.wristlink._input(mk)
	ok(ui.win.visible and ui.tab == "local", "M opens the map at Local in flight")
	var ik := InputEventKey.new()
	ik.physical_keycode = KEY_I
	ik.pressed = true
	g.wristlink._input(ik)
	var jk := InputEventKey.new()
	jk.physical_keycode = KEY_J
	jk.pressed = true
	ok(ui.tab == "inventory", "I opens Inventory")
	g.wristlink._input(jk)
	ok(ui.tab == "c_all", "J opens Contracts")
	var uk := InputEventKey.new()
	uk.physical_keycode = KEY_U
	uk.pressed = true
	g.wristlink._input(uk)
	ok(ui.tab == "c_all", "the old window keys (U) are unbound by default (v0.58)")
	ui.close()
	# pad: View opens it, the bumpers visit every app, the triggers every tab
	c.set_device("pad")
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_BACK
	back.pressed = true
	g.wristlink._input(back)
	ok(ui.win.visible and c.active_surface() == ui.win, "View opens the Wristlink and the pad drives it")
	var pad_apps := {}
	var rb := InputEventJoypadButton.new()
	rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	rb.pressed = true
	for i in range(Routes.APPS.size()):
		c._pad_menu_button(rb)
		pad_apps[hub.app] = true
	ok(pad_apps.size() == Routes.APPS.size(), "RB visits every app (%d)" % pad_apps.size())
	var pad_pages := {}
	for a in Routes.APPS:
		ui.open(a[0])
		for s in a[3]:
			pad_pages[ui.tab] = true
			var rt := InputEventJoypadMotion.new()
			rt.axis = JOY_AXIS_TRIGGER_RIGHT
			rt.axis_value = 1.0
			hub._input(rt)
			var rt0 := InputEventJoypadMotion.new()
			rt0.axis = JOY_AXIS_TRIGGER_RIGHT
			rt0.axis_value = 0.0
			hub._input(rt0)
	ok(pad_pages.size() == Routes.pages().size(), "RT walks every tab of every app (%d)" % pad_pages.size())
	c._process(0.016)
	var fo: Control = ui.get_viewport().gui_get_focus_owner()
	ok(fo != null and ui.win.is_ancestor_of(fo), "a button in the hub takes the pad's focus")
	var bb := InputEventJoypadButton.new()
	bb.button_index = JOY_BUTTON_B
	bb.pressed = true
	c._pad_menu_button(bb)
	ok(not ui.win.visible, "B closes it")
	c.set_device("kb")
	# touch: a bottom bar of five apps plus More, every target 48 px or more
	var was_touch: bool = g.touch
	g.set_touch(true)
	ui.open("home")
	ok(hub.bar.visible and not hub.rail.visible, "on touch the rail becomes a bottom bar")
	var small: Array = []
	var touch_apps := {}
	hub.more_btn.emit_signal("pressed")
	ok(hub.more_row.visible, "More shows the other apps")
	for id in hub.bar_btns:
		var b: Button = hub.bar_btns[id]
		if b.get_combined_minimum_size().y < 48.0:
			small.append(id)
		b.emit_signal("pressed")
		touch_apps[hub.app] = true
		for s in Routes.app_def(id)[3]:
			var tb: Button = ui.tab_btns[s[0]]
			if not tb.visible or tb.get_combined_minimum_size().y < 48.0:
				small.append(s[0])
	ok(touch_apps.size() == Routes.APPS.size() and small.is_empty(), "every app and tab is a finger-sized button on touch %s" % str(small))
	ok(ui.touch_ctrl != null and g.wristlink.chip.custom_minimum_size.y >= 48.0, "touch opens the Wristlink from the flight CMD button and the on-foot chip")
	ui.close()
	g.set_touch(was_touch)
	# on foot the hub shows above the scene and the deep links that clash
	# with on-foot keys stay quiet
	enter_home_base()
	ok(g.wristlink.on_foot(), "on foot")
	g.wristlink._input(tab_k)
	ok(ui.win.is_visible_in_tree(), "the Wristlink opens on foot, above the scene")
	ui.close()
	var bk := InputEventKey.new()
	bk.physical_keycode = KEY_B
	bk.pressed = true
	g.wristlink._input(bk)
	ok(not ui.win.visible, "on foot B is the shop's deliver key, not the Shipyard")
	g.wristlink._input(jk)
	ok(ui.win.visible and ui.tab == "c_all", "J opens Contracts on foot")
	ui.close()
	leave_home_base()

## #98: one Contracts list for every job, with filters, Accept, Pin and
## Route; the one-time "controls changed" card; crafting at the bench and
## in the Craft app (the X grid is gone).
func test_hub_apps():
	var ui = g.ui
	var ca = g.contracts_app
	var cats := {}
	for e in ca.entries():
		cats[e.cat] = true
	ok(cats.has("onfoot") and cats.has("cargo") and cats.has("combat") and not cats.has("racing"), "the Contracts list mixes space, on-foot, cargo and merc work %s" % str(cats.keys()))
	ok(not cats.has("backroom") or g.ground.hidden_lock() == "", "Black Market jobs stay hidden until it deals with you")
	for o in g.ground.offers("legal"):
		o.tier = 1      # offers can roll a tier above yours (locked)
	var onfoot: Array = ca.filtered("c_onfoot")
	var pick: Dictionary = {}
	for e in onfoot:
		if e.accept is Callable:
			pick = e
			break
	ok(not pick.is_empty(), "the On foot filter lists contracts you can take")
	if not pick.is_empty():
		pick.accept.call()
		ok(not g.ground.active().is_empty(), "Accept takes the job")
		var act: Array = ca.filtered("c_active")
		var found := false
		for e in act:
			found = found or (e.key == pick.key and e.active)
		ok(found and ca.active_count() >= 1, "it moves to the Active tab")
		ca.toggle_pin(str(pick.key))
		var lines: Array = ca.tracker_lines()
		ok(lines.size() == 1 and str(lines[0][1]) == str(pick.title), "Pin puts it on the tracker")
		ui.open("c_active")
		ok(ui.body.find_children("*", "Button", true, false).size() > 2, "the Active tab builds with its actions")
		g.ground.abandon()
		ca.tracker_lines(true)
		ok(ca.st().pins.is_empty(), "a finished job drops off the tracker")
	ui.close()
	# the old boards are filtered views of the list
	var Routes = preload("res://src/ui/routes.gd")
	ok(str(Routes.KIOSKS.missions[1]) == "c_onfoot" and Routes.resolve("ops") == "c_all", "the Contract Hub and base terminal open the Contracts app")
	# controls changed: once, for players who knew the old keys
	g.settings.erase(ui.hub.SET_CARD)
	ui.hub.show_controls_card()
	ok(ui.modal.visible and ui.modal.get_child(ui.modal.get_child_count() - 1).has_meta("card") and bool(g.settings.get(ui.hub.SET_CARD, false)), "the one-time controls card shows and is remembered")
	ui.modal.hide()
	# crafting: X opens the Craft app; gear from stock is on its Bench page
	ok(not g.rewards.has_method("open_bench"), "the 3x3 grid bench is retired")
	ui.toggle("win_craft")
	ok(ui.tab == "craft" and ui.body.find_children("*", "Label", true, false).size() > 3, "X opens the Craft app's recipe book")
	for i in range(g.db.res_count):
		g.S.discovered[str(i)] = true
	ui.open("refine")
	ok(ui.tab == "craft_bench" and ui.body.get_child_count() > 6, "the Bench page lists the queue and the parts you can build")
	ok(not ui.body.find_children("*", "Button", true, false).any(func(b): return b.text == "Craft"), "building itself happens at a bench")
	ui.close()

## v0.28 (#98): the Visor HUD in flight, the Suit HUD on foot, cards in
## place of HUD boxes and rebindable comms answers.
func test_hud_v028():
	var ui = g.ui
	var vh = ui.w_hud
	var st0 := str(g.settings.get("hud_style", "visor"))
	g.settings.hud_style = "visor"
	ui.refresh_hud()
	vh.frame(0.016)
	ok(vh.hud_style() == "visor" and vh.gauges != null and vh.gauges.visible, "visor: gauges sit round the ship")
	ok(not ui.hud_panel.visible or g.touch, "visor: the corner card is folded away")
	var hp: float = g.combat.flag_hp() / maxf(1.0, g.combat.flag_max())
	ok(is_equal_approx(float(vh.gauges.v.hull), hp) and str(vh.gauges.t.hull).begins_with("HULL"), "visor: the hull gauge reads the ship's hull")
	ok(vh.gauges.abil.size() == g.abilities.slots().size() and vh.gauges.abil.size() >= 1, "visor: the ship's abilities under the ship")
	var sp: Vector2 = (g.get_global_transform_with_canvas() * Vector2(g.S.player)) / ui.ui_scale
	ok(vh.gauges.position.distance_to(sp.round()) < 1.5, "visor: the gauges follow the ship on screen")
	# the old command bar is retired: the Wristlink hub replaces it
	ok(not "cmd_bar" in ui, "the old command bar is gone (the Wristlink hub replaces it)")
	# crimestat chip
	g.law.set_wanted(g.law.here(), 2)
	ui.refresh_hud()
	ok(vh.crime.visible and int(vh.crime.level) == 2, "crimestat chip shows wanted level 2 as two pips")
	g.law.set_wanted(g.law.here(), 0)
	g.law.st().fines = {}
	ui.refresh_hud()
	ok(not vh.crime.visible or g.law.bounty_on_you() > 0.0, "crimestat chip hides at zero")
	# target box: the nearest hostile in range
	var foe: Dictionary = g.combat.spawn(int(g.S.current), "rust", "gunship", Vector2(g.S.player) + Vector2(200, 0))
	foe["aggro"] = true
	g.pilot.lock_id = -1
	ui.refresh_hud()
	ok(vh.target.visible and int(vh.target_id) == int(foe.id) and str(vh.target.name_t).ends_with("GUNSHIP"), "target box: brackets on the nearest hostile")
	g.pilot.lock_id = int(foe.id)
	g.pilot.lock_t = g.pilot.MISSILE_LOCK * 0.5
	ui.refresh_hud()
	ok(is_equal_approx(float(vh.target.lock), 0.5) and not vh.target.locked, "target box: the lock ring fills as the missile locks")
	g.pilot.lock_t = g.pilot.MISSILE_LOCK
	ui.refresh_hud()
	ok(vh.target.locked and str(vh.wpn_ord.text).contains("LOCKED"), "target box and weapon block show the lock")
	# aimed subsystem targeting: aim at the engines and knock them out
	g.pilot.aim_sub = ""
	g.pilot.cycle_aim()
	ui.refresh_hud()
	ok(g.pilot.aim_sub == "engines" and str(vh.wpn_name.text).contains("Aim: Engines"), "T aims at the engines; the weapon block says so")
	ok((vh.target.subs as Array).size() == 3 and int(vh.target.aim) == 0, "target box: engines, weapons and shields, the aimed one framed")
	var cwi := int(g.S.current)
	foe.sh = 50.0
	g.combat.player_damage(cwi, foe, 10.0)
	ok(is_equal_approx(g.combat.esub(foe, "engines"), 1.0), "aimed hits soaked by shields don't wear the part")
	foe.sh = 0.0
	var hp0 := float(foe.hp)
	g.combat.player_damage(cwi, foe, 20.0)
	ok(g.combat.esub(foe, "engines") < 1.0 and is_equal_approx(hp0 - float(foe.hp), 20.0 * g.combat.AIM_HULL), "aimed hits wear the engines and still hurt the hull")
	foe.sub.weapons = 0.0
	ok(g.combat.dps(foe) == 0.0, "a ship with its weapons knocked out can't fire")
	foe.sub.engines = 0.01
	g.combat.player_damage(cwi, foe, 5.0)
	ok(foe.get("disabled", false), "engines knocked out: the ship drifts disabled, ready to board")
	g.pilot.aim_sub = ""
	g.combat.destroy(int(g.S.current), foe)
	g.pilot.lock_id = -1
	ui.refresh_hud()
	ok(not vh.target.visible, "target box goes with the target")
	# prompt line: routes with live key chips, clickable
	var texts: Array = _texts(vh.prompts)
	ok(texts.has("Wristlink") and texts.has("Map") and texts.has("Pilot console"), "prompt line: Wristlink, Map and the pilot console %s" % str(texts))
	ok(texts.has(g.controls.label("wristlink")), "prompt line: the key chips follow the bindings")
	# notifications: under the radar, with a history
	var n0: int = ui.note_log.size()
	g.notify("HUD test notice")
	ok(ui.note_log.size() == mini(n0 + 1, ui.NOTE_LOG_MAX) and str(ui.note_log[-1][1]) == "HUD test notice", "notifications keep a history for the Wristlink")
	ok(ui.notes.get_parent() == ui.right_col, "notifications stack under the radar")
	# reward toasts go into the same stack; the fallback tracker is gone
	g.goals.toasts.append({"kind": "test", "text": "Toast test", "sub": "into the stack", "col": Color.WHITE, "action": "", "t": 6.0})
	g.rewards._process(0.0)
	ok(str(ui.note_items[-1][0].get_meta("text", "")).begins_with("Toast test"), "reward toasts arrive as notifications")
	ok(g.rewards.get("mini") == null, "the reward layer's mini tracker is retired")
	# prison: a danger card once, then the comms key brings it back
	g.law.set_wanted(0, 3)
	g.pilot.die("concord")
	ui.refresh_hud()
	ok(g.law.in_prison() and ui.prison_box.visible and ui.prison_box.get("variant") == "danger", "prison: a danger card opens")
	ok(vh.comms_target() == "prison" and vh.crime.visible and str(vh.crime.note.text).begins_with("GRAVELOCK"), "prison: the crimestat chip counts down the sentence")
	vh.close_prison()
	ui.refresh_hud()
	ok(not ui.prison_box.visible, "prison: the card folds away and stays folded")
	var pn = g.get_node_or_null("EventPrompt")
	var ek := InputEventKey.new()
	ek.keycode = KEY_ENTER
	ek.physical_keycode = KEY_ENTER
	ek.pressed = true
	if pn != null:
		pn._unhandled_input(ek)
	ok(ui.prison_box.visible, "prison: the comms key reopens it")
	g.law.release(false)
	ui.refresh_hud()
	ok(not ui.prison_box.visible and not ui.fence_box.visible, "prison: the card goes on release; no fence box in the HUD")
	# comms answers are rebindable actions with no clashes
	var c = g.controls
	ok(c.by_id.has("comms_yes") and c.by_id.has("comms_no"), "comms answers are actions in the key map")
	ok(c.bindings("comms_yes", "kb").has(c.spec_of(ek)) and not c.bindings("comms_yes", "pad").is_empty(), "comms yes: Enter, and a pad button")
	ok(c.conflicts("comms_yes", "kb").is_empty() and c.conflicts("comms_yes", "pad").is_empty() and c.conflicts("comms_no", "kb").is_empty(), "comms keys clash with nothing in flight")
	if pn != null:
		var te = g.travel_events
		_tev_start("ambush")
		pn._process(0.0)
		ok(pn.card.visible and pn.row.visible and str(pn.yes_btn.text).contains("[" + c.label("comms_yes", "kb") + "]"), "the comms card shows the answer keys")
		te.finish("left", 0.0, "")
		g.world().warships = []
		_tev_call("air")
		pn._process(0.0)
		ok(not pn.card.visible and str(pn.strip_keys.text).contains("[" + c.label("comms_yes", "kb") + "]"), "a call's line shows them too")
		c.set_binding("comms_yes", "kb", ["k%d" % KEY_Y])
		pn.strip_sig = ""
		pn._process(0.0)
		ok(str(pn.strip_keys.text).contains("[Y]"), "and follows a rebind")
		var ky := InputEventKey.new()
		ky.keycode = KEY_Y
		ky.physical_keycode = KEY_Y
		ky.pressed = true
		pn._unhandled_input(ky)
		ok(te.ev.has("course"), "the rebound key answers the call")
		c.reset("comms_yes")
		te.ev = {}
		pn._process(0.0)
		ok(not pn.card.visible and not pn.strip.visible, "the line closes with the event")
	# Suit HUD on foot: derelict combat
	g.ground.ensure_mode()
	if g.scenes.enter("derelict", {}):
		var dr = g.scenes.mode_node
		dr.feed_suit()
		dr.suit.refresh()
		var su = dr.suit
		ok(su != null and su.get_parent() == dr.hud, "derelict: the Suit HUD replaces the raw drawn HUD (under the scene's HUD for photo mode)")
		ok(str(su.place_title.text) == str(dr.mission.name).to_upper() and su.objective.visible, "derelict: contract and objective top-left")
		ok(su.weapon.visible and str(su.ammo_lbl.text).contains("/"), "derelict: weapon block with ammo")
		ok(su.gun_row.get_child_count() == g.personal.st().guns.size() and su.tile_row.get_child_count() >= 4 and str(su.med_tile.v.count) == str(int(g.personal.st().medpens)), "derelict: a tile per gun, ability tiles and the health shots left")
		ok(str(su.hp_lbl.text) == "%d / %d" % [int(dr.player.hp), int(g.personal.max_hp())], "derelict: vitals read the fight")
		su.set_prompt("[E] Revive Ana  [R] Reload")
		var pt: Array = _texts(su.prompt_line)
		ok(su.prompt_box.visible and pt.has("E") and pt.has("Revive Ana") and pt.has("R"), "the world prompt splits into key chips %s" % str(pt))
		su.set_prompt("")
		ok(not su.prompt_box.visible, "and hides with nothing to use")
		g.scenes.exit()
	# Suit HUD at the home base
	var room = enter_home_base()
	if room != null and room.get("hud") != null:
		room.hud.refresh()
		room.hud.suit.refresh()
		ok(str(room.hud.suit.place_title.text).begins_with("HOME BASE") and not room.hud.suit.weapon.visible, "home base: place chip, no combat block")
		ok(str(room.hud.suit.credits.text).begins_with("₢"), "home base: credits top-right")
	leave_home_base()
	g.settings.hud_style = st0


# ------------------------------------------------------- v0.28 kiosks

## #98 (v0.28): every counter shares the kiosk frame (src/ui/kiosk.gd on
## CharPanels.Base): brand-tinted kit plate on the right, header with
## standing, Q / E tabs, big action bars (Enter presses the lit one), and the
## exchange display card in the same style with clickable bars.
func test_kiosk_v28():
	var K = preload("res://src/ui/kiosk.gd")
	var CP = preload("res://src/stations/char_panels.gd")
	var was_touch: bool = g.touch
	g.set_touch(false)
	# the frame on a plain counter (Security office)
	var desk = CP.LawDesk.new(g, null)
	g.add_child(desk)
	desk.layout()
	var vs: Vector2 = desk.get_viewport_rect().size
	ok(desk.frame != null and desk.frame.get_theme_stylebox("panel") == K.frame(desk.accent()), "a counter is drawn in the kiosk frame, tinted in its colour")
	ok(desk.head_title.text == "SECURITY OFFICE" and desk.head_icon != null, "the header carries the counter's icon and name")
	ok(desk.frame.position.x > 0.0 and desk.frame.size.x <= maxf(K.DESK_MAX, vs.x * 0.72) and absf(desk.frame.position.x + desk.frame.size.x - (vs.x - 10.0)) < 1.0, "the kiosk sits on the right, the world stays visible on the left")
	ok(desk.frame.size.y <= vs.y - 64.0, "and fits the screen's height (the list scrolls)")
	ok(desk.box.get_child_count() >= 1 and desk.kiosk_tabs().size() == 2, "the Security office shows your record, with standing on its second tab")
	ok(_press(desk, "Leave counter"), "the footer's Leave counter closes the kiosk")
	ok(desk.is_queued_for_deletion(), "and it goes")
	desk.free()
	# the record owed is paid from the lit action bar with Enter
	g.law.set_wanted(int(g.law.here()), 1)
	var desk2 = CP.LawDesk.new(g, null)
	g.add_child(desk2)
	var pb: Button = desk2.primary()
	if pb != null:
		var cr0 := float(g.S.credits)
		var enter := InputEventKey.new()
		enter.keycode = KEY_ENTER
		enter.pressed = true
		desk2._unhandled_input(enter)
		ok(float(g.S.credits) <= cr0 and pb.text.begins_with("Pay "), "Enter presses the lit bar (pay your fines)")
	desk2.free()
	g.law.set_wanted(int(g.law.here()), 0)
	# touch: the kiosk fills the right 60% with finger-sized bars
	g.set_touch(true)
	var desk3 = CP.LawDesk.new(g, null)
	g.add_child(desk3)
	desk3.layout()
	vs = desk3.get_viewport_rect().size
	var leave: Button = null
	for b in desk3.footer.find_children("*", "Button", true, false):
		leave = b
	ok(absf(desk3.frame.size.x - minf(vs.x * K.TOUCH_SHARE, vs.x - 16.0)) < 1.0, "on touch the kiosk fills the right 60%")
	ok(leave != null and leave.custom_minimum_size.y >= K.TOUCH_BAR_H, "and leaving is a finger-sized bar")
	desk3.free()
	g.set_touch(false)
	# sales hall: the deal sheet is a kiosk with tabs, deltas and action bars
	var ex = g.exchange
	var old_hull := int(g.S.hull_id)
	var old_cr := float(g.S.credits)
	var old_owned: Array = g.S.hull_owned.duplicate()
	g.S.credits = 3000000.0
	if ex.inside():
		_leave_station()
	g.travel(0)
	ok(ex.dock() and g.sales_hall_enter(), "into the sales hall")
	var room = ex.node
	if room == null or not room.has_method("display_of"):
		return
	var mule: Dictionary = room.display_of(1)
	room.player.p = room.stand_spot(mule)
	room.update_near()
	room.interact()
	var m = room.modal
	ok(m != null and m.kiosk_tabs().size() == 5 and m.tab_row.visible, "the deal kiosk has Buy, Rent, Upgrade, Insure and Customise tabs")
	var sheet := false
	for c in m.box.get_children():
		if c is GridContainer and c.columns == 3:
			sheet = true
	ok(sheet, "with a stat sheet against the ship you fly")
	var q := InputEventKey.new()
	q.keycode = KEY_E
	q.physical_keycode = KEY_E
	q.pressed = true
	m._unhandled_input(q)
	ok(m.tab == "rent", "E browses to the next tab")
	var rb := InputEventJoypadButton.new()
	rb.button_index = JOY_BUTTON_LEFT_SHOULDER
	rb.pressed = true
	m._unhandled_input(rb)
	ok(m.tab == "buy", "pad LB browses back")
	var buy: Button = m.primary()
	ok(buy != null and buy.text.begins_with("Buy ·") and buy.has_meta("key_chip"), "Buy is the lit action bar with its key")
	var cr := float(g.S.credits)
	var enter2 := InputEventKey.new()
	enter2.keycode = KEY_ENTER
	enter2.pressed = true
	m._unhandled_input(enter2)
	ok(g.S.hull_owned.has(1) and float(g.S.credits) < cr, "Enter at the deal kiosk buys the hull")
	m.close()
	m.free()
	# the sales desk: one tab per area, and the capital ships
	var desk4 = preload("res://src/stations/sales_ui.gd").Desk.new(g, room)
	room.add_child(desk4)
	var all_rows: int = desk4.box.get_child_count()
	ok(desk4.kiosk_tabs().size() == room.desk_groups().size() + 1, "the sales desk has a tab for every area")
	desk4.pick_tab(str(room.desk_groups()[0].name))
	ok(desk4.box.get_child_count() < all_rows and desk4.box.get_child_count() > 1, "an area's tab lists only its hulls")
	desk4.free()
	room.leave()
	_leave_station()
	g.S.hull_id = old_hull
	g.S.hull_owned = old_owned
	g.ship.compute()
	# deltas: a reactor against the one fitted
	var rows: Array = K.equipment_rows(g, "reactor", 1)
	var out_row: Array = []
	for r in rows:
		if str(r[0]) == "Power output":
			out_row = r
	ok(not out_row.is_empty() and str(out_row[1]) == K.num_text(float(g.db.data.EQUIPMENT.reactor[1].output)), "the stat sheet shows a part's numbers")
	if int(g.S.equipment.reactor) != 1:
		ok(str(out_row[2]) != "" and out_row[3] != null, "and how they differ from what's fitted")
	# the exchange display card: kiosk style, its buy bar clicks
	var sr = _station_room()
	if sr == null:
		return
	g.S.credits = 3000000.0
	var disp = null
	for d in sr.displays:
		if str(d.item.kind) == "equipment":
			var inf: Dictionary = sr.items.info(d.item)
			if str(inf.lock) == "" and not inf.get("short", false) and float(inf.price) > 0.0:
				disp = d
				break
	ok(disp != null, "the shipworks has equipment on display")
	if disp != null:
		sr.player.p = disp.p + Vector2(0, 10)
		sr.update_near()
		sr.panel.refresh()
		ok(sr.panel.card.visible and sr.near == disp, "standing at a display shows its card")
		var use: Button = null
		var grid := false
		for c in sr.panel.card_box.get_children():
			if c is Button and c.has_meta("use_bar"):
				use = c
			if c is GridContainer:
				grid = true
		ok(use != null and grid, "the card has a stat sheet and a buy bar")
		var cvs: Vector2 = sr.get_viewport_rect().size
		ok(absf(sr.panel.card.position.x + sr.panel.card.size.x - (cvs.x - 12.0)) < 1.5, "on desktop the card is a kiosk on the right")
		var c0 := float(g.S.credits)
		if use != null:
			use.pressed.emit()
		ok(float(g.S.credits) < c0, "clicking the buy bar buys the part")
	_leave_station()
	g.S.credits = old_cr
	g.set_touch(was_touch)

# ----------------------------------------------------- v0.28 touch on foot

func _touch_at(foot, i: int, pos: Vector2, down: bool):
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = pos
	e.pressed = down
	foot.get_viewport().push_input(e, true)

func _drag_to(foot, i: int, pos: Vector2):
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = pos
	foot.get_viewport().push_input(e, true)

## Tap a touch button by id (press and lift on its centre).
func _tap_button(foot, id: String, i := 3) -> bool:
	for b in foot.buttons():
		if str(b.id) == id:
			_touch_at(foot, i, b.at, true)
			_touch_at(foot, i, b.at, false)
			return true
	return false

## #98 decision 10: on-foot touch controls (stick, USE, the small top row;
## in combat aim drag with assist, FIRE, ROLL, RLD, HEAL), driven here by
## simulated InputEventScreenTouch / InputEventScreenDrag events.
func test_touch_foot_v28():
	var tc = g.ui.touch_ctrl
	var foot = tc.foot
	ok(foot != null and foot.is_inside_tree() and foot.get_parent() is CanvasLayer, "the on-foot touch layout has its own layer")
	var was_touch: bool = g.touch
	g.set_touch(true)
	# flight: the WRIST square opens the Wristlink
	if g.exchange.inside():
		_leave_station()
	g.S.player = Vector2(9000, -7000)
	tc.tap("cmd")
	ok(g.wristlink.is_open(), "in flight the WRIST square opens the Wristlink")
	g.wristlink.close()
	ok(not foot.active(), "the on-foot layout sleeps in flight")
	# a hall with lifts between its floors
	var room = _hall()
	if room == null:
		return
	ok(foot.active() and not tc.active(), "on foot the foot layout takes over from the flight one")
	var W: float = foot.size.x
	var H: float = foot.size.y
	ok(not foot.combat() and _pad_ids(foot).has("use") and _pad_ids(foot).has("wrist") and not _pad_ids(foot).has("fire"), "outside a fight: the stick, USE and the small buttons")
	# stick
	var p0: Vector2 = room.player.p
	var at := Vector2(70, H - 70)
	_touch_at(foot, 0, at, true)
	_drag_to(foot, 0, at + Vector2(foot.STICK_R, 0))
	ok(g.controls.move_vector().x > 0.8, "dragging the left thumb walks (move %.2f)" % g.controls.move_vector().x)
	room.walk(0.2)
	ok(room.player.p.x > p0.x, "and the character moves")
	_touch_at(foot, 0, at + Vector2(foot.STICK_R, 0), false)
	ok(g.controls.move_vector() == Vector2.ZERO, "lifting the thumb stops")
	# the copy of a touch the engine sends as a mouse click stays out of the scene
	var cr := float(g.S.credits)
	room.player.p = room.lift_front(room.lift_to(0, 1))
	room.update_near()
	var fl0: int = room.fl
	var click := InputEventMouseButton.new()
	click.device = foot.EMULATED
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = at
	foot.get_viewport().push_input(click, true)
	ok(room.fl == fl0 and float(g.S.credits) == cr, "a thumb on the stick doesn't also click the lift")
	# USE is the E key
	ok(room.near is Dictionary and _tap_button(foot, "use"), "USE shows at a lift")
	ok(room.modal != null and room.modal.has_method("floors"), "tapping USE opens the lift's floor list")
	if room.modal != null:
		room.modal.ride(range(room.modal.rows.size()).filter(func(k): return not room.modal.rows[k].here)[0])
	ok(room.fl != fl0, "and a floor rides the lift")
	# the Wristlink button opens it; the layout gets out of the way
	ok(_tap_button(foot, "wrist") and g.wristlink.is_open() and not foot.active(), "the Wristlink button opens it, and the controls step aside")
	g.wristlink.close()
	ok(foot.active(), "back when it closes")
	room.open_modal(preload("res://src/stations/char_panels.gd").LawDesk.new(g, room))
	ok(not foot.active(), "a kiosk hides the touch controls (its bars are tapped instead)")
	var md = room.modal
	md.close()
	md.free()
	room.modal = null
	# MENU pauses, and the pause card shows over the scene
	ok(_tap_button(foot, "menu") and g.ui.menu, "MENU opens the pause menu on foot")
	foot._process(0.0)
	ok(g.ui.visible and g.ui.front.is_visible_in_tree() and not foot.active(), "the pause card is visible over the station")
	g.ui.escape()
	foot._process(0.0)
	ok(not g.ui.menu and not g.ui.visible and foot.active(), "resuming hides it and the controls come back")
	_leave_station()
	# derelict combat
	var gr = g.ground
	gr.abandon()
	var m: Dictionary = t.wreck_job()
	m.tier = 1      # Easy: the starter ship can take it
	m.type = "clear"
	m.tier = 1
	m.wi = int(g.S.current)
	m.tier = 1          # v0.60 bands: outer systems post Standard work and up
	gr.accept(str(m.id))
	g.S.player = gr.site_pos(gr.active())
	g.S.velocity = Vector2.ZERO
	gr.armed = true
	gr.step(0.1)
	var dr = g.scenes.mode_node
	ok(g.scenes.mode == "derelict" and dr != null, "boarding a derelict")
	if dr == null:
		g.set_touch(was_touch)
		return
	ok(foot.active() and foot.combat(), "in a fight the weapons come out")
	var ids: Array = _pad_ids(foot)
	ok(ids.has("fire") and ids.has("roll") and ids.has("reload") and ids.has("medpen") and ids.has("ads"), "FIRE, ROLL, RELOAD, HEAL and AIM")
	# a guard in sight just off to the right, everyone else down
	for e in dr.enemies:
		e.dead = true
	var guard: Dictionary = dr.enemies[0]
	guard.dead = false
	var placed := false
	for ri in range(dr.rooms.size()):
		var c: Vector2 = dr.room_centre(ri)
		for off in [Vector2(70, 12), Vector2(-70, 12), Vector2(12, 60), Vector2(12, -60)]:
			if not placed and dr.floor_at(c) and dr.floor_at(c + off) and dr.los(c, c + off):
				dr.player.p = c
				guard.p = c + off
				placed = true
	ok(placed, "a guard stands in sight")
	var to_guard: Vector2 = ((guard.p as Vector2) - (dr.player.p as Vector2)).normalized()
	# the emulated mouse button is bound to fire: on touch only FIRE fires
	Input.action_press("fire")
	ok(not tc.fire_held(), "on touch the first finger's mouse copy doesn't fire")
	Input.action_release("fire")
	# FIRE with no aim: assist turns to the guard
	ok(_touch_fire(foot, true), "FIRE pressed")
	ok(tc.fire_held() and foot.target == guard, "FIRE fires and aim assist picks the guard in sight")
	ok(g.controls.aim_vector().normalized().dot(to_guard) > 0.98, "the aim turns onto the guard")
	dr.step_player(1.0 / 60.0)
	ok(dr.aim.dot(to_guard) > 0.98, "and the character aims there")
	_touch_fire(foot, false)
	ok(not tc.fire_held(), "lifting FIRE stops")
	# aim drag: close to the guard's line snaps onto it, a long drag fires
	var ap := Vector2(W * 0.72, H * 0.45)
	var off_line: Vector2 = to_guard.rotated(0.18)
	_touch_at(foot, 1, ap, true)
	_drag_to(foot, 1, ap + off_line * foot.AIM_R * 0.4)
	var av: Vector2 = g.controls.aim_vector().normalized()
	ok(av.dot(to_guard) > off_line.dot(to_guard), "a drag near the guard is pulled onto them (assist)")
	ok(not tc.fire_held(), "a short drag only aims")
	_drag_to(foot, 1, ap + off_line * foot.AIM_R)
	ok(tc.fire_held(), "dragging further out fires")
	var far: Vector2 = to_guard.rotated(PI * 0.5)
	_drag_to(foot, 1, ap + far * foot.AIM_R)
	ok(g.controls.aim_vector().normalized().dot(far) > 0.98 and foot.target == null, "aiming well away from anyone: no assist")
	_touch_at(foot, 1, ap + far * foot.AIM_R, false)
	ok(not tc.fire_held() and g.controls.aim_vector() == Vector2.ZERO, "lifting the aim thumb stops aiming and firing")
	# a drag off FIRE aims too, and AIM is held
	var fb: Vector2 = foot.buttons().filter(func(b): return b.id == "fire")[0].at
	_touch_at(foot, 1, fb, true)
	_drag_to(foot, 1, fb + far * foot.AIM_R)
	ok(tc.fire_held() and g.controls.aim_vector().normalized().dot(far) > 0.98, "a drag off FIRE aims by hand")
	_touch_at(foot, 1, fb + far * foot.AIM_R, false)
	_tap_button(foot, "ads")
	ok(Input.is_action_pressed("ads"), "AIM brings the sights up")
	_tap_button(foot, "ads")
	ok(not Input.is_action_pressed("ads"), "and a second tap lowers them")
	# ROLL, RELOAD, HEAL
	dr.player.roll_cd = 0.0
	_tap_button(foot, "roll")
	ok(float(dr.player.roll) > 0.0, "ROLL dodges")
	dr.player.ammo = 1
	dr.player.reload = 0.0
	_tap_button(foot, "reload")
	ok(float(dr.player.reload) > 0.0, "RLD reloads")
	g.personal.st().medpens = 1
	dr.player.hp = 10.0
	_tap_button(foot, "medpen")
	ok(float(dr.player.hp) > 10.0 and int(g.personal.st().medpens) == 0, "HEAL uses a health shot")
	dr.leave()
	gr.abandon()
	ok(not foot.active(), "the layout sleeps again back in space")
	g.set_touch(was_touch)

func _pad_rect(b: Dictionary) -> Rect2:
	var half := Vector2(float(b.get("w", b.r)), float(b.r))
	return Rect2((b.at as Vector2) - half, half * 2.0)

func _pad_ids(pad) -> Array:
	return pad.buttons().map(func(b): return str(b.id))

## In flight: only what you can use shows, abilities are buttons, a drag off
## FIRE aims, no two buttons share a spot, and a phone keeps its button size.
func test_touch_flight():
	var tc = g.ui.touch_ctrl
	var was_touch: bool = g.touch
	if g.exchange.inside():
		_leave_station()
	g.set_touch(true)
	var held_hull := int(g.S.hull_id)
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == "talon":
			g.S.hull_id = i
	g.ship.compute()
	var wi := int(g.S.current)
	g.S.worlds[wi].warships = []
	g.S.player = Vector2(9000, -7000)
	g.dogfight.target_id = -1
	tc.fight_t = -9.0
	var ids := _pad_ids(tc)
	ok(ids.has("mine") and ids.has("ping") and ids.has("ability_1") and ids.has("ability_2") and not ids.has("missile"), "nobody about: SCAN and the ship's abilities, no missiles %s" % str(ids))
	g.combat.spawn(wi, "vharr", "fighter", g.S.player + Vector2(200, 0))
	tc.fight_t = -9.0
	ids = _pad_ids(tc)
	ok(ids.has("missile") and ids.has("flares") and not ids.has("ping"), "a hostile close by brings missiles and flares out")
	var close: Array = []
	for size in [Vector2(832, 419), Vector2(640, 360), Vector2(1125, 513)]:
		tc.size = size
		var list: Array = tc.buttons()
		for i in range(list.size()):
			for j in range(i):
				if _pad_rect(list[i]).intersects(_pad_rect(list[j])):
					close.append([size, list[i].id, list[j].id])
			if not Rect2(Vector2.ZERO, size).encloses(_pad_rect(list[i])):
				close.append([size, list[i].id, "edge"])
	ok(close.is_empty(), "buttons never overlap or leave the screen %s" % str(close))
	tc.size = tc.get_viewport_rect().size
	var fb: Vector2 = tc.buttons()[0].at
	tc.press(1, fb)
	ok(Input.is_action_pressed("mine") and g.controls.flight_aim_point() == null, "FIRE held still picks its own target")
	tc.drag(1, fb + Vector2(0, -tc.AIM_R))
	var at = g.controls.flight_aim_point()
	ok(at != null and ((at as Vector2) - g.S.player).normalized().dot(Vector2.UP) > 0.98, "dragged off, it aims that way")
	tc.lift(1, fb + Vector2(0, -tc.AIM_R))
	ok(not Input.is_action_pressed("mine") and g.controls.flight_aim_point() == null, "and lifting stops both")
	g.S.energy = g.ship.st.capacitor
	tc.tap("ability_1")
	ok(g.abilities.cooldown(g.abilities.slots()[0]) > 0.0 or not g.abilities.charging.is_empty(), "an ability button uses the ability")
	g.S.worlds[wi].warships = []
	g.S.hull_id = held_hull
	g.ship.compute()
	g.set_touch(was_touch)

func _touch_fire(foot, down: bool) -> bool:
	for b in foot.buttons():
		if b.id == "fire":
			_touch_at(foot, 4, b.at, down)
			return true
	return false

## two lifts flank the sales hall's way in and go to any floor.
func test_stage_lifts():
	var ex = g.exchange
	ok(ex.dock() and ex.in_hangar(), "dock first")
	ok(g.sales_hall_enter(), "into the sales hall")
	var room = ex.node
	var cp := Vector2(room.W * 0.5 * room.T, 0.0)
	var a: Vector2 = room.STAGE_LIFTS[0] * room.T
	var b: Vector2 = room.STAGE_LIFTS[1] * room.T
	ok(room.STAGE_LIFTS.size() == 2 and a.x < cp.x and b.x > cp.x and is_equal_approx(cp.x - a.x, b.x - cp.x) and is_equal_approx(a.y, b.y), "two lifts by the doors, one each side of the way in")
	var dests: Array = room.lift_dests()
	var floors := 0
	for d in dests:
		if int(d.to) >= 0:
			floors += 1
	ok(floors == room.station_floors().size() and dests.any(func(d): return int(d.to) == -1), "each lift goes to every floor of the station and the hangar")
	for k in range(2):
		room.player.p = room.stage_lift_front(k)
		room.update_near()
		ok(room.near is Dictionary and str(room.near.kind) == "stage_lift" and int(room.near.k) == k, "standing at stage lift %d selects it" % k)
	room.interact()
	ok(room.modal != null and room.modal.has_method("floors"), "E opens the floor picker")
	var main: Array = range(room.modal.rows.size()).filter(func(i): return room.modal.rows[i].num == "1")
	ok(main.size() == 1 and room.modal.keys.size() == room.modal.rows.size(), "the picker has a key for the main deck")
	room.modal.keys[main[0]].pressed.emit()
	var ex_room = ex.node
	ok(ex_room != room and ex_room.has_method("tower_door") and ex_room.player.p.distance_to(ex_room.shop_entry(ex_room.Items.zone_index("yard"))) < 1.0, "riding down lands you at the shipyard on the main deck")
	ok(g.sales_hall_enter(), "back into the sales hall")
	ok(ex.node.ride_to(-1) and ex.in_hangar(), "and its lift can take you down to the hangar")
	ex.node.start_launch()
	ex.launch_done()
	ok(not ex.inside(), "back in space")

# ------------------------------------------------- v0.29 planet landings

const Places := preload("res://src/planets/ground_places.gd")

func test_landings():
	var L = g.landing
	ok(L != null and g.stores.has_method("register"), "the landing module is on the game node")
	ok(g.S.has(L.store_key) and str(L.st().site) == "" and not L.landed() and L.landed_site() == "", "a new game starts in space, not landed")
	# --- data: sites on Terra and on Selka, Selka orbits Terra
	var terra: int = L.body_wi("terra")
	ok(terra >= 0 and str(g.db.planets[terra].name) == "Terra", "Terra is a landable planet")
	var sel: Dictionary = L.moon("selka")
	ok(not sel.is_empty() and str(sel.planet) == "Terra" and bool(sel.airless), "Selka is Terra's airless moon")
	ok(L.body_wi("selka") == terra, "Selka sits in Terra's slot")
	ok(L.sites_on("terra").size() >= 2 and L.sites_on("selka").size() >= 1, "both bodies have landing sites (%d, %d)" % [L.sites_on("terra").size(), L.sites_on("selka").size()])
	var lz := ""
	var camp := ""
	var outpost := ""
	for s in L.sites():
		if str(s.kind) == "lz" and lz == "":
			lz = str(s.key)
		if str(s.kind) == "camp" and camp == "":
			camp = str(s.key)
		if str(s.kind) == "outpost" and outpost == "":
			outpost = str(s.key)
	ok(lz != "" and camp != "" and outpost != "", "there is a landing zone, an outpost and a camp")
	var bad := ""
	for s in L.sites():
		if str(s.get("name", "")) == "" or not str(s.get("kind", "")) in L.KIND_NAMES or not str(s.get("law", "")) in L.LAW_NAMES or L.body_wi(str(s.body)) < 0:
			bad = str(s.get("key", "?"))
	ok(bad == "", "every site has a name, a kind, a law and a known body %s" % bad)
	ok(not L.moon_pos(sel, terra).is_equal_approx(L.corridor("terra", terra)) and L.corridor_r("selka") > L.moon_radius(sel), "Terra and Selka each have a descent corridor")
	# --- hull size rules (proposal 7)
	var by_cls := {}
	for i in range(g.db.data.HULLS.size()):
		var c: String = L.hull_cls(i)
		if not by_cls.has(c) and str(g.db.hull(i).key) != "harrow":
			by_cls[c] = i
	var harrow := -1
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == "harrow":
			harrow = i
	var LZ: Dictionary = L.site(lz)
	var CAMP: Dictionary = L.site(camp)
	var M_ONLY := {"kind": "crash", "max_cls": "M"}
	var S_ONLY := {"kind": "ore", "max_cls": "S"}
	ok(L.size_lock(LZ, by_cls.S) == "" and L.size_lock(CAMP, by_cls.S) == "" and L.size_lock(S_ONLY, by_cls.S) == "", "S hulls land anywhere")
	ok(L.size_lock(M_ONLY, by_cls.M) == "" and L.size_lock(S_ONLY, by_cls.M) != "", "M hulls land where the site allows M")
	ok(L.size_lock(LZ, by_cls.L) == "" and L.size_lock(M_ONLY, by_cls.L) != "" and L.size_lock(CAMP, by_cls.L) != "", "L hulls land at the landing zone only")
	ok(harrow >= 0 and L.size_lock(CAMP, harrow) == "" and L.size_lock(L.site(outpost), harrow) == "" and L.size_lock(M_ONLY, harrow) != "", "the Harrow dropship also lands at camps and outposts")
	ok(L.needs_shuttle(by_cls.XL) and L.needs_shuttle(by_cls.X) and not L.needs_shuttle(by_cls.L), "XL and X hulls take the shuttle")
	ok(L.size_lock(LZ, by_cls.XL) == "" and L.size_lock(CAMP, by_cls.XL) != "" and L.size_lock(L.site(outpost), by_cls.X) != "", "the shuttle flies to landing zones only")
	# --- fee and pads
	ok(L.fee(LZ) >= 50.0 and int(L.fee(LZ)) % 10 == 0 and L.fee(CAMP) == 0.0 and L.fee(L.site(outpost)) == 0.0, "landing zones charge a fee (%d CR), other sites are free" % int(L.fee(LZ)))
	ok(L.fee(LZ, by_cls.XL) > L.fee(LZ, by_cls.S), "bigger hulls pay more")
	var npads := int(LZ.get("pads", 1))
	ok(npads >= 2 and L.assign_pad(lz, by_cls.L) == npads, "L hulls get the large pad")
	var pad_ok := true
	for i in range(20):
		var p: int = L.assign_pad(lz, by_cls.S)
		if p < 1 or p >= npads:
			pad_ok = false
	ok(pad_ok and L.assign_pad(lz, by_cls.S) == L.assign_pad(lz, by_cls.S), "small hulls get a small pad, the same one on a repeat call")
	# --- locks
	g.S.hull_id = by_cls.S
	g.S.current = terra
	g.S.credits = 0.0
	ok(L.lock(lz).begins_with("Landing fee"), "the fee locks a landing zone when you are broke")
	ok(L.lock(camp) == "", "a free site needs no money")
	g.S.credits = 5000.0
	ok(L.lock(lz) == "" and L.lock("nowhere") != "", "with money the landing zone is open; unknown sites are not")
	var other: int = (terra + 1) % g.db.planets.size()
	g.S.current = other
	ok(L.lock(lz).begins_with("Fly to"), "you have to be at the planet to land")
	g.S.current = terra
	# --- prompt and the interact key (v0.58: no L key)
	ok(g.controls.bindings("land", "kb").is_empty() and g.controls.label("land", "kb") == g.controls.label("use", "kb"), "landing is the interact key")
	g.S.player = L.corridor("terra", terra)
	ok(L.in_corridor() == "terra" and L.prompt().begins_with("Land at") and L.default_site("terra") != "", "inside Terra's landing zone the HUD offers to land at a site")
	var it: Dictionary = g.interact.current()
	ok(str(it.get("kind", "")) == "land" and str(it.get("site", "")) == L.default_site("terra"), "the interact key lands at the default site")
	g.S.player = L.corridor("terra", terra) + Vector2(L.corridor_r("terra") * 3.0, 0)
	ok(L.in_corridor() != "terra", "outside the corridor there is no Terra prompt")
	g.S.player = L.moon_pos(sel, terra) + Vector2(0, L.moon_radius(sel) * 0.5)
	ok(L.in_corridor() == "selka", "flying over Selka puts you in its corridor")
	# --- every site has its own spot, the same on the map, the globe and in flight
	var far_ok := true
	var over_ok := true
	var terra_sites: Array = L.sites_on("terra").filter(func(s): return L.beacons.known(s))
	for a in terra_sites:
		for b in terra_sites:
			if str(a.key) != str(b.key) and L.site_pos(str(a.key)).distance_to(L.site_pos(str(b.key))) < L.Beacons.R * 2.0:
				far_ok = false
		g.S.player = L.site_pos(str(a.key))
		over_ok = over_ok and L.beacons.here() == str(a.key) and str(g.interact.current().get("site", "")) == str(a.key)
		if g.planet_view != null and g.camera != null:
			var cam: Vector2 = g.camera.position
			g.camera.position = g.S.player
			g.planet_view.set_planet(terra)
			over_ok = over_ok and L.beacons.foot(str(a.key)).distance_to(g.S.player) < 4.0
			g.camera.position = cam
	ok(terra_sites.size() >= 3 and far_ok, "landing zones on a planet never overlap")
	ok(over_ok, "over a site's light you land at that site, and its spot on the globe is right under you")
	# --- sites in the sea move to the nearest shore (the globe itself is never drawn headless)
	var N: int = L.Beacons.GRID
	var land := PackedByteArray()
	land.resize(N * N)
	for i in N * N:
		land[i] = 1 if i % N > N / 2 else 0           # sea on the left half
	var dry_ok := true
	var set_down: Array = []
	for off in L.beacons.on_disc("terra").values():
		var at: Vector2 = L.Beacons.ashore(off, set_down, land)
		dry_ok = dry_ok and at.x > 0.0 and at.length() <= L.Beacons.FACE
		dry_ok = dry_ok and set_down.all(func(o): return at.distance_to(o) >= L.Beacons.GAP * 0.7)
		set_down.append(at)
	ok(dry_ok, "sites in the sea move ashore and stay apart")
	ok(L.Beacons.ashore(Vector2(0.4, 0.1), [], land) == Vector2(0.4, 0.1), "a site on dry land stays put")
	land.fill(0)
	ok(L.Beacons.ashore(Vector2(-0.3, 0.2), [], land) == Vector2(-0.3, 0.2), "a world with no land keeps its sites where they were")
	# --- the places you see on the globe (ground_places.gd): one plan per kind of site
	var kinds := {}
	for s in L.sites():
		if not kinds.has(str(s.kind)):
			kinds[str(s.kind)] = s
	kinds["claim"] = {"key": "claim_x", "kind": "claim", "seed": 7, "modules": [{"key": "pad_m", "x": 0, "y": 7, "on": true}, {"key": "hab", "x": 2, "y": 4, "on": true}]}
	var drawn_ok := true
	for k in kinds:
		var plan = Places.City.new(kinds[k]) if k == "city" else Places.paint(kinds[k])
		while plan is Places.City:
			var done = plan.work()
			plan = done if done != null else plan
		var built := 0
		for i in range(3, plan.col.size(), 4):
			built += int(plan.col[i] > Places.HEIGHT)
		if built < 150 or plan.top > 255 / Places.HEIGHT or plan.w > Places.SHEET or plan.up_at(0, 0) > 1:
			drawn_ok = false
			print("  a poor plan: ", k, " ", built, " blocks, ", plan.top, " high")
	ok(kinds.size() >= 9 and drawn_ok, "every kind of landing site has something built to see from space")
	var globe = Places.new(g)               # a wide city's plan is on the sheet whole
	var far_city: Dictionary = g.sites.site("city_gibbet")
	var wide_plan = Places.City.new(far_city)
	while wide_plan is Places.City:
		var done = wide_plan.work()
		wide_plan = done if done != null else wide_plan
	globe.made[Places.look_key(far_city)] = wide_plan
	var sheet := ShaderMaterial.new()
	sheet.set_shader_parameter("pose", Basis.IDENTITY)
	globe.pack(sheet, [far_city], {}, 0.0, 400.0)
	ok(wide_plan.w > Places.SHEET and sheet.get_shader_parameter("place_tex").get_width() >= wide_plan.w, "a wide city is drawn whole on its globe (%d)" % wide_plan.w)
	var bare: Dictionary = kinds["claim"].duplicate(true)
	bare.modules.pop_back()
	ok(Places.look_key(bare) != Places.look_key(kinds["claim"]), "a claim is drawn again when you build on it")
	var most := 0
	for i in g.db.planets.size():
		most = maxi(most, L.sites_on(L.planet_key(str(g.db.planets[i].name))).size())
	ok(most < Places.MAX, "a world's places all fit on its globe, your claim too")
	var click: Vector2 = L.site_pos(camp) + Vector2(40, 30)
	# --- the end of a trip: a short countdown, then down
	var B = L.beacons
	g.S.player = L.site_pos(lz)
	g.set_waypoint(L.site_pos(lz))
	B.step(0.1)
	ok(B.bound == lz, "the autopilot is bound for the site the waypoint stands on")
	g.waypoint = null
	g.ship.autopilot = false
	B.step(0.1)
	ok(B.land_t > 0.0 and not L.landed(), "arriving starts the countdown")
	for _k in 40:
		B.step(0.1)
	ok(L.landed_site() == lz, "and lands you there")
	L.take_off()
	L.st().visited.erase(lz)
	g.S.player = L.site_pos(lz)
	B.step(5.0)
	ok(not L.landed(), "flying over a site by hand never lands you")
	g.set_waypoint(L.site_pos(lz))
	B.step(0.1)
	g.ship.autopilot = false
	B.step(0.1)
	ok(B.land_t < 0.0 and B.bound == "", "taking the stick on the way calls the landing off")
	g.waypoint = null
	ok(L.beacons.snap(click) == L.site_pos(camp) and L.beacons.snap(L.site_pos(camp) + Vector2(5000, 0)) != L.site_pos(camp), "a waypoint set near a site snaps to it")
	# --- from orbit you click what is drawn: the mark on the globe
	var was := [g.zoom, g.tilt]
	g.zoom = 0.05
	g.tilt = 1.0
	var finger := Vector2(1.0 / g.zoom, 1.0 / (g.zoom * g.tilt_sy()))
	var on_globe: Vector2 = B.mark(camp)
	ok(B.snap(on_globe + Vector2(12, 8) * finger, true) == L.site_pos(camp), "from orbit, a click by a site's mark on the globe means that site")
	ok(B.shown(L.site_pos(camp)) == on_globe, "and the waypoint is drawn on that mark")
	B.plates = {camp: Rect2(Vector2(9000, 9000), Vector2(120, 34))}
	ok(B.snap(Vector2(9060, 9017) * finger, true) == L.site_pos(camp), "as does a click on its name plate")
	B.plates = {}
	g.zoom = was[0]
	g.tilt = was[1]
	# --- a landing: fee, landed state, hand-off, events off
	g.S.player = L.corridor("terra", terra)
	var cr := float(g.S.credits)
	var fee: float = L.fee(LZ)
	ok(L.choose(lz), "choosing the landing zone inside the corridor lands")
	ok(L.landed() and L.landed_site() == lz and L.landed_body() == "terra" and L.landed_pad() >= 1, "the ship is down at %s, pad %d" % [lz, L.landed_pad()])
	ok(absf(float(g.S.credits) - (cr - fee)) < 0.01 and float(L.st().fees) >= fee, "the landing fee was paid")
	ok(int(L.st().visited.get(lz, 0)) == 1 and int(L.st().landings) >= 1, "the visit is counted")
	ok(g.travel_events.docked(), "travel events stay off while landed")
	ok(L.prompt() == "" and L.lock(camp) != "", "no landing prompt while on the ground")
	ok(L.pad_model() == "vx_ship_" + str(g.db.hull(by_cls.S).key) and L.pad_scale() > 0.0, "the pad shows your own hull")
	ok(g.has_method("surface_enter") or g.scenes.mode == L.MODE, "the surface takes over (or the stand-in, until it is merged)")
	# --- save and load while landed
	var path := "user://test_landing.save"
	ok(g.saver.save(path), "a landed game saves")
	var back: Dictionary = g.saver.read(path)
	ok(str(back.get(L.store_key, {}).get("site", "")) == lz, "the landed site is in the save")
	var mig: Dictionary = g.saver.migrate(back.duplicate(true))
	ok(str(mig[L.store_key].site) == lz and int(mig[L.store_key].pad) == L.landed_pad(), "and survives loading")
	for p in [path, path + ".bak1", path + ".bak2"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	# --- take off
	ok(L.take_off(), "take-off works from the pad")
	ok(not L.landed() and L.landed_site() == "", "after take-off you are in space")
	ok(L.in_corridor() != "terra" and g.S.player.distance_to(L.corridor("terra", terra)) < L.corridor_r("terra") + 200.0, "you come out just above the corridor")
	ok(not g.scenes.in_mode(), "no scene is left open")
	ok(not L.take_off(), "you cannot take off twice")
	# --- the shuttle for capital hulls, on Selka with an M hull
	g.S.hull_id = by_cls.XL
	ok(L.begin(lz) and L.shuttle() and L.pad_model() == "vx_unit_shuttle", "capital ships ride the shuttle down")
	var sh = g.sites.scene()
	ok(sh != null and sh.ship_model == "vx_unit_shuttle", "the shuttle stands on the pad, not the capital ship")
	if sh != null:
		ok(sh.ship_len > 40.0 and sh.ship_len < sh.V * 160.0 * sh.ShipLayout.hull_k("S"), "the shuttle is small-ship sized (%d wu long)" % int(sh.ship_len))
		ok(sh.ramp_p.distance_to(sh.ship_pad.c) < sh.ship_len and sh.exit_p == sh.ramp_p, "you board at the shuttle's ramp")
		ok(sh.mech == null, "no mech rides the shuttle")
		# a ship bought down here swaps with it, both ways
		g.S.hull_id = by_cls.S
		sh._replace_ship()
		ok(sh.ship_model == "vx_ship_" + str(g.db.hull(by_cls.S).key) and not L.shuttle(), "a small ship bought on the ground takes the pad")
		g.S.hull_id = by_cls.X
		sh._replace_ship()
		ok(sh.ship_model == "vx_unit_shuttle" and L.shuttle(), "a capital ship bought on the ground waits in orbit")
		sh.leave()
		ok(not L.landed() and not g.scenes.in_mode(), "launching by shuttle puts you back in space")
	L.take_off()
	g.S.hull_id = by_cls.S
	var drop: String = L.sites_on("selka")[0].key
	ok(L.begin(drop) and L.landed_body() == "selka" and L.fee(L.site(drop)) == 0.0, "landing on Selka")
	L.take_off()
	# --- v0.181 the flown final approach and lift-off, over the real site (pad_fly.gd)
	g.S.current = terra
	g.S.player = L.corridor("terra", terra)
	ok(L.begin(lz) and L.landed(), "down again for the flown approach")
	var sc = g.sites.scene()
	ok(sc != null and sc.ship_len > 0.0, "the surface scene is up with your ship on its pad")
	if sc != null and sc.ship_len > 0.0:
		ok(not sc.can_pad_fly(), "tests (and reduced motion) skip the flown landing")
		sc.start_pad_fly("in")
		var pf = sc.pfly
		ok(pf != null and pf.z > pf.HOVER_Z and pf.c == sc.ship_pad.c, "the surface opens with your hull high over your own pad")
		ok(pf.auto, "and it lands itself")
		var hovered := false
		for i in range(30 * 30):
			if pf.stage == "approach" and i < 30 * 8:
				if pf.z <= pf.HOVER_Z + 0.5:
					pf.p = pf.c + Vector2(pf.pad_r * 4.0, 0)    # off the pad: nobody on the stick
					hovered = hovered or pf.z >= pf.HOVER_Z - 0.5
			elif pf.stage == "approach":
				pf.auto = true          # E: auto-land
			sc._process(1.0 / 30.0)
			if sc.pfly == null:
				break
		ok(hovered, "off the pad, the hull holds its hover")
		ok(sc.pfly == null and L.landed(), "over the pad it sets down and you are at the ramp")
		sc.start_pad_fly("out")
		ok(sc.pfly != null and sc.pfly.mode == "out", "lift-off is flown from the same pad")
		var up_burn := 0.0
		var off_burn := 0.0
		for i in range(30 * 8):
			sc._process(1.0 / 30.0)
			if sc.pfly != null and sc.pfly.stage == "rise":
				up_burn = maxf(up_burn, sc.pfly.thrust)
			elif sc.pfly != null:
				off_burn = maxf(off_burn, sc.pfly.thrust)
			if not L.landed():
				break
		ok(up_burn <= 0.12 and off_burn > 1.0, "straight up on the jets: the main engines only build up as it flies off (%.2f, %.2f)" % [up_burn, off_burn])
		ok(not L.landed(), "the flown lift-off hands over to the climb and you are back in space")
	# --- an old save without the store gets the default
	var old: Dictionary = g.S.duplicate(true)
	old.erase(L.store_key)
	var m2: Dictionary = g.saver.migrate(old)
	ok(m2.has(L.store_key) and str(m2[L.store_key].site) == "", "older saves load in space")
	# --- routes: the site map is reachable from the Map app
	var Routes = preload("res://src/ui/routes.gd")
	ok(Routes.app_of("landing") == "map", "the landing site map lives in the Map app")
	g.ui.open("landing")
	ok(g.ui.tab == "landing" and g.ui.body.get_child_count() > 0, "the landing site map builds")
	g.ui.close()

## On-foot camera zoom (src/onfoot/foot_zoom.gd): wheel, pad and pinch, within
## limits, keeping the on-foot camera angle; the touch pinch goes to it on foot.
func test_foot_zoom():
	var FZ = load("res://src/onfoot/foot_zoom.gd")
	FZ.reset()
	var room = _station_room()
	ok(room != null, "on foot in a station for the zoom checks")
	if room == null:
		return
	room._process(0.0)
	var s0: Vector2 = room.world.scale
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	if InputMap.action_has_event("zoom_in", wheel):
		ok(FZ.handle(wheel), "the wheel zooms on foot")
	else:
		FZ.step(FZ.STEP)
	room._process(0.0)
	ok(room.world.scale.x > s0.x * 1.05, "zooming in brings the camera closer")
	ok(is_equal_approx(room.world.scale.y / room.world.scale.x, s0.y / s0.x), "and keeps the camera angle")
	for i in range(40):
		FZ.step(FZ.STEP)
	ok(is_equal_approx(FZ.level, FZ.MAX), "zooming in stops at the limit")
	for i in range(40):
		FZ.step(1.0 / FZ.STEP)
	ok(is_equal_approx(FZ.level, FZ.MIN), "and so does zooming out")
	var pinch := InputEventMagnifyGesture.new()
	pinch.factor = 1.3
	ok(FZ.handle(pinch) and is_equal_approx(FZ.level, FZ.MIN * 1.3), "a pinch gesture zooms")
	var foot = g.ui.touch_ctrl.foot
	if foot != null:
		var lv: float = FZ.level
		var zt: float = g.zoom_target
		var c := Vector2(foot.size.x * 0.62, foot.size.y * 0.4)
		foot.press(91, c - Vector2(40, 0))
		foot.press(92, c + Vector2(40, 0))
		foot.drag(92, c + Vector2(60, 0))
		foot.drag(92, c + Vector2(100, 0))
		foot.lift(92, c + Vector2(100, 0))
		foot.lift(91, c - Vector2(40, 0))
		ok(FZ.level > lv and is_equal_approx(g.zoom_target, zt), "on foot a touch pinch zooms the walking camera, not the flight one")
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	ok(not FZ.handle(key), "other keys pass through")
	_leave_station()
	FZ.reset()

## v0.58: one interact key in flight. Zones name what it does; nothing
## docks or lands until you press it.
func test_interact_v058():
	leave_home_base()
	var it = g.interact
	var ex = g.exchange
	g.S.current = 0
	g.waypoint = null
	g.ship.autopilot = false
	var sp: Array = ex.spots(0)
	ok(not sp.is_empty(), "interact: Terra has an exchange to test docking at")
	if sp.is_empty():
		return
	var entry: Vector2 = ex.entry_of(sp[0])
	g.S.player = entry
	g.S.velocity = Vector2(200, 0)
	var o: Dictionary = it.current()
	ok(str(o.get("kind", "")) == "dock" and str(o.text).begins_with("Dock at") and it.prompt_text().begins_with(g.controls.prompt("use")), "interact: at the lane's beacon the key offers to dock (%s)" % it.prompt_text())
	ok(not ex.inside(), "interact: flying into the lane does not dock you by itself")
	ok(g.controls.label("use", "kb") == "E" and g.controls.label("use", "pad") == "A", "interact: E on a keyboard, A on a pad")
	ok(g.controls.label("land", "kb") == "E" and g.controls.label("leave_seat", "kb") == "E" and g.controls.label("haul", "kb") == "E", "interact: landing, the seat and the drones all point at the interact key")
	# away from every zone: a set waypoint makes it resume the autopilot
	g.S.player = entry + Vector2(5000, 5000)
	g.S.velocity = Vector2(300, 0)
	g.waypoint = entry + Vector2(5200, 5000)
	g.ship.autopilot = false
	o = it.current()
	ok(str(o.get("kind", "")) == "autopilot", "interact: with a waypoint set it resumes the autopilot (%s)" % str(o.get("kind", "")))
	ok(it.use() and g.ship.autopilot, "interact: pressing it engages the autopilot")
	g.waypoint = null
	g.ship.autopilot = false
	# held: a zone that won't take you yet says why and does nothing
	var L = g.landing
	var terra: int = L.body_wi("terra")
	if terra >= 0:
		g.S.current = terra
		g.S.player = L.corridor("terra", terra)
		var cr := float(g.S.credits)
		g.S.credits = 0.0
		var key: String = L.default_site("terra")
		o = it.current()
		ok(str(o.get("kind", "")) == "land" and str(o.site) == key, "interact: in Terra's landing zone it offers %s" % str(o.get("text", "")))
		if L.fee(L.site(key)) > 0.0:
			ok(str(o.held) != "" and not it.use() and not L.landed(), "interact: a landing you can't pay for is held, with the reason shown")
		g.S.credits = cr
		g.S.current = 0
	# commands menu: everything that lost its key is still there
	var names: Array = []
	for q in g.controls.quick_entries():
		names.append(str(q[0]))
	var want := ["Logistics overlay", "Interdict a trader", "Cycle special missiles", "Flight assist", "Weapons"]
	var missing: Array = want.filter(func(w): return names.filter(func(n): return str(n).begins_with(w)).is_empty())
	ok(missing.is_empty(), "interact: the pilot console keeps the commands that lost their keys %s" % str(missing))
	# the pilot console: ship settings toggle in place and the console stays open
	var assist0: bool = bool(g.settings.get("assist", true))
	var row: Array = []
	for q in g.controls.quick_entries():
		if str(q[0]).begins_with("Flight assist"):
			row = q
	ok(not row.is_empty() and str(row[3]) == "ship" and bool(row[4]), "interact: flight assist is a ship setting on the pilot console")
	if not row.is_empty():
		(row[1] as Callable).call()
		ok(bool(g.settings.get("assist", true)) != assist0, "interact: the console toggles flight assist")
		(row[1] as Callable).call()
	g.S.player = Vector2.ZERO
	g.S.velocity = Vector2.ZERO

## v0.68: lightspeed hops inside a planet's space, far markers, encounters
## along the route and the retuned haul pay.
func test_lightspeed_v068():
	leave_home_base()
	var L = g.lightspeed
	var te = g.travel_events
	var wi := int(g.S.current)
	g.waypoint = null
	g.ship.autopilot = false
	g.input_dir = Vector2.ZERO
	if g.world().has("warships"):
		g.world().warships.clear()
	g.S.velocity = Vector2.ZERO
	g.universe.st().drive = g.universe.DRIVE_TANK
	g.S.fuel = g.fuel.cap()
	# --- targets: the exchange lane, your base, belt fields and landing corridors
	var all: Array = L.targets()
	var kinds := {}
	for o in all:
		kinds[str(o.kind)] = true
	ok(kinds.has("exchange") and kinds.has("home") and kinds.has("field"), "lightspeed: the exchange, your base and belt fields are targets (%s)" % str(kinds.keys()))
	ok(L.fields(wi).size() == L.FIELDS, "lightspeed: the three densest belt fields are offered")
	var sorted := true
	for i in range(1, all.size()):
		if float(all[i].d) < float(all[i - 1].d):
			sorted = false
	ok(sorted, "lightspeed: targets come nearest first")
	ok(g.controls.label("lightspeed", "kb") == "B", "lightspeed: B on a keyboard")
	# --- rules: too close, hostiles, drive fuel
	var home: Dictionary = L.target_by_key("home")
	g.S.player = Vector2(0, 900)
	ok(L.block(home).begins_with("too close"), "lightspeed: a target under 4 km is too close (%s)" % L.block(home))
	# a clear spot in open space off the rim of the belt
	var rg: Dictionary = g.rocks.ring(wi)
	var open_p: Vector2 = (Vector2(rg.c) + Vector2.from_angle(g.rocks.base_angle() + PI * 0.5) * (float(rg.out) + 1500.0)).round()
	g.S.player = open_p
	home = L.target_by_key("home")
	ok(float(home.d) >= L.MIN_D, "lightspeed: open space off the rim is far from your base (%.0f)" % float(home.d))
	ok(L.block(home) == "", "lightspeed: clear to hop home from open space (%s)" % L.block(home))
	g.universe.st().drive = 0.0
	ok(L.block(home).begins_with("drive fuel"), "lightspeed: it needs drive fuel")
	g.universe.st().drive = g.universe.DRIVE_TANK
	var e: Dictionary = g.combat.spawn(wi, "rust", "fighter", open_p + Vector2(120, 0))
	e.aggro = true
	ok(L.block(home) != "", "lightspeed: no hop with a pirate on you (%s)" % L.block(home))
	g.world().warships.erase(e)
	# --- a hop: spool, swing onto the line, jump, arrive short of the base
	te.auto = false
	var d0: float = g.universe.drive()
	ok(L.engage(home) == "" and L.busy() and not L.jumping(), "lightspeed: the drive spools")
	var tt := 0.0
	var spooled := -1.0
	while tt < 20.0 and L.busy():
		g.sim_step(0.05)
		tt += 0.05
		if spooled < 0.0 and L.jumping():
			spooled = tt
	ok(spooled >= L.SPOOL - 0.06, "lightspeed: it jumps after the %.0f s spool (%.2f s)" % [L.SPOOL, spooled])
	ok(not L.busy() and tt - spooled <= L.hop_time(float(home.d)) + 0.2, "lightspeed: the hop takes a few seconds (%.1f s for %.1f km)" % [tt - spooled, float(home.d) / 1000.0])
	var arrive: float = g.S.player.distance_to(Vector2.ZERO)
	ok(arrive < 1400.0 and arrive > 200.0, "lightspeed: you come out just short of your base (%.0f)" % arrive)
	ok(g.universe.drive() < d0 and absf((d0 - g.universe.drive()) - L.cost(float(home.d) - 450.0)) < 0.3, "lightspeed: it burns drive fuel by distance (%.1f)" % (d0 - g.universe.drive()))
	ok((g.S.velocity as Vector2).length() > 0.0 and g.ship.cruise_k == 0.0, "lightspeed: you drop out moving, out of cruise")
	ok(L.block(L.target_by_key("home")).begins_with("recharging") or g.universe.cooldown() > 0.0, "lightspeed: a hop starts the shared recharge")
	g.universe.st().ls_ready = 0.0
	# the press toggles: B again cancels a spool
	g.S.player = open_p
	g.S.facing = 0.0
	L.press()
	ok(L.busy(), "lightspeed: the key starts a spool toward the far marker ahead")
	L.press()
	ok(not L.busy(), "lightspeed: the key again cancels it")
	# no weapons while spooling, nothing hits you mid-hop
	L.engage(L.target_by_key("home"))
	ok(not g.ship.fire(0.05, true, false, Vector2.ZERO), "lightspeed: no mining or guns while spooling")
	L.phase = "jump"
	L.from = g.S.player
	L.to = Vector2.ZERO
	L.dur = 3.0
	L.t = 0.0
	L.stop_at = 1.0
	var hp: float = g.combat.flag_hp()
	g.pilot.take_hit(50.0, g.S.player, "rust")
	ok(g.combat.flag_hp() >= hp, "lightspeed: nothing touches the ship mid-hop")
	L.phase = ""
	L.target = {}
	# the waypoint is the key's first pick when it is far
	g.S.player = open_p
	g.waypoint = open_p + Vector2(0, -6000)
	ok(str(L.pick().get("key", "")) == "waypoint", "lightspeed: a far waypoint is the key's pick")
	g.waypoint = null
	# --- the autopilot hops very long legs on its own
	L.auto_hop = true
	g.S.player = open_p
	g.waypoint = open_p + (Vector2.ZERO - open_p).normalized() * minf(open_p.length() - 700.0, L.AUTO_D + 2000.0)
	g.ship.autopilot = true
	if open_p.distance_to(g.waypoint) > L.AUTO_D:
		g.sim_step(0.05)
		ok(L.busy(), "lightspeed: the autopilot hops a very long leg")
	L.cancel()
	L.auto_hop = false
	g.waypoint = null
	g.ship.autopilot = false
	# --- encounters: an ambush rolled on departure interdicts the hop
	g.S.play_time = 5000.0
	g.guided.st().step = "done"
	g.S[te.store_key] = te.store_default()
	te.ev = {}
	te.auto = true
	var forced := false
	for i in range(400):
		var st0: Dictionary = te.store_default()
		g.S[te.store_key] = st0
		te.ev = {}
		var k: String = te.roll_hop(wi)
		if k == "ambush":
			forced = true
			break
	ok(forced, "lightspeed: hops can roll ambushes")
	g.S[te.store_key] = te.store_default()
	te.ev = {}
	te.auto = false
	L.target = L.target_by_key("home")
	L.phase = "jump"
	L.from = open_p
	L.to = Vector2(0, 600)
	L.stop_at = 0.5
	L.dur = 1.0
	L.t = 0.0
	te.auto = true
	for i in range(40):
		if not L.busy():
			break
		L.step(0.05)
	var mid: Vector2 = open_p.lerp(Vector2(0, 600), 0.5)
	ok(g.S.player.distance_to(mid) < 5.0, "lightspeed: an interdicted hop drops you out partway along the line")
	ok(str(te.ev.get("kind", "")) == "ambush", "lightspeed: the pirates wait where you drop out")
	te.ev = {}
	te.auto = false
	ok(te.DOCK_CLEAR >= 1500.0 and te.CRUISE_CLEAR >= 2500.0, "encounters: the clear zones round the station grew with the space")
	# events turn up ahead of you along your route
	g.S.player = open_p
	g.S.velocity = Vector2(600, 0)
	var ahead := 0
	for i in range(40):
		var sp: Vector2 = te.spot(900.0, 1400.0)
		if (sp - open_p).normalized().dot(Vector2.RIGHT) > 0.5:
			ahead += 1
	ok(ahead >= 28, "encounters: events spawn ahead along your route (%d of 40)" % ahead)
	g.S.velocity = Vector2.ZERO
	# --- pay: local jobs pay more for the bigger space, rush hauls get longer
	ok(g.merchant.RUSH_TIME >= 480.0, "pay: rush hauls give you eight minutes")
	# --- far markers on the HUD
	var hud = g.ui.w_hud
	if hud != null and hud.far != null:
		hud._update_far()
		ok(hud.far.items.size() > 0 or not hud.far.visible, "hud: far markers list the lightspeed targets (%d)" % hud.far.items.size())

## Zooming out keeps the camera on your ship; it only slides over to the
## planet once you're zoomed nearly all the way out.
func test_zoom_out_focus():
	g.zoom = 0.85
	ok(g.planet_pull() == 0.0, "zoom: play distance stays on the ship")
	g.zoom = 0.12
	ok(g.planet_pull() == 0.0, "zoom: the tilted orbital view still stays on the ship")
	g.zoom = g.PAN_FROM
	ok(g.planet_pull() == 0.0, "zoom: no pull until the last few steps out")
	g.zoom = g.ZOOM_OUT_MAX
	ok(is_equal_approx(g.planet_pull(), 0.9), "zoom: fully zoomed out frames the planet")
	# zooming in steepens the camera; the planet must not slide down onto the ship
	g.tilt = 0.0
	var gap := func(z: float) -> float:
		g.zoom = z
		return (g.planet_view.centre().y - g.camera.position.y) * g.tilt_sy()
	ok(absf(gap.call(2.4) - gap.call(0.85)) < 1.0, "zoom: the planet keeps its place on screen as the camera steepens")
	g.zoom = g.PLAY_ZOOM

## v0.153 cosy interiors: the light map paints pools where the lamps are and
## lights the on-foot scenes; station shop levels keep their own look.
func test_interior_light():
	var IL := preload("res://src/art/interior_light.gd")
	var lm = IL.Map.new(Rect2(0, 0, 400, 300), 10.0)
	lm.pool(Vector2(100, 100), 60.0, IL.WARM, 1.0)
	lm.strip(Vector2(250, 250), Vector2(350, 250), 20.0, IL.CYAN, 0.5)
	var c: Color = lm.at(Vector2(100, 100))
	ok(c.r > 0.5 and c.r > c.b, "a lamp paints a warm pool under it")
	ok(lm.at(Vector2(300, 100)).get_luminance() == 0.0, "and leaves the rest of the room dark")
	ok(lm.at(Vector2(300, 250)).b > lm.at(Vector2(300, 250)).r, "a wall strip glows cool")
	var big = IL.Map.new(Rect2(0, 0, 20000, 9000), 8.0)
	ok(big.w <= 512 and big.h <= 512, "a huge hall gets a coarser map, never over 512 a side")
	var mat := ShaderMaterial.new()
	IL.mood(mat, "home")
	lm.apply(mat)
	ok(float(mat.get_shader_parameter("lightmap_k")) > 0.0 and mat.get_shader_parameter("lightmap") is Texture2D and mat.get_shader_parameter("room_lights") == true,
		"apply() hands the shader the map and turns room lights on")
	g.ground.ensure_mode()
	if g.scenes.enter("derelict", {}):
		var dr = g.scenes.mode_node
		ok(dr != null and dr.lmap != null and float(dr.vox.material.get_shader_parameter("lightmap_k")) > 0.0, "an on-foot site is lit by its light map")
		g.scenes.exit()

