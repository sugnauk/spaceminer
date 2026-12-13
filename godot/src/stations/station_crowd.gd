extends RefCounted
## Living station crowds (v0.25, ticket #101). Each floor of the station has
## its own people (exchange.gd FLOORS crowd): spacers in the wardrobe's
## clothes, dock crew and station security, a few with a little companion
## bot trotting behind. They walk the floor's lanes and aisles between
## activity spots the layout leaves (exchange.gd add_spot): browse a
## display, queue at a counter (and shuffle up when the queue moves), sit
## and eat at a table or a bar stool, lean on the mezzanine railing, watch a
## holo display, or ride a lift (they vanish into it and later step out of
## another one). They pause rather than walk through you.
## Cheap by design: no physics or path search. Routes follow the fixed lane
## graph (lanes east-west, aisles north-south, stairs up to the
## mezzanine). Only the floor you are on is simulated; on it, people off
## screen tick at a quarter rate, and only people on screen are animated
## and drawn. No sound here (the ambience pass owns audio).

const BOTS := ["vx_bot_glim", "vx_bot_tink", "vx_bot_rollo"]
const TORSOS := ["", "", "jacket", "coat", "hoodie", "light", "jacket", "medium"]
const HAIRS := ["buzz", "crop", "mohawk", "long", "bun", "braids", ""]
const HELMETS := ["visor", "dome", "combat"]
const HEADS := ["round", "square", "long"]
const SIT_DROP := 4.5           # seated head layers sit 3 voxels lower
## What people do, by floor: activity -> weight.
const PLANS := {
	"lobby": {"sit": 0.18, "watch": 0.22, "lean": 0.12, "lift": 0.24, "queue": 0.06, "browse": 0.06, "wander": 0.12},
	"food": {"sit": 0.52, "queue": 0.18, "browse": 0.08, "lean": 0.08, "watch": 0.05, "lift": 0.04, "wander": 0.05},
	"gear": {"browse": 0.34, "queue": 0.14, "sit": 0.1, "lean": 0.12, "watch": 0.1, "lift": 0.1, "wander": 0.1},
	"ship": {"browse": 0.3, "queue": 0.14, "sit": 0.08, "lean": 0.1, "watch": 0.18, "lift": 0.1, "wander": 0.1},
}
const STAY := {"sit": [25.0, 60.0], "browse": [5.0, 12.0], "lean": [10.0, 25.0], "watch": [6.0, 14.0], "queue": [2.5, 5.0], "wander": [1.0, 4.0]}

var room
var rng := RandomNumberGenerator.new()
var npcs: Array = []            # everyone, every floor
var floors: Array = []          # per floor: its people
var tick := 0
var cloth: Array = []           # tint slots for clothes
var hair_slots: Array = []      # tint slots for hair
var drawn := 0                  # people drawn last frame (dev stats, tests)
var stepped := 0                # people stepped last frame

func _init(r, seed_ := 777):
	room = r
	rng.seed = seed_
	_pick_slots()
	for f in range(room.FLOORS.size()):
		floors.append([])
		for i in range(int(room.FLOORS[f].get("crowd", 24))):
			var n := make_npc(f)
			floors[f].append(n)
			npcs.append(n)
			_start(n)

## Crowd colours. The voxel shader only recolours livery paint for tint
## slots 48..63, and the hall uses most of them, so: clothes come in the
## sector liveries and the hall colour, skins in two slots (54, 55) and
## hair in two (62, 63), with the odd dyed head in a livery colour.
const HAIR := ["#2a1a10", "#121014"]

func _pick_slots():
	room.vox.set_tint(62, Color(HAIR[0]))
	room.vox.set_tint(63, Color(HAIR[1]))
	hair_slots = [62, 63, 62, 63, 62, room.ZONE_SLOT + 0, room.ZONE_SLOT + 4]
	for i in range(room.Items.SECTORS.size()):
		cloth.append(room.ZONE_SLOT + i)
	cloth.append(room.HALL_SLOT)

func make_npc(f: int) -> Dictionary:
	var roll := rng.randf()
	var style := "human"
	if roll < 0.12:
		style = "guard"
	elif roll < 0.24:
		style = "crew"
	var look := {
		"suit": cloth[rng.randi() % cloth.size()],
		"torso": TORSOS[rng.randi() % TORSOS.size()],
		"torso_col": cloth[rng.randi() % cloth.size()],
		"head": HEADS[rng.randi() % HEADS.size()],
		"skin": room.SKIN_SLOTS[rng.randi() % room.SKIN_SLOTS.size()],
		"hair": HAIRS[rng.randi() % HAIRS.size()],
		"hair_col": hair_slots[rng.randi() % hair_slots.size()],
		"helmet": HELMETS[rng.randi() % HELMETS.size()] if rng.randf() < 0.15 else "",
	}
	return {"id": npcs.size(), "p": Vector2.ZERO, "fl": f, "path": [], "state": "idle", "t": 0.0, "spot": {}, "q": {}, "qi": -1,
		"face": rng.randf() * TAU, "walk": rng.randf() * 10.0, "speed": rng.randf_range(34.0, 54.0) * (1.15 if style == "guard" else 1.0),
		"lofs": rng.randf_range(-14.0, 14.0), "style": style, "look": look, "lane": 1, "moving": false, "vis": false,
		"bot": BOTS[rng.randi() % BOTS.size()] if style == "human" and rng.randf() < 0.1 else "", "bot_p": Vector2.ZERO, "slot": room.HALL_SLOT}

## Put someone somewhere to begin with: mostly already busy at a spot, the
## rest out on the lanes about to head somewhere.
func _start(n: Dictionary):
	var f: int = n.fl
	var want := _pick(n)
	if want == "queue" and _join_queue(n, true):
		return
	if rng.randf() < 0.92 and want in ["sit", "browse", "lean", "watch"]:
		var s := _free_spot(f, want)
		if not s.is_empty():
			s.taken = n
			n.spot = s
			n.p = s.p
			n.lane = int(s.lane)
			n.face = float(s.face)
			n.state = "act"
			n.t = rng.randf_range(0.5, _stay(str(s.kind)) )
			n.bot_p = n.p + Vector2(10, 4)
			return
	var lane := 1 + rng.randi() % 3 if rng.randf() < 0.8 else 0
	n.lane = lane
	n.p = Vector2(rng.randf_range(5.0, room.floor_w(f) - 3.0) * room.T, room.lane_y(f, lane) + n.lofs)
	if room._stair_k(n.p) >= 0.0:
		n.p.x += 3.0 * room.T
	n.state = "idle"
	n.t = rng.randf_range(0.0, 3.0)
	n.bot_p = n.p + Vector2(10, 4)

func _stay(kind: String) -> float:
	var r: Array = STAY.get(kind, [3.0, 6.0])
	return rng.randf_range(float(r[0]), float(r[1]))

## Arriving on a floor: nothing to do (people there carry on where they
## were); kept as the hook for a future warm-up.
func wake(_f: int):
	pass

# ------------------------------------------------------------- stepping

func step(dt: float, f: int):
	tick += 1
	stepped = 0
	if dt <= 0.0:
		return
	var list: Array = floors[f]
	for i in range(list.size()):
		var n: Dictionary = list[i]
		n.vis = not str(n.state) == "gone" and room.visible_at(n.p, 40.0, room.floor_z(n.p))
		if n.vis:
			step_npc(n, dt)
			stepped += 1
		elif (i + tick) % 4 == 0:
			step_npc(n, dt * 4.0)
			stepped += 1

func step_npc(n: Dictionary, dt: float):
	match str(n.state):
		"walk":
			_move(n, dt)
		"act":
			n.t = float(n.t) - dt
			if not n.q.is_empty():
				_queue_step(n)
			elif float(n.t) <= 0.0:
				_leave(n)
				choose(n)
		"gone":
			n.t = float(n.t) - dt
			if float(n.t) <= 0.0:
				_reappear(n)
		_:
			n.t = float(n.t) - dt
			if float(n.t) <= 0.0:
				choose(n)
	if str(n.bot) != "":
		var want: Vector2 = n.p - Vector2.from_angle(float(n.face)) * 13.0 + Vector2(0, 5)
		n.bot_p = (n.bot_p as Vector2).lerp(want, minf(1.0, dt * 3.0))

func _move(n: Dictionary, dt: float):
	if n.path.is_empty():
		_arrive(n)
		return
	var to: Vector2 = n.path[0]
	var d: Vector2 = to - n.p
	var pl: Vector2 = room.player.p
	# wait for the player when they're right in the way; after a moment,
	# squeeze past (so nobody waits forever behind someone standing still)
	if pl.distance_to(n.p) < 16.0 and d.dot(pl - n.p) > 0.0 and room.fl == int(n.fl) and float(n.get("pass", 0.0)) <= 0.0:
		n.moving = false
		n["wait"] = float(n.get("wait", 0.0)) + dt
		if float(n.wait) > 1.5:
			n["pass"] = 2.0
			n.wait = 0.0
		return
	if float(n.get("pass", 0.0)) > 0.0:
		n.pass = float(n.pass) - dt
	var stp: float = float(n.speed) * dt
	n.moving = true
	if d.length() <= stp:
		n.p = to
		n.path.pop_front()
	else:
		n.p = (n.p as Vector2) + d.normalized() * stp
	if d.length() > 0.5:
		n.face = lerp_angle(float(n.face), d.angle(), minf(1.0, dt * 10.0))
	n.walk = float(n.walk) + stp

func _arrive(n: Dictionary):
	n.moving = false
	var s: Dictionary = n.spot
	if not n.q.is_empty():
		n.state = "act"
		n.face = float(n.q.face)
		n.t = _stay("queue")
		return
	if s.is_empty():
		n.state = "idle"
		n.t = _stay("wander")
		return
	if str(s.kind) == "lift":
		n.state = "gone"
		n.t = rng.randf_range(6.0, 18.0)
		s.taken = null
		n.spot = {}
		return
	n.state = "act"
	n.face = float(s.face)
	n.t = _stay(str(s.kind))

## Into a lift (or the sales hall): back out of a random lift later.
func _reappear(n: Dictionary):
	var f: int = n.fl
	var ls: Array = []
	for s in room.spots[f]:
		if str(s.kind) == "lift":
			ls.append(s)
	if ls.is_empty():
		n.state = "idle"
		n.t = 1.0
		return
	var s: Dictionary = ls[rng.randi() % ls.size()]
	n.p = s.p
	n.bot_p = n.p
	n.lane = int(s.lane)
	n.spot = s
	n.state = "act"
	n.t = 0.3
	n.face = float(s.face) + PI

## Queues: wait your turn, step up when the place ahead frees, get served
## at the front.
func _queue_step(n: Dictionary):
	var q: Dictionary = n.q
	var i: int = n.qi
	if i > 0 and q.occ[i - 1] == null:
		q.occ[i] = null
		q.occ[i - 1] = n
		n.qi = i - 1
		n.path = [q.slots[i - 1]]
		n.state = "walk"
		return
	if i == 0 and float(n.t) <= 0.0:
		_leave(n)
		choose(n)

## Leave the spot or queue place you're at, back to its lane.
func _leave(n: Dictionary):
	var f: int = n.fl
	if not n.q.is_empty():
		var q: Dictionary = n.q
		if int(n.qi) >= 0 and is_same(q.occ[int(n.qi)], n):
			q.occ[int(n.qi)] = null
		n.lane = int(q.lane)
		n.path = [Vector2(n.p.x, room.lane_y(f, n.lane) + n.lofs * 0.5)]
		n.q = {}
		n.qi = -1
		return
	var s: Dictionary = n.spot
	if not s.is_empty():
		if is_same(s.taken, n):
			s.taken = null
		var back: Array = []
		var via: Array = s.get("via", [])
		for k in range(via.size() - 1, -1, -1):
			back.append(via[k])
		back.append(Vector2(float(s.dx), room.lane_y(f, int(s.lane)) + n.lofs * 0.5))
		n.lane = int(s.lane)
		n.path = back
	n.spot = {}

## What someone feels like doing, by the floor's plan.
func _pick(n: Dictionary) -> String:
	var plan: Dictionary = PLANS.get(str(room.FLOORS[int(n.fl)].id), PLANS.gear)
	if str(n.style) == "guard":
		plan = {"wander": 0.6, "lean": 0.2, "watch": 0.1, "lift": 0.1}
	var roll := rng.randf() * _sum(plan)
	for k in plan:
		roll -= float(plan[k])
		if roll <= 0.0:
			return str(k)
	return "wander"

## Join the back of a counter queue (place: stand there already).
func _join_queue(n: Dictionary, place: bool) -> bool:
	var f: int = n.fl
	var qs: Array = room.queues[f]
	if qs.is_empty():
		return false
	for _try in range(4):
		var q: Dictionary = qs[rng.randi() % qs.size()]
		var free: int = q.occ.find(null)
		if free < 0:
			continue
		q.occ[free] = n
		n.q = q
		n.qi = free
		n.spot = {}
		if place:
			n.p = q.slots[free]
			n.lane = int(q.lane)
			n.face = float(q.face)
			n.state = "act"
			n.t = _stay("queue")
			n.bot_p = n.p
		else:
			var pre: Array = n.path.duplicate()
			var from: Vector2 = pre.back() if not pre.is_empty() else n.p
			n.path = pre + route(f, int(n.lane), from.x, int(q.lane), (q.slots[free] as Vector2).x, n.lofs) + [q.slots[free]]
			n.state = "walk"
		return true
	return false

## Pick what to do next and set off.
func choose(n: Dictionary):
	var f: int = n.fl
	var want := _pick(n)
	var pre: Array = n.path.duplicate()
	var from: Vector2 = pre.back() if not pre.is_empty() else n.p
	if want == "queue":
		if _join_queue(n, false):
			return
		want = "browse"
	if want != "wander":
		var s := _free_spot(f, want)
		if not s.is_empty():
			s.taken = n
			n.spot = s
			n.path = pre + route(f, int(n.lane), from.x, int(s.lane), float(s.dx), n.lofs) + [Vector2(float(s.dx), room.lane_y(f, int(s.lane)) + n.lofs * 0.3)] + s.get("via", []) + [s.p]
			n.state = "walk"
			return
	# wander: stroll to another point on a lane
	var lane := 1 + rng.randi() % 3 if rng.randf() < 0.75 else 0
	var x: float = rng.randf_range(5.0, room.floor_w(f) - 3.0) * room.T
	n.spot = {}
	n.path = pre + route(f, int(n.lane), from.x, lane, x, n.lofs)
	n.lane = lane
	n.state = "walk"

func _sum(d: Dictionary) -> float:
	var s := 0.0
	for k in d:
		s += float(d[k])
	return s

func _free_spot(f: int, kind: String) -> Dictionary:
	var list: Array = room.spots[f]
	if list.is_empty():
		return {}
	for _try in range(24):
		var s: Dictionary = list[rng.randi() % list.size()]
		if str(s.kind) == kind and (s.taken == null or str(s.kind) == "lift"):
			return s
	return {}

## The waypoints from (lane a, x xa) to (lane b, x xb) along the lane graph:
## lanes run east-west, aisles cross the atrium, stairs climb to the
## mezzanine (lane 0). ofs spreads people across the lane's width.
func route(f: int, a: int, xa: float, b: int, xb: float, ofs := 0.0) -> Array:
	var T: float = room.T
	var out: Array = []
	if a == b:
		out.append(Vector2(xb, room.lane_y(f, b) + ofs))
		return out
	if a > 0 and b > 0:
		var best := xa
		var bd := INF
		for ax in room.aisles(f):
			var x: float = float(ax) * T + ofs * 0.5
			var d := absf(xa - x) + absf(x - xb)
			if d < bd:
				bd = d
				best = x
		out.append(Vector2(best, room.lane_y(f, a) + ofs))
		out.append(Vector2(best, room.lane_y(f, b) + ofs))
		out.append(Vector2(xb, room.lane_y(f, b) + ofs))
		return out
	# one end on the mezzanine: by the nearest stair
	var sx := 0.0
	var sd := INF
	for s in room.FLOORS[f].stairs:
		var x2: float = (float(s) + 1.0) * T + clampf(ofs, -12.0, 12.0)
		var d2 := absf(xa - x2) + absf(x2 - xb)
		if d2 < sd:
			sd = d2
			sx = x2
	var top: float = room.oy(f) + (room.DECK_D - 0.9) * T
	var bot: float = room.oy(f) + (room.DECK_D + 2.6) * T
	if a == 0:
		out.append(Vector2(sx, room.lane_y(f, 0) + ofs))
		out.append(Vector2(sx, top))
		out.append(Vector2(sx, bot))
		out.append_array(route(f, 1, sx, b, xb, ofs))
	else:
		out.append_array(route(f, a, xa, 1, sx, ofs))
		out.append(Vector2(sx, bot))
		out.append(Vector2(sx, top))
		out.append(Vector2(sx, room.lane_y(f, 0) + ofs))
		out.append(Vector2(xb, room.lane_y(f, 0) + ofs))
	return out

# --------------------------------------------------------------- drawing

func draw(v, f: int):
	drawn = 0
	for n in floors[f]:
		if not n.vis or str(n.state) == "gone":
			continue
		drawn += 1
		var p: Vector2 = n.p
		var z: float = room.floor_z(p)
		var order: float = room.char_order(p)
		var mv: bool = n.moving and str(n.state) == "walk"
		var sit: bool = str(n.state) == "act" and not n.spot.is_empty() and str(n.spot.kind) == "sit"
		var bz: float = z + (room.bounce(n.walk, true) if mv else 0.0)
		var face: float = n.face
		match str(n.style):
			"guard":
				v.put(room.frame("vx_chr_guard", n.walk, mv), p, face, 1.0, room.tint(room.HALL_SLOT), bz, order)
			"crew":
				v.put("vx_chr_crew", p, face, 1.0, room.tint(int(n.look.suit)), bz, order)
			_:
				var lk: Dictionary = n.look
				var pose := "idle"
				if sit and v.has_sprite("vx_chr_body_sit"):
					pose = "sit"
				elif mv:
					pose = "walk0" if int(float(n.walk) / 9.0) % 2 == 0 else "walk1"
				var hz: float = bz - (SIT_DROP if pose == "sit" else 0.0)
				v.put("vx_chr_body_" + pose, p, face, 1.0, room.tint(int(lk.suit)), bz, order)
				if str(lk.torso) != "":
					v.put("vx_chr_torso_" + str(lk.torso), p, face, 1.0, room.tint(int(lk.torso_col)), hz, order + 0.001)
				v.put("vx_chr_head_" + str(lk.head), p, face, 1.0, room.tint(int(lk.skin)), hz, order + 0.002)
				if str(lk.helmet) != "":
					v.put("vx_chr_helmet_" + str(lk.helmet), p, face, 1.0, room.tint(int(lk.torso_col)), hz, order + 0.003)
				elif str(lk.hair) != "":
					v.put("vx_chr_hair_" + str(lk.hair), p, face, 1.0, room.tint(int(lk.hair_col)), hz, order + 0.003)
		if str(n.bot) != "":
			var bp: Vector2 = n.bot_p
			v.put(str(n.bot), bp, (p - bp).angle(), 0.55, Color(0, 0, 0, 1), room.floor_z(bp) + (absf(sin(float(n.walk) * 0.4)) * 0.8 if mv else 0.0), room.char_order(bp))
