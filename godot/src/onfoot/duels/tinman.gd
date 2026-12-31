extends RefCounted
## The Tinman (onfoot/duel.gd): a furnace that walks, and the job is to let his
## fire go out. First his own hammer has to break the two coal chutes in the
## back wall. Then the bellows on his shoulders, that swell when he works up a
## blow. Last the great furnace itself: he goes back to it for heat, holding
## its two doors, and you shut them on him. Cold, he drinks from the slag down
## the walls, his chest wide open. Four pillars to hide behind, and to have him
## run into.
## Body: tinman_body.gd. Models: art/voxel/pipeline/boss_tinman.py.

const Body := preload("res://src/onfoot/duels/tinman_body.gd")
const Blasts := preload("res://src/art/blasts.gd")
const Energy := preload("res://src/art/energy.gd")
const Limbs := preload("res://src/art/limbs.gd")
const Fighter := preload("res://src/onfoot/duels/fighter.gd")      # only for its shadows
const VOX := 1.5

const HP := 9000.0
const HARD := 1.0
const WIDE := 17.0               # how near you can stand, how big a target he is
const BODY := 14.0               # what he needs to get past a pillar
const REACH := 62.0
const SPEED := 62.0
const CRACKED := "stun"

## From tinman_body.gd REST; what isn't named stays as it is there.
const POSES := {
	"rest": {},
	"stalk": {"lean": 0.26, "turn": 0.18, "rh": Vector3(2, 16, 15), "hd": Vector3(-0.35, 0.5, 0.8), "lh": Vector3(12, -10, 18), "nod": -0.05},
	"work_up": {"lean": 0.05, "turn": 0.25, "rh": Vector3(5, 10, 37), "hd": Vector3(-0.35, 0.1, 0.95), "lh": Vector3(9, -12, 15), "gd": Vector3(0.3, -0.6, -0.7)},
	"work_down": {"lean": 0.42, "turn": -0.05, "z": 15.4, "rh": Vector3(13, 5, 18), "hd": Vector3(0.95, 0.0, -0.05), "lh": Vector3(9, -12, 15), "gd": Vector3(0.3, -0.6, -0.7)},
	"swing_back": {"lean": 0.12, "side": 0.16, "turn": 0.85, "z": 15.2, "rh": Vector3(-7, 16, 21), "hd": Vector3(-0.55, 0.8, 0.2), "lh": Vector3(12, -6, 20), "step": 5.0},
	"swing_hit": {"lean": 0.40, "side": -0.05, "turn": -0.25, "z": 14.6, "fwd": 3.0, "rh": Vector3(15, 4, 14), "hd": Vector3(0.96, 0.05, -0.2), "lh": Vector3(4, -15, 18), "gd": Vector3(0.5, -0.8, -0.1), "step": 5.0},
	"swing_through": {"lean": 0.30, "side": -0.12, "turn": -0.85, "z": 15.0, "fwd": 2.0, "rh": Vector3(10, -9, 15), "hd": Vector3(0.1, -0.97, 0.05), "lh": Vector3(-3, -15, 17), "gd": Vector3(0.1, -0.9, -0.2), "step": 4.0},
	"back_wind": {"lean": 0.12, "side": -0.18, "turn": -1.05, "z": 15.0, "rh": Vector3(3, -13, 21), "hd": Vector3(-0.5, -0.8, 0.3), "lh": Vector3(-5, -15, 16), "gd": Vector3(-0.1, -0.9, -0.3), "step": -4.0},
	"back_hit": {"lean": 0.36, "turn": 0.15, "z": 14.6, "fwd": 3.0, "rh": Vector3(15, 2, 14), "hd": Vector3(0.97, 0.05, -0.2), "lh": Vector3(3, -15, 18), "gd": Vector3(0.5, -0.8, 0.0), "step": -4.0},
	"back_through": {"lean": 0.24, "side": 0.1, "turn": 0.85, "z": 15.2, "rh": Vector3(6, 17, 16), "hd": Vector3(0.15, 0.97, 0.05), "lh": Vector3(8, -11, 19), "step": -3.0},
	"slam_up": {"lean": -0.26, "z": 17.6, "fwd": -2.0, "turn": 0.1, "rh": Vector3(-1, 7, 44), "hd": Vector3(-0.62, -0.05, 0.75), "lh": Vector3(4, -14, 30), "gd": Vector3(0.6, -0.4, 0.6), "nod": -0.1, "step": 4.0},
	"slam_top": {"lean": -0.34, "z": 18.2, "fwd": -3.0, "turn": 0.1, "rh": Vector3(-3, 7, 45), "hd": Vector3(-0.8, -0.05, 0.55), "lh": Vector3(4, -14, 32), "gd": Vector3(0.6, -0.4, 0.7), "nod": -0.15, "step": 5.0},
	"slam_hit": {"lean": 0.74, "z": 12.4, "fwd": 4.0, "turn": -0.12, "rh": Vector3(19, 4, 10), "hd": Vector3(0.93, -0.02, -0.36), "lh": Vector3(4, -15, 14), "gd": Vector3(0.6, -0.7, -0.4), "nod": 0.1, "step": 6.0},
	"stuck": {"lean": 0.66, "z": 12.8, "fwd": 2.0, "turn": -0.05, "rh": Vector3(18, 4, 11), "hd": Vector3(0.93, -0.02, -0.38), "lh": Vector3(13, -6, 14), "gd": Vector3(0.4, -0.9, 0.0), "nod": 0.2, "step": 5.0},
	"aim": {"lean": 0.04, "turn": -0.12, "side": 0.05, "z": 15.6, "rh": Vector3(2, 15, 13), "hd": Vector3(-0.3, 0.75, 0.55), "lh": Vector3(15, -5, 27), "gd": Vector3(1, 0.02, -0.12), "step": 5.0},
	"fired": {"lean": -0.12, "turn": -0.35, "z": 15.4, "fwd": -2.0, "rh": Vector3(0, 16, 13), "hd": Vector3(-0.3, 0.75, 0.55), "lh": Vector3(8, -8, 30), "gd": Vector3(0.9, -0.05, 0.4), "step": 4.0},
	"dig": {"lean": 0.62, "turn": -0.45, "side": -0.12, "z": 13.0, "fwd": -2.0, "rh": Vector3(-6, 15, 14), "hd": Vector3(-0.75, 0.5, 0.2), "lh": Vector3(7, -13, 17), "gd": Vector3(0.5, -0.8, -0.1), "nod": -0.2, "step": 6.0},
	"run": {"lean": 0.78, "turn": -0.5, "side": -0.1, "z": 13.6, "fwd": 2.0, "rh": Vector3(-7, 14, 16), "hd": Vector3(-0.85, 0.35, 0.3), "lh": Vector3(5, -14, 16), "gd": Vector3(0.4, -0.8, -0.2), "nod": -0.3, "step": 0.0},
	"scoop": {"lean": 0.46, "turn": 0.95, "side": 0.2, "z": 13.0, "rh": Vector3(-9, 16, 9), "hd": Vector3(-0.72, 0.62, -0.38), "lh": Vector3(12, -5, 19), "step": 5.0},
	"fling": {"lean": 0.05, "turn": -0.45, "z": 17.0, "fwd": 2.0, "rh": Vector3(11, 3, 35), "hd": Vector3(0.45, -0.15, 0.88), "lh": Vector3(2, -15, 17), "gd": Vector3(0.4, -0.8, -0.1), "step": 5.0},
	"hunch": {"lean": 0.52, "z": 12.8, "nod": 0.3, "rh": Vector3(9, 14, 13), "hd": Vector3(0.4, 0.7, -0.35), "lh": Vector3(9, -14, 14), "gd": Vector3(0.4, -0.8, -0.3), "wide": 8.0, "step": 0.0},
	"burst": {"lean": -0.22, "z": 17.4, "nod": -0.25, "rh": Vector3(0, 21, 21), "hd": Vector3(0.05, 0.75, 0.65), "lh": Vector3(0, -21, 21), "gd": Vector3(0.2, -0.95, 0.15), "wide": 8.0, "step": 0.0},
	"swell": {"lean": -0.32, "z": 16.6, "open": 1.0, "nod": -0.2, "rh": Vector3(-3, 20, 18), "hd": Vector3(-0.1, 0.75, -0.55), "lh": Vector3(-3, -20, 18), "gd": Vector3(0.1, -0.95, -0.3), "wide": 8.4, "step": 0.0},
	"roar": {"lean": 0.16, "z": 14.6, "fwd": 2.0, "open": 1.0, "nod": -0.3, "rh": Vector3(-2, 21, 17), "hd": Vector3(-0.1, 0.75, -0.5), "lh": Vector3(-2, -21, 17), "gd": Vector3(0.1, -0.95, -0.2), "wide": 8.6, "step": 0.0},
	"stun": {"lean": 0.12, "side": 0.34, "z": 11.4, "open": 1.0, "nod": 0.45, "rh": Vector3(3, 17, 9), "hd": Vector3(0.35, 0.92, -0.2), "lh": Vector3(3, -16, 10), "gd": Vector3(0.5, -0.8, -0.3), "wide": 8.0, "step": 4.0},
	"vent": {"lean": 0.10, "z": 13.6, "open": 1.0, "nod": 0.35, "rh": Vector3(13, 6, 22), "hd": Vector3(0.12, 0.05, -1.0), "lh": Vector3(6, -15, 12), "gd": Vector3(0.4, -0.5, -0.75), "step": 3.0},
	"melt": {"lean": 0.46, "z": 9.6, "open": 1.0, "nod": 0.5, "rh": Vector3(13, 9, 14), "hd": Vector3(0.75, 0.35, -0.5), "lh": Vector3(9, -14, 9), "gd": Vector3(0.6, -0.6, -0.3), "wide": 7.4, "step": 6.0},
	"rage": {"lean": -0.30, "z": 17.6, "nod": -0.3, "open": 0.5, "rh": Vector3(1, 17, 41), "hd": Vector3(0.05, 0.25, 0.95), "lh": Vector3(1, -17, 36), "gd": Vector3(0.3, -0.5, 0.8), "wide": 8.0, "step": 0.0},
	"knees": {"lean": 0.5, "z": 8.4, "open": 1.0, "nod": 0.6, "rh": Vector3(10, 14, 9), "hd": Vector3(0.5, 0.8, -0.25), "lh": Vector3(9, -14, 8), "gd": Vector3(0.6, -0.7, -0.3), "wide": 7.4, "step": 5.0},
	# both hands on the furnace doors, and leaning into it
	"hold": {"lean": 0.20, "z": 15.6, "fwd": 2.0, "open": 1.0, "nod": -0.25, "rh": Vector3(9, 19, 27), "hd": Vector3(-0.2, 0.5, -0.85), "lh": Vector3(9, -19, 27), "gd": Vector3(-0.1, -0.5, -0.85), "wide": 8.6, "step": 0.0},
	"drink": {"lean": -0.22, "z": 11.6, "fwd": -3.0, "open": 1.0, "nod": -0.4, "rh": Vector3(-10, 17, 11), "hd": Vector3(-0.8, 0.4, -0.4), "lh": Vector3(-6, -17, 12), "gd": Vector3(-0.5, -0.8, -0.2), "wide": 8.4, "step": 3.0},
	"dead": {"lean": 1.42, "z": 6.0, "fwd": -4.0, "open": 0.6, "nod": 0.1, "side": 0.12, "rh": Vector3(22, 16, 4), "hd": Vector3(0.6, 0.8, 0.0), "lh": Vector3(20, -16, 4), "gd": Vector3(0.8, -0.6, 0.0), "wide": 7.4, "step": 3.0},
}

const MOVES := {
	# quick: his shoulder drops and it comes round. Roll in, past his fist
	"swing": {"t": 1.63, "link": 1.20, "cue": "tin_creak", "track": 0.68, "rate": 5.0, "go": [0.57, 0.97, 86.0],
		"keys": [[0.71, "swing_back", ""], [0.90, "swing_back", ""], [1.02, "swing_hit", "in"], [1.14, "swing_through", "out"], [1.30, "swing_through", ""], [1.63, "stalk", ""]],
		"hits": [{"at": 0.95, "to": 1.06, "k": "arc", "r": 64.0, "a": [-1.35, 1.2], "dmg": 56.0, "push": 80.0}],
		"do": [[0.92, "whoosh"], [1.02, "swung"]]},
	# ... and back the other way
	"back": {"t": 1.53, "link": 1.13, "cue": "tin_creak", "track": 0.59, "rate": 5.0, "go": [0.48, 0.88, 86.0],
		"keys": [[0.62, "back_wind", ""], [0.81, "back_wind", ""], [0.93, "back_hit", "in"], [1.05, "back_through", "out"], [1.21, "back_through", ""], [1.53, "stalk", ""]],
		"hits": [{"at": 0.86, "to": 0.97, "k": "arc", "r": 64.0, "a": [-1.2, 1.35], "dmg": 56.0, "push": 80.0}],
		"do": [[0.83, "whoosh"], [0.93, "swung"]]},
	# held: up it goes, and it waits for you to flinch
	"slam": {"held": 1, "t": 1.86, "cue": "tin_heave", "track": 1.28, "rate": 2.6, "go": [1.30, 1.57, 110.0],
		"keys": [[0.57, "slam_up", "out"], [1.47, "slam_top", ""], [1.59, "slam_hit", "in"], [1.86, "stuck", ""]],
		"hits": [{"at": 1.55, "to": 1.67, "k": "disc", "d": 54.0, "r": 38.0, "dmg": 92.0, "push": 120.0}],
		"do": [[1.48, "whoosh"], [1.58, "slammed"]]},
	"blast": {"t": 1.65, "link": 1.45, "cue": "tin_cock", "track": 0.73, "rate": 4.5,
		"keys": [[0.42, "aim", ""], [1.00, "aim", ""], [1.06, "fired", "out"], [1.30, "fired", ""], [1.65, "stalk", ""]],
		"hits": [], "do": [[1.00, "fire"]]},
	# a foot scrapes, then he comes, and does not stop for pillars
	"charge": {"t": 3.35, "cue": "tin_scrape", "track": 0.88, "rate": 4.5,
		"keys": [[0.45, "dig", ""], [1.13, "dig", ""], [1.27, "run", "in"]],
		"hits": [], "do": [[0.38, "scrape"], [0.76, "scrape"], [1.15, "off"]]},
	"slag": {"t": 1.35, "cue": "tin_drag", "track": 0.6, "rate": 3.5,
		"keys": [[0.34, "scoop", ""], [0.70, "scoop", ""], [0.84, "fling", "in"], [1.02, "fling", ""], [1.35, "stalk", ""]],
		"hits": [], "do": [[0.36, "drag"], [0.80, "sling"]]},
	"steam": {"t": 1.69, "cue": "tin_whistle", "track": 0.69, "rate": 3.0,
		"keys": [[0.50, "hunch", ""], [0.92, "hunch", ""], [1.00, "burst", "out"], [1.39, "burst", ""], [1.69, "rest", ""]],
		"hits": [{"at": 0.96, "to": 1.24, "k": "ring", "r": 74.0, "dmg": 46.0, "push": 150.0}],
		"do": [[0.95, "steam"]]},
	"roar": {"t": 3.6, "cue": "tin_roar", "track": 1.35, "rate": 2.2,
		"keys": [[0.45, "swell", "out"], [1.45, "swell", ""], [1.58, "roar", "in"], [3.25, "roar", ""], [3.6, "stalk", ""]],
		"hits": [], "do": [[1.5, "fire_on"], [3.2, "fire_off"]]},
	# back to the great furnace for more, or cold, to the slag along the walls (_feed())
	"stoke": {"t": 9.0, "cue": "tin_heave", "keys": [[9.0, "stalk", ""]], "hits": [], "do": [[0.0, "feed"]]},
	"drink": {"t": 9.0, "cue": "tin_creak", "keys": [[9.0, "stalk", ""]], "hits": [], "do": [[0.0, "feed"]]},
}

## near, far: how far off you have to be. end: the opening it leaves (OPENS).
const SEQS := [
	[
		{"k": "hammer", "moves": ["swing", "back", "slam"], "end": "stuck", "far": 150.0},
		{"k": "feint", "moves": ["swing", "slam"], "end": "stuck", "far": 150.0},
		{"k": "shot", "moves": ["swing", "blast"], "end": "vent", "far": 150.0},
		{"k": "reach", "moves": ["blast", "slam"], "end": "stuck", "near": 60.0, "far": 230.0},
		{"k": "rush", "moves": ["charge"], "end": "vent", "near": 110.0, "reach": true},
	],
	[
		{"k": "crowd", "moves": ["swing", "slam", "steam"], "end": "vent", "far": 150.0},
		{"k": "hammer", "moves": ["swing", "back", "steam"], "end": "vent", "far": 150.0},
		{"k": "rain", "moves": ["slag", "charge"], "end": "vent", "near": 90.0, "reach": true},
		{"k": "burn", "moves": ["slag", "blast", "slam"], "end": "stuck", "near": 90.0, "far": 230.0},
		{"k": "rush", "moves": ["charge", "swing", "slam"], "end": "stuck", "near": 110.0, "reach": true},
	],
	[
		{"k": "forge", "moves": ["swing", "back", "slam", "blast"], "end": "melt", "far": 150.0},
		{"k": "pair", "moves": ["charge", "charge"], "end": "melt", "near": 80.0, "reach": true},
		{"k": "roar", "moves": ["roar"], "end": "vent"},
		{"k": "crowd", "moves": ["swing", "steam", "slam"], "end": "melt", "far": 150.0},
		{"k": "rain", "moves": ["slag", "roar"], "end": "vent", "near": 90.0},
		{"k": "stoke", "moves": ["stoke"], "end": "vent"},
		{"k": "drink", "moves": ["drink"], "end": "vent"},
	],
]

const OPENS := {
	"stuck": {"t": 3.5, "spot": "any", "pose": "stuck"},      # the sledge is in the floor, his back to the lamps
	"stun": {"t": 3.5, "spot": "front", "pose": "stun"},      # he met a pillar
	"vent": {"t": 3.5, "spot": "front", "pose": "vent"},      # out of breath, the door hanging
	"melt": {"t": 3.5, "spot": "any", "pose": "melt"},        # white hot and on one knee
	"stagger": {"t": 5.0, "spot": "any", "pose": "stun"},
}
const GLOWS := {"bellow_l": ["bellow_l"], "bellow_r": ["bellow_r"], "fire": ["core"], "stagger": ["core"]}      # which of its parts each target is (duel.gd glows())
const TARGETS := [
	[{"k": "chute_l", "hp": 0.06, "own": true, "world": true, "lure": true}, {"k": "chute_r", "hp": 0.06, "own": true, "world": true, "lure": true}],
	[{"k": "bellow_l", "hp": 0.07, "in": BELLOWS_IN, "open": OPEN_ALL}, {"k": "bellow_r", "hp": 0.07, "in": BELLOWS_IN, "open": OPEN_ALL}],
	[{"k": "door_l", "hp": 0.05, "own": true, "world": true, "r": 17.0, "size": 15.0}, {"k": "door_r", "hp": 0.05, "own": true, "world": true, "r": 17.0, "size": 15.0}],
]
const CHEST := [{"k": "fire", "hp": 0.09, "in": {"blast": [0.4, 9.0], "slam": [0.6, 9.0]}, "open": OPEN_ALL}]      # the chutes are gone already
const COLD := [{"k": "fire", "hp": 0.07, "own": true, "size": 15.0}]
const OPEN_ALL := ["stuck", "stun", "vent", "melt"]
const BELLOWS_IN := {"steam": [0.15, 9.0], "slag": [0.2, 9.0], "charge": [0.2, 9.0], "blast": [0.3, 9.0], "slam": [0.4, 9.0]}
const AGAIN := ["Still warm, are you? I'm not done.", "I've bent better than you flat."]
const CHUTE_R := 58.0            # his hammer this near one brings it down
const FEED_V := 190.0
const FEED_T := 4.2              # s he holds the doors, or drinks
const FEED_OUT := 0.95           # ... the last of them drawing breath for what comes out
const FEED_FAR := 185.0          # the furnace's own breath: how far, how wide
const FEED_A := 0.75
const FEED_R := 78.0             # ... and his, at the slag
const RUN := 330.0
const RUN_T := 1.5
const RUN_R := 25.0
const RUN_DMG := 74.0
const PELLETS := 11
const PELLET := 9.0
const FLAME_R := 240.0
const FLAME_A := 0.40
const FLAME_DMG := 16.0          # every FLAME_T
const FLAME_T := 0.22
const POOL_R := 27.0
const POOL_T := 7.0
const POOL_DMG := 10.0           # every POOL_TICK you stand in it
const POOL_TICK := 0.45
const PILLAR := Vector2(26, 20)
const SAY := ["That's the cold side of me.", "Now you've lit it. Good. GOOD."]
const HOT := Color(1.0, 0.55, 0.2)
const WHITE := Color(1.0, 0.82, 0.55)
const SPRING := {"z": [170.0, 12.0], "lean": [140.0, 10.0], "side": [120.0, 9.0], "turn": [150.0, 11.0], "nod": [150.0, 9.0]}

var d                            # duel.gd
var s
var gate := "vx_tin_shutter"
var col := Color("#ff9a5a")
var pushed := Vector2.ZERO
var q := {}                      # the pose he is in
var from := {}                   # ... and was in when this move began
var off := {}                    # springs over it: {k: [how far, how fast]}
var feet: Array = []             # [left, right] Vector3
var lift: Array = [{}, {}]       # a foot on its way: {a, b, t, T}
var pillars: Array = []          # {p, r: Rect2, up, t}
var lanes: Array = []            # slag channels: {r: Rect2, bits: [[model, p, a]]}
var pools: Array = []            # {p, r, t, k}
var globs: Array = []            # {p0, p1, t, T}
var bits: Array = []             # his plate, knocked off: {m, p, v, a, w, t}
var trail: Array = []            # where the sledge has been: [Vector3, t]
var stand: Array = []            # what stands in the smelter: [model, p, a]
var anvil := Vector2.ZERO
var run := {}                    # a charge: {t, dir, hit}
var flame := {}                  # {t, tick, took}
var burn_t := 0.0
var glow := 0.4
var shown := "rest"
var o := {}                      # tinman_body.gd rig(), this frame
var chutes: Array = []           # {p, r: Rect2, up}: what feeds the furnace
var furnace := Vector2.ZERO      # the middle of its mouth, on the floor
var shut := [0.0, 0.0]           # its doors, 0 wide open .. 1
var barred := [false, false]
var cold := false
var orders := 0                  # since he last went for more heat
var feed := {}                   # he is at it: {k, to, t, got: he is there}
var puff := [0.0, 0.0]           # how full each bellows is
var hints := 0
var glint := 0.0
var clank := 0.0
var fume := 0.0
var gone := -1.0                 # s since he fell

func _init(duel):
	d = duel
	s = duel.s
	q = Body.mix(Body.REST, {}, 0.0)
	from = q.duplicate()
	for k in SPRING:
		off[k] = [0.0, 0.0]

func sound(n: String, db := 0.0, pitch := 0.0):
	d.g.audio.play(n, Vector2.ZERO, db, pitch)

# ------------------------------------------------------------------ the room

## Dresses the smelter. Where he stands to begin with.
func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	var T: float = s.T
	for x in [-1, 1]:
		for y in [-1, 1]:
			pillars.append({"p": c + Vector2(x * minf(T * 4.6, r.size.x * 0.25), y * T * 2.6 + T * 1.1), "up": true, "t": 0.0})
	for pl in pillars:
		pl.r = Rect2(pl.p - PILLAR * 0.5, PILLAR)
		s.solids.append(pl.r)
	var top := r.position.y
	stand.append(["vx_tin_mouth", Vector2(c.x, top + 14.0), PI])
	s.solids.append(Rect2(Vector2(c.x - 40.0, top), Vector2(80, 26)))
	furnace = Vector2(c.x, top + 26.0)
	for x in [-1, 1]:
		var cp := Vector2(c.x + x * r.size.x * 0.27, top + 13.0)
		chutes.append({"p": cp, "r": Rect2(cp - Vector2(20, 13), Vector2(40, 22)), "up": true})
		s.solids.append(chutes[-1].r)
	anvil = Vector2(c.x - T * 3.0, top + T * 1.9)
	stand.append(["vx_tin_anvil", anvil, 0.0])
	s.solids.append(Rect2(anvil - Vector2(14, 8), Vector2(28, 16)))
	for x in [-1, 1]:
		var lp := Vector2(c.x + x * (r.size.x * 0.5 - T * 1.15), top + T * 1.1)
		stand.append(["vx_tin_ladle", lp, 0.0])
		s.solids.append(Rect2(lp - Vector2(16, 13), Vector2(32, 26)))
	# channels of slag down both sides, clear of the doors
	for x in [-1, 1]:
		var cx: float = c.x + x * (r.size.x * 0.5 - T * 1.0)
		var y := top + T * 2.8
		var run_: Array = []
		while y < r.end.y - T * 0.9:
			var p := Vector2(cx, y)
			if d.gates.is_empty() and s.plan.doors.all(func(q_): return ((Vector2(q_) + Vector2(0.5, 0.5)) * T).distance_to(p) > T * 2.6):
				run_.append(p)
			elif not run_.is_empty():
				break
			y += 24.0
		if run_.size() < 3:
			continue
		var bitsl: Array = []
		for i in range(run_.size()):
			var last: bool = i == 0 or i == run_.size() - 1
			bitsl.append(["vx_tin_channel_end" if last else "vx_tin_channel", run_[i], -PI * 0.5 if i == 0 else PI * 0.5])
		lanes.append({"r": Rect2(cx - 9.0, run_[0].y - 6.0, 18.0, run_[-1].y - run_[0].y + 12.0), "bits": bitsl})
	for x in [-0.33, 0.33]:
		for y in [-0.25, 0.3]:
			s.lamps.append(c + r.size * Vector2(x, y))
	d.yaw = PI * 0.5
	return anvil + Vector2(0, 36)

## The next stage may begin (duel.gd).
func ready() -> bool:
	return true

func reset():
	gone = -1.0
	feed = {}
	cold = false
	barred = [false, false]
	orders = 0
	for x in chutes:
		x.up = true
	pools = []
	globs = []
	run = {}
	flame = {}
	trail = []
	pushed = Vector2.ZERO
	for pl in pillars:
		if not pl.up:
			pl.up = true
			s.solids.append(pl.r)
	d.at = d.box.get_center() + Vector2(0, -s.T * 2.4)
	d.yaw = (s.player.p - d.at).angle()
	feet = []
	show_("rest")

func met(first: bool):
	show_("rage" if first else "stalk")
	if first:
		sound("tin_roar", -1.0)
		s.shake = 0.5

func turned(n: int):
	run = {}
	feed = {}
	cold = false
	barred = [false, false]
	orders = 1
	flame = {}
	globs = []
	show_("rage")
	kick({"z": 60.0, "lean": -2.0})
	sound("tin_roar", 0.0)
	s.shake = 0.8
	d.shove(d.at, 130.0 if d.to_you().length() < 110.0 else 0.0)
	s.acts.smoke(d.at, 20.0, 2.4)
	# plate goes, and the room gets hotter
	var at3 := Vector3(d.at.x, d.at.y, 60.0)
	for i in range(4):
		_bit("vx_tin_scrap_%d" % i, at3)
	d.g.comms.say(str(d.e.name), "", SAY[n - 1], Color("#ff9a5a"), true, true)
	if n == 1:
		_bit("vx_tin_pad", at3 + Vector3(0, 0, 10))
	for lane in lanes:                         # the channels run over
		var r: Rect2 = lane.r
		for k in range(2 + n):
			var side: float = 1.0 if r.get_center().x < d.box.get_center().x else -1.0
			pools.append({"p": Vector2(r.get_center().x + side * 17.0, lerpf(r.position.y, r.end.y, (k + 0.5) / (2.0 + n))), "r": POOL_R * (0.8 + 0.15 * n), "t": 0.0, "T": 1e6, "k": (k + n) % 3})

func over():
	run = {}
	flame = {}
	globs = []
	gone = 0.0
	from = q.duplicate()
	sound("tin_fall", 0.0)
	s.shake = 1.0
	for i in range(4):
		_bit("vx_tin_scrap_%d" % i, Vector3(d.at.x, d.at.y, 50.0))

func _bit(m: String, at: Vector3):
	var a: float = d.rng.randf() * TAU
	bits.append({"m": m, "p": at, "v": Vector3(cos(a) * 70.0, sin(a) * 70.0, d.rng.randf_range(60.0, 130.0)), "a": Vector3(a, 0, 0), "w": Vector3(d.rng.randf_range(-5, 5), d.rng.randf_range(-6, 6), 0), "t": 0.0})

# ----------------------------------------------------------------- his moves

func begin(_n: String):
	from = q.duplicate()

func show_(p: String):
	shown = p

func opening(k: String):
	show_(str(OPENS[k].pose))
	feed = {}
	run = {}
	flame = {}
	if k in ["vent", "melt", "stagger"]:
		sound("tin_vent", -2.0)
	if k in ["melt", "stagger"]:
		kick({"z": -40.0, "lean": 1.2})
		s.shake = maxf(s.shake, 0.4)

func closed(k: String):
	orders += 1
	show_("stalk")
	if k == "stuck":
		sound("tin_creak", -4.0)
		kick({"lean": -1.6, "z": 26.0})

func showing() -> String:
	return ""

func spots() -> Array:
	return [] if o.is_empty() else [Body.fire(o)]

func took(_dmg: float):
	pass

# --------------------------------------------------------------- his targets

func aim_set(n: int) -> Array:
	if n == 0 and not chutes.any(func(x): return x.up):
		return CHEST
	if n == 2 and cold and lanes.is_empty():      # nowhere to drink from: he gets them open again
		_hot_again()
	return COLD if n == 2 and cold else TARGETS[n]

func spot_of(k: String) -> Vector3:
	var i := int(k.ends_with("_r"))
	if k.begins_with("chute"):
		return Vector3(chutes[i].p.x, chutes[i].p.y + 12.0, 24.0)
	if k.begins_with("door"):
		return Vector3(furnace.x + (34.0 if i == 1 else -34.0), furnace.y + 8.0, 18.0)
	if o.is_empty():
		return Vector3(d.at.x, d.at.y, 30.0)
	return Body.fire(o) if k == "fire" else _bellow(i) + (o.chest as Basis) * Vector3(0, 0, 5) * VOX

func bared(k: String) -> bool:
	if k.begins_with("chute"):
		return chutes[int(k.ends_with("_r"))].up
	if k == "fire":
		return d.mv == "drink" and not feed.is_empty() and feed.got
	return d.mv == "stoke" and not feed.is_empty() and feed.got

func broke(k: String):
	var i := int(k.ends_with("_r"))
	sound("tin_clang", 1.0)
	kick({"lean": -2.0, "side": 1.6 if i == 0 else -1.6})
	if k.begins_with("chute"):
		chutes[i].up = false
		sound("break_big", 0.0)
		for j in range(10):
			var a := Vector2.from_angle(PI * j / 9.0)
			s.acts.smoke(chutes[i].p + a * 16.0, rnd(4.0, 26.0), 1.3, true)
			s.acts.chips(chutes[i].p + Vector2(0, 10), a, 3, 20.0, "vx_act_stone", 1.6)
		d.g.notify("Coal chute smashed. %s" % ("His fire sinks" if d.left() == 0 else "One more feeds him"), Color("#8fe07a"))
	elif k.begins_with("bellow"):
		var w := _bellow(i)
		_bit("vx_tin_bellow", w)
		s.acts.smoke(Vector2(w.x, w.y), w.z, 1.4)
		sound("tin_steam", -2.0, 1.4)
	elif k.begins_with("door"):
		barred[i] = true
		sound("hangar_door", 0.0)
		if d.left() == 0:
			cold = true
			orders = 0
			sound("tin_vent", 0.0)
	else:
		s.acts.smoke(d.at, 30.0, 2.0)

func may(x: Dictionary) -> bool:
	if d.phase < 2:
		return true
	var ms: Array = x.moves
	var need := "drink" if cold else "stoke"
	if ms.has("stoke") or ms.has("drink"):
		return ms.has(need) and orders >= 1
	return orders < 2 and not (cold and ms.has("roar"))      # two orders on what he has, then he needs more

func slipped():
	pass

## In front of a chute while there is one (the bot): he follows, and swings.
func post() -> Vector2:
	if d.phase == 2 and not feed.is_empty() and str(feed.k) == "stoke":
		return furnace + Vector2(120.0 if s.player.p.x > furnace.x else -120.0, 78.0)
	var best := Vector2.INF
	for x in chutes if d.phase == 0 else []:
		var p: Vector2 = (x.p as Vector2) + Vector2(0, 32)
		if x.up and (best == Vector2.INF or p.distance_to(s.player.p) < best.distance_to(s.player.p)):
			best = p
	return best

func dust_col() -> Color:
	return Color(0.86, 0.72, 0.58)

func sign_():
	glint = float(d.TELL)
	kick({"z": 26.0, "lean": -0.9})
	sound("tin_scrape", 0.0, 1.5)

func rnd(a: float, b: float) -> float:
	return d.rng.randf_range(a, b)

## Where a bellows is bolted on: 0 his left, 1 his right.
func _bellow(i: int) -> Vector3:
	return (o.waist as Vector3) + (o.chest as Basis) * Vector3(-6.5, 11.5 if i == 1 else -11.5, 5.0) * VOX

## His hammer has come down at c: near enough to a chute?
func _smash(c: Vector2, r_: float):
	for i in range(chutes.size()):
		if chutes[i].up and d.phase == 0 and ((chutes[i].p as Vector2) + Vector2(0, 8)).distance_to(c) < r_:
			var a: Dictionary = d.aim_of("chute_l" if i == 0 else "chute_r")
			if not a.is_empty():
				d.chip(a, float(d.e.max_hp) * 0.06)

func _hot_again():
	cold = false
	barred = [false, false]
	sound("tin_flame", -4.0)

# --------------------------------------------------- going back for more heat

func _feed(dt: float):
	var at_: Vector2 = d.at
	if not feed.got:
		feed.t = float(feed.t) + dt
		var y: Vector2 = (feed.to as Vector2) - at_
		d.turn_to(y.angle(), 5.0, dt)
		d.walk(y.limit_length(FEED_V * dt))
		d.e.moving = true
		if y.length() < 7.0 or float(feed.t) > 3.2:
			feed.got = true
			feed.t = 0.0
			from = q.duplicate()
			sound("tin_flame", -2.0)
			sound("tin_roar", -6.0, 0.8)
		return
	var was: float = feed.t
	feed.t = was + dt
	if feed.k == "stoke":
		d.turn_to(-PI * 0.5, 8.0, dt)
	else:
		d.turn_to(d.to_you().angle(), 1.6, dt)
	if was < FEED_T - FEED_OUT and float(feed.t) >= FEED_T - FEED_OUT:
		sound("tin_whistle", 1.0)
	if float(feed.t) < FEED_T:
		if fmod(float(feed.t), 0.4) < dt:
			kick({"z": -10.0, "lean": 0.4})
		return
	# out it comes
	sound("tin_boom", 1.0)
	sound("tin_steam", 0.0)
	s.shake = 1.0
	if feed.k == "stoke":
		var c := furnace
		d.scar_fan(c, FEED_FAR, PI * 0.5 - FEED_A, PI * 0.5 + FEED_A)
		var y: Vector2 = s.player.p - c
		if y.length() < FEED_FAR and absf(angle_difference(PI * 0.5, y.angle())) < FEED_A:
			d.strike(78.0, 170.0, c)
		breath = 0.55
	else:
		d.scar_disc(at_, FEED_R)
		if d.to_you().length() < FEED_R + 5.0:
			d.strike(60.0, 150.0)
		_hot_again()
	orders = 0
	feed = {}
	if d.ph != "fight":
		return
	d.mv = ""
	d.si += 1
	if cold == false:
		d.new_aims()

var breath := 0.0                # s left of what the furnace throws out

func event(n: String):
	var f := Vector2.from_angle(d.yaw)
	var p: Vector2 = d.at
	match n:
		"whoosh":
			sound("tin_swing", -2.0)
		"swung":
			kick({"turn": 1.6 if d.mv == "swing" else -1.6, "z": -14.0})
			_smash(p + f * 40.0, 46.0)
		"slammed":
			var c := p + f * 54.0
			sound("tin_slam", 1.0)
			s.shake = maxf(s.shake, 0.85)
			kick({"z": -36.0, "lean": 1.4})
			for i in range(12):
				var a := Vector2.from_angle(TAU * i / 12.0)
				s.acts.smoke(c + a * 16.0, 3.0, 0.8, true)
				s.acts.chips(c + a * 8.0, a, 2, 4.0, "vx_act_stone", 1.3)
			_break(c, 34.0)
			_smash(c, CHUTE_R)
		"fire":
			var m := Body.muzzle(o)
			var a0: float = d.yaw
			var from_ := Vector2(m.x, m.y)
			if not s.los(p, from_):
				from_ = p + f * 16.0
			for i in range(PELLETS):
				var a: float = a0 + lerpf(-0.30, 0.30, (i + 0.5) / PELLETS) + d.rng.randf_range(-0.02, 0.02)
				s.bullets.append({"p": from_, "v": Vector2.from_angle(a) * 620.0, "dmg": d.bite(PELLET), "player": false, "life": 0.42, "col": Color(1.0, 0.6, 0.25), "shot": "slug", "air": true})
			s.feel.other_shot({"p": from_ - f * 20.0}, a0, "scatterhawk", HOT)
			sound("tin_boom", 0.0)
			s.shake = maxf(s.shake, 0.4)
			kick({"lean": -1.8, "turn": -1.4, "z": -10.0})
			var y: Vector2 = d.to_you()
			if float(s.player.roll) > 0.0 and y.length() < 230.0 and absf(angle_difference(a0, y.angle())) < 0.35:
				d.dodged()
		"scrape":
			sound("tin_scrape", -5.0)
			s.acts.chips(p - f * 10.0, -f, 4, 3.0, "vx_act_spark", 1.0)
			s.acts.smoke(p - f * 14.0, 3.0, 0.6, true)
			kick({"z": -10.0, "lean": 0.5})
		"off":
			run = {"t": 0.0, "hit": false}
			sound("tin_heave", -1.0)
		"drag":
			sound("tin_drag", -4.0)
		"sling":
			sound("tin_swing", -1.0)
			kick({"turn": 1.5, "z": 18.0})
			var n_: int = 3 + d.phase
			var y2: Vector2 = s.player.p
			var lead: Vector2 = (s.player.get("v", Vector2.ZERO) as Vector2) * 0.5
			for i in range(n_):
				var to: Vector2 = y2 + lead if i == 0 else y2 + Vector2.from_angle(TAU * i / (n_ - 1.0) + d.yaw) * d.rng.randf_range(44.0, 74.0)
				to = to.clamp(d.box.position + Vector2(20, 24), d.box.end - Vector2(20, 14))
				globs.append({"p0": Body.sledge(o), "p1": to, "t": -0.05 * i, "T": 0.75})
		"steam":
			sound("tin_steam", 0.0)
			s.shake = maxf(s.shake, 0.35)
			kick({"z": 30.0, "lean": -1.2})
		"fire_on":
			flame.merge({"t": 0.0, "tick": 0.0})
			sound("tin_flame", 0.0)
			kick({"lean": 1.0, "z": -20.0})
		"feed":
			var to := furnace + Vector2(0, 26)
			if d.mv == "drink" and not lanes.is_empty():
				var best := INF
				for lane in lanes:
					var r: Rect2 = lane.r
					var x := r.get_center().x + (34.0 if r.get_center().x < d.box.get_center().x else -34.0)
					var c := Vector2(x, clampf(p.y, r.position.y + 20.0, r.end.y - 20.0))
					if c.distance_to(p) < best:
						best = c.distance_to(p)
						to = c
			feed = {"k": d.mv, "to": to, "t": 0.0, "got": false}
			if hints < 4:
				hints += 1
				d.g.notify("He is after more fire. Shoot the furnace doors shut, from the side" if d.mv == "stoke" else "He is cold, and drinks from the slag. Shoot the fire in his chest", Color("#8fe07a"))
		"fire_off":
			flame = {}

func _break(c: Vector2, r: float):
	for pl in pillars:
		if pl.up and Rect2(pl.r).grow(r * 0.4).has_point(c):
			_fell(pl)

## A pillar comes down.
func _fell(pl: Dictionary):
	pl.up = false
	pl.t = 0.0
	s.solids.erase(pl.r)
	sound("break_big", 0.0)
	s.shake = maxf(s.shake, 1.0)
	for i in range(10):
		var a := Vector2.from_angle(TAU * i / 10.0)
		s.acts.smoke(pl.p + a * 12.0, d.rng.randf_range(4.0, 40.0), 1.3, true)
		s.acts.chips(pl.p, a, 3, 26.0, "vx_act_stone", 1.8)
	d._ways()

## Moves he runs himself. True: this one isn't over by the clock.
func tick(n: String, _mt: float, dt: float) -> bool:
	if not feed.is_empty():
		_feed(dt)
		return true
	if n == "charge" and not run.is_empty():
		_run(dt)
		return true
	if n == "roar" and flame.has("tick"):
		d.turn_to(d.to_you().angle(), 0.62, dt)
		flame.t = float(flame.t) + dt
		flame.tick = float(flame.tick) - dt
		if float(flame.tick) <= 0.0 and in_flame(s.player.p):
			flame.tick = FLAME_T
			if float(s.player.roll) <= 0.0:
				s.hurt_player(d.bite(FLAME_DMG), d.at, true)
	return false

func in_flame(p: Vector2) -> bool:
	var y: Vector2 = p - d.at
	return y.length() < FLAME_R * clampf(float(flame.get("t", 1.0)) / 0.35, 0.1, 1.0) and absf(angle_difference(d.yaw, y.angle())) < FLAME_A and s.los(d.at, p)

func _run(dt: float):
	run.t = float(run.t) + dt
	var f := Vector2.from_angle(d.yaw)
	var step := f * RUN * minf(1.0, 0.45 + float(run.t) * 4.0) * dt
	var was: Vector2 = d.at
	var y: Vector2 = d.to_you()
	if float(run.t) < 0.3 and y.dot(f) > 60.0:
		d.turn_to(y.angle(), 0.8, dt)
	if not run.hit and y.length() < RUN_R + 6.0 and y.dot(f) > -8.0:
		run.hit = true
		d.strike(RUN_DMG, 150.0)
	for pl in pillars:
		if pl.up and Rect2(pl.r).grow(BODY + 2.0).has_point(was + step + f * 6.0):
			run = {}
			_fell(pl)
			kick({"lean": -3.4, "z": 40.0, "side": 2.0})
			sound("tin_clang", 1.0)
			d.open_up("stun")
			return
	d.walk(step)
	if fmod(float(run.t), 0.16) < dt:
		s.acts.smoke(was - f * 10.0, 3.0, 0.7, true)
	if was.distance_to(d.at) < step.length() * 0.35 or float(run.t) > RUN_T:
		var wall := was.distance_to(d.at) < step.length() * 0.35
		run = {}
		d.mv = ""
		d.si += 1
		if wall:
			sound("tin_clang", -2.0)
			_smash(d.at + f * 26.0, CHUTE_R)
			if d.ph != "fight" or not d.opened.is_empty():
				return
			s.shake = maxf(s.shake, 0.6)
			kick({"lean": -2.2, "z": 24.0})
		if d.si < d.seq.size():
			return
		show_("vent")

## s until something of his own lands on p (the bot's eyes).
func due(p: Vector2) -> float:
	var t := INF
	var f := Vector2.from_angle(d.yaw)
	var y: Vector2 = p - d.at
	var side := absf(y.dot(f.orthogonal()))
	if d.mv == "blast" and d.mt < 1.02 and y.length() < 250.0 and side < y.length() * 0.36:
		t = minf(t, 1.00 - d.mt + y.length() / 620.0)
	if d.mv == "charge" and y.dot(f) > 0.0 and side < RUN_R + 8.0:
		t = minf(t, maxf(0.0, (1.15 - d.mt) if run.is_empty() else 0.0) + maxf(0.0, y.dot(f) - RUN_R) / RUN)
	for gl in globs:
		if p.distance_to(gl.p1) < POOL_R:
			t = minf(t, float(gl.T) - float(gl.t))
	if not feed.is_empty() and feed.got:
		var z: Vector2 = p - furnace
		if z.length() < FEED_FAR + 10.0 and absf(angle_difference(PI * 0.5, z.angle())) < FEED_A + 0.05 if feed.k == "stoke" else y.length() < FEED_R + 8.0:
			t = minf(t, FEED_T - float(feed.t))
	return t

# ------------------------------------------------------------- every frame

## Everything that isn't him: slag, pools, bits of plate, pillars settling.
func step(dt: float):
	glint = maxf(0.0, glint - dt)
	breath = maxf(0.0, breath - dt)
	if hints == 0 and d.ph == "fight" and d.phase == 0:
		hints = 1
		d.g.notify("Two coal chutes in the back wall feed his fire. Get his hammer to break them", Color("#8fe07a"))
	for i in range(2):
		shut[i] = move_toward(float(shut[i]), 1.0 if barred[i] else 0.0, dt * 4.5)
		var full := 0.0
		if d.mv != "" and BELLOWS_IN.has(d.mv):
			full = clampf(d.mt / maxf(0.3, d.first(MOVES[d.mv]) if d.first(MOVES[d.mv]) != INF else 1.0), 0.0, 1.0)
		elif not d.opened.is_empty():
			full = 0.5 + 0.4 * sin(float(s.t) * 6.0 + i * 2.0)
		puff[i] = lerpf(float(puff[i]), full, minf(1.0, dt * 9.0))
	for gl in globs:
		gl.t = float(gl.t) + dt
		if float(gl.t) >= float(gl.T):
			pools.append({"p": gl.p1, "r": POOL_R, "t": 0.0, "T": POOL_T, "k": d.rng.randi() % 3})
			sound("acid_splash", -3.0)
			s.acts.smoke(gl.p1, 4.0, 0.9)
			d.scar_disc(gl.p1, POOL_R)
			if s.player.p.distance_to(gl.p1) < POOL_R and d.ph == "fight":
				d.strike(28.0, 30.0, gl.p1)
	globs = globs.filter(func(x): return float(x.t) < float(x.T))
	for pl in pools:
		pl.t = float(pl.t) + dt
	pools = pools.filter(func(x): return float(x.t) < float(x.T))
	for pl in pillars:
		pl.t = float(pl.t) + dt
	burn_t -= dt
	if burn_t <= 0.0 and not s.dead and not d.calm() and float(s.player.roll) <= 0.0 and _hot(s.player.p):
		burn_t = POOL_TICK
		s.hurt_player(d.bite(POOL_DMG), s.player.p + Vector2(0, 6), true)
	for x in bits:
		x.t = float(x.t) + dt
		if (x.p as Vector3).z > 2.0 or (x.v as Vector3).z > 0.0:
			x.v = (x.v as Vector3) - Vector3(0, 0, 320.0 * dt)
			x.p = (x.p as Vector3) + x.v * dt
			x.a = (x.a as Vector3) + x.w * dt
			if x.p.z <= 2.0 and x.v.z < 0.0:
				x.p.z = 2.0
				if x.v.z < -50.0:
					x.v = Vector3(x.v.x * 0.5, x.v.y * 0.5, -x.v.z * 0.3)
					x.w = (x.w as Vector3) * 0.5
					sound("tin_clang", -14.0)
				else:
					x.v = Vector3.ZERO
	if gone >= 0.0:
		gone += dt
		_pose(dt)
	fume -= dt
	if fume <= 0.0 and not o.is_empty() and gone < 5.0 and s.visible_at(d.at, 100.0):
		fume = 0.34 - 0.08 * d.phase
		var st := Body.stack(o, 1.0 if d.rng.randf() < 0.5 else -1.0)
		s.acts.smoke(Vector2(st.x, st.y), st.z, 0.45 + 0.15 * d.phase)
	for p in trail:
		p[1] = float(p[1]) - dt
	trail = trail.filter(func(p): return float(p[1]) > 0.0)

func _hot(p: Vector2) -> bool:
	for lane in lanes:
		if Rect2(lane.r).has_point(p):
			return true
	for pl in pools:
		if float(pl.t) > 0.25 and p.distance_to(pl.p) < float(pl.r) * 0.82:
			return true
	return false

## Him, whatever he is at.
func live(dt: float):
	if d.ph == "wait":
		_work(dt)
	_pose(dt)

## Before the fight: his back to you, beating something flat.
func _work(dt: float):
	d.yaw = lerp_angle(d.yaw, (anvil - d.at).angle(), minf(1.0, dt * 4.0))
	var u := fmod(float(s.t), 1.5) / 1.5
	show_("work_down" if u > 0.62 and u < 0.86 else "work_up")
	if u > 0.70 and clank <= 0.0:
		clank = 1.0
		if s.player.p.distance_to(d.at) < 420.0:
			sound("tin_clang", -12.0 - s.player.p.distance_to(d.at) * 0.02)
		s.acts.chips(anvil, Vector2.from_angle(d.rng.randf() * TAU), 5, 22.0, "vx_act_spark", 1.0)
	elif u < 0.5:
		clank = 0.0

func kick(k: Dictionary):
	for n in k:
		off[n][1] = float(off[n][1]) + float(k[n])

static func _ease(u: float, how: String) -> float:
	return u * u * u if how == "in" else (1.0 - pow(1.0 - u, 3.0) if how == "out" else u * u * (3.0 - 2.0 * u))

func _named(n: String) -> Dictionary:
	return Body.mix(Body.REST, POSES[n], 1.0)

func _pose(dt: float):
	if gone >= 0.0:
		if gone < 1.3:
			q = Body.mix(from, _named("knees"), _ease(clampf(gone / 0.5, 0.0, 1.0), ""))
		else:
			q = Body.mix(_named("knees"), _named("dead"), _ease(clampf((gone - 1.3) / 0.55, 0.0, 1.0), "in"))
			if gone - dt < 1.85 and gone >= 1.85:
				sound("tin_slam", 0.0)
				s.shake = 1.0
				for i in range(12):
					s.acts.smoke(d.at + Vector2.from_angle(d.yaw) * 26.0 + Vector2.from_angle(TAU * i / 12.0) * 22.0, 3.0, 1.0, true)
	elif not feed.is_empty() and feed.got:
		var to := _named("hold" if feed.k == "stoke" else "drink")
		if float(feed.t) > FEED_T - FEED_OUT:                # it is about to come out: he shakes with it
			var k := (float(feed.t) - FEED_T + FEED_OUT) / FEED_OUT
			to.lean = float(to.lean) - 0.30 * k + 0.05 * sin(float(s.t) * 40.0) * k
			to.z = float(to.z) - 2.6 * k
		q = Body.mix(q, to, 1.0 - exp(-dt * 9.0))
	elif d.mv != "":
		var a := from
		var t0 := 0.0
		var set_ := false
		for k in MOVES[d.mv].keys:
			if d.mt < float(k[0]):
				q = Body.mix(a, _named(k[1]), _ease((d.mt - t0) / maxf(0.01, float(k[0]) - t0), str(k[2])))
				set_ = true
				break
			a = _named(k[1])
			t0 = float(k[0])
		if not set_:
			q = a
		shown = "stalk"
	else:
		var to := _named(shown)
		if not d.opened.is_empty() and str(d.opened.k) == "stuck":      # he hauls at it
			to.lean = float(to.lean) - 0.10 * maxf(0.0, sin(float(d.opened.t) * 9.0))
			to.z = float(to.z) + 0.8 * maxf(0.0, sin(float(d.opened.t) * 9.0))
		elif shown in ["stun", "vent", "melt", "rest", "stalk"]:          # breath
			to.lean = float(to.lean) + 0.03 * sin(float(s.t) * (5.0 if shown != "stalk" else 2.2))
			to.z = float(to.z) + 0.35 * sin(float(s.t) * (5.0 if shown != "stalk" else 2.2))
		q = Body.mix(q, to, 1.0 - exp(-dt * (16.0 if shown in ["stun", "work_down", "rage"] else 9.0)))
	for k in SPRING:
		var x: Array = off[k]
		x[1] = float(x[1]) + (-float(x[0]) * float(SPRING[k][0]) - float(x[1]) * float(SPRING[k][1])) * minf(dt, 0.033)
		x[0] = float(x[0]) + float(x[1]) * minf(dt, 0.033)
	var qq := q.duplicate()
	for k in SPRING:
		qq[k] = float(qq[k]) + clampf(float(off[k][0]), -4.0 if k == "z" else -0.6, 4.0 if k == "z" else 0.6)
	_walk(dt, qq)
	o = Body.rig(Vector3(d.at.x, d.at.y, 0), d.yaw, qq, feet)
	if d.mv in ["swing", "back", "slam", "slag"] and dt > 0.0:
		trail.append([Body.sledge(o), 0.16])
	var hot: float = 0.35 + 0.3 * d.phase if not cold else 0.1
	if not d.opened.is_empty() or d.mv in ["roar", "steam"]:
		hot += 0.6
	glow = lerpf(glow, hot if gone < 0.0 else maxf(0.0, 0.6 - gone * 0.3), minf(1.0, dt * 6.0))

## His feet stay where he put them; one lifts when it is left behind.
func _walk(dt: float, qq: Dictionary):
	var want: Array = Body.home(d.at, d.yaw, qq, 0.0)
	if feet.is_empty():
		feet = want.duplicate()
		lift = [{}, {}]
		return
	var fast := not run.is_empty()
	for i in range(2):
		if not lift[i].is_empty():
			var l: Dictionary = lift[i]
			l.t = float(l.t) + dt
			var u := clampf(float(l.t) / float(l.T), 0.0, 1.0)
			l.b = (l.b as Vector3).lerp(want[i], 0.35)
			var p: Vector3 = (l.a as Vector3).lerp(l.b, u * u * (3.0 - 2.0 * u))
			p.z = sin(u * PI) * (11.0 if fast else 7.5)
			feet[i] = p
			if u >= 1.0:
				lift[i] = {}
				if d.e.get("moving", false) or fast:
					sound("tin_step", -9.0 if not fast else -5.0)
					s.shake = maxf(s.shake, 0.12 if not fast else 0.3)
					kick({"z": -9.0, "side": 0.35 * (1 if i == 1 else -1)})
		elif (feet[i] as Vector3).distance_to(want[i]) > (30.0 if fast else 13.0) and lift[1 - i].is_empty() or (feet[i] as Vector3).distance_to(want[i]) > 44.0:
			lift[i] = {"a": feet[i], "b": want[i], "t": 0.0, "T": 0.13 if fast else 0.24}

# -------------------------------------------------------------------- draw

func draw(v):
	var tt := float(s.t)
	for x in stand:
		if s.visible_at(x[1], 80.0):
			v.put(x[0], x[1], x[2], 1.0, Color(0, 0, 0, 1), 0.0, (x[1] as Vector2).y)
	if s.visible_at(stand[0][1], 90.0):
		var wide := 1.0 - 0.45 * (float(shut[0]) + float(shut[1]))
		v.add_light(stand[0][1] + Vector2(0, 30), 26.0, 190.0, HOT, (1.5 + 0.2 * sin(tt * 7.0)) * wide)
		for i in range(2):
			var sd := -1.0 if i == 0 else 1.0
			var a: float = lerpf(2.45, 0.0, float(shut[i])) * sd
			var hinge := Vector3(furnace.x + sd * 21.0, furnace.y - 2.0, 4.5)
			if not feed.is_empty() and feed.k == "stoke" and feed.got and not barred[i]:
				a += 0.06 * sin(tt * 31.0 + i) * sd
			# closed, a leaf runs from its hinge to the middle, its face to the room
			var bx := Vector3(-sd * cos(a), sin(absf(a)), 0.0)
			var lit: float = d.glow("door_l" if i == 0 else "door_r")      # he holds them open from behind: in front of him
			v.put_limb("vx_tin_leaf", hinge, Basis(bx, Vector3(0, 0, 1).cross(bx), Vector3(0, 0, 1)), Vector3.ZERO, 1.0, 0.0, (d.at.y + 3.0) if lit > 0.0 else furnace.y + 1.0 + 12.0 * sin(absf(a)), 0.0, INF, 0.0, [], [], lit)
		if not feed.is_empty() and feed.got and feed.k == "stoke":
			var u := clampf((float(feed.t) - FEED_T + FEED_OUT) / FEED_OUT, 0.0, 1.0)
			v.add_light(furnace + Vector2(0, 24), 30.0, 160.0 + 140.0 * u, HOT.lerp(WHITE, u), 1.5 + 2.5 * u)
			for i in range(3 + int(5.0 * u)):
				Blasts.flame(v, furnace + Vector2(sin(i * 2.4) * 17.0, 4.0 + 10.0 * u), tt + i * 0.37, 0.5 + 0.7 * u, 0.0, 12.0 + 4.0 * (i % 4), furnace.y + 3.0)
		if breath > 0.0:
			var u := 1.0 - breath / 0.55
			for i in range(26):
				var a := PI * 0.5 + FEED_A * 0.92 * sin(i * 2.4)
				var far := FEED_FAR * minf(1.0, u * 2.2) * (0.25 + 0.75 * fmod(i * 0.618, 1.0))
				Blasts.flame(v, furnace + Vector2.from_angle(a) * far, tt + i, 1.5 * (1.0 - 0.6 * u), 0.0, 8.0, furnace.y + far + 4.0)
			v.add_light(furnace + Vector2(0, 70), 24.0, 280.0, HOT, 4.0 * (1.0 - u))
	for x in chutes:
		if s.visible_at(x.p, 80.0):
			v.put("vx_tin_chute" if x.up else "vx_tin_chute_x", x.p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, (x.p as Vector2).y)
			if x.up:
				v.add_light((x.p as Vector2) + Vector2(0, 30), 40.0, 120.0, Color(1.0, 0.78, 0.5), 2.0)
	for lane in lanes:
		for x in lane.bits:
			v.put(x[0], x[1], x[2], 1.0, Color(0, 0, 0, 1), 0.0, -9000.0 + (x[1] as Vector2).y)
		var r: Rect2 = lane.r
		for k in [0.25, 0.75]:
			v.add_light(Vector2(r.get_center().x, lerpf(r.position.y, r.end.y, k)), 12.0, 90.0, HOT, 0.8 + 0.3 * d.phase)
	for pl in pillars:
		if pl.up:
			v.put("vx_tin_pillar", pl.p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, (pl.p as Vector2).y)
		else:
			v.put("vx_tin_pillar_x", pl.p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, (pl.p as Vector2).y - 6.0)
	for pl in pools:
		var u := clampf(float(pl.t) / 0.3, 0.0, 1.0) * clampf((float(pl.T) - float(pl.t)) / 1.2, 0.0, 1.0)
		if u > 0.02:
			v.put("vx_tin_slag_%d" % int(pl.k), pl.p, float(pl.k) * 1.7, float(pl.r) / 30.0 * (0.4 + 0.6 * u), Color(0, 0, 0, 1), 0.0, -8900.0 + (pl.p as Vector2).y)
			v.add_light(pl.p, 8.0, float(pl.r) * 2.4, HOT, 0.8 * u)
			if fmod(tt + float(pl.k) * 0.3, 0.9) < 0.45:
				Blasts.flame(v, (pl.p as Vector2) + Vector2.from_angle(float(pl.k) + floorf(tt / 0.9)) * float(pl.r) * 0.4, tt, 0.45, 0.0, 2.0)
	for gl in globs:
		if float(gl.t) < 0.0:
			continue
		var u: float = float(gl.t) / float(gl.T)
		var a: Vector3 = gl.p0
		var p := Vector2(a.x, a.y).lerp(gl.p1, u)
		var z := lerpf(a.z, 4.0, u) + sin(u * PI) * 60.0
		v.put("vx_tin_glob", p, tt * 5.0, 1.0, Color(0, 0, 0, 1), z, (gl.p1 as Vector2).y + 1.0)
		v.add_light(p, z, 60.0, HOT, 1.2)
	for x in bits:
		var a: Vector3 = x.a
		v.put_limb(x.m, x.p, Basis(Vector3(0, 0, 1), a.x) * Basis(Vector3(0, 1, 0), a.y), Vector3(0, 0, 3), 1.0, 0.0, (x.p as Vector3).y, 0.0)
	if o.is_empty() or not s.visible_at(d.at, 110.0):
		return
	var lost := {}
	if d.phase >= 1:
		lost.pad = true
	var y0: float = d.yaw
	var more: Array = []
	for i in range(2):
		var x: Dictionary = d.aim_of("bellow_l" if i == 0 else "bellow_r")
		if d.phase == 0 or not x.is_empty() and float(x.left) > 0.0 or d.phase == 1 and x.is_empty():
			var w := _bellow(i)
			var tilt := (o.chest as Basis) * Basis(Vector3(1, 0, 0), 0.22 if i == 0 else -0.22)
			more.append(["bellow", w, tilt, Vector3.ZERO, 0.82 + 0.42 * float(puff[i]), w + tilt.z * 8.0, "bellow_l" if i == 0 else "bellow_r"])
	var gold: Dictionary = d.glows()
	if gold.has("core"):             # the fire itself, in the open door
		var ch: Basis = o.chest
		var f := (o.waist as Vector3) + ch * Vector3(6.4, 0, 4.0) * VOX
		more.append(["core", f, ch, Vector3.ZERO, 1.0, f + ch.x * 9.0])
	o.merge({"more": more, "gold": gold, "heat": 0 if cold else d.phase, "lost": lost, "flash": 0.0 if gone >= 0.0 else 0.35 * float(d.e.get("hit", 0.0)) * (0.3 if d.glance else 1.0), "order": d.at.y + 2.0, "ground": 0.0,
		"toes": [y0 - 0.2, y0 + 0.2], "glow": glow}, true)
	var n0: int = v.queue.size()
	Body.draw(v, o)
	d.edge(v, n0)
	_hot_air(v, tt)
	if glint > 0.0:
		var u := 1.0 - glint / float(d.TELL)
		var w := Body.sledge(o)
		Energy.orb(v, Vector2(w.x, w.y), 9.0 * sin(u * PI) + 1.0, v.energy(Color(1.0, 0.98, 0.9), 0.2), tt, w.z, d.at.y + 60.0)
		v.add_light(Vector2(w.x, w.y), w.z, 140.0, WHITE, 3.0 * sin(u * PI))

## Smoke off his stacks, steam, the roar.
func _hot_air(v, tt: float):
	if gone < 0.0 or gone < 4.0:
		for sd in [-1.0, 1.0]:
			var st := Body.stack(o, sd)
			if d.phase == 2 and not cold:
				Blasts.flame(v, Vector2(st.x, st.y), tt + sd, 0.4, 0.0, st.z, d.at.y + 3.5)
	if d.mv == "steam" and d.mt > 0.92 and d.mt < 1.42:
		var u := clampf((d.mt - 0.92) / 0.5, 0.0, 1.0)
		for i in range(14):
			var a := TAU * i / 14.0 + 0.3
			var r := lerpf(14.0, 74.0, 1.0 - pow(1.0 - u, 2.0))
			var p: Vector2 = d.at + Vector2.from_angle(a) * r
			Energy.puff(v, p, u, 0.9, v.energy(Color(0.80, 0.86, 0.9), -0.2), 12.0 + 10.0 * u, p.y)
	if d.mv == "blast" and d.mt < 1.02:
		var m := Body.muzzle(o)
		var k := clampf(d.mt / 1.0, 0.0, 1.0)
		v.add_light(Vector2(m.x, m.y), m.z, 40.0 + 50.0 * k, HOT, 2.4 * k)
	if d.mv == "roar":
		var f := Body.fire(o)
		var k := clampf(d.mt / 1.45, 0.0, 1.0)
		v.add_light(Vector2(f.x, f.y) + Vector2.from_angle(d.yaw) * 16.0, f.z, 60.0 + 120.0 * k, HOT, 1.0 + 2.0 * k)
		if flame.has("tick"):
			var reach := FLAME_R * clampf(float(flame.t) / 0.35, 0.1, 1.0)
			for i in range(20):
				var u := fmod(tt * 2.3 + i / 20.0, 1.0)
				var a: float = d.yaw + FLAME_A * 0.85 * sin(i * 2.4 + floorf(tt * 2.3 + i / 20.0) * 1.7)
				var r := 18.0 + u * reach
				var p := Vector2(f.x, f.y) + Vector2.from_angle(a) * r * 0.94
				if not s.los(d.at, p):
					continue
				Blasts.flame(v, p, tt + i, 0.5 + 1.0 * u, 0.0, lerpf(f.z - 10.0, 2.0, u), p.y + 4.0)
				if i % 5 == 0:
					v.add_light(p, 20.0, 90.0, HOT, 1.4 * (1.0 - 0.5 * u))

func draw_fx(ci: CanvasItem, tan_v: float):
	# the sledge leaves its heat in the air
	if trail.size() > 2:
		for i in range(1, trail.size()):
			var a: Vector3 = trail[i - 1][0]
			var b: Vector3 = trail[i][0]
			if a.distance_to(b) > 50.0:
				continue
			var k := float(trail[i][1]) / 0.16
			var ca := Vector2(a.x, a.y - a.z * tan_v)
			var cb := Vector2(b.x, b.y - b.z * tan_v)
			ci.draw_line(ca, cb, Color(1.0, 0.5 + 0.15 * d.phase, 0.2 + 0.2 * d.phase, 0.20 * k), 15.0 * k + 3.0)
			ci.draw_line(ca, cb, Color(1.0, 0.8, 0.5, 0.45 * k), 4.0 * k + 0.8)
	if d.ph != "fight":
		return
	for gl in globs:
		if float(gl.t) > 0.0:
			Fighter.shade(ci, gl.p1, POOL_R, float(gl.t) / float(gl.T))
