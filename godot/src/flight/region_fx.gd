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
## Counters (task 3.4): your fit and hull blunt each effect (fit()):
##   Hull shielding (aux)    cuts wear by its `shielding` share and the
##                           Crucible and dust-bank speed loss by half that
##   Sensor booster (scanner) cancels its `fog` share of scanner-range loss
##   hull scan stat          explorer hulls (scan > 1) lose less range
##   stealth hulls           ignore a chokepoint's raised detection
##   small hulls             wear and the Crucible's drag scale with SIZE_K
##   Gravity stabiliser      cancels shear (and gates Maelstrom jumps)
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

## What your fit and hull cancel, each 0..1 (share of that penalty removed).
func fit() -> Dictionary:
	var h: Dictionary = g.db.hull(int(g.S.get("hull_id", 0)))
	var sh := float(g.ship.E("aux").get("shielding", 0.0)) if g.get("ship") != null else 0.0
	var fog := float(g.ship.E("scanner").get("fog", 0.0)) if g.get("ship") != null else 0.0
	var hs := maxf(1.0, float(h.get("scan", 1.0)))
	return {
		"wear": sh,
		"speed": sh * 0.5,
		"scan": 1.0 - (1.0 - fog) / hs,
		"detect": 1.0 if bool(h.get("stealth", false)) else 0.0,
		"shear": 1.0 if g.routes.has_stabiliser() else 0.0,
	}

## A penalty multiplier with `cut` of its loss removed (gains stay whole).
static func _cut(v: float, cut: float, worse_above := false) -> float:
	if (v > 1.0) == worse_above and v != 1.0:
		return 1.0 + (v - 1.0) * (1.0 - clampf(cut, 0.0, 1.0))
	return v

## Top speed multiplier at full strength. The Crucible's dense rock scales
## with hull size; shielding takes some of any loss off.
func speed_full() -> float:
	var s := float(_m().speed)
	if key == "crucible":
		s = clampf(1.0 - (1.0 - s) * size_k(), 0.5, 1.0)
	return _cut(s, float(fit().speed))

func speed_mult() -> float:
	return lerpf(1.0, speed_full(), k())

func fuel_mult() -> float:
	return _mult("fuel")

func scan_full() -> float:
	return _cut(float(_m().scan), float(fit().scan))

func scan_mult() -> float:
	return lerpf(1.0, scan_full(), k())

func detect_full() -> float:
	return _cut(float(_m().detect), float(fit().detect), true)

func detect_mult() -> float:
	return lerpf(1.0, detect_full(), k())

## Structural wear per second at full strength for this hull and fit.
func wear_rate() -> float:
	return float(_m().wear) / 60.0 * size_k() * (1.0 - clampf(float(fit().wear), 0.0, 1.0))

## How your fit answers this region, one short line ("" outside a region).
func fit_line() -> String:
	if key == "":
		return ""
	var m := _m()
	var f := fit()
	var got: Array = []
	var miss := false
	if float(m.wear) > 0.0 or float(m.speed) < 1.0:
		if float(f.wear) > 0.0:
			got.append("hull shielding")
		elif float(m.wear) > 0.0:
			miss = true
	if float(m.scan) < 1.0:
		if float(f.scan) > 0.0:
			got.append("sensors %d%% of loss cancelled" % roundi(float(f.scan) * 100.0))
		else:
			miss = true
	if float(m.detect) > 1.0:
		if float(f.detect) > 0.0:
			got.append("low signature")
		else:
			miss = true
	if float(m.shear) > 0.0:
		if float(f.shear) > 0.0:
			got.append("stabiliser")
		else:
			miss = true
	if got.is_empty():
		return "Your fit: no counter" if miss else ""
	return "Your fit: " + ", ".join(got)

func shear_on() -> bool:
	return float(_m().get("shear", 0.0)) > 0.0 and float(fit().shear) < 1.0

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
	var s := "%s  •  %s\n%s\n%s" % [head, lead, "  ·  ".join(fx), g.regions.counter(key)]
	var fl := fit_line()
	return s + ("\n" + fl if fl != "" else "")

## Short tag for the status line while effects are on.
func hud_text() -> String:
	if key == "" or k() <= 0.0:
		return ""
	var s: String = g.regions.name_of(key)
	if worn > 0.0005:
		s += " (hull wear %d%%)" % maxi(1, roundi(worn * 100.0))
	return s
