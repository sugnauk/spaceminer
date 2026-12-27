extends RefCounted
## Where to stay and how far along you are, at a job in open space, as things
## that are really there (g.jrings): a ring of small lights over the plane, a
## few survey buoys among them where the place itself keeps still, and gold
## lights that come on one after another as the work goes.
##
## Jobs say what they want from their draw() (art/draw.gd): ring(), fill(),
## arc(), line(), pulse(), glow(), buoy(). It is kept for this frame only and
## put on the voxel layer by draw_voxel() (voxel_world.gd draw_layer).

const Energy := preload("res://src/art/energy.gd")
const BUOY := "vx_sf_buoy"
const LIGHT := "vx_fx_spark"
const GAP := 17.0                # units between two lights, at zoom 1
const MOST := 72                 # lights in one ring
const LIFT := 9.0
const POSTS := 5

var g
var want: Array = []             # {k: arc | pulse | buoy | glow, ...}
var frame := -1

func _init(game):
	g = game

func _add(w: Dictionary):
	var now := Engine.get_process_frames()
	if now != frame:
		frame = now
		want.clear()
	if not g.smoke:
		want.append(w)

## The edge of a place r across. fixed: it keeps still, so buoys mark it out.
## How faint it is comes from the colour's alpha.
func ring(p: Vector2, r: float, col: Color, fixed := false):
	_add({"k": "arc", "p": p, "r": r, "a0": -PI / 2, "span": TAU, "u": 1.0, "col": col, "size": 0.45 + 0.6 * col.a})
	if fixed:
		for i in range(POSTS):
			buoy(p + Vector2.from_angle(-PI / 2 + TAU * (i + 0.5) / POSTS) * r, col)

## The lights of ring() that are on, u (0 to 1) of the way round.
func fill(p: Vector2, r: float, u: float, col: Color):
	if u > 0.0:
		_add({"k": "arc", "p": p, "r": r, "a0": -PI / 2, "span": TAU, "u": clampf(u, 0.0, 1.0), "col": Color(col, 1.0), "size": 1.1, "lamp": true})

## Part of a ring, from a0 to a1.
func arc(p: Vector2, r: float, a0: float, a1: float, col: Color, size := 1.0):
	_add({"k": "arc", "p": p, "r": r, "a0": a0, "span": a1 - a0, "u": 1.0, "col": col, "size": size * (0.45 + 0.6 * col.a)})

func line(a: Vector2, b: Vector2, col: Color, size := 1.0):
	_add({"k": "line", "p": a, "to": b, "col": col, "size": size * (0.45 + 0.6 * col.a)})

## A wave that runs out from p to r as u goes from 0 to 1.
func pulse(p: Vector2, r: float, u: float, col: Color):
	_add({"k": "pulse", "p": p, "r": r, "u": u, "col": col})

## Light in the air at p, r across.
func glow(p: Vector2, r: float, col: Color):
	_add({"k": "glow", "p": p, "r": r, "col": col})

func buoy(p: Vector2, col: Color, sc := 0.62):
	_add({"k": "buoy", "p": p, "col": col, "size": sc})

# ----------------------------------------------------------------- drawing

func draw_voxel(v):
	if want.is_empty() or Engine.get_process_frames() - frame > 2:
		return
	var far := clampf(0.8 / maxf(0.1, float(g.zoom)), 1.0, 5.0)      # the same size on the screen from further out
	var t := float(g.time)
	for w in want:
		var p: Vector2 = w.p
		var col: Color = w.col
		match str(w.k):
			"arc":
				var r: float = w.r
				if r < 2.0 or not g.drawer.visible(p, r + 30.0):
					continue
				var full := absf(float(w.span)) > TAU - 0.01
				var n := clampi(roundi(absf(float(w.span)) * r / (GAP * far)), 6 if full else 3, MOST)
				for i in range(int(ceil(n * float(w.u))) if full else n + 1):
					var q := p + Vector2.from_angle(float(w.a0) + float(w.span) * i / n) * r
					_light(v, q, col, float(w.size) * far, t, i, w.has("lamp") and i % 4 == 0)
			"line":
				var b: Vector2 = w.to
				var n := clampi(int(p.distance_to(b) / (GAP * far)), 1, MOST)
				for i in range(n + 1):
					_light(v, p.lerp(b, float(i) / n), col, float(w.size) * far, t, i, false)
			"pulse":
				g.blasts.wave(p, w.r, w.u, col, p.x * 0.013)
			"glow":
				if g.drawer.visible(p, w.r):
					v.add_halo(p, LIFT, w.r, col, t)
			"buoy":
				if g.drawer.visible(p, 40.0):
					var bob := 2.0 * sin(t * 0.9 + p.x)
					v.put(BUOY, p, t * 0.25 + p.x, float(w.size), Color(0, 0, 0, 1), bob, p.y)
					var on := fposmod(t * 0.6 + p.x * 0.01, 1.0) < 0.5
					v.add_halo(p, 24.0 * float(w.size) + bob, 15.0 if on else 8.0, Color(col, 0.6 if on else 0.25), t)

func _light(v, q: Vector2, col: Color, size: float, t: float, i: int, lamp: bool):
	if not g.drawer.visible(q, 20.0):
		return
	Energy.mid(v, LIGHT, q, LIFT + 1.6 * sin(t * 1.7 + i * 0.9), t * 0.8 + i, size, v.energy(Color(col, 1.0)), q.y)
	if lamp:
		v.add_light(q, 12.0, 46.0, col, 0.7)
