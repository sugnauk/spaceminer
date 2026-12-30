extends RefCounted
## The pirate ambush (travel_events.gd owns the event and calls in here as
## g.travel_events.amb; what is running sits in travel_events.ev).
##
## A snare ship holds your drive and the crew jumps in round you. Nobody
## shoots yet (ships flagged "parley" circle you): the captain names a price
## over the radio and the comms card asks.
##   Fight       weapons free. So does shooting at any of them, or letting the
##               clock run out.
##   Pay         the toll: a share of the bounty they'd be worth, never more
##               than PURSE of your credits. They leave.
##   Dump cargo  BAIT of everything loose in your hold floats free. They go for
##               the crates and the snare is off you: go, or hit them while they
##               are busy and keep the lot.
## In a fight the snare is what holds you: destroy or disable the snare ship,
## or get SNARE_R clear of it, and your drive works again (lightspeed.gd asks
## snared() and drive_free()). A hop away ends the event, and so does getting
## travel_events.BREAK_RANGE clear of all of them.
##
## Crews (CREWS): a fast pack, a gun crew round one heavy ship, and boarders,
## who stall your drive and cut a crate out of your hold when your shields are
## down; the thief runs with it and drops it if you catch them.
##
## The captain's ship is crippled rather than destroyed when it is big enough
## to board, with their takings in the hold. One who gets away, or whom you got
## away from, is remembered (travel_events store: "grudge") and can lead a later
## ambush: harder if you beat them, dearer if you paid.
##
## Two ambushes are personal. A bounty hunter ("hunter") only ever comes when
## you robbed or killed somebody (travel_events store "debt", owe()): settle it,
## fight, or run and see them again. And now and then the captain is one of the
## named bosses (onfoot/bosses.gd, `ev.boss`): cripple the ship, board it, and
## they are waiting on the bridge in their own armour.

var g
var te

const CREWS := {
	"pack": {"name": "Razor pack", "cap": {"core": "interceptor", "frontier": "interceptor", "outer": "gunship"}, "snare": "gunship",
		"mix": ["fighter", "interceptor", "fighter", "interceptor"]},
	"guns": {"name": "Gun crew", "cap": {"core": "corvette", "frontier": "corvette", "outer": "destroyer"}, "snare": "gunship",
		"mix": ["gunship", "fighter", "corvette", "fighter"]},
	"boarders": {"name": "Boarding crew", "cap": {"core": "interceptor", "frontier": "corvette", "outer": "frigate"}, "snare": "gunship",
		"mix": ["corvette", "fighter", "gunship", "fighter"]},
	"hunter": {"name": "Bounty hunter", "cap": {"core": "corvette", "frontier": "corvette", "outer": "destroyer"}, "snare": "gunship",
		"mix": ["interceptor"]},
}
const ROLLED := ["pack", "guns", "boarders"]     # pirates; a hunter has to be earned
const HUNT_N := {"core": 2, "frontier": 2, "outer": 3}
const HUNT_WAIT := 600.0         # s of flight before anyone is hired, and between tries
const HUNT_PURSE := 0.4          # settling never takes more of your credits than this
const HUNT_MAX := 8.0            # payscale minutes a debt can grow to
const WRONGS := {"piracy": [3.0, "the ship you robbed"], "murder": [4.0, "the crew you killed"], "sat_theft": [2.0, "the satellite you stole"],
	"drop_theft": [3.0, "the load you kept"]}
const BOSS := {"core": 0.0, "frontier": 0.07, "outer": 0.12}     # chance an ambush is led by a named boss
const BOSS_CAP := "frigate"      # what they fly: always big enough to board
const PEOPLE := ["ivy", "dax", "tinman", "vesna", "keeper", "malo", "vale", "marshal", "greenwing"]    # the ones who fly with a crew
const KIT := ["ion", "hook"]     # what the boarders' captain brings (foe_abilities.gd)
const TIER := {"core": 0, "frontier": 1, "outer": 2}
const CAP_TOUGH := [1.25, 1.6, 1.6]   # by tier
const SNARE_R := 1100.0          # the snare reaches this far
const RING := 430.0              # they circle you out here while you talk
const CAP_RING := 350.0
const IN_R := 1500.0             # and jump in out here
const TOLL := 0.6                # of the bounty for the crew
const PURSE := 0.25              # never more of your credits than this
const BAIT := 0.4                # share of the hold dumped
const BAIT_MIN := 10             # units, or they aren't interested
const BAIT_T := 9.0              # s they spend picking it up
const STEAL_R := 170.0           # a boarder this close, with your shields down,
const STEAL_T := 3.0             # for this long, cuts a crate loose
const STEAL_N := 8
const RUN_HULL := 0.45           # a captain left alone runs below this
const BACK := 0.5                # chance the next ambush is the one with a grudge
const LOOT := ["parts", "meds", "food"]
const RED := Color("#ff5a4a")

const HAILS := {
	"new": ["Cut your engines, pilot. %s, or we take the ship.", "Nice ship. Be a shame to scratch it. %s and you fly on.",
		"You're in my net and it's a long way to help. %s. Quick, now."],
	"freight": ["We've had your cargo on scan since the last station. %s, and nobody gets hurt.", "Heavy load for one little ship. %s and we'll lighten it no further."],
	"paid": ["You again! My favourite customer. %s this time, prices are up.", "I told the crew you'd pay. Don't make me a liar. %s."],
	"dumped": ["Last time you threw us scraps. %s, and no tricks.", "I know what you haul now. %s."],
	"ran": ["You ran from me once. Not twice. %s, or we finish it.", "Did you think I'd forget that drive signature? %s."],
	"hunter": ["This is about %s. The family hired me. %s, and it's settled.", "Nothing personal. Somebody paid me over %s. %s, and I never found you."],
	"fled": ["You shot my ship out from under me. %s, and I might only take the ship.", "I've been looking for you. Brought friends this time. %s, for old times' sake."],
}
## A hunter a named boss sent, partway through a run (careers/runs.gd).
const SENT := ["%s says you've been asking around. %s, and I never saw you.", "%s knows your name now, and paid me to use it. %s, and we're finished here."]
const SAY := {
	"paid": ["Pleasure doing business.", "Smart. Let them go, boys."],
	"bait": ["Cargo's loose! Get it aboard, forget the ship.", "There it goes. Grab it before it drifts."],
	"bait_gone": ["That'll do. We're gone."],
	"fight": ["Have it your way. Take them apart!", "Wrong answer. Open fire!"],
	"shot": ["They're shooting! All ships, kill that thing!"],
	"snare": ["The snare's down! Don't let them spool!", "They cut the snare! Close in, close in!"],
	"steal": ["Got one! I'm out of here."],
	"run": ["This isn't over. I know your ship now.", "I'm hit! Pull out. We'll meet again, pilot."],
	"away": ["Lost them. I'll remember that ship."],
	"down": ["Engines are gone... All right! All right. Don't shoot."],
}

const SAY_HUNTER := {
	"paid": ["Debt settled. I'll tell them you were sorry."],
	"fight": ["They said you'd say that.", "Fine by me. I'm paid either way."],
	"shot": ["Shooting first. That's in your file too."],
	"snare": ["Snare's down. Doesn't matter. I know the ship."],
	"run": ["This one's costing more than it pays. I'll be back with a better ship."],
	"away": ["Run, then. I get paid by the day."],
	"down": ["All right! Consider the contract closed."],
}

var out: Array = []              # ships on their way out: {wi, s, t}

func _init(game, events):
	g = game
	te = events

# --------------------------------------------------------------- who and what

func _ev() -> Dictionary:
	return te.ev

func on() -> bool:
	return not te.ev.is_empty() and str(te.ev.kind) == "ambush" and str(te.ev.stage) != "pending" and te.ev.has("cap")

func _pick(l: Array):
	return l[te.rng.randi() % l.size()]

func say(key: String, now := false):
	if on():
		var lines: Dictionary = SAY_HUNTER if hunting() and SAY_HUNTER.has(key) else SAY
		g.comms.say(str(te.ev.who), str(CREWS[te.ev.crew].name).to_upper(), str(_pick(lines[key])), RED, true, now)

# ------------------------------------------------------------- who you wronged

func hunting() -> bool:
	return str(te.ev.get("crew", "")) == "hunter"

## A crime with somebody on the other end (bus.crime): they may send a hunter.
func owe(info: Dictionary):
	var w: Array = WRONGS.get(str(info.get("kind", "")), [])
	if w.is_empty():
		return
	var d: Dictionary = te.st().get("debt", {})
	var per: float = g.pay.job_pay(g.pay.flying_rank(), 1.0)
	te.st().debt = {"why": str(w[1]), "sum": minf(float(d.get("sum", 0.0)) + per * float(w[0]), per * HUNT_MAX), "at": float(te.st().clock)}

## Who pays for one hunter after another just now: the casino
## (careers/casino_heist.gd), the Lantern Syndicate (crew_work.gd) or null.
func _payer():
	var d: Dictionary = te.st().get("debt", {})
	if d.get("casino", false) and g.bigjob.banned():
		return g.bigjob
	return g.crewwork if d.get("lantern", false) and g.crewwork.hunted() else null

## Somebody has been hired and has had time to find you. The law's own hunters
## (law.gd) come first when you are badly wanted.
func hunted() -> bool:
	var d: Dictionary = te.st().get("debt", {})
	if g.once.dead(str(d.get("by", ""))):      # whoever wanted you dead is dead
		te.st().debt = {}
		return false
	if (d.get("casino", false) or d.get("lantern", false)) and _payer() == null:
		te.st().debt = {}        # they have stopped paying
		return false
	return not d.is_empty() and float(te.st().clock) - float(d.at) >= HUNT_WAIT and g.law.max_wanted() < 2

## The named boss who might lead a crew in system si, or "".
func boss_for(si: int) -> String:
	var l: Array = g.bosses.here(si).filter(func(k): return k in PEOPLE and not g.once.dead(k) and int(g.ground.st().done) >= int(g.bosses.TABLE[k].need) and str(g.ground.active().get("named", "")) != k)
	return "" if l.is_empty() else str(_pick(l))

func toll(sec: String) -> float:
	if hunting():
		return maxf(0.0, floorf(minf(float(te.st().debt.sum), float(g.S.credits) * HUNT_PURSE) / 10.0) * 10.0)
	var t: float = g.pilot.site_bounty(sec) * TOLL * (1.3 if str(te.ev.get("how", "")) == "paid" else 1.0)
	return maxf(0.0, floorf(minf(t, float(g.S.credits) * PURSE) / 10.0) * 10.0)

## What you would throw overboard: {hold item: units}. Contract loads and the
## hidden hold stay out of it.
func bait() -> Dictionary:
	if hunting():
		return {}             # it isn't your cargo they want
	var d := {}
	var n := 0
	for l in g.hold.lots():
		if str(l.id).begins_with("job:"):
			continue
		var u := ceili(int(l.units) * BAIT)
		d[str(l.id)] = u
		n += u
	return d if n >= BAIT_MIN else {}

func ship(id: int) -> Dictionary:
	for o in g.S.worlds[int(te.ev.wi)].get("warships", []):
		if int(o.id) == id:
			return o
	return {}

## The snare ship, while it can still hold you.
func snare() -> Dictionary:
	if not on():
		return {}
	var o := ship(int(te.ev.snare))
	return {} if o.is_empty() or o.get("disabled", false) or float(o.hp) <= 0.0 else o

## Your drive is held: no hop, no jump.
func snared() -> bool:
	if not on() or str(te.ev.stage) == "bait":
		return false
	var o := snare()
	return not o.is_empty() and (o.p as Vector2).distance_to(g.S.player) < SNARE_R

## An ambush is on but nothing holds the drive: it spools with hostiles near.
func drive_free() -> bool:
	return on() and not snared()

# --------------------------------------------------------------------- start

func begin():
	var ev := _ev()
	var sec := str(ev.sec)
	var st: Dictionary = te.st()
	var old: Dictionary = st.get("grudge", {})
	ev.how = "freight" if ev.get("freight", false) else "new"
	ev.crew = _pick(ROLLED)
	ev.who = "%s %s" % [_pick(g.outlaws.FIRST), _pick(g.outlaws.LAST)]
	if not old.is_empty() and te.rng.randf() < BACK:
		ev.how = str(old.how)
		ev.crew = str(old.crew) if CREWS.has(str(old.crew)) else ev.crew
		ev.who = str(old.who)
	var wi := int(ev.wi)
	if ev.how != "freight" and hunted():
		ev.how = "hunter"
		ev.crew = "hunter"
	elif ev.how == "new" and (ev.has("boss") or te.rng.randf() < float(BOSS.get(sec, 0.0))):
		ev.boss = str(ev.get("boss", boss_for(g.db.system_of(wi))))
		if ev.boss == "":
			ev.erase("boss")
		else:
			ev.who = str(g.bosses.TABLE[ev.boss].name)
			ev.crew = "guns"
	var cr: Dictionary = CREWS[ev.crew]
	var n: int = te.group_size(sec) + (1 if ev.how == "fled" else 0)
	if hunting():
		n = int(HUNT_N.get(sec, 2))
	var tier := mini(int(TIER.get(sec, 1)), int(g.pay.flying_rank()))
	var a: float = te.rng.randf() * TAU
	var ids: Array = []
	for i in range(n):
		var k := BOSS_CAP if i == 0 and ev.has("boss") else str(cr.cap[TIER.keys()[tier]]) if i == 0 else (str(cr.snare) if i == 1 else str(cr.mix[(i - 2) % cr.mix.size()]))
		var ang := a + TAU * i / float(n)
		var o: Dictionary = g.combat.spawn_pirate(wi, k, (g.S.player as Vector2) + Vector2.from_angle(ang) * (IN_R + 90.0 * i))
		g.combat.toughen(o, tier, false)
		o.ambush = true
		o.tev = true
		o.parley = true
		o.calm = 99.0
		o.ring = ang
		o.home = o.p
		if hunting():
			o.crew = "hunter"        # a freelancer: nobody presses charges
		if ev.crew == "boarders" and i == 0:
			o.kit = KIT
		ids.append(int(o.id))
		g.lightspeed._mark(o.p, ang + PI, RED, 0.7)
	ev.ships = ids
	ev.snare = ids[1]
	var cap := ship(ids[0])
	cap.tough = float(cap.tough) * float(CAP_TOUGH[tier])
	cap.hp = g.combat.hp_cap(cap)
	cap.ace = str(ev.who).get_slice(" ", 1) if " " in str(ev.who) else str(ev.who)
	if ev.has("boss"):
		cap.boss_key = str(ev.boss)
	cap.captain = str(ev.who) if not ev.has("boss") else "%s %s" % [_pick(g.outlaws.FIRST), _pick(g.outlaws.LAST)]      # they give the orders from somewhere safer
	cap.goods = {str(_pick(LOOT)): te.rng.randi_range(4, 8) + 3 * tier}
	cap.cripple = g.boarding.walkable(cap)
	ev.cap = cap
	ev.toll = toll(sec)
	ev.free = false
	ev.steal = 0.0
	var ask := "%s credits" % g.fmt(ev.toll) if ev.toll > 0.0 else "Hand over what you've got"
	if ev.toll > 0.0:
		ask = "Send %s" % ask
	var hail := str(_pick(HAILS[ev.how]))
	if hunting() and te.st().debt.has("by"):
		hail = str(_pick(SENT)) % [str(g.bosses.TABLE[str(te.st().debt.by)].name), ask]
	elif hunting():
		hail = hail % [str(te.st().debt.why), ask]
	elif ev.has("boss"):
		hail = "%s %s." % [str(g.bosses.TABLE[ev.boss].line), ask]
	else:
		hail = hail % ask
	g.comms.say(ev.who, str(cr.name).to_upper(), hail, RED, true)
	g.combat.alert("Snared! A %s pulled you out of travel" % str(cr.name).to_lower(), RED, false)

# ------------------------------------------------------------------- answers

func prompt(out_: Dictionary):
	var ev := _ev()
	var left: int = te.pirates_left().size()
	match str(ev.stage):
		"prompt":
			out_.title = "SNARED  ·  %s%s" % ["" if ev.has("boss") or hunting() else "CAPTAIN ", str(ev.who).to_upper()]
			out_.body = "%s, %d ships. They hold your drive and want %s." % [str(CREWS[ev.crew].name), left, "₢%s" % g.fmt(ev.toll) if ev.toll > 0.0 else "your ship"]
			if hunting():
				out_.body = "A bounty hunter, %d ships, over %s. %s" % [left, str(te.st().debt.why), "₢%s settles it for good." % g.fmt(ev.toll) if ev.toll > 0.0 else "They want your ship."]
			elif ev.has("boss"):
				out_.body = "They sent %d ships and a captain of theirs, and talk to you from somewhere safer. Cripple the big one and you can board it.%s" % [left, " Or pay ₢%s." % g.fmt(ev.toll) if ev.toll > 0.0 else ""]
			out_.yes = "Fight"
			out_.no = "Pay ₢%s" % g.fmt(ev.toll) if ev.toll > 0.0 else "Run for it"
			if not bait().is_empty():
				out_.alt = "Dump cargo"
		"bait":
			out_.body = "They're after your crates. Drive free for a jump  ·  %d s" % ceili(BAIT_T - float(ev.t))
		_:
			out_.body = "%d raider%s left  ·  %s" % [left, "" if left == 1 else "s", "destroy the snare ship, or get %d m clear of it" % int(SNARE_R) if snared() else "drive free: jump, or finish them"]

func pay():
	var ev := _ev()
	g.S.credits = float(g.S.credits) - float(ev.toll)
	te.st().paid = int(te.st().get("paid", 0)) + 1
	grudge("paid")
	if hunting():
		te.st().debt = {}
	say("paid", true)
	depart()
	te.finish("paid", -float(ev.toll), "Toll paid: -₢%s. The snare is off you" % g.fmt(ev.toll))

func dump() -> bool:
	var load_ := bait()
	if load_.is_empty() or str(te.ev.stage) != "prompt":
		return false
	var ev := _ev()
	for k in load_:
		g.hold._add_open(k, -int(load_[k]))
	var back := Vector2.from_angle(float(g.S.facing)) * -260.0
	var from := int(g.haul.next_id)
	ev.bait_p = (g.S.player as Vector2) + back
	g.haul.spill(int(ev.wi), ev.bait_p, load_, false)
	ev.crates = range(from, int(g.haul.next_id))
	ev.stage = "bait"
	ev.t = 0.0
	free_drive()
	grudge("dumped")
	say("bait", true)
	g.notify("Cargo away: the snare is off you. Jump, or hit them while they're busy", te.COLORS.storm)
	return true

## Weapons free. why: "fight" (your answer), "shot" (you fired first).
func fight(why: String):
	var ev := _ev()
	if str(ev.stage) == "active":
		return
	ev.stage = "active"
	ev.t = 0.0
	for o in te.pirates_left():
		o.erase("parley")
		o.aggro = true
		o.home = g.S.player
	say(why, true)
	g.notify("Weapons hot. The snare ship is what holds you" if snared() else "Weapons hot", RED)

## The drive answers again, whatever the last hop left on its clock.
func free_drive():
	te.ev.free = true
	g.universe.st().ls_ready = 0.0

# ------------------------------------------------------------------ stepping

## A ship holding its fire (combat.ai_ship): it circles you, or goes for the
## crates, or heads out.
func escort(s: Dictionary, dt: float):
	s.state = "idle"
	s.tid = -1
	if s.has("leave_a"):
		g.combat.fly(s, (s.p as Vector2) + Vector2.from_angle(float(s.leave_a)) * 400.0, dt, 1.6)
		return
	var mid: Vector2 = g.S.player
	var r := RING
	if on():
		if str(te.ev.stage) == "bait":
			mid = te.ev.bait_p
			r = 70.0
		elif int(s.id) == int(te.ev.ships[0]):
			r = CAP_RING
	var to := mid + Vector2.from_angle(float(s.get("ring", 0.0)) + float(g.time) * 0.22) * r
	g.combat.fly(s, to, dt, 4.0 if (s.p as Vector2).distance_to(to) > 500.0 else 1.0)

func step(dt: float):
	var ev := _ev()
	if not on():
		return
	if g.lightspeed.jumping():
		away("Clear! You jumped out of their reach")
		return
	var stage := str(ev.stage)
	if stage in ["prompt", "bait"]:
		for o in te.pirates_left():
			if float(o.calm) < 0.3 and o.get("parley", false):
				fight("shot")
				return
	if stage == "bait":
		if float(ev.t) >= BAIT_T:
			for c in g.haul.crates.duplicate():
				if int(c.id) in ev.crates and int(c.held) < 0:
					g.haul.crates.erase(c)
			say("bait_gone", true)
			depart()
			te.finish("dumped", 0.0, "They took the cargo and left you alone")
		return
	if stage != "active":
		return
	for o in te.pirates_left():
		if (o.p as Vector2).distance_to(g.S.player) < te.BREAK_RANGE:
			o.home = g.S.player      # the fight goes where you go, until you lose them
	if not ev.free and not snared():
		free_drive()
		if snare().is_empty():
			say("snare", true)
		g.combat.alert("Snare broken: your drive is free (%s to jump)" % g.controls.label("lightspeed"), Color("#8fe07a"), false)
	elif ev.free and snared():
		ev.free = false          # you flew back into it
	_captain()
	_steal(dt)

## Their captain: down, on the run, or gone.
func _captain():
	var ev := _ev()
	var cap: Dictionary = ev.cap
	if ev.has("cap_out"):
		return
	if cap.get("disabled", false):
		cap.erase("cripple")
		_beaten()
		say("down", true)
	elif float(cap.hp) <= 0.0 or cap.get("looted", false):
		_beaten()
	elif not g.S.worlds[int(ev.wi)].warships.has(cap):
		ev.cap_out = "fled"
		grudge("fled")
		g.notify("Captain %s got away. They'll remember you" % str(ev.who), te.COLORS.storm)
	elif cap.get("flee", false):
		if not ev.get("cap_ran", false):
			ev.cap_ran = true
			say("run", true)
	elif te.pirates_left().size() == 1 and float(cap.hp) < g.combat.hp_cap(cap) * RUN_HULL and not cap.get("morale_done", false):
		cap.morale_done = true
		g.tactics.run(cap, "RUNNING")

## Everyone left is running and out of range.
func routed():
	var ev := _ev()
	if not ev.has("cap_out") and te.pirates_left().any(func(o): return int(o.id) == int(ev.ships[0])):
		ev.cap_out = "fled"
		grudge("fled")

func _beaten():
	te.ev.cap_out = "beaten"
	if hunting():
		var payer = _payer()
		te.st().debt = {}
		if payer != null:
			payer.hunt()
		g.notify("The hunter is beaten. %s" % payer.ANOTHER if payer != null else "The hunter is beaten: nobody else will take that contract", Color("#8fe07a"))
	if str(te.st().get("grudge", {}).get("who", "")) == str(te.ev.who):
		te.st().grudge = {}

## Boarders cut one crate out of a ship with its shields down.
func _steal(dt: float):
	var ev := _ev()
	if ev.crew != "boarders" or ev.get("stolen", false):
		return
	var thief := {}
	if g.pilot.shield("f") + g.pilot.shield("r") < g.pilot.shield_max() * 0.2:
		for o in te.pirates_left():
			if not int(o.id) in [int(ev.ships[0]), int(ev.snare)] and not o.get("flee", false) and (o.p as Vector2).distance_to(g.S.player) < STEAL_R:
				thief = o
				break
	ev.steal = float(ev.steal) + dt if not thief.is_empty() else 0.0
	if float(ev.steal) < STEAL_T:
		return
	var lots: Array = g.hold.lots().filter(func(l): return not str(l.id).begins_with("job:"))
	ev.stolen = true
	if lots.is_empty():
		return
	var l: Dictionary = _pick(lots)
	var n := mini(STEAL_N, int(l.units))
	g.hold._add_open(str(l.id), -n)
	thief.items = {str(l.id): n}
	g.tactics.run(thief, "STEALING")
	say("steal", true)
	g.combat.alert("They cut %d %s out of your hold! Stop that ship to get it back" % [n, str(g.hold.item_info(str(l.id)).name)], RED, false)

# ------------------------------------------------------------------- the end

func grudge(how: String):
	if hunting():
		if not te.st().debt.is_empty():
			te.st().debt.at = float(te.st().clock)        # they try again later
		return
	if te.ev.has("boss"):
		return              # they keep their own appointments
	te.st().grudge = {"who": str(te.ev.who), "crew": str(te.ev.crew), "how": how}

## You got out: by a hop, a jump, or on engines alone.
func away(text: String):
	if not te.ev.has("cap_out") and str(te.ev.stage) != "bait":
		grudge("ran")
		say("away", true)
	te.st().escaped = int(te.st().escaped) + 1
	depart()
	te.finish("escaped", 0.0, text)

## Whoever is left turns away and jumps out over the next few seconds.
func depart():
	var i := 0
	for o in te.pirates_left():
		o.parley = true
		o.aggro = false
		o.erase("flee")
		o.leave_a = ((o.p as Vector2) - (g.S.player as Vector2)).angle()
		out.append({"wi": int(te.ev.wi), "s": o, "t": 1.4 + 0.5 * i})
		i += 1

## One ship (a trader you saved) turns away and jumps out after `t` seconds.
func send_off(o: Dictionary, t: float, wi := -1):
	o.parley = true
	o.erase("scripted")
	o.leave_a = ((o.p as Vector2) - (g.S.player as Vector2)).angle()
	out.append({"wi": wi if wi >= 0 else int(te.ev.wi), "s": o, "t": t})

func step_out(dt: float):
	for e in out.duplicate():
		e.t = float(e.t) - dt
		if float(e.t) > 0.0 and int(e.wi) == int(g.S.current):
			continue
		out.erase(e)
		if int(e.wi) >= g.S.worlds.size():
			continue
		var ws: Array = g.S.worlds[int(e.wi)].get("warships", [])
		if ws.has(e.s):
			ws.erase(e.s)
			if int(e.wi) == int(g.S.current):
				g.lightspeed._mark(e.s.p, float(e.s.leave_a), RED, 0.7)

func clear():
	out.clear()

func draw(dr, lw: float, pulse: float):
	var ev := _ev()
	for o in te.pirates_left():
		var tag := ""
		if int(o.id) == int(ev.ships[0]):
			tag = "CAPTAIN " + str(o.ace).to_upper()
		elif int(o.id) == int(ev.snare):
			tag = "SNARE SHIP"
		elif o.get("flee", false) and not (o.get("items", {}) as Dictionary).is_empty():
			tag = "YOUR CARGO"
		dr.ci.draw_arc(o.p, 26.0, 0, TAU, 16, Color(RED, (0.4 if tag == "" else 0.6) + 0.4 * pulse), lw * (1.0 if tag == "" else 1.6))
		if tag != "":
			dr.label((o.p as Vector2) + Vector2(0, -42), tag, RED, 9)
