extends "res://src/onfoot/pets.gd"
## The animals of an outpost or a city (onfoot/pets.gd). An outpost has a dog on
## the rounds with a guard, pack oxen behind the people who carry, hens where
## things are grown, a yard dog and a cat; a city has dogs out with their
## owners and cats on the pavements. The Swarm keeps none.

const HENS := 6

var day = null                    # town_day.gd, at an outpost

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
		add(m, "ox" if m == "packer" else ("terrier" if m == "dog_terrier" else "dog"), n.p, {"owner": n})

func _city():
	var whole := bool(s.map.get("whole", false))
	_lead(_folk(func(n): return n.has("zone") and not n.has("rt")), 9 if whole else 3, func(): return ["dog_terrier", "dog_shep", "dog_terrier", "dog_guard"][rng.randi() % 4])
	var cats: Array = s.fauna.beasts.filter(func(b): return b.kind == "cat")        # wildlife.gd's, who only ever walk
	s.fauna.beasts = s.fauna.beasts.filter(func(b): return b.kind != "cat")
	for b in cats:
		_cat(b.home)

func _cat(by: Vector2):
	var l: Array = []
	for k in range(60):
		var p: Vector2 = by + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20.0, 170.0)
		if open(p, 6.0) and (k > 40 or s.blocked(p, 20.0)) and (l.is_empty() or _straight(l[0].p, p)):
			l.append({"p": p})
			if l.size() > 4:
				break
	if not l.is_empty():
		add(coats[rng.randi() % coats.size()], "cat", l[0].p, {"places": l})

func _outpost():
	var all: Array = day.folk
	_lead(all.filter(func(n): return str(n.rt.kind) == "watch"), 1, func(): return "dog_guard" if rng.randf() < 0.5 else "dog_shep")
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
				add("dog_shep", "dog", l[0].p, {"places": l})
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
