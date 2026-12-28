extends RefCounted
## What moves by itself in a mission site and is cover while it does
## (`scene.rides`): the belts of a loader factory and the carts of a cave's
## diggings. Both are vaulted as anything low is (onfoot/vault.gd).
##
## A belt is one long low cover. What rides on it stands tall: it stops shots
## and hides you, and goes along at a walk you can keep up with. A console
## stops and starts them all.
##
## A track has carts on it. One goes back and forth; the rest are parked till
## you shove them (use key), and one that comes fast enough knocks down
## whoever stands on the rails. Tucked in behind one you go along with it.
##
## site_art.gd furnish() and site_furnish.gd room() lay them; settle() puts the
## carts down once the ways round everything are worked out.

const BELT_V := 24.0                # world units a second
const BELT_D := 26.0                # how deep one is
const BELT_H := 7.0
const RIDER := Vector2(34, 16)      # the floor under a loader on one
const GAP := 150.0                  # from one to the next
const CART := Vector2(28, 15)
const CART_H := 18.8
const AUTO_V := 46.0
const WAIT_T := 1.7
const SHOVE_V := 215.0
const SLOWS := 62.0                 # a shoved one loses this much a second
const HIT_V := 80.0                 # it knocks people down from here
const HIT_DMG := 45.0
const DOWN_T := 1.5                 # s on their back
const REACH := 14.0                 # how near its side you can shove it
const SHOVE_CD := 0.5

var s                               # the scene
var belts: Array = []               # {x0, x1, y, riders: [{x, rect, model, scale}]}
var tracks: Array = []              # {x0, x1, y, carts: [{x, v, dir, wait, auto, rect, met}]}
var desk := Vector2.INF             # where the belts are stopped
var on := true
var gone := 0.0                     # how far the belts have run
var cd := 0.0
var bowled := 0                     # people a cart has knocked down

func _init(scene):
	s = scene

# ---------------------------------------------------------------- laying them

## A belt from x0 to x1 (tiles) along y, going east out of one booth into another.
func belt(x0: float, x1: float, y: float, models: Array):
	var T: float = s.T
	var b := {"x0": x0 * T, "x1": x1 * T, "y": y * T, "riders": []}
	s.covers.append(Rect2(b.x0, b.y - BELT_D * 0.5, b.x1 - b.x0, BELT_D))
	for x in [b.x0, b.x1]:
		s.props.append(["vx_vr_tunnel", Vector2(x, b.y), 0.0, 0, 0.0, b.y + 6.0])
		s.solids.append(Rect2(x - 26.0, b.y - 21.0, 52.0, 42.0))
	var n := int((b.x1 - b.x0) / GAP)
	for k in range(n):
		b.riders.append({"x": (b.x1 - b.x0) / n * k, "rect": Rect2(), "model": models[k % models.size()][0], "scale": models[k % models.size()][1]})
	belts.append(b)
	for r in b.riders:
		_ride(b, r)

## A track from x0 to x1 (world units) along y. parked: carts beside the one that goes.
func track(x0: float, x1: float, y: float, parked: int):
	var T: float = s.T
	var n := int((x1 - x0) / T)
	for k in range(n):
		s.statics.append(["vx_vr_rail", Vector2(x0 + (k + 0.5) * T, y), 0.0, 0, 1.0, -9000.0 + y])
	x1 = x0 + n * T
	for x in [x0 + 2.0, x1 - 2.0]:
		s.props.append(["vx_vr_stop", Vector2(x, y), 0.0, 0, 0.0, y])
		s.covers.append(Rect2(x - 5.0, y - 14.0, 10.0, 28.0))
	var t := {"x0": x0 + 8.0 + CART.x * 0.5, "x1": x1 - 8.0 - CART.x * 0.5, "y": y, "carts": []}
	for k in range(parked + 1):
		var x := lerpf(t.x0, t.x1, float(k) / maxf(1.0, parked))
		t.carts.append({"x": x, "v": 0.0, "dir": 1.0, "wait": WAIT_T, "auto": k == 0, "rect": Rect2(), "met": []})
	tracks.append(t)

## Would something set down here stand on the rails?
func crosses(r: Rect2) -> bool:
	return tracks.any(func(t): return Rect2(t.x0 - 30.0, t.y - 18.0, t.x1 - t.x0 + 60.0, 36.0).intersects(r))

func _at(t: Dictionary, x: float) -> Rect2:
	return Rect2(x - CART.x * 0.5, float(t.y) - CART.y * 0.5, CART.x, CART.y)

## setup(), last: the carts go down where nobody has been put.
func settle():
	for t in tracks:
		for c in t.carts:
			c.rect = _at(t, c.x)
			s.covers.append(c.rect)
		for e in s.enemies:
			if (t.carts as Array).any(func(c): return (c.rect as Rect2).grow(9.0).has_point(e.p)):
				e.p = s.clear_spot(e.p)

## How high what stands in this rect is, or -1: it is not one of these.
func tall(r: Rect2) -> float:
	for b in belts:
		if absf(r.get_center().y - float(b.y)) < 1.0 and absf(r.position.x - float(b.x0)) < 1.0 and r.size.y == BELT_D:
			return BELT_H
	for t in tracks:
		for c in t.carts:
			if r == c.rect:
				return CART_H
	return -1.0

# ----------------------------------------------------------------- every frame

func step(dt: float):
	cd = maxf(0.0, cd - dt)
	if on:
		gone += BELT_V * dt
		for b in belts:
			for r in b.riders:
				_ride(b, r)
	for t in tracks:
		for c in t.carts:
			_roll(t, c, dt)

func _ride(b: Dictionary, r: Dictionary):
	var x: float = float(b.x0) + fposmod(float(r.x) + gone, float(b.x1) - float(b.x0))
	_put(s.solids, r, Rect2(Vector2(x, float(b.y)) - RIDER * 0.5, RIDER))

## The list holds them by value: the old one goes, wherever it is by now.
func _put(list: Array, r: Dictionary, now: Rect2):
	var i := list.find(r.rect)
	if i >= 0:
		list[i] = now
	else:
		list.append(now)
	r.rect = now

func _roll(t: Dictionary, c: Dictionary, dt: float):
	if c.auto and absf(float(c.v)) <= AUTO_V:
		if float(c.wait) > 0.0:
			c.wait = float(c.wait) - dt
			c.v = 0.0
		else:
			c.v = move_toward(float(c.v), AUTO_V * float(c.dir), 60.0 * dt)
	else:
		c.v = move_toward(float(c.v), 0.0, SLOWS * dt)
		if c.auto and absf(float(c.v)) <= AUTO_V:
			c.dir = signf(float(c.v)) if float(c.v) != 0.0 else c.dir
	if float(c.v) == 0.0:
		(c.met as Array).clear()
		return
	var way := signf(float(c.v))
	var x := float(c.x) + float(c.v) * dt
	if x < float(t.x0) or x > float(t.x1):               # the timbers
		_bump(t, c, absf(float(c.v)))
		x = clampf(x, t.x0, t.x1)
		_turn(c, -float(c.v) * 0.2)
	for o in t.carts:                                     # another cart: it takes what this one had
		if o != c and absf(float(o.x) - x) < CART.x + 1.0 and signf(float(o.x) - x) == way:
			x = float(o.x) - way * (CART.x + 1.0)
			if absf(float(c.v)) > AUTO_V:
				_bump(t, c, absf(float(c.v)))
				o.v = float(c.v) * 0.85
				o.met = [] if float(c.v) != 0.0 else o.met
			_turn(c, 0.0)
	var to := _at(t, x)
	if not _clear(t, c, to, way):
		c.v = 0.0 if absf(float(c.v)) <= AUTO_V else float(c.v) * 0.5
		return
	var by := x - float(c.x)
	var tucked: bool = s.tuck.on and (c.rect as Rect2).grow(6.0).intersects(Rect2(s.player.p - Vector2(7, 4.2), Vector2(14, 8.4)))
	c.x = x
	_put(s.covers, c, to)
	if tucked:
		s.tuck.carry(Vector2(by, 0))

func _turn(c: Dictionary, v: float):
	c.dir = -signf(float(c.v)) if c.auto else c.dir
	c.wait = WAIT_T
	c.v = 0.0 if absf(v) < 12.0 else v

func _bump(t: Dictionary, c: Dictionary, v: float):
	if v < AUTO_V * 1.2:
		return
	if s.player.p.distance_to(Vector2(c.x, t.y)) < 260.0:
		s.shake = maxf(s.shake, v / SHOVE_V * 0.4)
		s.g.audio.play("break", Vector2.ZERO, -8.0)
	s.acts.smoke(Vector2(float(c.x) + signf(float(c.v)) * CART.x * 0.5, t.y), -4.0, 0.45, true)

## Whoever is on the rails: knocked down by a fast one, else out of its way.
func _clear(t: Dictionary, c: Dictionary, to: Rect2, way: float) -> bool:
	var ok := true
	var fast := absf(float(c.v)) > HIT_V
	for e in s.enemies:
		if e.dead or s.flies(e) or not to.grow_individual(5.0, 4.0, 5.0, 4.0).has_point(e.p):
			continue
		if fast and not (c.met as Array).has(e.n) and not s.duel.owns(e):
			(c.met as Array).append(e.n)
			bowled += 1
			if s.tackles.ordinary(e):
				s.tackles.fell(e, Vector2(way, 0.0), DOWN_T)
			else:
				e.stagger = maxf(float(e.get("stagger", 0.0)), s.STAGGER)
			s.hurt_enemy(e, HIT_DMG * s.g.personal.dmg_mult(), Vector2(float(c.x) - way * 30.0, t.y), true)
			s.g.audio.play("break", Vector2.ZERO, -4.0)
		e.p = _aside(t, to, e.p, way)
		ok = ok and (fast or not to.has_point(e.p))
	var p: Vector2 = s.player.p
	if not s.vaults.going() and to.intersects(Rect2(p - Vector2(7, 4.2), Vector2(14, 8.4))):
		s.player.p = _aside(t, to, p, way)
		ok = ok and not to.intersects(Rect2(s.player.p - Vector2(6.9, 4.1), Vector2(13.8, 8.2)))
	return ok

func _aside(t: Dictionary, to: Rect2, p: Vector2, way: float) -> Vector2:
	var side := 1.0 if p.y >= float(t.y) else -1.0
	for q in [Vector2(p.x, float(t.y) + side * (to.size.y * 0.5 + 5.0)), Vector2(p.x, float(t.y) - side * (to.size.y * 0.5 + 5.0)), Vector2(to.get_center().x + way * (to.size.x * 0.5 + 8.0), p.y)]:
		if not s.blocked(q, 7.0) or q.distance_to(p) < 0.01:
			return q
	return p

# ------------------------------------------------------------------- your hands

func near() -> bool:
	var p: Vector2 = s.player.p
	var key: String = s.g.controls.prompt("interact")
	if desk.is_finite() and p.distance_to(desk + Vector2(0, 16)) < 30.0:
		s.near = {"kind": "belts", "p": desk}
		s.prompt = key + (" Stop the belts" if on else " Start the belts")
		return true
	for t in tracks:
		for c in t.carts:
			if absf(float(c.v)) <= AUTO_V and (c.rect as Rect2).grow_individual(REACH, REACH, REACH, REACH).has_point(p):
				s.near = {"kind": "cart", "c": c, "t": t, "p": Vector2(c.x, t.y)}
				s.prompt = key + " Shove the cart"
				return true
	return false

func use(nr: Dictionary):
	if cd > 0.0:
		return
	cd = SHOVE_CD
	if nr.kind == "belts":
		on = not on
		s.g.audio.play("tick", Vector2.ZERO, 0.0)
		s.g.notify("The belts start up again" if on else "The belts stop", Color("#ffd27a"))
		return
	shove(nr.t, nr.c)

## Away from you, or the way you aim when you stand beside it.
func shove(t: Dictionary, c: Dictionary):
	var dx: float = float(c.x) - s.player.p.x
	var way := signf(dx) if absf(dx) > CART.x * 0.5 else (signf(s.aim.x) if s.aim.x != 0.0 else 1.0)
	c.v = SHOVE_V * way
	c.met = []
	s.tuck.leave()
	s.shake = maxf(s.shake, 0.25)
	s.g.audio.play("foot_whizz", Vector2.ZERO, -4.0)
	s.acts.smoke(Vector2(float(c.x) - way * CART.x * 0.5, t.y), -4.0, 0.4, true)

# -------------------------------------------------------------- how they look

func draw(v):
	var T: float = s.T
	for b in belts:
		var n := int(round((float(b.x1) - float(b.x0)) / T))
		var k := int(gone / 6.0 * 4.0) % 4               # four moments to a slat (6 world units)
		for i in range(n):
			var p := Vector2(float(b.x0) + (i + 0.5) * T, b.y)
			if s.visible_at(p, 40.0):
				v.put("vx_vr_belt_%d" % k, p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y - 14.0)
		for r in b.riders:
			var c: Vector2 = (r.rect as Rect2).get_center()
			if s.visible_at(c, 70.0):
				v.put(r.model, c, 0.0, r.scale, Color(0, 0, 0, 1), BELT_H - 1.0, c.y)
	for t in tracks:
		for c in t.carts:
			var p := Vector2(c.x, t.y)
			if s.visible_at(p, 50.0):
				var lit := 0.25 if s.near is Dictionary and s.near.get("c") == c else 0.0
				v.put("vx_pr_ore_cart", p + Vector2(0, sin(p.x * 0.5) * 0.25), 0.0, 1.0, Color(0, 0, lit, 1), 1.5, p.y)
