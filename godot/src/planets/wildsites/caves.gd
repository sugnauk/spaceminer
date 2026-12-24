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
	down(m, 106, 80, 3)
	ridge(m)

static func slot_town(m: Dictionary, site: Dictionary):
	way(m, [96, 86, 84, 80, 68, 77, 54, 72, 58, 66, 57, 60, 56, 53, 62, 45, 72, 42, 86, 43, 98, 32, 112, 33], 1.3)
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

# --------------------------------- the falls: a pool under a cliff, the cave beside it

static func falls_land(m: Dictionary):
	country(m, [30, 100], 5.0)
	least(m, 1, 4)
	for i in range(Gen.W * Gen.H):
		m.lv[i] = 4 if m.lv[i] > 4 or i / Gen.W < 30 + nz.get_noise_2d(i % Gen.W * 0.5, 40.0) * 5.0 else 1
	disc(70, 34, 20, 12, 1.6, flat(m, 1))
	disc(30, 40, 16, 9, 2.0, flat(m, 2))
	disc(112, 42, 14, 10, 2.0, flat(m, 2))
	disc(112, 32, 11, 7, 1.6, flat(m, 3))
	disc(104, 30, 5, 4, 1.0, flat(m, 3))
	band([54, 0, 56, 12, 60, 20, 60, 28], 2.4, nat(m, WET), 0.6)
	disc(60, 32, 12, 7.5, 1.4, nat(m, WET))
	band([60, 36, 64, 46, 58, 58, 66, 70, 62, 84, 66, 98], 3.0, nat(m, WET), 1.6)
	down(m, 24, 78, 1)
	ridge(m)

static func falls_town(m: Dictionary, site: Dictionary):
	var y := 22.0                            # its foot stands where the cliff ends
	while int(m.lv[Gen.idx(int(fx(60.0)), int(y))]) > 1 and y < 40.0:
		y += 0.5
	var runs: String = load("res://src/planets/wild_plans.gd").runs(m.land, str(m.style))
	if runs != "":
		m.marks.append({"model": "vx_wm_falls_" + runs, "p": at(60, y + 0.4) * T, "sc": 1.3, "n": 3, "fps": 7.0})
	way(m, [32, 74, 42, 68, 50, 60, 52, 50, 48, 43], 1.4)
	span(m, "timber", [52, 56, 58, 55, 64, 53, 72, 52], 1)
	way(m, [72, 52, 80, 47, 82, 38, 80, 31], 1.4)
	way(m, [80, 47, 94, 46, 106, 44, 112, 38, 111, 32, 106, 25, 96, 20, 82, 18], 1.3)
	mouth(m, 79, 25.6, 1.35)
	mites(m, [73, 29, 86, 29, 90, 33, 70, 36, 46, 38, 74, 40, 98, 40])
	bigs(m, ["vx_wm_stack_2"], [44, 34, 0.0], 1.2)
	some(m, ["vx_ter_boulder_0", "vx_ter_boulder_1"], [50, 40, 72, 45, 66, 62, 54, 66, 90, 56, 40, 52], Vector2(34, 22), 1.7, true)
	set_at(m, "vx_wd_tent", 44, 60, Vector2(56, 34))
	fires(m, [48, 64])
	seams(m, site, [74, 33, 86, 34, 90, 38, 68, 41, 77, 43, 48, 47, 44, 40, 96, 42, 102, 48, 116, 40, 90, 22, 100, 16])
	m.cave = room(m, 78, 36, 28, 18)
	people(m, [80, 33], [78, 38, 86, 41, 70, 47, 94, 49, 52, 46, 104, 41])
	loot(m, [85, 31, 84, 14, 36, 40])
	m.place["focus"] = at(74, 42) * T

# --------------------------------------- the warren: lanes and arches between the fins

static func warren_land(m: Dictionary):
	country(m, [-99, -99, 18, 24, 100], 5.0)
	for e in [[30, 34, 52, 30], [52, 46, 76, 41], [78, 60, 104, 53], [40, 64, 62, 60], [88, 34, 112, 30]]:
		band(e, 3.6, flat(m, 2), 1.0)
		band(e, 1.8, flat(m, 3), 0.7)
	disc(72, 27, 14, 7, 1.4, flat(m, 1))
	disc(66, 50, 50, 30, 2.0, func(i): if m.lv[i] == 1: surf(m, Gen.SURF_FIELD).call(i))
	down(m, 22, 78, 1)
	ridge(m)

static func warren_town(m: Dictionary, site: Dictionary):
	way(m, [30, 75, 38, 72, 50, 70, 64, 68, 72, 60, 70, 52, 60, 54, 46, 54, 38, 46, 44, 40, 58, 36, 68, 32], 1.3)
	way(m, [70, 52, 82, 48, 90, 44, 84, 36, 76, 32], 1.3)
	way(m, [82, 48, 98, 46, 110, 42], 1.2)
	mouth(m, 72, 21.5, 1.5)
	arches(m, [70, 60, 40, 42, 86, 40], 1.4)
	arches(m, [58, 52.5, 96, 47], 1.1)
	bigs(m, ["vx_wm_stack_1", "vx_wm_stack_0", "vx_wm_stack_2"], [64, 43, 0.0, 34, 32, 0.0, 48, 62, 0.0, 92, 56.5, 0.0, 102, 31, 0.0, 46, 31, 0.0, 106, 54, 0.0], 1.2)
	spires(m, [54, 45, 74, 40, 80, 59, 60, 60, 92, 33, 112, 48, 30, 56, 84, 68, 98, 66])
	mites(m, [62, 30, 82, 30, 66, 36, 52, 38, 78, 37, 90, 38, 100, 43, 50, 50, 78, 53, 64, 65])
	seams(m, site, [60, 33, 80, 34, 70, 37, 56, 40, 92, 41, 104, 40, 112, 38, 42, 50, 50, 57, 66, 55, 76, 55, 92, 62, 58, 65, 34, 40])
	set_at(m, "vx_wd_tent_v2", 40, 76, Vector2(56, 34))
	fires(m, [46, 76])
	m.cave = room(m, 72, 32, 38, 16)
	people(m, [72, 30], [64, 34, 80, 38, 88, 46, 64, 55, 42, 44, 76, 58])
	loot(m, [80, 27.5, 114, 44, 36, 60])
	m.place["focus"] = at(72, 38) * T

# ------------------------------------ the tube: an old lava tunnel with its roof in

const PITS := [[36, 62, 9, 6.5], [54, 52, 9.5, 7], [74, 47, 10.5, 7.5], [93, 38, 9.5, 6.5], [108, 26, 9, 6]]

static func tube_land(m: Dictionary):
	country(m, [-99, 9, 100], 5.0)
	var run := []
	for e in PITS:
		run.append_array([e[0], e[1]])
		disc(e[0], e[1], e[2] + 5.0, e[3] + 4.6, 1.0, flat(m, 2))
	band(run, 5.0, flat(m, 2), 0.8)
	band(run, 2.9, flat(m, 1), 0.5)
	band(run, 2.9, surf(m, Gen.SURF_FIELD), 0.5)
	for e in PITS:
		disc(e[0], e[1], e[2], e[3], 1.2, flat(m, 1))
		disc(e[0], e[1], e[2] - 0.5, e[3] - 0.5, 1.2, surf(m, Gen.SURF_FIELD))
	disc(78, 49, 5, 2.4, 0.8, nat(m, WET))
	down(m, 18, 82, 3)
	ridge(m)

static func tube_town(m: Dictionary, site: Dictionary):
	way(m, [32, 78, 37, 76, 38, 70, 38, 62, 44, 58, 54, 53, 64, 49, 72, 45, 84, 42, 92, 38, 100, 32, 107, 27], 1.3)
	way(m, [36, 77, 56, 74, 70, 66, 86, 60, 100, 52, 110, 44, 116, 34, 110, 27], 1.2)
	span(m, "rope", [60, 70, 62, 62, 63, 50, 60, 38, 58, 30], 3)
	way(m, [58, 30, 72, 28, 86, 24], 1.2)
	mouth(m, 75, 40, 1.35)
	mouth(m, 108, 20.4, 1.1)
	arches(m, [45, 57.5, 84.5, 42.5, 101, 32.5], 1.2)
	mites(m, [30, 62, 40, 66, 50, 48, 58, 56, 66, 44, 82, 48, 88, 36, 96, 42, 104, 28, 113, 26, 70, 52])
	some(m, ["vx_ter_boulder_0", "vx_ter_boulder_1"], [34, 58, 56, 48, 68, 50, 92, 42, 110, 30, 76, 62, 50, 76, 48, 40], Vector2(34, 22), 1.6, true)
	spires(m, [36, 46, 88, 52, 70, 32, 24, 56, 98, 60])
	seams(m, site, [32, 65, 40, 59, 34, 60, 48, 53, 57, 49, 54, 57, 66, 47, 82, 45, 72, 52, 90, 34, 98, 38, 105, 24, 113, 29, 88, 41])
	set_at(m, "vx_wd_tent", 50, 80, Vector2(56, 34))
	fires(m, [46, 78])
	m.cave = room(m, 75, 46, 24, 14)
	people(m, [74, 44], [68, 48, 80, 45, 55, 53, 93, 39, 38, 63, 106, 27, 64, 34])
	loot(m, [81, 42, 112, 24, 84, 21])
	m.place["focus"] = at(74, 47) * T

# ------------------------------------ the mount: holes at every step of a steep hill

static func mount_land(m: Dictionary):
	country(m, [8, 12, 100], 5.0)
	least(m, 1, 2)
	disc(70, 50, 60, 38, 3.0, flat(m, 1))
	disc(72, 34, 46, 29, 2.6, flat(m, 2))
	disc(74, 28, 36, 23, 2.2, flat(m, 3))
	disc(76, 22, 26, 17, 1.8, flat(m, 4))
	disc(78, 16, 16, 11, 1.4, flat(m, 5))
	disc(44, 72, 9, 4.6, 1.4, nat(m, WET))
	down(m, 20, 76, 1)
	ridge(m)

static func mount_town(m: Dictionary, site: Dictionary):
	way(m, [28, 72, 36, 66, 50, 66, 66, 68, 82, 67, 94, 62, 98, 55, 90, 54, 76, 56, 60, 55, 48, 50, 44, 44, 52, 42, 66, 45, 80, 44, 92, 41, 96, 34, 90, 32, 80, 34, 68, 33, 60, 28, 62, 22, 72, 22, 80, 21], 1.3)
	mouth(m, 62, 60.5, 1.0)
	mouth(m, 80, 49, 1.0)
	mouth(m, 78, 13.6, 1.25)
	mites(m, [56, 63, 68, 64, 74, 53, 86, 52, 58, 46, 72, 39, 84, 38, 70, 20, 86, 20, 66, 26, 90, 47])
	bigs(m, ["vx_wm_stack_2", "vx_wm_stack_0"], [50, 33, 0.0, 104, 40, 0.0, 34, 50, 0.0], 1.2)
	spires(m, [40, 38, 108, 56, 98, 26, 54, 24, 28, 58, 112, 68, 72, 76])
	some(m, ["vx_ter_boulder_0", "vx_ter_boulder_1"], [70, 62, 88, 58, 56, 50, 72, 48, 86, 36, 74, 29, 90, 24], Vector2(34, 22), 1.6, true)
	seams(m, site, [54, 61, 72, 62, 88, 65, 72, 52, 88, 50, 52, 46, 64, 40, 78, 39, 98, 38, 74, 31, 64, 30, 86, 23, 70, 17])
	set_at(m, "vx_wd_tent", 40, 80, Vector2(56, 34))
	fires(m, [46, 79])
	m.cave = room(m, 78, 21, 30, 12)
	people(m, [78, 18.5], [66, 65, 84, 55, 60, 52, 74, 42, 94, 36, 68, 30, 86, 21])
	loot(m, [85, 17.5, 98, 48, 48, 56])
	m.place["focus"] = at(74, 40) * T

# -------------------------------------------- the grotto: across the water of a cove

static func grotto_land(m: Dictionary):
	country(m, [9, 14, 34, 100], 6.0)
	least(m, 2, 4)
	disc(72, 52, 48, 34, 3.0, flat(m, 2))
	disc(74, 54, 43, 29, 3.0, flat(m, 1))
	disc(76, 57, 38, 24, 2.8, nat(m, WET))
	disc(74, 34, 17, 7, 1.4, nat(m, 0))
	disc(74, 33, 15, 6, 1.4, flat(m, 1))
	for e in [[56, 52, 6, 3.4], [66, 62, 6, 3], [84, 54, 7, 3.6], [98, 64, 6, 3], [82, 72, 6, 3], [96, 46, 5, 2.4]]:
		disc(e[0], e[1], e[2], e[3], 1.2, nat(m, 0))
	down(m, 20, 78, 2)
	ridge(m)

static func grotto_town(m: Dictionary, site: Dictionary):
	way(m, [28, 74, 32, 66, 34, 56, 37, 50], 1.4)
	span(m, "pier", [36, 51, 46, 52, 56, 52, 62, 45, 68, 38, 72, 36], 1)
	span(m, "rope", [58, 53, 66, 57, 76, 56, 84, 54, 92, 49, 96, 46, 104, 40, 110, 36], 1)
	way(m, [108, 38, 112, 32, 108, 24, 94, 20, 80, 18], 1.2)
	mouth(m, 74, 28.4, 1.45)
	arches(m, [90, 63, 60, 66], 1.5)
	bigs(m, ["vx_wm_stack_2", "vx_wm_stack_0", "vx_wm_stack_1"], [66, 62, 0.0, 104, 56, 0.0, 82, 72, 0.0, 48, 64, 0.0], 1.15)
	mites(m, [66, 33, 82, 33, 62, 35, 86, 35, 54, 50, 86, 53, 98, 63, 80, 56, 100, 45])
	some(m, ["vx_cd_barge"], [44, 57], Vector2(90, 34))
	spires(m, [42, 36, 104, 30, 30, 42, 56, 26, 90, 28])
	seams(m, site, [64, 36.5, 69, 32, 80, 31, 84, 36, 58, 51, 53, 54, 82, 53, 88, 56, 98, 45, 96, 65, 101, 64, 38, 60, 112, 28, 100, 18])
	set_at(m, "vx_wd_tent_v2", 36, 78, Vector2(56, 34))
	fires(m, [42, 78])
	m.cave = room(m, 74, 34, 30, 12)
	people(m, [74, 33.5], [68, 36, 80, 36, 57, 53, 84, 56, 97, 47, 40, 52, 104, 22])
	loot(m, [81, 34, 84, 15, 99, 65.5])
	m.place["focus"] = at(74, 42) * T
