extends RefCounted
## War charge and ultimates (war battles stage 5, plan:
## https://claude.ai/artifact/65Ht6FDUDqWE84hHPzChog section 6). Reached as
## g.ults.
##
##  * War charge (S.abilities.charge, 0 to 100) fills in any fight: every
##    kill by the size of the ship (GAIN), assists in fleet battles for a
##    share of that. About ten kills fill it. It is saved, and carries over
##    between fights and ships; losing a ship in a battle costs a quarter
##    (fleet_battle.eject).
##  * One ultimate per hull (kind()): the Spinal Lance (battleships and
##    dreadnoughts), the Full Broadside (other line ships), the Swarm Launch
##    (carriers and the Dreadminer), and on every S and M ship the smaller
##    Ace Surge. Key V, both bumpers on a pad (action "ult"). It takes a full
##    charge, and is refused with nobody in reach so a full bar is never
##    wasted.
##  * Its damage is a share of what a ship of that size can take (SHARE), so
##    it hits as hard whatever guns you carry and however tough the line is.
##  * Kills and assists made by the ultimate don't refill the charge.
##  * Fleet commanders have one too: from the second phase of a battle each
##    flagship winds up a Spinal Lance (cmd). The enemy's may be aimed at
##    you: a red lane shows where it will go, it stops tracking CMD_LOCK
##    seconds before it fires, and your EMP breaks it.
##
## Hooks: gain from the bus, step() from dogfight.step, step_cmd() from
## fleet_battle.step, draw() from dogfight.draw, land() and hunt() from
## abilities.gd (shells and drones marked `ult`), rate() / top_mult() /
## surging() for the Ace Surge in abilities.fire_rate, abilities.heat_mult
## and ship.gd, hud() for the visor. Only the charge is saved.

var g
var rng := RandomNumberGenerator.new()

const FULL := 100.0
const GAIN := {"small": 9.0, "light": 11.0, "medium": 14.0, "heavy": 22.0, "capital": 35.0}
const ASSIST_K := 0.35

const DEFS := {
	"lance": {"name": "Spinal Lance", "short": "LANCE", "wind": 2.2, "reach": 2600.0, "col": Color("#8fe8ff"),
		"desc": "A beam that crosses the whole field and breaks everything in its line."},
	"broadside": {"name": "Full Broadside", "short": "BROADSIDE", "wind": 1.4, "reach": 1200.0, "col": Color("#ffc25a"),
		"desc": "Every turret fires three massive volleys to the side with the most hostiles."},
	"swarm": {"name": "Swarm Launch", "short": "SWARM", "wind": 1.0, "reach": 1300.0, "col": Color("#7fe6ff"),
		"desc": "Twelve drones hunt down everything near you for 20 seconds."},
	"surge": {"name": "Ace Surge", "short": "SURGE", "wind": 0.35, "reach": 1500.0, "col": Color("#ff6a3a"),
		"desc": "8 seconds of double fire rate, no weapon heat and free boost."},
}
## Which hull has which; the rest go by class (S and M surge, L and up broadside).
const HULL := {"bastion": "lance", "worldbreaker": "lance", "monarch": "swarm", "dreadminer": "swarm", "tender": "swarm"}

## Share of a full ship (hull and shields) one hit takes, by its size.
const SHARE := {
	"lance": {"small": 2.0, "light": 2.0, "medium": 1.5, "heavy": 0.8, "capital": 0.45},
	"broadside": {"small": 0.7, "light": 0.55, "medium": 0.35, "heavy": 0.14, "capital": 0.07},
	"swarm": {"small": 0.06, "light": 0.05, "medium": 0.03, "heavy": 0.012, "capital": 0.006},
}
const LANCE_LEN := 3600.0
const LANCE_W := 46.0           # half the beam's width
const LANCE_V := 5200.0         # the break runs down the line this fast
const LANCE_T := 1.1
const VOLLEYS := 3
const VOLLEY_GAP := 0.55
const SHELLS := 22              # per volley
const SHELL_V := 1000.0
const SHELL_T := 1.2
const DRONES := 12
const DRONE_T := 20.0
const DRONE_LEASH := 1300.0
const DRONE_K := 1.7            # faster than the Drone Wing
const SURGE_T := 8.0
const SURGE_RATE := 2.0
const SURGE_TOP := 1.3
# the commanders' own
const CMD_FIRST := 22.0         # seconds into the second phase
const CMD_GAP := [65.0, 90.0]
const CMD_WIND := 4.5
const CMD_LOCK := 1.8           # the aim stops tracking this long before it fires
const CMD_TURN := 0.5           # and never turns faster than this (radians a second)
const CMD_REACH := 2400.0
const CMD_AT_YOU := 0.6         # how often the enemy's is meant for you, if you are in reach
const CMD_SHARE := {"small": 0.8, "light": 0.6, "medium": 0.35, "heavy": 0.08, "capital": 0.04}
const CMD_OWN := 0.15           # of a capital or wingman of yours caught in it
const CMD_HULL := 0.4           # of your hull, once through your shields
const AT_YOU := -2               # cmd.at: the mark is you, not a ship id
const CMD_COL := Color("#ff4a3a")

var wind := {}                  # {k, t, max, hull} while yours winds up
var run := {}                   # {kills}: the ultimate now at work
var volley := {}                # {n, t, side}
var pending: Array = []         # lance hits on their way: {id, t}
var beams: Array = []           # {a, b, t, max, col}
var surge_t := 0.0
var firing := false             # a hit of the ultimate is landing now
var full_pulse := 0.0
var cmd := {}                   # flagship id -> {cd, t, aim, at}: t > 0 winding
var clock := 0.0
var stats := {"fired": 0, "kills": 0, "cmd": 0, "cmd_hit": 0, "broken": 0}

func _init(game):
	g = game
	rng.seed = 8181

func connect_bus():
	g.bus.ship_destroyed.connect(_on_destroyed)

func clear():
	wind = {}; run = {}; volley = {}; pending.clear(); beams.clear(); cmd.clear()
	surge_t = 0.0
	full_pulse = 0.0
	firing = false

func def(k: String) -> Dictionary:
	return DEFS.get(k, {})

func kind(hull_id := -1) -> String:
	var h: Dictionary = g.db.hull(int(g.S.hull_id) if hull_id < 0 else hull_id)
	return str(HULL.get(str(h.get("key", "")), "surge" if str(h.get("cls", "S")) in ["S", "M"] else "broadside"))

# ---------------------------------------------------------------- charge

func charge() -> float:
	return clampf(float(g.abilities.st().get("charge", 0.0)), 0.0, FULL)

func ready() -> bool:
	return charge() >= FULL

func add(v: float):
	var was := charge()
	g.abilities.st().charge = minf(FULL, was + v)
	if was < FULL and ready():
		full_pulse = 1.0
		_sfx("ult_ready", g.S.player, -3.0)
		var text: String = "War charge full: %s for %s" % [g.controls.prompt("ult"), str(def(kind()).name)]
		var c: Dictionary = g.battle.my_capital()
		if not c.is_empty():
			text += ", or land aboard the %s for its %s" % [g.flagship.parked_name(), str(def(kind(int(g.flagship.parked().hull))).name)]
		g.notify(text, Color("#ffd24a"))

func gain_of(cls: String) -> float:
	return float(GAIN.get(str(g.combat.SIZE.get(cls, "small")), 9.0))

func _on_destroyed(info: Dictionary):
	if str(info.get("who", "")) == "player":
		stop()
	elif str(info.get("by", "")) == "you":
		if firing or surging():
			_count(info)
		else:
			add(gain_of(str(info.get("cls", ""))))
	elif info.get("assist", false) and not info.get("ulted", false):
		add(gain_of(str(info.get("cls", ""))) * ASSIST_K)

## A kill of the ultimate's: it calls out the running total.
func _count(_info: Dictionary):
	stats.kills = int(stats.kills) + 1
	run.kills = int(run.get("kills", 0)) + 1

## Your ship is gone, or changed: what hung on it stops (drones fly on).
func stop():
	wind = {}
	volley = {}
	surge_t = 0.0

# ------------------------------------------------------------------- use

## Why it can't be used now ("" when it can).
func blocked() -> String:
	if not ready():
		return "War charge %d%%" % int(charge())
	var why: String = g.abilities.busy_why()
	if why != "":
		return why
	if not wind.is_empty() or not volley.is_empty() or surging():
		return "Already firing"
	if g.abilities.foes(float(def(kind()).reach)).is_empty():
		return "Nobody in reach"
	return ""

func use() -> bool:
	var why := blocked()
	if why != "":
		g.abilities._deny(why)
		return false
	var k := kind()
	var d := def(k)
	g.abilities.uncloak()
	wind = {"k": k, "t": float(d.wind), "max": float(d.wind), "hull": int(g.S.hull_id)}
	run = {"kills": 0}
	_sfx("ult_charge" if k != "surge" else "ab_charge", g.S.player, 0.0)
	if not g.smoke:
		g.abilities.callout = {"txt": str(d.name).to_upper(), "t": 1.4, "col": d.col}
	return true

func _fire(k: String):
	g.abilities.st().charge = 0.0
	stats.fired = int(stats.fired) + 1
	match k:
		"lance": _lance()
		"broadside": _broadside()
		"swarm": _swarm()
		"surge": _surge()

## An ultimate's hit on ship s: `share` of a full ship like it.
func hit(s: Dictionary, share: float, at: Vector2, col: Color, big := false) -> bool:
	var ab = g.abilities
	var dmg: float = (g.combat.hp_cap(s) + g.combat.sh_cap(s)) * share
	var slow: float = ab.slow_t
	var aim: String = g.pilot.aim_sub
	g.pilot.aim_sub = ""            # it breaks ships, not parts of them
	s.ulted = true
	firing = true
	var dead: bool = ab._hit(s, dmg, at, col, "laser", big)
	firing = false
	g.pilot.aim_sub = aim
	if not big:
		ab.slow_t = slow            # only the big blows slow time, not twenty small ones
	if dead and int(run.get("kills", 0)) >= 4:
		ab.callout = {"txt": "WIPEOUT  x%d" % int(run.kills), "t": 1.6, "col": Color("#ff5a3a")}
	return dead

func share(k: String, s: Dictionary) -> float:
	return float(SHARE[k].get(g.dogfight.size_of(s), 0.1))

# ------------------------------------------------------------- the four

func _lance():
	var ab = g.abilities
	var me: Vector2 = g.S.player
	var dir := Vector2.from_angle(float(g.S.facing))
	var a: Vector2 = me + dir * ab._me_r() * 0.9
	var b := me + dir * LANCE_LEN
	var col: Color = def("lance").col
	_beam(a, b, col, LANCE_T)
	for s in ab.foes(LANCE_LEN):
		if lane_hits(s.p, a, b, ab._r(s)):
			pending.append({"id": int(s.id), "t": a.distance_to(s.p) / LANCE_V})
	_muzzle(a, dir, col)
	g.S.velocity = (g.S.velocity as Vector2) - dir * 160.0     # the whole ship is thrown back
	_sfx("ult_lance", me, 2.0)
	_big(col, 0.6, 16.0, 0.75)

func lane_hits(p: Vector2, a: Vector2, b: Vector2, r: float) -> bool:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < LANCE_W + r

func _step_lance(dt: float):
	var ab = g.abilities
	var col: Color = def("lance").col
	for e in pending.duplicate():
		e.t = float(e.t) - dt
		if float(e.t) > 0.0:
			continue
		pending.erase(e)
		var s: Dictionary = g.combat.find(g.world(), int(e.id))
		if s.is_empty() or not g.pilot.targetable(s):
			continue
		ab._burst(s.p, ab._r(s) * 2.2, 0.35, col)
		ab._ring(s.p, 10.0, ab._r(s) * 4.0, 0.45, Color.WHITE, 5.0, 16.0)
		ab._shards(s.p, Color("#b8c4d4"), 6, 280.0)
		ab.stun_ship(s, 1.6, 160.0)
		if not g.smoke:
			g.shake(4.0)
		hit(s, share("lance", s), s.p, col, true)

func _broadside():
	var me: Vector2 = g.S.player
	var side := Vector2.from_angle(float(g.S.facing) + PI * 0.5)
	var n := 0
	for s in g.abilities.foes(float(def("broadside").reach)):
		n += 1 if side.dot(s.p - me) >= 0.0 else -1
	volley = {"n": VOLLEYS, "t": 0.0, "side": 1.0 if n >= 0 else -1.0}

func _step_volley(dt: float):
	if volley.is_empty():
		return
	volley.t = float(volley.t) - dt
	if float(volley.t) > 0.0:
		return
	var ab = g.abilities
	var me: Vector2 = g.S.player
	var face := float(g.S.facing)
	var nose := Vector2.from_angle(face)
	var side := Vector2.from_angle(face + PI * 0.5) * float(volley.side)
	var half: float = ab._me_r() * 0.9
	for i in range(SHELLS):
		var f := lerpf(-1.0, 1.0, float(i) / float(SHELLS - 1))
		var from: Vector2 = me + nose * f * half + side * half * 0.35
		# a fan, so the volley sweeps the flank instead of one strip of it
		var d := side.rotated(f * 0.38 * float(volley.side) * -1.0 + rng.randf_range(-0.05, 0.05))
		ab._shot("shell", from, d * SHELL_V + (g.S.velocity as Vector2), SHELL_T, {"wait": absf(f) * 0.1 + rng.randf() * 0.03, "ult": true})
	var col: Color = def("broadside").col
	ab._ring(me + side * half * 0.4, 20.0, half * 2.6, 0.4, col, 8.0, 24.0)
	ab._burst(me + side * half * 0.5, half * 1.2, 0.3, col)
	g.S.velocity = (g.S.velocity as Vector2) - side * 90.0
	_sfx("ab_broadside", me, 2.0)
	_big(col, 0.28, 11.0, 0.3 if int(volley.n) == VOLLEYS else 0.0)
	volley.n = int(volley.n) - 1
	volley.t = VOLLEY_GAP
	if int(volley.n) <= 0:
		volley = {}

## From abilities._land: one of the broadside's shells hit s.
func land(s: Dictionary, at: Vector2):
	var ab = g.abilities
	var col: Color = def("broadside").col
	ab._burst(at, 22.0, 0.22, col)
	ab._sparks(at, col, 5)
	if not g.smoke:
		g.fx_explosion(at, 14.0, -1)
	hit(s, share("broadside", s), at, col)

func _swarm():
	var ab = g.abilities
	var me: Vector2 = g.S.player
	var r: float = ab._me_r()
	for i in range(DRONES):
		var a := float(g.S.facing) + TAU * (i + 0.5) / DRONES
		ab._shot("wing", me + Vector2.from_angle(a) * r * 0.5, Vector2.from_angle(a) * 300.0 + (g.S.velocity as Vector2), DRONE_T,
			{"wait": i * 0.06, "slot": i, "n": DRONES, "gun": rng.randf_range(0.2, 0.6), "ult": true})
	var col: Color = def("swarm").col
	ab._dome(me, 20.0, r * 3.0, 0.5, col)
	ab._ring(me, 20.0, r * 4.0, 0.5, col, 8.0, 26.0)
	_sfx("ab_wing", me, 2.0)
	_sfx("ab_nova", me, -8.0)
	_big(col, 0.3, 8.0, 0.4)

## From abilities._step_wing: the ship an ultimate's drone goes after. They
## spread out over what is near, so twelve of them never chase one fighter.
func hunt(e: Dictionary) -> Dictionary:
	var fs: Array = g.abilities.foes(DRONE_LEASH)
	if fs.is_empty():
		return {}
	var me: Vector2 = g.S.player
	fs.sort_custom(func(a, b): return a.p.distance_squared_to(me) < b.p.distance_squared_to(me))
	return fs[int(e.slot) / 2 % fs.size()]

func _surge():
	surge_t = SURGE_T
	var ab = g.abilities
	var col: Color = def("surge").col
	ab._ring(g.S.player, 16.0, 150.0, 0.45, col, 7.0, 22.0)
	ab._burst(g.S.player, 60.0, 0.35, col)
	_sfx("ab_overdrive", g.S.player, 1.0)
	_big(col, 0.22, 5.0, 0.35)

func surging() -> bool:
	return surge_t > 0.0

func rate() -> float:
	return SURGE_RATE if surging() else 1.0

func top_mult() -> float:
	return SURGE_TOP if surging() else 1.0

# ------------------------------------------------------------------ step

func step(_wi: int, dt: float):
	clock += dt
	full_pulse = maxf(0.0, full_pulse - dt * 0.7)
	surge_t = maxf(0.0, surge_t - dt)
	for e in beams.duplicate():
		e.t = float(e.t) - dt
		if float(e.t) <= 0.0:
			beams.erase(e)
	if not wind.is_empty():
		if int(wind.hull) != int(g.S.hull_id):
			wind = {}
		else:
			wind.t = float(wind.t) - dt
			_wind_fx()
			if float(wind.t) <= 0.0:
				var k: String = wind.k
				wind = {}
				_fire(k)
	_step_lance(dt)
	_step_volley(dt)
	if surging():
		var ab = g.abilities
		ab.ghost_cd -= dt
		if ab.ghost_cd <= 0.0:
			ab.ghost_cd = 0.05
			ab.ghosts.append({"p": g.S.player, "a": float(g.S.facing), "t": 0.3, "col": def("surge").col})

## Light drawn in from far out while it winds up.
func _wind_fx():
	if g.smoke:
		return
	var col: Color = def(str(wind.k)).col
	var r: float = g.abilities._me_r()
	var f := 1.0 - float(wind.t) / float(wind.max)
	g.shake(2.5 * f * f)
	for i in range(2):
		var a := rng.randf() * TAU
		var d := rng.randf_range(r * 1.6, r * 3.0)
		g.part(g.S.player + Vector2.from_angle(a) * d, -Vector2.from_angle(a) * d * 2.6, 0.36, col.lightened(0.3), 2.4, 1)

# -------------------------------------------------- the commanders' lances

## Every frame of a live battle (fleet_battle.step).
func step_cmd(e: Dictionary, dt: float):
	if int(e.bt.ph) < 1 or str(e.bt.over) != "":
		cmd.clear()
		return
	var alive := {}
	for c in g.battle.ships(e):
		if not c.get("cmdr", false) or c.has("rout"):
			continue
		var id := int(c.id)
		alive[id] = true
		if not cmd.has(id):
			cmd[id] = {"cd": CMD_FIRST + (12.0 if str(c.ev_side) == str(e.ally) else 0.0) + rng.randf_range(0.0, 8.0), "t": 0.0, "aim": float(c.a), "at": -1}
		var m: Dictionary = cmd[id]
		if g.abilities.stunned(c):
			continue
		if float(m.t) <= 0.0:
			m.cd = float(m.cd) - dt
			if float(m.cd) <= 0.0:
				_cmd_start(e, c, m)
			continue
		m.t = float(m.t) - dt
		if float(m.t) > CMD_LOCK:
			var to := _cmd_mark(m)
			if to != Vector2.INF:
				m.aim = float(m.aim) + clampf(wrapf((to - (c.p as Vector2)).angle() - float(m.aim), -PI, PI), -CMD_TURN * dt, CMD_TURN * dt)
		c.a = float(m.aim)
		if float(m.t) <= 0.0:
			_cmd_fire(c, m)
	for id in cmd.keys():
		if not alive.has(id):
			cmd.erase(id)

## A flagship holds still while it winds up (fleet_battle.ai).
func cmd_winding(s: Dictionary) -> bool:
	return cmd.has(int(s.get("id", -1))) and float(cmd[int(s.id)].t) > 0.0

func _cmd_mark(m: Dictionary) -> Vector2:
	if int(m.at) == AT_YOU:
		return g.S.player
	var t: Dictionary = g.combat.find(g.world(), int(m.at))
	return t.p if not t.is_empty() else Vector2.INF

func _cmd_start(e: Dictionary, c: Dictionary, m: Dictionary):
	var b = g.battle
	m.cd = rng.randf_range(CMD_GAP[0], CMD_GAP[1])
	m.at = -1
	var foe: bool = e.joined and str(c.ev_side) == str(e.foe)
	var hide: bool = g.combat.flag_down() or b.pod_on() or b.in_safe(e) or b.running() or g.abilities.cloaked() or (g.get("aboard") != null and g.aboard.active())
	if foe and not hide and (c.p as Vector2).distance_to(g.S.player) < CMD_REACH * 0.8 and rng.randf() < CMD_AT_YOU:
		m.at = AT_YOU
	else:
		# whichever of a few ships has the most others in line with it
		var ts: Array = b.ships(e, b.other(e, str(c.ev_side))).filter(func(s): return not s.has("inb") and (s.p as Vector2).distance_to(c.p) < CMD_REACH)
		var best := 0
		for i in range(mini(8, ts.size())):
			var t: Dictionary = ts[rng.randi() % ts.size()]
			var end: Vector2 = c.p + ((t.p as Vector2) - c.p).normalized() * CMD_REACH
			var n := ts.filter(func(s): return lane_hits(s.p, c.p, end, 14.0)).size()
			if n > best:
				best = n
				m.at = int(t.id)
	var to := _cmd_mark(m)
	if int(m.at) == -1 or to == Vector2.INF:
		m.cd = 6.0
		return
	m.t = CMD_WIND
	m.aim = (to - (c.p as Vector2)).angle()
	stats.cmd = int(stats.cmd) + 1
	_sfx("ult_charge", c.p, -4.0)
	if int(m.at) == AT_YOU:
		g.combat.alert("%s is charging a Spinal Lance at you: get out of the red lane" % b.commander(str(c.ev_side)), CMD_COL)

func _cmd_fire(c: Dictionary, m: Dictionary):
	var ab = g.abilities
	m.t = 0.0
	var dir := Vector2.from_angle(float(m.aim))
	var a: Vector2 = c.p + dir * ab._r(c)
	var b: Vector2 = c.p + dir * CMD_REACH
	var mine: bool = cur_ally(c)
	var col: Color = Color("#7fe0a8") if mine else CMD_COL
	_beam(a, b, col, LANCE_T)
	_muzzle(a, dir, col)
	_sfx("ult_lance", c.p, -3.0)
	if not g.smoke:
		g.shake(6.0)
	var wi := int(g.S.current)
	for s in (g.world().get("warships", []) as Array).duplicate():
		if s == c or s.get("disabled", false) or not g.combat._foes(c, s) or not lane_hits(s.p, a, b, ab._r(s)):
			continue
		var sh := float(CMD_SHARE.get(g.dogfight.size_of(s), 0.1)) if s.has("row") else CMD_OWN
		ab._burst(s.p, ab._r(s) * 2.0, 0.3, col)
		if s.has("goal"):
			sh *= g.bgoals.LANCE_K
		if g.combat.hit(wi, s, (g.combat.hp_cap(s) + g.combat.sh_cap(s)) * sh * g.bgoals.guard(s, false)):
			g.combat.destroy(wi, s)
	if not mine and g.battle.live(g.battle.cur) and g.battle.cur.joined and not g.combat.flag_down() and lane_hits(g.S.player, a, b, minf(24.0, ab._me_r() * 0.5)):
		stats.cmd_hit = int(stats.cmd_hit) + 1
		if not g.smoke:
			g.flash(col, 0.4)
			g.shake(12.0)
		g.combat.hit_player((g.combat.flag_max() * CMD_HULL + g.pilot.shield_max()) / maxf(0.1, g.battle.hit_k()), str(c.fac), c.p)

func cur_ally(c: Dictionary) -> bool:
	var e: Dictionary = g.battle.cur
	return not e.is_empty() and e.joined and str(c.get("ev_side", "")) == str(e.ally)

## Your EMP at p (foe_abilities.emp_hit): it breaks a commander's wind-up.
func emp_hit(p: Vector2, r: float):
	for id in cmd:
		var s: Dictionary = g.combat.find(g.world(), int(id))
		if s.is_empty() or float(cmd[id].t) <= 0.0 or cur_ally(s) or (s.p as Vector2).distance_to(p) > r + g.abilities._r(s):
			continue
		cmd[id].t = 0.0
		stats.broken = int(stats.broken) + 1
		if not g.smoke:
			g.float_text(s.p + Vector2(0, -44), "LANCE BROKEN", Color("#d8c0ff"))

## Is p in a lane an enemy flagship is about to fire down? The way out, or ZERO.
func dodge(p: Vector2) -> Vector2:
	for id in cmd:
		var m: Dictionary = cmd[id]
		var s: Dictionary = g.combat.find(g.world(), int(id))
		if s.is_empty() or float(m.t) <= 0.0 or cur_ally(s):
			continue
		var dir := Vector2.from_angle(float(m.aim))
		var off := dir.orthogonal().dot(p - (s.p as Vector2))
		if dir.dot(p - (s.p as Vector2)) > 0.0 and absf(off) < LANCE_W + 60.0:
			return dir.orthogonal() * (1.0 if off >= 0.0 else -1.0)
	return Vector2.ZERO

# --------------------------------------------------------------- effects

func _big(col: Color, flash: float, shake: float, slow: float):
	if g.smoke:
		return
	g.flash(col, flash)
	g.shake(shake)
	g.abilities._hitstop(0.1)
	g.abilities.slow_t = maxf(g.abilities.slow_t, slow)

func _beam(a: Vector2, b: Vector2, col: Color, life: float):
	beams.append({"a": a, "b": b, "t": life, "max": life, "col": col})

func _muzzle(p: Vector2, dir: Vector2, col: Color):
	var ab = g.abilities
	ab._burst(p, 150.0, 0.5, col)
	ab._burst(p, 70.0, 0.3, Color.WHITE)
	ab._ring(p, 20.0, 260.0, 0.5, Color.WHITE, 10.0, 40.0)
	ab._ring(p, 20.0, 380.0, 0.8, col, 5.0)
	# shock rings strung down the beam
	for i in range(1, 6):
		ab._ring(p + dir * i * 260.0, 10.0, 90.0 - i * 8.0, 0.4 + i * 0.08, col, 4.0)

func _sfx(n: String, p: Vector2, db: float):
	g.abilities._sfx(n, p, db)

# --------------------------------------------------------------- drawing

## After abilities.draw in the same frame (its _pj and camera are set).
func draw(ci: CanvasItem, w: Dictionary, lw: float):
	var ab = g.abilities
	var me: Vector2 = g.S.player
	var zk := maxf(0.25, float(g.zoom))
	if not wind.is_empty():
		var k: String = wind.k
		var col: Color = def(k).col
		var f := 1.0 - float(wind.t) / float(wind.max)
		var r: float = ab._me_r()
		var nose := Vector2.from_angle(float(g.S.facing))
		if k == "lance":
			_lane(ci, me + nose * r * 0.9, me + nose * LANCE_LEN, col, f, false)
		for i in range(4):
			var rr := r * (3.2 - 2.0 * f) * (1.0 - i * 0.14)
			ci.draw_arc(ab._pj(me, Vector3(0, 0, 4.0 + i * 9.0)), rr, clock * (2.0 + i), clock * (2.0 + i) + TAU * 0.8, 48, Color(col, (0.25 + 0.6 * f) * (1.0 - i * 0.18)), lw * 2.4)
		var c := me + nose * r * (0.9 if k == "lance" else 0.0)
		ci.draw_circle(c, r * (0.5 + 0.8 * f), Color(col, 0.1 + 0.15 * f))
		ab._ball(ci, c, 10.0, r * (0.1 + 0.28 * f), col.lightened(0.3), 0.5 + 0.5 * f, lw)
	if surging():
		var col: Color = def("surge").col
		var k := minf(1.0, surge_t / 0.6)
		var r: float = ab._me_r()
		ci.draw_circle(me, r * 1.3, Color(col, 0.1 * k))
		for i in range(3):
			var a := clock * 7.0 + TAU * i / 3.0
			ci.draw_arc(ab._pj(me, Vector3(0, 0, 6.0)), r * 1.2, a, a + 1.2, 16, Color(col.lightened(0.3), 0.8 * k), lw * 2.4)
	for id in cmd:
		var m: Dictionary = cmd[id]
		var s: Dictionary = g.combat.find(w, int(id))
		if s.is_empty() or float(m.t) <= 0.0:
			continue
		var mine := cur_ally(s)
		var col: Color = Color("#7fe0a8") if mine else CMD_COL
		var f := 1.0 - float(m.t) / CMD_WIND
		var dir := Vector2.from_angle(float(m.aim))
		var r: float = ab._r(s)
		_lane(ci, (s.p as Vector2) + dir * r, (s.p as Vector2) + dir * CMD_REACH, col, f * (0.4 if mine else 1.0), float(m.t) <= CMD_LOCK and not mine)
		ab._ball(ci, (s.p as Vector2) + dir * r, 10.0, 8.0 + 22.0 * f, col.lightened(0.2), 0.6 + 0.4 * f, lw)
		for i in range(3):
			ci.draw_arc(ab._pj(s.p, Vector3(0, 0, 4.0 + i * 8.0)), r * (3.2 - 1.8 * f) * (1.0 - i * 0.15), 0.0, TAU, 40, Color(col, 0.3 + 0.5 * f), lw * 2.0)
		if not mine and ab.font != null:
			var fs := int(13.0 / zk)
			var p: Vector2 = (s.p as Vector2) + Vector2(-120.0 / zk, r * 1.3 + 30.0 / zk)
			var txt := "⚠ SPINAL LANCE  %.1f" % float(m.t)
			ci.draw_string_outline(ab.font, p, txt, HORIZONTAL_ALIGNMENT_CENTER, 240.0 / zk, fs, int(4.0 / zk), Color(0, 0, 0, 0.8))
			ci.draw_string(ab.font, p, txt, HORIZONTAL_ALIGNMENT_CENTER, 240.0 / zk, fs, Color("#ff8a6a"))
	g.bgoals.draw_fx(ci, lw)
	for e in beams:
		_draw_beam(ci, e)

## Where a lance will go: a lane as wide as the beam, brighter as it nears.
func _lane(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, f: float, locked: bool):
	var n := (b - a).normalized().orthogonal() * LANCE_W
	var al := 0.05 + 0.12 * f
	if locked:
		al = 0.16 + 0.12 * sin(clock * 26.0)
	ci.draw_colored_polygon(PackedVector2Array([a + n, b + n, b - n, a - n]), Color(col, al))
	var lw := 1.5 / maxf(0.25, float(g.zoom))
	for sg in [1.0, -1.0]:
		ci.draw_line(a + n * sg, b + n * sg, Color(col, 0.35 + 0.5 * f), lw * 1.4)
	# chevrons running down the lane
	var dir := (b - a).normalized()
	var ln := a.distance_to(b)
	for i in range(12):
		var c := a + dir * fposmod(i * ln / 12.0 + clock * 420.0, ln)
		ci.draw_polyline(PackedVector2Array([c - dir * 24.0 + n * 0.6, c, c - dir * 24.0 - n * 0.6]), Color(col, 0.2 + 0.4 * f), lw * 1.6)

func _draw_beam(ci: CanvasItem, e: Dictionary):
	var ab = g.abilities
	var k := float(e.t) / float(e.max)
	var col: Color = e.col
	# full width at once, a flicker while it burns, then it thins out
	var wd := LANCE_W * minf(1.0, k * 2.2) * (0.92 + 0.08 * sin(clock * 70.0))
	var up := Vector3(0, 0, 10.0)
	var a: Vector2 = ab._pj(e.a, up)
	var b: Vector2 = ab._pj(e.b, up)
	ci.draw_line(e.a, e.b, Color(col, 0.10 * k), wd * 4.5)
	ci.draw_line(a, b, Color(col, 0.22 * minf(1.0, k * 2.0)), wd * 2.8)
	ci.draw_line(a, b, Color(col, 0.6 * minf(1.0, k * 2.0)), wd * 1.7)
	ci.draw_line(a, b, Color(col.lightened(0.75), minf(1.0, k * 2.5)), wd * 0.85)
	# two strands of light wound round it
	var dir := (b - a).normalized()
	var n := dir.orthogonal()
	var ln := a.distance_to(b)
	for sg in [1.0, -1.0]:
		var pts := PackedVector2Array()
		for i in range(97):
			var d := ln * i / 96.0
			pts.append(a + dir * d + n * sin(d * 0.022 - clock * 34.0) * wd * 1.25 * sg)
		ci.draw_polyline(pts, Color(col.lightened(0.5), 0.75 * k), maxf(2.0, wd * 0.12))
	ci.draw_circle(a, wd * 1.5, Color(col.lightened(0.6), 0.6 * k))

## The charge bar under the ability tiles (visor.gd).
func hud() -> Dictionary:
	var k := kind()
	var d := def(k)
	return {"frac": charge() / FULL, "full": ready(), "name": str(d.name).to_upper(), "key": g.controls.label("ult"), "col": d.col, "pulse": full_pulse,
		"on": not wind.is_empty() or surging(), "left": surge_t / SURGE_T if surging() else 0.0}
