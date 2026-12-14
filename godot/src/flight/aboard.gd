extends RefCounted
## Walk your ship in space (v0.47, ticket #65).
##
## On any hull you can get up from the pilot seat while the autopilot flies
## or while the ship is parked (stopped, no autopilot), and walk its interior
## to the lockers, weapon wall, armour stands, galley, med station, bench and
## cargo bay, the same cutaway you walk in a hangar (hangar.gd in its
## "aboard" mode: just your ship, with space outside). Take the seat again to
## fly. On a capital (flagship.gd) the flight deck launches your carried
## ships and the bunks and med bay set where you wake.
##
## Safety while you're out of the seat:
##  * The autopilot keeps flying and steering round rocks (ship.avoid); a
##    parked ship holds still. Nobody touches the stick.
##  * You can't leave the seat with hostiles close (pilot.engaged) unless
##    crew are aboard to fly and fight (pilot.crewed: companion bots or
##    rented crew on the turrets; v0.71: or a companion bot co-pilot).
##  * If hostiles turn up while you walk, an alarm sounds and the HUD tells
##    you to get back to the seat; crewed turrets keep firing. If the ship is
##    lost you go down with it as usual (pilot.die).
##  * Shields, hits and collisions apply exactly as in flight.

const HANGAR := "res://src/stations/hangar.tscn"
const MODE := "ship_aboard"
const PARK_SPEED := 30.0

var g
var alarm := false
var alarm_t := 0.0

func _init(game):
	g = game

func ensure_mode():
	if g.get("scenes") == null:
		return
	if not g.scenes.modes.has(MODE):
		g.scenes.register_mode(MODE, {"scene": HANGAR, "sequence": "fade", "exit_sequence": "fade", "keep_sim": true})

## True while you walk your ship in space.
func active() -> bool:
	return g.get("scenes") != null and g.scenes.in_mode() and str(g.scenes.mode) == MODE

func parked() -> bool:
	return (g.S.velocity as Vector2).length() < PARK_SPEED and not g.ship.autopilot

## Hostiles close enough to need a pilot at the stick.
func threat() -> bool:
	return g.get("pilot") != null and g.pilot.engaged()

## Crew aboard who can fly and fight while you're out of the seat.
func crewed() -> bool:
	if g.get("companions") != null and not g.companions.copilot().is_empty():
		return true
	return g.get("pilot") != null and g.pilot.crewed()

## Why you can't leave the seat right now ("" = you can).
func leave_lock() -> String:
	if g.get("scenes") == null or g.scenes.in_mode() or g.scenes.busy():
		return "Not now"
	if g.get("exchange") != null and g.exchange.busy():
		return "Not while docking"
	if g.rescue_active():
		return "Not while you're being towed"
	if float(g.S.get("relaunch", 0.0)) > 0.0:
		return "Your ship is still being replaced"
	if g.get("law") != null and g.law.in_prison():
		return "Not in a prison yard"
	if g.get("landing") != null and g.landing.has_method("busy") and g.landing.busy():
		return "Not while landing"
	if threat() and not crewed():
		return "Hostiles close: you can't leave the seat without crew aboard"
	if not g.ship.autopilot and not parked():
		return "Engage the autopilot or come to a stop first"
	return ""

## Get up from the seat and walk the ship.
func leave_seat() -> bool:
	var why := leave_lock()
	if why != "":
		g.notify(why, Color("#ff8a4a"))
		return false
	return enter({})

## Open the walkable interior (opts.at_bay: you start on the flight deck).
func enter(opts: Dictionary) -> bool:
	ensure_mode()
	if g.get("scenes") == null or g.scenes.in_mode() or g.scenes.busy():
		return false
	var o := {"aboard": true, "label": "ABOARD"}
	o.merge(opts, true)
	alarm = false
	alarm_t = 0.0
	g.scenes.enter(MODE, o)
	return true

## Back in the seat: the space view returns.
func take_seat():
	if active():
		g.scenes.exit({})

## The ship was lost or you were moved: leave the interior straight away.
func force_exit():
	if active():
		g.scenes.exit({})

func status() -> String:
	if g.ship.autopilot:
		return "AUTOPILOT"
	if parked():
		return "PARKED"
	return "DRIFTING"

## The warning shown aboard ("" = all clear).
func alert_text() -> String:
	if not alarm:
		return ""
	var cp: Dictionary = g.companions.copilot() if g.get("companions") != null else {}
	if not cp.is_empty():
		return "HOSTILES CLOSE  ·  %s has the helm" % str(cp.name)
	return "HOSTILES CLOSE  ·  %s" % ("crew have the guns" if crewed() else "get back to the pilot seat")

## Runs with the simulation (also while the interior is on screen).
func step(dt: float):
	if not active():
		alarm = false
		return
	var t := threat()
	if t and not alarm:
		alarm = true
		g.audio.play("alert", Vector2.ZERO)
		g.notify(alert_text(), Color("#ff6a5a"))  # notify plays no sound for this colour
	elif not t:
		alarm = false
	if alarm:
		alarm_t += dt
