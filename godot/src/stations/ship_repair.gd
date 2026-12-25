extends RefCounted
## Battle damage aboard: you walk your ship and mend it by hand. One per
## hangar.gd room with a deck in it (room.repair), out in space and docked.
## What there is to mend, its price and its effect are in flight/damage.gd
## (spots(), fix()); this is where it is on the deck and the work itself.
##
##  * Holes are where the shots landed: each wound's place on the hull is
##    taken to the nearest free deck and cut into the floor tiles there
##    (bite()), so you look out through it. Hold interact to weld a plate on.
##  * Fires burn beside the holes that lit them. Hold interact to spray them.
##    They hurt to stand in, and go out by themselves in a room without air.
##  * Fuses: a box in the deck per subsystem. Pull the burnt fuse, seat the new
##    one, close the lid: three presses.
##  * Air (in space only): each room has its own, leaks it through its holes,
##    gets some back from life support and shares it through open bulkhead
##    doors. Shut a door and the rooms behind it keep theirs. Low air slows
##    you and wears you down; a helmet has HELMET_AIR seconds of its own.
##    It never kills you.
##
## Letting go keeps the progress. A companion bot works through the list by
## itself (companions.gd step_crew). What spreads, and the rooms, their air and
## their doors, are flight/spread.gd: it goes on while you walk about in here.

const Packed := preload("res://src/art/packed_tex.gd")
const Spread := preload("res://src/flight/spread.gd")
const HullMarks := preload("res://src/art/hull_marks.gd")
const Voxel := preload("res://src/art/voxel.gd")
const Blasts := preload("res://src/art/blasts.gd")
const Style := preload("res://src/ui/ui_style.gd")

const T := 24.0
const Z := 9.0                   # the deck (ship_layout.gd DECK_Z)
const PLAIN := Color(56.0 / 255.0, 0, 0, 1)

const WELD_T := 3.6              # seconds of welding for the biggest hole
const SPRAY_T := 2.4
const FUSE_T := 0.55             # each of a fuse's three steps
const REACH := 13.0              # how far past a spot's edge you can work on it
const HOLE_R := Vector2(9.0, 17.0)      # smallest and biggest hole (world units)
const FIRE_R := 13.0             # this close burns
const BURN := 5.0                # health a second in a fire
const HURT_MAX := Spread.HURT_MAX
const THIN := Spread.THIN        # low air
const NO_FIRE := Spread.NO_FIRE  # too thin for a fire
const LOW_PACE := 0.65

var room                         # hangar.gd
var g
var ship                         # its ShipLayout
var dm                           # flight/damage.gd
var sp                           # flight/spread.gd
var free: Array = []             # deck you can walk to: half-tile nodes
var holes: Array = []            # {id, p, r, w}
var fires: Array = []            # {id, p, w}
var tiles := {}                  # deck tile -> [holes over it], for the floor's drawing
var sig := 0                     # what the above were made from
var rooms: Array = []            # {name, r0, r1, air}
var doors: Array = []            # {r, p, shut, k}
var work := {}                   # what you are doing: {id, kind, p, r, t}
var prog := {}                   # spot id -> 0..1 done
var step_of := {}                # fuse id -> 0 burnt, 1 pulled, 2 new one in
var shut_t := {}                 # fuse id -> seconds its closed lid still shows
var breath := Spread.HELMET_AIR
var warned := ""
var bits: Array = []             # {n, p, z, v, vz, t, life, s}
var acc := 0.0
var rng := RandomNumberGenerator.new()

func _init(r):
	room = r
	g = r.g
	ship = r.ship
	dm = g.damage
	sp = dm.spread
	rng.seed = 811
	_plan_rooms()
	if not room.aboard:
		sp.port()                        # the ground crew saw to the fires
	place()
	breath = breath_max()

func done():
	dm.places = {}

# ------------------------------------------------------------ where it is

## Where a wound would be if the deck reached that far.
func over(w: Dictionary) -> Vector2:
	var m := "vx_ship_" + str(room.hull_key)
	var half: Vector2 = room.hull_dims(m) * Voxel.VOXEL * room.fit_scale(m) * 0.5
	return room.hull_p() + (Vector2(float(w.x), float(w.y)) * half).rotated(-PI * 0.5)

static func hole_r(w: Dictionary) -> float:
	return lerpf(HOLE_R.x, HOLE_R.y, clampf(float(w.k), 0.0, 1.0))

## Every half-tile you can stand on, walked to from the pilot's seat.
func _walk_deck():
	free.clear()
	var at := func(n: Vector2i) -> Vector2: return ship.tile(ship.cc + n.x * 0.5, n.y * 0.5)
	var seen := {}
	var todo: Array = []
	var from: Vector2 = ship.seat_p + Vector2(0, 14)
	var c0 := Vector2i(0, roundi((from.y - ship.o.y) / T * 2.0))
	for d in [0, 1, 2, -1, 3]:
		for x in [0, 1, -1]:
			var n0 := c0 + Vector2i(x, d)
			if todo.is_empty() and not room.blocked(at.call(n0), 5.0):
				todo.append(n0)
				seen[n0] = true
	while not todo.is_empty():
		var n: Vector2i = todo.pop_back()
		var p: Vector2 = at.call(n)
		if p.y < ship.tile(0, ship.deck).y - 4.0 and p.y > ship.seat_p.y - 10.0:       # not down the ramp, nor under the bow
			free.append(p)
			for d in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var q := n + (d as Vector2i)
				if not seen.has(q):
					seen[q] = true
					if not room.blocked(at.call(q), 5.0):
						todo.append(q)

## Nearest free deck to p that keeps `gap` from what is there already. It
## settles for less room before it settles for none.
func _spot(p: Vector2, taken: Array, r: float) -> Vector2:
	for k in [1.0, 0.7, 0.45, 0.0]:
		var best := Vector2.INF
		var bd := INF
		for q in free:
			var d: float = (q as Vector2).distance_squared_to(p)
			if room.blocked(q + Vector2(0, r + 3.0), 3.0):
				d += 1600.0                   # the wall in front of it would hide it
			if d >= bd:
				continue
			if taken.any(func(t): return (t[0] as Vector2).distance_to(q) < (float(t[1]) + r) * k):
				continue
			if k > 0.5 and doors.any(func(dr): return absf(dr.p.y - q.y) < 9.0 and absf(dr.p.x - q.x) < 20.0):
				continue
			bd = d
			best = q
		if best != Vector2.INF:
			return best
	return p

func _sig() -> int:
	return hash([dm.wounds().map(func(w): return [w.s, w.x, w.y, roundi(float(w.k) * 12.0), w.p, float(w.f) > 0.0]), dm.fires().map(func(f): return f.s)])

## Find each hole and fire its place on the deck.
func place():
	sig = _sig()
	var old := {}
	for h in holes + fires:
		old[h.id] = h.p
	holes.clear()
	fires.clear()
	tiles.clear()
	dm.places = {}
	if dm.wounds().is_empty() and dm.fires().is_empty():
		return
	if free.is_empty():
		_walk_deck()
	var taken: Array = [[ship.seat_p + Vector2(0, 12), 16.0]]
	for id in dm.SPOT_ORDER:
		if id != "":
			taken.append([dm.spot_pos(ship, id), 11.0])
	for w in dm.wounds():
		var id := "hole:%d" % int(w.s)
		var r := hole_r(w)
		var p: Vector2 = old[id] if old.has(id) else _spot(over(w), taken, r)
		taken.append([p, r])
		holes.append({"id": id, "p": p, "r": r, "w": w})
		if room.aboard:
			w.r = room_at(p)
		dm.places[id] = p
		if not w.p:
			for c in range(floori((p.x - r * 1.9 - ship.o.x) / T), floori((p.x + r * 1.9 - ship.o.x) / T) + 1):
				for q in range(floori((p.y - r * 1.9 - ship.o.y) / T), floori((p.y + r * 1.9 - ship.o.y) / T) + 1):
					if not tiles.has(Vector2i(c, q)):
						tiles[Vector2i(c, q)] = []
					tiles[Vector2i(c, q)].append(holes.back())
	for f in dm.fires():
		var id2 := "fire:%d" % int(f.s)
		var mid := middle(sp.room_of(f) if room.aboard else 0)
		var from: Vector2 = dm.places["hole:%d" % int(f.s)] if dm.places.has("hole:%d" % int(f.s)) else mid
		var p2: Vector2 = old[id2] if old.has(id2) else _spot(from + (mid - from).limit_length(26.0), taken, 12.0)
		taken.append([p2, 12.0])
		fires.append({"id": id2, "p": p2, "w": f})
		dm.places[id2] = p2

## The middle of a room's deck.
func middle(i: int) -> Vector2:
	var rm: Dictionary = rooms[clampi(i, 0, rooms.size() - 1)]
	return ship.tile(ship.cc, (float(rm.r0) + float(rm.r1)) * 0.5)

# ------------------------------------------------------------------- rooms

func _plan_rooms():
	if room.aboard:
		sp.plan(ship)
		rooms = sp.rooms
		doors = sp.doors
	else:
		rooms = Spread.rooms_of(ship)
		doors = Spread.doors_of(rooms)
	for d in doors:
		d.p = ship.tile(ship.door_x(int(d.r)), d.r)
		d.all = [d.p] + ship.drawn.get("ways", {}).get(int(d.r), []).map(func(c): return ship.tile(c + 0.5, d.r))   # (they shut together)

func room_at(p: Vector2) -> int:
	var y: float = (p.y - ship.o.y) / T
	for i in range(rooms.size()):
		if y < float(rooms[i].r1):
			return i
	return rooms.size() - 1

func air_at(p: Vector2) -> float:
	return float(rooms[room_at(p)].air) if room.aboard else 1.0

func step_air(dt: float):
	sp.step_air(dt)

func toggle(i: int):
	var d: Dictionary = doors[i]
	d.shut = not d.shut
	var y: float = room.player.p.y - d.p.y
	if d.shut and absf(y) < 13.0:             # out of the doorway
		var by: Vector2 = d.all.reduce(func(a, b): return a if a.distance_to(room.player.p) < b.distance_to(room.player.p) else b)
		room.player.p = by + Vector2(0, 13.0 if y >= 0.0 else -13.0)
	dm.st().shut = doors.filter(func(q): return q.shut).map(func(q): return q.r)
	g.audio.play("clamp", Vector2.ZERO, -4.0)

## The doors of the deck (gangway.gd) that stand in this bulkhead.
func leaves(d: Dictionary) -> Array:
	return ship.way.doors.filter(func(w): return int(w.r) == int(d.r))

func blocks(box: Rect2) -> bool:
	for d in doors:
		if d.shut and leaves(d).any(func(w): return Rect2(w.p - Vector2(w.half + 4.0, 5), Vector2(w.half * 2.0 + 8.0, 10)).intersects(box)):
			return true
	return false

# --------------------------------------------------------------------- you

func suited() -> bool:
	return sp.suited()

func breath_max() -> float:
	return Spread.HELMET_AIR if suited() else Spread.BREATH

## How fast you walk: slower with nothing to breathe.
func pace() -> float:
	return LOW_PACE if room.aboard and breath <= 0.0 and air_at(room.player.p) < THIN else 1.0

func _step_you(dt: float):
	var p: Vector2 = room.player.p
	if air_at(p) < THIN:
		breath = maxf(0.0, breath - dt)
		if warned == "":
			warned = "in"
			g.audio.play("alert", Vector2.ZERO, -8.0)
			g.notify("Hardly any air in here: %s" % ("your helmet has %d s" % int(breath) if suited() else "you have no helmet on. Seal the hole or get behind a door"), Color("#7fd8ff"))
		if breath <= 0.0:
			sp.hurt_you(Spread.GASP * dt)
			if warned == "in":
				warned = "out"
				g.notify("Out of air: get to a room that has some", Color("#ff8a4a"))
	else:
		breath = minf(breath_max(), breath + dt * 12.0)
		if breath >= breath_max():
			warned = ""
	for f in fires:
		if p.distance_to(f.p) < FIRE_R:
			sp.hurt_you(BURN * dt)

# -------------------------------------------------------------------- work

## What you can put your hands on from p, as a hangar "near" entry, or null.
func near(p: Vector2):
	var best = null
	var bd := INF
	for s in dm.spots():
		var at: Vector2 = dm.spot_pos(ship, str(s.id))
		var r := HOLE_R.y if not s.has("w") else (12.0 if str(s.kind) == "fire" else hole_r(s.w))
		var d: float = p.distance_to(at) - r
		if d < REACH and d < bd:
			bd = d
			best = {"kind": "repair", "id": str(s.id), "p": at, "r": r, "spot": s, "label": g.controls.fill(label(s))}
	return best

## A bulkhead door, offered while there is a reason to shut it.
func near_door(p: Vector2):
	for i in range(doors.size()):
		var d: Dictionary = doors[i]
		if p.distance_to(d.p) < 21.0 and room.aboard and (d.shut or not dm.open_wounds().is_empty() or not fires.is_empty()):
			return {"kind": "bulkhead", "i": i, "p": d.p, "label": g.controls.fill("{interact} Open the bulkhead door" if d.shut else "{interact} Shut the bulkhead door")}
	return null

func label(s: Dictionary) -> String:
	var c: float = dm.fix_cost(s)
	var cost := "  ·  %s CR" % g.fmt(c) if c > 0.0 else ""
	match str(s.kind):
		"fire":
			return "{interact} Hold to put the fire out"
		"hole":
			return "{interact} Hold to weld a plate over the hole" + cost
	return "{interact} " + ["Pull the burnt fuse", "Put the new fuse in", "Close the %s" % str(s.name)][int(step_of.get(str(s.id), 0))] + cost

func busy() -> bool:
	return not work.is_empty()

func start(nr: Dictionary) -> bool:
	if busy():
		return false
	var why: String = dm.fix_lock(nr.spot)
	if why != "":
		g.notify(why, Color("#ff8a4a"))
		return false
	work = {"id": str(nr.id), "kind": str(nr.spot.kind), "p": nr.p, "r": nr.r, "t": 0.0}
	var to: Vector2 = nr.p - room.player.p
	if to.length() > 1.0:
		room.player.face = to.angle()
	g.audio.play("clamp" if work.kind != "fire" else "tin_steam", Vector2.ZERO, -8.0)
	return true

func _need() -> float:
	return SPRAY_T if work.kind == "fire" else lerpf(WELD_T * 0.6, WELD_T, inverse_lerp(HOLE_R.x, HOLE_R.y, float(work.r)))

## Still at it? On touch a tap keeps you going until you walk off.
func _holding() -> bool:
	if g.touch:
		return g.controls.move_vector().length() < 0.4
	return g.smoke or Input.is_action_pressed("interact")

func _step_work(dt: float):
	if work.is_empty():
		return
	var id := str(work.id)
	if dm.spot_by_id(id).is_empty():          # a bot got there first, or the fire died
		work = {}
		return
	work.t = float(work.t) + dt
	if work.kind == "fuse":
		if float(work.t) >= FUSE_T:
			step_of[id] = int(step_of.get(id, 0)) + 1
			work = {}
			g.audio.play("clamp", Vector2.ZERO, -6.0)
			if int(step_of[id]) >= 3:
				step_of.erase(id)
				if dm.fix(id):
					shut_t[id] = 20.0
		return
	if not _holding():
		work = {}
		return
	prog[id] = float(prog.get(id, 0.0)) + dt / _need()
	if fmod(float(work.t), 0.5) < dt:
		g.audio.play("gun_weld" if work.kind == "hole" else "tin_steam", Vector2.ZERO, -12.0)
	if float(prog[id]) >= 1.0:
		prog.erase(id)
		work = {}
		dm.fix(id)

func progress() -> float:
	if work.is_empty():
		return 0.0
	return clampf(float(work.t) / FUSE_T if work.kind == "fuse" else float(prog.get(work.id, 0.0)), 0.0, 1.0)

## Your pose while you work ("" = your own).
func pose() -> String:
	if work.is_empty():
		return ""
	var hand := int(float(room.t) * 6.0) % 2
	match str(work.kind):
		"hole":
			return "act:work%d:kneel:low_torch_%d" % [hand, hand]
		"fire":
			return "act:rifle:idle:tool_ext"
	return "act:work%d:kneel" % hand

func step(dt: float):
	if not room.aboard:
		dm._age(dt)                       # (in space damage.gd step() does)
	_step_work(dt)
	if room.aboard:
		_step_you(dt)
		for f in fires:
			if air_at(f.p) < NO_FIRE:
				f.w.f = 0.0
	if _sig() != sig:
		place()
		room.baked_scale = Vector2.ZERO       # cut the deck again
	for d in doors:
		d.k = move_toward(float(d.k), 1.0 if d.shut else 0.0, dt * 3.5)
		for w in leaves(d):
			w.locked = d.shut                 # (a wide door shuts itself and stays shut)
	for id in shut_t.keys():
		shut_t[id] = float(shut_t[id]) - dt
		if float(shut_t[id]) <= 0.0:
			shut_t.erase(id)
	_step_bits(dt)

# -------------------------------------------------------------------- words

## The air where you are, for the line under the ship's name.
func air_line() -> String:
	if not room.aboard or (dm.open_wounds().is_empty() and float(rooms[room_at(room.player.p)].air) > 0.98):
		return ""
	var rm: Dictionary = rooms[room_at(room.player.p)]
	var out := "%s air %d%%" % [str(rm.name), roundi(float(rm.air) * 100.0)]
	if float(rm.air) < THIN:
		out += "  ·  " + ("helmet %d s" % ceili(breath) if breath > 0.0 and suited() else ("holding your breath" if breath > 0.0 else "no air"))
	return out

## The list on the HUD: [[text, colour], ...].
func lines() -> Array:
	var out: Array = []
	for s in dm.spots():
		var where := str(rooms[room_at(dm.spot_pos(ship, str(s.id)))].name)
		var what: String = {"fire": "Fire", "hole": "Hull breach"}.get(str(s.kind), str(s.name).capitalize())
		out.append(["%s  ·  %s" % [what, where], Color("#ff9a5a") if str(s.kind) != "fuse" else Style.TEXT])
	if out.size() > 6:
		var more := out.size() - 5
		out = out.slice(0, 5)
		out.append(["and %d more" % more, Style.DIM])
	return out

# -------------------------------------------------------------- the torn deck

## The deck tile to draw in place of st (ship_layout.gd statics): the same one
## with the holes over it cut out. v is the layer that draws it.
func floor_name(v, st: Array) -> String:
	var c := Vector2i(floori((st[1].x - ship.o.x) / T), floori((st[1].y - ship.o.y) / T))
	var here: Array = tiles.get(c, [])
	if st.size() > 6:                    # a slab of a painted deck: every hole over it
		var on := Rect2(st[1] - Vector2(st[6]) * T * 0.5, Vector2(st[6]) * T)
		here = holes.filter(func(h): return not h.w.p and on.grow(float(h.r) * 2.0).has_point(h.p))
	if here.is_empty() or float(st[4]) > -7500.0 + ship.o.y + ship.deck * T:
		return str(st[0])
	var nm := "%s#%d" % [st[0], hash([c, here.map(func(h): return [h.p, h.r, h.w.s])])]
	if not v.sprites.has(nm):
		var q = read(v, str(st[0]))
		if q == null:
			return str(st[0])
		for h in here:
			bite(q, st[1], h.p, float(h.r), int(h.w.s), float(h.w.t) < 60.0)
		var s: Dictionary = (v.sprite(str(st[0])) as Dictionary).duplicate()
		s.tex = Packed.of(Image.create_from_data(int(q.w) * (1 + int(q.d)), int(q.h), false, Image.FORMAT_RGBA8, q.px), int(q.w), int(q.h), int(q.d))
		v.sprites[nm] = s
	return nm

## A model's voxels, to cut into (as hull_marks.gd ready()).
static func read(v, nm: String):
	var s = v.sprite(nm)
	if s == null or not s.get("volume_atlas", false):
		return null
	var im: Image = Packed.pixels(s.tex)
	if im == null or im.is_empty():
		return null
	if im.is_compressed():
		im.decompress()
	im.convert(Image.FORMAT_RGBA8)
	return {"w": int(s.w), "h": int(s.h), "d": int(s.depth), "fine": float(s.get("fine", 1.0)), "px": im.get_data()}

## Tear a hole right through a tile standing at `at`: middle c, radius r. The
## noise goes by the place on the deck, so it runs on from tile to tile. A few
## deck beams and wires stay across it.
static func bite(q: Dictionary, at: Vector2, c: Vector2, r: float, sd: int, hot: bool):
	var px: PackedByteArray = q.px
	q.px = PackedByteArray()
	var W := int(q.w)
	var H := int(q.h)
	var D := int(q.d)
	var row := W * (1 + D) * 4
	var u := Voxel.VOXEL * float(q.fine)
	var no := FastNoiseLite.new()
	no.seed = sd
	no.noise_type = FastNoiseLite.TYPE_VALUE
	no.fractal_octaves = 2
	no.frequency = 0.13
	var gap := r * 0.72                      # between beams
	var mid := (c - at) / u + Vector2(W, H) * 0.5
	var far := r * 3.0 / u                   # nothing past here is touched
	for y in range(maxi(0, floori(mid.y - far)), mini(H, ceili(mid.y + far))):
		for x in range(maxi(0, floori(mid.x - far)), mini(W, ceili(mid.x + far))):
			var i0 := y * row + x * 4
			if px[i0 + 3] < 128:
				continue
			var p := at + Vector2(x + 0.5 - W * 0.5, y + 0.5 - H * 0.5) * u
			var e := p - c
			var n := no.get_noise_2d(p.x, p.y)
			var k := e.length() / (r * (1.0 + 0.5 * n))
			if k > 2.0:
				continue
			var h := mini(int(px[i0]), D)
			if k > 1.0:
				var m := -1
				if k < 1.1:
					var lump := no.get_noise_2d(p.x * 1.9 + 90.0, p.y * 1.9)       # hot in places, burnt between
					m = int(HullMarks.GLOW[0 if k < 1.035 and lump > 0.1 else (1 if k < 1.07 and lump > -0.15 else 2)]) if hot else int(HullMarks.COLD[posmod(x + y, 3)])
				elif k < 1.35 + 0.5 * absf(n) or no.get_noise_2d(p.x * 2.7 + 50.0, p.y * 2.7) > (k - 1.45) * 1.2:
					m = HullMarks.SOOT if k < 1.5 else HullMarks.GRIME
				if m >= 0:
					for z in range(h):
						var i := i0 + W * (1 + z) * 4
						if px[i + 3] > 127 and (z >= h - 2 or k < 1.1):
							px[i] = m
					px[i0 + 1] = m
				continue
			# inside: beams low down, bent off short on one side, and a wire or two
			var beam := absf(fposmod(e.y + 1.4 * n + gap * 0.5, gap) - gap * 0.5) < 1.6 and e.x * (1.0 if int(floorf(e.y / gap + 0.5)) % 2 == 0 else -1.0) < r * (0.25 + 0.6 * n)
			var wire := -1
			for j in range(3):
				if absf(e.x - (j - 1) * r * 0.5 - 2.2 * sin(p.y * 0.3 + j * 2.0)) < 0.75 and e.y < r * (0.1 + 0.25 * j):
					wire = j
			var top := -1
			for z in range(D):
				var i := i0 + W * (1 + z) * 4
				var keep := -1
				if beam and z >= D / 6 and z < D * 2 / 5:
					keep = HullMarks.RIB
				elif wire >= 0 and z == D * 2 / 5:
					keep = int(HullMarks.WIRES[wire])
				px[i] = maxi(0, keep)
				px[i + 1] = 0
				px[i + 2] = 0
				px[i + 3] = 255 if keep >= 0 else 0
				if keep >= 0:
					top = z
			px[i0] = top + 1
			px[i0 + 1] = px[i0 + W * (1 + top) * 4] if top >= 0 else 0
			px[i0 + 2] = 150 if top >= 0 else 0
			px[i0 + 3] = 255 if top >= 0 else 0
	q.px = px

# --------------------------------------------------------------------- draw

func _bit(n: String, p: Vector2, z: float, v: Vector2, vz: float, life: float, s := 0.7):
	if bits.size() < 90:
		bits.append({"n": n, "p": p, "z": z, "v": v, "vz": vz, "t": life, "life": life, "s": s, "a": rng.randf() * TAU})

func _step_bits(dt: float):
	for i in range(bits.size() - 1, -1, -1):
		var b: Dictionary = bits[i]
		b.t = float(b.t) - dt
		if float(b.t) <= 0.0:
			bits.remove_at(i)
			continue
		b.p += (b.v as Vector2) * dt
		b.z = maxf(Z, float(b.z) + float(b.vz) * dt)
		if str(b.n) == "spark" or str(b.n) == "foam":
			b.vz = float(b.vz) - 90.0 * dt
	acc += dt
	if acc < 0.05:
		return
	acc = 0.0
	for f in fires:
		if rng.randf() < 0.25:
			_bit("smoke", f.p + Vector2(rng.randf_range(-7, 7), -3), Z + 16.0, Vector2(rng.randf_range(-5, 5), 0), 20.0, 1.5, rng.randf_range(0.2, 0.32))
	for h in holes:
		if not h.w.p and air_at(h.p) > 0.1 and room.aboard and rng.randf() < 0.5:
			var from: Vector2 = h.p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30.0, 50.0)
			if ship.on_deck(from):
				_bit("chip", from, Z + 4.0, (h.p - from) * 1.6, 0.0, 0.62, 0.45)       # swept out
	if work.is_empty():
		return
	var pl: Vector2 = room.player.p
	if work.kind == "hole":
		var q := _seam()
		for i in range(2):
			_bit("spark", q, Z + 2.0, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(15.0, 55.0), rng.randf_range(20.0, 60.0), rng.randf_range(0.2, 0.45), 0.6)
	elif work.kind == "fire":
		var d: Vector2 = (work.p - pl).normalized()
		for i in range(2):
			_bit("foam", pl + d * 15.0, Z + 11.0, d.rotated(rng.randf_range(-0.3, 0.3)) * rng.randf_range(40.0, 90.0), 10.0, 0.6, rng.randf_range(0.22, 0.38))

## Where the torch is: once round the plate.
func _seam() -> Vector2:
	var u: float = progress() * 4.0
	var hf := Vector2(20.0, 15.5) * 0.75 * plate_k(float(work.r))
	var c := [Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var i := clampi(int(u), 0, 3)
	return plate_p(work.p, float(work.r)) + (c[i] as Vector2).lerp(c[i + 1], clampf(u - i, 0.0, 1.0)) * hf

static func plate_k(r: float) -> float:
	return r * 2.15 / 27.0

## Where a plate lies: over its hole, but not up the ship's side.
func plate_p(p: Vector2, r: float) -> Vector2:
	var half := 15.5 * plate_k(r)
	for side in [-1.0, 1.0]:
		for i in range(4):
			if not ship.on_deck(p + Vector2(side * half, 0)):
				p.x -= side * 2.0
	return p

func draw(v):
	var t := float(room.t)
	var spots := {}
	for s in dm.spots():
		spots[str(s.id)] = s
	for h in holes:
		if not room.visible_at(h.p, 60.0, Z):
			continue
		var done: float = float(prog.get(h.id, 0.0))
		if h.w.p or done > 0.0:
			v.put("vx_rep_plate_%d" % (int(h.w.s) % 3), plate_p(h.p, float(h.r)), 0.0, plate_k(float(h.r)), PLAIN, Z - (0.0 if h.w.p else 0.4), -5000.0 + h.p.y)
		if h.w.p:
			continue
		var air := air_at(h.p)
		if room.aboard and air > 0.08 and done <= 0.0:
			var a: float = (h.p - ship.tile(ship.cc, h.p.y / T - ship.o.y / T)).angle() if absf(h.p.x - ship.tile(ship.cc, 0).x) > 4.0 else PI * 0.5
			for j in range(2):
				var ph := int(t * 12.0) + j * 3 + int(h.w.s) % 5
				v.put("vx_fx_vent_%d" % (2 + posmod(ph, 3)), h.p + Vector2.from_angle(a + j * 0.7 - 0.35) * (4.0 + 7.0 * j), a + j * 0.7 - 0.35, (0.13 + 0.12 * air) * float(h.r) / 13.0, Color(0, 0, 0, 1), Z + 1.0, h.p.y + 1.0)
		if float(h.w.t) < 60.0:
			v.add_light(h.p, Z + 3.0, float(h.r) * 3.0, Color(1.0, 0.42, 0.14), 0.7 + 0.2 * sin(t * 5.0 + h.p.x))
	for f in fires:
		if room.visible_at(f.p, 60.0, Z):
			var left: float = 1.0 - 0.8 * float(prog.get(f.id, 0.0))
			for j in range(3):
				var o := Vector2([-8.0, 7.0, 0.0][j], [-1.0, -3.0, 5.0][j])
				Blasts.flame(v, f.p + o * left, t + j * 0.31, [0.62, 0.52, 0.42][j] * left, j * 1.7, Z, f.p.y + o.y)
			v.add_light(f.p, Z + 16.0, 95.0, Color(1.0, 0.5, 0.18), (1.3 + 0.35 * sin(t * 17.0) * sin(t * 7.3)) * left)
	for id in dm.SPOT_NAMES:
		var open: bool = spots.has(id)
		if not open and not shut_t.has(id):
			continue
		var p: Vector2 = dm.spot_pos(ship, id)
		var n := int(step_of.get(id, 0)) if open else 3
		v.put("vx_rep_fuse_" + ["burnt", "out", "in", "ok"][clampi(n, 0, 3)], p, 0.0, 1.0, PLAIN, Z, p.y - 8.0)
		if open and n == 0:
			var on := fmod(t * 1.7 + p.y, 1.0) < 0.3
			if on:
				v.put("vx_act_arc_%d" % posmod(int(t * 16.0), 4), p, t * 3.0, 0.6, Color(0, 0, 0, 1), Z + 5.0, p.y + 2.0)
			v.add_light(p, Z + 10.0, 44.0, Color(0.55, 0.85, 1.0), 1.4 if on else 0.35)
	for d in doors:
		if float(d.k) > 0.02:
			for w in leaves(d):
				var p: Vector2 = w.p
				if w.kind != "":              # its own leaves are across: a red lamp over them says why
					v.add_light(p + Vector2(0, 6), Z + 22.0, 60.0, Color(1.0, 0.2, 0.1), float(d.k) * (0.9 + 0.5 * sin(t * 4.0)))
					continue
				v.put(ship.mk("door", str(ship.rows[int(d.r) - 1][2])), p, 0.0, 1.0, Voxel.cut(PLAIN, clampf(float(d.k), 0.36, 0.999)) if float(d.k) < 1.0 else PLAIN, 0.0, p.y + 0.2)
	if room.aboard and (sp.crit() > 0.0 or sp.heat() > 0.0) and not sp.dark():
		var beat := 0.5 + 0.5 * sin(t * (6.0 if sp.crit() <= 0.0 else (12.0 if sp.crit() > 8.0 else 24.0)))
		v.add_light(ship.tile(ship.cc, ship.deck - 0.8), Z + 20.0, 170.0, Color(1.0, 0.2, 0.1), (0.5 + 1.6 * beat) * maxf(sp.heat(), 1.0 if sp.crit() > 0.0 else 0.0))
	if room.aboard and not dm.open_wounds().is_empty():
		var rm: Dictionary = rooms[room_at(room.player.p)]
		if float(rm.air) < 0.85:                    # the alarm lamp of the room you are in
			v.add_light(ship.tile(ship.cc, clampf((room.player.p.y - ship.o.y) / T - 1.5, float(rm.r0) + 0.6, float(rm.r1) - 0.4)), Z + 26.0, 110.0, Color(1.0, 0.16, 0.1), 0.35 + 0.5 * maxf(0.0, sin(t * 4.0)))
	for b in bits:
		var u: float = 1.0 - float(b.t) / float(b.life)
		var nm := {"smoke": "vx_act_smoke_%d" % clampi(int(u * 5.0), 0, 4), "spark": "vx_act_spark", "chip": "vx_act_stone", "foam": "vx_act_foam_%d" % (int(float(b.a) * 7.0) % 2)}[str(b.n)] as String
		v.put(nm, b.p, b.a, b.s, Color(0, 0, 0, 1), b.z, b.p.y + 6.0)
	if work.is_empty():
		return
	var pl: Vector2 = room.player.p
	if work.kind == "hole":
		v.add_light(_seam(), Z + 5.0, 70.0, Color(1.0, 0.75, 0.42), 1.5 + 0.5 * sin(t * 41.0))
	elif work.kind == "fire":
		var way: Vector2 = work.p - pl
		v.put("vx_fx_vent_%d" % (2 + posmod(int(t * 14.0), 3)), pl + way.normalized() * (14.0 + way.length() * 0.3), way.angle(), 0.14, Color(0, 0, 0, 1), Z + 9.0, maxf(pl.y, work.p.y) + 3.0)

## Over the scene: what each spot is, and how far along you are.
func draw_fx(c: CanvasItem, font: Font):
	var pl: Vector2 = room.player.p
	for s in dm.spots():
		var p: Vector2 = dm.spot_pos(ship, str(s.id))
		var here: bool = busy() and str(work.id) == str(s.id)
		if p.distance_to(pl) > 110.0 and not here:
			continue
		var sp: Vector2 = room.to_screen(p, Z)
		var up: float = room.zoom_now * (26.0 if str(s.kind) == "fire" else 15.0)
		var col := Color(1.0, 0.6, 0.35) if str(s.kind) != "fuse" else Color(1.0, 0.86, 0.45)
		var tag: String = {"fire": "FIRE", "hole": "BREACH"}.get(str(s.kind), str(s.name).to_upper())
		c.draw_string_outline(font, sp + Vector2(-60, -up), tag, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, 4, Color(0.01, 0.03, 0.05, 0.85))
		c.draw_string(font, sp + Vector2(-60, -up), tag, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, col)
		var k := progress() if here else float(prog.get(s.id, 0.0))
		if k > 0.0:
			var bp := sp + Vector2(-34.0, 14.0 + float(HOLE_R.x) * room.zoom_now * 0.5)
			c.draw_rect(Rect2(bp, Vector2(68, 6)), Color(0.02, 0.04, 0.07, 0.85))
			c.draw_rect(Rect2(bp, Vector2(68.0 * k, 6)), Style.GOOD)
			c.draw_rect(Rect2(bp, Vector2(68, 6)), Color(0.4, 0.9, 1.0, 0.8), false, 1.0)
