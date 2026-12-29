extends RefCounted
## Vaulting (scene.vaults): over a low crate, wall or bench without stopping.
## Sprint into one and you go over it; the slide key takes you over the one
## right in front of you. You plant a hand, swing your legs over it and land
## already moving, at the speed you came in with. It is no dodge: a blow lands.
##
## Nothing in a level has to say it can be vaulted. What stops you but not a
## shot is in `covers`, and how high it is comes from the model that stands
## there (tall()). A thing with no model of its own standing in `props` (a
## gate, a grille, a fence that opens) is never vaulted, and neither is one
## with no way round on foot (_round()): a vault saves you steps, it never gets
## you anywhere you couldn't walk, so no lock, puzzle or step of a job is
## skipped. A scene can also say no with `func no_vault(r: Rect2) -> bool`.

const Rig := preload("res://src/onfoot/rig.gd")

const HIGH := 19.0               # world units: chest high; anything taller you go round
const FLAT := 4.0                # lower than this and it is only clutter
const DEEP := 62.0               # the most you clear in one
const BODY := Vector2(7.0, 4.2)  # half of what blocked() keeps clear round you
const TOUCH := 5.0               # sprinting, this near and you go
const REACH := 26.0              # and this near on the key
const SQUARE := 0.6              # how squarely you have to come at it (cosine)
const FAST := 175.0              # world units a second, at least, across it
const EASE_T := 0.07              # s from however you ran into its first pose
const T_MIN := 0.26
const T_MAX := 0.55
const OVER := -4.0               # what you rise by, over its height: your hips only just clear it, legs out beside them
const HAND_OUT := -9.0           # your left hand, this far to your side (world units)
const STEP := 8.0                # ground that differs more than this is a climb
const NEAR := 18                 # tiles looked at for a way round
const CELL := 8.0
const NO_T := 0.4                # s before a refusal is looked at again

var s                            # the scene
var u := -1.0                    # how far over, 0..1 (under 0: on your feet)
var from := Vector2.ZERO
var to := Vector2.ZERO
var dir := Vector2.RIGHT
var dur := 0.4
var top := 0.0                   # how high it is
var front := 0.0                 # you are drawn in front of what lies north of here
var in_u := 0.0                  # over its near edge at this much of the way
var out_u := 1.0                 # and past the far one at this
var ran := false                 # you came at it sprinting
var planted := false
var count := 0
var before := {}                # your joints as you set off (motion.gd)
var no := {}                     # Rect2 -> when it was refused

func _init(scene):
	s = scene

func going() -> bool:
	return u >= 0.0

## Can you, as you are?
func able() -> bool:
	return not (going() or s.dead or s.leaving or s.duel.holds() or s.pair.out or s.might.busy() or not s.beam_st.is_empty()
		or s.SiteOffer.laden(s))

# --------------------------------------------------------------- what is ahead

## How high what stands in r is, or -1 where no model says.
func tall(r: Rect2) -> float:
	var out: float = s.rides.tall(r) if s.get("rides") != null else -1.0
	if out < 0.0 and s.get("street") != null:
		out = s.street.low(r)
	if out >= 0.0:
		return out
	var box := r.grow(2.0)
	for pr in (s.props if not s.has_method("within") else s.props + s.within()):
		if not box.has_point(pr[1]) or pr[0] == "vx_vr_glass_cut":
			continue
		# planets/surface.gd: [model, p, angle, scale, paint, solid size, order, lift];
		# derelict.gd: [model, p, angle, paint, lift, order, scale...]
		var out_there: bool = pr.size() < 6 or pr[5] is Vector2
		if float(pr[6] if out_there and pr.size() > 6 else (0.0 if out_there else pr[5])) < -5000.0:
			continue
		var m = s.vox.sprite(pr[0])
		if m == null or not m.has("depth"):
			continue
		var k: float = float(pr[3]) if out_there else (1.0 if pr.size() < 8 else float(pr[6]))
		var up: float = float(pr[4]) if not out_there else (float(pr[7]) if pr.size() > 7 else 0.0)
		out = maxf(out, up + float(m.depth) * float(m.get("fine", 1.0)) * s.vox.VOXEL * k)
	return out

## What you would go over from p along d, at most `reach` away: {to, top,
## front, near, far}, or {}.
func ahead(p: Vector2, d: Vector2, reach: float) -> Dictionary:
	var first = null
	var best := reach
	for r: Rect2 in s.covers:
		var hit := _span(r, p, d)
		if hit.is_finite() and hit.x < best and hit.y > 0.0:
			best = hit.x
			first = r
	if first == null or float(no.get(first, -99.0)) > float(s.t) - NO_T:
		return {}
	var out := _over(first, p, d)
	if out.is_empty():
		if no.size() > 60:
			no.clear()
		no[first] = float(s.t)
	return out

## Where the line from p along d goes in and comes out of r as wide as you are.
func _span(r: Rect2, p: Vector2, d: Vector2) -> Vector2:
	var box := Rect2(r.position - BODY, r.size + BODY * 2.0)
	var a := -INF
	var b := INF
	for ax in [0, 1]:
		if absf(d[ax]) < 0.001:
			if p[ax] <= box.position[ax] or p[ax] >= box.end[ax]:
				return Vector2(INF, INF)
			continue
		var x: float = (box.position[ax] - p[ax]) / d[ax]
		var y: float = (box.end[ax] - p[ax]) / d[ax]
		a = maxf(a, minf(x, y))
		b = minf(b, maxf(x, y))
	return Vector2(a, b) if a < b else Vector2(INF, INF)

func _over(r: Rect2, p: Vector2, d: Vector2) -> Dictionary:
	var hit := _span(r, p, d)
	var box := Rect2(r.position - BODY, r.size + BODY * 2.0)
	var e := p + d * hit.x                       # squarely enough at the side it meets
	var side := minf(absf(e.x - box.position.x), absf(e.x - box.end.x)) < minf(absf(e.y - box.position.y), absf(e.y - box.end.y))
	if absf(d.x if side else d.y) < SQUARE:
		return {}
	# on through whatever stands right behind it, as long as that is low too
	var far := hit.y
	var line: Array = [r]
	var more := true
	while more:
		more = false
		for q: Rect2 in s.covers:
			if q in line:
				continue
			var h := _span(q, p, d)
			if h.is_finite() and h.y > 0.0 and h.x < far + 5.0:
				line.append(q)
				if h.y > far:
					far = h.y
				more = true
	if far - maxf(0.0, hit.x) > DEEP:
		return {}
	var high := 0.0
	var south := p.y
	for q: Rect2 in line:
		var h := tall(q)
		if h < FLAT or h > HIGH or s.has_method("no_vault") and s.no_vault(q):
			return {}
		high = maxf(high, h)
		south = maxf(south, q.end.y)
	var land := p + d * (far + 2.0)
	if s.blocked(land, 7.0):
		return {}
	var z: float = s.ground_lift(p) + s.floor_rise(p)
	var n := ceili(p.distance_to(land) / 6.0)
	for i in range(1, n + 1):
		var q := p.lerp(land, float(i) / n)
		if not s.floor_at(q) or absf(s.ground_lift(q) + s.floor_rise(q) - z) > STEP:
			return {}
		for w: Rect2 in s.solids:
			if w.grow(5.0).has_point(q):
				return {}
	if s.get("doorways") != null and s.doorways.at(land, 9.0) or not _round(p, land):
		return {}
	return {"to": land, "top": high, "front": south, "near": maxf(0.0, hit.x), "far": far}

## Is there a way from a to b on foot, somewhere near here?
func _round(a: Vector2, b: Vector2) -> bool:
	var T: float = s.T
	var t0 := Vector2i((a / T).floor()) - Vector2i(NEAR, NEAR)
	var at := Vector2(t0) * T
	var per := int(T / CELL)
	var side := (NEAR * 2 + 1) * per
	var way := AStarGrid2D.new()
	way.region = Rect2i(0, 0, side, side)
	way.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	way.update()
	way.fill_solid_region(way.region, true)
	for y in range(NEAR * 2 + 1):
		for x in range(NEAR * 2 + 1):
			if s.floor_at(at + (Vector2(x, y) + Vector2(0.5, 0.5)) * T):
				way.fill_solid_region(Rect2i(x * per, y * per, per, per), false)
	var view := Rect2(at, Vector2(side, side) * CELL)
	for r: Rect2 in s.solids + s.covers:
		var box := Rect2(r.position - BODY, r.size + BODY * 2.0)
		if not box.intersects(view):
			continue
		# the cells whose middles lie in it
		var lo := ((box.position - at) / CELL - Vector2(0.5, 0.5)).ceil()
		var hi := ((box.end - at) / CELL - Vector2(0.5, 0.5)).floor()
		var cells := Rect2i(Vector2i(lo), Vector2i(hi - lo) + Vector2i.ONE).intersection(way.region)
		if hi.x >= lo.x and hi.y >= lo.y and cells.has_area():
			way.fill_solid_region(cells, true)
	if s.has_method("elev"):                      # terraces: no walking up or down the edge of one
		var was: Array = []
		for y in range(side):
			var row: Array = []
			for x in range(side):
				var h: float = s.elev(at + (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL)
				row.append(h)
				if x > 0 and absf(h - float(row[x - 1])) > 0.6 or y > 0 and absf(h - float(was[x])) > 0.6:
					way.set_point_solid(Vector2i(x, y), true)
			was = row
	var i := _open(way, (a - at) / CELL)
	var j := _open(way, (b - at) / CELL)
	return i.x >= 0 and j.x >= 0 and not way.get_id_path(i, j).is_empty()

func _open(way: AStarGrid2D, q: Vector2) -> Vector2i:
	var c := Vector2i(q.floor())
	var best := Vector2i(-1, -1)
	var bd := 5.0
	for y in range(-2, 3):
		for x in range(-2, 3):
			var k := c + Vector2i(x, y)
			var d := (Vector2(k) + Vector2(0.5, 0.5)).distance_to(q)
			if d < bd and way.region.has_point(k) and not way.is_point_solid(k):
				bd = d
				best = k
	return best

# ------------------------------------------------------------------ the vault

## The slide key: over what is right in front of you, if anything is.
func press(way: Vector2) -> bool:
	if not able() or way.length() < 0.1 or s.rolls.busy():
		return false
	return _start(ahead(s.player.p, way.normalized(), REACH), way.normalized(), bool(s.player.get("sprint", false)))

## Every frame you walk: sprinting at one, you go.
func run(way: Vector2) -> bool:
	if way.length() < 0.5 or not bool(s.player.get("sprint", false)) or not able():
		return false
	return _start(ahead(s.player.p, way.normalized(), TOUCH), way.normalized(), true)

func _start(o: Dictionary, d: Vector2, sprinting: bool) -> bool:
	if o.is_empty():
		return false
	from = s.player.p
	to = o.to
	dir = d
	top = float(o.top)
	front = float(o.front)
	ran = sprinting
	planted = false
	var far := from.distance_to(to)
	var v := maxf(FAST, s.SPEED * s.g.personal.speed_mult() * (s.g.personal.SPRINT_MULT if ran else 1.0))
	dur = clampf(far / v, T_MIN, T_MAX)
	in_u = float(o.near) / far
	out_u = float(o.far) / far
	u = 0.0
	count += 1
	before = s.rolls.motion.now.duplicate()
	s.g.audio.play("foot_whizz", Vector2.ZERO, -10.0)
	return true

## step_player(), while going(): where you are after dt of it.
func move(dt: float) -> Vector2:
	u += dt / dur
	s.player.roll_cd = maxf(float(s.player.roll_cd), 0.03)       # no strikes, throws or shots (derelict.gd)
	s.player.moving = true
	s.player.face = Gait.turn(float(s.player.face), dir.angle(), dt, 26.0)
	if not planted and u >= in_u:
		planted = true
		s.feel.sound("foot_land", -7.0, 1.3)
		s.acts.smoke(from.lerp(to, clampf(in_u + 0.1, 0.0, 1.0)), s.ground_lift(from) + top, 0.3, true)
	if u < 1.0:
		return from.lerp(to, u)
	u = -1.0
	s.player.roll_cd = 0.0
	s.player.last_dir = dir
	var h: Dictionary = s.rolls.motion.heft
	s.feel.sound("foot_land", -3.0 + float(h.shake), 1.0 + float(h.lean) * 0.5)
	if not s.feel.calm():
		s.feel.punch += dir * 4.0
	if float(h.shake) > 0.0:
		s.rolls.motion.dip = 1.0               # the floor feels it (motion.gd jolt())
	for i in range(3):
		s.acts.smoke(to + dir.rotated(s.acts.rng.randf_range(-1.4, 1.4)) * 7.0, s.ground_lift(to) - 5.0, 0.18 + float(h.dust), true)
	return to if not s.blocked(to, 7.0) else s.clear_spot(to)

# ----------------------------------------------------------------- how it looks

## How far up you are, 0..1: up before its near edge, down past the far one.
func up() -> float:
	if not going():
		return 0.0
	var a := smoothstep(maxf(0.0, in_u - 0.2), in_u + 0.06, u)
	return a * (1.0 - smoothstep(lerpf(in_u, out_u, 0.6), 1.0, u))        # no floating at the top

func lift() -> float:
	return up() * (top + OVER)

## Your joints (rig.gd), stage by stage: 0 the last step, 1 off the back foot as
## the hand goes down, 2 over it with your hips past that hand and both legs
## swung by, 3 the front foot reaching for the floor and the other last, 4 down
## on a bent knee and running. The left hand is not in here: it stays where it
## was planted while the rest of you goes by (hand()).
const KEYS := [
	{"hip": Vector3(1, 0, 11.6), "lean": 0.28, "clean": 0.46, "nod": 0.05, "fl": Vector3(-7, -3, 1.5), "pl": 0.8, "fr": Vector3(6, 3, 3.5), "hr": Vector3(-4, 8, 16), "hl": Vector3(8, -6, 19)},
	{"hip": Vector3(1, 0.5, 10.4), "lean": 0.42, "tip": 0.3, "clean": 0.5, "ctip": 0.2, "nod": -0.25, "fl": Vector3(-10, 3, 1), "pl": 1.2, "fr": Vector3(2, 11, 7), "pr": 0.2, "kr": 0.6, "hr": Vector3(6, 11, 19)},
	{"hip": Vector3(0, 3.5, 9.2), "turn": 0.15, "lean": 0.3, "tip": 0.95, "clean": 0.5, "ctip": 0.35, "cturn": -0.2, "nod": -0.3, "fl": Vector3(5, 16, 8), "pl": 0.6, "fr": Vector3(10, 16.5, 10), "pr": 0.2, "kl": 0.2, "kr": 0.3, "hr": Vector3(8, 12, 18)},
	{"hip": Vector3(2, 1.5, 9.4), "lean": 0.26, "tip": 0.28, "clean": 0.44, "ctip": 0.2, "nod": -0.15, "fl": Vector3(-2, 11, 7), "pl": 0.9, "kl": 0.5, "fr": Vector3(11, 6, 1), "pr": -0.2, "hr": Vector3(5, 9, 18)},
	{"hip": Vector3(1.5, 0, 10.2), "lean": 0.3, "clean": 0.5, "nod": 0.0, "fl": Vector3(-7, -3, 4.5), "pl": 1.0, "fr": Vector3(4.5, 3.2, 0), "hr": Vector3(-4, 8, 16), "hl": Vector3(7, -7, 18)}]

func joints() -> Dictionary:
	var at := [0.0, in_u, lerpf(in_u, out_u, 0.5), out_u, 1.0]
	var q: Dictionary = KEYS[-1]
	for i in range(4):
		if u <= at[i + 1]:
			q = Rig.mix(KEYS[i], KEYS[i + 1], smoothstep(0.0, 1.0, (u - at[i]) / maxf(at[i + 1] - at[i], 0.01)))
			break
	q = heavy(q, s.rolls.motion.heft)
	var k := smoothstep(in_u - 0.14, in_u, u) * (1.0 - smoothstep(out_u - 0.08, out_u + 0.08, u))
	q["hl"] = (q.hl as Vector3).lerp(hand(q), k)
	if u * dur < EASE_T and not before.is_empty():        # out of the run you came in
		q = Rig.mix(before, q, smoothstep(0.0, 1.0, u * dur / EASE_T))
	q["one"] = true                            # the gun in your right hand alone (personal.gd draw())
	return q

## What the weight of your armour (heft.gd) makes of it. Light, you lie out flat
## over it, legs high, and come down tall; heavy, you swing over close to upright,
## feet apart and barely clear, and sink on to them. How high your hips go and how
## long it takes are the same for everybody.
func heavy(q: Dictionary, h: Dictionary) -> Dictionary:
	var over := smoothstep(in_u - 0.1, in_u + 0.12, u) * (1.0 - smoothstep(out_u - 0.12, out_u + 0.02, u))
	var down := smoothstep(out_u - 0.06, lerpf(out_u, 1.0, 0.6), u)
	var by := float(h.lean)
	var wide := maxf(float(h.wide), 0.0)
	q["tip"] = float(q.get("tip", 0.0)) + by * 1.7 * over
	q["ctip"] = float(q.get("ctip", 0.0)) + by * 1.0 * over
	q["clean"] = float(q.get("clean", 0.0)) + by * 0.8 * (1.0 - over)
	q["hip"] = (q.hip as Vector3) + Vector3(0.0, 0.0, (float(h.high) - (float(h.pound) - 1.8)) * down)
	q["fl"] = (q.fl as Vector3) + Vector3(0.0, wide * (0.5 * over - down), float(h.high) * 1.8 * over)
	q["fr"] = (q.fr as Vector3) + Vector3(0.0, wide * (down - 0.3 * over), float(h.high) * 1.8 * over)
	q["kr"] = float(q.get("kr", 0.0)) + float(h.knees) * down      # the leg you land on
	return q

## Where the left hand is on it, as rig.gd counts hands: off to your left, a
## third of the way across.
func hand(q: Dictionary) -> Vector3:
	var on := from.lerp(to, lerpf(in_u, out_u, 0.42)) + Vector2(-dir.y, dir.x) * HAND_OUT
	var d: Vector2 = (on - s.player.p).rotated(-float(s.player.face)) / Rig.PX
	var at := Vector3(d.x, d.y, (top - lift()) / Rig.PX + 1.0)
	var waist: Vector3 = Rig.joints(q).chest[1]
	return Rig.euler(q.cturn, q.clean, q.ctip).inverse() * (at - waist) + Vector3(0, 0, Rig.WAIST)

## Where you sort: in front of what you are going over.
func order(y: float) -> float:
	return maxf(y, front + 0.2) if going() else y
