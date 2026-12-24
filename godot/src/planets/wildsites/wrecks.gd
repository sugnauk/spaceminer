extends "res://src/planets/wildsites/kit.gd"
## Crash sites. The hull lies in the ground: marks take `z` to bury it.

## A piece of a big hull, `deep` world units of it under the ground.
static func hulk(m: Dictionary, model: String, x: float, y: float, ang: float, sc: float, deep: float, solid: Vector2):
	var p := at(x, y) * T
	var a := PI - ang if flip else ang
	m.marks.append({"model": model, "p": p, "a": a, "sc": sc, "z": -deep})
	var dir := Vector2.from_angle(a)
	var n := maxi(1, roundi(solid.x / solid.y))
	for i in range(n):
		m.solids.append(Rect2(p + dir * solid.x * ((i + 0.5) / n - 0.5), Vector2.ZERO).grow(solid.y * 0.46))
	m.bare.append(Rect2i(Gen.tile_of(p - solid * 0.5), Vector2i(solid / T)).grow(2))

## A stretch of a warship's back, `n` plates long, along `ang` from x, y; its
## engines on the last one.
static func warship(m: Dictionary, x: float, y: float, ang: float, n: int, engines := false):
	var a := PI - ang if flip else ang
	var dir := Vector2.from_angle(a)
	var c := at(x, y) * T
	for i in range(n):
		var p := c + dir * 62.0 * i
		m.marks.append({"model": "vx_dw_roof_%d" % [0, 3, 1, 2][(i + n) % 4], "p": p, "a": a, "sc": 1.0, "order": 60.0})
		for s in [-1.0, -0.33, 0.33, 1.0]:
			m.solids.append(Rect2(p + dir.orthogonal() * 86.0 * s, Vector2.ZERO).grow(32.0))
		m.bare.append(Rect2i(Gen.tile_of(p) - Vector2i(6, 6), Vector2i(13, 13)))
	if engines:
		for s in [-1.0, 0.0, 1.0]:
			var p: Vector2 = c + dir * (62.0 * n + 18.0) + dir.orthogonal() * 72.0 * s
			m.marks.append({"model": "vx_dw_engine", "p": p, "a": a + PI, "sc": 1.0, "order": 40.0})
			m.solids.append(Rect2(p, Vector2.ZERO).grow(34.0))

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

# --------------------------------- the ledges: she broke up coming down the steps

static func ledge_land(m: Dictionary):
	country(m, [10, 25, 40, 58, 76], 7.0, 0.10)
	disc(94, 20, 15, 7, 1.4, flat(m, 4))
	disc(72, 35, 15, 8, 1.4, flat(m, 3))
	disc(46, 53, 18, 9, 1.4, flat(m, 2))
	down(m, 94, 80, 1)
	ridge(m)

static func ledge_town(m: Dictionary, _site: Dictionary):
	band([112, 11, 104, 15, 96, 19, 86, 25, 74, 33, 64, 41, 54, 48, 42, 55, 32, 60], 3.6, surf(m, Gen.SURF_SCORCH), 1.6)
	hulk(m, "vx_concord_capital_brk_0", 95, 20, 2.55 + PI, 2.3, 0.0, Vector2(250, 150))
	hulk(m, "vx_concord_capital_brk_1", 71, 35, 2.35 + PI, 2.3, 0.0, Vector2(240, 130))
	hulk(m, "vx_concord_capital_brk_2", 47, 52, 2.7, 2.3, 0.0, Vector2(230, 90))
	way(m, [87, 76, 78, 70, 68, 64, 58, 60, 52, 62], 1.2)
	way(m, [68, 64, 78, 56, 84, 46, 82, 38], 1.1)
	way(m, [84, 44, 96, 36, 106, 30, 106, 22], 1.1)
	debris(m, [106, 26, 85, 30, 83, 21, 60, 38, 59, 44, 81, 42, 34, 49, 34, 61, 56, 58, 28, 56, 90, 14, 66, 28])
	some(m, ["vx_wd_frame", "vx_wd_frame_v2"], [58, 46, 85, 33], Vector2(76, 20))
	set_at(m, "vx_wd_fin", 108, 14, Vector2(50, 20))
	parts(m, [101, 26.5, 78, 41.5, 64, 40.5, 53, 58.5, 38, 60])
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
	warship(m, 40, 45, PI - 0.08, 4, true)
	warship(m, 62, 42, 0.16, 3)
	mark(m, "vx_dw_bow", fx(86), 45, Vector2(110, 170), 1.0, {"a": PI + 0.3 if not flip else -0.3})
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
