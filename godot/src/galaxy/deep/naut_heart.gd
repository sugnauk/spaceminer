extends RefCounted
## The end of the Black hole nautilus: inside its shell (whorl.gd), along the hall
## to its heart, while all of it tumbles towards the hole. deep/nautilus.gd makes
## one when you fly in, hands it every step, and drops it when the heart stops.

const Whorl := preload("res://src/galaxy/deep/whorl.gd")
const Body := preload("res://src/galaxy/deep/naut_body.gd")
const Limbs := preload("res://src/art/limbs.gd")
const BLUE := Color(0.32, 0.86, 1.0)
const RING_V := 400.0             # how fast its light goes out through the room, units a second
const BAND_V := 520.0             # ... and down the hall
const WORTH := 1.15               # a shot on it

var w                             # nautilus.gd
var d
var g
var h                             # whorl.gd
var t := 0.0
var wait := 2.4                   # s to its next beat
var more: Array = []              # beats close behind it: s left
var n := 0
var room := false                 # you have got as far as its heart
var spawn := 1.0
var hot := 0.0
var turn := 0.6                   # which way is down

func _init(naut):
	w = naut
	d = w.d
	g = w.g
	w.done(0.0)
	w.move = "heart"
	w.trace.append("heart")
	d.swap(Whorl, "shell", Whorl.at_turn(Whorl.START, 0.5))
	h = d.h
	w.h = h
	d.landed = {}
	d.drag = Vector2.ZERO
	d.safe_t = 2.0
	var ahead := (h.way[4] as Vector2) - (h.way[0] as Vector2)
	g.S.velocity = ahead.normalized() * 150.0
	g.S.facing = ahead.angle()
	d.title("INSIDE ITS SHELL")
	d.sub_s = "The light on the floor leads to its heart"
	if not g.smoke:
		g.zoom_target = 0.80

func back_at() -> Vector2:
	return Vector2.from_angle(0.5) * 640.0 if room else Whorl.at_turn(Whorl.START, 0.5)

func again():
	h.rings = []
	h.bands = []
	h.stones = []
	more = []
	wait = 2.0
	d.drag = Vector2.ZERO

func left() -> float:
	return clampf(w.core / (w.top * w.HEART), 0.0, 1.0)

func meets(at: Vector2) -> bool:
	return at.length() < Whorl.CORE + 14.0

func wound(amt: float):
	if w.core <= 0.0:
		return
	hot = 0.6
	w.core = maxf(0.0, w.core - amt * WORTH)
	w.hp = w.core
	if w.core <= 0.0:
		_stop()

func _stop():
	again()
	wait = 99.0
	g.flash(Color(0.7, 0.95, 1.0), 0.8)
	g.blasts.shock(h.at, 900.0, 0.9, BLUE)
	g.audio.play("break", h.at, 6.0, 0.5)
	d.quake(18.0)
	d.roar(1.6)
	d.safe_t = 2.0
	w.thrown_out()

func step(dt: float):
	t += dt
	hot = maxf(0.0, hot - dt * 4.0)
	w.hot = {}
	h.go(dt)
	var m: Vector2 = w.me()
	var s := Whorl.turns(m)
	if not room and s >= 1.0 and m.length() < 900.0:
		room = true
		again()
		d.title("ITS HEART")
		d.hint("Dash through every beat, and shoot")
		if not g.smoke:
			g.zoom_target = 0.72
	# it falls, and everything in it slides with it
	turn += dt * 0.42
	h.fall = Vector2.from_angle(turn)
	d.drag = h.fall * (58.0 if room else 26.0)
	d.rumble(0.35)
	_beats(dt)
	if d.w != w or w.inner != self or d.then.is_valid():
		return
	if room:
		_plates(dt)

## Its heart beats, and every beat goes out through the room and down the hall.
func _beats(dt: float):
	wait -= dt
	if wait <= 0.0:
		wait = lerpf(2.1, 2.9, left())
		if room and left() < 0.6:
			more.append(0.62)
		_beat()
	for i in range(more.size() - 1, -1, -1):
		more[i] = float(more[i]) - dt
		if float(more[i]) <= 0.0:
			more.remove_at(i)
			_beat()
			if d.w != w or w.inner != self:
				return
	var m: Vector2 = w.me()
	var inside: bool = Whorl.turns(m) >= 1.0
	var L: Array = h.rings
	for i in range(L.size() - 1, -1, -1):
		var x: Dictionary = L[i]
		x.r = float(x.r) + RING_V * dt
		if inside and absf(m.length() - float(x.r)) < 27.0:
			_meet(x, m.normalized())
			if L != h.rings:
				return                      # that put you down
		if float(x.r) > 820.0:
			L.remove_at(i)
			h.bands.append({"a": 0.995, "id": str(x.id) + "b"})
	L = h.bands
	for i in range(L.size() - 1, -1, -1):
		var x: Dictionary = L[i]
		var r := Whorl.wall(float(x.a)) * 0.75
		x.a = float(x.a) - BAND_V * dt / (TAU * r)
		if not inside and absf(Whorl.round_(m) - float(x.a)) * TAU * m.length() < 27.0:
			_meet(x, m.normalized().orthogonal())
			if L != h.bands:
				return
		if float(x.a) < Whorl.CAP:
			L.remove_at(i)

func _beat():
	n += 1
	h.beat = 1.0
	h.rings.append({"r": Whorl.CORE, "id": "beat%d" % n})
	g.audio.play("ray_nova", h.at, 3.0 if room else -3.0, 0.32)
	d.quake(5.0 if room else 2.0)

func _meet(x: Dictionary, push: Vector2):
	if not x.has("met") and (d.blow(0.17, Vector2.ZERO, str(x.id), push * 300.0) or d.gone()):
		x["met"] = true

## Broken plates, on their way to whichever side is down now.
func _plates(dt: float):
	spawn -= dt
	if spawn <= 0.0:
		spawn = lerpf(0.75, 1.25, left())
		var dir: Vector2 = h.fall
		var o: Vector2 = -dir * 400.0 + dir.orthogonal() * float(w.rng.randf_range(-380.0, 380.0))
		var far: float = h.reach(o, -dir, 900.0) - 55.0
		h.stones.append({"p": o - dir * far, "v": dir * w.rng.randf_range(190.0, 290.0), "r": w.rng.randf_range(26.0, 48.0), "a": w.rng.randf() * TAU, "k": w.rng.randi() % 3, "id": "plate%d" % int(t * 60.0), "t": 0.0})
	var m: Vector2 = w.me()
	var L: Array = h.stones
	for i in range(L.size() - 1, -1, -1):
		var s: Dictionary = L[i]
		s.t = float(s.t) + dt
		s.v = (s.v as Vector2) + (h.fall as Vector2) * 60.0 * dt
		s.p = (s.p as Vector2) + (s.v as Vector2) * dt
		var o := m - (s.p as Vector2)
		if o.length() < float(s.r) + 18.0:
			d.landed.erase(str(s.id))
			if d.blow(0.13, s.p, str(s.id), o.normalized() * 260.0) or d.gone():
				d.burst(s.p, float(s.r))
				if L != h.stones:
					return                  # that put you down
				L.remove_at(i)
				continue
		if float(s.t) > 0.6 and h.rock(s.p) > -float(s.r) * 0.5 or float(s.t) > 9.0:
			d.burst(s.p, float(s.r))
			L.remove_at(i)

# --------------------------------------------------------------------- drawing

func draw(v):
	var c := Vector3(h.at.x, h.at.y, 0.0)
	var big: float = 5.2 * (1.0 + 0.16 * h.beat + 0.02 * sin(t * 9.0))
	if w.core > 0.0:
		for i in range(6):                          # what it hangs by
			var a := i * TAU / 6.0 + 0.3 + 0.05 * sin(t * 1.4 + i)
			var line: Array = []
			for k in range(Body.KNOTS):
				var f := float(k) / (Body.KNOTS - 1)
				var r := 40.0 + 430.0 * f
				var b := a + 0.42 * f + 0.05 * sin(t * 1.9 - f * 6.0 + i)
				line.append(c + Vector3(cos(b) * r, sin(b) * r, 34.0 * (1.0 - f) - 34.0 * f))
			Body._arm(v, "arm_%d" % (i % 3), "arm", line, 2.1, 7.0, h.at.y - 60.0 + 80.0 * signf(sin(a)), hot * 0.4)
		v.put_limb(Body.N + "heart", c + Vector3(0, 0, 30.0), Limbs.aim(Vector3(cos(t * 0.35), sin(t * 0.35), 0.1)), Vector3(0, 0, 6), big, hot, h.at.y + 40.0)
	for s in h.stones:
		var a := float(s.a) + float(s.t) * 1.6
		v.put_limb(Body.N + "chip_%d" % int(s.k), Vector3((s.p as Vector2).x, (s.p as Vector2).y, 8.0) + c, Limbs.aim(Vector3(cos(a), sin(a), 0.5 * sin(a * 0.7))), Vector3(0, 0, 6), float(s.r) / 9.0)

func lamps(v):
	var k: float = 0.8 + 1.1 * h.beat
	h.lamp(Vector3(0, 0, 40), 760.0, BLUE, k)
	v.add_light(h.at, 80.0, 520.0, BLUE, 0.9 * k)
	for x in h.rings:
		var m: Vector2 = w.me()
		if absf(m.length() - float(x.r)) < 260.0:
			v.add_light(m.normalized() * float(x.r) + h.at, 20.0, 220.0, BLUE, 1.0)

# ------------------------------------------------------------- the test player

func bot() -> Array:
	var m: Vector2 = w.me()
	var heed: bool = float(hash(n * 7 + 3) % 100) < d.care * 100.0
	if not room:
		var near := 0
		for i in range(h.way.size()):
			if h.way[i].distance_to(m) < h.way[near].distance_to(m):
				near = i
		var on: Vector2 = h.way[mini(near + 3, h.way.size() - 1)]
		var go := (on - m).normalized()
		var dash := false
		if heed:
			for x in h.bands:
				var off := (float(x.a) - Whorl.round_(m)) * TAU * m.length()
				dash = dash or off > 0.0 and off < 95.0
		return [go, false, dash, Vector2.INF]
	var want := m.normalized().rotated(0.35) * 300.0
	var go := ((want - m) / 60.0).limit_length(1.4)
	var dash := false
	if heed:
		for s in h.stones:
			var o := m - (s.p as Vector2)
			var v: Vector2 = s.v
			var when := clampf(o.dot(v) / maxf(1.0, v.length_squared()), 0.0, 0.8)
			var miss := o - v * when
			if when > 0.0 and miss.length() < float(s.r) + 45.0:
				go += miss.normalized() * 2.5
		for x in h.rings:
			var off := m.length() - float(x.r)
			if off > -5.0 and off < 62.0:
				go = -m.normalized() * 2.0 + m.normalized().orthogonal()
				dash = true
	return [go.limit_length(1.0), m.length() < 480.0, dash, Vector2.ZERO]
