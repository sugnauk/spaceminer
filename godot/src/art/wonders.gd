extends RefCounted
## Wonders: what there is to find in a place besides its shops. One great
## piece a place has and no other does, and small ones tucked away. They sell
## nothing and say nothing. Models: art/voxel/pipeline/wonders.py (vx_wo_*).
## planets/city_wonders.gd and stations/deck_wonders.gd say where they stand;
## the scene draws them each frame with draw().
##
## A wonder is {kind, p (its middle on the floor)}, and what a kind needs besides.

const Stations := preload("res://src/art/wonders_stations.gd")
const Decks := preload("res://src/art/wonders_decks.gd")
const V := 1.5                   # a voxel, world units
const NONE := Color(0, 0, 0, 1)
## kind -> the ground it takes (world units), what of it you can't walk
## through (rects from its middle), how far it reaches round p on the screen
## (half its width, up, down) and where steam rises from it.
const KINDS := {
	"moon": {"room": Vector2(264, 160), "solid": [Rect2(-124, -64, 248, 128)], "reach": Vector3(190, 260, 130)},
	"orrery": {"room": Vector2(264, 264), "solid": [Rect2(-112, -52, 224, 104), Rect2(-78, -92, 156, 184), Rect2(-50, -112, 100, 224)], "reach": Vector3(130, 260, 120)},
	"rink": {"room": Vector2(408, 288), "solid": [Rect2(-42, -22, 84, 44), Rect2(-164, 118, 88, 22), Rect2(-160, -128, 10, 10), Rect2(150, -128, 10, 10)], "reach": Vector3(185, 240, 135)},
	"boats": {"room": Vector2(0, 0), "solid": [], "reach": Vector3(1000, 60, 60)},
	"chess": {"room": Vector2(96, 60), "solid": [Rect2(-40, -10, 80, 22)], "reach": Vector3(60, 70, 30)},
	"snowbots": {"room": Vector2(90, 48), "solid": [Rect2(-36, -8, 72, 18)], "reach": Vector3(60, 80, 30)},
	"wheel": {"room": Vector2(0, 0), "solid": [], "reach": Vector3(170, 200, 110)},
	"quench": {"room": Vector2(256, 208), "solid": [Rect2(-104, -80, 208, 160)], "reach": Vector3(140, 190, 110)},
	"lift": {"room": Vector2(272, 200), "solid": [Rect2(-112, -72, 224, 146)], "reach": Vector3(140, 260, 110)},
	"chute": {"room": Vector2(248, 200), "solid": [Rect2(-88, -78, 176, 156), Rect2(-108, -50, 216, 100)], "reach": Vector3(130, 230, 110)},
	"harp": {"room": Vector2(272, 168), "solid": [Rect2(-116, -58, 232, 120)], "reach": Vector3(140, 210, 90)},
	"beacon": {"room": Vector2(248, 200), "solid": [Rect2(-106, -62, 212, 126), Rect2(-60, -84, 120, 170)], "reach": Vector3(170, 240, 170)},
	"scales": {"room": Vector2(248, 168), "solid": [Rect2(-112, -62, 224, 126)], "reach": Vector3(130, 200, 90)},
	"hearth": {"room": Vector2(264, 200), "solid": [Rect2(-42, -34, 84, 70), Rect2(-104, -10, 24, 40), Rect2(80, -10, 24, 40)], "reach": Vector3(140, 220, 110)},
	"glass": {"room": Vector2(248, 176), "solid": [Rect2(-108, -66, 216, 136)], "reach": Vector3(130, 150, 90)},
	"stacks": {"room": Vector2(240, 184), "solid": [Rect2(-104, -52, 208, 106), Rect2(-70, -76, 140, 154)], "reach": Vector3(130, 290, 90)},
	"gears": {"room": Vector2(288, 192), "solid": [Rect2(-136, -84, 168, 176), Rect2(20, -86, 118, 112), Rect2(24, 20, 78, 78)], "reach": Vector3(160, 160, 110)},
	"yacht": {"room": Vector2(280, 184), "solid": [Rect2(-128, -66, 256, 128)], "reach": Vector3(145, 130, 95)},
	"bells": {"room": Vector2(272, 152), "solid": [Rect2(-122, -40, 244, 44)], "reach": Vector3(140, 170, 90)},
	"hover": {"room": Vector2(240, 184), "solid": [Rect2(-102, -58, 204, 118), Rect2(-60, -78, 120, 160)], "reach": Vector3(125, 220, 100)},
	"tune": {"room": Vector2(240, 120), "solid": [Rect2(-109, -40, 218, 86)], "reach": Vector3(125, 170, 70)},
	"plot": {"room": Vector2(232, 176), "solid": [Rect2(-93, -75, 186, 152)], "reach": Vector3(125, 170, 100)},
	"dig": {"room": Vector2(272, 184), "solid": [Rect2(-90, -20, 180, 32), Rect2(-112, -26, 38, 40), Rect2(50, -58, 60, 42)], "reach": Vector3(140, 160, 100)},
	"dish": {"room": Vector2(240, 176), "solid": [Rect2(-10, -31, 20, 20), Rect2(-78, -22, 18, 20), Rect2(58, -24, 18, 18), Rect2(-50, 30, 16, 16), Rect2(40, 34, 16, 16), Rect2(-22, 56, 44, 14)], "reach": Vector3(130, 190, 100)},
	"choir": {"room": Vector2(248, 176), "solid": [Rect2(-108, -42, 216, 88)], "reach": Vector3(130, 190, 95)},
	"mire": {"room": Vector2(264, 184), "solid": [Rect2(-116, -58, 232, 118), Rect2(-70, -78, 140, 160)], "reach": Vector3(140, 200, 100)},
	"maze": {"room": Vector2(232, 232), "solid": [], "reach": Vector3(120, 180, 125)},
	"bath": {"room": Vector2(248, 184), "solid": [Rect2(-104, -56, 208, 114), Rect2(-60, -78, 120, 160)], "reach": Vector3(130, 200, 100)},
	"pact": {"room": Vector2(216, 88), "solid": [Rect2(-96, -20, 34, 40), Rect2(58, -22, 40, 44), Rect2(-22, 10, 44, 30)], "reach": Vector3(120, 170, 70)},
	"leviathan": {"room": Vector2(384, 168), "solid": [Rect2(-176, -56, 352, 112)], "reach": Vector3(200, 190, 90)},
	"canary": {"room": Vector2(48, 48), "solid": [Rect2(-12, -8, 24, 16)], "reach": Vector3(40, 90, 30), "k": 0.9, "glow": Color(1.0, 0.86, 0.5)},
	"shuttle": {"room": Vector2(204, 152), "solid": [Rect2(-86, -44, 172, 92), Rect2(-50, -62, 100, 126)], "reach": Vector3(110, 190, 80)},
	"spire": {"room": Vector2(204, 164), "solid": [Rect2(-80, -44, 160, 90), Rect2(-54, -66, 108, 134)], "reach": Vector3(105, 200, 85)},
	"berg": {"room": Vector2(180, 148), "solid": [Rect2(-70, -36, 140, 74), Rect2(-44, -56, 88, 114)], "reach": Vector3(95, 220, 75)},
	"veil": {"room": Vector2(212, 144), "solid": [Rect2(-88, -36, 176, 74), Rect2(-54, -56, 108, 114)], "reach": Vector3(105, 180, 75)},
	"pendulum": {"room": Vector2(204, 156), "solid": [Rect2(-82, -38, 164, 78), Rect2(-50, -62, 100, 126)], "reach": Vector3(105, 200, 80)},
	"flaps": {"room": Vector2(204, 96), "solid": [Rect2(-93, -26, 186, 54)], "reach": Vector3(110, 190, 50)},
	"vault": {"room": Vector2(198, 112), "solid": [Rect2(-84, -43, 168, 88)], "reach": Vector3(102, 190, 59)},
	"anchor": {"room": Vector2(210, 150), "solid": [Rect2(-90, -37, 180, 76), Rect2(-55, -62, 111, 126)], "reach": Vector3(108, 220, 78)},
	"turbine": {"room": Vector2(186, 146), "solid": [Rect2(-78, -60, 156, 122)], "reach": Vector3(96, 190, 76)},
	"cascade": {"room": Vector2(214, 162), "solid": [Rect2(-92, -40, 184, 84), Rect2(-57, -68, 114, 138)], "reach": Vector3(110, 240, 84)},
	"longship": {"room": Vector2(214, 106), "solid": [Rect2(-92, -40, 184, 82)], "reach": Vector3(110, 190, 56)},
	"printer": {"room": Vector2(194, 150), "solid": [Rect2(-82, -37, 164, 76), Rect2(-50, -62, 101, 126)], "reach": Vector3(100, 180, 78)},
	"comb": {"room": Vector2(194, 114), "solid": [Rect2(-82, -26, 164, 54), Rect2(-50, -44, 101, 90)], "reach": Vector3(100, 200, 60)},
	"loom": {"room": Vector2(202, 108), "solid": [Rect2(-86, -24, 172, 50), Rect2(-53, -41, 106, 84)], "reach": Vector3(104, 190, 57)},
	"geode": {"room": Vector2(208, 138), "solid": [Rect2(-89, -33, 178, 69), Rect2(-55, -56, 110, 114)], "reach": Vector3(107, 180, 72)},
	"honey": {"room": Vector2(202, 156), "solid": [Rect2(-86, -39, 172, 80), Rect2(-53, -65, 106, 132)], "reach": Vector3(104, 200, 81)},
	"nautilus": {"room": Vector2(196, 114), "solid": [Rect2(-83, -26, 166, 54), Rect2(-51, -44, 102, 90)], "reach": Vector3(101, 190, 60)},
	"lantern": {"room": Vector2(208, 160), "solid": [Rect2(-89, -40, 178, 83), Rect2(-55, -67, 110, 136)], "reach": Vector3(107, 220, 83)},
	"reeds": {"room": Vector2(216, 166), "solid": [Rect2(-93, -42, 186, 86), Rect2(-57, -70, 115, 142)], "reach": Vector3(111, 190, 86)},
	"lens": {"room": Vector2(194, 154), "solid": [Rect2(-82, -38, 164, 79), Rect2(-50, -64, 101, 130)], "reach": Vector3(100, 200, 80)},
	"toys": {"room": Vector2(218, 168), "solid": [Rect2(-94, -42, 188, 88), Rect2(-58, -71, 116, 144)], "reach": Vector3(112, 160, 87)},
	"relic": {"room": Vector2(206, 160), "solid": [Rect2(-88, -40, 176, 83), Rect2(-54, -67, 109, 136)], "reach": Vector3(106, 190, 83)},
	"scope": {"room": Vector2(214, 166), "solid": [Rect2(-92, -42, 184, 86), Rect2(-57, -70, 114, 142)], "reach": Vector3(110, 230, 86)},
	"lamptree": {"room": Vector2(144, 108), "solid": [Rect2(-50, -34, 100, 68)], "reach": Vector3(80, 200, 60)},
	"still": {"room": Vector2(144, 96), "solid": [Rect2(-62, -30, 124, 62)], "reach": Vector3(90, 170, 60)},
	"dragon": {"room": Vector2(144, 108), "solid": [Rect2(-60, -34, 120, 70)], "reach": Vector3(90, 190, 80)},
	"ride": {"room": Vector2(168, 120), "solid": [Rect2(-54, -40, 108, 84), Rect2(-36, -56, 72, 112)], "reach": Vector3(90, 170, 90)},
	"flame": {"room": Vector2(168, 120), "solid": [Rect2(-64, -34, 128, 70), Rect2(-44, -48, 88, 98)], "reach": Vector3(100, 150, 80)},
	"cannon": {"room": Vector2(168, 120), "solid": [Rect2(-62, -36, 124, 74)], "reach": Vector3(90, 170, 70)},
	"anemone": {"room": Vector2(156, 108), "solid": [Rect2(-54, -34, 108, 70)], "reach": Vector3(100, 180, 80)},
	"drum": {"room": Vector2(156, 120), "solid": [Rect2(-60, -36, 120, 74)], "reach": Vector3(110, 160, 70)},
	"prow": {"room": Vector2(156, 108), "solid": [Rect2(-54, -34, 108, 70)], "reach": Vector3(110, 210, 70)},
	"organ": {"room": Vector2(168, 108), "solid": [Rect2(-66, -36, 132, 74)], "reach": Vector3(90, 200, 70)},
	"mouse_forge": {"room": Vector2(72, 48), "solid": [Rect2(-26, -8, 44, 22)], "reach": Vector3(50, 60, 40), "glow": Color(1.0, 0.55, 0.2)}}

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
		"rink": _rink(v, a.p, lift, t)
		"boats": _boats(v, a, lift, t)
		"chess": _chess(v, a, lift, t, tint)
		"snowbots": _snowbots(v, a.p, lift)
		"wheel": _wheel(v, a.p, lift, t)
		"quench": _quench(v, a.p, lift, t)
		"lift": _lift(v, a.p, lift, t)
		"chute": _chute(v, a.p, lift, t)
		"harp": _harp(v, a.p, lift, t)
		"beacon": _beacon(v, a.p, lift, t)
		"scales": _scales(v, a.p, lift, t)
		"hearth": _hearth(v, a.p, lift, t)
		"glass": _glass(v, a.p, lift, t)
		"stacks": _stacks(v, a.p, lift, t)
		"gears": _gears(v, a.p, lift, t)
		"yacht": _yachts(v, a.p, lift, t)
		"bells": _bells(v, a.p, lift, t)
		"hover": _hover(v, a.p, lift, t)
		"tune": _tune(v, a.p, lift, t)
		"plot": _plot(v, a.p, lift, t)
		"dig": _dig(v, a.p, lift, t)
		"dish": _dish(v, a.p, lift, t)
		"choir": _choir(v, a.p, lift, t)
		"mire": _mire(v, a.p, lift, t)
		"maze": _maze(v, a.p, lift, t)
		"bath": _bath(v, a.p, lift, t)
		"pact": _pact(v, a.p, lift, t)
		"leviathan": _leviathan(v, a.p, lift)
		_:
			if not Stations.draw(v, a, lift, t) and not Decks.draw(v, a, lift, t):
				_still(v, a, lift, tint)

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

## [model, half its round (x, y), seconds a round, start]: who is on the ice.
const SKATERS := [["", 132.0, 81.0, 13.0, 0.0], ["_v4", 132.0, 81.0, 13.0, 2.4], ["", 126.0, 77.0, 13.0, 2.62], ["_v2", 84.0, 50.0, 27.0, 4.4], ["_v4", 86.0, 51.0, 27.0, 1.3]]

## Hearthmoor's rink: you can walk out on it, and they go round you.
static func _rink(v, p: Vector2, lift: float, t: float):
	var o := p.y
	v.put("vx_wo_rink_floor", p, 0.0, 1.0, NONE, lift, o - 122.0)
	v.put("vx_wo_rink_stag", p, 0.0, 1.0, NONE, lift + 1.0, o)
	v.put("vx_wo_rink_lights", p + Vector2(0, -122), 0.0, 1.0, NONE, lift, o - 121.0)
	for q in [Vector2(-176, -96), Vector2(-152, -122), Vector2(178, -104)]:      # young pines out of the forest, heeled into the snow
		v.put("vx_fl_snowpine" + ("_v2" if q.x > 0.0 else ""), p + q, 0.0, 0.62 if q.y > -110.0 else 0.8, NONE, lift, o + q.y)
	v.put("vx_wo_rink_bench", p + Vector2(-120, 128), 0.0, 1.0, NONE, lift, o + 128.0)
	for s in SKATERS:
		var a: float = -TAU * t / float(s[3]) + float(s[4])
		var q := p + Vector2(cos(a) * s[1], sin(a) * s[2])
		var sway := 0.12 * sin(t * 2.2 + float(s[4]))
		v.put("vx_wo_skater" + str(s[0]), q, atan2(-cos(a) * s[2], sin(a) * s[1]) + sway, 1.0, NONE, lift + 1.5, q.y)
	v.put("vx_wo_skater_v3", p + Vector2(122, 66), t * 3.4, 1.0, NONE, lift + 1.5, p.y + 66.0)
	v.add_light(p + Vector2(0, 24), lift + 40.0, 170.0, Color(0.55, 0.85, 1.0), 0.3)
	for x in [-80.0, 80.0]:
		v.add_light(p + Vector2(x, -104), lift + 58.0, 120.0, Color(1.0, 0.8, 0.5), 0.6)

## Paper boats, each with a candle, going down the water one after another:
## a.to is where they pass out of sight.
static func _boats(v, a: Dictionary, lift: float, t: float):
	var way: Vector2 = a.to - a.p
	var n := maxi(1, int(way.length() / 150.0))
	for i in range(n):
		var u := fposmod(t * 9.0 / way.length() + float(i) / n + 0.13 * sin(i * 5.0) / n, 1.0)
		var q: Vector2 = a.p + way * u + Vector2(0, sin(t * 0.4 + i * 1.9) * 7.0 + 16.0 * sin(i * 2.7))
		v.put("vx_wo_boat" + ["", "_v2", "_v3", "_v2"][i % 4], q, way.angle() + 0.25 * sin(t * 0.5 + i), 0.9 * clampf(minf(u, 1.0 - u) * 14.0, 0.0, 1.0), NONE, lift + 0.6 * sin(t * 1.3 + i), q.y)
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

## A small find that is one model and doesn't move: vx_wo_KIND, k its size,
## glow a little light of its own.
static func _still(v, a: Dictionary, lift: float, tint: Color):
	var how: Dictionary = KINDS[a.kind]
	v.put("vx_wo_" + str(a.kind), a.p, 0.0, float(how.get("k", 1.0)), tint, lift, a.p.y)
	if how.has("glow"):
		v.add_light(a.p + Vector2(0, 14), lift + 22.0, 60.0, how.glow, 0.8)

## The lantern wheel on Bankside's river: the current turns it, its buckets
## fill a garden of basins, and water flowers go round below in the eddy.
static func _wheel(v, p: Vector2, lift: float, t: float):
	const DEEP := 12.0               # how much of it is under water, voxels
	var q := p + Vector2(-90, 0)
	var step := t * 0.055 * 12.0 * 4.0       # 12 buckets, 4 pictures from one to the next
	v.put("vx_wo_wheel_garden", p + Vector2(34, 0), 0.0, 1.0, NONE, lift, p.y - 4.0)
	v.put("vx_wo_wheel_f%d" % (int(step) % 4), q, 0.0, 1.0, NONE, lift - DEEP * V, p.y)
	v.put("vx_wo_wheel_stand", q + Vector2(0, 18), 0.0, 1.0, NONE, lift, p.y + 18.0)
	v.put("vx_wo_wheel_foam", q + Vector2(0, 4), 0.0, 1.0 + 0.04 * sin(t * 1.7), NONE, lift, p.y - 60.0)
	for i in range(7):
		var a := t * 0.07 + i * TAU / 7.0 + 0.25 * sin(i * 2.6)
		var r := 1.0 + 0.12 * sin(i * 1.9)
		var f := p + Vector2(10.0 + cos(a) * 205.0 * r, 18.0 + sin(a) * 72.0 * r)
		v.put("vx_wo_lotus" + ("_v2" if i % 3 == 0 else ""), f, a, 1.0, NONE, lift + 0.7 * sin(t * 1.2 + i), f.y)
		v.add_light(f, lift + 10.0, 50.0, Color(1.0, 0.7, 0.45), 0.7)
	for i in range(3):
		var a := -t * 0.14 + i * TAU / 3.0
		var k := p + Vector2(20.0 + cos(a) * 150.0, 62.0 + sin(a) * 26.0)
		v.put("vx_cd_koi_" + str(int(t * 5.0 + i) % 4), k, atan2(-cos(a) * 26.0, sin(a) * 150.0), 0.62, NONE, lift - 1.0, k.y)
	v.add_light(q + Vector2(0, 40), lift + 70.0, 170.0, Color(1.0, 0.72, 0.4), 0.9)
	v.add_light(p + Vector2(60, 60), lift + 50.0, 190.0, Color(0.6, 0.9, 1.0), 0.7)

## Anvilgate's quench: every few seconds the carousel moves on a quarter. The
## iron takes its heat at the kiln at the back and gives it up in the pool in
## front of you.
static func _quench(v, p: Vector2, lift: float, t: float):
	const STEP := 5.0
	var o := p.y
	var n := floorf(t / STEP)
	var u := fposmod(t, STEP) / STEP
	var turn := (n + smoothstep(0.0, 0.42, u)) * PI * 0.5
	v.put("vx_wo_quench_floor", p, 0.0, 1.0, NONE, lift, o - 100.0)
	v.put("vx_wo_quench_kiln", p + Vector2(0, -78), 0.0, 1.0, NONE, lift, o - 78.0)
	v.put("vx_wo_quench_arms", p, turn, 1.0, NONE, lift + 11.0 * V, o)
	var low := smoothstep(0.45, 0.56, u) * (1.0 - smoothstep(0.86, 0.98, u))
	for i in range(4):
		var a := turn + i * PI * 0.5
		var q := p + Vector2(cos(a), sin(a)) * 45.0 * V
		var at := posmod(int(n) + i, 4)              # where it is going: 0 east, 1 the pool in front, 2 west, 3 the kiln
		var look := "_hot"
		if at == 1:
			look = "_hot" if u < 0.55 else ("" if u < 0.72 else "_cool")
		elif at == 2 or (at == 3 and u < 0.7):
			look = "_cool"
		elif at == 3:
			look = ""
		v.put("vx_wo_quench_bar" + look, q, 0.0, 1.0, NONE, lift + (30.0 - (24.0 * low if at == 1 else 0.0)) * V, q.y + 0.5)
		if look == "_hot":
			v.add_light(q + Vector2(0, 12), lift + 40.0, 90.0, Color(1.0, 0.6, 0.25), 0.9)
	var steam := (u - 0.52) / 0.46
	if steam > 0.0 and steam < 1.0:
		for i in range(7):
			var w := fposmod(steam * 1.6 + i * 0.143, 1.0)
			var q := p + Vector2(sin(i * 2.4) * 22.0 + sin(t + i) * 4.0, 74.0)
			v.put("vx_wo_quench_puff", q, i * 1.3, (0.35 + 0.8 * w) * (1.0 - w * w) * minf(1.0, 4.0 * (1.0 - steam)), NONE, lift + 12.0 + 80.0 * w, q.y + 6.0)
	v.add_light(p + Vector2(0, -52), lift + 34.0, 150.0, Color(1.0, 0.6, 0.28), 1.0 + 0.1 * sin(t * 7.0) * sin(t * 3.1))
	v.add_light(p + Vector2(0, 60), lift + 40.0, 170.0, Color(0.55, 0.85, 1.0), 0.6)

## Shaftside's first lift, up and down over its shaft, a tree in the cage.
static func _lift(v, p: Vector2, lift: float, t: float):
	var o := p.y
	v.put("vx_wo_lift_shaft", p, 0.0, 1.0, NONE, lift, o - 100.0)
	v.put("vx_wo_lift_front", p, 0.0, 1.0, NONE, lift, o - 60.0)
	var run := 0.5 - 0.5 * cos(t * 0.35)
	var up := 4.0 + 25.0 * run
	v.put("vx_wo_lift_cage", p, 0.0, 1.0, NONE, lift + up * V, o - 1.0)
	for i in range(int((92.0 - 58.0 - up) / 6.0) + 1):         # its rope
		v.put("vx_wo_lift_rope", p, 0.0, 1.0, NONE, lift + (92.0 - 6.0 * i) * V, o - 0.5)
	v.put("vx_wo_lift_frame", p, 0.0, 1.0, NONE, lift, o)
	v.put("vx_wo_lift_sheave" + ["", "_f1", "_f2"][posmod(int(run * 26.0), 3)], p + Vector2(0, 1), 0.0, 1.0, NONE, lift + 90.0 * V, o + 1.0)
	v.add_light(p + Vector2(0, 30), lift + up * V + 50.0, 170.0, Color(1.0, 0.78, 0.5), 0.9)
	for x in [-76.0, 76.0]:
		v.add_light(p + Vector2(x, 76), lift + 34.0, 120.0, Color(1.0, 0.84, 0.66), 0.6)

## Lanesend's parcel chute: crates go up the lift in the middle and round the
## spiral back to its foot. The numbers are CHUTE_* in wonders_cities.py.
static func _chute(v, p: Vector2, lift: float, t: float):
	var o := p.y
	v.put("vx_wo_chute_base", p, 0.0, 1.0, NONE, lift, o - 100.0)
	v.put("vx_wo_chute_back", p, 0.0, 1.0, NONE, lift, o - 60.0)
	v.put("vx_wo_chute_tower", p, 0.0, 1.0, NONE, lift, o)
	v.put("vx_wo_chute_front", p, 0.0, 1.0, NONE, lift, o + 60.0)
	const N := 9
	for i in range(N):
		var u := fposmod(t * 0.045 + float(i) / N, 1.0)
		var q := p
		var z := 0.0
		var yaw := 0.0
		var by := 0.0
		if u < 0.62:                                              # round and down
			var a := u / 0.62 * 2.0 * TAU
			q += Vector2(cos(a), sin(a)) * 44.0 * V
			z = lerpf(74.0, 8.0, u / 0.62)
			yaw = a
			by = -40.0 + 0.1 * z if sin(a) < 0.0 else 70.0 + 0.1 * (74.0 - z)
		elif u < 0.72:                                            # along the belt
			q.x += lerpf(44.0, 0.0, (u - 0.62) / 0.1) * V
			z = 8.0
			by = 2.0
		elif u < 0.93:                                            # up
			z = lerpf(8.0, 78.0, (u - 0.72) / 0.21)
			by = -0.5
		else:                                                     # and out onto the top
			q.x += lerpf(0.0, 44.0, (u - 0.93) / 0.07) * V
			z = lerpf(78.0, 74.0, (u - 0.93) / 0.07)
			by = 3.0
		v.put("vx_cb_crate_1x1", q, yaw, 0.62, NONE, lift + z * V, o + by)
	v.add_light(p + Vector2(0, 40), lift + 90.0, 200.0, Color(1.0, 0.82, 0.55), 0.9)
	v.add_light(p + Vector2(0, 90), lift + 40.0, 170.0, Color(0.7, 0.85, 1.0), 0.6)

## Prism Reach's rain harp plays itself, a slow tune of its own: the string it
## is on lights up, and the light runs out over the water.
const TUNE := [0, 4, 7, 4, 9, 7, 11, 9, 6, 9, 4, 6, 2, 4, 0, 2]
static func _harp(v, p: Vector2, lift: float, t: float):
	const BEAT := 0.7
	var o := p.y
	v.put("vx_wo_harp_base", p, 0.0, 1.0, NONE, lift, o - 60.0)
	v.put("vx_wo_harp_arch", p, 0.0, 1.0, NONE, lift + 2.0 * V, o)
	var b := int(t / BEAT)
	for i in range(13):
		var x := i - 6
		var ago := INF
		for k in range(3):
			if TUNE[posmod(b - k, TUNE.size())] == i:
				ago = minf(ago, fposmod(t, BEAT) + k * BEAT)
		var q := p + Vector2(x * 7.0 * V, 0)
		v.put("vx_wo_harp_s%d" % absi(x) + ("_lit" if ago < BEAT * 1.3 else ""), q, 0.0, 1.0, NONE, lift, o + 1.0)
		if ago < BEAT * 3.0:
			var hue: Color = [Color(0.75, 0.55, 1.0), Color(0.45, 0.8, 1.0), Color(1.0, 0.6, 0.85)][i % 3]
			v.add_light(q + Vector2(0, 16.0 + 20.0 * ago), lift + 24.0, 70.0 + 60.0 * ago, hue, 1.5 * (1.0 - ago / (BEAT * 3.0)))
	v.add_light(p + Vector2(0, 40), lift + 90.0, 200.0, Color(0.8, 0.72, 1.0), 0.8)

## Last Light's lighthouse: its beam goes round, over the pool and the people.
static func _beacon(v, p: Vector2, lift: float, t: float):
	var o := p.y
	v.put("vx_wo_beacon_pool", p, 0.0, 1.0, NONE, lift, o - 90.0)
	v.put("vx_wo_beacon_tower", p + Vector2(0, -12), 0.0, 1.0, NONE, lift + 11.0 * V, o - 12.0)
	for i in range(22):
		var a := i * 2.399
		var r := sqrt(0.2 + 0.8 * fposmod(i * 0.618, 1.0)) * 0.84
		var q := p + Vector2(cos(a) * 111.0, sin(a) * 87.0) * r
		if absf(q.x - p.x) < 14.0 and q.y > p.y:
			continue
		var tw := sin(t * (0.7 + 0.13 * (i % 5)) + i * 1.7)
		if tw > -0.75:
			v.put("vx_wo_beacon_star" + ("_f1" if tw > 0.6 else ""), q, 0.0, 0.7, NONE, lift + 5.0 * V, o - 80.0)
	var beam := t * 0.7
	for s in [0.0, PI]:
		var way := Vector2(cos(beam + s), sin(beam + s))
		for k in range(3):
			v.add_light(p + Vector2(0, -12) + way * (70.0 + 62.0 * k), lift + 50.0, 60.0 + 26.0 * k, Color(1.0, 0.9, 0.62), 1.2 - 0.25 * k)
	v.add_light(p + Vector2(0, 10), lift + 140.0, 170.0, Color(1.0, 0.86, 0.6), 0.9)

## Port Mercato's scales: the high pan fills until it is the heavy one, sinks,
## and lets its water go while the other fills.
static func _scales(v, p: Vector2, lift: float, t: float):
	const TURN := 7.0
	var o := p.y
	var u := fposmod(t, TURN) / TURN
	var side := 1.0 if int(t / TURN) % 2 == 0 else -1.0          # the pan that is going down in this turn
	var tilt := side * lerpf(-1.0, 1.0, smoothstep(0.5, 0.82, u)) + 0.05 * sin(t * 3.0)     # 1: the east one is low
	var f := clampi(roundi(3.0 - tilt * 3.0), 0, 6)
	var ang := (f - 3) / 3.0 * 0.26
	v.put("vx_wo_scales_pool", p, 0.0, 1.0, NONE, lift, o - 64.0)
	v.put("vx_wo_scales_post", p, 0.0, 1.0, NONE, lift + 9.0 * V, o)
	v.put("vx_wo_scales_beam_%d" % f, p, 0.0, 1.0, NONE, lift + (97.0 - 20.0) * V, o + 1.0)
	for s in [-1.0, 1.0]:
		var end: Vector2 = p + Vector2(s * cos(ang) * 46.0 * V, 0)
		var z: float = 97.0 + s * sin(ang) * 46.0 - 38.0
		var filling: bool = s == side and u < 0.5
		var full: bool = (s == side and u > 0.3) or (s != side and u < 0.12)
		v.put("vx_wo_scales_pan" + ("_full" if full else ""), end, 0.0, 1.0, NONE, lift + z * V, o + 0.5 + s * 0.01)
		if filling:
			v.put("vx_wo_scales_stream", end, 0.0, 1.0, NONE, lift + (z + 5.0) * V, o + 0.6)
		elif s != side and u < 0.45:
			v.put("vx_wo_scales_spill", end + Vector2(0, 20), 0.0, 1.0, NONE, lift + 6.0 * V, o + 2.0)
		v.add_light(end + Vector2(0, 40), lift + 60.0, 110.0, Color(1.0, 0.84, 0.55), 0.6)
	v.add_light(p + Vector2(0, 50), lift + 90.0, 180.0, Color(1.0, 0.86, 0.62), 0.7)

## Bannerhold's hearth: anyone may sit by it.
static func _hearth(v, p: Vector2, lift: float, t: float):
	var o := p.y
	for i in range(4):
		var q := p + Vector2([-96.0, -40.0, 40.0, 96.0][i], [-58.0, -86.0, -86.0, -58.0][i])
		v.put("vx_wo_hearth_banner_%d" % posmod(int(t * 3.0) + i, 4), q, 0.0, 1.0, NONE, lift, q.y)
	v.put("vx_wo_hearth_bell", p, 0.0, 1.0, NONE, lift, o - 60.0 + 58.0)
	v.put("vx_wo_hearth_fire_%d" % (int(t * 7.0) % 4), p, 0.0, 1.0, NONE, lift + 20.0 * V, o + 1.0)
	for i in range(9):
		var u := fposmod(t * (0.3 + 0.05 * (i % 4)) + i * 0.37, 1.0)
		v.put("vx_wo_hearth_spark", p + Vector2(sin(i * 2.4 + u * 3.0) * (8.0 + 22.0 * u), 2.0), 0.0, 1.0, NONE, lift + (44.0 + 60.0 * u) * V, o + 2.0)
	v.add_light(p + Vector2(0, 40), lift + 60.0, 230.0, Color(1.0, 0.62, 0.3), 1.3 + 0.15 * sin(t * 8.0) * sin(t * 3.7))

## Smeltgate's glass garden: the flowers open and shut as a wave goes over it.
static func _glass(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_glass_bed", p, 0.0, 1.0, NONE, lift, p.y - 70.0)
	for i in range(23):
		var a := i * 2.399
		var r := sqrt((i + 0.6) / 23.0) * 0.86
		var q := p + Vector2(cos(a) * 112.0, sin(a) * 72.0) * r
		var h := 23.0 if r < 0.3 else (15.0 if r < 0.56 else 7.0)
		var w := sin(t * 0.8 - (q.x - p.x) * 0.022 + (q.y - p.y) * 0.01)
		var k := (i * 7 + i / 4) % 4
		v.put("vx_wo_glass_f%d" % k + ("_open" if w > 0.0 else ""), q, i * 1.1, 0.8 + 0.08 * (i % 4), NONE, lift + h * V, q.y)
		if i % 3 == 0:
			var hue: Color = [Color(1.0, 0.62, 0.4), Color(0.4, 0.95, 0.95), Color(0.85, 0.5, 1.0), Color(0.45, 0.7, 1.0)][k]
			v.add_light(q + Vector2(0, 8), lift + h * V + 40.0, 80.0, hue, 0.6 + 0.7 * maxf(w, 0.0))

## Ashport's stacks take turns to blow a ring. STACKS is in wonders_cities.py.
const STACKS := [[-32.0, 5.0, 62.0], [-17.0, -13.0, 44.0], [0.0, 8.0, 104.0], [32.0, 5.0, 74.0], [17.0, -13.0, 34.0]]
static func _stacks(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_stacks_plinth", p, 0.0, 1.0, NONE, lift, p.y - 50.0)
	for i in range(5):
		var q := p + Vector2(STACKS[i][0], -float(STACKS[i][1])) * V
		v.put("vx_wo_stacks_%d" % i, q, 0.0, 1.0, NONE, lift + 17.0 * V, q.y + 6.0)
		for k in range(2):
			var u := fposmod(t * 0.16 + [0.0, 0.42, 0.2, 0.7, 0.55][i] + k * 0.5, 1.0) * 1.15
			if u < 1.0:
				v.put("vx_wo_stacks_ring_%d" % mini(3, int(u * 4.0)), q + Vector2(6.0 * u, 0), i + u, 0.9, NONE, lift + (float(STACKS[i][2]) + 19.0 + 46.0 * u) * V, q.y + 7.0 + u)
		v.add_light(q + Vector2(0, 30), lift + 44.0, 70.0, Color(1.0, 0.7, 0.36), 0.7)
	v.add_light(p + Vector2(0, 70), lift + 90.0, 210.0, Color(1.0, 0.84, 0.66), 0.7)

## Grindhollow's gears, in mesh: 18, 12 and 8 teeth.
static func _gears(v, p: Vector2, lift: float, t: float):
	var a := t * 0.12
	var c0 := p + Vector2(-54, 4)
	var c1 := c0 + Vector2.from_angle(-0.34) * 90.0 * V
	var c2 := c0 + Vector2.from_angle(0.56) * 78.5 * V
	v.put("vx_wo_gears_0", c0, a, 1.0, NONE, lift, c0.y)
	v.put("vx_wo_gears_1", c1, (30.0 * -0.34 + 11.0 * PI) / 12.0 - a * 1.5, 1.0, NONE, lift, c1.y - 20.0)
	v.put("vx_wo_gears_2", c2, (26.0 * 0.56 + 7.0 * PI) / 8.0 - a * 2.25, 1.0, NONE, lift, c2.y + 10.0)
	for c in [c0, c1, c2]:
		v.add_light(c + Vector2(0, 30), lift + 60.0, 130.0, Color(1.0, 0.84, 0.6), 0.8)

## Keelyard's yachts, round and round the marks; who leads changes.
static func _yachts(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_yacht_pond", p, 0.0, 1.0, NONE, lift, p.y - 80.0)
	for i in range(6):
		var a := t * 0.24 + i * 0.52 + 0.4 * sin(t * 0.11 + i * 2.1)
		var r := 1.0 + 0.07 * (i % 3 - 1)
		var q := p + Vector2(cos(a) * 98.0 * r, -6.0 + sin(a) * 41.0 * r)
		var way := Vector2(-sin(a) * 98.0, cos(a) * 41.0).angle()
		v.put("vx_wo_yacht_" + "abc"[i % 3], q, way + 0.12 * sin(t * 1.4 + i), 1.25, NONE, lift + 4.0 * V + 0.7 * sin(t * 1.9 + i * 2.0), q.y)
	v.add_light(p + Vector2(0, 40), lift + 80.0, 210.0, Color(0.75, 0.9, 1.0), 0.8)
	v.add_light(p + Vector2(0, -30), lift + 40.0, 130.0, Color(1.0, 0.8, 0.5), 0.6)

## Meridian's bells: a slow peal, one after another, each swinging itself out.
const BELLS := [[-62.0, 15.0, 48.0], [-40.0, 13.0, 55.0], [-20.0, 11.0, 60.0], [0.0, 10.0, 62.0], [18.0, 9.0, 60.0], [35.0, 8.0, 56.0], [50.0, 7.0, 51.0], [63.0, 6.0, 46.0]]
static func _bells(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_bells_frame", p, 0.0, 1.0, NONE, lift, p.y - 6.0)
	for i in range(8):
		var ago := fposmod(t - [0.0, 0.9, 1.8, 2.7, 3.6, 4.5, 5.4, 6.3][(i * 3) % 8], 9.0)
		var w := sin(ago * TAU / (1.0 + float(BELLS[i][1]) * 0.05)) * exp(-ago * 0.55)
		var q := p + Vector2(float(BELLS[i][0]), -4.0) * V
		var h: float = float(BELLS[i][2]) + 4.0 - (float(BELLS[i][1]) * 1.9 + 8.0)
		v.put("vx_wo_bells_%d" % i + ("_r" if w > 0.3 else ("_l" if w < -0.3 else "")), q, 0.0, 1.0, NONE, lift + h * V, p.y + i * 0.01)
		if ago < 1.5:
			v.add_light(q + Vector2(0, 16), lift + 50.0, 60.0 + 40.0 * ago, Color(1.0, 0.86, 0.55), 1.3 * (1.0 - ago / 1.5))
	for x in [-70.0, 70.0]:
		v.add_light(p + Vector2(x, 40), lift + 70.0, 170.0, Color(1.0, 0.85, 0.62), 0.7)

## Concordia's garden, up and down a little on its rotors.
static func _hover(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_hover_pool", p, 0.0, 1.0, NONE, lift, p.y - 90.0)
	var up := 30.0 + 2.6 * sin(t * 0.9)
	var q := p + Vector2(0, 4)
	v.put("vx_wo_hover_fall", q + Vector2(-6, 45), 0.0, 1.0, NONE, lift + (up - 28.0 + 4.0) * V, q.y + 2.0)
	v.put("vx_wo_hover_isle", q, 0.0, 1.0, NONE, lift + up * V, q.y)
	for a in [0.6, 2.54, 3.74, 5.68]:
		var r := q + Vector2(cos(a) * 48.0, -sin(a) * 38.0) * V
		v.put("vx_wo_hover_rotor", r, t * 17.0 + a, 1.0, NONE, lift + (up + 37.0) * V, q.y + (3.0 if sin(a) < 0.0 else -3.0))
	v.add_light(p + Vector2(0, 50), lift + 24.0, 170.0, Color(0.55, 0.88, 1.0), 0.8)
	v.add_light(p + Vector2(10, 30), lift + 130.0, 190.0, Color(1.0, 0.86, 0.7), 0.9)

## Tollmarket's music box. TUNE_F pictures from one row of pins to the next.
static func _tune(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_tune_case", p, 0.0, 1.0, NONE, lift, p.y - 14.0)
	v.put("vx_wo_tune_drum_%d" % (int(t * 5.0) % 4), p + Vector2(0, 6), 0.0, 1.0, NONE, lift + 5.0 * V, p.y + 6.0)
	for s in [-1.0, 1.0]:
		v.add_light(p + Vector2(93.0 * s, 40), lift + 52.0, 90.0, Color(1.0, 0.74, 0.4), 0.6)
	v.add_light(p + Vector2(60.0 * sin(t * 0.9), 50), lift + 60.0, 120.0, Color(1.0, 0.86, 0.6), 0.4)

## Lights-On's vegetables, watered.
static func _plot(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_plot_lights", p + Vector2(0, -72), 0.0, 1.0, NONE, lift, p.y - 72.0)
	v.put("vx_wo_plot_beds", p, 0.0, 1.0, NONE, lift, p.y)
	v.put("vx_wo_plot_spray", p, t * 0.8, 1.0, NONE, lift + 22.0 * V, p.y + 1.0)
	v.put("vx_wo_plot_lights", p + Vector2(0, 78), 0.0, 1.0, NONE, lift, p.y + 78.0)
	for x in [-60.0, 0.0, 60.0]:
		v.add_light(p + Vector2(x, 80), lift + 70.0, 120.0, Color(1.0, 0.82, 0.5), 0.8)

## Archfoot's gate: now and then its signs come on, one at a time, as if it
## were counting. Nobody has written down how far it gets.
static func _dig(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_dig_pit", p, 0.0, 1.0, NONE, lift, p.y - 60.0)
	v.put("vx_wo_dig_arch", p, 0.0, 1.0, NONE, lift, p.y)
	var u := fposmod(t, 14.0)
	for i in range(9):
		var on := clampf((u - i * 0.8) * 3.0, 0.0, 1.0) * clampf((11.5 - u) * 1.5, 0.0, 1.0)
		if on > 0.0:
			var a := PI * (0.96 - i * 0.115) + 0.07
			var q := p + Vector2(cos(a) * 46.0 * V, 12.5)
			var z := 30.0 + sin(a) * 46.0 - 5.5
			v.put("vx_wo_dig_rune_%d" % i, q, 0.0, 1.0, NONE, lift + z * V, p.y + 1.0)
			v.add_light(q + Vector2(0, 20), lift + z * V, 60.0, Color(0.4, 0.95, 1.0), 0.9 * on)
	v.add_light(p + Vector2(-90, 20), lift + 40.0, 110.0, Color(1.0, 0.8, 0.5), 0.9)
	v.add_light(p + Vector2(40, 60), lift + 70.0, 170.0, Color(1.0, 0.88, 0.7), 0.7)

## Earshot's dishes follow the same thing across the sky, and nobody can say
## what. Now and then they all look somewhere else at once.
const DISHES := [["a", 0.0, -14.0], ["b", -46.0, -8.0], ["b", 44.0, -10.0], ["c", -28.0, 26.0], ["c", 32.0, 28.0]]
static func _dish(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_dish_deck", p, 0.0, 1.0, NONE, lift, p.y - 80.0)
	var n := floorf(t / 9.0)
	var from := 1.2 + 1.1 * sin(n * 2.3)
	var to := 1.2 + 1.1 * sin((n + 1.0) * 2.3)
	for i in range(5):
		var q := p + Vector2(DISHES[i][1], DISHES[i][2]) * V
		var a := lerpf(from, to, smoothstep(0.0, 0.3, fposmod(t, 9.0) / 9.0 - i * 0.03)) + 0.02 * sin(t + i)
		v.put("vx_wo_dish_" + str(DISHES[i][0]), q, a, 1.0, NONE, lift + 3.0 * V, q.y)
		if fposmod(t * 0.7 + i * 0.2, 1.0) < 0.2:
			v.add_light(q, lift + 70.0, 60.0, Color(1.0, 0.7, 0.35), 1.2)
	v.add_light(p + Vector2(0, 60), lift + 60.0, 190.0, Color(0.85, 0.9, 1.0), 0.8)

## Thousandvoice's choir: each pillar has a slow voice of its own, and every
## so often they all come in together.
const CHOIR := [[0.0, 14.0, 84.0], [-32.0, 6.0, 66.0], [31.0, 8.0, 72.0], [-56.0, -10.0, 46.0], [56.0, -8.0, 50.0], [-20.0, -22.0, 34.0], [22.0, -22.0, 38.0]]
static func _choir(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_choir_floor", p, 0.0, 1.0, NONE, lift, p.y - 80.0)
	var all := smoothstep(0.86, 0.95, sin(t * 0.3))
	for i in range(7):
		var q := p + Vector2(CHOIR[i][0], -float(CHOIR[i][1])) * V
		var s := maxf(all, sin(t * (0.55 + 0.07 * i) + i * 1.9))
		v.put("vx_wo_choir_%d" % i + ("_lit" if s > 0.25 else ""), q, 0.0, 1.0, NONE, lift + V, q.y)
		v.add_light(q + Vector2(0, 24), lift + float(CHOIR[i][2]) * 0.8, 100.0, Color(1.0, 0.7, 0.32), 0.3 + 1.0 * maxf(s, 0.0))

## Kethmaw's plant, swaying where there is no wind.
static func _mire(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_mire_pool", p, 0.0, 1.0, NONE, lift, p.y - 84.0)
	v.put("vx_wo_mire_plant_%d" % (int(t * 2.4) % 6), p + Vector2(0, -6), 0.0, 1.0, NONE, lift + 2.0 * V, p.y)
	for i in range(3):
		var a := i * TAU / 3.0 + 0.5
		v.add_light(p + Vector2(cos(a) * 76.0, 20.0 + sin(a) * 40.0), lift + 80.0, 120.0, Color(1.0, 0.74, 0.36), 0.8 + 0.15 * sin(t * 1.3 + i))

## Prismhollow's maze: the mirrors turn a little, and one light goes from
## each to the next but two, changing colour every time, until it is home.
static func _maze(v, p: Vector2, lift: float, t: float):
	const R := 56.0 * V
	v.put("vx_wo_maze_floor", p, 0.0, 1.0, NONE, lift, p.y - 130.0)
	var u := fposmod(t, 12.0)
	for i in range(8):
		var a := i * TAU / 8.0
		var q := p + Vector2.from_angle(a) * R
		v.put("vx_wo_maze_pane", q, a + 0.1 * sin(t * 0.5 + i), 1.0, NONE, lift + 2.0 * V, q.y)
		if u > i * 0.7 and u < 9.5 + i * 0.25:
			var from := p + Vector2.from_angle(i * 3 * TAU / 8.0) * R
			var to := p + Vector2.from_angle((i + 1) * 3 * TAU / 8.0) * R
			var mid := (from + to) * 0.5
			v.put("vx_wo_maze_beam_%d" % i, mid, (to - from).angle(), 1.0, NONE, lift + (22.0 + i * 0.5) * V, mid.y)
			v.add_light(mid, lift + 40.0, 70.0, Color.from_hsv(i / 8.0, 0.6, 1.0), 0.9)
	v.add_light(p + Vector2(0, 60), lift + 70.0, 190.0, Color(0.8, 0.85, 1.0), 0.7)

## Warmcomb's bath.
static func _bath(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_bath_pool", p, 0.0, 1.0, NONE, lift, p.y - 84.0)
	v.put("vx_wo_bath_shell_%d" % clampi(int(2.0 + 2.0 * sin(t * 0.7)), 0, 3), p + Vector2(0, -28), 0.0, 1.0, NONE, lift, p.y - 26.0)
	for i in range(8):
		var u := fposmod(t * 0.17 + i * 0.125, 1.0)
		var q := p + Vector2(sin(i * 2.4) * 66.0, 14.0 + 26.0 * cos(i * 1.7))
		v.put("vx_wo_quench_puff", q + Vector2(6.0 * sin(t * 0.6 + i), 0), i * 1.1, 0.8 * sin(u * PI), NONE, lift + 8.0 + 60.0 * u, q.y + 10.0)
	v.add_light(p + Vector2(0, 20), lift + 40.0, 190.0, Color(1.0, 0.8, 0.5), 1.0)

## Gatecomb's arch, and the tea that is always hot.
static func _pact(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_pact_steel", p + Vector2(-31.0 * V, 0), 0.0, 1.0, NONE, lift, p.y)
	v.put("vx_wo_pact_shell", p + Vector2(31.0 * V, 0), 0.0, 1.0, NONE, lift, p.y + 0.2)
	v.put("vx_wo_pact_table", p + Vector2(0, 24), 0.0, 1.0, NONE, lift, p.y + 24.0)
	for i in range(3):
		var u := fposmod(t * 0.3 + i / 3.0, 1.0)
		v.put("vx_wo_quench_puff", p + Vector2(10.0 + 4.0 * sin(t + i), 22.0), i, 0.28 * sin(u * PI), NONE, lift + 27.0 + 26.0 * u, p.y + 26.0)
	v.add_light(p + Vector2(0, 50), lift + 60.0, 170.0, Color(1.0, 0.82, 0.55), 1.0)

## The old Nebula leviathan's skeleton (art/voxel/pipeline/museum.py) on its bed
## of sand, brass rope round it, lit from below at both ends.
const BONES := ["rods_w", "rods_e", "far_fin", "fluke", "tail", "back", "ribs", "neck", "jaw", "skull", "antlers", "near_fin"]
static func _leviathan(v, p: Vector2, lift: float):
	const K := 1.25
	for k in range(3):
		var j: Dictionary = v.sprite("vx_mu_day_stage_%d" % k)
		v.put("vx_mu_day_stage_%d" % k, p + Vector2(float(j.mid) * V * K, 0), 0.0, K, NONE, lift, p.y - 70.0)
	for i in range(BONES.size()):
		var j: Dictionary = v.sprite("vx_mu_bone_" + BONES[i])
		v.put("vx_mu_bone_" + BONES[i], p + Vector2(float(j.mid[0]), -float(j.mid[1])) * V * K, 0.0, K, NONE, lift + 5.0 * V * K, p.y + 30.0 + i * 0.02)
	for s in [-1.0, 1.0]:
		v.add_light(p + Vector2(95.0 * s, 50), lift + 40.0, 170.0, Color(1.0, 0.9, 0.76), 0.6)
