extends RefCounted
## The decks of the motherships and war bases (mother_deck.gd): two floors
## each, laid out over the outside model at its own size. One tile is 24 world
## units inside and out, so the harbour is where the harbour is, the gun rooms
## are under the guns and the street runs down the middle of the hull.
##
## plan(id): {floors, shops, lifts, outside, marks}, the first four as
## deck_room.gd wants them. marks: what stands where, [kind, floor, x, y, extra],
## placed by mother_deck.gd furnish().

const Grid := preload("res://src/stations/deck_grid.gd")

const W := 120
const H := 55
const UP := 36.0                # gallery height
const COMMAND_LIFT := -150.0    # how far below the command deck the hull lies

## Floor models by place; the hall kit's own twin is used where it has one.
const STREET := "vx_int_dp_isle"
const PLATE := "vx_int_floor_walk"
const DARK := "vx_int_floor_dark"
const DOCK := "vx_int_hangar_deck"

static func plan(id: String) -> Dictionary:
	var a := Grid.new(W, H)
	var b := Grid.new(W, H)
	var p := {"shops": {}, "lifts": [], "marks": []}
	match id:
		"ship:concord":
			_concord_ship(a, b, p)
		"base:concord":
			_concord_base(a, b, p)
		"ship:vharr":
			_vharr_ship(a, b, p)
		"base:vharr":
			_vharr_base(a, b, p)
		"ship:rust":
			_rust_ship(a, b, p)
		_:
			_rust_base(a, b, p)
	var fac := id.get_slice(":", 1)
	if fac == "concord":
		# the citadel kit's dark tile is nearly white under lamps: plain deck instead
		for gr in [a, b]:
			for i in range(gr.tile.size()):
				if gr.tile[i] == DARK:
					gr.tile[i] = DOCK
	if fac == "rust":
		_patch(a)
		_patch(b)
	p["floors"] = [
		{"id": "deck", "name": "HARBOUR DECK", "lv": 1, "crowd": int(p.get("crowd", 52)), "sub": "Harbour · main street · guns", "grid": a},
		{"id": "command", "name": "COMMAND DECK", "lv": 2, "crowd": 12, "sub": "War room · bridge", "grid": b}]
	p["outside"] = {"model": ("vx_cut_mother_" if id.begins_with("ship") else "vx_cut_warbase_") + fac, "pieces": 8, "piece": 360.0,
		"at": Vector2(W, H) * 0.5, "lift": [-27.0, COMMAND_LIFT], "scale": 1.0}
	if fac == "vharr":                  # its hull is one voxel to the rooms' three: plates of their own size instead
		p["outside"] = {"rim": 7, "plate": "vx_rim_hive"}
	return p

## The clans mend their floors with whatever plate is about.
static func _patch(gr):
	for y in range(gr.h):
		for x in range(gr.w):
			var i: int = y * gr.w + x
			if gr.tile[i] == STREET:
				var k := absi(hash(Vector2i(x / 3, (y + x / 3) / 2))) % 10
				if k < 5:
					gr.tile[i] = PLATE if k < 3 else DARK

static func _mark(p: Dictionary, f: int, list: Array):
	for m in list:
		p.marks.append([m[0], f, float(m[1]), float(m[2])] + m.slice(3))

## The way out to your berth, and the lift between the two decks.
static func _lifts(p: Dictionary, out: Vector2, core: Vector2, top: Vector2):
	p.lifts = [
		{"id": "berth", "fl": 0, "x": out.x, "y": out.y, "to": -1, "label": "YOUR BERTH", "sign": "▼ YOUR BERTH"},
		{"id": "up", "fl": 0, "x": core.x, "y": core.y, "to": 1, "label": "COMMAND DECK", "sign": "▲ WAR ROOM · BRIDGE"},
		{"id": "down", "fl": 1, "x": top.x, "y": top.y, "to": 0, "label": "HARBOUR DECK", "sign": "▼ MAIN STREET · HARBOUR"}]

# ----------------------------------------------------------------- Concord

## Steadfast Accord: one straight avenue from the harbour in the bow, past the
## citadel's core, to the engines; gun rooms out in the six sponsons.
static func _concord_ship(a, b, p: Dictionary):
	a.rect(75, 23, 109, 32, 0, DOCK, "Harbour")
	a.rect(69, 25, 75, 30, 0, DARK, "Gatehouse")
	a.rect(18, 22, 69, 33, 0, STREET, "The Avenue")
	a.rect(18, 26, 69, 29, 0, PLATE, "The Avenue")
	a.rect(26, 14, 68, 22, UP, PLATE, "Gallery")
	a.rect(18, 17, 26, 22, UP, PLATE, "Gallery")
	for x in [26, 45, 60]:
		a.stairs(x, 22, 4, 0, UP)
	# the sponsons
	a.octagon(18, 9, 26, 17, 2, UP, DARK, "Gun room 1")
	a.octagon(38, 9, 46, 14, 2, UP, DARK, "Gun room 3")
	a.rect(42, 12, 46, 14, UP, DARK, "Gun room 3")
	a.octagon(59, 11, 67, 18, 2, UP, DARK, "Gun room 5")
	a.octagon(18, 36, 26, 45, 2, 0, DARK, "Gun room 2")
	a.octagon(59, 36, 67, 44, 2, 0, DARK, "Gun room 6")
	a.rect(20, 33, 24, 37, 0, PLATE, "Gun room 2")
	a.rect(61, 33, 65, 37, 0, PLATE, "Gun room 6")
	a.rect(26, 33, 58, 38, 0, PLATE, "The Avenue")
	a.rect(16, 25, 18, 30, 0, DARK, "Engine hall")
	a.rect(8, 18, 16, 37, 0, DARK, "Engine hall")
	# the core tower stands in the avenue
	a.clear(33, 24, 39, 26)
	p.shops = {"guns": [0, 26, 14], "armour": [0, 47, 14], "cafe": [0, 34, 14], "pharmacy": [0, 26, 33], "yard": [0, 34, 33], "rations": [0, 42, 33], "haulers": [0, 50, 33]}
	b.octagon(24, 21, 38, 34, 4, 0, PLATE, "War room")
	b.rect(38, 25, 43, 30, 0, DARK, "Ready room")
	b.octagon(43, 20, 58, 35, 5, 0, PLATE, "Bridge")
	_lifts(p, Vector2(77.5, 23.8), Vector2(36, 26.6), Vector2(40.5, 25.6))
	_mark(p, 0, [["pad", 83.5, 27.6, 0], ["pad", 93.8, 27.6, 1], ["pad", 103.6, 27.6, 2], ["harbour", 80.5, 24.0],
		["core", 11.6, 27.5], ["engine", 9.4, 21.2], ["engine", 9.4, 33.8], ["rail_gun", 22, 11.6, -1], ["rail_gun", 42, 11.4, -1], ["rail_gun", 63, 13.4, -1], ["rail_gun", 22, 42.4, 1], ["rail_gun", 63, 41.6, 1],
		["fountain", 55, 27.5], ["board", 66.6, 23.2], ["garden", 21.0, 24.2], ["garden", 21.0, 31.0],
		["column", 24.4, 23.2], ["column", 31.4, 23.2], ["column", 43.4, 23.2], ["column", 51.4, 23.2], ["column", 58.4, 23.2],
		["column", 26, 32.2], ["column", 34, 32.2], ["column", 42, 32.2], ["column", 50, 32.2], ["column", 58, 32.2],
		["banner", 47, 25.2], ["banner", 62.8, 25.2], ["banner", 47, 30.4], ["banner", 62.8, 30.4],
		["seats", 41.6, 24.8], ["seats", 41.6, 30.4], ["seats", 52, 30.6], ["seats", 66.4, 30.8], ["seats", 29.4, 30.6],
		["stall", 57.8, 19.6, 0], ["crates", 78.4, 30.8], ["crates", 88.6, 23.8], ["crates", 98.8, 31.2], ["crates", 106.4, 23.8], ["cart", 90, 31], ["loader", 86.8, 30.6]])
	_mark(p, 1, [["table", 31, 27.4], ["map", 31, 21.6], ["seats", 26.2, 24.6], ["seats", 26.2, 31.0], ["banner", 27.4, 22.6], ["banner", 34.6, 22.6],
		["helm", 53.6, 23.8], ["helm", 53.6, 31.4], ["helm", 55.4, 27.6], ["admiral", 47.4, 27.4], ["banner", 45.4, 23.2], ["column", 49, 21.0], ["column", 49, 33.8]])

## Aurel Bastion: a round town inside the ring walls, the lift up its middle.
static func _concord_base(a, b, p: Dictionary):
	a.rect(68, 23, 104, 34, 0, DOCK, "Harbour")
	a.rect(56, 26, 68, 31, 0, DARK, "Gatehouse")
	a.ellipse(44, 24.5, 14.4, 13.4, 0, STREET, "The Round")
	a.ellipse(44, 24.5, 9.5, 8.6, 0, PLATE, "The Round")
	a.rect(32, 8, 56, 16, UP, PLATE, "Gallery")
	a.rect(34, 16, 54, 18, 0, STREET, "The Round")
	a.stairs(34, 16, 4, 0, UP)
	a.stairs(50, 16, 4, 0, UP)
	a.rect(36, 34, 52, 39, 0, PLATE, "The Round")
	# along the ring wall to two of its turrets
	a.rect(26, 12, 32, 15, UP, DARK, "Ring wall")
	a.ellipse(24.5, 13, 3.9, 3.9, UP, DARK, "Turret 9")
	a.rect(56, 12, 61, 15, UP, DARK, "Ring wall")
	a.ellipse(63.5, 13, 3.9, 3.9, UP, DARK, "Turret 2")
	# west: the works, and down to the garden dome
	a.rect(22, 24, 31, 28, 0, DARK, "West tunnel")
	a.rect(12, 20, 22, 31, 0, DARK, "Power hall")
	a.rect(15, 31, 18, 35, 0, DARK, "Garden dome")
	a.ellipse(16, 38, 5.2, 4.6, 0, "vx_int_floor_plaza", "Garden dome")
	a.clear(41, 22, 47, 24)
	p.shops = {"guns": [0, 32, 8], "cafe": [0, 40, 8], "armour": [0, 48, 8], "pharmacy": [0, 36, 34], "yard": [0, 44, 34]}
	b.ellipse(40, 24, 8.5, 7.5, 0, PLATE, "War room")
	b.rect(47, 22, 52, 27, 0, DARK, "Ready room")
	b.octagon(52, 17, 66, 32, 5, 0, PLATE, "Bridge")
	p["crowd"] = 46
	_lifts(p, Vector2(70.5, 23.8), Vector2(44, 24.6), Vector2(49.5, 22.6))
	_mark(p, 0, [["pad", 77.8, 28.6, 0], ["pad", 88.2, 28.6, 1], ["pad", 98.2, 28.6, 2], ["harbour", 73.5, 24.0],
		["core", 16.4, 25.0], ["engine", 13.8, 21.8], ["engine", 13.8, 29.2], ["rail_gun", 24.5, 12.2, -1], ["rail_gun", 63.5, 12.2, -1],
		["fountain", 44, 30.2], ["board", 54.4, 21.6], ["garden", 13.8, 37.2], ["garden", 18.2, 37.0], ["garden", 16, 40.4],
		["column", 38.6, 17.4], ["column", 49.4, 17.4], ["column", 35.4, 23.6], ["column", 52.6, 23.6], ["column", 36, 32.6], ["column", 52, 32.6],
		["banner", 39.8, 24.2], ["banner", 48.2, 24.2], ["seats", 35, 27.6], ["seats", 52.4, 27.8], ["seats", 38.6, 20.8], ["seats", 49.4, 20.8],
		["stall", 33.2, 21.2, 0], ["stall", 42, 18.4, 1], ["stall", 46.2, 18.4, 0], ["crates", 71.0, 32.4], ["crates", 82.8, 24], ["crates", 93.4, 33.0], ["crates", 101.6, 24], ["cart", 84.6, 32.4], ["loader", 80.8, 32.0]])
	_mark(p, 1, [["table", 40, 24.6], ["map", 40, 17.8], ["seats", 34.2, 24], ["seats", 40, 29.6], ["banner", 36.6, 19.4], ["banner", 43.4, 19.4],
		["helm", 61.8, 20.8], ["helm", 61.8, 28.6], ["helm", 63.4, 24.8], ["admiral", 56.0, 24.6], ["banner", 54.2, 20.4], ["column", 58, 18.2], ["column", 58, 30.8]])

# ------------------------------------------------------------------- Vharr

## Broodcrown: from the maw down the throat into the feeding cavern under the
## back plates, the heart beside it, the hatchery below, a spine to the drives.
static func _vharr_ship(a, b, p: Dictionary):
	a.rect(79, 23, 105, 32, 0, DOCK, "The Maw")
	a.ellipse(105, 27.5, 3.4, 4.4, 0, DOCK, "The Maw")
	a.rect(66, 25, 80, 30, 0, DARK, "The Throat")
	a.ellipse(54, 26, 15.4, 7.6, 0, STREET, "Feeding cavern")
	a.rect(42, 20, 66, 33, 0, STREET, "Feeding cavern")
	a.ellipse(54, 27, 9, 4, 0, PLATE, "Feeding cavern")
	a.rect(41, 12, 65, 20, UP, PLATE, "Upper shelf")
	a.stairs(43, 20, 4, 0, UP)
	a.stairs(60, 20, 4, 0, UP)
	a.rect(43, 33, 59, 38, 0, PLATE, "Feeding cavern")
	a.ellipse(32, 22, 6.8, 6.2, 0, STREET, "The Heart")
	a.rect(36, 23, 42, 28, 0, STREET, "The Heart")
	a.ellipse(31.5, 37.5, 7.4, 4.8, 0, STREET, "Hatchery")
	a.rect(33, 27, 37, 35, 0, DARK, "Hatchery")
	a.rect(17, 25, 28, 29, 0, DARK, "The Spine")
	a.ellipse(13.5, 27, 5.2, 7.4, 0, DARK, "Drive glands")
	a.rect(65, 13, 69, 20, UP, DARK, "Spitter nest")
	a.ellipse(70, 15, 3.8, 3.6, UP, DARK, "Spitter nest")
	a.ellipse(64, 38.5, 4.6, 3.6, 0, DARK, "Lower nest")
	a.rect(61, 32, 64, 37, 0, DARK, "Lower nest")
	p.shops = {"guns": [0, 41, 12], "grill": [0, 49, 12], "ordnance": [0, 57, 12], "pharmacy": [0, 43, 33], "fleet": [0, 51, 33]}
	b.ellipse(58, 27, 8.4, 7.4, 0, STREET, "War pit")
	b.rect(65, 25, 71, 30, 0, DARK, "Nerve stem")
	b.ellipse(77, 27, 7.6, 6.6, 0, STREET, "The Eye")
	p["crowd"] = 40
	_lifts(p, Vector2(81.5, 23.8), Vector2(66.5, 24.2), Vector2(67.8, 25.6))
	_mark(p, 0, [["pad", 83.8, 27.8, 0], ["pad", 92.2, 27.8, 1], ["pad", 101.4, 27.8, 2], ["harbour", 87.0, 24.0],
		["core", 31.8, 21.0], ["engine", 11.8, 23.4], ["engine", 11.8, 31.0], ["rail_gun", 70.4, 14.2, -1], ["rail_gun", 64, 39.6, 1],
		["fountain", 54, 27.4], ["board", 49.2, 21.8],
		["pod", 27.2, 36.4, 0], ["pod", 30.2, 35.2, 1], ["pod", 29.8, 38.6, 2], ["pod", 33.6, 39.2, 0], ["pod", 36.4, 37.6, 1], ["pod", 26.8, 39.4, 1],
		["column", 41.0, 23.4], ["column", 48.0, 24.0], ["column", 59.4, 24.0], ["column", 66.2, 28.8], ["column", 45.0, 30.6], ["column", 60.0, 31.4], ["column", 70.4, 26.0], ["column", 74.6, 26.0], ["column", 22.4, 26.0], ["column", 18.6, 26.0],
		["home", 27.8, 19.0, 0], ["home", 36.4, 18.8, 1], ["garden", 28.4, 25.2], ["garden", 35.6, 25.0],
		["seats", 46.6, 27.6], ["seats", 61.4, 27.6], ["seats", 54, 31.6], ["stall", 41.6, 29.4, 0], ["stall", 66.2, 21.6, 1], ["stall", 56.8, 18.6, 1],
		["crates", 80.4, 30.8], ["crates", 88.4, 31.0], ["crates", 96.6, 24.0], ["crates", 97.0, 31.0], ["loader", 86.6, 31.0]])
	_mark(p, 1, [["table", 58, 27.4], ["map", 58, 20.8], ["column", 52.4, 23.2], ["column", 63.6, 22.8], ["home", 52.8, 31.0, 0], ["garden", 62.8, 32.0],
		["helm", 80.8, 24.0], ["helm", 80.8, 30.6], ["helm", 82.6, 27.6], ["admiral", 74.8, 27.0], ["column", 73.0, 22.6], ["column", 73.4, 31.8]])

## The Hollow Brood: caverns grown through the rock, the heart in the middle.
static func _vharr_base(a, b, p: Dictionary):
	a.rect(69, 23, 99, 32, 0, DOCK, "The Maw")
	a.rect(55, 25, 70, 30, 0, DARK, "The Throat")
	a.ellipse(43, 24, 15.6, 8.8, 0, STREET, "Feeding cavern")
	a.ellipse(44, 26, 9, 4.6, 0, PLATE, "Feeding cavern")
	a.rect(32, 9, 56, 17, UP, PLATE, "Upper shelf")
	a.rect(33, 17, 55, 20, 0, STREET, "Feeding cavern")
	a.stairs(34, 17, 4, 0, UP)
	a.stairs(50, 17, 4, 0, UP)
	a.rect(45, 32, 61, 37, 0, PLATE, "Feeding cavern")
	a.rect(45, 30, 58, 32, 0, STREET, "Feeding cavern")
	a.ellipse(36.5, 42, 10.4, 5.4, 0, STREET, "Hatchery")
	a.rect(34, 31, 39, 38, 0, DARK, "Hatchery")
	a.ellipse(18.5, 30.5, 6.6, 5.4, 0, STREET, "Drive glands")
	a.rect(23, 27, 31, 31, 0, DARK, "The Spine")
	a.rect(56, 11, 61, 15, UP, DARK, "Spitter nest")
	a.ellipse(64, 12.5, 4.4, 3.8, UP, DARK, "Spitter nest")
	p.shops = {"guns": [0, 32, 9], "grill": [0, 40, 9], "armour": [0, 48, 9], "pharmacy": [0, 45, 32], "fleet": [0, 53, 32]}
	b.ellipse(41, 22.5, 9, 7.8, 0, STREET, "War pit")
	b.rect(49, 21, 55, 26, 0, DARK, "Nerve stem")
	b.ellipse(61, 23, 7.8, 6.8, 0, STREET, "The Eye")
	p["crowd"] = 40
	_lifts(p, Vector2(71.5, 23.8), Vector2(56.5, 24.4), Vector2(52, 21.6))
	_mark(p, 0, [["pad", 75.6, 27.8, 0], ["pad", 84.8, 27.8, 1], ["pad", 94.2, 27.8, 2], ["harbour", 80.2, 24.0],
		["core", 41.6, 21.8], ["engine", 15.4, 29.0], ["engine", 16.0, 33.2], ["rail_gun", 64.6, 11.8, -1],
		["fountain", 48.6, 27.2], ["board", 46.0, 18.8],
		["pod", 29.6, 41.2, 0], ["pod", 32.6, 39.6, 1], ["pod", 32.4, 43.6, 2], ["pod", 36.4, 42.2, 0], ["pod", 40.2, 40.2, 1], ["pod", 40.6, 44.0, 2], ["pod", 44.0, 42.4, 0], ["pod", 36.8, 45.2, 1],
		["column", 32.0, 21.6], ["column", 35.4, 28.6], ["column", 51.4, 22.0], ["column", 54.4, 29.2], ["column", 60.0, 26.0], ["column", 65.0, 26.0], ["column", 28.0, 28.0],
		["home", 21.4, 27.8, 0], ["home", 30.2, 24.4, 1], ["garden", 38.4, 24.8], ["garden", 45.4, 24.0], ["garden", 21.6, 33.4],
		["seats", 41.6, 28.6], ["seats", 52.2, 25.4], ["stall", 33.0, 25.4, 0], ["stall", 41.4, 18.4, 1], ["stall", 39.8, 15.6, 1],
		["crates", 70.6, 30.8], ["crates", 80.0, 31.0], ["crates", 89.6, 24.0], ["crates", 97.4, 31.0], ["loader", 78.2, 31.0]])
	_mark(p, 1, [["table", 41, 23.0], ["map", 41, 16.2], ["column", 35.0, 18.8], ["column", 46.8, 18.8], ["home", 35.4, 27.2, 0], ["garden", 46.0, 27.6],
		["helm", 64.8, 20.0], ["helm", 64.8, 26.6], ["helm", 66.4, 23.6], ["admiral", 58.8, 23.0], ["column", 57.0, 18.6], ["column", 57.2, 27.8]])

# -------------------------------------------------------------- Rustbanner

## Old Thunder: a scrap town between the container yard and the open dry dock,
## the foundry aft, and the whole thing lashed to a rock.
static func _rust_ship(a, b, p: Dictionary):
	a.rect(20, 36, 85, 46, 0, DOCK, "Dry dock")
	a.rect(34, 23, 84, 29, 0, STREET, "Scrap Row")
	a.rect(36, 16, 72, 23, UP, PLATE, "Upper Row")
	a.rect(72, 20, 80, 23, UP, PLATE, "Upper Row")
	a.stairs(44, 23, 4, 0, UP)
	a.stairs(62, 23, 4, 0, UP)
	a.stairs(74, 23, 4, 0, UP)
	a.rect(36, 29, 60, 34, 0, PLATE, "Scrap Row")
	a.rect(64, 29, 76, 32, 0, STREET, "Scrap Row")
	a.rect(60, 29, 64, 36, 0, DARK, "Dock ramp")
	a.rect(78, 29, 82, 36, 0, DARK, "Dock ramp")
	# up and over into the container yard
	a.rect(52, 14, 56, 21, UP, PLATE, "Container yard")
	a.rect(35, 9, 60, 14, UP, DARK, "Container yard")
	a.rect(11, 22, 33, 33, 0, DARK, "The Foundry")
	a.rect(32, 25, 35, 29, 0, DARK, "The Foundry")
	a.ellipse(24, 40.5, 6, 5.4, 0, DOCK, "Dry dock")
	p.shops = {"guns": [0, 36, 16], "bar": [0, 44, 16], "armour": [0, 56, 16], "noodles": [0, 64, 16], "bots": [0, 36, 29], "yard": [0, 44, 29], "haulers": [0, 52, 29]}
	b.rect(43, 19, 58, 31, 0, STREET, "War shack")
	b.rect(58, 23, 63, 28, 0, DARK, "Gantry")
	b.octagon(63, 18, 78, 32, 3, 0, PLATE, "The Wheelhouse")
	p["crowd"] = 62
	_lifts(p, Vector2(55, 37.0), Vector2(70, 24.2), Vector2(60.5, 23.6))
	_mark(p, 0, [["pad", 60.4, 41.4, 0], ["pad", 70.4, 41.4, 1], ["pad", 80.0, 41.4, 2], ["harbour", 51.4, 37.2], ["ribs", 33.5, 41.4],
		["core", 22.4, 27.0], ["engine", 13.4, 25.0], ["engine", 13.4, 31.0], ["rail_gun", 28.6, 44.4, 1], ["rail_gun", 51.6, 44.4, 1],
		["fountain", 55, 26.4], ["board", 49.6, 23.8], ["names", 22.4, 23.0],
		["home", 38, 10.6, 0], ["home", 42, 10.8, 1], ["home", 46, 10.4, 2], ["home", 50, 10.8, 0], ["home", 58, 11.2, 1], ["home", 66.2, 30.6, 2], ["home", 70.2, 30.6, 0], ["home", 74.2, 30.6, 1], ["home", 81.8, 24.6, 2], ["home", 35.8, 24.6, 1],
		["stall", 40.6, 24.4, 0], ["stall", 59, 24.6, 1], ["stall", 80.4, 27.8, 2], ["stall", 72.2, 27.8, 0], ["stall", 76.6, 21.2, 1], ["stall", 39.2, 13.0, 2], ["stall", 48.2, 13.0, 0],
		["column", 38.4, 27.6], ["column", 50.4, 27.8], ["column", 66.6, 27.8], ["column", 77.8, 27.8], ["banner", 47, 27.4], ["banner", 62.4, 27.8], ["banner", 26, 23.2], ["banner", 19, 23.2],
		["seats", 45, 27.6], ["seats", 58.4, 28.0], ["seats", 69.4, 27.4], ["garden", 53.6, 24.0], ["garden", 74.6, 27.8],
		["crane", 42.0, 37.2], ["crane", 65.6, 37.2], ["crates", 47.6, 37.8], ["crates", 47.2, 44.2], ["crates", 75.4, 37.4], ["crates", 66.0, 44.6], ["crates", 83.4, 44.6], ["crates", 30.0, 24.0], ["crates", 29.6, 31.4], ["cart", 75.4, 44.4], ["loader", 56.2, 44.0], ["loader", 28.0, 28.4]])
	_mark(p, 1, [["table", 50.4, 25.6], ["map", 50.4, 19.0], ["seats", 45, 28.6], ["home", 45.4, 21.0, 0], ["stall", 55.6, 20.8, 2], ["banner", 48, 20.0], ["banner", 53, 20.0], ["garden", 55.8, 29.4],
		["helm", 74.0, 21.2], ["helm", 74.0, 28.8], ["helm", 75.6, 25.2], ["admiral", 68.8, 24.8], ["banner", 66.4, 20.2], ["column", 70, 19.4], ["column", 70, 30.6]])

## Chainrock: a town in a pit, the crane tower in its middle, the foundry and
## the wreckers' slip on the rocks either side.
static func _rust_base(a, b, p: Dictionary):
	a.rect(47, 37, 84, 47, 0, DOCK, "Wreckers' harbour")
	a.ellipse(53, 23, 15.8, 9.6, 0, STREET, "The Pit")
	a.rect(41, 7, 65, 15, UP, PLATE, "Pit rim")
	a.rect(42, 15, 64, 19, 0, STREET, "The Pit")
	a.stairs(43, 15, 4, 0, UP)
	a.stairs(51, 15, 4, 0, UP)
	a.stairs(59, 15, 4, 0, UP)
	a.rect(41, 26, 65, 31, 0, STREET, "The Pit")
	a.rect(41, 31, 49, 36, 0, PLATE, "The Pit")
	a.rect(57, 31, 65, 36, 0, PLATE, "The Pit")
	a.rect(50, 30, 56, 38, 0, DARK, "Dock ramp")
	a.rect(26, 24, 39, 28, 0, DARK, "Slag tunnel")
	a.rect(10, 20, 27, 32, 0, DARK, "The Foundry")
	a.rect(67, 20, 73, 24, 0, DARK, "Container yard")
	a.rect(71, 15, 86, 25, 0, DARK, "Container yard")
	a.rect(21, 40, 43, 48, 0, DOCK, "Wreckers' slip")
	a.rect(42, 41, 48, 45, 0, DARK, "Wreckers' slip")
	p.shops = {"guns": [0, 41, 7], "noodles": [0, 49, 7], "armour": [0, 57, 7], "bots": [0, 41, 31], "haulers": [0, 57, 31]}
	b.ellipse(49, 23.5, 9, 7.6, 0, STREET, "War shack")
	b.rect(57, 22, 63, 27, 0, DARK, "Gantry")
	b.octagon(63, 17, 78, 31, 3, 0, PLATE, "The Wheelhouse")
	p["crowd"] = 58
	_lifts(p, Vector2(58.5, 37.8), Vector2(53, 21.0), Vector2(60, 22.6))
	_mark(p, 0, [["pad", 59.8, 42.0, 0], ["pad", 69.4, 42.0, 1], ["pad", 78.8, 42.0, 2], ["harbour", 62.4, 38.0], ["ribs", 32, 44.2],
		["core", 18.6, 26.4], ["engine", 12.4, 23.0], ["engine", 12.4, 30.0], ["fountain", 47.4, 24.4], ["board", 57.6, 18.6],
		["home", 74, 16.6, 0], ["home", 78, 16.8, 1], ["home", 82, 16.6, 2], ["home", 84.4, 20.6, 0], ["home", 79.0, 22.8, 2], ["home", 41.0, 20.2, 1], ["home", 65.0, 20.2, 0], ["home", 67.0, 26.4, 2],
		["stall", 46.2, 20.0, 0], ["stall", 60.6, 20.2, 1], ["stall", 41.4, 25.2, 2], ["stall", 62.6, 24.6, 0], ["stall", 49, 15.7, 1], ["stall", 74.0, 21.2, 1],
		["column", 49.2, 20.6], ["column", 57, 21.4], ["column", 44.4, 27.6], ["column", 61.8, 27.8], ["banner", 50.6, 28.8], ["banner", 55.4, 28.8], ["banner", 22, 21.2], ["banner", 15.6, 21.2],
		["seats", 54.6, 26.0], ["seats", 58.4, 24.6], ["seats", 44, 22.6], ["garden", 51.0, 25.4], ["garden", 64.4, 28.8],
		["crane", 53.4, 38.6], ["crane", 74.2, 38.2], ["crates", 49.0, 38.6], ["crates", 49.2, 45.2], ["crates", 65.2, 45.6], ["crates", 82.2, 45.6], ["crates", 24.2, 22.0], ["crates", 24.0, 30.6], ["cart", 73.8, 45.6], ["loader", 55.2, 45.2], ["loader", 76.6, 20.4]])
	_mark(p, 1, [["table", 49, 24.4], ["map", 49, 17.2], ["seats", 43.2, 26.0], ["home", 43.6, 20.6, 0], ["stall", 54.0, 19.8, 2], ["banner", 46.4, 18.6], ["banner", 51.6, 18.6], ["garden", 53.6, 28.6],
		["helm", 74.0, 20.4], ["helm", 74.0, 28.0], ["helm", 75.6, 24.4], ["admiral", 68.8, 24.0], ["banner", 66.4, 19.2], ["column", 70, 18.4], ["column", 70, 29.6]])
