extends RefCounted
## The outside of your home base, built from the rooms you own (home.gd): a
## roof over each room, at the same scale as your ship, on one solid body that
## grows as you buy rooms and ships. Every hangar bay has its own landing door
## in its roof. Buildings you buy for the base stand in the works yard on its
## west side, with the ore crusher. Models: art/voxel/pipeline/base_hull.py.
## Stations you own and older hubs keep the deck of base_deck.gd.

var g
const CELL := Vector2(92, 76)        # a room square, world units
const HALF := CELL * 0.5             # the body is laid in half squares
const THICK := 110.0                 # its top is level with the flight plane, rooms with lit windows under that
const DECK := 26.0                   # how much of it a roof's own heights count
const RISE := 30.0                   # storeys under every room's roof
const ORDER := -1.0e6                # under every ship
const ROOFS := ORDER + 5.0e5
const SHIP_SHADE := ORDER + 8.0e5
const CORE_R := 50.0                 # the hub's tower is solid; you fly over the rest
const DOOR_R := {"hangar_s": 31.0, "hangar_m": 68.0, "hangar_l": 108.0, "hangar_xl": 168.0}
const DOOR_L := {"hangar_s": 44.0, "hangar_m": 96.0, "hangar_l": 156.0, "hangar_xl": 236.0}      # half its length; DOOR_R is half its width
const DOOR_LIFT := {"hangar_s": 20.0 + RISE, "hangar_m": 30.0 + RISE, "hangar_l": 40.0 + RISE, "hangar_xl": 48.0 + RISE}
const DIRS := [Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 1)]   # east, north, west, south: the bits of a mask
## The works yard: plots of PLOT half squares, west of every room south of the
## hangar row. The crusher has the corner by the armoury, where no room ever
## goes (home.gd SHAPES); buildings and parked drones fill the rest. Rooms
## west of the armoury (Kepler's museum, the racks at Ember Cut) take that
## ground: only the crusher stays, and the yard stands further west.
const YARD_X := -4                   # the half square its east side touches
const PLOT := 3
const YARD_COLS := 2
const BERTHS := 6                    # parked vehicles a plot holds
const BERTH_PLOTS := 3
const LOTS := 4
const LAND_SINK := 22.0              # how far a landing ship drops into its bay

var _sig := 0
var _plan := {}
var yard_x := YARD_X

func _init(game):
	g = game

## Is the hub at this planet your home base?
func on(wi: int) -> bool:
	return wi >= 0 and g.get("base") != null and g.get("home") != null and wi == int(g.base.base_wi())

## The set of models it wears: of the style you chose (home.gd STYLES), or
## what goes with the place (base_deck.gd hub_key).
func kit() -> String:
	var style := str((g.base.st().get("home", {}) as Dictionary).get("style", ""))
	if style != "":
		return str(g.home.STYLES[style].kit)
	return g.vworld.deck().hub_key(int(g.base.base_wi())) if g.get("vworld") != null else "yard"

func model(piece: String) -> String:
	return "vx_roof_%s_%s" % [kit(), piece]

## The middle of a block of room squares, or of half squares.
static func mid(at: Vector2, size: Vector2, unit := CELL) -> Vector2:
	return at * unit + size * unit * 0.5 - HALF

## Everything about the body, worked out again only when the rooms, the ships
## or the buildings change:
##   rooms  [{key, roof: its model, at: centre, id, foot: y of its south wall}]
##   yards  open squares between the bays; on: half squares of the body
##   plots  centres of the works yard's plots in use
##   box    its outline in world units
func plan() -> Dictionary:
	var h: Dictionary = g.base.st().get("home", {})
	var w: Dictionary = g.S.worlds[int(g.base.base_wi())]
	var built: Array = w.structures.filter(func(b): return not g.db.struct_by_key[b.key].has("field"))
	var waiting := 0
	for u in w.units:                    # no need to count past what the yard holds
		if g.fleet.parked(u):
			waiting += 1
			if waiting >= BERTHS * BERTH_PLOTS:
				break
	var sheds := ceili(waiting / float(BERTHS))
	var world := int(w.get("planet", 0))
	if _plan.is_empty() or _sig != _signature(h, built.size(), sheds, world):
		g.home.sync_bays()
		_plan = _work_out(g.home.st().cells, built.size(), sheds)
		_sig = _signature(g.home.st(), built.size(), sheds, world)
	# the buildings stand on their plots, whatever an older save says
	for i in range(built.size()):
		built[i].p = _plan.plots[i]
	return _plan

func _signature(h: Dictionary, built: int, sheds: int, world: int) -> int:
	var hg: Dictionary = h.get("hangar", {})
	return hash([h.get("shape"), g.S.hull_owned, hg.get("order"), hg.get("hidden"), h.get("cells", []).size(), h.get("next_id"), g.museum.size(), built, sheds, world,
		g.harbour.st().berths, int(g.S.hull_id) if g.harbour.moored(int(g.S.hull_id)) else -1])

func _work_out(cells: Array, built: int, sheds: int) -> Dictionary:
	var rooms: Array = []
	var sq := {}
	for c in cells:
		var s: Vector2i = g.home.cell_size(c)
		var at := Vector2i(int(c.x), int(c.y))
		rooms.append({"key": str(c.key), "roof": str(c.key) + ("_%d" % int(c.step) if int(c.get("step", 0)) > 0 else ""), "id": int(c.id), "at": mid(at, s), "foot": (at.y + s.y - 0.5) * CELL.y})
		for x in range(s.x):
			for y in range(s.y):
				sq[at + Vector2i(x, y)] = true
	yard_x = YARD_X
	for q in sq:
		if q.y >= 0:
			yard_x = mini(yard_x, q.x * 2)
	var yards := gaps(sq)
	var on_ := {}
	for q in sq.keys() + yards:
		for x in range(2):
			for y in range(2):
				on_[(q as Vector2i) * 2 + Vector2i(x, y)] = true
	# plain deck where a room below the crusher would leave a hole
	var pit := sq.duplicate()
	pit[Vector2i(YARD_X / 2 - 1, 0)] = true
	for q in gaps(pit):
		if q.y > 0:
			_mark(on_, q * 2, 2)
	# the works yard
	var plots: Array = []
	for i in range(built + sheds):
		var c := plot(i)
		plots.append(mid(c, Vector2(PLOT, PLOT), HALF))
		_mark(on_, c, PLOT)
	_mark(on_, Vector2i(YARD_X - 2, 0), 2)
	if not plots.is_empty():
		for x in range(yard_x, YARD_X - 2):      # the deck from the crusher to the yard
			for y in range(2):
				on_[Vector2i(x, y)] = true
	var bits := gaps(on_)
	if built + sheds > 0 and yard_x == YARD_X:      # clutter round the crusher
		for q in [Vector2i(-3, 0), Vector2i(-3, 1), Vector2i(-3, 2), Vector2i(-1, 2)]:
			bits.append(q + Vector2i(YARD_X, 0))
		_mark(on_, plot(-1), PLOT)
	for q in bits:
		on_[q] = true
	var lo := Vector2(INF, INF)
	var hi := -lo
	for q in on_:
		lo = lo.min(Vector2(q))
		hi = hi.max(Vector2(q) + Vector2.ONE)
	return {"rooms": rooms, "yards": yards, "on": on_, "sq": sq, "bits": bits, "plots": plots, "built": built,
		"box": Rect2(lo * HALF - HALF, (hi - lo) * HALF)}

## The corner of plot i, in half squares (-1: the crusher's).
func plot(i: int) -> Vector2i:
	if yard_x == YARD_X:
		i += 1
	# the first row, then on down past the common room
	return Vector2i(yard_x - PLOT * (i % YARD_COLS + 1), PLOT * (i / YARD_COLS))

func _mark(on_: Dictionary, c: Vector2i, n: int):
	for x in range(n):
		for y in range(n):
			on_[c + Vector2i(x, y)] = true

## Slits, notches and courtyards one square wide, filled so it reads as one body.
static func gaps(sq: Dictionary) -> Array:
	var all := sq.duplicate()
	var out: Array = []
	var more := true
	while more:
		more = false
		for q in all.keys():
			for d in DIRS:
				var c: Vector2i = q + d
				if not all.has(c) and all.has(c + d):
					all[c] = true
					out.append(c)
					more = true
	return out

# ------------------------------------------------------ where things stand

## The landing door you use: the one over the ship you fly, or the first bay's
## when that ship has no bay of its own. {p: where to fly to,
## at: its place on the plan, r: half its width, half: half its size}
func door() -> Dictionary:
	var pl := plan()
	var id: int = g.home.bay_of(int(g.S.hull_id)) if g.home.site < 0 else -1
	var best := {}
	for r in pl.rooms:
		if DOOR_R.has(r.key) and (best.is_empty() or int(r.id) == id):
			best = r
	if best.is_empty():
		return {"p": Vector2(0, -CELL.y), "at": Vector2.ZERO, "r": 46.0, "half": Vector2(46, 46)}
	# you line up with it as you see it, up on its roof
	var at := door_at(best)
	return {"p": at - Vector2(0, float(DOOR_LIFT[best.key]) * tan(deg_to_rad(g.play_angle()))), "at": at, "r": float(DOOR_R[best.key]), "half": Vector2(DOOR_R[best.key], DOOR_L[best.key])}

func door_at(r: Dictionary) -> Vector2:
	# a small bay's door is at its south end, as base_hull.py r_bay has it
	return r.at + Vector2(0, 16.0 if str(r.key) == "hangar_s" else 0.0)

## The ore crusher's place in the yard.
func crusher() -> Vector2:
	return mid(Vector2(YARD_X - 2, 0), Vector2(2, 2), HALF)

## Where a new building goes.
func next_plot(k: int) -> Vector2:
	return mid(plot(k), Vector2(PLOT, PLOT), HALF)

## Where parked vehicle i waits: rows on the yard's last plots.
func berth(i: int) -> Vector2:
	# asked for every vehicle every step: the plan as last worked out will do
	var pl: Dictionary = _plan if not _plan.is_empty() else plan()
	var n: int = pl.plots.size() - int(pl.built)
	if n <= 0:
		return next_plot(int(pl.built)) + _berth_off(i)
	var over := i / (n * BERTHS)          # more than it holds: they hover between
	return (pl.plots[int(pl.built) + (i / BERTHS) % n] as Vector2) + _berth_off(i) + Vector2(20, 16) * over

func _berth_off(i: int) -> Vector2:
	return Vector2((i % 3 - 1) * 44.0, (i % BERTHS / 3 - 0.5) * 52.0)

## How far it reaches from its hub, for whoever has to keep clear of it.
func reach() -> float:
	var b: Rect2 = plan().box
	return maxf(maxf(absf(b.position.x), absf(b.end.x)), maxf(absf(b.position.y), absf(b.end.y)))

## How high the body stands under a spot (-1: open space).
func ground(p: Vector2) -> float:
	var pl := plan()
	if pl.sq.has(Vector2i((p / CELL).round())):
		return 24.0 + RISE
	return 0.0 if pl.on.has(Vector2i(((p + HALF) / HALF).floor())) else -1.0

# ------------------------------------------------------------- landing

## How far your ship has sunk into its bay, 0 to 1, as the autopilot lands it.
func landed() -> float:
	var ap: Dictionary = g.exchange.appr
	return smoothstep(0.0, 1.0, float(ap.k)) if not ap.is_empty() and bool(ap.home) and on(int(g.S.current)) else 0.0

## How open your door is, 0 to 1: it opens for you as you come over it.
func door_open(d: Dictionary) -> float:
	var near: float = g.S.player.distance_to(d.p)
	return smoothstep(float(d.r) * 2.6 + 60.0, float(d.r) * 0.8 + 20.0, near)

# ------------------------------------------------------------- drawing

func ready(v) -> bool:
	return v.has_sprite(model("core"))

func draw(v, liv: Color):
	var pl := plan()
	var pre := model("")
	for q in pl.on:
		var c: Vector2i = q
		var mask := 0
		for i in range(4):
			if pl.on.has(c + DIRS[i]):
				mask |= 1 << i
		var p := mid(Vector2(c), Vector2.ONE, HALF)
		if g.drawer.visible(p, 60.0):
			v.put(pre + ("deck%d" % mask if mask < 15 else "deck15" + "aabac"[posmod(c.x * 2 + c.y * 3, 5)]), p, 0.0, 1.0, liv, -THICK, ORDER + p.y)
	for i in range(pl.yards.size()):
		var y: Vector2i = pl.yards[i]
		var p := Vector2(y) * CELL
		if g.drawer.visible(p, 90.0):
			var nm := pre + "yard%d" % posmod(y.x * 5 + y.y * 3, 3)
			v.put(nm, p, 0.0, 1.0, liv, 0.0, ROOFS + p.y + HALF.y)
	for b in pl.bits:
		var p := mid(Vector2(b), Vector2.ONE, HALF)
		if g.drawer.visible(p, 60.0):
			v.put(pre + "lot%d" % posmod(b.x * 3 + b.y * 5, LOTS), p, 0.0, 1.0, liv, 0.0, ROOFS + p.y + HALF.y * 0.5)
	var mine := door()
	for r in pl.rooms:
		var size: Vector2 = v.size_of(pre + str(r.roof))
		if not g.drawer.visible(r.at, maxf(size.x, size.y) * 0.7 + 40.0):
			continue
		v.put(pre + str(r.roof), r.at, 0.0, 1.0, liv, 0.0, ROOFS + float(r.foot))
		if DOOR_R.has(r.key):
			var at := door_at(r)
			var k := door_open(mine) if at == mine.at else 0.0
			var f := int(k * 4.0)
			if f < 4:
				v.put(pre + "door_%s%d" % [str(r.key).trim_prefix("hangar_"), f], at, 0.0, 1.0, liv, DOOR_LIFT[r.key], ROOFS + float(r.foot) + 0.1)
			if k > 0.0:
				v.add_light(at, 30.0 + RISE, float(mine.r) * 2.2, Color(1.0, 0.85, 0.6), 0.7 * k)
	for b in g.world().structures:
		var vw = g.vworld
		if not g.db.struct_by_key[b.key].has("field") and vw.has_struct(b) and g.drawer.visible(b.p, 180.0):
			v.shadow(vw.struct_name(b), b.p, 0.0, 1.0, ORDER + 2.5e5)
	v.shadow("vx_crusher", crusher(), 0.0, 1.0, ORDER + 2.5e5)
	v.add_light(Vector2(0, -20), 90.0 + RISE, 170.0, Color(1.0, 0.85, 0.6), 0.5)
	v.add_light(crusher() + Vector2(0, 30), 40.0, 120.0, Color(1.0, 0.8, 0.5), 0.4)

## Aircraft warning lights on the masts.
func draw_fx(vw):
	var n := 0
	g.harbour.view.draw_fx(vw)
	for r in plan().rooms:
		n += 3
		if g.drawer.visible(r.at, 300.0):
			g.exchange._blink(vw, model(str(r.roof)), r.at, 0.0, 1.0, -DECK, n)
