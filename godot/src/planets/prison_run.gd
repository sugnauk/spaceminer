extends RefCounted
## The last leg on foot of the way out of Gravelock (stations/prison.gd,
## prison_shafts.gd): out of the vent, over the yard under the towers, into the
## crawler a guard left at the shore, and across the ice to your impounded ship
## with theirs behind you. Aboard it, careers/law.gd foot_escape() flies.
##
## A job of the surface scene like the others (field_jobs.gd, type "icebreak"),
## only nobody hands it out: law.run_outside() enters the scene with SITE and
## contract() in its options. The ground is wildsites/story.gd gravelock_ice.
##
##  * Towers: a searchlight looks for you and follows slower than you sprint.
##    In its light for AIM_T they fire a burst, then load. Anything solid
##    between you and the tower hides you, and so does something low if you
##    slide in behind it and stay down (tuck.gd).
##  * Two guards on foot in the yard, armed. You aren't.
##  * Once you drive, two crawlers come after you and one cuts you off from the
##    lake. They are faster than yours but take corners wide: they ram and shoot.
##  * Knocked out anywhere here: back to a cell (law.recapture()).

const Crawler := preload("res://src/planets/crawler.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const T := 24.0
const SITE := {"key": "gravelock_ice", "apart": true, "name": "Gravelock, outside", "body": "hoarfrost", "planet": "hoarfrost", "kind": "camp", "seed": 77120, "pads": 1, "max_cls": "L",
	"law": "nofire", "biome": "temperate", "ground": "snow", "ptype": "frozen", "ore": 0, "foe": "", "faction": "Terran Concord"}
## The prison's own block, in tiles: its roof, and the vent in its front.
const BLOCK := Rect2(4, 25, 24, 5)
const VENT := Vector2(17.5, 30.0)
const LEFT_AT := Vector2(42.6, 60.6)            # the crawler
const TOWERS := [Vector2(9.5, 37), Vector2(30, 34.6)]
const GUARDS := [Vector2(12, 47), Vector2(27.6, 41)]
const CHASE := [[Vector2(32, 31.5), 0.0], [Vector2(29, 57.6), 1.0], [Vector2(70, 30), 2.4]]        # where they stand, s after you before they roll
const WALL_SLOT := 60

const SEES := 470.0
const TURN := 190.0              # wu/s the light moves over the ground
const POOL := 52.0
const AIM_T := 0.3
const BURST := 5
const LOAD_T := 1.5
const TOWER_HURT := 11.0
const TOWER_Z := 86.0
const GRACE := 1.2               # s before they notice the vent

const HUNT := 197.0              # a chasing crawler, flat out (yours does 180)
const RAM_R := 46.0
const RAM_HURT := 13.0
const GUN_R := 330.0
const GUN_HURT := 4.0

var h                            # the hub: field_jobs.gd
var s
var g
var stage := "yard"              # yard, drive, end
var t := 0.0
var eyes: Array = []             # {p, at, seen, n, cool, on}
var cars: Array = []             # {p, a, sp, wait, path, way_t, cool, n, ram, dust}
var mine
var pace_of := Vector2.ZERO      # how you are moving
var was_p := Vector2.ZERO

static func contract() -> Dictionary:
	return {"type": "icebreak", "foe": "guard", "tier": 1, "seed": 0, "illegal": false, "name": "Out of Gravelock", "site": "Gravelock, outside", "site_key": str(SITE.key), "wi": -1, "reward": 0}

func _init(hub):
	h = hub
	s = hub.s
	g = hub.g

func start():
	_block()
	for p in TOWERS:
		eyes.append({"p": p * T, "at": VENT * T + Vector2(130.0 if eyes.is_empty() else -110.0, 190), "seen": 0.0, "n": 0, "cool": 1.0, "on": false, "lost": 9.0, "k": eyes.size()})
	for c in CHASE:
		cars.append({"p": (c[0] as Vector2) * T, "a": 0.0, "sp": 0.0, "wait": float(c[1]), "path": [], "way_t": 0.0, "cool": 2.0, "n": 0, "ram": 0.0})
	mine = Crawler.new(s, LEFT_AT * T, 0.35)
	s.player.p = (VENT + Vector2(0, 2.0)) * T
	s.player.face = PI * 0.5
	was_p = s.player.p
	for i in range(GUARDS.size()):
		var e: Dictionary = h.gunman((GUARDS[i] as Vector2) * T, Folk.make("officer", 40 + i * 37), 1.6 + i)
		e.range = 230.0
		e.dmg = 6.0
	g.notify("When the lights find you, get behind something. Slide in behind a low block and you are out of sight. The crawler is by the shore", Color("#a7e2d6"))

## The prison from outside: a roof, two rows of wall, the vent you came out of.
func _block():
	s.vox.set_tint(WALL_SLOT, Color("#4c5157"))
	s.vox.set_tint(g.personal.SLOT_SUIT, Color("#e8661e"))   # your jumpsuit
	var o: Vector2 = BLOCK.position * T
	for x in range(int(BLOCK.size.x)):
		for y in range(int(BLOCK.size.y)):
			_part("vx_ph_hull", o + (Vector2(x, y) + Vector2(0.5, 0.0)) * T, 58.0, o.y + 90.0 + y)
		for z in [0.0, 24.0]:
			_part("vx_ph_wall_steel", o + Vector2(x + 0.5, BLOCK.size.y - 0.5) * T, z, BLOCK.end.y * T - 6.0 + z * 0.01)
	_part("vx_ph_hatch", VENT * T + Vector2(0, 8), 1.0, BLOCK.end.y * T - 2.0)
	for p in TOWERS:
		_part("vx_ph_tower", p * T, 0.0, p.y * T + 10.0)

func _part(model: String, p: Vector2, z: float, order: float):
	s.props.append([model, p, 0.0, 1.0, WALL_SLOT, Vector2.ZERO, order, z])

func vehicle():
	return mine

# ------------------------------------------------------------------- step

func step(dt: float):
	if stage == "end":
		return
	t += dt
	pace_of = pace_of.lerp((s.player.p - was_p) / maxf(dt, 0.001), minf(1.0, dt * 9.0))
	was_p = s.player.p
	if stage == "yard" and s.driving():
		stage = "drive"
		g.audio.play("alert", Vector2.ZERO)
		g.notify("They're coming after you. Get to your ship", Color("#ff8a4a"))
	for e in eyes:
		_watch(e, dt)
	if stage == "drive":
		for c in cars:
			_hunt(c, dt)

func _watch(e: Dictionary, dt: float):
	var me: Vector2 = s.player.p
	e.cool = maxf(0.0, float(e.cool) - dt)
	var sees: bool = t > GRACE and me.distance_to(e.p) < SEES and s.los(e.p + Vector2(0, 30), me) and not s.tuck.hides(e.p)
	e.lost = 0.0 if sees else float(e.lost) + dt
	# lost you: it waits where it last had you, then goes back to looking
	var to: Vector2 = me if sees else e.at if float(e.lost) < 1.4 else (e.p as Vector2) + Vector2(cos(t * 0.6 + float(e.k) * 2.4) * 190.0, 130.0 + 60.0 * sin(t * 0.9 + float(e.k)))
	e.at = (e.at as Vector2).move_toward(to, TURN * (1.5 if s.driving() else 1.0) * dt)
	e.on = sees and me.distance_to(e.at) < POOL
	e.seen = minf(AIM_T, float(e.seen) + dt) if e.on else maxf(0.0, float(e.seen) - dt * 0.7)
	if float(e.cool) > 0.0:
		return
	if int(e.n) > 0:
		e.n = int(e.n) - 1
		e.cool = 0.13 if int(e.n) > 0 else LOAD_T
		# they lead you a little: keep a straight line and you are hit
		_shot(e.p, (e.at as Vector2) + pace_of * (e.p as Vector2).distance_to(e.at) / (s.BULLET_SPEED * 0.8) * 0.9, TOWER_HURT, SEES)
	elif float(e.seen) >= AIM_T:
		e.n = BURST
		g.audio.play("clamp", Vector2.ZERO, -4.0)

## A round of theirs at a spot on the ground. It starts clear of what they stand in.
func _shot(from: Vector2, at: Vector2, hurt: float, far: float):
	var a: float = (at - from).angle() + h.rng.randf_range(-0.05, 0.05)
	s.bullets.append({"p": from + Vector2.from_angle(a) * 46.0, "v": Vector2.from_angle(a) * s.BULLET_SPEED * 0.8, "dmg": hurt, "player": false, "life": far / (s.BULLET_SPEED * 0.8), "col": Color("#ffb45a")})
	s.feel.other_shot({"p": from}, a, "rifle", Color("#ffb45a"))

func _hunt(c: Dictionary, dt: float):
	c.wait = float(c.wait) - dt
	c.ram = maxf(0.0, float(c.ram) - dt)
	if float(c.wait) > 0.0:
		return
	var me: Vector2 = s.player.p
	var d: float = me.distance_to(c.p)
	c.way_t = float(c.way_t) - dt
	if float(c.way_t) <= 0.0:
		c.way_t = 0.4
		c.path = [me] if h.nav.straight(c.p, me) else h.nav.route(c.p, me)
	while (c.path as Array).size() > 1 and (c.path[0] as Vector2).distance_to(c.p) < 40.0:
		(c.path as Array).pop_front()
	var to: Vector2 = c.path[0] if not (c.path as Array).is_empty() else me
	if (c.path as Array).size() <= 1:
		to = me
	var diff := wrapf((to - (c.p as Vector2)).angle() - float(c.a), -PI, PI)
	c.a = wrapf(float(c.a) + clampf(diff, -1.9 * dt, 1.9 * dt), -PI, PI)
	# they hold back a moment after a hit, or you would never get free
	var want := HUNT * clampf(0.3 + cos(diff), 0.2, 1.0) * (0.45 if float(c.ram) > 0.0 else 1.0)
	c.sp = move_toward(float(c.sp), want, (150.0 if want > float(c.sp) else 320.0) * dt)
	var step := Vector2.from_angle(float(c.a)) * float(c.sp) * dt
	var np: Vector2 = s._move(c.p, step, Crawler.WIDE)
	if np.distance_to(c.p) < step.length() * 0.4:
		c.sp = float(c.sp) * 0.5
		c.a = float(c.a) + dt * 2.0 * (1.0 if diff >= 0.0 else -1.0)
	c.p = np
	for o in cars:
		if not is_same(o, c) and (o.p as Vector2).distance_to(c.p) < 52.0:
			c.p = s._move(c.p, ((c.p as Vector2) - (o.p as Vector2)).normalized() * 60.0 * dt, Crawler.WIDE)
	if s.visible_at(c.p, 120.0):
		mine.throw_snow(dt, c.p, float(c.a), float(c.sp))
	if d < RAM_R and float(c.ram) <= 0.0:
		c.ram = 1.8
		var by := (me - (c.p as Vector2)).normalized() * float(c.sp)
		c.sp = float(c.sp) * 0.3
		if s.driving():
			mine.ram(by, RAM_HURT)
		else:
			s.hurt_player(RAM_HURT * 2.0, c.p, true)
	c.cool = float(c.cool) - dt
	if float(c.cool) <= 0.0 and d < GUN_R and s.los(c.p, me):
		c.n = int(c.n) + 1
		c.cool = 0.16 if int(c.n) % 3 else 2.3
		_shot(c.p, me, GUN_HURT, GUN_R * 1.3)

# --------------------------------------------------------------- the end

## The scene asks before it takes off, and before you die. True: handled here.
func leaves() -> bool:
	if stage == "end":
		return true
	stage = "end"
	s.leaving = true
	g.law.foot_escape()
	g.scenes.exit({"exit_label": "LIFT OFF", "exit_sub": "Gravelock"})
	return true

func falls() -> bool:
	if stage != "end":
		stage = "end"
		s.dead = true
		s.player.hp = 0.0
		g.law.recapture("the guards brought you down on the ice" if s.player.p.x > LEFT_AT.x * T else "the guards brought you down in the yard")
		g.scenes.switch(g.law.PRISON_MODE, {"label": "GRAVELOCK", "sub": "Back in your cell"})
	return true

func look() -> Dictionary:
	var lk: Dictionary = g.personal.look().duplicate()
	for k in ["helmet", "torso", "legs", "pack"]:
		lk[k] = ""
	return lk

func heat() -> float:
	return 1.0 if stage == "drive" else 0.6

func near() -> Dictionary:
	return {}

func use(_do: String, _ref):
	pass

func text() -> String:
	if stage == "yard":
		return "Reach the crawler at the shore"
	return "Get across the ice to your ship"

func hud() -> Array:
	return []

func over_hud():
	pass

func lift() -> float:
	return 0.0

func lean() -> Vector2:
	return Vector2.from_angle(mine.ang) * mine.v.length() * 0.55 if s.driving() else Vector2.ZERO

func pace() -> float:
	return 1.0

func strike() -> bool:
	return false

func sought() -> bool:
	return stage == "yard"

func shot(_b: Dictionary, _q: Vector2):
	pass

func blast(_p: Vector2, _r: float, _d: float):
	pass

func lost(_th: Dictionary, _from: Vector2):
	pass

func leaving() -> String:
	return ""

# ------------------------------------------------------------------ draw

func draw(v):
	for e in eyes:
		var lit: bool = e.on
		var a: float = ((e.at as Vector2) - (e.p as Vector2)).angle()
		if s.visible_at(e.at, 120.0):
			v.add_light(e.at, s.ground_lift(e.at) + 34.0, 115.0, Color(1.0, 0.82, 0.55) if lit else Color(0.9, 0.97, 1.0), 2.4)
		if s.visible_at(e.p, 160.0):
			v.put("vx_ph_eye", e.p, a, 1.0, Color(0, 0, 0.5 if lit else 0.2, 1), s.ground_lift(e.p) + TOWER_Z, (e.p as Vector2).y + 27.0)
	for c in cars:
		if s.visible_at(c.p, 80.0):
			mine.body(v, c.p, float(c.a), 0.0, float(c.sp), false)
			v.put("vx_cv_gun", (c.p as Vector2) + Vector2.from_angle(float(c.a)) * -8.0, (s.player.p - (c.p as Vector2)).angle() if stage == "drive" else float(c.a), 0.75, Color(0, 0, 0, 1), s.ground_lift(c.p) + 28.0, (c.p as Vector2).y + 7.0)
			if stage == "drive":
				var red := fposmod(s.t * 2.2, 1.0) < 0.5
				v.add_light((c.p as Vector2) + Vector2(0, 4), s.ground_lift(c.p) + 50.0, 90.0, Color(1.0, 0.2, 0.2) if red else Color(0.25, 0.45, 1.0), 1.3)

func fx():
	for e in eyes:
		if not s.visible_at(e.p, 420.0):
			continue
		var top: Vector2 = (e.p as Vector2) - Vector2(0, (s.ground_lift(e.p) + TOWER_Z + 10.0) * s.vox.view_tan)
		var at: Vector2 = (e.at as Vector2) - Vector2(0, s.ground_lift(e.at) * s.vox.view_tan)
		var side := (at - top).orthogonal().normalized()
		var col := Color(1.0, 0.86, 0.6, 0.1) if e.on else Color(0.85, 0.95, 1.0, 0.07)
		s.fx_node.draw_polygon([top - side * 4.0, top + side * 4.0, at + side * POOL * 0.9, at - side * POOL * 0.9],
			[Color(col, col.a * 2.0), Color(col, col.a * 2.0), Color(col, 0.0), Color(col, 0.0)])
