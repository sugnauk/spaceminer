extends RefCounted
## What dying costs. The rule: what you have with you is lost. Die on foot
## and it waits where you fell for BOX_TIME, long enough to go back for it
## (loadout.gd make_box()); lose your ship and it is gone at once: the pod
## takes you out in a thin suit and nothing else (flight/escape_pod.gd), unless
## you eject in time.
##
##   * On you (strip()): the armour and backpack you wear, every gun you
##     carry, your pack, health shots, grenades, stims, shield cells and food.
##     Clothes, faces and hats are looks and stay yours. A med bay sends you
##     out in a flight suit with a pistol and KIT_PENS health shots.
##   * Aboard (sink()): the weapon wall, the valuables locker, the fridge, the
##     med station, armour you took off out there, things on the deck, salvaged
##     parts, contraband, the ore and freight (pilot.gd, merchant.gd). Ships in
##     a lost capital's hangar go with it, each into its own claim
##     (flagship.gd).
##   * Safe: credits, your base (the gun walls, its cargo bay, the valuables
##     safe `safe()`, and armour you left there) and station storage lots. The
##     ship itself is insured for a tenth of its price (ownership.gd).
##
## What only a boss you killed for good had is never lost: it turns up at your
## base (once.gd rescue()).
##
## With a capital parked somewhere, the walls and lockers are the capital's:
## losing the small ship you launched from it costs only what is on you and in
## the small ship's hold.
##
## Armour you own is one list (personal.gd owned); `aboard` marks the pieces
## that are on your ship rather than at your base. Anything put in storage
## away from home is marked, and your base takes it in when you walk in.
## Armour from before this rule counts as being at your base.
##
## State: S.losses (store): {aboard: ["slot:key"], safe: {k: n}, last: {}}.

const GunMods := preload("res://src/onfoot/gun_mods.gd")

var g
var store_key := "losses"

const SAFE_CAP := 400             # valuables your base's safe holds
const KIT_PENS := 1
## How long a body box waits, in seconds of flying or walking about: the clock
## stands still while you are docked. Room for the longest trip back (jobs are at
## most two jumps away) and the fight to the spot.
const BOX_TIME := 1200.0
const COL := Color("#ff6b4a")

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"aboard": [], "safe": {}, "last": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------- where you are

## Walking your home base or a station you own.
func at_base() -> bool:
	return g.get("guided") != null and g.guided.in_base()

## Your capital is parked and you fly a ship from its hangar.
func capital_away() -> bool:
	return g.get("flagship") != null and g.flagship.is_parked()

## You walked into your base: the armour aboard goes to its armoury.
func arrived():
	st().aboard.clear()

# ---------------------------------------------------------- armour in storage

func aboard(slot: String, key: String) -> bool:
	return (st().aboard as Array).has(slot + ":" + key)

## A piece went into storage where you are now.
func stored(slot: String, key: String):
	if not g.loadout.is_gear(slot, key) or at_base() or aboard(slot, key):
		return
	st().aboard.append(slot + ":" + key)

## A piece is worn, sold or gone: it isn't in storage any more.
func unstored(slot: String, key: String):
	(st().aboard as Array).erase(slot + ":" + key)

# -------------------------------------------------------- the base's safe

func safe() -> Dictionary:
	return st().safe

func safe_used() -> int:
	return g.gear.count(safe())

func safe_room() -> int:
	return maxi(0, SAFE_CAP - safe_used())

## Move valuables from the ship's locker into the safe. Returns units moved.
func locker_to_safe(k: String, n: int) -> int:
	if not at_base():
		return 0
	var lk: Dictionary = g.loadout.locker()
	var m := mini(mini(n, int(lk.get(k, 0))), safe_room())
	if m > 0:
		g.gear._add(lk, k, -m)
		g.gear._add(safe(), k, m)
	return m

## Take valuables out of the safe into your pack.
func from_safe(k: String, n: int) -> int:
	if not at_base():
		return 0
	var m: int = g.loadout.pack_add(k, mini(n, int(safe().get(k, 0))))
	if m > 0:
		g.gear._add(safe(), k, -m)
	return m

# -------------------------------------------------------------- what's at risk

func _worn() -> Array:
	var out: Array = []
	for sl in ["helmet", "torso", "legs", "pack"]:
		var k := str(g.personal.look().get(sl, ""))
		if g.loadout.is_gear(sl, k):
			out.append([sl, k])
	return out

## Everything on you, as container items [{k, n}].
func carried() -> Array:
	var ps: Dictionary = g.personal.st()
	var out: Array = []
	for e in _worn():
		out.append({"k": "suit:%s:%s" % e, "n": 1})
	for gd in g.loadout.equipped() + g.loadout.stowed():
		out.append({"k": GunMods.item_key(gd), "n": 1, "gd": (gd as Dictionary).duplicate(true)})
	for it in g.loadout.pack():
		out.append({"k": str(it.k), "n": int(it.n)})
	for e in [["medpen", int(ps.medpens)], ["grenade", int(ps.get("grenades", 0))]]:
		if int(e[1]) > 0:
			out.append({"k": e[0], "n": e[1]})
	for k in g.boosts.st():
		out.append({"k": "boost:" + str(k), "n": int(g.boosts.st()[k])})
	for k in g.gear.st().pouch:
		out.append({"k": "food:" + str(k), "n": int(g.gear.st().pouch[k])})
	return out

## Everything stored aboard the ship that goes down with it.
func stowed_aboard() -> Array:
	var out: Array = []
	for gd in g.gear.rack():
		out.append({"k": GunMods.item_key(gd), "n": 1})
	for e in st().aboard:
		out.append({"k": "suit:" + str(e), "n": 1})
	for k in g.loadout.locker():
		out.append({"k": str(k), "n": int(g.loadout.locker()[k])})
	for k in g.gear.st().fridge:
		out.append({"k": "food:" + str(k), "n": int(g.gear.st().fridge[k])})
	if int(g.gear.st().medcab) > 0:
		out.append({"k": "medpen", "n": int(g.gear.st().medcab)})
	for it in _deck():
		out.append({"k": str(it.k), "n": int(it.n)})
	return out

func _deck() -> Array:
	return g.dropped.st().keep.get("ship:%d" % int(g.S.hull_id), [])

## "Marine helmet, Longbow, 3 Gold bar and 6 more" (dearest kinds first).
func text(items: Array, most := 4) -> String:
	var rank := {"gun": 0, "suit": 1, "loot": 2}
	var by := {}
	for it in items:
		var k := str(it.k)
		if g.loadout.kind_of(k) == "mag":
			continue
		by[k] = int(by.get(k, 0)) + int(it.n)
	var ks: Array = by.keys()
	ks.sort_custom(func(a, b):
		var ra := int(rank.get(g.loadout.kind_of(a), 3))
		var rb := int(rank.get(g.loadout.kind_of(b), 3))
		return ra < rb if ra != rb else a < b)
	var parts: Array = []
	for k in ks.slice(0, most):
		parts.append(("%d x " % int(by[k]) if int(by[k]) > 1 else "") + g.loadout.item_name(k))
	if ks.size() > most:
		parts.append("%d more" % (ks.size() - most))
	return ", ".join(parts)

# ------------------------------------------------------------- body boxes

func step(dt: float):
	for b in g.loadout.boxes().duplicate():
		b.left = float(b.get("left", BOX_TIME)) - dt       # one from an older save starts now
		if not _here(b) and (float(b.left) <= 0.0 or not _stands(b)):
			drop(b)

func drop(b: Dictionary):
	g.loadout.boxes().erase(b)
	g.once.rescue(b.items)
	if not (b.items as Array).is_empty():
		g.combat.alert("Your gear at %s is gone" % str(b.site), COL)

## Can you still go back to where it lies? A contract's site closes with the
## contract, and a ship you boarded may have left or blown up.
func _stands(b: Dictionary) -> bool:
	var k := str(b.mid).split(":")
	if k[0] in ["site", "at", "wreck"]:
		return true
	if k[0] == "ship" and k.size() == 3:
		return int(k[1]) != int(g.S.current) or not g.boarding.ship(int(k[2]), int(k[1])).is_empty()
	return str(b.mid) == str(g.ground.active().get("id", ""))

## Standing in the place it lies in: it won't vanish in front of you.
func _here(b: Dictionary) -> bool:
	var n = g.scenes.mode_node if g.get("scenes") != null and g.scenes.in_mode() else null
	return n != null and n.has_method("body_key") and str(n.body_key()) == str(b.mid)

## You reached it: the upgrades of the armour in it are yours again.
func opened(b: Dictionary):
	var mk: Dictionary = b.get("mk", {})
	if mk.is_empty():
		return
	var ps: Dictionary = g.personal.st()
	if not ps.get("mk") is Dictionary:
		ps["mk"] = {}
	for k in mk:
		ps.mk[k] = maxi(int(mk[k]), int(ps.mk.get(k, 0)))
	b.mk = {}

func clock(b: Dictionary) -> String:
	return g.ownership.clock(float(b.get("left", BOX_TIME)))

## "Your gear: Old Tether, Vulcan, 12:30 left".
func box_line(b: Dictionary) -> String:
	var wi := int(b.get("wi", -1))
	var at := ", " + str(g.db.planets[wi].name) if wi >= 0 and wi < g.db.planets.size() else ""
	return "Your gear: %s%s, %s left" % [str(b.site), at, clock(b)]

func hud_text() -> String:
	return "" if g.loadout.boxes().is_empty() else g.loadout.box_text()

# -------------------------------------------------------------------- losing

## Everything on you is gone, and the med bay's kit is what you wake with.
## Returns what was lost. gone: nothing waits for you anywhere (else in a body box).
func strip(gone := true) -> Array:
	var lost := carried()
	if gone:
		g.once.rescue(lost)
	var p = g.personal
	for e in _worn():
		p.ungrant(e[0], e[1])
		p.marks().erase("%s:%s" % e)
	g.loadout.equipped().clear()
	g.loadout.stowed().clear()
	g.loadout.pack().clear()
	g.loadout.equipped().append({"key": "pistol", "r": 0})
	g.loadout.st().loose = {}
	g.loadout.st().mags_seeded = false       # the pistol comes with its magazines
	var ps: Dictionary = p.st()
	ps.gun = 0
	ps.medpens = KIT_PENS
	ps.grenades = 0
	g.boosts.st().clear()
	g.boosts.clear()
	g.gear.st().pouch = {}
	return lost

## Everything stored aboard the ship you fly is gone. Call before the ship is
## swapped for the next one. Returns what was lost.
func sink() -> Array:
	for where in ["hold", "hidden", "ghost"]:
		g.contraband.st()[where] = {}
	g.hold.clear_hidden()
	g.salvage.st().rack = {}
	g.salvage.st().boxes = 0
	if capital_away():
		return []
	return clear_ship()

## The walls, lockers and deck of the ship you live on (the capital, when a
## parked one is lost).
func clear_ship(hull := -1) -> Array:
	var lost := stowed_aboard()
	g.once.rescue(lost)
	g.gear.rack().clear()
	for e in (st().aboard as Array).duplicate():
		var s := str(e).split(":")
		g.personal.ungrant(s[0], s[1])
		g.personal.marks().erase(str(e))
	st().aboard.clear()
	g.loadout.locker().clear()
	g.gear.st().fridge = {}
	g.gear.st().medcab = 0
	g.dropped.st().keep.erase("ship:%d" % (hull if hull >= 0 else int(g.S.hull_id)))
	return lost

## The card that says what happened and what it cost. `tale` (a lost ship:
## flight/slips.gd story()) puts it on a whole screen, with what went wrong.
func tell(title: String, how: String, on_you: Array, on_ship: Array, extra: Array = [], box := {}, tale := {}):
	st().last = {"title": title, "how": how, "you": text(on_you, 8), "ship": text(on_ship, 8)}
	if not tale.is_empty() and g.get("loss_screen") != null:
		tale.merge({"title": title, "how": how, "you": text(on_you, 8), "aboard": text(on_ship, 8), "extra": extra})
		g.loss_screen.queue(tale)
		return
	var facts: Array = []
	if not on_you.is_empty():
		facts.append(["armour", ("Waiting there: " if not box.is_empty() else "Lost with you: ") + text(on_you)])
		if not box.is_empty():
			facts.append(["alert", "Go back for it within %s of play. The clock stops while you are docked" % clock(box)])
	if not on_ship.is_empty():
		facts.append(["crate", "Lost aboard: " + text(on_ship)])
	facts.append_array(extra)
	facts.append(["shield", "Safe: your credits and everything at your base"])
	if g.get("law_card") != null:
		g.law_card.push({"id": "loss", "icon": "medpen", "col": COL, "cap": "Med bay", "title": title, "body": how, "facts": facts, "secs": 12.0, "hold": true})
