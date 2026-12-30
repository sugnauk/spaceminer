extends "res://src/onfoot/foe_life.gd"
## Life in a cave hideout (bounty, hostage rescue, robbing a crew) and in a bunker (raid,
## strike): what its crew are at when you walk in, the people they make work for
## them, a dog, a siren in the caves and the lights everywhere. The generic half
## is onfoot/foe_life.gd; a walled base has planets/base_life.gd, a deserted
## station and a company's floors build on this one (stations/site_shift.gd).
##
##   watch     "late" (half of them asleep), "supper" (round the fire) or "idle"
##             (cards, talk, repairs). The seed picks one
##   nooks     put on open floor in the rooms that suit them, never in a
##             doorway or on the job's own spot; each keeps a lamp of its own
##   workers   they dig in the caves and mend the walls of a bunker. Talk
##             to one: the first cuts the siren (a bunker's relay), the second the
##             lights, then they tell you where the ambushes lie and leave
##   siren     caves only: whoever notices you runs for it, and it wakes them all.
##             A bunker has its comms relay for that (site_bunker.gd)
##   lights    out, the place is dark (site_dark.gd: they see you only up close)
##             until one of them has walked over to the breaker
##   captives  call to you when you come near
##
## Hooks in derelict.gd: make() in setup(), step(), lamp() and out() in the
## light map, near(), use(), hud(), draw_place(), fx().

const Folk := preload("res://src/onfoot/folk.gd")
const Blasts := preload("res://src/art/blasts.gd")
const InteriorLight := preload("res://src/art/interior_light.gd")
const SiteBunker := preload("res://src/stations/site_bunker.gd")
const Duel := preload("res://src/onfoot/duel.gd")
const T := 24.0
const THEMES := ["cave", "bunker"]
const CUT_T := 2.4
const ON_FEET := 0.25            # the share of them who stay on guard
const HURRY := 5                 # most who come for you when the siren goes
const ROAM := 620.0
const DOOR_R := 330.0            # clear of them round the airlock
const EXTRA := 3                 # off duty, over and above the garrison
const RED := Color(1.0, 0.18, 0.12)
const FIRE := Color(1.0, 0.56, 0.24)

## What a place has, the wanted room kinds first, and how much floor it takes.
const PLACES := {
	"cave": {"fire": ["command", "mess", "barracks"], "cards": ["mess", "store", "command"], "cots": ["barracks", "store", "mess"], "breaker": ["mine", "store"],
		"siren": ["command", "mess", "barracks"], "talk": ["mine", "store"], "kennel": ["store", "mess", "barracks"], "mend": ["mine", "store"]},
	"bunker": {"cots": ["barracks"], "cards": ["store", "barracks", "armory"], "fire": ["barracks", "store", "relay"], "breaker": ["relay", "store"],
		"mend": ["armory", "store"], "talk": ["relay", "store", "barracks"], "kennel": ["store", "armory"]}}
const HALF := {"fire": Vector2(50, 44), "cards": Vector2(34, 32), "cots": Vector2(52, 30), "talk": Vector2(24, 14), "mend": Vector2(40, 24), "kennel": Vector2(32, 22), "siren": Vector2(14, 14), "breaker": Vector2(14, 16)}
const TIGHT := {"cots": Vector2(26, 30), "fire": Vector2(46, 25)}      # where the whole of it won't go: two cots, a log on either side
const LEAST := {"cards": 2, "talk": 2, "fire": 2, "cots": 2, "mend": 1}
const PLAN := {"late": [["cots", 3], ["fire", 2], ["cards", 2]], "supper": [["fire", 4], ["cards", 2], ["mend", 1], ["talk", 2]], "idle": [["cards", 4], ["talk", 2], ["fire", 2], ["mend", 1], ["cots", 1]]}
const TELLS := {"late": "Quiet in there: most of them are asleep", "supper": "You can smell soup: they are sitting down to eat", "idle": "Voices and laughter further in: nobody is expecting you"}
const CALLS := ["Over here! Quietly!", "Don't leave without us!", "They went that way. Hurry!"]

var theme := "cave"
var watch := "idle"
var fire := Vector2.INF
var lamps: Array = []            # their own, by each nook
var used := {}                   # room -> how many nooks
var cutting := {}
var spare: Array = []            # the off-duty ones, over and above the garrison
var shown := false               # you know where they wait
var told := false
var called := {}

static func make(s):
	var m: Dictionary = s.mission
	if s.has_method("make_life"):    # the big places in space have their own (deep_life.gd)
		return s.make_life()
	if str(s.get_script().resource_path) != "res://src/stations/derelict.gd" or s.enemies.is_empty() and str(m.get("type", "")) != "defend" or s.ship_mode or s.plan.is_empty() or m.has("deck") or m.has("warbase") or m.has("tutorial") or m.has("item"):
		return null
	if str(m.get("type", "")) == "defend":
		return load("res://src/stations/site_miners.gd").new(s, int(m.get("seed", 7)) ^ 0x51fd) if s.site_theme() == "outpost" else null
	if s.site_theme() in ["derelict", "facility"]:
		return load("res://src/stations/site_shift.gd").new(s, int(m.get("seed", 7)) ^ 0x51f7) if str(m.get("type", "")) in ["clear", "rescue", "escort", "core", "vault", "assassin", "rob"] + (["bounty"] if m.has("home") else []) and str(m.foe) in CREWS else null
	if s.art() != null or not s.site_theme() in THEMES or not str(m.get("type", "")) in ["bounty", "hostage", "raid", "strike", "rob"] or not str(m.foe) in CREWS:
		return null
	return load("res://src/stations/site_life.gd").new(s, int(m.get("seed", 7)) ^ 0x51fe)

func _init(scene, seed_: int):
	super(scene, seed_)
	_begin()

func _begin():
	theme = s.site_theme()
	watch = str(s.mission.get("watch", ["late", "supper", "idle"][rng.randi() % 3]))
	roam = ROAM
	var rows := _lift_rows()
	_workers()
	var first_: Array = plan_().map(func(q): return q[0])      # what this hour needs most
	var all := places()
	for k in first_.filter(func(q): return all.has(q)) + all.keys().filter(func(q): return not q in first_):
		_place(k, all[k])
	_lay_rows(rows)
	s.build_nav()
	if s.fauna != null and s.fauna.get("beasts") is Array:
		for b in s.fauna.beasts:         # nor is one shut in behind a table
			if s.blocked(b.p, 6.0):
				b.p = s.clear_spot(b.p)
	_people()

# ------------------------------------------------------------------- places

## The low cover along the ways (site_furnish.gd rows()) gives way to people:
## taken up while they choose their places, then put back where it is in
## nobody's way.
func _lift_rows() -> Array:
	var up: Array = s.rows.filter(func(q): return q[1] in s.props and q[0] in s.covers)
	for q in up:
		s.props.erase(q[1])
		s.covers.erase(q[0])
	return up

func _lay_rows(up: Array):
	var keep: Array = nooks.map(func(n): return Rect2(n.p - n.half, n.half * 2.0).grow(26.0))
	for n in nooks:
		keep.append_array(n.seats.map(func(q): return Rect2(q.p, Vector2.ZERO).grow(20.0)))
	keep.append_array((workers + self.get("posts") if self.get("posts") != null else workers).map(func(a): return Rect2(a.p, Vector2.ZERO).grow(20.0)))
	s.rows = up.filter(func(q): return not (keep + s.solids + s.covers).any(func(r): return (r as Rect2).intersects(q[0])))
	for q in s.rows:
		s.props.append(q[1])
		s.covers.append(q[0])

func places() -> Dictionary:
	return PLACES[theme]

func plan_() -> Array:
	return PLAN[watch]

func open_room(i: int) -> bool:
	if i == s.start_room or i == s.goal_room and (Duel.arena(s.mission) != Vector2i.ZERO or theme == "bunker"):
		return false
	return not lair(i)

## Animals have moved in there (site_beasts.gd), and nobody else would.
func lair(i: int) -> bool:
	return s.fauna != null and s.fauna.get("den") is Dictionary and int(s.fauna.den.get("room", -1)) == i

## The rooms, best first: of a wanted kind, then those with least in them.
func _rooms_for(kinds: Array) -> Array:
	var l: Array = range(s.rooms.size()).filter(open_room)
	var score := {}
	for i in l:
		var k := kinds.find(s.site_kind(i))
		score[i] = (k if k >= 0 else 5) + int(used.get(i, 0)) * 4 + rng.randf() * 0.5
	l.sort_custom(func(a, b): return float(score[a]) < float(score[b]))
	return l

## Room for something this big in room i, off the ways in and out and off the
## job's own spots. Crates and barricades there are pushed aside; as few of them
## as can be, and nothing that matters.
func _spot(i: int, half: Vector2) -> Vector2:
	var rr := _rect(i)
	var keep := _keep(i)
	var loose_ := _movable()
	var best := Vector2.INF
	var least := 5
	for k in range(120):
		var p: Vector2 = rr.position + Vector2(rng.randf(), rng.randf()) * rr.size
		var n := _in_the_way(p, half, keep, loose_)
		if n >= 0 and n < least:
			least = n
			best = p
			if n == 0:
				break
	if best != Vector2.INF:
		_push(best, half, loose_)
	return best

func _rect(i: int) -> Rect2:
	var r: Rect2i = s.rooms[i]
	return Rect2(Vector2(r.position) * T, Vector2(r.size) * T).grow(T * 2.0)

func _push(p: Vector2, half: Vector2, loose_: Array):
	var box := Rect2(p - half, half * 2.0).grow(8.0)
	for q in loose_:
		if box.intersects(q[0]):
			s.props.erase(q[1])
			s.solids.erase(q[0])
			s.covers.erase(q[0])
	s.props = s.props.filter(func(pr): return not (str(pr[0]).begins_with("vx_int_clut_") and box.has_point(pr[1])))

func _keep(i: int) -> Array:
	var rr := _rect(i)
	var keep: Array = []
	for dc in s.plan.get("doors", []):
		var q: Vector2 = (Vector2(dc) + Vector2(0.5, 0.5)) * T
		if rr.has_point(q):
			keep.append(Rect2(q - Vector2(40, 40), Vector2(80, 80)))
	for q in [s.objective.get("p", Vector2.INF), s.pod_p, (s.twist.get("sos", {}) as Dictionary).get("p", Vector2.INF)] + s.hostages.map(func(h): return h.p) + s.objective.get("charges", []).map(func(c): return c.p) + s.crates.map(func(c): return c.p) + s.cargo.map(func(c): return c.p):
		if q != Vector2.INF:
			keep.append(Rect2(q - Vector2(24, 20), Vector2(48, 44)))
	if (s.plan.get("spots", {}) as Dictionary).has(i):      # where somebody is to stand in it (site_art.gd)
		keep.append(Rect2(s.room_centre(i), Vector2.ZERO).grow(7.0))
	for pk in s.dark.get("pockets", []):
		keep.append(Rect2((pk.end as Vector2) - Vector2(T, T) * 1.5, Vector2(T, T) * 3.0))
	if s.fauna != null and s.fauna.get("den") is Dictionary and not s.fauna.den.is_empty():
		keep.append(Rect2((s.fauna.den.p as Vector2) - Vector2(110, 110), Vector2(220, 220)))
	return keep

## Furniture that can go: [its box, its prop].
func _movable() -> Array:
	var by := {}
	for pr in s.props:
		if pr.size() < 8 and (str(pr[0]).begins_with("vx_int_") or str(pr[0]) == "vx_pr_ore_cart"):
			by[Vector2i((pr[1] as Vector2).round())] = pr
	var l: Array = []
	for r: Rect2 in s.solids + s.covers:
		var k := Vector2i(r.get_center().round())
		if by.has(k):
			l.append([r, by[k]])
	return l

## How many of those stand there; -1 where it can't go at all.
func _in_the_way(p: Vector2, half: Vector2, keep: Array, loose_: Array) -> int:
	for y in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for x in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			if not s.floor_at(p + Vector2(x, y) * (half + Vector2(10, 10))):
				return -1
	var box := Rect2(p - half, half * 2.0).grow(8.0)
	if s.rides.crosses(box) or keep.any(func(r): return (r as Rect2).intersects(box)) or nooks.any(func(n): return box.grow(8.0).intersects(Rect2(n.p - n.half, n.half * 2.0))):
		return -1
	var n: int = loose_.filter(func(q): return box.intersects(q[0])).size()
	return n if (s.solids + s.covers).filter(func(r): return box.intersects(r)).size() <= n else -1

func _put(model: String, p: Vector2, face := 0.0, solid := Vector2.ZERO, order := 0.0):
	s.props.append([model, p, face, 0, 0.0, p.y + order, 1.0, 70.0])
	if solid != Vector2.ZERO:
		s.covers.append(Rect2(p - solid * 0.5, solid))

func _place(k: String, kinds: Array):
	for half: Vector2 in [HALF[k]] + ([TIGHT[k]] if TIGHT.has(k) else []):
		for i in _rooms_for(kinds):
			var p := _spot(i, half)
			if p == Vector2.INF:
				continue
			used[i] = int(used.get(i, 0)) + 1
			var n := _build(k, p, half == TIGHT.get(k))
			n.half = half
			n.room = i
			return

func _build(k: String, p: Vector2, small := false) -> Dictionary:
	var seats: Array = []
	match k:
		"fire":
			fire = p
			seats = [[Vector2(-33, 2), 0.0, "eat"], [Vector2(33, 2), PI, "eat"], [Vector2(-12, -30), PI * 0.5, "warm"], [Vector2(13, -30), PI * 0.5, "eat"]].slice(0, 2 if small else 4)
			_put("vx_cl_fire", p, 0.0, Vector2(22, 18))
			for q in [[Vector2(-33, 2), 0.0], [Vector2(33, 2), 0.0], [Vector2(0, -31), PI * 0.5]].slice(0, 2 if small else 3):
				_put("vx_cl_log", p + (q[0] as Vector2), q[1], Vector2.ZERO, -3.0)
			lamps.append(p)
		"cards":
			seats = [[Vector2(-20, 0), 0.0, "cards"], [Vector2(20, 0), PI, "cards"], [Vector2(0, -19), PI * 0.5, "cards"], [Vector2(0, 19), -PI * 0.5, "cards"]]
			_put("vx_pt_table", p, 0.0, Vector2(18, 16))
			for q in seats:
				_put("vx_pt_stool", p + (q[0] as Vector2), 0.0, Vector2.ZERO, -0.3)
			lamps.append(p + Vector2(0, 4))
		"cots":
			seats = [[Vector2(-27, -13), 0.0, "sleep", 4.6], [Vector2(-25, 15), 0.0, "sleep", 4.6], [Vector2(27, 1), 0.0, "sleep", 4.6]] if not small else [[Vector2(-2, -13), 0.0, "sleep", 4.6], [Vector2(2, 13), 0.0, "sleep", 4.6]]
			for q in seats:
				_put("vx_cl_cot", p + (q[0] as Vector2), 0.0, Vector2.ZERO, -2.0)
			lamps.append(p + Vector2(0, 34))
		"talk":
			seats = [[Vector2(-13, 0), 0.0, "talk"], [Vector2(13, 0), PI, "talk"]]
			lamps.append(p + Vector2(0, -10))
		"mend":
			seats = [[Vector2(-26, 4), 0.0, "work"]]
			_put("vx_pr_ore_cart" if theme == "cave" else "vx_fo_cart", p + Vector2(8, 0), 0.0, Vector2(30, 18))
			_put("vx_pt_tools", p + Vector2(-28, 18))
			lamps.append(p + Vector2(-20, 0))
		"kennel":
			_put("vx_cl_kennel", p, 0.0, Vector2(28, 24))
			_put("vx_cl_bowl", p + Vector2(25, 13))
		"siren":
			siren = {"p": p, "cut": false, "wail": 0.0, "runner": null, "crank": 0.0}
			s.solids.append(Rect2(p - Vector2(6, 5), Vector2(12, 10)))
		"breaker":
			breaker = {"p": p, "off": false, "fixer": null, "fix": 0.0}
			s.solids.append(Rect2(p - Vector2(5, 9), Vector2(10, 18)))
	var n := nook(k, p, seats)
	if k == "talk":
		for i in range(2):
			n.seats[i].nr = i
	s.lamps.append_array(lamps.filter(func(l): return not l in s.lamps))
	return n

# ------------------------------------------------------------------- people

func _able(e: Dictionary) -> bool:
	for k in ["cast", "outfit", "named", "asleep", "lair", "vip", "rival", "pact"]:
		if e.has(k) and str(e[k]) != "" and str(e[k]) != "false":
			return false
	return not e.dead and str(e.state) == "patrol" and fits(e)

func _people():
	for i in range(EXTRA):      # off duty
		s.spawn_enemy(s.room_centre(0), 0, "").merge({"brood": "", "bot": "", "wr": "", "co": ""}, true)
	spare = s.enemies.slice(-EXTRA)
	var guards: Array = s.enemies.filter(_able)
	if theme == "bunker":            # the command bunker is shut, with them inside
		guards = guards.filter(func(e): return int(e.room) != s.goal_room)
	var most := spare.size() + int((guards.size() - spare.size()) * (1.0 - ON_FEET))
	var by: Array = []               # enough at each place to make sense, then the rest
	var more: Array = []
	for q in plan_():
		var free := free_seats(str(q[0]))
		var least := int(q[1]) if by.is_empty() else mini(int(LEAST.get(str(q[0]), 1)), int(q[1]))      # what this hour is for fills up first
		by.append(free.slice(0, least))
		more.append_array(free.slice(least, int(q[1])) if free.size() > least else [])
	for l in by:
		if by.find(l) == 0:
			l = l.slice(0, most)
		if l.is_empty() or most < l.size():
			continue
		for seat in l:
			_seat(seat, guards)
		most -= l.size()
	for seat in more:
		if most > 0 and nooks.any(func(n): return seat in n.seats and n.seats.any(func(o): return o.who != null)):
			_seat(seat, guards)
			most -= 1
	for e in spare:                  # nothing for them to do, or not the sort who would
		if not e.has("life"):
			e.dead = true
	s.enemies = s.enemies.filter(func(e): return not (e in spare and e.dead))
	guards = guards.filter(func(e): return not e.dead)
	# nobody on guard stands where they'd see you step in: time to look about
	var back: Array = range(s.rooms.size()).filter(func(i): return open_room(i) and s.room_centre(i).distance_to(s.exit_p) > DOOR_R + 160.0)
	for e in s.enemies:
		if str(e.state) == "patrol" and str(e.role) != "turret" and not e.boss and not e.has("life") and not back.is_empty() and int(e.room) != s.goal_room and s.room_centre(int(e.room)).distance_to(s.exit_p) < DOOR_R + 160.0:
			e.room = back[rng.randi() % back.size()]
			e.p = s.clear_spot(s.room_centre(int(e.room)) + Vector2.from_angle(rng.randf() * TAU) * T * 2.0)
			e.to = e.p
	var kn: Array = nooks.filter(func(n): return str(n.k) == "kennel")
	var of: Array = guards.filter(func(e): return not e.has("life"))
	if kn.is_empty() or s.tier_n() < 2 and rng.randf() < 0.5:
		return
	var rest: Vector2 = kn[0].p + Vector2(34, 2)
	if not of.is_empty() and rng.randf() < 0.6:
		of.sort_custom(func(a, b): return a.p.distance_to(rest) < b.p.distance_to(rest))
		hound(of[0].p + Vector2(18, 8), of[0])
	else:
		hound(rest, null, rest)

## The nearest of them comes and sits there.
func _seat(seat: Dictionary, guards: Array):
	var l: Array = guards.filter(func(e): return not e.has("life"))
	if l.is_empty():
		return
	l.sort_custom(func(a, b): return a.p.distance_to(seat.p) < b.p.distance_to(seat.p))
	var e: Dictionary = l[0]
	for o in spare:
		if not o.has("life") and o in l:
			e = o
			break
	settle(e, seat)
	for n in nooks:
		if seat in n.seats:
			e.room = int(n.room)

# ------------------------------------------------------------------ workers

func _workers():
	var kinds: Array = ["mine", "store"] if theme == "cave" else ["store", "armory"]
	var want := 3 if theme == "cave" else 2
	for wide in [2, 1]:              # a face for two of them, or for one
		for i in _rooms_for(kinds + ["barracks", "mess", "relay"]):
			if want > 0 and not nooks.any(func(n): return str(n.k) == "digging" and int(n.room) == i):
				want -= _dig(i, mini(wide, want))

func _dig(i: int, n_: int) -> int:
	var half := Vector2(34 if n_ == 2 else 21, 17)
	return _dig_at(i, _face_of(i, half), half, n_)

func _dig_at(i: int, face: Vector2, half: Vector2, n_: int) -> int:
	if face == Vector2.INF:
		return 0
	used[i] = int(used.get(i, 0)) + 1
	nooks.append({"k": "digging", "p": face + Vector2(0, 28), "half": half, "room": i, "seats": []})
	_put("vx_pr_ore_cart" if theme == "cave" else "vx_int_clut_sacks", face + Vector2(half.x - 6.0, 14), 0.0, Vector2(24, 14))
	lamps.append(face + Vector2(0, 26))
	s.lamps.append(face + Vector2(0, 26))
	for k in range(n_):
		var n := workers.size()
		var at: Vector2 = face + Vector2(half.x - 32.0 - 26.0 * k, 26.0 + 6.0 * k)
		workers.append({"p": at, "face": -PI * 0.5, "walk": 0.0, "moving": false, "arms": "", "folk": Folk.make(["overalls", "dockhand", "flannel"][n % 3], int(s.mission.get("seed", 7)) % 7919 + n * 53),
			"at": at, "rock": Vector2(at.x, face.y), "temper": TEMPER[(n + int(s.mission.get("seed", 7))) % TEMPER.size()], "mood": "", "t": rng.randf() * 4.0})
	return n_

## A stretch of back wall to dig at.
func _face_of(i: int, half: Vector2) -> Vector2:
	var r: Rect2i = s.rooms[i]
	var keep := _keep(i)
	var loose_ := _movable()
	var xs: Array = range(r.position.x + 1, r.end.x - 1)
	for k in range(xs.size()):
		var x: int = xs.pop_at(rng.randi() % xs.size())
		var y := r.position.y + 1
		while s.tiles.has(Vector2i(x, y - 1)) and y > r.position.y - 6:
			y -= 1
		var p := Vector2(x + 0.5, y) * T
		if range(-1, 2).all(func(d): return not s.tiles.has(Vector2i(x + d, y - 1))) and _in_the_way(p + Vector2(0, 28), half, keep, loose_) >= 0:
			_push(p + Vector2(0, 28), half, loose_)
			return p
	return Vector2.INF

func go(a: Dictionary, to: Vector2, sp: float, dt: float) -> bool:
	s.walk_path(a, to, sp, dt)
	return (a.p as Vector2).distance_to(to) < 16.0

func _toil(a: Dictionary, dt: float):
	a.t = float(a.t) + dt
	if (a.p as Vector2).distance_to(a.at) > 10.0:
		a.arms = ""
		s.walk_path(a, a.at, 44.0, dt)
		return
	face_to(a, a.rock, dt)
	if theme == "bunker":            # nothing to dig there: they mend the wall
		a.arms = "hammer%d" % (int(float(a.t) * 2.2) % 2) if fmod(float(a.t), 11.0) < 8.0 else "fold"
		return
	a.arms = "dig%d" % (int(float(a.t) * 1.5) % 2) if fmod(float(a.t), 17.0) < 13.0 else "rub%d" % (int(float(a.t) * 2.0) % 2)

func _flee(a: Dictionary, dt: float):
	a.kneel = false
	a.arms = ""
	if go(a, s.exit_p, 104.0, dt):
		a.gone = true
		lost += 1

func can_cut() -> bool:
	return not siren.is_empty() and not bool(siren.cut) or not s.bunker.is_empty() and not bool(s.bunker.cut) and not (s.bunker.relay as Dictionary).is_empty()

func can_douse() -> bool:
	return not breaker.is_empty() and not bool(breaker.off)

func ask(a: Dictionary):
	a.kneel = false
	a.arms = ""
	a.t = 0.0
	asked += 1
	if can_cut() and not workers.any(func(o): return str(o.mood) == "siren"):
		a.mood = "siren"
		if theme == "cave":
			_says("You're not with them? They have a siren that wakes the whole rock. I wired it. Give me a minute.")
		else:
			_says("You're not with them? I strung their relay wire. I can cut it, and nobody comes to help them.")
	elif can_douse() and not workers.any(func(o): return str(o.mood) == "lights"):
		a.mood = "lights"
		_says("I can put the lights out. They'll send someone to look, so be quick.")
	else:
		a.mood = "run"
		_says("We'll wait by the lock. Thank you. Don't let them follow us.")
	if not shown and not (s.dark.get("ambush", []) as Array).is_empty():
		shown = true
		g.notify("They wait in the side tunnels: the worker has marked them for you", TEAL)

func _says(line: String):
	g.comms.say("A worker", str(s.mission.get("site", "Inside")), line, TEAL, false, true)

func _help(a: Dictionary, dt: float):
	var lights: bool = str(a.mood) == "lights"
	var to: Vector2 = breaker.p + Vector2(16, 0) if lights else siren.p + Vector2(0, 16) if not siren.is_empty() else SiteBunker._front(s.bunker.relay.p)
	var it: Vector2 = to + (Vector2(-16, 0) if lights else Vector2(0, -16))
	if (a.p as Vector2).distance_to(to) > 16.0 and (a.p as Vector2).distance_to(it) > 24.0:      # any side of it will do
		s.walk_path(a, to, 74.0, dt)
		a.t = 0.0
		return
	face_to(a, it, dt)
	a.t = float(a.t) + dt
	a.arms = "reach%d" % (int(float(a.t) * 2.4) % 2)
	if float(a.t) < 2.4:
		return
	a.mood = "run"
	if lights:
		douse(true)
	elif not siren.is_empty():
		if not bool(siren.cut):
			_cut()
	else:
		SiteBunker.cut(s, "cut")

# ---------------------------------------------------------------- each frame

func tell() -> String:
	return str(TELLS[watch])

func fighting() -> bool:
	return s.alarm or s.enemies.any(func(e): return not e.dead and str(e.state) == "fight" and str(e.role) != "turret" and not e.get("surrendered", false))

func step(dt: float):
	super(dt)
	if dt <= 0.0 or s.dead:
		return
	var war := fighting()
	if war:
		on = false
	elif not told and s.t > 4.5:
		told = true
		g.notify(tell(), TEAL)
	_siren(war, dt)
	_breaker(dt)
	for a in workers:
		_worker(a, war, dt)
	if not cutting.is_empty():
		cutting.t = float(cutting.t) + dt
		if bool(siren.cut) or s.player.p.distance_to(siren.p) > 50.0:
			cutting = {}
		elif float(cutting.t) >= CUT_T:
			cutting = {}
			_cut()
	for h in s.hostages:
		if not h.following and not called.has(h.name) and s.player.p.distance_to(h.p) < 150.0 and s.los(s.player.p, h.p):
			called[h.name] = true
			g.notify("%s: \"%s\"" % [str(h.name), CALLS[called.size() % CALLS.size()]], TEAL)

func wail():
	siren.wail = WAIL
	siren.done = true
	beep = 0.0
	on = false
	g.notify("The siren! The whole hideout is awake", Color("#ff6b4a"))
	var most := HURRY
	var up: Array = s.enemies.filter(func(e): return not e.dead and str(e.state) == "patrol" and str(e.role) != "turret")
	up.sort_custom(func(a, b): return a.p.distance_to(s.player.p) < b.p.distance_to(s.player.p))
	for e in up:
		if most > 0 and not e.boss:
			most -= 1
			e.state = "fight"
			e.hunt = true
		elif e.has("life"):
			leave(e)

func douse(off: bool):
	if breaker.is_empty() or bool(breaker.off) == off:
		return
	breaker.off = off
	breaker.fix = 0.0
	s.relight()
	g.audio.play("clamp", Vector2.ZERO, -3.0)
	g.notify("The lights are out: with your suit light off they only see you up close" if off else "They have the lights back on", GOOD if off else Color("#ffd27a"))

func out() -> bool:
	return not breaker.is_empty() and bool(breaker.off)

## What the lamp at p gives: ours stay lit where the rest of a cave is dark.
func lamp(lc: Array, p: Vector2) -> Array:
	if p == fire:
		return [Color(1.0, 0.6, 0.28), 1.25, 5.0]
	if out():
		return []
	return [InteriorLight.LANTERN, 0.95, 3.4] if p in lamps else lc

# --------------------------------------------------------- near, use, words

func near() -> bool:
	var me: Vector2 = s.player.p
	var k: String = g.controls.prompt("interact")
	if not siren.is_empty() and not bool(siren.cut) and me.distance_to(siren.p) < 32.0:
		s.near = {"kind": "life", "do": "siren"}
		s.prompt = k + " Cut the siren's wire" if cutting.is_empty() else "Cutting the wire... %d%%: stay by it" % int(100.0 * float(cutting.t) / CUT_T)
		return true
	if can_douse() and me.distance_to(breaker.p) < 32.0:
		s.near = {"kind": "life", "do": "lights"}
		s.prompt = k + " Pull the breaker: every lamp in here"
		return true
	for a in workers:
		if not a.has("gone") and str(a.mood) in ["", "hide", "beg"] and me.distance_to(a.p) < 34.0:
			s.near = {"kind": "life", "do": "worker", "ref": a}
			s.prompt = k + " Speak to the worker"
			return true
	return false

func use(nr: Dictionary):
	match str(nr.get("do", "")):
		"siren":
			if cutting.is_empty():
				cutting = {"t": 0.0}
				g.audio.play("tick", Vector2.ZERO, -4.0)
		"lights":
			douse(true)
		"worker":
			ask(nr.ref)

func hud() -> Array:
	var l: Array = []
	if wailing():
		l.append(["The siren is sounding: %d s, or cut it" % ceili(float(siren.wail)), Color("#ff6b4a")])
	elif not siren.is_empty() and siren.runner != null:
		l.append(["One of them is running for the siren", Color("#ffb347")])
	if out():
		l.append(["Their lights are out" + (", someone is coming to see" if breaker.fixer != null else ""), GOOD])
	return l

# ------------------------------------------------------------------ drawing

func fx():
	if wailing() and s.visible_at(siren.p, 130.0):
		var k := 0.5 + 0.5 * sin(s.t * 5.0)
		for i in range(14):
			s.fx_node.draw_circle(siren.p, 10.0 + 8.0 * i, Color(RED, 0.017 * k))
	if shown:
		for a in s.dark.get("ambush", []):
			if not bool(a.sprung) and s.visible_at(a.pk.mouth, 40.0):
				s.fx_node.draw_arc(a.pk.mouth, 20.0 + 3.0 * sin(s.t * 3.0), 0.0, TAU, 32, Color(1.0, 0.7, 0.3, 0.7), 2.0)

func draw_place(v):
	var t: float = s.t
	if fire != Vector2.INF and s.visible_at(fire, 160.0):
		Blasts.flame(v, fire, t, 0.34, 0.0, s.ground_lift(fire) + 2.0, fire.y + 0.3)
		v.add_light(fire + Vector2(0, 6), 22.0, 130.0, FIRE, 1.3 + 0.18 * sin(t * 11.0) + 0.1 * sin(t * 23.0))
	if not siren.is_empty() and s.visible_at(siren.p, 60.0):
		v.put("vx_cl_siren", siren.p, 0.4, 1.0, Color(0, 0, 0, 1), s.ground_lift(siren.p), siren.p.y)
		if wailing():
			v.add_light(siren.p, 52.0, 190.0, RED, 1.9 * maxf(0.0, sin(t * 5.0)))
	if not breaker.is_empty() and s.visible_at(breaker.p, 40.0):
		v.put("vx_cl_breaker" + ("_off" if out() else ""), breaker.p, 0.0, 1.0, Color(0, 0, 0, 1), s.ground_lift(breaker.p), breaker.p.y)
	var n := 0
	for l in lamps:                  # enough live light to tell who is sitting there
		if l != fire and not out() and n < 3 and s.visible_at(l, 80.0):
			n += 1
			v.add_light(l, 40.0, 110.0, Color(1.0, 0.78, 0.52), 0.42)
	for a in workers:
		if not a.has("gone") and s.visible_at(a.p, 40.0):
			_draw_worker(v, a)
	draw_loose(v)

func _draw_worker(v, a: Dictionary):
	var z: float = s.ground_lift(a.p)
	if a.get("kneel", false):
		Folk.draw(v, a.folk, a.p, float(a.face), z, a.p.y + 0.1, 0.0, false, "up" if v.has_sprite("vx_folk_%s_a_up" % str(a.folk.job)) else "bound", "kneel", 0.0, 0.0, 1.0)
		return
	var arms := str(a.arms)
	if arms == "" and not a.moving:
		arms = Folk.doing(a.folk, "idle", s.t)
	Folk.draw(v, a.folk, a.p, float(a.face), z, a.p.y + 0.1, float(a.walk), bool(a.moving), arms)
