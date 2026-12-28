extends "res://src/stations/site_life.gd"
## Life in a deserted station (clear, rescue, escort) and on a company's floors
## (data core, vault, assassination, robbing the store). Both have furniture
## already, so they use it: whoever is off duty sleeps in the beds, sits on the
## sofas and plays cards at the tables that stand there. What is left over goes
## on open floor as in a cave (site_life.gd).
##
##   squatters  camped round a pot in a station without power. When the breaker
##              is thrown the sleepers wake and one of them goes to look
##   strippers  people made to tear out its panels. Talk to one: the first
##              pulls the fuse of the sentry guns, the second puts the power on
##   staff      they work at the company's desks, benches and stoves, and go from
##              one to the other. Come at one from in front and their hands go up;
##              leave them there and they run for the alarm. Talk to one: the
##              first gives you a keycard, the second loops the cameras. Once the
##              alarm goes they all make for the way out
##   the lights a company's breaker: out, the cameras are blind and the keycard
##              doors have no power, until a guard has put them on again

const SitePower := preload("res://src/stations/site_power.gd")
const Stealth := preload("res://src/stations/site_stealth.gd")

## Furniture to sit at or lie on: [what it is, seats as nook() has them, and
## a stool under each where the piece has no seat of its own].
const USE := {
	"vx_decor_table_long": ["table", [[Vector2(-33, 0), 0.0], [Vector2(33, 0), PI]], true],
	"vx_int_table": ["table", [[Vector2(-20, 0), 0.0], [Vector2(20, 0), PI]], true],
	"vx_sc_opt_table": ["table", [[Vector2(-33, 0), 0.0], [Vector2(33, 0), PI]], true],
	"vx_decor_table_round": ["table", [[Vector2(-18, 0), 0.0], [Vector2(18, 0), PI]], true],
	"vx_decor_table_bar": ["table", [[Vector2(-22, 0), 0.0], [Vector2(22, 0), PI]], true],
	"vx_decor_bed": ["bed", 9.0], "vx_int_bunk": ["bed", 9.0], "vx_sc_tid_bunk": ["bed", 9.0], "vx_sc_umb_bunk": ["bed", 9.0],
	"vx_decor_sofa": ["sofa", 5.0], "vx_at_sofa_n": ["sofa", 5.0], "vx_decor_bench": ["sofa", 4.0], "vx_int_bench": ["sofa", 4.0]}
## Where staff work, who does it, how far in front they stand, and what with.
const POSTS := {"vx_vr_desk_0": ["clerk", 23.0, "type"], "vx_vr_desk_1": ["clerk", 23.0, "type"], "vx_ph_desk": ["clerk", 28.0, "type"], "vx_ch_desk": ["blazer", 28.0, "type"], "vx_rn_console": ["engineer", 30.0, "type"], "vx_sc_atl_console": ["engineer", 20.0, "type"],
	"vx_ch_bench": ["medic", 24.0, "mix"], "vx_at_workbench": ["engineer", 20.0, "tinker"], "vx_at_kitchen": ["chef", 28.0, "stir"], "vx_int_galley": ["chef", 28.0, "stir"],
	"vx_ch_servers": ["engineer", 20.0, "slate"], "vx_rf_drawing": ["blazer", 20.0, "slate"], "vx_fs_lathe": ["dockhand", 24.0, "tinker"], "vx_fs_press": ["dockhand", 24.0, "tinker"],
	"vx_fc_desk": ["clerk", 24.0, "type"], "vx_int_desk": ["clerk", 24.0, "type"], "vx_int_terminal": ["clerk", 20.0, "type"],
	"vx_int_vending": ["", 22.0, "break"], "vx_int_planter_big": ["", 28.0, "break"], "vx_at_plant": ["", 22.0, "break"], "vx_int_plant": ["", 20.0, "break"]}      # anybody, for a while
const HERE := {
	"derelict": {"fire": ["hub", "mess", "store", "engine", "hab"], "cards": ["mess", "hub", "hab"], "cots": ["hab", "store", "mess"], "mend": ["engine", "store", "hub"],
		"talk": ["hub", "engine", "store", "office"], "kennel": ["hub", "store", "mess"]},
	"facility": {"breaker": ["engine", "server", "cargo", "security", "mess"], "talk": ["atrium", "cargo", "office", "mess"], "mend": ["engine", "server", "atrium", "cargo"],
		"cards": ["security", "mess", "hab"]}}
const HOURS := {
	"derelict": {"late": [["bed", 4], ["cots", 3], ["fire", 2], ["table", 2], ["cards", 2]], "supper": [["fire", 4], ["table", 4], ["talk", 2], ["mend", 1], ["bed", 1]], "idle": [["cards", 4], ["table", 2], ["fire", 2], ["talk", 2], ["mend", 1], ["bed", 1], ["sofa", 1]]},
	"facility": {"late": [["bed", 2], ["cards", 3], ["sofa", 3], ["table", 2]], "supper": [["table", 8], ["cards", 3], ["talk", 2], ["sofa", 2]], "idle": [["cards", 3], ["table", 4], ["talk", 2], ["mend", 1], ["sofa", 2]]}}
const HEAR := {
	"derelict": {"late": "Somebody is snoring in there: most of them are asleep", "supper": "Smoke and soup: somebody is camping in this wreck", "idle": "Voices in the dark: they have made themselves at home"},
	"facility": {"late": "The night shift: few at work, and the guards half asleep", "supper": "Lunch: the guards are at the tables", "idle": "A working day: the staff are at their desks"}}
const STAFF := {"late": 2, "supper": 4, "idle": 7}
const SHIFT := [14.0, 34.0]      # s at one post before they go to another
const CATCH_R := 120.0           # they see you coming from here
const CATCH_T := 0.7
const ALONE := 5.0               # s left with their hands up before they run for it

const UNDERFOOT := ["vx_at_rug", "vx_decor_rug", "vx_fl_c_", "vx_int_bay_edge", "vx_int_clut_", "vx_int_floor", "vx_int_hull", "vx_int_wall"]

var posts: Array = []            # {p, face, sit, job, do, who}
var lit := false                 # the station's own power is on

func places() -> Dictionary:
	return HERE[theme]

func plan_() -> Array:
	return HOURS[theme][watch]

func tell() -> String:
	return str(HEAR[theme][watch])

# ------------------------------------------------------------------- places

## No air, no way in, or the company's locked suite: nobody spends their
## evening there.
func open_room(i: int) -> bool:
	if i == s.start_room or lair(i) or i == s.goal_room and Duel.arena(s.mission) != Vector2i.ZERO:
		return false
	if not s.power.is_empty() and ((s.power.vrooms as Array).has(i) or SitePower._sealed(s.power, i)):
		return false
	return s.sec.is_empty() or not s.sec.locks.any(func(l): return int(l.room) == i)

func _rect(i: int) -> Rect2:
	return super(i) if i >= 0 else Rect2(0, 0, s.mw * T, s.mh * T)

## Out in the street or on a landing where no room has space.
func _place(k: String, kinds: Array):
	var had := nooks.size()
	super(k, kinds)
	if nooks.size() > had or theme != "derelict" or k == "kennel":
		return
	var half: Vector2 = TIGHT.get(k, HALF[k])
	var keep := _keep(-1)
	var loose_ := _movable()
	var all: Array = s.tiles.keys()
	for n in range(160):
		var p := (Vector2(all[rng.randi() % all.size()]) + Vector2(0.5, 0.5)) * T
		var i := _room_at(p)
		if i >= 0 and not open_room(i) or p.distance_to(s.exit_p) < DOOR_R or SitePower.vacuum(s, p) or _in_the_way(p, half, keep, loose_) != 0:
			continue
		if not [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)].all(func(q): return s.floor_at(p + q * (half + Vector2(34, 34)))):      # room to walk round it
			continue
		var o := _build(k, p, TIGHT.has(k))
		o.half = half
		var near_: Array = range(s.rooms.size()).filter(open_room)
		near_.sort_custom(func(a, b): return s.room_centre(a).distance_to(p) < s.room_centre(b).distance_to(p))
		o.room = near_[0] if not near_.is_empty() else s.goal_room
		return

func _room_at(p: Vector2) -> int:
	for i in range(s.rooms.size()):
		if (s.rooms[i] as Rect2i).grow(1).has_point(Vector2i(p / T)):
			return i
	return -1

## Nor on what is small enough to walk through: a toy, a pile of books.
func _keep(i: int) -> Array:
	var keep := super(i)
	var rr := _rect(i)
	for q in posts:
		keep.append(Rect2((q.p as Vector2) - Vector2(16, 16), Vector2(32, 32)))
	for pr in s.props:
		if pr.size() > 7 and rr.has_point(pr[1]) and float(pr[4]) == 0.0 and not UNDERFOOT.any(func(u): return str(pr[0]).begins_with(u)):
			var z: Vector2 = s.vox.size_of(str(pr[0])) * float(pr[6]) * 0.8
			keep.append(Rect2((pr[1] as Vector2) - z * 0.5, z))
	return keep

func _fine(p: Vector2, r := 7.0) -> bool:
	return s.floor_at(p) and not s.blocked(p, r) and not SitePower.vacuum(s, p) and p.distance_to(s.exit_p) > DOOR_R * 0.7

## Before anything else is put down: what stands here already.
func _workers():
	lit = SitePower.on(s)
	var l: Array = s.props.duplicate()
	for i in range(l.size()):        # in no order
		var j := rng.randi_range(i, l.size() - 1)
		var q = l[i]
		l[i] = l[j]
		l[j] = q
	for pr in l:
		var i := _room_at(pr[1])
		if absf(sin(float(pr[2]))) > 0.1 or i < 0 or not open_room(i):
			continue
		if USE.has(str(pr[0])):
			_use(pr, i)
		elif theme == "facility" and POSTS.has(str(pr[0])):
			_post(pr, i)
	if theme == "derelict":
		_strippers()
	else:
		_staff()

func _use(pr: Array, i: int):
	var u: Array = USE[str(pr[0])]
	var p: Vector2 = pr[1]
	var k := str(u[0])
	if nooks.filter(func(n): return str(n.k) == k).size() >= 4:
		return
	var seats: Array = []
	var size: Vector2 = s.vox.size_of(str(pr[0])) * float(pr[6] if pr.size() > 6 else 1.0)
	match k:
		"table":
			for q in u[1]:
				if _fine(p + (q[0] as Vector2)):
					seats.append([q[0], q[1], "eat" if nooks.size() % 2 == 0 or watch == "supper" else "cards"])
			if seats.size() < 2:
				return
			for q in seats:
				if not s.props.any(func(o): return "stool" in str(o[0]) and (o[1] as Vector2).distance_to(p + (q[0] as Vector2)) < 10.0):
					_put("vx_pt_stool", p + (q[0] as Vector2), 0.0, Vector2.ZERO, -0.3)
		"bed", "sofa":
			if not _fine(p + Vector2(0, size.y * 0.5 + 10.0)) and not _fine(p + Vector2(size.x * 0.5 + 10.0, 0)):
				return
			seats = [[Vector2(0, 2), -PI * 0.5, "sleep", float(u[1])]] if k == "bed" else [[Vector2(-9, 3), PI * 0.5, "sit", float(u[1])], [Vector2(9, 3), PI * 0.5, "sit", float(u[1])]]
			for l: Array in [s.covers, s.solids]:      # they have to get out of it again
				for r: Rect2 in l.duplicate():
					if r.get_center().distance_to(p) < 3.0:
						l.erase(r)
	var n := nook(k, p, seats)
	n.half = size * 0.5 + (Vector2(16, 4) if k == "table" else Vector2(4, 4))
	n.room = i
	n.over = pr[5]                   # what they lie on is under them
	if theme == "derelict" and lamps.size() < 7:      # they brought a lantern
		lamps.append(p + Vector2(0, 6))
		s.lamps.append(p + Vector2(0, 6))

# ------------------------------------------------------------------- people

func _strippers():
	# hardly a room to live in: leave those to the others
	if range(s.rooms.size()).filter(open_room).size() < 3 and _strip_big():
		return
	var want := 3
	for wide in [2, 1]:
		for i in _rooms_for(["engine", "store", "hub", "office", "hab", "mess"]):
			if want > 0 and not nooks.any(func(n): return str(n.k) == "digging" and int(n.room) == i):
				want -= _dig(i, mini(wide, want))
	if workers.is_empty():
		_strip_big()

## One of them takes something big apart, in the street or on a landing.
func _strip_big() -> bool:
	var half := Vector2(21, 17)
	var keep := _keep(-1)
	var loose_ := _movable()
	var big: Array = s.solids.filter(func(r): return (r as Rect2).size.x > 30.0)
	while not big.is_empty():
		var r: Rect2 = big.pop_at(rng.randi() % big.size())
		var face := Vector2(r.get_center().x, r.end.y)
		var i := _room_at(face)
		if i >= 0 and not open_room(i) or face.distance_to(s.exit_p) < DOOR_R or SitePower.vacuum(s, face + Vector2(0, 28)):
			continue
		if _in_the_way(face + Vector2(0, 28), half, keep, loose_) == 0:
			_dig_at(i if i >= 0 else s.goal_room, face, half, 1)
			return true
	return false

func _post(pr: Array, i: int):
	var u: Array = POSTS[str(pr[0])]
	if "servers" in str(pr[0]) and posts.filter(func(q): return int(q.room) == i and q.do == "slate").size() >= 2:
		return                       # a hall of machines needs few hands
	var at: Vector2 = (pr[1] as Vector2) + Vector2(0, float(u[1]))
	var sit := false
	for o in s.props:                # their own chair
		if "seat" in str(o[0]) and absf((o[1] as Vector2).x - at.x) < 30.0 and absf((o[1] as Vector2).y - at.y) < 22.0:
			at = (o[1] as Vector2) + Vector2(0, 1)
			sit = true
			break
	if (sit or _fine(at)) and not posts.any(func(q): return (q.p as Vector2).distance_to(at) < 30.0):
		posts.append({"p": at, "face": -PI * 0.5, "sit": sit, "job": u[0], "do": u[2], "who": null, "room": i})

func _staff():
	var want: int = STAFF[watch]
	var rooms_ := {}
	for wide in [true, false]:       # one a room to begin with
		for q in posts:
			if want > 0 and q.who == null and str(q.job) != "" and not (wide and rooms_.has(q.room)):
				rooms_[q.room] = true
				want -= 1
				var n := workers.size()
				var a := {"p": q.p, "face": q.face, "walk": 0.0, "moving": false, "arms": "", "folk": Folk.make(str(q.job), int(s.mission.get("seed", 7)) % 7919 + n * 53),
					"at": q.p, "post": q, "temper": TEMPER[(n + int(s.mission.get("seed", 7))) % TEMPER.size()], "mood": "", "t": rng.randf_range(SHIFT[0], SHIFT[1]), "saw": 0.0}
				q.who = a
				workers.append(a)

func can_cut() -> bool:              # what the first of them can do for you
	if theme == "derelict":
		return not lit and not s.power.is_empty() and s.power.turrets.any(func(e): return not e.dead)
	return not s.sec.is_empty() and not bool(s.sec.open) and not bool(s.sec.card)

func can_douse() -> bool:
	return super() and theme == "facility"

func ask(a: Dictionary):
	if theme == "facility":
		_ask_staff(a)
		return
	a.kneel = false
	a.arms = ""
	a.t = 0.0
	asked += 1
	if can_cut() and not workers.any(func(o): return str(o.mood) == "gun"):
		a.mood = "gun"
		_says("You're not with them? There are sentry guns in here that wake up with the power. I'll pull their fuse.")
	elif not lit and not s.power.is_empty() and s.power.breaker != Vector2.INF and not workers.any(func(o): return str(o.mood) == "lights"):
		a.mood = "lights"
		_says("I can put the power back on. The big doors will open. They'll notice, mind.")
	else:
		a.mood = "run"
		_says("We'll wait by the lock. Thank you. Don't let them follow us.")

func _ask_staff(a: Dictionary):
	a.kneel = true
	a.arms = ""
	a.mood = "down"
	asked += 1
	if can_cut():
		s.sec.card = true
		_says("Please! I only work here. Take my card, it opens the security doors.")
		g.notify("You have a keycard", GOOD)
	elif not s.sec.is_empty() and not bool(s.sec.looped) and not s.alarm:
		s.sec.looped = true
		_says("The cameras? I can set them to show last night, and the alarm with it. There. You were never here.")
		g.notify("Cameras looped, alarm panels offline", GOOD)
	elif not breaker.is_empty() and not bool(breaker.off):
		_says("The breaker is in %s. That's all I know, I swear." % _where())
	else:
		_says("I didn't see you. I didn't see anybody.")

func _where() -> String:
	var i := int(nooks.filter(func(n): return str(n.k) == "breaker")[0].room)
	return {"engine": "the plant room", "server": "a server hall", "cargo": "the loading dock", "security": "the security office", "mess": "the canteen", "lab": "the laboratory",
		"atrium": "the main hall"}.get(s.site_kind(i), "one of the offices")

func _help(a: Dictionary, dt: float):      # both at the station's breaker
	var to: Vector2 = s.power.breaker + Vector2(0, T * 0.8)
	if (a.p as Vector2).distance_to(to) > 18.0 and (a.p as Vector2).distance_to(s.power.breaker) > 26.0:
		s.walk_path(a, to, 74.0, dt)
		a.t = 0.0
		return
	face_to(a, to + Vector2(0, -20), dt)
	a.t = float(a.t) + dt
	a.arms = "reach%d" % (int(float(a.t) * 2.4) % 2)
	if float(a.t) < 2.4:
		return
	if str(a.mood) == "gun":
		var n := 0
		for e in s.power.turrets:
			if not e.dead:
				e.dead = true
				n += 1
		g.audio.play("break", Vector2.ZERO, -6.0)
		g.notify("%d sentry gun%s without a fuse" % [n, "" if n == 1 else "s"], GOOD)
	else:
		SitePower.restore(s)
	a.mood = "run"

# --------------------------------------------------------------- each frame

func step(dt: float):
	super(dt)
	if dt <= 0.0 or s.dead:
		return
	if theme == "derelict" and not lit and SitePower.on(s):
		_power_back()
	if theme == "facility" and s.alarm:
		for a in workers:
			if not a.has("gone") and str(a.mood) in ["", "beg", "tell", "hide"]:
				_off(a)
				a.mood = "run"

## Somebody has put the station's lights on, and it wasn't one of them.
func _power_back():
	lit = true
	for e in s.enemies:
		if doing(e) == "sleep" and str(e.state) == "patrol":
			var to := free_seats().filter(func(o): return str(o.do) != "sleep" and (o.p as Vector2).distance_to(e.p) < roam)
			if to.is_empty():
				leave(e)
			else:
				settle(e, to[rng.randi() % to.size()], false)
	if s.power.breaker != Vector2.INF:
		breaker = {"p": s.power.breaker + Vector2(0, T * 0.4), "off": true, "fixer": null, "fix": 0.0, "wait": 3.0}

func out() -> bool:
	return theme == "facility" and super()

func douse(off: bool):
	if theme == "derelict":          # the one who went to look has looked
		breaker.off = off
		return
	if breaker.is_empty() or bool(breaker.off) == off:
		return
	super(off)
	if not s.sec.is_empty():
		s.sec.cut = off
		if off:
			g.notify("No power for the cameras and the keycard doors", GOOD)

func _off(a: Dictionary):
	a.kneel = false
	a.arms = ""
	if a.has("post"):
		a.post.who = null
		a.erase("post")

func _worker(a: Dictionary, war: bool, dt: float):
	super(a, war, dt)
	if theme != "facility" or a.has("gone"):
		return
	var to: Vector2 = s.player.p - (a.p as Vector2)
	match str(a.mood):
		"":
			var front := absf(angle_difference(float(a.face), to.angle())) < 1.2 or to.length() < 26.0
			var sees_: bool = not blind and s.t > 3.0 and not s.passes() and front and to.length() < CATCH_R * (0.5 if out() else 1.0) and not s.tricks.hidden() and s.los(a.p, s.player.p)
			a.saw = maxf(0.0, float(a.saw) + (dt if sees_ else -dt * 0.5))
			if float(a.saw) > CATCH_T:
				_off(a)
				a.mood = "beg"
				a.lone = 0.0
				g.notify("One of the staff: \"%s\"" % ["Don't shoot! I only work here!", "Please! I have a family!", "Take what you want!"][workers.find(a) % 3], TEAL)
		"beg":
			a.quiet = 0.0
			a.lone = 0.0 if to.length() < 190.0 and s.los(a.p, s.player.p) else float(a.get("lone", 0.0)) + dt
			if float(a.lone) > ALONE:
				_off(a)
				a.mood = "tell" if _rings() else "run"
				if str(a.mood) == "tell":
					g.notify("One of the staff is running for the alarm: catch them", Color("#ff8a4a"))
		"tell":
			if not _rings():
				a.mood = "beg"
				return
			var best: Vector2 = s.sec.panels[0].p
			for q in s.sec.panels:
				if (q.p as Vector2).distance_to(a.p) < best.distance_to(a.p):
					best = q.p
			if go(a, best + Vector2(0, T * 0.7), 92.0, dt) or (a.p as Vector2).distance_to(best) < 28.0:
				Stealth.alarm(s, "clerk")

func _rings() -> bool:
	return not s.sec.is_empty() and not s.sec.panels.is_empty() and not bool(s.sec.looped) and not out() and not s.alarm

func _toil(a: Dictionary, dt: float):
	if theme == "derelict":
		a.t = float(a.t) + dt
		if (a.p as Vector2).distance_to(a.at) > 10.0:
			a.arms = ""
			s.walk_path(a, a.at, 44.0, dt)
			return
		face_to(a, a.rock, dt)
		a.arms = "hammer%d" % (int(float(a.t) * 2.2) % 2) if fmod(float(a.t), 11.0) < 8.0 else "reach%d" % (int(float(a.t) * 1.6) % 2)
		return
	if not a.has("post"):            # over a fright: back to work
		_next(a)
		if not a.has("post"):
			return
	var q: Dictionary = a.post
	a.sit = false
	if (a.p as Vector2).distance_to(q.p) > 7.0:
		a.arms = ""
		if (a.p as Vector2).distance_to(q.p) < 30.0:
			a.p = (a.p as Vector2).move_toward(q.p, 40.0 * dt)
			a.walk = float(a.walk) + 40.0 * dt
			a.moving = true
			face_to(a, q.p, dt)
		else:
			s.walk_path(a, q.p, 46.0, dt)
			a.stuck = float(a.get("stuck", 0.0)) + (0.0 if a.moving else dt)
			if float(a.stuck) > 3.0:
				a.stuck = 0.0
				_next(a)
		return
	a.sit = q.sit
	a.face = s.turn(float(a.face), float(q.face), dt, 6.0)
	a.arms = Folk.doing(a.folk, "watch", s.t) if q.do == "break" else "%s%d" % [q.do, int(s.t * (5.0 if q.do == "type" else 1.6) + workers.find(a)) % 2]
	a.t = float(a.t) - dt
	if float(a.t) <= 0.0:
		_next(a)

func _next(a: Dictionary):
	a.t = rng.randf_range(SHIFT[0], SHIFT[1])
	var l: Array = posts.filter(func(o): return o.who == null and str(o.job) in [str(a.folk.job), ""] and (o.p as Vector2).distance_to(a.p) < ROAM)
	if a.has("post") and str(a.post.job) == "" and l.any(func(o): return str(o.job) != ""):
		l = l.filter(func(o): return str(o.job) != "")      # break's over
	if l.is_empty() and not a.has("post"):
		l = posts.filter(func(o): return o.who == null)
	if not l.is_empty():
		if a.has("post"):
			a.post.who = null
		a.post = l[rng.randi() % l.size()]
		a.post.who = a

func near() -> bool:
	for a in workers:
		if str(a.mood) == "tell" and s.player.p.distance_to(a.p) < 40.0:
			s.near = {"kind": "life", "do": "worker", "ref": a}
			s.prompt = g.controls.prompt("interact") + " Stop them"
			return true
	return super()

func hud() -> Array:
	var l := super()
	if workers.any(func(a): return str(a.mood) == "tell"):
		l.append(["One of the staff is running for the alarm", Color("#ffb347")])
	return l

# ----------------------------------------------------------------- drawing

func lamp(lc: Array, p: Vector2) -> Array:
	if theme == "derelict" and lit and p in lamps and p != fire:
		return lc
	return super(lc, p)


func _draw_worker(v, a: Dictionary):
	if a.get("sit", false) and not a.get("kneel", false) and not a.moving:
		Folk.draw(v, a.folk, a.p, float(a.face), s.ground_lift(a.p) + 5.0, a.p.y + 1.0, 0.0, false, str(a.arms), "sit")
		return
	super(v, a)
