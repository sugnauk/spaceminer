extends RefCounted
## What a hangar is built from (hangar.gd `room.kit`): the deck, landing beds
## and pads, the walls between the bays, the service lanes at both ends with a
## lift in each, and the space doors, in the station's own style.
## Models: art/voxel/pipeline/hangars.py (vx_hg_<style>_*).

const Lift := preload("res://src/stations/lift_car.gd")
const Vary := preload("res://src/art/vx_vary.gd")
const Clutter := preload("res://src/art/clutter.gd")

const T := 24.0
const WALLS := ["wall", "wall_v2", "wall_v3"]
## The colour the shared props (crates, benches, consoles) take per style.
const TINT := {"white": "#5a86c0", "clan": "#a8542c", "hive": "#8a2f6a", "gilt": "#c89a3c", "yard": "#4f9a94", "dark": "#a03a34"}

var room
var style := "yard"

func _init(r, opts: Dictionary):
	room = r
	style = Lift.kit_for(opts)

func nm(piece: String) -> String:
	return "vx_hg_%s_%s" % [style, piece]

func _floor(piece: String, p: Vector2, ang := 0.0, order := 0.0):
	room.statics.append([nm(piece), p, ang, room.SLOT, 0.0, -10000.0 + p.y + order, 1.0])

func _prop(model: String, p: Vector2, ang := 0.0, solid := Vector2.ZERO, order := 0.0):
	room.props.append([model, p, ang, room.SLOT, 0.0, p.y + order])
	if solid != Vector2.ZERO:
		room.solids.append(Rect2(p - solid * 0.5, solid))

## The dark landing bed under a bay's ship (tiles), empty on the pads.
func bed_of(b: Dictionary) -> Rect2i:
	if str(b.cls) == "S":
		return Rect2i()
	return Rect2i(int(b.x0) + 4, 3, int(b.w) - 8, room.BAY_D - 8)

## Every tile of the deck: 2 x 2 plates and beds where they fit.
func lay_floor():
	var done := {}
	var beds: Array = room.bays.map(func(b): return bed_of(b))
	for y in range(room.H):
		for x in range(room.W):
			var q := Vector2i(x, y)
			if done.has(q) or room.depth.open_at(q):
				continue
			var p := (Vector2(q) + Vector2(0.5, 0.5)) * T
			var h := Vary.cell_hash(x, y, 5)
			if y >= room.BAY_D:
				if y == room.BAY_D + 3:
					_floor("line", p)
				else:
					_floor("walk" + ("_v2" if h % 19 == 0 else ("_v3" if h % 47 == 1 else "")), p)
				continue
			var b: int = room.bay_at(x)
			if b < 0:
				_floor("tile" + ("_v2" if h % 11 == 0 else ""), p)
				continue
			if y == 0 or y == room.BAY_D - 1:
				_floor("haz", p, 0.0 if y > 0 else PI)
				continue
			var bed: Rect2i = beds[b]
			if bed.has_area() and bed.grow(1).has_point(q) and not bed.has_point(q):
				var ang := 0.0
				if y == bed.position.y - 1:
					ang = PI
				elif x == bed.position.x - 1:
					ang = PI * 0.5
				elif x == bed.end.x:
					ang = -PI * 0.5
				_floor("rim", p, ang)
				continue
			var on: bool = bed.has_area() and bed.has_point(q)
			var big := true
			for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var e: Vector2i = q + d
				if done.has(e) or room.depth.open_at(e) or e.y >= room.BAY_D - 1 or room.bay_at(e.x) != b \
						or (bed.has_area() and (bed.has_point(e) != on or (not on and bed.grow(1).has_point(e)))):
					big = false
			if not big:
				_floor("tile" + ("_v2" if h % 7 == 0 else ""), p)
				continue
			for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				done[q + d] = true
			var c := p + Vector2(0.5, 0.5) * T
			if on:
				_floor("bed" + ("_v2" if h % 23 == 0 else ""), c)
			else:
				_floor("plate" + ["", "", "_v2", "_v3", ""][h % 5], c)

func build():
	room.vox.set_tint(room.SLOT, Color(str(TINT[style])))
	for d in room.doors:
		d.kit = nm("")
	lay_floor()
	for b in range(room.BAYS):
		var by: Dictionary = room.bays[b]
		var bed := bed_of(by)
		if not bed.has_area():
			room.statics.append([nm("pad"), room.bay_centre(b), 0.0, room.SLOT, 0.0, -9500.0 + room.bay_centre(b).y, 1.0])
			continue
		# a bracket on each corner of the bed
		var r := Rect2(bed.grow(1))
		for s in [[Vector2(r.position.x, r.end.y), Vector2(1, -1), 0.0], [r.end, Vector2(-1, -1), -PI * 0.5],
				[Vector2(r.end.x, r.position.y), Vector2(-1, 1), PI], [r.position, Vector2(1, 1), PI * 0.5]]:
			room.statics.append([nm("corner"), ((s[0] as Vector2) + (s[1] as Vector2) * 1.5) * T, s[2], room.SLOT, 0.0, -9000.0, 1.0])
	# the walls between the bays, open at the walkway end, with a scaffold in
	# reach of the ships either side
	var edges: Array = room.edges()
	for e in edges:
		var x := float(e) * T
		for y in range(1, room.BAY_D - 3):
			_prop(nm("div" + ("_v2" if Vary.cell_hash(int(e), y, 3) % 6 == 0 else "")), Vector2(x, (y + 0.5) * T))
		room.solids.append(Rect2(x - 10, 0, 20, (room.BAY_D - 3) * T))
		if room.size != "S_pad":
			var ty: float = (room.BAY_D - 8.0) * T
			_prop(nm("tower"), Vector2(x, ty), 0.0, Vector2(50, 60), 18.0)
	for s in [-1, 1]:
		_lane(s)

## The service lane at one end: tanks and racks along the bays, closed off by
## the machinery wall the lift stands in.
func _lane(s: int):
	var side := float(room.spec.side)
	var x0 := 0.0 if s < 0 else (float(room.W) - side) * T
	var w := side * T
	var cx := x0 + w * 0.5
	room.solids.append(Rect2(x0, 0, w, room.BAY_D * T))
	lift_bank(Vector2(cx, (room.BAY_D - 0.2) * T))
	var y := 3.0
	var n := 0 if s < 0 else 2
	while y < room.BAY_D - 6.0:
		var p := Vector2(cx, y * T)
		match n % 4:
			0:
				_prop("vx_bd_tanks", p + Vector2(-20, 0))
				_prop("vx_int_clut_canisters", p + Vector2(38, 10))
			1:
				_prop("vx_bd_rack", p)
				_prop("vx_bd_rack_v2", p + Vector2(0, 34))
			2:
				_prop("vx_int_fuel_cart", p + Vector2(-30, 0))
				_prop("vx_int_fuel_cart", p + Vector2(28, 14), PI)
			3:
				_prop("vx_bd_tanks", p + Vector2(18, 0))
				_prop("vx_int_clut_barrels", p + Vector2(-44, 8))
		if n % 2 == 0:
			room.lamps.append(p + Vector2(0, T))
		y += 4.5
		n += 1

## A lift with its sill at p and the machinery wall either side of it.
func lift_bank(p: Vector2):
	var l = Lift.new(p, style)
	room.lifts.append(l)
	room.solids.append(l.solid())
	for s in [-1.0, 1.0]:
		var q: Vector2 = p + Vector2(s * (Lift.HALF + 24.0), -1.5)
		_prop(nm(WALLS[Vary.cell_hash(int(q.x), int(q.y), 8) % 3]), q, 0.0, Vector2(48, 20), 4.0)
	_prop("vx_lf_%s_post" % style, p + Vector2(Lift.HALF + 8.0, 22), 0.0, Vector2(12, 8))
	room.lamps.append(l.front() + Vector2(0, 14))
