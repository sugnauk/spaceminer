extends RefCounted
## What you pass on the tube (tube_deck.gd), one thing to remember each stretch
## by: open space with ships at their moorings, the listening array, a warship
## half built in its slip, gardens under glass, and the tower's foot beside the
## reactor. Where they are is in the plan (tube_plans.gd "sights").

const Voxel := preload("res://src/art/voxel.gd")

var room
var T := 24.0
var moored: Array = []          # [model, p, angle, scale, bob]
var slips: Array = []           # [model, p, scale, how much of its height is built]
var sparks: Array = []          # where they weld: [p, z, phase]
var coils: Array = []           # the pylons round the reactor
var rings: Array = []           # the reactor's coils: [p, phase]

func _init(r):
	room = r
	T = r.T

func build():
	var n := 0
	for s in room.plan.sights:
		n += 1
		call("_" + str(s[0]), Rect2(room.at(0, s[1], s[2]), Vector2(s[3], s[4]) * T), n)
	_glass()
	_neon()

## Along the open stretch: panes on the side of the stars.
func _glass():
	var n := int(room.loop / 54.0)
	for k in range(n * 2):
		var i := k / 2
		var side := -1.0 if k % 2 == 0 else 1.0
		var q: Array = room.along(i * room.loop / n, side * 84.0)
		var c: Vector2 = (q[0] as Vector2) / T
		var beyond: Vector2 = room.along(i * room.loop / n, side * (84.0 + 3.0 * T))[0] / T
		# on the inside only where the line leaves the hull
		if not (room.ch(int(beyond.x), int(beyond.y)) in (["h", " "] if side < 0.0 else [" "])) or room.area_of(c) >= 0:
			continue
		room.add_prop("vx_sm_pane", q[0], room.HALL_SLOT, float(q[1]), Vector2.ZERO, 0.0)

## Signs and boards in the light of the city, where it is built up.
func _neon():
	var every := 9.0 * T
	for i in range(int(room.loop / every)):
		var s := i * every + 60.0
		if range(room.areas.size()).any(func(k): return absf(wrapf(s - room.stop_at(k), -room.loop * 0.5, room.loop * 0.5)) < 320.0):
			continue
		for side in [-1.0, 1.0]:
			var q: Array = room.along(s + side * 50.0, side * 90.0)
			var c: Vector2 = room.along(s, side * 5.6 * T)[0] / T
			if not (room.ch(int(c.x), int(c.y)) in ["B", ":"]):
				continue
			var k := (i + (1 if side > 0.0 else 0)) % 4
			var col: Color = [Color(1.0, 0.3, 0.75), Color(0.25, 0.85, 1.0), Color(0.6, 0.45, 1.0), Color(0.35, 1.0, 0.75)][k]
			room.add_prop(["vx_city_sign_v", "vx_city_neonpost", "vx_city_glowtree", "vx_city_sign_v"][k], q[0], room.ZONE_SLOT + k, 0.0, Vector2.ZERO, 0.0)
			room.glow(q[0], 130.0, Color(col, 0.34))

# ----------------------------------------------------------------- sights

## Whose hulls and engines these are.
func maker() -> String:
	return "rust" if room.kit == "clan" else "concord"

## Ships riding at their moorings outside the glass.
func _berths(r: Rect2, _n: int):
	var list := [["vx_ship_packhorse", 0.16, 0.12], ["vx_ship_seeker", 0.38, -0.08], ["vx_ship_monarch", 0.62, 0.1], ["vx_ship_nomad", 0.86, -0.1]]
	for q in list:
		moored.append([q[0], r.position + Vector2(r.size.x * 0.45, r.size.y * float(q[1])), float(q[2]), 1.25, float(q[1]) * 9.0])

## The Banner Wall: a long wall of old hull plate, a standard of every clan on it.
func _banners(r: Rect2, _n: int):
	_floor(r, "vx_sd_floor_works")
	var y := r.position.y + r.size.y * 0.42
	var w := 0
	for i in range(int(r.size.x / T)):
		var p := Vector2(r.position.x + (i + 0.5) * T, y)
		for k in range(3):
			room.add_static("vx_int_wall_back", p, room.HALL_SLOT, 0.0, k * 46.0, p.y - 4.0 + k * 0.1)
	var every := 3.6 * T
	for i in range(int(r.size.x / every)):
		var p := Vector2(r.position.x + (i + 0.5) * every, y + 12.0)
		w += 1
		room.add_prop("vx_md_rust_banner", p, room.ZONE_SLOT + (w * 5) % 6, 0.0, Vector2.ZERO, 26.0 if w % 2 else 40.0)
		if w % 3 == 0:
			var f := p + Vector2(every * 0.5, 34.0)
			room.add_prop("vx_md_rust_shells" if w % 2 else "vx_ob_anchor_%d" % (w / 3 % 2), f, room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
		room.lamp(p + Vector2(0, 46.0))
		room.glow(p + Vector2(0, 30.0), 120.0, Color(1.0, 0.6, 0.25, 0.22))

## What the Swarm grows: broods, vats of what it eats, warships between ribs.
func _hatchery(r: Rect2, n: int):
	room.marks.build("hatchery", r, n, 0.0)

func _vats(r: Rect2, n: int):
	room.marks.build("vats", r, n, 0.0)

func _cradle(r: Rect2, n: int):
	room.marks.build("cradle", r, n, 0.0)

func _dish(r: Rect2, n: int):
	room.marks.build("dish", r, n, 0.0)

## Old hulls cut up for what is in them.
func _breakers(r: Rect2, n: int):
	room.marks.build("breakers", r, n, 0.0)

func _drydock(r: Rect2, n: int):
	room.marks.build("drydock", r, n, 0.0)

func _garden(r: Rect2, n: int):
	room.marks.build("garden", r, n, 0.0)
	for q in [Vector2(0.2, 0.2), Vector2(0.8, 0.45), Vector2(0.3, 0.8)]:
		room.glow(r.position + r.size * q, 130.0, Color(0.45, 1.0, 0.6, 0.2))

## A slip: a floor far below the track, a hull on its blocks with half its
## height still to come, staging along it, cranes over it and welders at work.
func _slip(r: Rect2, n: int):
	var M = room.marks
	M.z0 = 0.0
	var pit := r.grow(-1.0 * T)
	M._sink(pit)
	var c := pit.get_center()
	var nm := "vx_%s_%s" % [maker(), "capital" if n % 2 else "battleship"]
	var s = room.vox.sprite(nm)
	if s != null:
		var d: Vector2 = room.Voxel.dims(s) * 1.5
		slips.append([nm, c, minf(pit.size.x * 0.9 / d.x, pit.size.y * 0.86 / d.y), 0.5 if n % 2 else 0.72])
	for k in [-3.0, -1.0, 1.0, 3.0]:
		room.add_prop("vx_sm_block", c + Vector2(k * 4.0 * T, 0), room.HALL_SLOT, 0.0, Vector2.ZERO, -M.PIT, c.y - 200.0)
	for x in [-0.34, 0.0, 0.34]:
		M.staging(room, c + Vector2(pit.size.x * x, -pit.size.y * 0.5 + 18.0), 0.0, -M.PIT)
		room.lamp(c + Vector2(pit.size.x * x, 0))
		sparks.append([c + Vector2(pit.size.x * (x + 0.08), pit.size.y * 0.16), 58.0, x * 7.0 + n])
	M._crane(pit, false, c.x + pit.size.x * (0.2 if n % 2 else -0.22))
	room.glow(c, 220.0, Color(1.0, 0.75, 0.4, 0.2))

## The tower's foot seen from below, lit up its height.
func _tower(r: Rect2, _n: int):
	var c := r.get_center()
	_floor(r, "vx_int_floor_walk")
	room.add_big(room.tower_models() if room.kit == "clan" else ["vx_sm_core_l", "vx_sm_core_m", "vx_sm_core_r"], c, 0.0, 0.0, 176.0, 176.0, c.y + 150.0)
	room.glow(c + Vector2(0, 150), 200.0, Color(1.0, 0.85, 0.6, 0.35))
	room.lamp(c + Vector2(0, 170))

## Four coils round a burning core.
func _reactor(r: Rect2, _n: int):
	var c := r.get_center()
	_floor(r, "vx_sd_floor_works")
	for q in [Vector2(-0.3, -0.24), Vector2(0.3, -0.24), Vector2(-0.3, 0.3), Vector2(0.3, 0.3)]:
		var p: Vector2 = c + q * r.size
		coils.append(p)
		room.glow(p, 150.0, Color(0.3, 0.8, 1.0, 0.4))
		room.lamp(p + Vector2(0, 70))
	rings.append([c, 0.0])
	room.glow(c, 330.0, Color(0.35, 0.8, 1.0, 0.5))

func _floor(r: Rect2, nm: String):
	for y in range(int(r.size.y / T)):
		for x in range(int(r.size.x / T)):
			var p := r.position + Vector2(x + 0.5, y + 0.5) * T
			room.add_static(nm, p, room.HALL_SLOT, 0.0, 0.0, -9000.0 + p.y)

# ----------------------------------------------------------------- moving

func draw(v):
	for m in moored:
		var p: Vector2 = (m[1] as Vector2) + Vector2(0, sin(room.t * 0.5 + float(m[4])) * 3.0)
		if room.visible_at(p, 420.0):
			v.put(m[0], p, m[2], m[3], v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF), -20.0, p.y - 200.0)
			v.add_light(p + Vector2(60, 40), 60.0, 260.0, Color(0.8, 0.9, 1.0), 0.8)
	for s in slips:
		if room.visible_at(s[1], 520.0):
			v.put(s[0], s[1], 0.0, s[2], Voxel.cut(v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF), s[3]), -room.marks.PIT + 14.0, (s[1] as Vector2).y)
	for p: Vector2 in coils:
		if room.visible_at(p, 160.0, 60.0):
			v.put("vx_war_pylon_" + maker(), p, 0.0, 2.2, Color(0, 0, 0, 1), 0.0, p.y + 40.0)
	for s in sparks:
		if room.visible_at(s[0], 60.0, 60.0) and fmod(room.t * 0.6 + float(s[2]), 3.0) < 1.8 and fmod(room.t * 11.0 + float(s[2]), 1.0) < 0.6:
			var p: Vector2 = s[0]
			v.put("vx_fx_spark", p, room.t * 9.0, 0.9, Color(0, 0, 0, 1), s[1], p.y + 200.0)
			v.add_light(p, float(s[1]) + 20.0, 150.0, Color(0.7, 0.88, 1.0), randf_range(0.8, 2.2))
	for q in rings:
		var p: Vector2 = q[0]
		if not room.visible_at(p, 260.0, 60.0):
			continue
		v.put("vx_md_%s_core_base" % maker(), p, 0.0, 2.6, Color(0, 0, 0, 1), 0.0, p.y + 38.0)
		for i in range(3):
			var k := fmod(room.t * 0.35 + i / 3.0, 1.0)
			v.put("vx_md_%s_core" % maker(), p, room.t * (0.6 + i * 0.3), 2.6 - k * 0.8, Color(0, 0, 0, 1), 110.0 + k * 90.0, p.y + 40.0 + i)
		v.add_light(p, 90.0, 420.0, Color(0.45, 0.85, 1.0), 2.0 + 0.5 * sin(room.t * 3.0))
