extends "res://src/onfoot/duels/fighter.gd"
## Orrin Vale (onfoot/duel.gd): polite, quick, and seldom where you are looking.
## A cane with a blade in it, a pistol that makes no sound, coins that count
## down, and doubles of himself. A double has no weight: it flickers, and only
## the real one stands in gold light. In the end he calls in favours: other
## people's guns, through the walls.
## Models: art/voxel/pipeline/boss_vale.py.

const HP := 4800.0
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
	# quick: the cane leaves the floor, and it was never a cane
	"fold": {"t": 0.95, "link": 0.62, "cue": "vale_draw", "track": 0.32, "rate": 6.5, "go": [0.26, 0.48, 78.0],
		"keys": [[0.24, "fold_back", "out"], [0.38, "fold_back", ""], [0.48, "fold_hit", "in"], [0.57, "fold_thru", "out"], [0.70, "fold_thru", ""], [0.95, "stalk", ""]],
		"hits": [{"at": 0.42, "to": 0.53, "k": "arc", "r": 62.0, "a": [-1.2, 1.2], "dmg": 38.0, "push": 60.0}], "do": [[0.39, "whoosh"]]},
	"tip": {"t": 0.95, "link": 0.62, "cue": "vale_draw", "track": 0.30, "rate": 6.5, "go": [0.24, 0.46, 78.0],
		"keys": [[0.22, "tip_back", "out"], [0.36, "tip_back", ""], [0.46, "tip_hit", "in"], [0.55, "tip_thru", "out"], [0.68, "tip_thru", ""], [0.95, "stalk", ""]],
		"hits": [{"at": 0.40, "to": 0.51, "k": "arc", "r": 62.0, "a": [-1.2, 1.2], "dmg": 38.0, "push": 60.0}], "do": [[0.37, "whoosh"]]},
	# steady: one foot back, the point on you, and he is across the room
	"point": {"t": 1.25, "link": 0.98, "cue": "vale_heel", "track": 0.56, "rate": 5.5, "go": [0.62, 0.76, 150.0],
		"keys": [[0.30, "point_back", "out"], [0.63, "point_back", ""], [0.72, "point_hit", "in"], [0.96, "point_hit", ""], [1.25, "stalk", ""]],
		"hits": [{"at": 0.66, "to": 0.80, "k": "arc", "r": 70.0, "a": [-0.32, 0.32], "dmg": 46.0, "push": 90.0}], "do": [[0.62, "whoosh"]]},
	# held: up it goes, and he lets you think about it
	"close": {"t": 1.55, "cue": "vale_tut", "track": 1.06, "rate": 3.4, "go": [1.02, 1.22, 100.0],
		"keys": [[0.32, "close_up", "out"], [1.12, "close_top", ""], [1.22, "close_hit", "in"], [1.55, "stuck", ""]],
		"hits": [{"at": 1.18, "to": 1.28, "k": "disc", "d": 46.0, "r": 34.0, "dmg": 60.0, "push": 100.0}], "do": [[1.10, "whoosh"], [1.21, "struck"]]},
	# three shots you never hear. The third waits for you
	"hush": {"t": 1.95, "link": 1.70, "cue": "vale_cock", "track": 0.0,
		"keys": [[0.26, "hush", "out"], [0.56, "hush", ""], [0.61, "hush_kick", "out"], [0.74, "hush", ""], [0.90, "hush", ""], [0.95, "hush_kick", "out"], [1.12, "hush", ""], [1.52, "hush", ""], [1.57, "hush_kick", "out"], [1.95, "stalk", ""]],
		"hits": [], "do": [[0.14, "aim"], [0.48, "aim"], [1.08, "aim"]]},
	# a ring of coins round you, called in one at a time, and the last one where you stood
	"tender": {"t": 1.30, "link": 1.0, "cue": "vale_coin", "track": 0.40, "rate": 4.0,
		"keys": [[0.24, "toss_low", ""], [0.42, "toss_up", "out"], [0.80, "toss_up", ""], [1.30, "stalk", ""]],
		"hits": [], "do": [[0.34, "coins"]]},
	# a bow, some smoke, and a voice behind you
	"gone": {"t": 1.90, "link": 1.62, "cue": "vale_smoke", "track": 1.20, "rate": 9.0,
		"keys": [[0.26, "bow", ""], [0.78, "bow", ""], [0.92, "point_back", "out"], [1.30, "point_back", ""], [1.39, "point_hit", "in"], [1.60, "point_hit", ""], [1.90, "stalk", ""]],
		"hits": [{"at": 1.33, "to": 1.46, "k": "arc", "r": 74.0, "a": [-0.75, 0.75], "dmg": 48.0, "push": 90.0, "hide": true}], "do": [[0.28, "gone"], [0.80, "here"], [1.31, "whoosh"]]},
	# three of him round you, each with the pistol up. Two aren't there
	"split": {"t": 4.10, "cue": "vale_laugh", "track": 0.2, "rate": 3.0,
		"keys": [[0.26, "show", "out"], [0.70, "hush", ""], [3.70, "hush", ""], [4.10, "winded", ""]],
		"hits": [], "do": [[0.44, "split"], [3.62, "whole"]]},
	# last phase: he snaps his fingers, and somebody outside owes him
	"favours": {"t": 3.50, "link": 3.20, "cue": "vale_snap", "track": 0.4, "rate": 3.0,
		"keys": [[0.24, "snap", "out"], [0.70, "snap", ""], [0.95, "rest", ""], [1.10, "snap", "out"], [1.60, "rest", ""], [1.95, "snap", "out"], [3.0, "rest", ""], [3.50, "stalk", ""]],
		"hits": [], "do": [[0.30, "guns"], [1.15, "guns"], [2.00, "guns"]]},
}

const SEQS := [
	[
		{"k": "cane", "moves": ["fold", "tip"], "end": "winded", "far": 135.0},
		{"k": "feint", "moves": ["fold", "close"], "end": "stuck", "far": 135.0},
		{"k": "point", "moves": ["point"], "end": "winded", "near": 55.0, "far": 230.0},
		{"k": "hush", "moves": ["hush"], "end": "winded", "near": 90.0},
		{"k": "tender", "moves": ["tender", "point"], "end": "stuck", "near": 60.0},
	],
	[
		{"k": "gone", "moves": ["gone", "tip"], "end": "winded"},
		{"k": "back", "moves": ["gone", "gone", "close"], "end": "stuck"},
		{"k": "split", "moves": ["split"], "end": "winded"},
		{"k": "cane", "moves": ["fold", "tip", "point"], "end": "winded", "far": 135.0},
		{"k": "tender", "moves": ["tender", "hush"], "end": "stuck", "near": 60.0},
	],
	[
		{"k": "favours", "moves": ["favours"], "end": "winded"},
		{"k": "owed", "moves": ["favours", "gone"], "end": "stuck"},
		{"k": "split", "moves": ["tender", "split"], "end": "winded"},
		{"k": "back", "moves": ["gone", "fold", "tip", "close"], "end": "stuck"},
		{"k": "cane", "moves": ["fold", "tip", "gone", "close"], "end": "stuck", "far": 135.0},
	],
]

const OPENS := {
	"winded": {"t": 1.6, "spot": "front", "pose": "winded"},   # both hands on the cane, his waistcoat undone
	"stuck": {"t": 2.1, "spot": "any", "pose": "stuck"},       # the blade is in the floorboards
	"caught": {"t": 2.7, "spot": "any", "pose": "stun"},       # you picked the right one
}
const SAY := ["Let me introduce my associates.", "I didn't want to call this in."]
const VIOLET := Color(0.70, 0.45, 1.0)
const GOLD := Color(1.0, 0.76, 0.32)
const FAR := 620.0
const SHOT_W := 6.0
const SHOT_T := 0.42             # s from the line on the floor to the shot
const SHOT_DMG := 30.0
const COIN_R := 29.0
const COIN_DMG := 34.0
const COIN_RING := 60.0          # how far round you they fall: the middle is safe, for a while
const RING_N := 6
const GUN_W := 11.0
const GUN_GAP := 74.0
const GUN_T := 0.95
const GUN_DMG := 36.0
const ROUND_R := 124.0           # how far off his doubles stand
const CAUGHT := 0.035            # of his health, into the real one

var shots: Array = []            # {a, b, t, w}
var twins: Array = []            # {p, yaw, real}: him three times; `real` is him
var took_ := 0.0
var split_t := 0.0
var turn_ := 0                   # whose shot it is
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
	if k == "caught":
		sound("vale_hurt", 0.0, 1.15)
		kick({"lean": -2.2, "side": 1.6, "z": 16.0})
		for i in range(8):
			_note(d.at)
	elif k == "winded":
		sound("vale_breath", -3.0)

func closed(k: String):
	super(k)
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
		for x in twins:
			if not x.real:
				_wisp(x.p)
		twins = []
		bars = []
		d.open_up("caught")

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
		"here":
			var y: Vector2 = d.to_you()
			var a := y.angle() + rnd(-0.6, 0.6)
			var at: Vector2 = lead(0.15) + Vector2.from_angle(a) * 74.0
			d.at = s.clear_spot(at.clamp(d.box.position + Vector2(20, 26), d.box.end - Vector2(20, 16)))
			d.yaw = d.to_you().angle()
			hid = false
			feet = []
			_puff(d.at)
			sound("vale_tut", -5.0, 1.2)
		"split":
			_split()
		"whole":
			for x in twins:
				if not x.real:
					_wisp(x.p)
			twins = []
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
			mark(p, COIN_R, 0.95 + 0.13 * i + (0.16 if i == RING_N else 0.0), COIN_DMG, "coin", 60.0)
			marks[-1].from = d.at + fwd() * 14.0

func landed_on(m: Dictionary):
	sound("vale_burst", -5.0)
	s.shake = maxf(s.shake, 0.3)
	dust(m.p, 12.0, 6, false)
	s.acts.glitter(m.p, "spark", 6, 14.0)
	shots.append({"a": m.p, "b": m.p, "t": 0.0, "w": 0.0, "k": "coin"})
	smash_near(m.p, 6.0)

## Three of him, round you, and which one is him is luck.
func _split():
	_puff(d.at)
	var c: Vector2 = s.player.p
	var a0: float = rnd(0.0, TAU)
	var who: int = d.rng.randi() % 3
	twins = []
	took_ = 0.0
	split_t = 0.0
	turn_ = 0
	for i in range(3):
		var p := c
		for off_ in [0.0, 0.5, -0.5, 1.0, -1.0]:        # wherever there is floor to stand on
			p = c + Vector2.from_angle(a0 + TAU * i / 3.0 + off_) * ROUND_R
			if (d.box as Rect2).grow(-20.0).has_point(p) and not s.blocked(p, 10.0):
				break
		p = s.clear_spot(p.clamp(d.box.position + Vector2(20, 26), d.box.end - Vector2(20, 16)))
		twins.append({"p": p, "yaw": (c - p).angle(), "real": i == who})
		if i == who:
			d.at = p
			d.yaw = twins[-1].yaw
			feet = []
		_wisp(p)

const VOLLEY := [0.30, 0.86, 1.30, 2.14]      # when the lines come: one, one, one, and all of them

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
		var was := split_t
		split_t += dt
		for i in range(VOLLEY.size()):
			if was < float(VOLLEY[i]) and split_t >= float(VOLLEY[i]):
				for k in range(3):
					if i == k or i == 3:
						_aim(twins[k].p, (s.player.p - (twins[k].p as Vector2)).angle(), 0.55 if i < 3 else 0.75)
		for x in twins:
			if not bars.any(func(b): return (b.p as Vector2) == (x.p as Vector2)):
				x.yaw = rotate_toward(float(x.yaw), (s.player.p - (x.p as Vector2)).angle(), 5.0 * dt)
			if x.real:
				d.yaw = x.yaw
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
		var u := clampf(float(m.t) / 0.45, 0.0, 1.0)
		var p: Vector2 = (m.get("from", m.p) as Vector2).lerp(m.p, u)
		v.put_limb("vx_vale_coin", Vector3(p.x, p.y, 2.0 + 50.0 * sin(u * PI)), Basis(Vector3(0, 1, 0), (1.0 - u) * 9.0), Vector3(0, 0, 1), 1.0, 0.0, p.y, 0.0)
		if u >= 1.0:
			v.add_light(p, 10.0, 46.0, GOLD, 0.8 + 1.4 * float(m.t) / float(m.T))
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
		v.add_light(d.at + Vector2(0, 10), 14.0, 70.0, GOLD, 1.7)
		_doubles(v)
	var face: Vector3 = (o.neck as Vector3) + (o.hdway as Basis) * Vector3(7, 0, 5) * VOX
	if gone < 1.8:
		v.add_light(Vector2(face.x, face.y), face.z, 24.0, VIOLET, 0.7)

## The other two, in his pose. A flicker, and nothing of the room on them.
func _doubles(v):
	var mine := o
	for i in range(3):
		var x: Dictionary = twins[i]
		if x.real or fmod(float(s.t) * 7.3 + i * 0.37, 1.0) < 0.16 or not s.visible_at(x.p, 80.0):
			continue
		var p: Vector2 = x.p
		o = Body.rig(spec, Vector3(p.x, p.y, 0), float(x.yaw), q, Body.home(p, float(x.yaw), q))
		o.merge({"flash": 0.10, "order": p.y + 2.0, "ground": 0.0, "toes": [float(x.yaw) - 0.18, float(x.yaw) + 0.18], "torso": torso()}, true)
		Body.draw(v, spec, o, parts())
		v.add_light(p + Vector2(0, 14), 20.0, 60.0, VIOLET, 1.5)
	o = mine

func draw_marks(ci: CanvasItem, _tan_v: float):
	if d.mv == "gone" and not hid and d.mt > 0.8 and d.mt < 1.46:
		d.fan(ci, d.ahead(), 74.0, d.yaw - 0.75, d.yaw + 0.75, (d.mt - 0.8) / 0.53)
