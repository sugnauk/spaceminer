extends RefCounted
## Decor (v0.25): plants, furniture, displays and wall pieces you buy at the
## Decor & Plants shop (GREEN THUMB, Industrial Row) and place to decorate
## your ship interiors and your base rooms.
##
##  * You own decor as an inventory of counts by key (CATALOGUE).
##  * Placed decor is a list of entries {id, key, space, x, y, rot}:
##    space is "ship:<hull key>" or "base:<room id>", x/y the tile of the
##    footprint's top-left corner on that space's tile grid, rot 0..3
##    (quarter turns; odd turns swap a footprint's width and depth).
##  * Each piece sits on a layer: "floor" (rugs: walkable, under the rest),
##    "main" (solid furniture and plants) or "wall" (posters, neon signs and
##    screens hung on a tile's north edge). A tile holds one piece per layer.
##  * Placing takes a piece from the inventory; removing puts it back.
##
## The hangar's Decorate mode (decor_mode.gd) places and moves decor in your
## ship, and base_decor.gd does it in your home base ("base:<site>:<room id>",
## tiles counted from the room's own corner). Other rooms read placed_in(space) and draw it with draw_space().
##
## State: S.decor (store): {inv: {key: count}, placed: [entries], next: id}.

const Keepsakes := preload("res://src/stations/keepsakes.gd")

var g
var store_key := "decor"

const T := 24.0                  # tile size (world units)
const V := 1.5                   # world units per voxel
const WALL_Z := 15.0             # wall pieces hang this high (10 voxels)

## key: name, model, price (CR), cat (shop section), layer, size [w, d]
## in tiles, sway (plants move gently), glow (a light colour, optional).
const PIECES := {
	# --- plants
	"fern": {"name": "Potted fern", "model": "vx_decor_fern", "price": 450, "cat": "plant", "layer": "main", "size": [1, 1], "sway": true,
		"desc": "A Boston fern spilling out of a white ceramic pot."},
	"palm": {"name": "Areca palm", "model": "vx_decor_palm", "price": 1800, "cat": "plant", "layer": "main", "size": [1, 1], "sway": true,
		"desc": "Three ringed stems and a crown of fronds in a tall dark planter."},
	"succulents": {"name": "Succulent trough", "model": "vx_decor_succulents", "price": 300, "cat": "plant", "layer": "main", "size": [1, 1], "sway": false,
		"desc": "Rosettes in teal, green and violet, and one tiny flowering cactus."},
	"bonsai": {"name": "Bonsai juniper", "model": "vx_decor_bonsai", "price": 4200, "cat": "plant", "layer": "main", "size": [1, 1], "sway": false,
		"desc": "Forty years of patience on a little timber stand."},
	"vines": {"name": "Hanging vines", "model": "vx_decor_vines", "price": 950, "cat": "plant", "layer": "main", "size": [1, 1], "sway": true,
		"desc": "A woven basket of trailing vines on an arched stand."},
	"shrub": {"name": "Flowering shrub", "model": "vx_decor_shrub", "price": 1200, "cat": "plant", "layer": "main", "size": [1, 1], "sway": true,
		"desc": "A round bush in bloom, in a slatted timber planter."},
	"bamboo": {"name": "Bamboo grove", "model": "vx_decor_bamboo", "price": 2400, "cat": "plant", "layer": "main", "size": [1, 1], "sway": true,
		"desc": "Tall culms over river stones in a black trough."},
	"bloom": {"name": "Glowing alien bloom", "model": "vx_decor_bloom", "price": 6500, "cat": "plant", "layer": "main", "size": [1, 1], "sway": true,
		"glow": Color(0.7, 0.45, 1.0), "desc": "Curling stems ending in softly glowing bulbs. Nobody knows which world it came from."},
	"cactus": {"name": "Saguaro cactus", "model": "vx_decor_cactus", "price": 600, "cat": "plant", "layer": "main", "size": [1, 1], "sway": false,
		"desc": "A ribbed desert cactus with a red flower, in terracotta."},
	"tree_small": {"name": "Planter tree", "model": "vx_decor_tree_small", "price": 3500, "cat": "plant", "layer": "main", "size": [1, 1], "sway": true,
		"desc": "A small round-crowned tree in a lit cube planter."},
	"hydro": {"name": "Hydroponic rack", "model": "vx_decor_hydro", "price": 5200, "cat": "plant", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(0.75, 0.45, 1.0), "desc": "Three tiers of fresh greens under violet grow lights."},
	"tree_big": {"name": "Statement tree", "model": "vx_decor_tree_big", "price": 15000, "cat": "plant", "layer": "main", "size": [2, 2], "sway": true,
		"glow": Color(1.0, 0.8, 0.5), "desc": "A gnarled, blossoming tree in a stone planter with a seating ledge. The hall tree's big sibling."},
	"flowers": {"name": "Flower box", "model": "vx_decor_flowers", "price": 400, "cat": "plant", "layer": "main", "size": [1, 1], "sway": true,
		"desc": "Tulips and daisies in a long white box."},
	# --- furniture
	"chair_cafe": {"name": "Cafe chair", "model": "vx_decor_chair_cafe", "price": 250, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"desc": "Bent steel and an orange shell seat."},
	"chair_lounge": {"name": "Lounge armchair", "model": "vx_decor_chair_lounge", "price": 1600, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"desc": "Deep navy cushions and brass feet."},
	"stool": {"name": "Bar stool", "model": "vx_decor_stool", "price": 200, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"desc": "Chrome pole, red top."},
	"bench": {"name": "Park bench", "model": "vx_decor_bench", "price": 900, "cat": "furniture", "layer": "main", "size": [2, 1], "sway": false,
		"desc": "Timber slats on cast iron ends."},
	"table_round": {"name": "Cafe table", "model": "vx_decor_table_round", "price": 500, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(1.0, 0.75, 0.4), "desc": "A round white table with a tea light."},
	"table_long": {"name": "Dining table", "model": "vx_decor_table_long", "price": 2800, "cat": "furniture", "layer": "main", "size": [2, 1], "sway": false,
		"glow": Color(1.0, 0.75, 0.4), "desc": "Long timber table set for eight, with candles and flowers."},
	"table_coffee": {"name": "Coffee table", "model": "vx_decor_table_coffee", "price": 700, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"desc": "Smoked glass on timber, with books and a mug."},
	"table_bar": {"name": "Bar counter", "model": "vx_decor_table_bar", "price": 3200, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(1.0, 0.7, 0.35), "desc": "A timber bar with a brass rail and a shelf of bottles."},
	"sofa": {"name": "Three-seat sofa", "model": "vx_decor_sofa", "price": 3800, "cat": "furniture", "layer": "main", "size": [2, 1], "sway": false,
		"desc": "Cream with teal and yellow cushions."},
	"bed": {"name": "Double bed", "model": "vx_decor_bed", "price": 4500, "cat": "furniture", "layer": "main", "size": [1, 2], "sway": false,
		"desc": "A timber bed with crisp sheets and a navy blanket."},
	"cards": {"name": "Games table", "model": "vx_decor_cards", "price": 2600, "cat": "furniture", "layer": "main", "size": [2, 1], "sway": false,
		"glow": Color(0.45, 0.95, 0.9), "desc": "Two seats and a match laid out between them. Walk up to it and play Broadside, two fleets and one pack of cards, against anybody who will sit down."},
	"cards_s": {"name": "Small games table", "model": "vx_decor_cards_s", "price": 1400, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(0.45, 0.95, 0.9), "desc": "The same table without the seats. It fits the smallest ship, and plays the same game."},
	"reel_home": {"name": "Reel machine", "model": "vx_cas_reel_home", "price": 9500, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(1.0, 0.4, 0.35), "desc": "A small Ore Reels machine in velvet and brass, retired from the Perihelion. It runs on tokens: nothing to win but the noise."},
	"arcade_home": {"name": "Swarm Watch machine", "model": "vx_ar_swarm", "price": 6800, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(0.62, 0.45, 1.0), "desc": "The old arcade machine, with a list of best scores that is all yours."},
	"pool_home": {"name": "Pool table", "model": "vx_ar_pool", "price": 7400, "cat": "furniture", "layer": "main", "size": [3, 2], "sway": false,
		"desc": "Slate, green cloth and six pockets. Somebody aboard will always take you on."},
	"lamp_casino": {"name": "Casino lamp", "model": "vx_cas_lamp", "price": 2900, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(1.0, 0.7, 0.34), "desc": "Tall, brass and amber, like the ones along the Perihelion's foyer."},
	"shelf": {"name": "Bookshelf", "model": "vx_decor_shelf", "price": 1400, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"desc": "Books, a globe and a little plant."},
	"rug": {"name": "Woven rug", "model": "vx_decor_rug", "price": 1100, "cat": "furniture", "layer": "floor", "size": [2, 2], "sway": false,
		"desc": "Rust, cream and navy. You can walk on it and put furniture over it."},
	"lamp_floor": {"name": "Arc floor lamp", "model": "vx_decor_lamp_floor", "price": 850, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(1.0, 0.78, 0.45), "desc": "Brass arc and a dome shade with a warm glow."},
	"lamp_table": {"name": "Lava lamp", "model": "vx_decor_lamp_table", "price": 650, "cat": "furniture", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(0.75, 0.4, 1.0), "desc": "Violet blobs drifting in a glass cone, on a side table."},
	# --- displays
	"trophy": {"name": "Trophy pedestal", "model": "vx_decor_trophy", "price": 7500, "cat": "display", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(1.0, 0.85, 0.5), "desc": "A gold cup on a lit plinth. For whatever you like."},
	"ship_model": {"name": "Ship model", "model": "vx_decor_ship_model", "price": 5500, "cat": "display", "layer": "main", "size": [1, 1], "sway": false,
		"glow": Color(0.4, 0.9, 1.0), "desc": "A stealth flying wing in miniature, on a chrome stand."},
	# --- wall
	"poster_belt": {"name": "For Hire poster", "model": "vx_decor_poster_belt", "price": 350, "cat": "wall", "layer": "wall", "size": [1, 1], "sway": false,
		"desc": "A miner over the belt at sunrise."},
	"poster_helix": {"name": "Helix Dynamics poster", "model": "vx_decor_poster_helix", "price": 350, "cat": "wall", "layer": "wall", "size": [1, 1], "sway": false,
		"desc": "Gloss white and cyan: Helix wants pilots."},
	"poster_atlas": {"name": "Atlas Haulage poster", "model": "vx_decor_poster_atlas", "price": 350, "cat": "wall", "layer": "wall", "size": [1, 1], "sway": false,
		"desc": "Freight green and cream. Atlas always delivers."},
	"neon_noodle": {"name": "Noodle neon", "model": "vx_decor_neon_noodle", "price": 1500, "cat": "wall", "layer": "wall", "size": [1, 1], "sway": false,
		"glow": Color(1.0, 0.3, 0.4), "desc": "A steaming bowl in hot pink and cyan tubes."},
	"neon_planet": {"name": "Planet neon", "model": "vx_decor_neon_planet", "price": 1500, "cat": "wall", "layer": "wall", "size": [1, 1], "sway": false,
		"glow": Color(0.8, 0.5, 1.0), "desc": "A ringed planet and its moon in violet and amber."},
	"screen": {"name": "Wall screen", "model": "vx_decor_screen", "price": 2200, "cat": "wall", "layer": "wall", "size": [1, 1], "sway": false,
		"glow": Color(0.4, 0.85, 1.0), "desc": "A star map with your route, always on."},
}
## Everything you can own: the shop's pieces, then the specials each station
## sells and nobody else does (keepsakes.gd, cat "keepsake"; no shop section).
static var CATALOGUE := _all()
const CATS := [["plant", "Plants"], ["furniture", "Furniture"], ["display", "Displays"], ["wall", "Wall decor"]]

func _init(game):
	g = game

static func _all() -> Dictionary:
	var out := PIECES.duplicate()
	out.merge(Keepsakes.rows())
	out.merge(preload("res://src/stations/festivals.gd").rows())      # from a festival's stalls, and its thanks
	out.merge(preload("res://src/broadside/cup.gd").rows())      # trophies
	out.merge(preload("res://src/stations/pictures.gd").rows())      # the frames your photos hang in
	out.merge(preload("res://src/galaxy/odd_rocks.gd").rows())      # what you broke out of a rock yourself
	return out

# ------------------------------------------------------------------ store

func store_default() -> Dictionary:
	return {"inv": {}, "placed": [], "next": 1}

func st() -> Dictionary:
	return g.stores.section(self)

static func info(key: String) -> Dictionary:
	return CATALOGUE.get(key, {})

static func ship_space(hull_key: String) -> String:
	return "ship:" + hull_key

static func base_space(room_id: String) -> String:
	return "base:" + room_id

## Keys in shop order (by section, then the catalogue's order).
static func keys_in(cat: String) -> Array:
	var out: Array = []
	for k in CATALOGUE:
		if str(CATALOGUE[k].cat) == cat:
			out.append(k)
	return out

## How many of a piece you have unplaced.
func owned(key: String) -> int:
	return int(st().inv.get(key, 0))

## How many you have in all (unplaced + placed anywhere).
func total(key: String) -> int:
	var n := owned(key)
	for e in st().placed:
		if str(e.key) == key:
			n += 1
	return n

## Everything you have unplaced: [[key, count], ...] in catalogue order.
func inventory() -> Array:
	var out: Array = []
	for k in CATALOGUE:
		if owned(k) > 0:
			out.append([k, owned(k)])
	return out

func grant(key: String, n := 1):
	if not CATALOGUE.has(key):
		return
	var inv: Dictionary = st().inv
	inv[key] = int(inv.get(key, 0)) + n

# ---------------------------------------------------------------- buying

func price(key: String) -> float:
	return g.festivals.piece_price(key) if info(key).has("fest") else float(info(key).get("price", 0))

func buy_lock(key: String) -> String:
	if not CATALOGUE.has(key):
		return "Unknown item"
	if str(CATALOGUE[key].cat) == "photo":
		return "Hung with one of your own photos, never sold"
	if str(CATALOGUE[key].cat) == "find":
		return "Found inside big rocks, never sold"
	if str(CATALOGUE[key].cat) == "cup":
		return "Won at a Broadside cup, never sold"
	if CATALOGUE[key].has("fest"):
		return "A gift, never sold" if CATALOGUE[key].get("prize", false) else g.festivals.stall_lock(str(CATALOGUE[key].fest))
	var sys := str(CATALOGUE[key].get("system", ""))
	if sys != "" and sys != str(g.db.systems[g.db.system_of(int(g.S.current))].key):
		return "Sold only at " + sold_at(key)
	return ""

## The one station that sells a special, or "" for a piece sold anywhere.
func sold_at(key: String) -> String:
	var sys := str(info(key).get("system", ""))
	for i in range(g.db.systems.size() if sys != "" else 0):
		if str(g.db.systems[i].key) == sys:
			return g.universe.station_name(i)
	return ""

## How many different station specials you own.
func specials() -> int:
	return keys_in("keepsake").filter(func(k): return total(k) > 0).size()

func buy(key: String) -> bool:
	if buy_lock(key) != "":
		return false
	var p := price(key)
	if float(g.S.credits) < p:
		return false
	g.S.credits = float(g.S.credits) - p
	grant(key)
	return true

# ------------------------------------------------------------- placement

static func layer_of(key: String) -> String:
	return str(info(key).get("layer", "main"))

## Footprint in tiles after rot quarter turns.
static func footprint(key: String, rot: int) -> Vector2i:
	var s: Array = info(key).get("size", [1, 1])
	var f := Vector2i(int(s[0]), int(s[1]))
	return Vector2i(f.y, f.x) if rot % 2 == 1 else f

static func tiles(key: String, x: int, y: int, rot: int) -> Array:
	var f := footprint(key, rot)
	var out: Array = []
	for yy in range(y, y + f.y):
		for xx in range(x, x + f.x):
			out.append(Vector2i(xx, yy))
	return out

static func angle(rot: int) -> float:
	return float(posmod(rot, 4)) * PI * 0.5

## Wall pieces always face the room: they don't turn.
static func turns(key: String) -> bool:
	return layer_of(key) != "wall"

## The entry with this id ({} if none).
func entry(id: int) -> Dictionary:
	for e in st().placed:
		if int(e.id) == id:
			return e
	return {}

## The piece on a tile of a space (on one layer, or the top-most of any:
## wall, then main, then floor). {} when the tile is free.
func at(space: String, x: int, y: int, layer := "") -> Dictionary:
	var best := {}
	var rank := {"floor": 0, "main": 1, "wall": 2}
	for e in st().placed:
		if str(e.space) != space:
			continue
		var ly := layer_of(str(e.key))
		if layer != "" and ly != layer:
			continue
		if tiles(str(e.key), int(e.x), int(e.y), int(e.rot)).has(Vector2i(x, y)):
			if best.is_empty() or int(rank[ly]) > int(rank[layer_of(str(best.key))]):
				best = e
	return best

## Whether a piece fits: its tiles are free on its layer (ignoring entry
## `skip`) and, when given, ok_tile(Vector2i, layer) accepts every tile.
func fits(space: String, key: String, x: int, y: int, rot: int, skip := -1, ok_tile: Callable = Callable()) -> bool:
	if not CATALOGUE.has(key):
		return false
	var ly := layer_of(key)
	for tl in tiles(key, x, y, rot):
		var o := at(space, tl.x, tl.y, ly)
		if not o.is_empty() and int(o.id) != skip:
			return false
		if ok_tile.is_valid() and not bool(ok_tile.call(tl, ly)):
			return false
	return true

## Place a piece from your inventory. Returns its id, or -1.
func place(key: String, space: String, x: int, y: int, rot := 0, ok_tile: Callable = Callable()) -> int:
	if owned(key) <= 0:
		return -1
	if not turns(key):
		rot = 0
	rot = posmod(rot, 4)
	if not fits(space, key, x, y, rot, -1, ok_tile):
		return -1
	var s := st()
	s.inv[key] = owned(key) - 1
	if int(s.inv[key]) <= 0:
		s.inv.erase(key)
	var e := {"id": int(s.next), "key": key, "space": space, "x": x, "y": y, "rot": rot}
	s.next = int(s.next) + 1
	s.placed.append(e)
	return int(e.id)

## Hang one of your photos (pictures.gd) in the frame `key`. Its id, or -1.
func hang(shot: int, key: String, space: String, x: int, y: int, ok_tile: Callable = Callable()) -> int:
	if g.pictures.shot(shot).is_empty() or shot in g.pictures.hanging() or not fits(space, key, x, y, 0, -1, ok_tile):
		return -1
	var s := st()
	var e := {"id": int(s.next), "key": key, "space": space, "x": x, "y": y, "rot": 0, "shot": shot}
	s.next = int(s.next) + 1
	s.placed.append(e)
	return int(e.id)

## Move (and turn) a placed piece within its space, or into another one.
func move(id: int, x: int, y: int, rot: int, ok_tile: Callable = Callable(), space := "") -> bool:
	var e := entry(id)
	if e.is_empty():
		return false
	var k := str(e.key)
	if not turns(k):
		rot = 0
	rot = posmod(rot, 4)
	var to := space if space != "" else str(e.space)
	if not fits(to, k, x, y, rot, id, ok_tile):
		return false
	e.space = to
	e.x = x
	e.y = y
	e.rot = rot
	return true

## Turn a placed piece a quarter turn clockwise where it stands.
func rotate(id: int, ok_tile: Callable = Callable()) -> bool:
	var e := entry(id)
	if e.is_empty() or not turns(str(e.key)):
		return false
	return move(id, int(e.x), int(e.y), int(e.rot) + 1, ok_tile)

## Take a placed piece back into your inventory.
func remove(id: int) -> bool:
	var s := st()
	for i in range(s.placed.size()):
		if int(s.placed[i].id) == id:
			if not s.placed[i].has("shot"):          # a photo goes back to your album (pictures.gd)
				grant(str(s.placed[i].key))
			s.placed.remove_at(i)
			return true
	return false

## Everything placed in a space (copies, safe to keep).
func placed_in(space: String) -> Array:
	var out: Array = []
	for e in st().placed:
		if str(e.space) == space:
			out.append((e as Dictionary).duplicate())
	return out

# ------------------------------------------------------------------ draw

## Where a piece is drawn, given tile_fn(col: float, row: float) -> world
## position of that grid point: the middle of its footprint, or the north
## edge of its tile for wall pieces.
static func centre(e: Dictionary, tile_fn: Callable) -> Vector2:
	var k := str(e.key)
	var f := footprint(k, int(e.rot))
	if layer_of(k) == "wall":
		return tile_fn.call(float(e.x) + f.x * 0.5, float(e.y) + 0.06)
	return tile_fn.call(float(e.x) + f.x * 0.5, float(e.y) + f.y * 0.5)

## Solid blocker of a placed piece (Rect2(), size zero, for rugs and walls).
static func solid(e: Dictionary, tile_fn: Callable) -> Rect2:
	var k := str(e.key)
	if layer_of(k) != "main":
		return Rect2()
	var f := footprint(k, int(e.rot))
	var half := Vector2(f.x, f.y) * T * 0.36
	return Rect2(centre(e, tile_fn) - half, half * 2.0)

## Draw one piece: model, position, gentle sway for plants, its glow.
## tint as voxel.gd put(); lift = the floor height of the space.
static func draw_entry(v, e: Dictionary, p: Vector2, lift: float, t: float, tint := Color(0, 0, 0, 1), order_bias := 0.0, light := true) -> bool:
	var k := str(e.key)
	var inf := info(k)
	if inf.is_empty():
		return false
	var ang := angle(int(e.rot))
	var sc := 1.0
	if bool(inf.get("sway", false)):
		var ph := p.x * 0.031 + p.y * 0.017
		ang += sin(t * 1.3 + ph) * 0.035
		sc += sin(t * 0.9 + ph * 1.7) * 0.012
	var ly := layer_of(k)
	var z := lift + (WALL_Z if ly == "wall" else 0.0)
	var order := p.y + order_bias
	if ly == "floor":
		order = p.y - 2000.0
	elif ly == "wall":
		order = p.y - T * 0.4
	elif str(k) == "bed":
		order = p.y + T * 0.8
	v.put(str(inf.model), p, ang, sc, tint, z, order)
	Keepsakes.put_part(v, str(inf.model), p, ang, sc, tint, z, order, t)
	if inf.has("glow") and light:
		v.add_light(p + Vector2(0, 4), z + 18.0, 60.0 if ly != "main" or footprint(k, 0).x < 2 else 110.0, inf.glow, 0.7)
		return true
	return false

## Draw every piece placed in a space. visible(p, r, h) culls (optional);
## at most max_lights glowing pieces add a light (the room's lamps need the
## rest of the shader's lights).
func draw_space(v, space: String, tile_fn: Callable, lift: float, t: float, visible: Callable = Callable(), tint := Color(0, 0, 0, 1), max_lights := 4):
	var lit := 0
	for e in st().placed:
		if str(e.space) != space:
			continue
		var p := centre(e, tile_fn)
		if visible.is_valid() and not bool(visible.call(p, 80.0, lift)):
			continue
		if draw_entry(v, e, p, lift, t, tint, 0.0, lit < max_lights):
			lit += 1
