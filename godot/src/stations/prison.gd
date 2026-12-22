extends "res://src/stations/derelict.gd"
## Gravelock prison on foot (Star Citizen's prison is the reference). You
## wake in the cell block with your guns and your ship in the impound, and
## serve your sentence (careers/law.gd keeps the clock and the merits):
##
##  * Mine the ore veins in the tunnels with the prison drill (hold still by
##    a vein, E): every ore is a merit off the sentence, and now and then the
##    rock gives up a cutting charge someone hid there.
##  * The commissary trades merits for a cutting charge.
##  * Sleep in your bunk: time runs law.REST_SPEED times faster, no merits.
##  * Guards leave inmates alone in the cell block, the mess and the working
##    tunnels. The old workings at the far end are off limits: a guard who
##    sees you there raises the alarm, and so does hitting a guard.
##  * The escape: sneak through the old workings to the sealed shaft hatch,
##    blow it with a cutting charge (the blast rings the alarm), climb
##    through to the impound dock and fly your ship out past the prison
##    guard (law.foot_escape(): the flight leg of the break).
##  * Knocked out, you are dragged back with a longer sentence
##    (law.recapture()). Serve the time and the release gate opens by
##    itself (law.release()).
##
## The layout is the same every visit (fixed seed): Gravelock is one place.
## Mounted by g.scenes ("prison" mode, law.ensure_mode()).

const PRISON_SEED := 4401
const PRISON_TIER := 3              # 4x3 or 3x4 cells
const DRILL_RATE := 1.2             # ore a second at a vein
const DRILL_R := 30.0
const VEIN_ORE := [8, 14]           # ore in a fresh vein
const VEIN_REGROW := 25.0           # s per ore a worked vein grows back
const VEIN_RES := [1, 2, 3, 4]      # iron, copper, titanium, cobalt
const FUSE := 4.0                   # s from planting the charge to the blast
const DIM_SIGHT := 0.55             # guards' sight in the dim old workings (x SEE_R) out of the alarm
const HATCH_GUARDS := 1             # guards left by the hatch itself
const PR_SLOT := 61                 # Gravelock orange: jumpsuits, cell frames, wall bands
const PR_ORANGE := "#e8661e"
const FACILITY := ["cellblock", "commissary", "mess"]   # poured concrete; the rest is cut rock
const LAMP_FACILITY := Color(0.78, 0.9, 1.0, 0.95)      # cold floodlight white
const LAMP_TUNNEL := Color(1.0, 0.6, 0.24, 0.75)        # sodium work lamps
const LAMP_OLD := Color(1.0, 0.28, 0.18, 0.4)           # dim red in the old workings
const INMATE_NAMES := ["Rook", "Benny Sall", "Ma Teague", "Ozzie Venn", "Kit Darrow", "Juno Pike"]
const INMATE_SAY := ["Keep your head down in the old workings.", "Guards never look behind the pipe runs.",
	"Copper veins pay the same merits as iron. Drill what's close.", "Somebody stashes charges in the rock. Keep drilling.",
	"The commissary takes merits for anything. Anything.", "Sleep it off if you like. The clock runs faster in a bunk."]

var veins: Array = []               # {p, res, n, max, grow}
var rocks: Array = []               # boulders in the tunnels: [model, p]
var inmates: Array = []             # {p, to, face, walk, moving, wait, room, name, say}
var restricted := {}                # room index -> true (the old workings and the shaft)
var bunk_p := Vector2.ZERO
var counter_p := Vector2.ZERO
var work := {}                      # drilling: {ref, acc}
var warn_t := -9.0
var said := {}                      # inmates who already spoke to you this stay
var posts: Array = []               # guard posts: their searchlights sweep the cell block

func setup(game, o := {}):
	o = o.duplicate()
	o.mission = prison_mission()
	super.setup(game, o)
	vox.set_tint(RUST_SLOT, Color("#4a5260"))
	vox.set_tint(SITE_SLOT, Color("#ff7a2a"))
	vox.set_tint(PR_SLOT, Color(PR_ORANGE))
	vox.set_tint(g.personal.SLOT_SUIT, Color(PR_ORANGE))   # your jumpsuit
	for r in VEIN_RES:
		vox.set_tint(int(r), Color(g.db.res(int(r)).color))

## Intake strips your suit: an orange Gravelock jumpsuit, bare head, no
## armour or pack. Only the drawing changes, so your own gear (still in your
## saved look) is back the moment you walk out, by escape or release.
func player_look() -> Dictionary:
	var lk: Dictionary = g.personal.look().duplicate()
	lk.helmet = ""
	lk.torso = ""
	lk.legs = ""
	lk.pack = ""
	return lk

## v0.153 cosy interiors: sodium lamps down the tunnels, cold white over
## the cell block, mess and commissary warm, the off-limits workings and
## the shaft in dim red with red glow along their walls.
func light_mood() -> String:
	return "prison"

func lamp_light(_i: int, p: Vector2) -> Array:
	var k := site_kind(room_of(p))
	if k in ["commissary", "mess"]:
		return [InteriorLight.WARM, 0.9, 3.6]
	var c := lamp_col(p)
	if restricted.has(room_of(p)):
		return [LAMP_OLD, 0.5, 3.2]          # the flicker stays live (live_lamp())
	return [Color(c.r, c.g, c.b), 0.85 if k == "cellblock" else 0.9, 3.7]

func live_lamp(p: Vector2) -> bool:
	return restricted.has(room_of(p))

func edge_light(q: Vector2i) -> Array:
	var i := room_of((Vector2(q) + Vector2(0.5, 0.5)) * T)
	if restricted.has(i):
		return [InteriorLight.RED, 0.18]
	if site_kind(i) == "cellblock":
		return [InteriorLight.CYAN, 0.12]
	return []

static func prison_mission() -> Dictionary:
	return {"type": "prison", "foe": "guard", "tier": PRISON_TIER, "seed": PRISON_SEED, "illegal": false,
		"name": "Gravelock", "site": "Gravelock prison", "wi": -1, "reward": 0}

func tier_n() -> int:
	return 1                        # guards fight like Easy-tier security

func spawn_allies():
	pass                            # your hired crew don't follow you inside

func generate():
	plan = SiteLayout.plan("prison", PRISON_TIER, rng)
	mw = int(plan.w)
	mh = int(plan.h)
	for rm in plan.rooms:
		rooms.append(rm.r)
	tiles = plan.tiles
	start_room = int(plan.start)
	goal_room = int(plan.goal)
	name_rooms()
	exit_p = room_centre(start_room)
	player.p = exit_p + Vector2(0, T)
	build()
	reskin()
	crates.clear()                  # nothing to loot in a prison
	var by_hatch := 0
	for e in enemies.duplicate():
		if int(e.room) == goal_room:
			by_hatch += 1
			if by_hatch > HATCH_GUARDS:
				enemies.erase(e)
	place_fixtures()
	place_veins()
	place_rocks()
	place_inmates()
	player.p = clear_spot(bunk_p + Vector2(T * 1.4, T * 0.4))
	objective = {"kind": "hatch", "p": room_centre(goal_room), "done": false, "taken": false, "planted": false, "fuse": 0.0, "open": false}

## Cell block at the start, the shaft at the far end, the old workings in
## front of it (off limits), a commissary and a mess near the cells, and
## the working tunnels between.
func name_rooms():
	var maxd := int(plan.dist[goal_room])
	var near_cells: Array = []
	for i in range(rooms.size()):
		var d := int(plan.dist[i])
		var k := "mine"
		if i == start_room:
			k = "cellblock"
		elif i == goal_room:
			k = "shaft"
			restricted[i] = true
		elif d >= maxd - 1 and maxd >= 3:
			k = "workings"
			restricted[i] = true
		elif d == 1:
			near_cells.append(i)
		plan.rooms[i].kind = k
	if not near_cells.is_empty():
		plan.rooms[int(near_cells[0])].kind = "commissary"
	if near_cells.size() > 2:
		plan.rooms[int(near_cells[1])].kind = "mess"

func room_of(p: Vector2) -> int:
	for i in range(rooms.size()):
		if in_room(p, i):
			return i
	return -1

func in_restricted(p: Vector2) -> bool:
	return restricted.has(room_of(p))

func rooms_of_kind(k: String) -> Array:
	var out: Array = []
	for i in range(rooms.size()):
		if site_kind(i) == k:
			out.append(i)
	return out

## Your bunk in the cell block, the commissary counter and the sealed hatch.
func place_fixtures():
	var r: Rect2i = rooms[start_room]
	bunk_p = free_spot(start_room, Vector2(16, 32) * V, Vector2((r.position.x + 2.5) * T, (r.end.y - 2.5) * T))
	SiteFurnish.put(self, "vx_int_bunk", bunk_p, Vector2(16, 32) * V, 1)
	var cm := rooms_of_kind("commissary")
	var ci: int = int(cm[0]) if not cm.is_empty() else start_room
	counter_p = free_spot(ci, Vector2(34, 12) * V, room_centre(ci) + Vector2(0, -T * 1.5))
	SiteFurnish.put(self, "vx_int_counter", counter_p, Vector2(34, 12) * V, 1)
	# the guard post over the cell block floor, its searchlight sweeping
	var pp := free_spot(start_room, Vector2(26, 22) * V, room_centre(start_room) + Vector2(T * 2.0, -T * 0.5))
	if pp.distance_to(bunk_p) > T * 2.0:
		SiteFurnish.put(self, "vx_pr_guard_post", pp, Vector2(26, 22) * V, 1)
		props[-1][3] = PR_SLOT
		posts.append(pp)
	var gp := room_centre(goal_room)
	props.append(["vx_int_bulkhead", gp + Vector2(0, -T * 0.6), 0.0, SITE_SLOT, 0.0, gp.y - T * 0.5])
	lamps.append(gp)

## The prison look over the site builder's station pieces: cut rock (cave
## floor, rock faces) in the tunnels and corridors, poured concrete and
## painted walls in the cell block, commissary and mess, red and white
## stripes across each doorway into the old workings, and the Gravelock
## orange on the prison's own pieces.
func reskin():
	var fac := {}
	var old := {}
	for i in range(rooms.size()):
		var r: Rect2i = rooms[i]
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if site_kind(i) in FACILITY:
					fac[Vector2i(x, y)] = true
				if restricted.has(i):
					old[Vector2i(x, y)] = true
	for st in statics:
		var key := Vector2i((st[1] as Vector2) / T)
		if str(st[0]).begins_with("vx_int_floor_hazard"):
			for d in [Vector2i.ZERO, Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
				if old.has(key + d):
					st[0] = "vx_pr_keepout"
					lamps.append(st[1])
					break
		else:
			st[0] = Vary.tile("vx_pr_conc" if fac.has(key) else "vx_pr_rock_floor", key.x, key.y)
			st[3] = PR_SLOT
	for pr in props:
		var nm := str(pr[0])
		var p: Vector2 = pr[1]
		if nm.begins_with("vx_int_hull_ew"):
			var k := Vector2i((p + Vector2(0, T * 0.5)) / T)
			pr[0] = Vary.tile("vx_pr_wall" if fac.has(k) else "vx_pr_rock_wall", k.x, k.y)
			pr[3] = PR_SLOT
		elif nm == "vx_int_wall_low":
			var k := Vector2i((p - Vector2(0, T * 0.5)) / T)
			pr[0] = "vx_int_wall_low" if fac.has(k) else "vx_pr_rock_low"
		elif nm == "vx_int_hull_ns":
			var kw := Vector2i((p - Vector2(T * 0.5, 0)) / T)
			var ke := Vector2i((p + Vector2(T * 0.5, 0)) / T)
			if not (fac.has(kw) or fac.has(ke)):
				pr[0] = "vx_pr_rock_side"
		elif nm == "vx_int_cover_cases" and not fac.has(Vector2i(p / T)):
			pr[0] = "vx_pr_ore_cart"     # in the tunnels the cover is ore carts
			pr[3] = PR_SLOT
		elif nm.begins_with("vx_pr_"):
			pr[3] = PR_SLOT
			if nm == "vx_pr_floodlight":
				lamps.append(p)

func lamp_col(p: Vector2) -> Color:
	var i := room_of(p)
	if restricted.has(i):
		var c := LAMP_OLD
		c.a *= 0.75 + 0.25 * sin(t * 11.0 + p.x * 0.13) * sin(t * 3.7 + p.y)
		return c
	if i >= 0 and site_kind(i) in FACILITY:
		return LAMP_FACILITY
	return LAMP_TUNNEL

## A clear spot in room i for a footprint, as close to want as there is.
func free_spot(i: int, sz: Vector2, want: Vector2) -> Vector2:
	var r: Rect2i = rooms[i]
	var best := want
	var bd := INF
	for y in range(r.position.y + 2, r.end.y - 1):
		for x in range(r.position.x + 2, r.end.x - 1):
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * T
			var d := p.distance_to(want)
			if d < bd and SiteFurnish.clear(self, p, sz, [], 6.0):
				bd = d
				best = p
	return best

func place_veins():
	var vr := rooms_of_kind("mine")
	if vr.is_empty():
		vr = [start_room]
	for i in vr:
		var r: Rect2i = rooms[i]
		var n := clampi(r.size.x * r.size.y / 70, 2, 4)
		for k in range(n):
			for attempt in range(12):
				var p := Vector2((r.position.x + rng.randf_range(1.5, r.size.x - 1.5)) * T, (r.position.y + rng.randf_range(1.2, r.size.y - 1.5)) * T)
				if SiteFurnish.clear(self, p, Vector2(22, 18), [], 10.0) and veins.all(func(o): return o.p.distance_to(p) > T * 3.0):
					var m := rng.randi_range(int(VEIN_ORE[0]), int(VEIN_ORE[1]))
					veins.append({"p": p, "res": int(VEIN_RES[rng.randi() % VEIN_RES.size()]), "n": m, "max": m, "grow": 0.0, "v": rng.randi() % 2})
					solids.append(Rect2(p - Vector2(11, 8), Vector2(22, 16)))
					break

## Raw rock in the tunnels: boulders (cover) so the working and old rooms
## read as cut into the asteroid rather than station decks.
func place_rocks():
	for i in range(rooms.size()):
		var k := site_kind(i)
		if not k in ["mine", "workings", "shaft"]:
			continue
		var r: Rect2i = rooms[i]
		for n in range(clampi(r.size.x * r.size.y / 60, 2, 5)):
			for attempt in range(10):
				var p := Vector2((r.position.x + rng.randf_range(1.2, r.size.x - 1.2)) * T, (r.position.y + rng.randf_range(1.5, r.size.y - 1.2)) * T)
				if SiteFurnish.clear(self, p, Vector2(26, 20), SiteFurnish.keep_out(self, i), 8.0):
					rocks.append(["vx_ter_rock_l%d" % (rng.randi() % 2), p])
					covers.append(Rect2(p - Vector2(13, 9), Vector2(26, 18)))
					break

func place_inmates():
	var open: Array = []
	for i in range(rooms.size()):
		if not restricted.has(i):
			open.append(i)
	for k in range(INMATE_NAMES.size()):
		var ri: int = int(open[k % open.size()])
		var p := clear_spot(room_centre(ri) + Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-1.0, 1.5)) * T)
		inmates.append({"p": p, "to": p, "face": rng.randf() * TAU, "walk": 0.0, "moving": false, "wait": rng.randf_range(1.0, 4.0),
			"room": ri, "name": INMATE_NAMES[k], "say": INMATE_SAY[k % INMATE_SAY.size()]})

# ---------------------------------------------------------------- the law

func law():
	return g.law

func resting() -> bool:
	return bool(law().st().prison.get("rest", false))

## Guards only go for you in the alarm, or when they catch you in the old
## workings (which rings it).
func target_of(e: Dictionary) -> Dictionary:
	if alarm:
		return super.target_of(e)
	if t > GRACE and in_restricted(player.p) and not dead and sees(e):
		caught("A guard spotted you in the old workings")
		return super.target_of(e)
	return {}

## The old workings are dim: guards see half as far until the alarm.
func see_r() -> float:
	return SEE_R if alarm else SEE_R * DIM_SIGHT

func caught(why: String):
	if alarm:
		return
	g.combat.alert(why + ": the alarm is ringing", Color("#ff6b4a"))
	raise_alarm()

func raise_alarm():
	alarm = true
	for e in enemies:
		if not e.dead:
			e.state = "fight"
			e.hunt = true
	alarm_wave = 2
	alarm_wave_t = t + ALARM_DELAY
	g.audio.play("alert", Vector2.ZERO)
	law().st().prison.alarms = int(law().st().prison.get("alarms", 0)) + 1

func hurt_enemy(e: Dictionary, dmg: float, from: Vector2, blast := false, mine := true):
	if not alarm:
		caught("You struck a guard")
	super.hurt_enemy(e, dmg, from, blast, mine)

func fire() -> bool:
	if t - warn_t > 2.0:
		warn_t = t
		g.notify("Your weapons are in the impound", Color("#ffb347"))
	return false

func grenade() -> bool:
	return fire()

func reload():
	pass

## Knocked out: dragged back to the cells with a longer sentence.
func die():
	if dead:
		return
	dead = true
	player.hp = 0.0
	work = {}
	law().recapture("knocked out")
	g.audio.play("explode", Vector2.ZERO)
	if g.get("scenes") != null:
		g.scenes.exit({"exit_label": "RECAPTURED", "exit_sub": "Gravelock"})

func leave():
	pass                            # the release gate opens when the time is served

# ---------------------------------------------------------------- the day

func _process(dt: float):
	if g == null:
		return
	if resting() and not dead:
		var mv: Vector2 = g.controls.move_vector() if bot == null else bot.move_dir
		if mv.length() > 0.3 or alarm:
			law().set_rest(false)
	super._process(dt)
	if dead or leaving:
		return
	step_work(dt)
	step_veins(dt)
	step_inmates(dt)
	step_hatch(dt)

func step_player(dt: float):
	if resting():
		player.moving = false
		player.p = bunk_p + Vector2(0, 2)
		return
	super.step_player(dt)

func step_work(dt: float):
	if work.is_empty():
		return
	var o: Dictionary = work.ref
	if player.moving or resting() or player.p.distance_to(o.p) > DRILL_R + 8.0 or int(o.n) <= 0:
		work = {}
		return
	work.acc = float(work.acc) + DRILL_RATE * dt
	player.face = (o.p - player.p).angle()
	if int(t * 10.0) % 2 == 0:
		sparks.append({"p": o.p + Vector2(rng.randf_range(-7, 7), rng.randf_range(-4, 2)), "t": 0.2, "col": Color(g.db.res(int(o.res)).color)})
	if float(work.acc) >= 1.0:
		var n := mini(int(work.acc), int(o.n))
		work.acc = float(work.acc) - n
		o.n = int(o.n) - n
		law().add_merits(n)
		if int(o.n) <= 0:
			g.notify("Vein worked out: it grows back in time", Color("#a7e2d6"))
			work = {}

## For tests: drill a vein for secs of work; returns merits earned.
func drill(o: Dictionary, secs: float) -> int:
	var before := int(law().st().prison.get("merits", 0))
	player.p = o.p + Vector2(0, DRILL_R - 6.0)
	work = {"ref": o, "acc": 0.0}
	var k := 0
	while k < int(secs * 10.0) and not work.is_empty():
		player.moving = false
		step_work(0.1)
		k += 1
	return int(law().st().prison.get("merits", 0)) - before

func step_veins(dt: float):
	for o in veins:
		if int(o.n) < int(o.max):
			o.grow = float(o.grow) + dt
			if float(o.grow) >= VEIN_REGROW:
				o.grow = 0.0
				o.n = int(o.n) + 1

func step_inmates(dt: float):
	for m in inmates:
		m.wait = float(m.wait) - dt
		m.moving = false
		if float(m.wait) <= 0.0:
			var r: Rect2i = rooms[int(m.room)]
			m.to = Vector2((r.position.x + rng.randf_range(1.5, r.size.x - 1.5)) * T, (r.position.y + rng.randf_range(1.5, r.size.y - 1.5)) * T)
			m.wait = rng.randf_range(3.0, 8.0)
		var d: Vector2 = m.to - m.p
		if d.length() > 4.0:
			var step: Vector2 = d.normalized() * minf(d.length(), 30.0 * dt)
			var np := move(m.p, step, 6.0)
			if np.distance_to(m.p) < step.length() * 0.3:
				m.to = m.p          # walked into something: stand a while
			m.walk = float(m.walk) + np.distance_to(m.p)
			m.p = np
			m.face = d.angle()
			m.moving = true

func step_hatch(dt: float):
	if not objective.planted or objective.open:
		return
	objective.fuse = float(objective.fuse) - dt
	if int(t * 4.0) % 2 == 0:
		sparks.append({"p": objective.p + Vector2(rng.randf_range(-5, 5), -6), "t": 0.15, "col": Color(1.0, 0.4, 0.2)})
	if float(objective.fuse) <= 0.0:
		objective.open = true
		blasts.append({"p": objective.p, "t": 0.5, "r": 60.0})
		shake = 0.5
		g.audio.play("explode", Vector2.ZERO)
		g.notify("The hatch is open: climb through to the impound dock", Color("#ffb347"))
		caught("The blast shook the whole rock")

func check_objective():
	pass

# ---------------------------------------------------------------- interact

func update_near():
	near = null
	prompt = ""
	if dead:
		return
	var p: Vector2 = player.p
	var lw = law()
	var key: String = g.controls.prompt("interact")
	if resting():
		near = {"kind": "bunk", "at": bunk_p}
		prompt = "Asleep in your bunk: time runs %d times faster. Move to get up" % int(lw.REST_SPEED)
		return
	if p.distance_to(objective.p) < 40.0:
		near = {"kind": "hatch", "at": objective.p}
		if objective.open:
			prompt = key + " Climb through to the impound dock and steal your ship back"
		elif objective.planted:
			prompt = "Charge set: %d s. Stand back" % ceili(float(objective.fuse))
		elif lw.st().prison.get("kit", false):
			prompt = key + " Plant the cutting charge on the sealed hatch"
		else:
			prompt = "A sealed shaft hatch. A cutting charge would open it"
		return
	if p.distance_to(exit_p) < 40.0:
		near = {"kind": "gate", "at": exit_p}
		prompt = "Release gate: opens when your sentence is served (%s)" % clock()
		return
	if p.distance_to(bunk_p) < 36.0:
		near = {"kind": "bunk", "at": bunk_p}
		prompt = key + " Sleep in your bunk (time runs %d times faster, no merits)" % int(lw.REST_SPEED)
		return
	if p.distance_to(counter_p) < 40.0:
		near = {"kind": "counter", "at": counter_p}
		var lk: String = lw.kit_lock()
		prompt = (key + " Commissary: trade %d merits for a cutting charge" % lw.KIT_MERITS) if lk == "" else "Commissary: " + lk
		return
	for o in veins:
		if p.distance_to(o.p) < DRILL_R and int(o.n) > 0:
			near = {"kind": "vein", "ref": o, "at": o.p}
			prompt = ("Drilling %s: hold still" % g.db.res(int(o.res)).name) if work.get("ref") == o else key + " Drill the %s vein (%d left)" % [str(g.db.res(int(o.res)).name).to_lower(), int(o.n)]
			return
	for m in inmates:
		if p.distance_to(m.p) < 30.0:
			near = {"kind": "inmate", "m": m, "at": m.p}
			prompt = key + " Talk to %s" % str(m.name)
			return

func interact():
	if near == null or dead:
		return
	if str(near.kind) != "hatch" or (not objective.planted and not objective.open and law().st().prison.get("kit", false)):
		acts.used(near)
	var lw = law()
	match str(near.kind):
		"bunk":
			lw.set_rest(not resting())
		"counter":
			lw.trade_kit()
		"vein":
			if work.get("ref") != near.ref:
				work = {"ref": near.ref, "acc": 0.0}
		"inmate":
			g.notify("%s: \"%s\"" % [str(near.m.name), str(near.m.say)], Color("#c8d4e0"))
		"hatch":
			if objective.open:
				escape()
			elif not objective.planted and lw.st().prison.get("kit", false):
				lw.st().prison.kit = false
				objective.planted = true
				objective.fuse = FUSE
				g.notify("Charge set: %d seconds. Stand clear" % int(FUSE), Color("#ffb347"))

## Through the hatch: the flight leg of the break starts in space.
func escape():
	if leaving:
		return
	leaving = true
	work = {}
	law().foot_escape()
	if g.get("scenes") != null:
		g.scenes.exit({"exit_label": "BREAKOUT", "exit_sub": "Steal your ship back from the impound"})

# ---------------------------------------------------------------- readouts

func clock() -> String:
	var s: float = law().sentence()
	return "%d:%02d left" % [int(s) / 60, int(s) % 60]

func objective_text() -> String:
	var pr: Dictionary = law().st().prison
	if objective.open:
		return "BREAKOUT: get through the hatch before the guards reach you"
	if alarm:
		return "ALARM: guards are hunting you. %s" % ("Reach the hatch" if objective.planted else "Get to the hatch or take the beating")
	var kit := "  ·  you have a cutting charge" if pr.get("kit", false) else ""
	return "Sentence %s  ·  merits %d (each -%ds)%s" % [clock(), int(pr.get("merits", 0)), int(law().MERIT_SECONDS), kit]

func feed_suit():
	if suit == null:
		return
	suit.set_place("Gravelock prison", "Concord custody  ·  " + ("ALARM" if alarm else "inmate, unarmed"))
	var lines: Array = [[objective_text(), Color("#ff8a4a") if alarm else Color("#a7e2d6")]]
	if not alarm and not objective.open:
		lines.append(["Drill veins for merits  ·  the commissary sells cutting charges  ·  the old workings are off limits", Color("#8a96a6")])
	suit.set_objective("CUSTODY", lines)
	suit.set_combat({"hp": player.hp, "max_hp": g.personal.max_hp(), "shield": player.shield, "max_shield": g.personal.max_shield(),
		"gun": "Impounded", "gun_col": Color("#8a96a6"), "ammo": "", "tiles": hud_tiles().filter(func(d): return str(d.icon) != "grenade" and not d.has("boost")),
		"squad": "", "squad_col": Style.CYAN})
	var at = null
	if near is Dictionary:
		at = world.position + ((near.get("at", player.p) as Vector2) - Vector2(0, 30.0)) * world.scale
	suit.set_prompt(prompt, at)

## Nothing to drop in prison: your kit was taken at the gate.
func floor_area() -> String:
	return ""

func draw_room(v):
	super.draw_room(v)
	for rk in rocks:
		if visible_at(rk[1], 50.0):
			v.put(rk[0], rk[1], float(int(rk[1].x) % 5), 1.0, Color(0, 0, 0, 1), 0.0, rk[1].y)
	for o in veins:
		if visible_at(o.p, 50.0):
			var hl := 0.25 if near is Dictionary and near.get("ref") == o else 0.0
			var sc := 0.55 + 0.45 * float(o.n) / float(o.max)
			v.put("vx_ter_ore_%d" % int(o.v), o.p, float(int(o.p.x) % 7), sc, Color(float(o.res) / 255.0, 0, hl, 1), 0.0, o.p.y)
			if int(o.n) > 0:
				v.add_light(o.p, 14.0, 60.0, Color(g.db.res(int(o.res)).color), 0.5)
	for m in inmates:
		if visible_at(m.p, 30.0):
			var who := Folk.of(m, "inmate", hash(str(m.name)))
			var hot: bool = near is Dictionary and near.get("m") == m
			var arms := "" if m.moving else Folk.doing(who, "talk" if hot else ("guard" if int(m.room) % 2 == 0 else "watch"), t)
			var look := Folk.toward(m.p, float(m.face), player.p) if m.p.distance_to(player.p) < 60.0 else Folk.glance(who, t)
			if arms.begins_with("drink"):
				arms = "fold"                 # nobody hands out mugs in here
			Folk.draw(v, who, m.p, float(m.face), 0.0, m.p.y + 0.1, float(m.walk), bool(m.moving), arms, "", look, 0.25 if hot else 0.0)
	# guard post searchlights sweep the cell block floor
	for k in range(posts.size()):
		var pp: Vector2 = posts[k]
		if visible_at(pp, 260.0):
			var a := t * 0.45 + float(k) * 2.1
			var spot := pp + Vector2(sin(a) * T * 3.5, T * 2.2 + cos(a * 0.7) * T * 1.2)
			v.add_light(spot, 40.0, 70.0, Color(0.9, 0.97, 1.0), 0.85)
	# the hatch: amber while sealed, red with a charge on it, open and dark after
	var hc := Color(1.0, 0.25, 0.15) if objective.planted and not objective.open else (Color(0.4, 0.4, 0.5) if objective.open else Color(1.0, 0.6, 0.25))
	v.add_light(objective.p, 26.0, 90.0, hc, 0.5 + 0.5 * float(int(t * 4.0) % 2) if objective.planted and not objective.open else 0.7)
	if alarm:
		v.add_light(player.p + Vector2(0, -60), 60.0, 260.0, Color(1.0, 0.15, 0.1), 0.25 + 0.2 * sin(t * 6.0))
