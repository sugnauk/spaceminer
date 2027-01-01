extends RefCounted
## How the ships of a fleet battle's line fly and shoot. Reached as g.bmoves;
## fleet_battle.ai() hands it every ship that is up against somebody, and
## combat.step_world() asks it whether a ship's guns bear.
##
##  * Fighters pick somebody to chase, few on the same one, and get on its tail.
##    Whoever is chased knows it, and stops hunting: it weaves, turns hard, or
##    runs for its own big ships with the other behind it, until it has shaken
##    it off or turned on it. It brakes so that the other flies past, or goes
##    close round a rock or a wreck: out of sight for LOST_T, it is lost.
##    A chase lasts CHASE_T at most, guns firing in bursts. Some fly as
##    a wingman on another's quarter and take on whoever is after it, and some
##    make strafing runs along the side of a big ship.
##  * Frigates and destroyers circle what they fight and change their tack. They
##    throw themselves sideways out of the way of heavy shells (dodge()).
##    Badly hurt or with hot guns they get behind a rock or a wreck (_hide()).
##  * Heavy ships and flagships are slow: wide turns, and always round to bring
##    a broadside to bear. With nobody near they sail up and down their line.
##  * Big ships fight each other with shells you can see coming (volley()): they
##    fly to where the target was going to be, so a ship that turned away in
##    time is missed. Everything else still fires beams, at what is in front of it.
##  * Guns overheat (flight/gun_heat.gd). A ship that vents can't fire and takes
##    more: a fighter breaks off and the one it was after turns on it, and
##    everybody looks for such a ship first.
##
## State is kept here by ship id, never on the ship, and is not saved.

const CHASE_T := Vector2(7.0, 12.0)    # seconds after one enemy
const TAIL := 55.0                     # a chaser leaves this much between its bow and the stern ahead
const EASY := 0.55                     # of its turn a ship being chased uses: it can be followed
const HOLD_ON := 3.5                   # seconds somebody with a tail in sight puts up with one on its own
const RINGED := 2.0                    # seconds two ships may turn after each other before one flies out of it
const ON_TAIL := 330.0                 # and is felt from this near
const CROWD := 0.9                     # each other hunter makes a target seem this much further
const WINGMEN := 0.3                   # share of new fighters that fly on somebody's wing
const STRAFE := 0.22                   # and of picks that are a run along a big ship
const BREAK_T := Vector2(1.0, 2.4)     # one trick of a ship being chased, then the next
const SHAKEN := 0.8                    # seconds nobody was on its tail: it got away
const TURN_ON := 0.08                  # chance after each trick to turn on the chaser
const BURST := Vector2(0.7, 0.75)      # seconds a fighter's guns fire, then rest
const LOST_T := 0.7                    # out of its sight this long, a ship has shaken off its chaser
const BRAKE := 0.3                     # of its speed, so that a chaser flies past
const ROCK_R := 300.0                  # something solid this near is worth flying round
const HOT := 0.55                      # a ship with hot guns seems this much nearer
const WARM := 0.6                      # a line fighter's guns heat this fast, of one that is after you: chases last
const SALVO := {"medium": 0.24, "heavy": 0.26, "capital": 0.26}      # of its guns' heat, a salvo
const HIDE_R := 380.0                  # how far a frigate goes for cover
const HIDE_HP := 0.35                  # below this hull it does
const HIDE_T := Vector2(6.0, 14.0)     # seconds there, then back in the fight
const WRECK_V := 70.0                  # how fast a ship is shouldered off a wreck
const LEASH := [900.0, 520.0, 330.0]   # how far from its place a row fights
const FLAG_LEASH := 200.0
const DUEL_R := 540.0                  # two flagships circle this far apart, clear of each other's shields
const CONE := 0.5                      # a fighter's guns bear this far off its nose
const RAKE := 1.5                      # and in a strafing run
const NIMBLE := {"small": 1.0, "light": 0.9, "medium": 0.75, "heavy": 0.42, "capital": 0.4}      # of its usual turn (dogfight.TURN)
const DRIFT := {"small": 4.0, "light": 3.0, "medium": 1.5, "heavy": 0.7, "capital": 0.5}         # how fast its way follows its nose
const TACK := {"medium": Vector2(7.0, 13.0), "heavy": Vector2(16.0, 26.0), "capital": Vector2(20.0, 32.0)}
const SHELL_REACH := 1.45              # of a big ship's gun range
const SHELL_V := 330.0
const RELOAD := {"medium": 2.2, "heavy": 3.4, "capital": 4.2}
const ROUNDS := {"medium": 1, "heavy": 2, "capital": 3}
const SEE_T := 0.25                    # seconds between looks for a rock in the line of fire
const SPREAD := 26.0                   # a gunner's error at full range
const SHELLS := 40                     # in the air at once
const BOW := 0.45                      # a heavy ship's guns don't bear this near bow or stern
const DODGE := 0.65                    # chance a frigate or destroyer sees a shell coming
const DODGE_V := 130.0
const DODGE_CD := 3.5
## Damage, so a battle lasts as long as when every gun in range always hit.
const BEAM_K := 6.6
const SHELL_K := 5.0

var g
var rng := RandomNumberGenerator.new()
var st := {}                           # ship id -> its state
var load := {}                         # ship id -> how many are after it
var tick := 0.0
var shells: Array = []                 # {a, b, t, dur, side, to, by, dmg, r}
var stats := {"chase": 0, "break": 0, "strafe": 0, "shells": 0, "hit": 0, "miss": 0, "dodge": 0, "hot": 0, "lost": 0, "rock": 0, "hide": 0}

func _init(game):
	g = game
	clear()

func clear():
	rng.seed = 7373
	st.clear()
	load.clear()
	shells.clear()
	tick = 0.0

## Every frame of a live battle (fleet_battle.step).
func step(e: Dictionary, dt: float):
	tick -= dt
	if tick <= 0.0:
		tick = 0.5
		load.clear()
		var w: Dictionary = g.S.worlds[int(e.wi)]
		for id in st.keys():
			var s: Dictionary = g.combat.find(w, id)
			if s.is_empty():
				st.erase(id)
			elif int(s.tid) >= 0:
				load[int(s.tid)] = int(load.get(int(s.tid), 0)) + 1
	_shells(e, dt)

func state(s: Dictionary) -> Dictionary:
	var id := int(s.id)
	if not st.has(id):
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		st[id] = {"m": "", "t": 0.0, "side": side, "v": Vector2.from_angle(float(s.a)) * 40.0, "push": Vector2.ZERO, "cd": rng.randf_range(0.5, 3.0),
			"look": rng.randf_range(0.0, 0.5), "dodge": 0.0, "lead": -1, "wing": int(s.row) == 0 and rng.randf() < WINGMEN, "by": -1, "by_t": -9.0}
	return st[id]

# --------------------------------------------------------------- who to fight

## The best enemy for s near `centre`: near, good to shoot at, and not
## everybody's already. big: 1 only frigates and up, -1 only smaller, 0 any.
func pick(w: Dictionary, s: Dictionary, centre: Vector2, r: float, big := 0) -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	var k: Dictionary = g.combat.COUNTER[str(s.cls)]
	var mine := int(s.tid)
	for o in w.warships:
		if (o.p as Vector2).distance_squared_to(centre) > r * r or o.get("disabled", false) or o.has("rout") or not g.combat._foes(s, o):
			continue
		var size: String = g.combat.SIZE.get(str(o.cls), "small")
		var heavy := size in ["medium", "heavy", "capital"]
		if big != 0 and heavy != (big > 0):
			continue
		var n := int(load.get(int(o.id), 0)) - (1 if int(o.id) == mine else 0)
		var d: float = (o.p as Vector2).distance_to(s.p) / sqrt(float(k[size])) * (1.0 + CROWD * n)
		if g.gheat.venting(o):
			d *= HOT
		if big <= 0:
			d *= 1.0 + 0.35 * absf(wrapf(((o.p as Vector2) - (s.p as Vector2)).angle() - float(s.a), -PI, PI))      # ahead of it first
		if d < bd:
			bd = d
			best = o
	return best

func aim(s: Dictionary, t: Dictionary):
	var was := int(s.tid)
	var id := int(t.get("id", -1))
	if was == id:
		return
	if load.has(was):
		load[was] = maxi(0, int(load[was]) - 1)
	if id >= 0:
		load[id] = int(load.get(id, 0)) + 1
	s.tid = id

# -------------------------------------------------------------------- flying

## A line ship's frame. at: its place in the line. False: nobody to fight.
func fly(e: Dictionary, w: Dictionary, s: Dictionary, at: Vector2, dt: float) -> bool:
	var m := state(s)
	m.t = float(m.t) - dt
	m.look = float(m.look) - dt
	m.cd = float(m.cd) - dt
	m.dodge = float(m.dodge) - dt
	if m.push != Vector2.ZERO:
		s.p = (s.p as Vector2) + (m.push as Vector2) * dt
		m.push = (m.push as Vector2).move_toward(Vector2.ZERO, DODGE_V * 1.1 * dt)
	if int(s.row) == 0:
		return _fighter(w, s, m, at, dt)
	return _big(e, w, s, m, at, dt)

## Turn the nose to a place and go where it points, the way lagging behind the
## nose by the ship's weight.
func glide(s: Dictionary, m: Dictionary, to: Vector2, dt: float, k: float, nimble := 1.0):
	var size: String = g.dogfight.size_of(s)
	var turn: float = nimble * float(g.dogfight.TURN.get(size, 2.0)) * float(NIMBLE.get(size, 1.0))
	var hull: Vector2 = g.dogfight.half(s)
	var r := minf(hull.x, hull.y) * 0.9 if int(s.get("row", 0)) == 0 else (hull.x + hull.y) * 0.5
	to = g.cover.way(s.p, to, r)
	var a := float(s.a)
	a += clampf(wrapf((to - s.p).angle() - a, -PI, PI), -turn * dt, turn * dt)
	s.a = a
	var spd: float = float(g.combat.cls(str(s.cls)).spd) * k * lerpf(0.35, 1.0, g.combat.esub(s, "engines"))
	m.v = (m.v as Vector2).lerp(Vector2.from_angle(a) * spd, minf(1.0, dt * float(DRIFT.get(size, 2.0))))
	s.p = g.cover.ease_out((s.p as Vector2) + (m.v as Vector2) * dt, r, WRECK_V * dt)

func way(o: Dictionary) -> Vector2:
	return st[int(o.id)].v if st.has(int(o.id)) else g.dogfight.vel(o)

# ----------------------------------------------------------------- fighters

func _fighter(w: Dictionary, s: Dictionary, m: Dictionary, at: Vector2, dt: float) -> bool:
	var me: Vector2 = s.p
	var now := float(g.time)
	# guns too hot: away until they have cooled
	var hot: bool = g.gheat.venting(s)
	if hot and not m.get("hot", false):
		stats.hot += 1
		if str(m.m) != "break":
			_trick(s, m)
			m.t = maxf(float(m.t), 1.6)
	m.hot = hot
	# somebody on my tail
	if str(m.m) != "break" and float(m.dodge) <= 0.0 and now - float(m.by_t) < 0.3:
		m.sat = float(m.get("sat", 0.0)) + dt
		if now - float(m.get("on", -9.0)) > 0.4 or float(m.sat) > HOLD_ON:
			m.sat = 0.0
			_trick(s, m)
	if str(m.m) == "break":
		if float(m.t) <= 0.0 and now - float(m.by_t) < SHAKEN and rng.randf() > TURN_ON:
			_trick(s, m)           # still there: something else
		# its guns have gone hot: round and after it
		if not hot and now - float(m.by_t) < 2.0 and g.gheat.venting({"id": int(m.by)}):
			m.t = 0.0
		if float(m.t) > 0.0:
			_break(w, s, m, at, dt)
			return true
		# out of it: turn on whoever it was, if it is still there
		m.m = ""
		m.dodge = rng.randf_range(2.0, 4.0)
		var by: Dictionary = g.combat.find(w, int(m.by))
		if not by.is_empty() and not by.get("disabled", false) and me.distance_to(by.p) < 420.0 and g.combat._foes(s, by):
			_chase(s, m, by)
	var t: Dictionary = g.combat.find(w, int(s.tid))
	var gone: bool = t.is_empty() or t.get("disabled", false) or t.has("rout")
	if gone or float(m.t) <= 0.0 or me.distance_to(at) > LEASH[0]:
		if gone and float(m.look) > 0.0:
			return false
		m.look = 0.5
		t = {}
		m.m = ""
		if me.distance_to(at) < LEASH[0]:
			if rng.randf() < STRAFE:
				t = pick(w, s, me, 700.0, 1)
				if not t.is_empty():
					m.m = "strafe"
					m.t = 9.0
					m.leg = 0
					stats["strafe"] += 1
			if t.is_empty():
				t = pick(w, s, me, 800.0, -1)
				if t.is_empty():
					t = pick(w, s, me, 800.0, 0)
				if not t.is_empty():
					_chase(s, m, t)
		aim(s, t)
		if t.is_empty():
			return false
	if str(m.m) == "strafe":
		return _strafe(s, m, t, dt)
	if bool(m.wing) and _wing(w, s, m, dt):
		return true
	# it went round a rock and didn't come out where it should have
	m.blind = float(m.get("blind", 0.0)) + dt if not _open(s, t, m) else 0.0
	if float(m.blind) > LOST_T:
		m.blind = 0.0
		m.m = ""
		m.t = 0.0
		stats.lost += 1
		aim(s, {})
		return false
	# on its tail: aim for a place behind it, then for where it is going
	var v := way(t)
	var d: float = me.distance_to(t.p)
	var nose := Vector2.from_angle(float(t.a))
	var tail: float = TAIL + g.dogfight.half(s).x + g.dogfight.half(t).x
	var behind: Vector2 = (t.p as Vector2) - nose * tail
	var off := absf(wrapf(((t.p as Vector2) - me).angle() - float(t.a), -PI, PI))
	var to: Vector2 = (t.p as Vector2) + v * 0.25 if off < 1.1 and d < ON_TAIL else behind + v * clampf(d / 400.0, 0.1, 0.8)
	var mine: float = maxf(60.0, float(g.combat.cls(str(s.cls)).spd))
	# matches its speed close in, opens up to close the gap
	glide(s, m, to, dt, clampf((v.length() + (d - tail) * 1.6) / mine, 0.55, 1.35), 1.15)
	# round and round after each other: one of them flies straight out
	m.ring = float(m.get("ring", 0.0)) + dt if off > 0.9 and d < 300.0 else maxf(0.0, float(m.get("ring", 0.0)) - dt * 0.5)
	if float(m.ring) > RINGED:
		m.ring = 0.0
		_trick(s, m)
		m.how = 4
		m.t = rng.randf_range(1.2, 2.0)
		return true
	if off < 1.0 and d < ON_TAIL and float(m.blind) <= 0.0 and st.has(int(t.id)):
		m.on = now
		m.t = maxf(float(m.t), 0.6)      # it doesn't let go while it has it
		st[int(t.id)].by = int(s.id)
		st[int(t.id)].by_t = now
	return true

func _chase(s: Dictionary, m: Dictionary, t: Dictionary):
	m.m = "chase"
	m.t = rng.randf_range(CHASE_T.x, CHASE_T.y)
	aim(s, t)
	stats.chase += 1

func _trick(s: Dictionary, m: Dictionary):
	m.m = "break"
	m.t = rng.randf_range(BREAK_T.x, BREAK_T.y)
	m.how = rng.randi() % 5
	if int(m.how) == 4:
		m.how = 5
	m.rock = g.cover.near(s.p, ROCK_R) if g.cover.some() and rng.randf() < 0.6 else []
	if not (m.rock as Array).is_empty():
		m.how = 6
		m.t = float(m.t) + 1.5
		stats.rock += 1
	m.side = 1.0 if rng.randf() < 0.5 else -1.0
	m.from = float(s.a)
	m.erase("home")
	aim(s, {})
	stats["break"] += 1

## Shaking somebody off: a hard turn, a weave, or home to the big guns.
func _break(w: Dictionary, s: Dictionary, m: Dictionary, at: Vector2, dt: float):
	var fwd := float(s.a)
	var k := 0.85
	var bend := EASY
	var to: Vector2
	match int(m.how):
		0:
			to = s.p + Vector2.from_angle(fwd + 1.3 * float(m.side)) * 200.0
		1, 2:
			to = s.p + Vector2.from_angle(float(m.from) + float(m.side) * sin(float(m.t) * 4.0)) * 200.0
		4:
			to = s.p + Vector2.from_angle(float(m.from)) * 200.0
		5:
			to = s.p + Vector2.from_angle(float(m.from) + 0.5 * float(m.side)) * 200.0
			k = BRAKE
		6:
			# close round it, on the side it is already going
			var o: Vector2 = (s.p as Vector2) - (m.rock[0] as Vector2)
			var turn := 1.0 if o.cross(m.v) >= 0.0 else -1.0
			to = (m.rock[0] as Vector2) + o.normalized().rotated(0.8 * turn) * (float(m.rock[1]) + g.dogfight.half(s).x + 70.0)
			k = 1.0
			bend = 1.0
		_:
			if not m.has("home"):
				m.home = at + (at - (g.battle.cur.p as Vector2)).normalized() * 320.0
			to = m.home
	if (s.p as Vector2).distance_to(at) > LEASH[0]:
		to = at
	glide(s, m, to, dt, k, bend)

## On another's quarter, on whoever is after it or what it is after itself.
func _wing(w: Dictionary, s: Dictionary, m: Dictionary, dt: float) -> bool:
	var o: Dictionary = g.combat.find(w, int(m.lead))
	if o.is_empty() or o.has("rout") or o.has("duel") or not st.has(int(o.id)):
		m.lead = -1
		if float(m.cd) > 0.0:
			return false
		m.cd = 1.5
		var bd := 500.0
		for x in w.warships:
			if int(x.get("row", -1)) != 0 or str(x.get("ev_side", "")) != str(s.ev_side) or int(x.id) == int(s.id) or not st.has(int(x.id)) or bool(st[int(x.id)].wing):
				continue
			var d: float = (x.p as Vector2).distance_to(s.p)
			if d < bd:
				bd = d
				m.lead = int(x.id)
		return false
	var lm: Dictionary = st[int(o.id)]
	if str(lm.m) == "break" and int(lm.by) >= 0:
		var by: Dictionary = g.combat.find(w, int(lm.by))
		if not by.is_empty() and int(s.tid) != int(by.id):
			_chase(s, m, by)       # get it off my leader
		return false
	if (o.p as Vector2).distance_to(s.p) > 420.0 or str(lm.m) == "strafe":
		return false
	var q: Vector2 = (o.p as Vector2) + Vector2(-58.0, 52.0 * float(m.side)).rotated(float(o.a)) + (lm.v as Vector2) * 0.35
	var gap := q.distance_to(s.p)
	glide(s, m, q + (lm.v as Vector2) * 0.3, dt, clampf(((lm.v as Vector2).length() + gap * 1.2 - 40.0) / maxf(60.0, float(g.combat.cls(str(s.cls)).spd)), 0.5, 1.15))
	if int(o.tid) >= 0 and int(s.tid) != int(o.tid):
		var t: Dictionary = g.combat.find(w, int(o.tid))
		if not t.is_empty():
			aim(s, t)
	return true

## Along a big ship's side from stern to bow, out, and round for another.
func _strafe(s: Dictionary, m: Dictionary, t: Dictionary, dt: float) -> bool:
	var h: Vector2 = g.dogfight.half(t)
	var ax := Vector2.from_angle(float(t.a))
	var up: Vector2 = ax.orthogonal() * float(m.side) * (h.y + 34.0)
	var to: Vector2
	if int(m.leg) == 0:
		to = (t.p as Vector2) - ax * (h.x + 190.0) + up * 1.5
		if (s.p as Vector2).distance_to(to) < 60.0:
			m.leg = 1
	elif int(m.leg) == 1:
		to = (t.p as Vector2) + ax * (h.x + 110.0) + up
		if (s.p as Vector2).distance_to(to) < 55.0:
			m.leg = 2
	else:
		to = (t.p as Vector2) + ax * (h.x + 420.0) + up * 5.0
		if (s.p as Vector2).distance_to(to) < 90.0:
			m.t = 0.0
	glide(s, m, to, dt, 1.0)
	return true

# ---------------------------------------------------------------- big ships

func _big(e: Dictionary, w: Dictionary, s: Dictionary, m: Dictionary, at: Vector2, dt: float) -> bool:
	var row := int(s.row)
	var size: String = g.dogfight.size_of(s)
	var flag := bool(s.get("cmdr", false))
	var leash: float = FLAG_LEASH if flag else LEASH[row]
	var r: float = g.combat.reach(s)
	var t: Dictionary = g.combat.find(w, int(s.tid))
	if t.is_empty() or float(m.look) <= 0.0:
		if t.is_empty() and float(m.look) > 0.0 and int(s.tid) < 0:
			_cruise(e, s, m, at, dt)
			return true
		m.look = 0.9
		var n: Dictionary = g.bgoals.focus(e, s)
		if n.is_empty():
			n = pick(w, s, s.p, r * SHELL_REACH + 160.0, 1)
		if n.is_empty():
			n = pick(w, s, s.p, r, -1)
		t = n
		aim(s, t)
	var far := (s.p as Vector2).distance_to(at)
	if t.is_empty() or far > leash * 1.3:
		_cruise(e, s, m, at, dt)
		return true
	if row == 1 and _hide(s, m, t, at, dt):
		return true
	# round it at gun range, broadside on, and about again after a while
	if float(m.t) <= 0.0:
		var tk: Vector2 = TACK.get(size, TACK.medium)
		m.t = rng.randf_range(tk.x, tk.y)
		m.side = -float(m.side)
	var from: Vector2 = (s.p as Vector2) - (t.p as Vector2)
	if from.length() < 1.0:
		from = Vector2.RIGHT
	var want: float = r * (0.95 if row == 1 else 1.1)
	if flag and t.get("cmdr", false):
		want = maxf(want, DUEL_R)
	var to: Vector2 = (t.p as Vector2) + from.normalized().rotated(0.75 * float(m.side)) * want
	if far > leash:
		m.side = -float(m.side) if float(m.cd) > 0.0 and (to - at).length() > far else float(m.side)
		to = to.lerp(at, 0.7)
	if m.has("clear"):
		to += (m.clear as Vector2) * 260.0      # somebody close by: turns away from it
	glide(s, m, to, dt, 0.8 if row == 1 else (0.5 if flag else 0.62))
	return true

## A frigate or destroyer that is badly hurt or has hot guns puts a rock or a
## wreck between itself and what it fights.
func _hide(s: Dictionary, m: Dictionary, t: Dictionary, at: Vector2, dt: float) -> bool:
	var now := float(g.time)
	if now >= float(m.get("hid", 0.0)):
		if now < float(m.get("hid", 0.0)) + HIDE_T.y or not g.cover.some():
			return false
		if not g.gheat.venting(s) and float(s.hp) > g.combat.hp_cap(s) * HIDE_HP:
			return false
		m.rock = g.cover.near(s.p, HIDE_R)
		if (m.rock as Array).is_empty() or (m.rock[0] as Vector2).distance_to(at) > LEASH[1]:
			m.hid = now - HIDE_T.y + 1.0       # looks again in a second
			return false
		m.hid = now + HIDE_T.x
		stats.hide += 1
	var h: Vector2 = g.dogfight.half(s)
	glide(s, m, g.cover.behind(m.rock, t.p, (h.x + h.y) * 0.5), dt, 0.9)
	return true

## Nobody in reach: up and down its stretch of the line.
func _cruise(e: Dictionary, s: Dictionary, m: Dictionary, at: Vector2, dt: float):
	var along: Vector2 = g.battle.OUT.orthogonal() * float(m.side)
	var to := at + along * 150.0
	if (s.p as Vector2).distance_to(to) < 60.0 or ((s.p as Vector2) - at).dot(along) > 120.0:
		m.side = -float(m.side)
	glide(s, m, to, dt, 0.75 if (s.p as Vector2).distance_to(at) > 260.0 else 0.45)

# -------------------------------------------------------------------- guns

func _shells_at(s: Dictionary, t: Dictionary) -> bool:
	return int(s.get("row", 0)) > 0 and not s.has("goal") and g.dogfight.size_of(t) in ["medium", "heavy", "capital"]

## What a line ship's beams do to t now: 0 when they don't bear, or when it
## fights with shells instead (combat.step_world).
func beam_k(s: Dictionary, t: Dictionary) -> float:
	if s.has("goal") or not s.has("row"):
		return 1.0
	if _shells_at(s, t):
		return 0.0
	var m: Dictionary = state(s)
	if g.gheat.venting(s):
		return 0.0
	if int(s.row) > 0:
		return 1.0 if _open(s, t, m) else 0.0      # its small turrets reach all round
	if str(m.get("m", "")) == "break" or fposmod(float(g.time) + int(s.id) * 0.37, BURST.x + BURST.y) > BURST.x:
		return 0.0
	var off := absf(wrapf(((t.p as Vector2) - (s.p as Vector2)).angle() - float(s.a), -PI, PI))
	return BEAM_K if off < (RAKE if str(m.get("m", "")) == "strafe" else CONE) and _open(s, t, m) else 0.0

## A line ship's beams have fired for dt (combat.step_world). The small turrets of
## a big ship stay cool: its heavy guns are what heats it.
func fired(s: Dictionary, dt: float):
	if int(s.get("row", 1)) == 0 and not s.has("goal"):
		g.gheat.foe_shot(s, dt * WARM)

## No rock between s and t: looked at a few times a second.
func _open(s: Dictionary, t: Dictionary, m: Dictionary) -> bool:
	if not g.cover.some():
		return true
	if float(g.time) - float(m.get("saw", -9.0)) > SEE_T:
		m.saw = float(g.time)
		m.clear_to = g.cover.stop(s.p, t.p) == Vector2.INF
	return bool(m.clear_to)

## Its heavy guns, once they are loaded and bear (fleet_battle.ai).
func volley(w: Dictionary, s: Dictionary, dt: float):
	var t: Dictionary = g.combat.find(w, int(s.tid))
	var m := state(s)
	if t.is_empty() or float(m.cd) > 0.0 or not _shells_at(s, t) or shells.size() >= SHELLS or g.gheat.venting(s) or float(g.time) < float(m.get("hid", 0.0)):
		return
	var to: Vector2 = (t.p as Vector2) - (s.p as Vector2)
	var d := to.length()
	var r: float = g.combat.reach(s) * SHELL_REACH
	if d > r + g.dogfight.half(t).x:
		return
	var off := absf(wrapf(to.angle() - float(s.a), -PI, PI))
	var size: String = g.dogfight.size_of(s)
	var heavy := size != "medium"
	if (heavy and (off < BOW or off > PI - BOW)) or (not heavy and off > 2.2):
		m.cd = 0.2
		return
	var load_t := float(RELOAD[size]) * rng.randf_range(0.85, 1.15)
	m.cd = load_t
	g.gheat.salvo(s, float(SALVO[size]), load_t * 1.3)
	var n := int(ROUNDS[size])
	var dmg: float = g.combat.dps(s) * float(g.combat.COUNTER[str(s.cls)][g.combat.SIZE[str(t.cls)]]) * g.battle.vs_mult(s, t) * load_t * SHELL_K / n
	var h: Vector2 = g.dogfight.half(s)
	var fwd := Vector2.from_angle(float(s.a))
	for i in range(n):
		var a: Vector2 = (s.p as Vector2) + fwd * h.x * (0.5 * (i - (n - 1) * 0.5)) + to.normalized() * h.y * 0.6
		var dur := maxf(0.35, a.distance_to(t.p) / SHELL_V)
		var b: Vector2 = (t.p as Vector2) + way(t) * dur + Vector2.from_angle(rng.randf() * TAU) * SPREAD * g.bfields.stray() * rng.randf() * d / maxf(1.0, r) + fwd * 14.0 * (i - (n - 1) * 0.5)
		# a rock in the way takes it
		var wall: Vector2 = g.cover.stop(a, b)
		if wall != Vector2.INF:
			b = wall
			dur = maxf(0.2, a.distance_to(b) / SHELL_V)
		shells.append({"wall": wall != Vector2.INF, "a": a, "b": b, "t": -0.14 * i, "dur": dur, "side": str(s.ev_side), "to": int(t.id), "by": int(s.id), "dmg": dmg, "k": 1.25 if heavy else 0.85})
		stats.shells += 1
	s.fx_to = t.p                 # its turrets are on it (combat_view.war_parts)
	if not g.smoke:
		g.cfx.muzzle((s.p as Vector2) + to.normalized() * h.y * 0.8, to.normalized(), 1, g.combat_view.glow(str(s.fac)), "sw_capital" if heavy else "sw_cannon", 1.4 if heavy else 0.9)
	dodge(t, m, shells[-1])

## A frigate or destroyer under fire puts on a burst sideways.
func dodge(t: Dictionary, _by: Dictionary, x: Dictionary):
	if g.dogfight.size_of(t) != "medium" or not st.has(int(t.id)) or t.has("goal"):
		return
	var m: Dictionary = st[int(t.id)]
	if float(m.dodge) > 0.0 or rng.randf() > DODGE:
		return
	m.dodge = DODGE_CD
	# out of the shell's way, to the side it is already leaning
	var side: Vector2 = ((x.b as Vector2) - (x.a as Vector2)).normalized().orthogonal()
	if side.dot(m.v) < 0.0:
		side = -side
	m.push = side * DODGE_V * rng.randf_range(0.8, 1.15)
	stats.dodge += 1

func _shells(e: Dictionary, dt: float):
	var w: Dictionary = g.S.worlds[int(e.wi)]
	var keep: Array = []
	for x in shells:
		x.t = float(x.t) + dt
		if float(x.t) < float(x.dur):
			keep.append(x)
			continue
		var t: Dictionary = g.combat.find(w, int(x.to))
		var on: bool = not t.is_empty() and not bool(x.wall) and g.dogfight.in_reach(t, x.b, 5.0)
		stats["hit" if on else "miss"] += 1
		if not g.smoke:
			g.blasts.add(x.b, (17.0 if on else 11.0) * float(x.k), 0.0, 8.0)
		if on and not t.get("disabled", false) and float(t.hp) > 0.0 and g.combat.hit(int(e.wi), t, float(x.dmg) * g.gheat.hurt(t)):
			var s: Dictionary = g.combat.find(w, int(x.by))
			if not s.is_empty():
				s.kills = int(s.kills) + 1
			g.combat.destroy(int(e.wi), t)
	shells = keep

## Voxel pass (fleet_battle.draw_voxel).
func draw_voxel(v):
	for x in shells:
		if float(x.t) < 0.0:
			continue
		var f := float(x.t) / float(x.dur)
		var p: Vector2 = (x.a as Vector2).lerp(x.b, f)
		if not g.drawer.visible(p, 60.0):
			continue
		var up := sin(f * PI) * 14.0 + 8.0
		v.put("vx_tpart_shell_" + g.titans.fleet(str(x.side)), p, ((x.b as Vector2) - (x.a as Vector2)).angle(), 0.8 * float(x.k), Color(0, 0, 0, 1), up, p.y + 200.0)
		g.vworld._defer_fx("halo", [p - Vector2(0, up * v.view_tan), 24.0 * float(x.k), g.combat_view.glow(str(x.side)), 0.4])
