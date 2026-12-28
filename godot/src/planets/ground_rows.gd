extends RefCounted
## Room for the moves on open ground (onfoot/vault.gd, tuck.gd, rolls.gd,
## stations/site_doors.gd): what stations/site_furnish.gd rows() and
## site_doors.gd do for a site in space, for the camps, forts, caves, diggings,
## wrecks, villages and gorges the ground contracts are fought on. Called by
## surface_gen.gd, all of it static, with dice of its own.
##
##   lay()     once the ground and its ramps are there, before rocks and plants:
##             yards (a walled corner of the place with two leaves to kick in, a
##             crate and whoever minds it: m.yards), then low cover across the
##             ways in and about the site, a slide apart, a gap past one end
##   soften()  at the very end: knee-high rocks and wreckage stop being walls. You
##             see and shoot over them, duck behind them and vault them
##
## Never on a road that something drives, by a landing place, or where people,
## loot and jobs stand (_keep()).

const T := 24.0
const Furnish := preload("res://src/stations/site_furnish.gd")
const KINDS := ["camp", "bunker", "cave", "crash", "ore", "settlement", "gorge", "fortress", "fallen"]
const ROOM := Furnish.ROW_ROOM
const BY := Furnish.ROW_BY
const APART := Furnish.ROW
const SHARE := 1.35              # low things for every 100 tiles of the site
const WAY_IN := {"gorge": 18, "fortress": 10}   # ... and on the way there from your ship (7)
const MOST := 34
## What stands low in each kind of place: [model, wide, deep], all under
## vault.gd HIGH. The first two are its own make (low_cover.py).
const LOW := {
	"camp": [["vx_int_low_outpost_0", 36, 15], ["vx_int_low_outpost_1", 26, 19], ["vx_int_crate_2x2", 26, 26], ["vx_wd_bags", 48, 16]],
	"bunker": [["vx_int_low_bunker_0", 36, 15], ["vx_int_low_bunker_1", 26, 19], ["vx_wd_bags", 48, 16], ["vx_int_crate_2x2", 26, 26]],
	"cave": [["vx_int_low_cave_0", 36, 15], ["vx_int_low_cave_1", 26, 19], ["vx_st_rock_0", 38, 20]],
	"ore": [["vx_int_low_cave_0", 36, 15], ["vx_int_low_cave_1", 26, 19], ["vx_int_fuel_cart", 26, 18], ["vx_st_rock_1", 38, 20]],
	"crash": [["vx_int_low_derelict_0", 36, 15], ["vx_int_low_derelict_1", 26, 19], ["vx_dw_chunk_2", 52, 20]],
	"settlement": [["vx_int_low_outpost_0", 36, 15], ["vx_int_low_outpost_1", 26, 19], ["vx_st_logs", 44, 18]],
	"gorge": [["vx_st_rock_0", 38, 20], ["vx_st_rock_1", 38, 20], ["vx_int_low_cave_1", 26, 19]],
	"fortress": [["vx_int_low_bunker_0", 36, 15], ["vx_int_low_bunker_1", 26, 19], ["vx_wd_bags", 48, 16], ["vx_int_crate_2x2", 26, 26]],
	"fallen": [["vx_int_low_derelict_0", 36, 15], ["vx_int_low_derelict_1", 26, 19], ["vx_dw_chunk_2", 52, 20]],
}
## Yards: how many, their walls, the lower ones on the side you look in over,
## and the make of their door (site_doors.gd LOOK).
const YARDS := {
	"camp": [2, "vx_ter_scrapwall", "vx_ter_scrapwall", "hut"], "bunker": [2, "vx_wd_wall", "vx_st_barricade_0", "steel"],
	"cave": [1, "vx_ter_scrapwall", "vx_ter_scrapwall", "hut"], "ore": [1, "vx_ter_scrapwall", "vx_ter_scrapwall", "hut"],
	"crash": [1, "vx_ter_scrapwall", "vx_ter_scrapwall", "hut"], "fortress": [2, "vx_wd_wall", "vx_st_barricade_0", "steel"],
	"fallen": [1, "vx_ter_scrapwall", "vx_ter_scrapwall", "hut"],
}
const YARD_AT := {"fallen": 1}   # which of its rooms they are nearest to: here the Clan's camp
## Crates and barricades just too high to go over: this share is swapped for low ones.
const TALL := {"vx_int_crates": 1, "vx_int_clut_barrels": 1, "vx_ter_scrap_crate": 1, "vx_st_barricade_0": 0}
const SWAP := 0.45
const SIZES := [Vector2i(9, 8), Vector2i(8, 8), Vector2i(8, 7), Vector2i(7, 7), Vector2i(8, 6), Vector2i(7, 6), Vector2i(6, 6)]      # tiles, walls and all
const ROUND := 12                # and this far outside the middle of the site, if there is no room in it
const PIECE := 34.0
const THICK := 12.0
const YARDS_APART := 260.0
## Knee-high things: up to this scale you still go over them.
const SOFT := {"vx_ter_boulder_0": 1.12, "vx_ter_boulder_1": 1.9, "vx_ter_rock_l0": 1.0, "vx_ter_rock_l1": 1.75, "vx_ter_rock_l2": 2.4, "vx_ter_debris_0": 1.04, "vx_ter_debris_1": 1.04, "vx_ter_debris_2": 1.0,
	"vx_wreck_chunk_0": 2.0, "vx_wreck_chunk_1": 2.0, "vx_wreck_chunk_2": 2.0, "vx_st_beds": 1.3, "vx_st_logs": 1.15, "vx_fl_log": 1.2, "vx_fl_stump": 1.75}

static func _gen():
	return load("res://src/planets/surface_gen.gd")

static func lay(m: Dictionary, site: Dictionary):
	var kind := str(m.kind)
	if not kind in KINDS or m.rooms.is_empty() or m.get("own_rows", false):
		return                                # a place that lays its own by hand (wildsites/story.gd)
	var Gen = _gen()
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([int(site.get("seed", 1)), kind, "rows"])
	var done: bool = m.has("yards")
	# under the longest ship that lands here, and at the foot of its ramp
	var Plans = Gen.wild_plans()
	var hull: Rect2 = Plans.ship_box(Plans.ship_at(m.pads[0], Plans.BIGGEST.y * T), Plans.BIGGEST)
	m.keep_off = m.get("keep_off", []) + [hull.grow_individual(50.0, 10.0, 50.0, 110.0)]
	_lower(m, LOW[kind], dice)
	var keep := _keep(m)
	if not done:
		m.yards = []
		if YARDS.has(kind):
			_yards(Gen, m, YARDS[kind], keep, dice)
	_rows(Gen, m, LOW[kind], keep, dice)

## The yards alone, for a place that fills up before lay() comes round (big_gen.gd's fort).
static func early(m: Dictionary):
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([int(m.fort.c.x), float(m.fort.warp), "yards"])
	m.keep_off = []
	m.yards = []
	_yards(_gen(), m, YARDS[str(m.kind)], _keep(m), dice)

## Some of the cover that is there already, made low.
static func _lower(m: Dictionary, low: Array, dice: RandomNumberGenerator):
	for pr in m.props:
		if not TALL.has(pr[0]) or (pr[5] as Vector2) == Vector2.ZERO or dice.randf() >= SWAP:
			continue
		var i: int = m.covers.find(Rect2(pr[1] - (pr[5] as Vector2) * 0.5, pr[5]))
		if i < 0:
			continue
		var e: Array = low[TALL[pr[0]]]
		pr[0] = str(e[0])
		pr[2] = 0.0
		pr[3] = 1.0
		pr[5] = Vector2(e[1], e[2])
		m.covers[i] = Rect2(pr[1] - (pr[5] as Vector2) * 0.5, pr[5])

static func soften(m: Dictionary):
	if not str(m.kind) in KINDS:
		return
	for pr in m.props:
		if (pr[5] as Vector2) == Vector2.ZERO or float(pr[3]) > float(SOFT.get(pr[0], -1.0)):
			continue
		var r := Rect2(pr[1] - (pr[5] as Vector2) * 0.5, pr[5])
		var i: int = m.solids.find(r)
		if i >= 0:
			m.solids.remove_at(i)
			m.covers.append(r)

## Circles nothing may stand in: [middle, how far].
static func _keep(m: Dictionary) -> Array:
	var out: Array = []
	for l in [[m.foes, 13.0], [m.crates, 30.0], [m.salvage, 44.0], [m.kiosks, 60.0], [m.ore, 40.0]]:
		for e in l[0]:
			out.append([e.p, l[1]])
	for p in m.survivors + m.npcs:
		out.append([p, 60.0])
	out.append([m.boss_p, 52.0])
	for p in m.get("fires", []):
		out.append([p, 56.0])
	for pd in m.pads:                          # room to land, and for the foot of any ship's ramp
		out.append([pd.c, 240.0])
	for k in ["town", "gorge", "fort", "fallen"]:      # field_jobs.gd uses every spot named here
		if m.has(k):
			_spots(m[k], out, 54.0)
	return out

static func _spots(v, out: Array, r: float):
	match typeof(v):
		TYPE_VECTOR2:
			out.append([v, r])
		TYPE_DICTIONARY:
			for k in v:
				if not str(k) in ["c", "plates", "floor", "inside", "roof", "water", "road", "roads", "scar", "solid"]:
					_spots(v[k], out, r)
		TYPE_ARRAY:
			for q in v:
				_spots(q, out, r)

## Level, dry, open ground all over this rectangle, nothing on it.
static func _free(Gen, m: Dictionary, r: Rect2, keep: Array, road := true) -> bool:
	var a: Vector2i = Gen.tile_of(r.position)
	var b: Vector2i = Gen.tile_of(r.end)
	if a.x < Gen.EDGE + 1 or a.y < Gen.RIDGE + 3 or b.x >= Gen.W - Gen.EDGE - 1 or b.y >= Gen.H - Gen.EDGE - 1:
		return false
	var l: int = m.lv[a.y * Gen.W + a.x]
	var pre: PackedByteArray = m.get("nat_pre", PackedByteArray())
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var i: int = y * Gen.W + x
			if m.lv[i] != l or m.ramp[i] != 0 or m.block[i] != 0 or not pre.is_empty() and pre[i] != 0 or m.has("span") and m.span.has(i) \
					or not road and m.surf[i] == Gen.SURF_PATH:
				return false
	for q in keep:
		if (q[0] as Vector2).distance_to((q[0] as Vector2).clamp(r.position, r.end)) < float(q[1]):
			return false
	return not (m.solids + m.covers + m.keep_off).any(func(q): return (q as Rect2).intersects(r)) and not m.props.any(func(pr): return r.grow(14.0).has_point(pr[1]))

# ------------------------------------------------------------------- yards

static func _yards(Gen, m: Dictionary, how: Array, keep: Array, dice: RandomNumberGenerator):
	# clear of what stands in one: the people and loot that move in may be anywhere
	var still: Array = keep.filter(func(q): return float(q[1]) > 30.0)
	var room: Rect2i = m.rooms[int(YARD_AT.get(str(m.kind), 0))]
	var mid := Vector2(room.get_center())
	var tight: bool = str(m.kind) == "fortress"      # a crowded yard, and only boots on its paths
	for n in range(int(how[0])):
		var best := {}
		for sz: Vector2i in SIZES:
			for y in range(room.position.y - ROUND, room.end.y + ROUND - sz.y):
				for x in range(room.position.x - ROUND, room.end.x + ROUND - sz.x):
					var c := Vector2(x, y) + Vector2(sz) * 0.5
					var far := (c - mid).length() + dice.randf() * 3.0
					if not best.is_empty() and far >= float(best.far) or m.yards.any(func(q): return (q.p as Vector2).distance_to(c * T) < YARDS_APART):
						continue
					if _free(Gen, m, Rect2(Vector2(x, y) * T, Vector2(sz) * T).grow(T * (0.5 if tight else 0.8)), still, tight):
						best = {"far": far, "r": Rect2i(x, y, sz.x, sz.y)}
			if not best.is_empty():
				break
		if best.is_empty():
			return
		_yard(Gen, m, best.r, how, keep, dice)

static func _yard(Gen, m: Dictionary, r: Rect2i, how: Array, keep: Array, dice: RandomNumberGenerator):
	var box := Rect2(Vector2(r.position) * T, Vector2(r.size) * T).grow(-T * 0.5)      # down the middle of its outer tiles
	# its door looks the way you come from: south, or the side nearer your ship
	var pad: Vector2 = m.pads[0].c
	var by := Vector2i(1 if pad.x > box.get_center().x else -1, 0)
	var side := Vector2i(0, 1) if dice.randf() < 0.75 else by
	var long := r.size.x if side.y != 0 else r.size.y
	var k := dice.randi_range(2, long - 4)
	if side.x != 0:
		k = mini(k, long - 5) if long > 7 else 2      # clear of the near wall, which hides its foot
	if not _front(Gen, m, r, side, k):                # something stands before it: try the others
		for q in [Vector2i(0, 1), by, -by]:
			var l := r.size.x if q.y != 0 else r.size.y
			for n in range(2, l - 3 if q.y != 0 else maxi(3, l - 4)):
				if not _front(Gen, m, r, side, k) and _front(Gen, m, r, q, n):
					side = q
					k = n
	var a := Vector2(box.position.x if side.y != 0 else (box.end.x if side.x > 0 else box.position.x), box.end.y if side.y != 0 else box.position.y)
	var u := Vector2(1, 0) if side.y != 0 else Vector2(0, 1)
	var d0 := (k - 0.5) * T
	var door := a + u * (d0 + T)
	for w in [[box.position, Vector2(1, 0), box.size.x, 1, Vector2i(0, -1)], [Vector2(box.position.x, box.end.y), Vector2(1, 0), box.size.x, 2, Vector2i(0, 1)],
			[box.position, Vector2(0, 1), box.size.y, 1, Vector2i(-1, 0)], [Vector2(box.end.x, box.position.y), Vector2(0, 1), box.size.y, 1, Vector2i(1, 0)]]:
		if w[4] == side:
			_wall(m, str(how[w[3]]), w[0], w[1], d0)
			_wall(m, str(how[w[3]]), (w[0] as Vector2) + (w[1] as Vector2) * (d0 + T * 2.0), w[1], float(w[2]) - d0 - T * 2.0)
		else:
			_wall(m, str(how[w[3]]), w[0], w[1], w[2])
	var into := -Vector2(side)
	m.yards.append({"p": box.get_center(), "r": box, "door": {"p": door, "u": u, "n": Vector2(u.y, u.x), "half": T, "look": str(how[3])},
		"in": [door + into * 50.0 + u * 15.0, door + into * 50.0 - u * 15.0]})
	m.keep_off.append(box.grow(T))
	m.keep_off.append(Rect2(door - into * 40.0, Vector2.ZERO).grow(44.0))
	m.lamps.append(door - into * 16.0 + u * 30.0)
	# what they lock away: the nearest plain crate moves in, and two of them mind it
	var plain: Array = m.crates.filter(func(c): return not c.rare and not c.get("kept", false))
	plain.sort_custom(func(p, q): return (p.p as Vector2).distance_to(door) < (q.p as Vector2).distance_to(door))
	var back := box.get_center() + into * (box.size.dot(into.abs()) * 0.5 - 26.0)
	if side.x != 0:
		back.y = box.position.y + 30.0
	if not plain.is_empty():
		plain[0].p = back
		plain[0].kept = true
	# trodden bare, and stacked in the corners
	var Path: int = Gen.SURF_PATH
	for y in range(r.position.y + 1, r.end.y - 1):
		for x in range(r.position.x + 1, r.end.x - 1):
			if m.surf[y * Gen.W + x] == Gen.SURF_GROUND:
				m.surf[y * Gen.W + x] = Path
	for e in [["vx_int_crates", Vector2(24, 16), box.position + Vector2(24, 24)], ["vx_int_clut_sacks", Vector2(22, 14), Vector2(box.end.x - 23.0, box.position.y + 22.0)]]:
		var at := Rect2((e[2] as Vector2) - (e[1] as Vector2) * 0.5, e[1])
		if at.get_center().distance_to(back) > 40.0 and not (m.yards[-1]["in"] as Array).any(func(q): return at.grow(16.0).has_point(q)) and not at.grow(34.0).has_point(door):
			Gen._prop(m, str(e[0]), e[2], 0.0, 1.0, e[1], 0, true)
	var foes: Array = m.foes.filter(func(f): return not f.get("kept", false))
	foes.sort_custom(func(p, q): return (p.p as Vector2).distance_to(door) < (q.p as Vector2).distance_to(door))
	for i in range(clampi(foes.size() - 3, 0, 2)):
		foes[i].p = m.yards[-1]["in"][i]
		foes[i].kept = true
	for i in range(keep.size() - 1, -1, -1):          # they have moved
		if float(keep[i][1]) <= 30.0:
			keep.remove_at(i)
	keep.append_array(m.foes.map(func(f): return [f.p, 13.0]) + m.crates.map(func(c): return [c.p, 30.0]))

## Open ground before a door k tiles along this side of the yard, two tiles wide?
static func _front(Gen, m: Dictionary, r: Rect2i, side: Vector2i, k: int) -> bool:
	var at := Vector2i(r.position.x + k, r.end.y) if side.y != 0 else Vector2i(r.end.x if side.x > 0 else r.position.x - 2, r.position.y + k)
	return _free(Gen, m, Rect2(Vector2(at) * T, Vector2(2, 2) * T).grow(-2.0), [])

## Pieces end to end from p along u, solid as one.
static func _wall(m: Dictionary, model: String, p: Vector2, u: Vector2, long: float):
	if long < 6.0:
		return
	var step := PIECE if model != "vx_st_barricade_0" else 46.0
	var n := maxi(1, roundi(long / step))
	for i in range(n):
		m.props.append([model, p + u * long * ((i + 0.5) / n), u.angle(), 1.0, 0, Vector2.ZERO])
	# no thicker at its ends: a doorway keeps its two whole tiles, or the ways round (street_nav.gd) miss it
	var side := Vector2(u.y, u.x).abs() * THICK * 0.5
	m.solids.append(Rect2(p, u * long).abs().grow_individual(side.x, side.y, side.x, side.y))

# --------------------------------------------------------------- low cover

static func _rows(Gen, m: Dictionary, low: Array, keep: Array, dice: RandomNumberGenerator):
	var site := 0.0
	for r: Rect2i in m.rooms:
		site += r.get_area()
	var left := mini(MOST, int(site * SHARE / 100.0))
	var laid: Array = []
	# across every way there is from your ship, the one to the middle of it first
	var from := _ways(Gen, m)
	var goals: Array = [m.boss_p] + m.crates.map(func(q): return q.p) + m.foes.map(func(q): return q.p) + m.survivors + m.salvage.map(func(q): return q.p)
	for q in m.get("gorge", {}).get("road", []):
		goals.append(q)
	var out := int(WAY_IN.get(str(m.kind), 7))
	for goal: Vector2 in goals:
		var way := _back(Gen, from, goal)
		var sg := 1.0 if dice.randf() < 0.5 else -1.0
		for k in range(3, way.size() - 3):
			var at: Vector2 = way[k]
			var there: bool = m.rooms.any(func(r): return (r as Rect2i).grow(2).has_point(Vector2i(at / T)))
			if (left if there else out) <= 0 or laid.any(func(q): return at.distance_to(q) < APART):
				continue
			var u: Vector2 = way[k + 3] - way[k - 3]
			var tall := absf(u.y) >= absf(u.x)
			for off in [sg * 24.0, -sg * 24.0, sg * 44.0, -sg * 44.0, sg * 66.0, -sg * 66.0, sg * 100.0, -sg * 100.0, sg * 128.0, -sg * 128.0]:
				if _put(Gen, m, low, at + (Vector2(off, 0) if tall else Vector2(0, off)), tall, keep, dice):
					laid.append(at)
					sg = -signf(off)
					left -= 1 if there else 0
					out -= 0 if there else 1
					break
	# then wherever in it there is still nothing to run to
	for t in range(500):
		if left <= 0:
			return
		var r: Rect2i = m.rooms[dice.randi() % m.rooms.size()]
		var at := (Vector2(r.position) + Vector2(dice.randf(), dice.randf()) * Vector2(r.size)) * T
		if not laid.any(func(q): return at.distance_to(q) < APART * 0.8) and _put(Gen, m, low, at, dice.randf() < 0.5, keep, dice):
			laid.append(at)
			left -= 1

## One low thing at p, broadside to who goes north or south (`tall`) or across,
## with room to run up, to land, and to walk past one end.
static func _put(Gen, m: Dictionary, low: Array, p: Vector2, tall: bool, keep: Array, dice: RandomNumberGenerator) -> bool:
	var e: Array = low[0 if dice.randf() < 0.45 else dice.randi_range(1, low.size() - 1)]
	var sz := Vector2(e[1], e[2]) if tall else Vector2(e[2], e[1])
	var u := Vector2(0, 1) if tall else Vector2(1, 0)
	var side := Vector2(u.y, u.x)
	var need := Rect2(p - sz * 0.5, sz).grow_individual(5.0 + ROOM * u.x, 5.0 + ROOM * u.y, 5.0 + ROOM * u.x, 5.0 + ROOM * u.y)
	var road := str(m.kind) in ["camp", "bunker", "cave", "crash", "ore"]      # nobody drives there
	for sg in [1.0, -1.0]:
		var whole := need.merge(Rect2(need.position + side * BY * sg, need.size))
		if _free(Gen, m, whole, keep, road):
			Gen._prop(m, str(e[0]), p, 0.0 if tall else PI * 0.5, 1.0, sz, 0, true)
			m.keep_off.append(whole)
			return true
	return false

## Every tile you can walk to from your ship, and the one before it.
static func _ways(Gen, m: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(Gen.W * Gen.H)
	out.fill(-1)
	var shut: PackedByteArray = m.block.duplicate()
	for r: Rect2 in m.solids + m.covers:
		var a := ((r.position - Vector2(7, 5)) / T - Vector2(0.5, 0.5)).ceil()
		var b := ((r.end + Vector2(7, 5)) / T - Vector2(0.5, 0.5)).floor()
		for y in range(maxi(0, int(a.y)), mini(Gen.H - 1, int(b.y)) + 1):
			for x in range(maxi(0, int(a.x)), mini(Gen.W - 1, int(b.x)) + 1):
				shut[y * Gen.W + x] = 1
	var from: Vector2i = Gen.tile_of(m.pads[0].c)
	var line: Array = [from]
	out[from.y * Gen.W + from.x] = from.y * Gen.W + from.x
	var head := 0
	while head < line.size():
		var a: Vector2i = line[head]
		head += 1
		for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
			var b: Vector2i = a + d
			var i: int = b.y * Gen.W + b.x
			if b.x >= 0 and b.y >= 0 and b.x < Gen.W and b.y < Gen.H and out[i] < 0 and shut[i] == 0 and Gen._walk_step(m, a, b):
				out[i] = a.y * Gen.W + a.x
				line.append(b)
	return out

static func _back(Gen, from: PackedInt32Array, goal: Vector2) -> Array:
	var t: Vector2i = Gen.tile_of(goal)
	var i: int = t.y * Gen.W + t.x
	var out: Array = []
	if from[i] < 0:
		return out
	while from[i] != i:
		out.push_front((Vector2(i % int(Gen.W), i / int(Gen.W)) + Vector2(0.5, 0.5)) * T)
		i = from[i]
	return out
