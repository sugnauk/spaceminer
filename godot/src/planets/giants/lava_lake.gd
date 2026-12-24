extends RefCounted
## The lava round a Volcano crab's den (giant_hunt.gd h.lake): a lake along the
## back of the field and pools at its sides. It burns whoever steps in it and
## throws them back to the bank; the crab wades through it, and can lie under
## it. Halfway through the fight it rises (flood). Bombs leave pools that burn
## for a while (pool), and it can run out over the ground (surge). Drawn by
## shaders/lava_lake.gdshader.

const SHADER := preload("res://shaders/lava_lake.gdshader")
const CELL := 8.0
const SPAN := 300.0               # world units from 0 to 1 of the mask
const BANK := -9.0                # the lava, under the ground beside it
const RISE := 62.0                # how far out over its shore it comes when it rises
const BURN := [0.075, 0.095, 0.105]      # of your health, each bite of it
const EVERY := 0.42               # s between bites
const POOLS := 16
const LAKES := [[0.5, 0.235, 0.285, 0.225], [0.085, 0.64, 0.078, 0.19], [0.915, 0.60, 0.082, 0.20], [0.735, 0.86, 0.045, 0.07]]

var h
var sc
var rng := RandomNumberGenerator.new()
var box: Rect2
var w := 0
var n := 0
var data := PackedByteArray()
var node: ColorRect
var mat: ShaderMaterial
var level := 0.0                  # how far it has risen, world units
var level_to := 0.0
var warm := 0.0
var pools: Array = []             # {p, r, t, life}
var waves: Array = []             # {p, t, k}
var surge := {}                   # {a, d, wide, x, long, k}
var rafts: Array = []             # {p, k, a, s, b}
var lamps: Array = []             # places in it that light what stands near
var wet := {}                     # {t}: while you are in it (as in ice_lake.gd)
var bite := 0.0
var burns := 0

func _init(hunt, at: Node):
	h = hunt
	sc = h.sc
	rng.seed = int(sc.contract.get("seed", 1)) ^ 0x1a7a
	box = (h.field as Rect2).grow(40.0)
	w = ceili(box.size.x / CELL)
	n = ceili(box.size.y / CELL)
	box.size = Vector2(w, n) * CELL
	data.resize(w * n)
	var nz := FastNoiseLite.new()
	nz.seed = int(sc.contract.get("seed", 1)) % 9973
	nz.frequency = 0.0052
	var f: Rect2 = h.field
	var keep: Array = [[h.camp, 190.0 + RISE], [h.camp + Vector2(120, 0), 100.0 + RISE], [h.camp + Vector2(0, 90), 130.0 + RISE]]
	for l in [h.signs, h.baits]:
		for x in l:
			keep.append([x.p, 74.0 + RISE])
	for x in h.slabs:
		keep.append([x.p, 58.0 + RISE])
	for y in range(n):
		for x in range(w):
			var p := box.position + Vector2(x + 0.5, y + 0.5) * CELL
			var best := -999.0
			for q in LAKES:
				var half := f.size * Vector2(q[2], q[3])
				var e := (p - f.position - f.size * Vector2(q[0], q[1])) / half
				best = maxf(best, (1.0 - pow(pow(absf(e.x), 2.6) + pow(absf(e.y), 2.6), 1.0 / 2.6)) * minf(half.x, half.y))
			best += 46.0 * nz.get_noise_2dv(p)
			for k in keep:
				best = minf(best, p.distance_to(k[0]) - float(k[1]))
			data[y * w + x] = int(clampf(0.5 + best / SPAN, 0.0, 1.0) * 255.0)
	var img := Image.create_from_data(w, n, false, Image.FORMAT_R8, data)
	node = ColorRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size = box.size
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("mask", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("size", box.size)
	mat.set_shader_parameter("span", SPAN)
	mat.set_shader_parameter("sun_col", sc.look.sun_col)
	mat.set_shader_parameter("amb", sc.look.amb_col * 1.6 + Color(0.16, 0.15, 0.16))
	node.material = mat
	at.add_child(node)
	for i in range(400):
		var p: Vector2 = f.position + f.size * Vector2(rng.randf(), rng.randf())
		if deep(p) > 46.0 and rafts.size() < 16 and not rafts.any(func(x): return (x.p as Vector2).distance_to(p) < 90.0):
			rafts.append({"p": p, "k": rng.randi() % 3, "a": rng.randf() * TAU, "s": rng.randf_range(0.6, 1.15), "b": rng.randf() * TAU})
		if deep(p) > 26.0 and lamps.size() < 26 and not lamps.any(func(x): return x.distance_to(p) < 150.0):
			lamps.append(p)

## How far p lies into the lava, world units; under 0 is dry ground.
func deep(p: Vector2) -> float:
	var q := (p - box.position) / CELL - Vector2(0.5, 0.5)
	var x := int(floorf(q.x))
	var y := int(floorf(q.y))
	if x < 0 or y < 0 or x >= w - 1 or y >= n - 1:
		return -99.0
	var u := q - Vector2(x, y)
	var i := y * w + x
	var v := lerpf(lerpf(data[i], data[i + 1], u.x), lerpf(data[i + w], data[i + w + 1], u.x), u.y)
	return (v / 255.0 - 0.5) * SPAN + level

## In the lake itself, not only in a pool a bomb left.
func on(p: Vector2) -> bool:
	return deep(p) > 0.0

## Is there fire underfoot?
func hole(p: Vector2) -> bool:
	return deep(p) > -2.0 or hot(p)

## In a bomb's pool, while it still burns.
func hot(p: Vector2) -> bool:
	for x in pools:
		if _heat(x) > 0.42 and p.distance_to(x.p) < float(x.r) - 6.0:
			return true
	return false

func _heat(x: Dictionary) -> float:
	return smoothstep(0.0, 0.16, float(x.t)) * (1.0 - smoothstep(0.66, 1.0, float(x.t) / float(x.life)))

func firm(p: Vector2, r: float) -> bool:
	return deep(p) < -r

## The nearest dry ground to p.
func edge(p: Vector2, _dir := Vector2.ZERO) -> Vector2:
	var best := INF
	var at: Vector2 = h.camp
	for k in range(32):
		var d := Vector2.from_angle(k * TAU / 32.0)
		for i in range(1, 60):
			var q := p + d * i * 10.0
			if deep(q) < -8.0 and (h.field as Rect2).has_point(q):
				if i * 10.0 < best and not sc.blocked(q, 6.0):
					best = i * 10.0
					at = q
				break
	return at

func rise(p: Vector2) -> float:
	return BANK * smoothstep(-1.0, 6.0, deep(p))

func drag(p: Vector2) -> float:
	return 0.35 if deep(p) > 0.0 else 1.0

## Something struck it: a ring runs out, and it tears open there.
func wave(p: Vector2, k: float):
	waves.append({"p": p, "t": 0.0, "k": k})
	if waves.size() > 12:
		waves.pop_front()
	for x in rafts:
		var d: Vector2 = x.p - p
		if d.length() < 260.0:
			x.v = (x.get("v", Vector2.ZERO) + d.normalized() * k * 80.0 * (1.0 - d.length() / 260.0)).limit_length(110.0)

func pool(p: Vector2, r: float, life: float):
	if on(p):
		wave(p, 0.7)
		return
	if pools.size() >= POOLS:
		pools.pop_front()
	pools.append({"p": p, "r": r, "t": 0.0, "life": life})

func flood(k: float):
	level_to = RISE * k

## Lava thrown up in the air at p. k: how big.
func burst(p: Vector2, k: float):
	sc.acts.seqs.append({"n": "vx_gb_crab_jet_", "k": 6, "p": p, "z": sc.site_lift(p) - 8.0, "a": rng.randf() * TAU, "sc": k, "t0": sc.t, "dur": 0.65 + 0.35 * k, "vz": 0.0, "loop": 0.0, "order": 10.0 * k})
	sc.acts._trim()
	wave(p, minf(1.2, k))

func step(dt: float):
	level = move_toward(level, level_to, dt * 15.0)
	warm = move_toward(warm, 1.0 if absf(level_to - level) > 1.0 else 0.0, dt * 0.9)
	for x in waves:
		x.t = float(x.t) + dt
	waves = waves.filter(func(x): return float(x.t) < 4.5)
	for x in pools:
		x.t = float(x.t) + dt
	pools = pools.filter(func(x): return float(x.t) < float(x.life))
	for x in rafts:
		var v: Vector2 = x.get("v", Vector2.ZERO)
		var to: Vector2 = x.p + (v + Vector2(5.0, 1.6)) * dt
		if deep(to + (v + Vector2(5, 1.6)).normalized() * 24.0) > 0.0:
			x.p = to
		else:
			x.v = -v * 0.4 - Vector2(12.0, 3.0)
			continue
		x.v = v * exp(-dt * 1.3)
	if sc.dead or sc.leaving or sc.pfly != null or dt <= 0.0 or h.hold():
		wet = {}
		return
	_you(dt)
	for a in sc.allies:
		if on(a.p):
			a.p += (edge(a.p) - a.p).limit_length(150.0 * dt)

func _you(dt: float):
	var pl: Dictionary = sc.player
	bite = maxf(0.0, bite - dt)
	var in_it := deep(pl.p) > 0.0
	if not in_it:
		wet = {}
	if not (in_it or hot(pl.p)) or float(pl.roll) > 0.0:
		return
	if in_it:                                        # out again, the short way
		if wet.is_empty():
			wet = {"t": 0.0}
			wave(pl.p, 0.4)
		pl.p += (edge(pl.p) - pl.p).limit_length(190.0 * dt)
	if bite > 0.0 or h.phase == "dead" or h.beast.st == "dying":
		return
	bite = EVERY
	burns += 1
	sc.hurt_player(sc.g.personal.max_hp() * float(h.by_tier(BURN)), pl.p, true)
	h.sound("vc_burn", -2.0)
	sc.acts.smoke(pl.p, h.ground(pl.p) + 12.0, 0.7)
	if burns == 1:
		sc.g.notify("That's lava. Keep off anything that glows", h.RED)

func place(vt: float):
	node.position = box.position - Vector2(0, sc.site_lift(h.field.get_center()) * vt)
	mat.set_shader_parameter("view_tan", vt)
	mat.set_shader_parameter("t", fmod(sc.t, 600.0))
	mat.set_shader_parameter("level", level / SPAN)
	mat.set_shader_parameter("warm", warm)
	var ps: PackedVector4Array = []
	for x in pools:
		var p: Vector2 = Vector2(x.p) - box.position
		ps.append(Vector4(p.x, p.y, float(x.r) * smoothstep(-0.05, 0.3, float(x.t)), _heat(x)))
	mat.set_shader_parameter("pools_n", ps.size())
	ps.resize(POOLS)
	mat.set_shader_parameter("pools", ps)
	var ws: PackedVector4Array = []
	for x in waves:
		var p: Vector2 = Vector2(x.p) - box.position
		ws.append(Vector4(p.x, p.y, x.t, x.k))
	mat.set_shader_parameter("waves_n", ws.size())
	ws.resize(12)
	mat.set_shader_parameter("waves", ws)
	if surge.is_empty():
		mat.set_shader_parameter("surge_k", Vector4.ZERO)
	else:
		var a: Vector2 = Vector2(surge.a) - box.position
		mat.set_shader_parameter("surge", Vector4(a.x, a.y, surge.d.x, surge.d.y))
		mat.set_shader_parameter("surge_k", Vector4(surge.wide, surge.x, surge.long, surge.k))

func draw(v):
	var z: float = sc.site_lift(h.field.get_center()) + BANK
	for x in rafts:
		if sc.visible_at(x.p, 60.0):
			v.put("vx_gb_crab_crust_%d" % int(x.k), x.p, float(x.a) + 0.05 * sin(sc.t * 0.5 + float(x.b)), float(x.s), Color(0, 0, 0, 1), z - 0.6 + 0.7 * sin(sc.t * 1.1 + float(x.b)), x.p.y - 40.0)
	var near: Array = lamps.filter(func(p): return sc.visible_at(p, 60.0))
	near.sort_custom(func(a, b): return a.distance_squared_to(sc.player.p) < b.distance_squared_to(sc.player.p))
	for i in range(mini(4, near.size())):
		v.add_light(near[i], z + 12.0, 190.0, Color(1.0, 0.42, 0.12), 0.75 + 0.10 * sin(sc.t * 2.1 + i * 2.0))
	for x in pools.slice(-4):
		if sc.visible_at(x.p, 60.0):
			v.add_light(x.p, z + 20.0, 90.0, Color(1.0, 0.45, 0.12), 0.8 * _heat(x))
