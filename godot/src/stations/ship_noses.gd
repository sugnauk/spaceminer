extends RefCounted
## What stands between the cockpit's screens and the front of the hull, one a
## ship (art/voxel/pipeline/ship_noses.py, vx_sn_<ship> and its two sides of
## the bridge, _w and _e). A hull without a row here keeps its maker's glazed
## nose (ship_cabin.py).
##
## Places are in tiles, x from the ship's centre line, y from the front of the
## deck; rows under 0 lie ahead of it, inside the hull.
##  front   the row the nose starts at (the .py reads it too)
##  w       how far either side of the centre the hull is opened over it, at
##          its after end and at its front
##  glass   a bay of glass, built on ahead of the hull: none of the hull's own
##          side is left standing round it
##  sides   false where the sides of the bridge have no room for the two pieces
##  lights  [x, y, reach, colour, strength]

const T := 24.0
const FORE := 2.0                # rows of nose: the screens stand at the after end
const SIDE_ROWS := 2.3           # and the pieces down the sides of the bridge, from SIDE_Y
const SIDE_Y := 2.35
const WIDEST := 4.6              # half the widest nose
const WARM := Color(1.0, 0.76, 0.48)
const LAMP := Color(1.0, 0.86, 0.68)
const SKY := Color(0.6, 0.85, 1.0)
const CYAN := Color(0.35, 0.85, 1.0)
const RED := Color(1.0, 0.28, 0.16)
const VIOLET := Color(0.72, 0.42, 1.0)
const PINK := Color(1.0, 0.35, 0.68)
const GREEN := Color(0.5, 1.0, 0.55)
const FIRE := Color(1.0, 0.55, 0.2)

const NOSES := {
	"seeker": {"front": -6.6, "w": [3.4, 2.2],
		"lights": [[0.0, -7.6, 2.6, SKY, 0.6], [0.0, -5.0, 2.0, SKY, 0.8], [-1.5, -2.6, 2.2, SKY, 0.9], [1.5, -2.6, 2.2, LAMP, 0.9], [0.0, -1.2, 2.2, LAMP, 0.8], [-1.6, 0.3, 2.0, LAMP, 0.9], [1.7, 0.3, 2.0, WARM, 1.0], [0.0, 1.0, 1.6, CYAN, 1.0]]},
	"broadsword": {"front": -5.2, "w": [2.2, 0.95],
		"lights": [[0.0, -6.2, 2.6, LAMP, 0.7], [0.0, -3.6, 1.8, RED, 0.8], [-1.5, -1.8, 1.6, LAMP, 0.8], [1.5, -1.8, 1.6, LAMP, 0.8], [0.0, -2.0, 1.8, FIRE, 0.9], [-1.1, -0.2, 1.8, LAMP, 0.9], [1.1, -0.2, 1.8, LAMP, 0.9], [0.0, 1.0, 2.2, WARM, 1.0]]},
	"nightjar": {"front": -4.6, "w": [5.4, 2.0],
		"lights": [[0.0, -2.6, 2.4, VIOLET, 1.0], [-1.7, -0.9, 2.0, VIOLET, 0.7], [1.7, -0.9, 2.0, VIOLET, 0.7], [0.0, 0.3, 1.9, FIRE, 1.0], [-2.4, 0.9, 2.0, LAMP, 0.9], [2.4, 0.9, 2.0, LAMP, 0.9], [0.0, 1.4, 1.7, PINK, 0.9]]},
	"nomad": {"front": -0.75, "w": [5.0, 5.0], "glass": true,
		"lights": [[-3.2, 0.7, 2.2, WARM, 1.0], [3.2, 0.7, 2.2, WARM, 1.0], [0.0, 0.1, 2.4, LAMP, 1.0], [-1.7, 0.2, 1.8, SKY, 0.7], [1.7, 0.2, 1.8, SKY, 0.7]]},
	"halberd": {"front": -6.4, "w": [6.0, 2.6], "sides": false,
		"lights": [[0.0, -4.4, 2.4, RED, 0.7], [-1.4, -2.6, 2.2, LAMP, 0.8], [1.4, -2.6, 2.2, LAMP, 0.8], [-1.6, 0.0, 2.4, LAMP, 1.0], [1.6, 0.0, 2.4, LAMP, 1.0], [0.0, 1.2, 2.0, WARM, 0.8]]},
	"lancer": {"front": -4.0, "w": [2.6, 1.3],
		"lights": [[0.0, -2.6, 2.0, RED, 0.8], [0.0, -0.8, 2.0, LAMP, 1.0], [-1.0, 0.8, 1.8, LAMP, 0.9], [1.0, 0.8, 1.8, WARM, 1.0]]},
	"heron": {"front": -4.0, "w": [2.9, 2.9],
		"lights": [[-1.7, -3.2, 2.0, WARM, 1.0], [1.7, -3.2, 2.0, WARM, 1.0], [0.0, -1.4, 2.6, LAMP, 1.0], [-1.6, 0.9, 2.0, WARM, 0.9], [1.6, 0.9, 2.0, WARM, 0.9]]},
	"blackcap": {"front": -4.2, "w": [2.4, 1.1],
		"lights": [[0.0, -3.2, 1.8, RED, 0.9], [0.0, -1.4, 2.2, RED, 1.0], [0.0, 0.7, 2.0, WARM, 0.9], [-1.3, 1.0, 1.6, RED, 1.0], [1.3, 1.0, 1.6, RED, 1.0]]},
	"hawkmoth": {"front": -4.4, "w": [3.2, 1.7],
		"lights": [[0.0, -2.0, 2.6, LAMP, 1.0], [-1.4, -3.0, 1.8, VIOLET, 0.8], [1.4, -3.0, 1.8, VIOLET, 0.8], [-1.6, -0.1, 2.2, VIOLET, 0.9], [1.6, -0.1, 2.2, SKY, 0.8], [0.0, 1.0, 1.8, LAMP, 0.7]]},
	"duskwing": {"front": -6.2, "w": [2.3, 1.4],
		"lights": [[0.0, -4.6, 2.2, WARM, 0.8], [0.0, -2.6, 2.4, WARM, 1.0], [-1.3, -0.2, 2.0, VIOLET, 1.0], [1.3, -0.2, 2.0, VIOLET, 1.0], [0.0, 1.2, 2.0, WARM, 0.8]]},
	"strix": {"front": -4.8, "w": [2.6, 1.2],
		"lights": [[0.0, -3.4, 2.2, VIOLET, 0.7], [0.0, -1.6, 2.4, LAMP, 1.0], [0.0, 0.2, 2.4, LAMP, 1.1], [-1.4, 1.2, 1.7, LAMP, 0.9], [1.4, 1.2, 1.7, LAMP, 0.9]]},
	"ghostrunner": {"front": -3.2, "w": [2.9, 1.6],
		"lights": [[0.0, -2.2, 2.0, Color(1.0, 0.82, 0.4), 1.2], [-1.5, -0.4, 1.9, WARM, 0.9], [1.5, -0.2, 1.9, VIOLET, 0.9], [0.0, 0.6, 2.0, WARM, 0.8]]},
	"eclipse": {"front": -5.0, "w": [3.8, 1.4],
		"lights": [[0.0, -3.4, 2.0, SKY, 0.9], [-1.4, -1.8, 2.0, SKY, 1.0], [1.4, -1.8, 2.0, SKY, 1.0], [0.0, -0.3, 2.0, SKY, 0.9], [-2.2, 1.0, 1.8, VIOLET, 0.9], [2.2, 1.0, 1.8, SKY, 0.8]]},
	"trawler": {"front": -2.2, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -1.2, 2.0, LAMP, 0.9], [-1.5, -0.3, 2.0, WARM, 1.0], [1.5, -0.1, 2.0, WARM, 1.0], [0.0, 0.6, 2.2, WARM, 0.8]]},
	"castellan": {"front": -2.6, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.5, 2.6, WARM, 1.1], [-1.7, 0.4, 1.8, WARM, 0.9], [1.7, 0.4, 1.8, WARM, 0.9], [0.0, -1.7, 1.8, SKY, 0.6]]},
	"consul": {"front": -2.4, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.3, 2.2, WARM, 1.1], [-1.4, 0.1, 1.9, WARM, 0.9], [1.4, 0.1, 1.9, WARM, 0.9], [0.0, -1.4, 1.8, LAMP, 0.7]]},
	"kingfisher": {"front": -2.6, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -1.0, 2.2, LAMP, 1.0], [0.0, 0.4, 2.2, LAMP, 1.0], [-1.6, -0.2, 1.8, SKY, 0.9], [1.6, -0.2, 1.8, SKY, 0.9]]},
	"floe": {"front": -2.3, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.4, 2.2, SKY, 0.9], [-1.9, 0.6, 2.0, LAMP, 1.0], [1.9, 0.5, 2.0, LAMP, 1.0], [0.0, -1.5, 1.8, SKY, 0.6]]},
	"aurelia": {"front": -2.3, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.4, 2.4, WARM, 1.1], [-1.6, 0.4, 1.8, LAMP, 0.9], [1.6, 0.4, 1.8, LAMP, 0.9], [0.0, -1.4, 1.8, LAMP, 0.8]]},
	"bullock": {"front": -2.2, "w": [3.0, 3.0], "glass": true,
		"lights": [[-0.45, 0.2, 2.0, FIRE, 1.2], [0.9, -0.6, 1.9, LAMP, 0.9], [-1.7, 0.7, 1.7, WARM, 0.9], [1.7, 0.7, 1.7, WARM, 0.9]]},
	"percheron": {"front": -2.3, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.4, 2.2, WARM, 1.1], [-1.5, -0.4, 1.9, WARM, 0.9], [1.5, -0.4, 1.9, WARM, 0.9], [0.95, 0.75, 1.7, FIRE, 1.0]]},
	"mattock": {"front": -2.3, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.6, 2.4, WARM, 1.1], [-1.4, -0.4, 1.9, LAMP, 1.0], [1.4, -0.2, 1.9, LAMP, 1.0], [0.0, 0.7, 2.0, WARM, 0.8]]},
	"cataphract": {"front": -2.4, "w": [2.0, 2.0], "sides": false, "glass": true,
		"lights": [[0.0, -0.8, 2.2, WARM, 1.0], [-0.8, 0.5, 1.7, LAMP, 0.9], [0.8, 0.5, 1.7, LAMP, 0.9]]},
	"chamberlain": {"front": -2.3, "w": [4.0, 4.0], "glass": true,
		"lights": [[0.0, -0.4, 2.4, LAMP, 1.1], [-2.8, 0.1, 2.2, WARM, 0.9], [2.8, 0.1, 2.2, WARM, 0.9], [-1.4, -1.0, 1.8, LAMP, 0.8], [1.4, -1.0, 1.8, LAMP, 0.8]]},
	"lifeline": {"front": -2.4, "w": [4.0, 4.0], "glass": true,
		"lights": [[0.0, -0.9, 2.4, GREEN, 0.9], [-2.8, 0.1, 2.3, GREEN, 0.9], [2.8, 0.1, 2.3, GREEN, 0.9], [-1.5, -0.6, 2.0, GREEN, 0.8], [1.5, -0.6, 2.0, GREEN, 0.8], [0.0, 0.5, 2.2, LAMP, 0.8]]},
	"wraith": {"front": -2.0, "w": [4.0, 4.0], "glass": true,
		"lights": [[-3.3, -0.2, 2.4, LAMP, 1.0], [3.3, -0.2, 2.4, LAMP, 1.0], [0.0, 0.0, 2.4, VIOLET, 0.8], [-1.5, 0.2, 2.0, SKY, 0.6], [1.5, 0.2, 2.0, SKY, 0.6]]},
	"quarryman": {"front": -2.4, "w": [4.0, 4.0], "glass": true,
		"lights": [[0.0, -0.4, 2.4, LAMP, 1.0], [-2.5, 0.1, 2.4, WARM, 1.0], [2.5, 0.1, 2.4, WARM, 1.0], [0.0, -1.5, 2.0, SKY, 0.6]]},
	"packhorse": {"front": -2.2, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.6, WARM, 1.0], [-2.6, -0.1, 2.5, WARM, 1.0], [2.6, -0.1, 2.5, WARM, 1.0], [0.95, 0.3, 1.6, RED, 0.7], [-0.95, 0.3, 1.6, RED, 0.7]]},
	"lodestar": {"front": -2.6, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.6, LAMP, 1.1], [-1.8, -0.3, 2.2, LAMP, 0.8], [1.8, -0.3, 2.2, LAMP, 0.8], [-2.8, 0.7, 2.2, WARM, 0.9], [2.8, 0.7, 2.2, WARM, 0.9]]},
	"scrapjaw": {"front": -2.2, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.2, 2.2, PINK, 1.0], [-3.2, 0.5, 2.0, FIRE, 0.9], [3.2, 0.5, 2.0, GREEN, 0.7], [-1.5, -0.4, 2.2, WARM, 0.9], [1.6, -0.4, 2.2, WARM, 0.9]]},
	"mule": {"front": -2.0, "w": [2.6, 1.6],
		"lights": [[0.0, -0.8, 2.0, LAMP, 0.9], [0.0, 0.5, 2.2, WARM, 1.1], [-1.4, 1.1, 1.7, WARM, 0.8], [1.4, 1.1, 1.7, WARM, 0.8]]},
	"talon": {"front": -2.6, "w": [1.95, 0.9],
		"lights": [[0.0, -1.2, 2.0, LAMP, 1.0], [0.0, 0.3, 2.4, WARM, 1.1], [-1.4, 0.6, 1.8, LAMP, 0.7], [1.4, 0.6, 1.8, LAMP, 0.7]]},
	"vesper": {"front": -3.6, "w": [2.0, 0.6],
		"lights": [[0.0, -1.0, 2.2, SKY, 0.9], [0.0, -0.2, 1.7, VIOLET, 0.8], [0.0, 0.7, 2.0, LAMP, 0.8], [0.0, -2.4, 1.8, VIOLET, 0.7]]},
	"outrider": {"front": -2.0, "w": [2.0, 0.9],
		"lights": [[-0.7, -0.5, 1.9, SKY, 1.1], [0.7, -0.5, 1.9, RED, 1.1], [0.0, 0.8, 2.0, LAMP, 0.9]]},
	"prospector": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, WARM, 1.1], [0.0, -1.3, 1.6, WARM, 0.6], [0.0, 0.7, 1.9, WARM, 0.8]]},
	"cutter": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, LAMP, 1.1], [0.0, -1.3, 1.6, WARM, 0.6], [0.0, 0.7, 1.9, LAMP, 0.8]]},
	"sparrow": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, WARM, 1.1], [0.0, -1.3, 1.6, SKY, 0.6], [0.0, 0.7, 1.9, WARM, 0.8]]},
	"pilgrim": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, WARM, 1.1], [0.0, -1.3, 1.6, FIRE, 0.6], [0.0, 0.7, 1.9, WARM, 0.8]]},
	"kestrel": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, LAMP, 1.1], [0.0, -1.3, 1.6, RED, 0.6], [0.0, 0.7, 1.9, LAMP, 0.8]]},
	"hound": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, GREEN, 1.1], [0.0, -1.3, 1.6, RED, 0.6], [0.0, 0.7, 1.9, GREEN, 0.8]]},
	"swift": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, LAMP, 1.1], [0.0, -1.3, 1.6, SKY, 0.6], [0.0, 0.7, 1.9, LAMP, 0.8]]},
	"gemini": {"front": -2.1, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.5, 2.4, LAMP, 1.1], [-1.5, 0.2, 1.9, WARM, 0.8], [1.5, 0.2, 1.9, WARM, 0.8], [0.0, 0.8, 1.8, WARM, 0.7]]},
	"skiff": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, WARM, 1.1], [0.0, -1.3, 1.6, LAMP, 0.6], [0.0, 0.7, 1.9, WARM, 0.8]]},
	"barnacle": {"front": -2.1, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.5, 2.4, LAMP, 1.1], [-1.5, 0.2, 1.9, LAMP, 0.8], [1.5, 0.2, 1.9, LAMP, 0.8], [0.0, 0.8, 1.8, WARM, 0.7]]},
	"gaff": {"front": -2.1, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.5, 2.4, WARM, 1.1], [-1.5, 0.2, 1.9, FIRE, 0.8], [1.5, 0.2, 1.9, FIRE, 0.8], [0.0, 0.8, 1.8, WARM, 0.7]]},
	"tusker": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, WARM, 1.1], [0.0, -1.3, 1.6, RED, 0.6], [0.0, 0.7, 1.9, WARM, 0.8]]},
	"stiletto": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, LAMP, 1.1], [0.0, -1.3, 1.6, WARM, 0.6], [0.0, 0.7, 1.9, LAMP, 0.8]]},
	"partisan": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, SKY, 1.1], [0.0, -1.3, 1.6, WARM, 0.6], [0.0, 0.7, 1.9, SKY, 0.8]]},
	"halyard": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, WARM, 1.1], [0.0, -1.3, 1.6, LAMP, 0.6], [0.0, 0.7, 1.9, WARM, 0.8]]},
	"cruiser": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, SKY, 1.1], [0.0, -1.3, 1.6, LAMP, 0.6], [0.0, 0.7, 1.9, LAMP, 0.8]]},
	"petrel": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, LAMP, 1.1], [0.0, -1.3, 1.6, WARM, 0.6], [0.0, 0.7, 1.9, LAMP, 0.8]]},
	"tern": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, LAMP, 1.1], [0.0, -1.3, 1.6, PINK, 0.6], [0.0, 0.7, 1.9, LAMP, 0.8]]},
	"starling": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, LAMP, 1.0], [0.0, -1.3, 1.6, FIRE, 0.8], [0.0, 0.7, 1.9, VIOLET, 0.8]]},
	"flint": {"front": -2.1, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.5, 2.4, LAMP, 1.1], [-1.5, 0.2, 1.9, VIOLET, 0.8], [1.5, 0.2, 1.9, VIOLET, 0.8], [0.0, 0.8, 1.8, LAMP, 0.7]]},
	"badger": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, WARM, 1.1], [0.0, -1.3, 1.6, FIRE, 0.6], [0.0, 0.7, 1.9, WARM, 0.8]]},
	"drover": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, WARM, 1.1], [0.0, -1.3, 1.6, LAMP, 0.6], [0.0, 0.7, 1.9, WARM, 0.8]]},
	"limpet": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, WARM, 1.1], [0.0, -1.3, 1.6, LAMP, 0.6], [0.0, 0.7, 1.9, WARM, 0.8]]},
	"cuttle": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, LAMP, 1.1], [0.0, -1.3, 1.6, PINK, 0.6], [0.0, 0.7, 1.9, LAMP, 0.8]]},
	"mistral": {"front": -2.0, "w": [2.0, 2.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.5, 2.2, WARM, 1.1], [0.0, -1.3, 1.6, FIRE, 0.6], [0.0, 0.7, 1.9, WARM, 0.8]]},
	"dreadminer": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.6, -0.3, 2.6, LAMP, 0.9], [2.6, -0.3, 2.6, LAMP, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"forge": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, FIRE, 0.9], [2.6, -0.3, 2.6, FIRE, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"tender": {"front": -2.3, "w": [5.0, 5.0], "glass": true, "sides": false,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.6, -0.3, 2.6, LAMP, 0.9], [2.6, -0.3, 2.6, LAMP, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"harrow": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, WARM, 0.9], [2.6, -0.3, 2.6, WARM, 0.9], [0.0, -1.7, 1.8, RED, 0.6]]},
	"stevedore": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, WARM, 0.9], [2.6, -0.3, 2.6, WARM, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"sojourn": {"front": -2.3, "w": [4.0, 4.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.0, -0.3, 2.2, WARM, 0.9], [2.0, -0.3, 2.2, WARM, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"dray": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, WARM, 0.9], [2.6, -0.3, 2.6, WARM, 0.9], [-1.5, -1.4, 2.0, LAMP, 1.1], [1.5, -1.4, 2.0, LAMP, 1.1]]},
	"teamster": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, LAMP, 0.9], [2.6, -0.3, 2.6, LAMP, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"dredger": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.6, -0.3, 2.6, WARM, 0.9], [2.6, -0.3, 2.6, WARM, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"capstan": {"front": -2.3, "w": [4.0, 4.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.0, -0.3, 2.2, WARM, 0.9], [2.0, -0.3, 2.2, WARM, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"dragline": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, WARM, 0.9], [2.6, -0.3, 2.6, WARM, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"cauldron": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.6, -0.3, 2.6, FIRE, 0.9], [2.6, -0.3, 2.6, FIRE, 0.9], [0.0, -1.5, 1.8, FIRE, 0.9]]},
	"leviathan": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, SKY, 0.9], [2.6, -0.3, 2.6, SKY, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"bastion": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.6, -0.3, 2.6, FIRE, 0.9], [2.6, -0.3, 2.6, FIRE, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"monarch": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, WARM, 0.9], [2.6, -0.3, 2.6, WARM, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"worldbreaker": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.6, -0.3, 2.6, LAMP, 0.9], [2.6, -0.3, 2.6, LAMP, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"derrick": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.6, -0.3, 2.6, FIRE, 0.9], [2.6, -0.3, 2.6, FIRE, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"clydesdale": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, LAMP, 0.9], [2.6, -0.3, 2.6, LAMP, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"albatross": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, WARM, 0.9], [2.6, -0.3, 2.6, WARM, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"condor": {"front": -2.3, "w": [4.0, 4.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.0, -0.3, 2.2, LAMP, 0.9], [2.0, -0.3, 2.2, LAMP, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"seneschal": {"front": -2.3, "w": [4.0, 4.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.0, -0.3, 2.2, LAMP, 0.9], [2.0, -0.3, 2.2, LAMP, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"palatine": {"front": -2.3, "w": [4.0, 4.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.0, -0.3, 2.2, WARM, 0.9], [2.0, -0.3, 2.2, WARM, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"paragon": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, WARM, 0.9], [2.6, -0.3, 2.6, WARM, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"warhammer": {"front": -2.3, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-1.4, -0.3, 2.2, FIRE, 0.9], [1.4, -0.3, 2.2, FIRE, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"bombard": {"front": -2.3, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-1.4, -0.3, 2.2, LAMP, 0.9], [1.4, -0.3, 2.2, LAMP, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"poleaxe": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, WARM, 0.9], [2.6, -0.3, 2.6, WARM, 0.9], [0.0, -1.7, 1.8, FIRE, 0.9]]},
	"culverin": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-2.6, -0.3, 2.6, WARM, 0.9], [2.6, -0.3, 2.6, WARM, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"merlin": {"front": -1.2, "w": [1.5, 0.6], "sides": false,
		"lights": [[0.0, -0.6, 1.6, VIOLET, 0.8], [0.0, 0.7, 2.0, VIOLET, 1.1], [0.0, 1.4, 1.6, LAMP, 0.7]]},
	"goshawk": {"front": -4.0, "w": [2.9, 1.1],
		"lights": [[0.0, -2.8, 2.0, VIOLET, 0.8], [0.0, -1.2, 2.0, SKY, 0.7], [0.0, 0.4, 2.4, VIOLET, 1.1], [-1.8, 1.0, 1.8, SKY, 0.8], [1.8, 1.0, 1.8, SKY, 0.8]]},
	"gyrfalcon": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.1, 2.6, VIOLET, 1.1], [-2.7, -0.1, 2.1, SKY, 0.9], [2.7, -0.1, 2.1, SKY, 0.9], [-3.9, 0.8, 1.7, VIOLET, 0.8], [3.9, 0.8, 1.7, VIOLET, 0.8], [0.0, -1.7, 1.8, VIOLET, 0.7]]},
	"buckler": {"front": -0.7, "w": [1.4, 0.4], "sides": false,
		"lights": [[0.0, -0.4, 1.6, FIRE, 0.8], [0.0, 0.7, 2.0, RED, 1.0], [0.0, 1.4, 1.6, LAMP, 0.8]]},
	"mace": {"front": -3.5, "w": [4.0, 1.9],
		"lights": [[0.0, -2.4, 2.0, RED, 0.8], [-1.5, -0.8, 2.2, LAMP, 1.0], [1.5, -0.8, 2.2, LAMP, 1.0], [0.0, 0.5, 2.3, FIRE, 1.0], [-2.5, 1.3, 1.7, LAMP, 0.7], [2.5, 1.3, 1.7, LAMP, 0.7]]},
	"claymore": {"front": -2.3, "w": [5.0, 5.0], "glass": true,
		"lights": [[0.0, -0.1, 2.6, FIRE, 1.1], [-2.7, -0.1, 2.1, RED, 0.9], [2.7, -0.1, 2.1, RED, 0.9], [-3.9, 0.8, 1.7, LAMP, 0.8], [3.9, 0.8, 1.7, LAMP, 0.8], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"margrave": {"front": -1.6, "w": [5.0, 4.4], "glass": true,
		"lights": [[0.0, 0.2, 2.6, SKY, 1.2], [-1.9, 0.2, 2.0, LAMP, 0.9], [1.9, 0.2, 2.0, LAMP, 0.9], [-3.2, 1.2, 1.8, WARM, 0.9], [3.2, 1.2, 1.8, WARM, 0.9]]},
	"turbot": {"front": -1.6, "w": [2.0, 1.7], "glass": true,
		"lights": [[0.0, 0.5, 2.2, CYAN, 1.1], [-1.1, -0.4, 1.8, LAMP, 0.9], [1.1, -0.4, 1.8, WARM, 0.9]]},
	"scythe": {"front": -0.6, "w": [2.6, 1.2],
		"lights": [[0.0, 0.4, 2.2, FIRE, 1.0], [-1.4, 1.2, 1.8, RED, 0.8], [1.4, 1.2, 1.8, RED, 0.8]]},
	"sirocco": {"front": -2.6, "w": [1.5, 0.8], "sides": false,
		"lights": [[0.0, -1.2, 1.8, WARM, 0.8], [0.0, 0.6, 2.0, WARM, 1.1], [0.0, 1.4, 1.6, LAMP, 0.7]]},
	"katar": {"front": -1.4, "w": [1.4, 1.0], "sides": false,
		"lights": [[0.0, -0.6, 1.8, FIRE, 0.8], [0.0, 0.7, 2.0, RED, 0.9], [0.0, 1.4, 1.6, LAMP, 0.8]]},
	"glaive": {"front": -1.4, "w": [1.4, 1.0], "sides": false,
		"lights": [[0.0, -0.6, 1.8, LAMP, 0.8], [0.0, 0.7, 2.0, WARM, 1.0], [0.0, 1.4, 1.6, RED, 0.7]]},
	"nocturne": {"front": -2.3, "w": [3.0, 3.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, LAMP, 1.1], [-1.4, -0.3, 2.2, VIOLET, 0.9], [1.4, -0.3, 2.2, VIOLET, 0.9], [0.0, -1.7, 1.8, LAMP, 0.6]]},
	"cormorant": {"front": -2.3, "w": [4.0, 4.0], "glass": true,
		"lights": [[0.0, -0.4, 2.5, WARM, 1.1], [-2.0, -0.3, 2.2, VIOLET, 0.9], [2.0, -0.3, 2.2, VIOLET, 0.9], [0.0, -1.7, 1.8, WARM, 0.6]]},
	"samara": {"front": -1.8, "w": [3.9, 3.7], "sides": false,
		"lights": [[0.0, 0.4, 2.4, PINK, 0.9], [0.0, -0.9, 1.9, WARM, 0.9], [-1.8, 0.9, 1.9, WARM, 0.9], [1.8, 0.9, 1.9, WARM, 0.9], [-3.0, 1.5, 1.7, GREEN, 0.7], [3.0, 1.5, 1.7, GREEN, 0.7]]},
	"arbour": {"front": -7.8, "w": [4.2, 1.2],
		"lights": [[0.0, 0.4, 2.0, WARM, 0.6], [0.0, -1.2, 2.0, LAMP, 0.7], [-2.2, 0.4, 1.8, LAMP, 0.7], [2.2, 0.4, 1.8, LAMP, 0.7], [-1.2, -2.6, 1.8, LAMP, 0.6], [1.2, -2.6, 1.8, LAMP, 0.6], [0.0, -4.0, 2.0, WARM, 0.5], [0.0, -5.4, 1.8, LAMP, 0.6]]},
}

static func of(ship) -> Dictionary:
	return NOSES.get(ship.hull, {}) if ship.own_nose else {}

static func at(ship, x: float, y: float) -> Vector2:
	return ship.tile(ship.hx + x, y + back(ship))

## The two smallest hulls have one row of nose, not two: all of it a row further forward.
static func back(ship) -> float:
	return float(ship.hb) - FORE

## Into the ship's statics, props and solids (ship_layout.build()); false for
## a hull that has no nose of its own.
static func build(ship) -> bool:
	var n := of(ship)
	if n.is_empty():
		return false
	var o: Vector2 = ship.o
	var front := float(n.front)
	var it := ["vx_sn_" + ship.hull, at(ship, 0.0, (front + FORE) * 0.5), 0.0, 0.0, -8000.0 + o.y, 1.0]
	if n.get("glass", false):
		ship.bay = it                # it reaches past the hull: only there once she is open
	else:
		ship.statics.append(it)
	var row: Array = ship.bridge_span()
	var mid := SIDE_Y + SIDE_ROWS * 0.5 + back(ship)
	var slim: bool = int(row[1]) - int(row[0]) < 5           # a narrow bridge has a rail there, no more
	for e in ([["_w", ship.tile(float(row[0]) + 0.46, mid)], ["_e", ship.tile(float(row[1]) + 0.54, mid)]] if n.get("sides", true) else []):
		ship.props.append(["vx_sn_%s%s" % [ship.hull, e[0]], e[1], 0.0, ship.DECK_Z, e[1].y])
		if slim:
			ship.solids.append(Rect2(e[1] + Vector2(-10 if e[0] == "_w" else 5, -SIDE_ROWS * 0.5 * T), Vector2(5, SIDE_ROWS * T)))
		else:
			ship.solids.append(Rect2(e[1] - Vector2(10, SIDE_ROWS * 0.5 * T), Vector2(16 if e[0] == "_w" else 20, SIDE_ROWS * T)))
	# a bridge wider still than the nose: her own plate either side of it
	for c in range(int(row[0]), int(row[1]) + 1):
		if absf(c + 0.5 - ship.hx) > WIDEST:
			ship.props.append([ship.wall_at(c, ship.hb), ship.tile(c + 0.5, ship.hb), 0.0, 0.0, ship.o.y + ship.hb * T])
			ship.solids.append(Rect2(ship.tile(c, ship.hb) - Vector2(0, 4), Vector2(T, 8)))
	var x0: float = (float(row[0]) - ship.hx) if ship.drawn.has("helm") else -ship.cc
	ship.solids.append(Rect2(at(ship, x0, front), Vector2(-2.0 * x0, FORE - 0.1 - front) * T))
	return true

static func light(ship, lm):
	var n := of(ship)
	if n.is_empty():
		return
	lm.dim(Rect2(at(ship, -5.0, float(n.front) + 1.0), Vector2(10.0, maxf(0.0, -1.0 - float(n.front))) * T), 0.22)
	for l in n.lights:
		lm.pool(at(ship, l[0], l[1]), float(l[2]) * T, l[3], l[4])

## Where the hull is cut open over its nose (world), or nothing.
static func hole(ship) -> Rect2:
	var n := of(ship)
	if not n.has("w"):
		return Rect2()
	return Rect2(at(ship, -float(n.w[0]), float(n.front)), Vector2(float(n.w[0]) * 2.0, FORE - float(n.front)) * T)
