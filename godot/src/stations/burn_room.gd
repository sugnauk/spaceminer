extends "res://src/stations/pallet_job.gd"
## The customs lock-up, where everything they have seized waits for the furnace
## (scene mode "burnroom"; Vesna Crowe sends you, careers/crew_work.gd). A belt
## feeds the drugs into the fire all the time you are in there.
##
##   the belt         burns the whole store in BURN_T s, a pallet at a time from
##                    the ones nearest to it, twice as fast once the alarm goes:
##                    they would sooner burn it than lose it
##   the lever        in the control room. Stop the belt and a stoker walks over
##                    to start it again, unless you have had them put their hands
##                    up; with the alarm up a guard does it in RESTART_T s
##   with the shift   in a clerk's uniform, by the staff room: gun away, nobody
##                    minds you there, in the records hall or in the burn room
##   the ash hatch    no uniform, and no way for your robots until the dock is
##                    open, but it comes out beside the control room
##   the alarm        a crime (site_rob.gd), and customs officers
##
## Models: art/voxel/pipeline/heist_rooms.py (vx_hr_*).

const BURN_T := 420.0
const HOT := 2.0                 # times as fast with the alarm up
const RESTART_T := 14.0
const WALK := 58.0               # a stoker on the way to the lever
const BELT_X := 29.0
const BELT_Y := [8.2, 19.0]      # from the furnace's mouth to where they load it
const RIDE := 26.0              # how fast the packages ride
const SOOT := [[29.0, 9.4, 2], [25.2, 8.6, 1], [32.8, 8.8, 0], [23.6, 12.6, 0], [34.0, 13.0, 1], [26.0, 20.6, 1], [31.6, 21.4, 0], [39.0, 22.6, 2], [17.4, 22.0, 0]]
const LEVER := Vector2(8.0, 7.4)
const PLAN := {
	"body": [1, 0, 57, 44], "cut": 0,
	"rooms": [
		["The burn room", "", 14, 4, 30, 21, "soot", "prize", 2],
		["The intake dock", "", 48, 7, 9, 14, "deck", "dock", 1],
		["The control room", "", 4, 5, 8, 9, "tile", "control", 0],
		["The ash room", "", 4, 18, 8, 8, "soot", "ash", 0],
		["The records hall", "", 20, 31, 16, 9, "tile", "records", 1],
		["The guard room", "", 42, 30, 12, 9, "deck", "guard", 2],
		["The staff room", "", 4, 31, 11, 9, "tile", "lockers", 0]],
	"ways": [[44, 13, 4, 3, [0, 1]], [12, 9, 2, 3, []], [12, 20, 2, 3, []], [27, 25, 4, 6, [0, 4]], [36, 34, 6, 3, [4, 5]], [50, 21, 3, 9, [1, 5]],
		[15, 35, 5, 3, [4, 6]], [7, 26, 3, 5, []]],
	"open": [], "service": [5, 32]}
const PASSES := {"shift": ["The burn room", "The records hall", "The staff room"], "ash": [], "dock": []}
const STAFF := [[0, 26.6, 18.6, "dockhand", 0.0, false], [0, 31.6, 18.0, "dockhand", PI, false], [4, 24.4, 35.4, "clerk", PI * 0.5, true], [4, 31.6, 35.4, "clerk", PI * 0.5, true]]
const STACKS := [[17.4, 11.2], [20.9, 11.2], [40.4, 10.4], [36.6, 10.4], [17.4, 15.2], [40.4, 18.8], [36.6, 18.8], [20.9, 15.2], [17.4, 19.2], [33.4, 14.8], [20.9, 19.2], [33.4, 10.4], [24.6, 11.2], [24.6, 15.2]]

var belt_on := true
var stopped := 0.0               # s since the belt was stopped
var burn := 0.0                  # part of a unit
var ride := 0.0                  # how far the belt has run
var fed: Array = []              # what lies on the belt, from the fire back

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
	start_room = 6 if way == "shift" else 3

func wall_kit() -> Array:
	return ["vx_hr_navy", "vx_hr_navy_low", "vx_hr_top", 1]

func lay_floors(_kinds: Dictionary):
	for q: Vector2i in tiles:
		var nm: String = gr.model(q.x, q.y)
		var k := (q.x + q.y) % 2
		match nm:
			"soot":
				nm = "vx_hr_soot_%d" % k
			"tile":
				nm = "vx_cav_tile_%d" % k
			_:
				nm = "vx_cav_deck_%d" % k
		statics.append([nm, (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, -1.5, -10000.0 + q.y * T])

	for q in SOOT:
		patch("vx_hr_burnt_%d" % q[2], q[0], q[1])

func _ways():
	way_out = [
		{"k": "shift", "p": Vector2(6.0, 32.2) * T, "name": "the staff door", "go": "Leave with the shift"},
		{"k": "dock", "p": Vector2(55.0, 8.2) * T, "name": "the intake dock", "go": "Back to your ship"},
		{"k": "ash", "p": Vector2(5.4, 19.2) * T, "name": "the ash hatch", "go": "Out by the ash hatch", "model": "vx_sto_hatch"}]
	shut_way = way_out.filter(func(w): return str(w.k) == way)[0]
	exit_p = shut_way.p
	player.p = exit_p + Vector2(0, 28)
	player.face = PI * 0.5

func _furnish(i: int, what: String):
	match what:
		"prize":
			for k in range(4):
				var p := Vector2(BELT_X * T + (k - 1.5) * 49.5, 5.6 * T)
				props.append(["vx_hr_furnace_%d" % k, p, 0.0, RUST_SLOT, 0.0, p.y + 10.0])
			solids.append(Rect2((BELT_X - 4.0) * T, 4 * T, 8 * T, 2.4 * T))
			var y: float = BELT_Y[0] - 1.6
			while y < float(BELT_Y[1]):
				var end := y + 1.0 >= float(BELT_Y[1])
				props.append(["vx_hr_belt_end" if end else "vx_hr_belt", Vector2(BELT_X, y + 0.5) * T, 0.0, RUST_SLOT, 0.0, y * T])
				y += 1.0
			covers.append(Rect2((BELT_X - 1.0) * T, 6.4 * T, 2 * T, (float(BELT_Y[1]) - 6.4) * T))
			fix("vx_hr_ash", 24.0, 6.2, Vector2(54, 34), false)
			fix("vx_sto_scale", 34.6, 5.4, Vector2(44, 30), false)
			fix("vx_sto_jack", 33.6, 21.6, Vector2(44, 20), false)
			fix("vx_hr_pallet", 24.4, 22.2, Vector2(40, 26), false)
			fix("vx_sto_truck", 41.0, 22.6, Vector2(56, 34), false)
			for x in [16.6, 17.8, 19.0]:
				fix("vx_sc_war_locker", x, 4.6, Vector2(24, 12))
			for q in [[17.6, 8.0], [40.2, 8.0], [19.2, 17.2], [38.6, 15.0], [25.4, 13.4], [32.8, 17.6], [29.0, 22.6]]:
				lamps.append(Vector2(q[0], q[1]) * T)
			prize_p = Vector2(BELT_X, 7.0) * T
			objective = {"kind": "warbase", "p": prize_p, "done": false, "taken": false}
			got = false
		"dock":
			fix("vx_at_console", 49.8, 7.8, Vector2(44, 18), false)
			if way != "dock":
				goal("dock", "the dock control", 49.8, 9.2, 3.0, "Open the dock for your robots", "Opening the dock")
			for q in [["vx_int_crates", 55.6, 12.2], ["vx_int_cargo_box", 55.4, 16.0], ["vx_int_cargo_box", 55.4, 17.4], ["vx_int_crates", 49.0, 19.4]]:
				fix(q[0], q[1], q[2], Vector2(26, 22), false)
			lamps.append(Vector2(52.4, 10.4) * T)
			lamps.append(Vector2(52.0, 17.0) * T)
			_chest(i)
		"control":
			fix("vx_at_console", 5.6, 5.8, Vector2(44, 18), false)
			covers.append(Rect2(LEVER * T - Vector2(22, 9), Vector2(44, 18)))
			goal("belt", "the belt", LEVER.x, LEVER.y + 1.2, 2.0, "Stop the belt", "Pulling the lever")
			fix("vx_ch_servers", 10.6, 5.7, Vector2(40, 14))
			fix("vx_ch_desk_low", 6.2, 12.0, Vector2(40, 20), false)
			lamps.append(LEVER * T + Vector2(0, 26))
		"ash":
			fix("vx_hr_ash", 9.8, 19.6, Vector2(54, 34), false)
			fix("vx_hr_ash", 5.8, 24.6, Vector2(54, 30), false)
			lamps.append(Vector2(7.6, 21.8) * T)
		"records":
			for x in [21.6, 23.2, 33.0, 34.6]:
				fix("vx_sc_war_locker", x, 31.6, Vector2(24, 12))
			for q in [[24.4, 36.3], [31.6, 36.3]]:
				_lamp(fix("vx_cav_desk", q[0], q[1], Vector2(66, 24), false))
			fix("vx_ch_bench", 28.0, 39.2, Vector2(46, 16), false)
			lamps.append(Vector2(28.4, 33.6) * T)
		"guard":
			for x in [43.0, 44.2, 45.4]:
				fix("vx_sc_war_locker", x, 30.6, Vector2(24, 12))
			fix("vx_ld_table", 46.4, 34.8, Vector2(40, 26), false)
			fix("vx_int_bench", 51.6, 37.2, Vector2(46, 16), false)
			lamps.append(Vector2(48.0, 33.4) * T)
			_chest(i)
		"lockers":
			for x in [8.6, 9.8, 11.0, 12.2, 13.4]:
				fix("vx_sc_war_locker", x, 31.6, Vector2(24, 12))
			fix("vx_int_bench", 10.4, 34.6, Vector2(46, 16), false)
			fix("vx_sto_tea", 5.8, 38.2, Vector2(52, 30), false)
			_lamp(Vector2(9.0, 34.0) * T)
	lamps.append(room_centre(i))

# ----------------------------------------------------------------- the belt

func gen_cargo():
	super()
	for k in range(9):
		fed.append(_fuel())

func _fuel() -> String:
	var b := _burning()
	return "" if b.is_empty() else str(LOOKS.get(str(b.stash), "salt"))

## The pallet they are loading from: the nearest to the end of the belt.
func _burning() -> Dictionary:
	var best := {}
	var e := Vector2(BELT_X, BELT_Y[1]) * T
	for c in cargo:
		if c.has("stash") and not c.gone and not c.tagged and (best.is_empty() or e.distance_to(c.p) < e.distance_to(best.p)):
			best = c
	return best

func rate() -> float:
	return float(mission.stash_n) / BURN_T * (HOT if alarm else 1.0) if belt_on else 0.0

func step_mission(dt: float):
	super(dt)
	if dead or leaving:
		return
	if belt_on:
		_burn(dt)
	else:
		_start_again(dt)

func _burn(dt: float):
	var was := floori(ride / T)
	ride += RIDE * dt * (HOT if alarm else 1.0)
	if floori(ride / T) != was:
		fed.pop_front()
		fed.append(_fuel())
	burn += rate() * dt
	while burn >= 1.0:
		burn -= 1.0
		var c := _burning()
		if c.is_empty():
			return
		c.n = int(c.n) - 1
		mission.stash[c.stash] = int(mission.stash[c.stash]) - 1
		mission.burned = int(mission.get("burned", 0)) + 1
		if int(c.n) <= 0:
			c.gone = true
			covers = covers.filter(func(r): return not (r as Rect2).has_point(c.p))

func lever() -> Dictionary:
	return goals.filter(func(q): return str(q.k) == "belt")[0]

func opened(q: Dictionary):
	match str(q.k):
		"dock":
			open_dock()
		"belt":
			belt_on = false
			stopped = 0.0
			relight()
			g.notify("The belt has stopped. Somebody will come and look", Color("#8fe07a"))

func start_belt(who: String):
	belt_on = true
	var q := lever()
	q.done = false
	q.t = 0.0
	relight()
	g.audio.play("clamp", Vector2.ZERO)
	g.notify("%s has started the belt again" % who, Color("#ffb347"))

func _start_again(dt: float):
	stopped += dt
	if alarm:
		if stopped > RESTART_T and enemies.any(func(e): return not e.dead and not e.get("surrendered", false)):
			start_belt("A guard")
		return
	for s in staff:
		if int(s.room) == 0 and str(s.st) == "work" and stopped > 4.0:
			var to: Vector2 = lever().p
			if (s.p as Vector2).distance_to(to) > 16.0:
				stride(s, to, WALK, dt)
				s.away = true
			else:
				start_belt("A stoker")
			return

## Back to the belt when it runs again.
func _step_staff(s: Dictionary, dt: float):
	super(s, dt)
	if str(s.st) == "work" and s.get("away", false) and belt_on:
		if (s.p as Vector2).distance_to(s.home) > 6.0:
			stride(s, s.home, WALK, dt)
		else:
			s.away = false
			s.face = s.base

# ------------------------------------------------------------------ the job

func help() -> Array:
	return [Vector2(48.0, 32.4) * T, 5, "Customs officers"]

func aboard_text() -> String:
	return super() + ", %d burned" % int(mission.get("burned", 0))

func objective_text() -> String:
	return super() + ("" if belt_on or alarm else ". The belt is stopped")

# -------------------------------------------------------------------- light

func light_mood() -> String:
	return "lockdown" if alarm else "store"

func lamp_light(i: int, p: Vector2) -> Array:
	if alarm and i % 2 == 0:
		return [InteriorLight.RED, 0.85, 3.6]
	if p.y < 25.0 * T and p.x > 14.0 * T and p.x < 44.0 * T:
		return [Color(1.0, 0.78, 0.5), 0.6, 3.6]
	return [InteriorLight.WARM, 0.95, 3.8] if i % 3 != 2 else [InteriorLight.LANTERN, 0.85, 3.4]

func paint_light(lm):
	lm.pool(prize_p + Vector2(0, 10), T * 9.0, Color(1.0, 0.48, 0.16), 0.95)
	lm.pool(prize_p + Vector2(0, 6), T * 4.0, Color(1.0, 0.66, 0.3), 0.9)
	lm.pool(LEVER * T + Vector2(0, 14), T * 2.2, Color(1.0, 0.6, 0.3) if belt_on else Color(0.5, 1.0, 0.7), 0.7)
	paint_ways(lm)

# --------------------------------------------------------------------- draw

func draw_prize(v):
	super(v)
	var z0 := Color(0, 0, 0, 1)
	if visible_at(LEVER * T, 60.0):
		v.put("vx_hr_lever" if belt_on else "vx_hr_lever_off", LEVER * T, 0.0, 1.0, z0, 0.0, LEVER.y * T)
	if visible_at(prize_p, 260.0):
		var f := Vector2(BELT_X, 5.5) * T
		v.put("vx_hr_fire_%d" % (int(t * 7.0) % 3), f, 0.0, 1.0, z0, 8.0, f.y + 10.5)
		v.add_light(f + Vector2(0, 26), 34.0, 260.0, Color(1.0, 0.5, 0.18), 1.5 + 0.25 * sin(t * 11.0) + 0.15 * sin(t * 17.3))
	# what rides the belt: a row of packages every tile, the first already in the mouth
	for k in range(fed.size()):
		if str(fed[k]) == "":
			continue
		var y: float = (6.2 + k * 1.45) * T - fmod(ride, T) * 1.45
		if y > float(BELT_Y[1]) * T - 8.0 or y < 5.9 * T:
			continue
		for j in range(3):
			if (k * 5 + j) % 4 != 3 and visible_at(Vector2(BELT_X * T, y), 60.0):
				var p := Vector2(BELT_X * T + (j - 1) * 12.0 + (k % 2) * 2.0, y)
				v.put("vx_hr_one_" + str(fed[k]), p, 0.0, 1.0, z0, 11.5, y + 26.0)
