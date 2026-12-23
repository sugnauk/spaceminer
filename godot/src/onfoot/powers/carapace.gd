extends "res://src/onfoot/powers/power.gd"
## Hive carapace: something lives in the shell. The melee key lets out a brood
## of small biters made of light, which run to whoever is nearest, hang on and
## bite until their time is up. When one they hang on dies they go to the next.

const NAME := "Brood"
const DOES := "Let a brood of small biters out of your shell. They swarm the nearest enemies and hang on, biting."
const COL := "#b4ff3c"
const COST := 60.0
const REGROW := 6.5
const FEED := 0.12
const COUNT := 6
const LIFE := 9.0
const OUT_T := 0.35              # s in the air on the way out
const SPEED := 205.0
const SEES := 300.0
const BITE := {"dmg": 6.0, "every": 0.55, "stun": 0.45}      # (it stuns on the first bite only)
const EACH := 3                  # on one enemy, while there are others
const GONE_T := 0.35
const SIZE := 0.62

var brood: Array = []            # {p, from, to, t, on, slot, bite, a, walk, side, first}
var gone: Array = []             # {p, z, a, t}

func press():
	if not m.spend(COST):
		return
	var back := -Vector2.from_angle(float(s.player.face))
	for i in range(COUNT):
		var a: float = TAU * i / COUNT + s.rng.randf_range(-0.3, 0.3)
		var to: Vector2 = s.player.p + Vector2.from_angle(a) * s.rng.randf_range(20.0, 32.0)
		if s.blocked(to, 4.0) or not s.los(s.player.p, to):
			to = s.player.p
		brood.append({"p": s.player.p + back * 6.0, "from": s.player.p + back * 6.0, "to": to, "t": -0.05 * i, "on": null, "slot": i, "bite": 0.0, "a": a, "walk": s.rng.randf() * 9.0,
			"side": 1.0 if i % 2 == 0 else -1.0, "first": true, "z": 0.0})
	snd("brood_hiss", -2.0)
	snd("brood_fill", -6.0)

func off():
	for b in brood:
		_pop(b)
	brood.clear()

func _pop(b: Dictionary):
	gone.append({"p": b.p, "z": float(b.z), "a": float(b.a), "t": 0.0})

func _pick(b: Dictionary):
	var best = null
	var bd := SEES
	for e in s.enemies:
		if not foe(e):
			continue
		var d: float = e.p.distance_to(b.p)
		if d >= SEES or not s.los(b.p, e.p):
			continue
		if brood.filter(func(o): return o.on != null and is_same(o.on, e)).size() >= EACH:
			d += SEES * 0.6                    # there is enough on that one
		if best == null or d < bd:
			bd = d
			best = e
	b.on = best

func step(dt: float):
	for q in gone:
		q.t = float(q.t) + dt
	gone = gone.filter(func(q): return float(q.t) < GONE_T)
	if brood.is_empty():
		return
	for b in brood:
		_step(b, dt)
	for b in brood:
		if float(b.t) >= LIFE:
			_pop(b)
	brood = brood.filter(func(b): return float(b.t) < LIFE)

func _step(b: Dictionary, dt: float):
	b.t = float(b.t) + dt
	if float(b.t) < OUT_T:
		var u := clampf(float(b.t) / OUT_T, 0.0, 1.0)
		b.p = (b.from as Vector2).lerp(b.to, u)
		b.z = 20.0 * (1.0 - u) + 14.0 * sin(PI * u)
		return
	if b.on != null and not foe(b.on):
		b.on = null
	if b.on == null and (int(float(b.t) / 0.2) != int((float(b.t) - dt) / 0.2) or float(b.t) - dt < OUT_T):
		_pick(b)
	b.walk = float(b.walk) + dt
	# to its enemy, or to heel
	var on = b.on
	var to: Vector2 = on.p if on != null else s.player.p + Vector2.from_angle(TAU * float(b.slot) / COUNT + s.t * 0.7) * 26.0
	var d: Vector2 = to - b.p
	if on != null and d.length() < 13.0 + float(on.get("r", 10.0)) * 0.3:
		# hanging on, all round and up them
		var a: float = TAU * float(b.slot) / COUNT + s.t * 0.9 * float(b.side)
		var at: Vector2 = on.p + Vector2.from_angle(a) * 7.0
		b.p = (b.p as Vector2).lerp(at, 1.0 - exp(-dt * 16.0))
		b.z = lerpf(float(b.z), 6.0 + float(int(b.slot) % 3) * 8.0, 1.0 - exp(-dt * 10.0))
		b.a = lerp_angle(float(b.a), (on.p - b.p).angle(), 1.0 - exp(-dt * 14.0))
		b.bite = float(b.bite) - dt
		if float(b.bite) <= 0.0:
			b.bite = float(BITE.every)
			if b.first:
				b.first = false
				load_gun(1)
				if loose(on):
					on.stagger = maxf(float(on.get("stagger", 0.0)), float(BITE.stun))
			hurt(on, float(BITE.dmg), b.p)
			if int(b.slot) % 2 == 0:
				snd("brood_spit", -16.0)
		return
	b.z = maxf(0.0, float(b.z) - 60.0 * dt)
	if d.length() < 3.0:
		return
	var way_ := d.normalized()
	var was: Vector2 = b.p
	var by := minf(SPEED * (1.0 if on != null else 0.7) * dt, d.length())
	b.p = s.move(was, way_ * by, 3.0)
	if b.p.distance_to(was) < by * 0.4:          # along whatever is in the way
		b.p = s.move(was, way_.rotated(1.3 * float(b.side)) * by, 3.0)
		if b.p.distance_to(was) < by * 0.4:
			b.side = -float(b.side)
	if b.p.distance_to(was) > 0.01:
		b.a = lerp_angle(float(b.a), (b.p - was).angle(), 1.0 - exp(-dt * 14.0))

func _bug(v, p: Vector2, z: float, a: float, frame: int, melt: float, hang := 0.0):
	var c := Vector3(p.x, p.y, s.ground_lift(p) + z + 4.0)
	var w := Basis(Vector3(0, 0, 1), a)
	if hang > 0.0:                          # climbing: nose up along the body
		w = Basis(w.y, -0.9 * hang) * w
	light(v, "carapace_bug_%d" % frame, c, w, p.y + 0.2 + (0.5 if sin(a) < 0.0 else -0.5) * hang, SIZE, melt, 0.12)

func draw(v):
	for q in gone:
		_bug(v, q.p, float(q.z) + 14.0 * float(q.t), float(q.a), 0, clampf(float(q.t) / GONE_T, 0.05, 0.97))
	var mid := Vector2.ZERO
	for b in brood:
		if float(b.t) < 0.0:
			continue
		var late := 0.4 * float(int(float(b.t) * 10.0) % 2) if float(b.t) > LIFE - 1.0 else 0.0
		_bug(v, b.p, float(b.z), float(b.a), int(float(b.walk) * 14.0) % 2, late, clampf(float(b.z) / 8.0, 0.0, 1.0) if float(b.t) > OUT_T else 0.0)
		mid += b.p
		if int(b.slot) % 2 == 0:
			v.add_light(b.p, s.ground_lift(b.p) + 8.0, 40.0, m.col(), 0.7)

func tiles() -> Array:
	var a := tile(NAME, "melee", not brood.is_empty())
	if not brood.is_empty():
		a.count = str(brood.size())
	return [a]
