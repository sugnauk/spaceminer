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
	"shock": {"name": "Shock grenade", "kind": "nade", "price": 200, "col": "#6ab8ff"},
	"smoke": {"name": "Smoke grenade", "kind": "nade", "price": 140, "col": "#d8e4ee"},
	"cell": {"name": "Shield cell", "kind": "cell", "price": 240, "col": "#7ff0ff"},
}
const STIMS := ["rush", "redline", "ironskin", "steady"]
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
	for k in STIMS:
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

func buff(stat: String) -> float:
	return float(ITEMS[on].get(stat, 0.0)) if active() else 0.0

func free_sprint() -> bool:
	return active() and bool(ITEMS[on].get("free_sprint", false))

## The stim the key takes next: the one you readied, else the first you have.
func ready_stim() -> String:
	var want := str(g.personal.st().get("stim", ""))
	if count(want) > 0:
		return want
	for k in STIMS:
		if count(k) > 0:
			return k
	return ""

func use_stim(node) -> bool:
	var k := ready_stim()
	if k == "" or active():
		return false
	add(k, -1)
	on = k
	left = float(ITEMS[k].secs)
	scene = weakref(node)
	return true

## The scene you're fighting in keeps the time.
func step(dt: float):
	left = maxf(0.0, left - dt)

func clear():
	on = ""
	left = 0.0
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
