extends "res://src/stations/vharr_nest.gd"
## What the places of the Larder share, the Swarm's prison (careers/law.gd
## HOUSES.swarm). It is a nest (vharr_nest.gd: one smooth outline, doors on the
## heartbeat, sleepers) with its own three maps, and you in it without a gun.
## Scenes: larder.gd (the comb, the hall, the vats), larder_gullet.gd (the
## chase down the gullet), larder_split.gd (over open space to your ship).
##
##  * Vharr here don't shoot: they want you alive. One that is sure of you
##    (`know`) comes after you, and its hands on you are the end of that try.
##    Out of sight for CHASE_T seconds and it goes back to its round.
##  * `dbl` is what they grew from your blood (vx_vl_double). It runs a little
##    faster than you walk, strikes, and has to wait for a door like you do.
##  * Your fists only push: SHOVE_T seconds, and then not again for a while.
## Models: art/voxel/pipeline/vharr_larder.py (vx_vl_*).

const Jail := preload("res://src/stations/prison.gd")
const HONEY := Color(1.0, 0.66, 0.26)
const WAY_COL := Color("#7fd3ff")
const CHASE_T := 6.0
const CHASE := 122.0             # wu a second; you walk 112
const GRAB_R := 19.0
const SHOVE_T := 1.6
const SHOVE_CD := 6.0
const DBL_SPEED := 124.0
const DBL_REACH := 44.0
const DBL_HURT := 26.0
const DBL_WIND := 0.5            # s its claw is back before it comes round
const DBL_REST := 1.3            # and it stands there after
## Furniture you walk round, and how much of its picture stands on the floor.
const BULK := {"vx_vl_feeder": 0.5, "vx_vl_seat": 0.6, "vx_vl_musk": 0.6, "vx_vl_musk_dry": 0.6, "vx_vl_vat": 0.6, "vx_vl_skin": 0.4, "vx_vl_skin_v2": 0.4, "vx_vn_pillar": 0.6, "vx_vn_pillar_v2": 0.6,
	"vx_vn_heap": 0.5, "vx_vn_heap_v2": 0.5, "vx_vn_vat": 0.6, "vx_vn_vat_v2": 0.6, "vx_vn_vat_v3": 0.6, "vx_vn_artery": 0.6, "vx_vn_crate": 0.7, "vx_vn_bones": 0.62, "vx_vn_plate": 0.5, "vx_vn_plate_v2": 0.5}

const SELF_COL := Color(1.0, 0.86, 0.72)
var pools: Array = []            # painted lights: [p, radius in tiles, colour, strength]
var dbl := {}                    # {p, face, walk, st, ...}: see set_double()
var say_t := -9.0

# --------------------------------------------------------------- the place

func setup(game, o := {}):
	o = o.duplicate()
	o.mission = {"type": "prison", "foe": "husk", "tier": 1, "seed": 9100, "illegal": false, "name": "The Larder", "site": "The Larder", "wi": -1, "reward": 0}
	super.setup(game, o)
	crates.clear()

func law():
	return g.law

func jail() -> Dictionary:
	return law().st().prison

func tier_n() -> int:
	return 1

func spawn_allies():
	pass

func gen_cargo():
	pass

func floor_area() -> String:
	return ""

func leave():
	pass

## The map: {w, h, rooms, links}, as vharr_nest.gd has them.
func plan_map() -> Dictionary:
	return {}

func furnish():
	pass

func generate():
	read_city()
	air = Color(0.09, 0.02, 0.05)
	side = "vharr"
	var k := plan_map()
	mw = k.w
	mh = k.h
	halls = k.rooms
	links = k.links
	pool_c = Vector2(-60, -60)
	bs = {"name": "", "hall": "#5c2430", "theme": "nest", "posts": []}
	vox.set_tint(RUST_SLOT, Color(str(bs.hall)))
	vox.set_tint(g.personal.SLOT_SUIT, Color("#8a7a5c"))
	vox.material.set_shader_parameter("bile", 1.0)
	gr = Grid.new(mw, mh)
	names = halls.map(func(r): return r[0]) + [TUNNELS]
	_grow()
	settle(names)
	for nm in names:
		bs.posts.append([nm, 0])
	hatch = Vector2(-900, -900)
	way_out = [{"k": "hatch", "p": hatch, "name": "", "go": ""}]
	exit_p = hatch
	heart_p = Vector2(-2000, -2000)
	from = mid(0)
	_floor()
	_shell()
	_doors()
	uses = []                      # nothing to burn a door with
	objective = {"kind": "nest", "p": heart_p, "done": false, "taken": false}
	furnish()

func thing(nm: String, x: float, y: float, dy := 0.0, rot := 0.0):
	var p := Vector2(x, y) * T
	props.append([nm, p, rot, RUST_SLOT, 0.0, p.y + dy])
	if BULK.has(nm):
		var sp = vox.sprite(nm)
		if sp != null:
			var sz := Vector2(float(sp.w), float(sp.h) * float(BULK[nm])) * V * float(sp.get("fine", 1.0)) * 0.84
			covers.append(Rect2(p - sz * 0.5, sz))

func glow(x: float, y: float, r: float, c: Color, k: float):
	pools.append([Vector2(x, y) * T, r, c, k])

func deco(i: int, l: Array):
	for q in l:
		for p in scatter("vx_vn_" + str(q[0]), i, q[1], Vector2(30, 20)):
			if str(q[0]).begins_with("stalk"):
				lamps.append(p + Vector2(0, 8))

# --------------------------------------------------------------- the Vharr

## One of them on a round: [x, y, seconds there, facing] in tiles.
func bug(k: String, beat_: Array, asleep := false) -> Dictionary:
	var p := Vector2(beat_[0][0], beat_[0][1]) * T
	var e := spawn_enemy(p, 0, "")
	brood._become(e, k)
	e.merge({"p": p, "face": float(beat_[0][3]), "notice": 0.0, "know": 0.0, "shoved": -99.0, "i": 0, "stay": float(beat_[0][2]) * rng.randf_range(0.3, 1.0),
		"beat": beat_.map(func(b): return [Vector2(b[0], b[1]) * T, b[2], b[3]])}, true)
	if asleep:
		e.merge({"asleep": true, "stir": 0.0, "bed": p}, true)
	return e

## Everyone here goes round what stands about.
func path_to(a: Vector2, b: Vector2) -> Array:
	var ta := open_tile(a) if walk_astar != null else Vector2i(-1, -1)
	var tb := open_tile(b) if walk_astar != null else Vector2i(-1, -1)
	var pts: Array = Array(walk_astar.get_point_path(ta, tb)) if ta.x >= 0 and tb.x >= 0 else []
	return pts + [b]

## Would one that sees you now do something about it?
func offence() -> bool:
	return true

func wake(e: Dictionary, chain := true):
	if not e.get("asleep", false):
		return
	e.erase("asleep")
	e.erase("rouse")
	e.know = CHASE_T
	brood._sound("brood_hiss", e.p, -4.0)
	if chain:
		for o in sleepers():
			if (o.p as Vector2).distance_to(e.p) < 150.0 and not o.has("rouse"):
				o.rouse = rng.randf_range(0.8, 2.6)

## It is sure of you, and so is everyone who hears it.
func spot(e: Dictionary):
	e.know = CHASE_T
	brood._sound("brood_hiss", e.p, 0.0)
	g.audio.play("alert", Vector2.ZERO, -6.0)
	for o in enemies:
		if not o.get("asleep", false) and (o.p as Vector2).distance_to(e.p) < 190.0:
			o.know = CHASE_T

func hunted() -> bool:
	return enemies.any(func(e): return float(e.get("know", 0.0)) > 0.0)

func step_enemy(e: Dictionary, dt: float):
	if e.get("asleep", false):
		super(e, dt)
		return
	e.hit = maxf(0.0, float(e.hit) - dt * 4.0)
	e.moving = false
	if dead or leaving or held_still():
		return
	if float(e.get("stagger", 0.0)) > 0.0:
		e.stagger = float(e.stagger) - dt
		return
	var l: float = (e.p as Vector2).distance_to(player.p)
	if float(e.know) > 0.0:
		var see := l < 300.0 and los(e.p, player.p)
		e.know = CHASE_T if see else float(e.know) - dt
		if l < GRAB_R and see:
			seized(e)
			return
		if see:
			e.seen = player.p
		chase(e, player.p if see or not e.has("seen") else e.seen, CHASE, dt, see)
		if float(e.know) <= 0.0:
			e.notice = 0.0
			e.erase("path")
			if not hunted():
				g.notify("They have lost you, for now", Color("#a7e2d6"))
		return
	var was := float(e.notice)
	if offence() and t > GRACE and visible_to(e):
		e.notice = was + dt / NOTICE * clampf(LOOK_R * 0.5 / maxf(l, 20.0), 0.45, 4.0) * (0.6 if not bool(player.moving) else 1.0)
		if was < 0.35 and float(e.notice) >= 0.35:
			g.audio.play("tick", Vector2.ZERO, -4.0)
		if float(e.notice) >= 1.0:
			spot(e)
		if float(e.notice) > 0.35:
			e.face = turn(float(e.face), (player.p - (e.p as Vector2)).angle(), dt, 4.0)
			return
	else:
		e.notice = maxf(0.0, was - dt * 0.35)
	var b: Array = e.beat[int(e.i)]
	if (e.p as Vector2).distance_to(b[0]) > 8.0:
		walk_path(e, b[0], 40.0, dt)
		return
	e.face = turn(float(e.face), float(b[2]) + 0.4 * sin(t * 0.7 + float(e.n)), dt, 4.0)
	e.stay = float(e.stay) - dt
	if float(e.stay) <= 0.0:
		e.i = (int(e.i) + 1) % (e.beat as Array).size()
		e.stay = float(e.beat[int(e.i)][1])
		e.erase("path")

## Its hands are on you.
func seized(_e: Dictionary):
	g.audio.play("slam", Vector2.ZERO, -2.0)
	die()

## Nothing moves on while you are carried off.
func held_still() -> bool:
	return false

func hurt_enemy(e: Dictionary, _dmg: float, from_: Vector2, _blast := false, _mine := true):
	e.hit = 1.0
	if e.get("asleep", false):
		wake(e)
	elif t - float(e.shoved) > SHOVE_CD:
		e.shoved = t
		e.stagger = SHOVE_T
		e.p = move(e.p, ((e.p as Vector2) - from_).normalized() * 16.0, 6.0)
	spot(e)

func fire() -> bool:
	if t - say_t > 2.0:
		say_t = t
		g.notify("Your weapons are gone", Color("#ffb347"))
	return false

func grenade() -> bool:
	return fire()

func reload():
	pass

func in_stance() -> bool:
	return false

func gun_out() -> bool:
	return false

func raise_alarm():
	pass

func _step_alarm(_dt: float):
	pass

func how_down() -> String:
	return "they carried you back"

func die():
	if dead:
		return
	dead = true
	player.hp = 0.0
	law().recapture(how_down())
	g.audio.play("explode", Vector2.ZERO, -4.0)
	g.scenes.exit({"exit_label": "BACK IN THE COMB", "exit_sub": "The Larder"})

# ------------------------------------------------- what they grew from you

func set_double(p: Vector2, face := 0.0):
	dbl = {"p": p, "face": face, "walk": 0.0, "v": Vector2.ZERO, "moving": false, "st": "run", "t": 0.0, "n": 0}
	brood._sound("brood_call", p, 2.0)

## Down on the floor for a while.
func floor_double(secs: float):
	if dbl.is_empty():
		return
	dbl.st = "down"
	dbl.t = secs
	brood._sound("brood_hiss", dbl.p, 0.0)

func door_by(p: Vector2, r := 42.0) -> Dictionary:
	for d in doors:
		if float(d.k) > 0.45 and (d.p as Vector2).distance_to(p) < r:
			return d
	return {}

func step_double(dt: float):
	if dbl.is_empty() or dead or leaving:
		return
	dbl.moving = false
	dbl.t = float(dbl.t) - dt
	var d: Vector2 = player.p - (dbl.p as Vector2)
	match str(dbl.st):
		"down", "rest":
			if float(dbl.t) <= 0.0:
				dbl.st = "run"
		"wind":
			dbl.face = turn(float(dbl.face), d.angle(), dt, 5.0)
			if float(dbl.t) <= 0.0:
				dbl.st = "rest"
				dbl.t = DBL_REST
				feel.sound("slam", -8.0)
				if d.length() < DBL_REACH + 8.0 and absf(angle_difference(float(dbl.face), d.angle())) < 1.0:
					hurt_player(DBL_HURT, dbl.p, true)
					shake = maxf(shake, 0.4)
		"run":
			var dr := door_by(dbl.p)
			var shut_out := false
			if not dr.is_empty():
				var a := _at_door(dr, dbl.p)
				var b := _at_door(dr, player.p)
				shut_out = (a.y > 0.0) != (b.y > 0.0)
			dbl.beats = shut_out
			if shut_out:
				dbl.face = turn(float(dbl.face), ((dr.p as Vector2) - dbl.p).angle(), dt)
				if fmod(t, 0.6) < dt:
					feel.sound("slam", feel.far_db(dbl.p, -8.0))
			elif d.length() < DBL_REACH and los(dbl.p, player.p):
				dbl.st = "wind"
				dbl.t = DBL_WIND
				brood._sound("brood_hiss", dbl.p, -2.0)
			else:
				chase(dbl, player.p, DBL_SPEED, dt, los(dbl.p, player.p))

func double_pose() -> String:
	match str(dbl.st):
		"wind":
			return "_s0"
		"rest":
			return "_s1" if float(dbl.t) > DBL_REST - 0.35 else ""
		"down":
			return "_p0"
	if dbl.get("beats", false):
		return "_p0" if fmod(t, 0.6) < 0.35 else "_p1"
	return "_w%d" % (int(float(dbl.walk) / 13.0) % 4) if dbl.moving else ""

func draw_double(v):
	if dbl.is_empty() or not visible_at(dbl.p, 60.0):
		return
	var low := str(dbl.st) == "down"
	v.put("vx_vl_double" + double_pose(), (dbl.p as Vector2) + Vector2(sin(t * 38.0) * 0.8 if low else 0.0, 0), float(dbl.face), 1.0, NONE, float(dbl.get("z", 0.0)) - (7.0 if low else 0.0), dbl.p.y + 0.2)
	v.add_light((dbl.p as Vector2) + Vector2(0, 24), 40.0, 120.0, Color(1.0, 0.5, 0.42), 1.0 if not low else 0.4)

# ---------------------------------------------------------------- the frame

func step_site(dt: float):
	beat += dt
	if beat >= beat_t():
		beat = 0.0
		feel.sound("nest_beat", -9.0)
	_step_doors(dt)
	step_double(dt)

func beat_t() -> float:
	return BEAT

func _step_job(_dt: float):
	pass

## [what to do next, where] on the way out.
func step_text() -> Array:
	return []

func hint() -> String:
	return ""

func objective_text() -> String:
	return ""

func player_look() -> Dictionary:
	var lk: Dictionary = g.personal.look().duplicate()
	for k in ["helmet", "torso", "legs", "pack"]:
		lk[k] = ""
	return lk

func mood_line() -> String:
	if not dbl.is_empty():
		return "it is hunting you"
	return "they know" if hunted() else ("being watched" if enemies.any(func(e): return float(e.get("notice", 0.0)) > 0.35) else "unseen")

func feed_suit():
	if suit == null:
		return
	suit.set_place("The Larder", "%s  ·  %s" % [place_now(), mood_line()])
	var lines: Array = [[objective_text(), Color("#ff8a4a") if hunted() or not dbl.is_empty() else Color("#a7e2d6")]]
	if hint() != "":
		lines.append([hint(), Color("#8a96a6")])
	suit.set_objective("TAKEN", lines)
	suit.set_combat({"hp": player.hp, "max_hp": g.personal.max_hp(), "shield": player.shield, "max_shield": g.personal.max_shield(),
		"stam": float(player.get("stam", -1.0)), "stam_cap": g.personal.stamina_cap(), "sprint": bool(player.get("sprint", false)),
		"gun": "Taken", "gun_col": Color("#8a96a6"), "ammo": "", "tiles": hud_tiles().filter(func(d): return not str(d.icon) in ["grenade", "light"] and not d.has("boost")),
		"squad": "", "squad_col": Style.CYAN})
	var at_ = null
	if near is Dictionary:
		var p: Vector2 = near.u.p if near.has("u") else (near.m.p if near.has("m") else player.p)
		at_ = world.position + (p - Vector2(0, 30.0)) * world.scale
	suit.set_prompt(prompt, at_)

func draw_fx():
	super()
	var next := step_text()
	if not next.is_empty() and visible_at(next[1], 60.0):
		var m := up_at((next[1] as Vector2) + Vector2(0, -14), 58.0 + 2.0 * sin(t * 3.0))
		fx_node.draw_colored_polygon(PackedVector2Array([m + Vector2(-5, -7), m + Vector2(5, -7), m]), WAY_COL)

func draw_hud():
	super()
	var next := step_text()
	if not next.is_empty() and not dead:
		Jail.way_arrow(self, next[1])

func paint_light(lm):
	for l in pools:
		lm.pool(l[0], T * float(l[1]), l[2], l[3])
	for i in range(0, rim.size(), 2):
		lm.pool(rim[i][0], T * 1.6, room_col((rim[i][0] as Vector2) + (rim[i][1] as Vector2) * 14.0), 0.24)

func room_col(p: Vector2) -> Color:
	return {"The comb": HONEY, "The moulting room": VIOLET, "The sleeping hall": DUSK, "The vats": VIOLET, "The crop": BILE}.get(names[_room_no(p)], BLOOD)

func lamp_light(_i: int, p: Vector2) -> Array:
	return [room_col(p), 0.8, 4.0]

func _draw_heart(_v):
	pass

func draw_room(v):
	super(v)
	v.add_light(player.p + Vector2(0, 26), 44.0, 140.0, SELF_COL, 0.7)      # you carry no lamp here, but you have to see yourself
	draw_double(v)
