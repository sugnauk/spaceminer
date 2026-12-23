extends RefCounted
## The Vharr's own soldiers on foot. One per on-foot scene (derelict.gd, and
## surface.gd and warbase_raid.gd through it) as scene.brood. Wherever husks
## hold a place, some of them are these instead; the clawed husks stay as the
## swarm around them.
##  * gunner:  bursts of bone spines from a distance (foe_tactics.gd moves it),
##             grows new ones when it runs dry; a bayonet up close.
##  * brute:   comes at you behind its shield; a slow maul, a shield bash that
##             throws you back. Round the side, a blast or a strike opens it.
##  * leaper:  crouches (your warning), then jumps, over cover too.
##  * spitter: lobs acid over cover: a ring shows where. Its sac takes double
##             from behind and bursts when it dies, on friend and foe.
##  * officer: opens its wing cases to call husks up through the floor. Knock it
##             about or kill it and nothing comes. A long glaive.
##  * broodling, thorn, carrier, and Sketh's own fight; workers and tenders,
##             who only live there: brood_kin.gd.
## Easy sites (tier 1) get gunners only, tier 3 up an officer.
##
## Every move is a row in MOVES: the frames it is drawn with (models:
## art/voxel/pipeline/vharr_foot.py, vharr_brood.py) and the moments it lands.
##
##   kind(e)         which of them an enemy is ("" for anyone else)
##   act(e, ...)     its turn (derelict.gd step_enemy); true when done
##   step(dt)        globs, pools, holes; draw(v, e, z, tn), draw_fx(ci, lift)
##   hurt(e, ...)    damage it takes; lost(e) it died
## Its own dice, one roll per enemy from the site's seed, so nothing else
## at the site changes.

const Gait := preload("res://src/onfoot/gait.gd")
const Kin := preload("res://src/onfoot/brood_kin.gd")

## hp, dmg and speed replace the husk's (ground.gd FOES); rate and range as there.
const KINDS := {
	"gunner": {"name": "Vharr gunner", "hp": 40.0, "dmg": 8.0, "speed": 56.0, "rate": 1.4, "range": 320.0, "gun": "vh_spine"},
	"brute": {"name": "Shield brute", "hp": 95.0, "dmg": 22.0, "speed": 50.0, "role": "heavy"},
	"leaper": {"name": "Leaper", "hp": 32.0, "dmg": 14.0, "speed": 104.0},
	"spitter": {"name": "Spitter", "hp": 52.0, "dmg": 12.0, "speed": 42.0},
	"officer": {"name": "Brood officer", "hp": 110.0, "dmg": 18.0, "speed": 60.0},
	"broodling": {"name": "Broodling", "hp": 9.0, "dmg": 4.0, "speed": 112.0},
	"thorn": {"name": "Thorn", "hp": 38.0, "dmg": 26.0, "speed": 50.0, "far": 620.0},
	"carrier": {"name": "Brood carrier", "hp": 190.0, "dmg": 24.0, "speed": 30.0},
	"sketh": {"name": "Brood-Marshal Sketh", "hp": 400.0, "dmg": 24.0, "speed": 84.0},
}
## Share of the ordinary husks each takes, by tier (heavies become brutes from tier 2).
const MIX := [{}, {"gunner": 0.25}, {"gunner": 0.28, "leaper": 0.12, "spitter": 0.06, "broodling": 0.07}, {"gunner": 0.3, "leaper": 0.15, "spitter": 0.1, "broodling": 0.08, "thorn": 0.05},
	{"gunner": 0.3, "leaper": 0.18, "spitter": 0.12, "broodling": 0.08, "thorn": 0.06}, {"gunner": 0.32, "leaper": 0.2, "spitter": 0.14, "broodling": 0.08, "thorn": 0.07}]
const CARRIER_TIER := 3
const CARRIER_ODDS := 0.4        # of a heavy, one to a site
const OFFICER_TIER := 3
const OFFICER_ODDS := 0.1        # any one of them, where nobody commands yet

## move -> [[frame, seconds], ...] and "at": when each blow lands
const MOVES := {
	"jab": {"f": [["_b0", 0.34], ["_b1", 0.16], ["_b0", 0.14]], "at": [0.34]},
	"maul": {"f": [["_m0", 0.55], ["_a", 0.07], ["_m2", 0.4], ["", 0.12]], "at": [0.62]},
	"bash": {"f": [["_s0", 0.3], ["_s1", 0.24], ["", 0.1]], "at": [0.3]},
	"crouch": {"f": [["_c", 0.55]], "at": []},
	"leap": {"f": [["_a", 0.42]], "at": []},
	"land": {"f": [["_l", 0.36]], "at": []},
	"slash": {"f": [["_s0", 0.2], ["_s1", 0.14], ["_s2", 0.18]], "at": [0.2, 0.34]},
	"spit": {"f": [["_c0", 0.3], ["_c", 0.42], ["_a", 0.16], ["_r", 0.5]], "at": [0.72]},
	"stab": {"f": [["_s0", 0.36], ["_s1", 0.18]], "at": [0.36]},
	"sweep": {"f": [["_s0", 0.45], ["_s", 0.1], ["_s2", 0.26]], "at": [0.45]},
	"gather": {"f": [["_c", 0.2]], "at": []},
	"hop": {"f": [["_a", 0.3]], "at": []},
	"nip": {"f": [["_b0", 0.16], ["_b1", 0.14], ["", 0.1]], "at": [0.16]},
	"loose": {"f": [["_a", 0.1], ["_f2", 0.4]], "at": []},
	"prick": {"f": [["_b0", 0.38], ["_b1", 0.2]], "at": [0.38]},
	"hatch": {"f": [["_h0", 0.45], ["_a", 0.8], ["_h0", 0.2]], "at": [0.6]},
	"stomp": {"f": [["_m0", 0.6], ["_m1", 0.36], ["", 0.1]], "at": [0.6]},
	"cleave": {"f": [["_s0", 0.42], ["_s", 0.12], ["_s2", 0.3]], "at": [0.42]},
	"call": {"f": [["_k0", 0.45], ["_a", 0.2], ["_k1", 0.16], ["_a", 0.2], ["_k1", 0.16], ["_a", 0.2], ["_k1", 0.16], ["_a", 0.2], ["_k1", 0.16], ["_a", 0.3], ["_k0", 0.2]], "at": [1.75]},
}
const LEAP_R := [70.0, 195.0]
const LEAP_CD := 2.4
const LEAP_Z := 30.0
const SPIT_R := [90.0, 290.0]
const SPIT_CD := 2.6
const GLOB_T := 0.95
const SPLASH := 32.0             # what a glob wets
const POOL_T := 4.0
const POOL_DPS := 9.0
const MAX_POOLS := 8
const SAC := 2.0
const BURST := 46.0
const CALLS := 2                 # times an officer calls, and how many come
const CALL_N := 2
const CALL_CD := 9.0
const CALL_R := 340.0
const CROWD := 9                 # no calling with this many still standing near it
const PATIENCE := 6.0            # how long an officer hangs back before it comes itself
const STEP_L := {"leaper": 15.0, "broodling": 7.0, "carrier": 9.0, "sketh": 15.0}      # how far one frame of its walk goes
const ACID := Color(0.62, 0.95, 0.2)

var s                            # the scene
var rng := RandomNumberGenerator.new()
var globs: Array = []            # {p0, p1, t, dmg}
var pools: Array = []            # {p, t, a, tick}
var holes: Array = []            # {p, t}
var hissed := -9.0
var kin                          # brood_kin.gd

func _init(scene):
	s = scene
	kin = Kin.new(scene, self)

# ----------------------------------------------------------------- who is who

func kind(e: Dictionary) -> String:
	if not e.has("brood"):
		_pick(e)
	return e.brood

func _pick(e: Dictionary):
	e.brood = ""
	if str(s.mission.get("foe", "")) != "husk" or e.has("model") or e.boss or e.has("outfit") or e.get("vip", false) or e.get("called", false) \
			or not str(e.role) in ["", "heavy"]:
		return
	var tier: int = s.tier_n()
	rng.seed = hash([int(s.mission.get("seed", 1)), int(e.n), 0xb200d])
	var r := rng.randf()
	if str(e.role) == "heavy":
		if tier >= CARRIER_TIER and rng.randf() < CARRIER_ODDS and not s.enemies.any(func(o): return str(o.get("brood", "")) == "carrier"):
			_become(e, "carrier")
		elif tier >= 2:
			_become(e, "brute")
		return
	if tier >= OFFICER_TIER and not s.enemies.any(func(o): return str(o.get("brood", "")) == "officer" and not o.dead):
		if s.get("goal_room") != null and int(e.room) == int(s.goal_room) and s.goal_room > 0 or rng.randf() < OFFICER_ODDS:
			_become(e, "officer")
			return
	var mix: Dictionary = MIX[clampi(tier, 0, 5)]
	for k in mix:
		if r < float(mix[k]):
			_become(e, k)
			return
		r -= float(mix[k])

## Turn a freshly spawned husk into one of them. Whatever the scene did to its
## health or damage carries over.
func _become(e: Dictionary, k: String):
	var d: Dictionary = KINDS[k]
	var was: Dictionary = s.ROLES.get(str(e.role), {})
	e.brood = k
	var hp: float = float(d.hp) / (float(s.foe.hp) * float(was.get("hp", 1.0)))
	e.hp = float(e.hp) * hp
	e.max_hp = float(e.max_hp) * hp
	e.dmg = float(e.dmg) * float(d.dmg) / (float(s.foe.dmg) * float(was.get("dmg", 1.0)))
	e.speed = float(e.speed) * float(d.speed) / (float(s.foe.speed) * float(was.get("speed", 1.0)))
	e.next = rng.randf_range(0.4, 1.4)
	if d.has("rate"):
		e.rate = float(d.rate)
		e.range = float(d.range)
		e.gun = str(d.gun)
	if k == "officer":
		e.calls = CALLS
	if k == "carrier":
		e.role = ""              # nobody's shield bearer
	kin.born(e)

func title(e: Dictionary) -> String:
	return str(KINDS[e.brood].name) if str(e.get("brood", "")) != "" else ""

# -------------------------------------------------------------------- a turn

func _go(e: Dictionary, mv: String):
	e.mv = mv
	e.mt = 0.0
	e.hits = 0

func _stop(e: Dictionary):
	e.erase("mv")
	e.z = 0.0

static func length(mv: String) -> float:
	return (MOVES[mv].f as Array).reduce(func(a, f): return a + float(f[1]), 0.0)

## True when it did something of its own; false leaves a gunner to
## foe_tactics.gd and anyone else to derelict.gd.
func act(e: Dictionary, tg: Dictionary, sp: float, dt: float) -> bool:
	var k := kind(e)
	if k == "":
		return false
	e.next = float(e.next) - dt
	var see := not tg.is_empty()
	var tp: Vector2 = tg.p if see else s.quarry(e)
	var d: Vector2 = tp - e.p
	if e.has("mv"):
		_move(e, tg, d, dt)
		return true
	var l := d.length()
	match k:
		"gunner":
			if see and l < 34.0 and float(e.next) <= 0.0:
				_go(e, "jab")
				e.next = 1.5
				e.volley = 0
				return true
			return false
		"brute":
			s.chase(e, tp, sp, dt, see)
			if see:
				e.face = s.turn_slow(float(e.face), d.angle(), dt)
			if see and l < 40.0 and float(e.next) <= 0.0 and absf(angle_difference(float(e.face), d.angle())) < 0.7:
				e.next = 1.9
				e.bashes = int(e.get("bashes", 0)) + 1
				_go(e, "bash" if int(e.bashes) % 3 == 1 else "maul")
		"leaper":
			if see and l < 30.0 and float(e.next) <= 0.9:
				e.next = maxf(float(e.next), 0.0) + 1.5
				_go(e, "slash")
				_sound("claw_swipe", e.p)
			elif see and l > float(LEAP_R[0]) and l < float(LEAP_R[1]) and float(e.next) <= 0.0:
				e.next = LEAP_CD + rng.randf() * 0.8
				_go(e, "crouch")
				_sound("brood_hiss", e.p)
			else:
				var go := tp
				if see and l > 60.0:             # from the side, never straight down your barrel
					go = tp - d.normalized().rotated(0.9 * (1.0 if int(e.n) % 2 == 0 else -1.0)) * minf(l * 0.7, 120.0)
					if not s.los(e.p, go) or s.blocked(go, 6.0):
						go = tp
				s.chase(e, go, sp, dt, see)
		"spitter":
			if see and l < 38.0 and float(e.next) <= 1.6:
				e.next = 2.2
				_go(e, "stab")
			elif see and l > float(SPIT_R[0]) and l < float(SPIT_R[1]) and float(e.next) <= 0.0:
				e.next = SPIT_CD + rng.randf()
				e.aim_at = tp
				_go(e, "spit")
				_sound("brood_fill", e.p)
			elif see and l < 120.0 and l > 38.0:
				var away: Vector2 = s.clear_spot(e.p - d.normalized() * 70.0)
				s.walk_to(e, away if s.los(e.p, away) else tp, sp, dt)
				e.face = s.turn(float(e.face), d.angle(), dt)
			elif not see or l > 230.0:
				s.chase(e, tp, sp, dt, see)
			else:
				e.face = s.turn(float(e.face), d.angle(), dt)
		"officer":
			if see and l < 46.0 and float(e.next) <= 0.4:
				e.next = 1.7
				_go(e, "sweep")
			elif see and int(e.calls) > 0 and l < CALL_R and float(e.get("call_t", 1.2)) <= 0.0 and _standing(e.p) < CROWD:
				e.calls = int(e.calls) - 1
				e.call_t = CALL_CD
				_go(e, "call")
				_sound("brood_call", e.p, 0.0)
			else:
				e.call_t = float(e.get("call_t", 1.2)) - dt
				if see and int(e.calls) > 0 and l < 210.0 and l > 80.0 and float(e.call_t) > -PATIENCE:        # it lets the others do the dying
					e.face = s.turn(float(e.face), d.angle(), dt)
				else:
					s.chase(e, tp, sp, dt, see)
		_:
			kin.act(e, tg, d, sp, dt)
	return true

func _standing(p: Vector2) -> int:
	return s.enemies.filter(func(o): return not o.dead and o.p.distance_to(p) < CALL_R).size()

## Along the move it is in: its blows, and on to what follows it.
func _move(e: Dictionary, tg: Dictionary, d: Vector2, dt: float):
	var mv := str(e.mv)
	var was := float(e.mt)
	e.mt = was + dt
	var at: Array = MOVES[mv].at
	if mv == "leap":
		var u := clampf(float(e.mt) / length("leap"), 0.0, 1.0)
		e.z = sin(PI * u) * LEAP_Z
		e.p = s.fly(e.p, (e.dash as Vector2) * dt)
	elif mv == "hop":
		e.z = sin(PI * clampf(float(e.mt) / length("hop"), 0.0, 1.0)) * Kin.HOP_Z
		e.p = s.move(e.p, (e.dash as Vector2) * dt, 5.0)
	elif int(e.hits) < maxi(1, at.size()) and not str(e.brood) in ["brute", "carrier"]:
		e.face = s.turn(float(e.face), d.angle(), dt, 5.0)        # it follows you round until it strikes
	if int(e.hits) < at.size() and float(e.mt) >= float(at[int(e.hits)]):
		e.hits = int(e.hits) + 1
		_blow(e, mv, tg)
	if float(e.mt) < length(mv):
		return
	if kin.next_move(e, mv):
		return
	match mv:
		"crouch":
			_go(e, "leap")
			var to: Vector2 = (tg.p if not tg.is_empty() else s.quarry(e)) - e.p
			var far := clampf(to.length() - 6.0, 40.0, float(LEAP_R[1]))
			e.dash = to.normalized() * far / length("leap")
			e.face = to.angle()
			_sound("beast_roar", e.p, -12.0)
		"leap":
			_go(e, "land")
			e.z = 0.0
			e.p = s.clear_spot(e.p)
			_sound("claw_swipe", e.p)
			s.acts.smoke(e.p, 3.0, 0.6, true)
			_strike(e, s.target_of(e), 1.0, 24.0, PI)
		_:
			_stop(e)

func _blow(e: Dictionary, mv: String, tg: Dictionary):
	if kin.blow(e, mv, tg):
		return
	match mv:
		"jab":
			_sound("claw_swipe", e.p)
			_strike(e, tg, 1.6, 40.0, 0.8)
		"maul":
			_sound("slam", e.p, -2.0)
			var at: Vector2 = e.p + Vector2.from_angle(float(e.face)) * 22.0
			s.acts.smoke(at, 4.0, 0.9, true)
			s.acts.chips(at, Vector2.from_angle(float(e.face)), 5, 4.0, "vx_act_plate")
			if s.player.p.distance_to(e.p) < 200.0:
				s.shake = maxf(float(s.shake), 0.4)
			_strike(e, tg, 1.0, 44.0, 0.75)
		"bash":
			_sound("slam", e.p, -8.0)
			if _strike(e, tg, 0.45, 46.0, 0.9) and tg.ally == null and not tg.get("vip", false) and not tg.has("foe") and not tg.has("beast") and float(s.player.roll) <= 0.0:
				var push := Vector2.from_angle(float(e.face)) * 5.0
				for i in range(8):
					s.player.p = s.move(s.player.p, push, 7.0)
				s.shake = maxf(float(s.shake), 0.5)
		"slash":
			_sound("claw_swipe", e.p)
			_strike(e, tg, 0.55, 36.0, 1.0)
		"stab":
			_sound("claw_swipe", e.p)
			_strike(e, tg, 1.0, 44.0, 0.6)
		"sweep":
			_sound("claw_swipe", e.p, -2.0)
			_strike(e, tg, 1.0, 56.0, 1.4)
		"spit":
			_sound("brood_spit", e.p, -3.0)
			var to: Vector2 = tg.p if not tg.is_empty() else e.aim_at
			var wob := (1.0 - 0.13 * float(s.tier_n())) * 26.0
			globs.append({"p0": e.p + Vector2.from_angle(float(e.face)) * 14.0, "p1": to + Vector2.from_angle(rng.randf() * TAU) * rng.randf() * wob, "t": 0.0, "dmg": float(e.dmg)})
		"call":
			for i in range(CALL_N):
				_rise(e, i)

## One more husk, up through the floor beside the officer.
func _rise(e: Dictionary, i: int):
	var p: Vector2 = s.clear_spot(e.p + Vector2.from_angle(float(e.face) + (0.9 if i % 2 == 0 else -0.9)) * 46.0)
	if not s.los(e.p, p):
		p = s.clear_spot(e.p)
	var n: Dictionary = s.spawn_enemy(p, int(e.room), "")
	n.called = true
	n.brood = ""
	n.state = "fight"
	n.hunt = true
	n.up = 0.0
	holes.append({"p": n.p, "t": 0.0})
	_sound("burrow", n.p, -6.0)
	s.acts.smoke(n.p, 4.0, 1.0, true)
	s.acts.chips(n.p, Vector2.from_angle(rng.randf() * TAU), 6, 4.0, "vx_act_plate")

## A blow at whoever it is after, if they are still in reach and in front.
func _strike(e: Dictionary, tg: Dictionary, k: float, reach: float, arc: float) -> bool:
	if tg.is_empty():
		return false
	var d: Vector2 = (tg.p as Vector2) - e.p
	if d.length() > reach or d.length() > 12.0 and absf(angle_difference(float(e.face), d.angle())) > arc:
		return false
	var dmg := float(e.dmg) * k
	if tg.has("foe"):
		s.hurt_enemy(tg.foe, dmg, e.p, false, false)
	elif tg.has("beast"):
		s.wild_bite(tg.beast, dmg, e.p)
	elif tg.get("vip", false):
		s.hurt_vip(dmg, e.p)
	elif tg.ally != null:
		s.hurt_ally(tg.ally, dmg, e.p)
	else:
		s.hurt_player(dmg, e.p, true)
	return true

func _sound(n: String, p: Vector2, near_db := -5.0):
	s.feel.sound(n, s.feel.far_db(p, near_db))

# ---------------------------------------------------------------- being shot

## What a hit does to it: the spitter's sac is behind it.
func hurt(e: Dictionary, dmg: float, from: Vector2, blast: bool) -> float:
	if str(e.get("brood", "")) == "spitter" and not blast and absf(angle_difference(float(e.face), (from - e.p).angle())) > 1.75:
		return dmg * SAC
	return kin.hurt(e, dmg, from, blast)

func lost(e: Dictionary):
	if str(e.get("brood", "")) != "":
		kin.lost(e)
		s.g.codex.discover("thr_vh_" + str(e.brood))
	if str(e.get("brood", "")) != "spitter":
		return
	_sound("acid_splash", e.p, 0.0)
	_pool(e.p, 1.25)
	for i in range(10):
		s.acts.bit("", e.p, 14.0, Vector2.from_angle(i * TAU / 10.0 + rng.randf()) * rng.randf_range(30.0, 90.0), rng.randf_range(40.0, 110.0), 0.8, rng.randf_range(0.3, 0.6), "vx_vh_glob")
	for o in s.enemies.duplicate():
		if not o.dead and not is_same(o, e) and o.p.distance_to(e.p) < BURST:
			s.hurt_enemy(o, float(e.dmg) * 2.5, e.p, true, true)
	_wet(e.p, BURST, float(e.dmg))

## What did not come through the hit: a growl instead of a soldier's shout.
func hiss(e: Dictionary):
	if s.t - hissed > 2.5:
		hissed = s.t
		_sound("brood_hiss", e.p, -12.0)

func _pool(p: Vector2, sc := 1.0):
	if pools.size() >= MAX_POOLS:
		pools.pop_front()
	pools.append({"p": p, "t": 0.0, "a": rng.randf() * TAU, "tick": 0.0, "sc": sc})

## Acid over everyone of yours within r of p.
func _wet(p: Vector2, r: float, dmg: float):
	if s.player.p.distance_to(p) < r:
		s.hurt_player(dmg, p, true)
	for a in s.allies:
		if not a.down and a.p.distance_to(p) < r:
			s.hurt_ally(a, dmg, p)
	if not s.vip.is_empty() and not s.vip.dead and s.vip.p.distance_to(p) < r:
		s.hurt_vip(dmg, p)

func step(dt: float):
	for e in s.enemies:
		if e.has("up"):
			e.up = float(e.up) + dt
			if float(e.up) > 0.5:
				e.erase("up")
		if e.has("mv") and (e.dead or float(e.get("stagger", 0.0)) > 0.0 or float(e.get("shocked", 0.0)) > 0.0):
			if str(e.mv) == "call":
				e.call_t = CALL_CD * 0.5          # you broke it off
			if str(e.mv) in ["leap", "hop"]:
				e.p = s.clear_spot(e.p)
			_stop(e)
	for b in globs:
		b.t = float(b.t) + dt
		if float(b.t) >= GLOB_T:
			_sound("acid_splash", b.p1)
			_wet(b.p1, SPLASH, float(b.dmg))
			_pool(b.p1)
	globs = globs.filter(func(b): return float(b.t) < GLOB_T)
	for q in pools:
		q.t = float(q.t) + dt
		q.tick = float(q.tick) - dt
		if float(q.tick) <= 0.0:
			q.tick = 0.4
			if float(q.t) < POOL_T - 0.4:
				_wet(q.p, 24.0 * float(q.sc), POOL_DPS * 0.4 * float(s.td().dmg))
	pools = pools.filter(func(q): return float(q.t) < POOL_T)
	for h in holes:
		h.t = float(h.t) + dt
	kin.step(dt)

# ------------------------------------------------------------------- drawing

## The frame an enemy is in.
func frame(e: Dictionary) -> String:
	if e.has("mv"):
		var u := float(e.mt)
		for f in MOVES[str(e.mv)].f:
			u -= float(f[1])
			if u < 0.0:
				return str(f[0])
		return ""
	if e.get("surrendered", false) and e.brood == "sketh":
		return "_k"
	if e.brood == "gunner":
		if float(e.get("load", 0.0)) > 0.0:
			return "_r0" if float(e.load) > 0.9 else "_r1"
		var kick := float(e.get("kick", 0.0))
		if kick > 0.55:
			return "_a"
		if kick > 0.05:
			return "_f2"
	elif e.brood == "brute" and (float(e.get("stagger", 0.0)) > 0.0 or float(e.get("shield_down", 0.0)) > 0.0):
		return "_o"
	elif e.brood == "thorn" and float(e.get("snipe", 0.0)) > 0.0:
		return "_f0"
	if e.moving:
		return "_w%d" % posmod(int(float(e.walk) / float(STEP_L.get(e.brood, 11.0))), 4)
	return "_f0" if e.brood == "gunner" and str(e.state) == "fight" else ""

static func model(k: String, f: String) -> String:
	return "vx_vh_" + k + f

## Draws it, and says so; false for anyone who is not one of them.
func draw(v, e: Dictionary, z: float, tn: Color) -> bool:
	var k := kind(e)
	if k == "":
		return false
	var p: Vector2 = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2) * (0.4 if k in ["brute", "sketh"] else 0.15 if k == "carrier" else 1.0)
	v.put(model(k, frame(e)), p, float(e.face), Kin.SMALL if k == "broodling" else 1.0, tn, z + float(e.get("z", 0.0)) + rise_z(e), e.p.y + 0.1 + float(e.get("z", 0.0)))
	match k:
		"spitter":
			if frame(e) in ["_c0", "_c", "_a"]:         # its green only shows when it is about to spit
				v.add_light(e.p, z + 18.0, 34.0 if frame(e) == "_c0" else 64.0, ACID, 0.9)
			else:
				v.add_light(e.p + Vector2(0, 8.0), z + 26.0, 70.0, Color(1.0, 0.55, 0.5), 0.9)
		"carrier":
			kin.draw_pods(v, e, z, tn, frame(e))
		"thorn":
			if frame(e) == "_a":
				v.add_light(e.p + Vector2.from_angle(float(e.face)) * 44.0, z + 24.0, 90.0, Color(1.0, 0.2, 0.25), 1.4)
			else:
				v.add_light(e.p + Vector2.from_angle(float(e.face)) * 10.0, z + 34.0, 70.0, Color(1.0, 0.5, 0.45), 1.0)
		"sketh":
			v.add_light(e.p + Vector2.from_angle(float(e.face)) * 18.0 + Vector2(0, 10.0), z + 52.0, 110.0, Color(1.0, 0.5, 0.46), 1.1)
		"officer":
			var on := str(e.get("mv", "")) == "call"
			v.add_light(e.p + Vector2.from_angle(float(e.face)) * 14.0 + Vector2(0, 10.0), z + 40.0, 120.0 if on else 100.0, Color(1.0, 0.18, 0.22) if on else Color(1.0, 0.62, 0.56), 1.6 if on else 1.3)
		"gunner":
			if frame(e) == "_a":
				v.add_light(e.p + Vector2.from_angle(float(e.face)) * 18.0, z + 16.0, 60.0, Color(1.0, 0.2, 0.25), 1.0)
	return true

## How high a husk coming up through the floor has got.
func rise_z(e: Dictionary) -> float:
	return sin(clampf(float(e.up) / 0.5, 0.0, 1.0) * PI) * 16.0 if e.has("up") else 0.0

func draw_bits(v):
	kin.draw(v)
	var tint := Color(0, 0, 0, 1)
	for h in holes:
		if s.visible_at(h.p, 30.0):
			v.put("vx_vh_hole", h.p, 0.7, minf(1.0, 0.3 + float(h.t) * 4.0), tint, s.ground_lift(h.p), h.p.y - 9.0)
	for q in pools:
		if s.visible_at(q.p, 40.0):
			var u := float(q.t)
			var sc: float = float(q.sc) * minf(1.0, 0.35 + u * 4.0) * clampf((POOL_T - u) * 2.0, 0.05, 1.0)
			v.put("vx_vh_pool_%d" % (int(u * 5.0) % 3), q.p, float(q.a), sc, tint, s.ground_lift(q.p), q.p.y - 12.0)
			v.add_light(q.p, s.ground_lift(q.p) + 6.0, 60.0 * float(q.sc), ACID, 0.6 * clampf((POOL_T - u) * 2.0, 0.0, 1.0))
	for b in globs:
		var u := float(b.t) / GLOB_T
		var p: Vector2 = (b.p0 as Vector2).lerp(b.p1, u)
		var z: float = s.ground_lift(p) + 20.0 * (1.0 - u) + sin(PI * u) * 58.0
		if s.visible_at(p, 90.0):
			v.put("vx_vh_glob", p, ((b.p1 as Vector2) - b.p0).angle(), 1.0 + 0.12 * sin(u * 30.0), tint, z, p.y + 20.0)
			v.add_light(p, z, 50.0, ACID, 0.8)

## Where acid is about to come down.
func draw_fx(ci: CanvasItem):
	for b in globs:
		var u := float(b.t) / GLOB_T
		var p: Vector2 = b.p1 + Vector2(0, -s.ground_lift(b.p1) * s.vox.view_tan)
		ci.draw_arc(p, SPLASH, 0.0, TAU, 36, Color(ACID, 0.3 + 0.5 * u), 1.3)
		ci.draw_circle(p, SPLASH * u, Color(ACID, 0.12 + 0.1 * u))
