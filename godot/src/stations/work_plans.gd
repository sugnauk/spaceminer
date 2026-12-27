extends "res://src/stations/site_art.gd"
## Company facilities and mining outposts, drawn by hand (docs/SYSTEMS.md,
## work_plans): a data centre, a loader factory and a research campus; an open
## pit, a railhead and a camp in a ravine. The job's seed picks one of them or
## a plan drawn by dice (site_layout.gd _facility, _outpost). An easy job gets a
## smaller part of the place; the pit is too big for one.

const PLACES := {"facility": ["servers", "works", "campus"], "outpost": ["pit", "rails", "cut"]}
const NAMES := {"servers": "the data centre", "works": "the loader factory", "campus": "the research campus",
	"pit": "the open pit", "rails": "the railhead", "cut": "the ravine camp"}

var easy: Array = []       # [what an easy job keeps, its goal room], or nothing
var small := false         # drawing for an easy job

static var only := ""      # tests and screenshots ask for one place ("dice": none)

## The place for this job, "" for a plan drawn by dice.
static func pick(theme: String, tier: int, rng: RandomNumberGenerator) -> String:
	var l: Array = PLACES.get(theme, []).filter(func(n): return n != "pit" or tier > 2)
	if l.is_empty():
		return ""              # no roll: caves, bunkers and the prison stay as they were
	var k := rng.randi() % (l.size() + 1)
	if only != "":
		return only if l.has(only) else ""
	return str(l[k]) if k < l.size() else ""

static func make(n: String, theme: String, tier: int) -> Dictionary:
	var s = load("res://src/stations/work_plans.gd").new()
	s.small = tier <= 2
	s.call(n)
	if s.small and not s.easy.is_empty():
		s.crop(s.easy[0], s.easy[1])
		s.size.x += 3            # rock past the new end wall
	var b: Dictionary = s.plan(theme, tier)
	b.place = n
	return b

func _place(w: int, h: int, from: int, to: int):
	size = Vector2i(w, h)
	start = from
	goal = to

## Ground dug out rather than built: an oval with an uneven rim.
func blob(cx: float, cy: float, ex: float, ey: float, f: String, seed_ := 1, rough := 0.3):
	var nz := FastNoiseLite.new()
	nz.seed = seed_
	nz.frequency = 0.9
	for y in range(maxi(3, int(cy - ey * 1.4)), int(cy + ey * 1.4) + 1):
		for x in range(maxi(3, int(cx - ex * 1.4)), int(cx + ex * 1.4) + 1):
			var u := Vector2((x + 0.5 - cx) / ex, (y + 0.5 - cy) / ey)
			var a := atan2(u.y, u.x)
			if u.length() < 1.0 + rough * nz.get_noise_2d(cos(a) * 1.6 + seed_, sin(a) * 1.6):
				floor_to(x, y, f)

## A room that is part of open ground: known by this rect, no walls of its own.
func mark(x: int, y: int, w: int, h: int, kind: String) -> int:
	var i := _add(Rect2i(x, y, w, h), kind, w * h > 200)
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if tiles.has(Vector2i(xx, yy)):
				body[Vector2i(xx, yy)] = i
	return i

## Another floor for what is floor already.
func paint(x: int, y: int, w: int, h: int, f: String):
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if tiles.has(Vector2i(xx, yy)):
				fl[Vector2i(xx, yy)] = f

## Out in the open the walls are rock, and huts are timber.
func furnish(d):
	if str(d.plan.theme) == "outpost":
		for pr in d.props:
			var n := str(pr[0])
			var north := n.begins_with("vx_int_hull_ew")
			var south := n == "vx_int_wall_low"
			if not (north or south or n == "vx_int_hull_ns"):
				continue
			var k := Vector2i(((pr[1] as Vector2) + (Vector2(0, T * 0.5) if north else (Vector2(0, -T * 0.5) if south else Vector2.ZERO))) / T)
			if not north and not south and not tiles.has(k):
				k.x -= 1
			var f := str(fl.get(k, ROCK))
			if f == ROCK or f == "vx_int_floor_walk" and not north:
				pr[0] = V.tile("vx_pr_rock_wall", k.x, k.y) if north else ("vx_pr_rock_low" if south else "vx_pr_rock_side")
			elif f == "vx_sd_floor_timber":
				pr[0] = V.tile("vx_at_wall_wood", k.x, k.y, 31) if north else ("vx_at_wall_wood_low" if south else "vx_at_wall_wood_low_side")
		back = "vx_int_hull_ew"
	super(d)

# ------------------------------------------------- facility 1: a data centre

func servers():
	tint = Color("#3f566c"); lamp = [L.COLD, L.WHITE]
	hall = "vx_ph_deck"; back = "vx_int_wall_back_white"
	var lob := room(4, 38, 16, 10, "lobby", "vx_int_floor_plaza", 2)
	way([Vector2(12, 39), Vector2(12, 34), Vector2(64, 34)], 4)
	# five halls of machines, hung off one corridor like the teeth of a comb
	var xs := [17, 28, 39, 50]
	for i in range(4):
		var top: int = [10, 10, 13, 10][i]
		room(xs[i], top, 9, 31 - top, "server", "vx_int_floor_grate", 0)
		way([Vector2(xs[i] + 4.5, 30), Vector2(xs[i] + 4.5, 33)], 3)
		for k in range(int((31 - top - 3) / 2.6)):
			for c in range(3):
				if (k + i) % 4 == 3 and c == 1: continue
				p("ch_servers", xs[i] + 1.7 + c * 1.1, top + 2.4 + k * 2.6)
				p("ch_servers", xs[i] + 5.2 + c * 1.1, top + 2.4 + k * 2.6)
		for yy in range(top + 3, 30, 5): light(xs[i] + 4.5, yy, L.CYAN, 0.75, 4.2)
	# doors through between the pairs
	way([Vector2(25.5, 20), Vector2(28.5, 20)], 3); way([Vector2(47.5, 24), Vector2(50.5, 24)], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(36.5, 22), Vector2(39.5, 22)], 3)
	# the cold gallery that runs behind all of them
	way([Vector2(8, 5.5), Vector2(60, 5.5)], 5, "vx_int_floor_grate")
	mark(20, 3, 30, 5, "engine")
	way([Vector2(9.5, 7), Vector2(9.5, 36)], 3, "vx_int_bay_floor")
	for x in [21, 54]: way([Vector2(x, 7), Vector2(x, 11)], 3)
	for k in range(6): p("rn_pump", 16 + k * 7.4, 4.4)
	for k in range(4): p("bd_tanks", 8.9, 12 + k * 5.0, 90)
	for x in range(14, 60, 9): light(x, 6, L.TEAL, 0.8, 5.0)
	# the control room looks out over the hall through glass
	var ops := room(63, 25, 19, 16, "security", "vx_int_floor_plaza", 3)
	for k in range(3): p("ph_screens", 67 + k * 5.2, 26.3)
	for k in range(2):
		p("rn_console", 69.6 + k * 6.4, 30); p("rn_console", 69.6 + k * 6.4, 34.6)
	for k in range(4):
		p("sc_atl_seat", 68.4 + k * 2.8, 32); p("sc_atl_seat", 68.4 + k * 2.8, 36.6)
	light(70, 28, L.CYAN, 0.9, 5.0); light(77, 28, L.CYAN, 0.9, 5.0); light(73, 35, L.SOFT, 0.9, 5.5)
	# power: two generators and their switchgear
	var pw := room(64, 6, 18, 12, "engine", "vx_int_bay_floor", 2)
	way([Vector2(59, 5.5), Vector2(59, 9), Vector2(65, 11)], 3, "vx_int_floor_grate")
	way([Vector2(73, 17), Vector2(73, 26)], 3)
	for y in [9.4, 14.2]:
		p("ph_engine", 70, y); p("ph_engine", 76.4, y)
	p("rn_rack", 80, 7.4); light(70, 12, L.WARM, 1.0, 5.5); light(77, 12, L.HAZARD, 0.8, 4.5)
	# the night crew: a kitchen, a couch, two bunks
	var br := room(26, 39, 14, 9, "mess", "vx_sc_hlx_floor", 0)
	way([Vector2(33, 35), Vector2(33, 40)], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(19.5, 44), Vector2(26.5, 44)], 3)
	p("at_kitchen", 29.2, 40.3); p("int_vending", 37.4, 40.2); p("int_vending", 38.6, 40.2); p("at_dining", 36.4, 44.6); p("decor_sofa", 28.6, 46.4)
	p("at_media", 28.6, 43.8); p("at_plant", 39.2, 47)
	light(30, 43, L.WARM, 1.0, 4.5); light(36.4, 44, L.WARM, 0.9, 4.0)
	var wk := room(45, 39, 13, 9, "lab", "vx_sc_hlx_floor", 0)
	way([Vector2(51.5, 35), Vector2(51.5, 40)], 3)
	p("at_workbench", 48, 40.4); p("at_workbench", 54.6, 40.4); p("at_tool_cart", 47, 44); p("ch_servers", 50.4, 44.4); p("ch_servers", 51.5, 44.4)
	p("int_crate_2x2", 56, 46); p("int_crate_2x2", 56, 44.4); p("gh_steps", 53.6, 44.4)
	light(51, 43, L.WHITE, 0.9, 5.0)
	# lobby
	p("int_counter", 12, 41); p("int_planter_big", 6.8, 40.4); p("int_planter_big", 17.4, 40.4); p("decor_bench", 7.6, 46); p("decor_bench", 16.6, 46)
	light(12, 43, L.SOFT, 1.0, 6.0)
	_place(86, 51, lob, pw)
	easy = [Rect2i(0, 0, 61, 51), wk]

# --------------------------------------------- facility 2: an assembly plant

func works():
	tint = Color("#8a6a34"); lamp = [L.WHITE, L.WARM]
	hall = "vx_int_floor_walk"; back = "vx_int_hull_ew"
	var f := room(5, 14, 66, 22, "atrium", "vx_int_bay_floor", 0)
	paint(5, 24, 66, 2, "vx_int_floor_walk")
	for x in range(5, 71): fl[Vector2i(x, 23)] = "vx_int_floor_line"
	# two lines: frames come in on the left and leave as finished loaders
	for ln in range(2):
		var y: float = [19.6, 30.2][ln]
		for k in range(27):
			p("refinery_conveyor_%d" % (k % 4), 10 + k, y); p("refinery_conveyor_%d" % (k % 4), 40 + k, y)
		for k in range(4): p("fs_frame" if k == 0 else "int_loader_bot", 13 + k * 7.0, y - 0.1, 0, [0.7, 1.4, 1.5, 1.6][k], 5.0, 8.0)
		for k in range(4): p("int_loader_bot", 43 + k * 7.0, y - 0.1, 0, 1.6, 5.0, 8.0)
	for x in [16, 24, 46, 54]:
		p("sm_claw", x, 18.0, 0, 1.0); p("fs_welder", x + 3.4, 21.8)
	for x in [18, 50]:
		p("fs_press", x, 33.6); p("fs_lathe", x + 8, 33.8)
	for x in ([20] if small else [20, 37, 58]):
		p("fs_gantry", x, 19.8, 0, 1.0, 34.0, 60.0); p("fs_gantry", x, 30.4, 0, 1.0, 34.0, 60.0)
	for x in [12, 24, 37, 49, 62]:
		light(x, 20, L.WHITE, 0.9, 5.5); light(x, 31, L.WARM, 0.9, 5.0)
	for k in range(5):
		p("ch_bench", 23 + k * 10.0, 27.4); p("int_crate_1x2", 27 + k * 10.0, 27.4)
	p("bd_tanks", 31, 33.8)
	for k in range(1, 4): p("at_tool_cart", 28 + k * 10, 34.2)
	for x in [8.2, 20.0, 25.4]: p("rn_rack", x, 15.2)
	for k in range(3): p("int_crate_2x2", 6.6, 26.6 + k * 1.7)
	# loading dock: three doors, a truck bed at each
	var dock := room(74, 11, 12, 28, "cargo", "vx_int_hangar_deck", 0)
	for y in [18, 31]: way([Vector2(70, y), Vector2(75, y)], 5, "vx_int_floor_hazard")
	for k in range(3):
		p("int_cargo_box", 83.4, 14.6 + k * 9.0); p("int_cargo_box", 82.0, 14.6 + k * 9.0); p("int_cargo_box", 83.4, 16.0 + k * 9.0)
		p("int_cargo_box", 82, 16.0 + k * 9.0)
		p("int_loader_bot", 78, 14.6 + k * 9.0); light(80, 16 + k * 9.0, L.HAZARD, 0.9, 5.0)
	# offices look down on the floor from the north
	var o1 := room(8, 3, 13, 8, "office", "vx_int_floor_plaza", 0)
	var o2 := room(24, 3, 16, 8, "lab", "vx_sc_hlx_floor", 0)
	var o3 := room(43, 3, 12, 8, "security", "vx_int_floor_plaza", 0)
	var bs := room(58, 2, 16, 8, "office", "vx_rf_parquet", 2)
	for x in [14.5, 32, 49]: way([Vector2(x, 10), Vector2(x, 15)], 3)
	way([Vector2(54, 7), Vector2(59, 7)], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(20.5, 7), Vector2(24.5, 7)], 2)
	way([Vector2(39.5, 7), Vector2(43.5, 7)], 2)
	for x in [11.4, 17.6]:
		p("ph_desk", x, 6.6); p("sc_atl_seat", x, 8.0)
	p("int_locker", 9.4, 3.8); p("int_plant", 20, 3.8); light(14, 6, L.SOFT, 0.9, 5.0)
	# drawing office: the next model on its stand
	p("rf_drawing", 26.4, 5); p("rf_drawing", 37.4, 5); p("at_holo_table", 32, 6.8, 0, 0.8); p("ch_desk", 27, 8.8); p("ch_desk", 37, 8.8)
	light(32, 6.4, L.CYAN, 0.9, 5.0)
	p("ph_screens", 49, 3.8); p("rn_console", 49, 6.4); p("int_weapon_wall", 45, 3.6); p("int_locker", 53.6, 3.8); light(49, 6, L.CYAN, 0.8, 4.5)
	p("ph_desk", 66, 5.0); p("at_bookshelf", 61, 3.0); p("at_bookshelf", 71.4, 3.0); p("rf_safe", 66, 3.0); p("at_rug", 66, 7); p("at_chair_e", 62.4, 6.6)
	p("at_plant", 72.4, 8); light(66, 5, L.WARM, 1.0, 5.0)
	# below: lockers, canteen, the gate house you come in by
	var lob := room(10, 43, 12, 8, "lobby", "vx_int_floor_plaza", 2)
	var lk := room(27, 40, 13, 8, "hab", "vx_sd_floor_tile", 0)
	var cn := room(45, 40, 20, 9, "mess", "vx_sc_hlx_floor", 0)
	way([Vector2(16, 44), Vector2(16, 35)], 4); way([Vector2(33.5, 41), Vector2(33.5, 35)], 3); way([Vector2(55, 41), Vector2(55, 35)], 4)
	way([Vector2(39, 44), Vector2(46, 44)], 3)
	for k in range(8): p("int_locker", 28.4 + k * 1.4, 40.9)
	for k in range(3): p("int_bench", 30 + k * 3.4, 44.6)
	light(33, 43, L.SOFT, 0.9, 5.0)
	p("int_galley", 49, 41); p("int_galley", 51.6, 41); p("int_vending", 62.6, 40.9)
	for k in range(5): p("decor_table_long", 48.6 + k * 3.4, 45.8)
	light(50, 44, L.WARM, 0.9, 5.0); light(60, 44, L.WARM, 0.9, 5.0)
	p("int_counter", 13.6, 45); p("int_locker", 19.6, 44.2); p("int_bench", 19, 48.4); light(16, 46, L.SOFT, 0.9, 4.5)
	_place(89, 53, lob, bs)
	easy = [Rect2i(0, 0, 41, 53), o2]

# ------------------------------------------- facility 3: a research campus

func campus():
	tint = Color("#5a7a66"); lamp = [L.SOFT, L.WARM]
	hall = "vx_int_floor_plaza"; back = "vx_int_wall_back_white"
	# a garden court; the covered walk goes round it and the houses stand off that
	blob(44, 28, 19.4, 12.4, "vx_sm_lawn", 5, 0.0)
	var gd := mark(35, 23, 18, 10, "atrium")
	for a in range(0, 360, 2):
		var q := Vector2(44 + cos(deg_to_rad(a)) * 20.0, 28 + sin(deg_to_rad(a)) * 13.0)
		disc(q.x, q.y, 1.9, "", hall)
	# two paths wander across the lawn and meet at the water
	for u in range(0, 80):
		var x := 25.0 + u * 0.48
		disc(x, 31.0 + sin(u * 0.08) * 3.4, 1.25, "", "vx_rf_pave")
	for u in range(0, 40):
		disc(45.0 + sin(u * 0.14) * 1.6, 16.0 + u * 0.62, 1.25, "", "vx_rf_pave")
	p("fl_pond", 39, 24.4, 0, 1.7)
	for q in [[31, 24], [35, 20.4], [52, 20], [57, 25], [60, 29.6], [33, 36.4], [53, 36], [40, 37.6], [50.4, 23.6], [28.6, 28]]: p("ter_tree_0" if int(q[0]) % 2 else "ter_tree_1", q[0], q[1], 0, 0.8)
	for q in [[49.6, 28.4], [38, 34.4], [54, 31.4]]: p("sm_bed", q[0], q[1], 0, 0.8)
	for q in [[33.6, 28.4], [47.8, 21], [43.4, 20.4], [35, 27.6], [57.6, 32.8], [48.6, 36.8]]: p("fl_fern", q[0], q[1])
	for q in [[36.4, 29.0], [51.6, 33.8], [48.4, 25.6]]: p("decor_bench", q[0], q[1])
	light(41, 26, L.SOFT, 1.1, 9.0); light(52, 26, L.WARM, 0.8, 6.0); light(35, 33, L.WARM, 0.8, 6.0); light(51, 34, L.SOFT, 0.8, 6.0)
	# round laboratory, its instrument in the middle
	var lab := disc(13, 14, 9.0, "lab", "vx_rf_marble")
	way([Vector2(19, 18), Vector2(27, 21)], 4)
	p("fs_scan", 13, 14, 0, 1.3)
	for a in [200, 235, 270, 305, 340]:
		var q := Vector2(13, 14) + Vector2.from_angle(deg_to_rad(a)) * 6.8
		p("ch_bench", q.x, q.y, 0)
	p("sc_atl_med_station", 7, 18.4); p("sc_atl_med_station", 19, 9); light(13, 14, L.CYAN, 1.0, 7.0)
	var goal_ := lab
	if not small:
		# glasshouse
		room(62, 5, 22, 13, "lab", "vx_int_floor_grate", 2)
		way([Vector2(58, 21), Vector2(65, 16)], 4)
		for r in range(3):
			for c in range(4): p("int_planter_big" if (r + c) % 3 else "bh_herbs", 65.6 + c * 4.8, 7.6 + r * 3.6)
		p("wo_plot_lights", 73, 8); light(68, 11, L.TEAL, 0.9, 5.0); light(78, 11, L.SOFT, 1.0, 5.0)
		# stepped offices down the east side
		room(69, 22, 12, 9, "office", "vx_rf_parquet", 0)
		room(66, 34, 12, 9, "server", "vx_int_floor_grate", 0)
		way([Vector2(62, 27), Vector2(70, 27)], 3); way([Vector2(59, 34), Vector2(67, 38)], 3)
		p("ph_desk", 73, 25); p("ph_desk", 77.6, 25); p("at_bookshelf", 72, 22.9); p("at_bookshelf", 75, 22.9); p("sc_atl_seat", 73, 26.4)
		p("sc_atl_seat", 77.6, 26.4); p("at_plant", 80, 29.6); light(75, 26, L.WARM, 1.0, 5.0)
		for r in range(2):
			for c in range(7): p("ch_servers", 68.4 + c * 1.3, 36 + r * 3.0)
		light(72, 38, L.CYAN, 0.9, 5.0)
		# the directors' house across the footbridge
		goal_ = room(71, 47, 14, 9, "office", "vx_rf_parquet", 2)
		way([Vector2(76, 42), Vector2(76, 48)], 3, "vx_rf_metal")
		p("ph_desk", 78, 51); p("rf_safe", 78, 48.0); p("at_bookshelf", 74, 48); p("at_bookshelf", 82, 48); p("at_rug", 78, 53); p("at_sofa_n", 74, 54)
		light(78, 51, L.WARM, 1.0, 5.0)
	# the refectory to the west and south
	var rf := room(4, 28, 15, 11, "mess", "vx_sc_hlx_floor", 0)
	way([Vector2(18, 32), Vector2(26, 31)], 4)
	p("at_kitchen", 7.4, 29.4); p("int_vending", 12, 29.2)
	for k in range(3): p("at_dining", 7.4 + k * 4.0, 34.4)
	light(8, 32, L.WARM, 1.0, 5.0); light(15, 34, L.WARM, 0.9, 5.0)
	var sq := room(20, 44, 11, 8, "security", "vx_int_floor_plaza", 0)
	way([Vector2(27, 45), Vector2(31, 38)], 3)
	p("ph_screens", 25.4, 44.8); p("rn_console", 25.4, 47.6); p("int_weapon_wall", 29.4, 44.6); light(25, 47, L.CYAN, 0.9, 4.5)
	var lob := room(38, 47, 14, 9, "lobby", "vx_int_floor_plaza", 2)
	# a second way into each: round behind whoever holds the first
	way([Vector2(30.5, 49.5), Vector2(38.5, 49.5)], 3)
	way([Vector2(45, 48), Vector2(45, 40)], 5)
	p("int_counter", 45, 49.6); p("int_planter_big", 40.6, 49.4); p("int_planter_big", 49.6, 49.4); light(45, 51, L.SOFT, 1.0, 5.5)
	_place(68 if small else 88, 58, lob, goal_)

# ------------------------------------------------ outpost 1: the open pit

const ROCK := "vx_pr_rock_floor"

func pit():
	tint = Color("#9a5a34"); lamp = [L.SODIUM, L.WARM]
	hall = ROCK; back = "vx_pr_rock_wall"
	blob(46, 28, 33, 20.5, ROCK, 9, 0.2)
	var yd := mark(38, 23, 16, 10, "yard")
	# three benches cut down to the seam, a haul road spiralling in by gaps
	for ring in [[23.0, 14.5, 60.0], [16.0, 10.0, 200.0], [9.5, 5.8, 330.0]]:
		for y in range(3, 55):
			for x in range(8, 86):
				var u := Vector2((x + 0.5 - 46) / ring[0], (y + 0.5 - 28) / ring[1])
				if u.length() >= 1.0: continue
				if absf(wrapf(rad_to_deg(u.angle()) - float(ring[2]), -180.0, 180.0)) < 130.0 / float(ring[0]) + 8.0: continue
				var c := Vector2(x + 0.5, y + 0.5)
				var out_ := func(d: Vector2) -> bool: return Vector2((c.x + d.x - 46) / ring[0], (c.y + d.y - 28) / ring[1]).length() >= 1.0
				if out_.call(Vector2(0, -1)):
					p("pr_rock_wall", c.x, c.y - 0.5); p("pr_rock_low", c.x, c.y - 0.5, 0, 1.0, 20.0, 1.0)
				if out_.call(Vector2(0, 1)): p("pr_rock_low", c.x, c.y + 0.5)
				if out_.call(Vector2(-1, 0)): p("pr_rock_side", c.x - 0.5, c.y)
				if out_.call(Vector2(1, 0)): p("pr_rock_side", c.x + 0.5, c.y)
	for y in range(20, 37):
		for x in range(36, 57):
			if Vector2((x + 0.5 - 46) / 8.0, (y + 0.5 - 28) / 5.0).length() < 1.0: floor_to(x, y, "vx_int_floor_dark")
	for q in [[43, 27], [48.6, 29.6], [46.4, 25.6]]: p("gh_ore", q[0], q[1])
	p("gh_drill", 50, 26.6); p("gh_worklight", 41, 30); p("gh_worklight", 52, 24.6)
	p("wm_crawler_0_p0", 34, 35.4); p("wm_crawler_1_p0", 58, 19.8)
	light(46, 28, L.SODIUM, 1.1, 8.0); light(33, 33, L.HAZARD, 0.8, 5.0); light(60, 20, L.HAZARD, 0.8, 5.0); light(30, 22, L.WARM, 0.8, 5.0)
	light(64, 32, L.WARM, 0.8, 5.0); light(36, 20, L.SODIUM, 0.8, 5.0); light(56, 34.6, L.SODIUM, 0.8, 5.0); light(46, 40, L.WARM, 0.7, 5.0)
	light(24, 30, L.WARM, 0.7, 5.0)
	# crusher and stock heap on the rim, a belt up out of the pit
	for k in range(9): p("wd_belt", 55.0 + k * 2.2, 27.4 - k * 1.5, -34)
	var cr := room(70, 5, 14, 11, "engine", "vx_int_bay_floor", 0)
	way([Vector2(68, 18), Vector2(74, 14)], 4, "vx_int_floor_grate")
	p("rn_hopper", 74, 7.6); p("rn_silo", 80, 8); p("hs_refinery", 77, 12.6); light(76, 10, L.SODIUM, 1.0, 6.0)
	# huts on the rim, each turned to the hole
	var h1 := room(6, 8, 12, 8, "hab", "vx_sd_floor_timber", 0)
	var h2 := room(24, 1, 13, 7, "mess", "vx_sd_floor_timber", 0)
	var h3 := room(4, 33, 11, 9, "store", "vx_int_bay_floor", 0)
	var h4 := room(76, 32, 11, 9, "store", "vx_int_bay_floor", 0)
	way([Vector2(16, 12), Vector2(24, 18)], 3); way([Vector2(31, 6), Vector2(33, 12)], 3); way([Vector2(13, 36), Vector2(21, 33)], 3)
	way([Vector2(77, 36), Vector2(72, 32)], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(9, 15.5), Vector2(9, 33.5)], 3)
	way([Vector2(81, 15.5), Vector2(81, 32.5)], 3)
	for k in range(4): p("int_bunk", 7.4 + k * 1.8, 10.0)
	p("int_locker", 15.6, 8.9); p("int_table", 10, 14); light(12, 12, L.WARM, 1.0, 4.5)
	p("int_galley", 27, 2.1); p("decor_table_long", 28, 5.6); p("decor_table_long", 32.4, 5.6); p("fs_hearth", 35, 3); light(30, 4, L.WARM, 1.0, 5.0)
	for k in range(3): p("rn_rack", 8.4, 34.2 + k * 3.0)
	light(9, 37, L.WARM, 0.8, 4.5)
	for k in range(3):
		p("int_crate_2x2", 79 + k * 1.8, 33.6); p("int_crate_2x2", 79 + k * 1.8, 38.6)
	light(81, 36, L.WARM, 0.8, 4.5)
	var dk := room(39, 51, 16, 9, "dock", "vx_int_hangar_deck", 1)
	way([Vector2(47, 45), Vector2(47, 52)], 5, "vx_int_bay_floor")
	p("int_fuel_cart", 41.4, 53); p("int_cargo_box", 53, 53); light(47, 55, L.HAZARD, 1.0, 6.0)
	_place(92, 62, dk, h1)

# ----------------------------------------------- outpost 2: the railhead

func rails():
	tint = Color("#6a5a3a"); lamp = [L.WARM, L.SODIUM]
	hall = "vx_int_floor_walk"; back = "vx_pr_rock_wall"
	# the line: a long bed of ground with the track down it
	way([Vector2(10, 27), Vector2(82, 27)], 14, ROCK)
	blob(17, 24, 13, 11, ROCK, 3, 0.25)
	var yd := mark(30, 21, 22, 8, "yard")
	var pithead := mark(9, 17, 15, 9, "yard")
	for k in range(56): p("sm_rail", 27.0 + k * 1.1, 30.4, 0, 1, 0, -90)
	for k in range(7): p("gh_ore", 34 + k * 3.4, 30.2, 0, 0.9)
	p("wm_crawler_0_p0", 61, 30.2)
	# the headframe over the shaft, the winding house beside it
	p("wm_headframe_p0", 16, 20.6, 0, 1.3); p("wo_dig_pit", 16, 24.6, 0, 0.9)
	light(16, 23, L.SODIUM, 1.2, 8.0)
	for k in range(6): p("ob_belt_%d" % (k % 3), 22 + k * 1.9, 24.6)
	# a raised platform along the line, sorting shed on it
	paint(32, 20, 44, 6, "vx_int_floor_walk")
	for x in range(32, 76): fl[Vector2i(x, 26)] = "vx_int_floor_hazard"
	for x in [38, 50, 62, 74]:
		p("ob_lamppost", x, 25.0); light(x, 25, L.WARM, 1.0, 5.5)
	for q in [[41, 22], [43, 22], [42, 24], [54, 22.6], [56, 22.6], [66, 22], [68, 22]]: p("int_cargo_box", q[0], q[1])
	p("int_loader_bot", 47, 23.4); p("int_loader_bot", 59.4, 24)
	# the street of huts: north side backs into the hill, no two the same depth
	var a1 := room(33, 9, 12, 8, "hab", "vx_sd_floor_timber", 0)
	var a2 := room(48, 6, 16, 11, "store", "vx_int_bay_floor", 0)
	var a3 := room(68, 10, 11, 7, "mess", "vx_sd_floor_timber", 0)
	for x in [39, 56, 73.5]: way([Vector2(x, 16), Vector2(x, 21)], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(44.5, 13), Vector2(48.5, 13)], 3)
	way([Vector2(63.5, 11), Vector2(68.5, 11)], 2)
	for k in range(4): p("int_bunk", 34.4 + k * 1.8, 11.0)
	p("int_locker", 43.4, 9.9); p("int_table", 40, 14.6); light(39, 13, L.WARM, 1.0, 5.0)
	for k in range(2):
		p("rn_rack", 51 + k * 6, 7.2); p("rn_rack", 51 + k * 6, 11)
	p("rn_hopper", 61.6, 14); light(56, 11, L.SODIUM, 1.0, 5.5)
	p("int_galley", 71, 11); p("int_table", 71, 14.6); p("int_table", 76, 14.6); light(73, 13, L.WARM, 1.0, 4.5)
	# south: the assay office, the engine shed with its pit, tanks
	var s1 := room(20, 37, 11, 8, "office", "vx_sd_floor_timber", 0)
	var s2 := room(36, 37, 21, 10, "engine", "vx_int_bay_floor", 0)
	way([Vector2(25.5, 33), Vector2(25.5, 38)], 3); way([Vector2(46, 33), Vector2(46, 38)], 5)
	# a second way into each: round behind whoever holds the first
	way([Vector2(30.5, 42), Vector2(36.5, 42)], 3)
	p("ph_desk", 25, 40.4); p("at_bookshelf", 22, 38); p("rf_safe", 28.4, 38.2); light(25, 41, L.WARM, 1.0, 4.5)
	p("wm_crawler_1_p0", 46, 42.6); p("fs_lathe", 39, 38.4); p("fs_anvil", 39, 44); p("at_tool_cart", 53, 39.4); p("rn_rack", 53.4, 45.4)
	light(46, 41, L.WHITE, 1.0, 7.0)
	p("bd_tanks", 60, 32.8)
	var dk := room(68, 38, 16, 9, "dock", "vx_int_hangar_deck", 1)
	way([Vector2(76, 32), Vector2(76, 39)], 5, "vx_int_bay_floor")
	p("int_fuel_cart", 70.6, 40); p("int_cargo_box", 82, 40); light(76, 42, L.HAZARD, 1.0, 6.0)
	_place(92, 50, dk, s1)
	easy = [Rect2i(31, 0, 61, 50), a1]

# ------------------------------------- outpost 3: the cut, a camp in a ravine

func cut():
	tint = Color("#7a7466"); lamp = [L.WARM, L.SODIUM]
	hall = ROCK; back = "vx_pr_rock_wall"
	var nz := FastNoiseLite.new(); nz.seed = 21; nz.frequency = 0.06
	var line := [Vector2(8, 46), Vector2(20, 38), Vector2(33, 40), Vector2(45, 30), Vector2(56, 20), Vector2(70, 22), Vector2(84, 11)]
	for k in range(line.size() - 1):
		for s in range(24):
			var q: Vector2 = (line[k] as Vector2).lerp(line[k + 1], s / 24.0)
			disc(q.x, q.y + nz.get_noise_1d(k * 24 + s) * 3.0, 5.0 + nz.get_noise_1d(300 + k * 24 + s) * 3.0, "", ROCK)
	var y1 := mark(17, 35, 12, 7, "yard"); var y2 := mark(40, 27, 12, 7, "yard"); var y3 := mark(63, 18, 12, 7, "yard")
	# a stream of ore: one belt follows the ravine from the face to the pad, and
	# dips under a plate wherever people cross it
	for k in range(1, line.size() - 1):
		var a: Vector2 = line[k]
		var c: Vector2 = line[k + 1]
		var n := int(a.distance_to(c) / 1.9)
		for s in range(n):
			var q := a.lerp(c, float(s) / n) + Vector2(0, -2.2)
			if s == n / 2 or s == n / 2 + 1:
				disc(q.x, q.y, 1.7, "", "vx_int_floor_hazard")
			else:
				p("ob_belt_%d" % (s % 3), q.x, q.y, rad_to_deg((c - a).angle()))
	# the face: where the seam shows and the cutters stand
	blob(83, 11, 8, 6.5, ROCK, 4, 0.3)
	for q in [[86, 8.4], [80.6, 7.6], [88, 12.6]]: p("gh_ore", q[0], q[1], 0, 1.2)
	p("gh_drill", 83.4, 9.6); p("gh_worklight", 79, 13); light(83, 11, L.SODIUM, 1.2, 7.0)
	# huts let into the walls, left and right by turns
	var h1 := room(12, 24, 12, 8, "hab", "vx_sd_floor_timber", 0)
	var h2 := room(31, 45, 12, 8, "mess", "vx_sd_floor_timber", 0)
	var h3 := room(30, 17, 13, 8, "engine", "vx_int_bay_floor", 0)
	var h4 := room(56, 31, 13, 9, "store", "vx_int_bay_floor", 0)
	var h5 := room(50, 4, 12, 8, "office", "vx_sd_floor_timber", 0)
	way([Vector2(18, 31), Vector2(20, 36)], 3); way([Vector2(37, 46), Vector2(36, 41)], 3); way([Vector2(37, 24), Vector2(42, 30)], 3)
	way([Vector2(62, 32), Vector2(61, 24)], 3); way([Vector2(56, 11), Vector2(58, 18)], 3)
	# a second way into each: round behind whoever holds the first
	way([Vector2(23.5, 27), Vector2(27, 27), Vector2(27, 23), Vector2(30.5, 23)], 3)
	way([Vector2(42.5, 20), Vector2(46, 20), Vector2(46, 8), Vector2(50.5, 8)], 3)
	for k in range(4): p("int_bunk", 13.4 + k * 1.8, 26.0)
	p("int_locker", 22.4, 24.9); light(18, 28, L.WARM, 1.0, 4.5)
	p("int_galley", 34, 46.1); p("int_table", 34, 50); p("int_table", 39.4, 50); light(37, 49, L.WARM, 1.0, 4.5)
	p("ph_engine", 34, 20.4); p("rn_tank", 40, 19); p("rn_tank", 40, 22); light(36, 21, L.HAZARD, 1.0, 5.0)
	for k in range(2):
		p("rn_rack", 59.4 + k * 5.4, 32.2); p("int_crate_2x2", 58.4 + k * 8, 37.6)
	light(62, 35, L.WARM, 0.9, 5.0)
	p("ph_desk", 56, 7.4); p("rf_safe", 53, 5.2); p("at_bookshelf", 59, 5.0); light(56, 7, L.WARM, 1.0, 4.5)
	# bridges and lamps strung over the ravine
	for q in [[27, 34], [51, 25], [70, 21]]: p("sd_op_span", q[0], q[1], 0, 1.0, 40.0, 80.0)
	for q in [[14, 41], [25, 38], [38, 36], [49, 25.6], [60, 20], [73, 20]]:
		p("ob_lamppost", q[0], q[1] + 2.6); light(q[0], q[1], L.WARM, 0.9, 5.5)
	p("wm_crawler_0_p0", 45, 33.4); p("int_loader_bot", 24, 41); p("int_crate_2x2", 30, 41.6); p("int_crate_2x2", 28.2, 42)
	var dk := room(3, 47, 15, 9, "dock", "vx_int_hangar_deck", 1)
	p("int_fuel_cart", 5.4, 49); p("int_cargo_box", 16, 53); light(10, 51, L.HAZARD, 1.0, 6.0)
	_place(94, 58, dk, h5)
	easy = [Rect2i(0, 12, 50, 46), h3]
