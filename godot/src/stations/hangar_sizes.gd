extends RefCounted
## v0.25 hangar sizes (#70): which hangar a hull lands in and how big each
## one is. Hulls are drawn at true scale (ship_layout.gd hull_k), so a hangar
## is sized for its class:
##  * "S_pad": an open pad deck, four landing pads for small ships;
##  * "M", "L", "XL": hangars with a row of bays for that class (an XL
##    hangar has one capital bay and two small pads for shuttles);
##  * "external": the Worldbreaker (class X) is too big for any hangar. It
##    moors against a docking arm; you walk a gangway tube into an airlock
##    lobby that looks out on the ship through big windows.
## Static only, so home-base hangars (base rooms) can size their rooms with
## the same numbers: hangar_size_for(hull_index), spec(size), floor_size(size).
##
## All measures are in deck tiles (24 wu, ship_layout.gd T).

const ShipLayout := preload("res://src/stations/ship_layout.gd")

const SIDE := 7
const DOOR_K := 160.0 / 176.0    # a space door's opening over its bay's width (docking.py)
const SIZES := ["S_pad", "M", "L", "XL", "external"]

## Hangar for a hull class.
static func size_for_class(cls: String) -> String:
	match cls:
		"S":
			return "S_pad"
		"M":
			return "M"
		"L":
			return "L"
		"XL":
			return "XL"
		"X":
			return "external"
	return "M"

static var _hulls: Array = []

## Hangar for a hull (index into content.json HULLS). db is the game's
## database (g.db) when you have it; without one content.json is read.
static func hangar_size_for(hull_index: int, db = null) -> String:
	return size_for_class(hull_class(hull_index, db))

static func hull_class(hull_index: int, db = null) -> String:
	if db != null and db.has_method("hull"):
		return str(db.hull(hull_index).get("cls", "S"))
	var hs := _content_hulls()
	if hull_index >= 0 and hull_index < hs.size():
		return str(hs[hull_index].get("cls", "S"))
	return "S"

## Class of a hull by its key ("nomad" -> "M"); "S" if unknown.
static func cls_of_key(key: String) -> String:
	for h in _content_hulls():
		if str(h.get("key", "")) == key:
			return str(h.get("cls", "S"))
	return "S"

static func _content_hulls() -> Array:
	if _hulls.is_empty():
		var f := FileAccess.open("res://content.json", FileAccess.READ)
		if f != null:
			var d = JSON.parse_string(f.get_as_text())
			f.close()
			if d is Dictionary:
				_hulls = d.get("HULLS", [])
	return _hulls

## Everything about one hangar size:
##  w, h        floor size (tiles); bays run rows 0..bay_d-1 along the north
##              wall (the space doors), the walkway fills rows bay_d..h-1
##  bay_d       bay depth (tiles)
##  bays        [{x0, w, cls, cy}]: west column, width, the class it takes,
##              the parked ship's centre row
##  cls         the class of ship the hangar is for
##  zoom, wide  camera zoom on foot and while a ship lands or launches
##              (fixed on-foot view, exchange.gd); external moorings zoom out to
##              lobby_zoom in the lobby, so the ship outside reads
##  side        width of the service lane at each end, with a lift in it
##              (hangar_kit.gd); the bays start past the west one
##  pace        walking speed multiplier (big hangars are long walks)
##  lamp        {col, h, r, every}: ceiling light colour, height (wu),
##              radius (wu) and spacing (tiles)
##  sun, amb    shader sun power and ambient colour
##  name        what the hangar is called in the HUD
static func spec(size: String) -> Dictionary:
	match size:
		"S_pad":
			return {"w": 94, "h": 36, "bay_d": 26, "side": SIDE, "cls": "S", "name": "PAD DECK",
				"bays": _row(4, 20, SIDE, "S", 11.5), "zoom": 3.6, "wide": 1.4, "pace": 1.0,
				"lamp": {"col": Color(1.0, 0.84, 0.6), "h": 40.0, "r": 200.0, "every": 7},
				"sun": 0.9, "amb": Color(0.24, 0.26, 0.32)}
		"M":
			return {"w": 119, "h": 56, "bay_d": 46, "side": SIDE, "cls": "M", "name": "HANGAR M",
				"bays": _row(3, 35, SIDE, "M", 22.0), "zoom": 2.6, "wide": 0.95, "pace": 1.15,
				"lamp": {"col": Color(1.0, 0.86, 0.66), "h": 70.0, "r": 300.0, "every": 9},
				"sun": 0.85, "amb": Color(0.23, 0.26, 0.31)}
		"L":
			return {"w": 94, "h": 72, "bay_d": 62, "side": SIDE, "cls": "L", "name": "HANGAR L",
				"bays": _row(2, 40, SIDE, "L", 29.5), "zoom": 1.85, "wide": 0.56, "pace": 1.35,
				"lamp": {"col": Color(1.0, 0.84, 0.64), "h": 110.0, "r": 420.0, "every": 12},
				"sun": 0.8, "amb": Color(0.21, 0.25, 0.31)}
		"XL":
			var bays: Array = [{"x0": SIDE, "w": 65, "cls": "XL", "cy": 47.0}]
			for i in range(2):
				bays.append({"x0": SIDE + 65 + i * 20, "w": 20, "cls": "S", "cy": 81.5})
			return {"w": 119, "h": 106, "bay_d": 96, "side": SIDE, "cls": "XL", "name": "CAPITAL HANGAR",
				"bays": bays, "zoom": 1.35, "wide": 0.4, "pace": 1.55,
				"lamp": {"col": Color(1.0, 0.82, 0.62), "h": 160.0, "r": 560.0, "every": 16},
				"sun": 0.75, "amb": Color(0.2, 0.24, 0.32)}
		"external":
			# the lobby: rows lobby_y..h-1; north of it the docking arm crosses
			# open space to where the ship moors (rows 0..lobby_y-1)
			return {"w": 56, "h": 104, "bay_d": 88, "lobby_y": 88, "cls": "X", "name": "DOCKING ARM",
				"bays": [{"x0": 0, "w": 56, "cls": "X", "cy": 15.0}], "zoom": 2.8, "lobby_zoom": 0.95, "wide": 0.4, "pace": 1.45,
				"lamp": {"col": Color(1.0, 0.85, 0.66), "h": 60.0, "r": 260.0, "every": 8},
				"sun": 0.85, "amb": Color(0.2, 0.24, 0.33)}
	return spec("M")

static func _row(n: int, w: int, x0: int, cls: String, cy: float) -> Array:
	var out: Array = []
	for i in range(n):
		out.append({"x0": x0 + i * w, "w": w, "cls": cls, "cy": cy})
	return out

## Floor size of a hangar in tiles.
static func floor_size(size: String) -> Vector2i:
	var s := spec(size)
	return Vector2i(int(s.w), int(s.h))

## Floor size in world units (wu).
static func floor_wu(size: String) -> Vector2:
	return Vector2(floor_size(size)) * ShipLayout.T

## True-scale length and beam of a hull model in tiles.
static func hull_tiles(dims: Vector2, cls: String, key := "") -> Vector2:
	return dims * ShipLayout.V * ShipLayout.hull_k(cls, key) / ShipLayout.T

## Whether a hull of this class (and footprint, in model voxels) fits a bay
## and through its space door, with room to spare either side. A new ship that
## fails this (test_hangar_scale) needs a bigger bay, not a smaller drawing.
static func fits(bay: Dictionary, bay_d: int, dims: Vector2, cls: String, key := "") -> bool:
	var t := hull_tiles(dims, cls, key)
	t.y *= float(ShipLayout.GROWN.get(key, {}).get("folded", 1.0))      # (it comes in with its wings folded)
	return t.y <= float(bay.w) * DOOR_K - 0.8 and t.x <= float(bay_d) - 2.0
