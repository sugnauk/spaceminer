extends RefCounted
## Sliding into somebody (scene.tackles): their legs go from under them and
## they lie there long enough for you to finish it. rolls.gd move() calls
## step() all through a slide. Whatever puts somebody on their back (a slide, a
## door in the face, an armour's power) does it with fell(), and draw() shows it.
##  * KINDS: your armour's weight says how many a slide takes and how long they
##    stay down. Light and medium armour stops at a riot shield (it is knocked
##    aside) and does nothing to a boss; heavy goes through.
##  * Shots and strikes on somebody down hit harder (worth()).
##  * Somebody who has just been down has their feet planted for FIRM_T: a
##    slide shoves them, no more, so nobody can be kept on the floor.

const REACH := 13.0              # from you to the edge of them
const FIRM_T := 3.0              # s after getting up
const DOWN_K := 1.5              # what your hits on somebody down are worth
const OVER_T := 0.3              # s to go over, and to get up again
const HOLD := 0.05               # s the moment of the hit hangs
const KINDS := {
	"Light": {"people": 1, "dmg": 6.0, "push": 14.0, "down": 1.2, "shake": 0.3},
	"Medium": {"people": 2, "dmg": 12.0, "push": 20.0, "down": 1.4, "shake": 0.4},
	"Heavy": {"people": 99, "dmg": 25.0, "push": 26.0, "down": 1.7, "shake": 0.55}}

var s                            # the scene
var met: Array = []              # who this slide has reached
var felled := 0                  # and how many of them it put down
var count := 0                   # put down here so far

func _init(scene):
	s = scene

## A new slide.
func begin():
	met = []
	felled = 0

func kind() -> Dictionary:
	return KINDS.get(str(s.rolls.kind.name), KINDS.Medium)

## Can this one be swept off their feet at all?
static func ordinary(e: Dictionary) -> bool:
	return not e.boss and not e.has("dog") and float(e.get("r", 10.0)) <= 10.0 and str(e.get("bot", "")) == "" and str(e.get("co", "")) == "" and str(e.get("brood", "")) == ""

func down(e: Dictionary) -> bool:
	return e.has("down_t") and not e.dead and float(s.t) - float(e.down_t) < float(e.get("down_for", 0.0))

func firm(e: Dictionary) -> bool:
	return e.has("down_t") and float(s.t) - float(e.down_t) < float(e.get("down_for", 0.0)) + FIRM_T

## hurt_enemy(): what a hit of yours is worth on this one.
func worth(e: Dictionary) -> float:
	return DOWN_K if down(e) else 1.0

## Off their feet for secs, falling along way.
func fell(e: Dictionary, way: Vector2, secs: float):
	e.stagger = maxf(float(e.get("stagger", 0.0)), secs)
	e.shield_down = maxf(float(e.get("shield_down", 0.0)), s.SHIELD_DOWN)
	if s.flies(e) or e.dead:
		return
	e.down_t = float(s.t)
	e.down_for = secs
	e.face = (-way).angle()

## Somebody down, in the models made for it, or their own laid over when there
## are none. False: they stand.
func draw(v, e: Dictionary, up: Callable) -> bool:
	if not down(e):
		return false
	var gone := float(s.t) - float(e.down_t)
	var u := minf(gone, float(e.down_for) - gone) / OVER_T
	if u < 0.12:
		return false
	var m: Array = s.acts.fallen_model(e)
	if m.is_empty() or not v.has_sprite(str(m[0]) + "_down"):
		if not ordinary(e):
			return false
		s.rolls.lay(v, e, s.rolls.fallen(e), up)
		return true
	var tn: Color = m[1]
	tn.b = 0.6 * float(e.hit)
	s.acts.lying(v, str(m[0]) + ("_fall0" if u < 0.4 else "_fall1" if u < 1.0 else "_down"), e.p, float(e.face), s.Acts.size_of(e), s.ground_lift(e.p), (e.p as Vector2).y + 0.1, tn)
	return true

func step(p: Vector2):
	var k := kind()
	var heavy: bool = str(s.rolls.kind.name) == "Heavy"
	for e in s.enemies:
		if e.dead or met.has(e.n) or e.get("surrendered", false) or s.flies(e) or s.duel.owns(e) or str(e.get("role", "")) == "turret":
			continue
		var d: Vector2 = (e.p as Vector2) - p
		if d.length() > REACH + float(e.get("r", 10.0)):
			continue
		var on: Vector2 = s.player.roll_dir
		if d.length() > 4.0 and d.dot(on) < 0.0 or felled >= int(k.people) or e.boss and not heavy:
			continue                               # behind you, one too many, or far too big
		met.append(e.n)
		_hit(e, p, (on + d.normalized() * 0.6).normalized(), k, heavy)

func _hit(e: Dictionary, p: Vector2, way: Vector2, k: Dictionary, heavy: bool):
	var braced := firm(e)
	var warded: bool = not heavy and s.shielded(e, p)
	e.p = s.move(e.p, way * float(k.push) * (0.5 if braced or warded else 1.0), 6.0)
	if braced:
		s.feel.sound("foot_ward", -4.0)
		return
	if ordinary(e) and not warded:
		felled += 1
		count += 1
		fell(e, way, float(k.down))
	else:
		e.shield_down = maxf(float(e.get("shield_down", 0.0)), s.SHIELD_DOWN)
		e.stagger = maxf(float(e.get("stagger", 0.0)), s.STAGGER * (1.0 if heavy or warded else 0.5))
	s.hurt_enemy(e, float(k.dmg) * s.g.personal.dmg_mult(), p, true)
	s.rolls.motion.struck(1.3 if heavy else 1.0)
	s.shake = maxf(s.shake, float(k.shake))
	s.feel.hold = maxf(s.feel.hold, HOLD)
	if not s.feel.calm():
		s.feel.punch += way * 10.0 * float(k.shake)
	s.g.audio.play("break", Vector2.ZERO, -4.0 if heavy else -7.0)
	for i in range(4):
		s.acts.smoke(e.p + way.rotated(s.acts.rng.randf_range(-1.4, 1.4)) * s.acts.rng.randf_range(3.0, 14.0), s.ground_lift(e.p) - 4.0, 0.42, true)
