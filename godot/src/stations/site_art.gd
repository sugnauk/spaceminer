extends RefCounted
## A hand-drawn mission site: floors, furniture and lamps all placed by hand,
## on the same plan dictionary as the drawn-by-dice sites (site_layout.gd).
##
## Subclass it with one function a place (dead_plans.gd), draw in tiles with
## room, disc, way, p and light, and hand out plan(). The plan carries this
## object as plan.art, and derelict.gd, site_furnish.gd, site_depth.gd and
## site_power.gd ask it for floors, pieces and lamps. Doorways, the tiles that
## seal a room and the walk from the airlock are worked out from the drawing.
##
## Cover, loot, guards, power, animals and bosses stay with the game: they go
## where the drawing leaves room.

const V := preload("res://src/art/vx_vary.gd")
const L := preload("res://src/art/interior_light.gd")
const T := 24.0

const DOOR_W := 7          # an opening wider than this is no doorway
const HOP := 18.0          # tiles walked that count as one room further in

## Walked over or through: ground cover, crops, small things, what hangs.
const SOFT := ["fl_c_", "fl_fern", "fl_tallgrass", "fl_reeds", "fl_bloom", "ob_grain", "ob_stubble", "wo_plot_", "at_rug", "decor_rug",
	"sm_rail", "int_bay_edge", "int_clut_", "sf_", "decor_stool", "at_beanbag", "rf_washing", "decor_neon", "at_chair", "sc_war_seat", "sc_atl_seat"]
## Low enough to shoot over: it shelters like a barricade.
const LOW := ["int_crate", "int_counter", "int_bench", "int_fuel_cart", "at_planter", "at_dining", "decor_table", "decor_bench", "decor_sofa",
	"ld_luggage", "sc_war_bench", "sc_opt_table", "fs_produce", "decor_bed", "sc_tid_bunk", "sc_umb_bunk",
	"refinery_conveyor", "ob_belt", "wd_belt", "gh_ore", "ch_bench", "ph_desk", "fl_pond", "sm_bed",
	"int_bunk", "int_table", "int_low_", "bh_herbs", "int_planter", "at_workbench", "pr_rock_low", "wo_dig_pit"]
## A trunk or a post under a wide top.
const POST := ["fl_broad", "fl_willow", "fl_birch", "fl_dead", "fl_jungle", "fl_palm", "fl_bamboo", "at_tree", "ob_lamppost", "rn_lamp", "ter_tree"]
## Big and round: no invisible corners.
const ROUND := ["int_platform_hero", "wo_orrery_base", "dw_reactor", "om_dish", "at_holo_table", "dw_engine", "rn_tank", "fs_hearth"]

var tiles := {}
var fl := {}               # tile -> floor model
var body := {}             # tile -> the room it belongs to
var rooms: Array = []
var pcs: Array = []        # [model, x, y, angle, scale, lift, order]
var out: Array = []        # adrift outside: [model, x, y, angle]
var pools: Array = []      # [x, y, colour, strength, radius in tiles]
var open: Array = []       # rects torn open to space: no walls, no hull
var breaches: Array = []
var belts: Array = []      # belts that run: [x0, x1, y, what rides on it [[model, scale]...]] (site_rides.gd)
var desk := Vector2.INF    # and the console that stops them
var hall := "vx_int_floor_walk"
var back := "vx_int_hull_ew"
var tint := Color("#5a4a40")
var lamp: Array = [L.WARM, L.COLD]
var size := Vector2i.ZERO
var start := 0
var goal := 0

# --------------------------------------------------------------- drawing

func floor_to(x: int, y: int, f: String):
	tiles[Vector2i(x, y)] = 1
	fl[Vector2i(x, y)] = f

func _add(r: Rect2i, kind: String, big: bool) -> int:
	rooms.append({"r": r, "kind": kind, "big": big, "shape": "open", "cut": Rect2i(), "cols": []})
	return rooms.size() - 1

## A room, its corners cut off by `cut` tiles.
func room(x: int, y: int, w: int, h: int, kind: String, f: String, cut := 0) -> int:
	var i := _add(Rect2i(x, y, w, h), kind, w * h > 200)
	for yy in range(h):
		for xx in range(w):
			if mini(xx, w - 1 - xx) + mini(yy, h - 1 - yy) >= cut:
				floor_to(x + xx, y + yy, f)
				body[Vector2i(x + xx, y + yy)] = i
	return i

## A round room (the rect it is known by is the square inside it). No kind:
## round floor, not a room.
func disc(cx: float, cy: float, r: float, kind: String, f: String) -> int:
	return oval(cx, cy, r, r, kind, f)

## y0: only what lies below this line (a half round against a wall).
func oval(cx: float, cy: float, rx: float, ry: float, kind: String, f: String, y0 := -999) -> int:
	var i := -1
	if kind != "":
		var q := Vector2i(int(rx * 0.7), int(ry * 0.7))
		var r := Rect2i(int(cx) - q.x, int(cy) - q.y, q.x * 2, q.y * 2)
		if y0 > -999:
			r = Rect2i(r.position.x, y0, r.size.x, r.end.y - y0)
		i = _add(r, kind, r.get_area() > 180)
	for y in range(maxi(y0, int(cy - ry) - 1), int(cy + ry) + 2):
		for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
			if Vector2((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry).length() < 1.0:
				floor_to(x, y, f)
				if i >= 0:
					body[Vector2i(x, y)] = i
	return i

## A walkway through these points, `wide` tiles across. What is floor already
## stays as it is.
func way(pts: Array, wide: int, f := ""):
	if f == "":
		f = hall
	for k in range(pts.size() - 1):
		var a: Vector2 = pts[k]
		var c: Vector2 = pts[k + 1]
		var n := int(ceil(a.distance_to(c) * 3.0)) + 1
		for s in range(n + 1):
			var o := Vector2i((a.lerp(c, float(s) / n) - Vector2(wide, wide) * 0.5 + Vector2(0.5, 0.5)).floor())
			for y in range(wide):
				for x in range(wide):
					if not tiles.has(o + Vector2i(x, y)):
						floor_to(o.x + x, o.y + y, f)

## A piece: model (without vx_), where, degrees, scale, lift, and how far in
## front of its place it is drawn.
func p(n: String, x: float, y: float, a := 0.0, sc := 1.0, lift := 0.0, o := 0.0):
	pcs.append(["vx_" + n, x, y, deg_to_rad(a), sc, lift, o])

func run(x0: float, x1: float, y: float, models: Array):
	belts.append([x0, x1, y, models])

func light(x: float, y: float, c: Color, k := 0.9, r := 4.5):
	pools.append([x, y, c, k, r])

## Keep only this part of the place: an easy job gets a smaller station, the
## rest torn away. The goal moves to room g.
func crop(r: Rect2i, g: int):
	var inner := r.grow(-1)
	var by := -r.position
	var to := {}
	var kept: Array = []
	for i in range(rooms.size()):
		var c: Rect2i = (rooms[i].r as Rect2i).intersection(inner)
		if c.get_area() * 2 > (rooms[i].r as Rect2i).get_area():
			to[i] = kept.size()
			rooms[i].r = Rect2i(c.position + by, c.size)
			kept.append(rooms[i])
	rooms = kept
	start = to[start]
	goal = to[g]
	var t2 := {}
	var f2 := {}
	var b2 := {}
	for q in tiles:
		if inner.has_point(q):
			t2[q + by] = 1
			f2[q + by] = fl[q]
			if body.has(q) and to.has(body[q]):
				b2[q + by] = to[body[q]]
	tiles = t2
	fl = f2
	body = b2
	var box := Rect2(inner)
	for l: Array in [pcs, out]:
		for k in range(l.size() - 1, -1, -1):
			if box.has_point(Vector2(l[k][1], l[k][2])):
				l[k][1] += by.x
				l[k][2] += by.y
			else:
				l.remove_at(k)
	pools = pools.filter(func(q): return box.has_point(Vector2(q[0], q[1])))
	for q in pools:
		q[0] += by.x
		q[1] += by.y
	belts = belts.filter(func(q): return box.has_point(Vector2(q[0], q[2])) and box.has_point(Vector2(q[1], q[2])))
	_move_belts(by)
	breaches = breaches.filter(func(q): return box.has_point(q)).map(func(q): return q + Vector2(by))
	open = open.map(func(q): return Rect2(q.position + Vector2(by), q.size))
	size = r.size
	_prune()

## Floor nobody can walk to is gone.
func _prune():
	var seen := _walk(Vector2i(_mid(start)))
	for q in tiles.keys():
		if not seen.has(q):
			tiles.erase(q)
			fl.erase(q)
			body.erase(q)

func _mid(i: int) -> Vector2:
	var r: Rect2i = rooms[i].r
	return Vector2(r.position) + Vector2(r.size) * 0.5

## Steps from tile q to every other.
func _walk(q: Vector2i) -> Dictionary:
	var seen := {q: 0}
	var line: Array = [q]
	var k := 0
	while k < line.size():
		var a: Vector2i = line[k]
		k += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if tiles.has(a + d) and not seen.has(a + d):
				seen[a + d] = int(seen[a]) + 1
				line.append(a + d)
	return seen

# --------------------------------------------------------------- the plan

## The plan dictionary site_layout.gd hands out, worked out from the drawing.
func plan(theme: String, tier: int) -> Dictionary:
	var doors: Array = []
	var cuts := {}
	for i in range(rooms.size()):
		cuts[i] = []
		for g in _gaps(i):
			cuts[i] += g
			if g.size() <= DOOR_W and not doors.has(g[g.size() / 2]):
				doors.append(g[g.size() / 2])
	var seen := _walk(Vector2i(_mid(start)))
	var dist: Array = []
	for i in range(rooms.size()):
		dist.append(0 if i == start else maxi(1, int(ceil(float(seen.get(Vector2i(_mid(i)), 9999)) / HOP))))
	return {"w": size.x, "h": size.y, "theme": theme, "tier": tier, "rooms": rooms, "tiles": tiles, "doors": doors,
		"start": start, "goal": goal, "dist": dist, "links": {}, "breaches": breaches, "grid": Vector2i(size.x / 21, size.y / 15),
		"pockets": [], "cuts": cuts, "spots": {}, "calm": {}, "rough_near": [], "art": self}

## The openings of room i: runs of floor just outside it.
func _gaps(i: int) -> Array:
	var rim := {}
	for q in body:
		if int(body[q]) == i:
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if tiles.has(q + d) and int(body.get(q + d, -1)) != i:
					rim[q + d] = true
	var runs: Array = []
	for q in rim.keys():
		if not rim.has(q):
			continue
		var run: Array = [q]
		rim.erase(q)
		var k := 0
		while k < run.size():
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var n: Vector2i = run[k] + Vector2i(dx, dy)
					if rim.has(n):
						rim.erase(n)
						run.append(n)
			k += 1
		run.sort()
		runs.append(run)
	return runs

## A boss's hall was put on top (site_layout.gd _annex): everything drawn
## moves down by `by` with the rooms, and nothing solid stands in the new way
## up. b is the plan it was added to; back comes the plan worked out again.
func annexed(b: Dictionary, by: Vector2i) -> Dictionary:
	var hall_i: int = b.annex
	var r: Rect2i = rooms[hall_i].r
	_shift(by)
	tiles = b.tiles
	breaches = b.breaches
	size = Vector2i(b.w, b.h)
	goal = hall_i
	var foot := r.end.y            # where the way up comes out into the station
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			body[Vector2i(x, y)] = hall_i
	var near := 1 if start == 0 else 0
	for i in range(rooms.size()):
		if i != start and i != hall_i and (rooms[i].r as Rect2i).position.y < (rooms[near].r as Rect2i).position.y:
			near = i
	var c := _mid(near)
	var lane := Rect2(c.x - 2.5, foot, 5.0, c.y - foot + 1.0)
	pcs = pcs.filter(func(q): return _has(q[0], SOFT) or not lane.has_point(Vector2(q[1], q[2])))
	return plan(str(b.theme), int(b.tier))

func _move_belts(by: Vector2i):
	for q in belts:
		q[0] += by.x
		q[1] += by.x
		q[2] += by.y
	desk += Vector2(by)

func _shift(by: Vector2i):
	_move_belts(by)
	for l: Dictionary in [fl, body]:
		var moved := {}
		for q in l:
			moved[q + by] = l[q]
		l.clear()
		l.merge(moved)
	for l: Array in [pcs, out]:
		for q in l:
			q[1] += by.x
			q[2] += by.y
	for q in pools:
		q[0] += by.x
		q[1] += by.y
	open = open.map(func(q): return Rect2(q.position + Vector2(by), q.size))

# ----------------------------------------------------------- in the site

## d is the site (derelict.gd). The floor, a tile at a time.
func floors(d):
	for key in d.tiles:
		var q: Vector2 = (Vector2(key) + Vector2(0.5, 0.5)) * T
		d.statics.append([V.tile(str(fl.get(key, hall)), key.x, key.y), q, 0.0, d.RUST_SLOT, 0.0, -10000.0 + q.y])

## The walls in this place's own make, then every piece.
func furnish(d):
	d.vox.set_tint(d.RUST_SLOT, tint)
	d.props = d.props.filter(func(pr): return not is_open((pr[1] as Vector2) / T))
	if back != "vx_int_hull_ew":
		for pr in d.props:
			if str(pr[0]).begins_with("vx_int_hull_ew"):
				pr[0] = _wall(Vector2i((pr[1] as Vector2) / T))
	for q in pcs:
		var at := Vector2(q[1], q[2]) * T
		var z: Vector2 = d.vox.size_of(q[0]) * float(q[4])
		d.props.append([q[0], at, q[3], 0, q[5], at.y + float(q[6]), q[4], z.length() * 0.5 + 60.0])
		if float(q[5]) > 0.0 or _has(q[0], SOFT):
			continue
		if _has(q[0], POST):
			z = Vector2(18, 14)
		if absf(sin(float(q[3]))) > 0.7:
			z = Vector2(z.y, z.x)
		var box := Rect2(at - z * 0.43, z * 0.86)
		if _has(q[0], ROUND):
			d.solids.append(Rect2(at - z * Vector2(0.46, 0.27), z * Vector2(0.92, 0.54)))
			d.solids.append(Rect2(at - z * Vector2(0.27, 0.46), z * Vector2(0.54, 0.92)))
		elif _has(q[0], LOW):
			d.covers.append(box)
		else:
			d.solids.append(box)
	for q in out:
		d.props.append([q[0], Vector2(q[1], q[2]) * T, q[3], 0, 2.0, float(q[2]) * T, 1.0, 160.0])
	for q in belts:
		d.rides.belt(q[0], q[1], q[2], q[3])
	if not belts.is_empty():
		d.rides.desk = desk * T
	for l in pools:
		d.lamps.append(Vector2(l[0], l[1]) * T)
	_shut(d)
	# where someone or something can stand in each room: its middle, or the
	# nearest clear floor to it
	for i in range(rooms.size()):
		d.plan.spots[i] = _clear(d, i)

## Floor cut off behind furniture counts as furniture, so no guard, crate or
## animal is ever put where you can't get to it.
func _shut(d):
	d.build_nav()
	var from := Vector2i(d.exit_p / T)
	var seen := {from: true}
	var line: Array = [from]
	while not line.is_empty():
		var a: Vector2i = line.pop_back()
		for q in [a + Vector2i(1, 0), a + Vector2i(-1, 0), a + Vector2i(0, 1), a + Vector2i(0, -1)]:
			if d.astar.is_in_boundsv(q) and not d.astar.is_point_solid(q) and not seen.has(q):
				seen[q] = true
				line.append(q)
	for q in tiles:
		if not seen.has(q) and not d.astar.is_point_solid(q):
			d.solids.append(Rect2(Vector2(q) * T, Vector2(T, T)))

func _clear(d, i: int) -> Vector2:
	var c := _mid(i) * T
	for k in range(400):
		var q := c + Vector2.from_angle(k * 2.4) * sqrt(float(k)) * 9.0
		if d.in_room(q, i) and not d.blocked(q, 14.0):
			return q
	return d.clear_spot(c)

func _has(nm: String, list: Array) -> bool:
	return list.any(func(k): return nm.begins_with("vx_" + k))

func _wall(k: Vector2i) -> String:
	var h := V.cell_hash(k.x, k.y, 3) % 100
	if back.begins_with("vx_int_wall_back"):
		return back if h < 55 else "vx_int_wall_back_v%d%s" % [2 + h % 7, back.trim_prefix("vx_int_wall_back")]
	if back.begins_with("vx_sc_"):
		return back if h < 60 else "%s_v%d" % [back, 2 + h % 2]
	return V.tile(back, k.x, k.y)

func is_open(q: Vector2) -> bool:
	return open.any(func(o): return (o as Rect2).has_point(q))

## [colour, strength, radius] of the lamp at p, with the power on.
func lamp_at(q: Vector2) -> Array:
	for l in pools:
		if q.distance_to(Vector2(l[0], l[1]) * T) < 1.0:
			return [l[2], l[3], l[4]]
	return [lamp[absi(int(q.x / T) + int(q.y / T)) % 2], 0.7, 4.0]
