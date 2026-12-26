extends "res://src/stations/mine_site.gd"
## Deadweight, the Clans' mine prison (careers/law.gd keeps the clock): the
## ring of cells round the open shaft, and the workings the cage goes down to.
## One map, the workings south of the ring. You owe a weight, not years.
##
##  * The work: drill veins into the cart at that face (CART_HOLDS loads), push
##    it along its track to the cage, ride up with it and push it round the
##    ring to the scale. What it weighs comes off the sentence (SEAMS: titanium
##    weighs most, and its roof comes down). Your bunk, stew at the mess stove,
##    boots over the clerk's desk as in prison.gd.
##  * Two crews change over when the horn blows (SHIFTS). Nobody is locked in.
##  * Guards mind two places only (OFF_HERE) and whatever is in `sly`.
##  * The way out: a charge from the powder store while its guard walks his
##    round, set at the roof fall in the old drift, and fired while the horn
##    blows (HORN_T) or everybody hears it. Then mine_drift.gd, mine_ride.gd.
const RING := Vector2(28, 30)
const DOWN := Vector2(44, 88)              # the landing at the foot of the shaft
const CELL_AT := [[14, 16], [18, 12], [22, 10], [26, 9], [30, 10], [34, 12], [38, 16]]
const TUNNELS := [
	[[[38, 88], [30, 86], [22, 88], [16, 94], [12, 102]], 1.9, "The iron face"],
	[[[44, 92], [45, 100], [39, 107], [34, 112]], 1.9, "The copper face"],
	[[[50, 88], [60, 85], [70, 88], [74, 96], [72, 104]], 1.9, "The titanium face"],
	[[[45, 101], [54, 104], [64, 107], [72, 105]], 1.7, "The copper face"],
	[[[60, 85], [62, 78], [63, 74]], 1.5, "The pump room"],
	[[[70, 88], [77, 85], [83, 83]], 1.6, "The old drift"]]
const TRACKS := [[[42, 88], [24, 88], [24, 90], [17, 90], [17, 95], [13, 95], [13, 103]], [[45, 90], [45, 101], [43, 101], [43, 104], [39, 104], [39, 107], [35, 107], [35, 112]],
	[[47, 88], [58, 88], [58, 85], [69, 85], [69, 88], [73, 88], [73, 95], [74, 95], [74, 104]]]
const RING_TRACK := [[28, 21], [28, 17], [34, 17], [34, 19], [37, 19], [37, 21], [40, 21], [40, 24], [41, 24], [41, 28], [47, 28]]
## A face each: name, resource, merits a load is worth, its veins.
const SEAMS := [
	{"name": "The iron face", "res": 1, "w": 10, "veins": [[8.0, 104.4], [9.6, 107.4], [12.4, 108.4], [15.8, 106.6], [16.8, 104.0]]},
	{"name": "The copper face", "res": 2, "w": 11, "veins": [[29.4, 113.6], [32.6, 116.6], [36.8, 114.8], [30.4, 111.4], [35.0, 116.6]]},
	{"name": "The titanium face", "res": 3, "w": 16, "veins": [[71.0, 109.2], [74.6, 110.0], [78.6, 107.6], [79.2, 104.2], [69.4, 105.0]]}]
const CART_HOLDS := 3
const DRILL_T := 3.0
const REGROW := 34.0
const PUSH := 98.0
const BEHIND := 25.0               # how far behind the cart you walk
const CAGE_UP := Vector2(28.0, 25.6)
const CAGE_DOWN := Vector2(44.0, 90.4)
const LEVEL := 62.0                # rows below this are the workings
const SHIFTS := [["First shift", 90.0], ["Shift change", 22.0], ["Second shift", 90.0], ["Shift change", 22.0]]
const HORN_T := 9.0                # s it blows, at the start of a change
const FUSE_T := 4.0
const FALL := Vector2(81.4, 84.8)
const OFF_HERE := ["The powder store", "The old drift"]
const WHO := ["Bram Holt", "Sal Two-Shifts", "Perrin", "Ivo Crake", "Dessa", "Lug", "Old Marl", "Hanne Voss", "Coll", "The Deacon", "Tib", "Rusk", "Mother Ash", "Gant"]
const HEARD := ["Short weight? Dig it and go home. Nobody runs over a short weight.", "The powder store's guard walks down to the landing now and then. Leaves the door open. Every time.",
	"Titanium weighs the most. It's also under the worst roof. Hear it trickle, you move.", "When that horn goes you can't hear yourself shout. You could knock a wall down.", "There's an old drift past the titanium. They boarded it up when the roof came in.",
	"The old drift comes out on the ore line. So they say. Nobody's been through since the fall.", "Forty years I've been here. Come and see me when you're tired of it.", "The river's on the other side of that drift. That's why nobody digs there.",
	"If the water ever comes, wind the flood doors shut behind you. That's what they're for.", "Hold your drill still and lean on it.", "Clans don't care when you sleep. They care what it weighs.", "Run, and your page stays in the debt book. Every Clan port has a copy of the bill.",
	"Three loads to a cart. Push it, don't pull it.", "The stew's hot. That's all anybody will tell you about it."]
const MARL := 6

func in_hole(x: float, y: float, r: float) -> bool:
	return Vector2(x + 0.5, y + 0.5).distance_to(RING) <= r + 0.35 * wob(x, y)

func generate():
	dress_up()
	mw = 90
	mh = 122
	gr = Grid.new(mw, mh)
	_ring()
	_workings()
	finish(["The ring", "Cells", "Mess", "The weigh house", "The landing", "The iron face", "The titanium face", "The copper face", "The pump room", "The powder store", "The old drift"], at_tile(28.0, 44.0))
	lay_rock()
	_galleries()
	_dress_ring()
	_dress_workings()
	bunk_p = at_tile(CELL_AT[3][0] + 0.75, CELL_AT[3][1] + 1.4)
	sly = ["charge", "set", "fuse", "through"]
	_uses()
	_people()
	player.p = home_p()
	_new_phase(int(jail().get("phase", 0)))

# --------------------------------------------------------------- the ring

func _ring():
	for y in range(14, 47):
		for x in range(11, 46):
			if in_hole(x, y, 10.6):
				hole[Vector2i(x, y)] = true
			elif in_hole(x, y, 15.4):
				gr.put(x, y, 0.0, "plank" if in_hole(x, y, 13.4) else "rock", "The ring")
	for l in CELL_AT:
		room(l[0], l[1], 3, 3, "rock", "Cells")
		for y in range(l[1] + 3, l[1] + 7):
			for u in range(3):
				if gr.at(l[0] + u, y) == Grid.VOID and not hole.has(Vector2i(l[0] + u, y)):
					gr.put(l[0] + u, y, 0.0, "rock", "The ring")
	room(2, 25, 11, 9, "plank", "Mess")
	room(43, 25, 12, 9, "plank", "The weigh house")
	room(26, 42, 4, 7, "rock", "The ring")
	rails(RING_TRACK)
	for y in range(18, 27):                    # the gantry to the cage
		for x in range(27, 29):
			if hole.has(Vector2i(x, y)):
				gr.put(x, y, 0.0, "boards", "The ring")
	room_over(26, 26, 4, 4, "boards", "The ring")

func room_over(x0: int, y0: int, w: int, h: int, model: String, place: String):
	for y in range(y0, y0 + h):
		for x in range(x0, x0 + w):
			gr.put(x, y, 0.0, model, place)

## What you see down the shaft: two galleries, the light of the workings.
func _galleries():
	for q: Vector2i in tiles:
		if hole.has(q + Vector2i(0, 1)) and gr.model(q.x, q.y) != "boards":
			face(q, 0.0, -20000.0 + q.y * T, 6)
	for i in range(2):
		var z := -117.0 * (i + 1)
		var o := -40000.0 - 20000.0 * i
		var r: float = [7.6, 0.0][i]
		for q: Vector2i in hole:
			if i == 0 and in_hole(q.x, q.y, r):
				continue
			rock(q, z, o + q.y * T)
			if i == 0 and in_hole(q.x, q.y + 1, r):
				face(q, z, o - 8000.0 + q.y * T, 6)
	for d in [["vx_dw_cart_full", 21, 23.4], ["vx_dw_cart", 35.4, 24], ["vx_dw_prop", 19.4, 26], ["vx_dw_prop", 36.6, 28], ["vx_ter_ore_0", 24, 21.4], ["vx_ter_ore_1", 32, 21.6], ["vx_ter_ore_1", 37, 25]]:
		lay(d[0], at_tile(d[1], d[2]), -117.0, -37000.0 + d[2] * T, 1 + int(d[1]) % 4 if str(d[0]).begins_with("vx_ter") else RUST_SLOT)
	for d in [["vx_ter_ore_1", 26, 27], ["vx_ter_ore_0", 30.5, 28], ["vx_ter_ore_1", 28, 25.8]]:
		lay(d[0], at_tile(d[1], d[2]), -234.0, -58000.0 + d[2] * T, 3)
	for a in range(9):
		pools.append([RING * T + Vector2.from_angle(a * TAU / 9.0 + 0.2) * T * 9.0, 3.4, Color(1.0, 0.55, 0.2), 1.1])

func _dress_ring():
	for e in gr.edges():
		var q := Vector2i(e[0], e[1])
		var d: int = e[2]
		if not hole.has(q + Grid.DIRS[d]) or q.y > 60:
			continue
		var p := at_tile(q.x + 0.5, q.y + 0.5)
		match d:
			Grid.N:
				rise("vx_rn_rail_n", p + Vector2(0, -T * 0.5 + 1.0), -2.0)
			Grid.S:
				rise("vx_rn_rail_s", p + Vector2(0, T * 0.5 - 1.0), 1.0)
			_:
				rise("vx_rn_rail_w", p + Vector2((1.0 if d == Grid.E else -1.0) * (T * 0.5 - 1.0), 0), 0.0)
	_headframe(28.0, 28.4)
	for l in CELL_AT:
		thing("vx_dw_bunk", l[0] + 0.75, l[1] + 1.4, 14.0)
		thing("vx_int_clut_sacks", l[0] + 2.3, l[1] + 0.8)
		thing("vx_dw_gate", l[0] + 1.5, l[1] + 3.0, 1.0)
		pools.append([at_tile(l[0] + 1.6, l[1] + 1.6), 2.6, OIL, 0.95])
	thing("vx_dw_table", 5.2, 28.6, 12.0)
	thing("vx_dw_table", 5.2, 31.6, 12.0)
	thing("vx_dw_table", 9.6, 31.6, 12.0)
	thing("vx_dw_stove", 10.6, 26.4)
	thing("vx_dw_table", 6.6, 25.9, 12.0)
	thing("vx_dw_scale", 49.2, 28.8, 14.0)
	thing("vx_dw_tally", 48.6, 25.5, 2.0)
	thing("vx_ph_desk", 53.0, 31.6)
	thing("vx_dw_cart_full", 45.0, 32.4)
	for d in [["vx_dw_cart", 16.0, 36.2], ["vx_int_crates", 38.6, 38.6], ["vx_int_clut_barrels", 40.2, 37.4], ["vx_int_bench", 17.6, 38.2], ["vx_dw_stove", 28.0, 43.0], ["vx_int_bench", 25.6, 43.4], ["vx_int_bench", 30.4, 43.4]]:
		thing(d[0], d[1], d[2])
	for l in [[14.2, 24.2], [43.0, 24.6], [19.0, 41.4], [37.0, 41.4], [13.6, 34.4], [42.4, 34.4], [21.4, 15.6], [32.4, 15.4]]:
		prop(l[0], l[1])
	who("chef", 6.4, 25.2, 1.5, "serve")
	who("clerk", 53.0, 30.9, 1.5, "serve")
	for a in range(16):
		pools.append([RING * T + Vector2.from_angle(a * TAU / 16.0) * T * 13.2, 3.6, OIL if a % 4 else Color(0.75, 0.85, 1.0), 0.95])
	pools.append([at_tile(28, 28), 4.6, Color(1.0, 0.75, 0.45), 1.0])
	for p in [at_tile(7, 29), at_tile(49, 29), at_tile(28, 45)]:
		pools.append([p, 5.4, Color(1.0, 0.76, 0.46), 1.0])

func _headframe(x: float, y: float):
	rise("vx_dw_head", at_tile(x, y), 26.0)
	rise("vx_dw_head_up", at_tile(x, y), 26.5, RUST_SLOT, 60.0)
	heads.append(at_tile(x, y))

# ----------------------------------------------------------- the workings

func _workings():
	chamber(DOWN.x, DOWN.y, 8.0, 5.4, "rock", "The landing")
	for l in TUNNELS:
		dig(l[0], l[1], "rock", l[2])
	chamber(12, 105, 5.4, 4.2, "rock", "The iron face")
	chamber(33, 114, 5.0, 3.8, "rock", "The copper face")
	chamber(74, 106, 5.6, 4.6, "rock", "The titanium face")
	room(59, 69, 9, 6, "plank", "The pump room")
	room(26, 78, 8, 5, "plank", "The powder store")
	dig([[30, 82], [31, 87]], 1.2, "rock", "The powder store")
	for l in TRACKS:
		rails(l)

func _dress_workings():
	_headframe(DOWN.x, DOWN.y - 1.4)
	for l in [[41.4, 86.4], [47.0, 91.4], [38.4, 90.6]]:
		thing("vx_dw_cart_full" if l[0] > 40.0 else "vx_dw_cart", l[0], l[1])
	thing("vx_dw_powder", 30.0, 79.4, 14.0)
	thing("vx_dw_keg", 27.0, 81.6)
	thing("vx_rn_pump", 63.2, 71.4, 16.0)
	fall_r = Rect2(at_tile(80.4, 81.0), Vector2(5, 7) * T)
	covers.append(fall_r)
	bars.append(fall_r)
	for l in [[27.0, 87.0], [19.6, 91.0], [14.2, 98.6], [44.8, 97.0], [41.0, 105.4], [55.0, 86.6], [65.6, 86.4], [73.6, 93.4], [50.6, 103.0], [59.2, 105.4]]:
		timber(l[0], l[1], 4)
	for l in [[9.0, 102.4], [15.4, 102.6], [30.6, 111.4], [36.0, 111.8], [70.6, 102.8], [77.2, 103.0], [38.0, 84.8], [50.0, 84.8], [61.0, 70.0], [27.4, 78.8], [33.0, 78.8], [76.0, 83.8]]:
		prop(l[0], l[1])
	for l in [[44, 88, 6.4, 1.0], [30, 81, 4.0, 1.0], [63, 72, 4.4, 1.0], [12, 105, 5.4, 0.85], [74, 106, 5.6, 0.85], [33, 114, 5.0, 0.85], [81, 84, 3.2, 0.7]]:
		pools.append([at_tile(l[0], l[1]), l[2], Color(1.0, 0.72, 0.42), l[3]])

# ----------------------------------------------------------- people and guards

## Where the crews are: working at a face, and on the ring. x, y, facing, does.
const AT_FACE := [[9.4, 105.6, 2.6, "work"], [12.6, 107.0, 1.5, "work"], [15.2, 105.2, 0.3, "work"], [31.0, 113.0, 2.8, "work"], [33.0, 115.0, 1.6, "work"], [72.0, 107.8, 1.6, "work"], [77.4, 106.4, 0.2, "work"]]
const ON_RING := [[24.6, 17.9, 1.4, "lean"], [30.8, 18.6, 2.4, "talk"], [29.6, 18.7, 0.3, "talk"], [17.0, 34.2, 1.2, "watch"], [4.2, 27.5, 1.5, "sit"], [6.2, 30.5, 1.5, "sit"], [29.4, 44.8, -1.8, "talk"]]
## Guards walk from point to point and stop at each: x, y, seconds, facing.
const BEATS := [
	[[30.9, 85.2, 17.0, 1.4], [35.4, 88.6, 0.5, 0.2], [42.4, 91.8, 15.0, 0.3], [35.4, 88.6, 0.5, 3.1]],
	[[75.4, 86.2, 5.0, 0.0], [68.0, 87.4, 3.0, 3.1], [61.6, 78.0, 9.0, -1.5], [68.0, 87.4, 0.5, 0.0]],
	[[47.8, 86.2, 12.0, 2.0], [57.0, 86.6, 7.0, 3.1]],
	[[23.0, 18.6, 8.0, 1.2], [15.6, 27.6, 7.0, 0.2]],
	[[46.2, 31.4, 11.0, -1.0], [42.2, 33.6, 7.0, 3.1]],
	[[36.0, 40.0, 7.0, 3.6], [20.6, 40.0, 7.0, -0.6]]]

var heads: Array = []              # the winding wheels over the shaft and the landing
var veins: Array = []              # {p, face, t: s until it can be cut again}
var carts: Array = []              # {line, len, s, n, w, face}: one a face, s from the landing
var haul := {}                     # the full one upstairs: {line, len, s, n, w, face}
var pushing := {}
var rolled := 0.0
var lift := {}                     # riding the cage: {t, up, sent}
var weigh := {}                    # {t, w, face}
var horn_t := 0.0
var burning := -1.0
var fall_r := Rect2()

func home_p() -> Vector2:
	return at_tile(CELL_AT[3][0] + 2.0, CELL_AT[3][1] + 2.3)

func below_ground(p: Vector2) -> bool:
	return p.y > LEVEL * T

func fixer() -> Dictionary:
	return inmates[MARL]

func _people():
	for k in range(WHO.size()):
		inmates.append({"who": Folk3.make("dockhand", hash([7702, k])), "name": WHO[k], "say": HEARD[k], "p": Vector2.INF, "face": 0.0, "walk": 0.0, "moving": false, "k": k,
			"path": [], "at": [], "wants": false, "fed": false, "due": -1.0, "cage": false})
	for i in range(BEATS.size()):
		var beat: Array = BEATS[i]
		var p := at_tile(beat[0][0], beat[0][1])
		var e := spawn_enemy(p, maxi(0, names.find(gr.place(floori(p.x / T), floori(p.y / T)))), "")
		e.p = p
		e.beat = beat.map(func(b): return [at_tile(b[0], b[1]), b[2], b[3]])
		e.i = 0
		e.stay = float(beat[0][2]) * rng.randf_range(0.3, 1.0)
		e.face = float(beat[0][3])
		e.notice = 0.0

## Old Marl never goes down; the rest change places every other shift.
func place_of(k: int, ph: int) -> Array:
	if k == MARL:
		return [at_tile(26.6, 44.6), -1.0, "watch"]
	var crew := k % 2
	var n: int = k / 2
	if crew == 0 and k > MARL:
		n -= 1
	var l: Array = (AT_FACE if (ph < 2) == (crew == 0) else ON_RING)[n % 7]
	return [at_tile(l[0], l[1]), l[2], l[3]]

func _new_phase(ph: int):
	var first := phase < 0
	phase = ph % SHIFTS.size()
	phase_t = float(SHIFTS[phase][1])
	jail().phase = phase
	if phase % 2 == 1 and not first:
		horn_t = HORN_T
		g.notify("The shift horn", Color("#a7e2d6"))
	for m in inmates:
		var to := place_of(m.k, phase if phase % 2 == 0 else (phase + 1) % 4)
		if first:
			m.p = to[0]
			m.face = to[1]
		elif phase % 2 == 1 and to != m.at:
			m.due = 0.4 + 0.5 * float(m.k)
		m.at = to

func _step_day(dt: float):
	phase_t -= dt * (law().REST_SPEED if resting() else 1.0)
	if phase_t <= 0.0:
		_new_phase(phase + 1)
	if horn_t > 0.0:
		if fposmod(horn_t, 3.0) < dt or horn_t == HORN_T:
			g.audio.play("hill_horn", Vector2.ZERO, -3.0)
		horn_t = maxf(0.0, horn_t - dt)
	for v in veins:
		v.t = maxf(0.0, float(v.t) - dt)

## Seconds until the horn next blows (0 while it does).
func horn_in() -> float:
	if horn_t > 0.0:
		return 0.0
	return phase_t + (0.0 if phase % 2 == 0 else float(SHIFTS[(phase + 1) % 4][1]))

## They take the cage like you do: walk to it, and come out at the other end.
func _step_inmates(dt: float):
	for m in inmates:
		if float(m.due) >= 0.0 and float(m.due) - dt <= 0.0 and below_ground(m.p) != below_ground(m.at[0]):
			m.due = -1.0
			if m.cage:
				m.cage = false
				m.p = at_tile(CAGE_DOWN.x, CAGE_DOWN.y) if below_ground(m.at[0]) else at_tile(CAGE_UP.x, CAGE_UP.y - 2.0)
				m.path = foot_path(m.p, m.at[0])
			else:
				m.cage = true
				m.path = foot_path(m.p, at_tile(CAGE_DOWN.x, CAGE_DOWN.y) if below_ground(m.p) else at_tile(CAGE_UP.x, CAGE_UP.y - 2.0))
	super(dt)
	for m in inmates:
		if m.cage and (m.path as Array).is_empty() and float(m.due) < 0.0:
			m.due = 2.0

# ------------------------------------------------------------------- the work

func _uses():
	use("bunk", bunk_p + Vector2(20, 8), 0.1, "Sleep in your bunk (time runs %d times faster)" % int(law().REST_SPEED), "Lying down")
	use("bed", at_tile(10.6, 27.9), 2.4, "Eat a bowl of stew", "Eating")
	use("shop", at_tile(53.0, 33.0), 0.5, "Buy soft soles for %d merits: guards take twice as long to notice you" % law().SOLES_MERITS, "Trading")
	for i in range(SEAMS.size()):
		var f: Dictionary = SEAMS[i]
		var line := line_of(TRACKS[i])
		var c := {"line": line, "len": length_of(line), "s": length_of(line) - BEHIND - 4.0, "n": 0, "w": 0, "face": i}
		carts.append(c)
		use("push", cart_p(c), 0.15, "Push the cart", "Taking hold", {"c": c, "mark": true})
		for v in f.veins:
			var d := {"p": at_tile(v[0], v[1]), "face": i, "t": 0.0}
			veins.append(d)
			covers.append(Rect2(d.p - Vector2(13, 7), Vector2(26, 13)))
			use("drill", d.p + Vector2(0, 14), DRILL_T, "Drill the %s" % str(g.db.res(int(f.res)).name).to_lower(), "Drilling", {"v": d, "mark": true})
	use("ride", at_tile(CAGE_DOWN.x, CAGE_DOWN.y), 0.4, "Ride the cage up", "Ringing the bell", {"up": true, "mark": true})
	use("ride", at_tile(CAGE_UP.x, CAGE_UP.y - 1.6), 0.4, "Ride the cage down", "Ringing the bell", {"up": false, "mark": true})
	use("haul", at_tile(CAGE_UP.x, 20.0), 0.15, "Push the cart to the scale", "Taking hold", {"mark": true})
	use("charge", at_tile(30.0, 80.6), 2.4, "Take a blasting charge", "Taking a charge")
	use("set", at_tile(79.8, 85.6), 2.2, "Set the charge at the roof fall", "Setting the charge")
	use("fuse", at_tile(79.8, 85.6), 0.6, "Light the fuse (%d s)" % int(FUSE_T), "Lighting it")
	use("through", at_tile(79.8, 85.4), 0.8, "Climb through the hole", "Climbing through")

func cart_p(c: Dictionary) -> Vector2:
	return along(c.line, float(c.s))[0]

## The cart that belongs to a face, if it stands where you can throw ore in it.
func cart_near(face: int, p: Vector2) -> Dictionary:
	var c: Dictionary = carts[face]
	return c if cart_p(c).distance_to(p) < 230.0 else {}

func can_use(u: Dictionary) -> bool:
	if bool(u.shut) or not fading.is_empty() or not lift.is_empty() or not pushing.is_empty():
		return false
	match str(u.k):
		"push":
			return int(u.c.n) > 0
		"drill":
			var c := cart_near(int(u.v.face), u.p)
			return float(u.v.t) <= 0.0 and not c.is_empty() and int(c.n) < CART_HOLDS
		"haul":
			return not haul.is_empty() and weigh.is_empty()
		"ride":
			return burning < 0.0
		"charge":
			return not bool(jail().get("charge", false)) and not bool(jail().get("set", false)) and not blown()
		"set":
			return bool(jail().get("charge", false))
		"fuse":
			return bool(jail().get("set", false)) and burning < 0.0
		"through":
			return blown()
	return super(u)

func blown() -> bool:
	return bool(jail().get("blown", false))

func reach_of(u: Dictionary) -> float:
	return {"push": 44.0, "haul": 60.0, "drill": 32.0, "ride": 40.0, "charge": 34.0, "set": 40.0, "fuse": 40.0, "through": 46.0, "bed": 34.0}.get(str(u.k), 32.0)

func used(u: Dictionary):
	match str(u.k):
		"drill":
			var c := cart_near(int(u.v.face), u.p)
			if c.is_empty():
				return
			u.v.t = REGROW
			c.n = int(c.n) + 1
			c.w = int(c.w) + int(SEAMS[c.face].w)
			g.audio.play("break", Vector2.ZERO, -4.0)
			for k in range(9):
				sparks.append({"p": (u.v.p as Vector2).lerp(cart_p(c), k / 9.0), "t": 0.3 + 0.03 * k, "col": Color(g.db.res(int(SEAMS[c.face].res)).color)})
			g.notify("In the cart: %d of %d loads" % [int(c.n), CART_HOLDS] if int(c.n) < CART_HOLDS else "The cart is full. Push it to the cage", Color("#d8c49a"))
		"push":
			pushing = u.c
		"haul":
			pushing = haul
		"ride":
			_ride(bool(u.up))
		"charge":
			jail().charge = true
			g.audio.play("discover", Vector2.ZERO, -4.0)
			g.notify("A blasting charge. Take it to the roof fall in the old drift, past the titanium", Color("#ffd27a"))
		"set":
			jail().charge = false
			jail().set = true
			g.audio.play("clamp", Vector2.ZERO, -4.0)
		"fuse":
			burning = FUSE_T
			g.notify("Get back", Color("#ff8a4a"))
		"through":
			_leave()
		_:
			super(u)

func _ride(up: bool):
	lift = {"t": 0.0, "up": up, "sent": false}
	g.audio.play("keep_chain", Vector2.ZERO, -4.0)

func _step_lift(dt: float):
	if lift.is_empty():
		return
	lift.t = float(lift.t) + dt
	fade = minf(1.0, float(lift.t) * 2.0)
	if float(lift.t) > 0.9 and not lift.sent:
		lift.sent = true
		player.p = at_tile(CAGE_UP.x, CAGE_UP.y - 1.8) if lift.up else at_tile(CAGE_DOWN.x, CAGE_DOWN.y + 0.4)
		cam = player.p
	if float(lift.t) > 1.3:
		lift = {}

## Holding on to a cart you walk its track: any way that isn't back is on.
func _step_push(dt: float):
	var c := pushing
	var mv: Vector2 = g.controls.move_vector() if bot == null else bot.move_dir
	var up: bool = is_same(c, haul)              # upstairs the scale is at the far end, below the cage at the near one
	var way := 1.0 if up else -1.0
	var here := along(c.line, float(c.s))
	var d: Vector2 = (here[1] as Vector2) * way
	var ahead: Vector2 = (along(c.line, clampf(float(c.s) + way * 30.0, 0.0, float(c.len)))[1] as Vector2) * way
	var go := 0.0
	if mv.length() > 0.25:
		var k := maxf(mv.normalized().dot(d), mv.normalized().dot(ahead))
		go = 1.0 if k > -0.35 else -0.5
	var was := float(c.s)
	c.s = clampf(was + way * go * PUSH * dt, 0.0, float(c.len))
	var moved := absf(float(c.s) - was)
	rolled += moved
	var at_ := along(c.line, clampf(float(c.s) - way * BEHIND, 0.0, float(c.len)))
	var over := maxf(0.0, BEHIND - (float(c.s) if up else float(c.len) - float(c.s)))
	player.p = (at_[0] as Vector2) - (at_[1] as Vector2) * way * over
	player.moving = moved > 0.01
	player.walk = float(player.walk) + moved
	player.face = lerp_angle(float(player.face), (cart_p(c) - (player.p as Vector2)).angle(), minf(1.0, dt * 12.0))
	aim = Vector2.from_angle(float(player.face))
	player.stance = false
	if moved > 0.01 and int(rolled / 46.0) != int((rolled - moved) / 46.0):
		g.audio.play("clamp", Vector2.ZERO, -20.0, 0.6)
	if up and float(c.s) >= float(c.len) - 1.0:
		pushing = {}
		weigh = {"t": 0.0, "w": int(c.w), "face": int(c.face)}
		g.audio.play("keep_lever", Vector2.ZERO, -4.0)
	elif not up and float(c.s) <= 1.0:
		pushing = {}
		if haul.is_empty():
			var line := line_of(RING_TRACK)
			haul = {"line": line, "len": length_of(line), "s": BEHIND, "n": int(c.n), "w": int(c.w), "face": int(c.face)}
			_empty(c)
			_ride(true)
		else:
			g.notify("There is a cart of yours upstairs still to be weighed", Color("#ffb347"))
			c.s = 34.0

## An empty one goes back to the face.
func _empty(c: Dictionary):
	c.n = 0
	c.w = 0
	c.s = float(c.len) - BEHIND - 4.0

func _step_weigh(dt: float):
	if weigh.is_empty():
		return
	weigh.t = float(weigh.t) + dt
	if float(weigh.t) >= 1.1:
		pay(int(weigh.w), "%d of %s on the scale" % [int(weigh.w) * 10, str(g.db.res(int(SEAMS[weigh.face].res)).name).to_lower()])
		weigh = {}
		haul = {}

# --------------------------------------------------------------- the way out

func _step_fuse(dt: float):
	if burning < 0.0:
		return
	if int(burning * 4.0) != int((burning - dt) * 4.0):
		sparks.append({"p": at_tile(80.6, 85.0), "t": 0.3, "col": Color(1.0, 0.8, 0.4)})
		g.audio.play("tick", Vector2.ZERO, -8.0)
	burning -= dt
	if burning > 0.0:
		return
	burning = -1.0
	jail().erase("set")
	jail().blown = true
	explode(at_tile(80.6, 85.0), false, 88.0, 60.0)
	shake = 1.0
	if dead:
		return
	if horn_t > 0.0:
		g.notify("Nobody heard it over the horn", Color("#8fe07a"))
	else:
		raise_alarm()

func _leave():
	if leaving:
		return
	leaving = true
	law().breakout_started()
	if g.get("scenes") != null:
		g.scenes.switch(law().DRIFT_MODE, {"label": "THE OLD DRIFT", "sub": "Deadweight"})

func _start_plan():
	jail().plan = 2
	g.audio.play("discover", Vector2.ZERO, -4.0)
	law().tell({"id": "tipoff", "icon": "cell", "col": Color("#ffd27a"), "cap": "%s  ·  mission started" % str(fixer().name), "title": "Break out of Deadweight", "secs": 14.0,
		"body": "%d minutes? You'll be my age before you've dug that. There's an old drift past the titanium, shut by a roof fall. Behind it is the ore line, and the ore line goes to the dock." % ceili(law().sentence() / 60.0),
		"facts": [["scan", "Take a charge from the powder store while its guard is down at the landing"], ["cell", "Set it at the roof fall and light it as the shift horn blows, or they'll all hear it"],
			["badge", "There's a river behind that rock. Once it blows, run, and wind the flood doors shut behind you"]]})

func step_text() -> Array:
	var next := _next()
	if next.is_empty() or below_ground(next[1]) == below_ground(player.p):
		return next
	return [next[0], at_tile(CAGE_DOWN.x, CAGE_DOWN.y) if below_ground(player.p) else at_tile(CAGE_UP.x, CAGE_UP.y - 1.6)]

func _next() -> Array:
	if way_n() == 1:
		return ["Talk to %s" % str(fixer().name), fixer().p]
	if way_n() != 2:
		return []
	var fall := at_tile(79.8, 85.4)
	if blown():
		return ["Climb through the hole in the old drift", fall]
	if burning >= 0.0:
		return ["Get back from it: %d" % ceili(burning), at_tile(75, 86)]
	if bool(jail().get("set", false)):
		return ["Light the fuse as the horn blows%s" % (": now" if horn_t > FUSE_T else " (in %d s)" % ceili(horn_in())), fall]
	if bool(jail().get("charge", false)):
		return ["Set the charge at the roof fall in the old drift", fall]
	return ["Take a blasting charge from the powder store while its guard is away", at_tile(30.0, 80.6)]

func offence() -> String:
	if alarm:
		return "alarm"
	if resting() or not fading.is_empty() or not lift.is_empty():
		return ""
	if hot():
		return "What have you got there?"
	if where() == "The powder store":
		return "Nobody goes in the powder store. Out."
	if where() == "The old drift" and (player.p as Vector2).x > 74.5 * T:
		return "That way's closed. Back to work."
	return ""

func shows_sight() -> bool:
	return offence() != "" or where() in OFF_HERE

## Caught: whatever you had for it is gone, and the hole is shored up.
func send_back():
	if not fading.is_empty():
		return
	pushing = {}
	for k in ["charge", "set", "blown"]:
		jail().erase(k)
	burning = -1.0
	super()

func raise_alarm():
	pushing = {}
	super()

# ------------------------------------------------------------------ the frame

func step_player(dt: float):
	if not lift.is_empty():
		player.moving = false
		return
	if not pushing.is_empty() and not dead:
		player.since_hit = float(player.since_hit) + dt
		step_stamina(dt)
		_step_push(dt)
		return
	super(dt)

func roll():
	pushing = {}
	if lift.is_empty():
		super()

func hurt_player(dmg: float, from: Vector2, air := false):
	pushing = {}
	super(dmg, from, air)

func step_site(dt: float):
	_step_fade(dt)
	_step_lift(dt)
	_step_day(dt)
	_step_inmates(dt)
	_step_plan(dt)
	_step_weigh(dt)
	step_roof(dt, (player.p as Vector2).distance_to(at_tile(74, 106)) < 8.0 * T and not resting())
	_step_fuse(dt)
	for u in uses:
		if str(u.k) == "push":
			var c: Dictionary = u.c
			u.p = along(c.line, minf(float(c.s) + 18.0, float(c.len)))[0]
	var u := using()
	if not u.is_empty() and str(u.k) == "drill":
		player.face = lerp_angle(float(player.face), ((u.v.p as Vector2) - (player.p as Vector2)).angle(), minf(1.0, dt * 14.0))
		if int(t * 9.0) != int((t - dt) * 9.0):
			shake = maxf(shake, 0.12)
			sparks.append({"p": (u.v.p as Vector2) + Vector2(rng.randf_range(-9, 9), rng.randf_range(-4, 6)), "t": 0.25, "col": Color(1.0, 0.75, 0.35)})
		if int(t * 4.0) != int((t - dt) * 4.0):
			g.audio.play("crunch", Vector2.ZERO, -14.0, 1.3)

func update_near():
	near = null
	prompt = ""
	if not lift.is_empty():
		return
	if not pushing.is_empty():
		near = {"kind": "push"}
		prompt = g.controls.prompt("interact") + " Let go of the cart"
		return
	super()
	if near == null and not dead:
		for v in veins:
			if float(v.t) <= 0.0 and (player.p as Vector2).distance_to(v.p + Vector2(0, 14)) < 32.0:
				prompt = "The cart is full: push it to the cage" if int(carts[v.face].n) >= CART_HOLDS else "There is no cart here to fill"

func interact():
	if near is Dictionary and str(near.kind) == "push":
		pushing = {}
		return
	super()

func objective_text() -> String:
	if alarm:
		return "ALARM: break their line of sight or take the beating"
	return "%s left to serve  ·  %s" % [clock(), "the horn is blowing" if horn_t > 0.0 else "shift horn in %d s" % ceili(horn_in())]

func hint() -> String:
	if not pushing.is_empty():
		return "Push it round the ring to the scale" if is_same(pushing, haul) else "Push it along the track to the cage"
	if not haul.is_empty():
		return "Your cart is upstairs: push it to the scale" if not below_ground(player.p) else "Ride up: your cart still has to be weighed"
	for c in carts:
		if int(c.n) >= CART_HOLDS:
			return "A full cart is waiting at %s" % str(SEAMS[c.face].name).to_lower()
	if way_n() == 0 and fmod(t, 24.0) > 14.0:
		return "Talk to the others: some of them know this place well"
	if below_ground(player.p):
		return "Drill three loads into a cart. Titanium weighs most, under the worst roof"
	return "Take the cage down and dig: what you weigh in cuts your sentence"

func mood_line() -> String:
	return super().replace("inmate", "in debt")

# --------------------------------------------------------------------- drawing

func draw_people(v):
	super(v)
	for m in inmates:
		if visible_at(m.p, 30.0) and not (m.cage and (m.path as Array).is_empty()):
			var sits := str(m.at[2]) == "sit"
			draw_folk(v, m, "eat" if sits else str(m.at[2]), "sit" if sits else "")

func _draw_cart(v, c: Dictionary):
	var a := along(c.line, float(c.s))
	if visible_at(a[0], 50.0):
		v.put("vx_dw_cart_full" if int(c.n) > 0 else "vx_dw_cart", a[0], (a[1] as Vector2).angle(), 1.0, tint(int(SEAMS[c.face].res)) if int(c.n) > 0 else tint(RUST_SLOT), 1.0, (a[0] as Vector2).y + 7.0)

func draw_site(v):
	draw_people(v)
	var z0 := Color(0, 0, 0, 1)
	for c in carts:
		_draw_cart(v, c)
	if not haul.is_empty():
		_draw_cart(v, haul)
	for d in veins:
		if visible_at(d.p, 50.0):
			var res := int(SEAMS[d.face].res)
			var grown := 1.0 - float(d.t) / REGROW
			v.put("vx_ter_ore_1" if grown >= 1.0 else "vx_ter_ore_0", d.p, 0.0, 1.0 if grown >= 1.0 else 0.55 + 0.35 * grown, tint(res), 0.0, (d.p as Vector2).y + 6.0)
			v.add_light(d.p, 16.0, 62.0, Color(g.db.res(res).color), 0.9 * maxf(0.3, grown))
	# the cages: one is wherever you are not needed, both turn their wheel while you ride
	for i in range(heads.size()):
		if visible_at(heads[i], 170.0):
			var turning: bool = not lift.is_empty() or inmates.any(func(m): return m.cage and (m.path as Array).is_empty())
			v.put("vx_dw_wheel" + ("" if not turning else ["", "_f1", "_f2"][int(t * 9.0) % 3]), heads[i], 0.0, 1.0, tint(RUST_SLOT), 116.0, (heads[i] as Vector2).y + 28.0)
			v.put("vx_dw_cage", (heads[i] as Vector2) - Vector2(0, 0.3 * T), 0.0, 1.0, tint(RUST_SLOT), -10.0 * sin(PI * clampf(float(lift.get("t", 0.0)) / 0.9, 0.0, 1.0)), (heads[i] as Vector2).y + 20.0 - 0.3 * T)
	var fp := at_tile(82.0, 84.4)
	if visible_at(fp, 90.0):
		if blown():
			v.put("vx_ter_ore_0", at_tile(80.6, 83.0), 0.4, 1.0, tint(RUST_SLOT), 0.0, at_tile(0, 83.4).y)
			v.put("vx_ter_ore_0", at_tile(81.4, 86.2), 2.0, 0.9, tint(RUST_SLOT), 0.0, at_tile(0, 86.6).y)
			v.add_light(at_tile(82, 84.4), 12.0, 80.0, Color(0.35, 0.6, 0.75), 0.8)
		else:
			v.put("vx_dw_fall", at_tile(82.4, 84.0), 0.0, 1.0, tint(RUST_SLOT), 0.0, at_tile(0, 84.0).y + 4.0)
			v.put("vx_dw_boards", at_tile(80.4, 85.0), 0.0, 1.0, tint(RUST_SLOT), 0.0, at_tile(0, 85.0).y + 4.0)
		if bool(jail().get("set", false)):
			v.put("vx_dw_keg", at_tile(80.0, 85.8), 0.0, 0.8, z0, 0.0, at_tile(0, 86.0).y)
			v.add_light(at_tile(80.0, 85.8), 16.0, 60.0, Color(1.0, 0.5, 0.2), 1.2 if burning >= 0.0 else 0.5)
	draw_roof(v)
	var u := using()
	if not u.is_empty() and str(u.k) == "drill":
		var to: Vector2 = ((u.v.p as Vector2) - (player.p as Vector2)).normalized()
		v.put("vx_act_tool_drill_%d" % (int(t * 16.0) % 2), (player.p as Vector2) + to * 13.0, to.angle(), 1.0, z0, 17.0 + sin(t * 60.0) * 0.6, player.p.y + to.y * 13.0 + 1.0)
	if bool(jail().get("charge", false)) and not dead:
		var fwd := Vector2.from_angle(float(player.face)) * 9.0
		v.put("vx_dw_keg", (player.p as Vector2) + fwd, float(player.face), 0.55, z0, 17.0, player.p.y + fwd.y + 0.3)
	if alarm:
		v.add_light(player.p + Vector2(0, -60), 60.0, 260.0, Color(1.0, 0.15, 0.1), 0.25 + 0.2 * sin(t * 6.0))

func draw_fx():
	super()
	if not weigh.is_empty():
		var k := minf(1.0, float(weigh.t) / 0.9)
		var p := up_at(at_tile(49.2, 28.8), 66.0)
		fx_node.draw_string(ThemeDB.fallback_font, p + Vector2(-16, 0), "%d" % int(k * float(weigh.w) * 10.0), HORIZONTAL_ALIGNMENT_CENTER, 32.0, 10, Color("#ffd27a"))
