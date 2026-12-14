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
##
## Everything here is runtime only: bolts, attack-run phases and measured
## velocities are not saved (warships keep their saved p, hp and sh).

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
const HIT_R := {"small": 10.0, "light": 14.0, "medium": 20.0, "heavy": 30.0, "capital": 44.0}
const TURN := {"small": 3.4, "light": 2.4, "medium": 1.5, "heavy": 0.9, "capital": 0.6}
const ENEMY_CADENCE := {"small": 0.22, "light": 0.3, "medium": 0.45, "heavy": 0.6, "capital": 0.7}

var g
# bolts in flight
var b_pos := PackedVector2Array()
var b_vel := PackedVector2Array()
var b_life := PackedFloat32Array()
var b_dmg := PackedFloat32Array()
var b_own := PackedByteArray()       # 0 = yours, 1 = enemy
var b_fac: Array[String] = []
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
	b_pos.clear(); b_vel.clear(); b_life.clear(); b_dmg.clear(); b_own.clear(); b_fac.clear()
	ai.clear(); seen.clear(); bubble.clear()

func size_of(s: Dictionary) -> String:
	return str(g.combat.SIZE.get(str(s.cls), "light"))

func fixed(s: Dictionary) -> bool:
	return str(s.cls) in FIXED

## Measured velocity of a warship (from how far it moved last frame).
func vel(s: Dictionary) -> Vector2:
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
	return lead(g.S.player, t.p, vel(t), BOLT_SPEED, g.S.velocity)

# ------------------------------------------------------------ your ship

## True while you are in a fight: a hostile in gun range, or one still on
## its attack run (they loop out past gun range between passes).
func in_fight() -> bool:
	if g.pilot.engaged():
		return true
	for s in g.S.worlds[int(g.S.current)].get("warships", []):
		if str(s.get("state", "")) == "engage" and not s.get("disabled", false) and g.combat.foe_of_player(s) and s.p.distance_squared_to(g.S.player) < 650.0 * 650.0:
			return true
	return false

## Angle the nose should turn to in a fight, or null to fly as normal.
func want_face():
	if not in_fight():
		return null
	if face_at != null:
		return ((face_at as Vector2) - g.S.player).angle()
	if trigger_held:
		var t: Dictionary = g.combat.find(g.S.worlds[int(g.S.current)], target_id)
		if not t.is_empty():
			return (pip(t) - g.S.player).angle()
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
	gun_cd -= dt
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
	if gun_cd < -GUN_CADENCE:
		gun_cd = 0.0

func spawn(p: Vector2, v: Vector2, life: float, dmg: float, own: int, fac: String):
	if b_pos.size() > 400:
		return
	b_pos.append(p); b_vel.append(v); b_life.append(life); b_dmg.append(dmg); b_own.append(own); b_fac.append(fac)

func _remove(i: int):
	b_pos.remove_at(i); b_vel.remove_at(i); b_life.remove_at(i); b_dmg.remove_at(i); b_own.remove_at(i); b_fac.remove_at(i)

# ---------------------------------------------------------- enemy ships

## A fixed-gun enemy engaging you: attack runs. Turn in on your lead point,
## fire when the nose is on you, break off past you, loop round, repeat.
func attack_run(wi: int, s: Dictionary, dt: float):
	var id := int(s.id)
	var st: Dictionary = ai.get(id, {})
	if st.is_empty():
		st = {"phase": "run", "t": 0.0, "side": 1.0 if rng.randf() < 0.5 else -1.0, "cd": rng.randf_range(0.3, 0.9),
			"v": Vector2.from_angle(float(s.get("a", 0.0))) * 60.0, "brk": Vector2.ZERO}
		ai[id] = st
	var sz := size_of(s)
	var spd: float = float(g.combat.cls(str(s.cls)).spd) * lerpf(0.35, 1.0, g.combat.esub(s, "engines"))
	var turn: float = TURN.get(sz, 2.0)
	var me: Vector2 = g.S.player
	var to_me: Vector2 = me - s.p
	var d := to_me.length()
	st.t = float(st.t) + dt
	st.cd = float(st.cd) - dt
	var want: Vector2
	if st.phase == "run":
		want = lead(s.p, me, g.S.velocity, ENEMY_BOLT_SPEED, st.v)
		# a little jink so they aren't a straight line to shoot down
		want += Vector2.from_angle(to_me.angle() + PI * 0.5) * sin(float(st.t) * 3.1 + id) * 24.0
		if d < 95.0 or float(st.t) > 5.0:
			# break off: past you and out to one side, then come round again
			st.phase = "break"
			st.t = 0.0
			st.side = -float(st.side) if rng.randf() < 0.4 else float(st.side)
			var out := to_me.normalized() if d > 1.0 else Vector2.from_angle(float(s.get("a", 0.0)))
			st.brk = me + out.rotated(0.9 * float(st.side)) * rng.randf_range(320.0, 440.0)
	else:
		want = st.brk
		if float(st.t) > rng.randf_range(1.6, 2.6) or s.p.distance_to(st.brk) < 40.0:
			st.phase = "run"
			st.t = 0.0
	# turn the nose, thrust along it (fighters can't strafe)
	var a := float(s.get("a", to_me.angle()))
	var diff := wrapf((want - s.p).angle() - a, -PI, PI)
	a += clampf(diff, -turn * dt, turn * dt)
	s.a = a
	var fwd := Vector2.from_angle(a)
	var throttle := 1.0 if st.phase == "break" else clampf(d / 260.0, 0.55, 1.0)
	st.v = (st.v as Vector2).lerp(fwd * spd * throttle, minf(1.0, dt * 2.2))
	s.p = s.p + (st.v as Vector2) * dt
	s.state = "engage"
	# guns: only with the nose on you, in range, and guns working
	if st.phase == "run" and absf(diff) < 0.22 and d < ENEMY_RANGE and float(st.cd) <= 0.0:
		var cad: float = ENEMY_CADENCE.get(sz, 0.3)
		st.cd = cad
		enemy_shot(s, fwd, cad)

## A turreted enemy engaging you: holds at range and fires from any angle.
func turret_fire(s: Dictionary, dt: float):
	var id := int(s.id)
	var st: Dictionary = ai.get(id, {})
	if st.is_empty():
		st = {"cd": rng.randf_range(0.2, 1.0)}
		ai[id] = st
	st.cd = float(st.get("cd", 0.0)) - dt
	if float(st.cd) > 0.0:
		return
	var cad: float = ENEMY_CADENCE.get(size_of(s), 0.4)
	st.cd = cad
	var aim := lead(s.p, g.S.player, g.S.velocity, ENEMY_BOLT_SPEED, vel(s))
	# turret gunners are good but not perfect
	enemy_shot(s, (aim - s.p).normalized().rotated(rng.randf_range(-0.06, 0.06)), cad)

func enemy_shot(s: Dictionary, dir: Vector2, cad: float):
	var c = g.combat
	var dmg: float = c.dps(s) * float(c.COUNTER[str(s.cls)][c.flag_size()]) * cad
	if dmg <= 0.0:
		return   # guns knocked out
	var from: Vector2 = s.p + dir * HIT_R.get(size_of(s), 14.0)
	spawn(from, dir * ENEMY_BOLT_SPEED + vel(s) * 0.5, ENEMY_RANGE * 1.2 / ENEMY_BOLT_SPEED, dmg, 1, str(s.fac))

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
	step_bolts(wi, ws, dt)

## From combat.step_world on the current planet: bolts keep flying on
## frames where step_player didn't run (your ship down, tests).
func step_world_bolts(wi: int, dt: float):
	if stepped:
		stepped = false
		return
	step_bolts(wi, g.S.worlds[wi].get("warships", []), dt)

func step_bolts(wi: int, ws: Array, dt: float):
	var i := b_pos.size() - 1
	while i >= 0:
		if i >= b_pos.size():
			i = b_pos.size() - 1
			continue
		b_life[i] -= dt
		var a: Vector2 = b_pos[i]
		var b: Vector2 = a + b_vel[i] * dt
		var hit := false
		if b_own[i] == 0:
			for s in ws:
				if not g.pilot.targetable(s):
					continue
				var r: float = HIT_R.get(size_of(s), 14.0)
				if Geometry2D.get_closest_point_to_segment(s.p, a, b).distance_to(s.p) < r:
					hit = true
					player_hit(wi, s, b_dmg[i], b)
					break
		elif not g.combat.flag_down() and not g.pilot.claim_pending():
			var me: Vector2 = g.S.player
			if Geometry2D.get_closest_point_to_segment(me, a, b).distance_to(me) < 13.0:
				hit = true
				var dmg := b_dmg[i]
				var fac := b_fac[i]
				var from := a - b_vel[i].normalized() * 40.0
				_remove(i)
				g.combat.hit_player(dmg, fac, from)
				i -= 1
				continue
		if hit or b_life[i] <= 0.0:
			if hit and not g.smoke:
				g.fx_spark(b, Color("#ffd27a"), 4.0)   # (global randf: kept out of tests)
			_remove(i)
		else:
			b_pos[i] = b
		i -= 1

func player_hit(wi: int, s: Dictionary, dmg: float, at: Vector2):
	var had := float(s.get("sh", 0.0))
	if had > 0.0:
		bubble[int(s.id)] = 1.0
	g.combat.player_damage(wi, s, dmg)
	if had > 0.0 and float(s.get("sh", 0.0)) <= 0.0 and float(s.get("hp", 0.0)) > 0.0:
		g.float_text(s.p + Vector2(0, -26), "SHIELDS DOWN", Color("#8fd8ff"))

# --------------------------------------------------------------- drawing

func draw(dr, wi: int):
	var ci: CanvasItem = dr.ci
	var lw := 1.5 / maxf(0.25, g.zoom)
	for i in range(b_pos.size()):
		var col := Color("#ffd27a") if b_own[i] == 0 else Color("#ff6a5a")
		var tail: Vector2 = b_pos[i] - b_vel[i].normalized() * (16.0 if b_own[i] == 0 else 11.0)
		ci.draw_line(tail, b_pos[i], Color(col, 0.55), lw * 2.6)
		ci.draw_line(tail.lerp(b_pos[i], 0.5), b_pos[i], col.lightened(0.5), lw * 1.3)
	var w: Dictionary = g.S.worlds[wi]
	# shield bubbles on the ships you hit
	for id in bubble:
		var s: Dictionary = g.combat.find(w, int(id))
		if not s.is_empty():
			var r: float = HIT_R.get(size_of(s), 14.0) * 1.5
			ci.draw_arc(s.p, r, 0.0, TAU, 24, Color(0.55, 0.88, 1.0, float(bubble[id]) * 0.7), lw * 1.6)
	# lead marker: where to put the nose to hit the ship your guns are on
	var t: Dictionary = g.combat.find(w, target_id)
	if not t.is_empty() and in_fight() and not g.combat.flag_down():
		var p := pip(t)
		var on: bool = absf(wrapf((p - g.S.player).angle() - float(g.S.facing), -PI, PI)) < GIMBAL
		var col := Color("#8fe07a") if on else Color("#5fe3ff")
		var k := 6.0 / maxf(0.5, g.zoom)
		ci.draw_dashed_line(t.p, p, Color(col, 0.35), lw, 4.0 / maxf(0.5, g.zoom))
		ci.draw_polyline(PackedVector2Array([p + Vector2(0, -k), p + Vector2(k, 0), p + Vector2(0, k), p + Vector2(-k, 0), p + Vector2(0, -k)]), col, lw * 1.4)
		if on:
			ci.draw_circle(p, k * 0.3, col)
	if dash_vis > 0.0:
		var v: Vector2 = g.S.velocity
		if v.length() > 1.0:
			for j in range(3):
				ci.draw_line(g.S.player - v.normalized() * (10.0 + j * 9.0), g.S.player - v.normalized() * (18.0 + j * 9.0 + 30.0 * dash_vis), Color(0.6, 0.9, 1.0, dash_vis * 0.5), lw * (3.0 - j))
