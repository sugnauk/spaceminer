extends RefCounted
## The Wreckers' specialists on foot: a pirate crew who break ships up for a
## living and fight with the tools. One per on-foot scene (derelict.gd, and
## surface.gd through it) as scene.wreckers. Where a contract's foe is
## "wrecker" (ground.gd FOES) most are gunmen drawn by foe_look.gd and the
## rest are these.
##  * harpooner: fires a barbed iron. It drags you out of cover towards it:
##               roll, or put two rounds into the line, to get loose.
##  * sapper:    never mind you, it runs at the cover you are behind and sets
##               a charge there. Shoot the pack on its back and that goes off.
##  * burner:    a short jet that fills a doorway and stays on the floor. The
##               tanks on its back burst.
##  * mortar:    kneels a long way off and drops shells on your cover; a ring
##               shows where. Get close and it has to pack up first.
##  * bike:      open ground only. Circles you, then comes in with both guns.
##               Hit an engine from behind and it spins out.
##
## Every move is a row in MOVES: the frames it is drawn with (models:
## art/voxel/pipeline/foe_wreckers.py) and the moments it lands.
##
##   kind(e)         which of them an enemy is ("" for anyone else)
##   act(e, ...)     its turn (derelict.gd step_enemy); true when done
##   step(dt)        irons, lines, charges, shells and fires
##   hurt(e, ...)    damage it takes; lost(e) it went down
##   draw(v, e, z, tn), draw_bits(v), draw_fx(ci)
## Its own dice, one roll per enemy from the site's seed.

const Energy := preload("res://src/art/energy.gd")
const Blasts := preload("res://src/art/blasts.gd")

const FOE := "wrecker"
## hp, dmg and speed replace the crew's (ground.gd FOES).
const KINDS := {
	"harpooner": {"name": "Harpooner", "hp": 62.0, "dmg": 11.0, "speed": 52.0},
	"sapper": {"name": "Sapper", "hp": 44.0, "dmg": 26.0, "speed": 96.0},
	"burner": {"name": "Burner", "hp": 84.0, "dmg": 3.6, "speed": 58.0},
	"mortar": {"name": "Mortar man", "hp": 52.0, "dmg": 20.0, "speed": 52.0},
	"bike": {"name": "Raider bike", "hp": 105.0, "dmg": 5.5, "speed": 165.0},
}
## Share of the plain crew each kind takes, by tier. Bikes only on open ground.
const MIX := [{}, {"harpooner": 0.12, "sapper": 0.1}, {"harpooner": 0.13, "sapper": 0.12, "burner": 0.09, "bike": 0.09},
	{"harpooner": 0.13, "sapper": 0.12, "burner": 0.1, "mortar": 0.09, "bike": 0.1}, {"harpooner": 0.14, "sapper": 0.13, "burner": 0.11, "mortar": 0.1, "bike": 0.1},
	{"harpooner": 0.14, "sapper": 0.14, "burner": 0.12, "mortar": 0.1, "bike": 0.11}]
const MOST := {"mortar": 1, "burner": 1, "harpooner": 2, "sapper": 2}       # to a room
const BIKES := 2                 # to a site

## move -> [[frame, seconds], ...] and "at": when each blow lands
const MOVES := {
	"stab": {"f": [["_b0", 0.36], ["_b1", 0.24]], "at": [0.36]},
	"brace": {"f": [["_c", 0.75]], "at": []},
	"cast": {"f": [["_a", 0.7]], "at": [0.0]},
	"haul": {"f": [["_a", 2.6]], "at": []},
	"load": {"f": [["_r", 0.9]], "at": []},
	"plant": {"f": [["_p", 0.7]], "at": [0.6]},
	"light": {"f": [["_c", 0.55]], "at": []},
	"jet": {"f": [["_a", 1.5]], "at": [0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.05, 1.2, 1.35]},
	"kneel": {"f": [["_k", 0.6]], "at": []},
	"shell": {"f": [["_c", 0.55], ["_a", 0.25]], "at": [0.55]},
	"wait": {"f": [["_k", 1.5]], "at": []},
	"pack": {"f": [["_k", 0.8]], "at": []},
	"spin": {"f": [["_s0", 0.12], ["_s1", 0.12], ["_s2", 0.12], ["_s3", 0.12], ["_s0", 0.12], ["_s1", 0.12], ["_s2", 0.12], ["_s3", 0.12]], "at": []},
}
const STEP_L := {"sapper": 12.0}     # how far one frame of its walk goes
const STAB_R := 34.0
const IRON_R := [60.0, 270.0]
const IRON_V := 430.0
const IRON_CD := 3.2
const PULL := 66.0
const LINE_HP := 2               # rounds the line takes
const PLANT_R := 24.0
const FUSE := 1.7
const CHARGE_R := 58.0
const CHARGES := 3
const JET_R := 92.0
const JET_ARC := 0.36
const FIRE_T := 4.5
const FIRE_R := 20.0
const FIRE_DPS := 9.0
const MAX_FIRES := 12
const LOB_R := [120.0, 430.0]
const RUSH_R := 84.0             # this close, a mortar man packs up
const SHELL_T := 1.35
const SHELL_R := 46.0
const LOSE_T := 4.0              # how long it shells where it last saw you
const ORBIT := 135.0
const BIKE_TURN := 2.9
const PASS_T := 4.5
const PASS_R := 190.0            # how far out it goes before it comes in
const BACK := 1.75               # from this far round, a shot finds what is on its back
const TANK := {"sapper": 0.22, "burner": 0.36, "bike": 0.36}      # and this share of its health sets that off
const POP := {"sapper": [60.0, 70.0], "burner": [58.0, 60.0], "bike": [46.0, 50.0]}        # reach and damage
const FIRE := Color(1.0, 0.55, 0.2)
const LINE_COL := Color(0, 0, 0, 1)

var s                            # the scene
var rng := RandomNumberGenerator.new()
var irons: Array = []            # {p, v, e, life}
var charges: Array = []          # {p, t, dmg}
var shells: Array = []           # {p0, p1, t, dmg}
var fires: Array = []            # {p, t, a, tick}
var told := false                # you were told how to get off the line

func _init(scene):
	s = scene

# ----------------------------------------------------------------- who is who

func kind(e: Dictionary) -> String:
	if not e.has("wr"):
		_pick(e)
	return e.wr

func _open_ground() -> bool:
	return s.has_method("driving")

func _pick(e: Dictionary):
	e.wr = ""
	if str(s.mission.get("foe", "")) != FOE or e.boss or e.has("model") or e.has("outfit") or e.has("street") or e.get("vip", false) or e.get("rival", false) or str(e.role) != "":
		return
	rng.seed = hash([int(s.mission.get("seed", 1)), int(e.n), 0x33ec])
	var r := rng.randf()
	var mix: Dictionary = MIX[clampi(s.tier_n(), 0, 5)]
	for k in mix:
		if r < float(mix[k]):
			if _room_for(e, k):
				become(e, k)
			return
		r -= float(mix[k])

func _room_for(e: Dictionary, k: String) -> bool:
	var got: Array = s.enemies.filter(func(o): return str(o.get("wr", "")) == k and not o.dead)
	if k == "bike":
		return _open_ground() and got.size() < BIKES
	return got.filter(func(o): return int(o.room) == int(e.room)).size() < int(MOST[k])

## Turn a freshly spawned enemy into one of them. Whatever the scene did to
## its health or damage carries over.
func become(e: Dictionary, k: String):
	var d: Dictionary = KINDS[k]
	var was: Dictionary = s.ROLES.get(str(e.role), {})
	e.wr = k
	var hp: float = float(d.hp) / (float(s.foe.hp) * float(was.get("hp", 1.0)))
	e.hp = float(e.hp) * hp
	e.max_hp = float(e.max_hp) * hp
	e.dmg = float(e.dmg) * float(d.dmg) / (float(s.foe.dmg) * float(was.get("dmg", 1.0)))
	e.speed = float(e.speed) * float(d.speed) / (float(s.foe.speed) * float(was.get("speed", 1.0)))
	e.next = rng.randf_range(0.3, 1.4)
	e.role = ""
	e.tank = 0.0
	if k == "sapper":
		e.left = CHARGES
	if k == "bike":
		e.way = 1.0 if rng.randf() < 0.5 else -1.0

func title(e: Dictionary) -> String:
	return str(KINDS[e.wr].name) if str(e.get("wr", "")) != "" else ""

# -------------------------------------------------------------------- a turn

func _go(e: Dictionary, mv: String):
	e.wmv = mv
	e.mt = 0.0
	e.hits = 0

func _stop(e: Dictionary):
	e.erase("wmv")

static func length(mv: String) -> float:
	return (MOVES[mv].f as Array).reduce(func(a, f): return a + float(f[1]), 0.0)

func _able(e: Dictionary) -> bool:
	return not e.dead and float(e.get("stagger", 0.0)) <= 0.0 and float(e.get("shocked", 0.0)) <= 0.0

## Is this target you, and not a friend of yours or someone else?
static func _you(tg: Dictionary) -> bool:
	return not tg.is_empty() and tg.ally == null and not tg.get("vip", false) and not tg.has("foe") and not tg.has("beast")

func act(e: Dictionary, tg: Dictionary, sp: float, dt: float) -> bool:
	var k := kind(e)
	if k == "":
		return false
	e.next = float(e.next) - dt
	var see := not tg.is_empty()
	var tp: Vector2 = tg.p if see else s.quarry(e)
	var d: Vector2 = tp - e.p
	var l := d.length()
	if see:
		e.seen_p = tp
		e.seen_t = s.t
	if e.has("wmv"):
		_move(e, tg, d, dt)
		return true
	match k:
		"harpooner":
			if see and l < STAB_R and float(e.next) <= 0.6:
				_go(e, "stab")
			elif see and l > float(IRON_R[0]) and l < float(IRON_R[1]) and float(e.next) <= 0.0:
				_go(e, "brace")
				_sound("clamp", e.p)
			elif see and l < 190.0 and l > STAB_R:
				e.face = s.turn(float(e.face), d.angle(), dt)
			else:
				s.chase(e, tp, sp, dt, see)
		"sapper":
			_sapper(e, see, tp, d, sp, dt)
		"burner":
			if see and l < JET_R * 0.85 and float(e.next) <= 0.0:
				_go(e, "light")
				_sound("gun_weld", e.p)
			elif see and l < 26.0:
				_go(e, "stab")
			else:
				s.chase(e, tp, sp, dt, see)
		"mortar":
			if see and l < STAB_R:
				_go(e, "stab")
			elif see and l > float(LOB_R[0]) and l < float(LOB_R[1]) and float(e.next) <= 0.0:
				_go(e, "kneel")
				_sound("clamp", e.p)
			elif see and l < float(LOB_R[0]) + 30.0:
				var away: Vector2 = s.clear_spot(e.p - d.normalized() * 90.0)
				if s.los(e.p, away):
					s.walk_to(e, away, sp, dt)
				else:
					s.chase(e, tp, sp, dt, see)
			elif not see or l > float(LOB_R[1]):
				s.chase(e, tp, sp, dt, see)
			else:
				e.face = s.turn(float(e.face), d.angle(), dt)
		"bike":
			_ride(e, see, tp, sp, dt)
	return true

## What it wants to bring down: the cover you are at, or else your feet.
func _mark(tp: Vector2) -> Vector2:
	var best := tp
	var bd := 62.0
	for c in s.covers:
		var q: Vector2 = tp.clamp(c.position, c.end)
		if q.distance_to(tp) < bd:
			bd = q.distance_to(tp)
			best = q
	return best

func _sapper(e: Dictionary, see: bool, tp: Vector2, d: Vector2, sp: float, dt: float):
	if int(e.left) <= 0:             # out of charges: a wrecking bar will do
		if see and d.length() < STAB_R and float(e.next) <= 0.0:
			_go(e, "stab")
		else:
			s.chase(e, tp, sp, dt, see)
		return
	if float(e.next) > 0.0:          # clear of its own work until the next one
		if see and d.length() < 150.0:
			var away: Vector2 = s.clear_spot(e.p - d.normalized() * 90.0)
			if s.los(e.p, away):
				s.walk_to(e, away, sp, dt)
		return
	var to := _mark(tp)
	if see and (e.p.distance_to(to) < PLANT_R or d.length() < PLANT_R + 10.0):
		_go(e, "plant")
		e.face = (to - e.p).angle()
	else:
		s.chase(e, tp if to == tp else to + (e.p - to).normalized() * 14.0, sp, dt, see)

## A bike never stops: round and round, and in with the guns.
func _ride(e: Dictionary, see: bool, tp: Vector2, sp: float, dt: float):
	var d: Vector2 = tp - e.p
	var l := d.length()
	if not see and l > 420.0 or not see and not s.los(e.p, tp):
		s.chase(e, tp, sp * 0.7, dt, false)
		return
	if e.has("run"):
		e.run = float(e.run) - dt
		if l > PASS_R or float(e.run) < PASS_T * 0.6:
			e.inward = true          # far enough out: turn and come in
		if float(e.run) <= 0.0 or l < 46.0 and e.inward:
			e.erase("run")
			e.next = rng.randf_range(2.6, 4.2)
	elif float(e.next) <= 0.0:
		e.run = PASS_T
		e.inward = false
		_sound("pump", e.p, 0.0)
	var to: Vector2 = (tp if e.inward else e.p - d.rotated(0.5 * float(e.way))) if e.has("run") else tp + Vector2.from_angle((-d).angle() + 0.75 * float(e.way)) * ORBIT
	var turn := angle_difference(float(e.face), (to - e.p).angle())
	var was := float(e.face)
	e.face = was + clampf(turn, -BIKE_TURN * dt, BIKE_TURN * dt)
	e.lean = lerpf(float(e.get("lean", 0.0)), clampf(turn, -1.0, 1.0), minf(1.0, dt * 8.0))
	var go: Vector2 = Vector2.from_angle(float(e.face)) * sp * dt
	var np: Vector2 = s.move(e.p, go, 11.0)
	if np.distance_to(e.p) < go.length() * 0.4:      # a wall: round the other way
		e.way = -float(e.way)
		e.face = float(e.face) + 5.0 * dt * float(e.way)
		e.stuck = float(e.get("stuck", 0.0)) + dt
		if float(e.stuck) > 0.6:
			e.stuck = 0.0
			e.face = d.angle() + PI
	else:
		e.stuck = 0.0
	e.p = np
	e.moving = true
	e.walk = float(e.walk) + go.length()
	e.shot = float(e.get("shot", 0.0)) - dt
	if e.has("run") and see and absf(angle_difference(float(e.face), d.angle())) < 0.22 and l < 300.0 and float(e.shot) <= 0.0:
		e.shot = 0.13
		e.flash = 0.07
		e.side = -float(e.get("side", 1.0))
		_round(e, float(e.side))
	e.flash = float(e.get("flash", 0.0)) - dt

func _round(e: Dictionary, side: float):
	var f := Vector2.from_angle(float(e.face))
	var a: float = float(e.face) + rng.randf_range(-1.0, 1.0) * float(s.td().spread)
	var speed: float = s.BULLET_SPEED * 0.66
	s.bullets.append({"p": e.p + f * 20.0 + f.orthogonal() * 4.0 * side, "v": Vector2.from_angle(a) * speed, "dmg": float(e.dmg), "player": false, "life": 340.0 / speed, "col": Color("#ffc24a")})
	s.feel.other_shot(e, a, "lmg", Color("#ffc24a"))

## Along the move it is in: its blows, and on to what follows it.
func _move(e: Dictionary, tg: Dictionary, d: Vector2, dt: float):
	var mv := str(e.wmv)
	e.mt = float(e.mt) + dt
	var at: Array = MOVES[mv].at
	match mv:
		"stab", "brace", "light":
			if not tg.is_empty():
				e.face = s.turn(float(e.face), d.angle(), dt, 6.0)
		"jet":
			if not tg.is_empty():
				e.face = s.turn(float(e.face), d.angle(), dt, 2.0)
		"kneel", "shell", "wait":
			var to: Vector2 = e.get("seen_p", s.player.p)
			e.face = s.turn(float(e.face), (to - e.p).angle(), dt, 4.0)
			if mv != "shell" and (d.length() < RUSH_R and not tg.is_empty() or s.t - float(e.get("seen_t", s.t)) > LOSE_T):
				_go(e, "pack")
				_sound("clamp", e.p)
				return
		"spin":
			e.face = float(e.face) + 11.0 * dt
			e.p = s.move(e.p, (e.get("skid", Vector2.ZERO) as Vector2) * (1.0 - float(e.mt) / length("spin")) * dt, 11.0)
			if int(s.t * 20.0) % 3 == 0:
				s.acts.smoke(e.p, 10.0, 0.7)
		"haul":
			_haul(e, dt)
			if not e.has("wmv"):
				return
	while int(e.hits) < at.size() and float(e.mt) >= float(at[int(e.hits)]):
		e.hits = int(e.hits) + 1
		_blow(e, mv, tg)
	if float(e.mt) < length(mv) or str(e.get("wmv", "")) != mv:
		return
	match mv:
		"brace":
			_go(e, "cast")
		"cast":
			_go(e, "load")
			_sound("mag_in", e.p)
		"haul":
			_loose(e)
		"load":
			_stop(e)
			e.next = IRON_CD
		"light":
			_go(e, "jet")
			_sound("gun_flame", e.p, 0.0)
		"jet":
			_stop(e)
			e.next = rng.randf_range(1.5, 2.3)
		"kneel", "wait":
			_go(e, "shell")
		"shell":
			_go(e, "wait")
		"pack":
			_stop(e)
			e.next = 2.2
		"plant":
			_stop(e)
			e.left = int(e.left) - 1
			e.next = 4.5
		"spin":
			_stop(e)
			e.pop = true
			s.hurt_enemy(e, float(e.max_hp) * 40.0, e.p, true)
		_:
			_stop(e)
			e.next = 0.8

func _blow(e: Dictionary, mv: String, tg: Dictionary):
	var f := Vector2.from_angle(float(e.face))
	match mv:
		"stab":
			var hit := {"harpooner": 1.3, "sapper": 0.5, "burner": 3.0, "mortar": 0.6}.get(str(e.wr), 1.0) as float
			_sound("slam", e.p)
			s.brood._strike(e, tg, hit, STAB_R + 12.0, 1.0)
		"cast":
			irons.append({"p": e.p + f * 16.0, "v": f * IRON_V, "e": e, "life": (float(IRON_R[1]) + 40.0) / IRON_V})
			_sound("bolt", e.p, 0.0)
		"plant":
			charges.append({"p": s.clear_spot(e.p + f * 12.0), "t": 0.0, "dmg": float(e.dmg)})
			_sound("ab_mine", e.p, 0.0)
		"shell":
			var to: Vector2 = (e.get("seen_p", s.player.p) as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 14.0)
			shells.append({"p0": e.p + f * 14.0, "p1": to, "t": 0.0, "dmg": float(e.dmg)})
			_sound("gun_thump", e.p, 0.0)
		"jet":
			var reach := _reach(e.p, float(e.face), JET_R)
			_scorch(e, reach)
			if tg.has("beast") and (tg.p as Vector2).distance_to(e.p) < reach + 12.0:
				s.wild_bite(tg.beast, float(e.dmg), e.p)
			if int(e.hits) % 3 == 0:
				_fire(e.p + f * reach * rng.randf_range(0.55, 0.95) + f.orthogonal() * rng.randf_range(-10.0, 10.0))

## How far a jet along `a` gets before a wall.
func _reach(p: Vector2, a: float, r: float) -> float:
	var f := Vector2.from_angle(a)
	while r > 24.0 and not s.los(p, p + f * r):
		r -= 12.0
	return r

func _scorch(e: Dictionary, reach: float):
	var hit := func(p: Vector2) -> bool:
		var d: Vector2 = p - e.p
		return d.length() < reach + 8.0 and (d.length() < 16.0 or absf(angle_difference(float(e.face), d.angle())) < JET_ARC) and s.los(e.p, p)
	if hit.call(s.player.p):
		s.hurt_player(float(e.dmg), e.p, true)
	for a in s.allies:
		if not a.down and hit.call(a.p):
			s.hurt_ally(a, float(e.dmg), e.p)
	if not s.vip.is_empty() and not s.vip.dead and hit.call(s.vip.p):
		s.hurt_vip(float(e.dmg) * 0.6, e.p)

## Turrets, crawlers and barricades caught by a charge or a shell
## (planets/field_jobs.gd).
func _wreck(p: Vector2, r: float, dmg: float):
	var hub = s.get("street")
	if hub == null or hub.get("things") == null:
		return
	for th in hub.things.duplicate():
		if hub.alive(th) and hub._at(th, p).distance_to(p) < r:
			hub.hurt_thing(th, dmg, p)

func _fire(p: Vector2):
	if s.blocked(p, 4.0) or fires.any(func(q): return q.p.distance_to(p) < 12.0 and float(q.t) < 1.0):
		return
	if fires.size() >= MAX_FIRES:
		fires.pop_front()
	fires.append({"p": p, "t": 0.0, "a": rng.randf() * TAU, "tick": 0.0})

# ------------------------------------------------------------ on the line

## Who has a line in you ({} for nobody).
func hooked() -> Dictionary:
	for e in s.enemies:
		if not e.dead and str(e.get("wmv", "")) == "haul":
			return e
	return {}

## Is this a good moment to roll, standing at p? (the test player, foot_bot.gd)
func roll_now(p: Vector2) -> bool:
	return not hooked().is_empty() or shells.any(func(b): return float(b.t) > SHELL_T - 0.4 and b.p1.distance_to(p) < SHELL_R) \
		or charges.any(func(c): return float(c.t) > FUSE - 0.7 and c.p.distance_to(p) < CHARGE_R) or fires.any(func(q): return q.p.distance_to(p) < FIRE_R)

func _loose(e: Dictionary):
	_go(e, "load")
	_sound("foot_ricochet", s.player.p, -3.0)

func _haul(e: Dictionary, dt: float):
	var d: Vector2 = e.p - s.player.p
	e.face = (-d).angle()
	if float(s.player.roll) > 0.0 or s.dead or int(e.line) <= 0 or not s.los(e.p, s.player.p):
		_loose(e)
		return
	if d.length() < STAB_R - 4.0:
		_go(e, "stab")
		return
	var step: Vector2 = d.normalized() * PULL * dt
	var was: Vector2 = s.player.p
	s.player.p = s.move(was, step, 7.0)
	if s.player.p.distance_to(was) < step.length() * 0.3:      # round the end of the cover
		for side in [1.0, -1.0]:
			var q: Vector2 = s.move(was, step.orthogonal() * side * float(e.get("round", 1.0)), 7.0)
			if q != was:
				s.player.p = q
				e.round = side * float(e.get("round", 1.0))
				break

## Rounds of yours that find a line: along it is easiest.
func _cut(dt: float):
	var e := hooked()
	if e.is_empty():
		return
	for b in s.bullets:
		if not b.get("player", false) or b.get("cut", false):
			continue
		var q: Vector2 = b.p
		if q.distance_to(s.player.p) < 22.0:
			continue
		var near := Geometry2D.get_closest_points_between_segments(q - (b.v as Vector2) * dt, q, s.player.p, e.p)
		if near[0].distance_to(near[1]) < 7.0:
			b.cut = true
			e.line = int(e.line) - 1
			s.sparks.append({"p": near[1], "t": 0.2, "col": Color(1.0, 0.85, 0.5)})

func _sound(n: String, p: Vector2, near_db := -5.0):
	s.feel.sound(n, s.feel.far_db(p, near_db))

# ------------------------------------------------------- hits and what they do

func hurt(e: Dictionary, dmg: float, from: Vector2, blast: bool) -> float:
	var k := str(e.get("wr", ""))
	if not TANK.has(k) or str(e.get("wmv", "")) == "spin" or e.get("pop", false):
		return dmg
	if not blast and absf(angle_difference(float(e.get("face", 0.0)), (from - e.p).angle())) < BACK:
		return dmg
	e.tank = float(e.tank) + dmg
	if float(e.tank) < float(e.max_hp) * float(TANK[k]):
		return dmg
	if k == "bike":
		e.erase("run")
		e.skid = Vector2.from_angle(float(e.face)) * float(e.speed)
		_go(e, "spin")
		e.state = "fight"
		_sound("ab_mine_blast", e.p, -4.0)
		s.booms.append({"p": e.p - Vector2.from_angle(float(e.face)) * 14.0, "r": 20.0, "t": 0.0, "a": 0.0})
		return 0.0
	e.pop = true
	return float(e.max_hp) * 40.0

func lost(e: Dictionary):
	var k := str(e.get("wr", ""))
	if k == "bike" or e.get("pop", false):
		s.explode(e.p, true, float(POP[k][0]), float(POP[k][1]) * float(s.td().hp))
		if k == "burner":
			for i in range(5):
				_fire(e.p + Vector2.from_angle(i * TAU / 5.0) * 22.0)

## What a specialist carries for the job, besides the crew's usual.
func step(dt: float):
	_cut(dt)
	for e in s.enemies:
		if e.has("wmv") and str(e.wmv) != "spin" and (e.dead or not _able(e)):
			_stop(e)
			e.next = 1.0
	for q in irons:
		q.life = float(q.life) - dt
		var was: Vector2 = q.p
		q.p = was + (q.v as Vector2) * dt
		if not s.los(was, q.p):
			q.life = 0.0
			_sound("foot_ricochet", q.p)
			continue
		var pp: Vector2 = Geometry2D.get_closest_point_to_segment(s.player.p, was, q.p)
		if pp.distance_to(s.player.p) < 11.0 and float(s.player.roll) <= 0.0 and not s.dead:
			q.life = 0.0
			s.hurt_player(float(q.e.dmg), q.e.p, true)
			_sound("foot_hit", s.player.p, 0.0)
			if not q.e.dead and _able(q.e) and hooked().is_empty():
				q.e.line = LINE_HP
				_go(q.e, "haul")
				if not told:
					told = true
					s.g.notify("Harpooned: roll or shoot the line to get loose", Color("#ffb45a"))
			continue
		if s.wild_foe({"p": was, "v": q.v, "dmg": float(q.e.dmg) * 1.5}, q.p):
			q.life = 0.0
			continue
		for a in s.allies:
			if float(q.life) > 0.0 and not a.down and Geometry2D.get_closest_point_to_segment(a.p, was, q.p).distance_to(a.p) < 10.0:
				s.hurt_ally(a, float(q.e.dmg) * 1.5, was)
				q.life = 0.0
	irons = irons.filter(func(q): return float(q.life) > 0.0)
	for c in charges:
		c.t = float(c.t) + dt
		if float(c.t) >= FUSE:
			s.explode(c.p, false, CHARGE_R, float(c.dmg) / 0.6)
			s.robots.smash(c.p, 24.0)
			_wreck(c.p, CHARGE_R, float(c.dmg) * 2.0)
	charges = charges.filter(func(c): return float(c.t) < FUSE)
	for b in shells:
		b.t = float(b.t) + dt
		if float(b.t) >= SHELL_T:
			s.explode(b.p1, false, SHELL_R, float(b.dmg) / 0.6)
			s.robots.smash(b.p1, 9.0)
			_wreck(b.p1, SHELL_R, float(b.dmg))
	shells = shells.filter(func(b): return float(b.t) < SHELL_T)
	for q in fires:
		q.t = float(q.t) + dt
		q.tick = float(q.tick) - dt
		if float(q.tick) <= 0.0:
			q.tick = 0.4
			if float(q.t) < FIRE_T - 0.4:
				s.brood._wet(q.p, FIRE_R, FIRE_DPS * 0.4 * float(s.td().dmg))
	fires = fires.filter(func(q): return float(q.t) < FIRE_T)

# ------------------------------------------------------------------- drawing

## The frame an enemy is in.
func frame(e: Dictionary) -> String:
	if e.has("wmv"):
		var u := float(e.mt)
		for f in MOVES[str(e.wmv)].f:
			u -= float(f[1])
			if u < 0.0:
				return str(f[0])
	if e.wr == "bike":
		if float(e.get("flash", 0.0)) > 0.0:
			return "_a"
		var ln := float(e.get("lean", 0.0)) if e.moving else 0.0
		return "_l" if ln < -0.3 else "_r" if ln > 0.3 else ""
	return "_w%d" % posmod(int(float(e.walk) / float(STEP_L.get(e.wr, 10.0))), 4) if e.moving else ""

## Draws it, and says so; false for anyone who is not one of them.
func draw(v, e: Dictionary, z: float, tn: Color) -> bool:
	var k := kind(e)
	if k == "":
		return false
	var f := frame(e)
	var p: Vector2 = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2) * (0.3 if k == "bike" else 1.0)
	tn.b = maxf(tn.b, 0.17)          # tar black: seen in a dark room
	v.put("vx_wr_" + k + f, p, float(e.face), 1.0, tn, z + (2.0 + sin(s.t * 5.0) if k == "bike" else 0.0), e.p.y + 0.1)
	var fwd := Vector2.from_angle(float(e.face))
	if k != "bike":
		v.add_light(e.p + fwd * 12.0 + Vector2(0, 14.0), z + 34.0, 62.0, Color(1.0, 0.78, 0.45), 0.8)      # a lamp on the harness
	match k:
		"burner":
			if f in ["_c", "_a"]:
				v.add_light(e.p + fwd * 24.0, z + 16.0, 110.0 if f == "_a" else 50.0, FIRE, 1.6 if f == "_a" else 0.8)
		"sapper":
			if f.begins_with("_w") or f == "_p":
				v.add_light(e.p, z + 34.0, 46.0, Color(1.0, 0.15, 0.1), 1.3 if sin(s.t * 18.0) > 0.0 else 0.3)
		"mortar":
			if f == "_a":
				v.add_light(e.p + fwd * 18.0, z + 36.0, 100.0, FIRE, 1.8)
		"bike":
			v.add_light(e.p - fwd * 22.0, z + 12.0, 80.0, FIRE, 1.1)
			if f == "_a":
				v.add_light(e.p + fwd * 24.0, z + 12.0, 70.0, Color(1.0, 0.8, 0.4), 1.4)
	return true

func draw_bits(v):
	var none := Color(0, 0, 0, 1)
	for e in s.enemies:
		if e.dead or str(e.get("wr", "")) == "":
			continue
		var z: float = s.ground_lift(e.p)
		var fwd := Vector2.from_angle(float(e.face))
		var gun: Vector2 = e.p + fwd * 14.0 + fwd.orthogonal() * -3.0
		match str(e.get("wmv", "")):
			"haul":
				_line(v, gun, z + 13.0, s.player.p, s.ground_lift(s.player.p) + 15.0, 0.0)
			"jet":
				var reach := _reach(e.p, float(e.face), JET_R)
				for i in range(6):
					var u := (i + 0.5) / 6.0
					var q: Vector2 = e.p + fwd * lerpf(24.0, reach, u) + fwd.orthogonal() * sin(s.t * 21.0 + i * 2.1) * 9.0 * u
					Blasts.flame(v, q, float(s.t) * 1.6 + i * 0.31, 0.26 + 0.42 * u, 0.0, z + 10.0 - 8.0 * u, q.y + 4.0)
				v.add_light(e.p + fwd * reach * 0.6, z + 14.0, 120.0, FIRE, 1.5 + 0.3 * sin(s.t * 31.0))
	for q in irons:
		var zi: float = s.ground_lift(q.p) + 14.0
		v.put("vx_wr_iron", q.p, (q.v as Vector2).angle(), 1.0, none, zi - 5.0, q.p.y + 6.0)
		var from: Vector2 = q.e.p + Vector2.from_angle(float(q.e.face)) * 14.0
		_line(v, from, s.ground_lift(from) + 13.0, q.p, zi, 4.0)
	for c in charges:
		var on := sin(float(c.t) * (14.0 + 14.0 * float(c.t))) > 0.0
		var zc: float = s.ground_lift(c.p)
		v.put("vx_wr_charge_on" if on else "vx_wr_charge", c.p, 0.5, 1.0, none, zc, c.p.y + 1.0)
		v.add_light(c.p, zc + 12.0, 56.0, Color(1.0, 0.15, 0.1), 1.7 if on else 0.3)
	for b in shells:
		var u := float(b.t) / SHELL_T
		var p: Vector2 = (b.p0 as Vector2).lerp(b.p1, u)
		var zb: float = s.ground_lift(p) + 34.0 * (1.0 - u) + sin(PI * u) * 150.0
		if s.visible_at(p, 190.0):
			v.put("vx_wr_shell", p, ((b.p1 as Vector2) - b.p0).angle(), 1.0, none, zb, p.y + 20.0)
			v.add_light(p, zb, 40.0, FIRE, 0.8)
	for q in fires:
		if not s.visible_at(q.p, 40.0):
			continue
		var u := minf(1.0, 0.3 + float(q.t) * 4.0) * clampf((FIRE_T - float(q.t)) * 1.6, 0.05, 1.0)
		var zf: float = s.ground_lift(q.p)
		for i in range(4):
			var p: Vector2 = (q.p as Vector2) + (Vector2.from_angle(float(q.a) + i * TAU / 3.0) * 11.0 if i > 0 else Vector2.ZERO)
			Blasts.flame(v, p, float(s.t) + i * 0.37 + float(q.a), (0.36 + 0.07 * sin(float(s.t) * 5.0 + i)) * u, 0.0, zf, p.y + 2.0)
		v.add_light(q.p, zf + 10.0, 78.0, FIRE, 1.0 * u)

## A harpoon's line, link by link.
func _line(v, a: Vector2, ha: float, b: Vector2, hb: float, sag: float):
	var n := clampi(int(a.distance_to(b) / 5.0), 1, 64)
	for i in range(n):
		var k := (i + 0.5) / n
		var p := a.lerp(b, k)
		Energy.mid(v, "vx_wr_link", p, lerpf(ha, hb, k) - sag * sin(PI * k), (b - a).angle(), 1.0 if i % 2 else 0.8, LINE_COL, p.y + 3.0)

## Where a shell is about to come down, and how far a charge will reach.
func draw_fx(ci: CanvasItem):
	var ring := func(p: Vector2, r: float, u: float, col: Color):
		var q: Vector2 = p + Vector2(0, -s.ground_lift(p) * s.vox.view_tan)
		ci.draw_arc(q, r, 0.0, TAU, 40, Color(col, 0.35 + 0.5 * u), 1.4)
		ci.draw_circle(q, r * u, Color(col, 0.1 + 0.1 * u))
	for b in shells:
		ring.call(b.p1, SHELL_R, float(b.t) / SHELL_T, Color(1.0, 0.45, 0.2))
	for c in charges:
		ring.call(c.p, CHARGE_R, float(c.t) / FUSE, Color(1.0, 0.25, 0.15))
