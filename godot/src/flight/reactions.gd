extends RefCounted
## What other ships do about you, and about each other (`traffic.reactions`).
##
## traffic.gd flies every ship along a plan. This sits on top of it, only in the
## system you are in:
##
##   make way   a ship on its way eases aside for yours and for others in its
##              path (`dodge` on the agent, added in traffic.where()). Somebody
##              you wronged, or anyone honest while you are wanted, keeps well clear.
##   greet      someone who passes close blinks their lights and rocks their wings.
##   beside     a captain who is your friend flies next to you for a while.
##   flee       shots nearby: honest ships break off, run and jump out. They
##              come back later, or carry on from the other side of the jump.
##   chase      a patrol that comes across a smuggler goes after them.
##   help       pirates on you: a patrol close by, or a friend, joins in. They are
##              warships (combat.gd) until it is over, then fly on.
##   holdup     a bandit goes for a trader. Fly over and it is a real fight, and
##              the trader pays you for it; stay away and the bandit gets the load.
##
## All but the first two put the ship on a leg of its own, `free` ({p, a, v,
## mode, t, dur}), and keep what it was doing in `was`; resume() takes that up
## again from where the ship is now, jump() takes it out of the system.
## Ships a contract has marked, in a lane, or beside a dock are left alone.
## Warships made here carry `react` (the agent's id). Nothing is saved.

const Energy := preload("res://src/art/energy.gd")

const LOOK := 0.25               # s between looks round
const AHEAD := 3.5               # s ahead a pilot looks for somebody in the way
const ROOM := 150.0              # what they leave you, and each other
const ROOM_SHIP := 90.0
const ROOM_WARY := 480.0
const GREET_R := 360.0
const GREET_V := 700.0
const GREET_GAP := 120.0         # s until the same ship greets you again
const WAVE_T := 1.5
const BESIDE_R := 800.0
const BESIDE_T := 16.0
const SCARE_R := 1000.0          # shots this close send them running
const RUN_T := 6.0               # s of running before they can jump
const RUN_V := 640.0
const BACK_T := 60.0             # s until one who jumped out of trouble comes back
const CHASE_R := 1300.0
const CHASE_GAP := 150.0
const HELP_R := 1900.0           # help this far off comes over
const HELP_AT := 420.0           # and joins in from here
const HELPERS := 2
const HELP_TOUGH := 8.0
const HELP_PUNCH := 1.6
const FOE_R := 1300.0
const HOLD_R := 2400.0           # a bandit sees a trader
const HOLD_SEEN := 4200.0        # only where you might see it
const HOLD_T := 26.0
const HOLD_NEAR := 1000.0        # you are here: it is a fight
const HOLD_GAP := 300.0
const HOLD_MIN := 1.5            # payscale minutes for driving them off
const HONEST := ["hauler", "courier", "miner", "refugee", "salvager", "visitor"]
## Warships somebody else's story is about: nobody helps with those.
const THEIRS := ["bounty", "guard", "job", "outlaw_id", "site", "row", "goal", "ev", "sjob", "wjob", "boss", "boardjob", "cmdr", "deep", "react"]

const SAY_RUN := ["Shooting! I'm getting out of here.", "Not my fight. Not my fight.", "Somebody call a patrol! I'm gone."]
const SAY_PATROL := ["Patrol to the ship under fire: hold on, we see you.", "This is station patrol. We're coming in on your side."]
const SAY_FRIEND := ["Need a hand? I'm on my way!", "I see you! Hold on, I'm coming over.", "Not today they don't. Coming in on your side."]
const SAY_CLEAR := ["That's the last of them. Fly safe.", "All clear. You can put your guns away."]
const SAY_BESIDE := ["Mind if I fly with you for a bit?", "Look who it is. I'll keep you company for a minute."]
const SAY_ROB := ["Pirate on my tail! Anyone close, please!", "He's after my cargo! Is there anybody out there?"]
const SAY_SAVED := ["You saved my load, and me with it. Here, take this.", "I thought that was it. Thank you. This is for you."]

var g
var tf                           # traffic.gd
var rng := RandomNumberGenerator.new()   # its own, so the stations' fleets stay as they were
var look_t := 0.0
var wi := -1                     # the system all of this is about
var shots: Array = []            # where there is shooting now
var helpers: Array = []          # [{a: agent, ship: warship id, calm}]
var holdup := {}                 # {trader, bandit: agents, t, real, ships: [warship ids], tship}
var chase_t := 30.0
var hold_t := 60.0
var say_t := 0.0

func _init(game, traffic):
	g = game
	tf = traffic
	rng.seed = 33077

## A new galaxy, or a loaded one: the traffic has just been rebuilt.
func clear():
	for w in g.S.get("worlds", []):
		if (w.get("warships", []) as Array).any(func(s): return s.has("react")):
			w.warships = w.warships.filter(func(s): return not s.has("react"))
	helpers.clear()
	shots.clear()
	holdup = {}
	wi = int(g.S.get("current", 0))
	chase_t = 30.0
	hold_t = 60.0
	say_t = 0.0

# ------------------------------------------------------------------- frame

func step(dt: float, cur: int):
	if cur != wi:
		_left()
		wi = cur
	say_t -= dt
	chase_t -= dt
	hold_t -= dt
	_step_helpers(dt)
	_step_holdup(dt)
	look_t += dt
	var look := look_t >= LOOK
	if look:
		look_t = 0.0
		shots = _shots()
	var here: Array = tf.agents_in(cur).filter(func(a): return not a.has("lead"))
	for a in here:
		_make_way(a, here, dt, look)
	if look and not g.guided.active():
		_look_round(here)

## You left the system: whoever was busy with you gets on with their trip.
func _left():
	for h in helpers.duplicate():
		_stand_down(h, false)
	if not holdup.is_empty():
		_end_holdup("left")
	shots.clear()

func _look_round(here: Array):
	var me: Vector2 = g.S.player
	var down: bool = g.combat.flag_down()
	var foes: Array = [] if down or shots.is_empty() else _foes()
	for a in here:
		if not can_take(a):
			continue
		var p: Vector2 = tf.where(a)[0]
		if not foes.is_empty() and helpers.size() < HELPERS and p.distance_to(me) < HELP_R and would_help(a):
			_come(a)
			continue
		var hot = _near_shots(p)
		if hot != null and str(a.role) in HONEST:
			flee(a, hot)
			if say_t <= 0.0 and p.distance_to(me) < SCARE_R:
				_say(a, SAY_RUN)
			continue
		if down or hot != null:
			continue
		if a.has("captain") and p.distance_to(me) < BESIDE_R and g.captains.feel(int(a.captain)) >= g.captains.FRIEND and not a.has("beside") and (g.S.velocity as Vector2).length() > 60.0 and not g.lightspeed.busy():
			a["beside"] = true
			take(a, "beside", BESIDE_T, "Flying with you")
			_say(a, SAY_BESIDE)
			continue
		_greet(a, p, me)
	if shots.is_empty():
		_look_for_chase(here)
		_look_for_holdup(here)

# ------------------------------------------------------------- taking the helm

## Somebody who can be taken off their plan: under way, holding or working, in
## no lane, at no dock, and nobody's target.
func can_take(a: Dictionary) -> bool:
	var lg: Dictionary = a.leg
	return str(lg.k) in ["fly", "hold", "work"] and not lg.has("lane") and not lg.has("lit") and not lg.has("still") and not a.has("mark") and not a.has("lead") and tf.where(a)[0] != null

## Take the ship off its plan. `word` shows under its name tag.
func take(a: Dictionary, mode: String, dur: float, word: String):
	var w: Array = tf.where(a)
	if str(a.leg.k) != "free":
		a["was"] = a.leg
		a["old_task"] = a.task
	var v := 0.0
	if str(a.leg.k) == "fly":
		v = float(a.leg.spd)
	elif str(a.leg.k) == "free":
		v = float(a.leg.v)
	_drop_dodge(a)
	a.leg = {"k": "free", "wi": wi, "p": w[0], "a": float(w[1]), "v": v, "mode": mode, "t": 0.0, "dur": dur}
	a.task = word

func _drop_dodge(a: Dictionary):
	for k in ["dodge", "dodge_v", "goal", "lean"]:
		a.erase(k)

## Back to what it was doing, from where it is now.
func resume(a: Dictionary):
	var was: Dictionary = a.get("was", {})
	var p: Vector2 = a.leg.p
	a.task = str(a.get("old_task", a.task))
	a.erase("was")
	a.erase("old_task")
	var at := int(a.leg.wi)
	match str(was.get("k", "")):
		"fly":
			var done: float = float(was.path.len) * clampf(float(was.t) / maxf(0.01, float(was.dur)), 0.0, 1.0)
			var pts: Array = [p]
			for i in range(1, was.path.p.size()):
				# what is still ahead of it, without turning back for a point it is past
				if i == was.path.p.size() - 1 or (float(was.path.cum[i]) > done and p.distance_to(was.path.p.back()) > (was.path.p[i] as Vector2).distance_to(was.path.p.back())):
					pts.append(was.path.p[i])
			var lg := {"k": "fly", "wi": at, "pts": pts, "spd": float(was.spd)}
			if was.has("flash_out"):
				lg["flash_out"] = true
			a.plan.push_front(lg)
		"hold":
			a.plan.push_front({"k": "hold", "wi": at})
			a.plan.push_front({"k": "fly", "wi": at, "pts": [p, tf.hold_c(at)  + (p - tf.hold_c(at)).normalized() * tf.HOLD_R], "spd": tf.CRUISE * 0.7})
		"work":
			var lg: Dictionary = was.duplicate()
			lg.dur = maxf(5.0, float(was.dur) - float(was.t))
			lg.erase("from")
			a.plan.push_front(lg)
			a.plan.push_front({"k": "fly", "wi": at, "pts": [p, was.c], "spd": tf.CRUISE * 0.7})
	tf.next_leg(a)

## Out of the system from where it is: on to where it was going, or away for a
## while and then home.
func jump(a: Dictionary):
	var at := int(a.leg.wi)
	tf.flash(at, a.leg.p, Vector2.from_angle(float(a.leg.a)), false)
	a.erase("was")
	a.task = str(a.get("old_task", a.task))
	a.erase("old_task")
	var plan: Array = a.plan
	for i in range(plan.size()):
		if str(plan[i].k) == "jump":
			a.plan = plan.slice(i)
			tf.next_leg(a)
			return
	var home := plan.find_custom(func(l): return str(l.k) == "hold")
	var from := at
	for st in tf.stations:
		if int(st.wi) != at:
			from = int(st.wi)
			break
	a.plan = [{"k": "jump", "from": at, "to": at, "dur": BACK_T},
		{"k": "fly", "wi": at, "pts": tf.arrive_pts(at, from), "spd": tf.CRUISE, "flash_in": true}]
	a.plan += plan.slice(home) if home >= 0 else [{"k": "hold", "wi": at}, {"k": "lane_in", "wi": at}, {"k": "dock", "wi": at, "dur": 60.0}]
	tf.next_leg(a)

## traffic.gd tick(): a ship on a leg of ours.
func fly(a: Dictionary, dt: float):
	var lg: Dictionary = a.leg
	lg.t = float(lg.t) + dt
	if int(lg.wi) != int(g.S.current):
		resume(a)
		return
	var over: bool = float(lg.t) >= float(lg.dur)
	var me: Vector2 = g.S.player
	match str(lg.mode):
		"flee":
			_steer(lg, (lg.p as Vector2) + ((lg.p as Vector2) - (lg.from as Vector2)).normalized() * 1000.0, RUN_V, 1.8, dt)
			if over:
				jump(a)
		"chase":
			var them: Dictionary = tf.agent(int(lg.prey))
			var q = tf.where(them)[0] if not them.is_empty() else null
			if q == null or over:
				resume(a)
			else:
				_steer(lg, q, RUN_V * 0.95, 2.2, dt)
		"beside":
			if over or me.distance_to(lg.p) > BESIDE_R * 1.8 or not shots.is_empty() or g.combat.flag_down():
				resume(a)
				return
			_abreast(a, lg, dt)
		"come":
			if over or _foes().is_empty() or g.combat.flag_down():
				resume(a)
			elif me.distance_to(lg.p) < HELP_AT:
				_join(a)
			else:
				_steer(lg, me, RUN_V, 2.4, dt)
		"hunted":                     # the trader of a hold-up: for the station
			_steer(lg, tf.hold_c(int(lg.wi)), RUN_V * 0.55, 0.9, dt, sin(float(lg.t) * 2.2) * 0.35)
		"rob":
			var them: Dictionary = tf.agent(int(lg.prey))
			var q = tf.where(them)[0] if not them.is_empty() else null
			if q != null:
				var far: float = (q as Vector2).distance_to(lg.p)
				_steer(lg, q, RUN_V if far > 330.0 else RUN_V * 0.35, 2.4, dt)

## Turn toward a point and fly at it. `sway` is added to the heading.
func _steer(lg: Dictionary, to: Vector2, v: float, turn: float, dt: float, sway := 0.0):
	var want := (to - (lg.p as Vector2)).angle() + sway
	lg.a = rotate_toward(float(lg.a), want, turn * dt)
	lg.v = move_toward(float(lg.v), v, 420.0 * dt)
	lg.p = (lg.p as Vector2) + Vector2.from_angle(float(lg.a)) * float(lg.v) * dt

## Off your wing, at your speed.
func _abreast(a: Dictionary, lg: Dictionary, dt: float):
	var vel: Vector2 = g.S.velocity
	var on := vel.angle() if vel.length() > 40.0 else float(g.S.facing)
	if not lg.has("side"):
		lg["side"] = 1.0 if Vector2.from_angle(on).orthogonal().dot((lg.p as Vector2) - (g.S.player as Vector2)) > 0.0 else -1.0
		lg["vel"] = Vector2.from_angle(float(lg.a)) * float(lg.v)
	var spot: Vector2 = (g.S.player as Vector2) + Vector2(-20.0, (60.0 + 110.0 * float(a.sc)) * float(lg.side)).rotated(on)
	var want := vel + (spot - (lg.p as Vector2)) * 1.4
	lg.vel = (lg.vel as Vector2).lerp(want.limit_length(maxf(RUN_V, vel.length() + 260.0)), 1.0 - exp(-3.0 * dt))
	lg.p = (lg.p as Vector2) + (lg.vel as Vector2) * dt
	lg.v = (lg.vel as Vector2).length()
	lg.a = rotate_toward(float(lg.a), (lg.vel as Vector2).angle() if float(lg.v) > 60.0 else on, 2.5 * dt)

# ---------------------------------------------------------------- making way

## Whether this ship wants nothing to do with you.
func wary(a: Dictionary) -> bool:
	if a.has("captain") and g.captains.feel(int(a.captain)) < 0:
		return true
	return str(a.role) in HONEST and g.law.wanted(g.db.system_of(wi)) >= 1

func _make_way(a: Dictionary, here: Array, dt: float, look: bool):
	var lg: Dictionary = a.leg
	if not str(lg.k) in ["fly", "hold", "work"] or lg.has("lane") or lg.has("lit") or lg.has("still"):
		if a.has("dodge"):
			_drop_dodge(a)           # (a lane starts from where the ship is: next_leg())
		return
	if look:
		a["goal"] = _aside(a, here)
	var goal: Vector2 = a.get("goal", Vector2.ZERO)
	if goal == Vector2.ZERO and not a.has("dodge"):
		return
	# back on its line by the end of the leg
	var ease_: float = clampf((float(lg.dur) - float(lg.t)) / 2.5, 0.0, 1.0) if str(lg.k) == "fly" else 1.0
	var d: Vector2 = a.get("dodge", Vector2.ZERO)
	var v: Vector2 = a.get("dodge_v", Vector2.ZERO)
	var step_ := minf(dt, 0.05)
	v += ((goal * ease_ - d) * 2.9 - v * 3.4) * step_
	v = v.limit_length(230.0)
	d += v * step_
	if goal == Vector2.ZERO and d.length() < 1.0 and v.length() < 2.0:
		_drop_dodge(a)
		return
	a["dodge"] = d
	a["dodge_v"] = v
	if str(lg.k) == "fly":
		var u := Vector2.from_angle(float(tf.sample(lg, float(lg.t))[1]))
		a["lean"] = clampf(atan2(v.dot(u.orthogonal()), float(lg.spd)), -0.5, 0.5)
	else:
		a["lean"] = 0.0

## How far off its line it should be, and to which side.
func _aside(a: Dictionary, here: Array) -> Vector2:
	if a.has("mark"):
		return Vector2.ZERO
	var lg: Dictionary = a.leg
	var w: Array = tf.line(a)
	var p: Vector2 = w[0]
	var u := Vector2.from_angle(float(w[1]))
	var moving: bool = str(lg.k) == "fly"
	var v := u * float(lg.spd) if moving else Vector2.ZERO
	var goal := Vector2.ZERO
	if not g.combat.flag_down():
		var room := ROOM_WARY if wary(a) else ROOM * maxf(1.0, float(a.sc))
		goal = _round(p, u, v, g.S.player, g.S.velocity, room, moving, a)
	if moving:
		for b in here:
			if is_same(a, b) or str(b.leg.k) != "fly" or b.leg.has("lane"):
				continue
			var q: Array = tf.line(b)
			if (q[0] as Vector2).distance_squared_to(p) > 2.0e6:
				continue
			var o := _round(p, u, v, q[0], Vector2.from_angle(float(q[1])) * float(b.leg.spd), ROOM_SHIP, true, a)
			if o.length_squared() > goal.length_squared():
				goal = o
	return goal

func _round(p: Vector2, u: Vector2, v: Vector2, q: Vector2, qv: Vector2, room: float, moving: bool, a: Dictionary) -> Vector2:
	var r := p - q
	if not moving:
		var d := r.length()
		return Vector2.ZERO if d >= room else (r / d if d > 1.0 else Vector2.RIGHT) * (room - d)
	var rv := v - qv
	var when := clampf(-r.dot(rv) / maxf(1.0, rv.length_squared()), 0.0, AHEAD)
	var miss := r + rv * when
	if miss.length() >= room:
		return Vector2.ZERO
	var n := u.orthogonal()
	var off := miss.dot(n)
	# head on, it has to pick a side and stay with it: everyone goes right
	if absf(off) > 25.0 or not a.has("side"):
		a["side"] = signf(off) if absf(off) > 6.0 else 1.0
	var along := miss.dot(u)
	return n * float(a.side) * maxf(0.0, sqrt(maxf(0.0, room * room - along * along)) - off * float(a.side))

# ------------------------------------------------------------------ greeting

func _greet(a: Dictionary, p: Vector2, me: Vector2):
	if p.distance_to(me) > GREET_R or float(g.time) - float(a.get("wave", -1.0e9)) < GREET_GAP or wary(a) or str(a.role) == "bandit" or str(a.get("fac", "")) == "vharr":
		return
	var v := Vector2.from_angle(float(tf.where(a)[1])) * (float(a.leg.spd) if str(a.leg.k) == "fly" else 0.0)
	if (v - (g.S.velocity as Vector2)).length() < GREET_V:
		a["wave"] = float(g.time)

## 0 to 1 through a greeting, -1 for none.
func waving(a: Dictionary) -> float:
	var u := (float(g.time) - float(a.get("wave", -1.0e9))) / WAVE_T
	return u if u >= 0.0 and u < 1.0 else -1.0

## The rock of the wings that goes with it, added to the heading when drawn.
func rock(a: Dictionary) -> float:
	var u := waving(a)
	return sin(u * TAU * 2.0) * 0.16 * sin(u * PI) if u >= 0.0 else 0.0

# ------------------------------------------------------------------- shooting

func _shots() -> Array:
	var out: Array = []
	var cb = g.combat
	for s in g.S.worlds[wi].get("warships", []):
		if float(s.get("calm", 99.0)) < 2.5 and not s.get("disabled", false) and (float(s.hp) < cb.hp_cap(s) or float(s.sh) < cb.sh_cap(s)):
			out.append(s.p)
	if not cb.flag_down() and (float(g.S.get("flag_calm", 99.0)) < 2.5 or g.pilot.engaged()):
		out.append(g.S.player)
	return out

func _near_shots(p: Vector2):
	for q in shots:
		if p.distance_to(q) < SCARE_R:
			return q
	return null

func flee(a: Dictionary, from: Vector2, word := "Running from the shooting"):
	take(a, "flee", RUN_T + rng.randf_range(0.0, 2.0), word)
	a.leg["from"] = from

# ---------------------------------------------------------- patrols, smugglers

func _law_here() -> bool:
	return g.universe.lawful(g.db.system_of(wi))

func _look_for_chase(here: Array):
	if chase_t > 0.0 or not _law_here():
		return
	for a in here:
		if str(a.role) != "bandit" or not can_take(a):
			continue
		var p: Vector2 = tf.where(a)[0]
		for b in here:
			if str(b.role) != "police" or not can_take(b) or p.distance_to(tf.where(b)[0]) > CHASE_R:
				continue
			chase_t = CHASE_GAP
			flee(a, tf.where(b)[0], "Running from a patrol")
			take(b, "chase", RUN_T + 3.0, "Chasing the %s" % str(a.call))
			b.leg["prey"] = int(a.id)
			return

# ------------------------------------------------------------ help in a fight

## Pirates or Vharr on you now, that are no part of a job.
func _foes() -> Array:
	return g.S.worlds[wi].get("warships", []).filter(func(s): return _foe(s) and (s.p as Vector2).distance_to(g.S.player) < FOE_R)

func _foe(s: Dictionary) -> bool:
	if s.get("disabled", false) or float(s.hp) <= 0.0 or not g.combat.foe_of_player(s) or not (g.combat.is_pirate(s) or str(s.fac) == "vharr"):
		return false
	return not THEIRS.any(func(k): return s.has(k))

func would_help(a: Dictionary) -> bool:
	if a.has("captain"):
		return g.captains.feel(int(a.captain)) >= g.captains.FRIEND
	return (str(a.role) == "police" or (str(a.role) == "patrol" and str(a.fac) in ["concord", "security"])) and _law_here() and g.law.wanted(g.db.system_of(wi)) < 1 and not g.combat.hostile("concord", "you")

func _come(a: Dictionary):
	take(a, "come", 20.0, "Coming to help you")
	helpers.append({"a": a, "ship": -1, "wing": [], "calm": 0.0})
	_say(a, SAY_FRIEND if a.has("captain") else SAY_PATROL, true)

## Close enough: a warship from here on.
func _join(a: Dictionary):
	var h := _helper(a)
	if h.is_empty():
		resume(a)
		return
	h.ship = int(_warship(a, a.leg.p, float(a.leg.a)).id)
	for id in a.get("wings", []):
		var wa: Dictionary = tf.agent(int(id))
		if not wa.is_empty():
			h.wing.append(int(_warship(wa, tf.where(wa)[0], float(a.leg.a)).id))
	a.leg = {"k": "engaged", "wi": wi, "t": 0.0, "dur": 1.0e9}
	# a group splits up: one of them turns on the newcomer
	var foes := _foes()
	if foes.size() > 1 and not foes.any(func(s): return s.has("prey")):
		foes.back()["prey"] = h.ship

func _warship(a: Dictionary, p: Vector2, ang: float) -> Dictionary:
	var o: Dictionary = g.combat.spawn(wi, "concord", "interceptor" if str(a.role) in ["police", "patrol"] else "corvette", p)
	o.merge({"scripted": true, "pact": true, "react": int(a.id), "model": str(a.model), "sc": float(a.sc), "call": str(a.call), "a": ang, "home": p, "tough": HELP_TOUGH, "punch": HELP_PUNCH}, true)
	if str(a.role) == "police":
		o.police = true
	if a.has("captain"):
		o["captain"] = int(a.captain)
	o.hp = g.combat.hp_cap(o)
	o.sh = g.combat.sh_cap(o)
	return o

func _helper(a: Dictionary) -> Dictionary:
	for h in helpers:
		if is_same(h.a, a):
			return h
	return {}

func _step_helpers(dt: float):
	if helpers.is_empty():
		return
	var foes := _foes()
	for h in helpers.duplicate():
		if int(h.ship) < 0:
			if str(h.a.leg.get("mode", "")) != "come" or not tf.by_id.has(int(h.a.id)):
				helpers.erase(h)          # it was over before they got here
			continue
		var w: Dictionary = g.S.worlds[wi]
		var o: Dictionary = g.combat.find(w, int(h.ship))
		if o.is_empty():
			helpers.erase(h)              # shot down
			for id in h.wing:
				w.warships.erase(g.combat.find(w, int(id)))
			tf.remove(h.a)
			continue
		h.calm = 0.0 if not foes.is_empty() and not g.combat.flag_down() else float(h.calm) + dt
		if float(h.calm) > 1.5 or (not h.a.has("captain") and not would_help(h.a)):
			_stand_down(h, true)
			continue
		var n := 0
		for id in [h.ship] + h.wing:
			var s: Dictionary = g.combat.find(w, int(id))
			if not s.is_empty() and not s.get("disabled", false):
				_dogfight(s, foes, n, dt)
			n += 1

## Circle the nearest one, shooting (combat.gd fires at `tid`).
func _dogfight(s: Dictionary, foes: Array, n: int, dt: float):
	var t := {}
	var bd := INF
	for f in foes:
		var d: float = (f.p as Vector2).distance_to(s.p)
		if d < bd:
			bd = d
			t = f
	s.tid = int(t.get("id", -1))
	var to: Vector2 = s.p + Vector2.from_angle(float(s.a)) * 200.0
	if not t.is_empty():
		to = (t.p as Vector2) + Vector2.from_angle(float(g.time) * 0.9 + n * 2.6 + int(s.id)) * g.combat.reach(s) * 0.62
	s.a = rotate_toward(float(s.a), (to - (s.p as Vector2)).angle(), 3.2 * dt)
	s.p = (s.p as Vector2) + Vector2.from_angle(float(s.a)) * 300.0 * clampf(bd / 160.0, 0.6, 1.4) * dt
	s.state = "engage"

## It is over: an ordinary ship again. `said`: they have a word for you.
func _stand_down(h: Dictionary, said: bool):
	helpers.erase(h)
	var a: Dictionary = h.a
	if int(h.ship) < 0:
		return                            # (still on the way: its leg ends itself)
	var ws: Array = g.S.worlds[wi].get("warships", [])
	var o: Dictionary = g.combat.find(g.S.worlds[wi], int(h.ship))
	if o.is_empty():
		tf.remove(a)
		return
	for id in [h.ship] + h.wing:
		ws.erase(g.combat.find(g.S.worlds[wi], int(id)))
	_back(a, o)
	if said:
		_say(a, SAY_CLEAR, true)

## A warship's agent takes over again from where it is.
func _back(a: Dictionary, o: Dictionary):
	a.leg = {"k": "free", "wi": wi, "p": o.p, "a": float(o.a), "v": 200.0, "mode": "", "t": 0.0, "dur": 1.0}
	resume(a)

# ------------------------------------------------------------------- hold-ups

func _look_for_holdup(here: Array):
	if hold_t > 0.0 or not holdup.is_empty() or not g.travel_events.lock() in ["", "cooldown", "too soon"] or g.travel_events.first_trip():
		return
	for b in here:
		if str(b.role) != "bandit" or not can_take(b) or b.has("captain"):
			continue
		var p: Vector2 = tf.where(b)[0]
		for a in here:
			if not str(a.role) in ["hauler", "miner", "salvager"] or not can_take(a) or str(a.get("fac", "")) in ["vharr", "bandits"] or (a.get("items", {}) as Dictionary).is_empty():
				continue
			var q: Vector2 = tf.where(a)[0]
			if q.distance_to(p) < HOLD_R and q.distance_to(g.S.player) < HOLD_SEEN:
				start_holdup(a, b)
				return

func start_holdup(a: Dictionary, b: Dictionary):
	hold_t = HOLD_GAP
	take(a, "hunted", 1.0e9, "Under attack!")
	take(b, "rob", 1.0e9, "After the %s" % str(a.call))
	b.leg["prey"] = int(a.id)
	holdup = {"trader": a, "bandit": b, "t": 0.0, "real": false, "ships": [], "tship": -1}
	_say(a, SAY_ROB, true)

func _step_holdup(dt: float):
	if holdup.is_empty():
		return
	var h := holdup
	h.t = float(h.t) + dt
	if not h.real:
		if str(h.trader.leg.get("mode", "")) != "hunted" or str(h.bandit.leg.get("mode", "")) != "rob" or not tf.by_id.has(int(h.trader.id)) or not tf.by_id.has(int(h.bandit.id)):
			_end_holdup("left")           # one of them was pulled out of it (a raid of yours)
		elif not g.combat.flag_down() and (h.trader.leg.p as Vector2).distance_to(g.S.player) < HOLD_NEAR:
			_fight_holdup()
		elif float(h.t) > HOLD_T:
			_end_holdup("robbed")
		return
	var w: Dictionary = g.S.worlds[wi]
	var o: Dictionary = g.combat.find(w, int(h.tship))
	if o.is_empty():
		_end_holdup("lost")
		return
	var left: Array = h.ships.map(func(id): return g.combat.find(w, int(id))).filter(func(s): return not s.is_empty() and not s.get("disabled", false))
	if left.is_empty():
		_end_holdup("saved")
		return
	for s in left:
		if s.has("prey") and (float(s.hp) < g.combat.hp_cap(s) or float(s.sh) < g.combat.sh_cap(s)) and (s.p as Vector2).distance_to(g.S.player) < FOE_R:
			s.erase("prey")               # you have their attention
	# these are big hulls: nobody sits on top of anybody
	for i in range(left.size()):
		for q in [[o.p, 162.0]] + left.slice(0, i).map(func(x): return [x.p, 110.0]):
			var off: Vector2 = (left[i].p as Vector2) - (q[0] as Vector2)
			if off.length() < float(q[1]):
				left[i].p = (left[i].p as Vector2) + (off.normalized() if off.length() > 1.0 else Vector2.RIGHT) * minf(float(q[1]) - off.length(), 220.0 * dt)
	var to: Vector2 = tf.hold_c(wi)
	o.a = rotate_toward(float(o.a), (to - (o.p as Vector2)).angle() + sin(float(h.t) * 1.7) * 0.4, 1.2 * dt)
	o.p = (o.p as Vector2) + Vector2.from_angle(float(o.a)) * 130.0 * dt

## You are close enough to do something about it: warships, all of them.
func _fight_holdup():
	var h := holdup
	h.real = true
	var a: Dictionary = h.trader
	var b: Dictionary = h.bandit
	var o := _warship(a, a.leg.p, float(a.leg.a))
	o.punch = 0.2
	o.tough = 14.0
	o.hp = g.combat.hp_cap(o)
	h.tship = int(o.id)
	var tier := mini(int(g.travel_events.amb.TIER.get(g.travel_events._danger(wi), 1)), int(g.pay.flying_rank()))
	for x in [b] + b.get("wings", []).map(func(id): return tf.agent(int(id))):
		var p = tf.where(x)[0]
		if p == null:
			continue
		var s: Dictionary = g.combat.spawn_pirate(wi, "gunship" if is_same(x, b) else "fighter", p)
		g.combat.toughen(s, tier, false)
		s.merge({"model": str(x.model), "sc": float(x.sc), "call": str(x.call), "a": float(b.leg.a), "home": p, "prey": h.tship, "aggro": true, "react": int(x.id), "robber": true}, true)
		h.ships.append(int(s.id))
	a.leg = {"k": "engaged", "wi": wi, "t": 0.0, "dur": 1.0e9}
	tf.remove(b)

func _end_holdup(how: String):
	var h := holdup
	holdup = {}
	var a: Dictionary = h.trader
	if not h.real:
		if how == "robbed":
			_take_load(a)
		for x in [a, h.bandit]:
			if tf.by_id.has(int(x.id)) and str(x.leg.k) == "free" and int(x.leg.wi) == wi:
				if how == "robbed" and is_same(x, h.bandit):
					jump(x)
				else:
					resume(x)
		return
	var w: Dictionary = g.S.worlds[wi]
	var o: Dictionary = g.combat.find(w, int(h.tship))
	if how == "left":
		for id in h.ships:
			w.warships.erase(g.combat.find(w, int(id)))
	if how == "lost" or o.is_empty():
		tf.remove(a)
		return
	w.warships.erase(o)
	_back(a, o)
	if how == "saved":
		var pay: float = g.pay.job_pay(g.pay.flying_rank(), HOLD_MIN)
		g.earn(pay)
		if a.has("captain"):
			g.captains.deed(int(a.captain), "saved")
		_say(a, SAY_SAVED, true)
		g.notify("You saved the %s: +%s CR" % [str(a.call), g.fmt(pay)], Color("#8fe07a"))

## The bandit got what it came for.
func _take_load(a: Dictionary):
	if int(a.get("fid", -1)) >= 0:
		g.market.lose(int(a.fid))
		a.fid = -1
	a.cargo = {}
	a.items = {}
	a.value = 0
	a["old_task"] = "Robbed, and going home empty"

# --------------------------------------------------------------------- voices

func _say(a: Dictionary, lines: Array, always := false):
	if say_t > 0.0 and not always:
		return
	say_t = 45.0
	var text := str(lines[rng.randi() % lines.size()])
	if a.has("captain"):
		g.captains.say(int(a.captain), text)
	else:
		g.comms.say(str(a.call), "OPEN CHANNEL", text, Color("#7fd3ff") if str(a.role) in ["police", "patrol"] else Color("#cfe0f0"))

# -------------------------------------------------------------------- drawing

## A bandit's shots at the trader, for traffic.beams_now().
func beams(now: float) -> Array:
	if holdup.is_empty() or holdup.real or fmod(now, 1.1) > 0.45:
		return []
	var p: Vector2 = holdup.bandit.leg.p
	var q: Vector2 = holdup.trader.leg.p
	if p.distance_to(q) > 480.0 or not g.drawer.visible(q, 300.0):
		return []
	var miss := (q - p).normalized().orthogonal() * sin(floorf(now / 1.1) * 2.4) * 26.0
	return [[p + p.direction_to(q) * 18.0, q + miss, 2.4, Color(1.0, 0.45, 0.25), "beam"]]

## The lights of a greeting: two blinks from the nose.
func draw(v, a: Dictionary, p: Vector2, ang: float, order: float):
	var u := waving(a)
	if u < 0.0 or fmod(u * 3.0, 1.0) > 0.55 or u > 0.7:
		return
	var half: float = v.size_of(str(a.model)).x * float(a.sc) * 0.4
	var col := Color(0.55, 0.8, 1.0) if str(a.role) == "police" else Color(1.0, 0.92, 0.7)
	for s in [-1.0, 1.0]:
		var q := p + Vector2(half, half * 0.3 * s).rotated(ang)
		Energy.orb(v, q, 5.0, v.energy(col), float(g.time), 10.0, order + 2.0)
	v.add_light(p + Vector2.from_angle(ang) * half, 14.0, 120.0, col, 1.4)
