extends RefCounted
## Old security machines on foot: whoever built the place is gone and they
## still guard it. One per on-foot scene (derelict.gd, and surface.gd through
## it) as scene.robots. Where a contract's foe is "machine" (ground.gd FOES)
## everyone in the place is one of these.
##  * warden:  shut up behind two doors it barely feels a shot. They swing out
##             when it fires: shoot the lit core then. A knock (a grenade, a
##             strike, a shock) opens it too.
##  * tick:    a walking mine, in packs. Jumps onto you and goes off; a roll
##             throws it off. Shoot one and it sets off the rest.
##  * arc:     a pair that strings lightning between them and walks it over
##             you. Roll through, or drop either and it stops.
##  * mender:  no weapon. Runs to wrecked robots and gets them back up, once
##             each: kill it first.
##  * breaker: smashes the cover you hide behind. A swing overheats it: get
##             behind it and hit the glowing vents.
##
## Every move is a row in MOVES: the frames it is drawn with (models:
## art/voxel/pipeline/foe_robots.py) and the moments it lands.
##
##   kind(e)         which of them an enemy is ("" for anyone else)
##   act(e, ...)     its turn (derelict.gd step_enemy); true when done
##   step(dt)        fuses, moves broken off; draw(v, e, z, tn), draw_bits(v)
##   hurt(e, ...)    damage it takes; lost(e) it was wrecked
##   smash(p, r)     cover near p knocked flat
## Its own dice, one roll per enemy from the site's seed.

const Energy := preload("res://src/art/energy.gd")

const FOE := "machine"
## hp, dmg and speed replace the crew's (ground.gd FOES).
const KINDS := {
	"warden": {"name": "Warden", "hp": 62.0, "dmg": 5.5, "speed": 40.0},
	"tick": {"name": "Tick", "hp": 9.0, "dmg": 20.0, "speed": 118.0},
	"arc": {"name": "Arc sentry", "hp": 44.0, "dmg": 11.0, "speed": 58.0},
	"mender": {"name": "Mender", "hp": 40.0, "dmg": 1.0, "speed": 92.0},
	"breaker": {"name": "Breaker", "hp": 130.0, "dmg": 26.0, "speed": 52.0},
}
## Share each kind takes, by tier (heavies become breakers from tier 2); wardens take the rest.
const MIX := [{}, {"tick": 0.4, "arc": 0.2}, {"tick": 0.36, "arc": 0.18, "mender": 0.12}, {"tick": 0.34, "arc": 0.18, "mender": 0.12, "breaker": 0.07},
	{"tick": 0.33, "arc": 0.18, "mender": 0.13, "breaker": 0.09}, {"tick": 0.32, "arc": 0.18, "mender": 0.13, "breaker": 0.12}]

## move -> [[frame, seconds], ...] and "at": when each blow lands
const MOVES := {
	"open": {"f": [["_o0", 0.3], ["_o", 0.35]], "at": []},
	"burst": {"f": [["_a", 0.07], ["_o", 0.07], ["_a", 0.07], ["_o", 0.07], ["_a", 0.07], ["_o", 0.07], ["_a", 0.07], ["_o", 0.07], ["_a", 0.07], ["_o", 0.07],
		["_a", 0.07], ["_o", 0.07], ["_a", 0.07], ["_o", 0.07], ["_a", 0.07], ["_o", 0.07]], "at": [0.0, 0.14, 0.28, 0.42, 0.56, 0.7, 0.84, 0.98]},
	"spent": {"f": [["_o", 1.2], ["_o0", 0.25]], "at": []},
	"gather": {"f": [["_c", 0.26]], "at": []},
	"hop": {"f": [["_a", 0.32]], "at": []},
	"charge": {"f": [["_c", 0.95]], "at": []},
	"live": {"f": [["_a", 2.4]], "at": []},
	"zap": {"f": [["_c", 0.5], ["_a", 0.28]], "at": [0.5]},
	"mend": {"f": [["_a", 0.2], ["_b", 0.2], ["_a", 0.2], ["_b", 0.2], ["_a", 0.2], ["_b", 0.2], ["_a", 0.2], ["_b", 0.2], ["_a", 0.2], ["_b", 0.2], ["_a", 0.2], ["_b", 0.2]], "at": [2.3]},
	"rise": {"f": [["_fall1", 0.4], ["_fall0", 0.4]], "at": []},
	"ram": {"f": [["_s0", 0.62], ["_a", 0.24]], "at": [0.62]},
	"vent": {"f": [["_v", 2.2]], "at": []},
}
const STEP_L := {"warden": 9.0, "tick": 7.0, "breaker": 12.0}      # how far one frame of its walk goes
const PACK := 3
const SHUT := 0.1                # share of a shot that gets through the doors, and of a blast
const SHUT_BLAST := 0.6
const CORE := 1.7                # the core, from in front with the doors open
const CORE_ARC := 1.05
const VENT := 2.2                # the vents, from behind while they glow
const HIDE := 0.55               # a breaker's front
const FIRE_R := 330.0
const HOP_R := 88.0
const HOP_Z := 20.0
const FUSE := 1.25               # a tick on you, and one that missed
const MISSED := 0.55
const CHAIN := 0.11
const POP := 44.0
const POP_FOE := 26.0            # what one does to the other robots
const LINE_R := [60.0, 250.0]    # how far apart a pair can string it
const LINE_W := 12.0
const LINE_PACE := 40.0
const LINE_TICK := 0.35
const LINE_CD := 2.6
const MEND_R := 520.0
const SMASH := 26.0
const BLUE := Color(0.35, 0.8, 1.0)
const AMBER := Color(1.0, 0.72, 0.3)

var s                            # the scene
var rng := RandomNumberGenerator.new()
var told := false                # you were told how to shake a tick off

func _init(scene):
	s = scene

# ----------------------------------------------------------------- who is who

func kind(e: Dictionary) -> String:
	if not e.has("bot"):
		_pick(e)
	return e.bot

func _pick(e: Dictionary):
	e.bot = ""
	if str(s.mission.get("foe", "")) != FOE or e.has("model") or e.has("outfit") or e.get("vip", false) or e.get("rival", false) or not str(e.role) in ["", "heavy"]:
		return
	var tier: int = s.tier_n()
	rng.seed = hash([int(s.mission.get("seed", 1)), int(e.n), 0x20b07])
	if e.boss or str(e.role) == "heavy" and tier >= 2:
		become(e, "breaker")
		return
	var r := rng.randf()
	var mix: Dictionary = MIX[clampi(tier, 0, 5)]
	for k in mix:
		if r < float(mix[k]):
			if k == "arc":
				_pair(e)
			elif k == "mender" and _any(e, "mender"):
				break                # one to a room
			else:
				become(e, k)
			if e.bot != "":
				return
			break
		r -= float(mix[k])
	become(e, "warden")

func _any(e: Dictionary, k: String) -> bool:
	return s.enemies.any(func(o): return str(o.get("bot", "")) == k and int(o.room) == int(e.room))

## It takes another in its room for a partner; alone it is something else.
func _pair(e: Dictionary):
	for o in s.enemies:
		if not is_same(o, e) and not o.has("bot") and not o.dead and int(o.room) == int(e.room) and str(o.role) == "" and not o.boss and not o.has("model"):
			become(e, "arc")
			become(o, "arc")
			e.mate = int(o.n)
			o.mate = int(e.n)
			return

## Turn a freshly spawned enemy into one of them. Whatever the scene did to
## its health or damage carries over.
func become(e: Dictionary, k: String):
	var d: Dictionary = KINDS[k]
	var was: Dictionary = s.ROLES.get(str(e.role), {})
	e.bot = k
	var hp: float = float(d.hp) / (float(s.foe.hp) * float(was.get("hp", 1.0)))
	e.hp = float(e.hp) * hp
	e.max_hp = float(e.max_hp) * hp
	e.dmg = float(e.dmg) * float(d.dmg) / (float(s.foe.dmg) * float(was.get("dmg", 1.0)))
	e.speed = float(e.speed) * float(d.speed) / (float(s.foe.speed) * float(was.get("speed", 1.0)))
	e.next = rng.randf_range(0.3, 1.2)
	e.role = ""
	e.ranged = k in ["warden", "arc"]
	if k == "tick" and not e.get("bare", false):
		for i in range(PACK - 1):
			var p: Vector2 = s.clear_spot(e.p + Vector2.from_angle(i * PI + float(e.face)) * 18.0)
			var n: Dictionary = s.spawn_enemy(p if s.los(e.p, p) else e.p, int(e.room), "")
			n.bare = true
			n.state = e.state
			become(n, "tick")
		e.bare = true                # nothing on a mine worth having

func title(e: Dictionary) -> String:
	return str(KINDS[e.bot].name) if str(e.get("bot", "")) != "" else ""

func mate(e: Dictionary) -> Dictionary:
	if e.has("mate"):
		for o in s.enemies:
			if int(o.n) == int(e.mate):
				return o
	return {}

# -------------------------------------------------------------------- a turn

func _go(e: Dictionary, mv: String):
	e.rmv = mv
	e.mt = 0.0
	e.hits = 0

func _stop(e: Dictionary):
	e.erase("rmv")
	e.z = 0.0

static func length(mv: String) -> float:
	return (MOVES[mv].f as Array).reduce(func(a, f): return a + float(f[1]), 0.0)

func act(e: Dictionary, tg: Dictionary, sp: float, dt: float) -> bool:
	var k := kind(e)
	if k == "":
		return false
	e.next = float(e.next) - dt
	var see := not tg.is_empty()
	var tp: Vector2 = tg.p if see else s.quarry(e)
	var d: Vector2 = tp - e.p
	if e.has("fuse"):
		return true                  # it is about to go off (step())
	if e.has("rmv"):
		_move(e, tg, d, dt)
		return true
	var l := d.length()
	match k:
		"warden":
			if see and l < FIRE_R and float(e.next) <= 0.0:
				_go(e, "open")
				_sound("clamp", e.p)
			elif see and l < 190.0:
				e.face = s.turn(float(e.face), d.angle(), dt)
			else:
				s.chase(e, tp, sp, dt, see)
				if see:
					e.face = s.turn(float(e.face), d.angle(), dt)
		"tick":
			if see and l < HOP_R and float(e.next) <= 0.0:
				_go(e, "gather")
				_sound("tick", e.p, 0.0)
			else:
				var go := tp         # never in a line: each has its own way round
				if see and l > 60.0:
					go = tp - d.normalized().rotated((float(int(e.n) % 5) - 2.0) * 0.4) * minf(l * 0.6, 80.0)
					if not s.los(e.p, go) or s.blocked(go, 5.0):
						go = tp
				s.chase(e, go, sp, dt, see)
		"arc":
			_arc(e, see, tp, sp, dt)
		"mender":
			_mender(e, see, d, sp, dt)
		"breaker":
			s.chase(e, tp, sp, dt, see)
			if see:
				e.face = s.turn(float(e.face), d.angle(), dt, 3.0)
			if see and float(e.next) <= 0.0 and absf(angle_difference(float(e.face), d.angle())) < 0.6 \
					and (l < 52.0 or l < 260.0 and _cover_at(e.p + d.normalized() * 34.0, SMASH) >= 0):
				_go(e, "ram")
				_sound("pump", e.p)
	return true

## The two of a pair stand either side of whoever they are after. One left
## alone comes in close.
func _arc(e: Dictionary, see: bool, tp: Vector2, sp: float, dt: float):
	var m := mate(e)
	if m.is_empty() or m.dead:
		if see and e.p.distance_to(tp) < 58.0 and float(e.next) <= 0.0:
			_go(e, "zap")
			_sound("ab_ready", e.p)
		else:
			s.chase(e, tp, sp, dt, see)
		return
	if str(m.state) == "patrol":
		m.state = "fight"
	var gap: float = e.p.distance_to(m.p)
	var mid: Vector2 = (e.p + m.p) * 0.5
	if see and float(e.next) <= 0.0 and float(m.next) <= 0.0 and not m.has("rmv") and _able(m) and gap > float(LINE_R[0]) and gap < float(LINE_R[1]) \
			and mid.distance_to(tp) < 190.0 and s.los(e.p, m.p):
		_go(e, "charge")
		_go(m, "charge")
		_sound("ab_lance_charge", mid)
		return
	# its own side of them: the one it is on already
	var side: Vector2 = (tp - mid).normalized().orthogonal() if tp.distance_to(mid) > 8.0 else (e.p - m.p).normalized()
	if side.dot(e.p - m.p) < 0.0 or gap < 4.0 and int(e.n) < int(m.n):
		side = -side
	var go: Vector2 = tp + side * 76.0 - (tp - mid).normalized() * 46.0
	if not s.los(tp, go) or s.blocked(go, 6.0):
		go = tp
	s.chase(e, go, sp, dt, see)

func _able(e: Dictionary) -> bool:
	return not e.dead and float(e.get("stagger", 0.0)) <= 0.0 and float(e.get("shocked", 0.0)) <= 0.0

func _mender(e: Dictionary, see: bool, d: Vector2, sp: float, dt: float):
	var best := {}
	var bd := MEND_R
	for o in s.enemies:
		if o.dead and str(o.get("bot", "")) in ["warden", "arc", "breaker"] and not o.get("mended", false) and not o.has("rising") and o.p.distance_to(e.p) < bd:
			best = o
			bd = o.p.distance_to(e.p)
	if not best.is_empty() and float(e.next) <= 0.0:
		if bd < 30.0:
			e.job = int(best.n)
			e.face = ((best.p as Vector2) - e.p).angle()
			_go(e, "mend")
			_sound("gun_weld", e.p)
		else:
			s.chase(e, best.p, sp, dt, false)
		return
	var l := d.length()
	if see and l < 170.0:            # nothing to fight with: it keeps away from you
		var away: Vector2 = s.clear_spot(e.p - d.normalized() * 80.0)
		if s.los(e.p, away):
			s.walk_to(e, away, sp * 0.7, dt)
	elif not see and l > 260.0:
		s.chase(e, e.p + d, sp * 0.7, dt, false)
	if not e.moving:
		e.face = s.turn(float(e.face), d.angle(), dt)

## Along the move it is in: its blows, and on to what follows it.
func _move(e: Dictionary, tg: Dictionary, d: Vector2, dt: float):
	var mv := str(e.rmv)
	e.mt = float(e.mt) + dt
	var at: Array = MOVES[mv].at
	match mv:
		"hop":
			e.z = sin(PI * clampf(float(e.mt) / length("hop"), 0.0, 1.0)) * HOP_Z
			e.p = s.fly(e.p, (e.dash as Vector2) * dt)
		"open", "burst":
			if not tg.is_empty():
				e.face = s.turn(float(e.face), d.angle(), dt, 2.2)
		"charge", "live":
			_line(e, d, dt)
			if not e.has("rmv"):
				return
		"ram":
			if int(e.hits) == 0:
				e.face = s.turn(float(e.face), d.angle(), dt, 1.6)
	while int(e.hits) < at.size() and float(e.mt) >= float(at[int(e.hits)]):
		e.hits = int(e.hits) + 1
		_blow(e, mv, tg)
	if float(e.mt) < length(mv):
		return
	match mv:
		"open":
			_go(e, "burst")
		"burst":
			_go(e, "spent")
		"spent":
			_stop(e)
			e.next = rng.randf_range(1.0, 1.9)
			_sound("clamp", e.p, -8.0)
		"gather":
			_go(e, "hop")
			var to := d.limit_length(HOP_R)
			e.dash = to / length("hop")
			e.face = to.angle()
		"hop":
			_stop(e)
			e.p = s.clear_spot(e.p)
			var on_you: bool = not tg.is_empty() and tg.ally == null and not tg.get("vip", false) and not tg.has("foe") and not tg.has("beast")
			if on_you and s.player.p.distance_to(e.p) < 20.0 and float(s.player.roll) <= 0.0:
				e.on = rng.randf() * TAU       # where on you it sits
				e.fuse = FUSE
				if not told:
					told = true
					s.g.notify("A tick is on you: roll to throw it off", Color("#ffb45a"))
			else:
				e.fuse = MISSED
			_sound("ab_mine", e.p)
		"charge":
			_go(e, "live")
			_sound("ab_arc", e.p)
		"live":
			_stop(e)
			e.next = LINE_CD
		"ram":
			_go(e, "vent")
			_sound("overheat", e.p)
		"vent":
			_stop(e)
			e.next = 0.8
		"mend":
			_stop(e)
			e.next = 2.5
		_:
			_stop(e)

## The lightning of a pair: it lasts while both stand and see each other, and
## they carry it towards you.
func _line(e: Dictionary, d: Vector2, dt: float):
	var m := mate(e)
	if m.is_empty() or not _able(m) or str(m.get("rmv", "")) != str(e.rmv) and not str(m.get("rmv", "")) in ["charge", "live"] or not s.los(e.p, m.p):
		_stop(e)
		e.next = LINE_CD * 0.6
		return
	e.face = s.turn(float(e.face), d.angle(), dt)
	if str(e.rmv) != "live":
		return
	var along: Vector2 = (m.p - e.p).normalized()
	var off := (d - along * d.dot(along)) * (1.0 if e.p.distance_to(m.p) > 4.0 else 0.0)
	if off.length() > 3.0:
		var was: Vector2 = e.p
		e.p = s.move(e.p, off.normalized() * LINE_PACE * dt, 6.0)
		e.walk = float(e.walk) + e.p.distance_to(was)
		e.moving = e.p.distance_to(was) > 0.01
	if int(e.n) < int(m.n):          # one of the two does the hurting
		e.jolt = float(e.get("jolt", 0.0)) - dt
		if float(e.jolt) <= 0.0:
			e.jolt = LINE_TICK
			_jolt(e, m.p)

func _near_line(p: Vector2, a: Vector2, b: Vector2) -> bool:
	return Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < LINE_W

func _jolt(e: Dictionary, to: Vector2):
	var mid: Vector2 = (e.p + to) * 0.5
	if _near_line(s.player.p, e.p, to) and float(s.player.roll) <= 0.0:
		s.hurt_player(float(e.dmg), mid, true)
		_sound("foot_ward", s.player.p, 0.0)
	for a in s.allies:
		if not a.down and _near_line(a.p, e.p, to):
			s.hurt_ally(a, float(e.dmg), mid)
	if not s.vip.is_empty() and not s.vip.dead and _near_line(s.vip.p, e.p, to):
		s.hurt_vip(float(e.dmg) * 0.6, mid)

func _blow(e: Dictionary, mv: String, tg: Dictionary):
	match mv:
		"burst":
			var side := 1.0 if int(e.hits) % 2 == 0 else -1.0
			var f := Vector2.from_angle(float(e.face))
			var a: float = float(e.face) + rng.randf_range(-1.0, 1.0) * float(s.td().spread) * 1.1
			var from: Vector2 = e.p + f * 20.0 + f.orthogonal() * 9.0 * side
			if not s.los(e.p, from):
				from = e.p + f * 8.0
			var speed: float = s.BULLET_SPEED * 0.62
			var b := {"p": from, "v": Vector2.from_angle(a) * speed, "dmg": float(e.dmg), "player": false, "life": FIRE_R * 1.2 / speed, "col": Color("#ffb03a")}
			if not s.twist.get("rivals", []).is_empty():
				b.rv = false
				b.from = e.p
			s.bullets.append(b)
			s.feel.other_shot(e, a, "lmg", Color("#ffb03a"))
		"zap":
			_sound("ab_arc", e.p)
			s.brood._strike(e, tg, 1.4, 72.0, 1.2)
		"mend":
			for o in s.enemies:
				if int(o.n) == int(e.job) and o.dead:
					revive(o)
		"ram":
			_sound("slam", e.p, 0.0)
			var at: Vector2 = e.p + Vector2.from_angle(float(e.face)) * 34.0
			s.acts.smoke(at, 4.0, 1.0, true)
			smash(at, SMASH)
			if s.player.p.distance_to(e.p) < 220.0:
				s.shake = maxf(float(s.shake), 0.5)
			if s.brood._strike(e, tg, 1.0, 58.0, 0.7) and tg.ally == null and not tg.get("vip", false) and not tg.has("foe") and not tg.has("beast") and float(s.player.roll) <= 0.0:
				for i in range(7):
					s.player.p = s.move(s.player.p, Vector2.from_angle(float(e.face)) * 5.0, 7.0)

func _sound(n: String, p: Vector2, near_db := -5.0):
	s.feel.sound(n, s.feel.far_db(p, near_db))

# ---------------------------------------------------------- cover knocked flat

func _cover_at(p: Vector2, r: float) -> int:
	for i in range(s.covers.size()):
		var c: Rect2 = s.covers[i]
		if p.distance_to(p.clamp(c.position, c.end)) < r and not _kept(c):
			return i
	return -1

## Your cargo stacks are left alone, and what a settlement or convoy job has
## put down has its own health (planets/field_jobs.gd).
func _kept(c: Rect2) -> bool:
	var hub = s.get("street")
	if hub != null and hub.get("things") != null and hub.things.any(func(th): return c.grow(4.0).has_point(th.p)):
		return true
	return s.cargo.any(func(cg): return not cg.gone and c.has_point(cg.p))

## Knocks down the cover within r of p, for good. Says how many pieces.
func smash(p: Vector2, r: float) -> int:
	var n := 0
	while true:
		var i := _cover_at(p, r)
		if i < 0:
			return n
		n += 1
		var c: Rect2 = s.covers[i]
		s.covers.remove_at(i)
		s.props = s.props.filter(func(pr): return not c.grow(3.0).has_point(pr[1]) or not s.sdepth == null and s.sdepth._is_wall(str(pr[0])) or str(pr[0]).begins_with("vx_int_hull") or str(pr[0]).begins_with("vx_int_wall"))
		_open_nav(c)
		var mid := c.get_center()
		s.acts.smoke(mid, 5.0, 1.3, true)
		s.acts.chips(mid, (mid - p).normalized() if mid.distance_to(p) > 1.0 else Vector2.RIGHT, 9, 9.0, "vx_act_plate")
		for k in range(4):
			s.acts.bit("", mid, 12.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 90.0), rng.randf_range(50.0, 110.0), 1.6, 0.6, "vx_fx_plate_%d" % k)
		_sound("crunch", mid, 0.0)
	return n

## People may walk where it stood.
func _open_nav(c: Rect2):
	if s.ship_mode:
		return
	for a in [s.astar, s.walk_astar]:
		if a == null:
			continue
		var lo: Vector2i = Vector2i(c.position / s.T) - Vector2i.ONE
		var hi: Vector2i = Vector2i(c.end / s.T) + Vector2i.ONE
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				var q := Vector2i(x, y)
				if not a.region.has_point(q) or not a.is_point_solid(q) or not s.tiles.has(q):
					continue
				var cell: Rect2 = Rect2(Vector2(q) * s.T, Vector2(s.T, s.T)).grow(-3.0)
				if not (s.solids + s.covers).any(func(b): return (b as Rect2).intersects(cell)):
					a.set_point_solid(q, false)

# ------------------------------------------------------- hits, wrecks, repairs

## Are a warden's doors open?
func open(e: Dictionary) -> bool:
	return str(e.get("rmv", "")) in ["burst", "spent"] or not _able(e) or float(e.get("frozen", 0.0)) > 0.0

func hurt(e: Dictionary, dmg: float, from: Vector2, blast: bool) -> float:
	var off := absf(angle_difference(float(e.get("face", 0.0)), (from - e.p).angle()))
	match str(e.get("bot", "")):
		"warden":
			if open(e):
				return dmg * (CORE if off < CORE_ARC and not blast else 1.0 if blast else 0.45)
			if not blast:
				s.sparks.append({"p": e.p + (from - e.p).normalized() * 11.0, "t": 0.15, "col": Color(1.0, 0.85, 0.5)})
			return dmg * (SHUT_BLAST if blast else SHUT)
		"breaker":
			if blast:
				return dmg
			if str(e.get("rmv", "")) == "vent" and off > 1.6:
				return dmg * VENT
			return dmg * (HIDE if off < 1.3 else 1.0)
	return dmg

func lost(e: Dictionary):
	var k := str(e.get("bot", ""))
	if k == "":
		return
	if k != "tick":
		s.acts.smoke(e.p, 14.0, 1.0)
		e.wreck_t = s.t
		return
	s.booms.append({"p": e.p, "r": POP * 0.9, "t": 0.0, "a": rng.randf() * TAU})
	_sound("ab_mine_blast", e.p, -2.0)
	if s.player.p.distance_to(e.p) < 160.0:
		s.shake = maxf(float(s.shake), 0.35)
	for o in s.enemies.duplicate():
		if o.dead or is_same(o, e) or o.p.distance_to(e.p) > POP:
			continue
		if str(o.get("bot", "")) == "tick":
			o.fuse = minf(float(o.get("fuse", 9.0)), CHAIN + rng.randf() * 0.08)
		else:
			s.hurt_enemy(o, POP_FOE * float(s.td().hp), e.p, true, true)
	s.brood._wet(e.p, POP, float(e.dmg))

## Back on its feet at half strength, once. What it dropped goes with it.
func revive(e: Dictionary):
	e.mended = true
	var n := "vx_rb_" + str(e.bot)
	for f in s.acts.fallen:
		if str(f.n) == n and (f.p as Vector2).distance_to(e.p) < 90.0:
			e.p = f.p
			s.acts.fallen.erase(f)
			break
	e.p = s.clear_spot(e.p)
	e.kept = []
	for dr in s.drops:
		if dr.get("wreck", -1) == int(e.n):
			e.kept = dr.items
			s.drops.erase(dr)
			break
	e.dead = false
	e.hp = float(e.max_hp) * 0.5
	e.state = "fight"
	e.next = 0.8
	for k in ["stagger", "shocked", "snipe"]:
		e[k] = 0.0
	_go(e, "rise")
	_sound("ab_repair", e.p, 0.0)

## What is on a wreck worth taking.
func loot() -> Array:
	var its: Array = []
	if s.rng.randf() < 0.4:
		its.append({"k": "chip", "n": s.rng.randi_range(1, 2)})
	if s.rng.randf() < 0.45:
		its.append({"k": "cell", "n": 1})
	if s.rng.randf() < 0.5:          # rounds fed to its guns
		its.append({"k": "mag:" + s.loot_mag_gun(), "n": 1})
	return its

func step(dt: float):
	for e in s.enemies.duplicate():
		if str(e.get("bot", "")) == "":
			continue
		if e.has("rmv") and (e.dead or not _able(e)):
			if str(e.rmv) == "hop":
				e.p = s.clear_spot(e.p)
			_stop(e)
		if e.dead or not e.has("fuse"):
			continue
		if e.has("on"):
			e.p = s.player.p + Vector2.from_angle(float(e.on)) * 5.0
			e.z = 13.0
			if float(s.player.roll) > 0.0:       # you shook it off
				e.erase("on")
				e.z = 0.0
				e.p = s.clear_spot(s.player.p + Vector2.from_angle(rng.randf() * TAU) * 14.0)
				e.fuse = maxf(MISSED, float(e.fuse))
		e.fuse = float(e.fuse) - dt
		if float(e.fuse) <= 0.0:
			e.z = 0.0
			s.hurt_enemy(e, float(e.max_hp) * 40.0, e.p, true, false)

# ------------------------------------------------------------------- drawing

## The frame an enemy is in.
func frame(e: Dictionary) -> String:
	var walk := posmod(int(float(e.walk) / float(STEP_L.get(e.bot, 10.0))), 4)
	if e.has("fuse"):
		return "_r"
	if e.has("rmv"):
		if e.rmv == "live" and e.moving:
			return "_a%d" % walk
		var u := float(e.mt)
		for f in MOVES[str(e.rmv)].f:
			u -= float(f[1])
			if u < 0.0:
				return str(f[0])
	if e.bot == "warden" and not _able(e):
		return "_o"
	return "_w%d" % walk if e.moving else ""

## Draws it, and says so; false for anyone who is not one of them.
func draw(v, e: Dictionary, z: float, tn: Color) -> bool:
	var k := kind(e)
	if k == "":
		return false
	var f := frame(e)
	var up := float(e.get("z", 0.0))
	var p: Vector2 = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2) * (0.3 if k == "breaker" else 0.6)
	tn.b = maxf(tn.b, 0.16)          # pale paint: seen in a dark room, however many stand together
	v.put("vx_rb_" + k + f, p, float(e.face), 1.0, tn, z + up, e.p.y + 0.1 + up)
	var front: Vector2 = e.p + Vector2.from_angle(float(e.face)) * 14.0 + Vector2(0, 20.0)
	match k:
		"warden":
			if f in ["_o", "_a"]:
				v.add_light(front, z + 26.0, 95.0 if f == "_a" else 70.0, AMBER, 1.6 if f == "_a" else 1.1)
			else:
				v.add_light(front, z + 34.0, 62.0, AMBER, 0.7)
		"tick":
			if e.has("fuse"):
				var fast := 26.0 if float(e.fuse) < 0.5 else 14.0
				v.add_light(e.p, z + up + 10.0, 52.0, Color(1.0, 0.15, 0.1), 1.6 if sin(s.t * fast) > 0.0 else 0.4)
			else:
				v.add_light(e.p + Vector2(0, 5.0), z + up + 12.0, 34.0, AMBER, 0.8)
		"arc":
			v.add_light(front, z + 38.0, 90.0 if f.begins_with("_a") else 62.0, BLUE if e.has("rmv") else AMBER, 1.3 if e.has("rmv") else 0.8)
		"mender":
			v.add_light(front, z + 16.0, 60.0, BLUE if str(e.get("rmv", "")) == "mend" else AMBER, 1.0 + 0.6 * float(str(e.get("rmv", "")) == "mend") * sin(s.t * 40.0))
		"breaker":
			if f == "_v":
				v.add_light(e.p - Vector2.from_angle(float(e.face)) * 14.0, z + 24.0, 100.0, Color(1.0, 0.45, 0.12), 1.7)
			else:
				v.add_light(front, z + 34.0, 74.0, AMBER, 0.8)
	return true

## Lightning, welding sparks and a vent's steam.
func draw_bits(v):
	for e in s.enemies:
		if e.dead or str(e.get("bot", "")) == "" or not e.has("rmv"):
			continue
		var z: float = s.ground_lift(e.p)
		var beat := int(s.t * 18.0)
		match str(e.rmv):
			"charge", "live":
				var m := mate(e)
				if m.is_empty() or int(e.n) > int(m.n) or not m.has("rmv"):
					continue
				var live: bool = str(e.rmv) == "live"
				var zb: float = s.ground_lift(m.p)
				for h in ([18.0, 34.0] if live else [38.0]):
					Energy.bolt(v, e.p, m.p, v.energy(BLUE, 0.2), beat * 7 + int(h), 0.42 if live else 0.2, z + h, 0.0, null, zb + h)
				if live:
					for u in [0.2, 0.5, 0.8]:
						v.add_light((e.p as Vector2).lerp(m.p, u), z + 22.0, 80.0, BLUE, 1.2 + 0.4 * sin(s.t * 50.0 + u * 9.0))
			"zap":
				if frame(e) == "_a":
					var a := float(e.face)
					for i in range(3):
						Energy.bolt(v, e.p, e.p + Vector2.from_angle(a + (i - 1) * 0.35) * 62.0, v.energy(BLUE, 0.2), beat + i * 5, 0.5, z + 34.0, 4.0, null, z + 12.0)
			"mend":
				if beat % 2 == 0:
					Energy.bolt(v, e.p + Vector2.from_angle(float(e.face)) * 20.0, e.p + Vector2.from_angle(float(e.face)) * 28.0 + Vector2(sin(beat * 3.0), cos(beat * 5.0)) * 6.0, v.energy(BLUE, 0.3), beat, 0.25, z + 9.0, 0.0, null, z + 3.0)
