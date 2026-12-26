extends RefCounted
## Robbing a place on foot. Static helpers over the site scene `s`
## (derelict.gd), like site_power.gd:
##
##   lay(s)         gen_cargo(): m.stash {hold id: units} stacked in and round
##                  the goal room, a second trip finds what is left of it
##   took(s)        you have the prize in hand: from now on being seen is a crime
##   step(s)        the crime itself, once a job: the alarm is up or somebody who
##                  can still talk is fighting you while you hold it. Take it with
##                  nobody the wiser and there is no alarm and no wanted level
##   done(s)        a "rob" job is done with SHARE of the stash aboard, or as much
##                  as your hold takes
##   split(s, cg)   a stack bigger than your room for it: your robots take a part
##   text(s), bot(s, p)

const SHARE := 0.4
const STACKS := 16              # the most a stash is laid out in
const STACK_MIN := 6
const T := 24.0

static func applies(s) -> bool:
	return s.mission.get("stash") is Dictionary and not s.ship_mode

static func left(s) -> int:
	var n := 0
	for k in s.mission.get("stash", {}):
		n += int(s.mission.stash[k])
	return n

static func lay(s):
	if not applies(s):
		return
	var m: Dictionary = s.mission
	if not m.has("stash_n"):
		m.stash_n = left(s)
	var total := left(s)
	if total <= 0:
		return
	var per := maxi(STACK_MIN, ceili(float(total) / float(STACKS - m.stash.size() + 1)))
	var spots := _spots(s)
	var cu := int(s.g.ship.CELL_UNITS)
	var keys: Array = m.stash.keys()
	keys.sort()
	var i := 0
	for k in keys:
		var n := int(m.stash[k])
		while n > 0 and i < spots.size():
			# the last free spot takes all there is
			var units := n if i == spots.size() - 1 else mini(per, n)
			n -= units
			var p: Vector2 = spots[i]
			i += 1
			s.cargo.append({"i": -1, "p": p, "k": "cargo:" + str(k), "n": units, "size": "1x1" if units <= cu else ("1x2" if units <= cu * 2 else "2x2"), "tagged": false, "gone": false, "stash": str(k)})
			s.covers.append(Rect2(p - Vector2(9, 7), Vector2(18, 14)))

## Two tiles apart so you can walk between them: the goal room first, then the
## rooms nearest to it.
static func _spots(s) -> Array:
	var gp: Vector2 = s.room_centre(s.goal_room)
	var order: Array = range(s.rooms.size()).filter(func(i): return i != s.start_room)
	order.sort_custom(func(a, b): return s.room_centre(a).distance_squared_to(gp) < s.room_centre(b).distance_squared_to(gp))
	var out: Array = []
	for ri in order:
		var r: Rect2i = s.rooms[ri]
		var here: Array = []
		for y in range(r.position.y + 1, r.end.y - 1, 2):
			for x in range(r.position.x + 1, r.end.x - 1, 2):
				# set down by hand, not in a grid
				var p := Vector2((x + 0.5) * T, (y + 0.55) * T) + Vector2(float(hash([x, y, 1]) % 15) - 7.0, float(hash([x, y, 2]) % 13) - 6.0)
				if s.floor_at(p) and not s.blocked(p, 11.0) and p.distance_to(s.exit_p) > T * 3.0 and not s.cargo.any(func(c): return (c.p as Vector2).distance_to(p) < T * 1.5):
					here.append(p)
		var c: Vector2 = s.room_centre(ri)
		# they pile up from one side of the room
		c += Vector2.from_angle(float(int(s.mission.seed) % 8) * PI / 4.0) * T * 3.0
		here.sort_custom(func(a, b): return (a as Vector2).distance_squared_to(c) < (b as Vector2).distance_squared_to(c))
		out.append_array(here)
		if out.size() >= STACKS:
			break
	return out.slice(0, STACKS)

# ------------------------------------------------------------- being seen

static func seen(s) -> bool:
	if s.has_method("caught"):       # store_deck.gd: only the alarm tells on you
		return s.caught()
	return s.alarm or s.enemies.any(func(e): return not e.dead and str(e.state) == "fight" and not e.get("surrendered", false))

static func took(s):
	var m: Dictionary = s.mission
	if not bool(m.get("illegal", false)):
		return
	m.took = true
	step(s)

static func step(s):
	var m: Dictionary = s.mission
	if not bool(m.get("took", false)) or bool(m.get("logged", false)) or not seen(s):
		return
	m.logged = true
	s.g.ground.crime(m)
	if not s.alarm and str(s.objective.kind) in ["core", "vault", "rob"]:
		s.raise_alarm()

# ------------------------------------------------------------ the job

static func got(s) -> int:
	return maxi(0, int(s.mission.get("stash_n", 0)) - left(s))

static func need(s) -> int:
	return ceili(float(s.mission.get("stash_n", 0)) * SHARE)

static func done(s) -> bool:
	if left(s) <= 0 or got(s) >= need(s):
		return true
	return got(s) > 0 and s.hauling() == 0 and _next(s, s.player.p).is_empty()

static func _next(s, p: Vector2) -> Dictionary:
	var best := {}
	for c in s.cargo:
		if c.has("stash") and not c.gone and not c.tagged and s.tag_room(c) > 0 and (best.is_empty() or p.distance_to(c.p) < p.distance_to(best.p)):
			best = c
	return best

## Room for only part of a stack: the rest stays where it is.
static func split(s, cg: Dictionary):
	var room: int = s.tag_room(cg)
	if not cg.has("stash") or room <= 0 or room >= int(cg.n):
		return
	var rest := cg.duplicate()
	rest.n = int(cg.n) - room
	cg.n = room
	s.cargo.append(rest)

## A robot put n of a stack in your hold.
static func stowed(s, cg: Dictionary, n: int):
	var k := str(cg.stash)
	s.mission.stash[k] = int(s.mission.stash.get(k, 0)) - n
	if int(s.mission.stash[k]) <= 0:
		s.mission.stash.erase(k)

static func text(s) -> String:
	var how := "Unseen so far" if not seen(s) else "They know you're here"
	if bool(s.mission.get("outlaws", false)):
		how = "They won't call the police"
	return "Rob the store: %d of %d units aboard. %s" % [got(s), need(s), how]

static func bot(s, p: Vector2) -> Vector2:
	var c := _next(s, p)
	return c.p if not c.is_empty() else (s.exit_p if s.objective.done else s.objective.p)
