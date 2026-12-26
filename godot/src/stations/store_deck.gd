extends "res://src/stations/deep_site.gd"
## The storage deck of a lawful station, on foot (scene mode "store", crime
## release 2, Dec 2026). You rob it: get in, open the loading lock, have your
## robots carry the goods out, and be gone before the patrols come down.
## careers/station_raid.gd says what is in store and what it costs you.
##
##   in quietly   the maintenance hatch, far from everything (m.way "hatch"):
##                nobody knows, but your robots can't get in until the loading
##                lock is open, and that is done from the dock office
##   in by force  the loading lock itself, blown (m.way "lock"): robots from the
##                first second, and the alarm with them
##
##   guards       see in cones (warbase_raid.gd); they notice your robots too
##   dock hands   unarmed: one who sees you runs for an alarm post. Aim at them
##                or walk up to them and they sit down and keep quiet
##   alarm        a crime, once. The first patrol comes up in the goods lift after
##                m.store.eta seconds, and another every WAVE_GAP after it
##   cage         the station's valuables and what it has seized: opened from the
##                office, or cut open where you stand (slow, and it is heard)
##   crane        carries a whole container to the lock: a lot at once, and loud
##   breaker      the lights go for DARK_T seconds, and everyone sees less far
##
## Two decks (`m.map`): the long store, and the drum (a ring round the goods
## lift). The same station has the same deck every time (m.lay), mirrored for
## half of them; people and goods change. Colours are the owner's.
## Models: art/voxel/pipeline/store_deck.py (vx_sto_*).

const HI := 30.0                 # the office stands this high over the floor
const WALL_LO := 10.5
const DARK_T := 40.0
const WAVE_GAP := 24.0
const WAVES_MAX := 6             # patrol men on their feet at a time
const HAND_R := 190.0            # how far a dock hand looks
const HAND_T := 1.3              # s before they are sure
const CALL_T := 1.6              # s at the alarm post
const AIM_R := 170.0
const HEAR_CRANE := 430.0
const BOT_R := 210.0             # a guard notices a robot from here
const STACKS := 18
const BOX := Vector2(94, 40)
const SLOTS := [48, 49, 50, 51]  # containers are painted in their owners' colours
const PAINTS := ["#8d4a35", "#3f6472", "#8a7a3c", "#5d6a4a", "#7a4660", "#46506a"]

const PLACES := ["The pump room", "The service way", "The long store", "The container yard", "The loading lock", "The dock office", "The cold store", "The bonded cage", "The guard room", "The goods lift"]
enum {PUMP, WAY, STORE, YARD, LOCK, OFFICE, COLD, CAGE, GUARD, LIFT}

## rooms: [place, floor, x0, y0, x1, y1, corner] in tiles, drawn in order.
const DECKS := [
	{"w": 84, "h": 60,
		"rooms": [
			[WAY, "grate", 16, 52, 64, 54, 0], [WAY, "grate", 23, 46, 25, 52, 0], [WAY, "grate", 45, 46, 47, 52, 0], [WAY, "grate", 62, 47, 64, 54, 0],
			[PUMP, "floor", 5, 48, 16, 58, 3],
			[YARD, "floor", 22, 9, 59, 26, 3], [YARD, "floor", 11, 16, 23, 25, 2], [OFFICE, "office", 11, 9, 22, 16, 0],
			[LOCK, "bay", 36, 5, 44, 9, 0],
			[STORE, "floor", 15, 31, 58, 47, 2], [STORE, "floor", 26, 26, 31, 31, 0], [STORE, "floor", 47, 26, 52, 31, 0],
			[COLD, "cold", 3, 30, 13, 45, 3], [COLD, "cold", 12, 35, 15, 38, 0],
			[CAGE, "bay", 58, 34, 70, 47, 2],
			[GUARD, "office", 64, 9, 76, 20, 2], [GUARD, "floor", 58, 13, 65, 16, 0],
			[LIFT, "floor", 62, 24, 73, 30, 1], [LIFT, "floor", 57, 22, 64, 26, 0]],
		"stair": [15, 16, 20], "lock": Rect2(36, 9, 8, 0), "hatch": Vector2(9, 53), "desk": Vector2(16.5, 11.4), "lift": Vector2(67.5, 24.7),
		"fence": [[58, 34, 47]], "gate": 39, "grille": [62, 47, 2],
		"racks": [[18, 34.8, 1], [22, 34.8, 1], [32, 34.8, 1], [36, 34.8, 1], [40, 34.8, 1], [51, 34.8, 1], [19, 39.3, 1], [28, 39.3, 1], [32, 39.3, 1], [36, 39.3, 1], [46, 39.3, 1], [50, 39.3, 1], [18, 43.8, 1], [29, 43.8, 1], [33, 43.8, 1], [37, 43.8, 1], [50, 43.8, 1]],
		"boxes": [Vector2(28.5, 13.4), Vector2(28.0, 17.4), Vector2(33.4, 21.6), Vector2(49.6, 13.0), Vector2(51.6, 17.2), Vector2(47.6, 21.8), Vector2(54.2, 21.2)],
		"crane": Rect2(24, 11, 33, 13), "panel": Vector2(41.5, 23.6), "breaker": Vector2(55.5, 51.6),
		"calls": [Vector2(24.4, 20.6), Vector2(56.6, 12.6), Vector2(27.4, 32.4), Vector2(55.4, 32.4)],
		"lanes": [[Vector2(40, 9), Vector2(40, 24)], [Vector2(22, 24), Vector2(58, 24)], [Vector2(28.5, 24), Vector2(28.5, 46)], [Vector2(49.5, 24), Vector2(49.5, 33)], [Vector2(16, 32.5), Vector2(57, 32.5)], [Vector2(44.5, 33), Vector2(44.5, 46)], [Vector2(24.5, 33), Vector2(24.5, 46)], [Vector2(55.4, 33), Vector2(55.4, 46)], [Vector2(55, 40), Vector2(64, 40)]],
		"paint": [[24, 24, 57, 24], [16, 32, 57, 32]]},
	{"w": 90, "h": 78,
		"ring": [Vector2(43, 41), Vector2(26, 23), Vector2(9, 8)],
		"rooms": [
			[WAY, "grate", 8, 46, 10, 74, 0], [WAY, "grate", 8, 72, 60, 74, 0], [WAY, "grate", 41, 63, 43, 73, 0], [WAY, "grate", 58, 72, 82, 74, 0], [WAY, "grate", 80, 49, 82, 74, 0],
			[PUMP, "floor", 3, 35, 14, 47, 3], [WAY, "grate", 13, 40, 19, 42, 0],
			[LOCK, "bay", 39, 14, 47, 18, 0], [YARD, "floor", 37, 18, 49, 22, 0],
			[COLD, "cold", 13, 55, 23, 67, 3], [COLD, "cold", 22, 56, 28, 59, 0], [WAY, "grate", 17, 66, 19, 73, 0],
			[CAGE, "bay", 72, 35, 84, 49, 3], [STORE, "floor", 66, 40, 72, 44, 0],
			[YARD, "floor", 59, 27, 74, 32, 1], [OFFICE, "office", 63, 14, 76, 22, 0], [YARD, "floor", 65, 22, 74, 28, 0],
			[GUARD, "office", 62, 56, 75, 67, 3], [GUARD, "floor", 55, 57, 63, 60, 0]],
		"stair": [68, 22, 26], "lock": Rect2(39, 18, 8, 0), "hatch": Vector2(7, 39), "desk": Vector2(69.5, 16.4), "lift": Vector2(43, 49.9),
		"fence": [[72, 40, 44]], "gate": 41, "grille": [80, 49, 2],
		"racks": [[31, 38, 0], [26, 38, 0], [21.4, 40.5, 0], [27, 47, 0], [31, 47, 0], [23.4, 48, 0], [55, 37, 0], [60, 36, 0], [64.6, 36.2, 0], [55, 46, 0], [59.4, 47, 0], [63.6, 47.4, 0], [30, 56.8, 1], [34, 56.8, 1], [46, 56.4, 1], [50, 56.4, 1], [33, 60.6, 1], [48, 60.4, 1]],
		"boxes": [Vector2(31, 25.6), Vector2(30, 30.0), Vector2(36.4, 28.6), Vector2(54.6, 25.0), Vector2(55.4, 29.4), Vector2(49.4, 28.4)],
		"crane": Rect2(27, 21, 32, 10), "panel": Vector2(46.5, 32.2), "breaker": Vector2(50.5, 71.6),
		"calls": [Vector2(35.4, 22.4), Vector2(51.8, 22.6), Vector2(24.0, 35.0), Vector2(62.0, 41.4), Vector2(38.6, 59.6)],
		"lanes": [[Vector2(43, 14), Vector2(43, 31)], [Vector2(28, 33), Vector2(58, 33)], [Vector2(28.6, 33), Vector2(28.6, 53)], [Vector2(57.4, 33), Vector2(57.4, 54)], [Vector2(28.6, 53), Vector2(57.4, 53)], [Vector2(18, 41), Vector2(30, 43)], [Vector2(57, 42), Vector2(78, 42)], [Vector2(43, 50), Vector2(43, 62)], [Vector2(56, 30), Vector2(72, 30)], [Vector2(26, 57), Vector2(30, 53)], [Vector2(56, 58), Vector2(54, 53)]],
		"paint": [[34, 33, 52, 33], [33, 53, 53, 53]]}]

## who stands where: guards, and dock hands
const GUARDS := {YARD: 2, STORE: 2, OFFICE: 1, COLD: 1, CAGE: 1, GUARD: 1}
const HANDS := {YARD: 2, STORE: 2, COLD: 1}

var dk: Dictionary
var lay := 0
var office_door := {}
var boxes: Array = []            # {p, r, k, n, slot, st: "" | "up" | "gone"}
var hands: Array = []            # dock hands (see _hands)
var calls: Array = []            # the alarm posts
var racks: Array = []
var lift_p := Vector2.ZERO
var lift_t := 0.0                # the gate stands open this long
var lock_r := Rect2()
var lock_on := false             # the loading lock is open
var lock_u := 0.0                # how far, for the eye
var gate_r := Rect2()
var gate_on := false
var grille_r := Rect2()
var grille_on := false
var dark_t := 0.0
var clock := -1.0                # s until the first patrol
var waves := 0
var crane := {"p": Vector2.ZERO, "h": 1.0, "st": "", "box": -1, "t": 0.0, "home": Vector2.ZERO}
var asked := {}
var stage_p := Vector2.ZERO

func theme_name() -> String:
	return "store"

func site_theme() -> String:
	return "store"

func store() -> Dictionary:
	return mission.get("store", {})

func by_force() -> bool:
	return str(mission.get("way", "hatch")) == "lock"

func dice(k: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([lay, k])
	return r

# -------------------------------------------------------------------- build

func generate():
	read_city()
	air = Color(0.12, 0.1, 0.09)
	dk = DECKS[1 if second() else 0]
	lay = int(mission.get("lay", mission.seed))
	side = "concord"
	mw = dk.w
	mh = dk.h
	flip = lay % 2 == 1
	bs = {"name": "the hatch", "hall": str(store().get("hall", "#5d6f86")), "theme": "store", "posts": []}
	vox.set_tint(RUST_SLOT, Color(str(bs.hall)))
	gr = Grid.new(mw, mh)
	names = PLACES.duplicate()
	_plan()
	_mass()
	settle(names)
	for i in range(names.size()):
		bs.posts.append([names[i], 0])
	start_room = PUMP
	goal_room = CAGE
	hatch = at(dk.hatch.x, dk.hatch.y)
	lift_p = at(dk.lift.x, dk.lift.y)
	from = lift_p + Vector2(0, 40)
	from_room = LIFT
	lock_r = Rect2(at(dk.lock.position.x, dk.lock.position.y), Vector2.ZERO).expand(at(dk.lock.end.x, dk.lock.position.y)).grow_individual(0, 5, 0, 5)
	way_out = [{"k": "hatch", "p": hatch, "name": "the hatch", "go": "Leave"}, {"k": "lock", "p": lock_r.get_center() + Vector2(0, -44), "name": "the loading lock", "go": "Leave", "shut": not by_force()}]
	exit_p = way_out[1].p if by_force() else hatch
	player.p = exit_p + (Vector2(0, 14) if by_force() else Vector2(-32 if flip else 32, 6))
	for l in dk.lanes:
		lanes.append([at(l[0].x, l[0].y), at(l[1].x, l[1].y)])
	rng.seed = hash([lay, "deck"])
	_floor()
	_shell()
	_edges_up()
	_lock()
	_office()
	_cage()
	_racks()
	_containers()
	_dress()
	rng.seed = int(mission.seed)
	objective = {"kind": "store", "p": at(dk.desk.x, dk.desk.y), "done": false, "taken": false}
	_hands()
	_people()

func _plan():
	if dk.has("ring"):
		var c: Vector2 = dk.ring[0]
		var out: Vector2 = dk.ring[1]
		var core: Vector2 = dk.ring[2]
		for y in range(floori(c.y - out.y), ceili(c.y + out.y) + 1):
			for x in range(floori(c.x - out.x), ceili(c.x + out.x) + 1):
				var q := Vector2(x + 0.5, y + 0.5) - c
				if (q / out).length() > 1.0 or (q / core).length() < 1.0:
					continue
				var u := absf(q.x) / out.x - absf(q.y) / out.y      # 0 on the diagonals
				var d := (q / out).length()
				if absf(u) < 0.045 and (d > 0.8 or d < 0.5):
					continue                          # a rib of wall between the quarters
				var nm: String = names[YARD] if u < 0.0 and q.y < 0.0 else names[STORE]
				if q.y > core.y - 2.0 and absf(q.x) < 5.0 and q.y < core.y + 4.0:
					nm = names[LIFT]
				gr.put(fx(x), y, 0.0, "floor", nm)
		for y in range(ceili(c.y - core.y), floori(c.y + core.y)):
			for x in range(ceili(c.x - core.x), floori(c.x + core.x)):
				mass[Vector2i(fx(x), y)] = true
	for r in dk.rooms:
		var x0: int = r[2]
		var y0: int = r[3]
		var x1: int = r[4]
		var y1: int = r[5]
		for y in range(y0, y1):
			for x in range(x0, x1):
				if mini(x - x0, x1 - 1 - x) + mini(y - y0, y1 - 1 - y) >= int(r[6]):
					gr.put(fx(x), y, HI if int(r[0]) == OFFICE else 0.0, str(r[1]), names[int(r[0])])
	for l in dk.paint:
		for x in range(l[0], l[2] + 1):
			if gr.at(fx(x), l[1]) == Grid.FLOOR and gr.model(fx(x), l[1]) == "floor":
				gr.tile[int(l[1]) * mw + fx(x)] = "lane"
	var s: Array = dk.stair
	stair_run(fx(s[0], 2), s[1], s[2], HI, 0.0)
	for y in range(s[1], s[2]):
		for x in range(2):
			gr.room[y * mw + fx(s[0], 2) + x] = names[YARD]

## Everything within reach of a floor is station; the lock looks out.
func _mass():
	var r := 4
	for y in range(mh):
		for x in range(mw):
			if gr.at(x, y) != Grid.VOID:
				mass.erase(Vector2i(x, y))
				continue
			var hit := false
			for v in range(-r, r + 1):
				for u in range(-r, r + 1):
					if not hit and absi(u) + absi(v) <= r + 1 and gr.at(x + u, y + v) != Grid.VOID:
						hit = true
			if hit and not (y < int(dk.lock.position.y) - 3 and _in_mouth(x)):
				mass[Vector2i(x, y)] = true

func _in_mouth(x: int) -> bool:
	var x0 := fx(x)
	return x0 >= int(dk.lock.position.x) - 1 and x0 < int(dk.lock.end.x) + 1

func _floor():
	var n := {"floor": [6, 17], "lane": [2, 40], "grate": [2, 16], "cold": [2, 34], "office": [2, 14], "bay": [2, 0]}
	for q in tiles:
		var nm: String = gr.model(q.x, q.y)
		if not n.has(nm):
			continue
		var z: float = gr.za[q.y * mw + q.x]
		var md_: String = pick("vx_sto_" + nm, int(n[nm][0]), q.x, q.y, int(n[nm][1]))
		if nm == "bay" and gr.place(q.x, q.y) == names[LOCK] and q.y == int(dk.lock.position.y) - 1:
			md_ = "vx_sto_bay_v2"
		statics.append([md_, (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, z - 1.5, -10000.0 + z * 10.0 + q.y * T])

## The walls: tall where you see their face, low where they would hide a floor.
func _shell():
	for q: Vector2i in mass:
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		var hides: bool = gr.at(q.x, q.y - 1) != Grid.VOID or gr.at(q.x, q.y - 2) != Grid.VOID
		var by := false
		for y in range(-1, 2):
			for x in range(-1, 2):
				by = by or gr.at(q.x + x, q.y + y) != Grid.VOID
		var z0: float = gr.za[(q.y + 1) * mw + q.x] if gr.at(q.x, q.y + 1) != Grid.VOID else 0.0
		if by:
			props.append([pick("vx_sto_wall_low", 3, q.x, q.y, 34) if hides else pick("vx_sto_wall", 6, q.x, q.y, 46), c, 0.0, RUST_SLOT, z0 - floor_rise(c), c.y + T * 0.4])
		else:
			statics.append([pick("vx_sto_roof", 4, q.x, q.y, 16), c, 0.0, RUST_SLOT, WALL_LO if hides else 34.5, -5000.0 + c.y + (400.0 if not hides else 0.0)])
		if not full(q.x, q.y + 1):
			hang(q, WALL_LO if hides else 34.5, "")

func hang(q: Vector2i, z: float, _f: String):
	var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
	for k in range(FACES):
		statics.append([pick("vx_ph_side", 3, q.x, q.y + k * 31, 30), c + Vector2(0, T * 0.5 - 3.0), 0.0, RUST_SLOT, z - FACE_H * (k + 1), -20000.0 + c.y - k])

## The office stands over the yard: a wall under its edge, railings on it, and
## nobody steps off the side of a stair.
func _edges_up():
	for e in gr.edges():
		var q := Vector2i(e[0], e[1])
		var d: int = e[2]
		var nb: Vector2i = q + Grid.DIRS[d]
		var c := (Vector2(q) + Vector2(0.5, 0.5)) * T
		if d == Grid.S and float(e[3]) > 1.0 and not no_edge.has(q):
			stand(pick("vx_sto_under", 2, q.x, q.y, 40), c + Vector2(0, T * 0.5 - 2.0), 0.0, c.y + T * 0.5 - 1.0)
		if gr.at(nb.x, nb.y) == Grid.VOID or float(e[4]) == INF:
			continue
		var r: Rect2 = [Rect2(q.x * T, q.y * T - 2.5, T, 5.0), Rect2((q.x + 1) * T - 2.5, q.y * T, 5.0, T), Rect2(q.x * T, (q.y + 1) * T - 2.5, T, 5.0), Rect2(q.x * T - 2.5, q.y * T, 5.0, T)][d]
		covers.append(r)
		bars.append(r)
		if float(e[4]) < 0.0 or no_edge.has(q):
			if no_edge.has(q) and d in [Grid.E, Grid.W] and float(e[4]) > 0.0:
				stand("vx_rn_rail_w", c + Vector2((1.0 if d == Grid.E else -1.0) * (T * 0.5 - 1.0), 0), float(e[3]) - 4.0, c.y)
			continue
		match d:
			Grid.S:
				stand("vx_rn_rail_s", c + Vector2(0, T * 0.5 - 1.0), HI, c.y + T * 0.5 + 1.0)
			Grid.N:
				stand("vx_rn_rail_n", c + Vector2(0, -T * 0.5 + 1.0), HI, c.y - T * 0.5 - 2.0)
			_:
				stand("vx_rn_rail_w", c + Vector2((1.0 if d == Grid.E else -1.0) * (T * 0.5 - 1.0), 0), HI, c.y)

func _haze_mesh() -> Array:
	return [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]

func _lock():
	statics.append(["vx_sto_hatch", hatch, 0.0, RUST_SLOT, 0.4, -8200.0])
	var c := lock_r.get_center()
	stand("vx_sto_collar", c + Vector2(0, -78), 0.0, c.y - 90.0)
	covers.append(Rect2(c + Vector2(-96, -100), Vector2(192, 22)))
	bars.append(covers.back())
	if by_force():
		lock_on = true
		lock_u = 3.0
	else:
		covers.append(lock_r)
		bars.append(lock_r)
		solids.append(lock_r)
	lanes.append([c + Vector2(-60, 40), c + Vector2(60, 40)])

func _office():
	var c := at(dk.desk.x, dk.desk.y)
	props.append(["vx_sto_desk", c, 0.0, RUST_SLOT, 0.0, c.y + 8.0])
	covers.append(Rect2(c + Vector2(-52, -12), Vector2(104, 22)))
	stand("vx_sto_board", c + Vector2(0, -42), HI, c.y - 40.0)
	lanes.append([c + Vector2(-50, 26), c + Vector2(50, 26)])
	use("open", c + Vector2(24, 24), 2.2, "Open the loading lock", "Opening the loading lock", {"mark": not by_force(), "shut": by_force()})
	use("cage", c + Vector2(-24, 24), 2.2, "Unlock the bonded cage", "Unlocking the bonded cage")
	var b := at(dk.breaker.x, dk.breaker.y)
	props.append(["vx_ph_breaker", b + Vector2(0, -4), 0.0, RUST_SLOT, 0.0, b.y - 4.0])
	use("breaker", b + Vector2(0, 14), 1.4, "Pull the breaker: lights out", "Pulling the breaker", {"at": b})
	for q in dk.calls:
		var p := at(q.x, q.y)
		calls.append(p)
		covers.append(Rect2(p - Vector2(6, 5), Vector2(12, 10)))
		lanes.append([p, p + Vector2(0, 20)])
	stand("vx_sto_lift", lift_p, 0.0, lift_p.y + 4.0)
	solids.append(Rect2(lift_p - Vector2(60, 12), Vector2(120, 16)))
	lanes.append([lift_p + Vector2(-50, 24), lift_p + Vector2(50, 24)])

func _cage():
	for l in dk.fence:
		var x := at(l[0], 0).x
		for y in range(l[1], l[2]):
			if y == int(dk.gate) or y == int(dk.gate) + 1:
				continue
			var p := Vector2(x, (y + 0.5) * T)
			props.append(["vx_sto_fence", p, PI * 0.5, RUST_SLOT, 0.0, p.y + 2.0])
			var r := Rect2(x - 3.0, y * T, 6.0, T)
			covers.append(r)
			bars.append(r)
		for y in [dk.gate, int(dk.gate) + 2]:
			props.append(["vx_sto_fence_post", Vector2(x, y * T), 0.0, RUST_SLOT, 0.0, y * T + 3.0])
		gate_r = Rect2(x - 3.0, int(dk.gate) * T, 6.0, 2 * T)
	covers.append(gate_r)
	bars.append(gate_r)
	var g_p := gate_r.get_center()
	use("cut", g_p + Vector2(22 if flip else -22, 0), 7.0, "Cut the cage open (they will hear it)", "Cutting the lock", {"gate": true})
	var gl: Array = dk.grille
	grille_r = Rect2(Vector2(fx(gl[0], gl[2]) * T, gl[1] * T - 3.0), Vector2(gl[2] * T, 6.0))
	covers.append(grille_r)
	bars.append(grille_r)
	use("cut", grille_r.get_center() + Vector2(0, 22), 5.0, "Unscrew the grille", "Unscrewing the grille", {"gate": false})
	lanes.append([g_p + Vector2(-60, 0), g_p + Vector2(60, 0)])
	lanes.append([grille_r.get_center(), grille_r.get_center() + Vector2(0, -40)])

## Full shelves in a station that has plenty, bare ones where it runs short.
func _racks():
	var fill := float(store().get("full", 0.7))
	var r := dice("racks")
	for q in dk.racks:
		var p := at(q[0] + (2.0 if int(q[2]) == 1 else 0.5), q[1])
		var sz := Vector2(97, 22) if int(q[2]) == 1 else Vector2(24, 97)
		var k := clampi(roundi(fill * 3.0 + r.randf_range(-0.9, 0.7)), 0, 3)
		props.append(["vx_sto_rack_%d" % k, p, 0.0 if int(q[2]) == 1 else PI * 0.5, RUST_SLOT, 0.0, p.y + sz.y * 0.5 - 4.0])
		var box := Rect2(p - sz * 0.5, sz)
		solids.append(box)
		racks.append(box)

func _containers():
	var r := dice("boxes")
	for i in range(SLOTS.size()):
		vox.set_tint(SLOTS[i], Color(str(bs.hall)).lerp(Color("#7d776c"), 0.35) if i == 0 else Color(PAINTS[(r.randi() + i) % PAINTS.size()]))
	var lots: Array = store().get("boxes", [])
	var order: Array = range(dk.boxes.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var o = order[i]
		order[i] = order[j]
		order[j] = o
	for i in range(dk.boxes.size()):
		var v: Vector2 = dk.boxes[i]
		var p := at(v.x, v.y) + Vector2(r.randf_range(-8, 8), r.randf_range(-3, 3))
		var box := Rect2(p - BOX * 0.5, BOX)
		solids.append(box)
		var at_ := order.find(i)
		var lot: Array = lots[at_] if at_ < lots.size() else ["", 0]
		boxes.append({"p": p, "r": box, "k": str(lot[0]), "n": int(lot[1]), "slot": SLOTS[r.randi() % SLOTS.size()], "st": "", "a": 0.0 if r.randf() < 0.5 else PI, "z": 0.0})
	var cr: Rect2 = dk.crane
	crane.home = at(cr.get_center().x, cr.position.y + 1.5)
	crane.p = crane.home
	for x in [cr.position.x, cr.end.x]:
		for y in [cr.position.y, cr.end.y]:
			var p := at(x, y)
			stand("vx_sto_leg", p, 0.0, p.y + 6.0)
			solids.append(Rect2(p - Vector2(8, 9), Vector2(16, 18)))
	var pn := at(dk.panel.x, dk.panel.y)
	props.append(["vx_sto_scale", pn + Vector2(0, -20), 0.0, RUST_SLOT, 0.0, pn.y - 12.0])
	covers.append(Rect2(pn + Vector2(-22, -36), Vector2(44, 32)))
	use("crane", pn + Vector2(0, 10), 1.6, "Crane: lift a container to the lock (loud)", "Setting the crane")

func _dress():
	for l in [[COLD, "chill_1", Vector2(70, 22), 3 if not second() else 3], [COLD, "chill_0", Vector2(70, 22), 1]]:
		for k in range(l[3]):
			if back("vx_sto_" + l[1], l[0], 0.12 + 0.33 * k, l[2]) == Vector2.INF:
				scatter("vx_sto_" + l[1], l[0], 1, l[2], true)
	scatter("vx_sto_fan", COLD, 1, Vector2(66, 22), true)
	scatter("vx_sto_chill_1", COLD, 2, Vector2(70, 22), true)
	for k in range(3):
		if back("vx_sto_strong", CAGE, 0.1 + 0.3 * k, Vector2(70, 22)) == Vector2.INF:
			scatter("vx_sto_strong", CAGE, 1, Vector2(70, 22), true)
	scatter("vx_sto_strong", CAGE, 2, Vector2(70, 22), true)
	for l in [[YARD, "truck", Vector2(56, 34), 1], [YARD, "tea", Vector2(52, 36), 1], [YARD, "jack", Vector2(44, 20), 1], [YARD, "pallets", Vector2(34, 30), 2], [YARD, "sacks", Vector2(42, 30), 2], [YARD, "drums", Vector2(38, 30), 2],
			[STORE, "bench", Vector2(70, 22), 1], [STORE, "truck", Vector2(56, 34), 1], [STORE, "jack", Vector2(44, 20), 2], [STORE, "pallets", Vector2(34, 30), 3], [STORE, "sacks", Vector2(42, 30), 3], [STORE, "drums", Vector2(38, 30), 2],
			[PUMP, "drums", Vector2(38, 30), 2], [PUMP, "pallets", Vector2(34, 30), 1], [COLD, "jack", Vector2(44, 20), 1], [LIFT, "pallets", Vector2(34, 30), 1], [GUARD, "tea", Vector2(52, 36), 1], [GUARD, "bench", Vector2(70, 22), 1], [CAGE, "scale", Vector2(44, 34), 1]]:
		scatter("vx_sto_" + l[1], l[0], l[3], l[2])
	for i in [PUMP, GUARD, OFFICE]:
		chest(i)
	for l in [[YARD, 4], [STORE, 4], [PUMP, 1]]:
		for p in scatter("vx_sto_lamp", l[0], l[1], Vector2(14, 12)):
			lamps.append(p + Vector2(0, 8))
	# strip lights, every few tiles
	for i in [STORE, YARD, COLD, GUARD, LIFT, CAGE, OFFICE, PUMP]:
		var r: Rect2i = rooms[i]
		for y in range(r.position.y + 2, r.end.y, 6):
			for x in range(r.position.x + 3, r.end.x, 7):
				if gr.place(x, y) == str(names[i]):
					lamps.append((Vector2(x, y) + Vector2(0.5, 0.5)) * T)
	for q in tiles:
		if gr.model(q.x, q.y) == "grate" and (q.x + q.y * 3) % 11 == 0:
			lamps.append((Vector2(q) + Vector2(0.5, 0.5)) * T)

# ------------------------------------------------------------------- goods

## The lots stand where they belong: on the floor of the store and the yard, in
## the cold store, in the cage.
func gen_cargo():
	var m := mission
	if not m.has("stash_n"):
		m.stash_n = SiteRob.left(self)
	var tot := {"floor": [STORE, YARD], "cold": [COLD], "cage": [CAGE]}
	for part in tot:
		var lots: Dictionary = store().get(part, {})
		var n := 0
		for k in lots:
			n += int(lots[k])
		if n <= 0:
			continue
		var most := {"floor": STACKS - 6, "cold": 4, "cage": 5}[part] as int
		var per := maxi(int(g.ship.CELL_UNITS) * 2, ceili(float(n) / float(maxi(1, most - lots.size() + 1))))
		var spots := _spots(tot[part], most)
		var i := 0
		for k in lots:
			var left := int(lots[k])
			while left > 0 and i < spots.size():
				var u := left if i == spots.size() - 1 else mini(per, left)
				left -= u
				var cu := int(g.ship.CELL_UNITS)
				var p: Vector2 = spots[i]
				i += 1
				cargo.append({"i": -1, "p": p, "k": "cargo:" + str(k), "n": u, "size": "1x1" if u <= cu else ("1x2" if u <= cu * 2 else "2x2"), "tagged": false, "gone": false, "stash": str(k)})
				covers.append(Rect2(p - Vector2(9, 7), Vector2(18, 14)))

func _spots(where: Array, n: int) -> Array:
	var out: Array = []
	for tries in range(n * 60):
		if out.size() >= n:
			break
		var i: int = where[0 if where.size() == 1 or tries % 3 < 2 else 1]
		var p := _in_place(i) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-5, 5))
		var sz := Vector2(26, 22)
		if not free_at(p, sz, str(names[i]), 13.0) or out.any(func(q): return (q as Vector2).distance_to(p) < T * 1.6):
			continue
		if uses.any(func(u): return (u.p as Vector2).distance_to(p) < 34.0) or blocked(p, 11.0):
			continue
		out.append(p)
	return out

func caught() -> bool:
	return alarm

func got() -> int:
	return SiteRob.got(self)

## Enough for whoever sent you; your own raid needs none.
func need() -> int:
	return 0 if bool(mission.get("own", false)) else SiteRob.need(self)

## Robots come and go by the loading lock.
func load_p() -> Vector2:
	return way_out[1].p

func tag_cargo(cg: Dictionary) -> bool:
	if not lock_on:
		g.notify("Your robots can't get in: open the loading lock from the dock office", Color("#ff8a4a"))
		return false
	return super(cg)

# ------------------------------------------------------------------ people

func _people():
	var more := int(store().get("guards", 0))
	for i in GUARDS:
		var n := int(GUARDS[i]) + (1 if i == STORE and more > 0 else 0) + (1 if i == YARD and more > 1 else 0) + (1 if i == CAGE and more > 2 else 0)
		post(n, i, "mix", 240.0)

func _hands():
	for i in HANDS:
		for k in range(int(HANDS[i])):
			for tries in range(60):
				var p := _in_place(i)
				if not blocked(p, 8.0) and p.distance_to(player.p) > 240.0:
					hands.append({"p": p, "to": p, "room": i, "st": "work", "wait": rng.randf_range(1.0, 4.0), "see": 0.0, "t": 0.0, "face": rng.randf() * TAU, "walk": 0.0, "v": Vector2.ZERO, "moving": false,
						"who": Folk3.make("dockhand", hash([int(mission.seed), "hand", hands.size()]))})
					break

func _hand_sees(h: Dictionary) -> bool:
	var d: Vector2 = player.p - (h.p as Vector2)
	var l := d.length()
	return l < HAND_R * (0.55 if dark_t > 0.0 else 1.0) and (l < 46.0 or absf(angle_difference(float(h.face), d.angle())) < CONE) and not tricks.hidden() and los(h.p, player.p)

func _hush(h: Dictionary):
	if str(h.st) == "sat":
		return
	h.st = "sat"
	h.moving = false
	g.notify("They sit down and keep quiet", Color("#8fe07a"))

func _step_hands(dt: float):
	for h in hands:
		h.moving = false
		var d: float = (h.p as Vector2).distance_to(player.p)
		if str(h.st) != "sat" and bool(player.aim) and d < AIM_R and absf(angle_difference(((h.p as Vector2) - (player.p as Vector2)).angle(), (aim as Vector2).angle())) < 0.3 and los(player.p, h.p):
			_hush(h)
			continue
		match str(h.st):
			"work":
				if t > GRACE and _hand_sees(h):
					h.see = float(h.see) + dt * clampf(110.0 / maxf(d, 20.0), 0.5, 3.0)
					h.face = turn(float(h.face), ((player.p as Vector2) - (h.p as Vector2)).angle(), dt, 5.0)
					if float(h.see) >= HAND_T or alarm:
						h.st = "sat" if alarm else "run"
						h.to = _nearest_call(h.p)
						if not alarm:
							g.audio.play("tick", Vector2.ZERO, -2.0)
							g.notify("A dock hand has seen you and is running for an alarm post: aim at them", Color("#ffb347"))
					continue
				h.see = maxf(0.0, float(h.see) - dt * 0.4)
				h.wait = float(h.wait) - dt
				if float(h.wait) <= 0.0:
					if (h.p as Vector2).distance_to(h.to) < 12.0:
						h.wait = rng.randf_range(2.0, 6.0)
						h.to = _in_place(int(h.room))
						if blocked(h.to, 8.0):
							h.to = h.p
					else:
						walk_path(h, h.to, 38.0, dt)
			"run":
				if alarm:
					h.st = "sat"
				elif (h.p as Vector2).distance_to(h.to) > 22.0:
					walk_path(h, h.to, 92.0, dt)
				else:
					h.t = float(h.t) + dt
					h.face = -PI * 0.5
					if float(h.t) >= CALL_T:
						raise_alarm()

func _nearest_call(p: Vector2) -> Vector2:
	var best := Vector2.INF
	for c in calls:
		var q: Vector2 = c + Vector2(0, 18)
		if best == Vector2.INF or q.distance_to(p) < best.distance_to(p):
			best = q
	return best

## A robot at work in front of a guard gives you away.
func _watch_bots(dt: float):
	if alarm:
		return
	for e in enemies:
		if e.dead or str(e.state) != "patrol" or e.get("surrendered", false):
			continue
		for b in bots:
			var d: Vector2 = (b.p as Vector2) - (e.p as Vector2)
			if (b.job as Dictionary).is_empty() or d.length() > BOT_R * (0.55 if dark_t > 0.0 else 1.0) or absf(angle_difference(float(e.face), d.angle())) > CONE or not los(e.p, b.p):
				continue
			e.notice = float(e.get("notice", 0.0)) + dt * 0.75
			if float(e.notice) >= 1.0:
				g.notify("A guard has seen your robots", Color("#ff6b4a"))
				raise_alarm()
				return
			break

# --------------------------------------------------------------- the alarm

func eta() -> float:
	return float(store().get("eta", 85.0))

func raise_alarm():
	if alarm:
		return
	_rouse()
	squads = 0
	clock = eta()
	mission.took = true
	SiteRob.step(self)
	g.combat.alert("The alarm is up. Patrols in %d seconds" % int(clock), Color("#ff6b4a"), true, "Alarm")
	relight()

func _step_patrols(dt: float):
	lift_t = maxf(0.0, lift_t - dt)
	if clock < 0.0:
		return
	var was := clock
	clock -= dt
	if waves == 0:
		for n in [30.0, 10.0]:
			if was > n and clock <= n:
				g.notify("Patrols in %d seconds" % int(n), Color("#ff6b4a"))
	if clock > 0.0:
		return
	clock = WAVE_GAP
	var up := enemies.filter(func(e): return not e.dead and e.get("wave", false)).size()
	waves += 1
	if up >= WAVES_MAX:
		return
	lift_t = 6.0
	g.audio.play("clamp", Vector2.ZERO)
	for k in range(mini(WAVES_MAX - up, 2 + int(tier_n() / 2) + (1 if waves > 2 else 0))):
		var e := spawn_enemy(clear_spot(from + Vector2(rng.randf_range(-44, 44), rng.randf_range(-6, 26))), LIFT, "" if k == 0 else _role())
		e.notice = 0.0
		e.wave = true
		e.state = "fight"
		e.hunt = true
	g.notify("A patrol is out of the goods lift" if waves == 1 else "Another patrol is up", Color("#ff6b4a"))

func _step_alarm(dt: float):
	if not alarm:
		super(dt)

func squad_line() -> String:
	return ""

func see_r() -> float:
	return super() * (0.55 if dark_t > 0.0 else 1.0)

# ------------------------------------------------------------------- uses

func can_use(u: Dictionary) -> bool:
	if str(u.k) == "crane":
		return str(crane.st) == "" and _next_box() >= 0
	if str(u.k) == "breaker":
		return dark_t <= 0.0
	return super(u)

func open_lock():
	if lock_on:
		return
	lock_on = true
	way_out[1].shut = false
	solids = solids.filter(func(r): return r != lock_r)
	unblock(lock_r)
	g.audio.play("clamp", Vector2.ZERO)
	for u in uses:
		if str(u.k) == "open":
			u.shut = true
			u.mark = false

func open_cage(cut := false):
	if gate_on:
		return
	gate_on = true
	unblock(gate_r)
	g.audio.play("clamp", Vector2.ZERO, -4.0)
	for u in uses:
		if str(u.k) == "cage" or str(u.k) == "cut" and bool(u.gate):
			u.shut = true
	if cut:
		_noise(gate_r.get_center(), 300.0)

## Whoever is within r comes to look, and if anyone does the alarm is up.
func _noise(p: Vector2, r: float) -> bool:
	if alarm:
		return true
	if not enemies.any(func(e): return not e.dead and not e.get("surrendered", false) and (e.p as Vector2).distance_to(p) < r):
		return false
	raise_alarm()
	return true

func used(u: Dictionary):
	match str(u.k):
		"open":
			open_lock()
			g.notify("The loading lock is open. Tag what you want and your robots fetch it", Color("#8fe07a"))
		"cage":
			open_cage()
			g.notify("The bonded cage is unlocked", Color("#8fe07a"))
		"cut":
			if bool(u.gate):
				open_cage(true)
			else:
				u.shut = true
				grille_on = true
				unblock(grille_r)
				g.audio.play("clamp", Vector2.ZERO, -10.0)
		"breaker":
			dark_t = DARK_T
			g.audio.play("clamp", Vector2.ZERO)
			g.notify("Lights out for %d seconds: nobody sees far" % int(DARK_T), Color("#8fe07a"))
			relight()
		"crane":
			if not lock_on:
				g.notify("The loading lock is shut: nowhere to put it", Color("#ff8a4a"))
				return
			crane.box = _next_box()
			crane.st = "go"
			crane.t = 0.0
			g.audio.play("launch", Vector2.ZERO, -10.0)
			if not _noise(crane.p, HEAR_CRANE):
				g.notify("Nobody left near enough to hear the crane", Color("#8fe07a"))

# ------------------------------------------------------------------- crane

## The fullest container there is room for.
func _next_box() -> int:
	var best := -1
	for i in range(boxes.size()):
		var b: Dictionary = boxes[i]
		if str(b.st) == "" and int(b.n) > 0 and g.hold.open_room(str(b.k)) > 0 and (best < 0 or int(b.n) > int(boxes[best].n)):
			best = i
	return best

func _step_crane(dt: float):
	if str(crane.st) == "":
		return
	var b: Dictionary = boxes[int(crane.box)]
	var drop_p := lock_r.get_center() + Vector2(0, -44)
	var go := func(to: Vector2) -> bool:
		crane.p = (crane.p as Vector2).move_toward(to, 118.0 * dt)
		return (crane.p as Vector2).distance_to(to) < 1.0
	match str(crane.st):
		"go":
			if go.call(b.p):
				crane.st = "down"
		"down":
			crane.h = move_toward(float(crane.h), 0.0, dt / 1.1)
			if float(crane.h) <= 0.0:
				crane.st = "up"
				b.st = "up"
				solids = solids.filter(func(r): return r != b.r)
				unblock(b.r)
				g.audio.play("clamp", Vector2.ZERO)
		"up":
			crane.h = move_toward(float(crane.h), 1.0, dt / 1.4)
			b.z = 62.0 * float(crane.h)
			if float(crane.h) >= 1.0:
				crane.st = "carry"
		"carry":
			if go.call(drop_p):
				crane.st = "set"
			b.p = crane.p
		"set":
			crane.h = move_toward(float(crane.h), 0.0, dt / 1.2)
			b.z = 62.0 * float(crane.h)
			if float(crane.h) <= 0.0:
				_load_box(b)
				crane.st = "home"
		"home":
			crane.h = move_toward(float(crane.h), 1.0, dt / 1.0)
			if go.call(crane.home) and float(crane.h) >= 1.0:
				crane.st = ""

func _load_box(b: Dictionary):
	b.st = "gone"
	mission.took = true
	SiteRob.step(self)
	var put_n: int = g.hold.load_units(str(b.k), int(b.n))
	SiteRob.stowed(self, {"stash": b.k}, put_n)
	var nm: String = g.hold.item_info(str(b.k)).name
	shake = maxf(shake, 0.4)
	g.audio.play("clamp", Vector2.ZERO)
	loot_log.append("%d %s" % [put_n, nm])
	g.notify("A container of %d %s is in your hold%s" % [put_n, nm, "" if put_n >= int(b.n) else ", as much as fits"], Color("#56d8ff"))

# --------------------------------------------------------------- the frame

func step_site(dt: float):
	if by_force() and not alarm:
		raise_alarm()
	lock_u = move_toward(lock_u, 3.0 if lock_on else 0.0, dt * 2.0)
	if dark_t > 0.0:
		dark_t -= dt
		if dark_t <= 0.0:
			relight()
			g.notify("The lights are back", Color("#ffb347"))
	_step_hands(dt)
	_watch_bots(dt)
	_step_patrols(dt)
	_step_crane(dt)
	SiteRob.step(self)
	var w := nearest_way()
	if not w.is_empty():
		exit_p = w.p

func _step_job(_dt: float):
	if not objective.done and got() > 0 and (got() >= need() or SiteRob.done(self)):
		if bool(mission.get("own", false)):
			objective.done = true
		else:
			win("That is what they asked for. Take more, or go while you can")

func update_near():
	super()
	if near is Dictionary and str(near.get("kind", "")) in ["use", "drop", "crate"]:
		return
	for h in hands:
		if str(h.st) != "sat" and (h.p as Vector2).distance_to(player.p) < 34.0:
			near = {"kind": "hand", "h": h}
			prompt = g.controls.prompt("interact") + " Sit them down, quietly"
			return
	if near is Dictionary and str(near.kind) == "cargo" and not lock_on:
		prompt = "%d %s: open the loading lock first, from the dock office" % [int(near.cg.n), g.loadout.item_name(str(near.cg.k)).trim_suffix(" (cargo)")]

func interact():
	if near is Dictionary and str(near.get("kind", "")) == "hand":
		_hush(near.h)
		return
	super()

func exit_prompt() -> String:
	var f: String = g.controls.prompt("interact")
	var busy := hauling() + (1 if str(crane.st) in ["go", "down", "up", "carry", "set"] else 0)
	var tail := "" if busy == 0 else "  ·  %d load%s still on the way" % [busy, "" if busy == 1 else "s"]
	if got() > 0:
		return f + " Leave with %d units" % got() + ("" if objective.done else " (not enough for the job)") + tail
	return f + (" Leave with nothing" if alarm else " Slip out again") + tail

func leave():
	if leaving:
		return
	if g.get("sraid") != null:
		g.sraid.left(self)
	super()

func clock_text() -> String:
	return "" if clock < 0.0 or waves > 0 else "%d:%02d" % [int(clock) / 60, int(clock) % 60]

func objective_text() -> String:
	var n := got()
	var w := "%d units aboard" % n if need() == 0 else "%d of %d units aboard" % [n, need()]
	if not lock_on:
		return "Get to the dock office and open the loading lock, %d m" % metres(at(dk.desk.x, dk.desk.y))
	if alarm:
		return w + (". Patrols in %s" % clock_text() if waves == 0 else ". Patrols on the deck: get out, %d m" % metres(exit_p))
	return w + ". Nobody knows you're here"

func mood_line() -> String:
	var run := hands.any(func(h): return str(h.st) == "run")
	return ("somebody is running for the alarm" if run and not alarm else super()) + ("" if clock_text() == "" else "  ·  patrols in " + clock_text()) + ("" if dark_t <= 0.0 else "  ·  lights out")

func bot_opens() -> Array:
	return ["cut"]

func bot_wants() -> Array:
	if not lock_on:
		return _todo(["open"])
	var c := SiteRob._next(self, player.p)
	if not c.is_empty() and (not alarm or waves == 0):
		return [[c.p, {}]]
	if hauling() > 0 and waves < 2:
		return [[load_p() + Vector2(0, 60), {}]]
	return [[exit_p, {}]]

## For stills (tools/deep_shot.gd).
func stage(what: String):
	match what:
		"load":
			open_lock()
			lock_u = 3.0
			open_cage()
			for k in range(3):
				var c := SiteRob._next(self, lock_r.get_center())
				if not c.is_empty():
					tag_cargo(c)
			var q := alarm
			alarm = true                             # nobody looks up while it is staged
			for i in range(260):
				step_bots(1.0 / 30.0)
			alarm = q
			stage_p = lock_r.get_center() + Vector2(30, 90)
		"crane":
			open_lock()
			lock_u = 3.0
			crane.box = _next_box()
			var b: Dictionary = boxes[int(crane.box)]
			b.st = "up"
			b.p = lock_r.get_center() + Vector2(-70, 110)
			b.z = 62.0
			crane.p = b.p
			crane.st = "carry"
			stage_p = lock_r.get_center() + Vector2(10, 120)
		"patrol":
			raise_alarm()
			clock = 0.01
			stage_p = lift_p + Vector2(-60, 130)

# -------------------------------------------------------------------- light

func light_mood() -> String:
	if dark_t > 0.0:
		return "store_dark"
	return "lockdown" if alarm else "store"

func lamp_light(i: int, p: Vector2) -> Array:
	if dark_t > 0.0:
		return [InteriorLight.RED, 0.35, 2.6] if i % 4 == 0 else []
	if alarm and i % 3 == 0:
		return [InteriorLight.RED, 0.8, 3.6]
	var nm: String = gr.place(floori(p.x / T), floori(p.y / T))
	if nm == names[COLD]:
		return [Color(0.74, 0.92, 1.0), 0.62, 4.2]
	if nm == names[WAY] or nm == names[PUMP]:
		return [Color(1.0, 0.62, 0.3), 0.7, 3.2]
	if nm == names[CAGE]:
		return [Color(1.0, 0.8, 0.5), 0.75, 3.8]
	return [Color(1.0, 0.84, 0.62), 0.8, 4.4] if i % 5 != 3 else [Color(1.0, 0.7, 0.42), 0.6, 3.8]

func paint_light(lm):
	lm.pool(hatch, T * 3.0, Color(0.5, 1.0, 0.75), 0.7)
	lm.pool(lift_p + Vector2(0, 30), T * 4.0, InteriorLight.RED if alarm else Color(1.0, 0.7, 0.35), 0.8)
	lm.pool(at(dk.desk.x, dk.desk.y) + Vector2(0, 18), T * 4.0, Color(1.0, 0.86, 0.66), 0.5)
	lm.pool(lock_r.get_center() + Vector2(0, -40), T * 5.0, Color(1.0, 0.86, 0.6), 0.9)
	for c in calls:
		lm.pool(c, T * 1.8, InteriorLight.RED, 0.8 if alarm else 0.35)

# --------------------------------------------------------------------- draw

func draw_room(v):
	super(v)
	var z0 := tint(RUST_SLOT)
	var c := lock_r.get_center()
	if visible_at(c, 170.0):
		for k in range(4):
			v.put("vx_sto_shutter_%d" % clampi(roundi(lock_u), 0, 3), c + Vector2((k - 1.5) * 2.0 * T, 0), 0.0, 1.0, z0, 0.0, c.y + 6.0)
		v.add_light(c + Vector2(0, 30), 40.0, 120.0, Color(0.5, 1.0, 0.6) if lock_on else Color(1.0, 0.4, 0.25), 0.5)
	if not gate_on:
		v.put("vx_sto_gate", gate_r.get_center(), PI * 0.5, 1.0, z0, 0.0, gate_r.end.y)
	else:
		v.put("vx_sto_gate", gate_r.position + Vector2((-1.0 if flip else 1.0) * T, 0), 0.0, 1.0, z0, 0.0, gate_r.position.y)
	if not grille_on:
		v.put("vx_sto_gate", grille_r.get_center(), 0.0, 1.0, z0, 0.0, grille_r.end.y)
	for q in calls:
		if visible_at(q, 40.0):
			v.put("vx_sto_call_on" if alarm else "vx_sto_call", q, 0.0, 1.0, z0, 0.0, q.y)
			if alarm:
				v.add_light(q, 40.0, 90.0, Color(1.0, 0.2, 0.12), 0.7 + 0.6 * sin(t * 7.0))
	if lift_t > 0.0:
		v.put("vx_sto_lift_on", lift_p, 0.0, 1.0, z0, 0.0, lift_p.y + 5.0)
		v.add_light(lift_p + Vector2(0, 26), 30.0, 150.0, Color(1.0, 0.8, 0.5), 1.0)
	for b in boxes:
		if str(b.st) != "gone" and visible_at(b.p, 130.0):
			v.put("vx_sto_box", b.p, float(b.a), 1.0, tint(int(b.slot)), float(b.z), (b.p as Vector2).y + 18.0 + (2000.0 if float(b.z) > 0.0 else 0.0))
			if float(b.z) > 0.0:
				v.shadow("vx_sto_box", b.p, float(b.a), 1.0, -7000.0, 0.0, float(b.z))
	_draw_crane(v)
	for h in hands:
		if visible_at(h.p, 50.0):
			v.begin_group()
			Folk3.draw(v, h.who, h.p, float(h.face), 0.0, float(h.p.y) + 0.1, float(h.walk), bool(h.moving), "" if bool(h.moving) or str(h.st) == "sat" else Folk3.doing(h.who, "wait", t), "sit" if str(h.st) == "sat" else "")
			v.end_group()

const CRANE_Z := 100.0

func _draw_crane(v):
	var cr: Rect2 = dk.crane
	var y: float = crane.p.y
	var x0 := minf(at(cr.position.x, 0).x, at(cr.end.x, 0).x)
	var x1 := maxf(at(cr.position.x, 0).x, at(cr.end.x, 0).x)
	var z0 := tint(RUST_SLOT)
	var over := 6000.0 + y
	var x := x0 + T
	while x < x1:
		if visible_at(Vector2(x, y - CRANE_Z), 60.0):
			v.put("vx_sto_beam", Vector2(x, y), 0.0, 1.0, z0, CRANE_Z, over)
		x += 2.0 * T
	if not visible_at(crane.p, 180.0):
		return
	v.put("vx_sto_trolley", crane.p, 0.0, 1.0, z0, CRANE_Z + 18.0, over + 1.0)
	v.put("vx_sto_hook", crane.p, 0.0, 1.0, z0, 41.0 + float(crane.h) * 38.0 if str(crane.st) in ["down", "up", "carry", "set", "home"] else 79.0, over - 1.0)
	if str(crane.st) != "":
		v.add_light(crane.p, 60.0, 170.0, Color(1.0, 0.7, 0.3), 0.8 + 0.5 * sin(t * 8.0))

func draw_fx():
	super()
	for h in hands:
		if not visible_at(h.p, 60.0) or str(h.st) == "sat" or alarm:
			continue
		var top := up_at(h.p, 46.0)
		if str(h.st) == "run":
			fx_node.draw_circle(top, 4.0, Color(1.0, 0.35, 0.2, 0.6 + 0.4 * sin(t * 12.0)))
		elif float(h.see) > 0.05:
			fx_node.draw_arc(top, 5.0, -PI / 2, -PI / 2 + TAU * clampf(float(h.see) / HAND_T, 0.0, 1.0), 20, Color(1.0, 0.85, 0.35), 2.0)
