extends RefCounted
## What the throwables sold in one region only do (boosts.gd LOCAL), for any
## place you fight on foot (scene.thrown):
##   * flash: blinds everyone hostile in sight of it. They stop shooting and
##     stumble about; no shields drop and nobody is hurt;
##   * foam: a wall of hard foam across your throw. Each lump is one more
##     Rect2 in the scene's covers while it stands;
##   * nail: a wide blast that leaves flesh bleeding;
##   * resin: a sheet that holds the feet of whoever steps in, until they
##     tear loose. Yours lets you through;
##   * bloom: the Thessil's flower (factions/kith.gd): heals you and yours near
##     it, and stands up whoever is down beside it;
##   * can: an empty one. It clatters, and whoever is near goes to look (wits.gd);
##   * decoy: a you made of light. To whoever aims at it, it is one of your
##     crew (derelict.gd _target_of() and hurt_ally()), so every kind of
##     enemy can go for it.
## Frag, shock and smoke are derelict.gd's own.

const Energy := preload("res://src/art/energy.gd")
const FoeLook := preload("res://src/onfoot/foe_look.gd")

const FLASH_R := 170.0
const FLASH_T := 2.5
const FLASH_BOSS := 1.0
const FOAM_T := 20.0
const FOAM_END := 1.2             # s it takes to crumble
const FOAM_N := 5                 # lumps in a wall
const FOAM_GAP := 14.0
const FOAM_SIZE := Vector2(17, 11)
const NAIL_R := 96.0
const NAIL_DMG := 55.0
const BLEED_T := 6.0
const BLEED := 7.0                # damage a second
const BLEED_TICK := 0.5
const RESIN_R := 46.0
const RESIN_T := 12.0
const RESIN_HOLD := 5.0           # s before someone tears loose
const RESIN_BOSS := 2.0
const DECOY_T := 8.0
const DECOY_HP := 140.0
const POP_T := 0.35
const CAN_R := 290.0              # how far off they hear a can land
const BLOOM_R := 120.0
const BLOOM_T := 12.0
const BLOOM_OPEN := 0.8           # s it takes to root and open
const BLOOM_YOU := 6.0            # health a second
const BLOOM_CREW := 9.0
const BLOOM_UP := 3.0             # s beside it until someone who is down gets up
const HOLO := Color(0.25, 0.9, 1.0)
## How far each one reaches, for the ring on the floor.
const REACH := {"flash": FLASH_R, "foam": 34.0, "nail": NAIL_R, "resin": RESIN_R, "decoy": 14.0, "bloom": BLOOM_R, "can": 60.0}

var s                             # the scene
var foams: Array = []             # {p, box, t, k}: a lump of a wall
var pools: Array = []             # {p, t, gobs, held: {enemy n: seconds}}
var decoys: Array = []            # {p, hp, max_hp, t, face, walk, ...}
var blooms: Array = []            # {p, t, a}
var pops: Array = []              # {p, t, r}: flash charges going off

func _init(scene):
	s = scene

static func knows(kind: String) -> bool:
	return REACH.has(kind)

## A thrown one going off.
func burst(nd: Dictionary):
	var p: Vector2 = nd.p1
	match str(nd.kind):
		"flash":
			_flash(p)
		"can":
			s.wits.hear(p, CAN_R)
			s.feel.sound("foot_ricochet", s.feel.far_db(p, -6.0))
			s.acts.bit("", p, 3.0, Vector2.from_angle(s.rng.randf() * TAU) * 20.0, 18.0, 6.0, 0.8, "vx_act_can")
		"foam":
			_foam(p, (p - (nd.p0 as Vector2)).normalized())
		"bloom":
			blooms.append({"p": p, "t": 0.0, "a": s.rng.randf() * TAU})
			s.g.audio.play("or_ring", Vector2.ZERO, -6.0, 1.2)
		"nail":
			_nail(p, bool(nd.player))
		"resin":
			pools.append({"p": p, "t": 0.0, "held": {}, "gobs": _gobs(p, s.rng.randf() * TAU)})
			s.g.audio.play("gun_thump", Vector2.ZERO, -8.0)
		"decoy":
			decoys.append({"p": p, "hp": DECOY_HP, "max_hp": DECOY_HP, "t": 0.0, "face": s.aim.angle(), "walk": 0.0, "moving": false,
				"down": false, "decoy": true, "name": "Decoy", "state": "fight", "hit": 0.0})
			s.g.audio.play("equip", Vector2.ZERO, -4.0)

func _foe(e: Dictionary) -> bool:
	return not e.dead and not e.get("surrendered", false)

func _wake(e: Dictionary):
	if e.state == "patrol":
		e.state = "fight"

func _flash(p: Vector2):
	pops.append({"p": p, "t": 0.0, "r": FLASH_R})
	s.g.audio.play("gun_thump", Vector2.ZERO, 0.0)
	for e in s.enemies:
		if _foe(e) and e.p.distance_to(p) < FLASH_R and s.los(p, e.p):
			e.blind = FLASH_BOSS if e.boss else FLASH_T
			e.blind_a = s.rng.randf() * TAU
			_wake(e)
	s.alert_near(p, s.hear_r())

## Blinded: they grope about and don't fire. True while it lasts.
func blinded(e: Dictionary, dt: float) -> bool:
	if float(e.get("blind", 0.0)) <= 0.0:
		return false
	e.blind = float(e.blind) - dt
	e.snipe = 0.0
	e.moving = false
	if str(e.get("role", "")) != "turret" and not s.flies(e):
		e.blind_a = float(e.blind_a) + sin(float(e.blind) * 5.0) * dt * 3.0
		s.walk_to(e, e.p + Vector2.from_angle(float(e.blind_a)) * 30.0, 26.0, dt)
	return true

func _foam(p: Vector2, to: Vector2):
	var side := to.orthogonal() if to != Vector2.ZERO else Vector2.DOWN
	s.g.audio.play("clamp", Vector2.ZERO, -2.0)
	for i in range(FOAM_N):
		var at := p + side * (i - (FOAM_N - 1) * 0.5) * FOAM_GAP
		var box := Rect2(at - FOAM_SIZE * 0.5, FOAM_SIZE)
		if not s.floor_at(at) or not s.los(p, at) or _stood_on(box):
			continue
		s.covers.append(box)
		foams.append({"p": at, "box": box, "t": 0.0, "k": i})

## It never sets round somebody's legs.
func _stood_on(box: Rect2) -> bool:
	var room := box.grow_individual(8.0, 6.0, 8.0, 6.0)
	if room.has_point(s.player.p):
		return true
	for l in [s.enemies, s.allies, s.hostages]:
		for b in l:
			if not b.get("dead", false) and room.has_point(b.p):
				return true
	return not s.vip.is_empty() and room.has_point(s.vip.p)

## Is this spot foam? For a place that files its solids its own way
## (planets/surface.gd blocked()).
func blocks(box: Rect2) -> bool:
	for f in foams:
		if (f.box as Rect2).intersects(box):
			return true
	return false

func _nail(p: Vector2, mine: bool):
	s.explode(p, mine, NAIL_R, NAIL_DMG)
	for i in range(14):
		s.sparks.append({"p": p + Vector2.from_angle(s.rng.randf() * TAU) * s.rng.randf_range(NAIL_R * 0.4, NAIL_R), "t": s.rng.randf_range(0.2, 0.4), "col": Color(0.9, 0.85, 0.75)})
	for e in s.enemies:
		if _foe(e) and flesh(e) and e.p.distance_to(p) < NAIL_R and s.los(p, e.p):
			e.bleed = BLEED_T
			e.bleed_mine = mine

func flesh(e: Dictionary) -> bool:
	return str(e.get("role", "")) != "turret" and not s.flies(e) and str(e.get("bot", "")) == ""

func _bleed(e: Dictionary, dt: float):
	if float(e.get("bleed", 0.0)) <= 0.0:
		return
	var was := int(float(e.bleed) / BLEED_TICK)
	e.bleed = float(e.bleed) - dt
	if int(maxf(0.0, float(e.bleed)) / BLEED_TICK) != was:
		s.sparks.append({"p": e.p, "t": 0.25, "col": Color(0.85, 0.12, 0.1)})
		s.hurt_enemy(e, BLEED * BLEED_TICK, e.p, true, bool(e.get("bleed_mine", true)))

## Where the resin runs: gobs round the middle, none of them up a wall.
func _gobs(p: Vector2, a: float) -> Array:
	var out: Array = [p]
	for i in range(18):
		var ring := 0.45 if i < 6 else 0.86
		var q := p + Vector2.from_angle(a + i * TAU / (6.0 if i < 6 else 12.0) + ring) * RESIN_R * ring
		var clear: bool = [Vector2(15, 0), Vector2(-15, 0), Vector2(0, 15), Vector2(0, -15)].all(func(o): return s.floor_at(q + o))
		if clear and s.los(p, q):
			out.append(q)
	return out

func _hold(q: Dictionary, e: Dictionary, dt: float):
	if s.flies(e) or e.p.distance_to(q.p) > RESIN_R:
		return
	var n := int(e.get("n", 0))
	var been := float(q.held.get(n, 0.0)) + dt
	q.held[n] = been
	if been < (RESIN_BOSS if e.boss else RESIN_HOLD):
		e.pinned = maxf(float(e.get("pinned", 0.0)), 0.2)
	else:
		e.slowed = maxf(float(e.get("slowed", 0.0)), 0.2)

## A decoy whoever can see it goes for before you. Null when there is none.
func lure(e: Dictionary):
	for d in decoys:
		if not d.down and e.p.distance_to(d.p) < s.see_r() and s.los(e.p, d.p) and not s.smoked(e.p, d.p):
			return d
	return null

func hurt_decoy(d: Dictionary, dmg: float):
	d.hp = float(d.hp) - dmg
	d.hit = 1.0
	if float(d.hp) <= 0.0 and not d.down:
		_out(d)

func _out(d: Dictionary):
	d.down = true
	s.sparks.append({"p": d.p, "t": 0.4, "col": HOLO})
	if d.has("of"):
		d.of.decoy_out(d)                     # one a suit left behind (powers/vector.gd)
	s.g.audio.play("equip", Vector2.ZERO, -10.0)

## Does a decoy take this enemy round?
func stops(b: Dictionary, np: Vector2) -> bool:
	for d in decoys:
		if not d.down and Geometry2D.get_closest_point_to_segment(d.p, b.p, np).distance_to(d.p) < 9.0:
			hurt_decoy(d, float(b.dmg))
			return true
	return false

## Health for whoever of yours stands near an open flower.
func _bloom(q: Dictionary, dt: float):
	if float(q.t) < BLOOM_OPEN:
		return
	if not s.dead and (s.player.p as Vector2).distance_to(q.p) < BLOOM_R:
		s.player.hp = maxf(float(s.player.hp), minf(s.g.personal.max_hp(), float(s.player.hp) + BLOOM_YOU * s.g.needs.strength() * dt))
	for a in s.allies + ([s.vip] if not s.vip.is_empty() else []):
		if not a.has("hp") or not a.has("max_hp") or a.get("dead", false) or (a.p as Vector2).distance_to(q.p) > BLOOM_R:
			continue
		if a.get("down", false):
			a.mending = float(a.get("mending", 0.0)) + dt
			if float(a.mending) >= BLOOM_UP:
				a.mending = 0.0
				s.revive(a)
		elif float(a.hp) > 0.0:
			a.hp = maxf(float(a.hp), minf(float(a.max_hp), float(a.hp) + BLOOM_CREW * dt))

func step(dt: float):
	for q in blooms:
		q.t = float(q.t) + dt
		_bloom(q, dt)
	blooms = blooms.filter(func(q): return float(q.t) < BLOOM_T)
	for q in pops:
		q.t = float(q.t) + dt
	pops = pops.filter(func(q): return float(q.t) < POP_T)
	for f in foams:
		f.t = float(f.t) + dt
		if float(f.t) >= FOAM_T:
			s.covers.erase(f.box)
	# something heavy may have knocked a lump flat (foe_robots.gd smash())
	foams = foams.filter(func(f): return float(f.t) < FOAM_T and s.covers.has(f.box))
	for q in pools:
		q.t = float(q.t) + dt
	pools = pools.filter(func(q): return float(q.t) < RESIN_T)
	for d in decoys:
		d.t = float(d.t) + dt
		d.hit = maxf(0.0, float(d.hit) - dt * 4.0)
		if float(d.t) >= float(d.get("stay", DECOY_T)) and not d.down:
			_out(d)
	decoys = decoys.filter(func(d): return not d.down)
	for e in s.enemies:
		if e.dead:
			continue
		_bleed(e, dt)
		if e.dead or e.get("surrendered", false):
			continue
		for q in pools:
			_hold(q, e, dt)

# --------------------------------------------------------------- drawing

func draw(v):
	var none := Color(0, 0, 0, 1)
	for q in blooms:
		if s.visible_at(q.p, BLOOM_R):
			var z: float = s.ground_lift(q.p)
			var open := clampf(float(q.t) / BLOOM_OPEN, 0.0, 1.0) * clampf((BLOOM_T - float(q.t)) / 0.9, 0.0, 1.0)
			v.put("vx_th_bloom%d" % clampi(1 + int(open * 2.99), 1, 3), q.p, float(q.a), 0.6, none, z, q.p.y)
			v.add_light(q.p, z + 26.0, BLOOM_R * (0.8 + 0.7 * open), Color(1.0, 0.65, 0.8).lerp(Color(0.6, 1.0, 0.5), 0.5 + 0.5 * sin(s.t * 2.0)), 2.4 * open)
			for i in range(14):             # pollen, drifting out as far as it heals
				var u := fposmod(s.t * 0.28 + i * 0.618, 1.0)
				var at: Vector2 = q.p + Vector2.from_angle(float(q.a) + i * 2.4 + u * 0.8) * BLOOM_R * 0.95 * u
				Energy.orb(v, at, 1.2 * open * sin(u * PI), v.energy(Color(1.0, 0.55, 0.7) if i % 3 == 0 else Color(0.45, 0.95, 0.3), 0.0, 0.35), s.t, z + 12.0 + 12.0 * sin(u * PI), at.y + 0.2)
	for q in pools:
		if s.visible_at(q.p, RESIN_R + 10.0):
			var z: float = s.ground_lift(q.p)
			var k := minf(1.0, float(q.t) * 5.0) * clampf((RESIN_T - float(q.t)) / 0.8, 0.0, 1.0)
			for i in range(q.gobs.size()):
				var at: Vector2 = (q.p as Vector2).lerp(q.gobs[i], k)
				v.put("vx_act_resin_%d" % (i % 2), at, i * 2.3, 0.3 + 0.6 * k, none, s.ground_lift(at), q.p.y - RESIN_R - 20.0 + i * 0.01)
			v.add_light(q.p, z + 14.0, RESIN_R * 1.6, Color(1.0, 0.7, 0.25), 0.2 * k)
	for f in foams:
		if s.visible_at(f.p, 30.0):
			var up := minf(1.0, 0.2 + float(f.t) * 4.0) * clampf((FOAM_T - float(f.t)) / FOAM_END, 0.15, 1.0)
			v.put("vx_act_foam_%d" % (int(f.k) % 2), f.p, float(f.k) * 1.9, up, none, s.ground_lift(f.p), f.p.y)
	for d in decoys:
		if d.has("of"):
			if s.visible_at(d.p, 30.0):
				d.of.draw_decoy(v, d)
		elif s.visible_at(d.p, 30.0):
			var z: float = s.ground_lift(d.p)
			var thin := 0.28 + 0.12 * sin(s.t * 9.0) + 0.3 * float(d.hit)
			v.put("vx_foot_nade_decoy", d.p, 0.0, 1.4, none, z, d.p.y - 0.2)
			FoeLook.draw(v, d, "guard", 1.0, v.energy(HOLO, 0.0, thin), z + 2.0, d.p.y + 0.1)
			v.add_light(d.p, z + 16.0, 60.0, HOLO, 0.9)
	for q in pops:
		if s.visible_at(q.p, FLASH_R):
			var u := float(q.t) / POP_T
			var z: float = s.ground_lift(q.p) + 10.0
			Energy.flash(v, q.p, 0.0, u, 2.6, v.energy(Color(1.0, 0.97, 0.85), 0.4), z, q.p.y + 10.0)
			Energy.orb(v, q.p, 26.0 * (1.0 - u), v.energy(Color(1.0, 0.97, 0.85), 0.5), s.t, z, q.p.y + 9.0)
			v.add_light(q.p, z + 10.0, FLASH_R * 2.0, Color(1.0, 0.97, 0.88), 5.0 * (1.0 - u))
	for e in s.enemies:
		if not e.dead and float(e.get("blind", 0.0)) > 0.0 and s.visible_at(e.p, 30.0):
			var z: float = s.ground_lift(e.p) + 40.0
			for i in range(3):              # seeing stars
				var a: float = s.t * 5.0 + i * TAU / 3.0
				var p: Vector2 = e.p + Vector2.from_angle(a) * 8.0
				Energy.orb(v, p, 2.4, v.energy(Color(1.0, 0.95, 0.6), 0.3), s.t, z, e.p.y + 0.3 + sin(a))
