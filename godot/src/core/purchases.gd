extends RefCounted
## Player purchases and fitting: upgrades, drones and vehicles, hulls,
## equipment, loadouts, companions and station relocation. Split out of
## game.gd, which keeps forwarders with the same names.

const Game := preload("res://game.gd")
const Refit := preload("res://src/core/refit.gd")

var g: Game
var refit   # src/core/refit.gd: paint schemes and small mods per hull
var rentals # src/core/rentals.gd: hulls hired from the sales hall (v0.25)

func _init(game):
	g = game
	refit = Refit.new(game)
	rentals = preload("res://src/core/rentals.gd").new(game)
	game.add_child(rentals)

func buy_upgrade(key: String) -> bool:
	return g.ups.buy(key)

## Company upgrades cost credits plus crafting materials from level 2 on; the
## material climbs the tiers as the level rises (ship marks: core/upgrades.gd).


func upgrade_mats(lvl: int) -> Dictionary:
	var e: Array = g.UPGRADE_MATS[clampi(lvl, 0, g.UPGRADE_MATS.size() - 1)]
	if e.is_empty():
		return {}
	for i in range(g.db.res_count):
		if str(g.db.res(i).name) == str(e[0]):
			return {str(i): int(e[1])}
	return {}


func unit_discount(kind: int) -> float:
	var n := 0
	for b in g.world().structures:
		if b.key in ["factory", "dronefab"]:
			n += 1
	var d := minf(0.4, n * 0.1)
	if g.db.unit(kind).role in ["capital", "platform"] and g.mega_done("orbital_shipyard"):
		d += 0.2
	return d


func unit_cost(kind: int) -> int:
	var u: Dictionary = g.db.unit(kind)
	var count := 0
	var seen := {}
	for wl in [g.world(), g.S.worlds[g.base.st().wi] if g.base != null else g.world()]:
		if seen.has(wl.planet):
			continue
		seen[wl.planet] = true
		for x in wl.units:
			if int(x.kind) == kind and (not x.get("companion", false) or x.get("hired", false)):
				count += 1
	# The first few of each kind stay cheap, then a steep quadratic term and a
	# compounding 2.5% per unit take over, so mass fleets get expensive fast and
	# upgrades (Drone engineering) are the better path.
	var k := float(u.grow) - 1.0
	var mult := (1.0 + k * count + k * k * count * count * 0.3) * pow(1.025, count)
	return roundi(float(u.price) * mult / 5.0) * 5 * (1.0 - g.unit_discount(kind))


func unit_lock(kind: int) -> String:
	var u: Dictionary = g.db.unit(kind)
	# v0.66: vehicles are sold in some places only (plans.gd sold_lock)
	var sl: String = g.plans.sold_lock(str(u.get("sold", "")))
	if sl != "":
		return sl
	if u.has("needs"):
		var ok := false
		for b in g.world().structures:
			if b.key == u.needs:
				ok = true
		if not ok:
			return "Needs a " + g.db.struct_by_key[u.needs].name + " here"
	if g.world().units.size() >= 400:
		return "Planet fleet limit (400)"
	return ""


func buy_unit(kind: int, fleet_i := 0) -> bool:
	if g.unit_lock(kind) != "":
		return false
	var u: Dictionary = g.db.unit(kind)
	if not g.industry.pay(g.unit_cost(kind), u.get("mats", {})):
		return false
	# v0.23: new vehicles are delivered to your home base and park there
	var w: Dictionary = g.S.worlds[g.base.st().wi] if g.base != null and int(g.base.st().wi) >= 0 else g.world()
	w.units.append(g.fleet.new_unit(kind, Vector2.ZERO, fleet_i))
	if u.key == "carrier":
		for j in range(4 if g.has_plan("carrier") else 2):
			w.units.append(g.fleet.new_unit(j % 2, Vector2.ZERO, fleet_i))
	g.audio.play("build", Vector2.ZERO)
	return true


func hull_cost(i: int) -> float:
	var h: Dictionary = g.db.hull(i)
	var c := float(h.price)
	# v0.26: the station's owner discounts ships for Friendly pilots and up
	if g.get("reputation") != null:
		c = roundf(c * (1.0 - g.reputation.discount_here()))
		c = roundf(c * (1.0 - g.wranks.discount(i)))      # a war fleet's commission price
	if g.get("harbour") != null:
		c = roundf(c * (1.0 - g.harbour.discount(i)))     # half of its maker's ships are yours
	for w in g.S.worlds:
		for b in w.structures:
			if b.key == "shipyard":
				c *= 0.9
				return c * (0.75 if g.mega_done("orbital_shipyard") else 1.0)
	return c * (0.75 if g.mega_done("orbital_shipyard") else 1.0)


## v0.24: every ship is for sale for credits alone, no parts, but for the
## few you can only earn (careers/laurels.gd).
func hull_lock(i: int) -> String:
	if g.first_ship.sales_lock() != "":
		return g.first_ship.sales_lock()
	if retired(i):
		return "No longer built"
	return g.laurels.lock(i)

## A hull nobody sells any more (the Skiff, once every pilot's first ship).
func retired(i: int) -> bool:
	return i != int(g.db.starter) and not g.db.hull(i).has("earned") and float(g.db.hull(i).get("price", 0.0)) <= 0.0

## Does a yard or the Wristlink list this hull at all?
func listed(i: int) -> bool:
	return not retired(i) or g.S.hull_owned.has(i)

# ------------------------------------------------------------ insurance

## v0.196 (fleet battles stage 1): every ship you own is insured. Losing one
## files a claim in careers/ownership.gd: a tenth of its price and a wait by
## its size. The old one-off fee (8%) is gone; old saves' uninsured ships are
## covered for free.

func hull_value(i: int) -> float:
	var h: Dictionary = g.db.hull(i)
	return float(h.get("rebuy", h.price))

## The claim fee if this ship is lost (old name kept for callers).
func insure_fee(i: int) -> float:
	return g.ownership.fee(i) if g.get("ownership") != null else 0.0

## Every owned ship is insured; rented ones are the hire firm's.
func insured(i: int) -> bool:
	return i == g.db.starter or (g.S.hull_owned.has(i) and not rentals.is_rented(i))

func insure(_i: int) -> bool:
	return false

## On death: the ship you flew goes into an insurance claim. Fly another copy
## of it if one is at hand, else switch to the best ship you can fly (the
## starter at worst). Returns the lost hull's name when you had to switch,
## else "".
func lose_uninsured() -> String:
	var i := int(g.S.hull_id)
	if rentals.is_rented(i):
		return rentals.on_lost()
	if g.get("ownership") == null or g.ownership.is_starter(i):
		return ""
	if g.get("flagship") != null and g.flagship.is_capital(i):
		g.flagship.recall_wing()
		g.flagship.sink_hangar(i)      # the ships in it go down too
	g.ownership.file(i)
	if g.ownership.at_hand(i) > 0:
		return ""
	var nm: String = g.db.hull(i).name
	if not g.S.hull_owned.has(g.db.starter):
		g.S.hull_owned.append(g.db.starter)
	g.S.hull_id = g.ownership.best_at_hand(i)
	g.ship.compute()
	g.rebuild_companions()
	return nm


## Ships are sold in capital cities (audit v0.71): landed at a capital's
## city (its maker showroom), or inside the walkable Sales Hall, which you
## walk into from the city showroom (v0.77). A war rank adds the warships of
## the fleet that runs the station (war_ranks.gd hulls()). v0.91.1: every station's yard
## also sells a range of small (class S) ships (station_hulls()); medium and
## larger hulls are only ever sold on planets.
func hull_sold_here(hid := -1) -> bool:
	var ld = g.get("landing")
	if ld != null and ld.has_method("landed_site") and str(ld.landed_site()).begins_with("city_"):
		return true
	var sc = g.get("scenes")
	if sc != null and sc.has_method("in_mode") and sc.in_mode() and str(sc.mode) == "sales_hall":
		return true
	var room = g.exchange.node if g.get("exchange") != null else null
	if room != null and room.has_method("display_of"):       # the hall at a station's own sales stop (tube_deck.gd)
		return true
	return hid >= 0 and docked_at_station() and (station_hulls(int(g.S.current)).has(hid) or g.wranks.hulls(int(g.S.current)).has(hid))

## Small work ships and light fighters a station yard may stock (hull keys).
## Only class S hulls: anything bigger is sold on planets.
const WORKBOATS := ["prospector", "mule", "cutter", "pilgrim", "barnacle", "halyard", "badger", "petrel", "drover", "limpet", "cuttle"]
const FIGHTERS := ["sparrow", "kestrel", "hound", "talon", "swift", "vesper", "gemini", "starling", "flint", "tusker", "stiletto", "partisan", "tern", "mistral", "sirocco", "katar", "glaive"]
## How many of each a station stocks, by its system's security: Core yards
## lean to work boats, the Frontier and Outer Rim to fighters. Four in all,
## so the yard's six displays keep room for insurance (shop_items.gd).
const STATION_MIX := {"core": [3, 1], "frontier": [2, 2], "outer": [1, 3]}

## Small ships this planet's station sells (hull ids): work boats first, then
## fighters, picked per system.
func station_hulls(wi: int) -> Array:
	if wi < 0 or g.get("universe") == null or not g.universe.has_station(wi):
		return []
	var mix: Array = STATION_MIX.get(g.universe.security_of_planet(wi), [3, 1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7717 + g.db.system_of(wi) * 131
	return _pick(WORKBOATS, int(mix[0]), rng) + _pick(FIGHTERS, int(mix[1]), rng)

## Old name (v0.77), kept for callers.
func station_fighters(wi: int) -> Array:
	return station_hulls(wi)

func _pick(keys: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var ids: Array = []
	for k in keys:
		var i: int = _hull_id(k)
		if i >= 0 and str(g.db.hull(i).get("cls", "S")) == "S":
			ids.append(i)
	for j in range(ids.size() - 1, 0, -1):
		var r := rng.randi_range(0, j)
		var tmp = ids[j]
		ids[j] = ids[r]
		ids[r] = tmp
	return ids.slice(0, n)

func _hull_id(key: String) -> int:
	for i in range(g.db.data.HULLS.size()):
		if str(g.db.hull(i).key) == key:
			return i
	return -1

## Docked at a station exchange (its hangar or concourse), not your own base.
func docked_at_station() -> bool:
	var ex = g.get("exchange")
	if ex == null or not ex.inside():
		return false
	var n = ex.get("node")
	return n == null or not ("opts" in n and bool(n.opts.get("home", false)))

## Where the nearest hull dealer is, for a refused purchase.
func hull_market_note() -> String:
	var wi: int = g.db.capital_planet(g.db.system_of(int(g.S.current)))
	var fs := station_hulls(int(g.S.current))
	if not fs.is_empty() and docked_at_station():
		return "This station sells only small ships (%s); medium and larger hulls are sold on planets: land at %s on %s" % [", ".join(fs.map(func(i): return str(g.db.hull(i).name))), g.sites.capitals.city_name(g.db.system_of(wi)) if g.get("sites") != null else "the capital city", str(g.db.planets[wi].name)]
	return "Ships are sold in capital cities: land at %s on %s" % [g.sites.capitals.city_name(g.db.system_of(wi)) if g.get("sites") != null else "the capital city", str(g.db.planets[wi].name)]

## v0.177 what buying hull i costs in all: the ship and its bay in your
## base's hangar (home.bay_fee; nothing once you own it).
func buy_cost(i: int) -> float:
	return g.hull_cost(i) + bay_fee(i)

func bay_fee(i: int) -> float:
	return g.home.bay_fee(i) if g.get("home") != null else 0.0

## "+ 12,000 CR bay" for the dealer's price lines ("" when free).
func bay_text(i: int) -> String:
	var f := bay_fee(i)
	return "" if f <= 0.0 else "  + ₢%s bay" % g.fmt(f)

func select_hull(i: int) -> bool:
	var h: Dictionary = g.db.hull(i)
	if not g.S.hull_owned.has(i):
		if g.hull_lock(i) != "" or not g.industry.pay(buy_cost(i), {}):
			return false
		g.S.hull_owned.append(i)
		g.logbook.came(i, "Bought new for ₢%s." % g.fmt(g.hull_cost(i)))
		g.audio.play("upgrade", g.S.player)
	if i != int(g.S.hull_id) and g.get("ownership") != null and g.ownership.ready_copies(i) <= 0:
		g.notify("Your %s: %s" % [str(h.name), g.ownership.claim_note(i)], Color("#ff8a4a"))
		return false
	if g.get("flagship") != null and g.flagship.is_parked() and int(g.flagship.parked().hull) == i:
		g.notify("Your %s is parked out in %s: fly back to it to board" % [str(h.name), str(g.db.planets[int(g.flagship.parked().wi)].name)], Color("#ff8a4a"))
		return false
	var old := int(g.S.hull_id)
	g.S.hull_id = i
	g.ship.compute()
	if g.total(g.S.cargo) > int(g.ship.st.cap):
		g.S.hull_id = old
		g.ship.compute()
		g.notify("Unload your cargo before switching to a smaller hold")
		return false
	if g.get("flagship") != null and g.flagship.carrier_of(i) >= 0 and g.ownership.at_hand(i) < 1:
		g.flagship.unstow(g.flagship.carrier_of(i), i)     # out of its capital's hangar (no other copy at hand)
	if g.get("pilot") != null:
		g.pilot.clamp_rack()
	g.rebuild_companions()
	return true


func equip_lock(slot: String, i: int) -> String:
	var m: Dictionary = g.db.eq(slot, i)
	if g.S.owned[slot].has(i):
		return ""
	if m.get("craft", 0):
		if m.has("plan") and not g.has_plan(str(m.plan)):
			return "Needs the " + str(g.plans.def(str(m.plan)).get("name", "blueprint"))
		return "Craft it at Ship > Recipes (X)"
	# v0.66: gear is sold in some places only (plans.gd sold_lock)
	return g.plans.sold_lock(str(m.get("sold", "")))


func equip(slot: String, i: int) -> bool:
	var m: Dictionary = g.db.eq(slot, i)
	if g.equip_lock(slot, i) != "":
		return false
	var owned: Array = g.S.owned[slot]
	if not owned.has(i):
		if not g.industry.pay(float(m.cost), m.get("mats", {})):
			return false
		owned.append(i)
	var old := int(g.S.equipment[slot])
	g.S.equipment[slot] = i
	if g.get("sites") != null:
		g.sites.capitals.makes.clear_fit(slot)     # a shop fit replaces a local make
	g.ship.compute()
	if g.total(g.S.cargo) > int(g.ship.st.cap):
		g.S.equipment[slot] = old
		g.ship.compute()
		g.notify("Unload your cargo before fitting a smaller hold")
		return false
	if slot == "bay":
		g.rebuild_companions()
	g.audio.play("equip", g.S.player)
	return true

## Companion units follow the player: bay drones + hull drone cradles.


func rebuild_companions():
	var w := g.world()
	for u in w.units.duplicate():
		if u.get("companion", false) and not u.get("hired", false):
			g.industry.deliver(int(g.S.current), u.cargo, u.p, false)
			g.fleet.claim(int(g.S.current), u, -1)
			w.units.erase(u)
	var kinds: Array = g.db.eq("bay", int(g.S.equipment.bay)).drones.duplicate()
	var extra := int(g.db.hull(int(g.S.hull_id)).drones) + (2 if g.ship.spec("command") >= 3 else 0)
	for i in range(extra):
		kinds.append(0 if i % 2 == 0 else 1)
	for k in kinds:
		w.units.append(g.fleet.new_unit(int(k), g.S.player, 0, true))


func save_loadout(slot: int, name: String):
	g.S.loadouts[slot] = {"name": name, "hull": int(g.S.hull_id), "equipment": g.S.equipment.duplicate()}


func apply_loadout(slot: int) -> String:
	var l: Dictionary = g.S.loadouts[slot]
	if l.is_empty():
		return "Empty loadout"
	if not g.S.hull_owned.has(int(l.hull)):
		return "Hull not owned"
	g.select_hull(int(l.hull))
	var skipped: Array = []
	for k in l.equipment:
		if g.S.owned.get(k, [0]).has(int(l.equipment[k])):
			g.equip(k, int(l.equipment[k]))
		else:
			skipped.append(k)
	return "Loadout applied" + ("" if skipped.is_empty() else " (not owned: " + ", ".join(skipped) + ")")

## Station relocation along the ring (see rocks.relocate).


func relocate_cost(wi: int) -> float:
	return roundf(1500.0 * pow(g.db.rank(wi) + 1.0, 1.4))


func ring_turn_minutes(wi: int) -> float:
	var rin := float(g.rocks.ring(wi)["in"])
	return TAU / (18.0 * sqrt(1150.0 / rin) / rin) / 60.0


func relocate_station() -> bool:
	var wi := int(g.S.current)
	var cost := g.relocate_cost(wi)
	if float(g.S.credits) < cost:
		return false
	var turn: float = g.rocks.relocate(wi)
	if turn == 0.0:
		g.notify("The station is already beside the richest arc")
		return false
	g.S.credits = float(g.S.credits) - cost
	for u in g.world().units:
		g.fleet.claim(wi, u, -1)
	g.flash(Color("#b58cff"), 0.5)
	g.shake(6.0)
	g.audio.play("warp", g.S.player)
	g.notify("Station relocated %d° along the ring" % int(absf(rad_to_deg(turn))), Color("#b58cff"))
	return true
