extends RefCounted
## What people do while a field job hasn't started yet: the settlers before the
## first wave (settlement.gd) and the drivers before the road (convoy.gd). A chore
## sits on the person (street_jobs.gd person()) as a.chore:
##   {"k": "haul", "ends": [a, b]}    carry sacks from a to b and go back for more
##   {"k": "fix", "at", "look"}       hammer at something, sparks flying
##   {"k": "dig", "at", "look"}       hoe the beds
##   {"k": "talk", "at", "look"}      two of them face to face
##   {"k": "watch", "at", "look"}     look out for what is coming
## And the settlement's dog (dog_*): it sits by the hall, and shortly before they
## come it runs out towards a road they really use and barks at it.

const PACE := 58.0
const DOG_PACE := 150.0
const DOG_T := 28.0              # s before the first wave
const DOG_K := 0.78

var h
var s
var rng: RandomNumberGenerator
var dog := {}

func _init(hub):
	h = hub
	s = h.s
	rng = h.rng

func give(a: Dictionary, k: String, at: Vector2, look: Vector2, to := Vector2.INF):
	at = s.clear_spot(at)
	a.chore = {"k": k, "at": at, "look": look, "t": rng.randf() * 3.0, "leg": 0}
	if k == "haul":
		a.chore.ends = [at, s.clear_spot(to)]
	a.p = at
	a.goal = Vector2.INF
	a.face = (look - at).angle()

func drop(a: Dictionary):
	a.erase("chore")
	a.arms = ""
	a.erase("doing")
	a.goal = Vector2.INF

func step(a: Dictionary, dt: float):
	var c: Dictionary = a.chore
	c.t = float(c.t) + dt
	if str(c.k) == "haul":
		a.arms = "carry" if int(c.leg) == 1 else ""
		if h.walk(a, c.ends[int(c.leg)], PACE, dt):
			a.moving = false
			c.wait = float(c.get("wait", 0.0)) + dt
			a.arms = "reach%d" % (int(float(c.t) * 1.6) % 2)
			if float(c.wait) > 1.8:
				c.wait = 0.0
				c.leg = 1 - int(c.leg)
		return
	if (a.p as Vector2).distance_to(c.at) > 8.0:
		a.arms = ""
		h.walk(a, c.at, PACE, dt)
		return
	a.moving = false
	h.face_to(a, c.look, dt)
	match str(c.k):
		"fix":
			var on := fmod(float(c.t), 9.0) < 6.5
			a.arms = "reach%d" % (int(float(c.t) * 3.0) % 2) if on else ""
			if on and rng.randf() < dt * 5.0:
				s.acts.chips((a.p as Vector2).lerp(c.look, 0.4), ((a.p as Vector2) - (c.look as Vector2)).normalized(), 1, 12.0, "vx_act_spark", 0.7)
		"dig":
			a.arms = "dig%d" % (int(float(c.t) * 1.5) % 2) if fmod(float(c.t), 12.0) < 9.0 else ""
		"talk":
			a.doing = "talk"
		"watch":
			a.doing = "watch"

# --------------------------------------------------------------------- dog

func dog_at(p: Vector2):
	dog = {"p": s.clear_spot(p), "home": s.clear_spot(p), "face": 0.6, "walk": 0.0, "moving": false, "path": [], "goal": Vector2.INF, "st": "lie", "bark": 0.0, "to": Vector2.INF}

## Off towards the road they come by, to bark at it.
func dog_warn(to: Vector2, gate: Vector2):
	dog.merge({"st": "warn", "to": s.clear_spot(to), "gate": gate, "goal": Vector2.INF}, true)

func dog_home():
	if not dog.is_empty() and str(dog.st) in ["warn", "bark"]:
		dog.st = "home"
		dog.goal = Vector2.INF

func dog_step(dt: float):
	if dog.is_empty():
		return
	dog.moving = false
	match str(dog.st):
		"warn":
			if h.walk(dog, dog.to, DOG_PACE, dt):
				dog.st = "bark"
		"bark":
			dog.moving = false
			h.face_to(dog, dog.gate, dt)
			dog.bark = float(dog.bark) - dt
			if float(dog.bark) <= 0.0:
				dog.bark = rng.randf_range(1.2, 2.4)
				s.feel.sound("thorn_hound", s.feel.far_db(dog.p, -9.0))
		"home":
			if h.walk(dog, dog.home, DOG_PACE, dt):
				dog.st = "lie"

func dog_draw(v):
	if dog.is_empty() or not s.visible_at(dog.p, 30.0):
		return
	var ps := "_w%d" % posmod(int(float(dog.walk) / 7.0), 4) if bool(dog.moving) else ("_l" if str(dog.st) == "lie" else "")
	v.put("vx_own_shep" + ps + "@saddle.band.rust", dog.p, float(dog.face), DOG_K, Color(0, 0, 0, 1), s.ground_lift(dog.p), dog.p.y)
