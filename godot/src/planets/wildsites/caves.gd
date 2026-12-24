extends "res://src/planets/wildsites/kit.gd"
## Caves.

# ----------------------------------- the sinkhole: the ground fell in on the cave

static func sink_land(m: Dictionary):
	ground(m, 4)
	country(m, [11, 100], 6.0)
	disc(70, 47, 35, 26, 2.4, flat(m, 3))
	disc(71, 44, 28, 19.5, 2.0, flat(m, 2))
	disc(72, 41, 22, 14, 1.6, flat(m, 1))
	disc(80, 43, 8, 4.5, 1.2, nat(m, WET))
	disc(71, 43, 26, 17.5, 2.0, surf(m, Gen.SURF_FIELD))
	down(m, 24, 78, 4)
	ridge(m)

static func sink_town(m: Dictionary, site: Dictionary):
	way(m, [31, 76, 44, 76, 60, 78, 78, 76, 94, 68, 101, 56, 99, 46, 92, 44, 86, 53, 76, 59, 62, 58, 52, 50, 50, 42, 56, 40, 63, 42], 1.4)
	mouth(m, 71, 32, 1.6)
	some(m, ["vx_wd_mite", "vx_wd_mite_v2"], [56, 35, 60, 32, 84, 33, 88, 37, 62, 47, 70, 50, 85, 49, 52, 46, 93, 50, 90, 32, 66, 52], Vector2(26, 18), 1.2)
	for q in [[60, 32], [88, 37], [70, 50], [52, 46]]:
		m.glows = m.get("glows", []) + [at(q[0], q[1]) * T]
	some(m, ["vx_ter_boulder_0", "vx_ter_boulder_1"], [44, 58, 58, 66, 74, 65, 88, 61, 48, 34, 97, 38], Vector2(34, 22), 1.7, true)
	set_at(m, "vx_wd_tent", 42, 72, Vector2(56, 34))
	fires(m, [48, 72])
	seams(m, site, [58, 37, 63, 36, 80, 36, 85, 40, 77, 48, 68, 46, 58, 44, 90, 41, 66, 56, 80, 56, 56, 52, 47, 40])
	m.cave = room(m, 71, 41, 40, 20)
	people(m, [71, 37], [64, 39, 78, 39, 74, 52, 56, 46, 90, 47])
	loot(m, [66, 34.5, 95, 41, 50, 54])
	m.place["focus"] = at(71, 44) * T

# -------------------------------- the slot: a canyon with holes in its north wall

static func slot_land(m: Dictionary):
	country(m, [9, 13, 100], 4.0)
	var run := [0, 66, 18, 62, 34, 52, 50, 54, 66, 44, 84, 46, 100, 34, 116, 36, 128, 30]
	band(run, 11.0, flat(m, 2), 3.0)
	band(run, 8.5, flat(m, 1), 1.4)
	band(run, 6.2, flat(m, 0), 1.0)
	band(run, 6.0, surf(m, Gen.SURF_FIELD), 1.0)
	band([0, 68, 18, 65, 34, 55, 50, 57, 66, 47, 84, 49, 100, 37, 116, 39, 128, 33], 1.6, nat(m, WET), 0.5)
	disc(66, 45, 14, 10, 1.4, flat(m, 1))
	disc(66, 45, 12, 8, 1.2, flat(m, 0))
	disc(66, 45, 11.5, 7.5, 1.2, surf(m, Gen.SURF_FIELD))
	disc(68, 49, 7, 2.6, 0.8, nat(m, WET))
	down(m, 40, 80, 3)
	ridge(m)

static func slot_town(m: Dictionary, site: Dictionary):
	way(m, [46, 76, 54, 72, 58, 66, 57, 60, 56, 53, 62, 45, 72, 42, 86, 43, 98, 32, 112, 33], 1.3)
	way(m, [54, 52, 42, 50, 30, 52, 18, 58], 1.2)
	span(m, "rope", [84, 66, 88, 60, 89, 50, 88, 36, 90, 28], 3)
	mouth(m, 67, 38.4, 1.4)
	under(m, "vx_wd_arch_sand" if str(m.style) == "sand" else "vx_wd_arch_stone", 44, 52, 48.0, 1.3)
	under(m, "vx_wd_arch_sand" if str(m.style) == "sand" else "vx_wd_arch_stone", 103, 34, 48.0, 1.3)
	some(m, ["vx_wd_mite", "vx_wd_mite_v2"], [56, 42, 60, 40, 76, 40, 80, 43, 32, 48, 26, 54, 94, 36, 110, 31, 76, 49], Vector2(26, 18), 1.1)
	for q in [[60, 40], [80, 43], [26, 54], [110, 31]]:
		m.glows = m.get("glows", []) + [at(q[0], q[1]) * T]
	seams(m, site, [58, 46, 63, 42, 73, 45, 77, 44, 48, 51, 38, 49, 22, 57, 14, 60, 92, 40, 97, 35, 108, 34, 118, 32])
	set_at(m, "vx_wd_tent_v2", 80, 70, Vector2(56, 34))
	fires(m, [86, 71])
	m.cave = room(m, 66, 45, 44, 14)
	people(m, [68, 42], [60, 44, 76, 46, 46, 51, 96, 36, 34, 51])
	loot(m, [71, 40.5, 114, 34, 16, 58])
	m.place["focus"] = at(67, 45) * T
