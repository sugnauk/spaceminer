extends RefCounted
## What a whole set of Relic armour (helmet, body and legs) can do, for the
## sets that don't wake a blade and shield (arc_pairs.gd has those), for any
## place you fight on foot (scene.might). One file a set in powers/, all built
## on powers/power.gd; KITS says which set has which.
##
## Everything runs on the melee key and one meter, 0 to FULL. It fills slowly
## by itself and faster from your gun's hits (fed()), and a power that lands
## puts rounds back in the gun (load_gun()), so neither side stands alone.
##
## The scene asks: press() for the melee key, busy() whether your hands are
## taken (then attack() and special() get fire and reload), held() for the aim
## key, guard() in hurt_player(), fall() before you go down, pose(), lift(),
## pace(), draw(), and drawn_down() for each enemy knocked off their feet.

const KITS := {
	"colossus": preload("res://src/onfoot/powers/colossus.gd"),
	"bull": preload("res://src/onfoot/powers/bull.gd"),
	"vector": preload("res://src/onfoot/powers/vector.gd"),
	"kestrel": preload("res://src/onfoot/powers/kestrel.gd"),
	"revenant": preload("res://src/onfoot/powers/revenant.gd"),
	"oni": preload("res://src/onfoot/powers/oni.gd"),
	"talon": preload("res://src/onfoot/powers/talon.gd"),
	"carapace": preload("res://src/onfoot/powers/carapace.gd"),
	"greatworm": preload("res://src/onfoot/powers/greatworm.gd"),
}
const FULL := 100.0
const DOWN_T := 0.3               # s to go over, and to get up again

var s                            # the scene
var g
var key := ""                    # the set you have all of, "" for none
var kit = null                   # its power
var charge := FULL

func _init(scene):
	s = scene

## The set whose power this look wakes, or "".
static func of(lk: Dictionary) -> String:
	var k := str(lk.get("torso", ""))
	return k if KITS.has(k) and str(lk.get("helmet", "")) == k and str(lk.get("legs", "")) == k else ""

## For a shop card or the wardrobe: what all of this set gives you.
static func text(k: String) -> String:
	return "" if not KITS.has(k) else "Whole set: %s. %s" % [str(KITS[k].NAME).to_lower(), str(KITS[k].DOES)]

static func title(k: String) -> String:
	return "" if not KITS.has(k) else str(KITS[k].NAME).to_lower()

func col() -> Color:
	return Color.WHITE if kit == null else Color(str(kit.COL))

func step(dt: float):
	g = s.g
	if g == null or dt <= 0.0:
		return
	var was := key
	key = "" if s.dead or not s.player_look().is_empty() else of(g.personal.look())
	if key != was:
		if kit != null:
			kit.off()
		kit = KITS[key].new(self) if key != "" else null
		if kit != null and s.pair.key == "" and was == "" and s.t < 5.0 and not g.smoke and not s.enemies.is_empty():
			g.notify("Whole %s set on: %s for its %s" % [str(g.personal.Suits.SETS[key].name), g.controls.label("melee"), title(key)], col())
	for e in s.enemies:
		if float(e.get("floored", 0.0)) > 0.0:
			e.floored = maxf(0.0, float(e.floored) - dt)
	if kit == null:
		return
	charge = minf(FULL, charge + float(kit.REGROW) * dt)
	kit.step(dt)

# ------------------------------------------------------------ what you press

## The melee key. True when it was ours to answer.
func press() -> bool:
	if kit == null or s.dead:
		return false
	if float(s.player.roll) > 0.0 or s.duel.holds() or s.SiteOffer.laden(s):
		return true
	kit.press()
	return true

func busy() -> bool:
	return kit != null and kit.busy()

func attack() -> bool:
	return kit.attack()

func special():
	kit.special()

func held(aiming: bool) -> bool:
	return aiming if kit == null else kit.held(aiming)

## You took a gun in your hands.
func away():
	if kit != null:
		kit.away()

func can(cost: float) -> bool:
	return charge >= cost

## Take `cost` off the meter; false, and a click, when there isn't enough.
func spend(cost: float) -> bool:
	if charge < cost:
		g.audio.play("clamp", Vector2.ZERO, -14.0)
		return false
	charge -= cost
	return true

## A round of yours hit someone for this much.
func fed(dmg: float):
	if kit != null and not kit.busy():
		charge = minf(FULL, charge + dmg * float(kit.FEED))

## You put someone down.
func kill(e: Dictionary):
	if kit != null:
		kit.kill(e)

# ------------------------------------------------------- what the scene asks

func guard(dmg: float, from: Vector2, air := false) -> float:
	return dmg if kit == null else kit.guard(dmg, from, air)

func fall() -> bool:
	return kit != null and kit.fall()

func pace() -> float:
	return 1.0 if kit == null else kit.pace()

func pose() -> String:
	return "" if kit == null or float(s.player.roll) > 0.0 else kit.pose()

func lift() -> float:
	return 0.0 if kit == null else kit.lift()

## Under the floor: nobody sees you, and there is no you to draw.
func under() -> bool:
	return kit != null and kit.under()

func draw(v):
	if kit != null and not s.dead:
		kit.draw(v)

## An enemy somebody knocked flat (power.gd floor_()), until they are up again.
func drawn_down(v, e: Dictionary, tint: Color, z: float) -> bool:
	var left := float(e.get("floored", 0.0))
	if left <= 0.0:
		return false
	var m: Array = s.acts.fallen_model(e)
	if m.is_empty() or not v.has_sprite(str(m[0]) + "_down"):
		return false
	var gone := float(e.floored_t) - left
	var u := minf(gone / DOWN_T, left / DOWN_T)          # going over, or getting up
	if u < 0.12:
		return false
	var n := str(m[0]) + ("_fall0" if u < 0.4 else "_fall1" if u < 1.0 else "_down")
	var tn: Color = m[1]
	tn.b = tint.b
	s.acts.lying(v, n, e.p, float(e.floored_a), s.Acts.size_of(e), z, e.p.y + 0.1, tn)
	return true

# --------------------------------------------------------------------- hud

func ammo_text() -> String:
	return kit.ammo_text()

func hints() -> Array:
	return kit.hints()

func tiles() -> Array:
	return kit.tiles()
