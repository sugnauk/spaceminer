extends RefCounted
## The frozen lake of an Ice kraken's den (giant_hunt.gd h.lake): where there is
## ice, how cracked it is, and the holes. Only the kraken's own breath closes
## them, and a while of being left alone (kraken.gd again()). It also looks after
## whoever goes in: cold water hurts every second, you swim slowly, and climb
## out wherever you reach the edge. Drawn by shaders/ice_lake.gdshader; what
## swims below shows through it (`under`, `eyes`).

const SHADER := preload("res://shaders/ice_lake.gdshader")
const CELL := 6.0
const WATER_Z := -10.0            # the water in a hole, under the ice's own top
const SINK := 6.0                # how deep you are in it
const COLD := [0.045, 0.055, 0.06]       # of your health, each second in the water
const SWIM := 0.46                # of your own pace
const SPARE := 0.40               # once this much of the lake is open, holes come smaller
const DEEP := 26.0                # how far down what swims there is, for the shadow it throws

var h
var sc
var rng := RandomNumberGenerator.new()
var box: Rect2                    # the quad: the field and a little round it
var w := 0
var n := 0
var data := PackedByteArray()
var img: Image
var tex: ImageTexture
var node: ColorRect
var mat: ShaderMaterial
var dirty := false
var cells := 0                    # of lake
var open_n := 0                   # ... and of it open
var under: Array = []             # [from, to, thickness]
var eyes: Array = []              # [place, how bright, how big]
var rafts: Array = []             # {p, k, a, s}
var mercy := 4.0                  # s it will still leave you alone in the water (kraken.gd _order)
var cold := 0.35                  # s to the next bite of the cold
var wet := {}                     # {t, to, dir} while you are in the water
var falls := 0
var waves: Array = []             # {p, t, k}: what just struck it (ice_lake.gdshader wash, rings)
var growing: Array = []           # cracks still running: {p, r, k, t}

func _init(hunt, at: Node):
	h = hunt
	sc = h.sc
	rng.seed = int(sc.contract.get("seed", 1)) ^ 0x1ce
	box = (h.field as Rect2).grow(30.0)
	w = ceili(box.size.x / CELL)
	n = ceili(box.size.y / CELL)
	box.size = Vector2(w, n) * CELL
	data.resize(w * n * 4)
	var nz := FastNoiseLite.new()
	nz.seed = int(sc.contract.get("seed", 1)) % 9973
	nz.frequency = 0.0042
	var pic = sc.den_floor if sc.den_floor != null and not sc.den_floor.data.is_empty() else null      # the shape its picture has
	var c: Vector2 = h.field.position + h.field.size * Vector2(0.5, 0.455)
	var half: Vector2 = h.field.size * Vector2(0.475, 0.405)
	for y in range(n):
		for x in range(w):
			var p := box.position + Vector2(x + 0.5, y + 0.5) * CELL
			var q := (p - c) / half
			var r := pow(pow(absf(q.x), 3.0) + pow(absf(q.y), 3.0), 1.0 / 3.0)
			var k := clampf(0.5 + (1.0 + 0.16 * nz.get_noise_2dv(p) - r) * 4.2, 0.0, 1.0)
			if pic != null:
				k = pic.own(p)
			var i := (y * w + x) * 4
			data[i] = 255
			data[i + 1] = 0
			data[i + 2] = int(k * 255.0)
			data[i + 3] = 255
			cells += 1 if k >= 0.5 else 0
	img = Image.create_from_data(w, n, false, Image.FORMAT_RGBA8, data)
	tex = ImageTexture.create_from_image(img)
	node = ColorRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.size = box.size
	mat = ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("mask", tex)
	mat.set_shader_parameter("size", box.size)
	mat.set_shader_parameter("sun_dir", sc.look.sun_dir)
	mat.set_shader_parameter("sun_col", sc.look.sun_col)
	mat.set_shader_parameter("amb", sc.look.amb_col * 1.6 + Color(0.16, 0.18, 0.22))
	node.material = mat
	at.add_child(node)
	if pic != null:                             # over its picture, and under what grows on the ice
		at.move_child(node, pic.node.get_index() + 1)
		mat.set_shader_parameter("plate", pic.pic)
		mat.set_shader_parameter("plate_map", pic.pic_map)
		mat.set_shader_parameter("plate_at", Vector4(box.position.x - pic.origin.x, box.position.y - pic.origin.y, pic.size.x, pic.size.y))
		mat.set_shader_parameter("drawn", true)

func _i(p: Vector2) -> int:
	var q := (p - box.position) / CELL
	var x := int(q.x)
	var y := int(q.y)
	return -1 if q.x < 0.0 or q.y < 0.0 or x >= w or y >= n else (y * w + x) * 4

## On the lake, ice or not?
func on(p: Vector2) -> bool:
	var i := _i(p)
	return i >= 0 and data[i + 2] >= 128

## Open water at p?
func hole(p: Vector2) -> bool:
	var i := _i(p)
	return i >= 0 and data[i + 2] >= 128 and data[i] < 128

## Ice (or shore) all round p, r out?
func firm(p: Vector2, r: float) -> bool:
	for k in range(8):
		if hole(p + Vector2.from_angle(k * TAU / 8.0) * r):
			return false
	return not hole(p)

func open_share() -> float:
	return float(open_n) / maxf(1.0, cells)

## The nearest place to p on the lake, `clear` in from the shore.
func inside(p: Vector2, clear := 40.0) -> Vector2:
	var c: Vector2 = h.field.position + h.field.size * Vector2(0.5, 0.455)
	for _k in range(60):
		if on(p) and on(p + (p - c).normalized() * clear):
			return p
		p = p.move_toward(c, 22.0)
	return p

## Breaks a hole r across at p, ragged round its edge. The shore and the old
## thick floes hold (giant_hunt.gd rock). Gives back whether anything broke.
func open(p: Vector2, r: float, bits := true) -> bool:
	if open_share() > SPARE:
		r *= clampf(1.0 - (open_share() - SPARE) * 6.0, 0.0, 1.0)
	if r < 12.0:
		return false
	var ph := rng.randf() * TAU
	var broke := 0
	var out := r * 1.35 + CELL * 3.0
	for y in range(maxi(0, int((p.y - out - box.position.y) / CELL)), mini(n, int((p.y + out - box.position.y) / CELL) + 1)):
		for x in range(maxi(0, int((p.x - out - box.position.x) / CELL)), mini(w, int((p.x + out - box.position.x) / CELL) + 1)):
			var q := box.position + Vector2(x + 0.5, y + 0.5) * CELL
			var d := q - p
			var a := d.angle()
			var rr := r * (1.0 + 0.11 * sin(a * 3.0 + ph) + 0.08 * sin(a * 7.0 - ph * 2.0) + 0.05 * sin(a * 13.0 + ph))
			var i := (y * w + x) * 4
			if data[i + 2] < 128 or not h.rock(q, 2.0).is_empty():
				continue
			var was := data[i]
			var v := int(clampf(0.5 + (d.length() - rr) / (CELL * 3.0), 0.0, 1.0) * 255.0)
			if v < was:
				data[i] = v
				if was >= 128 and v < 128:
					broke += 1
			data[i + 1] = maxi(data[i + 1], int(clampf(1.35 - d.length() / (r * 1.35 + 14.0), 0.0, 1.0) * 200.0))
	open_n += broke
	dirty = true
	if broke > 0 and sc.meadow != null:                 # and the frost flowers that stood there
		sc.meadow.shatter(p, p, r * 0.98, Vector2.ZERO, true)
	if bits and broke > 12:
		for _k in range(clampi(int(broke * CELL * CELL / 3400.0), 1, 4)):
			rafts.append({"p": p + Vector2.from_angle(rng.randf() * TAU) * r * rng.randf_range(0.15, 0.62), "k": rng.randi() % 3, "a": rng.randf() * TAU, "s": rng.randf_range(0.6, 1.0), "b": rng.randf() * TAU})
		if rafts.size() > 34:
			rafts = rafts.slice(rafts.size() - 34)
	return broke > 6

## Thin new ice over whatever is open within r of p, full of cracks.
func freeze(p: Vector2, r: float):
	var c := Vector2.INF if wet.is_empty() else Vector2(sc.player.p)      # not round someone in the water
	for y in range(maxi(0, int((p.y - r - box.position.y) / CELL)), mini(n, int((p.y + r - box.position.y) / CELL) + 1)):
		for x in range(maxi(0, int((p.x - r - box.position.x) / CELL)), mini(w, int((p.x + r - box.position.x) / CELL) + 1)):
			var i := (y * w + x) * 4
			if data[i] == 255:
				continue
			var q := box.position + Vector2(x + 0.5, y + 0.5) * CELL
			if q.distance_to(p) > r or c != Vector2.INF and q.distance_to(c) < 70.0:
				continue
			open_n -= 1 if data[i] < 128 and data[i + 2] >= 128 else 0
			data[i] = 255
			data[i + 1] = maxi(data[i + 1], 150)
			dirty = true
	rafts = rafts.filter(func(x): return hole(x.p))

## A long hole: what an arm leaves where it came down.
func open_line(a: Vector2, b: Vector2, r: float) -> bool:
	var l := a.distance_to(b)
	var c := maxi(1, int(l / (r * 0.95)))
	var any := false
	for i in range(c + 1):
		var q := a.lerp(b, float(i) / c) + (b - a).normalized().orthogonal() * rng.randf_range(-0.22, 0.22) * r
		any = open(q, r * rng.randf_range(0.82, 1.1), i % 2 == 0) or any
	return any

## Splits the ice round p without breaking it. Cracks run out from there.
func crack(p: Vector2, r: float, k: float):
	_split(p, r * 0.45, k)
	growing.append({"p": p, "r": r, "k": k, "t": 0.0})

func _split(p: Vector2, r: float, k: float):
	for y in range(maxi(0, int((p.y - r - box.position.y) / CELL)), mini(n, int((p.y + r - box.position.y) / CELL) + 1)):
		for x in range(maxi(0, int((p.x - r - box.position.x) / CELL)), mini(w, int((p.x + r - box.position.x) / CELL) + 1)):
			var q := box.position + Vector2(x + 0.5, y + 0.5) * CELL
			var i := (y * w + x) * 4
			data[i + 1] = maxi(data[i + 1], int(clampf((1.0 - q.distance_to(p) / r) * 1.4, 0.0, 1.0) * k * 255.0))
	dirty = true

## The nearest place to climb out from p, rather that way (dir) if you say so:
## pushing on across a hole takes you over it, not back where you fell in.
func edge(p: Vector2, dir := Vector2.ZERO) -> Vector2:
	var best := INF
	var at := p
	for k in range(24):
		var d := Vector2.from_angle(k * TAU / 24.0)
		for i in range(1, 60):
			var q := p + d * i * 7.0
			if not hole(q) and not hole(q + d * 9.0):
				var s := i * 7.0 * (1.0 - 0.45 * d.dot(dir)) + maxf(0.0, -d.dot(dir)) * 160.0 + (400.0 if h.beast.blocks(q + d * 9.0) else 0.0)
				if s < best:
					best = s
					at = q + d * 9.0
				break
	return at

func rise(p: Vector2) -> float:
	if not hole(p):
		return 0.0
	if not wet.is_empty() and p == sc.player.p or sc.allies.any(func(a): return float(a.get("wet", -1.0)) >= 0.0 and a.p == p):
		return WATER_Z - SINK                          # in it up to the chest
	return WATER_Z

## Your pace at p, of your own. In the water you only choose which edge to
## make for (_you), or walking one way would hold you there against it.
func drag(p: Vector2) -> float:
	if not wet.is_empty() and p.distance_to(sc.player.p) < 1.0:
		return 0.0
	return SWIM if hole(p) else 1.0

## Something struck the lake: rings on the water, water run out over the ice
## round it, whatever floats there thrown about. k under 0 is a blow on dry ice.
func wave(p: Vector2, k: float):
	waves.append({"p": p, "t": 0.0, "k": k})
	if absf(k) >= 0.5 and sc.meadow != null:
		sc.meadow.press(p, p, 46.0 * minf(2.2, absf(k)), 0.9)
	if waves.size() > 12:
		var weak := 0
		for i in range(waves.size() - 1):
			if absf(waves[i].k) * exp(-waves[i].t) < absf(waves[weak].k) * exp(-waves[weak].t):
				weak = i
		waves.remove_at(weak)
	for x in rafts:
		var d: Vector2 = x.p - p
		if d.length() < 230.0:
			x.v = (x.get("v", Vector2.ZERO) + d.normalized() * absf(k) * 90.0 * (1.0 - d.length() / 230.0)).limit_length(120.0)
			x.rock = minf(1.6, float(x.get("rock", 0.0)) + absf(k) * (1.0 - d.length() / 230.0))

func _drift(dt: float):
	for x in waves:
		x.t = float(x.t) + dt
	waves = waves.filter(func(x): return float(x.t) < (6.0 if float(x.k) >= 0.5 else 2.5))
	for x in growing:
		var was := int(float(x.t) * 14.0)
		x.t = float(x.t) + dt
		if int(float(x.t) * 14.0) > was:
			_split(x.p, float(x.r) * minf(1.0, 0.45 + float(x.t) * 1.8), float(x.k))
	growing = growing.filter(func(x): return float(x.t) < 0.32)
	for x in rafts:
		x.rock = move_toward(float(x.get("rock", 0.0)), 0.0, dt * 0.5)
		var v: Vector2 = x.get("v", Vector2.ZERO)
		if v.length() > 1.0:
			var to: Vector2 = x.p + v * dt
			if hole(to + v.normalized() * 14.0):
				x.p = to
				x.a = float(x.a) + v.x * dt * 0.012
				x.v = v * exp(-dt * 1.5)
			else:                                      # it knocks on the edge
				x.v = -v * 0.35

func step(dt: float):
	_drift(dt)
	if dirty:
		dirty = false
		img.set_data(w, n, false, Image.FORMAT_RGBA8, data)
		tex.update(img)
	for x in rafts:
		if sc.player.p.distance_to(x.p) < 30.0 and not wet.is_empty():
			x.p += (x.p - sc.player.p).normalized() * 20.0 * dt
	if sc.dead or sc.leaving or sc.pfly != null or dt <= 0.0:
		wet = {}
		return
	_you(dt)
	for a in sc.allies:
		if not hole(a.p):
			a.wet = -1.0
			continue
		var to := edge(a.p)
		if float(a.get("wet", -1.0)) < 0.0:
			a.wet = 0.0
			splash(a.p, 0.8)
		a.wet = float(a.wet) + dt
		a.p += (to - a.p).limit_length(70.0 * dt)
		if fmod(float(a.wet), 1.0) < dt:
			sc.hurt_ally(a, 5.0, a.p)

func _you(dt: float):
	var pl: Dictionary = sc.player
	if not hole(pl.p):
		cold = move_toward(cold, 0.35, dt * 0.2)
		mercy = minf(4.0, mercy + dt * 0.4)
		if not wet.is_empty():
			wet = {}
			h.sound("krak_drip", -6.0)
			sc.acts.smoke(pl.p, h.ground(pl.p) + 14.0, 0.7)
		return
	if float(pl.roll) > 0.0 and wet.is_empty():      # a roll carries you over a gap
		return
	if wet.is_empty():
		falls += 1
		wet = {"t": 0.0, "to": pl.p, "dir": Vector2.INF}
		pl.roll = 0.0
		splash(pl.p, 1.0)
		if falls == 1:
			sc.g.notify("You're through the ice. Swim for the edge: the cold hurts every second", Color("#7fe6ff"))
	wet.t = float(wet.t) + dt
	mercy = maxf(0.0, mercy - dt)
	cold -= dt
	if cold <= 0.0 and h.phase != "dead" and h.beast.st != "dying":
		cold = 1.0
		sc.hurt_player(sc.g.personal.max_hp() * float(h.by_tier(COLD)), pl.p, true)
	# the water carries you to the nearest edge, or one more the way you push,
	# and you haul yourself out there. It keeps to that one until you push another way.
	var dir: Vector2 = sc.g.controls.move_vector() if sc.bot == null else sc.bot.move_dir
	if wet.dir == Vector2.INF or dir.distance_to(wet.dir) > 0.6 or hole(wet.to):
		wet.dir = dir
		wet.to = edge(pl.p, dir)
	var to: Vector2 = wet.to
	pl.p += (to - pl.p).limit_length(minf(150.0, 40.0 + float(wet.t) * 40.0) * dt)

func splash(p: Vector2, k := 1.0, quiet := false):
	sc.acts.seqs.append({"n": "vx_gb_krak_spray_", "k": 5, "p": p, "z": sc.site_lift(p) - 8.0, "a": rng.randf() * TAU, "sc": k, "t0": sc.t, "dur": 0.55 + 0.25 * k, "vz": 0.0, "loop": 0.0, "order": 6.0})
	sc.acts._trim()
	wave(p, k)
	if not quiet:
		h.sound("krak_splash", -5.0 + 4.0 * minf(k, 1.6))

## A wall of water thrown up where something big comes through.
func burst(p: Vector2, k: float):
	sc.acts.seqs.append({"n": "vx_gb_krak_jet_", "k": 6, "p": p, "z": sc.site_lift(p) - 10.0, "a": rng.randf() * TAU, "sc": k * 1.5, "t0": sc.t, "dur": 0.75 + 0.25 * k, "vz": 0.0, "loop": 0.0, "order": 12.0 * k})
	sc.acts._trim()

func place(vt: float):
	node.position = box.position - Vector2(0, sc.site_lift(h.field.get_center()) * vt)
	mat.set_shader_parameter("view_tan", vt)
	mat.set_shader_parameter("t", fmod(sc.t, 600.0))
	if sc.den_floor != null:
		mat.set_shader_parameter("tone", sc.den_floor.tone())
	var a: PackedVector4Array = []
	var r := PackedFloat32Array()
	var off := Vector2(0, DEEP * vt) - box.position
	for x in under:
		if a.size() < 10:
			var p: Vector2 = x[0] + off
			var q: Vector2 = x[1] + off
			a.append(Vector4(p.x, p.y, q.x, q.y))
			r.append(x[2])
	mat.set_shader_parameter("under_n", a.size())
	while a.size() < 10:
		a.append(Vector4.ZERO)
		r.append(0.0)
	mat.set_shader_parameter("under", a)
	mat.set_shader_parameter("under_r", r)
	var ws: PackedVector4Array = []
	for x in waves:
		var p: Vector2 = Vector2(x.p) - box.position
		ws.append(Vector4(p.x, p.y, x.t, x.k))
	mat.set_shader_parameter("waves_n", ws.size())
	while ws.size() < 12:
		ws.append(Vector4.ZERO)
	mat.set_shader_parameter("waves", ws)
	var e: PackedVector4Array = []
	for x in eyes:
		if e.size() < 2:
			var p: Vector2 = x[0] + off
			e.append(Vector4(p.x, p.y, x[1], x[2]))
	while e.size() < 2:
		e.append(Vector4.ZERO)
	mat.set_shader_parameter("eyes", e)

func draw(v):
	var z: float = sc.site_lift(h.field.get_center()) + WATER_Z
	for x in rafts:
		if sc.visible_at(x.p, 50.0):
			v.put("vx_gb_krak_raft_%d" % int(x.k), x.p, float(x.a) + (0.05 + 0.10 * float(x.get("rock", 0.0))) * sin(sc.t * 0.7 + float(x.b)), float(x.s), Color(0, 0, 0, 1), z - 1.0 + 0.9 * sin(sc.t * 1.6 + float(x.b)) + 7.0 * float(x.get("rock", 0.0)) * sin(sc.t * 6.5 + float(x.b)), x.p.y - 26.0)
	for who in ([sc.player] if not wet.is_empty() else []) + sc.allies.filter(func(a): return float(a.get("wet", -1.0)) >= 0.0):
		v.put("vx_gb_krak_wade_%d" % (int(sc.t * 5.0) % 3), who.p + Vector2(0, 1), 0.0, 1.0, Color(0, 0, 0, 1), z, who.p.y + 3.0)
