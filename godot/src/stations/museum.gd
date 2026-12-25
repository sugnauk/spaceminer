extends RefCounted
## The museum at your home base: one great hall west of the common room, for
## what you have found, beaten, flown and been given. The scene
## (home_base.gd) builds it as a room, module "museum"; the models are
## art/voxel/pipeline/museum.py.
##
##   the stage     the leviathan's skeleton, SECTIONS parts put at one point
##   north wall    the ships you have flown, as models on steps; your Broadside cards
##   west side     the giant beasts (giants.gd's toy figures)
##   south side    raw ore on steps, cases with relics
##   by the door   the curator's desk

const Voxel := preload("res://src/art/voxel.gd")
const Keepsakes := preload("res://src/stations/keepsakes.gd")
const Parts := preload("res://src/art/ship_parts.gd")
const T := 24.0
const V := 1.5
const SECTIONS := 5
const AIR := {"day": [Color(0.92, 0.98, 1.08), 1.5], "night": [Color(0.55, 0.62, 0.85), 0.55], "old": [Color(1.0, 0.8, 0.58), 0.95]}      # the light between the lamps
const STEP_Y := [-9.0, -1.0, 7.0]        # museum.py: each step's middle (north) and height
const STEP_Z := [6.0, 12.0, 18.0]
const STAGE_AT := Vector2(17.0, 9.0)     # tiles from the room's corner
const STAGE_K := 1.25
const RING := Rect2i(8, 5, 18, 8)        # the brass line round the stage
const SHIPS_X := [6.0, 12.4]
const ORE_X := 9.6
## What is sold at one great station and nowhere else (keepsakes.gd), each on a stand.
const SPECIALS := [[Vector2(31.7, 7.2), "kepler"], [Vector2(31.7, 9.4), "concord_prime"], [Vector2(31.7, 11.6), "vharr_gate"], [Vector2(31.7, 13.8), "haven"],
	[Vector2(5.4, 4.7), "keth"], [Vector2(5.4, 6.9), "aurora"], [Vector2(5.4, 9.1), "silith"], [Vector2(5.4, 11.3), "ember"]]
const GIANTS_AT := [Vector2(1.9, 4.6), Vector2(1.9, 7.8), Vector2(1.9, 11.0), Vector2(1.9, 14.2), Vector2(5.3, 14.2)]
const CASES := [[Vector2(16.4, 15.0), ["vx_sf_relic_core", "vx_sf_relic_spire", "vx_hands_helm"]],
	[Vector2(20.4, 15.0), ["vx_sf_case_spawnglass", "vx_find_geode", "vx_keep_anvil"]],
	[Vector2(24.4, 15.0), ["vx_or_chime", "vx_or_bells", "vx_or_resonator"]],
	[Vector2(28.4, 15.0), ["vx_th_seed", "vx_th_pot", "vx_th_bloom3"]]]

var room                     # home_base.gd
var r: Dictionary
var look := "day"
var ships: Array = []        # hull indexes
var stage_p := Vector2.ZERO
var bones: Array = range(SECTIONS)       # the parts you have
var shown := 1.0                         # how much of the rest

func _init(base, r_: Dictionary):
	room = base
	r = r_
	look = str(base.g.home.st().get("museum_look", "day"))

func nm(piece: String) -> String:
	return "vx_mu_%s_%s" % [look, piece]

func at(x: float, y: float) -> Vector2:
	return room.at(r, x, y)

## The floor tile lx, ly tiles from the room's corner.
func tile(lx: int, ly: int) -> String:
	var e := RING.end - Vector2i.ONE
	var on_x := lx >= RING.position.x and lx <= e.x
	var on_y := ly >= RING.position.y and ly <= e.y
	var w := lx == RING.position.x
	var ea := lx == e.x
	var n := ly == RING.position.y
	var s := ly == e.y
	if on_x and on_y and (w or ea) and (n or s):
		return nm("inlay_" + ("s" if n else "n") + ("e" if w else "w"))
	if on_x and (n or s):
		return nm("inlay_h")
	if on_y and (w or ea):
		return nm("inlay_v")
	return nm(["floor", "floor", "floor_v2", "floor", "floor_v3"][posmod(lx * 7 + ly * 13, 5)])

func build():
	var g = room.g
	stage_p = at(STAGE_AT.x, STAGE_AT.y)
	for k in range(3):
		var j: Dictionary = room.vox.sprite(nm("stage_%d" % k))
		room.add_prop(nm("stage_%d" % k), stage_p + Vector2(float(j.get("mid", 0.0)) * V * STAGE_K, 0), 0, 0.0, Vector2.ZERO, 0.0, stage_p.y - 70.0, STAGE_K)
	room.solids.append(Rect2(stage_p - Vector2(176, 56), Vector2(352, 112)))
	for x in SHIPS_X:
		room.add_prop(nm("steps"), at(x, 1.0), 0, 0.0, Vector2(144, 40))
	room.add_prop(nm("steps"), at(ORE_X + 0.6, 15.0), 0, 0.0, Vector2(144, 40))
	room.add_prop(nm("frames"), at(18.8, 0.15), 0, 0.0, Vector2.ZERO, 16.0)
	room.add_prop(nm("frames"), at(24.2, 0.15), 0, 0.0, Vector2.ZERO, 16.0)
	for c in CASES:
		room.add_prop(nm("case"), at(c[0].x, c[0].y), 0, 0.0, Vector2(50, 26))
	room.add_prop(nm("bench"), at(18.8, 2.9), 0, 0.0, Vector2(50, 14))
	room.add_prop(nm("bench"), at(24.2, 2.9), 0, 0.0, Vector2(50, 14))
	room.add_prop(nm("desk"), at(30.2, 2.6), 0, 0.0, Vector2(74, 22))
	for q in [Vector2(7.6, 4.4), Vector2(27.4, 4.4), Vector2(7.2, 13.3), Vector2(27.4, 13.3)]:
		room.add_prop(nm("pillar"), at(q.x, q.y), 0, 0.0, Vector2(20, 14))
	for q in [Vector2(1.2, 0.9), Vector2(32.6, 16.4), Vector2(27.2, 0.7)]:
		room.add_prop("vx_at_plant", at(q.x, q.y), int(r.slot), 0.0, Vector2(14, 12))
	for q in SPECIALS:
		room.add_prop(nm("stand"), at(q[0].x, q[0].y), 0, 0.0, Vector2(28, 22))
		room.cosy.append([at(q[0].x, q[0].y), T * 1.3, Color(1.0, 0.9, 0.75), 0.9])
	for q in GIANTS_AT:
		room.solids.append(Rect2(at(q.x, q.y) - Vector2(28, 19), Vector2(56, 38)))
	# a globe between the benches, flags won in the wars, plants by the cases
	room.add_prop("vx_bh_globe", at(21.5, 2.9), int(r.slot), 0.0, Vector2(20, 16))
	for k in range(3):
		room.add_prop("vx_md_%s_banner" % ["concord", "rust", "vharr"][k], at(28.4 + 1.8 * k, 0.5), 0, 0.0, Vector2(12, 8))
	for x in [18.4, 22.4, 26.4]:
		room.add_prop("vx_at_plant", at(x, 14.8), int(r.slot), 0.0, Vector2(14, 12))
	room.add_prop("vx_at_rug", at(30.2, 4.3), room.FLOOR_SLOT, 0.0, Vector2.ZERO, 0.0, -9000.0 + at(30.2, 4.3).y)
	# people come to look
	var folk := func(x: float, y: float, face: float, job: String, do: String, s: int):
		room.npcs.append({"p": at(x, y), "model": "folk", "job": job, "do": do, "slot": s, "face": face, "t": float(s)})
	folk.call(30.2, 1.5, PI * 0.5, "clerk", "serve", 51)
	folk.call(13.4, 13.0, -PI * 0.5, "coat", "watch", 49)
	folk.call(14.6, 13.1, -PI * 0.5, "hoodie", "watch", 50)
	folk.call(21.4, 12.9, -PI * 0.5, "kaftan", "browse", 52)
	folk.call(12.8, 3.6, -PI * 0.5, "bomber", "browse", 53)
	folk.call(24.8, 16.4, -PI * 0.5, "blazer", "browse", 54)
	folk.call(3.9, 9.6, PI, "flannel", "watch", 55)
	folk.call(8.4, 16.8, -PI * 0.5, "engineer", "browse", 48)
	# light: a pool on everything shown
	var warm: Color = Color(1.0, 0.86, 0.66) if look != "day" else Color(1.0, 0.95, 0.86)
	for x in [-3.6, 0.0, 3.6]:
		room.cosy.append([at(STAGE_AT.x + x, STAGE_AT.y), T * 3.4, warm, 0.35 if look != "night" else 0.8])
	for x in SHIPS_X + [18.8, 24.2]:
		room.cosy.append([at(x, 1.4), T * 2.8, warm, 1.0])
	for c in CASES:
		room.cosy.append([at(c[0].x, c[0].y), T * 1.9, warm, 1.0])
	room.cosy.append([at(ORE_X + 0.6, 15.0), T * 3.0, warm, 1.0])
	for q in GIANTS_AT:
		room.cosy.append([at(q.x, q.y), T * 1.8, warm, 0.9])
	room.cosy.append([at(30.2, 2.8), T * 2.2, Color(1.0, 0.75, 0.45), 1.0])

## A thing standing on step k of the steps at p, u voxels east of the middle.
func _on_step(p: Vector2, k: int, u: float) -> Array:
	return [p + Vector2(u, -STEP_Y[k]) * V, STEP_Z[k] * V, p.y + 0.5 - 0.1 * k]

func draw(v):
	var g = room.g
	var t: float = room.t
	# the beast on its stage
	if room.visible_at(stage_p, 260.0, 90.0):
		for i in range(SECTIONS):
			var j = v.sprite("vx_mu_bone_%d" % i)
			var tint := Color(0, 0, 0, 1) if bones.has(i) else v.energy(Color(0.35, 0.85, 1.0).darkened(0.12 + 0.08 * sin(t * 1.6))) as Color
			v.put("vx_mu_bone_%d" % i, stage_p + Vector2(float(j.get("mid", 0.0)) * V * STAGE_K, 0), 0.0, STAGE_K, tint, 5.0 * V * STAGE_K, stage_p.y + 30.0)
		v.add_light(stage_p + Vector2(-90, 60), 90.0, 220.0, Color(1.0, 0.94, 0.86), 0.28)
		v.add_light(stage_p + Vector2(90, 60), 90.0, 220.0, Color(1.0, 0.94, 0.86), 0.28)
	# the ships you have flown, as models
	for n in range(mini(ships.size(), 30)):
		var a := _on_step(at(SHIPS_X[n / 15], 1.0), (n % 15) / 5, -38.0 + 19.0 * (n % 5))
		if not room.visible_at(a[0], 40.0, 30.0):
			continue
		var key := "vx_ship_" + str(g.db.hull(int(ships[n])).key)
		var s = v.sprite(key)
		if s == null:
			continue
		var d := Voxel.dims(s)
		Parts.put_hull(v, key, a[0], -0.42, minf(17.0 / d.x, 13.0 / d.y), Color(0, 0, 0, 1), a[1] + 2.0, a[2], Parts.state())
	# raw ore, a specimen of each
	for n in range(roundi(27 * shown)):
		var a := _on_step(at(ORE_X + 0.6, 15.0), n / 9, -42.0 + 10.5 * (n % 9))
		if room.visible_at(a[0], 40.0, 30.0):
			v.put("vx_mu_ore_%d" % n, a[0], 0.0, 1.0, Color(0, 0, 0, 1), a[1], a[2])
	for c in CASES:
		var p := at(c[0].x, c[0].y)
		if not room.visible_at(p, 60.0, 30.0):
			continue
		for i in range(c[1].size()):
			if (i * 4 + 1) / 12.0 > shown:
				continue
			var s = v.sprite(c[1][i])
			if s == null:
				continue
			var d := Voxel.dims(s)
			var top: float = float(s.get("depth", 16)) * float(s.get("fine", 1.0))
			var k := minf(minf(9.0 / maxf(d.x, d.y), 11.0 / top), 1.0)
			v.put(c[1][i], p + Vector2((i - 1) * 10.0 * V, 0), 0.0, k, Color(0, 0, 0.05, 1), 10.5 * V, p.y + 0.3)
		v.add_light(p + Vector2(0, 14), 34.0, 70.0, Color(1.0, 0.92, 0.8), 0.8)
	for q in SPECIALS:
		var p := at(q[0].x, q[0].y)
		if room.visible_at(p, 50.0, 40.0) and SPECIALS.find(q) < 8.0 * shown:
			v.put(Keepsakes.MODEL + q[1], p, 0.0, 1.0, Color(0, 0, 0, 1), 9.0 * V, p.y + 0.3)
			Keepsakes.put_part(v, Keepsakes.MODEL + q[1], p, 0.0, 1.0, Color(0, 0, 0, 1), 9.0 * V, p.y + 0.3, t)
	var kinds: Array = g.giants.KINDS.keys()
	for n in range(roundi(mini(kinds.size(), GIANTS_AT.size()) * shown)):
		var p := at(GIANTS_AT[n].x, GIANTS_AT[n].y)
		if room.visible_at(p, 90.0, 90.0):
			g.giants.draw_figure(v, p, 0.0, str(kinds[n]), p.y, false, n == 0, t)
