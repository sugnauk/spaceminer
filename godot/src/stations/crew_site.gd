extends RefCounted
## What the big crew stories (onfoot/crew_tales_own.gd) change about an ordinary
## site. Static helpers over derelict.gd `s`, like site_power.gd; the mission
## says which:
##
##   item   {name, where, model}: a "core" job takes this off its stand
##   wake   {names, bots}: a "raid" job wakes these machines up instead of planting
##          charges. The place is dark, and each one brings its own room's lamps
##          back
##   clock  seconds: a "defend" job runs until they are up, a squad at a time,
##          and then every lamp comes on and whoever is left runs for it. The
##          machines you woke stand with you

const Gen := preload("res://src/onfoot/crew_gen.gd")
const Look := preload("res://src/onfoot/crew_look.gd")

const DIM := 0.22                # of a lamp, in the dark
const ROOM_R := 330.0            # how far a woken machine's light goes
const SQUAD_GAP := 38.0          # s between squads against the clock
const FIRST := 12.0
const LAMP := Color(1.0, 0.86, 0.6)
const DEAD_FACE := Color("#6a7686")

static func waking(s) -> bool:
	return s.mission.has("wake")

static func timed(s) -> bool:
	return s.mission.has("clock")

static func left(s) -> float:
	return maxf(0.0, float(s.mission.clock) - float(s.objective.get("ran", 0.0)))

static func machine(m: Dictionary, i: int) -> Dictionary:
	var c := Gen.base(str(m.wake.names[i]), "robot", "engineer", 0, [], Gen.rng_of("machine:%d" % i))
	c.bot = str(m.wake.bots[i])
	return c

# ------------------------------------------------------------------- set-up

## With the people on your side (derelict.gd spawn_allies()).
static func setup(s):
	if not timed(s):
		return
	s.objective.waves = 99
	s.objective.next = FIRST
	if waking(s):
		for i in range(s.mission.wake.names.size()):
			var a: Dictionary = s.g.bonds.ally(machine(s.mission, i), s.clear_spot(s.exit_p + Vector2(-34.0 + 34.0 * i, 34.0)), s.allies.size())
			a.hit = 0.5
			s.allies.append(a)

# --------------------------------------------------------------------- play

## A machine wakes. True when that is what the button does here.
static func wake(s, c: Dictionary) -> bool:
	if not waking(s):
		return false
	c.set = true
	c.woke = s.t
	var i: int = s.objective.charges.find(c)
	s.g.audio.play("discover", Vector2.ZERO, -6.0)
	s.relight()
	var n: int = s.charges_left()
	s.g.notify("%s is awake%s" % [str(s.mission.wake.names[i]), ": %d to go" % n if n > 0 else ". Back to the airlock"], LAMP)
	return true

## The clock runs, and a squad comes every so often. True: it has step_mission()'s
## work in hand.
static func step(s, dt: float) -> bool:
	if not timed(s):
		return false
	var o: Dictionary = s.objective
	if o.done:
		return true
	var was := left(s)
	o.ran = float(o.get("ran", 0.0)) + dt
	var now := left(s)
	if int(was / 60.0) != int(now / 60.0) and now > 1.0:
		s.g.notify("%d minute%s to payday" % [ceili(now / 60.0), "" if now <= 61.0 else "s"], LAMP)
		s.g.audio.play("tick", Vector2.ZERO, -2.0)
	o.next = float(o.next) - dt
	if float(o.next) <= 0.0 and now > 14.0 and s.alive() < 9:
		o.next = SQUAD_GAP
		s.spawn_wave()
	if now <= 0.0:
		_strike(s)
	return true

static func _strike(s):
	s.objective.done = true
	s.g.audio.play("discover", Vector2.ZERO)
	for e in s.enemies:                    # every lamp in the Works, all at once, in their eyes
		if not e.dead:
			e.shocked = 9.0e5
	s.relight()
	s.g.notify("The clock strikes. The lights are on, all the way across the Works", LAMP)

# ------------------------------------------------------------ what it says

static func text(s) -> String:
	var o: Dictionary = s.objective
	if bool(o.done) or bool(o.get("taken", false)):
		return ""
	if s.mission.has("item"):
		return str(s.mission.item.where)
	if waking(s) and str(o.kind) == "raid":
		var names: Array = []
		for i in range(o.charges.size()):
			if not o.charges[i].set:
				names.append(str(s.mission.wake.names[i]))
		return "Find and wake %s" % (" and ".join(names) if names.size() < 3 else ", ".join(names.slice(0, -1)) + " and " + str(names[-1]))
	if timed(s):
		return "Hold the time office. Payday in %d:%02d" % [int(left(s)) / 60, int(left(s)) % 60]
	return ""

static func prompt(s, c := {}) -> String:
	if s.mission.has("item") and c.is_empty():
		return " Take %s" % str(s.mission.item.name)
	if waking(s) and not c.is_empty():
		return " Wake %s" % str(s.mission.wake.names[s.objective.charges.find(c)])
	return ""

# -------------------------------------------------------------------- light

## A lamp's light ([] none) at p, as the place stands now.
static func lamp(s, l: Array, p: Vector2) -> Array:
	if l.is_empty() or not (waking(s) or timed(s)):
		return l
	var k := DIM
	if timed(s):
		k = 1.3 if bool(s.objective.get("done", false)) else 0.55
	else:
		for c in s.objective.get("charges", []):
			if c.set and (c.p as Vector2).distance_to(p) < ROOM_R:
				k = 1.0
	var out := l.duplicate()
	out[1] = float(l[1]) * k
	return out

static func mood(s) -> String:
	return "deserted" if waking(s) and not (timed(s) and bool(s.objective.get("done", false))) else ""

# --------------------------------------------------------------------- draw

## The thing on its stand, or the machines. True: nothing else goes there.
static func draw(s, v) -> bool:
	var o: Dictionary = s.objective
	if s.mission.has("item"):
		if not o.taken:
			v.put("vx_int_crate_2x2", o.p, 0.0, 1.0, s.tint(s.SITE_SLOT), 0.0, o.p.y)
			v.put(str(s.mission.item.model), o.p, 0.35, 1.0, Color(0, 0, 0, 1), 22.0, o.p.y + 0.2)
			v.add_light(o.p + Vector2(0, 8), 34.0, 90.0, LAMP, 1.0)
		return true
	if not waking(s) or not o.has("charges"):
		return false
	for i in range(o.charges.size()):
		var c: Dictionary = o.charges[i]
		if not s.visible_at(c.p, 40.0):
			continue
		var m := machine(s.mission, i)
		var on: bool = c.set
		var face := PI * 0.5
		if on:
			face = (s.player.p - (c.p as Vector2)).angle()
			Look.draw(v, m, c.p, face, 0.0, c.p.y, {"t": s.t, "work": s.t - float(c.get("woke", 0.0)) < 2.5})
			v.add_light(c.p, 26.0, 130.0, LAMP, 1.1)
		else:
			Look.draw(v, m, c.p, face, 0.0, c.p.y, {"t": 0.0})
			v.add_light(c.p + Vector2(0, 6), 24.0, 46.0, Color(1.0, 0.3, 0.2), 0.35 + 0.25 * sin(s.t * 1.6 + i))
	return true
