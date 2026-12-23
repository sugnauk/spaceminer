extends "res://src/planets/wildlife.gd"
## Animals inside the on-foot contract sites: things that got into a derelict
## through its breaches, or live in the rock an outlaw's cave is dug into.
## `s.fauna` on the site scene (derelict.gd), the same field a planet keeps
## its wildlife.gd in, so shots, blades, blasts, skinning and the holders
## shooting back all work through planets/hunting.gd.
##
##   settle(s)     after the site is built: small life, and from Standard
##                 (tier 2) up perhaps a den of hunters (ODDS, DENS)
##   tick(s, dt)   every frame
##   show(s, v)    the den's nest and bones, the animals, their bodies
##
## A den is a side room off the way to the goal. Whoever was posted there has
## moved next door. The hunters keep to it until they notice you or a guard,
## then follow through the corridors (stalk()). They are no part of the
## objective, and never go for hostages, stranded crew or an escort. The dead
## stay dead between visits (m.den_dead).
##
## Contract keys: `wild` puts that many hunters here whatever the odds (a
## story's site; below 0: none), `wild_kind` says which. Tutorials, linked runs, named
## bosses and other story sites have none (hosts()). Placed with its own
## random numbers from the contract's seed, so the site stays as it was.
##
## Models: animals as on planets; nest and bones art/voxel/pipeline/nests.py.
## Test group: beasts. Pictures: tools/site_shot.gd <type> <seed> den.

const SiteTwist := preload("res://src/stations/site_twist.gd")
const ODDS := [0.0, 0.0, 0.4, 0.5, 0.6, 0.65]      # a den here, by tier
## By theme: [animal, skin, least tier, how many at tier 2..5]
const DENS := {
	"cave": [["stalker", "_v2", 2, [2, 3, 3, 4]], ["burrower", "", 3, [1, 1, 1, 2]], ["ravager", "", 4, [1, 1, 1, 1]]],
	"derelict": [["stalker", "", 2, [2, 3, 3, 4]], ["rimeclaw", "", 3, [1, 1, 1, 2]], ["ravager", "", 4, [1, 1, 1, 1]]]}
const SMALL := {"cave": ["beetle", "snail"], "derelict": ["beetle"]}
const SIGNS := {"cave": "Fresh bones in the dust. Something hunts in these tunnels", "derelict": "Claw marks round the airlock. Something else got aboard"}
const SIGN_T := 5.0              # s after you arrive before you spot them

var den := {}                    # {p, room, bones: [[model, p, turn]]}, {} = none
var told := false

func _init(s, m: Dictionary):
	super(s, false)
	rng.seed = int(m.seed) ^ 0xbea57
	var th: String = s.site_theme()
	var tier: int = s.tier_n()
	var roll := rng.randf()
	var pool: Array = DENS[th].filter(func(e): return tier >= int(e[2]))
	if m.has("wild_kind"):
		pool = DENS[th].filter(func(e): return e[0] == str(m.wild_kind))
	hunt = Hunting.new(self, false)
	if int(m.get("wild", 0)) > 0 or (int(m.get("wild", 0)) == 0 and not m.has("story_job") and roll < float(ODDS[tier])):
		if not pool.is_empty():
			var e: Array = pool[rng.randi() % pool.size()]
			_den(e, int(m.get("wild", 0)) > 0, int(m.get("wild", e[3][clampi(tier - 2, 0, 3)])) - int(m.get("den_dead", 0)))
	_small(SMALL[th])

# ------------------------------------------------------------------ placing

## Whether this site can have animals at all.
static func hosts(s, m: Dictionary) -> bool:
	if m.is_empty() or m.has("tutorial") or m.has("run") or m.has("named") or m.has("warbase") or s.plan.is_empty():
		return false
	return DENS.has(s.site_theme()) and str(m.get("type", "")) != "beam"

## Side rooms nobody needs for the job, the emptiest first.
func _rooms() -> Array:
	var out: Array = []
	var taken: Array = [sc.objective.get("p", Vector2.INF), sc.pod_p]
	for l in [sc.hostages, sc.objective.get("charges", []), [sc.crew], [sc.vip], [sc.twist.get("sos", {})]]:
		for o in l:
			if o.has("p"):
				taken.append(o.p)
	if sc.tale.has("at"):
		taken.append(sc.tale.at + Vector2(0, T * 2.0))
	for i in sc.side_rooms():
		var box := Rect2(Vector2(sc.rooms[i].position) * T, Vector2(sc.rooms[i].size) * T)
		if box.get_center().distance_to(sc.exit_p) < T * 9.0 or taken.any(func(p): return box.grow(T).has_point(p)):
			continue
		if sc.enemies.any(func(e): return box.has_point(e.p) and (e.boss or str(e.state) == "ambush" or str(e.get("role", "")) == "turret")):
			continue
		out.append(i)
	var held := func(i: int) -> int: return sc.enemies.filter(func(e): return int(e.room) == i).size()
	out.sort_custom(func(a, b): return held.call(a) < held.call(b) if held.call(a) != held.call(b) else a < b)
	return out

func _den(e: Array, sure: bool, n: int):
	var open := func(o: int) -> bool: return sc.foot_path(sc.exit_p, sc.room_centre(o)).size() > 2
	var rooms := _rooms().filter(open)
	if rooms.size() > 1 and rng.randi() % 2 == 1:
		rooms.push_front(rooms.pop_at(1))
	if sure:                                      # it has to be somewhere: a side room behind a sealed door, then any room
		var rest: Array = sc.side_rooms() + [sc.goal_room]
		rest.sort_custom(func(a, b): return sc.room_centre(a).distance_to(sc.exit_p) > sc.room_centre(b).distance_to(sc.exit_p))
		rooms += _rooms() + rest
	var i := -1
	var at := Vector2.INF
	for o in rooms:
		for r in [40.0, 32.0, 24.0, 14.0, 7.0]:    # as much open floor round the nest as the room has
			if at == Vector2.INF:
				at = _in_room(o, r)
		if at != Vector2.INF:
			i = o
			break
	if i < 0:
		return
	_clear(i)
	den = {"p": at, "room": i, "bones": []}
	for k in range(3):
		var q := _in_room(i, 8.0)
		if q != Vector2.INF and q.distance_to(at) > 26.0:
			den.bones.append(["vx_dn_bones_%d" % k, q, rng.randf() * TAU])
	for k in range(n):
		_add(str(e[0]), str(e[1]), at, 44.0)
		hunt.arm(beasts[-1])

## Whoever held the room gave it up for the one next to it.
func _clear(i: int):
	var c: Vector2 = sc.room_centre(i)
	var to := -1
	for o in sc.side_rooms() + [sc.goal_room]:
		if o != i and (to < 0 or c.distance_to(sc.room_centre(o)) < c.distance_to(sc.room_centre(to))):
			to = o
	for e in sc.enemies:
		if int(e.room) != i or e.dead or e.boss or str(e.get("role", "")) == "turret":
			continue
		var q := _in_room(to, 7.0)
		if q != Vector2.INF:
			e.room = to
			e.p = q
			e.to = q

func _small(kinds: Array):
	var pool: Array = sc.side_rooms().filter(func(i): return den.is_empty() or i != int(den.room))
	for k in range(mini(3, pool.size())):
		var home := _in_room(pool[rng.randi() % pool.size()], 6.0)
		if home == Vector2.INF:
			continue
		var kind: String = kinds[rng.randi() % kinds.size()]
		for n in range(rng.randi_range(1, 3)):
			_add(kind, "", home, 40.0)
			hunt.arm(beasts[-1])

func _in_room(i: int, r: float) -> Vector2:
	var box: Rect2i = sc.rooms[i]
	for k in range(40):
		var p := Vector2(box.position.x + rng.randf_range(0.8, box.size.x - 0.8), box.position.y + rng.randf_range(0.8, box.size.y - 0.8)) * T
		if _ok(p, r):
			return p
	return Vector2.INF

func _ok(p: Vector2, r: float) -> bool:
	return not sc.blocked(p, r)

# ------------------------------------------------------------------- moving

## A hunter that has lost sight of what it is after follows the corridors.
## False = there is a clear run at it, and it goes its own way (hunting.gd).
func stalk(a: Dictionary, to: Vector2, dt: float) -> bool:
	var side: Vector2 = (to - a.p).orthogonal().limit_length(8.0)
	if sc.los(a.p, to) and (a.p.distance_to(to) < 50.0 or (sc.los(a.p + side, to + side) and sc.los(a.p - side, to - side))):
		a.erase("path")
		return false
	var pth: Array = a.get("path", [])
	a.path_t = float(a.get("path_t", 0.0)) - dt
	if pth.is_empty() or a.path_t <= 0.0 or (pth.back() as Vector2).distance_to(to) > 48.0:
		pth = sc.foot_path(a.p, to)
		a.path = pth
		a.path_t = rng.randf_range(0.8, 1.4)
	while pth.size() > 1 and a.p.distance_to(pth[0]) < 9.0:
		pth.remove_at(0)
	a.head = false
	a.going = false
	a.erase("fr")
	a.deep = a.kind == "burrower"
	hunt._go(a, ((pth[0] as Vector2) - a.p).normalized(), float(SPEC[a.kind][1]) * 0.8, dt)
	return true

## hunting.gd: one of them died.
func lost(a: Dictionary):
	if a.temper == "hunter":
		sc.mission.den_dead = int(sc.mission.get("den_dead", 0)) + 1

# -------------------------------------------------------------------- hooks

static func settle(s):
	var m: Dictionary = SiteTwist.contract(s)
	if hosts(s, m):
		s.fauna = load("res://src/stations/site_beasts.gd").new(s, m)

static func tick(s, dt: float):
	if s.fauna == null or not s.fauna.has_method("stalk"):
		return
	s.fauna.step(dt)
	if not s.fauna.told and not s.fauna.den.is_empty() and s.t > SIGN_T:
		s.fauna.told = true
		if s.fauna.beasts.any(func(a): return a.temper == "hunter"):
			s.g.notify(str(SIGNS[s.site_theme()]), Color("#ffb347"))

static func show(s, v):
	if s.fauna == null or not s.fauna.has_method("stalk"):
		return
	var den: Dictionary = s.fauna.den
	if not den.is_empty():
		if s.visible_at(den.p, 60.0):
			v.put("vx_dn_nest", den.p, 0.0, 1.0, Color(0, 0, 0, 1), s.deck_z, den.p.y - 30.0)
		for b in den.bones:
			if s.visible_at(b[1], 30.0):
				v.put(b[0], b[1], b[2], 1.0, Color(0, 0, 0, 1), s.deck_z, b[1].y - 14.0)
	for d in s.drops:
		if d.has("an") and s.visible_at(d.p, 40.0):
			Hunting.draw_body(s, v, d, s.near is Dictionary and s.near.has("d") and is_same(s.near.d, d))
	s.fauna.draw(v)
