extends RefCounted
## Calls for help picked up on the radio (travel_events.gd owns the event and
## calls in here as g.travel_events.calls; what is running sits in
## travel_events.ev). They never stop you: a voice, one line under the location
## with the time left, and a mark on the radar. Set a course (comms_yes), fly
## over yourself, or carry on: a call nobody answers just fades out.
##
## Event kind "distress", `call` one of:
##   air    a pilot adrift on suit air. The sooner you get there, the better
##          the rescue pays (roles.gd carries them from there).
##   raid   a trader with pirates on it. Its hull is the clock.
##   core   a ship whose reactor is going. Hold alongside while the crew
##          cross over, then get clear before it blows.
##   fake   pirates. The tell: a call with no ship's registry on it. A dead
##          ship's beacon has none either.
## Event kind "derelict", `call` "dead": a beacon on repeat. The ship is there
## and nobody answers. Dock (careers/boarding.gd) and find out what happened
## (stations/dead_ship.gd) before the hull goes, or strip it from outside.
##
## Stages: "call" (the clock runs), "cross" (core: crew coming over), "blow"
## (core: get clear), "fight" (fake, or a trader you were too late for),
## "there" (dead: found, waiting for you to dock).

const DeadShip := preload("res://src/stations/dead_ship.gd")

var g
var te

const COL := Color("#ff8a7a")
const DEAD_COL := Color("#9fc4d8")
const PICK := {"core": {"air": 45, "raid": 25, "core": 22, "fake": 8}, "frontier": {"air": 30, "raid": 30, "core": 20, "fake": 20},
	"outer": {"air": 22, "raid": 28, "core": 18, "fake": 32}}
const LIMIT := {"air": 100.0, "raid": 95.0, "core": 85.0, "fake": 100.0, "dead": 160.0}
const FAR := Vector2(1500.0, 2300.0)   # how far off they turn up
const NEAR_R := 170.0            # this close, and slow, is alongside
const SLOW := 150.0
const SOON := 0.5                # up to this much more for a pilot reached at once
const CREW_PAY := 1.4            # taking a crew off a failing reactor, times a rescue
const CROSS_T := 6.0             # s alongside for a crew to cross over
const BLOW_T := 9.0              # s to get clear once they have
const BLOW_R := 480.0
const BLOW_HIT := 0.2            # share of max hull
const RAIDERS := {"core": 1, "frontier": 2, "outer": 3}
const RAID_MIX := ["fighter", "gunship", "fighter"]
const SEEN_R := 800.0            # raiders turn on you inside this
const THANKS := {"parts": 10, "meds": 6, "food": 8}
## The class each serves as and its size; careers/casting.gd picks the hull.
const SHIPS := {"air": ["fighter", "S"], "raid": ["frigate", "L"], "core": ["corvette", "M"]}
const DEAD := [["corvette", "M"], ["gunship", "M"], ["frigate", "L"]]
const DEAD_GUN := {"core": 0.0, "frontier": 0.25, "outer": 0.4}   # a turret on the dead ship still works

const NAMES := ["Pale Wren", "Second Helping", "Marigold", "Long Way Home", "Tin Lantern", "Patient Ox", "Sable Finch", "Early Riser",
	"Copper Lullaby", "Nine Pence", "Halfway There", "Good Neighbour", "Drowsy Bee", "Winter Post", "Old Reliable", "Penny Dreadful"]
const LINES := {
	"air": ["Mayday, this is the %s. Engine's dead and I'm on suit air. Anyone out there?", "This is the %s. I have air for a minute and a half and a very bad feeling. Please."],
	"raid": ["This is the %s, pirates on us, shields gone! Anyone with guns, please!", "Mayday, mayday, %s. They're cutting us to pieces out here!"],
	"core": ["This is the %s. Our reactor's running away. We need a ship alongside, now.", "Any ship, this is the %s. The core won't shut down. Come and get us off, then run."],
	"fake": ["Hello? Ship in trouble here. Come quick. Come alone, if you can.", "Help. Engine's broken, nice full hold, nobody hurt. Hurry."],
	"dead": ["...this is the %s. Our position follows. This is the %s. Our position follows...", "Automatic beacon. %s. Crew: no response. Crew: no response."],
}
const WHAT := {"air": "pilot on suit air", "raid": "under attack", "core": "reactor failing", "fake": "ship in trouble", "dead": "nobody answering"}

func _init(game, events):
	g = game
	te = events

func _pick(l: Array):
	return l[te.rng.randi() % l.size()]

func on() -> bool:
	return te.ev.has("call") and str(te.ev.stage) != "pending"

func say(text: String, now := false):
	var by := str(te.ev.name) if not te.ev.has("captain") else str(g.captains.who(int(te.ev.captain)).name)
	g.comms.say("Unknown ship" if te.ev.call == "fake" else by, "DISTRESS CHANNEL", text, col(), true, now)

func col() -> Color:
	return DEAD_COL if str(te.ev.get("call", "")) == "dead" else COL

## The ship that called, or {} once it is gone.
func ship() -> Dictionary:
	return te.amb.ship(int(te.ev.get("ship", -1)))

func left() -> float:
	return maxf(0.0, float(te.ev.limit) - float(te.ev.t))

# --------------------------------------------------------------------- start

func roll(sec: String) -> String:
	var w: Dictionary = PICK.get(sec, PICK.frontier)
	var x: int = te.rng.randi() % 100
	for k in w:
		x -= int(w[k])
		if x < 0:
			return k
	return "air"

## `call` "" rolls one.
func begin(call := ""):
	var ev: Dictionary = te.ev
	var dead := str(ev.kind) == "derelict"
	ev.call = "dead" if dead else (call if call != "" else roll(str(ev.sec)))
	ev.name = _pick(NAMES)
	ev.stage = "call"
	ev.limit = float(LIMIT[ev.call])
	ev.p = te.spot(FAR.x, FAR.y)
	ev.ships = []
	var wi := int(ev.wi)
	if dead:
		var sort: Array = _pick(DEAD)
		var o := _ship(str(sort[0]), g.casting.ship("dead", [str(sort[1])], te.rng.randi()))
		o.disabled = true
		o.goods = {str(_pick(THANKS.keys())): te.rng.randi_range(8, 16)}
		o.ghost = {"story": _pick(DeadShip.STORIES.keys()), "tier": 1 + int(te.amb.TIER.get(str(ev.sec), 1))}
		ev.gun = te.rng.randf() < float(DEAD_GUN[str(ev.sec)])
	elif ev.call != "fake":
		var o := _ship(str(SHIPS[ev.call][0]), g.casting.ship(str(ev.call), [str(SHIPS[ev.call][1])], te.rng.randi()))
		o.disabled = ev.call != "raid"
	if ev.call == "raid":
		var o := ship()
		o.tough = 30.0                  # its hull is a clock (step), not what the guns do to it
		o.hp = g.combat.hp_cap(o)
		var tier := mini(int(te.amb.TIER.get(str(ev.sec), 1)), int(g.pay.flying_rank()))
		var n: int = RAIDERS[str(ev.sec)]
		for i in range(n):
			var r: Dictionary = g.combat.spawn_pirate(wi, str(RAID_MIX[i]), (ev.p as Vector2) + Vector2.from_angle(TAU * i / n) * 210.0)
			g.combat.toughen(r, tier, false)
			r.aggro = true
			r.tev = true
			r.ambush = true
			r.home = ev.p
			r.prey = int(o.id)
			ev.ships.append(int(r.id))
	# somebody you may know (galaxy/captains.gd): their name, their ship
	var who: int = g.captains.caller(wi) if ev.call in ["air", "raid", "core"] else -1
	if who >= 0:
		ev.captain = who
		ev.name = str(g.captains.who(who).ship)
		ship().call = "\"%s\"" % ev.name
		g.captains.on_call(who, ship())
	te._cue("notify")
	var line := str(_pick(LINES[ev.call]))
	say(line.replace("%s", str(ev.name)))

func _ship(cls: String, model: String) -> Dictionary:
	var ev: Dictionary = te.ev
	var o: Dictionary = g.combat.spawn(int(ev.wi), "concord", cls, ev.p)
	o.scripted = true
	o.pact = true                       # nobody's enemy
	o.tev = true
	o.model = model
	o.call = "\"%s\"" % str(ev.name)
	o.a = te.rng.randf() * TAU
	ev.ship = int(o.id)
	return o

# ----------------------------------------------------------------- the line

## The quiet line (event_prompt.gd): title, body, seconds left.
func prompt(out: Dictionary):
	var ev: Dictionary = te.ev
	var d := int((g.S.player as Vector2).distance_to(ev.p))
	var fake: bool = ev.call == "fake"
	out.quiet = true
	out.col = col()
	out.title = "DISTRESS CALL" if fake else str(ev.name).to_upper()
	out.clock = left()
	out.body = "%s  ·  %s" % [WHAT[ev.call], _far(d)]
	if fake or ev.call == "dead":
		out.body += "  ·  no registry"
	match str(ev.stage):
		"call":
			if ev.call == "raid":
				out.body = "%s  ·  hull %d%%  ·  %s" % [WHAT.raid, int(100.0 * left() / float(ev.limit)), _far(d)]
			if ev.call == "core" and d < NEAR_R * 2.0:
				out.body = "reactor failing  ·  slow down alongside to take the crew off"
		"cross":
			out.body = "crew crossing over  ·  %d%%  ·  hold it steady" % int(100.0 * float(ev.cross) / CROSS_T)
		"blow":
			out.clock = maxf(0.0, BLOW_T - float(ev.t))
			out.body = "crew aboard: get %d m clear" % int(BLOW_R)
		"fight":
			out.erase("clock")
			out.body = "%d raider%s left" % [te.pirates_left().size(), "" if te.pirates_left().size() == 1 else "s"]
		"there":
			out.body = "no lights, no answer  ·  %s" % ("fly alongside to dock" if d > 90 else "slow down to dock")

func _far(d: int) -> String:
	return "%d m" % d if d < 1000 else "%.1f km" % (d / 1000.0)

# ----------------------------------------------------------------- stepping

func step(dt: float):
	var ev: Dictionary = te.ev
	if str(ev.stage) == "fight":
		te._step_fight()
		return
	var d := (g.S.player as Vector2).distance_to(ev.p)
	var slow: bool = (g.S.velocity as Vector2).length() < SLOW
	match str(ev.call):
		"air":
			if d < NEAR_R and slow:
				_rescue(1.0 + SOON * left() / float(ev.limit), false)
				return
		"raid":
			if _raid(d):
				return
		"core":
			if _core(dt, d, slow):
				return
		"fake":
			if d < NEAR_R:
				te.spring()
				return
		"dead":
			_dead(d)
	if not te.ev.is_empty() and float(ev.t) >= float(ev.limit):
		_too_late(d)

## Survivors: roles.gd takes it from here. `aboard`: already across.
func _rescue(mult: float, aboard: bool):
	var ev: Dictionary = te.ev
	var n: int = te.rng.randi_range(2, 4) if aboard else 1
	var r: Dictionary = g.roles.add_call(int(ev.wi), (ev.p as Vector2) + Vector2(0, 30), n, false)
	r.guarded = true
	r.pay = roundf(float(r.pay) * mult)
	if aboard:
		r.aboard = true
		r.med = g.roles.has_medbay()
	g.factions.change("concord", te.RESCUE_REP, "answered a distress call")
	_remember("rescued")
	ship().erase("captain")             # they are off it
	te.st().rescues = int(te.st().rescues) + 1
	if aboard:
		return
	say("I see you! Oh, I see you. Coming over.", true)
	_let_go()
	te.finish("rescue", 0.0, "Pilot found: %s CR when you next dock" % g.fmt(float(r.pay)))

## The captain who called won't forget it.
func _remember(what: String):
	if te.ev.has("captain"):
		g.captains.deed(int(te.ev.captain), what)

## You have shot at it.
func _hit(o: Dictionary) -> bool:
	return float(o.hp) < g.combat.hp_cap(o) or float(o.sh) < g.combat.sh_cap(o)

## A trader with pirates on it. True when it is over.
func _raid(d: float) -> bool:
	var ev: Dictionary = te.ev
	var o := ship()
	var foes: Array = te.pirates_left()
	if o.is_empty():
		te._remove_pirates()
		te.finish("lost", 0.0, "")
		return true
	if foes.is_empty():
		var pay := roundf(g.pilot.site_bounty(str(ev.sec)) * te.BOUNTY_SHARE * float(ev.ships.size()) / float(te.GROUP[str(ev.sec)]))
		g.earn(pay)
		var k := str(_pick(THANKS.keys()))
		g.haul.spill(int(ev.wi), (o.p as Vector2) + Vector2(0, 60), {"goods:" + k: int(THANKS[k])}, false)
		g.factions.change("concord", te.RESCUE_REP, "answered a distress call")
		var s: Dictionary = te.st()
		s.rescues = int(s.rescues) + 1
		s.won = int(s.won) + 1
		s.earned = float(s.earned) + pay
		_remember("saved")
		say("You beautiful thing! Take those crates, they're yours.", true)
		te._cue("contract")
		te.amb.send_off(o, 6.0)
		te.finish("won", pay, "The %s is safe: +%s CR, and they left you cargo" % [ev.name, g.fmt(pay)])
		return true
	o.hp = maxf(1.0, g.combat.hp_cap(o) * left() / float(ev.limit))
	for r in foes:
		if r.has("prey") and (d < SEEN_R or _hit(r)) and r != foes[0]:
			r.erase("prey")               # one keeps at the trader, the rest want you
	if foes[0].has("prey") and foes.size() == 1 and (d < SEEN_R * 0.6 or _hit(foes[0])):
		foes[0].erase("prey")
	if d < SEEN_R and not ev.get("seen", false):
		ev.seen = true
		say("Somebody's here! Get them off us!", true)
	return false

## Take the crew off a ship about to blow. True when it is over.
func _core(dt: float, d: float, slow: bool) -> bool:
	var ev: Dictionary = te.ev
	if str(ev.stage) == "blow":
		if float(ev.t) >= BLOW_T:
			_blow(d)
			return true
		return false
	var by := d < NEAR_R and slow
	if by and str(ev.stage) == "call":
		ev.stage = "cross"
		ev.cross = float(ev.get("cross", 0.0))
		say("Hold it there. We're coming across!", true)
	elif not by and str(ev.stage) == "cross":
		ev.stage = "call"                 # you drifted off: they wait where they are
	if str(ev.stage) == "cross":
		ev.cross = float(ev.cross) + dt
		if float(ev.cross) >= CROSS_T:
			_rescue(CREW_PAY, true)
			ev.stage = "blow"
			ev.t = 0.0
			ev.limit = BLOW_T
			say("That's everyone. Go, go, go!", true)
			te._cue("alert")
	return false

func _blow(d: float):
	var ev: Dictionary = te.ev
	var saved := str(ev.stage) == "blow"
	var o := ship()
	if not o.is_empty():
		o.erase("goods")
		g.combat.destroy(int(ev.wi), o)
	if d < BLOW_R and not g.combat.flag_down():
		g.combat.hit_player(minf(g.combat.flag_max() * BLOW_HIT, g.combat.flag_hp() * 0.6), "", ev.p)
		g.shake(6.0)
		if g.get("codex") != null:
			g.codex.on_hazard("reactor")
	if saved:
		te.finish("rescue", 0.0, "Crew safe aboard: dock to set them down and be paid")
	else:
		te.finish("lost", 0.0, "The %s's reactor blew before anyone got there" % ev.name if te.went() else "")

func _dead(d: float):
	var ev: Dictionary = te.ev
	if d < NEAR_R * 2.0 and str(ev.stage) == "call":
		ev.stage = "there"
		ev.t = 0.0
		ev.limit = float(LIMIT.dead)
		if ev.gun:
			var tur: Dictionary = g.combat.spawn_pirate(int(ev.wi), "pdturret", (ev.p as Vector2) + Vector2(0, -60))
			tur.aggro = true
			tur.home = ev.p
			tur.tev = true
			g.combat.alert("A gun on the dead ship still works!", te.COLORS.ambush, false)
			if g.get("codex") != null:
				g.codex.on_hazard("turret")
	var o := ship()
	if o.is_empty() or o.get("looted", false):
		te.st().derelicts = int(te.st().derelicts) + 1
		te.finish("salvaged", 0.0, "")            # stripped from outside: pilot.loot() said what you got

func _too_late(d: float):
	var ev: Dictionary = te.ev
	var o := ship()
	match str(ev.call):
		"core":
			_blow(d)
		"raid":
			if not o.is_empty():
				g.combat.destroy(int(ev.wi), o)
			if d < SEEN_R * 1.5:
				ev.stage = "fight"
				ev.t = 0.0
				for r in te.pirates_left():
					r.erase("prey")
				g.notify("The %s is gone. The raiders have seen you" % ev.name, COL)
			else:
				te._remove_pirates()
				te.finish("lost", 0.0, "The %s went off the air" % ev.name if te.went() else "")
		_:
			var text := "The signal from the %s went dead" % ev.name
			if ev.call == "fake":
				text = "The signal went dead"
			elif te.went():
				_remember("left")
			_let_go()
			te.finish("lost", 0.0, text if te.went() else "")

## The empty ship stays behind as a wreck to strip.
func _let_go():
	var o := ship()
	if o.is_empty():
		return
	var w: Dictionary = g.S.worlds[int(te.ev.wi)]
	w.warships.erase(o)
	if not w.has("wrecks"):
		w.wrecks = []
	w.wrecks.append({"p": o.p, "fac": str(o.fac), "cls": str(o.cls), "t": 0.0, "tev": true})

## Whatever the event put here goes when it ends (travel_events.finish).
func clear():
	var o := ship()
	if not o.is_empty() and not o.has("leave_a"):
		(g.S.worlds[int(te.ev.wi)].warships as Array).erase(o)

## Boarding a dead ship (boarding.gd mission_for): who is aboard, and the story.
func fill(m: Dictionary, o: Dictionary):
	var s: Dictionary = DeadShip.STORIES[str(o.ghost.story)]
	m.foe = str(s.foe) if str(s.foe) != "" else "guard"
	m.tier = int(o.ghost.tier)
	m.outlaw = false
	m.illegal = false
	m.captain_state = "dead"
	m.name = "Aboard the %s" % str(te.ev.name)
	m.dead = {"story": str(o.ghost.story), "name": str(te.ev.name), "tier": int(o.ghost.tier), "left": DeadShip.TIME, "read": []}

## Back from a dead ship (dead_ship.gd): what you learned and what it paid.
func searched(m: Dictionary, died := false):
	if not on() or str(te.ev.call) != "dead":
		return
	var dead: Dictionary = m.dead
	var s: Dictionary = te.st()
	if not died:
		s.derelicts = int(s.derelicts) + 1
	var pay := 0.0
	var text := "You left the %s to the dark" % te.ev.name
	if not died and (dead.read as Array).size() >= DeadShip.LOGS:
		pay = g.pay.job_pay(g.pay.flying_rank(), DeadShip.PAY_MIN)
		g.earn(pay)
		s.earned = float(s.earned) + pay
		g.factions.change("concord", te.RESCUE_REP, "told a crew's families what happened")
		text = "Now somebody knows what happened to the %s: +%s CR for its log" % [te.ev.name, g.fmt(pay)]
		var bp: String = g.salvage.grant_bp() if te.rng.randf() < te.DERELICT_BP else ""
		if bp != "":
			text += ", and a blueprint"
		te._cue("contract")
	var o := ship()
	if not o.is_empty():
		o.disabled = true
		g.combat.destroy(int(te.ev.wi), o)           # the hull was going anyway
	te._remove_turrets()
	te.finish("salvaged", pay, text)

# ------------------------------------------------------------------ drawing

func draw(dr, lw: float, pulse: float):
	var ev: Dictionary = te.ev
	var p: Vector2 = ev.p
	var c := col()
	if str(ev.stage) == "blow":
		dr.ci.draw_arc(p, BLOW_R, 0, TAU, 64, Color("#ff5a4a", 0.35 + 0.4 * pulse), lw * 2.0)
	elif ev.call in ["air", "core", "fake"]:
		dr.ci.draw_arc(p, NEAR_R, 0, TAU, 40, Color(c, 0.2 + 0.3 * pulse), lw)
	if str(ev.stage) == "cross":
		dr.ci.draw_arc(p, NEAR_R * 0.8, -PI / 2, -PI / 2 + TAU * float(ev.cross) / CROSS_T, 40, Color("#8fe07a"), lw * 3.0)
	dr.label(p + Vector2(0, -52), "DISTRESS BEACON" if ev.call == "fake" else str(ev.name).to_upper(), c, 9)
	if ev.call == "raid" or str(ev.stage) == "fight":
		for r in te.pirates_left():
			dr.ci.draw_arc(r.p, 26.0, 0, TAU, 16, Color("#ff5a4a", 0.4 + 0.4 * pulse), lw)
