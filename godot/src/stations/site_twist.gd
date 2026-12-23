extends RefCounted
## Missions play item 1, the on-foot side: the contract's hidden twist
## (rolled by src/careers/twists.gd into m.mtwist) played out inside a
## contract site, and the record its bonus objective (briefing.gd) is
## judged on. Static helpers over the site scene `s` (derelict.gd, and the
## surface scene that extends it, which only keeps the bonus record), like
## site_furnish.gd, so the scene itself only carries hooks:
##
##   setup(s)       after the site is built: the twist's timing, the
##                  distress survivor's spot
##   step(s, dt)    every frame: the twist's trigger and the bonus record
##   near(s)        update_near(): the survivor's prompt
##   use(s)         interact() on the survivor
##   hud(s)         extra Suit HUD objective lines (the twist, the bonus)
##   draw(s, v)     the survivor
##
## Twists on foot:
##   reinforce  a squad cycles in through the airlock behind you, after a
##              while, once half the site is down, or once you have the prize
##   rival      a rival crew (another outfit's look and guns) boards and
##              heads for the prize, fighting the holders and you
##   flee       a bounty's boss, badly hurt, runs for an escape shuttle (in
##              a cave, a back exit down a side tunnel: site_dark.gd)
##   distress   someone else's crewman is trapped in a side room: patch them
##              up (E) for a reward
## On a planet surface job (missions play item 7, src/planets/dropships.gd)
## the squads come down in a dropship (husks burrow up out of the ground),
## a running bounty heads for a pickup dropship, and the distress call is
## a pilot who bailed out somewhere off the beaten track. The surface scene
## says so by having drop_squad(), pickup() and sos_spot().
## The scene keeps its state in s.twist; what lasts between visits is on the
## contract (tw_on, tw_end), so a twist that has happened never repeats.

const REINFORCE_T := [55.0, 85.0]   # s on site before reinforcements arrive
const RIVAL_T := [25.0, 45.0]
const DISTRESS_T := 6.0
const KILL_SHARE := 0.5             # reinforcements also come once half the site is down
const RUN_AT := 0.6                 # a bounty boss runs below this share of health
const RIVAL_FOE := {"bandit": "rust", "rust": "bandit", "husk": "bandit", "guard": "bandit", "machine": "bandit", "wrecker": "rust"}
const RIVAL_NAMES := {"bandit": "bandit crew", "rust": "outcast crew"}
const SOS_R := 34.0
const SOS_PAY := 0.2                # patching up a survivor pays this share of the contract
const T := 24.0                     # derelict.gd tile size
const GRACE := 3.0                  # derelict.gd: the airlock cycling
const SOS_NAMES := ["Hollis Venn", "Tamsin Rook", "Arlo Pike", "Nadia Strand", "Benno Kael", "Ysa Morrow"]

## The contract this scene is playing, or {} (training, prison, a calm
## surface visit, ship boarding).
static func contract(s) -> Dictionary:
	if s.g.get("ground") == null or s.ship_mode:
		return {}
	var m: Dictionary = s.g.ground.active()
	return m if not m.is_empty() and is_same(m, s.mission) else {}

static func setup(s):
	var m := contract(s)
	s.twist = {}
	if m.is_empty():
		return
	var k := str(m.get("mtwist", ""))
	if k == "" or bool(m.get("tw_on", false)):
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(m.seed) ^ 0x7157
	var tw := {"k": k, "start": s.alive(), "rivals": []}
	match k:
		"reinforce":
			tw.at = r.randf_range(REINFORCE_T[0], REINFORCE_T[1])
		"rival":
			tw.at = r.randf_range(RIVAL_T[0], RIVAL_T[1])
		"distress":
			tw.at = DISTRESS_T
			if s.has_method("sos_spot"):
				tw.sos = {"p": s.sos_spot(r), "name": SOS_NAMES[r.randi() % SOS_NAMES.size()], "saved": false}
				s.twist = tw
				return
			var pool: Array = s.side_rooms()
			if pool.is_empty():
				return
			# off the main path: the rooms furthest from the goal-ward middle
			var ri: int = pool[pool.size() - 1 - r.randi() % mini(3, pool.size())]
			tw.sos = {"p": s.clear_spot(s.room_centre(ri) + Vector2(T * 0.8, T * 0.4)), "name": SOS_NAMES[r.randi() % SOS_NAMES.size()], "saved": false}
		"flee":
			tw.at = 0.0
	s.twist = tw

static func step(s, dt: float):
	var m := contract(s)
	if m.is_empty():
		return
	# the bonus record (briefing.gd foot_state)
	if m.has("bonus") and not s.dead and not s.leaving:
		m.site_s = float(m.get("site_s", 0.0)) + dt
		m.hp_min = minf(float(m.get("hp_min", 1.0)), float(s.player.hp) / maxf(1.0, s.g.personal.max_hp()))
		if not s.vip.is_empty():
			m.vip_min = minf(float(m.get("vip_min", 1.0)), float(s.vip.hp) / maxf(1.0, float(s.vip.max_hp)))
		m.left = s.alive()
	var tw: Dictionary = s.twist
	if tw.is_empty() or bool(m.get("tw_on", false)) or s.dead:
		return
	var done: bool = s.objective.get("done", false) or s.objective.get("taken", false)
	match str(tw.k):
		"reinforce":
			var half: bool = int(tw.start) > 0 and s.alive() <= int(tw.start) * KILL_SHARE and s.t > GRACE + 10.0
			if s.t >= float(tw.at) or half or done:
				_reinforce(s, m)
		"rival":
			if s.t >= float(tw.at):
				_rival(s, m)
		"distress":
			if s.t >= float(tw.at):
				m.tw_on = true
				s.g.audio.play("alert", Vector2.ZERO, -6.0)
				if surface(s):
					s.g.notify("Distress call on your suit radio: %s bailed out nearby and is pinned down. Find them for a reward" % str(tw.sos.name), Color("#ffd27a"))
				else:
					s.g.notify("Distress call on your suit radio: %s is trapped somewhere in here. Find them for a reward" % str(tw.sos.name), Color("#ffd27a"))
		"flee":
			for e in s.enemies:
				if e.boss and not e.dead and not e.get("surrendered", false) and float(e.hp) < float(e.max_hp) * RUN_AT:
					_run(s, m, e)
					break

## Where a squad comes aboard: the airlock, a little spread out.
static func _door(s, k: int) -> Vector2:
	return s.exit_p + Vector2(-30.0 + 20.0 * (k % 4), T * (0.6 + 0.5 * float(k / 4)))

## A planet surface scene (squads come by dropship).
static func surface(s) -> bool:
	return s.has_method("drop_squad")

static func _reinforce(s, m: Dictionary):
	m.tw_on = true
	var n: int = 2 + int(s.tier_n()) / 2
	if surface(s):
		s.drop_squad(n, str(m.get("foe", "bandit")), "?", func(e):
			e.state = "fight"
			e.hunt = true)
		return
	for k in range(n):
		var e: Dictionary = s.spawn_enemy(_door(s, k), s.start_room)
		e.state = "fight"
		e.hunt = true
	s.g.audio.play("alert", Vector2.ZERO)
	s.g.notify("Enemy reinforcements are cycling through the airlock behind you", Color("#ff8a4a"))

static func _rival(s, m: Dictionary):
	m.tw_on = true
	var fk: String = RIVAL_FOE.get(str(m.get("foe", "bandit")), "bandit")
	var rf: Dictionary = s.g.ground.FOES[fk]
	var td: Dictionary = s.td()
	var n: int = 2 + (1 if int(s.tier_n()) >= 3 else 0)
	if surface(s):
		s.drop_squad(n, fk, "", func(e): _make_rival(s, e, rf, td), "A rival %s is dropping in: they want the prize too" % str(RIVAL_NAMES.get(fk, "crew")))
		return
	for k in range(n):
		var e: Dictionary = s.spawn_enemy(_door(s, k), s.start_room, "")
		_make_rival(s, e, rf, td)
	s.g.audio.play("alert", Vector2.ZERO)
	s.g.notify("A rival %s has boarded behind you: they want the prize too" % str(RIVAL_NAMES.get(fk, "crew")), Color("#ff8a4a"))

static func _make_rival(s, e: Dictionary, rf: Dictionary, td: Dictionary):
	e.rival = true
	e.model = str(rf.model)
	e.hp = float(rf.hp) * float(td.hp) * 1.2
	e.max_hp = e.hp
	e.dmg = float(rf.dmg) * float(td.dmg)
	e.speed = float(rf.speed)
	e.rate = float(rf.rate)
	e.range = float(rf.range)
	e.state = "fight"
	e.goal = s.objective.get("p", s.exit_p)
	e.name = str(rf.name).trim_suffix("s")
	s.twist.rivals.append(e)

static func _run(s, m: Dictionary, e: Dictionary):
	m.tw_on = true
	bolt(s, e)

## The boss makes a run for it: an escape shuttle in the side room furthest
## from you and them, or in a cave (site_dark.gd) the back exit at the end of
## the side tunnel furthest away.
static func bolt(s, e: Dictionary):
	e.runner = true
	e.state = "fight"
	if surface(s):
		s.pickup(e)          # a pickup dropship comes down for them (dropships.gd)
		return
	var cave: bool = s.theme() == "cave" and not s.dark.get("pockets", []).is_empty()
	var best := Vector2.INF
	var bd := -1.0
	var spots: Array = []
	if cave:
		for pk in s.dark.pockets:
			spots.append(pk.end)
	else:
		for i in s.side_rooms():
			spots.append(s.room_centre(i))
	for p in spots:
		var d: float = (p as Vector2).distance_to(e.p) + (p as Vector2).distance_to(s.player.p) * 0.5
		if d > bd:
			bd = d
			best = p
	if best == Vector2.INF:
		e.runner = false
		return
	s.pod_p = best
	s.g.audio.play("alert", Vector2.ZERO)
	if cave:
		s.g.notify("%s is running for a back way out of the rock: stop them!" % str(e.name), Color("#ff8a4a"))
	else:
		s.g.notify("%s is running for an escape shuttle: stop them!" % str(e.name), Color("#ff8a4a"))

# ----------------------------------------------------------- the survivor

static func _sos(s) -> Dictionary:
	var tw: Dictionary = s.twist
	if tw.is_empty() or not tw.has("sos") or bool(tw.sos.saved):
		return {}
	var m := contract(s)
	if m.is_empty() or not bool(m.get("tw_on", false)) or str(m.get("tw_end", "")) != "":
		return {}
	return tw.sos

static func near(s) -> bool:
	var sos := _sos(s)
	if sos.is_empty() or s.player.p.distance_to(sos.p) >= SOS_R:
		return false
	s.near = {"kind": "sos"}
	s.prompt = s.g.controls.prompt("interact") + " Patch up %s (+%s CR)" % [str(sos.name), s.g.fmt(pay(s))]
	return true

static func use(s):
	var sos := _sos(s)
	var m := contract(s)
	if sos.is_empty() or m.is_empty():
		return
	sos.saved = true
	m.tw_end = "met"
	var p := pay(s)
	s.g.earn(p)
	s.sparks.append({"p": sos.p, "t": 0.6, "col": Color(0.5, 1.0, 0.6)})
	s.g.audio.play("contract", Vector2.ZERO, -6.0)
	s.g.notify("%s is patched up and heading for your ship: +%s CR" % [str(sos.name), s.g.fmt(p)], Color("#8fe07a"))

static func pay(s) -> float:
	var c := float(s.mission.get("reward", 0.0)) * SOS_PAY
	return s.g.pay.tidy(c) if s.g.get("pay") != null else roundf(c)

static func at(s) -> Vector2:
	var sos := _sos(s)
	return sos.p if not sos.is_empty() else s.player.p

static func draw(s, v):
	var sos := _sos(s)
	if sos.is_empty() or not s.visible_at(sos.p, 30.0):
		return
	var gl: float = s.ground_lift(sos.p)
	s.acts.person(v, {"p": sos.p, "name": sos.name, "face": PI * 0.5, "down": true, "down_t": -9.0}, gl, sos.p.y + 0.1)
	v.add_light(sos.p, 14.0 + gl, 60.0, Color(1.0, 0.82, 0.4), 0.55 + 0.35 * sin(float(s.t) * 5.0))

# ----------------------------------------------------------- read-outs

## Extra Suit HUD objective lines: [[text, colour]].
static func hud(s) -> Array:
	var out: Array = []
	var m := contract(s)
	if m.is_empty():
		return out
	var tw: Dictionary = s.twist
	if bool(m.get("tw_on", false)) and not tw.is_empty():
		match str(tw.k):
			"rival":
				var n := 0
				for e in tw.rivals:
					if not e.dead:
						n += 1
				if n > 0:
					out.append(["Rival crew aboard: %d left" % n, Color("#ff8a4a")])
			"distress":
				if not _sos(s).is_empty():
					out.append(["Optional: find and patch up %s  +%s CR" % [str(tw.sos.name), s.g.fmt(pay(s))], Color("#ffd27a")])
			"flee":
				if s.pod_p != Vector2.INF and not s.SiteOffer.beaten(s) and not s.objective.get("done", false) and not s.objective.get("failed", false):
					out.append(["Stop them before they reach the %s" % ("pickup dropship" if surface(s) else "back exit" if s.theme() == "cave" else "escape shuttle"), Color("#ff8a4a")])
	# a cave boss who ran without the flee twist (site_dark.gd)
	if str(tw.get("k", "")) != "flee" and bool(s.dark.get("ran", false)) and s.pod_p != Vector2.INF and not s.objective.get("done", false) and not s.objective.get("failed", false):
		out.append(["Stop them before they reach the back exit", Color("#ff8a4a")])
	if s.g.get("brief") != null:
		var b: Dictionary = s.g.brief.foot_line(m)
		if not b.is_empty():
			var col := Color("#ffd27a") if str(b.state) == "bonus" else Color("#ff6b4a")
			out.append([("★ " if str(b.state) == "bonus" else "✗ ") + str(b.text), col])
	return out
