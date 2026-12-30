extends RefCounted
## Ship customisation (v0.24, ticket #78): paint schemes and small mods,
## bought per owned hull and stored per hull. Paint covers the hull's own
## plating (coat() below) through a tint slot; mods are minor
## stat tweaks applied in ship.compute() and ship.gun_dps(). Both go with
## the ship when an uninsured hull is lost (purchases.lose_uninsured).
## Reached as g.purchases.refit.

## Tint slot the player's paint is written to, in the flight layer and the
## hangar. Free in both (flight: 60 beam, 62 exchange, 63 livery; hangar:
## 56 room, 57-61 suit).
const PAINT_SLOT := 54
const Ups := preload("res://src/core/upgrades.gd")

## Named schemes (v0.80: liveries). col: main colour, on the hull's
## plates; col2: trim colour, on its accents, stripes and safety paint
## (left out = a darker shade of col). kind:
##   "basic"   any hull, sold at every paint shop.
##   "maker"   a maker's signature livery: only on that maker's hulls.
##   "faction" needs Friendly standing with `faction`, and is sold only at
##             stations that faction runs (reputation.station_faction).
##   "auction" a rare colourway: only won at a ship auction (careers/auctions.gd),
##             for the hull it was sold on. rank: 1 rare, 2 epic, 3 legendary.
##             `model` is a whole ship of its own, one of the six one-offs
##             (art/voxel/pipeline/lots.py): only on `hull`, and it changes what
##             the ship can do while it is worn (`mods`: stat -> times).
##   "set"     free on any hull once you own every ship by `maker`.
## pattern: a key of PATTERNS; inks: its other colours, in the order the pattern
## takes them (shaders/ship_pattern.gdshaderinc).
## brand on a basic scheme is the maker whose house colour it is (half price
## on that maker's hulls). k scales the class price.
const PATTERNS := {"blend": 1, "halves": 2, "dipped": 3, "grid": 4, "rings": 5, "patches": 6, "seams": 7, "metal": 8, "cloud": 9, "line": 10}
const PAINTS := [
	{"key": "hazard", "name": "Hazard Yellow", "col": "#f2c230", "brand": "Optimus Heavy Industries"},
	{"key": "warcrimson", "name": "WarTech Crimson", "col": "#c8323a", "brand": "WarTech Arms"},
	{"key": "glacier", "name": "Glacier Blue", "col": "#7fe6ff", "brand": "Helix Dynamics"},
	{"key": "fieldgreen", "name": "Field Green", "col": "#6fae5a", "brand": "Atlas Haulage"},
	{"key": "brass", "name": "Corvane Brass", "col": "#d8b25a", "brand": "Corvane Systems"},
	{"key": "nightshade", "name": "Nightshade", "col": "#8a5ae0", "brand": "Umbra Works"},
	{"key": "tidecopper", "name": "Tidewright Copper", "col": "#b5653a", "brand": "Tidewright Yards"},
	{"key": "halcyonred", "name": "Halcyon Lacquer", "col": "#8e1626", "brand": "Halcyon Coachworks"},
	{"key": "gunmetal", "name": "Gunmetal", "col": "#6a7480", "brand": ""},
	{"key": "arctic", "name": "Arctic White", "col": "#e4ebf0", "brand": ""},
	{"key": "midnight", "name": "Midnight", "col": "#26304a", "brand": ""},
	{"key": "teal", "name": "Reef Teal", "col": "#1fa89a", "brand": ""},
	{"key": "magenta", "name": "Neon Magenta", "col": "#d03a8a", "brand": ""},
	# two-tone liveries, any hull
	{"key": "racer", "name": "Racing Stripe", "col": "#e4ebf0", "col2": "#d0303a", "brand": "", "k": 1.25},
	{"key": "copper", "name": "Copper Burn", "col": "#b06a3a", "col2": "#2e2420", "brand": "", "k": 1.25},
	{"key": "deepsea", "name": "Deep Sea", "col": "#1a3c5a", "col2": "#2fd0b8", "brand": "", "k": 1.25},
	{"key": "sunset", "name": "Belt Sunset", "col": "#e2703a", "col2": "#6a2a6a", "brand": "", "k": 1.25},
	# maker signatures: only on that maker's own hulls
	{"key": "sig_optimus", "name": "Optimus Ironclad", "col": "#f2c230", "col2": "#24262c", "brand": "Optimus Heavy Industries", "kind": "maker", "k": 1.5},
	{"key": "sig_wartech", "name": "WarTech Strike", "col": "#2b2e34", "col2": "#e0303a", "brand": "WarTech Arms", "kind": "maker", "k": 1.5},
	{"key": "sig_helix", "name": "Helix Aurora", "col": "#e8f4fa", "col2": "#3fb8ff", "brand": "Helix Dynamics", "kind": "maker", "k": 1.5},
	{"key": "sig_atlas", "name": "Atlas Long Haul", "col": "#3f6e3a", "col2": "#e8c050", "brand": "Atlas Haulage", "kind": "maker", "k": 1.5},
	{"key": "sig_corvane", "name": "Corvane Regent", "col": "#1c2a48", "col2": "#d8b25a", "brand": "Corvane Systems", "kind": "maker", "k": 1.5},
	{"key": "sig_umbra", "name": "Umbra Eclipse", "col": "#16141c", "col2": "#9a6af0", "brand": "Umbra Works", "kind": "maker", "k": 1.5},
	{"key": "sig_tidewright", "name": "Tidewright Verdigris", "col": "#1f6f66", "col2": "#d07f4a", "brand": "Tidewright Yards", "kind": "maker", "k": 1.5},
	{"key": "sig_halcyon", "name": "Halcyon Regatta", "col": "#7a0c1e", "col2": "#e0b660", "brand": "Halcyon Coachworks", "kind": "maker", "k": 1.5},
	# faction liveries: earn their trust, buy at their stations
	{"key": "fac_rust", "name": "Rustbanner Colours", "col": "#8a9a3c", "col2": "#4a2e18", "brand": "", "kind": "faction", "faction": "rust", "k": 2.0},
	{"key": "fac_concord", "name": "Concord Ivory", "col": "#e8dcc0", "col2": "#2fd8c8", "brand": "", "kind": "faction", "faction": "concord", "k": 2.0},
	{"key": "fac_gov", "name": "Authority Blue", "col": "#2f6fb0", "col2": "#e4ebf0", "brand": "", "kind": "faction", "faction": "concord", "k": 2.0},
	{"key": "fac_corp", "name": "Halvorsen Ember", "col": "#e0631c", "col2": "#26282e", "brand": "", "kind": "faction", "faction": "concord", "k": 2.0},
	{"key": "fac_sci", "name": "Meridian Lilac", "col": "#b88cf0", "col2": "#f2fbff", "brand": "", "kind": "faction", "faction": "concord", "k": 2.0},
	{"key": "fac_guild", "name": "Guild Gold", "col": "#d9a522", "col2": "#1e1e24", "brand": "", "kind": "faction", "faction": "concord", "k": 2.0},
	# a story's finale (galaxy/story_finale.gd): `story` is the flag that opens it, free on any hull
	{"key": "war_anvil", "name": "Red Anvil", "col": "#a3231c", "col2": "#15120f", "brand": "", "kind": "story", "story": "paint_war_anvil", "from": "Taken from Halvard Teague's flagship", "k": 0.0},
	{"key": "war_relic", "name": "Reliquary Gilt", "col": "#e9e2cf", "col2": "#7a3fe0", "brand": "", "kind": "story", "story": "paint_war_relic", "from": "Taken from the Archivist's flagship", "k": 0.0},
	{"key": "war_sixth", "name": "Sixth Voice", "col": "#8f6fd0", "col2": "#e8c46a", "brand": "", "kind": "story", "story": "paint_war_sixth", "from": "Given by the Oruun for the sixth ship", "k": 0.0},
	{"key": "war_light", "name": "Lamplit", "col": "#1c2733", "col2": "#ffcf72", "brand": "", "kind": "story", "story": "paint_war_light", "from": "Yours for the Patient Light", "k": 0.0},
	{"key": "war_hands", "name": "First Hands", "col": "#7c2a1c", "col2": "#b9a7ef", "brand": "", "kind": "story", "story": "paint_war_hands", "from": "Yours for the ship in Old Thunder's dock", "k": 0.0},
	# a maker's whole row in your collection (careers/harbour.gd): free, on any ship
	{"key": "set_optimus", "name": "Foundry Pour", "col": "#2a2624", "col2": "#e2a932", "inks": ["#7a1c0c", "#d8481a", "#f4a428", "#ffe08a"], "pattern": "blend", "brand": "", "kind": "set", "maker": "Optimus Heavy Industries", "k": 0.0},
	{"key": "set_wartech", "name": "Victory Parade", "col": "#c8202c", "col2": "#e2a932", "inks": ["#e2a932", "#f6f4e4"], "pattern": "line", "brand": "", "kind": "set", "maker": "WarTech Arms", "k": 0.0},
	{"key": "set_helix", "name": "First Light", "col": "#1c2c66", "col2": "#f6f4e4", "inks": ["#5a4aa8", "#e27cb0", "#f7c890", "#fff4dc"], "pattern": "blend", "brand": "", "kind": "set", "maker": "Helix Dynamics", "k": 0.0},
	{"key": "set_atlas", "name": "Million Miles", "col": "#1f4a34", "col2": "#ece4d0", "inks": ["#e2a932", "#ece4d0"], "pattern": "rings", "brand": "", "kind": "set", "maker": "Atlas Haulage", "k": 0.0},
	{"key": "set_corvane", "name": "Board Room", "col": "#101a34", "col2": "#e2a932", "inks": ["#e2a932"], "pattern": "seams", "brand": "", "kind": "set", "maker": "Corvane Systems", "k": 0.0},
	{"key": "set_umbra", "name": "Event Horizon", "col": "#0b0a12", "col2": "#b18cff", "inks": ["#241248", "#5a2cb0", "#c8a8ff"], "pattern": "cloud", "brand": "", "kind": "set", "maker": "Umbra Works", "k": 0.0},
	{"key": "set_tidewright", "name": "Phosphor Tide", "col": "#06242c", "col2": "#7dffe0", "inks": ["#0c5a5e", "#1fb8a4", "#a8ffe4", "#e8fff6"], "pattern": "dipped", "brand": "", "kind": "set", "maker": "Tidewright Yards", "k": 0.0},
	{"key": "set_halcyon", "name": "Opal", "col": "#f2eef4", "col2": "#e0b660", "inks": ["#ffb8c8", "#a8e8e0", "#c8b0ff"], "pattern": "cloud", "brand": "", "kind": "set", "maker": "Halcyon Coachworks", "k": 0.0},
	{"key": "set_given", "name": "By Invitation", "col": "#cfd6de", "col2": "#33383f", "pattern": "metal", "brand": "", "kind": "set", "maker": "Given, never sold", "k": 0.0},
	# war colours: `war` is the rank they need in that faction's war fleet (war_ranks.gd)
	{"key": "war_concord", "name": "Concord Line", "col": "#24406a", "col2": "#e8dcc0", "brand": "", "kind": "faction", "faction": "concord", "war": 2, "k": 2.0},
	{"key": "war_rust", "name": "Warband Soot", "col": "#2c2a24", "col2": "#c8642a", "brand": "", "kind": "faction", "faction": "rust", "war": 2, "k": 2.0},
	{"key": "war_vharr", "name": "Swarm Blood", "col": "#7a0c1e", "col2": "#1a080c", "brand": "", "kind": "faction", "faction": "vharr", "war": 2, "k": 2.0},
	{"key": "war_concord2", "name": "Commodore's Gold", "col": "#f4efe0", "col2": "#d6a03a", "brand": "", "kind": "faction", "faction": "concord", "war": 5, "k": 3.0},
	{"key": "war_rust2", "name": "Marshal's Banner", "col": "#8a1f1a", "col2": "#e0b03a", "brand": "", "kind": "faction", "faction": "rust", "war": 5, "k": 3.0},
	{"key": "war_vharr2", "name": "Herald Ember", "col": "#16080c", "col2": "#ff3a48", "brand": "", "kind": "faction", "faction": "vharr", "war": 5, "k": 3.0},
	# rare colourways: only at auction
	{"key": "rare_halves", "name": "Half and Half", "col": "#ece4d0", "col2": "#33383f", "inks": ["#33383f", "#ece4d0"], "pattern": "halves", "brand": "", "from": "One side for each of two owners. They never agreed on anything else.", "kind": "auction", "rank": 1},
	{"key": "rare_pearl", "name": "Pearl", "col": "#eef0f6", "col2": "#a98be0", "inks": ["#a98be0", "#8a6cc4"], "pattern": "line", "brand": "", "from": "Ground shell in the lacquer. It changes with the light.", "kind": "auction", "rank": 1},
	{"key": "rare_dune", "name": "Dune", "col": "#8a5a24", "col2": "#33383f", "inks": ["#d8c8a4", "#4a4f2a"], "pattern": "patches", "brand": "", "from": "Hand-laid patches from the desert patrols. No two are the same.", "kind": "auction", "rank": 1},
	{"key": "rare_afterglow", "name": "Afterglow", "col": "#c8202c", "col2": "#ece4d0", "inks": ["#5a34a0", "#b02c86", "#e8701c", "#f4bc28"], "pattern": "blend", "brand": "", "from": "Night at the nose, sunrise at the engines.", "kind": "auction", "rank": 2},
	{"key": "rare_blueprint", "name": "Blueprint", "col": "#1c2c66", "col2": "#f6f4e4", "inks": ["#3a78d8", "#f6f4e4"], "pattern": "grid", "brand": "", "from": "The yard's own drawing, painted on the ship it became.", "kind": "auction", "rank": 2},
	{"key": "rare_gold", "name": "Solid Gold", "col": "#e2a932", "col2": "#33383f", "pattern": "metal", "brand": "", "from": "Real leaf, over every plate that will take it.", "kind": "auction", "rank": 3},
	{"key": "rare_snow", "name": "Snowfield", "col": "#eef2f6", "col2": "#33383f", "inks": ["#a9bfd0", "#5d6f82"], "pattern": "patches", "brand": "", "from": "From a survey crew that never wanted to be found.", "kind": "auction", "rank": 1},
	{"key": "rare_dipped", "name": "Dipped", "col": "#ece4d0", "col2": "#b58a3a", "inks": ["#27479c", "#172c66", "#e2a932"], "pattern": "dipped", "brand": "", "from": "Lowered into the vat by its tail and lifted out slowly.", "kind": "auction", "rank": 1},
	{"key": "rare_deep", "name": "Deep Water", "col": "#1a7ea0", "col2": "#ece4d0", "inks": ["#131f45", "#184a86", "#35b3ac", "#a9ecd2"], "pattern": "blend", "brand": "", "from": "Dark at the keel, sunlit on top, like the sea.", "kind": "auction", "rank": 2},
	{"key": "rare_radar", "name": "Radar", "col": "#0d1f1a", "col2": "#7dffb0", "inks": ["#1f6b4a", "#7dffb0"], "pattern": "rings", "brand": "", "from": "The rings glow for an hour after the lights go out.", "kind": "auction", "rank": 2},
	{"key": "rare_seam", "name": "Gold Seam", "col": "#17191f", "col2": "#b58a3a", "inks": ["#e2a932"], "pattern": "seams", "brand": "", "from": "Every crack it ever had, filled with gold.", "kind": "auction", "rank": 3},
	{"key": "rare_nebula", "name": "Nebula", "col": "#1c1838", "col2": "#c9b8ff", "inks": ["#40297a", "#8a3f9e", "#e27cb0"], "pattern": "cloud", "brand": "", "from": "Painted by someone who had been inside one.", "kind": "auction", "rank": 3},
	# one-off ships: only at auction, one of each in the galaxy
	{"key": "lot_number_one", "name": "Number One", "hull": "kestrel", "model": "vx_ship_lot_number_one", "col": "#9aa3ab", "col2": "#e0631c", "brand": "", "kind": "auction", "rank": 3,
		"from": "The first Kestrel ever built. It flew every test and was never painted.", "does": "+6% top speed, burns 10% more fuel", "mods": {"speed": 1.06, "burn": 1.1}},
	{"key": "lot_banner", "name": "Vosk's Duel", "hull": "halberd", "model": "vx_ship_lot_banner", "col": "#7a1418", "col2": "#d6a03a", "brand": "", "kind": "auction", "rank": 3,
		"from": "It won High Banner Vosk the Clans. One gun was shot off and replaced.", "does": "+8% gun damage, shields recharge 8% slower", "mods": {"guns": 1.08, "regen": 0.92}},
	{"key": "lot_evening", "name": "Evening Star", "hull": "aurelia", "model": "vx_ship_lot_evening", "col": "#1c2c66", "col2": "#e2a932", "brand": "", "kind": "auction", "rank": 3,
		"from": "Built for a wedding that never happened. Gilded by hand.", "does": "+8% shields, 5% less agile", "mods": {"shield": 1.08, "turn": 0.95}},
	{"key": "lot_yards", "name": "Six Yards", "hull": "packhorse", "model": "vx_ship_lot_yards", "col": "#e8b428", "col2": "#1f8f84", "brand": "", "kind": "auction", "rank": 3,
		"from": "Broken up six times and mended by six makers. Each left its colours.", "does": "+10% cargo space, 4% slower", "mods": {"cargo": 1.1, "speed": 0.96}},
	{"key": "lot_noname", "name": "No Name", "hull": "ghostrunner", "model": "vx_ship_lot_noname", "col": "#17191f", "col2": "#5a626c", "brand": "", "kind": "auction", "rank": 3,
		"from": "Seized by customs. Name, number and past painted over.", "does": "A hidden hold for 6 units, still locked when you buy it", "mods": {}, "hold": 6},
	{"key": "lot_lamp", "name": "Little Lamp", "hull": "barnacle", "model": "vx_ship_lot_lamp", "col": "#eef0f6", "col2": "#c8202c", "brand": "", "kind": "auction", "rank": 3,
		"from": "Forty years of rescues with a harbour light on its back.", "does": "Sees 25% further, 5% less cargo space", "mods": {"scan": 1.25, "cargo": 0.95}},
]
## The plain colours every paint shop mixes. The other colours without a story or
## a faction behind them, and the makers' own liveries, come up at the ship
## auctions; one a ship already wears or owns stays its own.
const SHOP := ["gunmetal", "arctic", "midnight", "hazard", "warcrimson", "glacier"]
## Paint price by hull class; a brand's own house colour costs half.
const PAINT_PRICE := {"S": 1500.0, "M": 4000.0, "L": 10000.0, "XL": 25000.0, "X": 50000.0}
## Standing rank (reputation.gd RANKS) a faction livery needs: Friendly.
const FACTION_RANK := 3

## Small mods: one of each per ship. stat is read by ship.gd. No longer sold
## (crafted mods and per-ship upgrades took over); ones already fitted stay
## and still work.
const MODS := [
	{"key": "thrusters", "name": "Tuned thrusters", "stat": "speed", "k": 0.04, "desc": "+4% top speed"},
	{"key": "capacitors", "name": "Gun capacitors", "stat": "guns", "k": 0.03, "desc": "+3% gun damage"},
	{"key": "gyros", "name": "Trimmed gyros", "stat": "turn", "k": 0.04, "desc": "+4% agility"},
	{"key": "focus", "name": "Focusing lenses", "stat": "mining", "k": 0.04, "desc": "+4% mining power"},
	{"key": "plating", "name": "Reinforced plating", "stat": "hull", "k": 0.05, "desc": "+5% hull"},
	{"key": "shieldtune", "name": "Shield tuning", "stat": "regen", "k": 0.04, "desc": "+4% shield regen"},
]

var g

func _init(game):
	g = game

static func paint_def(key: String) -> Dictionary:
	if _paints.is_empty():
		for p in PAINTS:
			if not _paints.has(p.key):
				_paints[p.key] = p
	return _paints.get(key, {})

static var _paints := {}       # key -> its row: asked for every hull drawn

static func mod_def(key: String) -> Dictionary:
	for m in MODS:
		if m.key == key:
			return m
	return {}

const ONLY := "Only won at a ship auction"

## Paint key on a hull ("" = factory finish).
static func paint_of(S: Dictionary, i: int) -> String:
	return str(S.get("paint", {}).get(str(i), ""))

## Paint colour on a hull; alpha 0 = factory finish.
static func paint_color(S: Dictionary, i: int) -> Color:
	var p := paint_def(paint_of(S, i))
	return Color(str(p.col)) if not p.is_empty() else Color(0, 0, 0, 0)

## Trim colour of a scheme: its col2, or a darker shade of its main colour
## (how single-colour schemes always looked on the stripes).
static func accent_of(p: Dictionary) -> Color:
	if p.is_empty():
		return Color(0, 0, 0, 0)
	if p.has("col2"):
		return Color(str(p.col2))
	var c := Color(str(p.col))
	return Color(c.r * 0.74, c.g * 0.74, c.b * 0.74, 1.0)

## Trim colour on a hull; alpha 0 = factory finish.
static func paint_accent(S: Dictionary, i: int) -> Color:
	return accent_of(paint_def(paint_of(S, i)))

## A paint scheme's swatch: its main colour with a band of its trim.
static func swatch(p: Dictionary, sz: Vector2) -> Control:
	var sw := ColorRect.new()
	sw.color = Color(str(p.col))
	sw.custom_minimum_size = sz
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if p.has("col2"):
		var tr := ColorRect.new()
		tr.color = Color(str(p.col2))
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.anchor_left = 0.0
		tr.anchor_right = 1.0
		tr.anchor_top = 0.62
		tr.anchor_bottom = 1.0
		sw.add_child(tr)
	return sw

## Write a scheme for hull i into a voxel layer's tint slot. The slot's alpha
## says which hull it is, so the shader finds the row of coats.png with the
## plates that paint covers there; glass, engines, bare machinery, dirt and
## chips stay (art/voxel/pipeline/coats.py: run it after adding a hull).
static func coat(v, slot: int, p: Dictionary, i: int):
	v.set_tint(slot, Color(Color(str(p.get("col", "#ffffff"))), float(254 - i) / 255.0), accent_of(p),
		int(PATTERNS.get(str(p.get("pattern", "")), 0)), p.get("inks", []))
	if p.has("model"):
		v.lots[slot] = {"of": "vx_ship_" + str(p.hull), "model": str(p.model)}

## The model a hull of yours is drawn by: its own, or a one-off ship's.
static func model_of(S: Dictionary, i: int, db) -> String:
	return str(paint_def(paint_of(S, i)).get("model", "vx_ship_" + str(db.hull(i).key)))

## Write a hull's paint into a voxel layer's tint slot (main and trim).
## Returns false (and writes nothing) for a factory finish.
static func paint_into(v, slot: int, S: Dictionary, i: int) -> bool:
	var p := paint_def(paint_of(S, i))
	if p.is_empty():
		return false
	coat(v, slot, p, i)
	return true

static func mods_of(S: Dictionary, i: int) -> Array:
	return S.get("mods", {}).get(str(i), [])

## Crafted mod grades (crafting.gd): Mk I/II/III bonus. They multiply with
## the ship's upgrade marks (upgrades.gd), so +12% is the most.
const CRAFT_GRADES := [0.0, 0.05, 0.08, 0.12]

## The metal a crafted mod is finished with adds a little to a second stat,
## the same one whatever the mod does. n: how much of it Mk I takes on a
## class S ship (all three cost about the same).
const FINISHES := {
	"titanium": {"name": "Titanium", "res": "Titanium", "n": 8, "stat": "hull", "what": "hull"},
	"cobalt": {"name": "Cobalt", "res": "Cobalt", "n": 5, "stat": "turn", "what": "agility"},
	"crystal": {"name": "Crystal", "res": "Crystal", "n": 3, "stat": "regen", "what": "shield recharge"},
}
const FINISH_GRADES := [0.0, 0.02, 0.03, 0.04]

## Bonus from the crafted mod on a stat of a hull (0 with none).
static func craft_k(S: Dictionary, i: int, stat: String) -> float:
	var f = S.get("crafting", {}).get("fitted", {}).get(str(i), {})
	if not f is Dictionary:
		return 0.0
	return float(CRAFT_GRADES[clampi(int(f.get(stat, 0)), 0, CRAFT_GRADES.size() - 1)])

## What the finishes of all of a hull's crafted mods add to a stat.
static func finish_k(S: Dictionary, i: int, stat: String) -> float:
	var c: Dictionary = S.get("crafting", {})
	var f: Dictionary = c.get("fitted", {}).get(str(i), {})
	var fin: Dictionary = c.get("finish", {}).get(str(i), {})
	var k := 0.0
	for m in fin:
		if str(FINISHES.get(str(fin[m]), {}).get("stat", "")) == stat:
			k += float(FINISH_GRADES[clampi(int(f.get(m, 0)), 0, FINISH_GRADES.size() - 1)])
	return k

## Stat multiplier from a hull's mods (1.0 with none). An old bought mod and
## a crafted one on the same stat don't stack: the better one counts.
## Finishes come on top.
static func mult(S: Dictionary, i: int, stat: String) -> float:
	var k := 0.0
	for key in mods_of(S, i):
		var m := mod_def(str(key))
		if str(m.get("stat", "")) == stat:
			k += float(m.k)
	return (1.0 + maxf(k, craft_k(S, i, stat)) + finish_k(S, i, stat)) * lot_k(S, i, stat)

## Modifications an owner before you had built in. They only come with a ship
## won at auction (careers/auctions.gd), stay with that hull whatever it wears,
## and multiply with its marks and crafted mods. for: only on a ship with guns,
## or one that mines.
const WORKS := {
	"overbored": {"name": "Overbored engines", "stat": "speed", "k": 1.08, "does": "+8% top speed"},
	"gimbals": {"name": "Racing gimbals", "stat": "turn", "k": 1.12, "does": "+12% agility"},
	"coils": {"name": "Hand-wound coils", "stat": "guns", "k": 1.10, "does": "+10% gun damage", "for": "guns"},
	"feeds": {"name": "Quick feeds", "stat": "rate", "k": 1.08, "does": "+8% gun fire rate", "for": "guns"},
	"skin": {"name": "Second skin", "stat": "hull", "k": 1.12, "does": "+12% hull"},
	"emitters": {"name": "Twin emitters", "stat": "shield", "k": 1.12, "does": "+12% shields"},
	"dynamo": {"name": "Shield dynamo", "stat": "regen", "k": 1.15, "does": "+15% shield recharge"},
	"frames": {"name": "Stretched frames", "stat": "cargo", "k": 1.12, "does": "+12% cargo space"},
	"lens": {"name": "Claim jumper's lens", "stat": "mining", "k": 1.12, "does": "+12% mining power", "for": "mines"},
	"eyes": {"name": "Long eyes", "stat": "scan", "k": 1.25, "does": "Sees 25% further"},
	"injectors": {"name": "Lean injectors", "stat": "burn", "k": 0.80, "does": "Burns 20% less fuel"},
}
const WORKS_ON := 3             # how many of them work at once on a ship

## A hull's modifications: {have: every one it came with, on: the ones working}.
static func works_of(S: Dictionary, i: int) -> Dictionary:
	return S.get("auctions", {}).get("works", {}).get(str(i), {"have": [], "on": []})

## Whether a modification does anything on a hull.
static func works_fit(db, i: int, key: String) -> bool:
	match str(WORKS[key].get("for", "")):
		"guns":
			return (db.hull(i).get("guns", []) as Array).any(func(z): return not str(z).ends_with("m"))
		"mines":
			return db.mines(i)
	return true

static func works_line(key: String) -> String:
	return "%s: %s" % [WORKS[key].name, WORKS[key].does]

## What an auction ship does to a stat (1.0 on any other): its built-in
## modifications, and a one-off's own.
static func lot_k(S: Dictionary, i: int, stat: String) -> float:
	var k := float(paint_def(paint_of(S, i)).get("mods", {}).get(stat, 1.0))
	for w in works_of(S, i).on:
		if WORKS.has(w) and str(WORKS[w].stat) == stat:
			k *= float(WORKS[w].k)
	return k

## Build modifications into a hull. Copies of it share them, like its marks.
func add_works(i: int, keys: Array):
	if keys.is_empty():
		return
	var all: Dictionary = g.auctions.st().works
	if not all.has(str(i)):
		all[str(i)] = {"have": [], "on": []}
	var w: Dictionary = all[str(i)]
	for k in keys:
		if not w.have.has(k):
			w.have.append(k)
			if w.on.size() < WORKS_ON:
				w.on.append(k)

## Switch one on or off. Returns false when there is no room.
func set_works(i: int, key: String, on: bool) -> bool:
	var w := works_of(g.S, i)
	if not w.have.has(key) or w.on.has(key) == on or on and w.on.size() >= WORKS_ON:
		return false
	if on:
		w.on.append(key)
	else:
		w.on.erase(key)
	g.ship.compute()
	return true

func paint_price(i: int, key: String) -> float:
	var h: Dictionary = g.db.hull(i)
	var c := float(PAINT_PRICE.get(str(h.get("cls", "S")), 1500.0)) * float(paint_def(key).get("k", 1.0))
	return c * 0.5 if house_paint(i, key) else c

## True when the scheme is the house colour of (one of) the hull's makers.
## Maker signatures are exclusive, not discounted.
func house_paint(i: int, key: String) -> bool:
	var p := paint_def(key)
	var b := str(p.get("brand", ""))
	return b != "" and str(p.get("kind", "basic")) == "basic" and str(g.db.hull(i).get("brand", "")).contains(b)

static func paint_kind(key: String) -> String:
	return str(paint_def(key).get("kind", "basic"))

## Why a scheme can't be bought for a hull here ("" when it can, or when the
## hull already owns it: owned schemes re-apply anywhere). Maker signatures
## fit only that maker's hulls; faction liveries need Friendly standing and
## a station that faction runs.
func paint_lock(i: int, key: String) -> String:
	var p := paint_def(key)
	if key == "" or p.is_empty() or paints_owned(i).has(key):
		return ""
	match str(p.get("kind", "basic")):
		"auction":
			return ONLY
		"basic":
			return "" if key in SHOP else ONLY
		"story":
			return "" if g.get("story") != null and g.story.flag(str(p.story)) else str(p["from"])
		"set":
			return "" if g.get("harbour") != null and g.harbour.reached(str(p.maker), "paint") else "Own every ship by %s" % str(p.maker)
		"maker":
			if not str(g.db.hull(i).get("brand", "")).contains(str(p.brand)):
				return "Only on %s hulls" % str(p.brand)
			return ONLY
		"faction":
			var f := str(p.faction)
			var rp = g.get("reputation")
			if rp == null:
				return ""
			if p.has("war"):
				if g.wranks.rank(f) < int(p.war):
					return "Needs %s in the %s war fleet" % [g.wranks.name_of(f, int(p.war)), g.battle.fac(f)]
				return "" if g.wranks.fleet_at(rp.here()) == f else "Sold at %s stations" % rp.name_of(f)
			if rp.rank(f) < FACTION_RANK:
				return "Needs %s with %s" % [rp.RANKS[FACTION_RANK], rp.name_of(f)]
			if rp.station_faction(rp.here()) != f:
				return "Sold at %s stations" % rp.name_of(f)
	return ""

## Schemes worth listing for a hull: everything except other makers'
## signatures (owned schemes always show).
func paints_for(i: int) -> Array:
	var out: Array = []
	for p in PAINTS:
		if str(p.get("kind", "basic")) in ["basic", "maker", "story", "auction", "set"] and paint_lock(i, str(p.key)) != "":
			continue
		out.append(p)
	return out

## Schemes already bought for a hull: switching back to one is free.
func paints_owned(i: int) -> Array:
	return g.S.get("paints", {}).get(str(i), [])

## Buy (or re-apply an owned) scheme on an owned hull. "" = factory, free.
func apply_paint(i: int, key: String) -> bool:
	if not g.S.hull_owned.has(i) or rented(i) or (key != "" and paint_def(key).is_empty()):
		return false
	if not g.S.has("paint"):
		g.S.paint = {}
	if not g.S.has("paints"):
		g.S.paints = {}
	if key != "" and not paints_owned(i).has(key):
		var why := paint_lock(i, key)
		if why != "":
			g.notify(why, Color("#ff8a4a"))
			return false
		var c := paint_price(i, key)
		if float(g.S.credits) < c:
			g.notify("Not enough credits for the paint job", Color("#ff8a4a"))
			return false
		g.S.credits = float(g.S.credits) - c
		if not g.S.paints.has(str(i)):
			g.S.paints[str(i)] = []
		g.S.paints[str(i)].append(key)
	if key == "":
		g.S.paint.erase(str(i))
	else:
		g.S.paint[str(i)] = key
	g.audio.play("equip", g.S.player)
	return true

## Rented hulls (rentals.gd) can't be customised.
func rented(i: int) -> bool:
	return g.get("purchases") != null and g.purchases.get("rentals") != null and g.purchases.rentals.is_rented(i)

## A hull comes with a scheme (careers/auctions.gd): it wears it and keeps it.
func give(i: int, key: String):
	for k in ["paint", "paints"]:
		if not g.S.has(k):
			g.S[k] = {}
	if not g.S.paints.has(str(i)):
		g.S.paints[str(i)] = []
	if key != "" and not g.S.paints[str(i)].has(key):
		g.S.paints[str(i)].append(key)
	if key != "":
		g.S.paint[str(i)] = key

## A lost hull takes its paint, mods and upgrades with it. A one-off ship finds
## its way back to the auctions.
func strip(i: int):
	for k in paints_owned(i):
		if paint_def(str(k)).has("model") and g.get("auctions") != null:
			g.auctions.st().one[str(k)] = ""
	if g.get("auctions") != null:
		g.auctions.st().works.erase(str(i))
	Ups.strip(g.S, i)
	for k in ["paint", "paints", "mods"]:
		if g.S.has(k):
			g.S[k].erase(str(i))
	for k in ["fitted", "finish"]:
		if g.S.has("crafting") and g.S.crafting.has(k):
			g.S.crafting[k].erase(str(i))
	g.ftech.st().fit.erase(str(i))

# ------------------------------------------------- hull sheet text
## Shared by the shipyard window and the exchange showroom cards.

## "2×L, 1×M" from a list of mount sizes, biggest first. mining: only the
## "m" mining mounts, else only the combat ones.
static func mounts_text(sizes: Array, mining: bool) -> String:
	var n := {}
	for sz in sizes:
		var s2 := str(sz)
		if s2.ends_with("m") != mining:
			continue
		s2 = s2.trim_suffix("m")
		n[s2] = int(n.get(s2, 0)) + 1
	var parts: Array = []
	for sz in ["XL", "L", "M", "S"]:
		if n.has(sz):
			parts.append("%d×%s" % [int(n[sz]), sz])
	return ", ".join(parts) if not parts.is_empty() else "none"

## Fixed guns, turrets and (separately) mining mounts.
static func loadout_text(h: Dictionary) -> String:
	var t := "Guns " + mounts_text(h.get("guns", []), false) + "  •  Turrets " + mounts_text(h.get("turrets", []), false)
	var m := mounts_text(h.get("guns", []) + h.get("turrets", []), true)
	return t + ("  •  Mining " + m if m != "none" else "")
