extends "res://src/onfoot/duels/fighter.gd"
## Orrin Vale (onfoot/duel.gd): polite, quick, and seldom where you are looking.
## A cane with a blade in it, a pistol that makes no sound, coins that count
## down, and doubles of himself. Find the real one: at first only he has a
## shadow, then only his coins explode, then only he bows before he strikes.
## Shoot a double and it goes up in smoke and throws you a coin. In the end he
## calls in favours: other people's guns, through the walls.
## Models: art/voxel/pipeline/boss_vale.py.

const HP := 8200.0
const HARD := 1.25
const WIDE := 12.0
const BODY := 9.0
const REACH := 60.0
const SPEED := 80.0
const CRACKED := "caught"

const SPEC := {"n": "vx_vale_", "hip": 2.2, "thigh": 8.4, "shin": 8.4, "ankle": 1.5, "waist": 2.0, "shoulder": Vector3(0, 5.6, 11.0), "arm": 7.2, "fore": 8.8,
	"neck": Vector3(0.5, 0, 13.0), "sock": 4.6, "pad": Vector3(0, -0.6, 4.6), "fork": 5.0,
	"thick": {"arm": 3.5, "fore": 4.5, "thigh": 4.0, "shin": 4.0}, "long": {"arm": 7.2, "fore": 7.6, "thigh": 8.4, "shin": 8.4}}
const GRIP := Vector3(0, 0, 3.4)
const TIP := 18.0

const POSES := {
	"rest": {"z": 17.0, "lean": -0.02, "rh": Vector3(8, 6, 18), "hd": Vector3(0.05, 0.05, -1), "lh": Vector3(-3, -4, 17), "gd": Vector3(-0.3, 0.5, -0.8), "wide": 3.0, "step": 1.0},
	"stalk": {"z": 15.8, "lean": 0.12, "turn": 0.25, "rh": Vector3(3, 9, 16), "hd": Vector3(0.75, 0.1, -0.6), "lh": Vector3(7, -6, 20), "gd": Vector3(0.8, 0.0, 0.5), "wide": 3.6, "step": 5.0},
	"count_a": {"z": 16.6, "lean": 0.30, "nod": 0.25, "rh": Vector3(9, 4, 20), "hd": Vector3(0.1, 0.8, -0.5), "lh": Vector3(10, -4, 19), "gd": Vector3(0.2, 0.4, -0.8), "wide": 3.2, "step": 1.0},
	"count_b": {"z": 16.6, "lean": 0.34, "nod": 0.32, "rh": Vector3(9, 4, 20), "hd": Vector3(0.1, 0.8, -0.5), "lh": Vector3(12, -2, 17), "gd": Vector3(0.2, 0.4, -0.8), "wide": 3.2, "step": 1.0},
	"fold_back": {"z": 15.2, "lean": 0.02, "turn": 0.85, "rh": Vector3(-5, 11, 23), "hd": Vector3(-0.5, 0.6, 0.6), "lh": Vector3(9, -4, 18), "wide": 3.8, "step": 5.0},
	"fold_hit": {"z": 14.0, "fwd": 3.0, "lean": 0.34, "turn": -0.2, "rh": Vector3(12, 2, 16), "hd": Vector3(0.98, 0, -0.18), "lh": Vector3(-3, -10, 20), "gd": Vector3(-0.5, -0.8, 0.2), "step": 8.0},
	"fold_thru": {"z": 14.6, "fwd": 2.0, "lean": 0.2, "turn": -0.95, "rh": Vector3(6, -8, 16), "hd": Vector3(0.05, -0.99, 0), "lh": Vector3(-6, -9, 21), "gd": Vector3(-0.6, -0.6, 0.3), "step": 6.0},
	"tip_back": {"z": 15.2, "lean": 0.06, "turn": -1.1, "rh": Vector3(2, -8, 22), "hd": Vector3(-0.4, -0.75, 0.5), "lh": Vector3(-6, -8, 19), "gd": Vector3(-0.4, -0.8, 0), "step": -3.0},
	"tip_hit": {"z": 14.0, "fwd": 3.0, "lean": 0.34, "turn": 0.15, "rh": Vector3(12, 1, 16), "hd": Vector3(0.98, 0, -0.18), "lh": Vector3(2, -11, 20), "gd": Vector3(0.2, -0.9, 0.1), "step": -6.0},
	"tip_thru": {"z": 14.8, "fwd": 1.0, "lean": 0.16, "turn": 0.9, "rh": Vector3(5, 11, 18), "hd": Vector3(0.05, 0.99, 0.05), "lh": Vector3(8, -5, 19), "step": -3.0},
	"point_back": {"z": 13.6, "fwd": -4.0, "lean": 0.02, "turn": 0.9, "rh": Vector3(-8, 7, 22), "hd": Vector3(1, -0.05, 0), "lh": Vector3(12, -5, 22), "gd": Vector3(0.9, 0, 0.4), "wide": 3.4, "step": 8.0},
	"point_hit": {"z": 12.0, "fwd": 7.0, "lean": 0.50, "turn": -0.6, "nod": -0.3, "rh": Vector3(18, 1, 18), "hd": Vector3(1, 0, -0.04), "lh": Vector3(-8, -8, 22), "gd": Vector3(-0.8, -0.4, 0.4), "wide": 3.0, "step": 12.0},
	"close_up": {"z": 17.0, "fwd": -2.0, "lean": -0.16, "nod": 0.05, "rh": Vector3(1, 4, 38), "hd": Vector3(-0.1, 0, 1), "lh": Vector3(2, -10, 18), "gd": Vector3(-0.2, -0.8, -0.5), "wide": 3.0, "step": 3.0},
	"close_top": {"z": 17.6, "fwd": -3.0, "lean": -0.24, "nod": 0.05, "turn": 0.2, "rh": Vector3(-1, 5, 39), "hd": Vector3(-0.55, 0, 0.84), "lh": Vector3(3, -11, 20), "gd": Vector3(-0.2, -0.8, -0.4), "wide": 3.0, "step": 4.0},
	"close_hit": {"z": 12.0, "fwd": 5.0, "lean": 0.70, "rh": Vector3(14, 2, 15), "hd": Vector3(0.66, 0, -0.75), "lh": Vector3(-5, -10, 22), "gd": Vector3(-0.5, -0.8, 0.2), "step": 9.0},
	"stuck": {"z": 13.0, "fwd": 2.0, "lean": 0.56, "nod": 0.1, "rh": Vector3(12, 3, 15), "hd": Vector3(0.5, 0, -0.86), "lh": Vector3(8, -5, 14), "gd": Vector3(0.5, 0.4, -0.6), "step": 7.0},
	"hush": {"z": 15.6, "lean": -0.04, "turn": 0.75, "rh": Vector3(-6, 8, 17), "hd": Vector3(-0.3, 0.3, -0.9), "lh": Vector3(15, -2, 24), "gd": Vector3(1, 0, -0.03), "wide": 3.4, "step": -5.0},
	"hush_kick": {"z": 15.6, "fwd": -1.0, "lean": -0.10, "turn": 0.8, "rh": Vector3(-6, 8, 17), "hd": Vector3(-0.3, 0.3, -0.9), "lh": Vector3(12, -3, 27), "gd": Vector3(0.88, 0, 0.45), "wide": 3.4, "step": -5.0},
	"toss_low": {"z": 14.6, "lean": 0.30, "turn": -0.5, "rh": Vector3(-3, 9, 17), "hd": Vector3(-0.2, 0.5, -0.8), "lh": Vector3(2, -9, 13), "gd": Vector3(0.6, -0.4, -0.6), "step": 4.0},
	"toss_up": {"z": 16.6, "lean": -0.10, "turn": 0.45, "nod": -0.15, "rh": Vector3(-4, 9, 17), "hd": Vector3(-0.2, 0.5, -0.8), "lh": Vector3(11, -4, 32), "gd": Vector3(0.5, 0, 0.85), "step": 4.0},
	"bow": {"z": 13.6, "fwd": 1.0, "lean": 0.86, "nod": 0.2, "rh": Vector3(8, 10, 20), "hd": Vector3(-0.2, 0.9, 0.3), "lh": Vector3(2, -4, 14), "gd": Vector3(0.2, 0.6, -0.5), "wide": 3.0, "step": 6.0},
	"show": {"z": 16.8, "lean": -0.12, "nod": -0.1, "rh": Vector3(4, 14, 24), "hd": Vector3(0.3, 0.7, 0.65), "lh": Vector3(4, -14, 24), "gd": Vector3(0.4, -0.7, 0.6), "wide": 4.0, "step": 1.0},
	"snap": {"z": 16.8, "lean": -0.06, "turn": 0.4, "nod": -0.15, "rh": Vector3(-3, 9, 17), "hd": Vector3(0, 0.2, -1), "lh": Vector3(9, -7, 37), "gd": Vector3(0.1, 0, 1), "wide": 3.4, "step": 2.0},
	"winded": {"z": 13.6, "lean": 0.44, "nod": 0.2, "rh": Vector3(10, 4, 18), "hd": Vector3(0.05, 0, -1), "lh": Vector3(9, -2, 17), "gd": Vector3(0.2, 0.7, -0.6), "wide": 3.8, "step": 3.0},
	"stun": {"z": 13.0, "lean": -0.10, "side": 0.32, "nod": 0.25, "rh": Vector3(2, 13, 11), "hd": Vector3(0.3, 0.8, -0.5), "lh": Vector3(6, -2, 26), "gd": Vector3(0, 0.6, 0.7), "wide": 5.0, "step": 5.0},
	"rage": {"z": 17.4, "lean": -0.22, "nod": -0.3, "rh": Vector3(1, 13, 27), "hd": Vector3(0.2, 0.6, 0.75), "lh": Vector3(1, -13, 27), "gd": Vector3(0.2, -0.6, 0.75), "wide": 4.6, "step": 0.0},
	"knees": {"z": 7.4, "lean": 0.36, "nod": 0.6, "rh": Vector3(8, 9, 8), "hd": Vector3(0.6, 0.7, -0.2), "lh": Vector3(7, -7, 8), "gd": Vector3(0.6, -0.6, -0.4), "wide": 3.8, "step": 4.0},
	"dead": {"z": 3.4, "fwd": -4.0, "lean": 1.45, "nod": 0.1, "side": 0.12, "rh": Vector3(17, 11, 3), "hd": Vector3(0.7, 0.7, 0), "lh": Vector3(14, -10, 3), "gd": Vector3(0.8, -0.6, 0), "wide": 3.8, "step": 3.0},
}

const MOVES := {
	# quick: the cane goes back behind his shoulder, and it was never a cane
	"fold": {"t": 1.30, "link": 0.95, "cue": "vale_draw", "track": 0.54, "rate": 6.0, "go": [0.62, 0.86, 78.0],
		"keys": [[0.34, "fold_back", "out"], [0.76, "fold_back", ""], [0.86, "fold_hit", "in"], [0.95, "fold_thru", "out"], [1.08, "fold_thru", ""], [1.30, "stalk", ""]],
		"hits": [{"at": 0.80, "to": 0.91, "k": "arc", "r": 62.0, "a": [-1.2, 1.2], "dmg": 38.0, "push": 60.0}], "do": [[0.77, "whoosh"]]},
	"tip": {"t": 1.30, "link": 0.95, "cue": "vale_draw", "track": 0.54, "rate": 6.0, "go": [0.62, 0.86, 78.0],
		"keys": [[0.34, "tip_back", "out"], [0.76, "tip_back", ""], [0.86, "tip_hit", "in"], [0.95, "tip_thru", "out"], [1.08, "tip_thru", ""], [1.30, "stalk", ""]],
		"hits": [{"at": 0.80, "to": 0.91, "k": "arc", "r": 62.0, "a": [-1.2, 1.2], "dmg": 38.0, "push": 60.0}], "do": [[0.77, "whoosh"]]},
	# steady: one foot back, the point on you, and he is across the room
	"point": {"t": 1.45, "link": 1.15, "cue": "vale_heel", "track": 0.64, "rate": 5.0, "go": [0.88, 1.02, 150.0],
		"keys": [[0.34, "point_back", "out"], [0.88, "point_back", ""], [0.98, "point_hit", "in"], [1.20, "point_hit", ""], [1.45, "stalk", ""]],
		"hits": [{"at": 0.92, "to": 1.06, "k": "arc", "r": 70.0, "a": [-0.32, 0.32], "dmg": 46.0, "push": 90.0}], "do": [[0.88, "whoosh"]]},
	# held: up it goes, and he lets you think about it
	"close": {"t": 1.90, "held": 1.48, "cue": "vale_tut", "track": 1.20, "rate": 3.4, "go": [1.32, 1.52, 100.0],
		"keys": [[0.36, "close_up", "out"], [1.42, "close_top", ""], [1.52, "close_hit", "in"], [1.90, "stuck", ""]],
		"hits": [{"at": 1.48, "to": 1.58, "k": "disc", "d": 46.0, "r": 34.0, "dmg": 60.0, "push": 100.0}], "do": [[1.40, "whoosh"], [1.51, "struck"]]},
	# three shots you never hear. The muzzle fills with light, and then he stops
	# following you. The third waits
	"hush": {"t": 2.55, "link": 2.35, "cue": "vale_cock", "track": 0.0,
		"keys": [[0.30, "hush", "out"], [0.84, "hush", ""], [0.89, "hush_kick", "out"], [1.04, "hush", ""], [1.44, "hush", ""], [1.49, "hush_kick", "out"], [1.66, "hush", ""], [2.16, "hush", ""], [2.21, "hush_kick", "out"], [2.55, "stalk", ""]],
		"hits": [], "do": [[0.42, "aim"], [1.02, "aim"], [1.74, "aim"]]},
	# a ring of coins round you, called in one at a time, and the last one where you stood
	"tender": {"t": 1.30, "link": 1.0, "cue": "vale_coin", "track": 0.40, "rate": 4.0,
		"keys": [[0.24, "toss_low", ""], [0.42, "toss_up", "out"], [0.80, "toss_up", ""], [1.30, "stalk", ""]],
		"hits": [], "do": [[0.34, "coins"]]},
	# a bow, some smoke, his shadow on the floor where he is going, and he is in it
	"gone": {"t": 2.20, "link": 1.80, "cue": "vale_smoke", "track": 1.36, "rate": 8.0,
		"keys": [[0.26, "bow", ""], [1.08, "bow", ""], [1.20, "point_back", "out"], [1.56, "point_back", ""], [1.66, "point_hit", "in"], [1.88, "point_hit", ""], [2.20, "stalk", ""]],
		"hits": [{"at": 1.61, "to": 1.74, "k": "arc", "r": 74.0, "a": [-0.75, 0.75], "dmg": 48.0, "push": 90.0}], "do": [[0.28, "gone"], [0.46, "where"], [1.08, "here"], [1.57, "whoosh"]]},
	# three of him round you, and two aren't there
	"split": {"t": 6.80, "cue": "vale_laugh", "track": 0.2, "rate": 3.0,
		"keys": [[0.26, "show", "out"], [0.80, "rest", ""], [6.40, "rest", ""], [6.80, "winded", ""]],
		"hits": [], "do": [[0.44, "split"], [6.40, "whole"]]},
	# last stage: he snaps his fingers, and somebody outside owes him
	"favours": {"t": 4.10, "link": 3.80, "cue": "vale_snap", "track": 0.4, "rate": 3.0,
		"keys": [[0.24, "snap", "out"], [0.70, "snap", ""], [0.95, "rest", ""], [1.40, "snap", "out"], [1.90, "rest", ""], [2.55, "snap", "out"], [3.4, "rest", ""], [4.10, "stalk", ""]],
		"hits": [], "do": [[0.30, "guns"], [1.45, "guns"], [2.60, "guns"]]},
}

const SEQS := [
	[
		{"k": "cane", "moves": ["fold", "tip"], "end": "winded", "far": 135.0},
		{"k": "feint", "moves": ["fold", "close"], "end": "stuck", "far": 135.0},
		{"k": "hush", "moves": ["hush", "point"], "end": "winded", "near": 70.0, "reach": true},
		{"k": "tender", "moves": ["tender", "point"], "end": "stuck", "near": 60.0},
		{"k": "split", "moves": ["split"], "end": "winded"},
	],
	[
		{"k": "gone", "moves": ["gone", "tip"], "end": "winded"},
		{"k": "back", "moves": ["gone", "gone", "close"], "end": "stuck", "reach": true},
		{"k": "split", "moves": ["split"], "end": "winded"},
		{"k": "cane", "moves": ["fold", "tip", "point"], "end": "winded", "far": 135.0},
		{"k": "tender", "moves": ["tender", "hush"], "end": "stuck", "near": 60.0},
	],
	[
		{"k": "favours", "moves": ["favours"], "end": "winded"},
		{"k": "owed", "moves": ["favours", "gone"], "end": "stuck", "reach": true},
		{"k": "split", "moves": ["tender", "split"], "end": "winded"},
		{"k": "back", "moves": ["gone", "fold", "tip", "close"], "end": "stuck"},
		{"k": "cane", "moves": ["fold", "tip", "gone", "close"], "end": "stuck", "far": 135.0},
	],
]

const OPENS := {
	"winded": {"t": 3.5, "spot": "front", "pose": "winded"},   # both hands on the cane, his waistcoat undone
	"stuck": {"t": 4.0, "spot": "any", "pose": "stuck"},       # the blade is in the floorboards
	"caught": {"t": 4.4, "spot": "any", "pose": "stun"},       # you picked the right one
	"stagger": {"t": 5.0, "spot": "any", "pose": "stun"},
}
const GLOWS := {"hand": ["gun", "fore_l", "fist_l"], "cane": ["cane", "fist_r"], "coin": ["dropped"], "stagger": ["torso"]}      # which of his parts each target is (duel.gd glows())
const TARGETS := [
	[{"k": "hand", "hp": 0.09, "in": {"hush": [0.30, 9.0], "tender": [0.24, 9.0]}, "open": ["winded", "stuck", "caught"]}],
	[{"k": "coin", "hp": 0.08, "own": true, "world": true, "r": 20.0}],
	[{"k": "cane", "hp": 0.09, "own": true}],
]
const HOW := ["Three of him, but only one shadow. Shoot the one that casts it", "All three throw coins. Only the real one's explode", "Only the real one bows before he strikes"]
const AGAIN := ["Oh, you came back. I do like a regular.", "Shall we say the usual? You lose, I pour."]
const SAY := ["Let me introduce my associates.", "I didn't want to call this in."]
const VIOLET := Color(0.70, 0.45, 1.0)
const GOLD := Color(1.0, 0.76, 0.32)
const FAR := 620.0
const SHOT_W := 6.0
const SHOT_T := 0.44             # s the light grows in the muzzle before the shot
const SHOT_DMG := 30.0
const COIN_R := 29.0
const COIN_DMG := 34.0
const COIN_RING := 60.0          # how far round you they fall: the middle is safe, for a while
const RING_N := 6
const GUN_W := 11.0
const GUN_GAP := 74.0
const GUN_T := 1.10
const GUN_DMG := 36.0
const ROUND_R := 124.0           # how far off his doubles stand
const CAUGHT := 0.03             # of his health, into the real one
const ROUND := [1.75, 1.75, 1.85]      # s from one thing the three of them do to the next, a stage
const SHADE := Vector2(0.80, 0.60)     # which way the lamps throw his shadow

var shots: Array = []            # {a, b, t, w}
var twins: Array = []            # {p, yaw, real, a, b}: him three times; `real` is him; a, b: a lunge
var where := Vector2.INF         # where he is about to step out of his smoke
var dropped := Vector2.INF       # a coin of his on the floor, while he has his breath back
var took_ := 0.0
var split_t := 0.0
var turn_ := 0                   # how often he has snapped his fingers
var round_ := -1                 # which of their rounds the three are in
var hid := false
var lamps: Array = []
var desk := Vector2.ZERO
var tick_ := 0.0

func _init(duel):
	super(duel)
	gate = "vx_vale_gate"
	col = Color("#c9a4ff")
	glow_ = VIOLET
	lamp = 0.6
	hang("hips", Vector3(-2.6, -2.8, 6.2), Vector3(-1, -0.25, 0), 6.2, ["tail", "tail", "tail_end"])
	hang("hips", Vector3(-2.6, 2.8, 6.2), Vector3(-1, 0.25, 0), 6.2, ["tail", "tail", "tail_end"])
	hang("chest", Vector3(-3.4, 1.6, 12.6), Vector3(-1, 0.3, 0), 6.0, ["scarf", "scarf_end"])

func setup() -> Vector2:
	var r: Rect2 = d.box
	var c := r.get_center()
	decals.append(["vx_vale_rug", c + Vector2(0, 16), 0.0])
	desk = Vector2(c.x, r.position.y + s.T * 1.9)
	stand.append(["vx_vale_desk", desk, 0.0])
	s.solids.append(Rect2(desk - Vector2(40, 14), Vector2(80, 28)))
	var k := 0
	for f in [Vector2(-0.33, -0.12), Vector2(0.33, -0.12), Vector2(-0.21, 0.24), Vector2(0.21, 0.24), Vector2(-0.42, 0.26), Vector2(0.42, 0.26)]:
		var p: Vector2 = c + r.size * f + Vector2(rnd(-8, 8), rnd(-5, 5))
		if room_for(p, 60.0):
			block(p, Vector2(36, 24), "vx_vale_safe_%d" % (k % 2), "vx_vale_safe_x")
		k += 1
	for f in [Vector2(-0.24, -0.38), Vector2(0.24, -0.38), Vector2(-0.45, 0.02), Vector2(0.45, 0.02), Vector2(-0.30, 0.42), Vector2(0.30, 0.42)]:
		var p: Vector2 = c + r.size * f
		if room_for(p, 24.0):
			lamps.append(p)
	d.yaw = -PI * 0.5
	return desk + Vector2(0, 36)

func light(lc: Array, _p: Vector2) -> Array:
	if lc.is_empty() or gone >= 0.0 or d.phase == 0:
		return lc
	return [Color(0.62, 0.48, 1.0), float(lc[1]) * [1.0, 0.65, 0.4][d.phase], lc[2]]

func lit(i: int) -> bool:
	return gone >= 0.0 or d.phase == 0 or (d.phase == 1 and i % 2 == 0)

func met(first: bool):
	show_("show" if first else "stalk")
	if first:
		sound("vale_tut", 0.0)

func halt():
	super()
	twins = []
	hid = false
	where = Vector2.INF
	dropped = Vector2.INF

func reset():
	super()
	halt()
	shots = []
	s.relight()

func turned(n: int):
	super(n)
	sound("vale_hurt", 0.0)
	s.relight()
	for bl in blocks:                # a safe or two gives way, and it was all true
		if bl.up and rnd(0, 1) < 0.35:
			smash(bl, -6.0)
	for i in range(14):
		_note(d.at)

func over():
	super()
	sound("vale_hurt", 0.0, 0.8)
	s.relight()
	for i in range(20):
		_note(d.at)

func fallen():
	sound("vale_coin", -2.0)

func _note(c: Vector2):
	bit("vx_vale_note", Vector3(c.x, c.y, rnd(14.0, 34.0)), rnd(20.0, 70.0))

func opening(k: String):
	super(k)
	if d.phase == 1 and k != "stagger":
		dropped = clear(d.at + fwd() * 22.0 + fwd().orthogonal() * 26.0)
		sound("vale_coin", -4.0)
	if k == "caught":
		sound("vale_hurt", 0.0, 1.15)
		kick({"lean": -2.2, "side": 1.6, "z": 16.0})
		for i in range(8):
			_note(d.at)
	elif k == "winded":
		sound("vale_breath", -3.0)

func closed(k: String):
	super(k)
	dropped = Vector2.INF
	if k == "stuck":
		sound("vale_draw", -4.0)
		kick({"lean": -1.4, "z": 20.0})

func away() -> bool:
	return hid

func showing() -> String:
	return "any" if not twins.is_empty() else ""

func spots() -> Array:
	if o.is_empty():
		return []
	if not twins.is_empty():           # only what you'd see: the light he stands in
		return []
	return [Body.on_chest(o, Vector3(3.4, 0, 7.4))]

func took(dmg: float):
	if twins.is_empty():
		return
	took_ += dmg
	if took_ > float(d.e.max_hp) * CAUGHT:
		_whole()
		marks = []
		bars = []
		d.open_up("caught")

# targets: his pistol hand, the coin that is his, the cane

func aim_coin() -> Dictionary:
	var best := {}
	for m in marks:
		if str(m.k) == "coin" and (best.is_empty() or float(m.T) - float(m.t) > float(best.T) - float(best.t)):
			best = m                       # the one that goes last
	return best

func bared(k: String) -> bool:
	if hid:
		return false
	if k == "coin":
		return dropped != Vector2.INF or not aim_coin().is_empty()
	return d.mv == "split" and _bowed() > 0.4 or str(d.opened.get("k", "")) in ["winded", "stuck", "caught"] or d.mv == "close"

func spot_of(k: String) -> Vector3:
	if k == "coin":
		var m := aim_coin()
		if dropped != Vector2.INF or m.is_empty():
			return Vector3(dropped.x, dropped.y, 6.0) if dropped != Vector2.INF else Vector3(d.at.x, d.at.y, 20.0)
		return _coin_at(m)
	if o.is_empty():
		return super(k)
	return o.ha_l if k == "hand" else o.ha_r

func broke(k: String):
	super(k)
	if k == "hand":
		sound("vale_hurt", -2.0, 1.1)
	elif k == "coin":
		marks = marks.filter(func(m): return str(m.k) != "coin")
		dropped = Vector2.INF
	else:
		sound("vale_hurt", -2.0, 0.9)
	_whole()

## The doubles are gone and there is one of him.
func _whole():
	for x in twins:
		if not x.real:
			_wisp(x.p)
	twins = []

func decoys() -> Array:
	return twins.map(func(x): return {"p": x.p}) if not hid else []

## You shot a double: smoke, and the coin it was holding.
func touched(b: Dictionary, np: Vector2) -> bool:
	for x in twins:
		if x.real or (Geometry2D.get_closest_point_to_segment(x.p, b.p, np) as Vector2).distance_to(x.p) > WIDE:
			continue
		_pop(x)
		return true
	return false

func blown(p: Vector2, r: float, _dmg: float):
	for x in twins.duplicate():
		if not x.real and (x.p as Vector2).distance_to(p) < r + WIDE:
			_pop(x)

func _pop(x: Dictionary):
	twins.erase(x)
	_puff(x.p)
	sound("vale_laugh", -6.0, 1.25)
	_coin(x.p, lead(0.35), 1.10)

func _coin(from_: Vector2, to: Vector2, T: float, real := true):
	mark(to, COIN_R, T, COIN_DMG if real else 0.0, "coin" if real else "smoke", 60.0)
	marks[-1].from = from_

func _coin_at(m: Dictionary) -> Vector3:
	var u := clampf(float(m.t) / 0.7, 0.0, 1.0)
	var p: Vector2 = (m.get("from", m.p) as Vector2).lerp(m.p, u)
	return Vector3(p.x, p.y, 2.0 + 50.0 * sin(u * PI))

func event(n: String):
	match n:
		"whoosh":
			sound("vale_swish", -1.0)
		"struck":
			sound("vale_stick", 0.0)
			s.shake = maxf(s.shake, 0.45)
			dust(d.at + fwd() * 46.0, 18.0, 8)
			smash_near(d.at + fwd() * 46.0, 14.0)
		"aim":
			_aim(d.at, d.to_you().angle())
		"coins":
			_coins()
		"gone":
			hid = true
			_puff(d.at)
		"where":
			var a: float = d.to_you().angle() + rnd(-0.6, 0.6)
			var at: Vector2 = lead(0.25) + Vector2.from_angle(a) * 74.0
			where = s.clear_spot(at.clamp(d.box.position + Vector2(20, 26), d.box.end - Vector2(20, 16)))
			sound("vale_tut", -7.0, 1.0)
		"here":
			if where != Vector2.INF:
				d.at = where
			where = Vector2.INF
			d.yaw = d.to_you().angle()
			hid = false
			feet = []
			_puff(d.at)
			sound("vale_tut", -5.0, 1.2)
		"split":
			_split()
		"whole":
			_whole()
			sound("vale_smoke", -5.0, 1.3)
		"guns":
			_guns()

func _puff(p: Vector2):
	sound("vale_smoke", -3.0)
	_wisp(p)

func _wisp(p: Vector2):
	for i in range(8):
		s.acts.smoke(p + Vector2.from_angle(TAU * i / 8.0) * 9.0, rnd(6.0, 30.0), 1.1, true)

func _aim(p: Vector2, a: float, T := SHOT_T):
	bar(p, a, maxf(40.0, reach_of(p, a, FAR)), SHOT_W, T, SHOT_DMG, "hush")

func barred(x: Dictionary):
	if str(x.k) == "hush":
		sound("vale_hush", -3.0)
		kick({"lean": -0.6})
	elif x.get("lead", false):
		sound("vale_guns", -2.0)
		s.shake = maxf(s.shake, 0.4)
	shots.append({"a": x.p, "b": (x.p as Vector2) + Vector2.from_angle(float(x.a)) * float(x.far), "t": 0.0, "w": x.w, "k": x.k})
	s.acts.chips(shots[-1].b, -Vector2.from_angle(float(x.a)), 3, 16.0, "vx_act_spark", 1.1)

func _coins():
	sound("vale_coin", 0.0)
	var c: Vector2 = lead(0.2)
	var a0: float = rnd(0.0, TAU)
	var sd := 1.0 if rnd(0, 1) < 0.5 else -1.0
	for i in range(RING_N + 1):
		var p := c + (Vector2.from_angle(a0 + sd * TAU * i / RING_N) * COIN_RING if i < RING_N else Vector2.ZERO)
		if (d.box as Rect2).grow(-8.0).has_point(p):
			_coin(d.at + fwd() * 14.0, p, 0.95 + 0.13 * i + (0.16 if i == RING_N else 0.0))

func landed_on(m: Dictionary):
	if str(m.k) == "smoke":          # a double's: nothing in it
		_wisp(m.p)
		sound("vale_smoke", -9.0, 1.5)
		return
	sound("vale_burst", -5.0)
	s.shake = maxf(s.shake, 0.3)
	dust(m.p, 12.0, 6, false)
	s.acts.glitter(m.p, "spark", 6, 14.0)
	shots.append({"a": m.p, "b": m.p, "t": 0.0, "w": 0.0, "k": "coin"})
	smash_near(m.p, 6.0)

## Three of him, round you, and which one is him is luck.
func _split():
	_puff(d.at)
	took_ = 0.0
	split_t = 0.0
	round_ = -1
	_deal(3)

func _deal(n: int):
	var c: Vector2 = s.player.p
	var a0: float = rnd(0.0, TAU)
	var who: int = d.rng.randi() % n
	twins = []
	for i in range(n):
		var p := c
		for off_ in [0.0, 0.5, -0.5, 1.0, -1.0]:        # wherever there is floor to stand on
			p = c + Vector2.from_angle(a0 + TAU * i / n + off_) * ROUND_R
			if (d.box as Rect2).grow(-20.0).has_point(p) and not s.blocked(p, 10.0):
				break
		p = s.clear_spot(p.clamp(d.box.position + Vector2(20, 26), d.box.end - Vector2(20, 16)))
		twins.append({"p": p, "yaw": (c - p).angle(), "real": i == who, "a": p, "b": p})
		if i == who:
			d.at = p
			d.yaw = twins[-1].yaw
			feet = []
		for k in range(3):                 # a breath of it: you have to see what they do
			s.acts.smoke(p + Vector2.from_angle(TAU * k / 3.0) * 12.0, 3.0, 0.7, true)

## s into the round the three of them are in.
func _in_round() -> float:
	return split_t - 0.45 - float(ROUND[d.phase]) * maxi(0, round_)

## How far down he is, 0..1: only ever him.
func _bowed() -> float:
	if d.mv != "split" or d.phase != 2 or twins.is_empty() or round_ < 0:
		return 0.0
	var t := _in_round()
	return clampf(t / 0.25, 0.0, 1.0) * clampf((0.86 - t) / 0.14, 0.0, 1.0)

## Each round they all do the same thing, and only his is meant.
func _round(dt: float):
	var was := _in_round()
	split_t += dt
	var gap: float = ROUND[d.phase]
	var n := int(floor((split_t - 0.45) / gap)) if split_t >= 0.45 else -1
	if n != round_ and split_t < 5.6:
		round_ = n
		was = -1.0
		if d.phase == 2 and n > 0:         # new places, or you'd only have to look once
			_deal(twins.size())
	var t := _in_round()
	if round_ < 0:
		return
	match int(d.phase):
		0:                                 # the pistols: one, another, and then all of them
			var i := 0
			for x in twins:
				var at := 0.35 + (0.32 * i if round_ < 2 else 0.0)
				if was < at and t >= at:
					_aim(x.p, (s.player.p - (x.p as Vector2)).angle(), 0.80)
				i += 1
		1:                                 # a coin each
			if was < 0.40 and t >= 0.40:
				sound("vale_coin", -1.0)
				var i := 0
				for x in twins:
					_coin(x.p, lead(0.3) + Vector2.from_angle(float(x.yaw) + PI) * 16.0 * minf(1.0, i), 1.15, x.real)
					i += 1
		2:                                 # the blade
			for x in twins:
				if was < 0.78 and t >= 0.78:
					x.a = x.p
					var to: Vector2 = s.player.p - (x.p as Vector2)
					x.yaw = to.angle()
					x.b = clear((x.p as Vector2) + to.normalized() * maxf(0.0, to.length() - NEAR_))
					if x.real:
						sound("vale_swish", 0.0)
						bar(x.p, float(x.yaw), to.length() + 14.0, 15.0, 0.20, 46.0, "lunge", 90.0)
				if t >= 0.86 and t < 1.12:
					x.p = (x.a as Vector2).lerp(x.b, clampf((t - 0.86) / 0.22, 0.0, 1.0))
				if x.real:
					d.at = x.p
				elif was < 1.10 and t >= 1.10:
					_wisp(x.p)
	for x in twins:
		var still: bool = bars.any(func(b): return (b.p as Vector2) == (x.p as Vector2)) or d.phase == 2 and t >= 0.70
		if not still:
			x.yaw = rotate_toward(float(x.yaw), (s.player.p - (x.p as Vector2)).angle(), 5.0 * dt)
		if x.real:
			d.yaw = x.yaw

const NEAR_ := 30.0

## The pose the three share, and what only he does over it.
func shape(qq: Dictionary):
	if d.mv == "split" and not twins.is_empty():
		_act_out(qq, true)

func _act_out(qq: Dictionary, real: bool):
	var t := _in_round() if round_ >= 0 else 0.0
	var to := qq
	match int(d.phase):
		0:
			to = _named("hush")
		1:
			to = Body.mix(_named("toss_low"), _named("toss_up"), clampf((t - 0.30) / 0.14, 0.0, 1.0))
		2:
			if t < 0.80:
				to = Body.mix(_named("point_back"), _named("bow"), _bowed() if real else 0.0)
			else:
				to = Body.mix(_named("point_back"), _named("point_hit"), clampf((t - 0.80) / 0.10, 0.0, 1.0))
	qq.merge(Body.mix(qq, to, clampf(split_t / 0.3, 0.0, 1.0)), true)

func _guns():
	sound("vale_guns", -10.0, 1.5)
	var r: Rect2 = d.box
	var across: bool = turn_ % 2 == 0
	turn_ += 1
	var y: Vector2 = lead(0.3)
	var n := 0
	for i in range(-2, 3):               # one comes through where you stand, the gaps are between
		var at: float = (y.y if across else y.x) + GUN_GAP * i
		if across and (at < r.position.y + 14.0 or at > r.end.y - 6.0) or not across and (at < r.position.x + 8.0 or at > r.end.x - 8.0):
			continue
		if across:
			bar(Vector2(r.position.x, at), 0.0, r.size.x, GUN_W, GUN_T, GUN_DMG, "favour")
		else:
			bar(Vector2(at, r.position.y), PI * 0.5, r.size.y, GUN_W, GUN_T, GUN_DMG, "favour")
		bars[-1].lead = n == 0
		n += 1

func tick(n: String, mt: float, dt: float) -> bool:
	if n == "hush":
		var hold_ := false
		for x in bars:
			hold_ = true
		if not hold_:
			d.turn_to(d.to_you().angle(), 6.0, dt)
	elif n == "split" and not twins.is_empty():
		_round(dt)
	return false

func work(dt: float):
	d.yaw = lerp_angle(d.yaw, -PI * 0.5, minf(1.0, dt * 4.0))
	show_("count_a" if fmod(float(s.t), 0.9) < 0.5 else "count_b")
	tick_ -= dt
	if tick_ <= 0.0:
		tick_ = 0.9
		var far: float = s.player.p.distance_to(d.at)
		if far < 380.0:
			sound("vale_count", -12.0 - far * 0.03)

func stepped(i: int):
	super(i)
	if s.player.p.distance_to(d.at) < 260.0:
		sound("vale_heel", -15.0)

func step(dt: float):
	super(dt)
	for x in shots:
		x.t = float(x.t) + dt
	shots = shots.filter(func(x): return float(x.t) < 0.34)
	if bits.size() > 60:
		bits = bits.slice(-50)

func posed(dt: float):
	if where != Vector2.INF and fmod(float(s.t), 0.12) < dt:
		s.acts.smoke(where + Vector2.from_angle(rnd(0.0, TAU)) * 10.0, 3.0, 0.7, true)
	if d.mv in ["fold", "tip", "point", "close", "gone"] and dt > 0.0 and not hid and d.mt > 0.3:
		trail.append([(o.ha_r as Vector3) + (o.hd as Vector3) * TIP * VOX, 0.16])

func parts() -> Array:
	var hd: Vector3 = o.hd
	var hr: Vector3 = o.ha_r
	return [["vx_vale_cane", hr, Limbs.aim(hd, (o.way as Basis).x if absf(hd.z) > 0.7 else Vector3(0, 0, 1)), GRIP, 0.4, hr + hd * 6.0 * VOX],
		["vx_vale_gun", o.ha_l, Limbs.aim(o.gd, (o.way as Basis).x if absf((o.gd as Vector3).z) > 0.8 else Vector3(0, 0, 1)), Vector3(0, 0, 3.0), 0.4, (o.ha_l as Vector3) + (o.gd as Vector3) * 5.0 * VOX]]

func draw_more(v):
	var tt := float(s.t)
	for i in range(lamps.size()):
		var p: Vector2 = lamps[i]
		v.put("vx_vale_lamp_1" if lit(i) else "vx_vale_lamp_0", p, 0.0, 1.0, Color(0, 0, 0, 1), 0.0, p.y)
		if lit(i):
			v.add_light(p + Vector2(0, 12), 36.0, 130.0, Color(1.0, 0.84, 0.62), 1.1)
	v.add_light(desk + Vector2(26, 10), 34.0, 90.0, VIOLET, 0.9)
	for f in [Vector2(-0.30, -0.14), Vector2(0.0, -0.06), Vector2(0.30, -0.14), Vector2(-0.30, 0.30), Vector2(0.0, 0.32), Vector2(0.30, 0.30)]:
		v.add_light((d.box as Rect2).get_center() + (d.box as Rect2).size * (f as Vector2), 90.0, 230.0, Color(1.0, 0.88, 0.74) if d.phase == 0 or gone >= 0.0 else Color(0.80, 0.70, 1.0), [0.85, 0.65, 0.55][d.phase])
	var c: Color = v.energy(VIOLET, -0.1)
	for m in marks:
		var u := clampf(float(m.t) / 0.7, 0.0, 1.0)
		var w := _coin_at(m)
		var p := Vector2(w.x, w.y)
		var mine_: bool = is_same(m, aim_coin()) and dropped == Vector2.INF
		v.put_limb("vx_vale_coin", w, Basis(Vector3(0, 1, 0), (1.0 - u) * 9.0), Vector3(0, 0, 1), 1.7, 0.0, p.y, 0.0, INF, 0.0, [], [], d.glow("coin") if mine_ else 0.0)
		if u >= 1.0:
			v.add_light(p, 10.0, 46.0, GOLD if str(m.k) == "coin" else VIOLET, 0.8 + 1.4 * float(m.t) / float(m.T))
	if dropped != Vector2.INF:             # it spins on its edge where he let it fall
		v.put_limb("vx_vale_coin", Vector3(dropped.x, dropped.y, 5.0), Basis(Vector3(0, 0, 1), tt * 7.0) * Basis(Vector3(0, 1, 0), PI * 0.5), Vector3(0, 0, 1), 2.0, 0.0, dropped.y, 0.0, INF, 0.0, [], [], d.glow("coin"))
	for x in bars:                         # what is about to be fired shows at the muzzle, nowhere else
		var u := clampf(float(x.t) / float(x.T), 0.0, 1.0)
		if str(x.k) == "favour":
			var f := Vector2.from_angle(float(x.a))
			var w: Vector2 = (x.p as Vector2) + f * lerpf(-14.0, 6.0, minf(1.0, u * 4.0))
			v.put_limb("vx_vale_gun", Vector3(w.x, w.y, 24.0), Basis(Vector3(0, 0, 1), float(x.a)), Vector3(0, 0, 3.0), 2.0, 0.0, w.y + 30.0, 0.0)
			Energy.orb(v, w + f * 22.0, 1.5 + 4.0 * u * u, v.energy(GOLD, 0.1), tt, 24.0, w.y + 40.0)
			v.add_light(w + f * 22.0, 24.0, 60.0, GOLD, 0.4 + 2.0 * u * u)
		elif str(x.k) == "hush":
			var w := Vector3((x.p as Vector2).x, (x.p as Vector2).y, 34.0) + Vector3(cos(float(x.a)), sin(float(x.a)), 0.0) * 34.0
			Energy.orb(v, Vector2(w.x, w.y), 1.5 + 3.5 * u, v.energy(VIOLET, 0.2), tt, w.z, w.y + 40.0)
			v.add_light(Vector2(w.x, w.y), w.z, 70.0, VIOLET, 0.6 + 2.4 * u)
	for x in shots:
		var u: float = float(x.t) / 0.34
		if float(x.w) <= 0.0:
			Blasts.fire(v, x.a, u, 26.0)
			v.add_light(x.a, 18.0, 100.0, GOLD, 3.2 * (1.0 - u))
			continue
		var fav: bool = str(x.k) == "favour"
		Energy.beam(v, x.a, x.b, v.energy(GOLD, -0.1) if fav else c, tt, (4.0 if fav else 2.4) * (1.0 - u), 32.0, "beam", maxf((x.a as Vector2).y, (x.b as Vector2).y) + 2.0)
		for i in range(4):
			v.add_light((x.a as Vector2).lerp(x.b, (i + 0.5) / 4.0), 26.0, 90.0, GOLD if fav else VIOLET, 1.8 * (1.0 - u))
	if o.is_empty() or hid:
		return
	if not twins.is_empty():
		_doubles(v)
	var face: Vector3 = (o.neck as Vector3) + (o.hdway as Basis) * Vector3(7, 0, 5) * VOX
	if gone < 1.8:
		v.add_light(Vector2(face.x, face.y), face.z, 24.0, VIOLET, 0.7)

## The other two, lit just as he is: what gives him away is what he does.
func _doubles(v):
	var mine := o
	var fake := q.duplicate()
	_act_out(fake, false)
	for x in twins:
		if x.real or not s.visible_at(x.p, 80.0):
			continue
		var p: Vector2 = x.p
		o = Body.rig(spec, Vector3(p.x, p.y, 0), float(x.yaw), fake, Body.home(p, float(x.yaw), fake))
		o.merge({"flash": pale, "order": p.y + 2.0, "ground": 0.0, "toes": [float(x.yaw) - 0.18, float(x.yaw) + 0.18], "torso": torso()}, true)
		Body.draw(v, spec, o, parts())
		v.add_light(p + Vector2(0, 26), 40.0, 90.0, Color(1.0, 0.95, 0.88), lamp)
		var face: Vector3 = (o.neck as Vector3) + (o.hdway as Basis) * Vector3(7, 0, 5) * VOX
		v.add_light(Vector2(face.x, face.y), face.z, 24.0, VIOLET, 0.7)
	o = mine

func draw_marks(ci: CanvasItem, _tan_v: float):
	if where != Vector2.INF:                 # his shadow gets there before he does
		shade(ci, where, 20.0, clampf((d.mt - 0.46) / 0.55, 0.0, 1.0))
	if d.phase == 0 and not twins.is_empty() and not o.is_empty():
		_man(ci, d.at)

## The shadow of a man in a hat, thrown long across the boards.
func _man(ci: CanvasItem, p: Vector2):
	var n := SHADE.orthogonal()
	var dark := Color(0.02, 0.0, 0.05, 0.62)
	var at := func(far: float, side: float) -> Vector2: return p + SHADE * far + n * side
	for sd in [-1.0, 1.0]:                   # two legs, a coat, a head and a brim
		ci.draw_colored_polygon(PackedVector2Array([at.call(3.0, sd * 2.0), at.call(3.0, sd * 6.0), at.call(30.0, sd * 7.0), at.call(30.0, 0.0)]), dark)
	ci.draw_colored_polygon(PackedVector2Array([at.call(30.0, -8.0), at.call(56.0, -11.0), at.call(62.0, -7.0), at.call(62.0, 7.0), at.call(56.0, 11.0), at.call(30.0, 8.0)]), dark)
	ci.draw_colored_polygon(PackedVector2Array([at.call(62.0, -4.0), at.call(77.0, -5.0), at.call(77.0, 5.0), at.call(62.0, 4.0)]), dark)
