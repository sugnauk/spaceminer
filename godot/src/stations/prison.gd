extends "res://src/stations/deep_site.gd"
## Gravelock, the Concord's prison, on foot (careers/law.gd keeps the clock).
## One hand-drawn place under the ice of Hoarfrost, the same on every visit:
## two floors of cells over a yard, a mess, a workshop, a laundry and an
## infirmary, and the guards' own rooms round the back.
##
##  * The day (DAY): roll call, work, a meal, yard time, lights out. Inmates
##    go where the hour sends them. Everything you do runs on hold-F uses.
##  * Work cuts the sentence: mop up a spill, wash a load of laundry, carry
##    trays to the tables, stand on your mark at roll call. Your bunk runs the
##    clock law.REST_SPEED times faster instead.
##  * Guards leave you alone until you are somewhere you may not be (OFF), out
##    of your cell after lights out, or doing something you shouldn't. The first
##    time they send you off; after that it is back to your cell and
##    law.CAUGHT_TIME more. Hit one and the alarm rings.
##  * The way out: read the door code off the guards' console (they let you in
##    to mop), key it in behind the laundry, go down the staff corridor to the
##    air plant and smash the vent. The shafts are prison_shafts.gd, the ice
##    outside planets/prison_run.gd.
##  * Knocked out: law.recapture().
##
## Scene mode "prison" (law.ensure_mode()). prison_shafts.gd builds on this, and so does the Clans' (mine_site.gd).
## Coordinates in the tables are tiles from ORIGIN.

const ORIGIN := Vector2(22, 4)
const PR_SLOT := 61                 # Gravelock orange: jumpsuits, cell frames, wall bands
const PR_ORANGE := "#e8661e"
const MARGIN := 9                   # tiles of rock drawn past the edge of the map
const TOP := 46.0                   # height of the upper floor of cells
const FRONT := 15.0                 # row where the cells end and the yard begins
const CELLS := 11
const YOURS := 4                    # your cell
## Rooms: x, y, w, h, floor, name.
const AREAS := [[8, 18, 44, 17, "conc", "The yard"], [8, 15, 44, 3, "deck", "The yard"], [-14, 15, 20, 10, "conc", "Mess hall"], [-14, 28, 20, 10, "plate", "Workshop"],
	[54, 15, 16, 9, "conc", "Laundry"], [54, 27, 16, 7, "conc", "Infirmary"], [8, 38, 13, 8, "post", "Guard station"], [24, 38, 13, 9, "deck", "Intake"],
	[40, 38, 15, 13, "bay", "Vehicle gate"], [58, 38, 17, 13, "plate", "Air plant"], [72, 17, 3, 21, "deck", "Staff corridor"],
	[6, 20, 2, 3, "deck", "Passage"], [6, 30, 2, 3, "deck", "Passage"], [52, 19, 2, 3, "deck", "Passage"], [52, 29, 2, 3, "deck", "Passage"], [70, 18, 2, 2, "deck", "Laundry"],
	[28, 35, 4, 3, "deck", "Passage"], [13, 35, 2, 3, "deck", "Passage"], [37, 41, 3, 3, "deck", "Passage"], [21, 41, 3, 2, "deck", "Passage"]]
const OFF := ["Guard station", "Vehicle gate", "Air plant", "Staff corridor"]
## Name, seconds.
const DAY := [["Roll call", 20.0], ["Work", 110.0], ["Meal time", 45.0], ["Yard time", 45.0], ["Lights out", 40.0]]
const ROLL := 0
const WORK := 1
const MEAL := 2
const YARD := 3
const NIGHT := 4

const FURNITURE := [["vx_int_counter", -4, 16.4], ["vx_int_galley", -9, 15.9], ["vx_ph_mess", -10, 19.4], ["vx_ph_mess", -4, 19.4], ["vx_ph_mess", 2, 19.4], ["vx_ph_mess", -10, 22.8], ["vx_ph_mess", -4, 22.8], ["vx_ph_mess", 2, 22.8],
	["vx_int_craft_bench", -11, 29.4], ["vx_int_craft_bench", -6, 29.4], ["vx_int_craft_bench", -1, 29.4], ["vx_int_tool_wall", 3.4, 28.8], ["vx_int_crates", -12.4, 35.6], ["vx_int_crates", -10.4, 35.8], ["vx_ph_trolley", -4, 33.4], ["vx_ph_tank", 3, 35.4], ["vx_ph_desk", -7, 35],
	["vx_ph_laundry", 56, 16.4], ["vx_ph_laundry", 58.6, 16.4], ["vx_ph_laundry", 61.2, 16.4], ["vx_ph_laundry", 63.8, 16.4], ["vx_ph_trolley", 57, 20.6], ["vx_ph_trolley", 61, 21.4], ["vx_int_locker", 67, 15.9], ["vx_int_locker", 68.6, 15.9],
	["vx_int_med_bed", 56, 29], ["vx_int_med_bed", 59, 29], ["vx_int_med_bed", 62, 29], ["vx_int_med_station", 66, 27.8],
	["vx_ph_screens", 14.5, 38.5], ["vx_ph_console", 14.5, 42], ["vx_ph_rack", 10.4, 38.8], ["vx_int_locker", 19, 38.8], ["vx_int_locker", 20.2, 38.8],
	["vx_int_counter", 30.4, 43], ["vx_int_locker", 25, 38.9], ["vx_int_locker", 26.4, 38.9], ["vx_int_crates", 34.6, 39.6], ["vx_int_bench", 26.4, 45],
	["vx_int_crates", 42, 39.6], ["vx_int_crates", 44, 39.6], ["vx_int_crates", 43, 41], ["vx_int_bay_console", 47, 39.4], ["vx_city_crawler", 49, 45.6], ["vx_int_crates", 41.6, 49],
	["vx_ph_tank", 60, 40.4], ["vx_ph_tank", 62.6, 40.4], ["vx_cd_steamer", 65.6, 40.6], ["vx_cd_fan", 62, 47], ["vx_cd_fan", 66, 47], ["vx_ter_tanks", 71.4, 49.4], ["vx_ph_tank", 69.2, 42.2],
	["vx_int_bench", 24, 32], ["vx_int_bench", 36, 32], ["vx_int_table", 18, 22], ["vx_int_table", 42, 28], ["vx_pr_floodlight", 22, 20], ["vx_pr_floodlight", 38, 20], ["vx_int_counter", 45, 20]]
const TOWER := Vector2(30, 25)
## Painted lights: x, y, radius in tiles, r, g, b, strength.
const POOLS := [[-10, 20, 6, 1.0, 0.78, 0.5, 1.0], [0, 20, 6, 1.0, 0.78, 0.5, 1.0], [-9, 32, 6, 1.0, 0.68, 0.36, 1.0], [1, 32, 6, 1.0, 0.68, 0.36, 1.0], [58, 19, 6, 0.8, 0.94, 1.0, 0.95], [66, 19, 5, 0.8, 0.94, 1.0, 0.95],
	[58, 30, 5, 0.85, 1.0, 0.92, 1.0], [65, 30, 5, 0.85, 1.0, 0.92, 1.0], [14.5, 41.5, 6, 0.4, 0.8, 1.0, 1.1], [30, 41, 6, 0.95, 0.95, 0.85, 1.0], [46, 44, 7, 0.8, 0.9, 1.0, 0.9], [58, 44, 7, 0.8, 0.9, 1.0, 1.0], [69, 44, 7, 0.8, 0.9, 1.0, 0.9],
	[73.5, 22, 4, 0.4, 0.75, 1.0, 0.9], [73.5, 32, 4, 0.4, 0.75, 1.0, 0.9], [30, 25, 7, 0.7, 0.88, 1.0, 1.0], [18, 23, 6, 1.0, 0.88, 0.66, 0.8], [42, 27, 6, 1.0, 0.88, 0.66, 0.8], [18, 31, 5, 0.9, 0.95, 1.0, 0.7], [30, 32, 5, 1.0, 0.9, 0.7, 0.8], [46, 21, 4, 1.0, 0.8, 0.5, 0.8]]

## Where the inmates are at each hour: x, y, facing, what they do.
const AT_WORK := [[-11, 30.5, -1.5, "work"], [-6, 30.5, -1.5, "work"], [-1, 30.5, -1.5, "work"], [58.6, 17.9, -1.5, "work"], [63.8, 17.9, -1.5, "work"], [24.6, 27.2, 0.6, "sweep"], [33.8, 29.6, 2.6, "sweep"], [-7.6, 21.2, 0.4, "sweep"],
	[17.2, 22.9, 0.0, "talk"], [18.9, 22.9, 3.1, "talk"], [41, 28.9, 0.1, "talk"], [43, 28.9, 3.0, "talk"], [36.8, 23, 2.0, "watch"], [45, 21.5, -1.5, "queue"], [10, 31, 0.8, "talk"], [11.4, 31.3, 3.6, "talk"]]
const IN_YARD := [[17.2, 22.9, 0.0, "talk"], [18.9, 22.9, 3.1, "talk"], [18, 20.9, 1.5, "watch"], [41, 28.9, 0.1, "talk"], [43, 28.9, 3.0, "talk"], [23, 29, 0.6, "talk"], [24.4, 29.4, 3.4, "talk"], [36.8, 23, 2.0, "watch"], [27, 32.4, 0.0, "watch"], [33, 32.4, 3.1, "watch"],
	[12, 25, 0.4, "watch"], [47, 24, 2.8, "watch"], [10, 31, 0.8, "talk"], [11.4, 31.3, 3.6, "talk"], [21.5, 19, 1.5, "watch"], [45, 21.5, -1.5, "queue"]]
const TABLES := [[-10, 19.4], [-4, 19.4], [2, 19.4], [-10, 22.8], [-4, 22.8], [2, 22.8]]
const STAFF := [["medic", 64.4, 30.4, 2.4, "watch"], ["chef", -4, 15.6, 1.5, "serve"], ["officer", 45, 19, 1.5, "serve"], ["officer", 30.4, 42, 1.5, "serve"]]
## Guards walk from point to point and stop at each: x, y, seconds, facing.
const ROUNDS := [
	[[14.5, 43.8, 20.0, -1.5], [19.2, 44.6, 0.5, 0.0], [23.0, 42.0, 0.5, 0.0], [27.2, 41.2, 13.0, 0.2], [23.0, 42.0, 0.5, 3.1], [19.2, 44.6, 0.5, 3.1]],
	[[73.5, 18.6, 3.0, -1.5], [73.5, 36.5, 0.5, 1.5], [70.8, 45.4, 2.0, 2.6], [64.0, 44.0, 4.0, 3.1], [59.6, 44.2, 5.0, 1.5], [70.8, 45.4, 0.5, 0.0], [73.5, 36.5, 0.5, -1.5]],
	[[4.4, 24.0, 7.0, 3.6], [-12.6, 24.2, 7.0, 0.2]],
	[[4.2, 32.4, 9.0, 2.8], [-9.0, 31.6, 5.0, 1.2]],
	[[68.4, 20.6, 8.0, 3.0], [55.6, 22.4, 6.0, 0.0]],
	[[26.0, 21.6, 6.0, 1.5], [44.0, 22.6, 6.0, 2.2], [35.0, 18.0, 5.0, 1.5]],
	[[40.0, 32.8, 6.0, 3.4], [14.0, 32.8, 6.0, 0.0], [9.6, 26.0, 5.0, 0.2]],
	[[45.0, 44.0, 9.0, 2.0], [52.6, 48.6, 6.0, 3.4]]]
const SPILLS := [[25, 27.4], [33.4, 28.6], [13, 27.6], [21, 18.4], [46.6, 30.4], [-6.6, 21.2], [-1, 21.2], [0, 24.4], [58.4, 22.6], [66, 21.8], [30.6, 36.6], [-8, 32.4], [66, 32.4], [38, 20.8]]
const STATION_SPILL := Vector2(18.2, 43.0)
const MOP_T := 5.0
const MOP_PAY := 6                 # merits (law.MERIT_SECONDS each)
const WASH_PAY := 9
const TRAY_PAY := 4
const ROLL_PAY := 6
const WASH_T := 9.0
const SPILL_GAP := 9.0
const SPILLS_OPEN := 5
const TRAYS := 8                   # who wants one, at a meal
const WARN_T := 7.0                # s to get out after you have been told
const FORGET := 60.0               # s until they give you another warning
const GIVE_UP := 22.0              # s out of sight before an alarm dies down
const DOOR_T := 9.0                # the locked door stands open this long
const VENT_T := 4.5
const SOLES := 0.5                 # what soft soles do to how fast you are noticed
const NAMES := ["Rook", "Benny Sall", "Ma Teague", "Ozzie Venn", "Kit Darrow", "Juno Pike", "Old Fenn", "Dax Orlo", "Sister Vey", "Pim", "Harl Coster", "Nadia Roe", "Tully", "Big Ansel", "Wren Aker", "Mox"]
const SAY := ["Short stretch? Then work it off. Nobody ever ran and came out ahead on a short stretch.", "The one at the console walks over to intake every so often. Leaves the door code up on his screen.",
	"They send us in to mop the guard station too. Eyes open while you're there.", "The door behind the laundry goes down to the air plant.", "That vent in the air plant is rusted right through.",
	"Fans in the shafts slow down every few seconds. That's when you slide across.", "Guards leave a crawler up on the ice with the key in. Lazy.", "Run and your name stays in the records. Somebody has to go in and wipe it.",
	"Stand on your mark at roll call. They count it for you.", "Wash a load, fold a load. Day goes quicker.", "Sleep if you like. Work's faster.", "He sells soft soles at that counter. Guards never ask why.",
	"Hit a guard and the whole place comes down on you.", "Lights out means in your cell. They do look.", "I've got nine years. What have you got?", "The watch tower can't see into the laundry."]

## On a long stretch somebody lets you in on the way out: a mission of its own
## (jail().plan: 1 they want a word, 2 you are on it). See the job by job
## text in step_text(); it is as open to a short stretch, only unannounced.
const FIXER := 6                   # Old Fenn
const WAY_COL := Color("#7fd3ff")   # the job markers are yellow
const TIP_T := 14.0                # s in the block before the word reaches you
const PLAN_SAY := "%d minutes? No. Listen. There's a vent in the air plant, rusted through, and it goes all the way up to the ice. You need the door code first. Tell nobody."

var sly: Array = ["code", "door", "vent"]       # the uses no guard forgives
var tip_t := 0.0
var upper: Array = []              # the upper floor, taken off while you stand in the cells
var cells: Array = []              # {x, p, front, shut}
var inmates: Array = []            # {who, name, say, p, face, walk, moving, k, path, at, wants, fed}
var staff: Array = []
var pools: Array = []              # painted lights: [p, radius, colour, strength]
var spills: Array = []
var spill_t := 2.0
var washers: Array = []
var phase := -1
var phase_t := 0.0
var carry := ""                    # what you have in your hands: dirty, clean, tray
var warned := -99.0                # when a guard last sent you off
var lost_t := 0.0
var fade := 0.0                    # black, on the way back to your cell
var fading := {}
var door := {}
var door_t := 0.0
var bunk_p := Vector2.ZERO
var vent_p := Vector2.ZERO
var code_said := false
var say_t := -9.0

# --------------------------------------------------------------- the place

func setup(game, o := {}):
	o = o.duplicate()
	o.mission = own_mission()
	super.setup(game, o)
	crates.clear()

## Whose prison this is.
func own_mission() -> Dictionary:
	return prison_mission()

static func prison_mission() -> Dictionary:
	return {"type": "prison", "foe": "guard", "tier": 1, "seed": 4401, "illegal": false,
		"name": "Gravelock", "site": "Gravelock prison", "wi": -1, "reward": 0}

func tier_n() -> int:
	return 1

func theme_name() -> String:
	return "hulk"

func site_theme() -> String:
	return "hulk"

func spawn_allies():
	pass                           # your hired crew don't follow you inside

func law():
	return g.law

func jail() -> Dictionary:
	return law().st().prison

func spot(x: float, y: float) -> Vector2:
	return (Vector2(x, y) + ORIGIN) * T

## Rock overhead and all round: nothing to see past the walls.
func _below():
	below = Node2D.new()
	below.show_behind_parent = true
	below.draw.connect(func():          # a hair's gap between two floor tiles must not show black
		for r in AREAS:
			below.draw_rect(Rect2(spot(r[0], r[1]), Vector2(r[2], r[3]) * T), Color("#30363a")))
	world.add_child(below)

func air_sky() -> Dictionary:
	return {}

func dress_up():
	read_city()
	side = "concord"
	bs = {"name": "", "hall": "#4c5157", "theme": "hulk", "posts": []}
	vox.set_tint(RUST_SLOT, Color("#4c5157"))
	vox.set_tint(PR_SLOT, Color(PR_ORANGE))
	vox.set_tint(g.personal.SLOT_SUIT, Color(PR_ORANGE))   # your jumpsuit

func generate():
	dress_up()
	mw = 100
	mh = 60
	gr = Grid.new(mw, mh)
	for a in AREAS:
		_area(a)
		if not names.has(a[5]):
			names.append(a[5])
	names.append("Cells")
	for k in range(CELLS):
		_area([8 + k * 4, 12, 3, 3, "cell", "Cells"])
	settle(names)
	for nm in names:
		bs.posts.append([nm, 0])
	hatch = spot(30, 46)
	exit_p = hatch
	way_out = [{"k": "hatch", "p": hatch, "name": "", "go": ""}]
	objective = {"kind": "hulk", "p": hatch, "done": false, "taken": false}
	_walls()
	_cells()
	_fill()
	_uses()
	_people()
	player.p = home_p()
	phase = -1
	_new_phase(int(jail().get("phase", WORK)))

func _area(a: Array):
	for y in range(a[3]):
		for x in range(a[2]):
			gr.put(int(a[0]) + x + int(ORIGIN.x), int(a[1]) + y + int(ORIGIN.y), 0.0, a[4], a[5])

func lay(nm: String, p: Vector2, z: float, order: float, slot := RUST_SLOT):
	statics.append([nm, p, 0.0, slot, z, order])

func rise(nm: String, p: Vector2, dy: float, slot := RUST_SLOT, z := 0.0):
	props.append([nm, p, 0.0, slot, z, p.y + dy])

func _walls():
	var near_floor := {}
	for q: Vector2i in tiles:
		for v in range(-2, 3):
			for u in range(-2, 3):
				near_floor[q + Vector2i(u, v)] = true
	for x in range(-MARGIN, mw + MARGIN):
		for y in range(-MARGIN, mh + MARGIN):
			if gr.at(x, y) != Grid.VOID:
				continue
			var q := Vector2i(x, y)
			mass[q] = true
			var r := q - Vector2i(ORIGIN)
			var p := (Vector2(q) + Vector2(0.5, 0.5)) * T
			var hides: bool = gr.at(x, y - 1) != Grid.VOID or gr.at(x, y - 2) != Grid.VOID
			if r.y >= 12 and r.y < 15 and r.x >= 8 and r.x < 52:
				rise("vx_ph_wall_block", p, T * 0.4)          # between two cells
				continue
			var tall: float = 8.0 if hides else 34.5
			if near_floor.has(q):
				lay("vx_ph_hull", p, tall, -5000.0 + y * T + (400.0 if not hides else 0.0))
				if hides or gr.at(x, y + 1) != Grid.VOID or gr.at(x + 1, y) != Grid.VOID or gr.at(x - 1, y) != Grid.VOID:
					rise("vx_ph_wall_" + ("steel" if r.y >= 36 else "block") + ("_low" if hides else ""), p, T * 0.4)
			else:
				lay(Vary.tile("vx_pr_rock_floor", x, y), p, tall, -5000.0 + y * T + (400.0 if not hides else 0.0), PR_SLOT)
	for q: Vector2i in tiles:
		var nm: String = gr.model(q.x, q.y)
		var m: String = {"conc": Vary.tile("vx_pr_conc", q.x, q.y), "deck": pick("vx_ph_block", 4, q.x, q.y, 24), "cell": "vx_ph_cell", "plate": pick("vx_ph_plate", 3, q.x, q.y, 15),
			"post": pick("vx_ph_post", 3, q.x, q.y, 9), "bay": "vx_int_hangar_deck"}[nm]
		lay(m, (Vector2(q) + Vector2(0.5, 0.5)) * T, -1.5, -10000.0 + q.y * T, PR_SLOT if nm == "conc" else RUST_SLOT)

## Two floors of cells. The upper one is for looking at.
func _cells():
	var y0 := (FRONT + ORIGIN.y) * T
	var up := func(nm: String, p: Vector2, order: float, z := TOP):
		upper.append([nm, p, 0.0, RUST_SLOT, z, order])
	for x in range(8, 52):
		for y in range(12, 15):
			up.call(pick("vx_ph_deck", 4, x, y, 24), spot(x + 0.5, y + 0.5), y0 - 1.0 + y * 0.05)
		for y in range(9, 12):
			up.call("vx_ph_cell", spot(x + 0.5, y + 0.5), y0 - 21.0 + y * 0.05)
		up.call("vx_ph_wall_block", spot(x + 0.5, 8.5), y0 - 24.0)
		up.call("vx_rn_rail_s", spot(x + 0.5, 15.0) + Vector2(0, -2), y0 + 3.0)
		up.call("vx_rn_side_walk", spot(x + 0.5, 15.0) + Vector2(0, -2), y0 + 2.0, TOP - 21.0)
	for k in range(CELLS):
		var x := 9.5 + k * 4
		var c := {"x": spot(x, 0).x, "p": spot(x, 13.6), "front": Rect2(spot(x - 1.5, FRONT) - Vector2(0, 3), Vector2(3 * T, 6)), "shut": false}
		cells.append(c)
		rise("vx_ph_bunk", spot(x - 0.8, 13.5), 10.0)
		covers.append(Rect2(spot(x - 0.8, 13.5) - Vector2(9, 24), Vector2(18, 42)))
		up.call("vx_ph_bars", spot(x, 12.0), y0 - 0.2)
		up.call("vx_ph_bunk", spot(x - 0.8, 10.5), y0 - 16.0)
		for y in range(9, 12):
			up.call("vx_ph_wall_block_low", spot(x + 2.0, y + 0.5), y0 - 14.0 + y)
	bunk_p = spot(9.5 + YOURS * 4 - 0.8, 13.5)

## How much floor a piece of furniture takes up.
func _size(nm: String) -> Vector2:
	var sp = vox.sprite(nm)
	if sp == null:
		return Vector2(24, 18)
	return Vector2(float(sp.w), float(sp.h)) * V * float(sp.get("fine", 1.0))

func set_down(nm: String, p: Vector2):
	rise(nm, p, 10.0, PR_SLOT if nm.begins_with("vx_pr") else RUST_SLOT)
	var sz := _size(nm) * Vector2(0.86, 0.74)
	var box := Rect2(p - sz * 0.5, sz)
	(solids if nm in ["vx_ph_tank", "vx_int_locker", "vx_ph_rack", "vx_ph_screens", "vx_city_crawler", "vx_ter_tanks", "vx_int_med_station"] else covers).append(box)

## Low things along a way out, left and right of it by turns, `gap` apart: to
## vault at a run (onfoot/vault.gd). Each leaves room to walk past, and stays
## clear of whatever you use. way: points in world units; pieces: [model,
## footprint broadside to whoever goes north or south]; off: how far to the side.
## Returns how many went down.
func hurdles(way: Array, pieces: Array, gap: float, off: float, skip := []) -> int:
	var n := 0
	var due := gap
	var gone := 0.0
	for i in range(1, way.size()):
		var a: Vector2 = way[i - 1]
		var d: Vector2 = (way[i] as Vector2) - a
		var u := d.normalized()
		while due < gone + d.length():
			var at := a + u * (due - gone)
			due += T
			var tall := absf(u.y) >= absf(u.x)
			var side := Vector2(1, 0) if tall else Vector2(0, 1)
			var pc: Array = pieces[n % pieces.size()]
			var sz: Vector2 = pc[1] if tall else Vector2(pc[1].y, pc[1].x)
			for sg in [1.0, -1.0] if n % 2 else [-1.0, 1.0]:
				var p := at + side * float(sg) * off
				if skip.any(func(q): return (q as Vector2).distance_to(p) < 84.0) or uses.any(func(q): return (q.p as Vector2).distance_to(p) < 70.0) or not _clears(p, sz, Vector2(0, 1) if tall else Vector2(1, 0)):
					continue
				props.append([pc[0], p, 0.0 if tall else PI * 0.5, RUST_SLOT, 0.0, p.y + 4.0])
				covers.append(Rect2(p - sz * 0.5, sz))
				n += 1
				due += gap - T
				break
		gone += d.length()
	return n

## Floor under all of it, room to run up and to land, and a way past one end.
func _clears(p: Vector2, sz: Vector2, u: Vector2) -> bool:
	var side := Vector2(u.y, u.x)
	var a := sz.dot(side) * 0.5
	var run := sz.dot(u) * 0.5 + 30.0
	var near := Rect2(p - sz * 0.5, sz).grow(10.0).expand(p + u * run).expand(p - u * run)
	if (solids + covers).any(func(q): return (q as Rect2).intersects(near)):
		return false
	for k in [-run, run]:
		if blocked(p + u * float(k), 7.0):
			return false
	for q in [p, p + side * (a - 5.0), p - side * (a - 5.0)]:
		if not floor_at(q):
			return false
	return [-1.0, 1.0].any(func(sg): return not blocked(p + side * float(sg) * (a + 9.0), 7.0))

func _fill():
	for f in FURNITURE:
		set_down(f[0], spot(f[1], f[2]))
	for x in [27, 33]:
		lay("vx_int_mat", spot(x, 32.6), 0.0, -9000.0)
	solids.append(Rect2(spot(TOWER.x, TOWER.y) - Vector2(30, 24), Vector2(60, 46)))
	vent_p = spot(73.0, 44.6)
	lay("vx_ph_hatch", vent_p, 0.4, -8200.0)
	door = {"p": spot(70.8, 19.0), "r": Rect2(spot(70.6, 18), Vector2(10, 2 * T))}
	covers.append(door.r)
	bars.append(door.r)
	for l in POOLS:
		pools.append([spot(l[0], l[1]), l[2], Color(l[3], l[4], l[5]), l[6]])
	for x in range(10, 52, 6):
		pools.append([spot(x, 16.4), 3.2, Color(0.78, 0.9, 1.0), 0.8])
		pools.append([spot(x, 11), 3.0, Color(1.0, 0.85, 0.6), 0.6])
	for x in [56, 58.6, 61.2, 63.8]:
		washers.append({"p": spot(x, 16.4), "t": -1.0})

# --------------------------------------------------------------- the people

func _people():
	for k in range(NAMES.size()):
		inmates.append({"who": Folk3.make("inmate", hash([4401, k])), "name": NAMES[k], "say": SAY[k], "p": Vector2.INF, "face": 0.0, "walk": 0.0, "moving": false, "k": k,
			"path": [], "at": [], "wants": false, "fed": false, "due": -1.0})
	for l in STAFF:
		staff.append([Folk3.make(l[0], hash([l[1], l[2]])), spot(l[1], l[2]), l[3], l[4]])
	for i in range(ROUNDS.size()):
		var beat: Array = ROUNDS[i]
		var p := spot(beat[0][0], beat[0][1])
		var e := spawn_enemy(p, names.find(gr.place(floori(p.x / T), floori(p.y / T))), "")
		e.p = p
		e.street = Folk3.make("officer", hash([4401, "guard", i]))
		e.beat = beat.map(func(b): return [spot(b[0], b[1]), b[2], b[3]])
		e.i = 0
		e.stay = float(beat[0][2]) * rng.randf_range(0.3, 1.0)
		e.face = float(beat[0][3])
		e.notice = 0.0

## Where inmate k belongs at this hour: [place, facing, what they do].
func place_of(k: int, ph: int) -> Array:
	match ph:
		ROLL:
			var c: int = k if k < YOURS else k + 1
			var row := 0 if c < CELLS else 1
			return [spot(9.5 + (c % CELLS) * 4 + (1.2 if row == 1 else 0.0), 16.4 + row * 1.2), 1.5, "wait"]
		WORK:
			return [spot(AT_WORK[k][0], AT_WORK[k][1]), AT_WORK[k][2], AT_WORK[k][3]]
		MEAL:
			if k < 12:                                   # the far side of every table, then the near side of the front row
				var tb: Array = TABLES[k % 6]
				return [spot(tb[0] + (-1.0 if k < 6 else 1.0), tb[1] - 1.25), 1.5, "sit"]
			var near_t: Array = TABLES[3 + k % 3]
			return [spot(near_t[0] + (-1.0 if k < 15 else 0.0), near_t[1] + 1.35), -1.5, "sit"]
		YARD:
			return [spot(IN_YARD[k][0], IN_YARD[k][1]), IN_YARD[k][2], IN_YARD[k][3]]
	var c: int = (k if k < YOURS else k + 1) % CELLS
	if c == YOURS:
		c += 1
	return [spot(9.5 + c * 4 + (0.5 if k < CELLS - 1 else -0.1), 13.7 if k < CELLS - 1 else 14.3), 1.5, "wait"]

func _step_inmates(dt: float):
	for m in inmates:
		m.moving = false
		if float(m.due) >= 0.0:
			m.due = float(m.due) - dt
			if float(m.due) > 0.0:
				continue
			m.due = -1.0
			m.path = foot_path(m.p, m.at[0])
		if (m.path as Array).is_empty() or alarm:
			continue
		var to: Vector2 = m.path[0]
		var d: Vector2 = to - (m.p as Vector2)
		var n := 58.0 * dt
		if d.length() <= n:
			m.p = to
			m.path.pop_front()
			if m.path.is_empty():
				m.face = m.at[1]
			continue
		m.p = (m.p as Vector2) + d.normalized() * n
		m.walk = float(m.walk) + n
		m.moving = true
		m.face = lerp_angle(float(m.face), d.angle(), minf(1.0, dt * 9.0))

# ------------------------------------------------------------------ the day

func _new_phase(ph: int):
	var first := phase < 0
	if phase == ROLL and on_mark():
		law().add_merits(ROLL_PAY)
		g.notify("Counted at roll call: %d s off your sentence" % int(ROLL_PAY * law().MERIT_SECONDS), Color("#8fe07a"))
	var was := phase
	phase = ph
	phase_t = float(DAY[ph][1])
	jail().phase = ph
	for m in inmates:
		m.at = place_of(m.k, ph)
		m.wants = ph == MEAL and int(m.k) < TRAYS
		m.fed = false
		if first:
			m.p = m.at[0]
			m.face = m.at[1]
			m.path = []
		else:
			m.due = 0.12 * float(m.k)          # one way-finding a frame at most
	if carry == "tray" and ph != MEAL:
		carry = ""
	if ph == NIGHT or was == NIGHT:
		if ph != NIGHT:
			_shut_cells(false)
		if not first:
			relight()
	if ph == WORK and not alarm:
		var k := spills.filter(func(s): return s.has("station"))
		if k.is_empty():
			_spill(spot(STATION_SPILL.x, STATION_SPILL.y), true)
	if not first:
		g.audio.play("ui_tab" if g.audio.has_method("play") else "tick", Vector2.ZERO, -4.0)
		g.notify(["Roll call: stand on the mark in front of your cell", "Work: mop the spills, or wash a load in the laundry", "Meal time: carry trays from the mess counter", "Yard time", "Lights out: be in your cell"][ph], Color("#a7e2d6"))

## The bars close on everyone else's cells once they are in.
func _shut_cells(on: bool):
	for k in range(cells.size()):
		var c: Dictionary = cells[k]
		if k == YOURS or bool(c.shut) == on:
			continue
		c.shut = on
		if on:
			block(c.front)
		else:
			unblock(c.front)

## Where you wake up, and where they take you back to.
func home_p() -> Vector2:
	return spot(9.5 + YOURS * 4 + 0.6, 14.2)

func mark_p() -> Vector2:
	return spot(9.5 + YOURS * 4, 16.4)

func on_mark() -> bool:
	return (player.p as Vector2).distance_to(mark_p()) < 34.0

func in_cell() -> bool:
	return (player.p as Vector2).y < (FRONT + ORIGIN.y) * T + 8.0 and absf(player.p.x - float(cells[YOURS].x)) < T * 1.7

func _step_day(dt: float):
	phase_t -= dt * (law().REST_SPEED if resting() else 1.0)
	if phase == NIGHT and not cells[0].shut and inmates.all(func(m): return (m.path as Array).is_empty() and float(m.due) < 0.0):
		_shut_cells(true)
	if phase_t <= 0.0:
		_new_phase((phase + 1) % DAY.size())
	spill_t -= dt
	if spill_t <= 0.0 and phase != NIGHT:
		spill_t = SPILL_GAP
		if spills.size() < SPILLS_OPEN:
			var l: Array = SPILLS.filter(func(q): return spills.all(func(s): return (s.p as Vector2).distance_to(spot(q[0], q[1])) > 60.0))
			if not l.is_empty():
				var q: Array = l[rng.randi() % l.size()]
				_spill(spot(q[0], q[1]))
	for w in washers:
		if float(w.t) > 0.0:
			w.t = maxf(0.0, float(w.t) - dt)

func _spill(p: Vector2, station := false):
	var s := {"p": p, "v": rng.randi() % 2}
	if station:
		s.station = true
	s.use = use("mop", p + Vector2(0, 4), MOP_T, "Mop the floor", "Mopping", {"s": s, "mark": true})
	spills.append(s)

# ------------------------------------------------------------------- the uses

# ------------------------------------------------------------- the way out

func way_n() -> int:
	return int(jail().get("plan", 0))

func fixer() -> Dictionary:
	return inmates[FIXER]

func _step_plan(dt: float):
	if way_n() != 0 or not law().long_stretch() or alarm or phase == NIGHT or not fading.is_empty() or resting():
		return
	tip_t += dt
	if tip_t < TIP_T:
		return
	jail().plan = 1
	law().tell({"id": "tipoff", "icon": "cell", "col": Color("#ffd27a"), "cap": "%s  ·  mission" % str(law().house().title), "title": "A way out", "secs": 11.0,
		"body": "%d minutes is a long time in here. %s wants a word with you, away from the guards." % [ceili(law().sentence() / 60.0), str(fixer().name)],
		"facts": [["cell", "Follow the marker to %s and talk" % str(fixer().name)], ["badge", "Or work your sentence off. That stays open"]]})

func _start_plan():
	jail().plan = 2
	g.audio.play("discover", Vector2.ZERO, -4.0)
	law().tell({"id": "tipoff", "icon": "cell", "col": Color("#ffd27a"), "cap": "%s  ·  mission started" % str(fixer().name), "title": "Break out of Gravelock", "secs": 14.0,
		"body": PLAN_SAY % ceili(law().sentence() / 60.0),
		"facts": [["scan", "Read the door code off the console in the guard station. The guard there walks over to intake now and then"], ["cell", "Take the staff door behind the laundry and smash the vent in the air plant"],
			["badge", "Seen where you shouldn't be, you get one warning. After that it is your cell and a minute more"]]})

## What to do next on the way out, and where ([] when you are on no such thing).
func step_text() -> Array:
	if way_n() == 1:
		return ["Talk to %s" % str(fixer().name) if phase != NIGHT else "Talk to %s in the morning" % str(fixer().name), fixer().p]
	if way_n() != 2:
		return []
	for u in uses:
		if str(u.k) == "code" and str(jail().get("code", "")) == "":
			return ["Read the door code in the guard station while its guard is away", u.p]
	if player.p.x < door.p.x and where() != "Air plant":
		return ["Staff door behind the laundry: code %s" % str(jail().get("code", "")), door.p]
	return ["Smash the vent in the air plant", vent_p]

func _uses():
	use("bunk", bunk_p + Vector2(16, 6), 0.1, "Sleep in your bunk (time runs %d times faster)" % int(law().REST_SPEED), "Lying down")
	use("dirty", spot(61, 22.5), 0.8, "Take a load of laundry", "Taking a load", {"mark": true})
	for i in range(washers.size()):
		use("wash", (washers[i].p as Vector2) + Vector2(0, 26), 0.8, "Load the machine", "Loading", {"i": i, "mark": true})
	use("fold", spot(67.8, 17.0), 1.4, "Fold it and put it away", "Folding", {"mark": true})
	use("tray", spot(-4, 17.6), 0.5, "Take a tray", "Taking a tray", {"mark": true})
	use("shop", spot(45, 21.2), 0.5, "Buy soft soles for %d merits: guards take twice as long to notice you" % law().SOLES_MERITS, "Trading")
	use("bed", spot(59, 30.4), 3.0, "Get patched up", "The medic sees to you")
	use("code", spot(14.5, 43.9), 2.6, "Read the door code off the console", "Reading the code")
	use("door", door.p + Vector2(-20, 6), 1.6, "Key in the code", "Keying in the code")
	use("door", door.p + Vector2(26, 6), 0.5, "Open the door", "Opening the door", {"inside": true})
	use("vent", vent_p + Vector2(0, 8), VENT_T, "Smash the vent and climb down", "Smashing the vent")

func can_use(u: Dictionary) -> bool:
	if bool(u.shut) or not fading.is_empty():
		return false
	match str(u.k):
		"mop":
			return carry == "" and (not u.s.has("station") or phase != NIGHT)
		"bunk":
			return not alarm and carry == ""
		"dirty":
			return carry == "" and phase != NIGHT
		"wash":
			var w: Dictionary = washers[u.i]
			return carry == "dirty" and float(w.t) < 0.0 or carry == "" and float(w.t) == 0.0
		"fold":
			return carry == "clean"
		"tray":
			return carry == "" and phase == MEAL and inmates.any(func(m): return m.wants and not m.fed)
		"feed":
			return carry == "tray" and u.m.wants and not u.m.fed and (u.m.path as Array).is_empty() and float(u.m.due) < 0.0
		"shop":
			return not bool(jail().get("soles", false)) and not alarm
		"bed":
			return float(player.hp) < g.personal.max_hp() - 1.0 and not alarm
		"code":
			return str(jail().get("code", "")) == ""
		"door":
			return door_t <= 0.0 and (u.has("inside") or str(jail().get("code", "")) != "")
	return true

func reach_of(u: Dictionary) -> float:
	return {"mop": 34.0, "wash": 22.0, "bunk": 26.0, "feed": 34.0, "code": 30.0}.get(str(u.k), 32.0)

func pay(n: int, what: String):
	law().add_merits(n)
	g.audio.play("contract", Vector2.ZERO, -8.0)
	g.notify("%s: %d s off your sentence" % [what, int(n * law().MERIT_SECONDS)], Color("#8fe07a"))

func used(u: Dictionary):
	match str(u.k):
		"mop":
			spills.erase(u.s)
			uses.erase(u)
			pay(MOP_PAY, "Mopped up")
		"bunk":
			law().set_rest(true)
		"dirty":
			carry = "dirty"
		"wash":
			var w: Dictionary = washers[u.i]
			if carry == "dirty":
				carry = ""
				w.t = WASH_T
				g.audio.play("clamp", Vector2.ZERO, -8.0)
			else:
				carry = "clean"
				w.t = -1.0
		"fold":
			carry = ""
			pay(WASH_PAY, "A load washed and folded")
		"tray":
			carry = "tray"
		"feed":
			carry = ""
			u.m.fed = true
			pay(TRAY_PAY, "Tray served")
		"shop":
			law().buy_soles()
		"bed":
			player.hp = g.personal.max_hp()
			g.audio.play("discover", Vector2.ZERO, -8.0)
		"code":
			jail().code = "%04d" % (1000 + rng.randi() % 9000)
			g.audio.play("discover", Vector2.ZERO, -4.0)
			g.notify("The door behind the laundry: %s" % str(jail().code), Color("#ffd27a"))
		"door":
			_open_door()
		"vent":
			leave_by_vent()

func _open_door():
	door_t = DOOR_T
	unblock(door.r)
	g.audio.play("clamp", Vector2.ZERO, -2.0)

func leave_by_vent():
	if leaving:
		return
	leaving = true
	law().breakout_started()
	g.audio.play("break", Vector2.ZERO)
	if g.get("scenes") != null:
		g.scenes.switch(law().SHAFT_MODE, {"label": "THE AIR SHAFTS", "sub": "Gravelock"})

# ------------------------------------------------------------- being caught

func resting() -> bool:
	return bool(jail().get("rest", false))

func where() -> String:
	return gr.place(floori(player.p.x / T), floori(player.p.y / T))

## Why a guard who sees you now would do something about it ("" for nothing).
func offence() -> String:
	if alarm:
		return "alarm"
	if resting() or not fading.is_empty():
		return ""
	if hot():
		return "What do you think you're doing?"
	var at_: String = where()
	if at_ == "Guard station" and phase != NIGHT and spills.any(func(s): return s.has("station")):
		return ""                                   # you are here to mop
	if at_ in OFF:
		return "You're not allowed in here. Out."
	if phase == NIGHT and phase_t < float(DAY[NIGHT][1]) - 14.0 and not in_cell():
		return "Lights out. In your cell, now."
	return ""

func hot() -> bool:
	var u := using()
	return not u.is_empty() and str(u.k) in sly

func step_enemy(e: Dictionary, dt: float):
	if alarm or str(e.state) != "patrol" or float(e.get("stagger", 0.0)) > 0.0 or dead:
		super(e, dt)
		return
	e.hit = maxf(0.0, float(e.hit) - dt * 4.0)
	var why := offence()
	var was := float(e.get("notice", 0.0))
	if why != "" and t > GRACE and visible_to(e):
		var l: float = (e.p as Vector2).distance_to(player.p)
		var k := clampf(LOOK_R * 0.5 / maxf(l, 20.0), 0.45, 4.0) * (0.6 if not bool(player.moving) else 1.0) * (SOLES if bool(jail().get("soles", false)) else 1.0)
		if t - warned < WARN_T and not hot():
			k = 0.0                                 # you have been told: they give you a moment
		e.notice = was + dt / NOTICE * k
		if was < 0.35 and float(e.notice) >= 0.35:
			g.audio.play("tick", Vector2.ZERO, -4.0)
		if float(e.notice) > 0.35:
			e.moving = false
			e.face = turn(float(e.face), (player.p - (e.p as Vector2)).angle(), dt, 4.0)
		if float(e.notice) >= 1.0:
			e.notice = 0.4
			_noticed(why)
		if float(e.notice) > 0.35:
			return
	else:
		e.notice = maxf(0.0, was - dt * 0.35)
	_walk_round(e, dt)

func _walk_round(e: Dictionary, dt: float):
	var at_: Array = e.beat[int(e.i)]
	if (e.p as Vector2).distance_to(at_[0]) > 7.0:
		walk_path(e, at_[0], 46.0, dt)
		return
	e.moving = false
	e.face = turn(float(e.face), float(at_[2]) + (0.5 * sin(t * 0.8 + float(e.stay)) if float(at_[1]) > 3.0 else 0.0), dt, 5.0)
	e.stay = float(e.stay) - dt
	if float(e.stay) <= 0.0:
		e.i = (int(e.i) + 1) % (e.beat as Array).size()
		e.stay = float(e.beat[int(e.i)][1])
		e.erase("path")

## A guard is sure now: a word the first time, your cell after that.
func _noticed(why: String):
	if t - warned > FORGET and not hot():
		warned = t
		g.audio.play("alert", Vector2.ZERO, -8.0)
		g.notify("Guard: \"%s\"" % why, Color("#ffb347"))
		return
	send_back()

func send_back():
	if not fading.is_empty():
		return
	for u in uses:
		u.on = false
		u.t = 0.0
	carry = ""
	fading = {"t": 0.0, "sent": false}
	g.audio.play("alert", Vector2.ZERO)

func _step_fade(dt: float):
	if fading.is_empty():
		fade = maxf(0.0, fade - dt * 2.0)
		return
	fading.t = float(fading.t) + dt
	fade = minf(1.0, float(fading.t) * 2.5)
	if float(fading.t) > 0.7 and not fading.sent:
		fading.sent = true
		law().caught_out()
		player.p = clear_spot(home_p())
		cam = player.p
		warned = -99.0
		for e in enemies:
			e.notice = 0.0
	if float(fading.t) > 1.1:
		fading = {}

func target_of(e: Dictionary) -> Dictionary:
	return super(e) if alarm else {}

func sees(e: Dictionary) -> bool:
	return alarm and super(e)

func raise_alarm():
	if alarm:
		return
	alarm = true
	lost_t = 0.0
	law().set_rest(false)
	for e in enemies:
		if not e.dead:
			e.state = "fight"
			e.hunt = true
	g.audio.play("alert", Vector2.ZERO)
	jail().alarms = int(jail().get("alarms", 0)) + 1
	g.combat.alert("The alarm is ringing", Color("#ff6b4a"))
	relight()

func _step_alarm(dt: float):
	if not alarm:
		if enemies.any(func(e): return not e.dead and str(e.state) == "fight"):
			raise_alarm()
		return
	lost_t = 0.0 if enemies.any(func(e): return not e.dead and sees(e)) else lost_t + dt
	if lost_t > GIVE_UP:
		alarm = false
		warned = t - WARN_T
		for e in enemies:
			e.state = "patrol"
			e.notice = 0.0
			e.erase("hunt")
			e.erase("path")
		g.notify("They have lost you, for now", Color("#a7e2d6"))
		relight()

func hurt_enemy(e: Dictionary, dmg: float, from_: Vector2, blast := false, mine := true):
	super(e, dmg, from_, blast, mine)
	raise_alarm()

func fire() -> bool:
	if t - say_t > 2.0:
		say_t = t
		g.notify("Your weapons are in the impound", Color("#ffb347"))
	return false

func grenade() -> bool:
	return fire()

func reload():
	pass

func in_stance() -> bool:
	return false

func gun_out() -> bool:
	return false

func how_down() -> String:
	return "knocked out"

## Knocked out: back to the cells with a longer sentence.
func die():
	if dead:
		return
	dead = true
	player.hp = 0.0
	law().recapture(how_down())
	g.audio.play("explode", Vector2.ZERO)
	if g.get("scenes") != null:
		g.scenes.exit({"exit_label": "RECAPTURED", "exit_sub": str(law().house().name)})

func leave():
	pass                            # the gate opens when the time is served

## Nothing to drop in prison: your kit was taken at the gate.
func floor_area() -> String:
	return ""

# ---------------------------------------------------------------- the frame

func step_player(dt: float):
	if not fading.is_empty():
		player.moving = false
		return
	if resting():
		player.moving = false
		player.p = bunk_p + Vector2(0, 2)
		var mv: Vector2 = g.controls.move_vector() if bot == null else bot.move_dir
		if mv.length() > 0.3 or alarm:
			law().set_rest(false)
			player.p = clear_spot(bunk_p + Vector2(22, 8))
		return
	super(dt)

func want_sprint(raw: Vector2) -> bool:
	return carry == "" and super(raw)

func step_site(dt: float):
	_step_fade(dt)
	_step_day(dt)
	_step_inmates(dt)
	_step_plan(dt)
	if door_t > 0.0:
		door_t -= dt
		if door_t <= 0.0:
			if (door.r as Rect2).grow(16.0).has_point(player.p):
				door_t = 0.5                          # not on you
			else:
				block(door.r)
	var u := using()
	if not u.is_empty() and str(u.k) == "vent" and int(t * 3.0) != int((t - dt) * 3.0):
		shake = maxf(shake, 0.3)
		g.audio.play("break", Vector2.ZERO, -8.0)
		for e in enemies:                             # they hear that
			if not alarm and str(e.state) == "patrol" and (e.p as Vector2).distance_to(vent_p) < 260.0:
				e.face = turn(float(e.face), (vent_p - (e.p as Vector2)).angle(), 0.33, 2.2)

func _step_job(_dt: float):
	pass

func update_near():
	near = null
	prompt = ""
	if dead or not fading.is_empty():
		return
	if resting():
		near = {"kind": "rest"}
		prompt = "Asleep: time runs %d times faster. Move to get up" % int(law().REST_SPEED)
		return
	if carry == "tray":
		for m in inmates:
			if m.wants and not m.fed and not m.has("use"):
				m.use = use("feed", m.at[0] if not (m.at as Array).is_empty() else m.p, 0.4, "Give them their tray", "Serving", {"m": m, "mark": true})
	for m in inmates:
		if m.has("use"):
			m.use.p = m.p
			m.use.shut = not m.wants
	if way_n() == 1 and not alarm and not inmates.is_empty() and (player.p as Vector2).distance_to(fixer().p) < 38.0:
		near = {"kind": "inmate", "m": fixer()}
		prompt = g.controls.prompt("interact") + " Talk to %s" % str(fixer().name)
		return
	var best := {}
	for u in uses:
		var d: float = (player.p as Vector2).distance_to(u.p)
		if can_use(u) and d < reach_of(u) and (best.is_empty() or d < (player.p as Vector2).distance_to(best.p)):
			best = u
	if not best.is_empty():
		near = {"kind": "use", "u": best}
		var verb := str(best.verb)
		if str(best.k) == "wash" and carry == "":
			verb = "Take the clean load"
		elif str(best.k) == "door" and not best.has("inside"):
			verb = "Key in %s" % str(jail().code)
		elif str(best.k) == "shop" and int(jail().get("merits", 0)) < law().SOLES_MERITS:
			verb = "Soft soles: %d merits, you have %d" % [law().SOLES_MERITS, int(jail().get("merits", 0))]
		prompt = "%s  %d%%" % [str(best.doing), int(100.0 * float(best.t) / float(best.need))] if bool(best.on) else g.controls.prompt("interact") + " " + verb
		return
	if not door.is_empty() and door_t <= 0.0 and str(jail().get("code", "")) == "" and (player.p as Vector2).distance_to(door.p) < 44.0 and player.p.x < door.p.x:
		prompt = "Staff only. It wants a four-digit code"
		return
	for m in inmates:
		if (player.p as Vector2).distance_to(m.p) < 30.0 and not m.moving:
			near = {"kind": "inmate", "m": m}
			prompt = g.controls.prompt("interact") + " Talk to %s" % str(m.name)
			return

func interact():
	if near is Dictionary and str(near.kind) == "inmate":
		if way_n() == 1 and near.m == fixer():
			_start_plan()
			return
		g.notify("%s: \"%s\"" % [str(near.m.name), str(near.m.say)], Color("#c8d4e0"))
		return
	if near is Dictionary and str(near.kind) == "use":
		super()

# ---------------------------------------------------------------- readouts

func player_look() -> Dictionary:
	var lk: Dictionary = g.personal.look().duplicate()
	for k in ["helmet", "torso", "legs", "pack"]:
		lk[k] = ""
	return lk

func clock() -> String:
	var s: float = law().sentence()
	return "%d:%02d" % [int(s) / 60, int(s) % 60]

func objective_text() -> String:
	if alarm:
		return "ALARM: break their line of sight or take the beating"
	return "%s left to serve  ·  %s, %d s" % [clock(), str(DAY[phase][0]).to_lower(), ceili(phase_t)]

func hint() -> String:
	match carry:
		"dirty":
			return "Put the load in a machine"
		"clean":
			return "Fold it at the lockers"
		"tray":
			return "Take the tray to somebody at the tables"
	if where() == "Laundry" and washers.any(func(w): return float(w.t) > 0.0):
		return "The machine needs a moment"
	if str(jail().get("code", "")) != "" and way_n() != 2:
		return "Door code %s: the locked door behind the laundry" % str(jail().code)
	match phase:
		ROLL:
			return "Stand in front of your cell until you are counted"
		MEAL:
			return "Carry trays from the counter in the mess hall"
		NIGHT:
			return "Stay in your cell, or sleep"
	if way_n() == 0 and fmod(t, 24.0) > 14.0:
		return "Talk to the others: some of them know this place well"
	return "Mop the spills or wash a load: work cuts your sentence"

func mood_line() -> String:
	return "ALARM" if alarm else ("being watched" if enemies.any(func(e): return float(e.get("notice", 0.0)) > 0.35) else "inmate")

func feed_suit():
	if suit == null:
		return
	var pl := where()
	suit.set_place(str(law().house().title), "%s  ·  %s" % [pl if pl != "" else str(law().house().custody), mood_line()])
	var lines: Array = [[objective_text(), Color("#ff8a4a") if alarm else Color("#a7e2d6")]]
	if not alarm and hint() != "":
		lines.append([hint(), Color("#8a96a6")])
	var next := step_text()
	if not alarm and not next.is_empty():
		lines.append(["A way out: " + str(next[0]), WAY_COL])
	suit.set_objective("CUSTODY", lines)
	suit.set_combat({"hp": player.hp, "max_hp": g.personal.max_hp(), "shield": player.shield, "max_shield": g.personal.max_shield(),
		"stam": float(player.get("stam", -1.0)), "stam_cap": g.personal.stamina_cap(), "sprint": bool(player.get("sprint", false)),
		"gun": "Impounded", "gun_col": Color("#8a96a6"), "ammo": "", "tiles": hud_tiles().filter(func(d): return not str(d.icon) in ["grenade", "light"] and not d.has("boost")),
		"squad": "", "squad_col": Style.CYAN})
	var at_ = null
	if near is Dictionary:
		var p: Vector2 = near.u.p if near.has("u") else (near.m.p if near.has("m") else player.p)
		at_ = world.position + (p - Vector2(0, 30.0)) * world.scale
	suit.set_prompt(prompt, at_)

## What the guards can see matters once you are somewhere you shouldn't be.
func shows_sight() -> bool:
	return offence() != "" or where() in OFF or (phase == NIGHT and not in_cell())

func draw_fx():
	_draw_fx()
	var next := step_text()
	if not next.is_empty() and not alarm and visible_at(next[1], 60.0):
		var m := up_at((next[1] as Vector2) + Vector2(0, -14), 58.0 + 2.0 * sin(t * 3.0))
		fx_node.draw_colored_polygon(PackedVector2Array([m + Vector2(-5, -7), m + Vector2(5, -7), m]), WAY_COL)

func _draw_fx():
	if shows_sight():
		super.draw_fx()
		return
	var l := enemies
	enemies = []
	super.draw_fx()
	enemies = l

func draw_hud():
	super()
	_draw_way()
	if fade > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0, 0, 0, fade))

## An arrow at the edge while the next step on the way out is off the screen.
func _draw_way():
	var next := step_text()
	if not next.is_empty() and not alarm and not dead:
		way_arrow(self, next[1])

## The same for any on-foot scene `s` (larder_site.gd).
static func way_arrow(s, to: Vector2):
	var world: Node2D = s.world
	var player: Dictionary = s.player
	var hud: Control = s.hud
	var vs: Vector2 = s.get_viewport_rect().size
	var at: Vector2 = world.position + to * world.scale
	if Rect2(Vector2.ZERO, vs).grow(-30.0).has_point(at):
		return
	var from: Vector2 = world.position + (player.p as Vector2) * world.scale
	var d := (at - from).normalized()
	var box := Rect2(Vector2.ZERO, vs).grow_individual(-44.0, -150.0, -44.0, -130.0)
	from = from.clamp(box.position, box.end)
	var far := INF
	if absf(d.x) > 0.001:
		far = minf(far, ((box.end.x if d.x > 0.0 else box.position.x) - from.x) / d.x)
	if absf(d.y) > 0.001:
		far = minf(far, ((box.end.y if d.y > 0.0 else box.position.y) - from.y) / d.y)
	var p := from + d * maxf(0.0, far)
	var side := d.orthogonal()
	hud.draw_colored_polygon(PackedVector2Array([p + d * 13.0, p - d * 8.0 + side * 9.0, p - d * 3.0, p - d * 8.0 - side * 9.0]), WAY_COL)

# --------------------------------------------------------- light and drawing

func light_mood() -> String:
	return "lockdown" if alarm else ("hulk_dark" if phase == NIGHT else "hulk")

func edge_light(_q: Vector2i) -> Array:
	return []

func lamp_light(_i: int, _p: Vector2) -> Array:
	return []

func paint_light(lm):
	for l in pools:
		var c: Color = l[2]
		if alarm:
			c = c.lerp(Color(1.0, 0.25, 0.15), 0.6)
		lm.pool(l[0], T * float(l[1]), c if phase != NIGHT else c.lerp(Color(0.4, 0.6, 1.0), 0.6), float(l[3]) * (0.35 if phase == NIGHT and not alarm else 1.0))

func draw_folk(v, m: Dictionary, does: String, legs := ""):
	var hot_: bool = near is Dictionary and near.get("m") == m
	Folk3.draw(v, m.who, m.p, float(m.face), 0.0, m.p.y + 0.1, float(m.walk), bool(m.moving), "" if m.moving else Folk3.doing(m.who, "talk" if hot_ else does, t), "" if m.moving else legs,
		Folk3.toward(m.p, float(m.face), player.p) if hot_ else Folk3.glance(m.who, t), 0.25 if hot_ else 0.0)

func draw_room(v):
	super(v)
	draw_site(v)

func draw_site(v):
	var z0 := Color(0, 0, 0, 1)
	var wall := tint(RUST_SLOT)
	# the upper floor would hide you while you are in under it
	if player.p.y > (FRONT + ORIGIN.y) * T + 2.0:
		for u in upper:
			if visible_at(u[1], 110.0):
				v.put(u[0], u[1], u[2], 1.0, wall, u[4], u[5])
	for k in range(cells.size()):
		var c: Dictionary = cells[k]
		var p := Vector2(float(c.x), (FRONT + ORIGIN.y) * T)
		if visible_at(p, 90.0):
			v.put("vx_ph_bars" if c.shut else "vx_ph_bars_open", p, 0.0, 1.0, z0, 0.0, p.y)
	var tw := spot(TOWER.x, TOWER.y)
	if visible_at(tw, 160.0):
		v.put("vx_ph_tower", tw, 0.0, 1.0, z0, 0.0, tw.y + 26.0)
		v.put("vx_ph_eye", tw, t * 0.35, 1.0, z0, 86.0, tw.y + 27.0)
	var beam := tw + Vector2.from_angle(t * 0.35) * T * 6.5
	if visible_at(beam, 90.0):
		v.add_light(beam, 34.0, 100.0, Color(0.95, 0.98, 1.0), 1.1)
	for s in spills:
		if visible_at(s.p, 50.0):
			var k := 1.0 - 0.75 * float(s.use.t) / MOP_T
			v.put("vx_we_puddle" + ("_v2" if s.v == 1 else ""), s.p, 0.0, k, wall, 0.0, -8000.0)
			if bool(s.use.on):
				var a := float(s.use.t) * 2.6
				v.put("vx_gh_mop", (s.p as Vector2) + Vector2(cos(a) * 16.0, sin(a) * 8.0), a, 1.0, wall, 0.0, s.p.y + sin(a) * 8.0)
	for w in washers:
		if visible_at(w.p, 40.0) and float(w.t) >= 0.0:
			v.add_light((w.p as Vector2) + Vector2(0, 14), 14.0, 40.0, Color(0.4, 0.8, 1.0) if float(w.t) > 0.0 else Color(0.4, 1.0, 0.5), 0.8 + (0.3 * sin(t * 12.0) if float(w.t) > 0.0 else 0.0))
	if visible_at(door.p, 60.0):
		if door_t <= 0.0:
			for y in [18.5, 19.5]:
				v.put("vx_ph_gate", spot(70.8, y), 0.0, 1.0, z0, 0.0, spot(0, y).y + 8.0)
		v.add_light(door.p + Vector2(-8, 0), 40.0, 60.0, Color(0.4, 1.0, 0.5) if door_t > 0.0 else Color(1.0, 0.3, 0.2), 0.8)
	if visible_at(vent_p, 60.0):
		v.add_light(vent_p, 20.0, 60.0, Color(1.0, 0.7, 0.4), 0.7)
	for l in staff:
		if visible_at(l[1], 30.0):
			Folk3.draw(v, l[0], l[1], l[2], 0.0, l[1].y + 0.1, 0.0, false, Folk3.doing(l[0], l[3], t))
	for m in inmates:
		if visible_at(m.p, 30.0):
			var does := str(m.at[2])
			var sits: bool = does == "sit"
			if sits:
				does = "eat" if m.fed or not m.wants else "watch"
			draw_folk(v, m, does, "sit" if sits else "")
	if carry != "" and not dead:
		var fwd := Vector2.from_angle(float(player.face)) * 9.0
		v.put({"dirty": "vx_int_clut_sacks", "clean": "vx_int_clut_sacks", "tray": "vx_int_food_powerbowl"}[carry], (player.p as Vector2) + fwd, float(player.face), 0.7, z0, 19.0 if carry != "tray" else 24.0, player.p.y + fwd.y + 0.3)
	if phase == ROLL and visible_at(mark_p(), 40.0):
		v.add_light(mark_p(), 20.0, 46.0, Color(0.4, 1.0, 0.6) if on_mark() else Color(1.0, 0.8, 0.35), 1.1)
	if alarm:
		v.add_light(player.p + Vector2(0, -60), 60.0, 260.0, Color(1.0, 0.15, 0.1), 0.25 + 0.2 * sin(t * 6.0))
