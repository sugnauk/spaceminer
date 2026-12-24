extends RefCounted
## Bridges of the outposts: a road that crosses water, lava or a crack is laid
## here piece by piece (models outpost_bridges.py), and what it crosses stays in
## view underneath. m.span says which tiles have a bridge over them and how high
## you stand there (surface_gen.gd elev() and _walk_step() ask it). Kinds:
##   pier    planks on piles, ropes and lamps      boats   planks over moored hulls
##   truss   yellow steel arch over the ice        iron    plates and chains over lava
##   timber  logs with a crossed rail        rope    slats on ropes, hung with creepers
##   brass   green plate, a brass balustrade with globe lamps
## track() lays rails, log slides and conveyors the same way (outpost_second.py).

const Gen := preload("res://src/planets/surface_gen.gd")
const Kit := preload("res://src/planets/towns/kit.gd")
const T := 24.0
const STEP := 48.0               # a piece along the road, world units (32 voxels)
const EDGE := 27.0               # its rails from the middle
const TOP := 24.0                # the walking side over the foot of the model
const HUMP := 0.25               # how far it stands over the bank, in levels
const LAMPS := {"pier": "#ffcf8a", "boats": "#ffcf8a", "truss": "#ffd890", "iron": "#ff7a2c", "timber": "#ffc27a", "rope": "#ffcf8a", "brass": "#ffe0a0"}
const DECKS := {"pier": 2, "boats": 2, "truss": 1, "iron": 2, "timber": 1, "rope": 2, "brass": 1}

## A road on level l along the points a (tiles) that bridges whatever lies
## lower or wet on its way. half: of the road on dry land.
static func bridge(m: Dictionary, kind: String, a: Array, l: int, half := 1.4):
	var c := Kit.curve(Kit.P(a))
	var low := func(q: Vector2) -> bool:
		var i := Gen.idx(int(q.x), int(q.y))
		return m.nat_pre[i] == Kit.WET or m.lv[i] < l
	# runs of the road that hang over something, joined where little lies between
	var runs: Array = []
	for i in range(c.size()):
		if low.call(c[i]) and not (int(m.surf[Gen.idx(int(c[i].x), int(c[i].y))]) == Gen.SURF_PAD):
			if not runs.is_empty() and i - runs[-1][1] < 14:
				runs[-1][1] = i
			else:
				runs.append([i, i])
	Kit.line(Kit.P(a), half, func(i):
		if m.nat_pre[i] != Kit.WET and m.lv[i] == l:
			Kit.surf(m, Kit.PLAZA).call(i))
	for r in runs:
		_lay(m, kind, c.slice(maxi(0, r[0] - 5), mini(c.size(), r[1] + 7)), l)

## A curve (tiles) cut into pieces of about `step` world units, all of one length.
static func _cut(c: PackedVector2Array, step: float) -> PackedVector2Array:
	var long := 0.0
	for i in range(1, c.size()):
		long += c[i].distance_to(c[i - 1]) * T
	var n := maxi(2, ceili(long / step))
	var at: PackedVector2Array = []
	var walked := 0.0
	var k := 1
	at.append(c[0] * T)
	for i in range(1, n + 1):
		var want := long * i / n
		while k < c.size() - 1 and walked + c[k].distance_to(c[k - 1]) * T < want:
			walked += c[k].distance_to(c[k - 1]) * T
			k += 1
		at.append(c[k - 1].lerp(c[k], clampf((want - walked) / maxf(0.01, c[k].distance_to(c[k - 1]) * T), 0.0, 1.0)) * T)
	return at

## Something that runs along the points a (tiles) piece by piece. On the ground
## (rails), or from level `from` to level `to` on trestles; `sc` its size, `n`
## frames at `fps`, moving towards the last point.
static func track(m: Dictionary, model: String, a: Array, more := {}):
	var sc := float(more.get("sc", 1.0))
	var at := _cut(Kit.curve(Kit.P(a)), STEP * sc)
	var n := at.size() - 1
	var high: bool = more.has("from")
	for i in range(n):
		var p := (at[i] + at[i + 1]) * 0.5
		var turn := (at[i + 1] - at[i]).angle()
		var back := absf(turn) > PI * 0.5
		if back:                               # models are lit from one side: never upside down
			turn = wrapf(turn + PI, -PI, PI)
		var k := {"model": model, "p": p, "a": turn, "sc": sc * 1.03, "order": 0.0 if high else -62.0}
		if more.has("n"):
			k.n = more.n
			k.fps = -float(more.fps) if back else float(more.fps)
		if not high:
			m.marks.append(k)
			m.bare.append(Rect2i(Gen.tile_of(p) - Vector2i(2, 2), Vector2i(5, 5)))
			continue
		var l := lerpf(more.from, more.to, (i + 0.5) / n)
		k.up = l
		m.marks.append(k)
		var box := Rect2(at[i], Vector2.ZERO).expand(at[i + 1]).grow(14.0 * sc)
		m.place["over"] = m.place.get("over", []) + [box]
		var t := Gen.tile_of(p)
		var tall: float = (l - m.lv[Gen.idx(clampi(t.x, 0, Gen.W - 1), clampi(t.y, 0, Gen.H - 1))]) * Gen.LEVEL_H     # voxels off the ground
		if tall < 26.0:
			m.solids.append(box.grow(-6.0 * sc))
		if tall > 5.0:
			var j := clampi(ceili(tall / 9.0) - 1, 0, 7)
			m.marks.append({"model": "vx_ob_leg_%d" % j, "p": p, "a": turn, "sc": 1.0, "up": l, "z": -9.0 * (j + 1) * Gen.VOX, "order": -2.0})
			m.solids.append(Rect2(p - Vector2(8, 8), Vector2(16, 16)))
		m.bare.append(Rect2i(t - Vector2i(2, 2), Vector2i(5, 5)))

## A standing wall round the corners in pts (tiles), one straight run from each to
## the next: pieces <model>_0.._2, `tower` on the corners listed in `at`. `gap`: the
## gate, [tile, half its width]; the run that crosses it stops on both sides.
static func wall(m: Dictionary, model: String, pts: Array, sc: float, tower: String, at: Array, gap: Array):
	var j := 0
	for i in range(pts.size()):
		var runs := [[pts[i], pts[(i + 1) % pts.size()]]]
		for e in [0, 1]:                       # a corner in the gateway draws back from it
			if (runs[0][e] as Vector2).distance_to(gap[0]) < gap[1]:
				runs[0][e] = gap[0] + Vector2(gap[1] * signf(runs[0][1 - e].x - gap[0].x), 0)
		for r in runs:
			var line := _cut(PackedVector2Array(r), STEP * sc)
			for k in range(line.size() - 1):
				var p := (line[k] + line[k + 1]) * 0.5
				var turn := wrapf((line[k + 1] - line[k]).angle(), -PI * 0.5, PI * 0.5)
				m.marks.append({"model": "%s_%d" % [model, [0, 1, 0, 2][j % 4]], "p": p, "a": turn, "sc": sc * 1.02})
				j += 1
				for q in range(4):             # small blocks along it, so a slanting wall isn't a wide one
					m.solids.append(Rect2(line[k].lerp(line[k + 1], (q + 0.5) / 4.0), Vector2.ZERO).grow(13.0 * sc))
				m.bare.append(Rect2i(Gen.tile_of(p) - Vector2i(2, 2), Vector2i(5, 5)))
	for i in at:
		Kit.mark(m, tower, pts[i].x, pts[i].y, Vector2(50, 46), sc, {"light": "#ffb35c", "r": 170.0, "high": 80.0, "e": 1.0})

static func _lay(m: Dictionary, kind: String, c: PackedVector2Array, l: int):
	var at := _cut(c, STEP)
	var n := at.size() - 1
	var up := l + HUMP
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var under := 9
	for i in range(n):
		var a := at[i]
		var b := at[i + 1]
		var p := (a + b) * 0.5
		var turn := (b - a).angle()
		if absf(turn) > PI * 0.5:              # models are lit from one side: never upside down
			turn = wrapf(turn + PI, -PI, PI)
		var across := Vector2.from_angle(turn).orthogonal()
		var sc := maxf(1.0, a.distance_to(b) / STEP) * 1.03
		m.marks.append({"model": "vx_ob_%s_deck%s" % [kind, "_v2" if i % 2 and DECKS[kind] > 1 else ""], "p": p, "a": turn, "sc": sc, "up": up, "z": -TOP * sc, "order": -62.0})
		for s in [-1.0, 1.0]:
			m.marks.append({"model": "vx_ob_%s_side_%d" % [kind, _side(kind, i if (b - a).dot(Vector2.from_angle(turn)) > 0.0 else n - 1 - i, n)], "p": p + across * EDGE * s, "a": turn, "sc": sc, "up": up})
		if i % 4 == 2:
			m.marks.append({"p": p, "light": LAMPS[kind], "r": 120.0, "high": 30.0, "e": 0.9, "up": up})
		for q in [a, b] if i == n - 1 else [a]:
			left.append(q - across * EDGE)
			right.append(q + across * EDGE)
		for j in range(5):
			for w in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				var t := Gen.tile_of(a.lerp(b, j / 4.0) + across * w * (EDGE - 5.0))
				var i2 := Gen.idx(t.x, t.y)
				var end := minf((Vector2(t) * T + Vector2(12, 12)).distance_to(at[0]), (Vector2(t) * T + Vector2(12, 12)).distance_to(at[n])) < T * 0.6
				if m.nat_pre[i2] == Kit.WET or m.lv[i2] < l or (m.lv[i2] == l and not end and m.surf[i2] != Gen.SURF_PAD):
					m.span[i2] = up
					under = mini(under, int(m.lv[i2]))
					if int(m.surf[i2]) in [Kit.PLAZA, Kit.PATH]:
						m.surf[i2] = Kit.G             # no road under the bridge
		m.bare.append(Rect2i(Gen.tile_of(p) - Vector2i(3, 3), Vector2i(7, 7)))
	for e in [[at[0], at[1] - at[0]], [at[n], at[n - 1] - at[n]]]:
		var out: Vector2 = (e[1] as Vector2).normalized()
		for s in [-1.0, 1.0]:
			var q: Vector2 = e[0] + out.orthogonal() * (EDGE + 5.0) * s
			m.marks.append({"model": "vx_ob_%s_gate" % kind, "p": q, "sc": 1.0, "up": float(l)})
			m.solids.append(Rect2(q - Vector2(6, 5), Vector2(12, 10)))
		m.marks.append({"p": e[0], "light": LAMPS[kind], "r": 130.0, "high": 40.0, "e": 1.0, "up": float(l)})
	m.bridges.append({"l": left, "r": right, "under": under})

## Which of its rails a piece gets: the truss climbs to its middle and down again.
static func _side(kind: String, i: int, n: int) -> int:
	match kind:
		"truss":
			return i if i < mini(4, n / 2) else (8 - (n - i) if n - i <= 4 else 8)
		"iron":
			return 0
	return i % 2
