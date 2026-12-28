extends "res://src/stations/mine_site.gd"
## The last leg out of Deadweight on foot: a cart down the ore line (mine_drift.gd
## ends at it), then a trestle over the gorge to the dock where your impounded
## ship stands. Aboard it, careers/law.gd foot_escape() flies.
##
##  * Three tracks (LINES). Every SET tiles come points that take you down a
##    track, then points that take you up one: hold that way as you pass.
##  * COURSE says what lies past each set, a letter a track: F a roof fall that
##    stops you short, B a beam to duck under (roll).
##  * Guards come after you in carts. In your track they ram, beside you they
##    shoot. They steer for where you were a set ago and mostly don't look
##    (LOOKS): go round a fall late and they are in it.
##  * The tunnel repeats every LOOP tiles. `gone` is how far you really are; the
##    map jumps back a LOOP under you until the end of COURSE is near.
##  * At the dock you run for the ship with two guards shooting, from one stack
##    of pit props to the next.
## Scene mode "mine_ride".

const Parts := preload("res://src/art/ship_parts.gd")
const Gear := preload("res://src/art/landing_gear.gd")
const Refit := preload("res://src/core/refit.gd")
const ShipLayout := preload("res://src/stations/ship_layout.gd")
const LINES := [6, 10, 14]          # rows of the three tracks
const SET := 18
const LOOP := 36
const OUT := 108                    # the tunnel ends here
const BACK_AT := 74.0               # tiles along the map where it jumps back
const DOCK := 130
const COURSE := ["...", "...", "F..", "..F", ".F.", "BBB", "...", "F.F", ".F.", "...", "BF.", "BBB", "...", ".FB", "F..", "F.B", ".F.", "BBB", "F.F", "...", "..F", ".F.", "BBB", "F.F"]
const HAZARD := 14.5                # tiles into a set
const FAST := 250.0
const SLOWED := 90.0
const DUCK_T := 0.7
const FALL_HURT := 24.0
const BEAM_HURT := 16.0
const RAM_HURT := 6.0
const SHOT_HURT := 3.0
const NEW_CART := 7.0               # s until another of theirs is on the line
const THEIRS := 6
const LOOKS := 0.35

var gone := 20.0 * 24.0             # how far down the line you are
var laps := 0
var speed := 60.0
var row := 1                        # which track, and the one you are crossing from
var from_row := 1
var cross := 1.0                    # 0..1 over the points
var duck := 0.0
var broke := {}                     # and the falls you went through: set -> track
var hit := {}                       # sets whose hazard you have met
var theirs: Array = []              # {gone, row, from, cross, cool, dead, set}
var sent := 0
var next_t := 3.0
var riding := true
var ship := ["vx_ship_prospector", 1.0, 120.0]       # model, scale, length

## The rough edge of the tunnel, the same every LOOP tiles.
static func rough(x: float, k: float) -> float:
	return 0.55 * sin(x * TAU / LOOP * 3.0 + k) + 0.45 * sin(x * TAU / LOOP * 7.0 + k * 2.0)

func generate():
	dress_up()
	mw = 156
	mh = 24
	gr = Grid.new(mw, mh)
	for x in range(0, OUT):
		var pillar: bool = posmod(x, SET) >= 13 and posmod(x, SET) <= 16
		for y in range(3, 18):
			if y >= 4.0 + 0.9 * rough(x, 0.4) and y <= 16.4 + 0.9 * rough(x, 2.0) and not (pillar and y in ([8] if posmod(x, LOOP) < SET else [12])):
				gr.put(x, y, 0.0, "rock", "The ore line")
	for x in range(OUT, DOCK):
		for y in range(9, 12):
			gr.put(x, y, 0.0, "trestle", "The gorge")
	room(DOCK, 4, 20, 14, "plank", "The dock")
	for x in range(OUT, mw + MARGIN):
		for y in range(-MARGIN, mh + MARGIN):
			if gr.at(x, y) == Grid.VOID:
				hole[Vector2i(x, y)] = true
	for i in range(3):
		rails([[0, LINES[i]], [OUT - 1, LINES[i]]])
	rails([[OUT, 10], [DOCK + 3, 10]])
	finish(["The ore line", "The gorge", "The dock"], at_tile(DOCK + 11, 12))
	lay_rock()
	_gorge()
	for x0 in range(0, OUT, SET):
		for i in range(2):
			var y: float = (LINES[i] + LINES[i + 1]) * 0.5 + 0.5
			lay("vx_dw_switch_dn", at_tile(x0 + 3.0, y), 0.8, -8900.0)
			lay("vx_dw_switch_up", at_tile(x0 + 9.0, y), 0.8, -8900.0)
	for x in range(3, OUT, 9):
		prop(x, 4.6)
	for x0 in range(0, OUT, LOOP):
		for l in [[7.0, 5.0, 2], [30.0, 5.0, 1], [16.0, 16.8, 3]]:
			ore(x0 + l[0], l[1], l[2], false)
	for x in range(0, OUT, 6):
		pools.append([at_tile(x + 2, 10), 5.2, OIL, 0.75])
	_dock()
	_place_ship()
	for l in [[4.4, 9.2], [4.0, 12.0], [7.2, 10.8], [6.2, 14.0], [2.2, 10.6]]:      # to get over to her from, with the two of them shooting
		var p := at_tile(DOCK + l[0], l[1])
		if _clears(p, Vector2(15, 36), Vector2.RIGHT):
			props.append(["vx_int_low_cave_0", p, PI * 0.5, RUST_SLOT, 0.0, p.y + 4.0])
			covers.append(Rect2(p - Vector2(7.5, 18), Vector2(15, 36)))
	player.p = at_tile(gone / T, LINES[1] + 0.5)
	aim = Vector2.RIGHT
	player.face = 0.0

func _dock():
	for e in gr.edges():
		var q := Vector2i(e[0], e[1])
		if q.x < DOCK or (e[2] == Grid.W and q.y in [9, 10, 11]):
			continue
		var p := at_tile(q.x + 0.5, q.y + 0.5)
		match int(e[2]):
			Grid.N:
				rise("vx_rn_rail_n", p + Vector2(0, -T * 0.5 + 1.0), -2.0)
			Grid.S:
				rise("vx_rn_rail_s", p + Vector2(0, T * 0.5 - 1.0), 1.0)
			_:
				rise("vx_rn_rail_w", p + Vector2((1.0 if e[2] == Grid.E else -1.0) * (T * 0.5 - 1.0), 0), 0.0)
	for l in [["vx_int_crates", 8.0, 5.4], ["vx_int_crates", 11.0, 5.2], ["vx_int_crates", 7.4, 15.8], ["vx_dw_stove", 17.6, 14.6], ["vx_dw_cart_full", 6.0, 5.2], ["vx_int_crates", 2.0, 5.6], ["vx_dw_cart_full", 3.6, 15.6], ["vx_int_clut_barrels", 18.0, 5.6], ["vx_rn_hopper", 3.0, 13.4]]:
		thing(l[0], DOCK + l[1], l[2])
	for l in [[1.4, 8.4], [18.6, 16.0], [5.6, 16.6]]:
		prop(DOCK + l[0], l[1])
	for x in range(DOCK, DOCK + 20, 5):
		pools.append([at_tile(x + 2, 10), 5.6, Color(1.0, 0.8, 0.55), 1.0])
	for x in range(OUT, DOCK, 7):
		thing("vx_dw_lantern", x, 8.9)
		pools.append([at_tile(x, 10), 3.4, OIL, 0.9])
	for l in [[9.6, 7.4], [8.8, 15.0]]:
		var e := spawn_enemy(at_tile(DOCK + l[0], l[1]), 2, "")
		e.p = at_tile(DOCK + l[0], l[1])
		e.face = PI
		e.beat = [[e.p, 99.0, PI]]
		e.i = 0
		e.stay = 99.0
		e.notice = 0.0
		e.range = 220.0
		e.dmg = 6.0

## Yours, as it stands on a landing pad; a big one shows only its nose.
func _place_ship():
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	var m := "vx_ship_" + str(h.key)
	var k: float = ShipLayout.hull_k(str(h.get("cls", "S")), str(h.key))
	if g.get("landing") != null:
		g.landing.sync_hull()
		m = g.landing.pad_model()
		k = g.landing.ground_scale()
	var s = vox.sprite(m)
	if s == null:
		return
	ship = [m, k, Voxel.dims(s).x * V * k]
	var c := ship_p()
	var half := Vector2(float(ship[2]) * 0.34, minf(34.0, Voxel.dims(s).y * V * k * 0.22))
	covers.append(Rect2(c - half, half * 2.0))
	use("board", Vector2(maxf(at_tile(DOCK + 9.0, 0).x, c.x - float(ship[2]) * 0.34 - 14.0), c.y + 6.0), 0.9, "Get aboard your ship", "Climbing in", {"mark": true})

## The alarm's red stays inside: here it is their lamps and yours.
func light_mood() -> String:
	return "mine"

func ship_p() -> Vector2:
	return at_tile(DOCK + 12.0, 10.6) + Vector2(maxf(0.0, float(ship[2]) * 0.5 - 60.0), 0)

func lay_rock():
	super()
	statics = statics.filter(func(s): return not (str(s[0]) == "vx_rn_walk"))
	for x in range(OUT, DOCK, 2):
		lay("vx_dw_trestle", at_tile(x + 1, 10.5), -91.0, -9500.0 + x)
		for k in range(2):
			lay("vx_dw_leg", at_tile(x + 1, 10.5), -181.0 - 90.0 * k, -9600.0 + x)

## A long way down, and the far wall.
func _gorge():
	for x in range(OUT - 2, mw + MARGIN):         # the near half stays black: that is how deep it is
		for y in range(-34, 13):
			rock(Vector2i(x, y), -234.0, -60000.0 + y * T)
	for q: Vector2i in tiles:
		if hole.has(q + Vector2i(0, 1)) and gr.model(q.x, q.y) == "plank":
			face(q, -8.0, -20000.0 + q.y * T, 9)
	for y in range(-MARGIN, mh + MARGIN):
		face(Vector2i(OUT - 1, y), 0.0, -30000.0 + y * T, 8)

# ------------------------------------------------------------------- the ride

func way_n() -> int:
	return 0

func resting() -> bool:
	return false

func offence() -> String:
	return "alarm" if alarm else ""

func how_down() -> String:
	return "they ran you down on the ore line" if riding else "the guards brought you down on the dock"

static func at_row(from_: int, to: int, k: float) -> float:
	return lerpf(LINES[from_], LINES[to], smoothstep(0.0, 1.0, k)) + 0.5

## What lies in set n on a track: "F", "B" or ".".
static func lies(n: int, r: int) -> String:
	return COURSE[n][r] if n >= 0 and n < COURSE.size() else "."

func map_x(at_: float) -> float:
	return at_ - laps * LOOP * T

## The track the points here offer from r, going `want` (-1 up, 1 down).
static func points(r: int, at_: float, want: int) -> int:
	var x := fposmod(at_ / T, SET)
	if want > 0 and x < 2.0 or want < 0 and x >= 6.0 and x < 8.0:
		return clampi(r + want, 0, 2)
	return r

func step_player(dt: float):
	if not riding:
		super(dt)
		return
	player.since_hit = float(player.since_hit) + dt
	var mv: Vector2 = g.controls.move_vector() if bot == null else bot.move_dir
	var ending: bool = gone > (COURSE.size() * SET - 14.0) * T
	speed = move_toward(speed, FAST, (130.0 if speed < FAST else 400.0) * dt)
	gone += speed * dt
	duck = maxf(0.0, duck - dt)
	cross = minf(1.0, cross + speed * dt / (6.0 * T))
	if cross >= 1.0 and gone < COURSE.size() * SET * T:
		var want := (1 if row < 1 else -1 if row > 1 else 0) if ending else (1 if mv.y > 0.35 else -1 if mv.y < -0.35 else 0)
		_switch(points(row, gone, want))
	if map_x(gone) > BACK_AT * T and (laps + 1) * LOOP + OUT <= COURSE.size() * SET:
		laps += 1
		var by := Vector2(LOOP * T, 0)
		cam -= by
		for l in [sparks, bullets]:
			for q in l:
				q.p -= by
	player.p = Vector2(map_x(gone), at_row(from_row, row, cross) * T)
	player.moving = false
	player.stance = false
	player.face = 0.0
	aim = Vector2.RIGHT
	_meet()
	if player.p.x >= (DOCK + 2.4) * T:
		_arrive()

func _switch(to: int):
	if to == row:
		return
	from_row = row
	row = to
	cross = 0.0
	g.audio.play("keep_lever", Vector2.ZERO, -8.0, 1.2)

## The hazard of the set you are in, as you come to it.
func _meet():
	var n := int(gone / T / SET)
	if hit.has(n) or fposmod(gone / T, SET) < HAZARD - 1.3:
		return
	hit[n] = lies(n, row)
	if hit[n] == "F":
		broke[n] = row
	match str(hit[n]):
		"F":
			speed = SLOWED
			g.audio.play("krak_crack", Vector2.ZERO)
			shake = 0.9
			for k in range(12):
				sparks.append({"p": player.p + Vector2(20 + k * 2, sin(k * 2.0) * 16.0), "t": 0.5, "col": Color(0.8, 0.65, 0.5)})
			hurt_player(FALL_HURT, player.p + Vector2(30, 0), true)
		"B":
			if duck > 0.0:
				g.audio.play("foot_whizz", Vector2.ZERO, -4.0)
			else:
				g.audio.play("slam", Vector2.ZERO)
				shake = 0.6
				speed *= 0.6
				hurt_player(BEAM_HURT, player.p + Vector2(30, 0), true)

func roll():
	if not riding:
		super()
	elif duck <= 0.0:
		duck = DUCK_T
		g.audio.play("foot_roll", Vector2.ZERO, -8.0)

func _arrive():
	riding = false
	theirs.clear()
	speed = 0.0
	shake = 0.8
	g.audio.play("slam", Vector2.ZERO)
	player.p = clear_spot(at_tile(DOCK + 5.0, 11.4))
	g.notify("Your ship. Run", Color("#7fd3ff"))
	raise_alarm()

# ------------------------------------------------------------- the carts behind

func _step_theirs(dt: float):
	if gone > (COURSE.size() * SET - 6.0) * T:
		theirs.clear()                       # they stop short of the gorge
		return
	next_t -= dt
	if next_t <= 0.0 and sent < THEIRS and theirs.filter(func(c): return not c.dead).size() < 2:
		next_t = NEW_CART
		sent += 1
		theirs.append({"gone": gone - 460.0, "row": rng.randi() % 3, "from": 1, "cross": 1.0, "cool": 1.4, "dead": false, "t": 0.0, "set": -1, "goal": row})
		if sent == 1:
			g.notify("Carts behind you", Color("#ff8a4a"))
	for c in theirs:
		c.t = float(c.t) + dt
		if c.dead:
			continue
		var back: float = gone - float(c.gone)
		var beside: bool = int(c.row) != row
		var keep := 64.0 if not beside else 30.0
		c.gone = float(c.gone) + (speed + clampf((back - keep) * 0.6, -70.0, 80.0)) * dt
		c.cross = minf(1.0, float(c.cross) + FAST * dt / (6.0 * T))
		if float(c.cross) >= 1.0:
			var to := points(int(c.row), float(c.gone), signi(int(c.goal) - int(c.row)))
			if to != int(c.row):
				c.from = c.row
				c.row = to
				c.cross = 0.0
		var n := int(float(c.gone) / T / SET)
		if int(c.set) != n and fposmod(float(c.gone) / T, SET) >= HAZARD - 1.3:
			c.set = n
			c.goal = row
			if lies(n + 1, row) == "F" and rng.randf() < LOOKS:
				c.goal = 1 if row != 1 else 0
			if lies(n, int(c.row)) == "F" and int(broke.get(n, -1)) != int(c.row):
				c.dead = true
				c.t = 0.0
				g.audio.play("krak_crack", Vector2.ZERO, -2.0)
				g.notify("They hit the fall", Color("#8fe07a"))
				continue
		c.cool = float(c.cool) - dt
		if float(c.cool) <= 0.0 and back < 230.0:
			var from := Vector2(map_x(float(c.gone)), at_row(int(c.from), int(c.row), float(c.cross)) * T)
			if not beside and back < 74.0:
				c.cool = 3.0
				c.gone = float(c.gone) - 60.0
				shake = maxf(shake, 0.5)
				g.audio.play("slam", Vector2.ZERO, -4.0)
				hurt_player(RAM_HURT, player.p - Vector2(20, 0), true)
			elif beside:
				c.cool = rng.randf_range(1.2, 2.0)
				feel.other_shot({"p": from}, (player.p - from).angle(), "rifle", Color("#ffb45a"))
				if duck <= 0.0 and rng.randf() < 0.45:
					hurt_player(SHOT_HURT, from, true)
	theirs = theirs.filter(func(c): return not c.dead or float(c.t) < 3.0)

func step_site(dt: float):
	if riding and not dead:
		_step_theirs(dt)
		if int(t / 0.32) != int((t - dt) / 0.32):
			g.audio.play("clamp", Vector2.ZERO, -17.0, 0.55)

func can_use(_u: Dictionary) -> bool:
	return not riding and not leaving

func reach_of(_u: Dictionary) -> float:
	return 46.0

func used(_u: Dictionary):
	if leaving:
		return
	leaving = true
	law().foot_escape()
	g.scenes.exit({"exit_label": "LIFT OFF", "exit_sub": "Deadweight"})

func update_near():
	super()
	if riding:
		near = null
		prompt = ""

func objective_text() -> String:
	if not riding:
		return "Get aboard your ship"
	return "Ride the ore line down to the dock: %d m" % ceili(maxf(0.0, (COURSE.size() * SET + DOCK - OUT) - gone / T))

func hint() -> String:
	if not riding:
		return ""
	return "Up and down change track at the points. Slide to duck under a beam"

func mood_line() -> String:
	return "on the run"

func shows_sight() -> bool:
	return false

func frame_on(focus: Vector2) -> Vector2:
	return super(focus + Vector2(96, 0) if riding else focus)

# --------------------------------------------------------------------- drawing

func player_bob(pose: String) -> float:
	if riding:
		return 9.0 - (11.0 * minf(1.0, duck * 6.0) if duck > 0.0 else 0.0) + 0.5 * sin(t * 31.0)
	return super(pose)

## A cart, its lamp on the track ahead.
func _tub(v, p: Vector2, ang := 0.0):
	var red := tint(RUST_SLOT)
	v.put("vx_dw_tub", p + Vector2(0, 3), ang, 1.0, red, 1.0, p.y - 2.0)
	v.put("vx_dw_tub_front", p + Vector2(0, 3), ang, 1.0, red, 1.0, p.y + 7.0)
	v.add_light(p + Vector2(74, 0), 14.0, 130.0, Color(1.0, 0.92, 0.75), 1.1)

func draw_site(v):
	draw_people(v)
	var wall := tint(RUST_SLOT)
	var z0 := Color(0, 0, 0, 1)
	if riding:
		_tub(v, player.p, 0.2 * sin(cross * PI) * signf(row - from_row))
	else:
		_tub(v, at_tile(DOCK + 2.4, 10.5))
	for c in theirs:
		var p := Vector2(map_x(float(c.gone)), at_row(int(c.from), int(c.row), float(c.cross)) * T)
		if not visible_at(p, 80.0):
			continue
		if c.dead:
			v.put("vx_dw_tub", p + Vector2(6, 3), 0.5, 1.0, wall, 3.0, p.y)
			v.put("vx_foe_rust_b_dead" if vox.has_sprite("vx_foe_rust_b_dead") else "vx_dw_cart", p + Vector2(-20, 12), 0.6, 1.0, z0, 0.0, p.y + 8.0)
		else:
			_tub(v, p)
			v.put("vx_foe_rust_b_rifle", p, (player.p - p).angle() if int(c.row) != row else 0.1, 1.0, z0, 9.0, p.y + 1.0)
	var n0 := int(gone / T / SET)
	for n in range(n0 - 2, n0 + 4):
		for r in range(3):
			var what := lies(n, r)
			var p := Vector2(map_x((n * SET + HAZARD) * T), (LINES[r] + 0.5) * T)
			if what == "." or not visible_at(p, 90.0):
				continue
			if what == "B":
				v.put("vx_dw_low", p, 0.0, 1.0, wall, 0.0, p.y + 30.0)
				v.add_light(p + Vector2(-10, 0), 40.0, 70.0, Color(1.0, 0.5, 0.25), 0.8)
			elif int(broke.get(n, -1)) == r:
				for k in range(4):
					v.put("vx_ter_ore_0", p + Vector2(-20.0 + 15.0 * k, sin(k * 2.2) * 15.0), float(k), 0.8, wall, 0.0, p.y + 9.0 * sin(k * 2.2))
			else:
				v.put("vx_dw_fall", p, 0.0, 1.0, wall, 0.0, p.y + 8.0)
	var sp := ship_p()
	if visible_at(sp, 260.0):
		var own: bool = str(ship[0]).begins_with("vx_ship_")
		var paint := Color(float(Refit.PAINT_SLOT) / 255.0, 0, 0, 1) if own and Refit.paint_color(g.S, int(g.S.hull_id)).a > 0.0 else z0
		Parts.put_hull(v, ship[0], sp, PI, float(ship[1]), paint, 4.0, sp.y + 20.0, g.vworld.fit.parts.parked() if g.get("vworld") != null else null)
		Gear.draw(v, ship[0], sp, PI, float(ship[1]), 1.0, 0.0, 1.0, sp.y + 20.0, paint)
