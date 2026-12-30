extends RefCounted
## What an enemy ship does while it winds up an ability (foe_abilities.gd), so
## you learn to read the ship itself: no names on the screen. Each ability has
## a tell of its own on the part of the hull it comes from, in its colour, and
## a sound of its own (SOUND, tools/sound_abilities.py "tell_*") as long as
## the wind-up.
##
##  * rockets: tubes open down both flanks, one rocket after another.
##  * ion: an arc jumps between two prongs at the bow, wider and wider.
##  * overdrive: guns glow hot and the engines flare.
##  * mines: red-blinking mines are pushed out of racks along the stern.
##  * overcharge: a gold net closes round the ship it is about to shield.
##  * torpedo: green plasma is drawn into a swelling ball under the bow.
##  * emp: rings close in on the hull, out of the reach of the pulse.
##  * arc: lightning crawls all over the hull and gropes outward.
##  * lance: light runs up the spine to the bow, down the line it will fire.
##  * broadside: gunports light one by one along the side that faces you.
##  * flak: gold lamps come on in a circle round the hull.
##  * drones: hunters rise off the deck and out to the sides.
##  * gravity: a small black hole opens above the hull.
##  * hook: a claw on a chain swings out ahead of the bow.
##  * ram: a gold plough of shield builds on the bow, engines burn.
##  * thermal: fire licks round the bow and smoke pours off it.
##  * cloak: a violet band sweeps the hull from bow to stern.
##
## Drawn by ability_fx.gd (fx) each frame; no rules in here.

const Energy = preload("res://src/art/energy.gd")
const Blasts = preload("res://src/art/blasts.gd")
const NONE := Energy.NONE
const HEAT := -0.15            # balls of light keep their colour instead of burning white
const SOUND := "tell_%s"

## s: the ship, e: its entry in foeab.winding.
static func draw(fx, v, w: Dictionary, s: Dictionary, e: Dictionary):
	var g = fx.g
	var fe = g.foeab
	var k := str(e.k)
	var col: Color = fx._tone(fe.def(k).col)
	var f: float = clampf(1.0 - float(e.t) / maxf(0.01, float(e.max)), 0.0, 1.0)
	var t: float = fx.clock
	var hull: Array = g.combat_view.hull_of(v, s)
	var nm := str(hull[0])
	var sc := float(hull[1])
	var size: Vector2 = v.size_of(nm) * sc if nm != "" else Vector2(2.2, 1.4) * float(g.abilities._r(s))
	var c: Vector2 = s.p
	var a := float(s.get("a", 0.0))
	var fwd := Vector2.from_angle(a)
	var side := fwd.orthogonal() * -1.0           # the ship's right, local +y
	var L := size.x * 0.5
	var W := size.y * 0.5
	var m := clampf(L / 60.0, 0.95, 1.6)           # how big its parts are
	var top := 6.0 + 7.0 * m                      # over the deck
	var bow := c + fwd * L
	var front := c.y + W + 4.0                    # drawn over the hull
	var lite: bool = fx.lite
	var pulse := 0.5 + 0.5 * sin(t * (14.0 + 26.0 * f))
	match k:
		"rockets":
			for i in range(4):
				var u := clampf(f * 5.0 - i, 0.0, 1.0)
				if u <= 0.0:
					continue
				var y := (1.0 if i % 2 else -1.0) * (W * 0.7 + 4.0 + 9.0 * m * (i / 2))
				var p := c + fwd * (L * (0.05 + 0.3 * u) - (i / 2) * 14.0 * m) + side * y
				Energy.mid(v, "vx_fx_rocket", p, top, a, 0.9 * m, NONE, front)
				Energy.flash(v, p - fwd * 14.0 * m, a + PI, fposmod(t * 9.0 + i * 0.3, 1.0), 0.6 * m, v.energy(col, -0.1), top, front + 1.0)
			v.add_light(c, 18.0, 60.0 + 70.0 * f, col, 0.5 + f)
		"ion":
			var gap := (5.0 + 11.0 * f) * m
			var l := bow + fwd * 7.0 * m - side * gap
			var r := bow + fwd * 7.0 * m + side * gap
			for q in [l, r]:
				Energy.orb(v, q, (2.5 + 3.0 * f) * m, v.energy(col, HEAT), t, top, front)
			for i in range(1 if lite else 2):
				Energy.bolt(v, l, r, v.energy(col, 0.25), int(t * 22.0) + i * 5, 0.4 + 0.3 * f, top, 6.0 * m, front + 1.0)
			v.add_light(bow, 14.0, 50.0 + 60.0 * f, col, 0.8 + 1.2 * f)
		"overdrive":
			for q in _spots(v, nm, "muzzle", c, a, sc, [bow]).slice(0, 4):
				Energy.orb(v, q, (3.0 + 5.0 * f) * m * (0.85 + 0.15 * pulse), v.energy(col, HEAT), t, top * 0.8, front)
			for q in _spots(v, nm, "engine", c, a, sc, [c - fwd * L]).slice(0, 4):
				Energy.exhaust(v, q, a, (0.9 + 1.5 * f) * m, t + q.x, v.energy(col, 0.15), 8.0, front)
			v.add_light(bow, 12.0, 70.0, col, 0.4 + 1.4 * f)
			v.add_light(c - fwd * L, 12.0, 90.0, col, 0.4 + 1.6 * f)
			if not lite and fx.rng.randf() < 0.5 * f:
				fx.puff(c + side * W * fx.rng.randf_range(-0.6, 0.6), top, 0.5, 0.6 * m, col)
		"mines":
			for i in range(3):
				var u := clampf(f * 3.6 - i * 0.8, 0.0, 1.0)
				if u > 0.0:
					var p := c - fwd * L * (0.35 + 0.5 * u - 0.45 * (1 - absi(i - 1))) + side * (i - 1) * (W + 10.0 * m) * u
					var on := fposmod(t * 6.0 + i * 0.33, 1.0) < 0.5
					Energy.mid(v, "vx_fx_mine_on" if on else "vx_fx_mine", p, top, a + i, 0.8 * m * u, NONE, front)
					if on:
						v.add_light(p, 14.0, 46.0 * m, col, 1.3)
		"overcharge":
			var o: Dictionary = fe._ally(w, s)
			Energy.orb(v, c, (4.0 + 8.0 * f) * m, v.energy(col, HEAT), t, top + 6.0, front)
			v.add_light(c, 20.0, 60.0 + 60.0 * f, col, 0.6 + f)
			if not o.is_empty():
				var oh: Array = g.combat_view.hull_of(v, o)
				var ol: float = v.size_of(str(oh[0])).x * float(oh[1]) * 0.5 if str(oh[0]) != "" else g.abilities._r(o) as float
				if o != s:
					fx._sight(v, c, o.p, v.energy(col, 0.1, 0.4 - 0.4 * f), 34.0, 0.7 + 0.4 * f, 420.0)
				Energy.shell(v, o.p, ol * (1.7 - 0.55 * f), v.energy(col, 0.0, 0.9 - 0.45 * f), t, 6.0, (o.p as Vector2).y + 2.0)
		"torpedo":
			var q := bow + fwd * 8.0 * m
			for i in range(3 if lite else 8):
				var u := fposmod(t * 1.9 + i * 0.125, 1.0)
				var ang := i * 2.399 + a
				Energy.loop(v, "comet", q + Vector2.from_angle(ang) * lerpf(46.0, 8.0, u) * m, top, ang + PI, (0.8 - 0.4 * u) * m, t + i, v.energy(col, 0.05, 0.7 * (1.0 - u)), front - 1.0)
			Energy.orb(v, q, (3.0 + 13.0 * f) * m * (0.94 + 0.06 * pulse), v.energy(col, HEAT), t, top, front)
			v.add_light(q, 16.0, 60.0 + 110.0 * f, col, 0.7 + 1.5 * f)
		"emp":
			for i in range(1 if lite else 2):
				var u := fposmod(f * 2.0 + i * 0.5, 1.0)
				Energy.loop(v, "halo", c, 5.0, t * (0.6 + i), lerpf(260.0, L * 0.9, u) / Energy.HALO_R, t, v.energy(col, 0.05, 0.75 - 0.6 * u), c.y - 260.0)
			Energy.orb(v, c, (4.0 + 12.0 * f) * m, v.energy(col, HEAT), t, top + 6.0, front)
			_crawl(v, c, fwd, side, L, W, t, 1 + int(f * 2.0), v.energy(col, 0.1), 0.5 * m, top, front)
			v.add_light(c, 22.0, 90.0 + 140.0 * f, col, (0.5 + 1.6 * f) * (0.6 + 0.4 * pulse))
		"arc":
			_crawl(v, c, fwd, side, L, W, t, 2 + int(f * 3.0), v.energy(col, 0.15), (0.5 + 0.3 * f) * m, top, front)
			var sd := int(t * 15.0)
			for i in range(2 if lite else 3 + int(f * 4.0)):
				var ang := float(hash(sd * 3 + i * 17) % 628) * 0.01
				var o := Vector2.from_angle(ang)
				var from := c + fwd * o.dot(fwd) * L * 0.9 + side * o.dot(side) * W * 0.9
				Energy.bolt(v, from, from + o * (24.0 + 80.0 * f), v.energy(col, 0.1, 0.25), sd + i * 7, 0.45 + 0.25 * f, top, 10.0, front, 6.0)
			v.add_light(c, 20.0, 80.0 + 150.0 * f, col, (0.5 + 1.4 * f) * (0.5 + 0.5 * pulse))
		"lance":
			var locked: bool = float(e.t) <= fe.LANCE_LOCK
			var tint: Color = v.energy(fx.RED if locked else col, HEAT)
			for i in range(5):
				if f * 6.0 > i:
					Energy.orb(v, c + fwd * L * (-0.7 + 0.35 * i), (2.5 + 1.2 * i * f) * m, tint, t + i, top, front + i)
			Energy.orb(v, bow + fwd * 6.0 * m, (3.0 + 9.0 * f) * m * (0.92 + 0.08 * pulse), tint, t, top, front + 6.0)
			v.add_light(bow, 16.0, 70.0 + 130.0 * f, fx.RED if locked else col, 0.6 + 1.8 * f)
		"broadside":
			var n := 6 if size.x > 150.0 else 4
			for i in range(n):
				if f * (n + 1.0) < i:
					continue
				var p := c + fwd * L * lerpf(0.7, -0.7, i / float(n - 1)) + side * (W * 0.8 + 3.0)
				Energy.orb(v, p, (3.0 + 2.0 * f) * m * (0.88 + 0.12 * pulse), v.energy(col, HEAT), t + i, top * 0.7, front)
				Energy.flash(v, p, a + PI * 0.5, 0.0, (0.3 + 0.2 * f) * m, v.energy(col, -0.2), top * 0.7, front + 1.0)
			v.add_light(c + side * W * 1.3, 14.0, 80.0 + 100.0 * f, col, 0.5 + 1.4 * f)
		"flak":
			var n := 8
			for i in range(n):
				if f * (n + 1.0) < i:
					continue
				var q := Vector2.from_angle(TAU * i / n + t * 1.5)
				Energy.orb(v, c + q * (maxf(L, W) + 12.0 * m), (3.0 + 1.5 * pulse) * m, v.energy(col, HEAT), t + i, top, front if q.y > 0.0 else c.y - W)
			v.add_light(c, 20.0, 70.0 + 80.0 * f, col, 0.5 + 0.9 * f)
		"drones":
			for i in range(3):
				var u := clampf(f * 3.4 - i * 0.7, 0.0, 1.0)
				if u > 0.0:
					var p := c + fwd * L * 0.45 * (1 - i) + side * (W + 14.0) * u * (1.0 if i % 2 else -1.0)
					var h := top + 26.0 * u
					Energy.mid(v, "vx_fx_hunter", p, h, a + (i - 1) * 0.9 * u, 1.05, NONE, front + i)
					Energy.orb(v, p, 5.0 * (1.0 - 0.4 * u) * m, v.energy(col, HEAT), t + i, top - 3.0, front - 1.0)
					v.add_light(p, h + 6.0, 60.0, col, 1.2 * u)
		"gravity":
			var h := top + 16.0
			Energy.loop(v, "hole", c, h, t * (2.0 + 4.0 * f), (0.18 + 0.4 * f) * m, t, v.energy(col, 0.0), front)
			for i in range(3 if lite else 8):
				var u := fposmod(t * 1.3 + i * 0.125, 1.0)
				var ang := i * 2.399 + u * 3.0
				Energy.loop(v, "comet", c + Vector2.from_angle(ang) * lerpf(L * 1.3, 12.0, u), h, ang + PI * 0.5 + 0.7, (0.9 - 0.5 * u) * m, t + i, v.energy(col, 0.1, 0.7 * (1.0 - u)), front + 1.0)
			v.add_light(c, 26.0, 100.0 + 100.0 * f, col, 0.6 + 1.4 * f)
		"hook":
			var dir := Vector2.from_angle(float(e.aim) + 0.55 * sin(t * 11.0) * (1.0 - 0.7 * f))
			var tip := bow + dir * (10.0 + 26.0 * f) * m
			Energy.chain(v, bow - fwd * 4.0, tip, v.energy(col, 0.05), top, 4.0)
			Energy.mid(v, "vx_fx_claw", tip, top, dir.angle(), 0.95 * m, NONE, front)
			Energy.orb(v, bow, (3.0 + 4.0 * f) * m, v.energy(col, HEAT), t, top, front + 1.0)
			v.add_light(tip, 14.0, 60.0 + 50.0 * f, col, 0.7 + f)
		"ram":
			Energy.impact(v, c + fwd * L * 0.4, L * 0.95, a, 0.4, v.energy(col, -0.15, 0.6 * (1.0 - f)), 8.0, front)
			for q in _spots(v, nm, "engine", c, a, sc, [c - fwd * L]).slice(0, 4):
				Energy.exhaust(v, q, a, (0.7 + 1.7 * f) * m, t + q.x, v.energy(col, 0.1), 8.0, front)
			v.add_light(bow, 14.0, 60.0 + 90.0 * f, col, 0.6 + 1.3 * f)
			v.add_light(c - fwd * L, 12.0, 80.0, col, 1.2 * f)
		"thermal":
			for i in range(3):
				var q := bow - fwd * (3.0 + 9.0 * (i % 2)) * m + side * (i - 1) * 7.0 * m
				Blasts.flame(v, q, t + i * 0.21, (0.25 + 0.55 * f) * m, i * 2.0, top * 0.5, front + i)
			Energy.orb(v, bow + fwd * 5.0 * m, (3.0 + 7.0 * f) * m, v.energy(col, HEAT), t, top, front + 4.0)
			if not lite and fx.rng.randf() < 0.45:
				fx.puff(bow - fwd * 6.0, top + 10.0, 0.7, 0.7 * m)
			v.add_light(bow, 14.0, 70.0 + 80.0 * f, col, 0.7 + 1.5 * f)
		"cloak":
			var x := lerpf(1.0, -1.0, f)
			for i in range(5):
				var y := (i - 2) * 0.45
				Energy.orb(v, c + fwd * L * x + side * W * y, (4.5 + 1.5 * pulse) * m, v.energy(col, HEAT), t + i, top, front + i)
			if not lite:
				Energy.bolt(v, c + fwd * L * x - side * W, c + fwd * L * x + side * W, v.energy(col, 0.2), int(t * 20.0), 0.5 * m, top, 8.0, front + 6.0)
			v.add_light(c + fwd * L * x, 18.0, 80.0, col, 1.4)

## Lightning over the hull itself.
static func _crawl(v, c: Vector2, fwd: Vector2, side: Vector2, L: float, W: float, t: float, n: int, tint: Color, wd: float, h: float, order: float):
	var sd := int(t * 16.0)
	for i in range(n):
		var r := hash(sd * 7 + i * 31)
		var x := float(r % 200) / 100.0 - 1.0
		var x2 := clampf(x + (0.7 if (r >> 9) % 2 else -0.7), -0.95, 0.95)
		var y := 0.8 if (r >> 12) % 2 else -0.8
		Energy.bolt(v, c + fwd * L * x + side * W * y, c + fwd * L * x2 - side * W * y, tint, sd + i, wd, h, 8.0, order)

## Where a hull has its guns or engines, or `or_else` when its model marks none.
static func _spots(v, nm: String, key: String, c: Vector2, a: float, sc: float, or_else: Array) -> Array:
	var got: Array = v.anchor(nm, key, c, a, sc) if nm != "" else []
	return got if not got.is_empty() else or_else
