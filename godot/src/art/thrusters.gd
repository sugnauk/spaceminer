extends RefCounted
## Steering jets: the small nozzles at a ship's nose, flanks and tail, and the
## short bursts of gas they give as it turns, slides, brakes or settles to dock.
## Static and visual only: nothing here steers, and nothing costs fuel.
##
## Each hull's manifest says where its nozzles are ("rcs", found in the hull's
## own voxels by art/voxel/pipeline/rcs.py). fit() draws the nozzles and
## ship_parts.gd put_hull() calls it, so a hull drawn that way has them.
## work() watches how a ship really moves from one frame to the next and fires
## the jets that would push it so: a burst at the bow and the opposite one at
## the stern to start a turn, the other two to stop it, one whole side to slide
## away from, the pair on the bow to brake.

const STD := "vx_rcs_std"
const LOW := "vx_rcs_low"
const GAS := "vx_fx_rcs_%d"
const BURN := 3                # frames of the gas with the valve open
const FRAMES := 7
const FADE := 0.28             # seconds the gas takes to thin out
const LAG := 0.3               # seconds of movement a change is measured against
const PUSH := 42.0             # change of speed that opens a valve all the way, px/s
const SPIN := 0.8              # and of turning, rad/s
const LEAST := 0.22            # less than this and a jet stays shut
const RATE := 3.4              # bursts a second while a push goes on
const DUTY := 0.62             # share of each the valve is open
const MAX_GAS := 48            # bursts drawn in a frame
const MOUTH := 1.7             # px from a nozzle's foot to its lip at size 1
const NOZZLE_ZOOM := 0.55      # further out than this others' nozzles are too small to see
const GAS_ZOOM := 0.3          # and their gas

static var live := {}          # ship -> {p, a, t, v, w, vs, ws, on: [seconds since each jet shut, or -1 open]}
static var drawn := 0
static var drawn_at := -1

## The hull's nozzles: [x, y, height, way (radians)] in game px at scale 1.
static func nozzles(v, hull: String) -> Array:
	var s = v.sprite(hull)
	return [] if s == null else s.anchors.get("rcs", [])

static func size_of(v, hull: String) -> float:
	return float(v.sprite(hull).get("rcs_k", 1.0))

## The nozzles themselves on a hull drawn at pos.
static func fit(v, hull: String, pos: Vector2, ang: float, sc: float, paint: Color, lift: float, order: float):
	var all := nozzles(v, hull)
	if all.is_empty():
		return
	var name := LOW if v.sprite(hull).get("rcs_low", false) else STD
	var s = v.sprite(name)
	if s == null:
		return
	var k := size_of(v, hull) * sc
	var half := float(s.depth) * float(s.get("fine", 1.0)) * 0.75
	for n in all:
		var a := ang + deg_to_rad(float(n[3]))
		var at := pos + (Vector2(n[0], n[1]) * sc).rotated(ang)
		v.put(name, at, a, k, paint, lift + float(n[2]) * sc - half * k, order + _over(a) * 0.4)

## In front of the hull or behind it, seen from above and a little south.
static func _over(a: float) -> float:
	return 1.0 if sin(a) > 0.1 else -1.0

## How far open each jet should be, 0 to 1: push, the way the ship is being
## pushed, in its own space (x to the bow) and turn, the way it is being swung.
static func firing(all: Array, push: Vector2, turn: float) -> Array:
	var out: Array = []
	for n in all:
		var way := Vector2.from_angle(deg_to_rad(float(n[3])))
		var on := maxf(0.0, -way.dot(push))
		if absf(way.y) > 0.5:
			# a jet to the side at the end of the hull also swings it
			var arm := signf(float(n[0])) if absf(float(n[0])) > 12.0 else 0.0
			on += maxf(0.0, -way.y * arm * turn)
		out.append(clampf(on, 0.0, 1.0))
	return out

## Watch a ship (key: anything of its own) and draw its bursts. now: a clock in
## seconds; full: the change of speed that counts as a hard push; live_k: 0 for
## a ship with its engines dead; hold: above 0 the jets also work to keep a
## slide or a turn going, as they must over a deck.
static func work(v, key, hull: String, pos: Vector2, ang: float, sc: float, lift: float, order: float, now: float, full := PUSH, live_k := 1.0, hold := 0.0):
	var all := nozzles(v, hull)
	if all.is_empty() or not v.has_sprite(GAS % 0):
		return
	watch(key, all, pos, ang, now, full, live_k, hold)
	puffs(v, live[key], all, hull, pos, ang, sc, lift, order, now)

## Somebody else's ship, drawn by its owner in one piece: nozzles close up, and
## its bursts from a little further out.
static func other(v, key, hull: String, pos: Vector2, ang: float, sc: float, lift: float, order: float, now: float, zoom: float):
	if zoom >= NOZZLE_ZOOM:
		fit(v, hull, pos, ang, sc, Color(0, 0, 0, 1), lift, order)
	if zoom >= GAS_ZOOM:
		work(v, key, hull, pos, ang, sc, lift, order, now)

static func watch(key, all: Array, pos: Vector2, ang: float, now: float, full := PUSH, live_k := 1.0, hold := 0.0):
	var st: Dictionary = live.get(key, {})
	var dt := now - float(st.get("t", -99.0))
	if st.is_empty() or dt < 0.0 or dt > 0.5 or st.on.size() != all.size():
		if live.size() > 160:
			for k in live.keys():
				if absf(now - float(live[k].t)) > 5.0:
					live.erase(k)
		var on: Array = []
		on.resize(all.size())
		on.fill(9.0)
		live[key] = {"p": pos, "a": ang, "t": now, "v": null, "w": 0.0, "vs": Vector2.ZERO, "ws": 0.0, "on": on}
		return
	if dt < 0.001:
		return
	var vel := (pos - (st.p as Vector2)) / dt
	var w := wrapf(ang - float(st.a), -PI, PI) / dt
	st.p = pos
	st.a = ang
	st.t = now
	if st.v == null or (vel - (st.v as Vector2)).length() > full * 40.0:       # just seen, or moved by hand
		st.vs = vel
		st.ws = w
	st.v = vel
	var k := 1.0 - exp(-dt / LAG)
	st.vs = (st.vs as Vector2).lerp(vel, k)
	st.ws = lerpf(float(st.ws), w, k)
	var push := (vel - (st.vs as Vector2)).rotated(-ang) / full
	var swing := (w - float(st.ws)) / SPIN
	if hold > 0.0:
		push.y += vel.rotated(-ang).y / full * hold
		swing += w / SPIN * hold
	var want := firing(all, push.limit_length(1.0) * live_k, clampf(swing, -1.0, 1.0) * live_k)
	for i in range(all.size()):
		var beat := fposmod(now * RATE + i * 0.31, 1.0) < DUTY
		if float(want[i]) > LEAST and (beat or float(want[i]) > 0.85):
			st.on[i] = -float(want[i])
		else:
			st.on[i] = maxf(0.0, float(st.on[i])) + dt

static func puffs(v, st: Dictionary, all: Array, hull: String, pos: Vector2, ang: float, sc: float, lift: float, order: float, now: float):
	if Engine.get_process_frames() != drawn_at:
		drawn_at = Engine.get_process_frames()
		drawn = 0
	var low: bool = v.sprite(hull).get("rcs_low", false)
	var k := size_of(v, hull) * sc
	var s = v.sprite(GAS % 0)
	var long := float(s.w) * float(s.get("fine", 1.0)) * 1.5
	var half := float(s.depth) * float(s.get("fine", 1.0)) * 0.75
	for i in range(all.size()):
		var on := float(st.on[i])
		if on >= FADE or drawn >= MAX_GAS:
			continue
		drawn += 1
		var n: Array = all[i]
		var a := ang + deg_to_rad(float(n[3]))
		var out := Vector2.from_angle(a)
		var fr := posmod(int(now * 20.0) + i, BURN) if on < 0.0 else BURN + int(on / FADE * (FRAMES - BURN))
		var gk := k * (0.65 if low else 1.0) * (0.7 + 0.4 * minf(1.0, -on) if on < 0.0 else 1.0)
		var at := pos + (Vector2(n[0], n[1]) * sc).rotated(ang) + out * (MOUTH * k + long * 0.5 * gk)
		v.put(GAS % fr, at, a, gk, Color(0, 0, 0, 1), lift + float(n[2]) * sc - half * gk, order + _over(a) * 0.45)
		if on < 0.0 and i < 4 and not low:
			v.add_light(at, lift + 6.0, 26.0 * k, Color(0.55, 0.78, 1.0), 0.5)
