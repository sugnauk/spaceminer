extends RefCounted
## Combat consumables (g.boosts), sold on the consumables floor
## (shop_items.gd: the stim shop "food2" and field supplies "rations"):
##   * stims: one works at a time, for seconds, on top of whatever you've
##     eaten. personal.gd reads buff() for speed, damage and handling;
##   * shock and smoke grenades: thrown with the grenade key like the frags
##     (personal.gd grenades); nade_next() picks which. derelict.gd owns what
##     they do;
##   * local goods (LOCAL): a stim and a throwable only one region's shops
##     sell; throwables.gd owns what those throwables do;
##   * shield cells: fill your helmet's shield at once. Health stays with
##     medpens, hunger and thirst with food (needs.gd).
##
## What you carry is in the personal store: S.personal.boosts {key: n} and
## S.personal.nade (one of NADES). A running stim isn't saved:
## it belongs to the scene you took it in and ends with it.

const ITEMS := {
	"rush": {"name": "Rush", "kind": "stim", "price": 180, "secs": 60.0, "spd": 0.20, "free_sprint": true, "col": "#5fe0ff"},
	"redline": {"name": "Fury", "kind": "stim", "price": 260, "secs": 45.0, "dmg": 0.20, "col": "#ff5a4a"},
	"ironskin": {"name": "Ironskin", "kind": "stim", "price": 260, "secs": 45.0, "cut": 0.25, "col": "#ffcf4a"},
	"steady": {"name": "Steadyhand", "kind": "stim", "price": 200, "secs": 60.0, "reload": 0.30, "spread": 0.30, "col": "#8fe07a"},
	"sidestep": {"name": "Sidestep", "kind": "stim", "price": 160, "secs": 120.0, "stam_rate": 1.0, "col": "#c9a6ff"},
	# cooked at Slake's Kitchens (stations/lair_items.gd) and sold nowhere else:
	# stronger, and each takes something back. down: how long the crash lasts
	# and what it does
	"blackout": {"name": "Blackout", "kind": "stim", "price": 420, "secs": 40.0, "dmg": 0.45, "down": {"secs": 20.0, "spd": -0.20, "dmg": -0.15}, "col": "#b04aff"},
	"hollow": {"name": "Hollow", "kind": "stim", "price": 420, "secs": 40.0, "cut": 0.50, "spd": -0.20, "col": "#b9c4b0"},
	"hookline": {"name": "Hookline", "kind": "stim", "price": 380, "secs": 40.0, "spd": 0.35, "reload": 0.35, "free_sprint": true, "drain": 1.2, "col": "#a6ff3a"},
	"glasseye": {"name": "Glass Eye", "kind": "stim", "price": 380, "secs": 60.0, "reload": 0.45, "spread": 0.60, "cut": -0.25, "col": "#ff4a6a"},
	# sold in one region's shops only (LOCAL). regen: health a second on the
	# move; luck: chance a body holds twice as much
	"wind": {"name": "Second Wind", "kind": "stim", "price": 200, "secs": 90.0, "stam_rate": 1.5, "spd": 0.08, "col": "#8fe6c8"},
	"clearhead": {"name": "Clearhead", "kind": "stim", "price": 240, "secs": 120.0, "spread": 0.35, "col": "#bfe0ff"},
	"furnace": {"name": "Furnace", "kind": "stim", "price": 300, "secs": 45.0, "dmg": 0.35, "spd": -0.15, "col": "#ff8a3a"},
	"moult": {"name": "Moult", "kind": "stim", "price": 280, "secs": 45.0, "regen": 1.6, "col": "#d8c06a"},
	"streak": {"name": "Lucky Streak", "kind": "stim", "price": 260, "secs": 120.0, "luck": 0.6, "col": "#ffd75a"},
	# illegal: a dose out of your own hold (highs.gd owns the rush, the look and
	# what they cost you). slow: how fast everything else goes
	"starsalt": {"name": "Starsalt", "kind": "drug", "price": 0, "secs": 12.0, "slow": 0.38, "reload": 0.2, "down": {"secs": 25.0, "spread": -0.8, "reload": -0.15}, "col": "#e8f4ff"},
	"driftmoss": {"name": "Driftmoss", "kind": "drug", "price": 0, "secs": 45.0, "cut": 0.45, "down": {"secs": 25.0, "cut": -0.25, "spd": -0.10}, "col": "#8fe07a"},
	"burnrush": {"name": "Burnrush", "kind": "drug", "price": 0, "secs": 30.0, "dmg": 0.70, "spd": 0.15, "free_sprint": true, "stam_rate": 2.0, "down": {"secs": 25.0, "spd": -0.35, "dmg": -0.15, "stam_rate": -0.6}, "col": "#ff7a3a"},
	"spawnglass": {"name": "Spawnglass", "kind": "drug", "price": 0, "secs": 40.0, "spread": 0.2, "down": {"secs": 20.0, "spd": -0.12, "spread": -0.3}, "col": "#c08cff"},
	"cindrite": {"name": "Cindrite", "kind": "drug", "price": 0, "secs": 45.0, "col": "#ff4a6a"},
	"flash": {"name": "Flash charge", "kind": "nade", "price": 170, "col": "#fff2c0"},
	"foam": {"name": "Foam wall", "kind": "nade", "price": 180, "col": "#e8eef4"},
	"nail": {"name": "Nail bomb", "kind": "nade", "price": 220, "col": "#e08a4a"},
	"resin": {"name": "Resin trap", "kind": "nade", "price": 180, "col": "#ffb83a"},
	"decoy": {"name": "Decoy", "kind": "nade", "price": 240, "col": "#5fe8f0"},
	"shock": {"name": "Shock grenade", "kind": "nade", "price": 200, "col": "#6ab8ff"},
	"smoke": {"name": "Smoke grenade", "kind": "nade", "price": 140, "col": "#d8e4ee"},
	# given by the Thessil (factions/kith.gd), never sold and never used up
	"bloom": {"name": "Bloom pack", "kind": "gift", "price": 0, "col": "#ff9ac0"},
	"cell": {"name": "Shield cell", "kind": "cell", "price": 240, "col": "#7ff0ff"},
}
const STIMS := ["rush", "redline", "ironskin", "steady", "sidestep"]
const COOKED := ["blackout", "hollow", "hookline", "glasseye"]
const DRUGS := ["starsalt", "driftmoss", "burnrush", "spawnglass", "cindrite"]      # contraband.gd GOODS
const DOSE_MAX := 3              # doses in your pocket, of any kind
const SUPPLIES := ["shock", "smoke", "cell"]
## What each region's own shops add to the shelf (shop_items.gd region()).
const LOCAL := {
	"frontier": {"stim": "wind", "nade": "flash"},
	"concord": {"stim": "clearhead", "nade": "foam"},
	"rust": {"stim": "furnace", "nade": "nail"},
	"vharr": {"stim": "moult", "nade": "resin"},
	"traders": {"stim": "streak", "nade": "decoy"},
}
const LOCAL_STIMS := ["wind", "clearhead", "furnace", "moult", "streak"]
const STIM_MAX := 3               # stims of any kind
const EACH_MAX := 2               # of each throwable, and of shield cells
const NADES := ["frag", "shock", "smoke", "flash", "foam", "nail", "resin", "decoy", "bloom", "can"]
# "can" is lying about anywhere: never sold, never used up. The noise brings the nearest two (wits.gd)
const HARMLESS := ["shock", "smoke", "flash", "foam", "resin", "decoy", "bloom", "can"]      # nothing in it to blow up
const BLOOM_T := 90.0             # s the Bloom pack takes to flower again
const STUN := 4.0                 # s a shock grenade stuns
const STUN_BOSS := 1.5
const SHOCK_R := 92.0
const SMOKE_T := 8.0              # s a smoke cloud hides you
const SMOKE_R := 78.0
const SMOKE_NEAR := 40.0          # closer than this they see you through it

var g
var on := ""                      # the stim working now
var left := 0.0                   # and its seconds left
var grow := 0.0                   # seconds until the Bloom pack can be thrown again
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
	if k == "can":
		return 1
	if k == "bloom":
		return 1 if grow <= 0.0 and g.kith.has("bloom") else 0
	return int(st().get(k, 0))

func stims() -> int:
	var n := 0
	for k in STIMS + LOCAL_STIMS + COOKED:
		n += count(k)
	return n

func doses() -> int:
	return DRUGS.reduce(func(n, k): return n + count(k), 0)

## How many more of an item you can carry.
func room(k: String) -> int:
	if not ITEMS.has(k) or k == "bloom":
		return 0
	if str(ITEMS[k].kind) == "drug":
		return maxi(0, DOSE_MAX - doses())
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
		"sidestep":
			return "The stamina you dodge with comes back twice as fast for two minutes."
		"blackout":
			return "45% more damage for 40 seconds. Then you crash: 20% slower and 15% weaker for 20 seconds."
		"hollow":
			return "Half the damage taken for 40 seconds, and 20% slower while you feel nothing."
		"hookline":
			return "35% faster on your feet and on the reload for 40 seconds, and sprinting costs no stamina. It eats your health the whole time."
		"glasseye":
			return "60% tighter aim and 45% faster reloads for 60 seconds. You take 25% more damage."
		"wind":
			return "Stamina comes back two and a half times as fast for 90 seconds, and you move 8% faster."
		"clearhead":
			return "35% tighter aim for two whole minutes."
		"furnace":
			return "35% more damage for 45 seconds, and 15% slower while it burns."
		"moult":
			return "Your wounds close while you keep moving, for 45 seconds. Stand still and it stops."
		"streak":
			return "For two minutes, most enemies that go down have twice as much on them."
		"starsalt":
			return "Everything around you slows to a crawl for 12 seconds. Then your hands shake: your aim is poor for 25."
		"driftmoss":
			return "You feel no pain for 45 seconds: 45% less damage, and hits don't shake you. You can't tell how badly you're hurt. Then you feel all of it."
		"burnrush":
			return "70% more damage, 15% faster and you never tire, for 30 seconds. Then you can hardly walk for 25."
		"spawnglass":
			return "You see everyone through the walls for 40 seconds. Whatever is in the glass sees you too, and it tells them."
		"cindrite":
			return "Not for taking. Pack it in your gun: for 45 seconds your shots set people alight. Fire too long without a pause and it cooks off in your hands."
		"flash":
			return "Blinds every enemy in sight of it for 2.5 seconds. They stop shooting and stumble about. Doesn't hurt anyone."
		"foam":
			return "Swells into a chest-high wall across your throw. Cover that halves what hits you, for 20 seconds."
		"nail":
			return "Wider than a frag grenade, and whoever it cuts goes on bleeding for 6 seconds. Machines don't bleed."
		"resin":
			return "Spreads a sheet of resin for 12 seconds. It holds anyone who steps in it by the feet for up to 5 seconds, except you."
		"decoy":
			return "Throws up a copy of you made of light. Enemies who see it shoot at it first, for 8 seconds or until they break it."
		"shock":
			return "Stuns every enemy in the blast for 4 seconds, and drops their shields. Doesn't hurt anyone."
		"smoke":
			return "Enemies outside arm's reach can't see you through the cloud for 8 seconds."
		"bloom":
			return "Roots where it lands and heals you and your crew near it for 12 seconds. Anyone of yours who is down close to it gets up. Flowers again in 90 seconds."
		"cell":
			return "Fills your helmet's shield at once. Not your health."
	return ""

func card(k: String) -> String:
	var kind := str(ITEMS[k].kind)
	var how: String = {"drug": "One dose out of your hold. It is illegal in a lot of places, and guards can tell. Ready it and use it with {stim}.", "stim": "One stim works at a time, on top of what you've eaten. Use it with {stim}.",
		"nade": "Pick it with {nade_next}, throw it with {grenade}.", "cell": "Use it with {shield_cell}."}[kind]
	var have := "You carry %d of %d doses." % [doses(), DOSE_MAX] if kind == "drug" else "You carry %d of %d stims." % [stims(), STIM_MAX] if kind == "stim" else "You carry %d of %d." % [count(k), EACH_MAX]
	return g.controls.fill(text(k) + " " + how) + " " + have

# ------------------------------------------------------------------ stims

func active() -> bool:
	return left > 0.0 and scene != null and scene.get_ref() != null

## Coming down off one of Slake's: no other stim takes until it is over.
func crashing() -> bool:
	return left <= 0.0 and crash > 0.0 and scene != null and scene.get_ref() != null

func buff(stat: String) -> float:
	var k: float = g.highs.bite(on) if g.get("highs") != null else 1.0      # a dose you're used to does less
	if active():
		return float(ITEMS[on].get(stat, 0.0)) * k
	return float(ITEMS[on].down.get(stat, 0.0)) if crashing() else 0.0

## The region an item is sold in ("" = everywhere, or cooked at Slake's).
static func region_of(k: String) -> String:
	for r in LOCAL:
		if k in LOCAL[r].values():
			return r
	return ""

## The regional throwables you carry some of.
func local_nades() -> Array:
	return LOCAL.values().map(func(l): return str(l.nade)).filter(func(k): return count(k) > 0)

static func is_stim(k: String) -> bool:
	return str(ITEMS.get(k, {}).get("kind", "")) in ["stim", "drug"]

func free_sprint() -> bool:
	return active() and bool(ITEMS[on].get("free_sprint", false))

## The stim the key takes next: the one you readied, else the first you have.
func ready_stim() -> String:
	var want := str(g.personal.st().get("stim", ""))
	if count(want) > 0:
		return want
	for k in STIMS + LOCAL_STIMS + COOKED + DRUGS:
		if count(k) > 0:
			return k
	return ""

func use_stim(node) -> bool:
	return take(ready_stim(), node)

func take(k: String, node) -> bool:
	if k == "" or count(k) <= 0 or active() or crashing():
		return false
	add(k, -1)
	on = k
	left = float(ITEMS[k].secs)
	crash = float(ITEMS[k].get("down", {}).get("secs", 0.0))
	scene = weakref(node)
	if k in DRUGS:
		crash = g.highs.dose(k, crash)
	return true

## The scene you're on foot in keeps the time. A drug goes with you into the
## next one.
func step(dt: float, node = null):
	if node != null and on in DRUGS and left + crash > 0.0 and (scene == null or scene.get_ref() != node):
		scene = weakref(node)
	if g.get("highs") != null:
		g.highs.tick(dt, node)
	if grow > 0.0:
		grow = maxf(0.0, grow - dt)
		if grow <= 0.0:
			g.notify("The Bloom pack has flowered again", Color("#ff9ac0"))
	if left <= 0.0:
		crash = maxf(0.0, crash - dt)
		return
	left = maxf(0.0, left - dt)
	var room = scene.get_ref() if scene != null else null
	if room != null and ITEMS[on].has("drain") and not room.dead:
		# never the last of it: it leaves you standing
		room.player.hp = maxf(minf(float(room.player.hp), 1.0), float(room.player.hp) - float(ITEMS[on].drain) * dt)
	if room != null and ITEMS[on].has("regen") and not room.dead and bool(room.player.get("moving", false)):
		room.player.hp = maxf(float(room.player.hp), minf(g.personal.max_hp(), float(room.player.hp) + float(ITEMS[on].regen) * g.needs.strength() * dt))
	if left <= 0.0 and crash > 0.0 and room != null and not on in DRUGS:
		g.notify("%s is wearing off, and it wants something back" % str(ITEMS[on].name), Color("#ff8a4a"))

func clear():
	on = ""
	left = 0.0
	crash = 0.0
	grow = 0.0
	scene = null

# --------------------------------------------------------------- grenades

func nade() -> String:
	var k := str(g.personal.st().get("nade", "frag"))
	return k if NADES.has(k) else "frag"

func nades(k: String) -> int:
	return int(g.personal.st().get("grenades", 0)) if k == "frag" else count(k)

func nade_name(k: String) -> String:
	return "Frag grenade" if k == "frag" else "Empty can" if k == "can" else str(ITEMS[k].name)

func spend_nade(k: String):
	if k == "bloom":
		grow = BLOOM_T
	elif k == "can":
		pass
	elif k == "frag":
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
	return "vx_foot_grenade" if k == "frag" else "vx_act_can" if k == "can" else "vx_foot_nade_" + k

func tex(k: String) -> Texture2D:
	return g.vworld.thumb("vx_act_can" if k == "can" else "vx_boost_" + k, Vector2i(80, 80), -PI * 0.5 - 0.3) if g.get("vworld") != null else null
