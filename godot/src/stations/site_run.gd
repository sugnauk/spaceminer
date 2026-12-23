extends RefCounted
## The on-foot side of linked runs (src/careers/runs.gd): how quietly a job
## in a run is going, and at the end of one, what your three jobs left for you
## in the boss's hideout (the contract's run_fx). Static helpers over the site
## scene `s` (derelict.gd, and surface.gd, which extends it), like
## site_twist.gd:
##
##   setup(s)       after the site and its guards are built, before the twist
##                  and the ambushes are laid
##   late(s)        after the twist is set up: the King's turned followers
##   step(s, dt)    every frame
##   sleeps(s, e)   step_enemy(): the boss is still asleep
##   blast(s, p, r) your grenade went off: does it crack the plate?
##   hud(s)         extra Suit HUD objective lines
##   draw(s, v)     lights over the turned
##
## run_fx: guards (share more or fewer), weak, map (no ambushes in the side
## tunnels, site_dark.gd), lights (power on, turrets asleep), charge (your
## first grenade on the boss cracks their plate), asleep, snipers, turned,
## ally / warned (the name of someone you let go).
##
## Kept on the contract between visits: run_n and run_seen (the biggest share
## of the guards who saw you), run_alarm, run_said, run_awake, run_cracked.

const Acts := preload("res://src/onfoot/acts.gd")
const SAW_T := 1.5               # s a guard has to be after you before it counts
const WAKE_R := 62.0             # walk this close and they wake
const TURN_R := 300.0            # the turned act once you are this near one
const TURNED := 3                # one husk in this many
const CRACK := 0.22              # of the boss's health
const CRACK_T := 3.0             # s they reel
const ALLY_T := 2.0
const SAY_T := 4.0
const GOOD := Color("#8fe07a")
const WARN := Color("#ffb347")
const BAD := Color("#ff8a4a")

static func fx(s) -> Dictionary:
	return s.mission.get("run_fx", {})

## This job is one of a run's, and being seen counts.
static func sneaks(s) -> bool:
	var m: Dictionary = s.mission
	return m.has("run") and s.get("street") == null and bool(s.g.runs.step_def(str(m.run), int(m.run_step)).get("sneak", false))

static func boss(s) -> Dictionary:
	for e in s.enemies:
		if e.has("named") and not e.dead:
			return e
	return {}

static func _guards(s) -> Array:
	return s.enemies.filter(func(e): return not e.boss and not e.dead and str(e.get("role", "")) != "turret")

static func setup(s):
	s.run = {}
	var m: Dictionary = s.mission
	if not m.has("run"):
		return
	s.run = {"turned": [], "ally": false}
	var f := fx(s)
	var share := float(f.get("guards", 0.0))
	var gs := _guards(s)
	# (a small place still feels it: at least one for each loud or quiet job)
	var n := maxi(roundi(gs.size() * absf(share)), roundi(absf(share) / float(s.g.runs.GUARDS)))
	if share < 0.0:
		for i in range(mini(n, maxi(0, gs.size() - 1))):
			s.enemies.erase(gs.pop_at(s.rng.randi() % gs.size()))
	else:
		for i in range(n):
			_post(s, "?")
	for i in range(int(f.get("snipers", 0))):
		_post(s, "sniper")
	if f.has("lights"):
		for e in s.power.get("turrets", []):
			e.dormant = true
	var b := boss(s)
	if not b.is_empty():
		if f.has("weak"):
			b.hp = float(b.hp) * float(s.g.runs.WEAK)
			b.max_hp = b.hp
		if f.has("asleep") and not m.get("run_awake", false):
			b.asleep = true
		if f.has("charge") and not m.get("run_cracked", false):
			b.plate = true
			if s.g.boosts.nades("frag") <= 0:
				s.g.personal.st().grenades = 1
	if sneaks(s):
		m.run_n = 0
		for e in _guards(s):
			e.post = true
			m.run_n = int(m.run_n) + 1

## One more guard, in a room that isn't yours or the boss's.
static func _post(s, role: String):
	var rooms: Array = range(s.rooms.size()).filter(func(i): return i != s.start_room and i != s.goal_room)
	if rooms.is_empty():
		rooms = range(s.rooms.size())
	var ri: int = rooms[s.rng.randi() % rooms.size()]
	var r: Rect2i = s.rooms[ri]
	s.spawn_enemy(Vector2((r.position.x + s.rng.randf_range(1.0, r.size.x - 1.0)) * s.T, (r.position.y + s.rng.randf_range(1.0, r.size.y - 1.0)) * s.T), ri, role)

static func late(s):
	if fx(s).has("turned"):
		var gs := _guards(s)
		for i in range(gs.size()):
			if i % TURNED == 0:
				gs[i].turned = true
				gs[i].brood = ""         # the plain kind (brood.gd)
				s.run.turned.append(gs[i])

static func step(s, dt: float):
	if s.run.is_empty() or s.dead or s.leaving:
		return
	var m: Dictionary = s.mission
	var f := fx(s)
	if s.t > SAY_T and not m.get("run_said", false):
		m.run_said = true
		_radio(s, m, f)
	if m.has("run_n"):
		_count(s, m, dt)
	if s.t > ALLY_T and not s.run.ally and f.has("ally"):
		s.run.ally = true
		_friend(s, str(f.ally))
	if not (s.run.turned as Array).is_empty():
		_turn(s)
	var b := boss(s)
	if b.get("asleep", false) and not s.duel.owns(b) and (str(b.state) != "patrol" or float(b.hit) > 0.0 or s.alarm or b.p.distance_to(s.player.p) < WAKE_R):
		_wake(s, b)

## The contact, in your ear as you go in.
static func _radio(s, m: Dictionary, f: Dictionary):
	var key := str(m.run)
	if not f.is_empty() or int(m.run_step) >= s.g.runs.STEPS:
		var fs: Array = s.g.runs.effects(key).filter(func(x): return x.id != "letgo")
		if f.has("warned"):
			s.g.runs.say(key, "%s got there before you, and talked. They know you're coming." % str(f.warned))
		elif not fs.is_empty():
			s.g.runs.say(key, str(fs[-1].text) + ".")
	elif m.has("run_n"):
		s.g.runs.say(key, "Try not to be seen in there. It'll matter later.")

static func _count(s, m: Dictionary, dt: float):
	var saw := 0
	for e in s.enemies:
		if not e.get("post", false):
			continue
		if not e.dead and str(e.state) == "fight":
			e.saw_t = float(e.get("saw_t", 0.0)) + dt
		if float(e.get("saw_t", 0.0)) > SAW_T:
			saw += 1
	s.run.saw = saw
	m.run_seen = maxf(float(m.get("run_seen", 0.0)), float(saw) / maxf(1.0, float(m.run_n)))
	if s.alarm:
		m.run_alarm = true

## Someone you let walk away earlier, with a gun and a good memory.
static func _friend(s, nm: String):
	var p: Vector2 = s.clear_spot(s.player.p + Vector2(-30, 26))
	var hp: float = s.g.roles.SQUAD_HP
	s.allies.append({"name": nm, "p": p, "hp": hp, "max_hp": hp, "face": -PI * 0.5, "walk": 0.0, "moving": false, "cool": 0.4,
		"to": p, "down": false, "slot": s.allies.size(), "marine": true, "join": true, "folk": s.Folk.armed("dockhand", hash(nm))})
	s.g.comms.say(nm, str(s.mission.get("site", "")), "You let me walk. I don't forget that. Come on, I know the way in.", Color("#7fd9e6"))
	s.g.notify("%s has come to fight beside you" % nm, GOOD)

## The recording plays: some of the husks remember who they were.
static func _turn(s):
	var hot: Array = s.run.turned.filter(func(e): return not e.dead and not e.get("rival", false) and (e.p.distance_to(s.player.p) < TURN_R or str(e.state) == "fight"))
	if hot.is_empty():
		return
	if not s.twist.has("rivals"):
		s.twist = {"k": "turned", "at": 0.0, "start": s.alive(), "rivals": []}
	for e in hot:
		e.rival = true
		e.state = "fight"
		e.name = "Turned husk"
		s.twist.rivals.append(e)
		s.acts.glitter(e.p, "plus", 6, 10.0)
	if not s.run.get("told", false):
		s.run.told = true
		s.g.audio.play("pulse", Vector2.ZERO)
		s.g.notify("The recording is playing. The ones with blue bars are turning on their king", GOOD)

static func _wake(s, b: Dictionary):
	b.erase("asleep")
	s.mission.run_awake = true
	b.state = "fight"
	s.g.audio.play("alert", Vector2.ZERO)
	s.g.notify("%s is awake" % str(b.name), BAD)

## step_enemy(): asleep, so nothing else about them runs.
static func sleeps(_s, e: Dictionary) -> bool:
	if not e.get("asleep", false) or str(e.state) != "patrol" or float(e.hit) > 0.0:
		return false
	e.moving = false
	return true

## step_enemy(): a turned husk with nobody left in sight keeps by you. A crew
## with a place of its own to hold keeps to that instead (crashed_ship.gd).
static func tame(s, e: Dictionary, tg: Dictionary, dt: float) -> bool:
	if not e.get("rival", false) or not e.get("turned", false) or not tg.is_empty():
		return false
	if e.has("goal") and e.has("post"):
		if e.p.distance_to(e.goal) > 26.0:
			s.chase(e, e.goal, float(e.speed) * 0.7, dt, false)
	elif e.p.distance_to(s.player.p) > 70.0:
		s.chase(e, s.player.p, float(e.speed) * 0.8, dt, false)
	return true

## On the floor, helmet and all, as they lie when they fall (acts.gd).
static func draw_asleep(_s, v, e: Dictionary, z: float, tn: Color):
	v.put("vx_act_set_%s_down" % str(e.outfit.torso), e.p, float(e.face), Acts.size_of(e), tn, z, e.p.y + 0.1)
	v.add_light(e.p, z + 30.0, 70.0, Color(0.7, 0.8, 1.0), 0.6)

## explode(): the charge goes in with your first grenade that reaches them.
static func blast(s, p: Vector2, r: float):
	if s.run.is_empty():
		return
	var b := boss(s)
	if not b.get("plate", false) or b.p.distance_to(p) > r or not s.los(p, b.p):
		return
	if s.duel.owns(b):
		if not s.duel.live():
			return
		b.erase("plate")
		s.mission.run_cracked = true
		s.g.notify("The charge cracks %s's plate" % str(b.name), GOOD)
		s.duel.crack(CRACK, CRACK_T)
		return
	b.erase("plate")
	s.mission.run_cracked = true
	b.stagger = maxf(float(b.get("stagger", 0.0)), CRACK_T)
	for i in range(14):
		s.sparks.append({"p": b.p + Vector2.from_angle(TAU * i / 14.0) * 10.0, "t": 0.6, "col": Color(1.0, 0.6, 0.2)})
	s.g.notify("The charge cracks %s's plate" % str(b.name), GOOD)
	s.hurt_enemy(b, float(b.max_hp) * CRACK, b.p + (b.p - p).normalized() * 20.0, true)

static func hud(s) -> Array:
	var out: Array = []
	if s.run.is_empty() or s.objective.get("done", false) and not s.mission.has("run_n"):
		return out
	var m: Dictionary = s.mission
	if m.has("run_n"):
		var h: int = s.g.runs.heat(m, s.g.runs.step_def(str(m.run), int(m.run_step)))
		out.append(["They raised the alarm: word will get out" if m.get("run_alarm", false) else "%d of %d have seen you%s" % [int(s.run.get("saw", 0)), int(m.run_n), ": stay out of sight" if h < 0 else (": word will get out" if h > 0 else "")],
			[GOOD, WARN, BAD][h + 1]])
	var b := boss(s)
	if b.get("asleep", false):
		out.append(["%s is asleep. %s" % [str(b.name), "Her first seconds up are yours" if s.duel.owns(b) else "Don't wake her"], GOOD])
	if b.get("plate", false):
		out.append(["Cutting charge ready: hit %s with a grenade" % str(b.name), GOOD])
	return out

static func draw(s, v):
	for e in s.run.get("turned", []):
		if e.get("rival", false) and not e.dead and s.visible_at(e.p, 30.0):
			v.add_light(e.p, 24.0 + s.ground_lift(e.p), 46.0, Color(0.4, 0.95, 1.0), 0.9)
