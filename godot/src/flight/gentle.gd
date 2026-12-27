extends RefCounted
## The gentle animals of open space (g.gentle), about the size of a ship. They
## live where they belong (PLACES), hurt nobody and can't be hunted:
##   whale   star whales, a mother and her calf, on their long way round a planet.
##           Fly close behind one and its wake carries you on (wake_mult()).
##   turtle  the garden turtle, grazing from rock to rock in a belt. Hold your
##           mining laser on it (takes()) and the crust of ore comes off its shell.
##   dragon  leaf dragons, hidden among drifting leaves. Lie still and one comes
##           out and leads you to a find.
##   cuttle  painted cuttlefish. They come to look at a slow ship and take on its
##           paint; in a fight one hides you in its ink.
## Where they are follows from the planet's number and the clock (homes()). Store
## gentle: {met: {kind: true}, seen: {home: true}, gave: {home: when}}. Models in
## parts: art/voxel/pipeline/space_gentle.py.

const Limbs := preload("res://src/art/limbs.gd")
const Refit := preload("res://src/core/refit.gd")
const N := "vx_gen_"
const VOX := 1.5
const PLACES := {
	"whale": {"frozen": 0.7, "ocean": 0.7, "temperate": 0.6, "gas": 0.6},
	"turtle": {"temperate": 0.5, "desert": 0.6, "metallic": 0.6, "volcanic": 0.5},
	"dragon": {"anomalous": 0.75, "crystalline": 0.75, "magnetic": 0.7, "toxic": 0.6},
	"cuttle": {"gas": 0.5, "toxic": 0.5, "volcanic": 0.45, "magnetic": 0.4, "anomalous": 0.4, "desert": 0.35, "metallic": 0.35, "ocean": 0.3},
}
const NAMES := {"whale": "Star whales", "turtle": "Garden turtle", "dragon": "Leaf dragon", "cuttle": "Painted cuttlefish"}
const ONE := {"whale": "Star whale", "turtle": "Garden turtle", "dragon": "Leaf dragon", "cuttle": "Painted cuttlefish"}
const REACH := 380.0
const COLS := {"whale": Color("#7fe9ff"), "turtle": Color("#a8cc62"), "dragon": Color("#e8d27a"), "cuttle": Color("#ff9a7a")}
const FIRST := {
	"whale": "Star whales, a mother and her calf. Fly close behind them and their wake will carry you",
	"turtle": "A garden turtle. Its shell is crusted with ore, and it likes having that lasered off",
	"dragon": "Something is hiding among those leaves. Lie still and it may come out",
	"cuttle": "Painted cuttlefish. Go slowly and they will come and look at your ship",
}
const SEE := 1600.0
const MEET := 520.0
const FAST := 230.0               # a ship this fast scares the shy ones
const SLOW := 110.0
const STILL := 2.5
const AGAIN := 1200.0             # s until one gives you something again
const WAKE_T := 25.0
const WAKE := 1.35
const RING := 0.017               # how fast whales go round a planet, radians a second
const CRUST := 10
const SCRUB := 0.9                # s of your laser for each piece of it
const ORE := 4
const FINDS := ["amber", "geode", "pearl", "stormglass"]
const LEAD := 950.0               # how far a dragon takes you
const LIVES := {"whale": 1400.0, "turtle": 1100.0, "dragon": 380.0, "cuttle": 260.0}       # for a small ship's guns, as in space_life_data.gd
const HALF := {"whale": Vector2(110, 26), "turtle": Vector2(48, 40), "dragon": Vector2(62, 45), "cuttle": Vector2(42, 24)}       # half its length and width
const FLEE := {"whale": 130.0, "turtle": 75.0, "dragon": 170.0, "cuttle": 240.0}
const BODY := {      # [item of loadout.gd LOOT, least, most], as from a grown one
	"whale": [["meat", 5, 8], ["hide", 4, 6], ["lumen", 1, 2]],
	"turtle": [["chitin", 5, 7], ["meat", 3, 5]],
	"dragon": [["pelt", 2, 3], ["meat", 1, 2], ["gland", 1, 1]],
	"cuttle": [["meat", 1, 3], ["gland", 1, 2], ["hide", 1, 1]],
}
const BACK := 7200.0               # s until there are as many again as before you hunted them
const PARTS := {"head": Vector3(29, 0, -3), "fin": Vector3(24, -24, -4.5), "hind": Vector3(-29.5, -17, -4.5)}      # of the turtle, where they join the shell

var g
var store_key := "gentle"
var groups := {}                  # home -> {h, list, and what they are at}
var inks: Array = []              # {p, t, s}
var bodies: Array = []            # {k, b, p, items, t}
var quarry := {}                  # the one your guns are on
var was_held := false
var wi_was := -1
var still := 0.0
var wake := 0.0
var t := 0.0
var rng := RandomNumberGenerator.new()
var homes_of := {}

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"met": {}, "seen": {}, "gave": {}, "dead": {}}

func store_migrate(s: Dictionary, _from_version: int):
	s.merge(store_default())

func st() -> Dictionary:
	return g.stores.section(self)

func clear():
	groups = {}
	bodies = []
	quarry = {}
	was_held = false
	inks = []
	still = 0.0
	wake = 0.0

# ---------------------------------------------------------------- where

## Who lives round planet wi: [{id, k, p}].
func homes(wi: int) -> Array:
	var key := "%d:%d" % [int(g.db.galaxy_seed), wi]
	if not homes_of.has(key):
		var out: Array = []
		var r := RandomNumberGenerator.new()
		r.seed = wi * 4099 + 311
		var type := str(g.db.planets[wi].type)
		var a := r.randf() * TAU
		for k in PLACES:
			var yes: bool = r.randf() < float(PLACES[k].get(type, 0.0))
			var p := Vector2.from_angle(a) * r.randf_range(1500.0, 2500.0)
			a += TAU * r.randf_range(0.2, 0.3)          # each on a side of its own
			if yes and (k != "turtle" or g.rocks.belt(wi) != "none"):
				out.append({"id": "%d:%s" % [wi, k], "k": k, "p": g.mothers.clear_spot(wi, p)})
		homes_of[key] = out
	return homes_of[key]

## Where a home is now: whales travel.
func now(h: Dictionary, ahead := 0.0) -> Vector2:
	return (h.p as Vector2).rotated((float(g.S.get("play_time", 0.0)) + ahead) * RING) if h.k == "whale" else h.p

## For the maps: the ones you have seen.
func marks(wi: int) -> Array:
	return homes(wi).filter(func(h): return st().seen.has(h.id) and not bare(h)).map(func(h):
		return {"p": groups[h.id].list[0].p if groups.has(h.id) else now(h), "k": h.k, "name": NAMES[h.k], "col": COLS[h.k]})

func ready_to_give(id: String) -> bool:
	return float(g.S.play_time) - float(st().gave.get(id, -1.0e9)) > AGAIN

## How big each of a group is, the oldest first.
func _sizes(h: Dictionary) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(h.id)
	return {"whale": [1.0, 0.52] if r.randf() < 0.6 else [1.0, 0.9, 0.5], "turtle": [0.95], "dragon": [0.95, 0.7] if r.randf() < 0.5 else [0.95], "cuttle": [0.8, 0.62, 0.7].slice(0, r.randi_range(2, 3))}[h.k]

func _come(h: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(h.id)
	var sizes := _sizes(h).slice(dead(h.id))
	var c := now(h)
	var list: Array = []
	for i in range(sizes.size()):
		var a := (c.angle() + PI * 0.5) if h.k == "whale" else r.randf() * TAU
		list.append({"p": c + (Vector2(190, 90) if h.k == "dragon" else Vector2.from_angle(a + 2.2) * 130.0) * i, "a": a, "s": sizes[i], "z": {"whale": 60.0, "turtle": 34.0, "dragon": 10.0, "cuttle": 16.0}[h.k] - 14.0 * i, "beat": r.randf() * TAU, "ph": r.randf() * TAU, "pace": 0.0, "scare": 0.0, "face": 1.0, "lean": 0.0, "col": 0.0, "flee": 0.0, "hurt": 0.0, "hp": 1.0, "max": 1.0})
		list[-1].max = LIVES[h.k] * float(sizes[i]) * g.life.toughness()
		list[-1].hp = list[-1].max
	var leaves: Array = []
	if h.k == "dragon":
		for i in range(16):
			leaves.append([c + Vector2.from_angle(i * 2.4) * (40.0 + 46.0 * sqrt(i)), r.randf_range(-20.0, 30.0), r.randf() * TAU, r.randf_range(0.6, 1.1)])
	return {"h": h, "list": list, "leaves": leaves, "do": "", "to": c, "wait": 0.0, "crust": 0 if ready_to_give(h.id) else CRUST, "scrub": 0.0, "lit": 0.0}

# ---------------------------------------------------------------- a step

func step(dt: float):
	t += dt
	wake = maxf(0.0, wake - dt)
	if g.lightspeed.busy() or g.deep.inside():
		groups = {}
		inks = []
		return
	var me: Vector2 = g.S.player
	var hs := homes(int(g.S.current))
	for id in groups.keys():
		if not hs.any(func(h): return h.id == id) or me.distance_to(groups[id].list[0].p) > SEE * 1.3:
			groups.erase(id)
	for i in range(inks.size() - 1, -1, -1):
		inks[i].t += dt
		if float(inks[i].t) > 7.0:
			inks.remove_at(i)
	if wi_was != int(g.S.current):
		wi_was = int(g.S.current)
		bodies = []
	_step_bodies(dt)
	_sight()
	var pace: float = (g.S.velocity as Vector2).length()
	still = still + dt if pace < 45.0 else 0.0
	for h in hs:
		if not groups.has(h.id):
			if me.distance_to(now(h)) > SEE or _chain_by(h) or bare(h):
				continue
			groups[h.id] = _come(h)
		var q: Dictionary = groups[h.id]
		var near := INF
		for b in q.list:
			near = minf(near, me.distance_to(b.p))
			b.scare = maxf(0.0, float(b.scare) - dt)
			b.hurt = maxf(0.0, float(b.hurt) - dt * 0.3)
		if near < MEET:
			st().seen[h.id] = true
			if not st().met.has(h.k):
				st().met[h.k] = true
				g.notify(FIRST[h.k], COLS[h.k])
		if q.list.any(func(b): return float(b.flee) > 0.0):
			_flee(q, me, dt)
			continue
		match str(h.k):
			"whale": _whales(q, me, pace, dt)
			"turtle": _turtle(q, me, dt)
			"dragon": _dragons(q, me, pace, near, dt)
			"cuttle": _cuttles(q, me, pace, dt)

## You have killed all of them.
func bare(h: Dictionary) -> bool:
	return dead(h.id) >= _sizes(h).size()

## The Chain is by its home now: it stays away until that has moved on.
func _chain_by(h: Dictionary) -> bool:
	var c: Dictionary = g.drifter.where(int(g.S.current))
	return not c.is_empty() and (c.p as Vector2).distance_to(now(h)) < 1600.0

# ------------------------------------------------------------ hunting them

## Where you see one.
func middle(b: Dictionary) -> Vector2:
	return (b.p as Vector2) - Vector2(0, float(b.z) * 0.5)

## Only a trigger pressed with one in your sights shoots at it: nobody hits one
## by accident while mining, cleaning the turtle or in a fight.
func _sight():
	var held: bool = g.dogfight.trigger_held and not g.pilot.engaged()
	if not held:
		quarry = {}
	elif not was_held:
		var me: Vector2 = g.S.player
		for q in groups.values():
			for b in q.list:
				var p := middle(b)
				var wide: float = (HALF[q.h.k].x + HALF[q.h.k].y) * 0.5 * float(b.s)
				var on: bool = p.distance_to(g.dogfight.face_at) < wide if g.dogfight.face_at != null else absf(angle_difference(float(g.S.facing), (p - me).angle())) < atan2(wide * 0.7, me.distance_to(p))
				if on and me.distance_to(p) < REACH and not _scrubbing(q) and not g.life._blocked(me, p):
					quarry = b
	if not quarry.is_empty() and (float(quarry.hp) <= 0.0 or (quarry.p as Vector2).distance_to(g.S.player) > REACH * 1.5):
		quarry = {}
	was_held = held

func hunting() -> bool:
	return not quarry.is_empty() and g.dogfight.trigger_held

## A shot of yours from a to b: does it meet one? (dogfight.gd)
func struck(a: Vector2, b: Vector2, dmg: float) -> bool:
	if quarry.is_empty():
		return false
	for id in groups.keys():
		var q: Dictionary = groups[id]
		for one in q.list:
			var s: Vector2 = HALF[q.h.k] * float(one.s)
			var ax := Vector2.from_angle(one.a if q.h.k != "dragon" else PI * 0.5) * maxf(0.0, s.x - s.y)
			var m := middle(one)
			var c := Geometry2D.get_closest_points_between_segments(a, b, m - ax, m + ax)
			if c[0].distance_to(c[1]) < s.y + 5.0:
				_hurt(q, one, dmg, c[0])
				return true
	return false

func _hurt(q: Dictionary, b: Dictionary, dmg: float, at: Vector2):
	b.hp = float(b.hp) - dmg
	b.hurt = 1.0
	for o in q.list:                     # all of them flee, and none trusts you for a while
		o.flee = 9.0
	st().gave[q.h.id] = float(g.S.play_time)
	q["do"] = ""
	g.life.startle(b.p, 500.0)
	if not g.smoke:
		g.fx_spark(at, COLS[q.h.k], 1.0)
	if float(b.hp) <= 0.0:
		_die(q, b)

func _die(q: Dictionary, b: Dictionary):
	q.list.erase(b)
	quarry = {}
	var items := {}
	for e in BODY[q.h.k]:
		items[e[0]] = maxi(1, roundi(rng.randi_range(int(e[1]), int(e[2])) * minf(1.0, float(b.s) * 1.1)))
	bodies.append({"k": q.h.k, "name": ONE[q.h.k], "b": b, "p": b.p, "items": items, "clean": false, "t": 0.0, "spin": rng.randf_range(-0.12, 0.12), "s": b.s})
	st().get_or_add("dead", {})[q.h.id] = [float(g.S.play_time), dead(q.h.id) + 1]
	g.S.stats["hunted"] = int(g.S.stats.get("hunted", 0)) + 1
	g.audio.play("beast_hurt", Vector2.ZERO)
	if q.list.is_empty():
		groups.erase(q.h.id)

## How many of a group you have killed, until others come.
func dead(id: String) -> int:
	var e: Array = st().get("dead", {}).get(id, [-1.0e9, 0])
	return int(e[1]) if float(g.S.play_time) - float(e[0]) < BACK else 0

func _flee(q: Dictionary, me: Vector2, dt: float):
	for b in q.list:
		b.flee = maxf(0.0, float(b.flee) - dt)
		var away: Vector2 = ((b.p as Vector2) - me).normalized()
		if q.h.k == "dragon":
			b.pace = lerpf(float(b.pace), FLEE.dragon, minf(1.0, dt * 2.0))
			b.p = (b.p as Vector2) + away * float(b.pace) * dt
			b.face = move_toward(float(b.face), signf(away.x), dt * 3.0)
			b.beat = float(b.beat) + dt * 4.0
		else:
			_go(b, (b.p as Vector2) + away * 400.0, FLEE[q.h.k], 1.4, dt)

## The dead drift; fly over one to haul it in, as with the wild animals.
func _step_bodies(dt: float):
	var me: Vector2 = g.S.player
	for d in bodies.duplicate():
		d.t = float(d.t) + dt
		d.b.a = float(d.b.a) + float(d.spin) * dt
		if me.distance_to(d.p) < g.life.HAUL + HALF[d.k].x * 0.5 and float(d.t) > 0.6 and not g.combat.flag_down():
			d.p = (d.p as Vector2).lerp(me, minf(1.0, dt * 5.0))
			d.haul = float(d.get("haul", 0.0)) + dt
			d.b.s = float(d.s) * (1.0 - 0.75 * clampf(float(d.haul) / 0.7, 0.0, 1.0))
			if float(d.haul) > 0.7:
				bodies.erase(d)
				g.life.take(d)
		elif float(d.t) > g.life.BODY_T:
			bodies.erase(d)
		d.b.p = d.p

# ------------------------------------------ with the wild animals (space_life.gd)

const COMPANY := 750.0             # fish this near a whale or the turtle may join it

## A small shy fish joins a whale on its way, or cleans the turtle's shell.
func join(f: Dictionary, herd: Vector2) -> bool:
	for q in groups.values():
		if q.h.k in ["whale", "turtle"]:
			var b: Dictionary = q.list[0]
			if (b.p as Vector2).distance_to(f.p) < COMPANY and (b.p as Vector2).distance_to(herd) < COMPANY and rng.randf() < 0.7:
				f.friend = b
				var a := rng.randf() * TAU
				f.at = Vector2.from_angle(a) * rng.randf_range(40.0, 75.0) if q.h.k == "turtle" else Vector2(rng.randf_range(-170.0, 40.0), rng.randf_range(65.0, 110.0) * signf(sin(a)))
				return true
	return false

## Its place beside the one it has joined.
func beside(f: Dictionary) -> Vector2:
	return (f.friend.p as Vector2) + (f.at as Vector2).rotated(float(f.friend.a))

## The far side of a turtle, for a small fish that is scared.
func shelter(f: Dictionary, from: Vector2) -> Vector2:
	for q in groups.values():
		if q.h.k == "turtle" and f.has("friend"):
			var p: Vector2 = q.list[0].p
			if p.distance_to(f.p) < 300.0:
				return p + (p - from).normalized() * 85.0
	return Vector2.INF

## Nothing hunts near a whale.
func calm(p: Vector2) -> bool:
	return groups.values().any(func(q): return q.h.k == "whale" and (q.list[0].p as Vector2).distance_to(p) < 600.0)

## The ink is for the animals after you as well.
func _lose_hunters():
	for h in g.life.herds.values():
		for f in h.list:
			f.mad = 0.0
			f.near = 0.0

## Swim towards a place, turning no faster than such a body can.
func _go(b: Dictionary, to: Vector2, speed: float, nimble: float, dt: float):
	var o: Vector2 = to - (b.p as Vector2)
	var want := speed * clampf(o.length() / 60.0, 0.0, 1.0)
	b.pace = lerpf(float(b.pace), want, minf(1.0, dt * 1.2))
	var turn := 0.0
	if o.length() > 12.0:
		turn = clampf(angle_difference(float(b.a), o.angle()) * 1.6, -nimble, nimble)
	b.a = wrapf(float(b.a) + turn * dt, -PI, PI)
	b.lean = lerpf(float(b.lean), turn / nimble, minf(1.0, dt * 2.0))
	b.p = (b.p as Vector2) + Vector2.from_angle(b.a) * float(b.pace) * maxf(0.25, cos(angle_difference(float(b.a), o.angle()))) * dt
	b.beat = float(b.beat) + dt * (0.9 + float(b.pace) * 0.022) / sqrt(float(b.s))

func _whales(q: Dictionary, me: Vector2, pace: float, dt: float):
	var lead: Dictionary = q.list[0]
	_go(lead, now(q.h, 6.0), 62.0, 0.35, dt)
	for i in range(1, q.list.size()):
		var b: Dictionary = q.list[i]
		var by := Vector2(-40.0 - 40.0 * i, (105.0 + 35.0 * sin(t * 0.13)) * (1.0 if i % 2 else -1.0)).rotated(lead.a)
		_go(b, (lead.p as Vector2) + by + Vector2.from_angle(lead.a) * 70.0, 80.0, 0.7, dt)
	for b in q.list:
		var o: Vector2 = (me - (b.p as Vector2)).rotated(-float(b.a))
		if o.x < 40.0 and o.x > -330.0 and absf(o.y) < 95.0 and pace > 30.0 and absf(angle_difference(float(b.a), (g.S.velocity as Vector2).angle())) < 0.9:
			if wake <= 0.0:
				g.notify("You are in the whale's wake: faster for a while", COLS.whale)
				g.audio.play("warp", Vector2.ZERO, -10.0, 0.6)
			wake = WAKE_T

## What the wake makes of your top speed (ship.gd).
func wake_mult() -> float:
	return lerpf(1.0, WAKE, clampf(wake / 3.0, 0.0, 1.0))

func _turtle(q: Dictionary, me: Vector2, dt: float):
	var b: Dictionary = q.list[0]
	var wi := int(g.S.current)
	q.lit = maxf(0.0, float(q.lit) - dt * 3.0)
	if _scrubbing(q):
		b.beat = float(b.beat) + dt * 0.5
		b.pace = 0.0
		q.lit = 1.0
		q.scrub = float(q.scrub) + dt
		g.add_beam(me, spot(q), Color("#a1ffe1"), 2.0, "beam", true)
		if float(q.scrub) >= SCRUB:
			q.scrub = 0.0
			var p := spot(q)
			q.crust = int(q.crust) + 1
			g.rocks.spawn_ore(g.S.worlds[wi], p, _ore(b.p), ORE, (me - p).normalized() * 45.0)
			g.audio.play("ar_crack", p, -6.0, 0.9 + 0.03 * int(q.crust))
			if int(q.crust) >= CRUST:
				st().gave[q.h.id] = float(g.S.play_time)
				g.notify("Its shell is clean, and the turtle looks pleased. The ore is yours", COLS.turtle)
				g.audio.play("loot_2", Vector2.ZERO)
		return
	q.wait = float(q.wait) - dt
	if float(q.wait) <= 0.0:                    # on to the next rock
		q.wait = rng.randf_range(35.0, 55.0)
		var by: Vector2 = q.h.p                 # by the herd it lives beside, if there is one
		for h in g.life.about(wi):
			if h.giant == "" and h.water != "wreck" and by.distance_to(h.p) < 1500.0:
				by = h.p
				break
		var all: Array = g.rocks.query(wi, by, 520.0).filter(func(r): return float(r.size) > 18.0)
		q.to = q.h.p
		if not all.is_empty():
			var r: Dictionary = all[rng.randi() % all.size()]
			q.to = (r.p as Vector2) + ((b.p as Vector2) - (r.p as Vector2)).normalized() * (float(r.size) + 70.0)
	_go(b, q.to, 34.0, 0.4, dt)

func _ore(p: Vector2) -> int:
	var r: Dictionary = g.rocks.nearest(int(g.S.current), p, 900.0)
	return 0 if r.is_empty() else int(g.rocks.pick_type(r))

## Where on its shell your laser works.
func spot(q: Dictionary) -> Vector2:
	var b: Dictionary = q.list[0]
	var i := mini(int(q.crust), CRUST - 1)
	return (b.p as Vector2) + (Vector2.from_angle(i * 2.4) * 9.0 * sqrt(i + 1.0)).rotated(b.a) * float(b.s) * VOX - Vector2(0, float(b.z) * 0.5)

func _scrubbing(q: Dictionary) -> bool:
	if q.h.k != "turtle" or int(q.crust) >= CRUST or not g.dogfight.trigger_held or g.pilot.engaged():
		return false
	var b: Dictionary = q.list[0]
	var me: Vector2 = g.S.player
	if me.distance_to(b.p) > 300.0:
		return false
	if g.dogfight.face_at != null:
		return (b.p as Vector2).distance_to(g.dogfight.face_at) < 95.0
	return absf(angle_difference(float(g.S.facing), (b.p as Vector2 - me).angle())) < atan2(75.0, me.distance_to(b.p))

## Your trigger is for the turtle's shell, not for the rocks (game.gd).
func takes() -> bool:
	return hunting() or groups.values().any(_scrubbing)

func _dragons(q: Dictionary, me: Vector2, pace: float, near: float, dt: float):
	var home: Vector2 = q.h.p
	if q.do != "" and (near < 420.0 and pace > FAST * 1.3 or g.dogfight.in_fight()):
		q.do = ""
		for b in q.list:
			b.scare = 4.0
	if q.do == "" and still > STILL and me.distance_to(home) < 620.0 and not g.dogfight.in_fight():
		if ready_to_give(q.h.id):
			q.do = "lead"
			q.to = g.mothers.clear_spot(int(g.S.current), home + (home - me).normalized().rotated(0.5) * LEAD)
			g.notify("It has come out, and it wants you to follow", COLS.dragon)
		else:
			q.do = "look"
	if q.do == "look" and me.distance_to(home) > 700.0:
		q.do = ""
	for i in range(q.list.size()):
		var b: Dictionary = q.list[i]
		var to := home + Vector2.from_angle(t * 0.07 + float(b.ph)) * 34.0 + Vector2(190.0 * i, 90.0 * i)
		var speed := 170.0 if float(b.scare) > 0.0 else 40.0
		if q.do == "lead":
			to = (q.to as Vector2) + Vector2(-150.0 * i, 130.0 * i)
			speed = 105.0 if near < 430.0 else 0.0          # it waits for you
		elif q.do == "look":
			to = me + Vector2.from_angle(t * 0.12 + i * 2.6) * 190.0
			speed = 60.0
		var o: Vector2 = to - (b.p as Vector2)
		b.pace = lerpf(float(b.pace), speed * clampf(o.length() / 70.0, 0.0, 1.0), minf(1.0, dt * 1.5))
		b.p = (b.p as Vector2) + o.normalized() * float(b.pace) * dt
		var look: float = (me.x - (b.p as Vector2).x) if speed == 0.0 or q.do == "look" else o.x
		if absf(look) > 30.0:
			b.face = move_toward(float(b.face), signf(look), dt * 1.6)
		b.lean = lerpf(float(b.lean), clampf(o.normalized().y * float(b.pace) / 90.0, -0.5, 0.5), minf(1.0, dt * 1.5))
		b.beat = float(b.beat) + dt * (1.1 + float(b.pace) * 0.02)
	if q.do == "lead" and (q.list[0].p as Vector2).distance_to(q.to) < 45.0 and near < 430.0:
		q.do = "look"
		st().gave[q.h.id] = float(g.S.play_time)
		var k: String = FINDS[absi(hash(q.h.id + str(int(g.S.play_time)))) % FINDS.size()]
		g.odd.loose.append({"k": k, "p": q.to, "v": (me - (q.to as Vector2)).normalized() * 60.0, "t": g.odd.GONE, "wi": int(g.S.current)})
		var herds: Array = g.life.chart(int(g.S.current), q.to, 2600.0)       # it knows where the others live
		g.notify("This is what it wanted to show you" + (". The herds round here are on your map now" if int(herds[0]) + int(herds[1]) > 0 else ""), COLS.dragon)
		g.audio.play("loot_2", Vector2.ZERO)

func _cuttles(q: Dictionary, me: Vector2, pace: float, dt: float):
	var fight: bool = g.dogfight.in_fight() or g.life.hunted()
	for i in range(q.list.size()):
		var b: Dictionary = q.list[i]
		var gap: float = me.distance_to(b.p)
		if not fight and gap < 260.0 and pace > FAST * 1.3:
			b.scare = 3.0
		var a: float = t * 0.16 + i * TAU / q.list.size()
		var to: Vector2 = (q.h.p as Vector2) + Vector2.from_angle(a) * (170.0 + 60.0 * sin(t * 0.2 + float(b.ph)))
		var speed := 46.0
		if float(b.scare) > 0.0:
			to = (b.p as Vector2) + ((b.p as Vector2) - me).normalized() * 300.0
			speed = 240.0
		elif fight and gap < 900.0:
			to = me
			speed = 230.0
		elif pace < SLOW and me.distance_to(q.h.p) < 900.0:
			to = me + Vector2.from_angle(a) * 165.0
			speed = 95.0
		for c in q.list:
			var d: Vector2 = (b.p as Vector2) - (c.p as Vector2)
			if not is_same(b, c) and d.length() < 120.0:
				to += d.normalized() * (120.0 - d.length()) * 2.0
		_go(b, to, speed, 1.3, dt)
		b.col = move_toward(float(b.col), 1.0 if gap < 330.0 and float(b.scare) <= 0.0 else 0.0, dt * 0.3)
		if fight and gap < 330.0 and ready_to_give(q.h.id):
			st().gave[q.h.id] = float(g.S.play_time)
			inks.append({"p": me, "t": 0.0, "s": rng.randi() % 100})
			g.abilities.hide_in_ink()
			_lose_hunters()
			g.notify("The cuttlefish has hidden you in its ink. They have lost you, until you fire", COLS.cuttle)

# -------------------------------------------------------------- drawing

## One part: it hangs from `from` {o, b, j, s} at `at`, a place on the animal
## (its own joint, if none is given), turned by `turn`. Gives the frame for
## what hangs from it.
func _part(v, name: String, from: Dictionary, turn := Basis.IDENTITY, at = null, k := 1.0, order := 0.0) -> Dictionary:
	var m = v.sprite(N + name)
	if m == null:
		return from
	var j: Vector3 = _v3(m.joint) if at == null else at
	var o: Vector3 = (from.o as Vector3) + (from.b as Basis) * (j - (from.j as Vector3)) * VOX * float(from.s)
	var way: Basis = (from.b as Basis) * turn
	v.put_limb(N + name, o, way, _v3(m.pivot), float(from.s) * k, 0.0, float(from.y) + order)
	return {"o": o, "b": way, "j": j, "s": from.s, "y": from.y, "spots": m.get("spots", [])}

static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

const MIRROR := Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, 1))
const X := Vector3(1, 0, 0)
const Y := Vector3(0, 1, 0)
const Z := Vector3(0, 0, 1)

func _frame(b: Dictionary, way: Basis, bob := 0.0) -> Dictionary:
	return {"o": Vector3(b.p.x, b.p.y, float(b.z) + bob), "b": way, "j": Vector3.ZERO, "s": float(b.s), "y": float(b.p.y) + float(b.z)}

func draw_voxel(v):
	if float(g.zoom) < 0.2:
		return
	for d in bodies:
		if g.drawer.visible(d.p, 190.0):
			call("_draw_" + str(d.k), v, {"crust": CRUST, "lit": 0.0}, d.b)
	for q in groups.values():
		for l in q.leaves:
			if g.drawer.visible(l[0], 60.0):
				var a: float = float(l[2]) + 0.35 * sin(t * 0.5 + float(l[2]) * 3.0)
				_part(v, "dragon_leaf", {"o": Vector3(l[0].x, l[0].y, l[1]), "b": Basis(Z, a) * Basis(X, 0.5 * sin(t * 0.4 + a)), "j": Vector3.ZERO, "s": l[3], "y": l[0].y + float(l[1])}, Basis.IDENTITY, Vector3.ZERO)
		for b in q.list:
			if g.drawer.visible(b.p, 190.0):
				call("_draw_" + str(q.h.k), v, q, b)

func _draw_whale(v, _q: Dictionary, b: Dictionary):
	var w := float(b.beat)
	var way := Basis(Z, b.a) * Basis(X, 0.35 * float(b.lean)) * Basis(Y, 0.05 * sin(w - 0.4))
	var f := _frame(b, way, 5.0 * sin(w))
	for s in [1, -1]:                           # flippers first, under it
		var row := Basis(Z, 0.10 * sin(w * 0.5)) * Basis(X, 0.30 + 0.28 * sin(w * 0.5 + 0.4))
		var side := {"o": f.o, "b": (f.b as Basis) * (Basis.IDENTITY if s > 0 else MIRROR), "j": Vector3.ZERO, "s": f.s, "y": f.y}
		_part(v, "whale_fin", side, row, Vector3(34.0, 12.0, -4.0), 1.0, -1.0)
	_part(v, "whale_0", f, Basis.IDENTITY, null, 1.0, 0.2)
	var mid := _part(v, "whale_1", f, Basis(Y, 0.13 * sin(w - 1.0)) * Basis(Z, -0.10 * float(b.lean)), null, 1.0, 0.1)
	_part(v, "whale_2", mid, Basis(Y, 0.30 * sin(w - 1.9)) * Basis(Z, -0.14 * float(b.lean)))
	v.add_light(b.p, float(b.z) + 50.0, 190.0 * float(b.s), COLS.whale, 0.35)

func _draw_turtle(v, q: Dictionary, b: Dictionary):
	var w := float(b.beat)
	var f := _frame(b, Basis(Z, b.a) * Basis(X, 0.2 * float(b.lean) + 0.04 * sin(w)) * Basis(Y, 0.05 * sin(w)), 3.0 * sin(w))
	var row := 0.42 * sin(w)
	for s in [1, -1]:
		var side := {"o": f.o, "b": (f.b as Basis) * (Basis.IDENTITY if s > 0 else MIRROR), "j": Vector3.ZERO, "s": f.s, "y": f.y}
		_part(v, "turtle_fin", side, Basis(Z, -0.22 * cos(w)) * Basis(X, row), PARTS.fin, 1.0, -1.0)
		_part(v, "turtle_hind", side, Basis(Z, 0.22 * sin(w + 1.0)), PARTS.hind, 1.0, -1.0)
	_part(v, "turtle_head", f, Basis(Z, 0.45 * float(b.lean) + 0.08 * sin(w * 0.37)), PARTS.head, 1.0, -0.5)
	var shell := _part(v, "turtle_shell", f)
	for i in range(int(q.crust), shell.spots.size()):
		var c: Array = shell.spots[i]
		_part(v, "turtle_crust", shell, Basis(Z, c[3]), Vector3(c[0], c[1], c[2]), c[4], 0.3)
	v.add_light(b.p, float(b.z) + 60.0, 150.0, Color("#8fd8ff"), 0.35)
	if float(q.lit) > 0.0:
		v.add_light(spot(q), float(b.z) + 40.0, 110.0, Color("#a1ffe1"), 1.4 * float(q.lit))

func _draw_dragon(v, _q: Dictionary, b: Dictionary):
	var w := float(b.beat)
	var turned := float(b.face)
	turned = signf(turned if turned != 0.0 else 1.0) * maxf(0.12, absf(turned))       # it turns round like a leaf
	var way := Basis(Vector3(turned, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
	var f := _frame(b, Basis(Z, float(b.lean) * signf(turned) + 0.06 * sin(w * 0.6)) * way, 4.0 * sin(w * 0.7))
	var body := _part(v, "dragon_1", f)
	var ends := [body, _part(v, "dragon_0", body, Basis(Z, 0.10 * sin(w * 0.8 + 0.6)), null, 1.0, 0.1), _part(v, "dragon_2", body, Basis(Z, 0.16 * sin(w * 0.8 - 1.0)), null, 1.0, -0.1)]
	var n := 0
	for e in ends:
		for c in e.spots:
			n += 1
			var a := float(c[3]) + 0.24 * sin(w * 0.9 + n * 1.3)
			_part(v, "dragon_leaf", e, Basis(Z, a) * Basis(X, 0.45 * sin(w * 0.7 + n)) * Basis(Y, 0.18 * sin(w * 0.8 + n * 2.0)), Vector3(c[0], c[1], c[2]), c[4], -1.0)
	v.add_light(b.p, float(b.z) + 60.0, 170.0, COLS.dragon, 0.35)

func paint() -> Color:
	var c: Color = Refit.paint_color(g.S, int(g.S.hull_id))
	return c if c.a > 0.0 else Color("#cdd6dc")

func _draw_cuttle(v, _q: Dictionary, b: Dictionary):
	var w := float(b.beat)
	var f := _frame(b, Basis(Z, b.a), 3.0 * sin(w * 0.8))
	var tint: Color = Color(0, 0, 0, 1) if float(b.col) < 0.03 else v.energy(paint(), 0.0, 0.55 * float(b.col))
	var m = v.sprite(N + "cuttle_1")
	if m == null:
		return
	var i := 0
	var each: int = m.spots.size() / 2
	for c in m.spots:                          # the skirt: a wave runs back along it
		var u := i % each
		var roll := 0.42 * sin(w * 2.6 + u * 0.75)
		_part(v, "cuttle_flap", f, Basis(Z, c[3]) * Basis(Y, roll), Vector3(c[0], c[1], c[2]), c[4], -1.0 + 0.01 * u)
		i += 1
	for p in ["cuttle_1", "cuttle_0"]:
		var s = v.sprite(N + p)
		var a := float(b.a) + (0.10 * sin(w * 0.7) + 0.22 * float(b.lean) if p == "cuttle_0" else 0.0)
		var piv := _v3(s.pivot) * VOX * float(b.s)
		var at := Vector2(b.p) + Vector2(s.joint[0], s.joint[1]).rotated(b.a) * VOX * float(b.s) - Vector2(piv.x, piv.y).rotated(a)
		v.put(N + p, at, a, float(b.s), tint, (f.o as Vector3).z - piv.z, float(f.y) + (0.1 if p == "cuttle_0" else 0.0))
	v.add_light(b.p, float(b.z) + 40.0, 130.0, Color("#4fe0ff"), 0.3)

## What floats round them: what the whales eat, their wake, ink.
func draw(dr):
	var ci = dr.ci
	var z := maxf(0.2, float(g.zoom))
	for q in groups.values():
		for b in q.list:
			if float(b.hurt) > 0.0:
				var w := clampf(HALF[q.h.k].x * float(b.s), 30.0, 90.0)
				var at := middle(b) - Vector2(w * 0.5, HALF[q.h.k].y * float(b.s) + 26.0)
				ci.draw_rect(Rect2(at - Vector2(1, 1), Vector2(w + 2, 4.6)), Color(0.01, 0.03, 0.05, 0.75))
				ci.draw_rect(Rect2(at, Vector2(w * clampf(float(b.hp) / float(b.max), 0.0, 1.0), 2.6)), Color("#ffd27a"))
		if q.h.k != "whale":
			continue
		var b: Dictionary = q.list[0]
		var way := Vector2.from_angle(b.a)
		var c: Vector2 = (b.p as Vector2) + way * 210.0 - Vector2(0, float(b.z) * 0.6)
		if dr.visible(c, 420.0):
			for i in range(70):
				var u := fmod(i * 0.61803, 1.0)
				var p := c + Vector2.from_angle(u * TAU + t * (0.05 + 0.05 * fmod(i * 0.37, 1.0))) * 95.0 * sqrt(fmod(i * 0.7548, 1.0))
				ci.draw_circle(p, (0.8 + 1.0 * fmod(i * 0.29, 1.0)) / sqrt(z), Color("#ffb27a", 0.25 + 0.45 * (0.5 + 0.5 * sin(t * (0.9 + u) + i))))
			for i in range(14):                     # its wake
				var u := fmod(i * 0.61803 + t * 0.22, 1.0)
				var p: Vector2 = (b.p as Vector2) - way * (110.0 + 260.0 * u) + way.orthogonal() * (fmod(i * 0.7548, 1.0) - 0.5) * 130.0 - Vector2(0, float(b.z) * 0.6)
				ci.draw_line(p, p - way * 34.0, Color(COLS.whale, 0.30 * sin(u * PI)), 1.6 / sqrt(z), true)
	for k in inks:
		var u := float(k.t) / 7.0
		for i in range(18):
			var p: Vector2 = (k.p as Vector2) + Vector2.from_angle(i * 2.4 + float(k.s)) * (16.0 + 24.0 * sqrt(i)) * (0.4 + 1.1 * sqrt(u))
			ci.draw_circle(p, 24.0 + 34.0 * sqrt(u), Color(0.05, 0.03, 0.09, 0.42 * (1.0 - u) * minf(1.0, float(k.t) * 4.0)))
