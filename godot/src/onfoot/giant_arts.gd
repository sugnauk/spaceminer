extends "res://src/onfoot/powers/power.gd"
## What the blades and shields of the giants' own armour do on the reload key
## (arc_pairs.gd `special`; pair.arts), a kind a giant:
##
##   dome    Hillback: the planted shield grows into a shell all the way round.
##           Their rounds stop on it, yours go through, until its charge is gone
##   arms    Ice kraken: arms come out of the floor under up to HOLD.n enemies
##           by your aim and hold them there, squeezing
##   leap    Storm ray: over the whole fight; lightning where you land, and
##           from there to whoever stands near
##   erupt   Volcano crab: lava bombs all round you, first at whoever is close,
##           and pools of it where they land
##   roots   Stiltwalker: roots run along the floor and pin everyone in line
##
## The Great worm's own (burrow) is still powers/greatworm.gd. All but the dome
## take COST of the shield's charge, which your gun's hits fill.
##
## Models: vx_ap_<set>_* from art/voxel/pipeline/arc_pairs.py.

const Energy := preload("res://src/art/energy.gd")

const COST := 40.0
const CD := 4.0                  # s before the next one
const NAMES := {"dome": "Dome", "burrow": "Burrow", "arms": "Arms", "leap": "Leap", "erupt": "Erupt", "roots": "Roots"}
const DOES := {"dome": "Plant shield", "burrow": "Burrow", "arms": "Raise arms", "leap": "Leap", "erupt": "Erupt", "roots": "Send roots"}

const DOME_R := 48.0
const DOME_T := 0.35             # s to grow
const HOLD := {"n": 4, "far": 210.0, "arc": 0.9, "t": 2.4, "dmg": 24.0, "bites": 3, "r": 30.0, "bare": 90.0}
const JOINTS := 16               # of an arm
const LEAP := {"far": 210.0, "t": 0.55, "h": 58.0, "dmg": 92.0, "r": 68.0, "down": 1.5, "push": 20.0, "n": 3, "jump": 150.0, "arc_dmg": 36.0, "stun": 1.0}
const ERUPT := {"n": 9, "dmg": 40.0, "r": 28.0, "near": 40.0, "near_r": 46.0, "push": 30.0, "far": 170.0, "h": 62.0}
const POOL := {"t": 2.2, "r": 20.0, "dmg": 20.0}
const ROOT := {"far": 240.0, "v": 470.0, "wide": 20.0, "dmg": 50.0, "t": 2.6, "gap": 13.0, "wild": 60.0}

var p_                           # arc_pairs.gd (not kept by name: it keeps us)
var holds: Array = []            # {p, e, t, bites, a}
var leap := {}                   # {t, from, to}
var bolts: Array = []            # {a, b, t, sky}
var rings: Array = []            # {p, r, t}
var bombs: Array = []            # {from, to, t, dur, a}
var pools: Array = []            # {p, t, a, next}
var runs: Array = []             # {p, dir, far, len, t, hits}
var roots: Array = []            # {p, a, t, big}

func _init(pair):
	p_ = weakref(pair)
	s = pair.s
	g = pair.g

func pr():
	return p_.get_ref()

## power.gd's own, in this set's colour and off our own models.
func hurt(e: Dictionary, dmg: float, from: Vector2, breaks := true):
	s.hurt_enemy(e, dmg * g.personal.dmg_mult(), from, breaks and not s.duel.owns(e))
	s.sparks.append({"p": e.p, "t": 0.25, "col": pr().col()})

func light(v, part: String, c: Vector3, w: Basis, order: float, big := 1.0, melt := 0.0, heat := 0.0, from := 0.0):
	var n: String = "vx_pw_ring" if part == "ring" else "vx_ap_%s_%s" % [pr().key, part]
	var sp = v.sprite(n)
	if sp != null and melt < 1.0 and big > 0.01:
		v.put_limb(n, c, w, Vector3(0, from, float(sp.depth) * float(sp.get("fine", 1.0)) * 0.5), 0.5 * big, maxf(0.0, melt), order, -INF, INF, v.energy(pr().col(), heat).r)

# ------------------------------------------------------------ using them

## The reload key, with the pair out. False when it can't be done now.
func use(kind: String) -> bool:
	var q = pr()
	if s.dead or not leap.is_empty() or q.throw_cd > 0.0 or q.broken or q.charge < COST or s.duel.holds() or s.SiteOffer.laden(s):
		snd("clamp", -14.0)
		return false
	q.charge -= COST
	q.throw_cd = CD
	q.block = false
	s.player.last_shot = s.t
	match kind:
		"arms": _arms()
		"leap": _leap()
		"erupt": _erupt()
		"roots": runs.append({"p": s.player.p + s.aim * 8.0, "dir": s.aim, "far": 0.0, "len": _clear(s.aim, float(ROOT.far)), "t": 0.0, "hits": [], "wild": 0.0})
	if kind == "roots":
		snd("krak_crack", -4.0)
	s.alert_near(s.player.p, s.hear_r() * 0.7)
	return true

## In the air: nothing reaches you and your hands are busy.
func busy() -> bool:
	return not leap.is_empty()

func lift() -> float:
	return 0.0 if leap.is_empty() else float(LEAP.h) * sin(PI * minf(1.0, float(leap.t) / float(LEAP.t)))

func off():
	leap = {}
	for a in [holds, bolts, rings, bombs, pools, runs, roots]:
		a.clear()

## How far it is to the wall that way.
func _clear(d: Vector2, far: float) -> float:
	var n := 12.0
	while n < far and s.los(s.player.p, s.player.p + d * (n + 8.0)):
		n += 8.0
	return minf(n, far)

## Whoever is within reach and in front, nearest your aim first.
func _aimed(far: float, arc: float) -> Array:
	var out: Array = []
	for e in s.enemies:
		var d: Vector2 = e.p - s.player.p
		var off_ := absf(angle_difference(s.aim.angle(), d.angle()))
		if foe(e) and d.length() < far and off_ < arc and s.los(s.player.p, e.p):
			out.append([off_ + d.length() * 0.002, e])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.map(func(q): return q[1])

func _arms():
	var got := _aimed(float(HOLD.far), float(HOLD.arc)).slice(0, int(HOLD.n))
	for e in got:
		holds.append({"p": e.p, "e": e, "t": 0.0, "bites": 0, "a": s.rng.randf() * TAU})
	if got.is_empty():                                  # nobody there, or something that isn't a person
		holds.append({"p": s.player.p + s.aim * _clear(s.aim, float(HOLD.bare)), "e": null, "t": 0.0, "bites": 0, "a": s.rng.randf() * TAU})
	for h in holds:
		if float(h.t) == 0.0:
			_break(h.p, 4)
	snd("krak_burst", -4.0)
	s.shake = maxf(s.shake, 0.4)

func _leap():
	var far := _clear(s.aim, float(LEAP.far))
	for e in _aimed(far + 30.0, 0.25):                  # beside the one you aim at, not past them
		far = minf(far, maxf(20.0, s.player.p.distance_to(e.p) - 12.0))
		break
	var to: Vector2 = s.player.p
	while far > 14.0:
		if s.floor_at(s.player.p + s.aim * far) and not s.blocked(s.player.p + s.aim * far, 7.0):
			to = s.player.p + s.aim * far
			break
		far -= 8.0
	leap = {"t": 0.0, "from": s.player.p, "to": to}
	rings.append({"p": s.player.p, "r": 26.0, "t": 0.0})
	snd("ray_wing", -2.0)

func _land():
	var p: Vector2 = leap.to
	leap = {}
	s.player.p = p
	rings.append({"p": p, "r": float(LEAP.r), "t": 0.0})
	for i in range(3):
		var at := p + Vector2.from_angle(TAU * i / 3.0 + 0.5) * float(LEAP.r) * 0.5
		bolts.append({"a": at + Vector2(22.0 - 20.0 * i, -130.0), "b": at, "t": -0.05 * i, "sky": true})
	bolts.append({"a": p + Vector2(-16.0, -150.0), "b": p, "t": 0.0, "sky": true})
	var n := 0
	var struck: Array = []
	for e in s.enemies:
		var d: Vector2 = e.p - p
		if not foe(e) or d.length() > float(LEAP.r) + HitShape.girth(e, p) - HitShape.BODY or not s.los(p, e.p):
			continue
		n += 1
		struck.append(e)
		push(e, (d.normalized() if d.length() > 0.5 else s.aim) * float(LEAP.push))
		floor_(e, float(LEAP.down) * (0.5 if e.boss else 1.0), p)
		hurt(e, float(LEAP.dmg) * (1.0 - 0.45 * minf(1.0, d.length() / float(LEAP.r))), p)
	# and on, from one to the next
	var from := p
	for k in range(int(LEAP.n)):
		var best = null
		for e in s.enemies:
			if foe(e) and not struck.any(func(q): return is_same(q, e)) and e.p.distance_to(from) < float(LEAP.jump) and s.los(from, e.p) and (best == null or e.p.distance_to(from) < best.p.distance_to(from)):
				best = e
		if best == null:
			break
		struck.append(best)
		bolts.append({"a": from, "b": best.p, "t": -0.06 * (k + 1), "sky": false})
		if loose(best):
			best.stagger = maxf(float(best.get("stagger", 0.0)), float(LEAP.stun))
		hurt(best, float(LEAP.arc_dmg), from)
		from = best.p
		n += 1
	s.wild_blast(p, float(LEAP.r), float(LEAP.dmg))
	load_gun(mini(n, 3))
	_break(p, 8)
	s.shake = maxf(s.shake, 0.8)
	snd("ray_strike", -2.0)

func _erupt():
	var p: Vector2 = s.player.p
	var near: Array = s.enemies.filter(func(e): return foe(e) and e.p.distance_to(p) < float(ERUPT.far) and s.los(p, e.p))
	near.sort_custom(func(a, b): return a.p.distance_squared_to(p) < b.p.distance_squared_to(p))
	for e in near:
		if e.p.distance_to(p) < float(ERUPT.near_r):
			push(e, (e.p - p).normalized() * float(ERUPT.push))
			hurt(e, float(ERUPT.near), p)
	s.wild_blast(p, float(ERUPT.near_r), float(ERUPT.near))
	var turn: float = s.rng.randf() * TAU
	for i in range(int(ERUPT.n)):
		var to: Vector2
		if i < near.size() and i < 5:                   # the rest always fall all round you
			to = near[i].p
		else:
			var d := Vector2.from_angle(turn + TAU * i / float(ERUPT.n))
			to = p + d * _clear(d, 58.0 + 26.0 * (i % 3))
		bombs.append({"from": p, "to": to, "t": -0.02 * i, "dur": 0.42 + p.distance_to(to) / 420.0, "a": s.rng.randf() * TAU})
	rings.append({"p": p, "r": float(ERUPT.near_r), "t": 0.0})
	_break(p, 6)
	s.shake = maxf(s.shake, 0.7)
	snd("vc_boom", -3.0)

func _break(p: Vector2, n: int):
	s.acts.chips(p, Vector2.from_angle(s.rng.randf() * TAU), n, 4.0, "vx_act_stone")
	for i in range(mini(n, 5)):
		s.acts.smoke(p + Vector2.from_angle(TAU * i / 5.0) * 8.0, 1.8, 0.5, true)

# ------------------------------------------------------------------- step

func step(dt: float):
	if not leap.is_empty():
		leap.t = float(leap.t) + dt
		s.player.roll = 0.0
		s.player.p = (leap.from as Vector2).lerp(leap.to, clampf(float(leap.t) / float(LEAP.t), 0.0, 1.0))
		if float(leap.t) >= float(LEAP.t):
			_land()
	_step_holds(dt)
	_step_bombs(dt)
	_step_roots(dt)
	for b in bolts:
		b.t = float(b.t) + dt
	bolts = bolts.filter(func(b): return float(b.t) < 0.42)
	for r in rings:
		r.t = float(r.t) + dt
	rings = rings.filter(func(r): return float(r.t) < 0.45)

func _step_holds(dt: float):
	for h in holds:
		h.t = float(h.t) + dt
		var e = h.e
		if e != null:
			if not foe(e):
				h.t = maxf(float(h.t), float(HOLD.t))         # let go of the dead
				h.e = null
				continue
			if loose(e):
				e.p = (e.p as Vector2).lerp(h.p, minf(1.0, dt * 14.0))
				e.stagger = maxf(float(e.get("stagger", 0.0)), 0.25)
				e.shield_down = maxf(float(e.get("shield_down", 0.0)), 0.25)
			else:
				h.p = e.p                                      # too big to hold still, not to squeeze
		if int(h.bites) < int(HOLD.bites) and float(h.t) > 0.2 + 0.7 * int(h.bites):
			h.bites = int(h.bites) + 1
			if e != null:
				hurt(e, float(HOLD.dmg), h.p, false)
			else:
				s.wild_blast(h.p, float(HOLD.r), float(HOLD.dmg) * 1.5)
			if int(h.bites) == 1:
				load_gun(1)
	holds = holds.filter(func(h): return float(h.t) < float(HOLD.t) + 0.35)

func _step_bombs(dt: float):
	for b in bombs:
		b.t = float(b.t) + dt
		if float(b.t) < float(b.dur):
			continue
		var p: Vector2 = b.to
		s.booms.append({"p": p, "r": float(ERUPT.r), "t": 0.0, "a": float(b.a)})
		pools.append({"p": p, "t": 0.0, "a": float(b.a), "next": 0.4})
		var n := 0
		for e in s.enemies:
			if foe(e) and e.p.distance_to(p) < float(ERUPT.r) + HitShape.girth(e, p) - HitShape.BODY and s.los(p, e.p):
				n += 1
				hurt(e, float(ERUPT.dmg), p)
				if loose(e):
					e.stagger = maxf(float(e.get("stagger", 0.0)), 0.5)
		s.wild_blast(p, float(ERUPT.r), float(ERUPT.dmg))
		load_gun(mini(n, 1))
		s.shake = maxf(s.shake, 0.35)
		pr()._snd("vc_bomb", -8.0)
	bombs = bombs.filter(func(b): return float(b.t) < float(b.dur))
	for q in pools:
		q.t = float(q.t) + dt
		if float(q.t) < float(q.next):
			continue
		q.next = float(q.next) + 0.4
		for e in s.enemies:
			if foe(e) and not s.flies(e) and e.p.distance_to(q.p) < float(POOL.r):
				hurt(e, float(POOL.dmg) * 0.4, q.p, false)
	pools = pools.filter(func(q): return float(q.t) < float(POOL.t))

func _step_roots(dt: float):
	for r in runs:
		var was := float(r.far)
		r.far = minf(float(r.len), was + float(ROOT.v) * dt)
		for k in range(int(was / float(ROOT.gap)), int(float(r.far) / float(ROOT.gap))):
			var sd := 1.0 if k % 2 == 0 else -1.0
			var at: Vector2 = r.p + r.dir * (k * float(ROOT.gap)) + (r.dir as Vector2).orthogonal() * sd * (3.0 + k * 7 % 5)
			roots.append({"p": at, "a": (r.dir as Vector2).angle() + sd * 0.6, "t": 0.0, "big": 0.95 + 0.15 * (k * 5 % 4)})
			if k % 3 == 0:
				_break(at, 1)
		var head: Vector2 = r.p + r.dir * float(r.far)
		if float(r.far) - float(r.wild) > float(ROOT.wild) or float(r.far) >= float(r.len) and float(r.wild) == 0.0:
			r.wild = float(r.far)
			s.wild_blast(head, float(ROOT.wide) * 1.6, float(ROOT.dmg))
		for i in range(s.enemies.size()):
			var e: Dictionary = s.enemies[i]
			if r.hits.has(i) or not foe(e) or Geometry2D.get_closest_point_to_segment(e.p, r.p, head).distance_to(e.p) > float(ROOT.wide) + float(e.get("r", 10.0)) * 0.3 or not s.los(s.player.p, e.p):
				continue
			r.hits.append(i)
			hurt(e, float(ROOT.dmg), r.p)
			if loose(e):
				e.stagger = maxf(float(e.get("stagger", 0.0)), float(ROOT.t))
				e.shield_down = maxf(float(e.get("shield_down", 0.0)), float(ROOT.t))
			for k in range(4):                          # and shut round their legs
				var a := TAU * k / 4.0 + 0.4
				roots.append({"p": e.p + Vector2.from_angle(a) * 11.0, "a": a + PI, "t": -0.04 * k, "big": 0.95})
			if r.hits.size() <= 3:
				load_gun(1)
			pr()._snd("krak_crack", -6.0)
	runs = runs.filter(func(r): return float(r.far) < float(r.len))
	for q in roots:
		q.t = float(q.t) + dt
	roots = roots.filter(func(q): return float(q.t) < float(ROOT.t))

# ------------------------------------------------------------------- dome

## The dome round where the shield stands: what comes at you through it.
func inside(q: Vector2) -> bool:
	return str(pr().kit().special) == "dome" and not pr().planted.is_empty() and q.distance_to(pr().planted.p) < DOME_R

## Where a round on its way in meets it, or null.
func meets(a: Vector2, b: Vector2):
	var c: Vector2 = pr().planted.p
	if a.distance_to(c) <= DOME_R:
		return null
	var u := Geometry2D.segment_intersects_circle(a, b, c, DOME_R)
	return null if u < 0.0 else a.lerp(b, u)

func grow():
	var c: Vector2 = pr().planted.p
	for e in s.enemies:                                 # nobody is shut in with you
		var d: Vector2 = e.p - c
		if foe(e) and d.length() < DOME_R:
			push(e, (d.normalized() if d.length() > 0.5 else s.aim) * (DOME_R + 6.0 - d.length()))
	rings.append({"p": c, "r": DOME_R * 1.2, "t": 0.0})
	_break(c, 5)
	snd("hill_rise", -6.0)

# ------------------------------------------------------------------- looks

func draw(v):
	if str(pr().kit().get("special", "")) == "dome" and not pr().planted.is_empty():
		_draw_dome(v)
	for r in rings:
		var u := float(r.t) / 0.45
		ring(v, r.p, float(r.r) * sqrt(u), clampf(u, 0.1, 0.95), 0.3)
		v.add_light(r.p, 12.0, 130.0, pr().col(), 1.8 * (1.0 - u))
	for h in holds:
		_draw_arm(v, h)
	for b in bolts:
		if float(b.t) < 0.0:
			continue
		var sd := int(float(b.t) / 0.06) + int((b.b as Vector2).x)
		var z: float = s.ground_lift(b.b)
		if b.sky:
			Energy.bolt(v, b.a, b.b, v.energy(pr().col(), 0.25), sd, 0.6, z + 12.0, 0.0, (b.b as Vector2).y + 6.0, z + 3.0)
		else:
			Energy.bolt(v, b.a, b.b, v.energy(pr().col(), 0.25), sd, 0.4, z + 14.0, 0.0, maxf(b.a.y, b.b.y) + 6.0)
		v.add_light(b.b, z + 16.0, 120.0, pr().col(), 2.6 * (1.0 - float(b.t) / 0.42))
	for q in pools:
		var left := clampf((float(POOL.t) - float(q.t)) / 0.6, 0.0, 1.0)
		flat(v, "pool", q.p, float(q.a), minf(1.0, float(q.t) * 6.0), 1.0 - left, 0.1 * sin(s.t * 7.0 + float(q.a)))
		v.add_light(q.p, 8.0, 60.0, pr().col(), 0.9 * left)
	for b in bombs:
		var u := clampf(float(b.t) / float(b.dur), 0.0, 1.0)
		var p: Vector2 = (b.from as Vector2).lerp(b.to, u)
		var z: float = s.ground_lift(p) + 18.0 * (1.0 - u) + float(ERUPT.h) * 4.0 * u * (1.0 - u)
		var sp = v.sprite("vx_ap_crab_bomb")
		if sp != null and float(b.t) >= 0.0:
			v.put_limb("vx_ap_crab_bomb", Vector3(p.x, p.y, z), Basis(Vector3(0.3, 0.9, 0.2).normalized(), float(b.t) * 9.0 + float(b.a)), Vector3(0, 0, float(sp.depth) * float(sp.get("fine", 1.0)) * 0.5), 1.0, 0.0, p.y + 0.2)
			v.add_light(p, z, 46.0, pr().col(), 1.0)
	for q in roots:
		if float(q.t) < 0.0:
			continue
		var up := minf(1.0, float(q.t) / 0.12) * clampf((float(ROOT.t) - float(q.t)) / 0.3, 0.0, 1.0)
		var p: Vector2 = q.p
		var sp = v.sprite("vx_ap_stilt_root")
		if sp == null:
			return
		var z: float = s.ground_lift(p)
		v.put_limb("vx_ap_stilt_root", Vector3(p.x, p.y, z - (1.0 - up) * 34.0 * float(q.big)), Basis(Vector3(0, 0, 1), float(q.a)), Vector3(-4, 0, 0), float(q.big), 0.0, p.y + 0.1, z)
	if not roots.is_empty():
		for i in range(0, roots.size(), 3):
			v.add_light(roots[i].p, 28.0, 75.0, Color("#e2cf9a"), 0.8)

func _draw_dome(v):
	var pl: Dictionary = pr().planted
	var p: Vector2 = pl.p
	var u := clampf(float(pl.t) / DOME_T, 0.0, 1.0)
	var big := (1.0 - pow(1.0 - u, 3.0)) * DOME_R / 27.0
	var z: float = s.ground_lift(p)
	var weak: float = clampf(1.0 - pr().charge / 25.0, 0.0, 1.0)
	var melt := 0.12 + 0.35 * weak * (0.5 + 0.5 * sin(s.t * 18.0)) - 0.12 * float(pl.hit)
	for k in range(2):                                 # its far half behind you, its near half before
		light(v, "dome", Vector3(p.x, p.y, z + 14.25 * big), Basis(Vector3(0, 0, 1), PI * k), p.y + (DOME_R if k == 1 else -DOME_R) * u, big, melt + 0.55 * k, 0.3 * float(pl.hit), 18.5)
	v.add_light(p, z + 22.0, 130.0, pr().col(), 1.1 + float(pl.hit))

## An arm out of the floor, wound round whoever it holds.
func _draw_arm(v, h: Dictionary):
	var p: Vector2 = h.p
	var z: float = s.ground_lift(p)
	var up := 1.0 - pow(1.0 - clampf(float(h.t) / 0.22, 0.0, 1.0), 2.0)
	var down := clampf((float(h.t) - float(HOLD.t)) / 0.35, 0.0, 1.0)
	var tight := 1.0 - 0.12 * absf(sin(float(h.t) * PI / 0.7))
	var bare: bool = h.e == null and float(h.t) < float(HOLD.t)
	var pts: Array = []
	for i in range(JOINTS + 1):
		var u := float(i) / JOINTS
		var a := float(h.a) + u * TAU * 1.35 * (0.35 if bare else 1.0)
		var r := lerpf(17.0, 8.0, minf(1.0, u * 2.0)) * tight if not bare else 6.0 + 9.0 * u * sin(s.t * 6.0 + u * 3.0)
		pts.append(Vector3(p.x + cos(a) * r, p.y + sin(a) * r, z - 5.0 + 42.0 * u - 50.0 * (1.0 - up) - 50.0 * down))
	for i in range(JOINTS):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var c := a.lerp(b, 0.5)
		var sp = v.sprite("vx_ap_kraken_seg")
		if sp == null:
			return
		var out := Vector3(c.x - p.x, c.y - p.y, 0.0).normalized()
		v.put_limb("vx_ap_kraken_seg", c, axes(b - a, out), Vector3(0, 0, float(sp.depth) * float(sp.get("fine", 1.0)) * 0.5), 0.5 * lerpf(0.9, 0.5, float(i) / JOINTS), 0.0, c.y + 0.1, z, INF, v.energy(pr().col(), 0.1).r)
	v.add_light(p, z + 14.0, 70.0, pr().col(), 1.0 * up * (1.0 - down))
