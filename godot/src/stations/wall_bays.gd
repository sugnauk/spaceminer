extends RefCounted
## More on the back walls: three-tile bays that take the place of three plain
## wall tiles, and crowns that stand a plain wall up to a bay's height. The
## plain walls stay what they were: the bays are built on the same skin.
## Models: art/voxel/pipeline/site_walls.py (vx_sw_*).
##
##   site(s, look)  a mission site (site_depth.gd, before its pillars)
##   hall(room)     a station deck (deck_room.gd, once everything is in); walls
##                  of one or two tiles have pieces of their own (_steps())
##
## A wall only grows where no floor lies close behind it, and a bay only goes
## where nothing tall stands or hangs in front of it.

const Vary := preload("res://src/art/vx_vary.gd")
const InteriorLight := preload("res://src/art/interior_light.gd")
const SiteDark := preload("res://src/stations/site_dark.gd")
const DeckSlants := preload("res://src/stations/deck_slants.gd")
const T := 24.0
const V := 1.5
const LOOKS := ["ds", "fc", "bk", "op", "cv"]
const BAYS := 3
const HALLS := 4
const WINDOW := 1               # which of them is a window (art/room_life.gd has the sun through it)
const STEPS := 5                # pieces for walls of one and two tiles (the first four are the bays' subjects)
const WIDE := 3                 # tiles
const BEHIND := 3               # rows behind a wall that must be free of floor
const CROWN_Z := 13.0 * V       # a plain site wall's height
const LAMP := {"fc": [InteriorLight.WHITE, 0.3], "ds": [InteriorLight.COLD, 0.14], "bk": [InteriorLight.SODIUM, 0.4],
	"op": [InteriorLight.SODIUM, 0.34], "cv": [InteriorLight.LANTERN, 0.22]}

## Puts them up in a mission site. Returns [[rect, height in voxels], ...] of
## the bays, for what goes on the walls after them.
static func site(s, look: String, things: Array, fix: Array, free: Callable) -> Array:
	var out: Array = []
	if not look in LOOKS:
		return out
	var skin := "vx_pr_rock_wall" if look in ["cv", "op"] and s.art() != null or look == "cv" else "vx_int_hull_ew"
	if s.art() != null and str(s.art().back).begins_with("vx_int_wall_back"):
		skin = "vx_int_wall_back"
		if not look in ["ds", "fc"]:
			return out
	var kind := "bay"
	var kit := ""
	if skin == "vx_int_wall_back":            # the station's own tall walls
		kind = "hall"
		kit = str(s.art().back).trim_prefix(skin)
	var set_ := "cv" if skin == "vx_pr_rock_wall" else look
	var wall := {}                          # floor tile -> its wall's prop
	for pr in s.props:
		if str(pr[0]).begins_with(skin):
			wall[Vector2i(floori(pr[1].x / T), roundi(pr[1].y / T))] = pr
	var gone := {}
	var last := -1
	for y in range(1, int(s.mh)):
		var x := 0
		while x < int(s.mw):
			if not _run(s, wall, x, y) or Vary.cell_hash(x, y, 61) % 100 < 25:
				x += 1
				continue
			var p := Vector2((x + WIDE * 0.5) * T, y * T)
			if not free.call(p + Vector2(0, 7), Vector2(WIDE * T - 4.0, 24), things, fix, 11.0):
				x += 1
				continue
			var k := Vary.cell_hash(x, y, 67) % BAYS
			if k == last:
				k = (k + 1) % BAYS
			last = k
			for i in range(WIDE):
				gone[wall[Vector2i(x + i, y)]] = true
			s.props.append(["vx_sw_%s_%s%s%s" % [set_, kind, _suf(k), kit], p, 0.0, s.RUST_SLOT, 0.0, p.y])
			out.append([Rect2(p - Vector2(WIDE * T * 0.5, 10), Vector2(WIDE * T, 24)), 99.0, p])
			x += WIDE + 1 + Vary.cell_hash(x, y, 71) % 3
	s.props = s.props.filter(func(pr): return not gone.has(pr))
	if skin == "vx_int_hull_ew":
		for q: Vector2i in wall:
			if gone.has(wall[q]) or not _open_behind(s, q.x, q.y):
				continue
			var h := Vary.cell_hash(q.x, q.y, 73) % 10
			var c: Vector2 = wall[q][1]
			s.props.append(["vx_sw_%s_crown%s" % [look, _suf(0 if h < 5 else (1 if h < 8 else 2))], c, 0.0, s.RUST_SLOT, CROWN_Z, c.y + 0.1])
	return out

## What stands on the mass round the rooms, three tiles by two, where it hides
## no floor: [[model, its lower middle tile, height in voxels], ...].
static func hulks(s, look: String, high: Dictionary, away: Dictionary) -> Array:
	var out: Array = []
	if not look in LOOKS:
		return out
	var used := {}
	for q: Vector2i in high:
		if Vary.cell_hash(q.x, q.y, 81) % 100 >= 34:
			continue
		var ok := true
		var low := 99
		for x in range(-1, 2):
			for y in range(-1, 1):
				var n := q + Vector2i(x, y)
				ok = ok and high.has(n) and not used.has(n)
				low = mini(low, int(high.get(n, 0)))
			for y in range(-5, -1):                # nothing to walk on close behind it
				ok = ok and not s.tiles.has(q + Vector2i(x, y))
			ok = ok and int(away.get(q + Vector2i(x, 0), 0)) >= 2
		if not ok:
			continue
		for x in range(-2, 3):
			for y in range(-2, 2):
				used[q + Vector2i(x, y)] = true
		var k := Vary.cell_hash(q.x, q.y, 83) % 3
		if look == "cv" and not SiteDark.lit(s, (Vector2(q) + Vector2(0.5, 0)) * T):
			k = 1                        # what glows would float in the dark
		out.append(["vx_sw_%s_hulk%s" % [look, _suf(k)], q, low])
	return out

static func _suf(k: int) -> String:
	return "" if k == 0 else "_v%d" % (k + 1)

static func _run(s, wall: Dictionary, x: int, y: int) -> bool:
	for i in range(WIDE):
		if not wall.has(Vector2i(x + i, y)) or not _open_behind(s, x + i, y):
			return false
	return true

static func _open_behind(s, x: int, y: int) -> bool:
	for k in range(1, BEHIND + 1):
		if s.tiles.has(Vector2i(x, y - k)):
			return false
	return true

## Along the back walls of a station: a bay every few tiles.
static func hall(room):
	for f in range(room.props.size()):
		var row := {}                       # [y, height] -> {tile x: prop}
		var others: Array = []
		for pr in room.props[f]:
			var nm := str(pr[0])
			if nm.begins_with("vx_int_wall_back") and not nm.begins_with("vx_int_wall_back_door"):
				var key := Vector2i(roundi(pr[1].y * 2.0), roundi(pr[4] * 2.0))
				if not row.has(key):
					row[key] = {}
				row[key][floori(pr[1].x / T)] = pr
			else:
				others.append(pr)
		var gone := {}
		var put: Array = []
		var last := -1
		for key: Vector2i in row:
			var l: Dictionary = row[key]
			var xs: Array = l.keys()
			xs.sort()
			var next := -999
			for x: int in xs:
				if x < next or not l.has(x + 1) or not l.has(x + 2) or Vary.cell_hash(x, key.x, 61) % 100 < 20:
					continue
				var p := Vector2((x + WIDE * 0.5) * T, key.x * 0.5)
				var z := key.y * 0.5
				if not _clear(room, others, p, z):
					continue
				var k := Vary.cell_hash(x, key.x, 67) % HALLS
				if k == last:
					k = (k + 1) % HALLS
				last = k
				for i in range(WIDE):
					gone[l[x + i]] = true
				put.append(["vx_sw_hall_bay" + _suf(k), p, z, l[x][3], k])
				next = x + WIDE + 2 + Vary.cell_hash(x, key.x, 71) % 3
		for key: Vector2i in row:
			_steps(room, others, key, row[key], gone, put)
		_slants(room, f, others, put)
		room.props[f] = room.props[f].filter(func(pr): return not gone.has(pr))
		room.bf = f
		for q in put:
			room.add_prop(q[0], q[1], q[3], 0.0, Vector2.ZERO, q[2])

## Walls of one or two tiles, where a round deck goes in steps: a piece of their
## own width on most, no two alike side by side.
static func _steps(room, others: Array, key: Vector2i, l: Dictionary, gone: Dictionary, put: Array):
	for x: int in l:
		if l.has(x - 1) or l.has(x + 2):
			continue
		var n := 2 if l.has(x + 1) else 1
		if Vary.cell_hash(x, key.x, 87) % 100 < (20 if n == 2 else 40):
			continue
		var p := Vector2((x + n * 0.5) * T, key.x * 0.5)
		var z := key.y * 0.5
		if not _clear(room, others, p, z, n):
			continue
		var k := Vary.cell_hash(x, key.x, 89) % STEPS
		var near: Array = put.filter(func(q): return (q[1] as Vector2).distance_to(p) < 4.5 * T).map(func(q): return int(q[4]))
		if range(n).any(func(i): return str(l[x + i][0]).contains("_window")):
			k = WINDOW               # the sun still falls in where it did
		else:
			for i in range(STEPS):
				if not near.has(k) and k != WINDOW:
					break
				k = (k + 1) % STEPS
		for i in range(n):
			gone[l[x + i]] = true
		put.append(["vx_sw_hall_%s%s" % ["nook" if n == 1 else "pair", _suf(k)], p, z, l[x][3], k])

## The same along slanted walls (deck_slants.gd): pieces of one and three
## tiles, and plain wall between. The Vharr's keep their own skin.
static func _slants(room, f: int, others: Array, put: Array):
	if room.kit == "hive":
		return
	var near: Array = put.map(func(q): return [q[1], int(q[4])])
	for run: Array in DeckSlants.runs(room.cuts[f]):
		var i := 0
		while i < run.size():
			var s: Dictionary = run[i]
			var h := Vary.cell_hash(s.x, s.y, 87) % 100
			var n := WIDE if h < 45 and i + WIDE <= run.size() else 1
			if h >= 80:
				i += 1
				continue
			var some: Array = run.slice(i, i + n)
			var p: Vector2 = room.at(f, s.x + n * 0.5, s.y0 + s.slope * n * 0.5) + Vector2(0, -4.5)
			var old: Array = []
			for q in some:
				old.append_array(q.props)
			if not _clear(room, others.filter(func(pr): return not old.has(pr)), p, s.z, n):
				i += 1
				continue
			var kinds := HALLS if n == WIDE else STEPS
			var k := Vary.cell_hash(s.x, s.y, 89) % kinds
			if old.any(func(pr): return str(pr[0]).contains("_window")):
				k = WINDOW
			else:
				for _try in range(kinds):
					if k != WINDOW and not near.any(func(q): return q[1] == k and p.distance_to(q[0]) < 5.0 * T):
						break
					k = (k + 1) % kinds
			near.append([p, k])
			room.props[f] = room.props[f].filter(func(pr): return not old.has(pr))
			for q in some:
				q.props = []
			for c in range(n):                  # a tile at a time: smaller copies, and people stand before each
				var at_ := p + Vector2(1.0, s.slope) * (c + 0.5 - n * 0.5) * T
				DeckSlants.put(room, f, some[c], "vx_sw_hall_%s%s" % ["bay" if n == WIDE else "nook", _suf(k)], at_, c if n == WIDE else -1)
			i += n

## Nothing tall stands or hangs before a stretch of wall, `n` tiles of it.
static func _clear(room, others: Array, p: Vector2, z: float, n := WIDE) -> bool:
	var box := Rect2(p - Vector2(n * T * 0.5 - 3.0, 10), Vector2(n * T - 6.0, 34))
	for pr in others:
		var q: Vector2 = pr[1]
		if absf(q.x - p.x) > 160.0 or absf(q.y - p.y) > 160.0:
			continue
		var sp = room.vox.sprite(str(pr[0]))
		if sp == null:
			continue
		var by: float = V * float(sp.get("fine", 1.0))
		if float(pr[4]) + float(sp.depth) * by < z + 14.0:
			continue
		var half := Vector2(float(sp.w), float(sp.h)) * by * 0.5
		var on := Vector2.from_angle(float(pr[2])).abs()
		half = Vector2(half.x * on.x + half.y * on.y, half.x * on.y + half.y * on.x)
		if box.intersects(Rect2(q - half, half * 2.0)):
			return false
	return true
