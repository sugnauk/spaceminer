extends RefCounted
## How something very long goes: its head follows a road, and the rest of it
## goes exactly where the head went. It can back out of a hole the way it came,
## and put its front out of one freely (the neck). Vector3s: x, y, and height
## over the plane the ships fly on.

const Worm := preload("res://src/planets/giants/worm_body.gd")
const STEP := 22.0               # units between two points of the trail
const KEEP := 300                # points kept: more than its length, to back up on
const FINE := 11.0               # and between two of the road

var head := Vector3.ZERO
var trail := PackedVector3Array()
var rest := 0.0                  # units from the head to the first of them
var road := PackedVector3Array()
var x := 0.0                     # how far along the road it is
var line := PackedVector3Array() # what is drawn: the head first (made())
var neck := false
var tip := Vector3.ZERO          # with a neck: where the head is, and which way it looks
var look := Vector3.RIGHT
var base := Vector3.RIGHT        # ... and which way its body leaves the hole

## Puts it down lying along a line from its head back.
func lay(pts: Array):
	trail = Worm.even(Worm.curve(pts, 10), STEP, STEP * KEEP)
	head = trail[0]
	rest = STEP
	trail.remove_at(0)
	road = PackedVector3Array()
	x = 0.0
	neck = false

## Sends it on along a smooth line through pts, from where it is.
func send(pts: Array):
	var all: Array = [head]
	for p in pts:
		if (p as Vector3).distance_to(all[-1]) > 8.0:
			all.append(p)
	road = PackedVector3Array()
	x = 0.0
	if all.size() > 1:
		var c := Worm.curve(all, 14)
		var l := 0.0
		for i in range(1, c.size()):
			l += c[i].distance_to(c[i - 1])
		road = Worm.soft(Worm.even(c, FINE, l), 7)

func long() -> float:
	return FINE * maxf(0.0, road.size() - 1)

func left() -> float:
	return maxf(0.0, long() - x)

## How far along the road the place nearest to p is.
func mark(p: Vector3) -> float:
	var b := 0
	var best := INF
	for i in range(road.size()):
		var d := road[i].distance_squared_to(p)
		if d < best:
			best = d
			b = i
	return b * FINE

func on_road(u: float) -> Vector3:
	if road.is_empty():
		return head
	var f := clampf(u / FINE, 0.0, road.size() - 1.001)
	var i := int(f)
	return road[i].lerp(road[mini(i + 1, road.size() - 1)], f - i)

func go(d: float):
	d = minf(d, left())
	while d > 0.0:
		var s := minf(d, STEP * 0.5)
		x += s
		d -= s
		var p := on_road(x)
		rest += p.distance_to(head)
		head = p
		while rest >= STEP:
			var to := trail[0] if not trail.is_empty() else head
			var u := head.distance_to(to)
			trail.insert(0, to.lerp(head, clampf(STEP / maxf(u, 0.001), 0.0, 1.0)))
			rest -= STEP
			if trail.size() > KEEP:
				trail.resize(KEEP)

## Back the way it came.
func back(d: float):
	road = PackedVector3Array()
	x = 0.0
	while d > 0.0 and trail.size() > 20:
		var u := head.distance_to(trail[0])
		if u > d:
			head = head.move_toward(trail[0], d)
			rest = maxf(0.0, u - d)
			return
		d -= u
		head = trail[0]
		trail.remove_at(0)
		rest = STEP

func made():
	line = PackedVector3Array()
	if neck:
		var l := tip.distance_to(head)
		var a := tip - look * l * 0.42
		var b := head + base * l * 0.42
		var n := maxi(1, int(l / STEP))
		for i in range(n):
			line.append(tip.bezier_interpolate(a, b, head, float(i) / n))
	line.append(head)
	line.append_array(trail)

## The place l units from its head, along the drawn line.
func place(l: float) -> Vector3:
	for i in range(1, line.size()):
		var u := line[i - 1].distance_to(line[i])
		if l <= u:
			return line[i - 1].lerp(line[i], l / maxf(u, 0.001))
		l -= u
		if i > 2 and not neck:            # evenly spaced from here on
			var k := l / STEP
			var j := i + int(k)
			return line[mini(j, line.size() - 1)].lerp(line[mini(j + 1, line.size() - 1)], k - int(k)) if j < line.size() else line[-1]
	return line[-1]
