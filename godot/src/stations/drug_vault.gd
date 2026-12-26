extends "res://src/stations/pallet_job.gd"
## Where the Lantern Syndicate keeps its drugs (scene mode "drugvault"; Mother
## Slake sends you, careers/crew_work.gd). In front the packing floor, people at
## steel tables under amber lanterns; behind it the cold vault, stacked with
## pallets.
##
##   with the shift   by the crew room, in a packer's coat: gun away, nobody
##                    minds you on the packing floor, in the mixing room or the
##                    crew room, until you touch something
##   by the dock      your own ship's side. Your robots are with you from the
##                    start, and so are two guards
##   the cold door    COLD_T s at the wheels, KEY_T with the foreman's keys, in
##                    front of everybody on the packing floor
##   the freight gate from the dock straight into the vault: GATE_T s to force
##                    from outside, a moment from inside. The quiet way for robots
##   the alarm        no police, ever. Their own men, and they know your face:
##                    crew_work.gd recognised()
##
## Models: art/voxel/pipeline/heist_rooms.py (vx_hr_*).

const COLD_T := 10.0
const KEY_T := 3.0
const GATE_T := 14.0
const DOOR_X := 28.0
const PLAN := {
	"body": [1, 0, 57, 44], "cut": 0,
	"rooms": [
		["The packing floor", "", 14, 17, 28, 13, "pack", "packing", 1],
		["The loading dock", "", 46, 15, 11, 14, "deck", "dock", 2],
		["The cold vault", "", 15, 3, 26, 10, "frost", "prize", 0],
		["The mixing room", "", 3, 17, 9, 12, "deck", "mixing", 0],
		["The crew room", "", 3, 33, 11, 8, "deck", "lockers", 0],
		["The foreman's office", "", 24, 34, 12, 8, "pack", "office", 1],
		["The guard room", "", 45, 33, 12, 8, "deck", "guard", 2]],
	"ways": [[26, 13, 4, 4, []], [42, 20, 4, 3, [0, 1]], [41, 6, 12, 3, []], [49, 9, 4, 6, []], [12, 21, 2, 3, [0, 3]], [7, 29, 3, 4, [3, 4]],
		[15, 30, 3, 6, [0, 4]], [14, 36, 4, 3, [0, 4]], [29, 30, 3, 4, [0, 5]], [36, 37, 9, 3, [5, 6]], [50, 29, 3, 4, [1, 6]]],
	"open": [], "service": [5, 34]}
const PASSES := {"shift": ["The packing floor", "The mixing room", "The crew room"], "dock": []}
const STAFF := [[0, 18.0, 20.7, "medic", PI * 0.5, false], [0, 23.2, 20.7, "medic", PI * 0.5, false], [0, 18.0, 28.5, "medic", -PI * 0.5, false], [0, 23.2, 28.5, "medic", -PI * 0.5, false],
	[0, 32.8, 21.3, "medic", PI * 0.5, false], [0, 33.4, 28.5, "medic", -PI * 0.5, false], [3, 7.4, 20.0, "medic", -PI * 0.5, false]]
const STACKS := [[17.0, 5.6], [19.4, 5.6], [21.8, 5.6], [24.2, 5.6], [31.8, 5.6], [34.2, 5.6], [36.6, 5.6], [39.0, 5.6], [17.0, 9.6], [19.4, 9.6], [21.8, 9.6], [24.2, 11.6], [31.8, 11.6], [34.2, 9.6], [36.6, 9.6],
	[37.4, 20.4], [40.2, 20.4], [38.8, 26.0], [40.2, 28.6]]
const RIME := [[18.4, 4.2, 0], [28.0, 4.0, 1], [37.4, 4.2, 2], [16.6, 8.0, 1], [39.4, 8.4, 0], [18.0, 11.8, 2], [37.8, 11.8, 1]]

var cold_open := false
var gate_open := false
var cold_box := Rect2()
var gate_box := Rect2()

func plan_of() -> Dictionary:
	return PLAN

func passes_of() -> Dictionary:
	return PASSES

func staff_of() -> Array:
	return STAFF

func stack_at() -> Array:
	return STACKS.map(func(q): return Vector2(q[0], q[1]))

func generate():
	super()
	start_room = 4 if way == "shift" else 1

func wall_kit() -> Array:
	return ["vx_hr_wine", "vx_hr_wine_low", "vx_hr_top", 1]

## The vault's own walls are steel, with frost along their foot.
func wall_at(q: Vector2i, kit: Array) -> Array:
	return ["vx_hr_steel", "vx_hr_steel_low", "vx_hr_top", 1] if q.y <= 13 and q.x >= 13 and q.x <= 42 else kit

func lay_floors(_kinds: Dictionary):
	for q: Vector2i in tiles:
		var nm: String = gr.model(q.x, q.y)
		var k := (q.x + q.y) % 2
		match nm:
			"pack":
				nm = "vx_hr_pack_%d" % k
			"frost":
				nm = "vx_hr_frost_%d" % k
			_:
				nm = "vx_cav_deck_%d" % k if q.y > 13 or q.x > 42 else "vx_hr_frost_%d" % k
		statics.append([nm, (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, -1.5, -10000.0 + q.y * T])

	for q in RIME:
		patch("vx_hr_rime_%d" % q[2], q[0], q[1])

func _ways():
	way_out = [
		{"k": "shift", "p": Vector2(5.0, 34.0) * T, "name": "the crew lock", "go": "Leave with the shift"},
		{"k": "dock", "p": Vector2(54.6, 16.2) * T, "name": "the loading dock", "go": "Back to your ship"}]
	shut_way = way_out[0 if way == "shift" else 1]
	exit_p = shut_way.p
	player.p = exit_p + Vector2(0, 28)
	player.face = PI * 0.5

## Lanterns hang where the people work.
func _lantern(x: float, y: float):
	stand("vx_hr_lantern", Vector2(x, y) * T, 58.0, y * T + 900.0)
	lamps.append(Vector2(x, y + 0.6) * T)

func _furnish(i: int, what: String):
	match what:
		"packing":
			for q in [[18.0, 22.0, "salt"], [23.2, 22.0, "tins"], [18.0, 27.1, "moss"], [23.2, 27.1, "salt"], [32.8, 22.6, "moss"], [32.8, 27.1, "tins"]]:
				fix("vx_hr_table_" + q[2], q[0], q[1], Vector2(74, 28), false)
				_lantern(q[0] + (2.5 if q[1] < 25.0 else 0.0), q[1])        # not in front of a packer's face
			for x in [15.2, 16.4, 39.6, 40.8]:
				fix("vx_sc_war_locker", x, 17.6, Vector2(24, 12))
			fix("vx_sto_scale", 35.0, 18.1, Vector2(44, 30), false)
			fix("vx_sto_jack", 38.6, 23.2, Vector2(44, 20), false)
			_lantern(38.4, 25.0)
			lamps.append(Vector2(28.0, 24.8) * T)
			cold_box = Rect2(26 * T, 16.3 * T, 4 * T, 0.7 * T)
			solids.append(cold_box)
			goal("cold", "the cold door", DOOR_X, 18.0, COLD_T, "Work the cold door open", "Working the wheels")
		"prize":
			for x in [19.4, 28.0, 36.6]:
				stand("vx_hr_cooler", Vector2(x, 3.1) * T, 9.0, 3.2 * T)
			for x in [18.4, 23.2, 28.0, 32.8, 37.6]:
				lamps.append(Vector2(x, 8.0) * T)
			prize_p = Vector2(DOOR_X, 17.0) * T
			gate_box = Rect2(42 * T, 6 * T, 0.5 * T, 3 * T)
			solids.append(gate_box)
			goal("gate", "the freight gate", 40.8, 7.5, 1.5, "Unbolt the freight gate", "Drawing the bolts")
			goal("gate", "the freight gate", 43.6, 7.5, GATE_T, "Force the freight gate", "Forcing the bolts")
			objective = {"kind": "warbase", "p": prize_p, "done": false, "taken": false}
			got = false
		"dock":
			fix("vx_at_console", 47.6, 15.8, Vector2(44, 18), false)
			if way != "dock":
				goal("dock", "the dock control", 47.6, 17.2, 3.0, "Open the dock for your robots", "Opening the dock")
			for q in [["vx_int_crates", 47.0, 19.0], ["vx_int_crates", 55.4, 20.2], ["vx_int_cargo_box", 48.4, 27.6], ["vx_int_cargo_box", 47.2, 27.4], ["vx_int_clut_barrels", 55.6, 27.6], ["vx_int_crates", 55.4, 23.8]]:
				fix(q[0], q[1], q[2], Vector2(26, 22), false)
			fix("vx_sto_truck", 47.8, 24.4, Vector2(56, 34), false)
			for q in [[51.4, 18.0], [51.4, 24.0]]:
				lamps.append(Vector2(q[0], q[1]) * T)
			_chest(i)
		"mixing":
			_lamp(fix("vx_sto_drums", 4.6, 17.9, Vector2(38, 26)))
			fix("vx_sto_chill_1", 9.6, 17.7, Vector2(70, 20))
			for y in [21.2, 25.2]:
				fix("vx_cav_prep", 7.4, y, Vector2(52, 18), false)
			_lantern(7.4, 21.4)
			_lantern(7.4, 25.4)
			fix("vx_sto_sacks", 4.8, 27.6, Vector2(42, 26), false)
		"lockers":
			for x in [7.6, 8.8, 10.0, 11.2, 12.4]:
				fix("vx_sc_war_locker", x, 33.6, Vector2(24, 12))
			fix("vx_int_bench", 9.6, 36.6, Vector2(46, 16), false)
			fix("vx_sto_tea", 4.8, 39.6, Vector2(52, 30), false)
			lamps.append(Vector2(7.6, 36.4) * T)
		"office":
			_lamp(fix("vx_cav_desk", 27.4, 38.4, Vector2(66, 24), false))
			goal("keys", "the foreman's keys", 27.4, 39.6, 1.2, "Take the foreman's keys", "Finding the right ones")
			for x in [25.4, 33.2, 34.6]:
				fix("vx_sc_war_locker", x, 34.6, Vector2(24, 12))
			fix("vx_rf_safe", 26.8, 34.8, Vector2(34, 16))
			fix("vx_at_plant", 34.8, 40.8, Vector2(18, 14), false)
			lamps.append(Vector2(31.0, 37.0) * T)
			_chest(i)
		"guard":
			for x in [46.0, 47.2, 48.4]:
				fix("vx_sc_war_locker", x, 33.6, Vector2(24, 12))
			fix("vx_ld_table", 49.6, 37.4, Vector2(40, 26), false)
			fix("vx_int_bench", 54.0, 39.4, Vector2(46, 16), false)
			lamps.append(Vector2(51.0, 36.4) * T)
			_chest(i)
	lamps.append(room_centre(i))

# ------------------------------------------------------------------ the job

func shut_off(room: int) -> bool:
	return room == goal_room and not cold_open

func help() -> Array:
	return [Vector2(51.5, 35.0) * T, 6, "Lantern's people"]

func known():
	g.crewwork.recognised()

func opened(q: Dictionary):
	match str(q.k):
		"dock":
			open_dock()
		"keys":
			for o in goals:
				if str(o.k) == "cold":
					o.need = KEY_T
			g.notify("The foreman's keys: the cold door is a moment's work now", Color("#8fe07a"))
		"cold":
			cold_open = true
			solids.erase(cold_box)
			solids.append(Rect2(29.4 * T, 16.3 * T, 0.6 * T, 0.7 * T))
			_way_on("The cold door is open")
		"gate":
			gate_open = true
			close_goal("gate")
			solids.erase(gate_box)
			_way_on("The freight gate is open: it leads straight to the dock" if (player.p as Vector2).x < 42 * T else "The freight gate is open")

func _way_on(line: String):
	build_nav()
	relight()
	g.audio.play("discover", Vector2.ZERO, -4.0)
	g.notify(line, Color("#8fe07a"))

func objective_text() -> String:
	if not cold_open and not gate_open and haul() == 0 and not alarm:
		return "Get into the cold vault, %d m" % int(prize_p.distance_to(player.p) / 10.0)
	return super()

# -------------------------------------------------------------------- light

func light_mood() -> String:
	return "lockdown" if alarm else "store"

func lamp_light(i: int, p: Vector2) -> Array:
	if alarm and i % 2 == 0:
		return [InteriorLight.RED, 0.85, 3.6]
	if p.y < 13.0 * T and p.x < 42.0 * T:
		return [Color(0.62, 0.84, 1.0), 0.8, 4.6]
	return [Color(1.0, 0.66, 0.36), 1.35, 5.2] if i % 4 != 3 else [Color(1.0, 0.5, 0.3), 0.7, 3.4]

func paint_light(lm):
	lm.pool(prize_p + Vector2(0, 26), T * 3.4, Color(0.6, 0.86, 1.0) if cold_open else Color(1.0, 0.5, 0.35), 0.8)
	lm.pool(Vector2(47.6, 16.6) * T, T * 2.0, Color(0.5, 1.0, 0.7) if lock_on else Color(1.0, 0.45, 0.3), 0.6)
	paint_ways(lm)

# --------------------------------------------------------------------- draw

func draw_prize(v):
	super(v)
	var z0 := Color(0, 0, 0, 1)
	if visible_at(prize_p, 160.0):
		for i in range(2):
			v.put("vx_hr_cold_%s%d" % ["open_" if cold_open else "", i], prize_p + Vector2((i - 0.5) * 60.0, 0), 0.0, 1.0, z0, 0.0, prize_p.y - (9.0 if cold_open else 0.0))
		v.add_light(prize_p + Vector2(0, 16), 40.0, 130.0, Color(0.5, 0.85, 1.0), 0.8 if cold_open else 0.4)
	var c := gate_box.get_center()
	if visible_at(c, 80.0) and not gate_open:
		for k in range(3):
			var p := Vector2(c.x, (6.5 + k) * T)
			v.put("vx_sto_fence", p, PI * 0.5, 1.0, tint(RUST_SLOT), 0.0, p.y + 2.0)

## Cold air rolls out over the packing floor.
func draw_fx():
	super()
	if not cold_open or not visible_at(prize_p, 140.0):
		return
	for i in range(9):
		var u := fmod(t * 0.22 + i * 0.111, 1.0)
		var p := prize_p + Vector2(sin(i * 2.4) * 38.0 * (0.6 + u), -8.0 + u * 58.0)
		fx_node.draw_circle(p, 9.0 + 15.0 * u, Color(0.82, 0.93, 1.0, 0.09 * sin(PI * u)))
