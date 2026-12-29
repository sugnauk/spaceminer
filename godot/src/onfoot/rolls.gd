extends RefCounted
## The slide in a fight (scene.rolls; it was a dodge roll, and the code still
## says roll). You drop and go in hard, lose speed as you go and can lean it
## round a little; nothing touches you while you're down (player.roll), then you
## have to get up (getting_up()), and a blow in that moment lands. You can shoot
## all through it, turned to your aim, but not strike or throw. One asked for a little early comes as soon as it can.
## Where nobody is after you (at_ease()) it costs nothing and you are up at once,
## as in stations and hangars, which have skid.gd instead.
##  * KINDS: what you wear says how. Light suits go far and are up at once;
##    heavy ones go a short way and take their time. Whoever is in the way is
##    knocked off their feet (tackle.gd).
##  * A clean slide is one begun so late that the blow was already on you:
##    fresh() says so and clean() pays, in every fight. duel.gd, learned.gd
##    and hurt_player() all come here, so there is one reward: some stamina
##    back, a moment of slower time, and EDGE_T seconds of stronger shots.
## Looks: tumble.gd. Numbers follow Elden Ring's, a little longer: 0.4 to 0.45 s safe, 0.2 s to
## get up, twice that when heavy.

const Motion := preload("res://src/onfoot/motion.gd")
const Glide := preload("res://src/onfoot/glide.gd")
const Tumble := preload("res://src/onfoot/tumble.gd")

## t: s nothing can touch you. far: world units covered in it. up: s to get
## up. at: the least your armour weighs (personal.gd suit_weight()).
const KINDS := {
	"light": {"name": "Light", "at": 0.0, "t": 0.45, "far": 118.0, "up": 0.13, "thud": 0.0, "db": -9.0, "pitch": 1.25, "dust": 2},
	"medium": {"name": "Medium", "at": 1.3, "t": 0.43, "far": 98.0, "up": 0.2, "thud": 0.3, "db": -5.0, "pitch": 1.0, "dust": 4},
	"heavy": {"name": "Heavy", "at": 3.0, "t": 0.4, "far": 68.0, "up": 0.36, "thud": 0.55, "db": 0.0, "pitch": 0.8, "dust": 5}}
const EASY := {"name": "Easy", "t": 0.48, "far": 116.0, "up": 0.1, "thud": 0.0, "db": -9.0, "pitch": 1.1, "dust": 1}      # nobody after you
const STEER := 2.6               # radians a second you can lean it round
const RUN := 0.75                # of a walk: how fast you come up if you mean to go on
const PUSH := 1.45               # how much faster than its average it sets off
const DIE := 0.55                # and how slow it is by the end
const KEEP := 0.25               # a slide asked for this much too early still comes
const TURN := 26.0               # how fast you come round to your aim in one
const SHOT_T := 0.35             # s after a shot you stay turned to it
const KNEE := 0.86               # of the pose is over by then: the rest is getting up

const FRESH_T := 0.2             # a blow this soon after you set off was dodged clean
const BACK := 14.0               # stamina a clean slide gives back
const EDGE_T := 2.0              # s your shots bite harder after one
const EDGE_K := 1.35
const SLOW_T := 0.28             # s time holds back
const SLOW_K := 0.35
const SLOW_GAP := 4.0            # s between two of those, outside a boss fight
const SCRATCH := 3.0             # less than this is standing in something, not a blow

const FALL_T := 0.16             # s somebody takes to go down (tackle.gd says for how long)
const RISE_T := 0.35

var s                            # the scene
var kind: Dictionary = KINDS.light
var keep := 0.0
var edge := 0.0
var slow_t := 0.0
var slowed := -99.0
var cleans := 0                  # clean slides here so far
var landed := true
var on := false                  # this one came straight out of another: you never got up
var over_t := -9.0               # when the last one ended
var trail := 0.0
var motion = Motion.new()         # how you look, running and sliding
var glide = Glide.new()           # and your steps while your gun is up
var ran := 0.0                   # how far you have run, for your steps
var was_p := Vector2.INF
var go := 0.0                    # and which way
var face := 0.0                  # which way you are turned in it
var spark := 0.0

func _init(scene):
	s = scene

## The slide your armour gives you, by its weight.
static func key_for(weight: float) -> String:
	var out := "light"
	for k in KINDS:
		if weight >= float(KINDS[k].at) - 0.001:
			out = k
	return out

## From setting off to being able to do something again.
func whole() -> float:
	return float(kind.t) + float(kind.up)

func going() -> bool:
	return float(s.player.roll) > 0.0

func getting_up() -> bool:
	return not going() and float(s.player.roll_cd) > 0.0

## In a slide or getting up from one: no strikes, throws or blades, only your gun.
func busy() -> bool:
	return float(s.player.roll) > 0.0 or float(s.player.roll_cd) > 0.0

# -------------------------------------------------------------------- the slide

## Nobody is after you: slide as much as you like.
func at_ease() -> bool:
	if s.get("nofire") == true:
		return true
	if s.duel.live() or s.get("giant") != null or float(s.player.since_hit) < 6.0:
		return false
	return not s.enemies.any(func(e): return not e.dead and not e.get("surrendered", false))

## Set off along dir (derelict.gd roll() has checked that you can).
func begin(dir: Vector2):
	kind = EASY if at_ease() else KINDS[key_for(s.g.personal.suit_weight())]
	on = float(s.t) - over_t < 0.05
	trail = 0.0
	keep = 0.0
	s.tackles.begin()
	landed = false
	s.player.roll_dir = dir
	face = dir.angle()
	s.player.roll = float(kind.t)
	s.player.roll_cd = whole()
	s.feel.sound("foot_slide", float(kind.db) * 0.4 - 1.0, float(kind.pitch))
	if not s.feel.calm():
		s.feel.punch -= dir * 3.0
	animate(0.0)

## How fast you are going, world units a second.
func speed() -> float:
	var v := float(kind.far) / float(kind.t)
	if going():
		return v * lerpf(PUSH, DIE, 1.0 - float(s.player.roll) / float(kind.t))
	if at_ease() and s.want_sprint(stick()):      # up and running
		return s.SPEED * s.g.personal.speed_mult() * s.g.personal.SPRINT_MULT
	var out := v * DIE * clampf(float(s.player.roll_cd) / float(kind.up), 0.0, 1.0) * 0.6
	return maxf(out, s.SPEED * RUN) if stick().length() > 0.3 else out

## Your gun is up and firing: you turn to your aim and slide on, sideways or
## backwards if need be.
func shooting() -> bool:
	return s.slide_arms() != "" and (s.player.aim or float(s.t) - float(s.player.get("last_shot", -99.0)) < SHOT_T)

func stick() -> Vector2:
	return s.g.controls.move_vector() if s.bot == null else Vector2.ZERO

## How far through the slide you are, 0..1.
func through() -> float:
	if going():
		return clampf(1.0 - float(s.player.roll) / float(kind.t), 0.0, 1.0) * KNEE
	return lerpf(KNEE, 1.0, clampf(1.0 - float(s.player.roll_cd) / float(kind.up), 0.0, 1.0))

## step_player(), while busy(): where you are after dt of it.
func move(p: Vector2, dt: float) -> Vector2:
	var to := stick()
	if to.length() > 0.3:
		var d: Vector2 = s.player.roll_dir
		s.player.roll_dir = d.rotated(clampf(d.angle_to(to), -STEER * dt, STEER * dt))
	face = Gait.turn(face, s.aim.angle() if shooting() else s.player.roll_dir.angle(), dt, TURN)
	s.player.face = face             # and that is how you come up
	var was := p
	var far: float = speed() * dt
	p = s.move(p, s.player.roll_dir * far, 7.0)
	if going() and not on and p.distance_to(was) < far * 0.2 and through() > 0.15 and motion.wall_t <= 0.0:
		motion.hit()                 # a wall: you are held there till it is over
	over_t = float(s.t)
	if going():
		trail -= dt
		if trail <= 0.0:             # dust off your heel all the way along
			trail = 0.07
			s.acts.smoke(p + s.player.roll_dir * 9.0, s.ground_lift(p) - 5.0, 0.36, true)
			if s.hard_floor():       # and sparks off the plate on your knee
				for i in range(2):
					var d: Vector2 = s.player.roll_dir
					s.acts.bit("spark", p - d * 4.0, s.ground_lift(p) - 5.0, d.rotated(s.acts.rng.randf_range(-1.1, 1.1)) * s.acts.rng.randf_range(30.0, 90.0), s.acts.rng.randf_range(25.0, 60.0), 0.3, 0.5)
		s.player.roll = maxf(0.0, float(s.player.roll) - dt)
		s.tackles.step(p)
	if s.bot == null and (going() and p.distance_to(was) < far * 0.5 or not going() and not landed) and s.tuck.catch(p, s.player.roll_dir):
		landed = true                # into cover (tuck.gd)
		return s.player.p
	if not going() and not landed:
		_land(p)
	return p

## The end of it: your boots bite.
func _land(p: Vector2):
	landed = true
	s.feel.sound("foot_land", float(kind.db), float(kind.pitch))
	s.shake = maxf(s.shake, float(kind.thud))
	var d: Vector2 = s.player.roll_dir
	if not s.feel.calm():
		s.feel.punch += d * (3.0 + 9.0 * float(kind.thud))
	for i in range(int(kind.dust)):
		s.acts.smoke(p + d.rotated(s.acts.rng.randf_range(-1.6, 1.6)) * s.acts.rng.randf_range(4.0, 18.0), s.ground_lift(p) - 5.0, 0.45 + 0.2 * float(kind.thud), true)

## What motion.gd is to play: a slide, a run, the assault walk, or none.
func animate(dt: float):
	var pl: Dictionary = s.player
	motion.walk = float(pl.walk)
	motion.moving = bool(pl.moving)
	motion.gun = s.slide_arms() != ""
	motion.heft = Motion.Heft.KINDS[key_for(s.g.personal.suit_weight())]
	glide.work(dt, s.loader.hands() if loads() else {})
	var gone: Vector2 = pl.p - was_p if was_p != Vector2.INF else Vector2.ZERO
	was_p = pl.p
	var held: Dictionary = s.acts.held_joints()
	if not held.is_empty():                # over something or in cover: the next move starts from there
		motion.stop()
		motion.kind = "held"
		motion.now = held.duplicate()
		motion.now.erase("one")
		return
	if gone.length() > 0.05 and gone.length() < 40.0:
		go = gone.angle()
	if busy():
		motion.play("slide", maxf(through(), 0.14 if on else 0.0), pl.roll_dir.angle(), dt, face)
	elif s.doorways.booting() >= 0.0:
		var before: float = motion.u if motion.kind == "kick" else 1.0
		motion.play("kick", s.doorways.booting(), float(pl.face), dt)
		if motion.stamped(before):
			s.acts.smoke(pl.p + Vector2.from_angle(float(pl.face)) * 9.0, s.ground_lift(pl.p) - 6.0, float(motion.heft.dust) + 0.1, true)
	elif runs():
		ran += minf(gone.length(), 12.0)
		motion.play("run", ran, go, dt, float(pl.face))
		if not s.pair.out and not s.might.busy():
			glide.carry(dt, false, float(pl.get("sights", 0.0)), true)
		if motion.landed():
			s.acts.smoke(pl.p - Vector2.from_angle(go) * 5.0, s.ground_lift(pl.p) - 6.0, float(motion.heft.dust) + 0.02, true)
	elif glides():
		glide.carry(dt, bool(pl.get("stance", false)), float(pl.get("sights", 0.0)))
		var a := float(pl.face)
		if motion.kind != "glide":
			glide.reset(pl.p, a)
		glide.heft = motion.heft
		var fell: int = glide.fell
		glide.step(pl.p, a, dt, clampf(s.g.personal.suit_weight() / 3.0, 0.0, 1.0))
		if glide.fell != fell and float(glide.heft.get("dust", 0.0)) > 0.3:      # only the heavy raise any, walking
			s.acts.smoke(pl.p, s.ground_lift(pl.p) - 6.0, float(glide.heft.dust) * 0.6, true)
		motion.tread = glide.pose(pl.p, a)
		motion.play("glide", 0.0, a, dt)
	else:
		motion.play("", 0.0, float(pl.face), dt)

## Sprinting with your legs free for it.
func runs() -> bool:
	return bool(s.player.get("sprint", false)) and bool(s.player.moving) and not s.dead and (not s.pair.out and not s.might.busy() or strides())

## A blade, a shield or a power has your arms (arc_pairs.gd, powers.gd draw them
## from where you stand upright), and your legs are still your own.
func strides() -> bool:
	if s.pair.out:
		return s.pair.rush.is_empty() and s.pair.lift() <= 0.0 and str(s.pair.pose()).begins_with("act:pair:")
	return s.might.key != "bull" and s.might.lift() <= 0.0 and str(s.might.pose()).begins_with("act:pair:")      # (the bull's charge is its own)

## A gun up in your hands, or on its way down: the assault walk.
func glides() -> bool:
	return (bool(s.player.get("stance", false)) or motion.kind == "glide" and glide.up > 0.0) and motion.gun and not s.dead and not s.pair.out and not s.might.busy()

## Reloading with the gun in both hands and your arms free for it (glide.gd
## refill()); in a slide, a vault or a kick your arms are the model's own.
func loads() -> bool:
	return s.loader.shows() and motion.gun and motion.kind in ["", "glide", "run"] and jointed() and not s.pair.out and not s.might.busy()

## Your joints for personal.gd draw(), when that is what your pose leaves to them.
func joints(pose: String) -> Dictionary:
	if pose.begins_with("act:pair:") and legs():
		var own: Dictionary = motion.pose()
		own.merge({"hip": Vector3(0, 0, Motion.Rig.HIP), "lean": 0.0, "tip": 0.0, "cturn": 0.0, "clean": 0.0, "ctip": 0.0, "nod": 0.0, "look": 0.0, "air": 0.0}, true)
		return own
	if not jointed() or not pose in ["aim", "low", "idle"] and not pose.begins_with("act:load"):
		return {}
	var q: Dictionary = motion.pose() if motion.on() else Motion.Moves.walk(float(s.player.walk), bool(s.player.moving))
	if s.loader.shows() and not loads():
		return s.loader.over(q)
	if pose != "idle" and motion.gun and (motion.kind in ["glide", "run"] or not glide.kit.is_empty() and motion.kind == ""):
		var gs: Dictionary = s.stats()
		q = glide.hold(q, str(gs.get("hold", "rifle")) == "rifle", s.feel.weight(gs))
	return q

## Only your legs run: your arms are busy with something else.
func legs() -> bool:
	return motion.on() and motion.kind in ["run", ""] and strides()

## Your joints have you: moving, or with a magazine in your hand.
func jointed() -> bool:
	return motion.on() or (s.loader.shows() or not glide.kit.is_empty()) and not s.pair.out and not s.might.busy()

func step(dt: float):
	animate(dt)
	edge = maxf(0.0, edge - dt)
	keep = maxf(0.0, keep - dt)
	if keep > 0.0 and not busy() and not s.dead:
		keep = 0.0
		s.roll()
	if edge > 0.0:                         # you can see it on you for as long as it lasts
		spark -= dt
		if spark <= 0.0:
			spark = 0.14
			s.acts.glitter(s.player.p, "spark", 1, 14.0)

# ------------------------------------------------------------------ clean slides

## A blow that lands now meets you at the start of a slide: you waited for it.
func fresh() -> bool:
	return going() and float(kind.t) - float(s.player.roll) <= FRESH_T

## hurt_player() while you're down: dmg from there went through you.
func missed(dmg: float, from: Vector2):
	if dmg >= SCRATCH and from.distance_to(s.player.p) > 4.0:
		clean()

## For whoever checks where you are before hurting you: are you sliding through
## it? Ask last, once the blow has reached you.
func dodged() -> bool:
	if going():
		clean()
		return true
	return false

## You slid through something. Pays if it was close; true if it did.
func clean() -> bool:
	if not fresh() or edge > EDGE_T - 0.3:
		return false
	cleans += 1
	edge = EDGE_T
	if s.quick_rolls() or float(s.t) - slowed > SLOW_GAP:
		slowed = float(s.t)
		slow_t = SLOW_T
	s.give_dodge(BACK)
	s.g.audio.play("foot_whizz", Vector2.ZERO, -2.0)
	s.acts.glitter(s.player.p, "spark", 8, 12.0)
	return true

## _process(): time holds back for a moment after one.
func slow(dt: float) -> float:
	if slow_t <= 0.0:
		return dt
	slow_t -= dt
	if s.g.smoke or s.bot != null or s.g.settings.get("motion", false):
		return dt
	return dt * SLOW_K

## What your shots are worth now.
func bonus() -> float:
	return EDGE_K if edge > 0.0 else 1.0

## A gold light on you while your shots bite harder, bright as it begins.
func draw(v):
	if edge > 0.0:
		var k := minf(1.0, edge)
		v.add_light(s.player.p, s.ground_lift(s.player.p) + 16.0, 46.0 + 40.0 * maxf(0.0, edge - EDGE_T + 0.4), Color(1.0, 0.78, 0.35), 2.0 * k)

# ------------------------------------------------------------------ knocked down

## How far over somebody you knocked down is: 0 standing, 1 flat on their back.
func fallen(e: Dictionary) -> float:
	if not e.has("down_t") or e.dead:
		return 0.0
	var d := float(s.t) - float(e.down_t)
	var whole_t := float(e.get("down_for", 1.4))
	if d >= whole_t or d < 0.0:
		return 0.0
	return minf(smoothstep(0.0, FALL_T, d), 1.0 - smoothstep(whole_t - RISE_T, whole_t, d))

## They go down as they are, whatever they wear: draws put their models in
## the queue, and those are laid over.
func lay(v, e: Dictionary, k: float, draws: Callable):
	var a := k * PI * 0.5
	var from: int = v.queue.size()
	var was: float = v.up
	v.up = was + Tumble.rest(a)
	draws.call()
	Tumble.over(v, from, 0, 0, e.p, float(e.face), s.ground_lift(e.p), (e.p as Vector2).y + 0.1, -a)
	v.up = was
