extends RefCounted
## How ship abilities look: yours (abilities.gd), the enemy's
## (foe_abilities.gd) and the ultimates (ultimates.gd), all as voxel models on the ships' own
## layer. Those modules keep the rules, the clocks and the lists of effects;
## this file only turns them into models each frame (draw_voxel, called by
## art/voxel_world.gd). The models are the energy kit (art/energy.gd) and the
## fires of the ship explosions (art/blasts.gd), in each ability's colour.
##
## What a list entry becomes:
##  * ring: a wall of plasma (crown) if it has a height, a rolling ring of
##    fire if it is thick, a pressure wave if it is thin; one that closes in
##    runs the ring backwards.
##  * burst: a ball of plasma, or a pressure wave when it is over WAVE_R.
##  * dome, bolt, beam, shard, spark, puff, ghost: the model of that name.
## Words, damage numbers and the lance's lane stay flat so they read well.

const Energy = preload("res://src/art/energy.gd")
const Blasts = preload("res://src/art/blasts.gd")
const Tells = preload("res://src/flight/foe_tells.gd")   # their wind-ups
const NONE := Energy.NONE
const WAVE_R := 130.0
const RED := Color("#ff4030")
const MAX_SPARKS := 110
const MAX_PUFFS := 60

var g
var rng := RandomNumberGenerator.new()
var sparks: Array = []       # {p, v, t, max, col}
var puffs: Array = []        # {p, h, t, max, sc, col}: col null for plain smoke
var last := -1.0
const BOSS_SHELL := Color("#6fb4ff")
var clock := 0.0
## Zoomed far out, or with this many effects going at once, small parts are
## left out: chips, smoke, the comets round a well, the cage of a wind-up.
const LITE_ZOOM := 0.55
const LITE_N := 26
var lite := false

func _init(game):
	g = game
	rng.seed = 7171

func clear():
	sparks.clear()
	puffs.clear()

## A chip of energy that flies off and burns out.
func spark(p: Vector2, v: Vector2, life: float, col: Color):
	if not g.smoke and sparks.size() < MAX_SPARKS:
		sparks.append({"p": p, "v": v, "t": life, "max": life, "col": col})

func puff(p: Vector2, h: float, life: float, sc: float, col = null):
	if not g.smoke and puffs.size() < MAX_PUFFS:
		puffs.append({"p": p, "h": h, "t": life, "max": life, "sc": sc, "col": col})

# ---------------------------------------------------------------- frame

func draw_voxel(v, w: Dictionary):
	var now := float(g.time)
	var dt := clampf(now - last, 0.0, 0.1) if last >= 0.0 else 0.0
	last = now
	clock = now
	var ab = g.abilities
	var fe = g.foeab
	lite = float(g.zoom) < LITE_ZOOM or ab.rings.size() + ab.domes.size() * 2 + ab.wells.size() * 2 + ab.arcs.size() / 3.0 \
		+ fe.winding.size() + fe.flak.size() * 2 + fe.wells.size() * 2 + fe.shell.size() + fe.shots.size() / 2.0 > LITE_N
	_step(dt)
	_abilities(v, w)
	_foes(v, w)
	_ults(v, w)
	for e in ([] if lite else sparks):
		if g.drawer.visible(e.p, 20.0):
			var k := float(e.t) / float(e.max)
			Energy.mid(v, "vx_fx_spark", e.p, 8.0 + 14.0 * sin(k * PI), k * 9.0 + e.p.x, 0.45 + 0.75 * k, v.energy(e.col, 0.0, 1.0 - k if k < 0.3 else 0.0), e.p.y + 8.0)
	for e in ([] if lite else puffs):
		if g.drawer.visible(e.p, 30.0):
			Energy.puff(v, e.p, 1.0 - float(e.t) / float(e.max), float(e.sc), v.energy(e.col) if e.col != null else NONE, float(e.h), e.p.y - 2.0)

func _step(dt: float):
	for arr in [sparks, puffs]:
		for i in range(arr.size() - 1, -1, -1):
			var e: Dictionary = arr[i]
			e.t = float(e.t) - dt
			if float(e.t) <= 0.0:
				arr.remove_at(i)
			elif e.has("v"):
				e.p = (e.p as Vector2) + (e.v as Vector2) * dt
				e.v = (e.v as Vector2) * pow(0.2, dt)

# -------------------------------------------------------------- pieces

## Fades: how far a model has come apart when k (1 to 0) of its life is left.
static func _melt(k: float) -> float:
	return clampf(1.0 - k, 0.0, 0.97)

func _ring(v, e: Dictionary):
	var u := 1.0 - float(e.t) / float(e.max)
	var r0 := float(e.r0)
	var r1 := float(e.r1)
	var p: Vector2 = e.p
	if not g.drawer.visible(p, maxf(r0, r1)):
		return
	var col := _tone(e.col)
	var sd := p.x * 0.013 + r1
	if r1 < r0:
		Blasts.burn(v, "ring", p, 1.0 - u, r0, sd, 0.0, p.y - r0 * 0.4, v.energy(col, 0.0, 0.25 * u))
	elif float(e.get("h", 0.0)) > 0.0 and float(e.w) >= 4.0:
		Blasts.burn(v, "crown", p, u, r1, sd, 0.0, p.y - r1 * 0.4, v.energy(col))
	elif float(e.w) >= 5.0:
		Blasts.burn(v, "ring", p, u, r1, sd, 0.0, p.y - r1 * 0.4, v.energy(col))
	else:
		g.blasts.wave(p, r1 * 1.1, u, col, sd)

func _burst(v, e: Dictionary):
	var u := 1.0 - float(e.t) / float(e.max)
	var r := float(e.r)
	var p: Vector2 = e.p
	if not g.drawer.visible(p, r):
		return
	var col := _tone(e.col)
	var kind := str(e.get("kind", ""))
	if kind == "" and r > WAVE_R:
		g.blasts.wave(p, r, u, col, p.x * 0.01)
		return
	# on your own hull it blooms behind you, so you never lose your ship
	var own := p.distance_to(g.S.player) < 6.0
	var h := 6.0 if kind == "" else 0.0
	Blasts.burn(v, kind if kind != "" else ("pop" if r < 24.0 else "ball"), p, u, r * (1.0 if kind != "" else 0.85), p.x, h, p.y - 2.0 if own else p.y + 6.0, v.energy(col))
	v.add_light(p, 14.0, r * 2.5, col, 1.6 * (1.0 - u))

## A colour an energy model can carry: a pale one is pushed off white (the
## ramp whitens the hot parts by itself).
static func _tone(c: Color) -> Color:
	if c.s < 0.12:
		return Color.from_hsv(0.55, 0.5, 1.0)
	# yellows burn gold, or their shadows turn the colour of mud
	return Color.from_hsv(0.1 if c.h > 0.1 and c.h < 0.19 else c.h, maxf(c.s, 0.6), c.v)

## Shots of light nose to tail along a line from a to b: where a beam will go.
func _sight(v, a: Vector2, b: Vector2, tint: Color, gap := 60.0, sc := 0.8, speed := 420.0):
	var d := a.distance_to(b)
	var dir := (b - a) / maxf(d, 1.0)
	var x := fposmod(clock * speed, gap)
	while x < d:
		var p := a + dir * x
		if g.drawer.visible(p, 30.0):
			Energy.mid(v, "vx_fx_round", p, 8.0, dir.angle(), sc, tint, p.y - 4.0)
		x += gap

## Energy winding up on a hull of half length r at p: a cage of plasma closes
## in on it, lightning licks across, and a ball swells at c.
func _wind(v, p: Vector2, r: float, c: Vector2, f: float, col: Color, ball: float, up := 0.0):
	if lite and r < 60.0:
		Energy.orb(v, c, maxf(ball, 5.0 + 6.0 * f), v.energy(col, 0.15 * f), clock, 9.0 + up, c.y + 4.0)
		return
	Energy.shell(v, p, r * (1.6 - 0.55 * f), v.energy(col, -0.15, 0.85 - 0.4 * f), clock * (1.0 + 2.0 * f), 6.0 + up, p.y + 2.0)
	var sd := int(clock * 16.0)
	for i in range(1 + int(f * 3.0)):
		var a := float(hash(sd * 7 + i) % 628) * 0.01
		var o := Vector2.from_angle(a) * r * 1.3
		Energy.bolt(v, p + o, p + o.rotated(0.9 + f) * 0.9, v.energy(col, -0.1), sd + i, 0.4 + 0.25 * f, 8.0 + up, 14.0, p.y + 3.0)
	if ball > 1.0:
		Energy.orb(v, c, ball * (0.92 + 0.08 * sin(clock * 30.0)), v.energy(col, 0.15 * f), clock, 9.0 + up, c.y + 4.0)
		v.add_light(c, 14.0, ball * 9.0, col, 0.6 + 1.2 * f)

## A gravity well: a black hole with a burning disc, and matter falling in.
func _well(v, p: Vector2, r: float, u: float, col: Color):
	if not g.drawer.visible(p, r * 1.2):
		return
	var open := smoothstep(0.0, 0.12, u)
	Energy.loop(v, "hole", p, 16.0, clock * (1.2 + 2.0 * u), (r * 0.62) / Energy.HOLE_R * open * (1.0 - 0.25 * u), clock, v.energy(col, -0.15), p.y - r)
	for i in range(3 if lite else 10):
		var k := fposmod(clock * (0.7 + 0.5 * u) + i * 0.1, 1.0)
		var a := i * 2.399 + k * 3.0 + clock * 0.4
		var rr := lerpf(r * 1.05, r * 0.2, k)
		var q := p + Vector2.from_angle(a) * rr
		Energy.loop(v, "comet", q, 12.0, a + PI * 0.5 + 0.7, 1.1 - 0.6 * k, clock + i, v.energy(col, 0.1, 0.7 * (1.0 - smoothstep(0.0, 0.25, k))), q.y - r * 0.5)
	for i in range(2):
		g.blasts.wave(p, r * 1.1, fposmod(-clock * 0.7 - i * 0.5, 1.0), Color(col.darkened(0.35)), float(i))
	v.add_light(p, 20.0, r * 1.2, col, 1.4)

## The Thermal Lance: a roaring jet of fire.
func _jet(v, a: Vector2, b: Vector2, r: float, col: Color, k: float):
	Energy.beam(v, a, b, v.energy(col, 0.05, _melt(minf(1.0, k + 0.05))), clock, r * (0.9 + 0.1 * sin(clock * 47.0)), 8.0, "jet", a.y + 3.0)
	Energy.flash(v, a, (b - a).angle(), fposmod(clock * 9.0, 1.0), r / 11.0, v.energy(col, 0.1), 8.0, a.y + 4.0)
	for i in range(4):
		v.add_light(a.lerp(b, (i + 0.5) / 4.0), 14.0, 110.0, col, 1.3 * k)

## One hologram of a hull.
func _ghost(v, name: String, p: Vector2, a: float, sc: float, col: Color, k: float, heat := 0.0):
	v.put(name, p, a, sc, v.energy(col, heat, _melt(k)), 0.0, p.y - 3.0)

## Fires on a burning hull.
func _burning(v, p: Vector2, r: float, id: int, k: float, up: float):
	for i in range(3):
		var o := Vector2.from_angle(float(id) * 1.7 + i * 2.1) * r * 0.5
		Blasts.flame(v, p + o, clock + i * 0.21, clampf(r / 26.0, 0.35, 1.6) * k, i * 2.0, up + 6.0, p.y + 4.0 + i)
	v.add_light(p, 12.0, r * 3.0, Color(1.0, 0.5, 0.15), 0.9 * k)

## Engines caught in an ion net: a cage of plasma that crackles.
func _net(v, p: Vector2, r: float, k: float, col: Color, up := 0.0):
	Energy.shell(v, p, r, v.energy(col, 0.0, 0.35 + 0.6 * (1.0 - k)), clock, 4.0 + up, p.y + 2.0)
	var sd := int(clock * 14.0) + int(r)
	var a := float(hash(sd) % 628) * 0.01
	Energy.bolt(v, p + Vector2.from_angle(a) * r, p + Vector2.from_angle(a + 2.4) * r, v.energy(col, 0.2), sd, 0.5, 6.0 + up, r * 0.6, p.y + 3.0)

## What the abilities launch, yours and theirs. warn: it is coming for you.
func _shot(v, kind: String, p: Vector2, vel: Vector2, col: Color, e: Dictionary, warn := false):
	if not g.drawer.visible(p, 60.0):
		return
	var a := vel.angle() if vel.length() > 1.0 else float(g.S.facing)
	var back := -Vector2.from_angle(a)
	match kind:
		"torp":
			Energy.loop(v, "comet", p + back * 16.0, 10.0, a, 1.35, clock, v.energy(col), p.y - 1.0)
			Energy.orb(v, p, 11.0 + 1.5 * sin(clock * 22.0), v.energy(col, 0.1), clock, 10.0, p.y + 1.0)
			if rng.randf() < 0.5:
				puff(p + back * 18.0, 10.0, 0.6, 0.7, col)
			v.add_light(p, 14.0, 90.0, col, 1.5)
			if warn:
				Energy.mid(v, "vx_fx_reticle", p, 6.0, clock * 3.0, 0.75 + 0.08 * sin(clock * 12.0), v.energy(RED, 0.1), p.y - 2.0)
		"grav":
			Energy.loop(v, "hole", p, 12.0, clock * 4.0, 0.4, clock, v.energy(col, 0.05), p.y + 1.0)
			Energy.loop(v, "comet", p + back * 20.0, 12.0, a, 1.1, clock, v.energy(col, -0.1), p.y - 1.0)
			v.add_light(p, 14.0, 80.0, col, 1.2)
		"ion":
			Energy.loop(v, "comet", p + back * 12.0, 8.0, a, 1.0, clock, v.energy(col, 0.1), p.y)
			var sd := int(clock * 20.0)
			var o := Vector2.from_angle(float(hash(sd) % 628) * 0.01) * 14.0
			Energy.bolt(v, p + o, p - o, v.energy(col, 0.2), sd, 0.4, 8.0, 6.0, p.y + 1.0)
			v.add_light(p, 12.0, 60.0, col, 1.2)
		"drone":
			Energy.mid(v, "vx_fx_hunter", p, 14.0, a, 0.8, NONE, p.y)
			Energy.exhaust(v, p + back * 12.0, a, 0.8, clock + float(e.get("spin", 0.0)), v.energy(col, 0.1), 14.0, p.y - 0.5)
			if rng.randf() < 0.25:
				puff(p + back * 20.0, 14.0, 0.4, 0.45)
			v.add_light(p, 16.0, 45.0, col, 0.8)
		"mine":
			var ph := fposmod(clock * 1.25 + float(e.get("blink", float(e.get("id", 0)) * 0.13)), 1.0)
			var on := ph < 0.35
			Energy.mid(v, "vx_fx_mine_on" if on else "vx_fx_mine", p, 5.0 + 2.0 * sin(clock * 2.0 + p.x), clock * 0.5 + p.x, 0.8, NONE, p.y)
			if on:
				v.add_light(p, 14.0, 50.0, col, 1.2)
			# its trip range, felt as a pulse
			if float(e.get("age", 1.0)) > 0.6:
				g.blasts.wave(p, 60.0, ph, Color(col.darkened(0.45)), p.x)
		"shell":
			Energy.mid(v, "vx_fx_round", p + back * 8.0, 8.0, a, 1.15, v.energy(col, 0.1), p.y)
			v.add_light(p, 10.0, 40.0, col, 0.7)
		"wing":
			Energy.mid(v, "vx_fx_wing", p, 16.0, a, 0.72, NONE, p.y)
			for s in [-1.0, 1.0]:
				Energy.exhaust(v, p + back * 9.0 + back.orthogonal() * 9.5 * s, a, 0.55, clock + s, v.energy(col, 0.1), 16.0, p.y - 0.5)
			v.add_light(p + back * 10.0, 16.0, 40.0, col, 0.6)

# ---------------------------------------------------------- your abilities

func _abilities(v, w: Dictionary):
	var ab = g.abilities
	var me: Vector2 = g.S.player
	var face := float(g.S.facing)
	var nose := Vector2.from_angle(face)
	var mr: float = ab._me_r()
	var hull: String = g.vworld.hull_name()
	var hsc: float = g.vworld.hull_scale()
	if not ab.charging.is_empty():
		var k: String = ab.charging.k
		var col := _tone(ab.def(k).col)
		var f := 1.0 - float(ab.charging.t) / maxf(0.01, float(ab.charging.max))
		if k == "siege_shot":
			_siege_wind(v, me, nose, mr, f, col)
		elif k in ["lance_shot", "thermal_lance", "plasma_torpedo", "gravity_well"]:
			var c := me + nose * mr * 0.95
			_wind(v, me, mr * 0.9, c, f, col, 4.0 + 11.0 * f)
			if k == "lance_shot":
				_sight(v, c, me + nose * ab.LANCE_LEN, v.energy(col, 0.0, 0.7 - 0.6 * f), 64.0, 0.5 + 0.4 * f, 500.0 + 900.0 * f)
		else:
			# the reactor itself: it burns under the hull
			_wind(v, me, mr, me, f, col, 0.0)
			Energy.orb(v, me, mr * (0.3 + (0.55 if k == "nova_burst" else 0.45) * f), v.energy(col, 0.2 * f), clock, 2.0, me.y - 2.0)
			v.add_light(me, 24.0, mr * 4.0, col, 2.0 * f)
	if ab.overcharge_t > 0.0:
		var col := _tone(ab.def("shield_overcharge").col)
		Energy.shell(v, me, mr * 1.12 + sin(clock * 9.0) * 1.2, v.energy(col, 0.05, 0.3 + 0.65 * (1.0 - minf(1.0, float(ab.overcharge_t) / 0.5))), clock, 6.0, me.y + 2.0)
		v.add_light(me, 26.0, mr * 3.0, col, 0.9)
	if ab.chorus_t > 0.0:
		_chorus(v, w, me, mr, ab)
	for e in ab.bursts:
		_burst(v, e)
	for e in ab.rings:
		_ring(v, e)
	for e in ab.domes:
		if g.drawer.visible(e.p, float(e.r1)):
			Blasts.burn(v, "dome", e.p, 1.0 - float(e.t) / float(e.max), float(e.r1), e.p.x, 0.0, e.p.y - float(e.r1) * 0.35, v.energy(_tone(e.col), -0.25, 0.4))
	for e in ab.arcs:
		var k := float(e.t) / float(e.max)
		var d: float = (e.a as Vector2).distance_to(e.b)
		Energy.bolt(v, e.a, e.b, v.energy(_tone(e.col), -0.2, _melt(minf(1.0, k * 2.0))), int(e.seed) % 9973 + int(clock * 16.0), clampf(0.3 + 0.2 * float(e.w), 0.4, 1.2), 6.0, minf(48.0, d * 0.2), maxf(e.a.y, e.b.y) + 4.0)
		v.add_light((e.a as Vector2).lerp(e.b, 0.5), 20.0, 60.0 + d * 0.4, Color(e.col, 1.0), 1.2 * k)
	for e in ab.beams:
		_beam(v, e)
	for rk in ab.rockets:
		if float(rk.wait) > 0.0 or not g.drawer.visible(rk.p, 40.0):
			continue
		var a: float = (rk.v as Vector2).angle()
		var h := float(rk.get("h", 0.0))
		Energy.mid(v, "vx_fx_rocket", rk.p, h, a, 0.8, NONE, rk.p.y + h)
		Energy.exhaust(v, rk.p - Vector2.from_angle(a) * 11.0, a, 1.0, clock + rk.p.x, NONE, h, rk.p.y + h - 0.5)
		v.add_light(rk.p, h, 45.0, Color(1.0, 0.6, 0.25), 0.9)
	for e in ab.ghosts:
		_ghost(v, hull, e.p, float(e.a), hsc, e.get("col", Color(0.4, 0.85, 1.0)), float(e.t) / 0.35)
	_attack(v, w, me, nose, mr)
	_support(v, w, me, mr, hull)
	# torn plates from a hull, or glowing splinters of a shield
	for sh in ab.shards:
		if not g.drawer.visible(sh.p, 60.0):
			continue
		var k := float(sh.t) / float(sh.max)
		var col: Color = sh.col
		var i := int(float(sh.sz) * 100.0)
		if col.v > 0.9:
			Energy.mid(v, "vx_fx_spark", sh.p, float(sh.z), float(sh.sp), float(sh.sz) * 0.42, v.energy(col, 0.0, _melt(minf(1.0, k * 2.5))), sh.p.y + float(sh.z))
		else:
			Blasts.plate(v, i, sh.p, float(sh.sp), float(sh.sz) * 0.075 * minf(1.0, k * 4.0), float(sh.z), sh.p.y + float(sh.z))
	# stunned ships: stars circle over them, and lightning if it was an EMP
	for id in ab.stun:
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty() or not g.drawer.visible(s.p, 80.0):
			continue
		var r: float = ab._r(s) * 1.3
		var up: float = ab.lift(s)
		var gold: Color = v.energy(Color("#ffd84a"), 0.1)
		for i in range(3):
			var a := clock * 4.0 + i * TAU / 3.0
			var o := Vector2.from_angle(a) * r
			Energy.mid(v, "vx_fx_star", s.p + o, r * 0.9 + up + 6.0, clock * 3.0 + i, 0.7, gold, s.p.y + o.y * 0.3 + 4.0)
		if ab.emp.has(id):
			var sd := int(id) * 31 + int(clock * 16.0)
			var a := float(hash(sd) % 628) * 0.01
			Energy.bolt(v, s.p + Vector2.from_angle(a) * r, s.p + Vector2.from_angle(a + 2.0) * r, v.energy(Color("#a878ff"), 0.15), sd, 0.5, 8.0 + up, r * 0.5, s.p.y + 3.0)

## A beam that has fired: the lance, or a thin line of rounds.
## The coil gun winding up: lightning jumps from hoop to hoop, faster and
## nearer the muzzle, and the line it will fire down lights up.
func _siege_wind(v, me: Vector2, nose: Vector2, mr: float, f: float, col: Color):
	var ab = g.abilities
	var tip := me + nose * mr * 0.95
	Energy.orb(v, tip, 5.0 + 17.0 * f, v.energy(col, 0.35 * f), clock, 3.0, tip.y + 8.0)
	v.add_light(tip, 20.0, 90.0 + 160.0 * f, col, 2.2 * f)
	_sight(v, tip, tip + nose * ab.SIEGE_LEN, v.energy(col, 0.0, 0.75 - 0.6 * f), 80.0, 0.6 + 0.6 * f, 400.0 + 1500.0 * f)
	var side := nose.orthogonal() * mr * 0.2
	for i in range(1 + int(f * 5.0)):
		var a := me + nose * mr * (-0.15 + 0.18 * i)
		var s := 1.0 if (int(clock * 22.0) + i) % 2 == 0 else -1.0
		Energy.bolt(v, a + side * s, a + nose * mr * 0.18 - side * s, v.energy(col, 0.25), i * 31 + int(clock * 22.0), 0.45 + 0.4 * f, 26.0, 9.0, a.y + 30.0)
		v.add_light(a, 26.0, 60.0 + 60.0 * f, col, 1.3 * f)

## Its shell: a white-hot slug, the fire it leaves down its path, rings of
## pressure where it broke through, and the gun's own blast.
func _siege_shot(v, e: Dictionary, k: float):
	var a: Vector2 = e.a
	var b: Vector2 = e.b
	var col := _tone(e.col)
	var dir := (b - a).normalized()
	var ln := a.distance_to(b)
	var u := 1.0 - k
	var at := minf(1.0, u * 3.0)
	var p := a + dir * ln * at
	var wd := float(e.w)
	Energy.beam(v, a, p, v.energy(col, 0.25 * k, _melt(minf(1.0, k * 1.5))), clock, wd * (0.35 + 1.5 * k * k), 10.0, "jet", a.y + 3.0)
	if at < 1.0:
		Energy.mid(v, "vx_fx_round", p, 14.0, dir.angle(), 3.4, v.energy(Color("#fff0dc"), 0.3), p.y + 12.0)
		v.add_light(p, 16.0, 260.0, col, 2.6)
	if u < 0.55:
		Blasts.burn(v, "crown", a, u / 0.55, 110.0, dir.angle(), 8.0, a.y + 6.0, v.energy(col, 0.1))
		Energy.flash(v, a, dir.angle(), minf(1.0, u * 3.0), wd / 4.0, v.energy(col, 0.3), 10.0, a.y + 8.0)
	for i in range(5):
		var x := 0.1 + i * 0.2
		var w := (u - x / 3.0) / 0.6
		if w > 0.0 and w < 1.0:
			g.blasts.wave(a + dir * ln * x, 130.0 - i * 10.0, w, col, float(i))
	for i in range(7):
		v.add_light(a.lerp(p, (i + 0.5) / 7.0), 16.0, 150.0, col, 1.8 * k)

func _beam(v, e: Dictionary):
	var k := float(e.t) / float(e.max)
	if str(e.get("kind", "")) == "siege":
		_siege_shot(v, e, k)
		return
	var col := _tone(e.col)
	var wd := float(e.w)
	var a: Vector2 = e.a
	var b: Vector2 = e.b
	if wd < 2.0:
		# a drone's gun: one round on its way
		var p := a.lerp(b, 1.0 - k)
		if g.drawer.visible(p, 30.0):
			Energy.mid(v, "vx_fx_round", p, 14.0, (b - a).angle(), 0.9, v.energy(col, 0.1), p.y + 6.0)
		return
	if wd < 5.0:
		Energy.beam(v, a, b, v.energy(col, 0.0, _melt(k)), clock, 5.0, 8.0, "beam", a.y + 2.0)
		return
	Energy.beam(v, a, b, v.energy(col, 0.2 * k, _melt(minf(1.0, k * 1.8))), clock, wd * (0.7 + 1.0 * k), 8.0, "beam", a.y + 3.0)
	Energy.flash(v, a, (b - a).angle(), 1.0 - k, wd / 6.0, v.energy(col, 0.2), 8.0, a.y + 4.0)
	var dir := (b - a).normalized()
	for i in range(3):
		var x := 90.0 + i * 170.0
		g.blasts.wave(a + dir * x, 90.0 - i * 14.0, 1.0 - k, col, float(i))
	for i in range(6):
		v.add_light(a.lerp(b, (i + 0.5) / 6.0), 14.0, 130.0, col, 1.6 * k)

func _attack(v, w: Dictionary, me: Vector2, nose: Vector2, mr: float):
	var ab = g.abilities
	if ab.od_t > 0.0:
		# the barrels glow and spit
		var col := _tone(ab.def("overdrive").col)
		var k := minf(1.0, float(ab.od_t) / 0.5)
		var guns: Array = v.anchor(g.vworld.hull_name(), "muzzle", me, float(g.S.facing), g.vworld.hull_scale())
		if guns.is_empty():
			guns = [me + nose * mr * 0.9]
		for i in range(mini(4, guns.size())):
			Energy.flash(v, guns[i], nose.angle(), fposmod(clock * 7.0 + i * 0.37, 1.0), 0.85 * k, v.energy(col, 0.05), 8.0, me.y + 3.0)
			v.add_light(guns[i], 10.0, 50.0, col, 1.2 * k)
		if rng.randf() < 0.3:
			puff(guns[rng.randi() % guns.size()], 10.0, 0.5, 0.5)
	if ab.ram_t > 0.0:
		var col := _tone(ab.def("shield_ram").col)
		var k := minf(1.0, float(ab.ram_t) / 0.15)
		Energy.loop(v, "spear", me + nose * mr * 0.55, 8.0, nose.angle(), mr / 26.0, clock, v.energy(col, 0.1, _melt(k)), me.y + 3.0)
		for i in range(4):
			var o := nose.orthogonal() * (i - 1.5) * mr * 0.4 - nose * (mr * 1.2 + 26.0 * fposmod(clock * 6.0 + i * 0.37, 1.0))
			Energy.loop(v, "comet", me + o, 8.0, nose.angle(), 1.2, clock + i, v.energy(col, -0.05, 0.2), me.y - 3.0)
		v.add_light(me + nose * mr, 20.0, mr * 4.0, col, 1.8 * k)
	for e in ab.wells:
		_well(v, e.p, ab.WELL_R, 1.0 - float(e.t) / float(e.max), _tone(ab.def("gravity_well").col))
	if ab.therm_t > 0.0:
		var a := me + nose * mr * 0.8
		_jet(v, a, ab._nose() + nose * ab.THERM_LEN, 13.0, _tone(ab.def("thermal_lance").col), minf(1.0, float(ab.therm_t) / 0.3))
	for id in ab.burns:
		var s: Dictionary = g.combat.find(w, int(id))
		if not s.is_empty() and g.drawer.visible(s.p, 60.0):
			_burning(v, s.p, ab._r(s), int(id), minf(1.0, float(ab.burns[id])), ab.lift(s))
	for id in ab.stall:
		var s: Dictionary = g.combat.find(w, int(id))
		if not s.is_empty() and g.drawer.visible(s.p, 60.0):
			_net(v, s.p, ab._r(s) * 1.45, clampf(float(ab.stall[id]) / 0.3, 0.0, 1.0), _tone(ab.def("ion_net").col), ab.lift(s))
	for e in ab.shots:
		if float(e.get("wait", 0.0)) > 0.0:
			continue
		var kind := str(e.kind)
		var col := _tone(ab.def({"torp": "plasma_torpedo", "grav": "gravity_well", "ion": "ion_net", "drone": "hunter_drones", "mine": "mine_trail", "shell": "broadside", "wing": "drone_wing"}[kind]).col)
		_shot(v, kind, e.p, e.v, col, e)

func _support(v, w: Dictionary, me: Vector2, mr: float, hull: String):
	var ab = g.abilities
	if ab.rep_t > 0.0:
		var col := _tone(ab.def("repair_drones").col)
		for i in range(4):
			var a := clock * 1.6 + i * TAU / 4.0
			var h := 16.0 + 4.0 * sin(clock * 5.0 + i)
			var o := Vector2.from_angle(a) * mr * 0.85
			var at := me + Vector2.from_angle(a + 0.25) * mr * 0.35
			Energy.mid(v, "vx_fx_welder", me + o, h, (at - me - o).angle(), 0.85, NONE, me.y + o.y * 0.2 + 3.0)
			if fposmod(clock * 5.0 + i * 0.4, 1.0) < 0.6:
				# the torch, and the bead of metal it leaves
				var sd := int(clock * 14.0) + i * 5
				Energy.bolt(v, me + o.lerp(at - me, 0.25), at, v.energy(col, 0.2), sd, 0.3, h - 3.0, 0.0, me.y + 4.0, 8.0)
				if rng.randf() < 0.3:
					spark(at, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 80.0), 0.3, col)
				v.add_light(at, 16.0, 40.0, col.lightened(0.4), 1.2)
	if ab.flak_t > 0.0:
		_flak(v, me, ab.FLAK_R, minf(1.0, float(ab.flak_t) / 0.4), _tone(ab.def("flak_screen").col))
	if ab.cloak_t > 0.0 and rng.randf() < 0.4:
		# flecks of light slide off a hull that isn't there (vworld draws it)
		var a := rng.randf() * TAU
		spark(me + Vector2.from_angle(a) * mr * 0.7, Vector2.from_angle(a + 1.6) * 40.0, 0.5, _tone(ab.def("cloak").col))
	if not ab.decoy.is_empty():
		var col := _tone(ab.def("decoy_holo").col)
		for p in v.anchor(hull, "engine", ab.decoy.p, float(ab.decoy.a), g.vworld.hull_scale()):
			Energy.exhaust(v, p, float(ab.decoy.a), 0.9, clock, v.energy(col, 0.0, 0.2), 8.0, ab.decoy.p.y - 1.0)
		v.add_light(ab.decoy.p, 24.0, mr * 3.0, col, 0.7 + 0.3 * sin(clock * 31.0))
	for e in ab.tethers:
		var k := float(e.t) / float(e.max)
		var t: Dictionary = g.combat.find(w, int(e.tid)) if int(e.tid) >= 0 else {}
		_hook(v, me, t.p if not t.is_empty() else e.p, k, _tone(ab.def("grav_hook").col))
	for id in ab.painted:
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty():
			continue
		var r: float = ab._r(s) * 1.9
		var up: float = ab.lift(s)
		var col := _tone(ab.def("target_painter").col)
		var pop := 1.0 + 0.8 * clampf((float(ab.painted[id]) - ab.PAINT_T + 0.35) / 0.35, 0.0, 1.0)
		Energy.mid(v, "vx_fx_reticle", s.p, up + 4.0, clock * 1.5, r / 39.0 * pop, v.energy(col, 0.1), s.p.y - 2.0)
		Energy.mid(v, "vx_fx_reticle", s.p, up + 16.0, -clock * 1.1, r / 60.0 * pop, v.energy(col, 0.0), s.p.y + 3.0)

## The Chorus: rings of standing waves that breathe round you out to its edge,
## and a shell of gold light on you and on everyone it covers.
func _chorus(v, w: Dictionary, me: Vector2, mr: float, ab):
	var k := minf(1.0, float(ab.chorus_t) / 0.6)
	var gold := _tone(ab.def("chorus").col)
	var lilac := _tone(Color("#c79bff"))
	for i in range(1 if lite else 2):
		var r: float = ab.CHORUS_R * (1.0 - i * 0.12) + sin(clock * 5.0 + i * 2.1) * 7.0
		Energy.loop(v, "halo", me, 5.0, clock * (0.4 if i % 2 == 0 else -0.4), r / Energy.HALO_R, clock + i * 0.3, v.energy(gold if i % 2 == 0 else lilac, -0.15, 0.68 + 0.3 * (1.0 - k)), me.y - r)
	Energy.shell(v, me, mr * 1.15 + sin(clock * 7.0) * 1.2, v.energy(gold, 0.0, 0.35 + 0.6 * (1.0 - k)), clock, 6.0, me.y + 2.0)
	v.add_light(me, 28.0, mr * 3.5, gold, 0.9 * k)
	for id in ab.sung:
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty() or float(ab.sung[id]) <= 0.0 or not g.drawer.visible(s.p, 60.0) or (s.p as Vector2).distance_to(me) > ab.CHORUS_R:
			continue
		var r2: float = ab._r(s) * 1.6 + sin(clock * 7.0 + float(id)) * 1.0
		Energy.shell(v, s.p, r2, v.energy(gold, 0.0, 0.4 + 0.55 * (1.0 - k)), clock + float(int(id) % 7), 6.0, s.p.y + 2.0)
		v.add_light(s.p, 22.0, r2 * 2.5, gold, 0.5 * k)

## A flak bubble: a ring of plasma at its edge and shells bursting all over.
func _flak(v, p: Vector2, r: float, k: float, col: Color):
	if not g.drawer.visible(p, r):
		return
	Energy.loop(v, "halo", p, 6.0, clock * 0.5, r / Energy.HALO_R, clock, v.energy(col, -0.05, 0.35 + 0.6 * (1.0 - k)), p.y - r)
	for i in range(3 if lite else 7):
		# each spot goes off three times a second, somewhere new each time
		var n := clock * 2.8 + i / 7.0
		var sd := hash(int(n) * 13 + i * 101)
		var q := p + Vector2.from_angle(float(sd % 628) * 0.01) * r * (0.45 + 0.5 * float((sd >> 10) % 100) / 100.0)
		Blasts.burn(v, "pop", q, fposmod(n, 1.0), 15.0 + float((sd >> 18) % 8), q.x, 4.0, null, v.energy(col, 0.0))

## A chain with a claw on its end: thrown slack, then it snaps taut.
func _hook(v, a: Vector2, b: Vector2, k: float, col: Color):
	var out := smoothstep(0.0, 0.2, 1.0 - k)
	var tip := a.lerp(b, out)
	Energy.chain(v, a, tip, v.energy(col, 0.05, _melt(minf(1.0, k * 4.0))), 9.0, 22.0 * (1.0 - minf(1.0, (1.0 - k) * 3.0)))
	Energy.mid(v, "vx_fx_claw", tip, 9.0, (b - a).angle(), 1.0, NONE, tip.y + 3.0)
	v.add_light(tip, 14.0, 70.0, col, 1.4 * k)

# ---------------------------------------------------------------- theirs

func _foes(v, w: Dictionary):
	var fe = g.foeab
	var ab = g.abilities
	for id in fe.winding:
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty() or not g.drawer.visible(s.p, 900.0):
			continue
		var e: Dictionary = fe.winding[id]
		var k := str(e.k)
		if k in ["lance", "thermal", "ram"]:      # where it will go
			var f: float = 1.0 - float(e.t) / maxf(0.01, float(e.max))
			var dir := Vector2.from_angle(float(e.aim))
			var locked: bool = float(e.t) <= fe.lock_t(s)
			var ln: float = fe.LANCE_LEN if k == "lance" else (fe.THERM_LEN if k == "thermal" else 340.0)
			_sight(v, s.p, (s.p as Vector2) + dir * ln, v.energy(RED if locked else _tone(fe.def(k).col), 0.1, 0.0 if locked else 0.4 - 0.4 * f), 48.0, 0.7 + 0.5 * f, 900.0 if locked else 350.0)
		Tells.draw(self, v, w, s, e)
	for id in fe.shell:
		var s: Dictionary = g.combat.find(w, int(id))
		if not s.is_empty() and g.drawer.visible(s.p, 80.0):
			Energy.shell(v, s.p, ab._r(s) * 1.5, v.energy(_tone(fe.def("overcharge").col), 0.0, 0.3 + 0.65 * (1.0 - minf(1.0, float(fe.shell[id])))), clock, 4.0, s.p.y + 2.0)
	for s in w.get("warships", []):
		var k: float = g.sboss.shell_of(s) if s.has("bf") else 0.0
		if k > 0.0 and g.drawer.visible(s.p, 160.0):
			Energy.shell(v, s.p, g.dogfight.half(s).x * 1.12, v.energy(_tone(BOSS_SHELL), 0.0, 0.62 - 0.55 * k), clock, 4.0, s.p.y + 60.0)
	for id in fe.od:
		var s: Dictionary = g.combat.find(w, int(id))
		if not s.is_empty() and g.drawer.visible(s.p, 60.0):
			var a := float(s.get("a", 0.0))
			var n: Vector2 = (s.p as Vector2) + Vector2.from_angle(a) * ab._r(s) * 0.9
			Energy.flash(v, n, a, fposmod(clock * 7.0 + float(id) * 0.3, 1.0), 0.6, v.energy(_tone(fe.def("overdrive").col), 0.05), 8.0, s.p.y + 3.0)
			v.add_light(n, 10.0, 50.0, _tone(fe.def("overdrive").col), 1.1)
	for id in fe.flak:
		var s: Dictionary = g.combat.find(w, int(id))
		if not s.is_empty():
			_flak(v, s.p, fe.FLAK_R, 1.0, _tone(fe.def("flak").col))
	for id in fe.therm:
		var s: Dictionary = g.combat.find(w, int(id))
		if not s.is_empty() and g.drawer.visible(s.p, fe.THERM_LEN):
			var dir := Vector2.from_angle(float(fe.therm[id].a))
			_jet(v, (s.p as Vector2) + dir * ab._r(s), (s.p as Vector2) + dir * fe.THERM_LEN, 11.0, _tone(fe.def("thermal").col), 1.0)
	for e in fe.tethers:
		var s: Dictionary = g.combat.find(w, int(e.id))
		if not s.is_empty():
			_hook(v, s.p, g.S.player, float(e.t) / 0.6, _tone(fe.def("hook").col))
	for e in fe.wells:
		_well(v, e.p, fe.WELL_R, 1.0 - float(e.t) / fe.WELL_T, _tone(fe.def("gravity").col))
	for e in fe.shots:
		var kind := str(e.kind)
		_shot(v, kind, e.p, e.v, _tone(fe.def({"torp": "torpedo", "ion": "ion", "drone": "drones", "mine": "mines"}.get(kind, "rockets")).col), e, true)

# ------------------------------------------------------------- ultimates

func _ults(v, w: Dictionary):
	var u = g.ults
	var ab = g.abilities
	var me: Vector2 = g.S.player
	var r: float = ab._me_r()
	var nose := Vector2.from_angle(float(g.S.facing))
	if not u.wind.is_empty():
		var k: String = u.wind.k
		var col := _tone(u.def(k).col)
		var f: float = 1.0 - float(u.wind.t) / float(u.wind.max)
		var c := me + nose * r * 0.95
		if k == "lance":
			_wind(v, me, r, c, f, col, r * (0.12 + 0.3 * f))
			_lane(v, c, me + nose * u.LANCE_LEN, col, f, false)
		else:
			_wind(v, me, r, me, f, col, 0.0)
			Energy.orb(v, me, r * (0.4 + 0.7 * f), v.energy(col, 0.15 * f), clock, 2.0, me.y - 2.0)
		Energy.loop(v, "halo", me, 8.0, clock * (1.0 + 3.0 * f), r * (3.2 - 2.0 * f) / Energy.HALO_R, clock, v.energy(col, 0.05, 0.6 - 0.5 * f), me.y - r)
	if u.surging():
		var col := _tone(u.def("surge").col)
		var k: float = minf(1.0, float(u.surge_t) / 0.6)
		Energy.loop(v, "halo", me, 6.0, clock * 5.0, r * 1.35 / Energy.HALO_R, clock * 1.6, v.energy(col, 0.05, _melt(k)), me.y - r)
		for p in v.anchor(g.vworld.hull_name(), "engine", me, float(g.S.facing), g.vworld.hull_scale()):
			Energy.exhaust(v, p, float(g.S.facing), 1.7 * k, clock + p.x, v.energy(col, 0.1), 8.0, me.y - 1.0)
		v.add_light(me, 24.0, r * 4.0, col, 1.2 * k)
	for id in u.cmd:
		var m: Dictionary = u.cmd[id]
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty() or float(m.t) <= 0.0:
			continue
		var mine: bool = u.cur_ally(s)
		var col: Color = Color("#4fe08a") if mine else u.CMD_COL
		var f: float = 1.0 - float(m.t) / u.CMD_WIND
		var dir := Vector2.from_angle(float(m.aim))
		var sr: float = ab._r(s)
		var c: Vector2 = (s.p as Vector2) + dir * sr
		_lane(v, c, (s.p as Vector2) + dir * u.CMD_REACH, col, f, float(m.t) <= u.CMD_LOCK and not mine)
		if g.drawer.visible(s.p, sr * 3.0):
			_wind(v, s.p, sr * 1.2, c, f, col, 9.0 + 24.0 * f)
	for e in u.beams:
		_spinal(v, e)

## Where a spinal lance will go: running lights down both edges of the lane
## (the flat fill under them is ultimates.gd _lane).
func _lane(v, a: Vector2, b: Vector2, col: Color, f: float, locked: bool):
	var n: Vector2 = (b - a).normalized().orthogonal() * g.ults.LANCE_W
	var tint: Color = v.energy(col, 0.15 if locked else 0.0, 0.0 if locked else 0.6 - 0.5 * f)
	for sg in [1.0, -1.0]:
		_sight(v, a + n * sg, b + n * sg, tint, 90.0, 1.0 + 0.5 * f, 1500.0 if locked else 420.0)

## The spinal lance: a river of plasma as wide as a frigate.
func _spinal(v, e: Dictionary):
	var k := float(e.t) / float(e.max)
	var col := _tone(e.col)
	var wd: float = g.ults.LANCE_W * minf(1.0, k * 2.2) * (0.94 + 0.06 * sin(clock * 70.0))
	var a: Vector2 = e.a
	var b: Vector2 = e.b
	var dir := (b - a).normalized()
	Energy.beam(v, a, b, v.energy(col, 0.15, _melt(minf(1.0, k * 2.5))), clock, wd * 1.15, 14.0, "beam", a.y + 4.0)
	Energy.beam(v, a, a + dir * 520.0, v.energy(col, 0.1, _melt(minf(1.0, k * 2.0))), clock, wd * 0.9, 14.0, "jet", a.y + 5.0)
	Energy.orb(v, a, wd * 1.1, v.energy(col, 0.25), clock, 14.0, a.y + 6.0)
	var ln := a.distance_to(b)
	var sd := int(clock * 14.0)
	for i in range(int(ln / 300.0)):
		var p := a + dir * (i + 0.5) * 300.0
		if not g.drawer.visible(p, 260.0):
			continue
		var side := dir.orthogonal() * wd * (1.0 if (i + sd) % 2 else -1.0)
		Energy.bolt(v, p - dir * 130.0 + side, p + dir * 130.0 - side, v.energy(col, 0.2, _melt(minf(1.0, k * 2.0))), sd + i * 3, 1.3, 20.0, wd, p.y + 8.0)
		v.add_light(p, 24.0, 320.0, col, 2.0 * k)
