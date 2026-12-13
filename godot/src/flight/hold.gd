extends RefCounted
## The cargo hold as physical crates (v0.24).
##
## The hold is a grid of 1x1 cells. A hull's "cargo" value is its cell
## count; upgrades and cargo gear that raise the ship's cap add cells on top
## (ship.gd: one cell holds CELL_UNITS units). Bulk goods travel in crates of
## 1x1, 1x2 and 2x2 cells.
##
## The economy keeps counting units where it always has, so trading, mining
## and smuggling don't change:
##   * ore and materials:  g.S.cargo[res index]
##   * trade goods:        g.merchant.st().hold[key], contract loads in jobs
##   * illicit goods:      g.contraband.st().hold[key] (the open hold)
## The crate layout is derived from those counts whenever it is asked for
## (layout()), so it can never disagree with them.
##
## Hidden hold (the Ghostrunner's "hidden" cells): a separate hold that police
## scans can't see. Goods moved into it leave the counts above and are kept
## here, in S.hold.hidden, keyed by item id; moving them back returns them.
## Helpers for the smuggling code:
##   hidden_cells() / hidden_cap()   size of the current hull's hidden hold
##   hidden_units()                  units hidden right now
##   hidden_contents()               {item id: units}
##   to_hidden(id, n) / from_hidden(id, n)   move units, returns units moved
##   clear_hidden()                  empty it (e.g. the ship is lost)
## Item ids: "ore:<res index>", "goods:<merchant key>", "illicit:<contraband key>".
##
## State: S.hold (store): {"hidden": {item id: units}}.

var g
var store_key := "hold"

## Crate footprints in cells, biggest first: [name, w, h].
const CRATES := [["2x2", 2, 2], ["1x2", 1, 2], ["1x1", 1, 1]]
const CELLS_OF := {"2x2": 4, "1x2": 2, "1x1": 1}
## Livery tint slots for crate bodies (voxel shader: index >= 48 recolours
## the crate's orange); ore crates use the ore's own index for the label.
const SLOT_GOODS := 62
const SLOT_ILLICIT := 63
const SLOT_FREIGHT := 56
const COL_GOODS := Color("#2ab8a0")
const COL_ILLICIT := Color("#8a4ad0")
const COL_FREIGHT := Color("#e0823a")

func _init(game):
	g = game

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"hidden": {}}

func store_migrate(_s: Dictionary, _from_version: int):
	pass

func st() -> Dictionary:
	return g.stores.section(self)

func cell_units() -> int:
	return int(g.ship.CELL_UNITS)

# ------------------------------------------------------------------ cells

## Open hold cells: the hull's cargo cells, more if upgrades raise the cap.
func cells() -> int:
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	var base := int(h.get("cargo", 10))
	var cap := int(g.ship.st.get("cap", base * cell_units()))
	return maxi(base, int(ceil(float(cap) / float(cell_units()))))

## Grid shape for n cells: an even width (2x2 crates tile it), rows to fit.
static func grid_dims(n: int) -> Vector2i:
	var w := clampi(int(ceil(sqrt(float(n) * 2.0))), 2, 30)
	if w % 2 == 1:
		w += 1
	return Vector2i(w, maxi(1, int(ceil(float(n) / float(w)))))

## Crate sizes for a load of units, biggest first.
func crates_for(units: int) -> Array:
	var out: Array = []
	var n := int(ceil(float(maxi(0, units)) / float(cell_units())))
	for i in range(n / 4):
		out.append("2x2")
	var r := n % 4
	if r >= 2:
		out.append("1x2")
	if r % 2 == 1:
		out.append("1x1")
	return out

# ------------------------------------------------------------------ lots

func _goods_name(k: String) -> String:
	if g.get("merchant") != null:
		return str(g.merchant.GOODS.get(k, {}).get("name", k))
	return k

func _illicit_name(k: String) -> String:
	if g.get("contraband") != null:
		return str(g.contraband.GOODS.get(k, {}).get("name", k))
	return k

## Name, colour and tint slot of an item id.
func item_info(id: String) -> Dictionary:
	var p := id.split(":")
	var src := p[0]
	var k := p[1] if p.size() > 1 else ""
	match src:
		"ore":
			var r: Dictionary = g.db.res(int(k))
			return {"name": str(r.name), "col": Color(str(r.color)), "slot": int(k)}
		"goods":
			return {"name": _goods_name(k), "col": COL_GOODS, "slot": SLOT_GOODS}
		"illicit":
			return {"name": _illicit_name(k), "col": COL_ILLICIT, "slot": SLOT_ILLICIT}
		"job":
			return {"name": "Contract load", "col": COL_FREIGHT, "slot": SLOT_FREIGHT}
	return {"name": id, "col": Color.WHITE, "slot": SLOT_FREIGHT}

## Everything in the open hold: [{id, units}] in a stable order.
func lots() -> Array:
	var out: Array = []
	var cargo: Array = g.S.cargo
	for i in range(cargo.size()):
		if int(cargo[i]) > 0:
			out.append({"id": "ore:%d" % i, "units": int(cargo[i])})
	if g.get("merchant") != null:
		var mh: Dictionary = g.merchant.st().hold
		var ks: Array = mh.keys()
		ks.sort()
		for k in ks:
			if int(mh[k]) > 0:
				out.append({"id": "goods:" + str(k), "units": int(mh[k])})
		for j in g.merchant.st().jobs:
			if int(j.get("n", 0)) > 0 and str(j.get("twist", "")) != "smuggle":
				out.append({"id": "job:" + str(j.get("id", 0)), "units": int(j.n)})
	if g.get("contraband") != null:
		var ch: Dictionary = g.contraband.st().hold
		var ks2: Array = ch.keys()
		ks2.sort()
		for k in ks2:
			if int(ch[k]) > 0:
				out.append({"id": "illicit:" + str(k), "units": int(ch[k])})
	return out

func hidden_lots() -> Array:
	var out: Array = []
	var h: Dictionary = st().hidden
	var ks: Array = h.keys()
	ks.sort()
	for k in ks:
		if int(h[k]) > 0:
			out.append({"id": str(k), "units": int(h[k])})
	return out

# ------------------------------------------------------------------ layout

## The crates for some lots, packed into a w x h grid of which only the
## first `n` cells exist (width > 0 forces the grid width). Returns {w, h, cells, used, crates, overflow}:
## each crate {x, y, w, h, size, id, units, name, col, slot}. Crates that
## don't fit go to overflow (stacked on top in the hold; the unit caps of
## the separate holds can add up to more than the grid).
func pack(lot_list: Array, n: int, width := 0) -> Dictionary:
	var d := grid_dims(maxi(1, n))
	if width > 0:
		d = Vector2i(width, maxi(1, int(ceil(float(n) / float(width)))))
	var occ: Array = []
	occ.resize(d.x * d.y)
	occ.fill(false)
	for i in range(n, d.x * d.y):
		occ[i] = true                 # cells past the hull's count
	var placed: Array = []
	var over: Array = []
	var used := 0
	for lot in lot_list:
		var left := int(lot.units)
		var info := item_info(str(lot.id))
		var queue: Array = crates_for(left)
		while not queue.is_empty():
			var sz: String = queue.pop_front()
			var units := mini(left, CELLS_OF[sz] * cell_units())
			var spot := _fit(occ, d, sz)
			if spot.x < 0:
				# no room for this size: split it, or overflow a 1x1
				if sz == "2x2":
					queue.push_front("1x2")
					queue.push_front("1x2")
					continue
				if sz == "1x2":
					queue.push_front("1x1")
					queue.push_front("1x1")
					continue
				over.append({"size": sz, "id": lot.id, "units": units, "name": info.name, "col": info.col, "slot": info.slot, "x": -1, "y": -1, "w": 1, "h": 1})
				left -= units
				continue
			var cw: int = spot.z
			var ch: int = CELLS_OF[sz] / cw
			for yy in range(spot.y, spot.y + ch):
				for xx in range(spot.x, spot.x + cw):
					occ[yy * d.x + xx] = true
			used += cw * ch
			placed.append({"size": sz, "id": lot.id, "units": units, "name": info.name, "col": info.col, "slot": info.slot,
				"x": spot.x, "y": spot.y, "w": cw, "h": ch})
			left -= units
	return {"w": d.x, "h": d.y, "cells": n, "used": used, "crates": placed, "overflow": over}

## First free spot for a crate size, row by row: Vector3i(x, y, width) or
## x = -1. A 1x2 crate stands long-ways (1 wide, 2 deep) or lies across.
func _fit(occ: Array, d: Vector2i, sz: String) -> Vector3i:
	var shapes: Array = [[2, 2]] if sz == "2x2" else ([[1, 2], [2, 1]] if sz == "1x2" else [[1, 1]])
	for y in range(d.y):
		for x in range(d.x):
			for s in shapes:
				var w: int = s[0]
				var h: int = s[1]
				if x + w > d.x or y + h > d.y:
					continue
				var free := true
				for yy in range(y, y + h):
					for xx in range(x, x + w):
						if occ[yy * d.x + xx]:
							free = false
				if free:
					return Vector3i(x, y, w)
	return Vector3i(-1, -1, 0)

## The open hold's crate grid.
func layout() -> Dictionary:
	return pack(lots(), cells())

## The hidden hold's crate grid (empty grid of 0 cells on most hulls).
func hidden_layout() -> Dictionary:
	return pack(hidden_lots(), hidden_cells())

## Crates aboard by size, open and hidden together: {"2x2": n, ...}.
func crate_counts() -> Dictionary:
	var out := {"2x2": 0, "1x2": 0, "1x1": 0}
	for lot in lots() + hidden_lots():
		for sz in crates_for(int(lot.units)):
			out[sz] = int(out[sz]) + 1
	return out

func crate_total() -> int:
	var c := crate_counts()
	return int(c["2x2"]) + int(c["1x2"]) + int(c["1x1"])

# ------------------------------------------------------------- hidden hold

func hidden_cells() -> int:
	var h: Dictionary = g.db.hull(int(g.S.hull_id))
	var v = h.get("hidden", 0)
	return int(v) if v != null else 0

func hidden_cap() -> int:
	return hidden_cells() * cell_units()

## Illicit goods in the hidden hold live in contraband (S.contraband.ghost),
## which the police scan code honours; ore and trade goods live here. Both
## share the hull's hidden cells.
func own_hidden_units() -> int:
	var n := 0
	for k in st().hidden:
		n += int(st().hidden[k])
	return n

func _ghost() -> Dictionary:
	return g.contraband.st().ghost if g.get("contraband") != null else {}

func hidden_units() -> int:
	var n := own_hidden_units()
	for k in _ghost():
		n += int(_ghost()[k])
	return n

func hidden_contents() -> Dictionary:
	var out: Dictionary = st().hidden.duplicate()
	for k in _ghost():
		out["illicit:" + str(k)] = int(_ghost()[k])
	return out

## Units of an item in the open hold.
func open_units(id: String) -> int:
	var p := id.split(":")
	var k := p[1] if p.size() > 1 else ""
	match p[0]:
		"ore":
			var i := int(k)
			return int(g.S.cargo[i]) if i >= 0 and i < g.S.cargo.size() else 0
		"goods":
			return int(g.merchant.st().hold.get(k, 0)) if g.get("merchant") != null else 0
		"illicit":
			return int(g.contraband.st().hold.get(k, 0)) if g.get("contraband") != null else 0
	return 0

## Room for an item back in its open hold (the existing unit caps).
func open_room(id: String) -> int:
	match id.split(":")[0]:
		"ore":
			return maxi(0, int(g.ship.st.get("cap", 0)) - g.total(g.S.cargo))
		"goods":
			return g.merchant.room() if g.get("merchant") != null else 0
		"illicit":
			return maxi(0, int(g.contraband.HOLD) - int(g.contraband.count("hold"))) if g.get("contraband") != null else 0
	return 0

func _add_open(id: String, n: int):
	var p := id.split(":")
	var k := p[1] if p.size() > 1 else ""
	match p[0]:
		"ore":
			g.S.cargo[int(k)] = int(g.S.cargo[int(k)]) + n
		"goods":
			var mh: Dictionary = g.merchant.st().hold
			mh[k] = int(mh.get(k, 0)) + n
			if int(mh[k]) <= 0:
				mh.erase(k)
		"illicit":
			var ch: Dictionary = g.contraband.st().hold
			ch[k] = int(ch.get(k, 0)) + n
			if int(ch[k]) <= 0:
				ch.erase(k)

## Load up to n units of an item into the open hold, as far as there is
## room (v0.35: crates your loader robots carry aboard). Returns units loaded.
func load_units(id: String, n: int) -> int:
	var m := mini(n, open_room(id))
	if m <= 0:
		return 0
	_add_open(id, m)
	return m

func can_hide(id: String) -> bool:
	return id.split(":")[0] in ["ore", "goods", "illicit"]

## Move up to n units of an item from the open hold into the hidden hold.
func to_hidden(id: String, n: int) -> int:
	if not can_hide(id):
		return 0
	var m := mini(n, mini(open_units(id), hidden_cap() - hidden_units()))
	if m <= 0:
		return 0
	_add_open(id, -m)
	if id.begins_with("illicit:"):
		var gk := id.substr(8)
		_ghost()[gk] = int(_ghost().get(gk, 0)) + m
	else:
		st().hidden[id] = int(st().hidden.get(id, 0)) + m
	return m

## Move up to n units back from the hidden hold to the open hold.
func from_hidden(id: String, n: int) -> int:
	if id.begins_with("illicit:"):
		var gk := id.substr(8)
		var gh := int(_ghost().get(gk, 0))
		var gm := mini(n, mini(gh, open_room(id)))
		if gm <= 0:
			return 0
		_add_open(id, gm)
		if gh - gm <= 0:
			_ghost().erase(gk)
		else:
			_ghost()[gk] = gh - gm
		return gm
	var have := int(st().hidden.get(id, 0))
	var m := mini(n, mini(have, open_room(id)))
	if m <= 0:
		return 0
	_add_open(id, m)
	if have - m <= 0:
		st().hidden.erase(id)
	else:
		st().hidden[id] = have - m
	return m

func clear_hidden():
	st().hidden = {}

## After a hull change: what no longer fits the hidden hold goes back to the
## open hold where there is room (anything left stays hidden until it fits).
func settle():
	var over := hidden_units() - hidden_cap()
	if over <= 0:
		return
	for k in hidden_contents().keys():
		if over <= 0:
			break
		over -= from_hidden(str(k), over)

# ---------------------------------------------------------- loader robots

## Crates seen aboard when the hangar last looked (runtime): the hangar's
## loader robots carry the difference on or off the ship.
var seen := {}

## Crates to carry since the last look: {"off": [sizes], "on": [sizes]}, and
## remember the new state.
func take_moves() -> Dictionary:
	var now := crate_counts()
	var out := {"off": [], "on": []}
	if not seen.is_empty():
		for sz in now:
			var d := int(now[sz]) - int(seen.get(sz, 0))
			for i in range(absi(d)):
				(out.on if d > 0 else out.off).append(sz)
	seen = now
	return out
