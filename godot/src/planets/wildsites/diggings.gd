extends "res://src/planets/wildsites/kit.gd"
## Ore fields.

# --------------------------------------------------- the pit: benches, a haul road

static func pit_land(m: Dictionary):
	ground(m, 4)
	disc(72, 46, 46, 32, 3.0, flat(m, 3))
	disc(74, 45, 36, 24, 2.2, flat(m, 2))
	disc(76, 44, 25, 16, 1.8, flat(m, 1))
	disc(79, 44, 13, 8, 1.4, nat(m, WET))
	disc(72, 45, 35, 23, 2.2, surf(m, Gen.SURF_FIELD))
	disc(76, 44, 24, 15, 1.8, surf(m, Gen.SURF_FIELD))
	down(m, 18, 76, 4)
	ridge(m)

static func pit_town(m: Dictionary, site: Dictionary):
	way(m, [28, 72, 34, 62, 40, 50, 42, 36, 54, 27, 72, 23, 92, 26, 104, 36, 104, 50, 94, 61, 78, 65, 62, 62, 53, 53, 57, 44, 64, 42], 1.7)
	set_at(m, "vx_wd_rig", 62, 34, Vector2(56, 46))
	set_at(m, "vx_wd_rig", 90, 55, Vector2(56, 46))
	set_at(m, "vx_wd_rig", 44, 44, Vector2(56, 46))
	Bridges.track(m, "vx_ob_belt", F([68, 52, 60, 60, 50, 70, 42, 78]), {"from": 1.4, "to": 5.2, "sc": 1.0, "n": 3, "fps": 8.0})
	some(m, ["vx_wd_heap"], [40, 81, 46, 84, 34, 84], Vector2(52, 34), 1.4)
	set_at(m, "vx_bd_tanks", 30, 64, Vector2(58, 30))
	set_at(m, "vx_ter_hab", 14, 64, Vector2(70, 40))
	some(m, ["vx_int_crates", "vx_int_clut_barrels"], [58, 39, 86, 34, 98, 44, 66, 57, 36, 58], CRATE, 1.0, true)
	seams(m, site, [66, 39, 71, 33, 79, 34, 88, 38, 93, 45, 90, 50, 82, 55, 72, 55, 62, 48, 57, 34, 66, 27, 84, 27, 97, 33, 101, 43, 98, 55, 86, 62, 70, 61, 57, 57, 48, 50, 47, 38, 54, 22, 104, 58])
	lamps(m, [62, 37, 90, 58, 44, 47, 74, 58])
	m.field = room(m, 74, 45, 60, 36)
	people(m, [66, 45], [56, 48, 84, 58, 96, 40, 60, 29])
	loot(m, [94, 30, 48, 57])
	m.place["focus"] = at(74, 46) * T

# --------------------------------------------- the braided river: ore on its bars

static func bars_land(m: Dictionary):
	country(m, [9, 14, 19, 94], 6.0)
	for i in range(Gen.W * Gen.H):
		m.lv[i] = clampi(m.lv[i], 1, 5)
	disc(64, 50, 74, 26, 3.0, flat(m, 1))
	band([0, 44, 24, 50, 46, 44, 70, 50, 96, 42, 128, 48], 11.0, nat(m, WET), 4.0)
	for e in [[32, 46, 8, 3.2], [45, 51, 8, 3.0], [46, 40, 8, 3.2], [66, 45, 9, 3.4], [70, 54, 9, 3.0], [88, 47, 8, 3.6], [96, 38, 8, 3.0], [110, 47, 8, 3.4], [30, 56, 6, 2.4]]:
		disc(e[0], e[1], e[2], e[3], 1.2, nat(m, 0))
	disc(18, 74, 16, 12, 1.4, flat(m, 1))
	down(m, 18, 76, 1)
	ridge(m)

static func bars_town(m: Dictionary, site: Dictionary):
	way(m, [30, 82, 38, 74, 46, 70, 54, 66, 62, 63, 80, 62, 100, 64], 1.4)
	way(m, [22, 30, 40, 29, 62, 32, 84, 28, 104, 26], 1.3)
	span(m, "pier", [62, 64, 65, 59, 66, 52, 65, 44, 66, 36, 64, 31], 1)
	for e in [[84, 58, 0.0], [100, 57, 0.0], [38, 33, 0.0]]:
		set_at(m, "vx_wd_belt", e[0], e[1], Vector2(110, 18))
	some(m, ["vx_wd_heap"], [91, 60, 107, 60, 45, 34], Vector2(52, 34))
	set_at(m, "vx_ter_hab", 84, 67, Vector2(70, 40))
	some(m, ["vx_wd_tent", "vx_wd_tent_v2"], [96, 69, 106, 68, 74, 69], Vector2(56, 34))
	set_at(m, "vx_wd_rig", 88, 44, Vector2(56, 46))
	set_at(m, "vx_wd_rig", 36, 43, Vector2(56, 46))
	some(m, ["vx_int_crates", "vx_int_clut_barrels"], [70, 66, 90, 66, 56, 34, 79, 59], CRATE, 1.0, true)
	fires(m, [100, 72])
	seams(m, site, [27, 43, 33, 47, 41, 41, 47, 39, 51, 41, 41, 52, 49, 51, 71, 44, 73, 46, 70, 54, 76, 54, 84, 48, 93, 48, 91, 38, 97, 37, 102, 39, 106, 47, 112, 46, 115, 48, 34, 57, 59, 45, 63, 54])
	lamps(m, [88, 47, 36, 46])
	m.field = room(m, 68, 47, 90, 24)
	people(m, [88, 63], [98, 66, 72, 45, 44, 41, 108, 48])
	loot(m, [111, 65, 34, 28])
	m.place["focus"] = at(68, 50) * T

static func rigs(m: Dictionary, a: Array):
	some(m, ["vx_wd_rig"], a, Vector2(56, 46))

static func heaps(m: Dictionary, a: Array, sc := 1.0):
	some(m, ["vx_wd_heap"], a, Vector2(52, 34), sc)

# ------------------------------------------ the spine: a vein along a crooked ridge

static func spine_land(m: Dictionary):
	country(m, [9, 13, 100], 6.0)
	least(m, 1, 2)
	disc(66, 50, 64, 38, 3.0, flat(m, 1))
	var run := [20, 40, 36, 32, 50, 36, 62, 50, 78, 56, 94, 50, 108, 38]
	band(run, 11.0, flat(m, 2), 3.0)
	band(run, 7.0, flat(m, 3), 2.0)
	band(run, 3.6, flat(m, 4), 1.0)
	band(run, 9.6, surf(m, Gen.SURF_FIELD), 2.0)
	down(m, 24, 78, 1)
	ridge(m)

static func spine_town(m: Dictionary, site: Dictionary):
	way(m, [32, 74, 40, 66, 44, 56, 46, 46, 48, 38, 40, 33, 28, 35], 1.4)
	way(m, [48, 38, 56, 43, 62, 50, 70, 54, 78, 56, 88, 53, 96, 48, 104, 41], 1.3)
	way(m, [78, 56, 80, 66, 72, 74, 54, 76, 40, 74], 1.3)
	way(m, [70, 54, 74, 44, 84, 34, 98, 28], 1.2)
	bigs(m, ["vx_wm_stack_2"], [106, 35.5, 0.0], 1.2)
	rigs(m, [58, 57, 66, 41, 98, 57, 32, 43])
	Bridges.track(m, "vx_ob_belt", F([68, 62, 60, 66, 50, 68, 44, 78]), {"from": 1.6, "to": 2.4, "sc": 1.0, "n": 3, "fps": 8.0})
	heaps(m, [44, 82, 50, 82, 88, 70], 1.3)
	set_at(m, "vx_ter_hab", 62, 78, Vector2(70, 40))
	tents(m, [92, 30, 84, 74])
	stuff(m, [52, 42, 76, 53, 90, 49, 66, 76, 54, 70, 36, 37, 86, 33])
	spires(m, [18, 50, 114, 54, 58, 30, 100, 68, 76, 34])
	seams(m, site, [34, 30, 44, 34.5, 42, 41, 53, 45, 58, 47.5, 54, 36, 62, 42, 66, 58, 72, 50, 74, 60, 84, 59, 84, 49, 91, 56, 94, 44, 101, 46, 24, 33, 28, 42, 52, 54, 78, 64, 104, 50])
	lamps(m, [58, 60, 66, 44, 46, 50, 98, 60])
	m.field = room(m, 66, 47, 80, 32)
	people(m, [68, 56], [48, 42, 82, 57, 98, 45, 42, 60, 78, 68])
	loot(m, [109, 40, 26, 38])
	m.place["focus"] = at(66, 50) * T

# ------------------------------------------ the cut: the wheel eats its way along it

static func cut_land(m: Dictionary):
	country(m, [9, 100], 5.0)
	least(m, 3, 3)
	var face := [18, 34, 40, 31, 64, 30, 88, 33, 112, 30]
	band(face, 6.0, flat(m, 4), 1.4)
	band([20, 48, 44, 46, 70, 46, 94, 48, 112, 46], 13.0, flat(m, 2), 1.4)
	band([26, 50, 48, 48, 72, 48, 94, 50, 108, 48], 9.0, flat(m, 1), 1.2)
	band([26, 50, 48, 48, 72, 48, 94, 50, 108, 48], 8.4, surf(m, Gen.SURF_FIELD), 1.0)
	down(m, 20, 80, 3)
	ridge(m)

static func cut_town(m: Dictionary, site: Dictionary):
	way(m, [32, 77, 42, 70, 48, 62, 52, 54, 62, 53, 76, 54, 90, 54, 100, 51], 1.6)
	way(m, [90, 54, 96, 62, 92, 72, 74, 78, 54, 78, 38, 76], 1.4)
	way(m, [62, 53, 58, 44, 62, 36, 72, 30, 86, 32], 1.2)
	big(m, "vx_wm_wheel", 78, 45.5, 0.0, 1.3, {"turn": true})
	Bridges.track(m, "vx_ob_belt", F([66, 62, 72, 66, 70, 74, 62, 84]), {"from": 3.2, "to": 4.4, "sc": 1.0, "n": 3, "fps": 8.0})
	heaps(m, [60, 87, 68, 87, 54, 85], 1.5)
	rigs(m, [40, 49, 102, 45])
	set_at(m, "vx_ter_hab", 82, 71, Vector2(70, 40))
	big(m, "vx_wm_crawler_1", 104, 72, 0.0)
	set_at(m, "vx_bd_tanks", 92, 78, Vector2(58, 30))
	stuff(m, [46, 54, 56, 56, 88, 51, 96, 55, 76, 73, 66, 32, 80, 30, 44, 74])
	seams(m, site, [30, 45, 34, 53, 44, 42.5, 46, 50, 50, 43, 54, 50, 56, 41.5, 60, 49, 66, 41, 72, 52, 74, 40, 82, 52, 84, 40.5, 92, 42, 94, 48, 100, 55, 106, 50, 36, 46, 70, 57, 84, 58])
	lamps(m, [60, 52, 78, 50, 92, 52, 40, 52])
	m.field = room(m, 68, 48, 84, 24)
	people(m, [66, 54], [48, 53, 84, 55, 98, 50, 72, 32, 80, 74])
	loot(m, [88, 30, 110, 47])
	m.place["focus"] = at(70, 49) * T

# ----------------------------------------- the rim: ore in the walls of an old crater

static func rim_land(m: Dictionary):
	country(m, [8, 12, 100], 5.0)
	least(m, 1, 3)
	disc(70, 50, 56, 38, 3.0, flat(m, 1))
	disc(72, 46, 47, 31.5, 3.0, flat(m, 2))
	disc(72, 46, 39, 26, 2.4, flat(m, 3))
	disc(72, 46, 29, 18.5, 2.0, flat(m, 2))
	disc(72, 46, 22, 13, 1.6, flat(m, 1))
	disc(74, 46, 11, 6, 1.4, nat(m, WET))
	disc(72, 46, 28, 17.5, 1.8, surf(m, Gen.SURF_FIELD))
	disc(72, 46, 20, 11.5, 1.4, func(i): if m.surf[i] == Gen.SURF_FIELD: m.surf[i] = G)
	disc(40, 79, 26, 8, 1.6, flat(m, 1))
	down(m, 20, 80, 1)
	ridge(m)

static func rim_town(m: Dictionary, site: Dictionary):
	way(m, [28, 77, 34, 72, 36, 64, 38, 54, 37, 44, 42, 32, 56, 24, 74, 22, 92, 25, 104, 34, 107, 46, 102, 58, 90, 67, 74, 70, 58, 68, 46, 62, 38, 54], 1.4)
	way(m, [58, 68, 60, 60, 60, 54, 56, 48, 60, 40, 70, 37], 1.3)
	way(m, [104, 40, 96, 42, 90, 46, 88, 52, 78, 56, 60, 54], 1.2)
	rigs(m, [54, 42, 92, 38, 84, 60])
	set_at(m, "vx_ter_hab", 74, 26.5, Vector2(70, 40))
	some(m, ["vx_wd_belt"], [66, 63.5], Vector2(110, 18))
	heaps(m, [74, 74, 52, 72], 1.2)
	tents(m, [58, 28, 100, 63])
	spires(m, [30, 48, 48, 26, 112, 40, 98, 26, 110, 56, 86, 72])
	stuff(m, [52, 64, 66, 25, 84, 23, 104, 52, 62, 57, 86, 48, 70, 40])
	seams(m, site, [48, 48, 50, 38, 56, 35, 64, 31.5, 74, 31, 82, 32, 90, 34, 97, 47, 96, 53, 91, 57, 78, 62, 70, 61.5, 54, 57, 49, 54, 64, 42, 84, 40, 62, 48, 68, 53.5, 82, 53, 66, 37])
	lamps(m, [54, 46, 92, 42, 80, 60, 74, 38])
	m.field = room(m, 72, 46, 58, 36)
	people(m, [62, 52], [58, 44, 84, 50, 94, 44, 74, 57, 80, 24, 40, 48])
	loot(m, [90, 27, 106, 60])
	m.place["focus"] = at(72, 48) * T

# ------------------------------------------- the shafts: one tower, a dozen hand pits

const HOLES := [[44, 40, 6, 4], [56, 30, 5.5, 3.6], [88, 32, 6.5, 4.2], [102, 44, 6, 4], [94, 58, 6.5, 4.2], [78, 66, 6, 4], [54, 58, 6, 4], [40, 54, 5, 3.4]]

static func shafts_land(m: Dictionary):
	country(m, [9, 14, 20, 100], 8.0)
	least(m, 2, 4)
	disc(70, 48, 50, 32, 3.0, flat(m, 2))
	disc(71, 44, 14, 8.5, 1.6, flat(m, 3))
	for e in HOLES:
		disc(e[0], e[1], e[2], e[3], 1.0, flat(m, 1))
		disc(e[0], e[1], e[2] - 0.4, e[3] - 0.3, 1.0, surf(m, Gen.SURF_FIELD))
	down(m, 22, 78, 2)
	ridge(m)

static func shafts_town(m: Dictionary, site: Dictionary):
	way(m, [31, 75, 42, 70, 54, 68, 62, 62, 66, 54, 70, 49, 78, 47], 1.5)
	way(m, [42, 70, 44, 62, 48, 48, 50, 40, 44, 40], 1.2)
	way(m, [50, 40, 58, 38, 66, 34, 78, 32, 88, 32], 1.2)
	way(m, [66, 54, 78, 56, 88, 52, 96, 50, 102, 44], 1.2)
	way(m, [88, 52, 90, 58, 95, 58], 1.2)
	way(m, [62, 62, 70, 66, 79, 66], 1.2)
	way(m, [62, 62, 56, 58], 1.1)
	big(m, "vx_wm_headframe", 72, 43, 0.0, 1.25)
	for e in HOLES:                          # what came out of each lies beside it
		heaps(m, [e[0] + e[2] + 2.6, e[1] - 1.5], 0.9)
	some(m, ["vx_dw_tent_p"], [40, 37, 104, 41], Vector2(70, 34))
	tents(m, [60, 48, 84, 40, 62, 72, 104, 54])
	set_at(m, "vx_ter_hab", 88, 45, Vector2(70, 40))
	set_at(m, "vx_dw_sled", 64, 51, Vector2(60, 30))
	stuff(m, [62, 44, 80, 50, 56, 50, 84, 58, 72, 62, 94, 38, 48, 34, 58, 66])
	fires(m, [58, 52, 66, 71])
	seams(m, site, [42, 38.5, 46.5, 41, 54, 29, 58, 31, 86, 30.5, 91, 33, 100, 42.5, 105, 45, 92, 57, 97, 59.5, 76, 65, 81, 67, 52, 57, 40, 53, 38, 55, 88, 34.5, 102, 46.5, 56, 60, 64, 38, 80, 38])
	lamps(m, [70, 48, 50, 42, 88, 36, 92, 54, 74, 64])
	m.field = room(m, 72, 47, 70, 40)
	people(m, [72, 49.5], [54, 48, 84, 50, 60, 36, 94, 48, 68, 64, 48, 60])
	loot(m, [66, 40, 108, 48])
	m.place["focus"] = at(71, 50) * T

# ------------------------------------- the horseshoe: a quarry bitten into a hillside

static func horseshoe_land(m: Dictionary):
	country(m, [50, 56, 62, 100], 8.0)
	least(m, 1, 4)
	disc(72, 38, 41, 24, 2.0, flat(m, 3))
	disc(72, 43, 33, 21, 1.8, flat(m, 2))
	disc(72, 48, 24, 18.5, 1.6, flat(m, 1))
	disc(72, 72, 36, 16, 3.0, flat(m, 1))
	disc(72, 41, 32, 19, 1.8, surf(m, Gen.SURF_FIELD))
	down(m, 22, 80, 1)
	ridge(m)

static func horseshoe_town(m: Dictionary, site: Dictionary):
	way(m, [35, 78, 48, 74, 60, 68, 68, 60, 72, 50], 1.6)
	way(m, [68, 60, 80, 58, 90, 56, 99, 50, 100, 42, 92, 32, 80, 27, 66, 26, 52, 29, 43, 38, 44, 48], 1.5)
	way(m, [100, 42, 108, 36, 108, 26, 98, 18], 1.2)
	rigs(m, [56, 52, 88, 48, 72, 32])
	bigs(m, ["vx_wm_stack_0"], [73, 42, 0.0], 1.3)
	Bridges.track(m, "vx_ob_belt", F([82, 62, 92, 68, 98, 76, 96, 86]), {"from": 1.6, "to": 3.0, "sc": 1.0, "n": 3, "fps": 8.0})
	heaps(m, [92, 88, 102, 88, 84, 84], 1.5)
	set_at(m, "vx_ter_hab", 54, 82, Vector2(70, 40))
	big(m, "vx_wm_crawler_0", 74, 77, 0.0)
	set_at(m, "vx_bd_tanks", 42, 70, Vector2(58, 30))
	tents(m, [104, 20, 62, 84])
	stuff(m, [64, 56, 80, 54, 50, 34, 88, 30, 64, 74, 86, 72, 97, 46, 60, 28])
	seams(m, site, [47, 42, 50, 38.5, 56, 34, 62, 31, 68, 29.5, 78, 30, 85, 33, 91, 37, 95, 43, 53, 46, 57, 42, 64, 38, 80, 38, 86, 42, 90, 46, 60, 48, 66, 46, 80, 47, 84, 52, 62, 58])
	lamps(m, [56, 55, 88, 52, 72, 36, 74, 73])
	m.field = room(m, 72, 44, 60, 34)
	people(m, [72, 52], [60, 54, 84, 56, 97, 38, 54, 32, 66, 66, 80, 72])
	loot(m, [100, 22, 42, 44])
	m.place["focus"] = at(72, 50) * T
