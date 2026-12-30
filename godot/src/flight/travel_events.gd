extends RefCounted
## Travel events (v0.26, issue #105): things happen while you travel.
##
## An event director rolls an event now and then when you arrive from a trip
## (lightspeed inside a system, a jump between systems) and on long cruises
## through open space (v0.68: and on lightspeed hops inside a planet's space,
## where an ambush interdicts the hop partway; lightspeed.gd). Events turn
## up ahead of you along your route. What it rolls depends on the security
## of the space:
##  * Core: mostly distress calls and drifting derelicts.
##  * Frontier: pirate ambushes become common.
##  * Outer Rim: dangerous ambushes and meteor storms.
##
## Events. Only an ambush stops you. The rest are signals: a voice on the
## radio, one quiet line with the time left (event_prompt.gd) and a mark on the
## radar. Nothing waits for an answer, and doing nothing costs nothing.
##  * Distress call (calls.gd, `calls`): a pilot running out of air, a trader
##    under fire, a ship whose reactor is going, or pirates faking one.
##  * Dead ship ("derelict", also calls.gd): a call nobody answers. Dock and
##    find out what happened aboard (stations/dead_ship.gd).
##  * Pirate ambush (ambush.gd, `amb`): a snare ship drops you out of travel
##    and a crew sized by the security level and your ship's tier jumps in.
##    Fight for a bounty (pilot.site_bounty), pay the captain's toll, dump
##    cargo as bait, or break the snare and jump.
##  * Meteor storm: only over an asteroid field, never the one you are at or
##    bound for. It is forecast FORECAST seconds ahead. Inside, it hits ships
##    and blinds the scanner, and rich ore comes down with it (STORM_DROP).
##
## An event waits while you are busy (busy(): a fight, a hop, or an accepted
## job close by) and lapses if you stay busy. A course set for a signal gives
## your old one back when it is over.
##
## Rate limits: one event at a time, a cooldown measured in travel time
## (seconds flown in open space plus a credit per trip), a minimum number of
## trips between events, and never in the opening minutes of a new game,
## during the guided tutorial or while docked. A rolled event waits until
## you are out of the dock zone.
##
## State: S.travel_events (store: the director's clock, cooldown and
## counters). The event in progress is runtime only: its ships and wreck are
## flagged "tev" and are cleared on load, and the event ends when you dock or
## leave the planet.

const Ambush := preload("res://src/flight/ambush.gd")
const Calls := preload("res://src/flight/calls.gd")
const Trader := preload("res://src/flight/trader.gd")

var g
var amb                           # the pirate ambush (ambush.gd)
var trader                        # traders parked by stations (trader.gd), on their own clock
var calls                         # distress calls and dead ships (calls.gd)
var store_key := "travel_events"

const KINDS := ["distress", "ambush", "derelict", "storm"]
const NAMES := {"distress": "Distress call", "ambush": "Pirate ambush", "derelict": "Dead ship", "storm": "Meteor storm"}
const COLORS := {"distress": Color("#ff8a7a"), "ambush": Color("#ff5a4a"), "derelict": Color("#8fe07a"), "storm": Color("#ffb347")}
## Event table: relative weights per security level.
const TABLE := {
	"core":     {"distress": 64, "derelict": 18, "ambush": 10, "storm": 8},
	"frontier": {"distress": 40, "derelict": 18, "ambush": 30, "storm": 12},
	"outer":    {"distress": 24, "derelict": 18, "ambush": 40, "storm": 18},
}
## Chance that an eligible trip rolls an event at all.
const TRIP_CHANCE := {"core": 0.2, "frontier": 0.4, "outer": 0.55}
const CRUISE_SHARE := 0.5          # a cruise leg rolls at half the trip chance
## Rate limits.
const COOLDOWN := 240.0            # travel seconds between events (4 minutes)
const MIN_TRIPS := 3               # trips (or cruise legs) between events
const TRIP_CREDIT := {"lightspeed": 45.0, "jump": 90.0, "cruise": 0.0, "hop": 30.0}
const HOP_SHARE := 0.6             # a lightspeed hop inside a planet's space rolls at this share (v0.68)
const GRACE := 600.0               # no events in a new game's first 10 minutes
const TUTORIAL_GRACE := 1800.0     # ...or while the tutorial runs, up to 30 minutes
const FIRST_SAFE := 1800.0         # no ambushes from the tutorial to your first finished job, for this much travel at most
const CRUISE_LEG := 120.0          # seconds of fast flight far out that count as a trip
const CRUISE_SPEED := 0.5          # share of top speed that counts as cruising
const CRUISE_CLEAR := 2500.0       # how far from the station a cruise counts (v0.68: bigger space)
const CRUISE_FAST := 1.5           # seconds at cruise (ship.gd) count this much toward a leg
## Event timings.
const PENDING_MAX := 180.0         # a rolled event lapses if you stay at the station this long
const START_DELAY := 3.0           # seconds after leaving the dock zone
const DOCK_CLEAR := 1500.0         # events start this far from the station (v0.68: bigger space)
const PROMPT_TIME := 20.0          # seconds to answer the pirates
const OFFER_T := 14.0              # seconds a signal's line shows its keys (then it shrinks; the mark stays)
const JOB_R := 3500.0              # an accepted job's mark this close: you are working
const EVENT_MAX := {"distress": 300.0, "ambush": 300.0, "storm": 80.0}
## Distress calls.
const RESCUE_REP := 3.0            # Concord standing for answering a real call
## Ambushes.
const GROUP := {"core": 2, "frontier": 3, "outer": 4}   # an ambush needs two: a captain and the snare ship
const GROUP_MAX := 6
const MIX := {"core": ["fighter", "gunship", "fighter"], "frontier": ["fighter", "gunship", "corvette", "fighter"],
	"outer": ["gunship", "corvette", "frigate", "fighter", "corvette", "destroyer"]}
const BOUNTY_SHARE := 0.75         # of pilot.site_bounty() for clearing an ambush
const HUNT_SHARE := 0.4            # with a hunter after you: chance another event is them instead
const BREAK_RANGE := 2400.0        # fly this far from every raider to break contact
const DERELICT_BP := 0.35          # blueprint chance for a dead ship's whole story
## Meteor storms.
const FORECAST := 100.0            # seconds from the warning to the first rock
const STORM_CLEAR := 3200.0        # it picks a field this far from you and your course
const STORM_DROP := 13.0           # seconds between rich rocks coming down
const STORM_R := 1100.0
const STORM_TICK := 1.2
const STORM_HIT := {"core": 0.12, "frontier": 0.22, "outer": 0.3}   # strike chance per tick inside
const STORM_DMG := 0.025           # share of max hull per strike

var rng := RandomNumberGenerator.new()
var auto := true                  # roll on travel (off in the smoke tests unless a test turns it on)
var ev := {}                      # the event in progress (runtime)
var last_result := {}             # {kind, outcome, credits} of the last finished event
var bound = null                  # the S this runtime state belongs to
var tick := 0.0

func _init(game):
	g = game
	if g.smoke:
		rng.seed = 26105
	else:
		rng.randomize()      # not the same run of events every time you start the game
	auto = not g.smoke
	amb = Ambush.new(g, self)
	calls = Calls.new(g, self)
	trader = Trader.new(g, self)

func connect_bus():
	g.bus.location_entered.connect(_on_enter)
	g.bus.ship_destroyed.connect(_on_destroyed)
	g.bus.crime.connect(amb.owe)
	g.bus.contract.connect(_on_contract)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"clock": 0.0, "last": -COOLDOWN, "since": MIN_TRIPS, "rolls": 0, "fired": 0, "cruise": 0.0,
		"by_kind": {}, "rescues": 0, "won": 0, "escaped": 0, "traps": 0, "storms": 0, "derelicts": 0, "earned": 0.0, "paid": 0, "grudge": {}, "debt": {}, "trader": {}, "safe": {}}

## Loading a save: whatever an event had spawned is cleared (the event
## itself was runtime only and is gone).
func store_migrate(s: Dictionary, _from_version: int):
	for w in s.get("worlds", []):
		if not w is Dictionary:
			continue
		for list_key in ["warships", "wrecks"]:
			var list = w.get(list_key)
			if list is Array:
				for o in list.duplicate():
					if o is Dictionary and o.get("tev", false):
						list.erase(o)

func st() -> Dictionary:
	return g.stores.section(self)

## A new or loaded game replaces S: the runtime event belongs to the old one.
func _sync():
	if not is_same(bound, g.S):
		bound = g.S
		ev = {}
		tick = 0.0
		amb.clear()
		trader.clear()

# --------------------------------------------------------------- the table

func weights(sec: String) -> Dictionary:
	return TABLE.get(sec, TABLE.frontier)

## Weighted pick from the table; r in [0, 1).
func pick(sec: String, r: float) -> String:
	var w := weights(sec)
	var total := 0
	for k in w:
		total += int(w[k])
	var x := r * float(total)
	for k in KINDS:
		x -= float(w.get(k, 0))
		if x < 0.0:
			return k
	return "distress"

## Weight share of a kind at a security level (0..1).
func share(sec: String, kind: String) -> float:
	var w := weights(sec)
	var total := 0.0
	for k in w:
		total += float(w[k])
	return float(w.get(kind, 0)) / maxf(1.0, total)

# ------------------------------------------------------------ the director

func docked() -> bool:
	if g.fuel.at_station():
		return true
	if g.get("scenes") != null and g.scenes.in_mode():
		return true
	# v0.29: on the ground at a landing site, or flying a descent / ascent
	if g.get("landing") != null and (g.landing.landed() or g.landing.busy()):
		return true
	if g.get("exchange") != null and g.exchange.inside():
		return true
	return false

## Why no event can roll right now ("" = one can). Docking is checked when
## the event starts, not here: you arrive from a trip at the station.
func lock() -> String:
	_sync()
	var play := float(g.S.get("play_time", 0.0))
	if play < GRACE:
		return "new game"
	if g.get("guided") != null and g.guided.active() and play < TUTORIAL_GRACE:
		return "tutorial"
	if not g.first_ship.has("guns"):
		return "no guns"
	if not ev.is_empty():
		return "event in progress"
	if g.pilot.claim_pending() or g.combat.flag_down():
		return "no ship"
	if g.get("law") != null and g.law.in_prison():
		return "prison"
	var s := st()
	if float(s.clock) - float(s.last) < COOLDOWN:
		return "cooldown"
	if int(s.since) < MIN_TRIPS:
		return "too soon"
	return ""

## The tutorial is over (guided_start.gd): nobody ambushes you until you have
## finished a job of your own. Ambushes that belong to a job still come.
func start_safe():
	st().safe = {"done": int(g.S.contracts.get("done", 0)), "until": float(st().clock) + FIRST_SAFE}

## On the way to, or busy with, the first job after the tutorial.
func first_trip() -> bool:
	var s := st()
	var f: Dictionary = s.get("safe", {})
	if f.is_empty():
		return false
	if int(g.S.contracts.get("done", 0)) > int(f.done) or float(s.clock) > float(f.until):
		s.safe = {}
		return false
	return true

## Work that isn't on the contract board (on foot, hauls, rescues) counts too.
func _on_contract(info: Dictionary):
	if str(info.get("state", "")) == "done":
		st().safe = {}

func cooldown_left() -> float:
	var s := st()
	return maxf(0.0, COOLDOWN - (float(s.clock) - float(s.last)))

## One trip (or cruise leg) finished: count it, credit its travel time and
## maybe roll an event. Returns the kind rolled or "".
func roll_trip(sec: String, how: String) -> String:
	var s := st()
	s.clock = float(s.clock) + float(TRIP_CREDIT.get(how, 0.0))
	s.rolls = int(s.rolls) + 1
	s.since = int(s.since) + 1
	if lock() != "":
		return ""
	var chance: float = TRIP_CHANCE.get(sec, 0.3) * (CRUISE_SHARE if how == "cruise" else (HOP_SHARE if how == "hop" else 1.0))
	if rng.randf() >= chance:
		return ""
	var kind := pick(sec, rng.randf())
	if kind != "ambush" and amb.hunted() and rng.randf() < HUNT_SHARE:
		kind = "ambush"          # somebody you wronged has found you
	if kind == "ambush" and (first_trip() or g.holds.guarded(int(g.db.system_of(int(g.S.current)))) and rng.randf() < g.holds.SAFER):
		return ""
	count(kind)
	return kind

## An event is on its way: start the gap to the next one.
func count(kind: String):
	var s := st()
	s.last = float(s.clock)
	s.since = 0
	s.fired = int(s.fired) + 1
	s.by_kind[kind] = int(s.by_kind.get(kind, 0)) + 1

## Pirates after the freight in your hold (merchant.gd step_interdict): an
## ambush under the same limits as the rest. False when it is too soon.
func freight_ambush() -> bool:
	if lock() != "" or first_trip() or g.dilemmas.truce(g.db.system_of(int(g.S.current))):
		return false
	count("ambush")
	queue("ambush", int(g.S.current))
	ev.freight = true
	ev.wait = START_DELAY
	return true

func _on_enter(info: Dictionary):
	var how := str(info.get("how", ""))
	if not auto or not how in ["lightspeed", "jump"]:
		return
	var wi := int(info.get("wi", g.S.current))
	var kind := _spared(roll_trip(_danger(wi), how), wi)
	if kind != "":
		queue(kind, wi)

## A lightspeed hop inside a planet's space (lightspeed.gd) departs: roll
## for it. An ambush interdicts the hop (lightspeed.gd queues it where you
## drop out); anything else is queued to meet you at the far end.
func roll_hop(wi: int) -> String:
	if not auto:
		return ""
	var kind := _spared(roll_trip(_danger(wi), "hop"), wi)
	if kind != "" and kind != "ambush":
		queue(kind, wi)
		ev.wait = START_DELAY
	return kind

## A gang you let go leaves you alone in its system for a while (dilemmas.gd).
func _spared(kind: String, wi: int) -> String:
	return "" if kind == "ambush" and (g.dilemmas.truce(g.db.system_of(wi)) or on_job(wi) or g.bonds.deeds.warned()) else kind

## An accepted job is close by, or at the far end of this hop: you are working.
func on_job(wi: int) -> bool:
	for o in g.S.contracts.active:
		var t: Dictionary = g.jobs.target(o)
		if int(t.get("planet", -1)) != wi:
			continue
		if (t.p as Vector2).distance_to(g.S.player) < JOB_R or (g.lightspeed.busy() and (t.p as Vector2).distance_to(g.lightspeed.to) < JOB_R):
			return true
	return false

## Not now: what is on its way waits.
func busy() -> bool:
	if g.pilot.engaged() or g.lightspeed.busy():
		return true
	return not ev.is_empty() and str(ev.kind) != "ambush" and on_job(int(ev.wi))

func _on_destroyed(info: Dictionary):
	if str(info.get("who", "")) == "player" and not ev.is_empty():
		finish("lost", 0.0, "Your ship went down: the %s is over" % str(NAMES.get(ev.kind, "event")).to_lower())

## Queue an event at a planet: it starts once you are clear of the station.
func queue(kind: String, wi: int):
	_sync()
	ev = {"kind": kind, "wi": wi, "sec": _danger(wi), "stage": "pending", "t": 0.0, "p": Vector2.ZERO}

## Task 6.3: trouble is rolled by the danger to you (your standing and
## record), not the system's own security.
func _danger(wi: int) -> String:
	return g.authority.danger_key_of_planet(wi) if g.get("authority") != null else g.universe.security_of_planet(wi)

# --------------------------------------------------------------- stepping

func step(dt: float):
	_sync()
	var s := st()
	var dock := docked()
	if not dock and not g.combat.flag_down():
		s.clock = float(s.clock) + dt
		_cruise(dt)
	amb.step_out(dt)
	if auto:
		trader.step(dt)
	if ev.is_empty():
		return
	if str(ev.get("call", "")) == "dead" and not g.boarding.aboard.is_empty():
		return             # you are aboard: dead_ship.gd keeps the time
	if int(g.S.current) != int(ev.wi):
		if str(ev.stage) == "pending":
			# the jump that rolled it may still be in its tunnel
			ev.t = float(ev.t) + dt
			if float(ev.t) > PENDING_MAX:
				ev = {}
		elif amb.on():
			amb.away("You jumped clear of the ambush")
		else:
			finish("left", 0.0, "")
		return
	ev.t = float(ev.t) + dt
	if str(ev.stage) == "pending":
		if float(ev.t) > PENDING_MAX:
			ev = {}        # you stayed at the station: the moment passed
			return
		if dock or busy():
			ev.wait = 0.0
			return
		ev.wait = float(ev.get("wait", 0.0)) + dt
		if float(ev.wait) >= START_DELAY and g.fuel.pump_dist() > DOCK_CLEAR:
			start()
		return
	if dock:
		finish("docked", 0.0, "Docked: the ambush is left behind" if amb.on() else "")
		return
	if str(ev.stage) == "prompt" and float(ev.t) > PROMPT_TIME:
		answer(true)       # the pirates stop waiting
		if ev.is_empty():
			return
	tick += dt
	match str(ev.kind):
		"distress", "derelict": calls.step(dt)
		"ambush": _step_ambush(dt)
		"storm": _step_storm(dt)
	if not ev.is_empty() and str(ev.stage) in ["active", "fight"] and str(ev.kind) != "storm" and float(ev.t) > float(EVENT_MAX[ev.kind]):
		_timeout()

## Long flights through open space count as trips too.
func _cruise(dt: float):
	var s := st()
	var top := float(g.ship.st.get("top", 200.0))
	var fast := (g.S.velocity as Vector2).length() > top * CRUISE_SPEED
	if fast and g.fuel.pump_dist() > CRUISE_CLEAR:
		# v0.68: cruise covers five times the ground, so it counts for more
		s.cruise = float(s.cruise) + dt * (CRUISE_FAST if g.ship.cruising() else 1.0)
		if float(s.cruise) >= CRUISE_LEG:
			s.cruise = 0.0
			if auto:
				var kind := roll_trip(_danger(int(g.S.current)), "cruise")
				if kind != "":
					queue(kind, int(g.S.current))
					ev.wait = START_DELAY

# ------------------------------------------------------------ event start

## A spot `dmin`..`dmax` from the player, inside the flight border and well
## away from the station.
func spot(dmin: float, dmax: float) -> Vector2:
	var from: Vector2 = g.S.player
	var bc: Vector2 = g.ship.border_centre()
	var lim: float = g.ship.border() - 250.0
	var station: Vector2 = g.fuel.pump().p
	# v0.68: events turn up along your route, ahead of where you fly
	var v: Vector2 = g.S.velocity
	var ahead := v.length() > 60.0
	var best := from + Vector2.from_angle(rng.randf() * TAU) * dmin
	for i in range(12):
		var ang := v.angle() + rng.randf_range(-0.7, 0.7) if ahead and i < 8 else rng.randf() * TAU
		var p := from + Vector2.from_angle(ang) * rng.randf_range(dmin, dmax)
		if p.distance_to(bc) < lim and p.distance_to(station) > 900.0:
			return p.round()
	return best.round()

func start():
	ev.t = 0.0
	match str(ev.kind):
		"distress", "derelict":
			calls.begin(str(ev.get("call", "")))
		"ambush":
			ev.stage = "prompt"
			ev.p = g.S.player
			_cue("alert")
			amb.begin()
		"storm":
			var at = storm_spot()
			if at == null:
				ev = {}          # no field here but yours
				return
			ev.stage = "call"
			ev.p = at
			ev.r = STORM_R
			_cue("notify")
			g.comms.say("Belt Watch", "TRAFFIC ADVISORY", "Meteors on the scope. Clear %s, or stay and get rich." % field_name(), COLORS.storm)

## The asteroid field a storm heads for: the nearest that is neither where you
## are nor where you are going. null when there is none.
func storm_spot():
	var best = null
	for f in g.lightspeed.fields(int(ev.wi)):
		var d: float = (f as Vector2).distance_to(g.S.player)
		if d < STORM_CLEAR or (g.waypoint != null and (f as Vector2).distance_to(g.waypoint) < STORM_CLEAR):
			continue
		if best == null or d < (best as Vector2).distance_to(g.S.player):
			best = f
	return best

func field_name() -> String:
	var i: int = g.lightspeed.fields(int(ev.wi)).find(ev.p)
	return "Belt field %d" % (i + 1) if i >= 0 else "the belt"

func _cue(name: String):
	if g.audio != null and not g.smoke:
		g.audio.play(name, Vector2.ZERO)

## A group of raiders round `at`, sized by the security level and the tier
## of your ship.
func group_size(sec: String) -> int:
	var tier := int(g.db.hull(int(g.S.hull_id)).get("tier", 1))
	var n: int = int(GROUP.get(sec, 3)) + (1 if tier >= 3 else 0) + (1 if tier >= 4 else 0)
	return mini(n, GROUP_MAX)

func spawn_pirates(wi: int, at: Vector2, r: float, sec: String) -> Array:
	var n := group_size(sec)
	var mix: Array = MIX.get(sec, MIX.frontier)
	var a := rng.randf() * TAU
	var ids: Array = []
	for i in range(n):
		var p: Vector2 = at + Vector2.from_angle(a + TAU * i / float(n)) * r
		var o: Dictionary = g.combat.spawn_pirate(wi, str(mix[i % mix.size()]), p)
		o.aggro = true
		o.ambush = true
		o.home = p
		o.tev = true
		ids.append(int(o.id))
	return ids

func pirates_left() -> Array:
	var out: Array = []
	var w: Dictionary = g.S.worlds[int(ev.wi)]
	for o in w.get("warships", []):
		if o.get("tev", false) and float(o.hp) > 0.0 and not o.get("disabled", false) and int(o.id) in ev.get("ships", []):
			out.append(o)
	return out

# ------------------------------------------------------------ the prompt

## What the HUD shows: {} for nothing. An ambush asks on the comms card:
## {title, body, yes, no, col, left (seconds to answer, -1 = no buttons)}.
## A signal is one quiet line: {quiet, title, body, col, clock (seconds left),
## offer (still showing its keys)}.
func prompt() -> Dictionary:
	_sync()
	if ev.is_empty() or str(ev.stage) == "pending":
		return {}
	var kind := str(ev.kind)
	var out := {"title": str(NAMES[kind]).to_upper(), "col": COLORS[kind], "left": -1.0, "yes": "", "no": "", "body": ""}
	if kind == "ambush":
		if str(ev.stage) == "prompt":
			out.left = maxf(0.0, PROMPT_TIME - float(ev.t))
		amb.prompt(out)
		return out
	out.offer = offering()
	if kind == "storm":
		out.quiet = true
		var d := int((g.S.player as Vector2).distance_to(ev.p))
		if str(ev.stage) == "call":
			out.clock = maxf(0.0, FORECAST - float(ev.t))
			out.body = "meteors hit %s soon  ·  %s" % [field_name(), calls._far(d)]
		else:
			out.clock = maxf(0.0, float(EVENT_MAX.storm) - float(ev.t))
			out.body = "inside: rich ore coming down, scanner blind" if inside_storm() else "over %s  ·  %s" % [field_name(), calls._far(d)]
	else:
		calls.prompt(out)
	return out

## A signal you have neither taken nor turned down, still fresh.
func offering() -> bool:
	return not ev.is_empty() and str(ev.stage) == "call" and not ev.has("course") and float(ev.t) < OFFER_T

## You set a course for it, or flew over.
func went() -> bool:
	return ev.has("course") or (ev.has("p") and (g.S.player as Vector2).distance_to(ev.p) < 900.0)

## Answer: a signal's yes sets a course and its no takes the line away; to
## the pirates, yes fights and no pays.
func answer(yes: bool) -> bool:
	_sync()
	if ev.is_empty():
		return false
	if str(ev.kind) == "ambush":
		if str(ev.stage) != "prompt":
			return false
		if yes or float(ev.toll) <= 0.0:
			amb.fight("fight")
		else:
			amb.pay()
		return true
	if not offering():
		return false
	if not yes:
		finish("ignored", 0.0, "")
		return true
	ev.course = {"to": g.waypoint, "auto": g.ship.autopilot}
	g.waypoint = ev.p
	g.ship.autopilot = true
	return true

## The course you were on before a signal, back again.
func _give_back():
	if not ev.has("course"):
		return
	var c: Dictionary = ev.course
	if g.waypoint != null and (g.waypoint as Vector2).distance_to(ev.p) > 1.0:
		return               # you have set another since
	g.waypoint = c.to
	g.ship.autopilot = bool(c.auto) and c.to != null and not docked()

## The third answer: throw cargo to the pirates.
func answer_alt() -> bool:
	_sync()
	return amb.on() and amb.dump()

# -------------------------------------------------------------- the events

## The call was bait: raiders come out from behind it.
func spring():
	st().traps = int(st().traps) + 1
	ev.ships = spawn_pirates(int(ev.wi), ev.p, 380.0, str(ev.sec))
	ev.stage = "fight"
	ev.t = 0.0
	_give_back()
	ev.erase("course")
	_cue("alert")
	g.combat.alert("It's a trap! Raiders were waiting for whoever answered", COLORS.ambush, false)

func _step_ambush(dt: float):
	amb.step(dt)
	if not ev.is_empty() and str(ev.stage) == "active":
		_step_fight()

## A raider fight (an ambush, or a trap behind a beacon).
func _step_fight():
	var left := pirates_left()
	var sec := str(ev.sec)
	var far := left.all(func(o): return (o.p as Vector2).distance_to(g.S.player) >= BREAK_RANGE)
	if not left.is_empty() and far and left.all(func(o): return o.get("flee", false)):
		if amb.on():
			amb.routed()
		_remove_pirates()        # you beat them and the rest ran: that's a win
		left = []
	if left.is_empty():
		var pay := roundf(g.pilot.site_bounty(sec) * BOUNTY_SHARE)
		g.earn(pay)
		st().won = int(st().won) + 1
		st().earned = float(st().earned) + pay
		g.bus.emit_event("contract", {"id": "tev:%d" % int(st().fired), "kind": "bounty", "state": "done", "wi": int(ev.wi), "pay": pay})
		_cue("contract")
		finish("won", pay, "Raiders cleared: +₢%s bounty (strip the wrecks for salvage)" % g.fmt(pay))
		return
	if far and amb.on():
		amb.away("Broke contact: the raiders lost you")
	elif far:
		_remove_pirates()
		st().escaped = int(st().escaped) + 1
		finish("escaped", 0.0, "Broke contact: the raiders lost you")

func inside_storm() -> bool:
	return not ev.is_empty() and str(ev.kind) == "storm" and str(ev.stage) == "active" and int(g.S.current) == int(ev.wi) \
		and (g.S.player as Vector2).distance_to(ev.p) < float(ev.get("r", STORM_R))

## The storm's static blinds the scanner.
func scan_blocked() -> bool:
	_sync()
	return inside_storm()

func _step_storm(dt: float):
	if str(ev.stage) == "call":
		if float(ev.t) >= FORECAST:
			ev.stage = "active"
			ev.t = 0.0
			ev.rocks = 0
			if inside_storm():
				_cue("alert")
		return
	if float(ev.t) >= STORM_DROP * (int(ev.rocks) + 1) and int(ev.rocks) < int(float(EVENT_MAX.storm) / STORM_DROP):
		ev.rocks = int(ev.rocks) + 1
		drop_rock()
	if tick >= STORM_TICK:
		tick = 0.0
		if inside_storm() and rng.randf() < float(STORM_HIT.get(str(ev.sec), 0.2)):
			var at: Vector2 = (g.S.player as Vector2) + Vector2.from_angle(rng.randf() * TAU) * 60.0
			g.combat.hit_player(g.combat.flag_max() * STORM_DMG, "", at)
			g.fx_spark(g.S.player, COLORS.storm, 1.0)
			g.ffx.struck(at)
			g.shake(3.0)
			ev.hits = int(ev.get("hits", 0)) + 1
	if float(ev.t) >= float(EVENT_MAX.storm) - dt * 0.5:
		st().storms = int(st().storms) + (1 if ev.get("rode", false) else 0)
		finish("passed", 0.0, "The meteors have passed: %d rich rocks came down on %s" % [int(ev.rocks), field_name()] if went() else "")
	elif inside_storm():
		ev.rode = true

## A rich rock comes down in the storm: one of the planet's rarer ores.
func drop_rock():
	var wi := int(ev.wi)
	var w: Dictionary = g.S.worlds[wi]
	var res: Array = g.db.planets[wi].resources
	var a: int = g.rocks.roll_type(rng, res)
	var b: int = g.rocks.roll_type(rng, res)
	var t: int = a if g.db.rarity(a) >= g.db.rarity(b) else b
	var size := rng.randf_range(26.0, 40.0)
	var p: Vector2 = (ev.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80.0, float(ev.r) * 0.6)
	var r: Dictionary = g.rocks.add_rock(w, p.round(), size, t, -1, roundi(size / 3.0 + 4.0) * 2, wi, rng, true)
	r.tev_ore = true
	g.rocks.rebuild(wi)
	if wi == int(g.S.current):
		g.ffx.struck(p)

# ------------------------------------------------------------ ending events

func _timeout():
	if str(ev.kind) == "ambush":
		amb.depart()
	else:
		_remove_pirates()
	finish("escaped", 0.0, "The raiders gave up and jumped out")

func _remove_pirates():
	var w: Dictionary = g.S.worlds[int(ev.wi)]
	for o in w.get("warships", []).duplicate():
		if o.get("tev", false) and not o.get("disabled", false) and int(o.id) in ev.get("ships", []):
			w.warships.erase(o)      # one you crippled stays, to board

func _remove_turrets():
	var w: Dictionary = g.S.worlds[int(ev.wi)]
	for o in w.get("warships", []).duplicate():
		if o.get("tev", false) and str(o.cls) == "pdturret":
			w.warships.erase(o)

## End the event in progress: notice (none for ""), result, your old course
## back, and cleanup of anything it spawned that is still about (rescues handed
## to roles.gd and ore stay).
func finish(outcome: String, credits: float, text: String):
	if ev.is_empty():
		return
	var kind := str(ev.kind)
	if outcome in ["docked", "left", "lost"]:
		_remove_pirates()
		_remove_turrets()
	if ev.has("call"):
		calls.clear()
	_give_back()
	last_result = {"kind": kind, "outcome": outcome, "credits": credits, "text": text}
	if text != "":
		g.notify(text, COLORS[kind] if outcome in ["won", "rescue", "salvaged", "passed", "escaped", "paid", "dumped"] else Color("#ffb347"))
	ev = {}

func active() -> bool:
	_sync()
	return not ev.is_empty() and str(ev.stage) != "pending"

# ---------------------------------------------------------------- drawing

func draw(dr, wi: int):
	trader.draw(dr, 1.5 / maxf(0.25, g.zoom))
	if ev.is_empty() or str(ev.stage) == "pending" or int(ev.wi) != wi:
		return
	var kind := str(ev.kind)
	var col: Color = COLORS[kind]
	var lw := 1.5 / maxf(0.25, g.zoom)
	var p: Vector2 = ev.p
	var pulse := 0.5 + 0.5 * sin(g.time * 4.0)
	if kind == "storm":
		var r := float(ev.get("r", STORM_R))
		var on := str(ev.stage) == "active"
		if on:
			dr.ci.draw_circle(p, r, Color(col, 0.03 + 0.015 * pulse))
		dr.ci.draw_arc(p, r, 0, TAU, 72, Color(col, 0.3 if on else 0.15 + 0.2 * pulse), lw * 2.0)
		# falling streaks
		var seed_t := int(g.time * 6.0)
		var srng := RandomNumberGenerator.new()
		for i in range(0 if g.ffx.on() or not on else 26):
			srng.seed = seed_t * 131 + i * 7
			var q := p + Vector2.from_angle(srng.randf() * TAU) * sqrt(srng.randf()) * r
			if dr.visible(q, 40):
				dr.ci.draw_line(q, q + Vector2(-18, 30), Color(1.0, 0.75, 0.45, 0.6), lw)
		dr.label(p + Vector2(0, -r - 14), "METEOR STORM" if on else "METEORS IN %d s" % int(FORECAST - float(ev.t)), col, 10)
	elif kind == "ambush":
		amb.draw(dr, lw, pulse)
		return
	else:
		calls.draw(dr, lw, pulse)
	# a chevron by your ship pointing at a signal you have not turned down
	var me: Vector2 = g.S.player
	if me.distance_to(p) > maxf(500.0, float(ev.get("r", 0.0))):
		var dir := me.direction_to(p)
		var c := me + dir * 70.0
		var side := dir.orthogonal() * 7.0
		dr.ci.draw_polyline(PackedVector2Array([c - dir * 8.0 + side, c, c - dir * 8.0 - side]), Color(col, 0.9), lw * 1.5)

func career_lines() -> Array:
	var s := st()
	return ["Travel events", "Answered calls %d (traps %d)  //  ambushes won %d, escaped %d, tolls paid %d  //  dead ships searched %d  //  storms ridden %d" % [
		int(s.rescues), int(s.traps), int(s.won), int(s.escaped), int(s.get("paid", 0)), int(s.derelicts), int(s.storms)]]
