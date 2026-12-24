extends RefCounted
## Life far off in the sky (background.gd draws it over the giant and the
## moon): ships and convoys crossing on their own business, jump flashes, a
## battle over the horizon where there is a war on, and a comet. Specks and
## sparks a few pixels big: nothing here can be reached, and nothing in play
## looks like it.

const MOST := 7                 # ships in the sky at once

var g
var bg
var row: Dictionary = {}
var rng := RandomNumberGenerator.new()
var ships: Array = []           # {p, v, n, s, col, t, life, jump}
var flashes: Array = []         # {p, t, secs, col, r}
var war := {}                   # {p, a, b}: two sides of a battle, or {}
var shots: Array = []           # {a, b, t, col}
var wait := 0.0
var war_t := 0.0

const ENGINES := [Color(0.55, 0.85, 1.0), Color(1.0, 0.75, 0.45), Color(0.75, 0.7, 1.0), Color(1.0, 0.55, 0.45)]
const SIDES := {"concord": Color(0.5, 0.8, 1.0), "rust": Color(1.0, 0.72, 0.3), "vharr": Color(1.0, 0.3, 0.35)}

func _init(game, back):
	g = game
	bg = back

func enter(sky: Dictionary, seed_: int):
	row = sky
	rng.seed = seed_ * 131 + 5
	ships.clear()
	flashes.clear()
	shots.clear()
	wait = 0.5
	war_t = 0.0
	war = {}

## Two fleets at each other's throats in this system (galaxy/conflicts.gd):
## who, or [].
func sides() -> Array:
	for e in g.conflicts.at(bg.sys_i):
		if SIDES.has(str(e.get("by", ""))) and SIDES.has(str(e.get("vs", ""))):
			return [str(e.by), str(e.vs)]
	return []

func _spawn(vs: Vector2):
	var left := rng.randf() < 0.5
	var y := rng.randf_range(0.08, 0.9) * vs.y
	var sp := rng.randf_range(5.0, 16.0)
	var big := rng.randf() < 0.22
	var a := rng.randf_range(-0.25, 0.25)
	var v := Vector2.from_angle(a if left else PI - a) * sp * (0.5 if big else 1.0)
	var jump := rng.randf() < 0.4                    # drops out of a jump in the middle of the sky
	var p := Vector2(-20.0 if left else vs.x + 20.0, y)
	if jump:
		p = Vector2(rng.randf_range(0.15, 0.85) * vs.x, y)
		_flash(p, Color(0.7, 0.85, 1.0), 9.0, 0.7)
	ships.append({"p": p, "v": v, "n": 1 if big else rng.randi_range(1, 4), "s": 1.0 if not big else 2.2, "col": ENGINES[rng.randi() % ENGINES.size()],
		"t": 0.0, "life": rng.randf_range(25.0, 60.0) if rng.randf() < 0.4 else 999.0})

func _flash(p: Vector2, col: Color, r: float, secs: float):
	flashes.append({"p": p, "t": 0.0, "secs": secs, "col": col, "r": r})

func step(dt: float, vs: Vector2):
	if row.is_empty() or dt <= 0.0:
		return
	wait -= dt
	if wait <= 0.0:
		var much := float(row.traffic)
		wait = rng.randf_range(3.0, 12.0) / maxf(0.05, much)
		if much > 0.0 and ships.size() < int(ceil(MOST * much)):
			_spawn(vs)
	for s in ships:
		s.t += dt
		s.p += s.v * dt
		if s.t > s.life and not s.has("gone"):
			s["gone"] = true                       # off through a jump of its own
			_flash(s.p, Color(0.75, 0.88, 1.0), 11.0, 0.6)
	ships = ships.filter(func(s): return not s.has("gone") and s.p.x > -60.0 and s.p.x < vs.x + 60.0)
	for f in flashes:
		f.t += dt
	flashes = flashes.filter(func(f): return f.t < f.secs)
	war_t -= dt
	if war_t <= 0.0:
		war_t = 4.0
		var two := sides()
		if two.size() < 2:
			war = {}
		elif war.is_empty():
			war = {"p": Vector2(rng.randf_range(0.42, 0.7), rng.randf_range(0.14, 0.3)), "a": SIDES.get(two[0], Color.WHITE), "b": SIDES.get(two[1], Color(1.0, 0.8, 0.5))}
	if not war.is_empty():
		var c: Vector2 = war.p * vs
		if rng.randf() < dt * 3.2:
			var up := rng.randf() < 0.5
			var a := c + Vector2(rng.randf_range(-34, -18), rng.randf_range(-16, 16))
			var b := c + Vector2(rng.randf_range(18, 34), rng.randf_range(-16, 16))
			shots.append({"a": a if up else b, "b": b if up else a, "t": 0.0, "col": war.a if up else war.b})
		if rng.randf() < dt * 0.55:
			_flash(c + Vector2(rng.randf_range(-36, 36), rng.randf_range(-18, 18)), Color(1.0, 0.7, 0.4), rng.randf_range(4.0, 9.0), 0.8)
	for s in shots:
		s.t += dt
	shots = shots.filter(func(s): return s.t < 0.5)

func draw(ci: CanvasItem, vs: Vector2):
	for s in ships:
		var d: Vector2 = s.v.normalized()
		var side := d.orthogonal()
		var on := smoothstep(0.0, 1.0, float(s.t))
		for k in range(int(s.n)):
			var p: Vector2 = s.p - d * absf(k - (s.n - 1) * 0.5) * 9.0 + side * (k - (s.n - 1) * 0.5) * 8.0
			var z: float = s.s
			ci.draw_line(p, p - d * 15.0 * z, Color(s.col, 0.10 * on), 1.2 * z)
			ci.draw_line(p, p - d * 5.0 * z, Color(s.col, 0.4 * on), 0.9 * z)
			ci.draw_rect(Rect2(p - Vector2(1.0, 0.7) * z, Vector2(2.0, 1.4) * z), Color(0.75, 0.8, 0.86, 0.75 * on))
			ci.draw_rect(Rect2(p - d * 1.3 * z - Vector2(0.5, 0.5) * z, Vector2(1, 1) * z), Color(s.col.lightened(0.5), on))
			if k == 0 and fposmod(float(s.t), 1.6) < 0.12:
				ci.draw_rect(Rect2(p - Vector2(0.5, 1.4 * z), Vector2(1, 1)), Color(1.0, 0.4, 0.35, 0.9))
	if not war.is_empty():
		var c: Vector2 = war.p * vs
		for k in range(9):                  # their hulls, a few specks a side
			var w := float(k) * 2.4
			var o := Vector2((-1.0 if k % 2 == 0 else 1.0) * (22.0 + fposmod(w * 5.0, 14.0)), sin(w * 3.1) * 15.0 + sin(bg.neb_t * 0.2 + w) * 1.5)
			ci.draw_rect(Rect2(c + o, Vector2(2.4 if k < 3 else 1.4, 1.0)), Color((war.a if k % 2 == 0 else war.b).lerp(Color(0.8, 0.82, 0.86), 0.4), 0.8))
	for s in shots:
		var u: float = s.t / 0.5
		var a: Vector2 = s.a.lerp(s.b, u)
		ci.draw_line(a, s.a.lerp(s.b, minf(1.0, u + 0.18)), Color(s.col, 0.85), 0.9)
	for f in flashes:
		var u: float = f.t / f.secs
		var r: float = f.r * (0.4 + 0.6 * sqrt(u)) * 2.0
		ci.draw_texture_rect(bg.star_tex, Rect2(f.p - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(f.col, (1.0 - u) * 0.95))

## A comet: its dust tail bends, its gas tail points straight from the star.
func comet(ci: CanvasItem, p: Vector2, sun: Vector2, t: float):
	var out := (p - sun).normalized()
	var side := out.orthogonal()
	for q in [[420.0, 0.0, 9.0, Color(0.5, 0.8, 1.0, 0.34)], [300.0, 80.0, 27.0, Color(1.0, 0.93, 0.8, 0.30)]]:
		var a := PackedVector2Array()
		var c := PackedColorArray()
		var n := 14
		for k in range(n + 1):
			var u := float(k) / n
			var m: Vector2 = p + out * q[0] * u + side * (q[1] * u * u + sin(u * 9.0 - t * 0.5) * 1.2 * u)
			var w: float = 1.2 + q[2] * pow(u, 0.8)
			var col := Color(q[3], q[3].a * pow(1.0 - u, 1.7))
			a.append(m - side * w)
			a.append(m + side * w)
			c.append(col)
			c.append(col)
		for k in range(n):                  # soft to the sides: a bright spine, nothing at the edges
			var i := k * 2
			var s0 := (a[i] + a[i + 1]) * 0.5
			var s1 := (a[i + 2] + a[i + 3]) * 0.5
			var z := Color(c[i], 0.0)
			ci.draw_polygon(PackedVector2Array([a[i], s0, s1, a[i + 2]]), PackedColorArray([z, c[i], c[i + 2], z]))
			ci.draw_polygon(PackedVector2Array([a[i + 1], s0, s1, a[i + 3]]), PackedColorArray([z, c[i], c[i + 2], z]))
	ci.draw_texture_rect(bg.star_tex, Rect2(p - Vector2(22, 22), Vector2(44, 44)), false, Color(0.85, 0.95, 1.0, 0.9))
	ci.draw_circle(p, 2.2, Color(1, 1, 1, 0.95), true, -1.0, true)
