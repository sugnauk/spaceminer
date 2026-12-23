extends "res://src/planets/giants/kraken.gd"
## The Ice kraken of the story (lake_hunt.gd): the same animal and the same
## fight, but before that a firing clock keeps waking it. It goes to whatever
## knocks: the charge the clock has just tested, and steps and shots on thin
## ice. Standing still, or on an old thick floe, you are nothing to it. It
## can't be hurt then. Left in peace it looks at you once, and goes down.

const NEARBY := 270.0            # steps it hears on thin ice
const SHOTS := 460.0             # ... and gunfire
const LOSE := 2.2                # s it goes on looking after the last sound
const BORED := 7.0
const BESIDE := 172.0            # an arm comes up this far from what it reaches for
const FADE := 6.5                # s it takes to go down at the end

var heard := Vector2.ZERO
var heard_t := -99.0
var by_you := false
var rest := 3.0                  # s before it may strike again
var bored := 0.0                 # s it leaves you be, once it has lost you
var off_to := Vector2.ZERO       # ... and where it goes meanwhile
var gone := 0.0                  # 0..1: how far down it has gone, at the end

func _init(hunt):
	super(hunt)
	if h.story():
		p = lake.inside(h.field.get_center() + Vector2(260, -120))
		_to("watch")
		told["floe"] = true                             # its arm in the thick ice is no opening yet
		if h.phase == "over":
			gone = 1.0
	hp -= top * float(h.terms.get("hurt", 0.0))

func slain() -> bool:
	return super() and str(h.terms.get("way", "")) == "slain"

## A sound in the ice at `at`.
func hear(at: Vector2, you := false):
	heard = at
	heard_t = sc.t
	by_you = you

func seeks() -> bool:
	return sc.t - heard_t < LOSE

func _listen():
	var pl: Dictionary = sc.player
	if sc.dead or not lake.on(pl.p) or not h.rock(pl.p).is_empty():
		return
	var d: float = pl.p.distance_to(p)
	if bored > 0.0 and not bool(pl.get("sprint", false)):
		d = maxf(d, NEARBY + d * 0.5)                   # only a run brings it back so soon
	if sc.t - float(pl.get("last_shot", -99.0)) < 0.1 and d < SHOTS:
		hear(pl.p, true)
	elif bool(pl.moving) and d < NEARBY * (1.5 if bool(pl.get("sprint", false)) else 0.55 if pl.aim else 1.0):
		hear(pl.p, true)

func _st_watch(dt: float):
	shown = false
	want_gape = 0.0
	rest -= dt
	if h.phase == "over":
		_go_down(dt)
		return
	bored = maxf(0.0, bored - dt)
	_listen()
	var on_: bool = seeks()
	if sc.t - heard_t >= LOSE - dt and sc.t - heard_t < LOSE and by_you:      # nothing there after all
		bored = BORED
		by_you = false
		off_to = lake.inside(p + (p - sc.player.p).normalized() * 620.0 if absf(p.x - h.field.get_center().x) < 500.0 else h.field.get_center() * 2.0 - p)
	glow = lerpf(glow, 1.0 if on_ else 0.5, dt * 1.6)
	deep = lerpf(deep, 0.25 if on_ else 0.8, dt * 1.4)
	var a: float = sc.t * 0.16
	var goal: Vector2 = heard if on_ else off_to if bored > 0.0 else h.field.get_center() + Vector2(cos(a) * h.field.size.x * 0.33, sin(a * 1.7) * h.field.size.y * 0.24 - 40.0)
	var l := _swim(dt, lake.inside(goal), h.by_tier(PACE) * (0.95 if on_ or bored > 0.0 else 0.5), 2.4 if on_ or bored > 0.0 else 1.0)
	if on_ and by_you and rest <= 0.0 and l < 120.0 and not sc.dead and h.show <= 0.0:
		var at := _lead(0.35)
		if lake.on(at) and h.rock(at, 40.0).is_empty():
			strike(at)
			h.say("heard")

## One arm, straight up at `at`; with `on_to` it then comes down across that.
func strike(at: Vector2, on_to := Vector2.INF) -> bool:
	var free := arms.filter(func(x): return x.st == "under")
	if free.is_empty():
		return false
	var a: Dictionary = free[0]
	_mark(a, at)
	a.aim = on_to
	a.then = "slam" if on_to != Vector2.INF else "sink"
	if on_to != Vector2.INF:
		a.bear = (on_to - at).angle()
	rest = 5.5
	return true

## The clock has knocked at q: it comes up beside that and brings an arm down on it.
func reach_for(q: Vector2, from := 1.0) -> bool:
	hear(q)
	for k in [0.35, 0.0, 0.7, -0.35, 1.1, PI]:
		var at := q + Vector2(from, 0.0).rotated(float(k) * from) * BESIDE
		if lake.on(at) and h.rock(at, 44.0).is_empty():
			return strike(at, q)
	return false

func warn() -> float:
	return super() + (0.35 if h.story() else 0.0)

func bite() -> float:
	return super() * (h.GRACE_K if h.story() else 1.0)

func _arm_rear(a: Dictionary, dt: float):
	var was: float = a.bear
	super(a, dt)
	var aim: Vector2 = a.get("aim", Vector2.INF)
	if h.story() and aim != Vector2.INF:
		a.bear = rotate_toward(was, (aim - a.p).angle(), 2.2 * dt)

func _arm_idle(a: Dictionary, dt: float):
	super(a, dt)
	if h.story() and a.st == "idle" and a.t > 0.5:
		_sink(a)

## The ice under the clock and its charges is older than the rest: it holds
## until the fight.
func _hit_floe(s: Dictionary):
	if h.story():
		s.state = 0
	super(s)

## Every arm it has up goes under, and it goes where the charges went off.
func wake(b: Dictionary):
	for a in arms:
		a.then = ""
		if a.st == "mark":
			_put(a, "under")
		elif a.st not in ["under", "gone", "cut", "sink"]:
			_sink(a)
	told.erase("floe")
	super(b)

# --------------------------------------------------------------- let it lie

func _go_down(dt: float):
	for a in arms:
		a.then = ""
		if a.st == "mark":
			_put(a, "under")
	var you: Vector2 = lake.inside(sc.player.p)
	if h.t < 5.5:                                     # it comes to see who made it quiet
		glow = lerpf(glow, 1.15, dt * 1.5)
		deep = lerpf(deep, 0.0, dt * 1.2)
		var d := _swim(dt, you + Vector2(0, -92), h.by_tier(PACE) * 1.1, 2.6)
		if d < 40.0:
			yaw = rotate_toward(yaw, (you - p).angle(), 1.6 * dt)
		return
	if gone == 0.0:
		h.sound("krak_sing", -3.0)
		lake.wave(p, 0.3)
	gone = minf(1.0, gone + dt / FADE)
	glow = lerpf(1.0, 0.0, smoothstep(0.0, 0.85, gone))
	deep = 1.0
	_swim(dt, lake.inside(p + fwd() * 200.0), 30.0, 0.4)

func _under():
	super()
	if gone > 0.0:
		for x in lake.under:
			x[2] = float(x[2]) * (1.0 - smoothstep(0.25, 1.0, gone))
		if gone >= 1.0:
			lake.under = []
			lake.eyes = []

# ---------------------------------------------------------- it can't be hurt

func soft(key: String, a = null) -> float:
	return 0.05 if h.story() else super(key, a)

func _wound(dmg: float):
	if not h.story():
		super(dmg)

func _strike(x: Array, dmg: float) -> float:
	return 0.05 if h.story() else super(x, dmg)

func blast(at: Vector2, r: float, dmg: float):
	if not h.story():
		super(at, r, dmg)

func look_at() -> Vector2:
	if not h.story():
		return super()
	var a := _nearest(func(x): return x.st not in ["under", "gone"])
	return (a.p as Vector2) - Vector2(0, 40.0) if not a.is_empty() else p

func marker() -> Vector2:
	return p if h.story() else super()

## What the charges did to it when they all went at once.
func scorch(k: float):
	hp -= top * k
	flash = 1.0
