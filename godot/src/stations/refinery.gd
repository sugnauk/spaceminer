extends "res://src/stations/deep_site.gd"
## A refinery on foot (mission overhaul stage 6, Dec 2026; contract type and
## scene mode "refinery"): four steel islands over a bowl of molten ore. You
## come in along the landing arm, and the control room is at the other corner.
## `sv` says what for:
##
##   meltdown   open the four cooling valves and throw the dump lever in the
##              control room before the clock runs out
##   raiders    their leader, by the crucible, and half of the crew
##   engineers  four people cut off behind the channels, walked back
##   sabotage   (illegal) charges on three pumps and the control room, then out
##              before the melt sets
##
## What is only here:
##
##   valves     a channel of melt cuts each island in two. Its valve (one on
##              either side) puts a skin on it for COOL seconds that anyone
##              can walk on, and that burns whoever is still there afterwards
##   steam      two wheels send steam through a stretch full of vents: it burns
##              everyone in it, and nobody sees through it
##   red tanks  go up when you hit one, and take the next one with them
##   pipes      the bridges north and south: out of sight, and no cover at all
##   crucible   turns towards you and pours, every CYCLE seconds you are near
##   control    three levers, once each: all the steam, all the valves, the pot
##
## Who sits about and who still works there: works_life.gd.
##
## There is always a way on without any valve: up the west stairs, over the
## north pipe, down the east stairs, and back over the catwalk. The valves
## make short cuts, and open the far end of each island.
##
## Two maps (`m.map`): the islands (ISLES), and the falls (FALLS): three
## terraces, one river of melt that runs down through all of them, and the
## control room beside its source at the top. There the catwalks at the foot of
## each terrace are the way round, and the valve house and the control room lie
## behind channels.
##
## The plan is what you see from space (vx_rn_works, vx_rn_falls), mirrored for half of the
## seeds; outlines, furniture, tanks and people change. Models:
## art/voxel/pipeline/refinery_site.py (vx_rn_*).

const HI := 36.0                 # how far the northern islands stand above the others
const SEA := -87.0
const COOL := 26.0
const GLOW_T := 4.0              # the last of it, when it shows
const BURN := 26.0
const STEAM_T := 6.0
const STEAM_CD := 30.0
const STEAM_R := 42.0
const STEAM_DMG := 22.0          # a second
const TANK_R := 92.0
const TANK_DMG := 120.0
const CYCLE := 21.0
const WARN := 3.0
const POUR := 3.4
const POT_R := 93.0              # its stand
const REACH := 236.0             # how far it pours
const HALF := 0.4                # rad either side
const POT_DMG := 38.0            # a second
const POT_NEAR := 330.0
const CLOCK := 330.0             # s before the melt gets away
const ESCAPE_T := 70.0              # s to get off once the last charge has gone
## name, middle and size (tiles), height, which column its channel starts in, the names either side of it
const ISLES := [
	{"c": Vector2(22, 48), "r": Vector2(16, 12), "z": 0.0, "ch": 27, "near": "The landing stage", "far": "The fuel yard"},
	{"c": Vector2(22, 18), "r": Vector2(16, 11), "z": HI, "ch": 14, "near": "The ore stage", "far": "The valve house"},
	{"c": Vector2(70, 17), "r": Vector2(16, 11), "z": HI, "ch": 69, "near": "The tank deck", "far": "The far tanks"},
	{"c": Vector2(70, 47), "r": Vector2(20, 14), "z": 0.0, "ch": 80, "near": "The pouring floor", "far": "The control room"}]
## The terraces: the column each channel starts in, and the places from left to
## right between them. `far` is what a channel's valve opens the way to.
const FALLS := [
	{"c": Vector2(42, 80), "r": Vector2(30, 12), "z": 0.0, "cuts": [41], "parts": ["The landing stage", "The fuel yard"], "far": ["The fuel yard"], "near": "The landing stage"},
	{"c": Vector2(42, 48), "r": Vector2(32, 12), "z": HI, "cuts": [36], "parts": ["The ore stage", "The pouring floor"], "far": ["The pouring floor"], "near": "The ore stage"},
	{"c": Vector2(42, 19), "r": Vector2(34, 12), "z": HI * 2.0, "cuts": [31, 58], "parts": ["The valve house", "The tank deck", "The control room"], "far": ["The valve house", "The control room"], "near": "The tank deck"},
	{"c": Vector2(86, 50), "r": Vector2(9, 9), "z": HI, "cuts": [], "parts": ["The far tanks"], "far": [], "near": "The far tanks"}]
## where things stand on each map: wheels and their vents, the crucible, the
## control desk, pumps, fuel, silos, how far down each channel its valves are
const SPOTS := [
	{"wheels": [Vector2(33.5, 17.2), Vector2(35.2, 50.6)], "vents": [[Vector2(57.5, 14), Vector2(60.5, 11), Vector2(61.5, 17), Vector2(65, 14), Vector2(64.5, 20)], [Vector2(52.5, 47.5), Vector2(54.5, 42.5), Vector2(55, 52.5), Vector2(58, 39), Vector2(59.5, 56)]], "vent_z": [HI, 0.0],
		"pot": Vector2(64.5, 47.0), "desk": Vector2(86.9, 45.6), "pumps": [Vector2(30.5, 22.0), Vector2(78.0, 13.0), Vector2(34.0, 44.2)], "from": Vector2(27.5, 14.0), "hatch": 48, "valves": [0.68, 0.3, 0.3, 0.26],
		"fuel": [Vector2(12.5, 41.0), Vector2(17.0, 55.0), Vector2(12.0, 54.0), Vector2(20.0, 41.5)],
		"silos": [[2, Vector2(27, 10.5)], [2, Vector2(20.5, 11.5)], [3, Vector2(10, 14)], [4, Vector2(62.5, 23)], [6, Vector2(74.5, 38.5)], [6, Vector2(75, 56)], [5, Vector2(77, 21.5)]]},
	{"wheels": [Vector2(23.0, 51.0), Vector2(26.0, 76.5)], "vents": [[Vector2(43, 40), Vector2(44, 46), Vector2(43.5, 52), Vector2(48, 43), Vector2(47, 55.5)], [Vector2(49, 72), Vector2(49.5, 77.5), Vector2(48.5, 83), Vector2(53, 75), Vector2(53, 81)]], "vent_z": [HI, 0.0],
		"pot": Vector2(56.5, 48.0), "desk": Vector2(68.6, 18.0), "pumps": [Vector2(20.0, 43.5), Vector2(47.0, 12.5), Vector2(60.0, 82.0)], "from": Vector2(27.0, 45.0), "hatch": 80, "valves": [0.5, 0.42, 0.62, 0.6],
		"fuel": [Vector2(20.0, 74.0), Vector2(21.0, 86.0), Vector2(28.0, 88.0), Vector2(33.0, 73.0)],
		"silos": [[2, Vector2(15.5, 47.0)], [2, Vector2(28.0, 55.0)], [3, Vector2(15.5, 15.5)], [3, Vector2(20.0, 25.0)], [4, Vector2(41.0, 24.5)], [6, Vector2(68.5, 43.5)], [1, Vector2(54.0, 87.0)]]}]
const PLACES := ["The landing stage", "The fuel yard", "The ore stage", "The valve house", "The tank deck", "The far tanks", "The pouring floor", "The control room", "The north pipe", "The south pipe", "The catwalk"]
## how many hold each place, in that order
const ROUNDS := [0, 1, 2, 1, 2, 1, 3, 2, 0, 0, 1]
const NIGHT_SHIFT := [0, 0, 2, 0, 1, 1, 2, 2, 0, 0, 1]     # company guards, who aren't expecting anybody
const PACKS := [0, 1, 1, 1, 1, 1, 2, 1, 0, 0, 0]           # machines, which come in packs
const LEADERS := ["Kessa Rourke", "Black Ansel", "The Smelter", "Dag Ferrow", "Mother Clinker", "Harl Tenbrook"]

var chans: Array = []            # {tiles, z, y (its island's middle), cool, r, name, done, set}
var steams: Array = []           # {vents, t, cd, z}
var tanks: Array = []            # {p, r, fuse, gone}
var pumps: Array = []            # {p, fuse, gone}
var pot := {"p": Vector2.ZERO, "t": 6.0, "a": 0.0, "to": 0.0, "st": "idle", "hand": false, "u": 0.0, "tick": 0.0}
var clock := -1.0
var crew0 := 0                   # how many held it when you came
var stage_p := Vector2.ZERO      # for stills
var stair_x := []
var trough := {}                 # tiles of the troughs between the terraces

func make_life():
	return load("res://src/stations/works_life.gd").new(self, int(mission.seed) ^ 0x51f9)

func theme_name() -> String:
	return "refinery"

func site_theme() -> String:
	return "refinery"

## Billets and slag skips.
func low_kit() -> Dictionary:
	return {"look": "refinery", "per": 90}

## Nothing on the grating beside a channel (free_at() says why).
func low_keep() -> Array:
	var out: Array = [Rect2(pot.p, Vector2.ZERO).grow(POT_R + 20.0)]
	for q: Vector2i in tiles:
		if gr.model(q.x, q.y) == "grate":
			out.append(Rect2(Vector2(q) * T, Vector2(T, T)).grow(6.0))
	return out

func isles() -> Array:
	return FALLS if second() else ISLES

func spots() -> Dictionary:
	return SPOTS[1 if second() else 0]

func sp(k: String) -> Vector2:
	return at(spots()[k].x, spots()[k].y)

# -------------------------------------------------------------------- build

func generate():
	read_city()
	air = Color(0.62, 0.2, 0.06)
	side = "rust"
	mw = 98 if second() else 96
	mh = 98 if second() else 68
	flip = int(mission.seed) % 2 == 1
	bs = {"name": "the landing arm", "hall": "#5b5350", "theme": "refinery", "posts": []}
	vox.set_tint(RUST_SLOT, Color(str(bs.hall)))
	gr = Grid.new(mw, mh)
	names = PLACES.duplicate()
	for i in range(isles().size()):
		_isle(i)
	if second():
		_fall_links()
	else:
		_links()
	settle(names)
	for i in range(names.size()):
		bs.posts.append([names[i], ROUNDS[i]])
	start_room = 0
	goal_room = 7
	hatch = _west_end(spots().hatch)
	way_out = [{"k": "hatch", "p": hatch, "name": "the landing arm", "go": "Leave"}]
	exit_p = hatch
	from_room = 2
	from = sp("from")
	player.p = hatch + Vector2(-34 if flip else 34, 4)
	_floor()
	_launders()
	_rails()
	_sea()
	_wheels()
	_pot_stand()
	_control()
	_machines()
	_tanks()
	_dress()
	objective = {"kind": "refinery", "p": from, "done": false, "taken": false}
	_job()
	_people()

## An island with a ragged round edge, and the channels through it.
func _isle(i: int):
	var d: Dictionary = isles()[i]
	var c: Vector2 = d.c
	var r: Vector2 = d.r
	var dc := dice("isle%d" % i)
	var p1 := dc.randf() * TAU
	var p2 := dc.randf() * TAU
	var cuts: Array = d.get("cuts", [d.get("ch", 0)])
	var parts: Array = d.get("parts", [d.near, d.far] if i != 1 else [d.far, d.near])
	var bend := dc.randi() % 2 * 2 - 1
	var desk := Rect2(spots().desk - Vector2(3.0, 1.0), Vector2(6.0, 4.0))      # the ragged edge never bites into where you work the controls
	var mine: Array = []
	for k in range(cuts.size()):
		mine.append({"tiles": [], "z": float(d.z), "y": c.y, "cool": 0.0, "name": str(d.far[k] if d.far is Array else d.far), "done": false, "set": false})
	for y in range(floori(c.y - r.y) - 2, ceili(c.y + r.y) + 3):
		for x in range(floori(c.x - r.x) - 2, ceili(c.x + r.x) + 3):
			var q := Vector2((x + 0.5 - c.x) / r.x, (y + 0.5 - c.y) / r.y)
			var a := q.angle()
			if q.length() > 1.0 + 0.055 * sin(a * 3.0 + p1) + 0.04 * sin(a * 5.0 + p2) and not desk.has_point(Vector2(x, y) + Vector2(0.5, 0.5)) or x < 1 or x >= mw - 1:
				continue
			var shift := roundi(1.2 * sin((y - c.y) / r.y * 2.6) * bend)
			var part := 0
			var kind := "floor"
			var melt := false
			for k in range(cuts.size()):
				var w: int = x - int(cuts[k]) - shift
				if w >= 0 and w < 3:
					mine[k].tiles.append(Vector2i(fx(x), y))
					melt = true
				elif w >= 3:
					part = k + 1
				if w == -1 or w == 3:
					kind = "grate"
			if melt:
				continue
			var nm: String = parts[part]
			if kind == "floor" and nm == "The control room":
				kind = "ctrl"
			gr.put(fx(x), y, float(d.z), kind, nm)
	for ch in mine:
		var box := Rect2(Vector2(ch.tiles[0]) * T, Vector2(T, T))
		for q: Vector2i in ch.tiles:
			box = box.merge(Rect2(Vector2(q) * T, Vector2(T, T)))
		ch.r = box
		chans.append(ch)

## Two rows from one island to the next.
func _bridge(y: int, wide: int, x0: int, x1: int, z: float, kind: String, nm: String):
	for k in range(wide):
		var a := x0
		while gr.at(fx(a), y + k) != Grid.VOID:
			a += 1
		var b := x1
		while gr.at(fx(b), y + k) != Grid.VOID:
			b -= 1
		for x in range(a, b + 1):
			gr.put(fx(x), y + k, z, kind, nm)
		lanes.append([at(a - 3.0, y + wide * 0.5), at(b + 4.0, y + wide * 0.5)])

func _links():
	_bridge(13, 2, 32, 60, HI, "pipe", PLACES[8])
	_bridge(55, 2, 33, 60, 0.0, "pipe", PLACES[9])
	_bridge(46, 3, 34, 55, 0.0, "walk", PLACES[10])
	for l in [[20, 1, 0], [59, 2, 3]]:
		_stair(l[0], l[1], l[2])

## From terrace to terrace, and the catwalks at the foot of each: they start on
## a tongue of floor on either side of the melt, and pass over it.
func _fall_links():
	for l in [[24, 1, 0], [58, 1, 0], [50, 2, 1]]:
		_stair(l[0], l[1], l[2])
	for l in [[0, 63, 3, 29, 52, "walk", 10], [1, 33, 2, 28, 42, "pipe", 8]]:
		var d: Dictionary = FALLS[l[0]]
		for e in range(2):
			for c in range(3):
				var y: int = l[1]
				while gr.at(fx(l[3 + e] + c), y) == Grid.VOID:
					gr.put(fx(l[3 + e] + c), y, float(d.z), "floor", str(d.parts[e]))
					y += 1
		_bridge(l[1], l[2], l[3] + 3, l[4] - 1, float(d.z), l[5], PLACES[l[6]])
	_bridge(49, 2, 70, 82, HI, "pipe", PLACES[9])

## Two tiles wide, from island a down to island b.
func _stair(x_: int, a: int, b: int):
	var all := isles()
	var z0: float = all[a].z
	var z1: float = all[b].z
	var x: int = fx(x_, 2)
	var y0 := int(all[a].c.y)
	while gr.at(x, y0) != Grid.VOID or gr.at(x + 1, y0) != Grid.VOID:
		y0 += 1
	var y1 := int(all[b].c.y)
	while gr.at(x, y1 - 1) != Grid.VOID or gr.at(x + 1, y1 - 1) != Grid.VOID:
		y1 -= 1
	var up: String = gr.place(x, y0 - 1) + ("" if gr.at(x, y0 - 1) != Grid.VOID else gr.place(x + 1, y0 - 1))
	var dn: String = gr.place(x, y1) + ("" if gr.at(x, y1) != Grid.VOID else gr.place(x + 1, y1))
	for c in range(2):
		var y := y0 - 1
		while gr.at(x + c, y) == Grid.VOID:
			gr.put(x + c, y, z0, "floor", up)
			y -= 1
		y = y1
		while gr.at(x + c, y) == Grid.VOID:
			gr.put(x + c, y, z1, "floor", dn)
			y += 1
	stair_run(x, y0, y1, z0, z1)
	for k in range(y0, y1):
		gr.room[k * mw + x] = dn
		gr.room[k * mw + x + 1] = dn
	stair_x.append([x, y0, y1])
	lanes.append([Vector2(x + 1, y0 - 3) * T, Vector2(x + 1, y1 + 3) * T])

## The outermost floor on this row.
func _west_end(y: int) -> Vector2:
	var x := 0
	while gr.at(fx(x), y) == Grid.VOID:
		x += 1
	return at(x + 1.6, y + 0.5)

func _floor():
	var n := {"floor": [6, 17], "grate": [2, 40], "walk": [2, 14], "pipe": [2, 24], "ctrl": [2, 12]}
	for q in tiles:
		var nm: String = gr.model(q.x, q.y)
		if not n.has(nm):
			continue
		var z: float = gr.za[q.y * mw + q.x]
		statics.append([pick("vx_rn_" + nm, int(n[nm][0]), q.x, q.y, int(n[nm][1])), (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, z - 1.5, -10000.0 + z * 10.0 + q.y * T])
	for ch in chans:
		for q in ch.tiles:
			statics.append([pick("vx_rn_chan", 3, q.x, q.y, 60), (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, float(ch.z) - 4.0, -10000.0 + float(ch.z) * 10.0 + q.y * T])

## Troughs that carry the melt from the lip of one terrace to the next one down.
func _launders():
	if not second():
		return
	for l in [[2, 1], [1, 0]]:
		var a: Dictionary = chans[l[0]]
		var b: Dictionary = chans[l[1]]
		var y0: int = a.tiles.map(func(q): return q.y).max() + 1
		var y1: int = b.tiles.map(func(q): return q.y).min()
		var xa: int = a.tiles.filter(func(q): return q.y == y0 - 1).map(func(q): return q.x).min()
		var xb: int = b.tiles.filter(func(q): return q.y == y1).map(func(q): return q.x).min()
		for y in range(y0, y1):
			var x := roundi(lerpf(xa, xb, (y - y0 + 1.0) / (y1 - y0 + 1.0)))
			for k in range(3):
				if gr.at(x + k, y) == Grid.VOID:
					trough[Vector2i(x + k, y)] = true
				statics.append([pick("vx_rn_chan", 3, x + k, y, 60), (Vector2(x + k, y) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, float(b.z) - 4.0, -14000.0 + y * T])
			for s in [0, 3]:
				statics.append(["vx_rn_rail_w", Vector2(x + s, y + 0.5) * T, 0.0, RUST_SLOT, float(b.z) - 14.0, -13000.0 + y])

func _in_channel(q: Vector2i) -> bool:
	return chans.any(func(ch): return ch.tiles.has(q))

## Railings, but not along a channel, and none on the pipes.
func _rails():
	for e in gr.edges():
		var q := Vector2i(e[0], e[1])
		var d: int = e[2]
		var nb: Vector2i = q + Grid.DIRS[d]
		if no_edge.has(q) or no_edge.has(nb) or _in_channel(nb):
			continue
		var kind: String = gr.model(q.x, q.y)
		var z: float = e[3]
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		var bare := kind == "pipe"
		if d == Grid.S:
			if kind in ["pipe", "walk"]:
				statics.append(["vx_rn_side_" + kind, c + Vector2(0, T * 0.5 - 2.0), 0.0, RUST_SLOT, z - (30.0 if bare else 21.0), -15000.0 + c.y])
				if q.x % 5 == 2:
					statics.append(["vx_rn_pylon", c + Vector2(0, -T * 0.5), 0.0, RUST_SLOT, z - 24.0 - 117.0, -22000.0 + c.y])
			else:
				statics.append([pick("vx_rn_face_hi" if z > 1.0 else "vx_rn_face", 3, q.x, q.y, 40), c + Vector2(0, T * 0.5 - 3.0), 0.0, RUST_SLOT, z - (123.0 if z > 1.0 else 87.0), -20000.0 + z * 10.0 + c.y])
				if z > HI:
					statics.append([pick("vx_rn_face", 3, q.x, q.y, 40), c + Vector2(0, T * 0.5 - 3.0), 0.0, RUST_SLOT, SEA, -20100.0 + z * 10.0 + c.y])
		if bare:
			continue
		match d:
			Grid.N:
				stand("vx_rn_rail_n", c + Vector2(0, -T * 0.5 + 1.0), z, c.y - T * 0.5 - 2.0)
				covers.append(Rect2(q.x * T, q.y * T - 3.0, T, 5.0))
			Grid.S:
				stand("vx_rn_rail_s", c + Vector2(0, T * 0.5 - 1.0), z, c.y + T * 0.5 + 1.0)
				covers.append(Rect2(q.x * T, (q.y + 1) * T - 2.0, T, 5.0))
			_:
				var s := 1.0 if d == Grid.E else -1.0
				stand("vx_rn_rail_w", c + Vector2(s * (T * 0.5 - 1.0), 0), z, c.y)
				covers.append(Rect2((q.x + (1 if s > 0 else 0)) * T - 2.5, q.y * T, 5.0, T))
	# a channel's melt runs out over the edge
	for ch in chans:
		var low := {}
		for q: Vector2i in ch.tiles:
			low[q.x] = maxi(int(low.get(q.x, 0)), q.y)
		for x in low:
			if not full(x, low[x] + 1):
				for k in range(3):
					statics.append(["vx_rn_stream", Vector2(x + 0.25 + 0.25 * k, low[x] + 1) * T, 0.0, RUST_SLOT, float(ch.z) - 66.0 - 3.0 * k, -19000.0 + k])

var sea_mat: ShaderMaterial

func sea_material() -> ShaderMaterial:
	if sea_mat == null:
		sea_mat = load("res://src/art/liquid.gd").floor_material().duplicate()
		sea_mat.set_shader_parameter("melt", 1.0)
	return sea_mat

## The bowl: melt as far as its lip, and stars past that.
func _sea():
	var mid := Vector2(mw, mh) * 0.5
	var bowl := Vector2(57.0, 43.0) if not second() else Vector2(59.0, 59.0)
	var out := func(q: Vector2) -> float: return ((q - mid) / bowl).length()
	for y in range(-3, 21 if not second() else 29):
		for x in range(-4, 28 if not second() else 29):
			var q := Vector2(x + 0.5, y + 0.5) * 4.0
			if out.call(q) < (1.01 if second() else 1.08):
				statics.append([pick("vx_rn_melt", 3, x + 9, y + 9, 66), q * T, 0.0, RUST_SLOT, SEA, -30000.0 + q.y])
	# its lip, in smaller pieces, each turned the way the bowl goes round
	for ring in range(2):
		var n := (150 if not second() else 178) + ring * 8
		for k in range(n):
			var a := k * TAU / n
			var q := mid + Vector2(cos(a) * (bowl.x + 0.5 + 1.9 * ring), sin(a) * (bowl.y + 0.5 + 1.9 * ring))
			statics.append([pick("vx_rn_rim", 2, k, ring, 24), q * T, atan2(cos(a) * bowl.y, -sin(a) * bowl.x), RUST_SLOT, SEA - 4.0 + 9.0 * ring, -29000.0 + q.y * 4.0 + ring])

## The sides of the islands glow at the foot; no haze hides the melt.
func _haze_mesh() -> Array:
	return [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]

# --------------------------------------------------------- what turns and pulls

## The first free tile on this row, going out from a channel.
func _beside(ch: Dictionary, y: int, dir: int) -> Vector2:
	var xs: Array = ch.tiles.filter(func(q): return q.y == y).map(func(q): return q.x)
	var x: int = (xs.max() if dir > 0 else xs.min()) + dir * 2
	return Vector2(x + 0.5, y + 0.2) * T

func _wheels():
	for i in range(chans.size()):
		var ch: Dictionary = chans[i]
		var ys: Array = ch.tiles.map(func(q): return q.y)
		var y := roundi(lerpf(ys.min(), ys.max(), float(spots().valves[i])))
		for dir in [-1, 1]:
			var p := _beside(ch, y, dir)
			covers.append(Rect2(p - Vector2(18, 6), Vector2(36, 14)))
			use("valve", p + Vector2(0, 20), 1.8, "Cool the channel", "Turning the valve", {"i": i, "at": p})
			lanes.append([p + Vector2(0, 24), p + Vector2(dir * T * 4.5, 24)])
			lanes.append([p + Vector2(dir * T * 1.5, 24), p + Vector2(dir * T * 1.5, 24 + T * 3.0 * (1.0 if y < ch.y else -1.0))])
	for k in range(2):
		var p: Vector2 = at(spots().wheels[k].x, spots().wheels[k].y)
		steams.append({"p": p, "vents": [], "t": 0.0, "cd": 0.0, "tick": 0.0, "z": spots().vent_z[k]})
		covers.append(Rect2(p - Vector2(16, 6), Vector2(32, 14)))
		props.append(["vx_rn_steam", p, 0.0, RUST_SLOT, 0.0, p.y])
		use("steam", p + Vector2(0, 20), 1.4, "Send the steam over", "Turning the wheel", {"i": k})
		for v in spots().vents[k]:
			var q := at(v.x, v.y)
			steams[k].vents.append(q)
			statics.append(["vx_rn_vent", q, 0.0, RUST_SLOT, float(steams[k].z) + 0.4, -8000.0])

func _pot_stand():
	pot.p = sp("pot")
	pot.t = 7.0 + absi(int(mission.seed)) % 6
	statics.append(["vx_rn_dais", pot.p, 0.0, RUST_SLOT, 0.0, -7500.0])
	for r in [Rect2(-92, -36, 184, 72), Rect2(-70, -66, 140, 132), Rect2(-38, -86, 76, 172)]:
		var q := Rect2(pot.p + r.position, r.size)
		covers.append(q)
		bars.append(q)
	solids.append(Rect2(pot.p - Vector2(38, 34), Vector2(76, 62)))

func _control():
	var c := sp("desk")
	props.append(["vx_rn_wall", c + Vector2(0, -26), 0.0, RUST_SLOT, 0.0, c.y - 26.0])
	solids.append(Rect2(c + Vector2(-46, -32), Vector2(92, 12)))
	props.append(["vx_rn_console", c, 0.0, RUST_SLOT, 0.0, c.y + 2.0])
	covers.append(Rect2(c + Vector2(-46, -10), Vector2(92, 20)))
	lanes.append([c + Vector2(-50, 26), c + Vector2(50, 26)])
	var l := [["steam", "Open all the steam", "Throwing the lever"], ["cool", "Cool every channel", "Throwing the lever"], ["pot", "Tip the crucible", "Throwing the lever"]]
	for k in range(3):
		use("lever", c + Vector2((k - 1) * 21.0, 22), 1.2, l[k][1], l[k][2], {"what": l[k][0]})

func _machines():
	for o in spots().pumps:
		var v := at(o.x, o.y)
		pumps.append({"p": v, "gone": false, "fuse": -1.0})
		solids.append(Rect2(v - Vector2(44, 16), Vector2(88, 32)))
		lanes.append([v + Vector2(-20, 34), v + Vector2(20, 34)])

func _tanks():
	for l in [[4, 4], [5, 3], [6, 3], [1, 2], [2, 2], [3, 1]]:
		for p in scatter("vx_rn_tank", l[0], l[1], Vector2(28, 24)):
			props.pop_back()
			tanks.append({"p": p, "r": Rect2(p - Vector2(14, 12), Vector2(28, 24)), "fuse": -1.0, "gone": false})
	for q in tanks:
		bars.append(q.r)

## Nothing stands on the grating beside a channel: whoever jumps off the skin
## in time can always walk along it to the valve.
func free_at(p: Vector2, sz: Vector2, place: String, gap := 15.0) -> bool:
	var r := Rect2(p - sz * 0.5, sz).grow(18.0)
	for y in range(floori(r.position.y / T), floori(r.end.y / T) + 1):
		for x in range(floori(r.position.x / T), floori(r.end.x / T) + 1):
			if gr.at(x, y) != Grid.VOID and gr.model(x, y) == "grate":
				return false
	return super(p, sz, place, gap)

func _dress():
	var arm := hatch + Vector2(44 if flip else -44, 10)
	props.append(["vx_rn_arm", arm, PI if flip else 0.0, RUST_SLOT, 0.0, arm.y - 30.0])
	for v in spots().fuel:
		put("vx_rn_fuel", 0, at(v.x, v.y), Vector2(70, 52), true, 5.0)
	for v in spots().silos:
		put("vx_rn_silo", v[0], at(v[1].x, v[1].y), Vector2(60, 46), true, 5.0)
	for l in [[1, "rack", 1], [2, "rack", 2], [4, "rack", 1], [6, "rack", 3], [5, "rack", 1]]:
		scatter("vx_rn_" + str(l[1]), l[0], l[2], Vector2(100, 14), true)
	for l in [[0, "hopper", 2], [0, "ingots", 1], [1, "hopper", 1], [2, "hopper", 2], [2, "ingots", 1], [3, "ingots", 1], [4, "ingots", 2], [5, "hopper", 1], [6, "hopper", 3], [6, "ingots", 4], [7, "ingots", 1]]:
		scatter("vx_rn_" + str(l[1]), l[0], l[2], Vector2(58, 26) if l[1] == "hopper" else Vector2(52, 28))
	for i in [1, 3, 5, 7]:
		chest(i)
	for l in [[0, 3], [1, 2], [2, 3], [3, 2], [4, 3], [5, 2], [6, 5], [7, 2]]:
		for p in scatter("vx_rn_lamp", l[0], l[1], Vector2(9, 8)):
			lamps.append(p + Vector2(0, 6))
	for x in (range(34, 52, 6) if second() else range(40, 54, 6)):
		lamps.append(at(x, 64.5 if second() else 47.5))

# ------------------------------------------------------------ people and jobs

func _job():
	var s := sv()
	if s == "meltdown":
		clock = CLOCK - 12.0 * (tier_n() - 1)
		for u in uses:
			u.mark = str(u.k) == "valve"
		var c: Vector2 = uses.filter(func(u): return u.k == "lever")[1].p
		use("dump", c + Vector2(44 if not flip else -44, 2), 3.0, "Dump the heat", "Dumping the heat", {"shut": true})
	elif s == "sabotage":
		for i in range(3):
			use("pump", pumps[i].p + Vector2(0, 30), 2.8, "Set a charge", "Setting a charge", {"i": i, "mark": true})
		var c: Vector2 = uses.filter(func(u): return u.k == "lever")[1].p
		use("desk", c + Vector2(44 if not flip else -44, 2), 2.8, "Set a charge", "Setting a charge", {"mark": true, "i": 3})
	elif s == "engineers":
		var k := 0
		for i in [3, 5, 5, 7]:
			for tries in range(80):
				var p := _in_place(i)
				if not blocked(p, 9.0) and not blocked(p + Vector2(0, 12), 9.0) and uses.all(func(u): return (u.p as Vector2).distance_to(p) > 46.0) and pumps.all(func(q): return (q.p as Vector2).distance_to(p) > 60.0):
					var who := Folk3.make("engineer", hash([int(mission.seed), "eng", k]))
					use("free", p + Vector2(0, 12), 1.2, "Get them up", "Helping them up", {"who": who, "at": p, "mark": true, "name": str(HOSTAGE_NAMES[k])})
					k += 1
					break

func _people():
	var l_n: Array = NIGHT_SHIFT if sv() == "sabotage" else (PACKS if str(mission.foe) == "machine" else ROUNDS)
	for i in range(l_n.size()):
		var n := int(l_n[i]) + (int(td().extra) if i in [2, 6] and str(mission.foe) != "machine" else 0)
		post(n, i, "mix", 260.0)
	if sv() == "raiders":
		var l := post(1, 6, "", 260.0)
		if not l.is_empty():
			var nm := str(mission.get("boss", ""))
			lead(l[0], nm if nm != "" else str(LEADERS[absi(int(mission.seed)) % LEADERS.size()]))
	crew0 = enemies.size()

func call_k() -> float:
	return 1.6

func squad_line() -> String:
	return "More of them are coming down from the ore stage"

func raise_alarm():
	if alarm:
		return
	_rouse()
	g.combat.alert("The sirens are going, from one end to the other", Color("#ff6b4a"), true, "Alarm")
	relight()

# --------------------------------------------------------------- channels

## Put a skin on channel i for this long.
func cool(i: int, secs: float):
	var ch: Dictionary = chans[i]
	var was: float = ch.cool
	ch.cool = maxf(was, secs)
	if was > 0.0:
		return
	for q: Vector2i in ch.tiles:
		gr.put(q.x, q.y, float(ch.z), "crust", str(ch.name))
		tiles[q] = 1
	patch((ch.r as Rect2).grow(14.0))
	_new_paths()

## The nearest grating beside a channel with a way to one of its valves.
func bank(ch: Dictionary, p: Vector2) -> Vector2:
	var l: Array = []
	for q: Vector2i in ch.tiles:
		for d in [Vector2i(1, 0), Vector2i(-1, 0)]:
			var n: Vector2i = q + d
			if gr.at(n.x, n.y) != Grid.VOID and gr.model(n.x, n.y) == "grate":
				l.append((Vector2(n) + Vector2(0.5, 0.5)) * T)
	l.sort_custom(func(a, b): return (a as Vector2).distance_to(p) < (b as Vector2).distance_to(p))
	var i := chans.find(ch)
	for c in l:
		if not blocked(c, 7.0) and uses.any(func(u): return str(u.k) == "valve" and int(u.i) == i and _way(c, u.p)):
			return c
	return clear_spot(p)

func _way(a: Vector2, b: Vector2) -> bool:
	var ta := open_tile(a)
	var tb := open_tile(b)
	return ta.x >= 0 and tb.x >= 0 and nav_centre(ta).distance_to(a) < 20.0 and not walk_astar.get_id_path(ta, tb).is_empty()

func _melt(ch: Dictionary):
	ch.cool = 0.0
	for q: Vector2i in ch.tiles:
		gr.kind[q.y * mw + q.x] = Grid.VOID
		tiles.erase(q)
	patch((ch.r as Rect2).grow(14.0))
	for b in [player] + hostages + allies:
		if _on(ch, b.p):
			b.p = bank(ch, b.p)
			if is_same(b, player):
				hurt_player(BURN, b.p + Vector2(0, 1), true)
				g.notify("The skin gives way under you", Color("#ff6b4a"))
	for e in enemies:
		if not e.dead and _on(ch, e.p) and not flies(e):
			hurt_enemy(e, float(foe.hp) * 0.7, e.p + Vector2(0, 1), true, false)
			e.p = bank(ch, e.p)
	for d in drops:
		if _on(ch, d.p):
			d.p = bank(ch, d.p)
	_new_paths()

func _on(ch: Dictionary, p: Vector2) -> bool:
	return ch.tiles.has(Vector2i(floori(p.x / T), floori(p.y / T)))

func _step_channels(dt: float):
	for ch in chans:
		if float(ch.cool) <= 0.0 or ch.set:
			continue
		var was: float = ch.cool
		ch.cool = was - dt
		if was > GLOW_T and float(ch.cool) <= GLOW_T and _on(ch, player.p):
			g.notify("It's going soft: get off", Color("#ffb347"))
		if float(ch.cool) <= 0.0:
			_melt(ch)

# ------------------------------------------------------------------ steam

func blow(k: int, secs := STEAM_T):
	steams[k].t = secs
	steams[k].cd = secs + STEAM_CD
	g.audio.play("clamp", Vector2.ZERO)
	g.audio.play("launch", Vector2.ZERO, -8.0)

func _step_steam(dt: float):
	for s in steams:
		s.cd = maxf(0.0, float(s.cd) - dt)
		if float(s.t) <= 0.0:
			continue
		s.t = float(s.t) - dt
		s.tick = float(s.tick) - dt
		if float(s.tick) > 0.0:
			continue
		s.tick = 0.25
		for e in enemies:
			if not e.dead and s.vents.any(func(q): return (q as Vector2).distance_to(e.p) < STEAM_R):
				e.stagger = maxf(float(e.get("stagger", 0.0)), 0.4)
				hurt_enemy(e, STEAM_DMG * 0.25 * (0.4 if str(e.get("bot", "")) != "" else 1.0) * (1.0 + 0.3 * tier_n()), e.p + Vector2(0, 1), true, false)
		if s.vents.any(func(q): return (q as Vector2).distance_to(player.p) < STEAM_R * 0.85):
			hurt_player(STEAM_DMG * 0.25, player.p + Vector2(0, 1), true)

func smoked(a: Vector2, b: Vector2) -> bool:
	for s in steams:
		if float(s.t) > 0.0:
			for q in s.vents:
				if (Geometry2D.get_closest_point_to_segment(q, a, b) as Vector2).distance_to(q) < STEAM_R * 0.8:
					return true
	return super(a, b)

# -------------------------------------------------------------- red tanks

func light_tank(q: Dictionary, secs: float):
	if not q.gone and float(q.fuse) < 0.0:
		q.fuse = secs

func _step_tanks(dt: float):
	for q in tanks:
		if q.gone or float(q.fuse) < 0.0:
			continue
		q.fuse = float(q.fuse) - dt
		if float(q.fuse) <= 0.0:
			q.gone = true
			unblock(q.r)
			_boom(q.p, TANK_R, TANK_DMG)

func _boom(p: Vector2, r: float, dmg: float):
	explode(p, true, r, dmg)

func explode(p: Vector2, by_player: bool, r: float = NADE.r, dmg: float = NADE.dmg, gun := ""):
	super(p, by_player, r, dmg, gun)
	for q in tanks:
		if (q.p as Vector2).distance_to(p) < r + 10.0:
			light_tank(q, 0.22 + 0.1 * rng.randf())

## Your rounds set them off; theirs don't, or no fight here would be fair.
func step_bullets(dt: float):
	for b in bullets:
		if not b.player or b.get("nade", false):
			continue
		var to: Vector2 = b.p + b.v * dt
		for q in tanks:
			if not q.gone and float(q.fuse) < 0.0 and (Geometry2D.get_closest_point_to_segment(q.p, b.p, to) as Vector2).distance_to(q.p) < 11.0:
				light_tank(q, 0.3)
				g.audio.play("clamp", Vector2.ZERO, -4.0)
				sparks.append({"p": q.p, "t": 0.3, "col": Color(1.0, 0.7, 0.3)})
				b.life = -1.0
	super(dt)

# --------------------------------------------------------------- crucible

func _step_pot(dt: float):
	pot.t = float(pot.t) - dt
	var d: float = (player.p as Vector2).distance_to(pot.p)
	match str(pot.st):
		"idle":
			if float(pot.t) <= 0.0 and not pot.hand and not pot.get("off", false):
				if d < POT_NEAR and place_now() == PLACES[6]:
					_aim_pot(((player.p as Vector2) - (pot.p as Vector2)).angle())
				else:
					pot.t = 2.0
		"warn":
			pot.a = lerp_angle(float(pot.a), float(pot.to), 1.0 - exp(-4.0 * dt))
			pot.u = move_toward(float(pot.u), 1.0, dt / WARN)
			if float(pot.t) <= 0.0:
				pot.a = pot.to
				pot.st = "pour"
				pot.t = POUR
				g.audio.play("explode", Vector2.ZERO, -14.0)
		"pour":
			pot.tick = float(pot.tick) - dt
			if float(pot.tick) <= 0.0:
				pot.tick = 0.2
				if in_pour(player.p):
					hurt_player(POT_DMG * 0.2, pot.p, true)
				for e in enemies:
					if not e.dead and in_pour(e.p):
						e.stagger = 0.5
						hurt_enemy(e, float(foe.hp) * 0.16 + 6.0, pot.p, true, false)
				for q in tanks:
					if in_pour(q.p):
						light_tank(q, 0.4)
			if float(pot.t) <= 0.0:
				pot.st = "back"
				pot.t = 2.2
		"back":
			pot.u = move_toward(float(pot.u), 0.0, dt / 2.0)
			if float(pot.t) <= 0.0:
				pot.st = "idle"
				pot.t = CYCLE - WARN - POUR - 2.2
				if pot.hand:
					pot.off = true

func _aim_pot(a: float):
	pot.to = a
	pot.st = "warn"
	pot.t = WARN
	g.audio.play("alert", Vector2.ZERO, -8.0)

func in_pour(p: Vector2) -> bool:
	var d := p - (pot.p as Vector2)
	return d.length() > POT_R * 0.7 and d.length() < REACH and absf(angle_difference(d.angle(), float(pot.a))) < HALF

## Where it would catch the most of them.
func _best_pour() -> float:
	var best := float(pot.a)
	var most := 0
	for k in range(24):
		var a := k * TAU / 24.0
		var n := enemies.filter(func(e): return not e.dead and (e.p as Vector2).distance_to(pot.p) < REACH and absf(angle_difference(((e.p as Vector2) - (pot.p as Vector2)).angle(), a)) < HALF).size()
		if n > most:
			most = n
			best = a
	return best

# ------------------------------------------------------------------- uses

func can_use(u: Dictionary) -> bool:
	match str(u.k):
		"valve":
			var ch: Dictionary = chans[int(u.i)]
			return not ch.set and float(ch.cool) < 8.0
		"steam":
			return float(steams[int(u.i)].cd) <= 0.0
	return super(u)

func used(u: Dictionary):
	match str(u.k):
		"valve":
			g.audio.play("clamp", Vector2.ZERO)
			cool(int(u.i), COOL)
			if sv() == "meltdown" and not chans[int(u.i)].done and not objective.done:
				chans[int(u.i)].done = true
				for w in uses:
					if str(w.k) == "valve" and int(w.i) == int(u.i):
						w.mark = false
				var n := chans.filter(func(ch): return ch.done).size()
				if n < 4:
					g.notify("Valve %d of 4" % n, Color("#8fe07a"))
				else:
					for w in uses:
						if str(w.k) == "dump":
							w.shut = false
							w.mark = true
					g.notify("All four are open. Now dump the heat, in the control room", Color("#8fe07a"))
		"steam":
			blow(int(u.i))
		"lever":
			u.shut = true
			shake = maxf(shake, 0.4)
			g.audio.play("clamp", Vector2.ZERO)
			match str(u.what):
				"steam":
					for k in range(steams.size()):
						blow(k, STEAM_T * 2.0)
					g.notify("Every vent opens at once", Color("#8fe07a"))
				"cool":
					for i in range(chans.size()):
						cool(i, COOL * 2.5)
					g.notify("Every channel skins over, for a minute", Color("#8fe07a"))
				"pot":
					pot.hand = true
					_aim_pot(_best_pour())
					g.notify("The crucible tips one last time, where they are thickest", Color("#8fe07a"))
		"dump":
			u.shut = true
			clock = -1.0
			for i in range(chans.size()):
				cool(i, 9999.0)
				chans[i].set = true
			pot.off = true
			relight()
			win("The melt is setting. Walk back to the landing arm")
		"pump", "desk":
			u.shut = true
			g.ground.crime(mission)
			u.set = true
			if str(u.k) == "pump":
				pumps[int(u.i)].fuse = 6.0
			else:
				pumps.append({"p": u.p + Vector2(0, -26), "gone": false, "fuse": 6.0, "desk": true})
			g.notify("Six seconds. Stand clear", Color("#ffb347"))
		"free":
			u.shut = true
			hostages.append({"p": u.at, "following": true, "face": 0.0, "walk": 0.0, "v": Vector2.ZERO, "moving": false, "name": str(u.name), "folk": u.who})
			g.audio.play("contract", Vector2.ZERO, -6.0)
			g.notify("%s is up and following you" % str(u.name), Color("#8fe07a"))

func _step_pumps(dt: float):
	for q in pumps:
		if q.gone or float(q.fuse) < 0.0:
			continue
		q.fuse = float(q.fuse) - dt
		if float(q.fuse) <= 0.0:
			q.gone = true
			_boom(q.p, 110.0, 120.0)
			if not alarm:
				raise_alarm()
			if pumps.size() == 4 and pumps.all(func(x): return x.gone) and clock < 0.0:
				clock = ESCAPE_T
				for i in range(chans.size()):
					cool(i, 9999.0)
					chans[i].set = true
				pot.off = true
				g.combat.alert("Everything is setting solid. Back to the landing arm in %d seconds" % int(ESCAPE_T), Color("#ffb347"), true, "Get out")

# -------------------------------------------------------------- the frame

func step_site(dt: float):
	_step_channels(dt)
	_step_steam(dt)
	_step_tanks(dt)
	_step_pumps(dt)
	_step_pot(dt)

func half_n() -> int:
	return ceili(crew0 * 0.5)

func down_n() -> int:
	return enemies.filter(func(e): return e.dead or e.get("surrendered", false)).size()

func _step_job(dt: float):
	if objective.done or objective.get("failed", false):
		return
	if clock > 0.0:
		var was := clock
		clock -= dt
		for n in [120.0, 60.0, 30.0]:
			if was > n and clock <= n:
				g.notify("%d seconds left" % int(n), Color("#ff6b4a"))
		if clock <= 0.0:
			clock = 0.0
			shake = 1.0
			for q in tanks:
				light_tank(q, rng.randf_range(0.2, 2.5))
			fail_objective("The melt got away. " if sv() == "meltdown" else "The landing arm has seized. ")
			return
	match sv():
		"raiders":
			if not boss.is_empty() and boss.dead and down_n() >= half_n():
				for e in enemies:
					if not e.dead and not e.get("surrendered", false):
						surrender(e, false)
				win("%s is down, and the rest have had enough" % str(boss.name))
		"engineers":
			if hostages.size() == 4 and hostages.all(func(h): return (h.p as Vector2).distance_to(hatch) < 130.0):
				win("All four are at the landing arm. Take them home")
		"sabotage":
			if clock > 0.0 and (player.p as Vector2).distance_to(hatch) < 70.0:
				clock = -1.0
				win("The works are cold. Off you go before anybody counts heads")

func clock_text() -> String:
	return "" if clock < 0.0 else "%d:%02d" % [int(clock) / 60, int(clock) % 60]

func objective_text() -> String:
	if objective.get("failed", false):
		return "Failed. Leave along the landing arm"
	if objective.done:
		return "Done: leave along the landing arm, %d m" % metres(hatch)
	match sv():
		"meltdown":
			var left_n := chans.filter(func(ch): return not ch.done)
			if left_n.is_empty():
				return "%s  Dump the heat in the control room, %d m" % [clock_text(), metres(uses.filter(func(u): return u.k == "dump")[0].p)]
			var u: Dictionary = _next_valve()
			return "%s  Open the cooling valves: %d of 4. The nearest is %d m away" % [clock_text(), 4 - left_n.size(), metres(u.p)]
		"raiders":
			var a := "" if boss.is_empty() or boss.dead else "Put %s down by the crucible" % str(boss.name)
			var b := "" if down_n() >= half_n() else "%s their crew: %d of %d" % ["break" if a != "" else "Break", down_n(), half_n()]
			return a + (", and " if a != "" and b != "" else "") + b
		"engineers":
			if hostages.size() == 4:
				return "Walk all four back to the landing arm, %d m" % metres(hatch)
			var l: Array = uses.filter(func(u): return u.k == "free" and not u.shut)
			l.sort_custom(func(a, b): return (a.p as Vector2).distance_to(player.p) < (b.p as Vector2).distance_to(player.p))
			return "Find the engineers: %d of 4. The nearest is at %s, %d m" % [hostages.size(), str(gr.place(floori(l[0].at.x / T), floori(l[0].at.y / T))).to_lower(), metres(l[0].p)]
		"sabotage":
			if clock > 0.0:
				return "%s  Get back to the landing arm, %d m" % [clock_text(), metres(hatch)]
			var l: Array = uses.filter(func(u): return u.k in ["pump", "desk"] and not u.shut)
			if l.is_empty():
				return "Stand clear"
			l.sort_custom(func(a, b): return (a.p as Vector2).distance_to(player.p) < (b.p as Vector2).distance_to(player.p))
			return "Set charges on the pumps and the control room: %d of 4. Next: %s, %d m" % [4 - l.size(), str(gr.place(floori(l[0].p.x / T), floori(l[0].p.y / T))).to_lower(), metres(l[0].p)]
	return ""

func bot_opens() -> Array:
	return ["valve"]

func opens_to(u: Dictionary, p: Vector2) -> bool:
	return str(chans[int(u.i)].name) == gr.place(floori(p.x / T), floori(p.y / T))

func bot_wants() -> Array:
	match sv():
		"meltdown":
			return _todo(["dump"]) + _todo(["valve"], func(u): return not chans[int(u.i)].done)
		"raiders":
			var l: Array = [] if boss.is_empty() or boss.dead else [[boss.p, {}]]
			var foes := enemies.filter(func(e): return not e.dead and not e.get("surrendered", false))
			foes.sort_custom(func(a, b): return (a.p as Vector2).distance_to(player.p) < (b.p as Vector2).distance_to(player.p))
			return l + foes.map(func(e): return [e.p, {}])
		"engineers":
			var l := _todo(["free"])
			return l if not l.is_empty() else [[hatch, {}]]
		"sabotage":
			return _todo(["pump", "desk"]) if clock < 0.0 else [[hatch, {}]]
	return []

func _next_valve() -> Dictionary:
	var best := {}
	for u in uses:
		if str(u.k) == "valve" and not chans[int(u.i)].done and (best.is_empty() or (u.p as Vector2).distance_to(player.p) < (best.p as Vector2).distance_to(player.p)):
			best = u
	return best

func mood_line() -> String:
	return super() + ("" if clock < 0.0 else "  ·  " + clock_text())

## For stills (tools/deep_shot.gd).
func stage(what: String):
	match what:
		"cool":
			cool(3, COOL)
			stage_p = (chans[3].r as Rect2).get_center() + Vector2(30, 20)
		"steam":
			blow(1, 60.0)
			stage_p = at(46.0, 78.0) if second() else at(50.0, 47.5)
		"tank":
			stage_p = tanks[0].p + Vector2(30, 150)
			light_tank(tanks[0], 0.35)
		"tip":
			_aim_pot(0.5)
			pot.a = 0.5
			pot.u = 1.0
			pot.t = 0.1
			stage_p = (pot.p as Vector2) + Vector2(30, 150)

# ------------------------------------------------------------------ light

func light_mood() -> String:
	return "melt"

func lamp_light(i: int, _p: Vector2) -> Array:
	if alarm and i % 3 == 0:
		return [InteriorLight.RED, 0.8, 3.4]
	return [Color(1.0, 0.86, 0.62), 0.75, 3.8] if i % 5 != 2 else [Color(0.7, 0.9, 1.0), 0.6, 3.4]

func paint_light(lm):
	for ch in chans:
		var k := 0.25 if ch.set else 0.9
		for i in range(0, ch.tiles.size(), 5):
			lm.pool((Vector2(ch.tiles[i]) + Vector2(0.5, 0.5)) * T, T * 3.6, Color(1.0, 0.42, 0.12), k * 0.6)
	lm.pool(pot.p, T * 9.0, Color(1.0, 0.5, 0.16), 1.0)
	lm.pool(sp("desk") + Vector2(0, 20), T * 4.6, Color(0.45, 0.85, 1.0), 0.8)
	lm.pool(hatch, T * 3.6, Color(0.5, 0.95, 1.0), 0.8)

# ------------------------------------------------------------------- draw

func draw_room(v):
	super(v)
	var z0 := Color(0, 0, 0, 1)
	for ch in chans:
		if float(ch.cool) <= 0.0 or not view_rect.grow(120.0).intersects(ch.r):
			continue
		var hot: float = 0.0 if ch.set else clampf(1.0 - float(ch.cool) / GLOW_T, 0.0, 1.0)
		for q: Vector2i in ch.tiles:
			var p := (Vector2(q) + Vector2(0.5, 0.5)) * T
			if not visible_at(p, 40.0) or hot > 0.0 and fmod(t * 6.0 + q.x * 1.7 + q.y * 2.3, 3.0) < hot * 1.6:
				continue
			v.put(pick("vx_rn_crust", 3, q.x, q.y, 66), p, 0.0, 1.0, z0, float(ch.z) - 3.5, -7900.0 + q.y)
		if hot > 0.0:
			v.add_light(ch.r.get_center(), float(ch.z) + 20.0, 170.0, Color(1.0, 0.4, 0.1), hot)
	for u in uses:
		if not visible_at(u.p, 60.0):
			continue
		if str(u.k) == "valve":
			var ch: Dictionary = chans[int(u.i)]
			v.put("vx_rn_valve_on" if float(ch.cool) > 0.0 else "vx_rn_valve", u.at, 0.0, 1.0, z0, float(ch.z), u.at.y + 2.0)
		elif str(u.k) == "free" and not u.shut:
			v.begin_group()
			Folk3.draw(v, u.who, u.at, ((player.p as Vector2) - (u.at as Vector2)).angle(), ground_lift(u.at), float(u.at.y) + 0.1, 0.0, false, "", "sit")
			v.end_group()
	for i in range(pumps.size()):
		var q: Dictionary = pumps[i]
		if visible_at(q.p, 90.0):
			if not q.get("desk", false):
				v.put("vx_rn_pump_x" if q.gone else "vx_rn_pump", q.p, 0.0, 1.0, z0, ground_lift(q.p), q.p.y + 15.0)
			if float(q.fuse) > 0.0:
				v.put("vx_act_charge", q.p + Vector2(0, 20), 0.0, 1.0, z0, ground_lift(q.p) + 8.0, q.p.y + 22.0)
				v.add_light(q.p + Vector2(0, 20), ground_lift(q.p) + 20.0, 60.0, Color(1.0, 0.2, 0.1), 1.6 if fmod(t, 0.5) < 0.25 else 0.2)
			if q.gone:
				v.add_light(q.p, ground_lift(q.p) + 20.0, 90.0, Color(1.0, 0.5, 0.15), 0.8 + 0.2 * sin(t * 9.0))
	for q in tanks:
		if visible_at(q.p, 60.0):
			v.put("vx_rn_tank_burst" if q.gone else "vx_rn_tank", q.p, 0.0, 1.0, z0, ground_lift(q.p), q.p.y + 8.0)
			if float(q.fuse) > 0.0:
				v.add_light(q.p, ground_lift(q.p) + 40.0, 90.0, Color(1.0, 0.6, 0.2), 2.4)
	_draw_steam(v)
	_draw_pot(v)

## Columns of it, going up and leaning over.
func _draw_steam(v):
	for s in steams:
		if float(s.t) <= 0.0:
			continue
		var on := clampf(float(s.t) / 1.2, 0.0, 1.0)
		for n in range(s.vents.size()):
			var q: Vector2 = s.vents[n]
			if not visible_at(q, 90.0):
				continue
			for i in range(8):
				var u := fposmod(t * 0.9 + i / 8.0 + n * 0.31, 1.0)
				var a := i * 2.4 + n
				var p := q + Vector2.from_angle(a) * (6.0 + 22.0 * u)
				v.put("vx_rn_puff" + ["", "_v2", "_v3"][clampi(int(u * 3.0), 0, 2)], p, a + t, (0.8 + 1.2 * u) * on, Color(0, 0, 0, 1), float(s.z) + 6.0 + 62.0 * u, q.y + 12.0 + i)
			v.add_light(q, float(s.z) + 30.0, 80.0, Color(0.9, 0.95, 1.0), 0.8 * on)

func _draw_pot(v):
	var p: Vector2 = pot.p
	if not visible_at(p, REACH + 60.0):
		return
	var z0 := Color(0, 0, 0, 1)
	var u := float(pot.u)
	var st := str(pot.st)
	var k := 0 if u < 0.2 else (1 if u < 0.75 else 2)
	if st == "pour":
		k = 3 if float(pot.t) < POUR - 0.3 else 2
	for i in range(3):
		var nm := "vx_rn_crucible_%d%s" % [k, "abc"[i]]
		if v.has_sprite(nm):             # the tipped pot has no top slab
			v.put(nm, p, float(pot.a), 1.0, z0, 9.0 + 48.0 * i, p.y + 30.0 + i)
	v.add_light(p, 120.0, 260.0, Color(1.0, 0.55, 0.2), 1.0 + 0.1 * sin(t * 5.0))
	if st != "pour" and st != "back":
		return
	var out := Vector2.from_angle(float(pot.a))
	var grow_k := clampf((POUR - float(pot.t)) * 1.6, 0.0, 1.0) if st == "pour" else 1.0
	var fade := 1.0 if st == "pour" else clampf(float(pot.t) / 2.2, 0.0, 1.0)
	if st == "pour":
		for i in range(2):
			v.put("vx_rn_stream", p + out * (58.0 + 8.0 * i), t * 3.0, 1.25, z0, 2.0 + 16.0 * (1 - i), p.y + out.y * 60.0 + 34.0)
	for row in range(5):
		var d := POT_R * 0.78 + row * 31.0
		if d > lerpf(POT_R * 0.7, REACH, grow_k):
			break
		var n := 1 + int(row * 0.7) + (1 if row > 1 else 0)
		for i in range(n):
			var a := float(pot.a) + (0.0 if n == 1 else lerpf(-HALF, HALF, (i + 0.5) / n) * 0.92)
			var q := p + Vector2.from_angle(a) * d
			if floor_at(q):
				v.put("vx_rn_spill" + ["", "_v2", "_v3"][(row + i) % 3], q, row * 1.3 + i * 2.1, (0.95 + 0.1 * sin(t * 6.0 + row + i)) * fade, z0, 0.8 + 0.2 * i, -7000.0 + row)
				if (row + i) % 2 == 0:
					v.add_light(q, 14.0, 90.0, Color(1.0, 0.5, 0.15), 1.4 * fade)

func draw_fx():
	if str(pot.st) == "warn" and visible_at(pot.p, REACH):
		var pts := PackedVector2Array([])
		for k in range(13):
			pts.append(up_at((pot.p as Vector2) + Vector2.from_angle(float(pot.to) - HALF + k * HALF / 6.0) * REACH, 0.0))
		for k in range(12, -1, -1):
			pts.append(up_at((pot.p as Vector2) + Vector2.from_angle(float(pot.to) - HALF + k * HALF / 6.0) * POT_R, 0.0))
		var on := 0.5 + 0.5 * sin(t * 14.0)
		fx_node.draw_colored_polygon(pts, Color(1.0, 0.36, 0.1, 0.1 + 0.12 * on))
		pts.append(pts[0])
		fx_node.draw_polyline(pts, Color(1.0, 0.5, 0.2, 0.5 + 0.4 * on), 1.4)
	super()
