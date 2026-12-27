extends Control
## The planets you pass in the lightspeed tunnel (core/scenes.gd JumpTunnel):
## the same globes as in flight, drawn by planet_hd.gd, so a world looks the
## same on the way there as when you arrive.
##
## A trip between planets bakes each world on its route small (FACE), one at a
## time and never more than SLOTS held, which keeps phones happy. A jump to
## another system is too short for that, so it shows the planet you leave and
## then the one you reach, out of planet_view's own bake. A world fades in
## once it is baked and until then isn't drawn. The scenes veil frees this
## node when the tunnel ends, and the baked worlds go with it.

const PlanetHD := preload("res://src/galaxy/planet_hd.gd")
const FACE := 256                # atlas texels per cube face, as in the codex
const SLOTS := 2
const BODY := 0.88               # planet radius / quad half-size
const TILT := 0.489              # the lean seen in flight: acos(planet_view PLAY_SY)
const FADE_IN := 1.2             # seconds a baked world takes to appear

const FAR := 70.0                # depth a world first shows at
const NEAR := 3.4                # and at which it has left the screen
const SIZE := 4.5                # its radius in tunnel units
const SIDE := 9.0                # how far to the side it passes
const LIFE := 0.5                # share of the trip a world is in sight, at most
const STOP := 0.72               # how near the destination comes (0 far .. 1 past)

var g
var rects: Array = []            # a ColorRect per slot
var hds: Array = []              # its PlanetHD, or null
var shows: Array = []            # the planet index it holds, -1 for none
var seen: Array = []             # 0..1, how far it has faded in

func _init(game):
	g = game
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(SLOTS):
		var r := ColorRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.visible = false
		add_child(r)
		rects.append(r)
		hds.append(null)
		shows.append(-1)
		seen.append(0.0)

## The worlds of a trip at `prog` (0..1), nearest first: [[planet, u, slot]].
## u runs from 0 (far) to 1 (past), below 0 for one still to come.
static func on_route(from: int, to: int, prog: float) -> Array:
	var out: Array = []
	var n := absi(to - from)
	if n == 0:
		return out
	# short enough that no more than SLOTS worlds are ever in sight
	var life := minf(LIFE, 1.6 / float(n))
	for j in range(1, n + 1):
		var u := (prog - float(j) / float(n)) / life + 0.9
		if j == n:
			u = minf(u, STOP)
		if u < 1.0:
			out.append([from + signi(to - from) * j, u, j % SLOTS])
		if out.size() == SLOTS:
			break
	return out

## Each frame of the tunnel. `at` gives [screen point, pixels a unit] for a
## side offset and a depth; `strength` is how solid the tunnel is.
func step(tr: Dictionary, at: Callable, strength: float):
	var route: Dictionary = tr.opts.get("route", {})
	var k := clampf(float(tr.t) / maxf(0.01, float(tr.dur)), 0.0, 1.0)
	var bodies: Array
	if route.is_empty():
		var u := 0.4 + 1.2 * k if not tr.done else 0.1 + 1.1 * (k - 0.5)
		bodies = [[int(g.S.current), u, 1 if tr.done else 0]]
	else:
		bodies = on_route(int(route.from), int(route.to), k)
	for r in rects:
		r.visible = false
	var dt := get_process_delta_time()
	for b in bodies:
		var i := int(b[2])
		var ready: bool = _hold(i, int(b[0]), route.is_empty())
		if not ready and not route.is_empty():
			break                     # one bake at a time, nearest first
		var u := float(b[1])
		if not ready or u <= 0.0 or u >= 1.0:
			continue
		seen[i] = minf(1.0, float(seen[i]) + dt / FADE_IN)
		var z := FAR * pow(1.0 - u, 1.5) + NEAR
		var side := Vector2(-SIDE, -2.6) if i == 1 else Vector2(SIDE, -1.8)
		var spot: Array = at.call(side * (1.0 - 0.75 * z / (FAR + NEAR)), z)
		var half := SIZE * float(spot[1]) / BODY
		var r: ColorRect = rects[i]
		r.size = Vector2(half, half) * 2.0
		r.position = (spot[0] as Vector2) - Vector2(half, half)
		r.material.set_shader_parameter("fade", smoothstep(0.0, 1.0, float(seen[i])) * strength * clampf(u / 0.15, 0.0, 1.0))
		r.visible = true
	# the nearer world in front
	if not bodies.is_empty():
		move_child(rects[int(bodies[0][2])], -1)

## Slot i holds planet pi. True once it can be drawn.
func _hold(i: int, pi: int, borrowed: bool) -> bool:
	if borrowed:
		if int(shows[i]) == pi:
			return true
		var pv = g.planet_view
		var m: ShaderMaterial = pv.hd.material if pv != null and int(pv.planet_i) == pi else null
		if m == null or not _baked(m):
			return false
		rects[i].material = m.duplicate()
	elif int(shows[i]) != pi:
		if hds[i] == null:
			hds[i] = PlanetHD.new(FACE)
			add_child(hds[i])
			rects[i].material = hds[i].material
		hds[i].show_planet(PlanetHD.describe(g.db.planets[pi]))
		rects[i].material.set_shader_parameter("lights", clampf((g.rocks.development(pi) - 0.05) * 1.25, 0.0, 1.0))
	if int(shows[i]) != pi:
		shows[i] = pi
		seen[i] = 0.0
		var mat: ShaderMaterial = rects[i].material
		mat.set_shader_parameter("body", BODY)
		mat.set_shader_parameter("tilt", TILT)
		mat.set_shader_parameter("face_k", 1.0)        # seen whole
		mat.set_shader_parameter("ring_in", 50.0)      # no ring here to cast a shadow
		mat.set_shader_parameter("ring_out", 51.0)
	return _baked(rects[i].material)

static func _baked(m: ShaderMaterial) -> bool:
	var r = m.get_shader_parameter("ready")
	return r != null and float(r) > 0.5
