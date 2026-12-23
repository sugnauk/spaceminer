extends RefCounted
## Ship upgrades: which marks are fitted to which ship, what the next one
## costs and who will fit it. Reached as g.ups.
##
## Two kinds (content.py UP):
##   ship=1   seven upgrades with five marks each, fitted to one ship. A hull
##            you own has its own marks (every copy of it shares them, like its
##            paint). Priced by hull class.
##   the rest sales network, drone engineering, fleet power: whole company,
##            in S.upgrades as before.
## Earning: marks 1-2 credits; mark 3 adds materials; mark 4 needs Trusted
## standing with whoever runs the station; mark 5 also needs one contract done
## for them a tier above the ship (reputation.gd keeps the hardest one).

const Tiers := preload("res://src/careers/tiers.gd")

const STANDING := 4         # reputation.gd RANKS index: Trusted (the Concord starts you at Friendly)
const STANDING_MARK := 3    # the mark being bought (0-based) that needs standing
const CONTRACT_MARK := 4    # and the one that needs a contract
## Strength of one mark, as a share of the base value (reach and range in units).
const PER := {"laser": 0.30, "guns": 0.10, "engine": 0.06, "cargo": 0.15, "tractor": 0.15, "fuel": 0.20}
const REACH := 24.0
const RANGE := 24.0
const SALE_PER := 0.04
const MINING := ["laser", "range"]      # marks only a mining ship takes (db.gd mines)

## The tracks as they were before marks (base, grow), and the materials each
## level took: what an older save spent, for the refund.
const OLD_TRACKS := {"laser": [60, 1.7], "engine": [80, 1.6], "cargo": [55, 1.6], "tractor": [100, 1.65], "range": [100, 1.65],
	"refine": [240, 1.85], "fuel": [70, 1.6]}

var g
var store_key := "ship_ups"

func _init(game):
	g = game

# ------------------------------------------------------------------ save

## marks: {hull id: {upgrade key: marks}}; refund: credits given back for
## old levels, until the player has been told.
func store_default() -> Dictionary:
	return {"marks": {}, "refund": 0.0}

## An older save has the ship tracks in S.upgrades: pay back every credit and
## material they took and start the ships at mark 0. Runs once, because it
## takes those keys out.
func store_migrate(s: Dictionary, _from_version: int):
	_refund_mining(s)
	var ups: Dictionary = s.get("upgrades", {})
	if not ups.has("laser"):
		return
	var back := 0.0
	for k in OLD_TRACKS:
		for lvl in range(int(ups.get(k, 0))):
			back += g.price(float(OLD_TRACKS[k][0]), float(OLD_TRACKS[k][1]), lvl)
			var need: Dictionary = g.upgrade_mats(lvl)
			for r in need:
				s.stock[int(r)] = int(s.stock[int(r)]) + int(need[r])
		ups.erase(k)
	ups["refine"] = 0
	s.credits = float(s.credits) + back
	s[store_key].refund = float(s[store_key].refund) + back

## Only mining ships have mining lasers now: mining marks on any other ship are
## paid back in full, credits and materials. None can be fitted there again.
func _refund_mining(s: Dictionary):
	var marks: Dictionary = s[store_key].marks
	var back := 0.0
	for hid in marks:
		if g.db.mines(int(hid)):
			continue
		var cls := str(g.db.hull(int(hid)).get("cls", "S"))
		for k in MINING:
			for lvl in range(int(marks[hid].get(k, 0))):
				s[store_key].mine_back = true
				back += float(g.db.data.UP_PRICE[cls][lvl])
				var one: Dictionary = g.db.data.UP_MATS[lvl]
				for r in one:
					s.stock[int(r)] = int(s.stock[int(r)]) + int(one[r]) * int(g.db.data.UP_MAT_SCALE[cls])
			marks[hid].erase(k)
	s.credits = float(s.credits) + back
	s[store_key].mine_refund = float(s[store_key].get("mine_refund", 0.0)) + back

## Tell the player once what their old upgrades gave back.
func tell_refund():
	var st: Dictionary = g.stores.section(self)
	if st.get("mine_back", false):
		g.notify("Only mining ships have mining lasers now. The mining upgrades and mods on your other ships were refunded: %s CR and their materials." % g.fmt(float(st.mine_refund)), Color("#f6e3a6"))
		st.mine_refund = 0.0
		st.mine_back = false
	if float(st.refund) <= 0.0:
		return
	g.notify("Ship upgrades are now fitted to each ship, five marks apiece. Your old ones were refunded: %s CR and their materials." % g.fmt(float(st.refund)), Color("#f6e3a6"))
	st.refund = 0.0

# ----------------------------------------------------------------- reads

## Marks of a ship upgrade on a hull.
static func mark(S: Dictionary, hid: int, key: String) -> int:
	return int(S.get("ship_ups", {}).get("marks", {}).get(str(hid), {}).get(key, 0))

## Multiplier a ship upgrade gives a hull (1.0 with none).
static func mult(S: Dictionary, hid: int, key: String) -> float:
	return 1.0 + float(PER[key]) * mark(S, hid, key)

func def(key: String) -> Dictionary:
	for u in g.db.data.UP:
		if str(u.key) == key:
			return u
	return {}

func is_ship(key: String) -> bool:
	return def(key).has("ship")

func _hull(hid: int) -> int:
	return int(g.S.hull_id) if hid < 0 else hid

## Marks or levels fitted now (hid: the ship you fly when left out).
func level(key: String, hid := -1) -> int:
	return mark(g.S, _hull(hid), key) if is_ship(key) else int(g.S.upgrades.get(key, 0))

func maxed(key: String, hid := -1) -> bool:
	return level(key, hid) >= int(def(key).max)

func set_level(key: String, n: int, hid := -1):
	if not is_ship(key):
		g.S.upgrades[key] = n
		return
	var marks: Dictionary = g.stores.section(self).marks
	var h := str(_hull(hid))
	if not marks.has(h):
		marks[h] = {}
	marks[h][key] = n

## Forget a hull's marks (a rented ship handed back, a ship sold).
static func strip(S: Dictionary, hid: int):
	S.get("ship_ups", {}).get("marks", {}).erase(str(hid))

func hull_class(hid := -1) -> String:
	return str(g.db.hull(_hull(hid)).get("cls", "S"))

## Credits for the next mark or level.
func cost(key: String, hid := -1) -> int:
	var u := def(key)
	var lvl := mini(level(key, hid), int(u.max) - 1)
	if u.has("ship"):
		return int(g.db.data.UP_PRICE[hull_class(hid)][lvl])
	if u.has("cost"):
		return int(u.cost[lvl])
	return g.price(float(u.base), float(u.grow), lvl)

## Materials for the next mark or level.
func mats(key: String, hid := -1) -> Dictionary:
	var u := def(key)
	var lvl := mini(level(key, hid), int(u.max) - 1)
	if not u.has("ship"):
		return g.upgrade_mats(lvl)
	var k := int(g.db.data.UP_MAT_SCALE[hull_class(hid)])
	var out := {}
	var one: Dictionary = g.db.data.UP_MATS[lvl]
	for r in one:
		out[r] = int(one[r]) * k
	return out

# --------------------------------------------------------------- earning

## Who runs the station here: a faction, or in independent space the
## organisation that runs the dock ("" when nobody does).
func runner() -> String:
	var f: String = g.reputation.station_faction(g.reputation.here())
	return f if f != "" else g.orgs.dock_org(g.reputation.here())

func runner_name(k: String) -> String:
	return g.orgs.name_of(k) if g.orgs.known(k) else g.reputation.name_of(k)

func runner_rank(k: String) -> int:
	return g.orgs.rank(k) if g.orgs.known(k) else g.reputation.rank(k)

## The contract tier (0-4) a hull's fifth mark takes: one above the ship,
## Elite at most.
func contract_tier(hid := -1) -> int:
	return clampi(maxi(1, g.pay.hull_rank(_hull(hid))) + 1, 0, Tiers.COUNT - 1)

## Why the next mark can't be fitted here, besides its price ("" when it can).
func lock(key: String, hid := -1) -> String:
	var lvl := level(key, hid)
	if lvl >= int(def(key).max):
		return "Fully upgraded"
	if not is_ship(key):
		return ""
	if key in MINING and not g.db.mines(_hull(hid)):
		return "The %s has no mining laser" % g.db.hull(_hull(hid)).name
	if g.purchases.rentals.is_rented(_hull(hid)):
		return "Rented ships can't be upgraded"
	if lvl < STANDING_MARK:
		return ""
	var k := runner()
	if k == "":
		return "Marks 4 and 5 are fitted at stations run by a faction or an organisation"
	if runner_rank(k) < STANDING:
		return "Mark %d needs %s standing with %s" % [lvl + 1, g.reputation.RANKS[STANDING], runner_name(k)]
	var t := contract_tier(hid)
	if lvl >= CONTRACT_MARK and g.reputation.hardest(k) < t:
		var what := "an Elite contract" if t == Tiers.COUNT - 1 else "a %s contract or harder" % Tiers.name_of(t)
		return "Mark 5 needs %s done for %s" % [what, runner_name(k)]
	return ""

## What the marks still to come ask for, for a card ("" for company upgrades).
func road_text(key: String, hid := -1) -> String:
	if not is_ship(key) or maxed(key, hid):
		return ""
	var lvl := level(key, hid)
	if lvl < STANDING_MARK:
		return "Mark 4 needs Trusted standing with the station, mark 5 a contract for them of %s tier." % Tiers.name_of(contract_tier(hid))
	return lock(key, hid)

func buy(key: String) -> bool:
	if def(key).is_empty():
		return false
	var why := lock(key)
	if why != "":
		g.notify(why, Color("#ff8a4a"))
		return false
	if not g.industry.pay(cost(key), mats(key)):
		return false
	set_level(key, level(key) + 1)
	g.ship.compute()
	g.audio.play("upgrade", g.S.player)
	return true
