extends RefCounted
## Capital ships as mobile bases (v0.47, ticket #64).
##
## The XL and X hulls (Leviathan, Bastion, Monarch, Worldbreaker) are
## capitals. Each carries the home base's rooms aboard (armoury, galley, med
## bay, bunks, crafting bench, storage: ship_layout.gd fits them out) and a
## hangar for smaller ships you own:
##  * Stow: docked at a station or your base, the flight deck console aboard
##    takes any S ship you own into the hangar (an M ship takes two places,
##    and only the Monarch and Worldbreaker have a deck wide enough for one).
##  * Launch: in space, walk to the flight deck and launch one of them. The
##    capital stays parked where you left it, with its hold, and you fly the
##    small ship out of the bay with full tanks.
##  * Recover: fly back alongside the parked capital and slow down: the ship
##    is drawn back into its bay and you walk out onto the flight deck.
##  * While it is parked the capital is a base for any career: tip ore into
##    its hold with the unload key (a mining camp), refuel by landing back
##    aboard (an exploration base), or rest in its bunks or med bay to wake
##    there if you go down (a forward carrier). It is a real ship in the
##    world (a scripted warship of yours), so raiders can find it: if it is
##    destroyed an insured capital is replaced at your base, an uninsured
##    one is gone, and the ships in its hangar go back to your fleet.
##
## Data: CAPITALS (places in the hangar, and whether an M ship fits). Every
## number here is one line to change.
##
## State: S.flagship (store): {stowed: {capital hull index: [hull index]},
## parked: {} or {hull, wi, p, a, cargo, out, id}, spawn, launches}.

var g
var store_key := "flagship"

## Capitals and their hangars: places (an S ship takes 1, an M ship 2) and
## how many M ships the deck can take. The parked capital fights as this
## warship class.
## v0.196 (fleet battles stage 1): bigger hangars, so decking one out with
## fighters is worth it.
const CAPITALS := {
	"leviathan": {"places": 4, "m": 0, "cls": "carrier"},
	"bastion": {"places": 3, "m": 0, "cls": "battleship"},
	"monarch": {"places": 6, "m": 1, "cls": "carrier"},
	"worldbreaker": {"places": 8, "m": 2, "cls": "dreadnought"},
	"derrick": {"places": 2, "m": 0, "cls": "cruiser"},          # a drill rig: room for a couple of runabouts
	"gyrfalcon": {"places": 2, "m": 0, "cls": "battleship"},
	"claymore": {"places": 2, "m": 0, "cls": "battleship"},
	"margrave": {"places": 3, "m": 0, "cls": "dreadnought"},     # a bay in each flank
	"clydesdale": {"places": 4, "m": 1, "cls": "carrier"},       # a heavy lifter: one tank bay is a hangar
}
const PLACES := {"S": 1, "M": 2}
const PARK_SPEED := 30.0        # slower than this counts as parked
const RECOVER_R := 170.0        # fly this close to the parked capital (over its deck) to land aboard
const RECOVER_SPEED := 90.0     # and this slow
const REARM_R := 340.0          # after a launch, fly this far out before you can land back
const LAUNCH_OUT := 200.0       # a launched ship leaves the bay this far out
## Flight scale of a hull class (voxel_world.gd FLIGHT_K), for the parked hull.
const FLIGHT_K := {"S": 0.7, "M": 0.9, "L": 1.15, "XL": 1.5, "X": 1.9}

var armed := true

func _init(game):
	g = game

func store_default() -> Dictionary:
	return {"stowed": {}, "parked": {}, "spawn": false, "launches": 0, "recovered": 0}

func st() -> Dictionary:
	return g.stores.section(self)

# ------------------------------------------------------------ hulls

func key_of(i: int) -> String:
	return str(g.db.hull(i).key)

func cls_of(i: int) -> String:
	return str(g.db.hull(i).get("cls", "S"))

static func is_capital_key(key: String) -> bool:
	return CAPITALS.has(key)

func is_capital(i: int) -> bool:
	return i >= 0 and i < g.db.data.HULLS.size() and CAPITALS.has(key_of(i))

## The capital you are flying (or -1).
func flying_capital() -> int:
	var i := int(g.S.hull_id)
	return i if is_capital(i) else -1

func places(cap: int) -> int:
	return int(CAPITALS.get(key_of(cap), {}).get("places", 0))

func stowed(cap: int) -> Array:
	var s: Dictionary = st().stowed
	return s.get(str(cap), [])

## Copies of hull i stowed across every capital's hangar (a hangar may hold
## several copies of one small ship: ownership.gd).
func stowed_count(i: int) -> int:
	var n := 0
	var s: Dictionary = st().stowed
	for k in s:
		n += (s[k] as Array).count(i)
	return n

func places_used(cap: int) -> int:
	var n := 0
	for i in stowed(cap):
		n += int(PLACES.get(cls_of(int(i)), 2))
	var pk: Dictionary = st().parked
	if not pk.is_empty() and int(pk.hull) == cap and int(pk.get("out", -1)) >= 0:
		n += int(PLACES.get(cls_of(int(pk.out)), 2))
	return n

func m_used(cap: int) -> int:
	var n := 0
	for i in stowed(cap):
		if cls_of(int(i)) == "M":
			n += 1
	var pk: Dictionary = st().parked
	if not pk.is_empty() and int(pk.hull) == cap and int(pk.get("out", -1)) >= 0 and cls_of(int(pk.out)) == "M":
		n += 1
	return n

## Which capital holds this hull in its hangar (-1: none).
func carrier_of(i: int) -> int:
	var s: Dictionary = st().stowed
	for k in s:
		if (s[k] as Array).has(i):
			return int(k)
	return -1

## Why a hull can't go into this capital's hangar ("" = it can).
func stow_lock(cap: int, i: int) -> String:
	if not is_capital(cap):
		return "Only capital ships have a hangar"
	if not g.S.hull_owned.has(i):
		return "You don't own it"
	if i == cap or i == int(g.S.hull_id):
		return "That's the ship you're flying"
	if is_capital(i):
		return "Capitals don't fit in a hangar"
	if g.ownership.free_copies(i) <= 0:
		if g.ownership.ready_copies(i) <= 0:
			return g.ownership.claim_note(i)
		return "Already in a hangar" if g.ownership.copies(i) <= 1 else "Every copy is stowed or flying"
	if g.purchases.get("rentals") != null and g.purchases.rentals.is_rented(i):
		return "Rented ships can't be stowed"
	var c := cls_of(i)
	if not PLACES.has(c):
		return "Too big: the hangar takes S ships%s" % (" and M ships" if int(CAPITALS[key_of(cap)].m) > 0 else "")
	if c == "M" and m_used(cap) >= int(CAPITALS[key_of(cap)].m):
		return "No M deck" if int(CAPITALS[key_of(cap)].m) == 0 else "The M deck is taken"
	if places_used(cap) + int(PLACES[c]) > places(cap):
		return "Hangar full"
	return ""

func stow(cap: int, i: int) -> bool:
	if stow_lock(cap, i) != "":
		return false
	var s: Dictionary = st().stowed
	if not s.has(str(cap)):
		s[str(cap)] = []
	s[str(cap)].append(i)
	return true

func unstow(cap: int, i: int) -> bool:
	var s: Dictionary = st().stowed
	if not s.has(str(cap)) or not (s[str(cap)] as Array).has(i):
		return false
	s[str(cap)].erase(i)
	return true

## Owned hulls that could go into this capital's hangar right now.
func stowable(cap: int) -> Array:
	var out: Array = []
	for i in g.S.hull_owned:
		var j := int(i)
		if g.ownership.free_copies(j) > 0 and not is_capital(j) and PLACES.has(cls_of(j)):
			out.append(j)
	return out

# ----------------------------------------------------------- parked

func parked() -> Dictionary:
	return st().parked

func is_parked() -> bool:
	return not parked().is_empty()

## The parked capital's warship in its world ({} when not there).
func carrier() -> Dictionary:
	var pk := parked()
	if pk.is_empty():
		return {}
	var wi := int(pk.wi)
	if wi < 0 or wi >= g.S.worlds.size():
		return {}
	for o in g.S.worlds[wi].get("warships", []):
		if o.get("flagship", false):
			return o
	return {}

func parked_name() -> String:
	return str(g.db.hull(int(parked().hull)).name) if is_parked() else ""

## Why you can't launch from the flight deck right now ("" = you can).
func launch_lock(i: int) -> String:
	var cap := flying_capital()
	if cap < 0:
		return "Fly your capital to launch from its deck"
	if not stowed(cap).has(i):
		return "Not in this hangar"
	if g.get("battle") != null and g.battle.prep > 0.0:
		return "Being readied: %d s" % ceili(g.battle.prep)
	if g.get("exchange") != null and g.exchange.inside() and not aboard_in_space():
		return "Undock first: launch in space"
	if (g.S.velocity as Vector2).length() > PARK_SPEED and not g.ship.autopilot:
		return "Bring the ship to a stop first"
	if g.get("law") != null and g.law.in_prison():
		return "Not from a prison yard"
	return ""

## True while you walk the capital in space (not docked).
func aboard_in_space() -> bool:
	return g.get("aboard") != null and g.aboard.active()

## Launch a stowed ship from the flight deck: the capital parks here.
func launch(i: int) -> bool:
	if launch_lock(i) != "":
		return false
	var cap := flying_capital()
	var wi := int(g.S.current)
	var p: Vector2 = g.S.player
	var a := float(g.S.facing)
	unstow(cap, i)
	# the copy you take may be out as a wingman: you fly it instead
	for o in wing_out():
		if int(o.bay_wing) == i and wing_out().filter(func(x): return int(x.bay_wing) == i).size() > stowed_count(i):
			g.S.worlds[wi].warships.erase(o)
			break
	st().parked = {"hull": cap, "wi": wi, "p": [p.x, p.y], "a": a, "cargo": (g.S.cargo as Array).duplicate(), "out": i, "fuel": float(g.S.fuel)}
	var c: Dictionary = CAPITALS[key_of(cap)]
	var s: Dictionary = g.combat.spawn(wi, "you", str(c.cls), p)
	s.flagship = true
	s.scripted = true
	s.a = a
	s.model = "vx_ship_" + key_of(cap)
	s.sc = float(FLIGHT_K.get(cls_of(cap), 1.5))
	s.state = "parked"
	st().parked.id = int(s.id)
	for k in range(g.S.cargo.size()):
		g.S.cargo[k] = 0
	g.ship.autopilot = false
	g.S.hull_id = i
	g.ship.compute()
	g.rebuild_companions()
	g.S.fuel = g.fuel.cap()
	# out of the side bay, already moving away from the hull
	var out := Vector2.from_angle(a + PI * 0.5)
	g.S.player = p + out * LAUNCH_OUT
	g.S.velocity = out * 60.0
	g.S.facing = (out).angle()
	armed = false
	st().launches = int(st().launches) + 1
	st().spawn = bool(st().spawn)
	g.notify("%s launched from the %s. Fly back alongside and press %s to land aboard" % [str(g.db.hull(i).name), str(g.db.hull(cap).name), g.controls.prompt("use")], Color("#8fe07a"))
	return true

## The small ship back into its bay; you fly (and walk) the capital again.
func recover() -> bool:
	var pk := parked()
	if pk.is_empty():
		return false
	var s := carrier()
	var cap := int(pk.hull)
	var small := int(g.S.hull_id)
	var merged: Array = (pk.get("cargo", []) as Array).duplicate()
	while merged.size() < g.S.cargo.size():
		merged.append(0)
	for k in range(g.S.cargo.size()):
		merged[k] = int(merged[k]) + int(g.S.cargo[k])
	var p := Vector2(float(pk.p[0]), float(pk.p[1]))
	var a := float(pk.a)
	if not s.is_empty():
		p = s.p
		a = float(s.a)
		g.S.worlds[int(pk.wi)].warships.erase(s)
	st().parked = {}
	recall_wing()
	if g.S.hull_owned.has(small) and small != cap and not is_capital(small) and g.ownership.at_hand(small) >= 1:
		var lst: Dictionary = st().stowed
		if not lst.has(str(cap)):
			lst[str(cap)] = []
		lst[str(cap)].append(small)
	g.S.hull_id = cap
	g.ship.compute()
	g.rebuild_companions()
	g.S.cargo = merged
	g.S.player = p
	g.S.facing = a
	g.S.velocity = Vector2.ZERO
	g.S.fuel = maxf(float(g.S.fuel), float(pk.get("fuel", 0.0)))
	st().recovered = int(st().recovered) + 1
	g.notify("Landed aboard the %s: %s back in the hangar" % [str(g.db.hull(cap).name), str(g.db.hull(small).name)], Color("#8fe07a"))
	return true

## Tip your ore into the parked capital's hold (mining camp).
func unload_to_parked() -> int:
	var pk := parked()
	if pk.is_empty():
		return 0
	var room: int = int(g.db.hull(int(pk.hull)).get("cargo", 100)) * 3 - int(g.total(pk.cargo))
	var moved := 0
	for k in range(g.S.cargo.size()):
		var n := mini(int(g.S.cargo[k]), room - moved)
		if n <= 0:
			continue
		while (pk.cargo as Array).size() <= k:
			pk.cargo.append(0)
		pk.cargo[k] = int(pk.cargo[k]) + n
		g.S.cargo[k] = int(g.S.cargo[k]) - n
		moved += n
	if moved > 0:
		g.notify("%d ore into the %s's hold" % [moved, parked_name()], Color("#8fe07a"))
	return moved

func step(dt: float, unload := false):
	if g.get("battle") != null:
		g.battle.prep = maxf(0.0, g.battle.prep - dt)
	step_wing(dt)
	var pk := parked()
	if pk.is_empty():
		return
	var s := carrier()
	if int(g.S.current) != int(pk.wi) or s.is_empty():
		return
	# parked: it holds station and keeps its nose where you left it
	s.p = Vector2(float(pk.p[0]), float(pk.p[1]))
	s.a = float(pk.a)
	if g.scenes.in_mode() or g.scenes.busy():
		return
	var d: float = (g.S.player as Vector2).distance_to(s.p)
	if not armed:
		armed = d > REARM_R
		return
	if unload and d < RECOVER_R * 1.5 and g.total(g.S.cargo) > 0:
		unload_to_parked()
	# v0.58: landing aboard is the interact key (src/flight/interact.gd):
	# recover_range() shows the prompt, recover_now() lands you
	if bool(g.settings.get("auto_dock", false)) and recover_range() and recover_held() == "":
		recover_now()

## Close enough to the parked capital to land aboard (the interact prompt).
func recover_range() -> bool:
	var pk := parked()
	if pk.is_empty() or not armed or int(g.S.current) != int(pk.wi):
		return false
	var s := carrier()
	return not s.is_empty() and (g.S.player as Vector2).distance_to(s.p) < RECOVER_R

## Why you can't land aboard yet ("" = you can).
func recover_held() -> String:
	if float(g.S.get("relaunch", 0.0)) > 0.0:
		return "Your ship is still being replaced"
	if (g.S.velocity as Vector2).length() >= RECOVER_SPEED:
		return "Slow down to land aboard"
	return ""

## Land aboard the parked capital and walk its flight deck.
func recover_now() -> bool:
	if not recover_range() or recover_held() != "":
		return false
	armed = false
	if recover():
		if g.get("aboard") != null:
			g.aboard.enter({"at_bay": true})
		return true
	return false

## combat.destroy: the parked capital was lost.
func on_lost(s: Dictionary):
	if not s.get("flagship", false):
		return
	var pk := parked()
	if pk.is_empty():
		return
	var cap := int(pk.hull)
	var nm: String = str(g.db.hull(cap).name)
	st().parked = {}
	st().spawn = false
	recall_wing()
	sink_hangar(cap)
	var on_ship: Array = g.losses.clear_ship(cap)
	var c: Dictionary = g.ownership.file(cap)
	var how := ("claim paid, back at your base in %s" % g.ownership.clock(float(c.get("left", 0.0)))) if bool(c.get("paid", false)) else ("claim filed: pay ₢%s to start it" % g.fmt(float(c.get("fee", 0.0))))
	g.combat.alert("Your %s was destroyed. Insurance %s" % [nm, how], Color("#ff5a4a"))
	if not on_ship.is_empty():
		g.losses.tell("%s destroyed" % nm, "You weren't aboard. What you kept there was.", [], on_ship)

## A capital went down with these ships in its hangar: each gets a claim.
func sink_hangar(cap: int):
	for i in stowed(cap).duplicate():
		g.ownership.file(int(i))
	st().stowed.erase(str(cap))

# ------------------------------------------------------------ bay wingmen

## v0.196 (fleet battles stage 1): in a fight, the ships stowed in your
## capital's hangar launch with hired AI pilots as your wingmen, while you fly
## the capital or a ship launched from it (merc.step_wing flies them beside
## you). They land back aboard once the fight is over, and when you dock,
## jump or land aboard. A wingman shot down goes through an insurance claim
## like any ship you own (ownership.gd) and leaves the hangar until it is back.
const WING_R := 1200.0          # a foe this close to you starts the fight
const WING_CALM := 15.0         # seconds with no foe near before they land back
const WING_OUT := 70.0          # they launch this far from the capital
var wing_calm := 0.0
var wing_wi := -1

## The capital whose bay flies with you: the one you fly, or the one parked
## in this system (-1: none).
func wing_capital() -> int:
	var cap := flying_capital()
	if cap >= 0:
		return cap
	var pk := parked()
	if not pk.is_empty() and int(pk.wi) == int(g.S.current) and not carrier().is_empty():
		return int(pk.hull)
	return -1

## Your bay wingmen in the air in this system.
func wing_out() -> Array:
	var wi := int(g.S.current)
	if wi < 0 or wi >= g.S.worlds.size():
		return []
	return (g.S.worlds[wi].get("warships", []) as Array).filter(func(o): return o.has("bay_wing"))

## The warship class a bay ship fights as.
func wing_cls(i: int) -> String:
	if cls_of(i) == "M":
		return "gunship"
	return "interceptor" if str(g.db.hull(i).get("role", "")).to_lower().contains("intercept") else "fighter"

## Stowed ships not yet in the air.
func wing_ready(cap: int) -> Array:
	var left: Array = stowed(cap).duplicate()
	for o in wing_out():
		left.erase(int(o.bay_wing))
	return left

func foe_near() -> bool:
	var wi := int(g.S.current)
	if wi < 0 or wi >= g.S.worlds.size():
		return false
	for e in g.S.worlds[wi].get("warships", []):
		if not e.get("disabled", false) and g.combat.foe_of_player(e) and (e.p as Vector2).distance_to(g.S.player) < WING_R:
			return true
	return false

## Launch every stowed ship not yet out as an AI wingman. Returns how many.
func launch_wing() -> int:
	var cap := wing_capital()
	if cap < 0:
		return 0
	var left := wing_ready(cap)
	if left.is_empty():
		return 0
	var wi := int(g.S.current)
	var at: Vector2 = g.S.player if flying_capital() >= 0 else carrier().p
	for n in range(left.size()):
		var i := int(left[n])
		var s: Dictionary = g.combat.spawn(wi, "you", wing_cls(i), at + Vector2.from_angle(TAU * float(n) / float(left.size())) * WING_OUT)
		s.bay_wing = i
		s.own = i
		s.bay_cap = cap
		s.scripted = true
		s.from = "bay"          # no automatic shipyard reinforcement (combat.destroy)
		s.model = "vx_ship_" + key_of(i)
		s.sc = float(FLIGHT_K.get(cls_of(i), 0.7))
		s.wing_name = str(g.db.hull(i).name)
	wing_wi = wi
	wing_calm = 0.0
	g.notify("%d ship%s launch from the %s's bay as your wingmen" % [left.size(), "" if left.size() == 1 else "s", str(g.db.hull(cap).name)], Color("#8fe07a"))
	if g.get("audio") != null:
		g.audio.play("launch", g.S.player)
	return left.size()

## Every bay wingman back aboard (they stay in the hangar's list).
func recall_wing() -> int:
	var n := 0
	for w in g.S.worlds:
		if w.get("stub", false) or not w.has("warships"):
			continue
		for o in (w.warships as Array).duplicate():
			if o.has("bay_wing"):
				w.warships.erase(o)
				n += 1
	wing_wi = -1
	wing_calm = 0.0
	return n

func step_wing(dt: float):
	var cap := wing_capital()
	var docked: bool = g.get("exchange") != null and g.exchange.inside() and not aboard_in_space()
	var out := wing_out()
	if wing_wi >= 0 and wing_wi != int(g.S.current):
		recall_wing()     # they jump with you: back in the bay
		return
	if cap < 0 or docked:
		if not out.is_empty():
			recall_wing()
		return
	if foe_near():
		wing_calm = 0.0
		if not wing_ready(cap).is_empty():
			launch_wing()
	elif not out.is_empty():
		wing_calm += dt
		if wing_calm >= WING_CALM:
			var n := recall_wing()
			g.notify("Fight over: %d wingm%s back aboard the %s" % [n, "an lands" if n == 1 else "en land", str(g.db.hull(cap).name)], Color("#8fd8ff"))

## combat.destroy: a bay wingman was shot down.
func on_wing_lost(s: Dictionary):
	var i := int(s.bay_wing)
	var cap := int(s.get("bay_cap", -1))
	if not unstow(cap, i) and carrier_of(i) >= 0:
		unstow(carrier_of(i), i)
	var c: Dictionary = g.ownership.file(i)
	var how := ("back at your base in %s" % g.ownership.clock(float(c.get("left", 0.0)))) if bool(c.get("paid", false)) else "claim unpaid"
	g.combat.alert("Your wingman's %s went down: the pilot ejected. Insurance claim filed, %s" % [str(g.db.hull(i).name), how], Color("#ff8a4a"), false)

# ------------------------------------------------------------ med bay

## Rest in the capital's bunk or med bay: you wake aboard if you go down.
func set_spawn() -> bool:
	if flying_capital() < 0:
		return false
	st().spawn = true
	return true

## The pilot went down while the capital was parked with its med bay set as
## your spawn: wake aboard it instead of at a station. Returns true when it
## took over the respawn. `force`: an escape pod brings you here whatever
## your spawn is (fleet_battle.gd).
func respawn_aboard(force := false) -> bool:
	var pk := parked()
	if pk.is_empty() or not (force or bool(st().spawn)):
		return false
	var s := carrier()
	if s.is_empty():
		return false
	if int(pk.wi) != int(g.S.current) and not g.travel(int(pk.wi)):
		return false
	var cargo: Array = (pk.get("cargo", []) as Array).duplicate()
	var p: Vector2 = s.p
	var a := float(s.a)
	g.S.worlds[int(pk.wi)].warships.erase(s)
	st().parked = {}
	# v0.196: the lost small ship is in an insurance claim (ownership.gd);
	# once it is back it waits at your base, ready to stow again
	recall_wing()
	g.S.hull_id = int(pk.hull)
	g.ship.compute()
	g.rebuild_companions()
	while cargo.size() < g.S.cargo.size():
		cargo.append(0)
	g.S.cargo = cargo
	g.S.player = p
	g.S.facing = a
	g.S.velocity = Vector2.ZERO
	g.S.relaunch = 0.0
	g.S.fuel = maxf(float(g.S.fuel), float(pk.get("fuel", 0.0)))
	return true

func hud_text() -> String:
	if not is_parked():
		return ""
	var s := carrier()
	if s.is_empty() or int(g.S.current) != int(parked().wi):
		return "%s PARKED IN %s" % [parked_name().to_upper(), str(g.db.planets[int(parked().wi)].name).to_upper()]
	return "%s %dm" % [parked_name().to_upper(), int((g.S.player as Vector2).distance_to(s.p))]

func career_lines() -> Array:
	var s := st()
	var out: Array = ["Flagship", "Launches %d  //  landings aboard %d" % [int(s.launches), int(s.recovered)]]
	if is_parked():
		out.append("%s parked at %s" % [parked_name(), str(g.db.planets[int(parked().wi)].name)])
	return out
