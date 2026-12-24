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
##  * You can't leave the seat with hostiles close (threat()) unless
##    crew are aboard to fly and fight (pilot.crewed: companion bots or
##    rented crew on the turrets; v0.71: or a companion bot co-pilot).
##  * If hostiles turn up while you walk, an alarm sounds and the HUD tells
##    you to get back to the seat; crewed turrets keep firing. It goes off
##    before they are in range (WARN_R), or at the first hit.
##  * From then the hull is braced for HOLD_T seconds: nothing takes it below
##    HOLD_HULL (pilot.take_hit asks brace()), not even a collision. The
##    autopilot leaves its course meanwhile (hold_off()): it brakes and backs
##    away from whoever comes close, and goes on once they are gone or you sit. That is the time to reach
##    the seat; stay out of it and the ship can be lost, and you with it
##    (pilot.die). Once per attack, and not if they were close when you got up.
##  * Otherwise shields, hits and collisions apply exactly as in flight.

const HANGAR := "res://src/stations/hangar.tscn"
const MODE := "ship_aboard"
const PARK_SPEED := 30.0
const WARN_R := 900.0            # the alarm: hostile ships see you from 750 (combat.ai_ship)
const CLEAR_T := 6.0             # they have to stay away this long for it to stop
const HOLD_T := 25.0             # the longest walk to the seat, and time to notice (test_attacked_aboard)
const HOLD_HULL := 0.5
const KEEP_OFF := 350.0          # the autopilot backs away from anyone nearer than this
const SEAT_T := 3.0              # what is left of it once you sit down, at most
const REPEAT_T := 6.0            # between two sounds of the alarm

var g
var alarm := false
var alarm_t := 0.0
var clear_t := 0.0               # s since anyone was near, while the alarm is on
var hold := 0.0                  # s the hull is still braced
var fresh := true                # nobody was near when you got up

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

## Hostiles close enough to need a pilot at the stick, or about to be. Ships
## on a script of their own (a runner on its lane) don't count until they fire.
func threat() -> bool:
	if g.pilot.engaged():
		return true
	for o in g.S.worlds[int(g.S.current)].get("warships", []):
		if g.combat.foe_of_player(o) and not o.get("disabled", false) and not o.get("scripted", false) and float(o.hp) > 0.0 \
				and (o.p as Vector2).distance_to(g.S.player) < WARN_R:
			return true
	return false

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
	hold = 0.0
	fresh = not threat()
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

## The autopilot is keeping its distance instead of flying its course.
func holding() -> bool:
	return alarm and active()

## Which way it flies meanwhile: away from hostiles nearer than KEEP_OFF, else
## it brakes.
func hold_off() -> Vector2:
	var away := Vector2.ZERO
	for o in g.S.worlds[int(g.S.current)].get("warships", []):
		if not g.combat.foe_of_player(o) or o.get("disabled", false):
			continue
		var d: Vector2 = (g.S.player as Vector2) - (o.p as Vector2)
		if d.length() < KEEP_OFF:
			away += d.normalized() * (1.0 - d.length() / KEEP_OFF)
	return g.ship.avoid(away.normalized()) if away.length() > 0.01 else Vector2.ZERO

## The card on the on-foot HUD while the alarm is on: [title, lines], or [].
func card() -> Array:
	if not alarm:
		return []
	if crewed():
		return ["UNDER ATTACK", [["Your crew is fighting back", Color.WHITE], ["Take the pilot seat to fly her yourself", Color("#ffb347")]]]
	return ["UNDER ATTACK", [["Get back to the pilot seat", Color.WHITE],
		["Hull braced for %d s" % ceili(hold), Color("#ffb347")] if hold > 0.0 else ["The hull is taking hits", Color("#ff6a5a")]]]

func raise():
	alarm = true
	alarm_t = 0.0
	clear_t = 0.0
	if fresh:
		hold = HOLD_T
	fresh = true
	g.audio.play("hull_alarm", Vector2.ZERO)
	g.notify(alert_text(), Color("#ff6a5a"))  # notify plays no sound for this colour

## The ship was shot at (pilot.take_hit).
func struck():
	if not active():
		return
	if not alarm:
		raise()
	clear_t = 0.0

## How much of a hit on the hull gets through: none of it below HOLD_HULL
## while the hull is braced.
func brace(amt: float) -> float:
	if hold <= 0.0:
		return amt
	return clampf(g.combat.flag_hp() - g.combat.flag_max() * HOLD_HULL, 0.0, amt)

## Runs with the simulation (also while the interior is on screen).
func step(dt: float):
	hold = maxf(0.0, hold - dt)
	if not active():
		alarm = false
		hold = minf(hold, SEAT_T)
		return
	if threat():
		if not alarm:
			raise()
		clear_t = 0.0
	elif alarm:
		clear_t += dt
		if clear_t >= CLEAR_T:
			alarm = false
			hold = 0.0
	if alarm:
		alarm_t += dt
		if alarm_t >= REPEAT_T:
			alarm_t = 0.0
			g.audio.play("hull_alarm", Vector2.ZERO, -4.0)
