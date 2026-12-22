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
## Events:
##  * Distress call: a beacon you may answer. A stranded pilot becomes a
##    rescue (roles.gd: fly over them slowly, dock to deliver, paid by the
##    rescue formula, plus Concord standing) or it is a pirate trap.
##  * Pirate ambush: an interdiction drops you out of travel next to a
##    pirate group sized by the security level and your ship's tier. Fight
##    them for a bounty (pilot.site_bounty) or spool the drive and try to
##    escape: the odds come from the hull's speed, stealth and engine power.
##  * Drifting derelict: a wreck to strip on contact (combat.salvage: credits,
##    materials, black boxes, blueprints) with an extra component and a
##    blueprint chance, and a chance of a hazard (a reactor breach or a
##    dormant turret).
##  * Meteor storm: an area that hits ships inside it and blocks the scanner
##    ping. Fly out or ride it through; when it passes it leaves rich ore
##    rocks behind.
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

var g
var store_key := "travel_events"

const KINDS := ["distress", "ambush", "derelict", "storm"]
const NAMES := {"distress": "Distress call", "ambush": "Pirate ambush", "derelict": "Drifting derelict", "storm": "Meteor storm"}
const COLORS := {"distress": Color("#ff8a7a"), "ambush": Color("#ff5a4a"), "derelict": Color("#8fe07a"), "storm": Color("#ffb347")}
## Event table: relative weights per security level.
const TABLE := {
	"core":     {"distress": 46, "derelict": 40, "ambush": 10, "storm": 4},
	"frontier": {"distress": 30, "derelict": 28, "ambush": 30, "storm": 12},
	"outer":    {"distress": 14, "derelict": 20, "ambush": 40, "storm": 26},
}
## Chance that an eligible trip rolls an event at all.
const TRIP_CHANCE := {"core": 0.2, "frontier": 0.3, "outer": 0.4}
const CRUISE_SHARE := 0.5          # a cruise leg rolls at half the trip chance
## Rate limits.
const COOLDOWN := 360.0            # travel seconds between events (6 minutes)
const MIN_TRIPS := 3               # trips (or cruise legs) between events
const TRIP_CREDIT := {"lightspeed": 45.0, "jump": 90.0, "cruise": 0.0, "hop": 30.0}
const HOP_SHARE := 0.6             # a lightspeed hop inside a planet's space rolls at this share (v0.68)
const GRACE := 600.0               # no events in a new game's first 10 minutes
const TUTORIAL_GRACE := 1800.0     # ...or while the tutorial runs, up to 30 minutes
const CRUISE_LEG := 120.0          # seconds of fast flight far out that count as a trip
const CRUISE_SPEED := 0.5          # share of top speed that counts as cruising
const CRUISE_CLEAR := 2500.0       # how far from the station a cruise counts (v0.68: bigger space)
const CRUISE_FAST := 1.5           # seconds at cruise (ship.gd) count this much toward a leg
## Event timings.
const PENDING_MAX := 180.0         # a rolled event lapses if you stay at the station this long
const START_DELAY := 3.0           # seconds after leaving the dock zone
const DOCK_CLEAR := 1500.0         # events start this far from the station (v0.68: bigger space)
const PROMPT_TIME := 20.0          # seconds to answer a prompt
const ARRIVE_R := 160.0            # how close counts as "at" a beacon
const EVENT_MAX := {"distress": 300.0, "ambush": 300.0, "derelict": 600.0, "storm": 80.0}
## Distress calls.
const TRAP := {"core": 0.1, "frontier": 0.25, "outer": 0.45}
const RESCUE_REP := 3.0            # Concord standing for answering a real call
## Ambushes.
const GROUP := {"core": 2, "frontier": 3, "outer": 4}
const GROUP_MAX := 6
const MIX := {"core": ["fighter", "gunship", "fighter"], "frontier": ["fighter", "gunship", "corvette", "fighter"],
	"outer": ["gunship", "corvette", "frigate", "fighter", "corvette", "destroyer"]}
const BOUNTY_SHARE := 0.75         # of pilot.site_bounty() for clearing an ambush
const ESCAPE_BASE := {"core": 0.7, "frontier": 0.55, "outer": 0.4}
const ESCAPE_FUEL := 6.0           # drive fuel burnt by an emergency spool (one lightspeed hop)
const ESCAPE_FAIL_HIT := 0.15      # share of max hull the pirates strike for on a failed spool
const BREAK_RANGE := 2400.0        # fly this far from every raider to break contact
## Derelicts.
const WRECK := {"core": ["gunship", "corvette"], "frontier": ["corvette", "frigate"], "outer": ["frigate", "destroyer"]}
const HAZARD := {"core": 0.15, "frontier": 0.3, "outer": 0.45}
const HAZARD_R := 260.0
const REACTOR_HIT := 0.12          # share of max hull
const DERELICT_BP := 0.35          # extra blueprint chance on top of the wreck's own
## Meteor storms.
const STORM_R := 1100.0
const STORM_TICK := 1.2
const STORM_HIT := {"core": 0.12, "frontier": 0.22, "outer": 0.3}   # strike chance per tick inside
const STORM_DMG := 0.025           # share of max hull per strike
const STORM_ROCKS := Vector2i(4, 6)

var rng := RandomNumberGenerator.new()
var auto := true                  # roll on travel (off in the smoke tests unless a test turns it on)
var ev := {}                      # the event in progress (runtime)
var last_result := {}             # {kind, outcome, credits} of the last finished event
var bound = null                  # the S this runtime state belongs to
var tick := 0.0

func _init(game):
	g = game
	rng.seed = 26105
	auto = not g.smoke

func connect_bus():
	g.bus.location_entered.connect(_on_enter)
	g.bus.ship_destroyed.connect(_on_destroyed)

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"clock": 0.0, "last": -COOLDOWN, "since": MIN_TRIPS, "rolls": 0, "fired": 0, "cruise": 0.0,
		"by_kind": {}, "rescues": 0, "won": 0, "escaped": 0, "traps": 0, "storms": 0, "derelicts": 0, "earned": 0.0}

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
	s.last = float(s.clock)
	s.since = 0
	s.fired = int(s.fired) + 1
	s.by_kind[kind] = int(s.by_kind.get(kind, 0)) + 1
	return kind

func _on_enter(info: Dictionary):
	var how := str(info.get("how", ""))
	if not auto or not how in ["lightspeed", "jump"]:
		return
	var wi := int(info.get("wi", g.S.current))
	var kind := roll_trip(_danger(wi), how)
	if kind != "":
		queue(kind, wi)

## A lightspeed hop inside a planet's space (lightspeed.gd) departs: roll
## for it. An ambush interdicts the hop (lightspeed.gd queues it where you
## drop out); anything else is queued to meet you at the far end.
func roll_hop(wi: int) -> String:
	if not auto:
		return ""
	var kind := roll_trip(_danger(wi), "hop")
	if kind != "" and kind != "ambush":
		queue(kind, wi)
		ev.wait = START_DELAY
	return kind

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
	if ev.is_empty():
		return
	if int(g.S.current) != int(ev.wi):
		if str(ev.stage) == "pending":
			# the jump that rolled it may still be in its tunnel
			ev.t = float(ev.t) + dt
			if float(ev.t) > PENDING_MAX:
				ev = {}
		else:
			finish("left", 0.0, "Out of range: the %s is behind you" % str(NAMES[ev.kind]).to_lower())
		return
	ev.t = float(ev.t) + dt
	if str(ev.stage) == "pending":
		if float(ev.t) > PENDING_MAX:
			ev = {}        # you stayed at the station: the moment passed
			return
		if dock:
			ev.wait = 0.0
			return
		ev.wait = float(ev.get("wait", 0.0)) + dt
		if float(ev.wait) >= START_DELAY and g.fuel.pump_dist() > DOCK_CLEAR:
			start()
		return
	if dock:
		finish("docked", 0.0, "Docked: the %s is left behind" % str(NAMES[ev.kind]).to_lower())
		return
	if str(ev.stage) == "prompt" and float(ev.t) > PROMPT_TIME:
		answer(ev.kind in ["ambush", "storm"])     # fight / ride it through; beacons and wrecks are ignored
		if ev.is_empty():
			return
	tick += dt
	match str(ev.kind):
		"distress": _step_distress()
		"ambush": _step_ambush()
		"derelict": _step_derelict()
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
	var kind := str(ev.kind)
	var sec := str(ev.sec)
	ev.t = 0.0
	ev.stage = "prompt"
	match kind:
		"distress":
			ev.p = spot(900.0, 1400.0)
			ev.trap = rng.randf() < float(TRAP[sec])
			_cue("notify")
			g.notify("Distress beacon picked up: a weak signal %d m out" % int(ev.p.distance_to(g.S.player)), COLORS.distress)
		"ambush":
			ev.p = g.S.player
			ev.ships = spawn_pirates(int(ev.wi), g.S.player, 520.0, sec)
			_cue("alert")
			g.combat.alert("Interdicted! %d %s pulled you out of travel" % [(ev.ships as Array).size(), raiders(int(ev.wi))], COLORS.ambush)
		"derelict":
			ev.p = spot(800.0, 1300.0)
			ev.wreck = spawn_wreck(int(ev.wi), ev.p, sec)
			ev.hazard = rng.randf() < float(HAZARD[sec])
			_cue("notify")
			g.notify("Sensor contact: a derelict drifting %d m out" % int(ev.p.distance_to(g.S.player)), COLORS.derelict)
		"storm":
			# the storm front rolls in over you: centred a little way ahead
			var face := Vector2.from_angle(float(g.S.get("facing", 0.0)))
			ev.p = ((g.S.player as Vector2) + face * 300.0).round()
			ev.r = STORM_R
			_cue("alert")
			g.combat.alert("Meteor storm! Debris inbound: fly clear or ride it out", COLORS.storm)

func _cue(name: String):
	if g.audio != null and not g.smoke:
		g.audio.play(name, Vector2.ZERO)

## Who jumps you here: pirates, or Clan gangs in the Clans' own space.
func raiders(wi: int) -> String:
	return "Rustbanner raiders" if g.combat.clan_space(wi) else "pirate raiders"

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
		if o.get("tev", false) and float(o.hp) > 0.0 and int(o.id) in ev.get("ships", []):
			out.append(o)
	return out

func spawn_wreck(wi: int, p: Vector2, sec: String) -> Dictionary:
	var w: Dictionary = g.S.worlds[wi]
	if not w.has("wrecks"):
		w.wrecks = []
	var classes: Array = WRECK.get(sec, WRECK.frontier)
	var x := {"p": p, "fac": "concord" if sec == "core" else "rust", "cls": str(classes[rng.randi() % classes.size()]), "t": 0.0, "tev": true}
	w.wrecks.append(x)
	return x

# ------------------------------------------------------------ the prompt

## What the HUD prompt shows: {} when there is nothing to show.
## {title, body, yes, no, col, left (seconds to answer, -1 = no buttons)}.
func prompt() -> Dictionary:
	_sync()
	if ev.is_empty() or str(ev.stage) == "pending":
		return {}
	var kind := str(ev.kind)
	var d := int((g.S.player as Vector2).distance_to(ev.p))
	var out := {"title": str(NAMES[kind]).to_upper(), "col": COLORS[kind], "left": -1.0, "yes": "", "no": "", "body": ""}
	if str(ev.stage) == "prompt":
		out.left = maxf(0.0, PROMPT_TIME - float(ev.t))
		match kind:
			"distress":
				out.body = "A beacon is calling for help %d m out. It could be a stranded pilot, or bait." % d
				out.yes = "Answer"
				out.no = "Ignore"
			"ambush":
				out.title = "INTERDICTED"
				out.body = "%d %s have you. Fight for the bounty, or spool the drive and run (%d%% chance)." % [pirates_left().size(), raiders(int(ev.wi)), int(escape_chance(str(ev.sec)) * 100.0)]
				out.yes = "Fight"
				out.no = "Escape"
			"derelict":
				out.body = "A wreck is drifting %d m out. Salvage and maybe a blueprint, if it's safe." % d
				out.yes = "Mark it"
				out.no = "Ignore"
			"storm":
				out.body = "Meteors will hit anything inside. Ride it through for the ore it leaves, or fly out."
				out.yes = "Ride it out"
				out.no = "Fly out"
		return out
	match kind:
		"distress":
			out.body = "Beacon %d m  ·  fly to the marker" % d
		"ambush":
			out.body = "%d raiders left  ·  fight, or fly %d m clear" % [pirates_left().size(), int(BREAK_RANGE)]
		"derelict":
			out.body = "Derelict %d m  ·  fly over it to strip it" % d
		"storm":
			var inside := d < float(ev.get("r", STORM_R))
			out.body = "%s  ·  passes in %ds  ·  scanner blocked" % ["INSIDE THE STORM" if inside else "Clear of the storm", int(maxf(0.0, float(EVENT_MAX.storm) - float(ev.t)))]
	return out

## Answer the prompt: yes = answer / fight / mark / ride it out,
## no = ignore / escape / ignore / fly out.
func answer(yes: bool) -> bool:
	_sync()
	if ev.is_empty() or str(ev.stage) != "prompt":
		return false
	var kind := str(ev.kind)
	if not yes and kind in ["distress", "derelict"]:
		if kind == "derelict":
			_remove_wreck()
		finish("ignored", 0.0, "%s ignored" % str(NAMES[kind]))
		return true
	ev.stage = "active"
	if kind != "storm":
		ev.t = 0.0     # a storm keeps its own clock
	match kind:
		"distress", "derelict":
			g.waypoint = ev.p
			g.notify("Marker set: Q flies you there", COLORS[kind])
		"ambush":
			if yes:
				g.notify("Weapons hot: clear the raiders for the bounty", COLORS.ambush)
			else:
				try_escape()
		"storm":
			if not yes:
				var out_dir := (ev.p as Vector2).direction_to(g.S.player)
				if out_dir == Vector2.ZERO:
					out_dir = Vector2.RIGHT
				g.waypoint = ((g.S.player as Vector2) + out_dir * (float(ev.r) - (g.S.player as Vector2).distance_to(ev.p) + 250.0)).round()
				g.ship.autopilot = true
				g.notify("Course plotted out of the storm", COLORS.storm)
	return true

# -------------------------------------------------------------- the events

func _step_distress():
	if str(ev.stage) == "fight":
		_step_fight()
		return
	if str(ev.stage) != "active" or (g.S.player as Vector2).distance_to(ev.p) > ARRIVE_R:
		return
	var sec := str(ev.sec)
	if ev.get("trap", false):
		st().traps = int(st().traps) + 1
		ev.ships = spawn_pirates(int(ev.wi), ev.p, 380.0, sec)
		ev.stage = "fight"
		ev.t = 0.0
		g.waypoint = null
		_cue("alert")
		g.combat.alert("It's a trap! Raiders were waiting behind the beacon", COLORS.ambush)
		return
	var n := rng.randi_range(1, 3)
	var pod := rng.randf() < 0.4
	var r: Dictionary = g.roles.add_call(int(ev.wi), (ev.p as Vector2) + Vector2(0, 30), n, pod)
	g.factions.change("concord", RESCUE_REP, "answered a distress call")
	st().rescues = int(st().rescues) + 1
	g.waypoint = r.p
	finish("rescue", 0.0, "%s found: fly over slowly to take them aboard, dock to deliver (%s CR)" % ["Escape pod" if pod else "Stranded pilot", g.fmt(float(r.pay))])

func _step_ambush():
	if str(ev.stage) == "prompt":
		return
	_step_fight()

## A raider fight (an ambush, or a trap behind a beacon).
func _step_fight():
	var left := pirates_left()
	var sec := str(ev.sec)
	if left.is_empty():
		var pay := roundf(g.pilot.site_bounty(sec) * BOUNTY_SHARE)
		g.earn(pay)
		st().won = int(st().won) + 1
		st().earned = float(st().earned) + pay
		g.bus.emit_event("contract", {"id": "tev:%d" % int(st().fired), "kind": "bounty", "state": "done", "wi": int(ev.wi), "pay": pay})
		_cue("contract")
		finish("won", pay, "Raiders cleared: +%s CR bounty (strip the wrecks for salvage)" % g.fmt(pay))
		return
	var far := true
	for o in left:
		if (o.p as Vector2).distance_to(g.S.player) < BREAK_RANGE:
			far = false
			break
	if far:
		_remove_pirates()
		st().escaped = int(st().escaped) + 1
		finish("escaped", 0.0, "Broke contact: the raiders lost you")

## Chance to slip an interdiction: speed, stealth and engine power help,
## a bigger group and damaged engines hurt.
func escape_chance(sec: String) -> float:
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	var c: float = float(ESCAPE_BASE.get(sec, 0.55))
	c += clampf((float(h.get("spd", 1.0)) - 1.0) * 0.5, -0.15, 0.3)
	c += (1.0 - float(g.pilot.signature())) * 0.4
	c -= 0.04 * float(maxi(0, pirates_left().size() - 2)) if not ev.is_empty() else 0.0
	c *= lerpf(0.5, 1.0, float(g.pilot.sub_factor("engines")))
	return clampf(c, 0.1, 0.9)

## Spool the drive: costs drive fuel either way; on a failure the raiders
## get a free strike and the fight is on. roll < 0 rolls the dice.
func try_escape(roll := -1.0) -> bool:
	if ev.is_empty() or str(ev.kind) != "ambush":
		return false
	var u: Dictionary = g.universe.st()
	u.drive = maxf(0.0, float(u.drive) - ESCAPE_FUEL)
	var r := roll if roll >= 0.0 else rng.randf()
	ev.stage = "active"
	if r < escape_chance(str(ev.sec)):
		_remove_pirates()
		st().escaped = int(st().escaped) + 1
		_cue("notify")
		finish("escaped", 0.0, "Drive spooled: you slipped the interdiction (-%d drive fuel)" % int(ESCAPE_FUEL))
		return true
	var left := pirates_left()
	var from: Vector2 = (left[0].p as Vector2) if not left.is_empty() else (g.S.player as Vector2) + Vector2(200, 0)
	g.combat.hit_player(g.combat.flag_max() * ESCAPE_FAIL_HIT, "rust", from)
	g.combat.alert("Spool failed: they have a lock on you. Fight!", COLORS.ambush)
	return false

func _step_derelict():
	if str(ev.stage) != "active":
		return
	var w: Dictionary = g.S.worlds[int(ev.wi)]
	var x: Dictionary = ev.get("wreck", {})
	var d := (g.S.player as Vector2).distance_to(ev.p)
	if ev.get("hazard", false) and not ev.get("sprung", false) and d < HAZARD_R:
		ev.sprung = true
		if rng.randf() < 0.5:
			g.combat.hit_player(g.combat.flag_max() * REACTOR_HIT, "", ev.p)
			g.shake(6.0)
			g.combat.alert("Reactor breach on the derelict! Hull damage", COLORS.storm)
			if g.get("codex") != null:
				g.codex.on_hazard("reactor")
		else:
			var tur: Dictionary = g.combat.spawn(int(ev.wi), "rust", "pdturret", (ev.p as Vector2) + Vector2(0, -40))
			tur.aggro = true
			tur.home = ev.p
			tur.tev = true
			g.combat.alert("A dormant turret on the derelict woke up!", COLORS.ambush)
			if g.get("codex") != null:
				g.codex.on_hazard("turret")
	if not (w.get("wrecks", []) as Array).has(x):
		if d < 200.0:
			_derelict_loot()
		else:
			finish("lost", 0.0, "The derelict drifted out of sensor range")

## The wreck was stripped (combat.salvage paid its credits and materials):
## an extra component for the salvage rack and a blueprint chance.
func _derelict_loot():
	var x: Dictionary = ev.get("wreck", {})
	var paid := float(g.combat.cls(str(x.get("cls", "gunship"))).cost) * 0.2 * float(g.salvage.rating()) * (1.5 if g.combat.has_tech("rust_salvage") else 1.0)
	var part: String = g.salvage.add_component()
	var bp := ""
	if rng.randf() < DERELICT_BP:
		bp = g.salvage.grant_bp()
	st().derelicts = int(st().derelicts) + 1
	_remove_turrets()
	_cue("contract")
	finish("salvaged", paid, "Derelict stripped: %s in the salvage rack%s" % [part, ", and a blueprint" if bp != "" else ""])

func inside_storm() -> bool:
	return not ev.is_empty() and str(ev.kind) == "storm" and str(ev.stage) != "pending" and int(g.S.current) == int(ev.wi) \
		and (g.S.player as Vector2).distance_to(ev.p) < float(ev.get("r", STORM_R))

## The storm's static blinds the scanner.
func scan_blocked() -> bool:
	_sync()
	return inside_storm()

func _step_storm(dt: float):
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
		var n := storm_rocks()
		st().storms = int(st().storms) + 1
		finish("passed", 0.0, "The storm has passed: %d rich ore rocks drift where it hit (%d strike%s taken)" % [n, int(ev.get("hits", 0)), "" if int(ev.get("hits", 0)) == 1 else "s"])

## Rich ore left in the storm's wake: rocks of the planet's rarer ores.
func storm_rocks() -> int:
	var wi := int(ev.wi)
	var w: Dictionary = g.S.worlds[wi]
	var res: Array = g.db.planets[wi].resources
	var n := rng.randi_range(STORM_ROCKS.x, STORM_ROCKS.y)
	for i in range(n):
		var a: int = g.rocks.roll_type(rng, res)
		var b: int = g.rocks.roll_type(rng, res)
		var t: int = a if g.db.rarity(a) >= g.db.rarity(b) else b
		var size := rng.randf_range(26.0, 40.0)
		var p: Vector2 = (ev.p as Vector2) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80.0, float(ev.get("r", STORM_R)) * 0.6)
		var r: Dictionary = g.rocks.add_rock(w, p.round(), size, t, -1, roundi(size / 3.0 + 4.0) * 2, wi, rng, true)
		r.tev_ore = true
	g.rocks.rebuild(wi)
	return n

# ------------------------------------------------------------ ending events

func _timeout():
	match str(ev.kind):
		"distress":
			if str(ev.stage) == "fight":
				_remove_pirates()
				finish("escaped", 0.0, "The raiders gave up and jumped out")
			else:
				finish("lost", 0.0, "The distress beacon went silent")
		"ambush":
			_remove_pirates()
			finish("escaped", 0.0, "The raiders gave up and jumped out")
		"derelict":
			_remove_wreck()
			_remove_turrets()
			finish("lost", 0.0, "The derelict drifted out of sensor range")

func _remove_pirates():
	var w: Dictionary = g.S.worlds[int(ev.wi)]
	for o in w.get("warships", []).duplicate():
		if o.get("tev", false) and int(o.id) in ev.get("ships", []):
			w.warships.erase(o)

func _remove_turrets():
	var w: Dictionary = g.S.worlds[int(ev.wi)]
	for o in w.get("warships", []).duplicate():
		if o.get("tev", false) and str(o.cls) == "pdturret":
			w.warships.erase(o)

func _remove_wreck():
	var w: Dictionary = g.S.worlds[int(ev.wi)]
	var x: Dictionary = ev.get("wreck", {})
	if w.has("wrecks"):
		w.wrecks.erase(x)

## End the event in progress: notice, result and cleanup of anything it
## spawned that is still about (rescues handed to roles.gd and ore stay).
func finish(outcome: String, credits: float, text: String):
	if ev.is_empty():
		return
	var kind := str(ev.kind)
	if outcome in ["docked", "left", "lost"]:
		_remove_pirates()
		_remove_turrets()
		if kind == "derelict":
			_remove_wreck()
	if g.waypoint != null and ev.has("p") and outcome != "rescue" and (g.waypoint as Vector2).distance_to(ev.p) < 1.0:
		g.waypoint = null
	last_result = {"kind": kind, "outcome": outcome, "credits": credits}
	g.notify(text, COLORS[kind] if outcome in ["won", "rescue", "salvaged", "passed", "escaped"] else Color("#ffb347"))
	ev = {}

func active() -> bool:
	_sync()
	return not ev.is_empty() and str(ev.stage) != "pending"

# ---------------------------------------------------------------- drawing

func draw(dr, wi: int):
	if ev.is_empty() or str(ev.stage) == "pending" or int(ev.wi) != wi:
		return
	var kind := str(ev.kind)
	var col: Color = COLORS[kind]
	var lw := 1.5 / maxf(0.25, g.zoom)
	var p: Vector2 = ev.p
	var pulse := 0.5 + 0.5 * sin(g.time * 4.0)
	if kind == "storm":
		var r := float(ev.get("r", STORM_R))
		dr.ci.draw_circle(p, r, Color(col, 0.03 + 0.015 * pulse))
		dr.ci.draw_arc(p, r, 0, TAU, 72, Color(col, 0.3), lw * 2.0)
		# falling streaks
		var seed_t := int(g.time * 6.0)
		var srng := RandomNumberGenerator.new()
		for i in range(0 if g.ffx.on() else 26):
			srng.seed = seed_t * 131 + i * 7
			var q := p + Vector2.from_angle(srng.randf() * TAU) * sqrt(srng.randf()) * r
			if dr.visible(q, 40):
				dr.ci.draw_line(q, q + Vector2(-18, 30), Color(1.0, 0.75, 0.45, 0.6), lw)
		dr.label(p + Vector2(0, -r - 14), "METEOR STORM", col, 10)
	elif kind != "ambush" or str(ev.stage) == "prompt":
		if kind != "ambush":
			var s := 12.0 + 4.0 * pulse
			var pts := PackedVector2Array([p + Vector2(0, -s), p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(-s, 0), p + Vector2(0, -s)])
			if not (g.ffx.near() and kind == "distress"):
				dr.ci.draw_polyline(pts, col, lw * 1.5)
			dr.ci.draw_arc(p, ARRIVE_R, 0, TAU, 40, Color(col, 0.2 + 0.3 * pulse), lw)
			dr.label(p + Vector2(0, -44 if g.ffx.near() and kind == "distress" else -28), "DISTRESS BEACON" if kind == "distress" else "DERELICT", col, 9)
	if kind == "ambush" or str(ev.stage) == "fight":
		for o in pirates_left():
			dr.ci.draw_arc(o.p, 26.0, 0, TAU, 16, Color(COLORS.ambush, 0.4 + 0.4 * pulse), lw)
		return
	# a chevron by your ship pointing at a far marker
	var me: Vector2 = g.S.player
	if kind != "storm" and me.distance_to(p) > 500.0:
		var dir := me.direction_to(p)
		var c := me + dir * 70.0
		var side := dir.orthogonal() * 7.0
		dr.ci.draw_polyline(PackedVector2Array([c - dir * 8.0 + side, c, c - dir * 8.0 - side]), Color(col, 0.9), lw * 1.5)

func career_lines() -> Array:
	var s := st()
	return ["Travel events", "Answered calls %d (traps %d)  //  ambushes won %d, escaped %d  //  derelicts stripped %d  //  storms ridden %d" % [
		int(s.rescues), int(s.traps), int(s.won), int(s.escaped), int(s.derelicts), int(s.storms)]]
