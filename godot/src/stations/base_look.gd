extends RefCounted
## Each base location's own character: which wall set its rooms are built
## from (art/voxel/pipeline/walls.py LOOKS), the tone of the plain white
## theme there, and the loose pieces that dress each room. No set mirrors
## itself: a corner never answers the corner opposite with the same piece.
##   yard   Kepler Yard and anywhere settled: brass, planting, star globes
##   ice    Glacier Drift and other ice worlds: heat pipes, frost, pines
##   forge  Ember Cut and clan country: riveted iron, gears, molten metal
##   den    Gallows Rock and lawless space: patched plates, music, loot
## Where a piece may go: against a wall, or in a group it belongs to (a seat
## has a table or a lamp by it and something to look at). Nothing stands on
## its own in the middle of a floor, and nothing from old Earth: it's a
## space station. The seating itself is in home_base.gd's build_* functions.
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
	"vx_at_chair_e": Vector2(24, 22), "vx_at_chair_w": Vector2(24, 22), "vx_at_chair_n": Vector2(22, 24),
	"vx_at_planter": Vector2(48, 12), "vx_at_ship_case": Vector2(22, 14), "vx_at_side": Vector2(12, 12),
	"vx_at_bookshelf": Vector2(48, 12), "vx_at_dining": Vector2(40, 34),
	"vx_int_planter_big": Vector2(30, 24),
	"vx_bh_globe": Vector2(24, 22), "vx_bh_drinks": Vector2(28, 16), "vx_bh_heater": Vector2(24, 22), "vx_bh_pine": Vector2(16, 14),
	"vx_bh_drone": Vector2(30, 22), "vx_bh_crucible": Vector2(36, 22), "vx_bh_gears": Vector2(32, 12),
	"vx_bh_sound": Vector2(40, 15), "vx_bh_game": Vector2(40, 34), "vx_bh_loot": Vector2(36, 26),
	"vx_bh_herbs": Vector2(32, 22), "vx_bh_trellis": Vector2(32, 14),
}
## The light a piece gives off: [colour, reach in tiles, strength].
const WARM := Color(1.0, 0.8, 0.52)
const GLOW := {
	"vx_at_lamp": [WARM, 2.1, 0.8], 
	"vx_at_side": [WARM, 2.0, 0.8],
	"vx_bh_heater": [Color(1.0, 0.6, 0.3), 2.6, 1.0], "vx_bh_crucible": [Color(1.0, 0.52, 0.22), 2.6, 1.0],
	"vx_bh_sound": [Color(0.72, 0.55, 1.0), 2.0, 0.6], "vx_bh_drone": [Color(0.45, 0.95, 0.9), 1.6, 0.5],
	"vx_bh_drinks": [WARM, 1.5, 0.5], "vx_bh_game": [Color(0.45, 0.95, 0.9), 1.8, 0.55], "vx_bh_globe": [Color(0.45, 0.85, 1.0), 1.8, 0.55],
	"vx_bh_herbs": [Color(0.7, 1.0, 0.65), 1.6, 0.45], "vx_bh_trellis": [Color(0.7, 1.0, 0.65), 1.6, 0.45],
	"vx_int_planter_big": [Color(0.7, 1.0, 0.65), 1.6, 0.45],
}

## look -> room -> [model, x, y] in room tiles; a negative x counts from the
## room's east side. Rooms keep their doorways clear (columns 3 to 6,
## 15 to 18 in the second square, rows 2 to 5 at the sides), and every room
## its decor spots (home.gd decor_spots). "beds" are the garden's four beds.
const ROOMS := {
	"yard": {
		"core": [["vx_at_plant", 1.1, 2.3], ["vx_bh_globe", 8.0, 6.8]],
		"workshop": [["vx_bh_drinks", 2.4, 0.6], ["vx_bh_drone", 2.2, 7.2]],
		"armoury": [["vx_at_plant", -0.45, 0.7], ["vx_at_tree", 2.6, 7.3]],
		"common": [["vx_at_tree", 0.5, 0.75], ["vx_at_plant", 21.6, 7.4]],
		"quarters": [["vx_at_plant", 0.6, 7.3]],
		"beds": ["vx_int_planter_big", "vx_bh_herbs", "vx_bh_trellis", "vx_int_planter_big"],
		"trophy": [["vx_at_plant", 9.5, 6.6]],
		"hire": [["vx_at_dining", 8.0, 3.8], ["vx_at_plant", 9.5, 6.6]],
		"obs": [["vx_at_plant", 1.6, 0.6], ["vx_bh_globe", 2.5, 0.7]],
	},
	"ice": {
		"core": [["vx_bh_pine", 8.9, 2.3], ["vx_bh_heater", 2.0, 6.8]],
		"workshop": [["vx_bh_drinks", 2.4, 0.6], ["vx_bh_heater", 2.2, 7.2]],
		"armoury": [["vx_at_plant", -0.45, 0.7], ["vx_bh_pine", 2.6, 7.4]],
		"common": [["vx_bh_pine", 0.5, 0.75], ["vx_bh_heater", 14.75, 7.2]],
		"quarters": [["vx_bh_pine", 0.6, 7.3]],
		"beds": ["vx_bh_trellis", "vx_int_planter_big", "vx_int_planter_big", "vx_bh_herbs"],
		"trophy": [["vx_bh_pine", 9.5, 6.6]],
		"hire": [["vx_at_dining", 8.0, 3.8], ["vx_bh_heater", 9.4, 6.5]],
		"obs": [["vx_bh_pine", 1.6, 0.6], ["vx_bh_heater", 2.5, 0.7]],
	},
	"forge": {
		"core": [["vx_at_plant", 1.1, 2.3], ["vx_bh_heater", 8.0, 6.8]],
		"workshop": [["vx_bh_gears", 2.4, 0.6], ["vx_bh_crucible", 2.2, 7.2]],
		"armoury": [["vx_at_plant", -0.45, 0.7], ["vx_bh_drone", 2.6, 7.2]],
		"common": [["vx_at_plant", 0.5, 0.75], ["vx_bh_heater", 14.75, 7.2]],
		"quarters": [["vx_at_plant", 0.6, 7.3]],
		"beds": ["vx_int_planter_big", "vx_int_planter_big", "vx_bh_herbs", "vx_bh_trellis"],
		"trophy": [["vx_at_plant", 9.5, 6.6]],
		"hire": [["vx_at_dining", 8.0, 3.8], ["vx_bh_heater", 9.4, 6.5]],
		"obs": [["vx_bh_gears", 2.0, 0.6]],
	},
	"den": {
		"core": [["vx_at_plant", 1.1, 2.3], ["vx_bh_globe", 8.0, 6.8]],
		"workshop": [["vx_bh_drone", 2.4, 0.8], ["vx_bh_loot", 2.2, 7.1]],
		"armoury": [["vx_at_plant", -0.45, 0.7], ["vx_bh_sound", 2.8, 7.4]],
		"common": [["vx_at_plant", 0.5, 0.75], ["vx_bh_globe", 21.6, 7.4]],
		"quarters": [["vx_at_plant", 0.6, 7.3]],
		"beds": ["vx_bh_herbs", "vx_bh_trellis", "vx_int_planter_big", "vx_int_planter_big"],
		"trophy": [["vx_at_plant", 9.5, 6.6]],
		"hire": [["vx_bh_game", 8.0, 3.8], ["vx_at_plant", 9.5, 6.6]],
		"obs": [["vx_at_plant", 0.5, 0.5], ["vx_bh_sound", 1.9, 0.6]],
	},
}

## The look that goes with planet wi (your home base can wear another, bought
## at its planner: home.gd STYLES): the four named locations each have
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
