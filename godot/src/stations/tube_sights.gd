extends RefCounted
## What you pass on the tube (tube_deck.gd), one thing to remember each stretch
## by: open space with ships at their moorings, the listening array, a warship
## half built in its slip, gardens under glass, and the tower's foot beside the
## reactor. Where they are is in the plan (tube_plans.gd "sights").

const Voxel := preload("res://src/art/voxel.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const POSTS := [["vx_city_sign_v", Color(1.0, 0.3, 0.75)], ["vx_city_neonpost", Color(0.25, 0.85, 1.0)], ["vx_city_glowtree", Color(0.6, 0.45, 1.0)], ["vx_city_sign_v", Color(0.35, 1.0, 0.75)]]

var room
var T := 24.0
var moored: Array = []          # [model, p, angle, scale, bob]
var slips: Array = []           # [model, p, scale, how much of its height is built, angle]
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
			var post: Array = (room.yards.posts if room.yards != null else POSTS)[k]
			room.add_prop(post[0], q[0], room.ZONE_SLOT + k, 0.0, Vector2.ZERO, 0.0)
			room.glow(q[0], 130.0, Color(post[1], 0.34))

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
	var every := 1.8 * T
	for i in range(int(r.size.x / every)):
		var p := Vector2(r.position.x + (i + 0.5) * every, y + 12.0)
		room.add_prop("vx_md_rust_banner" if i % 4 == 3 else "vx_int_banner", p, room.ZONE_SLOT + (i * 5 + i / 6) % 6, 0.0, Vector2.ZERO, 40.0 if i % 2 else 22.0)
		if i % 6 == 5:
			room.add_prop("vx_md_rust_shells" if i % 12 == 5 else "vx_ob_anchor_%d" % (i / 12 % 2), p + Vector2(every * 0.5, 34.0), room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
		if i % 4 == 1:
			room.lamp(p + Vector2(0, 16.0))
	# those who come to see their own, and what they leave under it
	var front := r.end.y - 30.0
	for i in range(int(r.size.x / (12.0 * T))):
		var c := Vector2(r.position.x + (i + 0.5) * 12.0 * T, front)
		room.add_prop(["vx_ob_kiln_1", "vx_md_rust_table", "vx_md_rust_stall_1", "vx_fl_snowpine"][i % 4], c + Vector2(0, -26), room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
		if i % 4 == 0:
			room.add_prop("vx_ob_kiln_1_top", c + Vector2(0, -26), room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
		room.glow(c, 130.0, Color(1.0, 0.55, 0.2, 0.16))
		room.add_prop(["vx_ob_barrels_0", "vx_city_bench", "vx_ob_cordwood_0"][i % 3], c + Vector2(86, -8), room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
		room.add_prop(["vx_ob_chainheap_0", "vx_ob_ropecoil_0", "vx_ob_boxstack_1"][i % 3], c + Vector2(-92, -16), room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
		room.yards._who("dockhand", c + Vector2(40, -44), -PI * 0.5, "watch", i * 7)
		room.yards._who("town", c + Vector2(62, -40), -PI * 0.5, "talk", i * 7 + 1)
		room.yards._who("engineer", c + Vector2(-40, 2), 0.0, "", i * 7 + 2)
		room.yards.folk[-1]["to"] = c + Vector2(-40 + 6.0 * T, 2)

## What the Swarm grows: broods, vats of what it eats, warships between ribs.
## Clutches as they were laid, no two rows alike, and those who see to them.
func _hatchery(r: Rect2, n: int):
	var M = room.marks
	M._grime(r, "vx_int_floor_walk", "vx_int_floor_walk")
	for j in range(int(r.size.y / (4.0 * T))):
		for i in range(int(r.size.x / (4.9 * T))):
			var h := Vary.cell_hash(i, j, 50 + n)
			var p := r.position + Vector2((i + 0.5) * 4.9 + (j % 2) * 0.9 + (h % 13 - 6) * 0.12, (j + 0.62) * 4.0 + (h / 13 % 11 - 5) * 0.11) * T
			if h % 6 == 0:                  # room to work, by what they are fed from
				room.add_prop(["vx_vh_pool_0", "vx_hh_pantry", "vx_hh_feeder", "vx_hh_growth"][h / 6 % 4], p, room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
				room.yards._who("tender", p + Vector2(40, 16), PI, "work", h)
				room.glow(p, 90.0, Color(1.0, 0.62, 0.25, 0.3))
				room.lamp(p + Vector2(0, 30))
				continue
			room.add_prop("vx_vh_pod" if h % 9 == 1 else "vx_sm_eggs" + ("_v2" if h % 2 else ""), p, room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
			M.stirs.append([p, 60.0 + h % 24, Color(1.0, 0.12, 0.22, 0.32), i * 1.7 + j * 2.3])
			if h % 3 == 0:
				room.lamp(p + Vector2(0, 30))
		if j % 2:
			var y := r.position.y + (j + 1.12) * 4.0 * T
			room.yards._who("worker", Vector2(r.position.x + 30.0, y), 0.0, "", n * 31 + j)
			room.yards.folk[-1]["to"] = Vector2(r.end.x - 30.0, y)

## Vats of what they eat, close together, and a line of carriers to and from them.
func _vats(r: Rect2, n: int):
	var M = room.marks
	M._grime(r, "vx_int_floor_walk", "vx_int_floor_walk")
	var k := n
	for q in [Vector2(0.17, 0.3), Vector2(0.5, 0.25), Vector2(0.83, 0.31), Vector2(0.33, 0.72), Vector2(0.68, 0.74)]:
		k += 1
		var p: Vector2 = r.position + q * r.size
		var green := k % 3 == 0
		for e in [["_l", -30.75, 0.0], ["_r", 31.5, 0.1]]:
			room.add_prop("vx_sm_vat" + ("_v2" if green else "") + str(e[0]), p + Vector2(e[1], 0), room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0, p.y + float(e[2]))
		M.stirs.append([p, 140.0, Color(0.25, 1.0, 0.5, 0.26) if green else Color(1.0, 0.12, 0.22, 0.3), k * 1.3])
		room.lamp(p + Vector2(0, 74))
		room.glow(p + Vector2(0, 70), 110.0, Color(1.0, 0.62, 0.25, 0.26))
		room.add_prop(["vx_hh_feeder", "vx_hh_pantry", "vx_hh_trough"][k % 3], p + Vector2(84, 58), room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
		room.add_prop(["vx_vh_pod", "vx_hh_frond", "vx_fl_shroom"][k % 3], p + Vector2(-86, 44), room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
		room.yards._who("tender", p + Vector2(20, 78), -PI * 0.5, "work", k)
	for i in range(3):
		var y: float = r.position.y + r.size.y * [0.5, 0.54, 0.95][i]
		room.yards._who("worker", Vector2(r.position.x + 24.0 + i * 60.0, y), 0.0, "", n * 17 + i * 2)
		room.yards.folk[-1]["to"] = Vector2(r.end.x - 24.0, y)

## A warship growing between ribs, fed from pools along its sides.
func _cradle(r: Rect2, n: int):
	var M = room.marks
	M.z0 = 0.0
	var pit := r.grow(-1.5 * T)
	M._sink(pit, "vx_int_floor_walk", "vx_int_floor_walk")
	var c := pit.get_center()
	slips.append(["vx_vharr_" + ("capital" if n % 2 else "battleship"), c, minf(1.6, pit.size.y * 0.9 / 372.0), 1.0, -PI * 0.5])
	for i in range(3):
		var p := c + Vector2(0, pit.size.y * (i - 1) * 0.3)
		room.lamp(p)
		M.stirs.append([p, 150.0, Color(1.0, 0.12, 0.22, 0.32), i * 2.0 + n])
	for i in range(8):
		var h := Vary.cell_hash(i, n, 61)
		var p := Vector2(c.x + (-1.0 if i % 2 else 1.0) * pit.size.x * (0.35 + (h % 5) * 0.012), pit.position.y + (i / 2 + 0.95) * pit.size.y / 4.2)
		room.add_prop(["vx_vh_pool_0", "vx_sm_eggs", "vx_vh_pool_1", "vx_vh_pod", "vx_sm_eggs_v2"][h % 5], p, room.HALL_SLOT, 0.0, Vector2.ZERO, -M.PIT)
	for s in [-1.0, 1.0]:
		for k in range(4):
			var p := Vector2(pit.get_center().x + s * (pit.size.x * 0.5 - 30.0), pit.position.y + (k + 0.6) * pit.size.y / 4.2)
			var ang := 0.0 if s < 0.0 else PI
			room.add_prop("vx_sm_clamp", p, room.HALL_SLOT, ang, Vector2.ZERO, -M.PIT)
			room.add_prop("vx_sm_clamp_top", p, room.HALL_SLOT, ang, Vector2.ZERO, -M.PIT + 51.0 * M.V, p.y + 0.1)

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
	if maker() == "rust":
		_clan_slip(pit, n)
		return
	var nm := "vx_concord_%s" % ("capital" if n % 2 else "battleship")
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

## The clans build theirs side by side, some nearly done and some just begun,
## with what goes into them stacked in between.
func _clan_slip(pit: Rect2, n: int):
	var M = room.marks
	var c := pit.get_center()
	var list := [["capital", -0.19, -0.23, 1.35, 0.8], ["frigate", 0.31, -0.25, 1.25, 1.0], ["destroyer", -0.29, 0.26, 1.2, 0.5], ["cruiser", 0.2, 0.25, 1.35, 0.65]]
	if pit.size.y > 690.0:
		list = [["battleship", -0.12, -0.31, 1.5, 0.75], ["cruiser", 0.14, 0.02, 1.45, 1.0], ["corvette", -0.37, 0.02, 1.1, 0.6], ["hauler", -0.23, 0.32, 1.25, 0.5], ["frigate", 0.27, 0.33, 1.25, 0.8]]
	for q in list:
		slips.append(["vx_rust_" + str(q[0]), c + Vector2(q[1], q[2]) * pit.size, q[3], q[4]])
	for i in range(int(pit.size.x / 88.0)):
		var h := Vary.cell_hash(i, n, 63)
		for y in ([0.0] if pit.size.y < 690.0 else [-0.15, 0.18]):
			if (h + int(y * 100.0)) % 4:
				room.add_prop(["vx_ob_boxstack_1", "vx_ob_barrels_0", "vx_ob_chainheap_0", "vx_ob_cordwood_0", "vx_ob_coalsacks", "vx_ob_anchor_0"][(h + int(y * 40.0) + 20) % 6], Vector2(pit.position.x + (i + 0.5) * 88.0, c.y + y * pit.size.y + h % 14), room.HALL_SLOT, 0.0, Vector2.ZERO, -M.PIT)
	for x in [-0.34, 0.0, 0.34]:
		M.staging(room, c + Vector2(pit.size.x * x, -pit.size.y * 0.5 + 18.0), 0.0, -M.PIT)
		room.lamp(c + Vector2(pit.size.x * x, 0))
		sparks.append([c + Vector2(pit.size.x * (x + 0.08), pit.size.y * 0.16), 58.0, x * 7.0 + n])
		room.glow(c + Vector2(pit.size.x * x, 0), 200.0, Color(1.0, 0.7, 0.35, 0.2))
	M._crane(pit, false, c.x + pit.size.x * (0.2 if n % 2 else -0.22))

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
	if room.kit == "clan":
		_stokers(r)
	room.glow(c, 330.0, Color(0.35, 0.8, 1.0, 0.5))

## The clans feed theirs by hand: coal and drums round it, and a watch at work.
func _stokers(r: Rect2):
	var c := r.get_center()
	for i in range(10):
		var h := Vary.cell_hash(i, 3, 62)
		var p := c + Vector2.from_angle(i * TAU / 10.0 + 0.3) * Vector2(r.size.x * 0.43, r.size.y * 0.42)
		if coils.any(func(q): return q.distance_to(p) < 78.0):
			continue
		room.add_prop(["vx_ob_coalsacks", "vx_ob_barrels_0", "vx_md_rust_shells", "vx_ob_chainheap_0", "vx_ob_barrow_0"][i % 5], p, room.HALL_SLOT, 0.0, Vector2.ZERO, 0.0)
		room.lamp(p + Vector2(0, 26))
		room.glow(p, 90.0, Color(1.0, 0.6, 0.25, 0.3))
		room.yards._who("engineer" if h % 2 else "dockhand", p + Vector2(38, 10), (c - p).angle(), "work" if h % 3 else "talk", h)
	for s in [-1.0, 1.0]:
		room.yards._who("dockhand", c + Vector2(-r.size.x * 0.4, s * 120.0 + 20.0), 0.0, "", int(s) + 9)
		room.yards.folk[-1]["to"] = c + Vector2(r.size.x * 0.4, s * 120.0 + 20.0)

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
			v.put(s[0], s[1], s[4] if s.size() > 4 else 0.0, s[2], Voxel.cut(v.engines(Color(0, 0, 0, 1), v.ENGINES_OFF), s[3]), -room.marks.PIT + 14.0, (s[1] as Vector2).y)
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
