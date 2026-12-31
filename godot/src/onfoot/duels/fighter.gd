extends RefCounted
## What the bosses built on body.gd share (ivy.gd, dax.gd, keeper.gd, vale.gd,
## greenwing.gd, marshal.gd, king.gd, malo.gd, vesna.gd, thorn.gd, warden.gd,
## holt.gd): their
## pose and the springs over it, feet that stay where they are put, cloth that
## hangs and lags, things to hide behind that break, blows marked on the floor
## before they land, and rings that run out over it. duel.gd runs the fight and
## says what a moveset has to have; each boss's file holds only what is theirs.

const Body := preload("res://src/onfoot/duels/body.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Blasts := preload("res://src/art/blasts.gd")
const Energy := preload("res://src/art/energy.gd")
const VOX := 1.5
const SPRING := {"z": [170.0, 12.0], "lean": [140.0, 10.0], "side": [120.0, 9.0], "turn": [150.0, 11.0], "nod": [150.0, 9.0]}
const POOL_IN := 0.35            # s before a pool bites
const SOFT := ["stun", "vent", "winded", "gorged", "kneel", "cough", "fuse"]      # poses you breathe hard in

var d                            # duel.gd
var s
var book := {}                   # this boss's own script constants
var spec := {}
var gate := ""                   # one tile of what shuts you in
var col := Color("#ff9a5a")      # their voice
var pushed := Vector2.ZERO
var q := {}                      # the pose they are in
var from := {}                   # ... and were in when this move began
var off := {}                    # springs over it: {k: [how far, how fast]}
var feet: Array = []
var lift: Array = [{}, {}]
var stride := 0.20               # s a step takes
var hop := 6.0
var stand: Array = []            # what stands in the arena: [model, p, a] and maybe a scale
var decals: Array = []           # ... and lies flat on its floor
var blocks: Array = []           # {p, r: Rect2, up, t, m, mx, a}: cover that can be broken
var marks: Array = []            # {p, r, t, T, dmg, push, k}: lands on the floor when t reaches T
var bars: Array = []             # {p, a, far, w, t, T, dmg, push, k}: a line that strikes all along it when t reaches T
var rings: Array = []            # {p, r, v, w, R, dmg, hit}
var pools: Array = []            # {p, r, t, T, dmg}: ground that hurts to stand on until t reaches T
var pool_cd := 0.0
var jump_ := {}                  # {a, b, t, T, h}: they are in the air on their way to b
var bits: Array = []             # loose parts in the air: {m, p, v, a, w, t}
var chains: Array = []           # cloth: {on, at, out, len, n: [models], p: [Vector3], v: [Vector3]}
var trail: Array = []            # where the blade has been: [Vector3, s left]
var run := {}                    # a rush it is in
var shown := "rest"
var o := {}
var gone := -1.0                 # s since they fell
var dt_ := 0.0
var glint := 0.0
var cued := -1                   # the last stage whose HOW you were told

func _init(duel):
	d = duel
	s = duel.s
	book = get_script().get_script_constant_map()
	spec = book.SPEC
	q = _named("rest")
	from = q.duplicate()
	for k in SPRING:
		off[k] = [0.0, 0.0]

func sound(n: String, db := 0.0, pitch := 0.0):
	d.g.audio.play(n, Vector2.ZERO, db, pitch)

func rnd(a: float, b: float) -> float:
	return d.rng.randf_range(a, b)

func fwd() -> Vector2:
	return Vector2.from_angle(d.yaw)

# ------------------------------------------------------------------ the room

func block(p: Vector2, size: Vector2, m: String, mx: String, a := 0.0):
	var bl := {"p": p, "r": Rect2(p - size * 0.5, size), "up": true, "t": 9.0, "m": m, "mx": mx, "a": a}
	blocks.append(bl)
	s.solids.append(bl.r)

func smash(bl: Dictionary, db := 0.0):
	if not bl.up:
		return
	bl.up = false
	bl.t = 0.0
	s.solids.erase(bl.r)
	sound("break_big", db)
	s.shake = maxf(s.shake, 0.6)
	for i in range(8):
		var a := Vector2.from_angle(TAU * i / 8.0)
		s.acts.smoke(bl.p + a * 12.0, rnd(4.0, 24.0), 1.1, true)
		s.acts.chips(bl.p, a, 2, 18.0, "vx_act_stone", 1.4)
	d._ways()

## Breaks whatever stands within r of c.
func smash_near(c: Vector2, r: float):
	for bl in blocks:
		if bl.up and Rect2(bl.r).grow(r).has_point(c):
			smash(bl)

## Is there room for something here: on the floor, off the doors and walls?
func room_for(p: Vector2, clear := 40.0) -> bool:
	if not (d.box as Rect2).grow(-22.0).has_point(p):
		return false
	for dc in d.ways:
		if ((Vector2(dc) + Vector2(0.5, 0.5)) * s.T).distance_to(p) < s.T * 3.0:
			return false
	for bl in blocks:
		if (bl.p as Vector2).distance_to(p) < clear:
			return false
	return true

# ------------------------------------------------------- what duel.gd asks

func away() -> bool:
	return false

func light(lc: Array, _p: Vector2) -> Array:
	return lc

## How much of the night's own light is left out here, 0..1 (surface.gd).
func dusk() -> float:
	return 1.0

## Is a new stage free to start, once its turn is over?
func ready() -> bool:
	return true

func showing() -> String:
	return ""

func took(_dmg: float):
	pass

# what duel.gd asks of the ones with TARGETS

func aim_set(n: int) -> Array:
	return book.TARGETS[n]

func spot_of(_k: String) -> Vector3:
	return Vector3(d.at.x, d.at.y, 30.0)

func bared(_k: String) -> bool:
	return false

func broke(_k: String):
	kick({"lean": -1.6, "side": 1.2})

## Can they play this order (SEQS) just now?
func may(_q: Dictionary) -> bool:
	return true

## You rolled through one at the last moment.
func slipped():
	pass

## A shot of yours, on its way to np. True: something of theirs in the room
## stopped it.
func touched(_q: Dictionary, _np: Vector2) -> bool:
	return false

## ... and a blast.
func blown(_p: Vector2, _r: float, _dmg: float):
	pass

## Everything that could be them, for a thumb's aim: [{p}].
func decoys() -> Array:
	return []

## The first standing thing a shot from a to b runs into, or nothing.
func cover_on(a: Vector2, b: Vector2, wide := 2.0) -> Dictionary:
	var n := maxi(1, int(a.distance_to(b) / 4.0))
	for i in range(n + 1):
		for bl in blocks:
			if bl.up and Rect2(bl.r).grow(wide).has_point(a.lerp(b, float(i) / n)):
				return bl
	return {}

## How strongly one of the blocks glows gold.
func block_gold(_bl: Dictionary) -> float:
	return 0.0

## What a stage is about, told once (HOW).
func _how():
	var all: Array = book.get("HOW", [])
	if d.ph == "fight" and cued < d.phase and d.pt > 1.0 and d.phase < all.size():
		cued = d.phase
		d.g.notify(str(all[d.phase]), Color("#8fe07a"))

func post() -> Vector2:
	return Vector2.INF

## Shadows of what they brought with them (only on a planet).
func shade_more():
	pass

func dust_col() -> Color:
	return Color(0.80, 0.74, 0.66)

## The last sign before a held blow: a glint, a dip, a sound. Always these.
func sign_():
	glint = duel_tell()
	kick({"z": -22.0, "lean": 0.8})
	sound("foot_whizz", 2.0, 0.6)

func duel_tell() -> float:
	return float(d.TELL)

## The end of what they hold, where a glint shows.
func edge_at() -> Vector3:
	return (o.ha_r as Vector3) + (o.hd as Vector3) * float(book.get("TIP", 15.0)) * VOX

func start_at() -> Vector2:
	return (d.box as Rect2).get_center() + Vector2(0, -s.T * 2.2)

func reset():
	gone = -1.0
	marks = []
	bars = []
	rings = []
	pools = []
	jump_ = {}
	trail = []
	run = {}
	pushed = Vector2.ZERO
	for bl in blocks:
		if not bl.up:
			bl.up = true
			s.solids.append(bl.r)
	d.at = start_at()
	d.yaw = (s.player.p - d.at).angle()
	feet = []
	chains = chains.map(func(c): c.p = []; return c)
	show_("rest")

func halt():
	run = {}
	jump_ = {}
	marks = []
	bars = []
	rings = []

func turned(n: int):
	halt()
	show_("rage")
	kick({"z": 40.0, "lean": -2.0})
	s.shake = 0.7
	d.shove(d.at, 120.0 if d.to_you().length() < 100.0 else 0.0)
	d.g.comms.say(str(d.e.name), "", str(book.SAY[n - 1]), col, true, true)

func over():
	halt()
	gone = 0.0
	from = q.duplicate()
	s.shake = 1.0

func begin(_n: String):
	run = {}
	from = q.duplicate()

func show_(p: String):
	shown = p

func opening(k: String):
	show_(str(book.OPENS[k].pose))

func closed(_k: String):
	show_("stalk")

func tick(_n: String, _mt: float, _dt: float) -> bool:
	return false

## This move is over, whatever the clock says.
func done():
	run = {}
	d.mv = ""
	d.si += 1

func due(p: Vector2) -> float:
	var t := INF
	for m in marks:
		if p.distance_to(m.p) < float(m.r) + 6.0:
			t = minf(t, float(m.T) - float(m.t))
	for x in bars:
		if in_line(p, x.p, float(x.a), float(x.far), float(x.w) + 2.0):
			t = minf(t, float(x.T) - float(x.t))
	for w in rings:
		var gap: float = p.distance_to(w.p) - float(w.r)
		if not w.hit and gap > -float(w.w):
			t = minf(t, maxf(0.0, gap - float(w.w)) / float(w.v))
	return t

func _hot(p: Vector2) -> bool:
	return pools.any(func(x): return float(x.t) > POOL_IN * 0.5 and (x.p as Vector2).distance_to(p) < float(x.r))

# ----------------------------------------------------------- blows of their own

func mark(p: Vector2, r: float, T: float, dmg: float, k := "", push := 60.0):
	marks.append({"p": p, "r": r, "t": 0.0, "T": T, "dmg": dmg, "k": k, "push": push})

## Where you will be in t seconds, or nearly.
func lead(t: float) -> Vector2:
	var p: Vector2 = s.player.p + (s.player.get("v", Vector2.ZERO) as Vector2) * t
	return p.clamp(d.box.position + Vector2(20, 24), d.box.end - Vector2(20, 14))

func ring(p: Vector2, v: float, R: float, dmg: float):
	rings.append({"p": p, "r": 12.0, "v": v, "w": 9.0, "R": R, "dmg": dmg, "hit": false})

## Ground that burns whoever stands on it, a moment after it lands.
func pool(p: Vector2, r: float, T: float, dmg: float, most := 18):
	if not s.floor_at(p):
		return
	for x in pools:
		if (x.p as Vector2).distance_to(p) < r * 0.5:
			x.t = minf(float(x.t), POOL_IN)
			return
	pools.append({"p": p, "r": r, "t": 0.0, "T": T, "dmg": dmg})
	if pools.size() > most:
		pools.pop_front()

## How much of a pool there is, 0..1.
static func pool_k(x: Dictionary) -> float:
	return clampf(float(x.t) / POOL_IN, 0.0, 1.0) * clampf((float(x.T) - float(x.t)) / 0.6, 0.0, 1.0)

## Up, and down on `to` in T seconds.
func leap(to: Vector2, T: float, h: float):
	if to.distance_to(d.at) > 6.0:
		d.yaw = (to - d.at).angle()
	jump_ = {"a": d.at, "b": to, "t": 0.0, "T": T, "h": h}

func landed_on(_m: Dictionary):
	pass

## Somewhere to land near p, never the far side of a wall.
func clear(p: Vector2) -> Vector2:
	var r: Rect2 = (d.box as Rect2).grow(-18.0)
	p = p.clamp(r.position, r.end)
	var q2: Vector2 = s.clear_spot(p)
	for k in range(1, 12):
		if r.has_point(q2):
			break
		q2 = p.lerp(r.get_center(), k / 12.0)
		if s.blocked(q2, 10.0):
			q2 = Vector2.INF
	return q2 if r.has_point(q2) else r.get_center()

## A line on the floor from p, struck T seconds from now.
func bar(p: Vector2, a: float, far: float, w: float, T: float, dmg: float, k := "", push := 60.0):
	bars.append({"p": p, "a": a, "far": far, "w": w, "t": 0.0, "T": T, "dmg": dmg, "k": k, "push": push})

func barred(_x: Dictionary):
	pass

## How far a line from p gets before a wall or something standing stops it.
func reach_of(p: Vector2, a: float, far: float, through := false) -> float:
	var f := Vector2.from_angle(a)
	var n := int(far / 8.0)
	for i in range(1, n + 1):
		var c := p + f * 8.0 * i
		if not s.floor_at(c):
			return 8.0 * (i - 1)
		if not through:
			for bl in blocks:
				if bl.up and Rect2(bl.r).has_point(c):
					return 8.0 * (i - 1)
	return far

## Are you (p) within w of a line this long?
static func in_line(p: Vector2, a: Vector2, ang: float, far: float, w: float) -> bool:
	var y := p - a
	var f := Vector2.from_angle(ang)
	var x := y.dot(f)
	return x > -6.0 and x < far + 6.0 and absf(y.dot(f.orthogonal())) < w + 5.0

## A blow along that line, all at once: yours, and anyone's with you.
func line_hit(a: Vector2, ang: float, far: float, w: float, dmg: float, push := 60.0) -> bool:
	if d.ph != "fight":
		return false
	for x in s.allies:
		if not x.down and in_line(x.p, a, ang, far, w):
			s.hurt_ally(x, d.bite(dmg), a)
	if not in_line(s.player.p, a, ang, far, w):
		return false
	d.strike(dmg, push, a)
	return true

## What stands in the way of that line first, or nothing.
func struck(p: Vector2, a: float, far: float) -> Dictionary:
	var c := p + Vector2.from_angle(a) * (reach_of(p, a, far) + 10.0)
	for bl in blocks:
		if bl.up and Rect2(bl.r).grow(3.0).has_point(c):
			return bl
	return {}

func bit(m: String, at: Vector3, sp := 70.0):
	var a: float = rnd(0.0, TAU)
	bits.append({"m": m, "p": at, "v": Vector3(cos(a) * sp, sin(a) * sp, rnd(60.0, 130.0)), "a": Vector3(a, 0, 0), "w": Vector3(rnd(-5, 5), rnd(-6, 6), 0), "t": 0.0})

func dust(c: Vector2, r: float, n := 10, stones := true):
	for i in range(n):
		var a := Vector2.from_angle(TAU * i / n)
		s.acts.smoke(c + a * r, 3.0, 0.7, true)
		if stones and i % 2 == 0:
			s.acts.chips(c + a * r * 0.5, a, 2, 4.0, "vx_act_stone", 1.2)

# ------------------------------------------------------------- every frame

func step(dt: float):
	dt_ = dt
	glint = maxf(0.0, glint - dt)
	_how()
	for m in marks.duplicate():
		m.t = float(m.t) + dt
		if float(m.t) >= float(m.T):
			marks.erase(m)
			if float(m.dmg) > 0.0:
				d.scar_disc(m.p, float(m.r))
			landed_on(m)
			if d.ph == "fight" and float(m.dmg) > 0.0:
				if s.player.p.distance_to(m.p) < float(m.r) + 5.0:
					d.strike(float(m.dmg), float(m.push), m.p)
				for a in s.allies:
					if not a.down and (a.p as Vector2).distance_to(m.p) < float(m.r):
						s.hurt_ally(a, d.bite(float(m.dmg)), m.p)
	for x in bars.duplicate():
		x.t = float(x.t) + dt
		if float(x.t) >= float(x.T):
			bars.erase(x)
			d.scar_line(x.p, float(x.a), float(x.far), float(x.w))
			barred(x)
			line_hit(x.p, float(x.a), float(x.far), float(x.w), float(x.dmg), float(x.push))
	for w in rings:
		w.r = float(w.r) + float(w.v) * dt
		if d.learn and fmod(float(w.r), 26.0) < float(w.v) * dt:      # the front of it is dust, thrown along
			for i in range(9):
				var p: Vector2 = (w.p as Vector2) + Vector2.from_angle(TAU * i / 9.0 + float(w.r)) * float(w.r)
				if (d.box as Rect2).has_point(p):
					s.acts.smoke(p, 3.0, 0.7, true)
		if d.ph == "fight" and not w.hit and absf(s.player.p.distance_to(w.p) - float(w.r)) < float(w.w):
			w.hit = true
			d.strike(float(w.dmg), 40.0, w.p)
	rings = rings.filter(func(w): return float(w.r) < float(w.R))
	if not jump_.is_empty():
		jump_.t = float(jump_.t) + dt
		var u := clampf(float(jump_.t) / float(jump_.T), 0.0, 1.0)
		d.at = (jump_.a as Vector2).lerp(jump_.b, u * u * (3.0 - 2.0 * u))
		feet = []
		if u >= 1.0:
			jump_ = {}
	if d.ph in ["fight", "turn"]:
		d.at = (d.at as Vector2).clamp((d.box as Rect2).position + Vector2(6, 6), (d.box as Rect2).end - Vector2(6, 6))
	pool_cd = maxf(0.0, pool_cd - dt)
	for x in pools:
		x.t = float(x.t) + dt
		if d.ph == "fight" and pool_cd <= 0.0 and float(x.t) > POOL_IN and float(s.player.roll) <= 0.0 and (x.p as Vector2).distance_to(s.player.p) < float(x.r):
			pool_cd = 0.45
			d.strike(float(x.dmg), 0.0, s.player.p)
	pools = pools.filter(func(x): return float(x.t) < float(x.T))
	for bl in blocks:
		bl.t = float(bl.t) + dt
	for x in bits:
		x.t = float(x.t) + dt
		if (x.p as Vector3).z > 2.0 or (x.v as Vector3).z > 0.0:
			x.v = (x.v as Vector3) - Vector3(0, 0, 320.0 * dt)
			x.p = (x.p as Vector3) + x.v * dt
			x.a = (x.a as Vector3) + x.w * dt
			if x.p.z <= 2.0 and x.v.z < 0.0:
				x.p.z = 2.0
				x.v = Vector3(x.v.x * 0.5, x.v.y * 0.5, -x.v.z * 0.3) if x.v.z < -50.0 else Vector3.ZERO
				x.w = (x.w as Vector3) * 0.5
	for p in trail:
		p[1] = float(p[1]) - dt
	trail = trail.filter(func(p): return float(p[1]) > 0.0)
	if gone >= 0.0:
		gone += dt
		_pose(dt)

func live(dt: float):
	if d.ph == "wait":
		work(dt)
	_pose(dt)

## What they are at before the fight.
func work(_dt: float):
	show_("rest")

func kick(k: Dictionary):
	for n in k:
		off[n][1] = float(off[n][1]) + float(k[n])

static func _ease(u: float, how: String) -> float:
	return u * u * u if how == "in" else (1.0 - pow(1.0 - u, 3.0) if how == "out" else u * u * (3.0 - 2.0 * u))

func _named(n: String) -> Dictionary:
	return Body.mix(Body.REST, (book.POSES.rest as Dictionary).merged(book.POSES[n], true), 1.0)

func _pose(dt: float):
	if gone >= 0.0:
		if gone < 1.3:
			q = Body.mix(from, _named("knees"), _ease(clampf(gone / 0.5, 0.0, 1.0), ""))
		else:
			q = Body.mix(_named("knees"), _named("dead"), _ease(clampf((gone - 1.3) / 0.55, 0.0, 1.0), "in"))
			if gone - dt < 1.85 and gone >= 1.85:
				s.shake = 0.7
				dust(d.at + fwd() * 20.0, 18.0, 12, false)
				fallen()
	elif d.mv != "":
		var a := from
		var t0 := 0.0
		var set_ := false
		for k in book.MOVES[d.mv].keys:
			if d.mt < float(k[0]):
				q = Body.mix(a, _named(k[1]), _ease((d.mt - t0) / maxf(0.01, float(k[0]) - t0), str(k[2])))
				set_ = true
				break
			a = _named(k[1])
			t0 = float(k[0])
		if not set_:
			q = a
		shown = "stalk"
	else:
		var to := _named(shown)
		if shown in SOFT or shown in ["rest", "stalk", "stuck"]:
			var fast := 5.0 if shown in SOFT else (9.0 if shown == "stuck" else 2.2)
			to.lean = float(to.lean) + 0.035 * sin(float(s.t) * fast)
			to.z = float(to.z) + 0.3 * sin(float(s.t) * fast)
		q = Body.mix(q, to, 1.0 - exp(-dt * (16.0 if shown in ["stun", "rage", "fuse"] else 10.0)))
	for k in SPRING:
		var x: Array = off[k]
		x[1] = float(x[1]) + (-float(x[0]) * float(SPRING[k][0]) - float(x[1]) * float(SPRING[k][1])) * minf(dt, 0.033)
		x[0] = float(x[0]) + float(x[1]) * minf(dt, 0.033)
	var qq := q.duplicate()
	for k in SPRING:
		qq[k] = float(qq[k]) + clampf(float(off[k][0]), -4.0 if k == "z" else -0.6, 4.0 if k == "z" else 0.6)
	if not jump_.is_empty():
		qq.air = maxf(0.0, float(jump_.h) * sin(clampf(float(jump_.t) / float(jump_.T), 0.0, 1.0) * PI))
	shape(qq)
	_walk(dt, qq)
	o = Body.rig(spec, Vector3(d.at.x, d.at.y, 0), d.yaw, qq, feet)
	_cloth(dt)
	posed(dt)

## Last word on a pose before it is drawn (the Gravekeeper, behind his chain).
func shape(_qq: Dictionary):
	pass

## They have come to rest on the floor.
func fallen():
	pass

## The pose is settled: what goes with it (trails, what they carry).
func posed(_dt: float):
	pass

## Feet stay where they were put; one lifts when it is left behind.
func _walk(dt: float, qq: Dictionary):
	var want: Array = Body.home(d.at, d.yaw, qq)
	if feet.is_empty() or absf(float(qq.air)) > 1.0:
		feet = want.duplicate()
		lift = [{}, {}]
		return
	for i in range(2):
		if not lift[i].is_empty():
			var l: Dictionary = lift[i]
			l.t = float(l.t) + dt
			var u := clampf(float(l.t) / float(l.T), 0.0, 1.0)
			l.b = (l.b as Vector3).lerp(want[i], 0.35)
			var p: Vector3 = (l.a as Vector3).lerp(l.b, u * u * (3.0 - 2.0 * u))
			p.z = sin(u * PI) * hop
			feet[i] = p
			if u >= 1.0:
				lift[i] = {}
				if d.e.get("moving", false):
					stepped(i)
		elif (feet[i] as Vector3).distance_to(want[i]) > 11.0 and lift[1 - i].is_empty() or (feet[i] as Vector3).distance_to(want[i]) > 34.0:
			lift[i] = {"a": feet[i], "b": want[i], "t": 0.0, "T": stride}

func stepped(i: int):
	kick({"z": -6.0, "side": 0.25 * (1 if i == 1 else -1)})

# ------------------------------------------------------------------- cloth

## A length of cloth or hair. on: "chest", "hips" or "head"; at: where it
## hangs from, in that part's own voxels; out: which way it falls away.
func hang(on: String, at: Vector3, out: Vector3, l: float, models: Array):
	chains.append({"on": on, "at": at, "out": out, "len": l, "n": models, "p": [], "v": []})

func _cloth(dt: float):
	dt = minf(dt, 0.033)
	for c in chains:
		var w: Basis = o.hdway if c.on == "head" else (o.hway if c.on == "hips" else o.chest)
		var root: Vector3 = o.neck if c.on == "head" else (o.hip if c.on == "hips" else o.waist)
		var a: Vector3 = root + w * (c.at as Vector3) * VOX
		var out: Vector3 = (o.way as Basis) * (c.out as Vector3)
		var l: float = float(c.len) * VOX
		var n: int = c.n.size()
		if c.p.size() != n + 1 or (c.p[0] as Vector3).distance_to(a) > 60.0:
			c.p = [a]
			c.v = [Vector3.ZERO]
			for i in range(n):
				c.p.append((c.p[i] as Vector3) + (Vector3(0, 0, -1) + out * 0.35).normalized() * l)
				c.v.append(Vector3.ZERO)
			c.a = out
			continue
		c.a = out
		c.p[0] = a
		var wind := sin(float(s.t) * 2.3 + float((c.at as Vector3).y)) * 9.0
		for i in range(1, n + 1):
			# down and a little away from the body, but late
			var rest: Vector3 = (c.p[i - 1] as Vector3) + (Vector3(0, 0, -1) + out * (0.42 - 0.08 * i)).normalized() * l
			var v: Vector3 = c.v[i]
			v += ((rest - (c.p[i] as Vector3)) * 90.0 - v * 7.5 + out * wind) * dt
			var p: Vector3 = (c.p[i] as Vector3) + v * dt
			p = (c.p[i - 1] as Vector3) + (p - (c.p[i - 1] as Vector3)).normalized() * l
			var low := 2.0 + float(o.at.z)
			if p.z < low:
				p.z = low
			c.v[i] = ((p - (c.p[i] as Vector3)) / maxf(dt, 0.001)).limit_length(500.0) if dt > 0.0 else v
			c.p[i] = p

func _cloth_parts() -> Array:
	var out: Array = []
	for c in chains:
		for i in range(c.n.size()):
			if c.p.size() <= i + 1:
				break
			var a: Vector3 = c.p[i]
			var b: Vector3 = c.p[i + 1]
			if a.distance_to(b) < 0.5:
				continue
			out.append([str(spec.n) + str(c.n[i]), a, Limbs.aim(b - a, c.a), Vector3(-float(c.len) * 0.5, 0, 2.0), 0.0, a.lerp(b, 0.5)])
	return out

# -------------------------------------------------------------------- draw

## What they carry, for body.gd draw().
func parts() -> Array:
	return []

func torso() -> String:
	return "torso"

func head() -> String:
	return "head"

func sleeves() -> String:
	return ""

func draw(v):
	for x in decals:
		if s.visible_at(x[1], 60.0):
			v.put(x[0], x[1], x[2], 1.0, Color(0, 0, 0, 1), 0.0, -9000.0 + (x[1] as Vector2).y)
	for x in stand:
		if s.visible_at(x[1], 90.0):
			v.put(x[0], x[1], x[2], 1.0, Color(0, 0, 0, 1), 0.0, (x[1] as Vector2).y)
	for bl in blocks:
		if s.visible_at(bl.p, 80.0):
			v.put(bl.m if bl.up else bl.mx, bl.p, bl.a, 1.0, v.gold(block_gold(bl) if bl.up else 0.0), 0.0, (bl.p as Vector2).y - (0.0 if bl.up else 6.0))
	for x in bits:
		var a: Vector3 = x.a
		v.put_limb(x.m, x.p, Basis(Vector3(0, 0, 1), a.x) * Basis(Vector3(0, 1, 0), a.y), Vector3(0, 0, 1.5), 1.0, 0.0, (x.p as Vector3).y, 0.0)
	if not o.is_empty() and s.visible_at(d.at, 110.0) and not away():
		o.merge({"flash": pale if gone >= 0.0 else pale + 0.35 * float(d.e.get("hit", 0.0)) * (0.3 if d.glance else 1.0), "order": d.at.y + 2.0, "ground": 0.0,
			"toes": [d.yaw - 0.18, d.yaw + 0.18], "torso": torso(), "head": head(), "sleeves": sleeves(), "gold": d.glows()}, true)
		var n0: int = v.queue.size()
		Body.draw(v, spec, o, parts() + _cloth_parts())
		d.edge(v, n0)
		v.add_light(d.at + Vector2(0, 26), 40.0, 90.0, Color(1.0, 0.95, 0.88), lamp)      # so dark clothes read in a dark room
	if d.ph in ["intro", "fight", "turn"]:
		v.add_light(s.player.p, 44.0, 110.0, Color(0.85, 0.92, 1.0), 1.3)      # ... and so do you
	if glint > 0.0 and not o.is_empty() and not away():
		var u := 1.0 - glint / duel_tell()
		var w := edge_at()
		Energy.orb(v, Vector2(w.x, w.y), 7.0 * sin(u * PI) + 1.0, v.energy(Color(1.0, 0.98, 0.9), 0.2), float(s.t), w.z, d.at.y + 60.0)
		v.add_light(Vector2(w.x, w.y), w.z, 130.0, Color(1.0, 0.97, 0.88), 3.0 * sin(u * PI))
	draw_more(v)

## The shadow under something on its way down: it grows as it comes.
static func shade(ci: CanvasItem, p: Vector2, r: float, u: float):
	var pts := PackedVector2Array()
	for i in range(20):
		pts.append(p + Vector2.from_angle(TAU * i / 20.0) * r * (0.25 + 0.5 * u))
	ci.draw_colored_polygon(pts, Color(0.0, 0.0, 0.0, 0.18 + 0.36 * u))

func draw_more(_v):
	pass

func draw_fx(ci: CanvasItem, tan_v: float):
	draw_trail(ci, tan_v)
	if d.ph != "fight":
		return
	for m in marks if d.learn else []:
		if (book.get("FALLS", []) as Array).has(str(m.k)):
			shade(ci, m.p, float(m.r), clampf(float(m.t) / float(m.T), 0.0, 1.0))
	for m in marks:
		d.fan(ci, m.p, float(m.r), 0.0, TAU, clampf(float(m.t) / float(m.T), 0.0, 1.0))
	for x in bars:
		lane(ci, x.p, float(x.a), float(x.far), float(x.w), clampf(float(x.t) / float(x.T), 0.0, 1.0))
	for w in rings:
		var pts := PackedVector2Array()
		for i in range(49):
			pts.append((w.p as Vector2) + Vector2.from_angle(TAU * i / 48.0) * float(w.r))
		var k := 1.0 - float(w.r) / float(w.R)
		if d.learn:                          # a wall of dust, as wide as what it does
			ci.draw_polyline(pts, Color(dust_col(), 0.10 + 0.22 * k), 2.0 * float(w.w))
			ci.draw_polyline(pts, Color(dust_col().lightened(0.3), 0.25 + 0.4 * k), 3.0)
			continue
		ci.draw_polyline(pts, Color(glow_, 0.18 + 0.3 * k), 13.0)
		ci.draw_polyline(pts, Color(glow_.lightened(0.5), 0.5 + 0.5 * k), 3.0)
	draw_marks(ci, tan_v)

var pale := 0.0                  # ... and what no lamp does, out in the night
var lamp := 0.7                  # light on them, for the ones who dress dark
var glow_ := Color(1.0, 0.6, 0.25)

func draw_marks(_ci: CanvasItem, _tan_v: float):
	pass

func draw_trail(ci: CanvasItem, tan_v: float):
	for i in range(1, trail.size()):
		var a: Vector3 = trail[i - 1][0]
		var b: Vector3 = trail[i][0]
		if a.distance_to(b) > 60.0:
			continue
		var k := float(trail[i][1]) / 0.16
		var ca := Vector2(a.x, a.y - a.z * tan_v)
		var cb := Vector2(b.x, b.y - b.z * tan_v)
		ci.draw_line(ca, cb, Color(glow_, 0.22 * k), 11.0 * k + 3.0)
		ci.draw_line(ca, cb, Color(glow_.lightened(0.6), 0.5 * k), 3.0 * k + 0.8)

## A lane on the floor a blow is about to come down.
func lane(ci: CanvasItem, p: Vector2, a: float, far: float, w: float, u: float):
	var f := Vector2.from_angle(a)
	var n := f.orthogonal() * w
	ci.draw_colored_polygon(PackedVector2Array([p + n, p + f * far + n, p + f * far - n, p - n]), Color(1.0, 0.35, 0.15, 0.03 + 0.11 * u * u))
	for sd in [-1.0, 1.0]:
		ci.draw_line(p + n * sd, p + f * far + n * sd, Color(1.0, 0.45, 0.2, 0.12 + 0.35 * u * u), 0.8)
