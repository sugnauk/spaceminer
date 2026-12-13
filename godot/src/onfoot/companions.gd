extends RefCounted
## Companion bots (v0.24): small helper robots bought at the Companion bots
## shop on the high street (BOLT & BEEP, Promenade). You can own up to
## MAX_BOTS.
##
##  * One bot is your active follower: it trots after you on foot in your
##    ship's interior and the hangar, and on the high street (your base's
##    hangar and concourse included), with little idle animations and emotes
##    (companion_follow.gd draws it).
##  * Any bot can be assigned to a turret on the current ship. It crews that
##    turret for free, for good, at its own aim: AIM_BASE plus AIM_CHIP per
##    upgrade chip (CHIP_PRICES). Rented robot pilots (pilot.rent_crew) only
##    cover the turrets that have no bot.
##  * Bots ride in the ship but are never lost with it: they wake up with you
##    in the med bay.
##
## State: S.companions (store): {list: [{id, kind, name, chips, hull, slot}],
## active: bot id (-1 none), next: next id}. hull/slot = the turret the bot
## crews (-1 none); a bot crews only while you fly that hull.

var g
var store_key := "companions"

const MAX_BOTS := 4
const AIM_BASE := 0.75
const AIM_CHIP := 0.10
const CHIP_PRICES := [10000.0, 25000.0]
const KINDS := {
	"tink": {"name": "Tink", "price": 25000.0, "model": "vx_bot_tink", "hover": false,
		"desc": "A squat workshop bot on three stubby legs, with a periscope eye and a little tool arm."},
	"rollo": {"name": "Rollo", "price": 40000.0, "model": "vx_bot_rollo", "hover": false,
		"desc": "A rolling ball bot with one big round lens and two whisker antennae."},
	"glim": {"name": "Glim", "price": 60000.0, "model": "vx_bot_glim", "hover": true,
		"desc": "A hovering lantern bot with a glowing face and two little arms."},
}
const ORDER := ["tink", "rollo", "glim"]
## On-foot draw scale: the bots are built at 0.06 m a voxel, people at ~0.09.
const DRAW_SCALE := 0.667

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"list": [], "active": -1, "next": 1}

func st() -> Dictionary:
	return g.stores.section(self)

func owned() -> Array:
	return st().list

func by_id(id: int) -> Dictionary:
	for b in owned():
		if int(b.id) == id:
			return b
	return {}

func kind_of(b: Dictionary) -> Dictionary:
	return KINDS.get(str(b.get("kind", "")), {})

func model(b: Dictionary) -> String:
	return str(kind_of(b).get("model", "vx_bot_tink"))

func aim(b: Dictionary) -> float:
	return minf(AIM_BASE + AIM_CHIP * int(b.get("chips", 0)), AIM_BASE + AIM_CHIP * CHIP_PRICES.size())

# ---------------------------------------------------------------- buying

## Why you can't buy this bot ("" when you can).
func buy_lock(kind: String) -> String:
	if not KINDS.has(kind):
		return "Unknown bot"
	if owned().size() >= MAX_BOTS:
		return "You have %d bots (the most)" % MAX_BOTS
	return ""

## Default name: "Tink", then "Tink 2", "Tink 3" ...
func default_name(kind: String) -> String:
	var base := str(KINDS[kind].name)
	var taken := {}
	for b in owned():
		taken[str(b.name)] = true
	if not taken.has(base):
		return base
	var n := 2
	while taken.has("%s %d" % [base, n]):
		n += 1
	return "%s %d" % [base, n]

func buy(kind: String) -> bool:
	var lock := buy_lock(kind)
	if lock != "":
		g.notify(lock, Color("#ff8a4a"))
		return false
	var price := float(KINDS[kind].price)
	if float(g.S.credits) < price:
		g.notify("Not enough credits for a %s" % str(KINDS[kind].name), Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - price
	var s := st()
	var b := {"id": int(s.next), "kind": kind, "name": default_name(kind), "chips": 0, "hull": -1, "slot": -1}
	s.next = int(s.next) + 1
	s.list.append(b)
	if int(s.active) < 0:
		s.active = int(b.id)
	g.notify("%s joins you. Set your follower and turret crew in the Pilot record (Ship window, U)" % str(b.name), Color("#8fe07a"))
	return true

func chip_price(b: Dictionary) -> float:
	var c := int(b.get("chips", 0))
	return float(CHIP_PRICES[c]) if c < CHIP_PRICES.size() else -1.0

func buy_chip(id: int) -> bool:
	var b := by_id(id)
	if b.is_empty():
		return false
	var price := chip_price(b)
	if price < 0.0:
		g.notify("%s has every aim chip" % str(b.name), Color("#ff8a4a"))
		return false
	if float(g.S.credits) < price:
		g.notify("Not enough credits for an aim chip", Color("#ff8a4a"))
		return false
	g.S.credits = float(g.S.credits) - price
	b.chips = int(b.get("chips", 0)) + 1
	g.notify("%s's turret aim is now %d%%" % [str(b.name), int(round(aim(b) * 100.0))], Color("#8fe07a"))
	return true

# -------------------------------------------------------------- follower

func active() -> Dictionary:
	return by_id(int(st().active))

func set_active(id: int):
	st().active = id if not by_id(id).is_empty() else -1

# ---------------------------------------------------------------- turrets

## Turret sizes on the current hull.
func turrets() -> Array:
	return g.ship.guns(true)

## Bot id crewing each turret of the current hull (-1 = none).
func turret_map() -> Array:
	var n := turrets().size()
	var out: Array = []
	out.resize(n)
	out.fill(-1)
	var hid := int(g.S.hull_id)
	for b in owned():
		var sl := int(b.get("slot", -1))
		if int(b.get("hull", -1)) == hid and sl >= 0 and sl < n and int(out[sl]) < 0:
			out[sl] = int(b.id)
	return out

## Sizes of the current hull's turrets that no bot crews.
func free_turrets() -> Array:
	var ts := turrets()
	var m := turret_map()
	var out: Array = []
	for i in range(ts.size()):
		if int(m[i]) < 0:
			out.append(ts[i])
	return out

## The turret slot this bot crews on the current hull (-1 none).
func crewing(b: Dictionary) -> int:
	var m := turret_map()
	var i := m.find(int(b.get("id", -1)))
	return i

## Put a bot on a turret of the current hull (the first free one when slot
## is -1). Moves it off any other turret.
func assign(id: int, slot := -1) -> bool:
	var b := by_id(id)
	var ts := turrets()
	if b.is_empty() or ts.is_empty():
		if not b.is_empty():
			g.notify("This ship has no turrets", Color("#ff8a4a"))
		return false
	var m := turret_map()
	if slot < 0:
		slot = m.find(-1)
	if slot < 0 or slot >= ts.size():
		g.notify("Every turret already has a bot", Color("#ff8a4a"))
		return false
	if int(m[slot]) >= 0 and int(m[slot]) != id:
		unassign(int(m[slot]))
	b.hull = int(g.S.hull_id)
	b.slot = slot
	g.notify("%s is crewing turret %d (%s)" % [str(b.name), slot + 1, str(ts[slot])], Color("#8fd8ff"))
	return true

func unassign(id: int):
	var b := by_id(id)
	if not b.is_empty():
		b.hull = -1
		b.slot = -1

# -------------------------------------------------------------- UI lines

func status(b: Dictionary) -> String:
	var parts: Array = []
	if int(b.id) == int(st().active):
		parts.append("following you")
	var sl := crewing(b)
	if sl >= 0:
		parts.append("crewing turret %d" % (sl + 1))
	elif int(b.get("hull", -1)) >= 0:
		parts.append("crews a turret on your %s" % str(g.db.hull(int(b.hull)).name))
	parts.append("aim %d%%" % int(round(aim(b) * 100.0)))
	return ", ".join(parts)

## Dev (--bots): one of each bot, the first following you, the rest crewing
## the current ship's turrets.
func dev_grant():
	g.S.credits = float(g.S.credits) + 125000.0
	for k in ORDER:
		if owned().size() < MAX_BOTS:
			buy(k)
	var args := OS.get_cmdline_user_args()
	var i := args.find("--bots")
	if i + 1 < args.size() and KINDS.has(args[i + 1]):
		for b in owned():
			if str(b.kind) == args[i + 1]:
				set_active(int(b.id))
	for b in owned():
		if int(b.id) != int(st().active):
			assign(int(b.id))
