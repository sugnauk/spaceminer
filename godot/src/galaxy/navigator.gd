extends RefCounted
## Semi-automatic mission navigation. Reached as g.nav.
##
## Like quantum travel to a contract marker: pick a job (the tracked one, see
## ui/mission_marks.gd), press SET COURSE (the Contracts app, the pilot console
## or the nav key) and the ship works its way there leg by leg:
##   1. other system: the jump the galaxy map would make (universe.go): jump
##      gates are flown to under autopilot and taken through their queue,
##      customs and spool; direct jumps and the jump drive spool and go
##   2. other planet in the system: a lightspeed trip to it
##   3. on the job's planet: a waypoint on the marker with the autopilot on,
##      which cruises and hops long legs on its own (lightspeed.gd); moving
##      targets (convoys, wanted ships) keep the waypoint on them
##   4. arrived: within ARRIVE of the marker (or the station, or the landing
##      corridor), the course ends
## Semi-automatic: each leg starts on its own once the drive is ready, but you
## stay the pilot. Thrusting takes the stick and pauses the course; the nav
## key (or SET COURSE) resumes it. Customs hails, fights and landing are
## still yours. A course stops when the job ends, or when a leg can't start
## for a reason that won't pass by waiting (no fuel, no route, no toll money).
##
## Runtime only: a loaded game has no course.

const ARRIVE := 700.0          # this close to a space marker is there
const OVER := 90.0            # a landing site: this close to its spot (site_beacons.gd)
const MOVED := 400.0           # a moving target this far off the waypoint moves it
const COL := Color("#ff6bd6")  # mission_marks.gd MISSION

var g
var course := {}               # {key, s, paused, wp, state, why}
var arrived_n := 0             # courses finished this session (tests)

func _init(game):
	g = game

func active() -> bool:
	return not course.is_empty() and is_same(course.s, g.S)

func paused() -> bool:
	return active() and bool(course.get("paused", false))

func key() -> String:
	return str(course.get("key", "")) if active() else ""

func _target() -> Dictionary:
	return g.marks.by_key(str(course.key)) if g.get("marks") != null else {}

# ------------------------------------------------------------ commands

## Set a course to a job's marker (default: the tracked one). Tracks it too.
## Returns "" or why not.
func start(k := "") -> String:
	if g.get("marks") == null:
		return "no mission markers"
	if k == "":
		k = g.marks.tracked_key()
	var t: Dictionary = g.marks.by_key(k)
	if t.is_empty():
		return "no tracked mission"
	if g.get("law") != null and g.law.in_prison():
		return "not from prison"
	if int(t.si) != _here_si() and not g.galaxy.reachable(int(t.si)):
		return "no known route to %s" % str(g.db.systems[int(t.si)].name)
	g.marks.track(k)
	course = {"key": k, "s": g.S, "paused": false, "wp": null, "wi": -1, "hops": int(g.lightspeed.hops), "state": ""}
	g.notify("Course set: %s, %s" % [str(t.label).capitalize(), g.marks.where_text(t)], COL)
	return ""

func stop(msg := ""):
	if not active():
		course = {}
		return
	if course.wp != null and g.waypoint != null and (g.waypoint as Vector2).distance_to(course.wp) < 1.0:
		g.waypoint = null
		g.ship.autopilot = false
	course = {}
	if msg != "":
		g.notify(msg, COL)

func resume():
	if active():
		course.paused = false
		course.wp = null
		g.notify("Course resumed", COL)

## The nav key and the pilot console: resume a paused course, stop a
## running one, else set a course to the tracked job.
func press():
	if paused():
		resume()
		return
	if active():
		stop("Course cleared")
		return
	var why := start()
	if why != "":
		g.notify("No course: " + why, Color("#ff8a4a"))

# ------------------------------------------------------------ stepping

func _here_si() -> int:
	return g.db.system_of(int(g.S.current))

## Something else has the ship this frame: a jump, a spool, a gate sequence,
## a landing, docking.
func _held() -> bool:
	if g.get("scenes") != null and g.scenes != null and g.scenes.busy():
		return true
	if g.lightspeed.busy() or not g.universe.spool.is_empty():
		return true
	if g.get("gates") != null and g.gates.busy():
		return true
	if g.get("landing") != null and (g.landing.landed() or g.landing.busy()):
		return true
	if g.get("exchange") != null and g.exchange.inside():
		return true
	return g.combat.flag_down() or g.pilot.claim_pending()

## Each flight frame, before the autopilot flies (game.sim_step).
func step(_dt: float):
	if course.is_empty():
		return
	if not is_same(course.s, g.S):
		course = {}
		return
	var t := _target()
	if t.is_empty():
		stop("Course cleared: the job is over")
		return
	if paused() or _held():
		return
	# a new planet (a jump, a gate, a trip): the old waypoint is gone
	if int(course.wi) != int(g.S.current):
		course.wp = null
		course.wi = int(g.S.current)
	# a lightspeed hop the autopilot made hands the stick back: take it again,
	# unless pirates pulled you out (then the fight is yours)
	if int(g.lightspeed.hops) != int(course.hops):
		course.hops = int(g.lightspeed.hops)
		if g.lightspeed.stop_at < 1.0:
			course.paused = true
			g.notify(g.controls.fill("Course paused: interdicted. {nav} resumes"), COL)
			return
		if course.wp != null:
			g.ship.autopilot = true
	# the player took the stick off the autopilot: pause, don't fight them
	if course.wp != null and not g.ship.autopilot:
		if not _there(t):
			course.paused = true
			g.notify(g.controls.fill("Course paused: you have the stick. {nav} resumes"), COL)
			return
	var cur := int(g.S.current)
	if int(t.si) != _here_si() or int(t.wi) != cur:
		_travel(t)
		return
	_approach(t)

## Legs to another planet or system.
func _travel(t: Dictionary):
	var to := int(t.wi)
	# a gate trip under way: fly into the next gate's ring
	if g.get("gates") != null and g.gates.trip_active() and g.waypoint != null:
		course.state = "gate"
		_fly_to(Vector2(g.waypoint))
		return
	course.wp = null
	var lock: String = g.universe.travel_lock(to)
	if lock == g.universe.cooldown_text():
		course.state = "recharge"
		return
	if lock != "":
		stop("Course stopped: " + lock)
		return
	course.state = "jump" if int(t.si) != _here_si() else "lightspeed"
	g.universe.go(to)

## On the job's planet: autopilot to the marker.
func _approach(t: Dictionary):
	if _there(t):
		_arrive(t)
		return
	var dest = dest_of(t)
	if dest == null:
		_arrive(t)
		return
	course.state = "approach"
	_fly_to(dest)

func _fly_to(p: Vector2):
	var wp = course.wp
	if wp == null or (wp as Vector2).distance_to(p) > MOVED or g.waypoint == null:
		g.waypoint = p
		course.wp = p
		g.ship.autopilot = true
	elif not g.ship.autopilot:
		g.ship.autopilot = true

## Where on the planet the course flies: the marker, the station's dock
## for jobs that end at a station, null when the planet itself is the goal.
func dest_of(t: Dictionary):
	var wi := int(t.wi)
	if str(t.place) == "station":
		if g.get("exchange") != null:
			for c in g.exchange.spots(wi):
				return g.exchange.entry_of(c, wi)
		return Vector2.ZERO
	return t.p

func _there(t: Dictionary) -> bool:
	if int(t.wi) != int(g.S.current):
		return false
	var dest = dest_of(t)
	if dest == null:
		return true
	var d: float = (g.S.player as Vector2).distance_to(dest)
	if str(t.place) == "station":
		return d - g.ship.standoff(dest) <= ARRIVE
	if str(t.place) == "surface":
		return d <= OVER          # right over the site, ready to land
	return d <= ARRIVE

func _arrive(t: Dictionary):
	arrived_n += 1
	var what := str(t.label).capitalize()
	stop()
	if g.waypoint != null and g.ship.autopilot:
		g.ship.autopilot = false
	g.waypoint = null
	if str(t.place) == "station" and g.exchange.auto_in and int(t.wi) == int(g.S.current):
		var dock = dest_of(t)
		if dock != null and dock != Vector2.ZERO:
			g.waypoint = dock             # the last stretch: the autopilot docks you there
			g.ship.autopilot = true
			g.notify("Arrived: %s: docking" % what, COL)
			return
	var tail := {"station": ": dock to finish", "surface": g.controls.fill(": {use} to land")}
	g.notify("Arrived: %s%s" % [what, str(tail.get(str(t.place), ""))], COL)

# ------------------------------------------------------------ readouts

## HUD status line ("" with no course).
func hud_text() -> String:
	if not active():
		return ""
	var t := _target()
	if t.is_empty():
		return ""
	if paused():
		return g.controls.fill("COURSE PAUSED ({nav} resumes)")
	var hops: int = maxi(0, g.marks.route().size() - 1)
	var bits: Array = ["COURSE: " + str(t.label)]
	match str(course.state):
		"recharge":
			bits.append("drive recharging %d s" % int(ceil(g.universe.cooldown())))
		"gate":
			var gt: Dictionary = g.gates.trip_gate()
			if not gt.is_empty():
				bits.append("to the " + str(gt.name))
	if hops > 0:
		bits.append("%d jump%s" % [hops, "" if hops == 1 else "s"])
	elif int(t.wi) != int(g.S.current):
		bits.append("lightspeed to " + str(g.db.planets[int(t.wi)].name))
	else:
		bits.append(g.marks.where_text(t))
	return "  ·  ".join(bits)

## The legs a course to target t would fly from here, for the Contracts app:
## ["Gate jump to Highbank", "Lightspeed to Rook", "Fly 12.4 km to SALVAGE"].
func legs(t: Dictionary) -> Array:
	var out: Array = []
	if t.is_empty():
		return out
	var here := _here_si()
	var sys: Array = []
	if int(t.si) != here:
		var r = g.galaxy.route(here, int(t.si), false)
		sys = r if typeof(r) == TYPE_ARRAY else []
	for i in range(1, sys.size()):
		var a := int(sys[i - 1])
		var b := int(sys[i])
		var gated: bool = g.get("gates") != null and not g.gates.toward(a, b).is_empty()
		out.append("%s to %s" % ["Gate jump" if gated else "Jump", str(g.db.systems[b].name)])
	if int(t.si) != here and sys.size() < 2:
		out.append("Jump drive to %s" % str(g.db.systems[int(t.si)].name))
	var arrive_wi: int = int(g.galaxy.entry_planet(int(t.si))) if int(t.si) != here else int(g.S.current)
	if int(t.wi) != arrive_wi:
		out.append("Lightspeed to %s" % str(g.db.planets[int(t.wi)].name))
	var dest = dest_of(t)
	if dest != null:
		out.append(("Dock at the station" if str(t.place) == "station" else "Fly to %s" % str(t.label).capitalize()))
	return out
