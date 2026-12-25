extends RefCounted
## Steering jets: the small nozzles at a ship's nose, flanks and tail, and the
## short bursts of blue fire they give as it turns, slides, brakes or settles to
## dock: the main engines' flame made small, in the colour of that ship's engines.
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
const Energy := preload("res://src/art/energy.gd")
const KithShips := preload("res://src/factions/kith_ships.gd")
const BLUE := Color("#4d9dff") # the main engines' (art/strikes.gd ENGINE)
const FADE := 0.16             # seconds a flame takes to die back
const FLAME := 1.05            # size of a full flame on a nozzle of size 1 (27 px long)
const FRONT := 1.45            # the brakes at the bow burn bigger
const LAG := 0.3               # seconds of movement a change is measured against
const PUSH := 42.0             # change of speed that opens a valve all the way, px/s
const SPIN := 0.8              # and of turning, rad/s
const LEAST := 0.22            # less than this and a jet stays shut
const RATE := 3.4              # bursts a second while a push goes on
const DUTY := 0.62             # share of each the valve is open
const MAX_FIRE := 48           # flames drawn in a frame
const MOUTH := 1.7             # px from a nozzle's foot to its lip at size 1
const NOZZLE_ZOOM := 0.55      # further out than this others' nozzles are too small to see
const FIRE_ZOOM := 0.3         # and their fire

static var live := {}          # ship -> {p, a, t, v, w, vs, ws, on: [seconds since each jet shut, or -1 open]}
static var drawn := 0
static var glows: Array = []    # [place, radius, colour, strength] this frame, for whoever has a glow layer (voxel_world.gd)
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

## Where bow and tail part, by the jets at the sides: the hull's middle, or
## halfway along the tractor of a ship that pulls its tail behind it.
static func middle(all: Array) -> float:
	var lo := INF
	var hi := -INF
	for n in all:
		if int(n[3]) != 0:
			lo = minf(lo, float(n[0]))
			hi = maxf(hi, float(n[0]))
	return 0.0 if lo <= 0.0 or lo == INF else (lo + hi) * 0.5

## How far open each jet should be, 0 to 1: push, the way the ship is being
## pushed, in its own space (x to the bow) and turn, the way it is being swung.
static func firing(all: Array, push: Vector2, turn: float) -> Array:
	var out: Array = []
	var mid := middle(all)
	for n in all:
		var way := Vector2.from_angle(deg_to_rad(float(n[3])))
		var on := maxf(0.0, -way.dot(push))
		if absf(way.y) > 0.5:
			# a jet to the side at the end of the hull also swings it
			var arm := signf(float(n[0]) - mid) if absf(float(n[0]) - mid) > 12.0 else 0.0
			on += maxf(0.0, -way.y * arm * turn)
		out.append(clampf(on, 0.0, 1.0))
	return out

## Watch a ship (key: anything of its own) and draw its bursts. now: a clock in
## seconds; full: the change of speed that counts as a hard push; live_k: 0 for
## a ship with its engines dead; hold: above 0 the jets also work to keep a
## slide or a turn going, as they must over a deck.
static func work(v, key, hull: String, pos: Vector2, ang: float, sc: float, lift: float, order: float, now: float, full := PUSH, live_k := 1.0, hold := 0.0, col := BLUE):
	var all := nozzles(v, hull)
	if all.is_empty() or not v.has_sprite("vx_fx_exhaust_0"):
		return
	watch(key, all, pos, ang, now, full, live_k, hold)
	fire(v, live[key], all, hull, pos, ang, sc, lift, order, now, col)

## Somebody else's ship, drawn by its owner in one piece: nozzles close up, and
## its bursts from a little further out.
static func other(v, key, hull: String, pos: Vector2, ang: float, sc: float, lift: float, order: float, now: float, zoom: float, col := BLUE):
	if zoom >= NOZZLE_ZOOM:
		fit(v, hull, pos, ang, sc, Color(0, 0, 0, 1), lift, order)
	if zoom >= FIRE_ZOOM:
		work(v, key, hull, pos, ang, sc, lift, order, now, PUSH, 1.0, 0.0, col)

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
		var brake := absf(float(all[i][3])) < 1.0            # these burn steadily
		if float(want[i]) > LEAST and (beat or brake or float(want[i]) > 0.85):
			st.on[i] = -float(want[i])
		else:
			st.on[i] = maxf(0.0, float(st.on[i])) + dt

static func fire(v, st: Dictionary, all: Array, hull: String, pos: Vector2, ang: float, sc: float, lift: float, order: float, now: float, col := BLUE):
	if Engine.get_process_frames() != drawn_at:
		drawn_at = Engine.get_process_frames()
		drawn = 0
		glows.clear()
	var k := size_of(v, hull) * sc
	col = KithShips.flame(hull, col)
	var tint: Color = v.energy(col)
	for i in range(all.size()):
		var on := float(st.on[i])
		if on >= FADE or drawn >= MAX_FIRE:
			continue
		drawn += 1
		var n: Array = all[i]
		var a := ang + deg_to_rad(float(n[3]))
		var out := Vector2.from_angle(a)
		var power := 0.75 + 0.35 * minf(1.0, -on) if on < 0.0 else 0.75 * (1.0 - on / FADE)
		var fk := k * FLAME * power * (FRONT if absf(float(n[3])) < 1.0 else 1.0)
		var at := pos + (Vector2(n[0], n[1]) * sc).rotated(ang) + out * MOUTH * k
		var h := lift + float(n[2]) * sc
		Energy.exhaust(v, at, a + PI, fk, now + i * 0.13, tint, h, order + _over(a) * 0.45)
		v.add_light(at + out * 8.0 * fk, h, 44.0 * fk, Color(col.lightened(0.15), 1.0), 0.8 * power)
		glows.append([at + out * 5.0 * fk - Vector2(0.0, h * float(v.view_tan)), 14.0 * fk, col, 0.6 * power])

## This frame's glows, or none once they are old.
static func glowing() -> Array:
	return glows if Engine.get_process_frames() == drawn_at else []
