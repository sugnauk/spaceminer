extends "res://src/stations/deep_life.gd"
## Life in a Vharr nest (vharr_nest.gd). They play no cards. The ones who don't
## fight (onfoot/brood_kin.gd) have the work of the place to do:
##
##   workers    carry from the vats to the broods and back for more. The doors know
##              them, so you can slip through behind one
##   tenders    go from clutch to clutch, and an egg they stand by settles again.
##              Too near, and one screams for the soldiers
##   the beat   every one of them on their rounds stops and turns to the heart
##   a stray    somebody who got in and never out, hidden in a dry corner. Talk to
##              them and you know where the sleepers lie
##
## With the heart dead, the workers lie down where they stand.

const HUSH := 0.75               # s of every beat
const CALM_V := 0.3              # what a tender takes off an egg's temper in a second
const POOL := 4                   # the acid pool's chamber
const BROODS := [1, 2, 9]
const SOLDIERS := ["gunner", "leaper", "brute", "officer", "spitter", ""]

func _begin():
	theme = "nest"
	watch = "late"
	_kin()
	_workers()

func _kin():
	var kin = s.brood.kin
	kin.placed = true                # its own would put a couple anywhere
	kin.rng.seed = rng.randi()
	var front: Array = s.vats.map(func(q): return s.clear_spot((q.p as Vector2) + Vector2(rng.randf_range(-10, 10), 44)))
	for i in range(2):
		var to: Array = s.clutches.filter(func(c): return int(c.room) == BROODS[(i + absi(int(s.mission.seed))) % BROODS.size()])
		if to.is_empty():
			continue
		var q: Dictionary = kin.put("worker", 6)
		if not q.is_empty():
			_beat(q, front[i * 2], s.clear_spot((to[0].p as Vector2) + Vector2(42, 34)))
	for i in range(2):
		var room: int = BROODS[(i + 1 + absi(int(s.mission.seed))) % BROODS.size()]
		var l: Array = s.clutches.filter(func(c): return int(c.room) == room)
		if l.size() < 2:
			continue
		var q: Dictionary = kin.put("tender", room)
		if not q.is_empty():
			_beat(q, _by(l[0]), _by(l[-1]))

func _by(c: Dictionary) -> Vector2:
	return s.clear_spot((c.p as Vector2) + Vector2(-32, 26))

func _beat(q: Dictionary, a: Vector2, b: Vector2):
	q.merge({"a": a, "b": b, "p": a, "to": b, "far": true}, true)

func _workers():
	for i in [3, 8]:
		var p := spot(i, Vector2(10, 10))
		if p != Vector2.INF:
			hand(p, ["engineer", "dockhand", "overalls"][absi(int(s.mission.seed)) % 3], "A stray", {"mood": "hide", "hole": p, "stay": true, "kneel": true, "face": PI * 0.5})
			return

func help(a: Dictionary) -> String:
	shown = true
	says(a, "Don't run. Whatever you do in here, don't run. I've counted the ones asleep, and I'll mark them for you. The doors open for the ones that carry: go in behind them.")
	g.notify("Every sleeper in the nest is marked", GOOD)
	return ""

func tell() -> String:
	return "Something is walking about in there, carrying. It isn't looking for you"

# ---------------------------------------------------------------- each frame

## A door knows its own.
func at_door(p: Vector2) -> bool:
	return s.brood.kin.people.any(func(q): return str(q.st) != "dig" and (q.p as Vector2).distance_to(p) < 46.0)

func step(dt: float):
	super(dt)
	if dt <= 0.0 or s.dead:
		return
	for q in s.brood.kin.people:
		if s.stopped:
			q.st = "still"
		elif str(q.k) == "tender" and str(q.st) == "work" and not q.moving:
			for c in s.clutches:
				if str(c.st) == "" and (c.p as Vector2).distance_to(q.p) < 62.0:
					c.stir = maxf(0.0, float(c.stir) - CALM_V * dt)

func idle(e: Dictionary, sp: float, dt: float) -> bool:
	if not s.stopped and s.beat < HUSH and not s.alarm:
		e.moving = false
		e.face = s.turn(float(e.face), (s.heart_p - e.p).angle(), dt, 7.0)
		return true
	if int(e.room) == POOL and str(e.role) != "drone":      # round the acid, not through it
		e.wait = float(e.wait) - dt
		if float(e.wait) <= 0.0 or s.pool_at(e.to, 1.25):
			e.to = s._in_place(POOL)
			e.wait = rng.randf_range(4.0, 8.0)
		if e.p.distance_to(e.to) > 14.0:
			s.walk_path(e, e.to, sp * 0.5, dt)
		else:
			e.moving = false
		return true
	return super(e, sp, dt)

func fx():
	if not shown:
		return
	for e in s.sleepers():
		if s.visible_at(e.p, 40.0):
			s.fx_node.draw_arc(e.p, 24.0 + 2.0 * sin(s.t * 3.0), 0.0, TAU, 32, Color(1.0, 0.7, 0.3, 0.65), 2.0)
