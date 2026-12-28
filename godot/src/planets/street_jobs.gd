extends RefCounted
## City streets (mission overhaul stage 2, Dec 2026): on-foot contracts in a
## capital city, among its crowds. Reached as scene.street, null unless the
## contract here is one of TYPES. ground.gd offers them, this is what the
## three share, and each has a file of its own:
##
##   "tail"     street_tail.gd     find the right person in the market, follow
##                                 them unseen, record who they meet
##   "chase"    street_chase.gd    a courier bolts; run them down
##   "witness"  street_witness.gd  walk someone to the train past people who
##                                 don't want them to get there
##   "rooftop", "afterhours"         street_lift.gd: only the way up; the rest
##                                 is over the city (rooftops.gd, after_hours.gd)
##
## Shared here:
##   * people the job puts in the street (person, walk): dictionaries drawn
##     as folk.gd people, who find their way with street_nav.gd;
##   * gangs in street clothes (gunman): ordinary enemies who look like
##     anyone else until they draw;
##   * the law of the street (step_guns): your guns are locked until somebody
##     else shoots, and lock again when it is over;
##   * bystanders (scare, stray): they run and take cover. Hitting one is a
##     crime, loses the bonus, and after the second the police come;
##   * how it ends (finish, fail): you are paid there and then.
##
## The scene keeps moving its own crowd (surface.gd npcs) and asks npc() first.

const Nav := preload("res://src/planets/street_nav.gd")
const Rows := preload("res://src/planets/street_rows.gd")
const Folk := preload("res://src/onfoot/folk.gd")
const Gait := preload("res://src/onfoot/gait.gd")
const CityForm := preload("res://src/planets/city_form.gd")
const T := 24.0
const TYPES := {"tail": "res://src/planets/street_tail.gd", "chase": "res://src/planets/street_chase.gd", "witness": "res://src/planets/street_witness.gd",
	"rooftop": "res://src/planets/street_lift.gd", "afterhours": "res://src/planets/street_lift.gd"}
const GUNS := {"bandit": ["smg", "rifle"], "rust": ["shotgun", "rifle"], "guard": ["rifle", "smg"]}
const LOCK_T := 5.0              # s of quiet before weapons lock again
const FIGHT_R := 900.0           # a gunman further off than this isn't your fight
const SCARE_R := 430.0           # how far a shot clears the street
const FLEE := 104.0
const BYSTANDER_HP := 34.0
const POLICE_AT := 2             # bystanders hurt before the police come for you
const POLICE_T := 6.0
const GRAB := 46.0               # reach of a tackle
const LEAP_T := 0.42             # s in the air off a terrace
const GOOD := Color("#8fe07a")
const WARN := Color("#ffb347")
const BAD := Color("#ff6b4a")
const TEAL := Color("#a7e2d6")

var s                            # the scene (surface.gd)
var g
var m: Dictionary                # the contract
var nav
var rng := RandomNumberGenerator.new()
var job                          # the type's own object
var people: Array = []           # everyone the job put here
var over := false
var hot := false                 # shots fired: weapons free
var quiet := 0.0
var strays := 0                  # bystanders you hit
var police_t := -1.0
var police := false
var jump := {}                   # you, on your way down off a terrace: {a, b, t}
var by := []                     # the crowd near you this frame
var form := ""

static func wants(scene) -> bool:
	return TYPES.has(str(scene.contract.get("type", ""))) and bool(scene.map.get("whole", false))

func _init(scene):
	s = scene
	g = s.g
	m = s.contract
	begin()

## Its own way through the place, and the job itself (field_jobs.gd has others).
func begin():
	form = str(s.map.get("form", ""))
	rng.seed = int(m.seed) ^ 0x57ee7
	Rows.lower(s)
	nav = Nav.new(s.map, s.solids + s.covers, s.map.npc_zones)
	job = load(TYPES[str(m.type)]).new(self)
	job.start()
	s.sort_low()

func area(d: String) -> Rect2:
	for a in s.map.areas:
		if str(a.d) == d:
			return Rect2(Vector2(a.r.position) * T, Vector2(a.r.size) * T)
	return Rect2()

func district(p: Vector2) -> String:
	return str(CityForm.area_at(s.map, p).get("d", ""))

func me() -> Vector2:
	return s.player.p

func seen(p: Vector2, r := 430.0) -> bool:
	return p.distance_to(me()) < r and s.los(me(), p)

func say(who: String, from: String, text: String, col := TEAL, foe := false):
	g.comms.say(who, from, text, col, foe, true)

func key(id := "interact") -> String:
	return g.controls.prompt(id)

## How loud the music is (the score reads the scene's own music_heat, where
## it has one).
func music(x: float):
	if "music_heat" in s:
		s.set("music_heat", x)

# ------------------------------------------------------------------ people

func person(p: Vector2, who: Dictionary, more := {}) -> Dictionary:
	var a := {"p": p, "face": rng.randf() * TAU, "walk": 0.0, "moving": false, "folk": who, "path": [], "goal": Vector2.INF, "arms": "", "sp": 0.0}
	a.merge(more, true)
	people.append(a)
	return a

## Walk (or run) there. True once they have arrived.
func walk(a: Dictionary, to: Vector2, sp: float, dt: float, quiet_way := false) -> bool:
	if (a.goal as Vector2) == Vector2.INF or (a.goal as Vector2).distance_to(to) > 20.0:
		a.goal = to
		a.path = nav.route(a.p, to, quiet_way)
	return along(a, sp, dt)

## The same down a path already in a.path.
func along(a: Dictionary, sp: float, dt: float) -> bool:
	var pth: Array = a.path
	var left := sp * dt
	a.moving = not pth.is_empty()
	while left > 0.0 and not pth.is_empty():
		var d: Vector2 = pth[0] - a.p
		var l := d.length()
		if l <= left:
			a.p = pth.pop_front()
			a.walk = float(a.walk) + l
			left -= l
			continue
		a.p += d / l * left
		a.walk = float(a.walk) + left
		a.face = Gait.turn(float(a.face), d.angle(), dt, 10.0)
		left = 0.0
	return pth.is_empty()

func face_to(a: Dictionary, p: Vector2, dt: float):
	a.face = Gait.turn(float(a.face), (p - (a.p as Vector2)).angle(), dt, 9.0)

func drop(a: Dictionary):
	for i in range(people.size()):
		if is_same(people[i], a):
			people.remove_at(i)
			return

## Off into the crowd, their part done.
func send_off(a: Dictionary, far := 700.0):
	var r := Rect2(a.p - Vector2(far, far * 0.5), Vector2(far, far * 0.5) * 2.0)
	var to: Vector2 = nav.spot(r, rng, true, a.p, 240.0)
	a["leave"] = to if to != Vector2.INF else a.p
	a["leave_t"] = 40.0

## Someone in the gang's street clothes, armed under them. The same dice
## every time for a seed.
func gang(seed_: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(m.seed), seed_])
	return Folk.make(Folk.GANG[r.randi() % Folk.GANG.size()], r.randi() % 100000)

## They draw: from here on an ordinary enemy (derelict.gd) in those clothes.
func gunman(p: Vector2, who: Dictionary, wait := 0.5) -> Dictionary:
	var e: Dictionary = s.spawn_enemy(p, 0, "")
	var arms: Array = GUNS.get(str(m.foe), GUNS.bandit)
	var armed: Dictionary = who.duplicate()
	armed["gun"] = arms[int(e.n) % arms.size()]
	e["street"] = armed
	e["folk"] = who
	e.state = "fight"
	e.cool = wait
	e.face = (me() - p).angle()
	return e

## How many of them a job of this tier brings.
func many(base: int, per := 0.5) -> int:
	return base + int(floorf(per * (s.tier_n() - 1)))

func foes() -> int:
	var n := 0
	for e in s.enemies:
		if not e.dead and not e.get("surrendered", false) and e.p.distance_to(me()) < FIGHT_R:
			n += 1
	return n

# -------------------------------------------------------------------- step

func step(dt: float):
	if dt <= 0.0:
		return
	by = s.npcs.filter(func(n): return n.p.distance_squared_to(me()) < 640000.0)
	step_guns(dt)
	step_police(dt)
	for i in range(people.size() - 1, -1, -1):
		var a: Dictionary = people[i]
		if a.has("leave"):
			a.leave_t = float(a.leave_t) - dt
			if walk(a, a.leave, 62.0, dt) or float(a.leave_t) <= 0.0:
				if not s.visible_at(a.p, 40.0):
					people.remove_at(i)
	if not over and not s.dead and not s.leaving:
		if float(s.player.roll) > 0.0 and job.has_method("slid"):
			job.slid()               # feet first into somebody
		job.step(dt)
	music(3.0 if hot else (0.0 if over else float(job.heat())))

func step_guns(dt: float):
	var fired := false
	for b in s.bullets:
		if not b.player:
			fired = true
			break
	if not hot:
		if fired:
			hot = true
			m.hot = true
			quiet = 0.0
			s.nofire = false
			g.notify("Shots fired: your weapons are unlocked until it's over. Mind the bystanders", WARN)
			scare(me(), SCARE_R)
		return
	quiet = 0.0 if fired or foes() > 0 else quiet + dt
	if quiet >= LOCK_T:
		hot = false
		s.nofire = true
		s.player.reload = 0.0
		g.notify("It's over: weapons are locked again", TEAL)

# -------------------------------------------------------------- bystanders

func scare(p: Vector2, r: float):
	for n in s.npcs:
		if n.p.distance_to(p) < r and not n.get("down", false):
			n["flee_t"] = rng.randf_range(2.5, 5.0)
			n["from"] = p
			n.erase("veer")

## The scene's own crowd, frame by frame. True when it is handled here.
func npc(n: Dictionary, dt: float) -> bool:
	if n.get("down", false):
		return true
	if not n.has("flee_t"):
		return false
	if hot and float(n.flee_t) <= 0.0:
		return true                # head down until it is over
	if not hot and float(n.flee_t) <= -3.0:
		n.erase("flee_t")
		n.to = n.p
		return false
	n.flee_t = float(n.flee_t) - dt
	if float(n.flee_t) > 0.0:
		var away: Vector2 = (n.p - (n.from as Vector2)).normalized().rotated(float(n.get("veer", 0.0)))
		var np: Vector2 = s.move(n.p, away * FLEE * dt, 6.0)
		n.moving = np.distance_to(n.p) > FLEE * dt * 0.4
		if not n.moving and absf(float(n.get("veer", 0.0))) < 1.4:
			n["veer"] = -float(n.get("veer", 0.0)) * 1.6 if n.has("veer") else (0.6 if rng.randf() < 0.5 else -0.6)
			n.moving = true            # a wall: try along it first
		n.walk = float(n.walk) + np.distance_to(n.p)
		n.face = Gait.turn(float(n.face), away.angle(), dt, 10.0)
		n.p = np
		if not n.moving:
			n.flee_t = 0.0
	return true

## Down behind something with their hands over their head, or hurt.
func draw_npc(v, n: Dictionary) -> bool:
	if n.get("down", false):
		var who: Dictionary = n.folk
		var lies := "vx_folk_%s_down" % (str(who.job) if Folk.FALLERS.has(str(who.job)) else "dockhand")
		s.acts.lying(v, lies, n.p, float(n.face), 1.0, s.ground_lift(n.p), n.p.y - 4.0, Folk.Wardrobe.cloth(int(who.cloth)))
		return true
	if n.has("flee_t") and float(n.flee_t) <= 0.0 and str(n.model) == "folk":
		var arms := "up" if v.has_sprite("vx_folk_%s_a_up" % str(n.folk.job)) else "bound"
		Folk.draw(v, n.folk, n.p, n.face, s.ground_lift(n.p), n.p.y + 0.1, 0.0, false, arms, "kneel", 0.0, 0.0, 2.0)
		return true
	return false

## A round of yours on its way: is there a bystander in it?
func shot(b: Dictionary, q: Vector2):
	if float(b.life) <= 0.0 or not b.player:
		return
	for n in by:
		if not n.get("down", false) and Geometry2D.get_closest_point_to_segment(n.p, b.p, q).distance_to(n.p) < 8.0:
			b.life = -1.0
			s.acts.splash(n.p, (b.v as Vector2).angle(), s.GUN_H)
			stray(n, float(b.dmg))
			return
	job.shot(b, q)

func blast(p: Vector2, r: float, dmg: float):
	for n in by:
		var d: float = n.p.distance_to(p)
		if not n.get("down", false) and d < r and s.los(p, n.p):
			stray(n, dmg * (1.0 - 0.6 * d / r))

## You hit someone who was only walking past.
func stray(n: Dictionary, dmg: float):
	var first: bool = not n.has("hp")
	n["hp"] = float(n.get("hp", BYSTANDER_HP)) - dmg
	n["flee_t"] = 4.0
	n["from"] = me()
	var killed: bool = float(n.hp) <= 0.0
	if killed:
		n["down"] = true
		n.moving = false
	if not first and not killed:
		return
	strays += 1
	m["stray"] = strays
	g.law.report("murder" if killed else "assault", int(m.wi), Vector2.INF, {"witnessed": true, "by": "the crowd"})
	g.notify("You hit a bystander: that's a crime, and the bonus is gone", BAD)
	scare(n.p, SCARE_R)
	if (strays >= POLICE_AT or killed) and not police and police_t < 0.0:
		police_t = POLICE_T
		say("City police", str(s.site.name), "Shooting in the crowd! Put the gun down and stay where you are!", Color("#8fb8ff"), true)

func step_police(dt: float):
	if police:
		for e in s.enemies:
			if e.get("police", false) and e.dead and not e.has("told"):
				e["told"] = true
				g.law.report("police_kill", int(m.wi), Vector2.INF, {"witnessed": true, "by": "the police"})
		return
	if police_t < 0.0 or s.dead:
		return
	police_t -= dt
	if police_t > 0.0:
		return
	police = true
	var was: Dictionary = s.foe
	s.foe = g.ground.FOES.guard
	for k in range(many(3)):
		var p: Vector2 = nav.spot(Rect2(me() - Vector2(420, 300), Vector2(840, 600)), rng, true, me(), 230.0)
		if p == Vector2.INF:
			continue
		var e: Dictionary = s.spawn_enemy(p, 0, "")
		e["model"] = s.foe.model
		e["police"] = true
		e.state = "fight"
	s.foe = was
	g.notify("The police are here for you", BAD)
	g.audio.play("alert", Vector2.ZERO)

# --------------------------------------- what field_jobs.gd adds to a fight

## Is somebody after you though no gun is out: may you duck behind things (tuck.gd)?
func sought() -> bool:
	return job != null and job.has_method("sought") and job.sought()

## How high something the job put down is (vault.gd tall()), or -1.
func low(r: Rect2) -> float:
	return job.low(r) if job != null and job.has_method("low") else -1.0

## Something of the job's that one of them could go for.
func target(_e: Dictionary, best: Dictionary) -> Dictionary:
	return best

## A round of theirs on its way: did it hit something of the job's?
func foe_shot(_b: Dictionary, _q: Vector2) -> bool:
	return false

func hurt_thing(_th: Dictionary, _dmg: float, _from: Vector2):
	pass

## How much of a hit one of them takes, whoever it is from.
func guard(_e: Dictionary, _mine: bool) -> float:
	return 1.0

## How well they see you, as a share of what they would.
func sight() -> float:
	return 1.0

## What stands under your feet there besides the ground: a wreck's deck.
func rise(_p: Vector2) -> float:
	return 0.0

## Work here for the mech's arms: {id, p, need, k, text, arm, do} (field_jobs.gd).
func mech_work() -> Array:
	return []

## Walk one of them there the job's own way. False: as anywhere else.
func way(_e: Dictionary, _to: Vector2, _sp: float, _dt: float) -> bool:
	return false

## How far the camera leans from you, to show what you are waiting for.
func lean() -> Vector2:
	return Vector2.ZERO

## Something to drive that the job brought: a planets/mech.gd, or null.
func vehicle():
	return job.vehicle() if job != null and job.has_method("vehicle") else null

## The job's own way out, or its own end when you fall. True: it has seen to it.
func leaves() -> bool:
	return job != null and job.has_method("leaves") and job.leaves()

func falls() -> bool:
	return job != null and job.has_method("falls") and job.falls()

## What it dresses you in ({}: your own things).
func look() -> Dictionary:
	return job.look() if job != null and job.has_method("look") else {}

## You took off.
func left():
	pass

# ---------------------------------------------------------------- you

## Off the edge of a terrace: {p, q} from street_nav.gd ledges().
func leap(l: Dictionary):
	jump = {"a": me(), "b": l.q, "t": 0.0, "z": s.ground_lift(me()) - s.ground_lift(l.q)}
	g.audio.play("clamp", Vector2.ZERO, -8.0)

## Moves you while you are in the air (instead of your own feet).
func leaping(dt: float) -> bool:
	if jump.is_empty():
		return false
	jump.t = float(jump.t) + dt / LEAP_T
	var k := minf(1.0, float(jump.t))
	s.player.p = (jump.a as Vector2).lerp(jump.b, k)
	s.player.face = ((jump.b as Vector2) - (jump.a as Vector2)).angle()
	s.player.moving = false
	if k >= 1.0:
		s.player.p = s.clear_spot(jump.b)
		jump = {}
		s.shake = maxf(s.shake, 0.3)
		g.audio.play("clamp", Vector2.ZERO, -3.0)
		s.acts.smoke(me(), 8.0, 0.5)
	return true

## How far above the ground there you are drawn while you jump.
func lift() -> float:
	if jump.is_empty():
		return 0.0
	var k := minf(1.0, float(jump.t))
	# the ground under you steps down half way; you come down in an arc
	var under: float = s.ground_lift(me()) - s.ground_lift(jump.b)
	return lerpf(float(jump.z), 0.0, k * k) + 9.0 * sin(k * PI) - under

## What the job does to your pace.
func pace() -> float:
	return job.pace()

## Strike: a tackle or a quiet word first, a fist only when guns are out.
func strike() -> bool:
	return not over and job.strike()

# ----------------------------------------------------------------- the end

## Done: paid on the spot, no walk back to the ship first.
func finish(note := ""):
	if over:
		return
	over = true
	s.objective.done = true
	if not s.loot_log.is_empty():
		note += (" · " if note != "" else "") + "loot: " + ", ".join(s.loot_log.slice(0, 4))
	g.audio.play("contract", Vector2.ZERO)
	g.ground.complete(" · " + note if note != "" else "")
	_close()

func fail(why: String):
	if over:
		return
	over = true
	g.audio.play("alert", Vector2.ZERO)
	g.ground.fail(why)
	_close(true)

func _close(failed := false):
	s.contract = {}
	s.objective = {"kind": "none", "p": s.map.focus, "done": true, "taken": false, "failed": failed}
	for a in people:
		if not a.has("leave") and not a.get("tied", false) and not a.get("stay", false):
			send_off(a)

# ---------------------------------------------------------- near, use, text

func near() -> bool:
	if over:
		return false
	var n: Dictionary = job.near()
	if n.is_empty():
		return false
	s.near = {"kind": "street", "at": n.at, "do": n.do, "ref": n.get("ref")}
	s.prompt = str(n.text)
	return true

func use(nr: Dictionary):
	if not over:
		job.use(str(nr.do), nr.ref)

## Work you are holding on to (field_jobs.gd). True while there is some.
func toiling(_dt: float) -> bool:
	return false

func text() -> String:
	return job.text()

func hud() -> Array:
	var out: Array = job.hud()
	if hot:
		out.append(["Weapons unlocked: shots were fired", BAD])
	return out

# ----------------------------------------------------------------- drawing

func draw(v):
	job.draw(v)
	for a in people:
		if s.visible_at(a.p, 40.0) and not a.get("hidden", false):
			draw_person(v, a)

func draw_person(v, a: Dictionary):
	var gz: float = s.ground_lift(a.p)
	var order: float = a.p.y + 0.1
	if a.get("tied", false) or a.get("down", false):
		s.acts.person(v, a, gz, order, a.get("tied", false))
		return
	if a.get("kneel", false):
		Folk.draw(v, a.folk, a.p, float(a.face), gz, order, 0.0, false, "up" if v.has_sprite("vx_folk_%s_a_up" % str(a.folk.job)) else "bound", "kneel", 0.0, 0.0, 1.0)
		return
	var near_you: bool = me().distance_to(a.p) < 46.0
	var turn := 0.0
	if a.has("eyes"):
		turn = Folk.toward(a.p, float(a.face), a.eyes)
	elif not a.get("aloof", false):
		turn = Folk.toward(a.p, float(a.face), me()) if near_you else Folk.glance(a.folk, s.t) * (0.5 if a.moving else 1.0)
	var arms := str(a.arms)
	if arms == "" and not a.moving:
		arms = Folk.doing(a.folk, str(a.get("doing", "idle")), s.t)
	Folk.draw(v, a.folk, a.p, a.face, gz, order, float(a.walk), a.moving, arms, "", turn)
	if a.has("bot"):
		var heel: Vector2 = a.p - Vector2.from_angle(float(a.face)).rotated(0.5) * 15.0
		var bp: Vector2 = a.get("bot_p", heel)
		var np := bp.lerp(heel, 0.08) if bp.distance_to(heel) < 80.0 else heel
		a["gone"] = float(a.get("gone", 0.0)) + bp.distance_to(np) / 0.82
		a["bot_p"] = np
		var hov: float = 5.0 + sin(s.t * 2.0) if str(a.bot) == "vx_bot_glim" else 0.0
		v.put(g.machines.bot_pose(str(a.bot), "walk" if bp.distance_to(np) > 0.1 else "", float(g.time), float(a.gone)), np, (a.p - np).angle(), 0.55, Color(0, 0, 0, 1), s.ground_lift(np) + hov, np.y)
	if a.get("case", false):
		var side: Vector2 = a.p + Vector2.from_angle(float(a.face) + PI * 0.5) * 7.0
		v.put("vx_sj_case", side, float(a.face), 0.8, Color(0, 0, 0, 1), gz + 7.0 + (absf(sin(float(a.walk) * 0.12)) if a.moving else 0.0), order + 0.02)

## One of the gang, gun in hand.
func draw_foe(v, e: Dictionary):
	var gz: float = s.ground_lift(e.p) - (4.0 if float(e.get("scared", 0.0)) > 0.0 else 0.0)
	var p: Vector2 = (e.p as Vector2) + (e.get("flinch", Vector2.ZERO) as Vector2)
	Folk.draw(v, e.street, p, float(e.face), gz, e.p.y + 0.1, float(e.walk), bool(e.moving), "", "", 0.0, 0.6 * float(e.hit))

## A mark over someone's head, facing the camera.
func mark(v, model: String, p: Vector2, z := 48.0, sc := 1.0):
	v.put(model, p, 0.0, sc, Color(0, 0, 0.35, 1), s.ground_lift(p) + z + sin(s.t * 3.0) * 1.2, p.y + 6.0)

func shade():
	for a in people:
		if s.visible_at(a.p, 20.0) and not a.get("hidden", false):
			s._shadow(a.p, 11.0)

func fx():
	job.fx()

func over_hud():
	if not over:
		job.over_hud()

## Nobody is on a train just now.
func ride_free() -> bool:
	return s.ride.is_empty()

## A word over someone, in the scene's own drawing layer.
func label(p: Vector2, txt: String, col: Color, z := 58.0):
	var f: Font = g.ui.ui_bold if g.ui != null and g.ui.get("ui_bold") != null else ThemeDB.fallback_font
	var q: Vector2 = s.world.position + (p - Vector2(0, (s.ground_lift(p) + z) * s.vox.view_tan)) * s.world.scale
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	s.hud.draw_rect(Rect2(q - Vector2(w * 0.5 + 6.0, 14.0), Vector2(w + 12.0, 19.0)), Color(0.02, 0.04, 0.08, 0.75))
	s.hud.draw_string(f, q - Vector2(w * 0.5, 0.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)

## A thin arc round someone's feet: how far along something is.
func ring(p: Vector2, k: float, col: Color, r := 13.0):
	var c: Vector2 = p - Vector2(0, s.ground_lift(p) * s.vox.view_tan)
	s.fx_node.draw_arc(c, r, 0.0, TAU, 36, Color(col, 0.25), 2.0)
	s.fx_node.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(k, 0.0, 1.0), 36, Color(col, 0.95), 2.4)
