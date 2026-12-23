extends RefCounted
## Choices during the job, the on-foot side (mission overhaul stage 1): the
## offer a contract carries (rolled by src/careers/dilemmas.gd into m.dil)
## played out on the site. Static helpers over the site scene `s`
## (derelict.gd and the planet surface that extends it), like site_twist.gd:
##
##   setup(s)       after the site is built: who is part of the offer
##   step(s, dt)    every frame: when it opens, the clock, the held button,
##                  and what an answer set going
##   holds(s)       check_objective(): not done while they wait for you
##   near / last    update_near(): cuff them, pick someone up, set them down
##   use(s, nr)     interact() on those
##   pact(s, e, dt) step_enemy(): someone you let go walks away
##   hurt(s, e, n)  hurt_enemy(): the one who gives up, and never quite dies
##   pace, grip, laden   what carrying someone does to you
##   leaving(s)     leave(): did they all get out?
##   hud(s), draw(s, v), text(s)
##
## An offer never stops the game. It opens in a quiet moment (calm()), and
## its clock only runs in one: if the shooting starts again the card
## (src/ui/offer_card.gd) dims and waits. Hold F or T (d-pad left or right)
## to answer; letting the clock run out is "keep", the job as agreed.
## The scene keeps its state in s.offer, the answer is on the contract.

const OfferCard := preload("res://src/ui/offer_card.gd")
const FoeLook := preload("res://src/onfoot/foe_look.gd")
const T := 24.0
const TIME := 12.0               # s to answer
const HOLD := 0.65               # s the button is held
const QUIET := 1.4               # s of quiet before anyone speaks up
const HIT_T := 2.0               # a hit this recent is still a fight
const FIGHT_R := 430.0
const TALK_R := 230.0            # they talk to you face to face from here
const GIVE_UP := {"payoff": 0.3, "client": 0.45}      # share of health at which they give up
const MERCY := 1.2               # s they can't be hurt after it (the rest of a burst)
const YIELD_MIN := 4             # a site this full can end in a surrender
const YIELD_LEFT := 3
const CARRY_PACE := 0.62
const CARRY_RATE := 1.9          # a rifle one-handed: this much slower
const CARRY_SPREAD := 2.4        # and this much wilder
const REACH := 34.0
const BACK_T := 18.0             # s on site before someone you let go turns up
const FUSE := [45.0, 110.0]

static func on(s) -> bool:
	return not (s.offer as Dictionary).is_empty()

static func live(s) -> Dictionary:
	return s.SiteTwist.contract(s) if on(s) else {}

static func is_open(s) -> bool:
	return on(s) and str(s.offer.stage) == "open"

static func setup(s):
	s.offer = {}
	var m: Dictionary = s.SiteTwist.contract(s)
	if m.is_empty() or s.g.get("dilemmas") == null:
		return
	if m.has("dil_end"):
		_void(s, m)              # you left before it was finished
	var k: String = s.g.dilemmas.open_key(m)
	if k == "":
		var b: Dictionary = s.g.dilemmas.returning(m)
		if not b.is_empty():
			s.offer = {"k": "", "stage": "done", "back": b}
		return
	s.offer = {"k": k, "stage": "wait", "left": TIME, "quiet": 0.0, "calm": false, "hold": 0.0, "side": -1, "start": s.alive()}
	if k == "prisoners":
		_cells(s, m)

static func _void(s, m: Dictionary):
	for f in ["dil", "dil_end", "dil_ok"]:
		m.erase(f)
	if on(s):
		s.offer.stage = "done"

## Is this a moment to talk?
static func calm(s) -> bool:
	if s.dead or s.leaving or not s.nades.is_empty() or float(s.player.since_hit) < HIT_T or s.loot_ui != null or s.acts.busy():
		return false
	if s.g.ui != null and (s.g.ui.blocking() or s.g.ui.win.visible):
		return false
	if s.g.controls.ui_captures_any() or (s.has_method("driving") and (s.driving() or s.modal != null or s.pfly != null)):
		return false
	if s.bullets.any(func(b): return not b.get("player", false)):
		return false
	for e in s.enemies:
		if e.dead or e.get("surrendered", false) or str(e.state) != "fight":
			continue
		if str(e.get("role", "")) != "turret" and e.p.distance_to(s.player.p) < FIGHT_R and s.los(e.p, s.player.p):
			return false
	return true

# ------------------------------------------------------------------- step

static func step(s, dt: float):
	if not on(s) or dt <= 0.0 or s.dead or s.leaving:
		return
	var o: Dictionary = s.offer
	if o.has("back"):
		_back(s, o)
		return
	var m := live(s)
	if m.is_empty():
		if str(o.stage) == "open":
			_shut(s)             # the job was lost while they talked
		return
	match str(o.stage):
		"wait":
			if not _ready(s, o, m):
				o.quiet = 0.0
				return
			o.quiet = float(o.quiet) + dt if calm(s) else 0.0
			if float(o.quiet) >= QUIET:
				_open(s, o, m)
		"open":
			_clock(s, o, m, dt)
		"done":
			_after(s, o, m, dt)

## Has what they want to talk about come up?
static func _ready(s, o: Dictionary, m: Dictionary) -> bool:
	var ob: Dictionary = s.objective
	match str(o.k):
		"payoff", "client":
			var b := _beaten(s)
			return not b.is_empty() and b.p.distance_to(s.player.p) < TALK_R and s.los(b.p, s.player.p)
		"yield":
			return o.has("gave") or _give_up(s, o)
		"hurt":
			if o.has("who"):
				return true
			var h := _freed(s, m)
			if not h.is_empty():
				o.who = h
				h.lame = true
				h.stay = true
				h.following = false
				h.moving = false
			return false
		"poison":
			return bool(ob.taken)
		"split":
			if bool(ob.taken):
				_void(s, m)      # you had it open before they got here
				return false
			return s.player.p.distance_to(ob.p) < 260.0 and s.los(s.player.p, ob.p + Vector2(0, 20.0))
		"prisoners":
			return s.charges_left() == 0
		"friend":
			return str(ob.stage) == "return" and not s.vip.dead and s.vip.p.distance_to(s.player.p) < 160.0 and not _friend_room(s).is_empty()
		"ammo":
			if int(ob.wave) == int(ob.waves) - 1 and s.alive() == 0:
				ob.next = maxf(float(ob.next), 4.0)      # the last wave waits for this
				return true
			return false
		"insurer", "hush":
			return s.has_method("_box_done") and s._box_done()
		"contact":
			return s.get("street") != null and str(s.street.job.get("stage")) == "told"
		"medicine":
			return s.get("street") != null and s.street.job.begs() and s.player.p.distance_to(s.street.job.driver.p) < TALK_R
	return false

## The boss or the fixer, on their knees.
static func _beaten(s) -> Dictionary:
	for e in s.enemies:
		if e.get("beaten", false) and not e.dead:
			return e
	return {}

static func beaten(s) -> bool:
	return on(s) and not _beaten(s).is_empty()

static func _freed(s, m: Dictionary) -> Dictionary:
	if not s.crew.is_empty():
		return s.crew if s.crew.following and not s.acts.rising(s.crew) else {}
	if s.hostages.is_empty():
		return {}
	var h: Dictionary = s.hostages[absi(int(m.seed)) % s.hostages.size()]
	return h if h.following and not s.acts.rising(h) else {}

## The last few throw down their guns, once nobody else is coming.
static func _give_up(s, o: Dictionary) -> bool:
	if int(o.start) < YIELD_MIN or int(s.alarm_wave) > 0:
		return false
	var left: Array = s.enemies.filter(func(e): return not e.dead and str(e.get("role", "")) != "turret")
	if left.is_empty() or left.size() > mini(YIELD_LEFT, int(o.start) / 2) or left.any(func(e): return e.boss or e.get("rival", false)) or not left.any(func(e): return str(e.state) == "fight"):
		return false
	var men: Array = left.filter(func(e): return str(e.role) != "drone")
	if men.is_empty():
		return false
	for e in left:
		if str(e.role) == "drone":
			e.dead = true          # they switch their drones off
			s.acts.fell(e, e.p)
	left = men
	for e in left:
		_kneel(s, e)
	o.gave = left
	s.g.audio.play("contract", Vector2.ZERO, -8.0)
	return true

static func _kneel(_s, e: Dictionary):
	e.surrendered = true
	e.runner = false
	e.state = "surrender"
	e.moving = false
	e.snipe = 0.0
	e.mercy = MERCY
	e.hp = maxf(float(e.hp), 1.0)

static func _open(s, o: Dictionary, m: Dictionary):
	o.stage = "open"
	o.left = TIME
	o.calm = true
	o.need = _lock(s, str(o.k))
	s.g.audio.score.sting("offer")
	if not s.g.smoke or s.g.dilemmas.auto:
		var c = OfferCard.new(s)
		o.card = c
		s.hud.add_child(c)

## Why you can't take the offer ("" when you can).
static func _lock(s, k: String) -> String:
	if k == "hurt" and int(s.g.personal.st().medpens) <= 0:
		return "You have no medpen"
	if k == "ammo" and spare(s) < int(s.g.dilemmas.MAGS):
		return "You need %d spare magazines" % int(s.g.dilemmas.MAGS)
	return ""

static func spare(s) -> int:
	var n := 0
	for k in s.g.loadout.mag_keys():
		n += int(s.g.loadout.mags(k))
	return n

static func _clock(s, o: Dictionary, m: Dictionary, dt: float):
	# (overtaken by events: they died, you cracked the vault or freed the way)
	if str(o.k) in ["payoff", "client"] and _beaten(s).is_empty():
		_shut(s)
		return
	if str(o.k) == "split" and bool(s.objective.taken):
		answer(s, false)
		return
	if str(o.k) == "ammo":
		s.objective.next = maxf(float(s.objective.next), 6.0)
	o.calm = calm(s)
	if not bool(o.calm):
		o.hold = 0.0
		return
	o.left = float(o.left) - dt
	var side := _pressed(s, o)
	if side == 1 and str(o.need) != "":
		side = -1
	if side != int(o.side):
		o.side = side
		o.hold = 0.0
	if side >= 0:
		o.hold = float(o.hold) + dt
		if float(o.hold) >= HOLD:
			answer(s, side == 1)
			return
	elif float(o.left) <= 0.0:
		answer(s, false, true)

## Which answer is being held: 0 the job as agreed, 1 the offer, -1 neither.
static func _pressed(s, o: Dictionary) -> int:
	if s.bot != null:
		return int(s.bot.get("offer_side")) if float(o.left) < TIME - 1.0 else -1
	if s.g.smoke:
		return -1
	var c = o.get("card")
	if c != null and c.held >= 0:
		return c.held
	if s.g.controls.ui_captures_any():
		return -1
	if Input.is_action_pressed("offer_keep"):
		return 0
	return 1 if Input.is_action_pressed("offer_take") else -1

## While an offer is up its two keys are its own (they change guns on a pad).
static func swallow(s, e: InputEvent) -> bool:
	if not is_open(s):
		return false
	var c = s.g.controls
	return c.hit(e, "offer_keep") or c.hit(e, "offer_take")

static func _shut(s):
	s.offer.stage = "done"
	var c = s.offer.get("card")
	if c != null and is_instance_valid(c):
		c.close()
	s.offer.erase("card")

# ----------------------------------------------------------------- answers

static func answer(s, take: bool, silent := false):
	var o: Dictionary = s.offer
	var m := live(s)
	if m.is_empty() or m.has("dil_end"):
		return
	var g = s.g
	var k := str(o.k)
	take = take and _lock(s, k) == ""
	g.dilemmas.answered(m, take)
	_shut(s)
	g.audio.play("contract" if take else "tick", Vector2.ZERO, -6.0)
	if not silent:
		var who: Dictionary = g.dilemmas.speaker(k, m)
		g.comms.say(str(who.name), str(who.get("from", m.get("site", ""))), str(g.dilemmas.answer_of(m).say), Color("#7fd9e6"), false, true)
	match k:
		"payoff":
			if take:
				var bo := _beaten(s)
				bo.erase("beaten")
				_walk_off(s, bo)
				_done(s)
		"client":
			var b := _beaten(s)
			b.erase("beaten")
			if take:
				_walk_off(s, b)
				_done(s)
				g.ground.crime(m)
			else:
				b.surrendered = false
				b.state = "fight"
				b.mercy = 0.0
				s.alarm = true
		"yield":
			for e in o.gave:
				if e.dead:
					continue
				if take:
					_walk_off(s, e)
				else:
					_cuff(s, e)
		"hurt":
			if take:
				g.personal.st().medpens = int(g.personal.st().medpens) - 1
				o.who.lame = false
				o.who.stay = false
				o.who.following = true
				o.who["up_t"] = s.t + 0.3
				s.acts.glitter(o.who.p, "plus", 8, 12.0)
				g.audio.play("collect", Vector2.ZERO)
			elif not silent and o.who.p.distance_to(s.player.p) < 70.0:
				_lift(s, o.who)
		"split":
			if take:
				_join(s, 3, "dockhand", ["Orlo's lookout", "Orlo's cutter", "Orlo's driver"] if g.dilemmas.speaker(k, m).name == "Cass Orlo" else ["Their lookout", "Their cutter", "Their driver"])
			else:
				s.twist = {"k": "rival", "at": 0.0, "start": s.alive(), "rivals": []}
				s.SiteTwist._rival(s, m)
		"prisoners":
			for h in o.cells:
				h.stay = not take
			if take:
				o.fuse = _fuse(s, o)
				g.notify("The fuse is burning: %d s to get them out" % int(o.fuse), Color("#ff8a4a"))
				g.audio.play("alert", Vector2.ZERO)
		"friend":
			if take:
				_captive(s, o, m)
		"medicine":
			s.street.job.told(take)
		"ammo":
			s.objective.next = 6.0
			if take:
				var left: int = int(g.dilemmas.MAGS)
				var ks: Array = g.loadout.mag_keys()
				ks.sort_custom(func(a, b): return int(g.loadout.mags(a)) > int(g.loadout.mags(b)))
				for gk in ks:
					while left > 0 and g.loadout.use_mag(gk):
						left -= 1
				_join(s, 2, "dockhand", ["Outpost gunner", "Outpost loader"])

static func _done(s):
	if not s.objective.done:
		s.objective.done = true
		s.g.audio.play("contract", Vector2.ZERO)

static func _walk_off(s, e: Dictionary):
	e.pact = "walk"
	e.walk_t = 0.0
	e.surrendered = true          # nobody shoots them, and they don't count
	e.hit = 0.0
	e.erase("path")
	e.off_to = s.exit_p
	if s.SiteTwist.surface(s):
		e.off_to = s.clear_spot(e.p + (e.p - s.player.p).normalized() * 700.0)
	elif e.get("vip", false):
		e.off_to = s.pod_p

## Cuffed: out of the fight, and what they carried is yours.
static func _cuff(s, e: Dictionary):
	s.acts.bind(e)
	e.erase("beaten")
	e.dead = true
	e.cuffed = true
	s.leave_body(e)

## People who come in by the airlock on your side. (Not crew you hired:
## "marine", as the finale's boarding party.)
static func _join(s, n: int, job: String, names: Array):
	for i in range(n):
		_ally(s, str(names[i % names.size()]), job, i)
	s.g.notify("%s coming in by the airlock" % ("They're" if n > 1 else "%s is" % str(names[0])), Color("#8fe07a"))

static func _ally(s, nm: String, job: String, i: int):
	var p: Vector2 = s.clear_spot(s.SiteTwist._door(s, i))
	var hp: float = s.g.roles.SQUAD_HP
	s.allies.append({"name": nm, "p": p, "hp": hp, "max_hp": hp, "face": -PI * 0.5, "walk": 0.0, "moving": false, "cool": 0.3 + 0.2 * i,
		"to": p, "down": false, "slot": s.allies.size(), "marine": true, "join": true, "folk": s.Folk.armed(job, hash(nm))})

## Prisoners locked in beside a side room's charge (a bunker raid).
static func _cells(s, m: Dictionary):
	var ch: Array = s.objective.get("charges", [])
	if ch.size() < 2:
		s.offer = {}
		return
	var at: Vector2 = ch[1 + absi(int(m.seed)) % (ch.size() - 1)].p
	s.offer.cells = []
	s.offer.cell_p = at
	for i in range(2 + (1 if int(s.tier_n()) >= 4 else 0)):
		var h := {"p": s.clear_spot(at + Vector2(-T * 1.8 + T * 1.7 * i, T * 1.7)), "following": false, "stay": true, "face": -PI * 0.5, "walk": 0.0, "moving": false,
			"folk": s.Folk.make(["flannel", "engineer", "medic"][i], int(m.seed) + i), "name": s.HOSTAGE_NAMES[(int(m.seed) + i) % s.HOSTAGE_NAMES.size()]}
		s.hostages.append(h)
		s.offer.cells.append(h)

## Long enough to walk there and out again with a little over.
static func _fuse(s, o: Dictionary) -> float:
	var way := _length(s, s.player.p, o.cell_p) + _length(s, o.cell_p, s.exit_p)
	return clampf(way / (float(s.SPEED) * 0.8) + 16.0, FUSE[0], FUSE[1])

static func _length(s, a: Vector2, b: Vector2) -> float:
	var n := 0.0
	var p := a
	for q in s.foot_path(a, b):
		n += p.distance_to(q)
		p = q
	return n + p.distance_to(b)

## The side room the engineer's friend is held in: [room], the nearest one
## that is neither here nor by the airlock ([] when there is none).
static func _friend_room(s) -> Array:
	var best := -1
	var bd := INF
	for i in s.side_rooms():
		var d: float = s.room_centre(i).distance_to(s.objective.p)
		if d > T * 6.0 and d < bd and not s.in_room(s.player.p, i):
			bd = d
			best = i
	return [best] if best >= 0 else []

static func _captive(s, o: Dictionary, m: Dictionary):
	var ri: int = _friend_room(s)[0]
	var at: Vector2 = s.clear_spot(s.room_centre(ri))
	o.friend = {"p": at, "following": false, "face": PI * 0.5, "walk": 0.0, "moving": false, "folk": s.Folk.make("engineer", int(m.seed) + 5), "name": "the engineer's friend"}
	s.hostages.append(o.friend)
	for i in range(2 + (1 if int(s.tier_n()) >= 3 else 0)):
		s.spawn_enemy(at + Vector2(-T * 1.6 + T * 1.6 * i, T * 1.4), ri, "")
	s.g.notify("The friend is held %s" % _way(s, at), Color("#ffd27a"))

## "40 m north-east".
static func _way(s, p: Vector2) -> String:
	var d: Vector2 = p - s.player.p
	var k := posmod(roundi(d.angle() / (PI / 4.0)), 8)
	return "%d m %s" % [int(d.length() / 10.0), ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"][k]]

# ------------------------------------------------------ what follows from it

static func _after(s, o: Dictionary, _m: Dictionary, dt: float):
	if o.has("who") and bool(o.who.get("carried", false)):
		o.who.p = s.player.p
		o.who.v = Vector2.ZERO
	if o.has("fuse"):
		o.fuse = float(o.fuse) - dt
		if float(o.fuse) <= 0.0:
			o.erase("fuse")
			_blow(s, o)

static func _safe(s, p: Vector2) -> bool:
	return s.in_room(p, s.start_room) or p.distance_to(s.exit_p) < 110.0

static func _blow(s, o: Dictionary):
	o.blown = true
	for c in s.objective.get("charges", []):
		s.booms.append({"p": c.p, "r": 150.0, "t": 0.0, "a": s.rng.randf() * TAU})
		s.blasts.append({"p": c.p, "t": 0.4, "r": 150.0})
	s.shake = 1.6
	s.g.audio.play("break", Vector2.ZERO)
	var lost := 0
	for h in o.cells:
		if not _safe(s, h.p):
			s.hostages.erase(h)
			lost += 1
	o.lost = lost
	if not _safe(s, s.player.p):
		s.player.shield = 0.0
		s.player.hp = maxf(1.0, float(s.player.hp) - s.g.personal.max_hp() * 0.7)
		s.player.since_hit = 0.0
		s.hurt_flash = 1.0
	s.g.notify("The charges went off" + (": you didn't get everyone out" if lost > 0 else " behind you: everyone's clear"), Color("#ff8a4a") if lost > 0 else Color("#8fe07a"))

## Someone you once let go, and which side they are on now.
static func _back(s, o: Dictionary):
	var m: Dictionary = s.SiteTwist.contract(s)
	if s.t < BACK_T or m.is_empty() or s.objective.done:
		return
	var b: Dictionary = o.back
	o.erase("back")
	var g = s.g
	var nm := str(b.who.name)
	g.dilemmas.returned(m, b.who)
	g.audio.play("alert", Vector2.ZERO)
	if bool(b.friend):
		_ally(s, nm, "pilot", 0)
		g.comms.say(nm, "Suit radio", "You let me walk once. I heard you were in here, so I thought we'd call it even.", Color("#8fe07a"), false, true)
		g.notify("%s is coming in by the airlock to help you" % nm, Color("#8fe07a"))
		return
	var f: Dictionary = g.ground.FOES.get(str(b.who.foe), g.ground.FOES.bandit)
	var e: Dictionary = s.spawn_enemy(s.SiteTwist._door(s, 0), s.start_room, "")
	e.model = str(f.model)
	e.name = nm
	e.hp = float(f.hp) * float(s.td().hp) * 2.6
	e.max_hp = e.hp
	e.dmg = float(f.dmg) * float(s.td().dmg) * 1.2
	e.rate = float(f.rate)
	e.range = float(f.range)
	e.state = "fight"
	e.hunt = true
	g.comms.say(nm, "Suit radio", "Remember me? You took my money, and I want it back.", Color("#ff8a7a"), true, true)
	g.notify("%s has come after you, by the airlock" % nm, Color("#ff8a4a"))

# ----------------------------------------------------------- scene's hooks

## Not done while they kneel there waiting to hear.
static func holds(s) -> bool:
	if not on(s) or str(s.offer.k) != "yield":
		return false
	return s.offer.has("gave") and str(s.offer.stage) != "done" and s.offer.gave.any(func(e): return not e.dead)

## Someone you let go, on their way out. True when this handled them.
static func pact(s, e: Dictionary, dt: float) -> bool:
	if e.has("mercy"):
		e.mercy = maxf(0.0, float(e.mercy) - dt)
	if str(e.get("pact", "")) != "walk":
		return false
	e.walk_t = float(e.walk_t) + dt
	e.moving = false
	s.walk_path(e, e.off_to, float(s.SPEED) * 0.7, dt)
	if e.p.distance_to(e.off_to) < 26.0 or float(e.walk_t) > 40.0 or (float(e.walk_t) > 3.0 and not s.visible_at(e.p, 40.0)):
		e.dead = true          # gone, not killed
		e.escaped = true
	return true

## A round that would hurt e. True when it is spent on them giving up.
static func hurt(s, e: Dictionary, taken: float) -> bool:
	if not on(s):
		return false
	if float(e.get("mercy", 0.0)) > 0.0:
		return true
	var k := str(s.offer.k)
	if e.get("surrendered", false):
		if k == "yield":
			_betrayed(s)
		elif str(e.get("pact", "")) == "walk" or not live(s).has("dil_end"):
			_void(s, live(s))       # so much for that: it is the plain job again
			_shut(s)
		return false
	if not GIVE_UP.has(k) or str(s.offer.stage) != "wait" or not (e.boss if k == "payoff" else e.get("vip", false)):
		return false
	var left := float(e.hp) - taken
	if left > float(e.max_hp) * float(GIVE_UP[k]):
		return false
	e.hp = clampf(left, 1.0, float(e.max_hp))
	e.hit = 1.0
	_kneel(s, e)
	e.beaten = true
	if k == "payoff" and not s.SiteTwist.surface(s):
		s.pod_p = Vector2.INF
	s.g.audio.play("contract", Vector2.ZERO, -8.0)
	return true

## You shot someone with their hands up: the rest pick their guns up again.
static func _betrayed(s):
	var m := live(s)
	_void(s, m)
	_shut(s)
	for e in s.offer.get("gave", []):
		if e.dead:
			continue
		e.surrendered = false
		e.erase("pact")
		e.mercy = 0.0
		e.state = "fight"
		e.hunt = true
	s.g.notify("They had given up. The rest are reaching for their guns", Color("#ff8a4a"))

static func near(s) -> bool:
	if not on(s) or str(s.offer.stage) == "open":
		return false
	var o: Dictionary = s.offer
	var pr: String = s.g.controls.prompt("interact")
	var b := _beaten(s)
	if str(o.k) == "payoff" and str(o.stage) == "done" and not b.is_empty() and b.p.distance_to(s.player.p) < REACH:
		s.near = {"kind": "offer_cuff", "e": b, "at": b.p}
		s.prompt = pr + " Cuff %s" % str(b.name)
		return true
	if o.has("who") and str(o.stage) == "done" and bool(o.who.get("lame", false)) and not bool(o.who.get("carried", false)) and o.who.p.distance_to(s.player.p) < REACH:
		s.near = {"kind": "offer_lift", "at": o.who.p}
		s.prompt = pr + " Pick them up"
		return true
	return false

## Setting someone down comes after everything else there is to do here.
static func last(s):
	if s.near == null and laden(s):
		s.near = {"kind": "offer_down", "at": s.player.p + Vector2(0, 76.0)}
		s.prompt = s.g.controls.prompt("interact") + " Set them down"

static func use(s, nr: Dictionary):
	match str(nr.kind):
		"offer_cuff":
			s.acts.play("cuff", nr.e.p)
			_cuff(s, nr.e)
		"offer_lift":
			_lift(s, s.offer.who)
		"offer_down":
			var w: Dictionary = s.offer.who
			w.carried = false
			w.following = false
			w.p = s.clear_spot(s.player.p + Vector2.from_angle(float(s.player.face)) * 12.0)

static func _lift(s, w: Dictionary):
	w.carried = true
	w.following = true            # with you: what the objective asks
	w.p = s.player.p
	s.acts.play("take", w.p)
	# the pistol comes out: the other arm is holding them
	var gs: Array = s.g.personal.st().guns
	if str(s.stats().get("hold", "rifle")) == "rifle":
		for i in range(gs.size()):
			if str(s.g.personal.gun_stats(gs[i]).get("hold", "rifle")) != "rifle":
				s.g.personal.st().gun = i
				s.swapped()
				break

static func laden(s) -> bool:
	return on(s) and s.offer.has("who") and bool(s.offer.who.get("carried", false))

static func pace(s) -> float:
	return CARRY_PACE if laden(s) else 1.0

## How much slower a gun fires with one arm full, and how much wilder.
static func grip(s, gs: Dictionary, spread := false) -> float:
	if not laden(s) or str(gs.get("hold", "rifle")) != "rifle":
		return 1.0
	return CARRY_SPREAD if spread else CARRY_RATE

## Half of a vault you agreed to split: the relics are theirs.
static func share(s, its: Array) -> Array:
	var m := live(s)
	if str(m.get("dil", "")) != "split" or str(m.get("dil_end", "")) != "take":
		return its
	return its.filter(func(i): return str(i.k) != "relic")

## leave(): nobody answers an offer from the ship, and who got out counts.
static func leaving(s):
	var m := live(s)
	if m.is_empty():
		return
	if str(s.offer.stage) == "open":
		answer(s, false, true)
	if not s.objective.done:
		_void(s, m)
		return
	if not m.has("dil_end"):
		return
	var o: Dictionary = s.offer
	match str(o.k):
		"hurt":
			m.dil_ok = true         # the job isn't done without them
		"prisoners":
			m.dil_ok = int(o.get("lost", 0)) == 0 and o.cells.all(func(h): return h.following and _safe(s, h.p))
		"friend":
			m.dil_ok = o.has("friend") and o.friend.following and _safe(s, o.friend.p)

## People you said you'd get out who aren't at the airlock yet ("" for none).
static func behind(s) -> String:
	if not on(s):
		return ""
	var o: Dictionary = s.offer
	if o.has("friend") and not (o.friend.following and _safe(s, o.friend.p)):
		return "the engineer's friend isn't here yet"
	if o.has("fuse") and not o.cells.all(func(h): return h.following and _safe(s, h.p)):
		return "the prisoners aren't here yet"
	return ""

## dev: where the playtest bot should be for an offer (INF: nothing to do).
static func bot_goal(s) -> Vector2:
	var m := live(s)
	if m.is_empty():
		return Vector2.INF
	var o: Dictionary = s.offer
	var b := _beaten(s)
	match str(o.stage):
		"open":
			return s.player.p
		"wait":
			if not b.is_empty():
				return b.p
			return s.player.p if calm(s) and _ready(s, o, m) else Vector2.INF
	if not b.is_empty():
		return b.p
	if o.has("who") and bool(o.who.get("lame", false)) and not laden(s):
		return o.who.p
	if o.has("friend") and not o.friend.following:
		return o.friend.p
	if o.has("fuse"):
		for h in o.cells:
			if not h.following:
				return h.p
	return Vector2.INF

# ---------------------------------------------------------------- read-outs

## Suit HUD objective lines: [[text, colour]].
static func hud(s) -> Array:
	if live(s).is_empty():
		return []
	var o: Dictionary = s.offer
	var warm := Color("#ffd27a")
	var b := _beaten(s)
	if not b.is_empty():
		if str(o.stage) == "wait":
			return [["%s has given up: go and hear them out" % str(b.name), warm]]
		if str(o.stage) == "done":
			return [["%s is on their knees: cuff them  %s" % [str(b.name), s.g.controls.prompt("interact")], warm]]
	if holds(s):
		return [["The last of them have thrown down their guns", warm]]
	if str(o.stage) != "done":
		return []
	if o.has("who") and bool(o.who.get("lame", false)):
		return [["Carrying them: slow, no rolling, pistol only" if laden(s) else "They can't walk: pick them up  %s" % s.g.controls.prompt("interact"), warm]]
	if o.has("fuse"):
		var free: int = o.cells.filter(func(h): return h.following).size()
		return [["Fuse: %d s" % ceili(float(o.fuse)), Color("#ff6b4a")],
			["Free the prisoners, %s: %d of %d" % [_way(s, o.cell_p), free, o.cells.size()] if free < o.cells.size() else "Get them to the airlock", warm]]
	if o.has("friend"):
		return [["Free the engineer's friend, %s" % _way(s, o.friend.p) if not o.friend.following else "Get them both to the airlock", warm]]
	return []

## Where the one who is talking stands (INF: only a voice on the radio).
static func speaker_p(s) -> Vector2:
	match str(s.offer.get("k", "")):
		"payoff", "client":
			var b := _beaten(s)
			return b.p if not b.is_empty() else Vector2.INF
		"hurt":
			return s.offer.who.p
		"friend":
			return s.vip.p
		"contact":
			return s.street.job.contact.p if s.get("street") != null else Vector2.INF
		"medicine":
			return s.street.job.driver.get("p", Vector2.INF) if s.get("street") != null else Vector2.INF
		"yield":
			var best := Vector2.INF
			for e in s.offer.get("gave", []):
				if not e.dead and (best == Vector2.INF or e.p.distance_to(s.player.p) < best.distance_to(s.player.p)):
					best = e.p
			return best
	return Vector2.INF

static func draw(s, v):
	if not on(s):
		return
	var p := speaker_p(s) if is_open(s) else Vector2.INF
	if p != Vector2.INF and s.visible_at(p, 20.0):
		v.add_light(p, 26.0 + s.ground_lift(p), 70.0, Color(1.0, 0.86, 0.5), 0.7 + 0.2 * sin(float(s.t) * 4.0))
	if s.offer.has("cells") and not bool(s.offer.get("blown", false)) and s.visible_at(s.offer.cell_p, 60.0):
		v.add_light(s.offer.cell_p + Vector2(0, T * 1.7), 20.0, 70.0, Color(1.0, 0.7, 0.35), 0.6)
	if laden(s) and not s.dead:
		var w: Dictionary = s.offer.who
		var who: Dictionary = s.Folk.of(w, "dockhand", 0)
		var n := "vx_folk_%s_down" % (str(who.job) if s.Folk.FALLERS.has(who.job) else "dockhand")
		var fc := float(s.player.face)
		# across your shoulders
		if v.has_sprite(n):
			v.put(n, s.player.p - Vector2.from_angle(fc) * 3.0, fc + PI * 0.5, 0.92, s.Folk.Wardrobe.cloth(int(who.cloth)),
				s.ground_lift(s.player.p) + 25.0, s.player.p.y + (0.3 if sin(fc) <= 0.2 else 0.05))
