extends "res://src/planets/wildsites/kit.gd"
## Crash sites. The hulls are art/voxel/pipeline/wild_wrecks.py; a bow points west unturned.

static func debris(m: Dictionary, a: Array):
	var k := ["vx_dw_chunk_0", "vx_wreck_small", "vx_dw_chunk_1", "vx_ter_debris_0", "vx_dw_chunk_2", "vx_ter_debris_1"]
	for i in range(a.size() / 2):
		set_at(m, k[i % k.size()], a[i * 2], a[i * 2 + 1], Vector2(38, 20), 1.0, fmod(i * 0.9, 1.4) - 0.7, true)

static func parts(m: Dictionary, a: Array):
	var l := ["Engine housing", "Reactor bay", "Weapon mount", "Cargo spine"]
	for i in range(4):
		m.salvage.append({"p": at(a[i * 2], a[i * 2 + 1]) * T, "kind": "part", "label": l[i]})
	m.salvage.append({"p": at(a[8], a[9]) * T, "kind": "box", "label": "Black box"})

static func crew(m: Dictionary, a: Array):
	for i in range(3):
		m.survivors.append(at(a[i * 2], a[i * 2 + 1]) * T)
		m.bare.append(Rect2i(Gen.tile_of(m.survivors[-1]) - Vector2i.ONE, Vector2i(3, 3)))

# --------------------------------- the ledges: she broke up coming down the steps

static func ledge_land(m: Dictionary):
	country(m, [10, 25, 40, 58, 76], 7.0, 0.10)
	disc(94, 20, 15, 7, 1.4, flat(m, 4))
	disc(72, 35, 15, 8, 1.4, flat(m, 3))
	disc(46, 53, 18, 9, 1.4, flat(m, 2))
	down(m, 101, 80, 1)
	ridge(m)

static func ledge_town(m: Dictionary, _site: Dictionary):
	band([112, 11, 104, 15, 96, 19, 86, 25, 74, 33, 64, 41, 54, 48, 42, 55, 32, 60], 3.6, surf(m, Gen.SURF_SCORCH), 1.6)
	big(m, "vx_ww_war_stern", 95, 20, -0.42, 1.4)
	big(m, "vx_ww_war_mid", 71, 35, -0.66, 1.4)
	big(m, "vx_ww_war_bow", 47, 51.5, -0.36, 1.4)
	way(m, [87, 76, 78, 70, 68, 64, 58, 60, 52, 62], 1.2)
	way(m, [68, 64, 78, 56, 84, 46, 82, 38], 1.1)
	way(m, [84, 44, 96, 36, 106, 30, 106, 22], 1.1)
	debris(m, [106, 26, 85, 30, 83, 21, 60, 38, 59, 44, 81, 42, 34, 49, 34, 61, 56, 58, 28, 56, 90, 14, 66, 28])
	some(m, ["vx_wd_frame", "vx_wd_frame_v2"], [58, 46, 85, 33], Vector2(76, 20))
	set_at(m, "vx_wd_fin", 108, 14, Vector2(50, 20))
	parts(m, [101, 26.5, 78, 41.5, 64, 40.5, 51, 59.5, 38, 60])
	crew(m, [56, 63, 50, 65, 62, 62])
	set_at(m, "vx_wd_tent", 66, 68, Vector2(56, 34))
	fires(m, [60, 66])
	m.smoke = [at(98, 17) * T, at(72, 32) * T, at(48, 51) * T]
	m.wreck = {"p": at(46, 58) * T, "a": 0.0}
	m.crash = room(m, 56, 56, 40, 20)
	people(m, [58, 57], [72, 44, 40, 62, 90, 27, 64, 60])
	loot(m, [90, 21, 32, 53])
	m.place["focus"] = at(60, 52) * T

# --------------------------------------------- the lake: half of her under water

static func lake_land(m: Dictionary):
	country(m, [9, 14, 20, 100], 7.0)
	for i in range(Gen.W * Gen.H):
		m.lv[i] = maxi(2, m.lv[i])
	disc(66, 46, 45, 29, 3.0, flat(m, 2))
	disc(68, 45, 38, 22, 3.0, flat(m, 1))
	disc(70, 44, 32, 17, 2.4, nat(m, WET))
	disc(53, 50, 9, 4.4, 1.2, nat(m, 0))
	disc(87, 53, 8, 3.4, 1.2, nat(m, 0))
	disc(73, 35, 6, 3, 0.8, nat(m, 0))
	down(m, 24, 76, 2)
	ridge(m)

static func lake_town(m: Dictionary, _site: Dictionary):
	big(m, "vx_ww_haul_stern", 45, 45, PI - 0.1, 1.45)
	big(m, "vx_ww_haul_mid", 64, 42.5, PI + 0.2, 1.45)
	big(m, "vx_ww_haul_bow", 84, 46, PI + 0.34, 1.45)
	band([10, 40, 22, 42, 34, 45, 44, 47], 3.4, surf(m, Gen.SURF_SCORCH), 1.4)
	way(m, [31, 72, 38, 67, 46, 63, 60, 65, 78, 64, 90, 59], 1.2)
	span(m, "pier", [58, 65, 60, 59, 61, 53, 60, 49], 1)
	some(m, ["vx_wd_frame", "vx_wd_frame_v2"], [27, 43, 17, 40], Vector2(76, 20))
	set_at(m, "vx_wd_fin", 73, 35, Vector2(50, 20))
	debris(m, [36, 40, 36, 52, 30, 49, 58, 57, 76, 55, 92, 52, 96, 40, 87, 53, 74, 60, 20, 47])
	some(m, ["vx_dw_sled", "vx_wd_tent"], [82, 61, 94, 62], Vector2(60, 30))
	parts(m, [38, 51.5, 47, 50.5, 57, 49, 86, 51.5, 76, 35.5])
	crew(m, [86, 58, 92, 57, 97, 59])
	fires(m, [89, 62])
	m.smoke = [at(48, 43) * T, at(66, 38) * T]
	m.wreck = {"p": at(50, 51) * T, "a": 0.0}
	m.crash = room(m, 66, 50, 60, 24)
	people(m, [48, 56], [38, 48, 60, 62, 80, 58, 98, 50])
	loot(m, [71, 36, 100, 56])
	m.place["focus"] = at(66, 50) * T

static func boxes(m: Dictionary, a: Array):
	bigs(m, ["vx_ww_box_0", "vx_ww_box_1", "vx_ww_box_2"], a, 1.1)

# --------------------------------------- the scar: one long furrow, and at its end her

static func scar_land(m: Dictionary):
	country(m, [9, 14, 100], 7.0)
	least(m, 2)
	disc(66, 50, 56, 32, 3.0, flat(m, 2))
	var run := [120, 12, 104, 20, 88, 30, 72, 40, 58, 50]
	band(run, 9.0, flat(m, 3), 3.0)
	band(run, 5.6, flat(m, 2), 1.0)
	disc(52, 54, 17, 10.5, 1.8, flat(m, 2))
	disc(52, 54, 13, 7.5, 1.4, flat(m, 1))
	down(m, 20, 78, 2)
	ridge(m)

static func scar_town(m: Dictionary, _site: Dictionary):
	band([112, 15, 104, 20, 88, 30, 72, 40, 58, 50, 48, 56], 3.4, surf(m, Gen.SURF_SCORCH), 1.4)
	way(m, [32, 75, 42, 72, 52, 68, 56, 60, 64, 56, 72, 47, 82, 42, 92, 36, 104, 28], 1.2)
	way(m, [72, 47, 84, 54, 98, 58, 108, 50, 104, 40, 100, 32], 1.1)
	big(m, "vx_ww_fast_nose", 48.5, 54.5, -0.5, 1.4)
	big(m, "vx_ww_fast_tail", 70, 39.5, -0.56, 1.4)
	big(m, "vx_ww_bell", 92, 28, -0.9, 1.15)
	set_at(m, "vx_wd_fin", 82, 31, Vector2(50, 20))
	big(m, "vx_ww_box_2", 100, 20, 0.5, 1.1)
	debris(m, [58, 45, 64, 50, 80, 38, 86, 33, 98, 25, 108, 18, 60, 55, 40, 50, 76, 46, 90, 40, 54, 48])
	spires(m, [34, 40, 40, 34, 96, 47, 112, 38, 88, 62, 72, 64])
	big(m, "vx_ww_pod", 84, 57.5, 0.0, 1.2)
	set_at(m, "vx_wd_tent_v2", 78, 58, Vector2(56, 34))
	fires(m, [74, 56])
	parts(m, [58, 57, 78, 42, 90, 32, 103, 24, 43, 58])
	crew(m, [76, 53.5, 80, 55, 71, 58.5])
	m.smoke = [at(52, 52) * T, at(73, 37) * T]
	m.wreck = {"p": at(54, 58.5) * T, "a": 0.0}
	m.crash = room(m, 64, 52, 40, 22)
	people(m, [65, 55.5], [50, 60, 72, 50, 84, 44, 98, 34, 66, 61])
	loot(m, [106, 24, 39, 54])
	m.place["focus"] = at(62, 52) * T

# ------------------------------------------- the gorge: broken in three across it

static func gorge_land(m: Dictionary):
	country(m, [9, 13, 100], 6.0)
	least(m, 3, 4)
	var run := [74, 0, 70, 16, 76, 32, 69, 48, 75, 64, 68, 80, 72, 98]
	band(run, 12.5, flat(m, 2), 2.0)
	band(run, 9.0, flat(m, 1), 1.6)
	band(run, 2.8, nat(m, WET), 0.8)
	down(m, 22, 76, 3)
	ridge(m)

static func gorge_town(m: Dictionary, _site: Dictionary):
	band([26, 36, 40, 39, 54, 42, 62, 45], 3.6, surf(m, Gen.SURF_SCORCH), 1.4)
	way(m, [30, 73, 40, 66, 48, 58, 56, 56, 64, 57, 68, 60, 78, 60, 88, 58, 96, 52], 1.3)
	way(m, [48, 58, 46, 48, 50, 34, 57, 26], 1.2)
	span(m, "rope", [57, 26, 64, 25, 74, 27, 84, 25, 92, 28], 3)
	way(m, [92, 28, 100, 36, 102, 44, 96, 52], 1.2)
	big(m, "vx_ww_barge_tug", 45, 41, PI + 0.16, 1.4)
	big(m, "vx_ww_barge_rack", 65, 46, PI + 0.42, 1.4)
	big(m, "vx_ww_barge_head", 94, 43, PI - 0.3, 1.4)
	boxes(m, [56, 40, 0.5, 62, 52, 1.1, 78, 42, -0.4, 80, 53, 0.2, 86, 50, 0.9, 60, 65, -0.3, 36, 36, 0.3, 88, 37, -0.6])
	big(m, "vx_ww_bell", 30, 42, 0.4, 1.1)
	debris(m, [40, 34, 52, 49, 84, 39, 100, 38, 56, 34, 70, 53, 64, 36, 102, 50, 34, 46, 76, 47])
	set_at(m, "vx_wd_tent", 104, 57, Vector2(56, 34))
	fires(m, [98, 57])
	parts(m, [54, 45.5, 60, 57, 77, 50, 90, 50, 104, 46])
	crew(m, [101, 55, 96, 60, 105, 53])
	m.smoke = [at(45, 40) * T, at(66, 45) * T]
	m.wreck = {"p": at(52, 52) * T, "a": 0.0}
	m.crash = room(m, 70, 47, 56, 26)
	people(m, [88, 55], [50, 54, 66, 58, 80, 57, 62, 27, 98, 48])
	loot(m, [70, 40, 36, 32])
	m.place["focus"] = at(74, 48) * T

# ----------------------------------- the crater: a mail boat, nose down in the middle

static func crater_land(m: Dictionary):
	country(m, [8, 12, 17, 100], 6.0)
	least(m, 2, 4)
	disc(72, 47, 48, 32, 3.0, flat(m, 2))
	disc(72, 46, 35, 23.5, 2.6, flat(m, 3))
	disc(72, 46, 28, 18, 1.8, flat(m, 2))
	disc(72, 46, 21, 13, 1.4, flat(m, 1))
	down(m, 22, 78, 2)
	ridge(m)

static func crater_town(m: Dictionary, _site: Dictionary):
	disc(72, 45, 13, 8, 2.4, surf(m, Gen.SURF_SCORCH))
	for i in range(9):                       # what the blow threw out
		var q := Vector2.from_angle(i * TAU / 9.0 + 0.35) * Vector2(1.0, 0.68)
		band([72 + q.x * 12, 45 + q.y * 12, 72 + q.x * (30 + i % 3 * 6), 45 + q.y * (30 + i % 3 * 6)], 0.9, surf(m, Gen.SURF_SCORCH), 0.8)
	way(m, [30, 74, 38, 67, 44, 58, 52, 52, 60, 50, 68, 51, 78, 51, 88, 47, 96, 42, 106, 38], 1.3)
	way(m, [106, 38, 108, 52, 100, 66, 84, 73, 64, 74, 46, 72, 38, 67], 1.2)
	big(m, "vx_ww_post", 72, 44.5, 0.0, 1.5, {"turn": true})
	boxes(m, [60, 41, 0.6, 84, 42, -0.5, 80, 55, 0.2, 58, 56, -0.7, 94, 50, 1.0, 50, 42, 0.1, 90, 33, 0.4])
	big(m, "vx_ww_bell", 98, 58, 0.7, 1.1)
	debris(m, [64, 47, 80, 46, 70, 38, 86, 50, 56, 48, 78, 37, 104, 46, 48, 62, 72, 68, 40, 44, 66, 54])
	big(m, "vx_ww_pod", 60, 69, 0.0, 1.2)
	set_at(m, "vx_wd_tent", 70, 71, Vector2(56, 34))
	fires(m, [66, 71.5])
	parts(m, [66, 41.5, 81, 48.5, 62, 53, 76, 39, 97, 54.5])
	crew(m, [63, 72.5, 68, 69, 75, 70.5])
	m.smoke = [at(73, 42) * T, at(84, 43) * T]
	m.wreck = {"p": at(72, 49) * T, "a": 0.0}
	m.crash = room(m, 72, 47, 42, 28)
	people(m, [74, 50], [60, 47, 84, 47, 70, 57, 92, 45, 54, 54])
	loot(m, [88, 37, 53, 38])
	m.place["focus"] = at(72, 48) * T

# ------------------------------------- the stacks: she came down among pillars of rock

static func stacks_land(m: Dictionary):
	country(m, [9, 14, 20, 100], 7.0)
	least(m, 1)
	disc(70, 50, 54, 33, 3.0, flat(m, 1))
	for e in [[36, 40, 10, 6], [104, 60, 12, 7], [60, 64, 9, 5], [92, 32, 11, 6]]:
		disc(e[0], e[1], e[2], e[3], 1.6, flat(m, 2))
	down(m, 22, 78, 1)
	ridge(m)

static func stacks_town(m: Dictionary, _site: Dictionary):
	band([112, 40, 98, 43, 86, 46, 72, 47, 60, 48, 46, 53], 3.2, surf(m, Gen.SURF_SCORCH), 1.5)
	way(m, [31, 76, 42, 70, 50, 60, 58, 56, 70, 54, 82, 53, 92, 50, 102, 48], 1.3)
	way(m, [58, 56, 52, 46, 54, 36, 66, 34, 80, 36, 90, 40, 92, 50], 1.2)
	big(m, "vx_ww_war_bow", 54, 51, -0.3, 1.35)
	big(m, "vx_ww_war_stern", 79, 46.5, 0.22, 1.35)
	bigs(m, ["vx_wm_stack_0", "vx_wm_stack_2", "vx_wm_stack_1"], [44, 47, 0.0, 66, 43.5, 0.0, 92, 45, 0.0, 60, 40, 0.0, 74, 60, 0.0, 86, 32, 0.0, 34, 39, 0.0, 104, 57, 0.0, 48, 32, 0.0, 60, 63, 0.0, 104, 36, 0.0, 88, 66, 0.0, 38, 58, 0.0], 1.35)
	spires(m, [50, 40, 98, 40, 68, 66, 80, 65, 110, 50, 74, 29, 30, 48])
	debris(m, [62, 51, 68, 51, 88, 54, 72, 40, 96, 46, 58, 46, 100, 51, 48, 57, 84, 40, 66, 58])
	big(m, "vx_ww_bell", 104, 43, 0.3, 1.1)
	big(m, "vx_ww_pod", 96, 60, 0.0, 1.2)
	set_at(m, "vx_wd_tent_v2", 96, 65, Vector2(56, 34))
	fires(m, [92, 61])
	parts(m, [64, 47.5, 70, 52, 90, 51.5, 99, 45, 47, 53.5])
	crew(m, [94, 57, 99, 62, 90, 58])
	m.smoke = [at(78, 45) * T, at(56, 49) * T]
	m.wreck = {"p": at(66, 53) * T, "a": 0.0}
	m.crash = room(m, 72, 49, 48, 24)
	people(m, [68, 55], [56, 57, 82, 55, 96, 49, 70, 36, 54, 42])
	loot(m, [80, 38, 36, 44])
	m.place["focus"] = at(70, 51) * T

# --------------------------------------- the spill: a mile of cargo, and pods among it

static func spill_land(m: Dictionary):
	country(m, [9, 15, 26, 44, 88], 9.0, 0.16)
	least(m, 1)
	disc(98, 26, 17, 10, 2.0, flat(m, 3))
	disc(60, 52, 24, 13, 2.4, flat(m, 2))
	disc(30, 72, 24, 14, 2.4, flat(m, 1))
	down(m, 24, 78, 1)
	ridge(m)

static func spill_town(m: Dictionary, _site: Dictionary):
	band([112, 18, 98, 26, 84, 35, 72, 44, 60, 52, 46, 60, 34, 66], 2.6, surf(m, Gen.SURF_SCORCH), 2.2)
	way(m, [32, 74, 44, 68, 50, 58, 60, 56, 70, 50, 80, 44, 84, 36, 92, 31, 102, 32], 1.3)
	way(m, [70, 50, 84, 56, 96, 52, 104, 44, 102, 32], 1.2)
	way(m, [50, 58, 46, 48, 50, 38, 62, 32, 76, 30, 92, 31], 1.1)
	big(m, "vx_ww_haul_stern", 99, 25, -0.5, 1.45)
	boxes(m, [90, 27, 0.4, 86, 39, -0.7, 78, 36, 0.1, 76, 47, 1.2, 68, 42, -0.3, 66, 54, 0.5, 58, 47, 0.0, 55, 60, -0.6, 47, 54, 0.9, 42, 63, 0.2, 36, 69, -0.4, 90, 49, 0.6, 70, 60, -0.1, 58, 38, 0.8, 108, 36, -0.5, 80, 60, 0.3])
	bigs(m, ["vx_ww_pod"], [64, 37, 0.0, 96, 57, 0.0, 40, 47, 0.0], 1.2)
	big(m, "vx_ww_bell", 84, 28, 1.1, 1.1)
	stuff(m, [92, 38, 72, 38, 62, 50, 52, 50, 74, 55, 48, 65, 98, 36, 86, 53], ["vx_int_crates", "vx_ter_debris_0", "vx_ter_debris_2"])
	debris(m, [104, 28, 92, 22, 88, 32, 66, 46, 44, 57])
	set_at(m, "vx_wd_tent", 104, 58, Vector2(56, 34))
	fires(m, [101, 55])
	parts(m, [93, 29.5, 80, 40, 64, 57, 50, 62, 106, 30])
	crew(m, [99, 52.5, 92, 55, 103, 52])
	m.smoke = [at(100, 23) * T, at(77, 45) * T, at(48, 55) * T]
	m.wreck = {"p": at(95, 31.5) * T, "a": 0.0}
	m.crash = room(m, 74, 46, 60, 30)
	people(m, [82, 47], [92, 34, 68, 47, 56, 53, 96, 47, 58, 35])
	loot(m, [106, 33, 38, 50, 72, 32])
	m.place["focus"] = at(76, 46) * T
