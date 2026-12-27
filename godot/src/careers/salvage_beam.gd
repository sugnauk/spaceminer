extends RefCounted
## The salvage laser: washing a hull away, patch by patch (salvage.gd owns
## one as `jet`). It is a heavy head on the ship's nose, fixed to one mining
## hardpoint, that swings slowly, and slower still while it burns.
##
##  * Point (mouse, aim stick) and the beam follows your hand at its own pace.
##    With the key or the touch button alone it sweeps rows by itself.
##  * Everything within BRUSH of the spot wears down together, so a sweep
##    leaves a clean path. The hull comes off at salvage.gd scrape_rate(),
##    however you move; only time spent on bare frame is lost.
##  * The ship swings its nose round with the beam (face(), ship.gd).
##  * It hits something: the cut sits on the metal at the height it has there
##    (top), the metal round the spot glows and cools behind it (heat), and
##    each patch that goes jolts the hulk away from you (kick, shove()) and
##    throws a torn piece (strikes.gd tear()).
##  * Feedback: each patch rings a note, higher the longer you keep patches
##    coming; the beam's hiss thins out over bare frame; the last patches glint.
##
## Nothing here is saved: a half worn patch starts over after a load.

const BRUSH := 13.0               # world units the beam washes round its spot,
const WIDER := 0.3                # and that much wider per point of salvage rating over the basic
const CUT_Z := 12.0               # height of the cut over the flight plane: you point at the hull's top
const ARC := 1.3                  # how far the head turns off the nose
const TURN_ON := 0.75             # radians a second, burning
const TURN_OFF := 1.8             # and lining up
const SPEED := 55.0               # how fast the spot crosses a hull, at most
const SHIP_ON := 0.55             # the ship's own turn, burning
const SHIP_OFF := 1.5
const SPOOL := 0.35               # seconds to full beam
const STREAK := 1.6               # seconds a run of patches lasts without a new one
const NOTES := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
const HEAT_UP := 0.3               # seconds under the beam to glowing
const COOL := 1.5                 # and to go dark again once it has moved on
const TEAR := 0.16                # at most one torn piece and jolt in this many seconds
const JOLT := 1.6                 # how far a jolt moves the hulk (looks only), world units
const GLINT := 0.25               # share of the hull left when missed patches show

var g
var sv                            # salvage.gd
var on := false                   # burning
var working := false              # has something to cut (lining up or burning)
var biting := false               # there is hull under the spot
var spool := 0.0
var bite := 0.0                   # biting, eased (sound and sparks)
var ang := 0.0                    # where the head points (world)
var ang_v := 0.0
var reach := 60.0                 # and how far off the spot is
var reach_v := 0.0
var spot := Vector2.ZERO
var want := Vector2.ZERO
var mount := 0
var id := ""                      # the hulk it is on
var wear := {}                    # hulk id -> {block index: share worn}
var heat := {}                    # hulk id -> {block index: how hot its face is, 0..1}
var hit := Vector2.ZERO           # where the beam is seen to strike: the metal being cut nearest the spot,
var top := CUT_Z                  # and how high it stands, both eased
var kick := 0.0                   # the last jolt, dying down
var kick_way := Vector2.ZERO
var kick_id := ""
var tear_t := 0.0
var streak := 0
var streak_t := 0.0
# the sweep it makes by itself
var axis := Vector2.RIGHT         # rows lie across this
var row := INF
var side := 1.0
var left_key := ""
var left_list: Array = []

func _init(game, salvage):
	g = game
	sv = salvage

# ------------------------------------------------------------------ the head

## Where the beam leaves the ship: a mining hardpoint at the nose.
func emitter() -> Vector2:
	var vw = g.vworld
	if vw != null and vw.has_hull():
		var ms: Array = vw.layer.anchor(vw.hull_name(), "muzzle", g.S.player, float(g.S.facing), vw.hull_scale())
		if not ms.is_empty():
			return ms[mount % ms.size()]
	return g.S.player + Vector2.from_angle(float(g.S.facing)) * 10.0

## The jet's width: ships built for salvage wash a wider path.
func brush() -> float:
	return BRUSH * (1.0 + WIDER * maxf(0.0, sv.rating() - sv.BASIC_RATING))

## How far up the screen the cut shows over its place on the flight plane.
func up() -> Vector2:
	return Vector2(0, -CUT_Z * g.vworld.layer.view_tan) if g.vworld != null else Vector2.ZERO

## The place on hulk h that shows at p, where you point: down the line of sight
## to the first metal. Off the hulk, what lies at the height of the cut.
func under(h: Dictionary, p: Vector2) -> Vector2:
	if g.vworld != null:
		var tilt: float = g.vworld.layer.view_tan
		var b: Dictionary = sv.blocks(str(h.model))
		var z: float = float(b.depth) * 1.5 * float(b.fine)
		while z > 0.0:
			var q := p + Vector2(0, z * tilt)
			if sv.height_at(h, q) >= z:
				return q
			z -= 1.5
	return p - up()

## The hardpoint nearest p, held for as long as the beam works.
func _pick_mount(p: Vector2):
	mount = 0
	var vw = g.vworld
	if vw == null or not vw.has_hull():
		return
	var ms: Array = vw.layer.anchor(vw.hull_name(), "muzzle", g.S.player, float(g.S.facing), vw.hull_scale())
	for i in range(ms.size()):
		if (ms[i] as Vector2).distance_to(p) < (ms[mount] as Vector2).distance_to(p) - 1.0:
			mount = i

## Heading the ship should hold for the beam, or null (ship.gd).
func face():
	if not working:
		return null
	var now := float(g.S.facing)
	var to: Vector2 = want - g.S.player
	if to.length() < 12.0:
		return now
	var off := wrapf(to.angle() - now, -PI, PI)
	return now if absf(off) < 0.35 else to.angle()

## The ship's turn rate with the beam working.
func turn_rate(rate: float) -> float:
	return minf(rate * (0.4 if on else 1.0), SHIP_ON if on else SHIP_OFF)

func rest(dt: float):
	_cool(dt, [])
	on = false
	working = false
	biting = false
	id = ""
	row = INF
	spool = maxf(0.0, spool - dt * 5.0)
	bite = maxf(0.0, bite - dt * 5.0)
	streak_t -= dt
	var home := float(g.S.facing)
	ang += clampf(wrapf(home - ang, -PI, PI), -TURN_OFF * dt, TURN_OFF * dt)
	ang_v = 0.0
	reach_v = 0.0

## One value eased towards a goal: speed limit top, no jerks.
static func _ease(diff: float, v: float, top: float, dt: float) -> float:
	var goal := clampf(diff / maxf(dt, 0.18), -top, top)
	return move_toward(v, goal, top * 5.0 * dt) if dt < 0.1 else goal

## A step on hulk h. at: where you point, or null to let it sweep.
func step(dt: float, h: Dictionary, at):
	if str(h.id) != id:
		# another piece: the beam goes out and the head swings over
		id = str(h.id)
		on = false
		row = INF
		side = 1.0
		reach_v = 0.0
		if not working:
			_pick_mount(h.p)
	working = true
	streak_t -= dt
	var from := emitter()
	want = at if at != null else _sweep(h, from)
	var to := want - from
	var a := to.angle()
	# with the hull ahead of the ship the head reaches it even close beside the
	# nose; pointed behind, it waits at the end of its arc for the ship to turn
	var nose := float(g.S.facing)
	var off: Vector2 = want - g.S.player
	if off.length() > 30.0 and absf(wrapf(off.angle() - nose, -PI, PI)) > ARC:
		a = nose + clampf(wrapf(a - nose, -PI, PI), -ARC, ARC)
	var r := clampf(to.length(), 4.0, sv.BEAM_RANGE)
	if not on and spool <= 0.0:
		reach = r                 # the head has only to turn before it lights
	var turn := clampf(SPEED / maxf(reach, 1.0), 0.4, TURN_ON) if on else TURN_OFF
	ang_v = clampf(_ease(wrapf(a - ang, -PI, PI), ang_v, turn, dt), -turn, turn)
	ang = wrapf(ang + ang_v * dt, -PI, PI)
	reach_v = _ease(r - reach, reach_v, SPEED, dt)
	reach += reach_v * dt
	spot = from + Vector2.from_angle(ang) * reach
	if not on:
		on = spot.distance_to(want) < 16.0
	biting = false
	var hot: Array = []
	var was_on := spool > 0.0
	if on:
		spool = minf(1.0, spool + dt / SPOOL)
		hot = _under(h)
		_wash(h, dt)
	_cool(dt, hot)
	_strike(h, hot, dt if was_on else INF)
	bite = move_toward(bite, 1.0 if biting else 0.0, dt * 6.0)

## The beam is as wide as a door, so its middle can be off the edge of what it
## cuts, or over bare frame: it is drawn striking the nearest metal it is on.
func _strike(h: Dictionary, hot: Array, dt: float):
	var to := spot
	if not hot.is_empty() and sv.height_at(h, spot) <= sv.frame_top():
		var bd := INF
		for u in hot:
			var p: Vector2 = sv.block_pos(h, u[0])
			if p.distance_squared_to(spot) < bd:
				bd = p.distance_squared_to(spot)
				to = p
	if dt == INF:
		hit = to
		top = sv.height_at(h, to)
		return
	hit = hit.lerp(to, minf(1.0, dt * 14.0))
	top = lerpf(top, sv.height_at(h, hit), minf(1.0, dt * 14.0))

## The blocks of h the beam is on: [index, how much of it they get].
func _under(h: Dictionary) -> Array:
	var out: Array = []
	for i in blocks_left(h):
		var d: float = spot.distance_to(sv.block_pos(h, i))
		if d < brush():
			out.append([i, 1.0 - 0.75 * d / brush()])
	return out

## The metal under the beam heats up, the rest cools.
func _cool(dt: float, under: Array):
	tear_t = maxf(0.0, tear_t - dt)
	kick = maxf(0.0, kick - dt * 6.0)
	if not under.is_empty():
		if not heat.has(id):
			heat[id] = {}
		for u in under:
			var was := float(heat[id].get(u[0], 0.0))
			heat[id][u[0]] = maxf(was, minf(float(u[1]), was + dt / HEAT_UP))
	var hot := {}
	for u in under:
		hot[u[0]] = true
	for hid in heat.keys():
		var all: Dictionary = heat[hid]
		for i in all.keys():
			if hid == id and hot.has(i):
				continue
			all[i] = float(all[i]) - dt / COOL
			if float(all[i]) <= 0.0:
				all.erase(i)
		sv.worn(hid)
		if all.is_empty():
			heat.erase(hid)

## How far the last jolt has the hulk off its place (looks only).
func shove(hid: String) -> Vector2:
	return kick_way * JOLT * kick if hid == kick_id else Vector2.ZERO

## Full beam on p (dev tools).
func show_at(p: Vector2):
	spot = p
	hit = p
	spool = 1.0
	bite = 1.0
	biting = true

# ------------------------------------------------------------------- sweeping

## Blocks of h not cut yet (kept until one more goes).
func blocks_left(h: Dictionary) -> Array:
	var cut: Array = sv.hulk_state(str(h.id)).cut
	var key := "%s/%d" % [h.id, cut.size()]
	if key != left_key:
		left_key = key
		left_list = range((sv.blocks(str(h.model)).list as Array).size())
		var gone := {}
		for i in cut:
			gone[int(i)] = true
		left_list = left_list.filter(func(i): return not gone.has(i))
	return left_list

## Where the beam goes by itself: along a row across the hull, nearest row
## first, to the next patch still standing; then the next row, back again.
func _sweep(h: Dictionary, from: Vector2) -> Vector2:
	if row == INF:
		axis = (h.p - g.S.player).normalized() if h.p.distance_to(g.S.player) > 1.0 else Vector2.RIGHT
	var across := axis.orthogonal()
	var pts: Array = []
	var first := INF
	var near := Vector2.ZERO
	var nd := INF
	for i in blocks_left(h):
		var p: Vector2 = sv.block_pos(h, i)
		var d := from.distance_to(p)
		if d < nd:
			nd = d
			near = p
		if d <= sv.BEAM_RANGE:
			pts.append(p)
			first = minf(first, p.dot(axis))
	if pts.is_empty():
		return near
	var here := (spot if on else near).dot(across)
	for go in range(3):
		var best := INF
		for p in pts:
			var ahead: float = (p.dot(across) - here) * side
			if row != INF and absf(p.dot(axis) - row) <= brush() * 0.7 and ahead > -4.0:
				best = minf(best, ahead)
		if best < INF:
			return axis * row + across * (here + side * (best + 3.0))
		if go == 0 and row != INF:
			side = -side          # what this row still has is behind
		else:
			row = first + brush() * 0.6
			side = _longer(pts, across, here) if not on else side
	return near

## Which way along the row there is more to do.
func _longer(pts: Array, across: Vector2, here: float) -> float:
	var n := 0
	for p in pts:
		if absf(p.dot(axis) - row) <= brush() * 0.7:
			n += 1 if p.dot(across) > here else -1
	return 1.0 if n >= 0 else -1.0

# -------------------------------------------------------------------- washing

## Wear down what is under the spot. The voxels taken in dt are shared out,
## most to the middle, so moving on early leaves a patch half worn.
func _wash(h: Dictionary, dt: float):
	var b: Dictionary = sv.blocks(str(h.model))
	var hid := str(h.id)
	if not wear.has(hid):
		wear[hid] = {}
	var w: Dictionary = wear[hid]
	var pour: float = dt * sv.scrape_rate(h)
	for _again in range(4):
		var under := _under(h)
		var sum := 0.0
		for u in under:
			sum += float(u[1]) * float(b.list[u[0]].vol)
		if under.is_empty():
			return
		biting = true
		var over := 0.0
		for u in under:
			var i: int = u[0]
			var vol := float(b.list[i].vol)
			var worn := float(w.get(i, 0.0)) + pour * float(u[1]) / sum
			if worn < 1.0:
				w[i] = worn
				continue
			over += (worn - 1.0) * vol
			w.erase(i)
			_patch(h, sv.block_pos(h, i))
			sv.scrape(h, i)
			if sv.stripped(hid):
				wear.erase(hid)
				return
		sv.worn(hid)
		pour = over
		if pour <= 0.01:
			return

## Share of the hull left, half worn patches counted in part.
func left(h: Dictionary) -> float:
	var b: Dictionary = sv.blocks(str(h.model))
	var part := 0.0
	var w: Dictionary = wear.get(str(h.id), {})
	for i in w:
		part += float(w[i]) * float(b.list[i].vol)
	return clampf(sv.hull_left(str(h.id)) - part / maxf(1.0, float(b.total)), 0.0, 1.0)

## A patch is clean: a piece of it tears off, and the hulk feels it.
func _patch(h: Dictionary, p: Vector2):
	if tear_t <= 0.0:
		tear_t = TEAR
		kick_id = str(h.id)
		kick_way = (p - emitter()).normalized()
		kick = 0.0 if g.settings.get("motion", false) else 1.0
		g.strikes.tear(hit, p, kick_way, top, h.p.y)
		g.shake(0.5)
		g.audio.play("hit_hull", p, -15.0, randf_range(0.6, 0.8))
	streak = streak + 1 if streak_t > 0.0 else 0
	streak_t = STREAK
	g.audio.play("wash_tick", p, -13.0, pow(2.0, float(NOTES[mini(streak / 2, NOTES.size() - 1)]) / 12.0))

# -------------------------------------------------------------------- drawing

## Marks over the hull: the ring of the brush filling with the hull done, and
## the patches you missed once most of it is gone.
func draw(dr, h: Dictionary, lw: float):
	var k := left(h)
	var lift := Vector2(0, -top * g.vworld.layer.view_tan) if g.vworld != null else Vector2.ZERO
	dr.ci.draw_arc(spot + lift, brush(), 0, TAU, 28, Color(1.0, 0.8, 0.4, 0.22), lw)
	dr.ci.draw_arc(spot + lift, brush(), -PI * 0.5, -PI * 0.5 + TAU * (1.0 - k), 28, Color(1.0, 0.86, 0.5, 0.95), lw * 1.4)
	if k < GLINT:
		var glow: float = 0.35 + 0.35 * sin(float(g.time) * 5.0)
		for i in blocks_left(h):
			var p: Vector2 = sv.block_pos(h, i) + lift
			dr.ci.draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5, 5)), Color(1.0, 0.9, 0.6, glow), false, lw)
