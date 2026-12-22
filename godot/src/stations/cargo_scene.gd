extends RefCounted
## The base's cargo bay on foot (v0.190, careers/cargo_bay.gd): the crates
## stored at your base stand on the bay's floor grid and block you; cargo
## drones fly each crate between your ship's ramp and its cell when the
## stock changes (the cargo control panel, the auto rules on landing). A
## crate rolls down the ramp, a drone drops on it, shuts its claws, lifts it
## over the others and sets it down in a ring of dust (_next to _step_job).
##
## home_base.gd owns one of these for its "cargo" room: build() at scene
## build, step() and draw() each frame, blocked() in its walk check.
## The grid: room-local tile (1, 1) is cell (0, 0); one cell is one tile;
## rows fill from the back wall; the east aisle and the south strip by the
## console stay clear.

const CargoFx := preload("res://src/art/cargo_fx.gd")

const T := 24.0
## Crate bodies: ore crates keep their orange with the ore's colour on the
## band; goods take the base's blue family, contraband its magenta (every
## free tint slot of the base is spoken for: home_base.gd SLOT_COLS).
const SLOT_GOODS := 49
const SLOT_ILLICIT := 52
const DRONES := 3
const SPEED := 230.0
const ACCEL := 320.0
const GAP_T := 0.7              # s between drones setting off
const CRUISE := 44.0            # how high a drone's claws fly over the floor
const CLIMB := 95.0
const CLAW_T := 0.22            # s the claws take
const RAMP_T := 0.55            # s a crate takes on the ramp
const TALL := {"1x1": 16.0, "1x2": 16.0, "2x2": 22.0}     # crate heights
const MAX_ANIM := 12            # more changes than this at once just appear

var host                        # home_base.gd
var g
var room := {}
var origin := Vector2.ZERO      # world position of cell (0, 0)'s top-left corner
var crates: Array = []          # {key, size, p, ang, slot, shown}
var over: Array = []            # crates past the grid: stacked on top
var drones: Array = []          # {p, z, v, home, i, job, st, t, claw, carry, ramp}
var jobs: Array = []            # {dir: in|out, key, size, p, ang, slot}
var fx := CargoFx.new()
var shade: Node2D               # shadows, over the floor and under everything else
var rolling: Array = []         # crates going up the ramp: {size, kind, slot, ang, t}
var gap := 0.0
var sig := ""
var poll := 0.0

func _init(h, r: Dictionary):
	host = h
	g = h.g
	room = r
	origin = Vector2((r.rect as Rect2i).position + Vector2i(1, 1)) * T
	for i in range(DRONES):
		var hp := home_p(i)
		drones.append({"i": i, "p": hp, "z": 0.0, "v": Vector2.ZERO, "home": hp, "job": {}, "st": "", "t": 0.0, "claw": 0.0, "carry": {}, "ramp": false})
	CargoFx.ore_tints(host.vox, g.db)
	refresh(true)

## Cell (x, y)'s centre in the world.
func cell_p(x: float, y: float) -> Vector2:
	return origin + Vector2(x, y) * T

## Where drone i rests: a row of pads in the east aisle by the back wall.
func home_p(i: int) -> Vector2:
	return cell_p(g.cbay.BAY_W + 2.5, 1.0 + 2.0 * i)

## Where drones meet your ship: the foot of its ramp in the next bay, or
## the bay's open east side.
func ramp_p() -> Vector2:
	if host.ship != null:
		return host.ship.ramp_foot()
	return cell_p(g.cbay.BAY_W + 4.5, 8.0)

## Where a crate leaves or enters the hull (the ramp's top).
func ramp_top() -> Vector2:
	if host.ship != null:
		return host.ship.tile(host.ship.cc, host.ship.deck + 0.25)
	return ramp_p() + Vector2(T, 0)

## The console's spot (room-local tiles), and the grid's floor rows.
static func console_tile() -> Vector2:
	return Vector2(18.6, 13.4)

static func grid_tile(r: Dictionary, q: Vector2i, rows: int, max_rows: int, w: int) -> String:
	var rect: Rect2i = r.rect
	var gx := q.x - rect.position.x - 1
	var gy := q.y - rect.position.y - 1
	if gx < 0 or gy < 0 or gx >= w or gy >= max_rows:
		return ""
	return "vx_cb_floor_cell" if gy < rows else ""

# ------------------------------------------------------------------ crates

func _slot(c: Dictionary) -> int:
	var id := str(c.id)
	if id.begins_with("goods:"):
		return SLOT_GOODS
	if id.begins_with("illicit:"):
		return SLOT_ILLICIT
	return int(c.slot)

## Read the stored lots again; what changed since the last look goes to the
## drones (unless first: then everything just stands there).
func refresh(first := false):
	var lay: Dictionary = g.cbay.layout("base")
	var was := {}
	for c in crates:
		was[str(c.key)] = c
	var now: Array = []
	var seen := {}
	for c in lay.crates:
		var key := "%s|%d|%d|%s" % [str(c.id), int(c.x), int(c.y), str(c.size)]
		var e := {"key": key, "size": str(c.size), "slot": _slot(c),
			"kind": CargoFx.kind(str(c.id)), "p": cell_p(float(c.x) + float(c.w) * 0.5, float(c.y) + float(c.h) * 0.5),
			"ang": PI * 0.5 if str(c.size) == "1x2" and int(c.w) == 2 else 0.0, "w": int(c.w), "h": int(c.h)}
		seen[key] = true
		if was.has(key):
			e.shown = bool(was[key].shown)
		else:
			e.shown = first or jobs.size() >= MAX_ANIM
			if not e.shown:
				jobs.append({"dir": "in", "key": key, "size": e.size, "p": e.p, "ang": e.ang, "slot": e.slot, "kind": e.kind})
		now.append(e)
	if not first:
		for c in crates:
			if not seen.has(str(c.key)):
				# a crate that was still on its way in just stops coming
				jobs = jobs.filter(func(j): return str(j.key) != str(c.key))
				if bool(c.shown) and jobs.size() < MAX_ANIM:
					jobs.append({"dir": "out", "key": str(c.key), "size": c.size, "p": c.p, "ang": c.ang, "slot": c.slot, "kind": c.kind})
	crates = now
	over = []
	for c in lay.overflow:
		over.append({"size": str(c.size), "slot": _slot(c), "kind": CargoFx.kind(str(c.id))})
	sig = _sig()

func _sig() -> String:
	return "%s|%d" % [str(g.cbay.items("base")), g.cbay.rows()]

## Rects of the crates standing on the floor.
func solids() -> Array:
	var out: Array = []
	for c in crates:
		if bool(c.shown):
			var half := Vector2(float(c.w), float(c.h)) * T * 0.5 - Vector2(1.5, 1.5)
			out.append(Rect2(c.p - half, half * 2.0))
	return out

## Does a crate block a walker's box? Crates that dropped onto where you
## stand don't hold you in: you can always step off them.
func blocked(box: Rect2, me: Vector2) -> bool:
	for s in solids():
		if s.intersects(box) and not s.has_point(me):
			return true
	return false

func units() -> int:
	return g.cbay.units_at("base")

# ------------------------------------------------------------------ drones

func step(dt: float):
	poll -= dt
	if poll <= 0.0:
		poll = 0.4
		if _sig() != sig:
			refresh()
	fx.step(dt)
	gap -= dt
	for r in rolling:
		r.t = float(r.t) + dt / RAMP_T
	rolling = rolling.filter(func(r): return float(r.t) < 1.0)
	for d in drones:
		d.t = float(d.t) + dt
		if (d.job as Dictionary).is_empty():
			_next(d)
		if (d.job as Dictionary).is_empty():
			# home, and down onto the pad
			var there := _fly(d, d.home, dt)
			d.z = move_toward(float(d.z), 0.0 if there else CRUISE, dt * CLIMB * 0.6)
			d.claw = move_toward(float(d.claw), 0.0, dt / CLAW_T)
		else:
			_step_job(d, dt)
	if shade != null:
		shade.queue_redraw()

func _next(d: Dictionary):
	if jobs.is_empty() or gap > 0.0:
		return
	gap = GAP_T
	d.job = (jobs.pop_front() as Dictionary).duplicate()
	_go(d, "fetch")

func _go(d: Dictionary, st: String):
	d.st = st
	d.t = 0.0

## Fly towards `to`, speeding up and braking. True once there.
func _fly(d: Dictionary, to: Vector2, dt: float) -> bool:
	var off: Vector2 = to - d.p
	var far := off.length()
	var want := off.normalized() * minf(SPEED, sqrt(2.0 * ACCEL * 0.8 * far))
	d.v = (d.v as Vector2).move_toward(want, ACCEL * 1.6 * dt)
	if far <= maxf(1.0, (d.v as Vector2).length() * dt):
		d.p = to
		d.v = Vector2.ZERO
		return true
	d.p = d.p + (d.v as Vector2) * dt
	return false

## One drone works at the ramp at a time; the next hangs back.
func _wait_ramp(d: Dictionary) -> bool:
	if bool(d.ramp):
		return false
	if (d.p as Vector2).distance_to(ramp_p()) > T * 3.5:
		return false
	for o in drones:
		if bool(o.ramp):
			return true
	d.ramp = true
	return false

## A job, stage by stage: fetch (fly there), take (down, claws shut), up,
## bring (fly), put (down, claws open), clear (up again).
func _step_job(d: Dictionary, dt: float):
	var j: Dictionary = d.job
	var at_ramp: bool = (str(j.dir) == "in") == (str(d.st) in ["fetch", "take", "up"])
	var to: Vector2 = ramp_p() if at_ramp else j.p
	var tall: float = TALL[str(j.size)]
	match str(d.st):
		"fetch", "bring":
			d.z = move_toward(float(d.z), CRUISE + 6.0 * int(d.i), dt * CLIMB)
			if at_ramp and _wait_ramp(d):
				d.v = (d.v as Vector2).move_toward(Vector2.ZERO, ACCEL * 2.0 * dt)
				d.p = d.p + (d.v as Vector2) * dt
				return
			if _fly(d, to, dt):
				_go(d, "take" if str(d.st) == "fetch" else "put")
		"take":
			# a crate for the bay comes down the ramp to meet the drone
			if at_ramp:
				j.out = minf(1.0, float(j.get("out", 0.0)) + dt / RAMP_T)
			d.z = move_toward(float(d.z), tall, dt * CLIMB)
			if float(d.z) > tall or float(j.get("out", 1.0)) < 1.0:
				return
			d.claw = move_toward(float(d.claw), 1.0, dt / CLAW_T)
			if float(d.claw) >= 1.0:
				d.carry = {"size": j.size, "slot": j.slot, "ang": j.ang, "kind": j.kind}
				j.erase("out")
				_go(d, "up")
				_sound(-14.0)
		"up", "clear":
			d.z = move_toward(float(d.z), CRUISE, dt * CLIMB)
			d.claw = move_toward(float(d.claw), 1.0 if str(d.st) == "up" else 0.0, dt / CLAW_T)
			if float(d.z) >= CRUISE - 1.0:
				d.ramp = false
				if str(d.st) == "up":
					_go(d, "bring")
				else:
					d.job = {}
					_go(d, "")
		"put":
			d.z = move_toward(float(d.z), tall, dt * CLIMB * 0.8)
			if float(d.z) > tall:
				return
			fx.puff(to, 24.0 if str(j.size) == "2x2" else 17.0)
			_sound(-10.0)
			d.carry = {}
			if at_ramp:
				rolling.append({"size": j.size, "slot": j.slot, "ang": j.ang, "kind": j.kind, "t": -0.25})
			else:
				for c in crates:
					if str(c.key) == str(j.key):
						c.shown = true
			_go(d, "clear")

func _sound(db: float):
	if not g.smoke:
		g.audio.play("tick", Vector2.ZERO, db)

## Busy drones (for the panel and tests).
func busy() -> bool:
	return not jobs.is_empty() or drones.any(func(d): return not (d.job as Dictionary).is_empty())

## Finish every move at once (tests, leaving).
func flush():
	jobs.clear()
	rolling.clear()
	for d in drones:
		d.job = {}
		d.carry = {}
		d.ramp = false
		d.st = ""
		d.claw = 0.0
		d.v = Vector2.ZERO
		d.p = d.home
		d.z = 0.0
	for c in crates:
		c.shown = true

# -------------------------------------------------------------------- draw

func _crate(v, c: Dictionary, p: Vector2, sc: float, lift: float, order: float):
	v.put("vx_cb_%s_%s" % [str(c.kind), str(c.size)], p, float(c.ang), sc, Color(float(c.slot) / 255.0, 0, 0, 1), lift, order)

func draw(v, t: float):
	if shade == null and host.world != null:
		shade = Node2D.new()
		shade.draw.connect(_draw_shade)
		host.world.add_child.call_deferred(shade)
		# just over the baked floors, under the walls and everything standing
		host.world.move_child.call_deferred(shade, host.wvox.get_index())
	var vis: Callable = host.visible_at
	for c in crates:
		if bool(c.shown) and vis.call(c.p, 40.0):
			_crate(v, c, c.p, 1.0, 0.0, c.p.y)
	# what the grid can't hold stands stacked on the back rows
	for i in range(over.size()):
		if crates.is_empty():
			break
		var base: Dictionary = crates[i % crates.size()]
		var o: Dictionary = over[i]
		v.put("vx_cb_%s_%s" % [str(o.kind), str(o.size)], base.p, 0.0, 0.9, Color(float(o.slot) / 255.0, 0, 0, 1), float(TALL[str(base.size)]) + 15.0 * float(i / crates.size()), base.p.y + 0.2)
	for r in rolling:
		_on_ramp(v, r, 1.0 - clampf(float(r.t), 0.0, 1.0))
	for d in drones:
		if not vis.call(d.p, 60.0, CRUISE):
			continue
		var resting: bool = (d.job as Dictionary).is_empty() and float(d.z) < 1.0
		var z := float(d.z) + (0.0 if resting else sin(t * 3.0 + int(d.i)) * 0.8)
		var j: Dictionary = d.job
		if j.has("out"):
			_on_ramp(v, j, float(j.out))
		if not (d.carry as Dictionary).is_empty():
			# it swings a little behind the drone
			var cr: Dictionary = d.carry
			var hang: float = maxf(0.0, z - float(TALL[str(cr.size)]))
			_crate(v, cr, d.p - (d.v as Vector2) * 0.02, 1.0, hang, d.p.y + 0.3)
		var frame := 0 if resting else int(t * 26.0 + int(d.i)) % 4
		v.put("vx_cb_drone_%s_%d" % ["shut" if float(d.claw) > 0.5 else "open", frame], d.p, clampf((d.v as Vector2).x * 0.0008, -0.14, 0.14), 1.0, Color(0, 0, 0, 1), z, d.p.y + 0.4)
		v.add_light(d.p + Vector2(0, 6), z * 0.5, 40.0, Color(1.0, 0.8, 0.45) if str(d.st) in ["take", "put"] else Color(0.55, 0.9, 1.0), 0.2 if resting else 0.6)
	fx.draw(v)

## A crate k of the way down your ship's ramp.
func _on_ramp(v, c: Dictionary, k: float):
	var p := ramp_top().lerp(ramp_p(), k * k * (3.0 - 2.0 * k))
	_crate(v, c, p, 1.0 if host.ship == null else 0.75 + 0.25 * k, 6.0 * (1.0 - k), p.y)

func _draw_shade():
	for c in crates:
		if bool(c.shown):
			CargoFx.shadow(shade, (c.p as Vector2) + Vector2(5.0, 7.0), Vector2(float(c.w), float(c.h)) * T, 0.0, 0.5)
	for d in drones:
		var z := float(d.z)
		if not (d.carry as Dictionary).is_empty():
			var size := Vector2(2, 2) * T if str(d.carry.size) == "2x2" else Vector2(1, 2 if str(d.carry.size) == "1x2" else 1) * T
			if absf(float(d.carry.ang)) > 0.1:
				size = Vector2(size.y, size.x)
			CargoFx.shadow(shade, d.p, size, maxf(0.0, z - float(TALL[str(d.carry.size)])))
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			CargoFx.shadow_round(shade, (d.p as Vector2) + q * 12.7, 7.5, z + 8.0)
		CargoFx.shadow(shade, d.p, Vector2(12, 16), z + 6.0, 0.36)
