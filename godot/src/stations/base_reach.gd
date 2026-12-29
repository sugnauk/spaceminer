extends RefCounted
## Reaching the things in your base (home_base.gd, `room.reach`): anything
## you can use answers from every side of it, lights up at its feet, and can
## be clicked from across the room to walk over and use it.
##
##   * box(s): the furniture a station belongs to, found once from the solid
##     nearest its use point, so moving furniture needs nothing here;
##   * nearest(): the station you mean: how close it is, then how squarely
##     you face it;
##   * go(s) / steer(): walk there round the furniture and use it. Any move
##     key takes over;
##   * draw(): brackets on the floor; Pins: small icons over what the room
##     holds, on the HUD.

const Style := preload("res://src/ui/ui_style.gd")

const SIDE := 20.0              # how far from the furniture's edge you can use it
const POINT := 28.0             # and from its use point (REACH in home_base.gd)
const PAIR := 52.0              # a station's furniture is within this of its use point
const FACE := 0.4               # what facing away counts for, against being closer
const TALL := 30.0              # how high furniture stands, for the pointer
const STEP := 12.0              # walking there: size of a step on the grid
const CELLS := 14000            # and how many it looks at before giving up
const STUCK := 0.6              # s without getting anywhere
const PIN_R := 340.0            # pins show this close
const INK := Color("#7fe6ff")
## Used one by one at their own spot, or no furniture of their own.
const NO_BOX := ["gun_bay", "lift", "board", "lab_hatch"]
## Too many of a kind for a pin each: the thing itself shows what it is.
const NO_PIN := ["gun_bay", "pod", "trophy", "giant_head", "utility", "exhibit", "lab_pallet"]
const ICONS := {"ops": "jobs", "planner": "home", "map": "map", "hterm": "ship", "bay": "ship", "board": "ship", "lift": "ship",
	"cargo": "crate", "storage": "module", "ore": "ore", "armoury": "gun", "suitbench": "armour", "workshop": "ship", "paint": "drop",
	"craft": "craft", "galley": "food", "hydro": "leaf", "bunk": "medpen", "mirror": "cloth", "hire": "people", "tank": "drop", "records": "play", "cards": "play", "play": "play", "range": "combat", "curator": "people", "lab_hatch": "leaf", "lab_up": "leaf", "lab_book": "leaf"}

var room
var goal = null                 # the station you are walking to
var path: Array = []
var stuck := 0.0
var last := Vector2.ZERO
var retried := false

func _init(r):
	room = r

## The furniture of a station as a Rect2, or null when it has none.
func box(s: Dictionary):
	if s.has("box"):
		return s.box
	s["box"] = null
	if NO_BOX.has(str(s.kind)):
		return null
	var best := PAIR
	var here := int(room.room_at(s.p).get("id", -2))
	for r: Rect2 in room.solids:
		var c := r.get_center()
		var d := gap(r, s.p) + absf(c.x - s.p.x) * 0.25
		if d < best and int(room.room_at(c).get("id", -2)) == here:
			best = d
			s.box = r
	if s.box != null and str(s.kind) == "workshop":
		s.box = (s.box as Rect2).grow_individual(40.0, 0.0, 40.0, 0.0)      # the parts on their stands too
	return s.box

static func gap(r: Rect2, p: Vector2) -> float:
	return Vector2(maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0), maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)).length()

func centre(s: Dictionary) -> Vector2:
	var b = box(s)
	return (b as Rect2).get_center() if b != null else s.p

## 0 at the thing to 1 at the edge of its reach; more is too far.
func far(s: Dictionary, p: Vector2) -> float:
	var k: float = p.distance_to(s.p) / POINT
	var b = box(s)
	if b != null and k > 0.0:
		var e := gap(b, p) / SIDE
		if e < k and int(room.room_at(p).get("id", -2)) == int(s.room):      # not through a wall
			k = e
	return k

func nearest(p: Vector2, face: float):
	var best := INF
	var out = null
	for s in room.stations:
		if p.distance_squared_to(s.p) > 40000.0:
			continue
		var k := far(s, p)
		if k >= 1.0:
			continue
		var to := centre(s) - p
		k += FACE * (0.5 if to.length() < 8.0 else 0.5 - 0.5 * to.normalized().dot(Vector2.from_angle(face)))
		if k < best:
			best = k
			out = s
	return out

## The station under a point on screen (in room units), or null.
func under(q: Vector2):
	var best := INF
	var out = null
	var up: float = TALL * room.vox.view_tan
	for s in room.stations:
		var b = box(s)
		var r: Rect2 = b if b != null else Rect2(s.p - Vector2(8, 24), Vector2(16, 30))
		if r.grow_side(SIDE_TOP, up).grow(3.0).has_point(q):
			var d := r.get_center().distance_to(q)
			if d < best:
				best = d
				out = s
	return out

# ------------------------------------------------------------ walking there

## Walk to a station and use it. False when there is no way round to it.
func go(s: Dictionary) -> bool:
	stop()
	if far(s, room.player.p) < 0.9:
		_arrive(s)
		return true
	var w := way(room.player.p, s)
	if w.is_empty():
		return false
	goal = s
	path = w
	last = room.player.p
	return true

func stop():
	goal = null
	path = []
	stuck = 0.0
	retried = false

## Steps from a point to within reach of a station, round what's in the way:
## A* on a grid laid from where you stand, its queue in buckets by length.
func way(from: Vector2, s: Dictionary) -> Array:
	var prev := {Vector2i.ZERO: Vector2i.ZERO}
	var cost := {Vector2i.ZERO: 0}
	var done := {}
	var open := {}               # cell -> can you stand there
	var end := Vector2i(((s.p - from) / STEP).round())
	var f := _left(Vector2i.ZERO, end)
	var queue := {f: [Vector2i.ZERO]}
	var top := f
	while f <= top and done.size() < CELLS:
		if not queue.has(f) or (queue[f] as Array).is_empty():
			f += 1
			continue
		var c: Vector2i = queue[f].pop_back()
		if done.has(c):
			continue
		done[c] = true
		if far(s, from + Vector2(c) * STEP) < 0.85:
			var out: Array = []
			while c != Vector2i.ZERO:
				out.push_front(from + Vector2(c) * STEP)
				c = prev[c]
			return out
		for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]:
			var n := c + d
			var to: int = int(cost[c]) + (10 if d.x == 0 or d.y == 0 else 14)
			if done.has(n) or to >= int(cost.get(n, 1 << 30)) or not _clear(n, from, open):
				continue
			if d.x != 0 and d.y != 0 and not (_clear(c + Vector2i(d.x, 0), from, open) and _clear(c + Vector2i(0, d.y), from, open)):
				continue
			cost[n] = to
			prev[n] = c
			var nf := maxi(f, to + _left(n, end))
			if not queue.has(nf):
				queue[nf] = []
			queue[nf].append(n)
			top = maxi(top, nf)
	return []

static func _left(a: Vector2i, b: Vector2i) -> int:
	var d := (b - a).abs()
	return 10 * maxi(d.x, d.y) + 4 * mini(d.x, d.y)

func _clear(c: Vector2i, from: Vector2, open: Dictionary) -> bool:
	if not open.has(c):
		open[c] = not room.blocked(from + Vector2(c) * STEP, 7.0)
	return open[c]

## The way to walk this frame. `dir` is what the player asks for: it wins.
func steer(dir: Vector2, dt: float) -> Vector2:
	if goal == null:
		return dir
	if dir.length() > 0.2 or not room.stations.has(goal):
		stop()
		return dir
	var p: Vector2 = room.player.p
	if far(goal, p) < 0.9:
		var s: Dictionary = goal
		stop()
		_arrive(s)
		return Vector2.ZERO
	while not path.is_empty() and p.distance_to(path[0]) < maxf(4.0, room.SPEED * 1.4 * dt):
		path.pop_front()
	stuck = stuck + dt if p.distance_to(last) < 0.3 else 0.0
	last = p
	if path.is_empty() or stuck > STUCK:
		var again: Dictionary = goal
		var w := way(p, again) if not retried else []
		if w.is_empty():
			stop()
			return Vector2.ZERO
		path = w
		retried = true
		stuck = 0.0
	return (path[0] - p).normalized()

func _arrive(s: Dictionary):
	var to := centre(s) - (room.player.p as Vector2)
	if to.length() > 1.0:
		room.player.face = to.angle()
	room.near = s
	room.interact()

# ------------------------------------------------------------------ looks

## Brackets round the furniture you'd use, and fainter ones round what the
## pointer is on or you are walking to.
func draw(fx: Node2D, t: float):
	if room.modal != null:
		return
	if room.near is Dictionary and room.near.has("room"):
		_brackets(fx, room.near, 0.95, 3.0 + sin(t * 4.0))
	for s in [goal, room.hover]:
		if s != null and not is_same(s, room.near):
			_brackets(fx, s, 0.5, 4.0)

func _brackets(fx: Node2D, s: Dictionary, a: float, out: float):
	var b = box(s)
	if b == null:
		return
	var r: Rect2 = (b as Rect2).grow(out)
	r.position.y -= room.depth.rise((b as Rect2).get_center()) * room.vox.view_tan
	var l := minf(10.0, minf(r.size.x, r.size.y) * 0.35)
	for c in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p: Vector2 = r.position + r.size * c
		var d: Vector2 = Vector2.ONE - c * 2.0
		var pts := PackedVector2Array([p + Vector2(l * d.x, 0), p, p + Vector2(0, l * d.y)])
		fx.draw_polyline(pts, Color(0, 0.05, 0.1, a * 0.6), 3.4)
		fx.draw_polyline(pts, Color(INK, a), 1.6)

## Where a station's prompt or pin hangs, on screen.
func tip(s: Dictionary) -> Vector2:
	var b = box(s)
	return room.to_screen(Vector2(centre(s).x, (b as Rect2).position.y if b != null else s.p.y), TALL + 8.0)

## Small icons over everything the room you are in has to use.
class Pins extends Control:
	var room

	func _init(r):
		room = r
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_dt: float):
		queue_redraw()

	func _draw():
		if room.modal != null or room.arrive >= 0.0 or room.launch >= 0.0 or room.sleep_t >= 0.0 or room.in_ship() or bool(room.player.seated):
			return
		var here := int(room.room_at(room.player.p).get("id", -2))
		for s in room.stations:
			if int(s.room) != here or room.reach.NO_PIN.has(str(s.kind)) or is_same(s, room.near):
				continue
			var d: float = room.player.p.distance_to(room.reach.centre(s))
			var a := clampf((room.reach.PIN_R - d) / 60.0, 0.0, 1.0)
			if a <= 0.0:
				continue
			if is_same(s, room.hover):
				a = 1.0
			var q: Vector2 = room.reach.tip(s).round()
			var tex: Texture2D = Style.icon(str(room.reach.ICONS.get(str(s.kind), "alert")), INK, 1)
			draw_circle(q, 11.0, Color(0.02, 0.06, 0.1, 0.8 * a))
			draw_arc(q, 11.0, 0.0, TAU, 28, Color(INK, 0.75 * a), 1.0, true)
			draw_texture(tex, q - Vector2(6, 6), Color(1, 1, 1, a))
