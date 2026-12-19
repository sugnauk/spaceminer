extends RefCounted
## Region effects in play (galaxy redesign 3.2). Reached as g.rfx.
##
## galaxy/regions.gd says what a region does (MODS); this module makes it
## happen in flight, always warning first (GALAXY_DESIGN.md 3.4):
##   1. Entering a system in a region shows a banner with the region's name,
##      its warning and its counter, and an alert card counting down.
##   2. Nothing changes for WARN_T seconds; then the effects ramp in over
##      RAMP seconds (k() goes 0 -> 1).
##   3. While in effect:
##        speed   top speed (ship.fly); in the Crucible only, big hulls lose
##                more and small ones slip through (SIZE_K)
##        fuel    thruster burn (ship.fly); drive jumps into or out of a
##                region use the region's fuel multiplier at once, since the
##                galaxy map shows that cost before you jump (jump_fuel)
##        scan    explore ping range (explore.gd)
##        detect  customs scan range and how far hostiles see you
##                (contraband.gd, combat.gd)
##        wear    structural hull damage per minute in flight, times SIZE_K
##                (damage.gd scar: it lowers the hull's self-repair cap and
##                a station repair clears it)
##        shear   the Maelstrom pushes the ship sideways on a slowly turning
##                heading; a gravity stabiliser (aux) cancels it
##        rescue  no local tug: a long-haul tug at RESCUE_FAR times the fee
##        rocks   belt density, applied when a world is generated (rocks.gd)
##
## Runtime only: after a load you are warned again, which is harmless.

const WARN_T := 8.0          # seconds of warning before anything changes
const RAMP := 4.0            # seconds the effects take to reach full strength
const CARD_T := 20.0         # the alert card stays this long after entering
const SHEAR_SPEED := 40.0    # Maelstrom drift, world units per second
const SHEAR_TURN := 0.12     # radians per second the drift heading turns
const RESCUE_FAR := 3.0      # long-haul tug fee multiplier where rescue is off
## Hull size (hull cls) scaling for wear and the Crucible's speed loss.
const SIZE_K := {"S": 0.3, "M": 0.6, "L": 1.0, "XL": 1.5, "X": 2.0}

var g
var key := ""                # region of the current system ("" outside)
var t := 0.0                 # seconds since entering it
var shear_a := 0.0           # drift heading
var worn := 0.0              # structural wear added this visit (for the HUD)

func _init(game):
	g = game

# ----------------------------------------------------------------- state

## Effect strength now: 0 during the warning, 1 once fully in.
func k() -> float:
	if key == "":
		return 0.0
	return clampf((t - WARN_T) / RAMP, 0.0, 1.0)

func warning_left() -> float:
	return maxf(0.0, WARN_T - t) if key != "" else 0.0

func _m() -> Dictionary:
	return g.regions.mods(key)

func size_k() -> float:
	return float(SIZE_K.get(str(g.db.hull(int(g.S.get("hull_id", 0))).get("cls", "S")), 1.0))

## A multiplier key blended in by k().
func _mult(name: String) -> float:
	return lerpf(1.0, float(_m()[name]), k())

## Top speed multiplier. The Crucible's dense rock scales with hull size.
func speed_mult() -> float:
	var s := float(_m().speed)
	if key == "crucible":
		s = clampf(1.0 - (1.0 - s) * size_k(), 0.5, 1.0)
	return lerpf(1.0, s, k())

func fuel_mult() -> float:
	return _mult("fuel")

func scan_mult() -> float:
	return _mult("scan")

func detect_mult() -> float:
	return _mult("detect")

## Structural wear per second at full strength for this hull.
func wear_rate() -> float:
	return float(_m().wear) / 60.0 * size_k()

func shear_on() -> bool:
	return float(_m().get("shear", 0.0)) > 0.0 and not g.routes.has_stabiliser()

func rescue_ok() -> bool:
	return bool(_m().rescue)

## Drive fuel multiplier for a jump between two systems: the harsher end.
func jump_fuel(a: int, b: int) -> float:
	return maxf(float(g.regions.of_system(a).fuel), float(g.regions.of_system(b).fuel))

# ------------------------------------------------------------------ step

func step(dt: float, docked: bool):
	var now: String = g.regions.here_key()
	if now != key:
		key = now
		t = 0.0
		worn = 0.0
		if key != "":
			_announce()
	if key == "":
		return
	t += dt
	var kk := k()
	if kk <= 0.0 or docked or g.combat.flag_down() or g.rescue_active():
		return
	if g.get("lightspeed") != null and g.lightspeed.busy():
		return
	var wr := wear_rate() * kk * dt
	if wr > 0.0 and g.get("damage") != null:
		var d = g.damage
		var before: float = d.scar()
		d.st().scar = minf(d.SCAR_MAX, before + wr)
		worn += d.scar() - before
		if g.combat.flag_hp() > d.hull_cap():
			g.S.flag_hp = d.hull_cap()
	if shear_on() and not g.ship.docking():
		shear_a = wrapf(shear_a + SHEAR_TURN * dt, -PI, PI)
		g.S.player = (g.S.player as Vector2) + Vector2.from_angle(shear_a) * SHEAR_SPEED * float(_m().shear) * kk * dt

func _announce():
	var nm: String = g.regions.name_of(key)
	var col := Color("#ffb347")
	if g.get("progress") != null:
		g.progress.show_banner(nm.to_upper(), g.regions.warning(key), col, 2)
	g.notify("%s: %s. Effects start in %d s. %s" % [nm, g.regions.warning(key), int(WARN_T), g.regions.counter(key)], col)

# ------------------------------------------------------------------- HUD

## Alert card while the warning runs and for a while after.
func alert_line() -> String:
	if key == "" or t > CARD_T:
		return ""
	var head: String = g.regions.name_of(key).to_upper()
	var fx: Array = g.regions.effect_lines(_m())
	var lead := ("EFFECTS IN %ds" % int(ceil(warning_left()))) if warning_left() > 0.0 else "IN EFFECT"
	return "%s  •  %s\n%s\n%s" % [head, lead, "  ·  ".join(fx), g.regions.counter(key)]

## Short tag for the status line while effects are on.
func hud_text() -> String:
	if key == "" or k() <= 0.0:
		return ""
	var s: String = g.regions.name_of(key)
	if worn > 0.0005:
		s += " (hull wear %d%%)" % maxi(1, roundi(worn * 100.0))
	return s
