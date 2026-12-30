extends RefCounted
## How the land animals live when nobody bothers them (wildlife.gd owns and
## draws them, hunting.gd fights with them). Reached as fauna.life, on wild
## country only. A herd does things together:
##   feeds at a plant, drinks at a stream, and one of it stands guard, which
##   sees you sooner than the rest and sends all of them running;
##   lies down at noon and at night (rest);
##   runs for cover, out of your sight behind rocks, trees and ledges, and
##   stays there until it is quiet;
##   comes for a look at you when you stand still for a while.
## Stalkers, ravagers and rimeclaws hunt the herds. They mostly miss. One that
## made a kill eats, and notices less. Birds come down to whatever lies dead,
## so they show you where. A herd you hunted is smaller for RESTOCK seconds
## (sites store "hunted": {site: {kind: [play time, how many]}}).
##
## On the animal: act (what it is doing: feed, drink, rest, look, cover, chase, eat,
## or "" for wildlife.gd's own wandering), at (where), at_t (s left), den (the
## herd it was put down with).

const Gen := preload("res://src/planets/surface_gen.gd")
const STILL := 3.0               # s you stand still before they dare
const BOLD := 0.38               # how much nearer they let you come then
const LOOK_R := 330.0            # from this far they come to look
const GUARD := 1.35              # how much further the one on guard sees
const ALARM := 230.0             # the herd hears it this far
const WATER_R := 460.0
const PLANT_R := 150.0
const HIDE := [3.5, 7.0]         # s behind cover
const PREDATORS := ["stalker", "ravager", "rimeclaw"]
const FEAR := 120.0              # a herd bolts from a hunter this near
const CHASE_R := 400.0
const CHASE_T := 5.0
const REST := [10.0, 24.0]       # s between two chases
const CATCH := 0.3               # odds that a hunter in reach brings it down
const EATS := [14.0, 24.0]
const BLIND := 0.55              # how much of its notice a feeding hunter has
const PREY_HP := 130.0
const SMELL := 620.0             # birds find a body this far off
const RESTOCK := 1200.0
const LIERS := ["antler", "loper", "woolback", "tapir"]      # they lie down to rest (_r)

var w                            # wildlife.gd
var sc
var rng := RandomNumberGenerator.new()
var still := 0.0
var was := Vector2.INF
var banks: Array = []            # open ground by the water
var plants: Array = []
var scouts := 0.0                # s until the birds look round again

func _init(fauna):
	w = fauna
	sc = w.sc
	rng.seed = w.rng.seed ^ 0x2c61
	var nat = sc.map.get("nat", sc.map.get("nat_pre"))      # (hand-drawn sites list no gullies)
	if nat != null and w.land.get("fish", false):           # water runs in them here, not lava or dust
		for i in range(0, nat.size(), 7):
			if int(nat[i]) != Gen.NAT_GULLY:
				continue
			var c: Vector2 = (Vector2(i % Gen.W, i / Gen.W) + Vector2(0.5, 0.5)) * w.T
			for k in range(4):
				var to := Vector2.from_angle(PI * 0.5 * k)
				var q: Vector2 = c + to * 48.0
				if int(nat[Gen.idx(clampi(Gen.tile_of(q).x, 0, Gen.W - 1), clampi(Gen.tile_of(q).y, 0, Gen.H - 1))]) < Gen.NAT_GULLY and w._ok(q, 9.0):
					banks.append([q, c])
					break
	for e in sc.map.get("flora", []):
		plants.append(e[1])

## How many of a kind are missing here since your last hunt.
static func missing(sc_, kind: String) -> int:
	var e: Array = (sc_.g.sites.st().get_or_add("hunted", {}) as Dictionary).get(str(sc_.site.get("key", "")), {}).get(kind, [])
	return int(e[1]) if not e.is_empty() and float(sc_.g.S.get("play_time", 0.0)) - float(e[0]) < RESTOCK else 0

## You killed one.
func lost(a: Dictionary):
	var n := missing(sc, a.kind)
	var here: Dictionary = (sc.g.sites.st().get_or_add("hunted", {}) as Dictionary).get_or_add(str(sc.site.get("key", "")), {})
	here[a.kind] = [float(sc.g.S.get("play_time", 0.0)), n + 1]

func herd(a: Dictionary) -> Array:
	return w.beasts.filter(func(b): return b.kind == a.kind and b.den == a.den)

## Once a frame, before the animals move.
func tick(dt: float):
	var p: Vector2 = sc.player.p
	still = still + dt if was.distance_to(p) < 12.0 * dt + 0.01 and not sc.dead else 0.0
	was = p
	scouts -= dt
	if scouts <= 0.0:
		scouts = 2.5
		_birds()

## Moves an animal that has something to do. False: it wanders (wildlife.gd).
func step(a: Dictionary, dt: float) -> bool:
	if not a.has("hp") or a.kind == "bird" or a.fly > 0.0:
		return false
	if a.temper == "hunter":
		return _prowl(a, dt) if a.kind in PREDATORS else false
	var from := _danger(a)
	if from != Vector2.INF:
		_alarm(a, from)
	var act := str(a.get("act", ""))
	a.at_t = float(a.get("at_t", rng.randf_range(1.0, 6.0))) - dt
	if a.at_t <= 0.0:
		_choose(a)
		act = str(a.get("act", ""))
	if act == "":
		return false
	a.going = false
	var pace: Array = w.SPEC[a.kind]
	var d: Vector2 = a.at - a.p
	if d.length() > 7.0:
		a.head = false
		w.hunt._go(a, d.normalized(), pace[1] if act == "cover" else pace[0] * 1.15, dt)
		if not a.going and act != "cover":
			a.act = ""                          # no way through
		return true
	match act:
		"feed", "drink":
			a.head = not on_guard(a)
			if a.has("face_at") and a.head:
				a.face = rotate_toward(a.face, ((a.face_at as Vector2) - a.p).angle(), dt * 4.0)
		"rest":
			a.head = false
			a["lies"] = a.kind in LIERS and not on_guard(a)
		"look", "cover":
			a.head = false
			a.face = rotate_toward(a.face, ((sc.player.p as Vector2) - a.p).angle(), dt * 4.0)
	return true

## The last of a herd keeps its head up while the others eat.
func on_guard(a: Dictionary) -> bool:
	var h := herd(a)
	return h.size() > 2 and is_same(h[-1], a)

## What it should run from, or INF.
func _danger(a: Dictionary) -> Vector2:
	if a.run > 0.0 or str(a.get("act", "")) == "cover" and a.p.distance_to(a.at) > 7.0:
		return Vector2.INF
	var reach: float = w.SPEC[a.kind][2] * (GUARD if on_guard(a) else 1.0)
	var bold: float = BOLD if still > STILL else 1.0
	for th in w.threats:
		var mine: bool = float(th[1]) == 0.0
		var r: float = maxf(th[1], reach * (bold if mine else 1.0) + minf(0.0, th[1]))
		if a.p.distance_squared_to(th[0]) < r * r:
			return th[0]
	for b in w.beasts:
		if b.get("temper", "") == "hunter" and not b.get("deep", false) and str(b.get("act", "")) != "eat" and a.p.distance_squared_to(b.p) < FEAR * FEAR:
			return b.p
	return Vector2.INF

## All of them run, to one place.
func _alarm(a: Dictionary, from: Vector2):
	var hole := cover(a, from)
	for b in herd(a):
		if b.p.distance_to(a.p) > ALARM or b.st != "calm":
			continue
		if hole == Vector2.INF:
			b.act = ""                          # nowhere to hide: just away
			b.at_t = 3.0
			b.run = rng.randf_range(1.0, 1.9)
			b.dir = ((b.p as Vector2) - from).normalized().rotated(rng.randf_range(-0.4, 0.4))
			continue
		b.act = "cover"
		b.at = _beside(hole, b, 26.0)
		b.at_t = rng.randf_range(HIDE[0], HIDE[1]) + b.p.distance_to(b.at) / float(w.SPEC[b.kind][1])

## The nearest open ground that can't be seen from there.
func cover(a: Dictionary, from: Vector2) -> Vector2:
	var best := Vector2.INF
	var bd := INF
	for i in range(9):
		var q: Vector2 = a.p + Vector2.from_angle(TAU * i / 9.0 + rng.randf() * 0.6) * rng.randf_range(70.0, 210.0)
		var far: float = q.distance_to(a.p)
		if far < bd and q.distance_to(from) > a.p.distance_to(from) - 15.0 and w._ok(q, 9.0) and not sc.los(from, q):
			bd = far
			best = q
	return best

func _beside(p: Vector2, a: Dictionary, r: float) -> Vector2:
	for i in range(5):
		var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.3, 1.0) * r
		if w._ok(q, w.SPEC[a.kind][6]):
			return q
	return p

func _choose(a: Dictionary):
	var h := herd(a)
	if h.is_empty() or not is_same(h[0], a):
		a.act = ""                              # the first one leads, and it will be told
		a.at_t = rng.randf_range(5.0, 9.0)
		return
	var me: Vector2 = sc.player.p
	var what := ""
	var at := Vector2.ZERO
	var by := Vector2.ZERO
	var far: float = a.p.distance_to(me)
	var h_now: float = w.homes.at_h if w.homes != null else 10.0
	var low: float = w.homes.low if w.homes != null else 0.0       # they go down to drink when the sun is low
	if still > STILL and not sc.dead and far < LOOK_R and rng.randf() < 0.55:
		what = "look"
		at = me
	elif a.kind in LIERS and rng.randf() < _rests(h_now):
		what = "rest"
		at = a.den if a.p.distance_to(a.den) < 320.0 else a.p
	elif rng.randf() < 0.35 + 0.35 * low and not banks.is_empty():
		var b := _closest(a.p, banks.map(func(q): return q[0]), WATER_R)
		if b >= 0:
			what = "drink"
			at = banks[b][0]
			by = banks[b][1]
	if what == "" and rng.randf() < 0.6 and not plants.is_empty():
		var c: Array = plants.filter(func(q): return a.p.distance_to(q) < PLANT_R)
		if not c.is_empty():
			what = "feed"
			by = c[rng.randi() % c.size()]
			at = by
	var secs := rng.randf_range(7.0, 14.0) * (3.0 if what == "rest" else 1.0)
	for b in h:
		if b.st != "calm" or str(b.get("act", "")) == "cover":
			continue
		b.act = what
		b.erase("face_at")
		if what == "":
			b.at_t = rng.randf_range(4.0, 9.0)
			continue
		if what == "look":
			b.at = _beside(me + (b.p - me).normalized().rotated(rng.randf_range(-0.6, 0.6)) * float(w.SPEC[b.kind][2]) * 0.72, b, 14.0)
		else:
			b.at = _beside(at, b, 34.0 if h.size() > 2 else 16.0)
			if what != "rest":
				b.face_at = by
			b["lies"] = false
		b.at_t = secs + b.p.distance_to(b.at) / float(w.SPEC[b.kind][0])
		b.home = b.at

## How likely they are to lie down at this hour: most of the night, and some at noon.
static func _rests(h: float) -> float:
	return 0.85 if h > 22.0 or h < 4.5 else 0.4 if h > 11.5 and h < 14.5 else 0.0

func _closest(p: Vector2, all: Array, r: float) -> int:
	var out := -1
	for i in range(all.size()):
		if p.distance_to(all[i]) < r:
			r = p.distance_to(all[i])
			out = i
	return out

# ------------------------------------------------------- the ones that hunt

func _prowl(a: Dictionary, dt: float) -> bool:
	a.at_t = float(a.get("at_t", rng.randf_range(REST[0] * 0.4, REST[1]))) - dt
	match str(a.get("act", "")):
		"chase":
			var q: Dictionary = a.prey
			if a.at_t <= 0.0 or float(q.hp) <= 0.0 or a.home.distance_to(a.p) > CHASE_R * 1.4:
				_rest(a)
				return true
			a.going = false
			a.head = false
			w.hunt._go(a, (q.p - a.p).normalized(), float(w.SPEC[a.kind][1]) * 1.04, dt)
			if a.p.distance_to(q.p) < w.hunt.reach(a) + 9.0:
				if sc.contract.is_empty() and rng.randf() < CATCH:
					_fell(a, q)
				else:
					_rest(a)
			return true
		"eat":
			a.going = false
			a.head = true
			if a.at_t <= 0.0:
				_rest(a)
			return true
	if a.at_t > 0.0:
		return false
	var best := INF
	for b in w.beasts:
		if b.has("hp") and b.temper != "hunter" and not b.kind in w.FLIERS and not b.has("float") and not b.has("up") and not b.get("hid", false) and not b.alpha and float(b.max) < PREY_HP * (1.0 + 0.22 * float(sc.tier_n() - 1)) and a.p.distance_to(b.p) < minf(best, CHASE_R):
			best = a.p.distance_to(b.p)
			a.prey = b
	if best == INF:
		a.at_t = 6.0
	else:
		for b in herd(a):                        # a pack goes for the same one
			if b.st == "calm":
				b.prey = a.prey
				b.act = "chase"
				b.at_t = CHASE_T
	return true

func _rest(a: Dictionary):
	a.act = ""
	a.erase("prey")
	a.at_t = rng.randf_range(REST[0], REST[1])

## A hunter's kill: torn, but there for the taking if you dare.
func _fell(a: Dictionary, q: Dictionary):
	q.hp = 0.0
	q.blast = true
	w.beasts = w.beasts.filter(func(b): return not is_same(b, q))
	w.hunt.lay_down(q, "Something got here first.")
	for b in herd(a):
		b.act = "eat"
		b.erase("prey")
		b.at_t = rng.randf_range(EATS[0], EATS[1])

# ---------------------------------------------------------------- the birds

func _birds():
	var dead: Array = sc.drops.filter(func(d): return d.has("an") and not (d.items as Array).is_empty() and d.p.distance_to(sc.player.p) > 110.0)
	if dead.is_empty():
		return
	for a in w.beasts:
		if a.kind == "bird" and a.fly <= 0.0 and rng.randf() < 0.3:
			var i := _closest(a.p, dead.map(func(d): return d.p), SMELL)
			if i >= 0 and a.p.distance_to(dead[i].p) > 60.0:
				a.perch = _beside(dead[i].p, a, 34.0)
				a.dir = ((a.perch as Vector2) - a.p).normalized()
				a.fly = 5.0
