extends "res://src/planets/after_hours.gd"
## Under the Perihelion: the staff floor, for the heist on the casino
## (careers/casino_heist.gd, scene mode "casinovault"). Everything the tables
## upstairs take comes down the chutes to the counting floor, and from there
## through the round door to the strongroom.
##
##   the ways in   the cashier's stairs and the kitchen lift, down from the
##                 hall, and the loading dock, in a crate. The first two come
##                 with the right to be in some rooms (WAYS), gun away, until
##                 you touch the vault
##   the staff     clerks and cooks (Staff below): they run for an alarm panel
##                 when they see somebody who shouldn't be there. Point a gun at
##                 one and they put their hands up. Nobody can hurt them
##   the door      DOOR_T seconds at the wheel, half that with the box man
##   the bags      six tables, a bag off each; every bag slows you by HEAVY,
##                 and with LADEN or more you can't run
##   the alarm     shuts the ways up to the hall (your driver holds the one you
##                 came by) and brings security down them. The dock stays open
##
## Being seen, cameras, panels and the fight are after_hours.gd's. Models:
## art/voxel/pipeline/casino_vault.py (vx_cav_*).

const DOOR_T := 10.0
const BAG_T := 2.6
const HEAVY := 0.07
const LADEN := 3
const SECURITY_T := 25.0         # s from the alarm to the first of them
const HELD := 30.0               # s someone keeps their hands up after the gun is gone
const STAFF_R := 170.0           # how far the staff see
const DOOR_X := 29.0             # the middle of the round door, tiles
const TABLES := [[-6.4, 2.9, "cash"], [-2.2, 2.9, "gold"], [2.2, 2.9, "gold"], [6.4, 2.9, "cash"], [-6.4, 6.3, "chips"], [6.4, 6.3, "chips"]]

## A corridor's fifth entry: the rooms it runs between.
const PLAN := {
	"body": [1, 0, 57, 44], "cut": 0,
	"rooms": [
		["The counting floor", "", 17, 14, 24, 13, "tile", "count", 1],
		["The loading dock", "", 14, 32, 28, 9, "deck", "dock", 2],
		["The strongroom", "", 20, 2, 18, 9, "vault", "prize", 0],
		["The kitchens", "", 3, 15, 11, 12, "tile", "kitchens", 1],
		["The laundry", "", 4, 31, 8, 9, "deck", "laundry", 0],
		["The guard room", "", 44, 10, 11, 9, "deck", "guard", 1],
		["The cashier's office", "", 44, 23, 11, 9, "tile", "office", 1]],
	"ways": [[27, 11, 4, 3, []], [14, 20, 3, 3, [0, 3]], [41, 15, 3, 3, [0, 5]], [41, 24, 3, 3, [0, 6]], [28, 27, 3, 5, [0, 1]],
		[7, 27, 3, 4, [3, 4]], [12, 35, 2, 3, [4, 1]], [48, 19, 3, 4, [5, 6]], [46, 32, 3, 6, [6, 1]], [42, 35, 4, 3, [6, 1]]],
	"open": [], "service": [8, 16]}
const PASSES := {"front": ["The cashier's office", "The counting floor"], "service": ["The kitchens", "The laundry", "The loading dock"], "dock": []}
## Who works down here: room, tile, job, which way they face, whether they sit.
const STAFF := [[0, 21.4, 20.2, "clerk", PI * 0.5, true], [0, 26.4, 20.2, "clerk", PI * 0.5, true], [0, 21.4, 24.0, "clerk", PI * 0.5, true], [0, 26.4, 24.0, "clerk", PI * 0.5, true], [0, 36.4, 19.0, "clerk", -PI * 0.5, false],
	[3, 6.4, 18.0, "chef", -PI * 0.5, false], [3, 10.6, 22.4, "chef", PI * 0.5, false], [6, 50.6, 27.0, "clerk", PI * 0.5, true]]

var staff: Array = []            # {p, face, who, sit, room, st: "work", "held" or "run", see, till, home}
var bags := 0
var opened := false              # the round door
var touched := false             # you have been at it: no pass is good now
var door_p := Vector2.ZERO
var door_box := Rect2()
var hand: Dictionary = {}        # the goal you are working on

# -------------------------------------------------------------------- build

func plan_of() -> Dictionary:
	return PLAN

func read_city():
	super()
	weather = "clear"

func generate():
	super()
	public.clear()
	for n in PASSES.get(way, []):
		public[n] = true
	pass_ok = way != "dock"
	start_room = {"front": 6, "service": 3, "dock": 1}[way]
	_staff()

func wall_kit() -> Array:
	return ["vx_cav_wall", "vx_cav_wall_low", "vx_cav_top", 1]

## No city, no roof and no street under it: this is inside a hull.
func _below():
	pass

func _haze_mesh() -> Array:
	return [PackedVector2Array(), PackedColorArray(), PackedInt32Array()]

func hang(_q: Vector2i, _z: float, _f: String):
	pass

func _roof_gear():
	pass

func lay_edges(_neon_of: Callable):
	pass

func lay_floors(_kinds: Dictionary):
	for q: Vector2i in tiles:
		var nm: String = gr.model(q.x, q.y)
		var k := (q.x + q.y) % 2
		nm = {"tile": "vx_cav_tile_%d" % k, "vault": "vx_cas_marble"}.get(nm, "vx_cav_deck_%d" % k)
		statics.append([nm, (Vector2(q) + Vector2(0.5, 0.5)) * T, 0.0, RUST_SLOT, -1.5, -10000.0 + q.y * T])

func _ways():
	way_out = [
		{"k": "front", "p": Vector2(52.6, 24.0) * T, "name": "the cashier's stairs", "go": "Go up to the hall"},
		{"k": "service", "p": Vector2(11.4, 16.0) * T, "name": "the kitchen stairs", "go": "Go up to the hall"},
		{"k": "dock", "p": Vector2(37.0, 33.0) * T, "name": "the loading dock", "go": "Out through the dock to your ship"}]
	for w in way_out:
		if str(w.k) == way:
			shut_way = w
	exit_p = shut_way.p
	player.p = exit_p + Vector2(0, 26) if way != "dock" else Vector2(18.6, 38.4) * T
	player.face = PI * 0.5

## Where it stands is drawn, not dealt out: a piece with its middle at a tile.
func fix(nm: String, x: float, y: float, sz := Vector2.ZERO, tall := true) -> Vector2:
	var p := Vector2(x, y) * T
	props.append([nm, p, 0.0, RUST_SLOT, 0.0, p.y + sz.y * 0.5 - 3.0])
	if sz != Vector2.ZERO:
		(solids if tall else covers).append(Rect2(p - sz * 0.5, sz))
	return p

func _furnish(i: int, what: String):
	var r: Rect2i = rooms[i]
	match what:
		"count":
			for k in range(3):
				_lamp(fix("vx_cav_chutes_%d" % k, 18.5 + k * 2.625, 14.8, Vector2(63, 34)))
			for s in STAFF:
				if int(s[0]) == i and s[5]:
					_lamp(fix("vx_cav_desk", s[1], float(s[2]) + 0.95, Vector2(66, 24), false))
			# the cage: what has been counted waits here for the door
			for x in range(33, 41):
				if x != 36 and x != 37:
					fix("vx_cav_bars", x + 0.5, 20.5, Vector2(24, 5))
			for y in range(18, 21):
				fix("vx_cav_bars_side", 33.0, y + 0.5, Vector2(5, 24))
			fix("vx_cav_pallet_0", 34.6, 15.4, Vector2(48, 32))
			fix("vx_cav_pallet_1", 39.4, 19.0, Vector2(48, 32), false)
			fix("vx_cav_trolley", 38.6, 15.2, Vector2(44, 26), false)
			fix("vx_cav_trolley", 32.6, 23.6, Vector2(44, 26), false)
			fix("vx_cav_pallet_1", 38.4, 25.4, Vector2(48, 32), false)
			lamps.append(Vector2(36.6, 17.6) * T)
		"prize":
			for x in range(r.position.x, r.end.x):
				fix("vx_cav_boxes" if (x * 7) % 3 else "vx_cav_boxes_v2", x + 0.5, r.position.y + 0.2, Vector2(24, 12))
			door_p = Vector2(DOOR_X * T, 14.0 * T + 21.0)
			door_box = Rect2((DOOR_X - 2.0) * T, 12.6 * T, 4.0 * T, 1.4 * T)
			solids.append(door_box)
			prize_p = door_p
			goals.append({"k": "door", "name": "the round door", "p": door_p + Vector2(0, 24), "t": 0.0, "done": false})
			for q in TABLES:
				var p := fix("vx_cav_" + str(q[2]), DOOR_X + q[0], r.position.y + q[1], Vector2(74, 34))
				lamps.append(p + Vector2(0, 20))
				goals.append({"k": "bag", "name": "the money", "p": p + Vector2(0, 24), "t": 0.0, "done": false, "shut": true, "prop": props.back()})
			objective = {"kind": "warbase", "p": goals[0].p, "done": false, "taken": false}
			got = false
		"kitchens":
			_lamp(fix("vx_sh_kitchen_grill", 5.9, 15.7, Vector2(112, 18)))
			for y in [18.6, 22.0, 25.0]:
				fix("vx_int_fridge_%d" % int(y - 18.0), 3.6, y, Vector2(22, 16))
			for q in [[7.0, 20.2], [9.4, 20.2], [7.0, 24.4], [9.4, 24.4]]:
				fix("vx_cav_prep", q[0], q[1], Vector2(52, 18), false)
			lamps.append(Vector2(8.4, 22.4) * T)
			fix("vx_int_clut_barrels", 12.8, 25.8, Vector2(26, 20), false)
		"laundry":
			for k in range(4):
				fix("vx_ph_laundry", 5.0 + k * 1.75, 31.9, Vector2(40, 26), false)
			fix("vx_sk_sojourn_linen", 5.0, 36.4, Vector2(36, 70), false)
			fix("vx_cav_bag", 9.6, 38.4)
			fix("vx_cav_bag", 10.4, 38.9)
			lamps.append(Vector2(8.0, 34.4) * T)
		"dock":
			for q in [["vx_int_crates", 15.0, 33.0], ["vx_int_crates", 16.3, 33.2], ["vx_int_cargo_box", 23.4, 33.0], ["vx_int_cargo_box", 24.6, 33.1], ["vx_int_crates", 40.8, 39.6], ["vx_int_clut_barrels", 15.0, 39.8],
				["vx_int_cargo_box", 28.0, 39.6], ["vx_int_crates", 29.2, 39.4], ["vx_int_loader_bot", 33.6, 33.4]]:
				fix(q[0], q[1], q[2], Vector2(26, 22), false)
			fix("vx_cav_pallet_0", 21.0, 39.2, Vector2(48, 32))
			fix("vx_ld_luggage_0", 34.4, 38.6, Vector2(88, 40), false)
			if way == "dock":
				fix("vx_int_crates", 18.6, 37.4, Vector2(26, 18), false)
			lamps.append(Vector2(18.0, 36.0) * T)
			lamps.append(Vector2(29.0, 36.0) * T)
			lamps.append(Vector2(37.0, 35.6) * T)
			_chest(i)
		"guard":
			for x in [45.2, 46.4, 53.6]:
				fix("vx_sc_war_locker", x, 10.7, Vector2(24, 12))
			fix("vx_at_console", 50.0, 11.2, Vector2(44, 18), false)
			fix("vx_ld_table", 47.4, 15.4, Vector2(40, 26), false)
			lamps.append(Vector2(50.0, 14.0) * T)
			_chest(i)
		"office":
			_lamp(fix("vx_cav_desk", 50.6, 27.95, Vector2(66, 24), false))
			for x in [45.4, 47.0]:
				fix("vx_at_bookshelf" if x < 46.0 else "vx_sc_war_locker", x + (0.0 if x < 46.0 else 0.8), 23.7, Vector2(48 if x < 46.0 else 24, 12))
			fix("vx_at_plant", 54.2, 30.9, Vector2(18, 14), false)
			fix("vx_cav_trolley", 46.0, 30.6, Vector2(44, 26), false)
			lamps.append(Vector2(52.6, 26.0) * T)
	lamps.append(room_centre(i))

func _staff():
	for s in STAFF:
		var p := Vector2(s[1], s[2]) * T
		staff.append({"p": p, "home": p, "face": float(s[4]), "base": float(s[4]), "who": Folk.make(str(s[3]), 60 + staff.size() * 7, 9 if s[3] == "clerk" else -1), "sit": bool(s[5]),
			"room": int(s[0]), "st": "work", "see": 0.0, "till": 0.0, "walk": 0.0, "moving": false})

# -------------------------------------------------------------- being there

func passes() -> bool:
	return not touched and bags == 0 and super()

## A corridor is open when both its ends are.
func _by_public() -> bool:
	var q := Vector2i(floori(player.p.x / T), floori(player.p.y / T))
	for w in PLAN.ways:
		if Rect2i(w[0], w[1], w[2], w[3]).has_point(q) and not (w[4] as Array).is_empty():
			return (w[4] as Array).all(func(i): return public.has(str(PLAN.rooms[i][0])))
	return false

func pace_mult() -> float:
	return super() * (1.0 - HEAVY * bags)

func want_sprint(raw: Vector2) -> bool:
	return bags < LADEN and super(raw)

func step_mission(dt: float):
	super(dt)
	if not dead and not leaving:
		for s in staff:
			_step_staff(s, dt)

## They work, until they see someone who shouldn't be there.
func _step_staff(s: Dictionary, dt: float):
	s.moving = false
	var d: Vector2 = player.p - (s.p as Vector2)
	var l := d.length()
	var here: bool = l < STAFF_R * 1.2 and los(s.p, player.p)
	if here and bool(player.aim) and absf(angle_difference(aim.angle(), (-d).angle())) < 0.35 and str(s.st) != "held":
		s.st = "held"
		s.sit = false
		g.audio.play("tick", Vector2.ZERO, -4.0)
	match str(s.st):
		"held":
			if here and bool(player.aim):
				s.till = t + HELD
			s.face = turn(float(s.face), d.angle(), dt, 6.0)
			if t > float(s.till):
				s.st = "run"
		"run":
			_run_for_it(s, dt)
		"work":
			if alarm:
				if l < STAFF_R:
					s.st = "held"          # they keep out of a gunfight
					s.sit = false
					s.till = INF
				return
			var seen: bool = here and t > GRACE and not passes() and not Heists.has(mission, "inside") and l < STAFF_R and (l < 50.0 or absf(angle_difference(float(s.face), d.angle())) < 1.2)
			s.see = clampf(float(s.see) + (dt / 1.3 if seen else -dt * 0.4), 0.0, 1.0)
			if float(s.see) >= 1.0:
				s.st = "run"
				s.sit = false
				g.audio.play("alert", Vector2.ZERO, -6.0)
				g.notify("The %s has seen you and is running for the alarm. Point a gun at them and they'll stop" % ("cook" if str(s.who.job) == "chef" else "clerk"), Color("#ff6b4a"))

func _run_for_it(s: Dictionary, dt: float):
	if alarm:
		s.st = "held"
		s.till = INF
		return
	var best := Vector2.INF
	if not sec.is_empty() and not bool(sec.looped):
		for pn in sec.panels:
			var to: Vector2 = SiteStealth._front(pn.p)
			if (int(pn.room) != goal_room or opened) and to.distance_to(s.p) < best.distance_to(s.p):
				best = to
	if best == Vector2.INF:
		s.st = "held"                      # no panel answers: they give up
		s.till = INF
		return
	walk_path(s, best, 88.0, dt)
	if (s.p as Vector2).distance_to(best) < 24.0:
		SiteStealth.alarm(self, "clerk")

func raise_alarm():
	if alarm:
		return
	alarm = true
	var ride: bool = Heists.has(mission, "driver")
	police_t = SECURITY_T + (LATE if ride else 0.0)
	for w in way_out:
		if str(w.k) != "dock" and not (ride and w == shut_way):
			w["shut"] = true
	near = null
	for e in enemies:
		if not e.dead:
			e.state = "fight"
			e.hunt = true
	g.audio.play("alert", Vector2.ZERO)
	g.combat.alert("Out by %s. Security in %d seconds" % [_open_names(), int(police_t)], Color("#ff6b4a"), true, "Alarm")
	if ride:
		g.heists.say(mission, "driver", "They know. I've a foot in the door you came by, and I can't keep it there all night.")
	relight()

## Security, down from the hall by the stairs furthest from you.
func _police():
	var from_w: Dictionary = way_out[0] if (way_out[0].p as Vector2).distance_to(player.p) > (way_out[1].p as Vector2).distance_to(player.p) else way_out[1]
	for k in range(2 + int(tier_n() / 2)):
		var e := spawn_enemy((from_w.p as Vector2) + Vector2(rng.randf_range(-26, 26), rng.randf_range(24, 44)), 6 if from_w == way_out[0] else 3, "")
		e.state = "fight"
		e.hunt = true
		cops += 1
	g.audio.play("alert", Vector2.ZERO)
	g.notify("Casino security is coming down %s" % str(from_w.name), Color("#ff8a5a"))

# ------------------------------------------------------------------ the job

func work_t() -> float:
	return BAG_T if str(hand.get("k", "")) == "bag" else DOOR_T * (0.5 if Heists.has(mission, "box") else 1.0)

func work_on(dt: float):
	for q in goals:
		if q.get("on", false):
			hand = q
			touched = true
	super(dt)
	for q in goals:
		if not q.get("on", false) and not q.done:
			q.t = 0.0

func _finish(q: Dictionary):
	q.done = true
	q.on = false
	sparks.append({"p": q.p, "t": 0.6, "col": Color(1.0, 0.85, 0.4)})
	if str(q.k) == "door":
		opened = true
		solids.erase(door_box)
		for x in [-2.35, 2.35]:                 # the frame stays
			solids.append(Rect2((DOOR_X + x - 0.35) * T, 12.6 * T, 0.7 * T, 1.9 * T))
		solids.append(Rect2((DOOR_X - 4.6) * T, 14.2 * T, 2.4 * T, 1.0 * T))
		for b in goals:
			b.erase("shut")
		build_nav()
		relight()
		g.audio.play("clamp", Vector2.ZERO)
		g.audio.play("discover", Vector2.ZERO, -4.0)
		g.notify("The door is open. Fill what you can carry: every bag slows you down", Color("#8fe07a"))
		return
	bags += 1
	got = true
	objective.done = true
	objective.taken = true
	q.prop[0] = "vx_cav_table"
	g.audio.play("collect", Vector2.ZERO)
	var w: Array = g.bigjob.worth(bags)
	g.notify("Bag %d of %d: %s CR so far%s" % [bags, g.bigjob.BAGS, g.fmt(float(w[0]) + float(w[1])), "" if float(w[1]) <= 0.0 else ", %s of it your own" % g.fmt(w[1])], Color("#8fe07a"))
	if bags == g.bigjob.BAGS:
		g.heists.say(mission, "box", "That's the room. I've never seen one empty before. Let's go.")

func goal_prompt(q: Dictionary) -> String:
	var door := str(q.k) == "door"
	if working and q.get("on", false):
		return "%s  %d%%" % ["Working the wheel" if door else "Filling a bag", int(100.0 * float(q.t) / work_t())]
	return g.controls.prompt("interact") + (" Crack the round door" if door else " Fill a bag")

func exit_prompt() -> String:
	var tail := ""
	if bags > 0:
		tail = " with %d bag%s" % [bags, "" if bags == 1 else "s"]
	return "%s %s%s" % [g.controls.prompt("interact"), str(nearest_way().get("go", "Leave")), tail]

func objective_text() -> String:
	if not opened:
		return "Crack the round door on the counting floor, %d m" % int((goals[0].p as Vector2).distance_to(player.p) / 10.0)
	if bags == 0:
		return "Fill your bags in the strongroom"
	return "%d of %d bags. Out by %s" % [bags, g.bigjob.BAGS, _open_names()]

func feed_suit():
	super()
	if suit == null:
		return
	var here: String = gr.place(floori(player.p.x / T), floori(player.p.y / T))
	var line := "unseen"
	if alarm:
		line = "ALARM"
	elif passes():
		line = "nobody minds you here"
	elif pass_ok and not touched and bags == 0:
		line = "put the gun away" if gun_out() else "you're not expected here"
	elif enemies.any(func(e): return not e.dead and str(e.state) == "fight"):
		line = "seen"
	suit.set_place(str(mission.name), "%s  ·  %s" % [here if here != "" else "A corridor", line])

# --------------------------------------------------------------------- out

func leave():
	if leaving:
		return
	close_loot()
	SiteOffer.leaving(self)
	if g.get("roles") != null:
		g.roles.squad_back(downed(true), bags > 0)
		g.roles.set_injury(g.personal.max_hp() - float(player.hp))
	leaving = g.bigjob.leave(str(nearest_way().get("k", "dock")), bags, alarm, opts.get("back", {}))

func die():
	var was := dead
	super()
	if dead and not was:
		g.bigjob.caught()

# -------------------------------------------------------------------- light

func light_mood() -> String:
	return "lockdown" if alarm else "store"

func lamp_light(i: int, _p: Vector2) -> Array:
	if alarm:
		return [InteriorLight.RED, 0.85, 3.6] if i % 2 == 0 else [InteriorLight.WARM, 0.4, 3.0]
	return [InteriorLight.WARM, 1.0, 3.8] if i % 3 != 2 else [InteriorLight.LANTERN, 0.85, 3.4]

func paint_light(lm):
	lm.pool(door_p + Vector2(0, 20), T * 3.4, Color(1.0, 0.82, 0.5), 0.9)
	if opened:
		lm.pool(Vector2(DOOR_X, 7.0) * T, T * 7.0, Color(1.0, 0.8, 0.42), 0.8)
	for w in way_out:
		if not w.get("shut", false):
			lm.pool(w.p, T * 2.8, Color(1.0, 0.8, 0.5), 0.7)
	SiteStealth.paint(self, lm)

# --------------------------------------------------------------------- draw

func draw_way(v, w: Dictionary, off: bool):
	var p: Vector2 = (w.p as Vector2) + Vector2(0, -T * 0.9)
	var dock := str(w.k) == "dock"
	v.put("vx_rf_shutter" if off else "vx_cav_dock" if dock else "vx_cav_staff", p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y + 2.0)
	v.add_light(p + Vector2(0, 8), 30.0, 100.0, Color(1.0, 0.2, 0.15) if off else Color(1.0, 0.8, 0.5), 0.6 + (0.4 * sin(t * 7.0) if off else 0.0))

func draw_prize(v):
	if visible_at(door_p, 160.0):
		for i in range(2):
			v.put("vx_cav_door_%s%d" % ["open_" if opened else "", i], door_p + Vector2((i - 0.5) * 60.0, 0), 0.0, 1.0, Color(0, 0, 0, 1), 0.0, door_p.y - (12.0 if opened else 0.0))
		v.add_light(door_p + Vector2(0, 20), 40.0, 150.0, Color(1.0, 0.8, 0.45), 0.9)
	for s in staff:
		if visible_at(s.p, 60.0):
			_draw_staff(v, s)
	if bags > 0 and not dead:
		carried(v, player, bags, 0.0)

## The bags you carry, one at each side; up in the hall too (casino_watch.gd).
static func carried(v, who: Dictionary, n: int, z: float):
	for s in ([1.0, -1.0] if n > 1 else [1.0]):
		var p: Vector2 = who.p + Vector2.from_angle(float(who.face) + 1.9 * s) * 10.0
		v.put("vx_cav_bag", p, float(who.face), 0.75, Color(0, 0, 0, 1), z + 3.0, p.y)

func _draw_staff(v, s: Dictionary):
	var o: float = (s.p as Vector2).y + 0.1
	match str(s.st):
		"work":
			if s.sit:
				Folk.draw(v, s.who, s.p, float(s.face), 5.0, o, 0.0, false, "type%d" % (int(t * 3.0 + float(s.p.x)) % 2), "sit")
			else:
				Folk.draw(v, s.who, s.p, float(s.face), 0.0, o, 0.0, false, "work%d" % (int(t * 2.0 + float(s.p.x)) % 2))
		"run":
			Folk.draw(v, s.who, s.p, float(s.face), 0.0, o, float(s.walk), bool(s.moving))
		_:
			Folk.draw(v, s.who, s.p, float(s.face), 0.0, o, 0.0, false, "hup")
