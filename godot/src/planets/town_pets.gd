extends "res://src/onfoot/pets.gd"
## The animals of an outpost or a city (onfoot/pets.gd). An outpost has a dog on
## the rounds with a guard, pack oxen behind the people who carry, hens where
## things are grown, a yard dog and a cat, goats that climb on whatever is
## stacked, and most have a sow with her piglets by a wallow; a city has dogs out with their
## owners and cats on the pavements. The Swarm keeps none.

const Gen := preload("res://src/planets/surface_gen.gd")
const HENS := 6
const GOATS := 3
const PIGLETS := 4
const ROAM := 330.0               # how far a goat goes
## Stacks a goat gets up on: where on it (its own x and y), and how high.
const TOPS := {"vx_int_crates": [Vector2.ZERO, 17.2], "vx_int_crate_2x2": [Vector2.ZERO, 16.5], "vx_int_crate_1x1": [Vector2.ZERO, 12.0], "vx_int_crate_1x2": [Vector2.ZERO, 12.0], "vx_ob_boxstack_0": [Vector2.ZERO, 23.2],
	"vx_st_logs": [Vector2.ZERO, 12.7], "vx_ob_stoneblock_0": [Vector2.ZERO, 13.5], "vx_ob_stoneblock_2": [Vector2.ZERO, 19.5], "vx_ob_logstack_0": [Vector2.ZERO, 24.7], "vx_ob_cordwood_0": [Vector2.ZERO, 23.2],
	"vx_ob_cordwood_1": [Vector2(-3, 0), 19.5], "vx_ob_woolbale_1": [Vector2.ZERO, 31.5]}

var day = null                    # town_day.gd, at an outpost
var wallow = null                 # where the pigs have their mud

func _init(scene):
	super(scene)
	rng.seed = int(s.site.get("seed", 1)) ^ 0x6ca7
	pick_coats()
	if s.outpost_day:
		day = s.day
		_outpost()
	else:
		_city()

func _folk(want: Callable) -> Array:
	return s.npcs.filter(func(n): return str(n.model) == "folk" and not n.has("regular") and not n.has("dog") and not n.has("mate_key") and not n.has("says") and want.call(n))

func _lead(from: Array, many: int, nm: Callable):
	for i in range(mini(many, from.size())):
		var n: Dictionary = from.pop_at(rng.randi() % from.size())
		n["dog"] = true
		var m: String = nm.call()
		add(m, "ox" if m == "packer" else "", n.p, {"owner": n})

func _city():
	var whole := bool(s.map.get("whole", false))
	_lead(_folk(func(n): return n.has("zone") and not n.has("rt")), 9 if whole else 3, a_dog)
	var strays: Array = s.fauna.beasts.filter(func(b): return b.kind in ["cat", "dog"])        # wildlife.gd's, who only ever walk
	s.fauna.beasts = s.fauna.beasts.filter(func(b): return not b.kind in ["cat", "dog"])
	for b in strays:
		_stray(b.home, coats[rng.randi() % coats.size()] if b.kind == "cat" else a_dog().get_slice(".", 0))

func _stray(by: Vector2, nm: String):
	var l: Array = []
	for k in range(60):
		var p: Vector2 = by + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 170.0)
		if open(p, 6.0) and (k > 40 or s.blocked(p, 20.0)) and (l.is_empty() or _straight(l[0].p, p)):
			l.append({"p": p})
			if l.size() > 4:
				break
	if not l.is_empty():
		add(nm, "", l[0].p, {"places": l})

func _outpost():
	var all: Array = day.folk
	_lead(all.filter(func(n): return str(n.rt.kind) == "watch"), 1, func(): return GUARDS[rng.randi() % GUARDS.size()])
	if day.goods.size() > 1:                # who carries here has an ox to carry more
		_lead(all.filter(func(n): return str(n.rt.kind) == "work" and not n.has("dog")), 2, func(): return "packer")
	var doors: Array = day.squares + day.drops
	for i in range(mini(2, doors.size())):   # a yard dog, and a cat
		var l: Array = []
		for k in range(24):
			var p: Vector2 = (doors[rng.randi() % doors.size()] as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(14.0, 60.0)
			if open(p, 8.0) and (i == 0 or k > 14 or s.blocked(p, 20.0)) and (l.is_empty() or not way({"p": l[0].p}, p).is_empty()):
				l.append({"p": p})
				if l.size() > 4:
					break
		if l.size() > 1:
			if i == 0:
				add(a_dog(), "", l[0].p, {"places": l})
			else:
				add(coats[rng.randi() % coats.size()], "cat", l[0].p, {"places": l})
	var grown: Array = day.spots.filter(func(q): return q.act == "tend")
	if grown.size() > 2:
		var yard: Vector2 = grown[rng.randi() % grown.size()].p
		var kind: String = "hen" if rng.randf() < 0.5 else "hen_v2"
		for i in range(HENS):
			var p: Vector2 = yard + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(4.0, 46.0)
			if open(p, 4.0) and _straight(yard, p):
				add(kind if rng.randf() < 0.75 else ("hen_v2" if kind == "hen" else "hen"), "hen", p, {"places": [{"p": p}]})

	_goats()
	if rng.randf() < 0.7:
		_pigs(doors)

func _goats():
	var all: Array = []
	for q in s.map.props:
		var top: Array = TOPS.get(str(q[0]), [])
		if top.is_empty() or s.map.props.any(func(o): return not is_same(o, q) and (o[1] as Vector2).distance_to(q[1]) < 12.0):
			continue
		var sz: Vector2 = q[5] if q.size() > 5 else Vector2(28, 24)
		for d: Vector2 in [Vector2(0, sz.y * 0.5 + 12.0), Vector2(sz.x * 0.5 + 12.0, 3.0), Vector2(-sz.x * 0.5 - 12.0, 3.0)]:
			var on: Vector2 = day._by(q[1] + d, 2)          # the first tile it walks to: not round a corner of the thing
			if on != Vector2.INF and _straight(q[1] + d, on, 3.0) and open(q[1] + d, 6.0) and absf(lift(q[1] + d) - lift(q[1])) < 1.0:
				all.append({"p": q[1] + (top[0] as Vector2).rotated(float(q[2])) * float(q[3]), "z": float(top[1]) * float(q[3]), "foot": q[1] + d, "face": rng.randf_range(0.2, PI - 0.2)})
				break
	if all.is_empty():
		return
	var first: Dictionary = all[rng.randi() % all.size()]
	var l: Array = all.filter(func(q): return is_same(q, first) or (q.p as Vector2).distance_to(first.p) < ROAM and not way({"p": first.foot}, q.foot).is_empty()).slice(0, 6)
	for k in range(20):
		var p: Vector2 = first.foot + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 130.0)
		if l.size() < 11 and open(p, 7.0) and not way({"p": first.foot}, p).is_empty():
			l.append({"p": p})
	for i in range(mini(GOATS, l.size())):
		var mine: Array = l.duplicate()         # no two make for the same place
		var own: Array = range(mine.size()).filter(func(k): return k % GOATS == i).map(func(k): return mine[k])
		add("goat", "goat", own[0].p, {"nm": "vx_an_goat", "places": own, "k": rng.randf_range(0.9, 1.08) * (1.0 if i < 2 else 0.8)})

## Half of what a thing takes up, and room for a pig beside it.
func _half(q: Array) -> Vector2:
	return (q[5] if q.size() > 5 else Vector2(30, 24)) * 0.5 + Vector2(38, 28)

func _pigs(by: Array):
	for k in range(90):
		var c: Vector2 = (by[rng.randi() % by.size()] as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(70.0, 260.0)
		if not [Vector2.ZERO, Vector2(24, 0), Vector2(-24, 0), Vector2(0, 16), Vector2(0, -16)].all(func(d): return open(c + d, 9.0) and absf(lift(c + d) - lift(c)) < 0.5 and s.map.surf[Gen.idx(Gen.tile_of(c + d).x, Gen.tile_of(c + d).y)] == 0) or way({"p": c}, by[0]).is_empty():
			continue
		if s.map.get("flora", []).any(func(e): return (e[1] as Vector2).distance_squared_to(c) < 40.0 * 40.0) or s.map.props.any(func(q): return Rect2(q[1], Vector2.ZERO).grow_individual(_half(q).x, _half(q).y, _half(q).x, _half(q).y).has_point(c)) or s.map.get("marks", []).any(func(q): return absf(q.p.x - c.x) < 74.0 and absf(q.p.y - c.y) < 50.0) or day.spots.any(func(q): return q.act == "tend" and (q.p as Vector2).distance_to(c) < 110.0):
			continue                           # not in the crops
		wallow = c
		var sow := add("pig", "pig", c, {"nm": "vx_an_pig", "places": [{"p": c}, {"p": c + Vector2(6, 3)}, {"p": c + Vector2(-34, 12)}, {"p": c + Vector2(32, -8)}].filter(func(q): return open(q.p, 7.0))})
		_sit_at(sow, sow.places[0])
		sow.merge({"pose": "_l", "t": 30.0}, true)
		for i in range(PIGLETS):
			var p := c + Vector2.from_angle(TAU * i / PIGLETS + 0.4) * 24.0
			if open(p, 4.0):
				add("piglet", "piglet", p, {"nm": "vx_an_piglet", "places": [{"p": p}], "mother": sow})
		return

func draw(v):
	if wallow != null and s.visible_at(wallow, 40.0):
		v.put("vx_an_wallow", wallow, 0.0, 1.0, Color(0, 0, 0, 1), lift(wallow) + 0.1, wallow.y - 60.0)
	super(v)

func way(a: Dictionary, to: Vector2) -> Array:
	if day != null:
		return day.way(a.p, to)
	return [to] if _straight(a.p, to) else []

func open(p: Vector2, r: float) -> bool:
	return not s.blocked(p, r) and s.step_ok(p, p, r)

func lift(p: Vector2) -> float:
	return s.ground_lift(p)

func seen(a: Dictionary, r: float) -> bool:
	return s.visible_at(a.p, r + 20.0)

func about(n: Dictionary) -> bool:
	return not (n.has("rt") and str(n.rt.get("at", "")) == "home") and not bool(n.get("abed", false))

func night() -> bool:
	return day != null and float(day.sun) < 0.3
