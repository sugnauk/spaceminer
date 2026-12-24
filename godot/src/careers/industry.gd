extends RefCounted
## Corporate stock, delivery and selling, orbital structures, power grids,
## processing chains, assay labs and megastructure construction.

var g
var needed := {}        # resource index -> true while something consumes it
var needed_t := 0.0
var flow := {}          # wi -> {mined, delivered, processed} rolling rates for the overlay

const HUB_STORAGE := 400
const HUB_POWER := 8
const RING_SLOTS := 18

func _init(game):
	g = game

func storage_cap() -> int:
	var n := HUB_STORAGE
	for w in g.S.worlds:
		for b in w.structures:
			n += int(g.db.struct_by_key.get(b.key, {}).get("storage", 0))
	return n

func stock_total() -> int:
	return g.total(g.S.stock)

func is_made(i: int) -> bool:
	return str(g.db.res(i).source) == "made"

func refresh_needed():
	needed = {}
	for w in g.S.worlds:
		for b in w.structures:
			var rec := recipe_of(b)
			if not rec.is_empty():
				for k in rec.inp:
					needed[int(k)] = true
			elif b.key in ["refinery", "factory"]:
				for r2 in available_recipes(b.key):
					for k in r2.inp:
						needed[int(k)] = true
	for c in g.S.contracts.active:
		if int(c.get("res", -1)) >= 0:
			needed[int(c.res)] = true

## Delivered ore: money ores are always sold, crafting materials are always
## kept (surplus goes to your base's cargo bay when storage is full, overflow()).
func keep(i: int) -> bool:
	return not g.db.is_money(i)

## Crafting materials trade at the exchange: bought at the market price,
## sold back at half of it.
const MATERIAL_SALE := 0.5

## One economy (audit item 3, stage 1): a crafting material that trades as
## a station commodity (content.json MATERIAL_GOODS, tools/content_market.py)
## is bought out of, and sold into, the local station's real store
## (careers/market.gd): one unit of iron is 7/18 of a unit of bulk ore, one
## of steel about three units of refined alloys. You buy it from any store
## that holds the good (cheap where the station makes it, dear where it
## uses it) and sell it only where the station uses it, at that station's
## going rate for the good (stock, events, risk), so a crafter feels
## shortages and gluts like a trader does. Materials with no
## good (rare finds, the top of the chain) keep the old global price.
func material_good(i: int) -> String:
	return str(g.db.data.get("MATERIAL_GOODS", {}).get(str(i), ""))

## Units of its good that n of a material stand for.
func material_units(i: int, n: int) -> float:
	var k := material_good(i)
	if k == "":
		return 0.0
	return float(n) * float(g.db.res(i).value) / float(g.merchant.GOODS[k].price)

## The station whose store you trade materials with: this system's.
func exchange_si() -> int:
	return g.db.system_of(int(g.S.current))

## The station's rate for a linked material's good against list price:
## what a maker sells it for, or what a user values it at (0 when the
## station doesn't trade it; selling, only a user pays). It is the average over
## n units as the store empties or fills, so buying a store out and selling it
## all back never pays. ahead: units of the good a trade priced together with
## this one moves first.
func material_rate(i: int, buying: bool, n := 1, ahead := 0.0) -> float:
	var k := material_good(i)
	var si := exchange_si()
	var base := float(g.merchant.GOODS[k].price)
	var f: float = g.market.factor_over(si, k, material_units(i, n) * (-1.0 if buying else 1.0), ahead)
	if buying and g.market.role(si, k) == "sell":
		return g.merchant.buy_price(si, k, f) / (base * 0.75)
	return g.merchant.sell_price(si, k, f) / (base * 1.3)

## Why n of a material can't be bought ("" when it can).
func buy_lock(i: int, n: int) -> String:
	var k := material_good(i)
	if k == "":
		return ""
	var si := exchange_si()
	if g.market.role(si, k) == "":
		return "%s doesn't trade %s" % [g.universe.station_name(si), g.merchant.goods_name(k)]
	if g.market.stock(si, k) < material_units(i, n):
		return "%s is out of %s" % [g.universe.station_name(si), g.merchant.goods_name(k)]
	return ""

## Why n of a material can't be sold here ("" when it can).
func sell_lock(i: int, n: int) -> String:
	var k := material_good(i)
	if k == "":
		return ""
	var si := exchange_si()
	if g.market.role(si, k) != "buy":
		return "%s doesn't use %s" % [g.universe.station_name(si), g.merchant.goods_name(k)]
	if g.market.cap(si) - g.market.stock(si, k) < material_units(i, n):
		return "%s's store of %s is full" % [g.universe.station_name(si), g.merchant.goods_name(k)]
	return ""

func sell_material(i: int, n: int, wi: int, player := false) -> float:
	return g.economy.sell(i, n, wi, player) * (MATERIAL_SALE if not g.db.is_money(i) else 1.0)

## Base revamp stage 8 (replaces one economy stage 2's automatic shipping
## of plant output to station stores): what your hub can't store no longer
## sells or ships itself. Your plants' overflow, and materials your drones
## bring in when your stores are full, stand in your base's cargo bay as
## crates (careers/cargo_bay.gd deposit()); you load them into your hold
## and sell them at a station, like mined ore. A plant whose stores and bay
## are both full stops ("output full"). Money ores your drones mine
## don't sell on delivery either: they wait in the bay too, and when the bay
## is full they stay in the drone's hold (deliver() leaves them there).
## stockpiled: units put in the bay this session (live, for the panel).
var stockpiled := 0

## Put n of a material in your base's cargo bay. Returns units put.
func stockpile(i: int, n: int) -> int:
	if n <= 0 or g.get("cbay") == null:
		return 0
	var put: int = g.cbay.deposit("base", "ore:%d" % i, n)
	stockpiled += put
	return put

## Room in your hub's stores or its cargo bay for n of a material.
func output_room(i: int, n := 1) -> bool:
	var r := maxi(0, storage_cap() - stock_total())
	if g.get("cbay") != null:
		r += g.cbay.room("base", "ore:%d" % i)
	return r >= n

## What your plants can't store: into the cargo bay (process() checks
## there's room before a cycle starts). Returns units that found no room.
func overflow(i: int, n: int) -> int:
	if n <= 0:
		return 0
	return n - stockpile(i, n)

## One line on what went to the cargo bay ("" when nothing did).
func stockpile_text() -> String:
	if stockpiled <= 0:
		return ""
	return "%d units your stores couldn't hold went to your base's cargo bay this session: load them at the cargo console and sell them at a station." % stockpiled

## What each of n units costs here, bought together.
func material_buy_price(i: int, n := 1, ahead := 0.0) -> float:
	if material_good(i) != "":
		return ceilf(float(g.db.res(i).value) * maxf(material_rate(i, true, n, ahead), 0.0))
	return ceilf(g.economy.price(i, int(g.S.current)))

## What each of n units sells for at this exchange, sold together.
func material_sell_price(i: int, n := 1, ahead := 0.0) -> float:
	if material_good(i) != "":
		return float(g.db.res(i).value) * maxf(material_rate(i, false, n, ahead), 0.0) * MATERIAL_SALE
	return g.economy.price(i, int(g.S.current), true) * MATERIAL_SALE

func buy_material(i: int, n: int) -> bool:
	if g.db.is_money(i) or n <= 0:
		return false
	if storage_cap() - stock_total() < n:
		g.notify("Not enough storage for " + str(n) + " " + str(g.db.res(i).name), Color("#ff6b4a"))
		return false
	var lock := buy_lock(i, n)
	if lock != "":
		g.notify(lock, Color("#ff8a4a"))
		return false
	if not pay(material_buy_price(i, n) * n, {}):
		return false
	var k := material_good(i)
	if k != "":
		g.market.draw(exchange_si(), k, material_units(i, n))
	g.S.stock[i] = int(g.S.stock[i]) + n
	g.audio.play("deliver", Vector2.ZERO)
	return true

func sell_stock(i: int, n: int) -> float:
	n = mini(n, int(g.S.stock[i]))
	if n <= 0:
		return 0.0
	var k := material_good(i)
	var cr := 0.0
	if k != "":
		var lock := sell_lock(i, n)
		if lock != "":
			g.notify(lock, Color("#ff8a4a"))
			return 0.0
		cr = material_sell_price(i, n) * n
		g.market.fill(exchange_si(), k, material_units(i, n))
	else:
		cr = sell_material(i, n, int(g.S.current), true)
	g.S.stock[i] = int(g.S.stock[i]) - n
	g.earn(cr)
	return cr

## One economy, stage 3: what one unit of a material is worth to a crafter
## here, priced from this system's station stores. A linked material
## (MATERIAL_GOODS) costs the store's buy price where it holds the good, else
## its base value (mine it or fetch it). Money ore can't be bought: it is
## worth what this exchange would pay for it. Rare finds keep the exchange
## price. local is false when you can't buy one here. Each of n units, after
## `ahead` units of its good (material_rate()).
func local_value(i: int, n := 1, ahead := 0.0) -> Dictionary:
	if g.db.is_money(i):
		return {"cr": float(g.economy.price(i, int(g.S.current), true)), "local": false}
	if material_good(i) != "" and buy_lock(i, 1) != "":
		return {"cr": float(g.db.res(i).value), "local": false}
	return {"cr": material_buy_price(i, n, ahead), "local": true}

## A set of materials ({res index: n}) priced at local stores:
## {cr, local (every linked one is in stock here), off (names not sold here)}.
func local_cost(mats: Dictionary) -> Dictionary:
	var cr := 0.0
	var off: Array = []
	var ahead := {}
	for r in mats:
		var k := material_good(int(r))
		var v := local_value(int(r), int(mats[r]), float(ahead.get(k, 0.0)))
		cr += float(v.cr) * int(mats[r])
		if v.local:
			ahead[k] = float(ahead.get(k, 0.0)) + material_units(int(r), int(mats[r]))
		else:
			off.append(str(g.db.res(int(r)).name))
	return {"cr": cr, "local": off.is_empty(), "off": off}

## What a set of materials ({res index: n}) is short of in your stock.
func missing_of(mats: Dictionary) -> Dictionary:
	var out := {}
	for r in mats:
		var miss: int = int(mats[r]) - int(g.S.stock[int(r)])
		if miss > 0:
			out[int(r)] = miss
	return out

func buy_missing_cost(mats: Dictionary) -> float:
	var c := 0.0
	var miss := missing_of(mats)
	var ahead := {}      # {good: units the ones before it take from the same store}
	for r in miss:
		var k := material_good(int(r))
		c += material_buy_price(int(r), int(miss[r]), float(ahead.get(k, 0.0))) * int(miss[r])
		ahead[k] = float(ahead.get(k, 0.0)) + material_units(int(r), int(miss[r]))
	return c

func buy_missing_lock(mats: Dictionary) -> String:
	var miss := missing_of(mats)
	if miss.is_empty():
		return "Nothing missing"
	var n := 0
	var units := {}
	for r in miss:
		if g.db.is_money(int(r)):
			return "%s can't be bought" % str(g.db.res(int(r)).name)
		var l := buy_lock(int(r), int(miss[r]))
		if l != "":
			return l
		n += int(miss[r])
		var k := material_good(int(r))
		if k != "":
			units[k] = float(units.get(k, 0.0)) + material_units(int(r), int(miss[r]))
	for k in units:
		if g.market.stock(exchange_si(), k) < float(units[k]):
			return "%s is out of %s" % [g.universe.station_name(exchange_si()), g.merchant.goods_name(k)]
	if storage_cap() - stock_total() < n:
		return "Not enough storage"
	if float(g.S.credits) < buy_missing_cost(mats):
		return "Not enough credits"
	return ""

## Buy whatever a set of materials is short of, all or nothing (the
## crafting bench's "Buy missing"). "" when bought, else why not.
func buy_missing(mats: Dictionary) -> String:
	var lock := buy_missing_lock(mats)
	if lock != "":
		return lock
	var miss := missing_of(mats)
	for r in miss:
		buy_material(int(r), int(miss[r]))
	return ""

## Deliver a hold: keep what industry needs, sell the rest. Empties `hold`.
func deliver(wi: int, hold: Array, pos: Vector2, vis: bool, bonus := 0.0, player := false) -> float:
	var n = g.total(hold)
	if n == 0:
		return 0.0
	var revenue := 0.0
	var moved: Array = g.empty_cargo()
	var room := storage_cap() - stock_total()
	var kept := 0
	var stocked := 0
	var value := 0.0
	for i in range(hold.size()):
		var k := int(hold[i])
		if k <= 0:
			continue
		g.progress.discover(i, pos)
		var k0 := k
		if keep(i) and room > 0:
			var s := mini(k, room)
			g.S.stock[i] = int(g.S.stock[i]) + s
			room -= s
			kept += s
			k -= s
		# stage 8: no ore sells on delivery (Angus 2026-12-21): the rest waits
		# in your base's cargo bay to be sold at a station; what the bay
		# can't take stays in the hold that brought it
		if k > 0:
			var put := stockpile(i, k)
			stocked += put
			k -= put
		hold[i] = k
		moved[i] = k0 - k
		value += float(g.db.res(i).value) * (k0 - k)
	n = kept + stocked
	if n <= 0:
		return 0.0
	if g.get("jobs") != null:
		g.jobs.on_delivered(moved)
	g.S.stats.delivered = int(g.S.stats.get("delivered", 0)) + n
	g.S.stats.ore_value = float(g.S.stats.get("ore_value", 0.0)) + value   # base value delivered (balance probes)
	var f: Dictionary = flow_of(wi)
	f.delivered = float(f.delivered) + n
	if vis:
		if paying_at != null:
			# ground by the voxel grinder: its readout panel tallies the payout
			var ty: Dictionary = grind_tally.get(paying_at, {"cr": 0.0, "stock": 0, "t": 0.0})
			ty.cr = float(ty.cr) + revenue
			ty.stock = int(ty.stock) + kept
			ty.t = g.time
			grind_tally[paying_at] = ty
		else:
			if revenue > 0:
				g.float_text(pos + Vector2(0, -30), "+" + g.fmt(revenue) + " CR", Color("#ffe08a"))
			if kept > 0:
				g.float_text(pos + Vector2(0, -48), "+" + str(kept) + " to stock", Color("#9fe8ff"))
			if stocked > 0:
				g.float_text(pos + Vector2(0, -66), "+" + str(stocked) + " to the cargo bay", Color("#ffd27a"))
		g.audio.play("deliver", pos)
	if g.goals:
		if vis and paying_at != null and player:
			# the grinder readout shows the XP; no floating number
			var ty: Dictionary = grind_tally[paying_at]
			ty["xp"] = float(ty.get("xp", 0.0)) + maxf(1.0, roundf(value / 30.0))
			g.goals.on_delivered(value, pos, player, false)
		else:
			g.goals.on_delivered(value, pos, player, vis)
	return revenue

## ---- Selling ore at a station (v0.173) --------------------------------------
## Mined ore rides in your hold until you sell it on a station's market: dock,
## then unload it at your bay's services terminal (stations/hangar_ops.gd) or
## the trade terminal (ui/ui_career.gd). Your base's drop-off no longer sells
## anything: it stores the crafting materials your stores have room for and
## takes ore an extraction contract needs (dropoff_hold()). Money ores, and
## materials your stores can't take, stay aboard.
var zone_told := false          # the "sell it at a station" note, once per visit to the drop zone

## What the drop-off takes from your hold: crafting materials your stores
## have room for, plus ore an extraction contract still needs.
func dropoff_hold() -> Array:
	var out: Array = g.empty_cargo()
	var room := storage_cap() - stock_total()
	for c in g.S.worlds[int(g.S.current)].get("intake", []):
		room -= int(c.n)
	var need := {}
	for o in g.S.contracts.active:
		if str(o.get("kind", "")) == "extract" and int(o.get("rock_id", -1)) >= 0:
			need[int(o.res)] = int(need.get(int(o.res), 0)) + maxi(0, int(o.n) - int(o.get("got", 0)))
	for i in range(mini(out.size(), g.S.cargo.size())):
		var have := int(g.S.cargo[i])
		if have <= 0:
			continue
		var n := mini(have, int(need.get(i, 0)) + (maxi(0, room) if keep(i) else 0))
		if keep(i):
			room -= n
		out[i] = n
	return out

## Live play: in your drop zone, unload what the drop-off takes.
func step_dropoff(wi: int, home: Dictionary):
	if not in_drop_zone(home, g.S.player):
		zone_told = false
		return
	if g.total(g.S.cargo) <= 0:
		return
	var drop := dropoff_hold()
	var n: int = g.total(drop)
	if n > 0:
		for i in range(drop.size()):
			g.S.cargo[i] = int(g.S.cargo[i]) - int(drop[i])
		receive(wi, drop, g.S.player, home.p, not g.smoke, 0.0, true)
		g.progress.mastery_xp(n * 0.5)
		if g.ship.autopilot and g.waypoint == null:
			g.ship.autopilot = false
	elif not zone_told and not g.smoke:
		zone_told = true
		g.notify("Your ore stays in the hold: dock at a station and sell it at your bay's services terminal", Color("#ffd27a"))

## Units of ore in your hold that a station market could take.
func hold_ore() -> int:
	return g.total(g.S.cargo)

## Clean ore, from rocks you broke in the green (flight/fracture.gd), counted a
## kind in S.clean_ore as it comes aboard. A market pays at least contract money
## for it, whatever the ore: a hold full of it is worth the minutes it takes to
## fill at the rate of the ship you fly (payscale.gd). Stored or handed over it
## is ore like any other.
func clean_in(i: int) -> int:
	return mini(int(g.S.get("clean_ore", {}).get(str(i), 0)), g.refinery.raw(i))

func add_clean(i: int, n: int):
	if n <= 0:
		return
	if not g.S.get("clean_ore") is Dictionary:
		g.S["clean_ore"] = {}
	g.S.clean_ore[str(i)] = mini(int(g.S.clean_ore.get(str(i), 0)), maxi(0, int(g.S.cargo[i]) - n)) + n

func clean_price() -> float:
	var cap := maxf(1.0, float(g.ship.st.cap))
	return g.pay.rate(g.pay.flying_rank()) * (2.5 + cap / 70.0) / cap

## What the clean ore i in your hold pays on top of its market price.
func clean_extra(i: int, ahead := 0.0) -> float:
	var n := clean_in(i)
	return maxf(0.0, clean_price() - market_price(i, int(g.S.cargo[i]), ahead)) * n if n > 0 else 0.0

## What each unit of the ore i in your hold fetches on this station's market,
## sold in one lot (of n, or all of it), after `ahead` units of its good.
func hold_price(i: int, n := 0, ahead := 0.0) -> float:
	return market_price(i, n if n > 0 else int(g.S.cargo[i]), ahead) + (clean_extra(i, ahead) + g.refinery.extra(i)) / maxi(1, int(g.S.cargo[i]))

func market_price(i: int, n := 1, ahead := 0.0) -> float:
	if material_good(i) != "":
		return material_sell_price(i, maxi(1, n), ahead)
	var wi := int(g.S.current)
	return g.economy.price(i, wi, true) * (1.0 if g.db.is_money(i) else MATERIAL_SALE) * (1.0 + g.galaxy.sell_bonus(wi))

## Why this station won't take the ore i in your hold ("" when it will).
func hold_lock(i: int) -> String:
	var n := int(g.S.cargo[i])
	if n <= 0:
		return "None aboard"
	if not g.universe.has_station(int(g.S.current)):
		return "No station market here"
	return sell_lock(i, n)

## What the hold would fetch here now: {cr, n, skipped} (skipped: units this
## station won't take).
func hold_offer() -> Dictionary:
	var cr := 0.0
	var n := 0
	var skipped := 0
	var ahead := {}      # {good: units the ores before it put in the same store}
	var si := exchange_si()
	for i in range(g.S.cargo.size()):
		var k := int(g.S.cargo[i])
		if k <= 0:
			continue
		var good := material_good(i)
		var first := float(ahead.get(good, 0.0))
		var units := material_units(i, k)
		if hold_lock(i) != "" or (good != "" and g.market.cap(si) - g.market.stock(si, good) - first < units):
			skipped += k
			continue
		cr += hold_price(i, k, first) * k
		ahead[good] = first + units
		n += k
	return {"cr": roundf(cr), "n": n, "skipped": skipped}

## Unload and sell the ore in your hold on this station's market (one ore,
## or every ore the station takes when i < 0). Returns the credits paid.
func sell_hold(i := -1) -> float:
	var wi := int(g.S.current)
	var si := exchange_si()
	var cr := 0.0
	var value := 0.0
	var extra := 0.0
	var n := 0
	for r in range(g.S.cargo.size()):
		if i >= 0 and r != i:
			continue
		var k := int(g.S.cargo[r])
		if k <= 0 or hold_lock(r) != "":
			continue
		var good := material_good(r)
		var pure := clean_extra(r)
		cr += pure + g.refinery.extra(r)
		extra += pure
		if good != "":
			cr += material_sell_price(r, k) * k
			g.market.fill(si, good, material_units(r, k))
		else:
			cr += g.economy.sell(r, k, wi, true) * (1.0 if g.db.is_money(r) else MATERIAL_SALE) * (1.0 + g.galaxy.sell_bonus(wi))
		value += float(g.db.res(r).value) * k
		g.progress.discover(r, g.S.player)
		g.S.cargo[r] = 0
		g.S.get("clean_ore", {}).erase(str(r))
		g.refinery.sold(r)
		n += k
	if n <= 0:
		return 0.0
	cr = roundf(cr)
	g.earn(cr)
	g.S.stats.sold = int(g.S.stats.get("sold", 0)) + n
	g.S.stats.delivered = int(g.S.stats.get("delivered", 0)) + n
	g.S.stats.ore_value = float(g.S.stats.get("ore_value", 0.0)) + value
	var f: Dictionary = flow_of(wi)
	f.delivered = float(f.delivered) + n
	g.progress.mastery_xp(n * 0.5)
	if g.goals:
		g.goals.on_delivered(value, g.S.player, true, false)
	g.bus.emit_event("cargo_sold", {"wi": wi, "station": str(si), "res": "ore", "amount": n, "credits": cr, "illegal": false})
	if not g.smoke:
		g.notify("Sold %d ore on the %s market: +%s CR%s" % [n, g.universe.station_name(si), g.fmt(cr), " (%s of it for clean breaks)" % g.fmt(extra) if extra >= 1.0 else ""], Color("#ffd27a"))
		g.audio.play("deliver", Vector2.ZERO)
	return cr

## ---- Animated intake -------------------------------------------------------
## On the visible planet, a delivered hold is not sold instantly: it is split
## into chunks that gravity beams drag into an ore crusher. Each chunk is
## stocked or sold (through `deliver`) only once it has been crushed, so ore is
## never lost or duplicated. Off-screen, offline and test paths stay instant.
const INTAKE_MAX := 60          # queued chunks per world; past this the oldest pay out at once
## Your base hub is drawn HUB_SCALE times the station model (to scale with
## your ship); HUB_BODY_R is its solid core.
const HUB_SCALE := 2.4
const HUB_BODY_R := 105.0
const HUB_CRUSHER := Vector2(0, 205)
var animate := true             # false in headless test runs
var crusher_kick := {}          # crusher position -> seconds of crushing animation left
var grind_tally := {}           # crusher position -> {cr, stock, t}: recent payout for the grinder readout
var paying_at = null            # crusher position while a ground chunk pays out

## Your hub's own crusher, at the planet you are at.
func hub_crusher() -> Vector2:
	return g.base_hull.crusher() if g.base_hull.on(int(g.S.current)) else HUB_CRUSHER

## The crusher that serves a drop-off point. Field drop-offs carry theirs on
## the hub-facing side: neighbouring structures sit along the ring and further
## out, so that side is always clear.
func crusher_pos(dp: Vector2) -> Vector2:
	return hub_crusher() if dp == Vector2.ZERO else (dp - dp.normalized() * 50.0).round()

## Grinder geometry, offsets from the crusher position: the hopper mouth
## (where beams release a chunk) and the roll nip (where it is ground). The
## voxel grinder replaces these with its model's anchors (voxel_world.gd).
var grind_geo := {"mouth": Vector2(0, -12), "nip": Vector2(0, -4)}

func hopper(c: Vector2) -> Vector2:
	return c + Vector2(grind_geo.mouth)

func nip(c: Vector2) -> Vector2:
	return c + Vector2(grind_geo.nip)

## Ore drop zone: the player's hold unloads anywhere this close to the drop-off
## or to its grinder, so you can sweep past instead of threading the station.
const DROP_R_HUB := 270.0
const DROP_R_FIELD := 110.0
const DROP_R_GRINDER := 130.0

func in_drop_zone(home: Dictionary, p: Vector2) -> bool:
	if str(home.key) == "station" or str(home.key) == "none":
		return false
	var r := DROP_R_HUB if str(home.key) == "hub" else DROP_R_FIELD
	return p.distance_to(home.p) < r or p.distance_to(crusher_pos(home.p)) < DROP_R_GRINDER

func intake(w: Dictionary) -> Array:
	if not w.has("intake"):
		w["intake"] = []
	return w.intake

## Deliver through the crusher. Returns the revenue paid now (0 when queued).
func receive(wi: int, hold: Array, pos: Vector2, dp: Vector2, vis: bool, bonus := 0.0, player := false) -> float:
	var n = g.total(hold)
	if n == 0:
		return 0.0
	if not vis or not animate or wi != int(g.S.current):
		return deliver(wi, hold, pos, vis, bonus, player)
	var q := intake(g.S.worlds[wi])
	var per := maxi(1, int(ceil(float(n) / 6.0)))
	var to := crusher_pos(dp)
	var k := 0
	for i in range(hold.size()):
		var left := int(hold[i])
		hold[i] = 0
		while left > 0:
			var take := mini(left, per)
			left -= take
			var out := Vector2.from_angle(randf() * TAU)
			q.append({"t": i, "n": take, "p": pos + out * randf_range(2.0, 10.0), "v": out * randf_range(30.0, 90.0),
				"to": to, "s": 0, "age": -k * 0.09, "seed": randf() * TAU, "bonus": bonus, "player": player})
			k += 1
	while q.size() > INTAKE_MAX:
		crush(wi, q.pop_front(), false)
	return 0.0

## Pay out one chunk: stock or sell it via `deliver`.
func crush(wi: int, c: Dictionary, vis: bool):
	var hold: Array = g.empty_cargo()
	hold[int(c.t)] = int(c.n)
	if vis and g.vworld != null and g.vworld.has_grinder():
		paying_at = c.to
	deliver(wi, hold, c.to, vis, float(c.bonus), bool(c.player))
	paying_at = null

## Pay out every queued chunk at once (save load, travel, off-screen worlds).
func flush_intake(wi: int):
	var w: Dictionary = g.S.worlds[wi]
	var q: Array = w.get("intake", [])
	for c in q:
		crush(wi, c, false)
	q.clear()

## Chunk states: 0 = held in a gravity beam, 1 = dropping through the hopper,
## 2 = between the crusher rollers.
func step_intake(wi: int, dt: float):
	var q: Array = g.S.worlds[wi].get("intake", [])
	for key in crusher_kick.keys():
		crusher_kick[key] = float(crusher_kick[key]) - dt
		if crusher_kick[key] <= 0.0:
			crusher_kick.erase(key)
	# the rollers take one chunk at a time; the rest settle in the hopper
	var busy := {}
	for c in q:
		if int(c.s) == 2:
			busy[c.to] = true
	var i := 0
	while i < q.size():
		var c: Dictionary = q[i]
		c.age = float(c.age) + dt
		var to: Vector2 = c.to
		var mouth := hopper(to)
		if int(c.s) == 0:
			var v: Vector2 = c.v
			if float(c.age) > 0.0:
				var d: Vector2 = mouth - c.p
				var L := d.length()
				if L < 6.0 or float(c.age) > 8.0:
					c.s = 1
					c.p = mouth + Vector2(randf_range(-5.0, 5.0), 0)
					c.v = Vector2.ZERO
					i += 1
					continue
				var dir := d / L
				# spring pull with a lazy orbit so chunks visibly swing in the beam
				v += dir * (240.0 + minf(L, 400.0) * 2.2) * dt
				v += dir.orthogonal() * sin(float(c.age) * 3.0 + float(c.seed)) * 90.0 * dt
				v *= exp(-2.6 * dt)
				v = v.limit_length(maxf(60.0, L * 4.0))
			else:
				v *= exp(-3.0 * dt)
			c.v = v
			c.p = c.p + v * dt
		elif int(c.s) == 1:
			# settle down the funnel toward the roll nip; wait there while the rolls are busy
			var np_ := nip(to)
			var sp := (20.0 if busy.has(to) else 46.0) * dt
			c.p = c.p.move_toward(np_ + (Vector2(cos(float(c.seed)) * 4.0, -3.0) if busy.has(to) else Vector2.ZERO), sp)
			c["drop"] = minf(1.0, float(c.get("drop", 0.0)) + dt * 1.6)
			if c.p.distance_to(np_) < 1.5 and float(c.drop) >= 1.0 and not busy.has(to):
				c.s = 2
				c.age = 0.0
				c.p = np_
				busy[to] = true
		else:
			crusher_kick[to] = 0.3
			var vox: bool = g.vworld != null and g.vworld.has_grinder()
			if vox:
				g.vworld.grind_fx(to, c, dt)
			elif randf() < 0.5:
				g.part(to + Vector2(randf_range(-6, 6), randf_range(-4, 4)), Vector2(randf_range(-30, 30), randf_range(-40, -10)), 0.4, Color(0.62, 0.6, 0.58, 0.55), 2.0)
			if float(c.age) >= 0.25:
				crush(wi, c, true)
				if vox:
					g.vworld.grind_out(to, c)
				else:
					var col: Color = g.res_color(int(c.t))
					for k in range(6):
						g.part(to + Vector2(randf_range(-3, 3), 16), Vector2(randf_range(-22, 22), randf_range(40, 90)), randf_range(0.4, 0.8), col.darkened(randf() * 0.35), 2.0)
				g.audio.play("crunch", to)
				q.remove_at(i)
				continue
		i += 1

func flow_of(wi: int) -> Dictionary:
	if not flow.has(wi):
		flow[wi] = {"mined": 0.0, "delivered": 0.0, "processed": 0.0, "r_mined": 0.0, "r_delivered": 0.0, "r_processed": 0.0}
	return flow[wi]

## Spend credits and stock materials atomically.
func can_pay(credits: float, mats: Dictionary) -> bool:
	if float(g.S.credits) < credits:
		return false
	for k in mats:
		if int(g.S.stock[int(k)]) < int(mats[k]):
			return false
	return true

func pay(credits: float, mats: Dictionary) -> bool:
	if not can_pay(credits, mats):
		return false
	g.S.credits = float(g.S.credits) - credits
	for k in mats:
		g.S.stock[int(k)] = int(g.S.stock[int(k)]) - int(mats[k])
	return true

func missing_text(credits: float, mats: Dictionary) -> String:
	var parts: Array = []
	if float(g.S.credits) < credits:
		parts.append(g.fmt(credits - float(g.S.credits)) + " CR")
	for k in mats:
		var have := int(g.S.stock[int(k)])
		if have < int(mats[k]):
			parts.append(str(int(mats[k]) - have) + " " + g.db.res(int(k)).name)
	return "Need " + ", ".join(parts) if not parts.is_empty() else ""

# ------------------------------------------------------------- structures

func can_build(key: String) -> bool:
	var b: Dictionary = g.db.struct_by_key[key]
	return true

func build(key: String, wi: int) -> bool:
	var b: Dictionary = g.db.struct_by_key[key]
	var w: Dictionary = g.S.worlds[wi]
	if w.structures.size() >= 26 or not can_build(key):
		return false
	if not pay(float(b.cost), {}):
		return false
	var pos := place(w, b, wi)
	w.structures.append({"key": key, "p": pos, "recipe": "auto", "prog": 0.0, "busy": "", "status": "idle", "built": g.time})
	g.notify(b.name + " constructed", Color(b.color))
	g.audio.play("build", pos)
	g.fx_explosion(pos, 26.0, -1)
	refresh_needed()
	g.progress.check_contracts()
	if g.goals:
		g.goals.add_xp(float(b.cost) / 20.0, pos if wi == int(g.S.current) else null)
	return true

## Field drop-offs go out in the belt near the player; station modules attach
## to the hub ring so the station visibly grows.
const PLACE_R0 := 300.0   # station modules: first ring (was 150 before v0.23)
const PLACE_DR := 110.0
func place(w: Dictionary, b: Dictionary, wi: int) -> Vector2:
	var radius := float(g.db.planets[wi].radius)
	if b.has("field"):
		var k := 0
		for o in w.structures:
			if g.db.struct_by_key[o.key].has("field"):
				k += 1
		return g.rocks.field_spot(wi, k)
	var slot := 0
	for o in w.structures:
		if not g.db.struct_by_key[o.key].has("field"):
			slot += 1
	if g.base_hull.on(wi):
		return g.base_hull.next_plot(slot)      # the works yard
	var ring := 0 if slot < 6 else 1
	var k := slot if slot < 6 else slot - 6
	var count := 6 if ring == 0 else 12
	return Vector2.from_angle(k * TAU / count + ring * 0.26) * (PLACE_R0 + ring * PLACE_DR)

func available_recipes(building: String) -> Array:
	var out: Array = []
	for r in g.db.data.RECIPES:
		if r.building == building and (not r.has("plan") or g.has_plan(r.plan)):
			out.append(r)
	return out

func recipe_of(b: Dictionary) -> Dictionary:
	var key := str(b.get("recipe", "auto"))
	if key == "auto" or key == "":
		return {}
	for r in g.db.data.RECIPES:
		if r.key == key:
			return r
	return {}

func has_inputs(r: Dictionary) -> bool:
	for k in r.inp:
		if int(g.S.stock[int(k)]) < int(r.inp[k]):
			return false
	return true

## Auto mode: run the most valuable recipe whose inputs are in stock.
func auto_recipe(building: String) -> Dictionary:
	if g.goals:
		var goal: Dictionary = g.goals.pick_recipe(building)
		if not goal.is_empty():
			return goal
	var best: Dictionary = {}
	var bv := -1.0
	for r in available_recipes(building):
		if not has_inputs(r):
			continue
		# most valuable first, but goods already piling up in stock give way,
		# so one plant rotates through its recipes instead of starving the
		# cheaper ones (refined iron used to wait forever behind copper wire)
		var v := 0.0
		for k in r.out:
			v += float(g.db.res(int(k)).value) * int(r.out[k]) / (1.0 + float(g.S.stock[int(k)]) / 40.0)
		if v > bv:
			bv = v
			best = r
	return best

## Vehicles draw from the planet grid. Each one's draw grows with the size of
## the planet's fleet (coordination overhead), so total demand rises roughly
## with the square of fleet size: small fleets are nearly free, mass fleets
## need many power stations or the Fleet power routing upgrade.
const FLEET_POWER_BASE := 0.5
const FLEET_POWER_PER_UNIT := 1.0 / 25.0

func fleet_power(wi: int) -> float:
	var base := 0.0
	var n := 0
	for u in g.S.worlds[wi].units:
		if u.get("companion", false):
			continue
		base += float(g.db.unit(int(u.kind)).get("power", 0.0))
		n += 1
	var eff := maxf(0.2, 1.0 - 0.07 * int(g.S.upgrades.get("fleetPower", 0)))
	return base * (FLEET_POWER_BASE + n * FLEET_POWER_PER_UNIT) * eff

func power(wi: int) -> Vector2:
	var supply := float(HUB_POWER)
	var boost: float = 1.0 + g.fmod("power")
	var demand := fleet_power(wi)
	for b in g.S.worlds[wi].structures:
		var p := float(g.db.struct_by_key[b.key].get("power", 0))
		if p < 0:
			supply -= p
		else:
			demand += p
	return Vector2(supply * boost, demand)

func power_ratio(wi: int) -> float:
	var p := power(wi)
	return 1.0 if p.y <= 0 else clampf(p.x / p.y, 0.0, 1.0)

func step(dt: float):
	needed_t -= dt
	if needed_t <= 0:
		needed_t = 1.0
		refresh_needed()
	var complex := 2.0 if g.mega_done("refinery_complex") else 1.0
	for wi in range(g.S.worlds.size()):
		var w: Dictionary = g.S.worlds[wi]
		if w.structures.is_empty():
			continue
		var ratio := power_ratio(wi)
		for b in w.structures:
			match b.key:
				"lab":
					# v0.66: assay fees wait in the station account (accounts.gd):
					# collected in person, capped, nothing while you're away
					if not g.saver.running_offline:
						var lr: float = float(g.db.struct_by_key.lab.get("cr", 6.0)) * ratio * (1.0 + g.fmod("lab"))
						g.accounts.deposit(wi, "assay", lr * dt, lr * float(w.structures.filter(func(x): return x.key == "lab").size()))
					b.status = "working" if ratio > 0 else "no power"
				"refinery", "factory":
					process(b, wi, dt * ratio * complex, ratio)
	for wi in flow:
		var f: Dictionary = flow[wi]
		for k in ["mined", "delivered", "processed"]:
			f["r_" + k] = lerpf(float(f["r_" + k]), float(f[k]) / maxf(dt, 0.001), minf(1.0, dt * 0.5))
			f[k] = 0.0

## One production line. Inputs are consumed when a cycle starts and outputs
## are added when it finishes, so no material can be duplicated.
func process(b: Dictionary, wi: int, dt: float, ratio: float):
	if str(b.get("busy", "")) == "":
		var r := recipe_of(b)
		if r.is_empty():
			r = auto_recipe(b.key)
		if r.is_empty() or not has_inputs(r):
			b.status = "starved" if not available_recipes(b.key).is_empty() else "no recipes"
			if not r.is_empty():
				b.status = "starved: " + g.db.mats_text(r.inp)
			return
		# stage 8: nowhere to put the product (stores and cargo bay full)
		for k in r.out:
			if not output_room(int(k), int(r.out[k])):
				b.status = "output full: empty your cargo bay"
				return
		for k in r.inp:
			g.S.stock[int(k)] = int(g.S.stock[int(k)]) - int(r.inp[k])
		b.busy = r.key
		b.prog = 0.0
	if ratio <= 0:
		b.status = "no power"
		return
	var rec: Dictionary = {}
	for r2 in g.db.data.RECIPES:
		if r2.key == b.busy:
			rec = r2
	if rec.is_empty():
		b.busy = ""
		return
	b.status = "working"
	b.prog = float(b.prog) + dt / float(rec.time)
	if float(b.prog) >= 1.0:
		b.prog = 0.0
		b.busy = ""
		var room := storage_cap() - stock_total()
		for k in rec.out:
			var n := int(rec.out[k])
			var s := mini(n, maxi(0, room))
			g.S.stock[int(k)] = int(g.S.stock[int(k)]) + s
			room -= s
			if n - s > 0:
				overflow(int(k), n - s)
			if b.key == "refinery":
				g.S.stats.refined = int(g.S.stats.get("refined", 0)) + n
			else:
				g.S.stats.manufactured = int(g.S.stats.get("manufactured", 0)) + n
			if int(k) == 42:
				g.progress.unlock_achievement("quantum")
			g.progress.discover(int(k), b.p)
			if g.goals:
				g.goals.on_crafted(int(k), n, wi, b.p)
		var f: Dictionary = flow_of(wi)
		f.processed = float(f.processed) + 1.0
		if wi == int(g.S.current):
			g.fx_spark(b.p, Color("#ffd27a"), 400.0)
