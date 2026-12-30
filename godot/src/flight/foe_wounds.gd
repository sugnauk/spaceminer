extends RefCounted
## What your shots do to the ships you fight, where everybody can see it.
## Reached as g.fwounds. Looks and sound only: nothing here changes damage,
## and nothing is saved.
##
##  * A ship loses its hull in stages (SMALL, BIG: at this share of its hull,
##    a hole this wide). Each stage tears a real hole in its own voxels where
##    you last hit it (art/hull_marks.gd does the cutting: on a worker, or in a
##    browser, which has one thread, ROWS rows a frame), with
##    a burst of fire and scraps, and the piece that was there drifts off
##    (piece(): its own voxels).
##  * From BURNS on the holes burn, and it trails smoke.
##  * combat.player_damage() calls touch() for everything that is yours: guns,
##    missiles, turrets and abilities. combat_fx.landed() says where (at()).
##  * combat_view.gd and blasts.gd draw a hull by way of worn().
##
## A cut hull is a texture of its own, so only MAX_CUT ships have one at a
## time, and none bigger than MAX_CELLS (web_memory in docs/SYSTEMS.md). The
## others still burn and smoke.

const HullMarks := preload("res://src/art/hull_marks.gd")
const Packed := preload("res://src/art/packed_tex.gd")
const Energy := preload("res://src/art/energy.gd")
const Parts := preload("res://src/art/ship_parts.gd")

const SMALL := [[0.8, 0.1], [0.5, 0.15], [0.25, 0.22]]
const BIG := [[0.88, 0.055], [0.72, 0.07], [0.55, 0.085], [0.38, 0.1], [0.2, 0.13]]
const BIG_SIZES := ["medium", "heavy", "capital"]
const BURNS := 0.55
const MAX_CUT := 6
const MAX_CELLS := 3000000
const LINGER := 4.0             # seconds a hull is kept after its ship has gone (it burns before it breaks)
const FAR := 1600.0
const PUFF_T := 1.3
const PUFF_GAP := 0.09
const MAX_PUFFS := 60
const PIECE_T := 3.2
const MAX_PIECES := 8
const TAG := "~w"
const ROWS := 8

var g
var ships := {}                  # warship id -> {s, n, at, list, body, name, cut, want, gone, puff}
var marks                        # reads hulls' voxels (its src is shared by ships of one model)
var threads := OS.has_feature("threads")
var job := {}                    # {id, ship, body, n, out; in parts: id -1, list, i, y} while a hull is being cut
var puffs: Array = []            # {p, v, t, r}
var pieces: Array = []           # {p, v, a, av, t, name, sc}
var rng := RandomNumberGenerator.new()
var made := 0
var stats := {"holes": 0, "cut": 0}

func _init(game):
	g = game
	rng.seed = 9203
	marks = HullMarks.new(g)

func clear():
	if not job.is_empty() and int(job.id) >= 0:
		WorkerThreadPool.wait_for_task_completion(int(job.id))
	job = {}
	for id in ships.keys():
		_drop(id)
	marks.src.clear()
	puffs.clear()
	for p in pieces:
		if not p.get("shared", false):
			_forget(str(p.name))
	pieces.clear()

## Your damage got to ship s (combat.player_damage).
func touch(s: Dictionary):
	var id := int(s.get("id", -1))
	if id < 0 or s.has("hit_as") or s.has("deep") or ships.has(id):
		return
	ships[id] = {"s": s, "n": 0, "at": null, "list": [], "body": "", "name": "", "cut": 0, "gone": 0.0, "puff": 0.0}

## Where on its hull the last shot landed, in the hull's own frame, -1..1.
func at(s: Dictionary, p: Vector2):
	var e = ships.get(int(s.get("id", -1)))
	if e != null:
		var h: Vector2 = g.dogfight.half(s)
		var q: Vector2 = (p - s.p).rotated(-float(s.get("a", 0.0))) / h.max(Vector2.ONE)
		e.at = q.clamp(Vector2(-0.85, -0.85), Vector2(0.85, 0.85))

func stages(s: Dictionary) -> Array:
	return BIG if g.dogfight.size_of(s) in BIG_SIZES else SMALL

func left(s: Dictionary) -> float:
	return clampf(float(s.hp) / maxf(1.0, g.combat.hp_cap(s)), 0.0, 1.0)

## The model to draw hull model `body` of ship s with: its torn copy, if it has one.
func worn(s: Dictionary, body: String) -> String:
	var e = ships.get(int(s.get("id", -1)))
	return str(e.name) if e != null and str(e.name) != "" and str(e.body) == body else body

## Its torn copy, whatever it was cut from, "" for none (blasts.gd: it burns before it breaks).
func torn(s: Dictionary) -> String:
	var e = ships.get(int(s.get("id", -1)))
	return str(e.name) if e != null else ""

## The same as worn() for ship_parts.gd (a state's "skin"), null for a whole ship.
func skin(s: Dictionary):
	var e = ships.get(int(s.get("id", -1)))
	return null if e == null or str(e.name) == "" else func(_v, body: String) -> String: return worn(s, body)

# ------------------------------------------------------------------ step

func step(dt: float):
	_take()
	for id in ships.keys():
		var e: Dictionary = ships[id]
		var s: Dictionary = e.s
		if g.combat.find(g.S.worlds[int(g.S.current)], id).is_empty():
			e.gone = float(e.gone) + dt
			if float(e.gone) > LINGER:
				_drop(id)
			continue
		if s.p.distance_squared_to(g.S.player) > FAR * FAR:
			_drop(id)
			continue
		var st := stages(s)
		var k := left(s)
		while int(e.n) < st.size() and k <= float(st[int(e.n)][0]):
			_tear(e, float(st[int(e.n)][1]))
			e.n = int(e.n) + 1
		if k <= BURNS and not e.list.is_empty():
			e.puff = float(e.puff) - dt
			if float(e.puff) <= 0.0 and puffs.size() < MAX_PUFFS:
				e.puff = PUFF_GAP
				var w: Dictionary = e.list[rng.randi() % e.list.size()]
				puffs.append({"p": spot(s, w), "v": g.dogfight.vel(s) * 0.25 + Vector2.from_angle(rng.randf() * TAU) * 9.0, "t": 0.0,
					"r": clampf(g.dogfight.half(s).y * 0.24, 4.0, 13.0)})
	for p in puffs:
		p.t = float(p.t) + dt
		p.p += (p.v as Vector2) * dt
	puffs = puffs.filter(func(p): return float(p.t) < PUFF_T)
	for p in pieces:
		p.t = float(p.t) + dt
		p.p += (p.v as Vector2) * dt
		p.a = float(p.a) + float(p.av) * dt
		if float(p.t) >= PIECE_T and not p.get("shared", false):
			_forget(str(p.name))
	pieces = pieces.filter(func(p): return float(p.t) < PIECE_T)
	_next()

## A stage of its hull is gone: a hole, and what came out of it.
func _tear(e: Dictionary, r: float):
	var s: Dictionary = e.s
	var at_: Vector2 = e.at if e.at != null else Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.6, 0.6))
	# not into the hole that is there already
	for w in e.list:
		if at_.distance_to(Vector2(w.x, w.y)) < 0.35:
			at_ = (at_ + Vector2.from_angle(rng.randf() * TAU) * 0.45).clamp(Vector2(-0.85, -0.85), Vector2(0.85, 0.85))
	e.list.append({"x": at_.x, "y": at_.y, "r": r, "s": rng.randi() % 100000})
	stats.holes = int(stats.holes) + 1
	if g.smoke or not g.blasts.ready():
		return
	var p := spot(s, e.list[-1])
	var h: Vector2 = g.dogfight.half(s)
	var big := sqrt(h.x * h.y) * r * 6.0          # about as wide as the hole
	var v: Vector2 = g.dogfight.vel(s)
	g.blasts.add(p, clampf(big, 9.0, 34.0), 0.0, 14.0, "pop" if e.list.size() == 1 else "ball", v * 0.6)
	g.blasts.scraps(p, clampf(big, 9.0, 30.0), 5 + 3 * e.list.size())
	g.audio.play("explode", p, -9.0)
	g.shake(clampf(big / 22.0, 0.5, 1.6))

## A part of ship s comes off (foe_parts.gd): its own voxels, and a turret that
## is a model of its own whole. The hole burns from then on.
func shear(s: Dictionary, part: Dictionary, r: float):
	touch(s)
	var e = ships.get(int(s.get("id", -1)))
	if e == null:
		return
	var w := {"x": clampf(float(part.x), -0.9, 0.9), "y": clampf(float(part.y), -0.8, 0.8), "r": r, "s": rng.randi() % 100000, "hot": true, "z": float(part.z)}
	e.list.append(w)
	if g.smoke or not g.blasts.ready():
		return
	var p := spot(s, w)
	var h: Vector2 = g.dogfight.half(s)
	var big := sqrt(h.x * h.y) * r * 6.0
	g.blasts.add(p, clampf(big, 14.0, 34.0), 0.0, float(part.z), "ball", g.dogfight.vel(s) * 0.6)
	g.blasts.scraps(p, clampf(big, 12.0, 34.0), 14)
	g.audio.play("explode", p, -5.0)
	g.shake(clampf(big / 16.0, 1.0, 2.4))
	if int(part.works) < 0:
		return
	var v = g.vworld.layer
	var hull: Array = g.combat_view.hull_of(v, s)
	var tur: Dictionary = Parts.works(v, str(hull[0]))[int(part.works)]
	var out: Vector2 = (p - s.p).normalized() if absf(float(part.y)) > 0.1 else Vector2.from_angle(float(s.a) + PI * (0.5 if rng.randf() < 0.5 else -0.5))
	pieces.append({"p": p, "v": g.dogfight.vel(s) * 0.5 + out.rotated(rng.randf_range(-0.4, 0.4)) * rng.randf_range(40.0, 60.0), "a": float(s.a),
		"av": rng.randf_range(1.2, 2.8) * (1.0 if rng.randf() < 0.5 else -1.0), "t": 0.0, "name": str(tur.model), "shared": true, "z": float(part.z), "sc": float(hull[1])})

## Where a hole is in the world.
func spot(s: Dictionary, w: Dictionary) -> Vector2:
	return s.p + (Vector2(w.x, w.y) * g.dogfight.half(s)).rotated(float(s.get("a", 0.0)))

# --------------------------------------------------------------- cutting

func _drop(id: int):
	var e: Dictionary = ships[id]
	_forget(str(e.name))
	ships.erase(id)
	for b in marks.src.keys():
		if str(job.get("body", "")) != b and not ships.values().any(func(x): return str(x.body) == b):
			marks.src.erase(b)

func _forget(name: String):
	if name != "" and g.get("vworld") != null and g.vworld.get("layer") != null:
		g.vworld.layer.sprites.erase(name)

## The hull model a ship's holes are cut into: without the parts that move.
func _body(s: Dictionary) -> String:
	var v = g.vworld.layer
	var nm := str(g.combat_view.hull_of(v, s)[0])
	return Parts.body_of(v, nm) if nm == g.combat_view.styled(v, s) else nm      # only a fleet's own are drawn in parts

## Begin on the next hull with a hole that isn't cut yet.
func _next():
	if not job.is_empty() or g.smoke or g.get("vworld") == null or g.vworld.get("layer") == null or not g.blasts.ready():
		return
	var cut := ships.values().filter(func(x): return str(x.body) != "").size()
	for id in ships:
		var e: Dictionary = ships[id]
		if int(e.cut) >= e.list.size() or float(e.gone) > 0.0:
			continue
		if str(e.body) == "":
			if cut >= MAX_CUT:
				e.cut = e.list.size()
				continue
			var b := _body(e.s)
			var m = g.vworld.layer.sprite(b) if b != "" else null
			if m == null or int(m.w) * int(m.h) * (1 + int(m.get("depth", 0))) > MAX_CELLS or not marks.ready(b):
				e.cut = e.list.size()
				continue
			e.body = b
		var from: Dictionary = marks.src[str(e.body)]
		var list: Array = e.list.duplicate(true)
		if not threads:
			job = {"id": -1, "ship": id, "body": str(e.body), "n": list.size(), "list": list, "i": 0, "y": -1,
				"out": {"w": from.w, "h": from.h, "d": from.d, "px": (from.px as PackedByteArray).duplicate()}}
			return
		var out := {"px": PackedByteArray()}
		job = {"ship": id, "body": str(e.body), "n": list.size(), "out": out,
			"id": WorkerThreadPool.add_task(func(): out.px = carve(from, list), false, "foe wounds")}
		return

static func carve(q: Dictionary, list: Array) -> PackedByteArray:
	var got := {"w": q.w, "h": q.h, "d": q.d, "px": (q.px as PackedByteArray).duplicate()}
	var wide := sqrt(float(q.w) * float(q.h))
	for w in list:
		var c := HullMarks.cells(q, w)
		HullMarks.hole(got, c, HullMarks.top(q, c.x, c.y) - 1, wide * float(w.r), int(w.s), true)
	return got.px

## The next ROWS rows of the job, true once every hole is through.
func _part() -> bool:
	var q = marks.src.get(str(job.body))
	if q == null or int(job.i) >= job.list.size():
		return true
	var w: Dictionary = job.list[int(job.i)]
	var c := HullMarks.cells(q, w)
	var r := sqrt(float(q.w) * float(q.h)) * float(w.r)
	var reach := int(r * 1.9) + 1
	var y := maxi(int(job.y), maxi(0, c.y - reach))
	HullMarks.hole(job.out, c, HullMarks.top(q, c.x, c.y) - 1, r, int(w.s), true, y, y + ROWS)
	job.y = y + ROWS
	if int(job.y) > c.y + reach:
		job.i = int(job.i) + 1
		job.y = -1
	return false

func _take():
	if job.is_empty():
		return
	if int(job.id) < 0:
		if not _part():
			return
	elif not WorkerThreadPool.is_task_completed(int(job.id)):
		return
	else:
		WorkerThreadPool.wait_for_task_completion(int(job.id))
	var j := job
	job = {}
	var e = ships.get(int(j.ship))
	var q = marks.src.get(str(j.body))
	if e == null or q == null:
		return
	var v = g.vworld.layer
	var im := Image.create_from_data(int(q.w) * (1 + int(q.d)), int(q.h), false, Image.FORMAT_RGBA8, j.out.px)
	var m: Dictionary = (v.sprite(str(j.body)) as Dictionary).duplicate()
	m.tex = Packed.of(im, int(q.w), int(q.h), int(q.d))
	e.name = "%s%s%d" % [str(j.body), TAG, int(j.ship)]
	v.sprites[str(e.name)] = m
	for i in range(int(e.cut), int(j.n)):
		_throw(e, q, m, i)
	e.cut = int(j.n)
	stats.cut = int(stats.cut) + 1

## What was in hole i of ship e flies off.
func _throw(e: Dictionary, q: Dictionary, like: Dictionary, i: int):
	var s: Dictionary = e.s
	var w: Dictionary = e.list[i]
	var p := spot(s, w)
	if pieces.size() >= MAX_PIECES or not g.drawer.visible(p, 60.0):
		return
	var cut := piece(q, w)
	if cut.is_empty():
		return
	var m := like.duplicate()
	m.w = cut.im.get_height()
	m.h = m.w
	m.tex = Packed.of(cut.im, int(m.w), int(m.h), int(q.d))
	made += 1
	var nm := "%s%sp%d" % [str(e.body), TAG, made]
	g.vworld.layer.sprites[nm] = m
	var out: Vector2 = (p - s.p).normalized() if p.distance_squared_to(s.p) > 1.0 else Vector2.RIGHT
	pieces.append({"p": p + out * 3.0, "v": g.dogfight.vel(s) * 0.5 + out.rotated(rng.randf_range(-0.7, 0.7)) * rng.randf_range(28.0, 55.0),
		"a": float(s.get("a", 0.0)), "av": rng.randf_range(0.8, 2.6) * (1.0 if rng.randf() < 0.5 else -1.0), "t": 0.0, "name": nm,
		"sc": float(g.combat_view.hull_of(g.vworld.layer, s)[1])})

## The hull's own voxels where hole w goes, as a small square model with a
## torn, hot edge. {} if there is nothing there.
static func piece(q: Dictionary, w: Dictionary) -> Dictionary:
	var c := HullMarks.cells(q, w)
	var r := maxf(4.0, sqrt(float(q.w) * float(q.h)) * float(w.r) * 0.85)
	var n := int(r * 1.3) * 2 + 2
	var W := int(q.w)
	var D := int(q.d)
	var row := W * (1 + D) * 4
	var low := maxi(0, HullMarks.top(q, c.x, c.y) - int(r * 0.9))
	var no := FastNoiseLite.new()
	no.seed = int(w.s) + 7
	no.frequency = 0.12
	var px := PackedByteArray()
	px.resize(n * n * (1 + D) * 4)
	var any := false
	for y in range(n):
		for x in range(n):
			var hx := c.x + x - n / 2
			var hy := c.y + y - n / 2
			if hx < 0 or hy < 0 or hx >= W or hy >= int(q.h):
				continue
			var i0 := hy * row + hx * 4
			var far := Vector2(x - n / 2, y - n / 2).length() / r + 0.55 * no.get_noise_2d(x, y)
			if far > 1.0 or q.px[i0 + 3] < 128 or int(q.px[i0]) <= low:
				continue
			var o0 := (y * n * (1 + D) + x) * 4
			for k in range(4):
				px[o0 + k] = q.px[i0 + k]
			for z in range(low, mini(D, int(q.px[i0]))):
				var i := i0 + W * (1 + z) * 4
				if q.px[i + 3] < 128:
					continue
				var o := o0 + n * (1 + z) * 4
				px[o] = q.px[i] if far < 0.86 else (HullMarks.SOOT if (x + y + z) % 5 else HullMarks.GLOW[2])
				px[o + 3] = 255
			if far >= 0.86:
				px[o0 + 1] = px[o0 + n * int(q.px[i0]) * 4]      # its top colour in the data map
			any = true
	return {"im": Image.create_from_data(n * (1 + D), n, false, Image.FORMAT_RGBA8, px)} if any else {}

# --------------------------------------------------------------- drawing

## Fires, smoke and loose pieces (from combat_view.draw_voxel).
func draw_voxel(v):
	if not g.strikes.on():
		return
	var t: float = g.time
	for p in puffs:
		if g.drawer.visible(p.p, 40.0):
			var u := float(p.t) / PUFF_T
			Energy.puff(v, p.p, 0.42 + 0.55 * u, float(p.r) * (0.6 + 0.9 * u) / 12.0, Energy.NONE, 6.0, p.p.y - 40.0)
	for p in pieces:
		if g.drawer.visible(p.p, 60.0) and v.has_sprite(str(p.name)):
			v.put(str(p.name), p.p, float(p.a), float(p.sc) * clampf((PIECE_T - float(p.t)) * 1.5, 0.0, 1.0), Color(0, 0, 0, 1), float(p.get("z", 10.0)))
	for id in ships:
		var e: Dictionary = ships[id]
		var s: Dictionary = e.s
		if e.list.is_empty() or float(e.gone) > 0.0 or not g.drawer.visible(s.p, 160.0):
			continue
		if g.foeab.hidden(s):
			continue
		var half: Vector2 = g.dogfight.half(s)
		var low := left(s) <= BURNS
		var hot := maxf(0.0, 1.0 - left(s) / BURNS)
		for i in range(e.list.size()):
			var w: Dictionary = e.list[i]
			if not low and not w.get("hot", false):
				continue
			var q := spot(s, w)
			var sc := clampf(sqrt(half.x * half.y) * float(w.r) / 10.5, 0.24, 0.95) * (0.7 + 0.5 * hot) * (0.88 + 0.12 * sin(t * 5.0 + i))
			g.blasts.flame(v, q, t + i * 0.23 + id * 0.1, sc, i * 1.9, float(w.get("z", 9.0)), s.p.y + half.x + 2.0)
			if i == e.list.size() - 1:
				v.add_light(q, 16.0, 50.0 + 130.0 * sc, Color(1.0, 0.5, 0.18), 1.2)
