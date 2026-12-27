extends RefCounted
## The wild animals of space (g.life), and hunting them from your ship.
##
## They live amongst the asteroids: each herd keeps to one rock of the belt
## (its host) and the rocks round it, and drifts along with them. They graze on
## rocks, swim round them and hide behind them. Every belt has a few herds, of
## the animals of its water (space_life_data.gd), and about one in three a
## giant, one of a kind, that passes under the rocks. Scavengers live in the
## planet's first debris field. No belt, no herds.
## They go about their own business: schools follow their leader, hunters
## lunge at small fry, shots and fast ships scatter them, and a ship that lies
## still draws the curious in for a look.
##
## Your guns find an animal when no ship is in reach (combat.step_player asks
## aim()); shy ones bolt, stout ones turn on you. An attack always warns first:
## the animal stops, faces you and lights up, then goes in a straight line.
## A giant has two stages. In each a third of its body glows (its tail first,
## then its head): shoot that out and it lies stunned for DOWN s. Nothing shows
## where it is about to strike; dust shows where it did (art/scorch.gd).
## Rocks are cover from what they throw, and one that charges into a rock is
## stunned and hurts more. Holding fire mines or hunts by what you point at.
## The dead drift; fly over one to haul it in. It gives the same hides, horns
## and meat as hunting on foot (loadout.gd LOOT), so the same buyers, crafting
## and kitchens want it. A clean kill, in few hits, may give a prime hide; a
## giant gives trophies and counts as an alpha.
##
## Animals only exist near you: which herds there are is worked out from the
## planet's number. State: S.life {host: {herd: rock id}, gone: {herd: [time, dead]},
## seen: {herd: true}, kills: {kind: n}, giants: {planet: time it died}}.
## Models space_fish.py, drawn by art/fish_body.gd.

const Data := preload("res://src/flight/space_life_data.gd")
const FishBody := preload("res://src/art/fish_body.gd")
const Scorch := preload("res://src/art/scorch.gd")

const HERDS := 4                    # a planet's own, besides the scavengers
const HERD_R := 210.0
const ROAM := 110.0                 # how far a herd wanders from its rock
const GIANT_ROAM := 520.0
const NEAR_BASE := [2300.0, 3700.0] # two herds live this far from the station, past the first rocks
const COVER := 24.0                 # a rock this big hides, stops shots and stuns
const STUN := 2.4                   # s after charging into a rock
const SEE_R := 1500.0               # animals exist this near you
const NEAR_R := 620.0               # and you count as having met them this near
const RESTOCK := 1200.0             # s before a hunted herd is whole again
const GIANT_ODDS := 0.36
const GIANT_BACK := 7200.0          # s until another giant grows into a dead one's place
const REACH := 350.0                # your guns
const FAST := 230.0                 # a ship this fast scares a herd
const TELL := 0.75                  # the warning before an attack
const TELL_BIG := 1.0               # ... a giant's
const LATE := 0.6                   # ... and how much longer it holds one back
const WINDED := 3.5                 # s a giant lies there after charging into a rock
const DOWN := 5.0                   # ... or with its glowing part shot out
const DOWN_K := 2.2                 # what a shot is worth then
const SOFT := 0.15                  # of its health, in a part that glows
const HALF := 0.5                   # of its health, when its second stage begins
const RUSH := 430.0                 # speed of a charge
const LINGER := 4.0                 # s near a hunter before it comes for you
const HAUL := 80.0                  # fly this near a body to take it in
const BODY_T := 240.0               # s a body drifts

var g
var store_key := "life"
var homes := {}                     # wi -> [{id, home, water, phase, giant}]
var seed_was := -1
var herds := {}                     # id -> {p, water, list, giant, uneasy}
var bodies: Array = []              # {k, p, v, a, spin, t, size, clean, giant}
var haz: Array = []                 # attacks under way: {kind, p, v, r, t, life, hurt, col, by, done}
var puffs: Array = []               # ink
var dust                            # the dust where a giant struck
var target := {}                    # the animal your guns are on
var wi_was := -1
var still := 0.0                    # s you have lain still
var hunter := true                  # your trigger, while held, looks for animals
var was_held := false
var after := 0.0                    # s your trigger stays off the rocks after a kill
var rng := RandomNumberGenerator.new()

func _init(game):
	g = game
	rng.seed = 90210
	dust = Scorch.new(Color("#c4ccd8"))
	dust.thin = true
	g.bus.connect("ship_destroyed", func(i): startle(i.get("p", Vector2.INF), 700.0) if int(i.get("wi", -1)) == int(g.S.current) else null)

func store_default() -> Dictionary:
	return {"host": {}, "gone": {}, "seen": {}, "kills": {}, "giants": {}}

func st() -> Dictionary:
	return g.stores.section(self)

func clear():
	herds.clear()
	bodies.clear()
	haz.clear()
	puffs.clear()
	target = {}
	hunter = true
	was_held = false
	after = 0.0

# --------------------------------------------------------------- where

func water_of(wi: int) -> String:
	var type := str(g.db.planets[wi].type)
	for w in Data.WATERS:
		if type in Data.WATERS[w].types:
			return w
	return "ice"

func giant_of(water: String) -> String:
	for k in Data.KINDS:
		if Data.KINDS[k].water == water and int(Data.KINDS[k].rank) == 3:
			return k
	return ""

func _homes(wi: int) -> Array:
	if seed_was != int(g.db.galaxy_seed):
		seed_was = int(g.db.galaxy_seed)
		homes.clear()
	if not homes.has(wi):
		var r := RandomNumberGenerator.new()
		r.seed = wi * 7877 + 4021
		var out: Array = []
		var f: Array = g.junk.fields(wi)
		var belt: bool = g.rocks.belt(wi) != "none"
		if belt:
			for i in range(HERDS):
				out.append({"id": "%d:%d" % [wi, i], "near": i < 2, "water": water_of(wi), "phase": r.randf() * TAU, "giant": ""})
		if not f.is_empty():
			out.append({"id": "%d:w" % wi, "home": f[0].p, "water": "wreck", "phase": 0.0, "giant": ""})
		if belt and r.randf() < GIANT_ODDS:
			var w := "wreck" if not f.is_empty() and r.randf() < 0.2 else water_of(wi)
			out.append({"id": "%d:g" % wi, "near": false, "water": w, "phase": r.randf() * TAU, "giant": giant_of(w)})
		homes[wi] = out
	return homes[wi]

## The rock a herd keeps to: one with others loosely round it, away from the
## other herds. Mined away, they find another. {} where the belt isn't loaded.
func host(wi: int, h: Dictionary) -> Dictionary:
	var hosts: Dictionary = st().get_or_add("host", {})
	var r: Dictionary = g.rocks.by_id(wi, int(hosts.get(h.id, -1)))
	if not r.is_empty() or wi != int(g.S.current):
		return r
	var all: Array = g.S.worlds[wi].rocks
	if all.is_empty():
		return {}
	if h.near:
		var close: Array = all.filter(func(q): return (q.p as Vector2).length() > NEAR_BASE[0] and (q.p as Vector2).length() < NEAR_BASE[1])
		if not close.is_empty():
			all = close
	var others: Array = []
	for q in _homes(wi):
		if q.id != h.id and hosts.has(q.id):
			var o: Dictionary = g.rocks.by_id(wi, int(hosts[q.id]))
			if not o.is_empty():
				others.append(o.p)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(h.id)
	var most := -INF
	for i in range(24):
		var q: Dictionary = all[dice.randi() % all.size()]
		# some company, but room to swim: not the middle of a heap
		var room := 0.0
		var by := 0
		for o in g.rocks.query(wi, q.p, 300.0):
			by += 1
			room += float(o.size) * float(o.size)
		var score := minf(by, 9.0) - maxf(0.0, room / 90000.0 * 100.0 - 14.0) + minf(float(q.size), 50.0) * 0.06
		for p in others:
			if (p as Vector2).distance_to(q.p) < 800.0:
				score -= 30.0
		if score > most:
			most = score
			r = q
	hosts[h.id] = int(r.id)
	return g.rocks.by_id(wi, int(r.id))

## The herds of a planet and where they are now (a dead giant's is left out).
func about(wi: int) -> Array:
	var out: Array = []
	for h in _homes(wi):
		if h.giant != "" and st().giants.has(str(wi)) and float(g.S.play_time) - float(st().giants[str(wi)]) < GIANT_BACK:
			continue
		var p: Vector2 = h.get("home", Vector2.ZERO)
		if not h.has("home"):
			var r := host(wi, h)
			if r.is_empty():
				continue
			var t: float = float(g.S.play_time) / (120.0 if h.giant != "" else 60.0) + float(h.phase)
			p = (r.p as Vector2) + Vector2(cos(t), sin(t * 1.62 + float(h.phase))) * (GIANT_ROAM if h.giant != "" else ROAM)
		out.append({"id": h.id, "p": p, "water": h.water, "giant": h.giant, "calm": h.get("near", false)})
	return out

## The ones you know of, for the maps: they move, so only while the trail is warm.
func marks(wi: int) -> Array:
	return about(wi).filter(func(h): return h.giant != "" and g.bonds.deeds.charted() or float(g.S.play_time) - float(st().seen.get(h.id, -1.0e9)) < RESTOCK).map(func(h):
		return {"p": h.p, "name": str(Data.KINDS[h.giant].name) if h.giant != "" else "Herd: " + str(Data.WATERS[h.water].name), "col": Color(Data.RANK_COL[3]) if h.giant != "" else Color(Data.WATERS[h.water].col), "big": h.giant != ""})

## A scanner ping picks up their trail. Gives [herds, giants] that were new.
func chart(wi: int, from: Vector2, reach: float) -> Array:
	var was: Array = marks(wi).map(func(m): return m.p)
	var out := [0, 0]
	for h in about(wi):
		if from.distance_to(h.p) < reach:
			if not h.p in was:
				out[1 if h.giant != "" else 0] += 1
			st().seen[h.id] = float(g.S.play_time)
	return out

func _kinds(water: String) -> Array:
	var out: Array = Data.KINDS.keys().filter(func(k): return Data.KINDS[k].water == water and int(Data.KINDS[k].rank) < 3)
	out.sort_custom(func(a, b): return int(Data.KINDS[a].rank) < int(Data.KINDS[b].rank))
	return out

## Who is in a herd now: fewer while it gets over your last hunt.
func stock(h: Dictionary) -> Array:
	if h.giant != "":
		return [h.giant]
	var gone: Array = st().gone.get(h.id, [-1.0e9, 0])
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s|%d" % [h.id, int(float(g.S.play_time) / RESTOCK)])
	var ks := _kinds(h.water)
	var out: Array = []
	for i in range(4):
		var u := r.randf()
		var k: String = ks[0] if i == 0 or u < Data.ODDS[0] else (ks[1] if u < Data.ODDS[0] + Data.ODDS[1] else ks[2])
		if h.get("calm", false) and str(Data.KINDS[k].temper) == "hunter":
			k = ks[1]                    # none that hunt pilots by the station
		for j in range(int(Data.KINDS[k].shoal)):
			if out.size() < 12:
				out.append(k)
	var left := int(gone[1]) if float(g.S.play_time) - float(gone[0]) < RESTOCK else 0
	return out.slice(0, maxi(0, out.size() - left))

# ---------------------------------------------------------- one animal

## Bigger ships carry bigger guns: animals take more to bring down.
func toughness() -> float:
	return pow(clampf(g.ship.gun_dps(g.ship.guns(), "fighter") / 27.0, 1.0, 12.0), 0.7)

func make(k: String, p: Vector2) -> Dictionary:
	var d: Dictionary = Data.KINDS[k]
	var size := rng.randf()
	var hp := float(d.hp) * lerpf(0.8, 1.25, size) * toughness()
	return {"k": k, "wild": true, "id": -1, "cls": "fighter" if int(d.rank) < 3 else "destroyer", "p": p, "v": Vector2.ZERO, "a": rng.randf() * TAU, "goal": p, "t": 0.0,
		"beat": rng.randf() * TAU, "bend": 0.0, "z": rng.randf_range(-26.0, -4.0) if int(d.rank) < 3 else -120.0, "size": size, "hp": hp, "max": hp, "hits": 0,
		"do": "", "dt": 0.0, "mad": 0.0, "scare": 0.0, "near": 0.0, "n": 0, "rest": 0.0, "hurt": 0.0, "dir": Vector2.RIGHT, "bit": false, "stage": 0, "goal_hp": hp * SOFT, "down": false, "lit": 0.0}

func look_scale(f: Dictionary) -> float:
	return lerpf(0.85, 1.15, float(f.size)) * (1.35 if int(Data.KINDS[f.k].rank) == 3 else 1.0)

## Half its length and half its width.
func half(f: Dictionary) -> Vector2:
	return FishBody.solid(f.k) * 0.5 * look_scale(f)

## The rocks round an animal, looked up a few times a second.
func _rocks(f: Dictionary) -> Array:
	if float(f.get("rt", -1.0)) < float(g.S.play_time):
		f.rt = float(g.S.play_time) + rng.randf_range(0.25, 0.4)
		f.rocks = g.rocks.query(int(g.S.current), f.p, 110.0 + half(f).x)
	return f.get("rocks", [])

## A rock big enough to stop a shot, at p.
func _rock_in(p: Vector2, r := 0.0, least := COVER) -> Dictionary:
	for q in g.rocks.query(int(g.S.current), p, r):
		if float(q.size) >= least:
			return q
	return {}

func _swim(f: Dictionary, to: Vector2, pace: float, dt: float):
	var d: Dictionary = Data.KINDS[f.k]
	var giant := int(d.rank) == 3
	var up := not giant or float(f.z) > -40.0          # deep down a giant goes under them
	var wide := half(f).y
	var way: Vector2 = (to - (f.p as Vector2)).normalized()
	if up:
		var room := 12.0 if f.has("graze") else 46.0
		var mid := Vector2.ZERO
		var deep := 0.0
		var n := 0
		for r in _rocks(f):
			var out: Vector2 = (f.p as Vector2) - (r.p as Vector2)
			var gap: float = out.length() - float(r.size) - wide
			if gap < room and out.length() > 0.1:
				out = out.normalized()
				# out and round, whichever side is nearer to where it is going
				var side: Vector2 = out.orthogonal() if out.orthogonal().dot(way) > 0.0 else -out.orthogonal()
				way += (out * 1.1 + side * 0.9) * clampf(1.0 - gap / room, 0.0, 1.4)
				if gap < 0.0:
					if giant and float(r.size) < 60.0:
						r.drift = -out * 45.0          # shouldered aside
					else:
						mid += r.p
						deep = minf(deep, gap)
						n += 1
		if n > 0:
			# out of the stone, away from the middle of the heap it is caught in
			var free: Vector2 = (f.p as Vector2) - mid / n
			f.p = (f.p as Vector2) + (free.normalized() if free.length() > 0.1 else Vector2.RIGHT) * minf(-deep, 160.0 * dt)
	var want: float = way.angle()
	var nimble := 1.9 if int(d.rank) < 3 else 1.1
	var turn := clampf(angle_difference(float(f.a), want) * 2.2, -nimble, nimble) * minf(2.0, maxf(1.0, pace * 0.7))
	f.a = float(f.a) + turn * dt
	f.bend = lerpf(float(f.bend), clampf(-turn * 0.34, -0.7, 0.7), minf(1.0, dt * 5.0))
	f.v = Vector2.from_angle(f.a) * float(d.speed) * pace
	f.p = (f.p as Vector2) + f.v * dt
	f.beat = float(f.beat) + dt * (3.0 + minf(float(d.speed), 60.0) * 0.10 * pace) * (1.0 + absf(turn) * 0.2)

# ------------------------------------------------------------- the herds

func _fill(h: Dictionary) -> Dictionary:
	var out := {"p": h.p, "water": h.water, "giant": h.giant, "id": h.id, "list": []}
	for k in stock(h):
		var f := make(k, (h.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * HERD_R * sqrt(rng.randf()) * 0.9)
		if h.giant == "":
			var r: Dictionary = _rock_in(f.p, half(f).y, 0.0)
			if not r.is_empty():
				f.p = (r.p as Vector2) + ((f.p as Vector2) - (r.p as Vector2)).normalized() * (float(r.size) + half(f).y + 6.0)
		out.list.append(f)
	return out

## Something loud: everything shy near p bolts from it.
func startle(p: Vector2, r: float):
	for h in herds.values():
		for f in h.list:
			var tm := str(Data.KINDS[f.k].temper)
			if tm != "old" and float(f.mad) <= 0.0 and (f.p as Vector2).distance_to(p) < r:
				f.scare = rng.randf_range(2.5, 4.5)
				f.from = p

func step(dt: float):
	var wi := int(g.S.current)
	if wi != wi_was:
		wi_was = wi
		clear()
	var me: Vector2 = g.S.player
	if g.lightspeed.busy():
		herds.clear()
		haz.clear()
		return
	for h in about(wi):
		var near: float = me.distance_to(h.p)
		if herds.has(h.id):
			herds[h.id].p = h.p
			if near > SEE_R * 1.25:
				herds.erase(h.id)
		elif near < SEE_R:
			herds[h.id] = _fill(h)
	after = maxf(0.0, after - dt)
	still = still + dt if (g.S.velocity as Vector2).length() < 45.0 else 0.0
	if not herds.is_empty():
		var fast: bool = (g.S.velocity as Vector2).length() > FAST
		for h in herds.values():
			_meet(h, me, wi)
			for f in (h.list as Array).duplicate():
				_live(h, f, me, fast, dt)
	_step_haz(dt)
	_step_bodies(dt)
	for q in puffs.duplicate():
		q.t += dt
		if q.t > 3.5:
			puffs.erase(q)
	if not target.is_empty() and (float(target.hp) <= 0.0 or (target.p as Vector2).distance_to(me) > REACH * 1.15):
		target = {}

func _meet(h: Dictionary, me: Vector2, wi: int):
	if h.has("met") or h.list.is_empty() or me.distance_to(h.list[0].p) > NEAR_R:
		return
	h.met = true
	st().seen[h.id] = float(g.S.play_time)
	if h.giant != "":
		g.codex.discover("thr_wild_" + str(h.giant))
		g.audio.play("giant_far", Vector2.ZERO)
		g.notify("%s. Leave it be, or hunt it" % str(Data.KINDS[h.giant].name), Color(Data.RANK_COL[3]))
		return
	g.codex.discover("thr_wild_" + str(h.water))
	for q in about(wi):
		if q.giant != "" and not st().seen.has(q.id) and not h.has("told"):
			h.told = true
			g.notify("This herd is uneasy. Something very big lives round here: a scanner ping may find it", Color(Data.WATERS[h.water].col))

func _live(h: Dictionary, f: Dictionary, me: Vector2, fast: bool, dt: float):
	var d: Dictionary = Data.KINDS[f.k]
	var tm := str(d.temper)
	var off: float = me.distance_to(f.p)
	f.t = float(f.t) - dt
	f.hurt = maxf(0.0, float(f.hurt) - dt * 3.0)
	f.lit = maxf(0.0, float(f.lit) - dt * 8.0)
	f.mad = maxf(0.0, float(f.mad) - dt)
	f.scare = maxf(0.0, float(f.scare) - dt)
	if g.combat.flag_down():
		f.mad = 0.0
	if float(f.mad) > 0.0:
		f.z = move_toward(float(f.z), 0.0, dt * 80.0)
		_attack(f, me, off, dt)
		return
	f["do"] = ""
	if tm == "old":
		# it comes up to have a look at you, and goes down again
		f.z = move_toward(float(f.z), -12.0 if off < 420.0 else -120.0, dt * 22.0)
	elif fast and off < 190.0 and float(f.scare) <= 0.0:
		f.scare = rng.randf_range(1.6, 3.0)
		f.from = me
	if float(f.scare) > 0.0:
		var from: Vector2 = f.get("from", me)
		var hole: Vector2 = g.gentle.shelter(f, from)      # behind a turtle, if one is near
		if hole == Vector2.INF:
			hole = _hole(f, from)
		if hole != Vector2.INF:
			# round the back of a rock, and still until it is quiet
			_swim(f, hole, 3.0 if (f.p as Vector2).distance_to(hole) > 22.0 else 0.3, dt)
			return
		var away: Vector2 = (f.p as Vector2) - from
		_swim(f, (f.p as Vector2) + (away.normalized() if away.length() > 1.0 else Vector2.RIGHT) * 200.0, 3.0 if tm != "old" else 1.0, dt)
		return
	if tm == "hunter" and off < 150.0 and not (str(d.water) == "veil" and g.bonds.deeds.sung()) and not g.gentle.calm(f.p):
		f.near = float(f.near) + dt
		if float(f.near) > LINGER:
			f.near = 0.0
			_anger(f, 14.0)
			return
	else:
		f.near = maxf(0.0, float(f.near) - dt)
	var pace := 1.0
	if float(f.t) <= 0.0:
		f.t = rng.randf_range(2.0, 6.0)
		f.erase("prey")
		f.erase("graze")
		f.erase("friend")
		f.goal = (h.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * HERD_R * sqrt(rng.randf()) * (1.6 if tm == "old" else 1.0)
		if still > 3.0 and off < 420.0 and tm in ["shy", "stout"] and rng.randf() < 0.45:
			f.goal = me + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 100.0)      # a look at you
			f.t = 9.0
		elif int(d.rank) < 2 and tm == "shy" and g.gentle.join(f, h.p):
			f.t = rng.randf_range(8.0, 16.0)
		elif int(d.rank) == 2 and not d.has("still") and rng.randf() < 0.4:
			var small: Array = h.list.filter(func(q): return int(Data.KINDS[q.k].rank) == 0)
			if not small.is_empty():
				f.prey = small[rng.randi() % small.size()]
		elif int(d.rank) < 2 and not _rocks(f).is_empty() and rng.randf() < 0.5:
			f.graze = f.rocks[rng.randi() % f.rocks.size()]
			f.t = rng.randf_range(4.0, 9.0)
		elif int(d.shoal) > 1:
			for q in h.list:            # a school goes where its first one goes
				if q.k == f.k:
					if not is_same(q, f):
						f.goal = (q.goal as Vector2) + Vector2.from_angle(rng.randf() * TAU) * 46.0
					break
	if f.has("prey"):
		f.goal = f.prey.p
		pace = 2.6
		if (f.p as Vector2).distance_to(f.goal) < 60.0:
			startle(f.p, 120.0)              # missed, as nearly always
			f.erase("prey")
			f.scare = 0.0
			f.t = 1.5
			f.goal = (f.p as Vector2) + Vector2.from_angle(f.a) * 200.0
	if f.has("friend"):
		f.goal = g.gentle.beside(f)
		pace = clampf((f.p as Vector2).distance_to(f.goal) / 50.0, 0.3, 2.4)
	elif f.has("graze"):
		var r: Dictionary = f.graze        # nose to the stone, picking at it
		f.goal = r.p
		if (f.p as Vector2).distance_to(r.p) < float(r.size) + half(f).x + 10.0:
			pace = 0.12
	elif (f.p as Vector2).distance_to(f.goal) < 24.0:
		pace = 0.45
	_swim(f, f.goal, pace, dt)

## The far side of the nearest rock worth hiding behind, seen from `from`.
func _hole(f: Dictionary, from: Vector2) -> Vector2:
	if int(Data.KINDS[f.k].rank) > 1:
		return Vector2.INF
	var r: Dictionary = f.get("cover", {})
	if r.is_empty() or float(r.hp) <= 0.0 or (r.p as Vector2).distance_to(f.p) > 340.0:
		r = {}
		var bd := 300.0
		for q in g.rocks.query(int(g.S.current), f.p, 260.0):
			var d: float = (q.p as Vector2).distance_to(f.p)
			if float(q.size) >= COVER and d < bd and (q.p as Vector2).distance_to(from) > float(q.size) + 40.0:
				bd = d
				r = q
		f.cover = r
	if r.is_empty():
		return Vector2.INF
	return (r.p as Vector2) + ((r.p as Vector2) - from).normalized() * (float(r.size) + half(f).y + 14.0)

# ---------------------------------------------------------------- fights

func _anger(f: Dictionary, secs: float):
	if not Data.KINDS[f.k].has("how") or f.k == "bride" and g.bonds.deeds.sung():
		return
	if float(f.mad) <= 0.0:
		f["do"] = "close"
		f.dt = 0.0
		f.rest = rng.randf_range(0.0, 0.8)
		g.audio.play("giant_roar" if int(Data.KINDS[f.k].rank) == 3 else "beast_growl", Vector2.ZERO)
	f.mad = maxf(float(f.mad), secs)

func hunted() -> bool:
	return herds.values().any(func(h): return h.list.any(func(f): return float(f.mad) > 0.0 and (f.p as Vector2).distance_to(g.S.player) < 520.0))

## Your guns are on an animal, or one is after you: the ship flies as in a
## fight (ship.gd, dogfight.gd want_face).
func hunting() -> bool:
	return not herds.is_empty() and (hunted() or (g.dogfight.trigger_held and not target.is_empty()))

## The attack it is about to make, or is making.
func how(f: Dictionary) -> String:
	return str(_move(f)).trim_suffix("_late")

func _move(f: Dictionary) -> String:
	var d: Dictionary = Data.KINDS[f.k]
	var l: Array = d.how2 if int(f.stage) > 0 else d.how
	return l[int(f.n) % l.size()]

## How long it warns before what it does next.
func tell(f: Dictionary) -> float:
	return (TELL_BIG if int(Data.KINDS[f.k].rank) == 3 else TELL) + (LATE if _move(f).ends_with("_late") else 0.0)

## Which third of a giant glows now (0 head, 1 middle, 2 tail), or -1.
func soft(f: Dictionary) -> int:
	if int(Data.KINDS[f.k].rank) < 3 or float(f.mad) <= 0.0 or float(f.goal_hp) <= 0.0:
		return -1
	return 2 if int(f.stage) == 0 else 0

## Which third of it is at p.
func third(f: Dictionary, p: Vector2) -> int:
	var u := (p - (f.p as Vector2)).dot(Vector2.from_angle(f.a)) / maxf(1.0, half(f).x)
	return 0 if u > 0.25 else 2 if u < -0.25 else 1

func _attack(f: Dictionary, me: Vector2, off: float, dt: float):
	var d: Dictionary = Data.KINDS[f.k]
	var giant := int(d.rank) == 3
	var h := half(f)
	f.dt = float(f.dt) + dt
	var kind := how(f)
	if off > 900.0:
		f.mad = 0.0                      # you got away
		return
	match str(f["do"]):
		"close":
			f.rest = float(f.rest) - dt
			var near: float = {"ram": 210.0, "shock": 95.0, "fan": 260.0, "bolts": 340.0, "embers": 200.0, "rings": 260.0, "burst": 220.0, "pull": 260.0}[kind] + h.x
			_swim(f, me, clampf(190.0 / float(d.speed), 1.2, 9.0) if off > near else 0.5, dt)
			if off < near * 1.1 and float(f.rest) <= 0.0 and (kind != "ram" or absf(angle_difference(float(f.a), (me - (f.p as Vector2)).angle())) < 0.6):
				f["do"] = "tell"
				f.dt = 0.0
				g.audio.play("giant_tell" if giant else "beast_growl", Vector2.ZERO, 0.0, rng.randf_range(-0.1, 0.1))
		"tell":
			var aim: float = (me - (f.p as Vector2)).angle()
			if float(f.dt) < tell(f) - 0.2:    # the last moment it no longer follows you: slip aside
				f.a = lerp_angle(float(f.a), aim, minf(1.0, dt * 6.0))
				f.dir = Vector2.from_angle(f.a)
			f.v = Vector2.ZERO
			if giant:                          # it draws back and coils up, slower and slower
				var u := float(f.dt) / tell(f)
				f.v = Vector2.from_angle(f.a) * -70.0 * (1.0 - u)
				f.p = (f.p as Vector2) + f.v * dt
				f.bend = lerpf(float(f.bend), 0.65 * sin(u * 9.0) * (1.0 - u * 0.4), minf(1.0, dt * 8.0))
			f.beat = float(f.beat) + dt * 16.0
			if float(f.dt) > tell(f):
				f["do"] = "go"
				f.dt = 0.0
				f.bit = false
				f.from_p = f.p
				_strike(f, kind, me)
		"go":
			if kind == "ram":
				f.v = (f.dir as Vector2) * RUSH * (1.0 if giant else 1.1)
				f.p = (f.p as Vector2) + f.v * dt
				f.beat = float(f.beat) + dt * 22.0
				var r: Dictionary = _rock_in((f.p as Vector2) + (f.dir as Vector2) * h.x * 0.8, 0.0, COVER if not giant else 34.0)
				if not r.is_empty() and float(f.z) > -30.0:
					if giant:
						_dust(f)
					f["do"] = "stun"
					f.dt = 0.0
					f.v = Vector2.ZERO
					g.rocks.damage(int(g.S.current), r, float(r.max) * 0.35, f.p, not g.smoke)
					g.audio.play("giant_crack", Vector2.ZERO, -4.0)
					return
				if not f.bit and _touches(f, me, 13.0):
					f.bit = true
					_bite(float(d.bite), f.p)
			if kind == "ram" and giant and float(f.dt) > 1.0:
				_dust(f)
			if float(f.dt) > ({"ram": 1.0, "pull": 2.0, "bolts": 1.4, "rings": 1.8}.get(kind, 0.5) as float):
				f["do"] = "past"
				f.dt = 0.0
				f.n = int(f.n) + 1
		"stun":
			f.v = Vector2.ZERO
			f.beat = float(f.beat) + dt * 2.0
			if float(f.dt) > (DOWN if bool(f.down) else WINDED if giant else STUN):
				f.down = false
				f["do"] = "past"
				f.dt = 0.0
				f.n = int(f.n) + 1
		_:
			# it swings wide before it comes again
			_swim(f, me + ((f.p as Vector2) - me).orthogonal().normalized() * 260.0, clampf(170.0 / float(d.speed), 1.0, 8.0), dt)
			if float(f.dt) > (1.7 if giant else 1.3):
				f["do"] = "close"
				f.rest = rng.randf_range(0.0, 0.5)

func _strike(f: Dictionary, kind: String, me: Vector2):
	var d: Dictionary = Data.KINDS[f.k]
	var bite := float(d.bite)
	var col := Color(Data.WATERS[d.water].col)
	var h := half(f)
	var mouth: Vector2 = (f.p as Vector2) + Vector2.from_angle(f.a) * h.x
	match kind:
		"ram":
			g.audio.play("beast_roar", Vector2.ZERO)
		"shock":
			haz.append({"kind": "ring", "p": f.p, "v": Vector2.ZERO, "r": 0.0, "grow": 260.0, "t": 0.0, "life": 0.6, "hurt": bite, "col": col, "done": false})
			g.audio.play("giant_lash", Vector2.ZERO)
		"rings":
			for i in range(3):
				haz.append({"kind": "ring", "p": f.p, "v": Vector2.ZERO, "r": 0.0, "grow": 300.0, "t": -0.55 * i, "life": 1.5, "hurt": bite * 0.6, "col": col, "done": false, "gap": rng.randf() * TAU})
			g.audio.play("giant_wave", Vector2.ZERO)
		"fan":
			var n := 9 if int(d.rank) == 3 else 5
			for i in range(n):
				var a: float = (me - mouth).angle() + (i - (n - 1) * 0.5) * 0.19
				haz.append({"kind": "shard", "p": mouth, "v": Vector2.from_angle(a) * 330.0, "r": 7.0, "t": 0.0, "life": 1.5, "hurt": bite * 0.55, "col": col, "done": false})
			g.audio.play("giant_spit", Vector2.ZERO)
		"burst":                                   # all round it, with room to slip through
			var a0 := rng.randf() * TAU
			for i in range(8):
				haz.append({"kind": "shard", "p": f.p, "v": Vector2.from_angle(a0 + TAU * i / 8.0) * 250.0, "r": 7.0, "t": 0.0, "life": 1.9, "hurt": bite * 0.55, "col": col, "done": false})
			g.audio.play("giant_burst", Vector2.ZERO)
		"embers":
			for i in range(9):
				haz.append({"kind": "ember", "p": f.p, "v": Vector2.from_angle(TAU * i / 9.0 + rng.randf() * 0.4) * rng.randf_range(90.0, 210.0), "r": 15.0, "t": 0.0, "life": 5.5, "hurt": bite * 0.5, "col": col, "done": false})
			g.audio.play("giant_burst", Vector2.ZERO)
		"bolts":
			for i in range(6):
				var at: Vector2 = me + (g.S.velocity as Vector2) * 0.5 if i == 0 else me + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, 230.0)
				haz.append({"kind": "bolt", "p": at, "v": Vector2.ZERO, "r": 46.0, "t": -0.12 * i, "life": 1.0, "hurt": bite * 0.8, "col": Color("#ffe27a"), "done": false, "from": mouth})
		"pull":
			haz.append({"kind": "pull", "p": mouth, "v": Vector2.ZERO, "r": 34.0, "t": 0.0, "life": 2.0, "hurt": bite, "col": col, "done": false, "by": f})
			g.audio.play("giant_inhale", Vector2.ZERO)

func _touches(f: Dictionary, p: Vector2, r: float) -> bool:
	var h := half(f)
	var ax := Vector2.from_angle(f.a) * maxf(0.0, h.x - h.y)
	return Geometry2D.get_closest_point_to_segment(p, (f.p as Vector2) - ax, (f.p as Vector2) + ax).distance_to(p) < h.y + r

func _bite(share: float, from: Vector2):
	if g.combat.flag_down():
		return
	g.combat.hit_player(g.combat.flag_max() * share, "", from)
	g.S.velocity = (g.S.velocity as Vector2) + ((g.S.player as Vector2) - from).normalized() * 700.0 * share
	g.audio.play("beast_bite", Vector2.ZERO)
	if not g.smoke:
		g.shake(3.0 + 40.0 * share)
		g.abilities._hitstop(0.08 if share >= 0.12 else 0.05 if share >= 0.05 else 0.0)

## Where it came through.
func _dust(f: Dictionary):
	var a: Vector2 = f.get("from_p", f.p)
	dust.tone = Color(Data.WATERS[Data.KINDS[f.k].water].col).lerp(Color("#d8d8d8"), 0.5)
	dust.line(a, (f.p as Vector2) + (f.dir as Vector2) * half(f).x, half(f).y)

func _step_haz(dt: float):
	var me: Vector2 = g.S.player
	dust.step([], dt)
	for z in haz.duplicate():
		z.t = float(z.t) + dt
		if z.t < 0.0:
			continue
		if z.t > z.life:
			haz.erase(z)
			continue
		z.p = (z.p as Vector2) + (z.v as Vector2) * dt
		var off: float = me.distance_to(z.p)
		var hit := false
		match str(z.kind):
			"ring":
				z.r = float(z.r) + float(z.grow) * dt
				# the Bride's rings have a gap to slip through
				hit = absf(off - float(z.r)) < 13.0 and not (z.has("gap") and absf(angle_difference((me - (z.p as Vector2)).angle(), float(z.gap))) < 0.55)
			"shard":
				hit = off < float(z.r) + 12.0
			"ember":
				z.v = (z.v as Vector2) * maxf(0.0, 1.0 - dt * 1.6)
				hit = off < float(z.r) + 10.0
			"bolt":
				if z.t > 0.8 and not z.has("lit"):
					z.lit = true
					g.audio.play("giant_crack", Vector2.ZERO, -6.0)
					hit = off < float(z.r)
					dust.tone = Color("#d8d4c0")
					dust.disc(z.p, float(z.r))
			"pull":
				if off < 420.0 and off > 1.0:
					g.S.velocity = (g.S.velocity as Vector2) + ((z.p as Vector2) - me).normalized() * 760.0 * (1.0 - off / 560.0) * dt
				hit = off < float(z.r)
				if float(z.by.hp) <= 0.0:
					haz.erase(z)
					continue
		if not hit and z.kind in ["shard", "ember"] and float(z.t) > 0.12 and not _rock_in(z.p).is_empty():
			haz.erase(z)                 # rocks are cover
			continue
		if hit and not z.done:
			z.done = true
			_bite(float(z.hurt), z.p)
			if z.kind in ["shard", "ember"]:
				haz.erase(z)

# --------------------------------------------------------- your guns on it

## The animal your guns should take: what is after you first, else the
## nearest ahead of your nose or by your pointer, unless you work a rock.
func aim() -> Dictionary:
	var me: Vector2 = g.S.player
	if not target.is_empty() and float(target.hp) > 0.0 and me.distance_to(target.p) < REACH and g.dogfight.trigger_held:
		return target
	# a held trigger goes on with what it began: miners aren't made hunters by
	# an animal that swims past
	if g.ship.firing or g.salvage.jet.working:
		hunter = false
	elif not g.dogfight.trigger_held or hunted():
		hunter = true
	elif was_held != g.dogfight.trigger_held:
		hunter = not target.is_empty()
	was_held = g.dogfight.trigger_held
	if not hunted() and not hunter:
		target = {}
		return target
	var best := {}
	var bd := INF
	var at = g.dogfight.face_at
	var face: float = float(g.S.facing) if at == null else ((at as Vector2) - me).angle()
	for h in herds.values():
		for f in h.list:
			var gap: float = me.distance_to(f.p)
			var mad: bool = float(f.mad) > 0.0
			if gap - half(f).x > REACH or (not mad and float(f.z) < -60.0):
				continue
			var side := absf(angle_difference(face, ((f.p as Vector2) - me).angle()))
			if not mad and side > (1.3 if at == null else 0.6):
				continue
			var w := gap + 140.0 * side - (400.0 if mad else 0.0) + (200.0 if _blocked(me, f.p) else 0.0)
			if w < bd:
				bd = w
				best = f
	if not best.is_empty() and float(best.mad) <= 0.0 and _rock_first(best, me, face):
		best = {}
	target = best
	return best

## A rock on the line from a to b?
func _blocked(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 40.0)
	for i in range(1, n):
		if not _rock_in(a.lerp(b, float(i) / n)).is_empty():
			return true
	return false

## Would the trigger rather mine? By what your pointer is on, or else by what
## your nose is on. A rock in reach wins when it is close: nobody should shoot
## an animal that swam past while they were mining.
func _rock_first(f: Dictionary, me: Vector2, face: float) -> bool:
	var at = g.dogfight.face_at
	var r: Dictionary = g.ship.pick_target(at != null, at if at != null else Vector2.ZERO)
	if r.is_empty() and at == null:
		# on your way to one
		r = g.rocks.nearest(int(g.S.current), me, me.distance_to(f.p))
	if r.is_empty():
		return false
	if at != null:
		return (at as Vector2).distance_to(r.p) - float(r.size) < (at as Vector2).distance_to(f.p) - half(f).x
	var off := func(p: Vector2, wide: float) -> float:
		return maxf(0.0, absf(angle_difference(face, (p - me).angle())) - atan2(wide, me.distance_to(p)))
	var a: float = off.call(f.p, half(f).y + 12.0)
	var b: float = off.call(r.p, float(r.size))
	return b < a + 0.12

## The trigger is for an animal, so the mining laser stays off (game.gd).
func takes() -> bool:
	return not herds.is_empty() and (hunted() or not target.is_empty() or (after > 0.0 and g.dogfight.trigger_held))

## A shot of yours flies from a to b: does it hit an animal? (dogfight.gd)
func struck(a: Vector2, b: Vector2, dmg: float) -> bool:
	if herds.is_empty():
		return false
	for h in herds.values():
		for f in h.list:
			if float(f.z) < -60.0 and float(f.mad) <= 0.0:
				continue
			var s := half(f)
			if (f.p as Vector2).distance_to(b) > s.x + a.distance_to(b) + 20.0:
				continue
			var ax := Vector2.from_angle(f.a) * maxf(0.0, s.x - s.y)
			var q := Geometry2D.get_closest_points_between_segments(a, b, (f.p as Vector2) - ax, (f.p as Vector2) + ax)
			if q[0].distance_to(q[1]) < s.y + 5.0:
				hurt(h, f, dmg, q[0])
				return true
	if not target.is_empty():
		var r := _rock_in(b)          # what they hide behind takes it
		if not r.is_empty():
			g.rocks.damage(int(g.S.current), r, dmg * 0.5, a, not g.smoke)
			return true
	return false

func hurt(h: Dictionary, f: Dictionary, dmg: float, at: Vector2):
	var d: Dictionary = Data.KINDS[f.k]
	if soft(f) >= 0 and third(f, at) == soft(f):
		f.lit = 1.0
		f.goal_hp = float(f.goal_hp) - dmg
		if float(f.goal_hp) <= 0.0:
			_topple(f)
	f.hp = float(f.hp) - dmg * (DOWN_K if bool(f.down) else 1.6 if str(f["do"]) == "stun" else 1.0)
	if int(d.rank) == 3 and int(f.stage) == 0 and float(f.hp) < float(f.max) * HALF and float(f.hp) > 0.0:
		_second(f)
	f.hits = int(f.hits) + 1
	f.hurt = 1.0
	target = f
	if g.get("cfx") != null and not g.smoke:
		g.fx_spark(at, Color(Data.WATERS[d.water].col), 1.0)
	if float(f.hp) <= 0.0:
		_die(h, f)
		return
	if d.has("ink") and float(f.scare) <= 0.0:
		puffs.append({"p": f.p, "t": 0.0})
	if d.has("how"):
		_anger(f, 40.0 if int(d.rank) == 3 else 14.0)
		for q in h.list:                  # its kin come too
			if q.k == f.k and not is_same(q, f) and (q.p as Vector2).distance_to(f.p) < 320.0:
				_anger(q, 9.0)
	else:
		f.scare = 5.0
		f.from = g.S.player
	startle(at, 260.0)

## Its glowing part is shot out: it lies there, open.
func _topple(f: Dictionary):
	f["do"] = "stun"
	f.dt = 0.0
	f.down = true
	g.audio.play("giant_crack", Vector2.ZERO, 0.0)
	g.notify("%s is stunned. Shoot it anywhere" % str(Data.KINDS[f.k].name), Color("#ffd27a"))
	if not g.smoke:
		g.shake(8.0)
		g.abilities._hitstop(0.12)

## Half dead, it fights another way, and another part of it glows.
func _second(f: Dictionary):
	f.stage = 1
	f.n = 0
	f.goal_hp = float(f.max) * SOFT
	g.audio.play("giant_roar", Vector2.ZERO)
	g.notify("%s is hurt, and it knows it. Its head glows now" % str(Data.KINDS[f.k].name), Color("#ffd27a"))

## Few enough holes for a whole hide?
func is_clean(f: Dictionary) -> bool:
	return int(f.hits) <= 5 + int(float(f.max) / (toughness() * 16.0))

func _die(h: Dictionary, f: Dictionary):
	var d: Dictionary = Data.KINDS[f.k]
	var giant := int(d.rank) == 3
	after = 1.2
	h.list.erase(f)
	bodies.append({"k": f.k, "p": f.p, "v": (f.v as Vector2) * 0.25, "a": f.a, "spin": rng.randf_range(-0.25, 0.25), "t": 0.0, "size": f.size, "clean": is_clean(f), "giant": giant, "bend": rng.randf_range(-0.6, 0.6)})
	var gone: Array = st().gone.get(h.id, [0.0, 0])
	st().gone[h.id] = [float(g.S.play_time), (int(gone[1]) if float(g.S.play_time) - float(gone[0]) < RESTOCK else 0) + 1]
	st().kills[f.k] = int(st().kills.get(f.k, 0)) + 1
	g.S.stats["hunted"] = int(g.S.stats.get("hunted", 0)) + 1
	target = {}
	g.audio.play("giant_death" if giant else "beast_hurt", Vector2.ZERO)
	if giant:
		st().giants[str(int(g.S.current))] = float(g.S.play_time)
		g.S.stats["alphas"] = int(g.S.stats.get("alphas", 0)) + 1
		g.notify("%s is dead. Fly over it to take its trophies" % str(d.name), Color(Data.RANK_COL[3]))

## What a body gives: {item: n}.
func body(b: Dictionary) -> Dictionary:
	var out := {}
	for e in Data.KINDS[b.k].body:
		if rng.randf() < float(e[3]):
			out[e[0]] = rng.randi_range(int(e[1]), int(e[2]))
	if b.giant:
		out["trophy"] = 2
		out["prime"] = 3 if b.clean else 2
	elif b.clean and int(Data.KINDS[b.k].rank) > 0 and rng.randf() < 0.07 * int(Data.KINDS[b.k].rank):
		out["prime"] = 1
	if out.is_empty():
		out["meat"] = 1
	return out

func _step_bodies(dt: float):
	var me: Vector2 = g.S.player
	for b in bodies.duplicate():
		b.t = float(b.t) + dt
		b.v = (b.v as Vector2) * maxf(0.0, 1.0 - dt * 0.4)
		var off: float = me.distance_to(b.p)
		if off < HAUL + FishBody.solid(b.k).x * 0.3 and float(b.t) > 0.6 and not g.combat.flag_down():
			b.p = (b.p as Vector2).lerp(me, minf(1.0, dt * 5.0))
			b.haul = float(b.get("haul", 0.0)) + dt
			if float(b.haul) > 0.7:
				take(b)
			continue
		b.p = (b.p as Vector2) + (b.v as Vector2) * dt
		b.a = float(b.a) + float(b.spin) * dt
		if float(b.t) > BODY_T and not b.giant:
			bodies.erase(b)

## Aboard, into the valuables locker; what doesn't fit goes in your pack.
func take(b: Dictionary):
	bodies.erase(b)
	var lo = g.loadout
	var got: Array = []
	var lost := 0
	for k in body_of(b):
		var n := int(b.items[k])
		var room: int = maxi(0, lo.locker_cap() - lo.locker_used())
		var a := mini(n, room)
		if a > 0:
			g.gear._add(lo.locker(), k, a)
		var p: int = mini(n - a, lo.room_for(k))
		if p > 0:
			lo.pack_add(k, p)
		lost += n - a - p
		if a + p > 0:
			got.append("%d %s" % [a + p, str(lo.LOOT[k].name).to_lower()])
	g.audio.play("collect", Vector2.ZERO)
	if not got.is_empty():
		g.notify("%s: %s%s" % [str(b.name) if b.has("name") else str(Data.KINDS[b.k].name), ", ".join(got), ". A clean kill" if b.clean and int(Data.KINDS[b.k].rank) > 0 else ""], Color("#8fe07a"))
	if lost > 0:
		g.notify("Your lockers are full: %d left behind. Sell or craft with what you have" % lost, Color("#ffb347"))

func body_of(b: Dictionary) -> Dictionary:
	if not b.has("items"):
		b.items = body(b)
	return b.items

# ------------------------------------------------------------- drawing

func draw_voxel(v):
	var d = g.drawer
	if float(g.zoom) < 0.22:
		return
	for h in herds.values():
		var col := Color(Data.WATERS[h.water].col)
		for f in h.list:
			var s := half(f)
			if not d.visible(f.p, s.x * 1.6 + 30.0):
				continue
			var o := {"beat": f.beat, "bend": f.bend, "lift": f.z, "scale": look_scale(f), "sway": 1.7 if float(f.scare) > 0.0 or float(f.mad) > 0.0 else 1.0}
			if int(Data.KINDS[f.k].rank) == 3 and float(f.z) < -14.0:
				# far below you: a shape in the dark that clears as it rises
				var deep := clampf((-float(f.z) - 14.0) / 106.0, 0.0, 1.0)
				o.tint = v.energy(col.darkened(0.45), -0.4 * deep, 0.45 * deep)
				o.order = -1.0e6
			elif int(Data.KINDS[f.k].rank) == 3:
				o.order = float(f.p.y) + 160.0          # up amongst the rocks, over most of them
			if o.has("tint"):
				pass
			elif float(f.hurt) > 0.0:
				o.tint = v.energy(Color("#ffffff"), 0.0, 0.35 * float(f.hurt))
			elif str(f["do"]) == "tell" and int(Data.KINDS[f.k].rank) < 3:
				o.tint = v.energy(Color("#ffb060"), 0.15, 0.30 * (0.5 + 0.5 * sin(float(f.dt) * 26.0)))
			if soft(f) >= 0 or bool(f.down):
				var glow := 0.36 + 0.08 * sin(float(g.time) * 9.0) if bool(f.down) else maxf(0.58 + 0.14 * sin(float(g.time) * 6.0), float(f.lit))
				o.gild = {0: glow, 1: glow, 2: glow} if bool(f.down) else {soft(f): glow}
				if not bool(f.down):
					v.add_light((f.p as Vector2) + Vector2.from_angle(f.a) * s.x * (0.6 if soft(f) == 0 else -0.6), 20.0, 90.0, Color("#ffd27a"), 0.7 * glow)
			FishBody.put(v, f.k, f.p, f.a, o)
	for b in bodies:
		var s2 := FishBody.solid(b.k).x
		if d.visible(b.p, s2 + 30.0):
			var sc := lerpf(0.85, 1.15, float(b.size)) * (1.35 if b.giant else 1.0) * (1.0 - 0.75 * clampf(float(b.get("haul", 0.0)) / 0.7, 0.0, 1.0))
			FishBody.put(v, b.k, b.p, b.a, {"beat": 0.6, "bend": b.bend, "lift": -8.0, "scale": sc, "sway": 0.5, "tint": v.energy(Color("#5a6672"), -0.15, 0.35)})
	for z in haz:
		if z.kind in ["ember", "shard"] and z.t >= 0.0:
			v.add_light(z.p, 10.0, 70.0, z.col, 0.9)

func draw(dr):
	var ci = dr.ci
	var z := maxf(0.2, float(g.zoom))
	var now := float(g.time)
	dust.draw(ci)
	for h in herds.values():
		var col := Color(Data.WATERS[h.water].col)
		# the motes they feed on
		if h.giant == "" and dr.visible(h.p, HERD_R + 160.0):
			for i in range(60):
				var u := fmod(float(i) * 0.61803, 1.0)
				var a := u * TAU + now * (0.016 + 0.02 * fmod(float(i) * 0.37, 1.0))
				var q: Vector2 = (h.p as Vector2) + Vector2.from_angle(a) * (HERD_R + 90.0) * sqrt(fmod(float(i) * 0.7548, 1.0))
				ci.draw_circle(q, (0.9 + 1.4 * fmod(float(i) * 0.29, 1.0)) / sqrt(z), Color(col, 0.08 + 0.26 * (0.5 + 0.5 * sin(now * (0.7 + u) + i))))
		for f in h.list:
			var s := half(f)
			if str(f["do"]) == "stun":
				for i in range(5):
					ci.draw_circle((f.p as Vector2) + Vector2.from_angle(f.a) * s.x * 0.7 + Vector2.from_angle(now * 4.0 + i * TAU / 5.0) * Vector2(16.0, 8.0), 2.0, Color("#ffe27a"))
			if float(f.hp) < float(f.max) or is_same(f, target):
				_bar(ci, f, s, z)
	for q in puffs:
		var u := float(q.t) / 3.5
		for i in range(7):
			ci.draw_circle((q.p as Vector2) + Vector2.from_angle(i * 0.9) * 20.0 * (0.4 + u), 14.0 + 22.0 * sqrt(u), Color(0.05, 0.03, 0.12, 0.5 * (1.0 - u)))
	for x in haz:
		if x.t < 0.0:
			continue
		var u := clampf(float(x.t) / float(x.life), 0.0, 1.0)
		var c := Color(x.col)
		match str(x.kind):
			"ring":
				var a0 := float(x.get("gap", 0.0)) + (0.55 if x.has("gap") else 0.0)
				var a1 := a0 + TAU - (1.1 if x.has("gap") else 0.0)
				ci.draw_arc(x.p, x.r, a0, a1, 72, Color(c, 0.25 * (1.0 - u)), 16.0, true)
				ci.draw_arc(x.p, x.r, a0, a1, 72, Color(c.lightened(0.5), 0.95 * (1.0 - u * 0.6)), 3.0, true)
			"shard":
				var way: Vector2 = (x.v as Vector2).normalized()
				ci.draw_line((x.p as Vector2) - way * 26.0, x.p, Color(c, 0.35), 7.0, true)
				ci.draw_colored_polygon(PackedVector2Array([(x.p as Vector2) + way * 12.0, (x.p as Vector2) + way.orthogonal() * 4.5, (x.p as Vector2) - way * 9.0, (x.p as Vector2) - way.orthogonal() * 4.5]), c.lightened(0.55))
			"ember":
				var k := (1.0 - u) * (0.8 + 0.2 * sin(now * 9.0 + float(x.p.x)))
				ci.draw_circle(x.p, float(x.r) * 1.5, Color(c, 0.18 * k))
				ci.draw_circle(x.p, float(x.r) * 0.75, Color(c, 0.75 * k))
				ci.draw_circle(x.p, float(x.r) * 0.35, Color(Color("#fff0c0"), 0.9 * k))
			"bolt":
				if x.has("lit"):
					var pts := PackedVector2Array()
					var from: Vector2 = x.from
					for i in range(12):
						var w := i / 11.0
						pts.append(from.lerp(x.p, w) + (Vector2(randf() - 0.5, randf() - 0.5) * 34.0 if i > 0 and i < 11 else Vector2.ZERO))
					ci.draw_polyline(pts, Color(c, 0.35), 8.0, true)
					ci.draw_polyline(pts, Color.WHITE, 2.4, true)
					ci.draw_circle(x.p, x.r, Color(c, 0.35))
				else:
					# it only crackles there, more and more
					for i in range(1 + int(float(x.t) / 0.8 * 3.0)):
						var q0: Vector2 = (x.p as Vector2) + Vector2.from_angle(randf() * TAU) * randf() * float(x.r) * 0.7
						var q1 := q0 + Vector2(randf_range(-9, 9), randf_range(-9, 9))
						ci.draw_polyline(PackedVector2Array([q0, q1, q1 + Vector2(randf_range(-10, 10), randf_range(-10, 10))]), Color(c.lightened(0.4), 0.8), 1.6 / z, true)
			"pull":
				for i in range(16):
					var w := fmod(now * 0.9 + i * 0.137, 1.0)
					var a := i * 2.4 + now * 0.4
					var q0: Vector2 = (x.p as Vector2) + Vector2.from_angle(a) * 380.0 * (1.0 - w)
					ci.draw_line(q0, q0 - Vector2.from_angle(a) * 26.0, Color(c, 0.55 * w), 1.8 / z, true)
	for b in bodies:
		if dr.visible(b.p, 60.0):
			ci.draw_arc(b.p, 26.0 + 3.0 * sin(now * 3.0), 0, TAU, 32, Color("#8fe07a", 0.75), 1.6 / z, true)

func _bar(ci, f: Dictionary, s: Vector2, z: float):
	var giant := int(Data.KINDS[f.k].rank) == 3
	var w := 120.0 if giant else clampf(s.x * 1.2, 24.0, 60.0)
	var at: Vector2 = (f.p as Vector2) - Vector2(w * 0.5, s.y + (62.0 if giant else 26.0))
	var hh := 4.0 if giant else 2.6
	ci.draw_rect(Rect2(at - Vector2(1, 1), Vector2(w + 2, hh + 2)), Color(0.01, 0.03, 0.05, 0.75))
	ci.draw_rect(Rect2(at, Vector2(w * clampf(float(f.hp) / float(f.max), 0.0, 1.0), hh)), Color("#ff7a5c") if float(f.mad) > 0.0 else Color("#ffd27a"))
	if giant:
		g.drawer.label(at + Vector2(w * 0.5, -7), str(Data.KINDS[f.k].name).to_upper(), Color(Data.RANK_COL[3]), 9)
