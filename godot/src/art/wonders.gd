extends RefCounted
## Wonders: what there is to find in a place besides its shops. One great
## piece a place has and no other does, and small ones tucked away. They sell
## nothing and say nothing. Models: art/voxel/pipeline/wonders.py (vx_wo_*).
## planets/city_wonders.gd and stations/deck_wonders.gd say where they stand;
## the scene draws them each frame with draw().
##
## A wonder is {kind, p (its middle on the floor)}, and what a kind needs besides.

const V := 1.5                   # a voxel, world units
const NONE := Color(0, 0, 0, 1)
## kind -> the ground it takes (world units), what of it you can't walk
## through (rects from its middle), how far it reaches round p on the screen
## (half its width, up, down) and where steam rises from it.
const KINDS := {
	"moon": {"room": Vector2(264, 160), "solid": [Rect2(-124, -64, 248, 128)], "reach": Vector3(190, 260, 130)},
	"orrery": {"room": Vector2(264, 264), "solid": [Rect2(-112, -52, 224, 104), Rect2(-78, -92, 156, 184), Rect2(-50, -112, 100, 224)], "reach": Vector3(130, 260, 120)},
	"spring": {"room": Vector2(312, 240), "solid": [Rect2(-112, -108, 224, 176)], "reach": Vector3(160, 200, 110),
		"steam": [Vector2(-70, -20), Vector2(-6, -44), Vector2(10, 14), Vector2(74, -24), Vector2(-24, 44)]},
	"boats": {"room": Vector2(0, 0), "solid": [], "reach": Vector3(1000, 60, 60)},
	"chess": {"room": Vector2(96, 60), "solid": [Rect2(-40, -10, 80, 22)], "reach": Vector3(60, 70, 30)},
	"snowbots": {"room": Vector2(90, 48), "solid": [Rect2(-36, -8, 72, 18)], "reach": Vector3(60, 80, 30)}}

static func seen(a: Dictionary, view: Rect2) -> bool:
	var r: Vector3 = KINDS[a.kind].reach
	return view.grow_individual(r.x, r.z, r.x, r.y).has_point(a.p) or a.kind == "boats"

## What of it stands in your way, in the world.
static func solids(a: Dictionary) -> Array:
	return (KINDS[a.kind].solid as Array).map(func(r): return Rect2((r as Rect2).position + (a.p as Vector2), (r as Rect2).size))

static func draw(v, a: Dictionary, lift: float, t: float, tint := NONE):
	match str(a.kind):
		"moon": _moon(v, a.p, lift, t)
		"orrery": _orrery(v, a.p, lift, t, tint)
		"spring": _spring(v, a.p, lift, t)
		"boats": _boats(v, a, lift, t)
		"chess": _chess(v, a, lift, t, tint)
		"snowbots": _snowbots(v, a.p, lift)

## The last tree of the moon, on its island: petals blow off it over the
## water, moths go round its lanterns, koi swim round its foot, and the one
## who planted it sits there in stone.
static func _moon(v, p: Vector2, lift: float, t: float):
	var o := p.y
	v.put("vx_wo_moon_base", p, 0.0, 1.0, NONE, lift, o - 50.0)
	v.put("vx_wo_moon_tree", p, 0.0, 1.0, NONE, lift + 16.0 * V, o - 2.0)
	v.put("vx_wo_moon_statue", p + Vector2(58, 14), 0.25, 0.8, NONE, lift + 15.0 * V, o + 14.0)
	for i in range(20):
		var u := fposmod(t * 0.05 + i * 0.618, 1.0)
		var a := i * 2.399 + sin(t * 0.5 + i) * 0.4
		var r := 14.0 + 64.0 * fposmod(i * 0.37, 1.0) + 40.0 * u
		v.put("vx_wo_moon_petal", p + Vector2(cos(a) * r + sin(t * 1.3 + i) * 5.0, sin(a) * r * 0.6 + 14.0), t + i, 1.1, NONE, lift + lerpf(118.0, 8.0, u), o + 15.0 + i * 0.01)
	for i in range(5):
		var a := t * (0.35 + 0.07 * i) + i * 1.7
		var q := p + Vector2(cos(a) * (40.0 + 7.0 * i), sin(a * 1.3) * 22.0 + 16.0)
		v.put("vx_wo_moon_moth" + ("_f1" if int(t * 9.0 + i) % 2 else ""), q, a, 0.8, NONE, lift + 76.0 + 26.0 * sin(t * 0.7 + i * 2.1), o - 0.5 + i * 0.01)
	for i in range(4):
		var a := -t * 0.16 + i * TAU / 4.0 + 0.2 * sin(t * 0.3 + i)
		var q := p + Vector2(cos(a) * 158.0, sin(a) * 84.0 + 16.0)
		v.put("vx_cd_koi_" + str(int(t * 5.0 + i) % 4), q, atan2(-cos(a) * 84.0, sin(a) * 158.0), 0.8, NONE, lift + 5.0 + 3.0 * sin(t * 0.8 + i * 2.0), q.y)
	v.add_light(p + Vector2(0, 26), lift + 76.0, 230.0, Color(1.0, 0.86, 0.78), 0.8)
	v.add_light(p + Vector2(0, 74), lift + 24.0, 170.0, Color(1.0, 0.82, 0.5), 0.8)

## The home system in clockwork. Inner worlds go round faster, as they do.
const ARMS := [[50.0, 22.0, 0.42, 0.4], [40.0, 34.0, 0.27, 2.6], [30.0, 47.0, 0.15, 4.4], [20.0, 61.0, 0.095, 1.5]]       # height, length (voxels), turn a second, start
static func _orrery(v, p: Vector2, lift: float, t: float, tint: Color):
	var o := p.y
	var foot := lift + 11.0 * V
	v.put("vx_wo_orrery_base", p, 0.0, 1.0, tint, lift, o - 118.0)
	v.put("vx_wo_orrery_column", p, 0.0, 1.0, tint, foot, o)
	for i in range(4):
		var m: Array = ARMS[i]
		var a: float = m[3] + t * float(m[2])
		var z: float = foot + float(m[0]) * V
		var out := Vector2.from_angle(a) * float(m[1]) * V
		v.put("vx_wo_orrery_arm_%d" % i, p, a, 1.0, tint, z, o + (0.5 + i * 0.01 if out.y > 0.0 else -0.5 - i * 0.01))
		v.put("vx_wo_orrery_p%d" % i, p + out, t * 0.5, 1.0, tint, z + 4.0 * V, o + out.y * 0.1 + (1.0 if out.y > 0.0 else -1.0))
		if i == 1:
			var ma := t * 1.6
			var q := p + out + Vector2.from_angle(ma) * 23.0
			v.put("vx_wo_orrery_moon", q, 0.0, 1.0, tint, z + 11.0 * V, o + out.y * 0.1 + (1.0 if out.y > 0.0 else -1.0) + sin(ma) * 0.05)
	v.put("vx_wo_orrery_sun", p, t * 0.2, 1.0, tint, foot + 62.0 * V, o + 0.8)
	v.add_light(p + Vector2(0, 20), foot + 94.0 * V, 300.0, Color(1.0, 0.8, 0.45), 1.1)
	v.add_light(p + Vector2(0, 80), lift + 40.0, 150.0, Color(1.0, 0.84, 0.6), 0.6)

## A hot spring and its regulars. The cane fills, tips and knocks.
const SOAK := [["", Vector2(-52, -10), 0.0, 0.9], ["_v2", Vector2(42, -22), 0.35, 0.9], ["_v3", Vector2(-8, 14), -0.3, 0.9], ["_v3", Vector2(66, 14), 0.5, 0.86]]       # model, where, turned, size
static func _spring(v, p: Vector2, lift: float, t: float):
	var o := p.y
	v.put("vx_wo_spring_pool", p, 0.0, 1.0, NONE, lift, o - 98.0)
	v.put("vx_wo_spring_back", p + Vector2(0, -78), 0.0, 1.0, NONE, lift + 2.0, o - 70.0)
	for i in range(SOAK.size()):
		var s: Array = SOAK[i]
		var q: Vector2 = p + s[1] + Vector2(sin(t * 0.21 + i * 2.0) * 3.0, 0)
		var nm := "vx_wo_spring_soaker" + str(s[0])
		if s[0] == "" and fposmod(t, 6.0) < 1.7:
			nm += "_f1"                  # a long slow blink
		v.put(nm, q, s[2], s[3], NONE, lift + 1.5 * V + sin(t * 0.9 + i * 1.7) * 0.9, q.y)
	v.put("vx_wo_spring_tip" + ("_f1" if fposmod(t, 5.2) > 4.4 else ""), p + Vector2(104, -6), PI, 0.9, NONE, lift + 6.0 * V, o + 1.0)
	v.put("vx_wo_spring_front", p + Vector2(0, 61), 0.0, 1.0, NONE, lift + 6.0 * V, o + 61.0)
	v.add_light(p + Vector2(0, 14), lift + 26.0, 200.0, Color(0.5, 0.95, 1.0), 0.75)
	for s in [-1.0, 1.0]:
		v.add_light(p + Vector2(s * 90.0, -60), lift + 62.0, 150.0, Color(1.0, 0.72, 0.36), 1.1)

## Paper boats, each with a candle, going down the water one after another:
## a.to is where they pass out of sight.
static func _boats(v, a: Dictionary, lift: float, t: float):
	var way: Vector2 = a.to - a.p
	var n := maxi(1, int(way.length() / 150.0))
	for i in range(n):
		var u := fposmod(t * 9.0 / way.length() + float(i) / n + 0.13 * sin(i * 5.0) / n, 1.0)
		var q: Vector2 = a.p + way * u + Vector2(0, sin(t * 0.4 + i * 1.9) * 7.0 + 16.0 * sin(i * 2.7))
		v.put("vx_wo_boat" + ["", "_v2", "_v3", "_v2"][i % 4], q, way.angle() + 0.25 * sin(t * 0.5 + i), 0.9, NONE, lift + 0.6 * sin(t * 1.3 + i), q.y)
		if i % 2 == 0:
			v.add_light(q, lift + 14.0, 46.0, Color(1.0, 0.72, 0.35), 0.8)

## Two old robots at a board. a.turn: how far their game has got.
static func _chess(v, a: Dictionary, lift: float, t: float, tint: Color):
	var p: Vector2 = a.p
	var k := 0.72
	v.put("vx_wo_bot_a", p + Vector2(-25, 0), 0.0, k, tint, lift, p.y)
	v.put("vx_wo_bot_b", p + Vector2(25, -1), PI, k, tint, lift, p.y - 1.0)
	v.put("vx_wo_chess" + ["", "_v2", "_v3"][int(a.get("turn", 0)) % 3], p, 0.0, k, tint, lift, p.y + 1.0)
	v.add_light(p + Vector2(0, 12), lift + 34.0, 80.0, Color(1.0, 0.8, 0.5), 0.8)

static func _snowbots(v, p: Vector2, lift: float):
	v.put("vx_wo_snowbot", p + Vector2(-14, 0), 0.1, 0.8, NONE, lift, p.y)
	v.put("vx_wo_snowbot_s", p + Vector2(18, 4), -0.2, 0.8, NONE, lift, p.y + 4.0)
