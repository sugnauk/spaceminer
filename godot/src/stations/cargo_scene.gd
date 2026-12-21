extends RefCounted
## The base's cargo bay on foot (v0.189, careers/cargo_bay.gd): the crates
## stored at your base stand on the bay's floor grid and block you; cargo
## drones fly each crate between your ship's ramp and its cell when the
## stock changes (the cargo control panel, the auto rules on landing).
##
## home_base.gd owns one of these for its "cargo" room: build() at scene
## build, step() and draw() each frame, blocked() in its walk check.
## The grid: room-local tile (1, 1) is cell (0, 0); one cell is one tile;
## rows fill from the back wall; the east aisle and the south strip by the
## console stay clear.

const T := 24.0
## Crate bodies: ore crates keep their orange with the ore's colour on the
## band; goods take the base's blue family, contraband its magenta (every
## free tint slot of the base is spoken for: home_base.gd SLOT_COLS).
const SLOT_GOODS := 49
const SLOT_ILLICIT := 52
const DRONES := 3
const SPEED := 130.0
const CRUISE := 40.0            # how high a drone flies over the crates
const MAX_ANIM := 12            # more changes than this at once just appear

var host                        # home_base.gd
var g
var room := {}
var origin := Vector2.ZERO      # world position of cell (0, 0)'s top-left corner
var crates: Array = []          # {key, size, p, ang, slot, shown}
var over: Array = []            # crates past the grid: stacked on top
var drones: Array = []          # {p, z, home, path, job, carry}
var jobs: Array = []            # {dir: in|out, key, size, p, ang, slot}
var sig := ""
var poll := 0.0

func _init(h, r: Dictionary):
	host = h
	g = h.g
	room = r
	origin = Vector2((r.rect as Rect2i).position + Vector2i(1, 1)) * T
	for i in range(DRONES):
		var hp := home_p(i)
		drones.append({"p": hp, "z": 4.0, "home": hp, "path": [], "job": {}, "carry": {}})
	refresh(true)

## Cell (x, y)'s centre in the world.
func cell_p(x: float, y: float) -> Vector2:
	return origin + Vector2(x, y) * T

## Where drone i rests: a row of pads in the east aisle by the back wall.
func home_p(i: int) -> Vector2:
	return cell_p(g.cbay.BAY_W + 2.5, 1.0 + 1.6 * i)

## Where drones meet your ship: the foot of its ramp in the next bay, or
## the bay's open east side.
func ramp_p() -> Vector2:
	if host.ship != null:
		return host.ship.ramp_foot()
	return cell_p(g.cbay.BAY_W + 4.5, 8.0)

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
			"p": cell_p(float(c.x) + float(c.w) * 0.5, float(c.y) + float(c.h) * 0.5),
			"ang": PI * 0.5 if str(c.size) == "1x2" and int(c.w) == 2 else 0.0, "w": int(c.w), "h": int(c.h)}
		seen[key] = true
		if was.has(key):
			e.shown = bool(was[key].shown)
		else:
			e.shown = first or jobs.size() >= MAX_ANIM
			if not e.shown:
				jobs.append({"dir": "in", "key": key, "size": e.size, "p": e.p, "ang": e.ang, "slot": e.slot})
		now.append(e)
	if not first:
		for c in crates:
			if not seen.has(str(c.key)):
				# a crate that was still on its way in just stops coming
				jobs = jobs.filter(func(j): return str(j.key) != str(c.key))
				if bool(c.shown) and jobs.size() < MAX_ANIM:
					jobs.append({"dir": "out", "key": str(c.key), "size": c.size, "p": c.p, "ang": c.ang, "slot": c.slot})
	crates = now
	over = []
	for c in lay.overflow:
		over.append({"size": str(c.size), "slot": _slot(c)})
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
	for d in drones:
		if (d.path as Array).is_empty():
			_next(d)
			if (d.path as Array).is_empty():
				d.z = move_toward(float(d.z), 4.0, dt * 30.0)
				continue
		var to: Vector2 = d.path[0]
		var off: Vector2 = to - d.p
		var want_z := CRUISE if off.length() > T * 0.6 else 14.0
		d.z = move_toward(float(d.z), want_z, dt * 60.0)
		var stp := SPEED * dt
		if off.length() <= stp:
			d.p = to
			d.path.pop_front()
			if (d.path as Array).is_empty():
				_arrived(d)
		else:
			d.p = d.p + off.normalized() * stp

func _next(d: Dictionary):
	if not (d.job as Dictionary).is_empty():
		return
	if jobs.is_empty():
		if (d.p as Vector2).distance_to(d.home) > 2.0:
			d.path = [d.home]
		return
	var j: Dictionary = jobs.pop_front()
	d.job = j.duplicate()
	d.job.stage = "fetch"
	d.path = [ramp_p() if str(j.dir) == "in" else j.p]

func _arrived(d: Dictionary):
	var j: Dictionary = d.job
	if j.is_empty():
		return
	if str(j.stage) == "fetch":
		j.stage = "drop"
		d.carry = {"size": j.size, "slot": j.slot, "ang": j.ang}
		d.path = [j.p if str(j.dir) == "in" else ramp_p()]
		return
	if str(j.dir) == "in":
		for c in crates:
			if str(c.key) == str(j.key):
				c.shown = true
		if not g.smoke:
			g.audio.play("tick", Vector2.ZERO, -10.0)
	d.carry = {}
	d.job = {}
	d.path = []

## Busy drones (for the panel and tests).
func busy() -> bool:
	return not jobs.is_empty() or drones.any(func(d): return not (d.job as Dictionary).is_empty())

## Finish every move at once (tests, leaving).
func flush():
	jobs.clear()
	for d in drones:
		d.job = {}
		d.carry = {}
		d.path = []
		d.p = d.home
	for c in crates:
		c.shown = true

# -------------------------------------------------------------------- draw

func draw(v, t: float):
	var vis: Callable = host.visible_at
	var n := 0
	for c in crates:
		if bool(c.shown) and vis.call(c.p, 40.0):
			v.put("vx_cb_crate_" + str(c.size), c.p, float(c.ang), 1.0, Color(float(c.slot) / 255.0, 0, 0, 1), 0.0, c.p.y)
		n += 1
	# what the grid can't hold stands stacked on the back rows
	for i in range(over.size()):
		if crates.is_empty():
			break
		var base: Dictionary = crates[i % crates.size()]
		var o: Dictionary = over[i]
		var lift := 12.0 + 12.0 * float(i / crates.size())
		v.put("vx_cb_crate_" + str(o.size), base.p, 0.0, 0.9, Color(float(o.slot) / 255.0, 0, 0, 1), lift, base.p.y + 0.2)
	for i in range(drones.size()):
		var d: Dictionary = drones[i]
		if not vis.call(d.p, 60.0, CRUISE):
			continue
		var z := float(d.z) + sin(t * 3.0 + i) * 1.2
		if not (d.carry as Dictionary).is_empty():
			var cr: Dictionary = d.carry
			v.put("vx_cb_crate_" + str(cr.size), d.p, float(cr.ang), 0.9, Color(float(cr.slot) / 255.0, 0, 0, 1), maxf(0.0, z - 15.0), d.p.y + 0.3)
		v.put("vx_cb_drone", d.p, 0.0, 1.0, Color(0, 0, 0, 1), z, d.p.y + 0.4)
		v.add_light(d.p, z, 34.0, Color(0.55, 0.9, 1.0), 0.45)
