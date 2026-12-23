extends RefCounted
## Company security's specialists on foot, among the guards (ground.gd FOES
## "guard"). One per on-foot scene (derelict.gd, and surface.gd through it)
## as scene.company.
##  * handler:  hangs back and flies two gun drones at you. Drop the handler
##              and both drop; shoot a drone down and it sends one more up.
##  * screener: walks behind a curved wall of light that stops your shots and
##              not theirs. Go round, knock it out with a blast, or shoot the
##              generator on its back and it is gone for good.
##  * hound:    a robot dog. It comes round behind you, jumps and pins you
##              until you roll or strike it off.
##
## Every move is a row in MOVES: the frames it is drawn with (models:
## art/voxel/pipeline/foe_company.py) and the moments it lands.
##
##   kind(e)         which of them an enemy is ("" for anyone else)
##   act(e, ...)     its turn (derelict.gd step_enemy); true when done
##   step(dt)        rounds the screens stop, drones without a handler
##   hurt(e, ...)    damage it takes; lost(e) it went down
##   pace()          how fast you walk with a hound on you
##   draw(v, e, z, tn), draw_bits(v)
## Its own dice, one roll per enemy from the site's seed.

const FOE := "guard"
## Places that keep their own guard: the city police, a faction's warships.
const NOT_IN := ["prison", "afterhours", "sabotage", "ship"]
## hp, dmg and speed replace the crew's (ground.gd FOES).
const KINDS := {
	"handler": {"name": "Drone handler", "hp": 56.0, "dmg": 8.0, "speed": 56.0},
	"gundrone": {"name": "Gun drone", "hp": 18.0, "dmg": 4.0, "speed": 90.0},
	"screener": {"name": "Screen trooper", "hp": 80.0, "dmg": 7.0, "speed": 50.0},
	"hound": {"name": "Hound", "hp": 48.0, "dmg": 5.0, "speed": 126.0},
}
const MIX := [{}, {"hound": 0.1}, {"hound": 0.12, "screener": 0.09, "handler": 0.07}, {"hound": 0.13, "screener": 0.1, "handler": 0.07},
	{"hound": 0.14, "screener": 0.12, "handler": 0.07}, {"hound": 0.15, "screener": 0.13, "handler": 0.07}]
const MOST := {"hound": 2, "screener": 1, "handler": 1}       # to a room

## move -> [[frame, seconds], ...] and "at": when each blow lands
const MOVES := {
	"send": {"f": [["_c", 0.8]], "at": [0.6]},
	"draw": {"f": [["_g", 0.4]], "at": []},
	"shots": {"f": [["_a", 0.08], ["_g", 0.24], ["_a", 0.08], ["_g", 0.24], ["_a", 0.08], ["_g", 0.4]], "at": [0.0, 0.32, 0.64]},
	"raise": {"f": [["_u", 0.7]], "at": [0.55]},
	"burst": {"f": [["_a", 0.07], ["", 0.07], ["_a", 0.07], ["", 0.07], ["_a", 0.07], ["", 0.2]], "at": [0.0, 0.14, 0.28]},
	"crouch": {"f": [["_c", 0.34]], "at": []},
	"spring": {"f": [["_a", 0.34]], "at": []},
	"pin": {"f": [["_p0", 0.3], ["_p1", 0.3], ["_p0", 0.3], ["_p1", 0.3], ["_p0", 0.3], ["_p1", 0.3], ["_p0", 0.3], ["_p1", 0.3]], "at": [0.3, 0.9, 1.5, 2.1]},
	"thrown": {"f": [["_fall0", 0.3], ["_fall1", 0.5], ["_c", 0.3]], "at": []},
}
const STEP_L := {"hound": 13.0}      # how far one frame of its walk goes
const DRONES := 2
const SPARE := 1                 # drones it can still send up after those
const SEND_CD := 7.0
const KEEP := 230.0              # how far a handler likes to stay
const GUN_R := 130.0             # and this close it uses its own gun
const SCREEN_R := 26.0           # keep in step with foe_company.py screen()
const SCREEN_BACK := 4.0
const SCREEN_ARC := 1.05
const SCREEN_AT := 330.0         # it puts the screen up when you are this close
const SCREEN_K := 0.55           # and walks slower behind it
const DOWN_T := 3.5              # s a blast knocks it out
const PACK := 0.25               # share of its health in the back that breaks the generator
const BACK := 1.75
const SPRING_R := 92.0
const SPRING_Z := 18.0
const PATIENCE := 2.4            # s it looks for a way round you
const PIN_K := 0.12
const BITE_T := 6.0              # s between pins, whichever dog
const CYAN := Color(0.3, 0.9, 1.0)

var s                            # the scene
var rng := RandomNumberGenerator.new()
var last_pin := -99.0
var told := false                # you were told how to shake a hound off

func _init(scene):
	s = scene

# ----------------------------------------------------------------- who is who

func kind(e: Dictionary) -> String:
	if not e.has("co"):
		_pick(e)
	return e.co

func _pick(e: Dictionary):
	e.co = ""
	if str(s.mission.get("foe", "")) != FOE or str(s.mission.get("type", "")) in NOT_IN or e.boss or e.has("model") or e.has("outfit") or e.has("street") \
			or e.get("vip", false) or e.get("rival", false) or e.get("asleep", false) or str(e.role) != "":
		return
	rng.seed = hash([int(s.mission.get("seed", 1)), int(e.n), 0xc0de])
	var r := rng.randf()
	var mix: Dictionary = MIX[clampi(s.tier_n(), 0, 5)]
	for k in mix:
		if r < float(mix[k]):
			if s.enemies.filter(func(o): return str(o.get("co", "")) == k and not o.dead and int(o.room) == int(e.room)).size() < int(MOST[k]):
				become(e, k)
			return
		r -= float(mix[k])

## Turn a freshly spawned enemy into one of them. Whatever the scene did to
## its health or damage carries over.
func become(e: Dictionary, k: String):
	var d: Dictionary = KINDS[k]
	var was: Dictionary = s.ROLES.get(str(e.role), {})
	e.co = k
	var hp: float = float(d.hp) / (float(s.foe.hp) * float(was.get("hp", 1.0)))
	e.hp = float(e.hp) * hp
	e.max_hp = float(e.max_hp) * hp
	e.dmg = float(e.dmg) * float(d.dmg) / (float(s.foe.dmg) * float(was.get("dmg", 1.0)))
	e.speed = float(e.speed) * float(d.speed) / (float(s.foe.speed) * float(was.get("speed", 1.0)))
	e.next = rng.randf_range(0.2, 1.0)
	if k == "gundrone":
		e.bare = true
		return                       # still a drone: derelict.gd flies it
	e.role = ""
	match k:
		"handler":
			e.spare = SPARE
			for i in range(DRONES):
				_send(e, i)
		"screener":
			e.pack = 0.0
			e.off = 0.0
			e.lit = false

## A drone of this handler's, up over its head.
func _send(e: Dictionary, i: int):
	var p: Vector2 = s.clear_spot(e.p + Vector2.from_angle(float(e.face) + (i - 0.5) * 2.2) * 24.0)
	var n: Dictionary = s.spawn_enemy(p if s.los(e.p, p) else e.p, int(e.room), "drone")
	n.owner = int(e.n)
	n.state = e.state
	n.up = 0.0
	become(n, "gundrone")

func title(e: Dictionary) -> String:
	return str(KINDS[e.co].name) if str(e.get("co", "")) != "" else ""

func drones(e: Dictionary) -> Array:
	return s.enemies.filter(func(o): return not o.dead and int(o.get("owner", -1)) == int(e.n))

# -------------------------------------------------------------------- a turn

func _go(e: Dictionary, mv: String):
	e.cmv = mv
	e.mt = 0.0
	e.hits = 0

func _stop(e: Dictionary):
	e.erase("cmv")
	e.z = 0.0

static func length(mv: String) -> float:
	return (MOVES[mv].f as Array).reduce(func(a, f): return a + float(f[1]), 0.0)

func _able(e: Dictionary) -> bool:
	return not e.dead and float(e.get("stagger", 0.0)) <= 0.0 and float(e.get("shocked", 0.0)) <= 0.0

## Is this target you, and not a friend of yours or someone else?
static func _you(tg: Dictionary) -> bool:
	return not tg.is_empty() and tg.ally == null and not tg.get("vip", false) and not tg.has("foe") and not tg.has("beast")

func act(e: Dictionary, tg: Dictionary, sp: float, dt: float) -> bool:
	var k := kind(e)
	if k == "" or k == "gundrone":
		return false
	e.next = float(e.next) - dt
	var see := not tg.is_empty()
	var tp: Vector2 = tg.p if see else s.quarry(e)
	var d: Vector2 = tp - e.p
	var l := d.length()
	if e.has("cmv"):
		_move(e, tg, d, sp, dt)
		return true
	match k:
		"handler":
			for o in drones(e):
				if str(o.state) == "patrol":
					o.state = "fight"
			if int(e.spare) > 0 and float(e.next) <= 0.0 and drones(e).size() < DRONES:
				_go(e, "send")
				_sound("ab_ready", e.p)
			elif see and l < GUN_R and float(e.next) <= 0.0:
				_go(e, "draw")
			elif see and l < KEEP:
				_back_off(e, d, sp, dt)
			elif not see and l > KEEP * 1.6:
				s.chase(e, tp, sp, dt, false)
			if not e.moving:
				e.face = s.turn(float(e.face), d.angle(), dt)
		"screener":
			if not e.lit and see and l < SCREEN_AT and float(e.off) <= 0.0:
				_go(e, "raise")
				_sound("ab_ready", e.p)
			elif see and float(e.next) <= 0.0 and l < 260.0:
				_go(e, "burst")
			elif see and l < 84.0:
				e.face = s.turn(float(e.face), d.angle(), dt, 4.0)
			else:
				var was := float(e.face)
				s.chase(e, tp, sp * (SCREEN_K if e.lit else 1.0), dt, see)
				if see:
					e.face = s.turn(was, d.angle(), dt, 4.0)
		"hound":
			_hunt(e, tg, tp, d, sp, dt)
	return true

func _back_off(e: Dictionary, d: Vector2, sp: float, dt: float):
	var at := (-d).angle()
	for a in [0.0, 0.7, -0.7, 1.4, -1.4]:      # whichever way there is room
		var go: Vector2 = e.p + Vector2.from_angle(at + a) * 60.0
		if not s.blocked(go, 7.0) and s.los(e.p, go):
			s.walk_to(e, go, sp, dt)
			return

## Round behind you first; it only jumps from there, or when you are close.
func _hunt(e: Dictionary, tg: Dictionary, tp: Vector2, d: Vector2, sp: float, dt: float):
	var see := not tg.is_empty()
	var l := d.length()
	var you := _you(tg)
	var behind := not you or absf(angle_difference(float(s.player.face), (e.p - tp).angle())) > 1.5
	e.stalk = float(e.get("stalk", 0.0)) + dt if see and l < 140.0 else 0.0
	if float(e.stalk) > PATIENCE:    # no way round you: it comes from the front
		behind = true
	if see and l < SPRING_R and float(e.next) <= 0.0 and (behind or l < 44.0) and (not you or pinned_by().is_empty() and s.t - last_pin > BITE_T):
		_go(e, "crouch")
		_sound("tick", e.p, 0.0)
		return
	var go := tp
	if see and you:
		var side := 1.0 if int(e.n) % 2 == 0 else -1.0
		var back := float(s.player.face) + PI
		var off := angle_difference((e.p - tp).angle(), back)      # round you, not through you
		var a: float = (e.p - tp).angle() + clampf(off if absf(off) < 2.6 else 2.6 * side, -0.9, 0.9)
		go = tp + Vector2.from_angle(a) * (70.0 if behind else 105.0)
		if s.blocked(go, 6.0) or not s.los(e.p, go):
			go = tp - d.normalized() * 70.0
	elif see and l < 24.0:
		go = e.p
	s.chase(e, go, sp, dt, see)
	if see and not e.moving:
		e.face = s.turn(float(e.face), d.angle(), dt)

## Along the move it is in: its blows, and on to what follows it.
func _move(e: Dictionary, tg: Dictionary, d: Vector2, sp: float, dt: float):
	var mv := str(e.cmv)
	e.mt = float(e.mt) + dt
	var at: Array = MOVES[mv].at
	match mv:
		"spring":
			e.z = sin(PI * clampf(float(e.mt) / length("spring"), 0.0, 1.0)) * SPRING_Z
			e.p = s.fly(e.p, (e.dash as Vector2) * dt)
		"thrown":
			e.p = s.move(e.p, (e.dash as Vector2) * maxf(0.0, 1.0 - float(e.mt) * 2.5) * dt, 7.0)
		"pin":
			if float(s.player.roll) > 0.0 or s.dead:
				throw_off(e)
				return
			e.p = s.player.p + Vector2.from_angle(float(e.on)) * 15.0
			e.face = float(e.on) + PI
		_:
			if not tg.is_empty():
				e.face = s.turn(float(e.face), d.angle(), dt, 4.0 if e.co == "screener" else 7.0)
			if mv == "burst" and e.lit and d.length() > 84.0 and not tg.is_empty():      # it keeps coming while it fires
				var was := float(e.face)
				s.walk_to(e, e.p + d.normalized() * 40.0, sp * SCREEN_K, dt)
				e.face = was
	while int(e.hits) < at.size() and float(e.mt) >= float(at[int(e.hits)]):
		e.hits = int(e.hits) + 1
		_blow(e, mv)
	if float(e.mt) < length(mv):
		return
	match mv:
		"draw":
			_go(e, "shots")
		"shots":
			_stop(e)
			e.next = 1.6
		"send":
			_stop(e)
			e.next = SEND_CD
		"burst":
			_stop(e)
			e.next = rng.randf_range(0.7, 1.3)
		"crouch":
			_go(e, "spring")
			e.dash = d.limit_length(SPRING_R + 20.0) / length("spring")
			e.face = d.angle()
			_sound("ab_mine", e.p)
		"spring":
			_stop(e)
			e.p = s.clear_spot(e.p)
			e.next = 1.4
			if _you(tg) and s.player.p.distance_to(e.p) < 24.0 and float(s.player.roll) <= 0.0 and pinned_by().is_empty():
				_go(e, "pin")
				e.on = (e.p - s.player.p).angle() if e.p.distance_to(s.player.p) > 2.0 else float(s.player.face) + PI
				e.p = s.player.p + Vector2.from_angle(float(e.on)) * 15.0
				last_pin = s.t
				_sound("slam", e.p, 0.0)
				s.shake = maxf(float(s.shake), 0.4)
				if not told:
					told = true
					s.g.notify("A hound has you: roll or strike to throw it off", Color("#ffb45a"))
			else:
				s.brood._strike(e, tg, 1.6, 26.0, 1.5)
		"pin":
			throw_off(e)
		_:
			_stop(e)

func _blow(e: Dictionary, mv: String):
	match mv:
		"send":
			e.spare = int(e.spare) - 1
			_send(e, 0)
		"shots", "burst":
			var a: float = float(e.face) + rng.randf_range(-1.0, 1.0) * float(s.td().spread)
			var speed: float = s.BULLET_SPEED * 0.75
			s.bullets.append({"p": e.p + Vector2.from_angle(float(e.face)) * 18.0, "v": Vector2.from_angle(a) * speed, "dmg": float(e.dmg), "player": false, "life": 340.0 / speed, "col": Color("#5fe6ff")})
			s.feel.other_shot(e, a, "smg", Color("#5fe6ff"))
		"raise":
			e.lit = true
			e.next = 0.4
			_sound("ab_arc", e.p)
		"pin":
			s.hurt_player(float(e.dmg), e.p, true)
			_sound("foot_hit", e.p, 0.0)

func _sound(n: String, p: Vector2, near_db := -5.0):
	s.feel.sound(n, s.feel.far_db(p, near_db))

# --------------------------------------------------------- a hound on you

## Which dog is on you ({} for none).
func pinned_by() -> Dictionary:
	for e in s.enemies:
		if not e.dead and str(e.get("cmv", "")) == "pin":
			return e
	return {}

func pace() -> float:
	return 1.0 if pinned_by().is_empty() else PIN_K

func throw_off(e: Dictionary):
	_go(e, "thrown")
	e.dash = Vector2.from_angle(float(e.on)) * 170.0
	e.p = s.clear_spot(e.p)
	e.next = 1.5
	last_pin = s.t
	_sound("clamp", e.p)

# ------------------------------------------------------------- the screen

func lit(e: Dictionary) -> bool:
	return str(e.get("co", "")) == "screener" and e.lit and not e.dead and _able(e)

## Does a shot from a to b go through this trooper's screen from outside?
func stops(e: Dictionary, a: Vector2, b: Vector2) -> bool:
	var c: Vector2 = e.p - Vector2.from_angle(float(e.face)) * SCREEN_BACK
	if a.distance_to(c) < SCREEN_R or a == b:
		return false
	var u := Geometry2D.segment_intersects_circle(a, b, c, SCREEN_R)
	if u < 0.0:
		return false
	return absf(angle_difference(float(e.face), (a.lerp(b, u) - c).angle())) < SCREEN_ARC

func _spark(e: Dictionary, a: Vector2, b: Vector2):
	var c: Vector2 = e.p - Vector2.from_angle(float(e.face)) * SCREEN_BACK
	var p := a.lerp(b, maxf(0.0, Geometry2D.segment_intersects_circle(a, b, c, SCREEN_R)))
	s.sparks.append({"p": p, "t": 0.2, "col": CYAN})
	e.rip = s.t
	_sound("foot_ward", p, -4.0)

func hurt(e: Dictionary, dmg: float, from: Vector2, blast: bool) -> float:
	if str(e.get("co", "")) != "screener":
		return dmg
	if blast:
		if e.lit:
			e.lit = false
			e.off = maxf(float(e.off), DOWN_T)
		return dmg
	if lit(e) and stops(e, from, e.p):
		_spark(e, from, e.p)
		return 0.0
	if float(e.pack) >= 0.0 and absf(angle_difference(float(e.face), (from - e.p).angle())) > BACK:
		e.pack = float(e.pack) + dmg
		if float(e.pack) >= float(e.max_hp) * PACK:
			e.pack = -1.0            # done for good
			e.lit = false
			e.off = INF
			e.stagger = s.STAGGER
			_sound("overheat", e.p, 0.0)
			s.booms.append({"p": e.p - Vector2.from_angle(float(e.face)) * 9.0, "r": 16.0, "t": 0.0, "a": 0.0})
	return dmg

func lost(e: Dictionary):
	if str(e.get("co", "")) != "handler":
		return
	for o in drones(e):
		s.hurt_enemy(o, float(o.max_hp) * 40.0, o.p, true, false)

func step(dt: float):
	for e in s.enemies:
		var k := str(e.get("co", ""))
		if k == "":
			continue
		if e.has("up"):
			e.up = float(e.up) + dt
		if e.has("cmv") and (e.dead or not _able(e)):
			if str(e.cmv) in ["spring", "pin"]:      # struck off you, or shot out of the air
				e.p = s.clear_spot(e.p)
				last_pin = s.t
			_stop(e)
		if k == "screener":
			e.off = maxf(0.0, float(e.off) - dt)
			if e.lit and str(e.state) != "fight":
				e.lit = false
	# rounds of yours that would reach the people behind a screen
	for e in s.enemies:
		if not lit(e):
			continue
		for b in s.bullets:
			if b.get("player", false) and float(b.get("life", 1.0)) > 0.0 and not b.has("blast"):
				var to: Vector2 = (b.p as Vector2) + (b.v as Vector2) * dt * 1.5
				if stops(e, b.p, to):
					b.life = -1.0
					_spark(e, b.p, to)

# ------------------------------------------------------------------- drawing

## The frame an enemy is in.
func frame(e: Dictionary) -> String:
	if e.co == "gundrone":
		return "_1" if int(s.t * 24.0) % 2 == 0 else ""
	if e.get("asleep", false):
		return "_down"
	if e.has("cmv"):
		var u := float(e.mt)
		for f in MOVES[str(e.cmv)].f:
			u -= float(f[1])
			if u < 0.0:
				if str(f[0]) == "" and e.moving:
					break
				return str(f[0])
	return "_w%d" % posmod(int(float(e.walk) / float(STEP_L.get(e.co, 10.0))), 4) if e.moving else ""

## Draws it, and says so; false for anyone who is not one of them.
func draw(v, e: Dictionary, z: float, tn: Color) -> bool:
	var k := kind(e)
	if k == "":
		return false
	var f := frame(e)
	var up := float(e.get("z", 0.0))
	if k == "gundrone":              # it climbs out of the handler's reach
		up = 34.0 * smoothstep(0.0, 0.8, float(e.get("up", 1.0))) + 2.0 * sin(s.t * 4.0 + int(e.n))
	var p: Vector2 = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2)
	tn.b = maxf(tn.b, 0.1)
	v.put("vx_co_" + k + f, p, float(e.face), 1.0, tn, z + up, e.p.y + 0.1 + up)
	var fwd := Vector2.from_angle(float(e.face))
	match k:
		"gundrone":
			v.add_light(e.p, z + up, 50.0, CYAN, 0.8)
		"handler":
			if f == "_a":
				v.add_light(e.p + fwd * 18.0, z + 14.0, 70.0, CYAN, 1.3)
			else:
				v.add_light(e.p + fwd * 10.0 + Vector2(0, 8.0), z + 22.0, 54.0, CYAN, 0.8)
		"screener":
			if f == "_a":
				v.add_light(e.p + fwd * 20.0, z + 14.0, 70.0, CYAN, 1.2)
			v.add_light(e.p - fwd * 12.0, z + 24.0, 46.0, CYAN if float(e.pack) >= 0.0 else Color(1.0, 0.4, 0.2), 0.7)
		"hound":
			v.add_light(e.p + fwd * 16.0 + Vector2(0, 6.0), z + up + 18.0, 58.0, CYAN, 0.9)
	return true

func draw_bits(v):
	for e in s.enemies:
		if not lit(e):
			continue
		var z: float = s.ground_lift(e.p)
		var fwd := Vector2.from_angle(float(e.face))
		var hot: float = clampf(1.0 - (s.t - float(e.get("rip", -9.0))) * 5.0, 0.0, 1.0)
		var tn := Color(0, 0, 0.5 * hot, 1)
		v.put("vx_co_screen" + ["", "_1", "_2"][int(s.t * 7.0) % 3], e.p, float(e.face), 1.0, tn, z, e.p.y + (14.0 if fwd.y > -0.3 else -14.0))
		v.add_light(e.p + fwd * 26.0, z + 14.0, 110.0, CYAN, 1.0 + 0.8 * hot)
