extends RefCounted
## How the ships that fight you fly, beyond a straight pass. Reached as
## g.fpilots; dogfight.attack_run() and combat.ai_ship() ask it.
##
##  * A fighter that has made its pass swings round onto your tail (tail()),
##    matches your speed and fires in bursts, until TAIL_T is up or you shake
##    it: turn hard, dash, or get your own guns on it.
##  * With you on its tail it tries something (start(), TRICKS): jinks from side
##    to side, one long hard turn, a weave straight away from you, or it brakes
##    so that you fly past. Still there? Something else, MAX_TRICKS in a row.
##    Then it often turns on you.
##  * Turreted ships never stop to shoot. Gunships and frigates circle you and
##    change their tack; heavy ships sail slowly past with a broadside to you
##    (circle()).
##
## The state is dogfight.gd's ai[id]: nothing here is saved. Fleet battles have
## their own flying (galaxy/battle_moves.gd).

const TAIL_SIZES := ["small", "light"]
const TAIL_ODDS := 0.6           # of passes that end on your tail (an ace: always)
const TAIL_T := Vector2(4.0, 7.0)
const TAIL_GAP := 120.0          # it leaves this much behind you, more for the hulls
const CATCH := 1.4               # of its top speed, to catch up with you
const TAIL_LOOK := 6.0           # s it tries to get there
const TAIL_CONE := 1.1           # rad off your stern that counts as on your tail
const BURST := Vector2(0.45, 1.15) # s its guns fire, s they rest
const TRICKS := ["scissor", "turn", "weave", "brake"]
const MAX_TRICKS := 3
const TURN_ON := 0.5             # chance it goes for your tail when it is out of tricks
const DRIFT := {"small": 3.0, "light": 2.4, "medium": 1.4, "heavy": 0.8, "capital": 0.5}   # how fast its way follows its nose
const PACE := {"small": 0.9, "light": 0.8, "medium": 0.7, "heavy": 0.55, "capital": 0.5}   # of its speed while it circles
const TACK := Vector2(5.0, 10.0)
const NEAR := 0.72               # of its reach: where it circles

var g
var rng := RandomNumberGenerator.new()
var stats := {"tail": 0, "tail_t": 0.0, "trick": 0, "circle": 0}

func _init(game):
	g = game
	rng.seed = 5521

## The way you are going: your nose when you hardly move.
func my_way() -> Vector2:
	var v: Vector2 = g.S.velocity
	return v.normalized() if v.length() > 60.0 else Vector2.from_angle(float(g.S.facing))

# ------------------------------------------------------------- on your tail

func may_tail(s: Dictionary) -> bool:
	return g.dogfight.size_of(s) in TAIL_SIZES and (s.has("ace") or rng.randf() < TAIL_ODDS)

func start_tail(st: Dictionary):
	st.phase = "tail"
	st.t = 0.0
	st.got = 0.0
	st.dur = rng.randf_range(TAIL_T.x, TAIL_T.y)
	stats.tail = int(stats.tail) + 1

## Is it behind you, near enough to shoot?
func on_tail(s: Dictionary) -> bool:
	var from: Vector2 = s.p - g.S.player
	return from.length() < 380.0 and absf(wrapf(from.angle() - (-my_way()).angle(), -PI, PI)) < TAIL_CONE

## Where it steers to: round behind you first, then at where you will be.
func tail_point(s: Dictionary, aim: Vector2) -> Vector2:
	if on_tail(s):
		return aim
	var side := 0.35 if int(s.id) % 2 == 0 else -0.35       # two of them don't sit in one place
	return g.S.player - my_way().rotated(side) * _gap(s) + g.S.velocity * 0.25

func _gap(s: Dictionary) -> float:
	return TAIL_GAP + g.dogfight.half(s).x + g.ship.solid_r()

## Share of its top speed: yours, and what closes the gap.
func tail_pace(s: Dictionary, spd: float) -> float:
	var d: float = s.p.distance_to(g.S.player)
	return clampf((g.S.velocity.length() + (d - _gap(s)) * 1.3) / maxf(60.0, spd), 0.35, CATCH)

## Had its time there, or couldn't get there.
func tail_done(s: Dictionary, st: Dictionary, dt: float) -> bool:
	if on_tail(s):
		st.got = float(st.got) + dt
		stats.tail_t = float(stats.tail_t) + dt
	return float(st.got) > float(st.dur) or float(st.t) - float(st.got) > TAIL_LOOK or s.p.distance_to(g.S.player) > 800.0

func bursting(st: Dictionary) -> bool:
	return fmod(float(st.t), BURST.x + BURST.y) < BURST.x

# ------------------------------------------------------------ shaking you off

func start(s: Dictionary, st: Dictionary):
	st.how = TRICKS[rng.randi() % TRICKS.size()]
	st.from = float(s.get("a", 0.0))
	st.tricks = int(st.get("tricks", 0)) + 1
	stats.trick = int(stats.trick) + 1

## Where a ship trying to lose you steers to.
func trick_point(s: Dictionary, st: Dictionary) -> Vector2:
	var away: Vector2 = (s.p - g.S.player).normalized()
	match str(st.get("how", "scissor")):
		"turn":
			return s.p + Vector2.from_angle(float(s.a) + 1.4 * float(st.side)) * 200.0
		"weave":
			return s.p + away.rotated(0.9 * float(st.side) * sin(float(st.t) * 5.0)) * 200.0
		"brake":
			return s.p + Vector2.from_angle(float(st.from) + 0.5 * float(st.side)) * 200.0
	return g.tactics.evade_point(s, st)

func trick_pace(st: Dictionary) -> float:
	return 0.3 if str(st.get("how", "")) == "brake" else 1.25

## Its trick is done: another, your tail, or away and round again.
func after(s: Dictionary, st: Dictionary):
	if g.tactics.threatened(s) and int(st.get("tricks", 0)) < MAX_TRICKS:
		g.tactics.start_evade(s, st)
		return
	st.tricks = 0
	if g.dogfight.size_of(s) in TAIL_SIZES and rng.randf() < TURN_ON and st.get("ok", false):
		start_tail(st)
		return
	st.phase = "break"
	st.t = 0.0
	st.brk = g.S.player + (s.p - g.S.player).normalized().rotated(0.9 * float(st.side)) * rng.randf_range(320.0, 440.0)

# ------------------------------------------------------------ turreted ships

## A turreted ship that fights you keeps moving: in to its range, then round you.
## Its guns are dogfight.turret_fire()'s.
func circle(s: Dictionary, dt: float):
	var df = g.dogfight
	var top: float = float(g.combat.cls(str(s.cls)).spd) * lerpf(0.35, 1.0, g.combat.esub(s, "engines"))
	if top <= 0.0 or g.combat.cls(str(s.cls)).get("static", false):
		return
	var id := int(s.id)
	var st: Dictionary = df.ai.get(id, {})
	df.ai[id] = st
	if not st.has("way"):
		st.way = Vector2.from_angle(float(s.get("a", 0.0))) * top * 0.4
		st.tack = rng.randf_range(TACK.x, TACK.y)
		st.about = 1.0 if rng.randf() < 0.5 else -1.0
		stats.circle = int(stats.circle) + 1
	st.tack = float(st.tack) - dt
	if float(st.tack) <= 0.0:
		st.tack = rng.randf_range(TACK.x, TACK.y)
		st.about = -float(st.about)
	var sz: String = df.size_of(s)
	var me: Vector2 = g.cover.aim_at(s)
	var from: Vector2 = s.p - me
	var d := maxf(1.0, from.length())
	var want: float = g.combat.reach(s) * NEAR + df.half(s).y
	var close: bool = d < g.combat.reach(s)
	var heavy := sz in ["heavy", "capital"]
	if not (heavy and close):                  # turret_fire() turns a heavy ship's broadside to you
		var to: Vector2 = me + (from / d).rotated((0.7 if close else 0.25) * float(st.about)) * want
		to = g.cover.way(s.p, to, df.half(s).y)
		var turn: float = df.TURN.get(sz, 1.5) * 0.8
		s.a = float(s.get("a", 0.0)) + clampf(wrapf((to - s.p).angle() - float(s.get("a", 0.0)), -PI, PI), -turn * dt, turn * dt)
	var v := Vector2.from_angle(float(s.a)) * top * (float(PACE.get(sz, 0.7)) if close else 1.0)
	if heavy and close:
		v += from / d * clampf((want - d) * 0.8, -0.5 * top, 0.5 * top)
	st.way = (st.way as Vector2).lerp(v, minf(1.0, dt * float(DRIFT.get(sz, 1.5))))
	s.p = g.cover.keep_out(s.p + (st.way as Vector2) * dt, df.half(s).y)
