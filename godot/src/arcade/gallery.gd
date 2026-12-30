extends RefCounted
## The rules of the two shooting galleries, without a picture: Stall (tin targets
## on three chains in a city, against the clock) and Cans (cans on an outpost's fence,
## twelve shots). Both are drawn by gallery_spot.gd and played in gallery_table.gd.
##
## Places are in voxels (0.75 of a world unit) from the middle of the model: x east,
## y north, z up. You aim on the picture, where a place shows at Vector2(x, y + z * lean),
## lean being how flat the camera looks (view_tan).

## The ring round where you point: a shot lands anywhere in it, and each one opens it.
class Gun:
	const TIGHT := 1.0
	const WIDE := 5.0
	var kick := 0.0
	var ready := 0.0                 # s until it fires again

	func step(dt: float, calm: float):
		kick = maxf(0.0, kick - dt * calm)
		ready = maxf(0.0, ready - dt)

	func wide() -> float:
		return lerpf(TIGHT, WIDE, kick)

	func fire(at: Vector2, r: RandomNumberGenerator, rate: float) -> Vector2:
		var p := at + Vector2.from_angle(r.randf() * TAU) * wide() * r.randf()
		kick = minf(1.0, kick + 0.7)
		ready = rate
		return p

static func flat(p: Vector3, lean: float) -> Vector2:
	return Vector2(p.x, p.y + p.z * lean)

# -------------------------------------------------------------- the city stall

class Stall:
	const TIME := 40.0
	const RUSH := 10.0               # the last seconds count double
	const MAG := 8
	const LOAD := 0.9
	const RATE := 0.16
	const HALF := 56.0               # how far the chain runs from the middle
	const TURN := 45.0               # past this a target goes round the end of it
	const STICK := 10.0              # its middle, over the step
	## y and top: gallery.py STEPS. v: voxels a second.
	const ROWS := [{"y": 4.0, "top": 14.0, "n": 4, "v": 11.0}, {"y": 15.0, "top": 26.0, "n": 4, "v": -19.0}, {"y": 26.0, "top": 40.0, "n": 5, "v": 8.0}]
	const KINDS := {"hauler": {"n": 10, "half": Vector2(10.5, 5.0)}, "raider": {"n": 20, "half": Vector2(10.0, 5.5)}, "plate": {"n": 30, "half": Vector2(7.4, 7.4)},
		"gold": {"n": 100, "half": Vector2(9.5, 5.5)}, "friend": {"n": -50, "half": Vector2(10.0, 5.0)}}
	const EVERY := 5                 # hits in a row for the next multiplier
	const MOST := 3

	var seed_ := 0
	var t := 0.0
	var left := TIME
	var ammo := MAG
	var load_t := 0.0
	var score := 0
	var streak := 0
	var shots := 0
	var hits := 0
	var over := false
	var gun := Gun.new()
	var down := {}                   # [row, i] -> [which time round, when]

	func _init(s := 0):
		seed_ = s

	func step(dt: float):
		t += dt
		gun.step(dt, 4.0)
		if over:
			return
		left = maxf(0.0, left - dt)
		over = left <= 0.0
		if load_t > 0.0:
			load_t -= dt
			if load_t <= 0.0:
				ammo = MAG

	func reload() -> bool:
		if over or load_t > 0.0 or ammo >= MAG:
			return false
		load_t = LOAD
		return true

	func can_fire() -> bool:
		return not over and load_t <= 0.0 and ammo > 0 and gun.ready <= 0.0

	func times() -> int:
		return (2 if left <= RUSH else 1) * mini(MOST, 1 + streak / EVERY)

	## Everything on the chains now: {kind, p, yaw, up: can it be hit, id, lap}.
	func targets() -> Array:
		var out: Array = []
		for r in range(ROWS.size()):
			var w: Dictionary = ROWS[r]
			for i in range(int(w.n)):
				var way: float = i * HALF * 2.0 / float(w.n) + float(w.v) * t
				var lap := floori(way / (HALF * 2.0))
				var x := way - lap * HALF * 2.0 - HALF
				var kind := kind_of(r, i, lap)
				var yaw := smoothstep(TURN, HALF, absf(x)) * PI * 0.5
				if r == 2 and kind == "plate":       # these turn to you only now and then
					var k := fposmod(t * 0.42 + i * 0.37, 1.0)
					yaw = maxf(yaw, (1.0 - smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.62, 0.70, k))) * PI * 0.5)
				var hit: Array = down.get([r, i], [])
				if not hit.is_empty() and hit[0] == lap:
					var s: float = t - hit[1]        # round and round, then edge-on until it comes back
					yaw = PI * 2.5 * (1.0 - pow(1.0 - minf(1.0, s / 0.7), 2.0))
				else:
					hit = []
				out.append({"kind": kind, "p": Vector3(x, w.y, w.top + STICK), "row": r, "yaw": yaw, "up": hit.is_empty() and cos(yaw) > 0.5, "id": [r, i], "lap": lap})
		return out

	func kind_of(r: int, i: int, lap: int) -> String:
		var d := posmod(hash([seed_, r, i, lap]), 100)
		match r:
			0:
				return "friend" if d < 22 else "hauler"
			1:
				return "friend" if d < 10 else "raider"
		return "gold" if d < 14 else "plate"

	## Returns {p: where it went, kind, n: points} (kind "": a miss).
	func shoot(at: Vector2, lean: float, r: RandomNumberGenerator) -> Dictionary:
		var p := gun.fire(at, r, RATE)
		shots += 1
		ammo -= 1
		if ammo <= 0:
			load_t = LOAD
		var l := targets()
		for e in l:                      # the nearest row is in front
			var half: Vector2 = KINDS[e.kind].half * Vector2(cos(e.yaw), lean)
			var o: Vector2 = p - Vector2(e.p.x, e.p.y + e.p.z * lean)
			if not e.up or absf(o.x) > half.x + 0.6 or absf(o.y) > half.y + 0.6:
				continue
			down[e.id] = [e.lap, t]
			var n: int = KINDS[e.kind].n
			if n < 0:
				streak = 0
			else:
				hits += 1
				n *= times()
				streak += 1
			n = maxi(n, -score)
			score += n
			return {"p": p, "kind": e.kind, "n": n}
		streak = 0
		return {"p": p, "kind": "", "n": 0}

	## Where a fair shot would point now, or Vector2.INF.
	func best(lean: float) -> Vector2:
		var got := Vector2.INF
		var most := 0
		for e in targets():
			if e.up and int(KINDS[e.kind].n) > most:
				most = KINDS[e.kind].n
				got = Vector2(e.p.x, e.p.y + e.p.z * lean)
		return got

# --------------------------------------------------------- cans on a fence

class Cans:
	const SHOTS := 12
	const ROW := 6
	const GAP := 16.0
	const RAIL := 22.5               # how high they stand
	const MID := 4.6                 # a can's middle, from its foot
	const RATE := 0.24
	const PULL := 62.0               # voxels a second, each second
	const UP := 50.0
	const TOP := 62.0                # none flies higher, or you would not see it
	const REST := 1.0
	const HIT := 4.8
	const AIR := 6.0                 # one in the air is easier than it looks

	var t := 0.0
	var ammo := SHOTS
	var score := 0
	var over := false
	var best_air := 0                # most hits on one can
	var gun := Gun.new()
	var cans: Array = []             # {x, y, z, v: Vector2, turn, spin, state: "on" "air" "down", hits, c}

	func set_up(n := ROW):
		cans.clear()
		for i in range(n):
			add(i)

	func add(i: int):
		cans.append({"x": (i - (ROW - 1) * 0.5) * GAP, "y": 0.0, "z": RAIL, "v": Vector2.ZERO, "turn": 0.0, "spin": 0.0, "state": "on", "hits": 0, "c": posmod(hash([i, ammo]), 3)})

	func step(dt: float) -> int:             # how many landed
		t += dt
		gun.step(dt, 3.2)
		var landed := 0
		for c in cans:
			if c.state != "air":
				continue
			c.v.y -= PULL * dt
			c.x += c.v.x * dt
			c.z += c.v.y * dt
			c.y = move_toward(c.y, 9.0, dt * 7.0)      # over the fence and down behind it
			c.turn += c.spin * dt
			if c.z <= REST and c.v.y < 0.0:
				landed += 1
				c.z = REST
				if c.v.y < -22.0:
					c.v = Vector2(c.v.x * 0.5, -c.v.y * 0.28)
					c.spin *= 0.6
				else:
					c.state = "down"
					c.turn = PI * 0.5
		if ammo <= 0 and not cans.any(func(c): return c.state == "air"):
			over = true
		return landed

	func can_fire() -> bool:
		return not over and ammo > 0 and gun.ready <= 0.0

	## None left on the fence and none in the air, and you still have shots.
	func bare() -> bool:
		return ammo > 0 and cans.all(func(c): return c.state == "down")

	func shoot(at: Vector2, lean: float, r: RandomNumberGenerator) -> Dictionary:
		var p := gun.fire(at, r, RATE)
		ammo -= 1
		var got = null
		var near := INF
		for c in cans:
			if c.state == "down" or c.state == "air" and c.z <= REST + 1.0:
				continue
			var o := p - Vector2(c.x, c.y + (c.z + MID) * lean)
			var d := Vector2(o.x, o.y / lean * 0.8).length()
			if d < (AIR if c.state == "air" else HIT) and d < near:
				near = d
				got = c
		if got == null:
			return {"p": p, "kind": "", "n": 0}
		var air: bool = got.state == "air"
		got.hits += 1
		best_air = maxi(best_air, got.hits)
		var n: int = 10 if not air else 20 * int(pow(2, mini(got.hits - 2, 2)))
		score += n
		got.state = "air"
		got.v = Vector2(clampf((got.x - p.x) * 5.0 + r.randf_range(-5.0, 5.0) - got.x * 0.15, -26.0, 26.0), minf(UP, sqrt(2.0 * PULL * maxf(1.0, TOP - got.z))) * r.randf_range(0.92, 1.04))
		got.spin = (1.0 if got.v.x > 0.0 else -1.0) * r.randf_range(9.0, 15.0)
		return {"p": p, "kind": "can", "n": n, "air": air}

	func best(lean: float) -> Vector2:
		var l := cans.filter(func(c): return c.state == "air" and c.z > REST + 8.0)
		if l.is_empty():
			l = cans.filter(func(c): return c.state == "on")
		return Vector2.INF if l.is_empty() else Vector2(l[0].x, l[0].y + (l[0].z + MID) * lean)
