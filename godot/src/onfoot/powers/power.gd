extends RefCounted
## What every power of a set of armour is built on (onfoot/powers.gd): the
## empty answers, and the pieces they share. A set's own file has NAME, DOES
## (one or two sentences for the shops), COL (its light), COST (of the meter,
## for a use), REGROW (a second) and FEED (for a point of damage by your gun),
## and overrides what it needs.
##
## Models: vx_pw_<set>_* from art/voxel/pipeline/set_powers.py.

const Limbs := preload("res://src/art/limbs.gd")
const HitShape := preload("res://src/core/hit_shape.gd")
const Body := preload("res://src/onfoot/duels/body.gd")
const Gait := preload("res://src/onfoot/gait.gd")
const Blasts := preload("res://src/art/blasts.gd")

const PX := 0.75                 # a fine voxel in world units
const RING := 33.0               # the radius of its model, in world units
const ARM := 4.2                 # shoulder to elbow and elbow to hand, world voxels
const FORE := 4.4
const SHOULDER := Vector3(0, 6.2, 23.5)

var s                            # the scene
var m:                           # powers.gd (not kept: it keeps us)
	get:
		return s.might
var g
var now := {}                    # the pose of your hands, eased (_ease())

func _init(power):
	s = power.s
	g = power.g

func press():
	pass

func busy() -> bool:
	return false

func attack() -> bool:
	return false

func special():
	pass

func held(aiming: bool) -> bool:
	return aiming

func away():
	pass

func kill(_e: Dictionary):
	pass

## The set comes off.
func off():
	away()

func guard(dmg: float, _from: Vector2, _air: bool) -> float:
	return dmg

func fall() -> bool:
	return false

func pace() -> float:
	return 1.0

func pose() -> String:
	return ""

func lift() -> float:
	return 0.0

func under() -> bool:
	return false

func step(_dt: float):
	pass

func draw(_v):
	pass

func ammo_text() -> String:
	return ""

func hints() -> Array:
	return []

func tiles() -> Array:
	return [tile(str(m.KITS[m.key].NAME), "melee")]

## Its tile on the HUD: the meter, and whether there is enough for a use.
func tile(what: String, icon: String, on := false) -> Dictionary:
	var cost := float(m.KITS[m.key].COST)
	return {"icon": icon, "name": what, "col": m.col(), "key": g.controls.label("melee"), "hot": on, "dim": not m.can(cost),
		"cd": snappedf(clampf(1.0 - m.charge / cost, 0.0, 1.0), 0.05)}

# --------------------------------------------------------------- hitting

func foe(e: Dictionary) -> bool:
	return not e.dead and not e.get("surrendered", false)

## Can this one be thrown about?
func loose(e: Dictionary) -> bool:
	return foe(e) and not s.duel.owns(e) and str(e.get("role", "")) != "turret"

## Everyone within reach in front of you: arc_pairs.gd's own cut.
func strike(dmg: float, reach: float, arc: float, push: float, breaks: bool, not_: Array, wild := true) -> int:
	return s.pair._strike(dmg, reach, arc, push, breaks, not_, wild, m.col())

func hurt(e: Dictionary, dmg: float, from: Vector2, breaks := true):
	s.hurt_enemy(e, dmg * g.personal.dmg_mult(), from, breaks and not s.duel.owns(e))
	s.sparks.append({"p": e.p, "t": 0.25, "col": m.col()})

func load_gun(hits: int):
	s.pair._load(hits)

## Off their feet for t seconds, heels towards `from`.
func floor_(e: Dictionary, t: float, from: Vector2):
	if not loose(e):
		return
	e.stagger = maxf(float(e.get("stagger", 0.0)), t)
	e.shield_down = maxf(float(e.get("shield_down", 0.0)), s.SHIELD_DOWN)
	if s.flies(e) or e.dead:
		return
	e.floored = t
	e.floored_t = t
	e.floored_a = (from - e.p).angle() if from.distance_to(e.p) > 1.0 else float(e.face)

func push(e: Dictionary, by: Vector2):
	if loose(e):
		e.p = s.move(e.p, by, 6.0) if not s.flies(e) else s.fly(e.p, by)

## Take you up to `far` along dir, stopping at walls; false when one did.
func go(by: Vector2) -> bool:
	var was: Vector2 = s.player.p
	s.player.p = s.move(was, by, 7.0)
	return (s.player.p - was).dot(by.normalized()) > by.length() * 0.55

# ----------------------------------------------------------------- looks

func snd(n: String, db := 0.0):
	g.audio.play(n, Vector2.ZERO, db)

## Move your hands towards a pose: {rh, lh} (forward, right, up, in fine
## voxels) and whatever else it holds as Vector3.
func _ease(want: Dictionary, dt: float, rate := 20.0):
	var k := 1.0 - exp(-dt * rate)
	for q in want:
		now[q] = (now[q] as Vector3).lerp(want[q], k) if now.has(q) else want[q]

func way() -> Basis:
	return Basis(Vector3(0, 0, 1), s.acts.face(float(s.player.face)))

func feet() -> Vector3:
	var at: Vector2 = s.player.p
	return Vector3(at.x, at.y, s.ground_lift(at) + s.player_bob(pose()))

static func axes(x: Vector3, up: Vector3) -> Basis:
	return Limbs.aim(x, up)

## A piece of light, its middle at c.
func light(v, part: String, c: Vector3, w: Basis, order: float, big := 1.0, melt := 0.0, heat := 0.0):
	var n: String = "vx_pw_" + part
	var sp = v.sprite(n)
	if sp != null and melt < 1.0 and big > 0.01:
		v.put_limb(n, c, w, Vector3(0, 0, float(sp.depth) * float(sp.get("fine", 1.0)) * 0.5), 0.5 * big, maxf(0.0, melt), order, -INF, INF, v.energy(m.col(), heat).r)

## Which way a face of light over you looks: at whoever is watching, and a
## little the way you do.
func looks() -> Basis:
	return Basis(Vector3(0, 0, 1), PI * 0.5 - 0.5 * cos(float(s.player.face)))

## A flat piece of light on the floor, under everyone.
func flat(v, part: String, p: Vector2, a: float, r: float, melt := 0.0, heat := 0.0):
	light(v, part, Vector3(p.x, p.y, s.ground_lift(p) + 1.2), Basis(Vector3(0, 0, 1), a), p.y - 300.0, r, melt, heat)

## A ring of light on the floor, r world units across from its middle.
func ring(v, p: Vector2, r: float, melt := 0.0, heat := 0.0):
	flat(v, "ring", p, 0.0, r / RING, melt, heat)

## Which side of you a point is on: what to draw it at.
func order_at(v, q: Vector3) -> float:
	var d: float = v.near(q) - v.near(feet() + Vector3(0, 0, 15.0))
	return s.player.p.y + 0.1 + (0.02 if d >= 0.0 else -0.02) + clampf(d * 0.001, -0.015, 0.015)

## Your arms in the pose of `now`. Returns [right hand, left hand].
func arms(v) -> Array:
	var o := feet()
	var w := way()
	var out: Array = []
	for sd in [1.0, -1.0]:
		var sh := o + w * (SHOULDER * Vector3(1, sd, 1)) * PX
		var b := Body.bend(sh, o + w * (now.rh if sd > 0.0 else now.lh) * PX, ARM * 1.5, FORE * 1.5, w * Vector3(-0.4, sd * 0.8, -0.7))
		var el: Vector3 = b[0]
		var ha: Vector3 = b[1]
		v.put_limb("vx_pw_%s_arm" % m.key, sh, Limbs.aim(el - sh, Vector3(0, 0, 1)), Vector3(-ARM * 0.5, 0, 3), 1.0, 0.0, order_at(v, sh.lerp(el, 0.5)))
		v.put_limb("vx_pw_%s_fore" % m.key, el, Limbs.aim(ha - el, Vector3(0, 0, 1)), Vector3(-FORE * 0.5, 0, 3), 1.0, 0.0, order_at(v, el.lerp(ha, 0.6)) + 0.001)
		out.append([ha, (ha - el).normalized()])
	return out

## You as a hologram, standing at p: what the light of the suit leaves behind.
## ps: a pose of personal.gd draw().
func ghost(v, p: Vector2, a: float, ps: String, melt: float, heat := 0.0):
	var up := ps.get_slice("_", 0)
	var legs := ps
	var hold := Gait.arms_of(ps)
	if up in ["aim", "low"]:
		legs = ps.get_slice("_", 1) if ps.contains("_") else "idle"
		var how: String = "rifle" if g.personal.g == null else "pistol" if g.personal.st().guns.is_empty() else str(g.personal.gun_stats(g.personal.gun()).get("hold", "pistol"))
		hold = {"aim": "aim", "low": "lowp"}[up] if how == "pistol" else {"aim": "rifle", "low": "low"}[up]
	var way_ := Basis(Vector3(0, 0, 1), a)
	var z: float = s.ground_lift(p)
	var k := 0
	for n in ["vx_chr_body_" + (hold + ("" if legs == "idle" else "_" + legs) if up in ["aim", "low"] else ps), "vx_chr_legs_%s_%s" % [m.key, legs], "vx_chr_torso_" + m.key, "vx_chr_arms_%s_%s" % [m.key, hold], "vx_chr_helmet_" + m.key]:
		var sp = v.sprite(n) if v.has_sprite(n) else null
		if sp != null:
			v.put_limb(n, Vector3(p.x, p.y, z + float(sp.get("base", 0)) * 1.5 * float(sp.get("fine", 1.0))), way_, Vector3.ZERO, 1.0, clampf(melt, 0.0, 0.97), p.y + 0.1 + 0.001 * k, -INF, INF, v.energy(m.col(), heat).r)
		k += 1
