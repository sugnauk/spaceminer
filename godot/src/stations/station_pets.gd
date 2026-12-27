extends "res://src/onfoot/pets.gd"
## A station's animals (onfoot/pets.gd): a cat or two a floor, who sleep on the
## crates and shop counters and stroll between them, and dogs at the heel of a
## few of the crowd; ferrets in crew collars about the crates, a tortoise by the
## planting. No birds. The Swarm keeps none.

const DOGS := ["dog_terrier", "dog_shep", "dog_terrier"]
## Things a cat gets up on: where on it (its own x and y) and how high, in
## world units; the last is whether somebody serves there.
const PERCH := {"vx_int_crate_2x2": [Vector2.ZERO, 15.7, false], "vx_int_counter": [Vector2(8.0, -4.0), 15.7, true], "vx_sh_counter": [Vector2(-15.0, -3.0), 13.5, true],
	"vx_ch_bench": [Vector2(-2.0, 5.0), 14.2, false]}
const GREEN := ["vx_decor_tree_big", "vx_at_tree", "vx_at_planter", "vx_at_plant", "vx_int_planter_big", "vx_int_plant", "vx_cd_planter", "vx_cd_planter_v2", "vx_cd_tree", "vx_cd_tree_v2", "vx_fs_planter"]
const PLACES := 7                # as many as one cat has
const STROLL := 420.0            # and how far apart

func _init(room, seed_: int):
	super(room)
	rng.seed = seed_ ^ 0x6ca7
	pick_coats()
	for f in range(room.FLOORS.size()):
		if room.crowd.floors[f].size() < 5:
			continue
		_dogs(f)
		_cats(f)
		_tortoise(f)

func _dogs(f: int):
	var from: Array = room_people(f)
	var most := clampi(roundi(from.size() / 9.0), 1, 6)
	for i in range(mini(most, from.size())):
		var n: Dictionary = from.pop_at(rng.randi() % from.size())
		n["dog"] = true
		var officer := str(n.style) == "guard"
		var nm: String = "dog_shep" if officer else DOGS[rng.randi() % DOGS.size()]
		add(nm, "terrier" if nm == "dog_terrier" else "dog", n.p, {"owner": n, "fl": f})

func room_people(f: int) -> Array:
	return s.crowd.floors[f].filter(func(n): return (str(n.style) == "human" and str(n.look.helmet) == "" or str(n.style) == "guard" and int(n.id) % 5 >= 2 and s.crowd.guard_model == "") and str(n.bot) == "" and not n.has("regular") and not n.has("mate") and not n.has("duty") and not n.has("rt"))

func _cats(f: int):
	if not s.crowd.has_method("path"):
		return
	var all: Array = []
	for pr in s.props[f]:
		var q: Array = PERCH.get(str(pr[0]), [])
		if q.is_empty() or (pr.size() > 6 and float(pr[6]) != 1.0):
			continue
		if q[2] and cos(float(pr[2])) < 0.5:
			continue                      # its keeper stands in front of it
		var p: Vector2 = pr[1] + (q[0] as Vector2).rotated(float(pr[2]))
		if s.props[f].any(func(o): return not is_same(o, pr) and absf(o[1].x - p.x) < 15.0 and absf(o[1].y - p.y) < 13.0 and float(o[4]) > float(pr[4]) + 2.0):
			continue                      # something stands on it
		for d in [Vector2(0, 24), Vector2(24, 4), Vector2(-24, 4)]:
			var foot: Vector2 = p + d
			if not s.blocked(foot, 5.0) and absf(s.floor_z(foot) - float(pr[4])) < 1.0:
				all.append({"p": p, "z": float(q[1]), "foot": foot, "face": rng.randf_range(0.2, PI - 0.2), "till": q[2]})
				break
	var first: Array = all.filter(func(q): return q.till)
	var cats := clampi(roundi(s.crowd.floors[f].size() / 22.0), 1, 5)
	var ferrets := clampi(roundi(s.crowd.floors[f].size() / 30.0), 1, 3)
	for i in range(cats + ferrets):
		var pool: Array = first if i == 0 and not first.is_empty() else all
		if pool.is_empty():
			return
		var home: Dictionary = pool[rng.randi() % pool.size()]
		var mine: Array = [home]
		var rest: Array = all.filter(func(q): return q != home and (q.p as Vector2).distance_to(home.p) < STROLL)
		for k in range(8):                 # and spots on the floor beside people who sit
			var at: Vector2 = home.foot + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60.0, STROLL * 0.7)
			if not s.blocked(at, 8.0) and absf(s.floor_z(at) - s.floor_z(home.foot)) < 1.0:
				rest.append({"p": at})
		while mine.size() < PLACES and not rest.is_empty():
			var q: Dictionary = rest.pop_at(rng.randi() % rest.size())
			if not way({"p": home.foot, "fl": f}, q.get("foot", q.p)).is_empty():
				mine.append(q)
		all.erase(home)
		if i < cats:
			add(coats[rng.randi() % coats.size()], "cat", home.p, {"places": mine, "fl": f})
		else:
			add("ferret", "ferret", home.p, {"nm": "vx_an_ferret", "places": mine, "fl": f})

## One goes round the planting, at its own pace.
func _tortoise(f: int):
	if not s.crowd.has_method("path"):
		return
	var beds: Array = s.props[f].filter(func(q): return str(q[0]) in GREEN)
	for tries in range(mini(8, beds.size())):
		var bed: Vector2 = beds.pop_at(rng.randi() % beds.size())[1]
		var l: Array = []
		for k in range(24):
			var p := bed + Vector2.from_angle(TAU * k / 24.0) * rng.randf_range(26.0, 100.0)
			if open(p, 7.0) and absf(s.floor_z(p) - s.floor_z(bed)) < 1.0 and (l.is_empty() or not way({"p": l[0].p, "fl": f}, p).is_empty()):
				l.append({"p": p})
		if l.size() > 5:
			add("tortoise", "tortoise", l[0].p, {"nm": "vx_an_tortoise", "places": l, "fl": f})
			return

func way(a: Dictionary, to: Vector2) -> Array:
	var l: Array = s.crowd.path(int(a.fl), a.p, to)
	if l.is_empty():
		return []
	# the crowd's grid brushes door posts, and ends on the tile next to it
	var here: Vector2 = a.p
	for q in l + [to]:
		if not _straight(here, q, 2.5):
			return []
		here = q
	return l + [to]

func open(p: Vector2, r: float) -> bool:
	return not s.blocked(p, r)

func lift(p: Vector2) -> float:
	return s.floor_z(p)

func order(p: Vector2) -> float:
	return s.char_order(p)

func seen(a: Dictionary, r: float) -> bool:
	return int(a.fl) == s.fl and s.visible_at(a.p, r, s.floor_z(a.p))

func about(n: Dictionary) -> bool:
	return str(n.state) != "gone"

func _heel(a: Dictionary, dt: float):
	if int(a.fl) == s.fl and (a.owner.vis or seen(a, 60.0)):
		super(a, dt)
	else:
		a.in = false                       # finds its owner again when they come into view
