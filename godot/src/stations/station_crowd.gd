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

const Oruun := preload("res://src/stations/oruun.gd")
const Thessil := preload("res://src/stations/thessil.gd")
const Circle := preload("res://src/stations/circle.gd")
const OruunQuarter := preload("res://src/stations/oruun_quarter.gd")
const CHAT := 0.24              # how often someone stops to talk instead
const OWN := 0.75               # how often a regular (regulars.gd) goes to their own corner
const CHAT_FAR := 260.0         # how far someone will cross the floor for a word
const SHARE_TABLE := 0.6        # how often someone picks a seat across from company
const GLIMMER := "vx_or_glimmer"   # an Oruun's companion floats beside them
const CrewLook := preload("res://src/onfoot/crew_look.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Routines := preload("res://src/stations/routines.gd")
const BOTS := ["vx_bot_glim", "vx_bot_tink", "vx_bot_rollo"]
const TORSOS := ["", "", "jacket", "coat", "hoodie", "light", "jacket", "medium"]
const HAIRS := ["buzz", "crop", "mohawk", "long", "bun", "braids", ""]
const HELMETS := ["visor", "dome", "combat"]
const HEADS := ["round", "slim", "broad"]
const SEALED := ["wisp", "courier", "dockhand", "scav", "kestrel", "brace", "ram", "vesper"]    # the armour of people who keep their helmet on
const VHARR := "vharr"          # guard_model: the Swarm's own soldiers (brood.gd)
const SIT_DROP := 4.5           # seated head layers sit 3 voxels lower
## What people do, by floor: activity -> weight.
const PLANS := {
	"lobby": {"sit": 0.18, "watch": 0.22, "lean": 0.12, "lift": 0.24, "queue": 0.06, "browse": 0.06, "wander": 0.12},
	"food": {"sit": 0.52, "queue": 0.18, "browse": 0.08, "lean": 0.08, "watch": 0.05, "lift": 0.04, "wander": 0.05},
	"gear": {"browse": 0.34, "queue": 0.14, "sit": 0.1, "lean": 0.12, "watch": 0.1, "lift": 0.1, "wander": 0.1},
	"ship": {"browse": 0.3, "queue": 0.14, "sit": 0.08, "lean": 0.1, "watch": 0.18, "lift": 0.1, "wander": 0.1},
	"quarter": {"sit": 0.36, "watch": 0.12, "lean": 0.12, "queue": 0.08, "browse": 0.08, "lift": 0.06, "wander": 0.18},
}
## Locals out for something (day_shift.gd).
const LOCAL_PLAN := {"sit": 0.45, "queue": 0.2, "browse": 0.25, "lean": 0.05, "wander": 0.05}
## Walking feel.
const RADIUS := 5.5             # a person's footprint (wu); two never overlap closer than 2x
const PLAYER_R := 6.5           # yours: you push people aside by the overlap
const SPACE := 15.0             # walkers steer to keep about this far from others
const ACCEL := 150.0            # how fast people speed up, slow down and swerve (wu/s^2)
const CORNER := 18.0            # how early they turn for the next waypoint (rounds corners)
const TURN := 7.0               # how fast they turn to face where they go
const LATE := 160.0               # a place in a queue is lost from this far
const STAY := {"sit": [25.0, 60.0], "browse": [5.0, 12.0], "lean": [10.0, 25.0], "watch": [6.0, 14.0], "queue": [2.5, 5.0], "wander": [1.0, 4.0]}

var room
var rng := RandomNumberGenerator.new()
var or_rng := RandomNumberGenerator.new()   # who is Oruun: its own dice, so the rest of the crowd stays as it was
var th_rng := RandomNumberGenerator.new()   # and who is Thessil
var npcs: Array = []            # everyone, every floor
var floors: Array = []          # per floor: its people
var tick := 0
var cloth: Array = []           # tint slots for clothes
var hair_slots: Array = []      # tint slots for hair
var guard_model := ""            # everyone who keeps order here wears this (a model with a walk cycle), or VHARR
var drawn := 0                  # people drawn last frame (dev stats, tests)
var stepped := 0                # people stepped last frame
var mix: Dictionary = {}        # the station style's crowd mix

func _init(r, seed_ := 777):
	room = r
	rng.seed = seed_
	or_rng.seed = seed_ + 40961
	th_rng.seed = seed_ + 61403
	_pick_slots()
	# task 5.7: the station's style sets who is about (faction_style.gd
	# STATIONS crowd): a Swarm station is quieter and sealed-suited, a Clan
	# hold full of dock crew, a free port busy with bots in tow
	mix = room.get("rs").get("crowd", {}) if room.get("rs") is Dictionary else {}
	if str(mix.get("plate", "")) == VHARR:
		guard_model = VHARR
	for f in range(room.FLOORS.size()):
		floors.append([])
		for i in range(maxi(4, roundi(float(room.FLOORS[f].get("crowd", 24)) * float(mix.get("size", 1.0))))):
			var n := make_npc(f)
			floors[f].append(n)
			npcs.append(n)
			_start(n)
		_start_chats(f)

## Crowd colours. The voxel shader only recolours livery paint for tint
## slots 48..63, and the hall uses most of them, so: clothes come in the
## sector liveries and the hall colour, skins in two slots (54, 55) and
## hair in two (62, 63), with the odd dyed head in a livery colour.
const HAIR := ["#2a1a10", "#121014"]

func _pick_slots():
	room.vox.set_tint(62, Color(HAIR[0]))
	room.vox.set_tint(63, Color(HAIR[1]))
	hair_slots = [62, 63, 62, 63, 62, 63, 62, 63, 62, room.ZONE_SLOT + 4]
	for i in range(room.Items.SECTORS.size()):
		cloth.append(room.ZONE_SLOT + i)
	cloth.append(room.HALL_SLOT)

func make_npc(f: int) -> Dictionary:
	var roll := rng.randf()
	var style := "human"
	var gs := float(mix.get("guard", 0.12))
	if roll < gs:
		style = "guard"
	elif roll < gs + float(mix.get("crew", 0.12)):
		style = "crew"
	var look := {
		"suit": cloth[rng.randi() % cloth.size()],
		"torso": TORSOS[rng.randi() % TORSOS.size()],
		"torso_col": cloth[rng.randi() % cloth.size()],
		"head": HEADS[rng.randi() % HEADS.size()],
		"skin": room.SKIN_SLOTS[rng.randi() % room.SKIN_SLOTS.size()],
		"hair": HAIRS[rng.randi() % HAIRS.size()],
		"hair_col": hair_slots[rng.randi() % hair_slots.size()],
		"helmet": HELMETS[rng.randi() % HELMETS.size()] if rng.randf() < float(mix.get("helmet", 0.15)) else "",
	}
	var bot: String = BOTS[rng.randi() % BOTS.size()] if style == "human" and rng.randf() < float(mix.get("bot", 0.1)) else ""
	var share := float(mix.get("oruun", 0.0))
	var green := float(mix.get("thessil", 0.0))
	var home: bool = room.has_method("is_quarter") and room.is_quarter(f)
	if home:
		share = room.quarter.share
		green = room.quarter.green
	if or_rng.randf() < share:
		# they do the same jobs as everyone: a guard stays a guard
		look = Oruun.worker(style, or_rng, room.HALL_SLOT) if style in ["guard", "crew"] else Oruun.passer(or_rng, cloth, home)
		style = "oruun"
		bot = GLIMMER if not look.has("job") and or_rng.randf() < 0.14 else ""
	elif th_rng.randf() < green:
		# the other neighbours, drawn and minded as the Oruun are (look.race)
		look = Thessil.worker(style, th_rng, room.HALL_SLOT) if style in ["guard", "crew"] else Thessil.passer(th_rng, cloth)
		style = "oruun"
		bot = ""
	return {"id": npcs.size(), "folk": _folk(style), "p": Vector2.ZERO, "fl": f, "path": [], "state": "idle", "t": 0.0, "spot": {}, "q": {}, "qi": -1,
		"face": rng.randf() * TAU, "walk": rng.randf() * 10.0, "speed": rng.randf_range(34.0, 54.0) * (1.15 if style == "guard" else 1.0),
		"lofs": rng.randf_range(-14.0, 14.0), "style": style, "look": look, "lane": 1, "moving": false, "vis": false,
		"bot": bot, "bot_p": Vector2.ZERO, "slot": room.HALL_SLOT,
		"v": Vector2.ZERO, "sep": Vector2.ZERO, "pause": 0.0, "gaze": 0.0, "home": Vector2.INF, "pace": rng.randf() * TAU}

## Who they are (folk.gd): seeded by their number, so the crowd's own dice
## roll as they always did.
func _folk(style: String) -> Dictionary:
	var k := npcs.size()
	var job := "town"
	match style:
		"guard":
			job = "officer"
		"crew":
			job = ["dockhand", "engineer", "dockhand", "pilot", "medic", "engineer"][k % 6]
	return Folk.make(job, rng.seed % 100003 + k * 31)

## Put someone somewhere to begin with: mostly already busy at a spot, the
## rest out on the lanes about to head somewhere.
func _start(n: Dictionary):
	var f: int = n.fl
	var want := _pick(n)
	if want == "queue" and _join_queue(n, true):
		return
	if rng.randf() < 0.92 and want in ["sit", "browse", "lean", "watch"]:
		var s := _free_spot(f, want, people(n))
		if not s.is_empty():
			s.taken = n
			n.spot = s
			n.p = s.p
			n.home = s.p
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
		n.vis = not str(n.state) == "gone" and _in_view(n.p)
		if n.vis:
			step_npc(n, dt)
			stepped += 1
		elif (i + tick) % 4 == 0:
			step_npc(n, dt * 4.0)
			stepped += 1
	_bump(list)

func _in_view(p: Vector2) -> bool:
	return room.visible_at(p, 40.0, room.floor_z(p))

## Personal space: walkers steer away from anyone close (n.sep, used on
## their next step) and nobody overlaps. A walker gives way to someone
## standing or sitting; two walkers both shuffle aside. Two people who are
## both settled never move each other, so those pairs are not looked at.
func _bump(list: Array):
	var cnt := list.size()
	var ps := PackedVector2Array()
	var ws := PackedFloat32Array()
	ps.resize(cnt)
	ws.resize(cnt)
	for i in range(cnt):
		var n: Dictionary = list[i]
		ps[i] = n.p
		ws[i] = -1.0 if str(n.state) == "gone" else _pushable(n)
	var sep := PackedVector2Array()
	var push := PackedVector2Array()
	sep.resize(cnt)
	push.resize(cnt)
	var sp2 := SPACE * SPACE
	var mind := RADIUS * 2.0
	var here := PackedInt32Array()         # everyone who is about, and those walking
	var walkers := PackedInt32Array()
	for i in range(cnt):
		if ws[i] >= 0.0:
			here.append(i)
		if ws[i] > 0.0:
			walkers.append(i)
	for i in here:
		var aw := ws[i]
		var pa := ps[i]
		for j in (here if aw > 0.0 else walkers):
			if j <= i:
				continue
			var bw := ws[j]
			var d := ps[j] - pa
			if absf(d.x) >= SPACE or absf(d.y) >= SPACE:
				continue
			var d2 := d.length_squared()
			if d2 >= sp2:
				continue
			var dl := sqrt(d2)
			var dir: Vector2 = d / dl if dl > 0.01 else Vector2.from_angle(float(i) * 2.4)
			# steer: the closer, the stronger
			var k := 1.0 - dl / SPACE
			sep[i] -= dir * k
			sep[j] += dir * k
			if dl < mind:
				var ov := (mind - dl) / (aw + bw)
				push[i] -= dir * ov * aw
				push[j] += dir * ov * bw
	for i in range(cnt):
		var n: Dictionary = list[i]
		n.sep = sep[i]
		if push[i] != Vector2.ZERO:
			_nudge(n, push[i])

## How easily someone is moved when bumped: walkers 1, anyone settled 0
## (they hold their spot and the walker goes round them). Someone in the
## last stride to their seat or counter slips in without being shoved.
func _pushable(n: Dictionary) -> float:
	if str(n.state) != "walk":
		return 0.0
	if n.path.size() == 1 and ((n.path[0] as Vector2) - (n.p as Vector2)).length_squared() < 256.0:
		return 0.0
	return 1.0

## Move someone aside, unless that would put them in a wall or a counter.
func _nudge(n: Dictionary, by: Vector2):
	if by.length_squared() < 0.0001:
		return
	var np: Vector2 = (n.p as Vector2) + by
	if not room.blocked(np, 4.0):
		n.p = np

func step_npc(n: Dictionary, dt: float):
	if float(n.get("hi", 0.0)) > 0.0:
		n.hi = float(n.hi) - dt
	match str(n.state):
		"walk":
			_move(n, dt)
		"act":
			n.t = float(n.t) - dt
			_settle(n, dt)
			if n.has("fa"):
				n.face = _turn(float(n.face), float(n.fa), dt, 6.0)
			if not n.q.is_empty():
				_queue_step(n)
			elif float(n.t) <= 0.0:
				_leave(n)
				choose(n)
		"talk":
			_talk(n, dt)
		"gone":
			n.t = float(n.t) - dt
			if float(n.t) <= 0.0:
				_reappear(n)
		_:
			n.t = float(n.t) - dt
			_settle(n, dt)
			# stood about: glance around now and then
			n.gaze = float(n.gaze) - dt
			if float(n.gaze) <= 0.0:
				n.gaze = rng.randf_range(1.5, 4.0)
				n["look_a"] = float(n.face) + rng.randf_range(-1.2, 1.2)
			if n.has("look_a"):
				n.face = _turn(float(n.face), float(n.look_a), dt, 2.5)
			if float(n.t) <= 0.0:
				choose(n)
	if str(n.state) != "gone":
		_shove(n)
	if str(n.bot) != "":
		var want: Vector2 = n.p - Vector2.from_angle(float(n.face)) * 13.0 + Vector2(0, 5)
		var was: Vector2 = n.bot_p
		n.bot_p = was.lerp(want, minf(1.0, dt * 3.0))
		n.bot_gone = float(n.get("bot_gone", 0.0)) + was.distance_to(n.bot_p) / 0.82      # drawn smaller than yours

## You walk through people: anyone you bump steps aside by the overlap
## (except someone sitting down, who stays put).
func _shove(n: Dictionary):
	if room.fl != int(n.fl):
		return
	var pl: Vector2 = room.player.p
	var d: Vector2 = (n.p as Vector2) - pl
	var mind := RADIUS + PLAYER_R
	var d2 := d.length_squared()
	if d2 >= mind * mind or _sitting(n):
		return
	var dl := sqrt(d2)
	var dir: Vector2 = d / dl if dl > 0.01 else Vector2.from_angle(float(n.face) + PI * 0.5)
	_nudge(n, dir * (mind - dl))

## Ease round toward an angle, never faster than half a turn in a third
## of a second (so nobody spins on the spot).
func _turn(face: float, to: float, dt: float, rate: float) -> float:
	var d := angle_difference(face, to)
	return face + clampf(d * minf(1.0, dt * rate), -9.0 * dt, 9.0 * dt)

func _sitting(n: Dictionary) -> bool:
	return str(n.state) == "act" and not n.spot.is_empty() and str(n.spot.kind) == "sit"

## Someone standing at a place (a display, a queue, the railing) who got
## bumped eases back to it.
func _settle(n: Dictionary, dt: float):
	var h: Vector2 = n.home
	if h == Vector2.INF:
		return
	var d: Vector2 = h - (n.p as Vector2)
	if d.length_squared() > 0.25 and (room.player.p as Vector2).distance_to(h) > RADIUS + PLAYER_R + 2.0:
		n.p = (n.p as Vector2) + d * minf(1.0, dt * 3.0)

## Walk the path like a person: steer at the next waypoint (turning early
## so corners come out round), ease up to a speed that drifts a little,
## slow down to arrive, keep space from others and swerve round you.
func _move(n: Dictionary, dt: float):
	n.home = Vector2.INF
	if n.path.is_empty():
		_arrive(n)
		return
	var p: Vector2 = n.p
	var v: Vector2 = n.v
	# a pause on the way: slow to a stop and look about
	if float(n.pause) > 0.0:
		n.pause = float(n.pause) - dt
		v = v.move_toward(Vector2.ZERO, ACCEL * 1.5 * dt)
		n.v = v
		n.p = p + v * dt
		n.walk = float(n.walk) + v.length() * dt
		n.moving = v.length() > 6.0
		if n.has("look_a"):
			n.face = _turn(float(n.face), float(n.look_a), dt, 3.0)
		return
	var to: Vector2 = n.path[0]
	var d: Vector2 = to - p
	# round the corner: head for the next point once this one is close
	if n.path.size() > 1:
		var nxt: Vector2 = n.path[1]
		var cr := minf(CORNER, to.distance_to(nxt) * 0.45)
		if d.length() < maxf(cr, v.length() * dt):
			n.path.pop_front()
			if n.path.size() > 1 and rng.randf() < 0.05 and n.q.is_empty():
				n.pause = rng.randf_range(0.6, 1.8)
				n["look_a"] = float(n.face) + rng.randf_range(-1.4, 1.4)
			to = nxt
			d = to - p
	var dl := d.length()
	var last: bool = n.path.size() == 1
	# pace: a slow drift either side of their own speed
	n.pace = float(n.pace) + dt * 0.35
	var sp := float(n.speed) * (1.0 + 0.12 * sin(float(n.pace)))
	if last:
		sp *= clampf(dl / 22.0, 0.3, 1.0)
	var want: Vector2 = (d / dl if dl > 0.01 else Vector2.ZERO) * sp
	# keep space from others (not on the final stride into a seat or queue)
	if not (last and dl < 16.0):
		var sv: Vector2 = n.sep
		want += sv * sp * 0.9
		# someone dead ahead pushes straight back along the path and two
		# walkers meeting head-on would stall nose to nose: keep to the side
		# (the same hand for everyone, so they pass each other)
		if sv.length() > 0.05 and want.length() > 0.01 and -sv.normalized().dot(d / maxf(dl, 0.01)) > 0.8:
			want += (d / maxf(dl, 0.01)).orthogonal() * sp * minf(1.0, sv.length()) * 0.8
		# swerve round you if you're just ahead
		if room.fl == int(n.fl):
			var pd: Vector2 = (room.player.p as Vector2) - p
			var pl := pd.length()
			if pl < 30.0 and pl > 0.01 and pd.dot(want) > 0.0:
				var side := want.orthogonal().normalized()
				if side.dot(pd) > 0.0:
					side = -side
				want += side * sp * (1.0 - pl / 30.0) * 1.2
	v = v.move_toward(want, ACCEL * dt)
	var stp := v.length() * dt
	n.moving = true
	if last and dl <= maxf(stp, 1.5):
		n.p = to
		n.path.pop_front()
		v *= 0.5
	else:
		n.p = p + v * dt
	n.v = v
	if v.length() > 4.0:
		n.face = _turn(float(n.face), v.angle(), dt, TURN)
	n.walk = float(n.walk) + stp

func _arrive(n: Dictionary):
	n.moving = false
	if n.has("rt"):                 # someone with a routine (day_shift.gd)
		n.v = Vector2.ZERO
		n.home = n.p
		room.day.arrived(n)
		return
	if n.get("ring") != null:
		n.v = Vector2.ZERO
		n.home = n.p
		n.state = "talk"
		Circle.arrive(n, or_rng.randf_range(14.0, 36.0))
		return
	var s: Dictionary = n.spot
	n.v = Vector2.ZERO
	n.home = n.p
	if not n.q.is_empty():
		n.state = "act"
		n["fa"] = float(n.q.face)
		n.t = _stay("queue")
		return
	if s.is_empty():
		n.state = "idle"
		n.t = _stay("wander") if not n.has("duty") else room.day.rest(n)
		n.gaze = rng.randf_range(0.5, 2.0)
		return
	if str(s.kind) == "lift":
		n.state = "gone"
		n.erase("bag")
		n.home = Vector2.INF
		n.t = rng.randf_range(6.0, 18.0)
		s.taken = null
		n.spot = {}
		return
	n.state = "act"
	n["fa"] = float(s.face)     # turn to the display, table or railing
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
	n.home = Vector2.INF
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
	var ahead = q.occ[i - 1] if i > 0 else null
	# somebody still a long way off, who may not even be moving, holds nobody up
	var late: bool = ahead != null and str(ahead.state) == "walk" and (ahead.p as Vector2).distance_to(q.slots[i - 1]) > LATE
	if i > 0 and (ahead == null or late):
		q.occ[i] = ahead
		if late:
			ahead.qi = i
			ahead.path = (ahead.path as Array).slice(0, -1) + [q.slots[i]]
		q.occ[i - 1] = n
		n.qi = i - 1
		n.path = [q.slots[i - 1]]
		n.state = "walk"
		return
	if i == 0 and float(n.t) <= 0.0:
		if room.get("day") != null and str(n.style) == "human" and not n.folk.has("race") and (Folk.dice(n.folk, tick) < 0.6 or n.has("errand")):
			n["bag"] = true             # what they came for
		_leave(n)
		choose(n)

## Leave the spot or queue place you're at, back to its lane.
func _leave(n: Dictionary):
	Circle.leave(n)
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
	if n.has("errand"):             # a captain ashore
		return room.regulars.want(n)
	var plan: Dictionary = PLANS.get(str(room.FLOORS[int(n.fl)].id), PLANS.gear)
	if str(n.style) == "guard" or str(n.look.get("job", "")) == "guard":
		plan = {"wander": 0.6, "lean": 0.2, "watch": 0.1, "lift": 0.1}
	elif n.has("local"):
		plan = LOCAL_PLAN
	var roll := rng.randf() * _sum(plan)
	for k in plan:
		roll -= float(plan[k])
		if roll <= 0.0:
			return str(k)
	return "wander"

## Join the back of a counter queue (place: stand there already).
func _join_queue(n: Dictionary, place: bool) -> bool:
	var f: int = n.fl
	var qs: Array = room.queues[f] if not n.has("errand") else room.regulars.counters(n)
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
			n.home = n.p
			n.lane = int(q.lane)
			n.face = float(q.face)
			n.state = "act"
			n.t = _stay("queue")
			n.bot_p = n.p
		else:
			var pre: Array = n.path.duplicate()
			var from: Vector2 = pre.back() if not pre.is_empty() else n.p
			n.path = pull(f, n.p, pre + route(f, int(n.lane), from.x, int(q.lane), (q.slots[free] as Vector2).x, n.lofs)) + [q.slots[free]]
			n.state = "walk"
		return true
	return false

## Pick what to do next and set off.
func choose(n: Dictionary):
	var f: int = n.fl
	if or_rng.randf() < CHAT and _chat(n):
		return
	var want := _pick(n)
	var pre: Array = n.path.duplicate()
	var from: Vector2 = pre.back() if not pre.is_empty() else n.p
	if want == "queue":
		if _join_queue(n, false):
			return
		want = "browse"
	if want != "wander":
		var s := _spot_for(n, want)
		if not s.is_empty():
			s.taken = n
			n.spot = s
			n.path = pull(f, n.p, pre + route(f, int(n.lane), from.x, int(s.lane), float(s.dx), n.lofs) + [Vector2(float(s.dx), room.lane_y(f, int(s.lane)) + n.lofs * 0.3)]) + s.get("via", []) + [s.p]
			n.state = "walk"
			return
	# wander: stroll to another point on a lane
	var lane := 1 + rng.randi() % 3 if rng.randf() < 0.75 else 0
	var x: float = rng.randf_range(5.0, room.floor_w(f) - 3.0) * room.T
	n.spot = {}
	var path := pre + route(f, int(n.lane), from.x, lane, x, n.lofs)
	# end somewhere off the lane's line now and then, where there's room
	var end: Vector2 = path.back()
	var off := end + Vector2(0.0, rng.randf_range(-0.4, 0.4) * room.T)
	if not room.blocked(off, 6.0) and room._stair_k(off) < 0.0:
		path[path.size() - 1] = off
	n.path = pull(f, n.p, path)
	n.lane = lane
	n.state = "walk"

func _sum(d: Dictionary) -> float:
	var s := 0.0
	for k in d:
		s += float(d[k])
	return s

## Which people they belong to: "human", "oruun" or "thessil".
static func people(n: Dictionary) -> String:
	return str(n.look.get("race", "oruun")) if str(n.style) == "oruun" else str(n.folk.get("race", "human"))

## Where n goes for this: a regular mostly to their own corner (n.haunt).
func _spot_for(n: Dictionary, want: String) -> Dictionary:
	if n.has("haunt") and (n.has("errand") or or_rng.randf() < OWN):
		for s in n.haunt:
			if s.taken == null:
				return s
	if n.has("errand"):              # a captain goes on to one of the nearer ones
		var l: Array = room.spots[int(n.fl)].filter(func(s): return str(s.kind) == want and s.taken == null and (s.p as Vector2).distance_to(n.p) > 60.0)
		l.sort_custom(func(a, b): return (a.p as Vector2).distance_squared_to(n.p) < (b.p as Vector2).distance_squared_to(n.p))
		return l[or_rng.randi() % mini(6, l.size())] if not l.is_empty() else {}
	return _free_spot(int(n.fl), want, people(n))

## The seats round here are the ones they go back to.
func stay_in(n: Dictionary, near: Vector2, kinds := ["sit", "lean", "watch"]):
	var l: Array = room.spots[int(n.fl)].filter(func(s): return str(s.kind) in kinds and (s.p as Vector2).distance_to(near) < 420.0)
	l.sort_custom(func(a, b): return (a.p as Vector2).distance_squared_to(near) < (b.p as Vector2).distance_squared_to(near))
	n["haunt"] = l.slice(0, 12)

## A regular's corner: the seats and places by one of the food counters, or
## wherever they are, and one of them to begin with.
func settle_in(n: Dictionary, near: Vector2):
	stay_in(n, near)
	for s in n.haunt:
		if s.taken == null:
			Circle.leave(n)
			if not n.q.is_empty():
				n.q.occ[int(n.qi)] = null
				n.q = {}
				n.qi = -1
			elif not n.spot.is_empty() and is_same(n.spot.taken, n):
				n.spot.taken = null
			s.taken = n
			n.spot = s
			n.p = s.p
			n.home = s.p
			n.lane = int(s.get("lane", 1))
			n.face = float(s.face)
			n["fa"] = n.face
			n.path = []
			n.moving = false
			n.state = "act"
			n.t = _stay(str(s.kind))
			n.bot_p = n.p
			return

## A free spot of this kind. A seat is best opposite someone, and best of all
## opposite someone who isn't one of your own (`who`).
func _free_spot(f: int, kind: String, who := "") -> Dictionary:
	var list: Array = room.spots[f]
	if list.is_empty():
		return {}
	if kind == "sit" and or_rng.randf() < SHARE_TABLE:
		var c := _company(list, who)
		if not c.is_empty():
			return c
	for _try in range(24):
		var s: Dictionary = list[rng.randi() % list.size()]
		if str(s.kind) == kind and (s.taken == null or str(s.kind) == "lift"):
			return s
	return {}

# ------------------------------------------------------------- company

## A free seat in this list across from someone, or {}.
func _company(list: Array, who: String) -> Dictionary:
	var at := or_rng.randi() % list.size()
	var own := {}
	var sat: Array = []              # a hall has hundreds of places, few of them seats someone is in
	for o in list:
		if o.taken != null and str(o.kind) == "sit":
			sat.append(o)
	if sat.is_empty():
		return {}
	for i in range(list.size()):
		var c: Dictionary = list[(at + i) % list.size()]
		if str(c.kind) != "sit" or c.taken != null:
			continue
		var m = _across(sat, c)
		if m == null:
			continue
		if people(m) != who:
			return c
		if own.is_empty():
			own = c
	return own

## Who is sitting across the table (or beside you on the bench), or null.
func _across(list: Array, s: Dictionary):
	for o in list:
		if o.taken == null or str(o.kind) != "sit" or is_same(o, s):
			continue
		var d2 := (o.p as Vector2).distance_squared_to(s.p)
		if d2 < 400.0 or (d2 < 3100.0 and cos(float(o.face) - float(s.face)) < -0.7):      # the quarter's tables are wide
			return o.taken
	return null

func _free_to_talk(n: Dictionary) -> bool:
	return str(n.state) == "idle" and n.spot.is_empty() and n.q.is_empty() and n.path.is_empty() and n.get("ring") == null and _chatty(n)

func _chatty(n: Dictionary) -> bool:
	return not n.has("rt") and not n.has("duty") and not (guard_model == VHARR and str(n.style) in ["guard", "crew"])

## Go and have a word with someone standing about, or join people who are
## talking already (circle.gd: up to four). Humans, Oruun and Thessil seek each
## other out first.
func _chat(n: Dictionary) -> bool:
	if not n.q.is_empty() or n.get("ring") != null or not _chatty(n):
		return false
	var best = null
	var to := Vector2.INF
	var at := -1
	var bd := CHAT_FAR
	for m in floors[int(n.fl)]:
		if is_same(m, n):
			continue
		var d: float = (m.p as Vector2).distance_to(n.p) * (0.4 if people(m) != people(n) else 1.0)
		if d >= bd:
			continue
		if str(m.state) == "talk" and m.get("ring") != null:
			var i := Circle.gap(m.ring, _stands)
			if i >= 0:
				bd = d
				best = m
				at = i
				to = Circle.spot(m.ring, i)
		elif _free_to_talk(m):
			var q := _beside(m.p, n.p)
			if q != Vector2.INF:
				bd = d
				best = m
				at = -1
				to = q
	if best == null or not _walk_up(n, to, int(best.lane)):
		return false
	n.spot = {}
	n["there"] = false
	n["chat_t"] = 0.0
	if at >= 0:
		Circle.join(best.ring, n, at)
	else:
		Circle.open(best, n, to)
		_stop(best, 60.0)       # they wait this long at most
	return true

## On the way to somebody at `to`; false when there is no way.
func _walk_up(n: Dictionary, to: Vector2, lane: int) -> bool:
	var f: int = n.fl
	var pre: Array = n.path.duplicate()
	var from: Vector2 = pre.back() if not pre.is_empty() else n.p
	n.path = pull(f, n.p, pre + route(f, int(n.lane), from.x, lane, to.x, n.lofs)) + [to]
	n.lane = lane
	n.state = "walk"
	return true

## n stands where they are and talks, for so long.
func _stop(n: Dictionary, secs: float):
	n.state = "talk"
	n.home = n.p
	n.moving = false
	n["there"] = true
	n["chat_t"] = secs

func _stands(p: Vector2) -> bool:
	return not room.blocked(p, 6.0) and room._stair_k(p) < 0.0

## Where to stand to talk to someone at p, coming from `from`: clear floor.
func _beside(p: Vector2, from: Vector2) -> Vector2:
	var side := 1.0 if from.x >= p.x else -1.0
	for a in [0.0, 0.5, -0.5, PI, PI - 0.5, PI + 0.5]:
		var q := p + Vector2.from_angle(a) * Circle.GAP * Vector2(side, 1.0)
		if _stands(q):
			return q
	return Vector2.INF

func _talk(n: Dictionary, dt: float):
	n.chat_t = float(n.get("chat_t", 0.0)) - dt
	if n.get("ring") == null or float(n.chat_t) <= 0.0:
		Circle.leave(n)
		n["there"] = false
		n.state = "idle"
		n.t = or_rng.randf_range(0.5, 2.0)
		return
	_settle(n, dt)
	n.face = _turn(float(n.face), Circle.look_at(n), dt, 6.0)

## People already deep in conversation when you arrive, by twos, threes and fours.
func _start_chats(f: int):
	var free: Array = floors[f].filter(_free_to_talk)
	while free.size() > 1:
		var a: Dictionary = free.pop_front()
		for k in range(1 + or_rng.randi() % (Circle.MOST - 1)):
			if free.is_empty():
				break
			var j := 0
			for i in range(free.size()):
				if people(free[i]) != people(a):       # a neighbour before one of their own
					j = i
					break
			var b: Dictionary = free[j]
			var to := Vector2.INF
			if a.get("ring") == null:
				to = _beside(a.p, b.p)
				if to != Vector2.INF:
					Circle.open(a, b, to)
					_stop(a, or_rng.randf_range(6.0, 40.0))
			else:
				var i := Circle.gap(a.ring, _stands)
				if i >= 0:
					to = Circle.spot(a.ring, i)
					Circle.join(a.ring, b, i)
			if to == Vector2.INF:
				break
			free.remove_at(j)
			b.p = to
			b.lane = a.lane
			b.bot_p = to + Vector2(6, 6)
			_stop(b, or_rng.randf_range(6.0, 40.0))
			b.face = Circle.look_at(b)
			a.face = Circle.look_at(a)

## A nod now and then, out of step with whoever you are talking to.
func nod(n: Dictionary) -> float:
	if str(n.state) != "talk" or not n.path.is_empty():
		return 0.0
	var u := fposmod(room.t * 0.45 + float(n.pace), 2.0)
	return -absf(sin(u * PI * 3.0)) * 0.9 if u < 0.67 else 0.0

## Straighten a route: skip any waypoint you can see past, so people cut
## diagonally across open floor instead of walking the lane grid's right
## angles. Only drops points (never adds), and only where a person-sized
## box clears every wall, counter and display on the way.
func pull(f: int, from: Vector2, pts: Array) -> Array:
	if pts.size() < 2:
		return pts
	var out: Array = []
	var at := from
	var i := 0
	while i < pts.size():
		var best := i
		for j in range(pts.size() - 1, i, -1):
			if clear(f, at, pts[j]):
				best = j
				break
		at = pts[best]
		out.append(at)
		i = best + 1
	return out

var _fsolids := {}
var _fshops := {}

## Can a person walk straight from a to b on floor f?
func clear(f: int, a: Vector2, b: Vector2) -> bool:
	if not _fsolids.has(f):
		var top: float = room.oy(f) - 50.0
		var bot: float = room.oy(f) + room.H * room.T + 50.0
		var l: Array = []
		for r in room.solids:
			if r.end.y >= top and r.position.y <= bot:
				l.append(r)
		_fsolids[f] = l
		var sh: Array = []
		for k in room.keepers:
			if int(k.fl) == f:
				sh.append(k.room)
		_fshops[f] = sh
	# shops are only entered and left by their front (the route's own
	# points), never cut across their low side walls
	var shops: Array = []
	for r in _fshops[f]:
		var ia: bool = r.has_point(a)
		if ia != r.has_point(b):
			return false
		if not ia and r.intersects(Rect2(a, Vector2.ZERO).expand(b)):
			shops.append(r)
	var box := Rect2(a, Vector2.ZERO).expand(b).grow(8.0)
	var near: Array = []
	for r in _fsolids[f]:
		if box.intersects(r):
			near.append(r)
	if near.is_empty() and shops.is_empty():
		return true
	var n := int(a.distance_to(b) / 7.0) + 1
	var hb := Vector2(6.0, 3.6)
	for k in range(0, n + 1):
		var q := a.lerp(b, float(k) / n)
		for r in shops:
			if r.grow(4.0).has_point(q):
				return false
		var qb := Rect2(q - hb, hb * 2.0)
		for r in near:
			if qb.intersects(r):
				return false
	return true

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
		if sit and n.spot.has("up"):         # a stool or a booth, and drawn over what they sit in
			z += float(n.spot.up)
			order = maxf(order, float(n.spot.get("over", order)))
		var walk := float(n.walk)
		var k: float = room._stair_k(p) if mv and sin(float(n.face)) > 0.3 else -1.0
		if k >= 0.0:                    # down a flight: feet on its treads
			z += Gait.down_lift(k)
			walk = Gait.down_dist(k)
		var bz: float = z + (room.bounce(walk, true) if mv else nod(n))
		var face: float = n.face
		if n.has("mate"):                    # looking for a ship (onfoot/crew.gd)
			CrewLook.draw(v, n.mate, p, face, z if mv else z + nod(n), order, {"walk": walk, "moving": mv, "sit": sit, "arms": _hands(n, mv), "turn": _gaze(n, mv), "t": room.t, "gear": int(n.mate.rank) > 0 and not sit, "helmet": false})
			continue
		match str(n.style):
			"guard" when guard_model == VHARR:
				v.put(brood(n, walk, mv), p, face, 1.0, Color(0, 0, 0, 1), z, order)
			"crew" when guard_model == VHARR:
				v.put(hand(n, walk, mv), p, face, 1.0, Color(0, 0, 0, 1), z, order)
				if int(n.id) % 5 == 0:
					v.add_light(p + Vector2.from_angle(face) * 12.0, z + 26.0, 44.0, Color(1.0, 0.25, 0.28), 0.6)
			"guard" when guard_model != "":
				v.put(room.frame(guard_model, walk, mv), p, face, 1.0, room.tint(room.HALL_SLOT), bz, order)
			"guard" when int(n.id) % 5 < 2:      # some in full armour, the rest in uniform
				Folk.armoured(v, _plate(n, str(mix.get("plate", "brace"))), p, face, Gait.pose(walk, true) if mv else "idle", bz, order)
			"oruun":
				Oruun.put(v, n.look, Oruun.pose(walk, mv, sit), p, face, bz, order, SIT_DROP, _hands(n, mv), _gaze(n, mv))
			"human" when str(n.look.helmet) != "":
				Folk.armoured(v, _plate(n, SEALED[int(n.id) % SEALED.size()]), p, face, "sit" if sit else (Gait.pose(walk, true) if mv else "idle"), bz, order)
			_:
				Folk.draw(v, n.folk, p, face, z if mv else z + nod(n), order, walk, mv, _hands(n, mv), "sit" if sit else str(n.get("legs", "")), _gaze(n, mv) if not dozes(n) else 0.25, 0.0, 2.4 + 0.3 * sin(room.t * 1.3) if dozes(n) else 0.0)
		if str(n.bot) != "":
			var bp: Vector2 = n.bot_p
			if str(n.bot) == GLIMMER:
				v.put(GLIMMER, bp, face, 0.55, Color(0, 0, 0, 1), room.floor_z(bp) + 17.0 + sin(room.t * 2.0 + float(n.pace)) * 1.5, room.char_order(bp))
				continue
			var hov := 5.0 + sin(float(n.pace) + bp.x * 0.05) if str(n.bot) == "vx_bot_glim" else 0.0
			v.put(room.g.machines.bot_pose(str(n.bot), "walk" if mv else "", float(room.g.time) + float(n.pace), float(n.get("bot_gone", 0.0))), bp, (p - bp).angle(), 0.55, Color(0, 0, 0, 1), room.floor_z(bp) + hov, room.char_order(bp))

## A Vharr soldier on duty: gunners, and a shield brute here and there.
static func brood(n: Dictionary, walk: float, mv: bool) -> String:
	var k := "vx_vh_brute" if int(n.id) % 4 == 0 else "vx_vh_gunner"
	return k + ("_w%d" % posmod(int(walk / 11.0), 4) if mv else "")

## Those who work there: haulers, some under a load, and a tender with its pod.
static func hand(n: Dictionary, walk: float, mv: bool) -> String:
	var f := "%d" % posmod(int(walk / 11.0), 4)
	if int(n.id) % 5 == 0:
		return "vx_vh_tender" + ("_w" + f if mv else "")
	if int(n.id) % 5 < 3:
		return "vx_vh_worker" + ("_cw" + f if mv else "_c")
	return "vx_vh_worker" + ("_w" + f if mv else "")

## The armour set someone goes about in: guards all in the station's colour,
## anyone else in the colour their clothes would be.
func _plate(n: Dictionary, key: String) -> Dictionary:
	if not n.has("plate"):
		var hall := str(room.rs.get("hall", "")) if room.get("rs") is Dictionary else ""
		n["plate"] = {"set": key, "cloth": Folk.near(Color(hall)) if str(n.style) == "guard" and hall != "" else int(n.folk.cloth)}
	return n.plate

## Asleep in their seat, late at night (one in three of those who sit about).
func dozes(n: Dictionary) -> bool:
	return room.day != null and str(n.state) == "act" and not n.spot.is_empty() and str(n.spot.kind) == "sit" and not n.spot.has("food") and not n.spot.has("play") and not n.has("regular") and not n.has("rt") and not n.has("hail") \
		and int(n.id) % 3 == 0 and Routines.night(room.day.hour()) > 0.6

## What someone's hands are doing: their spot or queue, who they are talking
## to (n.talk), or what they carry about.
func _hands(n: Dictionary, mv: bool) -> String:
	var who: Dictionary = n.look if str(n.style) == "oruun" else n.folk
	if n.has("regular"):
		if n.has("hail"):
			return "wave%d" % (int(float(n.hail) * 5.0) % 2)
	elif n.has("rt") or n.has("hail") or n.has("duty"):
		var a: String = room.day.arms(n, mv)
		if a != "-":
			return a
	if dozes(n):
		return "fold"
	if n.has("bag") and n.q.is_empty() and n.get("ring") == null and not _sitting(n):
		return "bag"
	if n.get("ring") != null and str(n.state) == "talk":
		return Circle.arms(n, who, room.t)
	if mv:
		var r := Folk.dice(who, 1)
		if str(n.style) == "crew" or (str(n.style) == "oruun" and str(n.look.get("job", "")) == "crew"):
			return "carry" if r < 0.3 else ("slate0" if r < 0.45 else "")
		return "drink0" if r < 0.08 else ("slate0" if r < 0.16 else "")
	if str(n.style) == "guard" or (str(n.style) == "oruun" and str(n.look.get("job", "")) == "guard"):
		return Folk.doing(who, "guard", room.t)
	if str(n.state) == "act":
		if not n.q.is_empty():
			return Folk.doing(who, "talk" if int(n.qi) == 0 else "queue", room.t)
		if not n.spot.is_empty():
			return Folk.doing(who, "eat" if n.spot.has("food") else str(n.spot.get("play", n.spot.kind)), room.t)
	return Folk.doing(who, "idle", room.t)

## Where they look: at you for a moment as you come by, else about them.
func _gaze(n: Dictionary, mv: bool) -> float:
	if n.has("hail"):
		return Folk.toward(n.p, float(n.face), room.player.p)
	var g0 := Folk.glance(n.folk, room.t) * (0.5 if mv else 1.0)
	if n.get("ring") != null and str(n.state) == "talk" and not n.has("heed"):      # heed: saying something about you
		return Circle.turn(n, room.t)
	var d := (room.player.p as Vector2).distance_to(n.p)
	if d > 52.0 or Folk.dice(n.folk, 2) > 0.7:
		return g0
	return lerpf(g0, Folk.toward(n.p, float(n.face), room.player.p), clampf((52.0 - d) / 16.0, 0.0, 1.0))
