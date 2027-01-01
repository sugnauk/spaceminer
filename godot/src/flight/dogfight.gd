extends RefCounted
## Dogfighting (space combat stage 1, v0.71). Moment-to-moment fights
## between your ship and enemy fighters; the fleet battles in combat.gd
## are untouched.
##
##  * Real shots: your fixed guns fire bolts along the nose, with a small
##    gimbal (GIMBAL) that pulls them onto the lead point when you are close
##    to it. Bolts travel, so you have to lead a moving target: a lead
##    marker (the pip) shows where to put the nose.
##  * Facing: in a fight your ship turns to face the pointer or the aim
##    stick while WASD strafes, so you can circle a target and dodge. With
##    no pointer (Space, touch) the nose turns towards the pip of the ship
##    you are shooting at.
##  * Dash: tapping the afterburner in a fight throws the ship sideways in
##    the direction you are steering (energy, short cooldown).
##  * Enemy fighters (FIXED classes) fly attack runs: turn in on your lead
##    point, fire only when their nose is on you, break off past you, loop
##    round and come again. Their bolts can be dodged. Turreted classes
##    hold range and fire bolts from any angle.
##  * Shields: hits on a shield flash a bubble round the ship; the moment a
##    shield breaks the ship shows SHIELDS DOWN, and yours warn per face.
##  * Stage 2 (v0.75): turrets have firing arcs (HARDPOINTS), so heavies and
##    capitals turn side-on to bring a broadside to bear and have blind
##    spots. Big ships' engines are the weak point: hits from astern deal
##    ENGINE_MULT damage and wear the engines, and engines at zero leave
##    the ship dead in space, ready to board. The ship your guns are on
##    shows its arcs and a pulsing engine marker.
##
## Everything here is runtime only: bolts, attack-run phases and measured
## velocities are not saved (warships keep their saved p, hp and sh).

const HitShape := preload("res://src/core/hit_shape.gd")
const BOLT_SPEED := 1100.0
const BOLT_RANGE := 380.0
const ENEMY_BOLT_SPEED := 620.0      # slower than yours: you can see it coming
const ENEMY_RANGE := 420.0
const GUN_CADENCE := 0.1             # seconds between your bolts
const GIMBAL := 0.15                 # radians the guns swing towards the pip
const DASH_COST := 30.0
const DASH_COOLDOWN := 1.1
const DASH_SPEED := 0.9              # share of top speed added in one tap
## Classes with guns fixed in the nose: they must face you to shoot.
const FIXED := ["fighter", "interceptor", "corvette", "destroyer"]
## How wide a ship counts by class, for rings, effects and hulls with no model.
## What a shot can hit is half(): the hull that is drawn.
const HIT_R := {"small": 10.0, "light": 14.0, "medium": 20.0, "heavy": 30.0, "capital": 44.0}
const TURN := {"small": 3.4, "light": 2.4, "medium": 1.5, "heavy": 0.9, "capital": 0.6}
const ENEMY_CADENCE := {"small": 0.22, "light": 0.3, "medium": 0.45, "heavy": 0.6, "capital": 0.7}
const BOLT_COL := Color("#ffd27a")             # your bolts
## Enemy bolt speed by gun type: cannon rounds slower, railgun slugs much faster.
const ENEMY_SPEED_K := {"laser": 1.0, "cannon": 0.85, "rail": 1.9, "scatter": 1.0, "distort": 1.0}
const OWN_K := 0.5                   # your own hull counts this much smaller than it looks: a graze is a miss
## Your hull is hit over its real size, so more rounds land on it than on the
## old small circle: each does this share, and a fight costs about the same.
const OWN_EASE := {"small": 0.85, "light": 0.7, "medium": 0.75, "heavy": 0.75, "capital": 0.75}
const KINDS := ["laser", "cannon", "scatter", "rail", "distort"]   # b_kind -> ship_guns.gd type

var g
# bolts in flight
var b_pos := PackedVector2Array()
var b_vel := PackedVector2Array()
var b_life := PackedFloat32Array()
var b_dmg := PackedFloat32Array()
var b_own := PackedByteArray()       # 0 = yours, 1 = enemy
var b_fac: Array[String] = []
var b_kind := PackedByteArray()      # gun type (ship_guns.gd KIND_ID)
var gun_cd := 0.0
var gun_side := 0
var dash_cd := 0.0
var dash_vis := 0.0
var trigger_held := false            # your trigger, last frame (nose assist)
var face_at = null                   # pointer / aim stick in the world, or null
var ai := {}                         # warship id -> attack-run state
var seen := {}                       # warship id -> [last p, velocity]
var bubble := {}                     # warship id -> shield flash 0..1
var target_id := -1                  # the ship your guns are on (pip)
var stepped := false                 # step_player stepped us this frame
## Own generator: dogfights don't shift the global random sequence that
## world generation and other systems draw from.
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.seed = 4417

func clear():
	if g.get("cfx") != null:
		g.cfx.clear()
	if g.get("fwounds") != null:
		g.fwounds.clear()
	if g.get("fparts") != null:
		g.fparts.clear()
		g.gheat.clear()
		g.cover.clear()
	if g.get("abilities") != null:
		g.abilities.clear()
	if g.get("foeab") != null:
		g.foeab.clear()
	b_pos.clear(); b_vel.clear(); b_life.clear(); b_dmg.clear(); b_own.clear(); b_fac.clear(); b_kind.clear()
	ai.clear(); seen.clear(); bubble.clear(); now.clear()

func size_of(s: Dictionary) -> String:
	if s.has("hit_as"):
		return str(s.hit_as)       # a titan's part (galaxy/titans.gd)
	return str(g.combat.SIZE.get(str(s.cls), "light"))

# ------------------------------------------------------- what can be hit

var halves := {}                     # model@scale -> half length and beam
var now := {}                        # this frame's, by ship id (-1 = you)

## Half the length and beam of a ship, as it is drawn.
func half(s: Dictionary) -> Vector2:
	var id := int(s.get("id", -2))
	if id < 0 or not now.has(id):
		now[id] = _measure(s)
	return now[id]

func _measure(s: Dictionary) -> Vector2:
	var r: float = HIT_R.get(size_of(s), 14.0)
	var round := Vector2(r, r)
	if s.has("deep") or (str(s.cls) == "pdturret" and not s.has("model")) or not _models():
		return round
	return _half(g.blasts._hull(s), round)

func _models() -> bool:
	return g.get("vworld") != null and g.vworld.get("layer") != null and g.get("blasts") != null and g.get("combat_view") != null

func _half(m: Array, round: Vector2) -> Vector2:
	var k := "%s@%.2f" % [m[0], m[1]]
	if not halves.has(k):
		var size: Vector2 = g.vworld.layer.size_of(str(m[0])) * float(m[1]) * 0.5
		halves[k] = size
	return halves[k] if halves[k].x > 0.0 else round

## Your own, in the hull you fly.
func my_half() -> Vector2:
	if not now.has(-1):
		now[-1] = _measure_me()
	return now[-1]

func _measure_me() -> Vector2:
	var round := Vector2(13.0, 13.0)
	if not _models() or not g.vworld.ship_shown():
		return round
	return (_half([g.vworld.hull_name(), g.vworld.hull_scale()], round) * OWN_K).max(round)

## Does the line a-b (a shot, a beam) cross ship s? grow: how wide the shot is.
func crosses(s: Dictionary, a: Vector2, b: Vector2, grow := 0.0) -> bool:
	return HitShape.crossed(s.p, float(s.get("a", 0.0)), half(s), a, b, grow)

func crosses_me(a: Vector2, b: Vector2, grow := 0.0) -> bool:
	var struck: bool = HitShape.crossed(g.S.player, float(g.S.facing), my_half(), a, b, grow)
	if struck and g.sroll.safe():
		g.sroll.missed()
		return false               # rolling: it goes by (ship_roll.gd)
	return struck

## Is any of ship s within r of p?
func in_reach(s: Dictionary, p: Vector2, r: float) -> bool:
	return crosses(s, p, p, r)

## Where a shot from a to b strikes the hull.
func skin(s: Dictionary, a: Vector2, b: Vector2) -> Vector2:
	return HitShape.entry(s.p, float(s.get("a", 0.0)), half(s), a, b)

func fixed(s: Dictionary) -> bool:
	return str(s.cls) in FIXED

## Measured velocity of a warship (from how far it moved last frame).
func vel(s: Dictionary) -> Vector2:
	if s.has("wild"):
		return s.v                 # an animal (space_life.gd)
	var e = seen.get(int(s.id))
	return e[1] if e != null else Vector2.ZERO

## Where to aim to hit a ship at p moving at v with a bolt at speed spd.
func lead(from: Vector2, p: Vector2, v: Vector2, spd: float, from_v := Vector2.ZERO) -> Vector2:
	var rv := v - from_v
	var t := from.distance_to(p) / spd
	# two refinement passes are plenty at these ranges
	for i in range(2):
		t = from.distance_to(p + rv * t) / spd
	return p + rv * t

func pip(t: Dictionary) -> Vector2:
	return lead(g.S.player, g.fparts.aim(t), vel(t), BOLT_SPEED, g.S.velocity)

# ------------------------------------------------------------ your ship

## True while you are in a fight: a hostile in gun range, or one still on
## its attack run (they loop out past gun range between passes).
func in_fight() -> bool:
	if g.get("deep") != null and g.deep.inside():
		return g.deep.fighting()
	if g.pilot.engaged():
		return true
	for s in g.S.worlds[int(g.S.current)].get("warships", []):
		if str(s.get("state", "")) == "engage" and not s.get("disabled", false) and g.combat.foe_of_player(s) and s.p.distance_squared_to(g.S.player) < 650.0 * 650.0:
			return true
	return false

## Angle the nose should turn to in a fight, or null to fly as normal.
func want_face():
	if not in_fight() and not g.life.hunting() and not g.drifter.takes() and not g.gentle.hunting():
		return null
	var broad = g.deep.helm() if g.get("deep") != null else null
	if broad != null:
		return broad               # she lies side on (galaxy/deep/old_ram.gd)
	if face_at != null:
		return ((face_at as Vector2) - g.S.player).angle()
	if trigger_held:
		var t: Dictionary = g.combat.find(g.S.worlds[int(g.S.current)], target_id)
		if not t.is_empty():
			return (pip(t) - g.S.player).angle()
		if not g.life.target.is_empty():
			return (pip(g.life.target) - g.S.player).angle()     # hunting
		if g.gentle.hunting():
			return (g.gentle.middle(g.gentle.quarry) - g.S.player).angle()
	return null

## A tap of the afterburner in a fight: a sideways throw in the steer
## direction (or backwards when you aren't steering). Returns the kick.
func try_dash(dir: Vector2, top: float) -> Vector2:
	if dash_cd > 0.0 or float(g.S.energy) < DASH_COST:
		return Vector2.ZERO
	if dir.length() < 0.1:
		dir = -Vector2.from_angle(float(g.S.facing))
	g.S.energy = float(g.S.energy) - DASH_COST
	dash_cd = DASH_COOLDOWN
	dash_vis = 1.0
	return dir.normalized() * top * DASH_SPEED

## Your fixed guns: bolts along the nose at the gun cadence, pulled onto
## the pip of `t` when it is within the gimbal. dps is the damage a second
## the guns would deal to t's class.
func fire_guns(t: Dictionary, dps: float, dt: float):
	gun_cd -= dt * (g.abilities.fire_rate() if g.get("abilities") != null else 1.0)   # Overdrive
	var face := float(g.S.facing)
	var dir := Vector2.from_angle(face)
	if not t.is_empty():
		var to: Vector2 = pip(t) - g.S.player
		if absf(wrapf(to.angle() - face, -PI, PI)) < GIMBAL:
			dir = to.normalized()
	var n := 0
	while gun_cd <= 0.0 and n < 8:
		gun_cd += GUN_CADENCE
		n += 1
		gun_side = 1 - gun_side
		var side := Vector2.from_angle(face + PI * 0.5) * (5.0 if gun_side == 0 else -5.0)
		var from: Vector2 = g.S.player + Vector2.from_angle(face) * 14.0 + side
		spawn(from, dir * BOLT_SPEED + (g.S.velocity as Vector2), BOLT_RANGE / BOLT_SPEED, dps * GUN_CADENCE, 0, "you")
		g.cfx.muzzle(from, dir, 0, BOLT_COL)
	if gun_cd < -GUN_CADENCE:
		gun_cd = 0.0

func spawn(p: Vector2, v: Vector2, life: float, dmg: float, own: int, fac: String, kind := 0):
	if b_pos.size() > 400:
		return
	b_pos.append(p); b_vel.append(v); b_life.append(life); b_dmg.append(dmg); b_own.append(own); b_fac.append(fac); b_kind.append(kind)

func _remove(i: int):
	b_pos.remove_at(i); b_vel.remove_at(i); b_life.remove_at(i); b_dmg.remove_at(i); b_own.remove_at(i); b_fac.remove_at(i); b_kind.remove_at(i)

# ---------------------------------------------------------- enemy ships

## A fixed-gun enemy engaging you: attack runs. Turn in on your lead point,
## fire when the nose is on you, break off past you, loop round, repeat.
func attack_run(wi: int, s: Dictionary, dt: float):
	var id := int(s.id)
	var st: Dictionary = ai.get(id, {})
	if not st.has("phase"):      # new, or it was firing from its turrets until now
		st = {"phase": "run", "t": 0.0, "side": 1.0 if rng.randf() < 0.5 else -1.0, "cd": rng.randf_range(0.3, 0.9),
			"v": Vector2.from_angle(float(s.get("a", 0.0))) * 60.0, "brk": Vector2.ZERO}
		ai[id] = st
	if g.foeab.winding.has(id) and g.sboss.on(s):
		st.v = (st.v as Vector2) * pow(0.3, dt)
		s.p = g.cover.keep_out(s.p + (st.v as Vector2) * dt, minf(half(s).x, half(s).y) * 0.9)
		s.state = "engage"
		return               # a big attack is coming: it slows down for it (space_boss.gd)
	var sz := size_of(s)
	var tc = g.get("tactics")
	if tc != null:
		tc.roll_ace(s)
	var spd: float = float(g.combat.cls(str(s.cls)).spd) * lerpf(0.35, 1.0, g.combat.esub(s, "engines"))
	var turn: float = TURN.get(sz, 2.0) * (tc.turn_k(s) if tc != null else 1.0)
	var me: Vector2 = g.cover.aim_at(s)      # or where it last saw you
	var to_me: Vector2 = me - s.p
	var d := to_me.length()
	st.t = float(st.t) + dt
	st.cd = float(st.cd) - dt
	st.ecd = maxf(0.0, float(st.get("ecd", 0.0)) - dt)
	# stage 3 (tactics.gd): you on its tail with guns firing: it breaks
	if tc != null and st.phase in ["run", "tail", "hold"] and float(st.ecd) <= 0.0 and tc.threatened(s):
		tc.start_evade(s, st)
	# its guns are too hot: away until they have cooled (gun_heat.gd)
	if st.phase in ["run", "tail"] and g.gheat.venting(s):
		st.phase = "break"
		st.t = 0.0
		st.brk = me + (s.p - me).normalized().rotated(0.9 * float(st.side)) * rng.randf_range(320.0, 440.0)
	# stage 3: a wing takes turns (tactics.gd may_run): the rest circle
	if tc != null and st.phase == "run" and not st.get("ok", false):
		if tc.may_run(wi, s):
			st.ok = true
		else:
			st.phase = "hold"
			st.t = 0.0
			tc.stats.held = int(tc.stats.held) + 1
	var want: Vector2
	if st.phase == "hold":
		want = tc.hold_point(s, st)
		if float(st.t) > 0.6 and tc.may_run(wi, s):
			st.phase = "run"
			st.t = 0.0
			st.ok = true
			st.flanked = false
		elif float(st.t) > 0.6:
			st.t = 0.0
	elif st.phase == "evade":
		want = g.fpilots.trick_point(s, st)
		if float(st.t) > float(st.get("dur", 1.5)):
			g.fpilots.after(s, st)
	elif st.phase == "tail":
		# round onto your tail, and it stays there (foe_pilots.gd)
		want = g.fpilots.tail_point(s, lead(s.p, me, g.S.velocity, ENEMY_BOLT_SPEED * ENEMY_SPEED_K.get(g.sguns.enemy_kind(str(s.fac), sz), 1.0), st.v))
		turn *= 1.2
		if g.fpilots.tail_done(s, st, dt):
			st.phase = "break"
			st.t = 0.0
			st.brk = me + (s.p - me).normalized().rotated(0.9 * float(st.side)) * rng.randf_range(320.0, 440.0)
	elif st.phase == "run":
		var fp: Vector2 = tc.run_point(wi, s, st) if tc != null else Vector2.INF
		want = lead(s.p, me, g.S.velocity, ENEMY_BOLT_SPEED * ENEMY_SPEED_K.get(g.sguns.enemy_kind(str(s.fac), sz), 1.0), st.v) if fp == Vector2.INF else fp
		# a little jink so they aren't a straight line to shoot down
		want += Vector2.from_angle(to_me.angle() + PI * 0.5) * sin(float(st.t) * 3.1 + id) * 24.0
		if d < 95.0 + maxf(0.0, half(s).x - 18.0) + g.ship.solid_r() - g.ship.SHIP_R or float(st.t) > (7.0 if fp != Vector2.INF else 5.0):
			# break off: past you and out to one side, then come round again
			st.phase = "break"
			st.t = 0.0
			st.side = -float(st.side) if rng.randf() < 0.4 else float(st.side)
			var out := to_me.normalized() if d > 1.0 else Vector2.from_angle(float(s.get("a", 0.0)))
			st.brk = me + out.rotated(0.9 * float(st.side)) * rng.randf_range(320.0, 440.0)
			if g.fpilots.may_tail(s):
				g.fpilots.start_tail(st)
	else:
		want = st.brk
		if float(st.t) > rng.randf_range(1.6, 2.6) or s.p.distance_to(st.brk) < 40.0:
			st.ok = tc == null or tc.may_run(wi, s)
			st.phase = "run" if st.ok else "hold"   # waits its turn if the wing is busy
			st.t = 0.0
			st.flanked = false       # each new run, a flanker swings round again
	# turn the nose, thrust along it (fighters can't strafe)
	var a := float(s.get("a", to_me.angle()))
	var hull := minf(half(s).x, half(s).y) * 0.9
	want = g.cover.way(s.p, want, hull)
	var diff := wrapf((want - s.p).angle() - a, -PI, PI)
	a += clampf(diff, -turn * dt, turn * dt)
	s.a = a
	var fwd := Vector2.from_angle(a)
	var throttle := 1.0 if st.phase == "break" else (0.75 if st.phase == "hold" else clampf(d / 260.0, 0.55, 1.0))
	if st.phase == "evade":
		throttle = g.fpilots.trick_pace(st)           # boosting out of your sights, or brakes on
	elif st.phase == "tail":
		throttle = g.fpilots.tail_pace(s, spd)
	st.v = (st.v as Vector2).lerp(fwd * spd * throttle, minf(1.0, dt * 2.2))
	s.p = g.cover.keep_out(s.p + (st.v as Vector2) * dt, hull)
	s.state = "engage"
	# guns: only with the nose on you, in range, and guns working
	if (st.phase == "run" or st.phase == "tail" and g.fpilots.on_tail(s) and g.fpilots.bursting(st)) and absf(diff) < (0.16 if s.has("ace") else 0.22) and d < ENEMY_RANGE and float(st.cd) <= 0.0 and g.cover.sees(s):
		var cad: float = ENEMY_CADENCE.get(sz, 0.3) / (g.foeab.rate(s) if g.get("foeab") != null else 1.0)
		st.cd = cad
		enemy_shot(s, fwd, cad)

## Turret hardpoints by class (space combat stage 2, v0.75): [forward
## offset, side offset] as shares of half its length and beam, then the arc's centre
## and half-width in radians from the nose. A turret fires only when you
## are inside its arc, so the big ships have blind spots: get behind one
## and only its rear guns (if any) can answer. Small turrets on gunships
## and frigates swing all the way round.
const HARDPOINTS := {
	"gunship": [[0.0, 0.0, 0.0, PI]],
	"frigate": [[0.4, 0.0, 0.0, PI], [-0.3, 0.0, PI, 1.6]],
	"cruiser": [[0.6, 0.0, 0.0, 1.0], [0.0, 0.7, PI * 0.5, 1.1], [0.0, -0.7, -PI * 0.5, 1.1]],
	"battleship": [[0.7, 0.0, 0.0, 0.9], [0.3, 0.7, PI * 0.5, 1.0], [-0.3, 0.7, PI * 0.5, 1.0],
		[0.3, -0.7, -PI * 0.5, 1.0], [-0.3, -0.7, -PI * 0.5, 1.0]],
	"carrier": [[0.4, 0.7, PI * 0.5, 1.2], [-0.4, 0.7, PI * 0.5, 1.2], [0.4, -0.7, -PI * 0.5, 1.2], [-0.4, -0.7, -PI * 0.5, 1.2]],
	"dreadnought": [[0.8, 0.3, 0.0, 0.8], [0.8, -0.3, 0.0, 0.8], [0.4, 0.75, PI * 0.5, 1.0], [-0.1, 0.75, PI * 0.5, 1.0],
		[0.4, -0.75, -PI * 0.5, 1.0], [-0.1, -0.75, -PI * 0.5, 1.0], [-0.7, 0.0, PI, 0.7]],
	"pdturret": [[0.0, 0.0, 0.0, PI]],
}
## Ships big enough to have an exposed engine block (the weak point).
const ENGINE_SIZES := ["medium", "heavy", "capital"]
const ENGINE_MULT := 1.6              # damage multiplier on an engine hit
const ENGINE_BACK := 0.55             # hits this far behind the centre (x half its length) hit the engines

func hardpoints(s: Dictionary) -> Array:
	return HARDPOINTS.get(str(s.cls), [[0.0, 0.0, 0.0, PI]])

## World position and arc centre of turret i on ship s.
func hp_pos(s: Dictionary, hp: Array) -> Vector2:
	var h := half(s)
	return s.p + Vector2(float(hp[0]) * h.x, float(hp[1]) * h.y).rotated(float(s.get("a", 0.0)))

func in_arc(s: Dictionary, hp: Array, at: Vector2) -> bool:
	var from := hp_pos(s, hp)
	var centre := float(s.get("a", 0.0)) + float(hp[2])
	return absf(wrapf((at - from).angle() - centre, -PI, PI)) <= float(hp[3])

## A turreted enemy engaging you. Heavies and capitals turn side-on to
## bring their broadside to bear and keep you at range; each turret fires
## only inside its arc, with its share of the ship's firepower.
func turret_fire(s: Dictionary, dt: float):
	var id := int(s.id)
	var st: Dictionary = ai.get(id, {})
	if st.is_empty():
		st = {"cds": []}
		ai[id] = st
	var hps := hardpoints(s)
	var cds: Array = st.get("cds", [])
	while cds.size() < hps.size():
		cds.append(rng.randf_range(0.2, 1.0))
	st.cds = cds
	if g.foeab.winding.has(id) and g.sboss.on(s):
		return               # a big attack is coming: all it does (space_boss.gd)
	var sz := size_of(s)
	var me: Vector2 = g.S.player
	# broadside: big ships swing side-on to you (whichever side is nearer)
	if sz in ["heavy", "capital"] and not g.combat.cls(str(s.cls)).get("static", false):
		var a := float(s.get("a", 0.0))
		var to: float = (me - s.p).angle()
		var side := PI * 0.5 if wrapf(to - a, -PI, PI) > 0.0 else -PI * 0.5
		var good: int = g.fparts.side(s)       # the side that still has guns (foe_parts.gd)
		if good != 0:
			side = PI * 0.5 * good
		var want: float = to - side
		var turn: float = TURN.get(sz, 0.8) * lerpf(0.35, 1.0, g.combat.esub(s, "engines"))
		s.a = a + clampf(wrapf(want - a, -PI, PI), -turn * dt, turn * dt)
	if not g.cover.sees(s):
		return               # a rock between you and it
	var cad: float = ENEMY_CADENCE.get(sz, 0.4) / (g.foeab.rate(s) if g.get("foeab") != null else 1.0)
	for i in range(hps.size()):
		cds[i] = float(cds[i]) - dt
		if float(cds[i]) > 0.0 or not in_arc(s, hps[i], me):
			continue
		cds[i] = cad
		var from := hp_pos(s, hps[i])
		var k := 1.0
		var guns = g.fparts.guns_of(s, hps, i)
		if guns != null:
			if guns.is_empty():
				continue           # shot off
			from = g.fparts.pos(s, g.fparts.defs(s)[guns[rng.randi() % guns.size()]])
			k = float(guns.size()) / g.fparts.full / maxf(0.35, g.combat.esub_guns(s))      # the others fire as hard as ever
		var aim := lead(from, me, g.S.velocity, ENEMY_BOLT_SPEED * ENEMY_SPEED_K.get(g.sguns.enemy_kind(str(s.fac), sz), 1.0), vel(s))
		# turret gunners are good but not perfect
		enemy_shot(s, (aim - from).normalized().rotated(rng.randf_range(-0.06, 0.06)), cad * k / float(hps.size()), from)

func enemy_shot(s: Dictionary, dir: Vector2, cad: float, at := Vector2.INF):
	var c = g.combat
	var dmg: float = c.dps(s) * float(c.COUNTER[str(s.cls)][c.flag_size()]) * float(OWN_EASE[c.flag_size()]) * cad * (g.sboss.FIRE if g.sboss.on(s) else 1.0)
	if dmg <= 0.0:
		return   # guns knocked out
	if not g.gheat.foe_shot(s, cad):
		return   # too hot: venting (gun_heat.gd)
	var from: Vector2 = s.p + dir * HitShape.edge(float(s.get("a", 0.0)), half(s), dir) if at == Vector2.INF else at + dir * 6.0
	# stage 2: each faction flies its own gun (ship_guns.gd FAC_GUN)
	var k: String = g.sguns.enemy_kind(str(s.fac), size_of(s))
	var spd: float = ENEMY_BOLT_SPEED * ENEMY_SPEED_K.get(k, 1.0)
	spawn(from, dir * spd + vel(s) * 0.5, ENEMY_RANGE * 1.2 / spd, dmg, 1, str(s.fac), KINDS.find(k))
	if from.distance_squared_to(g.S.player) < 900.0 * 900.0:
		g.cfx.muzzle(from, dir, 1, bolt_col(str(s.fac)), "sw_enemy" if k == "laser" else str(g.sguns.t(k).sfx))

# ------------------------------------------------------------------ step

## Per frame on the current planet. combat.step_player calls it; the
## world step (step_world_bolts) covers frames where step_player didn't run.
func step(wi: int, dt: float):
	stepped = true
	dash_cd = maxf(0.0, dash_cd - dt)
	dash_vis = maxf(0.0, dash_vis - dt * 3.0)
	var w: Dictionary = g.S.worlds[wi]
	var ws: Array = w.get("warships", [])
	# measured velocities, for leads and pips
	if dt > 0.0:
		var live := {}
		for s in ws:
			var id := int(s.id)
			live[id] = true
			var e = seen.get(id)
			if e == null:
				seen[id] = [s.p, Vector2.ZERO]
			else:
				var v: Vector2 = (s.p - (e[0] as Vector2)) / dt
				seen[id] = [s.p, (e[1] as Vector2).lerp(v, 0.5) if v.length() < 2000.0 else Vector2.ZERO]
		for id in seen.keys():
			if not live.has(id):
				seen.erase(id)
				ai.erase(id)
				bubble.erase(id)
	for id in bubble.keys():
		bubble[id] = float(bubble[id]) - dt * 3.0
		if float(bubble[id]) <= 0.0:
			bubble.erase(id)
	g.cover.step(dt)
	step_bolts(wi, ws, dt)
	g.cfx.step(dt)
	g.fwounds.step(dt)
	g.fparts.step(dt)
	g.gheat.step(dt)
	if g.get("abilities") != null:
		g.abilities.step(wi, dt)
	g.sboss.step(wi, dt)
	if g.get("foeab") != null:
		g.foeab.step(wi, dt)
	if g.get("ults") != null:
		g.ults.step(wi, dt)

## From combat.step_world on the current planet: bolts keep flying on
## frames where step_player didn't run (your ship down, tests).
func step_world_bolts(wi: int, dt: float):
	if stepped:
		stepped = false
		return
	if not g.battle.cur.is_empty():
		g.cover.step(dt)          # the fleets fight on while you are in your pod
		g.gheat.step(dt)
	step_bolts(wi, g.S.worlds[wi].get("warships", []), dt)

func step_bolts(wi: int, ws: Array, dt: float):
	now.clear()
	var rocky: bool = g.cover.some()      # asteroids and wrecks stop shots (cover.gd)
	var i := b_pos.size() - 1
	while i >= 0:
		if i >= b_pos.size():
			i = b_pos.size() - 1
			continue
		b_life[i] -= dt
		var a: Vector2 = b_pos[i]
		var b: Vector2 = a + b_vel[i] * dt
		var hit := false
		if rocky:
			var wall: Vector2 = g.cover.stop(a, b)
			if wall != Vector2.INF:
				_remove(i)
				g.cover.stats.stopped = int(g.cover.stats.stopped) + 1
				if not g.smoke:
					g.fx_debris(wall, (a - b).normalized(), 0, 3)
					g.blasts.add(wall, 7.0, 0.0, 8.0, "pop", Vector2.ZERO, true)
				i -= 1
				continue
		if b_own[i] == 0:
			for s in ws:
				if not g.pilot.targetable(s):
					continue
				if crosses(s, a, b):
					hit = true
					player_hit(wi, s, b_dmg[i], skin(s, a, b), KINDS[b_kind[i]])
					break
			if not hit and (g.life.struck(a, b, b_dmg[i]) or g.drifter.struck(a, b, b_dmg[i]) or g.gentle.struck(a, b, b_dmg[i])):
				hit = true
		elif not g.combat.flag_down() and not g.pilot.claim_pending():
			if crosses_me(a, b):
				hit = true
				var dmg := b_dmg[i]
				var fac := b_fac[i]
				var from := a - b_vel[i].normalized() * 40.0
				var pierce: float = g.sguns.enemy_pierce(KINDS[b_kind[i]])
				_remove(i)
				g.combat.hit_player(dmg, fac, from, pierce)
				i -= 1
				continue
		if hit or b_life[i] <= 0.0:
			_remove(i)
		else:
			b_pos[i] = b
		i -= 1

## True when a hit at `at` lands on the engine block of a big ship: behind
## its centre, from astern. Engines are the weak point: more damage, and it
## wears the engines whatever part you are aiming at.
func engine_hit(s: Dictionary, at: Vector2) -> bool:
	if not size_of(s) in ENGINE_SIZES or g.combat.cls(str(s.cls)).get("static", false):
		return false
	var local: Vector2 = (at - s.p).rotated(-float(s.get("a", 0.0)))
	return local.x < -half(s).x * ENGINE_BACK

func player_hit(wi: int, s: Dictionary, dmg: float, at: Vector2, kind := "laser"):
	var had := float(s.get("sh", 0.0))
	var hp0 := float(s.get("hp", 0.0))
	if had > 0.0:
		bubble[int(s.id)] = 1.0
	var killed := false
	var part: String = g.fparts.mark(s, at, at - g.S.player if at.distance_squared_to(g.S.player) > 1.0 else s.p - at, g.combat.pilot_aim())
	if part == "engines" and g.combat.pilot_aim() == "" or engine_hit(s, at):
		if part != "engines":
			g.fparts.mark(s, at, at - g.S.player, "engines")
		var keep: String = g.pilot.aim_sub
		g.pilot.aim_sub = "engines"
		var was: float = g.combat.esub(s, "engines")
		killed = g.sguns.apply(wi, s, dmg * ENGINE_MULT, kind)
		g.pilot.aim_sub = keep
		var now: float = g.combat.esub(s, "engines")
		if not killed and now < was and int(was * 4.0) != int(now * 4.0) and now > 0.0:
			g.float_text(s.p + Vector2(0, -34), "ENGINES %d%%" % int(now * 100.0), Color("#ffb347"))
	else:
		killed = g.sguns.apply(wi, s, dmg, kind)
	g.fparts.on = {}
	if not killed and had > 0.0 and float(s.get("sh", 0.0)) <= 0.0 and float(s.get("hp", 0.0)) > 0.0:
		g.float_text(s.p + Vector2(0, -26), "SHIELDS DOWN", Color("#8fd8ff"))
	# hit feedback (combat_fx.gd); a kill marks itself from combat.destroy
	if not killed:
		g.cfx.landed(s, at, had > 0.0, float(s.get("hp", 0.0)) < hp0, false, HIT_R.get(size_of(s), 14.0))

## The colour of round i: yours by gun type, theirs by faction.
func round_col(i: int) -> Color:
	return g.sguns.t(KINDS[b_kind[i]]).col if b_own[i] == 0 else bolt_col(b_fac[i])

## Bolt colour: yours warm gold, the enemy's in its faction's glow.
func bolt_col(fac: String) -> Color:
	if fac == "you":
		return BOLT_COL
	var c: Color = g.combat_view.glow(fac) if g.get("combat_view") != null else Color("#ff6a5a")
	return c.lerp(Color("#ff6a5a"), 0.35)

# --------------------------------------------------------------- drawing

func draw(dr, wi: int):
	var ci: CanvasItem = dr.ci
	var lw := 1.5 / maxf(0.25, g.zoom)
	# bolts (combat overhaul stage 1): a soft glow, a hot core and a bright
	# head, longer and thicker than before so you can follow your fire
	# stage 2: each gun type has its own look (yours in the type's colour,
	# the enemy's in its faction's): railgun slugs leave a long streak,
	# cannon rounds are short heavy tracers, pellets are small
	# the rounds themselves are models (art/strikes.gd): then only the soft
	# streak behind each is drawn here
	var cols := {}
	var solid: bool = g.strikes.on()
	for i in range(b_pos.size()):
		var f: String = b_fac[i]
		var mine := b_own[i] == 0
		var kd: int = b_kind[i]
		var ck := f + str(kd)
		if not cols.has(ck):
			cols[ck] = round_col(i)
		var col: Color = cols[ck]
		var dir: Vector2 = b_vel[i].normalized()
		var tl: float = [26.0, 14.0, 9.0, 70.0, 22.0][kd] if mine else [18.0, 12.0, 9.0, 48.0, 18.0][kd]
		var tail: Vector2 = b_pos[i] - dir * tl
		var w: float = lw * (1.0 if mine else 1.15) * [1.0, 1.35, 0.6, 0.9, 1.1][kd]
		if solid:
			ci.draw_line(tail - Vector2(0, g.strikes.rise()), b_pos[i] - Vector2(0, g.strikes.rise()), Color(col, 0.16), w * 5.0)
			continue
		if kd == 4:
			# distortion: a wavering violet bolt
			tail += Vector2(-dir.y, dir.x) * sin(g.time * 40.0 + i) * 3.0
		ci.draw_line(tail, b_pos[i], Color(col, 0.22), w * 7.0)
		ci.draw_line(tail.lerp(b_pos[i], 0.25), b_pos[i], Color(col, 0.75), w * 3.0)
		ci.draw_line(tail.lerp(b_pos[i], 0.55), b_pos[i], col.lightened(0.7), w * 1.4)
		ci.draw_circle(b_pos[i], w * 2.0, col.lightened(0.8))
	g.cfx.draw(ci, lw)
	var w: Dictionary = g.S.worlds[wi]
	if g.get("abilities") != null:
		g.abilities.draw(ci, w, lw)
		if g.get("ults") != null:
			g.ults.draw(ci, w, lw)
	# shield bubbles on the ships you hit
	for id in bubble:
		var s: Dictionary = g.combat.find(w, int(id))
		if not s.is_empty():
			var r: float = g.strikes.bubble(s, HIT_R.get(size_of(s), 14.0) * 1.5)
			ci.draw_arc(s.p, r, 0.0, TAU, 24, Color(0.55, 0.88, 1.0, float(bubble[id]) * (0.2 if solid else 0.7)), lw * 1.6)
	# lead marker: where to put the nose to hit the ship your guns are on
	var t: Dictionary = g.combat.find(w, target_id)
	if not t.is_empty() and in_fight():
		draw_weak_points(ci, t, lw)
	if g.get("tactics") != null:
		g.tactics.draw(ci, w, lw)
	if not t.is_empty() and in_fight() and not g.combat.flag_down():
		var p := pip(t)
		var on: bool = absf(wrapf((p - g.S.player).angle() - float(g.S.facing), -PI, PI)) < GIMBAL
		p += g.fparts.aim_rise(t)
		var col := Color("#8fe07a") if on else Color("#5fe3ff")
		var k := 6.0 / maxf(0.5, g.zoom)
		ci.draw_dashed_line(g.fparts.aim(t) + g.fparts.aim_rise(t), p, Color(col, 0.35), lw, 4.0 / maxf(0.5, g.zoom))
		ci.draw_polyline(PackedVector2Array([p + Vector2(0, -k), p + Vector2(k, 0), p + Vector2(0, k), p + Vector2(-k, 0), p + Vector2(0, -k)]), col, lw * 1.4)
		if on:
			ci.draw_circle(p, k * 0.3, col)
	if dash_vis > 0.0 and not solid:       # else the engines flare (art/strikes.gd)
		var v: Vector2 = g.S.velocity
		if v.length() > 1.0:
			for j in range(3):
				ci.draw_line(g.S.player - v.normalized() * (10.0 + j * 9.0), g.S.player - v.normalized() * (18.0 + j * 9.0 + 30.0 * dash_vis), Color(0.6, 0.9, 1.0, dash_vis * 0.5), lw * (3.0 - j))

## On the ship your guns are on: its turrets' firing arcs (faint wedges,
## so you can see the blind spots) and, on big ships, the engine block.
func draw_weak_points(ci: CanvasItem, t: Dictionary, lw: float):
	var sz := size_of(t)
	var a := float(t.get("a", 0.0))
	var r: float = maxf(HIT_R.get(sz, 14.0), half(t).y)
	if not fixed(t):
		var hps := hardpoints(t)
		for i in range(hps.size()):
			var hp: Array = hps[i]
			var guns = g.fparts.guns_of(t, hps, i)
			if float(hp[3]) >= PI or (guns != null and guns.is_empty()):
				continue
			var p := hp_pos(t, hp)
			var c := a + float(hp[2])
			var reach := r * 2.6 + 40.0
			var live := in_arc(t, hp, g.S.player)
			var col := Color(1.0, 0.42, 0.35, 0.28 if live else 0.12)
			ci.draw_line(p, p + Vector2.from_angle(c - float(hp[3])) * reach, col, lw)
			ci.draw_line(p, p + Vector2.from_angle(c + float(hp[3])) * reach, col, lw)
			ci.draw_arc(p, reach, c - float(hp[3]), c + float(hp[3]), 16, col, lw)
	if g.fparts.draw(ci, t, lw):
		return                 # every part she has left (foe_parts.gd)
	if sz in ENGINE_SIZES and not g.combat.cls(str(t.cls)).get("static", false):
		var e: Vector2 = t.p + Vector2(-half(t).x * 0.8, 0).rotated(a)
		var k: float = g.combat.esub(t, "engines")
		var pulse := 0.55 + 0.45 * sin(g.time * 6.0)
		var col := Color(1.0, 0.7, 0.25, (0.5 + 0.4 * pulse) if k > 0.0 else 0.25)
		ci.draw_arc(e, r * 0.32, a + PI * 0.5, a + PI * 1.5, 12, col, lw * 2.0)
		ci.draw_arc(e, r * 0.32, 0.0, TAU, 16, Color(col, col.a * 0.4), lw)
