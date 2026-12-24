extends RefCounted
## How the wonders of the criminal bases, motherships and war bases move
## (art/wonders.gd says which there are; models: wonders_decks.py). Each is
## drawn from the clock alone: nothing is kept or saved.

const V := 1.5
const NONE := Color(0, 0, 0, 1)

static func draw(v, a: Dictionary, lift: float, t: float) -> bool:
	match str(a.kind):
		"lamptree": _lamptree(v, a.p, lift, t)
		"still": _still(v, a.p, lift, t)
		"dragon": _dragon(v, a.p, lift, t)
		"ride": _ride(v, a.p, lift, t)
		"flame": _flame(v, a.p, lift, t)
		"cannon": _cannon(v, a.p, lift, t)
		"anemone": _anemone(v, a.p, lift, t)
		"drum": _drum(v, a.p, lift, t)
		"prow": _prow(v, a.p, lift, t)
		"organ": _organ(v, a.p, lift, t)
		_: return false
	return true

## Where the lamps hang on the mast (wonders_decks.py ARMS), and their light.
const LAMPS := [[-31, -2, 74, "#4dff8a"], [-19, -9, 58, "#ff4438"], [-6, -12, 84, "#ffd070"], [9, -12, 64, "#c8ecff"], [21, -7, 80, "#6ab4ff"], [32, -2, 60, "#ff9a30"]]

## Gallows Rock: every lamp off a different ship, stirring as if the deck did.
static func _lamptree(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_lamptree_mast", p, 0.0, 1.0, NONE, lift, p.y)
	for i in range(LAMPS.size()):
		var l: Array = LAMPS[i]
		var sway := 1.6 * sin(t * (0.7 + 0.06 * i) + i * 1.9)
		var q := p + Vector2(float(l[0]) + sway, -float(l[1])) * V
		var z := lift + (float(l[2]) - 13.0) * V
		v.put("vx_wo_lamptree_lamp_%d" % i, q, 0.05 * sway, 1.0, NONE, z, p.y + 2.0 + i * 0.1)
		if i != 1 or fmod(t, 1.8) < 0.9:             # the wreck beacon still calls
			v.add_light(q + Vector2(0, 26), z, 74.0, Color(str(l[3])), 0.6)

static func _still(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_still_pot", p, 0.0, 1.0, NONE, lift, p.y)
	v.put("vx_wo_still_brew_%d" % (int(t * 5.0) % 4), p + Vector2(22.0 * V, 0), 0.0, 1.0, NONE, lift + 22.0 * V, p.y + 0.5)
	v.add_light(p + Vector2(22.0 * V, 24), lift + 60.0, 90.0, Color(0.5, 1.0, 0.4), 0.7)
	v.add_light(p + Vector2(-20.0 * V, 36), lift + 16.0, 80.0, Color(1.0, 0.55, 0.2), 0.7 + 0.2 * sin(t * 13.0) * sin(t * 7.1))

## Splitrock's dragon. Every so often somebody's torch goes off in its throat.
static func _dragon(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_dragon_body", p, 0.0, 1.0, NONE, lift, p.y)
	var u := fposmod(t, 9.0)
	var jaw := p + Vector2(0, 31.0 * V)
	if u < 2.2:
		var k := sin(u / 2.2 * PI)
		v.put("vx_wo_dragon_fire_%d" % (int(t * 12.0) % 4), jaw + Vector2(0, 4), 0.0, 0.5 + 0.5 * k, NONE, lift + 70.0 * V, p.y + 40.0)
		v.add_light(jaw + Vector2(0, 14), lift + 80.0 * V, 170.0, Color(1.0, 0.6, 0.25), 1.2 * k)
	v.add_light(p + Vector2(0, 60), lift + 70.0, 130.0, Color(1.0, 0.86, 0.66), 0.5)

## The Last Call's carousel, eight up, still going round for nobody.
static func _ride(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_ride_floor", p, 0.0, 1.0, NONE, lift, p.y - 60.0)
	var a := t * 0.4
	for i in range(8):
		var b := a + i * TAU / 8.0
		var q := p + Vector2.from_angle(b) * 27.0 * V
		v.put("vx_wo_ride_%d" % (i % 4), q, b + PI * 0.5, 1.0, NONE, lift + (6.0 + 2.6 * sin(t * 1.6 + i * PI * 0.5)) * V, q.y)
	v.put("vx_wo_ride_roof", p, a, 1.0, NONE, lift + 8.0 * V, p.y + 0.5)
	for i in range(3):
		v.add_light(p + Vector2.from_angle(a * 2.0 + i * TAU / 3.0) * 46.0 + Vector2(0, 16), lift + 34.0, 80.0, Color(1.0, 0.8, 0.5), 0.6)

## The Concord's flame. One small light goes round it for each ship lost.
static func _flame(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_flame_basin", p, 0.0, 1.0, NONE, lift, p.y)
	v.put("vx_wo_flame_fire_%d" % (int(t * 7.0) % 4), p + Vector2(0, 3), 0.0, 1.0, NONE, lift + 13.0 * V, p.y + 1.0)
	for i in range(9):
		var b := t * 0.045 + i * TAU / 9.0 + 0.12 * sin(i * 5.0)
		var q := p + Vector2(cos(b) * 31.0, sin(b) * 22.5) * V
		v.put("vx_wo_flame_boat", q, b + PI * 0.5 + 0.2 * sin(t * 0.7 + i), 1.0, NONE, lift + (5.0 + 0.4 * sin(t * 1.3 + i * 2.0)) * V, q.y + 1.0)
	v.add_light(p + Vector2(0, 26), lift + 48.0, 170.0, Color(1.0, 0.66, 0.34), 0.75 + 0.12 * sin(t * 9.0) * sin(t * 5.3))

static func _cannon(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_cannon_gun", p, 0.0, 1.0, NONE, lift, p.y)
	var hop := int(t / 7.0) % 3                    # a bird that can't settle on a place
	var at: Vector2 = [Vector2(-14, 36), Vector2(4, 51), Vector2(-30, 41)][hop]
	v.put("vx_wo_cannon_bird_%d" % (1 if fmod(t, 1.7) < 0.3 else 0), p + Vector2(at.x * V, 0), 0.0 if hop != 1 else PI, 1.0, NONE, lift + at.y * V, p.y + 2.0)
	v.add_light(p + Vector2(20, 50), lift + 80.0, 150.0, Color(1.0, 0.95, 0.85), 0.25)

static func _anemone(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_anemone_foot", p, 0.0, 1.0, NONE, lift, p.y - 1.0)
	v.put("vx_wo_anemone_%d" % (int(t * 2.6) % 8), p, 0.0, 1.0, NONE, lift + 24.0 * V, p.y)
	v.add_light(p + Vector2(0, 40), lift + 70.0, 150.0, Color(0.72, 0.6, 1.0), 0.6 + 0.2 * sin(t * 0.8))

## Two on the left, one on the right, a breath: the war base's own pulse.
static func _drum(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_drum_shell", p, 0.0, 1.0, NONE, lift, p.y)
	var u := fposmod(t, 2.4)
	var hit := 0.0
	for s in [[-1.0, [0.0, 0.5]], [1.0, [1.0]]]:
		var near := 9.0
		for b in s[1]:
			var d := fposmod(u - float(b) + 1.2, 2.4) - 1.2        # before the blow, then after it
			near = minf(near, absf(d) * (1.0 if d > 0.0 else 1.8))
			hit = maxf(hit, 1.0 - d * 3.0 if d > 0.0 else 0.0)
		var f := 3 if near < 0.08 else 2 if near < 0.16 else 1 if near < 0.26 else 0
		v.put("vx_wo_drum_arm_%d" % f, p + Vector2(float(s[0]) * 31.0 * V, 0), 0.0 if float(s[0]) < 0.0 else PI, 1.0, NONE, lift + 4.0 * V, p.y + 1.0)
	v.add_light(p + Vector2(0, 30), lift + 70.0, 140.0, Color(1.0, 0.4, 0.34), 0.4 + 0.7 * hit)

static func _prow(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_prow_hull", p, 0.0, 1.0, NONE, lift, p.y)
	v.put("vx_wo_prow_flag_%d" % (int(t * 6.0) % 4), p + Vector2(37.0, -9.0) * V, 0.0, 1.0, NONE, lift + 76.0 * V, p.y + 0.5)
	v.add_light(p + Vector2(0, 64), lift + 60.0, 150.0, Color(1.0, 0.72, 0.45), 0.6)

const PIPES := [[-36, 50], [-28, 62], [-20, 72], [-11, 82], [0, 90], [11, 82], [20, 72], [28, 62], [36, 50]]
const TUNE := [4, 2, 6, 3, 5, 4, 7, 1, 4, 0, 8, 2, 6, 4, 3, 5]

## The organ plays a round of sixteen notes, one pipe at a time and an answer.
static func _organ(v, p: Vector2, lift: float, t: float):
	v.put("vx_wo_organ_case", p, 0.0, 1.0, NONE, lift, p.y)
	var beat := t * 2.4
	for back in range(2):
		var n := int(beat) - back
		var i: int = TUNE[posmod(n, 16)]
		var f := mini(2, back * 2 + int((beat - floorf(beat)) * 2.0))
		var top := lift + (float(PIPES[i][1]) - 3.0) * V
		var q := p + Vector2(float(PIPES[i][0]), -8.0) * V
		v.put("vx_wo_organ_puff_%d" % f, q, 0.0, 1.0, NONE, top, p.y + 0.5)
		v.add_light(q + Vector2(0, 20), top + 10.0, 80.0, Color(0.4, 0.8, 1.0), 0.7 - 0.3 * f)
	v.add_light(p + Vector2(0, 56), lift + 50.0, 130.0, Color(1.0, 0.78, 0.5), 0.5)
