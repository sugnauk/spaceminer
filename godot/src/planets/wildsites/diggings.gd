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
	down(m, 22, 76, 4)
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
	for e in [[26, 47, 8, 3.2], [45, 51, 8, 3.0], [46, 40, 8, 3.2], [66, 45, 9, 3.4], [70, 54, 9, 3.0], [88, 47, 8, 3.6], [96, 38, 8, 3.0], [110, 47, 8, 3.4], [30, 56, 6, 2.4]]:
		disc(e[0], e[1], e[2], e[3], 1.2, nat(m, 0))
	disc(18, 74, 16, 12, 1.4, flat(m, 1))
	down(m, 40, 76, 1)
	ridge(m)

static func bars_town(m: Dictionary, site: Dictionary):
	way(m, [46, 70, 54, 66, 62, 63, 80, 62, 100, 64], 1.4)
	way(m, [22, 30, 40, 29, 62, 32, 84, 28, 104, 26], 1.3)
	span(m, "pier", [62, 64, 65, 59, 66, 52, 65, 44, 66, 36, 64, 31], 1)
	for e in [[84, 58, 0.0], [100, 57, 0.0], [38, 33, 0.0]]:
		set_at(m, "vx_wd_belt", e[0], e[1], Vector2(110, 18))
	some(m, ["vx_wd_heap"], [91, 60, 107, 60, 45, 34], Vector2(52, 34))
	set_at(m, "vx_ter_hab", 84, 67, Vector2(70, 40))
	some(m, ["vx_wd_tent", "vx_wd_tent_v2"], [96, 69, 106, 68, 74, 69], Vector2(56, 34))
	set_at(m, "vx_wd_rig", 88, 44, Vector2(56, 46))
	set_at(m, "vx_wd_rig", 27, 44, Vector2(56, 46))
	some(m, ["vx_int_crates", "vx_int_clut_barrels"], [70, 66, 90, 66, 56, 34, 79, 59], CRATE, 1.0, true)
	fires(m, [100, 72])
	seams(m, site, [22, 48, 32, 47, 41, 41, 47, 39, 51, 41, 41, 52, 49, 51, 71, 44, 73, 46, 70, 54, 76, 54, 84, 48, 93, 48, 91, 38, 97, 37, 102, 39, 106, 47, 112, 46, 115, 48, 30, 57, 59, 45, 63, 54])
	lamps(m, [88, 47, 27, 47])
	m.field = room(m, 68, 47, 90, 24)
	people(m, [88, 63], [98, 66, 72, 45, 44, 41, 108, 48])
	loot(m, [111, 65, 34, 28])
	m.place["focus"] = at(68, 50) * T
