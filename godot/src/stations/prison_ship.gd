extends "res://src/stations/deep_site.gd"
## A prison ship on foot (mission overhaul stage 6, Dec 2026; contract type
## "hulk", scene mode "hulk"). You cut your way in through the engine room and
## work forward along the spine: three gates, six curved cell wings, the watch
## post, and the warden's bridge at the far end. `sv` says what for:
##
##   breakout  get one prisoner out (illegal; the crew are guards)
##   bounty    somebody the guards are paid to hide is in one of these cells
##   riot      prisoners hold the ship: put their leader down and shut or
##             clear every wing
##   trapped   the same, with three of the crew locked in cells
##   operate   Doc Hexley's (onfoot/crew_tales_own.gd): find the patient's cell,
##             and hold its door while the doctor works. The guards come in
##             squads, and one within DOOR_R of the door stops the work. Then
##             walk the patient out
##
## What is only here:
##
##   the cells    any cell can be cut open, loudly, or opened quietly with the
##                key from the watch post; the bridge opens every one at once.
##                Most prisoners go for the guards. DANGER of them go for
##                whoever is nearest, you too
##   the gates    drop when the alarm goes (or a riot starts) and have to be
##                wound up by hand. The pipe run and the guard walk go round
##                them, so no way is ever shut for good
##   the watch    a light runs up and down the spine and another through the
##                wings, until the post's power is cut
##   the bridge   three levers, once each: locks, lights, air
##
## Who is on duty, off duty and let out to work: hulk_life.gd.
##
## Two maps (`m.map`): the spine with its six wings, and the wheel. In the wheel
## the cells stand in a ring round an open well, four wings of six, with the
## watch post on an island in the middle of it. Two bridges lead over the well
## from the halls fore and aft, two catwalks from the landings between the wings.
## The gates are on the bridges and before the warden's; every wing has a
## shutter at both ends. Nothing hides you from the watch post there.
##
## The plan is the hull you see from space (vx_ph_ship, vx_ph_wheel), mirrored for half of
## the seeds; who is in which cell, the furniture and the rounds change.
## Models: art/voxel/pipeline/prison_ship.py (vx_ph_*).

const CrewLook := preload("res://src/onfoot/crew_look.gd")

const WING_X := [32, 49, 66]     # where each pair of wings leaves it
const STEPS := [19, 15, 12, 10]  # how a wing curves away: the top row of each step
const GATE_X := [29, 46, 63]
const DOOR_W := 44.0             # an open cell's doorway (world units)
const DANGER := 0.3
const POOL_R := 58.0
const POOL_T := 0.85             # s in the light before they are sure
const EYE_V := 66.0
const WALL_HI := 34.5
const WALL_LO := 10.0
const DOOR_R := 92.0             # a guard this near the patient, and the doctor has to stop
const OPERATE_T := 80.0
const OP_GAP := 16.0
const OP_SQUADS := 4
const NAMES := ["Oren Vask", "Tilly Marsh", "Decker Roan", "Imre Fold", "Sana Quill", "Bo Lachlan", "Yusuf Kerr", "Nadia Prow"]
const GUARDS := ["Officer Hale", "Officer Brandt", "Officer Osei"]
const LEADERS := ["Red Maro", "The Deacon", "Long Hanna", "Cutter Bly"]
const WARDENS := ["Warden Strake", "Warden Coyle", "Warden Amsel"]
## guards at each place: engine, spine x3, wings A to C north then south, post, bridge
const ROUNDS := {"guard": [1, 1, 1, 1, 0, 1, 1, 0, 1, 1, 2, 1], "riot": [0, 1, 1, 2, 2, 1, 1, 2, 2, 1, 2, 2]}
## the wheel: engine, the halls aft and fore, wings A to D, post, bridge, the two landings
const RING_ROUNDS := {"guard": [1, 1, 1, 1, 2, 1, 1, 2, 1, 0, 1], "riot": [0, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1]}
const CX := 62                   # the middle column of the wheel
const WELL := -84.0              # the floor of the yard under it

var mid := 28                    # the tile row down the middle of the ship
var ex := 15.0                   # the middle of the engine room, and of the bridge
var bx := 114.5
var well := {}                   # tiles that look down into the yard
var cells: Array = []            # {p, r (its box), front (bars), n (wing), north, open, who}
var gates: Array = []            # {x, y (first row), n (rows), r, down, stuck}
var wings: Array = []            # {i (room), mouths: [{r, out}], shut, path, name}
var eyes: Array = []             # the watch post's two lights
var watch_on := true
var lights := true
var key := false
var levers := {"locks": true, "lights": true, "air": true}
var tower_p := Vector2.ZERO
var gate_k: Array = []           # how far down each gate is drawn
var told := {}
var doc := {}                    # Doc Hexley, out of the fight while at work
var bed := {}                    # the patient's cell
var jam := false

func make_life():
	return load("res://src/stations/hulk_life.gd").new(self, int(mission.seed) ^ 0x51f8)

func riot() -> bool:
	return sv() in ["riot", "trapped"]

func theme_name() -> String:
	return "hulk"

func site_theme() -> String:
	return "hulk"

## Cast blocks and laundry bins, and a door in each narrow way.
func low_kit() -> Dictionary:
	return {"look": "prison", "per": 70, "door": "steel", "named": true}

## The gates and the wings' shutters come down there.
func low_keep() -> Array:
	var out: Array = gates.map(func(q): return (q.r as Rect2).grow(30.0))
	for w in wings:
		for m in w.mouths:
			out.append((m.r as Rect2).grow(30.0))
	return out

# -------------------------------------------------------------------- build

func _tile(x: int, y: int, model: String, place := ""):
	gr.put(fx(x), y, 0.0, model, place)

func _box(x: int, y: int, w: int, h: int, model: String, place := ""):
	for v in range(h):
		for u in range(w):
			_tile(x + u, y + v, model, place)

func _round(cx: float, cy: float, rx: float, ry: float, model: String, place: String):
	for y in range(floori(cy - ry), ceili(cy + ry) + 1):
		for x in range(floori(cx - rx), ceili(cx + rx) + 1):
			if Vector2((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry).length() <= 1.0:
				_tile(x, y, model, place)

## A walkway two tiles wide through these points.
func _walk(pts: Array, place: String):
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := ceili(a.distance_to(b) * 2.0)
		for k in range(n + 1):
			var q := a.lerp(b, float(k) / n)
			for v in range(2):
				for u in range(2):
					var x := floori(q.x) + u
					var y := floori(q.y) + v
					if gr.at(fx(x), y) == Grid.VOID:
						_tile(x, y, "duct", place)

func generate():
	read_city()
	side = "concord"
	mw = 128
	mh = 57
	if second():
		mw = 120
		mh = 67
		mid = 33
		ex = 14.0
		bx = 107.5
	flip = int(mission.seed) % 2 == 1
	bs = {"name": "the hole you cut", "hall": "#4c5157", "theme": "hulk", "posts": []}
	vox.set_tint(RUST_SLOT, Color(str(bs.hall)))
	gr = Grid.new(mw, mh)
	if second():
		_wheel()
	else:
		_spine()
	_hull()
	settle(names)
	for i in range(names.size()):
		bs.posts.append([names[i], 0])
	start_room = 0
	goal_room = names.find("The bridge")
	hatch = at(ex - 6.5, mid + 0.5)
	way_out = [{"k": "hatch", "p": hatch, "name": "the hole you cut", "go": "Leave"}]
	exit_p = hatch
	from = at(bx + 3.5, mid + 0.5)
	from_room = goal_room
	player.p = hatch + Vector2(-26 if flip else 26, 8)
	for w in wings:
		for k in range((w.path as Array).size() - 1):
			lanes.append([w.path[k], w.path[k + 1]])
	for l in _gate_spots():
		lanes.append([at(l[0] - 1.2, mid + 0.5), at(l[0] + 2.2, mid + 0.5)])
	_floor()
	_shell()
	_yard()
	_gates()
	_cells()
	_post_room()
	_bridge()
	_dress()
	objective = {"kind": "hulk", "p": from, "done": false, "taken": false}
	_people()
	if riot():
		for q in gates:
			_drop(q)

## [column, first row, rows] of every gate.
func _gate_spots() -> Array:
	if second():
		return [[37, mid - 1, 3], [86, mid - 1, 3], [97, mid - 1, 3]]
	return GATE_X.map(func(x): return [x, mid - 3, 7])

func _spine():
	_box(22, mid - 3, 66, 7, "deck")
	for x in range(22, 88):
		for y in range(mid - 3, mid + 4):
			gr.room[y * mw + fx(x)] = ["The spine, aft", "The spine, amidships", "The spine, forward"][0 if x < 46 else (1 if x < 63 else 2)]
	_round(15.0, mid + 0.5, 11.0, 11.0, "plate", "The engine room")
	_round(95.0, mid + 0.5, 11.0, 11.0, "post", "The watch post")
	_box(105, mid - 1, 4, 3, "post", "The watch post")
	_round(114.5, mid + 0.5, 8.0, 9.0, "bridge", "The bridge")
	names = ["The engine room", "The spine, aft", "The spine, amidships", "The spine, forward"]
	for north in [true, false]:
		for w in range(3):
			_wing(w, north)
	names.append_array(["The watch post", "The bridge", "The pipe run", "The guard walk"])
	_walk([Vector2(17, 38), Vector2(29, 50), Vector2(63, 51), Vector2(66, 47), Vector2(64, 44)], "The pipe run")
	_walk([Vector2(64, 12), Vector2(68, 5), Vector2(84, 5), Vector2(91, 11), Vector2(92, 18)], "The guard walk")

## How far the ring's walkway stands off the middle row, this far along it.
func _ring_h(d: float) -> int:
	return roundi(10.0 + 12.0 * sqrt(1.0 - pow(d / 29.0, 2.0)))

func _wheel():
	names = ["The engine room", "The aft hall", "The forward hall"]
	_round(ex, mid + 0.5, 10.0, 10.5, "plate", "The engine room")
	_box(23, mid - 1, 6, 3, "deck", "The aft hall")
	_round(CX, mid + 0.5, 8.0, 7.6, "post", "The watch post")
	for dir in [-1, 1]:                          # a crescent at either end of the wheel
		for x in range(27, 36):
			for y in range(mid - 16, mid + 17):
				if Vector2(x / 35.5, (y - mid) / 24.0).length() <= 1.0:
					_tile(CX + dir * x, y, "deck", "The aft hall" if dir < 0 else "The forward hall")
	for north in [true, false]:
		for w in range(2):
			_arc(w, north)
	names.append_array(["The watch post", "The bridge", "The north landing", "The south landing", "The walkways", "The pipe run", "The guard walk"])
	var h := _ring_h(0.0)
	_box(CX - 2, mid - h, 5, 5, "deck", "The north landing")
	_box(CX - 2, mid + h - 4, 5, 5, "deck", "The south landing")
	for x in range(CX - 27, CX + 28):
		for y in range(mid - 1, mid + 2):
			if gr.at(fx(x), y) == Grid.VOID:
				_tile(x, y, "duct", "The walkways")
	for x in range(CX - 1, CX + 2):
		for y in range(mid - h, mid + h):
			if gr.at(fx(x), y) == Grid.VOID:
				_tile(x, y, "duct", "The walkways")
	_box(96, mid - 1, 5, 3, "post", "The forward hall")
	_round(bx, mid + 0.5, 8.0, 9.0, "bridge", "The bridge")
	_walk([Vector2(16, mid + 9), Vector2(29, mid + 20), Vector2(45, mid + 28), Vector2(60, mid + 28), Vector2(61, mid + h)], "The pipe run")
	_walk([Vector2(91, mid - 12), Vector2(97, mid - 14), Vector2(105, mid - 13), Vector2(106, mid - 8)], "The guard walk")
	for x in range(CX - 34, CX + 35):            # what is left open inside the ring
		var hit := -1
		for y in range(mid - h, mid + h + 1):
			if gr.at(fx(x), y) != Grid.VOID:
				if hit >= 0:
					for k in range(hit + 1, y):
						well[Vector2i(fx(x), k)] = true
				hit = y

## A quarter of the wheel: six steps of walkway, a cell on the outside of each,
## and a shutter at either end.
func _arc(w: int, north: bool):
	var nm := "Wing %s" % ["A", "B", "C", "D"][w + (0 if north else 2)]
	names.append(nm)
	var x0 := CX - 26 if w == 0 else CX + 3
	var tops: Array = []
	var path: Array = []
	for k in range(6):
		var h := _ring_h(absf(x0 + k * 4 + 2.0 - CX))
		var top := mid - h if north else mid + h - 4
		tops.append(top)
		_box(x0 + k * 4, top, 4, 5, "block", nm)
		path.append(at(x0 + k * 4 + 2.0, top + 2.5))
		_cell(x0 + k * 4, top - 3 if north else top + 5, north)
	path.push_front(path[0])
	var mouths: Array = []
	for e in [0, 1]:
		var x := x0 if e == 0 else x0 + 24
		var top: int = tops[0 if e == 0 else 5]
		var p := at(x, top)
		mouths.append({"r": Rect2(p.x - 3.0, p.y, 6.0, 5 * T), "out": Vector2((-1.0 if e == 0 else 1.0) * (-1.0 if flip else 1.0), 0)})
		lanes.append([at(x - 1.6, top + 2.5), at(x + 1.6, top + 2.5)])
	wings.append({"i": names.size() - 1, "name": nm, "shut": false, "path": path, "north": north, "mouths": mouths})

func _cell(x: int, cy: int, north: bool):
	_box(x, cy, 3, 3, "cell")
	cells.append({"r": Rect2(Vector2(fx(x, 3), cy) * T, Vector2(3, 3) * T), "p": at(x + 1.5, cy + (1.7 if north else 1.5)), "n": wings.size(), "north": north, "open": false,
		"y": (cy + 3 if north else cy) * T, "x": at(x + 1.5, 0).x, "checked": false})

## One wing: four steps of walkway with a cell on the outside of each.
func _wing(w: int, north: bool):
	var x0: int = WING_X[w]
	var nm := "Wing %s" % ["A", "B", "C", "D", "E", "F"][w + (0 if north else 3)]
	names.append(nm)
	var path: Array = []
	for k in range(4):
		var top: int = STEPS[k]
		var y := top if north else 2 * mid - top - 4
		_box(x0 + k * 4, y, 4, 5, "block", nm)
		path.append(at(x0 + k * 4 + 2.0, y + 2.5))
		_cell(x0 + k * 4, top - 3 if north else 2 * mid - top + 1, north)
	var my := mid - 4 if north else mid + 4
	_box(x0, my, 3, 1, "slot", nm)
	path.push_front(at(x0 + 1.5, mid + (-2.0 if north else 3.0)))
	wings.append({"i": names.size() - 1, "name": nm, "shut": false, "path": path, "north": north,
		"mouths": [{"r": Rect2(Vector2(fx(x0, 3), my) * T + Vector2(0, 9), Vector2(3 * T, 6)), "out": Vector2(0, 1.0 if north else -1.0)}]})

## Two tiles of hull round every floor, and all that lies between the wings
## and the spine: the outline you see from space, with its fins.
func _hull():
	var far := {}
	for x in range(mw):
		var lo := mh
		var hi := -1
		for y in range(mh):
			if gr.at(x, y) == Grid.VOID:
				continue
			lo = mini(lo, y)
			hi = maxi(hi, y)
			for v in range(-2, 3):
				for u in range(-2, 3):
					if absi(u) + absi(v) < 4:
						far[Vector2i(x + u, y + v)] = true
		for y in range(lo, hi + 1):
			far[Vector2i(x, y)] = true
	if second():                                 # the hull carries on past the landings
		for x in range(CX - 3, CX + 4):
			for y in range(_ring_h(0.0) + 1, _ring_h(0.0) + 6):
				far[Vector2i(fx(x), mid - y)] = true
				far[Vector2i(fx(x), mid + y)] = true
	for x in range(2, 15):                       # two fins, swept back
		for k in range(2 + int((15 - x) * 0.75) - maxi(0, 5 - x) * 2):
			far[Vector2i(fx(x), mid - 11 - k)] = true
			far[Vector2i(fx(x), mid + 11 + k)] = true
	for q: Vector2i in far:
		if q.x >= 0 and q.y >= 0 and q.x < mw and q.y < mh and gr.at(q.x, q.y) == Grid.VOID and not well.has(q):
			mass[q] = true

func _floor():
	var n := {"deck": [4, 26], "block": [4, 24], "plate": [3, 15], "post": [3, 9], "bridge": [2, 9], "cell": [2, 30], "duct": [2, 16], "slot": [1, 0]}
	for q in tiles:
		var nm: String = gr.model(q.x, q.y)
		statics.append([pick("vx_ph_" + nm, int(n[nm][0]), q.x, q.y, int(n[nm][1])), (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, -1.5, -10000.0 + q.y * T])

## Walls tall where you see their face and low where they would hide a floor;
## past them the hull from above, and its flank falling away.
func _shell():
	for q: Vector2i in mass:
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		var hides: bool = gr.at(q.x, q.y - 1) != Grid.VOID or gr.at(q.x, q.y - 2) != Grid.VOID
		var by := false
		for y in range(-1, 2):
			for x in range(-1, 2):
				by = by or gr.at(q.x + x, q.y + y) != Grid.VOID
		var z := WALL_LO if hides else WALL_HI
		if by:
			var x0 := fx(q.x)
			var kind := "steel" if x0 < aft_x() else ("post" if x0 > fore_x() else "block")
			props.append([pick("vx_ph_wall_" + kind + "_low", 3, q.x, q.y, 34) if hides else pick("vx_ph_wall_" + kind, 5, q.x, q.y, 40), c, 0.0, RUST_SLOT, 0.0, c.y + T * 0.4])
		else:
			# nobody stands behind it, so it can be part of the picture; the ledge in front of a floor can't hide anyone either
			statics.append([pick("vx_ph_hull", 5, q.x, q.y, 34), c, 0.0, RUST_SLOT, z, -5000.0 + c.y + (400.0 if not hides else 0.0)])
		if not full(q.x, q.y + 1):
			hang(q, z, "")

## Where the engine end and the officers' end of the ship begin.
func aft_x() -> int:
	return 24 if second() else 28

func fore_x() -> int:
	return 96 if second() else 83

## The well: railings round it, the walls under them, and the yard at the bottom.
func _yard():
	if well.is_empty():
		return
	var h := _ring_h(0.0) - 5
	for x in range(CX - 28, CX + 29):            # under the bridges too
		for y in range(mid - h, mid + h + 1):
			var q := Vector2i(fx(x), y)
			if well.has(q) or gr.model(q.x, q.y) in ["duct", "post"]:
				statics.append([pick("vx_ph_plate", 3, q.x, q.y, 20), (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, WELL, -30000.0 + q.y])
	# where they are let out for an hour a day, two decks down
	for l in [["vx_ph_mess", 45, 21], ["vx_ph_mess", 50, 21], ["vx_ph_mess", 74, 21], ["vx_ph_laundry", 79, 20], ["vx_ph_trolley", 55, 20], ["vx_ph_laundry", 40, 38], ["vx_ph_mess", 46, 39], ["vx_ph_mess", 78, 39], ["vx_ph_mess", 73, 39], ["vx_ph_trolley", 83, 38]]:
		var c := at(l[1] + 0.5, l[2] + 0.5)
		statics.append([l[0], c, 0.0, RUST_SLOT, WELL, -29000.0 + c.y])
	for e in gr.edges():
		var q := Vector2i(e[0], e[1])
		var d: int = e[2]
		if not well.has(q + Grid.DIRS[d]):
			continue
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		match d:
			Grid.N:
				stand("vx_rn_rail_n", c + Vector2(0, -T * 0.5 + 1.0), 0.0, c.y - T * 0.5 - 2.0)
				covers.append(Rect2(q.x * T, q.y * T - 3.0, T, 5.0))
			Grid.S:
				stand("vx_rn_rail_s", c + Vector2(0, T * 0.5 - 1.0), 0.0, c.y + T * 0.5 + 1.0)
				covers.append(Rect2(q.x * T, (q.y + 1) * T - 2.0, T, 5.0))
				if gr.model(q.x, q.y) == "duct":
					statics.append(["vx_rn_side_walk", c + Vector2(0, T * 0.5 - 2.0), 0.0, RUST_SLOT, -21.0, -15000.0 + c.y])
				else:
					statics.append([pick("vx_ph_side", 3, q.x, q.y, 30), c + Vector2(0, T * 0.5 - 3.0), 0.0, RUST_SLOT, -FACE_H, -20000.0 + c.y])
			_:
				var s := 1.0 if d == Grid.E else -1.0
				stand("vx_rn_rail_w", c + Vector2(s * (T * 0.5 - 1.0), 0), 0.0, c.y)
				covers.append(Rect2((q.x + (1 if s > 0 else 0)) * T - 2.5, q.y * T, 5.0, T))

func hang(q: Vector2i, z: float, _f: String):
	var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
	for k in range(FACES):
		statics.append([pick("vx_ph_side", 3, q.x, q.y + k * 31, 30), c + Vector2(0, T * 0.5 - 3.0), 0.0, RUST_SLOT, z - FACE_H * (k + 1), -20000.0 + c.y - k])

# ------------------------------------------------------- gates and cells

func _gates():
	for l in _gate_spots():
		var x := (at(l[0] + 0.5, 0) as Vector2).x
		var y0: int = l[1]
		var k := gates.size()
		gates.append({"x": x, "y": y0, "n": l[2], "r": Rect2(x - 4.0, y0 * T, 8.0, l[2] * T), "down": false, "stuck": false})
		gate_k.append(0.0)
		_slots(x, y0, l[2])
		for dir in [-1.0, 1.0]:                  # a crank either side: nobody is ever shut in
			var p := Vector2(x + 18.0 * dir, y0 * T + 6.0)
			props.append(["vx_ph_crank", p, 0.0, RUST_SLOT, 0.0, p.y])
			use("crank", p + Vector2(0, 14), 3.6, "Wind the gate up", "Winding the gate up", {"i": k})
	for k in range(wings.size()):
		var w: Dictionary = wings[k]
		for m in w.mouths:
			var r: Rect2 = m.r
			var p := Vector2(r.get_center().x + (T * 2.3 if not flip else -T * 2.3), (mid - 3) * T + 6.0 if w.north else (mid + 4) * T - 3.0)
			var to := Vector2(0, 14 if w.north else -12)
			if m.out.x != 0.0:
				_slots(r.get_center().x, roundi(r.position.y / T), 5)
				p = Vector2(r.get_center().x + 24.0 * m.out.x, r.position.y + 6.0)
				to = Vector2(0, 14)
				while [Vector2(-9, -12), Vector2(9, -12), Vector2(-9, 9), Vector2(9, 9)].any(func(q): return gr.at(floori((p + to + q).x / T), floori((p + to + q).y / T)) == Grid.VOID):
					p.y += T                     # the hall curves in here
			props.append(["vx_ph_crank", p, 0.0, RUST_SLOT, 0.0, p.y])
			use("mouth", p + to, 2.2, "Shut " + str(w.name).replace("Wing", "wing"), "Shutting it", {"i": k, "mark": sv() == "riot"})

func _slots(x: float, y0: int, n: int):
	for y in range(y0, y0 + n):
		statics.append(["vx_ph_slot", Vector2(x, (y + 0.5) * T), 0.0, RUST_SLOT, -0.6, -9000.0 + y])

func _drop(q: Dictionary):
	if q.down or q.stuck:
		return
	q.down = true
	block(q.r)

func _cells():
	var r := dice("cells")
	var want := {}
	var order: Array = range(cells.size())
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var h = order[i]
		order[i] = order[j]
		order[j] = h
	match sv():
		"breakout", "bounty", "operate":
			# never in the wings nearest your way in
			for i in order:
				if int(cells[i].n) % (2 if second() else 3) != 0:
					want[i] = "target"
					break
		"trapped":
			var used_w := []
			for i in order:
				var far: int = int(cells[i].n) % (4 if second() else 3)
				if want.size() < 3 and not used_w.has(far):
					want[i] = "crew"
					used_w.append(far)
	for i in range(cells.size()):
		var c: Dictionary = cells[i]
		c.front = Rect2((c.r as Rect2).position.x, float(c.y) - 3.0, 3 * T, 6.0)
		covers.append(c.front)
		bars.append(c.front)
		var kind: String = want.get(i, "")
		if kind == "" and not (riot() and r.randf() < 0.55) and r.randf() < 0.72:
			kind = "danger" if r.randf() < DANGER else "friend"
		c.kind = kind
		var s := -1.0 if flip else 1.0
		props.append(["vx_ph_bunk", (c.p as Vector2) + Vector2(-24.0 * s, -4 if c.north else 0), 0.0, RUST_SLOT, 0.0, float(c.p.y) + 18.0])
		props.append(["vx_ph_pan", (c.p as Vector2) + Vector2(24.0 * s, -24), 0.0, RUST_SLOT, 0.0, float(c.p.y) - 16.0])
		covers.append(Rect2((c.p as Vector2) + Vector2(-24.0 * s - 9.0, -28), Vector2(18, 46)))
		if kind != "":
			c.who = Folk3.make("inmate" if kind != "crew" else "officer", hash([int(mission.seed), i]))
			c.face = PI * 0.5 if c.north else -PI * 0.5
			c.at = (c.p as Vector2) + Vector2(5.0 * s, 6 if c.north else -14)
		var see: bool = kind == "crew" or kind == "target" and sv() in ["breakout", "operate"]
		var front := Vector2(float(c.x), float(c.y) + (18.0 if c.north else -14.0))
		if sv() == "bounty":
			use("look", front, 0.9, "Look at who is in here", "Looking", {"i": i})
			if kind == "":
				uses.back().shut = true
		else:
			use("cell", front, 6.5, "Cut this cell open", "Cutting the lock", {"i": i, "mark": see})
			if kind == "":
				uses.back().shut = true

func _post_room():
	var i: int = names.find("The watch post")
	tower_p = at(float(CX) if second() else 95.0, mid + 0.5)
	solids.append(Rect2(tower_p - Vector2(30, 24), Vector2(60, 46)))
	var b := back("vx_ph_breaker", i, 0.24, Vector2(44, 14))
	props.pop_back()                             # drawn by hand: it has two states
	use("breaker", b + Vector2(0, 22), 2.4, "Cut the watch post's power", "Pulling the breakers", {"at": b, "mark": true})
	var d := back("vx_ph_desk", i, 0.78, Vector2(60, 20), false)
	if sv() == "bounty":
		use("log", d + Vector2(0, 26), 2.0, "Read the intake log", "Reading the log", {"mark": true})
	else:
		use("key", d + Vector2(0, 26), 0.8, "Take the cell key", "Taking the key", {"mark": sv() != "riot", "shut": sv() == "riot"})
	back("vx_ph_rack", i, 0.5, Vector2(58, 14))
	var beat: Array = [at(83.0, mid + 0.5), at(27.0, mid + 0.5)]
	if second():                                 # from hall to hall, over both bridges and round the post
		beat = [at(93.0, mid + 0.5), at(70.0, mid + 0.5), at(66.0, mid + 5.0), at(58.0, mid + 5.0), at(54.0, mid + 0.5), at(31.0, mid + 0.5)]
	eyes = [{"path": beat, "u": 0.0, "d": 1.0, "seen": 0.0, "p": beat[0]}, {"path": [], "wing": -1, "u": 0.0, "d": 1.0, "seen": 0.0, "p": tower_p}]
	_next_wing(eyes[1])

func _bridge():
	var i: int = names.find("The bridge")
	var c := at(bx + 0.5, mid + 1.2)
	props.append(["vx_ph_console", c, 0.0, RUST_SLOT, 0.0, c.y + 2.0])
	covers.append(Rect2(c + Vector2(-50, -22), Vector2(100, 18)))
	for s in [-1.0, 1.0]:
		covers.append(Rect2(c + Vector2(s * 44.0 - 8.0, -6), Vector2(16, 18)))
	var l := [["locks", "Shut every wing" if riot() else "Open every cell", "Throwing the locks"], ["lights", "Put the lights out", "Killing the lights"], ["air", "Thin the air in the wings", "Turning the air down"]]
	for k in range(3):
		use("lever", c + Vector2((k - 1) * 21.0, 6 if k != 1 else 2), 1.6, l[k][1], l[k][2], {"what": l[k][0], "mark": k == 0})
	back("vx_ph_screens", i, 0.42, Vector2(84, 12))
	light_at(c + Vector2(0, 14))

func _dress():
	var r := dice("dress")
	var e := at(ex, mid - 5.6)
	props.append(["vx_ph_engine", e, 0.0, RUST_SLOT, 0.0, e.y + 20.0])
	solids.append(Rect2(e - Vector2(56, 24), Vector2(112, 46)))
	statics.append(["vx_ph_hatch", hatch, 0.0, RUST_SLOT, 0.4, -8200.0])
	scatter("vx_ph_tank", 0, 2, Vector2(34, 28), true)
	scatter("vx_int_crates", 0, 2, Vector2(28, 18), true)
	chest(0)
	var wing0: int = wings[0].i
	for i in ([1, 2, 1] if second() else [1, 2, 3]):
		for nm in (["vx_ph_trolley", "vx_ph_laundry", "vx_int_cover_cases"] if not riot() else ["vx_ph_barricade", "vx_ph_drumfire", "vx_ph_laundry"]):
			var sz: Vector2 = {"vx_ph_trolley": Vector2(30, 16), "vx_ph_laundry": Vector2(30, 20), "vx_ph_barricade": Vector2(78, 24), "vx_ph_drumfire": Vector2(16, 14)}.get(nm, Vector2(26, 20))
			for p in scatter(nm, i, 1, sz):
				if nm == "vx_ph_drumfire":
					fires.append(p)
	for i in range(wing0, wing0 + wings.size()):
		if r.randf() < 0.6:
			for p in scatter("vx_ph_drumfire" if riot() else "vx_ph_trolley", i, 1, Vector2(16, 14) if riot() else Vector2(30, 16)):
				if riot():
					fires.append(p)
		if r.randf() < 0.4:
			chest(i)
	if riot():
		for i in range(1, 3):
			back("vx_ph_sheet", i, r.randf(), Vector2(64, 5), false)
	else:
		scatter("vx_ph_mess", 2 if second() else 3, 1, Vector2(76, 40))
	var po: int = names.find("The watch post")
	scatter("vx_int_cover_cases", po, 2, Vector2(26, 20))
	scatter("vx_ph_desk", po, 1, Vector2(60, 22))
	var br: int = names.find("The bridge")
	scatter("vx_int_cover_cases", br, 1, Vector2(26, 20))
	chest(br)
	for x in (range(26, 100, 8) if second() else range(26, 88, 6)):
		lamps.append(at(x, mid - 2.0 if (x / 6) % 2 == 0 else mid + 3.0) if not second() else at(x, mid + 0.5))
	for w in wings:
		for k in range(1, 5):
			lamps.append(w.path[k])
	for a in range(6):
		lamps.append(tower_p + Vector2.from_angle(a * TAU / 6.0 + 0.3) * T * 7.6)
	var more := [Vector2(12, 22), Vector2(20, 32), Vector2(9, 33), Vector2(24, 48), Vector2(40, 52), Vector2(56, 52), Vector2(74, 6), Vector2(88, 9)]
	if second():
		more = [Vector2(11, 27), Vector2(19, 37), Vector2(8, 38), Vector2(23, 49), Vector2(38, 59), Vector2(54, 62), Vector2(62, 13), Vector2(62, 53), Vector2(31, 24), Vector2(31, 43), Vector2(93, 24), Vector2(93, 43), Vector2(98, 20), Vector2(62, 21), Vector2(62, 45)]
	for p in more:
		lamps.append(at(p.x, p.y))

var fires: Array = []

# ------------------------------------------------------------------ people

func _people():
	var counts: Array = (RING_ROUNDS if second() else ROUNDS)["riot" if riot() else "guard"]
	for i in range(counts.size()):
		var n := int(counts[i]) + (int(td().extra) if i in ([2, 4, 7] if second() else [2, 6, 10]) else 0)
		for e in post(n, i, "mix"):
			if riot():
				_rioter(e)
	var l := post(1, goal_room)
	if not l.is_empty():
		var pool: Array = LEADERS if riot() else WARDENS
		if riot():
			l[0].street = Folk3.armed("inmate", int(mission.seed))
			l[0].folk = l[0].street
		var named := str(mission.get("boss", "")) if sv() == "riot" else ""
		lead(l[0], named if named != "" else str(pool[absi(int(mission.seed)) % pool.size()]), 3.2 if sv() == "riot" else 2.4)
		if sv() != "riot":
			l[0].boss = false                    # in the way, not what you came for
	uses.filter(func(u): return u.k == "mouth").map(func(u): u.shut = not riot())

## In what they were wearing when the doors opened, with what they took.
func _rioter(e: Dictionary):
	if str(e.role) == "drone":
		e.role = ""
	if str(e.role) != "":
		return
	var gun := int(e.n) % 3 != 0
	e.street = Folk3.armed("inmate", hash([int(mission.seed), int(e.n)])) if gun else Folk3.make("inmate", hash([int(mission.seed), int(e.n)]))
	e.folk = e.street
	if not gun:
		_brawler(e)

func _brawler(e: Dictionary):
	e.rate = 0.0
	e.range = 24.0
	e.speed = float(foe.speed) * 1.25
	e.dmg = float(foe.dmg) * float(td().dmg) * 1.2
	e.bare = true

# ------------------------------------------------------------- the cells

func unlock(i: int):
	var c: Dictionary = cells[i]
	if c.open:
		return
	c.open = true
	for u in uses:
		if str(u.k) in ["cell", "look"] and int(u.i) == i:
			u.shut = true
	unblock(c.front)
	var f: Rect2 = c.front
	var w := (f.size.x - DOOR_W) * 0.5
	for side_r in [Rect2(f.position, Vector2(w, f.size.y)), Rect2(f.end.x - w, f.position.y, w, f.size.y)]:
		covers.append(side_r)
		bars.append(side_r)
	patch(f.grow(8.0))
	_let_out(c)

func _let_out(c: Dictionary):
	var kind := str(c.kind)
	if kind == "target" and sv() == "operate":
		bed = c
		c.asleep = true
		g.notify("%s is alive, just. Get the doctor in here" % str(mission.who), Color("#8fe07a"))
		return
	c.kind = ""
	if kind == "" or c.get("asleep", false) and kind in ["friend", "danger"]:
		return
	if kind == "crew" or kind == "target" and sv() == "breakout":
		hostages.append({"p": c.at, "following": true, "face": c.face, "walk": 0.0, "v": Vector2.ZERO, "moving": false, "name": str(c.get("name", mission.get("who", "They"))), "folk": c.who})
		g.audio.play("contract", Vector2.ZERO, -6.0)
		g.notify("%s is out and following you" % str(hostages.back().name), Color("#8fe07a"))
		return
	if kind == "target":
		_fugitive(c)
		return
	if not twist.has("rivals"):
		twist = {"k": "inmates", "at": 0.0, "start": alive(), "rivals": []}
	var e := spawn_enemy(c.at, int(wings[int(c.n)].i), "")
	var armed: bool = int(e.n) % 3 == 0
	e.street = Folk3.armed("inmate", int(c.who.seed)) if armed else c.who
	if armed:
		e.street.merge({"skin": c.who.skin, "head": c.who.head}, true)
	e.folk = e.street
	e.rival = true
	e.turned = kind == "friend"
	e.bare = true
	e.notice = 0.0
	if not armed:
		_brawler(e)
	e.hp = float(foe.hp) * float(td().hp) * 0.9
	e.max_hp = e.hp
	e.state = "fight"
	twist.rivals.append(e)

## Found: the guards were paid to keep them quiet, not to keep them in.
func _fugitive(c: Dictionary):
	var e := spawn_enemy(c.at, int(wings[int(c.n)].i), "")
	e.street = Folk3.armed("inmate", int(c.who.seed))
	e.street.merge({"skin": c.who.skin, "head": c.who.head}, true)
	e.folk = e.street
	lead(e, str(mission.get("boss", "The fugitive")))
	e.state = "fight"
	e.stagger = 0.8
	alert_near(e.p, 300.0)
	for i in range(cells.size()):                # and whistles for the neighbours
		if int(cells[i].n) == int(c.n) and not cells[i].open and str(cells[i].kind) == "danger":
			unlock(i)
	g.combat.alert("%s was in cell %d all along" % [str(e.name), 1 + cells.find(c)], Color("#ff6a5a"), true, "Found them")

func shut_wing(k: int) -> bool:
	var w: Dictionary = wings[k]
	if w.shut or gr.place(floori(player.p.x / T), floori(player.p.y / T)) == str(w.name):
		return false
	w.shut = true
	for m in w.mouths:
		var r: Rect2 = m.r
		for b in [player] + hostages:            # whoever stands in the way ends up outside
			if r.grow(12.0).has_point(b.p):
				var o: Vector2 = m.out
				b.p = Vector2(b.p.x if o.x == 0.0 else (r.end.x + 16.0 if o.x > 0.0 else r.position.x - 16.0), b.p.y if o.y == 0.0 else (r.end.y + 16.0 if o.y > 0.0 else r.position.y - 16.0))
		block(r)
	for u in uses:
		if str(u.k) == "mouth" and int(u.i) == k:
			u.shut = true
	return true

func in_wing(p: Vector2, k: int) -> bool:
	return gr.place(floori(p.x / T), floori(p.y / T)) == str(wings[k].name)

## Is a wing done with: shut, or nobody in it who would come out?
func quiet(k: int) -> bool:
	return bool(wings[k].shut) or not enemies.any(func(e): return not e.dead and not e.get("surrendered", false) and int(e.room) == int(wings[k].i))

# ------------------------------------------------------------------ uses

func can_use(u: Dictionary) -> bool:
	match str(u.k):
		"crank":
			return bool(gates[int(u.i)].down)
		"cell":
			u.need = 1.2 if key else 6.5
			u.verb = "Unlock this cell" if key else "Cut this cell open (loud)"
			u.doing = "Unlocking it" if key else "Cutting the lock"
	return super(u)

func work_on(dt: float):
	super(dt)
	var u := using()
	if not u.is_empty() and str(u.k) == "cell" and not key and fmod(float(u.t), 1.6) < dt:
		alert_near(u.p, 260.0)
		g.audio.play("clamp", Vector2.ZERO, -8.0)

func used(u: Dictionary):
	match str(u.k):
		"crank":
			var q: Dictionary = gates[int(u.i)]
			q.down = false
			q.stuck = true
			unblock(q.r)
			g.audio.play("clamp", Vector2.ZERO)
		"mouth":
			if shut_wing(int(u.i)):
				g.audio.play("clamp", Vector2.ZERO)
				_wing_news()
		"cell":
			if not key:
				g.ground.crime(mission)
			unlock(int(u.i))
		"look":
			_look(u)
		"key":
			u.shut = true
			key = true
			g.audio.play("discover", Vector2.ZERO, -6.0)
			g.notify("The cell key. It opens any door here, and quietly", Color("#8fe07a"))
		"log":
			u.shut = true
			for i in range(cells.size()):
				if str(cells[i].kind) == "target":
					told["log"] = str(wings[int(cells[i].n)].name).replace("Wing", "wing")
			g.audio.play("discover", Vector2.ZERO, -6.0)
			g.notify("A name that isn't on any charge sheet, moved to %s last week" % str(told.get("log", "")), Color("#8fe07a"))
		"breaker":
			u.shut = true
			_cut_power("The watch post is blind")
		"lever":
			u.shut = true
			_lever(str(u.what))

func _look(u: Dictionary):
	var c: Dictionary = cells[int(u.i)]
	u.shut = true
	c.checked = true
	if str(c.kind) == "target":
		unlock(int(u.i))
		return
	g.audio.play("tick", Vector2.ZERO)
	var l := ["Not them. \"You're blocking my light.\"", "Not them. \"Whoever you're after, I'm not him.\"", "Not them. \"Try another wing, friend.\"", "Not them. They turn to the wall."]
	g.notify(l[int(u.i) % l.size()], Color("#ffd27a"))

func _cut_power(line: String):
	if not watch_on:
		return
	watch_on = false
	for u in uses:
		if str(u.k) == "breaker":
			u.shut = true
	g.audio.play("clamp", Vector2.ZERO)
	g.notify(line, Color("#8fe07a"))
	relight()

func _lever(what: String):
	levers[what] = false
	g.audio.play("clamp", Vector2.ZERO)
	shake = maxf(shake, 0.4)
	match what:
		"locks":
			if riot():
				for k in range(wings.size()):
					shut_wing(k)
				g.notify("Every wing slams shut", Color("#8fe07a"))
				_wing_news()
				return
			g.ground.crime(mission)
			for i in range(cells.size()):
				unlock(i)
			raise_alarm()
			g.combat.alert("Every cell on the ship is open", Color("#ffb347"), true, "The locks")
		"lights":
			lights = false
			_cut_power("The lights go out from end to end. Nobody sees far now, and the watch post sees nothing")
			relight()
		"air":
			var n := 0
			for c in cells:
				c.asleep = true
			for e in enemies:
				for k in range(wings.size()):
					if not e.dead and not e.boss and not e.get("surrendered", false) and in_wing(e.p, k):
						surrender(e, false)
						n += 1
						break
			g.notify("The wings are gasping: %d down on their knees" % n if n > 0 else "The air thins in the wings, and it goes very quiet", Color("#8fe07a"))

func _wing_news():
	if sv() == "riot" and not objective.done:
		var n := range(wings.size()).filter(func(k): return not quiet(k)).size()
		if n > 0:
			g.notify("%d wing%s still loose" % [n, "" if n == 1 else "s"], Color("#ffb347"))

func see_r() -> float:
	return super() * (1.0 if lights else 0.5)

# -------------------------------------------------------------- the alarm

func raise_alarm():
	if alarm:
		return
	_rouse()
	if riot():
		g.combat.alert("They're banging on the pipes. The whole ship knows", Color("#ff6b4a"), true, "Alarm")
	else:
		g.combat.alert("The gates are down. Wind them up, or go round", Color("#ff6b4a"), true, "Alarm")
		for q in gates:
			_drop(q)
	relight()

func call_k() -> float:
	return 1.0 if not riot() else 2.5

func arrive(e: Dictionary):
	if riot():
		_rioter(e)

func squad_line() -> String:
	return "More of them are coming aft from the bridge"

# --------------------------------------------------------- the watch post

func _next_wing(eye: Dictionary):
	eye.wing = (int(eye.wing) + 1 + (absi(int(mission.seed)) % 2 if int(eye.wing) >= 0 else 0)) % wings.size()
	eye.path = (wings[int(eye.wing)].path as Array).slice(1)
	eye.u = 0.0
	eye.d = 1.0

func watching() -> bool:
	return watch_on and not alarm

func _step_eyes(dt: float):
	if not watching() or dead:
		return
	for eye in eyes:
		var pts: Array = eye.path
		var l := 0.0
		for i in range(pts.size() - 1):
			l += (pts[i] as Vector2).distance_to(pts[i + 1])
		var held: bool = float(eye.seen) > 0.0
		if not held:
			eye.u = float(eye.u) + dt * EYE_V * float(eye.d)
		if float(eye.u) >= l:
			eye.d = -1.0
		if float(eye.u) < 0.0:
			eye.u = 0.0
			eye.d = 1.0
			if eye.has("wing"):
				_next_wing(eye)
				continue
		var u := float(eye.u)
		var p: Vector2 = pts[0]
		for i in range(pts.size() - 1):
			var s := (pts[i] as Vector2).distance_to(pts[i + 1])
			p = (pts[i] as Vector2).lerp(pts[i + 1], clampf(u / maxf(s, 1.0), 0.0, 1.0))
			if u <= s:
				break
			u -= s
		eye.p = p
		if t > GRACE and not tricks.hidden() and (player.p as Vector2).distance_to(p) < POOL_R:
			if float(eye.seen) <= 0.0:
				g.audio.play("tick", Vector2.ZERO, -2.0)
			eye.seen = float(eye.seen) + dt / POOL_T
			if float(eye.seen) >= 1.0:
				g.notify("The watch post has you in its light", Color("#ff6b4a"))
				alert_near(player.p, 300.0)
				raise_alarm()
				return
		else:
			eye.seen = maxf(0.0, float(eye.seen) - dt * 1.4)

# --------------------------------------------------------------- the frame

func step_site(dt: float):
	_step_eyes(dt)
	for k in range(gates.size()):
		gate_k[k] = move_toward(float(gate_k[k]), 1.0 if gates[k].down else 0.0, dt * (3.2 if gates[k].down else 1.4))

func _step_job(_dt: float):
	if objective.done or objective.get("failed", false):
		return
	match sv():
		"breakout", "trapped":
			var n := 1 if sv() == "breakout" else 3
			if hostages.size() >= n and hostages.all(func(h): return (h.p as Vector2).distance_to(hatch) < 110.0):
				if sv() == "breakout":
					g.ground.crime(mission)
				win("%s aboard. Out through the hatch" % ("Everyone's" if n > 1 else "They're"))
		"operate":
			_operate(_dt)
		"bounty":
			if not boss.is_empty() and boss.has("street") and boss.dead:
				win("%s is down. Back out the way you came" % str(boss.name))
		"riot":
			if not boss.is_empty() and boss.dead and range(wings.size()).all(func(k): return quiet(k)):
				for e in enemies:
					if not e.dead and not e.get("surrendered", false):
						surrender(e, false)
				win("The leader is down and every wing is shut. The ship is quiet")

## The doctor sees the patient, and works until it is done or somebody is at
## the door.
func _operate(dt: float):
	if objective.get("cured", false):
		if hostages.all(func(h): return (h.p as Vector2).distance_to(hatch) < 110.0):
			win("%s aboard, and sitting up. Out through the hatch" % str(mission.who))
		return
	if bed.is_empty():
		return
	if doc.is_empty():
		var near_it: Array = allies.filter(func(a): return a.has("mate") and not a.get("squad", false) and not a.down and (a.p as Vector2).distance_to(bed.p) < 130.0)
		if near_it.is_empty():
			return
		doc = near_it[0]
		allies.erase(doc)
		doc.p = (bed.at as Vector2) + Vector2(-15, 5)
		if not alarm:
			raise_alarm()
		squads = OP_SQUADS
		squad_t = 5.0
		g.comms.say(str(doc.name), "In the cell", "Lamp. No, higher. Right. Nobody talks to me, and nobody comes through that door.", Color("#ffce69"), true)
		return
	doc.moving = false
	doc.face = ((bed.at as Vector2) - (doc.p as Vector2)).angle()
	squad_t = minf(squad_t, OP_GAP)
	var was := jam
	jam = enemies.any(func(e): return not e.dead and not e.get("surrendered", false) and not e.get("turned", false) and (e.p as Vector2).distance_to(bed.p) < DOOR_R)
	if jam and not was:
		g.notify("They're at the door! The doctor has had to stop", Color("#ff6b4a"))
	if jam:
		return
	var had := float(objective.get("work", 0.0))
	objective.work = had + dt
	if had < OPERATE_T * 0.5 and float(objective.work) >= OPERATE_T * 0.5:
		g.comms.say(str(doc.name), "In the cell", "Halfway. He's got the veins of a man twice his age. Keep them off me.", Color("#ffce69"))
	if float(objective.work) < OPERATE_T:
		return
	objective.cured = true
	bed.kind = ""
	bed.asleep = false
	doc.to = doc.p
	allies.append(doc)
	doc = {}
	hostages.append({"p": bed.at, "following": true, "face": bed.face, "walk": 0.0, "v": Vector2.ZERO, "moving": false, "name": str(mission.who), "folk": bed.who})
	g.audio.play("contract", Vector2.ZERO)
	g.notify("Done, and still breathing. Walk them both out", Color("#8fe07a"))

func objective_text() -> String:
	if objective.get("failed", false):
		return "Failed. Leave by the hatch"
	if objective.done:
		return "Done: leave through the hatch in the engine room"
	match sv():
		"operate":
			if objective.get("cured", false):
				return "Walk %s back to the hatch, %d m" % [str(mission.who), metres(hatch)]
			if not doc.is_empty():
				var k := int(100.0 * float(objective.get("work", 0.0)) / OPERATE_T)
				return "Get them away from the door! The doctor has stopped at %d%%" % k if jam else "Hold the door while the doctor operates: %d%%" % k
			if not bed.is_empty():
				return "Bring the doctor to the cell, %d m" % metres(bed.p)
			for c in cells:
				if str(c.kind) == "target":
					return "%s is in %s, %d m%s" % [str(mission.who), str(wings[int(c.n)].name).replace("Wing", "wing"), metres(c.p), "" if key else ". The watch post keeps a key"]
		"breakout":
			if not hostages.is_empty():
				return "Walk %s back to the hatch, %d m" % [str(hostages[0].name), metres(hatch)]
			for i in range(cells.size()):
				if str(cells[i].kind) == "target":
					return "%s is in %s, %d m%s" % [str(mission.get("who", "Your prisoner")), str(wings[int(cells[i].n)].name).replace("Wing", "wing"), metres(cells[i].p), "" if key else ". The watch post keeps a key"]
		"trapped":
			var left_n := 3 - hostages.size()
			if left_n <= 0:
				return "Walk all three back to the hatch, %d m" % metres(hatch)
			var best := INF
			for c in cells:
				if str(c.kind) == "crew":
					best = minf(best, (c.p as Vector2).distance_to(player.p))
			return "Free the crew: %d of 3 out. The nearest is %d m away" % [hostages.size(), int(best / 10.0)]
		"bounty":
			if not boss.is_empty() and boss.has("street"):
				return "Take down %s" % str(boss.name)
			var hint := _hint()
			return "Find %s among the prisoners%s" % [str(mission.get("boss", "the fugitive")), hint]
		"riot":
			var loose := range(wings.size()).filter(func(k): return not quiet(k)).size()
			var a := "" if boss.is_empty() or boss.dead else "Put %s down on the bridge" % str(boss.name)
			var b := "" if loose == 0 else "%s %d wing%s" % ["shut or clear" if a != "" else "Shut or clear", loose, "" if loose == 1 else "s"]
			return a + (" and " if a != "" and b != "" else "") + b
	return ""

func bot_opens() -> Array:
	return ["crank"]

func bot_wants() -> Array:
	match sv():
		"operate" when not bed.is_empty():
			return [[hatch if objective.get("cured", false) else bed.p, {}]]
		"breakout", "trapped", "operate":
			var l := _todo(["cell"], func(u): return str(cells[int(u.i)].kind) in ["target", "crew"])
			return l if not l.is_empty() else [[hatch, {}]]
		"bounty":
			if boss.has("street"):
				return [[boss.p, {}]]
			return _todo(["log"]) + _todo(["look"], func(u): return not told.has("log") or str(told.log) == str(wings[int(cells[int(u.i)].n)].name).replace("Wing", "wing"))
		"riot":
			var l := _todo(["mouth"], func(u): return not quiet(int(u.i)))
			return l + ([] if boss.is_empty() or boss.dead else [[boss.p, {}]])
	return []

## The cells already ruled out narrow it down.
func _hint() -> String:
	var open_n := cells.filter(func(c): return not c.open and not c.checked and str(c.kind) != "").size()
	if told.has("log"):
		return ": the watch post's log says %s" % str(told.log)
	return ": %d cells to look in. The watch post keeps a log" % open_n

# -------------------------------------------------------------------- light

func light_mood() -> String:
	if not lights:
		return "hulk_dark"
	return "lockdown" if alarm else "hulk"

func lamp_light(i: int, p: Vector2) -> Array:
	var x := fx(floori(p.x / T))
	if not lights:
		return [InteriorLight.RED, 0.3, 2.6] if i % 3 == 0 else []
	if alarm and i % 2 == 0:
		return [InteriorLight.RED, 0.85, 3.6]
	if x < aft_x():
		return [Color(1.0, 0.62, 0.3), 0.85, 3.6]
	if x > fore_x():
		return [Color(0.62, 0.86, 1.0), 0.8, 3.8]
	if absf(p.y / T - mid) < 5.0:
		return [Color(0.86, 0.95, 0.82), 0.8, 3.8] if i % 5 != 3 else [Color(0.86, 0.95, 0.82), 0.25, 2.6]
	return [Color(0.98, 0.86, 0.56), 0.72, 3.4] if i % 4 != 1 else [Color(0.66, 0.9, 0.72), 0.5, 3.0]

func paint_light(lm):
	lm.pool(hatch, T * 3.4, Color(1.0, 0.55, 0.25), 0.9)
	lm.pool(at(ex + 2.5, mid - 3.2), T * 4.0, Color(1.0, 0.55, 0.2), 0.8)
	lm.pool(tower_p, T * 5.0, Color(0.4, 0.8, 1.0), 0.7 if watch_on else 0.1)
	if lights:
		lm.pool(at(bx + 0.5, mid + 1.6), T * 4.4, Color(0.45, 0.85, 1.0), 0.8)
	for p in fires:
		lm.pool(p, T * 3.4, Color(1.0, 0.55, 0.2), 0.9)

# --------------------------------------------------------------------- draw

func draw_room(v):
	super(v)
	var z0 := Color(0, 0, 0, 1)
	for c in cells:
		if not visible_at(c.p, 80.0):
			continue
		var p := Vector2(float(c.x), float(c.y))
		v.put("vx_ph_bars_open" if c.open else "vx_ph_bars", p, 0.0, 1.0, z0, 0.0, p.y)
		if str(c.kind) != "":
			var who: Dictionary = c.who
			if life != null and not c.get("asleep", false) and life.draw_cell(v, c):
				continue
			v.begin_group()
			var to: float = ((player.p as Vector2) - (c.at as Vector2)).angle()
			var near_you: bool = (player.p as Vector2).distance_to(c.at) < 110.0
			var down: bool = c.get("asleep", false)
			Folk3.draw(v, who, c.at, to if near_you else float(c.face), 0.0, float(c.at.y) + 0.1, 0.0, false, "" if down else Folk3.doing(who, "talk" if near_you else "wait", t), "sit" if down else "")
			v.end_group()
	if not doc.is_empty() and visible_at(doc.p, 80.0):
		CrewLook.draw(v, doc.mate, doc.p, float(doc.face), 0.0, float(doc.p.y) + 0.2, {"arms": Folk3.doing(CrewLook.who(doc.mate), "work", t), "sit": true, "t": t})
		v.add_light(doc.p + Vector2(0, 10), 44.0, 120.0, Color(1.0, 0.95, 0.82), 1.3)
	for w in wings:
		if not w.shut:
			continue
		for m in w.mouths:
			var p: Vector2 = (m.r as Rect2).get_center()
			if not visible_at(p, 80.0):
				continue
			if m.out.x == 0.0:
				v.put("vx_ph_bars", p, 0.0, 1.0, z0, 0.0, p.y)
				continue
			for k in range(-2, 3):
				v.put("vx_ph_gate", p + Vector2(0, k * T), 0.0, 1.0, z0, 0.0, p.y + k * T + 8.0)
	for k in range(gates.size()):
		var q: Dictionary = gates[k]
		var gp: Vector2 = (q.r as Rect2).get_center()
		if not visible_at(gp, 130.0):
			continue
		var f := float(gate_k[k])
		for y in range(int(q.y), int(q.y) + int(q.n)):
			var p := Vector2(float(q.x), (y + 0.5) * T)
			if f > 0.02:
				v.put("vx_ph_gate", p, 0.0, 1.0, z0, lerpf(44.0, 0.0, f * f), p.y + 8.0)
		if q.down:
			v.add_light(gp + Vector2(0, -60), 34.0, 80.0, Color(1.0, 0.25, 0.15), 0.6 + 0.4 * sin(t * 6.0))
	if visible_at(tower_p, 140.0):
		v.put("vx_ph_tower", tower_p, 0.0, 1.0, z0, 0.0, tower_p.y + 26.0)
		var a := t * 0.4
		if watching() and not eyes.is_empty():
			a = ((eyes[1].p as Vector2) - tower_p).angle()
		v.put("vx_ph_eye", tower_p, a, 1.0, z0, 86.0, tower_p.y + 27.0)
	for u in uses:
		if str(u.k) == "breaker" and visible_at(u.at, 60.0):
			v.put("vx_ph_breaker" if watch_on else "vx_ph_breaker_off", u.at, 0.0, 1.0, z0, 0.0, u.at.y + 6.0)
	for p in fires:
		if visible_at(p, 60.0):
			v.add_light(p, 24.0, 90.0, Color(1.0, 0.55, 0.2), 0.8 + 0.25 * sin(t * 11.0 + p.x))
	if watching():
		for eye in eyes:
			if visible_at(eye.p, 90.0):
				v.add_light(eye.p, 30.0, 112.0, Color(0.95, 0.98, 1.0).lerp(Color(1.0, 0.5, 0.35), clampf(float(eye.seen), 0.0, 1.0)), 1.8)

func draw_fx():
	if watching():
		for eye in eyes:
			if not visible_at(eye.p, 90.0):
				continue
			var col := Color(0.9, 0.96, 1.0).lerp(Color(1.0, 0.4, 0.3), clampf(float(eye.seen), 0.0, 1.0))
			var b := up_at(eye.p, 0.0)
			fx_node.draw_circle(b, POOL_R, Color(col, 0.1))
			fx_node.draw_circle(b, POOL_R * 0.66, Color(col, 0.1))
			fx_node.draw_arc(b, POOL_R, 0.0, TAU, 40, Color(col, 0.35), 1.2)
	super()

func mood_line() -> String:
	if riot():
		return "the ship knows you're here" if alarm else "riot"
	return super() + ("" if not watching() else "  ·  the watch post is looking")
