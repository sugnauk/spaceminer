extends RefCounted
## The people who run a hangar deck (hangar.gd room.staff), beside the ground
## crew that hangar_ops.gd sends to the ships:
##   - an attendant at the foot of every bay, who brings ships in and sees them
##     off with two lit wands, yours too, and stands by with a slate between
##   - cleaners pushing a broom along the walkway
##   - security walking it in pairs, never at your own base

const Folk := preload("res://src/onfoot/folk.gd")
const T := 24.0
const MOVING := ["boarding", "launching", "landing"]     # a ship on the move in a bay
const PATCH := 90.0             # how far a cleaner goes for the next stretch
const HELLO := 72.0

var room
var posts: Array = []           # {p, bay, folk, hail, met}
var rounds: Array = []          # {p, to, wait, speed, face, walk, kind, folk, mate}
var rng := RandomNumberGenerator.new()

func _init(r):
	room = r
	rng.seed = 90211 + int(r.W) * 7 + int(r.bay)

func build():
	if not room.external:
		for b in range(room.BAYS):
			if room.home and b != room.bay:
				continue
			var p := _post(b)
			if p != Vector2.INF:
				posts.append({"p": p, "bay": b, "folk": Folk.make("attendant", rng.randi() % 9999), "hail": 0.0, "met": false})
	for i in range(1 if room.home else (3 if room.W > 70 else 2)):
		rounds.append(_walker("clean", Folk.make("cleaner", rng.randi() % 9999), 24.0))
	if not room.home:
		var a := _walker("guard", Folk.make("officer", rng.randi() % 9999), 34.0)
		var b := _walker("guard", Folk.make("officer", rng.randi() % 9999), 34.0)
		b.p = a.p + Vector2(14, 5)
		a["mate"] = b
		b["led"] = true
		rounds.append_array([a, b])

func _walker(kind: String, folk: Dictionary, speed: float) -> Dictionary:
	var p: Vector2 = room.rand_spot()
	return {"p": p, "to": p, "wait": rng.randf_range(0.0, 2.0), "speed": speed, "face": 0.0, "walk": rng.randf() * 10.0, "kind": kind, "folk": folk}

## Clear floor at the edge of a bay's mouth, to its left.
func _post(b: int) -> Vector2:
	var c: Vector2 = room.bay_centre(b)
	var half: float = float(room.bays[b].w) * 0.5
	for dy in [2.0, 2.6, 1.4]:
		for dx in [2.4, 3.2, 4.0]:
			var p := Vector2(c.x - (half - dx) * T, (room.BAY_D + dy) * T)
			if not room.blocked(p, 7.0):
				return p
	return Vector2.INF

## Is a ship coming or going in bay b?
func guiding(b: int) -> bool:
	if b == int(room.bay):
		return room.arrive >= 0.0 or room.launch >= 0.0
	return room.traffic.any(func(tr): return int(tr.bay) == b and str(tr.state) in MOVING)

func step(dt: float):
	for a in posts:
		a.hail = maxf(0.0, float(a.hail) - dt)
		if not a.met and (a.p as Vector2).distance_to(room.player.p) < HELLO and room.arrive < 0.0:
			a.met = true
			a.hail = 2.0
	for n in rounds:
		var was: Vector2 = n.to
		if n.has("led") and float(n.wait) > 0.0:
			continue                    # until the other one moves on
		room.step_npc(n, dt)
		if n.has("mate") and float(n.wait) <= 0.0 and n.get("goal") != n.to:
			var side: Vector2 = n.to + Vector2(14, 5)     # off they go, side by side
			n["goal"] = n.to
			n.mate.to = side if not room.blocked(side, 6.0) else n.to
			n.mate.wait = 0.0
		if n.to == was:
			continue
		match str(n.kind):
			"clean":
				for _i in range(8):
					var q: Vector2 = n.p + Vector2(rng.randf_range(-PATCH, PATCH), rng.randf_range(-24.0, 24.0))
					if q.y > room.BAY_D * T and q.x > T and q.x < (room.W - 1.0) * T and not room.blocked(q, 8.0):
						n.to = q
						break
			"guard" when n.has("led"):
				if float(n.wait) > 0.0:
					n.wait = INF

func draw(v, t: float):
	for a in posts:
		if not room.visible_at(a.p, 40.0):
			continue
		var who: Dictionary = a.folk
		var busy := guiding(int(a.bay))
		var arms := Folk.doing(who, "idle", t)
		if busy:
			arms = "sign%d" % (int(t * 1.8 + float(int(a.bay))) % 2)
			for s in [-9.0, 9.0]:
				v.add_light(a.p + Vector2(s, -6), 34.0, 34.0, Color(1.0, 0.75, 0.3), 0.9)
		elif float(a.hail) > 0.0:
			arms = "wave%d" % (int(float(a.hail) * 5.0) % 2)
		var near: bool = (a.p as Vector2).distance_to(room.player.p) < HELLO
		var face := -PI * 0.5 if busy else PI * 0.5
		Folk.draw(v, who, a.p, face, room.floor_z(a.p), a.p.y + 0.1, 0.0, false, arms, "", Folk.toward(a.p, face, room.player.p) if near and not busy else Folk.glance(who, t))
	for n in rounds:
		if not room.visible_at(n.p, 30.0):
			continue
		var who: Dictionary = n.folk
		var mv: bool = float(n.wait) <= 0.0
		var arms := Folk.doing(who, "sweep", t) if str(n.kind) == "clean" else ("" if mv else Folk.doing(who, "guard", t))
		Folk.draw(v, who, n.p, n.face, room.floor_z(n.p), n.p.y + 0.1, float(n.walk), mv, arms, "", Folk.glance(who, t) * (0.5 if mv else 1.0))
