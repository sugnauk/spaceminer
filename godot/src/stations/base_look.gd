extends RefCounted
## Each base location's own character: which wall set its rooms are built
## from (art/voxel/pipeline/walls.py LOOKS), the tone of the plain white
## theme there, and the loose pieces that dress each room. No set mirrors
## itself: a corner never answers the corner opposite with the same piece.
##   yard   Kepler Yard and anywhere settled: brass, planting, star charts
##   ice    Glacier Drift and other ice worlds: heat pipes, frost, pines
##   forge  Ember Cut and clan country: riveted iron, gears, fire
##   den    Gallows Rock and lawless space: patched plates, neon, bottles
## home_base.gd reads it; the player's own decor and paint still sit on top.

const BY_SYSTEM := {0: "yard", 2: "ice", 1: "forge", 20: "den"}      # base.gd OPTIONS
const TONE := {                     # over the default "atelier" theme only: a paint you chose stays as it is
	"ice": {"wall": "#e2edf4", "floor": "#b2c2cd"},
	"forge": {"wall": "#dcbb9c", "floor": "#a88a73"},
	"den": {"wall": "#a89d9e", "floor": "#867c84"},
}
## The timber of the living wing: pale birch, scorched oak, grey driftwood.
const TIMBER := {"yard": Color(1, 1, 1), "ice": Color("#e6d3b8"), "forge": Color("#8a4a34"), "den": Color("#9a8f86")}

## Floor space a piece takes, in world units.
const FOOT := {
	"vx_at_plant": Vector2(16, 14), "vx_at_tree": Vector2(20, 14), "vx_at_lamp": Vector2(10, 8),
	"vx_at_chair_e": Vector2(24, 22), "vx_at_chair_w": Vector2(24, 22), "vx_at_beanbag": Vector2(28, 18),
	"vx_at_planter": Vector2(48, 12), "vx_at_guitar": Vector2(10, 8), "vx_at_ship_case": Vector2(22, 14),
	"vx_at_bookshelf": Vector2(48, 12), "vx_at_aquarium": Vector2(48, 14), "vx_at_dining": Vector2(40, 34),
	"vx_int_planter_big": Vector2(30, 24),
	"vx_bh_orrery": Vector2(32, 24), "vx_bh_coffee": Vector2(34, 16),
	"vx_bh_stove": Vector2(28, 20), "vx_bh_pine": Vector2(16, 14), "vx_bh_skis": Vector2(32, 12),
	"vx_bh_anvil": Vector2(30, 18), "vx_bh_crucible": Vector2(36, 22), "vx_bh_gears": Vector2(32, 12),
	"vx_bh_jukebox": Vector2(26, 16), "vx_bh_cards": Vector2(40, 32), "vx_bh_loot": Vector2(36, 26), "vx_bh_neon": Vector2(34, 12),
	"vx_bh_herbs": Vector2(32, 22), "vx_bh_trellis": Vector2(32, 14),
}
## The light a piece gives off: [colour, reach in tiles, strength].
const WARM := Color(1.0, 0.8, 0.52)
const GLOW := {
	"vx_at_lamp": [WARM, 2.1, 0.8], "vx_at_aquarium": [Color(0.45, 0.8, 1.0), 1.8, 0.5],
	"vx_bh_stove": [Color(1.0, 0.6, 0.3), 2.6, 1.0], "vx_bh_crucible": [Color(1.0, 0.52, 0.22), 2.6, 1.0],
	"vx_bh_jukebox": [Color(1.0, 0.6, 0.45), 2.0, 0.7], "vx_bh_neon": [Color(1.0, 0.42, 0.38), 2.0, 0.6],
	"vx_bh_coffee": [WARM, 1.5, 0.5], "vx_bh_cards": [WARM, 2.0, 0.7], "vx_bh_orrery": [WARM, 1.6, 0.5],
	"vx_bh_herbs": [Color(0.7, 1.0, 0.65), 1.6, 0.45], "vx_bh_trellis": [Color(0.7, 1.0, 0.65), 1.6, 0.45],
	"vx_int_planter_big": [Color(0.7, 1.0, 0.65), 1.6, 0.45],
}

## look -> room -> [model, x, y] in room tiles; a negative x counts from the
## room's east side. South rooms keep columns 3 to 6 clear, and every room
## its decor spots (home.gd decor_spots). "beds" are the garden's four beds.
const ROOMS := {
	"yard": {
		"core": [["vx_at_plant", 1.1, 2.3], ["vx_at_chair_e", 1.6, 6.0], ["vx_at_lamp", 2.6, 6.9], ["vx_bh_orrery", 7.9, 6.7]],
		"workshop": [["vx_bh_coffee", 2.4, 0.7], ["vx_at_tree", 1.9, 6.4], ["vx_at_lamp", 13.2, 6.9], ["vx_at_chair_w", 14.4, 6.2]],
		"armoury": [["vx_at_plant", -5.6, 0.7], ["vx_bh_orrery", 2.4, 6.4], ["vx_at_chair_w", -2.6, 6.3], ["vx_at_lamp", -4.0, 7.0]],
		"quarters": [["vx_at_guitar", 11.0, 0.6], ["vx_at_plant", 2.4, 7.3]],
		"beds": ["vx_int_planter_big", "vx_bh_herbs", "vx_bh_trellis", "vx_int_planter_big"],
		"trophy": [["vx_at_guitar", 7.3, 6.9], ["vx_at_plant", 9.6, 6.5]],
		"hire": [["vx_at_dining", 8.0, 4.0], ["vx_at_beanbag", 8.0, 6.0], ["vx_at_lamp", 9.4, 6.9]],
		"obs": [["vx_at_chair_e", 0.7, 2.9], ["vx_at_plant", 1.8, 0.6], ["vx_at_lamp", 8.8, 6.9], ["vx_at_beanbag", 1.5, 6.8]],
	},
	"ice": {
		"core": [["vx_bh_pine", 8.9, 2.3], ["vx_bh_stove", 2.2, 6.7], ["vx_at_chair_w", 8.4, 6.0]],
		"workshop": [["vx_bh_skis", 2.4, 0.6], ["vx_bh_stove", 1.9, 6.4], ["vx_at_chair_e", 13.6, 6.4], ["vx_bh_pine", -3.0, 6.8]],
		"armoury": [["vx_at_plant", -5.6, 0.7], ["vx_at_beanbag", 2.4, 6.5], ["vx_at_chair_w", -2.6, 6.4], ["vx_at_lamp", -4.0, 7.0]],
		"quarters": [["vx_at_guitar", 11.0, 0.6], ["vx_bh_pine", 2.4, 7.2]],
		"beds": ["vx_bh_trellis", "vx_int_planter_big", "vx_int_planter_big", "vx_bh_herbs"],
		"trophy": [["vx_bh_pine", 7.3, 6.9], ["vx_at_lamp", 9.6, 6.5]],
		"hire": [["vx_at_dining", 8.0, 4.0], ["vx_bh_stove", 8.4, 6.6]],
		"obs": [["vx_at_beanbag", 0.8, 4.0], ["vx_bh_pine", 7.6, 0.6], ["vx_bh_stove", 1.7, 6.8]],
	},
	"forge": {
		"core": [["vx_at_lamp", 1.1, 2.3], ["vx_at_chair_e", 1.6, 6.0], ["vx_bh_crucible", 7.8, 6.7]],
		"workshop": [["vx_bh_gears", 2.4, 0.6], ["vx_bh_anvil", 2.1, 6.4], ["vx_bh_crucible", 14.0, 6.4], ["vx_at_lamp", -3.0, 6.8]],
		"armoury": [["vx_at_ship_case", -5.6, 0.7], ["vx_at_beanbag", 2.4, 6.4], ["vx_at_chair_w", -2.6, 6.3], ["vx_at_lamp", -4.0, 7.0]],
		"quarters": [["vx_at_lamp", 2.4, 7.3], ["vx_at_guitar", 11.0, 0.6]],
		"beds": ["vx_int_planter_big", "vx_int_planter_big", "vx_bh_herbs", "vx_bh_trellis"],
		"trophy": [["vx_bh_anvil", 7.4, 6.6]],
		"hire": [["vx_at_dining", 8.0, 4.0], ["vx_bh_crucible", 8.2, 6.5]],
		"obs": [["vx_at_chair_e", 0.7, 2.9], ["vx_bh_gears", 7.6, 0.6], ["vx_at_lamp", 1.5, 6.8]],
	},
	"den": {
		"core": [["vx_bh_jukebox", 8.0, 6.8], ["vx_bh_cards", 2.3, 6.7], ["vx_at_plant", 1.1, 2.3]],
		"workshop": [["vx_bh_neon", 2.4, 0.6], ["vx_bh_loot", 2.0, 6.3], ["vx_at_chair_w", 14.4, 6.2], ["vx_at_lamp", 13.0, 6.9]],
		"armoury": [["vx_at_plant", -5.6, 0.7], ["vx_bh_jukebox", 2.4, 6.3], ["vx_at_chair_w", -2.6, 6.3], ["vx_at_lamp", -4.0, 7.0]],
		"quarters": [["vx_bh_loot", 2.0, 7.0], ["vx_at_guitar", 11.0, 0.6]],
		"beds": ["vx_bh_herbs", "vx_bh_trellis", "vx_int_planter_big", "vx_int_planter_big"],
		"trophy": [["vx_bh_jukebox", 7.0, 6.9], ["vx_at_plant", 9.6, 6.5]],
		"hire": [["vx_bh_cards", 8.0, 4.0], ["vx_bh_loot", 8.2, 6.6]],
		"obs": [["vx_at_chair_e", 0.7, 5.1], ["vx_bh_neon", 7.6, 0.6], ["vx_at_plant", 1.8, 0.6], ["vx_at_lamp", 8.8, 6.9]],
	},
}

## The look of a base on planet wi: the four starting locations each have
## their own, anywhere else goes by who and what is there.
static func key_for(g, wi: int) -> String:
	if wi < 0 or wi >= g.db.planets.size():
		return "yard"
	var si: int = g.db.system_of(wi)
	if BY_SYSTEM.has(si):
		return BY_SYSTEM[si]
	if g.get("galaxy") != null and str(g.galaxy.sovereign(si)) == "rust":
		return "forge"
	if g.universe.security(si) == "outer":
		return "den"
	return "ice" if str(g.db.planets[wi].get("type", "")) == "ice" else "yard"

## The name of wall piece nm ("vx_bw_wall", _low, _side) in a look.
static func wall(look: String, nm: String) -> String:
	return nm if look == "yard" else nm.replace("vx_bw_", "vx_bw_%s_" % look)

## What stands along a tall back wall: the Yard's planting, or this look's own.
static func trough(look: String, nm: String) -> String:
	return nm if look == "yard" else "vx_bw_%s_trough" % look

static func pieces(look: String, room: String) -> Array:
	return ROOMS.get(look, ROOMS.yard).get(room, [])
