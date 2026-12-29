extends RefCounted
## Biomes: what kind of country a landing site is. Every planet type has two
## to four (BY_TYPE), handed out round the planet's sites, so two landings on
## one world rarely look alike. A biome never touches saves: it follows from
## the site (key_of()).
##
## Each biome has:
##   name     shown on the Landing page
##   pal      its own colours for the turf, soil, leaves and flowers: palette
##            rows (voxlib.MATERIALS) recoloured for the ground and everything
##            standing on it, so one fern model is right everywhere
##   trees    [model, weight]; tree = how thick
##   under    [model, weight]: undergrowth; bush = how thick
##   cover    models baked into the ground; low = how thick
##   herds    [animal, herds, heads a herd] (wildlife.gd SPEC)
##   birds    the flock's plumage (0 gull, 1 bright, 2 pigeon; -1 none)
##   air      [what drifts about, how many]: moth, moth_v2, jelly
##   style    the ground style where it isn't the planet's (capitals.gd)
##   bed      what runs in the gullies (wild_depth.gd BED); fish: it has fish
##   look     light and sky on top of the planet's (surface.gd site_look())
## Models are vx_fl_* (art/voxel/pipeline/flora.py) and vx_ter_*.

const WATER := [28, 44, 126, 0.1]
const MURK := [66, 87, 127, 0.12]

const LANDS := {
	"meadow": {"name": "Meadow", "pal": {}, "trees": [["vx_ter_tree_0", 4], ["vx_ter_tree_0_v3", 2], ["vx_fl_birch", 2], ["vx_fl_birch_v2", 1]], "tree": 0.05,
		"under": [["bloom", 4], ["tallgrass", 4], ["tallgrass_v2", 2], ["vx_ter_bush", 3], ["heath", 1]], "bush": 0.09, "cover": ["c_petals", "c_petals_v2", "c_tuft", "c_tuft_v2", "c_clover"], "low": 0.5,
		"herds": [["antler", 2, 4], ["hopper", 4, 3]], "birds": 2, "air": ["moth", 26], "fish": true},
	"woodland": {"name": "Woodland", "pal": {"ter_grass1": "#56733c", "ter_grass2": "#5f7a40", "ter_grass3": "#46623a", "ter_tip": "#a79a52", "ter_moss": "#80733a", "leaf1": "#8a7a2c", "leaf2": "#6a5a24", "leaf3": "#c08a30", "ter_flower": "#e6e0c8"},
		"trees": [["vx_ter_tree_0", 3], ["vx_ter_tree_0_v2", 3], ["vx_ter_tree_0_v3", 3], ["vx_ter_tree_1", 3], ["vx_fl_birch", 3]], "tree": 0.16,
		"under": [["fern", 5], ["vx_ter_bush_v2", 2], ["log", 1], ["stump", 1], ["broad", 1]], "bush": 0.12, "cover": ["c_litter", "c_litter_v2", "c_moss", "c_twigs", "c_buttons"], "low": 0.6,
		"herds": [["antler", 3, 3], ["hopper", 3, 2]], "birds": 2, "air": ["moth", 14], "fish": true},
	"savanna": {"name": "Savanna", "pal": {"ter_grass1": "#a8933f", "ter_grass2": "#b8a24c", "ter_grass3": "#927d38", "ter_tip": "#dcc878", "ter_moss": "#9c7f3c", "ter_dirt": "#94603a", "ter_dirt2": "#7a4a2c", "ter_flower": "#e8d9a0", "leaf1": "#66792f", "leaf2": "#4f6228", "leaf3": "#8a9440"},
		"trees": [["vx_fl_acacia", 5], ["vx_fl_dead", 1]], "tree": 0.028,
		"under": [["tallgrass", 6], ["tallgrass_v2", 5], ["thorn", 2]], "bush": 0.17, "cover": ["c_dry", "c_dry_v2", "c_tuft", "c_twigs"], "low": 0.55,
		"herds": [["loper", 3, 5], ["antler", 1, 4], ["lizard", 3, 1]], "birds": 0, "air": ["moth", 8], "look": {"haze": Color(0.92, 0.84, 0.66), "ranges": Color(0.6, 0.5, 0.36), "sun_col": Color(1.0, 0.9, 0.72)}},
	"marsh": {"name": "Marsh", "pal": {"ter_grass1": "#4a5c38", "ter_grass2": "#566641", "ter_grass3": "#3c4e34", "ter_tip": "#8c9450", "ter_moss": "#5f6a3a", "ter_dirt": "#4c4230", "ter_dirt2": "#3a3326", "ter_flower": "#c9b6e0", "leaf1": "#4e6e34", "leaf2": "#3a5630", "leaf3": "#7c9442", "pine1": "#36523a", "pine2": "#2a4032"},
		"trees": [["vx_fl_willow", 5], ["vx_fl_dead", 2]], "tree": 0.07,
		"under": [["reeds", 7], ["fern", 2], ["broad", 2], ["log", 1]], "bush": 0.18, "cover": ["c_moss", "c_moss_v2", "c_tuft", "c_buttons", "c_clover"], "low": 0.6,
		"herds": [["frog", 5, 3], ["tapir", 1, 2]], "birds": 0, "air": ["moth_v2", 16], "bed": MURK, "fish": true, "look": {"haze": Color(0.62, 0.7, 0.62), "zenith": Color(0.34, 0.46, 0.5), "fog": Color(0.62, 0.7, 0.62, 0.8)}},
	"beach": {"name": "Tropical shore", "style": "sand", "pal": {"ter_sand": "#dcc894", "ter_dirt": "#c9b27c", "ter_dirt2": "#a8905f", "ter_gravel": "#c4b69a", "leaf1": "#3f8a3c", "leaf2": "#2d6e36", "leaf3": "#7ab648", "ter_flower": "#ef6a8a"},
		"trees": [["vx_fl_palm", 5], ["vx_fl_palm_v2", 4]], "tree": 0.055,
		"under": [["agave", 2], ["broad_v2", 2], ["tallgrass", 3], ["bloom", 2]], "bush": 0.07, "cover": ["c_shells", "c_shells_v2", "c_dry", "c_tuft", "c_twigs"], "low": 0.28,
		"herds": [["crab", 6, 3]], "birds": 0, "air": ["moth", 10], "bed": WATER, "glint": Color(0.75, 0.95, 1.0, 0.3), "fish": true, "look": {"sun_col": Color(1.0, 0.97, 0.86)}},
	"jungle": {"name": "Jungle", "pal": {"ter_grass1": "#3a6b34", "ter_grass2": "#447a39", "ter_grass3": "#2d5830", "ter_tip": "#7fb04a", "ter_moss": "#4c7a36", "ter_dirt": "#5a4028", "ter_dirt2": "#46301f", "ter_flower": "#f06aa0", "leaf1": "#2f8038", "leaf2": "#1f6032", "leaf3": "#62b03e", "pine2": "#174a2a"},
		"trees": [["vx_fl_jungle", 5], ["vx_fl_palm", 2], ["vx_fl_bamboo", 3], ["vx_ter_tree_0_v3", 2]], "tree": 0.15,
		"under": [["broad", 5], ["broad_v2", 4], ["fern", 6], ["bloom", 1], ["log", 1]], "bush": 0.25, "cover": ["c_moss", "c_clover", "c_clover_v2", "c_litter", "c_buttons"], "low": 0.7,
		"herds": [["tapir", 3, 2], ["frog", 3, 3]], "birds": 1, "air": ["moth", 26], "bed": WATER, "fish": true, "look": {"haze": Color(0.62, 0.8, 0.7), "fog": Color(0.6, 0.78, 0.68, 0.75)}},
	"desert": {"name": "Desert", "pal": {"leaf1": "#5d8450", "leaf2": "#466a44", "leaf3": "#93a866"},
		"trees": [["vx_fl_cactus", 6], ["vx_fl_cactus_v2", 4], ["vx_fl_yucca", 2]], "tree": 0.035,
		"under": [["agave", 4], ["thorn", 3], ["tallgrass", 1]], "bush": 0.04, "cover": ["c_dry", "c_dry_v2", "c_twigs"], "low": 0.16,
		"herds": [["lizard", 7, 2], ["beetle", 2, 2]], "birds": -1, "air": []},
	"oasis": {"name": "Oasis", "pal": {"ter_sand": "#cdb47c", "leaf1": "#4c8a40", "leaf2": "#386c38", "leaf3": "#8cb450", "ter_flower": "#e8c85a"},
		"trees": [["vx_fl_palm", 5], ["vx_fl_palm_v2", 5], ["vx_fl_acacia", 1]], "tree": 0.075,
		"under": [["reeds", 3], ["agave", 3], ["tallgrass", 5], ["bloom", 2], ["broad", 1]], "bush": 0.12, "cover": ["c_tuft", "c_dry", "c_petals", "c_clover"], "low": 0.36,
		"herds": [["loper", 2, 4], ["lizard", 3, 1]], "birds": 1, "air": ["moth", 16], "bed": WATER, "glint": Color(0.75, 0.95, 1.0, 0.3), "fish": true},
	"badlands": {"name": "Badlands", "pal": {"ter_sand": "#b0653c", "ter_dirt": "#94492c", "ter_dirt2": "#743622", "ter_gravel": "#c08a60", "ter_path": "#b87a50", "leaf1": "#7d7c3c", "leaf2": "#5f6032", "leaf3": "#a89a4c", "ter_grass1": "#8a7038", "ter_grass3": "#705a30", "ter_tip": "#c8a458"},
		"trees": [["vx_fl_yucca", 5], ["vx_fl_dead", 3], ["vx_fl_cactus_v2", 2]], "tree": 0.03,
		"under": [["thorn", 5], ["tallgrass", 3], ["agave", 2]], "bush": 0.07, "cover": ["c_dry", "c_dry_v2", "c_twigs", "c_twigs_v2"], "low": 0.24,
		"herds": [["lizard", 5, 2], ["woolback", 1, 3]], "birds": 0, "air": [], "look": {"rock_tint": Color(1.35, 0.82, 0.6), "ranges": Color(0.62, 0.36, 0.24)}},
	"crags": {"name": "Bare crags", "style": "crags", "pal": {"ter_soil": "#3f3a3b", "ter_dust": "#bdb0a0", "ter_moss": "#747549", "ter_grass2": "#666f45", "ter_sand": "#8c8078", "ter_dirt": "#786e69", "ter_dirt2": "#625a58", "ter_gravel": "#a3968a", "ter_path": "#9a8e82", "leaf1": "#56693a", "leaf2": "#45562f", "leaf3": "#7f8c4c", "ter_grass1": "#5a6440", "ter_grass3": "#4e5838", "ter_tip": "#747549", "ter_flower": "#8d5a42"},
		"trees": [["vx_ter_tree_1_v2", 5], ["vx_ter_tree_0_v2", 3], ["vx_fl_dead", 1]], "tree": 0.045,
		"under": [["tallgrass", 2], ["heath", 3], ["stump", 1]], "bush": 0.03, "cover": ["c_dry", "c_twigs", "c_moss"], "low": 0.10,
		"herds": [["hopper_v2", 3, 2]], "birds": 0, "air": [], "bed": WATER, "look": {"rock_tint": Color(1.10, 1.10, 1.18), "ranges": Color(0.46, 0.43, 0.42)}},
	"ironwood": {"name": "Ironwood scrub", "pal": {"ter_sand": "#8c7a68", "ter_dirt": "#6e5a4c", "ter_dirt2": "#54443c", "ter_gravel": "#a09488", "leaf1": "#4e7c74", "leaf2": "#3c6260", "leaf3": "#86b0a0", "ter_flower": "#e09040"},
		"trees": [["vx_fl_ironwood", 6], ["vx_fl_dead", 1]], "tree": 0.08,
		"under": [["tubes_v2", 3], ["thorn", 3], ["agave", 2], ["lichen", 2]], "bush": 0.08, "cover": ["c_dry", "c_buttons", "c_twigs", "c_moss"], "low": 0.24,
		"herds": [["beetle", 6, 2]], "birds": -1, "air": ["moth_v2", 10]},
	"ashland": {"name": "Ash waste", "pal": {"ter_dust": "#837b76", "leaf1": "#7a3a24", "leaf2": "#54281e", "leaf3": "#d8702c", "ter_flower": "#ffae40"},
		"trees": [["vx_fl_ember", 5], ["vx_fl_dead", 3]], "tree": 0.04,
		"under": [["tubes_v2", 4], ["lichen", 2], ["thorn", 2]], "bush": 0.045, "cover": ["c_cinder", "c_cinder_v2", "c_twigs"], "low": 0.26,
		"herds": [["beetle", 5, 3], ["lizard", 2, 1]], "birds": -1, "air": []},
	"emberwood": {"name": "Emberwood", "pal": {"ter_basalt": "#4a3a36", "leaf1": "#b8482a", "leaf2": "#7e2e22", "leaf3": "#f08c34", "pine1": "#8a3424", "pine2": "#5a221c", "ter_flower": "#ffc050", "ter_tip": "#d88040"},
		"trees": [["vx_ter_tree_0_v2", 4], ["vx_fl_ember", 4], ["vx_ter_tree_1_v2", 3]], "tree": 0.1,
		"under": [["fern", 4], ["tubes_v2", 2], ["heath_v2", 3]], "bush": 0.11, "cover": ["c_cinder", "c_litter", "c_litter_v2", "c_buttons"], "low": 0.4,
		"herds": [["beetle", 4, 2], ["hopper", 2, 2]], "birds": 1, "air": ["moth", 14]},
	"fungal": {"name": "Fungal forest", "pal": {"ter_basalt": "#4c4452", "ter_dust": "#8a7c8c", "ter_gravel": "#6e6272", "leaf1": "#b0523e", "leaf2": "#7a3a48", "leaf3": "#d88a4c", "ter_flower": "#f0e0b8", "ter_moss": "#7c8a4a"},
		"trees": [["vx_fl_shroom", 5], ["vx_fl_shroom_v2", 5], ["vx_fl_spore", 2]], "tree": 0.1,
		"under": [["tubes", 4], ["fern", 2], ["lichen_v2", 3], ["log", 1]], "bush": 0.12, "cover": ["c_buttons", "c_buttons_v2", "c_moss", "c_moss_v2"], "low": 0.6,
		"herds": [["snail", 4, 2], ["frog", 2, 3]], "birds": -1, "air": ["moth_v2", 26], "bed": MURK, "glint": Color(0.6, 1.0, 0.4, 0.3)},
	"mire": {"name": "Toxic mire", "pal": {"ter_basalt": "#4a4e34", "ter_scorch": "#333824", "ter_dust": "#7e8250", "ter_gravel": "#666a44", "leaf1": "#8a9a2c", "leaf2": "#5e7026", "leaf3": "#c8cc4a", "ter_flower": "#d060c0", "pine1": "#56642a", "pine2": "#3e4a24"},
		"trees": [["vx_fl_spore", 6], ["vx_fl_willow", 2], ["vx_fl_dead", 2]], "tree": 0.075,
		"under": [["tubes", 5], ["reeds", 4], ["broad_v2", 2]], "bush": 0.13, "cover": ["c_moss", "c_buttons", "c_clover", "c_buttons_v2"], "low": 0.5,
		"herds": [["frog", 4, 3], ["beetle", 2, 2]], "birds": -1, "air": ["jelly", 7], "bed": [51, 87, 135, 0.09], "glint": Color(0.5, 1.0, 0.3, 0.4)},
	"snowfield": {"name": "Snowfield", "pal": {"ter_rego1": "#a9b6c4", "ter_dust": "#dfe8f0", "ter_rego2": "#c6d1dc", "leaf1": "#4c6a60", "leaf2": "#3a544e", "leaf3": "#a8c0c0"},
		"trees": [["vx_fl_snowpine", 3], ["vx_fl_snowpine_v2", 3], ["vx_fl_dead", 1]], "tree": 0.03,
		"under": [["heath_v2", 2], ["tallgrass", 1], ["lichen", 1]], "bush": 0.03, "cover": ["c_frost", "c_frost_v2", "c_twigs"], "low": 0.2,
		"herds": [["waddler", 3, 6], ["hopper_v2", 4, 2]], "birds": 0, "air": []},
	"taiga": {"name": "Taiga", "pal": {"ter_rego1": "#8f9ca6", "ter_dust": "#cfd9e0", "leaf1": "#4a6e50", "leaf2": "#365642", "leaf3": "#7a9a70", "ter_flower": "#b03a3a"},
		"trees": [["vx_fl_snowpine", 5], ["vx_fl_snowpine_v2", 5], ["vx_fl_birch", 1]], "tree": 0.16,
		"under": [["heath", 3], ["fern", 1], ["log", 1], ["stump", 1]], "bush": 0.06, "cover": ["c_frost", "c_frost_v2", "c_twigs", "c_moss"], "low": 0.32,
		"herds": [["antler", 3, 3], ["hopper_v2", 4, 2]], "birds": 0, "air": []},
	"tundra": {"name": "Tundra", "pal": {"ter_dust": "#9a8a5c", "ter_rego1": "#86744a", "ter_rego2": "#a89c80", "ter_rego3": "#c8c4b4", "ter_gravel": "#84705a", "leaf1": "#a04a2c", "leaf2": "#74382a", "leaf3": "#d08a3a", "pine1": "#8a4030", "pine2": "#5e3028", "ter_flower": "#e8c8e0", "ter_grass1": "#94803e", "ter_grass3": "#76683a", "ter_tip": "#cbb468", "ter_moss": "#80884a"},
		"trees": [["vx_ter_tree_1_v2", 2], ["vx_fl_dead", 1]], "tree": 0.02,
		"under": [["heath", 6], ["heath_v2", 6], ["tallgrass", 3], ["lichen", 3]], "bush": 0.2, "cover": ["c_moss", "c_moss_v2", "c_dry", "c_petals", "c_frost"], "low": 0.6,
		"herds": [["woolback", 3, 5], ["hopper_v2", 3, 2]], "birds": 0, "air": []},
	"crystal": {"name": "Crystal garden", "pal": {"ter_rego1": "#6f6a86", "ter_rego2": "#8d88a6", "ter_rego3": "#5a5474", "ter_dust": "#b4acd0", "leaf1": "#6a58a8", "leaf2": "#4c4488", "leaf3": "#7cc8d8"},
		"trees": [["vx_fl_crystal", 5], ["vx_fl_crystal_v2", 5]], "tree": 0.06,
		"under": [["shards", 6], ["lichen_v2", 3], ["tubes", 1]], "bush": 0.09, "cover": ["c_chips", "c_chips_v2"], "low": 0.24,
		"herds": [["snail", 6, 2]], "birds": -1, "air": ["moth_v2", 10]},
	"glowwild": {"name": "Glow forest", "pal": {"ter_rego1": "#4a3f66", "ter_rego2": "#584a78", "ter_rego3": "#3c3458", "ter_basalt": "#2c2640", "ter_dust": "#8a70b0", "leaf1": "#8a4cb8", "leaf2": "#5a3490", "leaf3": "#e070d0", "ter_flower": "#ff8ad8", "bark": "#4a3a68", "bark2": "#352a50", "pine2": "#3a2a6a", "pine1": "#5038a0", "ter_moss": "#6a50a0"},
		"trees": [["vx_fl_lumen", 6], ["vx_fl_shroom", 2], ["vx_fl_spore", 2]], "tree": 0.09,
		"under": [["fern", 5], ["tubes", 3], ["broad_v2", 3], ["bloom", 2]], "bush": 0.16, "cover": ["c_clover", "c_buttons", "c_moss", "c_petals"], "low": 0.55,
		"herds": [["snail", 3, 2], ["hopper", 3, 2]], "birds": -1, "air": ["jelly", 10], "bed": [53, 90, 135, 0.09], "glint": Color(0.4, 0.9, 1.0, 0.4)},
	"barrens": {"name": "Airless barrens", "pal": {"leaf1": "#8a8a58", "leaf2": "#6a6c4c", "leaf3": "#b8a860"},
		"trees": [], "tree": 0.0, "under": [["lichen", 5], ["lichen_v2", 5], ["tubes_v2", 1]], "bush": 0.022, "cover": ["c_moss"], "low": 0.02,
		"herds": [["beetle", 2, 2]], "birds": -1, "air": []},
	"hollows": {"name": "Lichen hollows", "pal": {"ter_rego2": "#7c7d6c", "ter_rego3": "#a4a48c", "leaf1": "#5a9a80", "leaf2": "#3e7064", "leaf3": "#a8d0a0"},
		"trees": [["vx_fl_crystal_v2", 1]], "tree": 0.008, "under": [["lichen", 5], ["lichen_v2", 5], ["tubes", 5]], "bush": 0.09, "cover": ["c_moss", "c_moss_v2", "c_buttons"], "low": 0.3,
		"herds": [["snail", 3, 2], ["beetle", 3, 2]], "birds": -1, "air": []},
}

const BY_TYPE := {
	"temperate": ["meadow", "woodland", "savanna", "marsh"], "ocean": ["beach", "jungle", "marsh"], "desert": ["desert", "oasis", "badlands"],
	"volcanic": ["ashland", "emberwood"], "toxic": ["fungal", "mire"], "metallic": ["ironwood", "badlands"], "frozen": ["taiga", "snowfield", "tundra"],
	"crystalline": ["crystal"], "anomalous": ["glowwild"], "magnetic": ["hollows", "barrens"], "rogue": ["barrens", "hollows"]}
const AIRLESS := ["barrens", "hollows"]
## Hand-placed sites (content.json) and the home capital keep their look.
const FIXED := {"greenfall": "meadow", "redcut": "savanna", "hollow_fall": "woodland", "drywell": "barrens", "glassfield": "hollows", "city_terra": "meadow", "choir_fall": "jungle",
	"jackdaw_landing": "ashland", "quittance": "badlands", "cold_shaft": "tundra", "stormbreak": "taiga", "high_den": "snowfield", "stillwater": "snowfield", "gravelock_ice": "snowfield", "singing_relay": "desert", "peg_nine": "meadow", "barrow_hill": "meadow", "old_stand": "woodland", "kettle": "crags",
	"barefoot_sands": "desert", "cold_road": "snowfield", "press_floor": "ironwood", "quiet_glass": "crystal",
	"long_bend": "meadow", "last_survey": "ashland", "tally_meadow": "glowwild"}

static var pals := {}

static func key_of(site: Dictionary) -> String:
	var k := str(site.get("key", ""))
	if FIXED.has(k):
		return FIXED[k]
	var lunar := str(site.get("biome", "")) == "lunar"
	var pool: Array = BY_TYPE.get(str(site.get("ptype", "")), AIRLESS if lunar else BY_TYPE.temperate)
	# the planet sets where in the list its sites start; each takes the next
	var slot := 2
	if bool(site.get("wild", false)):
		slot = 1 if k.ends_with("_1") else 0
	return str(pool[(hash(str(site.get("body", k))) + slot) % pool.size()])

static func of(site: Dictionary) -> Dictionary:
	return LANDS[key_of(site)]

static func title(site: Dictionary) -> String:
	return str(of(site).name)

## Full model name of a plant in the tables.
static func model(nm: String) -> String:
	return nm if nm.begins_with("vx_") else "vx_fl_" + nm

## One of a weighted table, u in 0..1.
static func pick(table: Array, u: float) -> Array:
	var sum := 0.0
	for e in table:
		sum += float(e[1])
	u *= sum
	for e in table:
		u -= float(e[1])
		if u < 0.0:
			return e
	return table[-1]

## The game's palette with this biome's colours in it.
static func palette(land: Dictionary) -> Texture2D:
	var base: Texture2D = load("res://assets/voxel/palette.png")
	if (land.pal as Dictionary).is_empty():
		return base
	if pals.has(land.name):
		return pals[land.name]
	var img := base.get_image()
	if img == null:
		return base                 # no renderer (tests)
	img = img.duplicate()
	for k in land.pal:
		img.set_pixel(int(ROW[k]), 0, Color(str(land.pal[k])))
	pals[land.name] = ImageTexture.create_from_image(img)
	return pals[land.name]

## Palette rows a biome may recolour (art/voxel/pipeline/voxlib.py).
const ROW := {"ter_grass1": 120, "ter_grass2": 121, "ter_grass3": 122, "ter_tip": 123, "ter_dirt": 124, "ter_dirt2": 125, "ter_gravel": 126, "ter_soil": 127,
	"ter_path": 131, "ter_rego1": 132, "ter_rego2": 133, "ter_rego3": 134, "ter_basalt": 135, "ter_dust": 136, "ter_scorch": 137, "ter_moss": 138, "ter_flower": 139,
	"ter_sand": 140, "bark": 141, "bark2": 142, "leaf1": 143, "leaf2": 144, "leaf3": 145, "pine1": 146, "pine2": 147}
