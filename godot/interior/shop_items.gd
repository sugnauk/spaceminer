extends RefCounted
## What the exchange's shops sell. A display holds an item ref
## {kind, key}; everything about price, locks and buying goes through the
## game's own purchase functions (the same ones the remote windows use), so
## the walkable shops and the remote shortcut can never disagree. When the
## trade module (g.trade) knows a kind, its prices and rules win.

const ZONES := [
	{"id": "outfit", "name": "OUTFITTER", "sub": "Your corp's own fitters · ship upgrades", "livery": Color("#e0631c")},
	{"id": "gear", "name": "RUSTBANNER WORKS", "sub": "Drills, beams and mining gear", "livery": Color("#b5452a")},
	{"id": "yard", "name": "CONCORD YARDS", "sub": "Hulls and combat ships", "livery": Color("#d9b45a")},
	{"id": "fleet", "name": "DRONE FLEETS", "sub": "Concord Fleetworks · drones and fleet craft", "livery": Color("#1fa89a")},
	{"id": "modules", "name": "HABITAT WORKS", "sub": "Kits for your home stations", "livery": Color("#8a4ad0")},
]
const UP_HOLO := {"laser": "vx_holo_laser", "engine": "vx_holo_engine", "cargo": "vx_holo_cargo", "tractor": "vx_holo_tractor",
	"range": "vx_holo_range", "refine": "vx_holo_refine", "droneTech": "vx_holo_droneTech", "fleetPower": "vx_holo_fleetPower", "fuel": "vx_holo_fuel"}
const GEAR_SLOTS := ["weapon", "tractor", "scanner", "cargo", "engine", "reactor", "cooling", "aux", "bay"]
const SLOT_HOLO := {"weapon": "vx_holo_laser", "tractor": "vx_holo_tractor", "scanner": "vx_holo_range", "cargo": "vx_holo_cargo",
	"engine": "vx_holo_engine", "reactor": "vx_holo_fleetPower", "cooling": "vx_holo_fuel", "aux": "vx_holo_engine", "bay": "vx_holo_droneTech"}
const SLOT_NAME := {"weapon": "Mining tool", "tractor": "Tractor", "scanner": "Scanner", "cargo": "Cargo bay", "engine": "Engine",
	"reactor": "Reactor", "cooling": "Cooling", "aux": "Auxiliary", "bay": "Drone bay"}
const VENDOR := "exchange"

var g

func _init(game):
	g = game

## The item refs a zone shows, at most 9 (one per display).
func stock(zone: String) -> Array:
	var out: Array = []
	match zone:
		"outfit":
			for u in g.db.data.UP:
				out.append({"kind": "upgrade", "key": str(u.key)})
		"gear":
			for s in GEAR_SLOTS:
				if g.db.data.EQUIPMENT.has(s):
					out.append({"kind": "equipment", "key": s})
		"yard":
			var n := 0
			for i in range(g.db.data.HULLS.size()):
				if not g.S.hull_owned.has(i) and n < 6:
					out.append({"kind": "hull", "key": i})
					n += 1
		"fleet":
			for i in range(mini(9, g.db.data.UNITS.size())):
				out.append({"kind": "unit", "key": i})
		"modules":
			for b in g.db.data.STRUCTURES:
				if out.size() < 9:
					out.append({"kind": "structure", "key": str(b.key)})
	return out

func _trade_has(item: Dictionary) -> bool:
	var t = g.get("trade")
	return t != null and t.has_method("item_price") and float(t.item_price(item, int(g.S.current), VENDOR)) >= 0.0

## Next piece of equipment for a slot: the first one not owned yet.
func gear_index(slot: String) -> int:
	var list: Array = g.db.data.EQUIPMENT[slot]
	var owned: Array = g.S.owned[slot]
	for i in range(list.size()):
		if not owned.has(i) and not list[i].get("craft", 0):     # craft-only gear comes from the bench
			return i
	return list.size() - 1

## Display info: {name, desc, price, lock, owned, model, scale}
func info(item: Dictionary) -> Dictionary:
	var d := {"name": "", "desc": "", "price": 0.0, "lock": "", "owned": false, "model": "vx_holo_cargo", "scale": 1.0, "verb": "Buy"}
	if _trade_has(item):
		var t = g.get("trade")
		d.price = float(t.item_price(item, int(g.S.current), VENDOR))
		d.lock = str(t.item_lock(item, int(g.S.current), VENDOR))
	match str(item.kind):
		"upgrade":
			for u in g.db.data.UP:
				if u.key == item.key:
					var lvl := int(g.S.upgrades[item.key])
					d.name = "%s  Lv %d" % [u.name, lvl + 1]
					d.desc = str(u.desc)
					var um: Dictionary = g.upgrade_mats(lvl)
					if not um.is_empty() and lvl < int(u.max):
						d.desc += " Also needs " + g.db.mats_text(um) + "."
						if not g.industry.can_pay(0.0, um):
							d.lock = g.industry.missing_text(0.0, um)
					d.price = float(g.price(u.base, u.grow, lvl))
					if lvl >= int(u.max):
						d.lock = "Fully upgraded"
						d.owned = true
					d.model = UP_HOLO.get(item.key, "vx_holo_cargo")
		"equipment":
			var slot := str(item.key)
			var i := gear_index(slot)
			var m: Dictionary = g.db.eq(slot, i)
			d.name = str(m.name)
			d.desc = SLOT_NAME.get(slot, slot) + ". " + str(m.get("desc", ""))
			d.price = float(m.get("cost", 0))
			d.owned = g.S.owned[slot].has(i)
			if d.owned:
				d.lock = "Fitted" if int(g.S.equipment[slot]) == i else ""
				d.verb = "Fit"
				d.price = 0.0
			elif d.lock == "":
				d.lock = g.equip_lock(slot, i)
			d.model = SLOT_HOLO.get(slot, "vx_holo_cargo")
		"hull":
			var i := int(item.key)
			var h: Dictionary = g.db.hull(i)
			d.name = str(h.name)
			d.desc = "%s, tier %d. %s" % [h.get("role", "Hull"), int(h.tier), h.get("desc", "")]
			d.price = float(g.hull_cost(i))
			d.lock = g.hull_lock(i)
			d.model = "vx_ship_" + str(h.key)
			d.scale = -16.0      # fit the model to 16 voxels
		"unit":
			var k := int(item.key)
			var u: Dictionary = g.db.unit(k)
			d.name = str(u.name)
			d.desc = str(u.get("desc", ""))
			d.price = float(g.unit_cost(k))
			d.lock = g.unit_lock(k)
			d.model = g.vworld.unit_name(str(u.key)) if g.vworld != null else ""
			d.scale = -13.0
		"structure":
			var b: Dictionary = g.db.struct_by_key[item.key]
			d.name = str(b.name) + " kit"
			d.desc = str(b.get("desc", "")) + " Built at this planet's station."
			d.price = float(b.cost)
			if not g.industry.can_build(item.key):
				d.lock = "Research " + str(g.db.tech_by_key[b.research].name) if b.has("research") else "Locked"
			elif g.world().structures.size() >= 26:
				d.lock = "Station is full"
			d.model = "vx_struct_" + str(item.key) if item.key != "refinery" else "vx_refinery"
			d.scale = -15.0
	if d.lock == "" and not d.owned and not g.industry.can_pay(d.price, {}):
		d["short"] = true
	return d

func buy(item: Dictionary) -> bool:
	if _trade_has(item):
		return bool(g.get("trade").item_buy(item, int(g.S.current), VENDOR))
	match str(item.kind):
		"upgrade":
			return g.buy_upgrade(str(item.key))
		"equipment":
			return g.equip(str(item.key), gear_index(str(item.key)))
		"hull":
			return g.select_hull(int(item.key))
		"unit":
			return g.buy_unit(int(item.key))
		"structure":
			return g.industry.build(str(item.key), int(g.S.current))
	return false
