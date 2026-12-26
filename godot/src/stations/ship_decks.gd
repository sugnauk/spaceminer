extends RefCounted
## Decks drawn by hand, one per ship: where its rooms, doors, partitions,
## fittings, freight and lamps are, and the pieces only that ship has
## (art/voxel/pipeline/ship_decks.py, vx_sk_<ship>_<piece>). A hull with a row
## here is laid out from it by ship_layout.gd; the others still get the plan
## ship_layout.gd works out from their size and role.
##
## All places are in deck tiles, x from the port side and y from the nose.
##  size    [cols, rows]: must be what size_for() gives the hull, or the row
##          is left alone (the model was rebuilt at another size)
##  rooms   fore to aft [kind, rows]; a bulkhead stands between two kinds
##  doors   {row: column} of the hatch in each bulkhead
##  parts   partitions running fore and aft: [x, y0, y1]
##  fit     what you use, as ship_layout.FIT: [kind, x, y] or with a model of
##          this ship's own as a fourth. At least the storage the worked out
##          plan had, or an owner's gear would have nowhere to go.
##  set     its own pieces: [piece, x, y, [footprints x0, y0, x1, y1]...]
##  floor   {piece: row} for a piece you walk about in: it is drawn under
##          everything aft of that row
##  bays    where the hold's crates stand: [x, y, w, h]. Angus's rule: the
##          hold is as big as what the ship carries. A tile takes four of the
##          hull's `cargo` cells a layer, three layers at most: haulers and
##          miners get a full load in about one, everyone else within two and
##          a half; row in front of the fittings on the bulkhead stays free
##  spots   where the crew sit, sleep and stand: [kind, x, y, face in degrees,
##          0 east, 90 aft]; ship_layout.spots() lists the kinds
##  lights  [x, y, reach, colour, strength]
##  wash    {kind: [colour, strength]}: lamps evenly over that room as well
##  own     true: the deck is `size` whatever size_for() works out, so a big
##          ship's rooms can stop where her hull narrows (the large ships)

## More ships are in the files MORE names; plan() and all() know them all.

const MORE := [preload("res://src/stations/ship_decks_small.gd"), preload("res://src/stations/ship_decks_medium.gd"),
	preload("res://src/stations/ship_decks_quiet.gd"), preload("res://src/stations/ship_decks_work.gd"), preload("res://src/stations/ship_decks_long.gd"),
	preload("res://src/stations/ship_decks_guard.gd"),
	preload("res://src/stations/ship_decks_night.gd"), preload("res://src/stations/ship_decks_dash.gd"),
	preload("res://src/stations/ship_decks_slim.gd"), preload("res://src/stations/ship_decks_large.gd"),
	preload("res://src/stations/ship_decks_bombers.gd"), preload("res://src/stations/ship_decks_liners.gd"),
	preload("res://src/stations/ship_decks_heavy.gd"), preload("res://src/stations/ship_decks_capital.gd"),
	preload("res://src/stations/ship_decks_thessil.gd"), preload("res://src/stations/ship_decks_oruun.gd"),
	preload("res://src/stations/ship_decks_cut.gd"), preload("res://src/stations/ship_decks_classics.gd"),
	preload("res://src/stations/ship_decks_wings.gd")]
const WARM := Color(1.0, 0.76, 0.48)
const FIRE := Color(1.0, 0.5, 0.18)
const LAMP := Color(1.0, 0.86, 0.68)
const GROW := Color(1.0, 0.72, 0.9)
const SKY := Color(0.6, 0.85, 1.0)
const RED := Color(1.0, 0.2, 0.12)

## How far a bunk of the ship's own reaches from its middle (tiles).
const BERTHS := {
	"vx_sk_trawler_berth": Vector2(0.55, 1.2), "vx_sk_halberd_berth": Vector2(1.02, 0.45),
}

const PLANS := {
	# a home for a year away: a sofa round a fire, three cabins, a garden
	"nomad": {
		"size": [11, 21],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 5], ["crew", 4], ["garden", 3], ["cargo", 4]],
		"doors": {5: 5, 10: 3, 14: 7, 17: 5},
		"parts": [[2.72, 10.2, 12.75], [4.68, 10.2, 12.75], [7.9, 10.2, 12.75]],
		"fit": [
			["galley", 1.1, 5.4], ["fridge", 2.65, 5.4], ["med_station", 3.7, 5.4],
			["bunk", 0.75, 11.45], ["locker", 2.05, 10.4],
			["bench", 9.75, 14.4],
			["stand", 3.05, 17.45], ["stand", 4.2, 17.45], ["wall", 7.2, 17.4], ["locker", 6.35, 14.4]],
		"set": [
			["bar", 1.55, 7.5, [0.4, 7.0, 2.75, 8.0]],
			["ring", 6.75, 7.95, [5.6, 6.35, 7.9, 6.95], [7.75, 6.7, 8.45, 9.2], [5.6, 8.95, 7.9, 9.55], [6.25, 7.4, 7.25, 8.5]],
			["window", 10.45, 8.0, [10.0, 6.4, 11.0, 9.6]],
			["chart", 8.6, 5.42, [7.55, 5.0, 9.65, 5.75]],
			["bed", 6.9, 11.35, [6.05, 10.3, 7.75, 12.4]],
			["basin", 8.65, 10.4, [8.15, 10.0, 9.2, 10.75]],
			["shower", 10.15, 10.95, [9.55, 10.3, 10.8, 11.6]],
			["crops", 1.5, 14.42, [0.2, 14.0, 2.8, 14.85]],
			["crops_v2", 4.4, 14.42, [3.1, 14.0, 5.7, 14.85]],
			["tree", 2.2, 16.0, [0.7, 15.3, 3.7, 16.95]],
			["drone", 1.95, 19.5, [0.6, 18.75, 3.3, 20.3]],
			["kit", 1.3, 17.4, [0.2, 17.0, 2.4, 17.75]],
			["maker", 9.7, 16.05, [8.75, 15.7, 10.65, 16.45]]],
		"bays": [[7, 19, 4, 2]],
		"spots": [
			["seat", 6.05, 6.65, 90, 8.0], ["seat", 7.35, 6.7, 100, 8.0], ["seat", 8.1, 7.95, 180, 8.0], ["seat", 6.7, 9.2, -90],
			["brew", 1.4, 6.3, -90], ["bunk", 0.75, 11.4, 90], ["bunk", 6.9, 11.3, 90],
			["helm", 7.2, 3.9, -90], ["gun", 3.8, 3.9, -90], ["engine", 9.75, 15.3, -90], ["med", 3.7, 6.2, -90], ["hold", 5.5, 19.0, 90]],
		"lights": [
			[5.5, 3.2, 3.4, LAMP, 0.69], [2.2, 3.6, 2.0, SKY, 0.44], [8.8, 3.6, 2.0, SKY, 0.44],
			[6.75, 7.95, 3.1, FIRE, 1.00], [1.4, 6.0, 2.2, WARM, 1.00], [1.6, 7.7, 1.6, WARM, 0.62], [9.9, 8.0, 2.2, SKY, 0.75], [8.3, 5.8, 1.8, WARM, 1.00],
			[4.0, 6.8, 2.0, LAMP, 0.50],
			[1.2, 11.2, 1.8, WARM, 1.00], [6.7, 11.0, 2.1, WARM, 1.00], [9.4, 11.0, 2.1, SKY, 1.00], [3.7, 11.6, 1.8, LAMP, 0.62], [6.0, 13.4, 2.7, LAMP, 0.62], [9.4, 13.4, 1.8, WARM, 0.50],
			[1.5, 14.9, 2.2, GROW, 1.00], [4.4, 14.9, 2.2, GROW, 1.00], [2.4, 16.0, 2.5, LAMP, 0.75], [6.6, 15.6, 2.5, LAMP, 0.75], [9.7, 14.9, 2.2, WARM, 1.00], [9.7, 16.0, 2.0, LAMP, 1.00],
			[2.0, 18.9, 2.9, LAMP, 0.88], [5.5, 18.6, 2.7, LAMP, 0.69], [9.3, 18.9, 2.9, WARM, 0.88], [5.5, 20.4, 2.2, WARM, 0.62]],
	},
	# a working boat: a stove, a berth in the side, and the rest is hold, with
	# a winch in the way
	"trawler": {
		"size": [7, 26],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 4], ["crew", 3], ["cargo", 14]],
		"doors": {5: 3, 9: 4, 12: 2},
		"parts": [],
		"fit": [
			["galley", 1.2, 5.42, "range"], ["fridge", 4.75, 5.4], ["med_station", 5.85, 5.4],
			["bunk", 0.72, 10.75, "berth"], ["stand", 5.6, 9.45], ["locker", 6.5, 9.4],
			["bench", 0.95, 12.4], ["wall", 4.1, 12.4], ["stand", 5.65, 12.45], ["locker", 6.5, 12.4]],
		"set": [
			["booth", 1.45, 7.72, [0.1, 6.75, 0.75, 8.75], [0.1, 8.05, 2.7, 8.75], [0.85, 6.95, 2.4, 8.05]],
			["barrels", 6.5, 7.3, [6.1, 6.3, 7.0, 8.3]],
			["coats", 2.45, 9.3, [1.15, 9.0, 3.75, 9.6]],
			["winch", 3.75, 15.2, [2.5, 13.95, 5.0, 16.5]],
			["sorter", 0.7, 15.35, [0.1, 13.85, 1.3, 16.9]],
			["nets", 6.6, 15.1, [6.3, 13.5, 7.0, 16.7]]],
		"bays": [[0, 18, 2, 7], [5, 17, 2, 8]],
		"spots": [
			["seat", 0.45, 7.05, 0], ["seat", 0.45, 7.75, 0], ["seat", 1.3, 6.75, 90], ["seat", 2.05, 6.75, 90],
			["brew", 2.1, 6.1, -90], ["bunk", 0.72, 10.65, 90], ["bunk", 0.72, 11.2, 90],
			["helm", 5.1, 3.9, -90], ["gun", 1.9, 3.9, -90], ["engine", 1.9, 15.3, 0], ["med", 5.85, 6.2, -90], ["hold", 3.4, 18.4, 90]],
		"lights": [
			[3.5, 3.3, 2.9, WARM, 0.94],
			[1.0, 6.1, 2.1, FIRE, 1.00], [1.7, 7.5, 1.9, WARM, 1.00], [5.3, 6.0, 1.8, WARM, 0.69], [5.4, 8.0, 1.8, WARM, 0.62],
			[1.0, 10.2, 1.7, WARM, 1.00], [5.6, 10.6, 1.8, WARM, 0.80], [3.4, 10.9, 2.0, LAMP, 0.56],
			[3.8, 14.4, 2.9, LAMP, 1.00], [1.0, 15.4, 2.2, WARM, 1.00], [1.2, 13.1, 1.8, SKY, 0.69], [4.3, 13.0, 1.8, SKY, 0.62], [5.9, 16.0, 2.0, LAMP, 0.70],
			[1.2, 18.6, 2.6, WARM, 0.90], [5.8, 18.6, 2.6, WARM, 0.90], [3.5, 21.2, 2.9, LAMP, 0.85], [1.4, 23.6, 2.6, WARM, 0.85], [5.6, 23.6, 2.6, WARM, 0.85]],
	},
	# built round her guns: the crew sleep behind the magazine
	"halberd": {
		"size": [11, 22],
		"rooms": [["nose", 2], ["bridge", 3], ["hab", 5], ["magazine", 5], ["crew", 3], ["cargo", 4]],
		"doors": {5: 5, 10: 5, 15: 8, 18: 5},
		"parts": [],
		"fit": [
			["stand", 0.7, 5.5], ["stand", 1.8, 5.5], ["wall", 3.45, 5.4], ["bench", 8.5, 10.4], ["locker", 9.35, 5.4], ["locker", 10.35, 5.4],
			["bunk", 1.15, 15.6, "berth"], ["bunk", 3.3, 15.6, "berth"], ["galley", 5.75, 15.4], ["med_station", 7.15, 15.4], ["fridge", 10.3, 15.4]],
		"set": [
			["gunner", 2.0, 3.55, [1.35, 3.0, 2.7, 4.15]],
			["gunner_e", 9.0, 3.55, [8.3, 3.0, 9.65, 4.15]],
			["weights", 1.95, 8.35, [0.55, 7.75, 3.4, 8.95]],
			["brief", 8.6, 8.05, [7.15, 7.2, 10.1, 8.95]],
			["mess", 2.4, 17.05, [1.5, 16.75, 3.3, 17.45]],
			["gunsmith", 8.9, 11.95, [8.05, 11.55, 9.75, 12.35]],
			["shield", 3.0, 10.95, [2.2, 10.6, 3.8, 11.1]],
			["carousel", 5.5, 12.55, [4.3, 10.95, 6.7, 14.15], [3.8, 11.6, 7.2, 13.6]],
			["shells", 0.65, 12.45, [0.05, 10.4, 1.15, 14.5]],
			["shells_e", 10.35, 12.45, [9.85, 10.4, 10.95, 14.5]]],
		"seats": [[0.7, 18.45], [1.7, 18.45], [2.7, 18.45], [3.7, 18.45]],
		"bays": [[8, 18, 3, 3], [0, 20, 3, 1]],
		"spots": [
			["seat", 1.05, 17.05, 0], ["seat", 3.75, 17.05, 180], ["seat", 1.95, 16.45, 90], ["seat", 2.85, 16.45, 90],
			["brew", 5.4, 16.2, -90], ["bunk", 1.15, 15.6, 0], ["bunk", 3.3, 15.6, 0],
			["helm", 7.1, 3.9, -90], ["gun", 2.0, 3.55, -90], ["gun", 9.0, 3.55, -90], ["engine", 7.6, 14.3, 180], ["med", 7.15, 16.2, -90], ["hold", 5.5, 19.2, 90]],
		"lights": [
			[5.5, 3.2, 2.7, LAMP, 0.62], [2.0, 3.6, 1.7, RED, 1.00], [9.0, 3.6, 1.7, RED, 1.00],
			[1.4, 6.2, 2.0, SKY, 0.88], [3.6, 6.1, 1.7, LAMP, 0.75], [7.9, 6.0, 2.1, WARM, 1.00], [8.6, 8.0, 2.5, RED, 0.75], [2.0, 8.4, 2.1, LAMP, 0.88], [5.5, 7.6, 2.0, LAMP, 0.56],
			[5.5, 12.5, 3.4, RED, 0.88], [1.3, 12.4, 2.4, WARM, 1.00], [9.7, 12.4, 2.4, WARM, 1.00], [5.5, 11.0, 2.2, LAMP, 0.56], [8.7, 11.4, 2.2, WARM, 1.00], [3.2, 14.2, 1.8, LAMP, 0.50], [7.8, 14.2, 1.8, LAMP, 0.50],
			[1.2, 16.0, 1.7, RED, 0.75], [3.3, 16.0, 1.7, RED, 0.75], [5.8, 16.2, 1.9, WARM, 1.00], [9.4, 16.6, 2.1, WARM, 0.88],
			[2.2, 19.4, 2.7, LAMP, 0.81], [5.5, 20.0, 2.8, LAMP, 0.75], [9.0, 19.4, 2.7, LAMP, 0.81]],
	},
}

## Every drawn deck, by hull.
static func all() -> Dictionary:
	var out := PLANS.duplicate()
	for more in MORE:
		out.merge(more.PLANS)
	return out

## How far a bunk of the ship's own reaches (Vector2.ZERO: like any other).
static func berth(model: String) -> Vector2:
	for more in MORE:
		if more.BERTHS.has(model):
			return more.BERTHS[model]
	return BERTHS.get(model, Vector2.ZERO)

## The hand-drawn plan of a hull at this deck size ({} = none).
static func plan(key: String, cols: int, rows: int) -> Dictionary:
	var p: Dictionary = PLANS.get(key, {})
	for more in MORE:
		if more.PLANS.has(key):
			p = more.PLANS[key]
	return p if not p.is_empty() and int(p.size[0]) == cols and int(p.size[1]) == rows else {}

## The size a deck brings itself (`own`), or Vector2i.ZERO.
static func own_size(key: String) -> Vector2i:
	for more in MORE:
		if more.PLANS.has(key) and more.PLANS[key].has("own"):
			return Vector2i(int(more.PLANS[key].size[0]), int(more.PLANS[key].size[1]))
	return Vector2i.ZERO
