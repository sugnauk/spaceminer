extends RefCounted
## The great pieces of the stations (art/wonders.gd says what a wonder is and
## has their rows in KINDS). Models: art/voxel/pipeline/wonders_stations.py.

const V := 1.5                   # a voxel, world units
const NONE := Color(0, 0, 0, 1)

## Draws the one called a.kind; false if it isn't one of these.
static func draw(v, a: Dictionary, lift: float, t: float) -> bool:
	match str(a.kind):
		"shuttle": _shuttle(v, a.p, lift, t)
		"spire": _spire(v, a.p, lift, t)
		"berg": _berg(v, a.p, lift, t)
		"veil": _veil(v, a.p, lift, t)
		"pendulum": _pendulum(v, a.p, lift, t)
		"flaps": _flaps(v, a.p, lift, t)
		"vault": _vault(v, a.p, lift, t)
		"anchor": _anchor(v, a.p, lift, t)
		"turbine": _turbine(v, a.p, lift, t)
		"cascade": _cascade(v, a.p, lift, t)
		"longship": _longship(v, a.p, lift, t)
		"printer": _printer(v, a.p, lift, t)
		"comb": _comb(v, a.p, lift, t)
		"loom": _loom(v, a.p, lift, t)
		"geode": _geode(v, a.p, lift, t)
		"honey": _honey(v, a.p, lift, t)
		"nautilus": _nautilus(v, a.p, lift, t)
		"lantern": _lantern(v, a.p, lift, t)
		"reeds": _reeds(v, a.p, lift, t)
		"lens": _lens(v, a.p, lift, t)
		"toys": _toys(v, a.p, lift, t)
		"relic": _relic(v, a.p, lift, t)
		"scope": _scope(v, a.p, lift, t)
		_: return false
	return true

## Kepler Reach's first shuttle, held up over its pad. It still idles.
static func _shuttle(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_shuttle_stand", p, 0.0, 1.0, NONE, lift, p.y - 60.0)
	v.put("vx_wo_shuttle_hull", p, 0.0, 1.0, NONE, lift + 38.0 * V, p.y)
	v.add_light(p + Vector2(-6, 20), lift + 104.0, 110.0, Color(1.0, 0.84, 0.55), 0.9)
	v.add_light(p + Vector2(0, 22), lift + 20.0, 120.0, Color(1.0, 0.7, 0.35), 0.8)
	v.add_light(p + Vector2(-96, 4), lift + 78.0, 70.0, Color(0.4, 0.85, 1.0), 0.75 + 0.2 * sin(t * 2.1))

## Ember Verge's glass: the arm goes round it on its rail, stops, and goes on.
static func _spire(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_spire_kiln", p, 0.0, 1.0, NONE, lift, p.y - 70.0)
	v.put("vx_wo_spire_glass", p, 0.0, 1.0, NONE, lift + 11.0 * V, p.y)
	var leg := t / 7.0
	var a := TAU * 0.4 * (floorf(leg) + smoothstep(0.45, 1.0, leg - floorf(leg)))
	var out := sin(a)
	v.put("vx_wo_spire_arm", p, a, 1.0, NONE, lift + 5.0 * V, p.y + (1.0 if out > 0.0 else -1.0))
	v.add_light(p + Vector2(0, 30), lift + 30.0, 130.0, Color(1.0, 0.5, 0.22), 0.45 + 0.1 * sin(t * 5.0) * sin(t * 2.3))
	v.add_light(p + Vector2(0, 30), lift + 110.0, 100.0, Color(1.0, 0.75, 0.5), 0.2)

## Glacier Drift's pillar, cold coming off it.
static func _berg(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_berg_drum", p, 0.0, 1.0, NONE, lift, p.y - 50.0)
	v.put("vx_wo_berg_ice", p, 0.0, 1.0, NONE, lift + 14.0 * V, p.y)
	for i in range(8):
		var u := fposmod(t * 0.09 + i * 0.618, 1.0)
		var a := i * 2.4 + 0.3
		var q := p + Vector2(cos(a) * (50.0 + 34.0 * u), sin(a) * (40.0 + 26.0 * u))
		v.put("vx_wo_quench_puff", q, i + u, 0.55 * sin(PI * u) + 0.12, NONE, lift + lerpf(26.0, 4.0, sqrt(u)), q.y + 2.0)
	v.add_light(p + Vector2(0, 40), lift + 70.0, 170.0, Color(0.45, 0.8, 1.0), 0.75 + 0.15 * sin(t * 0.8))

## Aurora Expanse's curtain of light: eight pictures of one slow sway.
static func _veil(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_veil_basin", p, 0.0, 1.0, NONE, lift, p.y - 60.0)
	v.put("vx_wo_veil_%d" % (int(t * 3.2) % 8), p, 0.0, 1.0, NONE, lift + 4.0 * V, p.y)
	for i in range(3):
		var x := -60.0 + 60.0 * i
		v.add_light(p + Vector2(x, 44), lift + 40.0, 130.0, Color(0.35, 1.0, 0.7).lerp(Color(0.7, 0.4, 1.0), 0.5 + 0.5 * sin(t * 0.4 + i * 1.6)), 0.6)

## Eidolon Rift's pendulum. Every fourth swing it hangs back a moment, and
## nobody has found out why.
static func _pendulum(v, p: Vector2, lift: float, t: float):
	var n := t / 4.4
	var u := n - floorf(n)
	if int(n) % 4 == 3:
		u = clampf(u * 1.35 - 0.12 * smoothstep(0.2, 0.3, u) - 0.23 * smoothstep(0.3, 0.98, u), 0.0, 1.0)
	var f := clampi(roundi(6.0 + 6.0 * cos(u * TAU)), 0, 12)
	v.put("vx_wo_pendulum_sand", p, 0.0, 1.0, NONE, lift, p.y - 64.0)
	v.put("vx_wo_pendulum_back", p, 0.0, 1.0, NONE, lift, p.y - 2.0)
	v.put("vx_wo_pendulum_%d" % f, p, 0.0, 1.0, NONE, lift + 9.0 * V, p.y)
	v.put("vx_wo_pendulum_front", p, 0.0, 1.0, NONE, lift, p.y + 2.0)
	v.add_light(p + Vector2(0, 40), lift + 60.0, 160.0, Color(1.0, 0.86, 0.66), 0.7)
	v.add_light(p + Vector2(40, -40), lift + 20.0, 60.0, Color(0.7, 0.45, 1.0), 0.8)

## Central Free Port's board: between flights it is the sea, with a ship on it.
static func _flaps(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_flaps_frame", p, 0.0, 1.0, NONE, lift, p.y)
	var z := lift + 13.0 * V
	for c in range(20):
		var w := t * 0.4 - c * 0.052 + 0.1 * sin(t * 0.3 + c * 0.3)
		v.put("vx_wo_flaps_%d" % (int(fposmod(w, 1.0) * 12.0) % 12), p + Vector2((-47.5 + c * 5.0) * V, 6.0 * V), 0.0, 1.0, NONE, z, p.y + 8.0)
	var x := 40.0 * sin(t * 0.09)
	var cc := (x + 47.5) / 5.0
	var ph := t * 0.4 - cc * 0.052 + 0.1 * sin(t * 0.3 + cc * 0.3)
	v.put("vx_wo_flaps_ship", p + Vector2(x * V, 8.0 * V), 0.0, 1.0, NONE, z + (2.0 + (5.2 + 2.6 * sin(ph * TAU)) * 5.2) * V, p.y + 9.0)
	v.add_light(p + Vector2(0, 40), lift + 60.0, 170.0, Color(0.7, 0.86, 1.0), 0.5)
	for s in [-1.0, 1.0]:
		v.add_light(p + Vector2(s * 81.0, 40), lift + 100.0, 50.0, Color(1.0, 0.8, 0.45), 0.3)

## Highbank's vault door: nothing behind it, and its works still turn.
static func _vault(v, p: Vector2, lift: float, t: float):
	var c := lift + 54.0 * V
	v.put("vx_wo_vault_door", p, 0.0, 1.0, NONE, lift, p.y)
	v.put("vx_wo_vault_ring_%d" % (int(t * 4.0) % 10), p + Vector2(0, 6.0 * V), 0.0, 1.0, NONE, c - 30.0 * V, p.y + 8.0)
	v.put("vx_wo_vault_wheel_%d" % (int(t * 3.0) % 10), p + Vector2(0, 11.0 * V), 0.0, 1.0, NONE, c - 21.0 * V, p.y + 9.0)
	v.add_light(p + Vector2(0, 50), c, 150.0, Color(1.0, 0.9, 0.72), 0.5)

## Clan Hold's anchor, a lantern swinging from each end of the stock.
static func _anchor(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_anchor_foot", p, 0.0, 1.0, NONE, lift, p.y - 58.0)
	v.put("vx_wo_anchor_iron", p, 0.0, 1.0, NONE, lift + 3.0 * V, p.y)
	for s in [-1.0, 1.0]:
		var q := p + Vector2((s * 24.0 + 7.0) * V + 3.0 * sin(t * 1.4 + s), 4.0)
		v.put("vx_wo_anchor_lamp", q, 0.0, 1.0, NONE, lift + 62.0 * V, p.y + 1.0)
		v.add_light(q + Vector2(0, 26), lift + 96.0, 100.0, Color(1.0, 0.74, 0.4), 0.7 + 0.08 * sin(t * 7.0 + s * 2.0))
	v.add_light(p + Vector2(0, 52), lift + 34.0, 120.0, Color(1.0, 0.78, 0.55), 0.5)

## Anvil's engine: turned over by hand every morning, it never quite stops.
static func _turbine(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_turbine_case", p, 0.0, 1.0, NONE, lift, p.y)
	v.put("vx_wo_turbine_fan_%d" % (int(t * 9.0) % 6), p + Vector2(0, 14.0 * V), 0.0, 1.0, NONE, lift + 11.0 * V, p.y + 2.0)
	v.add_light(p + Vector2(0, 60), lift + 70.0, 150.0, Color(1.0, 0.9, 0.75), 0.6)

## Cinder's ladle, that poured slag for a hundred years.
static func _cascade(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_cascade_pool", p, 0.0, 1.0, NONE, lift, p.y - 10.0)
	v.put("vx_wo_cascade_crane", p + Vector2(20, -34), 0.0, 1.0, NONE, lift, p.y - 60.0)
	var q := p + Vector2(-17.5, -30)
	var z := lift + (58.0 + 1.2 * sin(t * 0.9)) * V
	v.put("vx_wo_cascade_fall_%d" % (3 - int(t * 9.0) % 4), q + Vector2(23, 0), 0.0, 1.0, NONE, lift + 25.0 * V, p.y + 1.0)
	v.put("vx_wo_cascade_ladle", q, PI, 1.0, NONE, z, p.y + 2.0)
	v.add_light(p + Vector2(0, 50), lift + 60.0, 160.0, Color(0.75, 0.92, 1.0), 0.55)
	v.add_light(p + Vector2(84, -10), lift + 130.0, 70.0, Color(1.0, 0.75, 0.4), 0.6)

## Ironwake's clockwork: three plates of sea on cams and a ship that rides them.
static func _longship(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_longship_case", p, 0.0, 1.0, NONE, lift, p.y - 30.0)
	for i in range(3):
		var w := t * 0.9 + i * 2.1
		v.put("vx_wo_longship_wave_%d" % i, p + Vector2(9.0 * sin(w), (-11.0 + 11.0 * i) * V), 0.0, 0.66, NONE, lift + (13.0 + 1.5 * cos(w)) * V, p.y - 12.0 + 12.0 * i)
	var r := t * 0.9 + 1.0
	v.put("vx_wo_longship_%d" % clampi(roundi(4.0 + 4.0 * sin(r)), 0, 8), p + Vector2(0, -5.0 * V), 0.0, 1.0, NONE, lift + (14.0 + 3.0 * cos(r)) * V, p.y - 4.0)
	v.put("vx_wo_longship_crank", p + Vector2(58.0 * V, 0), 0.0, 1.0, NONE, lift + 4.0 * V, p.y + 14.0)
	v.add_light(p + Vector2(0, 54), lift + 70.0, 160.0, Color(1.0, 0.88, 0.7), 0.55)

## Foundry's printer: a ship in nine passes, a rest, and it starts again.
static func _printer(v, p: Vector2, lift: float, t: float):
	var u := fposmod(t / 36.0 + 0.74, 1.0)       # you find a whole ship on it
	var f := clampi(int(u * 11.0), 0, 8)
	var bed := lift + 16.0 * V
	v.put("vx_wo_printer_table", p, 0.0, 1.0, NONE, lift, p.y - 30.0)
	v.put("vx_wo_printer_ship_%d" % f, p, 0.0, 1.0, NONE, bed, p.y)
	var busy := u * 11.0 < 8.0
	var x := 30.0 * sin(t * 1.7) if busy else lerpf(30.0 * sin(t * 1.7), 40.0, 0.9)
	var z := bed + (4.0 + f * 4.7 if busy else 48.0) * V
	v.put("vx_wo_printer_head", p + Vector2(x * V, 0), 0.0, 1.0, NONE, z, p.y + 1.0)
	if busy:
		v.add_light(p + Vector2(x * V, 16), z, 70.0, Color(1.0, 0.6, 0.25), 0.9 + 0.2 * sin(t * 23.0))
	v.add_light(p + Vector2(0, 46), lift + 60.0, 150.0, Color(0.85, 0.93, 1.0), 0.5)

## Vharr Hive's comb: light goes over it in rings, as word goes round a hive.
static func _comb(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_comb_wall", p, 0.0, 1.0, NONE, lift, p.y)
	var beat := fposmod(t * 0.17, 1.0) * 1.7
	for c in range(-4, 5):
		for r in range(9 - absi(c) / 2):
			if (absi(c) == 4 and r in [0, 6]) or (absi(c) == 3 and r == 0):
				continue
			var q := Vector2(c * 10.4, 11.0 + (r + (0.5 if c % 2 != 0 else 0.0) + absi(c) * 0.35) * 9.6)
			var d := q.distance_to(Vector2(6, 38)) / 62.0
			if absf(d - beat) < 0.17 or (c * 7 + r * 5) % 11 == 0:
				v.put("vx_wo_comb_lit", p + Vector2(q.x * V, 4.0 * V), 0.0, 1.0, NONE, lift + (q.y - 3.0) * V, p.y + 4.0)
	v.add_light(p + Vector2(0, 44), lift + 60.0, 150.0, Color(1.0, 0.72, 0.36), 0.55 + 0.25 * sin(t * 1.07))

## Keth's loom. Nobody sits at it.
static func _loom(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_loom_frame", p, 0.0, 1.0, NONE, lift, p.y)
	v.put("vx_wo_loom_cloth_%d" % (5 - int(t * 1.6) % 6), p + Vector2(0, 1.5 * V), 0.0, 1.0, NONE, lift + 17.0 * V, p.y + 2.0)
	var x := 34.0 * sin(t * 1.6 * PI)
	v.put("vx_wo_loom_shuttle", p + Vector2(x * V, 4.0 * V), 0.0, 1.0, NONE, lift + 68.0 * V, p.y + 4.0)
	v.add_light(p + Vector2(0, 46), lift + 56.0, 150.0, Color(0.8, 0.66, 1.0), 0.6)

## Silith's stone: it comes open a little, and closes.
static func _geode(v, p: Vector2, lift: float, t: float):
	var gap := (25.0 + 5.0 * sin(t * 0.45)) * V
	v.put("vx_wo_geode_foot", p, 0.0, 1.0, NONE, lift, p.y - 50.0)
	v.put("vx_wo_geode_left", p + Vector2(-gap, 0), 0.75, 1.0, NONE, lift + 4.0 * V, p.y - 1.0)
	v.put("vx_wo_geode_right", p + Vector2(gap, 0), -0.75, 1.0, NONE, lift + 4.0 * V, p.y - 0.9)
	v.put("vx_wo_geode_heart", p + Vector2(0, 4), t * 0.5, 1.0, NONE, lift + (22.0 + 2.5 * sin(t * 0.8)) * V, p.y + 2.0)
	v.add_light(p + Vector2(0, 30), lift + 60.0, 150.0, Color(0.72, 0.5, 1.0), 0.8 + 0.25 * sin(t * 0.45))

## Broodfall's resin, that takes a day to come down.
static func _honey(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_honey_bowls", p, 0.0, 1.0, NONE, lift, p.y)
	v.put("vx_wo_honey_fall_%d" % (int(t * 2.4) % 4), p, 0.0, 1.0, NONE, lift, p.y + 0.5)
	v.add_light(p + Vector2(0, 50), lift + 60.0, 170.0, Color(1.0, 0.7, 0.3), 0.7 + 0.1 * sin(t * 0.9))

## Vharr Gate's shell: a light walks round it from the mouth to the middle.
static func _nautilus(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_nautilus_shell", p, 0.0, 1.0, NONE, lift, p.y)
	var at := fposmod(t * 2.2, 16.0)
	for k in range(11):
		if absf(k - at) < 0.8:
			var a := -0.35 + k * 0.52
			var r := 35.0 * exp(-0.17 * a)
			v.put("vx_wo_nautilus_lit_%d" % k, p + Vector2((2.0 + r * cos(a) * 0.98) * V, 1.0 * V), 0.0, 1.0, NONE, lift + (47.0 + r * sin(a) - r * 0.42) * V, p.y + 3.0)
			v.add_light(p + Vector2(r * cos(a) * V, 30), lift + (47.0 + r * sin(a)) * V, 70.0, Color(0.8, 0.66, 1.0), 0.5)
	v.add_light(p + Vector2(0, 48), lift + 50.0, 150.0, Color(1.0, 0.8, 0.66), 0.5)

## Haven's lamp: lit on the first shift, and a cart of flowers goes round it.
static func _lantern(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_lantern_foot", p, 0.0, 1.0, NONE, lift, p.y - 62.0)
	v.put("vx_wo_lantern_fire_%d" % (int(t * 7.0) % 4), p + Vector2(0, 14.0 * V), 0.0, 0.85, NONE, lift + 37.0 * V, p.y + 0.5)
	v.put("vx_wo_lantern_lamp", p, 0.0, 1.0, NONE, lift + 12.0 * V, p.y)
	var a := t * 0.16
	var q := p + Vector2(cos(a) * 60.0 * 0.78, sin(a) * 45.0 * 0.78) * V
	v.put("vx_wo_lantern_cart", q, atan2(cos(a) * 45.0, -sin(a) * 60.0), 0.85, NONE, lift + 8.0 * V, q.y)
	for i in range(4):
		var b := t * (0.6 + 0.1 * i) + i * 1.7
		v.put("vx_wo_moon_moth" + ("_f1" if int(t * 9.0 + i) % 2 else ""), p + Vector2(cos(b) * 46.0, sin(b * 1.3) * 20.0 + 14.0), b, 0.8, NONE, lift + 90.0 + 22.0 * sin(t * 0.7 + i * 2.1), p.y + 1.0 + i * 0.01)
	v.add_light(p + Vector2(0, 40), lift + 78.0, 260.0, Color(1.0, 0.72, 0.36), 0.95 + 0.08 * sin(t * 6.1) * sin(t * 2.7))

## Crossroads' reeds: they wake one after another, as if something walked by.
static func _reeds(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_reeds_pool", p, 0.0, 1.0, NONE, lift, p.y - 70.0)
	for i in range(26):
		var r := sqrt((i + 0.5) / 26.0) * 0.8
		var a := i * 2.39996
		var q := p + Vector2(cos(a) * 60.0 * r, sin(a) * 44.0 * r) * V
		var wake := sin(t * 1.1 - cos(a) * r * 3.4 - i * 0.05) > 0.35
		var k := 2 if r < 0.35 else (1 if r < 0.6 else 0)
		v.put("vx_wo_reeds_%d" % k + ("_lit" if wake else ""), q, i * 1.3 + 0.18 * sin(t * 0.7 + i), 1.0, NONE, lift + 5.0, q.y)
		if wake and i % 5 == 0:
			v.add_light(q + Vector2(0, 16), lift + 74.0, 80.0, [Color(1.0, 0.84, 0.5), Color(1.0, 0.45, 0.75), Color(0.7, 0.5, 1.0)][k], 0.55)
	v.add_light(p + Vector2(0, 56), lift + 30.0, 150.0, Color(0.8, 0.7, 1.0), 0.45)

## The Narrows' lens: it goes round, and its light goes round the floor.
static func _lens(v, p: Vector2, lift: float, t: float):
	var a := t * 0.42
	v.put("vx_wo_lens_foot", p, 0.0, 1.0, NONE, lift, p.y - 40.0)
	v.put("vx_wo_lens_glass", p, a, 1.0, NONE, lift + 26.0 * V, p.y)
	v.add_light(p + Vector2(0, 30), lift + 96.0, 120.0, Color(1.0, 0.9, 0.65), 0.7)
	for i in range(4):
		for d in [120.0, 210.0]:
			v.add_light(p + Vector2.from_angle(a + i * PI * 0.5) * Vector2(d, d * 0.9), lift + 26.0, 74.0, Color(1.0, 0.9, 0.62), 0.6)

## Abandoned Works' toy line: a block goes under the press, a toy comes out
## and rides round to the packing shed.
static func _toys(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_toys_line", p, 0.0, 1.0, NONE, lift, p.y)
	var step := t * 0.28
	for i in range(9):
		var n := step - i
		var u := fposmod(n / 9.0, 1.0)              # once round; the press is a quarter in, the shed three
		var lap := floori(n / 9.0)
		var s := fposmod(n, 1.0)
		u += (smoothstep(0.35, 1.0, s) - s) / 9.0
		var a := PI * 1.5 - u * TAU                 # from the back, over the west, the front, the east
		var q := p + Vector2(cos(a) * 63.0, sin(a) * 48.0) * 0.785 * V
		var k := 0 if u < 0.25 else 1 + posmod(i + lap, 3)
		v.put("vx_wo_toys_toy_%d" % k, q, 0.0, 1.0 if u > 0.26 else 0.8, NONE, lift + 14.0 * V, q.y + (2.0 if q.y > p.y else -80.0))
	var hit := fposmod(step - 0.25 * 9.0, 1.0)
	v.put("vx_wo_toys_press", p + Vector2(-63.0 * 0.785 * V, 0), 0.0, 1.0, NONE, lift + (24.0 + 9.0 * smoothstep(0.0, 0.3, hit) * (1.0 - smoothstep(0.85, 1.0, hit))) * V, p.y + 3.0)
	v.add_light(p + Vector2(0, 60), lift + 60.0, 160.0, Color(1.0, 0.85, 0.6), 0.6)
	v.add_light(p + Vector2(75, 24), lift + 50.0, 60.0, Color(1.0, 0.5, 0.4), 0.7)

## Pale Reach's stone. It was found floating, and it still does.
static func _relic(v, p: Vector2, lift: float, t: float):
	var z := lift + (17.0 + 2.6 * sin(t * 0.6)) * V
	v.put("vx_wo_relic_plate", p, 0.0, 1.0, NONE, lift, p.y - 60.0)
	v.put("vx_wo_relic_stone", p, 0.22 * sin(t * 0.21), 1.0, NONE, z, p.y)
	for i in range(7):
		var a := t * 0.24 + i * TAU / 7.0
		var q := Vector2(cos(a) * 30.0, sin(a) * 24.0) * V
		v.put("vx_wo_relic_chip", p + q, a * 2.0 + i, 0.7 + 0.12 * (i % 3), NONE, z + (30.0 + 9.0 * sin(i * 2.4 + t * 0.4)) * V, p.y + (1.0 if q.y > 0.0 else -1.0) * (1.0 + 0.01 * i))
	v.add_light(p + Vector2(0, 26), lift + 34.0, 150.0, Color(0.4, 1.0, 0.92), 0.7 + 0.2 * sin(t * 0.6))

## Farwatch's telescope: finds a star, looks a while, finds the next.
static func _scope(v, p: Vector2, lift: float, t: float):
	const STARS := [-0.35, -0.9, -2.3, -2.75, -1.9, 0.2]
	var n := t / 9.0
	var i := int(n)
	var a: float = lerpf(STARS[i % 6], STARS[(i + 1) % 6], smoothstep(0.6, 1.0, n - i))
	v.put("vx_wo_scope_floor", p, 0.0, 1.0, NONE, lift, p.y - 72.0)
	v.put("vx_wo_scope_mount", p, 0.0, 1.0, NONE, lift + 7.0 * V, p.y)
	v.put("vx_wo_scope_tube", p, a, 1.0, NONE, lift + 41.0 * V, p.y + 1.0)
	v.add_light(p + Vector2(0, 50), lift + 50.0, 170.0, Color(1.0, 0.88, 0.68), 0.55)
	v.add_light(p + Vector2.from_angle(a) * 70.0, lift + 130.0, 60.0, Color(0.6, 0.8, 1.0), 0.6)
