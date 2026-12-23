extends RefCounted
## Combat consumables (g.boosts), sold on the consumables floor
## (shop_items.gd: the stim shop "food2" and field supplies "rations"):
##   * stims: one works at a time, for seconds, on top of whatever you've
##     eaten. personal.gd reads buff() for speed, damage and handling;
##   * shock and smoke grenades: thrown with the grenade key like the frags
##     (personal.gd grenades); nade_next() picks which. derelict.gd owns what
##     they do;
##   * shield cells: fill your helmet's shield at once. Health stays with
##     medpens, stamina with food.
##
## What you carry is in the personal store: S.personal.boosts {key: n} and
## S.personal.nade ("frag", "shock" or "smoke"). A running stim isn't saved:
## it belongs to the scene you took it in and ends with it.

const ITEMS := {
	"rush": {"name": "Rush", "kind": "stim", "price": 180, "secs": 60.0, "spd": 0.20, "free_sprint": true, "col": "#5fe0ff"},
	"redline": {"name": "Redline", "kind": "stim", "price": 260, "secs": 45.0, "dmg": 0.20, "col": "#ff5a4a"},
	"ironskin": {"name": "Ironskin", "kind": "stim", "price": 260, "secs": 45.0, "cut": 0.25, "col": "#ffcf4a"},
	"steady": {"name": "Steadyhand", "kind": "stim", "price": 200, "secs": 60.0, "reload": 0.30, "spread": 0.30, "col": "#8fe07a"},
	# cooked at Slake's Kitchens (stations/lair_items.gd) and sold nowhere else:
	# stronger, and each takes something back. down: how long the crash lasts
	# and what it does
	"blackout": {"name": "Blackout", "kind": "stim", "price": 420, "secs": 40.0, "dmg": 0.45, "down": {"secs": 20.0, "spd": -0.20, "dmg": -0.15}, "col": "#b04aff"},
	"hollow": {"name": "Hollow", "kind": "stim", "price": 420, "secs": 40.0, "cut": 0.50, "spd": -0.20, "col": "#b9c4b0"},
	"hookline": {"name": "Hookline", "kind": "stim", "price": 380, "secs": 40.0, "spd": 0.35, "reload": 0.35, "free_sprint": true, "drain": 1.2, "col": "#a6ff3a"},
	"glasseye": {"name": "Glass Eye", "kind": "stim", "price": 380, "secs": 60.0, "reload": 0.45, "spread": 0.60, "cut": -0.25, "col": "#ff4a6a"},
	"shock": {"name": "Shock grenade", "kind": "nade", "price": 200, "col": "#6ab8ff"},
	"smoke": {"name": "Smoke grenade", "kind": "nade", "price": 140, "col": "#d8e4ee"},
	"cell": {"name": "Shield cell", "kind": "cell", "price": 240, "col": "#7ff0ff"},
}
const STIMS := ["rush", "redline", "ironskin", "steady"]
const COOKED := ["blackout", "hollow", "hookline", "glasseye"]
const SUPPLIES := ["shock", "smoke", "cell"]
const STIM_MAX := 3               # stims of any kind
const EACH_MAX := 2               # of each throwable, and of shield cells
const NADES := ["frag", "shock", "smoke"]
const STUN := 4.0                 # s a shock grenade stuns
const STUN_BOSS := 1.5
const SHOCK_R := 92.0
const SMOKE_T := 8.0              # s a smoke cloud hides you
const SMOKE_R := 78.0
const SMOKE_NEAR := 40.0          # closer than this they see you through it

var g
var on := ""                      # the stim working now
var left := 0.0                   # and its seconds left
var crash := 0.0                  # seconds left of what it takes back
var scene = null                  # WeakRef to the scene it was taken in

func _init(game):
	g = game

func st() -> Dictionary:
	var s: Dictionary = g.personal.st()
	if not s.get("boosts") is Dictionary:
		s["boosts"] = {}
	return s.boosts

func count(k: String) -> int:
	return int(st().get(k, 0))

func stims() -> int:
	var n := 0
	for k in STIMS + COOKED:
		n += count(k)
	return n

## How many more of an item you can carry.
func room(k: String) -> int:
	if not ITEMS.has(k):
		return 0
	return maxi(0, STIM_MAX - stims() if str(ITEMS[k].kind) == "stim" else EACH_MAX - count(k))

func add(k: String, n: int) -> int:
	var got := mini(n, room(k)) if n > 0 else -mini(-n, count(k))
	if got != 0:
		st()[k] = count(k) + got
		if count(k) <= 0:
			st().erase(k)
	return got

func buy(k: String, price: float) -> bool:
	if room(k) <= 0 or float(g.S.credits) < price:
		return false
	g.S.credits = float(g.S.credits) - price
	add(k, 1)
	g.notify("Bought: %s" % str(ITEMS[k].name), Color("#8fe07a"))
	return true

## What it does, for its card. {keys} are filled in by the caller's controls.
static func text(k: String) -> String:
	match k:
		"rush":
			return "20% faster for 60 seconds, and sprinting costs no stamina."
		"redline":
			return "20% more gun and strike damage for 45 seconds."
		"ironskin":
			return "25% less damage taken for 45 seconds."
		"steady":
			return "30% faster reloads and tighter aim for 60 seconds."
		"blackout":
			return "45% more damage for 40 seconds. Then you crash: 20% slower and 15% weaker for 20 seconds."
		"hollow":
			return "Half the damage taken for 40 seconds, and 20% slower while you feel nothing."
		"hookline":
			return "35% faster on your feet and on the reload for 40 seconds, and sprinting costs no stamina. It eats your health the whole time."
		"glasseye":
			return "60% tighter aim and 45% faster reloads for 60 seconds. You take 25% more damage."
		"shock":
			return "Stuns every enemy in the blast for 4 seconds, and drops their shields. Doesn't hurt anyone."
		"smoke":
			return "Enemies outside arm's reach can't see you through the cloud for 8 seconds."
		"cell":
			return "Fills your helmet's shield at once. Not your health."
	return ""

func card(k: String) -> String:
	var kind := str(ITEMS[k].kind)
	var how: String = {"stim": "One stim works at a time, on top of what you've eaten. Use it with {stim}.",
		"nade": "Pick it with {nade_next}, throw it with {grenade}.", "cell": "Use it with {shield_cell}."}[kind]
	var have := "You carry %d of %d stims." % [stims(), STIM_MAX] if kind == "stim" else "You carry %d of %d." % [count(k), EACH_MAX]
	return g.controls.fill(text(k) + " " + how) + " " + have

# ------------------------------------------------------------------ stims

func active() -> bool:
	return left > 0.0 and scene != null and scene.get_ref() != null

## Coming down off one of Slake's: no other stim takes until it is over.
func crashing() -> bool:
	return left <= 0.0 and crash > 0.0 and scene != null and scene.get_ref() != null

func buff(stat: String) -> float:
	if active():
		return float(ITEMS[on].get(stat, 0.0))
	return float(ITEMS[on].down.get(stat, 0.0)) if crashing() else 0.0

static func is_stim(k: String) -> bool:
	return str(ITEMS.get(k, {}).get("kind", "")) == "stim"

func free_sprint() -> bool:
	return active() and bool(ITEMS[on].get("free_sprint", false))

## The stim the key takes next: the one you readied, else the first you have.
func ready_stim() -> String:
	var want := str(g.personal.st().get("stim", ""))
	if count(want) > 0:
		return want
	for k in STIMS + COOKED:
		if count(k) > 0:
			return k
	return ""

func use_stim(node) -> bool:
	var k := ready_stim()
	if k == "" or active() or crashing():
		return false
	add(k, -1)
	on = k
	left = float(ITEMS[k].secs)
	crash = float(ITEMS[k].get("down", {}).get("secs", 0.0))
	scene = weakref(node)
	return true

## The scene you're fighting in keeps the time.
func step(dt: float):
	if left <= 0.0:
		crash = maxf(0.0, crash - dt)
		return
	left = maxf(0.0, left - dt)
	var room = scene.get_ref() if scene != null else null
	if room != null and ITEMS[on].has("drain") and not room.dead:
		# never the last of it: it leaves you standing
		room.player.hp = maxf(minf(float(room.player.hp), 1.0), float(room.player.hp) - float(ITEMS[on].drain) * dt)
	if left <= 0.0 and crash > 0.0 and room != null:
		g.notify("%s is wearing off, and it wants something back" % str(ITEMS[on].name), Color("#ff8a4a"))

func clear():
	on = ""
	left = 0.0
	crash = 0.0
	scene = null

# --------------------------------------------------------------- grenades

func nade() -> String:
	var k := str(g.personal.st().get("nade", "frag"))
	return k if NADES.has(k) else "frag"

func nades(k: String) -> int:
	return int(g.personal.st().get("grenades", 0)) if k == "frag" else count(k)

func nade_name(k: String) -> String:
	return "Frag grenade" if k == "frag" else str(ITEMS[k].name)

func spend_nade(k: String):
	if k == "frag":
		g.personal.st().grenades = nades(k) - 1
	else:
		add(k, -1)

## The next kind of grenade you have some of.
func nade_next() -> String:
	var i := NADES.find(nade())
	for j in range(1, NADES.size() + 1):
		var k: String = NADES[(i + j) % NADES.size()]
		if nades(k) > 0:
			g.personal.st()["nade"] = k
			break
	return nade()

static func model(k: String) -> String:
	return "vx_foot_grenade" if k == "frag" else "vx_foot_nade_" + k

func tex(k: String) -> Texture2D:
	return g.vworld.thumb("vx_boost_" + k, Vector2i(80, 80), -PI * 0.5 - 0.3) if g.get("vworld") != null else null
