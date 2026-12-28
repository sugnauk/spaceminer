extends RefCounted
## What fills the bigger station shops (exchange.gd shop_size() over the usual
## 8 x 5 tiles) besides their goods: a rug, mat or tiled panel under them, and
## round them what the trade works with and sits on, with somebody at it. A gun
## shop has its smith at the bench and spare rifles in the rack, a clothes shop
## a sofa and mirrors, the grill a long table to eat at.
##
##   ShopDress.dress(room, z)      # after build_shop() and depth.shops.settle()
##
## SETS names the pieces per shop: [[choices, best first], across, down], both
## 0 to 1 over the free floor (down runs from the counter to the street). Each
## goes to the nearest spot with AISLE round it, or is left out: goods, queues,
## the way in and the walk between things always win. PIECES says what a piece
## is made of. Half the stations have theirs mirrored, and the plants differ.
## The Hive's shops grow their own (HIVE). Models: furnish.py, flagship.py,
## station_stores.py, ship_hall.py; the rugs shop_rugs.py (vx_dr_*).

const Items := preload("res://src/stations/shop_items.gd")
const Vary := preload("res://src/art/vx_vary.gd")

const AISLE := Vector2(16.0, 10.0)     # clear floor round every piece
const ENOUGH := 4                      # small things fill in up to so many pieces
const EDGE := 3.0                      # from the shop's sides
const REACH := 7                       # how many steps of STEP a piece may move
const STEP := 8.0
const TALL := 24.0                     # how much floor behind it a tall piece hides
const RUG := Vector2(104.0, 56.0)
const RUGS := {"weave": ["threads", "barber", "cafe", "bar", "decor", "fleet", "modules", "contracts", "hidden", "law", "yard"],
	"tile": ["pharmacy", "food2", "noodles", "grill"]}     # the rest: "mat"
const PLANTS := ["vx_decor_fern", "vx_decor_palm", "vx_decor_shrub", "vx_decor_bamboo", "vx_decor_bonsai", "vx_decor_flowers", "vx_decor_cactus", "vx_decor_succulents"]

## parts: [model, x, y from its middle, solid size, quarter turns]; sit and
## browse: [x, y, quarter turns they face]; who: [job, x, y, quarter turns,
## what they do]; lamp: warm light over it; tall: never right before goods.
const PIECES := {
	"smith": {"parts": [["vx_ss_engrave", 0, 6, Vector2(102, 24)]], "who": ["armourer", -8, -11, 1, "work"], "browse": [[34, 24, -1]], "lamp": true},
	"workbench": {"parts": [["vx_int_craft_bench", 0, 0, Vector2(48, 18)]], "who": ["engineer", 0, 15, -1, "work"], "lamp": true},
	"rifles": {"tall": true, "parts": [["vx_ss_stockrack", 0, 0, Vector2(70, 16)]], "browse": [[10, 18, -1]]},
	"gunstand": {"tall": true, "parts": [["vx_ch_guns", 0, 0, Vector2(38, 14)]], "browse": [[8, 16, -1]]},
	"cases": {"parts": [["vx_int_cover_cases", 0, 0, Vector2(32, 22)]]},
	"fitter": {"parts": [["vx_fs_fitbench", 0, 6, Vector2(92, 22)]], "who": ["armourer", 6, -11, 1, "work"], "lamp": true},
	"plates": {"tall": true, "parts": [["vx_fs_platerack", 0, 0, Vector2(74, 18)]], "browse": [[-12, 18, -1]]},
	"anvil": {"parts": [["vx_fs_anvil", 0, 0, Vector2(32, 16)], ["vx_fs_stool", 26, 5, Vector2(12, 10)]]},
	"mirrors": {"tall": true, "parts": [["vx_fs_mirror", 0, 0, Vector2(82, 14)]], "browse": [[0, 20, -1]], "lamp": true},
	"mirror": {"tall": true, "parts": [["vx_int_mirror", 0, 0, Vector2(22, 8)]], "browse": [[0, 16, -1]]},
	"capes": {"tall": true, "parts": [["vx_ss_capes", 0, 0, Vector2(88, 14)]], "browse": [[14, 17, -1]]},
	"lounge": {"parts": [["vx_decor_sofa", 0, -8, Vector2(48, 18)], ["vx_decor_table_coffee", 0, 15, Vector2(26, 13)], ["vx_decor_lamp_floor", 34, -8, Vector2(14, 10)]],
		"sit": [[-13, -2, 1], [2, -2, 1]]},
	"armchair": {"parts": [["vx_decor_chair_lounge", -13, 0, Vector2(23, 18)], ["vx_decor_lamp_table", 13, 0, Vector2(16, 14)]], "sit": [[-13, 5, 1]]},
	"waiting": {"parts": [["vx_decor_chair_cafe", -18, 0, Vector2(14, 12)], ["vx_decor_chair_cafe", 0, 0, Vector2(14, 12)], ["vx_decor_chair_cafe", 18, 0, Vector2(14, 12)]],
		"sit": [[-18, 1, 1], [0, 1, 1], [18, 1, 1]]},
	"round": {"parts": [["vx_decor_table_round", 0, 0, Vector2(18, 14)], ["vx_decor_chair_cafe", -17, 0, Vector2(12, 10), 1], ["vx_decor_chair_cafe", 17, 0, Vector2(12, 10), 3]],
		"sit": [[-17, 1, 0], [17, 1, 2]]},
	"long": {"parts": [["vx_decor_table_long", 0, 0, Vector2(48, 16)], ["vx_decor_chair_cafe", -32, 0, Vector2(12, 10), 1], ["vx_decor_chair_cafe", 32, 0, Vector2(12, 10), 3]],
		"sit": [[-32, 1, 0], [32, 1, 2]]},
	"high": {"parts": [["vx_decor_table_bar", 0, 0, Vector2(28, 16)], ["vx_decor_stool", -22, 2, Vector2(12, 10)], ["vx_decor_stool", 22, 2, Vector2(12, 10)]],
		"sit": [[-22, 3, 0], [22, 3, 2]]},
	"casks": {"tall": true, "parts": [["vx_fs_casks", 0, 0, Vector2(82, 24)]]},
	"larder": {"tall": true, "parts": [["vx_fs_larder", 0, 0, Vector2(74, 18)]], "browse": [[8, 18, -1]]},
	"produce": {"parts": [["vx_fs_produce", 0, 0, Vector2(68, 28)]], "browse": [[-10, 22, -1]]},
	"herbs": {"parts": [["vx_fs_herbs", 0, 0, Vector2(80, 20)]]},
	"sacks": {"parts": [["vx_int_clut_sacks", 0, 0, Vector2(26, 18)]]},
	"lantern": {"parts": [["vx_fs_lantern", 0, 0, Vector2(14, 10)]], "lamp": true},
	"shelf": {"tall": true, "parts": [["vx_decor_shelf", 0, 0, Vector2(28, 12)]], "browse": [[0, 16, -1]]},
	"shelves": {"tall": true, "parts": [["vx_decor_shelf", -15, 0, Vector2(28, 12)], ["vx_decor_shelf", 15, 0, Vector2(28, 12)]], "browse": [[6, 16, -1]]},
	"bed": {"parts": [["vx_int_med_bed", -16, 0, Vector2(24, 36)], ["vx_int_med_station", 14, -8, Vector2(26, 12)]], "who": ["medic", 6, 10, 2, "work"], "lamp": true},
	"hydro": {"tall": true, "parts": [["vx_decor_hydro", 0, 0, Vector2(28, 12)]]},
	"station": {"parts": [["vx_int_med_station", 0, 0, Vector2(26, 12)]]},
	"bottles": {"parts": [["vx_int_clut_canisters", 0, 0, Vector2(20, 14)]]},
	"engine": {"parts": [["vx_fs_engine", 0, 0, Vector2(62, 26)], ["vx_gh_chest", 46, 4, Vector2(28, 14)]], "who": ["engineer", 8, 21, -1, "work"], "lamp": true},
	"lathe": {"parts": [["vx_fs_lathe", 0, 0, Vector2(68, 18)]], "who": ["engineer", 8, 16, -1, "work"]},
	"chest": {"parts": [["vx_gh_chest", 0, 0, Vector2(28, 14)]]},
	"jack": {"parts": [["vx_gh_jack", 0, 0, Vector2(26, 16)]]},
	"worklight": {"parts": [["vx_gh_worklight", 0, 0, Vector2(24, 12)]], "lamp": true},
	"power": {"parts": [["vx_gh_power", 0, 0, Vector2(54, 20)]]},
	"drill": {"parts": [["vx_gh_drill", 0, 0, Vector2(98, 28)]], "who": ["dockhand", 14, 22, -1, "work"], "lamp": true},
	"ore": {"parts": [["vx_gh_ore", 0, 0, Vector2(60, 26)]]},
	"probe": {"parts": [["vx_gh_probe", 0, 0, Vector2(92, 24)]], "who": ["engineer", 0, 19, -1, "work"], "lamp": true},
	"servers": {"tall": true, "parts": [["vx_ch_servers", -13, 0, Vector2(20, 14)], ["vx_ch_servers", 13, 0, Vector2(20, 14)]]},
	"wing": {"parts": [["vx_gh_wing", 0, 0, Vector2(106, 26)]], "who": ["dockhand", 10, 21, -1, "work"], "lamp": true},
	"swatch": {"tall": true, "parts": [["vx_gh_swatch", 0, 0, Vector2(62, 12)]], "browse": [[8, 16, -1]]},
	"missiles": {"parts": [["vx_sh_missiles", 0, 0, Vector2(40, 18)]], "who": ["dockhand", 0, 16, -1, "work"]},
	"barrels": {"parts": [["vx_int_clut_barrels", 0, 0, Vector2(26, 18)]]},
	"loader": {"parts": [["vx_int_loader_bot", 0, 0, Vector2(26, 18)]]},
	"crates": {"parts": [["vx_int_clut_crates", 0, 0, Vector2(28, 20)]]},
	"welder": {"parts": [["vx_fs_welder", 0, 0, Vector2(30, 20)]]},
	"model": {"parts": [["vx_decor_ship_model", 0, 0, Vector2(26, 18)]], "browse": [[0, 18, -1]]},
	"trophy": {"parts": [["vx_decor_trophy", 0, 0, Vector2(20, 16)]]},
	"vines": {"parts": [["vx_decor_vines", 0, 0, Vector2(24, 12)]]},
	"lockers": {"tall": true, "parts": [["vx_int_locker", -12, 0, Vector2(22, 10)], ["vx_int_locker", 12, 0, Vector2(22, 10)]]},
	"plant": {"parts": [["", 0, 0, Vector2(22, 16)]]},
	"pantry": {"parts": [["vx_hh_pantry", 0, 0, Vector2(30, 18)]]},
	"growth": {"parts": [["vx_hh_growth", 0, 0, Vector2(26, 18)]]},
	"trough": {"parts": [["vx_hh_trough", 0, 0, Vector2(40, 18)]]},
	"shells": {"parts": [["vx_hh_md_shells", 0, 0, Vector2(36, 20)]]},
	"cocoons": {"parts": [["vx_hh_int_cover_cases", 0, 0, Vector2(32, 22)]]},
}

const SETS := {
	"guns": [[["smith", "workbench"], 0.14, 0.4], [["rifles", "gunstand"], 0.9, 0.5], [["gunstand"], 0.4, 1.0], [["cases"], 0.98, 1.0], [["cases"], 0.02, 1.0]],
	"armour": [[["fitter", "workbench"], 0.1, 0.95], [["plates", "lockers"], 0.95, 1.0], [["anvil"], 0.0, 0.3], [["mirror"], 1.0, 0.2], [["cases"], 0.5, 1.0]],
	"helmets": [[["mirror"], 0.1, 0.3], [["workbench"], 0.95, 0.4], [["armchair"], 0.05, 0.95], [["lockers"], 0.9, 1.0], [["plant"], 1.0, 0.0]],
	"threads": [[["lounge", "armchair"], 0.9, 0.95], [["mirror"], 1.0, 0.0], [["capes"], 0.1, 0.5], [["plant"], 1.0, 0.3], [["plant"], 0.0, 0.5]],
	"barber": [[["lounge", "armchair"], 0.75, 0.75], [["shelves", "shelf"], 0.1, 0.35], [["plant"], 0.5, 1.0], [["mirror"], 1.0, 0.1]],
	"pharmacy": [[["bed"], 0.05, 0.55], [["herbs", "hydro"], 0.95, 0.35], [["waiting"], 0.9, 1.0], [["station"], 0.5, 0.95], [["plant"], 0.0, 1.0], [["bottles"], 0.6, 0.1]],
	"cafe": [[["lounge", "armchair"], 0.85, 0.5], [["round"], 0.25, 0.35], [["round"], 0.5, 0.95], [["shelf"], 1.0, 0.1], [["plant"], 0.0, 0.2]],
	"noodles": [[["long", "round"], 0.75, 0.55], [["round"], 0.2, 0.35], [["lantern"], 0.0, 0.6], [["lantern"], 1.0, 0.95], [["plant"], 1.0, 0.2]],
	"grill": [[["long", "round"], 0.25, 0.3], [["long", "high"], 0.85, 0.6], [["produce", "sacks"], 0.9, 0.1], [["lantern"], 0.0, 1.0], [["sacks"], 1.0, 1.0]],
	"bar": [[["high"], 0.2, 0.35], [["high"], 0.75, 0.35], [["armchair"], 0.85, 0.9], [["casks", "barrels"], 0.1, 1.0], [["plant"], 1.0, 0.1]],
	"food2": [[["herbs", "hydro"], 0.05, 0.35], [["high"], 0.9, 0.5], [["hydro"], 1.0, 0.1], [["bottles"], 0.0, 1.0], [["high"], 0.5, 1.0], [["plant"], 1.0, 1.0]],
	"rations": [[["workbench"], 0.05, 0.35], [["lockers"], 0.95, 0.2], [["cases"], 0.95, 1.0], [["crates"], 0.0, 1.0], [["cases"], 0.5, 0.95]],
	"outfit": [[["engine", "lathe"], 0.05, 1.0], [["workbench"], 0.95, 0.9], [["worklight"], 0.5, 1.0], [["jack"], 0.0, 0.2], [["chest"], 1.0, 0.2]],
	"outfit2": [[["drill", "lathe"], 0.9, 1.0], [["ore", "crates"], 0.05, 0.9], [["chest"], 0.0, 0.2], [["worklight"], 1.0, 0.2]],
	"gear": [[["lathe", "workbench"], 0.05, 0.9], [["power", "chest"], 0.95, 0.95], [["loader"], 1.0, 0.2], [["chest"], 0.0, 0.2], [["crates"], 0.5, 1.0]],
	"systems": [[["probe", "workbench"], 0.1, 1.0], [["servers"], 1.0, 0.3], [["workbench"], 0.9, 1.0], [["chest"], 0.0, 0.2]],
	"ordnance": [[["missiles"], 0.05, 0.9], [["cases"], 1.0, 0.2], [["wing", "cases"], 0.9, 1.0], [["barrels"], 0.0, 0.2], [["crates"], 0.5, 1.0]],
	"paint": [[["wing", "bottles"], 0.1, 1.0], [["swatch"], 0.95, 0.9], [["bottles"], 0.0, 0.2], [["worklight"], 1.0, 0.2], [["barrels"], 0.55, 1.0]],
	"fleet": [[["lounge", "armchair"], 0.05, 0.9], [["model"], 0.95, 0.9], [["shelves", "shelf"], 1.0, 0.1], [["plant"], 0.0, 0.1], [["plant"], 0.6, 1.0]],
	"modules": [[["lounge", "armchair"], 0.95, 0.9], [["servers"], 0.0, 0.2], [["shelves", "shelf"], 0.05, 0.9], [["plant"], 1.0, 0.1], [["plant"], 0.45, 1.0]],
	"haulers": [[["loader"], 0.0, 0.8], [["crates"], 0.12, 1.0], [["cases"], 1.0, 0.9], [["armchair"], 0.75, 1.0], [["barrels"], 1.0, 0.2]],
	"bots": [[["workbench"], 0.05, 0.9], [["welder"], 1.0, 0.9], [["servers"], 0.95, 0.15], [["chest"], 0.0, 0.2], [["crates"], 0.5, 1.0]],
	"decor": [[["lounge", "armchair"], 0.1, 0.9], [["shelves", "shelf"], 0.95, 0.4], [["vines"], 0.95, 1.0], [["plant"], 0.0, 0.2], [["round"], 0.6, 1.0]],
	"contracts": [[["waiting"], 0.15, 1.0], [["shelf"], 1.0, 0.2], [["armchair"], 0.9, 1.0], [["plant"], 0.0, 0.2]],
	"hidden": [[["armchair"], 0.05, 1.0], [["casks", "barrels"], 0.95, 1.0], [["crates"], 0.5, 1.0], [["high"], 1.0, 0.5]],
	"yard": [[["engine", "chest"], 0.05, 0.9], [["armchair"], 0.95, 0.9], [["model"], 1.0, 0.2], [["shelf"], 0.0, 0.2], [["plant"], 0.55, 1.0]],
	"law": [[["waiting"], 0.85, 1.0], [["lockers"], 1.0, 0.2], [["shelf"], 0.5, 1.0], [["plant"], 0.0, 1.0]],
}
const HIVE := [[["shells", "pantry"], 0.05, 0.9], [["growth"], 0.95, 0.9], [["pantry"], 1.0, 0.2], [["cocoons"], 0.0, 0.2], [["trough"], 0.55, 1.0]]

## The floor of shop z the pieces may stand on: from the counter's stage to
## the street, less the grate in a back-row shop's entrance.
static func ground(room, z: int) -> Rect2:
	var r: Rect2 = room.shop_rect(z)
	if str(Items.ZONES[z].row) == "n":
		var top: float = room.depth.shops.stage(z).end.y + 4.0
		return Rect2(r.position.x + EDGE, top, r.size.x - EDGE * 2.0, r.end.y - room.T + 2.0 - top)
	var s: Rect2 = room.depth.shops.stage(z)
	return Rect2(r.position.x + EDGE, r.position.y + 14.0, r.size.x - EDGE * 2.0, s.end.y - 4.0 - r.position.y - 14.0)

static func dress(room, z: int):
	var sz: Vector2i = room.shop_size(z)
	var id := str(Items.ZONES[z].id)
	if sz.x * sz.y <= room.SHOP_W * room.SHOP_D or room.big_store(z) or not SETS.has(id):
		return
	var own: bool = str(room.kit) == "hive" and not room.lent
	var north := str(Items.ZONES[z].row) == "n"
	var area := ground(room, z)
	var dice: int = Vary.cell_hash(int(room.opts.get("wi", 0)), z, 57)
	if not own:
		_rug(room, z, id, area)
	var taken := _taken(room, z, area)
	var goods: Array = room.displays.filter(func(d): return int(d.zone) == z).map(func(d): return Rect2(d.p - Vector2(14, 12), Vector2(28, 20)))
	var n := 0
	var listed: int = HIVE.size() if own else SETS[id].size()
	for e in (HIVE if own else SETS[id]) + _small(own, _rug_kind(id)):
		n += 1
		if n > ENOUGH + 1 and room.dressed.get(z, []).size() >= ENOUGH:
			break
		var fx: float = 1.0 - float(e[1]) if dice % 2 == 1 else float(e[1])
		var fy: float = float(e[2]) if north else 1.0 - float(e[2])
		for nm in e[0]:
			if n > listed and nm != "plant" and nm in room.dressed.get(z, []):
				continue                  # one of a kind among what fills in
			var piece: Dictionary = PIECES[nm]
			var foot := footprint(piece)
			var p := _place(area, taken, foot, Vector2(fx, fy), goods if piece.has("tall") else [])
			if p == Vector2.INF:
				continue
			taken.append(Rect2(p + foot.position - AISLE, foot.size + AISLE * 2.0))
			_build(room, z, piece, p, PLANTS[(dice / 2 + n * 3) % PLANTS.size()], 0 if north else 3)
			room.dressed[z] = room.dressed.get(z, []) + [nm]
			break

## For a floor full of goods, where nothing much of its own fitted.
static func _small(own: bool, kind: String) -> Array:
	var l: Array = ["growth", "cocoons", "pantry"] if own else {"mat": ["crates", "chest", "bottles", "barrels", "jack", "cases"], "weave": ["plant", "trophy", "model"], "tile": ["plant", "bottles", "station"]}[kind]
	var out: Array = []
	for q in [[0.0, 0.0], [1.0, 1.0], [0.0, 1.0], [1.0, 0.0], [0.3, 1.0], [0.7, 0.0]]:
		var k := out.size() % l.size()
		out.append([l.slice(k) + l.slice(0, k), q[0], q[1]])
	return out

static func _rug_kind(id: String) -> String:
	for k in RUGS:
		if (RUGS[k] as Array).has(id):
			return k
	return "mat"

static func _rug(room, z: int, id: String, area: Rect2):
	if area.size.y < RUG.y or area.size.x < RUG.x:
		return
	var p := area.get_center()
	room.add_static("vx_dr_" + _rug_kind(id), p, room.ZONE_SLOT + int(Items.ZONES[z].sector), 0.0,
		room.shop_z(z) + room.depth.shops.rise(room.zone_floor(z), p) + 0.2, -8650.0 + p.y - room.oy(room.zone_floor(z)))

## What a piece takes up round its middle: its parts, whoever is at it and
## the seats.
static func footprint(piece: Dictionary) -> Rect2:
	var out := Rect2()
	for q in piece.parts:
		var s: Vector2 = q[3]
		var r := Rect2(Vector2(q[1], q[2]) - s * 0.5, s)
		out = r if not out.has_area() else out.merge(r)
	if piece.has("who"):
		out = out.merge(Rect2(Vector2(piece.who[1], piece.who[2]) - Vector2(6, 4), Vector2(12, 8)))
	return out

## Everything in the way there already, each with its aisle.
static func _taken(room, z: int, area: Rect2) -> Array:
	var out: Array = []
	var near := area.grow(AISLE.x)
	var f: int = room.zone_floor(z)
	for s: Rect2 in room.solids:
		if s.intersects(near):
			out.append(Rect2(s.position - AISLE, s.size + AISLE * 2.0))
	for d in room.displays:
		if int(d.zone) == z:             # where you stand to look at it
			var p: Vector2 = d.get("ap", d.p + Vector2(0, 14))
			out.append(Rect2(p - Vector2(13, 9), Vector2(26, 18)))
			var up := 34.0 if str(d.base) in ["mannequin", "dummy", "garments"] else 20.0
			out.append(Rect2(d.p - Vector2(15, up), Vector2(30, up)))       # nothing hides behind it
	for s in room.spots[f]:
		if near.has_point(s.p):
			out.append(Rect2(s.p - Vector2(9, 7), Vector2(18, 14)))
	for q in room.queues[f]:
		if int(q.zone) == z:
			for p in q.slots:
				out.append(Rect2(p - Vector2(10, 8), Vector2(20, 16)))
	var e: Vector2 = room.shop_entry(z)
	out.append(Rect2(e - Vector2(26, 20), Vector2(52, 40)))      # the way in
	return out

static func _place(area: Rect2, taken: Array, foot: Rect2, want: Vector2, goods: Array) -> Vector2:
	var room_ := area.size - foot.size
	if room_.x < 0.0 or room_.y < 0.0:
		return Vector2.INF
	var first: Vector2 = area.position - foot.position + room_ * want
	var lo := area.position - foot.position
	var best := Vector2.INF
	var far := INF
	for iy in range(-REACH, REACH + 1):
		for ix in range(-REACH, REACH + 1):
			var p := first + Vector2(ix, iy) * STEP
			var away := (p - first).length_squared()
			if away >= far or p.x < lo.x or p.y < lo.y or p.x > lo.x + room_.x or p.y > lo.y + room_.y:
				continue
			var r := Rect2(p + foot.position, foot.size)
			var free := true
			for t: Rect2 in taken:
				if t.intersects(r):
					free = false
					break
			var seen := r.grow_side(SIDE_TOP, TALL)
			if free and not goods.any(func(d): return seen.intersects(d)):
				best = p
				far = away
	return best

static func _build(room, z: int, piece: Dictionary, p: Vector2, plant: String, lane: int):
	var slot: int = room.ZONE_SLOT + int(Items.ZONES[z].sector)
	var fz: float = room.shop_z(z) + room.depth.shops.rise(room.zone_floor(z), p)
	for q in piece.parts:
		var nm: String = q[0] if q[0] != "" else plant
		room.add_prop(nm, p + Vector2(q[1], q[2]), slot, (float(q[4]) if q.size() > 4 else 0.0) * PI * 0.5, q[3], fz)
	for q in piece.get("sit", []):
		room.add_spot("sit", p + Vector2(q[0], q[1]), float(q[2]) * PI * 0.5, lane)
	for q in piece.get("browse", []):
		room.add_spot("browse", p + Vector2(q[0], q[1]), float(q[2]) * PI * 0.5 - 0.3, lane)
	if piece.has("who"):
		var w: Array = piece.who
		room.Showroom.hub(room).folk(w[0], p + Vector2(w[1], w[2]), float(w[3]) * PI * 0.5, w[4], int(p.x) % 89 + z)
		room.hub.people.back()["zone"] = z
	if piece.has("lamp"):
		room.lamp(p + Vector2(0, 8))
